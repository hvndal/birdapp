#!/usr/bin/env python3
"""Build App/Resources/catalog.json from the iNaturalist API.

One recording per species. Only CC0 and CC BY sounds and photos are kept, every
audio file is downloaded once and checked with ffprobe/ffmpeg, and country,
continent, time of day and tier are worked out as described in
docs/DATA_SOURCES.md.

Usage:
    python3 tools/build_inat_catalog.py                  # build and write the catalog
    python3 tools/build_inat_catalog.py --cache DIR      # where responses are kept
    python3 tools/build_inat_catalog.py --dry-run        # print the report only

Needs Python 3.9+, ffmpeg and ffprobe. Every API response and audio verdict is
cached, so an interrupted run carries on where it stopped. Delete the cache (or
pass --refresh) to fetch fresh data.
"""
import argparse
import collections
import hashlib
import http.client
import json
import math
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "App" / "Resources" / "catalog.json"
OVERRIDES = Path(__file__).with_name("photo_overrides.json")
WORLD = ROOT / "App" / "Resources" / "world.json"
UA = "WildEar/0.2 (+https://github.com/hvndal/birdapp)"
API = "https://api.inaturalist.org/v1"
API_HOST = "api.inaturalist.org"

# iNaturalist asks for at most 60 requests a minute and 10,000 a day, and may
# block media downloads over 5 GB an hour or 24 GB a day. Stay under all four.
MIN_INTERVAL = {API_HOST: 1.1, "static.inaturalist.org": 1.0}
DEFAULT_INTERVAL = 0.5
API_DAILY_CAP = 9000
MEDIA_HOUR_CAP = 4_000_000_000
MEDIA_DAY_CAP = 20_000_000_000

MAX_AUDIO_BYTES = 4_000_000
MIN_SECONDS, MAX_SECONDS = 2.0, 120.0
MIN_PEAK_DB, MIN_MEAN_DB = -30.0, -58.0
MAX_SILENT_FRACTION = 0.93
COAST_DEGREES = 0.5
PASS_SHARE = 0.3
# No category gives up more than this much of itself to the paywall.
CATEGORY_PASS_CAP = 0.5

LAND = ["africa", "asia", "europe", "north-america", "oceania", "south-america"]
CONTINENT_PLACES = {"africa": 97392, "asia": 97395, "europe": 97391,
                    "north-america": 97394, "oceania": 97393, "south-america": 97389}
GROUPS = {"birds": "Aves", "frogs": "Amphibia", "mammals": "Mammalia",
          "insects": "Insecta", "arachnids": "Arachnida"}
TARGETS = {"birds": 110, "frogs": 30, "mammals": 22, "insects": 30, "arachnids": 1000}
# Countries shown region by region get extra birds of their own: code -> (place id, continent, how many).
SPOTLIGHTS = {
    "IN": (6681, "asia", 120),
    "AR": (7190, "south-america", 93),
    "AU": (6744, "oceania", 44),
    "BR": (6878, "south-america", 78),
    "CA": (6712, "north-america", 99),
    "CN": (6903, "asia", 128),
    "CO": (7196, "south-america", 126),
    "DE": (7207, "europe", 118),
    "ES": (6774, "europe", 122),
    "FR": (6753, "europe", 125),
    "GB": (6857, "europe", 102),
    "IT": (6973, "europe", 118),
    "JP": (6737, "asia", 114),
    "MX": (6793, "north-america", 128),
    "PE": (7513, "south-america", 129),
    "US": (1, "north-america", 54),
    "ZA": (6986, "africa", 48),
}
CATEGORY_ORDER = ["birds", "mammals", "animals", "insects", "arachnids", "frogs", "ocean"]

CETACEA, PINNIPEDS = 152871, 372843
OCEAN_TARGET = 30
# River dolphins are cetaceans but live on a continent, so they stay land mammals.
FRESHWATER = {41472}
HUMAN = 43584

# (English name, taxa to try in order, species the taxon belongs to)
DOMESTIC = [
    ("Dog", [47144], 47144), ("Cat", [118552], 118552), ("Cow", [74113], 74113),
    ("Sheep", [121578], 121578), ("Goat", [123070], 123070), ("Horse", [209233], 209233),
    ("Pig", [324492], 42134), ("Donkey", [148030], 148030), ("Chicken", [505478], 882),
    ("Duck", [236935], 6930), ("Goose", [120479], 7018), ("Turkey", [524794, 906], 906),
]

