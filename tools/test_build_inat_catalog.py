"""Offline tests: every HTTP call and audio measurement is faked.

Run: python3 -m unittest discover -s tools
"""
import contextlib
import io
import json
import sys
import tempfile
import unittest
import urllib.error
import urllib.parse
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_inat_catalog as bc  # noqa: E402

GOOD = {"codec": "mp3", "duration": 12.0, "max_volume": -3.0, "mean_volume": -22.0, "silent": 0.2}


def sound(sid, code="cc-by", ext="mp3", **extra):
    return dict({"id": sid, "license_code": code, "flags": [], "hidden": False,
                 "file_url": "https://static.inaturalist.org/sounds/%d.%s?123" % (sid, ext)}, **extra)


def observation(oid, sounds, lon=2.0, lat=48.0, at="2026-05-01T10:30:00+02:00", **extra):
    return dict({"id": oid, "sounds": sounds, "geojson": {"type": "Point", "coordinates": [lon, lat]},
                 "time_observed_at": at, "captive": False, "faves_count": 0,
                 "num_identification_agreements": 2, "num_identification_disagreements": 0,
                 "user": {"login": "rec%d" % oid, "name": "Recorder %d" % oid}}, **extra)


def square(code, continent, west, south, east, north):
    ring = [[west, south], [east, south], [east, north], [west, north], [west, south]]
    return {"code": code, "name": code, "continent": continent, "center": [0, 0], "rings": [ring]}


# Largest first, like world.json: LS sits inside ZA.
WORLD = {"version": 1, "countries": [
    square("FR", "europe", -4, 43, 8, 50),
    square("ZA", "africa", 16, -35, 33, -22),
    square("LS", "africa", 27, -31, 29, -29),
]}


class Response(io.BytesIO):
    def __init__(self, body=b"", status=200, **headers):
        super().__init__(body)
        self.status = status
        self.headers = {k.replace("_", "-"): v for k, v in headers.items()}
        self.read_calls = 0

    def read(self, *args):
        self.read_calls += 1
        return super().read(*args)


class Clock:
    def __init__(self):
        self.now = 1_700_000_000.0
        self.slept = []

    def __call__(self):
        return self.now

    def sleep(self, seconds):
        self.slept.append(seconds)
        self.now += seconds


class LicenceTests(unittest.TestCase):
    def test_only_cc0_by_and_public_domain_codes(self):
        self.assertEqual(bc.license_name("cc0"), "CC0")
        self.assertEqual(bc.license_name("CC-BY"), "CC BY 4.0")
        self.assertEqual(bc.license_name("pd"), "Public domain")
        for code in [None, "", "cc-by-nc", "cc-by-sa", "cc-by-nd", "cc-by-nc-sa", "cc-by-nc-nd", "gfdl"]:
            self.assertIsNone(bc.license_name(code), code)

    def test_mirrors_the_app_policy(self):
        for lic in ["CC0", "Public domain", "CC BY 4.0", "CC BY 3.0 de"]:
            self.assertTrue(bc.license_allowed(lic), lic)
        for lic in ["CC BY-SA 4.0", "CC BY-NC 4.0", "CC BY", "CC BY 4.0 sa", "PD-US", "", None]:
            self.assertFalse(bc.license_allowed(lic), lic)

    def test_app_uses_the_same_pattern(self):
        swift = (bc.ROOT / "App" / "Core" / "Models.swift").read_text()
        self.assertIn(r"\A(" + bc.LICENSE_OK.pattern + r")\z", swift)

    def test_sound_candidates_drop_what_may_not_ship(self):
        sounds = [sound(1, "cc-by-nc"), sound(2, None), sound(3, "cc-by-sa"), sound(4, ext="ogg"),
                  sound(5, hidden=True), sound(6, flags=[{"flag": "copyright"}]), sound(7, "cc0")]
        kept = [s["id"] for _, s in bc.sound_candidates([observation(1, sounds)])]
        self.assertEqual(kept, [7])

    def test_captive_only_for_farm_animals_and_disputed_ids_dropped(self):
        obs = [observation(1, [sound(1)], captive=True),
               observation(2, [sound(2)], num_identification_disagreements=2),
               observation(3, [sound(3)])]
        self.assertEqual([s["id"] for _, s in bc.sound_candidates(obs)], [3])
        self.assertEqual([s["id"] for _, s in bc.sound_candidates(obs, domestic=True)], [1, 3])

    def test_order_by_agreement_then_optionally_cc0(self):
        obs = [observation(1, [sound(1)]), observation(2, [sound(2)], faves_count=3),
               observation(3, [sound(3, "cc0")])]
        self.assertEqual([s["id"] for _, s in bc.sound_candidates(obs)], [2, 1, 3])
        self.assertEqual([s["id"] for _, s in bc.sound_candidates(obs, prefer_cc0=True)], [3, 2, 1])

    def test_photo_licence_and_credit(self):
        photo = {"id": 9, "license_code": "cc-by", "attribution_name": None,
                 "attribution": "(c) Ann Lee, some rights reserved (CC BY)",
                 "url": "https://inaturalist-open-data.s3.amazonaws.com/photos/9/square.jpeg"}
        record = bc.photo_from(photo)
        self.assertEqual(record["author"], "Ann Lee")
        self.assertEqual(record["url"],
                         "https://inaturalist-open-data.s3.amazonaws.com/photos/9/medium.jpeg")
        self.assertIsNone(bc.photo_from(dict(photo, license_code="cc-by-nc")))
        self.assertIsNone(bc.photo_from(dict(photo, license_code=None)))
        self.assertIsNone(bc.photo_from(dict(photo, attribution="no name")))
        self.assertEqual(bc.photo_from(dict(photo, license_code="cc0", attribution="x"))["author"], "Unknown")

    def test_email_addresses_are_not_credited(self):
        self.assertEqual(bc.person_name({"name": "a@b.example", "login": "abc"}), "abc")


