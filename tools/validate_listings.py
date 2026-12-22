#!/usr/bin/env python3
"""Check the App Store listing files against Apple's limits and the WildEar rules.

Usage:
    python3 tools/validate_listings.py [--root DIR] [--counts]

Reads (relative to --root, default: the repo root):
    fastlane/metadata/<locale>/{name,subtitle,keywords,promotional_text,description,release_notes}.txt
    docs/aso/iap/<locale>.json          {"<product id>": {"name": ..., "description": ...}} x 9
    docs/aso/screenshots/<locale>.json  list of exactly 6 captions

Exit status: 0 no errors (warnings allowed), 1 errors, 2 bad arguments.

Units (sources and caveats in docs/aso/RULES.md):
  * keywords: 100 UTF-8 BYTES (App Store Connect Help, platform version information).
  * everything else: characters, counted as UTF-16 code units (same as code points
    except emoji and other astral characters, which count 2; the stricter reading).
  * leading/trailing whitespace is not counted: fastlane deliver strips it.
Stdlib only.
"""
import argparse
import json
import re
import sys
import unicodedata
from itertools import combinations
from pathlib import Path

LOCALES = ("en-US", "en-GB", "en-AU", "en-CA", "ja", "de-DE", "fr-FR", "fr-CA", "ko",
           "zh-Hans", "zh-Hant", "es-ES", "es-MX", "pt-BR", "it", "nl-NL", "sv", "no",
           "da", "fi", "he")
EN_LOCALES = ("en-US", "en-GB", "en-AU", "en-CA")
VARIANT_PAIRS = (("fr-FR", "fr-CA"), ("es-ES", "es-MX"))

TEXT_FILES = ("name", "subtitle", "keywords", "promotional_text", "description",
              "release_notes")
CHAR_LIMITS = {"name": 30, "subtitle": 30, "promotional_text": 170,
               "description": 4000, "release_notes": 4000}
NAME_MIN = 2
KEYWORDS_MAX_BYTES = 100
MAX_KEYWORD_OVERLAP = 0.25  # English locales: must stay strictly below

_ID = "com.mander.wildear."
PRODUCT_IDS = tuple(_ID + s for s in (
    "worldpass", "continent.africa", "continent.asia", "continent.europe",
    "continent.northamerica", "continent.oceania", "continent.southamerica",
    "lantern5", "hint10"))
IAP_NAME_MIN, IAP_NAME_MAX, IAP_DESCRIPTION_MAX = 2, 30, 45
CAPTION_COUNT = 6

# Folders deliver itself understands, besides locale codes.
SPECIAL_DIRS = {"default", "review_information", "trade_representative_contact_information",
                "app_clip_review_information"}
OTHER_DELIVER_FILES = {"support_url", "marketing_url", "privacy_url",
                       "apple_tv_privacy_policy"}
LOCALE_HINTS = {"en": "en-US", "de": "de-DE", "fr": "fr-FR", "es": "es-ES", "pt": "pt-BR",
                "nl": "nl-NL", "nb": "no", "no-NO": "no", "zh": "zh-Hans", "iw": "he",
                "ja-JP": "ja", "ko-KR": "ko", "it-IT": "it", "sv-SE": "sv",
                "da-DK": "da", "fi-FI": "fi"}

# Trademarks and competitor names: banned in every field, matched anywhere.
BANNED_ANYWHERE = (
    "pokemon", "pokedex", "pokeball", "poke ball", "pocket monster",
    "ポケモン", "ポケットモンスター", "ポケデックス", "포켓몬", "宝可梦", "寶可夢",
    "神奇宝贝", "神奇寶貝", "口袋妖怪", "宠物小精灵", "寵物小精靈", "פוקימון",
    "birdnet", "shazam", "inaturalist")
# Banned as whole words only ("firebird" must not trip "ebird").
BANNED_WORDS = ("merlin", "ebird")
# Banned in keywords; a warning in name, subtitle and screenshot captions.
KEYWORD_BANNED_WORDS = ("app", "apps", "free", "iphone", "ipad", "best")
# Same idea in other languages: warning only, keywords only.
LOCAL_FILLER_WORDS = ("gratis", "gratuit", "gratuite", "kostenlos", "gratuito", "ilmainen")
LOCAL_FILLER_PARTS = ("無料", "免费", "免費", "무료", "חינם", "アプリ", "应用", "應用", "앱")
CATEGORY_WORDS = ("game", "games", "education", "reference")

