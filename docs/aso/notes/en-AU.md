# en-AU listing notes (Australia and New Zealand)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefronts `au` and `nz`, software, 13 AU and 3 NZ queries, 138 AU and 25 NZ distinct apps, checked 2026-12-22 and 23). The counts
show how many of those apps use a word in their title. That reflects how sellers word listings,
not how often people search, and the sample is shaped by the queries themselves.

| Word | Titles |
|---|---|
| sounds (AU) | 35 |
| bird (AU) | 19 |
| australia (AU) | 15 |
| animal (AU) | 15 |
| frog (AU) | 13 |
| magpie (AU, mostly unrelated apps) | 11 |
| wildlife (AU) | 8 |
| calls (AU) | 5 |
| aussie (AU) | 2 |
| kookaburra (AU) | 2 |
| quiz (AU) | 0 |
| bird (NZ) | 20 |
| nz (NZ) | 4 |
| tui (NZ) | 0 |

## Where this localization counts

Australia and New Zealand search en-AU and en-GB. en-AU carries the local species, and shares no
keyword with en-GB, so the two add up.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (26/30) | WildEar: Bird & Frog Calls | Birds and frogs are the two biggest parts of the catalog |
| Subtitle (30/30) | Australian Wildlife Sound Quiz | Full "australian" for search; "aussie" sits in keywords |
| Keywords (100/100) | see keywords.txt | Australian and New Zealand species that are in the catalog |

## Target phrases (words combine within this localization only)

australian bird calls; australian frog calls; australian wildlife sounds; aussie bird calls;
kookaburra calls; magpie calls; lorikeet; cockatoo; lyrebird; koala sounds; possum; cicada; bush
sounds (bush + sound); native birds; tui; morepork; kea; wildlife quiz.

## Deliberately left out

- "kangaroo", "dingo", "platypus", "kiwi", "wallaby": not in the catalog, however tempting.
- "New Zealand": no room; the description names the New Zealand birds.

## To try later (A/B, one change per release)

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Aussie Bird Calls`; `WildEar: Bush Sounds Quiz`.
- Subtitle: `Australian Birds & Frog Sounds`; `NZ & Aussie Wildlife Sounds`.
- Keywords: `whipbird`, `currawong`, `bellbird`, `frogs` (only if "Frog" leaves the name).
- Screenshots: use an Australian critter for the card shot.

## Check before submitting

- Kookaburra, magpie, lorikeet, cockatoo, lyrebird, koala, possum, tui, morepork and kea are free
  entries in the 652-entry catalog. Re-check if the catalog is rebuilt.
- The subtitle says "Australian Wildlife" while the app covers the whole world. The catalog has 87
  Australian recordings (63 free). If App Review reads it as overstated, use
  `Aussie & World Wildlife Quiz` and drop "aussie" from the keywords.
- Te reo names (tui, kea) are used as ordinary New Zealand English names.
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