class TimeOfDayTests(unittest.TestCase):
    def test_boundaries(self):
        for hour, want in [(0, "night"), (3, "night"), (4, "dawn"), (8, "dawn"), (9, "day"),
                           (17, "day"), (18, "night"), (23, "night")]:
            self.assertEqual(bc.time_of_day("2026-03-01T%02d:59:00+05:30" % hour), want, hour)

    def test_unknown_time(self):
        for value in [None, "", "2026-03-01"]:
            self.assertIsNone(bc.time_of_day(value))


class GeographyTests(unittest.TestCase):
    world = bc.World(WORLD)

    def code(self, lon, lat):
        country = self.world.locate(lon, lat)
        return country and country["code"]

    def test_inside_coast_and_sea(self):
        self.assertEqual(self.code(2, 48), "FR")
        self.assertEqual(self.code(28, -30), "LS")       # the enclave wins
        self.assertEqual(self.code(-4.3, 48), "FR")      # just offshore
        self.assertIsNone(self.code(-10, 48))            # open sea


class AudioCheckTests(unittest.TestCase):
    def test_judgement(self):
        self.assertIsNone(bc.audio_problem(GOOD, "mp3"))
        for change, ext in [({"duration": 1.5}, "mp3"), ({"duration": 121}, "mp3"),
                            ({"max_volume": -40.0}, "mp3"), ({"mean_volume": -70.0}, "mp3"),
                            ({"silent": 0.99}, "mp3"), ({"codec": "vorbis"}, "mp3"), ({}, "wav"),
                            ({"codec": None}, "m4a")]:
            self.assertIsNotNone(bc.audio_problem(dict(GOOD, **change), ext), (change, ext))
        self.assertIsNone(bc.audio_problem(dict(GOOD, codec="aac"), "m4a"))
        self.assertIsNone(bc.audio_problem(dict(GOOD, codec="pcm_s24le"), "wav"))


