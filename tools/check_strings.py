#!/usr/bin/env python3
"""Checks every App/Resources/*.lproj/Localizable.strings against English and the Swift code.

Errors (exit 1): bad syntax, duplicate keys, a key set that differs from en, placeholders that
differ from en, and keys the code asks for that en does not have. Unused en keys are only listed.

Run: python3 tools/check_strings.py [repo root]
"""
import re
import sys
from pathlib import Path

CATEGORIES = ["birds", "mammals", "animals", "insects", "arachnids", "frogs", "ocean", "fantasy"]

# Keys that App/Localization.swift builds at run time: prefix -> every possible ending.
# Keep in step with the enums in App/Core (the tests compare them).
COMPOSED_KEYS = {
    "habitat.": CATEGORIES,
    "category.": CATEGORIES,
    "tagline.": CATEGORIES,
    "continent.": ["africa", "asia", "europe", "north-america", "oceania", "south-america",
                   "ocean", "dreamland"],
    "mood.": ["any", "dawn", "night"],
    "time.": ["dawn", "day", "night"],
    "flavor.": [str(n) for n in range(8)],   # SoundBook's Flavor.moodCount
}

STRING = r'"((?:[^"\\\n]|\\.)*)"'
TOKEN = re.compile(r'(?P<space>\s+)|(?P<comment>/\*.*?\*/|//[^\n]*)'
                   r'|(?P<string>"(?:[^"\\]|\\.)*")|(?P<punct>[=;])', re.S)
ESCAPE = re.compile(r'\\(U[0-9A-Fa-f]{4}|.)', re.S)
ESCAPES = {'"': '"', "\\": "\\", "'": "'", "n": "\n", "r": "\r", "t": "\t"}
PLACEHOLDER = re.compile(r"%(?:(\d+)\$)?[-+#0']*\d*(?:\.\d+)?(hh|h|ll|l|q|z|t|j|L)?([@diouxXeEfFgGaAcCsSp])")

L_CALL = re.compile(r'(?<![A-Za-z0-9_.])L\(\s*' + STRING + r'(\s*\+)?')
# `messageKey = "a.b"`, `var key: String = x ? "a.b" : "a.c"`: keys that reach L() in a variable.
KEY_ASSIGNMENT = re.compile(r'\b\w*(?:key|Key)\b\s*(?::\s*String\??\s*)?=(?!=)')
DOTTED = re.compile(r'"([A-Za-z][A-Za-z0-9_-]*(?:\.[A-Za-z0-9_-]+)+)"')


class StringsError(ValueError):
    def __init__(self, line, message):
        super().__init__(message)
        self.line = line


def unescape(literal, line):
    def replace(match):
        code = match.group(1)
        if code.startswith("U") and len(code) == 5:
            return chr(int(code[1:], 16))
        if code not in ESCAPES:
            raise StringsError(line, f"unknown escape \\{code}")
        return ESCAPES[code]

    return ESCAPE.sub(replace, literal[1:-1])


def parse_strings(text):
    """Returns [(key, value, line)] in file order, duplicates included. Raises StringsError."""
    tokens, position, line = [], 0, 1
    while position < len(text):
        match = TOKEN.match(text, position)
        if not match:
            if text.startswith("/*", position):
                raise StringsError(line, "comment is never closed")
            if text[position] == '"':
                raise StringsError(line, "string is never closed")
            raise StringsError(line, f"unexpected character {text[position]!r}")
        if match.lastgroup in ("string", "punct"):
            tokens.append((match.lastgroup, match.group(), line))
        line += match.group().count("\n")
        position = match.end()

    entries = []
    for start in range(0, len(tokens), 4):
        group = tokens[start:start + 4]
        first_line = group[0][2]
        shape = [kind if kind == "string" else value for kind, value, _ in group]
        if shape != ["string", "=", "string", ";"]:
            raise StringsError(first_line, 'expected "key" = "value";')
        entries.append((unescape(group[0][1], first_line), unescape(group[2][1], first_line), first_line))
    return entries


def placeholders(value):
    """({argument position: type}, [problems], has a lone %) for one format string."""
    found, lone, position = [], False, value.find("%")
    while position != -1:
        if value.startswith("%%", position):
            end = position + 2
        else:
            match = PLACEHOLDER.match(value, position)
            if match:
                number, length, conversion = match.groups()
                kind = (length or "") + ("d" if conversion == "i" else conversion)
                found.append((int(number) if number else None, kind))
                end = match.end()
            else:
                lone, end = True, position + 1
        position = value.find("%", end)

    problems, arguments = [], {}
    numbered = [number for number, _ in found if number is not None]
    if numbered and len(numbered) != len(found):
        problems.append("mixes numbered and unnumbered placeholders")
    for index, (number, kind) in enumerate(found, 1):
        slot = number if number is not None else index
        if arguments.setdefault(slot, kind) != kind:
            problems.append(f"argument {slot} is used with two different types")
    if sorted(arguments) != list(range(1, len(arguments) + 1)):
        problems.append("placeholder numbers must run from 1 without gaps")
    return arguments, problems, lone


def describe(arguments):
    return ", ".join(f"{slot}:%{kind}" for slot, kind in sorted(arguments.items())) or "none"