# Well-known animals: tried first, and always free.
ICONIC = frozenset("""
Panthera leo|Loxodonta africana|Crocuta crocuta|Hippopotamus amphibius|Pan troglodytes|Gorilla gorilla|
Gorilla beringei|Equus quagga|Icthyophaga vocifer|Haliaeetus vocifer|Bostrychia hagedash|Numida meleagris|
Balearica regulorum|Struthio camelus|Psittacus erithacus|Spheniscus demersus|Lemur catta|Indri indri|
Papio ursinus|Xenopus laevis|Upupa africana|Elephas maximus|Panthera tigris|Ailuropoda melanoleuca|
Hylobates lar|Macaca mulatta|Semnopithecus entellus|Pavo cristatus|Buceros bicornis|Eudynamys scolopaceus|
Grus japonensis|Horornis diphone|Cuculus canorus|Luscinia megarhynchos|Strix aluco|Erithacus rubecula|
Turdus merula|Cervus elaphus|Capreolus capreolus|Vulpes vulpes|Alauda arvensis|Hyla arborea|Bufo bufo|
Gryllus campestris|Apis mellifera|Canis latrans|Canis lupus|Gavia immer|Cardinalis cardinalis|
Cyanocitta cristata|Bubo virginianus|Haliaeetus leucocephalus|Alces alces|Cervus canadensis|
Lithobates catesbeianus|Pseudacris crucifer|Turdus migratorius|Strix varia|Megascops asio|
Dacelo novaeguineae|Phascolarctos cinereus|Gymnorhina tibicen|Menura novaehollandiae|
Prosthemadera novaeseelandiae|Nestor notabilis|Cacatua galerita|Ninox novaeseelandiae|Ramphastos toco|
Ara macao|Ara ararauna|Pitangus sulphuratus|Furnarius rufus|Vanellus chilensis|Harpia harpyja|
Alouatta caraya|Alouatta palliata|Alouatta seniculus|Megaptera novaeangliae|Orcinus orca|
Physeter macrocephalus|Zalophus californianus|Tursiops truncatus|Delphinapterus leucas
""".replace("\n", "").split("|"))

# Farm animal names where iNaturalist's means something else: "feral donkey",
# "African wild ass" and "bull". Everything else is iNaturalist's own.
NAME_FIXES = {148030: {"nl": "Ezel", "fi": "aasi"}, 74113: {"it": "Mucca"}}

# Catalog language -> (iNaturalist locale, preferred place for regional names)
LOCALES = {
    "ja": ("ja", None), "de": ("de", None), "fr": ("fr", 6753), "ko": ("ko", None),
    "zh-Hans": ("zh-CN", None), "zh-Hant": ("zh-TW", None), "es": ("es", 6774),
    "pt-BR": ("pt-BR", 6878), "it": ("it", None), "nl": ("nl", None), "sv": ("sv", None),
    "nb": ("nb", None), "da": ("da", None), "fi": ("fi", None), "he": ("he", None),
}
# A name in these languages must use their script, or it is a fallback.
SCRIPTS = {"ja": r"[\u3040-\u30ff\u4e00-\u9fff]", "ko": r"[\uac00-\ud7a3]",
           "zh-Hans": r"[\u3400-\u9fff]", "zh-Hant": r"[\u3400-\u9fff]", "he": r"[\u0590-\u05ff]"}

LICENSES = {"cc0": "CC0", "cc-by": "CC BY 4.0", "pd": "Public domain"}
LICENSE_URLS = {"CC0": "https://creativecommons.org/publicdomain/zero/1.0/",
                "CC BY 4.0": "https://creativecommons.org/licenses/by/4.0/",
                "Public domain": "https://creativecommons.org/publicdomain/mark/1.0/"}
# The whole string must match. Mirrors LicensePolicy in App/Core/Models.swift.
LICENSE_OK = re.compile(
    r"cc0([ -]1\.0)?|public domain|pd|cc[ -]by[ -][1-4]\.[0-9]([ -](?!nc|nd|sa)([a-z]{2}|igo|scotland))?",
    re.I)
PUBLIC_DOMAIN = re.compile(r"cc0([ -]1\.0)?|public domain|pd", re.I)
AUDIO_EXT = {"mp3", "m4a", "wav"}


class CapReached(Exception):
    """A daily limit was hit. Run again tomorrow; the cache keeps the progress."""


class Unavailable(Exception):
    """A request kept failing. Nothing is cached for it."""


def license_allowed(lic: str) -> bool:
    return LICENSE_OK.fullmatch(lic or "") is not None


def license_name(code) -> "str | None":
    """iNaturalist licence code -> catalog licence, or None when it may not ship."""
    name = LICENSES.get((code or "").lower())
    return name if name and license_allowed(name) else None


def time_of_day(observed_at) -> "str | None":
    """dawn 4-9, day 9-18, night 18-4, from the local hour of the observation."""
    match = re.match(r"\d{4}-\d{2}-\d{2}T(\d{2}):", observed_at or "")
    if not match:
        return None
    hour = int(match.group(1))
    if 4 <= hour < 9:
        return "dawn"
    return "day" if 9 <= hour < 18 else "night"


# ---------------------------------------------------------------- geography

def in_ring(lon, lat, ring) -> bool:
    inside = False
    j = len(ring) - 1
    for i in range(len(ring)):
        ax, ay = ring[i]
        bx, by = ring[j]
        if (ay > lat) != (by > lat) and lon < (bx - ax) * (lat - ay) / (by - ay) + ax:
            inside = not inside
        j = i
    return inside