@mock.patch("builtins.print")
class ClientTests(unittest.TestCase):
    def client(self, tmp, opener):
        self.clock = Clock()
        return bc.Client(Path(tmp), opener=opener, sleep=self.clock.sleep, clock=self.clock)

    def test_caches_and_spaces_requests(self, _):
        calls = []

        def opener(req, timeout):
            calls.append(req.full_url)
            self.assertEqual(req.get_header("User-agent"), bc.UA)
            return Response(b'{"results": []}')

        with tempfile.TemporaryDirectory() as tmp:
            client = self.client(tmp, opener)
            client.api("observations", taxon_id=1)
            client.api("observations", taxon_id=2)
            client.api("observations", taxon_id=1)
        self.assertEqual(len(calls), 2)
        self.assertGreaterEqual(sum(self.clock.slept), 1.0)

    def test_daily_cap(self, _):
        with tempfile.TemporaryDirectory() as tmp:
            client = self.client(tmp, lambda req, timeout: Response(b"{}"))
            with mock.patch.object(bc, "API_DAILY_CAP", 2):
                client.api("a")
                client.api("b")
                with self.assertRaises(bc.CapReached):
                    client.api("c")

    def test_honours_retry_after_and_does_not_cache_failures(self, _):
        replies = [urllib.error.HTTPError("u", 429, "slow", {"Retry-After": "7"}, None),
                   Response(b'{"ok": 1}')]

        def opener(req, timeout):
            reply = replies.pop(0)
            if isinstance(reply, Exception):
                raise reply
            return reply

        with tempfile.TemporaryDirectory() as tmp:
            client = self.client(tmp, opener)
            self.assertEqual(client.api("a"), {"ok": 1})
            self.assertIn(7, self.clock.slept)

            def down(req, timeout):
                raise OSError("down")

            client.opener = down
            with self.assertRaises(bc.Unavailable):
                client.api("b")
            self.assertEqual(len(list((Path(tmp) / "api").iterdir())), 1)

    def test_large_file_is_not_read(self, _):
        reply = Response(b"x", content_length=str(bc.MAX_AUDIO_BYTES + 1))
        with tempfile.TemporaryDirectory() as tmp:
            status, _, body = self.client(tmp, lambda req, timeout: reply).media("https://h/a.mp3")
        self.assertEqual((status, body, reply.read_calls), (200, None, 0))

    def test_hourly_media_allowance_pauses(self, _):
        with tempfile.TemporaryDirectory() as tmp:
            client = self.client(tmp, lambda req, timeout: Response(b"abc"))
            client._count_media(bc.MEDIA_HOUR_CAP)
            client.media("https://h/a.mp3")
        self.assertGreaterEqual(sum(self.clock.slept), 3600)

    def test_audio_url_drops_query_only_if_it_still_works(self, _):
        def opener(req, timeout):
            if req.full_url.startswith("https://static.inaturalist.org/sounds/2.") and "?" not in req.full_url:
                raise urllib.error.HTTPError(req.full_url, 403, "no", {}, None)
            return Response(b"audio")

        with tempfile.TemporaryDirectory() as tmp, \
                mock.patch.object(bc, "analyze_audio", lambda path: dict(GOOD)):
            client = self.client(tmp, opener)
            self.assertEqual(bc.check_audio(client, sound(1))["url"],
                             "https://static.inaturalist.org/sounds/1.mp3")
            self.assertEqual(bc.check_audio(client, sound(2))["url"],
                             "https://static.inaturalist.org/sounds/2.mp3?123")
            client.opener = None  # a second look comes from the cache
            self.assertTrue(bc.check_audio(client, sound(1))["ok"])


class TierTests(unittest.TestCase):
    def entries(self):
        out, familiarity = [], {}
        for i in range(20):
            out.append({"id": "inat-%d" % i, "taxonId": i, "continent": "africa",
                        "category": "birds" if i < 16 else "frogs",
                        "license": "CC0" if i % 2 == 0 else "CC BY 4.0", "tier": "free"})
            familiarity[i] = 1000 - i  # higher id, less familiar
        return out, familiarity

    def passes(self, entries):
        return sorted(e["taxonId"] for e in entries if e["tier"] == "pass")

    def test_least_familiar_public_domain_up_to_thirty_percent(self):
        entries, familiarity = self.entries()
        bc.assign_tiers(entries, familiarity)
        self.assertEqual(self.passes(entries), [8, 10, 12, 14, 16, 18])

    def test_famous_farm_and_ocean_stay_free(self):
        entries, familiarity = self.entries()
        familiarity[18] = float("inf")
        entries[16]["category"] = "animals"
        entries[14]["continent"] = "ocean"
        bc.assign_tiers(entries, familiarity)
        self.assertEqual(self.passes(entries), [4, 6, 8, 10, 12])

    def test_one_category_never_loses_more_than_half(self):
        entries, familiarity = self.entries()
        for e in entries:
            e["license"] = "CC0"
        bc.assign_tiers(entries, familiarity)
        self.assertEqual(sum(e["tier"] == "pass" and e["category"] == "frogs" for e in entries), 2)

    def test_short_cc0_supply_gives_fewer(self):
        entries, familiarity = self.entries()
        for e in entries[1:]:
            e["license"] = "CC BY 4.0"
        bc.assign_tiers(entries, familiarity)
        self.assertEqual(self.passes(entries), [0])


