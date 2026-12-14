-- feat_objects_real.lua: run by feat_objects_gm_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1,
-- opened by gmod13_open through tests/luajit_base.hpp); never by lua_host with tests/lua_mock.lua. 1.0.0-beta2, lane b2-o-gsa1
-- (sadc docs/research/gsa1_100_set.md 11.3: gsa1.SetAdd / SetUpdate with opts, feature "objects" 4). Globals from the test:
-- OBJREAL = { gdi, bsp, other_module, addon_lua }, host_write, host_read, host_load (Garry's Mod's lua_shared opens no
-- loadstring), host_sleep, host_flat_floor, Vector, Angle. Returns checks, fails. Section 8 loads the addon's own
-- feat/sh_objects.lua and cl_objects.lua from OBJREAL.addon_lua.
-- The negative control: the same script with build/release_1.0.0-beta1b2's DLL (feat_objects_gm_binding_test --module) fails at
-- its first checks (feature "objects" 3, no SET catalogue, opts never read).
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
-- A_STRICT: the SET catalogue's 100-A types (5 .. 13) must be available in libsa1 (lane b2-o-lib's marker b2-o-lib-a.done:
-- chunk A landed and its rows made available). B_STRICT: 14 .. 24 (b2-o-lib.done)
local A_STRICT, B_STRICT = true, true           -- b2-o-lib-a.done (2026-12-06 15:11:41), b2-o-lib.done (16:33:57)

-- 1. the feature and its numbers
local F = gsa1 and gsa1.FEATURES or {}
check(type(gsa1) == "table" and type(gsa1.SetAdd) == "function" and F.objects == 4,
    "gsa1.FEATURES.objects = %s (4: the SET catalogue, set 11.3) in Garry's Mod's LuaJIT %s, the module %s", tostring(F.objects),
    tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION))
local OB = gsa1 and gsa1.OBJECTS or {}
check(OB.CATALOGUE == 1 and OB.C_CUBE == 5 and OB.SPRING == 9 and OB.O_JPANEL == 13 and OB.O_SAVE_POINT == 14 and
    OB.ROCKET_H == 21 and OB.ROCKET_VS == 24 and OB.TYPE_COUNT == 28 and OB.REC_RAW_X == 1 and OB.REC_RAW_Y == 2 and
    OB.REC_RAW_Z == 4 and OB.SCL_POINT == 1 and OB.OTHER_WINDOW_MAX == 256 and OB.MAX_TYPE == 64,
    "gsa1.OBJECTS: CATALOGUE %s, SPRING %s, ROCKET_VS %s, TYPE_COUNT %s, REC_RAW_X/Y/Z %s/%s/%s, SCL_POINT %s, "
    .. "OTHER_WINDOW_MAX %s", tostring(OB.CATALOGUE), tostring(OB.SPRING), tostring(OB.ROCKET_VS), tostring(OB.TYPE_COUNT),
    tostring(OB.REC_RAW_X), tostring(OB.REC_RAW_Y), tostring(OB.REC_RAW_Z), tostring(OB.SCL_POINT), tostring(OB.OTHER_WINDOW_MAX))
if F.objects ~= 4 then
    info("not the SET catalogue's module (feature objects %s): the rest is skipped", tostring(F.objects))
    return checks, fails
end

-- 2. the arguments as REAL Lua values (no disc needed: they are checked first)
local P0, A0 = Vector(0, 0, 0), Angle(0, 0, 0)
local function code(...) local r = { ... } return r[3], r[1], r[2] end
local c1 = code(gsa1.SetAdd(16, P0, A0, 10, 0, 0, 3, 1, { wx = 70000 }))
local c2 = code(gsa1.SetAdd(16, P0, A0, 10, 0, 0, 3, 1, { kinds = 512 }))
local c3 = code(gsa1.SetAdd(16, P0, A0, 10, 0, 0, 3, 1, { wy = 1.5 }))
local c4 = code(gsa1.SetAdd(9, P0, A0, 0, 5, 0, 3, 1, "opts"))
local c5 = code(gsa1.SetAdd(65, P0, A0, 0, 0, 0, 3))
local c6 = code(gsa1.SetUpdate(1, P0, A0, 0, 0, 0, { wz = -1 }))
local c7 = code(gsa1.SetConfig({ other_window = 257 }))
local c8 = code(gsa1.SetConfig({ other_window = 0 }))
check(c1 == "bad_argument" and c2 == "bad_argument" and c3 == "bad_argument" and c4 == "bad_argument" and
    c5 == "bad_argument" and c6 == "bad_argument" and c7 == "bad_argument" and c8 == "bad_argument",
    "refused as real Lua values (\"bad_argument\"): opts {wx = 70000}, {kinds = 512}, {wy = 1.5}, opts a string, type 65, "
    .. "SetUpdate's {wz = -1}, SetConfig other_window 257 and 0 (%s %s %s %s %s %s %s %s)", tostring(c1), tostring(c2),
    tostring(c3), tostring(c4), tostring(c5), tostring(c6), tostring(c7), tostring(c8))

