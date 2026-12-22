"""Offline tests for validate_listings.py. Run: python3 -m unittest discover -s tools"""
import contextlib
import io
import json
import sys
import tempfile
import unittest
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate_listings as vl  # noqa: E402

ENGLISH = {
    "en-US": ("WildEar: Animal Sound Map", "Collect calls around the world",
              "birdsong,frog,nature,quiz,wildlife,jungle,radio,mixer"),
    "en-GB": ("WildEar: Birdsong Atlas", "Learn wildlife by ear",
              "garden,owl,dawn chorus,countryside,woodland,flashcards,habitat,passport"),
    "en-AU": ("WildEar: Bush Sounds", "Explore a living map",
              "kookaburra,possum,outback,reef,rainforest,magpie,cockatoo,marsupial"),
    "en-CA": ("WildEar: Nature Soundboard", "Unlock every continent",
              "loon,moose,chickadee,cabin,lake,wolf,elk,campfire"),
}
# Placeholder text for the other locales; only the variant pairs need to differ.
OTHER = ("WildEar", "Klangkarte", "wald,fluss")
VARIANT_KEYWORDS = {"fr-CA": "lac,foret", "es-MX": "selva,rio"}
CAPTIONS = ["Lift the fog", "Hear real calls", "Flip cards", "Play the quiz",
            "Mix sounds", "Fill your passport"]


def iap():
    return {pid: {"name": f"Pack {n}", "description": "Unlocks more sounds"}
            for n, pid in enumerate(vl.PRODUCT_IDS)}


