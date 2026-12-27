# Store artwork

One folder per App Store locale (21), three images each.

| File | App Store Connect placement | Size | Art safe area |
|---|---|---|---|
| `search.jpg` | Search results | 3840 x 2560 (3:2) | 2168 x 1030 at 836, 765 |
| `header.png` | Product page header | 3840 x 1646 (21:9) | 1646 x 661 at 1097, 493 |
| `universal.png` | Universal asset (header and search; also the featuring size) | 5244 x 2950 (16:9) | 1402 x 962 at 1921, 660 |

Sizes are from Apple's
[Creative assets specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications/),
read on 2026-12-26. These placements exist on iOS 27 and iPadOS 27 or later. They are optional and do
not replace screenshots.

Upload either `search.jpg` with `header.png`, or `universal.png` alone for both.

## Before uploading

- Have a native speaker read `copy.json`. None has.
- Check each image with the preview tool in App Store Connect.
- The art is a row of bird sound cards, not a screenshot of the screen. It is meant to read as a
  bird sounds app at a glance, not as a game. "1,600+" is the number of bird species in the catalogue
  (1,673 when this was made; some are paid, which the art says).

## Rebuild

```bash
node docs/aso/creative/compose.js
```

## Screenshots

`shots.js` frames real simulator screens with the captions in `docs/aso/screenshots/`, into
`fastlane/screenshots/<locale>/` at 1206 x 2622. Run the iOS build workflow with **shots** ticked,
download its `screens-1` to `screens-4` artifacts into one folder, then:

```bash
node docs/aso/creative/shots.js path/to/screens
```

Both scripts need Playwright with Chromium and the Noto CJK and Noto Hebrew fonts (`compose.js` also
`pngquant`). They fail if text does not fit. Headlines are in `copy.json`; photo credits are in
`art/CREDITS.md`.
