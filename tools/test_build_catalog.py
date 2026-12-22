"""Offline tests: every HTTP call is mocked. Run: python3 -m unittest discover -s tools"""
import json
import sys
import tempfile
import unittest
import urllib.parse
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_catalog as bc  # noqa: E402

MP3 = ("https://upload.wikimedia.org/wikipedia/commons/transcoded/a/a2/"
       "Andean_Condor_call_%28Vultur_gryphus%29.ogg/Andean_Condor_call_%28Vultur_gryphus%29.ogg.mp3")


def info(lic="CC BY 4.0", artist='<a href="x">Fernando Castro</a>', derivatives=None,
         name="Andean Condor call (Vultur gryphus)", cats="Vultur gryphus|Bird sounds"):
    return {
        "url": "https://upload.wikimedia.org/wikipedia/commons/a/a2/x.ogg?utm_source=commons",
        "mime": "application/ogg", "duration": 4.0,
        "derivatives": [{"src": MP3, "type": "audio/mpeg"}] if derivatives is None else derivatives,
        "extmetadata": {k: {"value": v} for k, v in
                        {"LicenseShortName": lic, "Artist": artist,
                         "ObjectName": name, "Categories": cats}.items()},
    }


TITLE = "File:Andean Condor call (Vultur gryphus).ogg"


def fake_http(files, openverse=()):
    def handler(url, method="GET", retries=4):
        if method == "HEAD":
            return 200, {"Content-Type": "audio/mpeg", "Content-Length": "1000"}, b""
        query = dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(url).query))
        if "openverse" in url:
            data = {"results": list(openverse)}
        elif query.get("list") == "categorymembers":
            data = {"query": {"categorymembers": []}}
        else:
            pages = {str(i): {"title": t, "videoinfo": [v]} for i, (t, v) in enumerate(files)}
            data = {"batchcomplete": "", "query": {"pages": pages}}
        return 200, {}, json.dumps(data).encode()
    return handler


class LicenceTests(unittest.TestCase):
    def test_allowed(self):
        for lic in ["CC0", "Public domain", "CC BY 4.0", "CC BY 3.0 de", "CC BY 2.5"]:
            self.assertTrue(bc.license_allowed(lic), lic)

    def test_rejected(self):
        for lic in ["CC BY-SA 3.0", "CC BY-SA 4.0", "CC BY-NC 4.0", "CC BY-ND 2.0",
                    "CC BY-SA 3.0,2.5,2.0,1.0", "GFDL", "Copyrighted free use", ""]:
            self.assertFalse(bc.license_allowed(lic), lic)

    def test_rejects_lookalikes(self):
        for lic in ["CC BY NonCommercial 4.0", "CC BY-ShareAlike 3.0", "Not public domain",
                    "PD-US", "CC BY", "CC BY 4.0 sa", "CC0 2.0"]:
            self.assertFalse(bc.license_allowed(lic), lic)

    def test_openverse_names(self):
        for code, ok in [("cc0", True), ("pdm", True), ("by", True),
                         ("by-sa", False), ("by-nc", False), ("", False)]:
            version = "1.0" if code == "cc0" else "4.0"  # there is no CC0 4.0
            self.assertEqual(bc.license_allowed(bc.openverse_license(code, version)), ok, code)


class NameTests(unittest.TestCase):
    def test_human_names(self):
        for raw, want in [
            ("Black-billed Magpie 202284459.wav", "Black-billed Magpie"),
            ("157763 felix-blume a-donkey-is-braying.wav", "A donkey is braying"),
            ("Black_stork.ogg", "Black stork"),
            ("Bird Calls - Rome, Italy 2024-03-04 (01).mp3", "Bird Calls - Rome, Italy"),
            ("123456.ogg", "Mystery sound"),
        ]:
            self.assertEqual(bc.human_name(raw), want, raw)

    def test_scientific_name_needs_category_support(self):
        self.assertEqual(bc.scientific_name(TITLE[5:], "Vultur gryphus"), "Vultur gryphus")
        self.assertIsNone(bc.scientific_name("Rooster (Male crowing).ogg", "Roosters"))
        self.assertIsNone(bc.scientific_name("Small rooster crowing.ogg", "Roosters"))


