#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=../NotAKeyboardNative.app
rime_lib=../ThirdParty/librime/dist/lib
rime_inc=../ThirdParty/librime/dist/include
rime_bin=../ThirdParty/librime/dist/bin
rime_data=../ThirdParty/rime-data

if [ ! -f "$rime_lib/librime.1.19.0.dylib" ] || [ ! -f "$rime_data/t9.schema.yaml" ] || [ ! -f "$rime_data/melt_eng.schema.yaml" ]; then
  bash ./fetch_deps.sh
fi
cp RimeConfig/default.custom.yaml "$rime_data/default.custom.yaml"
cp RimeConfig/t9.custom.yaml "$rime_data/t9.custom.yaml"
cp RimeConfig/melt_eng.custom.yaml "$rime_data/melt_eng.custom.yaml"

if [ ! -f "$rime_data/build/t9.prism.bin" ] || [ ! -f "$rime_data/build/melt_eng.table.bin" ] || [ RimeConfig/t9.custom.yaml -nt "$rime_data/build/t9.schema.yaml" ] || [ RimeConfig/melt_eng.custom.yaml -nt "$rime_data/build/melt_eng.prism.bin" ]; then
  mkdir -p "$rime_data/build"
  DYLD_LIBRARY_PATH="$rime_lib" "$rime_bin/rime_deployer" --build "$rime_data" "$rime_data"
fi

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/rime" "$app/Contents/Frameworks"

for f in Resources/AppIcon.icns Resources/ThirdParty.txt; do
  if [ -f "$f" ]; then cp "$f" "$app/Contents/Resources/"; fi
done
cp Info.plist "$app/Contents/"
python3 make_t9.py "$app/Contents/Resources/words.db"
cp ../ThirdParty/rime-ice/LICENSE "$app/Contents/Resources/RimeIce-LICENSE"

# Bundle prebuilt rime-ice T9 + melt_eng data (compiled prism/table + opencc; omit 44MB cn_dicts sources)
cp -R "$rime_data/build" "$rime_data/opencc" "$app/Contents/Resources/rime/"
cp "$rime_data/default.yaml" "$rime_data/default.custom.yaml" "$rime_data/t9.schema.yaml" "$rime_data/t9.custom.yaml" "$rime_data/melt_eng.schema.yaml" "$rime_data/melt_eng.custom.yaml" "$rime_data/custom_phrase.txt" "$app/Contents/Resources/rime/"

# Thin arm64 librime (and optional octagram language-model plugin) into app bundle Frameworks
lipo -thin arm64 "$rime_lib/librime.1.19.0.dylib" -output "$app/Contents/Frameworks/librime.1.dylib"
install_name_tool -id "@rpath/librime.1.dylib" "$app/Contents/Frameworks/librime.1.dylib"
if [ -f "$rime_lib/rime-plugins/librime-octagram.dylib" ]; then
  mkdir -p "$app/Contents/Frameworks/rime-plugins"
  lipo -thin arm64 "$rime_lib/rime-plugins/librime-octagram.dylib" -output "$app/Contents/Frameworks/rime-plugins/librime-octagram.dylib"
  install_name_tool -id "@rpath/rime-plugins/librime-octagram.dylib" "$app/Contents/Frameworks/rime-plugins/librime-octagram.dylib"
fi

bin="$app/Contents/MacOS/NotAKeyboard"
cc=(xcrun clang -arch arm64 -mmacosx-version-min=14.0)
"${cc[@]}" -fobjc-arc -fblocks -O2 -I. -I"$rime_inc" main.m RimeBridge.m KeyboardData.m NativeKeyboardView.m \
  "$app/Contents/Frameworks/librime.1.dylib" -Wl,-rpath,@executable_path/../Frameworks \
  -lsqlite3 -framework Cocoa -framework QuartzCore -framework ApplicationServices -framework Carbon -framework IOKit -framework ServiceManagement \
  -o "$bin"

codesign --force --sign - "$app/Contents/Frameworks/librime.1.dylib"
if [ -f "$app/Contents/Frameworks/rime-plugins/librime-octagram.dylib" ]; then
  codesign --force --sign - "$app/Contents/Frameworks/rime-plugins/librime-octagram.dylib"
fi
xcrun clang++ -arch arm64 -mmacosx-version-min=14.0 -std=c++17 -fobjc-arc -fblocks -O2 MT20/Bridge.mm -framework Foundation -framework IOKit -o "$app/Contents/MacOS/NAKTrackpad"
cp -R MT20 "$app/Contents/Resources/"
if [[ -n "${NAK_MT_PROFILE:-}" || -n "${NAK_MT_IDENTITY:-}" ]]; then
  bash MT20/sign-helper.sh "$app/Contents/MacOS/NAKTrackpad" "$app/Contents/Helpers/NAKTrackpad.app"
  # Do not re-sign the nested helper with an ad hoc signature.
  rm "$app/Contents/MacOS/NAKTrackpad"
else
  codesign --force --sign - "$app/Contents/MacOS/NAKTrackpad"
fi
python3 login_panel.py "$app/Contents/Resources"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
