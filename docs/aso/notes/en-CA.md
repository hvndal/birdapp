# en-CA listing notes (Canada, English)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `ca`, software, 12 queries, 140 distinct apps, checked 2026-12-22 and 23). The counts
show how many of those apps use a word in their title. That reflects how sellers word listings,
not how often people search, and the sample is shaped by the queries themselves.

| Word | Titles |
|---|---|
| sounds | 31 |
| animal | 23 |
| bird | 21 |
| calls | 14 |
| wolf | 13 |
| hunt | 12 |
| moose | 10 |
| canada or canadian | 9 |
| wildlife | 5 |
| nature | 5 |
| quiz | 2 |
| loon | 1 |

## Where this localization counts

Canada searches en-CA and fr-CA only. en-GB does not reach it, so en-CA stands alone for English.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (27/30) | WildEar: Wildlife Call Quiz | "wildlife call", "quiz"; no claim that the app is only about Canada |
| Subtitle (30/30) | Loons, Wolves & Canadian Birds | The two iconic voices and "Canadian" |
| Keywords (98/100) | see keywords.txt | Moose, coyote, raccoon, chickadee, peeper and sparrow, plus habitat and listening words |

## Target phrases (words combine within this localization only)

loon call; loon sounds; wolf calls; canadian birds; canadian wildlife; wildlife quiz; moose sounds;
coyote calls; raccoon sounds; chickadee call; sparrow sounds; spring peeper; frog calls; owl calls; forest sounds;
lake sounds; nature radio; animal sounds; relax.

## Deliberately left out

- "goose": "Canada goose" is mostly a search for a clothing brand.
- "camping", "cabin": the app streams, so it should not suggest use without a connection.
- "call" is in the name, but hunting-call intent ("moose call", "duck call") is not the audience:
  those searches return hunting tools.

## To try later (A/B, one change per release)

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Canadian Wildlife`; `WildEar: Loon & Wolf Calls`.
- Subtitle: `Moose, Loons & Birds of Canada`; `Nature Sounds from the North`.
- Keywords: `howl`, `cardinal`, `bullfrog`, `trivia`, `outdoors`; drop `moose` if it brings hunters.
- Screenshots: loon or chickadee on the card shot.

## Check before submitting

- Loon, chickadee, white-throated sparrow, song sparrow, wolf, coyote, moose, raccoon and spring
  peeper are free entries in the catalog. Several were recorded outside Canada (the moose in Finland), so the text
  does not say they were recorded in Canada.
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
