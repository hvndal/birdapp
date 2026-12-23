# Data sources: iNaturalist

Every animal recording and photo in `App/Resources/catalog.json` comes from
[iNaturalist](https://www.inaturalist.org). Pages quoted here were read on 2026-12-23 (UTC).
This is not legal advice.

## Before release: streaming from their servers

The Terms of Use (revised July 11, 2023; a copy of <https://www.inaturalist.org/pages/terms> was
saved from a browser and read on 2026-12-23):

- **Do not ban commercial use** of the service or of openly licensed files. Section 4 bans
  "illegal, unlawful, or unauthorized" use. Section 7 bans commercial AI training only.
- **Do not grant or promise hotlinking.** Section 9 lets iNaturalist end anyone's access "at any
  time, with or without cause, with or without notice". Section 10 provides the service "as is".
- Include by reference any "operating rules, policies" and procedures they publish. The API
  Recommended Practices page, which holds the media limits, **has not been read**.
- Make the service available only to people of 13 or older unless a parent allows it (preamble).
  Every user's device requests files from their servers, so do not list the app in a Kids category
  while that is so without settling this.
- Give no right to their name or logo as a brand (section 6). Keep it out of store listings.
- Ask users to indemnify iNaturalist against claims arising from their use (section 13).

Before release:

1. Host our own copies of the sounds (all CC0 or CC BY), so a block or a change on their side cannot
   silence the app. Photos already come from their open-data bucket.
2. Ask iNaturalist in writing whether a paid app may stream from `static.inaturalist.org` (search
   results give `help@inaturalist.org`; check the address on their help site).
3. Save the API Recommended Practices page from a browser and check the builder's limits against it.

## What we use and how

| What | Host | When it is requested |
|---|---|---|
| Species, observations, names, licences | `api.inaturalist.org/v1` | Only when the catalogue is built |
| Sounds | `static.inaturalist.org` | At build (checked), then **streamed by every user's device** (`AVPlayer`) |
| Photos | `inaturalist-open-data.s3.amazonaws.com` | At build, then **loaded by every user's device** (`AsyncImage`) |

So the app hotlinks both. The bundled `dreamland` sounds are our own and are not affected.

## What the official pages say

### API request limits and terms

From the [API documentation](https://api.inaturalist.org/v1/docs/) (version 1.3.0), "Terms of Use":

> Use of this API is subject to the iNaturalist [Terms of Service](https://www.inaturalist.org/terms)
> and [Privacy Policy](https://www.inaturalist.org/privacy). We will block any use of our API that
> violates our Terms or Privacy Policy without notice. The API is intended to support application
> development, not data scraping. For pre- generated data exports, see
> https://www.inaturalist.org/pages/developers.
>
> Please note that we throttle API usage to a max of 100 requests per minute, though we ask that you
> try to keep it to 60 requests per minute or lower, and to keep under 10,000 requests per day. If we
> notice usage that has serious impact on our performance we may institute blocks without
> notification.

### Where photos are hosted

Same page:

> The domain a photo is hosted under reflects the license under which the photo is being shared, and
> the domain may change over time if the license changes. Photos in the `inaturalist-open-data` domain
> are shared under open licenses. These can be accessed in bulk in the
> [iNaturalist AWS Open Dataset](https://registry.opendata.aws/inaturalist-open-data/). Photos in the
> `static.inaturalist.org` domain do not have open licenses.

This is about **photos**. Our sounds are CC0 or CC BY but are served from `static.inaturalist.org`,
and we found no open-data bucket for sounds.

A stored photo link can break. The
[Open Data README](https://github.com/inaturalist/inaturalist-open-data/blob/main/README.md) warns that
rows may point "to images that are no longer in the bucket having been deleted or moved", and says:

> Please ensure that any use of these photos is in compliance with their
> [Creative Commons](https://creativecommons.org/licenses/) license terms.

[`static.inaturalist.org/robots.txt`](https://static.inaturalist.org/robots.txt) disallows only
`*original.*` for general crawlers. We use medium-size photos. robots.txt is not a licence to hotlink.

### Who owns the media, and licences

[Can I use the photos and sounds that are posted on iNaturalist?](https://help.inaturalist.org/en/support/solutions/articles/151000169918)
(modified 31 March 2025):

> iNaturalist does not own the media that our users post here, they belong to the people who upload them.

> By default, all media uploaded to iNaturalist are released under a Creative Commons
> Attribution-Non-Commercial license.

> iNaturalist is not able to determine whether your specific use of the photo or sound abides by the
> terms of the license, so please don't ask us. You should consult with a lawyer.

[How do licenses work on iNaturalist?](https://help.inaturalist.org/en/support/solutions/articles/151000173511)
(modified 20 November 2025):

> Note that if someone used your content under a certain license, you cannot retroactively revoke the
> license.

We ship only CC0, CC BY and public-domain files, never the default CC BY-NC.

### Commercial use of CC BY files

The [CC BY 4.0 deed](https://creativecommons.org/licenses/by/4.0/) (Creative Commons, not iNaturalist):

> You are free to: Share — copy and redistribute the material in any medium or format for any purpose,
> even commercially.

It requires credit, a link to the licence and a note of changes. The Credits screen lists author,
licence and source and says photos may be cropped. It does not say that sounds may be looped or mixed.

## Second-hand only

These are forum posts by users who are not marked as iNaturalist staff. They are **not** verified
against the official pages.

**Media download limit**, quoted from the API Recommended Practices page by the user `pisum`
([2020](https://forum.inaturalist.org/t/one-time-bulk-download-dataset/18741),
[2025](https://forum.inaturalist.org/t/is-there-a-way-to-mass-download-photos-from-your-observations-on-inat/68200)):

> Downloading over 5 GB of media per hour or 24 GB of media per day may result in a permanent block

**Commercial use:** a 2020
[forum post](https://forum.inaturalist.org/t/is-this-use-of-inaturalist-content-a-breach-of-the-commercial-purpose-terms/9841)
quoted the Terms as forbidding commercial use. That sentence is **not** in the July 2023 revision.

## Not read or not confirmed

| Page or question | Status |
|---|---|
| [Terms of Use](https://www.inaturalist.org/pages/terms) | Read from a browser copy (revision of July 11, 2023) |
| [Privacy Policy](https://www.inaturalist.org/privacy) | Not read |
| [API Recommended Practices](https://www.inaturalist.org/pages/api+recommended+practices) | Not read: HTTP 403 |
| [Developers](https://www.inaturalist.org/pages/developers), [API reference](https://www.inaturalist.org/pages/api+reference) | Not read: HTTP 403 |
| May a paid app stream or hotlink their files? | **No official statement found** |
| May a commercial product use the API? | Not banned by the Terms; no explicit permission |
| Is the 5 GB / 24 GB media limit current? | Second-hand only |

A person needs to open the unread pages in a browser. `www.inaturalist.org/robots.txt` disallows several AI
crawlers, and the web-archive copies could not be downloaded from the build environment.

## How to rebuild

Needs Python 3.9+, `ffmpeg` and `ffprobe`.

```sh
python3 -m unittest discover -s tools -v
python3 tools/build_inat_catalog.py                 # writes App/Resources/catalog.json
```

Options: `--cache DIR` (default `$WILDEAR_CACHE`, else `~/.cache/wildear-inat`), `--out PATH`,
`--dry-run` (still makes requests, writes no catalogue), `--refresh` (ignore the cache),
`--force` (write even if the result has less than half the previous entries).
Exit code 2 means a daily cap was reached (run again the next day); 1 means requests kept failing or the
result was too small. In CI, run the **Build sound catalog** workflow by hand, download the `catalog`
artifact, review it and commit it.

What the script does:

- One recording per species, CC0 or CC BY sounds only, from research-grade observations (farm and pet
  animals: captive first, any grade).
- Downloads each sound once and checks length (2 to 120 s), size (4 MB at most) and that it is not silent.
- Picks a CC0, CC BY or public-domain photo.
- **Continent:** the iNaturalist place the species was searched in; observations that the app's map
  (`world.json`) puts elsewhere are skipped. Farm animals take the continent of the observation used.
  Whales, dolphins and seals are `ocean` (river dolphins are land mammals).
- **Country:** from the observation's public coordinates, using the app's map (nearest country within
  0.5° of a coast). Sea animals have none.
- **Time of day:** local hour of the observation: dawn 4 to 9, day 9 to 18, night 18 to 4.
- **Tier:** up to 30% of each land continent is the paid `pass` tier: CC0 or public-domain recordings
  only, least familiar species first, at most half of any category. Farm animals, well-known species
  and the ocean stay free.
- Sends the User-Agent `WildEar/0.2 (+https://github.com/hvndal/birdapp)` and limits itself to one API
  request per 1.1 s and 9,000 a day, one request per second to `static.inaturalist.org`, and 4 GB of
  media an hour and 20 GB a day.

The daily counters live in the cache. **A CI runner starts with an empty cache**, so do not run the
workflow several times in one day.

On 2026-12-23 a rebuild from the cache of the previous day's run reproduced that run's catalogue byte for
byte (before the photo overrides below). A fresh rebuild will differ as observations change. The original run
made 1,387 API requests and downloaded 1,266 sound files (787 MB).

### Hand-picked photos

On 2026-12-23, 186 photos were changed by hand (143 replaced, 43 removed) because the script's choice
showed a dead or injured animal, the wrong subject, no animal, or an animal too small or unclear to
recognise. They live in `tools/photo_overrides.json`, keyed by iNaturalist taxon id, and the builder
applies them on every run. Add an entry there to change a photo (`null` shows none). Look at the photos
of any new species too.

## Counts (2026-12-23)

2,122 sounds, one per species.

| Continent | Total | Free | Pass |
|---|---:|---:|---:|
| Africa | 217 | 142 | 75 |
| Asia | 373 | 273 | 100 |
| Europe | 354 | 251 | 103 |
| North America | 481 | 307 | 174 |
| Oceania | 222 | 174 | 48 |
| South America | 462 | 408 | 54 |
| Ocean | 13 | 13 | 0 |
| **All** | **2,122** | **1,568** | **554** |

- Categories: birds 1,673, frogs 178, insects 128, mammals 118, ocean 13, animals 11, arachnids 1.
- Sound licences: CC BY 4.0 1,282, CC0 840.
- Photos: 2,073 (CC BY 4.0 1,744, CC0 314, Public domain 15). 49 have none.
- Time of day: day 1,183, night 437, dawn 364, unknown 138.
- Countries: 89.

## What was checked (2026-12-23)

- **Sounds:** 30 chosen at random. All returned HTTP 200 and decoded with `ffprobe` / `ffmpeg`
  (16 AAC, 7 MP3, 7 WAV; 51 KB to 4 MB; 3 to 52 s). One MP3 printed a decoder warning but decoded.
  This was done on the first 652; every other sound was checked only by the build script.
- **Photos:** new photos were looked at as thumbnails and poor ones replaced or removed. Some
  replacements were not looked at again. This checks that a suitable animal of the right
  general kind is visible. It does **not** confirm species identification.
