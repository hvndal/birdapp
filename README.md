# WildEar

A playful sound-learning app: tap a world (Birds, Mammals, Animals, Insects, Arachnids, Frogs, Ocean, Fantasy), hear real recordings, then play a guessing game.

Only **CC0, public domain and CC BY** recordings are allowed. NC, ND, SA and unknown licences are rejected both in `tools/build_catalog.py` and at app load (`LicensePolicy`). CC BY attribution is shown in the in-app Credits screen.

## Status
- Swift/SwiftUI source written but **not yet compiled** (no Swift toolchain where it was written). First compile happens in CI (`.github/workflows/ios.yml`, macOS runner via XcodeGen).
- `App/Resources/catalog.json` is built by GitHub Actions (`.github/workflows/catalog.yml`). It runs on pushes to `claude/vigilant-goldberg-ehnyz7` that change `tools/**` or the workflow (or manually), tests the builder, and commits the catalog back if it changed. To run it yourself:

```bash
CONTACT="you@example.com" python3 tools/build_catalog.py
python3 -m unittest discover -s tools   # offline tests
```

- Sources are listed in `tools/sources.json`. Wikimedia Commons has no arachnid or fantasy audio categories, so those two worlds rely on Openverse searches (mostly Freesound). Such results are keyword matches: "fantasy" sounds are designed effects, and any entry may not be exactly what its title says, so listen before shipping. A category can be small or empty.

## Build
```bash
brew install xcodegen
xcodegen generate
open WildEar.xcodeproj
```

## Notes
- Audio streams from the original hosts (Wikimedia / Openverse results). iOS cannot play Ogg, so Commons entries use the MP3 transcode listed by the Commons API, and the builder checks that it responds.
- Swift language mode is 5 until CI is green; then set `SWIFT_VERSION: "6.0"` in `project.yml`.
