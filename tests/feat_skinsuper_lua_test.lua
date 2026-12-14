-- feat_skinsuper_lua_test.lua - Super Sonic on a custom skin in the addon (1.0.0-beta2, beta 1c's part, lane b2-1c-gsa1; sadc build/research/plan100b2/1c section 7 G-S1 and G-S2,
-- D-1c-7 and 4.4; sadc docs/research/gsa1_100_skins.md 3.12.5; the owner's answers 35, 39 and 52). In Garry's Mod's own LuaJIT (tests/lua_host.c) with tests/lua_mock.lua and a
-- stand-in of the module (its file skins and its Super Sonic calls, with libsa1.h's numbers; every input is this test's own words and numbers: no owner's file, no mod's file).
-- The whole addon through its autorun; the Mod Loader reader and the pictures are left out (their own tests cover them). A STAND-IN: the real binding is
-- tests/feat_skinsuper_real.lua's (GM-S, GM-P).
--   G-S1: feat/cl_super.lua's S.Extras for a custom skin whose check names a Super Sonic body: the world G-SA1's own transforming Sonic gets (SA1_CREATE_SUPER_CAPABLE, the
--         General form's super flags S.GeneralFlags; SA1_SUPER_START on a re-creation while Super, never at a spawn or a switch) plus SA1_CREATE_SKIN and the skin's desc; the
--         spawn's gsa1.Create gets it; skin.ini's super_glow reaches the check's desc (super_glow_r, _g, _b in 0..1).
--   G-S2: none for a skin without Super Sonic files, with "Custom skins can turn Super Sonic" off, the transformation off or a module before skin_file 2 (the skin's own extras:
--         beta 1b2's world); Metal Sonic's and Mecha Sonic's extras exactly feat/cl_skins.lua's (beta 1b2's); S.NoSuper for every kind of character; the transformation's voice
--         clip never for a voiceless custom wearer; the Super Sonic page's lines for a custom wearer; the re-creation where it stands after a change of gsa1_skins_super.
--   lua_host tests/feat_skinsuper_lua_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_skinsuper_lua_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
local cookies = {}
cookie = { GetNumber = function(k, d) return tonumber(cookies[k]) or d end, Set = function(k, v) cookies[k] = v end, GetString = function(k, d) return cookies[k] or d end }
vgui.Create = function() return setmetatable({}, { __index = function() return function() end end }) end
for _, f in ipairs({ "gsa1/feat/sh_skinsmod.lua", "gsa1/feat/cl_skinsmod.lua", "gsa1/feat/sh_skinpics.lua", "gsa1/feat/cl_skinpics.lua" }) do
    M.virtual[f] = "-- (left out by feat_skinsuper_lua_test)"
end

-- two skins of this test's own: one with a Super Sonic body file (its name has "super": the stand-in's report tells it SUPER_BODY), one without
local function model(n) return "SA1MDL\0\3" .. string.rep("\0", n or 24) end
local function ini(t) return table.concat(t, "\r\n") .. "\r\n" end
M.data = {
    ["gsa1/skins/sonic/Gold Rider/skin.ini"] = ini({ "skin_for=sonic", "char_name=Gold Rider", "voice=false", "super_glow=#FFD700" }),
    ["gsa1/skins/sonic/Gold Rider/models/body.sa1mdl"] = model(40),
    ["gsa1/skins/sonic/Gold Rider/models/super_body.sa1mdl"] = model(44),
    ["gsa1/skins/sonic/Plain Rider/skin.ini"] = ini({ "skin_for=sonic", "char_name=Plain Rider" }),
    ["gsa1/skins/sonic/Plain Rider/models/body.sa1mdl"] = model(40),
}

-- THE MODULE'S STAND-IN (libsa1.h's SA1_CREATE_*, SA1_SUPER_*, SA1_SKIN_ANIM_* values) ---------------------------------------------------------------------------------------------------
local G = M.module({ speed = 300, features = { super = 5, frontend = 1, follower = 2, skin_file = 2, skin_pics = 1 } })
G.LIBSA1_VERSION = "0.7.0"
G.BUTTON_ACTION = 2
G.SUPER = { KIND = 8, KIND_SONIC = 0, ORDER_SUPER = 46, ORDER_NORMAL = 47, NO_DRAIN = 0x1, KEEP_AT_ZERO = 0x2, FAITHFUL_REVERT = 0x4, SEA_PLANE = 0x8, CREATE_SUPER = 0x400,
            CREATE_SUPER_CAPABLE = 0x800, CREATE_WATER_FLOOR = 0x1000, CREATE_QUESTION = 0x2000, CREATE_SKIN = 0x4000, STATE_SUPER = 0x8, EQUIPMENT = 0x8000, START_RINGS = 50,
            DRAIN_STEPS = 60, MUSIC_THEME = 86, MUSIC_CHAOS_1 = 22, MUSIC_CHAOS_2 = 23, GENERAL = 0x10, START = 0x20, WATER_WHILE_SUPER = 0x40, START_NORMAL = 0x80,
            SUPOPT_SPEED = 1, SUPOPT_NO_AURA = 2, SUPOPT_VOICE = 3, SUPOPT_SUPER_EFFECTS = 4, SUPOPT_SUPER_ANIMS = 5, SUPOPT_LSD_GOLD = 6, SUPER_EFFECTS_CLONES = 1,
            SUPER_EFFECTS_DUST = 2, SPEED_GAME = 0, SPEED_RUN = 1, SPEED_HALF = 2, SPEED_SONIC = 3, GOPT_IDLE_BY_FORM = 2, GOPT_AURA_ANIM = 3, AURA_DREAMCAST = 0, AURA_CALM = 1,
            AURA_SLOW = 2, VOICE_DEFAULT = 1116, DRAW_SUPER_GOLD = 0x2000, TEXTURE_VARIANT_SUPER_GOLD = 1, WHOOSH_STAGE = 19, WHOOSH_SLOW = 1035, WHOOSH_FAST = 1036,
            ARCHIVE_QUESTION = 62, ARCHIVE_SKIN = 61, COPT_QUESTION_SPIN = 8, COPT_SKIN_ANIM = 9, SKIN_ANIM_FLY = 1, SKIN_ANIM_WALK = 2, SKIN_ANIM_GLOW = 4, SKIN_ANIM_TRAIL = 8,
            SKIN_ANIM_NO_PLANT = 16, SKIN_ANIM_GLOW_GAME = 32, SKIN_ANIM_NO_STITCH = 64, SKIN_ANIM_STITCH_HALF = 128, SKIN_ANIM_QUILLS = 0x100000, SKIN_ANIM_AURA_SHELLS = 0x200000,
            SKIN_ANIM_UPG_SHIFT = 22, SKIN_ANIM_UPG_MASK = 0xC00000, SKIN_ANIM_NO_RIMS = 0x1000000, SKIN_ANIM_PLANT_FLOOR = 0x2000000 }
G.SKIN_FILE = { SUPER = 1 }
G.FOLLOWER = { SKIN = 1 }
G.WRAP_GOLD = 0x10
function G.TextureArchives(kind) return { { name = "SONIC", count = 8 }, { name = "SON_EFF", count = 4 }, { name = "CON_REGULAR", count = 20 }, { name = "SUPERSONIC", count = 6 } } end
local mod = { checks = {}, preloads = {}, loaded = {}, creates = {}, orders = {}, clips = {}, st = {} }
local function report(desc, slot)
    local files, sup = {}, 0
    for _, f in ipairs(desc.files or {}) do
        local role = string.find(f.name, "super", 1, true) and "super_body" or "body"
        if role == "super_body" then sup = 22 end
        files[#files + 1] = { name = f.name, role = role, told = "measure", head_rise = role == "super_body" and 20 or 0, bytes = #f.data, triangles = 200 }
    end
    return { fault = "", reason = "", files = files, parts = 22, triangles = 200, ball_triangles = 60, super_parts = sup, super_triangles = sup > 0 and 3000 or 0,
             super_ball_triangles = 0, slot = slot, archive = slot and (64 + slot) or nil, generation = 1, upgrades_drawn = "none", pictures = {} }
end
function G.SkinCheck(desc)
    mod.checks[#mod.checks + 1] = desc
    return true, report(desc, nil)
end
local nslot = 0
function G.SkinPreload(desc)
    mod.preloads[#mod.preloads + 1] = desc
    if mod.loaded[desc.id] then return true, mod.loaded[desc.id] end
    if not desc.files then return false, { fault = "host", reason = "not loaded" } end
    nslot = nslot + 1
    mod.loaded[desc.id] = report(desc, nslot + 1)
    return true, mod.loaded[desc.id]
end
function G.SetCharOption() return true end
function G.SetVoiceless() return true end
function G.FrontendSkin() return true end
local create = G.Create
function G.Create(kind, pos, yaw, ups, rings, extras)
    local id = create(kind, pos, yaw, ups, rings)
    mod.creates[#mod.creates + 1] = { id = id, kind = kind, extras = extras }
    local cf = type(extras) == "table" and tonumber(extras.create_flags) or 0
    local sf = type(extras) == "table" and tonumber(extras.super_flags) or 0
    mod.st[id] = { capable = bit.band(cf, 0x800) ~= 0, general = bit.band(sf, 0x10) ~= 0, super = bit.band(sf, 0x20) ~= 0, rings = 60, mode = 1, speed = 0, change_step = 0, changes = 0 }
    return id
end
function G.SuperOrder(id, order) mod.orders[#mod.orders + 1] = { id = id, order = order } return true end
function G.SuperState(id, out)
    local s = mod.st[id]
    if not s then return nil end
    out = out or {}
    for k, v in pairs(s) do out[k] = v end
    return out
end
function G.SuperInfo(out)
    out = out or {}
    out.ready, out.playable, out.general, out.forms = true, true, true, true
    return out
end
function G.SuperOption() return true end
function G.SuperGameOption() return true end
function G.SuperVoiceClip(n, id) mod.clips[#mod.clips + 1] = { n = n, id = id } return true end
function G.SuperVoicePreview() return true end

-- THE ADDON, its log recorded from cl_log.lua on ------------------------------------------------------------------------------------------------------------------------------------------------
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
    return r
end
GSA1 = nil
M.included = {}
local okl, errl = pcall(M.load, "autorun/gsa1_autorun.lua")
M.load = real_load
local errs = GSA1 and GSA1.FeatureFileErrors or {}
check(okl and #errs == 0, "the addon's client files load (%s)", tostring(errl or errs[1] or "no error"))
if not okl or #errs > 0 then return done() end
GSA1.LoadModule()
-- the map's collision as loaded (feat_question_test's way): a spawn goes ahead at once
GSA1.World.state, GSA1.World.info = "applied", { min_z = -10000 }
GSA1.worldMap, GSA1.worldInfo = game.GetMap(), { min_z = -10000 }
local function said(pat)
    for _, l in ipairs(logged) do if string.find(l, pat, 1, true) then return l end end
    return nil
end
local K, F, S = GSA1.Skins, GSA1.SkinsFile, GSA1.Super
check(K and F and S and S.Extras and S.SkinExtras and S.NoSuper and K.TurnsSuper and F.SuperWanted and F.Has1c and F.Has1c(),
    "GSA1.Skins, GSA1.SkinsFile and GSA1.Super with S.Extras, S.SkinExtras, S.NoSuper, K.TurnsSuper; the module's skin_file 2")
if not (K and F and S and S.NoSuper and K.TurnsSuper and S.SkinExtras) then return done() end
local function def_of(name)
    for _, c in ipairs(GSA1.CHARACTERS) do if c.name == name then return c end end
    return nil
end
-- a table's keys and values, nested, in one sorted line (two worlds are the same when their lines are)
local function flat(t, pre, out)
    out = out or {}
    for k, v in pairs(t or {}) do
        if type(v) == "table" then flat(v, (pre or "") .. tostring(k) .. ".", out) else out[#out + 1] = (pre or "") .. tostring(k) .. "=" .. tostring(v) end
    end
    if not pre then table.sort(out) return table.concat(out, ";") end
    return out
end

-- the check pass once the disc is ready (feat/cl_skinsfile.lua's job)
for _ = 1, 4 do M.frame() end
local gold, plain = K.SKINS.gold_rider, K.SKINS.plain_rider
check(gold and plain and gold.checked and plain.checked, "both custom skins found and checked (%s, %s)", tostring(gold and gold.checked), tostring(plain and plain.checked))
if not (gold and plain) then return done() end
check(F.SuperBody(gold) == true and F.SuperBody(plain) == false and K.TurnsSuper(gold) == true and K.TurnsSuper(plain) == false and type(gold.super) == "table"
    and gold.super.body == "models/super_body.sa1mdl" and plain.super == false,
    "the check's report: Gold Rider has its own Super Sonic body and turns Super; Plain Rider has none and never does (answer 39)")
local dg, dp
for _, d in ipairs(mod.checks) do
    if d.id == gold.identity then dg = d end
    if d.id == plain.identity then dp = d end
end
check(dg and math.abs((dg.super_glow_r or -1) - 1) < 1e-9 and math.abs((dg.super_glow_g or -1) - 215 / 255) < 1e-9 and dg.super_glow_b == 0 and dp and dp.super_glow_r == nil,
    "answer 52: super_glow=#FFD700 reaches the check's desc as super_glow_r 1, _g 215/255, _b 0; a skin without the key hands none (%s)", dg and tostring(dg.super_glow_g) or "-")
-- answer 52 at the draw: Gold Rider (a super_glow, no glow_color) sends no GLOW_GAME while its colours are on, so libsa1's Super pair takes its super_glow (READ sa1_skin_file.c
-- sk_glow_state: GLOW_GAME holds every pass in the passes' own colours) and its normal form keeps the game's colours by its glow_color of 0; GLOW_GAME again with the colours off or
-- an older module (beta 1b2's value); Plain Rider (no super_glow) keeps beta 1b2's GLOW 4 + GLOW_GAME 32
do
    local a_on, w_on = F.AnimValue(gold), F.SuperGlowWords(gold)
    GetConVar("gsa1_skins_colors"):SetString("0")
    local a_off, w_off = F.AnimValue(gold), F.SuperGlowWords(gold)
    GetConVar("gsa1_skins_colors"):SetString("1")
    G.FEATURES.skin_file = 1
    local a_old = F.AnimValue(gold)
    G.FEATURES.skin_file = 2
    local a_plain = F.AnimValue(plain)
    check(bit.band(a_on, 4) == 4 and bit.band(a_on, 32) == 0 and bit.band(a_off, 36) == 36 and bit.band(a_old, 36) == 36 and bit.band(a_plain, 36) == 36
        and w_on == "its super_glow ffd700" and w_off == "the game's (Options)" and F.SuperGlowWords(plain) == "the Super form's own",
        "answer 52: Gold Rider's render option has the glow (4) and no GLOW_GAME (32) while its colours are on (0x%X, %s), GLOW_GAME with the colours off (0x%X, %s) or an older "
        .. "module (0x%X); Plain Rider's has both (0x%X)", a_on, w_on, a_off, w_off, a_old, a_plain)
end

-- G-S1. THE WORLD OF A CUSTOM SKIN THAT TURNS SUPER -------------------------------------------------------------------------------------------------------------------------------------------
local gf = S.GeneralFlags(S.Options())
local sonic = GSA1.CreateExtras(0, "spawned", nil, def_of("sonic"), nil)
local ex = GSA1.CreateExtras(0, "spawned", nil, def_of("gold_rider"), nil)
check(type(ex) == "table" and ex.create_flags == 0x4800 and ex.super_flags == gf and bit.band(gf, 0x10) ~= 0 and bit.band(ex.super_flags, 0x20) == 0 and ex.start_rings == nil
    and type(sonic) == "table" and ex.super_flags == sonic.super_flags and ex.create_flags == bit.bor(sonic.create_flags, 0x4000)
    and type(ex.skin) == "table" and ex.skin.source == "file" and ex.skin.id == gold.identity,
    "G-S1: Gold Rider's world is G-SA1's own transforming Sonic's (create flags 0x%X, super flags 0x%X = S.GeneralFlags, no START at a spawn) with CREATE_SKIN: 0x%X, and its desc",
    sonic and sonic.create_flags or -1, gf, ex and ex.create_flags or -1)
local exs = GSA1.CreateExtras(0, "re-created", nil, def_of("gold_rider"), { superForm = true })
local exn = GSA1.CreateExtras(0, "re-created", nil, def_of("gold_rider"), { superForm = false })
local exw = GSA1.CreateExtras(0, "switched to", nil, def_of("gold_rider"), nil)
check(exs and exs.super_flags == gf + 0x20 and exs.create_flags == 0x4800 and exn and exn.super_flags == gf and exw and exw.super_flags == gf and exw.create_flags == 0x4800,
    "G-S1: START (0x20) only on a re-creation while Super; a re-creation of a normal one and a switch without it")

-- G-S2. NONE WITHOUT SUPER SONIC FILES, WITH THE ROW OFF, THE TRANSFORMATION OFF OR AN OLDER MODULE; METAL'S AND MECHA'S WORLDS ---------------------------------------------------------------
local exp = GSA1.CreateExtras(0, "spawned", nil, def_of("plain_rider"), nil)
check(exp and exp.create_flags == 0x4000 and exp.super_flags == nil and exp.skin and exp.skin.id == plain.identity and flat(exp) == flat(K.ExtrasFor(plain, gsa1.SUPER)),
    "G-S2: Plain Rider (no Super Sonic files): its own world, CREATE_SKIN only (feat/cl_skins.lua's, beta 1b2's): %s", exp and string.format("0x%X", exp.create_flags) or "nil")
local offs = {}
for _, cfg in ipairs({ { "gsa1_skins_super", "0" }, { "gsa1_super_transform", "0" }, { "skin_file", 1 } }) do
    if cfg[1] == "skin_file" then G.FEATURES.skin_file = cfg[2] else GetConVar(cfg[1]):SetString(cfg[2]) end
    local x = GSA1.CreateExtras(0, "spawned", nil, def_of("gold_rider"), nil)
    offs[#offs + 1] = string.format("%s: 0x%X %s %s", cfg[1], x and x.create_flags or -1, tostring(x and x.super_flags), tostring(K.TurnsSuper(gold)))
    if cfg[1] == "skin_file" then G.FEATURES.skin_file = 2 else GetConVar(cfg[1]):SetString("1") end
end
check(table.concat(offs, "; ") == "gsa1_skins_super: 0x4000 nil false; gsa1_super_transform: 0x4000 nil false; skin_file: 0x4000 nil false",
    "G-S2: \"Custom skins can turn Super Sonic\" off, the transformation off, a module before skin_file 2: the skin's own world (%s)", table.concat(offs, "; "))
local mm = {}
for _, name in ipairs({ "metalsonic", "mechasonic" }) do
    for _, sv in ipairs({ "1", "0" }) do
        GetConVar("gsa1_skins_super"):SetString(sv)
        for _, how in ipairs({ "spawned", "re-created", "switched to" }) do
            local got = GSA1.CreateExtras(0, how, nil, def_of(name), { superForm = true })
            local want = K.ExtrasFor(K.SKINS[name], gsa1.SUPER)
            if not (got and flat(got) == flat(want) and got.super_flags == nil and got.create_flags == 0x4000) then mm[#mm + 1] = name .. " " .. sv .. " " .. how end
        end
    end
end
GetConVar("gsa1_skins_super"):SetString("1")
check(#mm == 0, "G-S2: Metal Sonic's and Mecha Sonic's worlds exactly feat/cl_skins.lua's (beta 1b2's), whatever the row and how they are made (%s)", table.concat(mm, ", "))

-- S.NoSuper: the "?", Metal Sonic, Mecha Sonic and a custom skin made without SA1_CREATE_SUPER_CAPABLE never turn Super; a custom skin made with it does; others as C.noSuper
local nos = { S.NoSuper(nil), S.NoSuper({ kind = 0 }), S.NoSuper({ noSuper = true, question = true }), S.NoSuper({ noSuper = true, skin = K.SKINS.metalsonic }),
              S.NoSuper({ noSuper = true, skin = K.SKINS.mechasonic, extras = { create_flags = 0x4800 } }), S.NoSuper({ noSuper = true, skin = plain, extras = { create_flags = 0x4000 } }),
              S.NoSuper({ noSuper = true, skin = gold, extras = { create_flags = 0x4800 } }), S.NoSuper({ noSuper = true, skin = gold, extras = { create_flags = 0x4000 } }),
              S.NoSuper({ noSuper = true, skin = gold }) }
local nw = {}
for i = 1, 9 do nw[i] = tostring(nos[i]) end
check(table.concat(nw, " ") == "false false true true true true false true true", "S.NoSuper over nil, Sonic, the \"?\", Metal, Mecha (even with the flag), a skin without Super files, a custom skin "
    .. "made with CREATE_SUPER_CAPABLE, made without it, made with no extras: %s", table.concat(nw, " "))

-- THE SPAWN, THE PAGE'S LINES, THE CLIP, THE RE-CREATION ------------------------------------------------------------------------------------------------------------------------------------
mod.creates = {}
GSA1.Spawn("gold_rider")
local C = GSA1.Char
local cr = mod.creates[#mod.creates]
check(C and C.skin == gold and cr and cr.kind == 0 and type(cr.extras) == "table" and cr.extras.create_flags == 0x4800 and cr.extras.super_flags == gf and cr.extras.skin
    and cr.extras.skin.id == gold.identity and C.noSuper == true and S.NoSuper(C) == false,
    "G-S1: the spawn's gsa1.Create gets that world; C.noSuper stays cl_character.lua's, S.NoSuper says it turns Super (%s)", cr and type(cr.extras) == "table" and string.format("0x%X",
    cr.extras.create_flags or -1) or "none")
if not (C and C.skin == gold) then return done() end
check(said(string.format("'s world is Sonic's General Super world (create flags 0x4800, super flags 0x%X): it turns Super with its own Super body", gf)) ~= nil,
    "self-check 4 at the spawn: the General Super world with its own Super body")
local lines = table.concat(S.StatusLines(), "\n")
check(string.find(lines, "Gold Rider turns Super with its own Super Sonic body", 1, true) ~= nil and string.find(lines, "Gold Rider (the General form): normal Sonic, 60 rings", 1, true) ~= nil
    and not string.find(lines, "is Sonic's world with another model", 1, true), "the Super Sonic page's lines for the custom wearer: its own line and the General form's state")
-- the transformation's voice clip: never for a voiceless custom wearer (voice=false, gsa1_skins_voice 1); with gsa1_skins_voice 0 it speaks with Sonic's voice, so the clip plays
mod.clips, mod.orders = {}, {}
local okv = S.OrderForm(C, "super", "a test", { super = false, mode = 8, rings = 60 })
local clips_voiceless, orders1 = #mod.clips, #mod.orders
M.frame(0.2)
M.frame(0.2)
GetConVar("gsa1_skins_voice"):SetString("0")
local okv2 = S.OrderForm(C, "super", "a test", { super = false, mode = 8, rings = 60 })
GetConVar("gsa1_skins_voice"):SetString("1")
check(okv and okv2 and orders1 == 1 and clips_voiceless == 0 and #mod.clips == 1 and mod.orders[1].order == 46 and K.Voiceless(gold) == true,
    "the order goes to the module (46); its voice clip not for a voiceless custom wearer (%d clips), played once it speaks with Sonic's voice (%d)", clips_voiceless, #mod.clips)
-- a change of "Custom skins can turn Super Sonic": the custom wearer made again where it stands, in its new world; START when it was Super
mod.creates = {}
GetConVar("gsa1_skins_super"):SetString("0")
local pend = S.RecreatePending()
S.RecreateThink(SysTime() + 1)
local c_off = mod.creates[#mod.creates]
local C2 = GSA1.Char
check(pend and c_off and type(c_off.extras) == "table" and c_off.extras.create_flags == 0x4000 and c_off.extras.super_flags == nil and C2 and C2.skin == gold and S.NoSuper(C2) == true,
    "gsa1_skins_super 0: the custom wearer made again where it stands, in its own world (CREATE_SKIN only: %s)", c_off and type(c_off.extras) == "table" and
    string.format("0x%X", c_off.extras.create_flags or -1) or "none")
local l2 = table.concat(S.StatusLines(), "\n")
check(string.find(l2, "Gold Rider does not turn Super (Options: Mods)", 1, true) ~= nil, "its page line says why (%s)", string.match(l2, "Gold Rider[^\n]*") or "-")
C2.superForm = true
GetConVar("gsa1_skins_super"):SetString("1")
local pend2 = S.RecreatePending()
S.RecreateThink(SysTime() + 1)
local c_on = mod.creates[#mod.creates]
check(pend2 and c_on and type(c_on.extras) == "table" and c_on.extras.create_flags == 0x4800 and c_on.extras.super_flags == gf + 0x20 and S.NoSuper(GSA1.Char) == false,
    "gsa1_skins_super 1: made again in the General Super world; START because it was Super (0x%X)", c_on and type(c_on.extras) == "table" and (c_on.extras.super_flags or -1) or -1)
-- a custom wearer made while the row was off: the page says it turns Super once made again
GSA1.Char = { kind = 0, title = "Gold Rider", skin = gold, noSuper = true, extras = { create_flags = 0x4000 } }
local l3 = table.concat(S.StatusLines(), "\n")
check(string.find(l3, "Gold Rider turns Super with its own Super Sonic body once it is made again (spawn it again)", 1, true) ~= nil, "a wearer made before the row was on: \"%s\"",
    string.match(l3, "Gold Rider[^\n]*") or "-")
GSA1.Char = C2
-- Plain Rider's and Metal Sonic's lines; Metal is never re-made by the row
GSA1.Spawn("plain_rider")
local l4 = table.concat(S.StatusLines(), "\n")
check(string.find(l4, "Plain Rider does not turn Super: it has no Super Sonic files", 1, true) ~= nil and S.NoSuper(GSA1.Char) == true, "Plain Rider's line (%s)",
    string.match(l4, "Plain Rider[^\n]*") or "-")
GSA1.Spawn("metalsonic")
local l5 = table.concat(S.StatusLines(), "\n")
GetConVar("gsa1_skins_super"):SetString("0")
local pend_metal = S.RecreatePending()
GetConVar("gsa1_skins_super"):SetString("1")
check(string.find(l5, "Metal Sonic is Sonic's world with another model: he does not turn Super", 1, true) ~= nil and not pend_metal and S.NoSuper(GSA1.Char) == true,
    "Metal Sonic: beta 1b2's line, never re-made by the row")
-- the Super Sonic page's help line about custom skins
local helps = {}
local form = setmetatable({}, { __index = function(_, k)
    return function(_, a)
        if k == "ControlHelp" or k == "Help" then helps[#helps + 1] = tostring(a) end
        return setmetatable({}, { __index = function() return function() end end })
    end
end })
local okp = pcall(S.BuildPage, form)
check(okp and string.find(table.concat(helps, "\n"), "A custom skin with its own Super Sonic files turns Super the same way, as its own Super form; one without them never does", 1, true) ~= nil,
    "the Super Sonic page's help line about custom skins")
check(said("beta 1c") == nil, "no \"beta 1c\" word in the log")
return done()