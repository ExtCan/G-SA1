-- feat_skinsini_test.lua - G1 / G1-K of sadc docs/research/gsa1_100_skins.md 6 (1.0.0-beta1b): the skin.ini reader, the key table, the merge with a Mod Loader mod's values, the paths, the one open
-- function, the names, the picture and model headers: addon/lua/gsa1/feat/sh_skinsini.lua as it is, pure Lua in Garry's Mod's own LuaJIT (tests/lua_host.c). Every input is the test's own words and
-- numbers: no owner's file, no mod's file.
--   lua_host tests/feat_skinsini_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_skinsini_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end

GSA1 = nil
M.load("gsa1/sh_config.lua")
check(M.load("gsa1/feat/sh_skins.lua"), "sh_skins.lua loads")
check(M.load("gsa1/feat/sh_skinsini.lua"), "sh_skinsini.lua loads")
local I, K = GSA1.SkinsIni, GSA1.Skins
if not (I and I.Parse) then return done() end

-- 1. the key table ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local want = { "skin_for", "char_name", "char_color", "auto_generate_name", "name_tex_location", "char_nameplate", "auto_generate_nameplate", "nameplate_tex_location",
                   "use_life_icon", "life_icon_location", "upgrade_model_compatibility", "voice", "glow_color", "trail_color", "super_glow" }
    local got = {}
    for i, r in ipairs(I.KEYS) do got[i] = r.key end
    check(table.concat(got, " ") == table.concat(want, " "), "I.KEYS: the fifteen keys in order, 1.0.0-beta2's super_glow last (the owner's answer 52) (%s)", table.concat(got, " "))
    local helps = 0
    for _, r in ipairs(I.KEYS) do if type(r.help) == "string" and #r.help > 10 and type(r.values) == "string" and type(r.doc_default) == "string" then helps = helps + 1 end end
    check(helps == 15, "every key has its help line, values and default words (%d)", helps)
    check(I.KEY.super_glow and I.KEY.super_glow.kind == "hex" and I.KEY.super_glow.default == nil, "super_glow: a colour like glow_color, no default (the Super form's own glow)")
    check(I.KEY.upgrade_model_compatibility.default == "auto" and I.KEY.voice.default == true and I.KEY.glow_color.default == nil and I.KEY.use_life_icon.default == false,
        "the defaults: auto, voice true, no glow colour, no life icon")
    check(not string.find(I.KEY.upgrade_model_compatibility.help, "ball", 1, true), "[RS2.19] the upgrade circle is never called a ball")
end

