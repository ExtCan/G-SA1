-- feat_skinsfile_test.lua - G2-G6 with G5-K and G5-S of sadc docs/research/gsa1_100_skins.md 6 (1.0.0-beta1b): the scan of garrysmod/data/gsa1/skins, the entries, Character Select's list, the
-- check pass, the first use, the render option's 72 combinations, the per-skin settings, the life icon filter, the followers, the never-write and never-outside rules, one folder's error never
-- stopping the others ([RS2.13]), and the scan again on a real NTFS folder (G6). The whole addon through its autorun in Garry's Mod's own LuaJIT (tests/lua_host.c), tests/lua_mock.lua's DATA
-- tree, a stand-in of the module's file-skin calls. The other R1b lanes' files (the Mod Loader reader, the pictures) are left out here (their own tests cover them); a stand-in Mod Loader branch
-- tests the seam. Every input is this test's own words and numbers: no owner's file, no mod's file.
-- 1.0.0-beta2 (beta 1c's part, lane b2-1c-gsa1; sadc build/research/plan100b2/1c section 7 G5-P): the rows of Super Sonic, the upgrade models, the Light Speed glow and the quills and
-- each skin's own Quills row: F.AnimValue over every combination with a module before skin_file 2 and one at 2, the module's names present and absent; the upgrade circle's class;
-- the words, the log lines, the rows greyed without the module. The module of the other sections is beta 1b2's (skin_file 1): their words say what it lacks.
--   lua_host tests/feat_skinsfile_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_skinsfile_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
local cookies = {}
cookie = { GetNumber = function(k, d) return tonumber(cookies[k]) or d end, Set = function(k, v) cookies[k] = v end, GetString = function(k, d) return cookies[k] or d end }
vgui.Create = function() return setmetatable({}, { __index = function() return function() end end }) end

-- the other lanes' files are left out (empty), so this test checks this lane's files alone
for _, f in ipairs({ "gsa1/feat/sh_skinsmod.lua", "gsa1/feat/cl_skinsmod.lua", "gsa1/feat/sh_skinpics.lua", "gsa1/feat/cl_skinpics.lua" }) do M.virtual[f] = "-- (left out by feat_skinsfile_test)" end

-- a model file of the test's own: the 8 magic bytes and filler
local function model(n) return "SA1MDL\0\3" .. string.rep("\0", n or 24) end
local CRLF = "\r\n"
local function ini(t) return table.concat(t, CRLF) .. CRLF end
local function tree()
    return {
        ["gsa1/skins/sonic/Test Skin (A)/Skin.INI"] = ini({ "skin_for=Sonic ## the base", "char_name=Test Rider", "char_color=12ab9f", "These are plain words.", "upgrade_model_compatibility=none" }),
        ["gsa1/skins/sonic/Test Skin (A)/models/body.sa1mdl"] = { data = model(40), time = 1700000100 },
        ["gsa1/skins/sonic/Test Skin (A)/models/sub/ball.SA1MDL"] = model(30),
        ["gsa1/skins/sonic/Test Skin (A)/models/a/b/c/too_deep.sa1mdl"] = model(10),
        ["gsa1/skins/sonic/Test Skin (A)/readme.txt"] = "the test's own note",
        ["gsa1/skins/sonic/metalsonic/hud/generated.txt"] = "name.png\n",
        ["gsa1/skins/sonic/Bad Ini/skin.ini"] = "skin_for=sonic\0\n",
        ["gsa1/skins/sonic/No Magic/skin.ini"] = ini({ "skin_for=sonic" }),
        ["gsa1/skins/sonic/No Magic/models/x.sa1mdl"] = "NOTAMODEL-------",
        ["gsa1/skins/sonic/Too Big/skin.ini"] = ini({ "skin_for=sonic" }),
        ["gsa1/skins/sonic/Too Big/models/big.sa1mdl"] = "SA1MDL\0\3" .. string.rep("\0", 4 * 1024 * 1024 + 1 - 8),
        ["gsa1/skins/knuckles/Knux Skin/skin.ini"] = ini({ "skin_for=Knuckles" }),
        ["gsa1/skins/knuckles/Knux Skin/models/k.sa1mdl"] = model(),
        ["gsa1/skins/sonic/Wrong Base/skin.ini"] = ini({ "skin_for=Knuckles" }),
        ["gsa1/skins/sonic/Wrong Base/models/w.sa1mdl"] = model(),
        ["gsa1/skins/sonic/Zeta Skin/skin.ini"] = ini({ "char_name=Zeta", "voice=false", "glow_color=#7f00ff", "trail_color=00ffcc", "use_life_icon=true",
                                                        "life_icon_location=HUD/life.png" }),
        ["gsa1/skins/sonic/Zeta Skin/models/z.sa1mdl"] = model(),
        ["gsa1/skins/sonic/Zeta Skin/HUD/life.png"] = "\137PNG\r\n\26\n\0\0\0\13IHDR\0\0\0\128\0\0\0\128\8\6\0\0\0",
        ["gsa1/skins/sonic/Only Words/readme.txt"] = "no skin here",
        ["gsa1/skins/Sonik/Lost/skin.ini"] = ini({ "skin_for=sonic" }),
    }
end
M.data, M.dataDirs = tree(), { ["gsa1/skins/sonic/Empty Folder"] = true }

-- the module's stand-in: file skins (gsa1.SkinCheck / SkinPreload), the front end, the options
local G = M.module({ speed = 300, features = { super = 5, frontend = 1, follower = 2, skin_file = 1, skin_pics = 1 } })
-- the base's archives by name, CON_REGULAR among them (the HUD's lives icon: feat/cl_hud.lua H.ConArchive)
function G.TextureArchives(kind) return { { name = "SONIC", count = 8 }, { name = "SON_EFF", count = 4 }, { name = "CON_REGULAR", count = 20 } } end
G.LIBSA1_VERSION = "0.6.2"
G.SUPER = { KIND = 8, KIND_SONIC = 0, CREATE_QUESTION = 0x2000, ARCHIVE_QUESTION = 62, COPT_QUESTION_SPIN = 8, CREATE_WATER_FLOOR = 0x1000, NO_DRAIN = 1, KEEP_AT_ZERO = 2, START_RINGS = 50,
            CREATE_SKIN = 0x4000, ARCHIVE_SKIN = 61, COPT_SKIN_ANIM = 9, SKIN_ANIM_FLY = 1, SKIN_ANIM_WALK = 2, SKIN_ANIM_GLOW = 4, SKIN_ANIM_TRAIL = 8, SKIN_ANIM_NO_PLANT = 16,
            SKIN_ANIM_GLOW_GAME = 32, SKIN_ANIM_NO_STITCH = 64, SKIN_ANIM_STITCH_HALF = 128 }
G.FOLLOWER = { SKIN = 1 }
local mod = { checks = {}, preloads = {}, loaded = {}, refuse = {}, waits = {} }
local function report(desc, slot)
    local files = {}
    for _, f in ipairs(desc.files or {}) do files[#files + 1] = { name = f.name, role = (#files == 0) and "body" or "ball", bytes = #f.data, version = 3, nodes = 73, depth = 7, shape = "0A0B0C0D",
                                                                   models = 22, points = 100, triangles = 200, textures = 2, vcolors = 0, unit_over = 0 } end
    return { fault = "", reason = "", files = files, parts = 22, triangles = 200, ball_triangles = 60, slot = slot, archive = slot and (64 + slot) or nil, generation = 1,
             pictures = { { set = "base", number = 0, position = 0, status = "no source", fill = "checker" }, { set = "hud", number = 12, position = 1, status = "ok", fill = "picture" } } }
