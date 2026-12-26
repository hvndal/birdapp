# WildEar

A cozy sound-collecting game for iPhone. Listen to a real animal recording to collect it, watch the
fog lift from a world map, tune a continent radio, guess who's calling, and mix your own night.

It does **not** identify sounds with the microphone. No ads, no subscription.

## What's in it

- **Storybook globe** you can spin and zoom into, with pink mist over lands you haven't heard yet,
  and a hidden Dreamland
- Swipe through land cards to travel, flick to spin, double-tap to zoom. The lighting follows your clock
- **Habitats**, **Sound Book** and a **passport** of continents and countries
- **Radio** by continent, country or habitat, with dawn and night moods and a sleep timer
- **Guess who** quiz, **flip cards** and a four-voice **mixer**
- One-time purchases: World Pass, six continent packs, Fog Lanterns and quiz hints
- History for every country with recordings, and regions within 17 of them (English only)
- 16 app languages and listing text for 21 App Store locales

2,122 real recordings (1,568 free, 554 in the paid tier) with 2,073 photos, plus 10 made-up Dreamland
creatures synthesised by `tools/make_dreamland.py`.

## Status

- The app builds, passes its unit tests and shows its main screens on the iPhone simulator in GitHub
  Actions. **Nobody has run it on a phone yet.**
- The globe is a WebGL page (`App/Resources/world.html`) in a web view. It has been tested in a desktop
  browser and on the simulator, not on an iPhone, so its speed and battery use are unknown.

## Before release

- [ ] **Host our own copies of the sounds.** iNaturalist's terms do not ban a paid app, but they do not
      promise streaming either, and access can end without notice. See
      [docs/DATA_SOURCES.md](docs/DATA_SOURCES.md).
- [ ] Run every screen on a phone, including Hebrew (right to left) and long German and Finnish text.
- [ ] Have native speakers read the translations and listings. None has.
- [ ] Test the keywords. They were chosen without search-volume data.
- [ ] Create the products and prices in App Store Connect ([docs/MONETIZATION.md](docs/MONETIZATION.md)).
- [ ] Take real screenshots to go with `docs/aso/screenshots/`.
- [ ] Upload the store artwork (search results and product page header, 21 locales) from
      [docs/aso/creative](docs/aso/creative/README.md).
- [ ] If selling in mainland China, check whether the app needs an ICP filing number.
- [ ] Check how disputed borders are drawn against the law of each country you sell in.

## Build

```bash
brew install xcodegen
```

```bash
xcodegen generate
```

```bash
open WildEar.xcodeproj
```

The **iOS build** workflow (`.github/workflows/ios.yml`) is run by hand.

## Test

The game logic in `App/Core` also builds on Linux:

```bash
swift test
```

```bash
python3 -m unittest discover -s tools
```

```bash
python3 tools/check_strings.py
```

```bash
python3 tools/validate_listings.py
```

## Layout

| Path | What |
|---|---|
| `App/Core` | Game rules with no UI: collecting, fog, unlocks, wallet, radio, flip cards, mixes |
| `App/Views`, `App/Design` | SwiftUI screens, Pip the mascot, habitat art |
| `App/Services`, `App/Store` | Audio, radio, mixer, saved game, StoreKit |
| `App/Resources` | Sound catalog, world map, Dreamland sounds, translations, fonts |
| `fastlane/metadata`, `docs/aso` | Store listings, purchase names, screenshot captions, keyword notes |
| `tools` | Builders and checkers for the data above |

## Rebuilding the data

```bash
python3 tools/build_inat_catalog.py
```

Needs `ffmpeg`. It takes a long time and respects iNaturalist's request limits; see
[docs/DATA_SOURCES.md](docs/DATA_SOURCES.md). Photos picked by hand are kept in
`tools/photo_overrides.json`. The world map comes from `tools/build_map.py`.

The globe's terrain and trees are drawn by code. After changing them or `docs/brand/world/tpl.html`:

```bash
python3 tools/make_terrain.py
```

```bash
python3 docs/brand/world/build.py
```

## Licences and credits

- Recordings and photos: **CC0, CC BY or public domain only**, from iNaturalist. Each one is credited in
  the app's Credits screen. The builder and the app both reject every other licence.
- Only CC0 or public-domain recordings are ever paid; CC BY recordings are always free.
- Map: [Natural Earth](https://www.naturalearthdata.com), public domain.
- Fonts: Sniglet and Quicksand, SIL Open Font License.
