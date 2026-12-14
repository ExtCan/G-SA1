-- G-SA1 feature "objstate", client part (1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_b2.md 4.1 and 11,
-- gsa1_100_plan.md 3.3 - 3.5 with its Review R100.10 / R100.12, build/research/plan100b2/r3/section.md 3.1, 3.2, 9, 10;
-- feat/sh_objstate.lua says what and why). The module's feature "objstate" 1 (src/module/bind_objstate.cpp):
--   gsa1.SetCheckpointGet(id [, out]), gsa1.SetCheckpointPut(id, store [, keep_rings]), gsa1.SetSwitchGet(id),
--   gsa1.SetSwitchPut(flags), gsa1.ObjStateDraws(id, x, y, z, r).
--
-- CHECKPOINTS. Each frame with a checkpoint on the map the local character's store is read; a new touch (another record or
-- step) is kept per character kind (S.store[kind]: place, angles, clock), its checkpoint lit for that kind (O.UsedOf: the
-- record's USED state in every world, so a re-made world starts with it lit, as the game's restart does) and, while "After a
-- respawn, start at the last checkpoint" is on, the character's spawn point set to it (C.spawnPos / C.spawnYaw, which
-- GSA1.Respawn reads: no line in cl_character.lua). At a respawn (GSA1CharacterCreated "respawned") the store is put into the
-- new world: libsa1 writes it and runs the game's own restore 8C064EB2 at the world's next pair (the place, the angles, the
-- clock, 0 rings; with "Checkpoint restart takes your rings" off the rings are given back: SA1_SET_CP_KEEP_RINGS). Off: the
-- spawn point G-SA1 gave the character (where it spawned or was switched to) comes back, and nothing is put.
-- SWITCHES. Each frame with a switch on the map the local world's flags are read; an ID its own code changed (a press) is
-- reported to the server (O.SendSwitch: checked there like a box's touch) and kept as pending; the server's flags
-- (S.NET_SW) are put into every world of this client (gsa1.SetSwitchPut: the worlds take an ID only where their own code did
-- not change it since the last read). A press the server does not answer within 1.5 s goes back to the server's state. An
-- "Off after a while" switch that runs out in this world stays off here until the server's own clock turns it off too.
-- SELF-CHECKS (the owner's log, the beta-1 lesson; design 11):
--   "objects: self-check: checkpoint <id>: store read back (valid, stage <n>) after a touch; put back into the new world:
--   <yes/refused>"   (the first respawn after the session's first touch)
--   "objects: self-check: switch drawn: <n> base and button draws captured"   (the first time a switch is in view, live in
--   the character's world)
if not CLIENT then return end
GSA1 = GSA1 or {}
local S = GSA1.ObjState
if not S then return end

S.store = S.store or {}           -- [kind] = { valid, stage, minute, second, frame, x, y, z, ax, ay, az, record, step, pos,
                                  --            yaw, ent (the checkpoint's entity index), at }
S.lit = S.lit or {}               -- [kind] = { [entity index] = true }: the checkpoints that kind touched
S.orig = S.orig or nil            -- { pos, yaw, kind }: G-SA1's own spawn point of the current character
S.flags = S.flags or 0            -- the server's switch flags (this player's)
S.pending = S.pending or {}       -- [id] = { on, at }: a press reported, not answered yet
S.override = S.override or {}     -- [id] = time: a timer switch that ran out in this world, off until then
S.stats = S.stats or { touches = 0, puts = 0, refused = 0, presses = 0, sent = 0, received = 0, reverted = 0, runouts = 0 }
S.PRESS_TIMEOUT = 1.5             -- s: a press the server does not answer is put back
S.RUNOUT_HOLD = 2.0               -- s: a timer switch's own runout kept off until the server's clock agrees
S.SCAN_INTERVAL = 0.5             -- s: how often the map is looked at for checkpoints and switches
S.PRESS_REACH = 600               -- HU: the switch a press belongs to (the nearest of its ID; the read may come a few frames
                                  -- after the press)
S.CP_REACH = 400                  -- HU: the checkpoint a store belongs to (the store holds the character's place at the touch)
S.SEEN_DIST = 2000                -- HU: a switch "in view" for its self-check

local now_s = function() return SysTime() end

-- the module has the host state (feature objstate 1); quiet: no load of the module from here
function S.Have()
    return GSA1.mod ~= nil and gsa1 ~= nil and gsa1.SetCheckpointGet ~= nil and gsa1.SetSwitchGet ~= nil and
        type(gsa1.FEATURES) == "table" and (tonumber(gsa1.FEATURES[S.FEATURE]) or 0) >= S.FEATURE_VERSION
end

-- why the three rows cannot do anything with this module (nil: they can)
function S.Unavailable()
    if not (GSA1.HasFeature and GSA1.HasFeature(S.FEATURE, S.FEATURE_VERSION)) then
        return "this G-SA1 module has no host state for checkpoints and switches (feature objstate 1)"
    end
    local O = GSA1.Objects
    local why = O and O.unavailable and (O.unavailable[S.TYPE_SAVE_POINT] or O.unavailable[S.TYPE_SWITCH])
    if why then return "checkpoints and switches cannot run with this module: " .. tostring(why) end
    return nil
end

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("objects", fmt, ...) end
end

-- the map's checkpoints and switches (feat/cl_objects.lua's tracked entities: no allocation) ---------------------------------
local function tracked()
    local O = GSA1.Objects
    return O and O.tracked or nil
end

local function class_of(ent)
    return ent and ent.GetClass and ent:GetClass() or ""
end

function S.Scan()
    local t = tracked()
    local cp, sw = false, false
    if t then
        for _, rec in pairs(t) do
            local e = rec.ent
            if e and IsValid(e) then
                local c = class_of(e)
                if c == S.CLASS.checkpoint then cp = true elseif c == S.CLASS.switch then sw = true end
            end
        end
    end
    S.haveCp, S.haveSw = cp, sw
    return cp, sw
end

-- the nearest tracked entity of class cls within reach of p (and, with id, of that switch ID); nil if none
local function nearest(cls, p, reach, id)
    local t = tracked()
    if not t then return nil end
    local best, bd = nil, reach * reach
    for _, rec in pairs(t) do
        local e = rec.ent
        if e and IsValid(e) and class_of(e) == cls and (id == nil or S.SwitchOf(e) == id) then
            local q = e:GetPos()
            local dx, dy, dz = q.x - p.x, q.y - p.y, q.z - p.z
            local d = dx * dx + dy * dy + dz * dz
            if d <= bd then best, bd = e, d end
        end
    end
    return best
end
S.Nearest = nearest

-- a checkpoint's record again through cl_objects.lua's check (its USED state from O.UsedOf)
local function redo(idx)
    local t = tracked()
    local rec = t and t[idx]
    if rec then rec.dirty = true end
end

local function redo_checkpoints()
    local t = tracked()
    if not t then return end
    for _, rec in pairs(t) do
        if rec.ent and IsValid(rec.ent) and class_of(rec.ent) == S.CLASS.checkpoint then rec.dirty = true end
    end
end

-- feat/cl_objects.lua's seam: the catalogue's USED state of an object (the checkpoint lit for the current character)
local function used_of(ent, d)
    if not (ent and ent.EntIndex) then return false end
    if (d and d.type) ~= S.TYPE_SAVE_POINT and class_of(ent) ~= S.CLASS.checkpoint then return false end
    local C = GSA1.Char
    local lit = C and S.lit[C.kind]
    return lit ~= nil and lit[ent:EntIndex()] == true
end
S.UsedOf = used_of
if GSA1.Objects then GSA1.Objects.UsedOf = used_of end

-- CHECKPOINTS --------------------------------------------------------------------------------------------------------------
local cpbuf = {}

-- the spawn point the character should respawn at now: the store of its kind (the option on), else G-SA1's own
function S.SpawnFor(C)
    if not C then return nil end
    local st = S.store[C.kind]
    if st and S.cv.checkpoint and S.cv.checkpoint:GetBool() then return st.pos, st.yaw, "checkpoint" end
    if S.orig and S.orig.kind == C.kind then return S.orig.pos, S.orig.yaw, "own" end
    return nil
end

-- keeps C.spawnPos / C.spawnYaw on what SpawnFor says: a NEW Vector only when the place changes (no Vector a frame), never the
-- old one changed in place (cl_character.lua's create_character keeps the very Vector GSA1.Spawn / GSA1.Recreate were given and
-- print after this hook: their "spawned at" / "re-created at" must stay the place they made the character at)
local function sync_spawn(C)
    local pos, yaw = S.SpawnFor(C)
    if not pos then return end
    local sp = C.spawnPos
    if not sp or sp.x ~= pos.x or sp.y ~= pos.y or sp.z ~= pos.z then
        C.spawnPos = Vector(pos.x, pos.y, pos.z)
    end
    if yaw and C.spawnYaw ~= yaw then C.spawnYaw = yaw end
end
S.SyncSpawn = sync_spawn

-- a new touch in C's world: the store kept, the checkpoint lit, the spawn point moved
function S.OnTouch(C, cp, now)
    local p = Vector(tonumber(cp.x) or 0, tonumber(cp.y) or 0, tonumber(cp.z) or 0)
    local ent = nearest(S.CLASS.checkpoint, p, S.CP_REACH)
    local idx = ent and ent:EntIndex() or 0
    local st = {
        valid = 1, stage = math.floor(tonumber(cp.stage) or 0), minute = math.floor(tonumber(cp.minute) or 0),
        second = math.floor(tonumber(cp.second) or 0), frame = math.floor(tonumber(cp.frame) or 0),
        x = p.x, y = p.y, z = p.z, ax = math.floor(tonumber(cp.ax) or 0), ay = math.floor(tonumber(cp.ay) or 0),
        az = math.floor(tonumber(cp.az) or 0), record = tonumber(cp.record) or 0, step = tonumber(cp.step) or 0,
        pos = Vector(p.x, p.y, p.z + 1), yaw = C.drawYaw or C.spawnYaw or 0, ent = idx, at = now, kind = C.kind,
    }
    S.store[C.kind] = st
    S.lit[C.kind] = S.lit[C.kind] or {}
    if idx > 0 then
        S.lit[C.kind][idx] = true
        redo(idx)
    end
    S.stats.touches = S.stats.touches + 1
    S.firstTouch = S.firstTouch or st
    log("objects: checkpoint %d touched by %s: the store read back (valid, stage %d, clock %d'%02d\"%02d, at %.0f %.0f %.0f)",
        idx, tostring(C.title or C.kind), st.stage, st.minute, st.second, st.frame, p.x, p.y, p.z)
    sync_spawn(C)
    return st
end

local function poll_checkpoint(C, now)
    if not S.haveCp then return end
    local cp = gsa1.SetCheckpointGet(C.id, cpbuf)
    if type(cp) ~= "table" or (tonumber(cp.valid) or 0) ~= 1 then return end
    local rec, step = tonumber(cp.record) or 0, tonumber(cp.step) or 0
    if S.lastCpId == C.id and S.lastCpRecord == rec and S.lastCpStep == step then return end
    S.lastCpId, S.lastCpRecord, S.lastCpStep = C.id, rec, step
    S.OnTouch(C, cp, now)
end

-- the store into a new world (a respawn): true when libsa1 took it
function S.PutStore(C)
    local st = C and S.store[C.kind]
    if not (st and S.cv.checkpoint and S.cv.checkpoint:GetBool()) then return nil end
    if not S.Have() then return nil end
    local keep = S.cv.rings and not S.cv.rings:GetBool() or false
    local ok, err = gsa1.SetCheckpointPut(C.id, st, keep)
    S.lastPut = { ok = ok == true, err = err, ent = st.ent, stage = st.stage, keep = keep }
    if ok == true then
        S.stats.puts = S.stats.puts + 1
        log("objects: %s restarts at checkpoint %d (stage %d)%s", tostring(C.title or C.kind), st.ent, st.stage,
            keep and "; the rings are kept (Checkpoint restart takes your rings is off)" or "")
    else
        S.stats.refused = S.stats.refused + 1
        log("objects: the checkpoint store could not be put into %s's new world: %s", tostring(C.title or C.kind),
            tostring(err))
    end
    if S.firstTouch and not S.cpSaid then
        S.cpSaid = true
        S.cpLine = string.format("objects: self-check: checkpoint %d: store read back (valid, stage %d) after a touch; put "
            .. "back into the new world: %s", S.firstTouch.ent, S.firstTouch.stage, ok == true and "yes" or
            ("refused (" .. tostring(err) .. ")"))
        log("%s", S.cpLine)
    end
    return ok == true
end

-- SWITCHES -----------------------------------------------------------------------------------------------------------------
-- this player's view of the flags: the server's, with the pending presses and this world's own timer runouts
function S.View(now)
    now = now or now_s()
    local v = S.flags
    for id, p in pairs(S.pending) do v = S.Merge(v, id, p.on) end
    for id, t in pairs(S.override) do
        if t > now then v = S.Merge(v, id, false) else S.override[id] = nil end
    end
    return v
end

-- the view into every world of this client (retried every scan while libsa1 refuses: no records yet)
function S.Put(now)
    if not S.Have() then return false end
    local v = S.View(now)
    local ok, err = gsa1.SetSwitchPut(v)
    if ok == true then
        S.putDirty, S.lastSwitchPut = false, v
        return true
    end
    S.putDirty, S.putError = true, err
    return false
end

local function server_ok()
    return util and util.NetworkStringToID and util.NetworkStringToID(S.NET_REQ) ~= 0
end

-- switch ID id changed in C's own world (on: now on)
function S.WorldChanged(C, id, on, now)
    if S.Has(S.View(now), id) == on then return end
    local p = C.drawPos or C.spawnPos or Vector(0, 0, 0)
    local ent = nearest(S.CLASS.switch, p, S.PRESS_REACH, id) or nearest(S.CLASS.switch, p, 65536, id)
    if not ent then return end
    local _, kind = S.SwitchOf(ent)
    if kind == S.KIND_TIMER and not on then
        -- the game's own timer in this world: the server's clock turns it off for the others
        S.override[id] = now + S.RUNOUT_HOLD
        S.stats.runouts = S.stats.runouts + 1
        return
    end
    S.stats.presses = S.stats.presses + 1
    local O = GSA1.Objects
    local sent = O and O.SendSwitch and server_ok() and O.SendSwitch(C, ent, on, p, 0, O.CAUSE and O.CAUSE.BODY or 1)
    if sent then
        S.stats.sent = S.stats.sent + 1
        S.pending[id] = { on = on, at = now }
    else
        -- no server half (a server without this feature): this client's own flags
        S.flags = S.Merge(S.flags, id, on)
        S.Put(now)
    end
end

local function poll_switches(C, now)
    if not S.haveSw then return end
    local on, changed = gsa1.SetSwitchGet(C.id)
    if type(on) ~= "number" then return end
    S.seen = on
    changed = tonumber(changed) or 0
    if changed == 0 then return end
    for id = 0, S.SWITCH_IDS - 1 do
        if S.Has(changed, id) then S.WorldChanged(C, id, S.Has(on, id), now) end
    end
end

-- the server's flags
function S.OnFlags(flags, id, why, now)
    now = now or now_s()
    S.flags = S.Norm(flags)
    S.stats.received = S.stats.received + 1
    if id and id >= 0 and id < S.SWITCH_IDS then
        local p = S.pending[id]
        if p and S.Has(S.flags, id) == p.on then S.pending[id] = nil end
        if not S.Has(S.flags, id) then S.override[id] = nil end
    end
    if why == S.WHY.SYNC or why == S.WHY.RESET or why == S.WHY.MODE then
        for k in pairs(S.pending) do S.pending[k] = nil end
        for k in pairs(S.override) do S.override[k] = nil end
    end
    S.Put(now)
end

if net and net.Receive then
    net.Receive(S.NET_SW, function()
        local flags = net.ReadUInt(32)
        local id = net.ReadUInt(6)
        local why = net.ReadUInt(3)
        S.OnFlags(flags, id ~= 63 and id or nil, why)
    end)
end

-- presses the server never answered: back to its state
local function expire(now)
    local any = false
    for id, p in pairs(S.pending) do
        if now - p.at > S.PRESS_TIMEOUT then
            S.pending[id] = nil
            S.stats.reverted = S.stats.reverted + 1
            any = true
            log("objects: the server did not take the press of switch ID %d (%s): back to the shared state", id,
                p.on and "on" or "off")
        end
    end
    if any or S.putDirty then S.Put(now) end
end

-- the switch-drawn self-check: the first switch in view that is live in the character's world
local livebuf = {}
local function switch_seen(C, now)
    if S.swSaid or not (S.haveSw and gsa1.ObjStateDraws and gsa1.SetLive) then return end
    local t = tracked()
    if not t then return end
    local eye = EyePos and EyePos() or C.drawPos
    local fwd = EyeAngles and EyeAngles():Forward() or nil
    local n = gsa1.SetLive(C.id, livebuf)
    n = tonumber(n) or 0
    for _, rec in pairs(t) do
        local e = rec.ent
        if rec.id and e and IsValid(e) and class_of(e) == S.CLASS.switch then
            local q = e:GetPos()
            local dx, dy, dz = q.x - eye.x, q.y - eye.y, q.z - eye.z
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            local ahead = fwd == nil or d < 1 or (dx * fwd.x + dy * fwd.y + dz * fwd.z) / d > 0.5
            local live = false
            for i = 1, n do
                if livebuf[2 * i - 1] == rec.id then live = true break end
            end
            if live and ahead and d <= S.SEEN_DIST then
                -- (live for two scans: the world has drawn it at least once)
                if S.swCandidate == rec.id then
                    local draws = gsa1.ObjStateDraws(C.id, q.x, q.y, q.z + 8, 64)
                    S.swSaid = true
                    S.swLine = string.format("objects: self-check: switch drawn: %d base and button draws captured",
                        tonumber(draws) or 0)
                    log("%s", S.swLine)
                    return
                end
                S.swCandidate = rec.id
                return
            end
        end
    end
    S.swCandidate = nil
end

-- every frame ---------------------------------------------------------------------------------------------------------------
local next_scan = 0
function S.Think(now)
    now = now or now_s()
    if not S.Have() then return end
    local C = GSA1.Char
    if now >= next_scan then
        next_scan = now + S.SCAN_INTERVAL
        S.Scan()
        if not S.requested and server_ok() and net and net.Start then
            S.requested = true
            net.Start(S.NET_REQ)
            net.SendToServer()
        end
        expire(now)
        if C then switch_seen(C, now) end
    end
    if not C or not C.id then return end
    sync_spawn(C)
    poll_checkpoint(C, now)
    poll_switches(C, now)
end

hook.Add("Think", "gsa1_objstate", function() S.Think() end)

-- a new character: G-SA1's own spawn point remembered, the store put into a respawned world, the flags into the new world
hook.Add("GSA1CharacterCreated", "gsa1_objstate", function(C, how, old)
    if not C then return end
    S.lastCpId = nil
    -- (a respawn and a re-creation keep the spawn point G-SA1 gave: GSA1.Respawn makes the new one at C.spawnPos, which is
    -- the checkpoint's place while the store is in use)
    local keep = (how == "respawned" or how == "re-created") and S.orig ~= nil and S.orig.kind == C.kind
    if not keep then
        local p = C.spawnPos or C.drawPos or Vector(0, 0, 0)
        S.orig = { pos = Vector(p.x, p.y, p.z), yaw = C.spawnYaw or 0, kind = C.kind }
    end
    if how == "respawned" then S.PutStore(C) end
    sync_spawn(C)
    redo_checkpoints()
    if S.Have() and (S.flags ~= 0 or next(S.pending) ~= nil or S.lastSwitchPut ~= nil) then S.Put() end
end)

-- a checkpoint gone (undo, remove, a map cleanup): no longer lit (an entity index can be used again), and a store that came
-- from it goes too, so the restart is G-SA1's own spawn point again (the plan's checklist 16: after a map cleanup everything
-- is back to the start). A full update (the client re-makes the same entity) is no removal.
hook.Add("EntityRemoved", "gsa1_objstate", function(ent, full_update)
    if full_update then return end
    if not (ent and ent.EntIndex and class_of(ent) == S.CLASS.checkpoint) then return end
    local idx = ent:EntIndex()
    for _, lit in pairs(S.lit) do lit[idx] = nil end
    local gone = false
    for kind, st in pairs(S.store) do
        if st.ent == idx then
            S.store[kind] = nil
            gone = true
        end
    end
    if gone then
        log("objects: checkpoint %d was removed: its restart is forgotten (back to G-SA1's own spawn point)", idx)
        if GSA1.Char then sync_spawn(GSA1.Char) end
    end
end)

-- the Objects page's rows (feat/cl_objects.lua O.Page, through its hook GSA1ObjectsPageExtra; the design's M-5)
function S.PageRows(panel)
    panel:Help("Checkpoints and switches")
    local why = S.Unavailable()
    local rows = {}
    rows[1] = panel:CheckBox("After a respawn, start at the last checkpoint", "gsa1_set_checkpoint")
    panel:ControlHelp("The game's restart: after a death you come back at the last Checkpoint your character touched, with "
        .. "its time. Each character has its own. Off: you come back where G-SA1 put your character (where you spawned "
        .. "it or switched to it).")
    rows[2] = panel:CheckBox("Checkpoint restart takes your rings", "gsa1_set_checkpoint_rings")
    panel:ControlHelp("On: 0 rings after a checkpoint restart, as in the game. Off: you keep the rings you had (not the "
        .. "game's rule).")
    rows[3] = panel:CheckBox("Switches shared by everyone (the server's host or an admin)", "gsa1_sv_set_switch_shared")
    panel:ControlHelp("On: a Switch one player presses is on for everyone, with its rings and rockets. Off: each player's "
        .. "switches are their own. A respawn keeps them; restarting the map turns every switch off.")
    if why then
        for _, ctl in ipairs(rows) do
            if ctl and ctl.SetEnabled then ctl:SetEnabled(false) end
        end
        panel:Help("Not available: " .. why)
    end
    return rows, why
end
hook.Add("GSA1ObjectsPageExtra", "gsa1_objstate", function(panel) S.PageRows(panel) end)
