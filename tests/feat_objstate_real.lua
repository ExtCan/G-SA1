-- feat_objstate_real.lua: run by feat_objstate_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1,
-- opened by gmod13_open through tests/luajit_base.hpp); never by lua_host with tests/lua_mock.lua. 1.0.0-beta2, lane b2-o-state
-- (sadc docs/research/gsa1_100_b2.md 4.1; libsa1.h "SET host state"; the module's feature "objstate" 1, bind_objstate.cpp).
-- Globals from the test: OSREAL = { gdi, bsp, other_module, skip_put, addon_lua }, host_write, host_read, host_load (Garry's
-- Mod's lua_shared opens no loadstring), host_sleep, host_flat_floor, Vector, Angle. Returns checks, fails.
-- The negative controls: beta 1b2's DLL (feat_objstate_binding_test --module) fails the first check (no feature objstate);
-- --skip-put leaves out the checkpoint's put into the re-made world and the check of the character at the store's place fails;
-- and always, in the script, a Sonic re-made WITHOUT a put stays where he was made (the place comes from the put).
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
local function code(...) local r = { ... } return r[3], r[1], r[2] end

-- 1. the feature and its numbers
local F = gsa1 and gsa1.FEATURES or {}
local OS = gsa1 and gsa1.OBJSTATE or {}
check(type(gsa1) == "table" and F.objstate == 1 and type(gsa1.SetCheckpointGet) == "function" and
    type(gsa1.SetCheckpointPut) == "function" and type(gsa1.SetSwitchGet) == "function" and
    type(gsa1.SetSwitchPut) == "function" and type(gsa1.ObjStateDraws) == "function",
    "gsa1.FEATURES.objstate = %s (1: the SET host state) with its five calls, in Garry's Mod's LuaJIT %s, the module %s",
    tostring(F.objstate), tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION))
if F.objstate ~= 1 then
    info("not a module with the feature objstate: the rest is skipped")
    return checks, fails
end
check(OS.CP_KEEP_RINGS == 1 and OS.SWITCH_IDS == 32 and OS.CHECKPOINT_SIZE == 52, "gsa1.OBJSTATE: CP_KEEP_RINGS %s, "
    .. "SWITCH_IDS %s, CHECKPOINT_SIZE %s (libsa1's sa1_set_checkpoint)", tostring(OS.CP_KEEP_RINGS), tostring(OS.SWITCH_IDS),
    tostring(OS.CHECKPOINT_SIZE))

-- 2. the arguments as REAL Lua values (checked before anything else)
local GOOD = { stage = 0, minute = 0, second = 0, frame = 0, x = 0, y = 0, z = 0, ax = 0, ay = 0, az = 0 }
local function with(k, v)
    local t = {}
    for a, b in pairs(GOOD) do t[a] = b end
    t[k] = v
    return t
end
local c = {
    code(gsa1.SetCheckpointGet("x")), code(gsa1.SetCheckpointPut(1, "store")), code(gsa1.SetCheckpointPut(1, with("stage", 70000))),
    code(gsa1.SetCheckpointPut(1, with("second", 60))), code(gsa1.SetCheckpointPut(1, with("ax", 1.5))),
    code(gsa1.SetCheckpointPut(1, with("x", 0 / 0))), code(gsa1.SetCheckpointPut(1, GOOD, "yes")),
    code(gsa1.SetSwitchGet(0)), code(gsa1.SetSwitchPut(-1)), code(gsa1.SetSwitchPut(4294967296)),
    code(gsa1.SetSwitchPut(1.5)), code(gsa1.ObjStateDraws(1, 0, 0, 0, 0)), code(gsa1.ObjStateDraws(1, 0, 0, 0, 5000)),
}
local allbad = true
local list = {}
for i, v in ipairs(c) do
    allbad = allbad and v == "bad_argument"
    list[i] = tostring(v)
end
check(allbad and #c == 13, "refused as real Lua values (\"bad_argument\"): Get(\"x\"), Put(1, a string), stage 70000, second 60, "
    .. "angle 1.5, x NaN, keep_rings \"yes\", SwitchGet(0), SwitchPut(-1 / 2^32 / 1.5), Draws r 0 / 5000 (%s)",
    table.concat(list, " "))

if (OSREAL.gdi or "") == "" then
    local c9 = code(gsa1.SetSwitchPut(8))
    check(c9 == "not_ready", "a good SwitchPut(8) without the disc: \"%s\"", tostring(c9))
    info("no disc (--gdi / SA1_TEST_GDI): the world part is skipped")
    return checks, fails
end

-- 3. the disc, a flat floor
gsa1.Init()
local st, smsg = "loading", ""
for _ = 1, 120000 do
    st, smsg = gsa1.InitPoll()
    if st ~= "loading" then break end
    host_sleep(1)
end
if not check(st == "ready", "the disc through gsa1.Init / InitPoll: %s %s", tostring(st), tostring(smsg)) then return checks, fails end
if OSREAL.other_module then
    info("another module under test: its session has no floor of this test's; the world part is skipped")
    return checks, fails
end
local map = host_read(OSREAL.bsp or "")
if not map then
    check(false, "gm_construct at %s (the world needs a map first)", tostring(OSREAL.bsp))
    return checks, fails
end
local wok, wmsg = gsa1.WorldLoadData(map, "gm_construct")
map = nil
check(wok == true, "gsa1.WorldLoadData(gm_construct): %s", tostring(wmsg))
local fok, fmsg = host_flat_floor()
if not check(fok, "a flat SOLID floor (%s)", tostring(fmsg)) then return checks, fails end

local A0 = Angle(0, 0, 0)
local ST = {}
local function tick(id, n)
    for _ = 1, n do gsa1.Tick(id, 0, 0, 0, 0, 1 / 30) end
end
local function pos(id)
    local s = gsa1.GetState(id, ST)
    return s and Vector(s.x, s.y, s.z) or nil
end
local function rings(id)
    local x = gsa1.StateEx and gsa1.StateEx(id, {}) or {}
    return tonumber(x.rings)
end
local function dist(a, b)
    if not (a and b) then return math.huge end
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- 4. chunk B in this build? Its code (the restore 8C064EB2, the Save Point, the flag setter 8C067D64, the switch) decides whether
-- the four calls work at all ("B did not land in this build" otherwise); the catalogue's rows 14 .. 24 decide whether the objects
-- can be placed (lane b2-o-lib makes them available once B landed)
local inf = gsa1.ObjectInfo()
local rows_avail = type(inf) == "table" and inf[14] and inf[14].available and inf[15] and inf[15].available and inf[16] and
    inf[16].available
local s0 = gsa1.Create(0, Vector(0, 0, 4), 0, nil, 10)
if not check(s0 ~= nil, "a Sonic on the floor (%s)", tostring(s0)) then return checks, fails end
tick(s0, 2)
local rid = gsa1.SetAdd(9, Vector(900, 900, 0), A0, 0, 0, 0, 300, 1, { kinds = 1 })     -- (a record: the host state lives there)
tick(s0, 2)
local g0, m0, c0 = gsa1.SetCheckpointGet(s0)
if c0 == "unsupported" and string.find(tostring(m0), "B did not land", 1, true) then
    -- the refusal path (B not in this build): every call refused with libsa1's reason, the rows not available
    local c2, _, m2 = code(gsa1.SetCheckpointPut(s0, GOOD))
    local c3, _, m3 = code(gsa1.SetSwitchGet(s0))
    local c4, _, m4 = code(gsa1.SetSwitchPut(8))
    check(c2 == "unsupported" and c3 == "unsupported" and c4 == "unsupported" and
        string.find(tostring(m4), "B did not land", 1, true) ~= nil and not rows_avail,
        "chunk B is not in this build: the four calls refused (%s %s %s %s) with \"%s\"; the catalogue's rows 14..16 not "
        .. "available", tostring(c0), tostring(c2), tostring(c3), tostring(c4), tostring(m0))
    if rid then gsa1.SetRemove(rid) end
    gsa1.Destroy(s0)
    return checks, fails
end
check(type(g0) == "table" and g0.valid == 0, "chunk B's code is in this build: gsa1.SetCheckpointGet answers in a world with "
    .. "records (valid %s: no touch yet)", tostring(g0 and g0.valid or m0))
local on0, ch0 = gsa1.SetSwitchGet(s0)
check(on0 == 0 and ch0 == 0, "gsa1.SetSwitchGet: no switch ID on, none changed (%s, %s)", tostring(on0), tostring(ch0))
-- the put on its own: a store at a place of the test's, into Sonic's world: the game's restore puts him there with 0 rings
local here = Vector(600, -600, 4)
local okh = true
if OSREAL.skip_put then
    info("--skip-put: no put of the store at (600, -600)")
else
    okh = gsa1.SetCheckpointPut(s0, { stage = 0, minute = 0, second = 0, frame = 0, x = here.x, y = here.y, z = here.z,
                                       ax = 0, ay = 0, az = 0 })
end
tick(s0, 30)
check(okh == true and dist(pos(s0), here) < 48 and rings(s0) == 0, "gsa1.SetCheckpointPut of a store at (600, -600): the game's "
    .. "own restore 8C064EB2 puts Sonic there (%.0f HU from it, made 849 HU away) with %s rings (made with 10)", dist(pos(s0), here),
    tostring(rings(s0)))
-- the switch flags put on their own: written by ID into his world (not his world's own change)
local okw = gsa1.SetSwitchPut(8)
tick(s0, 2)
local on1, ch1 = gsa1.SetSwitchGet(s0)
gsa1.SetSwitchPut(0)
tick(s0, 2)
local on2 = gsa1.SetSwitchGet(s0)
check(okw == true and on1 == 8 and ch1 == 0 and on2 == 0, "gsa1.SetSwitchPut(8): ID 3 on in his world (%s, changed %s: libsa1's "
    .. "write through the game's 8C067D64 is not his world's own change); SetSwitchPut(0): off (%s)", tostring(on1),
    tostring(ch1), tostring(on2))
if rid then gsa1.SetRemove(rid) end
gsa1.Destroy(s0)
if not rows_avail then
    info("the catalogue's rows 14..16 are not available in this libsa1 build yet (chunk B's code is in; lane b2-o-lib makes "
        .. "them available): the touch of a checkpoint and the press of a switch wait for them (%s, %s, %s)",
        tostring(inf[14] and inf[14].available), tostring(inf[15] and inf[15].available), tostring(inf[16] and inf[16].available))
    return checks, fails
end
info("chunk B is in this libsa1 build: types 14 (O Save Point) %s, 15 (O SWITCH) %s, 16 (O LINE RING) %s", tostring(inf[14].available),
    tostring(inf[15].available), tostring(inf[16].available))
-- 5. CHECKPOINT: a Sonic on a checkpoint touches it; the store read back
local s1 = gsa1.Create(0, Vector(-2000, -2000, 4), 0)
if not check(s1 ~= nil, "Sonic made on the floor (%s)", tostring(s1)) then return checks, fails end
tick(s1, 30)
local p1 = pos(s1)
local cpid, cperr = gsa1.SetAdd(14, Vector(p1.x, p1.y, p1.z - 4), A0, 0, 0, 0, 301, 1)
check(cpid ~= nil, "a Checkpoint at Sonic's feet: gsa1.SetAdd(14) %s", tostring(cpid or cperr))
local store, firstcode, pairs_n = nil, nil, 0
local GET = {}
for i = 1, 120 do
    tick(s1, 1)
    local g, m, cd = gsa1.SetCheckpointGet(s1, GET)
    if i == 1 then firstcode = g and "ok" or cd end
    if g and g.valid == 1 then
        store = { valid = g.valid, stage = g.stage, minute = g.minute, second = g.second, frame = g.frame, x = g.x, y = g.y,
                  z = g.z, ax = g.ax, ay = g.ay, az = g.az, record = g.record, step = g.step }
        pairs_n = i
        break
    end
end
check(store ~= nil and dist(Vector(store.x, store.y, store.z), p1) < 64 and store.record > 0 and store.step > 0,
    "the game's O Save Point touched: gsa1.SetCheckpointGet reads the store back (valid, stage %s, clock %s'%s\"%s, at %.0f %.0f "
    .. "%.0f, %.0f HU from Sonic, record %s, step %s) after %d pairs", tostring(store and store.stage), tostring(store and store.minute),
    tostring(store and store.second), tostring(store and store.frame), store and store.x or 0, store and store.y or 0,
    store and store.z or 0, store and dist(Vector(store.x, store.y, store.z), p1) or -1, tostring(store and store.record),
    tostring(store and store.step), pairs_n)
if not store then return checks, fails end
local g2 = gsa1.SetCheckpointGet(s1, {})
check(g2 and g2.valid == 1 and g2.record == store.record and g2.step == store.step, "read again: the same store (no new touch "
    .. "while Sonic stays on the lit checkpoint)")

-- 6. the world re-made (a new Sonic far away), the store put back: the character at the store's place, 0 rings
gsa1.Destroy(s1)
local made = Vector(1500, 1500, 4)
local s2 = gsa1.Create(0, made, 0, nil, 10)
tick(s2, 2)
local r_before = rings(s2)
local okput, perr = true, nil
if OSREAL.skip_put then
    info("--skip-put: no put into the re-made world")
else
    okput, perr = gsa1.SetCheckpointPut(s2, store)
end
tick(s2, 30)
local p2 = pos(s2)
local sp = Vector(store.x, store.y, store.z)
check(okput == true and dist(p2, sp) < 48 and rings(s2) == 0,
    "the re-made world (a new Sonic made %.0f HU away with %s rings) after gsa1.SetCheckpointPut %s: at the store's place (%.0f "
    .. "HU from it), %s rings (the game's own restore 8C064EB2)", dist(made, sp), tostring(r_before), okput == true and "true" or
    tostring(perr), dist(p2, sp), tostring(rings(s2)))
gsa1.Destroy(s2)

-- 6b. keep_rings: the rings the restore takes are given back (SA1_SET_CP_KEEP_RINGS)
local s3 = gsa1.Create(0, Vector(1500, -1500, 4), 0, nil, 10)
tick(s3, 2)
local okk = gsa1.SetCheckpointPut(s3, store, true)
tick(s3, 30)
check(okk == true and dist(pos(s3), sp) < 48 and rings(s3) == 10, "keep_rings true: at the store's place (%.0f HU) with %s rings",
    dist(pos(s3), sp), tostring(rings(s3)))
gsa1.Destroy(s3)

-- 6c. the in-script negative control: a re-made Sonic WITHOUT the put stays where he was made
local made4 = Vector(-1500, 1500, 4)
local s4 = gsa1.Create(0, made4, 0, nil, 10)
tick(s4, 32)
check(dist(pos(s4), sp) > 1000 and dist(pos(s4), made4) < 48 and rings(s4) == 10,
    "the control: a Sonic re-made without the put stays where he was made (%.0f HU from the store, %s rings)", dist(pos(s4), sp),
    tostring(rings(s4)))
gsa1.Destroy(s4)
gsa1.SetRemove(cpid)

-- 7. SWITCH: a Sonic lands on a Switch (ID 3, push kind): its ID on in his world; a re-made world takes it with the put and its
-- Switch Ring Line of ID 3 puts its rings out
local swp = Vector(3000, -3000, 0)
local swid, swerr = gsa1.SetAdd(15, swp, A0, 1, 3, 60, 401, 1)
local s5 = gsa1.Create(0, Vector(swp.x, swp.y, 48), 0)
check(swid ~= nil and s5 ~= nil, "a Switch (kind push, ID 3) and a Sonic above it: %s, %s", tostring(swid or swerr), tostring(s5))
local on5, ch5, seen_pair = 0, 0, 0
for i = 1, 90 do
    tick(s5, 1)
    local on, ch = gsa1.SetSwitchGet(s5)
    if type(on) == "number" and bit.band(on, 8) ~= 0 then
        on5, ch5, seen_pair = on, ch, i
        break
    end
end
local on5b, ch5b = gsa1.SetSwitchGet(s5)
check(bit.band(on5, 8) ~= 0 and bit.band(ch5, 8) ~= 0 and ch5b == 0, "Sonic lands on the game's O SWITCH: gsa1.SetSwitchGet: on "
    .. "%08X, changed %08X (his world's own press) after %d pairs; read again: changed %s (cleared)", on5, ch5, seen_pair,
    tostring(ch5b))
-- the ring line of ID 3 and a new world far from the switch
local lp = Vector(-3000, 3000, 24)
local lineid, lerr = gsa1.SetAdd(16, lp, A0, 40, 0, 0, 402, 1, { wx = 3 })
local s6 = gsa1.Create(0, Vector(lp.x - 120, lp.y, 4), 0)
tick(s6, 20)
local on6, ch6 = gsa1.SetSwitchGet(s6)
gsa1.Render(s6, 1)
local d0, k0 = gsa1.ObjStateDraws(s6, lp.x, lp.y, lp.z, 400)
check(lineid ~= nil and on6 == 0 and ch6 == 0, "a Switch Ring Line of ID 3 (%s) by a new Sonic far from the switch: his world's "
    .. "flags %s before a put; the line's object draws near it: %s (%s primitives)", tostring(lineid or lerr), tostring(on6),
    tostring(d0), tostring(k0))
local okp = gsa1.SetSwitchPut(on5)
local d1, k1, on7 = 0, 0, nil
for _ = 1, 30 do
    tick(s6, 1)
    gsa1.Render(s6, 1)
    d1, k1 = gsa1.ObjStateDraws(s6, lp.x, lp.y, lp.z, 400)
    if (k1 or 0) > (k0 or 0) then break end
end
on7 = gsa1.SetSwitchGet(s6)
check(okp == true and type(on7) == "number" and bit.band(on7, 8) ~= 0, "gsa1.SetSwitchPut(%08X): the re-made world takes ID 3 (its "
    .. "flags %s)", on5, tostring(on7))
check((k1 or 0) > (k0 or 0), "its Switch Ring Line reads the flag: the object draws near it %s -> %s primitives (%s draws: the "
    .. "rings out)", tostring(k0), tostring(k1), tostring(d1))
-- off again by the host: the line's rings go
gsa1.SetSwitchPut(0)
tick(s6, 20)
local on8 = gsa1.SetSwitchGet(s6)
check(type(on8) == "number" and bit.band(on8, 8) == 0, "gsa1.SetSwitchPut(0): ID 3 off in the re-made world (%s)", tostring(on8))

-- 8. the switch's own draws (the self-check "switch drawn"): with a Sonic next to the switch, the object draws at it
local s7 = gsa1.Create(0, Vector(swp.x + 150, swp.y, 4), 0)
tick(s7, 20)
gsa1.Render(s7, 1)
local sd, sk = gsa1.ObjStateDraws(s7, swp.x, swp.y, swp.z + 8, 64)
info("the switch's base and button: %s object draws (%s primitives) within 64 HU of it in a Sonic's render (the self-check line "
    .. "\"switch drawn\"; 8C638DEC's runtime draw, lane b2-o-lib)", tostring(sd), tostring(sk))
check(type(sd) == "number" and type(sk) == "number", "gsa1.ObjStateDraws answers on a real render (%s, %s)", tostring(sd), tostring(sk))

gsa1.SetClear()
for _, id in ipairs({ s5, s6, s7 }) do gsa1.Destroy(id) end
gsa1.SetSwitchPut(0)

-- 9. THE ADDON'S OWN FILES on the real module: feat/sh_objstate.lua and feat/cl_objstate.lua loaded from addon/lua, with stand-ins
-- only for the Garry's Mod globals they touch (no server here: a client's own flags), drive the calls themselves: their touch,
-- their respawn's put, their switch flags and both self-check lines, the numbers from the real module
local function addon_file(rel)
    local src = host_read((OSREAL.addon_lua or "") .. "/" .. rel)
    if not src then return nil, "no file " .. rel end
    return host_load(src, "@" .. rel)
end
local VMT = {}
VMT.__index = VMT
local function V(x, y, z)
    if type(x) ~= "number" and x then return setmetatable({ x = x.x, y = x.y, z = x.z }, VMT) end
    return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, VMT)
