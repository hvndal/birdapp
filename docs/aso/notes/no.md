# no listing notes (Norway, Bokmål)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `no`, software, up to 12 results per query, checked 2026-12-22/23 UTC): 9 queries, 65 distinct apps (almost all with English descriptions): fuglelyder, dyrelyder, fuglesang, naturlyder, søvnlyder, fuglequiz, gjett dyret, dyrelyd quiz, fugler lyd.
The counts say how many distinct apps have the string anywhere in their title. They show how
sellers word listings, not how often people search, and the sample is shaped by the queries.

| String in title | Apps |
|---|---|
| quiz | 4 |
| natur | 4 |
| fugl | 3 |
| sang | 2 |
| kart | 1 |
| dyr | 0 |
| lyd | 0 |

What the result lists showed:

- Norwegian queries returned mostly English-language apps. Few sellers word their titles in Norwegian, so native terms may be easy to rank for. This is an inference from titles, not a measurement.
- "fuglelyder", "fuglesang": bird identification tools lead.
- "dyrelyder": soundboards for small children.
- "søvnlyder", "naturlyder": sleep and white-noise apps.
- "gjett dyret", "fuglequiz": very few results, none an animal-sound game in Norwegian.

Norwegian is an additional localization in Norway, where English (U.K.) is the default (docs/aso/RULES.md, section 5). English queries are left to en-GB.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (30/30) | WildEar: Dyrelyder & fuglesang | The two head terms, dyrelyder and fuglesang |
| Subtitle (30/30) | Gjett dyret: quiz & naturlyder | The game angle as people phrase it plus naturlyder |
| Keywords (98/100 bytes) | `fuglelyder,fuglequiz,dyrequiz,dyr,lyd,fugler,ugle,ulv,løve,elefant,frosk,insekter,hval,søvnlyder` | No word repeated from name or subtitle; the animals are free sounds with Norwegian names |

## Target phrases (words combine only within this localization)

dyrelyder; fuglesang; fuglelyder; gjett dyret; dyrequiz; fuglequiz; naturlyder; dyr lyd; ugle; ulv; løve; elefant; søvnlyder; frosk; hval; insekter.

## Deliberately left out

Anything about recognising or identifying animals ("gjenkjenning"); "barn"; "gratis"; brand names.

One sleep term (søvnlyder) is included because the mixer and radio have a sleep timer. It is a weak fit:
the sounds are animal voices, not white noise.

## To try later

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Fuglelyder & dyrelyd` (29/30).
- Name: `WildEar: Dyrelyder Quiz` (23/30).
- Subtitle: `Gjett dyret på lyden` (20/30).
- Subtitle: `Samle fuglesang og naturlyd` (27/30).
- Keywords: `verdenskart`, `tåke`, `sovetimer`, `pattedyr`, `bondegård`, `samle`, `radio` or `søvn` in place of `elefant`, `hval` or `søvnlyder`.
- Screenshots: lead with guess-who instead of the map.

## Second editorial pass

A second agent pass, not a native speaker.

- Dropped `kart`, `skog`, `samle`, `radio` and `søvn` as unlikely or too broad.
- Description: the missing-name sentence now says a number of animals lack a Norwegian name; lanterns and hints are now stated as purchasable.

## Check before submitting

- The copy was not reviewed by a native speaker.
- Animal names (catalog.json on 2026-12-23): 430 of 652 catalog sounds (about 66%) have a Norwegian name; the rest show the English name. The description says so.
  Take the critter card and radio screenshots on an animal that has a local name.
- Recheck name coverage, the free/locked split and the feature list against the build you submit.
- Caption 1 says "over the world" so it fits a flat map or a globe. If the map screen is restyled,
  recheck the description's "world map" wording.
- In-app purchases are entered by hand from `docs/aso/iap/`.