class SpeciesTests(unittest.TestCase):
    def test_native_home_beats_bigger_introduced_count(self):
        def row(count, introduced=False):
            return {"id": 1, "count": count, "introduced": introduced}

        pools = {("europe", "birds"): [row(100)], ("oceania", "birds"): [row(400, True)]}
        self.assertEqual(bc.home_continents(pools), {1: "europe"})

    def test_names_fall_back_or_wrong_script_are_omitted(self):
        self.assertIsNone(bc.usable_name("de", None, "Robin", "Erithacus rubecula"))
        self.assertIsNone(bc.usable_name("de", "robin", "Robin", "Erithacus rubecula"))
        self.assertIsNone(bc.usable_name("fr", "Erithacus rubecula", "Robin", "Erithacus rubecula"))
        self.assertIsNone(bc.usable_name("ja", "Rotkehlchen", "Robin", "Erithacus rubecula"))
        self.assertEqual(bc.usable_name("de", "Rotkehlchen", "Robin", "E r"), "Rotkehlchen")
        self.assertEqual(bc.usable_name("he", "אדום חזה", "Robin", "E r"), "אדום חזה")

    def test_needs_an_english_common_name(self):
        self.assertIsNone(bc.english_name({"name": "Cicada barbara"}))
        self.assertIsNone(bc.english_name({"name": "Cicada barbara", "preferred_common_name": "cicada barbara"}))
        self.assertEqual(bc.english_name({"name": "X y", "preferred_common_name": "screaming tree frog"}),
                         "Screaming tree frog")


def taxon(tid, name, english):
    photo = {"id": tid + 7000, "license_code": "cc0", "attribution_name": None, "attribution": "",
             "url": "https://inaturalist-open-data.s3.amazonaws.com/photos/%d/square.jpg" % (tid + 7000)}
    return {"id": tid, "name": name, "rank": "species", "preferred_common_name": english,
            "observations_count": 100, "ancestor_ids": [1, tid], "taxon_photos": [{"photo": photo}]}


class FakeINat:
    """Just enough of the API and the media hosts for a whole build."""

    TAXA = {10: taxon(10, "Corvus one", "First Crow"), 11: taxon(11, "Corvus two", "Second Crow"),
            47144: taxon(47144, "Canis familiaris", "Domestic Dog")}

    def __init__(self):
        self.urls = []

    def __call__(self, req, timeout):
        url = urllib.parse.urlsplit(req.full_url)
        self.urls.append(req.full_url)
        query = dict(urllib.parse.parse_qsl(url.query))
        if url.netloc == "static.inaturalist.org":
            return Response(url.path.encode())
        if url.netloc != "api.inaturalist.org":
            return Response(content_type="image/jpeg")
        path = url.path.removeprefix("/v1/")
        if path == "observations/species_counts":
            rows = []
            if query.get("place_id") == "97391" and query.get("iconic_taxa") == "Aves":
                rows = [{"count": 9, "taxon": self.TAXA[10]}, {"count": 3, "taxon": self.TAXA[11]}]
            data = {"total_results": len(rows), "results": rows}
        elif path == "observations":
            tid = int(query["taxon_id"])
            found = {10: [observation(100, [sound(1000)], at="2026-05-01T05:00:00+02:00")],
                     11: [observation(101, [sound(1001, "cc0")], at=None)],
                     47144: [observation(102, [sound(1002)], captive=True)]}
            data = {"results": found.get(tid, [])}
        else:
            ids = [int(i) for i in path.removeprefix("taxa/").split(",")]
            found = [dict(self.TAXA[i]) for i in ids]
            if query["locale"] == "de":
                for t in found:
                    if t["id"] == 10:
                        t["preferred_common_name"] = "Erste Krähe"
            elif query["locale"] != "en":
                for t in found:
                    t["preferred_common_name"] = None
            data = {"results": found}
        return Response(json.dumps(data).encode())


