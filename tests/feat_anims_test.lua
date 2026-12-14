-- feat_anims_test.lua - 1.0.0-beta2: animation files (sadc docs/research/gsa1_100_photo.md 6.5-6.8 with RX.13, 9, 10 C11-C12; gsa1_100_b2.md 4.2 b2-cast): feat/cl_anims.lua in Garry's Mod's own LuaJIT, the client
-- through the autorun against tests/lua_mock.lua with an in-memory DATA tree (M.data), the module tests/feat_cast_mock.lua's (its own reading of the header; libsa1's parser is LIB's tests/motion_test.c and the
-- real binding tests/feat_cast_lua_binding_test.cpp). Every file here is MADE UP from photo 6.2's layout by the mock's builder: never anyone's file.
--   lua_host tests/feat_anims_test.lua <tests dir> <addon/lua dir>
-- FAILS on beta 1b2: GSA1.Anims does not exist.
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_anims_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
input = { IsButtonDown = function() return false end, IsKeyDown = function() return false end, LookupBinding = function() return nil end, GetKeyCode = function(n) return tonumber(n) end }
local G = M.module({ features = { emote = 3, super = 2 }, host_camera = true })
local CM = host_load(host_read(tests .. "/feat_cast_mock.lua"), "feat_cast_mock.lua")()
CM.install(M, G, { others = true })
M.data = {}
local loads = 0
local load0 = G.MotionLoad
G.MotionLoad = function(b, n) loads = loads + 1 return load0(b, n) end

GSA1 = nil
M.included = {}
local ok_load, err_load = pcall(M.load, "autorun/gsa1_autorun.lua")
check(ok_load and GSA1 ~= nil, "the addon loads (%s)", tostring(err_load))
if not (ok_load and GSA1) then return done() end
GSA1.LoadModule()
GSA1.World.state, GSA1.World.info = "applied", { min_z = -10000 }
GSA1.worldMap, GSA1.worldInfo = game.GetMap(), { min_z = -10000 }
GSA1.cv.prewarm:SetString("0")
local A, Ca = GSA1.Anims, GSA1.Cast
check(A ~= nil and A.Scan ~= nil and Ca ~= nil, "GSA1.Anims exists")
if not (A and A.Scan) then return done() end

local D = "gsa1/anims/"
local function put(folder, name, bytes) M.data[D .. folder .. "/" .. name] = { data = bytes, time = 1000 } end
put("sonic", "wave.saanim", CM.saanim({ parts = 73, frames = 120, type = 3, desc = "a made-up wave" }))
put("sonic", "spin7.saanim", CM.saanim({ parts = 73, frames = 60, type = 7 }))
put("sonic", "pose 1.saanim.dat", CM.saanim({ parts = 73, frames = 2, type = 3, desc = "G-SA1 pose, sonic, 2 frames" }))
put("sonic", "tails body.saanim", CM.saanim({ parts = 68, frames = 30 }))
put("sonic", "old.saanim", CM.saanim({ version = 3 }))
put("sonic", "chao.saanim", CM.saanim({ rot16 = true }))
put("sonic", "tab\tname.saanim", CM.saanim({}))
put("sonic", "bell\7.saanim", CM.saanim({}))
put("sonic", string.rep("n", 97) .. ".saanim", CM.saanim({}))
put("sonic", "notes.txt", "hello")
put("knuckles", "dance.saanim", CM.saanim({ parts = 73, frames = 371, type = 7, curves = true }))
put("tails", "fly.saanim", CM.saanim({ parts = 68, frames = 40 }))
put("eggman", "walk.saanim", CM.saanim({ parts = 24, frames = 50 }))

