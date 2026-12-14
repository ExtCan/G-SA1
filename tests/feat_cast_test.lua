-- feat_cast_test.lua - 1.0.0-beta2: photo mode's cast (sadc docs/research/gsa1_100_photo.md 3, 4.1-4.10, 7.0, 10 C1-C14; gsa1_100_b2.md 4.2 b2-cast, 8.1): feat/sh_cast.lua, cl_cast.lua, cl_cast_panel.lua and their
-- seams in feat/cl_photo.lua and cl_character.lua, in Garry's Mod's own LuaJIT, the client through the autorun against tests/lua_mock.lua, the module a spy plus track P's mock (tests/feat_cast_mock.lua).
--   lua_host tests/feat_cast_test.lua <tests dir> <addon/lua dir>
-- FAILS on beta 1b2 (<addon/lua dir> = build/release_1.0.0-beta1b2/addon/lua): GSA1.Cast does not exist (and GSA1.InputFromCmd, GSA1.PhotoHolds).
-- G: the golden input test (GSA1.InputFromCmd moved out of the CreateMove hook unchanged: recorded commands through beta 1b2's mapping and the new one, the game's input compared byte for byte);
-- S: the seams of photo 7.0; C1-C14 photo 10's; CS: C-skins (gsa1_100_b2.md 8.1). The real module: tests/feat_cast_lua_binding_test.cpp with tests/feat_cast_lua_real.lua.
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_cast_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
IN_SPEED, IN_FORWARD = IN_SPEED or 131072, IN_FORWARD or 8
local band, bor = bit.band, bit.bor

