"""Offline tests for check_strings.py. Run: python3 -m unittest discover -s tools"""
import contextlib
import io
import re
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_strings as cs  # noqa: E402

REPO = Path(__file__).resolve().parent.parent


class Fixture(unittest.TestCase):
    """A temporary repo with one Swift file and as many languages as a test needs."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def strings(self, language, text):
        folder = self.root / "App/Resources" / f"{language}.lproj"
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "Localizable.strings").write_text(text, encoding="utf-8")

    def swift(self, source, name="View.swift"):
        folder = self.root / "App/Views"
        folder.mkdir(parents=True, exist_ok=True)
        (folder / name).write_text(source, encoding="utf-8")

    def errors(self):
        return cs.check(self.root)[0]

    def assertOneError(self, *fragments):
        errors = self.errors()
        self.assertEqual(len(errors), 1, errors)
        for fragment in fragments:
            self.assertIn(fragment, errors[0])


class ParserTests(unittest.TestCase):
    def test_comments_escapes_and_lines(self):
        text = '/* two\nlines */\n// one\n"a.b" = "say \\"hi\\"\\n\\U00e9 // not a comment";\n'
        self.assertEqual(cs.parse_strings(text), [("a.b", 'say "hi"\né // not a comment', 4)])

    def test_syntax_errors_report_a_line(self):
        cases = {
            '"a" = "1"\n"b" = "2";': "expected",
            '"a" = "1";\n"b" "2";': "expected",
            '"a" = "1";\n"b" = "2"': "expected",
            '"a" = "1;\n': "never closed",
            "/* open": "never closed",
            'a = "1";': "unexpected character",
            '"a" = "\\q";': "unknown escape",
        }
        for text, fragment in cases.items():
            with self.subTest(text=text):
                with self.assertRaises(cs.StringsError) as caught:
                    cs.parse_strings(text)
                self.assertIn(fragment, str(caught.exception))
                self.assertGreaterEqual(caught.exception.line, 1)


class PlaceholderTests(unittest.TestCase):
    def test_numbered_and_unnumbered_match(self):
        self.assertEqual(cs.placeholders("%@ %lld")[0], cs.placeholders("%2$lld %1$@")[0])

    def test_escaped_percent_is_not_a_placeholder(self):
        self.assertEqual(cs.placeholders("100%% of %lld"), ({1: "lld"}, [], False))

    def test_problems(self):
        self.assertIn("mixes", cs.placeholders("%1$@ %lld")[1][0])
        self.assertIn("gaps", cs.placeholders("%2$@")[1][0])
        self.assertIn("two different types", cs.placeholders("%1$@ %1$lld")[1][0])
        self.assertTrue(cs.placeholders("50 % of %@")[2])


class LanguageTests(Fixture):
    def setUp(self):
        super().setUp()
        self.strings("en", '"a.one" = "Hello %@";\n"a.two" = "%1$@: %2$lld";\n')

    def test_good_translation_may_reorder(self):
        self.strings("ja", '"a.one" = "%@ さん";\n"a.two" = "%2$lld (%1$@)";\n')
        self.assertEqual(self.errors(), [])

    def test_missing_and_extra_keys(self):
        self.strings("de", '"a.one" = "Hallo %@";\n"a.three" = "x";\n')
        errors = "\n".join(self.errors())
        self.assertIn("missing key 'a.two'", errors)
        self.assertIn("'a.three' is not in en", errors)

    def test_wrong_type(self):
        self.strings("fr", '"a.one" = "Salut %lld";\n"a.two" = "%1$@: %2$lld";\n')
        self.assertOneError("fr.lproj", ":1:", "'a.one'", "differ")

    def test_reordering_without_numbers_is_caught(self):
        self.strings("fr", '"a.one" = "Salut %@";\n"a.two" = "%lld: %@";\n')
        self.assertOneError("'a.two'", "differ")

    def test_lone_percent_in_format_string(self):
        self.strings("fr", '"a.one" = "%@ 100 %";\n"a.two" = "%1$@: %2$lld";\n')
        self.assertOneError("'a.one'", "lone %")

    def test_duplicate_key(self):
        self.strings("en", '"a.one" = "1";\n"a.one" = "2";\n')
        self.assertOneError(":2:", "duplicate key 'a.one'")

    def test_unreadable_translation(self):
        self.strings("da", '"a.one" = "Hej %@"\n')
        self.assertOneError("da.lproj", "expected")

    def test_english_is_required(self):
        (self.root / "App/Resources/en.lproj/Localizable.strings").unlink()
        self.assertOneError("is missing")


class SwiftUsageTests(Fixture):
    def test_missing_key_has_file_and_line(self):
        self.strings("en", '"a.one" = "1";\n')
        self.swift('let x = 1\nText(L("a.one"))\nText(L( "a.gone", x))\n')
        self.assertOneError("View.swift:3", "'a.gone'")

    def test_comments_are_ignored_and_urls_are_not_comments(self):
        self.strings("en", '"a.one" = "1";\n')
        self.swift('// L("a.no")\n/* L("a.never") */\nlet u = "https://x.test"; Text(L("a.one"))\n')
        self.assertEqual(self.errors(), [])

    def test_composed_keys_must_all_exist(self):
        self.strings("en", '"mood.any" = "a";\n"mood.dawn" = "d";\n')
        self.swift('var title: String { L("mood." + rawValue) }\n')
        self.assertOneError("'mood.night'")

    def test_interpolated_composed_key(self):
        self.strings("en", "".join(f'"flavor.{n}" = "x";\n' for n in range(8)))
        self.swift('L("flavor.\\(moodIndex(for: item))")\n')
        self.assertEqual(cs.check(self.root)[:2], ([], []))

    def test_unlisted_composed_prefix_is_an_error(self):
        self.strings("en", '"a.one" = "1";\n')
        self.swift('L("a." + name)\n')
        self.assertOneError("COMPOSED_KEYS")

    def test_keys_held_in_variables(self):
        self.strings("en", '"store.failed" = "f";\n"map.fog.thin" = "t";\n')
        self.swift('messageKey = "store.failed"\n'
                   'var key: String = a >= 0.5 ? "map.fog.thin" : "map.fog.thick"\n'
                   'private let key = "other.state.v1"\n'
                   'Image(systemName: "map.fill")\n')
        self.assertOneError("View.swift:2", "'map.fog.thick'")

    def test_unused_keys_are_listed_but_do_not_fail(self):
        self.strings("en", '"a.one" = "1";\n"a.spare" = "2";\n')
        self.swift('L("a.one")\n')
        self.assertEqual(cs.check(self.root)[:2], ([], ["a.spare"]))
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            self.assertEqual(cs.main([str(self.root)]), 0)
        self.assertIn("a.spare", output.getvalue())


class RepositoryTests(unittest.TestCase):
    def test_app_strings_pass(self):
        self.assertEqual(cs.check(REPO)[0], [])

    def test_composed_keys_match_the_swift_enums(self):
        models = (REPO / "App/Core/Models.swift").read_text(encoding="utf-8")
        radio = (REPO / "App/Core/Radio.swift").read_text(encoding="utf-8")
        book = (REPO / "App/Core/SoundBook.swift").read_text(encoding="utf-8")

        def raw_values(source, enum):
            body = re.search(rf"enum {enum}\b[^{{]*{{(.*?)(?:\n}}|}}\n)", source, re.S).group(1)
            values = []
            for line in re.findall(r"^\s*case ([a-z][^:.\n]*)$|\bcase ([a-z][\w, ]*)$", body, re.M):
                for part in "".join(line).split(","):
                    name, _, raw = part.partition("=")
                    values.append(raw.strip().strip('"') or name.strip())
            return values

        self.assertEqual(raw_values(models, "SoundCategory"), cs.COMPOSED_KEYS["category."])
        self.assertEqual(raw_values(models, "Continent"), cs.COMPOSED_KEYS["continent."])
        self.assertEqual(raw_values(models, "TimeOfDay"), cs.COMPOSED_KEYS["time."])
        self.assertEqual(raw_values(radio, "RadioMood"), cs.COMPOSED_KEYS["mood."])
        count = int(re.search(r"moodCount = (\d+)", book).group(1))
        self.assertEqual(len(cs.COMPOSED_KEYS["flavor."]), count)


if __name__ == "__main__":
    unittest.main()
