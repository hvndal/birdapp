# App Store listing rules for WildEar

Checked against Apple's pages on 2026-12-22. Sections 1 to 5 are official (Apple's own pages,
linked). Section 6 is **unofficial** community knowledge. Re-check before each submission.

Run the checks with `python3 tools/validate_listings.py` (add `--counts` for field lengths).

## 1. Field limits

| Field | Limit | Apple source |
|---|---|---|
| App name | 2 to 30 characters | [App information][info] |
| Subtitle | 30 characters | [App information][info] |
| Keywords | **100 bytes**; each keyword "greater than two characters" | [Platform version information][ver] |
| Promotional text | 170 characters | [Platform version information][ver] |
| Description | 4000 characters, plain text (no HTML) | [Platform version information][ver] |
| What's New | 4000 characters; not available for the first version, required after | [Platform version information][ver] |
| In-app purchase display name | 2 to 30 characters | [In-App Purchase information][iap] |
| In-app purchase description | 45 characters | [In-App Purchase information][iap] |
| Screenshots | up to 10; caption text is part of the image, no metadata limit (we use 6) | [Product page][page] |

### Where Apple's pages disagree

| Field | Help reference page (form field) | Marketing pages |
|---|---|---|
| Keywords | 100 **bytes** | "100 characters total" ([Product page][page], [Search][search]) |
| IAP name / description | 30 / 45 | 35 / 55 ([Product page][page]) |

The validator uses the stricter Help reference values.

For keywords this matters outside plain English. In UTF-8, Japanese, Chinese and Korean
characters are 3 bytes each (about 33 characters fit), Hebrew letters and accented Latin
letters are 2 bytes. Unofficially, App Store Connect appears to count **characters**: one
published API test had a 100-character Korean keyword string (about 270 bytes) accepted and a
102-character one rejected with "Keywords for Korean cannot be longer than 100 characters"
([measurement][c3]; not reproduced by us). If App Store Connect accepts more than 100 bytes
when you enter `ja`, `ko`, `zh-*` or `he`, the check in `check_keywords` can be changed to
count characters, which roughly triples the usable CJK keyword space.

## 2. Keyword rules

From [Platform version information][ver], [Search][search] and [Product page][page]:

- Separate keywords with commas, no spaces after them. Spaces inside a phrase are fine
  (`Property,House,Real Estate`).
- Each keyword is greater than two characters.
- Do not repeat words already in the app name, company name, subtitle or category name.
- No plurals of a word already included, no duplicates.
- No "app", no over-broad words such as "game", no filler words such as "the" or "to",
  no special characters unless part of the brand.
- No names of other apps or companies, no unauthorized trademarks or celebrity names,
  nothing irrelevant, inappropriate or offensive.
- Promotional text does not affect search ranking, so do not put keywords in it.
- Search ranks on text relevance (title, subtitle, keywords, primary category) and on user
  behaviour (downloads, ratings and reviews). Search results can show app tags that Apple
  generates from your metadata with language models.

## 3. What App Review says about accuracy

[App Review Guidelines][rg], section 2.3, "Last Updated: October 16, 2026":

- 2.3: metadata, description, screenshots and previews must "accurately reflect the app's core
  experience".
- 2.3.1(a): no misleading marketing, no promoting content or services the app does not offer,
  no false price.
- 2.3.2: description, screenshots and previews must clearly indicate which featured items
  require additional purchases.
- 2.3.3: screenshots show the app in use, not only title art or a splash screen.
- 2.3.7: unique name, keywords that accurately describe the app; no packing metadata with
  trademarks, popular app names, pricing information or irrelevant phrases. Name, subtitle,
  screenshots and previews should not include prices. Subtitles must not reference other apps
  or make unverifiable claims. Apple may change keywords at any time.
- 2.3.8: metadata suits all audiences (4+ imagery); "For Kids" / "For Children" are reserved
  for the Kids Category.
- 2.3.10: no names or imagery of other mobile platforms.
- 2.3.12: "What's New" must describe significant changes.

