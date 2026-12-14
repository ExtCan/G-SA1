-- G-SA1 photo mode's cast: the Photo mode page's section and the cast panel (1.0.0-beta2; sadc docs/research/gsa1_100_photo.md 4.3, 4.7, 4.10, 9; gsa1_100_b2.md 4.2 b2-cast).
--   * The page: Q menu > Options > G-SA1 > Photo mode, section "The cast (advanced photo mode)": every gsa1_photo_cast* setting (feat/sh_cast.lua) with its control, through photo mode's page hook
--     GSA1PhotoPageExtra (feat/cl_photo.lua), and the buttons "Open the cast panel" and "Clear the cast".
--   * The cast panel ([14.1bl] the mouse's deeper editor beside the photo menu: photo 4.10): the list of characters; for the chosen one Drive, Free Move, Put back, Place here, Warp to camera, Remember,
--     Recall, Scale; Face and Look; the Animation Player's list (add from the four sources, move up and down, remove; each step's speed, blend, once / loop / hold; "Loop the whole list"; Play; Preview);
--     Remove, Follow again; Play all, Hold all, Clear the cast. While its window has the cursor the driven member gets a still pad (feat/cl_cast.lua).
--   * Ca.Sources(m): the Animation Player's four sources for a character (the photo menu's Pose page uses it too): the gameplay animations and the cutscene animations of the wheel's catalogue
--     (gsa1.EmoteList), the animation files of its folder (feat/cl_anims.lua) and its wheel's slots (feat/cl_wheel.lua's seam, when it has one).
GSA1 = GSA1 or {}
local Ca = GSA1.Cast
if not Ca then error("gsa1/feat/sh_cast.lua did not load") end
local A = GSA1.Anims
local SRC = { [0] = "row", [1] = "extra", [2] = "event", [3] = "file" }

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("cast", fmt, ...) end
end

