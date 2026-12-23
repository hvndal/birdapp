# Listing notes: es-MX (Mexico and Latin America)

## Where it shows

es-MX is the default for 16 Latin American storefronts and an additional language in the US
(RULES.md section 5). The wording is neutral Latin American with a Mexican lean.

## What the search showed

- "sonidos de animales": soundboards and toddler apps, some with many ratings.
- "sonidos de pajaros": bird identification, bird-call and relaxation apps.
- "adivina el animal": mostly charades and party guessing games.
- "sonidos de la selva": toddler animal games.

## Fields and differences from es-ES

- Name "WildEar: sonidos y animales": same core words as es-ES, different order.
- Subtitle "Canto de pájaros y naturaleza": "pájaros" reads as more everyday than "aves" in
  Mexico (judgement), so "aves" moves to keywords.
- Keywords use "trivia" (rather than "quiz"), "pajaritos" and "mundo".
- Copy uses "Junta", "Arma", "te atoras", "adentro".
- In-app purchase names keep the app's own terms ("farolillos"), because the app ships a
  single Spanish localization.

## Target phrases

sonidos de animales, canto de pajaros, sonidos de aves, sonidos de pajaritos, sonidos de la
naturaleza, adivina el animal, trivia de animales, animales del mundo, sonidos de granja,
sonidos relajantes, sonidos para dormir

## Deliberately left out

- "para ninos": not in the Kids category.
- "selva": too few clearly rainforest recordings to promise it.
- Identification words, pricing words and other apps' names.

## A/B and later updates to try

- Name "WildEar: sonidos de animales" (exact phrase; same as es-ES).
- Subtitle "Cantos, ranas y naturaleza" or "Adivina quién está cantando".
- Keywords to rotate in: chicharra, perros, gatos, vacas, mapa, radio, selva (only if the
  final catalog supports it).
- Screenshot order: critter card first.

## Data and assumptions

- No search-volume, ranking or difficulty data was available. Every keyword choice below is
  judgement, grounded only in how comparable apps describe themselves.
- Source: Apple's public iTunes Search API (software search), checked 2026-12-22. It returns
  matching apps, not what people type or how often. Some requests were rate limited (403), and
  the API may not return results in the same order as the App Store on a device.
- Keywords are written without accents to save bytes. That App Store search treats accented
  and unaccented letters alike is community knowledge, not documented by Apple. Verify after
  release by searching both spellings.
- Combining words from name, subtitle and keywords into one phrase is also community
  knowledge (RULES.md section 6).
- Animal words in keywords (wolves, whales, crickets and so on) were checked against the
  catalog while it was still being rebuilt. Re-check them against the final catalog.json
  before submitting, and drop any with no matching recording.
