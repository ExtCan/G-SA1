-- feat_link_test.lua - the Link tool (Tools > G-SA1 > Link; 1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_plan.md
-- 3.5, gsa1_100_set.md 11.3): addon/lua/weapons/gmod_tool/stools/gsa1_link.lua and its rules in feat/sh_objstate.lua
-- (S.LinkClick, S.LinkUndo), in Garry's Mod's own LuaJIT on tests/lua_mock.lua, the tool in a server realm of its own (its
-- clicks run on the server) with a small model of the entities' NetworkVars and of Garry's Mod's undo.
--   lua_host tests/feat_link_test.lua <tests dir> <addon/lua dir>
-- Checks: the tool's fields and texts; a rocket then a place: its Target relative to it (one undo block, the undo puts the old
-- one back; a moved rocket keeps the same relative target; a place 50,000 HU away clamped to the row's 32,768); a switch then
-- listeners: two ring lines, another switch and a rocket (armed) take its ID, each its own undo block, the switch stays chosen;
-- an ID over 15 refused for a rocket with nothing changed; jump panels in order: 0 .. 9, a warning at the tenth, an eleventh
-- refused, a panel clicked twice refused, one undo block each; a listener or the world first: nothing; right-click and reload
-- start over; the client's click changes nothing.
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_link_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")

local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end

-- the server's realm --------------------------------------------------------------------------------------------------------
local SV = setmetatable({ CLIENT = false, SERVER = true }, { __index = _G })
rawset(SV, "_G", SV)
local function sload(rel)
    local src = host_read(root .. "/" .. rel)
    if not src then error("server: no file " .. rel) end
    local fn, err = host_load(src, "sv:" .. rel)
    if not fn then error(err) end
    setfenv(fn, SV)
    return fn()
