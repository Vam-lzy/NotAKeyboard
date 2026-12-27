#!/bin/bash
set -eu
: "${NAK_MT_PROFILE:?Provide an Apple-issued macOS provisioning profile}"
: "${NAK_MT_IDENTITY:?Provide a matching signing identity}"
test "$NAK_MT_IDENTITY" != "-" || exit 2
base=$(cd "$(dirname "$0")" && pwd)
scratch=$(mktemp -d)
trap 'rm -f "$scratch/profile.plist" "$scratch/claim.plist"; rmdir "$scratch"' EXIT
security cms -D -i "$NAK_MT_PROFILE" -o "$scratch/profile.plist"
python3 "$base/check-profile.py" "$scratch/profile.plist" "$scratch/claim.plist"
test ! -e "$2"
mkdir -p "$2/Contents/MacOS"
cp "$base/Helper.plist" "$2/Contents/Info.plist"
cp "$NAK_MT_PROFILE" "$2/Contents/embedded.provisionprofile"
cp "$1" "$2/Contents/MacOS/NAKTrackpad"
codesign --force --sign "$NAK_MT_IDENTITY" --entitlements "$scratch/claim.plist" "$2"
codesign --verify --strict --verbose=2 "$2"
