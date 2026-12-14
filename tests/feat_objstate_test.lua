-- feat_objstate_test.lua - the host state of checkpoints and switches, the addon's side (1.0.0-beta2, lane b2-o-state; sadc
-- docs/research/gsa1_100_b2.md 4.1 and 11, gsa1_100_plan.md 3.3 - 3.5 and 9, build/research/plan100b2/r3/section.md 3.1, 3.2,
-- 7.1): feat/sh_objstate.lua, cl_objstate.lua, sv_objstate.lua with the REAL objects files (feat/sh_objects.lua,
-- cl_objects.lua, sv_objects.lua: the seam O.UsedOf, the switch report O.SendSwitch, the server's check O.ServerEvent and its
-- hook GSA1ObjectSwitch) in Garry's Mod's own LuaJIT: the client on tests/lua_mock.lua with a mock of the module's objstate
-- calls (every call recorded), the server in its own realm (own hooks, own net) with net messages carried by hand.
--   lua_host tests/feat_objstate_test.lua <tests dir> <addon/lua dir>
-- Checks: the three settings and their defaults, their rows on the Objects page through its hook (greyed with the reason
-- when the module has no objstate feature); a checkpoint touch read once (the store per character kind, the checkpoint lit
-- through O.UsedOf in cl_objects.lua's own SetAdd, the spawn point moved), a respawn puts the store into the new world (keep
-- rings with gsa1_set_checkpoint_rings 0) and writes the self-check line once, a refused put says so, gsa1_set_checkpoint 0
-- gives G-SA1's own spawn point back and puts nothing, another character kind has its own store; switches: a press in the
-- local world sent as the objects feature's TOGGLE report (its fields), the server checks it (O.ServerEvent: a touch 300 HU
-- away refused) and merges the flags by ID (shared: one set for everyone; gsa1_sv_set_switch_shared 0: each player's own),
-- the client puts the server's flags, a press never answered goes back, a timer switch goes off by the server's clock and its
-- own runout is not reported, a map cleanup turns every switch off, a joining client asks for the flags; the switch-drawn
-- self-check line once.
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_objstate_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")

local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end

-- the client: the mock module with the objstate calls --------------------------------------------------------------------------
local G = M.module({ features = { objects = 4, objstate = 1 } })
local calls = {}
local function rec(name, ...) calls[#calls + 1] = { name, ... } end
local function n_of(name)
    local n = 0
    for _, c in ipairs(calls) do if c[1] == name then n = n + 1 end end
    return n
end
local function last_of(name)
    for i = #calls, 1, -1 do if calls[i][1] == name then return calls[i] end end
end
local CP = nil                               -- what SetCheckpointGet answers (nil: "unsupported")
local PUT_OK, PUT_ERR = true, nil
local SW_ON, SW_CHANGED = 0, 0
local SWITCH_PUT_OK = true
local LIVE, DRAWS = {}, 0
function G.SetCheckpointGet(id, out)
    rec("SetCheckpointGet", id)
    if not CP then return nil, "sa1_set_checkpoint_get: no SET records in this context", "unsupported" end
    out = out or {}
    for k, v in pairs(CP) do out[k] = v end
    return out
end
function G.SetCheckpointPut(id, st, keep)
    rec("SetCheckpointPut", id, st, keep)
    if PUT_OK then return true end
    return nil, PUT_ERR, "unsupported"
end
function G.SetSwitchGet(id)
    rec("SetSwitchGet", id)
    local on, ch = SW_ON, SW_CHANGED
    SW_CHANGED = 0
    return on, ch
end
function G.SetSwitchPut(on)
    rec("SetSwitchPut", on)
    if SWITCH_PUT_OK then return true end
    return nil, "sa1_set_switch_put: no SET records in this context", "unsupported"
end
function G.ObjStateDraws(id, x, y, z, r)
    rec("ObjStateDraws", id, x, y, z, r)
    return DRAWS, DRAWS * 12
end
function G.SetLive(id, out)
    for i = #out, 1, -1 do out[i] = nil end
    for i, v in ipairs(LIVE) do out[i] = v end
    return #LIVE / 2, out
end
local nextObj = 0
function G.SetAdd(t, pos, ang, p1, p2, p3, user, st, opts)
    nextObj = nextObj + 1
    rec("SetAdd", t, user, st, nextObj)
    return nextObj
end
function G.SetState(id, st, bits, k) rec("SetState", id, st) return true end
function G.SetUpdate() return true end
function G.SetRemove() return true end
GSA1 = GSA1 or {}
GSA1.mod = G
function GSA1.HasFeature(name, v) return (tonumber(G.FEATURES[name]) or 0) >= (v or 1) end
local logs = {}
function GSA1.Log(kind, fmt, ...)
    local ok, s = pcall(string.format, fmt, ...)
    logs[#logs + 1] = kind .. " " .. (ok and s or tostring(fmt))
end
local function log_has(s)
    local n = 0
    for _, l in ipairs(logs) do if string.find(l, s, 1, true) then n = n + 1 end end
    return n
end
-- the client's net: the report to the server and the request recorded; messages from the server read back
local cnet = { out = {}, cur = nil }
local recv = {}
local function cw(k) return function(v) if cnet.cur then cnet.cur[#cnet.cur + 1] = { k, v } end end end
net = {
    Start = function(name) cnet.cur = { name = name } end,
    WriteUInt = cw("u"), WriteFloat = cw("f"), WriteVector = cw("v"), WriteBool = cw("b"), WriteString = cw("s"),
    WriteEntity = cw("e"),
    SendToServer = function() cnet.out[#cnet.out + 1] = cnet.cur cnet.cur = nil end,
    Receive = function(name, fn) recv[name] = fn end,
    ReadUInt = function() local r = cnet.reading table.remove(r, 1) return r[1] end,
}
util.NetworkStringToID = function(name) return 1 end
local ok_c, err_c = pcall(function()
    M.load("gsa1/sh_config.lua")
    M.load("gsa1/feat/sh_objects.lua")
    M.load("gsa1/feat/cl_objects.lua")
    M.load("gsa1/feat/sh_objstate.lua")
    M.load("gsa1/feat/cl_objstate.lua")
end)
check(ok_c, "the client's files load (sh_config, sh_objects, cl_objects, sh_objstate, cl_objstate): %s", tostring(err_c or "ok"))
if not ok_c then return done() end
local O, S = GSA1.Objects, GSA1.ObjState
-- fix the read helper: the message's values in order
net.ReadUInt = function() local r = cnet.reading local v = r[1] table.remove(r, 1) return v end
local function deliver(msg)
    cnet.reading = {}
    for _, w in ipairs(msg) do cnet.reading[#cnet.reading + 1] = w[2] end
    recv[msg.name]()
end

-- O1. the settings
local CV = GSA1.CONVARS
check(CV.gsa1_set_checkpoint and CV.gsa1_set_checkpoint.default == "1" and CV.gsa1_set_checkpoint_rings and
    CV.gsa1_set_checkpoint_rings.default == "1" and CV.gsa1_sv_set_switch_shared and CV.gsa1_sv_set_switch_shared.default == "1"
    and CV.gsa1_sv_set_switch_shared.server == true and not CV.gsa1_set_checkpoint.server,
    "O1 gsa1_set_checkpoint 1, gsa1_set_checkpoint_rings 1 (client), gsa1_sv_set_switch_shared 1 (server, replicated)")

-- O2. the rows on the Objects page through its hook; greyed with the reason
local function standin()
    local P = { calls = {}, ctl = {} }
    local function ctl(kind, title, cvname)
        local c = { kind = kind, title = title, cv = cvname, enabled = true }
        function c:SetEnabled(b) self.enabled = b end
        P.ctl[#P.ctl + 1] = c
        return c
    end
    function P:Help(s) self.calls[#self.calls + 1] = { "Help", s } end
    function P:ControlHelp(s) self.calls[#self.calls + 1] = { "ControlHelp", s } end
    function P:CheckBox(t, c) self.calls[#self.calls + 1] = { "CheckBox", t, c } return ctl("CheckBox", t, c) end
    return P
end
local P = standin()
O.PageExtra(P)
local bound = {}
for _, c in ipairs(P.ctl) do bound[c.cv] = c end
check(bound.gsa1_set_checkpoint and bound.gsa1_set_checkpoint_rings and bound.gsa1_sv_set_switch_shared and
    bound.gsa1_set_checkpoint.title == "After a respawn, start at the last checkpoint" and
    bound.gsa1_set_checkpoint_rings.title == "Checkpoint restart takes your rings" and bound.gsa1_set_checkpoint.enabled,
    "O2 the Objects page's hook GSA1ObjectsPageExtra (cl_objects.lua O.PageExtra) adds the three rows, enabled")
local mine = {}
for name in pairs(CV) do
    if name == "gsa1_set_checkpoint" or name == "gsa1_set_checkpoint_rings" or name == "gsa1_sv_set_switch_shared" then
        mine[#mine + 1] = name
    end
end
local missing = {}
for _, n in ipairs(mine) do if not bound[n] then missing[#missing + 1] = n end end
check(#mine == 3 and #missing == 0, "O2 every ConVar of the feature has its control (%d)%s", #mine,
    #missing > 0 and (": none for " .. table.concat(missing, " ")) or "")
G.FEATURES.objstate = nil
local P2 = standin()
O.PageExtra(P2)
local greyed, why = true, nil
for _, c in ipairs(P2.ctl) do greyed = greyed and c.enabled == false end
for _, c in ipairs(P2.calls) do if c[1] == "Help" and string.find(c[2], "Not available", 1, true) then why = c[2] end end
check(#P2.ctl == 3 and greyed and why and string.find(why, "feature objstate 1", 1, true) ~= nil,
    "O2 a module without the feature: the three rows greyed, \"%s\"", tostring(why))
G.FEATURES.objstate = 1

-- the map: entities on the client (tracked by cl_objects.lua's own O.Track)
local idxs = 40
local function cent(cls, pos, vars)
    idxs = idxs + 1
    local e = { cls = cls, pos = Vector(pos), idx = idxs, GSA1Object = true, PrintName = cls, dt = {} }
    function e:GetClass() return self.cls end
    function e:GetPos() return Vector(self.pos) end
    function e:GetAngles() return Angle(0, 0, 0) end
    function e:EntIndex() return self.idx end
    vars = vars or {}
    vars.State = vars.State or 1
    vars.Kinds = vars.Kinds or 0
    vars.Moved = vars.Moved or 0
    for k, v in pairs(vars) do
        e.dt[k] = v
        e["Get" .. k] = function(s) return s.dt[k] end
        e["Set" .. k] = function(s, x) s.dt[k] = x end
    end
    return e
end
local cp1 = cent("gsa1_obj_checkpoint", Vector(1000, 0, 0))
local cp2 = cent("gsa1_obj_checkpoint", Vector(3000, 0, 0))
local sw = cent("gsa1_obj_switch", Vector(-500, 0, 0), { Kind = 0, SwitchId = 3, Timer = 60 })
local swt = cent("gsa1_obj_switch", Vector(-900, 0, 0), { Kind = 2, SwitchId = 7, Timer = 120 })
for _, e in ipairs({ cp1, cp2, sw, swt }) do O.Track(e) end
-- the character (cl_character.lua's fields this feature reads and writes)
local given = Vector(0, 0, 4)       -- the very Vector GSA1.Spawn was given (create_character keeps it; it prints it after the hook)
local C = { id = 1, kind = 0, title = "Sonic", spawnPos = given, spawnYaw = 30, drawPos = Vector(1000, 0, 0),
            drawYaw = 90 }
GSA1.Char = C
M.run_hook("GSA1CharacterCreated", C, "spawned")
check(S.orig and S.orig.pos.x == 0 and S.orig.pos.z == 4 and S.orig.kind == 0, "O3 a spawn: G-SA1's own spawn point kept "
    .. "(0, 0, 4)")
M.frame(0.6)
check(S.haveCp == true and S.haveSw == true and n_of("SetCheckpointGet") >= 1,
    "O3 the scan finds the map's checkpoints and switches (cl_objects.lua's tracked entities); the store is asked")

-- O3. a touch: the store read once, kept for Sonic's kind, the checkpoint lit, the spawn point moved
CP = { valid = 1, stage = 3, minute = 1, second = 2, frame = 3, x = 1004, y = 2, z = 0, ax = 0, ay = 16384, az = 0,
       record = 77, step = 640 }
M.frame(1 / 60)
M.frame(1 / 60)
local st = S.store[0]
check(st and st.ent == cp1:EntIndex() and st.stage == 3 and st.x == 1004 and S.stats.touches == 1 and
    S.lit[0][cp1:EntIndex()] == true,
    "O3 a touch: the store kept for Sonic (checkpoint %s, stage %s), read once in two frames (%d touches)",
    tostring(st and st.ent), tostring(st and st.stage), S.stats.touches)
check(C.spawnPos.x == 1004 and C.spawnPos.y == 2 and C.spawnPos.z == 1 and C.spawnYaw == 90,
    "O3 the spawn point moved to the store's place (%.0f %.0f %.0f, yaw %s): GSA1.Respawn makes the new character there",
    C.spawnPos.x, C.spawnPos.y, C.spawnPos.z, tostring(C.spawnYaw))
check(given.x == 0 and given.y == 0 and given.z == 4 and C.spawnPos ~= given,
    "O3 a new Vector for the moved spawn point: the one GSA1.Spawn was given stays (%.0f %.0f %.0f; its \"spawned at\" line "
    .. "prints it)", given.x, given.y, given.z)
check(log_has("objects: checkpoint " .. cp1:EntIndex() .. " touched by Sonic: the store read back (valid, stage 3") == 1,
    "O3 the log's touch line")
-- the seam: cl_objects.lua's own add of the checkpoint carries USED (lit) for Sonic
local d1 = O.Describe(cp1)
check(O.UsedOf(cp1, d1) == true and O.UsedOf(cp2, O.Describe(cp2)) == false and d1.type == 14,
    "O4 O.UsedOf (the objects feature's seam): checkpoint %d lit for Sonic, the other one not", cp1:EntIndex())
-- (the touch marked its record: the next frame's check sends the USED state; a re-made context adds it lit)
M.frame(1 / 60)
local r1, r2 = O.tracked[cp1:EntIndex()], O.tracked[cp2:EntIndex()]
local s1, s2 = false, false
for _, c in ipairs(calls) do
    if c[1] == "SetState" and r1.id and c[2] == r1.id and c[3] == 3 then s1 = true end
    if c[1] == "SetState" and r2.id and c[2] == r2.id and c[3] == 3 then s2 = true end
end
check(s1 and not s2, "O4 cl_objects.lua's check: SetState(%s, 3: PRESENT | USED) for the lit checkpoint, none for the other",
    tostring(r1.id))
r1.id, r1.retry, r2.id, r2.retry = nil, 0, nil, 0
O.Check(r1, SysTime())
O.Check(r2, SysTime())
local a1, a2
for _, c in ipairs(calls) do
    if c[1] == "SetAdd" and c[3] == cp1:EntIndex() then a1 = c end
    if c[1] == "SetAdd" and c[3] == cp2:EntIndex() then a2 = c end
end
check(a1 and a1[2] == 14 and a1[4] == 3 and a2 and a2[4] == 1,
    "O4 added again (a re-made context): cl_objects.lua's SetAdd of the lit checkpoint with state 3, the other with 1 (%s / %s)",
    tostring(a1 and a1[4]), tostring(a2 and a2[4]))

-- O5. a respawn: the store into the new world, the self-check line once
local C2 = { id = 2, kind = 0, title = "Sonic", spawnPos = C.spawnPos, spawnYaw = C.spawnYaw, drawPos = Vector(1004, 2, 1),
             drawYaw = 90 }
GSA1.Char = C2
local p0 = n_of("SetCheckpointPut")
M.run_hook("GSA1CharacterCreated", C2, "respawned", C)
local put = last_of("SetCheckpointPut")
check(n_of("SetCheckpointPut") == p0 + 1 and put[2] == 2 and put[3].stage == 3 and put[3].x == 1004 and put[3].ay == 16384 and
    put[4] == false, "O5 a respawn: the store put into the new world (id %s, stage %s, angle word %s, keep rings %s)",
    tostring(put and put[2]), tostring(put and put[3].stage), tostring(put and put[3].ay), tostring(put and put[4]))
local line = "objects: self-check: checkpoint " .. cp1:EntIndex() .. ": store read back (valid, stage 3) after a touch; "
    .. "put back into the new world: yes"
check(log_has(line) == 1 and S.cpLine == line, "O5 the self-check line: \"%s\"", tostring(S.cpLine))
check(S.orig.pos.x == 0 and S.orig.pos.z == 4, "O5 a respawn keeps G-SA1's own spawn point (the checkpoint's place is the "
    .. "store's, not a new own one)")
RunConsoleCommand("gsa1_set_checkpoint_rings", "0")
local C3 = { id = 3, kind = 0, title = "Sonic", spawnPos = C2.spawnPos, spawnYaw = 90, drawPos = Vector(1004, 2, 1) }
GSA1.Char = C3
M.run_hook("GSA1CharacterCreated", C3, "respawned", C2)
put = last_of("SetCheckpointPut")
check(put[2] == 3 and put[4] == true and log_has(line) == 1, "O5 gsa1_set_checkpoint_rings 0: keep_rings true (a host "
    .. "deviation); the self-check line stays one")
RunConsoleCommand("gsa1_set_checkpoint_rings", "1")
-- a store read in the new world (libsa1.h: a get reports only a touch in THIS world, never the put; the lit checkpoint gives
-- none): a touch of its own, even with the old record and step
CP.record, CP.step = 77, 640
M.frame(1 / 60)
check(S.stats.touches == 2, "O5 the new world's first read of a store is a touch of its own (%d)", S.stats.touches)
CP = nil

-- O6. a refused put says so
S.cpSaid, S.firstTouch = nil, S.store[0]
PUT_OK, PUT_ERR = false, "sa1_set_checkpoint_put: character 4 is a follower"
local C4 = { id = 4, kind = 0, title = "Sonic", spawnPos = C3.spawnPos, spawnYaw = 90, drawPos = Vector(1004, 2, 1) }
GSA1.Char = C4
M.run_hook("GSA1CharacterCreated", C4, "respawned", C3)
check(S.cpLine and string.find(S.cpLine, "put back into the new world: refused (sa1_set_checkpoint_put: character 4 is a "
    .. "follower)", 1, true) ~= nil and S.stats.refused == 1, "O6 a refused put: \"%s\"", tostring(S.cpLine))
PUT_OK = true

-- O7. gsa1_set_checkpoint 0: G-SA1's own spawn point back, nothing put
RunConsoleCommand("gsa1_set_checkpoint", "0")
M.frame(1 / 60)
check(C4.spawnPos.x == 0 and C4.spawnPos.z == 4 and C4.spawnYaw == 30, "O7 off: the spawn point is G-SA1's own again (%.0f "
    .. "%.0f %.0f)", C4.spawnPos.x, C4.spawnPos.y, C4.spawnPos.z)
local p1 = n_of("SetCheckpointPut")
local C5 = { id = 5, kind = 0, title = "Sonic", spawnPos = C4.spawnPos, spawnYaw = 30, drawPos = Vector(0, 0, 4) }
GSA1.Char = C5
M.run_hook("GSA1CharacterCreated", C5, "respawned", C4)
check(n_of("SetCheckpointPut") == p1, "O7 off: a respawn puts nothing")
RunConsoleCommand("gsa1_set_checkpoint", "1")
M.frame(1 / 60)
check(C5.spawnPos.x == 1004, "O7 on again: the checkpoint's place again (%.0f)", C5.spawnPos.x)

-- O8. another character kind has its own store
local K = { id = 6, kind = 3, title = "Knuckles", spawnPos = Vector(200, 200, 4), spawnYaw = 0, drawPos = Vector(200, 200, 4) }
GSA1.Char = K
M.run_hook("GSA1CharacterCreated", K, "switched to", C5)
M.frame(1 / 60)
check(S.store[3] == nil and K.spawnPos.x == 200 and O.UsedOf(cp1, d1) == false and S.orig.kind == 3,
    "O8 Knuckles (switched to): no store of his own, his own spawn point, Sonic's checkpoint not lit for him")
local p2 = n_of("SetCheckpointPut")
local K2 = { id = 7, kind = 3, title = "Knuckles", spawnPos = K.spawnPos, spawnYaw = 0, drawPos = Vector(200, 200, 4) }
GSA1.Char = K2
M.run_hook("GSA1CharacterCreated", K2, "respawned", K)
check(n_of("SetCheckpointPut") == p2 and S.store[0] ~= nil, "O8 his respawn puts no store; Sonic's is kept")
GSA1.Char = C5
M.run_hook("GSA1CharacterCreated", C5, "switched to", K2)

-- SWITCHES -------------------------------------------------------------------------------------------------------------------
-- the server realm: its own hooks and net, the real sh_objects / sv_objects and this feature
local SVR = setmetatable({ CLIENT = false, SERVER = true }, { __index = _G })
rawset(SVR, "_G", SVR)
local shooks = {}
rawset(SVR, "hook", {
    Add = function(ev, name, fn) shooks[ev] = shooks[ev] or {} shooks[ev][name] = fn end,
    Remove = function(ev, name) if shooks[ev] then shooks[ev][name] = nil end end,
    Run = function(ev, ...)
        local first
        for _, fn in pairs(shooks[ev] or {}) do
            local r = fn(...)
            if first == nil and r ~= nil then first = r end
        end
        return first
    end,
})
local snet = { out = {}, cur = nil, recv = {} }
local function sw_(k) return function(v) if snet.cur then snet.cur[#snet.cur + 1] = { k, v } end end end
rawset(SVR, "net", {
    Start = function(name) snet.cur = { name = name } end,
    WriteUInt = sw_("u"), WriteFloat = sw_("f"), WriteVector = sw_("v"), WriteBool = sw_("b"), WriteString = sw_("s"),
    Send = function(p) snet.cur.to = p snet.out[#snet.out + 1] = snet.cur snet.cur = nil end,
    Broadcast = function() snet.cur.to = "all" snet.out[#snet.out + 1] = snet.cur snet.cur = nil end,
    Receive = function(name, fn) snet.recv[name] = fn end,
    ReadUInt = function() return 0 end, ReadFloat = function() return 0 end, ReadVector = function() return Vector() end,
})
local scb = {}
rawset(SVR, "cvars", { AddChangeCallback = function(name, fn) scb[name] = fn end })
local players = {}
rawset(SVR, "player", { GetAll = function() return players end })
rawset(SVR, "concommand", { Add = function() end })
rawset(SVR, "util", { AddNetworkString = function() end, NetworkStringToID = function() return 1 end })
local function splayer(uid)
    return { uid = uid, GSA1Active = true, GSA1Kind = 0, UserID = function(s) return s.uid end, ChatPrint = function() end,
             Nick = function(s) return "player" .. s.uid end, IsPlayer = function() return true end }
end
players[1], players[2] = splayer(1), splayer(2)
rawset(SVR, "GSA1", {})
local function sload(rel)
    local src = host_read(root .. "/" .. rel)
    if not src then error("server: no file " .. rel) end
    local fn, err = host_load(src, "sv:" .. rel)
    if not fn then error(err) end
    setfenv(fn, SVR)
    return fn()
end
local ok_s, err_s = pcall(function()
    sload("gsa1/sh_config.lua")
    sload("gsa1/feat/sh_objects.lua")
    sload("gsa1/feat/sv_objects.lua")
    sload("gsa1/feat/sh_objstate.lua")
    sload("gsa1/feat/sv_objstate.lua")
end)
check(ok_s, "the server's files load (sh_config, sh_objects, sv_objects, sh_objstate, sv_objstate): %s", tostring(err_s or "ok"))
if not ok_s then return done() end
local SO, SS = rawget(SVR, "GSA1").Objects, rawget(SVR, "GSA1").ObjState
local function sent()
    local m = snet.out[#snet.out]
    if not m then return nil end
    return { flags = m[1] and m[1][2], id = m[2] and m[2][2], why = m[3] and m[3][2], to = m.to, name = m.name }
end
-- the server's switch entities (the same NetworkVars as the client's copies)
local function sent_(cls, pos, vars)
    local e = cent(cls, pos, vars)
    e.idx = e.idx + 1000
    return e
end
local ssw = sent_("gsa1_obj_switch", Vector(-500, 0, 0), { Kind = 0, SwitchId = 3, Timer = 60, Broken = false })
local sswt = sent_("gsa1_obj_switch", Vector(-900, 0, 0), { Kind = 2, SwitchId = 7, Timer = 120, Broken = false })
local by_idx = { [sw:EntIndex()] = ssw, [swt:EntIndex()] = sswt }
-- the client's report (gsa1_obj_ev) into the server's real handler, as player ply
local function carry(msg, ply)
    local r = {}
    for _, w in ipairs(msg) do r[#r + 1] = w[2] end
    local e = { index = r[2], kind = r[3], bits = r[4], age = r[5], pos = r[6], cause = r[7], att = r[8] }
    return SO.ServerEvent(ply, by_idx[r[1]], e)
end
local function to_client(m)
    if not m then return end
    deliver({ name = m.name, { "u", m[1][2] }, { "u", m[2][2] }, { "u", m[3][2] } })
end

-- O9. a press in Sonic's world: the objects feature's TOGGLE report
C5.drawPos = Vector(-500, 10, 0)
SW_ON, SW_CHANGED = 8, 8
local nsent = #cnet.out
M.frame(1 / 60)
local rep = cnet.out[#cnet.out]
check(#cnet.out == nsent + 1 and rep.name == O.NET.EV and rep[1][2] == sw:EntIndex() and rep[3][2] == O.EV.TOGGLE and
    rep[4][2] == 1 and rep[7][2] == O.CAUSE.BODY and S.pending[3] and S.pending[3].on == true and S.Has(S.View(), 3),
    "O9 switch ID 3 on in Sonic's world: one report gsa1_obj_ev (entity %s, kind TOGGLE %s, on, cause body), pending; "
    .. "this player's view has ID 3 on", tostring(rep and rep[1][2]), tostring(rep and rep[3][2]))
local sp0 = n_of("SetSwitchPut")
M.frame(1 / 60)
check(n_of("SetSwitchPut") == sp0, "O9 no put before the server answers (the world's own change stands)")

-- O10. the server: its check, the hook, the flags, the answer
local okp, whyp = carry(rep, players[1])
local m = sent()
check(okp == true and SS.sv.flags == 8 and m and m.flags == 8 and m.id == 3 and m.why == SS.WHY.PRESS and m.to == "all",
    "O10 the server's O.ServerEvent takes the press (%s), its hook GSA1ObjectSwitch merges ID 3: flags %s, sent to everyone",
    tostring(whyp or "ok"), tostring(m and m.flags))
to_client(snet.out[#snet.out])
check(S.flags == 8 and S.pending[3] == nil and last_of("SetSwitchPut")[2] == 8, "O10 the client takes the server's flags and "
    .. "puts them into its worlds (%s)", tostring(last_of("SetSwitchPut")[2]))
-- a press far from the switch: refused by the objects feature's check
local far = { name = O.NET.EV, { "u", sw:EntIndex() }, { "u", 0 }, { "u", O.EV.TOGGLE }, { "u", 0 }, { "f", 0 },
              { "v", Vector(-500, 300, 0) }, { "u", O.CAUSE.BODY }, { "v", Vector(-500, 300, 0) } }
local nout = #snet.out
local okf, whyf = carry(far, players[1])
check(okf == false and string.find(tostring(whyf), "from it", 1, true) ~= nil and SS.sv.flags == 8 and #snet.out == nout,
    "O10 a press reported 300 HU from the switch: refused by the objects feature (\"%s\"), the flags unchanged", tostring(whyf))
-- a second player's press of ID 5 merges by ID
local sw5 = sent_("gsa1_obj_switch", Vector(0, 900, 0), { Kind = 0, SwitchId = 5, Timer = 0, Broken = false })
SS.ServerPress(players[2], sw5, true, {})
check(SS.sv.flags == 40 and sent().flags == 40, "O10 another player's press of ID 5: the flags merged by ID (%s)",
    SS.FlagsText(SS.sv.flags))
to_client(snet.out[#snet.out])
check(S.flags == 40 and last_of("SetSwitchPut")[2] == 40, "O10 the client puts IDs 3 and 5")

-- O11. a press the server never answers goes back
SW_ON, SW_CHANGED = 40 + 2, 2
local swb = cent("gsa1_obj_switch", Vector(-500, 50, 0), { Kind = 0, SwitchId = 1, Timer = 0 })
O.Track(swb)
M.frame(1 / 60)
check(S.pending[1] and S.Has(S.View(), 1), "O11 ID 1 pressed: pending")
M.frame(1.0)
M.frame(0.7)
check(S.pending[1] == nil and S.stats.reverted == 1 and last_of("SetSwitchPut")[2] == 40 and
    log_has("the server did not take the press of switch ID 1 (on)") == 1,
    "O11 no answer in 1.5 s: back to the server's flags (put %s), a log line", tostring(last_of("SetSwitchPut")[2]))

-- O12. an echo of the flags is no press
local before = #cnet.out
SW_ON, SW_CHANGED = 40, 8
M.frame(1 / 60)
check(#cnet.out == before, "O12 a change that only agrees with the shared flags is not reported")

-- O13. a timer switch: on by a press, off by the server's clock; its own runout here is not reported
C5.drawPos = Vector(-900, 0, 0)
SW_ON, SW_CHANGED = 40 + 128, 128
M.frame(1 / 60)
rep = cnet.out[#cnet.out]
check(rep and rep[1][2] == swt:EntIndex() and rep[4][2] == 1, "O13 the timer switch (ID 7) pressed: reported")
local t0 = CurTime()
carry(rep, players[1])
to_client(snet.out[#snet.out])
check(SS.sv.flags == 168 and S.flags == 168 and SS.sv.timers["s7"] ~= nil, "O13 the server: ID 7 on, its timer %.2f s (120 "
    .. "steps)", SS.sv.timers["s7"] and (SS.sv.timers["s7"].at - t0) or -1)
SW_ON, SW_CHANGED = 40, 128
before = #cnet.out
M.frame(1 / 60)
check(#cnet.out == before and S.override[7] ~= nil and not S.Has(S.View(), 7) and S.stats.runouts == 1,
    "O13 its runout in this world: not reported, kept off here until the server's clock agrees")
SS.ServerPress(players[2], sw5, false, {})
to_client(snet.out[#snet.out])
check(S.Has(S.flags, 7) and not S.Has(last_of("SetSwitchPut")[2], 7), "O13 another change meanwhile: the put keeps ID 7 off "
    .. "here (the world ran out by itself)")
SS.ServerThink(t0 + 1.9)
check(SS.Has(SS.sv.flags, 7), "O13 1.9 s after the press: still on at the server")
SS.ServerThink(t0 + 2.1)
m = sent()
check(not SS.Has(SS.sv.flags, 7) and m.why == SS.WHY.TIMER and m.id == 7, "O13 2.1 s after: off by the server's clock, sent "
    .. "(why %s)", tostring(m.why))
to_client(snet.out[#snet.out])
check(S.override[7] == nil and not S.Has(S.flags, 7), "O13 the client: the server's off ends the runout's hold")

-- O14. each player's own (gsa1_sv_set_switch_shared 0)
RunConsoleCommand("gsa1_sv_set_switch_shared", "0")
local nmode = #snet.out
scb.gsa1_sv_set_switch_shared()
check(#snet.out == nmode + 2 and snet.out[#snet.out][3][2] == SS.WHY.MODE and snet.out[#snet.out].to == players[2],
    "O14 the mode changed: each player gets the flags of the new mode")
SS.ServerPress(players[1], ssw, true, {})
m = sent()
check(players[1].GSA1SwitchBits == 8 and (players[2].GSA1SwitchBits or 0) == 0 and m.to == players[1] and m.flags == 8,
    "O14 own: player 1's press of ID 3 is player 1's (%s), sent to player 1 only; player 2 has none", tostring(m.flags))
RunConsoleCommand("gsa1_sv_set_switch_shared", "1")
scb.gsa1_sv_set_switch_shared()

-- O15. a map cleanup turns every switch off; a joining client asks for the flags
shooks.PostCleanupMap.gsa1_objstate()
m = sent()
check(SS.sv.flags == 0 and m.flags == 0 and m.why == SS.WHY.RESET and m.to == "all", "O15 a map cleanup: every switch off, "
    .. "sent to everyone")
to_client(snet.out[#snet.out])
check(S.flags == 0 and last_of("SetSwitchPut")[2] == 0, "O15 the client puts 0")
local req = 0
for _, c in ipairs(cnet.out) do if c.name == S.NET_REQ then req = req + 1 end end
check(req == 1, "O15 the client asked for the flags once (%d)", req)
local nreq = #snet.out
snet.recv[SS.NET_REQ](0, players[2])
snet.recv[SS.NET_REQ](0, players[2])
check(#snet.out == nreq + 1 and sent().to == players[2] and sent().why == SS.WHY.SYNC, "O15 the server answers the request "
    .. "(once a second at most)")

-- O16. a new character gets the flags; a refused put is tried again
S.flags = 8
SWITCH_PUT_OK = false
local C6 = { id = 8, kind = 0, title = "Sonic", spawnPos = Vector(0, 0, 4), spawnYaw = 0, drawPos = Vector(0, 0, 4) }
GSA1.Char = C6
local sp1 = n_of("SetSwitchPut")
M.run_hook("GSA1CharacterCreated", C6, "respawned", C5)
check(n_of("SetSwitchPut") == sp1 + 1 and S.putDirty == true, "O16 a new character: the flags put (refused: no records yet)")
SWITCH_PUT_OK = true
M.frame(0.6)
check(S.putDirty == false and last_of("SetSwitchPut")[2] == 8, "O16 tried again at the next scan: put")

-- O17. the switch-drawn self-check, once
local swrec = O.tracked[sw:EntIndex()]
swrec.id = 501
LIVE, DRAWS = { 501, 0 }, 2
M.yaw = 180
M.view_origin = Vector(0, 0, 64)
local nd = n_of("ObjStateDraws")
M.frame(0.6)
check(n_of("ObjStateDraws") == nd and S.swSaid ~= true, "O17 the first scan with the switch live and in view: waits one more")
M.frame(0.6)
M.frame(0.6)
local want = "objects: self-check: switch drawn: 2 base and button draws captured"
check(n_of("ObjStateDraws") == nd + 1 and log_has(want) == 1 and S.swLine == want, "O17 then the line once: \"%s\"",
    tostring(S.swLine))

-- O19. the touched checkpoint removed (undo, a map cleanup): its store goes and the restart is G-SA1's own spawn point again;
-- a full update (the client re-makes the same entity) changes nothing
local C7 = { id = 9, kind = 0, title = "Sonic", spawnPos = Vector(0, 0, 4), spawnYaw = 0, drawPos = Vector(0, 0, 4) }
GSA1.Char = C7
M.run_hook("GSA1CharacterCreated", C7, "spawned")
M.frame(1 / 60)
check(S.store[0] ~= nil and C7.spawnPos.x == 1004, "O19 before: Sonic's store, his restart at checkpoint %d (%.0f)",
    cp1:EntIndex(), C7.spawnPos.x)
M.run_hook("EntityRemoved", cp1, true)
M.frame(1 / 60)
check(S.store[0] ~= nil and S.lit[0][cp1:EntIndex()] == true and C7.spawnPos.x == 1004, "O19 a full update: nothing is gone")
M.run_hook("EntityRemoved", cp1, false)
M.frame(1 / 60)
check(S.store[0] == nil and S.lit[0][cp1:EntIndex()] == nil and C7.spawnPos.x == 0 and C7.spawnPos.z == 4 and
    log_has("objects: checkpoint " .. cp1:EntIndex() .. " was removed: its restart is forgotten") == 1,
    "O19 removed: the store gone, not lit, the restart at G-SA1's own spawn point (%.0f %.0f %.0f)", C7.spawnPos.x,
    C7.spawnPos.y, C7.spawnPos.z)
local p3 = n_of("SetCheckpointPut")
local C8 = { id = 10, kind = 0, title = "Sonic", spawnPos = C7.spawnPos, spawnYaw = 0, drawPos = Vector(0, 0, 4) }
GSA1.Char = C8
M.run_hook("GSA1CharacterCreated", C8, "respawned", C7)
check(n_of("SetCheckpointPut") == p3, "O19 the next respawn puts nothing")

-- O18. the pure rules
check(S.Merge(0, 31, true) == 2147483648 and S.Merge(4294967295, 31, false) == 2147483647 and S.Merge(5, 40, true) == 5 and
    S.Has(2147483648, 31) and not S.Has(1, 32) and S.FlagsText(9) == "IDs 0, 3 on" and S.FlagsText(0) == "no switch ID on",
    "O18 the flags: ID 31 as an unsigned number, an ID over 31 ignored, the text")
check(math.abs(S.TimerSeconds(120) - 2) < 1e-9 and math.abs(S.TimerSeconds(0) - 5 / 60) < 1e-9,
    "O18 the timer: 120 steps = 2 s, under 5 = 5 steps")

return done()
