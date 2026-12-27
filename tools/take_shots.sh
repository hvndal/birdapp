#!/bin/bash
# Takes the store screenshots on a booted simulator, into screens/<language>/<shot>.png.
# Usage: tools/take_shots.sh <simulator udid> <language:locale>...
# CI runs several of these side by side, because a slow Mac needs minutes per screen.
set -u
UDID="$1"; shift

# A simulator command can stall for good; give each one a limit and carry on.
limited() { perl -e 'alarm shift; exec @ARGV' "$@"; }

open_shot() { # language locale shot seconds
  limited 300 xcrun simctl launch --terminate-running-process "$UDID" com.mander.wildear \
    -hasOnboarded YES -wildear.shot "$3" -wildear.uiSounds NO -AppleLanguages "($1)" -AppleLocale "$2" > /dev/null \
    || echo "::warning::$1 $3 did not open"
  sleep "$4"
}

capture() { # language shot
  mkdir -p "screens/$1"
  limited 300 xcrun simctl io "$UDID" screenshot "screens/$1/$2.png" || echo "::warning::$1 $2 was not captured"
  echo "$(date +%T) $1 $2"
}

limited 300 xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3
# The first visit to each screen is slow while shaders compile.
for shot in birds cards quiz card radio map; do
  open_shot en en_US "$shot" 30
  echo "$(date +%T) warmed up $shot"
done

for pair in "$@"; do
  lang="${pair%:*}"
  for shot in birds cards quiz card radio map; do
    open_shot "$lang" "${pair#*:}" "$shot" 16
    capture "$lang" "$shot"
  done
  if [ "$lang" = en ]; then
    open_shot en en_US unlock 25
    capture en unlock
  fi
done
