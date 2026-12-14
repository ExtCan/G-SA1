-- feat_skinpics_test.lua - a custom skin's pictures in the addon (1.0.0-beta1b, lane r1b-module; sadc docs/research/gsa1_100_skins.md 3.7, 3.9.1, 3.10, 6 rows
-- GL1 and GL2), in Garry's Mod's own LuaJIT (tests/lua_host.c: lua_host tests/feat_skinpics_test.lua <tests dir> <addon/lua dir>).
--   GL1 (pure Lua in the real LuaJIT): feat/sh_skinpics.lua's P.ParseIndex (the Mod Loader's index.txt format in this test's own words, bad lines kept as
--       missing numbers, hostile names, the caps), P.Forms on made listings (every Mod Loader form, a skin.ini skin's forms, mixed case, a folder with a
--       space and capitals, both kinds of folder), P.GroupItems, P.Choices / P.FormatChoices; feat/cl_skinpics.lua's scan and GSA1.SkinPics.DescFields at
--       both phases on a made DATA folder: the first bytes at the check (a PVMX's 1 MiB, a picture's 64 KiB, a PVM whole), whole files at the preload,
--       only the sources that serve a set, no Super source in beta 1b, no read outside the skin folder, no program file ever opened, nothing written;
--       the reports turned into e.picks, the lines and the Mods page's rows (Sets, Choose, Line, HudPosition), the re-make at once, the rescan.
--   GL2 (A STAND-IN: tests/lua_mock_rt.lua's render-target pixel model): cl_textures.lua's T.DropArchive and the generation in a file skin's render-target
--       names, Metal's and Mecha's names unchanged, and the mismatch texts without texel values for a file skin's archive.
--   GL-1c (1.0.0-beta2, beta 1c's part, lane b2-1c-gsa1; sadc build/research/plan100b2/1c section 7): a custom skin's Super Sonic pictures with a module that draws them (skin_file 2;
--       feat/cl_skinsfile.lua's F.Has1c / F.SuperWanted / F.SuperBody stood in): the Super set handed at the first use only while the skin may turn Super, the Super row a choice,
--       the choice remembered in gsa1_skins_picsets and kept at the next uses, the pictures made again when "Custom skins can turn Super Sonic" changes. Without that file (a module
--       before skin_file 2 for this file) the Super row is greyed with the words "needs the 1.0.0-beta2 module".
-- Every folder, file name and byte here is made by the test (no mod's file, name or picture); the module is a mock (tests/lua_mock.lua): what the real module
-- answers is tests/feat_skinmodel_binding_test.cpp's (the module's real functions in the same LuaJIT).
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_skinpics_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local lower, sub, format, rep = string.lower, string.sub, string.format, string.rep

-- THE DATA FOLDER of this test (an in-memory tree; Windows' case-insensitive names) -------------------------------------------------------------------
local D = {}
local function put(path, bytes, t) D[path] = { bytes = bytes, time = t or 1000 } end
local function get(path)
    if D[path] then return D[path] end
    local lp = lower(path)
    for p, v in pairs(D) do if lower(p) == lp then return v end end
    return nil
end
local SKIN_ROOT = "gsa1/skins/sonic/"
local opens, writes, outside, finds = {}, {}, {}, 0
local function inside(path, folder)
    folder = folder or SKIN_ROOT
    return lower(sub(path, 1, #folder)) == lower(folder)
end
local real = { Find = file.Find, Size = file.Size, Open = file.Open, Write = file.Write, Append = file.Append, Delete = file.Delete, Rename = file.Rename,
               CreateDir = file.CreateDir }
local find_fail = nil      -- a folder whose listing raises (one folder's error)
file.Find = function(pattern, path)
    if path ~= "DATA" then return real.Find(pattern, path) end
    finds = finds + 1
    local dir, pat = string.match(pattern, "^(.*)/([^/]*)$")
    if not inside(dir .. "/") then outside[#outside + 1] = "find " .. pattern end
    if find_fail and lower(dir) == lower(find_fail) then error("a made listing error") end
    local ldir = lower(dir) .. "/"
    local lpat = "^" .. string.gsub(string.gsub(lower(pat), "%.", "%%."), "%*", ".*") .. "$"
    local files, dirs, seen = {}, {}, {}
    for p in pairs(D) do
        if lower(sub(p, 1, #ldir)) == ldir then
            local rest = sub(p, #ldir + 1)
            local first = string.match(rest, "^([^/]+)/")
            if first then
                if not seen[lower(first)] and string.match(lower(first), lpat) then
                    seen[lower(first)] = true
                    dirs[#dirs + 1] = first
                end
            elseif string.match(lower(rest), lpat) then
                files[#files + 1] = rest
            end
        end
    end
    table.sort(files)
    table.sort(dirs)
    return files, dirs
end
file.Size = function(p, path)
    if path ~= "DATA" then return real.Size(p) end
    local v = get(p)
    return v and #v.bytes or -1
end
file.Time = function(p, path)
    local v = get(p)
    return v and v.time or 0
end
file.IsDir = function() return false end
file.Open = function(p, mode, path)
    if path ~= "DATA" then return real.Open(p, mode, path) end
    opens[#opens + 1] = p
    if not inside(p) then outside[#outside + 1] = "open " .. p end
    if mode ~= "rb" then writes[#writes + 1] = "open " .. tostring(mode) .. " " .. p return nil end
    local v = get(p)
    if not v then return nil end
    local pos = 0
    return {
        Read = function(_, n)
            local s = sub(v.bytes, pos + 1, pos + n)
            pos = pos + #s
            return s ~= "" and s or nil
        end,
        Size = function() return #v.bytes end,
        Tell = function() return pos end,
        Close = function() end,
    }
end
for _, fn in ipairs({ "Write", "Append", "Delete", "Rename", "CreateDir" }) do
    file[fn] = function(p, ...)
        if type(p) == "string" and inside(p, "gsa1/skins") then writes[#writes + 1] = fn .. " " .. p end
        return real[fn](p, ...)
    end
end
local function program_opened()
    local n = 0
    for _, p in ipairs(opens) do
        if string.match(lower(p), "%.dll$") or string.match(lower(p), "%.exe$") or string.find(lower(p), "thing.txt", 1, true) then n = n + 1 end
    end
    return n
end

-- THE ADDON (with the module's mock) -------------------------------------------------------------------------------------------------------------------
GSA1 = nil
M.load("gsa1/sh_config.lua")
M.load("gsa1/cl_log.lua")
M.load("gsa1/cl_hitch.lua")
M.load("gsa1/cl_module.lua")
M.load("gsa1/cl_textures.lua")
M.load("gsa1/cl_menu.lua")
-- the other lanes' files this one meets: sh_skinsini.lua's I.Open (the one open function of a skin folder, r1b-gsa1) and the Mods page (cl_modspage.lua)
local have_ini = M.load("gsa1/feat/sh_skinsini.lua")
local have_page = M.load("gsa1/feat/cl_modspage.lua")
check(M.load("gsa1/feat/sh_skinpics.lua") and M.load("gsa1/feat/cl_skinpics.lua"), "feat/sh_skinpics.lua and feat/cl_skinpics.lua load (the skins' registry not loaded yet: RS.18)")
info("with r1b-gsa1's sh_skinsini.lua: %s; with cl_modspage.lua: %s", tostring(have_ini), tostring(have_page))
local P, T = GSA1.SkinPics, GSA1.Tex
local G = M.module({})
G.SUPER = { CREATE_SKIN = 0x4000, ARCHIVE_SKIN = 61, ARCHIVE_SKIN_FIRST = 64, ARCHIVE_SKIN_LAST = 79, SKINS_MAX = 16 }
G.LIBSA1_VERSION = "0.6.2"
GSA1.LoadModule()
local lines = {}
local real_log = GSA1.Log
GSA1.Log = function(kind, fmt, ...)
    local ok, text = pcall(string.format, fmt, ...)
    if ok and (kind == "skins" or kind == "texture") then lines[#lines + 1] = text end
    return real_log(kind, fmt, ...)
end
local function find_line(s)
    for i, l in ipairs(lines) do
        if string.find(l, s, 1, true) then return l, i end
    end
    return nil
end
for _, cv in ipairs({ "gsa1_skins_missing", "gsa1_skins_pic_max", "gsa1_skins_picsets" }) do
    check(GSA1.CONVARS[cv] ~= nil and GSA1.CONVARS[cv].cv ~= nil, "the ConVar %s is made at load (an archived client setting)", cv)
end
local rows = P.Rows()
check(#rows == 2 and rows[1].convar == "gsa1_skins_missing" and rows[2].convar == "gsa1_skins_pic_max" and #rows[1].choices == 3 and #rows[2].choices == 3
    and rows[1].choices[1].value == "0" and rows[1].help ~= "", "the Mods page's page-wide rows: missing (3 choices, the checkerboard first) and the largest picture")

-- GL1 1. P.ParseIndex -----------------------------------------------------------------------------------------------------------------------------------
local idx = "\239\187\191# a test pack\r\n1000,body.png\r\n\r\n   \n1001,Eyes.PNG,64x64\n#c\nabc,x.png\n12\n5,../x.png\n6,\n7,a\\b.png\n8,c:x.png\n9,ok two.png"
local r = P.ParseIndex(idx)
check(r and r.count == 9, "index.txt: 9 counted lines (a byte-order mark, CRLF, blank lines and # lines skipped): %s", tostring(r and r.count))
check(r.lines[1].number == 0 and r.lines[1].gbix == 1000 and r.lines[1].name == "body.png" and r.lines[2].gbix == 1001 and r.lines[2].name == "Eyes.PNG",
    "line k is number k: 0 = 1000 body.png, 1 = 1001 Eyes.PNG (W x H read and ignored)")
local bads = 0
for i = 3, 8 do if r.lines[i].bad then bads = bads + 1 end end
check(bads == 6 and r.lines[3].number == 2 and r.lines[9].name == "ok two.png" and r.lines[9].number == 8,
    "a bad global index, no comma, a ../ path, no name, a \\ path, a : path: each still a number (2 .. 8), missing with its line; a space kept in a name")
check(string.find(r.lines[5].bad, "names a path", 1, true) ~= nil and string.find(r.lines[4].bad, "no comma", 1, true) ~= nil, "the reasons in words, with line numbers")
check(P.ParseIndex(rep("1,a.png\n", 8193 + 1)) == nil and select(2, P.ParseIndex(rep("x", 65537))) ~= nil, "over 64 KiB: refused with its reason")
local many = {}
for i = 1, 4097 do many[#many + 1] = (i % 10) .. ",a.png" end
local rm = P.ParseIndex(table.concat(many, "\n"))
check(rm and rm.count == 4096 and #rm.notes == 1, "4,097 lines: 4,096 counted, one note (%s)", rm and rm.notes[1] or "?")
local rl = P.ParseIndex("1," .. rep("a", 1100) .. ".png\n2,b.png")
check(rl and rl.count == 2 and rl.lines[1].bad ~= nil and rl.lines[2].name == "b.png", "a line over 1,024 bytes: a missing number, the next line still read")
check(P.ParseIndex("4294967295,a.png").lines[1].gbix == 4294967295 and P.ParseIndex("4294967296,a.png").lines[1].bad ~= nil
    and P.ParseIndex("1,a\1b.png").lines[1].bad ~= nil, "the global index up to 4294967295; a control byte in a name is refused")
check(P.ParseIndex(nil) == nil and P.ParseIndex(42) == nil, "not text: nil, never an error")
local t0 = SysTime()
local seed = 12345
for _ = 1, 4000 do
    local n = (seed % 300) + 1
    local b = {}
    for k = 1, n do
        seed = (seed * 1103515245 + 12345) % 2147483648
        b[k] = string.char(seed % 256)
    end
    local ok = pcall(P.ParseIndex, table.concat(b))
    if not ok then check(false, "a fuzzed index.txt raised an error") break end
end
check(SysTime() - t0 < 2, "4,000 fuzzed index.txt files: no Lua error (%.0f ms)", (SysTime() - t0) * 1000)

-- GL1 2. P.Forms -------------------------------------------------------------------------------------------------------------------------------------------
local Lm = {
    textures_name = "Textures", system_name = "SYSTEM",
    textures = { files = { "index.txt", "B_Set.PVMX", "SONIC.pvmx", "a_set.pvmx", "notes.txt", "x.bmp", "loose.png", "old.pvm" },
                 dirs = { "SUPERSONIC", "NoIndex" },
                 sub = { SUPERSONIC = { files = { "0.png", "INDEX.TXT" }, dirs = {} }, NoIndex = { files = { "a.png" }, dirs = {} } } },
    system = { files = { "CON_REGULAR.PVM", "x.prs", "data.bin", "y.gvm" }, dirs = { "deep" } },
}
local Fm = P.Forms(Lm, { modloader = true })
local by = {}
for _, s in ipairs(Fm.sources) do by[s.path] = s end
check(#Fm.sources == 6 and by["Textures/a_set.pvmx"] and by["Textures/B_Set.PVMX"] and by["Textures/SONIC.pvmx"], "a Mod Loader mod: 6 sources (%d)", #Fm.sources)
check(Fm.sources[1].path == "Textures/SUPERSONIC/INDEX.TXT" or by["Textures/SUPERSONIC/INDEX.TXT"] ~= nil, "a pack folder with an index.txt in any case")
check(by["Textures/SONIC.pvmx"].set == "base" and by["Textures/SONIC.pvmx"].named and by["Textures/a_set.pvmx"].set == "auto"
    and by["Textures/SUPERSONIC/INDEX.TXT"].set == "super" and by["SYSTEM/CON_REGULAR.PVM"].set == "hud" and by["SYSTEM/x.prs"].set == "auto",
    "sets by the Mod Loader's name rule (SONIC base, SUPERSONIC super, CON_REGULAR hud, any case), else by measure (auto)")
local nr = {}
for _, n in ipairs(Fm.notread) do nr[n.path] = n.why end
check(nr["Textures/index.txt"] and nr["Textures/notes.txt"] and nr["Textures/x.bmp"] and nr["Textures/loose.png"] and nr["Textures/old.pvm"]
    and nr["Textures/NoIndex"] and nr["SYSTEM/data.bin"] and nr["SYSTEM/y.gvm"] and nr["SYSTEM/deep"],
    "a Mod Loader mod's other files listed with their reason: the root index.txt, loose files, a BMP, a PVM in textures/, a folder without an index.txt, "
    .. "system/'s other files, a GVM")
check(string.find(nr["Textures/index.txt"], "single PVR replacements", 1, true) ~= nil, "the root index.txt's reason: \"%s\"", tostring(nr["Textures/index.txt"]))
-- a skin.ini skin
local Fs = P.Forms({ textures = { files = { "0.png", "1.PNG", "007.dds", "7.jpg", "300.png", "a.bmp", "x.pvm", "SONIC.pvmx" }, dirs = {}, sub = {} } }, {})
local num, pvm = nil, nil
for _, s in ipairs(Fs.sources) do
    if s.form == "numbered" then num = s end
    if s.form == "pvm" then pvm = s end
end
check(num ~= nil and #num.items == 3 and num.items[1].number == 0 and num.items[2].number == 1 and num.items[3].number == 7 and num.set == "base",
    "a skin.ini skin's numbered pictures 0, 1, 7 (set Sonic's), 300 not a number, 7 twice: the first in the host's order")
check(pvm ~= nil and pvm.set == "auto", "a skin.ini skin's textures/*.pvm is read (by its name, else by measure)")
local nrs = {}
for _, n in ipairs(Fs.notread) do nrs[n.path] = n.why end
check(nrs["textures/7.jpg"] ~= nil and string.find(nrs["textures/7.jpg"], "twice", 1, true) and nrs["textures/a.bmp"] and nrs["textures/300.png"],
    "the second number 7, the BMP and 300.png listed: %s", tostring(nrs["textures/7.jpg"]))
local Fi = P.Forms({ textures = { files = { "Index.txt", "0.png", "a.png" }, dirs = {}, sub = {} } }, {})
check(#Fi.sources == 1 and Fi.sources[1].form == "index" and Fi.sources[1].set == "base" and Fi.sources[1].path == "textures/Index.txt",
    "a skin.ini skin's textures/index.txt makes one group (its numbered pictures are its lines then)")
-- caps
local big = { files = {}, dirs = {}, sub = {} }
for i = 1, 300 do big.files[i] = format("p%03d.pvmx", i) end
local Fb = P.Forms({ textures = big }, { modloader = true })
check(Fb.archives == 32 and #Fb.sources == 32, "300 names in textures/: 256 read, of them 32 archives (the cap) (%d)", Fb.archives)
local subs = { files = {}, dirs = {}, sub = {} }
for i = 1, 70 do
    local d = format("d%02d", i)
    subs.dirs[i] = d
    subs.sub[d] = { files = { "index.txt" }, dirs = {} }
end
local Fd = P.Forms({ textures = subs }, { modloader = true })
check(Fd.folders == 64, "70 pack folders: 64 read (%d), the rest listed", Fd.folders)
check(P.Forms(nil, {}).archives == 0 and #P.Forms({}, {}).sources == 0, "no listing: no source, no error")

-- GL1 3. P.GroupItems, P.Choices ---------------------------------------------------------------------------------------------------------------------------
local gi = P.GroupItems({ form = "index", files = { "index.txt", "BODY.png", "eyes.png", "x.bmp" } },
    P.ParseIndex("1,body.png\n2,missing.png\n3,../x.png\n4,x.bmp\n5,index.txt\n6,eyes.PNG"))
check(#gi == 6 and gi[1].name == "BODY.png" and gi[1].gbix == 1 and gi[2].why and gi[3].why and gi[4].why and gi[5].why and gi[6].name == "eyes.png",
    "an index.txt's files are found in their own folder in any case; a missing one, a path, a BMP and the index itself are missing numbers with their line")
local ch = P.Choices("made_pack_x/base=Textures/A;B=C.pvmx;bad entry;Up/base=x;y/none=z;ok/super=a%3Bb.pvmx")
check(ch.made_pack_x and ch.made_pack_x.base == "Textures/A" and ch.ok and ch.ok.super == "a;b.pvmx" and ch.Up == nil and ch.y == nil,
    "gsa1_skins_picsets: bad entries (no set, an upper-case name, an unknown set) left out, %%3B decoded")
local text = P.FormatChoices({ b = { base = "Textures/x=y;z%.pvmx" }, a = { super = "s.pvmx", base = "t.pvmx" } })
check(text == "a/base=t.pvmx;a/super=s.pvmx;b/base=Textures/x%3Dy%3Bz%25.pvmx" and P.Choices(text).b.base == "Textures/x=y;z%.pvmx",
    "FormatChoices sorts and escapes; Choices reads it back: %s", text)

-- GL1 4. a made Mod Loader folder (a space and capitals), the scan and DescFields at both phases -----------------------------------------------------
local F = "gsa1/skins/sonic/Test Mod A"
local MiB = 1048576
put(F .. "/mod.ini", "[x]")
put(F .. "/Program.dll", rep("\0", 4096))
put(F .. "/Textures/Test_Sonic.pvmx", "PVMX\1" .. rep("a", MiB + MiB / 2))
put(F .. "/Textures/Test_Other.pvmx", "PVMX\1" .. rep("b", 1000))
put(F .. "/Textures/index.txt", "1,x.pvr")
put(F .. "/Textures/evil.dll", "MZ")
put(F .. "/Textures/SUPERSONIC/index.txt", "10,0.png\n11,1.png")
put(F .. "/Textures/SUPERSONIC/0.png", "\137PNG" .. rep("c", 100000))
put(F .. "/Textures/SUPERSONIC/1.png", "\137PNG" .. rep("d", 200))
put(F .. "/system/CON_REGULAR.PVM", "PVMH" .. rep("e", 3000))
put("gsa1/skins/elsewhere.pvmx", "PVMX\1")
local e = { custom = true, id = "test_mod_a", folder = F, kind = "modloader", base = "sonic", never = { "inc/thing.txt" }, pic_dirs = { "inc" },
            identity = "file:sonic/test_mod_a#12345678", folder_name = "Test Mod A" }
put(F .. "/inc/textures/Inc_Set.pvmx", "PVMX\1" .. rep("f", 500))
put(F .. "/inc/thing.txt", "x")
local f = P.DescFields(e, "check")
local rows_by = {}
for _, row in ipairs(f.pics) do rows_by[row.name] = row end
check(f.missing == "checker" and f.pic_max == 1024, "the desc's missing and pic_max from the ConVars (the defaults: checker, 1024)")
check(rows_by["Textures/Test_Sonic.pvmx"] and #rows_by["Textures/Test_Sonic.pvmx"].data == MiB and rows_by["Textures/Test_Sonic.pvmx"].file_size == MiB + MiB / 2 + 5
    and rows_by["Textures/Test_Sonic.pvmx"].kind == "archive" and rows_by["Textures/Test_Sonic.pvmx"].set == "auto",
    "the check: a PVMX's first 1 MiB with its whole size (RS2.8)")
check(rows_by["Textures/SUPERSONIC/0.png"] and #rows_by["Textures/SUPERSONIC/0.png"].data == 65536 and rows_by["Textures/SUPERSONIC/0.png"].set == "super"
    and rows_by["Textures/SUPERSONIC/0.png"].number == 0 and rows_by["Textures/SUPERSONIC/0.png"].gbix == 10 and rows_by["Textures/SUPERSONIC/1.png"].number == 1
    and rows_by["Textures/SUPERSONIC/0.png"].group == rows_by["Textures/SUPERSONIC/1.png"].group and rows_by["Textures/SUPERSONIC/0.png"].kind == "picture",
    "the check: a picture's first 64 KiB, its number, global index and group (a pack folder named SUPERSONIC: Super Sonic's set)")
check(rows_by["system/CON_REGULAR.PVM"] and #rows_by["system/CON_REGULAR.PVM"].data == 3004 and rows_by["system/CON_REGULAR.PVM"].set == "hud",
    "the check: a PVM whole (system/CON_REGULAR.PVM: the lives icon's set)")
check(rows_by["inc/textures/Inc_Set.pvmx"] ~= nil, "an include folder of the mod (e.pic_dirs) is scanned after the folder itself")
check(rows_by["Textures/index.txt"] == nil and #f.pics == 6, "the root index.txt of a Mod Loader mod is not a source (%d rows)", #f.pics)
check(program_opened() == 0 and #outside == 0 and #writes == 0, "no program file opened (%d), no read outside the skin folder (%s), nothing written (%s)",
    program_opened(), table.concat(outside, ", "), table.concat(writes, ", "))
check(find_line("Test Mod A: pictures: 4 archive files, 1 folders with pictures, 2 single pictures") ~= nil
    and find_line("Textures/index.txt (in a Mod Loader mod it lists single PVR replacements") ~= nil,
    "the scan line names the skin by its folder: %s", tostring(find_line("Test Mod A: pictures:")))
local nb, why = P.ReadBytes(e, "Program.dll", 1e9)
local nb2 = P.ReadBytes(e, "inc/thing.txt", 1e9)
check(nb == nil and nb2 == nil and string.find(why, "program", 1, true) and program_opened() == 0, "P.ReadBytes refuses a .dll and the mod's DLLFile (e.never_open) without opening them")
-- the check's report (as the module gives it: sources by the host's pics index name)
local rep_check = { fault = "", sources = {
    { source = 1, name = "Textures/Test_Other.pvmx", kind = "archive", set = "base", how = "candidate", entries = 16, score = { base = 15, super = 9, hud = 0 } },
    { source = 2, name = "Textures/Test_Sonic.pvmx", kind = "archive", set = "base", how = "candidate", entries = 16, score = { base = 15, super = 9, hud = 0 } },
    { source = 3, name = "Textures/SUPERSONIC/0.png", kind = "group", set = "super", how = "named", entries = 2, score = { base = 0, super = 2, hud = 0 } },
    { source = 4, name = "system/CON_REGULAR.PVM", kind = "archive", set = "hud", how = "named", entries = 2, score = { base = 0, super = 0, hud = 1 } },
    { source = 5, name = "inc/textures/Inc_Set.pvmx", kind = "archive", set = "none", how = "none", entries = 2, score = { base = 0, super = 0, hud = 0 } },
}, pictures = {} }
lines = {}
P.Checked(e, rep_check)
check(find_line("Test Mod A: Textures/Test_Other.pvmx, 16 entries; global indexes shared with SONIC 15, SUPERSONIC 9, CON_REGULAR 0: a candidate for Sonic's pictures") ~= nil,
    "the check's line per source: %s", tostring(lines[1]))
check(find_line("Sonic's pictures: 2 candidates (Textures/Test_Other.pvmx, Textures/Test_Sonic.pvmx)") ~= nil
    and find_line("Super Sonic's pictures from Textures/SUPERSONIC/INDEX.TXT") == nil and find_line("Super Sonic's pictures from Textures/SUPERSONIC/index.txt") ~= nil
    and find_line("(not drawn: Super Sonic on custom skins needs the 1.0.0-beta2 module)") ~= nil and find_line("beta 1b") == nil,
    "the check's line per set (Super Sonic's: listed, not drawn without the 1.0.0-beta2 module)")
-- the preload: whole files, Super sources not handed while the skin may not turn Super (here: no feat/cl_skinsfile.lua, as a module before skin_file 2), both Sonic candidates
-- (libsa1 picks by colour)
opens = {}
lines = {}
f = P.DescFields(e, "preload")
rows_by = {}
for _, row in ipairs(f.pics) do rows_by[row.name] = row end
check(rows_by["Textures/Test_Sonic.pvmx"] and #rows_by["Textures/Test_Sonic.pvmx"].data == MiB + MiB / 2 + 5 and rows_by["Textures/Test_Sonic.pvmx"].set == "auto"
    and rows_by["Textures/Test_Other.pvmx"] and rows_by["Textures/Test_Other.pvmx"].set == "auto",
    "the preload: whole files; both candidates of Sonic's set (\"auto\": libsa1 picks the nearest the game's own colours, RS2.3)")
check(rows_by["Textures/SUPERSONIC/0.png"] == nil and rows_by["system/CON_REGULAR.PVM"] and rows_by["system/CON_REGULAR.PVM"].set == "hud" and rows_by["inc/textures/Inc_Set.pvmx"] == nil,
    "the preload: no Super source (the skin may not turn Super), the lives icon's set, not a source that matched no set")
check(find_line("Test Mod A: Textures/Test_Sonic.pvmx read 1572869 of 1572869 bytes") ~= nil, "self-check 2: \"read N of M bytes\" per source read whole: %s", tostring(lines[1]))
-- the preload's report: Test_Other picked by colour, archive 66, generation 1
local function picture(pos, set, number, status, fill, w)
    return { position = pos, set = set, number = number, status = status, fill = fill, format = fill == "picture" and "png" or "", w = w or 64, h = w or 64,
             held_w = w or 64, held_h = w or 64, alpha = "none" }
end
local rep_load = { fault = "", slot = 2, archive = 66, generation = 1, pics_ms = 3.5, sources = {
    { source = 1, name = "Textures/Test_Other.pvmx", set = "base", how = "colour", entries = 16, colour = 73.9, score = { base = 15 } },
    { source = 2, name = "Textures/Test_Sonic.pvmx", set = "base", how = "candidate", entries = 16, colour = 79.6, score = { base = 15 } },
    { source = 3, name = "system/CON_REGULAR.PVM", set = "hud", how = "named", entries = 2, score = { hud = 1 } },
}, pictures = { picture(0, "base", 0, "ok", "picture", 8), picture(1, "base", 1, "ok", "picture", 256), picture(2, "base", 2, "no entry", "checker"),
    picture(3, "hud", 12, "ok", "picture", 128) } }
lines = {}
GSA1.Char = { id = 3, kind = 0, matsDirty = false }
GSA1.Followers = { list = { { id = 4, matsDirty = false } } }
P.Loaded(e, rep_load)
check(GSA1.Char.matsDirty == true and GSA1.Followers.list[1].matsDirty == true, "after a new generation every drawn character's and follower's materials are made again (matsDirty)")
GSA1.Char, GSA1.Followers = nil, nil
check(e.picks and e.picks.base == "Textures/Test_Other.pvmx" and e.picks.hud == "system/CON_REGULAR.PVM" and e.pics_loaded and e.pics_loaded.archive == 66,
    "after the preload: e.picks (Sonic's set: the one libsa1 picked by colour) and e.pics_loaded")
check(find_line("Test Mod A: Sonic's pictures from Textures/Test_Other.pvmx (of 2 candidates the nearest the game's own colours, 73.9 against 79.6") ~= nil,
    "the pick's line with each candidate's distance: %s", tostring(find_line("nearest the game's own colours")))
local sc3 = find_line("Test Mod A: the pictures in detail: ")
info("the pictures in detail: %s", tostring(sc3))
check(sc3 ~= nil and string.find(sc3, "Sonic's pictures 2 of 3 found (numbers 0, 1 found; 2 missing), the lives icon 1 of 1 found (numbers 12)", 1, true) and string.find(sc3, "archive 66, 4 textures: 1 missing (1 drawn as magenta and black checkerboards on purpose)", 1, true)
    and string.find(sc3, "3 PNG, 8 x 8 to 256 x 256; 0 made smaller, 0 resampled", 1, true) and string.find(sc3, "decoded in 3.5 ms", 1, true),
    "the pictures in detail, filled from the report: \"%s\"", tostring(sc3))
check(find_line("self-check: Test Mod A pictures:") == nil, "no second self-check line 3 (it is feat/cl_skinsfile.lua's F.PictureLine; r1b-verify-module's fail 3)")
check(find_line("Test Mod A: Sonic's picture 2 is missing (no entry or line for it): a magenta and black checkerboard") ~= nil, "a line per missing number")
check(T.fileGen[66] == "_g1" and T.fileTitle[66] == "Test Mod A" and T.fileOwner[66] == e.identity, "T.DropArchive(66, 1): the archive's render targets named _g1, its log title the folder's")
check(P.HudPosition(e) == 3, "the lives icon's position in the archive (GSA1.Hud.LifeFilter): %s", tostring(P.HudPosition(e)))
-- the next preload hands only the pick
f = P.DescFields(e, "preload")
local names = {}
for _, row in ipairs(f.pics) do names[#names + 1] = row.name .. "=" .. row.set end
table.sort(names)
check(table.concat(names, ",") == "Textures/Test_Other.pvmx=base,system/CON_REGULAR.PVM=hud", "once picked, only the pick is handed (named for its set): %s", table.concat(names, ","))
-- the Mods page's rows
local sets = P.Sets(e)
local sb = {}
for _, row in ipairs(sets) do sb[row.set] = row end
check(sb.base and #sb.base.choices == 3 and sb.base.choices[1].value == "" and sb.base.value == "" and sb.base.shown == "Textures/Test_Other.pvmx"
    and sb.base.found == 2 and sb.base.needed == 3 and not sb.base.greyed, "Sets: Sonic's pictures, automatic + 2 sets, shown Test_Other, 2 of 3 found")
check(sb.super and sb.super.greyed == P.SUPER_GREYED and P.SUPER_GREYED == "Super Sonic on custom skins needs the 1.0.0-beta2 module" and sb.hud and #sb.hud.choices == 0,
    "Sets: Super Sonic's greyed \"needs the 1.0.0-beta2 module\" (a module before skin_file 2); the lives icon no choice")
check(P.Line(e) == "pictures: Sonic's pictures 2 of 3 (1 of 2 sets), Super Sonic's pictures (greyed: it needs the 1.0.0-beta2 module), the lives icon 1 of 1", "Line: \"%s\"", P.Line(e))
-- the owner's choice: remembered, re-made at once (generation 2)
local made = {}
G.SkinPictures = function(d)
    made[#made + 1] = d
    return true, { fault = "", slot = 2, archive = 66, generation = 1 + #made, pics_ms = 1, sources = {
        { source = 1, name = d.pics[1] and d.pics[1].name, set = "base", how = "chosen", entries = 16 } }, pictures = { picture(0, "base", 0, "ok", "picture", 16) } }
end
G.DescOf = nil
GSA1.Skins = GSA1.Skins or { SKINS = {}, ORDER = {} }
GSA1.Skins.DescOf = function(x, extra)
    local d = { source = "file", id = x.identity, base_kind = 0 }
    if extra == nil then d.files = { { name = "m", data = "x" } } end         -- (K.FileDesc without extra runs prepare: never from the re-make)
    for k, v in pairs(extra or {}) do d[k] = v end
    return d
end
GSA1.Skins.SKINS.test_mod_a = e
GSA1.Skins.ORDER[#GSA1.Skins.ORDER + 1] = "test_mod_a"
check(not P.Choose(e, "super", "Textures/SUPERSONIC/index.txt") and not P.Choose(e, "base", "Textures/nope.pvmx") and not P.Choose(e, "hud", ""),
    "Choose refuses the greyed Super row, a set not offered and the lives icon")
local okc = P.Choose(e, "base", "Textures/Test_Sonic.pvmx")
check(okc and M.convars.gsa1_skins_picsets:GetString() == "test_mod_a/base=Textures/Test_Sonic.pvmx", "Choose writes gsa1_skins_picsets at once: \"%s\"",
    M.convars.gsa1_skins_picsets:GetString())
check(#made == 1 and made[1].files == nil and made[1].id == "file:sonic/test_mod_a#12345678" and #made[1].pics == 2 and made[1].pics[1].name == "Textures/Test_Sonic.pvmx"
    and made[1].pics[1].set == "base", "the pictures re-made at once: gsa1.SkinPictures with the wear's desc (no model files), only the chosen set's pack, named \"base\"")
check(T.fileGen[66] == "_g2" and find_line("pictures made again (your choice of Sonic's pictures): 1 textures, generation 2") ~= nil,
    "generation 2: the archive's targets renamed; the re-make's line: %s", tostring(find_line("pictures made again")))
check(P.Sets(e)[1].value == "Textures/Test_Sonic.pvmx" and string.find(P.Sets(e)[1].how, "your choice", 1, true), "Sets shows the choice")
check(P.Choose(e, "base", "") and M.convars.gsa1_skins_picsets:GetString() == "" and #made == 2, "automatic again: the entry removed, re-made")
-- a ConVar of rows 6 / 7: every loaded custom skin re-made at once
M.convars.gsa1_skins_missing:SetString("1")
check(#made == 3 and made[3].missing == "white", "gsa1_skins_missing 1: re-made at once with \"white\"")
M.convars.gsa1_skins_pic_max:SetString("512")
check(#made == 4 and made[4].pic_max == 512, "gsa1_skins_pic_max 512: re-made at once with 512")
M.convars.gsa1_skins_missing:SetString("0")
M.convars.gsa1_skins_pic_max:SetString("1024")
-- the rescan: unchanged; a file changed (no re-scan of bytes needed by the caller)
local n0 = #made
check(P.Rescan(e) == false and #made == n0, "a rescan with no change: false, nothing re-made")
D[F .. "/Textures/Test_Other.pvmx"].time = 2000
check(P.Rescan(e) == true and #made == n0 + 1, "a picture file changed (its time): true, re-made at once")
put(F .. "/Textures/New.pvmx", "PVMX\1")
check(P.Rescan(e) == true and #made == n0 + 2, "a picture file added: true, re-made at once")
-- THE WATCH (r1b-fix-module; r1b-verify-module's fail 2): no timed look while the Mods page is hidden; while it is shown at most every P.POLL s; one look
-- of each loaded skin after a read of the skins folder; a change re-made only when the next look finds the same files (not while a file is being copied)
local W = P.watch
local function watch_run(t)
    for _ = 1, 400 do
        P.Watch(t)
        if not W.co and #W.queue == 0 then return end
    end
end
W.queue, W.queued, W.co, W.key, W.scans, W.page_next = {}, {}, nil, nil, nil, nil
local MPw = GSA1.ModsPage
local host_was = MPw and MPw.host
if MPw then MPw.host = nil end
local sf_was = GSA1.SkinsFile
local f0, n1 = finds, #made
for t = 100, 160, 0.25 do P.Watch(t) end
check(finds == f0 and #made == n1, "the watch: the Mods page hidden, no read of the skins folder: no look in 60 s of play (%d listings)", finds - f0)
if MPw and MPw.Shown then
    local shown = true
    MPw.host = { IsValid = function() return true end, IsVisible = function() return shown end, GetParent = function() return nil end }
    local l0 = W.stats.looks
    for t = 200, 210, 0.25 do watch_run(t) end
    check(finds > f0 and W.stats.looks - l0 == 6 and #made == n1, "the Mods page shown: a look every %d s (%d looks in 10 s), nothing changed, nothing re-made", P.POLL,
        W.stats.looks - l0)
    D[F .. "/Textures/Test_Other.pvmx"].time = 3000
    watch_run(212)
    check(#made == n1, "a change seen by one look: not re-made yet (a file may still be being copied)")
    watch_run(214)
    check(#made == n1 + 1 and T.fileGen[66] ~= nil, "the next look finds the same files: re-made once (%d)", #made - n1)
    shown = false
    f0 = finds
    for t = 300, 360, 0.25 do P.Watch(t) end
    check(finds == f0, "the Mods page hidden again: no look (%d listings)", finds - f0)
end
-- a read of the skins folder (feat/cl_skinsfile.lua's F.Scan counts it), the page hidden: one look, and the change's second look P.POLL s later
GSA1.SkinsFile = { stats = { scans = 7 } }
W.scans = 7
local n2 = #made
f0 = finds
for t = 400, 410, 0.25 do P.Watch(t) end
check(finds == f0, "no read of the skins folder since the last look: no look")
GSA1.SkinsFile.stats.scans = 8
D[F .. "/Textures/Test_Other.pvmx"].time = 4000
watch_run(420)
check(finds > f0 and #made == n2, "after a read of the skins folder (the page hidden): one look; the change waits for its second look")
watch_run(421)
check(#made == n2, "not before P.POLL s")
watch_run(422.01)
check(#made == n2 + 1, "its second look P.POLL s later: re-made")
-- a file still being copied: re-made only once it stops changing
GSA1.SkinsFile.stats.scans = 9
D[F .. "/Textures/Test_Other.pvmx"].time = 5000
watch_run(500)
D[F .. "/Textures/Test_Other.pvmx"].bytes = D[F .. "/Textures/Test_Other.pvmx"].bytes .. "more"
watch_run(502.01)
check(#made == n2 + 1, "still changing at the second look (its size grew): not re-made")
watch_run(504.02)
check(#made == n2 + 2, "the same files at the next look: re-made once")
for t = 505, 530, 0.25 do P.Watch(t) end
check(#made == n2 + 2 and #W.queue == 0 and not W.co, "then nothing more (the page hidden, no read of the skins folder)")
local budget = P.LOOK_BUDGET_MS
P.LOOK_BUDGET_MS = -1
GSA1.SkinsFile.stats.scans = 10
local fr0 = W.stats.frames
watch_run(600)
check(W.stats.frames - fr0 > 3 and #made == n2 + 2 and not W.co, "a look spread over frames (%d slices; nothing changed: nothing re-made)", W.stats.frames - fr0)
P.LOOK_BUDGET_MS = budget
GSA1.SkinsFile = sf_was
if MPw then MPw.host = host_was end
-- released
P.Released(e)
check(e.pics_loaded == nil and T.fileGen[66] == nil, "released: the archive is no longer a file skin's (its targets' names plain again)")
check(P.Remake(e) == false, "a skin not loaded is not re-made (its next first use takes the pictures)")
check(#writes == 0 and program_opened() == 0 and #outside == 0, "still nothing written, no program file opened, nothing outside the folder")

-- GL1 5. a skin.ini skin without pictures (as the owner's first folder is): the checkerboards on purpose -----------------------------------------------
local F2 = "gsa1/skins/sonic/plainskin"
put(F2 .. "/skin.ini", "skin_for=sonic")
put(F2 .. "/models/a.sa1mdl", "SA1MDL")
local e2 = { custom = true, id = "plainskin", folder = F2, base = "sonic", log_name = "Plain" }
lines = {}
f = P.DescFields(e2, "check")
check(#f.pics == 0 and find_line("Plain: pictures: no textures folder") ~= nil, "no textures folder: no picture handed, the line says so")
lines = {}
P.Loaded(e2, { fault = "", archive = 67, generation = 1, slot = 3, sources = {}, pictures = {
    picture(0, "base", 0, "no source", "checker"), picture(1, "base", 1, "no source", "checker"), picture(2, "base", 2, "no source", "checker"),
    picture(3, "base", 4, "no source", "checker") } })
local sc = find_line("Plain: the pictures in detail: ")
check(sc == "Plain: the pictures in detail: Sonic's pictures 0 of 4 found (numbers 0, 1, 2, 4 missing); archive 67, 4 textures: 4 missing (4 drawn as magenta and black "
    .. "checkerboards on purpose); painted into render targets of generation 1", "the pictures in detail of a skin without pictures: \"%s\"", tostring(sc))
check(find_line("Plain: Sonic's picture 4 is missing (no pictures for the set (no textures folder)): a magenta and black checkerboard") ~= nil,
    "the missing line's reason: %s", tostring(find_line("picture 4 is missing")))
check(P.Line(e2) == "pictures: 0 of 4 found: drawn as a magenta and black checkerboard (no textures folder)", "Line: \"%s\"", P.Line(e2))
-- the fill words are each position's from the report, never the ConVar's (r1b-verify-module's fail 6: with "sonic" a number Sonic lacks is a checkerboard)
lines = {}
P.Loaded(e2, { fault = "", archive = 67, generation = 2, slot = 3, sources = {}, pictures = {
    picture(0, "base", 0, "no source", "sonic"), picture(1, "base", 1, "no source", "checker") } })
sc = find_line("Plain: the pictures in detail: ")
check(M.convars.gsa1_skins_missing:GetString() == "0" and sc ~= nil
    and string.find(sc, "archive 67, 2 textures: 2 missing (1 drawn as magenta and black checkerboards on purpose, 1 drawn as Sonic's own picture)", 1, true) ~= nil,
    "the fill words come from the report (the ConVar says checkerboard): \"%s\"", tostring(sc))
check(P.Line(e2) == "pictures: 0 of 2 found: drawn as a magenta and black checkerboard or Sonic's own picture (no textures folder)", "Line from the report's fills: \"%s\"", P.Line(e2))
-- a skin.ini skin with numbered pictures and its life icon
put(F2 .. "/textures/0.png", "\137PNG0")
put(F2 .. "/textures/4.PNG", "\137PNG4")
put(F2 .. "/HUD/life.png", "\137PNGL")
e2.use_life_icon, e2.life_icon_location = true, F2 .. "/HUD/life.png"
P.StateOf(e2).pics = nil
f = P.DescFields(e2, "check")
rows_by = {}
for _, row in ipairs(f.pics) do rows_by[row.name] = row end
check(rows_by["textures/0.png"] and rows_by["textures/0.png"].number == 0 and rows_by["textures/4.PNG"].number == 4 and rows_by["textures/0.png"].set == "base"
    and rows_by["HUD/life.png"] and rows_by["HUD/life.png"].set == "hud" and rows_by["HUD/life.png"].number == P.HUD_NUMBER,
    "numbered pictures 0 and 4 (Sonic's set) and the skin.ini's life icon as a single picture of the lives icon's set")
e2.life_icon_location = "[skin folder]/HUD/life.png"
P.StateOf(e2).pics = nil
f = P.DescFields(e2, "check")
local hud_ok = false
for _, row in ipairs(f.pics) do if row.name == "HUD/life.png" and row.set == "hud" then hud_ok = true end end
check(hud_ok, "the skin.ini reader's \"[skin folder]/HUD/life.png\" form is the same picture")
e2.life_icon_location = "gsa1/skins/sonic/other/life.png"
P.StateOf(e2).pics = nil
f = P.DescFields(e2, "check")
local any_out = false
for _, row in ipairs(f.pics) do if string.find(row.name, "other", 1, true) then any_out = true end end
check(not any_out and #outside == 0, "a life_icon_location outside the skin folder is never read")

-- GL1 6. one folder's error, a module without the functions, not a custom skin --------------------------------------------------------------------------
find_fail = F2 .. "/textures"
P.StateOf(e2).pics = nil
lines = {}
f = P.DescFields(e2, "check")
check(#f.pics == 0 and find_line("the pictures could not be handed over (G-SA1 error") ~= nil, "a Lua error in one folder's scan: no pictures for it, one line, no error raised")
find_fail = nil
check(#P.DescFields({ id = "metal" }, "check").pics == 0 and #P.Sets({ id = "metal" }) == 0 and P.Line({ id = "metal" }) == "", "a built-in skin (no e.custom): nothing")
if have_ini then
    local I = GSA1.SkinsIni
    local n0, opens0 = I.opened, #opens
    P.StateOf(e2).pics = nil
    P.DescFields(e2, "check")
    check(I.opened - n0 == #opens - opens0 and I.opened > n0, "every read of a skin folder goes through sh_skinsini.lua's I.Open (%d opens, %d through I.Open)", #opens - opens0, I.opened - n0)
    local pr0 = I.programs
    check(P.ReadBytes(e, "Program.dll", 1e9) == nil and P.ReadBytes(e, "inc/thing.txt", 1e9) == nil and I.programs >= pr0 and program_opened() == 0,
        "I.IsProgram refuses the .dll and the mod's DLLFile (e.never) before any open")
end

-- GL1 7. the Mods page's rows (r1b-gsa1's API: orders 200-299 are this lane's) ------------------------------------------------------------------------
if have_page then
    P.DescFields(e, "check")
    P.Checked(e, rep_check)
    local MP = GSA1.ModsPage
    local gl, sk = nil, nil
    for _, r in ipairs(MP.GlobalRows) do if r.id == "pictures" then gl = r end end
    for _, r in ipairs(MP.SkinRows) do if r.id == "pictures" then sk = r end end
    check(gl and gl.order == 200 and sk and sk.order == 200, "the page-wide picture rows and the skin block's picture rows are registered at order 200")
    local made_rows = {}
    local function panel()
        local pnl = {}
        function pnl:ComboBox(label)
            local cb = { label = label, choices = {} }
            function cb:AddChoice(text, data, sel) self.choices[#self.choices + 1] = { text, data, sel } end
            function cb:SetText(t) self.text = t end
            made_rows[#made_rows + 1] = cb
            return cb
        end
        function pnl:ControlHelp(t) local l = { help = t } made_rows[#made_rows + 1] = l return l end
        function pnl:Help(t) made_rows[#made_rows + 1] = { help = t } end
        function pnl:AddItem(x) made_rows[#made_rows + 1] = x end
        function pnl:Add(x) return {} end
        return pnl
    end
    local okb, berr = pcall(gl.builder, panel())
    local cvs = {}
    for _, x in ipairs(made_rows) do if x.gsa1ConVar then cvs[#cvs + 1] = x.gsa1ConVar end end
    check(okb and table.concat(cvs, ",") == "gsa1_skins_missing,gsa1_skins_pic_max", "the page-wide rows: a combo bound to each ConVar (%s) %s", table.concat(cvs, ","), tostring(berr or ""))
    made_rows = {}
    P.state[e.identity].loaded = { archive = 66, generation = 9 }
    local oks, serr = pcall(sk.builder, panel(), e)
    local combo, greyed = nil, nil
    for _, x in ipairs(made_rows) do
        if x.choices and x.gsa1ConVar == "gsa1_skins_picsets" then combo = x end
        if x.gsa1Greyed and string.find(x.help or "", "needs the 1.0.0-beta2 module", 1, true) then greyed = x end
    end
    check(oks and combo ~= nil and #combo.choices >= 3 and combo.label == "Sonic's pictures" and greyed ~= nil,
        "the skin's block: Sonic's pictures as a combo (automatic + its sets, gsa1_skins_picsets), Super Sonic's greyed \"needs the 1.0.0-beta2 module\" %s", tostring(serr or ""))
    local nmade = #made
    combo:OnSelect(2, combo.choices[2][1], combo.choices[2][2])
    check(#made == nmade + 1 and M.convars.gsa1_skins_picsets:GetString() ~= "", "choosing in the combo: remembered and re-made at once (%s)", M.convars.gsa1_skins_picsets:GetString())
    P.Choose(e, "base", "")
    P.state[e.identity].loaded = nil
end

-- GL-1c (1.0.0-beta2, beta 1c's part; sadc build/research/plan100b2/1c section 7 and 4.4): A CUSTOM SKIN'S SUPER SONIC PICTURES with a module that draws them -----------------------
-- (gsa1.FEATURES.skin_file 2; feat/cl_skinsfile.lua's F.Has1c, F.SuperWanted and F.SuperBody stood in: that file is not loaded here). A made Mod Loader folder with Sonic's pack,
-- a SUPERSONIC pack folder (named: Super Sonic's set) and a second pack the check finds a candidate for Super Sonic's set
do
    local F3 = "gsa1/skins/sonic/Super Mod C"
    put(F3 .. "/mod.ini", "[x]")
    put(F3 .. "/Textures/SONIC.pvmx", "PVMX\1" .. rep("g", 800))
    put(F3 .. "/Textures/SUPERSONIC/index.txt", "20,0.png\n21,1.png")
    put(F3 .. "/Textures/SUPERSONIC/0.png", "\137PNG" .. rep("h", 300))
    put(F3 .. "/Textures/SUPERSONIC/1.png", "\137PNG" .. rep("i", 300))
    put(F3 .. "/Textures/Gold_Set.pvmx", "PVMX\1" .. rep("j", 600))
    local e3 = { custom = true, id = "super_mod_c", folder = F3, kind = "modloader", base = "sonic", identity = "file:sonic/super_mod_c#0000c0de", folder_name = "Super Mod C" }
    local sf_keep, file_keep = GSA1.SkinsFile, G.FEATURES.skin_file
    local wanted, body = true, nil
    GSA1.SkinsFile = { Has1c = function() return G.FEATURES.skin_file == 2 end, SuperWanted = function() return wanted and G.FEATURES.skin_file == 2 end,
                       SuperBody = function() return body end }
    G.FEATURES.skin_file = 2
    P.DescFields(e3, "check")
    lines = {}
    local rep3 = { fault = "", pictures = {}, sources = {
        { source = 1, name = "Textures/SONIC.pvmx", kind = "archive", set = "base", how = "named", entries = 16, score = { base = 16, super = 0, hud = 0 } },
        { source = 2, name = "Textures/SUPERSONIC/0.png", kind = "group", set = "super", how = "named", entries = 2, score = { base = 0, super = 2, hud = 0 } },
        { source = 3, name = "Textures/Gold_Set.pvmx", kind = "archive", set = "super", how = "candidate", entries = 16, score = { base = 0, super = 14, hud = 0 } } } }
    P.Checked(e3, rep3)
    check(find_line("Super Mod C: Textures/Gold_Set.pvmx, 16 entries; global indexes shared with SONIC 0, SUPERSONIC 14, CON_REGULAR 0: a candidate for Super Sonic's pictures "
        .. "(drawn while the skin is Super)") ~= nil, "GL-1c: the check's line of a Super source with skin_file 2: drawn while the skin is Super (%s)", tostring(find_line("Gold_Set")))
    local function handed(phase)
        local f3 = P.DescFields(e3, phase or "preload")
        local by3, n = {}, 0
        for _, row in ipairs(f3.pics) do by3[row.name] = row.set n = n + 1 end
        return by3, n, P.state[e3.identity].pics.handed
    end
    -- the first use while the skin may turn Super: its Super set handed, named "super"; the other Super candidate too ("auto": libsa1 picks by colour)
    local by3, _, h3 = handed()
    check(by3["Textures/SUPERSONIC/0.png"] == "super" and by3["Textures/SUPERSONIC/1.png"] == "super" and by3["Textures/Gold_Set.pvmx"] == "auto" and by3["Textures/SONIC.pvmx"] == "base"
        and h3 and h3.super == true and h3.super_pics == 2, "GL-1c: the first use while the skin may turn Super hands its Super set (%s, %s, %s)", tostring(by3["Textures/SUPERSONIC/0.png"]),
        tostring(by3["Textures/Gold_Set.pvmx"]), h3 and tostring(h3.super_pics) or "-")
    -- not while it may not ("Custom skins can turn Super Sonic" off, the transformation off: F.SuperWanted false), nor when its check found no Super Sonic body, nor with skin_file 1
    local nots = {}
    for _, cfg in ipairs({ { false, nil, 2 }, { true, false, 2 }, { true, nil, 1 } }) do
        wanted, body, G.FEATURES.skin_file = cfg[1], cfg[2], cfg[3]
        local b, _, h = handed()
        local any = b["Textures/SUPERSONIC/0.png"] ~= nil or b["Textures/SUPERSONIC/1.png"] ~= nil or b["Textures/Gold_Set.pvmx"] ~= nil
        nots[#nots + 1] = tostring(any) .. "/" .. tostring(h and h.super)
    end
    wanted, body, G.FEATURES.skin_file = true, nil, 2
    check(table.concat(nots, " ") == "false/false false/false false/false", "GL-1c: no Super source handed while the skin may not turn Super, has no Super Sonic body, or with skin_file 1 (%s)",
        table.concat(nots, " "))
    -- the Super row: a choice with the module (automatic + its two sets), not greyed
    local rows3 = {}
    for _, row in ipairs(P.Sets(e3)) do rows3[row.set] = row end
    local sr = rows3.super
    check(sr and not sr.greyed and #sr.choices == 3 and sr.choices[1].value == "" and sr.choices[2].value ~= "" and sr.choices[3].value ~= ""
        and not string.find(P.Line(e3), "greyed", 1, true), "GL-1c: the Super row a choice with skin_file 2 (automatic + 2 sets, not greyed): %s", P.Line(e3))
    -- chosen: remembered in gsa1_skins_picsets at once
    local okc3, why3 = P.Choose(e3, "super", "Textures/Gold_Set.pvmx")
    local saved = M.convars.gsa1_skins_picsets:GetString()
    check(okc3 and string.find(saved, "super_mod_c/super=Textures/Gold_Set.pvmx", 1, true) ~= nil, "GL-1c: the Super set chosen, written to gsa1_skins_picsets at once (%s; %s)", saved, tostring(why3))
    -- kept: the next use hands only the chosen Super set, named "super"; and in a new session (the state forgotten, the archived ConVar read again)
    local k1 = handed()
    P.state[e3.identity] = nil
    local k2, _, hk = handed()
    check(k1["Textures/Gold_Set.pvmx"] == "super" and k1["Textures/SUPERSONIC/0.png"] == nil and k2["Textures/Gold_Set.pvmx"] == "super" and k2["Textures/SUPERSONIC/0.png"] == nil
        and hk and hk.super == true and hk.super_pics == 1, "GL-1c: the choice kept at the next use and in a new session (only the chosen Super set handed: %s, %s)",
        tostring(k1["Textures/Gold_Set.pvmx"]), tostring(k2["Textures/Gold_Set.pvmx"]))
    -- a loaded skin's pictures made again when "Custom skins can turn Super Sonic" changes which sets it needs (P.SuperChanged: the ConVar's and the transformation's callback)
    GSA1.Skins.SKINS.super_mod_c = e3
    GSA1.Skins.ORDER[#GSA1.Skins.ORDER + 1] = "super_mod_c"
    P.state[e3.identity].loaded = { archive = 66, generation = 1 }
    local m0 = #made
    P.SuperChanged("a test: nothing changed")
    local same = #made == m0
    wanted = false
    P.SuperChanged("a test: Custom skins can turn Super Sonic off")
    local d_off = made[#made]
    local off_super = false
    for _, row in ipairs(d_off and d_off.pics or {}) do if row.set == "super" or row.name == "Textures/Gold_Set.pvmx" then off_super = true end end
    wanted = true
    P.SuperChanged("a test: on again")
    local d_on = made[#made]
    local on_super = false
    for _, row in ipairs(d_on and d_on.pics or {}) do if row.set == "super" and row.name == "Textures/Gold_Set.pvmx" then on_super = true end end
    check(same and #made == m0 + 2 and d_off and not off_super and d_on and on_super, "GL-1c: made again only when the Super set's need changes: off without it, on with the chosen set "
        .. "(%d re-makes)", #made - m0)
    -- (this block's skin and choice removed again: the next sections are the 1b ones)
    P.state[e3.identity].loaded = nil
    P.Choose(e3, "super", "")
    GSA1.Skins.SKINS.super_mod_c = nil
    table.remove(GSA1.Skins.ORDER)
    P.state[e3.identity] = nil
    GSA1.SkinsFile, G.FEATURES.skin_file = sf_keep, file_keep
    for k in pairs(D) do if string.find(k, F3, 1, true) == 1 then D[k] = nil end end
end

-- GL1 8. the module's calls observed (gsa1.SkinCheck / SkinPreload / SkinRelease reach Checked / Loaded / Released, their answers unchanged) --------------
local seen = {}
G.FEATURES.skin_file = 1
G.SkinCheck = function(d) seen[#seen + 1] = "check" return true, { fault = "", sources = {}, pictures = {} }, "extra" end
G.SkinPreload = function(d) seen[#seen + 1] = "preload" return true, { fault = "", archive = 70, generation = 4, slot = 6, sources = {}, pictures = { picture(0, "base", 0, "no source", "checker") } } end
G.SkinRelease = function(id) seen[#seen + 1] = "release" return true end
P.attached = nil
P.Attach()
local a1, a2, a3 = gsa1.SkinCheck({ id = e.identity })
check(a1 == true and type(a2) == "table" and a3 == "extra" and seen[#seen] == "check", "gsa1.SkinCheck observed: its three answers passed on unchanged")
lines = {}
local b1, b2 = gsa1.SkinPreload({ id = e.identity })
check(b1 == true and b2.archive == 70 and P.state[e.identity].loaded and P.state[e.identity].loaded.archive == 70 and T.fileGen[70] == "_g4"
    and find_line("Test Mod A: the pictures in detail: ") ~= nil, "gsa1.SkinPreload observed: Loaded (archive 70, generation 4, its render targets _g4, the pictures in detail)")
lines = {}
gsa1.SkinPreload({ id = e.identity })
check(find_line("the pictures in detail") == nil, "the same archive and generation again (a wear's probe): no second line")
check(gsa1.SkinRelease(e.identity) == true and P.state[e.identity].loaded == nil and T.fileGen[70] == nil, "gsa1.SkinRelease observed: the archive is no longer a file skin's")
local w1 = gsa1.SkinCheck
P.attached = nil
P.Attach()
check(gsa1.SkinCheck == w1, "observed once (a second attach wraps nothing again)")
gsa1.SkinCheck({ id = "file:sonic/nobody#00000000" })
check(true, "a call for a skin nobody registered: passed on, nothing kept")
G.FEATURES.skin_file = nil

-- GL1 9. the self-test line at load (T11) ----------------------------------------------------------------------------------------------------------------
lines = {}
G.SkinPicSelfTest = function() return true, "PNG ok, JPEG ok, DDS ok, PVMX ok, PVM ok, PRS ok, checkerboard ok" end
P.selftest, P.think_next = nil, nil
M.run_hook("Think")
check(find_line("self-check: picture readers on G-SA1's own samples: PNG ok, JPEG ok, DDS ok, PVMX ok, PVM ok, PRS ok, checkerboard ok (libsa1 0.6.2)") ~= nil,
    "self-check 1: the module's decoders on G-SA1's own samples, once: %s", tostring(lines[1]))
P.think_next = nil
M.run_hook("Think")
check(#lines == 1, "never twice")

-- GL2 (A STAND-IN: the render-target pixel model) T.DropArchive and the generation in the names ----------------------------------------------------------
M.rts, M.nrts = {}, 0
local R = host_load(host_read(tests .. "/lua_mock_rt.lua"), "lua_mock_rt.lua")()(M)
local plain_texture = G.Texture
local function runs16(archive, index)
    local t = {}
    for y = 0, 15 do t[#t + 1] = string.char(0, 0, y, 0, 16, 0, archive, index, 100 + y, 255) end
    return table.concat(t), 16
end
local tex_n = { [64] = 2, [66] = 2 }
G.Texture = function(kind, index, archive, variant)
    if archive >= 64 then
        if index >= (tex_n[archive] or 0) then return nil, "not_found" end
        local runs, n = runs16(archive, index)
        return { w = 16, h = 16, fmt = 0, dfmt = 0, alpha = 1, name = (archive == 66 and "s0n" or "metal") .. index, runs = runs, nruns = n, canary = false }
    end
    return plain_texture(kind, index, archive, variant)
end
G.TextureCount = function(kind, archive) return tex_n[archive] end
G.TexturePixel = function(kind, archive, index, x, y) return archive, index, 100 + y, 255 end
T.probe = nil
T.PaintFrame()
T.infos, T.entries, T.skinChecked, T.skinTitles, T.queue, T.later = {}, {}, {}, {}, {}, {}
T.skinPaint, T.skinPainted, T.skinMats = {}, {}, {}
T.fileGen, T.fileOwner, T.fileTitle, T.fileGenUsed = {}, {}, {}, {}
local function rt_name(archive, index) local x = T.Get(0, archive, index, 3, false) return x and x.rt:GetName() end
check(rt_name(64, 0) == "gsa1_BGRA8888_0_64_0_3", "Metal's archive (never dropped): beta 1a's render-target name byte for byte (%s)", tostring(rt_name(64, 0)))
check(T.DropArchive(66, 1, "test_mod_a", "Test Mod A") == 0 and rt_name(66, 0) == "gsa1_BGRA8888_0_66_0_3_g1_16x16",
    "a file skin's archive after DropArchive(66, 1): \"%s\"", tostring(rt_name(66, 0)))
rt_name(66, 1)
local ninfos = 0
for k in pairs(T.infos) do if string.match(k, "^0_66_") then ninfos = ninfos + 1 end end
check(ninfos == 2 and T.skinChecked["0_66"] ~= nil and find_line("skin textures: Test Mod A, archive 66: the module gives 2 of 2") ~= nil,
    "beta 1a's own self-check line for the file skin's archive, its title the folder's: %s", tostring(find_line("archive 66")))
check(T.DropArchive(66, 1, "test_mod_a") == 0 and T.entries["0_66_0_3"] ~= nil, "the same generation and owner again: nothing dropped")
local left = T.DropArchive(66, 2, "test_mod_a", "Test Mod A")
ninfos = 0
for k in pairs(T.infos) do if string.match(k, "^0_66_") then ninfos = ninfos + 1 end end
check(left == 2 and T.entries["0_66_0_3"] == nil and ninfos == 0 and T.skinChecked["0_66"] == nil and T.entries["0_64_0_3"] ~= nil,
    "DropArchive(66, 2): its 2 targets left behind, its entries, infos and checks forgotten; Metal's kept")
check(rt_name(66, 0) == "gsa1_BGRA8888_0_66_0_3_g2_16x16", "then generation 2's names: %s", tostring(rt_name(66, 0)))
T.DropArchive(66, 1, "other_skin", "Other")
check(T.fileGen[66] == "_g1_1" and rt_name(66, 0) == "gsa1_BGRA8888_0_66_0_3_g1_1_16x16", "a generation met twice in a session (another skin) gets a serial: %s",
    tostring(rt_name(66, 0)))
T.DropArchive(66, nil)
check(T.fileGen[66] == nil and rt_name(66, 0) == "gsa1_BGRA8888_0_66_0_3", "released (generation nil): plain names again")
check(T.DropArchive(12, 1) == 0 and T.fileGen[12] == nil and T.DropArchive("x", 1) == 0, "not a skin archive: nothing")
-- the mismatch text of the paint check: a file skin's without texel values, Metal's as before
T.DropArchive(66, 3, "test_mod_a", "Test Mod A")
for _, a in ipairs({ 64, 66 }) do
    for i = 0, 1 do
        local x = T.Get(0, a, i, 3, true)
        while x and not x.done do T.PaintFrame() end
    end
end
for _, x in pairs(T.entries) do
    if x and x.rt and x.rt.Fill then x.rt:Fill(1, 2, 3, 255) end
end
local l66 = T.SkinPaintCheck({ kind = 0, archive = 66, title = "Test Mod A", n = 2, given = 2 })
local l64 = T.SkinPaintCheck({ kind = 0, archive = 64, title = "Metal Sonic", n = 2, given = 2 })
check(string.find(l66, ": differs", 1, true) ~= nil and not string.find(l66, "read 1 2 3", 1, true) and not string.find(l66, "the module 66", 1, true),
    "a file skin's read-back mismatch names positions only (T9): \"%s\"", l66)
check(string.find(l64, "read 1 2 3 255, the module 64 ", 1, true) ~= nil, "Metal's mismatch text as beta 1a's: \"%s\"", l64)
local msgs = {}
local real_msg = GSA1.Msg
GSA1.Msg = function(fmt, ...) msgs[#msgs + 1] = string.format(fmt, ...) end
M.cmds.gsa1_texcheck(nil, "gsa1_texcheck", { "1000" })
M.run_hook("PostRender")
GSA1.Msg = real_msg
local m66, m64 = nil, nil
for _, m in ipairs(msgs) do
    if string.find(m, "_66_", 1, true) then m66 = m end
    if string.find(m, "_64_", 1, true) then m64 = m end
end
check(m66 ~= nil and string.find(m66, "painted and decoded differ", 1, true) and not string.find(m66, "painted 1 2 3", 1, true)
    and m64 ~= nil and string.find(m64, "painted 1 2 3", 1, true), "gsa1_texcheck: a file skin's texture without texel values (%s), Metal's as before (%s)", tostring(m66), tostring(m64))
check(#writes == 0, "nothing written in gsa1/skins")

print(string.format("\n%d checks, %d failed", M.checks, M.fails))
return M.fails == 0
