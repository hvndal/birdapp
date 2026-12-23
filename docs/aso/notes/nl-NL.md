# nl-NL listing notes (Netherlands; also searched in Belgium and Suriname)

## Data basis

**No search-volume data was available.** Vocabulary comes from Apple's public iTunes Search API
(storefront `nl`, software, 10 queries, 181 distinct apps, checked 2026-12-22). The counts below
say how many of those apps use a word in their title. That shows how sellers word their listings,
not how often people search, and the sample is shaped by the queries themselves.

| Word | Titles | Word | Titles |
|---|---|---|---|
| geluiden (also inside compounds) | 66 | natuurgeluiden | 4 |
| slaapgeluiden | 19 | vogelzang | 3 |
| dierengeluiden | 14 | quiz | 1 |
| vogelgeluiden | 13 | wereldkaart | 0 |

What the result lists showed:

- "dierengeluiden": mostly soundboards and games for toddlers.
- "vogelgeluiden", "vogelzang": mostly bird identification tools, which WildEar is not.
- "slaapgeluiden", "natuurgeluiden": sleep and relaxation apps.
- "dierengeluiden quiz": small apps with no ratings. Likely the easiest to rank for.

## Fields

| Field | Text | Why |
|---|---|---|
| Name (30/30) | WildEar: Dierengeluiden & Quiz | Main term plus the game angle, where competition looked weak. The "&" avoids writing a Dutch compound as two words |
| Subtitle (30/30) | Verzamel en raad vogelgeluiden | Says what you do; second strong term |
| Keywords (100/100 bytes) | natuurgeluiden,slaapgeluiden,dieren,geluiden,vogelzang,ontspannen,slapen,vogels,kikkers,walvis,raden | No word repeated from name or subtitle |

## Target phrases (words combine within this localization)

dierengeluiden; dierengeluiden quiz; vogelgeluiden; vogelgeluiden raden; geluiden raden;
dieren geluiden; vogelzang; natuurgeluiden; natuurgeluiden om te slapen; slaapgeluiden;
geluiden om te ontspannen; vogels geluiden; kikkers; walvis.

## Deliberately left out

- Any wording about identifying or recognising animals, and any microphone wording in name,
  subtitle or keywords.
- "kinderen", "peuters": not in the Kids category (Guideline 2.3.8).
- Competitor and brand names; "gratis".
- "radio": people who type it want radio stations, not this app.

The description says plainly that the microphone is not used, because people searching for
"vogelgeluiden" may expect an identification tool.

## To try later

Apple's product page optimisation tests icons, screenshots and previews only. Name, subtitle and
keywords change with a new version, so compare them release by release, one change at a time.

- Name: `WildEar: Dieren verzamelen`.
- Subtitle: `Vogelgeluiden & natuurgeluiden`; `Vogelzang, natuur, wereldkaart`.
- Keywords: `verzamelen`, `wereldkaart`, `slaaptimer`, `insecten`, `paspoort`, `mixer`
  in place of the weakest terms.
- Screenshots: lead with the quiz instead of the map.

## Check before submitting

- "kikkers" and "walvis": the catalog read on 2026-12-23 has frog and whale recordings. Recheck if
  it is rebuilt.
- It is unknown whether Apple treats "raad"/"raden" or "verzamel"/"verzamelen" as one word.
- If a screenshot shows a locked voice or the paywall, its caption must say a purchase is needed.
  Captions 4 and 6 carry the purchase wording.
- Radio and mixer are set to keep playing with the screen off (`project.yml`). The listing does
  not claim it. Add it after testing on a device.
- A native Dutch speaker should read the listing before release.
