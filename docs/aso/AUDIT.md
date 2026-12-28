# Store listing audit, 2026-12-27

WildEar checked against the owner's ASO playbook and per-app audit template. Only findings about this
app are recorded here. Nothing below was measured with a keyword tool or on a live listing.

**Profile:** more than one intent (learning game and quiz; nature radio and sound mixer), so custom
product pages apply. One-time purchases.

## Done in the repository

| Check | State |
|---|---|
| Separate EN-US, EN-GB, EN-CA, EN-AU, FR-FR, FR-CA, ES-ES, ES-MX listings | Done |
| No repeated words across name, subtitle and keywords; commas without spaces | Enforced by `tools/validate_listings.py` |
| Keyword field full | All 21 are 96 to 100 bytes of the 100 this project allows. Japanese, Korean, Chinese and Hebrew look short in characters because each takes several bytes |
| Search words first in the app name, brand last | Changed today in all 21 locales |
| Rating request only after a real win, once per version | Added today (`App/Core/ReviewPrompt.swift`) |
| "Rate WildEar" button in Settings | Added today, hidden until `AppStoreID` is set in `project.yml` |
| No paywall in the first run | Onboarding has none |
| Real screenshots, 21 locales | `fastlane/screenshots`: real screens, headline on top, a real bird first |
| Headlines on the first three screenshots | At least 5% of image height, echoing the listing's search words. Enforced by `docs/aso/creative/shots.js` |
| Links into the app | `wildear://explore`, `habitats`, `radio`, `play`, `book` (`App/Core/DeepLink.swift`) |
| Search-result and header artwork, 21 locales | `docs/aso/creative` |
| In-app purchase names in all locales | `docs/aso/iap` |

## Gaps

| Gap | Why it matters | Who |
|---|---|---|
| Keywords never checked for popularity or competition | The template says not to rely on a language model for this. These were written by one | Owner, with an ASO tool |
| Search artwork is illustrated, not the real interface | The playbook favours real UI | Test it against the screenshots after launch |
| No PT-PT, PL or TR listing or translation | Listed in the template | Decide, then translate |
| US overflow locales AR, RU, VI unused | Extra keyword room | Decide whether to add listings for languages the app does not speak |
| Custom product pages | Draft below | App Store Connect |
| In-app events and promoted purchases | Draft below | App Store Connect |
| Age rating questionnaire, due 2027-01-12 per the playbook (not checked against Apple) | Submission | Owner |
| iPhone Duo screenshots, before April 2027 per the playbook (not checked against Apple) | Submission | Owner |
| Apple Ads tests, A/B tests, rank review every 3 to 4 weeks | Growth | Owner, after launch |

## Draft custom product pages (en-US)

Keywords must come from the keyword field only. Check them against the live field before use.

| Page | Keywords | First screenshot |
|---|---|---|
| Quiz and collecting | `guess`, `wildlife` | Guess who |
| Birds | `songbird`, `birding`, `cardinal`, `woodpecker` | A bird's card |
| Cozy nature | `cozy`, `nature` | Radio or mixer |

## Draft in-app event

Deep link: `wildear://radio`.

- Name (30): `Dawn Chorus Week`
- Short (50): `Wake up with birds from every continent`
- Long (120): `Tune the radio to dawn, collect early singers and fill your Sound Book before the week ends.`