-- C12. the folders ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local F = A.Scan("sonic")
    check(F ~= nil, "C12 the sonic folder is read")
    local names = {}
    for _, n in ipairs(F.order) do names[n] = F.files[n] end
    check(names["wave.saanim"] and names["wave.saanim"].id ~= nil and names["wave.saanim"].frames == 120 and names["wave.saanim"].parts == 73, "C12 wave.saanim: loaded, 120 frames, 73 parts")
    check(names["spin7.saanim"] and names["spin7.saanim"].id ~= nil, "C12 a type 7 file loads")
    check(names["pose 1.saanim.dat"] and names["pose 1.saanim.dat"].pose == true and names["pose 1.saanim.dat"].id ~= nil, "C12 a made pose (.saanim.dat) is read too, as a pose")
    local tb = names["tails body.saanim"]
    check(tb and tb.id ~= nil and tb.why ~= nil and string.find(tb.why, "68 parts", 1, true) ~= nil, "C12 a 68-part file in Sonic's folder: refused for Sonic with the reason (%s)", tostring(tb and tb.why))
    check(names["old.saanim"] and names["old.saanim"].why == "made by an older or newer SA Tools (version 3)", "C12 version 3 refused with its sentence (%s)", tostring(names["old.saanim"] and names["old.saanim"].why))
    check(names["chao.saanim"] and string.find(tostring(names["chao.saanim"].why), "16-bit", 1, true) ~= nil, "C12 16-bit rotations refused with its sentence")
    local skipped = table.concat(F.skipped, " | ")
    check(names["tab\tname.saanim"] == nil and names["bell\7.saanim"] == nil and names[string.rep("n", 97) .. ".saanim"] == nil and #F.skipped == 3, "C12 a tab, a control character, over 96 characters: skipped with a line (%d: %s)", #F.skipped, skipped)
    check(names["notes.txt"] == nil, "C12 only .saanim and .saanim.dat")
    -- the size first: a file over 16 MB is never read
    M.dataReads = {}
    put("sonic", "huge.saanim", string.rep("\0", 16 * 1024 * 1024 + 1))
    local l0 = loads
    A.Scan("sonic")
    local e = A.folders.sonic.files["huge.saanim"]
    check(e and e.why == "too big (over 16 MB)" and loads == l0, "C12 over 16 MB: refused by its size, never given to the module (%s)", tostring(e and e.why))
    M.data[D .. "sonic/huge.saanim"] = nil
    -- Rescan reads again only what changed
    l0 = loads
    A.Scan("sonic")
    check(loads == l0, "C12 a second scan reads nothing that did not change (%d loads)", loads - l0)
    M.data[D .. "sonic/wave.saanim"].time = 2000
    A.Scan("sonic")
    check(loads == l0 + 1, "C12 a file whose time changed is read again, alone (%d)", loads - l0)
    M.data[D .. "sonic/spin7.saanim"] = nil
    local fr = CM.calls.MotionFree or 0
    A.Scan("sonic")
    check(A.folders.sonic.files["spin7.saanim"] == nil and (CM.calls.MotionFree or 0) == fr + 1, "C12 a file gone: listed no more, its animation freed")
    -- RX.13: names read back are only matched among the folder's own names
    M.dataReads = {}
    local bad = 0
    for _, n in ipairs({ "../x.saanim", "a/b.saanim", "c:x.saanim", "..\\y.saanim", "wave.saanim\0.txt" }) do
        local r, why = A.Find("sonic", n)
        if r ~= nil or why ~= "missing" then bad = bad + 1 end
    end
    local touched = 0
    for _, p in ipairs(M.dataReads or {}) do if string.find(p, "..", 1, true) or string.find(p, "a/b", 1, true) or string.find(p, "c:", 1, true) then touched = touched + 1 end end
    check(bad == 0 and touched == 0, "C12 RX.13: ../x.saanim, a/b.saanim, c:x.saanim and the like read nothing and are missing (%d wrong, %d reads)", bad, touched)
    check(A.Find("sonic", "nothere.saanim") == nil, "C12 a name that is not in the folder is missing")
    -- the folders are made, nothing else is written
    local writes = 0
    for _, w in ipairs(M.dataWrites or {}) do if w[1] ~= "mkdir" then writes = writes + 1 end end
    check(writes == 0, "C12 nothing is written in the folders but the folders themselves (%d writes)", writes)
end

-- the lists of a character, the rate, the page ---------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local list = A.ListFor(0)
    local by = {}
    for _, e in ipairs(list) do by[e.name] = e end
    check(by["wave.saanim"] and by["pose 1.saanim.dat"] and not by["tails body.saanim"] and not by["old.saanim"], "Sonic's list: the files that fit his body (%d)", #list)
    local sk = A.ListFor(8)
    check(#sk == #list, "both Super Sonics play Sonic's folder (%d)", #sk)
    check(#A.ListFor(3) == 1 and A.ListFor(3)[1].info.curves == true, "Knuckles' list: his file, curves said")
    check(#A.ListFor(1) == 1 and #A.ListFor(2) == 1, "Eggman's and Tails' folders")
    local w = by["wave.saanim"]
    check(math.abs(A.Seconds(w) - 2) < 1e-9, "120 frames at 60 a second: 2 s (%s)", tostring(A.Seconds(w)))
    GetConVar("gsa1_anim_fps"):SetString("30")
    check(math.abs(A.Seconds(w) - 4) < 1e-9, "at 30 a second: 4 s")
    GetConVar("gsa1_anim_fps"):SetString("60")
    check(string.find(A.RowText(w), "a made-up wave", 1, true) ~= nil and string.find(A.RowText(w), "OK", 1, true) ~= nil, "the row: %s", A.RowText(w))
    -- the off switch: nothing read
    GetConVar("gsa1_anims"):SetString("0")
    local l0 = loads
    A.Folders = nil
    local F = A.Scan("tails")
    check(A.WhyNot() ~= nil and loads == l0, "Read animation files off: nothing read (%s)", tostring(A.WhyNot()))
    GetConVar("gsa1_anims"):SetString("1")
    -- the page
    local calls = {}
    local any = setmetatable({}, { __index = function(t) return function() return t end end, __call = function(t) return t end })
    local PN = setmetatable({}, { __index = function(_, k) return function(_, ...) calls[#calls + 1] = { k, ... } return any end end })
    local okp, errp = pcall(A.PageSection, PN)
    check(okp, "the Animation files section builds (%s)", tostring(errp))
    local has = {}
    for _, c in ipairs(calls) do for i = 2, #c do if type(c[i]) == "string" then has[c[i]] = c[1] end end end
    check(has.gsa1_anims == "CheckBox" and has.gsa1_anim_fps == "ComboBox" and has.gsa1_anims_rescan == "Button" and has.gsa1_anims_preview == "Button", "the section: the box, the rate, Rescan, Preview")
end

-- playing one on your character (the wheel's "file" body, Preview) ------------------------------------------------------------------------------------------------------------------------------------------------------
do
    GSA1.Spawn("sonic")
    local C = GSA1.Char
    check(C ~= nil, "Sonic spawned")
    if C then
        local ok, err = A.Play(C, "wave.saanim", { play = "once", speed = 2 })
        local q = CM.QueueOf(C.id)
        check(ok and q and #q.steps == 1 and q.steps[1].src == "file" and q.steps[1].speed == 2 and CM.motions[q.steps[1].index] ~= nil, "a file on your character: one file step through gsa1.EmoteQueue (%s)", tostring(err))
        local ok2, err2 = A.Play(C, "tails body.saanim")
        check(not ok2 and string.find(tostring(err2), "68 parts", 1, true) ~= nil, "a file of another body is refused with its reason (%s)", tostring(err2))
        local ok3, err3 = A.Play(C, "../wave.saanim")
        check(not ok3 and string.find(tostring(err3), "missing", 1, true) ~= nil, "a path is missing (%s)", tostring(err3))
        -- the cast's Animation Player gets its files from the same list
        local P = GSA1.Photo
        RunConsoleCommand("gsa1_photo")
        for _ = 1, 3 do M.frame(1 / 60) end
        local src = Ca.Sources(Ca.Get(1))
        local found = false
        for _, s in ipairs(src.files) do if s.name == "wave.saanim" and s.src == "file" then found = true end end
        check(P.state == "on" and found, "the Animation Player's source \"Animation files\" lists them")
        RunConsoleCommand("gsa1_photo")
        for _ = 1, 5 do M.frame(1 / 60) end
    end
end

check(true, "no Lua error")
return done()