def segment_distance(lon, lat, a, b, squeeze) -> float:
    """Degrees from a point to a segment; longitudes are scaled by cos(latitude)."""
    ax, ay = (a[0] - lon) * squeeze, a[1] - lat
    dx, dy = (b[0] - a[0]) * squeeze, b[1] - a[1]
    length = dx * dx + dy * dy
    t = max(0.0, min(1.0, -(ax * dx + ay * dy) / length)) if length else 0.0
    return math.hypot(ax + t * dx, ay + t * dy)


class World:
    def __init__(self, data: dict):
        self.countries = []
        for country in data["countries"]:
            xs = [p[0] for ring in country["rings"] for p in ring]
            ys = [p[1] for ring in country["rings"] for p in ring]
            self.countries.append((country, (min(xs), min(ys), max(xs), max(ys))))

    def locate(self, lon, lat, coast=COAST_DEGREES) -> "dict | None":
        """The country containing the point, else the nearest one within `coast` degrees."""
        squeeze = max(0.1, math.cos(math.radians(lat)))
        reach = coast / squeeze
        near = [(c, box) for c, box in self.countries
                if box[0] - reach <= lon <= box[2] + reach and box[1] - coast <= lat <= box[3] + coast]
        # Entries are drawn largest first, so enclaves are hit by testing from the end.
        for country, _ in reversed(near):
            if any(in_ring(lon, lat, ring) for ring in country["rings"]):
                return country
        best, best_distance = None, coast
        for country, _ in near:
            for ring in country["rings"]:
                for i in range(len(ring) - 1):
                    distance = segment_distance(lon, lat, ring[i], ring[i + 1], squeeze)
                    if distance <= best_distance:
                        best, best_distance = country, distance
        return best


# ---------------------------------------------------------------- network

class Client:
    """Polite, cached HTTP. One request at a time, spaced per host."""

    def __init__(self, cache: Path, refresh=False, opener=None, sleep=None, clock=None):
        self.cache = Path(cache)
        self.refresh = refresh
        self.opener = opener or urllib.request.urlopen
        self.sleep, self.clock = sleep or time.sleep, clock or time.time
        self.last = {}
        for sub in ("api", "head", "audio"):
            (self.cache / sub).mkdir(parents=True, exist_ok=True)

    # -- bookkeeping

    def _wait(self, host: str):
        gap = self.last.get(host, 0) + MIN_INTERVAL.get(host, DEFAULT_INTERVAL) - self.clock()
        if gap > 0:
            self.sleep(gap)
        self.last[host] = self.clock()

    def _count_api_request(self):
        path = self.cache / ("requests-%s" % time.strftime("%Y-%m-%d", time.gmtime(self.clock())))
        count = int(path.read_text() or 0) if path.exists() else 0
        if count >= API_DAILY_CAP:
            raise CapReached("%d API requests today" % count)
        path.write_text(str(count + 1))

    def _media_log(self):
        path = self.cache / "media-bytes.log"
        if not path.exists():
            return []
        rows = [line.split() for line in path.read_text().splitlines()]
        return [(float(t), int(n)) for t, n in rows if float(t) > self.clock() - 86400]

    def _media_room(self):
        while True:
            log = self._media_log()
            if sum(n for _, n in log) >= MEDIA_DAY_CAP:
                raise CapReached("daily media allowance used")
            if sum(n for t, n in log if t > self.clock() - 3600) < MEDIA_HOUR_CAP:
                return
            print("  media allowance for this hour used, pausing 5 minutes", flush=True)
            self.sleep(300)

    def _count_media(self, size: int):
        with (self.cache / "media-bytes.log").open("a") as f:
            f.write("%f %d\n" % (self.clock(), size))

    # -- requests

    def request(self, url: str, method="GET", max_bytes=None, retries=5):
        """(status, headers, body). body is None when the file is over max_bytes."""
        host = urllib.parse.urlsplit(url).netloc
        delay = 5
        status = 0
        for attempt in range(retries):
            self._wait(host)
            if host == API_HOST:
                self._count_api_request()
            req = urllib.request.Request(url, method=method, headers={"User-Agent": UA})
            try:
                with self.opener(req, timeout=60) as resp:
                    headers = {k.lower(): v for k, v in resp.headers.items()}
                    if method != "GET":
                        return resp.status, headers, b""
                    length = headers.get("content-length", "")
                    if max_bytes is None:
                        return resp.status, headers, resp.read()
                    if length.isdigit() and int(length) > max_bytes:
                        return resp.status, headers, None
                    body = resp.read(max_bytes + 1)
                    return resp.status, headers, None if len(body) > max_bytes else body
            except urllib.error.HTTPError as e:
                status = e.code
                if status not in (429, 500, 502, 503, 504):
                    return status, {}, b""
                retry = (e.headers or {}).get("Retry-After", "")
                wait = min(int(retry), 600) if str(retry).isdigit() else delay
            except (OSError, http.client.HTTPException):
                wait = delay
            if attempt < retries - 1:
                print("  retrying %s in %ds (status %s)" % (host, wait, status), flush=True)
                self.sleep(wait)
                delay *= 3
        raise Unavailable("%s %s kept failing (status %s)" % (method, url, status))

    def api(self, path: str, **params) -> dict:
        query = urllib.parse.urlencode({k: v for k, v in sorted(params.items()) if v is not None})
        url = "%s/%s%s" % (API, path, "?" + query if query else "")
        cached = self.cache / "api" / (hashlib.sha1(url.encode()).hexdigest() + ".json")
        if cached.exists() and not self.refresh:
            return json.loads(cached.read_text())
        status, _, body = self.request(url)
        if status != 200:
            raise Unavailable("HTTP %s from %s" % (status, url))
        data = json.loads(body)
        cached.write_text(json.dumps(data))
        return data

    def image_ok(self, url: str) -> bool:
        cached = self.cache / "head" / hashlib.sha1(url.encode()).hexdigest()
        if cached.exists() and not self.refresh:
            return cached.read_text() == "1"
        try:
            status, headers, _ = self.request(url, method="HEAD", retries=3)
        except Unavailable:
            return False
        ok = status == 200 and headers.get("content-type", "").startswith("image/")
        cached.write_text("1" if ok else "0")
        return ok

    def media(self, url: str):
        self._media_room()
        status, headers, body = self.request(url, max_bytes=MAX_AUDIO_BYTES, retries=3)
        if body:
            self._count_media(len(body))
        return status, headers, body