-- the four sources (photo 4.7): { gameplay = { step, ... }, cutscene = { { event = n, steps = { ... } }, ... }, files = { step, ... }, wheel = { step, ... } }; each step a list entry of the Animation Player:
-- { src, index, frames, title, play, speed, link }
Ca.catalogue = Ca.catalogue or {}
function Ca.Catalogue(kind, fresh)
    if not fresh and Ca.catalogue[kind] then return Ca.catalogue[kind] end
    local out = { gameplay = {}, cutscene = {}, byEvent = {} }
    if gsa1 and gsa1.EmoteList then
        local ok, t = pcall(gsa1.EmoteList, kind)
        if ok and type(t) == "table" then
            for i = 1, tonumber(t.n) or #t do
                local e = t[i]
                local src = e and SRC[tonumber(e.source) or -1]
                if src and src ~= "file" then
                    local step = { src = src, index = tonumber(e.index) or 0, frames = tonumber(e.frames) or 0, title = tostring(e.name or e.key or "?"),
                                   play = e.play == "loop" and "loop" or (e.play == "hold" and "hold" or "once"), speed = 1, link = -1, key = e.key }
                    if src == "event" then
                        local ev = tonumber(e.event) or 0
                        local g = out.byEvent[ev]
                        if not g then
                            g = { event = ev, steps = {} }
                            out.byEvent[ev] = g
                            out.cutscene[#out.cutscene + 1] = g
                        end
                        step.event, step.order = ev, tonumber(e.event_order) or 0
                        g.steps[#g.steps + 1] = step
                    else
                        out.gameplay[#out.gameplay + 1] = step
                    end
                end
            end
        end
    end
    table.sort(out.cutscene, function(a, b) return a.event < b.event end)
    Ca.catalogue[kind] = out
    return out
end
function Ca.Sources(m)
    local kind = m and (m.you and GSA1.Char and GSA1.Char.kind or m.kind)
    if kind == nil then return { gameplay = {}, cutscene = {}, files = {}, wheel = {} } end
    local cat = Ca.Catalogue(kind)
    local files = {}
    if A and A.ListFor then
        for _, e in ipairs(A.ListFor(kind)) do
            local s = A.StepOf(e, "once", 1, -1)
            s.title = (e.pose and "Pose: " or "") .. e.name
            files[#files + 1] = s
        end
    end
    local wheel = {}
    if Ca.WheelSteps then
        local ok, w = pcall(Ca.WheelSteps, m)
        if ok and type(w) == "table" then wheel = w end
    end
    return { gameplay = cat.gameplay, cutscene = cat.cutscene, files = files, wheel = wheel }
end
local function copy_step(s)
    local o = {}
    for k, v in pairs(s) do o[k] = v end
    return o
end
Ca.CopyStep = copy_step
-- source 4 (photo 4.7): whatever the slots of the character's own wheel hold (feat/cl_wheel.lua's W.WheelOf / W.SlotEntry; an animation file through W.FileBody), each as a list step
function Ca.WheelSteps(m)
    local Wh = GSA1.Wheel
    if not (m and Wh and Wh.WheelOf and Wh.SlotEntry) then return {} end
    local entry = m.you and GSA1.Char and GSA1.Char.name or m.name
    local okw, wheel = pcall(Wh.WheelOf, entry)
    if not okw or type(wheel) ~= "table" then return {} end
    local list = Wh.ListOf and select(2, pcall(Wh.ListOf, entry)) or nil
    local out = {}
    for p, page in ipairs(wheel.pages or {}) do
        for s = 1, Wh.SLOTS or 8 do
            local slot = page[s]
            if type(slot) == "table" and slot.body and slot.body ~= "stop" then
                local oke, e = pcall(Wh.SlotEntry, slot, list, entry)
                if oke and type(e) == "table" then
                    local title = string.format("page %d slot %d: %s", p, s, e.file and (Wh.FileTitle and Wh.FileTitle(e.name) or tostring(e.name)) or tostring(e.name or e.key))
                    local play = slot.loop and "loop" or (e.play == "hold" and "hold" or "once")
                    if e.file then
                        local frames = e.seconds and math.floor(e.seconds * (A and A.Fps and A.Fps() or 60) + 0.5) or e.frames
                        if e.motion then out[#out + 1] = { src = "file", index = e.motion, frames = frames, title = title, play = play, speed = 1, link = -1, name = e.name } end
                    else
                        local src = SRC[tonumber(e.source) or -1]
                        if src and src ~= "file" then out[#out + 1] = { src = src, index = tonumber(e.index) or 0, frames = tonumber(e.frames) or 0, title = title, play = play, speed = 1, link = -1 } end
                    end
                end
            end
        end
    end
    return out
end

-- the Photo mode page's section ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
function Ca.PageSection(panel)
    if not panel then return end
    panel:Help("The cast (advanced photo mode)")
    panel:CheckBox("The cast: take control of other characters and give everyone animations in photo mode", "gsa1_photo_cast")
    panel:ControlHelp("Off: photo mode as in 0.9.9d. Each character in the shot is its own game, on your screen only: nothing in Garry's Mod can touch it, and it touches nothing. " ..
        "Only its own copy of G-SA1's rings, item boxes and springs works inside its game (a ring it takes stays in yours).")
    panel:NumSlider("Most characters in the shot, you included", "gsa1_photo_cast_max", 2, 16, 0)
    panel:ControlHelp("Each is a whole game, about 21 MB.")
    panel:CheckBox("In photo mode your number keys choose: 1 you, 2-9 the cast, 0 the free camera", "gsa1_photo_slot_binds")
    panel:ControlHelp("By their binds (slot1-slot9 and slot0), so no weapon or tool switches in photo mode. A cast member's number drives it; an empty number opens the cast panel to add one.")
    for _, k in ipairs({ { "gsa1_photo_play_key", "Play or pause the chosen character's animations (L)" }, { "gsa1_photo_playall_key", "Play or pause everyone's animations together (M)" } }) do
        panel:Help(k[2])
        local b = vgui.Create("DBinder", panel)
        if b.SetConVar then b:SetConVar(k[1]) end
        if b.SetTall then b:SetTall(28) end
        panel:AddItem(b)
        panel:Button("No key", k[1], "0")
    end
    panel:ControlHelp("A key photo mode, the wheel, the board or the number keys use is refused.")
    panel:CheckBox("Controller, in photo mode: D-pad left and right choose, up plays the chosen one, down plays everyone", "gsa1_photo_pad_dpad")
    panel:CheckBox("The cast stays, frozen, when photo mode ends", "gsa1_photo_cast_keep")
    panel:ControlHelp("Off: it goes away when photo mode ends.")
    panel:CheckBox("Cast animations keep playing wherever the camera looks", "gsa1_photo_cast_view")
    panel:ControlHelp("Off: the game's own rule: those out of view pause.")
    panel:CheckBox("The cast's own sounds (voices, steps)", "gsa1_photo_cast_sounds")
    panel:NumSlider("The camera's distance from the character you drive", "gsa1_photo_follow_dist", 40, 600, 0)
    panel:NumSlider("Free Move speed, units a second", "gsa1_photo_move_speed", 10, 1000, 0)
    panel:CheckBox("Show the cast bar while the photo menu is open and for 2 seconds after a key", "gsa1_photo_bar")
    panel:Button("Open the cast panel", "gsa1_cast_panel")
    panel:Button("Clear the cast", "gsa1_cast_clear")
    local why = Ca.HaveModule and not Ca.HaveModule() and "This G-SA1 module has no Animation Player and no Free Move (the feature \"cast\" is needed): the cast can stand and be driven only." or nil
    if why then panel:ControlHelp(why) end
    panel:ControlHelp("Cast members draw the game's round shadow; the sun shadow is your character's and your followers' only.")
end
hook.Add("GSA1PhotoPageExtra", "gsa1_cast", function(panel) Ca.PageSection(panel) end)

-- the cast panel --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
Ca.Panel = Ca.Panel or {}
local W = Ca.Panel

local function chosen() return Ca.Get(Ca.chosen) end
local function say(fmt, ...)
    W.note = string.format(fmt, ...)
    if IsValid(W.noteLabel) then W.noteLabel:SetText(W.note) end
end
local function result(ok, err) if ok == false or ok == nil then say("%s", tostring(err or "refused")) else say("") end return ok end

function W.Rebuild()
    if not IsValid(W.frame) then return end
    local f = W.frame
    if IsValid(W.body) then W.body:Remove() end
    local body = vgui.Create("DScrollPanel", f)
    body:Dock(FILL)
    W.body = body
    local function label(text)
        local l = body:Add("DLabel")
        l:SetText(text)
        l:SetWrap(true)
        l:SetAutoStretchVertical(true)
        l:Dock(TOP)
        l:DockMargin(4, 2, 4, 2)
        return l
    end
    local function button(text, fn)
        local b = body:Add("DButton")
        b:SetText(text)
        b:Dock(TOP)
        b:DockMargin(4, 1, 4, 1)
        b.DoClick = function() fn() W.Rebuild() end
        return b
    end
    W.noteLabel = label(W.note or "")
    label("Everyone in the shot:")
    for _, m in ipairs(Ca.List()) do
        button(string.format("%s%d %s, %s", m.slot == Ca.chosen and "> " or "", m.slot, tostring(m.title or "?"), Ca.StateWord(m)), function() Ca.chosen = m.slot end)
    end
    if Ca.FreeSlot() then
        button("+ Add a character ...", function() W.OpenPicker(Ca.FreeSlot()) end)
    end
    local m = chosen()
    if m then
        label(string.format("The chosen one: %d %s", m.slot, tostring(m.title or "?")))
        if not m.you then
            button(Ca.driven == m and "Stop driving" or "Drive", function() if Ca.driven == m then Ca.StopDriving("the panel") else result(Ca.Drive(m)) end end)
            button(Ca.freeMove == m and "Free Move: on (WASD, Space, Ctrl, the wheel turns)" or "Free Move", function() result(Ca.FreeMove(m, Ca.freeMove ~= m)) end)
            button("Put it back on its game", function() result(Ca.PutBack(m)) end)
            button("Place here", function() result(Ca.PlaceHere(m)) end)
            button("Warp to camera", function() result(Ca.WarpToCamera(m)) end)
            button("Remember", function() result(Ca.Remember(m)) end)
            button("Recall", function() result(Ca.Recall(m)) end)
            local sl = body:Add("DNumSlider")
            sl:SetText("Scale")
            sl:SetMinMax(0.25, 4)
            sl:SetDecimals(2)
            sl:SetValue(m.xform and m.xform.scale or 1)
            sl:Dock(TOP)
            sl.OnValueChanged = function(_, v) Ca.SetScale(m, v) end
        else
            button(Ca.freeMove == m and "Free Move of you: on" or "Free Move of you (for the shot; dropped when photo mode ends)", function() result(Ca.FreeMove(m, Ca.freeMove ~= m)) end)
        end
        -- face and look
        local kind = m.you and GSA1.Char and GSA1.Char.kind or m.kind
        if Ca.FACELESS[kind] then
            label("Face: " .. Ca.FACELESS[kind])
        else
            local fc = body:Add("DComboBox")
            fc:Dock(TOP)
            fc:SetValue("Face: " .. tostring(m.face and (m.face.name or m.face.how) or "the game's"))
            fc:AddChoice("the game's", { how = "game" })
            fc:AddChoice("Cutscene head (the event head with its blinks)", { how = "event" })
            local F = GSA1.Faces
            for _, a in ipairs(F and F.Library and F.Library() or {}) do fc:AddChoice(a.name, { how = "anim", name = a.name, hold = true }) end
            fc.OnSelect = function(_, _, _, data) result(Ca.SetFace(m, data)) end
            button("Show the face now", function() result(Ca.ShowFace(m)) end)
        end
        if Ca.NO_LOOK[kind] then
            label("Head look: " .. Ca.NO_LOOK[kind])
        else
            button("Look at the camera", function() result(Ca.SetLook(m, { how = "camera" })) end)
            button("Look: off", function() result(Ca.SetLook(m, { how = "off" })) end)
            for _, o in ipairs(Ca.List()) do
                if o.slot ~= m.slot then button("Look at " .. tostring(o.title), function() result(Ca.SetLook(m, { how = "member", slot = o.slot })) end) end
            end
        end
        -- the Animation Player
        label(string.format("Animations (%d of %d steps):", #(m.list or {}), Ca.MAX_STEPS))
        for i, s in ipairs(m.list or {}) do
            local row = body:Add("DPanel")
            row:Dock(TOP)
            row:SetTall(24)
            row:DockMargin(4, 1, 4, 1)
            local t = vgui.Create("DLabel", row)
            t:SetText(string.format("%d %s (%s, x%.2f, blend %s)", i, tostring(s.title or s.src), s.play or "once", s.speed or 1, (s.link or -1) < 0 and "the list's" or tostring(s.link)))
            t:SetDark(true)
            t:Dock(FILL)
            for _, b in ipairs({ { "Up", function() if i > 1 then m.list[i], m.list[i - 1] = m.list[i - 1], m.list[i] end end },
                                 { "Down", function() if i < #m.list then m.list[i], m.list[i + 1] = m.list[i + 1], m.list[i] end end },
                                 { "Once/Loop/Hold", function() s.play = s.play == "once" and "loop" or (s.play == "loop" and "hold" or "once") end },
                                 { "Faster", function() s.speed = math.min(4, (s.speed or 1) * 1.25) end },
                                 { "Slower", function() s.speed = math.max(0.25, (s.speed or 1) / 1.25) end },
                                 { "Remove", function() table.remove(m.list, i) end } }) do
                local bb = vgui.Create("DButton", row)
                bb:SetText(b[1])
                bb:SetWide(b[1] == "Once/Loop/Hold" and 90 or 50)
                bb:Dock(RIGHT)
                bb.DoClick = function() b[2]() m.playing, m.paused = false, false W.Rebuild() end
            end
        end
        local src = Ca.Sources(m)
        local add = body:Add("DComboBox")
        add:Dock(TOP)
        add:SetValue("Add a step ...")
        for _, s in ipairs(src.gameplay) do add:AddChoice("Gameplay: " .. s.title, s) end
        for _, g in ipairs(src.cutscene) do
            for _, s in ipairs(g.steps) do add:AddChoice(string.format("Cutscene %04d #%d: %s", g.event, s.order or 0, s.title), s) end
        end
        for _, s in ipairs(src.files) do add:AddChoice("Animation file: " .. s.title, s) end
        for _, s in ipairs(src.wheel) do add:AddChoice("Wheel slot: " .. tostring(s.title), s) end
        add.OnSelect = function(_, _, _, s) result(Ca.AddStep(m, copy_step(s))) W.Rebuild() end
        button(m.loopAll and "Loop the whole list: on" or "Loop the whole list", function() m.loopAll = not m.loopAll end)
        button("Play (L)", function() result(Ca.Play(m)) end)
        button("Clear the list", function() Ca.SetList(m, {}) end)
        if not m.you then
            if m.fromFollower then button("Follow again", function() result(Ca.FollowAgain(m)) end) end
            button("Remove from the shot", function() result(Ca.Remove(m, "the panel")) end)
        end
    end
    label("Everyone:")
    button("Play all (M)", function() Ca.PlayAll() end)
    button("Hold all", function() Ca.HoldAll() end)
    button("Clear the cast", function() Ca.Clear("the panel") end)
    local Fo = GSA1.Followers
    if Fo and Fo.list and #Fo.list > 0 then
        label("Your followers (each can become a cast member):")
        for _, F in ipairs(Fo.list) do
            button("Cast this follower: " .. tostring(F.title), function() result(Ca.CastFollower(F)) end)
        end
    end
end

function W.Open()
    if IsValid(W.frame) then W.frame:MakePopup() W.Rebuild() return end
    local f = vgui.Create("DFrame")
    f:SetTitle("G-SA1: the cast")
    local sw, sh = ScrW(), ScrH()
    f:SetSize(math.min(420, sw * 0.4), sh * 0.8)
    f:SetPos(sw - f:GetWide() - 20, sh * 0.1)
    f:SetSizable(true)
    f:MakePopup()
    W.frame = f
    W.Rebuild()
end
function W.Close() if IsValid(W.frame) then W.frame:Close() end end

-- the picker (photo 4.3): every character the shot can hold, read when it opens (the skins' registry included); the new one stands where the camera looks
function W.OpenPicker(slot)
    if not (DermaMenu) then return end
    local why = Ca.WhyNot()
    if why then
        if GSA1.Chat then GSA1.Chat("the cast: %s", why) end
        return
    end
    local menu = DermaMenu()
    local groups = {}
    for _, e in ipairs(Ca.Entries()) do
        local g = groups[e.group]
        if not g then
            g = menu:AddSubMenu(e.group)
            groups[e.group] = g
        end
        g:AddOption(e.title, function()
            local m, err = Ca.Make(e, { slot = slot })
            say("%s", m and string.format("%s is number %d", tostring(m.title), m.slot) or tostring(err))
            if IsValid(W.frame) then W.Rebuild() end
        end)
    end
    menu:Open()
end
Ca.OnEmptySlot = Ca.OnEmptySlot or function(n) W.Open() W.OpenPicker(n) end

if concommand then
    concommand.Add("gsa1_cast_panel", function() W.Open() end, nil, "G-SA1: open photo mode's cast panel")
end
hook.Add("GSA1CastCreated", "gsa1_cast_panel", function() if IsValid(W.frame) then W.Rebuild() end end)
hook.Add("GSA1CastRemoved", "gsa1_cast_panel", function()
    if not IsValid(W.frame) then return end
    if timer and timer.Simple then timer.Simple(0, W.Rebuild) else W.Rebuild() end
end)