-- input --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local KEYS, BINDS, cursor = {}, {}, false
input = {
    IsButtonDown = function(c) return KEYS[c] == true end, IsKeyDown = function(c) return KEYS[c] == true end, IsMouseDown = function(c) return KEYS[c] == true end,
    LookupBinding = function(b) return BINDS[b] end, GetKeyCode = function(n) return tonumber(n) end, GetKeyName = function(c) return "key" .. tostring(c) end,
    LookupKeyBinding = function(c) for b, k in pairs(BINDS) do if tonumber(k) == c then return b end end end,
}
for i = 0, 9 do BINDS["slot" .. i] = tostring(i == 0 and 1 or i + 1) end      -- (the owner's 1-9 and 0: KEY_1 = 2 .. KEY_9 = 10, KEY_0 = 1)
vgui.CursorVisible = function() return cursor end
gui.IsConsoleVisible = function() return false end
M.player.IsTyping = function() return false end
surface.SetFont = surface.SetFont or function() end
surface.GetTextSize = surface.GetTextSize or function(s) return 15 * #s, 32 end
surface.DrawOutlinedRect = surface.DrawOutlinedRect or function() end

-- the module: followers (feat_photo_test.lua's model), skins, the cast ------------------------------------------------------------------------------------------------------------------------------------
local BATCHES = { { 0, 0, 0x20, 1, 0, 3, 0, 500, 1 }, { 0, 1, 0x20, 1, 0, 3, 0, 300, 1 }, { 0, 2, 0x860, 1, 0, 3, 0, 4, 1 } }
local G = M.module({ features = { follower = 2, board = 1, emote = 3, preview = 2, render = 1, interact = 1, super = 2 }, host_camera = true, batches = function() return BATCHES end })
local CM = host_load(host_read(tests .. "/feat_cast_mock.lua"), "feat_cast_mock.lua")()
CM.install(M, G, { others = true })
local FM = { chars = {}, order = {} }
function G.FollowerKinds(out) out = out or {} for _, k in ipairs({ 0, 2, 3, 5, 6, 7 }) do out[k] = true end return out end
local create0, destroy0 = G.Create, G.Destroy
G.creates = {}
function G.Create(kind, pos, yaw, ups, rings, extras)
    local id = create0(kind, pos, yaw, ups, rings)
    G.creates[#G.creates + 1] = { id = id, kind = kind, pos = Vector(pos), yaw = yaw, ups = ups, extras = extras }
    return id
end
function G.FollowerCreate(kind, pos, yaw, leader, opts)
    local id = create0(kind, pos, yaw, nil, nil)
    FM.chars[id] = { id = id, kind = kind, opts = opts }
    FM.order[#FM.order + 1] = id
    return id
end
function G.Destroy(id)
    if FM.chars[id] then
        FM.chars[id] = nil
        for i, v in ipairs(FM.order) do if v == id then table.remove(FM.order, i) break end end
    end
    return destroy0(id)
end
for _, n in ipairs({ "FollowerLeader", "FollowerFeed", "FollowerHostFlags", "FollowerHold", "FollowerRespawn", "FollowerStand", "FollowerSpeed" }) do G[n] = function() return true end end
function G.FollowerDraw() return true end
function G.FollowerInfo(id, out) out = out or {} out.leader, out.mode, out.held = nil, 0, false return out end
function G.FollowerThreads(n) return n == 0 and 3 or n end
function G.FollowersStats(out) out = out or {} out.followers, out.workers, out.ms_tick, out.ms_render, out.ms_join, out.frames = #FM.order, 3, 1, 1, 0.1, 60 return out end
G.FOLLOWER = { MAX = 112, MAX_CHARACTERS = 128, OBJECTS_NONE = 0, OBJECTS_OWN = 1, DRAW_FULL = 1, DRAW_FAR = 2, DRAW_NONE = 3, RATE_MIN = 5, RATE_MAX = 30, RATE_DEFAULT = 15, POOL_MAX = 16, LIB_PARALLEL = false,
               SPEED_MAX = 8, SKIN = true, MODE = { PLACE = 0, RESPAWN = 2, NORMAL = 4, TAKEOVER = 5, PARKED = 6 } }
function G.FollowersTick(dt, yaw, co, ct, out)
    local n = 0
    for _, id in ipairs(FM.order) do
        n = n + 1
        local r = out[n] or {}
        out[n] = r
        local c = M.mchars[id]
        r.id, r.pairs, r.ok, r.rendered, r.restructured, r.x, r.y, r.z, r.yaw, r.interpolated, r.alpha, r.tris = id, 0, true, true, false, c.pos.x, c.pos.y, c.pos.z, 0, true, 0.5, 800
    end
    out.count, out.workers, out.ms, out.ms_join = n, 3, 1, 0.1
    return out
end
G.SUPER = { CREATE_SKIN = 0x10, COPT_SKIN_ANIM = 9, SKIN_ANIM_FLY = 1, SKIN_ANIM_WALK = 2, SKIN_ANIM_GLOW = 4, SKIN_ANIM_TRAIL = 8, ORDER_SUPER = 1, ORDER_NORMAL = 2 }
G.opts = {}
function G.SetCharOption(id, opt, v) G.opts[id] = G.opts[id] or {} G.opts[id][opt] = v return true end
G.voiceless = {}
function G.SetVoiceless(id, on) G.voiceless[id] = on return true end
function G.SetGameOption() return true end
G.masks = {}
function G.ObjWorldMask(id, mask) G.masks[id] = mask return true end      -- (which host objects a world mirrors: C14)
function G.StateEx(id, out) out = out or {} out.rings, out.lives, out.mode, out.hurt_steps, out.held, out.held_object = 0, 4, 2, -1, 0, 0 return out end
G.damage = {}
function G.Damage(id) G.damage[#G.damage + 1] = id return true end
-- every call's first argument, for the census (C14)
local CALLS, CALLS_ON = {}, false
local function spy_all()
    for k, v in pairs(gsa1) do
        if type(v) == "function" and not string.find(k, "^__") then
            gsa1[k] = function(a, ...)
                if CALLS_ON then CALLS[#CALLS + 1] = { k, a } end
                return v(a, ...)
            end
        end
    end
end
-- per-id ticks
local TICKS = {}
local tick0 = G.Tick
G.Tick = function(id, sx, sy, yaw, buttons, dt, ...)
    TICKS[id] = TICKS[id] or {}
    local t = TICKS[id]
    t[#t + 1] = { sx = sx, sy = sy, yaw = yaw, buttons = buttons, dt = dt }
    if G.tickFail and G.tickFail[id] then
        G.tickFail[id] = nil
        return nil, "game code fault at 8C000000", "fault"
    end
    return tick0(id, sx, sy, yaw, buttons, dt, ...)
end
local function nticks(id) return TICKS[id] and #TICKS[id] or 0 end
local function last_tick(id) return TICKS[id] and TICKS[id][#TICKS[id]] end

-- the client ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
GSA1 = nil
M.included = {}
local ok_load, err_load = pcall(M.load, "autorun/gsa1_autorun.lua")
check(ok_load and GSA1 ~= nil, "the addon loads (%s)", tostring(err_load))
if not (ok_load and GSA1) then return done() end
GSA1.LoadModule()
GSA1.World.state, GSA1.World.info = "applied", { min_z = -10000 }
GSA1.worldMap, GSA1.worldInfo = game.GetMap(), { min_z = -10000 }
GSA1.cv.prewarm:SetString("0")
local Ca, P, A = GSA1.Cast, GSA1.Photo, GSA1.Anims
check(Ca ~= nil and Ca.Make ~= nil and P ~= nil and GSA1.InputFromCmd ~= nil and GSA1.PhotoHolds ~= nil, "GSA1.Cast, GSA1.InputFromCmd and GSA1.PhotoHolds exist")
if not (Ca and Ca.Make and GSA1.InputFromCmd and GSA1.PhotoHolds) then return done() end
for _, f in ipairs({ "sh_cast.lua", "cl_cast.lua", "cl_cast_panel.lua", "cl_anims.lua" }) do
    local found = false
    for _, n in ipairs(GSA1.FeatureFiles) do if n == f then found = true end end
    check(found, "feat/%s loads", f)
end
spy_all()
-- the log, read back (the self-check lines)
local LOG = {}
local log0 = GSA1.Log
GSA1.Log = function(kind, fmt, ...)
    local okf, s = pcall(string.format, fmt, ...)
    LOG[#LOG + 1] = tostring(kind) .. ": " .. (okf and s or tostring(fmt))
    return log0(kind, fmt, ...)
end
local function log_has(pat)
    for _, l in ipairs(LOG) do if string.find(l, pat) then return l end end
    return nil
end

-- the frame and the user command (feat_photo_test.lua's) -----------------------------------------------------------------------------------------------------------------------------------------------
local cmdv = { buttons = 0, side = 0, forward = 0, mx = 0, my = 0 }
local CMD = {}
CMD.__index = CMD
function CMD:GetSideMove() return cmdv.side end
function CMD:GetForwardMove() return cmdv.forward end
function CMD:KeyDown(k) return band(cmdv.buttons, k) ~= 0 end
function CMD:ClearMovement() cmdv.side, cmdv.forward = 0, 0 end
function CMD:ClearButtons() cmdv.buttons = 0 end
function CMD:GetButtons() return cmdv.buttons end
function CMD:SetButtons(b) cmdv.buttons = b end
function CMD:GetViewAngles() return Angle(M.pitch, M.yaw, 0) end
function CMD:SetViewAngles(a) M.pitch, M.yaw = a.p, a.y end
function CMD:GetMouseX() return cmdv.mx end
function CMD:GetMouseY() return cmdv.my end
function CMD:SetMouseX(v) cmdv.mx = v end
function CMD:SetMouseY(v) cmdv.my = v end
local cmdo = setmetatable({}, CMD)
local held = { buttons = 0, side = 0, forward = 0 }
local function hook_frame(order, dt)
    dt = dt or 1 / 60
    M.dt = dt
    M.T = M.T + dt
    M.frameNo = M.frameNo + 1
    cmdv.buttons, cmdv.side, cmdv.forward = held.buttons, held.side, held.forward
    if order == "cmdfirst" then M.run_hook("CreateMove", cmdo) end
    M.run_hook("Think")
    if order ~= "cmdfirst" then M.run_hook("CreateMove", cmdo) end
    local view = M.run_hook("CalcView", M.player, M.player:EyePos(), Angle(M.pitch, M.yaw, 0), M.fov, 3, 30000)
    M.view_origin = view and view.origin or M.player:EyePos()
    M.lastView = view
    M.run_hook("PostRender")
end
local function frames(n, dt, order) for _ = 1, n do hook_frame(order, dt) end end
GSA1.Spawn("sonic")
local C = GSA1.Char
check(C ~= nil, "Sonic spawned")
if not C then return done() end
frames(10)
local function press(code)
    KEYS[code] = true
    hook_frame()
    KEYS[code] = nil
    hook_frame()
end
local function photo(on)
    if (P.state ~= "off") ~= on then
        RunConsoleCommand("gsa1_photo")
        frames(on and 2 or 5)
    end
end

-- G. the golden input test: beta 1b2's mapping (its text, pinned here; compared with build/release_1.0.0-beta1b2 when that folder is there) against GSA1.InputFromCmd, then the whole hook ---------------
do
    local OLD = table.concat({
        "        local fs = math.max(cv_fwd and cv_fwd:GetFloat() or 10000, 1)",
        "        local ss = math.max(cv_side and cv_side:GetFloat() or 10000, 1)",
        "        local x, y = cmd:GetSideMove() / ss, cmd:GetForwardMove() / fs",
        "        local m = math.sqrt(x * x + y * y)",
        "        if m > 1 then x, y = x / m, y / m end",
        "        if cmd:KeyDown(IN_WALK) then x, y = x * 0.5, y * 0.5 end",
        "        local b = 0",
        "        if cmd:KeyDown(IN_JUMP) then b = bit.bor(b, BTN_JUMP) end",
        "        if cmd:KeyDown(IN_DUCK) or cmd:KeyDown(IN_ATTACK) or cmd:KeyDown(IN_ATTACK2) then b = bit.bor(b, BTN_ACTION) end",
        "        if cmd:KeyDown(IN_RELOAD) then b = bit.bor(b, BTN_ACTION2) end",
        "        input_state.sx, input_state.sy, input_state.buttons = x, y, b",
    }, "\n")
    local rel = host_read(tests .. "/../build/release_1.0.0-beta1b2/addon/lua/gsa1/cl_character.lua")
    if rel then
        check(string.find(rel, OLD, 1, true) ~= nil, "G beta 1b2's CreateMove mapping is the text pinned here (build/release_1.0.0-beta1b2)")
    else
        info("G build/release_1.0.0-beta1b2 is not here: the pinned text alone is compared")
    end
    local now = host_read(root .. "/gsa1/cl_character.lua") or ""
    check(string.find(now, "GSA1.InputFromCmd(cmd, input_state)", 1, true) ~= nil and string.find(now, OLD, 1, true) == nil, "G the hook now calls GSA1.InputFromCmd and holds the mapping no more")
    local fn = host_load("local cv_fwd, cv_side, BTN_JUMP, BTN_ACTION, BTN_ACTION2 = ... return function(cmd, input_state)\n" .. OLD .. "\nend", "beta1b2_mapping")
    local old = fn and fn(GetConVar("cl_forwardspeed"), GetConVar("cl_sidespeed"), 1, 2, 4)
    check(old ~= nil, "G beta 1b2's mapping compiles")
    -- the recorded commands: every button the mapping reads alone and together, the stick's corners and edges, a walk, over-long diagonals, small values
    local REC = {}
    local moves = { { 0, 0 }, { 10000, 0 }, { -10000, 0 }, { 0, 10000 }, { 0, -10000 }, { 10000, 10000 }, { -10000, 7071 }, { 3333, -1234 }, { 1, -1 }, { 9999.5, 0.25 }, { 20000, -15000 }, { 5000, 5000 } }
    local btns = { 0, IN_JUMP, IN_DUCK, IN_ATTACK, IN_ATTACK2, IN_RELOAD, IN_WALK, bor(IN_JUMP, IN_RELOAD), bor(IN_DUCK, IN_ATTACK2, IN_WALK), bor(IN_JUMP, IN_DUCK, IN_ATTACK, IN_ATTACK2, IN_RELOAD, IN_WALK), IN_SPEED, bor(IN_SPEED, IN_JUMP) }
    for _, mv in ipairs(moves) do for _, b in ipairs(btns) do REC[#REC + 1] = { mv[1], mv[2], b } end end
    local bad, n = 0, 0
    local function bits(v) return string.format("%.17g", v) end
    for _, r in ipairs(REC) do
        cmdv.forward, cmdv.side, cmdv.buttons = r[1], r[2], r[3]
        local a, b = { sx = 0, sy = 0, buttons = 0 }, { sx = 0, sy = 0, buttons = 0 }
        if old then old(cmdo, a) end
        GSA1.InputFromCmd(cmdo, b)
        n = n + 1
        if bits(a.sx) ~= bits(b.sx) or bits(a.sy) ~= bits(b.sy) or a.buttons ~= b.buttons or a.sx ~= b.sx or a.sy ~= b.sy then bad = bad + 1 end
    end
    check(n == #REC and bad == 0, "G %d recorded commands: beta 1b2's mapping and GSA1.InputFromCmd give the same stick and buttons, bit for bit (%d differ)", n, bad)
    -- the whole path: each command through the CreateMove hook, then your tick: gsa1.Tick gets what beta 1b2's mapping gives (no controller, no filter changes it)
    local bad2 = 0
    for i, r in ipairs(REC) do
        held.forward, held.side, held.buttons = r[1], r[2], r[3]
        local a = { sx = 0, sy = 0, buttons = 0 }
        cmdv.forward, cmdv.side, cmdv.buttons = r[1], r[2], r[3]
        if old then old(cmdo, a) end
        local n0 = nticks(C.id)
        hook_frame("cmdfirst", 1 / 30)
        local t = last_tick(C.id)
        if nticks(C.id) == n0 or not t or bits(t.sx) ~= bits(a.sx) or bits(t.sy) ~= bits(a.sy) or t.buttons ~= a.buttons then
            bad2 = bad2 + 1
            if bad2 <= 3 then info("G command %d: %s %s %s -> %s %s %s (wanted %s %s %s)", i, r[1], r[2], r[3], t and bits(t.sx) or "-", t and bits(t.sy) or "-", t and t.buttons or "-", bits(a.sx), bits(a.sy), a.buttons) end
        end
    end
    held.forward, held.side, held.buttons = 0, 0, 0
    check(bad2 == 0, "G the same %d commands through the CreateMove hook reach gsa1.Tick exactly as beta 1b2's mapping makes them (%d differ)", #REC, bad2)
    -- a mutation of the new path must be seen: the mapping with IN_WALK at 0.6 differs
    local fn2 = host_load("local cv_fwd, cv_side, BTN_JUMP, BTN_ACTION, BTN_ACTION2 = ... return function(cmd, input_state)\n" .. string.gsub(OLD, "x %* 0%.5, y %* 0%.5", "x * 0.6, y * 0.6") .. "\nend", "mutant")
    local mut = fn2 and fn2(GetConVar("cl_forwardspeed"), GetConVar("cl_sidespeed"), 1, 2, 4)
    local seen = false
    cmdv.forward, cmdv.side, cmdv.buttons = 10000, 0, IN_WALK
    local a, b = { sx = 0, sy = 0, buttons = 0 }, { sx = 0, sy = 0, buttons = 0 }
    if mut then mut(cmdo, a) end
    GSA1.InputFromCmd(cmdo, b)
    seen = a.sy ~= b.sy
    check(seen, "G the comparison has teeth: a mutated walk (0.6 for 0.5) differs (%s against %s)", tostring(a.sy), tostring(b.sy))
end

-- S. the seams of photo 7.0 ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    check(GSA1.PhotoHolds(C) == false, "S off: GSA1.PhotoHolds(C) is false (it ticks)")
    photo(true)
    check(P.state == "on" and GSA1.PhotoHolds(C) == true, "S on: GSA1.PhotoHolds(C) is true (held: no call at all)")
    local n0 = nticks(C.id)
    frames(10)
    check(nticks(C.id) == n0, "S held: no gsa1.Tick in 10 frames (%d)", nticks(C.id) - n0)
    P.StepOnce(C, 1 / 30)
    frames(1)
    local t = last_tick(C.id)
    check(nticks(C.id) == n0 + 1 and t and t.dt == 1 / 30 and t.sx == 0 and t.sy == 0 and t.buttons == 0, "S P.StepOnce(C, 1/30): one tick of exactly 1/30 s with a still pad (%d ticks, dt %s)", nticks(C.id) - n0, tostring(t and t.dt))
    frames(5)
    check(nticks(C.id) == n0 + 1, "S then held again (%d)", nticks(C.id) - n0)
    P.Release(C, true)
    frames(5)
    check(nticks(C.id) == n0 + 6, "S P.Release(C, true): it ticks in photo mode (%d)", nticks(C.id) - n0)
    local lt = last_tick(C.id)
    check(lt and lt.sx == 0 and lt.buttons == 0, "S released you get a still pad (photo mode holds the input)")
    check(GSA1.PhotoPaused() == false, "S the sound output plays while you are Live (GSA1.PhotoPaused false)")
    P.Release(C, false)
    check(GSA1.PhotoPaused() == true, "S held again: the sound output paused")
    -- the clocks: only the held time (photo 4.1, C7)
    C.respawnAt = M.T + 100
    local before = C.respawnAt
    photo(false)
    local shifted = C.respawnAt - before
    check(shifted > 0, "S the wall clocks moved by the held time (%.3f s)", shifted)
    for _, n in ipairs({ "Refresh", "Step", "SetState", "Make", "Remove", "Choose", "Drive", "StopDriving", "Play", "PlayAll", "HoldAll", "SetList", "AddStep", "FreeMove", "PlaceHere", "WarpToCamera",
                         "Remember", "Recall", "SetScale", "SetTransform", "SetFace", "ShowFace", "SetLook", "CastFollower", "FollowAgain", "List", "Sources", "Entries" }) do
        check(type(Ca[n]) == "function", "S GSA1.Cast.%s", n)
    end
end

-- the hooks of the seams, counted
local HK = { created = 0, live = 0, removed = 0 }
hook.Add("GSA1CastCreated", "test", function() HK.created = HK.created + 1 end)
hook.Add("GSA1CastGoingLive", "test", function() HK.live = HK.live + 1 end)
hook.Add("GSA1CastRemoved", "test", function() HK.removed = HK.removed + 1 end)

-- C4. adding ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local T2
do
    local okn, whyn = Ca.Add("tails")
    check(okn == false and string.find(tostring(whyn), "only in photo mode", 1, true) ~= nil, "C4 outside photo mode: refused with its sentence (%s)", tostring(whyn))
    Ca.Clear("test")
    photo(true)
    M.traceLine = function(t) local out = t.output or {} out.Hit, out.Fraction, out.HitPos = true, 0.5, Vector(t.start.x + 100, t.start.y, t.start.z - 50) return out end
    local ok, m = Ca.Add("tails")
    M.traceLine = nil
    check(ok and m and m.slot == 2 and m.kind == 2, "C4 Tails added as number 2 (%s)", tostring(m))
    T2 = ok and m or nil
    if not T2 then return done() end
    check(HK.created == 1, "S hook GSA1CastCreated(member) (%d)", HK.created)
    check(T2 ~= GSA1.Char and T2.cast == true and T2.follower == true and T2.lod == 1, "C14 a member is never GSA1.Char; drawn as a near follower")
    local inFo = false
    for _, F in ipairs(GSA1.Followers.list) do if F == T2 then inFo = true end end
    check(not inFo, "C14 a member is never in the followers' list")
    local cr = G.creates[#G.creates]
    check(cr and cr.kind == 2, "C4 gsa1.Create made its world (kind %s)", tostring(cr and cr.kind))
    check(log_has("^cast: self%-check: member 2 Tails made in [%d%.]+ ms, %d+ batches; skin option none") ~= nil, "C4 the self-check line: %s", tostring(log_has("self%-check: member 2")))
    -- the "?" only once unlocked, and never by the command's name
    local function has(name) for _, e in ipairs(Ca.Entries()) do if e.name == name then return true end end return false end
    GSA1.questionUnlocked = false
    check(not has("question"), "C4 the ? is not in the picker before it is unlocked")
    GSA1.questionUnlocked = true
    check(has("question"), "C4 the ? is in the picker once unlocked (under its ? title)")
    GSA1.questionUnlocked = false
    local Q = GSA1.Question
    local cmdname = Q and Q.COMMAND
    local clean = true
    if cmdname then
        for _, f in ipairs({ "sh_cast.lua", "cl_cast.lua", "cl_cast_panel.lua", "cl_anims.lua" }) do
            local src = host_read(root .. "/gsa1/feat/" .. f) or ""
            if string.find(src, cmdname, 1, true) then clean = false end
        end
    end
    check(cmdname ~= nil and clean, "C4 the secret command's name is in no string of the cast's files")
    check(has("metalsonic") and has("mechasonic") and has("eggman") and has("tikal") and has("supersonic") and has("supersonic_general"), "C4 the skins of the registry, Eggman, Tikal and both Super Sonics are offered")
    -- a Super-capable custom skin under "Super Sonic" only by 1c's flag (GSA1.Skins.TurnsSuper with the module's skin_file 2)
    local K = GSA1.Skins
    K.Register("testsuper", { skin_for = "sonic", char_name = "Test Super", source = "file", custom = true, identity = "test:2" })
    local function super_entry()
        for _, e in ipairs(Ca.Entries()) do if e.name == "testsuper" and e.super and e.group == "Super Sonic" then return e end end
        return nil
    end
    local ts0, sf0 = K.TurnsSuper, G.FEATURES.skin_file
    K.TurnsSuper = nil
    check(super_entry() == nil, "C4 without 1c's flag no custom skin is offered as Super Sonic")
    K.TurnsSuper, G.FEATURES.skin_file = function(e) return e.id == "testsuper" end, 2
    check(super_entry() ~= nil, "C4 with it (skin_file 2, K.TurnsSuper) the skin is offered under Super Sonic too")
    G.FEATURES.skin_file = 1
    check(super_entry() == nil, "C4 a module without skin_file 2: not offered")
    K.TurnsSuper, G.FEATURES.skin_file = ts0, sf0
    K.Unregister("testsuper")
    -- the cap: at most gsa1_photo_cast_max characters, you included
    Ca.cv.max:SetString("3")
    local ok3, m3 = Ca.Add("knuckles")
    local ok4, why4 = Ca.Add("amy")
    check(ok3 and m3 and m3.slot == 3 and not ok4 and string.find(tostring(why4), "holds 3", 1, true) ~= nil, "C4 the cap of 3: Knuckles is number 3, Amy refused (%s)", tostring(why4))
    Ca.Remove(m3, "test")
    Ca.cv.max:SetString("8")
    -- the Session's room
    local cap0 = G.FOLLOWER.MAX_CHARACTERS
    G.FOLLOWER.MAX_CHARACTERS = 2
    local okr, whyr = Ca.Add("amy")
    G.FOLLOWER.MAX_CHARACTERS = cap0
    check(not okr and string.find(tostring(whyr), "No room", 1, true) ~= nil, "C4 the Session's room: refused with its sentence (%s)", tostring(whyr))
end

-- C1, C3. states and input -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local n0 = nticks(T2.id)
    frames(5)
    check(T2.castState == "live" and nticks(T2.id) >= n0 + 4, "C1 a new member is Live: it ticks (%d)", nticks(T2.id) - n0)
    check(HK.live >= 1, "S hook GSA1CastGoingLive before its first Live tick (%d)", HK.live)
    local lt = last_tick(T2.id)
    check(lt and lt.sx == 0 and lt.sy == 0 and lt.buttons == 0, "C3 a Live member gets a still pad")
    -- photo mode's start holds everyone
    photo(false)
    photo(true)
    check(T2.castState == "held", "C1 photo mode's start holds the cast (%s)", tostring(T2.castState))
    n0 = nticks(T2.id)
    frames(10)
    check(nticks(T2.id) == n0, "C1 held: no call at all (%d ticks)", nticks(T2.id) - n0)
    -- the number binds: 2 drives Tails
    local r = GSA1.BindOverride(M.player, "slot2", true, nil)
    GSA1.BindOverride(M.player, "slot2", false, nil)
    check(r == true and Ca.driven == T2 and T2.castState == "driven", "C2 the slot2 bind drives member 2 in photo mode and is swallowed (%s, %s)", tostring(r), tostring(T2.castState))
    held.forward, held.buttons = 10000, IN_JUMP
    frames(3)
    lt = last_tick(T2.id)
    check(lt and lt.sy > 0.99 and band(lt.buttons, 1) ~= 0, "C3 the driven member gets your keys (sy %s, buttons %s)", tostring(lt and lt.sy), tostring(lt and lt.buttons))
    check(nticks(C.id) == nticks(C.id) and GSA1.PhotoHolds(C) == true, "C3 you stay held while you drive Tails")
    cursor = true
    frames(2)
    lt = last_tick(T2.id)
    check(lt and lt.sy == 0 and lt.buttons == 0, "C3 a still pad while a panel has the cursor")
    cursor = false
    -- a second member: only one driven
    local ok5, K3 = Ca.Add("knuckles")
    check(ok5 and K3 and K3.slot == 3, "C4 Knuckles is number 3")
    GSA1.BindOverride(M.player, "slot3", true, nil)
    frames(2)
    local lk, lt2 = last_tick(K3.id), last_tick(T2.id)
    check(Ca.driven == K3 and T2.castState == "live" and lk and lk.sy > 0.99 and lt2 and lt2.sy == 0, "C3 choosing another: it is driven, the first goes Live with a still pad (never two)")
    held.forward, held.buttons = 0, 0
    -- 0 gives the free camera back, where the orbit camera was
    local eye = Ca.orbitEye and Vector(Ca.orbitEye)
    GSA1.BindOverride(M.player, "slot0", true, nil)
    frames(1)
    check(Ca.driven == nil and K3.castState == "live" and eye and P.cam.pos:Distance(eye) < 1, "C2 0: nobody driven, the free camera starts where the orbit camera was")
    -- outside photo mode the binds pass through
    photo(false)
    local r2 = GSA1.BindOverride(M.player, "slot3", true, nil)
    check(r2 == nil, "C2 outside photo mode slot3 passes through (%s)", tostring(r2))
    photo(true)
    Ca.Remove(K3, "test")
    check(HK.removed >= 1, "S hook GSA1CastRemoved (%d)", HK.removed)
end

-- C1. L and M on the Animation Player's list ------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local src = Ca.Sources(T2)
    check(#src.gameplay >= 2 and #src.cutscene >= 1, "C1 the sources: %d gameplay, %d cutscenes", #src.gameplay, #src.cutscene)
    Ca.SetList(T2, { Ca.CopyStep(src.gameplay[2]), Ca.CopyStep(src.cutscene[1].steps[1]) })
    Ca.chosen = 2
    Ca.SetState(T2, "held")
    press(22)
    local q = CM.QueueOf(T2.id)
    check(q and #q.steps == 2 and q.steps[1].src == "row" and q.steps[2].src == "event" and T2.castState == "live" and T2.playing, "C1 L on a held member with a list: the list sent, Live (%s)", tostring(T2.castState))
    local n0 = nticks(T2.id)
    press(22)
    check(T2.castState == "held" and T2.paused, "C1 L again: paused (held)")
    frames(5)
    check(nticks(T2.id) == n0 + 1 or nticks(T2.id) <= n0 + 2, "C1 paused: no more ticks")
    local qn = CM.calls.EmoteQueue
    press(22)
    check(T2.castState == "live" and T2.playing and CM.calls.EmoteQueue == qn, "C1 L again: resumes from the same frame (no new list)")
    -- M: everyone
    local ok, A3 = Ca.Add("amy")
    Ca.SetList(A3, { Ca.CopyStep(src.gameplay[1]) })
    Ca.SetState(A3, "held")
    Ca.SetState(T2, "held")
    T2.paused, T2.playing = false, false
    Ca.SetList(Ca.you, { Ca.CopyStep(src.gameplay[1]) })
    press(23)
    check(T2.playing and A3.playing and Ca.you.playing and P.released[C] == true, "C1 M with everyone held and none part way: all start together (you Live too)")
    press(23)
    check(not T2.playing and T2.paused and A3.paused and P.released[C] == nil, "C1 M again: every Live one held")
    press(23)
    check(T2.playing and A3.playing and P.released[C] == true, "C1 M again: every paused one goes on")
    -- the 12 combinations of held / live / ended / part way, by the pure rule
    local combos, bad = 0, 0
    for _, st in ipairs({ "held", "live" }) do
        for _, playing in ipairs({ false, true }) do
            for _, paused in ipairs({ false, true }) do
                for _, has in ipairs({ false, true }) do
                    if not (playing and paused) then
                        combos = combos + 1
                        local m = { castState = st, playing = playing, paused = paused, list = has and { {} } or {} }
                        local want = nil
                        if has then want = (st == "live" and playing) and "pause" or (paused and "resume" or "start") end
                        if Ca.PlayAction(m) ~= want then bad = bad + 1 end
                    end
                end
            end
        end
    end
    check(combos == 12 and bad == 0, "C1 L's rule on the 12 combinations (%d, %d wrong)", combos, bad)
    Ca.HoldAll()
    Ca.Remove(A3, "test")
    Ca.SetList(Ca.you, {})
end

-- C6. Free Move ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    Ca.FreeMove(T2, true)
    check(P.CamHeld() == true, "C6 Free Move on: the free camera holds")
    held.forward = 10000
    local c0 = CM.calls.CastDrawTransform or 0
    frames(10)
    held.forward = 0
    local xf = CM.xform[T2.id]
    check((CM.calls.CastDrawTransform or 0) > c0 and xf and (math.abs(xf.x) + math.abs(xf.y)) > 1 and xf.scale == 1, "C6 WASD moves its drawing (gsa1.CastDrawTransform %d calls, offset %.1f %.1f)", (CM.calls.CastDrawTransform or 0) - c0, xf and xf.x or 0, xf and xf.y or 0)
    check(log_has("^cast: self%-check: transform on %d+ vertices") ~= nil, "C6 the self-check line: %s", tostring(log_has("transform on")))
    GSA1.BindOverride(M.player, "invprev", true, nil)
    check(CM.xform[T2.id] and CM.xform[T2.id].yaw == 15, "C6 the wheel turns it (yaw %s)", tostring(CM.xform[T2.id] and CM.xform[T2.id].yaw))
    Ca.SetScale(T2, 9)
    check(CM.xform[T2.id] and CM.xform[T2.id].scale == 4, "C6 the scale kept in 0.25-4 (%s)", tostring(CM.xform[T2.id] and CM.xform[T2.id].scale))
    Ca.SetScale(T2, 2)
    Ca.Remember(T2)
    Ca.FreeMove(T2, false)
    local listBefore = T2.list
    local playing = T2.playing
    T2.playing = true
    local q0 = CM.calls.EmoteQueue or 0
    local id0 = T2.id
    local N = Ca.PlaceHere(T2)
    check(N and N ~= T2 and N.id ~= id0 and N.slot == 2 and Ca.members[2] == N and N.list == listBefore and (CM.calls.EmoteQueue or 0) == q0 + 1, "C6 Place here re-makes its world at the drawn spot, the list kept and sent again")
    check(N and CM.xform[N.id] and CM.xform[N.id].scale == 2 and CM.xform[N.id].x == 0, "C6 the scale kept, the offset gone into the new place")
    check(CM.xform[id0] == nil or M.mchars[id0] == nil, "C6 the old world is gone")
    T2 = N
    T2.playing = playing
    local R = Ca.Recall(T2)
    check(R and R.slot == 2, "C6 Recall makes it again at the remembered place")
    if R then T2 = R end
    Ca.PutBack(T2)
    check(CM.xform[T2.id] == nil, "C6 Put it back on its game clears the transform")
    -- you: drawn elsewhere for the shot, your sun shadow skipped while moved (b2-p2-module's NOTES.md 1), dropped when photo mode ends
    local Y = Ca.Get(1)
    Ca.SetTransform(Y, { x = 40, y = 0, z = 10, yaw = 0, scale = 1 })
    check(CM.xform[C.id] and C.castMoved == true, "C6 Free Move of you: your drawing moved, your sun shadow skipped (castMoved)")
    local S = GSA1.SunShadow
    check(S and S.WHY and S.WHY.moved ~= nil, "C6 the sun shadow's reason for it: %s", tostring(S and S.WHY and S.WHY.moved))
    photo(false)
    check(CM.xform[C.id] == nil and not C.castMoved, "C6 photo mode's end drops Free Move of you")
    photo(true)
end

-- C9. a fault or the game's own end ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    Ca.SetState(T2, "live")
    G.tickFail = { [T2.id] = true }
    local id0 = T2.id
    local L0 = #LOG
    frames(2)
    local N = Ca.members[2]
    check(N and N.id ~= id0 and N.list == T2.list, "C9 a fault: made again in its place with its list")
    local lines = 0
    for i = L0 + 1, #LOG do if string.find(LOG[i], "its game stopped", 1, true) then lines = lines + 1 end end
    check(lines == 1, "C9 one log line (%d)", lines)
    T2 = N
    -- a death event of its world: made again; it never reaches your character
    local EV = GSA1.EV
    local deaths0 = C.death
    GSA1.DispatchEvent(C, { type = EV.DEATH, character = T2.id, arg = 3, id = 0 }, SysTime())
    frames(1)
    check(Ca.members[2] and Ca.members[2].id ~= T2.id and C.death == deaths0 and GSA1.Char == C, "C9 its world's death: made again, never your character's death")
    T2 = Ca.members[2]
end

-- C5. cast a follower and follow again ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    photo(false)
    RunConsoleCommand("gsa1_follower_spawn", "knuckles")
    frames(3)
    local Fo = GSA1.Followers
    local F = Fo.list[#Fo.list]
    check(F ~= nil and F.kind == 3, "C5 a Knuckles follower")
    photo(true)
    if F then
        local at = Vector(F.drawPos)
        local ok, m = Ca.CastFollower(F)
        check(ok and m and m.kind == 3 and m.drawPos:Distance(at) < 2 and #Fo.list == 0 and m.fromFollower ~= nil, "C5 cast this follower: a Knuckles member where it stood, the follower gone")
        if ok then
            local ok2 = Ca.FollowAgain(m)
            check(ok2 and #Fo.list == 1 and Fo.list[1].kind == 3 and Ca.members[m.slot] == nil, "C5 follow again: a Knuckles follower, the member gone")
            Fo.Remove(Fo.list[1], "test")
        end
    end
end

-- CS. C-skins: a cast Metal Sonic, Mecha Sonic and a custom skin get the render step's option and the voice a follower of the same skin gets ------------------------------------------------------------------------
do
    local K = GSA1.Skins
    K.Register("testskin", { skin_for = "sonic", char_name = "Test Skin", char_color = "112233", source = "file", custom = true, identity = "test:1", anim_value = function() return 77 end, voice = false })
    photo(false)
    local Fo = GSA1.Followers
    for _, name in ipairs({ "metalsonic", "mechasonic", "testskin" }) do
        local okf, F = GSA1.SpawnFollower(name, {})
        frames(1)
        photo(true)
        local okc, m = Ca.Add(name)
        local fo = okf and F and G.opts[F.id] and G.opts[F.id][9]
        local co = okc and m and G.opts[m.id] and G.opts[m.id][9]
        local fv, cvv = okf and F and G.voiceless[F.id], okc and m and G.voiceless[m.id]
        check(okf and okc and fo ~= nil and fo == co and fv == cvv, "CS %s: the cast member's option 9 %s and voiceless %s as the follower's %s and %s", name, tostring(co), tostring(cvv), tostring(fo), tostring(fv))
        local cr = G.creates[#G.creates]
        check(cr and type(cr.extras) == "table" and cr.extras.skin ~= nil, "CS %s: made with the skin's create extras", name)
        check(log_has("self%-check: member %d+ .- made in [%d%.]+ ms, %d+ batches; skin option %d+ taken by libsa1") ~= nil, "CS %s: the self-check line names the option taken", name)
        if okc then Ca.Remove(m, "test") end
        photo(false)
        if okf then Fo.Remove(F, "test") end
    end
    K.Unregister("testskin")
    photo(true)
end

-- C10. the keys refused both ways -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local pk = GetConVar("gsa1_photo_play_key")
    RunConsoleCommand("gsa1_photo_play_key", "21")
    check(pk:GetInt() == 22, "C10 L cannot be the photo key K (%d)", pk:GetInt())
    RunConsoleCommand("gsa1_photo_play_key", "23")
    check(pk:GetInt() == 22, "C10 L cannot be M (%d)", pk:GetInt())
    RunConsoleCommand("gsa1_photo_play_key", "3")
    check(pk:GetInt() == 22, "C10 L cannot be the key of a number bind (slot2 = 3) (%d)", pk:GetInt())
    RunConsoleCommand("gsa1_photo_play_key", "25")
    check(pk:GetInt() == 25, "C10 another free key is taken (%d)", pk:GetInt())
    RunConsoleCommand("gsa1_photo_play_key", "22")
    local k = GetConVar("gsa1_photo_key")
    RunConsoleCommand("gsa1_photo_key", "22")
    check(k:GetInt() == 21, "C10 the photo key cannot be L (%d)", k:GetInt())
    RunConsoleCommand("gsa1_photo_key", "23")
    check(k:GetInt() == 21, "C10 the photo key cannot be M (%d)", k:GetInt())
    local B = GSA1.Board
    check(B and B.KeyRefused and B.KeyRefused(22) ~= nil and B.KeyRefused(23) ~= nil, "C10 the board's key list knows L and M (%s, %s)", tostring(B and B.KeyRefused(22)), tostring(B and B.KeyRefused(23)))
end

-- C11. the wheel (feat/cl_wheel.lua's seams, b2-wheel's: GSA1.WheelTarget, the "file" body, W.Busy) ------------------------------------------------------------------------------------------------------------
do
    local W = GSA1.Wheel
    check(W ~= nil and W.FileEntry ~= nil and W.FileBody == A.FileBody, "C11 the wheel's W.FileBody is the animation files' (feat/cl_anims.lua)")
    if not T2 or T2.removed then local _, m = Ca.Add("tails") T2 = m end
    Ca.Drive(T2)
    check(GSA1.WheelTarget() == T2, "C11 GSA1.WheelTarget answers the member you drive in photo mode")
    Ca.StopDriving("test")
    check(GSA1.WheelTarget() == C, "C11 nobody driven: your own character")
    Ca.Drive(T2)
    local src = host_read(root .. "/gsa1/feat/cl_wheel.lua") or ""
    if string.find(src, "GSA1.WheelTargetFree", 1, true) then
        check(W.Busy() == nil, "C11 the wheel opens on the driven member though photo mode holds the input (%s)", tostring(W.Busy()))
    else
        info("C11 feat/cl_wheel.lua's W.Busy does not ask GSA1.WheelTargetFree yet (handover b2-cast-wheel to b2-wheel): TAB does not open a driven member's wheel")
    end
    Ca.StopDriving("test")
    -- a file slot: the file of the character's folder, never a path
    M.data = M.data or {}
    M.data["gsa1/anims/tails/wave.saanim"] = { data = CM.saanim({ parts = 68, frames = 90 }), time = 1 }
    M.data["gsa1/anims/sonic/wave.saanim"] = { data = CM.saanim({ parts = 73, frames = 90 }), time = 1 }
    A.Scan("tails")
    A.Scan("sonic")
    local e, why = W.FileEntry("tails", "wave.saanim")
    check(e and e.file and e.key == "file" and type(e.motion) == "number" and e.frames == 90, "C11 a file slot resolves to its file (%s)", tostring(why))
    local m1, w1 = W.FileEntry("tails", "../x.saanim")
    local m2, w2 = W.FileEntry("tails", "gone.saanim")
    check(m1 == nil and w1 == "missing: ../x.saanim" and m2 == nil and w2 == "missing: gone.saanim", "C11 a path or a file not there: \"missing: <name>\" (%s; %s)", tostring(w1), tostring(w2))
    local q0 = CM.calls.EmoteQueue or 0
    local okp = W.FileBody.Play(T2, e, 0, 2, {})
    local q = CM.QueueOf(T2.id)
    check(okp and (CM.calls.EmoteQueue or 0) == q0 + 1 and q and q.steps[1].src == "file" and q.steps[1].index == e.motion and q.steps[1].speed == 2, "C11 a file slot plays on the cast member through gsa1.EmoteQueue")
    local okb = W.FileBody.Play(C, e, 0, 1, {})
    local qs = CM.QueueOf(C.id)
    check(okb and qs and qs.steps[1].src == "file" and qs.steps[1].index ~= e.motion and CM.motions[qs.steps[1].index].parts == 73, "C11 a slot's file name on Sonic plays the file of that name in HIS folder, never Tails'")
    M.data["gsa1/anims/sonic/wave.saanim"] = nil
    A.Scan("sonic")
    local okc, whyc = W.FileBody.Play(C, e, 0, 1, {})
    check(not okc and string.find(tostring(whyc), "missing", 1, true) ~= nil, "C11 and none of that name in his folder: missing (%s)", tostring(whyc))
    -- the wheel's file keeps a file slot as written
    local line = "tails\t1\t1\tfile\twave.saanim\t-\tloop\t"
    local wheels, bad = W.Parse(line .. "\n")
    local text = W.Serialize(wheels)
    check(bad == 0 and wheels.tails and wheels.tails.pages[1][1].body == "file" and wheels.tails.pages[1][1].name == "wave.saanim" and string.find(text, line, 1, true) ~= nil,
        "C11 a file slot is read and written back unchanged")
end

-- C14. the census: with 7 members playing, no cast id reaches a damage, SET, host-object or interaction path ----------------------------------------------------------------------------------------------------------
do
    Ca.Clear("test")
    T2 = nil
    local kinds = { "tails", "knuckles", "amy", "big", "gamma", "eggman", "tikal" }
    local made = {}
    for _, k in ipairs(kinds) do
        local ok, m = Ca.Add(k)
        if ok then made[#made + 1] = m end
    end
    check(#made == 7, "C14 seven members (%d)", #made)
    local masked = 0
    for _, m in ipairs(made) do if G.masks[m.id] == 64 then masked = masked + 1 end end
    check(masked == 7, "C14 no host objects: every member's world mirrors the rarest kind only (gsa1.ObjWorldMask(id, BALLOON's bit 64) from Ca.Make, as the secret's followers; %d of 7)", masked)
    local ids = {}
    for _, m in ipairs(made) do ids[m.id] = true Ca.SetList(m, { { src = "row", index = 14, frames = 60, play = "loop" } }) end
    CALLS = {}
    CALLS_ON = true
    press(23)
    frames(60)
    CALLS_ON = false
    local ALLOWED = { Tick = true, GetState = true, Render = true, Batches = true, PrepareView = true, EmitBatch = true, Destroy = true, EmoteQueue = true, HoldAir = true, CastDrawTransform = true, SetSilent = true,
                      Look = true, FaceSequence = true, FaceMode = true, FaceStop = true, SetCharOption = true, SetVoiceless = true, SetGameOption = true, DrawBatchNative = true, EmoteEventReady = false,
                      ObjWorldMask = true }      -- (the world's own setting: it narrows what the world mirrors, it reaches nothing)
    local bad = {}
    for _, c in ipairs(CALLS) do
        if ids[c[2]] and not ALLOWED[c[1]] then bad[c[1]] = (bad[c[1]] or 0) + 1 end
    end
    local names = {}
    for k, n in pairs(bad) do names[#names + 1] = k .. "=" .. n end
    check(#names == 0, "C14 every module call with a cast id is a world's own (tick, render, draw, its list): none of damage, SET, objects, interaction (%s)", table.concat(names, " "))
    check(#G.damage == 0, "C14 no gsa1.Damage at all (%d)", #G.damage)
    local inFo = false
    for _, F in ipairs(GSA1.Followers.list) do if ids[F.id] then inFo = true end end
    check(not inFo and not ids[GSA1.Char.id], "C14 none is GSA1.Char or a follower")
    -- the addon's own code: no feature walks every Session id (a grep: no loop over gsa1's character list)
    local walks = {}
    for _, f in ipairs(GSA1.FeatureFiles) do
        local src = host_read(root .. "/gsa1/feat/" .. f) or ""
        if string.find(src, "gsa1.Characters(", 1, true) or string.find(src, "gsa1.AllCharacters(", 1, true) then walks[#walks + 1] = f end
    end
    check(#walks == 0, "C14 no feature file asks the module for every Session id (%s)", table.concat(walks, " "))
    Ca.HoldAll()
end

-- C8. the end -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local n = Ca.Count()
    photo(false)
    check(Ca.Count() == n and n > 0, "C8 keep 1: the cast stays when photo mode ends (%d)", Ca.Count())
    local any = false
    for _, m in pairs(Ca.members) do if m.castState ~= "held" then any = true end end
    check(not any, "C8 every member held")
    local t0 = {}
    for _, m in pairs(Ca.members) do t0[m.id] = nticks(m.id) end
    frames(10)
    local moved = false
    for _, m in pairs(Ca.members) do if nticks(m.id) ~= t0[m.id] then moved = true end end
    check(not moved, "C8 outside photo mode the cast costs no ticks")
    Ca.cv.keep:SetString("0")
    photo(true)
    photo(false)
    check(Ca.Count() == 0, "C8 keep 0: the cast goes when photo mode ends (%d)", Ca.Count())
    Ca.cv.keep:SetString("1")
    photo(true)
    Ca.Add("tails")
    M.run_hook("ShutDown")
    check(Ca.Count() == 0, "C8 the map's end removes the cast (%d)", Ca.Count())
end

-- the page (every gsa1_photo_cast* setting with its control; the twelve rows of photo 9) ---------------------------------------------------------------------------------------------------------------------------
do
    local calls = {}
    local any = setmetatable({}, { __index = function(t) return function() return t end end, __call = function(t) return t end })
    local PN = setmetatable({}, { __index = function(_, k) return function(_, ...) calls[#calls + 1] = { k, ... } return any end end })
    local vc = vgui.Create
    vgui.Create = function() return any end
    local okp, errp = pcall(Ca.PageSection, PN)
    vgui.Create = vc
    check(okp, "the page section builds (%s)", tostring(errp))
    local has = {}
    for _, c in ipairs(calls) do for i = 2, #c do if type(c[i]) == "string" then has[c[i]] = c[1] end end end
    for _, row in ipairs({ { "gsa1_photo_cast", "CheckBox" }, { "gsa1_photo_cast_max", "NumSlider" }, { "gsa1_photo_slot_binds", "CheckBox" }, { "gsa1_photo_play_key", "Button" }, { "gsa1_photo_playall_key", "Button" },
                           { "gsa1_photo_pad_dpad", "CheckBox" }, { "gsa1_photo_cast_keep", "CheckBox" }, { "gsa1_photo_cast_view", "CheckBox" }, { "gsa1_photo_cast_sounds", "CheckBox" },
                           { "gsa1_photo_follow_dist", "NumSlider" }, { "gsa1_photo_move_speed", "NumSlider" }, { "gsa1_photo_bar", "CheckBox" }, { "gsa1_cast_panel", "Button" }, { "gsa1_cast_clear", "Button" } }) do
        check(has[row[1]] == row[2], "the page: %s a %s (%s)", row[1], row[2], tostring(has[row[1]]))
    end
    local defaults = { gsa1_photo_cast = "1", gsa1_photo_cast_max = "8", gsa1_photo_slot_binds = "1", gsa1_photo_play_key = "22", gsa1_photo_playall_key = "23", gsa1_photo_pad_dpad = "1", gsa1_photo_cast_keep = "1",
                       gsa1_photo_cast_view = "1", gsa1_photo_cast_sounds = "1", gsa1_photo_follow_dist = "150", gsa1_photo_move_speed = "100", gsa1_photo_bar = "1", gsa1_anims = "1", gsa1_anim_fps = "60" }
    for name, d in pairs(defaults) do
        local e = GSA1.CONVARS[name]
        check(e ~= nil and e.default == d, "%s: default %s (%s)", name, d, tostring(e and e.default))
    end
    -- through photo mode's page hook
    local page
    for _, p in ipairs(GSA1.MenuPages) do if p.id == "photo" then page = p end end
    calls = {}
    vgui.Create = function() return any end
    pcall(page.builder, PN)
    vgui.Create = vc
    has = {}
    for _, c in ipairs(calls) do for i = 2, #c do if type(c[i]) == "string" then has[c[i]] = c[1] end end end
    check(has.gsa1_photo_cast == "CheckBox" and has.gsa1_photo_bar == "CheckBox", "the section is on the Photo mode page (GSA1PhotoPageExtra)")
end

-- the cast panel builds (the mouse's deeper editor: every line of its window with a member chosen, through stand-in panels; only the game shows how it looks)
do
    photo(true)
    local okA, mA = Ca.Add("tails")
    if okA then Ca.SetList(mA, { { src = "row", index = 14, frames = 60, play = "loop", title = "s_wait0" } }) Ca.chosen = mA.slot end
    local made = 0
    local proxy
    local NUM = { GetWide = 400, GetTall = 300 }
    local function new_proxy()
        local p = {}
        return setmetatable(p, { __index = function(t, k)
            if NUM[k] then return function() return NUM[k] end end
            if k == "removed" or k == "IsValid" then return nil end
            if k == "GetSelectedLine" or k == "GetLine" then return function() return nil end end
            return function() made = made + 1 return new_proxy() end
        end })
    end
    proxy = new_proxy
    local vc, dm = vgui.Create, DermaMenu
    vgui.Create = function() made = made + 1 return proxy() end
    DermaMenu = function() return proxy() end
    local okp, errp = pcall(Ca.Panel.Open)
    local okr, errr = pcall(Ca.Panel.Rebuild)
    local okk, errk = pcall(Ca.Panel.OpenPicker, 3)
    vgui.Create, DermaMenu = vc, dm
    check(okA and okp and okr and okk and made > 10, "the cast panel (a member chosen) and its picker build (%d parts; %s %s %s)", made, tostring(errp), tostring(errr), tostring(errk))
    Ca.Panel.frame = nil
    Ca.Clear("test")
end

check(true, "no Lua error")
return done()