@mock.patch("builtins.print")
class CommonsTests(unittest.TestCase):
    def test_uses_listed_mp3_transcode(self, _):
        with mock.patch.object(bc, "http_request", fake_http([(TITLE, info())])):
            (item,) = bc.from_commons("birds", ["Category:X"], 5, 0)
        self.assertEqual(item["audioURL"], MP3)
        self.assertEqual(item["name"], "Andean Condor call")
        self.assertEqual(item["scientificName"], "Vultur gryphus")
        self.assertEqual(item["author"], "Fernando Castro")

    def test_drops_bad_entries(self, _):
        files = [
            ("File:sharealike.ogg", info(lic="CC BY-SA 4.0")),
            ("File:no transcode.ogg", info(derivatives=[])),
            ("File:anonymous by.ogg", info(artist="")),
            ("File:Ru-word.ogg", info()),
            ("File:film.webm", info()),
            ("File:beat.ogg", info(cats="Audio files of dubstep")),
        ]
        with mock.patch.object(bc, "http_request", fake_http(files)):
            self.assertEqual(bc.from_commons("birds", ["Category:X"], 5, 0), [])

    def test_drops_placeholder_authors(self, _):
        files = [(f"File:{i}.ogg", info(artist=a)) for i, a in enumerate(
            ["Unknown author", "<span>Unknown author</span><span>Unknown author</span>",
             "Anonymous", "Not provided", "See file history"])]
        files.append(("File:restricted.ogg", info()))
        files[-1][1]["extmetadata"]["Restrictions"] = {"value": "trademarked"}
        with mock.patch.object(bc, "http_request", fake_http(files)):
            self.assertEqual(bc.from_commons("birds", ["Category:X"], 9, 0), [])

    def test_keeps_full_credit_title_and_licence_link(self, _):
        entry = info(lic="CC BY 3.0 de")
        entry["extmetadata"]["Attribution"] = {"value": "A" * 200}
        with mock.patch.object(bc, "http_request", fake_http([(TITLE, entry)])):
            (item,) = bc.from_commons("birds", ["Category:X"], 5, 0)
        self.assertEqual(item["author"], "A" * 200)
        self.assertEqual(item["originalTitle"], "Andean Condor call (Vultur gryphus)")
        self.assertEqual(item["licenseURL"], "https://creativecommons.org/licenses/by/3.0/de/")

    def test_failed_url_check(self, _):
        ok = fake_http([(TITLE, info())])
        def handler(url, method="GET", retries=4):
            return (404, {}, b"") if method == "HEAD" else ok(url, method, retries)
        with mock.patch.object(bc, "http_request", handler):
            self.assertEqual(bc.from_commons("birds", ["Category:X"], 5, 0), [])


@mock.patch("builtins.print")
class MainTests(unittest.TestCase):
    CFG = {"commons": {"birds": ["Category:X"], "mammals": ["Category:X"]},
           "openverse": {"mammals": ["wolf"]}}
    OV = [{"id": "abcdef123456", "license": "cc0", "license_version": "1.0", "title": "wolf.wav",
           "url": "https://cdn.freesound.org/previews/1-hq.mp3", "filetype": "mp3", "creator": "a"}]

    def run_main(self, existing):
        with tempfile.TemporaryDirectory() as tmp:
            out, src = Path(tmp) / "catalog.json", Path(tmp) / "sources.json"
            out.write_text(json.dumps({"sounds": existing}))
            src.write_text(json.dumps(self.CFG))
            with mock.patch.object(bc, "OUT", out), mock.patch.object(bc, "SOURCES", src), \
                    mock.patch.object(bc, "http_request", fake_http([(TITLE, info())], self.OV)):
                self.assertEqual(bc.main([]), 0)
            return json.loads(out.read_text())["sounds"]

    def test_writes_unique_entries(self, _):
        sounds = self.run_main([])
        self.assertEqual([s["category"] for s in sounds], ["birds", "mammals"])
        self.assertEqual(sounds[1]["license"], "CC0 1.0")

    def test_does_not_shrink_catalog_drastically(self, _):
        self.assertEqual(len(self.run_main([{}] * 10)), 10)


if __name__ == "__main__":
    unittest.main()
