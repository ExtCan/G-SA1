-- G-SA1 feature "setrow", client part (1.0.0-beta2, lane b2-setrow; sadc docs/research/gsa1_100_set.md 7.4, 7.5, 8.1-8.4, 12,
-- 13.1 with RS.6, RS.7, RX.1, RY.12 and [14.1av] / [14.1bl]; gsa1_100_select.md 4.9; gsa1_100_b2.md 4.1; plan100b2 r3 3.1, 3.2).
--
-- THE ROW (set 8.1: not one line of feat/cl_charselect.lua changes). A Think hook reads GSA1.CharSelect.st: a new table is a new
-- Character Select, and the row is a child panel of its panel (S.st.panel), top right, with the keyboard input off, so the focus
-- stays where the screen put it and the screen's keys (Start, Escape, Enter, the arrows, Backspace) reach it as before. The row's
-- own Think polls Tab (input.IsButtonDown; skipped when Tab is the key that opens and closes the screen, S.IsOwnKey) and the
-- controller's X (GSA1.pad.raw 0x4000; Y is the Upgrades'), and a click on the row changes it (a right click goes back); after a
-- click and after each Tab it gives the screen's panel the focus back (S.st.panel:RequestFocus(), RS.6). While the Upgrades band
-- is up (st.panel_up) or after the game's screen took a pick (st.picked) the row takes no input: a click on it goes to the screen,
-- as if the row were not there. No allocation while Character Select is closed.
--
-- A PICK (8.1, 8.3, RS.6). S.stats.picked is read when the screen opens and when it closes; it rises only in S.Finish, which calls
-- GSA1.Spawn before S.Close. The pick is taken at the first GSA1CharacterCreated ("spawned" or "switched to") after it rose, through
-- GSA1.SetFile.TakePick(C, how): the first caller does the work, a second caller (the shards' hunt) gets the same answer, whichever
-- listener runs first. A pick whose character waits for the disc (GSA1.pendingSpawn) stays armed while the spawn is pending; one
-- frame after it is not and no character came, it is gone, as is a pick that made no character. What the pick does: Keep <name> as
-- it is: nothing; No SET: the loaded SET is forgotten (GSA1.SetFile.None, the op none: every object stays), remembered on this map
-- for the session (7.5, RY.12: Character Select starts on No SET here until the map changes); a SET: the picked character's own file
-- of it, else its S file (the game's rule), loaded (Replace, unsaved objects kept as _unsaved first) or, when that file is already
-- loaded and unchanged, every object made fresh (GSA1.SetFile.Reset); a SET with no file for the picked character: Keep / No SET
-- with a sentence. With gsa1_setfile_anyfile 1 the row lists files and the one chosen is loaded whoever is picked.
--
-- A REFUSED FILE (8.3). The file the selected entry would load for the character under the cursor is read and parsed by the
-- row when it is selected (R.FileCheck, the SET files' own reader; kept until the file changes; single player and the listen
-- server's host only, where the client has the server's files): a refused one is red on the row ("windy_hill: Knuckles' own
-- file, refused at line 12"), its reason in the log, and its pick loads nothing and sends nothing (Keep / No SET, the reason in
-- the chat). Tab does not skip it, so its words are seen.
--
-- NO LOAD ON A CHARACTER SWITCH (7.4, the owner's answer 5). The only listener here on a character change is the one that hands
-- the event to TakePick (which loads only an armed pick) and says, at most once per loaded file and character, that the loaded SET
-- has a file of the new character's own: "<SET> stays as it is. It has a Knuckles file: choose it on the SET row of Character
-- Select, or Load it on the SET Files page." (RY.12, an addition). Nothing here calls GSA1.SetFile.FileFor, Load, Reset or None on
-- a switch, a respawn or a re-creation (tests/feat_setrow_test.lua checks it in the text and on every route).
--
-- SELF-CHECK LINES (the owner's log; the owner's own SET names and numbers only):
--   "setrow   self-check: row shown on Character Select (design R|S), first entry "<entry>"; a pick: no load (<entry>) | load
--    <name>.<letter>.txt | load <name>.<letter>.txt (a reset: every object fresh) | closed without a pick | ..."   (once a session)
--   "setrow   self-check: no row on Character Select (<why>)"   (once a session, when the first screen had none)
GSA1 = GSA1 or {}
local R = GSA1.SetRow
if not R then return end

local band = bit.band
local M_LEFT, M_RIGHT = MOUSE_LEFT or 107, MOUSE_RIGHT or 108

R.row = nil                     -- the open Character Select's row (nil: closed)
R.armed = nil                   -- a pick waiting for its character: { row, noPendingAt }
R.taken = nil                   -- the last pick taken: { C, answer, what, file } (a second caller of TakePick gets it)
R.noSet = R.noSet or {}         -- [map] = true: No SET chosen on this map in this session (a Lua variable, never a file)
R.said = R.said or {}           -- the self-check lines written this session
R.lineSaid = R.lineSaid or {}   -- the switch's chat line, once per loaded file and character
R.stats = R.stats or { opened = 0, shown = 0, picks = 0, loads = 0, resets = 0, nones = 0, keeps = 0, nofile = 0, refused = 0,
                       disarmed = 0, cycles = 0, focus = 0, lines = 0 }
R.REBUILD_SECONDS = 0.5

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("setrow", fmt, ...) end
end
local function say(text)
    if GSA1.Chat then GSA1.Chat("%s", text)
    elseif chat and chat.AddText then chat.AddText(Color(255, 220, 80), "G-SA1: ", Color(255, 255, 255), text) end
end
local function map_now() return string.lower(game.GetMap() or "") end
local function key_down(code)
    return input ~= nil and input.IsButtonDown ~= nil and input.IsButtonDown(code) == true
end
local function pad_raw()
    local p = GSA1.pad
    if p and p.connected then return tonumber(p.raw) or 0 end
    return 0
end
local function index_of(entries, key)
    for i, e in ipairs(entries or {}) do if e.key == key then return i end end
    return nil
end

-- the character under the cursor: the entry its slot plays (a skin shown on Up / Down too), and its button's title
local function cursor(st)
    local S = GSA1.CharSelect
    local slot = st.slot
    local name = S.EntryName and S.EntryName(slot) or (S.EntryOf and S.EntryOf(slot))
    local _, def = GSA1.KindByName(name)
    local title = S.SlotTitle and S.SlotTitle(slot) or (def and def.title)
    return def, title, name
end

local function setting(cv, default)
    if cv == nil then return default end
    return cv:GetBool()
end

-- G-SA1 objects on the map now: the server's count of the last SET message, or the objects this client tracks if more
local function objects_here(info)
    local n = tonumber(info.objects) or 0
    local O = GSA1.Objects
    if O and type(O.tracked) == "table" then
        local k = 0
        for _ in pairs(O.tracked) do k = k + 1 end
        if k > n then n = k end
    end
    return n
end

-- A REFUSED FILE IS RED BEFORE THE PICK (8.3: "the row reads and parses a file when it is selected (a small cost, at most the
-- 18 ms above, on selection only)"). The file the selected entry would load for the character under the cursor is found as the
-- server finds it (your own copy in garrysmod/data/gsa1/sets/<map>/, else a Workshop level's data_static copy), read, and
-- parsed by the SET files' own reader (GSA1.SetFile.Parse, with the server's cap of objects), and its map line compared with
-- this map, as the server's load does (feat/sv_setfile.lua SF.Load). Kept by file, size and time, so a file is read again only
-- when it changed. Only where this client has the server's files (single player, the listen server's host); elsewhere nothing
-- is read and the server's own word comes at the pick. -> nil (loads, or not known here) | { why, line } (refused)
R.checks = R.checks or {}       -- [where .. ":" .. path] = { size, time, refused = false | { why, line } }
R.reads = R.reads or 0          -- files read and parsed by the row (a count for the tests)
local function shares_files()
    if game and game.SinglePlayer and game.SinglePlayer() then return true end
    local ply = LocalPlayer and LocalPlayer()
    return IsValid(ply) and ply.IsListenServerHost ~= nil and ply:IsListenServerHost() == true
end
local function locate(F, folder, name, letter)
    local own, static = F.MapDir(folder)
    local fname = F.FileName(name, letter)
    if not (own and fname) then return nil end
    if file.Exists(own .. "/" .. fname, "DATA") then return own .. "/" .. fname, "DATA", fname end
    if static and file.Exists(static .. "/" .. fname, "GAME") then return static .. "/" .. fname, "GAME", fname end
    return nil
end
function R.FileCheck(name, letter)
    local F = GSA1.SetFile
    if not (F and F.Parse and F.MapDir and F.FileName) or not shares_files() then return nil end
    local map = map_now()
    local path, where, fname = locate(F, map, name, letter)
    if not path then return nil end
    local size = tonumber(file.Size(path, where)) or -1
    local time = file.Time and tonumber(file.Time(path, where)) or 0
    local key = where .. ":" .. path
    local c = R.checks[key]
    if c and c.size == size and c.time == time then return c.refused or nil end
    local refused = false
    if size > (F.MAX_BYTES or 1048576) then
        refused = { why = string.format("the file is %d bytes (at most %d)", size, F.MAX_BYTES or 1048576) }
    else
        local text = file.Read(path, where)
        R.reads = R.reads + 1
        if text then
            -- (the reader never raises an error by design; if it ever did, the file is "not known here" and the server decides)
            local ok, set, why, line = pcall(F.Parse, text, { max = F.MaxObjects and F.MaxObjects() or nil })
            if not ok then
                log("%s could not be checked on Character Select (%s): the server decides at the pick", fname, tostring(set))
            elseif not set then
                refused = { why = tostring(why), line = tonumber(line) }
            elseif set.head and set.head.map ~= map then
                refused = { why = string.format("it was made for %s, not this map", tostring(set.head.map)) }
            end
        end
    end
    R.checks[key] = { size = size, time = time, refused = refused }
    if refused then
        log("%s is refused (%s): the SET row on Character Select shows it in red, and a pick of it loads nothing", fname,
            refused.why)
    end
    return refused or nil
end

-- the refusal of the file the selected entry would load for this character (only a load reads a file: Keep, No SET and a reset
-- read none), or nil
local function selected_refusal(row, e, def)
    if not (e and (e.kind == "set" or e.kind == "file")) then return nil end
    local act = R.PickAction(e, row.info, def, map_now())
    if act.op ~= "load" then return nil end
    return R.FileCheck(act.name, act.letter)
end

-- the row's entries and its selection, from the SET files' public face (GSA1.SetFile.Info, .List: the server's last word)
local function build(row)
    local F = GSA1.SetFile
    local info = (F and F.Info and F.Info()) or { loaded = false }
    local sets = (F and F.List and F.List(map_now())) or {}
    local on = setting(R.cv.pick, true)
    local workshop = F and F.cv and F.cv.workshop
    local entries = on and R.Entries(info, sets, { anyfile = setting(R.cv.anyfile, false), workshop = setting(workshop, true) })
        or {}
    local cur = row.entries and row.sel and row.entries[row.sel]
    row.entries, row.info, row.off = entries, info, not on
    if #entries == 0 then
        row.sel = nil
        return
    end
    local sel = row.moved and cur and index_of(entries, cur.key) or nil
    if not sel then
        local def = cursor(row.st)
        sel = R.FirstIndex(entries, info, { objects = objects_here(info), noSetHere = R.noSet[map_now()] == true,
                                            autopick = setting(R.cv.autopick, true), def = def })
        row.moved = false
    end
    row.sel = sel
    row.dirty = true
end

-- the words for the selected entry and the character under the cursor (only when one of them changed)
local function words(row, force)
    local st = row.st
    local def, title, name = cursor(st)
    if not force and not row.dirty and name == row.wordsName and st.slot == row.wordsSlot then return end
    row.wordsName, row.wordsSlot, row.dirty = name, st.slot, false
    row.who = { def = def, title = title }
    local e = row.entries[row.sel or 0]
    if not e then
        row.text, row.red, row.line, row.refusal = nil, false, nil, nil
        return
    end
    row.refusal = selected_refusal(row, e, def)
    local text, red = R.Label(e, row.info, row.who, row.refusal)
    row.text, row.red = text, red
    row.line = "SET: " .. text
end
R.Words = words

-- the screen's panel gets the focus back (its keys come through OnKeyCodePressed, which needs it: RS.6)
local function refocus(row)
    local p = row.st and row.st.panel
    if IsValid(p) and p.RequestFocus then
        p:RequestFocus()
        R.stats.focus = R.stats.focus + 1
    end
end

-- the next entry (dir 1) or the one before (-1), skipping a SET with no file for the character under the cursor (8.2)
function R.Cycle(row, dir, how)
    local n = #(row.entries or {})
    if n == 0 then return end
    words(row)
    local i = row.sel or 1
    for _ = 1, n do
        i = (i - 1 + dir) % n + 1
        if R.Playable(row.entries[i], row.who) then break end
    end
    row.sel, row.moved, row.dirty, row.how = i, true, true, how
    R.stats.cycles = R.stats.cycles + 1
    words(row)
end

-- the row takes no input now: the Upgrades band is up, or the game's screen took a pick (the pose plays)
local function blocked(row)
    local st = row.st
    return st.panel_up == true or st.panelEnding == true or st.picked ~= nil or #(row.entries or {}) == 0
end

-- the row's own Think (vgui runs it every frame while the screen is open): the words, Tab and X
function R.RowThink(row)
    local S = GSA1.CharSelect
    if row ~= R.row or not S or S.st ~= row.st then return end
    words(row)
    local tab = key_down(R.KEY_TAB)
    local x = band(pad_raw(), R.PAD_X) ~= 0
    if not blocked(row) then
        if tab and not row.tabWas and not (S.IsOwnKey and S.IsOwnKey(R.KEY_TAB)) then
            R.Cycle(row, 1, "Tab")
            refocus(row)
        end
        if x and not row.xWas then R.Cycle(row, 1, "X") end
    end
    row.tabWas, row.xWas = tab, x
end

-- a click on the row: left the next entry, right the one before; anything else (or while the row takes no input) goes to the
-- screen as if the row were not there
function R.OnMouse(row, code)
    local S = GSA1.CharSelect
    local p = row.st and row.st.panel
    local mine = (code == M_LEFT or code == M_RIGHT) and not blocked(row) and not (S and S.IsOwnKey and S.IsOwnKey(code))
    if not mine then
        if IsValid(p) and p.OnMousePressed then p:OnMousePressed(code) end
        return false
    end
    R.Cycle(row, code == M_RIGHT and -1 or 1, "click")
    refocus(row)
    return true
end

-- the row's look: a dark box, the entry in white (red: no file for the character under the cursor, or a file the row found
-- refused: 8.3), the hint in grey
local COL_BACK, COL_TEXT, COL_RED, COL_HINT = Color(6, 6, 24, 215), Color(255, 255, 255, 255), Color(255, 80, 80, 255),
    Color(190, 190, 210, 255)
local font_size = nil
local function fonts(h)
    local size = math.max(13, math.floor(h * 0.56))
    if font_size == size then return end
    font_size = size
    if surface and surface.CreateFont then
        surface.CreateFont("GSA1SetRow", { font = "Arial", size = size, weight = 700, antialias = true })
        surface.CreateFont("GSA1SetRowHint", { font = "Arial", size = math.max(11, math.floor(size * 0.8)), weight = 500,
            antialias = true })
    end
end

function R.Paint(row, w, h)
    if not row.line then return end
    fonts(h)
    draw.RoundedBox(math.floor(h / 4), 0, 0, w, h, COL_BACK)
    local pad = math.floor(h * 0.4)
    draw.SimpleText(row.line, "GSA1SetRow", pad, h / 2, row.red and COL_RED or COL_TEXT, TEXT_ALIGN_LEFT or 0,
        TEXT_ALIGN_CENTER or 1)
    draw.SimpleText(R.HINT, "GSA1SetRowHint", w - pad, h / 2, COL_HINT, TEXT_ALIGN_RIGHT or 2, TEXT_ALIGN_CENTER or 1)
end

-- the row's place: top right of the screen's panel, clear of the bottom bar and of the Upgrades band on the left
local function place(row)
    local p, parent = row.panel, row.st.panel
    if not (IsValid(p) and IsValid(parent)) then return end
    local W, H = parent:GetWide(), parent:GetTall()
    local h = math.max(26, math.floor(H / 24))
    local w = math.floor(W * 0.36)
    if surface and surface.SetFont and surface.GetTextSize and row.line then
        fonts(h)
        surface.SetFont("GSA1SetRow")
        local tw = surface.GetTextSize(row.line) or 0
        surface.SetFont("GSA1SetRowHint")
        local hw = surface.GetTextSize(R.HINT) or 0
        w = math.max(w, tw + hw + math.floor(h * 1.6))
    end
    w = math.min(w, math.floor(W * 0.62))
    local x, y = W - w - math.floor(W * 0.015), math.floor(H * 0.015)
    if row.px ~= x or row.py ~= y or row.pw ~= w or row.ph ~= h then
        row.px, row.py, row.pw, row.ph = x, y, w, h
        p:SetPos(x, y)
        p:SetSize(w, h)
    end
end

local function make_panel(row)
    local parent = row.st.panel
    if not IsValid(parent) then return nil end
    local p = vgui.Create("DPanel", parent)
    if not p then return nil end
    p:SetKeyboardInputEnabled(false)
    p:SetMouseInputEnabled(true)
    if p.SetCursor then p:SetCursor("hand") end
    p.Paint = function(self, w, h) R.Paint(row, w, h) end
    p.Think = function() R.RowThink(row) end
    p.OnMousePressed = function(self, code) R.OnMouse(row, code) end
    p.OnMouseWheeled = function(self, delta)
        local pp = row.st.panel
        if IsValid(pp) and pp.OnMouseWheeled then pp:OnMouseWheeled(delta) end
    end
    row.panel = p
    return p
end

local function remove_panel(row)
    if IsValid(row.panel) then row.panel:Remove() end
    row.panel = nil
end

-- the self-check line, once a session: the first screen that showed the row, its first entry and what its pick did
function R.SelfCheck(row)
    if row.shownFirst then
        if R.said.shown or not row.outcome then return end
        R.said.shown = true
        log("self-check: row shown on Character Select (design %s), first entry \"%s\"; a pick: %s", tostring(row.shownDesign),
            row.shownFirst, row.outcome)
    elseif not R.said.norow and not R.said.shown then
        R.said.norow = true
        log("self-check: no row on Character Select (%s)", row.off and "\"Offer SETs on Character Select\" is off" or
            "no SET saved for this map and none loaded")
    end
end

-- the screen opened: its row
function R.OpenRow(st)
    local S = GSA1.CharSelect
    local row = { st = st, picked0 = S.stats and S.stats.picked or 0, design = st.design, nextBuild = 0 }
    row.tabWas, row.xWas = key_down(R.KEY_TAB), band(pad_raw(), R.PAD_X) ~= 0   -- (what is held at the open counts once released)
    R.row = row
    R.stats.opened = R.stats.opened + 1
    return row
end

-- every frame while the screen is open: the entries again every half second (until a pick), the panel made or removed
function R.KeepRow(row)
    local st = row.st
    if not (st.picked ~= nil or row.consumed) and SysTime() >= row.nextBuild then
        row.nextBuild = SysTime() + R.REBUILD_SECONDS
        build(row)
    end
    if #(row.entries or {}) > 0 then
        if not IsValid(row.panel) then
            make_panel(row)
            words(row, true)
        end
        if not row.shownFirst and row.text then
            row.shownFirst, row.shownDesign = row.text, st.design or "?"
            R.stats.shown = R.stats.shown + 1
        end
        place(row)
    elseif row.panel then
        remove_panel(row)
    end
end

-- the screen closed: a pick not taken yet waits for its character while the spawn is pending, else it is gone
function R.CloseRow(row)
    remove_panel(row)
    if R.row == row then R.row = nil end
    local S = GSA1.CharSelect
    local picked = S and S.stats and (S.stats.picked or 0) > row.picked0
    if picked and not row.consumed then
        if GSA1.pendingSpawn then
            R.armed = { row = row }
            log("pick armed: it is taken when %s comes up (the disc is loading)", tostring(GSA1.pendingSpawn))
            return
        end
        R.Disarm(row, "the pick made no character: nothing loaded")
        return
    end
    if not picked then row.outcome = row.outcome or "closed without a pick" end
    R.SelfCheck(row)
end

function R.Disarm(row, why)
    if R.armed and R.armed.row == row then R.armed = nil end
    row.consumed = true
    row.outcome = row.outcome or why
    R.stats.disarmed = R.stats.disarmed + 1
    log("pick gone: %s", why)
    R.SelfCheck(row)
end

-- an armed pick lasts while the spawn is pending; one frame after it is not, and no character came, it is gone (RS.6)
function R.ArmedThink()
    local a = R.armed
    if GSA1.pendingSpawn then
        a.noPendingAt = nil
        return
    end
    if not a.noPendingAt then
        a.noPendingAt = FrameNumber()
        return
    end
    if FrameNumber() > a.noPendingAt then R.Disarm(a.row, "the pending spawn made no character: nothing loaded") end
end

local function think()
    local S = GSA1.CharSelect
    local st = S and S.st
    local row = R.row
    if st == nil and row == nil and R.armed == nil then return end       -- (closed: nothing to do, nothing allocated)
    if row and row.st ~= st then
        R.CloseRow(row)
        row = nil
    end
    if st and not row then row = R.OpenRow(st) end
    if row then R.KeepRow(row) end
    if R.armed then R.ArmedThink() end
end
hook.Add("Think", "gsa1_setrow", GSA1.Guard and GSA1.Guard("SetRow", think) or think)

-- No SET chosen on this map (the row's entry, the SET Files page's "Play with No SET", gsa1_setfile_none): remembered (7.5)
function R.RememberNoSet()
    local m = map_now()
    if not R.noSet[m] then log("No SET chosen on %s: Character Select starts on No SET here until the map changes", m) end
    R.noSet[m] = true
end
local function wrap_none()
    local F = GSA1.SetFile
    if not (F and F.None) or F.None == R.wrappedNone then return end
    local base = F.None
    R.wrappedNone = function(...)
        R.RememberNoSet()
        return base(...)
    end
    F.None = R.wrappedNone
end
wrap_none()

-- THE PICK -------------------------------------------------------------------------------------------------------------------------
-- the pick that a new character may take: the open screen's (picked rose, not taken yet) or the armed one; only a spawn or a switch
-- ("spawned", "switched to": S.Finish's GSA1.Spawn) takes it, never a respawn or a re-creation
local function pick_row(how)
    if how ~= "spawned" and how ~= "switched to" then return nil end
    local S = GSA1.CharSelect
    local row = R.row
    if row and not row.consumed and S and S.stats and (S.stats.picked or 0) > row.picked0 then
        if R.armed and R.armed.row ~= row then R.armed = nil end         -- (a newer pick replaces an older armed one)
        return row
    end
    local a = R.armed
    if a and not a.row.consumed then return a.row end
    return nil
end

-- the pick's work (8.3): -> answer ("load" | "no load"), what, file
local function do_pick(row, C)
    local F = GSA1.SetFile
    local e = row.entries and row.entries[row.sel or 0]
    local info = (F and F.Info and F.Info()) or { loaded = false }
    local def = C and (C.def or C) or nil
    local act = R.PickAction(e, info, def, map_now())
    if act.op == "load" then
        -- 8.3: the file is read and parsed again here (kept unless it changed since it was selected); refused: nothing loads
        local refusal = R.FileCheck(act.name, act.letter)
        if refusal then act = R.Refused(act, info, refusal) end
    end
    local who = tostring(C and C.title or "?")
    R.stats.picks = R.stats.picks + 1
    if act.op == "keep" then
        R.stats.keeps = R.stats.keeps + 1
        row.outcome = string.format("no load (%s)", info.loaded and R.KeepText(info) or "No SET")
        log("pick: %s, %s", who, row.outcome)
        return "no load", "keep"
    end
    if act.op == "none" then
        R.stats.nones = R.stats.nones + 1
        if act.forget and F and F.None then F.None() else R.RememberNoSet() end
        row.outcome = "no load (No SET)"
        log("pick: %s, No SET%s", who, act.forget and string.format(" (%s forgotten, every object stays)",
            R.SetTitle(info.name, info.title)) or "")
        return "no load", "none"
    end
    if act.op == "nofile" then
        R.stats.nofile = R.stats.nofile + 1
        say(act.sentence)
        row.outcome = string.format("no load (%s)", act.sentence)
        log("pick: %s, %s", who, act.sentence)
        return "no load", "no file"
    end
    if act.op == "refused" then
        R.stats.refused = R.stats.refused + 1
        say(act.sentence)
        row.outcome = string.format("no load (%s refused: %s)", tostring(act.file), act.why)
        log("pick: %s, %s", who, row.outcome)
        return "no load", "refused"
    end
    if act.op == "reset" then
        R.stats.resets = R.stats.resets + 1
        if F and F.Reset then F.Reset() end
        R.noSet[map_now()] = nil
        row.outcome = string.format("load %s (a reset: every object fresh)", act.file)
        log("pick: %s, %s", who, row.outcome)
        return "load", "reset", act.file
    end
    local ok, why = false, "this G-SA1 has no SET files"
    if F and F.Load then ok, why = F.Load(act.name, act.letter, act.how) end
    if not ok then
        R.stats.refused = R.stats.refused + 1
        say(string.format("%s could not be loaded: %s", act.file, tostring(why)))
        row.outcome = string.format("no load (%s refused: %s)", act.file, tostring(why))
        log("pick: %s, %s", who, row.outcome)
        return "no load", "refused"
    end
    R.stats.loads = R.stats.loads + 1
    R.noSet[map_now()] = nil
    row.outcome = string.format("load %s", act.file)
    log("pick: %s, %s (%s)", who, row.outcome, act.how == "anyfile" and "any file, whoever plays" or "the game's rule")
    return "load", "load", act.file
end

-- GSA1.SetFile.TakePick(C, how): the pick's load request, once (set 8.1 RS.6). The first caller for a new character does the work;
-- a second caller for the same character gets the same answer. -> "load" | "no load", what ("load", "reset", "keep", "none",
-- "no file", "refused", "no pick"), the file ("<name>.<letter>.txt") when it loads. A switch, a respawn or a re-creation with no
-- armed pick: "no load", "no pick" (nothing is sent).
local function take_pick(C, how)
    if C ~= nil and R.taken and R.taken.C == C then return R.taken.answer, R.taken.what, R.taken.file end
    local row = pick_row(how)
    if not row then return "no load", "no pick" end
    row.consumed = true
    if R.armed and R.armed.row == row then R.armed = nil end
    local answer, what, file = do_pick(row, C)
    R.taken = { C = C, answer = answer, what = what, file = file }
    R.SelfCheck(row)
    return answer, what, file
end
if GSA1.SetFile then GSA1.SetFile.TakePick = take_pick end
R.TakePick = take_pick

-- THE SWITCH'S CHAT LINE (7.4, RY.12): the loaded SET stays; if it has a file of the new character's own, one line says so, once per
-- loaded file and character. Reads the loaded SET's letters only; never a load.
local function article(name)
    if string.find(name, "^[AEIOU]") then return "an" end
    return "a"
end
function R.SwitchLine(C, how, old, answer, what)
    if how ~= "switched to" and how ~= "spawned" then return end
    if answer == "load" or (what ~= "no pick" and what ~= "keep") then return end
    local F = GSA1.SetFile
    if not (C and F and F.Info and F.List and F.LetterOf) then return end
    local info = F.Info()
    if not info.loaded or info.loading then return end
    local own = F.LetterOf(C.def or C)
    if not own or own == info.letter then return end
    local letters = nil
    for _, s in ipairs(F.List(info.folder or map_now(), { all = true })) do
        if s.name == info.name then letters = s.letters end
    end
    if not (letters and letters[own]) then return end
    local key = string.format("%s.%s.%s>%s", tostring(info.name), tostring(info.letter), tostring(info.loadId), own)
    if R.lineSaid[key] then return end
    R.lineSaid[key] = true
    local who = (F.KIND_NAME or {})[(F.LETTER_INDEX or {})[own] or -1] or string.upper(own)
    local title = R.SetTitle(info.name, info.title)
    say(string.format("%s stays as it is. It has %s %s file: choose it on the SET row of Character Select, or Load it on the "
        .. "SET Files page.", title, article(who), who))
    R.stats.lines = R.stats.lines + 1
    log("switch to %s: %s.%s.txt stays loaded; its %s file (%s.%s.txt) named in the chat", tostring(C.title or who),
        tostring(info.name), tostring(info.letter), who, tostring(info.name), own)
end

-- the one listener on a character change: hands it to TakePick (a load only for an armed pick) and to the chat line
local function on_created(C, how, old)
    local answer, what = GSA1.SetFile.TakePick(C, how)
    R.SwitchLine(C, how, old, answer, what)
end
if GSA1.SetFile then
    hook.Add("GSA1CharacterCreated", "gsa1_setrow", GSA1.Guard and GSA1.Guard("SetRowCreated", on_created) or on_created)
end

-- THE SET FILES PAGE's rows (Q menu > Options > G-SA1 > SET Files, through its hook GSA1SetFilesPageExtra: feat/cl_setfile.lua) ---------
function R.BuildPage(panel)
    panel:Help("Character Select's SET row")
    panel:CheckBox("Offer SETs on Character Select", "gsa1_setfile_pick")
    panel:ControlHelp("A small SET row at the top right of Character Select. Tab, X on the controller or a click changes it (a right "
        .. "click goes back). \"Keep <the SET> as it is\" keeps what is loaded whoever you pick; \"No SET\" loads nothing and "
        .. "keeps every object; a SET loads its file for the character you pick. Switching character never changes the SET. "
        .. "Off: no row, and choosing a character loads nothing.")
    panel:CheckBox("Choose a level's own SET for me when nothing is placed", "gsa1_setfile_autopick")
    panel:ControlHelp("Off: Character Select starts on No SET")
    panel:CheckBox("Choose any character's file, whoever you play", "gsa1_setfile_anyfile")
    panel:ControlHelp("Off: each character plays their own file of a SET, else its S file, as in the game. On: the row lists every "
        .. "file, and the one you choose is played whoever you pick.")
end
hook.Add(R.HOOK_PAGE, "gsa1_setrow", function(panel) R.BuildPage(panel) end)