# ---------------------------------------------------------------- audio

def analyze_audio(path: Path) -> dict:
    """Duration, codec and loudness of a file, measured on what people can hear."""
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-protocol_whitelist", "file", "-show_entries",
         "format=duration,format_name:stream=codec_type,codec_name", "-of", "json", str(path)],
        capture_output=True, text=True, timeout=120)
    data = json.loads(probe.stdout or "{}")
    codec = next((s.get("codec_name") for s in data.get("streams", [])
                  if s.get("codec_type") == "audio"), None)
    info = {"codec": codec, "format": (data.get("format") or {}).get("format_name", ""),
            "duration": float((data.get("format") or {}).get("duration") or 0)}
    if not codec or not MIN_SECONDS <= info["duration"] <= MAX_SECONDS:
        return info
    # Resampling to 32 kHz drops ultrasound and the high-pass drops rumble, so a
    # bat or elephant file that would sound silent on a phone measures as silent.
    out = subprocess.run(
        ["ffmpeg", "-nostdin", "-hide_banner", "-protocol_whitelist", "file", "-i", str(path),
         "-map", "0:a:0", "-af",
         "aresample=32000,highpass=f=100,silencedetect=noise=-50dB:d=1,volumedetect",
         "-f", "null", "-"], capture_output=True, text=True, errors="replace", timeout=300).stderr
    for key in ("mean_volume", "max_volume"):
        match = re.search(key + r": (-?[\d.]+|-inf) dB", out)
        info[key] = float(match.group(1)) if match else float("-inf")
    silent = sum(float(x) for x in re.findall(r"silence_duration: ([\d.]+)", out))
    info["silent"] = min(1.0, silent / info["duration"])
    return info


def audio_problem(info: dict, ext: str) -> "str | None":
    """Why a recording is not good enough, or None."""
    codec = info.get("codec") or ""
    fits = {"mp3": codec == "mp3", "m4a": codec in ("aac", "alac"),
            "wav": codec.startswith("pcm_") or codec == "adpcm_ima_wav"}
    if not fits.get(ext):
        return "codec %s in .%s" % (codec or "none", ext)
    if not MIN_SECONDS <= info.get("duration", 0) <= MAX_SECONDS:
        return "duration"
    if info.get("max_volume", float("-inf")) < MIN_PEAK_DB or info.get("mean_volume", float("-inf")) < MIN_MEAN_DB:
        return "too quiet"
    if info.get("silent", 0) > MAX_SILENT_FRACTION:
        return "mostly silence"
    return None


def audio_ext(url: str) -> str:
    return urllib.parse.urlsplit(url).path.rsplit(".", 1)[-1].lower()


def check_audio(client: Client, sound: dict) -> "dict | None":
    """Download one iNaturalist sound and judge it. The verdict is cached."""
    cached = client.cache / "audio" / ("%d.json" % sound["id"])
    if cached.exists() and not client.refresh:
        verdict = json.loads(cached.read_text())
        return verdict if verdict["ok"] else None
    full = sound["file_url"]
    bare = full.split("?", 1)[0]
    verdict = None
    # Drop the cache-buster query when the file is served without it.
    for url in dict.fromkeys([bare, full]):
        try:
            status, _, body = client.media(url)
        except Unavailable as e:
            print("  ! %s" % e, flush=True)
            return None
        if status != 200:
            verdict = {"ok": False, "reason": "HTTP %s" % status}
            continue
        if body is None:
            verdict = {"ok": False, "reason": "over 4 MB"}
            break
        ext = audio_ext(url)
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / ("sound." + ext)
            path.write_bytes(body)
            try:
                info = analyze_audio(path)
            except (subprocess.TimeoutExpired, ValueError):
                info = {}
        reason = audio_problem(info, ext)
        verdict = dict(info, ok=reason is None, reason=reason, url=url, size=len(body),
                       md5=hashlib.md5(body).hexdigest())
        break
    cached.write_text(json.dumps(verdict))
    return verdict if verdict["ok"] else None


