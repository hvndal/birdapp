# ko listing notes (Korea; also searched in the US storefront)

## Data basis

**No search-volume data was available.** The vocabulary comes from Apple's public iTunes Search
API (storefront `kr`, software, checked 2026-12-22) and from judgement about Korean usage. That
API's ordering is not App Store search ranking. Some queries returned HTTP 403 (rate limit).

## Fields

| Field | Text |
|---|---|
| Name (23/30) | WildEar 새소리·동물 소리 수집 도감 |
| Subtitle (25/30) | 듣고 모으는 힐링 게임, 퀴즈와 세계지도 탐험 |
| Keywords (99/100 bytes) | 자연,울음소리,수면,개구리,매미,귀뚜라미,고래,곤충,뻐꾸기,생물,늑대,ASMR |

새소리 is kept as one word because that is how it is usually typed. 동물 소리 is spaced so that
소리 can also pair with 개구리, 매미, 고래, 수면 and 자연.

## What the result lists showed

- 새소리: bird identification tools and relaxation soundboards. WildEar identifies nothing, and
  the description says so.
- 동물 소리: many simple soundboards, often for children, mostly with few ratings.
- 동물 도감, 새 도감, 생물 도감: small apps with very few ratings. Likely the easiest opening.
- 자연의 소리, 수면 소리, 백색소음: established sleep apps with thousands of ratings.
- 힐링 게임: large idle and decorating games, so hard to rank for. It is in the subtitle because
  it describes the app and pairs with 퀴즈.

## Target search phrases

새소리, 동물 소리, 동물 울음소리, 새소리 도감, 곤충 도감, 생물 도감, 매미 소리, 개구리 소리,
귀뚜라미 소리, 고래 소리, 뻐꾸기 소리, 늑대 울음소리, 자연 소리, 수면 소리, 힐링 게임, 힐링 퀴즈.

How Apple splits Korean compounds and particles is not documented. Check after release.

## Choices

- No 백색소음 in the main set: the app has no white noise, only looping animal voices.
- No 라디오 in keywords: searchers for it want broadcast radio.
- No 아기, 어린이 or 유아: the app is not in the Kids category.
- No 탐조: people searching it mostly want identification or sighting logs. 늑대 replaced it;
  the grey wolf is a free sound.

## Alternatives to test later

Name, subtitle and keywords change only with a new version, so compare version to version.
Product page optimisation can test screenshots (with captions) and icons.

1. Name: `WildEar 동물 소리 도감: 새·곤충·개구리`
2. Name: `WildEar 새소리 수집·자연 소리 도감`
3. Subtitle: `안개를 걷으며 모으는 힐링 소리 여행` (drop 소리 if it stays in the name)
4. Subtitle: `듣고 맞히는 퀴즈와 나만의 밤 사운드 믹서`
5. Keywords to swap in: 참매미, 방울벌레, 올빼미, 지저귐, 탐조
6. Screenshot order: move the quiz to second place.

## If App Store Connect counts 100 characters instead of 100 bytes

See RULES.md (unofficial). If it accepts the entry, this string can be used; the repository
validator will report it because it counts bytes.

`자연,울음소리,수면,개구리,매미,귀뚜라미,고래,곤충,뻐꾸기,생물,늑대,ASMR,방울벌레,올빼미,지저귐,생태,앰비언스,코끼리,사자,탐조`

## Check before submitting

- **Many animals have no Korean name yet:** on 2026-12-23 only 228 of 652 catalogue entries did,
  so most cards show English names. This may hurt Korean reviews. Adding Korean names (or saying
  so more prominently) is worth doing before release.
- The description names 참매미, 뻐꾸기, 방울벌레, 늑대 and 혹등고래. All were in `catalog.json` as
  free sounds on 2026-12-23. Recheck after any catalogue rebuild.
- The catalogue shows the Korean tree frog as 동일본청개구리, so keywords use plain 개구리.
