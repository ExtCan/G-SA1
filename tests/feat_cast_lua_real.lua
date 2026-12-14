-- feat_cast_lua_real.lua: run by feat_cast_lua_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open through tests/luajit_base.hpp); never by lua_host with
-- tests/lua_mock.lua. 1.0.0-beta2, lane b2-cast (sadc docs/research/gsa1_100_b2.md M-17; gsa1_100_photo.md 4.3-4.7, 6, 8.2). Globals from the test: HOST = { gdi, bsp, root, tests, addon_lua, module },
-- host_write, host_read, host_load, host_sleep, host_clock, host_flat_floor, Vector, Angle (luajit_base's userdata). Returns checks, fails.
-- THE CAST'S OWN CALL LAYER, loaded from the addon (feat/sh_cast.lua, cl_anims.lua, cl_cast.lua, cl_cast_panel.lua; feat/sh_skins.lua and cl_skins.lua for a skin's create extras, render option and
-- voice), with stand-ins ONLY for the Garry's Mod
-- globals those files touch (ConVars, hooks, files in memory, an entity table, the photo mode table they read), drives the real module: every gsa1 call below is the one the addon's code makes, with the
-- arguments it really passes. Every module call is spied: one answered "bad_argument" (a call shape the real module refuses) fails this test.
-- Section 5 is photo 10's census C14 on the real module: an enemy (a host object) next to a Live member never in its world (the cast's gsa1.ObjWorldMask); a ring (a SET record) next to it said as found.
-- The animation files are MADE UP by tests/feat_cast_mock.lua's builder from photo 6.2's layout and numbers: never a mod's or Meme Maker 2's file. No game text.
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end

check(type(gsa1) == "table" and type(gsa1.Create) == "function", "gsa1 in Garry's Mod's LuaJIT %s: the module %s's own functions", tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION))
local F = gsa1.FEATURES or {}
-- the negative control: beta 1b2's module has no feature "cast" and none of its functions: every one of these fails there
check((tonumber(F.cast) or 0) >= 1, "the module's feature \"cast\" 1 (%s)", tostring(F.cast))
for _, n in ipairs({ "MotionLoad", "MotionInfo", "MotionFits", "MotionFree", "EmoteQueue", "CastDrawTransform", "CastDrawBounds", "SetSilent" }) do
    check(type(gsa1[n]) == "function", "gsa1.%s is the module's function", n)
end
check(type(gsa1.CAST) == "table" and gsa1.CAST.APPEND ~= nil, "gsa1.CAST, with APPEND (%s)", tostring(gsa1.CAST and gsa1.CAST.APPEND))
if not F.cast then return checks, fails end
if (HOST.gdi or "") == "" then
    info("no disc (--gdi / SA1_TEST_GDI): the cast's real path needs a world; nothing more to test")
    return checks, fails
end
gsa1.Init()
local st, smsg = "loading", ""
for _ = 1, 120000 do
    st, smsg = gsa1.InitPoll()
    if st ~= "loading" then break end
    host_sleep(1)
end
if not check(st == "ready", "the disc through gsa1.Init / InitPoll: %s %s", tostring(st), tostring(smsg)) then return checks, fails end
-- the world: the map's collision first (gm_construct, read only, when the install has it: a character needs a loaded world), then a flat floor of this test's own
local map = (HOST.bsp or "") ~= "" and host_read(HOST.bsp) or nil
if map then
    local wok, wmsg = gsa1.WorldLoadData(map, "gm_construct")
    info("the world: gm_construct %s %s", tostring(wok), tostring(wmsg or ""))
end
map = nil
local fok, ferr = host_flat_floor()
check(fok == true, "a flat floor for the worlds (%s)", tostring(ferr))
check(gsa1.CAST.MOTION == true, "gsa1.CAST.MOTION: this module's libsa1 reads animation files (%s)", tostring(gsa1.CAST.MOTION))

