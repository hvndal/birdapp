#!/usr/bin/env python3
"""Build App/Resources/catalog.json from openly licensed audio.

Keeps ONLY CC0, public domain and CC BY recordings. Anything NC / ND / SA / unknown is
dropped. Every kept file has its audio URL checked (HTTP 200, audio content type) and
must be a format iOS can play (mp3, wav, m4a, flac). Where Wikimedia lists an MP3
transcode it is used; Ogg/Opus files without one are dropped. CC BY files with no
named author are dropped too, because they cannot be credited.

Usage:
    python3 tools/build_catalog.py            # writes App/Resources/catalog.json
    python3 tools/build_catalog.py --dry-run  # print counts only

Environment:
    CONTACT     contact string for the User-Agent (Wikimedia asks for one)
    OPENVERSE_TOKEN  optional bearer token for api.openverse.org
    MAX_RUNTIME  soft time budget in seconds (default 1080)
"""
import argparse
import hashlib
import html
import http.client
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / "tools" / "sources.json"
OUT = ROOT / "App" / "Resources" / "catalog.json"
UA = "WildEarCatalogBuilder/0.1 (%s)" % (os.environ.get("CONTACT") or "hobby project; see repo")
COMMONS_API = "https://commons.wikimedia.org/w/api.php"
PLAYABLE_EXT = {"mp3", "wav", "m4a", "flac", "aac"}
OGG_EXT = {"ogg", "oga", "opus"}
MAX_BYTES = 8 * 1024 * 1024      # the app streams these; skip very large originals
MAX_SECONDS = 300
MAX_FILES_PER_CATEGORY = 300
MAX_CATEGORIES_PER_KEY = 60
# Seconds between requests to one host. Anonymous Openverse allows 20 per minute.
MIN_INTERVAL = {"commons.wikimedia.org": 1.0, "upload.wikimedia.org": 0.5, "api.openverse.org": 3.5}
SKIP_SUBCATS = re.compile(r"human|music|device|haikubox|spectrogram|talking|unidentified", re.I)
# Spoken pronunciations (Ru-..., En-us-..., Lingua Libre) are words, not animals.
SKIP_FILES = re.compile(r"^(?:[A-Z][a-z]{1,2}-|LL-Q)|pronunciation|voice test", re.I)
# Music and speech sometimes sit in animal categories.
SKIP_CATEGORIES = re.compile(r"dubstep|pronunciation|spoken|Lingua Libre", re.I)
# The whole string must match. Country-limited "PD-US" and spelled-out restrictions do not.
LICENSE_OK = re.compile(
    r"cc0([ -]1\.0)?|public domain|pd|cc[ -]by[ -][1-4]\.[0-9]([ -](?!nc|nd|sa)([a-z]{2}|igo|scotland))?",
    re.I)
# What Commons and Openverse put in the author field when nobody is named.
NO_AUTHOR = re.compile(r"(unknown|anonymous|not provided|not specified|see\b)", re.I)
_last_request = {}


def license_allowed(lic: str) -> bool:
    """Mirror of LicensePolicy.isAllowed in App/Core/Models.swift. Keep them in sync."""
    return LICENSE_OK.fullmatch(lic) is not None


def throttle(url: str) -> None:
    host = urllib.parse.urlsplit(url).netloc
    wait = _last_request.get(host, 0) + MIN_INTERVAL.get(host, 0.3) - time.monotonic()
    if wait > 0:
        time.sleep(wait)
    _last_request[host] = time.monotonic()


def retry_after(value, default: int) -> int:
    try:
        return max(1, min(int(value), 60))
    except (TypeError, ValueError):
        return min(default, 60)


def http_request(url: str, method: str = "GET", retries: int = 4):
    delay = 5
    for attempt in range(retries):
        throttle(url)
        req = urllib.request.Request(url, method=method, headers={"User-Agent": UA})
        token = os.environ.get("OPENVERSE_TOKEN")
        if token and urllib.parse.urlsplit(url).netloc == "api.openverse.org":
            req.add_unredirected_header("Authorization", "Bearer " + token)
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                return resp.status, dict(resp.headers), (resp.read() if method == "GET" else b"")
        except urllib.error.HTTPError as e:
            if e.code in (429, 503) and attempt < retries - 1:
                wait = retry_after((e.headers or {}).get("Retry-After"), delay)
                print(f"  rate limited, waiting {wait}s", file=sys.stderr)
                time.sleep(wait)
                delay *= 2
                continue
            return e.code, {}, b""
        except (OSError, http.client.HTTPException):
            if attempt < retries - 1:
                time.sleep(delay)
    return 0, {}, b""


