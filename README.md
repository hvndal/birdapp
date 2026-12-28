# WildEar

A cozy animal sounds app for iPhone, with a guessing game inside. Listen to a real animal recording to collect it, watch the
fog lift from a storybook globe, tune a continent radio, guess who's calling, and mix your own night.

It does **not** identify sounds with the microphone. No ads, no subscription, no accounts.

![WildEar store artwork: a globe with animals from around the world](docs/aso/creative/en-US/header.png)

- [What's in it](#whats-in-it)
- [Status](#status)
- [Build and run](#build-and-run)
- [TestFlight](#testflight)
- [Test](#test)
- [Before release](#before-release)
- [How it is put together](#how-it-is-put-together)
- [Data](#data)
- [Money](#money)
- [Languages and store listings](#languages-and-store-listings)
- [Privacy](#privacy)
- [Licences and credits](#licences-and-credits)

## What's in it

![The app on the iPhone simulator: a bird card, flashcards, the guessing game, the meadow birds, radio and the globe](docs/screens.jpg)

Simulator screenshots from the iOS build workflow.

| Tab | What you do |
|---|---|
| **Explore** | Spin and zoom a storybook globe. Pink mist covers lands you haven't heard yet, and a Dreamland is hidden on it. Swipe land cards to travel, flick to spin, double-tap to zoom. The lighting follows your clock |
| **Habitats** | Browse critters by kind: birds, mammals, frogs, insects, arachnids, ocean, farm animals and fantasy |
| **Radio** | Shuffled stations by continent, country or habitat, with dawn and night moods and a sleep timer. Keeps playing with the screen off |
| **Play** | A "guess who's calling" quiz, flip cards and a four-voice mixer |
| **Book** | Your Sound Book and a passport of continents and countries |

- **Collecting:** listen to a recording and the critter joins your book.
- **Fog Lanterns** clear the mist over a land you choose. You earn one for every 10 new critters.
- **Hints** help in the quiz. You earn one for every 5 right answers.
- **History** for every country with recordings, and regions within 17 of them. English only.
- **2,122 real recordings** (1,568 free, 554 in the paid tier) with 2,073 photos, plus 10 made-up
  Dreamland creatures synthesised by `tools/make_dreamland.py`.

Needs iOS 17 or later. iPhone only (it still installs on iPad). Portrait only. The recordings and
photos stream, so a network connection is needed to hear and see them; the Dreamland sounds are built in.

## Interactions

Buttons press in with a tap you can feel, the tab pill slides, numbers roll, habitat cards expand and
re-sort, cards flip and can be turned back mid-flight, the big round buttons lean towards your finger,
mixer voices drag into order, and removals can be undone. Reduce Motion calms all of it. Short interface sounds (made by
`tools/make_ui_sounds.py`, not animal voices) mark taps, tabs, flips, answers and wins; they follow the
ringer switch, stay silent while an animal is playing and can be turned off in Settings. On the map,
trees stay small as you zoom, finer detail appears close up, long jumps rise and dive, and a scale bar
shows distances. These have not been tried on a phone.

The store listing audit is in [docs/aso/AUDIT.md](docs/aso/AUDIT.md).

## Status

- The app builds, passes its unit tests and shows its main screens on the iPhone simulator in GitHub
  Actions.
- **Nobody has run it on a phone yet**, so speed, battery use, touch feel and audio with the screen
  off are unknown. The globe is a WebGL page in a web view, which makes this the thing to test first.
- **It is not on TestFlight yet.** The upload step exists but needs Apple keys; see
  [TestFlight](#testflight).

## Build and run

On a Mac with Xcode:

```bash
brew install xcodegen
```

```bash
xcodegen generate
```

```bash
open WildEar.xcodeproj
```

Choose an iPhone simulator and press Run. To run on your own phone, pick your team under
**Signing & Capabilities**.

The Xcode project is generated from `project.yml` and is not committed.

Without a Mac, run the **iOS build** workflow by hand from the repository's Actions tab. It builds,
runs the tests on a simulator and saves screenshots of each tab as the `screens` artifact.

## TestFlight

Full steps: [docs/TESTFLIGHT.md](docs/TESTFLIGHT.md). In short:

1. Join the [Apple Developer Program](https://developer.apple.com/programs/enroll/).
2. Register the bundle ID `com.mander.wildear` and create the app in App Store Connect.
3. Create an App Store Connect API key with the **Admin** role.
4. Save `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` as GitHub repository
   secrets. Never commit them: this repository is public.
5. Run **iOS build** with **testflight** ticked.

The signing and upload step has not run successfully yet, because the keys do not exist.

## Test

The game logic in `App/Core` also builds on Linux (24 tests):

```bash
swift test
```

The data builders and checkers (108 tests):

```bash
python3 -m unittest discover -s tools
```

All 16 translation files have the same keys and placeholders as English:

```bash
python3 tools/check_strings.py
```

Store listings for 21 locales fit Apple's limits and the project's rules:

```bash
python3 tools/validate_listings.py
```

## Before release

- [ ] **Host our own copies of the sounds.** iNaturalist's terms do not ban a paid app, but they do not
      promise streaming either, and access can end without notice. See
      [docs/DATA_SOURCES.md](docs/DATA_SOURCES.md).
- [ ] Ask iNaturalist in writing about the app's use of their service, and read their API Recommended
      Practices page. It could not be read from the build environment.
- [ ] Do not list the app in the Kids category while it loads files from iNaturalist, whose service is
      for ages 13 and up unless a parent allows it.
- [ ] Run every screen on a phone, including Hebrew (right to left) and long German and Finnish text.
- [ ] Have native speakers read the translations, listings and artwork headlines. None has.
- [ ] Have someone check the country and region history. It was checked by AI only.
- [ ] Test the keywords. They were chosen without search-volume data.
- [ ] Create the products and prices in App Store Connect ([docs/MONETIZATION.md](docs/MONETIZATION.md)).
- [ ] Upload the screenshots in `fastlane/screenshots/`, taken on a simulator.
- [ ] Fill the gaps in bird names: of 1,673 birds, 1,254 have no Korean name, 1,114 no Hebrew, 1,002 no
      Swedish and 781 no Traditional Chinese, so they show in English.
- [ ] Upload the store artwork from [docs/aso/creative](docs/aso/creative/README.md).
- [ ] Publish a privacy policy page and give its address in App Store Connect.
- [ ] If selling in mainland China, check whether the app needs an ICP filing number.
- [ ] Check how disputed borders are drawn against the law of each country you sell in.

## How it is put together

SwiftUI, Swift 5 language mode, no third-party Swift packages.

| Path | What |
|---|---|
| `App/Core` | Game rules with no UI: collecting, fog, unlocks, wallet, radio, flip cards, mixes, map |
| `App/Views`, `App/Design` | SwiftUI screens, Pip the mascot, habitat art, theme and fonts |
| `App/Services`, `App/Store` | Radio and mixer playback, saved game, StoreKit purchases |
| `App/Resources` | Sound catalog, world map, regions, Dreamland sounds, translations, fonts, globe page |
| `Tests` | Swift tests for the game rules and the licence policy |
| `tools` | Builders and checkers for the data above, and the app icon |
| `fastlane/metadata` | Store listing text for 21 locales |
| `docs/aso` | Listing rules, purchase names, screenshot captions, keyword notes, store artwork |
| `docs/brand` | Brand board, concept mockups and the source of the globe |
| `.claude/skills/alive-ui` | A reusable skill: micro and macro interactions, skeletons, purchase moments, vector art |
| `.github/workflows` | `ios.yml` (build, test, TestFlight) and `catalog.yml` (rebuild the sound catalog) |

The globe: `docs/brand/world/tpl.html` is the source, and `docs/brand/world/build.py` writes the app's
copy to `App/Resources/world.html`. Swift sends it the player's progress and receives taps.

The look: Sniglet for headlines, Quicksand for text, and cream, sunrise orange, moss, sky and plum.
The globe can be drawn with a CRT filter.

## Data

Sounds and photos come from [iNaturalist](https://www.inaturalist.org): one recording per species,
checked for licence, length, size and silence. Rules, limits and counts:
[docs/DATA_SOURCES.md](docs/DATA_SOURCES.md).

Rebuild the sound catalog (needs `ffmpeg`; takes a long time and respects iNaturalist's request limits):

```bash
python3 tools/build_inat_catalog.py
```

Or run the **Build sound catalog** workflow, review its `catalog` artifact and commit it yourself.
Photos picked by hand are kept in `tools/photo_overrides.json`.

| Script | Builds |
|---|---|
| `tools/build_map.py` | The world map, from Natural Earth |
| `tools/build_regions.py` | Regions and their history (`tools/region_history.json`) |
| `tools/make_terrain.py` | The globe's ground and trees, drawn by code |
| `tools/make_dreamland.py` | The fantasy creatures' sounds |
| `tools/make_icon.py` | The app icon and Pip |
| `tools/make_ui_sounds.py` | Interface sounds |

After changing the terrain or the globe source:

```bash
python3 tools/make_terrain.py
```

```bash
python3 docs/brand/world/build.py
```

## Money

One-time purchases only. About 70% of each continent is free.

- **World Pass:** every critter.
- **Continent packs:** six of them.
- **Fog Lanterns** and **quiz hints:** consumables, also earned by playing. Bought ones never expire.

Only CC0 or public-domain recordings are ever paid. Product IDs, suggested prices for three market
tiers and costs: [docs/MONETIZATION.md](docs/MONETIZATION.md).

## Languages and store listings

**In the app (16):** English, Danish, Dutch, Finnish, French, German, Hebrew, Italian, Japanese,
Korean, Norwegian, Portuguese (Brazil), Simplified Chinese, Spanish, Swedish, Traditional Chinese.
Animal names fall back to English where no local name exists.

**On the store (21 locales):** the above, with separate English (US, UK, Australia, Canada), Spanish
(Spain, Mexico) and French (France, Canada) listings. Each has its own name, subtitle and keywords.
Rules: [docs/aso/RULES.md](docs/aso/RULES.md).

**Artwork:** search-result image, product page header and universal image for all 21 locales, in
[docs/aso/creative](docs/aso/creative/README.md). It adds about 134 MB to the repository.

## Privacy

The app has no analytics, no tracking, no accounts and no microphone use. Progress is stored on the
device. Photos and sounds are requested from iNaturalist's servers, which therefore see the device's
IP address. Purchases go through Apple. The privacy manifest is
`App/Resources/PrivacyInfo.xcprivacy`.

## Licences and credits

- Recordings and photos: **CC0, CC BY or public domain only**, from iNaturalist. Each one is credited in
  the app's Credits screen. The builder and the app both reject every other licence.
- CC BY recordings are always free.
- Map: [Natural Earth](https://www.naturalearthdata.com), public domain.
- Fonts: Sniglet and Quicksand, SIL Open Font License.
- There is no licence file for the code, so all rights are reserved by its owner.
