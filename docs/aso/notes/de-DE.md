# de-DE listing notes (Germany, Austria, Switzerland, Luxembourg)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `de`, software, 15 queries, 249 distinct apps, checked 2026-12-22). The counts below
say how many of those apps use a word in their title. That shows how sellers word their listings,
not how often people search, and the sample is shaped by the queries themselves.

| Word | Titles | Word | Titles |
|---|---|---|---|
| Geräusche (also inside compounds) | 51 | Einschlafen | 8 |
| Tierstimmen | 23 | Naturgeräusche | 7 |
| Tiergeräusche | 21 | Vogelgesang | 7 |
| Vogelstimmen | 19 | Tierlaute | 3 |
| Quiz | 11 | Weltkarte | 0 |

What the result lists showed:

- "Tierstimmen", "Tiergeräusche", "Tierlaute": mostly simple soundboards, many for toddlers.
- "Vogelstimmen": mostly bird identification tools, which WildEar is not.
- "Naturgeräusche", "Einschlafgeräusche": large sleep and meditation apps with many ratings.
- "Tierstimmen Quiz", "Tiere sammeln": mostly small or off-topic apps. Likely the easiest to rank for.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (28/30) | WildEar: Tierstimmen sammeln | The most common term plus what you do in the app |
| Subtitle (30/30) | Tiergeräusche, Quiz, Weltkarte | Second common term, the quiz, the map (sets it apart from soundboards) |
| Keywords (98/100 bytes) | Vogelstimmen,Naturgeräusche,Geräusche,Tiere,Tierlaute,Einschlafen,Entspannen,raten,Frösche,Wale | No word repeated from name or subtitle |

## Target phrases (words combine within this localization)

tierstimmen; tierstimmen quiz; tiergeräusche; tiergeräusche quiz; tiere sammeln; vogelstimmen;
vogelstimmen quiz; vogelstimmen sammeln; geräusche raten; geräusche quiz; tierlaute;
naturgeräusche; naturgeräusche zum einschlafen; geräusche zum entspannen; frösche; wale.

## Deliberately left out

- Any wording about identifying or recognising animals, and any microphone wording.
- "Kinder": not in the Kids category (Guideline 2.3.8), although many comparable apps target them.
- Competitor and brand names.
- "Spiel", "Lernen": category-like and broad.

The description says plainly that the app uses no microphone, because people searching for
"Vogelstimmen" may expect an identification tool.

## To try later

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Tierstimmen Quiz` (then move "sammeln" into the keywords).
- Subtitle: `Vogelstimmen, Quiz, Weltkarte`; `Tiergeräusche raten & Quiz`.
- Keywords: `Vogelgesang`, `Einschlafgeräusche`, `Waldgeräusche`, `Tierwelt`, `Ratespiel`,
  `Radio`, `Reisepass` in place of the weakest terms.
- Screenshots: lead with a critter card instead of the map; a quiz-first order.

## Check before submitting

- "Frösche" and "Wale": the catalog read on 2026-12-23 has frog and whale recordings. Recheck if
  it is rebuilt.
- If a screenshot shows a locked voice or the paywall, its caption must say a purchase is needed.
  Captions 4 and 6 carry the purchase wording.
- Radio and mixer are set to keep playing with the screen off (`project.yml`). The listing does
  not claim it. Add it after testing on a device.
- The description makes no claim that every animal name is in German.
- A native German speaker should read the listing before release.