# ---------------------------------------------------------------- choosing recordings

def person_name(user: dict) -> str:
    name = " ".join((user.get("name") or "").split())
    return name if name and "@" not in name else (user.get("login") or "")


def sound_candidates(observations, domestic=False, prefer_cc0=False):
    """(observation, sound) pairs that may be used, best first."""
    out = []
    for obs in observations:
        if obs.get("captive") and not domestic:
            continue
        agree = obs.get("num_identification_agreements") or 0
        disagree = obs.get("num_identification_disagreements") or 0
        if disagree and disagree >= agree:
            continue
        for sound in obs.get("sounds") or []:
            url = sound.get("file_url") or ""
            if (not license_name(sound.get("license_code")) or audio_ext(url) not in AUDIO_EXT
                    or sound.get("hidden") or sound.get("flags") or not url.startswith("https://")):
                continue
            score = agree + 2 * (obs.get("faves_count") or 0) - 2 * disagree
            key = (
                (not obs.get("captive")) if domestic else 0,
                (sound["license_code"].lower() != "cc0") if prefer_cc0 else 0,
                -score,
                audio_ext(url) == "wav",  # usually too large
            )
            out.append((key, len(out), obs, sound))
    out.sort(key=lambda row: row[:2])
    return [(obs, sound) for _, _, obs, sound in out]


def place_of(world: World, obs: dict):
    """(lat, lon, country or None) from the public coordinates."""
    coords = (obs.get("geojson") or {}).get("coordinates")
    if not coords:
        return None, None, None
    lon, lat = float(coords[0]), float(coords[1])
    return round(lat, 2), round(lon, 2), world.locate(lon, lat)


def pick_recording(client: Client, world: World, candidates, continent=None,
                   need_country=False, max_tries=6, heard=frozenset()):
    """The first good recording, or a better one among the next two. None if all fail.

    `continent` rejects observations that the app's map puts somewhere else.
    `heard` holds the hashes of files already in the catalog: one recording of
    two species would make both cards sound the same.
    """
    best, tries, extra = None, 0, 0
    for obs, sound in candidates:
        if tries >= max_tries or extra > 2:
            break
        author = person_name(obs.get("user") or {})
        lat, lon, country = place_of(world, obs)
        if not author or ((continent or need_country) and country is None):
            continue
        if continent and country["continent"] != continent:
            continue
        if best:
            extra += 1
        tries += 1
        verdict = check_audio(client, sound)
        if not verdict or verdict.get("md5") in heard:
            continue
        found = {"obs": obs, "sound": sound, "verdict": verdict, "author": author,
                 "lat": lat, "lon": lon, "country": country}
        clear = verdict.get("max_volume", -99) >= -18 and 3 <= verdict.get("duration", 0) <= 60
        if clear:
            return found
        if best is None or verdict.get("max_volume", -99) > best["verdict"].get("max_volume", -99):
            best = found
    return best


def make_entry(found: dict, taxon_id: int, name: str, scientific: str, category: str, continent: str) -> dict:
    obs, sound, country = found["obs"], found["sound"], found["country"]
    lic = license_name(sound["license_code"])
    return {
        "id": "inat-%d" % sound["id"], "taxonId": taxon_id, "name": name, "names": {},
        "scientificName": scientific, "category": category, "continent": continent,
        # Sea animals stay at sea, even when recorded from a beach.
        "country": country["code"] if country and category != "ocean" else None,
        "lat": found["lat"], "lon": found["lon"],
        "timeOfDay": time_of_day(obs.get("time_observed_at")),
        "tier": "free",
        "audioURL": found["verdict"]["url"],
        "license": lic, "author": found["author"],
        "sourceURL": "https://www.inaturalist.org/observations/%d" % obs["id"],
        "licenseURL": LICENSE_URLS[lic], "originalTitle": None, "photo": None,
    }


# ---------------------------------------------------------------- species

def english_name(taxon: dict) -> "str | None":
    name = " ".join((taxon.get("preferred_common_name") or "").split())
    if not name or name.casefold() == (taxon.get("name") or "").casefold():
        return None
    return name[0].upper() + name[1:]


def species_counts(client: Client, **params):
    """Species with open-licensed research grade sounds, most recorded first."""
    out, page = [], 1
    while True:
        data = client.api("observations/species_counts", sounds="true", sound_license="cc0,cc-by",
                          quality_grade="research", hrank="species", lrank="species",
                          locale="en", per_page=500, page=page, **params)
        for row in data["results"]:
            taxon = row["taxon"]
            name = english_name(taxon)
            if not name or taxon.get("rank") != "species" or taxon.get("extinct") or taxon["id"] == HUMAN:
                continue
            out.append({
                "id": taxon["id"], "name": name, "scientific": taxon["name"], "count": row["count"],
                "familiarity": taxon.get("observations_count") or 0,
                "introduced": taxon.get("preferred_establishment_means") == "introduced",
                "ancestors": set(taxon.get("ancestor_ids") or []),
            })
        if page * 500 >= data["total_results"] or not data["results"]:
            return out
        page += 1


def is_marine(species: dict) -> bool:
    return species["id"] not in FRESHWATER and bool(species["ancestors"] & {CETACEA, PINNIPEDS})