What this means for WildEar:

- Never claim identification of sounds or animals, or any microphone feature.
- Say in the description and on screenshots that some continents and sounds need a purchase,
  and that lanterns and hints are consumable.
- Credit for iNaturalist and other sources belongs in the in-app credits, not in the store
  listing.

## 4. Supported localizations

The App Store offers 50 metadata localizations ([list][loc], [codes][codes]). **Bold** = one of
our 21. These codes are also the `fastlane/metadata/` folder names.

| Code | Language | Code | Language |
|---|---|---|---|
| ar-SA | Arabic | kn-IN | Kannada |
| bn-BD | Bengali | **ko** | Korean |
| ca | Catalan | ml-IN | Malayalam |
| cs | Czech | mr-IN | Marathi |
| **da** | Danish | ms | Malay |
| **de-DE** | German | **nl-NL** | Dutch |
| el | Greek | **no** | Norwegian |
| **en-AU** | English (Australia) | or-IN | Oriya |
| **en-CA** | English (Canada) | pa-IN | Punjabi |
| **en-GB** | English (U.K.) | pl | Polish |
| **en-US** | English (U.S.) | **pt-BR** | Portuguese (Brazil) |
| **es-ES** | Spanish (Spain) | pt-PT | Portuguese (Portugal) |
| **es-MX** | Spanish (Mexico) | ro | Romanian |
| **fi** | Finnish | ru | Russian |
| **fr-CA** | French (Canada) | sk | Slovak |
| **fr-FR** | French | sl-SI | Slovenian |
| gu-IN | Gujarati | **sv** | Swedish |
| **he** | Hebrew | ta-IN | Tamil |
| hi | Hindi | te-IN | Telugu |
| hr | Croatian | th | Thai |
| hu | Hungarian | tr | Turkish |
| id | Indonesian | uk | Ukrainian |
| **it** | Italian | ur-PK | Urdu |
| **ja** | Japanese | vi | Vietnamese |
| | | **zh-Hans** | Chinese (Simplified) |
| | | **zh-Hant** | Chinese (Traditional) |

## 5. Which storefronts offer which localization (official)

Apple's [localizations table][loc] covers 175 storefronts. [Localize app information][lzn]
also states: "Users can search for your app using localized keywords in all countries or
regions where the App Store supports French" (French is Apple's example).

| Localization | Default language in | Additional language in |
|---|---|---|
| en-US | USA | JPN |
| en-GB | 135 storefronts | 37 more (172 in total: all except USA, CAN, JPN) |
| en-AU | AUS, NZL | none |
| en-CA | CAN | none |
| ja | JPN | none |
| de-DE | AUT, DEU, CHE | LUX |
| fr-FR | CMR, CIV, FRA, GAB | 28, including BEL, CHE, LUX, USA |
| fr-CA | none | CAN |
| ko | KOR | USA |
| zh-Hans | CHN | SGP, USA |
| zh-Hant | HKG, MAC, TWN | USA |
| es-ES | ESP | none |
| es-MX | 16 Latin American storefronts | BLZ, URY, USA |
| pt-BR | BRA | USA |
| it | ITA | CHE |
| nl-NL | NLD | BEL, SUR |
| sv | SWE | none |
| no | none | NOR |
| da | none | DNK |
| fi | none | FIN |
| he | none | ISR |

In full, the US storefront offers English (U.S.) plus Arabic, Chinese (Simplified), Chinese
(Traditional), French, Korean, Portuguese (Brazil), Russian, Spanish (Mexico) and Vietnamese.
In NOR, DNK, FIN and ISR the default is English (U.K.).

## 6. UNOFFICIAL: community knowledge on cross-localization

**Apple does not document any of this. It comes from ASO vendors, some selling tools, and
from developers' own testing. Treat it as likely, not certain, and measure after release.**

- Every localization a storefront offers appears to be searched there, each through its own
  keyword field. So the US storefront can use en-US, es-MX and the others listed above as
  extra keyword space. es-MX is the most consistently reported one.