end
function G.SkinCheck(desc)
    mod.checks[#mod.checks + 1] = desc
    if mod.refuse[desc.id] then return false, { fault = "files", reason = "a test's refusal" } end
    return true, report(desc, nil)
end
local nslot = 0
function G.SkinPreload(desc)
    mod.preloads[#mod.preloads + 1] = desc
    if mod.loaded[desc.id] then return true, mod.loaded[desc.id] end
    if not desc.files then return false, { fault = "host", reason = "not loaded" } end
    if mod.waits[desc.id] then return false, { fault = "not_now", reason = "16 skins are loaded" } end
    nslot = nslot + 1
    mod.loaded[desc.id] = report(desc, nslot + 1)
    return true, mod.loaded[desc.id]
end
local options, voiceless = {}, {}
function G.SetCharOption(id, opt, v)
    options[#options + 1] = { id = id, opt = opt, v = v }
    return true
end
function G.SetVoiceless(id, on)
    voiceless[id] = on
    return true
end
local fe = { calls = 0, refuse = {} }
function G.FrontendSkin(desc, quiet)
    fe.calls = fe.calls + 1
    if desc and desc.source == "file" then
        if fe.refuse[desc.id] then return nil, "a test's refusal", "invalid" end
        if not mod.loaded[desc.id] then return nil, "not loaded", "not_loaded" end
    end
    fe.on, fe.quiet = desc, quiet
    return true
end

-- the log, recorded
local logged = {}
local function load_addon()
    GSA1 = nil
    M.included = {}
    local ok, err = pcall(M.load, "autorun/gsa1_autorun.lua")
    local errs = GSA1 and GSA1.FeatureFileErrors or {}
    check(ok and #errs == 0, "the addon's client files load (%s)", tostring(err or errs[1] or "no error"))
    if not ok or #errs > 0 then return false end
    GSA1.LoadModule()
    return true
end
local real_log
local function hook_log()
    real_log = GSA1.Log
    GSA1.Log = function(kind, fmt, ...)
        local okf, text = pcall(string.format, fmt, ...)
        logged[#logged + 1] = kind .. "  " .. (okf and text or tostring(fmt))
        if real_log then return real_log(kind, fmt, ...) end
    end
end
local function said(pat)
    for _, l in ipairs(logged) do if string.find(l, pat, 1, true) then return l end end
    return nil
end
-- GSA1.Log is made by cl_log.lua before the features: hook it there, so the scan at load is recorded too
local real_load = M.load
M.load = function(rel)
    local r = real_load(rel)
    if rel == "gsa1/cl_log.lua" and GSA1 and GSA1.Log then hook_log() end
    return r
end
if not load_addon() then return done() end
M.load = real_load
local K, I, F, P, S = GSA1.Skins, GSA1.SkinsIni, GSA1.SkinsFile, GSA1.ModsPage, GSA1.CharSelect
if not (F and F.Scan and P) then
    check(false, "GSA1.SkinsFile and GSA1.ModsPage exist")
    return done()
end

-- G2. THE SCAN ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function row_of(name)
    for _, r in ipairs(F.found) do if r.folder_name == name then return r end end
    return nil
end
do
    local list = K.ForCharacter("sonic")
    check(table.concat(list, " ") == "sonic metalsonic mechasonic test_skin_a zeta_skin", "the list: Sonic, Metal, Mecha, then the custom skins in the scan's order (%s)", table.concat(list, " "))
    local a = K.SKINS.test_skin_a
    check(a and a.custom and a.folder == "gsa1/skins/sonic/Test Skin (A)" and a.title == "Test Rider" and a.char_color == "12ab9f" and a.kind == "ini",
        "Test Skin (A): its folder as found (mixed case, a space, brackets), its name and colour from Skin.INI")
    check(a and #a.models == 2 and a.models[1].rel == "models/body.sa1mdl" and a.models[2].rel == "models/sub/ball.SA1MDL",
        "the model files: *.sa1mdl in any case, at most 3 levels down, sorted (%s)", a and tostring(#a.models) or "-")
    check(a and string.match(a.identity, "^file:sonic/test_skin_a#%x%x%x%x%x%x%x%x$") ~= nil, "the identity file:sonic/<id>#<8 hex> (%s)", a and a.identity or "-")
    check(a and a.ini_upgrades == "none" and a.upgrade_model_compatibility == "none" and S.BallTint ~= nil, "upgrades: the file's word none, the circle's class none (red)")
    local z = K.SKINS.zeta_skin
    check(z and z.title == "Zeta" and z.ini_voice == false and z.voice == false and z.glow_color == "7f00ff" and z.trail_color == "00ffcc" and z.use_life_icon == true
        and z.ini_upgrades == "auto" and z.upgrade_model_compatibility == "none", "Zeta: voice=false, its colours, its life icon; no upgrades line: auto, red in beta 1b")
    check(K.SKINS.metalsonic and not row_of("metalsonic"), "the built-in skin's picture folder (metalsonic/hud) is not a custom skin")
    local want = { ["Bad Ini"] = "not a text file", ["No Magic"] = "no usable model file", ["Too Big"] = "the most is 4194304", ["Knux Skin"] = "only Sonic can wear a skin",
                   ["Wrong Base"] = "skin_for says knuckles but the folder is under sonic", ["Only Words"] = "no skin.ini or mod.ini" }
    local bad = {}
    for name, w in pairs(want) do
        local r = row_of(name)
        if not (r and r.status == "refused" and string.find(tostring(r.why), w, 1, true)) then bad[#bad + 1] = name .. ": " .. tostring(r and r.why) end
    end
    check(#bad == 0, "every refusal with its reason (%s)", table.concat(bad, "; "))
    check(row_of("Empty Folder") == nil and row_of("Lost") == nil, "an empty folder is silent; a folder under an unknown character folder is skipped")
    check(said("not a character folder") ~= nil, "the unknown character folder's line")
    local scan = said("looked in garrysmod/data/gsa1/skins")
    check(scan and string.find(scan, "2 character folders", 1, true) and string.find(scan, "2 skin.ini skins", 1, true) and string.find(scan, "1 built-in picture folders", 1, true),
        "the scan line (%s)", tostring(scan))
    local found = said("found sonic/Zeta Skin: skin.ini")
    check(found and string.find(found, "voice given, glow_color given, trail_color given", 1, true), "the found line names the three keys (%s)", tostring(found))
    local listed = said("sonic/Zeta Skin is \"Zeta\" (console name zeta_skin), skin 5/5 of Sonic")
    check(listed ~= nil and string.find(listed, "voice off (voice=false)", 1, true) and string.find(listed, "glow its colour 7f00ff", 1, true), "the listed line, the counter 5/5 (%s)",
        tostring(listed or said("console name zeta_skin")))
    check(said("keys, 1 line of plain words, 0 notes; the three keys of answer 33: voice false, glow 7f00ff, trail hue 168 read from the sample") ~= nil and said("self-check: the skin.ini reader on G-SA1's own sample: 8 keys") ~= nil,
        "self-check 1: the reader on G-SA1's own sample, with the three keys")
    check(said("self-check: file.Find in DATA: names as found") ~= nil and said("module file skins: yes (libsa1 0.6.2)") ~= nil, "self-check 1: the names as found and the module's file skins")
    check(said("; file.Time in DATA: yes (a model file's time is a date)") ~= nil, "self-check 1: file.Time gives a date (the Mods page's look sees an edit of the same size by it)")
    local lz = said("sonic/Zeta Skin is \"Zeta\"")
    check(lz and string.find(lz, "upgrades auto (found), the upgrade circle red (this G-SA1 module draws no upgrade piece on a custom skin: it needs the 1.0.0-beta2 module)", 1, true) ~= nil
        and not string.find(lz, "plate plate", 1, true) and string.find(lz, "; plate \"Zeta\", colour", 1, true) ~= nil and string.find(lz, "; glow while Super the Super form's own; ", 1, true) ~= nil,
        "the listed line: the plate once, the upgrade circle red with a module before skin_file 2, the glow while Super (%s)", tostring(lz))
    check(said("custom skins in this version: the plain parts only: Super Sonic, the upgrade pieces, the aura model and the quill sway on a custom skin need the 1.0.0-beta2 module (module ") ~= nil
        and said("beta 1c") == nil, "the module's line once: a module before skin_file 2 draws the plain parts only (no \"beta 1c\" word in the log)")
    check(I.programs == 0, "no program file was asked for")
end

-- G3. NEVER OUTSIDE, NEVER A WRITE -------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function outside()
    local bad = {}
    -- (every binary open of DATA and every listing under it is this lane's; other features read their own text files of DATA with file.Read)
    for _, p in ipairs(M.dataOpens or {}) do
        if not string.find(string.lower(p), "^gsa1/skins/") then bad[#bad + 1] = "open " .. p end
    end
    for _, r in ipairs(M.dataReads or {}) do
        local what, path = string.match(r, "^(%a+) (.*)$")
        if (what == "find" or what == "size") and string.find(string.lower(path), "skins", 1, true) and not string.find(string.lower(path), "^gsa1/skins") then bad[#bad + 1] = r end
    end
    return bad
end
do
    local b = outside()
    check(#b == 0, "every DATA path read is under gsa1/skins (%s)", table.concat(b, ", "))
    local w = {}
    for _, x in ipairs(M.dataWrites or {}) do w[#w + 1] = x[1] .. " " .. x[2] end
    check(#w == 0 or not string.find(table.concat(w, " "), "skins", 1, true), "nothing written, deleted or made in any skins folder (%s)", table.concat(w, ", "))
    local reads = 0
    for _, p in ipairs(M.dataOpens or {}) do if string.find(p, "models/", 1, true) then reads = reads + 1 end end
    check(reads == 6, "the scan read only each model's first 8 bytes (%d opens of model files: Test Skin (A) 2, Zeta 1, No Magic 1, Knux Skin 1, Wrong Base 1)", reads)
end

-- the check pass once the disc is ready (1.0.0-beta1b2: a job of F.BUDGET_MS a frame, F.Resume; the mock's clock stands still inside a frame, so its budget
-- is never spent here and the one frame checks every queued skin; tests/feat_skinload_real.lua measures the budget on a real clock)
do
    local before = #mod.checks
    M.frame()
    check(#mod.checks == before + 2, "the check pass: the job checks the queued skins within its frame budget (%d checks)", #mod.checks - before)
    local ll = said("custom skins loaded (the check pass): ")
    check(ll ~= nil and string.find(ll, "2 checked, 0 refused, 0 waiting", 1, true) ~= nil and string.find(ll, "the module checked 0 on its own thread", 1, true) ~= nil,
        "the load's line: its numbers (a module without gsa1.SkinCheckStart checks on the game thread) (%s)", tostring(ll))
    for _ = 1, 4 do M.frame() end
    local a, z = K.SKINS.test_skin_a, K.SKINS.zeta_skin
    check(#mod.checks == before + 2 and a.checked and z.checked and not a.checking and F.job == nil, "both checked, then nothing more (no job left)")
    local d = mod.checks[before + 1]
    check(d and d.source == "file" and d.id == a.identity and #d.files == 2 and d.files[1].name == "models/body.sa1mdl" and #d.files[1].data == 48 and d.glow_inflate == 0.30,
        "the check's desc: the identity, every file's bytes in order, glow_inflate 0.30")
    check(said("Test Rider: models/body.sa1mdl read 48 of 48 bytes") ~= nil, "self-check 2: read N of M bytes")
    check(said("Test Rider: roles: body models/body.sa1mdl") ~= nil, "the roles line from the report")
end

-- G5. FIRST USE, CHARACTER SELECT, FOLLOWERS -------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local a = K.SKINS.test_skin_a
    local np, opens = #mod.preloads, #(M.dataOpens or {})
    local d = K.DescOf(a)
    check(d.files == nil and d.id == a.identity and #mod.preloads == np + 2 and a.loaded and a.loaded.archive == 66, "the first use: a probe by id, then the files to gsa1.SkinPreload (archive %s)",
        a.loaded and tostring(a.loaded.archive) or "-")
    check(#(M.dataOpens or {}) == opens + 2, "the first use read the 2 model files")
    check(said("Test Rider worn (first use): 2 files handed over") ~= nil and said("self-check: Test Rider pictures: 1 of 2 found (numbers 0 missing)") ~= nil, "the worn line and self-check 3")
    opens = #(M.dataOpens or {})
    K.DescOf(a)
    check(#(M.dataOpens or {}) == opens and #mod.preloads == np + 3, "a second wear reads nothing (a probe only)")
    -- Character Select: Up from Mecha shows Test Rider; a refused skin is stepped past in the same press
    local st = { slot = 0, design = "R", state = { phase = 0 }, skins = { [0] = 3 } }
    S.st = st
    check(S.StepSkin(st, 1) == true and st.skins[0] == 4 and fe.on and fe.on.id == a.identity, "Character Select: Up from Mecha Sonic: the custom skin, worn by its identity")
    -- r1b-fix-gsa1 (r1b-verify-gsa1's fail 7): self-check 5 on Character Select, from the screen's batches as gsa1.FrontendBatches gives them to the paint (a stand-in table here)
    st.batches = { count = 3, { archive = a.loaded.archive, tris = 50, pass = 0 }, { archive = 0, tris = 10, pass = 0 }, { archive = a.loaded.archive, tris = 25, pass = 1 } }
    -- (F.CsDrawn is what the file's Think hook calls each frame; called here directly: a frame of the mock would run Character Select's own Think, which closes a screen with no panel)
    M.T = M.T + 1
    local r1 = F.CsDrawn()
    M.T = M.T + 1
    local r2 = F.CsDrawn()
    check(r1 == true and r2 == false, "the Character Select self-check runs once a skin")
    local cs = said("self-check: Test Rider drawn (Character Select): 75 triangles of its parts this frame, of 85 (libsa1's report: 22 parts, 200 triangles, ball 60)")
    local n_cs = 0
    for _, l in ipairs(logged) do if string.find(l, "drawn (Character Select)", 1, true) then n_cs = n_cs + 1 end end
    check(cs ~= nil and n_cs == 1, "self-check 5 on Character Select: its own triangles of the screen's this frame, once (%d lines)", n_cs)
    st.batches = nil
    local z = K.SKINS.zeta_skin
    fe.refuse[z.identity] = true
    check(S.StepSkin(st, 1) == true and st.skins[0] == 1, "a refused skin is stepped past in the same press (Zeta refused: Sonic 1/5)")
    fe.refuse[z.identity] = nil
    -- a skin libsa1 refuses at its first use leaves the list at once
    local z2 = K.SKINS.zeta_skin
    mod.waits[z2.identity], mod.loaded[z2.identity] = true, nil
    K.DescOf(z2)
    check(z2.waiting ~= nil and table.concat(K.ForCharacter("sonic"), " ") == "sonic metalsonic mechasonic test_skin_a", "a skin that waits for a slot leaves the list (%s)",
        tostring(z2.waiting))
    check(said("Zeta waits: 16 skins are loaded") ~= nil, "the waits line")
    z2.waiting = nil
    mod.waits[z2.identity] = nil
    -- followers: the Followers page's list has the custom skins, the spawn icons do not
    local Fo = GSA1.Followers
    local defs, classes = {}, {}
    for _, dd in ipairs(Fo.SkinDefs()) do defs[#defs + 1] = dd.name end
    check(string.find(table.concat(defs, " "), "test_skin_a", 1, true) ~= nil, "Fo.SkinDefs: the custom skins (%s)", table.concat(defs, " "))
    for _, c in ipairs(Fo.SpawnerClasses()) do classes[#classes + 1] = tostring(c) end
    check(not string.find(table.concat(classes, " "), "test_skin", 1, true), "Fo.SpawnerClasses: no custom skin (the server never knows it)")
    -- the spawner file as Garry's Mod's loader runs it (ENT, scripted_ents.Register: feat_follower_test's way)
    local classes = {}
    local fn = host_load(host_read(M.root .. "/entities/gsa1_follower_spawner.lua"), "gsa1_follower_spawner")
    setfenv(fn, setmetatable({ ENT = {}, AddCSLuaFile = function() end, scripted_ents = { Register = function(t, n) classes[n] = t end } }, { __index = _G }))
    fn()
    local cl = {}
    for n in pairs(classes) do cl[#cl + 1] = n end
    check(not string.find(table.concat(cl, " "), "test_skin", 1, true) and string.find(table.concat(cl, " "), "metalsonic", 1, true) ~= nil,
        "the spawner entities: Metal Sonic yes, no custom skin")
    -- the saved character
    check(F.SavedGone("gone_skin") == true and F.SavedGone("sonic") == false and F.SavedGone("test_skin_a") == false, "a saved name no longer there spawns Sonic; a skin that is there does not")
    -- r1b-fix-gsa1 (r1b-verify-gsa1's fail 4): a name given to gsa1_spawn of a skin turned off on the Mods page spawns Sonic with a chat line (the console too, as its On row says)
    local chats, realChat, realReady = {}, GSA1.Chat, GSA1.EnsureReady
    GSA1.Chat = function(fmt, ...) chats[#chats + 1] = string.format(fmt, ...) end
    GSA1.EnsureReady = function() return false, "loading" end      -- (the spawn stops there: which name it would spawn is GSA1.pendingSpawn)
    GetConVar(P.SkinConVarName(a, "on")):SetString("0")
    local why_off = F.Unwearable("test_skin_a")
    M.cmds.gsa1_spawn(nil, "gsa1_spawn", { "test_skin_a" })
    local pend_off = GSA1.pendingSpawn
    GetConVar(P.SkinConVarName(a, "on")):SetString("1")
    M.cmds.gsa1_spawn(nil, "gsa1_spawn", { "test_skin_a" })
    local pend_on = GSA1.pendingSpawn
    GSA1.Chat, GSA1.EnsureReady, GSA1.pendingSpawn = realChat, realReady, nil
    check(why_off ~= nil and pend_off == "sonic" and string.find(table.concat(chats, " | "), "test_skin_a cannot be worn now (turned off on Q menu > Options > G-SA1 > Mods): Sonic", 1, true)
        and pend_on == "test_skin_a" and F.Unwearable("test_skin_a") == nil and F.Unwearable("sonic") == nil and F.Unwearable("metalsonic") == nil,
        "gsa1_spawn <a skin turned off>: Sonic with a chat line; on again: the skin (%s, %s)", tostring(pend_off), tostring(pend_on))
end

-- G5-K. THE RENDER OPTION: 72 combinations (keys 3.6), and the voice ---------------------------------------------------------------------------------------------------------------------------------------
do
    local e = K.SKINS.test_skin_a
    local saved = { glow = e.glow_color, glow_off = e.glow_off, trail = e.trail_color, nohue = e.trail_nohue, voice = e.ini_voice }
    local n, bad = 0, {}
    for _, glow in ipairs({ "absent", "given", "000000" }) do
        for _, trail in ipairs({ "absent", "given", "grey" }) do
            for _, vf in ipairs({ true, false }) do
                for _, colors in ipairs({ 1, 0 }) do
                    for _, vsw in ipairs({ 1, 0 }) do
                        n = n + 1
                        e.glow_color = (glow == "given" and "ff8000") or (glow == "000000" and "000000") or nil
                        e.glow_off = glow == "000000"
                        e.trail_color = (trail == "given" and "00ffcc") or (trail == "grey" and "808080") or nil
                        e.trail_nohue = trail == "grey"
                        if vf then e.ini_voice = nil else e.ini_voice = false end
                        GetConVar("gsa1_skins_colors"):SetString(tostring(colors))
                        GetConVar("gsa1_skins_voice"):SetString(tostring(vsw))
                        F.ApplySettings(e)
                        local want = 0
                        if not (colors == 1 and glow == "000000") then want = want + 4 end
                        if glow == "absent" or colors == 0 then want = want + 32 end
                        if trail == "given" and colors == 1 then want = want + 8 end
                        local got = K.AnimValue(e)
                        local vl = K.Voiceless(e)
                        local wantvl = (not vf) and vsw == 1
                        if got ~= want or vl ~= wantvl then bad[#bad + 1] = string.format("%s/%s/%s/%d/%d: %d (want %d) %s", glow, trail, tostring(vf), colors, vsw, got, want, tostring(vl)) end
                    end
                end
            end
        end
    end
    check(n == 72 and #bad == 0, "K.AnimValue of a custom entry over the 72 combinations, K.Voiceless by its voice line and the switch (%s)", table.concat(bad, "; "))
    GetConVar("gsa1_skins_colors"):SetString("1")
    GetConVar("gsa1_skins_voice"):SetString("1")
    e.glow_color, e.glow_off, e.trail_color, e.trail_nohue, e.ini_voice = saved.glow, saved.glow_off, saved.trail, saved.nohue, saved.voice
    F.ApplySettings(e)
    check(K.AnimValue(e) == 36, "a skin.ini with none of the three keys gives 36 (GLOW 4 + GLOW_GAME 32), as the owner's own file: %d", K.AnimValue(e))
    GetConVar("gsa1_skins_plant"):SetString("0")
    check(K.AnimValue(e) == 52, "feet off: NO_PLANT 16 (%d)", K.AnimValue(e))
    GetConVar("gsa1_skins_plant"):SetString("2")
    check(K.AnimValue(e) == 36, "feet always on the floor with a module that has no PLANT_FLOOR: what 1 sends, nothing guessed (%d)", K.AnimValue(e))
    GetConVar("gsa1_skins_plant"):SetString("1")
    -- G5-S: the stitch, global and per skin
    GetConVar("gsa1_skins_stitch"):SetString("0")
    local v0 = K.AnimValue(e)
    GetConVar("gsa1_skins_stitch"):SetString("2")
    local v2 = K.AnimValue(e)
    GetConVar("gsa1_skins_stitch"):SetString("1")
    local cvs = GetConVar(P.SkinConVarName(e, "stitch"))
    cvs:SetString("0")
    local vs = K.AnimValue(e)
    cvs:SetString("-1")
    check(v0 == 36 + 64 and v2 == 36 + 128 and vs == 36 + 64 and K.AnimValue(e) == 36, "the stitch: off NO_STITCH 64, halfway STITCH_HALF 128, the skin's own row over the global (%d %d %d)", v0, v2, vs)
    -- land-b1b (r1b-final's LOW): each change of the stitch or the plant has its log line, so the owner's log records the choice
    -- (1.0.0-beta1b2: sadc docs/research/gsa1_100_jitter.md 9's words, one line for each of the three values)
    check(said("skins  custom skins' feet: off (gsa1_skins_plant 0): ") ~= nil and said("skins  custom skins' feet: like Sonic's own (gsa1_skins_plant 1): ") ~= nil
        and said("skins  custom skins' feet: always on the floor (gsa1_skins_plant 2): ") ~= nil and said("feet on the ground") == nil,
        "gsa1_skins_plant's changes in the log: \"%s\"; \"%s\"", tostring(said("custom skins' feet: off")), tostring(said("custom skins' feet: always on the floor")))
    local s0 = said("skins  custom skins' stitch: not stitched (Options) (gsa1_skins_stitch 0): ")
    check(s0 ~= nil and said("custom skins' stitch: stitched halfway (gsa1_skins_stitch 2): ") ~= nil and said("custom skins' stitch: stitched like Sonic's welds (gsa1_skins_stitch 1): ") ~= nil
        and string.find(s0, " worn skins changed at once; Character Select's circle always shows Sonic's own way (like Sonic's welds)", 1, true) ~= nil,
        "gsa1_skins_stitch's changes in the log: \"%s\"", tostring(s0))
    cvs:SetString("2")
    F.SkinChanged(e, "stitch")
    local own2 = said("its own setting \"stitch\" is now 2 (" .. P.SkinConVarName(e, "stitch") .. "): ")
    cvs:SetString("-1")
    F.SkinChanged(e, "stitch")
    local ownd = said("its own setting \"stitch\" is now -1 (" .. P.SkinConVarName(e, "stitch") .. "): ")
    check(own2 ~= nil and string.find(own2, "skins  " .. F.LogName(e) .. ": its own setting", 1, true) == 1
        and string.find(own2, " worn changed at once; now stitched halfway; Character Select's circle always shows Sonic's own way (like Sonic's welds)", 1, true) ~= nil
        and ownd ~= nil and string.find(ownd, "; now stitched like Sonic's welds (as every custom skin); ", 1, true) ~= nil and K.AnimValue(e) == 36,
        "F.SkinChanged's line names the skin (F.LogName), the setting and what it is now: \"%s\"; \"%s\"", tostring(own2), tostring(ownd))
    GetConVar(P.SkinConVarName(e, "colors")):SetString("0")
    F.SkinChanged(e, "colors")
    local oc = said("its own setting \"colors\" is now 0 (" .. P.SkinConVarName(e, "colors") .. "): ")
    GetConVar(P.SkinConVarName(e, "colors")):SetString("-1")
    F.SkinChanged(e, "colors")
    check(oc ~= nil and not string.find(oc, "Character Select", 1, true), "another own setting's line: \"%s\"", tostring(oc))
    F.ApplySettings(e)
    -- the metal's and mecha's values are beta 1a's
    check(K.AnimValue(K.SKINS.metalsonic) == 1 + 4 + 8 and K.AnimValue(K.SKINS.mechasonic) == 1 + 4 + 8 + 100 * 256, "Metal Sonic's and Mecha Sonic's render option unchanged (%d, %d)",
        K.AnimValue(K.SKINS.metalsonic), K.AnimValue(K.SKINS.mechasonic))
    -- a change re-applies at once on every custom wearer, never on Metal
    GSA1.Char = { id = 7, skin = e, kind = 0, title = "Test Rider" }
    options = {}
    GetConVar("gsa1_skins_colors"):SetString("0")
    local got = options[#options]
    check(got and got.id == 7 and got.v == K.AnimValue(e) and K.AnimValue(e) == 36, "gsa1_skins_colors 0: the worn custom skin's option sent at once (%s)", got and tostring(got.v) or "none")
    GetConVar("gsa1_skins_colors"):SetString("1")
    GSA1.Char = { id = 8, skin = K.SKINS.metalsonic, kind = 0, title = "Metal Sonic" }
    options = {}
    GetConVar("gsa1_skins_colors"):SetString("0")
    check(#options == 0, "never on Metal Sonic")
    GetConVar("gsa1_skins_colors"):SetString("1")
    -- the created line and the spawn's self-check
    GSA1.Char = { id = 9, skin = K.SKINS.zeta_skin, kind = 0, title = "Zeta" }
    M.run_hook("GSA1CharacterCreated", GSA1.Char, "created")
    check(said("Zeta created: over Sonic's world; its own model on Sonic's moves; voice off (voice=false); glow its colour 7f00ff; trails hue 168") ~= nil, "the created line is the skin's describe")
    check(said("self-check: Zeta: render option 12 taken by libsa1 0.6.2") ~= nil and said("gsa1.SetVoiceless(true) taken") ~= nil and voiceless[9] == true,
        "self-check 4 at the spawn: render option 12 (GLOW + TRAIL), voiceless taken")
    check(said("self-check: Zeta's world is Sonic's own (create flags 0x0): it has no Super Sonic files: it does not turn Super") ~= nil and K.TurnsSuper(K.SKINS.zeta_skin) == false,
        "self-check 4 at the spawn: a skin without Super Sonic files never turns Super (answer 39)")
    GSA1.Char = nil
end

-- G5-J (1.0.0-beta1b2, sadc docs/research/gsa1_100_jitter.md 4.9 and 5.4; the owner's answers 44-48): THE FEET'S THREE CHOICES, THE LIMBS' EDGES BOX, with the module's names
-- present (libsa1.h's SA1_SKIN_ANIM_PLANT_FLOOR 0x2000000, SA1_SKIN_ANIM_NO_RIMS 0x1000000) and absent (beta 1b's module): F.AnimValue adds a bit only when the module names it (RS.1)
do
    local e = K.SKINS.test_skin_a
    F.ApplySettings(e)
    local sup = G.SUPER
    local FEET = { [0] = "feet off (where Sonic's body puts it)", [1] = "feet like Sonic's own (smooth)", [2] = "feet always on the floor (smooth)" }
    -- the latest log line with pat (the earlier spawns of this test wrote lines of the same start)
    local function last_said(pat)
        for i = #logged, 1, -1 do if string.find(logged[i], pat, 1, true) then return logged[i] end end
        return nil
    end
    local n, bad, words_bad = 0, {}, {}
    for _, names in ipairs({ false, true }) do
        sup.SKIN_ANIM_PLANT_FLOOR = names and 0x2000000 or nil
        sup.SKIN_ANIM_NO_RIMS = names and 0x1000000 or nil
        for _, pl in ipairs({ 0, 1, 2 }) do
            for _, stv in ipairs({ 0, 1, 2 }) do
                for _, rm in ipairs({ 0, 1 }) do
                    n = n + 1
                    GetConVar("gsa1_skins_plant"):SetString(tostring(pl))
                    GetConVar("gsa1_skins_stitch"):SetString(tostring(stv))
                    GetConVar("gsa1_skins_rims"):SetString(tostring(rm))
                    -- the bits as libsa1.h names them: GLOW 4 + GLOW_GAME 32 (this skin's), NO_PLANT 16, PLANT_FLOOR, NO_STITCH 64, STITCH_HALF 128, NO_RIMS
                    local want = 36 + (pl == 0 and 16 or 0) + ((pl == 2 and names) and 0x2000000 or 0) + (stv == 0 and 64 or 0) + (stv == 2 and 128 or 0)
                        + ((stv ~= 0 and rm == 0 and names) and 0x1000000 or 0)
                    local got = K.AnimValue(e)
                    if got ~= want then bad[#bad + 1] = string.format("names %s plant %d stitch %d rims %d: %d (want %d)", tostring(names), pl, stv, rm, got, want) end
                    local d = F.Describe(e)
                    local feet = (pl == 2 and not names) and "feet always on the floor (this module's own way: it has no smooth one)" or FEET[pl]
                    local rims = stv == 0 and "no limb edges held (not stitched)" or (not names and "limb edges as this module does them (it cannot hold them)")
                        or (rm == 0 and "limb edges not held (Options)") or "limb edges held where the game welds Sonic's"
                    local stw = ({ [0] = "not stitched (Options)", [1] = "stitched like Sonic's welds", [2] = "stitched halfway" })[stv]
                    if not string.find(d, "; " .. feet .. "; " .. stw .. "; " .. rims .. "; does not turn Super: it has no Super Sonic files; its plain parts only (upgrade pieces, "
                        .. "its aura model and the quill sway: this G-SA1 module needs the 1.0.0-beta2 module)", 1, true) then
                        words_bad[#words_bad + 1] = string.format("names %s plant %d stitch %d rims %d: \"%s\"", tostring(names), pl, stv, rm, d)
                    end
                end
            end
        end
    end
    check(n == 36 and #bad == 0, "F.AnimValue over the feet's 3 choices, the stitch's 3 and the box's 2, the module's names present and absent (36): each bit only when named (%s)",
        table.concat(bad, "; "))
    check(#words_bad == 0, "F.Describe's words for the 36 (%s)", table.concat(words_bad, "; "))
    -- anchors, written out: the defaults, and the two new bits alone (with the names)
    GetConVar("gsa1_skins_plant"):SetString("1")
    GetConVar("gsa1_skins_stitch"):SetString("1")
    GetConVar("gsa1_skins_rims"):SetString("1")
    local def = K.AnimValue(e)
    GetConVar("gsa1_skins_plant"):SetString("2")
    local floor = K.AnimValue(e)
    GetConVar("gsa1_skins_plant"):SetString("1")
    GetConVar("gsa1_skins_rims"):SetString("0")
    local norims = K.AnimValue(e)
    GetConVar("gsa1_skins_rims"):SetString("1")
    check(def == 36 and floor == 33554468 and norims == 16777252, "the defaults send 36 (feet like Sonic's own, stitched, edges held: no new bit); always on the floor 33554468 (36 + 0x2000000); "
        .. "edges off 16777252 (36 + 0x1000000) (%d %d %d)", def, floor, norims)
    check(GSA1.CONVARS.gsa1_skins_plant and GSA1.CONVARS.gsa1_skins_plant.default == "1" and GSA1.CONVARS.gsa1_skins_rims and GSA1.CONVARS.gsa1_skins_rims.default == "1",
        "gsa1_skins_plant defaults to 1 (feet like Sonic's own) and gsa1_skins_rims to 1")
    -- the log line on each change (section 9's G-SA1 lines), a worn custom skin changed at once
    GSA1.Char = { id = 17, skin = e, kind = 0, title = "Test Rider" }
    options = {}
    GetConVar("gsa1_skins_rims"):SetString("0")
    local r0 = last_said("skins  custom skins' limb edges held where the game welds Sonic's: off (gsa1_skins_rims 0): 1 worn skins changed at once")
    local sent0 = options[#options]
    GetConVar("gsa1_skins_rims"):SetString("1")
    local r1 = last_said("skins  custom skins' limb edges held where the game welds Sonic's: on (gsa1_skins_rims 1): 1 worn skins changed at once")
    local sent1 = options[#options]
    check(r0 ~= nil and r1 ~= nil and sent0 and sent0.id == 17 and sent0.v == 16777252 and sent1 and sent1.v == 36,
        "gsa1_skins_rims's changes: the log line (\"%s\") and the worn skin's option at once (%s, %s)", tostring(r0), sent0 and tostring(sent0.v) or "none", sent1 and tostring(sent1.v) or "none")
    options = {}
    GetConVar("gsa1_skins_plant"):SetString("2")
    local p2 = last_said("skins  custom skins' feet: always on the floor (gsa1_skins_plant 2): 1 worn skins changed at once")
    local sentp = options[#options]
    GetConVar("gsa1_skins_plant"):SetString("1")
    check(p2 ~= nil and sentp and sentp.v == 33554468, "gsa1_skins_plant 2's line (\"%s\") and the option sent at once (%s)", tostring(p2), sentp and tostring(sentp.v) or "none")
    -- the spawn's self-check names the feet and the edges
    M.run_hook("GSA1CharacterCreated", GSA1.Char, "created")
    local sc = last_said("self-check: " .. F.LogName(e) .. ": render option 36 taken by libsa1")
    check(sc ~= nil and string.find(sc, "feet like Sonic's own (smooth), stitched like Sonic's welds, limb edges held where the game welds Sonic's)", 1, true) ~= nil,
        "the spawn's self-check names the feet and the edges: \"%s\"", tostring(sc))
    GSA1.Char = nil
    -- the page's rows: the feet a combo of the three choices, the box after the stitch's combo, greyed while the stitch is off or the module lacks NO_RIMS, the stitch's help without
    -- the old "never changed" sentence
    local rows = {}
    local function row(kind, a, b) local p = { kind = kind, a = a, b = b } function p:AddChoice(t, d) self.items = self.items or {} self.items[#self.items + 1] = { t, d } end
        function p:SetTextColor() end function p:SetEnabled(on) self.enabled = on end rows[#rows + 1] = p return p end
    local form = { Help = function(_, t) return row("Help", t) end, ControlHelp = function(_, t) return row("ControlHelp", t) end, CheckBox = function(_, l, c) return row("CheckBox", l, c) end,
                   ComboBox = function(_, l) return row("ComboBox", l) end, Button = function(_, l, c) return row("Button", l, c) end, NumSlider = function(_, l, c) return row("NumSlider", l, c) end }
    for _, r in ipairs(P.GlobalRows) do if r.id == "gsa1_skins" then r.builder(form) end end
    local feet, rimsbox, helps = nil, nil, {}
    for _, p in ipairs(rows) do
        if p.kind == "ComboBox" and p.gsa1ConVar == "gsa1_skins_plant" then feet = p end
        if p.kind == "CheckBox" and p.b == "gsa1_skins_rims" then rimsbox = p end
        if p.kind == "ControlHelp" then helps[#helps + 1] = tostring(p.a) end
    end
    local items = feet and feet.items or {}
    check(feet ~= nil and feet.a == "Custom skins: feet" and #items == 3 and items[1][1] == "Feet like Sonic's own (smooth)" and items[1][2] == "1" and items[2][1] == "Always on the floor (smooth)"
        and items[2][2] == "2" and items[3][1] == "Off: where Sonic's body puts the skin" and items[3][2] == "0", "the feet's combo with its three choices, 1 first (%s)",
        feet and tostring(#items) or "none")
    check(rimsbox ~= nil and rimsbox.a == "Hold the limbs' edges together where the game welds Sonic's", "the box \"%s\" on gsa1_skins_rims", rimsbox and tostring(rimsbox.a) or "none")
    local all = table.concat(helps, "\n")
    check(not string.find(all, "never changed", 1, true) and not string.find(all, "Pieces that overlap", 1, true) and string.find(all, "never snapped", 1, true) ~= nil
        and string.find(all, "(shoulders, hips, neck, wrist to hand, ankles) are never held", 1, true) ~= nil, "the help words: the stitch's without the old overlap sentence; the feet's and the box's")
    local en = {}
    for _, cfg in ipairs({ { "1", true }, { "0", true }, { "2", true }, { "1", false } }) do
        sup.SKIN_ANIM_NO_RIMS = cfg[2] and 0x1000000 or nil
        GetConVar("gsa1_skins_stitch"):SetString(cfg[1])
        if rimsbox then rimsbox.gsa1Usable = nil rimsbox:Think() end
        en[#en + 1] = tostring(rimsbox and rimsbox.enabled)
    end
    GetConVar("gsa1_skins_stitch"):SetString("1")
    sup.SKIN_ANIM_NO_RIMS = 0x1000000
    check(table.concat(en, " ") == "true false true false", "the box is greyed while the stitch is off and when the module has no SKIN_ANIM_NO_RIMS (stitch 1, 0, 2, no name: %s)", table.concat(en, " "))
    -- (fix-gsa1, v-gsa1's LOW 10: with the stitch off, a skin whose own Stitch row is on still takes the box's value: the box is not greyed then, and the rims line
    -- does not say "the stitch is off")
    do
        local own = GetConVar(P.SkinConVarName(e, "stitch"))
        GetConVar("gsa1_skins_stitch"):SetString("0")
        own:SetString("1")
        if rimsbox then rimsbox.gsa1Usable = nil rimsbox:Think() end
        local en1, any1 = rimsbox and rimsbox.enabled, F.AnyStitched()
        GetConVar("gsa1_skins_rims"):SetString("0")
        local l1 = last_said("skins  custom skins' limb edges held where the game welds Sonic's: off (gsa1_skins_rims 0): ")
        local v1 = K.AnimValue(e)
        GetConVar("gsa1_skins_rims"):SetString("1")
        own:SetString("-1")
        if rimsbox then rimsbox.gsa1Usable = nil rimsbox:Think() end
        local en0, any0 = rimsbox and rimsbox.enabled, F.AnyStitched()
        GetConVar("gsa1_skins_stitch"):SetString("1")
        if rimsbox then rimsbox.gsa1Usable = nil rimsbox:Think() end
        check(en1 == true and any1 == true and en0 == false and any0 == false and l1 ~= nil and not string.find(l1, "the stitch is off", 1, true) and v1 == 36 + 0x1000000,
            "the stitch off but a skin's own Stitch row on: the box usable (%s; with no own row %s), the rims line without \"the stitch is off\" (\"%s\"), that skin sent NO_RIMS (%d)",
            tostring(en1), tostring(en0), tostring(l1), v1)
    end
    -- the Mods page's stitch line (cl_modspage.lua P.StitchLine): the counts when the module hands them, none with beta 1b's report
    local rep = { files = { { role = "body", stitch = { points = 40, joins = 6, exact = 24, near = 16, rims = 48, rim_joins = 4, open = 3, open_far = 0.125 } }, { role = "ball", stitch = { points = 0, joins = 0 } } },
                  stitch_rim_joins = { { src = 54, dst = 51, points = 12 }, { src = 64, dst = 61, points = 12 } } }
    local line = P.StitchLine({ report = rep })
    check(line == "Stitch (libsa1's count at load): body: met 40 points at 6 joins (24 exact, 16 near), held 48 edge points at 4 joins, left 3 near their joint (the farthest 0.125 units); "
        .. "edge points held by join (node > node): 54 > 51: 12, 64 > 61: 12", "the Mods page's stitch line with 4.7's counts: \"%s\"", tostring(line))
    check(P.StitchLine({ report = { files = { { role = "body", stitch = { points = 8, joins = 2, left = 0, margin = 0.0037 } } } } }) == nil and P.StitchLine({}) == nil,
        "and none with beta 1b's report (no exact count) or no report")
    -- (fix-gsa1, v-gsa1's LOW 9: the files with nothing met, held or left are counted, not listed one by one)
    local zero = { points = 0, joins = 0, exact = 0, near = 0, rims = 0, rim_joins = 0, open = 0, open_far = 0 }
    local repz = { files = { rep.files[1], { role = "other", stitch = zero }, { role = "other", stitch = zero }, { role = "ball", stitch = zero } } }
    local lz, lzz = P.StitchLine({ report = repz }), P.StitchLine({ report = { files = { { role = "other", stitch = zero }, { role = "other", stitch = zero } } } })
    check(lz == "Stitch (libsa1's count at load): body: met 40 points at 6 joins (24 exact, 16 near), held 48 edge points at 4 joins, left 3 near their joint (the farthest 0.125 units); "
        .. "3 other model files: nothing met, held or left" and lzz == "Stitch (libsa1's count at load): nothing met, held or left in its 2 model files",
        "the files with nothing to stitch counted, not listed: \"%s\"; \"%s\"", tostring(lz), tostring(lzz))
    local repg = { files = { { role = "body", stitch = { points = 52, joins = 8, exact = 24, game = 12, game_joints = 3, near = 16, rims = 48, rim_joins = 4, open = 0, open_far = 0 } } } }
    local lg = P.StitchLine({ report = repg })
    check(lg == "Stitch (libsa1's count at load): body: met 52 points at 8 joins (24 exact, 12 by the game's own welds (3 joints), 16 near), held 48 edge points at 4 joins, left 0 near their joint",
        "with the game's own welds (FW0) when the module hands them: \"%s\"", tostring(lg))
    F.ReportLines(e, repg)
    check(last_said(": stitch: body: 52 points met at 8 joins (24 exact, 12 by the game's own welds, 16 near), 48 edge points held at 4 joins; open edges left near their joint: 0 points "
        .. "(the farthest 0.0000 units); game welds: 3 joints") ~= nil, "and the load's log line says them")
    -- the load's stitch line in the log: the new counts when present (F.ReportLines)
    F.ReportLines(e, rep)
    local ll = last_said(": stitch: body: 40 points met at 6 joins (24 exact, 16 near), 48 edge points held at 4 joins; open edges left near their joint: 3 points (the farthest 0.1250 units)")
    check(ll ~= nil, "the load's stitch line with the new counts: \"%s\"", tostring(ll))
    sup.SKIN_ANIM_PLANT_FLOOR, sup.SKIN_ANIM_NO_RIMS = nil, nil
    F.ApplySettings(e)
end

-- G5-P (1.0.0-beta2, beta 1c's part; sadc build/research/plan100b2/1c section 7 G5-P and section 10's rows; the owner's answers 35, 37-39): THE UPGRADE MODELS, THE LIGHT SPEED GLOW,
-- THE QUILLS AND EACH SKIN'S OWN QUILLS ROW over every combination, with a module that draws them (gsa1.FEATURES.skin_file 2) and one that does not (beta 1b2's, skin_file 1), the
-- module's names present (libsa1.h's SA1_SKIN_ANIM_UPG_SHIFT 22, SA1_SKIN_ANIM_UPG_MASK 0xC00000, SA1_SKIN_ANIM_AURA_SHELLS 0x200000, SA1_SKIN_ANIM_QUILLS 0x100000) and absent:
-- F.AnimValue adds a bit only with skin_file 2 and only when the module names it (RS.1); SA1_SKIN_ANIM_SUPER_OWN (0x80000) is never sent (answer 39). Then the upgrade circle's class,
-- the log line of each row's change with the option sent at once, and the rows with their ConVars and controls (greyed without the module)
do
    local e = K.SKINS.test_skin_a
    local sup, ft = G.SUPER, G.FEATURES
    local qname = P.SkinConVarName(e, "quills")
    local qown = GetConVar(qname)
    local function last_said(pat)
        for i = #logged, 1, -1 do if string.find(logged[i], pat, 1, true) then return logged[i] end end
        return nil
    end
    check(qown ~= nil and GSA1.CONVARS[qname] and GSA1.CONVARS[qname].default == "-1" and GSA1.CONVARS.gsa1_skins_super.default == "1" and GSA1.CONVARS.gsa1_skins_upgrades.default == "0"
        and GSA1.CONVARS.gsa1_skins_aura.default == "0" and GSA1.CONVARS.gsa1_skins_quills.default == "0",
        "the defaults: custom skins turn Super 1, upgrade models 0 (as each skin says), the glow 0 (its own aura model), the quills 0 (answer 38), each skin's Quills -1 (as every custom skin)")
    local UPG = { [0] = "upgrade pieces as its skin.ini says", [1] = "only its own upgrade pieces (Options)", [2] = "no upgrade pieces (Options)" }
    local n, bad, words_bad = 0, {}, {}
    for _, cfg in ipairs({ { 1, false }, { 1, true }, { 2, false }, { 2, true } }) do
        local has, names = cfg[1] == 2, cfg[2]
        ft.skin_file = cfg[1]
        sup.SKIN_ANIM_UPG_SHIFT, sup.SKIN_ANIM_UPG_MASK = names and 22 or nil, names and 0xC00000 or nil
        sup.SKIN_ANIM_AURA_SHELLS, sup.SKIN_ANIM_QUILLS = names and 0x200000 or nil, names and 0x100000 or nil
        for up = 0, 2 do
            for au = 0, 1 do
                for gq = 0, 1 do
                    for _, pq in ipairs({ -1, 0, 1 }) do
                        n = n + 1
                        GetConVar("gsa1_skins_upgrades"):SetString(tostring(up))
                        GetConVar("gsa1_skins_aura"):SetString(tostring(au))
                        GetConVar("gsa1_skins_quills"):SetString(tostring(gq))
                        qown:SetString(tostring(pq))
                        local q = pq == 1 or (pq == -1 and gq == 1)
                        local on = has and names
                        -- 36 is this skin's (GLOW 4 + GLOW_GAME 32); the upgrade field (gsa1_skins_upgrades) << 22, AURA_SHELLS 0x200000, QUILLS 0x100000
                        local want = 36 + ((on and up ~= 0) and up * 4194304 or 0) + ((on and au == 1) and 0x200000 or 0) + ((on and q) and 0x100000 or 0)
                        local got = K.AnimValue(e)
                        if got ~= want or bit.band(got, 0x80000) ~= 0 then
                            bad[#bad + 1] = string.format("skin_file %d names %s upgrades %d glow %d quills %d own %d: %d (want %d)", cfg[1], tostring(names), up, au, gq, pq, got, want)
                        end
                        local wd = has and string.format("; %s; the Light Speed glow %s; the quills %s", UPG[up], au == 1 and "in its shape (Options)" or "from its own aura model when it has one",
                            q and "sway like Sonic's" or "still")
                            or "; its plain parts only (upgrade pieces, its aura model and the quill sway: this G-SA1 module needs the 1.0.0-beta2 module)"
                        local d = F.Describe(e)
                        if string.sub(d, -#wd) ~= wd then words_bad[#words_bad + 1] = string.format("skin_file %d upgrades %d glow %d quills %d own %d: \"%s\"", cfg[1], up, au, gq, pq, d) end
                    end
                end
            end
        end
    end
    check(n == 144 and #bad == 0, "F.AnimValue over the upgrade models' 3, the glow's 2, the quills' 2 and the skin's own Quills row's 3, with skin_file 1 and 2 and the module's names present "
        .. "and absent (144): each bit only with skin_file 2 and its name, SUPER_OWN never (%s)", table.concat(bad, "; "))
    check(#words_bad == 0, "F.Describe's words for the 144 (%s)", table.concat(words_bad, "; "))
    -- anchors, written out (skin_file 2, the names present)
    ft.skin_file = 2
    sup.SKIN_ANIM_UPG_SHIFT, sup.SKIN_ANIM_UPG_MASK, sup.SKIN_ANIM_AURA_SHELLS, sup.SKIN_ANIM_QUILLS = 22, 0xC00000, 0x200000, 0x100000
    local function set(u, a, gq, pq)
        GetConVar("gsa1_skins_upgrades"):SetString(tostring(u))
        GetConVar("gsa1_skins_aura"):SetString(tostring(a))
        GetConVar("gsa1_skins_quills"):SetString(tostring(gq))
        qown:SetString(tostring(pq))
        return K.AnimValue(e)
    end
    local def, u1, u2, a1, q1, q0 = set(0, 0, 0, -1), set(1, 0, 0, -1), set(2, 0, 0, -1), set(0, 1, 0, -1), set(0, 0, 0, 1), set(0, 0, 1, 0)
    set(0, 0, 0, -1)
    check(def == 36 and u1 == 4194340 and u2 == 8388644 and a1 == 2097188 and q1 == 1048612 and q0 == 36,
        "the defaults send 36 (no new bit); only its own pieces 4194340 (36 + 1 << 22), none 8388644 (36 + 2 << 22); a glow in its shape 2097188 (36 + 0x200000); its own Quills row on "
        .. "1048612 (36 + 0x100000); its own row off over the box on: 36 (%d %d %d %d %d %d)", def, u1, u2, a1, q1, q0)
    -- the upgrade circle's class (Character Select's ball, keys 5): libsa1's report word, lowered by gsa1_skins_upgrades (1: only its own pieces, so a "full" counts its own ring and
    -- shoes; 2: none) with skin_file 2; libsa1's own word with skin_file 1
    local function cls(drawn, own, u)
        GetConVar("gsa1_skins_upgrades"):SetString(tostring(u))
        return F.UpgradeClass({ ini_upgrades = "full", report = drawn and { upgrades_drawn = drawn, upg_own = own } or nil })
    end
    local c2 = { cls("full", { "ring", "shoes" }, 0), cls("full", { "ring", "shoes" }, 1), cls("full", { "ring", "shoes" }, 2), cls("full", { "ring" }, 1), cls("full", {}, 1),
                 cls("partial", { "ring" }, 0), cls("partial", { "ring" }, 1), cls("partial", { "ring" }, 2), cls("none", {}, 0), cls(nil, nil, 0) }
    ft.skin_file = 1
    local c1 = { cls("full", {}, 2), cls("partial", {}, 1), cls("none", {}, 0) }
    ft.skin_file = 2
    GetConVar("gsa1_skins_upgrades"):SetString("0")
    check(table.concat(c2, " ") == "full full none partial none partial partial none none none" and table.concat(c1, " ") == "full partial none",
        "the upgrade circle's class: libsa1's word, lowered by gsa1_skins_upgrades with skin_file 2 (%s); libsa1's own word with skin_file 1 (%s)", table.concat(c2, " "), table.concat(c1, " "))
    local keep = e.report
    e.report = { upgrades_drawn = "full", upg_own = { "ring" }, files = keep and keep.files }
    F.ApplySettings(e)
    local before = e.upgrade_model_compatibility
    GetConVar("gsa1_skins_upgrades"):SetString("1")
    local after1 = e.upgrade_model_compatibility
    GetConVar("gsa1_skins_upgrades"):SetString("2")
    local after2 = e.upgrade_model_compatibility
    GetConVar("gsa1_skins_upgrades"):SetString("0")
    local back = e.upgrade_model_compatibility
    e.report = keep
    F.ApplySettings(e)
    check(before == "full" and after1 == "partial" and after2 == "none" and back == "full", "the circle follows the row at once (full, its own ring only: partial, none: none, back: %s %s %s %s)",
        tostring(before), tostring(after1), tostring(after2), tostring(back))
    -- each row's change: its log line, and the worn custom skin's option sent at once (never Metal Sonic's)
    GSA1.Char = { id = 23, skin = e, kind = 0, title = "Test Rider" }
    options = {}
    GetConVar("gsa1_skins_quills"):SetString("1")
    local lq, sq = last_said("custom skins' quills sway like Sonic's: on (gsa1_skins_quills 1): 1 worn skins changed at once (a skin's own Quills row wins)"), options[#options]
    GetConVar("gsa1_skins_quills"):SetString("0")
    GetConVar("gsa1_skins_upgrades"):SetString("2")
    local lu, su = last_said("upgrade models on custom skins: no upgrade pieces (Options) (gsa1_skins_upgrades 2): 1 worn skins changed at once"), options[#options]
    GetConVar("gsa1_skins_upgrades"):SetString("0")
    GetConVar("gsa1_skins_aura"):SetString("1")
    local la, sa = last_said("a custom skin's Light Speed glow: always a glow in its shape (gsa1_skins_aura 1): 1 worn skins changed at once"), options[#options]
    GetConVar("gsa1_skins_aura"):SetString("0")
    qown:SetString("1")
    F.SkinChanged(e, "quills")
    local lo, so = last_said("its own setting \"quills\" is now 1 (" .. qname .. "): 1 worn changed at once; the quills now sway like Sonic's"), options[#options]
    qown:SetString("-1")
    F.SkinChanged(e, "quills")
    local lod = last_said("its own setting \"quills\" is now -1 (" .. qname .. "): 1 worn changed at once; the quills now stay still (as every custom skin)")
    check(lq ~= nil and sq and sq.id == 23 and sq.v == 1048612 and lu ~= nil and su and su.v == 8388644 and la ~= nil and sa and sa.v == 2097188 and lo ~= nil and so and so.v == 1048612
        and lod ~= nil and not string.find(lq .. lu .. la .. lo, "nothing is sent", 1, true),
        "each row's log line and the worn skin's option at once: quills %s, upgrades %s, glow %s, its own Quills %s (\"%s\"; \"%s\")", sq and tostring(sq.v) or "none",
        su and tostring(su.v) or "none", sa and tostring(sa.v) or "none", so and tostring(so.v) or "none", tostring(lq), tostring(lo))
    ft.skin_file = 1
    options = {}
    GetConVar("gsa1_skins_aura"):SetString("1")
    local l1, s1 = last_said("a custom skin's Light Speed glow: always a glow in its shape (gsa1_skins_aura 1): 1 worn skins changed at once; this G-SA1 module needs the 1.0.0-beta2 module: nothing is sent"),
        options[#options]
    GetConVar("gsa1_skins_aura"):SetString("0")
    ft.skin_file = 2
    check(l1 ~= nil and s1 and s1.v == 36, "with skin_file 1 the line says nothing is sent, and the option stays 36 (%s)", s1 and tostring(s1.v) or "none")
    GSA1.Char = { id = 24, skin = K.SKINS.metalsonic, kind = 0, title = "Metal Sonic" }
    options = {}
    GetConVar("gsa1_skins_quills"):SetString("1")
    GetConVar("gsa1_skins_upgrades"):SetString("1")
    GetConVar("gsa1_skins_quills"):SetString("0")
    GetConVar("gsa1_skins_upgrades"):SetString("0")
    check(#options == 0 and K.AnimValue(K.SKINS.metalsonic) == 1 + 4 + 8, "never on Metal Sonic, whose render option stays beta 1a's (%d)", K.AnimValue(K.SKINS.metalsonic))
    GSA1.Char = nil
    GetConVar("gsa1_skins_super"):SetString("0")
    local ls0 = last_said("custom skins can turn Super Sonic: off (gsa1_skins_super 0): a custom skin you wear is made again where it stands")
    GetConVar("gsa1_skins_super"):SetString("1")
    check(ls0 ~= nil and last_said("custom skins can turn Super Sonic: on (gsa1_skins_super 1)") ~= nil, "gsa1_skins_super's changes in the log (\"%s\")", tostring(ls0))
    -- the rows: the four on the page's top and each skin's Quills row, each a control on its ConVar; greyed (SetEnabled(false)) with a greyed line while skin_file is below 2
    local function build(file)
        ft.skin_file = file
        local rows = {}
        local function row(kind, a, b)
            local p = { kind = kind, a = a, b = b }
            function p:AddChoice(t, d) self.items = self.items or {} self.items[#self.items + 1] = { t, d } end
            function p:SetTextColor() end
            function p:SetEnabled(on2) self.enabled = on2 end
            rows[#rows + 1] = p
            return p
        end
        local form = { Help = function(_, t) return row("Help", t) end, ControlHelp = function(_, t) return row("ControlHelp", t) end, CheckBox = function(_, l, c) return row("CheckBox", l, c) end,
                       ComboBox = function(_, l) return row("ComboBox", l) end, Button = function(_, l, c) return row("Button", l, c) end, NumSlider = function(_, l, c) return row("NumSlider", l, c) end }
        for _, r in ipairs(P.GlobalRows) do if r.id == "gsa1_skins" then r.builder(form) end end
        for _, r in ipairs(P.SkinRows) do if r.id == "gsa1_skin" then r.builder(form, e) end end
        local by, helps = {}, {}
        for _, p in ipairs(rows) do
            local cvn = (p.kind == "CheckBox" and p.b) or p.gsa1ConVar
            if cvn then by[cvn] = p end
            if p.kind == "ControlHelp" or p.kind == "Help" then helps[#helps + 1] = tostring(p.a) end
        end
        return by, table.concat(helps, "\n")
    end
    local by1, h1 = build(1)
    local by2, h2 = build(2)
    local function items(p)
        local t = {}
        for _, it in ipairs(p and p.items or {}) do t[#t + 1] = it[2] .. "=" .. it[1] end
        return table.concat(t, "; ")
    end
    local want_rows = {
        { "gsa1_skins_super", "CheckBox", "Custom skins can turn Super Sonic", "" },
        { "gsa1_skins_upgrades", "ComboBox", "Upgrade models on custom skins", "0=As each skin says; 1=Only a skin's own pieces; 2=None" },
        { "gsa1_skins_aura", "ComboBox", "A custom skin's Light Speed glow", "0=Its own aura model when it has one; 1=Always a glow in the skin's shape" },
        { "gsa1_skins_quills", "CheckBox", "Custom skins' quills sway like Sonic's", "" },
        { qname, "ComboBox", "Quills", "-1=As for every custom skin (the rows above); 1=Sway like Sonic's; 0=Stay still" },
    }
    local rbad = {}
    for _, w in ipairs(want_rows) do
        local p1, p2 = by1[w[1]], by2[w[1]]
        if not (p1 and p2 and p1.kind == w[2] and p1.a == w[3] and items(p1) == w[4] and GSA1.CONVARS[w[1]] ~= nil) then
            rbad[#rbad + 1] = string.format("%s: %s \"%s\" [%s]", w[1], p1 and p1.kind or "none", p1 and tostring(p1.a) or "", items(p1))
        elseif p1.enabled ~= false or p2.enabled == false then
            rbad[#rbad + 1] = string.format("%s: enabled %s with skin_file 1, %s with 2", w[1], tostring(p1.enabled), tostring(p2.enabled))
        end
    end
    check(#rbad == 0, "the five rows, each a control on its ConVar with its words and choices; greyed with skin_file 1, usable with 2 (%s)", table.concat(rbad, "; "))
    check(string.find(h1, "(These four rows need the 1.0.0-beta2 module: this G-SA1 module draws a custom skin's plain parts only.)", 1, true) ~= nil
        and string.find(h1, "Quills, Super Sonic and the upgrade pieces on custom skins need the 1.0.0-beta2 module", 1, true) ~= nil
        and not string.find(h2, "1.0.0-beta2 module", 1, true) and not string.find(h1 .. h2, "beta 1c", 1, true)
        and string.find(h2, "Super Sonic: it does not turn Super: it has no Super Sonic files", 1, true) ~= nil,
        "the greyed lines with skin_file 1 only; the skin's live Super Sonic line; no \"beta 1c\" word")
    ft.skin_file = 1
    sup.SKIN_ANIM_UPG_SHIFT, sup.SKIN_ANIM_UPG_MASK, sup.SKIN_ANIM_AURA_SHELLS, sup.SKIN_ANIM_QUILLS = nil, nil, nil, nil
    F.ApplySettings(e)
end

-- the life icon filter (H2)
do
    local z = K.SKINS.zeta_skin
    K.DescOf(z)
    local H = GSA1.Hud
    local C = { kind = 0, skin = z }
    local con = H.ConArchive(0)
    local mats = 0
    local realMat = H.Material
    H.Material = function(kind, archive, tex) mats = mats + 1 return { name = "m" .. archive .. "_" .. tex } end
    local m1 = H.LifeFilter(C, 2, con, 12, 0, false)
    local m2 = H.LifeFilter(C, 1, con, 12, 0, false)
    local m3 = H.LifeFilter(C, 2, con, 5, 0, false)
    GetConVar("gsa1_skins_life_icon"):SetString("0")
    local m4 = H.LifeFilter(C, 2, con, 12, 0, false)
    GetConVar("gsa1_skins_life_icon"):SetString("1")
    local m5 = H.LifeFilter({ kind = 0, skin = K.SKINS.test_skin_a }, 2, con, 12, 0, false)
    H.Material = realMat
    check(con ~= nil and m1 and m1.name == "m" .. z.loaded.archive .. "_1" and m2 == nil and m3 == nil and m4 == nil and m5 == nil,
        "the life icon: only the lives record of CON_REGULAR 12-19, only with use_life_icon and the switch on, the skin archive's HUD position (%s)", m1 and m1.name or "nil")
end

-- RS2.13 and the Mod Loader seam (a stand-in branch): a Lua error in one folder's step leaves the others listed, and is not retried; a claimed folder becomes a Mod Loader skin
do
    local calls = 0
    GSA1.SkinsMod = {
        Claims = function(names) for _, n in ipairs(names.files) do if string.lower(n) == "mod.ini" then return true end end return false end,
        Read = function(folder, names, e)
            calls = calls + 1
            if string.find(folder, "Broken Mod", 1, true) then error("a test's error in the branch") end
            e.from_mod = { char_name = "Mod Title", char_nameplate = "BY TESTER", upgrade_model_compatibility = "auto" }
            e.never = { "Prog.dll" }
            e.hash_extra = "mod.ini bytes"
            return e
        end,
    }
    M.data["gsa1/skins/sonic/Broken Mod/mod.ini"] = "Name=x"
    M.data["gsa1/skins/sonic/Broken Mod/m.sa1mdl"] = model()
    M.data["gsa1/skins/sonic/Good Mod/mod.ini"] = "Name=y"
    M.data["gsa1/skins/sonic/Good Mod/Prog.dll"] = "MZ"
    M.data["gsa1/skins/sonic/Good Mod/figure/m.sa1mdl"] = model()
    F.Scan("the test")
    local br, gm = row_of("Broken Mod"), K.SKINS.good_mod
    check(br and br.status == "refused" and string.find(br.why, "G-SA1 error", 1, true) and gm and gm.kind == "modloader" and K.SKINS.test_skin_a ~= nil,
        "[RS2.13] the error marks only that folder; the others are listed (%s)", br and tostring(br.why) or "-")
    check(gm and gm.char_name == "Mod Title" and gm.char_nameplate == "BY TESTER" and gm.key_source.char_name == "mod", "the Mod Loader branch's values through I.Merge")
    local rowt
    for _, c in ipairs(GSA1.CHARACTERS) do if c.name == "good_mod" then rowt = c.title end end
    check(gm and gm.title == "Good Mod" and rowt == "Good Mod", "[RS2.10] a name from a mod.ini: the list's title is the folder's name, so no generic line (\"<title> spawned\") logs it")
    M.cmds.gsa1_skins_list()
    M.cmds.gsa1_skins_check()
    local c0 = calls
    F.Scan("the test again")
    check(calls == c0 + 1, "the folder that erred is not read again this session (%d -> %d calls)", c0, calls)
    local lg = said("sonic/Good Mod is ")
    check(lg and string.find(lg, "sonic/Good Mod is name from mod.ini (9 bytes) (console name good_mod)", 1, true) and string.find(lg, "; plate from the mod's Author (9 bytes), colour", 1, true)
        and not string.find(lg, "plate plate", 1, true), "[RS2.10] the listed line of a mod's skin: its mod.ini name and plate by their own byte counts, never their text (%s)", tostring(lg))
    local leaked = false
    for _, l in ipairs(logged) do if string.find(l, "Mod Title", 1, true) or string.find(l, "TESTER", 1, true) then leaked = true end end
    check(not leaked, "[RS2.10] no mod.ini text in any log line")
    -- answer 41: the plate switch
    local cvp = GetConVar(P.SkinConVarName(gm, "plate"))
    check(cvp and cvp:GetString() == "0", "answer 41: gsa1_skin_good_mod_plate, default 0 (the author)")
    cvp:SetString("1")
    check(K.SKINS.good_mod.char_nameplate == "Mod Title", "answer 41: 1 gives the skin's own name (%s)", tostring(K.SKINS.good_mod.char_nameplate))
    cvp:SetString("0")
    check(K.SKINS.good_mod.char_nameplate == "BY TESTER", "and back to the author")
    check(I.programs == 0, "the mod's program file was never asked for")
    -- the skin on / off
    local on = GetConVar(P.SkinConVarName(gm, "on"))
    on:SetString("0")
    check(not string.find(table.concat(K.ForCharacter("sonic"), " "), "good_mod", 1, true), "its own switch off: out of Character Select")
    on:SetString("1")
    check(string.find(table.concat(K.ForCharacter("sonic"), " "), "good_mod", 1, true) ~= nil, "on again: back")
    M.data["gsa1/skins/sonic/Broken Mod/mod.ini"], M.data["gsa1/skins/sonic/Broken Mod/m.sa1mdl"] = nil, nil
    M.data["gsa1/skins/sonic/Good Mod/mod.ini"], M.data["gsa1/skins/sonic/Good Mod/Prog.dll"], M.data["gsa1/skins/sonic/Good Mod/figure/m.sa1mdl"] = nil, nil, nil
    GSA1.SkinsMod = nil
    F.Scan("the test, the mods gone")
    check(K.SKINS.good_mod == nil and row_of("Good Mod") == nil, "a folder that is gone is unregistered")
end

-- r1b-fix-gsa1 (r1b-verify-gsa1's fail 8): the upgrade circle shows what libsa1 says the skin draws; beta 1b draws no upgrade piece on a custom skin, so red whatever the skin.ini says
do
    local x = { ini_upgrades = "full" }
    local y = { ini_upgrades = "partial", report = { upgrades_drawn = "none" } }
    local z = { ini_upgrades = "auto", report = { upgrades_drawn = "full" } }
    check(F.UpgradeClass(x) == "none" and F.UpgradeClass(y) == "none" and F.UpgradeClass(z) == "full",
        "the upgrade circle: red while checking and while libsa1 draws none (a skin.ini full or partial included); libsa1's own class when it draws one")
    local r = row_of("Test Skin (A)")
    local dl = r and table.concat(F.DetailLines(r), "\n") or ""
    check(string.find(dl, "upgrades none (the upgrade circle red: this G-SA1 module draws no upgrade piece on a custom skin: it needs the 1.0.0-beta2 module)", 1, true) ~= nil
        and string.find(dl, "\nSuper Sonic: it does not turn Super: it has no Super Sonic files", 1, true) ~= nil, "the Mods page's read-out says so (%s)", string.sub(dl, 1, 300))
end

-- Load custom skins off and on
do
    GetConVar("gsa1_skins_custom"):SetString("0")
    check(K.SKINS.test_skin_a == nil and #F.found == 0 and table.concat(K.ForCharacter("sonic"), " ") == "sonic metalsonic mechasonic", "off: every custom skin leaves the lists at once")
    GetConVar("gsa1_skins_custom"):SetString("1")
    check(K.SKINS.test_skin_a ~= nil, "on: back")
end

-- G3 again after everything: no write
do
    local w = {}
    for _, x in ipairs(M.dataWrites or {}) do if string.find(x[2], "skins", 1, true) or string.find(x[2], "%.ini$") then w[#w + 1] = x[1] .. " " .. x[2] end end
    check(#w == 0, "after every step: nothing written in any skins folder, no .ini anywhere (%s)", table.concat(w, ", "))
    local o = outside()
    check(#o == 0, "and nothing of this lane read outside gsa1/skins (%s)", table.concat(o, ", "))
end

-- G6. THE SAME SCAN ON A REAL NTFS FOLDER (Windows' own names and case) --------------------------------------------------------------------------------------------------------------------------------------
do
    local base = tests .. "/../build/test_skins_g6"
    -- (a folder left by an interrupted earlier run is removed first: host_remove takes only paths with "/test_skins" in them)
    local function rmtree(dir)
        for _, f in ipairs(host_list(dir, "*") or {}) do host_remove(dir .. "/" .. f) end
        for _, d in ipairs(host_list(dir, "*", 1) or {}) do rmtree(dir .. "/" .. d) end
        host_remove(dir)
    end
    rmtree(base)
    local made = {}
    local function mk(p) if host_mkdir(p) then made[#made + 1] = p end end
    local function wr(p, s) if host_writefile(p, s) then made[#made + 1] = p end end
    mk(base)
    mk(base .. "/gsa1")
    mk(base .. "/gsa1/skins")
    mk(base .. "/gsa1/skins/Sonic")
    mk(base .. "/gsa1/skins/Sonic/Real Skin [One] (b)")
    wr(base .. "/gsa1/skins/Sonic/Real Skin [One] (b)/SKIN.ini", ini({ "skin_for=sonic", "char_name=Real One" }))
    mk(base .. "/gsa1/skins/Sonic/Real Skin [One] (b)/Models")
    wr(base .. "/gsa1/skins/Sonic/Real Skin [One] (b)/Models/Body.SA1MDL", model(100))
    mk(base .. "/gsa1/skins/Sonic/Real Skin [One] (b)/HUD")
    mk(base .. "/gsa1/skins/Sonic/aaa no ini")
    wr(base .. "/gsa1/skins/Sonic/aaa no ini/notes.txt", "x")
    local okmk = #made >= 9
    check(okmk, "the test's own folder on the disk (%d made)", #made)
    local keep_data, keep_dirs = M.data, M.dataDirs
    M.data, M.dataDirs, M.dataRoot = nil, nil, base
    F.Scan("G6")
    local e = K.SKINS.real_skin_one_b
    check(e and e.folder == "gsa1/skins/Sonic/Real Skin [One] (b)" and e.title == "Real One" and #e.models == 1 and e.models[1].size == 108 and e.models[1].rel == "Models/Body.SA1MDL",
        "on NTFS: the folder and file names as Windows gives them, the model's size (%s)", e and tostring(e.models[1] and e.models[1].size) or "-")
    local rr = row_of("Real Skin [One] (b)")
    if not e then info("the NTFS skin's row: %s %s", rr and tostring(rr.status) or "none", rr and tostring(rr.why) or "") end
    local r = row_of("aaa no ini")
    check(r and r.status == "refused" and r.why == "no skin.ini or mod.ini", "on NTFS: the refusal")
    check(e and e.models[1].time > 1600000000, "on NTFS: the model's time (%s)", e and tostring(e.models[1].time) or "-")
    M.dataRoot = nil
    M.data, M.dataDirs = keep_data, keep_dirs
    for i = #made, 1, -1 do host_remove(made[i]) end
    check(host_stat(base) == nil, "the test's folder removed")
    F.Scan("after G6")
end

return done()