def home_continents(pools: dict) -> dict:
    """taxon id -> the one continent it belongs to (most recorded, native first)."""
    best = {}
    for order, continent in enumerate(LAND):
        for (where, _), pool in pools.items():
            if where != continent:
                continue
            for s in pool:
                rank = (s["count"] * (0.2 if s["introduced"] else 1), -order)
                if s["id"] not in best or rank > best[s["id"]][0]:
                    best[s["id"]] = (rank, continent)
    return {taxon: continent for taxon, (_, continent) in best.items()}


def observations_for(client: Client, taxon_id: int, **params):
    return client.api("observations", taxon_id=taxon_id, sounds="true", sound_license="cc0,cc-by",
                      order_by="votes", locale="en", **params)["results"]


def build_domestic(client: Client, world: World):
    """Farm and pet animals: captive observations first, any quality grade."""
    entries, taken, heard = [], set(), set()
    for name, taxa, species_id in DOMESTIC:
        for taxon_id in taxa:
            observations = observations_for(client, taxon_id, captive="true", per_page=60)
            if taxon_id != 906:  # a wild turkey is not a farm turkey
                observations += [o for o in observations_for(client, taxon_id, per_page=60)
                                 if not o.get("captive")]
            found = pick_recording(client, world, sound_candidates(observations, domestic=True),
                                   need_country=True, max_tries=10, heard=heard)
            if found:
                heard.add(found["verdict"].get("md5"))
                scientific = client.api("taxa/%d" % taxon_id, locale="en")["results"][0]["name"]
                entries.append(make_entry(found, taxon_id, name, scientific, "animals",
                                          found["country"]["continent"]))
                taken.update((taxon_id, species_id))
                print("  animals: %s" % name, flush=True)
                break
        else:
            print("  animals: no usable recording for %s" % name, flush=True)
    return entries, taken, heard


def add_species(client, world, entries, used, names, heard, species, category, continent, prefer_cc0,
                place_id=None):
    """Try one species; append its entry and return True when it has a good recording."""
    if species["id"] in used or species["name"].casefold() in names:
        return False
    place = place_id or CONTINENT_PLACES.get(continent)
    try:
        observations = observations_for(client, species["id"], place_id=place,
                                        quality_grade="research", per_page=30)
    except Unavailable as e:
        print("  ! %s" % e, flush=True)
        return False
    iconic = species["scientific"] in ICONIC
    candidates = sound_candidates(observations, prefer_cc0=prefer_cc0 and not iconic)
    found = pick_recording(client, world, candidates, continent=continent if place else None, heard=heard)
    if not found:
        return False
    heard.add(found["verdict"].get("md5"))
    entries.append(make_entry(found, species["id"], species["name"], species["scientific"],
                              category, continent))
    used.add(species["id"])
    names.add(species["name"].casefold())
    return True


