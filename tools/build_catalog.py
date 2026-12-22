#!/usr/bin/env python3
"""Build App/Resources/catalog.json from openly licensed audio.

Keeps ONLY CC0, public domain and CC BY recordings. Anything NC / ND / SA / unknown is
dropped. Every kept file has its audio URL checked (HTTP 200, audio content type) and
must be a format iOS can play (mp3, wav, m4a, flac). Ogg files are kept only if
Wikimedia serves an MP3 transcode that passes the same check.

Usage:
    python3 tools/build_catalog.py            # writes App/Resources/catalog.json
    python3 tools/build_catalog.py --dry-run  # print counts only

Environment:
    CONTACT     contact string for the User-Agent (Wikimedia asks for one)
    OPENVERSE_TOKEN  optional bearer token for api.openverse.org
"""
import argparse
import hashlib
import html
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
UA = "WildEarCatalogBuilder/0.1 (%s)" % os.environ.get("CONTACT", "hobby project; see repo")
COMMONS_API = "https://commons.wikimedia.org/w/api.php"
PLAYABLE_EXT = {"mp3", "wav", "m4a", "flac", "aac"}
OGG_EXT = {"ogg", "oga", "opus"}


def license_allowed(lic: str) -> bool:
    """Mirror of LicensePolicy.isAllowed in App/Models.swift. Keep them in sync."""
    tokens = [t for t in re.split(r"[^a-z0-9]+", lic.lower()) if t]
    if not tokens:
        return False
    if {"nc", "nd", "sa"} & set(tokens):
        return False
    if tokens[0] == "cc0":
        return True
    if "public" in tokens and "domain" in tokens:
        return True
    if tokens[0] == "pd":
        return True
    return len(tokens) >= 2 and tokens[0] == "cc" and tokens[1] == "by"


def http(url: str, method: str = "GET", retries: int = 4):
    delay = 5
    for attempt in range(retries):
        req = urllib.request.Request(url, method=method, headers={"User-Agent": UA})
        token = os.environ.get("OPENVERSE_TOKEN")
        if token and "openverse.org" in url:
            req.add_header("Authorization", "Bearer " + token)
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                return resp.status, dict(resp.headers), (resp.read() if method == "GET" else b"")
        except urllib.error.HTTPError as e:
            if e.code in (429, 503) and attempt < retries - 1:
                wait = int(e.headers.get("Retry-After", delay))
                print(f"  rate limited, waiting {wait}s", file=sys.stderr)
                time.sleep(wait)
                delay *= 2
                continue
            return e.code, {}, b""
        except (urllib.error.URLError, TimeoutError):
            time.sleep(delay)
    return 0, {}, b""


def api_json(base: str, params: dict):
    status, _, body = http(base + "?" + urllib.parse.urlencode(params))
    time.sleep(1.0)  # be polite
    if status != 200:
        return None
    try:
        return json.loads(body)
    except json.JSONDecodeError:
        return None


def audio_ok(url: str) -> bool:
    status, headers, _ = http(url, method="HEAD", retries=2)
    ctype = {k.lower(): v for k, v in headers.items()}.get("content-type", "")
    return status == 200 and ctype.startswith(("audio/", "application/octet-stream"))


def strip_html(s: str) -> str:
    return html.unescape(re.sub(r"<[^>]+>", "", s or "")).strip()


def transcode_mp3_url(filename: str) -> str:
    name = filename.replace(" ", "_")
    h = hashlib.md5(name.encode()).hexdigest()
    quoted = urllib.parse.quote(name)
    return f"https://upload.wikimedia.org/wikipedia/commons/transcoded/{h[0]}/{h[:2]}/{quoted}/{quoted}.mp3"


