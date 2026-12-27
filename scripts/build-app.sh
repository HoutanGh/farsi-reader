#!/bin/bash
# Builds "Farsi Reader.app" into build/, with the farsi tool inside it.
# With --install, also copies it to ~/Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

name="Farsi Reader"
app="build/$name.app"
installed="$HOME/Applications/$name.app"

if [[ "${1:-}" == "--install" ]] && pgrep -qf "$installed/Contents/MacOS/FarsiReader"; then
    echo "Quit $name first, then run this again." >&2
    exit 1
fi

swift build -c release --product FarsiReader
swift build -c release --product farsi
bin="$(swift build -c release --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers"
cp "$bin/FarsiReader" "$app/Contents/MacOS/"
cp "$bin/farsi" "$app/Contents/Helpers/"
cp App/Info.plist "$app/Contents/"

# Signed with this Mac's own certificate if there is one. Without it, macOS takes every new build
# for a different app, and asks before letting it read its sign-in from the keychain.
identity="$(security find-identity -v -p codesigning | awk '/^ *1\)/ { print $2 }')"
codesign --force --sign "${identity:--}" "$app/Contents/Helpers/farsi"
codesign --force --sign "${identity:--}" "$app"
echo "Built $app"

if [[ "${1:-}" == "--install" ]]; then
    mkdir -p "$HOME/Applications"
    rm -rf "$installed"
    ditto "$app" "$installed"
    echo "Installed in ~/Applications"
fi
