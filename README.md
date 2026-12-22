# WildEar

A playful sound-learning app: tap a world (Birds, Mammals, Animals, Insects, Arachnids, Frogs, Ocean, Fantasy), hear real recordings, then play a guessing game.

Only **CC0, public domain and CC BY** recordings are allowed. NC, ND, SA and unknown licences are rejected both in `tools/build_catalog.py` and at app load (`LicensePolicy`). CC BY attribution is shown in the in-app Credits screen.

## Status
- Swift/SwiftUI source written but **not yet compiled** (no Swift toolchain where it was written). First compile happens in CI (`.github/workflows/ios.yml`, macOS runner via XcodeGen).
- `App/Resources/catalog.json` is empty. Fill it by running the catalog builder from a normal network (the authoring sandbox was rate-limited by Wikimedia and Openverse):

```bash
CONTACT="you@example.com" python3 tools/build_catalog.py
```

  Category names in `tools/sources.json` are unverified guesses; the script prints any it can't find.

## Build
```bash
brew install xcodegen
xcodegen generate
open WildEar.xcodeproj
```

## Notes
- Audio streams from the original hosts (Wikimedia / Openverse results). iOS cannot play Ogg, so Ogg entries use Wikimedia's MP3 transcode when the builder confirms it exists.
- Swift language mode is 5 until CI is green; then set `SWIFT_VERSION: "6.0"` in `project.yml`.