-- 2. a file in the owner's format, in this test's own words ----------------------------------------------------------------------------------------------------------------------------------------------
local CRLF = "\r\n"
local sample = table.concat({
    "skin_for=Sonic ## the base character", "",
    "char_name=Test Rider ## the name", "",
    "char_color=12ab9f ## no hash in front", "",
    "auto_generate_name=true ## made each session", "",
    "name_tex_location=[skin folder]/HUD/name.png ## a place ", "",
    "These words are plain prose: the reader skips them, even with = signs in them", "",
    "char_nameplate=Rider (Demo) ## brackets and a space", "",
    "auto_generate_nameplate=true ## as the name", "",
    "nameplate_tex_location=[skin folder]/HUD/nameplate.png ## the plate", "",
    "use_life_icon=false ## the game's icon", "",
    "life_icon_location=[skin folder]/HUD/life.png ## the icon", "",
    "upgrade_model_compatibility=none ## no upgrade models", "",
}, CRLF) .. CRLF      -- (every line ends in CRLF, the last one empty, as the owner's format has it)
do
    local t0 = host_clock()
    local p, why = I.Parse(sample)
    local ms = (host_clock() - t0) * 1000
    check(p ~= nil, "the sample parses (%s)", tostring(why))
    if p then
        local n = 0
        for _ in pairs(p.given) do n = n + 1 end
        check(n == 11 and p.prose == 1 and #p.notes == 0 and p.unknown == 0, "11 keys, 1 line of plain words, 0 notes, 0 unknown keys (%d, %d, %d, %d)", n, p.prose, #p.notes, p.unknown)
        check(p.nlines == 24, "24 lines, the empty piece after the last line break not counted (%d)", p.nlines)
        check(p.keys.skin_for == "sonic" and p.keys.char_name == "Test Rider" and p.keys.char_color == "12ab9f" and p.keys.char_nameplate == "Rider (Demo)",
            "the values as meant: sonic, \"Test Rider\", 12ab9f, \"Rider (Demo)\"")
        check(p.keys.auto_generate_name == true and p.keys.use_life_icon == false and p.keys.upgrade_model_compatibility == "none",
            "true, false, none")
        check(p.keys.name_tex_location == "[skin folder]/HUD/name.png" and p.keys.life_icon_location == "[skin folder]/HUD/life.png",
            "the locations inside the skin folder (a trailing space before the line break trimmed)")
        check(p.given.voice == nil and p.given.glow_color == nil and p.given.trail_color == nil, "the three keys of answer 33 absent")
        info("the sample: %.3f ms", ms)
    end
end

-- 3. each rule by itself ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function parse(s) return I.Parse(s) end
do
    local p = parse("skin_for=sonic\nchar_name=A\n")
    check(p and p.nlines == 2 and p.keys.char_name == "A", "LF lines")
    p = parse("skin_for=sonic\rchar_name=B\r")
    check(p and p.nlines == 2 and p.keys.char_name == "B", "a lone CR ends a line")
    p = parse("\239\187\191skin_for=sonic\n")
    check(p and p.bom and p.keys.skin_for == "sonic", "a UTF-8 byte-order mark is dropped")
    p = parse("Skin_For=Miles\nCHAR_NAME=Big Name\n")
    check(p and p.keys.skin_for == "tails" and p.keys.char_name == "Big Name", "keys in any case; Miles is Tails")
    p = parse("char_name=\"Quoted Name\"\nvoice='false'\n")
    check(p and p.keys.char_name == "Quoted Name" and p.keys.voice == false, "quotes come off")
    p = parse("char_color=#ABCDEF\nglow_color=0x7F00FF\ntrail_color=00ffcc\n")
    check(p and p.keys.char_color == "abcdef" and p.keys.glow_color == "7f00ff" and p.keys.trail_color == "00ffcc", "colours with #, 0x, none; lower case")
    p = parse("char_name=One\nchar_name=Two\n")
    check(p and p.keys.char_name == "Two" and #p.notes == 1 and p.notes[1].line == 2, "a key twice: the later, with a note on its line")
    p = parse("char_name=One\nchar_name=\n")
    check(p and p.keys.char_name == "One" and #p.notes == 1, "a later bad value keeps the earlier good one")
    local lines = {}
    for i = 1, 80 do lines[i] = "unknown_" .. i .. "=v" end
    p = parse(table.concat(lines, "\n"))
    local nx = 0
    for _ in pairs(p and p.extra or {}) do nx = nx + 1 end
    check(p and p.unknown == 80 and nx == 64 and #p.notes == 32 and p.more_notes == 48, "80 unknown keys: 64 kept, 32 notes and 48 more (%d, %d, %d)", nx, p and #p.notes or -1,
        p and p.more_notes or -1)
    p = parse(string.rep("x", 5000) .. "\nchar_name=After\n")
    check(p and p.keys.char_name == "After" and p.notes[1] and p.notes[1].line == 1, "a 5,000-byte line is skipped with a note")
    lines = {}
    for i = 1, 2500 do lines[i] = "k" .. i .. "=v" end
    p = parse(table.concat(lines, "\n"))
    check(p and p.nlines == 2000, "2,500 lines: 2,000 read (%s)", tostring(p and p.nlines))
    local big = string.rep("a", 65537)
    local q, why = parse(big)
    check(q == nil and string.find(why, "65537", 1, true), "65,537 bytes refused (%s)", tostring(why))
    q, why = parse("skin_for=sonic\0\n")
    check(q == nil and string.find(why, "zero byte", 1, true), "a zero byte: not a text file (%s)", tostring(why))
    p = parse("skin_for=Sonik\nchar_color=12345\nuse_life_icon=maybe\nupgrade_model_compatibility=most\nchar_name=\n")
    check(p and #p.notes == 5 and p.given.skin_for == nil and p.given.char_color == nil and p.given.use_life_icon == nil and p.given.upgrade_model_compatibility == nil,
        "a bad skin_for, colour, boolean, compatibility and an empty name: five notes, none given")
    local echoed = false
    for _, n in ipairs(p and p.notes or {}) do if string.find(n.text, "Sonik", 1, true) or string.find(n.text, "maybe", 1, true) or string.find(n.text, "most", 1, true) then echoed = true end end
    check(not echoed, "a note names the rule, never the text written")
    p = parse("char_name=Tab\tName\1\2\n")
    check(p and p.keys.char_name == "Tab\tName" or (p and not string.find(p.keys.char_name, "\1", 1, true)), "control bytes removed from a name")
    p = parse("char_name=" .. string.rep("\226\130\172", 30) .. "\n")
    check(p and #p.keys.char_name <= 64 and #p.keys.char_name % 3 == 0, "a name is cut to 64 bytes at a character's start (%d)", p and #p.keys.char_name or -1)
    p = parse("[section]\nchar_name=X\n")
    check(p and p.sections == 1 and p.keys.char_name == "X", "a [section] line is skipped with a note")
    p = parse("char_color=##ff8000\n")
    check(p and p.given.char_color == nil, "## wins: '##ff8000' is a note, not a colour")
    p = parse("  # a comment\n; another\nchar_name=Y\n")
    check(p and p.comments == 2 and p.keys.char_name == "Y", "lines starting with # or ; are comments")
    p = parse("glow_colour=ff0000\ntrail_colr=00ff00\nvoices=false\n")
    local nears = {}
    for _, n in ipairs(p and p.notes or {}) do nears[#nears + 1] = n.text end
    nears = table.concat(nears, " | ")
    check(string.find(nears, "did you mean glow_color", 1, true) and string.find(nears, "did you mean trail_color", 1, true) and string.find(nears, "did you mean voice", 1, true),
        "near misses: did you mean ...? (%s)", nears)
    p = parse("voice=No\nauto_generate_name=OFF\nuse_life_icon=1\nauto_generate_nameplate=yes\n")
    check(p and p.keys.voice == false and p.keys.auto_generate_name == false and p.keys.use_life_icon == true and p.keys.auto_generate_nameplate == true, "true / false in every spelling")
end

-- 4. the paths (every hostile location of 4.16) -----------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local exts = { png = true, jpg = true, jpeg = true }
    local good = { ["[skin folder]/HUD/name.png"] = "HUD/name.png", ["[SKIN FOLDER]/hud/a.jpg"] = "hud/a.jpg", ["HUD\\x.png"] = "HUD/x.png", ["/top.png"] = "top.png",
                   ["Folder With Space/Pic (1).jpeg"] = "Folder With Space/Pic (1).jpeg" }
    local bad = { "../../../x.png", "C:/Windows/x.png", "a/[skin folder]/b.png", "HUD//x.png", string.rep("a", 300) .. ".png", "life.exe", "HUD/./x.png", "HUD/x?.png",
                  "HUD/x\1.png", "//server/share/x.png", "[skin folder]x.png", "", "...", "HUD/x.png:stream" }
    local ok = true
    for loc, want in pairs(good) do
        local r = I.Path(loc, { max = 200, exts = exts })
        if r ~= want then ok = false info("path %q -> %q", loc, tostring(r)) end
    end
    check(ok, "good locations resolve inside the folder")
    ok = true
    for _, loc in ipairs(bad) do
        local r, why = I.Path(loc, { max = 200, exts = exts })
        if r ~= nil or type(why) ~= "string" then ok = false info("hostile %q -> %q", loc, tostring(r)) end
    end
    check(ok, "every hostile location refused with its reason (%d)", #bad)
    check(I.Path(string.rep("a/", 9) .. "b.txt") == nil and I.Path(string.rep("a/", 8) .. "b.txt") ~= nil, "at most 8 folders deep")
    check(I.Path(string.rep("x", 261)) == nil and I.Path(string.rep("x", 260)) ~= nil, "[RS2.17] 260 bytes accepted, 261 refused")
    check(I.Path("[skin folder]/a.png", { token = false }) == nil, "[skin folder] refused where the caller says so")
end

-- 5. the one open function ([RS2.15]) --------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local opened = {}
    file.Open = function(path, mode, where)
        opened[#opened + 1] = path .. "|" .. mode .. "|" .. tostring(where)
        local data = "0123456789"
        return { Size = function() return #data end, Read = function(_, n) return string.sub(data, 1, n) end, Close = function() end }
    end
    local folder = "gsa1/skins/sonic/Test Mod A"
    local d, size = I.Read(folder, "models/a.sa1mdl")
    check(d == "0123456789" and size == 10 and opened[1] == folder .. "/models/a.sa1mdl|rb|DATA", "I.Read: file.Open(path, \"rb\", \"DATA\"), every byte")
    local refused = 0
    for _, rel in ipairs({ "Prog.DLL", "bin/x.exe", "x.dll.", "x.DlL  ", "data/mine.txt" }) do
        if not I.Open(folder, rel, { "data/Mine.TXT" }) then refused = refused + 1 end
    end
    check(refused == 5 and #opened == 1 and I.programs >= 5, "every .dll / .exe in any case, a trailing dot or space, and the caller's never-open path: refused, never opened (%d)", refused)
    check(I.Open("gsa1/other", "x.png") == nil and I.Open(folder, "../x.png") == nil and #opened == 1, "nothing outside a skin folder")
    d = I.Read(folder, "x.bin", 4)
    check(d == nil, "a file over the cap is refused before its bytes are read")
    file.Open = function() return { Size = function() return 10 end, Read = function() return "0123" end, Close = function() end } end
    local _, why = I.Read(folder, "short.bin")
    check(why == "read 4 of 10 bytes", "fewer bytes than the size: refused (%s)", tostring(why))
    local h, sz = I.ReadHead(folder, "short.bin", 4)
    check(h == "0123" and sz == 10, "I.ReadHead: the first bytes and the size")
    file.Open = nil
end

-- 6. names -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local taken = { metal = true, sonic = true, super = true }
    local function tk(id) return taken[id] == true end
    local cases = { ["Test Skin"] = "test_skin", ["Night Rider (Two)"] = "night_rider_two", Metal = "metal_2", sonic = "sonic_2", ["123abc"] = "skin_123abc",
                    ["Sonic  CD  (1993)"] = "sonic_cd_1993", ["__x__"] = "x", ["!!!"] = "skin", ["\195\169t\195\169"] = "t" }
    local bad = {}
    for name, want in pairs(cases) do
        local got = I.IdOf(name, tk)
        if got ~= want then bad[#bad + 1] = name .. " -> " .. got end
    end
    check(#bad == 0, "I.IdOf: the folder names to console names (%s)", table.concat(bad, ", "))
    local long = I.IdOf(string.rep("abc", 20), function(id) return id == string.sub(string.rep("abc", 20), 1, 32) end)
    check(#long <= 32 and string.find(long, "_2$") ~= nil and string.match(long, "^[a-z][a-z0-9_]*$") ~= nil, "at most 32 bytes, _2 kept inside (%s)", long)
    check(I.SafeName("Folder (1)") and not I.SafeName("..") and not I.SafeName("a/b") and not I.SafeName("a:b") and not I.SafeName(string.rep("a", 65)), "the folder-name rule")
    local s = I.Sorted({ "b", "A", "a", "B", "_x" })
    check(table.concat(s, ",") == "_x,A,a,B,b", "case-insensitive, then byte order (%s)", table.concat(s, ","))
end

-- 7. colours, booleans, hue, near keys --------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local hexes = { ["ff8000"] = "ff8000", ["#FF8000"] = "ff8000", ["0xff8000"] = "ff8000", ["0X123456"] = "123456", ["f80"] = false, ["ff8000aa"] = false, orange = false,
                    ["#gg8000"] = false, ["# ff8000"] = false, [""] = false, ["000000"] = "000000" }
    local bad = {}
    for v, want in pairs(hexes) do
        local got = I.Hex(v)
        if (want == false and got ~= nil) or (want and got ~= want) then bad[#bad + 1] = v end
    end
    check(#bad == 0, "I.Hex (%s)", table.concat(bad, " "))
    local h1, a1 = I.HasHue("7f00ff")
    local h2 = I.HasHue("808080")
    local h3, a3 = I.HasHue("00ffcc")
    check(h1 and math.abs(a1 - 269.9) < 0.2 and not h2 and h3 and math.abs(a3 - 168.0) < 0.2 and not I.HasHue("ffffff") and not I.HasHue("000000"),
        "hue: 7f00ff 269.9, 00ffcc 168.0; greys have none (%.1f %.1f)", a1 or -1, a3 or -1)
    check(I.NearKey("glow_colour") == "glow_color" and I.NearKey("trail_colr") == "trail_color" and I.NearKey("voices") == "voice" and I.NearKey("zzzzzzzz") == nil,
        "near keys")
end

-- 8. the merge (keys 3.5) -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local base = { skin_for = "sonic", folder_name = "Test Mod A", color = "0053FA" }
    local f, src = I.Merge(nil, nil, base)
    check(f.skin_for == "sonic" and f.char_name == "Test Mod A" and f.char_color == "0053fa" and f.char_nameplate == "Test Mod A" and f.upgrade_model_compatibility == "auto"
        and f.voice == true and f.glow_color == nil and src.char_name == "default", "no file at all: the defaults (the folder's name, the base's colour, auto, Sonic's voice)")
    local from_mod = { char_name = "Mod Title", char_nameplate = "BY SOMEONE", use_life_icon = true, upgrade_model_compatibility = "auto", char_color = "bad", life_icon_location = "x.png" }
    f, src = I.Merge(nil, from_mod, base)
    check(f.char_name == "Mod Title" and f.char_nameplate == "BY SOMEONE" and f.use_life_icon == true and src.char_name == "mod" and src.char_color == "default"
        and f.life_icon_location == "[skin folder]/HUD/life.png", "a mod's values; a bad one and a path from the mod fall through to the default")
    local p = I.Parse("voice=false\nchar_name=Own Name\nglow_color=bad\n")
    f, src = I.Merge(p, from_mod, base)
    check(f.char_name == "Own Name" and src.char_name == "skin.ini" and f.voice == false and src.voice == "skin.ini" and f.char_nameplate == "BY SOMEONE" and src.char_nameplate == "mod"
        and f.glow_color == nil, "skin.ini wins key by key; a bad skin.ini value falls through")
    base.plate_from = "name"
    f, src = I.Merge(nil, from_mod, base)
    check(f.char_nameplate == "Mod Title" and src.char_nameplate == "default", "answer 41: the plate switch on the skin's own name")
    p = I.Parse("char_nameplate=My Plate\n")
    f = I.Merge(p, from_mod, base)
    check(f.char_nameplate == "My Plate", "a skin.ini's char_nameplate always wins")
end

-- 9. headers ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local function be32(n) return string.char(math.floor(n / 16777216) % 256, math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256) end
    local png = "\137PNG\r\n\26\n" .. be32(13) .. "IHDR" .. be32(1024) .. be32(256) .. "\8\6\0\0\0"
    local w, h, k = I.PictureSize(png)
    check(w == 1024 and h == 256 and k == "png", "a PNG header: 1024 x 256")
    local jpg = "\255\216\255\224\0\16JFIF\0\1\1\0\0\1\0\1\0\0" .. "\255\192\0\17\8\0\128\1\0\3\1\34\0\2\17\1\3\17\1"
    w, h, k = I.PictureSize(jpg)
    check(w == 256 and h == 128 and k == "jpeg", "a JPEG's SOF0 after an APP0: 256 x 128 (%s %s)", tostring(w), tostring(h))
    check(I.PictureSize("GIF89a....") == nil and I.PictureSize(string.sub(png, 1, 20)) == nil, "not a picture; a PNG cut short")
    local ok, ver = I.ModelHead("SA1MDL\0\3")
    check(ok and ver == 3, "a model's first 8 bytes: SA1MDL, version 3")
    local ok2, why2, magic2 = I.ModelHead("SA2MDL\0\3")
    local ok3, why3, magic3 = I.ModelHead("\0\1\2\3\4\5\6\7")
    check(not ok2 and magic2 == "SA2MDL" and string.find(why2, "Chunk", 1, true) and not ok3 and magic3 == nil and string.find(why3, "unknown first bytes", 1, true),
        "[RS2.10] another known magic by name; unknown first bytes never printed")
    local a = I.Hash8("abc")
    check(type(a) == "string" and #a == 8 and I.Fnv("") == "811c9dc5" and I.Fnv("a") == "e40c292c", "the hash: 8 hex digits; FNV-1a's own test values (%s)", I.Fnv("a"))
end

-- 10. K.DescOf's file branch (the frozen shape) ----------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local e = { source = "file", identity = "file:sonic/test_skin#0a1b2c3d", base_kind = 0, ini_upgrades = "none", glow_color = "ff8000", trail_color = "808080", trail_nohue = true }
    local prepared = 0
    e.prepare = function() prepared = prepared + 1 end
    local d = K.DescOf(e)
    check(d.source == "file" and d.id == e.identity and d.base_kind == 0 and d.upgrade_compat == 0 and math.abs(d.glow_r - 1) < 1e-9 and math.abs(d.glow_g - 128 / 255) < 1e-9
        and d.glow_b == 0 and d.glow_inflate == 0.30 and d.trail_r == 0 and d.files == nil and prepared == 1, "a wear: by identity only, the colours, glow_inflate 0.30, no bytes, prepared once")
    d = K.DescOf(e, { files = { { name = "models/a.sa1mdl", data = "x" } } })
    check(d.files and d.files[1].name == "models/a.sa1mdl" and prepared == 1, "a check or preload: the files added, no prepare")
    e.ini_upgrades, e.glow_color, e.trail_color, e.trail_nohue = nil, "000000", "00ffcc", nil
    d = K.DescOf(e, {})
    check(d.upgrade_compat == 3 and d.glow_r == 0 and d.glow_g == 0 and d.trail_g == 1 and math.abs(d.trail_b - 0.8) < 1e-9, "auto 3; 000000 no glow; a trail with a hue")
    local metal = K.DescOf(K.SKINS.metalsonic)
    check(metal.model_file == "ADV02.PRS" and metal.source == nil, "Metal Sonic's disc desc unchanged")
end

-- 11. the fuzz (4,000 inputs: no Lua error, every value inside the rules, each under 5 ms) ---------------------------------------------------------------------------------------------------------------
do
    local seed = 12345
    local function rnd(n)
        seed = (seed * 1103515245 + 12345) % 2147483648
        return seed % n
    end
    local twin = sample .. "voice=false" .. CRLF .. "glow_color=#7f00ff" .. CRLF .. "trail_color=00ffcc" .. CRLF
    local errors, outside, slowest, parsed = 0, 0, 0, 0
    for i = 1, 4000 do
        local s
        if i % 2 == 0 then
            local t = {}
            for j = 1, rnd(600) do t[j] = string.char(rnd(256)) end
            s = table.concat(t)
        else
            local t = { string.sub(twin, 1, rnd(#twin)) }
            for _ = 1, 1 + rnd(8) do
                local at = 1 + rnd(#twin)
                t[#t + 1] = string.char(rnd(256)) .. string.sub(twin, at, at + rnd(40))
            end
            s = table.concat(t)
        end
        local t0 = host_clock()
        local ok, p = pcall(I.Parse, s)
        local ms = (host_clock() - t0) * 1000
        if ms > slowest then slowest = ms end
        if not ok then
            errors = errors + 1
        elseif p then
            parsed = parsed + 1
            for k, v in pairs(p.keys) do
                local row = I.KEY[k]
                if not row then outside = outside + 1
                elseif row.kind == "bool" and type(v) ~= "boolean" then outside = outside + 1
                elseif row.kind == "hex" and not string.match(v, "^[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]$") then outside = outside + 1
                elseif row.kind == "text" and (#v > 64 or string.find(v, "[%z\1-\31]")) then outside = outside + 1
                elseif row.kind == "path" and (string.find(v, "..", 1, true) or string.find(v, ":", 1, true)) then outside = outside + 1 end
            end
            if #p.notes > 32 then outside = outside + 1 end
        end
    end
    check(errors == 0 and outside == 0 and slowest < 5, "4,000 fuzzed inputs (%d parsed): %d Lua errors, %d values outside the rules, the slowest %.3f ms", parsed, errors, outside, slowest)
    -- the worst accepted case: 64 KiB of short lines, 2,000 unknown keys
    local t = {}
    for i = 1, 6000 do t[i] = "unknownkey" .. i .. "=v" end
    local s = string.sub(table.concat(t, "\n"), 1, 65536)
    -- (the best of three runs: other builds share this PC while the suite runs; the slowest run is printed too)
    local best, worst, p = 1e9, 0, nil
    for _ = 1, 3 do
        local t0 = host_clock()
        p = I.Parse(s)
        local ms = (host_clock() - t0) * 1000
        best, worst = math.min(best, ms), math.max(worst, ms)
    end
    check(p ~= nil and best < 5, "64 KiB of unknown keys: %.3f ms (the slowest of three %.3f ms)", best, worst)
end

-- 12. long runs of blanks inside lines (r1b-fix-gsa1; r1b-verify-gsa1's fail 1: the first trim was quadratic in a run of blanks, 2.7 s for one crafted 61 KiB file). Each case 64 KiB of the
-- test's own lines of up to 4,096 bytes, the best of three runs under 10 ms (other builds share this PC while the suite runs; the slowest run is printed too)
do
    local function fill(line, total)
        local t, n = {}, 0
        while n + #line + 2 <= total do
            t[#t + 1] = line
            n = n + #line + 2
        end
        return table.concat(t, "\r\n")
    end
    local cases = {
        { "blanks between two words", fill("q" .. string.rep(" ", 4094) .. "z", 65536) },
        { "tabs between two words", fill("q" .. string.rep("\t", 4094) .. "z", 65536) },
        { "a key, then blanks, then a word", fill("voice=" .. string.rep(" ", 4088) .. "z", 65536) },
        { "a colour key, then blanks, then a word", fill("glow_color=" .. string.rep(" ", 4080) .. "z", 65536) },
        { "blanks inside quotes", fill("voice=\"" .. string.rep(" ", 4087) .. "\"z", 65536) },
        { "blanks on both sides of a word", fill(string.rep(" ", 2000) .. "z" .. string.rep(" ", 2000) .. "q", 65536) },
        { "a word, blanks, a word, blanks", fill("q" .. string.rep(" ", 3900) .. "z" .. string.rep(" ", 190), 65536) },
        { "a prose line of blanks and a ## note", fill("q" .. string.rep(" ", 4000) .. "## z", 65536) },
    }
    local slow, worst_all = {}, 0
    for _, c in ipairs(cases) do
        local best, worst, p = 1e9, 0, nil
        for _ = 1, 3 do
            local t0 = host_clock()
            p = I.Parse(c[2])
            local ms = (host_clock() - t0) * 1000
            best, worst = math.min(best, ms), math.max(worst, ms)
        end
        worst_all = math.max(worst_all, best)
        if not p or best >= 10 then slow[#slow + 1] = string.format("%s: %.2f ms (slowest of three %.2f)%s", c[1], best, worst, p and "" or " refused") end
        info("%s, %d bytes: %.3f ms (the slowest of three %.3f ms)", c[1], #c[2], best, worst)
    end
    check(#slow == 0, "%d crafted 64 KiB files with long runs of blanks: each read in under 10 ms (the slowest %.3f ms)%s", #cases, worst_all, #slow > 0 and (": " .. table.concat(slow, "; ")) or "")
    -- the trim's rule itself: spaces and tabs off both ends only
    local T = I.Trim
    check(T("  a b \t") == "a b" and T("\t\t") == "" and T("") == "" and T("x") == "x" and T(" \r ") == "\r" and T("a" .. string.rep(" ", 4000) .. "b") == "a" .. string.rep(" ", 4000) .. "b",
        "I.Trim: spaces and tabs off both ends, the inside and other bytes kept")
    local p = I.Parse("char_name=  Two  Words  \t\r\nvoice=\t false \r\n")
    check(p and p.keys.char_name == "Two  Words" and p.keys.voice == false, "a value's blanks at both ends trimmed, the inside kept")
end

-- 1.0.0-beta2: super_glow (the owner's answer 52, rounds plan 14.1bu: "Add a `super_glow:` in the ini file"), read and bounded like glow_color; "super_glow:" as the owner wrote it
-- is read too, with a note on its line; a bad value is noted and ignored; every other "key:" line stays plain words
do
    local function notes_of(p)
        local t = {}
        for _, n in ipairs(p and p.notes or {}) do t[#t + 1] = n.line .. " " .. n.text end
        return table.concat(t, " | ")
    end
    local p1 = I.Parse("skin_for=Sonic\r\nsuper_glow=#FFD700\r\n")
    check(p1 and p1.keys.super_glow == "ffd700" and p1.given.super_glow and #p1.notes == 0, "super_glow=#FFD700: read as ffd700 with no note (%s)", notes_of(p1))
    local p2 = I.Parse("super_glow: ffd700 ## the owner's way\r\n")
    check(p2 and p2.keys.super_glow == "ffd700" and #p2.notes == 1 and p2.notes[1].line == 1 and string.find(p2.notes[1].text, "written with ':'", 1, true) ~= nil and p2.prose == 0,
        "super_glow: ffd700 (with ':'): read, one note on line 1 (%s)", notes_of(p2))
    local p3 = I.Parse("SUPER_GLOW:0x00ffcc\r\n")
    check(p3 and p3.keys.super_glow == "00ffcc" and #p3.notes == 1, "SUPER_GLOW:0x00ffcc: any case, 0x, read with its note (%s)", notes_of(p3))
    local p4 = I.Parse("super_glow=gold\r\nsuper_glow:12345\r\n")
    check(p4 and p4.keys.super_glow == nil and not p4.given.super_glow and #p4.notes == 3, "a bad super_glow (gold, 12345) is noted and ignored: the Super form's own glow (%s)", notes_of(p4))
    local p5 = I.Parse("glow_color: ff0000\r\nchar_name: Colon Name\r\n")
    check(p5 and p5.keys.glow_color == nil and p5.keys.char_name == nil and p5.prose == 2 and #p5.notes == 0, "glow_color: and char_name: stay plain words (only super_glow takes ':')")
    local p6 = I.Parse("super_glow=ffd700\r\nsuper_glow=000000\r\n")
    check(p6 and p6.keys.super_glow == "000000" and #p6.notes == 1, "super_glow twice: the later (000000: the Super form's own glow), with a note")
    for _, v in ipairs({ "super_glow:", "super_glow :", "super_glow::ffd700", "super_glow=:ffd700", ":super_glow", "super_glow" .. string.rep(":", 3000) }) do
        local ok, pp = pcall(I.Parse, v .. "\n")
        if not (ok and pp and pp.keys.super_glow == nil) then check(false, "a broken super_glow line is never read nor an error (%s)", v) end
    end
    local f = I.Merge(p2, { super_glow = "ff00ff" }, { skin_for = "sonic", folder_name = "x" })
    local g = I.Merge(nil, { super_glow = "ff00ff" }, { skin_for = "sonic", folder_name = "x" })
    check(f.super_glow == "ffd700" and g.super_glow == "ff00ff" and I.Merge(nil, nil, { skin_for = "sonic" }).super_glow == nil, "I.Merge: a skin.ini's super_glow wins; absent: none")
end

return done()
