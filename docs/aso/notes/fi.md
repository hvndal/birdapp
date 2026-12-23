# fi listing notes (Finland)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `fi`, software, up to 12 results per query, checked 2026-12-22/23 UTC): 9 queries, 79 distinct apps (almost all with English descriptions): linnunlaulu, eläinten äänet, lintujen äänet, luontoäänet, lintuvisa, uniäänet, eläinäänet, arvaa eläin, lintujen laulu.
The counts say how many distinct apps have the string anywhere in their title. They show how
sellers word listings, not how often people search, and the sample is shaped by the queries.

| String in title | Apps |
|---|---|
| lintu | 2 |
| linnu | 1 |
| eläin | 0 |
| ään | 0 |
| laulu | 0 |
| visa | 0 |
| arvaa | 0 |
| luonto | 0 |
| uni | 0 |
| kartta | 0 |

What the result lists showed:

- Finnish queries returned mostly English-language apps, so native terms may be easy to rank for. This is an inference from titles, not a measurement.
- "linnunlaulu", "lintujen äänet": a few established Finnish bird apps (identification and field guides) plus English ones.
- "eläinten äänet", "eläinäänet": small soundboards and toddler games.
- "uniäänet", "luontoäänet": sleep and relaxation apps.
- "lintuvisa": only three results, all English.

Finnish is an additional localization in Finland, where English (U.K.) is the default (docs/aso/RULES.md, section 5). English queries are left to en-GB.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (30/30) | WildEar: Eläinten äänet & visa | Eläinten äänet is the plain phrase; visa adds the game |
| Subtitle (26/30) | Linnunlaulu ja luontoäänet | The two strongest nature phrases, linnunlaulu and luontoäänet |
| Keywords (99/100 bytes) | `eläinäänet,lintujen,lintuvisa,linnut,arvaa,eläin,pöllö,susi,leijona,sammakko,valas,uniäänet` | Adds other word forms, because Finnish inflects heavily and Apple may not match them; owls, wolf and lion are free sounds with Finnish names |

## Target phrases (words combine only within this localization)

eläinten äänet; eläinäänet; linnunlaulu; lintujen äänet; linnut; luontoäänet; lintuvisa; arvaa eläin; pöllö; susi; leijona; uniäänet; sammakko; valas.

## Deliberately left out

Anything about recognising or identifying animals ("tunnistus"); "lapsille"; "ilmainen"; brand names.

Sleep terms are included because the mixer and radio have a sleep timer. They are a weak fit:
the sounds are animal voices, not white noise.

## To try later

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Linnunlaulu & visa` (27/30).
- Name: `WildEar: Eläinten äänet` (23/30).
- Subtitle: `Kerää linnunlaulut ja arvaa` (27/30).
- Subtitle: `Arvaa eläin, kuuntele luontoa` (29/30).
- Keywords: `hyönteiset`, `norsu`, `metsä`, `kartta`, `maatila`, `nisäkkäät`, `radio` or `kerää` in place of `linnut`, `leijona` or `valas`.
- Screenshots: lead with guess-who instead of the map.

## Second editorial pass

A second agent pass, not a native speaker.

- Dropped `kerää`, `radio` and `hyönteiset` (few insects have a Finnish name) for popular animals.
- Description: "voi palauttaa" read as "can be refunded"; it now names the Restore purchases button. Lanterns and hints are now stated as purchasable.

## Check before submitting

- The copy was not reviewed by a native speaker.
- Animal names (catalog.json on 2026-12-23): 442 of 652 catalog sounds (about 68%) have a Finnish name; the rest show the English name. The description says so.
  Take the critter card and radio screenshots on an animal that has a local name.
- Recheck name coverage, the free/locked split and the feature list against the build you submit.
- Caption 1 says "over the world" so it fits a flat map or a globe. If the map screen is restyled,
  recheck the description's "world map" wording.
- In-app purchases are entered by hand from `docs/aso/iap/`.