# Identification claims (the app never identifies anything). Error in English locales.
ID_CLAIM = re.compile(r"(?<![a-z])(identif[a-z]*|recognition|detector|detection|"
                      r"(?:bird|sound|song|call|animal|frog)[ -]?ids?)(?![a-z])")
MIC = re.compile(r"(?<![a-z])(mic|microphone)(?![a-z])")
# Other languages: warning only.
ID_HINTS = ("identif", "erkennung", "reconnaissance", "reconocimiento", "reconhecimento",
            "riconoscimento", "herkenning", "igenkanning", "gjenkjenning", "genkendelse",
            "tunnistin", "tunnistus", "識別", "识别", "辨识", "辨識", "식별", "זיהוי")

PRICE = re.compile(r"[$€£¥₩₪]\s?\d|\d\s?(?:[$€£¥₩₪円원]|元(?!素))|"
                   r"\d[.,]\d{2}\s?(?:usd|eur|gbp|chf|sek|nok|dkk|kr)(?![a-z])")
OTHER_PLATFORM = re.compile(r"(?<![a-z])(android|google play)(?![a-z])")
FOR_KIDS = re.compile(r"(?<![a-z])for (kids|children)(?![a-z])")
HTML = re.compile(r"</?[A-Za-z][^<>]*>|&(?:[A-Za-z]+|#\d+);")
BAD_SEPARATORS = "，、،﹐﹑､;；؛"

# Function words that may legitimately appear in both name and subtitle.
STOPWORDS = {
    "en": "a an and or of the to for in on at by with your my our from",
    "de": "der die das den dem des ein eine einen einem einer und oder von vom zu zum "
          "zur im in am an auf mit für dein deine",
    "fr": "le la les un une des du de et ou à au aux en dans sur avec pour par ton ta "
          "tes votre vos",
    "es": "el la los las un una unos unas de del y o en con por para tu tus su sus al",
    "pt": "os as um uma de do da dos das e ou em no na nos nas com por para seu sua",
    "it": "il lo la gli le un uno una di del della dei degli delle ed in nel nella "
          "con per su da al alla tuo tua",
    "nl": "de het een en of van voor in op met je jouw",
    "sv": "en ett och eller av för på med din ditt dina att det den",
    "no": "en et ei og eller av for på med din ditt dine at det den til",
    "da": "en et og eller af for på med din dit dine at det den til",
    "fi": "ja tai",
    "he": "של את עם על",
}


def fold(text):
    """Case-, width- and diacritic-insensitive form (kana voicing marks are kept)."""
    out = []
    for ch in unicodedata.normalize("NFKD", text):
        cp = ord(ch)
        if 0x0300 <= cp <= 0x036F or (0x0591 <= cp <= 0x05C7
                                      and unicodedata.category(ch) == "Mn"):
            continue
        out.append(ch)
    return unicodedata.normalize("NFC", "".join(out)).casefold()


def is_cjk(ch):
    cp = ord(ch)
    return (0x3005 <= cp <= 0x3007 or 0x3040 <= cp <= 0x30FF or 0x3130 <= cp <= 0x318F
            or 0x31F0 <= cp <= 0x31FF or 0x3400 <= cp <= 0x4DBF or 0x4E00 <= cp <= 0x9FFF
            or 0x1100 <= cp <= 0x11FF or 0xAC00 <= cp <= 0xD7AF or 0xF900 <= cp <= 0xFAFF
            or 0x20000 <= cp <= 0x3FFFF)


def has_cjk(text):
    return any(is_cjk(ch) for ch in text)


def runs(text):
    """Split folded text into (other-script words, CJK runs)."""
    words, cjk, current, current_cjk = [], [], "", False
    for ch in fold(text) + " ":
        is_word = unicodedata.category(ch)[0] in "LNM"
        ch_cjk = is_word and is_cjk(ch)
        if current and (not is_word or ch_cjk != current_cjk):
            (cjk if current_cjk else words).append(current)
            current = ""
        if is_word:
            current, current_cjk = current + ch, ch_cjk
    return words, cjk


def compact(text):
    """Folded letters and digits only, for substring and equality tests."""
    return "".join(c for c in fold(text) if unicodedata.category(c)[0] in "LNM")


