-- feat_skinsmod_test.lua - MLT1 (G-SA1 1.0.0-beta1b, lane r1b-modloader; sadc docs/research/gsa1_100_skins.md 6 "MLT1", 3.13.3 with Review 2's RS2.5): the
-- Sonic Adventure DX Mod Loader readers of feat/sh_skinsmod.lua, pure, in Garry's Mod's own LuaJIT (tests/lua_host.c over bin/win64/lua_shared.dll, read only).
-- Every mod here is the test's own, made from numbers and made-up names: no file, name, label, setting or byte of any real mod.
-- What it checks: each of the Mod Loader's INI rules by a case of its own; the data INI (items, kinds, digits, labels, caps); the XML subset (every accepted form,
-- every refusal, every cap exactly and one over); config.ini in the Manager's shape; the manifest; the defaults; 20,000 seeded mutants a reader with no Lua
-- error, each under 10 ms; and RS2.5's crafted interning case for every reader at its caps (values of one length differing only outside LuaJIT's four sampled
-- windows), each under 50 ms. A time is the least of three runs (the owner may be playing while this runs: the builds' governor slows test processes).
--   lua_host tests/feat_skinsmod_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
-- Garry's Mod's own print writes to the engine's console, which lua_host has not (as tests/lua_mock.lua does: through host_write)
function print(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    host_write(table.concat(t, " ") .. "\n")
end
local checks, fails = 0, 0
local function check(ok, f, ...)
    checks = checks + 1
    if not ok then
        fails = fails + 1
        print("FAIL: " .. string.format(f, ...))
    end
    return ok
end
local function info(f, ...) print("  " .. string.format(f, ...)) end
local function timed(ok, f, ...)
    info(f, ...)
    return check(ok, f, ...)
end
print("G-SA1 feat_skinsmod_test, MLT1 (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")

GSA1 = {}
local src = host_read(root .. "/gsa1/feat/sh_skinsmod.lua")
if not check(src ~= nil, "sh_skinsmod.lua is readable") then return false end
local fn, err = host_load(src, "sh_skinsmod.lua")
if not check(fn ~= nil, "sh_skinsmod.lua compiles (%s)", tostring(err)) then return false end
fn()
local M = GSA1.SkinsModRead
check(type(M) == "table" and type(M.Ini) == "function" and type(M.DataIni) == "function" and type(M.Xml) == "function" and type(M.Schema) == "function"
    and type(M.Config) == "function" and type(M.Manifest) == "function" and type(M.ItemsOf) == "function" and type(M.Defaults) == "function"
    and type(M.CAPS) == "table" and GSA1.SkinsMod == nil, "the readers are GSA1.SkinsModRead's; GSA1.SkinsMod (the client's branch, feat/cl_skinsmod.lua) is not made by the pure file")

local rep, fmt, sub, byte, char = string.rep, string.format, string.sub, string.byte, string.char
local function ms_of(f)
    local best = math.huge
    for _ = 1, 3 do
        local t0 = host_clock()
        f()
        best = math.min(best, (host_clock() - t0) * 1000)
    end
    return best
end
-- a string of length L that differs from its siblings only outside LuaJIT 2.1's four sampled windows (bytes 0-3, L-4..L-1, L/2-2..L/2+1, L/4-1..L/4+2)
local function alike(L, k, base)
    local t = {}
    for i = 1, L do t[i] = base or "q" end
    local free = {}
    local function sampled(i)   -- i is 0-based
        if i < 4 or i >= L - 4 then return true end
        local m, q = math.floor(L / 2) - 2, math.floor(L / 4) - 1
        if i >= m and i < m + 4 then return true end
        if i >= q and i < q + 4 then return true end
        return false
    end
    for i = 0, L - 1 do
        if not sampled(i) then free[#free + 1] = i end
    end
    local x = k
    for j = #free, 1, -1 do
        t[free[j] + 1] = char(97 + x % 26)
        x = math.floor(x / 26)
    end
    return table.concat(t)
end
check(#alike(40, 5) == 40 and alike(40, 5) ~= alike(40, 6) and sub(alike(40, 5), 1, 4) == sub(alike(40, 6), 1, 4), "the crafted strings differ only outside the windows")

-- ---- 1. the Mod Loader's INI rules (IniFile.cpp as READ: gsa1_100_skins.md 3.13.3) -------------------------------------------------------------------------
local ALL = { [""] = { names = { "Name", "Flag", "A=B", "Key", "Tab" } }, Sec = { names = { "Key" } }, ["a]b"] = { names = { "Key" } } }
do
    local t = M.Ini("Name=a;b\nKey=x\\;y\n", nil, ALL)
    check(t and t.sections[""].Name == "a" and t.sections[""].Key == "x;y", "an unescaped ; ends the line; \\; is a ;")
    t = M.Ini("Name=one\\ntwo\\rthree\\q\\\\end\\", nil, ALL)
    check(t and t.sections[""].Name == "one\ntwo\rthreeq\\end\\", "\\n is LF, \\r is CR, any other byte itself, a \\ at the very end stays")
    t = M.Ini(" Name = x\nName= y \n", nil, ALL)
    check(t and t.sections[""].Name == " y " and t.other == 1, "nothing trimmed: ' Name ' is another key, the value keeps its spaces")
    t = M.Ini("[Sec]\nKey=1\n[a]b]\nKey=2\n[Sec]c\nKey=3\n[]\nName=root\n", nil, ALL)
    check(t and t.sections.Sec.Key == "3" and t.sections["a]b"].Key == "2" and t.sections[""].Name == "root", "a section runs to the last ], a repeated one merges, [] is the root group")
    t = M.Ini("Flag\nName=1\nName=2\n", nil, ALL)
    check(t and t.sections[""].Flag == "" and t.sections[""].Name == "2", "a line without = is a key with the value \"\"; the last duplicate wins")
    t = M.Ini("A\\=B=c\n", nil, ALL)
    check(t and t.sections[""]["A=B"] == "c", "an escaped = is part of the key")
    t = M.Ini("name=x\nNAME=y\n", nil, ALL)
    check(t and t.sections[""] == nil and #t.near == 2 and t.near[1].key == "Name" and t.near[1].line == 1, "keys are case-sensitive; a key in another case is a near key")
    t = M.Ini("Name=a\rKey=b\r\nTab=c\n\n\nFlag=d", nil, ALL)
    check(t and t.sections[""].Name == "a" and t.sections[""].Key == nil and t.sections[""].Tab == "c" and t.sections[""].Flag == "d" and t.info.lines == 5,
        "lines end at LF (CRLF reads as LF: text mode); a bare CR ends what is read of its line, the rest up to the LF unseen; blank lines are skipped (and counted)")
    -- the Loader's rules as re-READ by r1b-fix-modloader (IniFile.cpp: the processed line decides; r1b-verify-modloader's probes 1-6)
    local mi = M.ModIni("[Config] ; a comment [x]\nIncludeDirCount=1\nIncludeDir0=f\n")
    check(mi and mi.include_count == 1 and mi.includes[0] == "f", "a ; ends a section line too: '[Config] ; ... [x]' is the group Config")
    t = M.Ini("[Con;fig]\nName=n\n", nil, ALL)
    check(t and t.sections[""].Name == "n" and t.other == 1 and t.info.sections == 0, "'[Con;fig]': the ; ends the line before any ]: a key '[Con' in the group it is in, no group")
    t = M.Ini("[Sec\\]]\nKey=1\n[a\\]b]\nKey=2\n", nil, { ["*"] = { names = { "Key" } } })
    check(t and t.sections["Sec]"] and t.sections["Sec]"].Key == "1" and t.sections.Sec == nil and t.sections["a]b"].Key == "2",
        "an escaped ] never ends a section; its name is read with the escapes undone ('[Sec\\]]' is Sec])")
    t = M.Ini("[Config]\nIncludeDir\\1=q\n", nil, { Config = { prefix = "IncludeDir" } })
    check(t and t.sections.Config and t.sections.Config.IncludeDir1 == "q", "a key written with an escape is the key the escapes make (IncludeDir\\1 is IncludeDir1)")
    t = M.Ini("Name=ab\\\nKey=c\nTab=d\\\r\nFlag=a\\\rb\n", nil, ALL)
    check(t and t.sections[""].Name == "ab\n" and t.sections[""].Key == "c" and t.sections[""].Tab == "d\n" and t.sections[""].Flag == "a\rb",
        "a \\ before the line's LF (or CRLF) escapes it: the value ends with an LF; an escaped CR is a CR")
    t = M.Ini("Name=" .. rep("x", 1017) .. "\\\nKey=" .. rep("y", 1017) .. "\\\n", nil, ALL)
    check(t and t.sections[""].Name == rep("x", 1017) .. "\\" and t.sections[""].Key == rep("y", 1017) .. "\n",
        "a \\ as the 1,023rd byte of a line stays a \\ (its LF comes in the Loader's next read); as the 1,022nd it escapes the LF")
    check(M.Int(" 1") == 1 and M.Int("\t2x") == 2 and M.Int("-1") == -1 and M.Int("+3") == 3 and M.Int("007") == 7 and M.Int("") == 0 and M.Int("x1") == 0 and M.Int("- 1") == 0
        and M.Int("4294967297") == 1 and M.Int("2147483648") == -2147483648 and M.Int("9223372036854775807") == -1 and M.Int("9223372036854775808") == 0
        and M.Int("-9223372036854775808") == 0 and M.Int("99999999999999999999") == 0 and M.Int(nil, 5) == 5 and M.Int("00000000000000000000000001") == 1,
        "M.Int is the Loader's getInt: std::stoll (white space, a sign, the digits; none or out of range: the default), then an int's low 32 bits")
    mi = M.ModIni("[Config]\r\nIncludeDirCount= 1\r\nIncludeDir0=f\r\nIncludeDir1=g\r\n")
    check(mi and mi.include_count == 1 and mi.includes[0] == "f" and mi.includes[1] == nil, "'IncludeDirCount= 1' is 1, as the Loader reads it")
    mi = M.ModIni("[Config]\r\nIncludeDirCount=-2\r\nIncludeDir0=f\r\n")
    check(mi and mi.include_count == -2 and next(mi.includes) == nil, "a negative IncludeDirCount reads no folder")
    t = M.Ini("\239\187\191Name=bom\n", nil, ALL)
    check(t and t.info.bom and t.sections[""].Name == "bom", "a UTF-8 byte-order mark at the start is skipped and noted")
    t = M.Ini("Name=" .. rep("x", 1018) .. "\nKey=" .. rep("y", 1020) .. "\nTab=z\n", nil, ALL)
    check(t and #t.sections[""].Name == 1018 and t.sections[""].Key == nil and t.sections[""].Tab == "z" and t.info.long == 1 and t.info.long_first == 2,
        "a 1,023-byte line is read, a 1,024-byte line skipped whole and noted")
    t = M.Ini(";comment\n=value\n[Sec\nKey=k\n", nil, ALL)
    check(t and t.sections[""].Key == "k" and t.other == 1, "a ; line is a comment; an empty key is ignored; [ without ] is a key line")
    check(M.Bool("True") and M.Bool("TRUE") and M.Bool("true") and not M.Bool("1") and not M.Bool("yes") and not M.Bool(" true") and not M.Bool(nil),
        "a bool is true only for true in any case")
    -- caps exactly and one over
    local caps = M.CAPS.modini
    check(M.Ini(rep("\n", caps.lines - 1) .. "Name=x", nil, ALL) ~= nil and M.Ini(rep("\n", caps.lines) .. "Name=x", nil, ALL) == nil, "mod.ini: %d lines read, one more refused", caps.lines)
    local big = "Name=" .. rep("x", 1000) .. "\n"
    local s64 = rep(big, math.floor(caps.bytes / #big))
    s64 = s64 .. rep("\n", caps.bytes - #s64)
    check(#s64 == caps.bytes and M.Ini(s64, nil, ALL) ~= nil and M.Ini(s64 .. "\n", nil, ALL) == nil, "mod.ini: %d bytes read, one more refused", caps.bytes)
    check(M.Ini(rep("[S]\n", caps.sections), nil, ALL) ~= nil and M.Ini(rep("[S]\n", caps.sections + 1), nil, ALL) == nil, "mod.ini: %d sections read, one more refused", caps.sections)
    check(M.Ini(rep("k=v\n", caps.keys), nil, ALL) ~= nil and M.Ini(rep("k=v\n", caps.keys + 1), nil, ALL) == nil, "mod.ini: %d keys read, one more refused", caps.keys)
    check(select(2, M.Ini(42, nil, ALL)) == "not text", "not a string: refused with its reason")
end

-- ---- 2. mod.ini (3.13.2) --------------------------------------------------------------------------------------------------------------------------------------
do
    local mi = M.ModIni("Name=Made Up Skin\r\nAuthor=Somebody\r\nVersion=2\r\nDescription=words\r\nModID=x.y\r\nCHRMODELSData=data/chr.ini\r\nDLLFile=Prog.dll\r\n"
        .. "GameBananaItemId=1\r\nEXEData=exe.ini\r\nADV00MODELSData=a.ini\r\n[Config]\r\nIncludeDirCount=2\r\nIncludeDir0=inc_a\r\nIncludeDir1=inc_b\r\nIncludeDir01=no\r\n"
        .. "[ReplaceFiles]\r\nsystem\\\\BODYPICS.PVM=textures/bp.pvm\r\nsystem\\NOTREAD.PVM=y.pvm\r\nsystem/other.bin=x.bin\r\n[SwapFiles]\r\nSYSTEM/HUDPICS.prs=h.prs\r\n[IgnoreFiles]\r\nx=y\r\n"
        .. "[CharacterWelds]\r\nSonic=w.ini\r\n")
    check(mi and mi.name == "Made Up Skin" and mi.author == "Somebody" and mi.chrmodels == "data/chr.ini" and mi.dll == "Prog.dll" and mi.modid == "x.y",
        "mod.ini: the root keys G-SA1 reads")
    check(mi and mi.read == 7 and mi.keys == 10 and mi.unused == 3 and mi.pc_data == 2, "mod.ini: 10 root keys, 7 read, 3 not used, 2 of the PC game's data (%s, %s, %s, %s)",
        tostring(mi and mi.read), tostring(mi and mi.keys), tostring(mi and mi.unused), tostring(mi and mi.pc_data))
    check(mi and mi.include_count == 2 and mi.includes[0] == "inc_a" and mi.includes[1] == "inc_b", "mod.ini: [Config]'s IncludeDirCount and IncludeDir<N> (IncludeDir01 is not IncludeDir1)")
    check(mi and #mi.pairs == 2 and mi.pairs[1].archive == "BODYPICS" and mi.pairs[1].ext == "pvm" and mi.pairs[1].value == "textures/bp.pvm"
        and mi.pairs[2].group == "SwapFiles" and mi.pairs[2].archive == "HUDPICS" and mi.pairs[2].ext == "prs", "mod.ini: ReplaceFiles / SwapFiles pairs naming system/<archive>.pvm|prs, either slash (a backslash written \\\\ as the Loader reads it), any case")
    check(mi and mi.groups.IgnoreFiles == 1 and mi.groups.CharacterWelds == 1, "mod.ini: IgnoreFiles and CharacterWelds counted, not read")
    local mi2 = M.ModIni("name=lower\r\nNAME=upper\r\n")
    check(mi2 and mi2.name == nil and #mi2.notes == 2 and string.find(mi2.notes[1], "line 1: the key Name in another case", 1, true) and not string.find(mi2.notes[1], "lower", 1, true),
        "mod.ini: a near key is noted by its line and the known key's name, never its value")
    local mi3 = M.ModIni("[Config]\r\nIncludeDirCount=40\r\n")
    check(mi3 and mi3.include_count == 40 and #mi3.notes == 1, "mod.ini: more include folders than 16: the first 16 read, noted")
end

-- ---- 3. the data INI (3.13.3) --------------------------------------------------------------------------------------------------------------------------------
local function data_ini(items, extra_exports, files)
    local t = { "name=CHRMODELS_orig", "game=SADX", "[Exports]", "___SONIC_OBJECTS=modelarray", "___SONIC_ACTIONS=actionarray", "___SONIC_MODELS=modelsarray",
                "___SONIC_MOTIONS=motionarray", "___MILES_OBJECTS=basicdxmodelarray", "___E102_ACTIONS=actionarray", "OTHERSHAPE=modelarray",
                "___KNUCKLES_OBJECTS=chunkmodelarray", "___SONIC_ONE=model" }
    for _, x in ipairs(extra_exports or {}) do t[#t + 1] = x end
    t[#t + 1] = "[Files]"
    for _, f in ipairs(files or { "models/b.sa1mdl=basicdxmodel|b", "models/a.sa1mdl=model", "anim/r.saanim=animation" }) do t[#t + 1] = f end
    for _, it in ipairs(items) do t[#t + 1] = it end
    return table.concat(t, "\r\n") .. "\r\n"
end
do
    local text = data_ini({ "[Item3]", "Export=___SONIC_OBJECTS", "Index=7", "Label=lb",
        "[Item0]", "Export=___SONIC_ACTIONS", "Index=21", "Label=la", "Field=object",
        "[Item9998]", "Export=___SONIC_MODELS", "Index=65535", "Label=lc",
        "[Item9999]", "Export=___SONIC_OBJECTS", "Index=1", "Label=ld",
        "[Item01]", "Export=___SONIC_OBJECTS", "Index=1", "Label=le",
        "[item5]", "Export=___SONIC_OBJECTS", "Index=1", "Label=lf",
        "[Item5]", "Export=___SONIC_ACTIONS", "Index=1", "Label=lg", "Field=motion",
        "[Item6]", "Export=___SONIC_MOTIONS", "Index=0", "Label=lh",
        "[Item7]", "Export=___SONIC_ACTIONS", "Index=1", "Label=li", "Field=other",
        "[Item8]", "Export=___SONIC_OBJECTS", "Index=65536", "Label=lj",
        "[Item9]", "Export=___SONIC_OBJECTS", "Index=123456", "Label=lk",
        "[Item10]", "Export=___SONIC_OBJECTS", "Index=-1", "Label=ll",
        "[Item11]", "Export=___SONIC_OBJECTS", "Index=1a", "Label=lm",
        "[Item12]", "Export=___SONIC_OBJECTS", "Index=2", "Label=" .. rep("L", 255),
        "[Item13]", "Export=___SONIC_OBJECTS", "Index=2", "Label=" .. rep("L", 256),
        "[Item14]", "Export=___SONIC_OBJECTS", "Index=2", "Label=a\1b",
        "[Item15]", "Export=___SONIC_OBJECTS", "Index=2", "Label=a\\b",
        "[Item16]", "Export=___MILES_OBJECTS", "Index=4", "Label=ln",
        "[Item17]", "Export=___E102_ACTIONS", "Index=4", "Label=lo", "Field=object",
        "[Item18]", "Export=OTHERSHAPE", "Index=4", "Label=lp",
        "[Item19]", "Export=___KNUCKLES_OBJECTS", "Index=4", "Label=lq",
        "[Item20]", "Export=___NOBODY_OBJECTS", "Index=4", "Label=lr",
        "[Item21]", "Export=___SONIC_ONE", "Index=4", "Label=ls",
        "[Item22]", "Export=___SONIC_OBJECTS", "Index=4", "Label=lt", "Label=lu",
        "[Item1]", "Export=___SONIC_OBJECTS", "Index=0", "Label=lz" })
    local d, why = M.DataIni(text)
    check(d ~= nil, "a made data INI reads (%s)", tostring(why))
    if d then
        local function lab(it) return sub(d.text, it.at, it.at + it.len - 1) end
        local order = {}
        for _, it in ipairs(d.items) do order[#order + 1] = it.n end
        check(table.concat(order, ",") == "0,1,3,12,16,17,19,22,9998", "items in ascending Item order, gaps skipped; Item9999, Item01 and item5 are no items (%s)", table.concat(order, ","))
        check(d.items[1].kind == "action" and d.items[1].index == 21 and lab(d.items[1]) == "la" and d.items[3].kind == "object" and lab(d.items[3]) == "lb"
            and d.items[9].kind == "attach" and d.items[9].index == 65535, "kinds: actionarray with Field=object an action, modelarray an object, modelsarray an attach")
        check(lab(d.items[4]) == rep("L", 255) and d.items[4].len == 255, "a 255-byte label is read, as its place in the text")
        check(d.items[5].char == "tails" and d.items[6].char == "gamma" and d.items[7].char == "knuckles" and d.items[7].kind == "object", "___MILES_ is Tails, ___E102_ Gamma; chunkmodelarray an object")
        check(lab(d.items[8]) == "lu", "the last duplicate key wins in an item")
        check(d.count.motion == 2 and d.count.by_char.sonic.motion == 2, "motions (actionarray Field=motion, motionarray) are counted, not used")
        check(d.count.not_understood == 11 and d.count.items == 22, "not understood: Field other, index 65536 / 6 digits / -1 / 1a, labels of 256 bytes, a control byte or an escape, another shape, an unknown export, another kind (%d of %d)",
            d.count.not_understood, d.count.items)
        check(#d.files == 3 and d.files[1].path == "models/b.sa1mdl" and d.files[1].type == "basicdxmodel" and d.files[1].model and d.files[2].type == "model" and d.files[2].model
            and d.files[3].type == "animation" and not d.files[3].model, "[Files] keeps its line order; the type is the value up to its first |")
        local items, c = M.ItemsOf(d, "sonic")
        check(items.text == d.text and #items == 6 and c.object == 4 and c.action == 1 and c.attach == 1 and c.motion == 2 and c.other_chars == 3, "ItemsOf: Sonic's items for the desc, the other characters counted (%d, %d)", #items, c.other_chars)
        check(items[1].kind == "action" and items[1].index == 21 and sub(items.text, items[1].at, items[1].at + items[1].len - 1) == "la" and items[1].label == nil,
            "ItemsOf: each label handed as its place in the text, never as a string")
        local ti = M.ItemsOf(d, "tails")
        check(#ti == 1 and ti[1].kind == "object", "ItemsOf: Tails' item for a skin of Tails")
    end
    check(M.DataIni(data_ini({}):gsub("game=SADX", "game=SA2B")) == nil and select(2, M.DataIni((data_ini({}):gsub("game=SADX", "game=sa2")))) ~= nil,
        "a data INI whose game= is SA2 or SA2B is refused: a mod for another game")
    check(M.DataIni("name=x\r\n[Files]\r\na=model\r\n") == nil and M.DataIni("[Exports]\r\n") == nil, "a data INI needs both [Exports] and [Files]")
    local dn = M.DataIni((data_ini({}):gsub("CHRMODELS_orig", "OTHERDLL")))
    check(dn and #dn.notes == 1, "a name= other than CHRMODELS is noted")
    -- caps exactly and one over
    local caps = M.CAPS.data
    local function n_items(k)
        local t = {}
        for i = 0, k - 1 do t[#t + 1] = "[Item" .. i .. "]\r\nExport=___SONIC_OBJECTS\r\nIndex=1\r\nLabel=l" .. i end
        return data_ini(t)
    end
    local d4096 = M.DataIni(n_items(caps.items))
    check(d4096 and #d4096.items == caps.items and M.DataIni(n_items(caps.items + 1)) == nil, "%d items read, one more refuses the data INI", caps.items)
    local ex = {}
    for i = 1, caps.exports - 9 do ex[#ex + 1] = "___SONIC_X" .. i .. "=modelarray" end
    check(M.DataIni(data_ini({}, ex)) ~= nil, "%d exports read", caps.exports)
    ex[#ex + 1] = "___SONIC_XX=modelarray"
    check(M.DataIni(data_ini({}, ex)) == nil, "one export more refuses the data INI")
    local fl = {}
    for i = 1, caps.files do fl[#fl + 1] = "m/f" .. i .. ".sa1mdl=model" end
    check(M.DataIni(data_ini({}, nil, fl)) ~= nil, "%d [Files] entries read", caps.files)
    fl[#fl + 1] = "m/f0.sa1mdl=model"
    check(M.DataIni(data_ini({}, nil, fl)) == nil, "one [Files] entry more refuses it")
    local dl = M.DataIni(data_ini({}, nil, { rep("p", caps.path + 1) .. "=model", "ok.sa1mdl=model" }))
    check(dl and dl.files[1].bad and dl.files[2].path == "ok.sa1mdl", "a [Files] path over %d bytes is that entry's refusal, the others read", caps.path)
    check(M.DataIni(rep("x", caps.bytes + 1)) == nil, "a data INI over %d bytes is refused", caps.bytes)
end

-- ---- 4. the XML subset (3.13.3) -----------------------------------------------------------------------------------------------------------------------------
do
    local x = M.Xml("\239\187\191<?xml version='1.0' encoding=\"utf-8\"?>\n<!-- a -->\n<p:Root xmlns:p=\"u\" xmlns=\"v\" a = \"1\" p:b='2'>\n  <Kid c=\"&lt;&gt;&amp;&quot;&apos;\">t&#65;&#x42;&#x20AC;</Kid><Kid/>\n</p:Root>\n<!-- after -->\n")
    check(x and x.name == "Root" and x.attrs.a == "1" and x.attrs.b == "2" and x.attrs.xmlns == nil and #x.kids == 2, "XML: BOM, declaration, comments, namespace prefixes (the local name), spaces round =, both quotes")
    check(x and x.kids[1].attrs.c == "<>&\"'" and x.kids[1].text == "tAB\226\130\172", "XML: the five entities and numeric references (decoded to UTF-8)")
    local refused = {
        { "<!DOCTYPE r [<!ENTITY e 'x'>]><r/>", "DOCTYPE" }, { "<r><!ENTITY e 'x'></r>", "ENTITY" }, { "<r><![CDATA[x]]></r>", "CDATA" },
        { "<r><!other></r>", "<!" }, { "<r><?pi x?></r>", "<?" }, { "<r>&nbsp;</r>", "entity" }, { "<r>&#xD800;</r>", "entity" }, { "<r>&#0;</r>", "entity" }, { "<r>&amp</r>", "entity" },
        { "<r a=1/>", "unquoted" }, { "<r a='1' a='2'/>", "repeated" }, { "<r p:a='1' q:a='2'/>", "repeated" }, { "<r><a></b></r>", "match" },
        { "<r><a></r>", "match" }, { "<r>", "never closed" }, { "<r/><s/>", "two root" }, { "x<r/>", "outside" }, { "<r/>x", "outside" },
        { "<r a='<'/>", "<" }, { "<r a='1'b='2'/>", "separated" }, { "<r a/>", "=" }, { "<r><!-- open", "comment" }, { "", "no root" },
        { "<r", "end of the file" }, { "<1r/>", "starts no element" },
    }
    for _, rf in ipairs(refused) do
        local t, why = M.Xml(rf[1])
        check(t == nil and type(why) == "string" and string.find(why, rf[2], 1, true) ~= nil, "XML refused: %s -> %s", rf[1], tostring(why))
    end
    local caps = M.CAPS.xml
    local function nest(k) return rep("<a>", k) .. rep("</a>", k) end
    check(M.Xml(nest(caps.depth)) ~= nil and M.Xml(nest(caps.depth + 1)) == nil, "XML: depth %d read, one more refused", caps.depth)
    check(M.Xml("<r>" .. rep("<a/>", caps.elements - 1) .. "</r>") ~= nil and M.Xml("<r>" .. rep("<a/>", caps.elements) .. "</r>") == nil, "XML: %d elements read, one more refused", caps.elements)
    local function attrs(k)
        local t = {}
        for i = 1, k do t[#t + 1] = "a" .. i .. "='v'" end
        return "<r " .. table.concat(t, " ") .. "/>"
    end
    check(M.Xml(attrs(caps.attrs)) ~= nil and M.Xml(attrs(caps.attrs + 1)) == nil, "XML: %d attributes read, one more refused", caps.attrs)
    check(M.Xml("<" .. rep("n", caps.name) .. "/>") ~= nil and M.Xml("<" .. rep("n", caps.name + 1) .. "/>") == nil, "XML: a name of %d bytes read, one more refused", caps.name)
    check(M.Xml("<r a='" .. rep("v", caps.value) .. "'/>") ~= nil and M.Xml("<r a='" .. rep("v", caps.value + 1) .. "'/>") == nil, "XML: a value of %d bytes read, one more refused", caps.value)
    check(M.Xml("<r a='" .. rep("&amp;", caps.value) .. "'/>") ~= nil and M.Xml("<r a='" .. rep("&amp;", caps.value + 1) .. "'/>") == nil, "XML: the cap counts the decoded value")
    check(M.Xml("<r>" .. rep("t", caps.text) .. "</r>") ~= nil and M.Xml("<r>" .. rep("t", caps.text + 1) .. "</r>") == nil, "XML: text of %d bytes read, one more refused", caps.text)
    check(M.Xml("<r>" .. rep("t", 600) .. "<a/>" .. rep("t", 425) .. "</r>") == nil, "XML: the text cap counts all of an element's text")
    local pad = "<r>" .. rep(" ", caps.bytes - 7) .. "</r>"
    check(#pad == caps.bytes and M.Xml(pad) ~= nil and M.Xml(pad .. " ") == nil, "XML: %d bytes read, one more refused", caps.bytes)
    -- the schema
    local function schema(nprops, nenums, nmembers)
        local t = { "<ConfigSchema><Groups><Group name='G' display='Group'>" }
        for i = 1, nprops do t[#t + 1] = "<Property name='P" .. i .. "' display='D" .. i .. "' type='bool' defaultvalue='False'><HelpText>h" .. i .. "</HelpText></Property>" end
        t[#t + 1] = "</Group></Groups><Enums>"
        for i = 1, nenums do
            t[#t + 1] = "<Enum name='E" .. i .. "'>"
            for j = 1, (i == 1 and nmembers or 1) do t[#t + 1] = "<EnumMember name='M" .. j .. "'/>" end
            t[#t + 1] = "</Enum>"
        end
        t[#t + 1] = "</Enums></ConfigSchema>"
        return table.concat(t)
    end
    local sc = M.Schema(schema(4, 2, 3))
    check(sc and #sc.props == 4 and sc.props[2].name == "P2" and sc.props[2].display == "D2" and sc.props[2].help == "h2" and sc.props[2].group == "G"
        and #sc.enums.E1 == 3 and sc.nenums == 2, "the schema: groups, settings with display, type, default and help, enums with members")
    check(M.Schema(schema(caps.settings, 1, 1)) ~= nil and M.Schema(schema(caps.settings + 1, 1, 1)) == nil, "the schema: %d settings read, one more refused", caps.settings)
    check(M.Schema(schema(1, caps.enums, 1)) ~= nil and M.Schema(schema(1, caps.enums + 1, 1)) == nil, "the schema: %d enums read, one more refused", caps.enums)
    check(M.Schema(schema(1, 1, caps.members)) ~= nil and M.Schema(schema(1, 1, caps.members + 1)) == nil, "the schema: %d members of an enum read, one more refused", caps.members)
    check(M.Schema("<Other/>") == nil, "the schema: its root must be ConfigSchema")
end

-- ---- 5. config.ini in the Manager's shape (3.13.2, 3.13.7) -------------------------------------------------------------------------------------------------
do
    local sc = M.Schema("<ConfigSchema><Groups><Group name='General'><Property name='Switch' type='bool' defaultvalue='True'/><Property name='Pick' type='Kinds' defaultvalue='One'/>"
        .. "<Property name='Count' type='int' defaultvalue='3' minvalue='1' maxvalue='9'/><Property name='IncludeDir0' type='Dirs' defaultvalue='dir_a'/></Group>"
        .. "<Group name='Other'><Property name='Pick' type='Kinds' defaultvalue='Two'/></Group></Groups>"
        .. "<Enums><Enum name='Kinds'><EnumMember name='One'/><EnumMember name='Two'/></Enum><Enum name='Dirs'><EnumMember name='dir_a'/><EnumMember name='dir_b'/></Enum></Enums></ConfigSchema>")
    check(sc and #sc.props == 5, "a schema with an include setting")
    local cf = M.Config(sc, nil)
    check(cf and cf.values[1].value == true and cf.values[1].from == "default" and cf.values[2].value == "One" and cf.values[3].value == 3 and cf.values[4].value == "dir_a",
        "no config.ini: every setting at the schema's default")
    cf = M.Config(sc, "[General]\r\nSwitch=False\r\nPick=Two\r\nCount=12\r\nIncludeDir0=dir_b\r\n[Other]\r\nPick=Three\r\nIncludeDir0=dir_c\r\n")
    check(cf and cf.values[1].value == false and cf.values[1].from == "config" and cf.values[2].value == "Two" and cf.values[3].value == 3 and cf.values[3].from == "default"
        and cf.values[5].value == "Two" and cf.values[5].from == "default" and #cf.notes == 2, "config.ini: a bool as False, an enum by its member's name; out of range or unknown: the default, noted")
    check(cf and cf.includes[0] == "dir_b", "config.ini: IncludeDir<N> from the first group that holds it (the Loader's rule)")
    cf = M.Config(sc, "\239\187\191[General]\r\nSwitch=False\r\nPick=" .. rep("q", 1100) .. "\r\nswitch=True\r\n")
    local nb = cf and table.concat(cf.notes, "|") or ""
    check(cf and #cf.notes == 2 and string.find(nb, "byte-order mark", 1, true) and string.find(nb, "1 lines over 1023 bytes", 1, true) and not string.find(nb, "witch", 1, true),
        "config.ini: a BOM and a line over 1,023 bytes noted; a setting's name in another case is not (it is the mod's own word: RS2.10) (%s)", nb)
    check(M.IncludeNumber("includedir3") == 3 and M.IncludeNumber("IncludeDir0") == 0 and M.IncludeNumber("IncludeDirX") == nil and M.IncludeNumber("Include") == nil,
        "a setting named IncludeDir<N> in any case")
end

-- ---- 6. mod.manifest (3.13.7) ----------------------------------------------------------------------------------------------------------------------------------
do
    local h = rep("ab", 32)
    local text = "models\\Body.sa1mdl\t100\t" .. string.upper(h) .. "\r\n" .. "data/chr.ini\t5\t" .. h .. "\n" .. "no tabs here\r\n" .. "a\t12345678901\t" .. h .. "\r\n"
        .. "b\t1\t" .. sub(h, 2) .. "\r\n" .. "../up\t1\t" .. h .. "\r\n" .. "C:/abs\t1\t" .. h .. "\r\n" .. "/root\t1\t" .. h .. "\r\n" .. "a/./b\t1\t" .. h .. "\r\n"
        .. "w*ld\t1\t" .. h .. "\r\n" .. "Prog.dll\t35\t" .. h .. "\r\n"
    local man = M.Manifest(text)
    check(man and man.n == 3 and man.bad == 8 and man.bad_first == 3, "the manifest: 3 good lines, 8 bad (no tabs, an 11-digit size, 63 hex digits, .., a drive, a leading /, a . part, a wildcard)")
    local l1 = man and M.ManifestFind(man, "MODELS/body.SA1MDL")
    check(l1 and l1.size == 100 and M.ManifestSha(man, l1) == h and M.ManifestPath(man, l1) == "models/Body.sa1mdl", "the manifest: found with either slash and any case; its hash in lower case")
    check(man and M.ManifestFind(man, "data\\chr.ini") and not M.ManifestFind(man, "data/chr.in") and not M.ManifestFind(man, "no tabs here"), "the manifest: only whole paths are found")
    local caps = M.CAPS.manifest
    local one = "f\t1\t" .. h .. "\n"
    local per = math.floor(caps.bytes / #one)
    check(M.Manifest(rep(one, math.min(per, caps.lines))) ~= nil, "the manifest: %d lines read", math.min(per, caps.lines))
    local short = "f\t1\t" .. h .. "\n"
    check(M.Manifest(rep("\n", 10) .. rep(short, 1)) ~= nil and select(2, M.Manifest(rep("x\n", caps.lines + 1))) ~= nil, "the manifest: more than %d lines refused", caps.lines)
    check(M.Manifest(rep("x", caps.bytes + 1)) == nil, "the manifest: more than %d bytes refused", caps.bytes)
end

-- ---- 7. the defaults (3.13.6, the owner's answer 41) ---------------------------------------------------------------------------------------------------------
do
    local mi = M.ModIni("Name=Made\1Up\r\nAuthor=Some One\r\n")
    local fm, about = M.Defaults(mi, { base = "sonic", folder = "Made Up" })
    check(fm.skin_for == "sonic" and fm.char_name == "MadeUp" and fm.char_nameplate == "BY Some One" and fm.auto_generate_name == true and fm.upgrade_model_compatibility == "auto"
        and fm.use_life_icon == true and fm.voice == nil and fm.glow_color == nil and fm.trail_color == nil and fm.char_color == nil,
        "the defaults: the name without control bytes, the plate BY and the author, the game's colours and Sonic's voice")
    check(about.name_from == "mod" and about.plate_from == "author" and about.name_bytes == 6 and about.author_bytes == 8, "the defaults: what the log says (byte counts only)")
    local fn2 = M.Defaults(mi, { base = "sonic", folder = "Made Up", plate = "name" })
    check(fn2.char_nameplate == nil, "answer 41's switch: no plate from the mod (I.Merge then gives the skin's own name)")
    local fe = M.Defaults(M.ModIni("Author=x\r\n"), { base = "sonic", folder = "Folder Name" })
    check(fe.char_name == "Folder Name" and fe.char_nameplate == "BY x", "no Name: the folder's name")
    local fa = M.Defaults(M.ModIni("Name=N\r\n"), { base = "sonic", folder = "F" })
    check(fa.char_nameplate == nil and fa.char_name == "N", "no Author: no plate from the mod (I.Merge then gives the name)")
    local cut = M.Clean(rep("a", 63) .. "\226\130\172", 64)
    check(cut == rep("a", 63), "a name is cut at 64 bytes, never inside a UTF-8 character")
end

-- ---- 8. the self-test (self-check line 1) ------------------------------------------------------------------------------------------------------------------
do
    local ok, c, words = M.SelfTest()
    check(ok and c.modini_keys == 5 and c.data_items == 3 and c.schema_settings == 2 and c.manifest_lines == 2 and c.errors == 0, "the self-test on G-SA1's own samples: %s", words)
    info("self-test: %s", words)
end

-- ---- 9. 20,000 seeded mutants a reader: no Lua error, each under 10 ms --------------------------------------------------------------------------------------
local rng = 12345
local function rand(n)
    rng = (rng * 48271) % 2147483647
    return rng % n
end
local SPECIAL = { "<", ">", "&", ";", "=", "[", "]", "\\", "\r", "\n", "\t", "\"", "'", "/", "!", "?", "\0", "#", "-" }
local function mutate(s)
    local k = rand(6)
    local n = #s
    if n == 0 then return SPECIAL[rand(#SPECIAL) + 1] end
    local p = rand(n) + 1
    if k == 0 then return sub(s, 1, p - 1) .. char(rand(256)) .. sub(s, p + 1)
    elseif k == 1 then return sub(s, 1, p - 1) .. SPECIAL[rand(#SPECIAL) + 1] .. sub(s, p)
    elseif k == 2 then return sub(s, 1, p - 1)
    elseif k == 3 then local q = math.min(n, p + rand(40)) return sub(s, 1, q) .. sub(s, p, q) .. sub(s, q + 1)
    elseif k == 4 then local q = math.min(n, p + rand(20)) return sub(s, 1, p - 1) .. sub(s, q + 1)
    else return sub(s, 1, p - 1) .. char(rand(256)) .. char(rand(256)) .. sub(s, p) end
end
local SEEDS = {
    { "mod.ini", function(s) return M.ModIni(s) end, { M.SAMPLES.modini, "Name=A\r\nAuthor=B\r\nCHRMODELSData=d.ini\r\nDLLFile=p.dll\r\n[Config]\r\nIncludeDirCount=1\r\nIncludeDir0=x\r\n[ReplaceFiles]\r\nsystem\\S.PVM=t.pvm\r\n" } },
    { "data INI", function(s) return M.DataIni(s) end, { M.SAMPLES.data, data_ini({ "[Item0]", "Export=___SONIC_OBJECTS", "Index=0", "Label=aa", "[Item4]", "Export=___SONIC_ACTIONS", "Index=2", "Label=bb", "Field=object" }) } },
    { "configschema", function(s) local sc = M.Schema(s) if sc then M.Config(sc, "[General]\r\nOneSwitch=False\r\n") end return sc end, { M.SAMPLES.schema } },
    { "config.ini", function(s) return M.Config(M.Schema(M.SAMPLES.schema), s) end, { "[General]\r\nOneSwitch=False\r\nOneList=Second\r\nIncludeDir0=x\r\n" } },
    { "mod.manifest", function(s) local m = M.Manifest(s) if m then M.ManifestFind(m, "models/qq.sa1mdl") end return m end, { M.SAMPLES.manifest } },
}
for _, sd in ipairs(SEEDS) do
    local name, reader, seeds = sd[1], sd[2], sd[3]
    local errors, slow, slowest, first_err, refused = 0, 0, 0, nil, 0
    local slow_input
    for i = 1, 20000 do
        local s = seeds[(i % #seeds) + 1]
        for _ = 1, 1 + rand(4) do s = mutate(s) end
        local t0 = host_clock()
        local ok, r = pcall(reader, s)
        local ms = (host_clock() - t0) * 1000
        if not ok then
            errors = errors + 1
            first_err = first_err or tostring(r)
        elseif r == nil then
            refused = refused + 1
        end
        if ms > slowest then slowest, slow_input = ms, s end
    end
    if slowest >= 10 then
        slowest = ms_of(function() pcall(reader, slow_input) end)
        if slowest >= 10 then slow = slow + 1 end
    end
    check(errors == 0, "%s: 20,000 mutants, no Lua error (%d; first: %s)", name, errors, tostring(first_err))
    check(slow == 0, "%s: every mutant under 10 ms (the slowest %.3f ms)", name, slowest)
    info("%s: 20,000 mutants, %d refused, the slowest %.3f ms", name, refused, slowest)
end

-- ---- 10. RS2.5: the crafted interning case for every reader at its caps, each under 50 ms --------------------------------------------------------------------
do
    -- mod.ini: 1,000 lines of Name= with values of one length alike outside the windows (the last wins: one string), and 1,000 unknown keys alike the same way
    local t = {}
    for i = 1, 1000 do t[#t + 1] = "Name=" .. alike(58, i) end
    local text = table.concat(t, "\n")
    local r
    local ms = ms_of(function() r = M.ModIni(text) end)
    timed(r and r.name == alike(58, 1000) and ms < 50, "crafted mod.ini (1,000 Name= values alike, %d bytes): read in %.2f ms", #text, ms)
    t = {}
    for i = 1, 1000 do t[#t + 1] = alike(40, i) .. "=" .. alike(17, i) end
    text = table.concat(t, "\n")
    ms = ms_of(function() r = M.ModIni(text) end)
    timed(r and r.unused == 1000 and ms < 50, "crafted mod.ini (1,000 unknown keys alike, %d bytes): read in %.2f ms", #text, ms)
    -- config.ini: 1,000 values of a setting alike, in one group
    local sc = M.Schema("<ConfigSchema><Groups><Group name='G'><Property name='P' type='string' defaultvalue='x'/></Group></Groups></ConfigSchema>")
    t = { "[G]" }
    for i = 1, 999 do t[#t + 1] = "P=" .. alike(60, i) end
    text = table.concat(t, "\n")
    ms = ms_of(function() r = M.Config(sc, text) end)
    timed(r and r.values[1].value == alike(60, 999) and ms < 50, "crafted config.ini (999 values alike, %d bytes): read in %.2f ms", #text, ms)
    -- the data INI at its caps: 4,096 items whose labels are alike (never strings), 256 exports and 64 files of one length alike, 512 export lines
    local ex = {}
    for i = 1, 247 do ex[#ex + 1] = "___SONIC_" .. alike(40, i) .. "=modelarray" end
    for i = 1, 247 do ex[#ex + 1] = "___SONIC_" .. alike(40, i) .. "=actionarray" end
    local fl = {}
    for i = 1, 64 do fl[#fl + 1] = "m/" .. alike(100, i) .. "=basicdxmodel|" .. alike(20, i) end
    local items = {}
    for i = 0, 4095 do items[#items + 1] = "[Item" .. i .. "]\r\nExport=___SONIC_" .. alike(40, (i % 247) + 1) .. "\r\nIndex=" .. (i % 10) .. "\r\nLabel=" .. alike(16, i) .. "\r\nField=object" end
    text = data_ini(items, ex, fl)
    local d
    ms = ms_of(function() d = M.DataIni(text) end)
    timed(#text <= M.CAPS.data.bytes and d and #d.items == 4096 and d.nexports == 256 and #d.files == 64 and ms < 50,
        "crafted data INI (4,096 items, labels, exports and files alike, %d bytes): read in %.2f ms", #text, ms)
    -- the XML at its long-string cap: 2,048 values of 13 bytes alike, then one more refused
    local function xml_values(k)
        local tt = { "<ConfigSchema>" }
        local left = k
        while left > 0 do
            local a = {}
            for j = 1, math.min(16, left) do a[#a + 1] = "v" .. j .. "='" .. alike(20, left - j) .. "'" end
            left = left - #a
            tt[#tt + 1] = "<e " .. table.concat(a, " ") .. "/>"
        end
        tt[#tt + 1] = "</ConfigSchema>"
        return table.concat(tt)
    end
    local x2048 = xml_values(2048)           -- ConfigSchema is 12 bytes: not one of the long strings
    local x
    ms = ms_of(function() x = M.Xml(x2048) end)
    timed(#x2048 <= M.CAPS.xml.bytes and x ~= nil and ms < 50, "crafted XML (2,048 values of 20 bytes alike, %d bytes): read in %.2f ms", #x2048, ms)
    timed(M.Xml(xml_values(2049)) == nil, "crafted XML: more than 2,048 strings longer than 12 bytes refuse the schema")
    -- the manifest at its byte cap: as many lines as fit, paths of one length alike outside the windows, and 64 lookups
    local h = rep("cd", 32)
    local per = 20 + 1 + 1 + 1 + 64 + 1
    local lines = {}
    for i = 1, math.min(M.CAPS.manifest.lines, math.floor(M.CAPS.manifest.bytes / per)) do lines[#lines + 1] = alike(20, i) .. "\t1\t" .. h end
    text = table.concat(lines, "\n")
    local found = 0
    ms = ms_of(function()
        local man = M.Manifest(text)
        found = 0
        for i = 1, 64 do
            if man and M.ManifestFind(man, alike(20, i * 37)) then found = found + 1 end
        end
    end)
    timed(found == 64 and ms < 50, "crafted mod.manifest (%d lines alike, %d bytes) and 64 lookups: %.2f ms", #lines, #text, ms)
end

print(string.format("\n%d checks, %d failed", checks, fails))
return fails == 0
