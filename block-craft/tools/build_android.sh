#!/bin/bash
# Builds the Android files. Run from the project folder:
#   tools/build_android.sh test    -> build/block-craft-<version>.apk (debug, test ads)
#   tools/build_android.sh store   -> build/block-craft-<version>.aab (release, for Google Play)
#
# "store" reads two files that are never in git:
#   secrets/signing.env    GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD
#   secrets/ads_ids.json   {"app": "...~...", "banner": ".../...", "interstitial": "...", "rewarded": "...", "app_open": "..."}
set -e
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
mkdir -p build
[ -f android/build/build.gradle ] || install=--install-android-build-template

if [ "$1" = store ]; then
  set -a; . secrets/signing.env; set +a
  if [ -f secrets/ads_ids.json ]; then
    # The app ID goes into the manifest through a project setting, only for this build.
    app=$(python3 -c 'import json; print(json.load(open("secrets/ads_ids.json"))["app"])')
    cp project.godot build/project.godot.before
    trap 'cp build/project.godot.before project.godot' EXIT
    printf '\n[admob]\n\ngeneral/android/app_id="%s"\n' "$app" >> project.godot
  else
    echo "WARNING: secrets/ads_ids.json is missing. This build shows TEST ADS and earns nothing."
  fi
  godot --headless $install --export-release "Google Play" "build/block-craft-$version.aab"
else
  godot --headless $install --export-debug "Android Test" "build/block-craft-$version.apk"
fi
ls -la build/block-craft-"$version".a*