class Fixture(unittest.TestCase):
    """A temporary repo holding a listing that passes with no errors or warnings."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for locale in vl.LOCALES:
            name, subtitle, keywords = ENGLISH.get(locale, OTHER)
            texts = {"name": name, "subtitle": subtitle,
                     "keywords": VARIANT_KEYWORDS.get(locale, keywords),
                     "promotional_text": "Real recordings on a map you reveal.",
                     "description": "Explore a fog covered map.\n\nFlip cards and mix sounds.",
                     "release_notes": "First release."}
            for field, text in texts.items():
                self.put(field, text + "\n", locale)
            self.put_json("iap", iap(), locale)
            self.put_json("screenshots", CAPTIONS, locale)

    def path(self, field, locale="en-US"):
        return self.root / "fastlane" / "metadata" / locale / f"{field}.txt"

    def put(self, field, text, locale="en-US"):
        path = self.path(field, locale)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="")

    def put_json(self, kind, data, locale="en-US"):
        path = self.root / "docs" / "aso" / kind / f"{locale}.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        text = data if isinstance(data, str) else json.dumps(data, ensure_ascii=False)
        path.write_text(text, encoding="utf-8")

    def run_check(self):
        return vl.validate(self.root)[0]

    def assertError(self, *parts):
        errors = self.run_check().errors
        self.assertTrue(any(all(p in e for p in parts) for e in errors),
                        f"no error containing {parts}; got {errors}")

    def assertWarning(self, *parts):
        warnings = self.run_check().warnings
        self.assertTrue(any(all(p in w for p in parts) for w in warnings),
                        f"no warning containing {parts}; got {warnings}")

    def assertClean(self):
        report = self.run_check()
        self.assertEqual(report.errors, [])

    def assertNoError(self, *parts):
        errors = self.run_check().errors
        self.assertFalse([e for e in errors if all(p in e for p in parts)])


class BaselineTests(Fixture):
    def test_fixture_is_clean(self):
        report = self.run_check()
        self.assertEqual(report.errors, [])
        self.assertEqual(report.warnings, [])

    def test_exit_status_and_counts(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(vl.main(["--root", str(self.root), "--counts"]), 0)
        self.assertIn("21 locales checked: 0 error(s), 0 warning(s)", out.getvalue())
        self.assertIn("keywords-bytes/100", out.getvalue())
        self.path("name").unlink()
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(vl.main(["--root", str(self.root)]), 1)
        self.assertIn("ERROR fastlane/metadata/en-US/name.txt: missing file", out.getvalue())

    def test_empty_repo_fails(self):
        with tempfile.TemporaryDirectory() as empty:
            errors = vl.validate(empty)[0].errors
        # 6 text files + iap + screenshots for each of the 21 locales
        self.assertEqual(len([e for e in errors if e.endswith("missing file")]), 21 * 8)

    def test_locale_and_product_lists(self):
        self.assertEqual(len(set(vl.LOCALES)), 21)
        self.assertEqual(len(set(vl.PRODUCT_IDS)), 9)


class FileTests(Fixture):
    def test_every_text_file_is_required(self):
        for field in vl.TEXT_FILES:
            self.path(field, "fi").unlink()
            self.assertError(f"fi/{field}.txt: missing file")
            self.put(field, " \n\n", "fi")
            self.assertError(f"fi/{field}.txt: file is empty")

    def test_encoding_problems(self):
        self.path("description", "de-DE").write_bytes(b"caf\xe9")
        self.assertError("de-DE/description.txt", "not readable UTF-8")
        self.put("name", "\ufeffWildEar", "it")
        self.assertError("it/name.txt", "byte order mark")
        self.put("subtitle", unicodedata.normalize("NFD", "Vögel hören"), "de-DE")
        self.assertError("de-DE/subtitle.txt", "NFC")
        self.put("description", "a\x07b", "sv")
        self.assertError("sv/description.txt", "U+0007")

    def test_unknown_locale_folder_and_file(self):
        self.put("name", "WildEar", "nb")
        self.assertError("fastlane/metadata/nb", "use 'no'")
        self.put_json("iap", iap(), "de")
        self.assertError("docs/aso/iap/de.json", "use 'de-DE'")
        self.put("keyword", "x", "ja")
        self.assertWarning("ja/keyword.txt", "deliver ignores")

    def test_deliver_special_folders_are_ignored(self):
        self.put("first_name", "x", "review_information")
        self.put("support_url", "https://example.com", "ko")
        report = self.run_check()
        self.assertEqual(report.errors + report.warnings, [])


class LengthTests(Fixture):
    def check_boundary(self, field, limit, locale="de-DE"):
        self.put(field, "x" * limit + "\n\n", locale)  # trailing newlines do not count
        self.assertNoError(f"{locale}/{field}.txt", "limit")
        self.put(field, "x" * (limit + 1), locale)
        self.assertError(f"{locale}/{field}.txt", f"{limit + 1} characters, limit {limit}")

    def test_character_limits(self):
        for field, limit in (("name", 30), ("subtitle", 30), ("promotional_text", 170),
                             ("description", 4000), ("release_notes", 4000)):
            self.check_boundary(field, limit)

    def test_name_minimum_and_single_line(self):
        self.put("name", "W", "da")
        self.assertError("da/name.txt", "shorter than 2")
        self.put("subtitle", "one\ntwo", "da")
        self.assertError("da/subtitle.txt", "single line")

    def test_astral_characters_count_twice(self):
        self.put("name", "\U0001F426" * 16, "fi")
        self.assertError("fi/name.txt", "32 characters")

    def test_keyword_limit_is_bytes(self):
        ascii_100 = ",".join(["abcdefghi"] * 9 + ["jklmnopqrs"])
        self.assertEqual(len(ascii_100), 100)
        self.put("keywords", ascii_100, "de-DE")
        self.assertNoError("de-DE/keywords.txt", "bytes")
        self.put("keywords", ascii_100 + "t", "de-DE")
        self.assertError("de-DE/keywords.txt", "101 bytes", "limit 100 bytes")
        japanese = ",".join(["野鳥観察"] * 7)  # 34 characters but 90 bytes
        self.put("keywords", japanese, "ja")
        self.assertNoError("ja/keywords.txt", "bytes")
        self.put("keywords", japanese + ",動物園", "ja")
        self.assertNoError("ja/keywords.txt", "bytes")  # exactly 100 bytes
        self.put("keywords", japanese + ",水族館へ", "ja")
        self.assertError("ja/keywords.txt", "103 bytes", "39 characters")


class KeywordFormatTests(Fixture):
    def bad(self, keywords, *parts, locale="de-DE"):
        self.put("keywords", keywords, locale)
        self.assertError(f"{locale}/keywords.txt", *parts)

    def test_separators(self):
        self.bad("wald, fluss", "space next to a comma")
        self.bad("wald ,fluss", "space next to a comma")
        self.bad("wald,,fluss", "item 2 is empty")
        self.bad(",wald", "item 1 is empty")
        self.bad("wald,", "item 2 is empty")
        self.bad("wald\nfluss", "one line")
        self.bad("野鳥、動物", "U+3001", locale="ja")
        self.bad("野鳥，動物", "U+FF0C", locale="zh-Hans")
        self.bad("wald;fluss", "';'")
        self.bad("wald,flu\u200bss", "U+200B")

    def test_spaces_inside_a_phrase_are_fine(self):
        self.put("keywords", "dunkler wald,fluss", "de-DE")
        self.assertClean()

    def test_minimum_length(self):
        self.bad("wald,ab", "'ab' is too short")
        self.put("keywords", OTHER[2], "de-DE")
        self.put("keywords", "動物,野鳥", "ja")  # two CJK characters are normal
        self.assertClean()
        self.put("keywords", "鳥,動物", "ja")
        self.assertWarning("ja/keywords.txt", "single character")


class RepeatTests(Fixture):
    def listing(self, locale, name, subtitle, keywords):
        self.put("name", name, locale)
        self.put("subtitle", subtitle, locale)
        self.put("keywords", keywords, locale)

    def test_keyword_repeating_name_or_subtitle(self):
        self.listing("de-DE", "WildEar Vögel", "Stimmen der Natur", "vogel,wald")
        self.assertError("de-DE/keywords.txt", "'vogel'", "name.txt")
        self.listing("de-DE", "WildEar", "Stimmen der Natur", "NATUR,wald")
        self.assertError("de-DE/keywords.txt", "'natur'", "subtitle.txt")
        self.listing("de-DE", "WildEar", "Stimmen der Natur", "wald,dunkle natur")
        self.assertError("de-DE/keywords.txt", "in 'dunkle natur'")

    def test_name_and_subtitle(self):
        self.listing("fr-FR", "WildEar : Écoute", "Ecoute la nature", "foret,lac")
        self.assertError("fr-FR/subtitle.txt", "'ecoute' repeats")

    def test_function_words_may_repeat(self):
        self.listing("fr-FR", "Cris de la forêt", "Carte de la nature", "lac,hibou")
        self.assertClean()

    def test_within_keywords(self):
        self.listing("de-DE", "WildEar", "Klangkarte", "wald,Wald")
        self.assertError("de-DE/keywords.txt", "listed twice")
        self.listing("de-DE", "WildEar", "Klangkarte", "dunkler wald,wald tiere")
        self.assertError("de-DE/keywords.txt", "'wald' (in 'wald tiere') repeats")

    def test_english_plurals_only_in_english(self):
        self.put("keywords", "call,frog")  # subtitle says "calls"
        self.assertError("en-US/keywords.txt", "'call'", "'calls'")
        self.put("keywords", ENGLISH["en-US"][2])
        self.listing("de-DE", "WildEar", "Klangkarte", "alle,all")
        self.assertClean()

    def test_cjk_items_match_as_substrings(self):
        self.listing("ja", "WildEar 野鳥の声", "世界の動物を集める", "動物,地図")
        self.assertError("ja/keywords.txt", "'動物' repeats text in subtitle.txt")
        self.listing("ja", "WildEar 野鳥の声", "世界の動物を集める", "野鳥,地図")
        self.assertError("ja/keywords.txt", "'野鳥' repeats text in name.txt")
        self.listing("ko", "WildEar 새 소리", "세계 지도", "새소리,숲속")
        self.assertError("ko/keywords.txt", "'새소리' repeats text in name.txt")
        for locale in ("ja", "ko"):
            self.listing(locale, *OTHER)
        self.listing("zh-Hans", "WildEar 动物声音", "环游世界地图", "鸟鸣,森林")
        self.assertClean()

    def test_cjk_name_and_subtitle(self):
        self.listing("zh-Hant", "WildEar 動物地圖", "動物地圖和聲音", "森林,海洋")
        self.assertError("zh-Hant/subtitle.txt", "'動物地圖'")

    def test_kana_voicing_marks_are_significant(self):
        self.assertNotEqual(vl.fold("ガ"), vl.fold("カ"))
        self.assertEqual(vl.fold("É"), "e")
        self.assertEqual(vl.fold("ＡＢ"), "ab")


class BannedTermTests(Fixture):
    def test_trademarks_in_any_field(self):
        for locale, term in (("en-US", "Pokémon"), ("ja", "ポケモン"), ("ja", "ﾎﾟｹﾓﾝ"),
                             ("ko", "포켓몬"), ("zh-Hans", "宝可梦"), ("zh-Hant", "寶可夢"),
                             ("he", "פוקימון"), ("de-DE", "Pokedex"), ("it", "BirdNET"),
                             ("es-ES", "Shazam"), ("pt-BR", "iNaturalist"),
                             ("sv", "Merlin"), ("no", "eBird")):
            with self.subTest(term=term):
                self.put("description", f"abc {term} xyz", locale)
                self.assertError(f"{locale}/description.txt", "banned term")

    def test_trademarks_in_iap_and_captions(self):
        data = iap()
        data[vl.PRODUCT_IDS[0]]["name"] = "Pokemon Pass"
        self.put_json("iap", data)
        self.put_json("screenshots", CAPTIONS[:5] + ["Like Shazam for owls"])
        self.assertError("iap/en-US.json", "worldpass name", "banned term 'pokemon'")
        self.assertError("screenshots/en-US.json", "caption 6", "'shazam'")

    def test_word_boundaries(self):
        self.put("description", "Firebird and lovebird calls, an apple orchard.")
        self.assertClean()

    def test_keyword_only_words(self):
        for term in ("app", "free", "iPhone", "iPad", "best"):
            with self.subTest(term=term):
                self.put("keywords", f"frog,{term} thing", "de-DE")
                self.assertError("de-DE/keywords.txt", "banned keyword")
        self.put("keywords", "frog,apple", "de-DE")
        self.assertClean()

    def test_keyword_only_words_elsewhere(self):
        self.put("description", "The best app, free on iPhone and iPad.")
        self.assertClean()
        self.put("subtitle", "Free wild calls to collect", "de-DE")
        self.assertWarning("de-DE/subtitle.txt", "'free'")

    def test_localized_filler_is_a_warning(self):
        self.put("keywords", "gratis,wald", "de-DE")
        self.put("keywords", "無料,図鑑", "ja")
        self.assertWarning("de-DE/keywords.txt", "'gratis'")
        self.assertWarning("ja/keywords.txt", "'無料'")
        self.assertClean()

    def test_identification_claims_in_english(self):
        for text in ("Bird identifier", "Identify any song", "Sound ID for frogs",
                     "Call recognition", "Frog detector"):
            with self.subTest(text=text):
                self.put("description", text, "en-GB")
                self.assertError("en-GB/description.txt", "identification claim")
        self.put("description", "Sound ideas for identical twins.", "en-GB")
        self.assertClean()
        self.put("subtitle", "Point your microphone", "en-CA")
        self.assertError("en-CA/subtitle.txt", "microphone")

    def test_identification_hint_elsewhere_is_a_warning(self):
        self.put("description", "Identifiziere jeden Vogel", "de-DE")
        self.assertWarning("de-DE/description.txt", "identification")
        self.assertClean()

    def test_guideline_extras(self):
        self.put("subtitle", "Sounds for kids")
        self.assertError("en-US/subtitle.txt", "Kids Category")
        self.put("description", "Also on Android.", "da")
        self.assertError("da/description.txt", "platform")
        self.put("name", "WildEar $2.99", "fi")
        self.assertError("fi/name.txt", "price")
        self.put("description", "Only 3,99 kr", "sv")
        self.assertWarning("sv/description.txt", "price")
        self.put("description", "<b>Wild</b>", "nl-NL")
        self.assertError("nl-NL/description.txt", "HTML")


class CrossLocaleTests(Fixture):
    def test_english_name_and_subtitle_must_differ(self):
        self.put("name", ENGLISH["en-US"][0].upper(), "en-GB")
        self.assertError("en-GB/name.txt", "same name as en-US")
        self.put("subtitle", ENGLISH["en-AU"][1] + "!", "en-CA")
        self.assertError("en-CA/subtitle.txt", "same subtitle as en-AU")

    def test_english_keyword_overlap_boundary(self):
        own = ["garden", "owl", "heron", "otter", "badger", "hedgehog"]
        self.put("keywords", ",".join(own + ["frog"]), "en-GB")  # 1 of 7 = 14%
        self.assertClean()
        self.put("keywords", ",".join(own + ["frog", "quiz"]), "en-GB")  # 2 of 8 = 25%
        self.assertError("en-GB/keywords.txt", "shares 2 of 8", "25%", "frog, quiz")

    def test_overlap_counts_words_and_plurals(self):
        self.put("keywords", "frogs pond,quizzes,owl,heron", "en-GB")
        self.assertError("en-GB/keywords.txt", "shares", "frog")

    def test_variant_pairs_must_differ(self):
        for first, second in vl.VARIANT_PAIRS:
            self.put("keywords", "wald,fluss", first)
            self.put("keywords", "Fluss,Wald", second)
            self.assertError(f"{second}/keywords.txt", f"same keyword words as {first}")


class IapAndCaptionTests(Fixture):
    def test_product_ids(self):
        data = iap()
        del data["com.mander.wildear.hint10"]
        data["com.mander.wildear.hint99"] = {"name": "x", "description": "y"}
        self.put_json("iap", data, "ja")
        self.assertError("iap/ja.json", "missing product id com.mander.wildear.hint10")
        self.assertError("iap/ja.json", "unknown product id com.mander.wildear.hint99")

    def test_limits(self):
        pid = "com.mander.wildear.lantern5"
        data = iap()
        data[pid] = {"name": "x" * 30, "description": "y" * 45}
        self.put_json("iap", data)
        self.assertClean()
        data[pid] = {"name": "x" * 31, "description": "y" * 46}
        self.put_json("iap", data)
        self.assertError(f"{pid} name", "31 characters, limit 30")
        self.assertError(f"{pid} description", "46 characters, limit 45")
        data[pid] = {"name": "x", "description": ""}
        self.put_json("iap", data)
        self.assertError(f"{pid} name", "shorter than 2")
        self.assertError(f"{pid} description", "missing or empty")

    def test_broken_json(self):
        self.put_json("iap", "{", "it")
        self.assertError("iap/it.json", "invalid JSON", "line 1")
        self.put_json("iap", '{"a": 1, "a": 2}', "it")
        self.assertError("iap/it.json", "duplicate keys: a")
        self.put_json("iap", "[]", "it")
        self.assertError("iap/it.json", "must be an object")

    def test_caption_count_and_type(self):
        for captions in (CAPTIONS[:5], CAPTIONS + ["One more"]):
            self.put_json("screenshots", captions, "he")
            self.assertError("screenshots/he.json", "need exactly 6")
        self.put_json("screenshots", CAPTIONS[:5] + [" "], "he")
        self.assertError("screenshots/he.json", "caption 6", "non-empty")
        self.put_json("screenshots", {"captions": CAPTIONS}, "he")
        self.assertError("screenshots/he.json", "must be a list")


if __name__ == "__main__":
    unittest.main()