def build_entries(client: Client, world: World, targets=TARGETS, ocean_target=OCEAN_TARGET):
    print("== farm and pet animals", flush=True)
    entries, used, heard = build_domestic(client, world)
    names = {e["name"].casefold() for e in entries}
    familiarity = {e["taxonId"]: math.inf for e in entries}

    print("== species lists", flush=True)
    pools = {}
    for continent in LAND:
        for category, iconic_group in GROUPS.items():
            found = species_counts(client, place_id=CONTINENT_PLACES[continent], iconic_taxa=iconic_group)
            pools[continent, category] = [s for s in found if not is_marine(s) and s["id"] not in used]
            print("  %s %s: %d species" % (continent, category, len(pools[continent, category])), flush=True)
    homes = home_continents(pools)
    have = collections.Counter()

    def fill(continent, category, pool):
        for species in pool:
            if have[continent, category] >= targets.get(category, 0):
                break
            # The less familiar half is where a CC0 recording is worth most (it can be paid).
            prefer = have[continent, category] >= targets[category] // 2
            if add_species(client, world, entries, used, names, heard, species, category, continent, prefer):
                familiarity[species["id"]] = math.inf if species["scientific"] in ICONIC else species["familiarity"]
                have[continent, category] += 1
                if have[continent, category] % 5 == 0:
                    print("  %s %s: %d" % (continent, category, have[continent, category]), flush=True)

    def order(pool):
        return sorted(pool, key=lambda s: (s["scientific"] not in ICONIC, -s["count"], s["scientific"]))

    for (continent, category), pool in pools.items():
        print("== %s %s" % (continent, category), flush=True)
        fill(continent, category, order([s for s in pool if homes[s["id"]] == continent]))
    # Groups still short may borrow species that their home continent did not take.
    for (continent, category), pool in pools.items():
        if have[continent, category] < min(targets.get(category, 0), len(pool)):
            print("== %s %s (second pass)" % (continent, category), flush=True)
            fill(continent, category, order([s for s in pool if not s["introduced"]]))

    for code, (place_id, continent, extra) in SPOTLIGHTS.items():
        print("== spotlight %s" % code, flush=True)
        added = 0
        for species in order(species_counts(client, place_id=place_id, iconic_taxa="Aves")):
            if added >= extra:
                break
            if add_species(client, world, entries, used, names, heard, species, "birds", continent,
                           added >= extra // 2, place_id=place_id):
                familiarity[species["id"]] = math.inf if species["scientific"] in ICONIC else species["familiarity"]
                added += 1
                if added % 10 == 0:
                    print("  %s birds: %d" % (code, added), flush=True)

    print("== ocean", flush=True)
    marine = [s for taxon in (CETACEA, PINNIPEDS) for s in species_counts(client, taxon_id=taxon)]
    count = 0
    for species in order([s for s in marine if s["id"] not in FRESHWATER]):
        if count >= ocean_target:
            break
        if add_species(client, world, entries, used, names, heard, species, "ocean", "ocean", False):
            familiarity[species["id"]] = math.inf if species["scientific"] in ICONIC else species["familiarity"]
            count += 1
    return entries, familiarity


# ---------------------------------------------------------------- names and photos

def usable_name(lang: str, value, english: str, scientific: str) -> "str | None":
    name = " ".join((value or "").split())
    if not name or name.casefold() in (english.casefold(), scientific.casefold()):
        return None
    if lang in SCRIPTS and not re.search(SCRIPTS[lang], name):
        return None
    return name


def taxa_by_id(client: Client, ids, locale: str, place=None) -> dict:
    out = {}
    ids = sorted(ids)
    for start in range(0, len(ids), 30):
        chunk = ",".join(map(str, ids[start:start + 30]))
        data = client.api("taxa/" + chunk, locale=locale, preferred_place_id=place)
        out.update({t["id"]: t for t in data["results"]})
    return out


def add_names(client: Client, entries, english_taxa: dict):
    ids = [e["taxonId"] for e in entries]
    for lang, (locale, place) in LOCALES.items():
        print("== names %s" % lang, flush=True)
        taxa = taxa_by_id(client, ids, locale, place)
        for entry in entries:
            english = (english_taxa.get(entry["taxonId"]) or {}).get("preferred_common_name") or entry["name"]
            value = (taxa.get(entry["taxonId"]) or {}).get("preferred_common_name")
            name = NAME_FIXES.get(entry["taxonId"], {}).get(lang) or usable_name(
                lang, value, english, entry["scientificName"])
            if name and name.casefold() != entry["name"].casefold():
                entry["names"][lang] = name


def photo_from(photo: dict, fallback_author="") -> "dict | None":
    """A catalog photo record, or None when the licence or credit is not enough."""
    lic = license_name(photo.get("license_code"))
    url = photo.get("medium_url") or photo.get("url") or ""
    url = re.sub(r"/(square|thumb|small|large|original)\.", "/medium.", url).split("?", 1)[0]
    if not lic or not url.startswith("https://") or photo.get("hidden") or photo.get("flags"):
        return None
    author = photo.get("attribution_name")
    if not author:
        match = re.match(r"\(c\) (.+?), ", photo.get("attribution") or "")
        author = match.group(1) if match else fallback_author
    author = " ".join((author or "").split())
    if "@" in author:
        author = fallback_author
    if not author:
        if lic != "CC0":
            return None
        author = "Unknown"
    return {"url": url, "license": lic, "author": author,
            "sourceURL": "https://www.inaturalist.org/photos/%d" % photo["id"]}


def pick_photo(client: Client, taxon_id: int, taxon: dict) -> "dict | None":
    """The taxon's curated photos first, then a well-liked observation photo."""
    curated = [row.get("photo") or {} for row in taxon.get("taxon_photos") or []]
    for photo in [taxon.get("default_photo") or {}] + curated:
        record = photo_from(photo)
        if record and client.image_ok(record["url"]):
            return record
    observations = client.api("observations", taxon_id=taxon_id, photos="true", photo_license="cc0,cc-by",
                              quality_grade="research", order_by="votes", per_page=5, locale="en")["results"]
    for obs in observations:
        for photo in obs.get("photos") or []:
            record = photo_from(photo, person_name(obs.get("user") or {}))
            if record and client.image_ok(record["url"]):
                return record
    return None


def add_photos(client: Client, entries, english_taxa: dict):
    print("== photos", flush=True)
    for index, entry in enumerate(entries):
        taxon = english_taxa.get(entry["taxonId"]) or {}
        try:
            entry["photo"] = pick_photo(client, entry["taxonId"], taxon)
        except Unavailable as e:
            print("  ! %s" % e, flush=True)
        if index % 100 == 99:
            print("  %d photos looked up" % (index + 1), flush=True)


# ---------------------------------------------------------------- tiers and output

def apply_photo_overrides(entries, overrides: dict):
    """Photos picked by hand, keyed by taxon id. None means show no photo."""
    for entry in entries:
        key = str(entry["taxonId"])
        if key not in overrides:
            continue
        photo = overrides[key]
        if photo and not license_allowed(photo["license"]):
            raise ValueError("photo override for taxon %s has a licence we cannot ship" % key)
        entry["photo"] = photo


def assign_tiers(entries, familiarity: dict, share=PASS_SHARE):
    """Up to `share` of each land continent is "pass": CC0/PD only, least familiar first.

    Ocean has no pack to buy, so it stays free, as do farm animals and famous species.
    """
    for entry in entries:
        entry["tier"] = "free"
    for continent in LAND:
        items = [e for e in entries if e["continent"] == continent]
        quota = int(len(items) * share)
        per_category = collections.Counter(e["category"] for e in items)
        taken = collections.Counter()
        eligible = [e for e in items
                    if PUBLIC_DOMAIN.fullmatch(e["license"]) and e["category"] != "animals"
                    and familiarity.get(e["taxonId"], 0) != math.inf]
        for entry in sorted(eligible, key=lambda e: (familiarity.get(e["taxonId"], 0), e["id"])):
            if quota <= 0:
                break
            if taken[entry["category"]] < per_category[entry["category"]] * CATEGORY_PASS_CAP:
                entry["tier"] = "pass"
                taken[entry["category"]] += 1
                quota -= 1


def sort_entries(entries, familiarity: dict):
    continents = LAND + ["ocean"]
    entries.sort(key=lambda e: (continents.index(e["continent"]), CATEGORY_ORDER.index(e["category"]),
                                -min(familiarity.get(e["taxonId"], 0), 10**12), e["name"]))


def report(entries) -> dict:
    def tally(key):
        return dict(sorted(collections.Counter(str(e[key]) for e in entries).items()))

    split = {}
    for continent in LAND + ["ocean"]:
        items = [e for e in entries if e["continent"] == continent]
        split[continent] = {
            "total": len(items),
            "free": sum(e["tier"] == "free" for e in items),
            "pass": sum(e["tier"] == "pass" for e in items),
            "categories": dict(collections.Counter(e["category"] for e in items)),
        }
    return {
        "total": len(entries), "continents": split, "category": tally("category"),
        "tier": tally("tier"), "license": tally("license"), "timeOfDay": tally("timeOfDay"),
        "names": {lang: sum(lang in e["names"] for e in entries) for lang in LOCALES},
        "photos": sum(1 for e in entries if e["photo"]),
        "photoLicense": dict(collections.Counter(e["photo"]["license"] for e in entries if e["photo"])),
        "noCountry": sum(1 for e in entries if e["country"] is None),
    }


def keep_published(published, fresh):
    """Players collect entries by id, so nothing already shipped may vanish or change.

    Published entries stay as they are; fresh ones are added for species not yet there.
    """
    taxa = {e["taxonId"] for e in published}
    names = {e["name"].casefold() for e in published}
    ids = {e["id"] for e in published}
    added = [e for e in fresh
             if e["taxonId"] not in taxa and e["name"].casefold() not in names and e["id"] not in ids]
    # The paid part stays within its share of the whole; only new entries are made free for that.
    room = int((len(published) + len(added)) * PASS_SHARE) - sum(e["tier"] == "pass" for e in published)
    for entry in added:
        if entry["tier"] == "pass":
            if room <= 0:
                entry["tier"] = "free"
            room -= 1
    return published + added


def existing_count(path: Path) -> int:
    try:
        data = json.loads(path.read_text())
        return len(data["sounds"]) if data.get("version") == 2 else 0
    except (OSError, ValueError, KeyError, TypeError):
        return 0


def default_cache() -> Path:
    return Path(os.environ.get("WILDEAR_CACHE") or Path.home() / ".cache" / "wildear-inat")


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cache", type=Path, default=default_cache())
    ap.add_argument("--out", type=Path, default=OUT)
    ap.add_argument("--refresh", action="store_true", help="ignore cached responses")
    ap.add_argument("--dry-run", action="store_true", help="do not write the catalog")
    ap.add_argument("--force", action="store_true", help="write even if far smaller than before")
    args = ap.parse_args(argv)
    client = Client(args.cache, refresh=args.refresh)
    world = World(json.loads(WORLD.read_text()))
    try:
        entries, familiarity = build_entries(client, world)
        english = taxa_by_id(client, [e["taxonId"] for e in entries], "en")
        add_names(client, entries, english)
        add_photos(client, entries, english)
        apply_photo_overrides(entries, json.loads(OVERRIDES.read_text()))
    except CapReached as e:
        print("::error::Stopped at a rate cap (%s). Run again tomorrow; progress is cached." % e)
        return 2
    except Unavailable as e:
        print("::error::%s. Run again to carry on; progress is cached." % e)
        return 1
    assign_tiers(entries, familiarity)
    sort_entries(entries, familiarity)
    if args.out.exists():
        entries = keep_published(json.loads(args.out.read_text())["sounds"], entries)
    print(json.dumps(report(entries), indent=1))
    old = existing_count(args.out)
    if not entries or (len(entries) < old / 2 and not args.force):
        print("::error::Only %d entries (existing: %d); catalog left untouched." % (len(entries), old))
        return 1
    if not args.dry_run:
        partial = args.out.with_suffix(".partial")
        partial.write_text(json.dumps({"version": 2, "sounds": entries}, indent=1, ensure_ascii=False) + "\n")
        partial.replace(args.out)
        print("wrote %d entries to %s" % (len(entries), args.out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