- Words do not combine across localizations: a search phrase only matches if its words are in
  the same localization.
- Repeating a word in two localizations that serve the same storefront adds nothing.
- Some tools say the UK storefront also searches en-AU. Apple's table does not list it there.
- Ranking weight is reported as name, then subtitle, then keywords. Description text is not
  thought to count.
- App Store Connect is reported to enforce 100 characters for keywords, not 100 bytes.

Sources: [asoagency.io][c1], [storelit.co][c2], [keyword length measurement][c3].

Planning consequences for our 21 localizations (our inference from sections 5 and 6):

- **US**: en-US, es-MX, fr-FR, ko, pt-BR, zh-Hans and zh-Hant can all count. Avoid repeating
  words across them. Some developers put English words in es-MX keywords; that gives up
  Spanish search space in Mexico and most of Latin America, so weigh it first.
- **en-GB** reaches the most storefronts (172), so make it broad, international English.
- **AU and NZ** get en-AU and en-GB; **Canada** gets en-CA and fr-CA; **Japan** gets ja and
  en-US (not en-GB). The validator keeps the four English keyword sets mostly distinct.
- **Switzerland** gets de-DE, en-GB, fr-FR and it.

## 7. Submission notes (fastlane deliver)

- deliver strips leading and trailing whitespace from each file.
- deliver skips `release_notes.txt` on the first version (What's New is not available then).
- deliver does not create in-app purchases: enter `docs/aso/iap/<locale>.json` in App Store
  Connect by hand or through its API.

## 8. What the validator checks

Errors fail the run; warnings do not.

- All files present and non-empty, UTF-8, no BOM, NFC, no control characters.
- The limits in section 1 (characters counted as UTF-16 units, so emoji count 2).
- Keywords: ASCII commas only, no spaces next to commas, no empty items, items of at least 3
  characters. Exception: 2-character Chinese, Japanese and Korean items are allowed (Apple
  says "greater than two", but these are ordinary words); a single character warns.
- No word shared between name, subtitle and keywords, or between two keywords. Case and
  accents are ignored. Common function words may appear in both name and subtitle. English
  plurals count as the same word. Chinese, Japanese and Korean keywords are matched as
  substrings.
- Banned everywhere: Pokemon and Pokedex in all scripts, Merlin, BirdNET, Shazam,
  iNaturalist, eBird, other platform names. Banned in keywords: app, free, iPhone, iPad, best.
- English: no identification wording ("identify", "identifier", "sound ID" and similar), even
  in a denial, and no microphone in name, subtitle or keywords. Other languages only warn.
- Prices in name, subtitle, keywords or captions; HTML; "for kids".
- English locales: different names and subtitles, and each pair of keyword word sets shares
  less than 25% of the smaller set. fr-FR/fr-CA and es-ES/es-MX keyword words must differ.
- Exactly the 9 product ids per IAP file and exactly 6 screenshot captions; no unknown locales.

It cannot check accuracy, translation quality, trademarks beyond the list, or whether the
description discloses purchases.

[info]: https://developer.apple.com/help/app-store-connect/reference/app-information/app-information
[ver]: https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information
[iap]: https://developer.apple.com/help/app-store-connect/reference/in-app-purchases-and-subscriptions/in-app-purchase-information
[loc]: https://developer.apple.com/help/app-store-connect/reference/app-information/app-store-localizations
[lzn]: https://developer.apple.com/help/app-store-connect/manage-app-information/localize-app-information
[codes]: https://developer.apple.com/documentation/appstoreconnectapi/managing-metadata-in-your-app-by-using-locale-shortcodes
[page]: https://developer.apple.com/app-store/product-page/
[search]: https://developer.apple.com/app-store/search/
[rg]: https://developer.apple.com/app-store/review/guidelines/
[c1]: https://asoagency.io/blogs/app-store-cross-localization
[c2]: https://storelit.co/blog/app-store-cross-localization-double-keywords
[c3]: https://github.com/coreyhaines31/marketingskills/issues/1159