end
function VMT:SetUnpacked(x, y, z) self.x, self.y, self.z = x, y, z end
local clock = 1000
local CVS = {}
local function cvobj(v) return { v = tostring(v), GetBool = function(s) return (tonumber(s.v) or 0) ~= 0 end,
                                  GetInt = function(s) return math.floor(tonumber(s.v) or 0) end } end
local LOGS, HOOKS = {}, {}
local env = setmetatable({}, { __index = _G })
env.CLIENT, env.SERVER = true, false
env.Vector = V
-- Garry's Mod's own math.Clamp (plain LuaJIT's math has none)
env.math = setmetatable({ Clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end }, { __index = math })
env.SysTime = function() return clock end
env.IsValid = function(x) return x ~= nil and x ~= false end
env.hook = { Add = function(ev, name, fn) HOOKS[ev] = HOOKS[ev] or {} HOOKS[ev][name] = fn end }
env.net = { Receive = function() end }
env.util = { NetworkStringToID = function() return 0 end }
local EYE = V(0, 0, 64)              -- the view: 400 HU in front of the switch of the press below (set there), looking at it
env.EyePos = function() return EYE end
env.EyeAngles = function() return { Forward = function() return V(-1, 0, 0) end } end
env.GSA1 = { CONVARS = {}, mod = gsa1,
    ConVar = function(name, default) CVS[name] = cvobj(default) return CVS[name] end,
    HasFeature = function(name, v) return (tonumber(gsa1.FEATURES[name]) or 0) >= (v or 1) end,
    Log = function(kind, fmt, ...) LOGS[#LOGS + 1] = kind .. " " .. string.format(fmt, ...) end }
-- --skip-put (the negative control) here too: the addon's put answers true and never reaches the module, so its self-check line
-- still says "yes" and only the measured rings of the new Sonic below can fail (his place comes from the spawn point as well)
if OSREAL.skip_put then
    env.gsa1 = setmetatable({ SetCheckpointPut = function() return true end }, { __index = gsa1 })
end
local ok9, err9 = pcall(function()
    for _, rel in ipairs({ "gsa1/feat/sh_objstate.lua", "gsa1/feat/cl_objstate.lua" }) do
        local fn, e = addon_file(rel)
        if not fn then error(e) end
        setfenv(fn, env)
        fn()
    end
end)
if not check(ok9, "the addon's feat/sh_objstate.lua and cl_objstate.lua load from %s: %s", tostring(OSREAL.addon_lua),
    tostring(err9 or "ok")) then return checks, fails end
local AS = env.GSA1.ObjState
local OBJ = { tracked = {} }
env.GSA1.Objects = OBJ
local nent = 500
local function track(cls, at, objid, vars)
    nent = nent + 1
    local e = { idx = nent, at = at, vars = vars or {} }
    function e:GetClass() return cls end
    function e:GetPos() return V(self.at.x, self.at.y, self.at.z) end
    function e:EntIndex() return self.idx end
    for k, v in pairs(e.vars) do e["Get" .. k] = function(s) return s.vars[k] end end
    OBJ.tracked[nent] = { ent = e, idx = nent, id = objid }
    return e
end
local function frames(n, ids)
    for _ = 1, n do
        for _, id in ipairs(ids) do
            gsa1.Tick(id, 0, 0, 0, 0, 1 / 30)
            gsa1.Render(id, 1)
        end
        clock = clock + 1 / 30
        AS.Think(clock)
    end
end
-- the touch, through the addon
local a1 = gsa1.Create(0, Vector(-2400, 2400, 4), 0, nil, 10)
tick(a1, 30)
local pa = pos(a1)
local acp = gsa1.SetAdd(14, Vector(pa.x, pa.y, pa.z - 4), A0, 0, 0, 0, 601, 1)
local ecp = track("gsa1_obj_checkpoint", V(pa.x, pa.y, pa.z - 4), acp)
local C = { id = a1, kind = 0, title = "Sonic", spawnPos = V(-2400, 2400, 4), spawnYaw = 0, drawPos = V(pa.x, pa.y, pa.z),
            drawYaw = 45 }
env.GSA1.Char = C
HOOKS.GSA1CharacterCreated.gsa1_objstate(C, "spawned")
frames(40, { a1 })
local ast = AS.store[0]
check(ast and ast.ent == ecp:EntIndex() and AS.lit[0][ecp:EntIndex()] and math.abs(C.spawnPos.x - ast.x) < 1 and
    dist(Vector(ast.x, ast.y, ast.z), pa) < 64,
    "the addon's own poll (cl_objstate.lua S.Think) read the real store after the touch: checkpoint %s lit for Sonic, his "
    .. "spawn point moved to it (%.0f %.0f %.0f)", tostring(ast and ast.ent), C.spawnPos.x, C.spawnPos.y, C.spawnPos.z)
-- the respawn, as GSA1.Respawn makes it: a new character at C.spawnPos, then GSA1CharacterCreated "respawned"
gsa1.Destroy(a1)
local a2 = gsa1.Create(0, Vector(C.spawnPos.x, C.spawnPos.y, C.spawnPos.z), C.spawnYaw, nil, 10)
local C2 = { id = a2, kind = 0, title = "Sonic", spawnPos = C.spawnPos, spawnYaw = C.spawnYaw, drawPos = V(C.spawnPos),
             drawYaw = 45 }
env.GSA1.Char = C2
HOOKS.GSA1CharacterCreated.gsa1_objstate(C2, "respawned", C)
frames(30, { a2 })
local want = "objects: self-check: checkpoint " .. tostring(ecp:EntIndex()) .. ": store read back (valid, stage " ..
    tostring(ast and ast.stage) .. ") after a touch; put back into the new world: yes"
local seen_line = false
for _, l in ipairs(LOGS) do if l == "objects " .. want then seen_line = true end end
check(seen_line and rings(a2) == 0 and dist(pos(a2), Vector(ast.x, ast.y, ast.z)) < 48,
    "the addon's respawn put (cl_objstate.lua S.PutStore through the real gsa1.SetCheckpointPut): the new Sonic at the store's "
    .. "place with %s rings (made with 10: the game's restore took them); the self-check line \"%s\"", tostring(rings(a2)),
    tostring(AS.cpLine))
gsa1.Destroy(a2)
gsa1.SetRemove(acp)
-- a switch press, through the addon (no server here: the client's own flags, put into every world)
local swq = Vector(2600, 2600, 0)
EYE = V(swq.x + 400, swq.y, 64)
local asw = gsa1.SetAdd(15, swq, A0, 1, 6, 60, 602, 1)
local esw = track("gsa1_obj_switch", V(swq.x, swq.y, swq.z), asw, { SwitchId = 6, Kind = 1, Timer = 60 })
local b1 = gsa1.Create(0, Vector(swq.x, swq.y, 48), 0)
local CB = { id = b1, kind = 0, title = "Sonic", spawnPos = V(swq.x, swq.y, 48), spawnYaw = 0, drawPos = V(swq.x, swq.y, 0),
             drawYaw = 0 }
env.GSA1.Char = CB
HOOKS.GSA1CharacterCreated.gsa1_objstate(CB, "spawned")
-- (up to 4 s of frames: the press, then the switch live in two of the addon's 0.5 s scans before its self-check)
for _ = 1, 120 do
    frames(1, { b1 })
    if AS.swLine and AS.lastSwitchPut and AS.Has(AS.lastSwitchPut, 6) then break end
end
check(AS.Has(AS.flags, 6) and AS.lastSwitchPut ~= nil and AS.Has(AS.lastSwitchPut, 6), "the addon read its world's press of the "
    .. "switch (ID 6, cl_objstate.lua poll through the real gsa1.SetSwitchGet) and put the flags (%s)", AS.FlagsText(AS.flags))
local swl = AS.swLine
check(swl ~= nil and string.match(swl, "^objects: self%-check: switch drawn: %d+ base and button draws captured$") ~= nil,
    "the addon's switch-drawn self-check from the real render: \"%s\"", tostring(swl))
-- a re-made world far away with a Switch Ring Line of ID 6: it takes the flags (the addon puts them at its creation)
local lq = Vector(-2600, -2600, 24)
local aline = gsa1.SetAdd(16, lq, A0, 40, 0, 0, 603, 1, { wx = 6 })
local b2 = gsa1.Create(0, Vector(lq.x - 120, lq.y, 4), 0)
local CB2 = { id = b2, kind = 0, title = "Sonic", spawnPos = V(lq.x - 120, lq.y, 4), spawnYaw = 0, drawPos = V(lq.x - 120, lq.y, 0) }
env.GSA1.Char = CB2
HOOKS.GSA1CharacterCreated.gsa1_objstate(CB2, "switched to", CB)
gsa1.Destroy(b1)
frames(30, { b2 })
local onq = gsa1.SetSwitchGet(b2)
local dq, kq = gsa1.ObjStateDraws(b2, lq.x, lq.y, lq.z, 400)
check(type(onq) == "number" and bit.band(onq, 64) ~= 0 and (kq or 0) > 0, "the re-made world has ID 6 on (%s) and its Switch Ring "
    .. "Line's rings are out (%s primitives in %s draws)", tostring(onq), tostring(kq), tostring(dq))
gsa1.SetClear()
gsa1.Destroy(b2)
gsa1.SetSwitchPut(0)
return checks, fails
