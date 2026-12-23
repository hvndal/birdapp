# sv listing notes (Sweden)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `se`, software, up to 12 results per query, checked 2026-12-22/23 UTC): 11 queries, 95 distinct apps (about 79 with Swedish descriptions): fågelläten, djurljud, fågelsång, naturljud, fågelquiz, djurläten, sovljud, gissa djuret, djurljud quiz, fåglar ljud, sova naturljud.
The counts say how many distinct apps have the string anywhere in their title. They show how
sellers word listings, not how often people search, and the sample is shaped by the queries.

| String in title | Apps |
|---|---|
| ljud | 37 |
| djur | 22 |
| fågel | 22 |
| läten / läte | 14 |
| gissa | 12 |
| sovljud | 9 |
| sömn | 9 |
| fåglar | 7 |
| quiz | 6 |
| naturljud | 5 |
| världskarta | 0 |

What the result lists showed:

- "fågelläten", "fågelsång": mostly bird identification tools, which WildEar is not. Expect strong competition and some mismatched searchers.
- "djurläten", "djurljud": soundboards and picture games for toddlers, most with few or no ratings.
- "djurljud quiz": small apps with zero or one rating. Likely the easiest phrase to rank for.
- "gissa djuret": general word games, no animal-sound game in the results.
- "sovljud", "naturljud": sleep and white-noise apps.

Swedish is the default localization in Sweden (docs/aso/RULES.md, section 5). English queries are left to en-GB.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (30/30) | WildEar: Djurläten & Fågelsång | Two strongest animal-sound words: djurläten and fågelsång (birds are the largest group in the catalog) |
| Subtitle (30/30) | Gissa djuret: quiz & naturljud | The game angle as people phrase it (gissa djuret) plus naturljud |
| Keywords (97/100 bytes) | `fågelläten,djurljud,djur,ljud,fåglar,fågelquiz,uggla,varg,lejon,grodor,insekter,valar,sovljud` | No word repeated from name or subtitle; djur and ljud are there for two-word searches; owls, wolf and lion are free sounds with Swedish names |

## Target phrases (words combine only within this localization)

djurläten; fågelsång; fågelläten; djurljud; djur ljud; djur quiz; gissa djuret; fågelquiz; naturljud; uggla; varg; lejon; sovljud; grodor; valar; insekter.

## Deliberately left out

Anything about recognising or identifying animals ("känna igen", "fågelbestämning"); "barn" (not in the Kids category); "gratis"; brand names.

One sleep term (sovljud) is included because the mixer and radio have a sleep timer. It is a weak fit:
the sounds are animal voices, not white noise.

## To try later

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Djurljud & Fågelläten` (30/30).
- Name: `WildEar: Djurläten Quiz` (23/30).
- Subtitle: `Fågelläten, quiz och sovljud` (28/30).
- Subtitle: `Samla djurljud från världen` (27/30).
- Keywords: `världskarta`, `dimma`, `sovtimer`, `däggdjur`, `bondgård`, `radio`, `samla` or `sömn` in place of `lejon`, `valar` or `sovljud`.
- Screenshots: lead with guess-who instead of the map.

## Second editorial pass

A second agent pass, not a native speaker.

- Dropped `natur` (already inside naturljud), `samla`, `skog`, `radio` and `sömn` as unlikely or too broad.
- Description: "not every animal has a name" is now "many animals", which matches the coverage below; lanterns and hints are now stated as purchasable.

## Check before submitting

- The copy was not reviewed by a native speaker.
- Animal names (catalog.json on 2026-12-23): 237 of 652 catalog sounds (about 36%) have a Swedish name; the rest show the English name. The description says so.
  Take the critter card and radio screenshots on an animal that has a local name.
- Recheck name coverage, the free/locked split and the feature list against the build you submit.
- Caption 1 says "over the world" so it fits a flat map or a globe. If the map screen is restyled,
  recheck the description's "world map" wording.
- In-app purchases are entered by hand from `docs/aso/iap/`.
