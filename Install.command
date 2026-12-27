#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD/NotAKeyboardNative.app"
dest="$HOME/Applications/NotAKeyboardNative.app"
check_app() {
  test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$1/Contents/Info.plist")" = com.vamlzy.NotAKeyboard.Native
  /usr/bin/codesign --verify --deep --strict "$1"
}
check_app "$src"
if pgrep -x NotAKeyboard >/dev/null; then echo "请先从菜单栏退出 NotAKeyboard，再运行安装程序。"; exit 1; fi
if [[ -e /Applications/NotAKeyboardNative.app || -L "$dest" ]]; then echo "发现系统级安装或符号链接，请手动检查，未覆盖。"; exit 1; fi
mkdir -p "$HOME/Applications"
stage=$(mktemp -d "$HOME/Applications/.nak.XXXXXXXX")
ditto "$src" "$stage/NotAKeyboardNative.app"
check_app "$stage/NotAKeyboardNative.app"
if [[ -e "$dest" ]]; then
  check_app "$dest"
  backup="$HOME/Applications/NotAKeyboardNative-$(date +%Y%m%d-%H%M%S).zip"
  test ! -e "$backup"
  ditto -ck --keepParent "$dest" "$backup"
  unzip -tq "$backup"
  echo "已备份至 $backup"
  mv "$dest" "$stage/old.app"
fi
if ! mv "$stage/NotAKeyboardNative.app" "$dest"; then
  if [[ -d "$stage/old.app" ]]; then mv "$stage/old.app" "$dest"; fi
  exit 1
fi
if [[ -d "$stage/old.app" ]]; then mv "$stage/old.app" "$HOME/.Trash/NotAKeyboard-old-$(basename "$stage").app" || echo "旧版保留在 $stage"; fi
rmdir "$stage" 2>/dev/null || true
echo "安装完成，请检查辅助功能授权。"
open "$dest"