def api_json(base: str, params: dict):
    status, _, body = http_request(base + "?" + urllib.parse.urlencode(params))
    if status != 200:
        print(f"  ! HTTP {status} from {base}", file=sys.stderr)
        return None
    try:
        data = json.loads(body)
    except ValueError:
        return None
    if "error" in data:
        print(f"  ! API error: {data['error']}", file=sys.stderr)
        return None
    return data


def audio_ok(url: str) -> bool:
    status, headers, _ = http_request(url, method="HEAD", retries=2)
    lower = {k.lower(): v for k, v in headers.items()}
    if status != 200 or not lower.get("content-type", "").startswith(("audio/", "application/octet-stream")):
        return False
    length = lower.get("content-length", "")
    return not (length.isdigit() and int(length) > MAX_BYTES)


def strip_html(s: str) -> str:
    return " ".join(html.unescape(re.sub(r"<[^>]+>", "", s or "")).split())


def meta_value(meta: dict, key: str) -> str:
    return strip_html(str((meta.get(key) or {}).get("value", "")))


def strip_query(url: str) -> str:
    """The API appends utm_* tracking parameters to upload URLs."""
    return url.split("?", 1)[0]


BINOMIAL = r"[A-Z][a-z]+ [a-z]{3,}(?: [a-z]{3,})?"


def scientific_name(title: str, categories: str):
    """A Latin name only when Commons categories back it up; otherwise None."""
    cats = [c.strip() for c in categories.split("|") if c.strip()]
    title = title.replace("_", " ")
    candidates = re.findall(r"\((%s)\)" % BINOMIAL, title)
    lead = re.match(r"(%s)(?= - |\.[A-Za-z0-9]+$|$)" % BINOMIAL, title)
    if lead:
        candidates.append(lead.group(1))
    for name in candidates:
        if name in cats or f"Audio files of {name}" in cats:
            return name
    for cat in cats:
        m = re.fullmatch(r"Audio files of (%s)" % BINOMIAL, cat)
        if m and m.group(1).split()[1] not in {"sounds", "files", "recorded"}:
            return m.group(1)
    return None


def human_name(raw: str, scientific=None, fallback: str = "Mystery sound") -> str:
    """Turn a file name or upload title into something a person would say."""
    s = re.sub(r"\.(ogg|oga|opus|wav|mp3|flac|m4a|aac)$", "", raw.strip(), flags=re.I)
    s = s.replace("_", " ")
    s = re.sub(r"^\d{4,}\s+(?:[a-z0-9]+(?:-[a-z0-9]+)?\s+(?=[a-z]+-))?", "", s)  # Freesound id + user
    s = re.sub(r"\b(?:XC)?\d{5,}\b", " ", s)                  # catalogue numbers
    s = re.sub(r"\b\d{4}-\d{2}-\d{2}\b|\b\d{8}(?: \d{6})?\b", " ", s)  # dates
    if scientific:
        s = re.sub(r"\(\s*%s\s*\)" % re.escape(scientific), " ", s)
        s = re.sub(r"^%s\s+-\s+" % re.escape(scientific), "", s)
    s = re.sub(r"\([^()]*\d[^()]*\)", " ", s)                  # (01), (W1CDR0000523 BD1)
    if " " not in s:
        s = s.replace("-", " ")
    s = " ".join(s.split()).strip(" -,.()") if not s.rstrip().endswith(")") else " ".join(s.split()).strip(" -,.")
    if not any(c.isalpha() for c in s):
        return fallback
    if len(s) > 60:
        s = s[:60].rsplit(" ", 1)[0].rstrip(" -,(")
    return s[0].upper() + s[1:]


def category_pages(category: str):
    """File pages of one category, following API continuation."""
    params = {
        "action": "query", "format": "json", "generator": "categorymembers",
        "gcmtitle": category, "gcmtype": "file", "gcmlimit": "50",
        # videoinfo (not imageinfo) is what lists the MP3 transcodes, as "derivatives".
        "prop": "videoinfo", "viprop": "url|mime|size|extmetadata|derivatives",
        "viextmetadatafilter": "LicenseShortName|LicenseUrl|Artist|Attribution|ObjectName|Categories|Restrictions",
    }
    pages, cont, seen = {}, {}, 0
    for _ in range(20):
        data = api_json(COMMONS_API, {**params, **cont})
        if data is None:
            break
        for key, page in ((data.get("query") or {}).get("pages") or {}).items():
            pages.setdefault(key, {}).update(page)
        cont = data.get("continue") or {}
        if "batchcomplete" in data or not cont:
            seen += len(pages)
            yield from pages.values()
            pages = {}
        if not cont or seen >= MAX_FILES_PER_CATEGORY:
            break
    yield from pages.values()


