-- G-SA1 feature "setfile", client part (1.0.0-beta2, lane b2-set; sadc docs/research/gsa1_100_set.md 7.1, 7.3, 7.5, 9, 12 with
-- its reviews; gsa1_100_b2.md 4.1, r3 section 16 item 3): the SET Files page (Q menu > Options > G-SA1 > SET Files, order
-- 251), the client's copy of the loaded SET, the events, and the public face the SET row on Character Select calls from
-- its own files (feat/sh_setrow.lua, cl_setrow.lua: lane b2-setrow).
--
-- THE PUBLIC FACE (GSA1.SetFile, client):
--   SF.List([map [, opts]])     this map's SETs (or another folder's), each { name, title, letters = { s = true, ... },
--                               files = { [letter] = { source = "own" | "workshop", map, objects, title } }, workshop = { [letter]
--                               = true }, text = "windy_hill   S K A   (Workshop: S)" }; only the files whose map line is the
--                               map (opts.all: every file of the folder). From the server's last list (SF.RequestList()).
--   SF.FileFor(kind, letters [, form])   the game's rule, pure (feat/sh_setfile.lua): own letter, else S, else nil.
--   SF.Info()                   the loaded SET: { loaded, name, letter, how, title, objects, changed, loading, map, last =
--                               { name, letter, folder } }; loaded false under No SET.
--   SF.Load(name, letter [, how])   loads that file, Replace, the map's unsaved objects kept as _unsaved.<letter>.txt first
--                               (no dialog; how "charselect" by default, "anyfile", "hand" or "next": status and log only).
--                               SF.Loading() is true from this call until GSA1SetLoaded. -> true | false, why.
--   SF.None()                   No SET (the op none): nothing loaded, every object stays (question 23's default).
--   SF.Reset()                  every object fresh (taken rings back, boxes whole, the boards back); GSA1SetLoaded after.
--   SF.Loading()                a load is under way (from a pick, or from the server's GSA1SetLoading) until GSA1SetLoaded.
--   hook GSA1SetLoading(info)   before the first object of the old SET goes (RS.7); hook GSA1SetLoaded(info) once this
--                               client has seen every object of the load (or after 5 s), also after a reset.
--   hook GSA1SetFilesPageExtra(panel)   at the end of the SET Files page: other features' rows (the SET row's three).
-- A listener asks SF.Loading() first and takes the hook only if it answered true (7.3 step 7). No code here listens to a
-- character change, and none loads on one (7.4).
GSA1 = GSA1 or {}
local SF = GSA1.SetFile
if not SF then return end

SF.cl = SF.cl or { info = { loaded = false }, entries = {}, parts = {}, loading = false, fired = {}, listed = false }
local L = SF.cl
SF.WAIT_SECONDS = 5

-- the server's words: key \t value lines (string matching only) --------------------------------------------------------
local NUMBERS = { objects = true, loadId = true, done = true, made = true, refused = true, firstLine = true, max = true,
                  ms = true, shards = true, flags = true, op = true, line = true }
local BOOLS = { loaded = true, changed = true, loading = true, on = true, reset = true, add = true }
function SF.ReadKV(s)
    local t = {}
    for line in string.gmatch(tostring(s or ""), "[^\n]+") do
        local k, v = string.match(line, "^([%w_]+)\t(.*)$")
        if k then
            if NUMBERS[k] then v = tonumber(v)
            elseif BOOLS[k] then v = v == "1" end
            t[k] = v
        end
    end
    return t
end

-- the requests ------------------------------------------------------------------------------------------------------------
function SF.Send(op, name, letter, flags, how, folder, author)
    net.Start(SF.NET.CMD)
    net.WriteUInt(op, 4)
    net.WriteString(string.sub(tostring(name or ""), 1, SF.NAME_MAX))
    net.WriteUInt(SF.LETTER_INDEX[letter or ""] or 15, 4)
    net.WriteUInt(tonumber(flags) or 0, 4)
    net.WriteUInt(SF.HOW_INDEX[how or "hand"] or 1, 3)
    net.WriteString(string.sub(tostring(folder or ""), 1, SF.MAP_MAX))
    net.WriteString(string.sub(tostring(author or ""), 1, SF.MAX_TEXT.author))
    net.SendToServer()
end
function SF.RequestList() SF.Send(SF.OP.LIST) end
function SF.RequestStatus() SF.Send(SF.OP.STATUS) end

local function map_now() return string.lower(game.GetMap() or "") end

-- the public face ---------------------------------------------------------------------------------------------------------
function SF.List(map, opts)
    map = string.lower(tostring(map or map_now()))
    opts = opts or {}
    local out = {}
    for _, e in ipairs(L.entries) do
        if e.folder == map then
            local copy = { name = e.name, folder = e.folder, title = e.title, files = {}, letters = {}, workshop = {},
                           other = {} }
            for l, f in pairs(e.files) do
                if opts.all or f.map == map then
                    copy.files[l] = f
                    copy.letters[l] = true
                    if f.source == "workshop" then copy.workshop[l] = true end
                else
                    copy.other[l] = f.map or "?"
                end
            end
            if next(copy.letters) then
                local ws = SF.LettersText(copy.workshop)
                copy.text = string.format("%s   %s%s", copy.name, SF.LettersText(copy.letters),
                    ws ~= "" and ("   (Workshop: " .. ws .. ")") or "")
                out[#out + 1] = copy
            end
        end
    end
    table.sort(out, function(a, b)
        local ua, ub = string.sub(a.name, 1, 1) == "_", string.sub(b.name, 1, 1) == "_"
        if ua ~= ub then return ub end                    -- G-SA1's own (_unsaved) last
        return a.name < b.name
    end)
    return out
end

function SF.Info()
    local I = L.info
    return { loaded = I.loaded == true, name = I.loaded and I.name or nil, letter = I.loaded and I.letter or nil,
             how = I.loaded and I.how or nil, title = I.loaded and I.title or nil, folder = I.folder, objects = I.objects or 0,
             changed = I.changed == true, loading = L.loading == true, map = I.map or map_now(), source = I.source,
             last = I.last_name and { name = I.last_name, letter = I.last_letter, folder = I.last_folder } or nil,
             loadId = I.loadId }
end

function SF.Loading() return L.loading == true end

local function start_loading()
    L.loading = true
    L.loadingSince = SysTime()
end

function SF.Load(name, letter, how)
    name = string.lower(tostring(name or ""))
    if not SF.SafeName(name) then return false, "no such SET name" end
    if not SF.IsLetter(letter) then return false, "no such character letter" end
    start_loading()
    SF.Send(SF.OP.LOAD, name, letter, SF.FLAG.CONFIRM_UNSAVED, how or "charselect", map_now())
    return true
end

function SF.None()
    SF.Send(SF.OP.NONE)
    return true
end

function SF.Reset()
    start_loading()
    SF.Send(SF.OP.RESET)
    return true
end

-- the page's own requests (by hand: the server asks before a wrong map or unsaved objects, 5 and 7.3 step 3)
function SF.PageLoad(folder, name, letter, add)
    if not (SF.SafeName(name) and SF.IsLetter(letter)) then return false end
    SF.Send(SF.OP.LOAD, name, letter, add and SF.FLAG.ADD or 0, "hand", folder or map_now())
    return true
end

-- the log (self-check lines: the owner's own file names and numbers only) ------------------------------------------------
local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("set", fmt, ...) end
end
local function say(text)
    if chat and chat.AddText then chat.AddText(Color(255, 220, 80), "G-SA1: ", Color(255, 255, 255), text) end
end

-- the messages ------------------------------------------------------------------------------------------------------------
-- the expected counts of a finished load ("gsa1_obj_ring=12 gsa1_board_on=1")
local function counts_of(s)
    local t = {}
    for cls, n in string.gmatch(tostring(s or ""), "([%w_]+)=(%d+)") do t[cls] = tonumber(n) end
    return t
end

function SF.OnInfo(t)
    local first = not L.haveInfo
    L.haveInfo = true
    local prev = L.info
    L.info = t
    -- GSA1SetLoading once per load (the server sends it before the first removal)
    if t.loading and t.loadId and not L.fired["loading" .. t.loadId] then
        L.fired["loading" .. t.loadId] = true
        start_loading()
        hook.Run("GSA1SetLoading", SF.Info())
    end
    -- a finished load or reset: GSA1SetLoaded once this client has seen its objects (or after 5 s)
    if t.done and not L.fired["loaded" .. t.done] then
        L.wait = { id = t.done, counts = counts_of(t.counts), t = SysTime(), info = t }
        SF.CheckLoaded()
    end
    if t.done and t.made and not t.reset and not L.fired["logged" .. t.done] then
        L.fired["logged" .. t.done] = true
        local file = string.format("%s.%s.txt", tostring(t.name), tostring(t.letter))
        local first_ref = t.refused and t.refused > 0 and t.firstLine and
            string.format(" (first refusal: line %d, %s)", t.firstLine, tostring(t.firstWhy or "?")) or ""
        log("SET %s: %d objects loaded, %d refused%s", file, t.made or 0, t.refused or 0, first_ref)
        local need = (t.refused or 0) > 0 and string.format(" (%d left out: %s)", t.refused, tostring(t.firstWhy or "?")) or ""
        say(string.format("Loaded %s: %d objects%s%s.", tostring(t.title or t.name), t.made or 0, need,
            t.unsaved and (", the objects that were here kept as " .. t.unsaved) or ""))
        if t.warnings and t.warnings ~= "" then say(t.warnings) end
    end
    if SF.PageRefresh then SF.PageRefresh() end
    return first
end

function SF.CheckLoaded()
    local w = L.wait
    if not w then return end
    local seen = true
    for cls, n in pairs(w.counts) do
        local have = #(ents.FindByClass(cls) or {})
        if have < n then seen = false break end
    end
    if seen or SysTime() - w.t >= SF.WAIT_SECONDS then
        L.wait = nil
        L.fired["loaded" .. w.id] = true
        L.loading = false
        hook.Run("GSA1SetLoaded", SF.Info(), w.info)
    end
end

hook.Add("Think", "gsa1_setfile", function()
    if L.wait then SF.CheckLoaded() end
    -- a load asked for that never started (refused before the server's GSA1SetLoading): not loading after 10 s
    if L.loading and not L.wait and L.loadingSince and SysTime() - L.loadingSince > 10 and not (L.info and L.info.loading) then
        L.loading = false
    end
end)

function SF.OnResult(t)
    L.result = t
    if t.kind == "ask" then
        local flag = t.ask == "map" and SF.FLAG.CONFIRM_MAP or SF.FLAG.CONFIRM_UNSAVED
        local function yes()
            SF.Send(t.op or SF.OP.LOAD, t.name, t.letter, bit.bor(tonumber(t.flags) or 0, flag), t.how or "hand", t.folder)
        end
        L.asked = { text = t.text, yes = yes }
        if Derma_Query then
            Derma_Query(tostring(t.text), "SET Files", "Load", yes, "Cancel", function() end)
        else
            print("[G-SA1] " .. tostring(t.text) .. " (gsa1_setfile_load ... yes)")
        end
        return
    end
    if t.kind == "refused" then
        if t.op == SF.OP.LOAD or t.op == SF.OP.AGAIN or t.op == SF.OP.RESET then L.loading = false end
        if (t.op == SF.OP.LOAD or t.op == SF.OP.AGAIN) and SF.SafeName(t.name) and SF.IsLetter(t.letter) then
            log("SET %s.%s.txt: refused, nothing changed (%s)", t.name, t.letter, tostring(t.why or t.text))
        end
        say(tostring(t.text))
    elseif t.kind == "ok" and t.text and t.op ~= SF.OP.LOAD and t.op ~= SF.OP.AGAIN then
        say(tostring(t.text))
    end
    if t.kind == "ok" and t.op == SF.OP.NONE then log("SET: No SET (the objects stay)") end
    if SF.PageRefresh then SF.PageRefresh() end
end

-- the list: parts of one sequence, then the lines folder \t name \t letter \t source \t map \t objects \t title
function SF.OnListPart(seq, part, last, text)
    if L.seq ~= seq then
        L.seq, L.parts = seq, {}
    end
    L.parts[part] = text
    if not last then return end
    local whole = table.concat(L.parts, "")
    L.parts = {}
    local byKey, entries = {}, {}
    for line in string.gmatch(whole, "[^\n]+") do
        local folder, name, letter, source, map, objects, title =
            string.match(line, "^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t?(.*)$")
        if folder and SF.SafeMap(folder) and SF.SafeName(name) and SF.IsLetter(letter) then
            local key = folder .. "/" .. name
            local e = byKey[key]
            if not e then
                e = { folder = folder, name = name, files = {}, title = title ~= "" and title or nil }
                byKey[key] = e
                entries[#entries + 1] = e
            end
            e.files[letter] = { source = source == "workshop" and "workshop" or "own", map = map ~= "" and map or nil,
                                objects = tonumber(objects), title = title ~= "" and title or nil }
        end
    end
    L.entries = entries
    if not L.listed then
        L.listed = true
        local here, others, ws = 0, {}, 0
        for _, e in ipairs(entries) do
            if e.folder == map_now() then
                here = here + 1
                for _, f in pairs(e.files) do
                    if f.source == "workshop" then
                        ws = ws + 1
                        break
                    end
                end
            else
                others[e.folder] = true
            end
        end
        local nother = 0
        for _ in pairs(others) do nother = nother + 1 end
        log("SET files: %d for this map (%d other maps, %d Workshop), page %d", here, nother, ws, SF.PAGE_ORDER)
    end
    if L.printList then
        L.printList = nil
        SF.PrintList()
    end
    if SF.PageRefresh then SF.PageRefresh() end
end

net.Receive(SF.NET.INFO, function() SF.OnInfo(SF.ReadKV(net.ReadString())) end)
net.Receive(SF.NET.RES, function() SF.OnResult(SF.ReadKV(net.ReadString())) end)
net.Receive(SF.NET.LIST, function()
    local seq = net.ReadUInt(16)
    local part = net.ReadUInt(8)
    local last = net.ReadBool()
    SF.OnListPart(seq, part, last, net.ReadString())
end)

hook.Add("InitPostEntity", "gsa1_setfile", function()
    SF.RequestStatus()
    SF.RequestList()
end)

-- the page ------------------------------------------------------------------------------------------------------------------
-- the status line (7.1): "gm_construct, Windy Hill, Knuckles' file (K), 240 objects, changed since saved"
function SF.StatusText()
    local I = L.info or {}
    local parts = { I.map or map_now() }
    if L.loading or I.loading then
        parts[#parts + 1] = "loading " .. tostring(I.loadingName or "a SET")
    elseif I.loaded then
        parts[#parts + 1] = tostring(I.title or I.name)
        if I.letter then
            parts[#parts + 1] = string.format("%s file (%s)", SF.LETTER_OWNER[I.letter] or "?", string.upper(I.letter))
        end
    else
        parts[#parts + 1] = "No SET"
    end
    parts[#parts + 1] = string.format("%d objects", I.objects or 0)
    if I.loaded and I.changed then parts[#parts + 1] = "changed since saved" end
    if I.loaded and I.how and SF.HOW_TITLE[I.how] then parts[#parts + 1] = SF.HOW_TITLE[I.how] end
    if I.on == false then parts[#parts + 1] = "SET files are off on this server" end
    return table.concat(parts, ", ")
end

-- the entries the page lists: this map's, then (ticked) the other maps' ("(made for gm_x)"); Workshop files unless unticked
function SF.PageEntries()
    local out = {}
    local ws = SF.cv.workshop == nil or SF.cv.workshop:GetBool()
    local others = SF.cv.othermaps ~= nil and SF.cv.othermaps:GetBool()
    for _, e in ipairs(L.entries) do
        local here = e.folder == map_now()
        if here or others then
            local letters, workshop = {}, {}
            for l, f in pairs(e.files) do
                if ws or f.source ~= "workshop" then
                    letters[l] = true
                    if f.source == "workshop" then workshop[l] = true end
                end
            end
            if next(letters) then
                local wst = SF.LettersText(workshop)
                local text = string.format("%s   %s%s%s", e.name, SF.LettersText(letters),
                    wst ~= "" and ("   (Workshop: " .. wst .. ")") or "", here and "" or ("   (made for " .. e.folder .. ")"))
                out[#out + 1] = { folder = e.folder, name = e.name, letters = letters, files = e.files, text = text,
                                  here = here }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.folder ~= b.folder then return a.folder < b.folder end
        local ua, ub = string.sub(a.name, 1, 1) == "_", string.sub(b.name, 1, 1) == "_"
        if ua ~= ub then return ub end                    -- G-SA1's own (_unsaved) last
        return a.name < b.name
    end)
    return out
end

-- the letter the "Save as the file for" combo starts on: the file on the map, the character you play, or S (7.1)
function SF.DefaultSaveLetter()
    local I = L.info or {}
    if I.loaded and SF.IsLetter(I.letter) then return I.letter end
    local C = GSA1.Char
    if C then return SF.LetterOf(C) or "s" end
    return "s"
end

-- the page's state (the controls refer to it; a refresh refills the combos)
L.page = L.page or {}
local P = L.page

local function selected_entry()
    local list = P.entries or {}
    return list[P.sel or 1]
end

-- choose a SET on the page by its name (and folder): the File combo then starts on the file your character would play
function SF.PageSelect(name, folder)
    for i, e in ipairs(P.entries or {}) do
        if e.name == name and (folder == nil or e.folder == folder) then
            P.sel, P.selKey, P.fileUser = i, e.folder .. "/" .. e.name, nil
            return true
        end
    end
    return false
end

-- the File combo: the chosen SET's letters, starting on the file your character would play (7.1: SF.FileFor on a load
-- path); a file the person picked stays picked while that SET stays chosen and has it
local function fill_files()
    local e = selected_entry()
    local key = e and (e.folder .. "/" .. e.name .. "/" .. SF.LettersText(e.letters)) or ""
    if not (e and P.fileUser and P.fileKey == key and e.letters[P.fileLetter]) then
        P.fileUser = nil
        local C = GSA1.Char
        local want = e and ((C and SF.FileFor(C, e.letters)) or (e.letters.s and "s")) or nil
        if e and not want then
            for _, l in ipairs(SF.SAVE_ORDER) do
                if e.letters[l] then want = l break end
            end
        end
        P.fileLetter = want
    end
    local combo = P.fileCombo
    if combo and (P.fileKey ~= key or P.fileShown ~= P.fileLetter) then
        if combo.Clear then combo:Clear() end
        for _, l in ipairs(SF.SAVE_ORDER) do
            if e and e.letters[l] then
                local f = e.files[l] or {}
                local text = SF.LETTER_TITLE[l] .. (f.source == "workshop" and "  (Workshop)" or "")
                if combo.AddChoice then combo:AddChoice(text, l, l == P.fileLetter) end
            end
        end
    end
    P.fileKey, P.fileShown = key, P.fileLetter
end

-- the SET combo, filled again only when the list changed (a status poll every few seconds must not undo a choice)
local function fill_sets()
    P.entries = SF.PageEntries()
    local found = nil
    if P.selKey then
        for i, e in ipairs(P.entries) do
            if e.folder .. "/" .. e.name == P.selKey then found = i break end
        end
        P.sel = found
    end
    if P.sel and P.sel > #P.entries then P.sel = nil end
    P.sel = P.sel or (#P.entries > 0 and 1 or nil)
    local sig = {}
    for i, e in ipairs(P.entries) do sig[i] = e.text end
    sig = table.concat(sig, "\n") .. "|" .. tostring(P.sel)
    local combo = P.setCombo
    if combo and sig ~= P.setSig then
        P.setSig = sig
        if combo.Clear then combo:Clear() end
        for i, e in ipairs(P.entries) do
            if combo.AddChoice then combo:AddChoice(e.text, i, i == P.sel) end
        end
        if #P.entries == 0 and combo.SetValue then combo:SetValue("(no SET saved for this map yet)") end
    end
    fill_files()
end

function SF.PageRefresh()
    if not P.built then return end
    fill_sets()
    local I = L.info or {}
    if P.noneButton and P.noneButton.SetEnabled then P.noneButton:SetEnabled(I.loaded == true and not L.loading) end
    if P.againButton and P.againButton.SetEnabled then P.againButton:SetEnabled(I.last_name ~= nil) end
    SF.PageDeleteState()
end

-- Delete only for your own file (a Workshop level's file has no Delete: checklist 11)
function SF.PageDeleteState()
    local e = selected_entry()
    local f = e and P.fileLetter and e.files[P.fileLetter]
    if P.deleteButton and P.deleteButton.SetEnabled then P.deleteButton:SetEnabled(f ~= nil and f.source == "own") end
end

function SF.PageSave()
    local name = string.lower(string.Trim(tostring(P.name or "")))
    if not SF.UserName(name) then
        say("a SET name is 1 to 48 letters, digits, _ or - (no spaces, no dots, not beginning with _)")
        return false
    end
    local letter = P.saveLetter or SF.DefaultSaveLetter()
    SF.Send(SF.OP.SAVE, name, letter, 0, "hand", map_now(), P.author or "")
    return true
end

local function do_load(add)
    local e = selected_entry()
    if not e or not P.fileLetter then
        say("choose a SET and its file first")
        return false
    end
    return SF.PageLoad(e.folder, e.name, P.fileLetter, add)
end

function SF.PageDelete()
    local e = selected_entry()
    if not e or not P.fileLetter then return false end
    local f = e.files[P.fileLetter] or {}
    if f.source == "workshop" then
        say("a Workshop level's file cannot be deleted")
        return false
    end
    local function go() SF.Send(SF.OP.DELETE, e.name, P.fileLetter, 0, "hand", e.folder) end
    if Derma_Query then
        Derma_Query(string.format("Delete %s.%s.txt?", e.name, P.fileLetter), "SET Files", "Delete", go, "Cancel", function() end)
    else
        go()
    end
    return true
end

function SF.PageNone()
    return SF.None()
end

function SF.BuildPage(panel)
    P.built = true
    P.panel = panel
    panel:Help("A SET is a list of the G-SA1 objects on this map (rings, boxes, springs, panels, Board On and Off boxes ...) "
        .. "and where they are, like the game's own level files. Save the map's objects as a SET, load one later, or share "
        .. "the file: garrysmod/data/gsa1/sets/<map>/<name>.<letter>.txt. The letter is the character's, as in the game: "
        .. "a character plays their own file of a SET, else its S file.")
    -- the status line (twice a second while the page is shown)
    local status = panel:Help(SF.StatusText())
    if status then
        local baseThink = status.Think
        status.Think = function(self)
            if baseThink then baseThink(self) end
            if RealTime() < (self.gsa1Next or 0) then return end
            self.gsa1Next = RealTime() + 0.5
            if RealTime() >= (P.nextStatus or 0) then
                P.nextStatus = RealTime() + 3
                SF.RequestStatus()
            end
            local text = SF.StatusText()
            if L.result and L.result.text and L.result.kind ~= "ask" then text = text .. "\n" .. tostring(L.result.text) end
            if text ~= self.gsa1Text and self.SetText then
                self.gsa1Text = text
                self:SetText(text)
                if self.InvalidateLayout then self:InvalidateLayout(true) end
                local parent = self.GetParent and self:GetParent()
                if IsValid(parent) and parent.InvalidateLayout then parent:InvalidateLayout() end
            end
        end
    end
    -- Save
    panel:Help("Save")
    local name = panel:TextEntry("SET name")
    if name then
        name.OnChange = function(self) P.name = self.GetValue and self:GetValue() or P.name end
        if name.SetValue and L.info and L.info.loaded and L.info.name and string.sub(L.info.name, 1, 1) ~= "_" then
            name:SetValue(L.info.name)
            P.name = L.info.name
        end
    end
    local author = panel:TextEntry("Author (optional)")
    if author then author.OnChange = function(self) P.author = self.GetValue and self:GetValue() or P.author end end
    local saveFor = panel:ComboBox("Save as the file for")
    P.saveLetter = SF.DefaultSaveLetter()
    if saveFor then
        for _, l in ipairs(SF.SAVE_ORDER) do
            if saveFor.AddChoice then saveFor:AddChoice(SF.LETTER_TITLE[l], l, l == P.saveLetter) end
        end
        saveFor.OnSelect = function(_, _, _, data) P.saveLetter = data end
    end
    panel:ControlHelp("Saving Sonic's objects as Knuckles' file is how a level gets a Knuckles version: the page then shows "
        .. "\"S K\" after its name. Saving again over a file replaces it.")
    P.saveButton = panel:Button("Save")
    -- No SET (7.5)
    panel:Help("No SET")
    panel:ControlHelp("Play freely: nothing is loaded and every object on the map stays where it is (they become your "
        .. "own objects; Save keeps them as a new SET). Utilities > Cleanup > G-SA1 objects empties the map.")
    P.noneButton = panel:Button("Play with No SET")
    -- the SETs
    panel:Help("Your SETs")
    P.setCombo = panel:ComboBox("SET")
    if P.setCombo then
        P.setCombo.OnSelect = function(_, _, _, data)
            local e = (P.entries or {})[tonumber(data) or 0]
            if e then SF.PageSelect(e.name, e.folder) end
            fill_files()
            SF.PageDeleteState()
        end
    end
    P.fileCombo = panel:ComboBox("File")
    if P.fileCombo then
        P.fileCombo.OnSelect = function(_, _, _, data)
            P.fileLetter, P.fileUser, P.fileShown = data, true, data
            SF.PageDeleteState()
        end
    end
    panel:ControlHelp("Starts on the file your character would play. Loading any file by hand plays it whoever you are.")
    P.loadButton = panel:Button("Load")
    P.addButton = panel:Button("Add to what is here")
    P.againButton = panel:Button("Load again")
    P.deleteButton = panel:Button("Delete")
    panel:ControlHelp("Load replaces the objects on the map (unsaved ones are kept as _unsaved first, and you are asked). "
        .. "Add to what is here keeps them (one undo). Load again brings back the SET loaded last, fresh. Delete removes "
        .. "your own file only.")
    panel:CheckBox("Show SETs made for other maps", "gsa1_setfile_othermaps")
    panel:ControlHelp("Their objects may float or sit inside walls here; loading one asks first.")
    panel:CheckBox("Show SETs from Workshop levels", "gsa1_setfile_workshop")
    panel:ControlHelp("Off: only your own files. A Workshop level's SET is read from the level, never changed: Save writes "
        .. "your own copy, which wins.")
    panel:Help("Server (the server's host or an admin)")
    panel:CheckBox("SET files on this server", "gsa1_sv_setfile")
    panel:ControlHelp("Off: no Save, Load or Delete.")
    panel:NumSlider("Most objects a SET may load", "gsa1_sv_setfile_max", 64, SF.MAX_RECORDS, 0)
    panel:ControlHelp("A bigger SET is refused, with its number. The game's own largest level has about 1,000 objects.")
    -- the buttons' actions (DForm:Button(text) returns the button)
    local function bind(btn, fn)
        if btn then btn.DoClick = fn end
    end
    bind(P.saveButton, function() SF.PageSave() end)
    bind(P.noneButton, function() SF.PageNone() end)
    bind(P.loadButton, function() do_load(false) end)
    bind(P.addButton, function() do_load(true) end)
    bind(P.againButton, function() SF.Send(SF.OP.AGAIN, "", nil, 0, "hand") end)
    bind(P.deleteButton, function() SF.PageDelete() end)
    -- other features' rows (the SET row's: b2-setrow), at the page's end
    hook.Run("GSA1SetFilesPageExtra", panel)
    fill_sets()
    SF.PageRefresh()
    SF.RequestList()
    SF.RequestStatus()
end

for _, cv in pairs({ "gsa1_setfile_othermaps", "gsa1_setfile_workshop" }) do
    if cvars and cvars.AddChangeCallback then
        cvars.AddChangeCallback(cv, function() if SF.PageRefresh then SF.PageRefresh() end end, "gsa1_setfile")
    end
end

GSA1.AddMenuPage(SF.PAGE_ORDER, "setfile", "SET Files", SF.BuildPage)

-- the commands (extras: every one is also on the page) -------------------------------------------------------------------
-- <name> or <name>.<letter>; without a letter: the file your character would play (save: the page's default)
local function name_letter(arg)
    arg = string.lower(tostring(arg or ""))
    local name, letter = string.match(arg, "^([%w_%-]+)%.(%a+)$")
    if name and SF.IsLetter(letter) then return name, letter end
    return arg, nil
end

function SF.PrintList()
    local list = SF.PageEntries()
    print(string.format("[G-SA1] SET files for %s: %d", map_now(), #list))
    for _, e in ipairs(list) do print("  " .. e.text) end
end

concommand.Add("gsa1_setfile_save", function(ply, cmd, args)
    local name, letter = name_letter(args and args[1])
    if not SF.UserName(name) then
        print("[G-SA1] gsa1_setfile_save <name>[.<letter>]: a name of letters, digits, _ or -")
        return
    end
    SF.Send(SF.OP.SAVE, name, letter or SF.DefaultSaveLetter(), 0, "hand", map_now(), "")
end, nil, "G-SA1: save the map's objects as a SET file: gsa1_setfile_save <name>[.<letter>]")

concommand.Add("gsa1_setfile_load", function(ply, cmd, args)
    local name, letter = name_letter(args and args[1])
    if not SF.SafeName(name) then
        print("[G-SA1] gsa1_setfile_load <name>[.<letter>] [yes]")
        return
    end
    if not letter then
        local files
        for _, e in ipairs(SF.List(map_now(), { all = true })) do if e.name == name then files = e.letters end end
        letter = SF.FileFor(GSA1.Char or 0, files or { s = true }) or "s"
    end
    local yes = args and args[2] == "yes"
    SF.Send(SF.OP.LOAD, name, letter, yes and bit.bor(SF.FLAG.CONFIRM_MAP, SF.FLAG.CONFIRM_UNSAVED) or 0, "hand", map_now())
end, nil, "G-SA1: load a SET file: gsa1_setfile_load <name>[.<letter>] [yes] (yes: load without asking first)")

concommand.Add("gsa1_setfile_list", function()
    L.printList = true
    SF.RequestList()
end, nil, "G-SA1: list this map's SET files")

concommand.Add("gsa1_setfile_none", function()
    SF.PageNone()
end, nil, "G-SA1: No SET - forget the loaded SET, keep every object on the map")