@mock.patch("builtins.print")
class BuildTests(unittest.TestCase):
    def build(self, tmp, fake):
        world = Path(tmp) / "world.json"
        world.write_text(json.dumps(WORLD))
        out = Path(tmp) / "catalog.json"
        clock = Clock()
        with mock.patch.object(bc, "WORLD", world), \
                mock.patch.object(bc, "DOMESTIC", [("Dog", [47144], 47144)]), \
                mock.patch.object(bc, "analyze_audio", lambda path: dict(GOOD)), \
                mock.patch.object(bc.urllib.request, "urlopen", fake), \
                mock.patch.object(bc.time, "sleep", clock.sleep):
            self.assertEqual(bc.main(["--cache", str(Path(tmp) / "cache"), "--out", str(out)]), 0)
        return json.loads(out.read_text())

    def test_whole_build_and_resume(self, _):
        with tempfile.TemporaryDirectory() as tmp:
            fake = FakeINat()
            catalog = self.build(tmp, fake)
            self.assertEqual(catalog["version"], 2)
            by_name = {e["name"]: e for e in catalog["sounds"]}
            self.assertEqual(set(by_name), {"Dog", "First Crow", "Second Crow"})
            crow = by_name["First Crow"]
            self.assertEqual(
                (crow["id"], crow["category"], crow["continent"], crow["country"], crow["timeOfDay"]),
                ("inat-1000", "birds", "europe", "FR", "dawn"))
            self.assertEqual(crow["names"], {"de": "Erste Krähe"})
            self.assertEqual(crow["audioURL"], "https://static.inaturalist.org/sounds/1000.mp3")
            self.assertEqual(crow["sourceURL"], "https://www.inaturalist.org/observations/100")
            self.assertEqual(crow["photo"]["license"], "CC0")
            self.assertIsNone(by_name["Second Crow"]["timeOfDay"])
            self.assertEqual(by_name["Dog"]["category"], "animals")
            self.assertTrue(all(e["tier"] == "free" for e in catalog["sounds"]))  # quota int(0.9) == 0
            expected = {"id", "taxonId", "name", "names", "scientificName", "category", "continent",
                        "country", "lat", "lon", "timeOfDay", "tier", "audioURL", "license", "author",
                        "sourceURL", "licenseURL", "originalTitle", "photo"}
            self.assertEqual(set(crow), expected)

            again = FakeINat()
            self.assertEqual(self.build(tmp, again), catalog)
            self.assertEqual(again.urls, [])  # everything came from the cache


class PhotoOverrideTests(unittest.TestCase):
    def test_replaces_and_removes_by_taxon(self):
        good = {"url": "https://x/a.jpg", "license": "CC0", "author": "A", "sourceURL": "https://x/a"}
        entries = [{"taxonId": 1, "photo": {"old": 1}}, {"taxonId": 2, "photo": {"old": 2}},
                   {"taxonId": 3, "photo": {"old": 3}}]
        bc.apply_photo_overrides(entries, {"1": good, "2": None})
        self.assertEqual([e["photo"] for e in entries], [good, None, {"old": 3}])

    def test_rejects_a_licence_we_cannot_ship(self):
        bad = {"url": "https://x/a.jpg", "license": "CC BY-NC 4.0", "author": "A", "sourceURL": "https://x/a"}
        with self.assertRaises(ValueError):
            bc.apply_photo_overrides([{"taxonId": 1, "photo": None}], {"1": bad})


class KeepPublishedTests(unittest.TestCase):
    def test_keeps_shipped_entries_and_adds_only_new_species(self):
        def entry(i, taxon, name, tier="free"):
            return {"id": i, "taxonId": taxon, "name": name, "tier": tier}
        old = [entry("a", 1, "Kite"), entry("b", 2, "Crow")]
        new = [entry("c", 1, "Kite", "pass"), entry("d", 3, "crow"), entry("e", 4, "Myna")]
        self.assertEqual([e["id"] for e in bc.keep_published(old, new)], ["a", "b", "e"])


if __name__ == "__main__":
    unittest.main()