-- ---- the spy: every module call the cast's layer makes, and what came back --------------------------------------------------------------------------------------------------------------------------------
local CALLS, BAD = {}, {}
local ARGS = {}     -- the skin calls' arguments and answers (C-skins on the real module: gsa1.SetCharOption, gsa1.SetVoiceless)
local SPY_ON = false
for k, fn in pairs(gsa1) do
    if type(fn) == "function" then
        gsa1[k] = function(...)
            local r = { fn(...) }
            if SPY_ON then
                CALLS[k] = (CALLS[k] or 0) + 1
                if k == "SetCharOption" or k == "SetVoiceless" or k == "ObjWorldMask" then ARGS[#ARGS + 1] = { k = k, a = { ... }, r = r } end
                -- a call SHAPE the module refuses: its usage line ("EmoteQueue(id, steps ...") or a step it cannot read ("step 2: ..."); a file's own refusal (libsa1's sentence for a hostile file) is not one
                local msg = tostring(r[2])
                if (r[1] == nil or r[1] == false) and r[3] == "bad_argument" and (string.find(msg, "^" .. k .. "%(") or string.find(msg, "^step %d")) then BAD[#BAD + 1] = k .. ": " .. msg end
            end
            return unpack(r, 1, table.maxn(r))
        end
    end
end

-- ---- Vector and Angle: luajit_base's userdata (x / y / z, p / y / r) get the few methods the addon's code calls ------------------------------------------------------------------------------------------
local V0, A0 = Vector, Angle
local vmt, amt = debug.getmetatable(V0(0, 0, 0)), debug.getmetatable(A0(0, 0, 0))
local VM, AM = {}, {}
function VM.Set(s, v) s.x, s.y, s.z = v.x, v.y, v.z end
function VM.SetUnpacked(s, x, y, z) s.x, s.y, s.z = x, y, z end
function VM.Add(s, v) s.x, s.y, s.z = s.x + v.x, s.y + v.y, s.z + v.z end
function VM.Sub(s, v) s.x, s.y, s.z = s.x - v.x, s.y - v.y, s.z - v.z end
function VM.Mul(s, k) s.x, s.y, s.z = s.x * k, s.y * k, s.z * k end
function VM.Length(s) return math.sqrt(s.x * s.x + s.y * s.y + s.z * s.z) end
function VM.Distance(s, v) local dx, dy, dz = s.x - v.x, s.y - v.y, s.z - v.z return math.sqrt(dx * dx + dy * dy + dz * dz) end
function VM.Unpack(s) return s.x, s.y, s.z end
function AM.Forward(s)
    local p, y = math.rad(s.p), math.rad(s.y)
    return V0(math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), -math.sin(p))
end
local function with_methods(mt, methods)
    local idx = mt.__index
    mt.__index = function(t, k)
        local f = methods[k]
        if f then return f end
        if type(idx) == "function" then return idx(t, k) end
        return idx and idx[k]
    end
end
with_methods(vmt, VM)
with_methods(amt, AM)
vmt.__add = function(a, b) return V0(a.x + b.x, a.y + b.y, a.z + b.z) end
vmt.__sub = function(a, b) return V0(a.x - b.x, a.y - b.y, a.z - b.z) end
vmt.__mul = function(a, b)
    if type(a) == "number" then return V0(b.x * a, b.y * a, b.z * a) end
    return V0(a.x * b, a.y * b, a.z * b)
end
Vector = function(a, b, c)
    if type(a) == "userdata" or type(a) == "table" then return V0(a.x, a.y, a.z) end
    return V0(a or 0, b or 0, c or 0)
end
Angle = function(p, y, r)
    if type(p) == "userdata" or type(p) == "table" then return A0(p.p, p.y, p.r) end
    return A0(p or 0, y or 0, r or 0)
end

