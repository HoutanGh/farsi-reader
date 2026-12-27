#!/bin/bash
# Saves a picture of the app's window, to check its look without screen recording. It builds a debug
# copy that shows made-up messages and keeps its files apart from the real ones, and takes the
# FARSI_* options described in Sources/FarsiReader/Debug/DebugSnapshot.swift.
#
#   scripts/snapshot.sh <folder> [FARSI_OPTION=value ...]
#   scripts/snapshot.sh /tmp/look FARSI_APPEARANCE=light FARSI_HELP=1:english FARSI_DELAY=6
#   scripts/snapshot.sh /tmp/look FARSI_THEME=anar FARSI_CHAT=1 FARSI_HELP=1.0:pinglish FARSI_DELAY=6
set -euo pipefail
cd "$(dirname "$0")/.."
out="$1"
shift

swift build --product FarsiReader
work="$(mktemp -d)"
app="$work/Farsi Reader Debug.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$out"
cp "$(swift build --show-bin-path)/FarsiReader" "$app/Contents/MacOS/"
cp App/Info.plist "$app/Contents/"
cp App/AppIcon.icns "$app/Contents/Resources/"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier io.github.houtangh.FarsiReader.debug" "$app/Contents/Info.plist"
codesign --force --sign - "$app"

env FARSI_READER_HOME="$work/library" FARSI_READER_DEMO=1 FARSI_SNAPSHOT="$out" "$@" "$app/Contents/MacOS/FarsiReader"
rm -rf "$work"
ls "$out"
