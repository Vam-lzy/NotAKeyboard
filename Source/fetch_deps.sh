#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
root="$(cd .. && pwd)"
tp="$root/ThirdParty"
rime_ver="1.19.0"
rime_dir="$tp/librime"
ice_dir="$tp/rime-ice"
data_dir="$tp/rime-data"

mkdir -p "$tp"

if [ ! -f "$rime_dir/dist/lib/librime.${rime_ver}.dylib" ]; then
  echo "==> Downloading librime ${rime_ver} (macOS universal)..."
  mkdir -p "$rime_dir"
  tmp_tar="$tp/librime-${rime_ver}.tar.bz2"
  url="https://github.com/rime/librime/releases/download/${rime_ver}/rime-${rime_ver}-osx-universal.tar.bz2"
  curl -fL "$url" -o "$tmp_tar"
  tar -xjf "$tmp_tar" -C "$rime_dir"
  rm -f "$tmp_tar"
fi

if [ ! -d "$ice_dir/.git" ]; then
  echo "==> Cloning iDvel/rime-ice (shallow)..."
  rm -rf "$ice_dir"
  git clone --depth=1 https://github.com/iDvel/rime-ice.git "$ice_dir"
fi

echo "==> Assembling ThirdParty/rime-data..."
mkdir -p "$data_dir"
rm -rf "$data_dir/cn_dicts" "$data_dir/en_dicts" "$data_dir/opencc" "$data_dir/lua"
cp -R "$ice_dir/cn_dicts" "$ice_dir/en_dicts" "$ice_dir/opencc" "$data_dir/"
if [ -d "$ice_dir/lua" ]; then
  cp -R "$ice_dir/lua" "$data_dir/"
fi
for f in default.yaml rime_ice.schema.yaml rime_ice.dict.yaml t9.schema.yaml melt_eng.schema.yaml melt_eng.dict.yaml symbols_v.yaml custom_phrase.txt; do
  if [ -f "$ice_dir/$f" ]; then
    cp "$ice_dir/$f" "$data_dir/$f"
  fi
done
cp "$root/Source/RimeConfig/default.custom.yaml" "$data_dir/default.custom.yaml"
cp "$root/Source/RimeConfig/t9.custom.yaml" "$data_dir/t9.custom.yaml"
cp "$root/Source/RimeConfig/melt_eng.custom.yaml" "$data_dir/melt_eng.custom.yaml"

echo "==> Dependencies ready in $tp"
