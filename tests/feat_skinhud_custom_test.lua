-- feat_skinhud_custom_test.lua - G3-K (1.0.0-beta1b, lane r1b-gsa1b; sadc docs/research/gsa1_100_skins.md 3.9.4, 3.9.9 with RS2.2, RS2.10, RS2.20; the owner's answer 36, rounds plan 14.1bp:
-- "I see, in that case, it'll have to be manually disabled which is no trouble."): a CUSTOM skin's name and nameplate pictures through feat/sh_skinhud.lua and feat/cl_skinhud.lua, the addon's own
-- autorun, tests/lua_mock.lua and tests/lua_mock_rt.lua (the pixel model of Garry's Mod's render targets as this project MEASURED them), in Garry's Mod's own LuaJIT, drawn through Character Select's
-- own draw filter (S.DrawFilter). Every skin, folder, word and picture here is the test's own: no mod's file, name or byte.
-- WHAT IS CHECKED: answer 36's table for a custom skin (its own picture only with auto_generate_* false; missing, unreadable or wrongly copied: the made one, one "skins" line each) and the built-in
-- skins' rule unchanged; [RS2.2] nothing ever read, written or deleted in a custom skin's folder (a copied hud/generated.txt with beta 1's made files stays as it is, after a show and a remake;
-- Metal Sonic's own folder still cleaned as beta 1a does); no write ending .ini anywhere; [RS2.10] a Mod Loader skin's own words (its name, its author on the plate) in no log line; [RS2.20]
-- self-check 10 (the owner's own picture read back against the file); a changed entry (a rescan, answer 41's plate switch) made again.
-- A STAND-IN TEST (the mock's DATA tree, its Material and its pixel model): what Garry's Mod's engine does with a picture under a folder with a space and capitals only the owner's game shows (the
-- log's "skins" lines and self-check 10, the owner's checklist).
--   lua_host tests/feat_skinhud_custom_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local R = host_load(host_read(tests .. "/lua_mock_rt.lua"), "lua_mock_rt.lua")()(M)
local check, info = M.check, M.info
print("G-SA1 feat_skinhud_custom_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
local cookies = {}
cookie = { GetNumber = function(k, d) return tonumber(cookies[k]) or d end, Set = function(k, v) cookies[k] = v end, GetString = function(k, d) return cookies[k] or d end }
M.module({ speed = 300, features = { super = 5, frontend = 1 } })
M.scrw, M.scrh = 3440, 1440

-- the engine, as far as the pictures ask (as tests/feat_skinhud_test.lua models it) --------------------------------------------------------------------------------------------------------------------------
render.CapturePixels = function() R.captured = R.cur end
render.ReadPixel = function(x, y)
    local t = R.captured
    if not t or x < 0 or y < 0 or x >= t.w or y >= t.h then return nil end
    return t:Get(x, y)
end
local fonts, cur = {}, nil
local MODEL = { ["Bauhaus Std Medium"] = { per = 0.5, cap = 0.5873, asc = 0.8103 }, ["Gill Sans"] = { per = 0.6, cap = 0.5702, asc = 0.7995 } }
local DEFAULT = { per = 0.55, cap = 0.6, asc = 0.8 }
surface.CreateFont = function(name, def) fonts[name] = def end
surface.SetFont = function(name) cur = name end
local function fm() local d = fonts[cur] return d and (MODEL[d.font] or DEFAULT) or DEFAULT, d and d.size or 32, d and d.font end
surface.GetTextSize = function(s)
    local m, size, fam = fm()
    if fam == "GSA1 no such font" then return 7 * #s, size end
    return m.per * size * #s, size
end
local TXT = { x = 0, y = 0, c = { 255, 255, 255, 255 } }
local mstack = {}
Matrix = function()
    local t = { tx = 0, ty = 0, sx = 1, sy = 1 }
    function t:Translate(v) self.tx, self.ty = self.tx + v.x * self.sx, self.ty + v.y * self.sy end
    function t:Scale(v) self.sx, self.sy = self.sx * v.x, self.sy * v.y end
    return t
end
cam.PushModelMatrix = function(m) mstack[#mstack + 1] = m end
cam.PopModelMatrix = function() mstack[#mstack] = nil end
surface.SetTextPos = function(x, y) TXT.x, TXT.y = x, y end
surface.SetTextColor = function(r, g, b, a) TXT.c = { r, g, b, math.floor((a or 255) * R.mult) } end
surface.DrawText = function(s)
    local t = R.cur
    local m, size = fm()
    local per = m.per * size
    local mt = mstack[#mstack] or { tx = 0, ty = 0, sx = 1, sy = 1 }
    if t and R.in2d then
        for i = 0, #s - 1 do
            if string.sub(s, i + 1, i + 1) ~= " " then
                local x0, x1 = mt.tx + mt.sx * (TXT.x + (i + 0.1) * per), mt.tx + mt.sx * (TXT.x + (i + 0.9) * per)
                local y0, y1 = mt.ty + mt.sy * (TXT.y + (m.asc - m.cap) * size), mt.ty + mt.sy * (TXT.y + m.asc * size)
                for py = math.max(0, math.floor(y0)), math.min(t.h, math.ceil(y1)) - 1 do
                    for px = math.max(0, math.floor(x0)), math.min(t.w, math.ceil(x1)) - 1 do
                        if px + 0.5 >= x0 and px + 0.5 < x1 and py + 0.5 >= y0 and py + 0.5 < y1 then R.write(t, py * t.w + px + 1, TXT.c) end
                    end
                end
            end
        end
    end
    TXT.x = TXT.x + per * #s
end
-- THE OWNER'S OWN PICTURES (the test's): PICS[DATA path] = { w, h, fn(x, y) -> r, g, b, a; err: Garry's Mod does not load it; draw(r, g, b, a): the engine's copy reads otherwise than the file }.
-- Material() of a path gives its picture (IsError, Width, Height, GetColor(x, y)); surface.DrawTexturedRect copies it into the target, each texel from the file's texel at its place
local PICS = {}
local smat = nil
surface.SetMaterial = function(m) smat = m end
local function pic_of(rel)
    if PICS[rel] then return PICS[rel], rel end
    for k, v in pairs(PICS) do
        if string.lower(k) == string.lower(rel) then return v, k end
    end
    return nil, rel
end
Material = function(path)
    local p, rel = pic_of((string.gsub(tostring(path), "^%.%./data/", "")))
    if M.files[rel] == nil then for k in pairs(M.files) do if string.lower(k) == string.lower(rel) then rel = k end end end
    local m = { path = path, pic = p }
    function m:IsError() return not (p and M.files[rel]) or p.err == true end
    function m:Width() return p and p.w or 0 end
    function m:Height() return p and p.h or 0 end
    function m:GetColor(x, y)
        if not p then return nil end
        local r, g, b, a = p.fn(x, y)
        return { r = r, g = g, b = b, a = a }
    end
    return m
end
surface.DrawTexturedRect = function(x, y, w, h)
    local t = R.cur
    local p = smat and smat.pic
    if not (t and R.in2d and p) then return end
    for py = math.max(0, y), math.min(t.h, y + h) - 1 do
        for px = math.max(0, x), math.min(t.w, x + w) - 1 do
            local fx = math.min(p.w - 1, math.floor((px - x + 0.5) * p.w / w))
            local fy = math.min(p.h - 1, math.floor((py - y + 0.5) * p.h / h))
            local r, g, b, a = p.fn(fx, fy)
            if p.draw then r, g, b, a = p.draw(r, g, b, a) end
            R.write(t, py * t.w + px + 1, { r, g, b, a })
        end
    end
end
local drawn = {}
surface.DrawTexturedRectUV = function(x, y, w, h, u0, v0, u1, v1) drawn[#drawn + 1] = { x = x, y = y, w = w, h = h, uv = { u0, v0, u1, v1 }, mat = smat } end
-- THE OWNER'S DISK IS WINDOWS': a DATA path names a file whatever its case (NTFS), so "HUD/generated.txt" is the owner's "hud/generated.txt" (beta 1a's metalsonic/hud is lower case). The mock's
-- DATA tree is made to answer so; every file the client writes, deletes, renames, appends or makes a folder for is recorded, in order
local function key_of(p)
    p = tostring(p)
    if M.files[p] ~= nil then return p end
    local lp = string.lower(p)
    for k in pairs(M.files) do
        if string.lower(k) == lp then return k end
    end
    return p
end
local ops = {}
local times = {}
local write0, delete0, rename0, append0, read0, exists0, size0 = file.Write, file.Delete, file.Rename, file.Append, file.Read, file.Exists, file.Size
file.Write = function(p, s) local k = key_of(p) ops[#ops + 1] = { "write", k } times[k] = times.now or 100 return write0(k, s) end
file.Delete = function(p) local k = key_of(p) ops[#ops + 1] = { "delete", k } return delete0(k) end
file.Rename = function(a, b) ops[#ops + 1] = { "rename", key_of(a) } ops[#ops + 1] = { "rename", b } return rename0(key_of(a), b) end
file.Append = function(p, s) local k = key_of(p) ops[#ops + 1] = { "append", k } return append0(k, s) end
file.CreateDir = function(p) ops[#ops + 1] = { "mkdir", p } end
file.Read = function(p, where) return read0(key_of(p), where) end
file.Exists = function(p, where) return exists0(key_of(p), where) end
file.Size = function(p, where) return size0(key_of(p), where) end
file.Time = function(p) return times[key_of(p)] or 0 end
M.files["resource/fonts/BauhausStd-Bold.ttf"] = "not a font"
M.files["resource/fonts/Gill Sans Bold.otf"] = "not a font"
-- Metal Sonic's own folder as beta 1 left it (its made pictures listed in generated.txt): beta 1a's rule cleans it, unchanged
M.files["gsa1/skins/sonic/metalsonic/hud/name.png"] = "\137PNG beta 1"
M.files["gsa1/skins/sonic/metalsonic/hud/generated.txt"] = "# made by G-SA1\nname.png\n"
times["gsa1/skins/sonic/metalsonic/hud/name.png"], times["gsa1/skins/sonic/metalsonic/hud/generated.txt"] = 99, 99

GSA1 = nil
M.included = {}
do
    local ok, err = pcall(M.load, "autorun/gsa1_autorun.lua")
    local errs = GSA1 and GSA1.FeatureFileErrors or {}
    check(ok and #errs == 0, "the addon's client files load (%s)", tostring(err or errs[1] or "no error"))
end
local H, K, T, S = GSA1 and GSA1.SkinHud, GSA1 and GSA1.Skins, GSA1 and GSA1.Text, GSA1 and GSA1.CharSelect
check(H ~= nil and H.Wants ~= nil and H.Want ~= nil and H.Forget ~= nil and H.Line36 ~= nil and H.LogName ~= nil and K ~= nil and K.Register ~= nil and T ~= nil and S ~= nil and S.DrawFilter ~= nil,
    "feat/sh_skinhud.lua and cl_skinhud.lua with beta 1b's answer 36 (H.Wants, H.Line36, H.LogName, H.Forget), the registry, the text atlas and the draw filter are there")
if not (H and K and T and S and H.Forget and H.Line36) then return done() end
local logs, all_logs = {}, {}
local log0 = GSA1.Log
function GSA1.Log(kind, fmt, ...)
    local ok, text = pcall(string.format, fmt, ...)
    logs[#logs + 1] = { kind = kind, text = ok and text or tostring(fmt), frame = M.frameNo }
    all_logs[#all_logs + 1] = logs[#logs]
    if log0 then return log0(kind, fmt, ...) end
end
local function logged(pat, kind)
    for _, l in ipairs(logs) do
        if string.find(l.text, pat, 1, true) and (kind == nil or l.kind == kind) then return l.text, l.kind end
    end
    return nil
end
local function count_logged(pat)
    local n = 0
    for _, l in ipairs(logs) do if string.find(l.text, pat, 1, true) then n = n + 1 end end
    return n
end
local metal = K.SKINS.metalsonic

-- THE CUSTOM SKINS (the fields feat/cl_skinsfile.lua gives an entry: sadc build/research/r100/r1b-gsa1/PURE_API.md "A custom entry's fields") -----------------------------------------------------------
local function custom(id, folder, f)
    local e = {
        skin_for = "sonic", custom = true, source = "file", kind = f.kind or "ini", folder = "gsa1/skins/sonic/" .. folder, folder_name = folder, char_folder = "sonic",
        char_name = f.name, char_color = f.color or "0053fa", char_nameplate = f.plate,
        auto_generate_name = f.agn, auto_generate_nameplate = f.agp, ini_auto_generate_name = f.ini_agn, ini_auto_generate_nameplate = f.ini_agp,
        name_tex_location = f.nloc or "[skin folder]/HUD/name.png", nameplate_tex_location = f.ploc or "[skin folder]/HUD/nameplate.png",
        upgrade_model_compatibility = "none", ini_upgrades = "none", use_life_icon = false, voice = true, identity = "file:sonic/" .. id .. "#00000000",
        key_source = f.key_source or { char_name = "skin.ini", char_nameplate = f.plate and "skin.ini" or "default", char_color = "skin.ini" },
        pic_bad = f.pic_bad or {},
    }
    local ok, why = K.Register(id, e)
    check(ok == true, "the test's custom skin %s registers (%s)", id, tostring(why or "ok"))
    return K.SKINS[id]
end
local function solid(r, g, b, a) return function() return r, g, b, a end end
-- a picture with a pattern: colours that change along x and y, a clear band on its left (its colour there is garbage, as a clear texel's may be)
local function pattern(w)
    return function(x, y)
        if x < w / 8 then return (x * 37) % 256, (y * 91) % 256, 7, 0 end
        return math.floor(x * 255 / w), math.floor(y * 255 / (w / 4)), 128, 255
    end
end
local A = custom("test_skin_a", "Test Skin A", { name = "Test Skin A", plate = "The Test Plate", color = "3900b5", agn = true, agp = true, ini_agn = true, ini_agp = true })
M.files["gsa1/skins/sonic/Test Skin A/HUD/name.png"] = "\137PNG the test's own name A"
PICS["gsa1/skins/sonic/Test Skin A/HUD/name.png"] = { w = 512, h = 128, fn = solid(200, 10, 10, 255) }
local B = custom("test_skin_b", "test skin b", { name = "Skin B", agn = false, agp = false, ini_agn = false, ini_agp = false })
local C = custom("test_skin_c", "Test Skin C", { name = "Skin C", agn = false, agp = false, ini_agn = false, ini_agp = false,
                                                 pic_bad = { plate = "is 8192 x 64 (the most is 4096 a side)" } })
M.files["gsa1/skins/sonic/Test Skin C/HUD/name.png"] = "\137PNG the test's own name C, 1024 x 256"
PICS["gsa1/skins/sonic/Test Skin C/HUD/name.png"] = { w = 1024, h = 256, fn = pattern(1024) }
M.files["gsa1/skins/sonic/Test Skin C/HUD/nameplate.png"] = "\137PNG too big"
PICS["gsa1/skins/sonic/Test Skin C/HUD/nameplate.png"] = { w = 2048, h = 256, fn = solid(1, 2, 3, 255) }
local D = custom("test_skin_d", "Test Skin D", { name = "Skin D", agn = false, agp = true, ini_agn = false, ini_agp = true })
M.files["gsa1/skins/sonic/Test Skin D/HUD/name.png"] = "not a picture Garry's Mod loads"
PICS["gsa1/skins/sonic/Test Skin D/HUD/name.png"] = { w = 1, h = 1, fn = solid(0, 0, 0, 255), err = true }
local E = custom("test_skin_e", "Test Skin E", { name = "Skin E", agn = false, agp = true, ini_agn = false, ini_agp = true })
M.files["gsa1/skins/sonic/Test Skin E/HUD/name.png"] = "\137PNG the test's own name E"
PICS["gsa1/skins/sonic/Test Skin E/HUD/name.png"] = { w = 512, h = 128, fn = solid(20, 200, 40, 255), draw = function(r, g, b, a) return b, r, g, a end }
-- [RS2.2] a custom skin made by copying a built-in skin's folder: hud/generated.txt lists name.png and nameplate.png, all of one time (beta 1's made-file case)
local F = custom("test_skin_f", "Test Skin F", { name = "Skin F", agn = true, agp = true, ini_agn = true, ini_agp = true, nloc = "[skin folder]/hud/name.png", ploc = "[skin folder]/hud/nameplate.png" })
local FDIR = "gsa1/skins/sonic/Test Skin F/hud/"
M.files[FDIR .. "generated.txt"] = "# made by G-SA1; \"Make the skins' name pictures again\" deletes only these\nname.png\nnameplate.png\n"
M.files[FDIR .. "name.png"] = "\137PNG copied with the folder"
M.files[FDIR .. "nameplate.png"] = "\137PNG copied with the folder, the plate"
times[FDIR .. "generated.txt"], times[FDIR .. "name.png"], times[FDIR .. "nameplate.png"] = 99, 99, 99
PICS[FDIR .. "name.png"] = { w = 512, h = 128, fn = solid(9, 9, 9, 255) }
PICS[FDIR .. "nameplate.png"] = { w = 1024, h = 128, fn = solid(9, 9, 9, 255) }
local Fcopy = {}
for _, n in ipairs({ "generated.txt", "name.png", "nameplate.png" }) do Fcopy[n] = M.files[FDIR .. n] end
-- [RS2.10] a Mod Loader mod with no skin.ini: its name from its mod.ini, its plate "BY" and its author (feat/sh_skinsini.lua I.Merge's key_source "mod")
local SECRET = "ZQ SECRET"
local ML = custom("test_mod_m", "Test Mod M", { kind = "modloader", name = "Zq Secret Name", plate = "BY ZQ SECRET AUTHOR", agn = true, agp = true,
                                               key_source = { char_name = "mod", char_nameplate = "mod", char_color = "default" } })

-- THE PURE PART: answer 36's table, the lines, the names in a log, the places ------------------------------------------------------------------------------------------------------------------------------
do
    local function W(e, which, exists, bad) local w, why = H.Wants(e, which, exists, bad) return tostring(w) .. "/" .. tostring(why) end
    local auto, own = { custom = true, auto_generate_name = true, auto_generate_nameplate = true }, { custom = true, auto_generate_name = false, auto_generate_nameplate = false }
    local absent = { custom = true }
    check(W(auto, "name", false) == "make/nil" and W(auto, "name", true) == "make/unused" and W(absent, "name", true) == "make/unused" and W(absent, "plate", false) == "make/nil",
        "G3-K answer 36, auto_generate_* true or absent: the made picture; one that is there is not used (%s, %s)", W(auto, "name", true), W(absent, "plate", false))
    check(W(own, "name", true) == "load/nil" and W(own, "name", false) == "make/missing" and W(own, "plate", true, "a PNG of 9000 x 9") == "make/a PNG of 9000 x 9"
        and W(own, "plate", true) == "load/nil", "G3-K answer 36, false: the owner's picture when it is there and good; missing or bad: the made one, never the game's (%s, %s)", W(own, "name", false), W(own, "plate", true, "x"))
    local mixed = { custom = true, auto_generate_name = false, auto_generate_nameplate = true }
    check(W(mixed, "name", true) == "load/nil" and W(mixed, "plate", true) == "make/unused", "G3-K each picture by its own key (the name false, the plate true)")
    local builtin = { auto_generate_name = false, auto_generate_nameplate = true }
    check(W(metal, "name", true) == "load/nil" and W(metal, "name", false) == "make/nil" and W(builtin, "name", false) == "none/nil" and W(builtin, "plate", false) == "make/nil"
        and W(builtin, "name", true, "bad") == "load/nil", "G3-K the built-in skins keep beta 1a's rule: a picture there is used, else made (or none with auto_generate_* off)")
    local l1 = H.Line36(A, "name", "unused", "HUD/name.png")
    local l2 = H.Line36(B, "plate", "missing", "HUD/nameplate.png")
    local l3 = H.Line36(C, "plate", "a PNG of 8192 x 64 (over 4096 px a side)", "HUD/nameplate.png")
    check(l1 == "Test Skin A: HUD/name.png is there but auto_generate_name is true: the made name is shown (set auto_generate_name=false in skin.ini, or \"Your own picture\" on the Mods page, to show yours)"
        and l2 == "Skin B: auto_generate_nameplate is false but HUD/nameplate.png is not there: the made nameplate is shown instead"
        and l3 == "Skin C: auto_generate_nameplate is false but HUD/nameplate.png cannot be used (a PNG of 8192 x 64 (over 4096 px a side)): the made nameplate is shown instead",
        "G3-K the three lines of answer 36 (%s | %s | %s)", l1, l2, l3)
    local l4 = H.Line36(C, "name", "is not a PNG or JPEG picture G-SA1 reads", "HUD/name.png")
    check(l4 == "Skin C: auto_generate_name is false but HUD/name.png is not a PNG or JPEG picture G-SA1 reads: the made name is shown instead",
        "G3-K a reason the scan words after the file's name follows it (%s)", l4)
    local mp = { custom = true, title = "Skin G", auto_generate_name = false, ini_auto_generate_name = true }
    local mp2 = { custom = true, title = "Skin H", auto_generate_name = false }
    check(string.find(H.Line36(mp, "name", "missing"), "auto_generate_name is false (on the Mods page) but", 1, true) ~= nil
        and string.find(H.Line36(mp2, "name", "missing"), "auto_generate_name is false (on the Mods page) but", 1, true) ~= nil
        and string.find(H.Line36(C, "name", "missing"), "(on the Mods page)", 1, true) == nil,
        "G3-K a choice the Mods page made (not the file's word, whose default is true) is said so: %s", H.Line36(mp, "name", "missing"))
    check(H.LogName(ML) == "Test Mod M" and H.LogName(A) == "Test Skin A" and H.LogName(metal) == "Metal Sonic" and H.FromMod(ML, "name") and H.FromMod(ML, "plate") and not H.FromMod(A, "name")
        and not H.FromMod(metal, "plate"), "G3-K [RS2.10] a skin named by its mod.ini is named by its folder in a log line (%s); a skin.ini's or a built-in's by its title", H.LogName(ML))
    check(H.LogText(ML, "name", "ZQ SECRET NAME") == "name from mod.ini (14 bytes)" and H.LogText(ML, "plate", "BY ZQ SECRET AUTHOR") == "plate from the mod's Author (19 bytes)"
        and H.LogText(A, "name", "TEST SKIN A") == "\"TEST SKIN A\"" and H.LogText(metal, "name", "METAL SONIC") == "\"METAL SONIC\"",
        "G3-K [RS2.10] a mod's own words never in a line, only where they come from and their length (%s; %s)", H.LogText(ML, "name", "ZQ SECRET NAME"), H.LogText(ML, "plate", "BY ZQ SECRET AUTHOR"))
    local swapped = { custom = true, key_source = { char_name = "mod", char_nameplate = "default" } }
    local own_plate = { custom = true, key_source = { char_name = "mod", char_nameplate = "skin.ini" } }
    check(H.LogText(swapped, "plate", "ABC") == "plate from mod.ini's Name (3 bytes)" and H.LogText(own_plate, "plate", "MY PLATE") == "\"MY PLATE\"",
        "G3-K answer 41's switch to the skin's own name: the plate is the mod.ini's Name (said by its length); a skin.ini plate beside it is the owner's own words")
    local P, Pm = H.Paths(C), H.Paths(metal)
    check(P and P.name == "gsa1/skins/sonic/Test Skin C/HUD/name.png" and P.plate == "gsa1/skins/sonic/Test Skin C/HUD/nameplate.png" and Pm.name == "gsa1/skins/sonic/metalsonic/hud/name.png",
        "G3-K a custom skin's places keep its folder's own case and spaces (%s); Metal Sonic's stay beta 1a's lower case", P and P.name or "nil")
    check(H.Rel(C, P.name) == "HUD/name.png" and H.Rel(C, "elsewhere/x.png") == "x.png", "G3-K a picture named in a line by its place inside the skin's folder (%s)", H.Rel(C, P.name))
    -- self-check 10's samples and verdict
    local Ls = H.Layout("name", 2)
    local sm = H.OwnSamples(Ls, 1024, 256)
    local s1 = H.OwnSamples(Ls, 512, 128)
    local inside = sm and #sm == 8
    for _, s in ipairs(sm or {}) do
        local fx = math.floor((s.x + 0.5) * 2)
        if not (s.x0 <= fx and fx <= s.x1 and s.x1 - s.x0 + 1 <= H.OWN_WINDOW and s.y1 - s.y0 + 1 <= H.OWN_WINDOW) then inside = false end
    end
    check(inside and s1 and s1[1].x0 <= s1[1].x and s1[1].x <= s1[1].x1 and H.OwnSamples(Ls, nil, 4) == nil,
        "G3-K self-check 10: 8 texels of the box, each against the file's texels round its place (a 1024 x 256 file in a 512 x 128 box: texels %d..%d for box texel %d)", sm and sm[1].x0 or -1, sm and sm[1].x1 or -1, sm and sm[1].x or -1)
    check(H.OwnTexelOk({ 100, 50, 20, 255 }, { { 96, 50, 20, 255 }, { 104, 52, 20, 255 } }) and not H.OwnTexelOk({ 130, 50, 20, 255 }, { { 96, 50, 20, 255 }, { 104, 52, 20, 255 } })
        and select(2, H.OwnTexelOk({ 1, 2, 3, 0 }, { { 200, 100, 9, 0 }, { 10, 10, 10, 255 } })) == true and H.OwnTexelOk({ 1, 2, 3, 0 }, { { 200, 100, 9, 0 }, { 10, 10, 10, 255 } })
        and not H.OwnTexelOk({ 1, 2, 3, 200 }, { { 200, 100, 9, 0 }, { 10, 10, 10, 0 } }), "G3-K self-check 10's verdict: within 8 of the file's texels round the place; by the alpha only where the file is clear there")
end

-- CHARACTER SELECT'S PAINT (the game's m_sonic and B_SONIC_e quads through S.DrawFilter, as tests/feat_skinhud_test.lua draws them) ------------------------------------------------------------------------
local st = { slot = 0, design = "R", skins = { [0] = 2 }, state = { phase = 0 }, scr = { v = {} }, F = { KIND = 32 }, m = S.Layout(3440, 1440, false, {}) }
local Dq = {}
local function gquad(d, x0, y0, x1, y1, archive)
    local V = st.scr.v
    local first = #V / 8
    for _, p in ipairs({ { x0, y0, 0, 0 }, { x1, y0, 1, 0 }, { x1, y1, 1, 1 }, { x0, y0, 0, 0 }, { x1, y1, 1, 1 }, { x0, y1, 0, 1 } }) do
        local o = #V
        V[o + 1], V[o + 2], V[o + 3], V[o + 4], V[o + 5], V[o + 6], V[o + 7], V[o + 8] = p[1], p[2], p[3], p[4], 255, 255, 255, 255
    end
    local k = d * 11
    Dq[k + 1], Dq[k + 2], Dq[k + 3], Dq[k + 4], Dq[k + 5], Dq[k + 6] = 0, first, 6, archive, 0, 0x11
    return k
end
local KN = gquad(0, 205.5, 314.4, 426.5, 369.6, 5)
local KP = gquad(1, 164, 390, 563.4, 439.9, 4)
local last = {}
local function paint()
    drawn = {}
    local rn = S.DrawFilter(st, "m_sonic", Dq, KN)
    local nd = #drawn
    local rp = S.DrawFilter(st, "B_SONIC_e", Dq, KP)
    last = { rn = rn, rp = rp, name = nd > 0 and drawn[1] or nil, plate = #drawn > nd and drawn[#drawn] or nil }
    return last
end
local function frame()
    M.T = M.T + 1 / 60
    M.frameNo = M.frameNo + 1
    M.run_hook("PostRender")
    return paint()
end
local function idle(max)
    for _ = 1, max or 400 do
        if not H.job and #H.queue == 0 then return true end
        frame()
    end
    return not H.job and #H.queue == 0
end
-- show skin `id` on Character Select until both its pictures are made and drawn (and a few frames more)
local function show(id, extra)
    local list = K.ForCharacter("sonic")
    local idx = nil
    for i, n in ipairs(list) do if n == id then idx = i end end
    check(idx ~= nil, "%s is on Character Select's list (%s of %d)", id, tostring(idx), #list)
    st.skins[0] = idx or 2
    frame()                       -- (its first draw asks for its pictures: H.Picture -> H.Want)
    local ok = idle(400)
    for _ = 1, extra or 4 do frame() end
    return ok
end
local function state(id, which) return H.state[id] and H.state[id][which] end
-- the texel of a drawn picture's atlas box at (x, y) of the box
local function box_texel(pic, x, y)
    local rt = pic and pic.page and pic.page.rt
    if not rt then return nil end
    return rt:Get(pic.x + x, pic.y + y)
end

-- A: auto_generate_* true with a name.png there: the made name and plate, the picture not used, one line --------------------------------------------------------------------------------------------------
do
    logs = {}
    show("test_skin_a")
    local sn, sp = state("test_skin_a", "name"), state("test_skin_a", "plate")
    check(sn and sn.how == "make" and sp and sp.how == "make" and H.Picture("test_skin_a", "name") ~= nil and H.Picture("test_skin_a", "plate") ~= nil and last.name ~= nil and last.plate ~= nil,
        "G3-K A: auto_generate_* true: both made by G-SA1 this session and drawn on Character Select (%s, %s)", tostring(sn and sn.how), tostring(sp and sp.how))
    local l, kind = logged("Test Skin A: HUD/name.png is there but auto_generate_name is true: the made name is shown (set auto_generate_name=false in skin.ini, or \"Your own picture\" on the Mods page, to show yours)")
    check(l ~= nil and kind == "skins" and count_logged("is there but auto_generate_name is true") == 1, "G3-K A: the line, once, kind \"skins\" (%s)", tostring(l))
    local made = logged("Test Skin A's name in the text pictures' atlas")
    check(made and string.find(made, "\"TEST SKIN A\" in ", 1, true), "G3-K A: the made line names the skin.ini's own text (%s)", tostring(made))
    local ink = sn and sn.made and sn.made.ink
    check(ink and math.abs(ink[1] - 0x39) <= 8 and math.abs(ink[2] - 0x00) <= 8 and math.abs(ink[3] - 0xb5) <= 8, "G3-K A: the made name in the skin's own char_color 3900b5 (ink read %s)", ink and H.RGBA(ink) or "nil")
    local r, g, b = box_texel(H.mats.test_skin_a.name, 256, 64)
    check(not (r == 200 and g == 10 and b == 10), "G3-K A: the owner's name.png was not copied (its colour nowhere at the box's middle)")
end
-- B: auto_generate_* false, no pictures: the made ones (never the game's SONIC), one line each ------------------------------------------------------------------------------------------------------------
do
    logs = {}
    show("test_skin_b")
    local sn, sp = state("test_skin_b", "name"), state("test_skin_b", "plate")
    check(sn and sn.how == "make" and sp and sp.how == "make" and last.name ~= nil and last.plate ~= nil, "G3-K B: false and missing: the made name and plate are drawn (never the game's own)")
    check(logged("Skin B: auto_generate_name is false but HUD/name.png is not there: the made name is shown instead", "skins") and
        logged("Skin B: auto_generate_nameplate is false but HUD/nameplate.png is not there: the made nameplate is shown instead", "skins"), "G3-K B: one line for each")
end
-- C: false, its own name.png (1024 x 256, part of it clear) copied; its nameplate.png refused by the scan's header verdict: the made plate --------------------------------------------------------------------
do
    logs = {}
    show("test_skin_c")
    local sn, sp = state("test_skin_c", "name"), state("test_skin_c", "plate")
    local pn = H.mats.test_skin_c and H.mats.test_skin_c.name
    local r, g, b, a = box_texel(pn, 300, 64)
    local wr, wg, wb, wa = PICS["gsa1/skins/sonic/Test Skin C/HUD/name.png"].fn(601, 129)
    check(sn and sn.how == "load" and pn and a == wa and math.abs(r - wr) <= 2 and math.abs(g - wg) <= 2 and b == wb and last.name ~= nil,
        "G3-K C: false and good: the owner's own name.png copied into its atlas box (%s %s %s %s, the file %d %d %d %d) and drawn", tostring(r), tostring(g), tostring(b), tostring(a), wr, wg, wb, wa)
    local s10 = logged("self-check: Skin C: your own HUD/name.png (1024 x 256, ")
    check(s10 and string.find(s10, "copied into the text pictures' atlas (page ", 1, true) and string.find(s10, "read back 8 of 8 texels as the file has them (2 by their alpha only, clear in the file); drawn on Character Select", 1, true)
        and select(2, logged("self-check: Skin C: your own HUD/name.png")) == "skins",
        "G3-K C: self-check 10 at its first draw: 8 of 8 texels read back as the file has them, its size and bytes (%s)", tostring(s10))
    check(string.find(s10 or "", string.format("(1024 x 256, %d bytes)", #M.files["gsa1/skins/sonic/Test Skin C/HUD/name.png"]), 1, true) ~= nil, "G3-K C: the bytes are the file's own size")
    check(sp and sp.how == "make" and logged("Skin C: auto_generate_nameplate is false but HUD/nameplate.png is 8192 x 64 (the most is 4096 a side): the made nameplate is shown instead", "skins")
        and last.plate ~= nil, "G3-K C: a nameplate.png the scan's header refused: the made plate, its line")
end
-- D: false, a name.png Garry's Mod does not load: queued again as "make", its line ---------------------------------------------------------------------------------------------------------------------------
do
    logs = {}
    show("test_skin_d")
    local sn = state("test_skin_d", "name")
    check(sn and sn.how == "make" and last.name ~= nil and H.stats.own_failed and H.stats.own_failed >= 1, "G3-K D: a picture that does not load: the made name instead (%s)", tostring(sn and sn.how))
    check(logged("Skin D: auto_generate_name is false but HUD/name.png does not load as a picture: the made name is shown instead", "skins")
        and not logged("Skin D's name picture could not be made"), "G3-K D: one line (not beta 1a's \"the game's own stays\")")
end
-- E: false, a name.png whose copy reads back otherwise than the file (the engine's copy swaps its colours here): self-check 10 says it differs; the made name instead ------------------------------------------------
do
    logs = {}
    show("test_skin_e")
    local sn = state("test_skin_e", "name")
    local l = logged("self-check: Skin E: your own HUD/name.png (512 x 128, ")
    check(l and string.find(l, "copied into the text pictures' atlas differs: read back 0 of 8 texels as the file has them: the made name is shown instead", 1, true) and sn and sn.how == "make" and last.name ~= nil,
        "G3-K E: self-check 10 on a wrong copy: it differs, the made name is drawn instead (%s)", tostring(l))
    local pn = H.mats.test_skin_e and H.mats.test_skin_e.name
    local r, g, b = box_texel(pn, 256, 64)
    check(not (r == 40 and g == 20 and b == 200), "G3-K E: the wrong copy is never drawn")
end
-- F [RS2.2]: a custom skin whose hud folder holds beta 1's generated.txt with older name.png and nameplate.png: nothing deleted or written there, after a show and a remake -------------------------------------
do
    logs = {}
    local ops0 = #ops
    show("test_skin_f")
    local sn = state("test_skin_f", "name")
    check(sn and sn.how == "make" and M.files[FDIR .. "name.png"] == Fcopy["name.png"] and M.files[FDIR .. "nameplate.png"] == Fcopy["nameplate.png"]
        and M.files[FDIR .. "generated.txt"] == Fcopy["generated.txt"] and not logged("beta 1's made"), "G3-K F: shown: its listed name.png and nameplate.png stay, generated.txt unchanged, no \"deleted\" line")
    check(logged("Skin F: hud/name.png is there but auto_generate_name is true") and logged("Skin F: hud/nameplate.png is there but auto_generate_nameplate is true"),
        "G3-K F: they are the owner's pictures, not used while auto_generate_* is true (one line each)")
    times[FDIR .. "name.png"] = 50
    local n = H.Remake()
    idle(800)
    local touched = {}
    for i = ops0 + 1, #ops do
        if string.find(string.lower(ops[i][2]), string.lower(FDIR), 1, true) then touched[#touched + 1] = ops[i][1] .. " " .. ops[i][2] end
    end
    check(#touched == 0 and M.files[FDIR .. "name.png"] == Fcopy["name.png"] and M.files[FDIR .. "nameplate.png"] == Fcopy["nameplate.png"] and M.files[FDIR .. "generated.txt"] == Fcopy["generated.txt"],
        "G3-K F: \"Make the skins' name pictures again\": nothing deleted or written in the custom skin's folder (%d file operations there: %s)", #touched, table.concat(touched, "; "))
    local mlist = M.files["gsa1/skins/sonic/metalsonic/hud/generated.txt"]
    check(M.files["gsa1/skins/sonic/metalsonic/hud/name.png"] == nil and mlist ~= nil and next(H.ParseGenerated(mlist)) == nil,
        "G3-K F: Metal Sonic's own folder still cleaned as beta 1a does (its listed made name.png deleted, its list emptied; %d deleted by the remake)", n)
    check(H.Picture("test_skin_f", "name") ~= nil and H.Picture("test_skin_b", "plate") ~= nil and H.Picture("test_skin_c", "name") ~= nil and state("test_skin_c", "name").how == "load",
        "G3-K F: and every custom skin's pictures made again, the owner's own picture loaded again")
end
-- M [RS2.10]: a Mod Loader skin's name and plate from its mod.ini: drawn, and in no log line; answer 41's switch to the skin's own name: the plate made again ---------------------------------------------------
do
    H.Forget("test_mod_m")        -- (the remake above made it already: made again here, inside this part's lines)
    logs = {}
    show("test_mod_m")
    check(state("test_mod_m", "name") and state("test_mod_m", "name").how == "make" and last.name ~= nil and last.plate ~= nil, "G3-K M: a Mod Loader skin's name and plate made and drawn")
    local leak = nil
    for _, l in ipairs(all_logs) do
        if string.find(string.upper(l.text), SECRET, 1, true) then leak = l.text end
    end
    check(leak == nil and #all_logs > 0, "G3-K M [RS2.10]: neither its name nor its author in any log line of the whole test so far (%d lines; %s)", #all_logs, tostring(leak))
    local ln = logged("Test Mod M's name in the text pictures' atlas")
    local lp = logged("Test Mod M's nameplate in the text pictures' atlas")
    check(ln and string.find(ln, "name from mod.ini (14 bytes) in ", 1, true) and lp and string.find(lp, "plate from the mod's Author (19 bytes) in ", 1, true)
        and logged("skin name drawn for Test Mod M on Character Select"), "G3-K M: its lines name it by its folder and say where its words come from (%s)", tostring(ln))
    local before = H.mats.test_mod_m and H.mats.test_mod_m.plate
    logs = {}
    ML.char_nameplate = ML.char_name
    ML.key_source.char_nameplate = "default"
    frame()
    check(H.mats.test_mod_m and H.mats.test_mod_m.plate ~= before and #H.queue + (H.job and 1 or 0) >= 1, "G3-K answer 41's switch (the plate now the skin's own name): its pictures made again at the next draw")
    idle(400)
    frame()
    local l2 = logged("Test Mod M's nameplate in the text pictures' atlas")
    check(l2 and string.find(l2, "plate from mod.ini's Name (14 bytes) in ", 1, true) and last.plate ~= nil and string.find(string.upper(l2), SECRET, 1, true) == nil,
        "G3-K the new plate made and drawn, said by its length only (%s)", tostring(l2))
end
-- a re-registered entry (a rescan that read the folder again: a new table under the same id) and H.Forget -----------------------------------------------------------------------------------------------------
do
    logs = {}
    show("test_skin_b")
    local old = H.mats.test_skin_b
    local e2 = {}
    for k, v in pairs(B) do e2[k] = v end
    e2.char_name, e2.title = "Skin B Two", "Skin B Two"
    K.Register("test_skin_b", e2)
    frame()
    idle(400)
    frame()
    local made = logged("Skin B Two's name in the text pictures' atlas")
    check(H.mats.test_skin_b ~= old and made and string.find(made, "\"SKIN B TWO\"", 1, true), "G3-K a changed entry (a rescan) is made again with its new words (%s)", tostring(made))
    -- the same folder read again with nothing changed (a new entry, the same words, the same picture files): adopted, not made again
    local now_t = H.mats.test_skin_b
    local e3 = {}
    for k, v in pairs(K.SKINS.test_skin_b) do e3[k] = v end
    e3.pic_bad = {}
    K.Register("test_skin_b", e3)
    logs = {}
    frame()
    frame()
    check(H.mats.test_skin_b == now_t and now_t.e == e3 and #H.queue == 0 and not H.job and not logged("Skin B Two's name in the text pictures' atlas"),
        "G3-K a rescan that changed nothing (a new entry, the same words and files): nothing made again, the new entry adopted")
    -- the same words, but the owner's own picture file changed (a rescan after they put a new one in): made again
    local e4 = {}
    for k, v in pairs(e3) do e4[k] = v end
    M.files["gsa1/skins/sonic/test skin b/HUD/name.png"] = "\137PNG a new picture of the owner's"
    PICS["gsa1/skins/sonic/test skin b/HUD/name.png"] = { w = 512, h = 128, fn = solid(5, 6, 7, 255) }
    K.Register("test_skin_b", e4)
    frame()
    check(H.mats.test_skin_b ~= now_t, "G3-K a rescan after the owner's own picture file changed (its size and time): made again")
    idle(400)
    frame()
    check(state("test_skin_b", "name") and state("test_skin_b", "name").how == "load" and last.name ~= nil, "G3-K and with auto_generate_name false the owner's new picture is used")
    local had = H.Forget("test_skin_b")
    check(had and H.mats.test_skin_b == nil and H.state.test_skin_b == nil and H.Forget("test_skin_b") == false, "G3-K H.Forget: a skin's pictures forgotten (made again when next shown), no file touched")
    check(H.Forget(nil) == false, "G3-K H.Forget(nil) is nothing")
end
-- no place for a picture (a location that names nothing readable): the made one all the same --------------------------------------------------------------------------------------------------------------------
do
    local N = custom("test_skin_n", "Test Skin N", { name = "Skin N", agn = false, agp = false, ini_agn = false, ini_agp = false, nloc = "", ploc = "" })
    N.name_tex_location, N.nameplate_tex_location = "", ""
    logs = {}
    show("test_skin_n")
    check(state("test_skin_n", "name") and state("test_skin_n", "name").how == "make" and last.name ~= nil and last.plate ~= nil, "G3-K a custom skin with no place for its pictures: the made ones")
    -- (the repair, r1b-verify-gsa1b's LOW: never silent when the skin asked for its own picture)
    local ln = logged("Skin N: auto_generate_name is false but the place name_tex_location gives is not one G-SA1 reads inside the skin's folder: the made name is shown instead", "skins")
    local lp = logged("Skin N: auto_generate_nameplate is false but the place nameplate_tex_location gives is not one G-SA1 reads inside the skin's folder: the made nameplate is shown instead", "skins")
    check(ln ~= nil and lp ~= nil and count_logged("is not one G-SA1 reads inside the skin's folder") == 2, "G3-K repair: no place and auto_generate_* false: answer 36's one line for each picture (%s)", tostring(ln))
end
-- THE REPAIR (r1b-verify-gsa1b's LOW): a folder whose name has two dots in a row ("Test..Skin O": Windows allows it, the scan takes it). Its places by the scan's own rule (I.Path on the skin.ini's place
-- alone), so its own name.png is used as answer 36 says; a '.' or '..' part of a place is still refused
do
    local O = custom("test_skin_o", "Test..Skin O", { name = "Skin O", agn = false, agp = false, ini_agn = false, ini_agp = false })
    M.files["gsa1/skins/sonic/Test..Skin O/HUD/name.png"] = "\137PNG the test's own name O"
    PICS["gsa1/skins/sonic/Test..Skin O/HUD/name.png"] = { w = 512, h = 128, fn = solid(30, 160, 90, 255) }
    local P = H.Paths(O)
    check(P and P.name == "gsa1/skins/sonic/Test..Skin O/HUD/name.png" and P.plate == "gsa1/skins/sonic/Test..Skin O/HUD/nameplate.png" and K.Location(O, O.name_tex_location) == nil,
        "G3-K repair: a folder with two dots in its name: its places by the scan's rule (%s; K.Location alone refuses it)", P and tostring(P.name) or "nil")
    local esc = { custom = true, id = "test_escape", base = "sonic", folder = "gsa1/skins/sonic/Test Escape", name_tex_location = "[skin folder]/../escape.png", nameplate_tex_location = "[skin folder]/a/./b.png" }
    local Pe = H.Paths(esc)
    local Pd = H.Paths({ custom = true, id = "test_drive", base = "sonic", folder = "gsa1/skins/sonic/Test Drive", name_tex_location = "C:/x.png", nameplate_tex_location = "[skin folder]/HUD/nameplate.png" })
    check(Pe and Pe.name == nil and Pe.plate == nil and Pd and Pd.name == nil and Pd.plate == "gsa1/skins/sonic/Test Drive/HUD/nameplate.png",
        "G3-K repair: a '..' or '.' part, or a drive, is still refused (%s, %s, %s)", tostring(Pe and Pe.name), tostring(Pe and Pe.plate), tostring(Pd and Pd.name))
    logs = {}
    show("test_skin_o")
    local sn, sp = state("test_skin_o", "name"), state("test_skin_o", "plate")
    local pn = H.mats.test_skin_o and H.mats.test_skin_o.name
    local r, g, b = box_texel(pn, 256, 64)
    local s10 = logged("self-check: Skin O: your own HUD/name.png (512 x 128, ", "skins")
    check(sn and sn.how == "load" and r and math.abs(r - 30) <= 2 and math.abs(g - 160) <= 2 and math.abs(b - 90) <= 2 and last.name ~= nil and s10 and string.find(s10, "read back 8 of 8 texels as the file has them", 1, true),
        "G3-K repair: its own name.png copied into its atlas box, drawn and self-checked (%s; texel %s %s %s; %s)", tostring(sn and sn.how), tostring(r), tostring(g), tostring(b), tostring(s10))
    check(sp and sp.how == "make" and last.plate ~= nil and logged("Skin O: auto_generate_nameplate is false but HUD/nameplate.png is not there: the made nameplate is shown instead", "skins"),
        "G3-K repair: its missing nameplate.png: the made one, its line")
end
-- THE REPAIR, its other half (found by re-running r1b-verify-gsa1b's own test after the fix above): the first text picture after a start or a reset (T.LoseAll, a device reset) is a custom skin's own
-- picture with opaque corners. The text pictures' alpha check is never run on it (its corners are the owner's: a "bad" verdict there would end every text picture of the session); it is drawn by its
-- own self-check 10 (8 texels as the file has them, alpha included); the next made picture runs the alpha check
do
    custom("test_skin_q", "Test Skin Q", { name = "Skin Q", agn = false, agp = false, ini_agn = false, ini_agp = false })
    M.files["gsa1/skins/sonic/Test Skin Q/HUD/name.png"] = "\137PNG the test's own name Q, opaque"
    PICS["gsa1/skins/sonic/Test Skin Q/HUD/name.png"] = { w = 512, h = 128, fn = solid(250, 250, 10, 255) }
    M.files["gsa1/skins/sonic/Test Skin Q/HUD/nameplate.png"] = "\137PNG the test's own plate Q, opaque"
    PICS["gsa1/skins/sonic/Test Skin Q/HUD/nameplate.png"] = { w = 1024, h = 128, fn = solid(10, 250, 250, 255) }
    T.LoseAll("the test's device reset")
    check(T.check.state == nil, "G3-K repair: after a reset the text pictures' alpha check is to run again (%s)", tostring(T.check.state))
    logs = {}
    show("test_skin_q")
    local sn, sp = state("test_skin_q", "name"), state("test_skin_q", "plate")
    check(sn and sn.how == "load" and sp and sp.how == "load" and sn.own_ok and sp.own_ok and T.check.state == nil and not logged("NOT OK"),
        "G3-K repair: two own opaque pictures first after a reset: both loaded, the alpha check not run on them (state %s), no NOT OK line", tostring(T.check.state))
    check(last.name ~= nil and last.plate ~= nil and H.Picture("test_skin_q", "name") ~= nil and H.Picture("test_skin_q", "plate") ~= nil,
        "G3-K repair: and drawn on Character Select by their self-check 10 (never the game's own meanwhile)")
    show("test_skin_b")
    check(T.check.state == "ok" and logged("alpha check on page") ~= nil and not logged("NOT OK"), "G3-K repair: the next made picture runs the alpha check: %s", tostring(T.check.state))
end
-- NOTHING WRITTEN: no write ending .ini, nothing written, deleted or renamed in any custom skin's folder in the whole test --------------------------------------------------------------------------------------
do
    local ini, inside = 0, {}
    for _, op in ipairs(ops) do
        local p = string.lower(op[2])
        if string.match(p, "%.ini$") then ini = ini + 1 end
        for _, id in ipairs(K.ORDER) do
            local e = K.SKINS[id]
            if e and e.custom and string.find(p, string.lower(e.folder) .. "/", 1, true) == 1 then inside[#inside + 1] = op[1] .. " " .. op[2] end
        end
    end
    check(ini == 0 and #inside == 0, "G3-K [answer 36, RS2.2] no write ending .ini (%d), nothing written, deleted or renamed in a custom skin's folder (%d: %s) over %d file operations", ini, #inside,
        table.concat(inside, "; "), #ops)
    local src = host_read(root .. "/gsa1/feat/cl_skinhud.lua") .. host_read(root .. "/gsa1/feat/sh_skinhud.lua")
    local code = string.gsub(src, "%-%-[^\n]*", "")
    check(string.find(code, "file.Open", 1, true) == nil and string.find(code, "file.Rename", 1, true) == nil and string.find(code, "file.Append", 1, true) == nil,
        "G3-K the pictures' code opens, renames and appends to no file (the scan reads; Material() loads a picture; beta 1a's generated.txt clean-up, built-in skins only, is its only write)")
end
do
    local leak = nil
    for _, l in ipairs(all_logs) do
        if string.find(string.upper(l.text), SECRET, 1, true) then leak = l.text end
    end
    check(leak == nil, "G3-K [RS2.10] at the end: no line of the whole test (%d) carries the Mod Loader skin's own words (%s)", #all_logs, tostring(leak))
end
check(#M.reported == 0, "no Lua error reported (%s)", tostring(M.reported[1]))
info("a stand-in test: the mock's DATA tree, Material() and pixel model. Whether Garry's Mod loads a name.png from a folder with a space and capitals, and how its copy reads back, only the owner's game shows (self-check 10)")
return done()