def singular(word):
    """Rough English singular, so 'bird'/'birds' count as the same word."""
    if word == "quizzes":
        return "quiz"
    if len(word) > 4 and word.endswith("ies"):
        return word[:-3] + "y"
    if len(word) > 4 and word.endswith(("ches", "shes", "sses", "xes")):
        return word[:-2]
    if len(word) > 3 and word.endswith("s") and not word.endswith("ss"):
        return word[:-1]
    return word


def content_words(text, locale):
    """{comparison key: folded word} for non-CJK words that carry meaning."""
    lang = locale.split("-")[0]
    stop = {fold(w) for w in STOPWORDS.get(lang, "").split()}
    found = {}
    for word in runs(text)[0]:
        if len(word) >= 2 and word not in stop:
            found[singular(word) if lang == "en" else word] = word
    return found


def keyword_word_set(items, locale):
    result = set()
    for item in items:
        result.update(content_words(item, locale))
        result.update(runs(item)[1])
    return result


def has_word(folded, word):
    return re.search(rf"(?<![a-z0-9]){re.escape(word)}(?![a-z0-9])", folded) is not None


def chars(text):
    return len(text.encode("utf-16-le", "surrogatepass")) // 2


class Report:
    def __init__(self, root):
        self.root = root
        self.errors = []
        self.warnings = []

    def _line(self, path, message):
        return f"{path.relative_to(self.root).as_posix()}: {message}"

    def error(self, path, message):
        self.errors.append(self._line(path, message))

    def warn(self, path, message):
        self.warnings.append(self._line(path, message))


def check_content(report, path, text, locale, field, where=""):
    """Word rules shared by every text. field: a TEXT_FILES name, 'iap' or 'caption'."""
    folded = fold(text)
    prefix = f"{where}: " if where else ""
    for term in BANNED_ANYWHERE:
        if fold(term) in folded:
            report.error(path, f"{prefix}banned term '{term}' (trademark or competitor)")
    for term in BANNED_WORDS:
        if has_word(folded, term):
            report.error(path, f"{prefix}banned term '{term}' (competitor app name; if "
                               "you mean the falcon, rephrase)")
    for term in KEYWORD_BANNED_WORDS:
        if has_word(folded, term):
            if field == "keywords":
                report.error(path, f"{prefix}banned keyword '{term}'")
            elif field in ("name", "subtitle", "caption"):
                report.warn(path, f"{prefix}'{term}' is filler or pricing wording here")

    if locale in EN_LOCALES:
        for match in sorted({m.group(1) for m in ID_CLAIM.finditer(folded)}):
            report.error(path, f"{prefix}'{match}' reads as an identification claim; "
                               "WildEar does not identify sounds or animals")
        if field in ("name", "subtitle", "keywords") and MIC.search(folded):
            report.error(path, f"{prefix}mentions a microphone; WildEar has no "
                               "microphone feature")
        if FOR_KIDS.search(folded):
            report.error(path, f"{prefix}'for kids/children' is reserved for the Kids "
                               "Category (Guideline 2.3.8)")
        if field == "keywords" and (has_word(folded, "kids")
                                    or has_word(folded, "children")):
            report.warn(path, f"{prefix}'kids/children' may be read as a Kids Category "
                              "term (Guideline 2.3.8)")
    else:
        for hint in ID_HINTS:
            if fold(hint) in folded:
                report.warn(path, f"{prefix}'{hint}' may read as an identification "
                                  "claim; check the wording")

    if OTHER_PLATFORM.search(folded):
        report.error(path, f"{prefix}names another mobile platform (Guideline 2.3.10)")
    if PRICE.search(folded):
        if field in ("name", "subtitle", "keywords", "caption"):
            report.error(path, f"{prefix}contains a price (Guideline 2.3.7)")
        else:
            report.warn(path, f"{prefix}contains a price; prices differ by storefront")

    if field == "keywords":
        for term in LOCAL_FILLER_WORDS:
            if has_word(folded, term):
                report.warn(path, f"{prefix}'{term}' is pricing wording; avoid it")
        for term in LOCAL_FILLER_PARTS:
            if fold(term) in folded:
                report.warn(path, f"{prefix}'{term}' means free/app; avoid it")
        for term in CATEGORY_WORDS:
            if has_word(folded, term):
                report.warn(path, f"{prefix}'{term}' is a category name; Apple advises "
                                  "against repeating categories in keywords")


