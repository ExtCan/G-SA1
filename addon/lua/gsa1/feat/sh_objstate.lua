-- G-SA1 feature "objstate", shared part (both realms; 1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_b2.md 4.1,
-- gsa1_100_plan.md 3.3 - 3.5 and 9 with its Review R100.10 / R100.12, build/research/plan100b2/r3/section.md 3.1, 6.2, 9, 10).
--
-- The game keeps two things beyond one object that a re-made world (G-SA1 makes a new world at every respawn) would lose:
-- the checkpoint store (the last O Save Point a character touched: its place, angles, clock) and the switch flags (which
-- switch IDs 0 .. 31 are on). libsa1's "SET host state" (SA1_API_SET_HOST) hands them to the host and back; the module's
-- feature "objstate" 1 (src/module/bind_objstate.cpp) is the Lua side of it:
--   * a checkpoint: feat/cl_objstate.lua reads the store after a touch and keeps it per character kind; at a respawn it sets
--     the character's spawn point to it (C.spawnPos / C.spawnYaw, read by GSA1.Respawn) and puts the store into the new
--     world, where the game's own restore (8C064EB2) gives the place, the angles, the clock and 0 rings back;
--     "After a respawn, start at the last checkpoint" (gsa1_set_checkpoint) off gives G-SA1's own spawn point back;
--     "Checkpoint restart takes your rings" (gsa1_set_checkpoint_rings) off keeps them (a host deviation);
--   * switches: a press in the local character's world goes to the server as a report checked like a box's touch
--     (feat/cl_objects.lua O.SendSwitch, feat/sv_objects.lua's gsa1_obj_ev), the server merges the flags by ID
--     (feat/sv_objstate.lua: everyone's, or each player's own with "Switches shared by everyone" off,
--     gsa1_sv_set_switch_shared) and sends them back; every client puts them into its worlds. A switch of the kind "Off
--     after a while" goes off by the server's clock (its Timer in game steps of 1/60 s, under 5 = 5).
-- This file: the settings (their controls are on the Objects page through feat/cl_objects.lua's hook
-- GSA1ObjectsPageExtra, feat/cl_objstate.lua), the network strings, the pure rules (flags by ID, the timer, the Link tool's
-- actions: weapons/gmod_tool/stools/gsa1_link.lua).
GSA1 = GSA1 or {}
GSA1.ObjState = GSA1.ObjState or {}
local S = GSA1.ObjState

S.FEATURE, S.FEATURE_VERSION = "objstate", 1
S.NET_SW = "gsa1_objstate_sw"            -- server -> client: the switch flags (UInt 32), the ID that changed (63: none), why
S.NET_REQ = "gsa1_objstate_req"          -- client -> server: "send me the flags" (once, when the client is ready)
S.WHY = { SYNC = 0, PRESS = 1, TIMER = 2, RESET = 3, MODE = 4 }
S.SWITCH_IDS = 32                        -- the game's B_8C78C5B4[32]
S.ARMED_IDS = 16                         -- an armed rocket reads its switch ID & 0xF (READ 8C0635FC)
S.TYPE_SAVE_POINT, S.TYPE_SWITCH = 14, 15
S.KIND_TIMER = 2                         -- O SWITCH kind "Off after a while" (feat/sh_objects.lua O.SWITCH_KINDS)
S.STEPS_PER_SECOND = 60                  -- the game's step (a pair of G-SA1's 30 Hz tick is two of them)
S.TIMER_MIN = 5                          -- the game makes a timer under 5 steps into 5 (feat/sh_objects.lua's row help)
S.CLASS = { checkpoint = "gsa1_obj_checkpoint", switch = "gsa1_obj_switch", rings = "gsa1_obj_switch_rings",
            rings_v = "gsa1_obj_switch_rings_v", rocket_h = "gsa1_obj_rocket_h", rocket_v = "gsa1_obj_rocket_v",
            panel = "gsa1_obj_jump_panel" }
S.PANELS_MAX = 10                        -- a jump panel chain: numbers 0 .. 9 (the game turns 10 and up into 0, R100.3)
S.TARGET_MAX = 32768                     -- HU: a rocket's target relative to it (feat/sh_objects.lua O.ROWS, set 3.5)

-- the settings (client: the checkpoint; server: the switches) ------------------------------------------------------------
S.cv = S.cv or {}
S.cv.checkpoint = GSA1.ConVar("gsa1_set_checkpoint", 1, "After a respawn, start at the last checkpoint your character "
    .. "touched (the game's restart: its place, its time, 0 rings); 0 = G-SA1's own spawn point", 0, 1)
S.cv.rings = GSA1.ConVar("gsa1_set_checkpoint_rings", 1, "A checkpoint restart takes your rings, as in the game (1); 0 = "
    .. "you keep them (not the game's rule)", 0, 1)
S.cv.shared = GSA1.ConVar("gsa1_sv_set_switch_shared", 1, "Switches shared by everyone: a switch one player presses is on "
    .. "for everyone (1); 0 = each player's switches are their own", 0, 1, { server = true })

-- the switch flags: unsigned 32-bit numbers (bit n = switch ID n on) -------------------------------------------------------
local TWO32 = 4294967296
function S.Norm(v)
    v = math.floor(tonumber(v) or 0)
    return v % TWO32
end

function S.Has(flags, id)
    id = math.floor(tonumber(id) or -1)
    if id < 0 or id >= S.SWITCH_IDS then return false end
    return bit.band(S.Norm(flags), bit.lshift(1, id)) ~= 0
end

-- flags with switch ID id on or off (an ID outside 0 .. 31: flags unchanged)
function S.Merge(flags, id, on)
    flags = S.Norm(flags)
    id = math.floor(tonumber(id) or -1)
    if id < 0 or id >= S.SWITCH_IDS then return flags end
    local b = bit.lshift(1, id)
    if on then return S.Norm(bit.bor(flags, b)) end
    return S.Norm(bit.band(flags, bit.bnot(b)))
end

-- "IDs 0, 3 and 7 on" / "no switch ID on"
function S.FlagsText(flags)
    local t = {}
    for id = 0, S.SWITCH_IDS - 1 do
        if S.Has(flags, id) then t[#t + 1] = tostring(id) end
    end
    if #t == 0 then return "no switch ID on" end
    return (#t == 1 and "ID " or "IDs ") .. table.concat(t, ", ") .. " on"
end

-- seconds an "Off after a while" switch stays on (its Timer: game steps, under 5 = 5)
function S.TimerSeconds(timer)
    return math.max(S.TIMER_MIN, tonumber(timer) or 0) / S.STEPS_PER_SECOND
end

-- a switch entity's ID (0 .. 31) and kind (0 .. 4)
function S.SwitchOf(ent)
    local id = ent and ent.GetSwitchId and math.floor(tonumber(ent:GetSwitchId()) or 0) or 0
    local kind = ent and ent.GetKind and math.floor(tonumber(ent:GetKind()) or 0) or 0
    return math.Clamp(id, 0, S.SWITCH_IDS - 1), math.Clamp(kind, 0, 4)
end

-- THE LINK TOOL (Tools > G-SA1 > Link; plan 3.5) ------------------------------------------------------------------------------
-- What a clicked entity is to the tool: "rocket", "switch", "listener" (a Switch Ring Line, either), "panel", or nil
function S.LinkRole(ent)
    if not (ent and ent ~= NULL and ent.GetClass) then return nil end
    if IsValid and not IsValid(ent) then return nil end
    local c = ent:GetClass()
    if c == S.CLASS.rocket_h or c == S.CLASS.rocket_v then return "rocket" end
    if c == S.CLASS.switch then return "switch" end
    if c == S.CLASS.rings or c == S.CLASS.rings_v then return "listener" end
    if c == S.CLASS.panel then return "panel" end
    return nil
end

local function name_of(ent)
    return tostring(ent.PrintName or (ent.GetClass and ent:GetClass()) or "object")
end

-- one change of an entity's NetworkVar, kept for the undo
local function set(changes, ent, var, value)
    local get, put = ent["Get" .. var], ent["Set" .. var]
    if not (get and put) then return false end
    local old = get(ent)
    if type(old) == "table" and old.x then old = Vector(old.x, old.y, old.z) end
    changes[#changes + 1] = { ent = ent, var = var, old = old }
    put(ent, value)
    return true
end

-- forget the tool's selection
function S.LinkReset(st)
    st.first, st.role, st.panel, st.panels = nil, nil, nil, nil
end

-- one left click: st = the tool's own state (a table kept by the tool, one per player), ent = what the click hit (nil for the
-- world or a non-G-SA1 entity), pos = where it hit. Returns the message for the player and the changes made ({ { ent, var,
-- old } ... } for one undo block; nil when nothing changed)
function S.LinkClick(st, ent, pos)
    if st.first and not (IsValid == nil or IsValid(st.first)) then S.LinkReset(st) end
    local role = S.LinkRole(ent)
    local changes = {}
    if not st.first then
        if role == "rocket" then
            st.first, st.role = ent, "rocket"
            return "Rocket selected: now click the place it flies you to", nil
        elseif role == "switch" then
            st.first, st.role = ent, "switch"
            local id = S.SwitchOf(ent)
            return string.format("Switch selected (ID %d): click a Switch Ring Line, a rocket or another switch to give it "
                .. "ID %d (right-click when you are done)", id, id), nil
        elseif role == "panel" then
            st.first, st.role, st.panel, st.panels = ent, "panels", 1, { [ent] = 0 }
            set(changes, ent, "PanelNumber", 0)
            return "Jump panel 0 (the first): click the next ones in the order you fly them (right-click ends the chain)",
                changes
        elseif role == "listener" then
            return "Click the switch first, then this " .. name_of(ent), nil
        end
        return "Click a rocket, a switch or a jump panel first", nil
    end
    if st.role == "rocket" then
        local rocket = st.first
        if ent == rocket then
            S.LinkReset(st)
            return "Rocket deselected", nil
        end
        if not pos then return "Click the place the rocket flies you to", nil end
        local at = rocket:GetPos()
        local m = S.TARGET_MAX
        local rel = Vector(math.Clamp(pos.x - at.x, -m, m), math.Clamp(pos.y - at.y, -m, m), math.Clamp(pos.z - at.z, -m, m))
        set(changes, rocket, "Target", rel)
        S.LinkReset(st)
        return string.format("The rocket's target is set: %.0f, %.0f, %.0f from it (it moves with the rocket)", rel.x,
            rel.y, rel.z), changes
    end
    if st.role == "switch" then
        local sw = st.first
        local id = S.SwitchOf(sw)
        if ent == sw then
            S.LinkReset(st)
            return "Switch deselected", nil
        end
        if role == "listener" or role == "switch" then
            set(changes, ent, "SwitchId", id)
            return string.format("%s now listens to switch ID %d", name_of(ent), id), changes
        elseif role == "rocket" then
            if id >= S.ARMED_IDS then
                return string.format("An armed rocket reads switch IDs 0 to %d only: give the switch an ID from 0 to %d first "
                    .. "(it has %d)", S.ARMED_IDS - 1, S.ARMED_IDS - 1, id), nil
            end
            set(changes, ent, "Armed", true)
            set(changes, ent, "SwitchId", id)
            return string.format("The rocket is armed by switch ID %d: it launches only while that switch is on", id),
                changes
        end
        return "Click a Switch Ring Line, a rocket or another switch (right-click to start over)", nil
    end
    if st.role == "panels" then
        if role ~= "panel" then return "Click the next jump panel (right-click ends the chain)", nil end
        st.panels = st.panels or {}
        if st.panels[ent] then return string.format("That jump panel is number %d already", st.panels[ent]), nil end
        local n = st.panel or 1
        if n >= S.PANELS_MAX then
            return string.format("A chain holds %d jump panels (0 to %d): the game turns panel 10 and up into panel 0. "
                .. "Right-click to start a new chain", S.PANELS_MAX, S.PANELS_MAX - 1), nil
        end
        set(changes, ent, "PanelNumber", n)
        st.panels[ent] = n
        st.panel = n + 1
        if n + 1 >= S.PANELS_MAX then
            return string.format("Jump panel %d: that is the last number of a chain (%d panels; the game turns 10 and up "
                .. "into panel 0)", n, S.PANELS_MAX), changes
        end
        return string.format("Jump panel %d", n), changes
    end
    S.LinkReset(st)
    return "Start over: click a rocket, a switch or a jump panel", nil
end

-- the undo of one click's changes (the undo block's function)
function S.LinkUndo(changes)
    local n = 0
    for i = #(changes or {}), 1, -1 do
        local c = changes[i]
        local put = c.ent and c.ent["Set" .. c.var]
        if put and (IsValid == nil or IsValid(c.ent)) then
            put(c.ent, c.old)
            n = n + 1
        end
    end
    return n
end