end
-- Garry's Mod's undo, recorded
local undos, cur = {}, nil
rawset(SV, "undo", {
    Create = function(name) cur = { name = name, fns = {} } end,
    AddFunction = function(fn, ...) cur.fns[#cur.fns + 1] = { fn = fn, args = { ... } } end,
    SetCustomUndoText = function(t) cur.text = t end,
    SetPlayer = function(p) cur.ply = p end,
    Finish = function() undos[#undos + 1] = cur cur = nil end,
})
local function do_undo(u)
    for _, f in ipairs(u.fns) do f.fn(u, unpack(f.args)) end
end
-- a model of the entities: NetworkVars as Get / Set pairs
local nextIdx = 100
local function ent(cls, pos, vars)
    nextIdx = nextIdx + 1
    local e = { cls = cls, pos = Vector(pos), idx = nextIdx, GSA1Object = true, PrintName = cls, dt = {} }
    function e:GetClass() return self.cls end
    function e:GetPos() return Vector(self.pos) end
    function e:EntIndex() return self.idx end
    for k, v in pairs(vars or {}) do
        e.dt[k] = v
        e["Get" .. k] = function(s) return s.dt[k] end
        e["Set" .. k] = function(s, x) s.dt[k] = x end
    end
    return e
end
local chats = {}
local PLY = { ChatPrint = function(self, s) chats[#chats + 1] = s end, IsPlayer = function() return true end }
local function last_chat() return chats[#chats] or "" end

rawset(SV, "GSA1", {})
local ok_s, err_s = pcall(function()
    sload("gsa1/sh_config.lua")
    sload("gsa1/feat/sh_objstate.lua")
    rawset(SV, "TOOL", {})
    sload("weapons/gmod_tool/stools/gsa1_link.lua")
end)
check(ok_s, "the server realm loads sh_config, feat/sh_objstate.lua and the tool: %s", ok_s and "ok" or tostring(err_s))
if not ok_s then return done() end
local TOOL = rawget(SV, "TOOL")
local OS = rawget(SV, "GSA1").ObjState
TOOL.GetOwner = function() return PLY end

-- L1. the tool's fields
check(TOOL.Category == "G-SA1" and TOOL.Name == "#tool.gsa1_link.name" and type(TOOL.LeftClick) == "function" and
    type(TOOL.RightClick) == "function" and type(TOOL.Reload) == "function" and type(TOOL.BuildCPanel) == "function" and
    type(TOOL.Information) == "table" and #TOOL.Information == 3,
    "L1 the tool: category G-SA1, its name's text, Left / Right / Reload, its panel and three hints")
local helps = {}
TOOL.BuildCPanel({ Help = function(_, s) helps[#helps + 1] = s end })
check(#helps == 4 and string.find(table.concat(helps, " "), "IDs 0 to 15", 1, true) ~= nil,
    "L1 the tool's panel says what each click does (%d lines)", #helps)
-- the client's texts
local langs = {}
local CL = setmetatable({ CLIENT = true, SERVER = false, TOOL = {},
    language = { Add = function(k, v) langs[k] = v end } }, { __index = _G })
local cfn = host_load(host_read(root .. "/weapons/gmod_tool/stools/gsa1_link.lua"), "cl:gsa1_link")
setfenv(cfn, CL)
cfn()
check(langs["tool.gsa1_link.name"] == "Link" and langs["tool.gsa1_link.desc"] and langs["tool.gsa1_link.left"] and
    langs["tool.gsa1_link.right"] and langs["tool.gsa1_link.reload"], "L1 the client's texts (name, description, three hints)")
check(rawget(CL, "TOOL").LeftClick(rawget(CL, "TOOL"), { Entity = nil, HitPos = Vector(1, 2, 3) }) == true and #undos == 0,
    "L1 a click on the client only answers true (the server makes the change)")

local function click(e, pos)
    return TOOL:LeftClick({ Entity = e, HitPos = pos or (e and e:GetPos()) or Vector(0, 0, 0) })
end

-- L2. a rocket, then a place: its target relative to it
local rocket = ent("gsa1_obj_rocket_h", Vector(100, 200, 0), { Target = Vector(0, 512, 0), Armed = false, SwitchId = 0 })
local u0 = #undos
click(rocket)
check(#undos == u0 and string.find(last_chat(), "Rocket selected", 1, true) ~= nil, "L2 the rocket chosen: \"%s\"", last_chat())
click(nil, Vector(600, -100, 300))
local tg = rocket:GetTarget()
check(tg.x == 500 and tg.y == -300 and tg.z == 300 and #undos == u0 + 1 and undos[#undos].text == "Undone G-SA1 link" and
    undos[#undos].ply == PLY and undos[#undos].name == "gsa1_link",
    "L2 then a place: Target %.0f %.0f %.0f relative to the rocket, one undo block \"%s\"", tg.x, tg.y, tg.z,
    tostring(undos[#undos] and undos[#undos].text))
rocket.pos = Vector(1100, 200, 50)
check(rocket:GetTarget().x == 500 and rocket:GetTarget().z == 300, "L2 the rocket moved: its target is still 500 / -300 / 300 "
    .. "from it (the module adds the rocket's place: set 11.3)")
do_undo(undos[#undos])
tg = rocket:GetTarget()
check(tg.x == 0 and tg.y == 512 and tg.z == 0, "L2 the undo puts the old target back (%.0f %.0f %.0f)", tg.x, tg.y, tg.z)
click(rocket)
click(nil, Vector(1100 + 50000, 200, 50 - 40000))
tg = rocket:GetTarget()
check(tg.x == 32768 and tg.z == -32768, "L2 a place 50,000 HU away: clamped to the row's 32,768 (%.0f, %.0f)", tg.x, tg.z)
click(rocket)
click(rocket)
check(string.find(last_chat(), "deselected", 1, true) ~= nil and rocket:GetTarget().x == 32768,
    "L2 the rocket clicked twice: deselected, nothing changed")

-- L3. a switch, then listeners
local sw = ent("gsa1_obj_switch", Vector(0, 0, 0), { SwitchId = 5, Kind = 0, Timer = 60 })
local line = ent("gsa1_obj_switch_rings", Vector(50, 0, 0), { SwitchId = 0 })
local linev = ent("gsa1_obj_switch_rings_v", Vector(60, 0, 0), { SwitchId = 1 })
local sw2 = ent("gsa1_obj_switch", Vector(70, 0, 0), { SwitchId = 9, Kind = 1, Timer = 0 })
local rk = ent("gsa1_obj_rocket_v", Vector(80, 0, 0), { Target = Vector(0, 0, 512), Armed = false, SwitchId = 2 })
local u1 = #undos
click(sw)
click(line)
click(linev)
click(sw2)
click(rk)
check(line:GetSwitchId() == 5 and linev:GetSwitchId() == 5 and sw2:GetSwitchId() == 5 and rk:GetSwitchId() == 5 and
    rk:GetArmed() == true and #undos == u1 + 4,
    "L3 a switch (ID 5) then a ring line, a vertical one, another switch and a rocket: all ID 5, the rocket armed, 4 undo "
    .. "blocks (%d)", #undos - u1)
check(string.find(last_chat(), "armed by switch ID 5", 1, true) ~= nil, "L3 the rocket's message: \"%s\"", last_chat())
do_undo(undos[#undos])
check(rk:GetArmed() == false and rk:GetSwitchId() == 2, "L3 the rocket's undo: not armed, its old ID 2 (%s, %s)",
    tostring(rk:GetArmed()), tostring(rk:GetSwitchId()))
do_undo(undos[u1 + 1])
check(line:GetSwitchId() == 0 and linev:GetSwitchId() == 5, "L3 each listener's undo is its own (the first line back to 0, the "
    .. "vertical one still 5)")
click(nil, Vector(9, 9, 9))
check(string.find(last_chat(), "Click a Switch Ring Line", 1, true) ~= nil and #undos == u1 + 4,
    "L3 the world clicked with a switch chosen: a hint, nothing changed")
-- an ID over 15 for a rocket: refused
local sw3 = ent("gsa1_obj_switch", Vector(0, 90, 0), { SwitchId = 20, Kind = 0, Timer = 0 })
TOOL:RightClick({})
click(sw3)
local u2 = #undos
click(rk)
check(#undos == u2 and rk:GetArmed() == false and rk:GetSwitchId() == 2 and string.find(last_chat(), "0 to 15", 1, true) ~= nil,
    "L3 a switch with ID 20, then a rocket: refused (armed rockets read 0 to 15), nothing changed: \"%s\"", last_chat())

-- L4. jump panels in order
TOOL:Reload({})
check(string.find(last_chat(), "start over", 1, true) ~= nil, "L4 reload: start over")
local panels = {}
for i = 1, 11 do panels[i] = ent("gsa1_obj_jump_panel", Vector(i * 100, 0, 0), { PanelNumber = 7 }) end
local u3 = #undos
local msgs = {}
for i = 1, 11 do
    click(panels[i])
    msgs[i] = last_chat()
end
local nums = {}
for i = 1, 11 do nums[i] = tostring(panels[i]:GetPanelNumber()) end
check(table.concat(nums, " ") == "0 1 2 3 4 5 6 7 8 9 7" and #undos == u3 + 10,
    "L4 eleven panels clicked: numbered %s (the eleventh keeps its 7), 10 undo blocks (%d)", table.concat(nums, " "),
    #undos - u3)
check(string.find(msgs[10], "last number", 1, true) ~= nil and string.find(msgs[11], "holds 10 jump panels", 1, true) ~= nil,
    "L4 the warning at 10: \"%s\"; the eleventh: \"%s\"", msgs[10], msgs[11])
click(panels[3])
check(string.find(last_chat(), "number 2 already", 1, true) ~= nil and #undos == u3 + 10, "L4 a panel clicked twice: \"%s\"",
    last_chat())
do_undo(undos[u3 + 4])
check(panels[4]:GetPanelNumber() == 7 and panels[5]:GetPanelNumber() == 4, "L4 one panel's undo puts its old number back")

-- L5. what comes first
TOOL:RightClick({})
local u4 = #undos
click(line)
check(string.find(last_chat(), "Click the switch first", 1, true) ~= nil and #undos == u4, "L5 a listener first: \"%s\"",
    last_chat())
click(nil, Vector(1, 1, 1))
check(string.find(last_chat(), "first", 1, true) ~= nil and #undos == u4, "L5 the world first: \"%s\"", last_chat())
local prop = ent("prop_physics", Vector(0, 0, 0), {})
prop.GSA1Object = nil
click(prop)
check(#undos == u4 and string.find(last_chat(), "first", 1, true) ~= nil, "L5 a prop is no G-SA1 object: nothing")

-- L6. the rules alone (S.LinkRole)
check(OS.LinkRole(rocket) == "rocket" and OS.LinkRole(rk) == "rocket" and OS.LinkRole(sw) == "switch" and
    OS.LinkRole(line) == "listener" and OS.LinkRole(linev) == "listener" and OS.LinkRole(panels[1]) == "panel" and
    OS.LinkRole(prop) == nil and OS.LinkRole(nil) == nil, "L6 S.LinkRole: rockets, switches, listeners, panels; nothing else")

return done()
