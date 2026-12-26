#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=../NotAKeyboard.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/* "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
bin="$app/Contents/MacOS/NotAKeyboard"
cc=(xcrun clang -arch arm64 -mmacosx-version-min=14.0)
"${cc[@]}" -fobjc-arc -fblocks -O2 main.m -framework Cocoa -framework WebKit -framework ApplicationServices -framework Carbon -framework IOKit -framework ServiceManagement -o "$bin"
codesign --force --sign - "$app"
