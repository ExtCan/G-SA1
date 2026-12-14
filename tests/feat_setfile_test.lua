-- feat_setfile_test.lua - the SET files feature (1.0.0-beta2, lane b2-set; sadc docs/research/gsa1_100_set.md 13.1 with its
-- reviews, gsa1_100_b2.md 4.1, 8.1 and M-18): feat/sh_setfile.lua, sv_setfile.lua, cl_setfile.lua in Garry's Mod's own
-- LuaJIT (tests/lua_host.c), on the addon's REAL objects table (feat/sh_objects.lua O.ROWS, lane b2-o-gsa1's) and the real
-- entity files (entities/gsa1_base.lua, gsa1_trigger.lua, gsa1_board_on.lua, gsa1_board_off.lua and every gsa1_obj_* /
-- gsa1_vol_* file there; a row class whose file is not there yet is made on gsa1_base, as its file will be).
--   lua_host tests/feat_setfile_test.lua <tests dir> <addon/lua dir>
-- Two realms in one interpreter: the client is tests/lua_mock.lua's (with the real sh_config.lua, cl_log.lua, cl_menu.lua);
-- the server runs its files in an environment of its own (sh_config, sh_objects, sv_objects, sh_board, sv_board,
-- sh_setfile, sv_setfile) with a small model of Garry's Mod's scripted entities (NetworkVars with their notifications in
-- single precision, as Garry's Mod's Float, Vector and Angle are), net messages delivered at once both ways, and one file
-- system both realms share (single player): garrysmod/data ("DATA") and the mounted data_static ("GAME").
-- The test's own mocks are in this file only (never tests/lua_mock.lua).
-- Checks, by the design's 13.1 rows: names and letters; the game's rule SF.FileFor for all nine kinds against every mix of
-- files (S, M, K, L ...; Metal / Mecha S, the "?" and both Super Sonics L); the refusal matrix (every cap of 10.2, nan / inf /
-- 1e999 / 0x10, every field of every row one step past each bound, map line, panel 0 for each kind, keys); round trips
-- (every row at both ends and at random: save - load - save is the same text, through the real entities too); a 4,096-object
-- file's size and parse time; 20,000 fuzzed files with no Lua error; a saved file holds only its grammar's characters; no
-- forbidden call in the feature's files; Save (the .tmp file, read back, the old file kept on a failed write, the letter of
-- the combo, sorted lines); Load (all or nothing, 64 a tick, a second load refused, Replace with _unsaved.<letter>.txt, Add as
-- one undo, the wrong map's question, the server's cap, the free entities); Load again after a cleanup; Delete (own files
-- only); Workshop reading (data_static, the known names default.<letter>.txt when the folder cannot be listed, your own
-- copy wins file by file); No SET (the op none: every object kept with its values, no _unsaved, no GSA1SetLoading);
-- GSA1SetLoading before the first removal, GSA1SetLoaded once the client has the objects (or after 5 s), SF.Loading();
-- the board boxes in the file (M-18: types 1001 / 1002 with their size and keys, made again by Load, kinds= and respawn= on
-- them counted as unknown, a hostile box row refused with its line); changed since saved; a character switch never loads;
-- multiplayer refusals; the page (its ConVars with their controls, the hook GSA1SetFilesPageExtra at its end, "Play with No
-- SET" greyed with no SET); the self-check lines in the log the session writes (cl_log.lua's own file).
-- The repair fix-b2-set (2026-12-13, the verifier's findings) added: a board box's Bool keys (enabled=0, refill=0) come back
-- false, never the number 0 (this test's Bool NetworkVar takes Lua's truth, as lua_toboolean, and counts every value that is
-- not true or false: section 7b); Save with the rename and the write refused keeps the old file and the new text in the
-- .tmp (6); a load by hand right after an edit asks, whatever the status's cache says (9); a status poll is inside the rate
-- limit (18) and is answered to every player, also with gsa1_sv_setfile 0 (15).
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_setfile_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")

local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end

local MAP = "gm_setfile_test"
local SP = true
game.GetMap = function() return MAP end
game.SinglePlayer = function() return SP end

-- single precision (Garry's Mod's Float NetworkVars, Vector and Angle) ---------------------------------------------------------
local function f32(x)
    x = tonumber(x) or 0
    if x == 0 or x ~= x or x == math.huge or x == -math.huge then return x end
    local m, e = math.frexp(x)
    m = math.floor(m * 16777216 + 0.5) / 16777216
    return math.ldexp(m, e)
end

-- the file system both realms share -------------------------------------------------------------------------------------------
local FS = { data = {}, game = {}, dirs = {}, reads = {}, writes = {}, opens = {}, readBytes = {}, gameSeesData = true,
             staticFind = true, renameOk = true, failWrite = nil, failRename = nil }
local function lp(p) return string.lower((string.gsub(tostring(p or ""), "\\", "/"))) end
local function fs_get(p, where)
    p = lp(p)
    if where == "DATA" then return FS.data[p] end
    if where == "GAME" then
        if FS.game[p] then return FS.game[p] end
        if FS.gameSeesData and string.sub(p, 1, 5) == "data/" then return FS.data[string.sub(p, 6)] end
    end
    return nil
end
local function fs_table(where) return (where == "DATA" and FS.data) or (where == "GAME" and FS.game) or nil end
local function fs_isdir(p, where)
    local t = fs_table(where)
    if not t then return false end
    local want = lp(p) .. "/"
    for k in pairs(t) do if string.sub(k, 1, #want) == want then return true end end
    return where == "DATA" and FS.dirs[lp(p)] == true
end
local lua_find = file.Find
file = {}
function file.Exists(p, where) return fs_get(p, where) ~= nil or fs_isdir(p, where) end
function file.IsDir(p, where) return fs_isdir(p, where) end
function file.Read(p, where)
    FS.reads[#FS.reads + 1] = lp(p)
    return fs_get(p, where)
end
function file.Size(p, where)
    local s = fs_get(p, where)
    return s and #s or -1
end
function file.Time(p, where) return fs_get(p, where) and 1700000000 or 0 end
function file.Write(p, s, where)
    p = lp(p)
    local ok = string.find(p, "%.txt$") ~= nil and FS.failWrite ~= p
    FS.writes[#FS.writes + 1] = { "write", p, ok }
    if ok then FS.data[p] = s end
end
function file.Append(p, s) FS.data[lp(p)] = (FS.data[lp(p)] or "") .. s end
function file.Delete(p)
    FS.writes[#FS.writes + 1] = { "delete", lp(p), true }
    FS.data[lp(p)] = nil
end
function file.Rename(a, b)
    a, b = lp(a), lp(b)
    FS.writes[#FS.writes + 1] = { "rename", a .. " -> " .. b, FS.renameOk and FS.failRename ~= a }
    -- (this rename does not write over a file, as Windows' does not; failRename: a rename from that path refused)
    if not FS.renameOk or FS.failRename == a or FS.data[b] or not FS.data[a] then return false end
    FS.data[b], FS.data[a] = FS.data[a], nil
    return true
end
function file.CreateDir(p) FS.dirs[lp(p)] = true end
function file.Find(pattern, where)
    if where == "LUA" then return lua_find(pattern, where) end
    local t = fs_table(where)
    if not t then return {}, {} end
    local dir, pat = string.match(lp(pattern), "^(.*)/([^/]*)$")
    if not dir then return {}, {} end
    if where == "GAME" and not FS.staticFind and string.find(dir, "^data_static") then return {}, {} end
    local lpat = "^" .. string.gsub(string.gsub(pat, "%.", "%%."), "%*", ".*") .. "$"
    local files, dirs, seen = {}, {}, {}
    local function add(k, isdir_hint)
        if string.sub(k, 1, #dir + 1) ~= dir .. "/" then return end
        local rest = string.sub(k, #dir + 2)
        local first, more = string.match(rest, "^([^/]+)(/?)")
        if not first or seen[first] or not string.match(first, lpat) then return end
        seen[first] = true
        if more == "/" or isdir_hint then dirs[#dirs + 1] = first else files[#files + 1] = first end
    end
    for k in pairs(t) do add(k) end
    if where == "DATA" then for k in pairs(FS.dirs) do add(k .. "/") end end
    table.sort(files)
    table.sort(dirs)
    return files, dirs
end
function file.Open(p, mode, where)
    local data = fs_get(p, where)
    if not data or mode ~= "rb" then return nil end
    FS.opens[#FS.opens + 1] = lp(p)
    local f = { pos = 0, path = lp(p) }
    function f:Read(n)
        n = math.max(0, math.min(n or 0, #data - self.pos))
        FS.readBytes[self.path] = (FS.readBytes[self.path] or 0) + n
        if n == 0 then return nil end
        local out = string.sub(data, self.pos + 1, self.pos + n)
        self.pos = self.pos + n
        return out
    end
    function f:Close() end
    return f
end
local function read_count(path)
    local n = 0
    for _, r in ipairs(FS.reads) do if r == lp(path) then n = n + 1 end end
    return n
end

-- the client side's extras ---------------------------------------------------------------------------------------------------
local CHATS, QUERIES = {}, {}
chat.AddText = function(...)
    local t = {}
    for _, v in ipairs({ ... }) do if type(v) == "string" then t[#t + 1] = v end end
    CHATS[#CHATS + 1] = table.concat(t)
end
Derma_Query = function(text, title, yes_text, yes, no_text, no) QUERIES[#QUERIES + 1] = { text = text, yes = yes, no = no } end
local function last_chat() return CHATS[#CHATS] or "" end

-- the server's environment ---------------------------------------------------------------------------------------------------
local S = setmetatable({}, { __index = _G })
rawset(S, "CLIENT", false)
rawset(S, "SERVER", true)
rawset(S, "GSA1", {})
local SH, SCMD, NETSTR, TIMERS, SPRINTS, UNDOS = {}, {}, {}, {}, {}, {}
local UNDO
rawset(S, "hook", {
    Add = function(ev, name, fn) SH[ev] = SH[ev] or {} SH[ev][name] = fn end,
    Remove = function(ev, name) if SH[ev] then SH[ev][name] = nil end end,
    Run = function(ev, ...)
        local first
        for _, fn in pairs(SH[ev] or {}) do
            local r = fn(...)
            if first == nil and r ~= nil then first = r end
        end
        return first
    end,
})
local function srun(ev, ...) return S.hook.Run(ev, ...) end
rawset(S, "util", setmetatable({ AddNetworkString = function(n) NETSTR[n] = true end }, { __index = util }))
rawset(S, "concommand", { Add = function(n, fn) SCMD[n] = fn end })
rawset(S, "timer", { Simple = function(t, fn) TIMERS[#TIMERS + 1] = { t = M.T + t, fn = fn } end,
                     Create = function() end, Remove = function() end })
rawset(S, "game", { GetMap = function() return MAP end, SinglePlayer = function() return SP end })
rawset(S, "print", function(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    SPRINTS[#SPRINTS + 1] = table.concat(t, " ")
end)
rawset(S, "AddCSLuaFile", function() end)
rawset(S, "ErrorNoHalt", function(e) SPRINTS[#SPRINTS + 1] = "error: " .. tostring(e) end)
rawset(S, "undo", {
    Create = function(n) UNDO = { name = n, ents = {} } end,
    AddEntity = function(e) table.insert(UNDO.ents, e) end,
    SetPlayer = function(p) UNDO.ply = p end,
    SetCustomUndoText = function(t) UNDO.text = t end,
    Finish = function() UNDOS[#UNDOS + 1] = UNDO UNDO = nil end,
})
rawset(S, "MASK_SOLID_BRUSHONLY", 16395)
rawset(S, "SOLID_OBB", 3)
rawset(S, "MOVETYPE_VPHYSICS", 6)
rawset(S, "COLLISION_GROUP_WORLD", 20)
rawset(S, "TRANSMIT_ALWAYS", 0)
rawset(S, "RENDERGROUP_BOTH", 9)

-- players
local function new_player(n, admin)
    local p = { idx = n, name = "player " .. n, admin = admin, host = n == 1, chats = {}, cleanups = {}, counts = 0 }
    function p:IsAdmin() return self.admin end
    function p:IsListenServerHost() return self.host end
    function p:ChatPrint(s) self.chats[#self.chats + 1] = s end
    function p:AddCleanup(kind, e) self.cleanups[#self.cleanups + 1] = { kind, e } end
    function p:AddCount() self.counts = self.counts + 1 end
    function p:CheckLimit() return true end
    function p:Nick() return self.name end
    function p:EyeAngles() return Angle(0, 0, 0) end
    function p:GetInfoNum(_, d) return d end
    function p:IsPlayer() return true end
    function p:EntIndex() return self.idx end
    function p:GetNW2Bool(_, d) return d or false end
    function p:GetNWBool(_, d) return d or false end
    function p:Alive() return true end
    return p
end
local P1, P2 = new_player(1, true), new_player(2, false)
rawset(S, "player", { GetAll = function() return { P1, P2 } end })

-- scripted entities: the real entity files (server realm), single precision values ---------------------------------------------
local SCLASS, ALL, NEXT_IDX, EDICTS, MAKE_FAIL = {}, {}, 100, 300, nil
local BOOL_BAD = {}         -- every value a Bool NetworkVar was given that is not true or false (checks want none)
local EMT = {}
local function phys_object()
    return { motion = true, EnableMotion = function(s, b) s.motion = b end, IsMotionEnabled = function(s) return s.motion end,
             EnableGravity = function() end, SetVelocity = function() end, Wake = function() end }
end
function EMT:NetworkVar(typ, slot, name, other)
    local d = 0
    if typ == "Bool" then d = false elseif typ == "String" then d = "" elseif typ == "Vector" then d = Vector(0, 0, 0)
    elseif typ == "Angle" then d = Angle(0, 0, 0) elseif typ == "Entity" then d = NULL end
    self.dt[name] = d
    self.dtn[name] = self.dtn[name] or {}
    self.types[name] = typ
    self.slots[typ .. ":" .. tostring(slot)] = name
    self["Get" .. name] = function(s)
        local v = s.dt[name]
        if typ == "Vector" then return Vector(v.x, v.y, v.z) end
        return v
    end
    self["Set" .. name] = function(s, v)
        if typ == "Float" then v = f32(v)
        elseif typ == "Int" then v = math.floor(tonumber(v) or 0)
        elseif typ == "Bool" then
            -- Garry's Mod's setter passes the value on unchanged to SetDTBool (READ Garry's Mod's extensions/entity.lua);
            -- whether the engine then refuses a number or takes Lua's truth is UNVERIFIED, so this model takes Lua's
            -- truth (the number 0 is true, as lua_toboolean) and keeps every value that is not true or false for a check
            if type(v) ~= "boolean" then
                BOOL_BAD[#BOOL_BAD + 1] = string.format("%s:Set%s(%s)", tostring(s.cls), name, tostring(v))
            end
            v = v ~= nil and v ~= false
        elseif typ == "Vector" then v = Vector(f32(v.x), f32(v.y), f32(v.z)) end
        for _, f in ipairs(s.dtn[name]) do f(s, name, s.dt[name], v) end
        s.dt[name] = v
    end
end
function EMT:NetworkVarNotify(name, fn) if self.dtn[name] then table.insert(self.dtn[name], fn) end end
function EMT:GetNetworkVars()
    local t = {}
    for k, v in pairs(self.dt) do t[k] = v end
    return t
end
function EMT:GetClass() return self.cls end
function EMT:EntIndex() return self.idx end
function EMT:SetPos(p) self.pos = Vector(f32(p.x), f32(p.y), f32(p.z)) end
function EMT:GetPos() return Vector(self.pos.x, self.pos.y, self.pos.z) end
function EMT:SetAngles(a) self.ang = Angle(f32(a.p), f32(a.y), f32(a.r)) end
function EMT:GetAngles() return Angle(self.ang.p, self.ang.y, self.ang.r) end
function EMT:Spawn()
    self.spawned = true
    if self.Initialize then self:Initialize() end
end
function EMT:Activate() end
function EMT:Remove()
    if self.removed then return end
    self.removed = true
    srun("EntityRemoved", self)
    if self.OnRemove then self:OnRemove() end
end
function EMT:SetModel() end
function EMT:DrawShadow() end
function EMT:EnableCustomCollisions() end
function EMT:SetMoveType() end
function EMT:SetSolid() end
function EMT:SetCollisionGroup() end
function EMT:SetCollisionBounds(a, b) self.mins, self.maxs = a, b end
function EMT:OBBMins() return self.mins or Vector() end
function EMT:OBBMaxs() return self.maxs or Vector() end
function EMT:PhysicsInitBox() self.phys = phys_object() end
function EMT:GetPhysicsObject() return self.phys or NULL end
function EMT:IsPlayer() return false end
function EMT:SetNoDraw() end
local function chain_get(cls, k)
    local c, n = SCLASS[cls], 0
    while c and n < 8 do
        local v = rawget(c, k)
        if v ~= nil then return v end
        c = SCLASS[rawget(c, "Base") or ""]
        n = n + 1
    end
end
local function make_entity(cls)
    if not SCLASS[cls] or MAKE_FAIL then return NULL end
    NEXT_IDX = NEXT_IDX + 1
    local e = { cls = cls, ClassName = cls, dt = {}, dtn = {}, types = {}, slots = {}, pos = Vector(0, 0, 0),
                ang = Angle(0, 0, 0), idx = NEXT_IDX }
    setmetatable(e, { __index = function(t, k)
        local v = EMT[k]
        if v ~= nil then return v end
        return chain_get(cls, k)
    end })
    if e.SetupDataTables then e:SetupDataTables() end
    ALL[#ALL + 1] = e
    srun("OnEntityCreated", e)
    return e
end
local function live(cls)
    local out = {}
    for _, e in ipairs(ALL) do
        if not e.removed and e.spawned and (not cls or e.cls == cls or
            (string.sub(cls, -1) == "*" and string.sub(e.cls, 1, #cls - 1) == string.sub(cls, 1, -2))) then
            out[#out + 1] = e
        end
    end
    return out
end
rawset(S, "ents", { Create = make_entity, FindByClass = live, GetAll = function() return live() end,
                    GetEdictCount = function() return EDICTS end })
rawset(S, "Entity", function(i) for _, e in ipairs(ALL) do if e.idx == i then return e end end return NULL end)
rawset(S, "scripted_ents", { GetStored = function(cls) return SCLASS[cls] and { t = SCLASS[cls] } or nil end })
-- the client sees the server's entities (TRANSMIT_ALWAYS); CLIENT_LAG: not yet
local CLIENT_LAG = false
ents.FindByClass = function(cls) if CLIENT_LAG then return {} end return live(cls) end

-- net: delivered at once, both ways -----------------------------------------------------------------------------------------
local CRECV, SRECV, SENT_C, SENT_S = {}, {}, {}, {}
local out_c, out_s, cread, sread
local sender = P1
local function reader(vals)
    local i = 0
    return function() i = i + 1 return vals[i] end
end
net.Start = function(name) out_c = { name = name, vals = {} } end
for _, w in ipairs({ "WriteBool", "WriteUInt", "WriteInt", "WriteFloat", "WriteString", "WriteVector", "WriteEntity" }) do
    net[w] = function(v) if out_c then out_c.vals[#out_c.vals + 1] = v end end
end
for _, r in ipairs({ "ReadBool", "ReadUInt", "ReadInt", "ReadFloat", "ReadString", "ReadVector", "ReadEntity" }) do
    net[r] = function() return cread() end
end
net.Receive = function(name, fn) CRECV[name] = fn end
net.SendToServer = function()
    local m = out_c
    out_c = nil
    if not m then return end
    SENT_C[#SENT_C + 1] = m
    local fn = SRECV[m.name]
    if fn then
        local saved = sread
        sread = reader(m.vals)
        fn(#m.vals * 8, sender)
        sread = saved
    end
end
local function deliver_c(m)
    local fn = CRECV[m.name]
    if fn then
        local saved = cread
        cread = reader(m.vals)
        fn(#m.vals * 8)
        cread = saved
    end
end
local SNET = {
    Receive = function(name, fn) SRECV[name] = fn end,
    Start = function(name) out_s = { name = name, vals = {} } end,
    Send = function(to)
        local m = out_s
        out_s = nil
        if not m then return end
        m.to = to
        SENT_S[#SENT_S + 1] = m
        if to == P1 or (type(to) == "table" and to[1] == P1) then deliver_c(m) end
    end,
    Broadcast = function()
        local m = out_s
        out_s = nil
        if not m then return end
        m.to = "all"
        SENT_S[#SENT_S + 1] = m
        deliver_c(m)
    end,
}
for _, w in ipairs({ "WriteBool", "WriteUInt", "WriteInt", "WriteFloat", "WriteString", "WriteVector", "WriteEntity",
                     "WriteNormal" }) do
    SNET[w] = function(v) if out_s then out_s.vals[#out_s.vals + 1] = v end end
end
for _, r in ipairs({ "ReadBool", "ReadUInt", "ReadInt", "ReadFloat", "ReadString", "ReadVector", "ReadEntity", "ReadNormal" }) do
    SNET[r] = function() return sread() end
end
rawset(S, "net", SNET)
local function ops_sent()
    local n = 0
    for _, m in ipairs(SENT_C) do if m.name == "gsa1_setf_cmd" then n = n + 1 end end
    return n
end
-- the info messages the server sent to one player (not the broadcasts) after the first `from` messages
local function infos_to(p, from)
    local n = 0
    for i = (from or 0) + 1, #SENT_S do
        if SENT_S[i].name == "gsa1_setf_info" and SENT_S[i].to == p then n = n + 1 end
    end
    return n
end

-- loading the realms ---------------------------------------------------------------------------------------------------------
local function sload(rel)
    local src = host_read(root .. "/" .. rel)
    if not src then error("server: no file " .. rel) end
    local fn, err = host_load(src, "sv:" .. rel)
    if not fn then error(err) end
    setfenv(fn, S)
    return fn()
end
local function load_sent(name)
    local src = host_read(root .. "/entities/" .. name .. ".lua")
    if not src then return nil end
    local fn, err = host_load(src, "sv:ent:" .. name)
    if not fn then error(err) end
    local ENTT = { ClassName = name }
    rawset(S, "ENT", ENTT)
    setfenv(fn, S)
    fn()
    rawset(S, "ENT", nil)
    SCLASS[name] = ENTT
    return ENTT
end
local ok_s, err_s = pcall(function()
    sload("gsa1/sh_config.lua")
    sload("gsa1/sh_net.lua")
    sload("gsa1/feat/sh_objects.lua")
    sload("gsa1/feat/sv_objects.lua")
    sload("gsa1/feat/sh_board.lua")
    sload("gsa1/feat/sv_board.lua")
    sload("gsa1/feat/sh_setfile.lua")
    sload("gsa1/feat/sv_setfile.lua")
end)
check(ok_s, "the server's files load (sh_config, sh_net, sh_objects, sv_objects, sh_board, sv_board, sh_setfile, "
    .. "sv_setfile): %s", ok_s and "ok" or tostring(err_s))
if not ok_s then return done() end
local SG = rawget(S, "GSA1")
local SO, SB, SSF = SG.Objects, SG.Board, SG.SetFile
check(SO ~= nil and type(SO.ROWS) == "table" and SB ~= nil and SSF ~= nil, "the server has the objects table O.ROWS, the "
    .. "board feature and GSA1.SetFile")
if not (SO and SO.ROWS and SB and SSF) then return done() end
-- the rate limit has its own check (section 18); every other section sends many requests in one simulated second
local RATE, BURST = SSF.RATE, SSF.BURST
SSF.RATE, SSF.BURST = 1e6, 1e6

-- the entity classes: the real files, and a row class whose file is not in the tree yet on gsa1_base (as its file will be)
local ok_e, err_e = pcall(function()
    load_sent("gsa1_base")
    load_sent("gsa1_trigger")
    load_sent("gsa1_board_on")
    load_sent("gsa1_board_off")
end)
check(ok_e, "the real entity files gsa1_base, gsa1_trigger, gsa1_board_on, gsa1_board_off load: %s", tostring(err_e or "ok"))
local made_on_base = {}
for _, r in ipairs(SO.ROWS) do
    if not SCLASS[r.class] then
        if not load_sent(r.class) then
            SCLASS[r.class] = { ClassName = r.class, Base = "gsa1_base", Spawnable = true, GSA1Object = true }
            made_on_base[#made_on_base + 1] = r.class
        end
    end
end
info("row classes made on gsa1_base for this test (their files are other lanes' and not in the tree yet): %s",
    #made_on_base > 0 and table.concat(made_on_base, " ") or "none")

-- the client: the real config, log and menu files, then this feature's shared and client files ---------------------------------
GSA1 = nil
M.module({ features = {} })
local ok_c, err_c = pcall(function()
    M.load("gsa1/sh_config.lua")
    M.load("gsa1/cl_log.lua")
    M.load("gsa1/cl_menu.lua")
    M.load("gsa1/feat/sh_setfile.lua")
    M.load("gsa1/feat/cl_setfile.lua")
end)
check(ok_c, "the client's files load (sh_config, cl_log, cl_menu, sh_setfile, cl_setfile): %s", tostring(err_c or "ok"))
if not ok_c then return done() end
local CSF = GSA1.SetFile

-- the clock
local function run_timers()
    for i = #TIMERS, 1, -1 do
        local t = TIMERS[i]
        if M.T >= t.t then
            table.remove(TIMERS, i)
            t.fn()
        end
    end
end
local function tick(n)
    for _ = 1, n or 1 do
        M.T = M.T + 1 / 66
        srun("Think")
        M.run_hook("Think")
        run_timers()
    end
end
local function settle(max)
    for _ = 1, max or 300 do
        tick()
        if not SSF.sv.job then break end
    end
    tick(2)
end

-- 1. names and letters -------------------------------------------------------------------------------------------------------
do
    local L = SSF.LETTERS
    check(L[0] == "s" and L[1] == "eg" and L[2] == "m" and L[3] == "k" and L[4] == "ti" and L[5] == "a" and L[6] == "e" and
        L[7] == "b" and L[8] == "l", "the game's nine letters by the character's number (8C09CCE4): s eg m k ti a e b l")
    local good = 0
    for i = 0, 8 do
        local n, l = SSF.SplitFile(SSF.FileName("windy_hill", L[i]))
        if n == "windy_hill" and l == L[i] then good = good + 1 end
    end
    check(good == 9, "every letter round trips through its file name (%d of 9)", good)
    local n, l = SSF.SplitFile("windy_hill.k.txt")
    check(n == "windy_hill" and l == "k", "windy_hill.k.txt is SET windy_hill, letter K")
    local odd = { "windy_hill.txt", "windy_hill.x.txt", "a.b.k.txt", "windy_hill.k.tmp.txt", "windy hill.k.txt", ".k.txt",
                  "windy_hill.K.TXT.bak" }
    local bad = {}
    for _, f in ipairs(odd) do if SSF.SplitFile(f) then bad[#bad + 1] = f end end
    check(#bad == 0, "no SET files: windy_hill.txt, windy_hill.x.txt, a.b.k.txt, windy_hill.k.tmp.txt, a space, no name%s",
        #bad > 0 and (": " .. table.concat(bad, " ")) or "")
    local names = { "..", "a/b", "a\\b", "a;b", "%s%n", string.rep("a", 49), "a\1b", "", "a.b", "_unsaved" }
    local let = {}
    for _, s in ipairs(names) do if SSF.UserName(s) then let[#let + 1] = s end end
    check(#let == 0 and SSF.UserName(string.rep("a", 48)) and SSF.SafeName("_unsaved"),
        "names refused: .., /, \\, ;, %%s%%n, 49 characters, a control character, empty, a dot, _ (G-SA1's own)%s",
        #let > 0 and (": " .. table.concat(let, " ")) or "")
    check(not SSF.SafeMap("../x") and not SSF.SafeMap("gm_x;bind w kill") and SSF.SafeMap("gm_construct") and
        SSF.SafeMap("ttt_67thway_v14.b"), "map names: no .., no ; ; dots and digits fine")
    -- the game's rule, all nine kinds against every mix of files (own letter, else S, else none)
    local wrong = {}
    local mixes = 0
    for mask = 0, 511 do
        local have = {}
        for i = 0, 8 do if math.floor(mask / 2 ^ i) % 2 == 1 then have[L[i]] = true end end
        for k = 0, 8 do
            local want = have[L[k]] and L[k] or (have.s and "s") or nil
            local got = SSF.FileFor(k, have)
            if got ~= want then wrong[#wrong + 1] = string.format("kind %d mask %d: %s", k, mask, tostring(got)) end
        end
        mixes = mixes + 1
    end
    check(#wrong == 0, "SF.FileFor: %d mixes of files x 9 kinds, own letter else S else none%s", mixes,
        #wrong > 0 and (": " .. wrong[1]) or "")
    check(SSF.FileFor({ kind = 0, form = "skin" }, { s = true, l = true }) == "s" and
        SSF.FileFor({ kind = 0, form = "general" }, { s = true, l = true }) == "l" and
        SSF.FileFor({ kind = 8, form = "question" }, { s = true, l = true }) == "l" and SSF.FileFor(8, "S L") == "l" and
        SSF.FileFor(7, { "k" }) == nil, "Metal and Mecha Sonic (skins of kind 0) S; Super Sonic in both forms and the "
        .. "Question Mark L; a list or a text of letters; a SET with only K: none for Big")
end

-- the types from O.ROWS ------------------------------------------------------------------------------------------------------
local TYPES, BYCLASS = SSF.Types()
local ids = {}
for id in pairs(TYPES) do ids[#ids + 1] = id end
table.sort(ids)
do
    local n_rows = #SO.ROWS
    check(TYPES[1] and TYPES[2] and #TYPES[2].classes == 2 and TYPES[21] and TYPES[23] and TYPES[1001] and TYPES[1002] and
        BYCLASS.gsa1_obj_rocket_h and #BYCLASS.gsa1_obj_rocket_h == 2, "O.ROWS (%d rows) gives %d types: %s; the ring "
        .. "group's line and circle one type, a rocket's plain and armed rows one class", n_rows, #ids, table.concat(ids, " "))
    check(TYPES[1001].kinds == false and TYPES[1001].keys.enabled and TYPES[1001].keys.refillafter and
        TYPES[1002].keys.uses and not TYPES[1002].keys.refill and TYPES[1].kinds and TYPES[1].respawn,
        "board boxes take enabled= uses= (Board On also refill= refillafter= push= ground=) and no kinds= or respawn=; "
        .. "gsa1_base rows take kinds= and respawn=")
end

-- values for a record
local seed = 12345
local function rnd(n)
    seed = (seed * 1103515245 + 12345) % 2147483648
    return math.floor(seed / 7) % n
end
local function frnd(a, b) return a + (b - a) * rnd(100000) / 100000 end
local function val(f, mode)
    if not f then return 0 end
    if f.values then
        local vs = {}
        for v in pairs(f.values) do vs[#vs + 1] = v end
        table.sort(vs)
        if mode == "lo" then return vs[1] elseif mode == "hi" then return vs[#vs] end
        return vs[1 + rnd(#vs)]
    end
    local v
    if mode == "lo" then v = f.lo elseif mode == "hi" then v = f.hi else v = frnd(f.lo, f.hi) end
    if f.int or f.bool then v = math.floor(v + 0.5) end
    return v
end
local function record(T, C, mode)
    local r = { id = T.id, rp = frnd(-89, 89), ry = frnd(-179, 179), rr = frnd(-89, 89), px = frnd(-16000, 16000),
                py = frnd(-16000, 16000), pz = frnd(-16000, 16000), keys = {} }
    if mode ~= "rnd" then r.rp, r.ry, r.rr = 0, 0, 0 end
    for i, c in ipairs(SSF.COLS) do r[c] = C.cols[i] and val(C.cols[i], mode) or 0 end
    for k, v in pairs(C.when) do r[k] = v end
    for i, w in ipairs(SSF.WORDS) do if C.words[i] then r[w] = val(C.words[i], mode) end end
    if T.kinds then r.kinds = mode == "lo" and 0 or (mode == "hi" and 511 or rnd(512)) end
    if T.respawn then r.respawn = mode == "lo" and 0 or (mode == "hi" and 3600 or rnd(3600)) end
    for k, f in pairs(T.keys) do r.keys[k] = val(f, mode) end
    return r
end
local function all_records(mode, per)
    local out = {}
    for _, id in ipairs(ids) do
        local T = TYPES[id]
        for _, C in ipairs(T.classes) do
            for _ = 1, per or 1 do
                local r = record(T, C, mode)
                if id == 13 then r.sx = 0 end            -- a panel 0 (10.4)
                out[#out + 1] = r
            end
        end
    end
    return out
end
local function head(extra)
    local h = { name = "Windy Hill", author = "someone", map = MAP }
    for k, v in pairs(extra or {}) do h[k] = v end
    return h
end

-- 2. the writer and the reader: every row at both ends and at random --------------------------------------------------------
do
    local fails = {}
    for _, mode in ipairs({ "lo", "hi", "rnd" }) do
        local set = { head = head(), records = all_records(mode, mode == "rnd" and 6 or 1) }
        local text = SSF.Serialize(set)
        local p, why = SSF.Parse(text)
        if not p then
            fails[#fails + 1] = mode .. ": " .. tostring(why)
        else
            local text2 = SSF.Serialize(p)
            if text2 ~= text then fails[#fails + 1] = mode .. ": save - load - save differs" end
            if #p.records ~= #set.records then fails[#fails + 1] = mode .. ": a record went" end
        end
    end
    check(#fails == 0, "every row's class at its low ends, its high ends and at random: parsed, and save - load - save is "
        .. "the same text%s", #fails > 0 and (": " .. fails[1]) or "")
    -- sorted by type, then place
    local set = { head = head(), records = all_records("rnd", 3) }
    local text = SSF.Serialize(set)
    local last_id, sorted = 0, true
    for line in string.gmatch(text, "[^\n]+") do
        local id = tonumber(string.match(line, "^(%d+) "))
        if id and string.find(line, "^%d+ [-%d]") then
            if id < last_id then sorted = false end
            last_id = id
        end
    end
    check(sorted, "the lines are sorted by type, then place")
    local only, bad = SSF.OnlyGrammar(text)
    check(only, "a saved file holds only its grammar's characters and its rows' keys (3.8)%s", only and "" or (": " .. bad))
end

-- 3. the caps and the refusal matrix ------------------------------------------------------------------------------------------
local base = "GSA1SET 1\nmap " .. MAP .. "\nrecords 1\n1 0 0 0 0 0 0 0 0 0\nend\n"
check(SSF.Parse(base) ~= nil, "the smallest file parses")
do
    local function f(lines, n) return "GSA1SET 1\nmap " .. MAP .. "\nrecords " .. (n or 1) .. "\n" .. lines .. "\nend\n" end
    local bad = {
        ["empty"] = { "" }, ["not ours"] = { "hello\n" }, ["newer"] = { "GSA1SET 99\nmap x\nrecords 0\nend\n" },
        ["cut"] = { "GSA1SET 1\nmap " .. MAP .. "\nrecords 1\n1 0 0 0 0 0 0 0 0 0\n" },
        ["no records"] = { "GSA1SET 1\nmap " .. MAP .. "\nend\n" },
        ["no map line"] = { "GSA1SET 1\nrecords 1\n1 0 0 0 0 0 0 0 0 0\nend\n", 2 },
        ["count low"] = { f("1 0 0 0 0 0 0 0 0 0", 0), 4 }, ["count high"] = { f("1 0 0 0 0 0 0 0 0 0", 2) },
        ["count huge"] = { "GSA1SET 1\nmap " .. MAP .. "\nrecords 99999\nend\n", 3 },
        ["4,097 objects"] = { "GSA1SET 1\nmap " .. MAP .. "\nrecords 4097\nend\n", 3 },
        ["after end"] = { base .. "1 0 0 0 0 0 0 0 0 0\n", 6 },
        ["nan"] = { f("1 nan 0 0 0 0 0 0 0 0"), 4 }, ["inf"] = { f("1 0 0 0 inf 0 0 0 0 0"), 4 },
        ["-inf"] = { f("1 0 0 0 -inf 0 0 0 0 0"), 4 }, ["1e999"] = { f("1 0 0 0 1e999 0 0 0 0 0"), 4 },
        ["0x10"] = { f("1 0 0 0 0x10 0 0 0 0 0"), 4 }, ["25 characters"] = { f("1 0 0 0 " .. string.rep("1", 25) .. " 0 0 0 0 0"), 4 },
        ["far"] = { f("1 0 0 0 16385 0 0 0 0 0"), 4 }, ["short"] = { f("1 0 0"), 4 }, ["angle"] = { f("1 361 0 0 0 0 0 0 0 0"), 4 },
        ["type 0"] = { f("0 0 0 0 0 0 0 0 0 0"), 4 }, ["type 1.5"] = { f("1.5 0 0 0 0 0 0 0 0 0"), 4 },
        ["25 words"] = { f("1 0 0 0 0 0 0 0 0 0" .. string.rep(" kinds=1", 15)), 4 },
        ["513 bytes"] = { "GSA1SET 1\nname " .. string.rep("x", 508) .. "\nmap " .. MAP .. "\nrecords 0\nend\n", 2 },
        ["over 1 MiB"] = { string.rep("#\n", 524289) }, ["key"] = { f("1 0 0 0 0 0 0 0 0 0 oops"), 4 },
        ["key twice"] = { f("1 0 0 0 0 0 0 0 0 0 kinds=1 kinds=2"), 4 }, ["kinds 512"] = { f("1 0 0 0 0 0 0 0 0 0 kinds=512"), 4 },
        ["respawn 3601"] = { f("1 0 0 0 0 0 0 0 0 0 respawn=3601"), 4 },
        ["bad map"] = { "GSA1SET 1\nmap gm_x;bind w kill\nrecords 0\nend\n", 2 },
        ["dots map"] = { "GSA1SET 1\nmap ../../x\nrecords 0\nend\n", 2 },
        ["bad next"] = { "GSA1SET 1\nmap " .. MAP .. "\nnext_set ../evil\nrecords 0\nend\n", 3 },
        ["bad next letter"] = { "GSA1SET 1\nmap " .. MAP .. "\nnext_set windy.x\nrecords 0\nend\n", 3 },
        ["bad clear"] = { "GSA1SET 1\nmap " .. MAP .. "\nclear explode\nrecords 0\nend\n", 3 },
        ["twice"] = { "GSA1SET 1\nmap " .. MAP .. "\nname a\nname b\nrecords 0\nend\n", 4 },
        ["shards 0"] = { "GSA1SET 1\nmap " .. MAP .. "\nshards 0\nrecords 0\nend\n", 3 },
        ["expanded"] = { f(string.rep("2 0 0 0 0 0 0 127 16 1\n", 4096):sub(1, -2), 4096) },
        ["panel no 0"] = { f("13 0 0 0 0 0 0 1 0 0"), 4 },
        ["panel 0 for Sonic only"] = { f("13 0 0 0 0 0 0 0 0 0 kinds=1\n13 0 0 0 10 0 0 1 0 0", 2), 5 },
        ["spikes word"] = { f("18 0 0 0 0 0 0 1 0 1 wx=123"), 4 }, ["line id 32"] = { f("16 0 0 0 0 0 0 0 0 0 wx=32"), 4 },
        ["armed id 16"] = { f("23 0 0 0 0 0 0 0 0 0 wx=16"), 4 }, ["switch id 32"] = { f("15 0 0 0 0 0 0 0 32 0"), 4 },
        ["contents 9"] = { f("3 0 0 0 0 0 0 9 0 0"), 4 }, ["line spacing 401"] = { f("2 0 0 0 0 0 0 10 401 0"), 4 },
        ["circle radius 15"] = { f("2 0 0 0 0 0 0 10 15 1"), 4 }, ["ring shape 2"] = { f("2 0 0 0 0 0 0 10 40 2"), 4 },
        ["text after end"] = { base .. "x\n", 6 },
    }
    local errors, accepted, nosentence, wrongline = {}, {}, {}, {}
    local names = {}
    for name in pairs(bad) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local t = bad[name]
        local ok, a, b, ln = pcall(SSF.Parse, t[1])
        if not ok then errors[#errors + 1] = name .. ": " .. tostring(a)
        elseif a ~= nil then accepted[#accepted + 1] = name
        elseif type(b) ~= "string" or #b == 0 then nosentence[#nosentence + 1] = name
        elseif t[2] and ln ~= t[2] then wrongline[#wrongline + 1] = string.format("%s: line %s, not %d (%s)", name, tostring(ln), t[2], b) end
    end
    check(#errors == 0 and #accepted == 0 and #nosentence == 0 and #wrongline == 0,
        "the refusal matrix: %d bad files, each refused with a sentence (and its line where it has one), none raised an "
        .. "error%s", #names, (#errors > 0 and ("; error " .. errors[1])) or (#accepted > 0 and ("; accepted " ..
        table.concat(accepted, ", "))) or (#nosentence > 0 and ("; no sentence " .. nosentence[1])) or
        (#wrongline > 0 and ("; " .. wrongline[1])) or "")
    local _, why = SSF.Parse(bad["switch id 32"][1])
    check(why == "line 4: O SWITCH: sy 32 is out of range", "the sentence names the line, the object and the value: \"%s\"",
        tostring(why))
    local _, why2 = SSF.Parse(bad["panel 0 for Sonic only"][1])
    check(string.find(tostring(why2), "panel 0 for Dr. Eggman", 1, true) ~= nil, "a panel 0 only Sonic runs is no panel 0 "
        .. "for the others (RS.3): \"%s\"", tostring(why2))
    -- every field of every row one step past each bound
    local past, missed = 0, {}
    for _, id in ipairs(ids) do
        local T = TYPES[id]
        for _, C in ipairs(T.classes) do
            local function try(mut, what)
                local r = record(T, C, "lo")
                if id == 13 then r.sx = 0 end
                mut(r)
                local text = SSF.Serialize({ head = head(), records = { r } })
                -- the writer rounds; write the value raw
                local p = SSF.Parse(text)
                past = past + 1
                if p then missed[#missed + 1] = string.format("%d %s %s", id, C.class, what) end
            end
            for i, c in ipairs(SSF.COLS) do
                local fl = C.cols[i]
                if fl and not fl.values then
                    local step = (fl.int or fl.bool) and 1 or 0.25
                    if not C.when[c] then
                        try(function(r) r[c] = fl.lo - step end, c .. " below " .. fl.lo)
                        try(function(r) r[c] = fl.hi + step end, c .. " above " .. fl.hi)
                    end
                end
            end
            for i, w in ipairs(SSF.WORDS) do
                local fl = C.words[i]
                if fl then
                    try(function(r) r[w] = fl.hi + 1 end, w .. " above " .. fl.hi)
                    try(function(r) r[w] = fl.lo - 1 end, w .. " below " .. fl.lo)
                end
            end
            for k, fl in pairs(T.keys) do
                try(function(r) r.keys[k] = fl.hi + 1 end, k .. " above " .. fl.hi)
            end
        end
    end
    check(#missed == 0 and past > 60, "every column, word and key of every row one step past its bounds: %d files, all "
        .. "refused%s", past, #missed > 0 and (": accepted " .. table.concat(missed, ", ")) or "")
    -- the good oddities
    local good = { ["crlf"] = "GSA1SET 1\r\nmap " .. MAP .. "\r\nrecords 1\r\n1 0 0 0 0 0 0 0 0 0\r\nend\r\n",
                   ["bom"] = "\239\187\191" .. base, ["comment"] = "# hi\n" .. base,
                   ["unknown key"] = "GSA1SET 1\nmap " .. MAP .. "\nsomething 1\nrecords 1\n1 0 0 0 0 0 0 0 0 0 newkey=3\nend\n",
                   ["unknown type"] = "GSA1SET 1\nmap " .. MAP .. "\nrecords 2\n999 0 0 0 0 0 0 0 0 0\n1 0 0 0 0 0 0 0 0 0\nend\n",
                   ["unused column"] = "GSA1SET 1\nmap " .. MAP .. "\nrecords 1\n1 0 0 0 0 0 0 5 6 7\nend\n",
                   ["type 28 (reserved)"] = "GSA1SET 1\nmap " .. MAP .. "\nrecords 1\n28 0 0 0 0 0 0 0 0 0\nend\n",
                   ["next_map no next_set"] = "GSA1SET 1\nmap " .. MAP .. "\nclear next\nnext_map gm_flatgrass\nrecords 0\nend\n",
                   ["next_set with a letter"] = "GSA1SET 1\nmap " .. MAP .. "\nnext_set windy_hill_2.k\nrecords 0\nend\n",
                   ["a gap in the panels"] = "GSA1SET 1\nmap " .. MAP .. "\nrecords 2\n13 0 0 0 0 0 0 0 0 0\n13 0 0 0 9 9 9 2 0 0\nend\n" }
    local gbad = {}
    for name, t in pairs(good) do
        local s, w = SSF.Parse(t)
        if not s then gbad[#gbad + 1] = name .. ": " .. tostring(w) end
    end
    check(#gbad == 0, "accepted: CR LF, a byte order mark, comments, an unknown key, an unknown type, a column the type does "
        .. "not read, type 28, next_map without next_set (No SET at the next stage), next_set with a letter, a gap in the "
        .. "panels%s", #gbad > 0 and (": " .. gbad[1]) or "")
    local s = SSF.Parse(good["unknown type"])
    check(s and #s.records == 1 and s.skippedTypes == 1 and s.skipped[999] == 1 and s.firstSkip == 4,
        "an unknown type: skipped, counted, its line kept")
    s = SSF.Parse(good["unknown key"])
    check(s and s.unknownKeys == 2, "unknown keys (a header key, an object key): ignored and counted (%s)", s and s.unknownKeys or "-")
    s = SSF.Parse(good["unused column"])
    check(s and s.records[1].sx == 0 and s.records[1].sz == 0, "a column the type does not read goes no further")
    s = SSF.Parse("GSA1SET 1\nname %s%n\1\2 evil\nmap " .. MAP .. "\nrecords 0\nend\n")
    check(s and s.head.name == "%s%n evil", "control characters out, a name stays text")
    -- the server's cap
    local many = { head = head(), records = {} }
    for i = 1, 65 do many.records[i] = { id = 1, rp = 0, ry = 0, rr = 0, px = i, py = 0, pz = 0, keys = {} } end
    local mt = SSF.Serialize(many)
    local s65, w65 = SSF.Parse(mt, { max = 64 })
    check(s65 == nil and string.find(tostring(w65), "65 objects; at most 64", 1, true) ~= nil, "gsa1_sv_setfile_max: 65 "
        .. "objects against 64 refused with the number (\"%s\")", tostring(w65))
end

-- 4. a full file, and the fuzz (MEASURED here, in Garry's Mod's LuaJIT) -----------------------------------------------------
do
    local big = { head = head({ clear = "next", next_map = "gm_flatgrass", next_set = "windy_hill_2" }), records = {} }
    local all = all_records("rnd", 1)
    for i = 1, SSF.MAX_RECORDS do
        local r = all[1 + (i % #all)]
        local c = {}
        for k, v in pairs(r) do c[k] = v end
        c.px, c.py, c.pz = frnd(-16000, 16000), frnd(-16000, 16000), frnd(-16000, 16000)
        if c.id == 2 then c.sx = 8 end                 -- (the expanded count is its own check)
        big.records[i] = c
    end
    local t0 = host_clock()
    local text = SSF.Serialize(big)
    local t1 = host_clock()
    local set, why = SSF.Parse(text)
    local t2 = host_clock()
    check(set ~= nil and #set.records == SSF.MAX_RECORDS and #text < SSF.MAX_BYTES, "a file of 4,096 objects parses: %d "
        .. "bytes (%.1f a line), written in %.1f ms, read in %.1f ms (MEASURED, this LuaJIT)%s", #text,
        #text / SSF.MAX_RECORDS, (t1 - t0) * 1000, (t2 - t1) * 1000, set and "" or (": " .. tostring(why)))
    check(set and SSF.Serialize(set) == text, "the 4,096 objects: save - load - save is the same text")
    local small = SSF.Serialize({ head = head(), records = all_records("rnd", 2) })
    local errors, accepted, worst = 0, 0, 0
    local first_err
    local tf = host_clock()
    for it = 1, 20000 do
        local t
        if it % 2 == 0 then
            local b = {}
            for i = 1, 40 + rnd(400) do b[i] = string.char(rnd(256)) end
            t = table.concat(b)
        else
            t = small
            for _ = 1, 1 + rnd(6) do
                local p = 1 + rnd(#t)
                local ch = (rnd(2) == 0) and string.char(48 + rnd(10)) or string.char(rnd(256))
                t = string.sub(t, 1, p - 1) .. ch .. string.sub(t, p + 1)
            end
        end
        local c0 = host_clock()
        local ok, a = pcall(SSF.Parse, t)
        worst = math.max(worst, host_clock() - c0)
        if not ok then
            errors = errors + 1
            first_err = first_err or tostring(a)
        elseif a then
            accepted = accepted + 1
        end
    end
    check(errors == 0, "fuzz: 20,000 random and mutated files, no Lua error (%d accepted, inside every bound; %.2f s, worst "
        .. "%.2f ms)%s", accepted, host_clock() - tf, worst * 1000, first_err and (": " .. first_err) or "")
end

-- 5. no way to run anything: the feature's files hold none of the calls that run text or decode tables (10.1) ---------------
do
    local found = {}
    local banned = { "RunString", "CompileString", "loadstring", "include", "util.JSONToTable", "net.ReadTable",
                     "CompileFile", "setfenv" }
    for _, f in ipairs({ "gsa1/feat/sh_setfile.lua", "gsa1/feat/sv_setfile.lua", "gsa1/feat/cl_setfile.lua" }) do
        local src = host_read(root .. "/" .. f) or ""
        for _, b in ipairs(banned) do
            if string.find(src, b, 1, true) then found[#found + 1] = f .. ": " .. b end
        end
        -- a switch never loads (7.4): no listener on a character change in the SET files
        for _, h in ipairs({ "GSA1CharacterCreated", "GSA1CharacterRemoved", "GSA1CharacterSwitched" }) do
            if string.find(src, h, 1, true) then found[#found + 1] = f .. ": " .. h end
        end
    end
    check(#found == 0, "no RunString, CompileString, loadstring, include, util.JSONToTable, net.ReadTable (nor CompileFile, "
        .. "setfenv) in feat/*_setfile.lua, and no listener on a character change%s", #found > 0 and (": " ..
        table.concat(found, ", ")) or "")
end

-- the map's objects ------------------------------------------------------------------------------------------------------------
local function spawn_record(r)
    local ent, why = SSF.MakeEntity(r, P1)
    return ent, why
end
local function objects_now()
    local n = 0
    for _, e in ipairs(SSF.Entities()) do n = n + 1 end
    return n
end
local function signature()
    local recs = SSF.CurrentRecords()
    return SSF.RecordsText(recs), #recs
end
local function clear_map()
    for _, e in ipairs(live()) do e:Remove() end
    tick(1)
end
local function req(op, name, letter, flags, how, folder)
    CSF.Send(op, name, letter, flags or 0, how or "hand", folder)
end
local function info_c() return CSF.Info() end

-- 6. Save: every row's class on the map, the board boxes beside O.all ----------------------------------------------------------
local SAVED_TEXT
do
    clear_map()
    local recs = all_records("rnd", 2)
    local made, why = 0, nil
    for _, r in ipairs(recs) do
        local e, w = spawn_record(r)
        if e then made = made + 1 else why = why or w end
    end
    tick(2)
    local boxes = #live("gsa1_board_on") + #live("gsa1_board_off")
    local in_all = 0
    for _, e in ipairs(live("gsa1_board_on")) do if SO.all[e] then in_all = in_all + 1 end end
    check(made == #recs and boxes == 4 and in_all == 0, "%d objects of every row placed (the board boxes: %d, none in O.all, "
        .. "as GSA1Trigger entities)%s", made, boxes, why and (": " .. why) or "")
    CSF.cl.page.name = "windy_hill"
    CSF.cl.page.saveLetter = "s"
    FS.writes = {}
    CSF.PageSave()
    local path = "gsa1/sets/" .. MAP .. "/windy_hill.s.txt"
    SAVED_TEXT = FS.data[path]
    local tmp_written, renamed = false, false
    for _, w in ipairs(FS.writes) do
        if w[1] == "write" and string.find(w[2], "windy_hill.s.tmp.txt", 1, true) then tmp_written = true end
        if w[1] == "rename" and w[3] then renamed = true end
    end
    check(SAVED_TEXT ~= nil and tmp_written and renamed and FS.data["gsa1/sets/" .. MAP .. "/windy_hill.s.tmp.txt"] == nil,
        "Save: <name>.<letter>.tmp.txt written, read back, renamed over the file (%s)", path)
    local p = SAVED_TEXT and SSF.Parse(SAVED_TEXT)
    local n1001, n1002 = 0, 0
    for _, r in ipairs(p and p.records or {}) do
        if r.id == 1001 then n1001 = n1001 + 1 elseif r.id == 1002 then n1002 = n1002 + 1 end
    end
    check(p and #p.records == #recs and n1001 == 2 and n1002 == 2 and p.head.map == MAP and
        string.find(SAVED_TEXT, "# saved by G-SA1", 1, true) ~= nil, "the file: %d objects, the Board On and Off boxes as "
        .. "types 1001 / 1002 (%d / %d), its map line, \"# saved by G-SA1\"", p and #p.records or -1, n1001, n1002)
    local I = info_c()
    check(I.loaded and I.name == "windy_hill" and I.letter == "s" and not I.changed and string.find(last_chat(),
        "Saved windy_hill.s.txt: " .. #recs .. " objects", 1, true) ~= nil, "after Save the page's status names the SET "
        .. "and its letter, not changed since saved; the chat says how many were saved (\"%s\")", last_chat())
    -- a board box's keys in its line
    local onl
    for line in string.gmatch(SAVED_TEXT or "", "[^\n]+") do if string.find(line, "^1001 ") then onl = onl or line end end
    check(onl and string.find(onl, "enabled=", 1, true) and string.find(onl, "refillafter=", 1, true) and
        string.find(onl, "push=", 1, true) and not string.find(onl, "kinds=", 1, true), "a Board On line carries its "
        .. "size and keys (%s)", tostring(onl))
    -- the combo's letter: Knuckles' file beside it
    CSF.cl.page.saveLetter = "k"
    CSF.PageSave()
    check(FS.data["gsa1/sets/" .. MAP .. "/windy_hill.k.txt"] ~= nil, "\"Save as the file for\" Knuckles makes "
        .. "windy_hill.k.txt beside it")
    CSF.cl.page.saveLetter = "s"
    CSF.PageSave()
    check(FS.data[path] == SAVED_TEXT, "saving the same objects again gives the same file")
    -- a panel chain without its panel 0 is saved, with a warning (a person may be mid-work); its load is refused (10.4)
    local zero = {}
    for _, e in ipairs(live("gsa1_obj_jump_panel")) do
        if e:GetPanelNumber() == 0 then zero[#zero + 1] = e e:SetPanelNumber(5) end
    end
    CSF.cl.page.name = "midwork"
    CSF.PageSave()
    local midwork = FS.data["gsa1/sets/" .. MAP .. "/midwork.s.txt"]
    check(midwork ~= nil and string.find(last_chat(), "will not load until it has one: jump panels without a panel 0", 1,
        true) ~= nil and SSF.Parse(midwork) == nil, "jump panels without a panel 0 are saved with a warning; the file's "
        .. "load is refused (\"%s\")", last_chat())
    for _, e in ipairs(zero) do e:SetPanelNumber(0) end
    FS.data["gsa1/sets/" .. MAP .. "/midwork.s.txt"] = nil
    CSF.cl.page.name = "windy_hill"
    CSF.PageSave()
    -- a failed write leaves the old file
    FS.failWrite = "gsa1/sets/" .. MAP .. "/windy_hill.s.tmp.txt"
    CSF.PageSave()
    FS.failWrite = nil
    check(FS.data[path] == SAVED_TEXT and string.find(last_chat(), "could not be written", 1, true) ~= nil,
        "a failed write says so and leaves the old file (\"%s\")", last_chat())
    -- Garry's Mod's rename refused: written directly
    FS.renameOk = false
    CSF.PageSave()
    FS.renameOk = true
    check(FS.data[path] == SAVED_TEXT and FS.data["gsa1/sets/" .. MAP .. "/windy_hill.s.tmp.txt"] == nil,
        "a refused rename: the file is written directly and the .tmp is gone")
    -- the old file is never lost (the verifier's LOW, 2026-12-13), an object moved so the new text differs: (b) no rename and
    -- the write refused: the old file stays, the new text in the .tmp; (c) the old one renamed aside but the new one not put
    -- in place: the old one renamed back; (a) no rename: written over in place; (d) the normal way leaves no .old.txt
    do
        local tmp = "gsa1/sets/" .. MAP .. "/windy_hill.s.tmp.txt"
        local aside = "gsa1/sets/" .. MAP .. "/windy_hill.s.old.txt"
        local sp = live("gsa1_obj_spring")[1]
        local q = sp:GetPos()
        sp:SetPos(Vector(q.x + 64, q.y, q.z))
        FS.renameOk, FS.failWrite = false, path
        CHATS = {}
        CSF.PageSave()
        FS.renameOk, FS.failWrite = true, nil
        local new_text = FS.data[tmp]
        local b_chat = last_chat()
        local b_ok = FS.data[path] == SAVED_TEXT and new_text ~= nil and new_text ~= SAVED_TEXT and FS.data[aside] == nil and
            string.find(b_chat, "could not be written; the old one is kept (the new one is in windy_hill.s.tmp.txt)", 1,
            true) ~= nil
        FS.failRename, FS.failWrite = tmp, path
        CHATS = {}
        CSF.PageSave()
        FS.failRename, FS.failWrite = nil, nil
        local c_chat = last_chat()
        local c_ok = FS.data[path] == SAVED_TEXT and FS.data[tmp] == new_text and FS.data[aside] == nil and
            string.find(c_chat, "the old one is kept", 1, true) ~= nil
        FS.renameOk = false
        CSF.PageSave()
        FS.renameOk = true
        local a_ok = new_text ~= nil and FS.data[path] == new_text and FS.data[tmp] == nil and FS.data[aside] == nil
        sp:SetPos(Vector(q.x, q.y, q.z))
        CSF.PageSave()
        local d_ok = FS.data[path] == SAVED_TEXT and FS.data[tmp] == nil and FS.data[aside] == nil
        check(b_ok and c_ok and a_ok and d_ok, "Save never loses the old file: no rename and the write refused, the old file "
            .. "kept and the new text in the .tmp (%s, \"%s\"); renamed aside but the new one not put in place, renamed back "
            .. "(%s, \"%s\"); no rename, written over in place (%s); the normal way leaves no .old.txt and the same text "
            .. "again (%s)", tostring(b_ok), b_chat, tostring(c_ok), c_chat, tostring(a_ok), tostring(d_ok))
    end
    -- names refused before anything is written
    local nw = #FS.writes
    for _, bad in ipairs({ "..", "a/b", "%s%n", string.rep("x", 49), "_mine" }) do
        CSF.cl.page.name = bad
        CSF.PageSave()
    end
    check(#FS.writes == nw, "bad names are refused before anything is written")
    CSF.cl.page.name = "windy_hill"
end

-- 7. Load: clear, load, everything back (the board boxes with their size and keys too) -------------------------------------------
do
    local before = signature()
    clear_map()
    check(objects_now() == 0, "the map is empty")
    local loading_seen, loaded_seen, removed_before_loading = 0, 0, false
    local order = {}
    M.hooks.GSA1SetLoading = { t = function() loading_seen = loading_seen + 1 order[#order + 1] = "loading" end }
    M.hooks.GSA1SetLoaded = { t = function() loaded_seen = loaded_seen + 1 order[#order + 1] = "loaded" end }
    local ok = CSF.Load("windy_hill", "s", "charselect")
    local loading_now = CSF.Loading()
    tick(1)
    local partial = objects_now()
    settle()
    local after, n = signature()
    check(ok and loading_now and after == before and n > 0, "Load (Character Select's way, SF.Load): every object back with "
        .. "every value, %d objects; SF.Loading() true from the call", n)
    check(partial <= SSF.PER_TICK and partial > 0, "at most 64 a tick (%d after the first)", partial)
    check(loading_seen == 1 and loaded_seen == 1 and order[1] == "loading" and not CSF.Loading(), "GSA1SetLoading once, "
        .. "then GSA1SetLoaded once; SF.Loading() false after it (%s)", table.concat(order, " "))
    local on = live("gsa1_board_on")
    local ok_box = #on == 2
    for _, e in ipairs(on) do
        ok_box = ok_box and e:GetWidth() >= 32 and e:GetHeight() <= 8192 and type(e:GetEnabled()) == "boolean"
    end
    check(ok_box and #live("gsa1_board_off") == 2, "the Board On and Board Off boxes are made again with their size and "
        .. "keys (2 + 2, the real gsa1_trigger NetworkVars)")
    local I = info_c()
    check(I.loaded and I.name == "windy_hill" and I.letter == "s" and I.how == "charselect" and not I.changed,
        "the loaded SET: windy_hill, S, chosen on Character Select, not changed since saved")
    -- save - load - save through the real entities
    CSF.PageSave()
    check(FS.data["gsa1/sets/" .. MAP .. "/windy_hill.s.txt"] == SAVED_TEXT, "save - load - save through the entities "
        .. "(single precision) is the same text")
    -- a listener that comes after GSA1SetLoaded does not wait
    check(not CSF.Loading(), "a listener arriving after GSA1SetLoaded finds SF.Loading() false")
    -- the cleanup registration
    local cl = 0
    for _, c in ipairs(P1.cleanups) do if c[1] == "gsa1_objects" or c[1] == "gsa1_triggers" then cl = cl + 1 end end
    check(cl >= n and P1.counts == 0, "loaded objects are registered for Utilities > Cleanup (%d) and do not count "
        .. "against the placing limit", cl)
end

-- 7b. a board box's Bool keys (M-18; the verifier's MEDIUM, 2026-12-13): Enabled and Refill saved off come back off. The boxes
-- are made the spawn menu's way (ents.Create, Spawn: B.ServerInit's defaults) and set as the Edit rows set them (true / false);
-- the file's enabled=0 / refill=0 must reach the NetworkVars as false, never as the number 0 (Lua's truth makes 0 true, and a
-- strict SetDTBool raises on it) -------------------------------------------------------------------------------------------------
do
    local dir = "gsa1/sets/" .. MAP .. "/"
    clear_map()
    local bad0 = #BOOL_BAD
    local function box(cls, x, w, l, h)
        local e = make_entity(cls)
        e:SetPos(Vector(x, 64, 0))
        e:Spawn()
        e:SetWidth(w)
        e:SetLength(l)
        e:SetHeight(h)
        return e
    end
    local a = box("gsa1_board_on", 0, 300, 400, 500)
    a:SetEnabled(false)
    a:SetRefill(false)
    a:SetUses(1)
    a:SetPush(2)
    a:SetGround(3)
    a:SetRefillAfter(12.5)
    box("gsa1_board_on", 1000, 320, 420, 520)               -- Enabled and Refill left on (B.Defaults)
    local c = box("gsa1_board_off", 2000, 340, 440, 540)
    c:SetEnabled(false)
    c:SetUses(1)
    tick(1)
    CSF.cl.page.name = "boxkeys"
    CSF.cl.page.saveLetter = "s"
    CSF.PageSave()
    CSF.cl.page.name = "windy_hill"
    local text = FS.data[dir .. "boxkeys.s.txt"] or ""
    local function line_with(id, size)
        for l in string.gmatch(text, "[^\n]+") do
            if string.find(l, "^" .. id .. " ") and string.find(l, " " .. size .. " ", 1, true) then return l end
        end
    end
    local la, lb, lc = line_with(1001, "300 400 500"), line_with(1001, "320 420 520"), line_with(1002, "340 440 540")
    check(la and string.find(la, "enabled=0", 1, true) and string.find(la, "refill=0", 1, true) and lb and
        string.find(lb, "enabled=1", 1, true) and string.find(lb, "refill=1", 1, true) and lc and
        string.find(lc, "enabled=0", 1, true), "boxes set off in the Edit rows are saved off: \"%s\"; \"%s\"; \"%s\"",
        tostring(la), tostring(lb), tostring(lc))
    local p = SSF.Parse(text)
    local function find(cls, w)
        for _, e in ipairs(live(cls)) do if math.abs(e:GetWidth() - w) < 0.01 then return e end end
    end
    local function desc(e)
        if not e then return "missing" end
        return string.format("Enabled %s, Refill %s", tostring(e:GetEnabled()), tostring(e.GetRefill and e:GetRefill()))
    end
    -- Save, clear, Load: every box with its size and keys back, Enabled and Refill off where they were off
    clear_map()
    req(SSF.OP.LOAD, "boxkeys", "s", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    local A, B2, C = find("gsa1_board_on", 300), find("gsa1_board_on", 320), find("gsa1_board_off", 340)
    check(A and A:GetEnabled() == false and A:GetRefill() == false and A:GetUses() == 1 and A:GetPush() == 2 and
        A:GetGround() == 3 and A:GetRefillAfter() == 12.5 and A:GetLength() == 400 and A:GetHeight() == 500 and
        B2 and B2:GetEnabled() == true and B2:GetRefill() == true and C and C:GetEnabled() == false and C:GetUses() == 1,
        "round trip: the Board On saved off and without refill comes back off and without refill (%s), the one left on "
        .. "comes back on (%s), the Board Off saved off comes back off (%s), every size and key back", desc(A), desc(B2),
        desc(C))
    check(p ~= nil and signature() == SSF.RecordsText(p.records), "save - load: the boxes' lines are the file's lines")
    -- a file written by hand: enabled=0 refill=0 make boxes that are off and do not refill
    FS.data[dir .. "boxhand.s.txt"] = "GSA1SET 1\nmap " .. MAP .. "\nrecords 2\n1001 0 0 0 0 0 0 256 256 192 enabled=0 "
        .. "refill=0\n1002 0 0 0 512 0 0 288 256 192 enabled=0\nend\n"
    req(SSF.OP.LOAD, "boxhand", "s", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    local H1, H2 = find("gsa1_board_on", 256), find("gsa1_board_off", 288)
    check(H1 and H1:GetEnabled() == false and H1:GetRefill() == false and H2 and H2:GetEnabled() == false,
        "a file written by hand with enabled=0 refill=0: the boxes are off and do not refill (%s; %s)", desc(H1), desc(H2))
    check(#BOOL_BAD == bad0, "these saves and loads gave no Bool NetworkVar anything but true or false (%d%s)",
        #BOOL_BAD - bad0, BOOL_BAD[bad0 + 1] and (", the first " .. BOOL_BAD[bad0 + 1]) or "")
    FS.data[dir .. "boxkeys.s.txt"], FS.data[dir .. "boxhand.s.txt"] = nil, nil
    -- the map as section 8 finds it: windy_hill loaded, not changed since
    CSF.Load("windy_hill", "s", "charselect")
    settle()
end

-- 8. a hostile file changes nothing; the board boxes' hostile rows ---------------------------------------------------------------
do
    local before, n = signature()
    local dir = "gsa1/sets/" .. MAP .. "/"
    local lines = {}
    for line in string.gmatch(SAVED_TEXT, "[^\n]+") do lines[#lines + 1] = line end
    -- a number changed to 99999 in Notepad
    local bad_line
    for i, line in ipairs(lines) do
        if string.find(line, "^9 ") then
            local t = {}
            for w in string.gmatch(line, "%S+") do t[#t + 1] = w end
            t[9] = "99999"
            lines[i] = table.concat(t, " ")
            bad_line = i
            break
        end
    end
    FS.data[dir .. "hostile.s.txt"] = table.concat(lines, "\n") .. "\n"
    CHATS = {}
    req(SSF.OP.LOAD, "hostile", "s")
    settle()
    local after = signature()
    check(after == before and string.find(last_chat(), "line " .. tostring(bad_line) .. ": SPRING: sy 99999 is out of "
        .. "range", 1, true) ~= nil, "a spring's number changed to 99999: refused with its line number, nothing on the map "
        .. "changed (\"%s\")", last_chat())
    -- board rows: a size out of 32..8192, a key out of its bound
    local function box_file(line) return "GSA1SET 1\nmap " .. MAP .. "\nrecords 1\n" .. line .. "\nend\n" end
    FS.data[dir .. "box1.s.txt"] = box_file("1001 0 0 0 0 0 0 31 256 192 enabled=1")
    FS.data[dir .. "box2.s.txt"] = box_file("1001 0 0 0 0 0 0 256 8193 192")
    FS.data[dir .. "box3.s.txt"] = box_file("1001 0 0 0 0 0 0 256 256 192 push=3")
    FS.data[dir .. "box4.s.txt"] = box_file("1002 0 0 0 0 0 0 256 256 192 uses=2")
    local refused = {}
    for i = 1, 4 do
        CHATS = {}
        req(SSF.OP.LOAD, "box" .. i, "s")
        settle()
        if string.find(last_chat(), "line 4:", 1, true) and signature() == before then refused[#refused + 1] = i end
    end
    check(#refused == 4, "hostile box rows (a width 31, a length 8193, push=3, a Board Off's uses=2): each refused with "
        .. "its line number, nothing changed (%d of 4)", #refused)
    -- kinds= and respawn= on a box: ignored and counted as unknown keys
    local p = SSF.Parse(box_file("1001 0 0 0 0 0 0 256 256 192 kinds=3 respawn=5 refill=0"))
    check(p and p.unknownKeys == 2 and p.records[1].keys.refill == 0 and p.records[1].kinds == nil,
        "kinds= and respawn= on a board box: ignored and counted as unknown keys (%s)", p and p.unknownKeys or "refused")
    -- a cut file and an empty one
    FS.data[dir .. "cut.s.txt"] = string.sub(SAVED_TEXT, 1, math.floor(#SAVED_TEXT / 2))
    FS.data[dir .. "empty.s.txt"] = ""
    local ok_cut = true
    for _, nme in ipairs({ "cut", "empty" }) do
        CHATS = {}
        req(SSF.OP.LOAD, nme, "s")
        settle()
        ok_cut = ok_cut and signature() == before and string.find(last_chat(), "refused", 1, true) ~= nil
    end
    check(ok_cut, "a file cut in half and an empty file: refused, nothing changed")
    -- over 1 MiB: refused unread
    FS.data[dir .. "huge.s.txt"] = string.rep("#", SSF.MAX_BYTES + 1)
    FS.reads = {}
    CHATS = {}
    req(SSF.OP.LOAD, "huge", "s")
    check(read_count(dir .. "huge.s.txt") == 0 and string.find(last_chat(), "at most 1048576", 1, true) ~= nil,
        "a file over 1 MiB is refused unread (\"%s\")", last_chat())
    for _, nme in ipairs({ "hostile", "box1", "box2", "box3", "box4", "cut", "empty", "huge" }) do FS.data[dir .. nme .. ".s.txt"] = nil end
    -- the server's cap
    local many = { "GSA1SET 1", "map " .. MAP, "records 65" }
    for i = 1, 65 do many[#many + 1] = "1 0 0 0 " .. (i * 32) .. " 0 0 0 0 0" end
    many[#many + 1] = "end"
    FS.data[dir .. "many.s.txt"] = table.concat(many, "\n") .. "\n"
    S.GetConVar("gsa1_sv_setfile_max"):SetString("64")
    CHATS = {}
    req(SSF.OP.LOAD, "many", "s", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    FS.data[dir .. "many.s.txt"] = nil
    check(signature() == before and string.find(last_chat(), "at most 64 may be loaded here", 1, true) ~= nil,
        "gsa1_sv_setfile_max 64: a bigger SET is refused with its number (\"%s\")", last_chat())
    S.GetConVar("gsa1_sv_setfile_max"):SetString("4096")
    -- no room for the entities
    EDICTS = 8000
    CHATS = {}
    req(SSF.OP.LOAD, "windy_hill", "s", SSF.FLAG.CONFIRM_UNSAVED + SSF.FLAG.ADD)
    settle()
    EDICTS = 300
    check(signature() == before and string.find(last_chat(), "more entities than this map has room for", 1, true) ~= nil,
        "a SET that needs more entities than the map has room for: refused (\"%s\")", last_chat())
end

-- 9. changed since saved; Replace keeps unsaved work as _unsaved.<letter>.txt; Add is one undo ----------------------------------
do
    local dir = "gsa1/sets/" .. MAP .. "/"
    tick(80)                                              -- (the second's cache)
    SSF.sv.changedAt = nil
    check(info_c().changed == false or not SSF.Changed(), "just loaded: not changed since saved")
    -- a load by hand right after an edit asks first, whatever the status's cache says (the verifier's LOW, 2026-12-13: a
    -- status 0.6 s before had cached "not changed", and the load removed an object moved 0.3 s before without asking)
    do
        local sp = live("gsa1_obj_spring")[1]
        CSF.RequestStatus()                                   -- the status answer caches "not changed"
        tick(20)
        local q = sp:GetPos()
        sp:SetPos(Vector(q.x + 64, q.y, q.z))                 -- 0.3 s later an object is moved (a Physics Gun drop)
        tick(20)
        QUERIES = {}
        local moved = signature()
        req(SSF.OP.LOAD, "windy_hill", "s")                   -- 0.6 s after the status, by hand
        settle()
        check(#QUERIES == 1 and string.find(QUERIES[1].text, "not saved", 1, true) ~= nil and signature() == moved and
            not sp.removed, "a load by hand 0.6 s after a status and 0.3 s after an object moved: the page asks first, "
            .. "nothing is removed (\"%s\")", QUERIES[1] and QUERIES[1].text or "no question")
        sp:SetPos(Vector(q.x, q.y, q.z))
        SSF.sv.changedAt = nil
    end
    local spring = live("gsa1_obj_spring")[1]
    -- an object added, moved (a Physics Gun drop) or removed is a change too; each put back, the map is the file again
    local function changed_now()
        SSF.sv.changedAt = nil
        return SSF.Changed() == true
    end
    local extra = spawn_record({ id = 1, line = 0, rp = 0, ry = 0, rr = 0, px = 1000, py = 1000, pz = 16, sx = 0, sy = 0,
                                 sz = 0, keys = {} })
    tick(1)
    local c_add = extra ~= nil and changed_now()
    if extra then extra:Remove() end
    tick(1)
    local c_back1 = changed_now()
    local p0 = spring:GetPos()
    local x0, y0, z0 = p0.x, p0.y, p0.z
    spring:SetPos(Vector(x0 + 64, y0, z0))
    local c_move = changed_now()
    spring:SetPos(Vector(x0, y0, z0))
    local c_back2 = changed_now()
    local victim = live("gsa1_obj_ring")[1]
    local vrec = victim and SSF.RecordOf(victim)
    if victim then victim:Remove() end
    tick(1)
    local c_remove = victim ~= nil and changed_now()
    if vrec then spawn_record(vrec) end
    tick(1)
    local c_back3 = changed_now()
    check(c_add and c_move and c_remove and not c_back1 and not c_back2 and not c_back3, "changed since saved: an object "
        .. "added (%s), moved (%s), removed (%s); each put back: not changed (%s, %s, %s)", tostring(c_add), tostring(c_move),
        tostring(c_remove), tostring(c_back1), tostring(c_back2), tostring(c_back3))
    spring:SetAddYSpeed(12.5)
    SSF.sv.changedAt = nil
    check(SSF.Changed() == true, "a NetworkVar changed (Edit Properties): changed since saved")
    -- by hand the page asks first
    QUERIES = {}
    CHATS = {}
    local before = signature()
    req(SSF.OP.LOAD, "windy_hill", "k")
    settle()
    check(#QUERIES == 1 and string.find(QUERIES[1].text, "not saved", 1, true) ~= nil and signature() == before,
        "Load by hand with unsaved objects: the page asks first, nothing changes until yes (\"%s\")",
        QUERIES[1] and QUERIES[1].text or "no question")
    local pending = QUERIES[1]
    if pending then pending.yes() end
    settle()
    local unsaved = FS.data[dir .. "_unsaved.s.txt"]
    local up = unsaved and SSF.Parse(unsaved)
    check(up and SSF.RecordsText(up.records) == before, "yes: the old objects are kept as _unsaved.s.txt (the letter of the "
        .. "file that was on the map) and the K file is loaded")
    check(info_c().letter == "k" and info_c().name == "windy_hill", "the loaded SET is now Knuckles' file (K), loaded by hand")
    -- Add to what is here: both, one undo block
    local n0 = objects_now()
    UNDOS = {}
    req(SSF.OP.LOAD, "windy_hill", "s", SSF.FLAG.ADD)
    settle()
    local n1 = objects_now()
    check(n1 == 2 * n0 and #UNDOS == 1 and #UNDOS[1].ents == n0 and UNDOS[1].ply == P1,
        "Add to what is here: both SETs' objects (%d + %d), one undo block of the added ones (%d)", n0, n1 - n0,
        UNDOS[1] and #UNDOS[1].ents or 0)
    -- at most 64 entities a tick: 200 rings take four ticks (64, 128, 192, 200)
    local lines = { "GSA1SET 1", "map " .. MAP, "records 200" }
    for i = 1, 200 do lines[#lines + 1] = "1 0 0 0 " .. (i * 16) .. " 32 0 0 0 0" end
    lines[#lines + 1] = "end"
    FS.data[dir .. "ticks.s.txt"] = table.concat(lines, "\n") .. "\n"
    req(SSF.OP.LOAD, "ticks", "s", SSF.FLAG.CONFIRM_UNSAVED)
    local counts = {}
    for i = 1, 5 do
        tick(1)
        counts[i] = #live("gsa1_obj_ring")
    end
    settle()
    check(counts[1] == 64 and counts[2] == 128 and counts[3] == 192 and counts[4] == 200 and counts[5] == 200,
        "at most 64 entities a server tick: 200 rings take four ticks (%s)", table.concat(counts, ", "))
    FS.data[dir .. "ticks.s.txt"] = nil
    -- a second load while one runs
    clear_map()
    CHATS = {}
    req(SSF.OP.LOAD, "windy_hill", "s", SSF.FLAG.CONFIRM_UNSAVED)
    req(SSF.OP.LOAD, "windy_hill", "k", SSF.FLAG.CONFIRM_UNSAVED)
    check(string.find(last_chat(), "still loading", 1, true) ~= nil, "a second load while one runs is refused (\"%s\")", last_chat())
    settle()
end

-- 10. the wrong map's question; Character Select takes only the map's own ---------------------------------------------------------
do
    local dir = "gsa1/sets/" .. MAP .. "/"
    local other = string.gsub(SAVED_TEXT, "\nmap " .. MAP .. "\n", "\nmap gm_other\n")
    FS.data[dir .. "moved.s.txt"] = other
    local before = signature()
    QUERIES = {}
    req(SSF.OP.LOAD, "moved", "s", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    check(#QUERIES == 1 and string.find(QUERIES[1].text, "This SET was made for gm_other. Its objects may float or sit "
        .. "inside walls here. Load anyway?", 1, true) ~= nil and signature() == before, "a file whose map line is another "
        .. "map: the page asks first (\"%s\"); no: nothing changes", QUERIES[1] and QUERIES[1].text or "no question")
    if QUERIES[1] then QUERIES[1].yes() end
    settle()
    check(info_c().name == "moved" and objects_now() > 0, "yes: it loads")
    CHATS = {}
    CSF.Load("moved", "s", "charselect")
    settle()
    check(info_c().name == "moved" and string.find(last_chat(), "was made for gm_other", 1, true) ~= nil,
        "Character Select's load of another map's file is refused (\"%s\")", last_chat())
    -- the list: Character Select is offered only this map's files
    CSF.RequestList()
    local list = CSF.List()
    local names = {}
    for _, e in ipairs(list) do names[#names + 1] = e.name .. "(" .. SSF.LettersText(e.letters) .. ")" end
    local offered_moved = false
    for _, e in ipairs(list) do if e.name == "moved" then offered_moved = true end end
    check(not offered_moved and #list >= 1 and list[1].name == "windy_hill" and list[1].letters.s and list[1].letters.k and
        list[1].text == "windy_hill   S K", "SF.List(): this map's SETs with their letters (%s); a file made for "
        .. "another map is not offered", table.concat(names, ", "))
    FS.data[dir .. "moved.s.txt"] = nil
end

-- 11. Load again after a cleanup; Delete; the Workshop -----------------------------------------------------------------------------
do
    local dir = "gsa1/sets/" .. MAP .. "/"
    CSF.Load("windy_hill", "s", "charselect")
    settle()
    local before = signature()
    -- a cleanup of the map
    for _, e in ipairs(live()) do e:Remove() end
    srun("PostCleanupMap")
    tick(1)
    local I = info_c()
    check(not I.loaded and I.last and I.last.name == "windy_hill" and I.last.letter == "s", "a cleanup clears \"loaded\" "
        .. "and keeps the name for Load again")
    req(SSF.OP.AGAIN, "", nil, SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    check(signature() == before and info_c().loaded, "Load again brings it back, fresh")
    -- Workshop: data_static, read only, "(Workshop)", your own copy wins file by file
    FS.game["data_static/gsa1/sets/" .. MAP .. "/level.s.txt"] = SAVED_TEXT
    FS.game["data_static/gsa1/sets/" .. MAP .. "/windy_hill.k.txt"] = SAVED_TEXT
    FS.game["data_static/gsa1/sets/" .. MAP .. "/default.b.txt"] = SAVED_TEXT
    CSF.RequestList()
    local function entry(name)
        for _, e in ipairs(CSF.List(MAP)) do if e.name == name then return e end end
    end
    local lv, wh, df = entry("level"), entry("windy_hill"), entry("default")
    check(lv and lv.workshop.s and wh and wh.files.k.source == "own" and not wh.workshop.k and df and df.letters.b and
        lv.text == "level   S   (Workshop: S)", "Workshop SETs: listed with \"(Workshop)\" (%s); your own windy_hill.k.txt "
        .. "wins over the level's", lv and lv.text or "missing")
    -- the folder cannot be listed (inside a .gma): the known names default.<letter>.txt are still found
    FS.staticFind = false
    CSF.RequestList()
    df, lv = entry("default"), entry("level")
    check(df and df.letters.b and not lv, "when file.Find cannot see into a mounted level, default.<letter>.txt is still "
        .. "found by file.Exists")
    FS.staticFind = true
    -- the Workshop tick off: only your own on the page
    GetConVar("gsa1_setfile_workshop"):SetString("0")
    local pe = CSF.PageEntries()
    local has_level = false
    for _, e in ipairs(pe) do if e.name == "level" then has_level = true end end
    GetConVar("gsa1_setfile_workshop"):SetString("1")
    check(not has_level, "\"Show SETs from Workshop levels\" off: the page lists only your own files")
    -- a Workshop file loads; its Delete is refused
    req(SSF.OP.LOAD, "level", "s", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    check(info_c().name == "level" and info_c().source == "workshop", "a Workshop level's SET loads (read through \"GAME\")")
    CHATS = {}
    req(SSF.OP.DELETE, "level", "s")
    check(FS.game["data_static/gsa1/sets/" .. MAP .. "/level.s.txt"] ~= nil and string.find(last_chat(), "cannot be deleted",
        1, true) ~= nil, "a Workshop level's file cannot be deleted (\"%s\")", last_chat())
    -- Delete your own: gone; with a Workshop copy of the same name, that one is listed again
    FS.data[dir .. "level.s.txt"] = SAVED_TEXT
    CSF.RequestList()
    check(entry("level") and entry("level").files.s.source == "own", "your own copy of a Workshop SET wins")
    req(SSF.OP.DELETE, "level", "s")
    CSF.RequestList()
    check(FS.data[dir .. "level.s.txt"] == nil and entry("level") and entry("level").files.s.source == "workshop",
        "Delete removes your own copy; the level's is back, \"(Workshop)\"")
    -- GAME cannot see data/ (RS.9's case): your own files are still your own when no level has the name
    FS.gameSeesData = false
    CSF.RequestList()
    check(entry("windy_hill") and entry("windy_hill").files.s.source == "own", "if \"GAME\" does not reach data/, your own "
        .. "files are still yours (no level has that name)")
    FS.gameSeesData = true
    FS.game = {}
    CSF.Load("windy_hill", "s", "charselect")
    settle()
end

-- 12. No SET (7.5; question 23's default: the objects stay) ---------------------------------------------------------------------
do
    local dir = "gsa1/sets/" .. MAP .. "/"
    local before, n = signature()
    local values = {}
    for _, e in ipairs(SSF.Entities()) do values[e] = e:GetPos().x end
    local nw = #FS.writes
    local loading = 0
    M.hooks.GSA1SetLoading = { t = function() loading = loading + 1 end }
    local page_button
    CSF.cl.page.built = true
    CSF.PageNone()
    tick(2)
    local I = info_c()
    local kept = true
    for e, x in pairs(values) do kept = kept and not e.removed and e:GetPos().x == x end
    local wrote = false
    for i = nw + 1, #FS.writes do if FS.writes[i][1] == "write" and string.find(FS.writes[i][2], "_unsaved", 1, true) then wrote = true end end
    check(not I.loaded and I.name == nil and kept and signature() == before and not wrote and loading == 0 and
        not CSF.Loading(), "\"Play with No SET\": no SET loaded, every object (%d) kept with its values, no _unsaved, no "
        .. "GSA1SetLoading, SF.Loading() false", n)
    check(I.last and I.last.name == "windy_hill", "Load again still offers the SET loaded last")
    check(string.find(CSF.StatusText(), MAP .. ", No SET, " .. n .. " objects", 1, true) ~= nil, "the status line: \"%s\"",
        CSF.StatusText())
    -- a load afterwards with objects on the map: they are the person's (unsaved) work, kept as _unsaved first
    CSF.Load("windy_hill", "s", "charselect")
    settle()
    check(FS.data[dir .. "_unsaved.s.txt"] ~= nil and info_c().loaded, "after No SET the objects are your own: a pick keeps "
        .. "them as _unsaved first")
    -- the command extra
    M.cmds.gsa1_setfile_none()
    tick(1)
    check(not info_c().loaded, "the command gsa1_setfile_none does the same")
    CSF.Load("windy_hill", "s", "charselect")
    settle()
end

-- 13. Reset; the events' order; GSA1SetLoaded after 5 s when the client never sees them ----------------------------------------------
do
    local ring = live("gsa1_obj_ring")[1]
    ring:SetState(0)
    local loaded = 0
    M.hooks.GSA1SetLoaded = { t = function() loaded = loaded + 1 end }
    CSF.Reset()
    local during = CSF.Loading()
    tick(2)
    check(ring:GetState() == 1 and loaded == 1 and not CSF.Loading(), "SF.Reset(): every object fresh (a taken ring back), "
        .. "GSA1SetLoaded after it, SF.Loading() true until then (%s)", tostring(during))
    -- the first removal comes after GSA1SetLoading, the client's (from the server's info message) and the server's own hook
    local seen_loading, removed_after = false, true
    local sv_seen, sv_removed_after = false, true
    M.hooks.GSA1SetLoading = { t = function() seen_loading = true end }
    S.hook.Add("GSA1SetLoading", "zz_test", function() sv_seen = true end)
    S.hook.Add("EntityRemoved", "zz_test", function()
        if not seen_loading then removed_after = false end
        if not sv_seen then sv_removed_after = false end
    end)
    req(SSF.OP.LOAD, "windy_hill", "k", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    S.hook.Remove("EntityRemoved", "zz_test")
    S.hook.Remove("GSA1SetLoading", "zz_test")
    check(seen_loading and removed_after and sv_seen and sv_removed_after, "GSA1SetLoading comes before the first removal "
        .. "(RS.7), on the client and in the server's own hook (client %s, server %s)",
        tostring(seen_loading and removed_after), tostring(sv_seen and sv_removed_after))
    -- the client does not see the objects (lag): GSA1SetLoaded after 5 s
    CLIENT_LAG = true
    loaded = 0
    req(SSF.OP.LOAD, "windy_hill", "s", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    local early = loaded
    for _ = 1, 66 * 6 do tick() end
    CLIENT_LAG = false
    check(early == 0 and loaded == 1, "a client that has not seen the objects fires GSA1SetLoaded after 5 s (%d, then %d)",
        early, loaded)
end

-- 14. a character switch never loads (7.4) ---------------------------------------------------------------------------------------------
do
    local before = info_c()
    local n0 = ops_sent()
    local C = { kind = 3, title = "Knuckles", name = "knuckles" }
    for _, how in ipairs({ "switched to", "respawned", "re-created", "created" }) do
        M.run_hook("GSA1CharacterCreated", C, how, { kind = 0 })
        GSA1.Char = C
        M.run_hook("GSA1CharacterRemoved", C, true)
        tick(2)
    end
    GSA1.Char = nil
    local after = info_c()
    check(ops_sent() == n0 and after.name == before.name and after.letter == before.letter and after.how == before.how,
        "Sonic's SET with a Knuckles file: every route of a switch (switched to, respawned, re-created, created, removed) "
        .. "sends no request and leaves the loaded SET as it was")
end

-- 15. multiplayer: only an admin or the host; gsa1_sv_setfile 0 -----------------------------------------------------------------------
do
    local function last_to(p)
        for i = #SENT_S, 1, -1 do
            local m = SENT_S[i]
            if m.name == "gsa1_setf_res" and m.to == p then return CSF.ReadKV(m.vals[1]).text or "" end
        end
        return ""
    end
    SP = false
    sender = P2
    local before = signature()
    req(SSF.OP.LOAD, "windy_hill", "k", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    local r1 = last_to(P2)
    req(SSF.OP.NONE)
    local r2 = last_to(P2)
    local s0 = #SENT_S
    req(SSF.OP.STATUS)                        -- the info every client gets on join: also to a player who is no admin
    local st_p2 = infos_to(P2, s0)
    sender = P1
    SP = true
    check(signature() == before and info_c().loaded and string.find(r1, "only an admin", 1, true) ~= nil and
        string.find(r2, "only an admin", 1, true) ~= nil, "multiplayer: a player who is no admin may not load, nor choose "
        .. "No SET (\"%s\")", r1)
    S.GetConVar("gsa1_sv_setfile"):SetString("0")
    CHATS = {}
    req(SSF.OP.SAVE, "windy_hill", "s")
    req(SSF.OP.STATUS)
    local off_status = CSF.StatusText()
    S.GetConVar("gsa1_sv_setfile"):SetString("1")
    check(string.find(last_chat(), "SET files are off on this server", 1, true) ~= nil, "gsa1_sv_setfile 0 refuses every "
        .. "request (\"%s\")", last_chat())
    req(SSF.OP.STATUS)
    check(st_p2 == 1 and string.find(off_status, "SET files are off on this server", 1, true) ~= nil and
        not string.find(CSF.StatusText(), "SET files are off", 1, true), "a status poll is answered to every player, as "
        .. "the info on join: to a player who is no admin (%d), and with gsa1_sv_setfile 0, whose status line says so "
        .. "(\"%s\")", st_p2, off_status)
end

-- 16. the page --------------------------------------------------------------------------------------------------------------------------
do
    local calls, controls = {}, {}
    local function control(kind, label)
        local c = { kind = kind, label = label, choices = {}, enabled = true }
        function c:AddChoice(text, data, sel) self.choices[#self.choices + 1] = { text, data, sel } end
        function c:Clear() self.choices = {} end
        function c:SetValue(v) self.value = v end
        function c:GetValue() return self.value end
        function c:SetEnabled(b) self.enabled = b end
        function c:SetText(t) self.text = t end
        function c:InvalidateLayout() end
        controls[#controls + 1] = c
        return c
    end
    local P = setmetatable({}, { __index = function(t, k)
        return function(self, a, b, ...)
            calls[#calls + 1] = { k, a, b }
            return control(k, a)
        end
    end })
    M.menu = {}
    M.run_hook("PopulateToolMenu")
    local entry
    for _, e in ipairs(M.menu) do if e.name == "SET Files" then entry = e end end
    local order_ok = false
    for _, p in ipairs(GSA1.MenuPages) do if p.id == "setfile" and p.order == 251 then order_ok = true end end
    check(entry ~= nil and order_ok, "Q menu > Options > G-SA1 > SET Files, order 251")
    local extra_panel
    M.hooks.GSA1SetFilesPageExtra = { t = function(panel) extra_panel = panel calls[#calls + 1] = { "EXTRA" } end }
    if entry then entry.cpanel(P) end
    local seen = {}
    for _, c in ipairs(calls) do
        if (c[1] == "CheckBox" or c[1] == "NumSlider") and type(c[3]) == "string" then seen[c[3]] = c[1] end
    end
    local missing = {}
    for _, n in ipairs({ "gsa1_setfile_othermaps", "gsa1_setfile_workshop", "gsa1_sv_setfile", "gsa1_sv_setfile_max" }) do
        if not seen[n] then missing[#missing + 1] = n end
    end
    -- every ConVar this feature made has its control
    local mine = {}
    for name in pairs(GSA1.CONVARS) do
        if string.find(name, "^gsa1_setfile_") or string.find(name, "^gsa1_sv_setfile") then mine[#mine + 1] = name end
    end
    for _, n in ipairs(mine) do if not seen[n] then missing[#missing + 1] = n end end
    check(#missing == 0 and #mine == 4, "every ConVar of the SET Files page has its control (%d: othermaps, workshop, "
        .. "sv_setfile, sv_setfile_max)%s", #mine, #missing > 0 and (": no control for " .. table.concat(missing, " ")) or "")
    local last = calls[#calls]
    local extra_last = false
    for i = #calls, 1, -1 do
        if calls[i][1] == "EXTRA" then extra_last = true break end
        if calls[i][1] ~= "ControlHelp" and calls[i][1] ~= "Help" then break end
    end
    check(extra_panel == P and extra_last, "the hook GSA1SetFilesPageExtra(panel) runs at the page's end with the page")
    local labels = {}
    for _, c in ipairs(calls) do if c[1] == "Button" then labels[#labels + 1] = tostring(c[2]) end end
    local tl = table.concat(labels, ", ")
    check(tl == "Save, Play with No SET, Load, Add to what is here, Load again, Delete", "the buttons: %s", tl)
    local combos = {}
    for _, c in ipairs(controls) do if c.kind == "ComboBox" then combos[c.label] = c end end
    check(combos["Save as the file for"] and #combos["Save as the file for"].choices == 9 and combos.SET and
        #combos.SET.choices >= 1 and combos.File and #combos.File.choices >= 1, "the combos \"Save as the file for\" (9 "
        .. "letters), \"SET\" (%d) and \"File\" (%d)", combos.SET and #combos.SET.choices or 0,
        combos.File and #combos.File.choices or 0)
    local none_btn
    for _, c in ipairs(controls) do if c.kind == "Button" and c.label == "Play with No SET" then none_btn = c end end
    CSF.PageRefresh()
    local enabled_loaded = none_btn and none_btn.enabled
    CSF.PageNone()
    tick(1)
    CSF.PageRefresh()
    check(enabled_loaded == true and none_btn and none_btn.enabled == false, "\"Play with No SET\" is greyed with no SET "
        .. "loaded")
    -- the File combo starts on the file your character would play
    CSF.PageSelect("windy_hill")
    GSA1.Char = { kind = 3, form = nil }
    CSF.PageRefresh()
    check(CSF.cl.page.fileLetter == "k", "the File combo starts on Knuckles' own file for Knuckles (%s)",
        tostring(CSF.cl.page.fileLetter))
    GSA1.Char = { kind = 7 }
    CSF.PageRefresh()
    check(CSF.cl.page.fileLetter == "s", "and on the S file for Big (%s)", tostring(CSF.cl.page.fileLetter))
    -- a file the person picks stays picked through the page's status polls
    local filec
    for _, c in ipairs(controls) do if c.kind == "ComboBox" and c.label == "File" then filec = c end end
    if filec and filec.OnSelect then filec.OnSelect(filec, 2, "Knuckles (K)", "k") end
    for _ = 1, 3 do
        CSF.RequestStatus()
        CSF.RequestList()
        CSF.PageRefresh()
    end
    check(CSF.cl.page.fileLetter == "k", "a file picked in the File combo stays picked through the status polls and new "
        .. "lists (%s)", tostring(CSF.cl.page.fileLetter))
    GSA1.Char = nil
    -- Delete: only for your own file (a Workshop level's has none)
    local del
    for _, c in ipairs(controls) do if c.kind == "Button" and c.label == "Delete" then del = c end end
    local own_ok = del and del.enabled
    FS.game["data_static/gsa1/sets/" .. MAP .. "/level.s.txt"] = SAVED_TEXT
    CSF.RequestList()
    CSF.PageSelect("level")
    CSF.PageRefresh()
    check(own_ok == true and del and del.enabled == false, "Delete is there for your own file and greyed for a Workshop "
        .. "level's")
    FS.game = {}
    CSF.RequestList()
end

-- 17. the self-check lines in the session's log (cl_log.lua's own file; the owner's file names and numbers only) ------------------------
do
    -- a fresh client session's first list
    CSF.cl.listed = false
    CSF.RequestList()
    CSF.Load("windy_hill", "s", "charselect")
    settle()
    local dir = "gsa1/sets/" .. MAP .. "/"
    FS.data[dir .. "newer.s.txt"] = "GSA1SET 1\nmap " .. MAP .. "\nrecords 3\n1 0 0 0 0 0 0 0 0 0\n999 0 0 0 0 0 0 0 0 0\n"
        .. "1 0 0 0 64 0 0 0 0 0\nend\n"
    req(SSF.OP.LOAD, "newer", "s", SSF.FLAG.CONFIRM_UNSAVED)
    settle()
    CSF.cl.noneAsked = true
    CSF.PageNone()
    tick(1)
    GSA1.LogFlush()
    local log = FS.data["gsa1/log.txt"] or ""
    local l1 = string.match(log, "SET files: %d+ for this map %(%d+ other maps, %d+ Workshop%), page 251")
    local l2 = string.match(log, "SET windy_hill%.s%.txt: %d+ objects loaded, 0 refused")
    local l3 = string.match(log, "SET newer%.s%.txt: 2 objects loaded, 1 refused %(first refusal: line 5, an object a newer "
        .. "G%-SA1 knows%)")
    local l4 = string.match(log, "SET: No SET %(the objects stay%)")
    check(l1 and l2 and l3 and l4, "the log has the self-check lines: \"%s\"; \"%s\"; \"%s\"; \"%s\"", tostring(l1),
        tostring(l2), tostring(l3), tostring(l4))
    local refused_line = string.match(log, "SET [%w_]+%.s%.txt: refused, nothing changed %(line %d+: [^%)]*%)")
    check(refused_line ~= nil, "and a refused file's line: \"%s\"", tostring(refused_line))
    FS.data[dir .. "newer.s.txt"] = nil
end

-- 18. the rate limit: a burst of requests, the rest refused until the bucket fills again ------------------------------------------
do
    SSF.RATE, SSF.BURST = RATE, BURST
    P1.GSA1SetRate = nil
    local n0 = #SENT_S
    CHATS = {}
    for _ = 1, 12 do CSF.RequestList() end
    local refused = 0
    for _, c in ipairs(CHATS) do if string.find(c, "too many SET requests at once", 1, true) then refused = refused + 1 end end
    check(refused == 12 - BURST, "the rate limit: %d requests at once, %d answered, %d refused (%d a second, %d at once)",
        12, 12 - refused, refused, RATE, BURST)
    -- a status poll is inside the same limit (the verifier's LOW, 2026-12-13: 100 polls at once gave 100 answers): a flood
    -- gets at most BURST answers and no chat line; the bucket fills again
    P1.GSA1SetRate = nil
    local s0 = #SENT_S
    CHATS = {}
    for _ = 1, 100 do CSF.RequestStatus() end
    local answered = infos_to(P1, s0)
    local chats = #CHATS
    for _ = 1, 33 do tick() end
    local s1 = #SENT_S
    CSF.RequestStatus()
    local again = infos_to(P1, s1)
    check(answered == BURST and chats == 0 and again == 1, "status polls too: 100 at once, %d answered (%d at once), the "
        .. "rest dropped without a chat line (%d); half a second later one is answered again (%d)", answered, BURST, chats,
        again)
end

-- 19. the whole test: no Bool NetworkVar was given anything but true or false (the board boxes' Enabled and Refill: 7b) -------
check(#BOOL_BAD == 0, "in the whole test no Bool NetworkVar was given anything but true or false (%d%s)", #BOOL_BAD,
    BOOL_BAD[1] and (", the first " .. BOOL_BAD[1]) or "")

return done()