if (OBJREAL.gdi or "") == "" then
    local c9 = code(gsa1.SetAdd(9, P0, A0, 0, 5, 0, 3, 1, { kinds = 1 }))
    check(c9 == "not_ready", "good opts {kinds = 1} without the disc: \"%s\"", tostring(c9))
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
if OBJREAL.other_module then
    info("another module under test: its session has no floor of this test's; the world part is skipped")
    return checks, fails
end
-- (a character is made in a loaded world: gm_construct's, then a flat SOLID floor under the test's characters)
local map = host_read(OBJREAL.bsp or "")
if not map then
    info("no gm_construct at %s: the world part is skipped", tostring(OBJREAL.bsp))
    return checks, fails
end
local wok, wmsg = gsa1.WorldLoadData(map, "gm_construct")
map = nil
check(wok == true, "gsa1.WorldLoadData(gm_construct): %s", tostring(wmsg))
local fok, fmsg = host_flat_floor()
if not check(fok, "a flat SOLID floor (%s)", tostring(fmsg)) then return checks, fails end

-- 4. ObjectInfo: the catalogue, the types available as libsa1 says
local inf = gsa1.ObjectInfo()
local na, nb = 0, 0
for t = 5, 13 do if inf[t] and inf[t].available then na = na + 1 end end
for t = 14, 24 do if inf[t] and inf[t].available then nb = nb + 1 end end
check(type(inf) == "table" and inf.count == 28 and inf[9] and inf[9].scl_kind == 0 and inf[21] and inf[21].scl_kind == 1 and
    inf[16] and inf[16].raw_axes == 1 and inf[19] and inf[19].raw_axes == 2 and inf[20] and inf[20].raw_axes == 4,
    "gsa1.ObjectInfo: %s types; SPRING scl game, Rocket H a point, O LINE RING raw x, O IRONB raw y, O FeBJG raw z; 100-A "
    .. "available %d of 9, 100-B %d of 11", tostring(inf and inf.count), na, nb)
if A_STRICT then check(na == 9, "100-A is real in this libsa1: %d of 9 types available", na) end
if B_STRICT then check(nb == 11, "100-B is real in this libsa1: %d of 11 types available", nb) end
if not (inf[9] and inf[9].available) then
    local cu = code(gsa1.SetAdd(9, P0, A0, 0, 5, 0, 3, 1, { kinds = 1 }))
    check(cu == "unsupported", "SPRING is not available in this libsa1 build yet: SetAdd says \"%s\"", tostring(cu))
    info("100-A is not real in this libsa1 build yet: the spring's world part waits for it")
    return checks, fails
end

