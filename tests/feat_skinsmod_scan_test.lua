-- feat_skinsmod_scan_test.lua - MLT2 (G-SA1 1.0.0-beta1b, lane r1b-modloader; sadc docs/research/gsa1_100_skins.md 6 "MLT2", 3.13 with Review 2's RS2.9, RS2.10, RS2.13, RS2.14, RS2.15):
-- the Mod Loader branch of the skins scan (feat/cl_skinsmod.lua through feat/cl_skinsfile.lua's seam), the whole addon through its autorun in Garry's Mod's own LuaJIT (tests/lua_host.c),
-- tests/lua_mock.lua's DATA tree with made-up mod folders, a stand-in of the module's file-skin calls, and this test's own wrap of file.Open and file.Read: any open or read of a program file
-- (.dll, .exe, or the DLLFile path) fails it (RS2.14: lua_mock.lua is r1b-gsa1's and is not changed for this). A STAND-IN TEST (the mock's DATA, ConVars and module): what only the game shows is
-- the owner's checklist's. The picture lanes' files are left out (their own tests cover them); this test checks what the branch hands them (e.pic_dirs, e.modloader).
-- Every mod here is the test's own, made from numbers and made-up names: no file, name, label, setting or byte of any real mod.
--   lua_host tests/feat_skinsmod_scan_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_skinsmod_scan_test, MLT2 (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
local cookies = {}
cookie = { GetNumber = function(k, d) return tonumber(cookies[k]) or d end, Set = function(k, v) cookies[k] = v end, GetString = function(k, d) return cookies[k] or d end }
for _, f in ipairs({ "gsa1/feat/sh_skinpics.lua", "gsa1/feat/cl_skinpics.lua" }) do M.virtual[f] = "-- (left out by feat_skinsmod_scan_test)" end

-- the one-frame timers (feat/cl_skinsfile.lua reads the folder again a frame after load): kept, run by the test
local timers = {}
timer.Simple = function(_, fn) timers[#timers + 1] = fn end
local function run_timers()
    local t = timers
    timers = {}
    for _, fn in ipairs(t) do
        local ok, err = pcall(fn)
        if not ok then info("a timer of another file failed in the stand-in: %s", tostring(err)) end
    end
end

-- a stand-in util.SHA256 (64 hex digits, deterministic): the manifests below are written with it
local function hex64(s)
    local out = {}
    for k = 1, 8 do
        local h = 2166136261 + k * 7919
        for i = 1, #s do h = (h * 31 + string.byte(s, i) + k) % 4294967296 end
        out[k] = string.format("%08x", h)
    end
    return table.concat(out)
end
util.SHA256 = hex64

-- THE FOLDERS (each a made-up mod) --------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function model(n, fill) return "SA1MDL\0\3" .. string.rep(fill or "\0", n or 24) end
local CRLF = "\r\n"
local function lines(t) return table.concat(t, CRLF) .. CRLF end
local A = "gsa1/skins/sonic/Test Mod A/"
local modini_a = lines({ "Name=Rider Qz Deluxe", "Author=Maker Qy", "Version=1", "Description=words qw; a comment", "CHRMODELSData=data/chr.ini", "DLLFile=Prog.dll",
                         "[Config]", "IncludeDirCount=2", "IncludeDir0=inc_a", "IncludeDir1=inc_c" })
local data_a = lines({ "name=CHRMODELS_orig", "game=SADX", "[Exports]", "___SONIC_OBJECTS=modelarray", "___SONIC_ACTIONS=actionarray", "___SONIC_MODELS=modelsarray",
                       "___SONIC_MOTIONS=motionarray", "___MILES_OBJECTS=modelarray", "[Files]", "figure/m/body.sa1mdl=basicdxmodel|x", "figure/m/ball.sa1mdl=model",
                       "figure/m/gone.sa1mdl=basicdxmodel", "anim/run.saanim=animation",
                       "[Item0]", "Export=___SONIC_OBJECTS", "Index=0", "Label=lbl_qa1",
                       "[Item1]", "Export=___SONIC_ACTIONS", "Index=21", "Label=lbl_qb2", "Field=object",
                       "[Item2]", "Export=___SONIC_MODELS", "Index=8", "Label=lbl_qc3",
                       "[Item3]", "Export=___SONIC_MOTIONS", "Index=0", "Label=lbl_qd4",
                       "[Item4]", "Export=___MILES_OBJECTS", "Index=1", "Label=lbl_qe5",
                       "[Item5]", "Export=___SONIC_OBJECTS", "Index=x1", "Label=lbl_qf6" })
local schema_a = "<?xml version=\"1.0\"?>\r\n<ConfigSchema xmlns=\"http://example.invalid/\">\r\n <Groups>\r\n  <Group name=\"General\" display=\"General\">\r\n"
    .. "   <Property name=\"IncludeDir0\" display=\"Look qv\" type=\"Dirs\" defaultvalue=\"inc_a\"><HelpText>help qu</HelpText></Property>\r\n"
    .. "   <Property name = \"FurQt\" display='Fur qs' type='bool' defaultvalue='False'><HelpText>help qr</HelpText></Property>\r\n"
    .. "   <Property name=\"StyleQp\" display=\"Style qo\" type=\"Styles\" defaultvalue=\"One\"/>\r\n  </Group>\r\n </Groups>\r\n"
    .. " <Enums><Enum name=\"Dirs\"><EnumMember name=\"inc_a\" display=\"Folder qn\"/><EnumMember name=\"inc_b\" display=\"Folder qm\"/></Enum>"
    .. "<Enum name=\"Styles\"><EnumMember name=\"One\" display=\"First ql\"/><EnumMember name=\"Two\" display=\"Second qk\"/></Enum></Enums>\r\n</ConfigSchema>\r\n"
local config_a = lines({ "[General]", "IncludeDir0=inc_b", "StyleQp=Two" })
local body_a, ball_a = model(60, "b"), model(40, "c")
local function mline(path, data, size_override, hash_override)
    return path .. "\t" .. tostring(size_override or #data) .. "\t" .. (hash_override or hex64(data))
end
local manifest_a = table.concat({ mline("mod.ini", modini_a), mline("data\\chr.ini", data_a), mline("configschema.xml", schema_a), mline("figure\\m\\body.sa1mdl", body_a),
    mline("figure\\m\\ball.sa1mdl", ball_a, nil, hex64("an older ball")), mline("Prog.dll", "MZ the test's fake program"), mline("missing.txt", "gone") }, "\r\n") .. "\r\n"
M.data = {
    [A .. "mod.ini"] = modini_a, [A .. "data/chr.ini"] = data_a, [A .. "configschema.xml"] = schema_a, [A .. "config.ini"] = config_a, [A .. "mod.manifest"] = manifest_a,
    [A .. "figure/m/body.sa1mdl"] = body_a, [A .. "figure/m/ball.sa1mdl"] = ball_a, [A .. "extra/stray.sa1mdl"] = model(8), [A .. "Prog.dll"] = "MZ the test's fake program",
    [A .. "inc_a/textures/a.png"] = "pa", [A .. "inc_b/textures/b.png"] = "pb",
    -- a skin.ini beside a mod.ini: the skin.ini wins key by key
    ["gsa1/skins/sonic/Both Kinds/skin.ini"] = lines({ "char_name=Ini Rider", "char_color=00ff00" }),
    ["gsa1/skins/sonic/Both Kinds/mod.ini"] = lines({ "Name=Mod Rider Qj", "Author=Maker Qi" }),
    ["gsa1/skins/sonic/Both Kinds/m.sa1mdl"] = model(),
    -- neither: not a skin
    ["gsa1/skins/sonic/Neither One/readme.txt"] = "the test's own words",
    -- another game's mods
    ["gsa1/skins/sonic/Exe Two/mod.ini"] = lines({ "Name=x", "EXEFile=sonic2app.exe" }), ["gsa1/skins/sonic/Exe Two/m.sa1mdl"] = model(),
    ["gsa1/skins/sonic/Data Two/mod.ini"] = lines({ "CHRMODELSData=d.ini" }),
    ["gsa1/skins/sonic/Data Two/d.ini"] = lines({ "game=SA2B", "[Exports]", "[Files]", "m.sa1mdl=model" }), ["gsa1/skins/sonic/Data Two/m.sa1mdl"] = model(),
    ["gsa1/skins/sonic/Only Two/mod.ini"] = lines({ "Name=x" }), ["gsa1/skins/sonic/Only Two/models/x.sa2mdl"] = "SA2MDL\0\3--------",
    -- pictures only
    ["gsa1/skins/sonic/Pics Only/mod.ini"] = lines({ "Name=x" }), ["gsa1/skins/sonic/Pics Only/textures/P.pvmx"] = "PVMX\1",
    -- [RS2.9] paths outside the folder
    ["gsa1/skins/sonic/Bad Paths/mod.ini"] = lines({ "CHRMODELSData=../x.ini", "[ReplaceFiles]", "system\\\\XA.PVM=C:/x.pvm", "system\\\\XB.PVM=..\\\\..\\\\x.pvm",
                                                    "system\\\\XC.PVM=textures/c.pvm" }),
    ["gsa1/skins/sonic/Bad Paths/m.sa1mdl"] = model(), ["gsa1/skins/sonic/x.ini"] = "[Exports]\r\n[Files]\r\n",
    -- [RS2.15] a DLLFile naming a text file: still never opened
    ["gsa1/skins/sonic/Txt Prog/mod.ini"] = lines({ "DLLFile=notes.txt" }), ["gsa1/skins/sonic/Txt Prog/notes.txt"] = "the test's own note",
    ["gsa1/skins/sonic/Txt Prog/m.sa1mdl"] = model(),
    -- [RS2.13] a Lua error in one folder's step
    ["gsa1/skins/sonic/Zz Boom/mod.ini"] = lines({ "Name=BOOM_QH" }), ["gsa1/skins/sonic/Zz Boom/m.sa1mdl"] = model(),
    -- the mod.ini reader's notes (3.13.3: a BOM, a line over 1,023 bytes, a known key in another case, IncludeDirCount over 16) reach the log and the page
    ["gsa1/skins/sonic/Notes Mod/mod.ini"] = "\239\187\191" .. lines({ "Name=Noted Qg", "Description=" .. string.rep("q", 1100), "author=Lower Qf", "[Config]", "IncludeDirCount=20" }),
    ["gsa1/skins/sonic/Notes Mod/m.sa1mdl"] = model(),
}
M.dataDirs = {}

-- [RS2.14] [RS2.15] this test's own wrap: an open or read of a program file fails it
local programs_touched = {}
local function is_program(p)
    local l = string.lower(tostring(p))
    return string.match(l, "%.dll$") or string.match(l, "%.exe$") or string.match(l, "txt prog/notes%.txt$")
end
local real_open, real_read = file.Open, file.Read
file.Open = function(p, mode, where)
    if is_program(p) then programs_touched[#programs_touched + 1] = "open " .. tostring(p) end
    return real_open(p, mode, where)
end
file.Read = function(p, where)
    if is_program(p) then programs_touched[#programs_touched + 1] = "read " .. tostring(p) end
    return real_read(p, where)
end

-- the module's stand-in: file skins
local G = M.module({ speed = 300, features = { super = 5, frontend = 1, follower = 2, skin_file = 1, skin_pics = 1 } })
function G.TextureArchives(kind) return { { name = "SONIC", count = 8 }, { name = "CON_REGULAR", count = 20 } } end
G.LIBSA1_VERSION = "0.6.2"
G.SUPER = { KIND = 8, KIND_SONIC = 0, CREATE_QUESTION = 0x2000, ARCHIVE_QUESTION = 62, COPT_QUESTION_SPIN = 8, CREATE_WATER_FLOOR = 0x1000, NO_DRAIN = 1, KEEP_AT_ZERO = 2, START_RINGS = 50,
            CREATE_SKIN = 0x4000, ARCHIVE_SKIN = 61, COPT_SKIN_ANIM = 9, SKIN_ANIM_FLY = 1, SKIN_ANIM_WALK = 2, SKIN_ANIM_GLOW = 4, SKIN_ANIM_TRAIL = 8, SKIN_ANIM_NO_PLANT = 16,
            SKIN_ANIM_GLOW_GAME = 32, SKIN_ANIM_NO_STITCH = 64, SKIN_ANIM_STITCH_HALF = 128 }
local descs = {}
function G.SkinCheck(desc)
    descs[#descs + 1] = desc
    local files = {}
    for i, f in ipairs(desc.files or {}) do
        files[#files + 1] = { name = f.name, role = i == 1 and "ball" or "body", bytes = #f.data, version = 3, nodes = 73, depth = 7, shape = "0A0B0C0D", models = 22, points = 100,
                              triangles = 200, textures = 2, vcolors = 0, unit_over = 0, told = "measure", told_agrees = 1 }
    end
    local found = 0
    for _ in ipairs(desc.items or {}) do found = found + 1 end
    return true, { fault = "", reason = "", files = files, parts = 22, triangles = 200, ball_triangles = 60, items_found = math.max(0, found - 1), items_missing = found > 0 and 1 or 0,
                   roles_disagree = 0, pictures = {} }
end
function G.SkinPreload(desc) return desc.files ~= nil, { fault = desc.files and "" or "host", reason = "not loaded", archive = 66, slot = 2, generation = 1 } end
function G.SetCharOption() return true end
function G.SetVoiceless() return true end

-- the log, recorded (GSA1.Log is made by cl_log.lua before the features)
local logged = {}
local real_load = M.load
M.load = function(rel)
    local r = real_load(rel)
    if rel == "gsa1/cl_log.lua" and GSA1 and GSA1.Log then
        local real_log = GSA1.Log
        GSA1.Log = function(kind, fmt, ...)
            local okf, text = pcall(string.format, fmt, ...)
            logged[#logged + 1] = kind .. "  " .. (okf and text or tostring(fmt))
            return real_log(kind, fmt, ...)
        end
    end
    -- [RS2.13] a reader that raises a Lua error on one folder's mod.ini (installed the moment the pure readers load)
    if rel == "gsa1/feat/sh_skinsmod.lua" and GSA1 and GSA1.SkinsModRead then
        local R = GSA1.SkinsModRead
        local inner = R.ModIni
        R.ModIni = function(text)
            if type(text) == "string" and string.find(text, "BOOM_QH", 1, true) then error("the test's own error in one folder") end
            return inner(text)
        end
    end
    return r
end
local function said(pat)
    for _, l in ipairs(logged) do if string.find(l, pat, 1, true) then return l end end
    return nil
end
GSA1 = nil
M.included = {}
local okload, err = pcall(M.load, "autorun/gsa1_autorun.lua")
M.load = real_load
local errs = GSA1 and GSA1.FeatureFileErrors or {}
check(okload and #errs == 0, "the addon's client files load (%s)", tostring(err or errs[1] or "no error"))
if not okload or #errs > 0 then return done() end
GSA1.LoadModule()
local K, I, F, P, B = GSA1.Skins, GSA1.SkinsIni, GSA1.SkinsFile, GSA1.ModsPage, GSA1.SkinsMod
check(B and B.Claims and B.Read and B.R == GSA1.SkinsModRead, "feat/cl_skinsmod.lua made the branch GSA1.SkinsMod (Claims, Read) over the pure readers")

local function row_of(name)
    for _, r in ipairs(F.found or {}) do if r.folder_name == name then return r end end
    return nil
end
local function entry_of(name)
    local r = row_of(name)
    return r and r.entry
end

-- 1. the first look (before cl_skinsmod.lua loaded) and the look one frame later -------------------------------------------------------------------------------------------------------------------
do
    local r = row_of("Test Mod A")
    check(r and r.status == "refused" and (r.why == F.PENDING_MOD or string.find(tostring(r.why), "Mod Loader reader", 1, true)), "the first look, before the branch loads: a Mod Loader mod is put aside (%s)",
        tostring(r and r.why))
    check(said("the Mod Loader reader loaded after the first look") ~= nil, "the branch's own line says the next look reads it")
    run_timers()
    local e = entry_of("Test Mod A")
    check(e ~= nil and e.kind == "modloader" and e.modloader == true, "one frame later: Test Mod A is a Mod Loader skin")
end
local e = entry_of("Test Mod A")
if not e then return done() end

-- 2. the entry (3.13.4, 3.13.6) -------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    check(e.id == "test_mod_a" and e.char_name == "Rider Qz Deluxe" and e.key_source.char_name == "mod" and e.title == "Test Mod A",
        "its name from mod.ini's Name (the screen), its console name and its title in lists and logs from the folder ([RS2.10]) (%s, %s, %s)", tostring(e.id), tostring(e.char_name), tostring(e.title))
    check(e.char_nameplate == "BY Maker Qy" and e.key_source.char_nameplate == "mod", "the plate: BY and the mod's author (answer 41's default)")
    check(e.ini_upgrades == "auto" and e.use_life_icon == true and e.voice == true and e.glow_color == nil and e.trail_color == nil, "the other defaults: upgrades auto, the life icon by measure, Sonic's voice, the game's colours")
    local rels = {}
    for _, m in ipairs(e.models or {}) do rels[#rels + 1] = m.rel end
    check(table.concat(rels, ",") == "figure/m/ball.sa1mdl,figure/m/body.sa1mdl", "the models are exactly the data INI's model files in the folder, sorted (%s)", table.concat(rels, ","))
    check(type(e.items) == "table" and e.items.text == data_a and #e.items == 3, "the items for Sonic go into the desc, with the data INI's text (%d)", type(e.items) == "table" and #e.items or -1)
    local kinds, labels = {}, {}
    for _, it in ipairs(e.items or {}) do
        kinds[#kinds + 1] = it.kind
        labels[#labels + 1] = string.sub(e.items.text, it.at, it.at + it.len - 1)
        check(it.label == nil, "an item's label is its place in the text, never a string of its own")
    end
    check(table.concat(kinds, ",") == "object,action,attach" and table.concat(labels, ",") == "lbl_qa1,lbl_qb2,lbl_qc3", "the items: object, action, attach, each label at its place (%s)", table.concat(labels, ","))
    check(e.never and e.never[1] == "Prog.dll", "the DLLFile is on I.Open's never-open list")
    check(e.pic_dirs and #e.pic_dirs == 1 and e.pic_dirs[1] == "inc_b", "the include folder: config.ini's choice over mod.ini's (%s)", table.concat(e.pic_dirs or {}, ","))
    check(e.mod.includes[1] and e.mod.includes[1].why ~= nil and e.mod.includes[1].rel == nil, "an include folder that is not in the folder is not used, with its reason")
    check(e.mod.unlisted_models == 1, "a model file the data INI does not list is counted, not used")
    check(type(e.hash_extra) == "string" and string.find(e.hash_extra, modini_a, 1, true) == 1, "the identity covers mod.ini and the data INI")
end

-- 3. the log ([RS2.10]: no mod.ini value, setting's words, label or pack entry name; by the folder; counts) ---------------------------------------------------------------------------------------------
do
    check(said("sonic/Test Mod A is a Mod Loader mod: mod.ini") ~= nil and said("name from mod.ini (15 bytes)") ~= nil and said("plate from the mod's Author (8 bytes)") ~= nil,
        "the found line: by the folder, the name and plate by their byte counts")
    check(said("self-check: sonic/Test Mod A: file.Find gives the folder as \"Test Mod A\"; mod.ini read") ~= nil, "self-check line 2: the folder as found, each file read N of N bytes")
    check(said("its program Prog.dll (26 bytes) is never run") ~= nil, "the program line: its name and size only")
    check(said("Its data INI data/chr.ini") ~= nil and said("4 items for sonic (1 objects, 1 animations, 1 attaches, 1 motions: not read), 1 for other characters (tails), 1 not understood") ~= nil,
        "the data INI line with its counts, the other characters named")
    check(said("settings: 3 (2 lists, 1 switches, 0 other), 1 of them include folders G-SA1 uses") ~= nil, "the settings line: counts only")
    check(said("mod.manifest: 7 files, 6 sizes equal, 0 differ, 1 missing") ~= nil, "the manifest line at the scan (the program by size only)")
    local bad = {}
    for _, word in ipairs({ "Rider Qz", "Maker Qy", "words qw", "Look qv", "help qu", "Fur qs", "help qr", "Style qo", "Folder qn", "Folder qm", "First ql", "Second qk",
                            "lbl_q", "FurQt", "StyleQp", "Mod Rider Qj", "Maker Qi", "Noted Qg", "NOTED QG", "Lower Qf", "LOWER QF", "qqqqqqqq" }) do
        for _, l in ipairs(logged) do
            if string.find(l, word, 1, true) then
                bad[#bad + 1] = word
                break
            end
        end
    end
    check(#bad == 0, "[RS2.10] no mod.ini value, setting name or words, or label in the log (%s)", table.concat(bad, ", "))
end

-- 4. the other folders (3.13.1) ---------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local b = entry_of("Both Kinds")
    check(b and b.kind == "modloader" and b.title == "Ini Rider" and b.key_source.char_name == "skin.ini" and b.char_nameplate == "BY Maker Qi" and b.key_source.char_nameplate == "mod"
        and b.char_color == "00ff00", "a skin.ini beside a mod.ini wins key by key; the rest from the mod")
    local function refused(name, word)
        local r = row_of(name)
        return r and r.status == "refused" and string.find(tostring(r.why), word, 1, true) ~= nil, r and r.why
    end
    local ok, why = refused("Neither One", "no skin.ini or mod.ini")
    check(ok, "neither a skin.ini nor a mod.ini: not a skin (%s)", tostring(why))
    for _, n in ipairs({ "Exe Two", "Data Two", "Only Two" }) do
        ok, why = refused(n, "a mod for another game")
        check(ok, "%s: a mod for another game (%s)", n, tostring(why))
    end
    ok, why = refused("Pics Only", "pictures only, no model")
    check(ok, "a mod with pictures only: not a skin in this version (%s)", tostring(why))
    local bp = entry_of("Bad Paths")
    check(bp and #(bp.models or {}) == 1 and bp.models[1].rel == "m.sa1mdl", "[RS2.9] CHRMODELSData=../x.ini: that entry refused, the models found by looking")
    local notes = table.concat(bp and bp.mod.notes or {}, "\n")
    check(bp and string.find(notes, "CHRMODELSData", 1, true) and string.find(notes, "not a path inside the folder", 1, true), "[RS2.9] ... with its line")
    local arcs = {}
    for _, p in ipairs(bp and bp.mod.replace or {}) do arcs[#arcs + 1] = p.archive .. "=" .. p.rel end
    check(table.concat(arcs, ",") == "XC=textures/c.pvm", "[RS2.9] ReplaceFiles values C:/x.pvm and ..\\..\\x.pvm refused, the one inside kept (%s)", table.concat(arcs, ","))
    local tp = entry_of("Txt Prog")
    check(tp and tp.never and tp.never[1] == "notes.txt", "[RS2.15] a DLLFile naming a .txt file is on the never-open list too")
    ok, why = refused("Zz Boom", "G-SA1 error")
    check(ok and entry_of("Test Mod A") and entry_of("Both Kinds"), "[RS2.13] a Lua error in one folder's step: that folder refused, the others listed (%s)", tostring(why))
    -- the mod.ini reader's notes (3.13.3: each difference from the Loader's reading noted) reach the log, by line number and G-SA1's own key name, never a value
    local nm = entry_of("Notes Mod")
    check(nm and nm.kind == "modloader" and nm.char_name == "Noted Qg", "a mod.ini with a BOM, a long line and a key in another case is still read (%s)", tostring(nm and nm.char_name))
    check(said("sonic/Notes Mod: its mod.ini: a UTF-8 byte-order mark at the start: skipped") ~= nil, "the log notes mod.ini's byte-order mark")
    check(said("sonic/Notes Mod: its mod.ini: 1 lines over 1023 bytes skipped whole (first: line 2)") ~= nil, "the log notes mod.ini's line over 1,023 bytes")
    check(said("sonic/Notes Mod: its mod.ini: line 3: the key Author in another case: the Mod Loader does not read this key either; not used") ~= nil,
        "the log notes a known key in another case, by its line and G-SA1's own name for it")
    check(said("sonic/Notes Mod: its mod.ini: IncludeDirCount is 20: the first 16 are read") ~= nil, "the log notes more include folders than G-SA1 reads")
end

-- 5. the check pass: the models' bytes pass through F.ReadModels, the manifest's SHA-256 (self-check line 2), the items in the desc -------------------------------------------------------------------
do
    local files, total = F.ReadModels(e, "check")
    check(#files == 2 and total == #body_a + #ball_a, "F.ReadModels passed through unchanged: 2 files, %d bytes", total or -1)
    check(said("self-check: sonic/Test Mod A: SHA-256 of figure/m/body.sa1mdl (" .. #body_a .. " bytes) equals the mod's mod.manifest: yes") ~= nil, "self-check: the body's SHA-256 equals the manifest's")
    check(said("SHA-256 of figure/m/ball.sa1mdl (" .. #ball_a .. " bytes) differs from the mod's mod.manifest (SHA-256): changed after download; used as it is") ~= nil,
        "a manifest mismatch is reported, never a refusal")
    local n_before = #logged
    F.ReadModels(e, "preload")
    local again = 0
    for i = n_before + 1, #logged do if string.find(logged[i], "SHA-256 of figure/m/", 1, true) then again = again + 1 end end
    check(again == 0, "a second read of the same files says nothing again")
    local ms = e.mod.manifest_state
    check(ms.sha_equal == 4 and ms.sha_differ == 1 and ms.read == 5, "the manifest's count: mod.ini, the data INI, the schema and the body equal, the ball differs (%d, %d, %d)", ms.sha_equal, ms.sha_differ, ms.read)
    -- the check itself, through the stand-in module
    local okc = F.Check(e)
    local d = descs[#descs]
    check(okc and d and d.items and d.items.text == data_a and #d.items == 3 and d.items[2].at == e.items[2].at, "the check hands the items to gsa1.SkinCheck as places in the data INI's text")
    M.T = M.T + 1
    local think = M.hooks.Think and M.hooks.Think.gsa1_skinsmod
    check(think ~= nil, "the branch's Think hook is there")
    if think then think() end
    check(said("sonic/Test Mod A: 2 of the 3 items handed to libsa1 name a label in its files; 1 in none: ignored") ~= nil, "after the check: the items line from the report")
    check(said("the data INI and the measure agree on 2 of 2 files (2 told by both, 0 by one alone), 0 disagree") ~= nil, "after the check: the roles against the data INI")
end

-- 6. the Mods page's rows (order 300: MODSPAGE_API.md) --------------------------------------------------------------------------------------------------------------------------------------------------
local function new_form()
    local Fm = { rows = {} }
    local function add(kind, a, b)
        local p = { kind = kind, a = a, b = b, items = {} }
        function p:SetText(t) self.text = t end
        function p:SetTextColor(c) self.color = c end
        function p:AddChoice(t, dd, sel) self.items[#self.items + 1] = { t, dd, sel } end
        if kind == "Help" or kind == "ControlHelp" then p.text = a end
        Fm.rows[#Fm.rows + 1] = p
        return p
    end
    function Fm:Help(t) return add("Help", t) end
    function Fm:ControlHelp(t) return add("ControlHelp", t) end
    function Fm:CheckBox(label, c) return add("CheckBox", label, c) end
    function Fm:NumSlider(label, c) return add("NumSlider", label, c) end
    function Fm:ComboBox(label, c) return add("ComboBox", label, c) end
    function Fm:Button(t, c) return add("Button", t, c) end
    function Fm:AddItem(p) Fm.rows[#Fm.rows + 1] = p end
    function Fm:ClearControls() Fm.rows = {} end
    return Fm
end
vgui.Create = function() return setmetatable({}, { __index = function() return function() end end }) end
do
    local form = new_form()
    P.BuildPage(form)
    local bound, combo, greyed, text = {}, nil, {}, {}
    for _, r in ipairs(form.rows) do
        if r.kind == "CheckBox" and type(r.b) == "string" then bound[r.b] = true end
        if r.kind == "ComboBox" and r.gsa1ConVar then
            bound[r.gsa1ConVar] = true
            if r.gsa1ConVar == "gsa1_skins_modsettings" then combo = r end
        end
        if r.gsa1Greyed then greyed[#greyed + 1] = tostring(r.text) end
        if r.text then text[#text + 1] = tostring(r.text) end
    end
    for _, name in ipairs({ "gsa1_skins_modloader", "gsa1_skins_manifest", "gsa1_skins_modsettings" }) do
        check(GSA1.CONVARS[name] ~= nil and bound[name], "every row a ConVar with its control: %s", name)
    end
    local all = table.concat(text, "\n")
    check(combo and string.find(tostring(combo.a), "sonic/Test Mod A: Look qv", 1, true) and #combo.items == 3 and combo.items[1][2] == "" and combo.items[2][2] == "inc_a"
        and combo.items[3][2] == "inc_b", "the IncludeDir setting is a working combo: as the mod is set, then its folders")
    local g = table.concat(greyed, "\n")
    check(string.find(g, "Fur qs: off (the mod's default). The mod's own program (Prog.dll) reads this; G-SA1 never runs it.", 1, true) ~= nil
        and string.find(g, "Style qo: Second qk (your choice in the Mod Manager). The mod's own program (Prog.dll) reads this", 1, true) ~= nil,
        "every other setting greyed with its words, its value and the reason (on the page only)")
    check(string.find(g, "Its program Prog.dll (26 bytes) is never run.", 1, true) ~= nil, "the program line, greyed")
    check(string.find(all, "Its data INI data/chr.ini", 1, true) ~= nil and string.find(all, "Its mod.manifest: 7 files", 1, true) ~= nil, "the live lines: the data INI, the manifest")
    -- choosing the other folder: the pictures' folders change at once, kept in gsa1_skins_modsettings
    if combo and combo.OnSelect then combo.OnSelect(combo, 2, "inc_a", "inc_a") end
    check(GetConVar("gsa1_skins_modsettings"):GetString() == "test_mod_a/IncludeDir0=inc_a" and e.pic_dirs[1] == "inc_a", "the choice is kept and taken at once (%s)",
        GetConVar("gsa1_skins_modsettings"):GetString())
    if combo and combo.OnSelect then combo.OnSelect(combo, 1, "", "") end
    check(GetConVar("gsa1_skins_modsettings"):GetString() == "" and e.pic_dirs[1] == "inc_b", "'as the mod is set' takes the choice away again")
    check(string.find(all, "its mod.ini: a UTF-8 byte-order mark at the start: skipped", 1, true) ~= nil, "the page shows the mod.ini reader's notes under the mod")
    check(string.find(all, "its mod.ini: line 3: the key Author in another case", 1, true) ~= nil, "... the key in another case too")
    -- a choice of a folder the mod does not have (typed in the console, or a folder removed since): the combo stays, so the choice can be undone on the page
    RunConsoleCommand("gsa1_skins_modsettings", "test_mod_a/IncludeDir0=inc_z")
    check(#(e.pic_dirs or {}) == 0 and e.mod.includes[0] and e.mod.includes[0].why == "not in the mod's folder", "a missing folder chosen: no include folder, with its reason")
    local form2 = new_form()
    P.BuildPage(form2)
    local combo2, help2 = nil, nil
    for i, r in ipairs(form2.rows) do
        if r.kind == "ComboBox" and r.gsa1ConVar == "gsa1_skins_modsettings" and string.find(tostring(r.a), "sonic/Test Mod A: Look qv", 1, true) then
            combo2 = r
            help2 = form2.rows[i + 1] and form2.rows[i + 1].text
        end
    end
    local sel
    for _, it in ipairs(combo2 and combo2.items or {}) do if it[3] then sel = it[2] end end
    check(combo2 ~= nil and #combo2.items == 4 and sel == "inc_z", "after a choice of a missing folder the IncludeDir0 combo is still there, the choice shown selected (%s)", tostring(sel))
    check(help2 and string.find(tostring(help2), "now none: inc_z is not in the mod's folder (from your choice here)", 1, true) ~= nil, "... with the reason under it (%s)", tostring(help2))
    if combo2 and combo2.OnSelect then combo2.OnSelect(combo2, 1, "", "") end
    check(GetConVar("gsa1_skins_modsettings"):GetString() == "" and e.pic_dirs[1] == "inc_b", "... and 'as the mod is set' undoes it from the page")
end

-- 7. gsa1_skins_modloader off and on -------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    RunConsoleCommand("gsa1_skins_modloader", "0")
    local r = row_of("Test Mod A")
    check(r and r.status == "refused" and string.find(tostring(r.why), "reading them is off", 1, true), "off: a Mod Loader mod is not a skin (%s)", tostring(r and r.why))
    local b = entry_of("Both Kinds")
    check(b and b.kind == "ini" and said("sonic/Both Kinds: a mod.ini beside its skin.ini: Mod Loader mods are off") ~= nil, "off: a skin.ini beside a mod.ini is a skin.ini skin, noted")
    RunConsoleCommand("gsa1_skins_modloader", "1")
    check(entry_of("Test Mod A") ~= nil and entry_of("Test Mod A").kind == "modloader", "on again: the mod is a skin again")
end

-- 8. nothing written, nothing outside a skin folder, no program touched ---------------------------------------------------------------------------------------------------------------------------------
do
    local wrote = {}
    for _, w in ipairs(M.dataWrites or {}) do
        local p = tostring(w[2])
        if string.find(p, "gsa1/skins/", 1, true) or string.match(p, "%.ini$") then wrote[#wrote + 1] = w[1] .. " " .. p end
    end
    check(#wrote == 0, "no write in a skin folder and no write ending .ini (%s)", table.concat(wrote, "; "))
    local outside = {}
    for _, rd in ipairs(M.dataReads or {}) do
        local p = string.match(tostring(rd), "^%a+ (.*)$") or tostring(rd)
        if string.find(p, "..", 1, true) or string.find(p, ":", 1, true) or string.sub(p, 1, 1) == "/" or not string.find(p, "^gsa1/") then outside[#outside + 1] = p end
    end
    check(#outside == 0, "no path outside the skins folder (%s)", table.concat(outside, "; "))
    check(#programs_touched == 0, "[RS2.15] no program file opened or read (%s)", table.concat(programs_touched, "; "))
    local opened_dll = 0
    for _, p in ipairs(M.dataOpens or {}) do if string.match(string.lower(p), "%.dll$") then opened_dll = opened_dll + 1 end end
    check(opened_dll == 0 and I.programs >= 0, "the mock's own record agrees: no .dll opened")
end

info("logged %d lines", #logged)
return done()