def load_strings(path, label, errors):
    """{key: (value, line)}, or None if the file cannot be read."""
    try:
        entries = parse_strings(path.read_text(encoding="utf-8-sig"))
    except UnicodeDecodeError:
        errors.append(f"{label}: not valid UTF-8")
        return None
    except StringsError as problem:
        errors.append(f"{label}:{problem.line}: {problem}")
        return None
    table = {}
    for key, value, line in entries:
        if key in table:
            errors.append(f"{label}:{line}: duplicate key {key!r} (first on line {table[key][1]})")
        else:
            table[key] = (value, line)
    return table


def check_translation(english, table, label, errors):
    for key in sorted(english.keys() - table.keys()):
        errors.append(f"{label}: missing key {key!r}")
    for key in sorted(table.keys() - english.keys()):
        errors.append(f"{label}:{table[key][1]}: key {key!r} is not in en")
    for key, (value, line) in table.items():
        if key not in english:
            continue
        wanted = placeholders(english[key][0])[0]
        arguments, problems, lone = placeholders(value)
        for problem in problems:
            errors.append(f"{label}:{line}: {key!r} {problem}")
        if arguments != wanted:
            errors.append(f"{label}:{line}: {key!r} placeholders differ from en "
                          f"(en {describe(wanted)}; here {describe(arguments)})")
        elif wanted and lone:
            errors.append(f"{label}:{line}: {key!r} has a lone % in a format string (write %%)")


def strip_comments(source):
    """Swift source without comments; string literals and line numbers stay as they were."""
    pieces = re.split(r'("""(?:.|\n)*?"""|#"[^\n]*?"#|"(?:[^"\\\n]|\\.)*"|//[^\n]*|/\*(?:.|\n)*?\*/)',
                      source)
    for index in range(1, len(pieces), 2):
        if pieces[index].startswith(("//", "/*")):
            pieces[index] = "\n" * pieces[index].count("\n")
    return "".join(pieces)


def scan_swift(root, prefixes):
    """Returns ({key: "file:line" that needs it}, [errors], every dotted string literal)."""
    needed, errors, literals = {}, [], set()
    for path in sorted((root / "App").rglob("*.swift")):
        source = strip_comments(path.read_text(encoding="utf-8"))
        name = path.relative_to(root).as_posix()
        literals.update(DOTTED.findall(source))
        for match in L_CALL.finditer(source):
            where = f"{name}:{source.count(chr(10), 0, match.start()) + 1}"
            key, concatenated = match.group(1), match.group(2)
            if not concatenated and "\\(" not in key:
                needed.setdefault(key, where)
                continue
            prefix = key.split("\\(")[0]
            if prefix not in COMPOSED_KEYS:
                errors.append(f"{where}: key built at run time from {prefix!r}; "
                              "list its endings in COMPOSED_KEYS")
                continue
            for ending in COMPOSED_KEYS[prefix]:
                needed.setdefault(prefix + ending, where)
        for number, line in enumerate(source.split("\n"), 1):
            assignment = KEY_ASSIGNMENT.search(line)
            if not assignment:
                continue
            for key in DOTTED.findall(line[assignment.end():]):
                if key.split(".")[0] in prefixes:
                    needed.setdefault(key, f"{name}:{number}")
    return needed, errors, literals


def check(root):
    """Returns (errors, unused en keys, {language: key count})."""
    root = Path(root)
    errors, counts = [], {}
    files = {path.parent.name[:-len(".lproj")]: path
             for path in sorted((root / "App/Resources").glob("*.lproj/Localizable.strings"))}
    if "en" not in files:
        return ["App/Resources/en.lproj/Localizable.strings is missing"], [], counts

    tables = {}
    for language, path in files.items():
        table = load_strings(path, path.relative_to(root).as_posix(), errors)
        if table is not None:
            tables[language] = table
            counts[language] = len(table)
    english = tables.get("en")
    if english is None:
        return errors, [], counts

    english_label = files["en"].relative_to(root).as_posix()
    for key, (value, line) in english.items():
        arguments, problems, lone = placeholders(value)
        if arguments and lone:
            problems.append("has a lone % in a format string (write %%)")
        errors += [f"{english_label}:{line}: {key!r} {problem}" for problem in problems]
    for language, table in tables.items():
        if language != "en":
            check_translation(english, table, files[language].relative_to(root).as_posix(), errors)

    needed, swift_errors, literals = scan_swift(root, {key.split(".")[0] for key in english})
    errors += swift_errors
    errors += [f"{where}: key {key!r} is not in en" for key, where in sorted(needed.items())
               if key not in english]
    unused = sorted(english.keys() - needed.keys() - literals)
    return errors, unused, counts


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    root = Path(argv[0]) if argv else Path(__file__).resolve().parent.parent
    errors, unused, counts = check(root)
    for error in errors:
        print(f"error: {error}")
    if unused:
        print(f"unused keys ({len(unused)}):")
        for key in unused:
            print(f"  {key}")
    summary = ", ".join(f"{language} {count}" for language, count in sorted(counts.items()))
    print(f"{len(errors)} error(s), {len(unused)} unused key(s). Keys: {summary or 'none'}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
