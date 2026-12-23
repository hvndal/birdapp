# Listing notes: fr-CA (French Canada)

## What the search showed

- "cris d'animaux" is strong in Canada too, led by soundboard apps.
- "sons d'animaux" returns many small apps, almost all for toddlers, so it looks easier to
  enter than "cris d'animaux", but much of that intent is for young children.
- "chants d'oiseaux" is led by bird identification apps with large rating counts.
- "bruits de la forêt" and "sons de la nature" return sleep and relaxation apps.
- "devine le son" returns music and party games.
- "baleines grenouilles sons" returned nothing relevant.

## How it differs from fr-FR

- Name "WildEar : sons d'animaux, quiz" and subtitle "Cris et chants de la nature": "cris" moves to
  the subtitle, so the two French storefronts test two different pairings.
- Quebec vocabulary in keywords: ouaouaron (bullfrog), orignal (moose), huard (loon),
  rainette (spring peeper and tree frogs), hibou, devinette.
- Quebec wording in the description: devinette, minuterie, postes, a plain "tu" register,
  no space before ? and !, space kept before the colon.
- Canada also searches en-CA, so no English words are used here.
- In-app purchase display names match the app's single French localisation; descriptions are
  worded differently from fr-FR.

## Fields

- Keywords (100 bytes): oiseaux, devinette, the Quebec animal words above, baleine, loup,
  forêt, ferme, dormir, carte, cerf. "quiz" sits in the name.

## Target phrases

sons d'animaux, cris d'animaux, chants d'oiseaux, sons de la nature, cris d'oiseaux,
chant du huard, cri de l'orignal, chant du ouaouaron, rainettes, hurlement du loup,
chant des baleines, quiz animaux, devinette animaux, sons de la forêt

## Deliberately left out

- "pour enfants" and baby terms (not in the Kids category).
- Identification wording (the app identifies nothing) and "gratuit".
- "ours" and "dauphin": no recording of either was in the catalog when checked.

## A/B and later updates to try

Name, subtitle and keywords can only be compared release to release; product page tests cover
icon, screenshots and previews.

- Name "WildEar : la nature sonore", or "WildEar : sons d'animaux" with "quiz" in keywords.
- Subtitle "Chants d'oiseaux et de forêt", with "cris" back in keywords.
- Subtitle "Oiseaux, forêt et grenouilles".
- Subtitle "Quiz sonore des animaux".
- Keywords to rotate in: chevreuil, mésange, bernache, raton, écureuil, grenouille, chalet.
  Test "chalet" carefully: it describes a mood, not a feature.

## Data and assumptions

- No search-volume, ranking or difficulty data was available.
- Source: Apple's public iTunes Search API (country ca, lang fr_ca), checked 2026-12. It does
  not show what people type. Some requests were rate limited (403).
- The Quebec animal words are a language judgement; no store data confirmed that people
  search them.
- Keyword animals were re-checked against catalog.json with 652 recordings. Re-check after any
  catalog rebuild. The app shows some of them under other French names ("Plongeon imbrin" for
  the loon, "Élan" for the moose, "Grenouille-taureau" for the bullfrog).
- The only moose recording is from Finland and sits under Europe. If "orignal" searchers
  complain, swap it for "bernache" (shown as "Bernache du Canada"); that needs one more byte
  freed.