-- ---- the Garry's Mod globals the cast's files touch (stand-ins) -------------------------------------------------------------------------------------------------------------------------------------------
-- the clock: the frames below step it by 1/60 s (a frame's time), the real clock adds what the calls themselves take (so "made in <ms> ms" is a real number)
local NOW, CLK0 = 100, host_clock()
SysTime = function() return NOW + (host_clock() - CLK0) end
-- Garry's Mod's own math extensions the files call
math.Clamp = math.Clamp or function(v, lo, hi) if v < lo then return lo end if v > hi then return hi end return v end
RealTime, CurTime = SysTime, SysTime
local FRAME = 0
FrameNumber = function() return FRAME end
CLIENT, SERVER = true, false
MASK_SOLID_BRUSHONLY = 16395
local HOOKS = {}
hook = {
    Add = function(ev, name, fn) HOOKS[ev] = HOOKS[ev] or {} HOOKS[ev][name] = fn end,
    Remove = function(ev, name) if HOOKS[ev] then HOOKS[ev][name] = nil end end,
    Run = function(ev, ...)
        for _, fn in pairs(HOOKS[ev] or {}) do
            local r = fn(...)
            if r ~= nil then return r end
        end
    end,
}
cvars = { AddChangeCallback = function() end }
local CMDS = {}
concommand = { Add = function(name, fn) CMDS[name] = fn end }
local CONVARS = {}
local CV = {}
CV.__index = CV
function CV:GetString() return self.v end
function CV:GetFloat() return tonumber(self.v) or 0 end
function CV:GetInt() return math.floor(tonumber(self.v) or 0) end
function CV:GetBool() return (tonumber(self.v) or 0) ~= 0 end
function CV:SetString(s) self.v = tostring(s) end
local function convar(name, default) local c = setmetatable({ name = name, v = tostring(default) }, CV) CONVARS[name] = c return c end
GetConVar = function(name) return CONVARS[name] end
RunConsoleCommand = function(name, v) if CONVARS[name] then CONVARS[name]:SetString(v) end end
function IsValid(x) return x ~= nil and x ~= false and not (type(x) == "table" and x.removed) end
ents = { CreateClientside = function(cls)
    local e = { cls = cls }
    function e:Spawn() end
    function e:SetPos(p) self.pos = p end
    function e:Remove() self.removed = true end
    function e:SetRenderBounds(a, b) self.bounds = { a, b } end
    return e
end }
local PLY = { EyePos = function() return V0(0, -200, 70) end, EyeAngles = function() return A0(10, 90, 0) end, IsTyping = function() return false end, Alive = function() return true end }
LocalPlayer = function() return PLY end
util = {
    TraceLine = function(t) return { Hit = false, HitPos = t.endpos, Fraction = 1 } end,
    TraceHull = function(t) return { Hit = false, HitPos = t.endpos } end,
}
input = { IsButtonDown = function() return false end, LookupBinding = function() return nil end, GetKeyCode = function() return 0 end }
vgui = { CursorVisible = function() return false end, Create = function() return nil end }
gui = { IsConsoleVisible = function() return false end, IsGameUIVisible = function() return false end }
timer = { Simple = function() end }
ScrW, ScrH = function() return 1920 end, function() return 1080 end
-- the session log: every line the layer writes, read back for its self-check lines
local LOG = {}
local function log_line(kind, fmt, ...)
    local okf, s = pcall(string.format, fmt, ...)
    LOG[#LOG + 1] = tostring(kind) .. ": " .. (okf and s or tostring(fmt))
end
local function log_has(pat) for _, l in ipairs(LOG) do if string.find(l, pat) then return l end end return nil end
-- the animation folders in memory: gsa1/anims/<folder>/<name> = bytes (file.Find, Size, Time, Read, CreateDir as the DATA path answers them)
local DATA = {}
file = {
    Find = function(pattern, where)
        local dir, pat = string.match(pattern, "^(.*)/([^/]*)$")
        local lp = "^" .. string.gsub(string.gsub(pat, "%.", "%%."), "%*", ".*") .. "$"
        local out = {}
        for p in pairs(DATA) do
            local d, n = string.match(p, "^(.*)/([^/]*)$")
            if d == dir and string.find(n, lp) then out[#out + 1] = n end
        end
        table.sort(out)
        return out, {}
    end,
    Size = function(p) return DATA[p] and #DATA[p] or -1 end,
    Time = function(p) return DATA[p] and 1000 or 0 end,
    Read = function(p) return DATA[p] end,
    CreateDir = function() end,
}

-- the GSA1 table the files read: the characters (names and kinds), the settings, photo mode's table (on, its camera), your character
GSA1 = {
    CHARACTERS = {
        { kind = 0, name = "sonic", title = "Sonic" }, { kind = 2, name = "tails", title = "Tails" }, { kind = 3, name = "knuckles", title = "Knuckles" }, { kind = 5, name = "amy", title = "Amy" },
        { kind = 6, name = "gamma", title = "E-102 Gamma" }, { kind = 7, name = "big", title = "Big" }, { kind = 1, name = "eggman", title = "Dr. Eggman" }, { kind = 4, name = "tikal", title = "Tikal" },
        { kind = 8, name = "supersonic", title = "Super Sonic (Vs. Perfect Chaos)" },
    },
    CONVARS = {},
    cv = { interp = convar("gsa1_interpolate", 1), stick_raw = convar("gsa1_stick_raw", 0) },
    mod = true,
    EV = { SOUND = 1, DEATH = 6, RESTART = 7, FAULT = 13 },
}
GSA1.ConVar = function(name, default) local c = convar(name, default) GSA1.CONVARS[name] = { cv = c, default = tostring(default) } return c end
GSA1.ListedCharacters = function() return GSA1.CHARACTERS end
GSA1.HasFeature = function(n, v) local x = tonumber(F[n]) return x ~= nil and x >= (tonumber(v) or 1) end
GSA1.Log = log_line
GSA1.Chat = function(fmt, ...) log_line("chat", fmt, ...) end
GSA1.EnsureReady = function() return true end
GSA1.UpgradeNames = function() return {} end
GSA1.DispatchEvent = function(C, e, now) if GSA1.CastEvent then GSA1.CastEvent(e, now) end end
local P = { state = "on", released = {}, stepOnce = {}, cv = { key = convar("gsa1_photo_key", 21) },
            cam = { started = true, pos = V0(0, -300, 80), ang = A0(10, 90, 0), viewPos = V0(), viewAng = A0(), fov = 75, fov0 = 75 } }
function P.Release(C, on) P.released[C] = on and true or nil end
function P.StepOnce(C, dt) P.stepOnce[C] = dt end
function P.KeyRefused() return nil end
GSA1.Photo = P

-- ---- the addon's own files ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- (feat/cl_skins.lua too: a skin's create extras through its own GSA1.CreateExtras seam, and the render step's option and the voice through its K.ApplyAnim / K.ApplyVoice, the calls a follower of the
-- same skin gets, cl_follower.lua:545-546)
for _, f in ipairs({ "sh_skins.lua", "cl_skins.lua", "sh_cast.lua", "cl_anims.lua", "cl_cast.lua", "cl_cast_panel.lua" }) do
    local chunk, lerr = host_load(host_read(HOST.addon_lua .. "/gsa1/feat/" .. f) or "", f)
    local ok, rerr = false, lerr
    if chunk then ok, rerr = pcall(chunk) end
    check(ok, "the addon's feat/%s loads in this LuaJIT with the stand-ins (%s)", f, tostring(rerr or ""))
end
local Ca, A, K = GSA1.Cast, GSA1.Anims, GSA1.Skins
if not (Ca and Ca.Make and A and A.Scan) then return checks, fails end
check(type(GSA1.CreateExtras) == "function" and K and type(K.ApplyAnim) == "function" and type(K.ApplyVoice) == "function", "a skin's create extras are feat/cl_skins.lua's own seam (GSA1.CreateExtras), its option and voice K.ApplyAnim / K.ApplyVoice")
check(Ca.HaveModule() == true and A.WhyNot() == nil, "the layer sees the module's cast (Ca.HaveModule %s; animation files: %s)", tostring(Ca.HaveModule()), tostring(A.WhyNot() or "read"))

-- your character (made as cl_character.lua makes it: the same call)
local yid, yerr = gsa1.Create(0, V0(0, 0, 10), 0, {}, nil, nil)
check(yid ~= nil, "your Sonic (%s)", tostring(yerr))
if not yid then return checks, fails end
GSA1.Char = { id = yid, kind = 0, name = "sonic", title = "Sonic", def = GSA1.CHARACTERS[1], info = gsa1.CharacterInfo and gsa1.CharacterInfo(0) or {}, state = {}, drawPos = V0(0, 0, 10), batches = { count = 0 } }

SPY_ON = true
-- 1. a member through the cast's own create path ---------------------------------------------------------------------------------------------------------------------------------------------------------------------
local ok, T = Ca.Add("tails")
check(ok and type(T) == "table" and type(T.id) == "number" and T.kind == 2, "a Tails member through Ca.Add (the cast's gsa1.Create, Render, Batches; %s)", tostring(ok and T.slot or T))
if not ok then return checks, fails end
check((T.batches.count or 0) > 0, "its first render's batches (%d)", T.batches.count or 0)
local line = log_has("^cast: self%-check: member 2 Tails made in [%d%.]+ ms, (%d+) batches; skin option none %(no skin%)$")
check(line ~= nil and tonumber(string.match(line, ", (%d+) batches")) == T.batches.count, "the self-check line, filled at run time: %s", tostring(line or log_has("self%-check: member")))
-- Live: ticked by the cast's own tick (a still pad, its own view as the world's camera), no fault
local function run(frames)
    for _ = 1, frames do
        NOW, FRAME = NOW + 1 / 60, FRAME + 1
        P.CastThink(NOW, 1 / 60)
        P.CastTick(NOW)
    end
end
local id0 = T.id
run(60)
check(Ca.members[2] == T and T.id == id0 and (CALLS.Tick or 0) >= 55 and T.state.x ~= nil, "60 frames Live: %d real ticks, no fault, the state read (x %.1f)", CALLS.Tick or 0, T.state.x or 0)
-- skin members (C-skins on the real module): Metal Sonic and Mecha Sonic through the same path, their create extras from the addon's cl_skins.lua seam; the render step's option and the voice are the ones a
-- follower of the same skin gets (K.ApplyAnim / K.ApplyVoice with K.AnimValue / K.Voiceless of the skin), taken by libsa1; the self-check line says what libsa1 took
local function skin_member(name)
    local okm, Mm = Ca.Add(name)
    check(okm and Mm and Mm.skin ~= nil and (Mm.batches.count or 0) > 0, "a %s member through the same path with the skin's extras (%s)", name, tostring(okm and Mm.slot or Mm))
    if not okm then return end
    local want, mute = K.AnimValue(Mm.skin), K.Voiceless(Mm.skin)
    local so, sv
    for _, c in ipairs(ARGS) do
        if c.a[1] == Mm.id then
            if c.k == "SetCharOption" then so = c elseif c.k == "SetVoiceless" then sv = c end
        end
    end
    check(so ~= nil and so.a[2] == gsa1.SUPER.COPT_SKIN_ANIM and so.a[3] == want and so.r[1] == true and Mm.skinAnimOk == true,
        "C-skins: %s's render option %s (a follower's K.AnimValue of the skin) by gsa1.SetCharOption, taken by libsa1 (%s)", Mm.title, tostring(want), tostring(so and (so.r[1] or so.r[2])))
    check(sv ~= nil and sv.a[2] == mute and sv.r[1] == true, "C-skins: %s's voice as a follower's (voiceless %s) by gsa1.SetVoiceless, taken (%s)", Mm.title, tostring(mute), tostring(sv and (sv.r[1] or sv.r[2])))
    local ml
    for i = #LOG, 1, -1 do      -- the newest such line (a removed member's number is taken again by the next)
        if string.find(LOG[i], "^cast: self%-check: member " .. Mm.slot .. " .- made in [%d%.]+ ms, %d+ batches; skin option ") then ml = LOG[i] break end
    end
    check(ml ~= nil and string.find(ml, string.format(", %d batches; skin option %s taken by libsa1", Mm.batches.count or -1, tostring(want)), 1, true) ~= nil,
        "the self-check line of a skin member, filled at run time: %s", tostring(ml))
    Ca.Remove(Mm, "test")
end
skin_member("metalsonic")
skin_member("mechasonic")

-- 2. a made-up .saanim through cl_anims.lua into MotionLoad / MotionInfo / MotionFits --------------------------------------------------------------------------------------------------------------------------------
local CM = host_load(host_read(HOST.tests .. "/feat_cast_mock.lua") or "", "feat_cast_mock.lua")()
DATA["gsa1/anims/tails/made up wave.saanim"] = CM.saanim({ parts = 68, frames = 40, type = 3, desc = "made up from numbers" })
DATA["gsa1/anims/tails/spin seven.saanim"] = CM.saanim({ parts = 68, frames = 30, type = 7 })
DATA["gsa1/anims/tails/sonic body.saanim"] = CM.saanim({ parts = 73, frames = 30 })
DATA["gsa1/anims/tails/newer.saanim"] = CM.saanim({ parts = 68, version = 3 })
local Fo = A.Scan("tails")
local w, s7, sb, nv = Fo.files["made up wave.saanim"], Fo.files["spin seven.saanim"], Fo.files["sonic body.saanim"], Fo.files["newer.saanim"]
check(w and type(w.id) == "number" and w.parts == 68 and w.frames == 40 and w.desc == "made up from numbers" and w.fits[2] ~= nil and (w.fits[2] == "ok" or w.fits[2] == "warn"),
    "a made-up 68-part file: loaded by the real parser, 40 frames, its description, fits Tails (%s)", tostring(w and (w.why or w.fits[2])))
check((CALLS.MotionLoad or 0) >= 4 and (CALLS.MotionInfo or 0) >= 2 and (CALLS.MotionFits or 0) >= 2, "cl_anims.lua's calls reached the module: MotionLoad %d, MotionInfo %d, MotionFits %d", CALLS.MotionLoad or 0, CALLS.MotionInfo or 0, CALLS.MotionFits or 0)
check(s7 and s7.id ~= nil and s7.info and tonumber(s7.info.type) == 7, "a type-7 file loads (%s)", tostring(s7 and (s7.why or s7.info.type)))
check(sb and sb.id ~= nil and sb.why ~= nil, "a 73-part file in Tails' folder: loaded, refused for Tails by MotionFits (%s)", tostring(sb and sb.why))
check(nv and nv.id == nil and type(nv.why) == "string" and string.find(nv.why, "version", 1, true) ~= nil, "a version-3 file: refused by libsa1's parser with its sentence (%s)", tostring(nv and nv.why))
local wseconds = A.Seconds(w)
check(math.abs(wseconds - 40 / 60) < 1e-6, "its length at 60 frames a second: %.3f s", wseconds)

-- 3. a three-step queue through the cast's own gsa1.EmoteQueue call ------------------------------------------------------------------------------------------------------------------------------------------------------
local src = Ca.Sources(T)
check(#src.gameplay >= 2 and #src.files >= 2, "the Animation Player's sources from the real catalogue (gsa1.EmoteList: %d gameplay, %d cutscene groups) and the files (%d)", #src.gameplay, #src.cutscene, #src.files)
local fstep
for _, s in ipairs(src.files) do if s.name == "made up wave.saanim" then fstep = s end end
local list = { Ca.CopyStep(src.gameplay[1]), Ca.CopyStep(src.gameplay[2]), Ca.CopyStep(fstep) }
list[1].play, list[2].play, list[3].play = "loop", "hold", "loop"        -- (the layer's rule: only the last may loop or hold; the first two go as "once")
list[3].speed = 1.5
Ca.SetList(T, list)
Ca.SetState(T, "held")
local q0 = CALLS.EmoteQueue or 0
local pok, perr = Ca.Play(T)
check(pok == true and (CALLS.EmoteQueue or 0) == q0 + 1 and T.playing == true and T.castState == "live", "L: the three-step list through the cast's gsa1.EmoteQueue, taken by the module (%s)", tostring(perr))
run(300)
check(Ca.members[2] == T and T.id == id0, "300 frames of it, no fault (the member is the same world)")
-- the appended loop of the whole list (gsa1.CAST.APPEND) on the real module
-- (a list that ends: its last step once; the whole list again before its end)
T.list[3].play = "once"
T.listSeconds = Ca.ListSeconds(T.list, 60)
T.playing, T.castState = true, "live"
T.loopAll = true
T.playT = (T.listSeconds or 1) - 0.2
local q1 = CALLS.EmoteQueue or 0
run(2)
check((CALLS.EmoteQueue or 0) == q1 + 1 and T.loopAll == true, "Loop the whole list: the list again behind the running one (gsa1.CAST.APPEND), taken")
T.loopAll = false
-- a file on your character (the wheel's "file" body: W.FileBody.Play as the wheel calls it, with the wheel's flags and rate)
DATA["gsa1/anims/sonic/made up bow.saanim"] = CM.saanim({ parts = 73, frames = 50 })
A.Scan("sonic")
local fe = A.FileBody.Resolve("sonic", "made up bow.saanim", "sonic")
local wok, werr = false, "no entry"
if fe then wok, werr = A.FileBody.Play(GSA1.Char, fe, (gsa1.EMOTE and gsa1.EMOTE.LOOP) or 0, 1, {}) end
check(fe ~= nil and wok == true, "a wheel slot's file on your Sonic: W.FileBody.Play, gsa1.EmoteQueue with the wheel's LOOP flag as the step's loop (%s)", tostring(werr))

-- 4. Free Move: gsa1.CastDrawTransform and the self-check through a real PrepareView and gsa1.CastDrawBounds ----------------------------------------------------------------------------------------------------------------
Ca.SetState(T, "held")
Ca.FreeMove(T, true)
local tok, terr = Ca.SetTransform(T, { x = 30, y = -12, z = 8, yaw = 45, scale = 1.5 })
check(tok == true, "Free Move: the cast's gsa1.CastDrawTransform taken (%s)", tostring(terr))
local eye, right, up = V0(T.drawPos.x, T.drawPos.y - 200, T.drawPos.z + 60), V0(1, 0, 0), V0(0, 0, 1)
local pv = gsa1.PrepareView(T.id, eye, right, up, false, false, 1, true, 75, 1920, 1080, nil)
check(pv ~= nil and pv ~= false, "a real gsa1.PrepareView of the moved member (%s)", tostring(pv))
run(1)
local tl = log_has("^cast: self%-check: transform on (%d+) vertices")
local k = tl and tonumber(string.match(tl, "transform on (%d+) vertices")) or 0
check(k > 0, "the self-check line from the module's own count (gsa1.CastDrawBounds): %s", tostring(tl))
local v, x0, y0, z0, x1, y1, z1 = gsa1.CastDrawBounds(T.id)
local cx, cy = ((x0 or 0) + (x1 or 0)) / 2, ((y0 or 0) + (y1 or 0)) / 2
check(v and v == k and math.abs(cx - (T.drawPos.x + 30)) < 40 and math.abs(cy - (T.drawPos.y - 12)) < 40, "the drawing's box sits at the moved place (centre %.0f %.0f, the game's root %.0f %.0f)", cx, cy, T.drawPos.x, T.drawPos.y)
local cok = Ca.PutBack(T)
check(cok == true and gsa1.CastDrawBounds(T.id) == nil, "Put it back on its game: cleared (no bounds while no transform)")
Ca.FreeMove(T, false)

-- 5. the census on the real module (photo 10 C14; gsa1_100_photo.md 3 said "a cast world is not registered", UNVERIFIED then). Host objects: libsa1 mirrors the interaction layer's objects into every
-- ticking world and a mask of 0 is EVERY kind, so the cast's create path gives the member's world the rarest kind's bit only (gsa1.ObjWorldMask, BALLOON, as the secret's followers): an enemy next to a
-- Live member is not in its world (checked; with the mask put back to 0 for a moment it is: the contrast, an info line). The map's G-SA1 objects (SET records): "every character world of this client
-- runs them" (bind_objects.cpp's SetAdd), a member's too, with no per-world switch in this libsa1: an info line (MEASURED), never drawn for a member (C.follower) and never reported (cl_objects.lua takes
-- your world's events only: the mock census C14 in tests/feat_cast_test.lua). The test's own calls (SetAdd, ObjAdd, the contrast) are outside the spy.
local function mask_call(id)
    for i = #ARGS, 1, -1 do
        local c = ARGS[i]
        if c.k == "ObjWorldMask" and c.a[1] == id then return c end
    end
end
do
    local O, I, p = gsa1.OBJECTS, gsa1.INTERACT, T.drawPos
    local mc = mask_call(T.id)
    local want = type(I) == "table" and I.BALLOON and bit.lshift(1, I.BALLOON) or nil
    check(want ~= nil and mc ~= nil and mc.a[2] == want and mc.r[1] == true, "the cast's create path narrows the member's host objects: gsa1.ObjWorldMask(%s, %s) taken (%s)", tostring(T.id), tostring(mc and mc.a[2]),
        tostring(mc and (mc.r[1] or mc.r[2])))
    SPY_ON = false
    local sid, serr, hid, herr
    if type(O) == "table" and gsa1.SetAdd and p then sid, serr = gsa1.SetAdd(O.RING, V0(p.x + 120, p.y, p.z + 20), A0(0, 0, 0), 0, 0, 0, 1) end
    if type(I) == "table" and gsa1.ObjAdd and p then hid, herr = gsa1.ObjAdd(4000, I.ENEMY, 0, p.x - 120, p.y, p.z + 30, 0, -1, -1, 0, 1, I.SPHERE, 0, 0, 0, 30, 0, 0, 0, 0) end
    Ca.SetState(T, "live")
    run(30)
    local oi = gsa1.ObjInfo(T.id)
    check(hid ~= nil and oi and oi.registered == 1 and oi.proxies == 0, "no host objects in a member's world: an enemy 120 HU from a Live member (gsa1.ObjAdd %s), %s proxies there after 30 frames",
        tostring(hid or herr), tostring(oi and oi.proxies))
    if hid and want then
        local mok, merr = gsa1.ObjWorldMask(T.id, 0)
        run(4)
        local oi0 = gsa1.ObjInfo(T.id)
        info("census contrast: with the mask 0 (every kind: a world without the call) %s, %s proxies in the member's world", tostring(mok or merr), tostring(oi0 and oi0.proxies))
        gsa1.ObjWorldMask(T.id, want)
        run(4)
    end
    local n = sid and gsa1.SetLive(T.id, {}) or nil
    info("census: a ring 120 HU from a Live member (gsa1.SetAdd %s): the member's world runs %s of this client's G-SA1 objects (gsa1.SetLive; libsa1 has no per-world switch for a world that is not a follower's)",
        tostring(sid or serr), tostring(n))
    if sid then gsa1.SetRemove(sid) end
    if hid then gsa1.ObjRemove(4000) end
    Ca.SetState(T, "held")
    SPY_ON = true
end

-- 6. the sounds switch, the end ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
check((CALLS.SetSilent or 0) >= 1, "the cast's sounds switch reached the module (gsa1.SetSilent %d)", CALLS.SetSilent or 0)
local tid = T.id
Ca.Clear("the test's end")
check(Ca.Count() == 0 and gsa1.GetState(tid, {}) == nil, "Clear the cast: its worlds destroyed")
DATA["gsa1/anims/tails/made up wave.saanim"] = nil
local fr0 = CALLS.MotionFree or 0
A.Scan("tails")
check((CALLS.MotionFree or 0) == fr0 + 1, "a file gone: its animation freed by the module (gsa1.MotionFree)")
SPY_ON = false
check(#BAD == 0, "no module call of the cast's layer was refused as a bad argument (%s)", table.concat(BAD, " | "))
gsa1.Destroy(yid)
return checks, fails
