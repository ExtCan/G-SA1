-- G-SA1 photo mode's menu, the client's part (1.0.0-beta2, lane b2-menu; sadc docs/research/gsa1_100_photo.md 4.11-4.13, 4.15, 4.16 with RY.9, 7.2, 7.2c, 9, 10 MN1-MN10; the owner's answer 6, rounds plan
-- 14.1bl: "When you press the Y button on controller (the equivalent on keyboard) you open a menu. The menu will have options like advance 1 frame, spawn character/npc with a list of all currently
-- spawned chararcters, control character, pose, a posing mode where you can make poses"; 14.1bm: more entries allowed). The pure part is feat/sh_photomenu.lua (pages, lines, cursor, repeats, the
-- chosen character, Advance's plan); this file draws it and reads the input. The design of each 14.1bm addition: sadc/build/research/b2/b2-menu/design_14_1bm.md (MN11-MN19, each the first to drop).
--   * WHEN: photo mode on ("on", feat/cl_photo.lua) with a character of yours, gsa1_photo_menu on. The controller's button (gsa1_photo_menu_pad, Y) read raw as photo mode reads its own; the key
--     bound to +reload (R on the owner's PC: G-SA1's key for the game's Y, cl_character.lua's IN_RELOAD -> BTN_ACTION2) answered by its bind's NAME in the GSA1.BindOverride chain and swallowed
--     (with the menu's cursor shown the bind may not come: the key that bind names is also read with input.IsButtonDown, risk K11; the self-check line says which one came); gsa1_photo_menu_key.
--   * WHILE OPEN: the cursor shows (gui.EnableScreenClicker) with one transparent panel for the mouse (keyboard input off: the keys stay the game's binds, swallowed here by key code); the free camera
--     holds its place; the binds of the keys the menu reads never reach Sandbox; the number keys, L and M work as without it; K still leaves photo mode; Escape and Start close only the menu.
--   * ADVANCE ONE FRAME (4.12): every Held character of yours runs one ordinary pair with a still pad (the game's own code, the ordinary tick path), and the picture between two of the game's shows first
--     (gsa1_photo_step 60). Quiet by default: gsa1.SetSilent around the stepped worlds (feature "cast"). Never game logic: what a reference world does is never stepped.
--   * TOUCHING NOTHING (4.13): while photo mode is on, a character you drive sends nothing to Garry's Mod: I.OnHit, I.ContactsThink and I.OnLifted are held here (as cl_photo.lua holds I.KeyThink),
--     unless gsa1_photo_touch in single player. HIDE (4.16): GSA1.DrawCharacter and GSA1.DrawCharacterView skip a hidden id while photo mode is on (drawing only).
--   * TEXT: four elements of the text module (feat/cl_text.lua), registered here; only the menu's fixed words become pictures (PM.FIXED); names, files, numbers and every list are live text in the
--     element's font, so browsing never churns the cache and no cutscene line can ever reach a picture, the console or the log (MN9 with RY.7).
-- UNVERIFIED, only the game can show: the look, the slide and the pulse by eye; whether PlayerBindPress comes with the cursor shown; the mouse wheel on the panel; the self-timer's screenshot command.
GSA1 = GSA1 or {}
local PM = GSA1.PhotoMenu
if not PM then error("gsa1/feat/sh_photomenu.lua did not load: the photo menu needs it") end
local P = GSA1.Photo
if not (P and P.cv and P.cam) then error("gsa1/feat/cl_photo.lua did not load: the photo menu needs photo mode") end
local cv, pcv = PM.cv, P.cv
local band, bor, bnot = bit.band, bit.bor, bit.bnot
local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local PAD, LAY = PM.PAD, PM.LAYOUT
local K_UP, K_DOWN, K_LEFT, K_RIGHT = KEY_UP or 88, KEY_DOWN or 90, KEY_LEFT or 89, KEY_RIGHT or 91
local K_W, K_A, K_S, K_D = KEY_W or 33, KEY_A or 11, KEY_S or 29, KEY_D or 14
local K_ENTER, K_PADENTER, K_SPACE, K_BACK, K_DEL = KEY_ENTER or 64, KEY_PAD_ENTER or 51, KEY_SPACE or 65, KEY_BACKSPACE or 66, KEY_DELETE or 73
local K_LBR, K_RBR, K_PGUP, K_PGDN, K_HOME, K_END = KEY_LBRACKET or 53, KEY_RBRACKET or 54, KEY_PAGEUP or 76, KEY_PAGEDOWN or 77, KEY_HOME or 74, KEY_END or 75
local K_LCTRL, K_RCTRL = KEY_LCONTROL or 83, KEY_RCONTROL or 84
local M_LEFT, M_RIGHT = MOUSE_LEFT or 107, MOUSE_RIGHT or 108
-- the keys the open menu reads (their binds are swallowed while it is open: 4.11.3; Ctrl too, the free camera's down, which holds its place)
PM.MENU_KEYS = { [K_UP] = true, [K_DOWN] = true, [K_LEFT] = true, [K_RIGHT] = true, [K_W] = true, [K_A] = true, [K_S] = true, [K_D] = true, [K_ENTER] = true, [K_PADENTER] = true,
                 [K_SPACE] = true, [K_BACK] = true, [K_DEL] = true, [K_LBR] = true, [K_RBR] = true, [K_PGUP] = true, [K_PGDN] = true, [K_HOME] = true, [K_END] = true, [K_LCTRL] = true, [K_RCTRL] = true }
-- the binds the open menu swallows by name too (a bind without its key code; the free camera's moves; the right mouse, which looks while the menu is open)
PM.MENU_BINDS = { ["+forward"] = true, ["+back"] = true, ["+moveleft"] = true, ["+moveright"] = true, ["+jump"] = true, ["+duck"] = true, ["+lookup"] = true, ["+lookdown"] = true,
                  ["+left"] = true, ["+right"] = true, ["+attack"] = true, ["+attack2"] = true, ["undo"] = true, ["gmod_undo"] = true, ["+speed"] = true, ["+walk"] = true }

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("photo menu", fmt, ...) end
end
PM.Log = log

PM.M = PM.M or PM.New()
local M = PM.M
PM.stats = PM.stats or { opened = 0, presses = 0, pairs = 0, held_sounds = 0, binds = 0, fallback = 0, swallowed = 0 }
PM.hidden = PM.hidden or {}         -- [character id] = true: not drawn while photo mode is on (MN13)
PM.selfcheck = PM.selfcheck or {}   -- the two self-check lines, once a session each

-- the cast (feat/cl_cast.lua, lane b2-cast: photo 7.0's seams); every call through here, so a cast that is off or not loaded greys the lines that need it
local function cast()
    local C = GSA1.Cast
    if type(C) == "table" then return C end
    return nil
end
PM.CastApi = cast
local function cast_fn(name)
    local C = cast()
    local f = C and C[name]
    if type(f) == "function" then return f end
    return nil
end
local function cast_call(name, ...)
    local f = cast_fn(name)
    if not f then return nil, "the cast is not loaded" end
    local ok, a, b, c = pcall(f, ...)
    if not ok then
        log("the cast's %s: %s", name, tostring(a))
        return nil, "error: " .. tostring(a)
    end
    return a, b, c
end
PM.CastCall = cast_call

local function pad_raw()
    local p = GSA1.pad
    return p and p.connected and (p.raw or 0) or 0
end
local function pad_active()
    local p = GSA1.pad
    return p ~= nil and p.connected and p.active and true or false
end
local function singleplayer() return game.SinglePlayer() and true or false end

-- WHO IS IN THE SHOT: you first, your followers, the cast by its numbers (photo 4.11.4's list); each { key, name, kind, id, you, follower, member, num, char, state }.
-- The chosen one follows the cast's own choice (its number keys, the bar: GSA1.Cast.chosen) and sets it, so the bar and the menu always name the same one; a follower is the menu's own choice
function PM.Who()
    local out = {}
    local C = GSA1.Char
    local Ca = cast()
    if C then
        local st = "held"
        if PM.drivingYou then st = "you drive"
        elseif Ca and Ca.StateWord and Ca.you then st = Ca.StateWord(Ca.you) end
        out[#out + 1] = { key = "you", name = C.title or "You", kind = C.kind, id = C.id, you = true, char = C, state = st }
    end
    local Fo = GSA1.Followers
    for _, F in ipairs(Fo and Fo.list or {}) do
        out[#out + 1] = { key = "f" .. tostring(F.id), name = F.title or "Follower", kind = F.kind, id = F.id, follower = F, char = F, state = "follower, held" }
    end
    if Ca and Ca.members then
        for s = 2, 16 do
            local m = Ca.members[s]
            if m and not m.removed then
                out[#out + 1] = { key = "s" .. tostring(s), num = s, name = m.title or m.name or "?", kind = m.kind, id = m.id, member = m, char = m,
                                  state = Ca.StateWord and Ca.StateWord(m) or tostring(m.castState) }
            end
        end
    end
    return out
end
local function sync_chosen()
    local Ca = cast()
    if not Ca then return end
    if Ca.chosen ~= PM.caChosen then
        PM.caChosen = Ca.chosen
        if Ca.chosen == 1 or Ca.chosen == 0 then
            if not (M.chosen and string.sub(M.chosen, 1, 1) == "f") then M.chosen = "you" end
        elseif Ca.members and Ca.members[Ca.chosen] then
            M.chosen = "s" .. tostring(Ca.chosen)
        end
    end
end
PM.SyncChosen = sync_chosen
-- the model's PM.SetChosen, and the cast told: you are its number 1, a member its own number
local model_set_chosen = PM.ModelSetChosen or PM.SetChosen
PM.ModelSetChosen = model_set_chosen
function PM.SetChosen(Mm, key)
    model_set_chosen(Mm, key)
    local Ca = cast()
    if not Ca or type(key) ~= "string" then return end
    if key == "you" then Ca.chosen = 1
    elseif string.sub(key, 1, 1) == "s" then Ca.chosen = tonumber(string.sub(key, 2)) or Ca.chosen end
    PM.caChosen = Ca.chosen
end
function PM.ChosenEntry()
    sync_chosen()
    local e = PM.Chosen(M, PM.Who())
    return e
end
-- the one you drive now (nil: nobody; "you": yourself; else a cast member)
function PM.Driving()
    if PM.drivingYou then return "you" end
    local Ca = cast()
    return Ca and Ca.driven or nil
end

-- OPEN AND CLOSE ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
PM.panel = PM.panel or nil
local function make_panel()
    if PM.panel and PM.panel.IsValid and PM.panel:IsValid() then return PM.panel end
    if not (vgui and vgui.Create) then return nil end
    local p = vgui.Create("EditablePanel")
    if not p then return nil end
    if p.SetPos then p:SetPos(0, 0) end
    if p.SetSize then p:SetSize(ScrW(), ScrH()) end
    if p.SetKeyboardInputEnabled then p:SetKeyboardInputEnabled(false) end
    if p.SetMouseInputEnabled then p:SetMouseInputEnabled(true) end
    p.Paint = function() return true end
    p.OnMousePressed = function(self, code)
        local mx, my = 0, 0
        if self.CursorPos then mx, my = self:CursorPos() end
        PM.Mouse(code, true, mx, my)
    end
    p.OnMouseReleased = function(self, code)
        local mx, my = 0, 0
        if self.CursorPos then mx, my = self:CursorPos() end
        PM.Mouse(code, false, mx, my)
    end
    p.OnMouseWheeled = function(self, delta) PM.Wheel(delta) end
    PM.panel = p
    return p
end
local function cursor(on)
    on = on and true or false
    if PM.cursorOn == on then return end
    PM.cursorOn = on
    if gui and gui.EnableScreenClicker then gui.EnableScreenClicker(on) end
    local p = on and make_panel() or PM.panel
    if p and p.IsValid and p:IsValid() then
        if on then
            if p.SetSize then p:SetSize(ScrW(), ScrH()) end
            if p.Show then p:Show() end
        elseif p.Hide then
            p:Hide()
        end
    end
end
PM.Cursor = cursor
-- the menu's own cursor (photo mode's key test counts it as no other panel's: MN4)
function GSA1.PhotoMenuCursor() return M.open and PM.cursorOn == true end
function GSA1.PhotoMenuOpen() return M.open end
PM.IsOpen = GSA1.PhotoMenuOpen
-- the reload key is the menu's in photo mode: R does not reset the zoom then (cl_photo.lua cmd_body asks; the Camera page does it)
function GSA1.PhotoMenuTakesReload()
    return cv.menu ~= nil and cv.menu:GetBool() and cv.reload:GetBool() and GSA1.Char ~= nil
end
-- photo mode's reminder: the menu's keys in place of "R resets" (cl_photo.lua P.HintText asks); nil: the menu is off
function GSA1.PhotoMenuHint()
    if not (cv.menu and cv.menu:GetBool()) then return nil end
    local W = GSA1.Wheel
    local pb = cv.pad:GetInt()
    local pad = (pb == PAD.Y and "Y") or (pb > 0 and W and W.PadTitle and W.PadTitle(pb)) or nil
    local key
    if cv.reload:GetBool() then
        local _, name = PM.ReloadKey()
        key = name and string.upper(name) or nil
    end
    local own = cv.key:GetInt()
    if not key and own > 0 then key = W and W.KeyName and W.KeyName(own) or nil end
    local what = (key and pad) and (key .. " or " .. pad) or key or pad
    if not what then return nil end
    return (cv.reload:GetBool() and "" or "R resets; ") .. what .. ": the photo menu."
end
-- the free camera holds its place while the menu is open (cl_photo.lua cam_step asks)
function GSA1.PhotoMenuHoldsCamera()
    return (M.open and not PM.looking) or PM.drivingYou == true
end

function PM.Allowed()
    if not (cv.menu and cv.menu:GetBool()) then return false, "the photo menu is off" end
    if P.broken then return false, "photo mode stopped after an error" end
    if P.state ~= "on" then return false, "not in photo mode" end
    if not GSA1.Char then return false, "needs a character of yours" end
    return true
end

function PM.Open(how, now)
    now = now or SysTime()
    local ok, why = PM.Allowed()
    if not ok then return false, why end
    if not PM.OpenModel(M, now, how) then return false, "open" end
    PM.stats.opened = PM.stats.opened + 1
    if M.stepFreeze ~= P.t0 then
        -- a new freeze: Advance's first press shows the game's last picture as it is (4.12); the picture shown now is the freeze's in-between one
        local C = GSA1.Char
        M.stepFreeze, M.shown, M.steps, M.stepped = P.t0, (C and C.interp and tonumber(C.alpha)) or 1, 0, 0
    end
    M.who = nil
    PM.Refresh(M, PM.Ctx(now))
    cursor(true)
    PM.lastHow, PM.openBind = how, nil
    log("open (%s): %d lines", tostring(how), #(M.lines or {}))
    return true
end
function PM.Close(why, now)
    now = now or SysTime()
    if not M.open then return false end
    PM.CloseModel(M, now, why)
    cursor(false)
    PM.looking, PM.rmb = false, nil
    log("closed (%s)", tostring(why))
    -- the self-check line (11), once a session: how it was opened; whether the reload bind came while the menu's cursor showed (K11), or the key itself had to be read
    if not PM.selfcheck.open then
        PM.selfcheck.open = true
        log("self-check: opened by %s; the bind came with the cursor shown: %s", tostring(PM.lastHow or "?"), PM.openBind or "not pressed while the menu was open (closed by " .. tostring(why) .. ")")
    end
    return true
end
function PM.Toggle(how, now)
    if M.open then return PM.Close(how, now) end
    return PM.Open(how, now)
end

-- the context every line gets: the time, who is chosen, who is in the shot
function PM.Ctx(now)
    PM.SyncChosen()
    local who = PM.Who()
    local chosen = PM.Chosen(M, who)
    return { now = now or SysTime(), who = who, chosen = chosen, driving = PM.Driving(), pad = pad_active() }
end

-- ADVANCE ONE FRAME (4.12) -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- a character's picture at an alpha of the render (0: the pair before, 1: the game's last picture), with what GSA1.FrameRender keeps (cl_character.lua: the same fields, the batches when they changed)
function PM.RenderAt(C, alpha)
    if not (C and C.id and gsa1 and gsa1.Render) then return false, "no character" end
    local gen, bgen, x, y, z, yaw, interpolated, a, tris, shifted = gsa1.Render(C.id, alpha)
    if not gen then return false, bgen end
    C.renderGen, C.interpolated, C.alpha, C.triangles, C.drawYaw = gen, interpolated, a, tris, yaw
    C.shifted = shifted and true or false
    if C.drawPos and x then C.drawPos:SetUnpacked(x, y, z) end
    if C == GSA1.Char and IsValid(C.ent) then C.ent:SetPos(C.drawPos) end
    if C.batches and bgen ~= C.batchGen then
        C.batchGen = bgen
        gsa1.Batches(C.id, C.batches)
        C.matsDirty = true
    end
    return true
end

-- who steps: every Held character of yours (you unless you drive yourself or play Live; your followers only in a press where you step; Held cast members); never one in posing mode
function PM.Steppers(who)
    local out = { you = nil, followers = {}, members = {} }
    for _, w in ipairs(who or PM.Who()) do
        local st = tostring(w.state or "")
        local held = st == "held" or st == "follower, held"
        if w.you then
            if held then out.you = w end
        elseif w.follower then
            out.followers[#out.followers + 1] = w
        elseif w.member and held then
            out.members[#out.members + 1] = w
        end
    end
    if not out.you then out.followers = {} end      -- (a follower runs its leader's steps: none while you do not step; while you are Live they stay held, 4.1)
    return out
end

PM.silentIds = PM.silentIds or {}          -- [id] = what the switch goes back to (a cast member: the cast's own "the cast's sounds" setting)
PM.silentDropped = PM.silentDropped or {} -- [id] = the module's count of held one-shots when the switch went on (gsa1.SetSilent's second answer)
local function silent(id, on, back)
    if not (gsa1 and gsa1.SetSilent) or cv.step_sounds:GetBool() then return false end
    local ok, r, dropped = pcall(gsa1.SetSilent, id, on and true or false)
    if ok and r then
        if on then
            PM.silentIds[id] = back and true or false
            PM.silentDropped[id] = tonumber(dropped)
        end
        return true
    end
    return false
end
-- the silent switch goes back one frame after the step (after that frame's AudioUpdate has mixed the step's sounds); the one-shots the module held meanwhile, by its own counts
local function silent_off()
    local held, counted = 0, false
    for id, back in pairs(PM.silentIds) do
        if gsa1 and gsa1.SetSilent then
            local ok, r, dropped = pcall(gsa1.SetSilent, id, back == true)
            local d0 = PM.silentDropped[id]
            if ok and r and tonumber(dropped) and d0 then
                held, counted = held + math.max(0, tonumber(dropped) - d0), true
            end
        end
    end
    PM.silentIds, PM.silentDropped = {}, {}
    return counted and held or nil
end
PM.SilentOff = silent_off

-- one press. now: the frame's time. Returns the plan ({ run, alpha }) and the number of characters it moved, or nil and a reason
function PM.Advance(now)
    local ok, why = PM.Allowed()
    if not ok then return nil, why end
    local C = GSA1.Char
    local who = PM.Who()
    local s = PM.Steppers(who)
    local n = (s.you and 1 or 0) + #s.followers + #s.members
    if n == 0 then return nil, "everyone of yours is playing or driven: only Held characters step" end
    local plan = PM.StepPlan(M, cv.step:GetInt(), C and C.interp ~= false and GSA1.cv.interp:GetBool())
    PM.stats.presses = PM.stats.presses + 1
    if plan.run then
        -- the ordinary tick path for one pair: your character through photo mode's hold (GSA1.PhotoHolds answers "run once, 1/30 s": the cast's seam, cl_photo.lua), the followers through the wrapped
        -- GSA1.FollowersThink once after it, the cast members through the cast's own step
        PM.step = { alpha = plan.alpha, at = now, frame = FrameNumber(), you = s.you ~= nil, followers = #s.followers > 0, sounds = 0, n = n, pairs = nil }
        if s.you then silent(C.id, true) end
        for _, w in ipairs(s.followers) do silent(w.id, true) end
        local Ca = cast()
        local castQuiet = Ca and Ca.cv and Ca.cv.sounds and not Ca.cv.sounds:GetBool() or false
        for _, w in ipairs(s.members) do silent(w.id, true, castQuiet) end
        if s.you then
            -- (cl_photo.lua's seam: GSA1.PhotoHolds(C) answers this dt once; tick_character then runs its ordinary path; P.HeldTime takes the stepped time off the wall clocks' shift)
            if P.StepOnce and GSA1.PhotoHolds then
                P.StepOnce(C, PM.PAIR)
            else
                PM.step.you, PM.step.followers, PM.step.youWhy = false, false, "photo mode has no step seam (GSA1.PhotoHolds, P.StepOnce)"
            end
        end
        for _, w in ipairs(s.members) do
            local r, rwhy = cast_call("Step", w.member, plan.alpha)
            if not r then log("a cast member did not step: %s", tostring(rwhy)) end
        end
        PM.step.members = #s.members
        if not s.you or not PM.step.you then PM.StepEnd(now) end
        PM.stats.pairs = PM.stats.pairs + 1
    else
        -- the game's own picture of the pair that ran last: nothing runs
        if s.you then PM.RenderAt(C, plan.alpha) end
        for _, w in ipairs(s.followers) do PM.RenderAt(w.follower, plan.alpha) end
        for _, w in ipairs(s.members) do cast_call("Refresh", w.member) end
    end
    PM.StepDone(M, plan)
    return plan, n
end

-- your character's stepped tick has run (GSA1PostTick inside tick_character: after its own FrameRender with the clock's alpha): the picture at the press's alpha, the pairs it ran
hook.Add("GSA1PostTick", "gsa1_photomenu", function(C, st)
    local s = PM.step
    if not s or not s.you or C ~= GSA1.Char then return end
    s.pairs = st and tonumber(st.pairs) or nil
    PM.RenderAt(C, s.alpha)
    s.youDone = true
end)

-- the followers run their leader's new pair once (photo mode's wrap of GSA1.FollowersThink holds them otherwise: the followers' own think, P.prevFollowersThink, called once), then show the press's alpha
P.menuPrevFollowersThink = P.menuPrevFollowersThink or GSA1.FollowersThink
GSA1.FollowersThink = function(now)
    local r = P.menuPrevFollowersThink(now)
    local s = PM.step
    if s and s.youDone then
        if s.followers and P.state == "on" and P.prevFollowersThink then
            s.followers = false
            P.prevFollowersThink(now)
            local Fo = GSA1.Followers
            for _, F in ipairs(Fo and Fo.list or {}) do PM.RenderAt(F, s.alpha) end
        end
        PM.StepEnd(now)
    end
    return r
end

-- the step is over: the self-check line once a session (11): "advance one frame: <n> characters, 1 pair, alpha <a>, <k> one-shot sounds held"
function PM.StepEnd(now)
    local s = PM.step
    if not s or s.ended then return end
    s.ended = true
    PM.lastStep = s
    PM.step = nil
    PM.silentAt = (now or SysTime())
    if not next(PM.silentIds) then PM.SelfCheckStep(nil) end
end
-- the self-check line (11), once a session, after the silent switch went back: the module's own count of the one-shots it held (gsa1.SetSilent's answers), else the one-shot sound events the step
-- sent to Lua
function PM.SelfCheckStep(held)
    local s = PM.lastStep
    if PM.selfcheck.step or not s then return end
    PM.selfcheck.step = true
    local alive = gsa1 and gsa1.SetSilent ~= nil and not cv.step_sounds:GetBool()
    local k = held or (alive and s.sounds) or 0
    log("self-check: advance one frame: %d characters, %s, alpha %.2f, %d one-shot sounds held%s", s.n, s.pairs and (s.pairs == 1 and "1 pair" or (tostring(s.pairs) .. " pairs")) or "1 pair",
        s.alpha, k, alive and (held and " (the module's count)" or " (sound events of the step)") or (gsa1 and gsa1.SetSilent and " (stepped sounds play: gsa1_photo_step_sounds 1)"
        or " (this module has no silent switch: they play when photo mode ends)"))
end

-- the one-shot sounds of a stepped tick: counted as they reach Lua (the module keeps them out of the mixer while the switch is on)
P.menuPrevDispatch = P.menuPrevDispatch or GSA1.DispatchEvent
if P.menuPrevDispatch then
    GSA1.DispatchEvent = function(C, e, now)
        local s = PM.step
        if s and e and GSA1.EV and (e.type == GSA1.EV.SOUND or e.type == GSA1.EV.VOICE) then s.sounds = s.sounds + 1 end
        return P.menuPrevDispatch(C, e, now)
    end
end

-- TOUCHING NOTHING (4.13): a character you drive in photo mode sends nothing to Garry's Mod (single player with gsa1_photo_touch: it may) ---------------------------------------------------------------------------
function PM.TouchHeld()
    if P.state == "off" then return false end
    if cv.touch:GetBool() and singleplayer() then return false end
    return true
end
local I = GSA1.Interact
if I then
    if I.OnHit then
        P.menuPrevOnHit = P.menuPrevOnHit or I.OnHit
        I.OnHit = function(C, e)
            if PM.TouchHeld() then
                PM.stats.held_hits = (PM.stats.held_hits or 0) + 1
                return
            end
            return P.menuPrevOnHit(C, e)
        end
    end
    if I.ContactsThink then
        P.menuPrevContacts = P.menuPrevContacts or I.ContactsThink
        I.ContactsThink = function(C)
            if PM.TouchHeld() then
                -- (the contacts are read and dropped, so none is left over for after photo mode)
                if gsa1 and gsa1.Contacts and C and C.id then pcall(gsa1.Contacts, C.id, I.cbuf or {}) end
                I.prevRoll = nil
                PM.stats.held_contacts = (PM.stats.held_contacts or 0) + 1
                return
            end
            return P.menuPrevContacts(C)
        end
    end
    if I.OnLifted then
        P.menuPrevOnLifted = P.menuPrevOnLifted or I.OnLifted
        I.OnLifted = function(C, e)
            if PM.TouchHeld() then
                -- (the game's lift is let go at once, as cl_interact.lua does for an object it does not know)
                if gsa1 and gsa1.ObjRelease and e then pcall(gsa1.ObjRelease, e.ent) end
                PM.stats.held_lifts = (PM.stats.held_lifts or 0) + 1
                return
            end
            return P.menuPrevOnLifted(C, e)
        end
    end
end

-- MN10: what the menu's controller button would press in the game is held back from a character you drive in photo mode (the Controller page's map: cl_wheel.lua W.PadMapped)
function PM.MaskMenuButton(b)
    b = tonumber(b) or 0
    if P.state ~= "off" and cv.menu:GetBool() then
        local pb = cv.pad:GetInt()
        local W = GSA1.Wheel
        if pb > 0 and band(pad_raw(), pb) == pb and W and W.PadMapped then
            local bits = W.PadMapped(pb)
            if bits and bits ~= 0 then b = band(b, bnot(bits)) end
        end
    end
    return b
end
P.menuPrevFilterButtons = P.menuPrevFilterButtons or GSA1.FilterButtons
GSA1.FilterButtons = function(C, buttons)
    local b = P.menuPrevFilterButtons and P.menuPrevFilterButtons(C, buttons) or buttons
    if type(b) ~= "number" then b = buttons end
    -- driving yourself in photo mode: your keys and controller (the tick's own input is blocked while photo mode is on); below: the menu's button held back
    if PM.drivingYou and P.state == "on" and C ~= nil and C == GSA1.Char and PM.DriveButtons then b = PM.DriveButtons(C) end
    return PM.MaskMenuButton(b)
end

-- DRIVE YOURSELF (4.13): your world ticks with your keys and controller through the same input function as outside photo mode (GSA1.InputFromCmd, cl_character.lua), with an orbit camera on you whose
-- yaw is the stick's frame. Photo mode's hold lets your tick through (P.Release, cl_photo.lua); the input stays blocked for everything else (the Super and board keys, the interact key stay off: photo
-- mode's InputBlocked), and the menu hands your tick its input through the two seams the tick already has for this, GSA1.FilterStick and GSA1.FilterButtons. Touching nothing: the I.* wraps above.
-- A still pad while the menu is open; Stop driving: you go Live (stand, idle, play your list) and the free camera starts where the orbit camera was; leaving photo mode: you simply play on.
PM.keyIn = PM.keyIn or { sx = 0, sy = 0, buttons = 0 }
PM.orbit = PM.orbit or { yaw = 0, pitch = 15, dist = 150 }
function PM.DriveYourselfWhy()
    if not GSA1.Char then return "needs a character of yours" end
    if not (P.Release and GSA1.PhotoHolds and GSA1.InputFromCmd) then return "photo mode has no seam for it (GSA1.PhotoHolds, P.Release, GSA1.InputFromCmd)" end
    return nil
end
function PM.DriveYourself(on)
    local C = GSA1.Char
    if not on then
        if not PM.drivingYou then return false end
        PM.drivingYou = false
        PM.keyIn.sx, PM.keyIn.sy, PM.keyIn.buttons = 0, 0, 0
        -- (you stay Live: P.Release stays on until the cast holds you or photo mode ends; the free camera starts where the orbit camera was)
        local cam = P.cam
        if cam and PM.orbitEye and P.state == "on" then
            cam.pos:Set(PM.orbitEye)
            cam.ang.p, cam.ang.y, cam.ang.r = PM.orbit.pitch, PM.orbit.yaw, 0
        end
        log("you stopped driving yourself")
        return true
    end
    local why = PM.DriveYourselfWhy()
    if why then return false, why end
    if P.state ~= "on" then return false, "only in photo mode" end
    local Ca = cast()
    if Ca and Ca.driven and Ca.StopDriving then Ca.StopDriving("you drive yourself") end
    if Ca and Ca.freeMove == (Ca.you) and Ca.FreeMove then Ca.FreeMove(Ca.you, false) end
    local cam = P.cam
    local ang = cam and cam.ang
    PM.orbit.yaw, PM.orbit.pitch = ang and ang.y or (C.drawYaw or 0), math.Clamp(ang and ang.p or 15, -30, 60)
    PM.orbit.dist = (Ca and Ca.cv and Ca.cv.dist and Ca.cv.dist:GetFloat()) or 150
    P.Release(C, true, SysTime())
    PM.drivingYou = true
    log("you drive yourself in photo mode (untouchable; touching nothing%s)", (cv.touch:GetBool() and game.SinglePlayer()) and ": no, gsa1_photo_touch is on" or "")
    return true
end
function PM.StopDriving(why)
    if PM.drivingYou then return PM.DriveYourself(false) end
    local Ca = cast()
    if Ca and Ca.driven and Ca.StopDriving then return Ca.StopDriving(why) end
    return false
end
-- the user command's keys (photo mode's cmd_body hands the command to P.CastCmd before CreateMove clears it)
P.menuPrevCastCmd = P.menuPrevCastCmd or P.CastCmd
P.CastCmd = function(cmd)
    if P.menuPrevCastCmd then P.menuPrevCastCmd(cmd) end
    if PM.drivingYou and GSA1.InputFromCmd and cmd then
        if M.open then
            PM.keyIn.sx, PM.keyIn.sy, PM.keyIn.buttons = 0, 0, 0
        else
            GSA1.InputFromCmd(cmd, PM.keyIn)
        end
    end
end
local function driving_tick(C) return PM.drivingYou and P.state == "on" and C ~= nil and C == GSA1.Char end
-- the stick's frame: the orbit camera's yaw
P.menuPrevTickYaw = P.menuPrevTickYaw or GSA1.TickYaw
GSA1.TickYaw = function(C)
    if driving_tick(C) then return PM.orbit.yaw end
    return P.menuPrevTickYaw and P.menuPrevTickYaw(C) or nil
end
-- the stick: the controller while it is in use, else the keys (cl_character.lua's rule); still while the menu is open
P.menuPrevFilterStick = P.menuPrevFilterStick or GSA1.FilterStick
GSA1.FilterStick = function(C, sx, sy)
    if driving_tick(C) then
        if M.open then return 0, 0 end
        local psx, psy = nil, nil
        if GSA1.PadInput then psx, psy = GSA1.PadInput() end
        if psx then return psx, psy end
        return PM.keyIn.sx, PM.keyIn.sy
    end
    if P.menuPrevFilterStick then return P.menuPrevFilterStick(C, sx, sy) end
    return sx, sy
end
-- MN10: Dr. Eggman's and Tikal's debug button (feat/cl_playable.lua) while driven in photo mode: its key (gsa1_debug_key, H by default) still sends it; its controller button only when it is not the
-- photo menu's (the owner's is Y, which is the menu's in photo mode: photo 4.11.1's table)
function PM.DebugBits(kind)
    kind = tonumber(kind)
    if not ((kind == 1 or kind == 4) and gsa1 and gsa1.BUTTON_X) then return 0 end
    local on = GetConVar("gsa1_debug_button")
    if on and not on:GetBool() then return 0 end
    local ply = LocalPlayer()
    if IsValid(ply) and ply.IsTyping ~= nil and ply:IsTyping() == true then return 0 end
    local k = GetConVar("gsa1_debug_key")
    k = k and k:GetInt() or 0
    if k > 0 and PM.KeyDown and PM.KeyDown(k) then return gsa1.BUTTON_X end
    local pb = GetConVar("gsa1_debug_pad")
    pb = pb and pb:GetInt() or 0
    if pb > 0 and pb ~= cv.pad:GetInt() and band(pad_raw(), pb) == pb then return gsa1.BUTTON_X end
    return 0
end
-- the buttons, through the FilterButtons wrap above (MN10's mask added there): the keys' and the controller's, nothing while the menu is open
PM.DriveButtons = function(C)
    if M.open then return 0 end
    local b = PM.keyIn.buttons or 0
    if GSA1.PadInput then
        local psx, _, pb = GSA1.PadInput()
        if psx then b = bor(b, pb or 0) end
    end
    return bor(b, PM.DebugBits(C and C.kind))
end
-- the orbit camera on you: the mouse turns it, the wheel zooms 40-600 (the cast's own rule and distance), kept out of brushes
local cv_yaw2, cv_pitch2
P.menuPrevCastMouse = P.menuPrevCastMouse or P.CastMouse
P.CastMouse = function(cmd, x, y)
    if PM.drivingYou and not M.open then
        cv_yaw2, cv_pitch2 = cv_yaw2 or GetConVar("m_yaw"), cv_pitch2 or GetConVar("m_pitch")
        PM.orbit.yaw = PM.orbit.yaw - (tonumber(x) or 0) * (cv_yaw2 and cv_yaw2:GetFloat() or 0.022)
        PM.orbit.pitch = math.Clamp(PM.orbit.pitch + (tonumber(y) or 0) * (cv_pitch2 and cv_pitch2:GetFloat() or 0.022), -60, 80)
        if cmd then
            if cmd.SetMouseX then cmd:SetMouseX(0) end
            if cmd.SetMouseY then cmd:SetMouseY(0) end
        end
        return true
    end
    if P.menuPrevCastMouse then return P.menuPrevCastMouse(cmd, x, y) end
    return nil
end
local o_res2 = {}
P.menuPrevCastView = P.menuPrevCastView or P.CastView
P.CastView = function(cam, base)
    local C = GSA1.Char
    if PM.drivingYou and C and C.drawPos then
        local c = (C.info and C.info.center) or 20
        PM.orbitTarget = PM.orbitTarget or Vector()
        PM.orbitEye = PM.orbitEye or Vector()
        PM.orbitTarget:SetUnpacked(C.drawPos.x, C.drawPos.y, C.drawPos.z + c)
        local p, yw = math.rad(PM.orbit.pitch), math.rad(PM.orbit.yaw)
        local d = PM.orbit.dist
        local fx, fy, fz = math.cos(p) * math.cos(yw), math.cos(p) * math.sin(yw), -math.sin(p)
        PM.orbitEye:SetUnpacked(PM.orbitTarget.x - fx * d, PM.orbitTarget.y - fy * d, PM.orbitTarget.z - fz * d)
        if util and util.TraceHull then
            local r = util.TraceHull({ start = PM.orbitTarget, endpos = PM.orbitEye, mins = Vector(-5, -5, -5), maxs = Vector(5, 5, 5), mask = MASK_SOLID_BRUSHONLY or 16395, output = o_res2 }) or o_res2
            if r and r.Hit and r.HitPos and not r.StartSolid then PM.orbitEye:Set(r.HitPos) end
        end
        PM.orbitAng = PM.orbitAng or Angle()
        PM.orbitAng.p, PM.orbitAng.y, PM.orbitAng.r = PM.orbit.pitch, PM.orbit.yaw, 0
        return { origin = PM.orbitEye, angles = PM.orbitAng, fov = cam and cam.fov or 75, drawviewer = false }
    end
    if P.menuPrevCastView then return P.menuPrevCastView(cam, base) end
    return nil
end
-- the cast's seams for the photo menu: a still pad for the driven member while the menu is open (Ca.MenuOpen), and what the menu's button would press held back from it (Ca.FilterDrive, MN10)
local Ca0 = cast()
if Ca0 then
    Ca0.MenuOpen = function() return M.open == true end
    P.menuPrevFilterDrive = P.menuPrevFilterDrive or Ca0.FilterDrive
    Ca0.FilterDrive = function(m, buttons)
        local b = P.menuPrevFilterDrive and P.menuPrevFilterDrive(m, buttons) or buttons
        return bor(PM.MaskMenuButton(b), PM.DebugBits(m and m.kind))
    end
end

-- HIDE (4.16, MN13): drawing only; while photo mode is on a hidden id draws nothing, its game runs or holds as it was -------------------------------------------------------------------------------------------
P.menuPrevDraw = P.menuPrevDraw or GSA1.DrawCharacter
if P.menuPrevDraw then
    GSA1.DrawCharacter = function(C, pass, flags)
        if C and C.id and PM.hidden[C.id] and P.state ~= "off" then return end
        return P.menuPrevDraw(C, pass, flags)
    end
end
P.menuPrevDrawView = P.menuPrevDrawView or GSA1.DrawCharacterView
if P.menuPrevDrawView then
    GSA1.DrawCharacterView = function(C, view, ...)
        if C and C.id and PM.hidden[C.id] and P.state ~= "off" then return false, "hidden in the photo menu" end
        return P.menuPrevDrawView(C, view, ...)
    end
end
function PM.Hide(id, on)
    if not id then return end
    PM.hidden[id] = on and true or nil
end
function PM.IsHidden(id) return id ~= nil and PM.hidden[id] == true end

-- INPUT ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- the key the +reload bind names now (nil: none bound); its code for input.IsButtonDown
function PM.ReloadKey()
    local name = PM.ReloadKeyName(input and input.LookupBinding)
    if not name or not (input and input.GetKeyCode) then return nil, name end
    local ok, code = pcall(input.GetKeyCode, name)
    if ok and type(code) == "number" and code > 0 then return code, name end
    return nil, name
end
local function key_down(code)
    if not (code and code > 0 and input) then return false end
    if code >= M_LEFT and code <= (MOUSE_LAST or 113) then return input.IsMouseDown and input.IsMouseDown(code) or false end
    return (input.IsButtonDown and input.IsButtonDown(code)) or (input.IsKeyDown and input.IsKeyDown(code)) or false
end
PM.KeyDown = key_down
local function typing()
    local ply = LocalPlayer()
    return IsValid(ply) and ply.IsTyping ~= nil and ply:IsTyping() == true
end

-- the reload key, by its bind (photo mode's BindOverride chain, below) or, while the menu's cursor shows and no bind came, by the key itself (K11); one press acts once (latched until released)
PM.reloadLatch = false
local function reload_press(by_bind, now)
    if PM.reloadLatch then
        if by_bind then PM.stats.binds = PM.stats.binds + 1 end
        return true
    end
    PM.reloadLatch = true
    if by_bind then PM.stats.binds = PM.stats.binds + 1 else PM.stats.fallback = PM.stats.fallback + 1 end
    if M.open then
        PM.openBind = by_bind and "yes" or "no, fallback used"
        PM.Close(by_bind and "the reload key" or "the reload key (read as a key: no bind came with the cursor shown)", now)
    else
        PM.Open("+reload key", now)
    end
    return true
end

-- the GSA1.BindOverride chain: the reload bind by name (photo mode only, with a character of yours); while open, the keys the menu reads and the wheel; the menu's own key's bind
P.menuPrevBindOverride = P.menuPrevBindOverride or GSA1.BindOverride
GSA1.BindOverride = function(ply, bind, pressed, code)
    local ok = PM.Allowed()
    if ok then
        if bind == "+reload" and cv.reload:GetBool() then
            if pressed then reload_press(true, SysTime()) end
            PM.stats.swallowed = PM.stats.swallowed + 1
            return true
        end
        local own = cv.key:GetInt()
        if own > 0 and code ~= nil and code == own then return true end
        if M.open then
            if bind == "invprev" or bind == "invnext" then
                if pressed then PM.Wheel(bind == "invprev" and 1 or -1) end
                return true
            end
            if (code ~= nil and PM.MENU_KEYS[code]) or PM.MENU_BINDS[bind] then
                PM.stats.swallowed = PM.stats.swallowed + 1
                return true
            end
        end
    end
    return P.menuPrevBindOverride(ply, bind, pressed, code)
end

-- the pad's and the keyboard's edges, once a frame; held directions repeat (PM.Repeat)
local was = {}
local function edge(name, down)
    local w = was[name]
    was[name] = down and true or false
    return down and not w
end
PM.Edge = edge

local function act_choose(how, now)
    local ctx = PM.Ctx(now)
    local l = PM.Current(M)
    local r, why = PM.Choose(M, ctx, how)
    if not r and why and l then PM.note, PM.noteUntil = why, now + 2 end
    if not M.open then PM.Close(l and ("the line " .. tostring(l.label)) or "a line", now) end
end

-- the menu's own input while it is open: pad, keyboard (not while typing in the chat); the mouse comes through the panel (PM.Mouse, PM.Wheel)
local function nav(now)
    local raw = pad_raw()
    local p = GSA1.pad
    local sx, sy = 0, 0
    if p and p.connected then sx, sy = tonumber(p.sx) or 0, tonumber(p.sy) or 0 end
    local kb = not typing()
    local function k(c) return kb and key_down(c) end
    local up = band(raw, PAD.UP) ~= 0 or sy >= 0.5 or k(K_UP) or k(K_W)
    local down = band(raw, PAD.DOWN) ~= 0 or sy <= -0.5 or k(K_DOWN) or k(K_S)
    local left = band(raw, PAD.LEFT) ~= 0 or sx <= -0.5 or k(K_LEFT) or k(K_A)
    local right = band(raw, PAD.RIGHT) ~= 0 or sx >= 0.5 or k(K_RIGHT) or k(K_D)
    local ctx
    local function c() ctx = ctx or PM.Ctx(now) return ctx end
    for _ = 1, PM.Repeat(PM.Rep(M, "up"), up and not down, now) do PM.Move(M, -1) end
    for _ = 1, PM.Repeat(PM.Rep(M, "down"), down and not up, now) do PM.Move(M, 1) end
    for _ = 1, PM.Repeat(PM.Rep(M, "left"), left and not right, now) do PM.Change(M, c(), -1) end
    for _ = 1, PM.Repeat(PM.Rep(M, "right"), right and not left, now) do PM.Change(M, c(), 1) end
    -- A, Enter, Space: once, or held on a line that repeats (Advance one frame: after 0.4 s at gsa1_photo_step_repeat a second)
    local a = band(raw, PAD.A) ~= 0 or k(K_ENTER) or k(K_PADENTER) or k(K_SPACE)
    local l = PM.Current(M)
    local a_edge = edge("a", a)
    if l and l.hold and not l.why then
        local n = PM.Repeat(PM.Rep(M, "a"), a, now, PM.HOLD_FIRST, 1 / math.max(1, cv.step_repeat:GetFloat()))
        for _ = 1, min(n, 4) do act_choose("hold", now) end
    else
        PM.Repeat(PM.Rep(M, "a"), false, now)
        if a_edge then act_choose(band(raw, PAD.A) ~= 0 and "pad" or "key", now) end
    end
    if not M.open then return end
    if edge("b", band(raw, PAD.B) ~= 0 or k(K_BACK)) then
        if PM.Back(M, now) == "closed" then PM.Close("back", now) return end
        PM.Refresh(M, PM.Ctx(now))
    end
    if edge("x", band(raw, PAD.X) ~= 0 or k(K_DEL)) then
        local r, err = PM.Second(M, PM.Ctx(now), now)
        if not r and err then PM.note, PM.noteUntil = tostring(err), now + 2 end
    end
    local lb, rb = edge("lb", band(raw, PAD.LB) ~= 0 or k(K_LBR)), edge("rb", band(raw, PAD.RB) ~= 0 or k(K_RBR))
    if lb or rb then
        PM.SyncChosen()
        PM.ChooseCharacter(M, PM.Who(), lb and -1 or 1)
        PM.SetChosen(M, M.chosen)
        PM.Refresh(M, PM.Ctx(now))
    end
    if edge("lt", band(raw, PAD.LT) ~= 0 or k(K_PGUP)) then PM.PageMove(M, -1) end
    if edge("rt", band(raw, PAD.RT) ~= 0 or k(K_PGDN)) then PM.PageMove(M, 1) end
    if edge("home", k(K_HOME)) then PM.Home(M, false) end
    if edge("end", k(K_END)) then PM.Home(M, true) end
    if edge("start", band(raw, PAD.START) ~= 0) then
        PM.escapeGuard = now + 0.25        -- (Start reaches the engine as Escape too: that Escape closes nothing more, RP.4)
        PM.Close("Start", now)
        return
    end
    -- the right mouse: held, the cursor hides and the mouse looks around (the free camera turns); a short click goes back
    local rmb = key_down(M_RIGHT)
    if rmb and not PM.rmb then
        PM.rmb = { t0 = now }
    elseif rmb and PM.rmb and not PM.looking and now - PM.rmb.t0 >= 0.25 then
        PM.looking = true
        cursor(false)
    elseif not rmb and PM.rmb then
        local short = now - PM.rmb.t0 < 0.25 and not PM.looking
        PM.rmb = nil
        if PM.looking then
            PM.looking = false
            cursor(true)
        end
        if short then
            if PM.Back(M, now) == "closed" then PM.Close("right click", now) return end
            PM.Refresh(M, PM.Ctx(now))
        end
    end
    PM.Refresh(M, PM.Ctx(now))
end

-- once a frame, right after photo mode's own think and before the character's tick (GSA1.PhotoThink is called first in cl_character.lua's Think)
function PM.Think(now)
    if PM.silentFrame and FrameNumber() > PM.silentFrame then
        PM.silentFrame = nil
        local held = silent_off()
        PM.SelfCheckStep(held)
    end
    if PM.silentAt then
        PM.silentFrame, PM.silentAt = FrameNumber(), nil
    end
    -- a step whose tick never came (no character tick this frame): ended after three frames
    if PM.step and PM.step.frame and FrameNumber() > PM.step.frame + 3 then PM.StepEnd(now) end
    local ok = PM.Allowed()
    if not ok then
        if M.open then PM.Close(P.state == "on" and "the photo menu is off" or "photo mode ended", now) end
        if P.state == "off" and next(PM.hidden) then PM.hidden = {} end
        if next(was) then was = {} end          -- (no table a frame while photo mode is off: P19, nothing of its own)
        PM.padWas, PM.keyWas, PM.reloadLatch = false, false, false
        if PM.cursorOn then cursor(false) end
        if PM.timer then PM.TimerThink(now) end
        return
    end
    -- the controller's button (raw, whatever the Controller page gives it to do) and the menu's own key: open / close on the edge
    local pb = cv.pad:GetInt()
    local pdown = pb > 0 and band(pad_raw(), pb) == pb
    if pdown and not PM.padWas then
        PM.Toggle(pb == PAD.Y and "pad Y" or "the menu's controller button", now)
        if M.open then edge("a", true) edge("b", true) end      -- (what is held now acts only after it is let go)
    end
    PM.padWas = pdown
    local own = cv.key:GetInt()
    local kdown = own > 0 and not typing() and key_down(own)
    if kdown and not PM.keyWas then PM.Toggle("own key", now) end
    PM.keyWas = kdown
    -- the reload key read as a key, only while the menu's cursor shows (no bind may come then: K11); the latch keeps one press one action
    local rcode = cv.reload:GetBool() and PM.ReloadKey() or nil
    local rdown = rcode ~= nil and not typing() and key_down(rcode)
    if not rdown then PM.reloadLatch = false
    elseif M.open and PM.cursorOn and not PM.reloadLatch then reload_press(false, now) end
    if M.open then nav(now) end
    if not M.open and PM.cursorOn then cursor(false) end
    PM.TimerThink(now)
end
P.menuPrevPhotoThink = P.menuPrevPhotoThink or GSA1.PhotoThink
GSA1.PhotoThink = function(now)
    local r = P.menuPrevPhotoThink(now)
    if not PM.broken then
        local ok, err = pcall(PM.Think, now)
        if not ok then
            PM.broken = true
            pcall(PM.Close, "an error", now)
            if PM.cursorOn then pcall(cursor, false) end
            log("error: %s; the photo menu is off until the next map", tostring(err))
            ErrorNoHalt("[G-SA1] photo menu: " .. tostring(err) .. "\n")
        end
    end
    return r
end

-- Escape with the menu open closes only the menu (cl_photo.lua's OnPauseMenuShow asks first); the Escape Start makes is swallowed too. True: Escape was the menu's
function GSA1.PhotoMenuEscape()
    local now = SysTime()
    if M.open then
        PM.Close("Escape", now)
        PM.escapeGuard = now + 0.25
        return true
    end
    if PM.escapeGuard and now < PM.escapeGuard then return true end
    return false
end

-- THE MOUSE (the panel's; only while the cursor shows): a line under the pointer is chosen and done; its value's arrows change it; the wheel scrolls
PM.rects = PM.rects or { lines = {}, arrows = {} }
function PM.HitLine(mx, my)
    for k, r in pairs(PM.rects.lines) do
        if my >= r[1] and my <= r[2] and mx <= r[3] then return k end
    end
    return nil
end
function PM.Mouse(code, pressed, mx, my)
    if not M.open then return end
    local now = SysTime()
    if code == M_LEFT and pressed then
        for _, a in ipairs(PM.rects.arrows) do
            if mx >= a[1] and mx <= a[3] and my >= a[2] and my <= a[4] then
                PM.Point(M, a.k)
                PM.Change(M, PM.Ctx(now), a.dir)
                return
            end
        end
        local k = PM.HitLine(mx, my)
        if k and PM.Point(M, k) then act_choose("click", now) end
    end
    -- (the right mouse is read by PM.Think's poll: a click goes back, held it looks)
end
function PM.Wheel(delta)
    if not M.open then return end
    PM.Move(M, (tonumber(delta) or 0) > 0 and -1 or 1)
end
-- the pointer over a line picks it (no action)
function PM.Hover(mx, my)
    local k = PM.HitLine(mx, my)
    if k then PM.Point(M, k) end
end

-- THE PAGES (4.11.4; posing mode is beta 3's page, from its own file) -----------------------------------------------------------------------------------------------------------------------------------------------
local fixed = PM.Fixed
local function L(id, label, t)
    t = t or {}
    t.id, t.label = id, label
    if not t.live then fixed(label) end
    return t
end
PM.Line = L
local function note(w)
    if w then PM.note, PM.noteUntil = tostring(w), SysTime() + 3 end
end
PM.Note = note
-- why the cast cannot be used now (nil: it can); name: a function of GSA1.Cast the line needs
local function need_cast(name)
    local Ca = cast()
    if not Ca then return "the cast is not loaded" end
    if Ca.WhyNot then
        local w = Ca.WhyNot()
        if w then return w end
    end
    if name and type(Ca[name]) ~= "function" then return "the cast has no " .. name end
    return nil
end
PM.NeedCast = need_cast
local function chosen_of(ctx) return ctx and ctx.chosen or nil end
-- the cast's record of a list entry: a member, or the cast's "you" (Ca.you); nil for a follower
local function cast_rec(w)
    if not w then return nil end
    if w.member then return w.member end
    local Ca = cast()
    if w.you and Ca then return Ca.you end
    return nil
end
PM.CastRec = cast_rec
local function cv_toggle(id, label, name)
    local c = GetConVar(name)
    return L(id, label, { live = true, value = function() local x = GetConVar(name) return x and (x:GetBool() and "on" or "off") or "?" end,
                          why = not c and ("no setting " .. name) or nil,
                          act = function() local x = GetConVar(name) if x then RunConsoleCommand(name, x:GetBool() and "0" or "1") end end,
                          change = function(_, _, d) RunConsoleCommand(name, d > 0 and "1" or "0") end })
end
local function cv_number(id, label, name, step, lo, hi, fmt)
    local c = GetConVar(name)
    return L(id, label, { live = true, value = function() local x = GetConVar(name) return x and string.format(fmt or "%g", x:GetFloat()) or "?" end,
                          why = not c and ("no setting " .. name) or nil,
                          change = function(_, _, d)
                              local x = GetConVar(name)
                              if x then RunConsoleCommand(name, tostring(math.Clamp(x:GetFloat() + d * step, lo, hi))) end
                          end })
end
PM.CvToggle, PM.CvNumber = cv_toggle, cv_number

-- the root's own lines: Advance one frame (first) and Leave photo mode (last)
PM.AddRootLine(10, "advance", function()
    local why
    if not GSA1.Char then why = "needs a character of yours" end
    return L("advance", "Advance one frame", { hold = true, why = why,
        value = function() return string.format("%s, %d so far", PM.StepWord(cv.step:GetInt(), GSA1.cv.interp:GetBool()), M.steps or 0) end,
        act = function(_, c2)
            local r, w = PM.Advance(c2 and c2.now or SysTime())
            if not r then note(w) end
        end })
end)
PM.AddRootLine(1000, "leave", function()
    return L("leave", "Leave photo mode", { close = true, act = function() P.Request("the photo menu") end })
end)

-- SPAWN A CHARACTER OR A PERSON (4.3): the cast's picker (Ca.Entries: Characters, Super Sonic, Skins, the "?" only once unlocked); the new one stands where the camera looks and becomes the chosen one.
-- Your followers: "Cast this follower". People: beta 4's page (P3)
PM.AddPage(20, "spawn", "Spawn a character or a person", function(_, ctx)
    local Ca = cast()
    local why = need_cast("Make")
    local out = {}
    local entries = (not why and Ca.Entries) and Ca.Entries() or {}
    for i, e in ipairs(entries) do
        out[#out + 1] = L("pick" .. i, tostring(e.title or e.name or "?"), { live = true, value = e.group,
            act = function(Mm)
                local m, w = Ca.Make(e, { why = "spawned from the photo menu" })
                if type(m) == "table" then PM.SetChosen(Mm, "s" .. tostring(m.slot)) else note(w) end
            end })
    end
    if #out == 0 then out[1] = L("pick_none", "Characters", { why = why or "nothing to add" }) end
    local Fo = GSA1.Followers
    for _, F in ipairs(Fo and Fo.list or {}) do
        out[#out + 1] = L("castf" .. tostring(F.id), "Cast this follower: " .. tostring(F.title or "?"), { live = true, why = need_cast("CastFollower"),
            act = function(Mm)
                local ok, m = Ca.CastFollower(F)
                if ok and type(m) == "table" then PM.SetChosen(Mm, "s" .. tostring(m.slot)) else note(m) end
            end })
    end
    local most = Ca and Ca.cv and Ca.cv.max and Ca.cv.max:GetInt() or 8
    out.value = string.format("%d in the shot (most %d)", #(ctx and ctx.who or {}), most)
    return out
end)

-- EVERYONE IN THE SHOT (the owner's list): you, each follower, each cast member by its number; A chooses, X twice removes (never you; a member cast from a follower follows again); then, for the
-- chosen one, the 14.1bm lines: hide or show (MN13), every follower hidden or shown, duplicate with its pose (MN14), its skin (MN18)
local function skin_entries(m)
    local Ca = cast()
    local out = {}
    if not (Ca and Ca.Entries and m) then return out end
    for _, e in ipairs(Ca.Entries()) do
        if e.kind == m.kind and not e.super and (e.group == "Characters" or e.group == "Skins") then out[#out + 1] = e end
    end
    return out
end
PM.SkinEntries = skin_entries
function PM.SwapSkin(m, dir)
    local Ca = cast()
    if not (Ca and m and m.entry and Ca.Make) then return nil, "only a cast member" end
    local list = skin_entries(m)
    if #list < 2 then return nil, "no other skin for this character" end
    local at = 1
    for i, e in ipairs(list) do if e.name == m.entry.name then at = i end end
    local e = list[(at - 1 + (dir or 1)) % #list + 1]
    -- the cast's own re-make with the skin: the new entry at its place, its number, list, face and look kept; its list sent again when it played (as Ca.Remake)
    local slot, pos, yaw, playing = m.slot, Vector(m.drawPos), m.drawYaw, m.playing
    local state = m.castState
    local opts = { slot = slot, pos = pos, yaw = yaw, list = m.list, face = m.face, look = m.look, keepWhileDriven = m.keepWhileDriven, remake = true, why = "its skin changed in the photo menu" }
    Ca.Remove(m, "its skin changed")
    local n, w = Ca.Make(e, opts)
    if not n then return nil, w end
    if state == "held" or state == "live" then n.castState = state end
    if playing and Ca.SendList then Ca.SendList(n) end
    return n
end
function PM.Duplicate(w)
    local Ca = cast()
    if not (Ca and Ca.Make and w) then return nil, "the cast is not loaded" end
    local entry = w.member and w.member.entry
    if not entry and Ca.EntryByName then
        local c = w.char
        entry = Ca.EntryByName(c and (c.def and c.def.name or c.name), false)
    end
    if not entry then return nil, tostring(w.name) .. " cannot be in the cast" end
    local src = w.char
    local list = {}
    local rec = cast_rec(w)
    for i, s in ipairs(rec and rec.list or {}) do list[i] = Ca.CopyStep and Ca.CopyStep(s) or s end
    local pos = src and src.drawPos and Vector(src.drawPos.x, src.drawPos.y, src.drawPos.z) or nil
    if pos then
        local y = math.rad((src.drawYaw or 0) + 90)
        pos.x, pos.y = pos.x + math.cos(y) * 40, pos.y + math.sin(y) * 40          -- (beside it, 40 units to its left)
    end
    local m, why = Ca.Make(entry, { pos = pos, yaw = src and src.drawYaw, list = list, why = "duplicated in the photo menu" })
    if not m then return nil, why end
    -- with its pose: the list held at its first step's start (a made pose is a held step: photo 4.14.6), sent at once
    if #list > 0 and Ca.SendList then Ca.SendList(m) end
    return m
end
PM.AddPage(30, "everyone", "Everyone in the shot", function(_, ctx)
    local Ca = cast()
    local out = {}
    local who = ctx and ctx.who or PM.Who()
    for _, w in ipairs(who) do
        local label = w.you and ("You: " .. tostring(w.name)) or (w.num and (tostring(w.num) .. " " .. tostring(w.name)) or tostring(w.name))
        local second, second_label
        if w.member and Ca then
            if w.member.fromFollower and Ca.FollowAgain then
                second, second_label = function() local ok, e = Ca.FollowAgain(w.member) if not ok then note(e) end end, "follow again"
            else
                second, second_label = function() Ca.Remove(w.member, "removed in the photo menu") end, "remove"
            end
        end
        out[#out + 1] = L("who_" .. w.key, label, { live = true,
            value = function() return tostring(w.state or "") .. (PM.IsHidden(w.id) and ", hidden" or "") end,
            act = function(M2) PM.SetChosen(M2, w.key) end, second = second, second_label = second_label })
    end
    local c = chosen_of(ctx)
    if c then
        out[#out + 1] = L("hide", "Hide or show the chosen one", { value = function() return PM.IsHidden(c.id) and "hidden" or "shown" end,
            act = function() PM.Hide(c.id, not PM.IsHidden(c.id)) end })
        local Fo = GSA1.Followers
        out[#out + 1] = L("hide_followers", "Hide or show every follower", { why = not (Fo and Fo.list[1]) and "no followers" or nil, act = function()
            local any = false
            for _, F in ipairs(Fo.list) do if not PM.IsHidden(F.id) then any = true end end
            for _, F in ipairs(Fo.list) do PM.Hide(F.id, any) end
        end })
        out[#out + 1] = L("duplicate", "Duplicate the chosen one", { why = need_cast("Make"), act = function(M2)
            local m, w = PM.Duplicate(c)
            if m then PM.SetChosen(M2, "s" .. tostring(m.slot)) else note(w) end
        end })
        local sw
        if c.you then sw = "change yourself on Character Select" elseif c.follower then sw = "cast this follower first (the Spawn page)" else sw = need_cast("Make") end
        out[#out + 1] = L("skin", "Skin of the chosen one", { why = sw, value = function() return tostring(c.member and c.member.title or c.name) end,
            change = function(M2, _, d) local n, w = PM.SwapSkin(c.member, d) if n then PM.SetChosen(M2, "s" .. tostring(n.slot)) else note(w) end end,
            act = function(M2) local n, w = PM.SwapSkin(c.member, 1) if n then PM.SetChosen(M2, "s" .. tostring(n.slot)) else note(w) end end })
    end
    out.value = string.format("%d", #who)
    return out
end)

-- CONTROL (4.13): any character, yours too; one at a time
PM.AddPage(40, "control", "Control", function(_, ctx)
    local Ca = cast()
    local c = chosen_of(ctx)
    local d = ctx and ctx.driving
    local why = need_cast("Drive")
    local dwhy = why
    if not dwhy and c then
        if c.follower then dwhy = "cast this follower first (the Spawn page)" elseif not c.member and not c.you then dwhy = "nobody chosen" end
    end
    local out = {
        L("drive", "Drive the chosen one", { why = dwhy, value = c and c.name or nil, close = true, act = function()
            if c.you then
                local ok, w = PM.DriveYourself(true)
                if not ok then note(w) end
            else
                PM.DriveYourself(false)
                local ok, w = Ca.Drive(c.member)
                if not ok then note(w) end
            end
        end }),
        L("drive_you", "Drive yourself", { why = PM.DriveYourselfWhy(), close = true, act = function() local ok, w = PM.DriveYourself(true) if not ok then note(w) end end }),
        L("stop", "Stop driving", { why = (d == nil) and "you drive nobody" or nil, act = function() PM.StopDriving("the photo menu") end }),
        L("keep", "Keep playing its animation while I drive", { why = (not (c and c.member)) and "only a cast member" or why,
            value = function() return (c and c.member and c.member.keepWhileDriven) and "on" or "off" end,
            act = function() if c and c.member then c.member.keepWhileDriven = not c.member.keepWhileDriven end end }),
    }
    out.value = d == "you" and "you drive yourself" or (type(d) == "table" and ("you drive " .. tostring(d.title or d.name or "?"))) or "nobody"
    return out
end)

-- POSE (4.7): the chosen one's Animation Player: its list, "Add a step" from the four sources (Ca.Sources: gameplay, cutscene, files, wheel slots), play, everyone, clear, the cast panel for the mouse.
-- Every name here is live text (MN9): motion names, files and cutscene numbers never become pictures, and no line of a cutscene is ever drawn or logged by the menu
local function steps_page(id, title, src_name)
    PM.AddSubPage(id, title, function(_, ctx)
        local Ca = cast()
        local c = chosen_of(ctx)
        local rec = cast_rec(c)
        local why = need_cast("AddStep") or (not rec and "a follower: cast it first") or nil
        if why then return { L(id .. "_none", title, { why = why }) } end
        local S = Ca.Sources and Ca.Sources(rec) or {}
        local out = {}
        local list = S[src_name] or {}
        if src_name == "cutscene" then
            for _, g in ipairs(list) do
                for _, s in ipairs(g.steps or {}) do
                    out[#out + 1] = L(id .. "_" .. #out, string.format("Cutscene %d: %s", tonumber(g.event) or 0, tostring(s.title)), { live = true, value = string.format("%d frames", tonumber(s.frames) or 0),
                        act = function() local ok, w = Ca.AddStep(rec, Ca.CopyStep(s)) if not ok then note(w) else note("added: step " .. #rec.list) end end })
                end
            end
        else
            for _, s in ipairs(list) do
                out[#out + 1] = L(id .. "_" .. #out, tostring(s.title), { live = true, value = s.frames and string.format("%d frames", tonumber(s.frames) or 0) or nil,
                    act = function() local ok, w = Ca.AddStep(rec, Ca.CopyStep(s)) if not ok then note(w) else note("added: step " .. #rec.list) end end })
            end
        end
        if #out == 0 then out[1] = L(id .. "_empty", title, { why = "none for this character" }) end
        return out
    end)
end
steps_page("pose_gameplay", "Gameplay", "gameplay")
steps_page("pose_cutscene", "Cutscene", "cutscene")
steps_page("pose_files", "Animation files", "files")
steps_page("pose_wheel", "Wheel slots", "wheel")
PM.AddPage(50, "pose", "Pose", function(_, ctx)
    local Ca = cast()
    local c = chosen_of(ctx)
    local rec = cast_rec(c)
    local why = need_cast("SetList") or (not rec and (c and c.follower and "a follower: cast it first (the Spawn page)" or "nobody chosen")) or nil
    if why then return { L("pose_none", "The Animation Player", { why = why }) } end
    local out = {}
    for i, s in ipairs(rec.list or {}) do
        out[#out + 1] = L("step" .. i, string.format("%d. %s", i, tostring(s.title or s.src)), { live = true,
            value = function() return string.format("%s, speed %.2f", tostring(s.play or "once"), tonumber(s.speed) or 1) end,
            change = function(_, _, d) s.speed = math.Clamp((tonumber(s.speed) or 1) + 0.25 * d, 0.25, 4) end,
            act = function() s.play = (s.play == "once" and "hold") or (s.play == "hold" and (i == #rec.list and "loop" or "once")) or "once" end,
            second = function() table.remove(rec.list, i) end, second_label = "remove the step" })
    end
    out[#out + 1] = L("add_gameplay", "Add a step: gameplay", { page = "pose_gameplay" })
    out[#out + 1] = L("add_cutscene", "Add a step: cutscene", { page = "pose_cutscene" })
    out[#out + 1] = L("add_files", "Add a step: animation files", { page = "pose_files" })
    out[#out + 1] = L("add_wheel", "Add a step: wheel slots", { page = "pose_wheel" })
    out[#out + 1] = L("loop_all", "Loop the whole list", { value = function() return rec.loopAll and "on" or "off" end, act = function() rec.loopAll = not rec.loopAll end })
    out[#out + 1] = L("play_it", "Play", { why = (#(rec.list or {}) == 0) and "the list is empty" or nil, act = function() local ok, w = Ca.Play(rec) if not ok then note(w) end end })
    out[#out + 1] = L("play_every", "Play everyone", { act = function() Ca.PlayAll() end })
    out[#out + 1] = L("clear_list", "Clear the list", { act = function() Ca.SetList(rec, {}) end })
    out[#out + 1] = L("more", "More...", { close = true, why = not (Ca.Panel and Ca.Panel.Open) and "the cast panel is not loaded" or nil, act = function() Ca.Panel.Open() end })
    out.value = string.format("%d steps", #(rec.list or {}))
    return out
end)

-- FREE MOVE (4.5): the cast's drawing transform; Drop to the floor (MN15): a trace down from its drawn place, then the cast's Place here
function PM.FloorUnder(pos)
    if not (pos and util and util.TraceLine) then return nil, "no place" end
    local tr = util.TraceLine({ start = Vector(pos.x, pos.y, pos.z + 8), endpos = Vector(pos.x, pos.y, pos.z - 4096), mask = MASK_SOLID or 33570827 })
    if tr and tr.Hit and tr.HitPos then return tr.HitPos end
    return nil, "no floor under it within 4096 units"
end
function PM.DropToFloor(m)
    local Ca = cast()
    if not (Ca and m and m.drawPos and Ca.Remake) then return nil, "only a cast member" end
    local xf = m.xform
    local p = Vector(m.drawPos.x + (xf and xf.x or 0), m.drawPos.y + (xf and xf.y or 0), m.drawPos.z + (xf and xf.z or 0))
    local hit, w = PM.FloorUnder(p)
    if not hit then return nil, w end
    return Ca.Remake(m, Vector(hit.x, hit.y, hit.z + 1), (m.drawYaw or 0) + (xf and xf.yaw or 0), "dropped to the floor")
end
PM.AddPage(60, "freemove", "Free Move", function(_, ctx)
    local Ca = cast()
    local c = chosen_of(ctx)
    local rec = cast_rec(c)
    local why = need_cast("FreeMove") or (not rec and "Free Move moves you or a cast member") or nil
    local member = c and c.member
    local onlym = why or (not member and "your character stands on its game") or nil
    local out = {
        L("fm_on", "Free Move on or off", { why = why, value = function() return (Ca and Ca.freeMove == rec) and "on" or "off" end, close = true,
            act = function() local on = not (Ca.freeMove == rec) local ok, w = Ca.FreeMove(rec, on) if not ok then note(w) end end }),
        L("fm_back", "Put it back on its game", { why = why, act = function() Ca.PutBack(rec) end }),
        L("fm_place", "Place here", { why = onlym, act = function() local n, w = Ca.PlaceHere(member) if not n then note(w) end end }),
        L("fm_warp", "Warp to camera", { why = onlym, act = function() local n, w = Ca.WarpToCamera(member) if not n then note(w) end end }),
        L("fm_remember", "Remember", { why = why, act = function() Ca.Remember(rec) end }),
        L("fm_recall", "Recall", { why = onlym, act = function() local n, w = Ca.Recall(member) if not n then note(w) end end }),
        L("fm_scale", "Scale", { why = why, value = function() return string.format("%.2f", rec and rec.xform and rec.xform.scale or 1) end,
            change = function(_, _, d) Ca.SetScale(rec, math.Clamp((rec.xform and rec.xform.scale or 1) * (d > 0 and 1.1 or 1 / 1.1), 0.25, 4)) end }),
        L("fm_drop", "Drop to the floor", { why = onlym, act = function() local n, w = PM.DropToFloor(member) if not n then note(w) end end }),
    }
    return out
end)

-- FACE AND HEAD (4.6), with "look at the camera" (MN12): a member through the cast's own look; you through the game's look task with a wish the menu sends again after the look feature's own
function PM.CameraEye()
    local cam = P.cam
    if cam and cam.started and cam.pos then return cam.pos end
    local v = GSA1.view
    return v and v.origin or nil
end
PM.lookWish = PM.lookWish or {}
function PM.LookAtCamera(w, on)
    if not w then return nil, "nobody" end
    local Ca = cast()
    if tonumber(w.kind) == 6 then return nil, "E-102 has no head look in the game" end
    if w.member and Ca and Ca.SetLook then return Ca.SetLook(w.member, { how = on and "camera" or "off" }) end
    if not (gsa1 and gsa1.Look and w.id) then return nil, "no head look in this module" end
    if on then
        local eye = PM.CameraEye()
        if not eye then return nil, "no camera" end
        PM.lookWish[w.id] = true
        return gsa1.Look(w.id, gsa1.LOOK_POINT or 1, eye.x, eye.y, eye.z)
    end
    PM.lookWish[w.id] = nil
    local Lk = GSA1.Look
    local l = Lk and Lk.byId and Lk.byId[w.id]
    if l then l.sk = nil end            -- (the look feature sends its own choice again at its next send)
    return gsa1.Look(w.id, gsa1.LOOK_OFF or 0)
end
hook.Add("GSA1PostTick", "gsa1_photomenu_look", function(C)
    if P.state == "off" or not C or not PM.lookWish[C.id] then return end
    local eye = PM.CameraEye()
    if eye and gsa1 and gsa1.Look then gsa1.Look(C.id, gsa1.LOOK_POINT or 1, eye.x, eye.y, eye.z) end
end)
hook.Add("GSA1PhotoEnding", "gsa1_photomenu", function()
    local Lk = GSA1.Look
    for id in pairs(PM.lookWish) do
        local l = Lk and Lk.byId and Lk.byId[id]
        if l then l.sk = nil end
    end
    PM.lookWish = {}
    PM.DriveYourself(false)
end)
PM.FACE_WORDS = { game = "the game's", event = "cutscene head" }
PM.AddPage(70, "face", "Face and head", function(_, ctx)
    local Ca = cast()
    local c = chosen_of(ctx)
    local rec = cast_rec(c)
    local out = {}
    local faceless = Ca and Ca.FACELESS and c and Ca.FACELESS[tonumber(c.kind) or -1] or nil
    local fwhy = need_cast("SetFace") or (not rec and "a follower: cast it first") or faceless
    out[#out + 1] = L("face_game", "Face: the game's", { why = fwhy and not (rec and not need_cast("SetFace") and faceless) and fwhy or nil,
        act = function() Ca.SetFace(rec, { how = "game" }) Ca.ShowFace(rec) end })
    out[#out + 1] = L("face_event", "Face: cutscene head", { why = fwhy, act = function() local ok, w = Ca.SetFace(rec, { how = "event" }) if ok then Ca.ShowFace(rec) else note(w) end end })
    local F = GSA1.Faces
    local lib = (not fwhy and F and F.Library) and F.Library() or {}
    for i, a in ipairs(lib) do
        if i > 64 then break end
        out[#out + 1] = L("face_a" .. i, "Face: " .. tostring(a.name), { live = true, act = function() local ok, w = Ca.SetFace(rec, { how = "anim", name = a.name }) if ok then Ca.ShowFace(rec) else note(w) end end })
    end
    local nolook = c and tonumber(c.kind) == 6 and "E-102 has no head look in the game" or nil
    out[#out + 1] = L("look_cam", "Look at the camera", { why = nolook or (not c and "nobody chosen") or nil, value = "shows when it moves or steps",
        act = function() local ok, w = PM.LookAtCamera(c, true) if not ok then note(w) end end })
    out[#out + 1] = L("look_all", "Everyone looks at the camera", { act = function() for _, w in ipairs(ctx and ctx.who or PM.Who()) do PM.LookAtCamera(w, true) end end })
    out[#out + 1] = L("look_off", "Stop looking at the camera", { act = function() for _, w in ipairs(ctx and ctx.who or PM.Who()) do PM.LookAtCamera(w, false) end end })
    return out
end)

-- CAMERA: R's old reset; field of view and tilt (MN11); speed; the free camera again; the self-timer (MN16); the guides (MN17)
function PM.ResetCamera()
    local cam = P.cam
    if not cam then return false end
    cam.fov, cam.ang.r = cam.fov0, 0
    return true
end
PM.AddPage(80, "camera", "Camera", function()
    local cam = P.cam
    local Ca = cast()
    return {
        L("cam_reset", "Reset zoom and tilt", { act = function() PM.ResetCamera() end }),
        L("cam_fov", "Field of view", { value = function() return string.format("%.0f degrees", cam.fov or 0) end,
            change = function(_, _, d) cam.fov = math.Clamp((cam.fov or 75) + 5 * d, 5, 150) end }),
        L("cam_roll", "Tilt", { value = function() return string.format("%.0f degrees", cam.ang and cam.ang.r or 0) end,
            change = function(_, _, d) cam.ang.r = math.Clamp((cam.ang.r or 0) + 5 * d, -90, 90) end }),
        cv_number("cam_speed", "Camera speed", "gsa1_photo_speed", 20, 20, 2000, "%.0f units a second"),
        L("cam_free", "Back to the free camera", { why = need_cast("Choose"), act = function() PM.StopDriving("the free camera") Ca.Choose(0) end }),
        L("cam_timer", "Take a picture after the self-timer", { close = true, value = function() return string.format("in %d s", cv.timer:GetInt() >= 10 and 10 or 3) end,
            change = function(_, _, d) RunConsoleCommand("gsa1_photo_timer", d > 0 and "10" or "3") end, act = function() PM.TimerStart(SysTime()) end }),
        L("cam_guides", "Guides", { value = function() local g = cv.guides:GetInt() return g == 1 and "thirds" or (g == 2 and "centre" or "none") end,
            change = function(_, _, d) RunConsoleCommand("gsa1_photo_guides", tostring((cv.guides:GetInt() + d) % 3)) end,
            act = function() RunConsoleCommand("gsa1_photo_guides", tostring((cv.guides:GetInt() + 1) % 3)) end }),
        cv_toggle("cam_guides_closed", "Keep the guides while the menu is closed", "gsa1_photo_guides_closed"),
    }
end)

-- PLAY / PAUSE (L, M, hold everyone)
PM.AddPage(90, "play", "Play or pause", function(_, ctx)
    local Ca = cast()
    local why = need_cast("Play")
    local c = chosen_of(ctx)
    return {
        L("play_one", "The chosen one", { why = why or (not cast_rec(c) and "a follower: cast it first") or nil, act = function() local ok, w = Ca.Play(cast_rec(c)) if not ok then note(w) end end }),
        L("play_all", "Everyone", { why = why, act = function() Ca.PlayAll() end }),
        L("hold_all", "Hold everyone", { why = why, act = function() Ca.HoldAll() end }),
    }
end)

-- SETTINGS: the Photo mode page's boxes, the same ConVars (4.11.4); the light switches (MN19)
PM.AddPage(100, "settings", "Settings", function()
    return {
        cv_toggle("set_world", "Freeze the world too (single player)", "gsa1_photo_world"),
        cv_toggle("set_hud", "Hide the HUD while frozen", "gsa1_photo_hud"),
        cv_toggle("set_shadows", "Hide shadows while frozen", "gsa1_photo_shadows"),
        cv_toggle("set_jukebox", "The jukebox keeps playing", "gsa1_photo_jukebox"),
        cv_toggle("set_keep", "The cast stays when photo mode ends", "gsa1_photo_cast_keep"),
        cv_toggle("set_view", "Cast animations keep playing out of view", "gsa1_photo_cast_view"),
        cv_toggle("set_sounds", "Sounds while stepping", "gsa1_photo_step_sounds"),
        cv_toggle("set_touch", "Driven characters touch things (single player)", "gsa1_photo_touch"),
        L("set_step", "Advance one frame goes", { value = function() return cv.step:GetInt() >= 60 and "1/60 s" or "1/30 s" end,
            change = function() RunConsoleCommand("gsa1_photo_step", cv.step:GetInt() >= 60 and "30" or "60") end, act = function() RunConsoleCommand("gsa1_photo_step", cv.step:GetInt() >= 60 and "30" or "60") end }),
        cv_number("set_repeat", "Advance held, frames a second", "gsa1_photo_step_repeat", 1, 1, 30, "%.0f"),
        cv_number("set_size", "The menu's size", "gsa1_photo_menu_size", 0.1, 0.6, 1.6, "%.1f"),
        cv_toggle("light_sun", "Sun shadow", "gsa1_sunshadow"),
        cv_number("light_dark", "Sun shadow darkness", "gsa1_sunshadow_dark", 10, 0, 100, "%.0f %%"),
        cv_toggle("light_map", "Map lighting", "gsa1_lighting"),
        cv_toggle("light_body", "Take the light at the middle of the body", "gsa1_light_body"),
    }
end)

-- THE SELF-TIMER (MN16): the menu closes, a count, then one clean frame (nothing of G-SA1 drawn: the count, the guides, the reminder; GSA1.PhotoMenuCleanFrame() for the cast's bar) and Garry's Mod's own screenshot
PM.TIMER_CLEAN = 3        -- frames kept clean from the one the screenshot command is given in (the engine runs it in a later frame: UNVERIFIED which, so three)
function PM.TimerStart(now)
    if P.state ~= "on" then return false, "not in photo mode" end
    local n = cv.timer:GetInt() >= 10 and 10 or 3
    PM.timer = { t_end = (now or SysTime()) + n, n = n }
    P.moved = true             -- (photo mode's reminder stays away: it shows only until the camera first moves)
    log("self-timer: a picture in %d s", n)
    return true
end
function PM.TimerThink(now)
    local t = PM.timer
    if not t then return end
    if P.state ~= "on" then
        PM.timer = nil
        log("self-timer: no picture, photo mode ended first")
        return
    end
    if not t.fired and now >= t.t_end then
        t.fired, t.frame = true, FrameNumber()
        PM.stats.pictures = (PM.stats.pictures or 0) + 1
        RunConsoleCommand("jpeg")
        log("self-timer: the picture (Garry's Mod's own screenshot, garrysmod/screenshots)")
    elseif t.fired and FrameNumber() >= t.frame + PM.TIMER_CLEAN then
        PM.timer = nil
    end
end
function GSA1.PhotoMenuCleanFrame()
    local t = PM.timer
    return t ~= nil and t.fired == true
end

-- THE TEXT ELEMENTS (4.11.2): four, on the Text page with the others; each the owner's font first, then a family Windows has, then the engine's
local Tx = GSA1.Text
if Tx and Tx.ELEMENTS then
    local E = {
        { "photo_menu_title", { title = "The photo menu's title", font = "rodin", system = "arial_black", fallback = "DermaLarge" } },
        { "photo_menu_line", { title = "The photo menu's lines", font = "rodin", system = "arial_black", fallback = "DermaLarge" } },
        { "photo_menu_value", { title = "The photo menu's values", font = "gill", system = "impact", fallback = "DermaLarge" } },
        { "photo_menu_hint", { title = "The photo menu's button hints", font = "bauhaus", system = "impact", fallback = "DermaLarge" } },
    }
    for _, e in ipairs(E) do
        Tx.ELEMENTS[e[1]] = e[2]
        local listed = false
        for _, n in ipairs(Tx.ELEMENT_ORDER or {}) do if n == e[1] then listed = true end end
        if not listed and Tx.ELEMENT_ORDER then Tx.ELEMENT_ORDER[#Tx.ELEMENT_ORDER + 1] = e[1] end
    end
end

-- DRAWING (DrawOverlay, as photo mode's reminder: a hidden HUD does not hide it; close the menu before a screenshot) ------------------------------------------------------------------------------------------------
local COL = {}
local function col(r, g, b, a)
    a = a or 255
    local key = ((r * 256 + g) * 256 + b) * 256 + a
    local c = COL[key]
    if not c then
        c = Color(r, g, b, a)
        COL[key] = c
    end
    return c
end
local BLACK = { 0, 0, 0 }
PM.pictures = PM.pictures or {}     -- the fixed words asked of the text cache (MN9 counts them)
-- a text at (x, y centre), left aligned, scaled by s about its left edge; a picture only for the menu's fixed words, else live text in the element's font. Returns its width
function PM.Text(text, element, size, c, x, y, s, alpha, outline, live, dim)
    text = tostring(text or "")
    if text == "" then return 0 end
    s = s or 1
    size = max(8, floor(size + 0.5))
    local a = floor(255 * max(0, min(1, alpha or 1)))
    local T = GSA1.Text
    if not live and PM.FIXED[text] and T and T.Get then
        local pic = T.Get(text, element, size, c, outline)
        PM.pictures[element .. "|" .. size .. "|" .. text] = true
        if pic and pic.mat and pic.u1 then
            local w, h = pic.w * s, pic.h * s
            local v = dim and 153 or 255
            if T.DrawPic then
                T.DrawPic(pic, floor(x), floor(y - h / 2), w, h, v, v, v, a)
            else
                surface.SetDrawColor(v, v, v, a)
                surface.SetMaterial(pic.mat)
                surface.DrawTexturedRectUV(floor(x), floor(y - h / 2), w, h, pic.u0, pic.v0, pic.u1, pic.v1)
            end
            return w
        end
    end
    local font = T and T.FontFor and T.FontFor(element, size) or "DermaLarge"
    local k = dim and 0.6 or 1
    local cc = col(floor(c.r * k), floor(c.g * k), floor(c.b * k), a)
    if draw.SimpleTextOutlined and (outline or 0) > 0 then
        draw.SimpleTextOutlined(text, font, x, y, cc, 0, 1, max(1, outline), col(0, 0, 0, a))
    elseif draw.SimpleText then
        draw.SimpleText(text, font, x, y, cc, 0, 1)
    end
    if not (surface.SetFont and surface.GetTextSize) then return size * 0.6 * #text end
    surface.SetFont(font)
    local w = surface.GetTextSize(text)
    return (tonumber(w) or 0) * s
end

-- the band: strips from the screen's left edge, green to yellow-green, solid to game x 214, fading out to 500 (PM.BandAt), the full height, moved by `shift`
local function paint_band(u, shift, fade, H)
    local n = 0
    local step = 4
    for gx = 0, LAY.seen_to - step, step do
        local r, g, b, a = PM.BandAt(gx + step / 2)
        local x0, x1 = floor(gx * u + shift + 0.5), floor((gx + step) * u + shift + 0.5)
        if x0 < 0 then x0 = 0 end
        local aa = floor(255 * a * fade + 0.5)
        if x1 > x0 and aa > 0 then
            surface.SetDrawColor(floor(r + 0.5), floor(g + 0.5), floor(b + 0.5), aa)
            surface.DrawRect(x0, 0, x1 - x0, H)
            n = n + 1
        end
    end
    return n
end

-- a pink tab (Character Select's shape, feat/cl_charselect_bar.lua S.TabShape, when it is there; else a rounded box) with its button's name, then the word
local TAB_PINK, TAB_RIM = { 255, 12, 255 }, { 61, 0, 56 }
local tab_cache = {}
local function paint_tab(x, y, w, h, u)
    local S = GSA1.CharSelect
    local key = string.format("%d %d %d %d", floor(x), floor(y), floor(w), floor(h))
    local poly = tab_cache[key]
    if poly == nil and S and S.TabShape then
        poly = S.TabShape(x, y, x + w, y + h, h * 0.55, h * 0.75, max(2, h * 0.18), true, 1.4)
        tab_cache[key] = poly
    end
    if draw and draw.NoTexture then draw.NoTexture() end
    if poly and surface.DrawPoly and #poly >= 3 then
        local sh = {}
        for i, p in ipairs(poly) do sh[i] = { x = p.x + max(1, u), y = p.y + max(1, u) } end
        surface.SetDrawColor(TAB_RIM[1], TAB_RIM[2], TAB_RIM[3], 235)
        surface.DrawPoly(sh)
        surface.SetDrawColor(TAB_PINK[1], TAB_PINK[2], TAB_PINK[3], 255)
        surface.DrawPoly(poly)
    elseif draw and draw.RoundedBox then
        draw.RoundedBox(max(2, floor(h * 0.3)), floor(x), floor(y), floor(w), floor(h), col(TAB_PINK[1], TAB_PINK[2], TAB_PINK[3], 255))
    end
end

function PM.Paint(now, W, H)
    local open = M.open
    local t_close = now - (M.t_close or -1e9)
    if not open and t_close > LAY.close then return false end
    local size = cv.size:GetFloat()
    local u = H / 480 * size
    local reach = LAY.seen_to * u
    local shift, fade = 0, 1
    if open then
        shift = -reach * (1 - PM.EaseOut((now - M.t_open) / LAY.slide))
    else
        shift, fade = -reach * PM.EaseOut(t_close / LAY.close), 1 - t_close / LAY.close
    end
    local strips = paint_band(u, shift, fade, H)
    local white, grey = col(LAY.white[1], LAY.white[2], LAY.white[3]), col(LAY.grey[1], LAY.grey[2], LAY.grey[3])
    local ol = max(1, floor(2 * u + 0.5))
    local x0 = LAY.x * u + shift
    -- the title, never smaller; on a page its name beside it, in the line's own picture (the root's line of that page: no new picture, MN9)
    local tw = PM.Text(LAY.title, "photo_menu_title", LAY.title_h * u * 1.35, white, x0, (LAY.title_y + LAY.title_h / 2) * u, 1, fade, ol)
    if #M.stack > 1 and M.title then
        local sub = PM.Page(PM.Top(M).id)
        PM.Text(M.title, "photo_menu_line", LAY.line_h * u * 1.3, white, x0 + tw + 14 * u, (LAY.title_y + LAY.title_h / 2) * u, 1, fade, ol, sub and sub.sub)
    end
    -- the status line: its parts, greyed where they do not apply (live text: numbers)
    local Fo = GSA1.Followers
    local ctx = PM.Ctx(now)
    local chosen = ctx.chosen
    local d = ctx.driving
    local parts = PM.StatusParts({ frozen_s = now - (P.t0 or now), in_shot = #ctx.who, chosen = chosen and chosen.name or nil,
                                   driving = d == "you" and "yourself" or (type(d) == "table" and (d.title or d.name)) or nil })
    local sx = x0
    local ssize = LAY.status_h * u * 1.2
    for i, p in ipairs(parts) do
        local wd = PM.Text(p[1] .. (i < #parts and "  -  " or ""), "photo_menu_value", ssize, p[2] and white or grey, sx, (LAY.status_y + LAY.status_h / 2) * u, 1, fade, max(1, floor(ol * 0.75)), true)
        sx = sx + wd
    end
    -- the lines: ten at a time from the window's top, each fading in after the one above; the one under the cursor pulses and shows its value under it
    local lines = M.lines or {}
    local top = PM.Top(M)
    local first = top.top or 1
    local t_in = now - M.t_open
    local pulse = PM.Pulse(now)
    PM.rects.lines, PM.rects.arrows = {}, {}
    local y = LAY.line_y
    local lsize, vsize = LAY.line_h * u * 1.3, LAY.value_h * u * 1.15
    for k = 1, LAY.shown do
        local i = first + k - 1
        local l = lines[i]
        if not l then break end
        local a = open and max(0, min(1, (t_in - LAY.fade_at - LAY.fade_each * (k - 1)) / LAY.fade)) or fade
        local cur = i == top.cursor
        local s = cur and pulse or 1
        local ytop = y
        local yc = (y + LAY.line_h / 2) * u
        local wl = PM.Text(l.label, "photo_menu_line", lsize, white, x0, yc, s, a, ol, l.live, l.why ~= nil)
        local y1 = (y + LAY.line_h) * u
        if cur then
            -- its value, or the reason it cannot be used; a line's second action armed says so; the arrows of a value that changes
            local v = l.why
            if not v then
                local ok, vv = pcall(function() if type(l.value) == "function" then return l.value(M, ctx) end return l.value end)
                v = ok and vv or nil
            end
            if PM.Armed(M, l, now) then v = "press again: " .. tostring(l.second_label or "remove") end
            local vy = (y + LAY.line_h + LAY.value_h / 2) * u
            local vx = x0
            if l.change and not l.why then
                local aw = PM.Text("<", "photo_menu_value", vsize, white, vx, vy, 1, a, ol, true)
                PM.rects.arrows[#PM.rects.arrows + 1] = { vx - 4, vy - vsize / 2, vx + aw + 4, vy + vsize / 2, k = k, dir = -1 }
                vx = vx + aw + 6 * u
            end
            local vw = 0
            if v ~= nil and v ~= "" then vw = PM.Text(tostring(v), "photo_menu_value", vsize, l.why and grey or white, vx, vy, 1, a, max(1, floor(ol * 0.75)), true) end
            if l.change and not l.why then
                local ax = vx + vw + 6 * u
                local aw = PM.Text(">", "photo_menu_value", vsize, white, ax, vy, 1, a, ol, true)
                PM.rects.arrows[#PM.rects.arrows + 1] = { ax - 4, vy - vsize / 2, ax + aw + 4, vy + vsize / 2, k = k, dir = 1 }
            end
            y1 = (y + LAY.line_h + LAY.value_h) * u
            y = y + LAY.value_h - (LAY.pitch - LAY.line_h)
        end
        PM.rects.lines[k] = { ytop * u, y1, LAY.click_to * u }
        y = y + LAY.pitch
    end
    -- a small arrow where a page has more
    if first > 1 then PM.Text("^", "photo_menu_value", vsize, white, x0, (LAY.line_y - 8) * u, 1, fade, ol, true) end
    if first + LAY.shown - 1 < #lines then PM.Text("v", "photo_menu_value", vsize, white, x0, (y + 4) * u, 1, fade, ol, true) end
    -- a line's refusal, for two seconds
    if PM.note and now < (PM.noteUntil or 0) then
        PM.Text(PM.note, "photo_menu_value", vsize, white, x0, (LAY.hint_y - 26) * u, 1, fade, ol, true)
    end
    -- the button hints in pink tabs, by the device used last
    local hx = x0
    local hy = LAY.hint_y * u
    local th = LAY.hint_h * u
    for _, h in ipairs(PM.Hints(pad_active(), #M.stack <= 1)) do
        local tw = max(th * 1.6, (#h[1] * 0.62 + 1.2) * th)
        paint_tab(hx, hy - th / 2, tw, th, u)
        PM.Text(h[1], "photo_menu_hint", th * 0.95, white, hx + th * 0.45, hy, 1, fade, 0)
        hx = hx + tw + 4 * u
        local ww = PM.Text(h[2], "photo_menu_hint", th * 1.05, white, hx, hy, 1, fade, ol)
        hx = hx + ww + 12 * u
    end
    if not PM.saidLook or PM.saidLook ~= M.t_open then
        PM.saidLook = M.t_open
        log("drawn: the band from the screen's left edge to x %d px of %d, %d strips; %d lines, size %.2f", floor(reach + 0.5), W, strips, #lines, size)
    end
    return true
end

-- the composition guides (MN17): drawing only, while the menu is open (or closed with gsa1_photo_guides_closed); never in the self-timer's clean frames
function PM.PaintGuides(W, H)
    local g = cv.guides:GetInt()
    if g <= 0 or P.state ~= "on" then return false end
    if not (M.open or cv.guides_closed:GetBool()) or GSA1.PhotoMenuCleanFrame() then return false end
    surface.SetDrawColor(255, 255, 255, 110)
    if g == 1 then
        local x1, x2, y1, y2 = floor(W / 3 + 0.5), floor(2 * W / 3 + 0.5), floor(H / 3 + 0.5), floor(2 * H / 3 + 0.5)
        surface.DrawRect(x1, 0, 1, H)
        surface.DrawRect(x2, 0, 1, H)
        surface.DrawRect(0, y1, W, 1)
        surface.DrawRect(0, y2, W, 1)
        PM.guideLines = { x1, x2, y1, y2 }
    else
        local cx, cy, r = floor(W / 2 + 0.5), floor(H / 2 + 0.5), floor(H / 20 + 0.5)
        surface.DrawRect(cx - r, cy, 2 * r + 1, 1)
        surface.DrawRect(cx, cy - r, 1, 2 * r + 1)
        PM.guideLines = { cx, cy, r }
    end
    return true
end

hook.Add("DrawOverlay", "gsa1_photomenu", function()
    if P.state ~= "on" and not (M.t_close and SysTime() - M.t_close < LAY.close) then return end
    local now = SysTime()
    local W, H = ScrW(), ScrH()
    if GSA1.PhotoMenuCleanFrame() then return end
    local ok, err = pcall(function()
        PM.PaintGuides(W, H)
        if M.open or now - (M.t_close or -1e9) < LAY.close then
            if M.open and not PM.looking and PM.panel and gui and gui.MousePos then
                local mx, my = gui.MousePos()
                if mx ~= PM.mx or my ~= PM.my then
                    PM.mx, PM.my = mx, my
                    PM.Hover(mx, my)
                end
            end
            PM.Paint(now, W, H)
        end
        local t = PM.timer
        if t and not t.fired then
            local left = math.ceil(t.t_end - now)
            PM.Text(tostring(max(1, left)), "photo_menu_title", H / 6, col(255, 255, 255), W / 2 - H / 30, H / 2, 1, 1, max(2, floor(H / 270)), true)
        end
    end)
    if not ok then
        PM.broken = true
        pcall(PM.Close, "an error while drawing", now)
        log("error while drawing: %s; the photo menu is off until the next map", tostring(err))
    end
end)

-- THE Q MENU (Options > G-SA1 > Photo mode, its section "The photo menu": every row a ConVar with its control, the owner's rule) ------------------------------------------------------------------------------------
local function key_name(code)
    local W = GSA1.Wheel
    return W and W.KeyName and W.KeyName(code) or tostring(code)
end
local function live_label(panel, fn)
    local lbl = panel:Help("...")
    if not lbl then return nil end
    local baseThink = lbl.Think
    lbl.Think = function(self)
        if baseThink then baseThink(self) end
        if RealTime() < (self.gsa1Next or 0) then return end
        self.gsa1Next = RealTime() + 0.5
        local text = fn()
        if text ~= self.gsa1Text then
            self.gsa1Text = text
            if self.SetText then self:SetText(text) end
        end
    end
    return lbl
end
local function combo(panel, title, name, choices)
    local c = panel:ComboBox(title, name)
    if not (c and c.AddChoice) then return c end
    c.gsa1ConVar = name
    for _, e in ipairs(choices) do c:AddChoice(e[2], tostring(e[1])) end
    c.OnSelect = function(_, _, _, data) RunConsoleCommand(name, tostring(data)) end
    local baseThink = c.Think
    c.Think = function(self)
        if baseThink then baseThink(self) end
        local x = GetConVar(name)
        local v = x and x:GetInt() or 0
        if v == self.gsa1Value then return end
        self.gsa1Value = v
        for _, e in ipairs(choices) do
            if tonumber(e[1]) == v then
                if self.SetText then self:SetText(e[2]) end
                break
            end
        end
    end
    return c
end
function PM.PageSection(panel)
    panel:Help("The photo menu")
    panel:CheckBox("The photo menu: Y on the controller or your reload key opens it in photo mode (off: photo mode's keys only)", "gsa1_photo_menu")
    panel:ControlHelp("In photo mode with a character of yours: Advance one frame, spawn, everyone in the shot, control (yourself too), pose, Free Move, faces, the camera, settings. "
        .. "D-pad or arrows move, A or Enter choose, B or Backspace go back, Y or R close; the mouse too. Escape closes the menu, a second Escape leaves photo mode.")
    local W = GSA1.Wheel
    combo(panel, "The controller button that opens the photo menu", "gsa1_photo_menu_pad", W and W.PAD_BUTTONS or { { 0, "None" }, { 0x8000, "Y" } })
    panel:CheckBox("Your reload key (+reload, R on most keyboards: G-SA1's key for the game's Y) opens the photo menu", "gsa1_photo_menu_reload")
    panel:Help("Another key that opens the photo menu")
    local b = vgui.Create("DBinder", panel)
    if b and b.SetConVar then b:SetConVar("gsa1_photo_menu_key") end
    if b and b.SetTall then b:SetTall(28) end
    if b then panel:AddItem(b) end
    panel:Button("No key", "gsa1_photo_menu_key", "0")
    live_label(panel, function() return PM.keyNote or "" end)
    panel:NumSlider("The photo menu's size", "gsa1_photo_menu_size", 0.6, 1.6, 2)
    combo(panel, "Advance one frame goes", "gsa1_photo_step", { { 60, "1/60 s: the picture between two of the game's, then the game's" }, { 30, "1/30 s: the game's own pictures" } })
    panel:NumSlider("Holding Advance one frame steps this many frames a second", "gsa1_photo_step_repeat", 1, 30, 0)
    panel:CheckBox("Sounds of stepped frames play (off: stepping is quiet)", "gsa1_photo_step_sounds")
    panel:CheckBox("A character you drive in photo mode can push props and hit NPCs (single player; off: it touches nothing, as nothing touches it)", "gsa1_photo_touch")
    panel:Help("Added by G-SA1 (not asked for; say which to keep)")
    combo(panel, "Self-timer picture", "gsa1_photo_timer", { { 3, "3 seconds" }, { 10, "10 seconds" } })
    panel:ControlHelp("The menu's Camera page: the menu closes, a count, then Garry's Mod's own screenshot (garrysmod/screenshots), with nothing of G-SA1 in it.")
    combo(panel, "Composition guides", "gsa1_photo_guides", { { 0, "None" }, { 1, "Thirds" }, { 2, "Centre" } })
    panel:CheckBox("Keep the guides while the photo menu is closed", "gsa1_photo_guides_closed")
    panel:ControlHelp("Drawn only while the menu is open; with this box also while it is closed, and then a Steam or F12 screenshot has them too (the self-timer's picture never has them).")
end
hook.Add("GSA1PhotoPageExtra", "gsa1_photomenu", function(panel)
    local ok, err = pcall(PM.PageSection, panel)
    if not ok then log("the page's section: %s", tostring(err)) end
end)

-- the menu's key and button refused like photo mode's own (photo 4.11.1, MN2) -----------------------------------------------------------------------------------------------------------------------------------
function PM.KeyRefused(code)
    code = tonumber(code) or 0
    if code <= 0 then return nil end
    if code == pcv.key:GetInt() then return "the photo mode key" end
    local rc = cv.reload:GetBool() and PM.ReloadKey() or nil
    if rc and rc == code then return "your reload key, which opens the menu already" end
    if PM.MENU_KEYS[code] then return "a key the open menu reads" end
    if P.KeyRefused then return P.KeyRefused(code, "gsa1_photo_menu_key") end
    return nil
end
-- the menu's own buttons (A, B, X, LB, RB, LT, RT, Start, the D-pad) and photo mode's button cannot open it
PM.PAD_OWN = { [PAD.A] = "the menu's choose button (A)", [PAD.B] = "the menu's back button (B)", [PAD.X] = "the menu's second button (X)", [PAD.LB] = "the menu's character button (LB)",
               [PAD.RB] = "the menu's character button (RB)", [PAD.LT] = "the menu's page button (LT)", [PAD.RT] = "the menu's page button (RT)", [PAD.START] = "Start (closes the menu)",
               [PAD.UP] = "the D-pad (moves in the menu)", [PAD.DOWN] = "the D-pad (moves in the menu)", [PAD.LEFT] = "the D-pad (moves in the menu)", [PAD.RIGHT] = "the D-pad (moves in the menu)" }
function PM.PadRefused(bits)
    bits = tonumber(bits) or 0
    if bits <= 0 then return nil end
    local pp = pcv.pad:GetInt()
    if pp > 0 and bits == pp then return "the photo mode button" end
    return PM.PAD_OWN[bits]
end
cvars.AddChangeCallback("gsa1_photo_menu_key", function(name, old, new)
    if PM.keyBack ~= nil and tonumber(new) == PM.keyBack then
        PM.keyBack = nil
        return
    end
    local why = PM.KeyRefused(new)
    if why then
        PM.keyBack = tonumber(old)
        PM.keyNote = string.format("%s is %s: the photo menu's key stays %s", key_name(tonumber(new)), why, key_name(tonumber(old)))
        log("%s", PM.keyNote)
        if GSA1.Chat then GSA1.Chat("%s", PM.keyNote) end
        RunConsoleCommand("gsa1_photo_menu_key", tostring(old))
    elseif tonumber(new) ~= tonumber(old) then
        PM.keyNote = nil
    end
end, "gsa1_photomenu")
cvars.AddChangeCallback("gsa1_photo_menu_pad", function(name, old, new)
    if PM.padBack ~= nil and tonumber(new) == PM.padBack then
        PM.padBack = nil
        return
    end
    local why = PM.PadRefused(new)
    if why then
        PM.padBack = tonumber(old)
        PM.keyNote = string.format("that button is %s: the photo menu's button stays", why)
        log("%s", PM.keyNote)
        RunConsoleCommand("gsa1_photo_menu_pad", tostring(old))
    end
end, "gsa1_photomenu")

-- the end of the session: nothing of the menu stays (the cursor above all)
hook.Add("ShutDown", "gsa1_photomenu", function() pcall(PM.Close, "the map's end", SysTime()) end)
