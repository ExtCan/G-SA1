-- G-SA1 photo mode's cast (1.0.0-beta2; the owner, rounds plan 14.1ax: "take control of a second character, and a third, and a fourth, etc, and have them do an animation for the photo"; 14.1bl answers 6
-- and 10; sadc docs/research/gsa1_100_photo.md 3, 4.1-4.10, 6.8, 7.0, 7.2; gsa1_100_b2.md 4.2 b2-cast). The client's part: the members, their states, ticks, views, the orbit camera, Free Move, the Animation
-- Player, head and face, the keys, the bar, the seams later rounds use. The settings and the pure rules: feat/sh_cast.lua; the panel and the Photo mode page's section: feat/cl_cast_panel.lua; the animation
-- files: feat/cl_anims.lua; photo mode itself: feat/cl_photo.lua (its seams P.Cast*, GSA1.PhotoHolds, the hooks GSA1PhotoStarted / GSA1PhotoEnding).
-- A CAST MEMBER IS ITS OWN GAME WORLD (photo 3.1): gsa1.Create, the call that makes your own character, at a place photo mode's camera looks at; ticked with a still pad (Live), with your keys and
-- controller (driven), or not called at all (Held: 0.9.9d's freeze for that one character). No game logic changes and no reference world makes one. It lives on this client only: NEVER GSA1.Char, NEVER in the
-- followers' list, no damage, no host objects (gsa1.ObjWorldMask with the rarest kind's bit only, as the secret's followers: a mask of 0 would be EVERY kind; without the call a Live member's world
-- mirrored an enemy 120 HU away, MEASURED in tests/feat_cast_lua_real.lua), its events never reach your character (GSA1.CastEvent, cl_character.lua's dispatch), its air never runs out (gsa1.HoldAir before
-- each tick), a fault or the game's own end makes it again where it was, with its list. Drawn like a near follower (C.follower = true, level 1: never the game's objects). The map's G-SA1 objects (SET
-- records) run in every character world of this client, a Live member's too (bind_objects.cpp's SetAdd; MEASURED there): never drawn for it, never reported (cl_objects.lua takes your world's events only).
-- Slot 1 is you: Held or Live (your list plays with a still pad: P.Release); slots 2-16 the members; 0 the free camera.
-- THE SEAMS (photo 7.0; beta 3's posing and beta 4's people use them and edit nothing here): GSA1.Cast.Refresh(m) (one render of a held member), GSA1.Cast.Step(m, alpha) (one pair of a held member and its
-- render: Advance one frame), GSA1.Cast.SetState(m, "posing"), the hooks GSA1CastCreated(m), GSA1CastGoingLive(m) (before a member's first Live tick), GSA1CastRemoved(m, why); the binds go through
-- GSA1.BindOverride (P.CastBind), which a later file wraps again. The photo menu calls the API below (Add, Remove, Choose, Drive, StopDriving, Play, PlayAll, HoldAll, SetList, FreeMove, PlaceHere, ...).
-- SELF-CHECK LINES (the owner's log): "cast: self-check: member <n> <kind> made in <ms> ms, <b> batches; skin option <v> taken by libsa1" for each member made, and at the first Free Move of a session
-- "cast: self-check: transform on <k> vertices"; both filled at run time.
GSA1 = GSA1 or {}
local Ca = GSA1.Cast
if not Ca then error("gsa1/feat/sh_cast.lua did not load: the cast needs it") end
local P = GSA1.Photo
if not P then error("gsa1/feat/sh_photo.lua did not load: the cast needs photo mode") end
local cv = Ca.cv
local A = GSA1.Anims
local band, bor = bit.band, bit.bor
local PAD_UP, PAD_DOWN, PAD_LEFT, PAD_RIGHT = 0x0001, 0x0002, 0x0004, 0x0008
local IN_SPEED_, IN_WALK_, IN_JUMP_, IN_DUCK_ = IN_SPEED or 131072, IN_WALK or 262144, IN_JUMP or 2, IN_DUCK or 4

Ca.members = Ca.members or {}        -- [slot 2 .. 16] = member
Ca.byId = Ca.byId or {}               -- [world id] = member
Ca.goneIds = Ca.goneIds or {}         -- ids of removed members: their late events are swallowed
Ca.chosen = Ca.chosen or 1            -- 1 you, 2 .. 16 a member, 0 the free camera
Ca.driven = Ca.driven or nil          -- the member driven (never you: the photo menu's "drive yourself" is P.Release with GSA1.InputFromCmd)
Ca.you = Ca.you or { slot = 1, you = true, list = {}, castState = "held" }
Ca.orbit = Ca.orbit or { yaw = 0, pitch = 15, dist = 150 }
Ca.keyIn = Ca.keyIn or { sx = 0, sy = 0, buttons = 0 }
Ca.barUntil = Ca.barUntil or 0
Ca.checks = Ca.checks or {}

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("cast", fmt, ...) end
end
local function chat(fmt, ...)
    if GSA1.Chat then GSA1.Chat(fmt, ...) end
end
local function run_hook(name, ...)
    if not (hook and hook.Run) then return end
    local ok, err = pcall(hook.Run, name, ...)
    if not ok then log("hook %s: %s", name, tostring(err)) end
end
local function photo_on() return P.state == "on" end

-- what the cast needs (nil: it can be used)
function Ca.WhyNot()
    if not cv.on:GetBool() then return "the cast is off (Q menu > Options > G-SA1 > Photo mode)" end
    if not (GSA1.mod and gsa1 and gsa1.Create and gsa1.Render) then return "the module is not loaded" end
    if not GSA1.Char then return "Become a character to use the cast" end
    return nil
end
-- the Animation Player and Free Move need the module's feature "cast" (gsa1.EmoteQueue, gsa1.CastDrawTransform)
function Ca.HaveModule()
    return GSA1.mod ~= nil and gsa1 ~= nil and gsa1.EmoteQueue ~= nil and gsa1.CastDrawTransform ~= nil and (not GSA1.HasFeature or GSA1.HasFeature("cast", 1))
end

-- everyone, in slot order: you first (a view of GSA1.Char), then the members
function Ca.List()
    local out = {}
    local Y = Ca.you
    if GSA1.Char then
        Y.C, Y.id, Y.kind, Y.title, Y.name = GSA1.Char, GSA1.Char.id, GSA1.Char.kind, GSA1.Char.title, GSA1.Char.name
        out[1] = Y
    end
    for s = 2, 16 do
        local m = Ca.members[s]
        if m then out[#out + 1] = m end
    end
    return out
end
function Ca.Count()
    local n = 0
    for _ in pairs(Ca.members) do n = n + 1 end
    return n
end
function Ca.Get(slot)
    if slot == 1 then return GSA1.Char and Ca.List()[1] or nil end
    return Ca.members[slot]
end
function Ca.FreeSlot()
    for s = 2, math.max(2, cv.max:GetInt()) do
        if not Ca.members[s] then return s end
    end
    return nil
end
-- the state word of the bar and the list
function Ca.StateWord(m)
    if not m then return "" end
    if m.you then return (P.released and GSA1.Char and P.released[GSA1.Char]) and "live" or "held" end
    return Ca.STATE_WORDS[m.castState] or tostring(m.castState)
end
-- photo mode's status: ", N cast, M live" (cl_photo.lua's log line and status line)
function P.CastCounts()
    local n, live = Ca.Count(), 0
    if n == 0 then return "" end
    for _, m in pairs(Ca.members) do if m.castState == "live" or m.castState == "driven" then live = live + 1 end end
    return string.format(", %d cast, %d live", n, live)
end
function P.AnyLive()
    for _, m in pairs(Ca.members) do if m.castState == "live" or m.castState == "driven" then return true end end
    return false
end
P.CamHeld = function() return Ca.driven ~= nil or Ca.freeMove ~= nil end

-- the drawing, as cl_character.lua's GSA1.FrameRender: the module's render of the member and, when its batch structure changed, its batches
function Ca.Render(m, alpha)
    if not (m and m.id) then return false, "no member" end
    m.interp = GSA1.cv.interp and GSA1.cv.interp:GetBool() or false
    local a = alpha or (m.interp and -1 or 1)
    local gen, bgen, x, y, z, yaw, interpolated, al, tris = gsa1.Render(m.id, a)
    if not gen then return false, bgen end
    m.renderGen, m.interpolated, m.alpha, m.triangles, m.drawYaw = gen, interpolated, al, tris, yaw
    m.drawPos:SetUnpacked(x, y, z)
    if IsValid(m.ent) then m.ent:SetPos(m.drawPos) end
    if bgen ~= m.batchGen then
        m.batchGen = bgen
        gsa1.Batches(m.id, m.batches)
        m.matsDirty = true
    end
    return true
end
-- SEAM: one render of a held member (gsa1.Render(id, 1) and its batches), e.g. after posing changed it
function Ca.Refresh(m)
    if not m then return false end
    if m.you then return GSA1.Char ~= nil and GSA1.FrameRender and GSA1.FrameRender(GSA1.Char) or false end
    return Ca.Render(m, 1)
end

-- where a new member stands (photo 4.3): on the floor where the camera looks (a trace from the camera, up to 2,000 units, then down to the floor), facing the camera; else 150 units in front of it
local function cam_eye()
    local cam = P.cam
    if cam and cam.started then return cam.pos, cam.ang end
    local v = GSA1.view
    if v and v.origin and v.angles then return v.origin, v.angles end
    local ply = LocalPlayer()
    return ply:EyePos(), ply:EyeAngles()
end
function Ca.PlacePoint()
    local eye, ang = cam_eye()
    local fwd = ang:Forward()
    local p = eye + fwd * 150
    if util and util.TraceLine then
        local tr = util.TraceLine({ start = eye, endpos = eye + fwd * 2000, mask = MASK_SOLID_BRUSHONLY or 16395 })
        if tr and tr.Hit and tr.HitPos then p = tr.HitPos - fwd * 16 end
        local down = util.TraceLine({ start = p + Vector(0, 0, 16), endpos = p - Vector(0, 0, 2000), mask = MASK_SOLID_BRUSHONLY or 16395 })
        if down and down.Hit and down.HitPos then p = down.HitPos end
    end
    local d = eye - p
    local yaw = math.deg(math.atan2(d.y, d.x))
    return Vector(p.x, p.y, p.z + 1), yaw
end

-- the Session's room (photo 3.2): you, the followers and the cast share gsa1.FOLLOWER.MAX_CHARACTERS (128)
local function room_why()
    local cap = (gsa1.FOLLOWER and tonumber(gsa1.FOLLOWER.MAX_CHARACTERS)) or 128
    local fo = GSA1.Followers and #GSA1.Followers.list or 0
    if 1 + fo + Ca.Count() >= cap then return string.format("No room: you have %d followers; remove some", fo) end
    local n = 1 + Ca.Count()
    if n >= cv.max:GetInt() then return string.format("the shot holds %d characters, you included (Q menu > Options > G-SA1 > Photo mode)", cv.max:GetInt()) end
    return nil
end

-- the entry of a picker name (sh_cast.lua's Ca.PickerEntries over GSA1.ListedCharacters and the skins' registry, read now)
function Ca.Entries()
    local K = GSA1.Skins
    local superOk = nil
    if K and K.TurnsSuper and GSA1.HasFeature and GSA1.HasFeature("skin_file", 2) then superOk = function(e) return K.TurnsSuper(e) == true end end
    return Ca.PickerEntries(GSA1.ListedCharacters and GSA1.ListedCharacters() or GSA1.CHARACTERS, K, superOk)
end
function Ca.EntryByName(name, super)
    for _, e in ipairs(Ca.Entries()) do
        if e.name == name and (e.super == true) == (super == true) then return e end
    end
    return nil
end

local still = { sx = 0, sy = 0, buttons = 0 }
local function apply_sound(m)
    if gsa1.SetSilent then
        local ok, err = gsa1.SetSilent(m.id, not cv.sounds:GetBool())
        if not ok and not m.silentNoted then m.silentNoted = true log("%s: the sounds switch: %s", Ca.Describe(m), tostring(err)) end
    end
end
-- no host objects (photo 3: no interaction): libsa1 mirrors the interaction layer's objects into every ticking world, and a mask of 0 means every kind (cl_follower.lua's Fo.HostObjMask note), so the
-- member's world gets the bit of the rarest kind only (BALLOON), as the secret's followers; kept by libsa1 for a world built later
local function apply_hostobj(m)
    if not gsa1.ObjWorldMask then return end
    local t = gsa1.INTERACT
    local ok, err = gsa1.ObjWorldMask(m.id, bit.lshift(1, tonumber(t and t.BALLOON) or 6))
    if not ok and not m.maskNoted then m.maskNoted = true log("%s: the host objects' mask: %s", Ca.Describe(m), tostring(err)) end
end

-- making one: the entry's world (its create extras through cl_character.lua's GSA1.CreateExtras, as your character's: a skin's, Super Sonic's), its ticked upgrades, the render entity, the skin's two
-- options and its voice as a follower's (cl_follower.lua:545-546), Tails' tail blend. opts: slot, pos, yaw, list, xform, face, look, why ("spawned", "placed", "re-made", "cast from a follower")
function Ca.Make(entry, opts)
    opts = opts or {}
    local why = Ca.WhyNot()
    if why then return nil, why end
    if not entry then return nil, "no such character" end
    if not opts.remake then
        if not photo_on() then return nil, "only in photo mode (the cast stands where photo mode's camera looks)" end
        local r = room_why()
        if r then return nil, r end
    end
    local slot = opts.slot or Ca.FreeSlot()
    if not slot or (Ca.members[slot] and not opts.remake) then return nil, "no free number in the shot" end
    if GSA1.EnsureReady then
        local ok, err = GSA1.EnsureReady()
        if not ok then return nil, err == "loading" and "the disc is still loading" or tostring(err) end
    end
    local def, kind = entry.def, entry.kind
    local pos, yaw = opts.pos, opts.yaw
    if not pos then pos, yaw = Ca.PlacePoint() end
    local ups = (def and def.noUpgrades) and {} or (GSA1.UpgradeNames and GSA1.UpgradeNames(kind) or {})
    local extras = nil
    if GSA1.CreateExtras then
        local eok, ex = pcall(GSA1.CreateExtras, kind, "spawned", nil, def, nil)
        if eok then extras = ex else log("GSA1.CreateExtras: %s", tostring(ex)) end
    end
    if def and def.form == "skin" and not (type(extras) == "table" and extras.skin) then
        return nil, string.format("%s needs a module with skins (this one has none)", def.title or "?")
    end
    local t0 = SysTime()
    local id, err, code = gsa1.Create(kind, pos, yaw or 0, ups, nil, extras)
    local ms = (SysTime() - t0) * 1000
    if GSA1.DrainLog then GSA1.DrainLog() end
    if not id then return nil, tostring(err), code end
    if GSA1.Tex and GSA1.Tex.Prepare and not (def and def.form == "question") and not (Ca.prepared and Ca.prepared[kind]) then
        Ca.prepared = Ca.prepared or {}
        Ca.prepared[kind] = true
        GSA1.Tex.Prepare(kind)
    end
    local ent = ents.CreateClientside("gsa1_render")
    ent:Spawn()
    local m = {
        cast = true, slot = slot, id = id, kind = kind, name = def and def.name or tostring(kind), title = def and def.title or tostring(kind), def = def, form = def and def.form or nil, entry = entry,
        info = gsa1.CharacterInfo and gsa1.CharacterInfo(kind) or {}, state = {}, batches = { count = 0 }, batchGen = -1, mats = {}, static = {}, matsDirty = true, ent = ent,
        drawPos = Vector(pos), drawYaw = yaw or 0, interp = true, renderGen = 0, follower = true, lod = 1, upgrades = ups, extras = extras,
        castState = "live", goingLive = true, list = opts.list or {}, made = SysTime(), last = SysTime(), playing = false, paused = false, playT = 0, face = opts.face, look = opts.look,
        keepWhileDriven = opts.keepWhileDriven, fromFollower = opts.fromFollower, remembered = opts.remembered,
    }
    if def and def.form == "skin" and GSA1.Skins and GSA1.Skins.Of then m.skin = GSA1.Skins.Of(def) end
    ent.char = m
    gsa1.GetState(id, m.state)
    if m.state.x then m.drawPos:SetUnpacked(m.state.x, m.state.y, m.state.z) end
    ent:SetPos(m.drawPos)
    -- C-skins: the skin's two options of the render step and its voice before the first tick, exactly as a follower of the same skin
    if m.skin and GSA1.Skins then
        if GSA1.Skins.ApplyAnim then GSA1.Skins.ApplyAnim(m) end
        if GSA1.Skins.ApplyVoice then GSA1.Skins.ApplyVoice(m) end
    end
    if GSA1.CharOpt and GSA1.CharOpt.ApplyTailBlend then GSA1.CharOpt.ApplyTailBlend(m) end
    apply_sound(m)
    apply_hostobj(m)
    Ca.members[slot] = m
    Ca.byId[id] = m
    Ca.Render(m, 1)
    -- a Super-capable custom skin offered under "Super Sonic" (1c's flag): Super at once by the game's own order
    if entry.super and GSA1.Super and GSA1.Super.OrderForm then
        local ok, serr = GSA1.Super.OrderForm(m, "super", "the cast")
        if not ok then log("%s: not Super: %s", Ca.Describe(m), tostring(serr)) end
    end
    if opts.xform then Ca.SetTransform(m, opts.xform) end
    -- the self-check line (the beta-1 lesson: what only the game shows, filled at run time)
    local sv, took = "none", "(no skin)"
    if m.skin then
        local K = GSA1.Skins
        sv = K and K.AnimValue and tostring(K.AnimValue(m.skin)) or "?"
        took = m.skinAnimOk and "taken by libsa1" or ("refused by libsa1 (" .. tostring(m.skinAnimErr or "no option call") .. ")")
    end
    log("self-check: member %d %s made in %.1f ms, %d batches; skin option %s %s", slot, tostring(m.title), ms, m.batches.count or 0, sv, took)
    Ca.checks.made = (Ca.checks.made or 0) + 1
    log("member %s made at (%.0f %.0f %.0f) (%s; %d in the shot)", Ca.Describe(m), m.drawPos.x, m.drawPos.y, m.drawPos.z, tostring(opts.why or "spawned"), 1 + Ca.Count())
    run_hook("GSA1CastCreated", m)
    Ca.barUntil = SysTime() + Ca.BAR_AFTER
    return m
end

-- by a picker name (the panel, the photo menu's Spawn page, the console): true, member | false, why
function Ca.Add(name, opts)
    local e = Ca.EntryByName(name, opts and opts.super)
    if not e then return false, "unknown character " .. tostring(name) end
    local m, why = Ca.Make(e, opts)
    if not m then return false, why end
    return true, m
end

-- the world and the entity go (why: the log); a re-make keeps the slot for the new one
local function drop(m, why, keepSlot)
    if not m or m.removed then return end
    m.removed = true
    if Ca.driven == m then Ca.StopDriving("removed") end
    if Ca.freeMove == m then Ca.freeMove = nil end
    if not keepSlot then run_hook("GSA1CastRemoved", m, why or "removed") end
    if GSA1.mod and gsa1 and gsa1.Destroy and m.id then gsa1.Destroy(m.id) end
    Ca.byId[m.id] = nil
    Ca.goneIds[m.id] = true
    if GSA1.FreeStaticMeshes then GSA1.FreeStaticMeshes(m) end
    if IsValid(m.ent) then m.ent:Remove() end
    if not keepSlot and Ca.members[m.slot] == m then Ca.members[m.slot] = nil end
    if Ca.chosen == m.slot and not keepSlot then Ca.chosen = 1 end
end
function Ca.Remove(m, why)
    if not m or m.you then return false, "you stay in the shot" end
    drop(m, why)
    log("member %s removed (%s; %d in the shot)", Ca.Describe(m), tostring(why or "removed"), 1 + Ca.Count())
    return true
end
function Ca.Clear(why)
    local n = 0
    for s = 16, 2, -1 do
        local m = Ca.members[s]
        if m then
            drop(m, why or "the cast cleared")
            n = n + 1
        end
    end
    if n > 0 then log("the cast cleared: %d removed (%s)", n, tostring(why or "asked")) end
    Ca.chosen = 1
    return n
end

-- made again at a place (Place here, Warp to camera, a fault, the game's own end): the same entry, its list (sent again when it played), its scale, face and look; the slot kept
function Ca.Remake(m, pos, yaw, why)
    if not m or m.you then return nil, "not a member" end
    local wasDriven, wasState, wasPlaying = Ca.driven == m, m.castState, m.playing
    local xf = m.xform
    local keep = xf and { x = 0, y = 0, z = 0, yaw = 0, scale = xf.scale } or nil
    drop(m, why, true)
    local n, err = Ca.Make(m.entry, { slot = m.slot, pos = pos or Vector(m.drawPos), yaw = yaw or m.drawYaw, list = m.list, xform = (keep and keep.scale ~= 1) and keep or nil, face = m.face,
                                     look = m.look, keepWhileDriven = m.keepWhileDriven, fromFollower = m.fromFollower, remembered = m.remembered, remake = true, why = why })
    if not n then
        Ca.members[m.slot] = nil
        run_hook("GSA1CastRemoved", m, "could not be made again: " .. tostring(err))
        log("member %s could not be made again (%s): %s", Ca.Describe(m), tostring(why), tostring(err))
        return nil, err
    end
    n.castState = (wasState == "driven" and "live") or wasState
    if wasPlaying then Ca.SendList(n) end
    if wasDriven then Ca.Drive(n) end
    return n
end

-- the states (photo 4.1) -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function go_live(m)
    if m.castState ~= "live" and m.castState ~= "driven" then m.goingLive = true end
end
-- SEAM: "posing" (beta 3's posing mode holds the member and shows the word), "held", "live"
function Ca.SetState(m, st)
    if not m then return false end
    if m.you then
        if st == "live" then P.Release(GSA1.Char, true) else P.Release(GSA1.Char, false) end
        m.castState = st == "live" and "live" or "held"
        return true
    end
    if st ~= "held" and st ~= "live" and st ~= "posing" and st ~= "driven" then return false, "a state is held, live, driven or posing" end
    if st == "live" or st == "driven" then go_live(m) end
    if Ca.driven == m and st ~= "driven" then Ca.driven = nil end
    m.castState = st
    return true
end

-- the Animation Player (photo 4.7): the list sent through gsa1.EmoteQueue (cutscene steps loaded first: EmoteEventLoad, then ready)
function Ca.SetList(m, list)
    if not m then return false end
    if type(list) ~= "table" then return false, "a list" end
    if #list > Ca.MAX_STEPS then return false, string.format("at most %d steps", Ca.MAX_STEPS) end
    m.list, m.playing, m.paused, m.playT = list, false, false, 0
    return true
end
function Ca.AddStep(m, step)
    if not (m and step) then return false end
    m.list = m.list or {}
    if #m.list >= Ca.MAX_STEPS then return false, string.format("at most %d steps", Ca.MAX_STEPS) end
    m.list[#m.list + 1] = step
    return true
end
local function world_id(m) return m.you and (GSA1.Char and GSA1.Char.id) or m.id end
local function kind_of(m) return m.you and (GSA1.Char and GSA1.Char.kind) or m.kind end
function Ca.SendList(m, flags)
    if not m then return false, "nobody" end
    local id = world_id(m)
    if not id then return false, "no world" end
    if not Ca.HaveModule() then return false, "this G-SA1 module has no Animation Player (the feature \"cast\" is needed)" end
    local steps, why = Ca.StepsOf(m.list)
    if not steps then return false, why end
    -- cutscene animations load from the disc first (gsa1.EmoteEventLoad); the list goes when all are ready
    for _, s in ipairs(steps) do
        if s.src == "event" and gsa1.EmoteEventReady then
            local r = gsa1.EmoteEventReady(kind_of(m), s.index)
            if r ~= true then
                if gsa1.EmoteEventLoad then gsa1.EmoteEventLoad(kind_of(m), s.index) end
                m.pendingSend, m.pendingSince = true, m.pendingSince or SysTime()
                return false, "loading"
            end
        end
    end
    m.pendingSend, m.pendingSince = nil, nil
    local f = flags or 0
    local E = gsa1.EMOTE or {}
    if m.keepWhileDriven and E.KEEP_INPUT then f = bor(f, E.KEEP_INPUT) end
    -- (bind_cast.cpp: EmoteQueue(id, steps [, flags [, link [, fps]]]); fps: a file's frames a second at speed 1, gsa1_anim_fps)
    local ok, err, code = gsa1.EmoteQueue(id, steps, f, nil, A and A.Fps and A.Fps() or 60)
    if not ok then
        log("%s: the list was refused: %s (%s)", Ca.Describe(m), tostring(err), tostring(code))
        return false, tostring(err)
    end
    m.playing, m.paused, m.playT = true, false, 0
    m.listSeconds = Ca.ListSeconds(m.list, A and A.Fps and A.Fps() or 60)
    if m.face then Ca.ShowFace(m) end
    return true
end
local function act(m, what)
    if what == "start" then
        local ok, err = Ca.SendList(m)
        if not ok and err ~= "loading" then return false, err end
        if m.castState ~= "driven" then Ca.SetState(m, "live") end
    elseif what == "pause" then
        m.playing, m.paused = false, true
        Ca.SetState(m, "held")
    elseif what == "resume" then
        m.playing, m.paused = true, false
        Ca.SetState(m, "live")
    end
    return true
end
-- L: the chosen one
function Ca.Play(m)
    m = m or Ca.Get(Ca.chosen)
    if not m then return false, "nobody chosen" end
    local what = Ca.PlayAction(m)
    if not what then return false, string.format("%s has no animation list", tostring(m.title or "?")) end
    Ca.barUntil = SysTime() + Ca.BAR_AFTER
    log("L: %s %s (%d steps)", Ca.Describe(m), what, #m.list)
    return act(m, what)
end
-- M: everyone, before this frame's ticks (they start in the same game pair)
function Ca.PlayAll()
    local acts = Ca.PlayAllActions(Ca.List())
    Ca.barUntil = SysTime() + Ca.BAR_AFTER
    for _, a in ipairs(acts) do act(a[1], a[2]) end
    if #acts > 0 then log("M: %s %d characters", acts[1][2], #acts) end
    return #acts
end
function Ca.HoldAll()
    for _, m in pairs(Ca.members) do
        if m.castState == "live" or m.castState == "driven" then
            if m.playing then m.paused = true end
            m.playing = false
            Ca.SetState(m, "held")
        end
    end
    local Y = Ca.you
    if Y.castState == "live" then
        if Y.playing then Y.paused = true end
        Y.playing = false
    end
    Y.castState = "held"
    if GSA1.Char then P.Release(GSA1.Char, false) end
end

-- driving (photo 4.4, 4.13): one at a time; the others a still pad
function Ca.Drive(m)
    if not m or m.you then return false, "drive yourself from the photo menu" end
    if not photo_on() then return false, "only in photo mode" end
    if m.xform and (m.xform.x ~= 0 or m.xform.y ~= 0 or m.xform.z ~= 0 or m.xform.yaw ~= 0) then
        -- a moved member is placed first (photo 4.5)
        local n = Ca.PlaceHere(m)
        if n then m = n end
    end
    local was = Ca.driven
    if was and was ~= m then Ca.SetState(was, "live") end
    local _, ang = cam_eye()
    Ca.orbit.yaw, Ca.orbit.pitch, Ca.orbit.dist = ang.y, math.Clamp(ang.p, -30, 60), cv.dist:GetFloat()
    go_live(m)
    m.castState = "driven"
    Ca.driven, Ca.chosen = m, m.slot
    Ca.keyIn.sx, Ca.keyIn.sy, Ca.keyIn.buttons = 0, 0, 0
    Ca.barUntil = SysTime() + Ca.BAR_AFTER
    log("driving %s", Ca.Describe(m))
    return true
end
-- the free camera starts where the orbit camera was
function Ca.StopDriving(why)
    local m = Ca.driven
    if not m then return false end
    Ca.driven = nil
    if not m.removed then m.castState = "live" end
    local cam = P.cam
    if cam and Ca.orbitEye then
        cam.pos:Set(Ca.orbitEye)
        cam.ang.p, cam.ang.y, cam.ang.r = Ca.orbit.pitch, Ca.orbit.yaw, 0
    end
    log("stopped driving %s (%s)", Ca.Describe(m), tostring(why or "asked"))
    return true
end
-- a number (photo 4.2): 1 you, 2-9 the members (driven), 0 the free camera; an empty number opens the picker for it
function Ca.Choose(n)
    n = tonumber(n)
    if not n then return false end
    Ca.barUntil = SysTime() + Ca.BAR_AFTER
    if n == 0 then
        Ca.StopDriving("0: the free camera")
        Ca.chosen = 0
        return true
    end
    if n == 1 then
        Ca.StopDriving("1: you")
        Ca.chosen = 1
        return true
    end
    local m = Ca.members[n]
    if not m then
        Ca.chosen = n
        if Ca.OnEmptySlot then Ca.OnEmptySlot(n) end
        return false, "empty"
    end
    Ca.chosen = n
    return Ca.Drive(m)
end
function Ca.Step1(dir)
    local list = Ca.List()
    if #list == 0 then return end
    local at = 1
    for i, m in ipairs(list) do if m.slot == Ca.chosen then at = i end end
    at = (at - 1 + dir) % #list + 1
    Ca.chosen = list[at].slot
    Ca.barUntil = SysTime() + Ca.BAR_AFTER
end

-- Free Move (photo 4.5): a drawing transform per character (the module's gsa1.CastDrawTransform: host units, degrees, scale 0.25-4); its game stays where it is
function Ca.SetTransform(m, xf)
    if not m then return false end
    local id = world_id(m)
    if not id then return false, "no world" end
    if not Ca.HaveModule() then return false, "this G-SA1 module has no Free Move (the feature \"cast\" is needed)" end
    -- the drawn table: a member itself, or your character (whose sun shadow is skipped while moved: feat/cl_liveshadow.lua, b2-p2-module's NOTES.md 1)
    local D = m.you and GSA1.Char or m
    local function after(on)
        if D then
            if m.you then D.castMoved = on or nil end
            -- with gsa1_interpolate 0 a held character draws cached static meshes: made again with the transform (b2-p2-module's api.md 9)
            if GSA1.FreeStaticMeshes then GSA1.FreeStaticMeshes(D) end
            -- the render bounds follow the drawing (the engine culls by them: GSA1.RENDER_BOUNDS_*, about the entity)
            if IsValid(D.ent) and D.ent.SetRenderBounds and GSA1.RENDER_BOUNDS_MIN then
                local x = m.xform
                if on and x then
                    local s2 = math.max(1, x.scale)
                    local lo, hi = GSA1.RENDER_BOUNDS_MIN * s2, GSA1.RENDER_BOUNDS_MAX * s2
                    lo = Vector(lo.x + math.min(0, x.x), lo.y + math.min(0, x.y), lo.z + math.min(0, x.z))
                    hi = Vector(hi.x + math.max(0, x.x), hi.y + math.max(0, x.y), hi.z + math.max(0, x.z))
                    D.ent:SetRenderBounds(lo, hi)
                else
                    D.ent:SetRenderBounds(GSA1.RENDER_BOUNDS_MIN, GSA1.RENDER_BOUNDS_MAX)
                end
            end
        end
    end
    if not xf then
        m.xform = nil
        local ok, g = gsa1.CastDrawTransform(id)
        after(false)
        return ok, g
    end
    local s = math.min(4, math.max(0.25, tonumber(xf.scale) or 1))
    local lim = (gsa1.CAST and tonumber(gsa1.CAST.OFFSET_MAX)) or 65536
    local function off(v) return math.min(lim, math.max(-lim, tonumber(v) or 0)) end
    m.xform = { x = off(xf.x), y = off(xf.y), z = off(xf.z), yaw = tonumber(xf.yaw) or 0, scale = s }
    local ok, k, code = gsa1.CastDrawTransform(id, m.xform.x, m.xform.y, m.xform.z, m.xform.yaw, s)
    if not ok then
        log("%s: Free Move refused: %s (%s)", Ca.Describe(m), tostring(k), tostring(code))
        return false, k
    end
    after(true)
    -- the self-check line, once a session: what the module's next view wrote with the transform (gsa1.CastDrawBounds after a PrepareView: Ca.TransformCheck in the next think)
    if not Ca.checks.transform and not Ca.checks.transformAsk then Ca.checks.transformAsk = { m = m, id = id, at = SysTime() } end
    return true
end
function Ca.TransformCheck(now)
    local q = Ca.checks.transformAsk
    if not q or Ca.checks.transform then return end
    if q.at == now then return end
    local n = gsa1.CastDrawBounds and gsa1.CastDrawBounds(q.id) or nil
    if n == nil then
        if now - q.at > 5 then
            Ca.checks.transformAsk = nil
            log("self-check: transform on 0 vertices (%s: no view was prepared with it in 5 s%s)", Ca.Describe(q.m), gsa1.CastDrawBounds and "" or "; this module has no gsa1.CastDrawBounds")
        end
        return
    end
    Ca.checks.transform, Ca.checks.transformAsk = tonumber(n) or 0, nil
    local xf = q.m.xform or { x = 0, y = 0, z = 0, yaw = 0, scale = 1 }
    log("self-check: transform on %d vertices (%s: offset %.0f %.0f %.0f, turn %.0f, scale %.2f)", tonumber(n) or 0, Ca.Describe(q.m), xf.x, xf.y, xf.z, xf.yaw, xf.scale)
end
function Ca.FreeMove(m, on)
    if on and not Ca.HaveModule() then return false, "this G-SA1 module has no Free Move (the feature \"cast\" is needed)" end
    if on then
        if Ca.driven then Ca.StopDriving("Free Move") end
        Ca.freeMove = m
        m.xform = m.xform or { x = 0, y = 0, z = 0, yaw = 0, scale = 1 }
    elseif Ca.freeMove == m or not m then
        Ca.freeMove = nil
    end
    return true
end
function Ca.PutBack(m) return Ca.SetTransform(m, nil) end
function Ca.SetScale(m, s)
    local xf = m and m.xform or { x = 0, y = 0, z = 0, yaw = 0, scale = 1 }
    return Ca.SetTransform(m, { x = xf.x, y = xf.y, z = xf.z, yaw = xf.yaw, scale = s })
end
-- Place here: the world re-made at the drawn spot and facing, the scale and the list kept
function Ca.PlaceHere(m)
    if not m or m.you then return nil, "only a cast member" end
    local xf = m.xform
    if not xf then return m end
    local pos = Vector(m.drawPos.x + xf.x, m.drawPos.y + xf.y, m.drawPos.z + xf.z + 1)
    return Ca.Remake(m, pos, (m.drawYaw or 0) + xf.yaw, "placed")
end
function Ca.WarpToCamera(m)
    if not m or m.you then return nil, "only a cast member" end
    local pos, yaw = Ca.PlacePoint()
    return Ca.Remake(m, pos, yaw, "warped to the camera")
end
function Ca.Remember(m)
    if not m then return false end
    local xf = m.xform or { x = 0, y = 0, z = 0, yaw = 0, scale = 1 }
    m.remembered = { pos = Vector(m.drawPos.x + xf.x, m.drawPos.y + xf.y, m.drawPos.z + xf.z), yaw = (m.drawYaw or 0) + xf.yaw, scale = xf.scale }
    return true
end
function Ca.Recall(m)
    if not (m and m.remembered) or m.you then return nil, "nothing remembered" end
    local r = m.remembered
    local n = Ca.Remake(m, Vector(r.pos), r.yaw, "recalled")
    if n and r.scale ~= 1 then Ca.SetScale(n, r.scale) end
    return n
end
-- the keys while Free Move is on: WASD relative to the camera, Space / Ctrl up and down, Shift faster, Alt slower; the wheel turns (P.CastBind)
local function free_move_step(dt)
    local m = Ca.freeMove
    if not m or dt <= 0 then return end
    local keys = P.keys or 0
    local f, s, u = P.moveF or 0, P.moveS or 0, 0
    if band(keys, IN_JUMP_) ~= 0 then u = u + 1 end
    if band(keys, IN_DUCK_) ~= 0 then u = u - 1 end
    if f == 0 and s == 0 and u == 0 then return end
    local speed = cv.speed:GetFloat()
    if band(keys, IN_SPEED_) ~= 0 then speed = speed * 4 end
    if band(keys, IN_WALK_) ~= 0 then speed = speed * 0.25 end
    local _, ang = cam_eye()
    local y = math.rad(ang.y)
    local fx, fy, rx, ry = math.cos(y), math.sin(y), math.sin(y), -math.cos(y)
    local xf = m.xform or { x = 0, y = 0, z = 0, yaw = 0, scale = 1 }
    Ca.SetTransform(m, { x = xf.x + (fx * f + rx * s) * speed * dt, y = xf.y + (fy * f + ry * s) * speed * dt, z = xf.z + u * speed * dt, yaw = xf.yaw, scale = xf.scale })
end

-- head and face (photo 4.6) ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- face = { how = "game" / "event" / "anim", name = a face animation of the Faces page's library, loop = bool, hold = bool }
function Ca.SetFace(m, face)
    if not m then return false end
    local why = Ca.FACELESS[kind_of(m)]
    if why and face and face.how ~= "game" then return false, why end
    m.face = face
    return true
end
function Ca.ShowFace(m)
    local f = m and m.face
    local id = m and world_id(m)
    if not (f and id) then return false end
    if Ca.FACELESS[kind_of(m)] and f.how ~= "game" then return false, Ca.FACELESS[kind_of(m)] end
    if f.how == "game" then
        if gsa1.FaceStop then gsa1.FaceStop(id) end
        if gsa1.FaceMode then gsa1.FaceMode(id, false, false) end
        return true
    elseif f.how == "event" then
        return gsa1.FaceMode and gsa1.FaceMode(id, true, false) or false
    elseif f.how == "anim" then
        local F = GSA1.Faces
        local lib = F and F.Library and F.Library() or {}
        for _, a in ipairs(lib) do
            if a.name == f.name then
                local spec = F.SpecOf(a, f.hold)
                local flags = (f.hold and gsa1.FACE and gsa1.FACE.HOLD_LAST) or 0
                return gsa1.FaceSequence and gsa1.FaceSequence(id, spec, flags) or false
            end
        end
        return false, "no such face animation"
    end
    return false
end
-- look = { how = "off" / "camera" / "point" / "member" / "angles", point = Vector, slot = n, yaw, pitch }
function Ca.SetLook(m, look)
    if not m then return false end
    local why = Ca.NO_LOOK[kind_of(m)]
    if why and look and look.how ~= "off" then return false, why end
    m.look = look
    return Ca.ApplyLook(m)
end
function Ca.ApplyLook(m)
    local l, id = m and m.look, m and world_id(m)
    if not (l and id and gsa1.Look) then return false end
    if l.how == "off" then return gsa1.Look(id, gsa1.LOOK_OFF or 0) end
    if l.how == "angles" then return gsa1.Look(id, gsa1.LOOK_ANGLES or 2, tonumber(l.yaw) or 0, tonumber(l.pitch) or 0, 0) end
    local p
    if l.how == "camera" then p = cam_eye()
    elseif l.how == "point" then p = l.point
    elseif l.how == "member" then
        local o = Ca.Get(l.slot)
        local C = o and (o.you and GSA1.Char or o)
        if C and C.drawPos then p = C.drawPos + Vector(0, 0, (C.info and C.info.eyes) or 28) end
    end
    if not p then return false end
    return gsa1.Look(id, gsa1.LOOK_POINT or 1, p.x, p.y, p.z)
end

-- the ticks (photo 4.1, 4.7): after your own tick (cl_photo.lua's GSA1.FollowersThink wrap), every Live and driven member once with its own time; Held ones are not called at all --------------------------
local function own_view(m)
    m.vo, m.vt = m.vo or Vector(), m.vt or Vector()
    local y = math.rad(m.drawYaw or 0)
    local c = (m.info and m.info.center) or 20
    m.vt:SetUnpacked(m.drawPos.x, m.drawPos.y, m.drawPos.z + c)
    m.vo:SetUnpacked(m.drawPos.x - math.cos(y) * 60, m.drawPos.y - math.sin(y) * 60, m.drawPos.z + c + 30)
    return m.vo, m.vt
end
-- SEAM for the photo menu: the driven member's buttons (what the menu's own button and key would press is held back there)
Ca.FilterDrive = Ca.FilterDrive or function(m, buttons) return buttons end
local function tick_one(m, dt, now)
    if m.goingLive then
        m.goingLive = nil
        run_hook("GSA1CastGoingLive", m)
        if m.removed or (m.castState ~= "live" and m.castState ~= "driven") then return end
    end
    local sx, sy, buttons = 0, 0, 0
    local yaw = m.drawYaw or 0
    local co, ct
    -- the emote wheel thinks before the driven member's tick, as before your own (its GSA1PreTick): TAB opens the member's wheel (GSA1.WheelTarget)
    local W = GSA1.Wheel
    if Ca.driven == m and W and W.Think then
        local wok, werr = pcall(W.Think)
        if not wok and not Ca.wheelErr then Ca.wheelErr = true log("the wheel on %s: %s", Ca.Describe(m), tostring(werr)) end
        if m.removed or Ca.driven ~= m then return end
    end
    if Ca.driven == m then
        local busy = vgui and vgui.CursorVisible and vgui.CursorVisible() and not (Ca.MenuOpen and Ca.MenuOpen())
        if not busy and not (Ca.MenuOpen and Ca.MenuOpen()) then
            sx, sy, buttons = Ca.keyIn.sx, Ca.keyIn.sy, Ca.keyIn.buttons
            local psx, psy, pb = nil, nil, nil
            if GSA1.PadInput then psx, psy, pb = GSA1.PadInput() end
            if psx then sx, sy, buttons = psx, psy, bor(buttons, pb or 0) end
            buttons = Ca.FilterDrive(m, buttons) or buttons
        end
        yaw = Ca.orbit.yaw
        co, ct = Ca.orbitEye, Ca.orbitTarget
    elseif cv.view:GetBool() then
        co, ct = own_view(m)
    else
        local eye, ang = cam_eye()
        m.vo, m.vt = m.vo or Vector(), m.vt or Vector()
        m.vo:Set(eye)
        m.vt:Set(eye + ang:Forward() * 100)
        co, ct = m.vo, m.vt
    end
    if not gsa1.TICK_HOST_CAMERA then co, ct = nil, nil end
    if m.look and (m.look.how == "camera" or m.look.how == "member") then Ca.ApplyLook(m) end
    if gsa1.HoldAir then gsa1.HoldAir(m.id) end
    local hflags = GSA1.HostWaterFlags and GSA1.HostWaterFlags(m) or 0
    local n, err, code = gsa1.Tick(m.id, sx, sy, yaw, buttons, dt, GSA1.cv.stick_raw and GSA1.cv.stick_raw:GetBool() or false, hflags, co, ct)
    if not n then
        log("member %s: its game stopped (%s: %s): made again where it was, with its list", Ca.Describe(m), tostring(code), tostring(err))
        Ca.Remake(m, Vector(m.drawPos), m.drawYaw, "a fault")
        return
    end
    gsa1.GetState(m.id, m.state)
    Ca.Render(m)
    if m.playing then
        m.playT = (m.playT or 0) + dt
        local K = gsa1.CAST or {}
        if m.loopAll and m.listSeconds and m.listSeconds > 0.6 and m.playT >= m.listSeconds - 0.5 and K.APPEND then
            -- "Loop the whole list" (photo 4.7): the list again behind the running one (gsa1.CAST.APPEND, SA1_EMOTE_APPEND: every appended step blends at least 1 pair), so the loop blends like any step
            local steps = Ca.StepsOf(m.list)
            if steps then
                for _, s in ipairs(steps) do if s.link == 0 then s.link = 1 end end
                local ok, err = gsa1.EmoteQueue(m.id, steps, K.APPEND, nil, A and A.Fps and A.Fps() or 60)
                if not ok then log("%s: the list again: %s", Ca.Describe(m), tostring(err)) m.loopAll = false end
            end
            m.playT = m.playT - m.listSeconds
        elseif m.listSeconds and m.playT >= m.listSeconds then
            m.playing = false
        end
    end
end
function P.CastTick(now)
    if not cv.on:GetBool() then return end
    local ticked = false
    for s = 2, 16 do
        local m = Ca.members[s]
        if m and not m.removed then
            local dt = math.Clamp(now - (m.last or now), 0, 0.25)
            m.last = now
            local step = m.stepOnce
            if step then
                m.stepOnce = nil
                ticked = true
                local ok, err = pcall(tick_one, m, step, now)
                if not ok then log("member %s: %s", Ca.Describe(m), tostring(err)) end
                if m.stepAlpha and not m.removed then Ca.Render(m, m.stepAlpha) end
            elseif m.castState == "live" or m.castState == "driven" then
                ticked = true
                local ok, err = pcall(tick_one, m, dt, now)
                if not ok then log("member %s: %s", Ca.Describe(m), tostring(err)) end
            end
        end
    end
    -- you Live: your list's clock
    local Y = Ca.you
    if Y.playing and GSA1.Char and P.released[GSA1.Char] then
        Y.playT = (Y.playT or 0) + math.Clamp(now - (Y.last or now), 0, 0.25)
        if Y.listSeconds and Y.playT >= Y.listSeconds then Y.playing = false end
    end
    Y.last = now
    -- the events of the cast's worlds, only in a frame one of them ran (a frozen frame calls no world: 0.9.9d's P3); your own come with your tick
    if ticked and gsa1.PollEvents and not (GSA1.Char and P.released[GSA1.Char]) and GSA1.DispatchEvent then
        Ca.events = Ca.events or {}
        local ev = gsa1.PollEvents(Ca.events)
        for i = 1, ev.count or #ev do GSA1.DispatchEvent(GSA1.Char, ev[i], now) end
    end
end
-- SEAM: one pair of a held member (dt 1/30: libsa1's accumulator holds less than a pair, so it runs exactly one) and its render at alpha (Advance one frame; beta 4's people). You: P.StepOnce
function Ca.Step(m, alpha)
    if not m then return false end
    if m.you then
        if GSA1.Char then P.StepOnce(GSA1.Char, 1 / 30) end
        return true
    end
    if m.castState ~= "held" then return false, "only a held character steps" end
    m.stepOnce, m.stepAlpha = 1 / 30, alpha
    return true
end

-- the events of a cast world (cl_character.lua's GSA1.DispatchEvent): never your character's; a fault or the game's own end makes it again (photo 4.8, C9)
function GSA1.CastEvent(e, now)
    local id = e and e.character
    if not id or id == 0 then return false end
    local m = Ca.byId[id]
    if not m then return Ca.goneIds[id] == true end
    local EV = GSA1.EV or {}
    if e.type == EV.FAULT or e.type == EV.DEATH or e.type == EV.RESTART then
        m.remakeWhy = e.type == EV.FAULT and "a game code fault" or "the game ended it"
    end
    return true
end
local function remake_pending()
    for s = 2, 16 do
        local m = Ca.members[s]
        if m and m.remakeWhy and not m.removed then
            local why = m.remakeWhy
            m.remakeWhy = nil
            log("member %s: %s: made again where it was, standing, with its list", Ca.Describe(m), why)
            Ca.Remake(m, Vector(m.drawPos), m.drawYaw, why)
        end
    end
end

-- the keys (photo 4.2): L, M and the D-pad in photo mode's think (cl_photo.lua), the number binds and the orbit's wheel in its bind wrap -------------------------------------------------------------
-- the photo menu's own answer when it is open (feat/cl_photomenu.lua may set Ca.MenuOpen; else asked of GSA1.PhotoMenu by its usual names)
Ca.MenuOpen = Ca.MenuOpen or function()
    if GSA1.PhotoMenuOpen then return GSA1.PhotoMenuOpen() == true end
    local PM = GSA1.PhotoMenu
    if not PM then return false end
    if type(PM.IsOpen) == "function" then return PM.IsOpen() == true end
    return PM.open == true
end
local function key_busy()
    local ply = LocalPlayer()
    if IsValid(ply) and ply.IsTyping ~= nil and ply:IsTyping() == true then return true end
    if gui and gui.IsConsoleVisible and gui.IsConsoleVisible() then return true end
    if gui and gui.IsGameUIVisible and gui.IsGameUIVisible() then return true end
    if vgui and vgui.CursorVisible and vgui.CursorVisible() and not Ca.MenuOpen() then return true end
    return false
end
local function key_down(code) return code > 0 and input ~= nil and input.IsButtonDown(code) or false end
Ca.lWas, Ca.mWas, Ca.padWas = Ca.lWas or false, Ca.mWas or false, Ca.padWas or 0
function P.CastThink(now, dt)
    if not cv.on:GetBool() then return end
    if not Ca.lateDone then Ca.LateWraps() end
    if Ca.checks.transformAsk then Ca.TransformCheck(now) end
    remake_pending()
    -- a list that waited for its cutscene animations (no table made a frame: 0.9.9d's frozen frame makes no garbage, P19)
    for s = 1, 16 do
        local m = s == 1 and Ca.you or Ca.members[s]
        if m and m.pendingSend then
            if now - (m.pendingSince or now) > 10 then
                m.pendingSend, m.pendingSince = nil, nil
                log("%s: a cutscene animation of the list did not load in 10 s", Ca.Describe(m))
            else
                Ca.SendList(m)
            end
        end
    end
    local busy = key_busy()
    local l, mm = key_down(cv.play:GetInt()), key_down(cv.playall:GetInt())
    if l and not Ca.lWas and not busy then Ca.Play() end
    if mm and not Ca.mWas and not busy then Ca.PlayAll() end
    Ca.lWas, Ca.mWas = l, mm
    -- the D-pad, while the photo menu is closed: left / right choose, up = L, down = M
    local p = GSA1.pad
    local raw = p and p.connected and (p.raw or 0) or 0
    if cv.dpad:GetBool() and not Ca.MenuOpen() then
        local edge = band(raw, bit.bnot(Ca.padWas))
        if band(edge, PAD_LEFT) ~= 0 then Ca.Step1(-1) end
        if band(edge, PAD_RIGHT) ~= 0 then Ca.Step1(1) end
        if band(edge, PAD_UP) ~= 0 then Ca.Play() end
        if band(edge, PAD_DOWN) ~= 0 then Ca.PlayAll() end
    end
    Ca.padWas = raw
    free_move_step(dt or 0)
end
function P.CastBind(ply, bind, pressed, code)
    if not cv.on:GetBool() then return nil end
    local n = cv.slots:GetBool() and Ca.SlotOfBind(bind)
    if n then
        if pressed and GSA1.Char then Ca.Choose(n) end
        return true
    end
    if bind == "invprev" or bind == "invnext" then
        if Ca.driven then
            if pressed then Ca.orbit.dist = math.Clamp(Ca.orbit.dist * (bind == "invprev" and 0.9 or 1 / 0.9), 40, 600) end
            return true
        elseif Ca.freeMove then
            if pressed then
                local m = Ca.freeMove
                local xf = m.xform or { x = 0, y = 0, z = 0, yaw = 0, scale = 1 }
                Ca.SetTransform(m, { x = xf.x, y = xf.y, z = xf.z, yaw = xf.yaw + (bind == "invprev" and 15 or -15), scale = xf.scale })
            end
            return true
        end
    end
    return nil
end
-- the driven member's user command (cl_photo.lua's cmd_body, before CreateMove clears it)
function P.CastCmd(cmd)
    if Ca.driven and GSA1.InputFromCmd then GSA1.InputFromCmd(cmd, Ca.keyIn) end
end
-- the orbit camera (photo 4.4): behind and above the driven member, the mouse turns it, the wheel zooms 40-600, kept out of brushes by the free camera's hull trace
local cv_yaw, cv_pitch
function P.CastMouse(cmd, x, y)
    if not Ca.driven then return nil end
    -- the open wheel takes the mouse (its own InputMouseApply may come after photo mode's)
    local W = GSA1.Wheel
    if W and W.open and W.MouseApply then
        local r = W.MouseApply(cmd, x, y)
        return r == nil and true or r
    end
    cv_yaw, cv_pitch = cv_yaw or GetConVar("m_yaw"), cv_pitch or GetConVar("m_pitch")
    Ca.orbit.yaw = Ca.orbit.yaw - x * (cv_yaw and cv_yaw:GetFloat() or 0.022)
    Ca.orbit.pitch = math.Clamp(Ca.orbit.pitch + y * (cv_pitch and cv_pitch:GetFloat() or 0.022), -60, 80)
    if cmd then
        if cmd.SetMouseX then cmd:SetMouseX(0) end
        if cmd.SetMouseY then cmd:SetMouseY(0) end
    end
    return true
end
local o_res = {}
function P.CastView(cam, base)
    local m = Ca.driven
    if not m or m.removed then return nil end
    local c = (m.info and m.info.center) or 20
    Ca.orbitTarget = Ca.orbitTarget or Vector()
    Ca.orbitEye = Ca.orbitEye or Vector()
    Ca.orbitTarget:SetUnpacked(m.drawPos.x, m.drawPos.y, m.drawPos.z + c)
    local p, y = math.rad(Ca.orbit.pitch), math.rad(Ca.orbit.yaw)
    local d = Ca.orbit.dist
    local fx, fy, fz = math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), -math.sin(p)
    local ex, ey, ez = Ca.orbitTarget.x - fx * d, Ca.orbitTarget.y - fy * d, Ca.orbitTarget.z - fz * d
    Ca.orbitEye:SetUnpacked(ex, ey, ez)
    if util and util.TraceHull then
        local r = util.TraceHull({ start = Ca.orbitTarget, endpos = Ca.orbitEye, mins = Vector(-5, -5, -5), maxs = Vector(5, 5, 5), mask = MASK_SOLID_BRUSHONLY or 16395, output = o_res }) or o_res
        if r and r.Hit and r.HitPos and not r.StartSolid then Ca.orbitEye:Set(r.HitPos) end
    end
    Ca.orbitAng = Ca.orbitAng or Angle()
    Ca.orbitAng.p, Ca.orbitAng.y, Ca.orbitAng.r = Ca.orbit.pitch, Ca.orbit.yaw, 0
    return { origin = Ca.orbitEye, angles = Ca.orbitAng, fov = cam and cam.fov or 75, drawviewer = false }
end

-- the emote wheel on the driven member (photo 4.4: TAB opens the controlled member's own wheel): the wheel's seam GSA1.WheelTarget (feat/cl_wheel.lua, which loads after this file and keeps a function it
-- finds there: its default is your own character, as the one below falls back to). GSA1.WheelTargetFree(): the wheel may open on the driven member though photo mode holds the input (asked by W.Busy)
Ca.prevWheelTarget = Ca.prevWheelTarget or (type(GSA1.WheelTarget) == "function" and GSA1.WheelTarget) or function() return GSA1.Char end
GSA1.WheelTarget = function(...)
    if P.state == "on" and Ca.driven and not Ca.driven.removed then return Ca.driven end
    return Ca.prevWheelTarget(...)
end
function GSA1.WheelTargetFree()
    if not (P.state == "on" and Ca.driven and not Ca.driven.removed) then return false end
    if Ca.MenuOpen and Ca.MenuOpen() then return false end
    if P.prevInputBlocked and P.prevInputBlocked() then return false end
    return true
end
function Ca.LateWraps()
    Ca.lateDone = true
end

-- photo mode's start and end (cl_photo.lua's hooks) ------------------------------------------------------------------------------------------------------------------------------------------------------------------
hook.Add("GSA1PhotoStarted", "gsa1_cast", function()
    -- photo mode's start holds everything, the cast too (0.9.9d's start)
    for _, m in pairs(Ca.members) do
        if m.castState == "live" or m.castState == "driven" then
            if m.playing then m.paused = true end
            m.playing = false
            m.castState = "held"
        end
        m.last = SysTime()
    end
    Ca.driven, Ca.freeMove, Ca.chosen = nil, nil, 1
    Ca.you.playing, Ca.you.paused, Ca.you.castState = false, false, "held"
end)
hook.Add("GSA1PhotoEnding", "gsa1_cast", function(why)
    if Ca.driven then Ca.StopDriving("photo mode ended") end
    Ca.freeMove = nil
    -- Free Move of you is dropped: your character is where its game is
    if GSA1.Char and Ca.you.xform and Ca.HaveModule() then Ca.SetTransform(Ca.you, nil) end
    if GSA1.Char then GSA1.Char.castMoved = nil end
    if not cv.keep:GetBool() then
        Ca.Clear("photo mode ended (" .. tostring(why) .. ")")
        return
    end
    for _, m in pairs(Ca.members) do
        if m.castState ~= "held" then
            if m.playing then m.paused = true end
            m.playing = false
            m.castState = "held"
        end
    end
end)
hook.Add("ShutDown", "gsa1_cast", function() pcall(Ca.Clear, "the map's end") end)
if cvars and cvars.AddChangeCallback then
    cvars.AddChangeCallback("gsa1_photo_cast_sounds", function()
        for _, m in pairs(Ca.members) do if m.id then apply_sound(m) end end
    end, "gsa1_cast")
    cvars.AddChangeCallback("gsa1_photo_cast", function(_, _, new)
        if tonumber(new) == 0 then Ca.Clear("the cast turned off") end
    end, "gsa1_cast")
    -- the keys refused both ways (photo 4.2, C10): L and M against every key photo mode refuses, the photo key, each other and the number binds
    local function slot_key(code)
        if not (cv.slots:GetBool() and input and input.LookupBinding and input.GetKeyCode) then return nil end
        for i = 0, 9 do
            local name = input.LookupBinding("slot" .. i)
            if name and input.GetKeyCode(name) == code then return "the key of slot" .. i end
        end
        return nil
    end
    local function refusal(code, skip)
        code = tonumber(code) or 0
        if code <= 0 then return nil end
        if skip ~= "gsa1_photo_key" and P.cv.key and P.cv.key:GetInt() == code then return "the photo mode key" end
        return (P.KeyRefused and P.KeyRefused(code, skip)) or slot_key(code)
    end
    Ca.KeyRefused = refusal
    for _, name in ipairs({ "gsa1_photo_play_key", "gsa1_photo_playall_key" }) do
        cvars.AddChangeCallback(name, function(n, old, new)
            if Ca.keyBack and Ca.keyBack[n] ~= nil and tonumber(new) == Ca.keyBack[n] then
                Ca.keyBack[n] = nil
                return
            end
            local why = refusal(new, n)
            if why then
                Ca.keyBack = Ca.keyBack or {}
                Ca.keyBack[n] = tonumber(old)
                local W = GSA1.Wheel
                local kn = W and W.KeyName or tostring
                Ca.keyNote = string.format("%s is %s: %s stays %s", kn(tonumber(new)), why, n == "gsa1_photo_play_key" and "the cast's play key" or "the cast's play-all key", kn(tonumber(old)))
                log("%s", Ca.keyNote)
                chat("%s", Ca.keyNote)
                RunConsoleCommand(n, tostring(old))
            elseif tonumber(new) ~= tonumber(old) then
                Ca.keyNote = nil
            end
        end, "gsa1_cast")
    end
end

-- the bar (photo 4.10): one box per character along the bottom (number, name, state; the chosen one outlined, "+" for an empty number), while the photo menu is open and for 2 s after a number, L or M;
-- in DrawOverlay (the HUD switch does not hide it); never in a screenshot taken after those 2 s
function Ca.BarShown()
    if not (photo_on() and cv.bar:GetBool() and cv.on:GetBool() and GSA1.Char) then return false end
    if GSA1.PhotoMenuCleanFrame and GSA1.PhotoMenuCleanFrame() then return false end      -- (the photo menu's self-timer picture: a clean frame)
    return Ca.MenuOpen() or SysTime() < Ca.barUntil
end
function Ca.BarBoxes()
    local out = {}
    local top = math.max(2, math.min(16, cv.max:GetInt()))
    local list = Ca.List()
    local by = {}
    for _, m in ipairs(list) do by[m.slot] = m end
    for s = 1, top do
        local m = by[s]
        out[#out + 1] = { slot = s, text = m and string.format("%d %s", s, tostring(m.title or "?")) or string.format("%d +", s), word = m and Ca.StateWord(m) or "", chosen = Ca.chosen == s, empty = m == nil }
    end
    return out
end
hook.Add("DrawOverlay", "gsa1_cast", function()
    if not Ca.BarShown() then return end
    local boxes = Ca.BarBoxes()
    local sw, sh = ScrW(), ScrH()
    local n = #boxes
    local w = math.min(160, (sw * 0.9) / math.max(n, 1))
    local h = 40
    local x0, y0 = (sw - w * n) / 2, sh - h - 12
    local Tx = GSA1.Text
    local font = Tx and Tx.FontFor and Tx.FontFor("photo_hint", 18) or "DermaDefaultBold"
    for i, b in ipairs(boxes) do
        local x = x0 + (i - 1) * w
        surface.SetDrawColor(0, 0, 0, b.empty and 90 or 150)
        surface.DrawRect(x + 2, y0, w - 4, h)
        if b.chosen then
            surface.SetDrawColor(189, 246, 4, 255)
            surface.DrawOutlinedRect(x + 2, y0, w - 4, h)
        end
        draw.SimpleText(b.text, font, x + w / 2, y0 + 12, color_white, TEXT_ALIGN_CENTER or 1, TEXT_ALIGN_CENTER or 1)
        if b.word ~= "" then draw.SimpleText(b.word, "DermaDefault", x + w / 2, y0 + 29, Color(200, 200, 200), TEXT_ALIGN_CENTER or 1, TEXT_ALIGN_CENTER or 1) end
    end
end)

-- cast this follower / follow again (photo 4.3): the follower removed and a member of its kind, skin and upgrades made where it was drawn; "Follow again" the reverse
function Ca.CastFollower(F)
    local Fo = GSA1.Followers
    if not (F and Fo and Fo.Remove) then return false, "no such follower" end
    local name = F.def and F.def.name or F.name
    local e = Ca.EntryByName(name)
    if not e then return false, tostring(F.title) .. " cannot be in the cast" end
    local pos, yaw = Vector(F.drawPos), F.drawYaw or 0
    Fo.Remove(F, "made a cast member")
    local m, why = Ca.Make(e, { pos = pos, yaw = yaw, why = "cast from a follower", fromFollower = { name = name } })
    if not m then return false, why end
    return true, m
end
function Ca.FollowAgain(m)
    if not (m and not m.you and GSA1.SpawnFollower) then return false, "not a cast member" end
    local name = (m.fromFollower and m.fromFollower.name) or m.name
    local ok, err = GSA1.SpawnFollower(name, { why = "followed again" })
    if not ok then return false, err end
    Ca.Remove(m, "follows you again")
    return true
end

-- the console (extras: every one is also a button of the panel)
if concommand then
    concommand.Add("gsa1_cast_add", function(_, _, args)
        local ok, r = Ca.Add(args and args[1] or "tails")
        chat("the cast: %s", ok and ("added " .. tostring(r.title) .. " as " .. tostring(r.slot)) or tostring(r))
    end, nil, "G-SA1: add a character to photo mode's cast (a name of the character list; in photo mode)")
    concommand.Add("gsa1_cast_clear", function() Ca.Clear("the command") end, nil, "G-SA1: remove photo mode's cast")
    concommand.Add("gsa1_cast_play", function() Ca.Play() end, nil, "G-SA1: play or pause the chosen character's animations (as L)")
    concommand.Add("gsa1_cast_playall", function() Ca.PlayAll() end, nil, "G-SA1: play or pause everyone's animations together (as M)")
end
