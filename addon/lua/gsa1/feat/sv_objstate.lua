-- G-SA1 feature "objstate", server part (1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_b2.md 4.1,
-- gsa1_100_plan.md 3.3 - 3.4, build/research/plan100b2/r3/section.md 3.1, 9, 10; feat/sh_objstate.lua says what and why).
-- Pure Lua: dedicated servers work (no module, no disc).
--
-- The switch flags by ID (0 .. 31), merged through the server: a press reaches this file only after feat/sv_objects.lua
-- checked its touch like a box's (gsa1_obj_ev's TOGGLE report, then its hook GSA1ObjectSwitch(ply, ent, on, e)). With
-- "Switches shared by everyone" (gsa1_sv_set_switch_shared, 1) one set of flags for everyone, sent to every client; off:
-- each player's own (ply.GSA1SwitchBits), sent to that player. An "Off after a while" switch (kind 2) goes off by this
-- server's clock after its Timer (game steps of 1/60 s, under 5 = 5): the world that pressed it runs out by itself, the
-- others take the off from here. A map cleanup (and a new map) turns every switch off; a client that joins asks for the
-- flags (S.NET_REQ). The checkpoint store is the client's (each client's own character): nothing of it is here.
GSA1 = GSA1 or {}
local S = GSA1.ObjState
if not S then return end

util.AddNetworkString(S.NET_SW)
util.AddNetworkString(S.NET_REQ)

S.sv = S.sv or { flags = 0, timers = {}, counts = { presses = 0, timers = 0, resets = 0, sent = 0, requests = 0 } }
local SV = S.sv

local function now() return CurTime() end

function S.Shared()
    return not (S.cv.shared and not S.cv.shared:GetBool())
end

-- the flags player ply sees
function S.FlagsOf(ply)
    if S.Shared() then return SV.flags end
    return IsValid(ply) and S.Norm(ply.GSA1SwitchBits or 0) or 0
end

-- the flags to ply (nil: every player); id: the ID that changed (nil: none), why: S.WHY.*
function S.SendFlags(ply, id, why)
    local function one(p)
        net.Start(S.NET_SW)
        net.WriteUInt(S.FlagsOf(p), 32)
        net.WriteUInt((id and id >= 0 and id < S.SWITCH_IDS) and id or 63, 6)
        net.WriteUInt(why or S.WHY.SYNC, 3)
        net.Send(p)
        SV.counts.sent = SV.counts.sent + 1
    end
    if IsValid(ply) then
        one(ply)
    elseif S.Shared() and net.Broadcast then
        net.Start(S.NET_SW)
        net.WriteUInt(SV.flags, 32)
        net.WriteUInt((id and id >= 0 and id < S.SWITCH_IDS) and id or 63, 6)
        net.WriteUInt(why or S.WHY.SYNC, 3)
        net.Broadcast()
        SV.counts.sent = SV.counts.sent + 1
    else
        for _, p in ipairs(player.GetAll()) do one(p) end
    end
end

-- the timer of switch ID id (shared: one per ID; own: one per player and ID)
local function timer_key(ply, id)
    if S.Shared() or not IsValid(ply) then return "s" .. id end
    return tostring(ply:UserID()) .. ":" .. id
end

-- switch ID id on / off for ply (shared: for everyone); returns the flags after
function S.SetSwitch(ply, id, on)
    if S.Shared() then
        SV.flags = S.Merge(SV.flags, id, on)
        return SV.flags
    end
    if not IsValid(ply) then return 0 end
    ply.GSA1SwitchBits = S.Merge(ply.GSA1SwitchBits or 0, id, on)
    return ply.GSA1SwitchBits
end

-- a press the objects feature has checked (its hook GSA1ObjectSwitch): ent is the switch, on its state after the press
function S.ServerPress(ply, ent, on, e)
    if not (IsValid(ent) and ent.GetClass and ent:GetClass() == S.CLASS.switch) then return false end
    local id, kind = S.SwitchOf(ent)
    on = on == true
    S.SetSwitch(ply, id, on)
    SV.counts.presses = SV.counts.presses + 1
    local key = timer_key(ply, id)
    if on and kind == S.KIND_TIMER then
        local timer = ent.GetTimer and ent:GetTimer() or 0
        SV.timers[key] = { at = now() + S.TimerSeconds(timer), id = id, ply = (not S.Shared()) and ply or nil }
    elseif not on then
        SV.timers[key] = nil
    end
    S.SendFlags((not S.Shared()) and ply or nil, id, S.WHY.PRESS)
    return true
end

hook.Add("GSA1ObjectSwitch", "gsa1_objstate", function(ply, ent, on, e)
    S.ServerPress(ply, ent, on, e)
end)

-- every switch off (a map cleanup, a mode change)
function S.ResetAll(why)
    SV.flags = 0
    for k in pairs(SV.timers) do SV.timers[k] = nil end
    for _, p in ipairs(player.GetAll()) do p.GSA1SwitchBits = 0 end
    SV.counts.resets = SV.counts.resets + 1
    S.SendFlags(nil, nil, why or S.WHY.RESET)
end

hook.Add("PostCleanupMap", "gsa1_objstate", function() S.ResetAll(S.WHY.RESET) end)

-- the timers (every 0.1 s)
local next_t = 0
function S.ServerThink(t)
    t = t or now()
    if t < next_t then return end
    next_t = t + 0.1
    for key, tm in pairs(SV.timers) do
        if t >= tm.at then
            SV.timers[key] = nil
            if tm.ply then
                if IsValid(tm.ply) then
                    tm.ply.GSA1SwitchBits = S.Merge(tm.ply.GSA1SwitchBits or 0, tm.id, false)
                    S.SendFlags(tm.ply, tm.id, S.WHY.TIMER)
                end
            else
                SV.flags = S.Merge(SV.flags, tm.id, false)
                S.SendFlags(nil, tm.id, S.WHY.TIMER)
            end
            SV.counts.timers = SV.counts.timers + 1
        end
    end
end
hook.Add("Think", "gsa1_objstate", function() S.ServerThink() end)

-- a client asks for its flags (once when it is ready; at most once a second)
net.Receive(S.NET_REQ, function(len, ply)
    if not IsValid(ply) then return end
    local t = now()
    if (ply.GSA1ObjStateAsked or -1) + 1 > t then return end
    ply.GSA1ObjStateAsked = t
    SV.counts.requests = SV.counts.requests + 1
    S.SendFlags(ply, nil, S.WHY.SYNC)
end)

-- "Switches shared by everyone" changed: every timer goes, each player gets the flags of the new mode
if cvars and cvars.AddChangeCallback then
    cvars.AddChangeCallback("gsa1_sv_set_switch_shared", function()
        for k in pairs(SV.timers) do SV.timers[k] = nil end
        for _, p in ipairs(player.GetAll()) do S.SendFlags(p, nil, S.WHY.MODE) end
    end, "gsa1_objstate")
end

hook.Add("PlayerDisconnected", "gsa1_objstate", function(ply)
    for k, tm in pairs(SV.timers) do
        if tm.ply == ply then SV.timers[k] = nil end
    end
end)
