#!/bin/bash
# Builds "Farsi Reader.app" into build/, with the farsi tool inside it.
# With --install, also copies it to ~/Applications, closing and reopening the app if it's open.
set -euo pipefail
cd "$(dirname "$0")/.."

name="Farsi Reader"
app="build/$name.app"
installed="$HOME/Applications/$name.app"

swift build -c release --product FarsiReader
swift build -c release --product farsi
bin="$(swift build -c release --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"
cp "$bin/FarsiReader" "$app/Contents/MacOS/"
cp "$bin/farsi" "$app/Contents/Helpers/"
cp App/Info.plist "$app/Contents/"
cp App/AppIcon.icns "$app/Contents/Resources/"

# Signed with this Mac's own certificate if there is one. Without it, macOS takes every new build
# for a different app, and asks before letting it read its sign-in from the keychain.
identity="$(security find-identity -v -p codesigning | awk '/^ *1\)/ { print $2 }')"
codesign --force --sign "${identity:--}" "$app/Contents/Helpers/farsi"
codesign --force --sign "${identity:--}" "$app"
echo "Built $app"

if [[ "${1:-}" == "--install" ]]; then
    is_open() { pgrep -qf "$installed/Contents/MacOS/FarsiReader"; }
    was_open=false
    if is_open; then
        was_open=true
        # Asks it to quit as the menu does, so that Telegram's library can finish saving.
        osascript -l JavaScript -e "
            ObjC.import('AppKit')
            const apps = $.NSRunningApplication.runningApplicationsWithBundleIdentifier('io.github.houtangh.FarsiReader')
            for (let i = 0; i < apps.count; i++) apps.objectAtIndex(i).terminate" >/dev/null
        for _ in {1..50}; do is_open || break; sleep 0.2; done
        if is_open; then
            echo "$name is still open. Quit it, then run this again." >&2
            exit 1
        fi
    fi
    mkdir -p "$HOME/Applications"
    rm -rf "$installed"
    ditto "$app" "$installed"
    echo "Installed in ~/Applications"
    if $was_open; then open "$installed"; fi
fi
