#!/bin/bash
set -eu
cd "$(dirname "$0")"
bash Source/build.sh
codesign --verify --deep --strict NotAKeyboardNative.app
ditto -ck --keepParent NotAKeyboardNative.app NotAKeyboardNative.app.zip
pkgbuild --component NotAKeyboardNative.app --install-location /Applications --identifier com.vamlzy.NotAKeyboard.Native.pkg --version 0.1.12 NotAKeyboardNative-V0.1-b12-arm64.pkg
