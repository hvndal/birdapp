# Listing notes: es-ES (Spain)

## What the search showed

- "sonidos de animales" returns mostly soundboard and toddler-learning apps.
- "cantos de aves" returns mostly bird identification and bird-call reference apps.
- "sonidos de la naturaleza" and "sonidos para dormir" return relaxation and sleep apps,
  several with many ratings, so expect them to be hard.
- "adivina el sonido" returns music quizzes and reversed-voice party games. Few animal-sound
  quizzes showed up, which may be an opening or may mean little demand.

## Fields

- Name "WildEar: sonidos de animales": the broadest phrase that is accurate, in the field
  reported to weigh most.
- Subtitle "Cantos de aves y naturaleza": covers "cantos de aves" and, with the name,
  "sonidos de la naturaleza".
- Keywords: quiz intent (adivina, quiz), calm listening (dormir, relajantes), animals the app
  features, and map. "monos" replaced "radio" on review (same bytes): a bare "radio" search is
  likely to mean FM radio apps.

## Target phrases

sonidos de animales, cantos de aves, cantos de pajaros, sonidos de pajaros, sonidos de la
naturaleza, adivina el animal, sonidos de ranas, sonidos de ballenas, sonidos de granja,
sonidos relajantes, sonidos para dormir, quiz de animales, mapa de animales

## Deliberately left out

- "para ninos" and baby terms: the app is not in the Kids category.
- Identification words ("identificar", "reconocer"): the app does not identify anything.
  Expect some mismatch on bird-song searches; watch reviews and conversion.
- "gratis" (pricing wording) and other apps' names.

## A/B and later updates to try

Apple's product page tests cover icon and screenshots. Name, subtitle and keywords can only be
compared release to release, one change at a time.

- Subtitle "Aves, naturaleza y adivinanzas" (uses all 30 characters), moving "cantos" into
  keywords and dropping "adivina".
- Subtitle "Cantos de aves y adivinanzas", moving "naturaleza" into keywords.
- Name "WildEar: cantos y sonidos".
- Keywords to rotate in: coleccion, bosque, radio, perros, gatos, vacas, cigarras, leones.
- Screenshot order: guess-who first instead of the map.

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
- Animal words in keywords and descriptions were re-checked against the rebuilt
  catalog.json on 2026-12-23: each has at least one matching recording. Check again if the
  catalog changes.
