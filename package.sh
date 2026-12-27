#!/bin/bash
set -eu
cd "$(dirname "$0")"
bash Source/build.sh
codesign --verify --deep --strict NotAKeyboardNative.app
ditto -ck --keepParent NotAKeyboardNative.app NotAKeyboardNative.app.zip
pkgbuild --component NotAKeyboardNative.app --install-location /Applications --identifier com.vamlzy.NotAKeyboard.Native.pkg --version 0.2.16 NotAKeyboardNative-V0.2-b16-arm64.pkg