def read_text(report, path):
    """The text deliver would upload, or None when the file is unusable."""
    if not path.is_file():
        report.error(path, "missing file")
        return None
    try:
        raw = path.read_bytes().decode("utf-8")
    except (OSError, UnicodeDecodeError) as exc:
        report.error(path, f"not readable UTF-8 ({exc})")
        return None
    if raw.startswith("\ufeff"):
        report.error(path, "starts with a byte order mark (BOM); save as UTF-8 without BOM")
        raw = raw.lstrip("\ufeff")
    text = raw.strip(" \t\r\n\f\v\0")  # what Ruby's String#strip removes
    if not text.strip():
        report.error(path, "file is empty")
        return None
    bad = sorted({f"U+{ord(c):04X}" for c in text
                  if unicodedata.category(c) == "Cc" and c not in "\n\r\t"})
    if bad:
        report.error(path, f"contains control characters: {', '.join(bad)}")
    if not unicodedata.is_normalized("NFC", text):
        report.error(path, "text is not NFC-normalized (it wastes characters and bytes)")
    return text


def check_length(report, path, text, limit, where=""):
    size = chars(text)
    if size > limit:
        prefix = f"{where}: " if where else ""
        report.error(path, f"{prefix}{size} characters, limit {limit} "
                           f"({size - limit} over)")


def check_keywords(report, path, text):
    """Format and size rules. Returns the non-empty, stripped items."""
    if any(c in text for c in "\n\r\t"):
        report.error(path, "keywords must be one line without tabs")
    for sep in BAD_SEPARATORS:
        if sep in text:
            report.error(path, f"contains '{sep}' (U+{ord(sep):04X}); separate keywords "
                               "with the ASCII comma ',' only")
    invisible = sorted({f"U+{ord(c):04X}" for c in text
                        if unicodedata.category(c) == "Cf"})
    if invisible:
        report.error(path, f"contains invisible characters: {', '.join(invisible)}")
    size = len(text.encode("utf-8"))
    if size > KEYWORDS_MAX_BYTES:
        report.error(path, f"{size} bytes in UTF-8 ({chars(text)} characters), limit "
                           f"{KEYWORDS_MAX_BYTES} bytes ({size - KEYWORDS_MAX_BYTES} over)")

    items = []
    for number, raw in enumerate(text.split(","), 1):
        item = raw.strip()
        if not item:
            report.error(path, f"item {number} is empty (leading, trailing or doubled "
                               "comma)")
            continue
        if item != raw:
            report.error(path, f"item {number} '{item}' has a space next to a comma")
        if "  " in item:
            report.warn(path, f"item {number} '{item}' has a double space")
        if has_cjk(item):
            if len(item) < 2:
                report.warn(path, f"item {number} '{item}' is a single character")
        elif len(item) < 3:
            report.error(path, f"item {number} '{item}' is too short; Apple requires each "
                               "keyword to be greater than two characters")
        items.append(item)
    return items


def check_repeats(report, folder, locale, name, subtitle, items):
    name_words = content_words(name or "", locale)
    sub_words = content_words(subtitle or "", locale)
    name_all, sub_all = compact(name or ""), compact(subtitle or "")

    path = folder / "subtitle.txt"
    for key in sorted(name_words.keys() & sub_words.keys()):
        report.error(path, f"'{sub_words[key]}' repeats a word from name.txt "
                           f"('{name_words[key]}')")
    shared_cjk = {r for r in runs(name or "")[1] if len(r) >= 2 and r in sub_all}
    shared_cjk |= {r for r in runs(subtitle or "")[1] if len(r) >= 2 and r in name_all}
    for run in sorted(shared_cjk):
        report.error(path, f"'{run}' appears in both name.txt and subtitle.txt")

    path = folder / "keywords.txt"
    seen_items, seen_words = {}, {}
    for item in items:
        whole = compact(item)
        if whole and whole in seen_items:
            report.error(path, f"'{item}' is listed twice")
            continue
        seen_items[whole] = item
        words = content_words(item, locale)
        hit = set()
        for source, source_words, source_all in (("name.txt", name_words, name_all),
                                                 ("subtitle.txt", sub_words, sub_all)):
            if has_cjk(item) and whole in source_all:
                report.error(path, f"'{item}' repeats text in {source}")
                hit.add(source)
                continue
            for key in sorted(words.keys() & source_words.keys()):
                report.error(path, f"'{words[key]}' (in '{item}') repeats "
                                   f"'{source_words[key]}' from {source}")
        for key, word in words.items():
            if key in seen_words:
                report.error(path, f"'{word}' (in '{item}') repeats "
                                   f"'{seen_words[key][0]}' (in '{seen_words[key][1]}')")
        for key, word in words.items():
            seen_words.setdefault(key, (word, item))


