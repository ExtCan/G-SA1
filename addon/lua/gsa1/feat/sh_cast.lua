-- G-SA1 photo mode's cast (1.0.0-beta2; the owner, rounds plan 14.1ax: "take control of a second character, and a third, and a fourth, etc, and have them do an animation for the photo. Also maybe the ability to
-- load .saanim files"; 14.1bl answers 6 and 10; sadc docs/research/gsa1_100_photo.md 3, 4.1-4.10, 6.5-6.8 with RX.13, 7.0, 9; gsa1_100_b2.md 4.2 b2-cast): the pure part, both realms, no engine call, so the
-- tests run it as it is. The settings (GSA1.ConVar: nil on the server), each with its control on Q menu > Options > G-SA1 > Photo mode, "The cast" (feat/cl_cast_panel.lua) or on the Emote wheel page,
-- "Animation files" (feat/cl_anims.lua); the rules of the keys L and M, the Animation Player's list, the animation files' names and folders, the picker's entries.
-- A cast member is ITS OWN GAME WORLD (photo 3.1), made, ticked and drawn on this client only (feat/cl_cast.lua): never GSA1.Char, never in the followers' list, no SET record, no damage, no server.
-- Numbers only: each body's part count is photo 6.5's (MEASURED there in the owner's log and files).
GSA1 = GSA1 or {}
GSA1.Cast = GSA1.Cast or {}
local Ca = GSA1.Cast

Ca.cv = Ca.cv or {}
local cv = Ca.cv
if GSA1.ConVar then
    -- photo 9, the Photo mode page's section "The cast (advanced photo mode)"
    cv.on = GSA1.ConVar("gsa1_photo_cast", 1, "The cast: take control of other characters and give everyone animations in photo mode (off: photo mode as in 0.9.9d)", 0, 1)
    cv.max = GSA1.ConVar("gsa1_photo_cast_max", 8, "Most characters in the shot, you included (each is a whole game, about 21 MB)", 2, 16)
    cv.slots = GSA1.ConVar("gsa1_photo_slot_binds", 1, "In photo mode your number keys (the slot1-slot9 and slot0 binds) choose: 1 you, 2-9 the cast, 0 the free camera", 0, 1)
    cv.play = GSA1.ConVar("gsa1_photo_play_key", 22, "Photo mode: play or pause the chosen character's animations (0 = no key)", 0, 200)
    cv.playall = GSA1.ConVar("gsa1_photo_playall_key", 23, "Photo mode: play or pause everyone's animations together (0 = no key)", 0, 200)
    cv.dpad = GSA1.ConVar("gsa1_photo_pad_dpad", 1, "Controller, in photo mode: D-pad left and right choose, up plays the chosen one, down plays everyone", 0, 1)
    cv.keep = GSA1.ConVar("gsa1_photo_cast_keep", 1, "The cast stays, frozen, when photo mode ends (off: it goes away)", 0, 1)
    cv.view = GSA1.ConVar("gsa1_photo_cast_view", 1, "Cast animations keep playing wherever the camera looks (off: the game's own rule, those out of view pause)", 0, 1)
    cv.sounds = GSA1.ConVar("gsa1_photo_cast_sounds", 1, "The cast's own sounds (voices, steps)", 0, 1)
    cv.dist = GSA1.ConVar("gsa1_photo_follow_dist", 150, "The camera's distance from the character you drive", 40, 600)
    cv.speed = GSA1.ConVar("gsa1_photo_move_speed", 100, "Free Move speed, units a second", 10, 1000)
    cv.bar = GSA1.ConVar("gsa1_photo_bar", 1, "Show the cast bar while the photo menu is open and for 2 seconds after a key", 0, 1)
    -- photo 9, the Emote wheel page's section "Animation files"
    cv.anims = GSA1.ConVar("gsa1_anims", 1, "Read animation files (.saanim) from garrysmod/data/gsa1/anims/<character>/", 0, 1)
    cv.fps = GSA1.ConVar("gsa1_anim_fps", 60, "Animation files play at this many frames a second at speed 1 (60 or 30)", 30, 60)
end

-- photo 6.5: each body's part count, and the folder whose files it plays (garrysmod/data/gsa1/anims/<folder>/)
Ca.PARTS = { [0] = 73, [1] = 24, [2] = 68, [3] = 73, [4] = 103, [5] = 78, [6] = 77, [7] = 73, [8] = 73 }
Ca.FOLDERS = { [0] = "sonic", [1] = "eggman", [2] = "tails", [3] = "knuckles", [4] = "tikal", [5] = "amy", [6] = "gamma", [7] = "big", [8] = "sonic" }
Ca.FOLDER_LIST = { "sonic", "tails", "knuckles", "amy", "big", "gamma", "eggman", "tikal" }
Ca.FACELESS = { [1] = "Dr. Eggman has no face the game changes", [4] = "Tikal has no face the game changes", [6] = "E-102 has no face to change", [8] = "Super Sonic (Vs. Perfect Chaos) has no face the game changes" }
Ca.NO_LOOK = { [6] = "E-102 has no head look in the game" }
Ca.MAX_STEPS = 32
Ca.NAME_MAX = 96
Ca.FILE_MAX = 16 * 1024 * 1024
Ca.LIST_MAX = 1024                 -- files a folder's list shows (photo 6.6)
Ca.BAR_AFTER = 2                   -- seconds the bar stays after a key (photo 4.10)
Ca.STATE_WORDS = { held = "held", live = "live", driven = "you drive", posing = "posing" }

-- a character's folder by its kind (a skin wears Sonic's: its base kind 0)
function Ca.FolderOf(kind) return Ca.FOLDERS[tonumber(kind) or -1] end

