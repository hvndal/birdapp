# ja listing notes (Japan)

## Data basis

**No search-volume data was available.** The vocabulary comes from Apple's public iTunes Search
API (storefront `jp`, software, checked 2026-12-22) and from judgement about Japanese usage.
That API's ordering is not App Store search ranking. Some queries returned HTTP 403 (rate limit)
and were retried later.

## Fields

| Field | Text |
|---|---|
| Name (24/30) | WildEar 鳴き声図鑑：動物・鳥・虫・カエル |
| Subtitle (22/30) | 聴いて集める癒しゲーム、クイズと霧の世界地図 |
| Keywords (98/100 bytes) | 野鳥,さえずり,ウグイス,セミ,鈴虫,クジラ,生き物,自然音,環境音,睡眠,ASMR |

## What the result lists showed

- 鳴き声: baby-cry and pet "translator" apps plus simple soundboards. Intent is mixed, so the
  name pairs it with 図鑑 and animal groups.
- 鳥の声, 野鳥, さえずり: mostly bird identification tools and field guides. WildEar is not one,
  and the description says so.
- 虫の声: only small apps with few ratings. Probably the easiest opening, and the catalogue has
  many Japanese cicadas and crickets.
- 自然音, 環境音, 癒し: established sleep apps with thousands of ratings. Treated as supporting
  words for long phrases, not as head terms.
- 癒しゲーム: judged a common phrase (not measured); it is in the subtitle.
- どうぶつ図鑑: many apps for small children. The listing avoids child-directed wording.

## Target search phrases

鳴き声図鑑、動物 鳴き声、鳥 鳴き声、野鳥 さえずり、虫 鳴き声、セミ 鳴き声、鈴虫 鳴き声、
カエル 鳴き声、ウグイス 鳴き声、クジラ 鳴き声、生き物図鑑、鳴き声 クイズ、癒し クイズ、
癒し ゲーム、自然音 睡眠。

How Apple splits Japanese into words is not documented. Check each phrase after release.

## Choices

- 図鑑 describes the collectible card book (こえ帳). It is not a claim of a full reference work.
- ゲーム is in the subtitle only (with 癒し), not in keywords.
- No 放置, ホワイトノイズ or 翻訳: the app does none of these.
- No 子供 or 知育: the app is not in the Kids category.
- Japan also searches the en-US localization, so English words are left to en-US.

## Alternatives to test later

Name, subtitle and keywords change only with a new version, so compare version to version.
Product page optimisation can test screenshots (with captions) and icons.

1. Name: `WildEar 生き物の鳴き声コレクション図鑑`
2. Name: `WildEar 鳴き声図鑑：野鳥・虫の声・カエル`
3. Subtitle: `世界の霧を晴らす、癒しの鳴き声あつめ` (drop 鳴き声 here if it stays in the name)
4. Subtitle: `聴いて集める自然音ラジオと世界地図の旅`
5. Keywords to swap in: ヒグラシ, コオロギ, フクロウ, カッコウ, 虫の声, 探検, コレクション
6. Screenshot order: move the quiz to second place.

## If App Store Connect counts 100 characters instead of 100 bytes

See RULES.md (unofficial). If it accepts the entry, this 98-character string can be used; the
repository validator will report it because it counts bytes.

`野鳥,さえずり,ウグイス,セミ,鈴虫,クジラ,生き物,自然音,環境音,睡眠,ASMR,ヒグラシ,コオロギ,カッコウ,フクロウ,オオカミ,ライオン,コレクション,探検`

## Check before submitting

- The description names ウグイス, ヒグラシ, スズムシ, カジカガエル and ザトウクジラ. All were in
  `catalog.json` as free sounds on 2026-12-23. Recheck after any catalogue rebuild.
- The description says animals without a Japanese name show in English. Remove that line if the
  catalogue ever has a Japanese name for every entry.