def check_metadata(report, locale):
    """Returns the values the cross-locale checks need."""
    folder = report.root / "fastlane" / "metadata" / locale
    values = {}
    for field in TEXT_FILES:
        path = folder / f"{field}.txt"
        text = read_text(report, path)
        if text is None:
            continue
        values[field] = text
        check_content(report, path, text, locale, field)
        if field in CHAR_LIMITS:
            check_length(report, path, text, CHAR_LIMITS[field])
        if field == "name" and chars(text) < NAME_MIN:
            report.error(path, f"shorter than {NAME_MIN} characters")
        if field in ("name", "subtitle") and any(c in text for c in "\n\r\t"):
            report.error(path, "must be a single line")
        if field in ("promotional_text", "description", "release_notes"):
            tag = HTML.search(text)
            if tag:
                report.error(path, f"contains HTML '{tag.group()}'; use plain text")
    if "keywords" in values:
        values["items"] = check_keywords(report, folder / "keywords.txt", values["keywords"])
    check_repeats(report, folder, locale, values.get("name"), values.get("subtitle"),
                  values.get("items", []))
    if folder.is_dir():
        known = set(TEXT_FILES) | OTHER_DELIVER_FILES
        for extra in sorted(folder.glob("*.txt")):
            if extra.stem not in known:
                report.warn(extra, "unknown file name; deliver ignores it")
    return values


def _unique_keys(pairs):
    keys = [k for k, _ in pairs]
    duplicates = sorted({k for k in keys if keys.count(k) > 1})
    if duplicates:
        raise ValueError(f"duplicate keys: {', '.join(duplicates)}")
    return dict(pairs)


def read_json(report, path):
    if not path.is_file():
        report.error(path, "missing file")
        return None
    try:
        return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=_unique_keys)
    except (OSError, ValueError) as exc:
        report.error(path, f"invalid JSON: {exc}")
        return None


def check_iap(report, locale):
    path = report.root / "docs" / "aso" / "iap" / f"{locale}.json"
    data = read_json(report, path)
    if data is None:
        return
    if not isinstance(data, dict):
        report.error(path, "top level must be an object keyed by product id")
        return
    for pid in PRODUCT_IDS:
        if pid not in data:
            report.error(path, f"missing product id {pid}")
    names = {}
    for pid, entry in data.items():
        if pid not in PRODUCT_IDS:
            report.error(path, f"unknown product id {pid}")
            continue
        if not isinstance(entry, dict):
            report.error(path, f'{pid}: value must be {{"name": ..., "description": ...}}')
            continue
        for extra in sorted(set(entry) - {"name", "description"}):
            report.warn(path, f"{pid}: unexpected key '{extra}'")
        for key, limit in (("name", IAP_NAME_MAX), ("description", IAP_DESCRIPTION_MAX)):
            where = f"{pid} {key}"
            value = entry.get(key)
            if not isinstance(value, str) or not value.strip():
                report.error(path, f"{where}: missing or empty")
                continue
            if value != value.strip() or "\n" in value:
                report.error(path, f"{where}: has a line break or surrounding spaces")
            value = value.strip()
            check_length(report, path, value, limit, where)
            check_content(report, path, value, locale, "iap", where)
            if key == "name":
                if chars(value) < IAP_NAME_MIN:
                    report.error(path, f"{where}: shorter than {IAP_NAME_MIN} characters")
                if compact(value) in names:
                    report.warn(path, f"{where}: same display name as {names[compact(value)]}")
                names[compact(value)] = pid