-- photo 6.6 with RX.13: an animation file's name as file.Find gives it. A name is only ever matched among its folder's own file.Find names, never joined into a path a person typed; one with a control character,
-- a tab, a slash, a backslash, a colon or "..", or longer than 96, is skipped (true | false, why)
function Ca.FileNameOK(name)
    if type(name) ~= "string" or name == "" then return false, "no name" end
    if #name > Ca.NAME_MAX then return false, "the name is longer than 96 characters" end
    if string.find(name, "[%z\1-\31\127]") then return false, "the name has a control character or a tab" end
    if string.find(name, "/", 1, true) or string.find(name, "\\", 1, true) or string.find(name, ":", 1, true) or string.find(name, "..", 1, true) then
        return false, "the name has a slash, a colon or two dots"
    end
    local low = string.lower(name)
    if not (string.sub(low, -7) == ".saanim" or string.sub(low, -11) == ".saanim.dat") then return false, "not a .saanim or .saanim.dat file" end
    return true
end
-- a made pose (G-SA1's own .saanim.dat, photo 6.9) or a person's file
function Ca.IsPose(name) return type(name) == "string" and string.sub(string.lower(name), -11) == ".saanim.dat" end

-- the Animation Player's list (photo 4.7) as gsa1.EmoteQueue's steps (photo 8.2; src/module/bind_cast.cpp): { { src = "row" / "extra" / "event" / "file", index, play = "once" / "loop" / "hold", speed, link }, ... }.
-- Only the last step loops or holds (the game's rule and the module's): an earlier one plays once. Speed 0.25-4, blend -1 (the list's) or 0-30 pairs. nil, why for an empty list or one over 32 steps
Ca.SOURCES = { row = true, extra = true, event = true, file = true }
function Ca.StepsOf(list)
    if type(list) ~= "table" or #list == 0 then return nil, "the list is empty" end
    if #list > Ca.MAX_STEPS then return nil, string.format("at most %d steps", Ca.MAX_STEPS) end
    local out = {}
    for i, s in ipairs(list) do
        if type(s) ~= "table" or not Ca.SOURCES[s.src] or type(s.index) ~= "number" then return nil, string.format("step %d is not an animation", i) end
        local play = s.play
        if play ~= "loop" and play ~= "hold" then play = "once" end
        if (play == "loop" or play == "hold") and i < #list then play = "once" end      -- (the module's rule too: only the last step may loop or hold)
        local speed = tonumber(s.speed) or 1
        if speed ~= speed then speed = 1 end
        speed = math.min(4, math.max(0.25, speed))
        local link = tonumber(s.link)
        if link == nil or link ~= link then link = -1 end
        link = math.floor(math.min(30, math.max(-1, link)))
        out[i] = { src = s.src, index = math.floor(s.index), play = play, speed = speed, link = link }
    end
    return out
end
-- how long a list plays at speed (seconds; nil: it loops or holds at its end, so it never ends by itself). frames: a step's length in the game's 60 Hz frames (a file's at fps: photo 6.7)
function Ca.ListSeconds(list, fps)
    fps = tonumber(fps) or 60
    local t = 0
    for i, s in ipairs(list or {}) do
        if (s.play == "loop" and i == #list) or (s.play == "hold" and i == #list) then return nil end
        local frames = tonumber(s.frames) or 0
        local rate = (s.src == "file" and fps or 60) * (tonumber(s.speed) or 1)
        t = t + frames / math.max(rate, 1)
    end
    return t
end

-- the keys L and M (photo 4.2): what a press does. A member: { castState = "held" / "live" / "driven" / "posing", list = {...}, playing = bool (its list was sent and has not ended), paused = bool (held part way) }
-- L on the chosen one: "pause" while it plays Live, "resume" when paused part way, else "start" (from the start: never played, or ended); nil: it has no list. A driven member: "start" plays its list on it
function Ca.PlayAction(m)
    if not (m and m.list and #m.list > 0) then return nil end
    if m.castState == "posing" then return nil end
    if m.castState == "live" and m.playing then return "pause" end
    if m.paused then return "resume" end
    return "start"
end
-- M on everyone with a list: { { member, action }, ... }: from the start together when all are held and none is part way; else every one playing Live is held (pause), or, when none plays, every paused one
-- goes on (resume)
function Ca.PlayAllActions(members)
    local with = {}
    for _, m in ipairs(members or {}) do
        if m.list and #m.list > 0 and m.castState ~= "posing" then with[#with + 1] = m end
    end
    local out = {}
    if #with == 0 then return out end
    local anyPlaying, anyPaused = false, false
    for _, m in ipairs(with) do
        if m.castState == "live" and m.playing then anyPlaying = true end
        if m.paused then anyPaused = true end
    end
    for _, m in ipairs(with) do
        if anyPlaying then
            if m.castState == "live" and m.playing then out[#out + 1] = { m, "pause" } end
        elseif anyPaused then
            if m.paused then out[#out + 1] = { m, "resume" } end
        else
            out[#out + 1] = { m, "start" }
        end
    end
    return out
end

-- the number binds (photo 4.2): "slot1" .. "slot9" -> 1 .. 9, "slot0" -> 0; nil: another bind
function Ca.SlotOfBind(bind)
    if type(bind) ~= "string" then return nil end
    local n = string.match(bind, "^slot(%d)$")
    return n and tonumber(n) or nil
end

-- the picker (photo 4.3): the characters a cast member can be, in groups. chars: GSA1.ListedCharacters() (the "?" only once it is unlocked, and only under its "?" title); K: GSA1.Skins (the registry: every usable
-- skin, built-in and custom, read when the picker opens); superOk(e): 1c's flag, true for a custom skin that can be Super Sonic (it is offered again under "Super Sonic"). Each entry: { name, title, kind, group,
-- def, super = true for a skin made Super at once }
function Ca.PickerEntries(chars, K, superOk)
    local out = {}
    for _, c in ipairs(chars or {}) do
        local group
        if c.form == "skin" then
            local e = K and K.SKINS and K.SKINS[c.skin or c.name]
            if not (e and (not K.Usable or K.Usable(e))) then group = nil else group = "Skins" end
        elseif c.form == "question" then
            group = "?"
        elseif c.name == "supersonic" or c.form == "general" then
            group = "Super Sonic"
        elseif c.form == nil then
            group = "Characters"
        end
        if group then out[#out + 1] = { name = c.name, title = c.title, kind = c.kind, group = group, def = c } end
    end
    if K and K.SKINS and type(superOk) == "function" then
        for _, c in ipairs(chars or {}) do
            local e = c.form == "skin" and K.SKINS[c.skin or c.name]
            if e and e.custom and (not K.Usable or K.Usable(e)) and superOk(e) then
                out[#out + 1] = { name = c.name, title = (c.title or c.name) .. " (Super)", kind = c.kind, group = "Super Sonic", def = c, super = true }
            end
        end
    end
    return out
end

-- the cast's own log words for a member (the session log's "cast" lines; never a mod's value: the skin is named by its title, which is the owner's file's own name)
function Ca.Describe(m)
    if not m then return "?" end
    return string.format("%s %s", tostring(m.slot or "?"), tostring(m.title or m.name or "?"))
end
