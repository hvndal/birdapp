# da listing notes (Denmark)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `dk`, software, up to 12 results per query, checked 2026-12-22/23 UTC): 9 queries, 76 distinct apps (almost all with English descriptions): fuglestemmer, dyrelyde, fuglesang, naturlyde, fuglelyde, søvnlyde, gæt dyret, dyr lyde quiz, fugle lyd.
The counts say how many distinct apps have the string anywhere in their title. They show how
sellers word listings, not how often people search, and the sample is shaped by the queries.

| String in title | Apps |
|---|---|
| fugl | 5 |
| quiz | 4 |
| natur | 4 |
| sang | 1 |
| dyr | 0 |
| lyd | 0 |
| stemmer | 0 |
| gæt | 0 |

What the result lists showed:

- Danish queries returned mostly English-language apps, so native terms may be easy to rank for. This is an inference from titles, not a measurement.
- "fuglestemmer" is the usual Danish term. It returned identification tools, field guides and one small Danish bird-call quiz.
- "dyrelyde": soundboards for small children.
- "søvnlyde", "naturlyde": sleep and white-noise apps.
- "gæt dyret": charades and picture guessing, no animal-sound game.

Danish is an additional localization in Denmark, where English (U.K.) is the default (docs/aso/RULES.md, section 5). English queries are left to en-GB.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (29/30) | WildEar: Dyrelyde & fuglesang | The two head terms, dyrelyde and fuglesang |
| Subtitle (28/30) | Gæt dyret: quiz og naturlyde | The game angle plus naturlyde |
| Keywords (100/100 bytes) | `fuglestemmer,fuglelyde,fuglequiz,dyrequiz,dyr,lyd,fugl,ugle,ulv,løve,frøer,insekter,hval,søvnlyde` | fuglestemmer first; no word repeated from name or subtitle; the animals are free sounds with Danish names |

## Target phrases (words combine only within this localization)

dyrelyde; fuglesang; fuglestemmer; fuglelyde; gæt dyret; fuglequiz; dyrequiz; naturlyde; dyr lyd; ugle; ulv; løve; søvnlyde; frøer; hval; insekter.

## Deliberately left out

Anything about recognising or identifying animals ("genkendelse"); "børn"; "gratis"; brand names.

One sleep term (søvnlyde) is included because the mixer and radio have a sleep timer. It is a weak fit:
the sounds are animal voices, not white noise.

## To try later

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Fuglestemmer & quiz` (28/30).
- Name: `WildEar: Dyrelyde Quiz` (22/30).
- Subtitle: `Saml fuglestemmer og dyrelyd` (28/30).
- Subtitle: `Gæt dyret på lyden` (18/30).
- Keywords: `verdenskort`, `tåge`, `pattedyr`, `bondegård`, `elefant`, `samle`, `radio` or `søvn` in place of `hval`, `frøer` or `søvnlyde`.
- Screenshots: lead with guess-who instead of the map.

## Second editorial pass

A second agent pass, not a native speaker.

- Dropped `skov`, `samle`, `radio` and `søvn` as unlikely or too broad.
- Description: "klarer et helt land" read as "copes with a whole country" and was rewritten; lanterns and hints are now stated as purchasable.

## Check before submitting

- The copy was not reviewed by a native speaker.
- Animal names (catalog.json on 2026-12-23): 393 of 652 catalog sounds (about 60%) have a Danish name; the rest show the English name. The description says so.
  Take the critter card and radio screenshots on an animal that has a local name.
- Recheck name coverage, the free/locked split and the feature list against the build you submit.
- Caption 1 says "over the world" so it fits a flat map or a globe. If the map screen is restyled,
  recheck the description's "world map" wording.
- In-app purchases are entered by hand from `docs/aso/iap/`.
