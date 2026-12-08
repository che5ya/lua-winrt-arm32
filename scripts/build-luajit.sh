#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail

if [[ $# != 6 ]]; then
  echo 'Usage: build-luajit.sh LLVM_MINGW LUAJIT_CHECKOUT ARM_LINUX_CC QEMU_ARM ARM_LINUX_SYSROOT OUTPUT_DIR' >&2
  exit 2
fi

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
bin=$(realpath "$1")/bin
checkout=$(realpath "$2")
host_cc=$(command -v "$3")
qemu=$(command -v "$4")
sysroot=$(realpath "$5")
output=$(realpath -m "$6")
revision=$(python3 - "$repo/sources.lock.json" <<'PY'
import json
import sys

with open(sys.argv[1]) as lock:
    print(json.load(lock)['luajit']['revision'])
PY
)

mkdir -p "$output"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
git -C "$checkout" archive "$revision" | tar -xf - -C "$work"
git -C "$checkout" show -s --format=%ct "$revision" > "$work/.relver"
git -C "$work" apply --whitespace=error "$repo/patches/luajit/windows-rt-thumb2.patch"
git -C "$work" apply "$repo/patches/luajit/windows-unicode.patch"

cc -O2 -o "$work/minilua" "$work/src/host/minilua.c" -lm
flags='-mcpu=cortex-a9 -mfpu=vfpv3-d16 -mthumb -D_WIN32_WINNT=0x0603 -DWINVER=0x0603'
link_flags='-static -Wl,--major-os-version,6,--minor-os-version,3,--major-subsystem-version,6,--minor-subsystem-version,3'
make -C "$work/src" -j "${JOBS:-$(nproc)}" \
  CC="$bin/armv7-w64-mingw32-clang $flags" HOST_CC="$host_cc" \
  HOST_LUA="$work/minilua" BUILDVM_X="$qemu -cpu cortex-a9 -L '$sysroot' host/buildvm" \
  TARGET_AR="$bin/llvm-ar rcs" TARGET_STRIP=: TARGET_SYS=Windows BUILDMODE=static \
  XCFLAGS='-DLUAJIT_ARM_THUMB2 -DLUAJIT_NO_UNWIND -DLUAJIT_DISABLE_PROFILE -DLUAJIT_ENABLE_LUA52COMPAT' \
  TARGET_LDFLAGS="$link_flags"

"$bin/armv7-w64-mingw32-clang" $flags -std=c11 -O2 -Wall -Wextra -Werror \
  -shared $link_flags "$repo/tests/luajit/fixture.c" -o "$work/ffi-fixture.dll"

mkdir -p "$output/bin" "$output/include" "$output/lib/pkgconfig" \
  "$output/share/luajit/jit" "$output/tests"
cp "$work/src/luajit.exe" "$output/bin/"
cp "$work/src/libluajit.a" "$output/lib/"
cp "$work/src/"{lua.h,lualib.h,lauxlib.h,luaconf.h,lua.hpp,luajit.h} "$output/include/"
cp "$work/src/jit/"*.lua "$output/share/luajit/jit/"
cp "$work/COPYRIGHT" "$output/share/luajit/LICENSE.txt"
cp -R "$repo/licenses/luajit-thumb2" "$output/share/luajit/"
sed -n '1,/^#ifdef _WIN32/{/^#ifdef _WIN32/d;p;}' "$work/src/utf8_wrappers.c" \
  > "$output/share/luajit/Unicode-Wrappers.txt"
printf '%s\n' "$revision" > "$output/share/luajit/SOURCE.txt"
cp "$work/ffi-fixture.dll" "$repo/tests/luajit/"{vm,ffi,trace}.lua "$output/tests/"
sed 's/$/\r/' "$repo/tests/luajit/Run-LuaJIT-Validation.cmd" > "$output/tests/Run-LuaJIT-Validation.cmd"
cp "$bin/../LICENSE.TXT" "$output/share/luajit/LLVM.txt"
cp "$bin"/../armv7-w64-mingw32/share/mingw32/COPYING*.txt "$output/share/luajit/"
cat > "$output/lib/pkgconfig/luajit.pc" <<'PC'
prefix=${pcfiledir}/../..
libdir=${prefix}/lib
includedir=${prefix}/include

Name: LuaJIT
Description: LuaJIT with a Thumb-2 VM for Windows RT ARM32
Version: 2.1
Libs: -L"${libdir}" -lluajit
Cflags: -I"${includedir}"
PC
python3 - "$output" <<'PY'
from pathlib import Path
import sys

out = Path(sys.argv[1])
pc = str(out / "lib/pkgconfig").replace("\\", "\\\\").replace("'", "\\'")
(out / "meson.ini").write_text("[binaries]\npkg-config = 'pkg-config'\n"
                            f"[properties]\npkg_config_libdir = ['{pc}']\n")
PY
"$bin/llvm-readobj" --file-headers --coff-imports "$output/bin/luajit.exe" > "$output/share/luajit/luajit.pe.txt"
grep -Fq 'Machine: IMAGE_FILE_MACHINE_ARMNT (0x1C4)' "$output/share/luajit/luajit.pe.txt"
printf 'Built LuaJIT for Windows RT in %s\n' "$output"
