# en-US listing notes (United States; also shown to searches in Japan)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `us`, software, 26 queries, 269 distinct apps, checked 2026-12-22 and 23). The counts
show how many of those apps use a word in their title. That reflects how sellers word listings,
not how often people search, and the sample is shaped by the queries themselves.

| Word | Titles |
|---|---|
| sounds | 62 |
| bird | 51 |
| animal | 38 |
| wolf | 13 |
| quiz | 12 |
| nature | 11 |
| whale | 11 |
| cozy | 9 |
| calls | 8 |
| frog | 7 |
| backyard | 4 |
| collect | 4 |
| owl | 3 |
| wildlife | 1 |
| songbird | 0 |

## Where this localization counts

The US storefront also searches es-MX, pt-BR, fr-FR, ko, zh-Hans and zh-Hant (RULES.md, sections
5 and 6, the second unofficial). Those sets use other languages, so no English keyword is wasted;
"quiz", "radio" and "trivia" appear in some of them but cannot combine with words here.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (27/30) | WildEar: Animal Sounds Quiz | "animal sounds" is the plainest term; "quiz" separates it from soundboards |
| Subtitle (27/30) | Collect Backyard Bird Calls | US wording ("backyard"), the collecting mechanic, "bird calls" |
| Keywords (99/100) | see keywords.txt | Frogs, owls, wolves, whales and US garden birds the catalog really has, plus "cozy", "map", "guess" |

## Target phrases (words combine within this localization only)

animal sounds; animal sounds quiz; guess animal sounds; bird calls; backyard bird calls; collect bird
calls; owl sounds; frog sounds; frog calls; wolf howl; whale sounds; cardinal calls; woodpecker
sounds; cicada sounds; nature sounds quiz; wildlife sounds; cozy animal collect; songbird calls.

## Deliberately left out

- "sleep" and "relax": dominated by very large sleep apps.
- "kids": not in the Kids category (Guideline 2.3.8), although many animal-sound apps target them.
- Competitor names and "bird song" style wording tied to naming tools.

## To try later (A/B, one change per release)

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Bird Calls & Sounds`; `WildEar: Animal Sounds & Map`.
- Subtitle: `Backyard Bird Calls & Critters`; `Guess Who Sang: Birds & Frogs` (mind the trademark note).
- Keywords: `bullfrog`, `chickadee`, `peeper`, `coyote`, `sleep`, `critter` in place of the weakest.
- Screenshots: critter card first instead of the map; quiz second.

## Check before submitting

- "wolf", "whale", "woodpecker", "cardinal" and "cicada" were checked against the 652-entry catalog
  (free tier for cardinal, gray wolf and the woodpeckers). Re-check if the catalog is rebuilt.
- No wording about naming or recognising sounds. The description says the app never uses the
  microphone, because searches around animal and bird calls often expect a tool that does.
- "Guess who" is the quiz's title inside the app, and Guess Who? is also a Hasbro board game.
  The listing calls it "sound quiz", captions do not use the phrase, and descriptions use it only
  as ordinary words. Consider renaming the in-app title.
- The listing does not claim offline use or playback with the screen off.
- The in-app paywall calls the hints "Pip's Hints"; the store products say "Quiz Hints".
- Captions assume these screens: map, critter card, radio, quiz, mixer, passport. Re-read
  captions 1 to 6 against the final screenshots, especially if the map's look changes.

## Name check

Apple's iTunes Search API (software), checked 2026-12-22 and 23, found **no app named WildEar**
in US, GB, AU, CA, NZ, IE, JP, DE, FR, ES, MX, IT, NL, SE, NO, DK, FI, IL, CN, TW, HK, KR, BR or IN.
"wild ear" in US, GB, AU and CA returns hearing-aid, ear-training and unrelated apps, so someone
who types the name as two words will meet those first. The API only shows live apps. It cannot
show names reserved in App Store Connect, trademarks or businesses; check those before launch.
