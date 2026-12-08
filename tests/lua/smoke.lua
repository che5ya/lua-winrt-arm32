-- SPDX-License-Identifier: MIT
assert(_VERSION == "Lua 5.4")
assert((0x1234 ~ 0x4321) == 0x5115)
assert(assert(load("return 6 * 7"))() == 42)

local stem = "lua-winrt-smoke-" .. assert(os.tmpname():match("[^/\\]+$"))
local original, renamed = stem .. "-한글", stem .. "-이름"
local file = assert(io.open(original, "wb"))
assert(file:write("Windows RT 한글\n"))
assert(file:close())
assert(os.rename(original, renamed))
file = assert(io.open(renamed, "rb"))
assert(file:read("*a") == "Windows RT 한글\n")
assert(file:close())
assert(os.remove(renamed))
print("PASS Lua 5.4 and Unicode filename I/O")
