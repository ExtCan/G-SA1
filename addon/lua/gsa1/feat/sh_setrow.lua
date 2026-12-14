-- G-SA1 feature "setrow", shared part (both realms; 1.0.0-beta2, lane b2-setrow; sadc docs/research/gsa1_100_set.md 7.4, 7.5,
-- 8.1-8.4, 12, 13.1 with its reviews RS.6, RX.1, RY.12 and [14.1av] / [14.1bl]; gsa1_100_select.md 4.9; gsa1_100_b2.md 4.1;
-- plan100b2 r3 section 3.1 r3-b-set, D-R3.1).
--
-- The owner (rounds plan 14.1au 6): "You can load a SET file manually OR you can select a SET file to load when you choose a
-- character." (14.1bl 5): "Switching from Sonic to Knuckles mid-SET should keep Sonic's SET. There should be the option to not
-- use a SET just randomly spawning stuff and playing around."
--
-- The SET row is a small line at the top right of Character Select: "SET: <entry>   (Tab or X to change)". Its entries are
-- "Keep <name> as it is" (only while a SET is loaded), "No SET" (always), then this map's SETs (or, with "Choose any character's
-- file, whoever you play", their files). It lives in these two files only: feat/cl_charselect.lua and feat/sh_charselect.lua get
-- no line (master D2), and the SET files' own files (feat/*_setfile.lua, lane b2-set) are only called through their public face.
-- This file is pure: the three settings and the rules of 8.2 / 8.3 as functions (no engine call, no state):
--   R.Entries(info, sets, opts)        the row's entries ({} = no row: no SET saved for this map and none loaded)
--   R.FirstIndex(entries, info, ctx)   which entry is selected at first (8.2's list, with No SET remembered: 7.5, RY.12)
--   R.Label(e, info, who [, refusal])  an entry's words, for the character under the cursor (who = { def, title }), and
--                                      whether they are red (a SET with no file for that character, or a file the row read
--                                      and found refused: 8.3)
--   R.Playable(e, who)                 Tab stops on this entry while that character is under the cursor
--   R.PickAction(e, info, def, map)    what a pick of this entry does for the picked character (def): keep, none, reset,
--                                      load, or "no file" (falls back to Keep / No SET with a sentence)
--   R.Refused(act, info, refusal)      a load whose file the row found refused (8.3): nothing loads, Keep / No SET with the
--                                      sentence (feat/cl_setrow.lua reads and parses the file: R.FileCheck)
-- The game's rule (the character's own file, else S, else none) is GSA1.SetFile.FileFor (feat/sh_setfile.lua): the row only
-- reads the cursor with it; a load comes only from a pick (feat/cl_setrow.lua's armed pick, through GSA1.SetFile.TakePick).
-- A file the selected entry would load is read and parsed by the row when it is selected (8.3, feat/cl_setrow.lua's
-- R.FileCheck with the SET files' own reader GSA1.SetFile.Parse): a refused one is red before the pick, and its pick loads
-- nothing (R.Refused).
-- No character switch ever loads a SET (7.4): nothing here or in cl_setrow.lua listens to a character change to load.
GSA1 = GSA1 or {}
GSA1.SetRow = GSA1.SetRow or {}
local R = GSA1.SetRow

R.PAD_X = 0x4000                -- the controller's X (XInput, GSA1.pad.raw; READ cl_pad.lua:122): the row's button (Y is the Upgrades')
R.KEY_TAB = KEY_TAB or 67
R.HINT = "(Tab or X to change)"
R.HOOK_PAGE = "GSA1SetFilesPageExtra"

-- the settings (set 12): each with its control on Q menu > Options > G-SA1 > SET Files (feat/cl_setrow.lua, through the page's
-- hook GSA1SetFilesPageExtra) -----------------------------------------------------------------------------------------------------
R.cv = R.cv or {}
R.cv.pick = GSA1.ConVar("gsa1_setfile_pick", 1, "Character Select: show the SET row at the top right (Tab or X on the "
    .. "controller changes it); 0 = no row, and choosing a character loads nothing", 0, 1)
R.cv.autopick = GSA1.ConVar("gsa1_setfile_autopick", 1, "Character Select: on a map with nothing placed and a SET named "
    .. "default (or only one SET), the row starts on that SET. Off: Character Select starts on No SET", 0, 1)
R.cv.anyfile = GSA1.ConVar("gsa1_setfile_anyfile", 0, "Character Select: 1 = the SET row lists every file of a SET and the one "
    .. "you choose is played whoever you pick; 0 = each character plays their own file of a SET, else its S file (the game's "
    .. "rule)", 0, 1)

local function SF() return GSA1.SetFile or {} end

-- a SET's shown name: its title (the file's name line), else its file name
local function set_title(name, title)
    if type(title) == "string" and title ~= "" then return title end
    return tostring(name or "?")
end
R.SetTitle = set_title

-- the words of "Keep <name> as it is"
function R.KeepText(info)
    return string.format("Keep %s as it is", set_title(info and info.name, info and info.title))
end

-- the letters of a list entry a person may play: every file of this map's SET, the Workshop's only with gsa1_setfile_workshop
local function letters_of(s, workshop)
    local out, any = {}, false
    for l in pairs(s.letters or {}) do
        if workshop ~= false or not (s.workshop and s.workshop[l]) then
            out[l] = true
            any = true
        end
    end
    return out, any
end

-- the row's entries. info: GSA1.SetFile.Info(); sets: GSA1.SetFile.List(map) (this map's SETs, each { name, title, letters,
-- workshop }); opts: { anyfile = bool, workshop = bool }. Each entry: { key, kind = "keep" | "none" | "set" | "file", name,
-- title, letters (set), letter (file) }. {} when there is nothing to choose (no SET saved for this map and none loaded): no row
function R.Entries(info, sets, opts)
    info, sets, opts = info or {}, sets or {}, opts or {}
    local out = {}
    if info.loaded then
        out[#out + 1] = { key = "keep", kind = "keep", name = info.name, title = info.title }
    end
    out[#out + 1] = { key = "none", kind = "none" }
    local order = (SF().SAVE_ORDER) or { "s", "m", "k", "a", "e", "b", "eg", "ti", "l" }
    local nsets = 0
    for _, s in ipairs(sets) do
        local letters, any = letters_of(s, opts.workshop)
        if any and type(s.name) == "string" then
            nsets = nsets + 1
            if opts.anyfile then
                for _, l in ipairs(order) do
                    if letters[l] then
                        out[#out + 1] = { key = "file:" .. s.name .. "." .. l, kind = "file", name = s.name, title = s.title,
                                          letter = l, letters = letters }
                    end
                end
            else
                out[#out + 1] = { key = "set:" .. s.name, kind = "set", name = s.name, title = s.title, letters = letters }
            end
        end
    end
    if nsets == 0 and not info.loaded then return {} end
    return out
end

local function index_of(entries, key)
    for i, e in ipairs(entries) do if e.key == key then return i end end
    return nil
end

-- the file a character plays of a SET entry by the game's rule (nil: none); def = a character entry (kind, form) or a kind
local function rule_file(e, def)
    local f = SF().FileFor
    if not (f and def ~= nil) then return nil end
    return f(def, e.letters)
end
R.RuleFile = rule_file

-- which entry is selected at first (8.2 [14.1bl]): a SET loaded: Keep, whoever is under the cursor; objects on the map and no
-- SET loaded: No SET; No SET chosen on this map in this session: No SET (7.5, RY.12); nothing placed and a SET named default,
-- or exactly one SET (G-SA1's own _unsaved does not count): that SET (off with gsa1_setfile_autopick 0); otherwise No SET.
-- ctx: { objects = n, noSetHere = bool, autopick = bool, def = the character under the cursor (for a file entry) }
function R.FirstIndex(entries, info, ctx)
    info, ctx = info or {}, ctx or {}
    if #entries == 0 then return nil end
    if info.loaded then return index_of(entries, "keep") or 1 end
    local none = index_of(entries, "none") or 1
    if (tonumber(ctx.objects) or 0) > 0 then return none end
    if ctx.noSetHere then return none end
    if ctx.autopick == false then return none end
    local names, seen, default = {}, {}, nil
    for _, e in ipairs(entries) do
        if (e.kind == "set" or e.kind == "file") and not seen[e.name] then
            seen[e.name] = true
            if string.sub(e.name, 1, 1) ~= "_" then names[#names + 1] = e.name end
            if e.name == "default" then default = e.name end
        end
    end
    local pick = default or (#names == 1 and names[1]) or nil
    if not pick then return none end
    -- (with every file listed: the file the character under the cursor would play by the game's rule, else the SET's first)
    local firstFile, ruleFile, want = nil, nil, nil
    for i, e in ipairs(entries) do
        if e.name == pick then
            if e.kind == "set" then return i end
            if e.kind == "file" then
                firstFile = firstFile or i
                if want == nil then want = rule_file(e, ctx.def) or false end
                if want and want == e.letter then ruleFile = i end
            end
        end
    end
    return ruleFile or firstFile or none
end

-- a refused file's words after the entry's (8.3): ", refused at line 12" (or ", refused" when the refusal has no line)
local function refused_words(refusal)
    local line = type(refusal) == "table" and tonumber(refusal.line) or nil
    if line then return string.format(", refused at line %d", line) end
    return ", refused"
end
R.RefusedWords = refused_words

-- an entry's words for the character under the cursor. who = { def = the entry the slot plays, title = its button's title };
-- refusal = { why, line } when the file this entry would load was read and refused (8.3), else nil.
-- -> text, red (a SET with no file for that character: Tab skips it while that character is under the cursor; or a refused
-- file: red, not skipped, so its words are seen), letter (the file that character would play, or nil)
function R.Label(e, info, who, refusal)
    who = who or {}
    if e.kind == "keep" then return R.KeepText(info or e), false, nil end
    if e.kind == "none" then return "No SET", false, nil end
    local owner = SF().LETTER_OWNER or {}
    if e.kind == "file" then
        local text = string.format("%s: %s (%s)", e.name, owner[e.letter] or "?", string.upper(e.letter or "?"))
        if refusal then return text .. refused_words(refusal), true, e.letter end
        return text, false, e.letter
    end
    local def = who.def
    if def == nil then return tostring(e.name), false, nil end
    local letter = rule_file(e, def)
    local title = tostring(who.title or (type(def) == "table" and def.title) or "this character")
    if not letter then return string.format("%s: no file for %s", e.name, title), true, nil end
    local own = SF().LetterOf and SF().LetterOf(def) or nil
    local skin = type(def) == "table" and def.form == "skin"
    local text
    if letter == own and not skin then
        text = string.format("%s: %s own file", e.name, owner[letter] or "?")
    elseif own and own ~= letter and not skin then
        text = string.format("%s: the S file (no file for %s)", e.name, title)
    else
        text = string.format("%s: the S file", e.name)
    end
    if refusal then return text .. refused_words(refusal), true, letter end
    return text, false, letter
end

-- Tab stops here while this character is under the cursor: Keep and No SET always, a file always (any file plays for anyone),
-- a SET only when it has a file for the character (8.2)
function R.Playable(e, who)
    if e.kind ~= "set" then return true end
    local def = who and who.def
    if def == nil then return true end
    return rule_file(e, def) ~= nil
end

-- what a pick of entry e does for the picked character def (8.3 [14.1bl]); info = GSA1.SetFile.Info(), map = this map.
-- -> { op = "keep" | "none" | "reset" | "load" | "nofile", name, letter, how, file, sentence }
function R.PickAction(e, info, def, map)
    info = info or {}
    if e == nil or e.kind == "keep" then return { op = "keep" } end
    if e.kind == "none" then return { op = "none", forget = info.loaded == true } end
    local letter, how
    if e.kind == "file" then
        letter, how = e.letter, "anyfile"
    else
        letter, how = rule_file(e, def), "charselect"
    end
    if not letter then
        local title = type(def) == "table" and def.title or "this character"
        local instead = info.loaded and (R.KeepText(info) .. ": nothing changes") or "No SET: nothing is loaded"
        return { op = "nofile", name = e.name, to = info.loaded and "keep" or "none",
                 sentence = string.format("%s has no file for %s. %s.", tostring(e.name), tostring(title), instead) }
    end
    local file = string.format("%s.%s.txt", e.name, letter)
    local here = info.folder == nil or map == nil or info.folder == map
    if info.loaded and info.name == e.name and info.letter == letter and here and not info.changed then
        return { op = "reset", name = e.name, letter = letter, how = how, file = file }
    end
    return { op = "load", name = e.name, letter = letter, how = how, file = file }
end

-- a load (R.PickAction's op "load") whose file the row read and found refused (8.3: "a bad file is known before the pick";
-- refusal = { why = the reader's sentence, "line 12: ..." when it has a line, line }): nothing is loaded and nothing is
-- sent, the SET on the map stays (Keep <name> as it is) or No SET stays, and the chat says why. -> { op = "refused", ... }
function R.Refused(act, info, refusal)
    info, refusal = info or {}, refusal or {}
    local instead = info.loaded and (R.KeepText(info) .. ": nothing changes") or "No SET: nothing is loaded"
    local why = tostring(refusal.why or "it cannot be read")
    return { op = "refused", name = act and act.name, letter = act and act.letter, how = act and act.how,
             file = act and act.file, to = info.loaded and "keep" or "none", why = why, line = refusal.line,
             sentence = string.format("%s is refused (%s). %s.", tostring(act and act.file or "?"), why, instead) }
end
