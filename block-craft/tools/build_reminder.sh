#!/bin/bash
# Builds addons/daily_reminder/reminder.aar. Run from the project folder.
# Needs a JDK and ANDROID_HOME with platforms/android-36.
set -e
src="$PWD/addons/daily_reminder"
work=$(mktemp -d)
mkdir "$work/classes"
javac -nowarn -source 17 -target 17 -classpath "$ANDROID_HOME/platforms/android-36/android.jar" \
  -d "$work/classes" $(find "$src/java" -name '*.java')
(cd "$work/classes" && jar cf ../classes.jar com)
rm -r "$work/classes"
cp "$src/AndroidManifest.xml" "$work/"
mkdir -p "$work/res"
cp -r "$src/res/drawable" "$work/res/"
echo "int drawable reminder_plane 0x0" > "$work/R.txt"
rm -f "$src/reminder.aar"
(cd "$work" && jar cMf "$src/reminder.aar" .)
rm -r "$work"
