# Lua on RT

Lua and LuaJIT for Windows RT 8.1 ARM32. These builds target the Surface RT desktop with third-party ARM32 applications enabled.

- **Lua 5.4.8** includes `lua.exe`, `luac.exe`, and a static library.
- **LuaJIT 2.1** uses a Windows ARM32 Thumb-2 port with FFI and JIT support. Windows native exception unwinding and the LuaJIT profiler are disabled.

Download the Lua or LuaJIT ZIP for Windows RT. [Latest release](https://github.com/che5ya/lua-winrt-arm32/releases/latest)

## Build

Use an x86-64 Linux host with Git, curl, Python 3, Make, a C compiler, `arm-linux-gnueabihf-gcc`, and `qemu-arm`. The source revisions and checksums are pinned. [Source lock](sources.lock.json)

```sh
toolchain=$(scripts/bootstrap-toolchain.sh)
scripts/build-lua.sh "$toolchain" build/lua

git clone --branch v2.1 https://github.com/LuaJIT/LuaJIT.git build/luajit-source
scripts/build-luajit.sh "$toolchain" build/luajit-source \
  arm-linux-gnueabihf-gcc qemu-arm /usr/arm-linux-gnueabihf build/luajit
```

Each output contains executables in `bin/`, headers and a static library, and Windows smoke tests. The ARM Linux cross compiler and QEMU are used to build and run the LuaJIT VM generator.

On Windows RT, run `bin\lua.exe tests\smoke.lua` from the Lua output folder and `tests\Run-LuaJIT-Validation.cmd` from the LuaJIT output folder.

## Licenses

The port scripts use MIT. Lua, LuaJIT, and imported patches retain their notices. [Port license](LICENSE) · [Lua license](licenses/Lua.txt) · [LuaJIT license](licenses/LuaJIT.txt) · [Thumb-2 notices](licenses/luajit-thumb2/PORT-NOTICE.txt)

## Credits

Lua on RT grew out of porting Pragtical to Windows RT. [Pragtical RT](https://github.com/che5ya/pragtical-rt/tree/upstream/winrt-arm32)

Thanks to the Lua and LuaJIT contributors, Jernej Turnsek for the Thumb-2 backend, and Peter Wu for the Windows Unicode wrappers. [NuttX Thumb-2 work](https://github.com/apache/nuttx-apps/pull/1658)

it was possible with help of ChatGPT 6.2 Sol AI.