def commons_files(roots, depth: int, exclude=(), deadline=float("inf")):
    """Breadth-first: yield (title, videoinfo) for audio files under the root categories."""
    queue = [(c, 0) for c in roots]
    seen = set()
    while queue and len(seen) < MAX_CATEGORIES_PER_KEY and time.monotonic() < deadline:
        category, level = queue.pop(0)
        if category in seen:
            continue
        seen.add(category)
        print(f"[commons] {category}")
        for page in category_pages(category):
            info = (page.get("videoinfo") or [None])[0]
            if info:
                yield page["title"], info
        if level < depth:
            sub = api_json(COMMONS_API, {
                "action": "query", "format": "json", "list": "categorymembers",
                "cmtitle": category, "cmtype": "subcat", "cmlimit": "50"})
            for m in ((sub or {}).get("query") or {}).get("categorymembers") or []:
                name = m["title"]
                if not SKIP_SUBCATS.search(name) and not any(x in name for x in exclude):
                    queue.append((name, level + 1))


def known_author(raw: str) -> str:
    """The credit line, or "" when it names nobody."""
    author = strip_html(raw)
    return "" if NO_AUTHOR.match(author) else author


def license_url(lic: str, raw: str = ""):
    """The source's licence link, else the standard Creative Commons deed; None for public domain."""
    if raw.startswith("//"):
        raw = "https:" + raw
    if raw.startswith(("https://", "http://")) and " " not in raw:
        return raw
    parts = re.split(r"[ -]", lic.lower())
    if parts[0] == "cc0":
        return "https://creativecommons.org/publicdomain/zero/1.0/"
    if parts[:2] == ["cc", "by"] and len(parts) > 2:
        port = "".join(p + "/" for p in parts[3:])
        return f"https://creativecommons.org/licenses/by/{parts[2]}/{port}"
    return None


def commons_item(cat_key: str, title: str, info: dict):
    """A catalog entry, or None. The licence is checked before any network request."""
    filename = title.removeprefix("File:")
    ext = filename.rsplit(".", 1)[-1].lower()
    if ext not in PLAYABLE_EXT | OGG_EXT or SKIP_FILES.search(filename):
        return None
    meta = info.get("extmetadata") or {}
    lic = meta_value(meta, "LicenseShortName")
    if not license_allowed(lic):
        return None
    if meta_value(meta, "Restrictions"):  # trademark, personality rights and the like
        return None
    # "Attribution" is the credit line the author asked for; it wins over "Artist".
    author = known_author(meta_value(meta, "Attribution")) or known_author(meta_value(meta, "Artist"))
    if not author:
        if lic.lower().startswith("cc") and not lic.lower().startswith("cc0"):
            return None
        author = "Unknown"
    if SKIP_CATEGORIES.search(meta_value(meta, "Categories")):
        return None
    if (info.get("duration") or 0) > MAX_SECONDS:
        return None
    mp3 = next((d.get("src") for d in info.get("derivatives") or []
                if (d.get("type") or "").startswith("audio/mpeg")), None)
    if mp3:
        url = mp3
    elif ext in PLAYABLE_EXT:
        url = info.get("url")
    else:
        return None
    if not url:
        return None
    url = strip_query(url)
    if url.startswith("//"):
        url = "https:" + url
    if not audio_ok(url):
        return None
    sci = scientific_name(filename, meta_value(meta, "Categories"))
    return {
        "id": "commons-" + hashlib.sha1(filename.encode()).hexdigest()[:12],
        "name": human_name(meta_value(meta, "ObjectName") or filename, sci, fallback=sci or "Mystery sound"),
        "scientificName": sci,
        "category": cat_key,
        "audioURL": url,
        "license": lic,
        "licenseURL": license_url(lic, meta_value(meta, "LicenseUrl")),
        "originalTitle": meta_value(meta, "ObjectName") or filename,
        "author": author,
        "sourceURL": info.get("descriptionurl") or "https://commons.wikimedia.org/wiki/" + urllib.parse.quote(title),
    }