def commons_files(category: str, depth: int, seen_cats=None):
    """Yield imageinfo dicts for audio files in a category (and subcategories)."""
    seen_cats = seen_cats if seen_cats is not None else set()
    if category in seen_cats:
        return
    seen_cats.add(category)
    params = {
        "action": "query", "format": "json", "generator": "categorymembers",
        "gcmtitle": category, "gcmtype": "file", "gcmlimit": "50",
        "prop": "imageinfo", "iiprop": "url|mime|extmetadata",
        "iiextmetadatafilter": "LicenseShortName|Artist|ObjectName|ImageDescription",
    }
    data = api_json(COMMONS_API, params)
    if data is None:
        print(f"  ! could not read {category}", file=sys.stderr)
        return
    pages = (data.get("query") or {}).get("pages") or {}
    if not pages:
        print(f"  ! {category}: no files (category may not exist)", file=sys.stderr)
    for page in pages.values():
        info = (page.get("imageinfo") or [None])[0]
        if info and (info.get("mime", "").startswith("audio/") or info.get("mime") == "application/ogg"):
            yield page["title"], info
    if depth > 0:
        sub = api_json(COMMONS_API, {
            "action": "query", "format": "json", "list": "categorymembers",
            "cmtitle": category, "cmtype": "subcat", "cmlimit": "20"})
        for m in ((sub or {}).get("query") or {}).get("categorymembers") or []:
            yield from commons_files(m["title"], depth - 1, seen_cats)


def from_commons(cat_key: str, categories, limit: int, depth: int):
    out = []
    for category in categories:
        print(f"[commons] {cat_key}: {category}")
        for title, info in commons_files(category, depth):
            if len(out) >= limit:
                return out
            meta = info.get("extmetadata") or {}
            lic = strip_html((meta.get("LicenseShortName") or {}).get("value", ""))
            if not license_allowed(lic):
                continue
            filename = title.removeprefix("File:")
            ext = filename.rsplit(".", 1)[-1].lower()
            url = info["url"]
            if ext in OGG_EXT:
                url = transcode_mp3_url(filename)
            elif ext not in PLAYABLE_EXT:
                continue
            if not audio_ok(url):
                continue
            name = strip_html((meta.get("ObjectName") or {}).get("value", "")) or filename.rsplit(".", 1)[0]
            out.append({
                "id": "commons-" + hashlib.sha1(filename.encode()).hexdigest()[:12],
                "name": name[:60],
                "scientificName": None,
                "category": cat_key,
                "audioURL": url,
                "license": lic,
                "author": strip_html((meta.get("Artist") or {}).get("value", "")) or "Unknown",
                "sourceURL": info.get("descriptionurl") or "https://commons.wikimedia.org/wiki/" + urllib.parse.quote(title),
            })
    return out


def from_openverse(cat_key: str, queries, limit: int):
    out = []
    for q in queries:
        print(f"[openverse] {cat_key}: {q}")
        data = api_json("https://api.openverse.org/v1/audio/", {
            "q": q, "license": "cc0,pdm,by", "page_size": 20})
        for r in (data or {}).get("results") or []:
            if len(out) >= limit:
                return out
            lic = (r.get("license") or "").upper()
            ver = r.get("license_version") or ""
            lic_name = "Public domain" if lic == "PDM" else f"CC {lic} {ver}".strip()
            if not license_allowed(lic_name):
                continue
            if (r.get("filetype") or "").lower() not in PLAYABLE_EXT:
                continue
            url = r.get("url")
            if not url or not audio_ok(url):
                continue
            out.append({
                "id": "openverse-" + r["id"][:12],
                "name": (r.get("title") or q)[:60],
                "scientificName": None,
                "category": cat_key,
                "audioURL": url,
                "license": lic_name,
                "author": r.get("creator") or "Unknown",
                "sourceURL": r.get("foreign_landing_url") or url,
            })
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    cfg = json.loads(SOURCES.read_text())
    limit = cfg.get("per_category_limit", 40)
    depth = cfg.get("subcategory_depth", 1)

    sounds = []
    for cat_key, cats in cfg["commons"].items():
        if cat_key.startswith("_"):
            continue
        got = from_commons(cat_key, cats, limit, depth)
        queries = cfg.get("openverse", {}).get(cat_key) or []
        if len(got) < limit and queries:
            got += from_openverse(cat_key, queries, limit - len(got))
        print(f"== {cat_key}: {len(got)} sounds")
        sounds += got

    if args.dry_run:
        print(f"total {len(sounds)} (dry run, nothing written)")
        return 0
    if not sounds:
        print("No sounds found; leaving the existing catalog untouched.", file=sys.stderr)
        return 1
    OUT.write_text(json.dumps({"sounds": sounds}, indent=2, ensure_ascii=False) + "\n")
    print(f"wrote {len(sounds)} sounds to {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
