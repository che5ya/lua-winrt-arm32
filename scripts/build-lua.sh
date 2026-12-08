#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail

if [[ $# != 2 && $# != 3 ]]; then
  echo 'Usage: build-lua.sh LLVM_MINGW OUTPUT_DIR [LUA_SOURCE_ARCHIVE]' >&2
  exit 2
fi

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
bin=$(realpath "$1")/bin
output=$(realpath -m "$2")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

mapfile -t settings < <(python3 - "$repo/sources.lock.json" <<'PY'
import json
import sys

with open(sys.argv[1]) as lock:
    lua = json.load(lock)['lua']
for key in ('version', 'source_url', 'fallback_url', 'sha256'):
    print(lua[key])
PY
)
version=${settings[0]}
if [[ $# == 3 ]]; then
  archive=$(realpath "$3")
else
  archive="$work/lua-$version.tar.gz"
  curl -fsSL --max-time 120 "${settings[1]}" -o "$archive" ||
    curl -fsSL --max-time 120 "${settings[2]}" -o "$archive"
fi
printf '%s  %s\n' "${settings[3]}" "$archive" | sha256sum --check --status
tar -xf "$archive" -C "$work"
source_dir="$work/lua-$version"
# Use the upstream Makefile's extension point for the Unicode object.
git -C "$source_dir" apply --exclude=meson.build --exclude=src/Makefile \
  "$repo/patches/lua/windows-unicode.patch"

make -C "$source_dir/src" -j "${JOBS:-$(nproc)}" generic \
  CC="$bin/armv7-w64-mingw32-clang" AR="$bin/llvm-ar rcs" RANLIB="$bin/llvm-ranlib" \
  LUA_T=lua.exe LUAC_T=luac.exe MYOBJS=utf8_wrappers.o \
  MYCFLAGS='-std=c99 -mcpu=cortex-a9 -mfpu=vfpv3-d16 -mthumb -D_WIN32_WINNT=0x0603 -DWINVER=0x0603' \
  MYLDFLAGS='-static -Wl,--major-os-version,6,--minor-os-version,3,--major-subsystem-version,6,--minor-subsystem-version,3'

mkdir -p "$output/bin" "$output/include" "$output/lib" "$output/share/lua" "$output/tests"
cp "$source_dir/src/"{lua,luac}.exe "$output/bin/"
cp "$source_dir/src/liblua.a" "$output/lib/"
cp "$source_dir/src/"{lua,lauxlib,lualib,luaconf}.h "$output/include/"
cp "$repo/tests/lua/smoke.lua" "$output/tests/"
cp "$repo/licenses/Lua.txt" "$output/share/lua/LICENSE.txt"
sed -n '1,/^#ifdef _WIN32/{/^#ifdef _WIN32/d;p;}' "$source_dir/src/utf8_wrappers.c" \
  > "$output/share/lua/Unicode-Wrappers.txt"
cp "$bin/../LICENSE.TXT" "$output/share/lua/LLVM.txt"
cp "$bin"/../armv7-w64-mingw32/share/mingw32/COPYING*.txt "$output/share/lua/"

for exe in lua luac; do
  report="$output/share/lua/$exe.pe.txt"
  "$bin/llvm-readobj" --file-headers --coff-imports "$output/bin/$exe.exe" > "$report"
  grep -Fq 'Machine: IMAGE_FILE_MACHINE_ARMNT (0x1C4)' "$report"
done
printf 'Built Lua %s for Windows RT in %s\n' "$version" "$output"
