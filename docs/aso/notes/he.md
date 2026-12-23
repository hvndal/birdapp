# he listing notes (Israel)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `il`, software, up to 12 results per query, checked 2026-12-22/23 UTC): 11 queries, 76 distinct apps (almost all with English descriptions): קולות של חיות, קולות ציפורים, צלילי טבע, קולות בעלי חיים, חידון חיות, צלילים לשינה, ציוץ ציפורים, קולות חיות, נחש את החיה, ציפורים בישראל, קולות טבע להרגעה. Two of them (קולות בעלי חיים, קולות טבע להרגעה) returned HTTP 403 on every try and gave no data; נחש את החיה returned no apps.
The counts say how many distinct apps have the string anywhere in their title. They show how
sellers word listings, not how often people search, and the sample is shaped by the queries.

| String in title | Apps |
|---|---|
| חיות | 1 |
| קול | 0 |
| צליל | 0 |
| חידון | 0 |
| ציפור | 0 |
| טבע | 0 |
| שינה | 0 |
| נחש | 0 |

What the result lists showed:

- Hebrew queries returned mostly English-language apps. Native wording is rare, so ranking may be easy. This is an inference from titles, not a measurement.
- "קולות של חיות": soundboards for small children and one Hebrew learning game.
- "ציוץ ציפורים", "קולות ציפורים": identification tools, hunting games and soundboards.
- "צלילי טבע", "צלילים לשינה": sleep and white-noise apps.
- "חידון חיות": general trivia and quiz games, no animal-sound game in Hebrew.

Hebrew is an additional localization in Israel, where English (U.K.) is the default (docs/aso/RULES.md, section 5). English queries are left to en-GB.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (28/30) | WildEar: חידון קולות של חיות | Quiz plus the most natural phrase for animal sounds (also matches without של) |
| Subtitle (23/30) | צלילי טבע, ציוץ ציפורים | Nature sounds and birdsong, the two other phrases |
| Keywords (99/100 bytes) | `בעלי חיים,נחשו,ינשוף,אריה,זאב,צפרדע,לווייתן,חרקים,שינה` | Extra phrase and single words; lion and wolf are free sounds with Hebrew names; nothing repeated from name or subtitle |

## Target phrases (words combine only within this localization)

קולות של חיות; קולות חיות; חידון חיות; קולות בעלי חיים; ציוץ ציפורים; צלילי טבע; נחשו; ינשוף; אריה; זאב; צפרדע; לווייתן.

## Deliberately left out

Anything about identifying animals ("זיהוי"); "לילדים" (not in the Kids category); "חינם"; brand names. Prefixed forms (ו, ה, ל) were avoided in name, subtitle and keywords because it is not known whether Apple strips them.

Sleep terms are included because the mixer and radio have a sleep timer. They are a weak fit:
the sounds are animal voices, not white noise.

## To try later

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: קולות חיות וציפורים` (28/30).
- Name: `WildEar: קולות בעלי חיים` (24/30).
- Subtitle: `ציוץ ציפורים, צלילים לשינה` (26/30).
- Subtitle: `נחשו מי: ציפורים וצלילי טבע` (27/30).
- Keywords: `מפה`, `רדיו`, `אוסף`, `לילה` in place of `שינה` or `חרקים`; `לוויתן` as the other common spelling.
- Screenshots: lead with guess-who instead of the map.

Keywords are 99 bytes but only 54 characters. If App Store Connect accepts 100 characters (RULES.md, section 1), there is room to add `רדיו,לילה,אוסף,מפה,עולם,דרכון,מיקסר,טיימר`.

## Second editorial pass

A second agent pass, not a native speaker.

- Dropped `רדיו`, `לילה` and `אוסף` for popular animals; `לווייתן` now uses the standard full spelling.
- Owl sounds have Hebrew species names (לילית, אוח) but none is called ינשוף.
- Description: the opening question no longer suggests the app recognises sounds heard outside; lanterns and hints are now stated as purchasable.

## Check before submitting

- The copy was not reviewed by a native speaker.
- Animal names (catalog.json on 2026-12-23): 199 of 652 catalog sounds (about 31%) have a Hebrew name; the rest show the English name. The description says so.
  Take the critter card and radio screenshots on an animal that has a local name.
- Recheck name coverage, the free/locked split and the feature list against the build you submit.
- Caption 1 says "over the world" so it fits a flat map or a globe. If the map screen is restyled,
  recheck the description's "world map" wording.
- In-app purchases are entered by hand from `docs/aso/iap/`.
