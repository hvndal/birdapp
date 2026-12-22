# Money plan

One-time purchases only. No subscription, no ads, no random paid rewards.

## What is free

- Every continent, about 70% of its critters.
- The map, radio, quiz, flip cards, mixer and passport.
- Every CC BY recording. Only CC0 and public-domain recordings are ever behind the paywall
  (`tools/build_inat_catalog.py` sets this and the app enforces it again at load time).

## Products

Create these in App Store Connect with exactly these IDs.

| Product ID | Type | Unlocks |
|---|---|---|
| `com.mander.wildear.worldpass` | Non-consumable | Every critter on every continent |
| `com.mander.wildear.continent.africa` | Non-consumable | Africa |
| `com.mander.wildear.continent.asia` | Non-consumable | Asia |
| `com.mander.wildear.continent.europe` | Non-consumable | Europe |
| `com.mander.wildear.continent.northamerica` | Non-consumable | North America |
| `com.mander.wildear.continent.oceania` | Non-consumable | Oceania |
| `com.mander.wildear.continent.southamerica` | Non-consumable | South America |
| `com.mander.wildear.lantern5` | Consumable | 5 Fog Lanterns |
| `com.mander.wildear.hint10` | Consumable | 10 quiz hints |

Lanterns are also earned (one per 10 new critters) and so are hints (one per 5 right answers).
Bought lanterns and hints never expire.

## Prices by market

Suggested amounts in US-dollar terms. In App Store Connect, set the US price as the base,
then override the storefronts below by hand and pick the nearest price point.
Hand-set prices are not adjusted automatically by Apple, so review them twice a year.

| Product | Tier 1 | Tier 2 | Tier 3 |
|---|---|---|---|
| World Pass | 6.99 | 3.99 | 1.99 |
| Continent pack | 2.99 | 1.79 | 0.99 |
| Consumable | 0.99 | 0.59 | 0.29 |

- **Tier 1:** United States, Canada, United Kingdom, Ireland, Australia, New Zealand, Japan,
  South Korea, Germany, France, Austria, Switzerland, Netherlands, Belgium, Nordics, Israel,
  Singapore, Hong Kong, Taiwan, United Arab Emirates.
- **Tier 2:** Brazil, Mexico, Chile, Poland, Czechia, Hungary, Greece, Portugal, Romania,
  Malaysia, Thailand, China mainland, South Africa, Saudi Arabia.
- **Tier 3:** India, Indonesia, Philippines, Vietnam, Pakistan, Bangladesh, Egypt, Nigeria,
  Kenya, Türkiye, Colombia, Peru, Argentina.

The app never hard-codes a price; it shows what the App Store returns.

## Costs and cut

- Apple Developer Program: 99 USD a year (local price may differ):
  <https://developer.apple.com/programs/enroll/>
- Commission: enrol in the App Store Small Business Program for 15% instead of 30%:
  <https://developer.apple.com/app-store/small-business-program/>
- Sounds, photos, fonts and map data cost nothing under their licences.

## Before selling

1. Accept the Paid Apps agreement and add banking and tax details in App Store Connect.
2. Create the nine products and their localised names from `docs/aso/iap/`.
3. To test purchases without App Store Connect, add a StoreKit configuration file in Xcode
   (File, New, File, StoreKit Configuration) with the same IDs, and select it in the scheme.
4. Test with sandbox accounts in TestFlight, including "Restore purchases".
