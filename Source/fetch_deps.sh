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
  url="https://github.com/rime/librime/releases/download/${rime_ver}/rime-${rime_ver}-macOS-universal.tar.bz2"
  curl -fL "$url" -o "$tmp_tar"
  echo "cf6ab85ebf5b4ac63db1ca227520e4d7c3a149601691f42d8cfa2872da956154  $tmp_tar" | shasum -a 256 -c -
  tar -xjf "$tmp_tar" -C "$rime_dir"
  rm -f "$tmp_tar"
fi

if [ ! -d "$ice_dir/.git" ]; then
  echo "==> Cloning iDvel/rime-ice (shallow)..."
  rm -rf "$ice_dir"
  git init -q "$ice_dir"
  git -C "$ice_dir" fetch --depth=1 https://github.com/iDvel/rime-ice.git 1b6b7d8f02889df9a7fb17e6597bcb4b3835c8f9
  git -C "$ice_dir" checkout --detach FETCH_HEAD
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