def check_screenshots(report, locale):
    path = report.root / "docs" / "aso" / "screenshots" / f"{locale}.json"
    data = read_json(report, path)
    if data is None:
        return
    if not isinstance(data, list):
        report.error(path, f"top level must be a list of {CAPTION_COUNT} captions")
        return
    if len(data) != CAPTION_COUNT:
        report.error(path, f"{len(data)} captions, need exactly {CAPTION_COUNT}")
    seen = set()
    for number, caption in enumerate(data, 1):
        where = f"caption {number}"
        if not isinstance(caption, str) or not caption.strip():
            report.error(path, f"{where}: must be a non-empty string")
            continue
        check_content(report, path, caption, locale, "caption", where)
        if compact(caption) in seen:
            report.warn(path, f"{where}: duplicates an earlier caption")
        seen.add(compact(caption))


def check_unknown_locales(report):
    metadata = report.root / "fastlane" / "metadata"
    found = []
    if metadata.is_dir():
        found += [(p, p.name) for p in metadata.iterdir()
                  if p.is_dir() and p.name not in SPECIAL_DIRS]
    for kind in ("iap", "screenshots"):
        found += [(p, p.stem) for p in (report.root / "docs" / "aso" / kind).glob("*.json")]
    for path, code in sorted(found):
        if code not in LOCALES:
            hint = f" (use '{LOCALE_HINTS[code]}')" if code in LOCALE_HINTS else ""
            report.error(path, f"'{code}' is not one of the {len(LOCALES)} listing "
                               f"locales{hint}")


def check_cross_locale(report, listings):
    def path_of(locale, field):
        return report.root / "fastlane" / "metadata" / locale / f"{field}.txt"

    def words_of(locale):
        return keyword_word_set(listings[locale].get("items", []), locale)

    for first, second in combinations(EN_LOCALES, 2):
        for field in ("name", "subtitle"):
            a, b = listings[first].get(field), listings[second].get(field)
            if a and b and compact(a) == compact(b):
                report.error(path_of(second, field),
                             f"same {field} as {first}; English locales must differ")
        a, b = words_of(first), words_of(second)
        if a and b:
            shared = sorted(a & b)
            smaller = min(len(a), len(b))
            ratio = len(shared) / smaller
            if ratio >= MAX_KEYWORD_OVERLAP:
                report.error(path_of(second, "keywords"),
                             f"shares {len(shared)} of {smaller} keyword words with "
                             f"{first} ({ratio:.0%}, must be under "
                             f"{MAX_KEYWORD_OVERLAP:.0%}): {', '.join(shared)}")
    for first, second in VARIANT_PAIRS:
        a, b = words_of(first), words_of(second)
        if a and a == b:
            report.error(path_of(second, "keywords"),
                         f"same keyword words as {first}; the two must not be identical")


def validate(root):
    """Run every check. Returns (Report, {locale: values})."""
    report = Report(Path(root).resolve())
    listings = {}
    for locale in LOCALES:
        listings[locale] = check_metadata(report, locale)
        check_iap(report, locale)
        check_screenshots(report, locale)
    check_unknown_locales(report)
    check_cross_locale(report, listings)
    return report, listings


def counts_table(listings):
    lines = ["locale   name/30 subtitle/30 keywords-bytes/100 (chars) promo/170 desc/4000"]
    for locale, v in listings.items():
        def n(field):
            return chars(v[field]) if field in v else "-"
        kw = v.get("keywords")
        kw_size = f"{len(kw.encode('utf-8'))} ({chars(kw)})" if kw else "-"
        lines.append(f"{locale:<8} {n('name'):>7} {n('subtitle'):>11} {kw_size:>26} "
                     f"{n('promotional_text'):>9} {n('description'):>9}")
    return "\n".join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--root", default=Path(__file__).resolve().parent.parent,
                        help="repository root (default: parent of tools/)")
    parser.add_argument("--counts", action="store_true",
                        help="also print the length of every listing field")
    args = parser.parse_args(argv)
    if not Path(args.root).is_dir():
        parser.error(f"{args.root} is not a directory")
    report, listings = validate(args.root)
    if args.counts:
        print(counts_table(listings))
    for line in report.warnings:
        print(f"WARNING {line}")
    for line in report.errors:
        print(f"ERROR {line}")
    print(f"{len(LOCALES)} locales checked: {len(report.errors)} error(s), "
          f"{len(report.warnings)} warning(s)")
    return 1 if report.errors else 0


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(errors="backslashreplace")
    sys.exit(main())
