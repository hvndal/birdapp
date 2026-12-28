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

boot() {
  limited 600 xcrun simctl bootstatus "$UDID" -b > /dev/null
  limited 300 xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3
}

drawn() { [ -f "$1" ] && [ "$(stat -f%z "$1")" -gt 200000 ]; }

# One screen, tried again on a restarted simulator if it comes out empty.
take() { # language locale shot seconds
  mkdir -p "screens/$1"
  file="screens/$1/$3.png"
  for attempt in 1 2; do
    open_shot "$1" "$2" "$3" "$4"
    limited 300 xcrun simctl io "$UDID" screenshot "$file" > /dev/null 2>&1
    # An app that has not drawn yet leaves an all-white or all-black picture, which packs very small.
    if ! drawn "$file"; then
      sleep 30
      limited 300 xcrun simctl io "$UDID" screenshot "$file" > /dev/null 2>&1
    fi
    if drawn "$file"; then echo "$(date +%T) $1 $3"; return; fi
    rm -f "$file"
    echo "$(date +%T) $1 $3 failed, restarting the simulator"
    limited 300 xcrun simctl shutdown "$UDID"
    boot
  done
  echo "::warning::$1 $3 was not captured"
}

boot
# The first visit to each screen is slow while shaders compile.
for shot in birds cards quiz card radio map; do
  open_shot en en_US "$shot" 30
  echo "$(date +%T) warmed up $shot"
done

# The globe is by far the heaviest screen, so every language gets its other screens first.
for pair in "$@"; do
  lang="${pair%:*}"
  for shot in birds cards quiz card radio; do
    take "$lang" "${pair#*:}" "$shot" 16
  done
  if [ "$lang" = en ]; then take en en_US unlock 25; fi
done
for pair in "$@"; do
  take "${pair%:*}" "${pair#*:}" map 45
done