def from_commons(cat_key: str, categories, limit: int, depth: int,
                 seen_ids=None, exclude=(), deadline=float("inf")):
    out = []
    seen_ids = set() if seen_ids is None else seen_ids
    for title, info in commons_files(categories, depth, exclude, deadline):
        if len(out) >= limit or time.monotonic() >= deadline:
            break
        fid = "commons-" + hashlib.sha1(title.removeprefix("File:").encode()).hexdigest()[:12]
        if fid in seen_ids:
            continue
        item = commons_item(cat_key, title, info)
        if item:
            seen_ids.add(fid)
            out.append(item)
    return out


def openverse_license(code: str, version: str) -> str:
    code = (code or "").lower()
    if code == "pdm":
        return "Public domain"
    if code == "cc0":
        return f"CC0 {version}".strip()
    return f"CC {code.upper()} {version}".strip() if code else ""


def from_openverse(cat_key: str, queries, limit: int, seen_ids=None, deadline=float("inf")):
    out = []
    seen_ids = set() if seen_ids is None else seen_ids
    for index, q in enumerate(queries):
        if len(out) >= limit or time.monotonic() >= deadline:
            break
        share = -(-(limit - len(out)) // (len(queries) - index))  # ceiling
        print(f"[openverse] {cat_key}: {q}")
        data = api_json("https://api.openverse.org/v1/audio/", {
            "q": q, "license": "cc0,pdm,by", "page_size": 20})
        taken = 0
        for r in (data or {}).get("results") or []:
            if taken >= share or len(out) >= limit or time.monotonic() >= deadline:
                break
            lic = openverse_license(r.get("license"), r.get("license_version") or "")
            if not license_allowed(lic):
                continue
            url = r.get("url")
            if not url or not url.startswith("https://") or not r.get("id"):
                continue
            path_ext = urllib.parse.urlsplit(url).path.rsplit(".", 1)[-1].lower()
            if (path_ext if path_ext in PLAYABLE_EXT | OGG_EXT else (r.get("filetype") or "").lower()) not in PLAYABLE_EXT:
                continue
            if (r.get("duration") or 0) > MAX_SECONDS * 1000:  # milliseconds
                continue
            author = known_author(r.get("creator") or "")
            if not author and lic.startswith("CC BY"):
                continue
            fid = "openverse-" + r["id"][:12]
            if fid in seen_ids or not audio_ok(url):
                continue
            seen_ids.add(fid)
            taken += 1
            out.append({
                "id": fid,
                "name": human_name(r.get("title") or q, fallback=q),
                "scientificName": None,
                "category": cat_key,
                "audioURL": url,
                "license": lic,
                "licenseURL": license_url(lic, r.get("license_url") or ""),
                "originalTitle": strip_html(r.get("title") or "") or None,
                "author": author or "Unknown",
                "sourceURL": r.get("foreign_landing_url") or url,
            })
    return out


def existing_count() -> int:
    try:
        return len(json.loads(OUT.read_text())["sounds"])
    except (OSError, ValueError, KeyError, TypeError):
        return 0


def build(cfg: dict, budget: float):
    limit = cfg.get("per_category_limit", 40)
    depth = cfg.get("subcategory_depth", 1)
    keys = [k for k in cfg["commons"] if not k.startswith("_")]
    end = time.monotonic() + budget
    seen_ids, sounds = set(), []
    for index, key in enumerate(keys):
        start = time.monotonic()
        # An equal share of what is left, so early categories cannot starve late ones.
        share = max(0, end - start) / (len(keys) - index)
        queries = cfg.get("openverse", {}).get(key) or []
        cats = cfg["commons"][key]
        got = from_commons(key, cats, limit, depth, seen_ids,
                           cfg.get("exclude_subcategories", {}).get(key, ()),
                           start + share * (0.7 if queries else 1.0))
        if len(got) < limit and queries:
            got += from_openverse(key, queries, limit - len(got), seen_ids, start + share)
        print(f"== {key}: {len(got)} sounds")
        sounds += got
    return sounds


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args(argv)
    cfg = json.loads(SOURCES.read_text())
    sounds = build(cfg, float(os.environ.get("MAX_RUNTIME") or 1080))

    if args.dry_run:
        print(f"total {len(sounds)} (dry run, nothing written)")
        return 0
    if not sounds:
        print("::error::No sounds found; leaving the existing catalog untouched.")
        return 1
    old = existing_count()
    if len(sounds) < old / 2:
        print(f"::warning::Only {len(sounds)} sounds found (existing: {old}); keeping the existing catalog.")
        return 0
    OUT.write_text(json.dumps({"sounds": sounds}, indent=2, ensure_ascii=False) + "\n")
    print(f"wrote {len(sounds)} sounds to {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
