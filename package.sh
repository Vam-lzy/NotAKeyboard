#!/bin/bash
set -eu
cd "$(dirname "$0")"
bash Source/build.sh
codesign --verify --deep --strict NotAKeyboard.app
ditto -ck --keepParent NotAKeyboard.app NotAKeyboard.app.zip
pkgbuild --component NotAKeyboard.app --install-location /Applications --identifier com.vamlzy.NotAKeyboard.pkg --version 0.1.11 NotAKeyboard-V0.1-b11-arm64.pkg