-- 5. a Spring under Sonic launches him (the game's own SPRING in his world); a Spring for Knuckles only (opts.kinds = 8)
-- under another Sonic does not; SetUpdate's opts making it Sonic's (kinds = 1) does
local ST = {}
local function zmax(id, pairs_n)
    local best, z0 = -math.huge, nil
    for _ = 1, pairs_n do
        gsa1.Tick(id, 0, 0, 0, 0, 1 / 30)
        local s = gsa1.GetState(id, ST)
        if s then
            z0 = z0 or s.z
            if s.z > best then best = s.z end
        end
    end
    return best, z0
end
local cerr = nil
local function sonic_at(x, y)
    local id, e = gsa1.Create(0, Vector(x, y, 4), 0)
    if not id then
        cerr = cerr or e
        return nil
    end
    for _ = 1, 30 do gsa1.Tick(id, 0, 0, 0, 0, 1 / 30) end
    return id
end
local s1 = sonic_at(-2000, -2000)
local s2 = sonic_at(2000, 2000)
if not check(s1 and s2, "two Sonics on the floor (%s, %s) %s", tostring(s1), tostring(s2), cerr and tostring(cerr) or "") then
    return checks, fails
end
local g1 = gsa1.GetState(s1, {})
local g2 = gsa1.GetState(s2, {})
-- the springs at each Sonic's feet: SetAdd(9, pos, ang, p1, ADD YSPD, p3, user, state, opts)
local sp1 = gsa1.SetAdd(9, Vector(g1.x, g1.y, g1.z - 4), A0, 0, 0, 0, 101, 1, { kinds = 1 })
local sp2, e2 = gsa1.SetAdd(9, Vector(g2.x, g2.y, g2.z - 4), A0, 0, 0, 0, 102, 1, { kinds = 8 })
check(type(sp1) == "number" and type(sp2) == "number", "two Springs placed: Sonic's (opts {kinds = 1}) %s, Knuckles' (opts "
    .. "{kinds = 8}) %s %s", tostring(sp1), tostring(sp2), e2 and tostring(e2) or "")
local up1, base1 = zmax(s1, 75)
local up2, base2 = zmax(s2, 75)
local rise1, rise2 = (up1 or 0) - (base1 or 0), (up2 or 0) - (base2 or 0)
local live = {}
local nlive = gsa1.SetLive(s1, live)
local has1 = false
for i = 1, (tonumber(nlive) or 0) do if live[2 * i - 1] == sp1 then has1 = true end end
check(rise1 > 120 and rise2 < 24,
    "the game's SPRING: Sonic on his spring rises %.0f HU (launched); Sonic on a spring for Knuckles only rises %.0f HU "
    .. "(opts.kinds reached libsa1: his world does not run it)", rise1, rise2)
check(has1, "gsa1.SetLive(Sonic): his spring's record is live in his world (%s live records)", tostring(nlive))
-- SetUpdate with opts {kinds = 1}: the second spring now runs in Sonic's world
local g2b = gsa1.GetState(s2, {})
local uok, uerr = gsa1.SetUpdate(sp2, Vector(g2b.x, g2b.y, g2b.z - 4), A0, 0, 0, 0, { kinds = 1 })
local up3, base3 = zmax(s2, 75)
check(uok == true and (up3 or 0) - (base3 or 0) > 120,
    "SetUpdate(..., {kinds = 1}) %s: the second Sonic now launched by it (%.0f HU)", tostring(uok and "ok" or uerr),
    (up3 or 0) - (base3 or 0))

-- 5b. the game's SPAWNED of the spring in Sonic's world (what feat/cl_objects.lua's self-check line "<class> ready (row R,
-- libsa1 type T)" waits for in the game)
local EV = {}
gsa1.SetEvents(EV)
local spawned = false
for i = 1, tonumber(EV.count) or 0 do
    local e = EV[i]
    if e and e.kind == (OB.EVENT_SPAWNED or 1) and e.id == sp1 and e.type == 9 and e.character == s1 then spawned = true end
end
check(spawned, "gsa1.SetEvents: SPAWNED of Sonic's spring (object %s, type 9) in his world (%s events)", tostring(sp1),
    tostring(EV.count))

-- 5c. the pictures' path (feature "preview" 3): a Spring's copy in the showcase draws (cl_objview.lua's pictures of the
-- catalogue's types)
local PT = gsa1.PreviewTypes and gsa1.PreviewTypes() or {}
if (gsa1.FEATURES.preview or 0) >= 3 and PT[9] and PT[9].available then
    local pid, perr = gsa1.PreviewAdd({ kind = 0, type = 9, params = { 0, 0, 0 }, state = 1 })
    local n = 0
    if pid then
        for _ = 1, 6 do gsa1.PreviewTick(1 / 30) end
        n = gsa1.PreviewRender(pid, 1) or 0
        gsa1.PreviewRemove(pid)
    end
    check(pid ~= nil and n > 0, "a Spring's picture: gsa1.PreviewAdd(type 9) %s, %s batches drawn by the game's own code in "
        .. "the showcase", tostring(pid or perr), tostring(n))
else
    info("feature preview %s, PreviewTypes[9] %s: the spring's picture is not checked (libsa1's preview row for it: "
        .. "lane b2-o-lib)", tostring(gsa1.FEATURES.preview), PT[9] and tostring(PT[9].available) or "none")
end

-- 7. 100-B (lane b2-o-lib's B; strict with B_STRICT): Spikes under a Sonic with 10 rings hurt him (rings lost: the game's own
-- O TOGE in his world, its orientation word 0 = up, from a real Lua table); a Checkpoint at another Sonic's feet lit (its
-- BROKEN event: the catalogue's USED, from the record's slot); the raw words through real tables: the spikes' orientation
-- 0x4000 taken, a word on an axis the type does not read (wy) refused by libsa1
if inf[18] and inf[18].available and inf[14] and inf[14].available then
    local s3 = gsa1.Create(0, Vector(-1000, 1500, 4), 0, nil, 10)
    local s4 = gsa1.Create(0, Vector(1000, -1500, 4), 0)
    for _ = 1, 30 do
        gsa1.Tick(s3, 0, 0, 0, 0, 1 / 30)
        gsa1.Tick(s4, 0, 0, 0, 0, 1 / 30)
    end
    local g3, g4 = gsa1.GetState(s3, {}), gsa1.GetState(s4, {})
    local r0 = (gsa1.StateEx and gsa1.StateEx(s3, {}) or {}).rings
    local tg, terr = gsa1.SetAdd(18, Vector(g3.x, g3.y, g3.z - 4), A0, 1, 0, 1, 201, 1, { wx = 0 })
    local cp, cerr2 = gsa1.SetAdd(14, Vector(g4.x, g4.y, g4.z - 4), A0, 0, 0, 0, 202, 1)
    local rmin, lit = r0 or 0, false
    local EV2 = {}
    for _ = 1, 60 do
        gsa1.Tick(s3, 0, 0, 0, 0, 1 / 30)
        gsa1.Tick(s4, 0, 0, 0, 0, 1 / 30)
        local x = gsa1.StateEx and gsa1.StateEx(s3, {}) or {}
        if x.rings and x.rings < rmin then rmin = x.rings end
        gsa1.SetEvents(EV2)
        for i = 1, tonumber(EV2.count) or 0 do
            local e = EV2[i]
            if e and e.kind == (OB.EVENT_BROKEN or 7) and e.id == cp and e.character == s4 then lit = true end
        end
    end
    check(tg ~= nil and r0 == 10 and rmin < r0, "the game's O TOGE: Sonic with %s rings on Spikes (%s) drops to %s (hurt)",
        tostring(r0), tostring(tg or terr), tostring(rmin))
    check(cp ~= nil and lit, "the game's O Save Point at Sonic's feet (%s): its BROKEN event (USED: lit) in his world %s",
        tostring(cp or cerr2), lit and "" or "(not seen)")
    local w1, w1e = gsa1.SetAdd(18, Vector(0, 3000, 0), A0, 1, 0, 1, 203, 1, { wx = 0x4000 })
    local w2, _, c2w = gsa1.SetAdd(18, Vector(0, 3100, 0), A0, 1, 0, 1, 204, 1, { wy = 5 })
    check(w1 ~= nil and w2 == nil and c2w == "bad_argument", "the Spikes' word {wx = 0x4000} taken (%s); {wy = 5} on an axis "
        .. "O TOGE does not read as a word refused by libsa1 (%s)", tostring(w1 or w1e), tostring(c2w))
    gsa1.Destroy(s3)
    gsa1.Destroy(s4)
elseif B_STRICT then
    check(false, "100-B is not available in this libsa1 build (O TOGE %s, O Save Point %s)", tostring(inf[18] and
        inf[18].available), tostring(inf[14] and inf[14].available))
else
    info("100-B is not real in this libsa1 build yet: the spikes' and the checkpoint's world part wait for it")
end

-- 8. THE ADDON'S OWN FILES on the real module (sadc docs/research/gsa1_100_set.md 13.1's binding row and the r3 section's
-- 7.1: "every bound of O.ROWS accepted by LIB, a value past it refused, opts reach the SET entry, a moved rocket's target
-- moves"; the beta-1 lesson: the self-check lines from the real path). feat/sh_objects.lua and feat/cl_objects.lua are
-- loaded from addon/lua (OBJREAL.addon_lua) with stand-ins only for the Garry's Mod globals they touch (no server, no spawn
-- menu, no page); every answer comes from the real module:
--   8a. every catalogue row 5 .. 24 whose libsa1 type this build runs: its columns at their O.ROWS bounds and its raw words
--       at their bounds (or each allowed word), with kinds, through the addon's own O.Describe / O.RowOpts (what
--       cl_objects.lua's params and opts_of send) into the real gsa1.SetAdd: taken; one past a bound refused by O.ValueOk
--       (the properties' and the file reader's check); libsa1's own bounds (ObjectInfo's param_min / param_max / param_int,
--       raw_axes / raw_max) hold the row's, the words sit on exactly the raw axes, and one past libsa1's own bound is
--       refused by the real SetAdd; a Rocket's target moves with it (pos + the relative target past the map: refused)
--   8b. cl_objects.lua's own path: O.Availability's self-check line from the real ObjectInfo; a Spring entity under a
--       Sonic tracked and checked (O.Track / O.Check: the real SetAdd, the "placed" line), the game's SPAWNED through
--       O.PollEvents (the "ready" line), Sonic launched by the addon's own record; Kinds made Knuckles' only and a move
--       through O.Check's real SetUpdate; O.Untrack's SetRemove
local function section8()
    local function addon_chunk(rel)
        local src = host_read((OBJREAL.addon_lua or "") .. "/" .. rel)
        if not src then return nil, "no file " .. tostring(OBJREAL.addon_lua) .. "/" .. rel end
        return host_load(src, "@" .. rel)                -- (Garry's Mod's lua_shared opens no loadstring)
    end
    local HV, HA = Vector, Angle                          -- the test's own: the module's userdata
    local function V(x, y, z)
        if type(x) == "userdata" or type(x) == "table" then return HV(x.x or 0, x.y or 0, x.z or 0) end
        return HV(x or 0, y or 0, z or 0)
    end
    local function AN(p, y, r)
        if type(p) == "userdata" or type(p) == "table" then return HA(p.p or 0, p.y or 0, p.r or 0) end
        return HA(p or 0, y or 0, r or 0)
    end
    local CVS, LOGS = {}, {}
    local function cvobj(name, v)
        local c = { name = name, v = tostring(v) }
        function c:GetInt() return math.floor(tonumber(self.v) or 0) end
        function c:GetFloat() return tonumber(self.v) or 0 end
        function c:GetBool() return (tonumber(self.v) or 0) ~= 0 end
        function c:GetString() return self.v end
        CVS[name] = c
        return c
    end
    local clock = 5000
    local function noop() end
    local env = setmetatable({}, { __index = _G })
    env.CLIENT, env.SERVER = true, false
    env.Vector, env.Angle = V, AN
    env.Color = function(r, g, b, a) return { r = r, g = g, b = b, a = a or 255 } end
    env.SysTime = function() return clock end
    env.RealTime, env.CurTime = env.SysTime, env.SysTime
    env.IsValid = function(x) return x ~= nil and x ~= false and not (type(x) == "table" and x.removed) end
    env.hook = { Add = noop, Remove = noop, Run = noop, Call = noop }
    env.net = setmetatable({}, { __index = function() return noop end })
    env.cvars = { AddChangeCallback = noop }
    env.util = { NetworkStringToID = function() return 0 end }
    env.CreateClientConVar = function(name, v) return cvobj(name, v) end
    env.CreateConVar = function(name, v) return cvobj(name, v) end
    env.GetConVar = function(name) return CVS[name] end
    env.RunConsoleCommand = noop
    env.math = setmetatable({ Clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end,
                              NormalizeAngle = function(a) return (a + 180) % 360 - 180 end }, { __index = math })
    env.gsa1 = gsa1
    env.GSA1 = { mod = gsa1,
        ConVar = function(name, v) return cvobj(name, v) end,
        HasFeature = function(name, v) return (tonumber(gsa1.FEATURES[name]) or 0) >= (v or 1) end,
        Log = function(kind, fmt, ...) LOGS[#LOGS + 1] = { kind = kind, text = string.format(fmt, ...) } end,
        Chat = function(fmt, ...) LOGS[#LOGS + 1] = { kind = "chat", text = string.format(fmt, ...) } end }
    local function logged(kind, text)
        for _, l in ipairs(LOGS) do
            if l.kind == kind and l.text == text then return true end
        end
        return false
    end
    local lok, lerr = pcall(function()
        for _, rel in ipairs({ "gsa1/feat/sh_objects.lua", "gsa1/feat/cl_objects.lua" }) do
            local fn, e = addon_chunk(rel)
            if not fn then error(e, 0) end
            setfenv(fn, env)
            fn()
        end
    end)
    local AO = env.GSA1.Objects
    if not check(lok and type(AO) == "table" and type(AO.ROWS) == "table" and type(AO.Check) == "function" and
        type(AO.PollEvents) == "function",
        "the addon's feat/sh_objects.lua and cl_objects.lua load from %s in Garry's Mod's LuaJIT (O.ROWS: %s rows, SET "
        .. "catalogue %s)%s", tostring(OBJREAL.addon_lua), tostring(AO and AO.ROWS and #AO.ROWS),
        tostring(AO and AO.ROWS_VERSION), lok and "" or (": " .. tostring(lerr))) then
        return
    end

    -- 8a. the rows' bounds through the addon and the real SetAdd
    local AXIS = { sx = "x", sy = "y", sz = "z", wx = "x", wy = "y", wz = "z" }
    local ABIT = { sx = 1, sy = 2, sz = 4, wx = 1, wy = 2, wz = 4 }    -- param_int's bit / raw_axes' bit
    local ENT = {}
    ENT.__index = ENT
    function ENT:GetClass() return self.cls end
    function ENT:EntIndex() return self.idx end
    function ENT:GetPos() return V(self.pos) end
    function ENT:GetAngles() return AN(0, self.yaw or 0, 0) end
    local function getters(e)
        for name in pairs(e.v) do e["Get" .. name] = function(s) return s.v[name] end end
        return e
    end
    -- an entity of row r with the values vals ({ sx, sy, sz, wx, wy, wz, kinds }) in its NetworkVars
    local function row_ent(r, vals)
        local e = setmetatable({ cls = r.class, idx = 0, pos = { x = 3000, y = -3000, z = 0 }, v = {}, GSA1Object = true }, ENT)
        if r.flag then e.v[r.flag.var] = r.flag.value == true end
        for k, c in pairs(r.cols or {}) do
            if c.var and c.comp then
                e.v[c.var] = e.v[c.var] or { x = 0, y = 0, z = 0 }
                e.v[c.var][c.comp] = vals[k]
            elseif c.var then
                e.v[c.var] = vals[k]
            end
        end
        for k, w in pairs(r.words or {}) do e.v[w.var] = vals[k] end
        e.v.Kinds = vals.kinds or 0
        return getters(e)
    end
    local P8 = V(3000, -3000, 0)
    local u8, adds8 = 900, 0
    local function add8(t, sx, sy, sz, opts)
        u8 = u8 + 1
        adds8 = adds8 + 1
        local id, err, c
        if opts then
            id, err, c = gsa1.SetAdd(t, P8, A0, sx, sy, sz, u8, 1, opts)
        else
            id, err, c = gsa1.SetAdd(t, P8, A0, sx, sy, sz, u8, 1)
        end
        if id then gsa1.SetRemove(id) end
        return id, err, c
    end
    -- what feat/cl_objects.lua's params / opts_of send for such an entity, into the real SetAdd
    local function via_addon(r, vals)
        local e = row_ent(r, vals)
        local d = AO.Describe(e)
        local o = AO.RowOpts(e, d.row, {})
        if d.row ~= r or d.type ~= r.lib then
            return nil, string.format("O.Describe gave row %s, type %s", tostring(d.row and d.row.id), tostring(d.type))
        end
        local id, err, c = add8(d.type, d.vals.sx, d.vals.sy, d.vals.sz, o)
        return id, err, c, d, o
    end
    local function copy(t)
        local o = {}
        for k, v in pairs(t) do o[k] = v end
        return o
    end
    local missing, missA, missB, nrows = {}, 0, 0, 0
    for _, r in ipairs(AO.ROWS) do
        local t = r.lib
        local I = t and inf[t]
        if t and t >= 5 and t <= 24 and not (I and I.available) then
            missing[#missing + 1] = r.id
            if t <= 13 then missA = missA + 1 else missB = missB + 1 end
        elseif t and t >= 5 and t <= 24 then
            nrows = nrows + 1
            local bad, parts = {}, {}
            local def = AO.RowDefaultValues(r)
            local dk = copy(def)
            dk.kinds = 0x1FE
            local id0, e0, c0, _, o0 = via_addon(r, dk)
            if not id0 then bad[#bad + 1] = "the defaults with kinds 0x1FE: " .. tostring(c0 or e0) end
            if not (o0 and o0.kinds == 0x1FE) then bad[#bad + 1] = "kinds 0x1FE not in O.RowOpts" end
            for _, k in ipairs({ "sx", "sy", "sz" }) do
                local c = r.cols and r.cols[k]
                if c then
                    for _, v in ipairs({ c.lo, c.hi }) do
                        local vals = copy(def)
                        vals[k] = v
                        local id, err, code, d = via_addon(r, vals)
                        if not id then bad[#bad + 1] = string.format("%s = %s: %s", k, tostring(v), tostring(code or err)) end
                        if d and d.vals[k] ~= v then
                            bad[#bad + 1] = string.format("%s = %s read as %s", k, tostring(v), tostring(d.vals[k]))
                        end
                    end
                    if AO.ValueOk(c, c.lo - 1) or AO.ValueOk(c, c.hi + 1) then
                        bad[#bad + 1] = k .. " past its bounds not refused by O.ValueOk"
                    end
                    if c.int and AO.ValueOk(c, c.lo + 0.5) then bad[#bad + 1] = k .. " = a fraction not refused by O.ValueOk" end
                    local ax = AXIS[k]
                    local pmin, pmax = tonumber(I["param_min_" .. ax]), tonumber(I["param_max_" .. ax])
                    local pint = bit.band(tonumber(I.param_int) or 0, ABIT[k]) ~= 0
                    if not (pmin and pmax and c.lo >= pmin and c.hi <= pmax) then
                        bad[#bad + 1] = string.format("%s %s .. %s outside libsa1's %s .. %s", k, tostring(c.lo), tostring(c.hi),
                            tostring(pmin), tostring(pmax))
                    end
                    if pint and not c.int then bad[#bad + 1] = k .. ": libsa1 takes whole numbers only, the column does not" end
                    local past = {}
                    if pmax and pmax < 999999 then past[#past + 1] = pmax + 1 end
                    if pmin and pmin > -999999 then past[#past + 1] = pmin - 1 end
                    if pint and pmin and pmax and pmax > pmin then past[#past + 1] = pmin + 0.5 end
                    for _, pv in ipairs(past) do
                        local p = { sx = def.sx, sy = def.sy, sz = def.sz }
                        p[k] = pv
                        local id2, _, c2 = add8(t, p.sx, p.sy, p.sz)
                        if id2 or c2 ~= "bad_argument" then
                            bad[#bad + 1] = string.format("%s = %s past libsa1's bound: %s", k, tostring(pv), tostring(id2 or c2))
                        end
                    end
                    parts[#parts + 1] = string.format("%s %s .. %s%s", k, tostring(c.lo), tostring(c.hi), #past > 0 and
                        string.format(" (libsa1 %s .. %s%s, past it refused)", tostring(pmin), tostring(pmax),
                            pint and " whole" or "") or "")
                end
            end
            for _, k in ipairs({ "wx", "wy", "wz" }) do
                local w = r.words and r.words[k]
                local onraw = bit.band(tonumber(I.raw_axes) or 0, ABIT[k]) ~= 0
                if w then
                    local rmax = tonumber(I["raw_max_" .. AXIS[k]]) or 0
                    if not onraw then bad[#bad + 1] = k .. ": a word on an axis libsa1 does not read as a word" end
                    if w.hi > rmax then
                        bad[#bad + 1] = string.format("%s up to %s, libsa1's raw_max %s", k, tostring(w.hi), tostring(rmax))
                    end
                    for _, v in ipairs(w.values or { w.lo, w.hi }) do
                        local vals = copy(def)
                        vals[k] = v
                        local id, err, code, _, o = via_addon(r, vals)
                        if not id then bad[#bad + 1] = string.format("%s = %s: %s", k, tostring(v), tostring(code or err)) end
                        if not (o and o[k] == v) then bad[#bad + 1] = string.format("%s = %s not in O.RowOpts", k, tostring(v)) end
                    end
                    if AO.ValueOk(w, w.hi + 1) or AO.ValueOk(w, w.lo - 1) then
                        bad[#bad + 1] = k .. " past its bounds not refused by O.ValueOk"
                    end
                    if w.values then
                        local member = {}
                        for _, a in ipairs(w.values) do member[a] = true end
                        for v = w.lo, math.min(w.hi, w.lo + 16) do
                            if not member[v] then
                                if AO.ValueOk(w, v) then
                                    bad[#bad + 1] = string.format("%s = %s (not an allowed word) not refused by O.ValueOk", k, tostring(v))
                                end
                                break
                            end
                        end
                    end
                    if rmax < 65535 then
                        local id2, _, c2 = add8(t, def.sx, def.sy, def.sz, { [k] = rmax + 1 })
                        if id2 or c2 ~= "bad_argument" then
                            bad[#bad + 1] = string.format("%s = %s past libsa1's raw_max: %s", k, tostring(rmax + 1),
                                tostring(id2 or c2))
                        end
                    end
                    parts[#parts + 1] = string.format("word %s %s (libsa1's raw_max %s)", k, w.values and
                        table.concat(w.values, "/") or (tostring(w.lo) .. " .. " .. tostring(w.hi)), tostring(rmax))
                elseif onraw then
                    bad[#bad + 1] = k .. ": libsa1 reads this axis as a word, the row has none"
                end
            end
            check(#bad == 0, "row %s %s (%s, libsa1 type %s): %s; with kinds 0x1FE: through O.Describe / O.RowOpts the real "
                .. "SetAdd takes every bound%s", tostring(r.id), tostring(r.name), tostring(r.class), tostring(t),
                #parts > 0 and table.concat(parts, ", ") or "no columns", #bad > 0 and (": " .. table.concat(bad, "; ")) or "")
        end
    end
    if #missing > 0 then
        info("rows %s: their libsa1 types are not in this build yet (their bounds are checked once they are)",
            table.concat(missing, ", "))
    end
    if A_STRICT and missA > 0 then check(false, "%d rows of 100-A without their libsa1 type", missA) end
    if B_STRICT and missB > 0 then check(false, "%d rows of 100-B without their libsa1 type", missB) end
    info("the rows' bounds: %d rows through the addon's own functions and the real SetAdd (%d adds and refusals)", nrows,
        adds8)
    -- a Rocket's target relative to it (set 11.3: the module adds the entity's position)
    if inf[21] and inf[21].available then
        local r21 = AO.ROW_BY_ID[21][1]
        local vals = AO.RowDefaultValues(r21)
        vals.sx = r21.cols.sx.hi
        local d = AO.Describe(row_ent(r21, vals))
        u8 = u8 + 1
        local rid, rerr = gsa1.SetAdd(21, P8, A0, d.vals.sx, d.vals.sy, d.vals.sz, u8, 1)
        local okf, _, cf = gsa1.SetUpdate(rid or 0, V(40000, -3000, 0), A0, d.vals.sx, d.vals.sy, d.vals.sz)
        local okb = gsa1.SetUpdate(rid or 0, P8, A0, d.vals.sx, d.vals.sy, d.vals.sz)
        if rid then gsa1.SetRemove(rid) end
        check(type(rid) == "number" and not okf and cf == "bad_argument" and okb == true,
            "a Rocket's target is relative to it: x +%s at x 3000 taken (%s); the same rocket moved to x 40000 refused (%s: "
            .. "its target past the map), back at x 3000 taken (%s)", tostring(r21.cols.sx.hi), tostring(rid or rerr),
            tostring(cf), tostring(okb))
    elseif B_STRICT then
        check(false, "Rocket H is not available in this libsa1 build")
    end

    -- 8b. cl_objects.lua's own path: the self-check line, a Spring entity placed, ready, updated and removed
    AO.Availability()
    local want = string.format("objects: SET catalogue %s, %s types (A's %d available: springs, panels, volumes; B's %d "
        .. "available: checkpoints, switches, hazards, rockets), feature objects 4", tostring(AO.ROWS_VERSION),
        tostring(inf.count), na, nb)
    check(AO.catalogueLine == want and logged("objects", want), "the self-check line from the real ObjectInfo (O.Availability), "
        .. "as the log shows it: \"objects  %s\"", tostring(AO.catalogueLine))
    local s5 = sonic_at(0, -3000)
    if not check(s5 ~= nil, "a third Sonic for the addon's own Spring (%s)", tostring(s5 or cerr)) then return end
    local g5 = gsa1.GetState(s5, {})
    local ent = getters(setmetatable({ cls = "gsa1_obj_spring", idx = 700, pos = { x = g5.x, y = g5.y, z = g5.z - 4 },
        v = { AddYSpeed = 0, Kinds = 0, Moved = 0 }, GSA1Object = true, PrintName = "Spring" }, ENT))
    local rec = AO.Track(ent)
    if rec then AO.Check(rec, clock) end
    local placed = "gsa1_obj_spring placed in the game (row 9, libsa1 type 9)"
    check(rec ~= nil and type(rec.id) == "number" and logged("objects", placed), "O.Track / O.Check: the addon's own SetAdd "
        .. "placed the Spring entity (object %s); its log line \"objects  %s\"", tostring(rec and rec.id),
        logged("objects", placed) and placed or "(not logged)")
    if not (rec and rec.id) then
        gsa1.Destroy(s5)
        return
    end
    local best, z0 = -math.huge, nil
    for _ = 1, 75 do
        gsa1.Tick(s5, 0, 0, 0, 0, 1 / 30)
        clock = clock + 1 / 30
        AO.PollEvents({ id = s5, title = "Sonic" })
        local s = gsa1.GetState(s5, ST)
        if s then
            z0 = z0 or s.z
            if s.z > best then best = s.z end
        end
    end
    local ready = "gsa1_obj_spring ready (row 9, libsa1 type 9)"
    check(best - (z0 or best) > 120 and logged("objects", ready), "O.PollEvents: the game's SPAWNED of the addon's Spring in "
        .. "Sonic's world, its log line \"objects  %s\"; Sonic rises %.0f HU (launched by the addon's own record)",
        logged("objects", ready) and ready or "(not logged)", best - (z0 or best))
    -- Kinds 8 (Knuckles only), then a move: O.Check's real SetUpdate (opts reach libsa1: the record leaves Sonic's world)
    local live5 = {}
    local function is_live()
        local n = gsa1.SetLive(s5, live5)
        for i = 1, (tonumber(n) or 0) do
            if live5[2 * i - 1] == rec.id then return true, n end
        end
        return false, n
    end
    local before, n4 = is_live()
    ent.v.Kinds = 8
    clock = clock + 1
    AO.Check(rec, clock)
    local u1 = AO.stats.updates
    for _ = 1, 5 do gsa1.Tick(s5, 0, 0, 0, 0, 1 / 30) end
    local still, n5 = is_live()
    ent.pos = { x = g5.x + 300, y = g5.y, z = g5.z - 4 }
    ent.v.Moved = 1
    clock = clock + 1
    AO.Check(rec, clock)
    local u2 = AO.stats.updates
    check(before and u1 == 1 and rec.sentOpts ~= nil and rec.sentOpts[4] == 8 and not still and u2 == 2 and rec.pos ~= nil and
        math.abs(rec.pos.x - (g5.x + 300)) < 0.5, "O.Check: Kinds 8 (Knuckles only) sent by the real SetUpdate (opts.kinds "
        .. "%s; the Spring live in Sonic's world before: %s of %s live records; after: %s, %s live records), then the move "
        .. "(%s updates, at x %.0f)", tostring(rec.sentOpts and rec.sentOpts[4]), tostring(before), tostring(n4),
        still and "STILL live" or "gone", tostring(n5), tostring(u2), rec.pos and rec.pos.x or 0)
    AO.Untrack(700)
    check(AO.tracked[700] == nil and AO.stats.removes == 1, "O.Untrack: the addon's own SetRemove (%s removes)",
        tostring(AO.stats.removes))
    for _, l in ipairs(LOGS) do info("the addon's log: %-8s %s", l.kind, l.text) end
    gsa1.Destroy(s5)
end
section8()

-- 6. the stats and the cleanup
local stt = gsa1.SetStats()
check(type(stt) == "table" and (stt.adds or 0) >= 2 and (stt.updates or 0) >= 1, "gsa1.SetStats: %s adds, %s updates, %s failures",
    tostring(stt and stt.adds), tostring(stt and stt.updates), tostring(stt and stt.failures))
gsa1.SetClear()
gsa1.Destroy(s1)
gsa1.Destroy(s2)
return checks, fails
