-- G-SA1 feature "setfile", shared part (both realms; 1.0.0-beta2, lane b2-set; sadc docs/research/gsa1_100_set.md 3-7, 10,
-- 12, 13.1 with its reviews RS.1-RS.12 and [14.1av] / [14.1bl]; gsa1_100_b2.md 4.1 and M-18).
--
-- The owner (rounds plan 14.1au 6): "you will be able to save a SET file, just like in the game. You can load a SET file
-- manually OR you can select a SET file to load when you choose a character." (14.1av 8): "Per character like the game, with
-- the option to play a different SET file regardless of character though." (14.1bl 5): "There should be the option to not use
-- a SET just randomly spawning stuff and playing around."
--
-- A SET file is a plain text list of what was placed on a map (gsa1_100_set.md 3): `GSA1SET 1`, header lines (`name`,
-- `author`, `note`, `map`, `clear`, `next_map`, `next_set`, `shards`, `hunters`), `records N`, N object lines and `end`. An
-- object line is the game's field order - type, three rotations (degrees), three positions (Hammer units), three scales -
-- then up to 14 `key=value` words (the raw rotation words wx / wy / wz, `kinds=`, `respawn=`, a board box's own keys). The
-- type is libsa1's stable id (gen/objtypes.tsv, ids 1..28; host ids 1000..1002), never the game's per-stage index. The
-- bounds, columns and NetworkVars of each type come from ONE table, feat/sh_objects.lua O.ROWS (lane b2-o-gsa1's; it loads
-- before this file: the autorun takes sh_ files in alphabetical order), read through SF.Types().
--
-- This file is pure: no engine call that changes anything, no state but caches. It holds
--   * the reader SF.Parse(text): all or nothing, a plain sentence with its line number for a refusal, never a Lua error;
--     the caps of 10.2 (1 MiB, 512 bytes a line, 24 words a line, 4,096 objects and gsa1_sv_setfile_max, 16,000 game
--     records), plain decimal numbers only (nan, inf, 1e999 and 0x10 refused: MEASURED in Garry's Mod's LuaJIT by the
--     prototype, design100/set/proto_example.txt), every value inside its row's bounds (refused, never clamped: 10.3), a
--     `map` line required (RS.10), the jump panels' panel 0 for each of the nine characters (10.4, RS.3);
--   * the writer SF.Serialize(set): a place to 1/32 HU, an angle to 1/128 degree, a scale to 1/4096 (exact in single
--     precision), lines sorted by type and place, so save - load - save gives the same text (3.3);
--   * the file names `<name>.<letter>.txt` with the game's character letters (READ Ghidra 8C09CCE4: S, EG, M, K, TI, A, E,
--     B, L by the character's number) and SF.FileFor(kind, letters), the game's rule as a pure function: the character's
--     own file, else the S file, else none (6). It is called on load paths only (a pick, the page's File combo, a next
--     stage): no character switch ever loads a SET (7.4, the owner's answer 5);
--   * the ConVars of the SET Files page (12): gsa1_setfile_othermaps, gsa1_setfile_workshop (client), gsa1_sv_setfile,
--     gsa1_sv_setfile_max (server, replicated).
-- There is no way to run anything from a file: string matching and tonumber only. This feature's files contain none of
-- the calls that run text or decode tables (the test greps for them; 10.1).
GSA1 = GSA1 or {}
GSA1.SetFile = GSA1.SetFile or {}
local SF = GSA1.SetFile

SF.MAGIC, SF.VERSION = "GSA1SET", 1
SF.MAX_BYTES = 1048576          -- a file (10.2): over it is refused unread
SF.MAX_LINE = 512               -- bytes a line
SF.MAX_WORDS = 24               -- words an object line
SF.MAX_RECORDS = 4096           -- objects (and gsa1_sv_setfile_max)
SF.MAX_EXPANDED = 16000         -- game records once ring lines and circles are split (libsa1's SA1_SET_MAX_RECORDS 16,384)
SF.MAX_FILES = 512              -- files listed per map
SF.MAX_LIST = 4096              -- files listed in all (this map's first)
SF.MAX_POS = 16384              -- HU: a place off every map
SF.MAX_ANGLE = 360
SF.MAX_NUMBER = 24              -- characters of one number
SF.MAX_TEXT = { name = 64, author = 64, note = 200 }
SF.NAME_MAX, SF.MAP_MAX = 48, 64
SF.PAGE_ORDER = 251
SF.DIR = "gsa1/sets"                         -- your own files: garrysmod/data/gsa1/sets/<map>/ ("DATA")
SF.STATIC_DIR = "data_static/gsa1/sets"      -- a Workshop level's: data_static/gsa1/sets/<map>/ ("GAME", read only)
SF.UNSAVED = "_unsaved"                      -- a name beginning _ is G-SA1's own
SF.NET = { CMD = "gsa1_setf_cmd", INFO = "gsa1_setf_info", LIST = "gsa1_setf_list", RES = "gsa1_setf_res" }
SF.OP = { SAVE = 1, LOAD = 2, AGAIN = 3, DELETE = 4, NONE = 5, LIST = 6, RESET = 7, STATUS = 8 }
SF.FLAG = { ADD = 1, CONFIRM_MAP = 2, CONFIRM_UNSAVED = 4 }
-- how a SET came to the map (7.3 step 8 [14.1bl]: for the status line and the log only; no behaviour differs)
SF.HOW = { "hand", "charselect", "anyfile", "next", "saved" }
SF.HOW_INDEX = { hand = 1, charselect = 2, anyfile = 3, next = 4, saved = 5 }
SF.HOW_TITLE = { hand = "loaded by hand", charselect = "chosen on Character Select",
                 anyfile = "chosen on Character Select, any file", next = "the next stage", saved = "saved here" }

-- the game's character letters, by the character's number (READ 8C09CCE4 and its strings 8C15AADC / 8C15AAE0), lower case
SF.LETTERS = { [0] = "s", "eg", "m", "k", "ti", "a", "e", "b", "l" }
SF.LETTER_INDEX = {}
for i = 0, 8 do SF.LETTER_INDEX[SF.LETTERS[i]] = i end
SF.LETTER_TITLE = { s = "Sonic, and everyone without their own (S)", m = "Tails (M)", k = "Knuckles (K)", a = "Amy (A)",
                    e = "E-102 (E)", b = "Big (B)", eg = "Dr. Eggman (EG)", ti = "Tikal (TI)",
                    l = "Super Sonic (L)" }       -- (the L file is also the secret character's: never named before it is unlocked)
SF.LETTER_OWNER = { s = "Sonic's", m = "Tails'", k = "Knuckles'", a = "Amy's", e = "E-102's", b = "Big's",
                    eg = "Dr. Eggman's", ti = "Tikal's", l = "Super Sonic's" }
SF.SAVE_ORDER = { "s", "m", "k", "a", "e", "b", "eg", "ti", "l" }    -- the "Save as the file for" combo (7.1)
SF.KIND_NAME = { [0] = "Sonic", "Dr. Eggman", "Tails", "Knuckles", "Tikal", "Amy", "E-102", "Big", "Super Sonic" }

-- the settings (12): every one with its control on the SET Files page (feat/cl_setfile.lua) ---------------------------------
SF.cv = SF.cv or {}
local cv = SF.cv
cv.othermaps = GSA1.ConVar("gsa1_setfile_othermaps", 0, "SET Files page: also list the SETs made for other maps "
    .. "(loading one asks first: its objects may float or sit inside walls here)", 0, 1)
cv.workshop = GSA1.ConVar("gsa1_setfile_workshop", 1, "SET Files page: list the SETs that Workshop levels bring "
    .. "(data_static/gsa1/sets); 0 = only your own", 0, 1)
cv.sv_on = GSA1.ConVar("gsa1_sv_setfile", 1, "SET files on this server: 1 = an admin or the host may save and load SET "
    .. "files; 0 = no Save, Load or Delete", 0, 1, { server = true })
cv.sv_max = GSA1.ConVar("gsa1_sv_setfile_max", SF.MAX_RECORDS, "The most objects a SET file may load on this server "
    .. "(a bigger file is refused, with the number)", 64, SF.MAX_RECORDS, { server = true })

-- the most objects a load may make now (the server's setting inside the format's cap)
function SF.MaxObjects()
    local m = cv.sv_max and tonumber(cv.sv_max:GetInt()) or SF.MAX_RECORDS
    return math.max(64, math.min(SF.MAX_RECORDS, math.floor(m or SF.MAX_RECORDS)))
end

-- names ------------------------------------------------------------------------------------------------------------------
-- a SET name: lower-case letters, digits, _ and -, 1..48 characters (no dot: the letter is told apart by it)
function SF.SafeName(s)
    return type(s) == "string" and #s >= 1 and #s <= SF.NAME_MAX and string.find(s, "^[%w_%-]+$") ~= nil
end
-- a SET name a person may give (G-SA1's own names begin with _)
function SF.UserName(s)
    return SF.SafeName(s) and string.sub(s, 1, 1) ~= "_"
end
-- a map name: letters, digits, _, - and ., 1..64 characters, never ".." (5)
function SF.SafeMap(s)
    return type(s) == "string" and #s >= 1 and #s <= SF.MAP_MAX and string.find(s, "^[%w_%-%.]+$") ~= nil and
        not string.find(s, "..", 1, true)
end
function SF.IsLetter(l) return type(l) == "string" and SF.LETTER_INDEX[l] ~= nil end
-- the letter of an index into the table (the net carries 0..8, never text)
function SF.LetterAt(i) return SF.LETTERS[tonumber(i) or -1] end

-- the file name of a SET's letter: <name>.<letter>.txt (nil when either is not one)
function SF.FileName(name, letter)
    if not (SF.SafeName(name) and SF.IsLetter(letter)) then return nil end
    return string.lower(name) .. "." .. letter .. ".txt"
end
-- the SET name and letter of a file name, or nil: windy_hill.k.txt is windy_hill, k; windy_hill.txt, windy_hill.x.txt,
-- a.b.k.txt and windy_hill.k.tmp.txt are no SET files (6)
function SF.SplitFile(fname)
    if type(fname) ~= "string" then return nil end
    local name, letter = string.match(string.lower(fname), "^([%w_%-]+)%.(%a+)%.txt$")
    if not (name and SF.SafeName(name) and SF.IsLetter(letter)) then return nil end
    return name, letter
end
-- the folder of a map (DATA and GAME); nil when the map's name is not one a SET can be bound to (RS.10)
function SF.MapDir(map)
    map = string.lower(tostring(map or ""))
    if not SF.SafeMap(map) then return nil end
    return SF.DIR .. "/" .. map, SF.STATIC_DIR .. "/" .. map
end

-- the game's rule (gsa1_100_set.md 3.1, 6; READ 8C09CCE4) ----------------------------------------------------------------
-- the letter of a character: its kind (libsa1's SA1_CHAR_*, the game's numbers), or an entry / character table with kind
-- and form. Sonic's skins (Metal Sonic, Mecha Sonic, custom skins: kind 0) are S; Super Sonic in both forms and the
-- Question Mark (kind-8 worlds and the General form) are L
function SF.LetterOf(kind, form)
    if type(kind) == "table" then
        form = form or kind.form
        kind = kind.kind
    end
    if form == "general" or form == "question" then return "l" end
    kind = tonumber(kind)
    if not kind then return nil end
    return SF.LETTERS[math.floor(kind)]
end

-- a set of letters ({ s = true, k = true }) from a set, a list ({ "s", "k" }) or a text ("s k" / "S K")
function SF.LetterSet(letters)
    local out = {}
    if type(letters) == "string" then
        for l in string.gmatch(string.lower(letters), "%a+") do if SF.IsLetter(l) then out[l] = true end end
    elseif type(letters) == "table" then
        for k, v in pairs(letters) do
            if type(k) == "number" and SF.IsLetter(v) then out[v] = true
            elseif SF.IsLetter(k) and v then out[k] = true end
        end
    end
    return out
end

-- SF.FileFor(kind, letters [, form]): the file a character plays of a SET with these letters - its own, else S, else nil
-- (pure; called on load paths only)
function SF.FileFor(kind, letters, form)
    local have = SF.LetterSet(letters)
    local own = SF.LetterOf(kind, form)
    if own and have[own] then return own end
    if have.s then return "s" end
    return nil
end

-- the letters of a set in the combo's order, as text: "S K A"
function SF.LettersText(letters)
    local have, out = SF.LetterSet(letters), {}
    for _, l in ipairs(SF.SAVE_ORDER) do if have[l] then out[#out + 1] = string.upper(l) end end
    return table.concat(out, " ")
end

-- text --------------------------------------------------------------------------------------------------------------------
-- control characters out, cut at n bytes without splitting a UTF-8 letter; a name is only ever an argument to %s (10.1)
function SF.CleanText(s, n)
    s = string.gsub(tostring(s or ""), "[%z\1-\31\127]", "")
    if n and #s > n then
        s = string.sub(s, 1, n)
        -- a cut inside a letter of several bytes: drop its first bytes too
        local last = #s
        while last > 0 do
            local b = string.byte(s, last)
            if b < 0x80 then break end
            if b >= 0xC0 then
                local need = (b >= 0xF0 and 4) or (b >= 0xE0 and 3) or 2
                if #s - last + 1 < need then s = string.sub(s, 1, last - 1) end
                break
            end
            last = last - 1
        end
    end
    return s
end

-- a strict decimal number: optional sign, digits with an optional point, an optional exponent; at most 24 characters; no
-- hex, no inf, no nan, no spaces (plain tonumber takes 0x10, 1e999 and " 7": MEASURED, proto_example.txt). nil when not one
local function num(tok)
    if type(tok) ~= "string" or #tok == 0 or #tok > SF.MAX_NUMBER then return nil end
    if not string.find(tok, "^[-+]?%d*%.?%d*$") and not string.find(tok, "^[-+]?%d*%.?%d*[eE][-+]?%d+$") then return nil end
    if not string.find(tok, "^[-+]?%.?%d") then return nil end          -- a digit before the exponent
    local v = tonumber(tok)
    if v == nil or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end
SF.Num = num

-- the types (O.ROWS) -------------------------------------------------------------------------------------------------------
-- SF.Types() -> { [id] = T }, { [class] = { { T, C }, ... } }: the rows of feat/sh_objects.lua O.ROWS (lane b2-o-gsa1's
-- table: one row per class of a type - the O GRING's line and circle are two rows of id 2, told apart by the column they fix;
-- a Rocket and its armed twin are two rows of one class, told apart by its Armed flag), normalised for the reader and the
-- writer; rebuilt when O.ROWS is replaced. Without O.ROWS (a G-SA1 older than the objects table): no types, so every object
-- line is skipped and counted, never guessed.
-- A type T: { id, name, cols = { [1..3] = field | false } (sx, sy, sz: the union of its rows' bounds), words = { [1..3] =
-- field | false } (wx, wy, wz), keys = { [key] = field } (a row's own key=value words: the board boxes'), kinds, respawn
-- (true when its rows take kinds= and respawn=: O.BASE_KEYS, the gsa1_base classes), classes = { C, ... }, expand =
-- function(r) -> its game records }. A class C: { class, title, when = { [col] = value } (O.ROWS's fixed), nv = { [var] =
-- value } (O.ROWS's flag: set on a load, matched on a save), cols / words = { [i] = field | false } (this row's own bounds),
-- vars = { [col or word or "kinds" / "respawn"] = { var, comp } } (the NetworkVar, and a Vector's component) }.
-- A field: { lo, hi, int, bool, default, values (a set of the only values allowed, or nil), var, comp }.
local types_cache, types_src = nil, nil
function SF.Types()
    local O = GSA1.Objects
    local rows = O and O.ROWS
    if rows ~= types_src or not types_cache then
        types_src = rows
        types_cache = { SF.TypesFrom(rows, O and O.BASE_KEYS) }
    end
    return types_cache[1], types_cache[2]
end
function SF.ResetTypes() types_cache, types_src = nil, nil end

local COLS = { "sx", "sy", "sz" }
local WORDS = { "wx", "wy", "wz" }
SF.COLS, SF.WORDS = COLS, WORDS

-- one field of a row: { var, comp, lo, hi, int, bool, default, values } (a Bool key without bounds is 0 .. 1)
local function field_of(f)
    if type(f) ~= "table" then return false end
    local lo, hi = tonumber(f.lo or f.min), tonumber(f.hi or f.max)
    local bool = f.bool == true
    if bool then lo, hi = lo or 0, hi or 1 end
    if not (lo and hi) then return false end
    local values
    if type(f.values) == "table" then
        values = {}
        for _, v in ipairs(f.values) do
            local n = tonumber(v)
            if n then values[n] = true end
        end
    end
    local d = tonumber(f.default)
    if d == nil then
        if bool then d = 1 elseif lo <= 0 and hi >= 0 then d = 0 else d = lo end
    end
    return { lo = lo, hi = hi, int = f.int == true, bool = bool, default = d, values = values, var = f.var, comp = f.comp }
end
SF.FieldOf = field_of

-- the type's field: the union of its rows' bounds
local function merge(a, b)
    if not a then
        if not b then return false end
        local c = {}
        for k, v in pairs(b) do c[k] = v end
        if b.values then
            c.values = {}
            for v in pairs(b.values) do c.values[v] = true end
        end
        return c
    end
    if not b then return a end
    a.lo, a.hi = math.min(a.lo, b.lo), math.max(a.hi, b.hi)
    a.int = a.int and b.int
    if a.values and b.values then
        for v in pairs(b.values) do a.values[v] = true end
    else
        a.values = nil
    end
    return a
end

-- the game records of an O GRING record (feat/sh_objects.lua O.CircleSplit / O.RecordCount: a line one per 8 rings; a circle
-- m = count / n, n the largest of 7..1 dividing count)
local function gring_expand(r)
    local count = math.max(1, math.floor(tonumber(r.sx) or 1))
    if (tonumber(r.sz) or 0) == 1 then
        for n = 7, 1, -1 do if count % n == 0 then return count / n end end
        return count
    end
    return math.floor((count + 7) / 8)
end

function SF.TypesFrom(rows, baseKeys)
    local byId, byClass = {}, {}
    if type(rows) ~= "table" then return byId, byClass end
    baseKeys = type(baseKeys) == "table" and baseKeys or {}
    local kinds_var = (type(baseKeys.kinds) == "table" and baseKeys.kinds.var) or "Kinds"
    local respawn_var = (type(baseKeys.respawn) == "table" and baseKeys.respawn.var) or "RespawnAfter"
    local list = {}
    for k, row in pairs(rows) do
        if type(row) == "table" and tonumber(row.id) and type(row.class) == "string" then
            list[#list + 1] = { id = tonumber(row.id), row = row, n = type(k) == "number" and k or math.huge }
        end
    end
    table.sort(list, function(a, b)
        if a.id ~= b.id then return a.id < b.id end
        return a.n < b.n
    end)
    for _, it in ipairs(list) do
        local row, id = it.row, it.id
        local T = byId[id]
        if not T then
            T = { id = id, name = tostring(row.name or row.title or ("type " .. id)), cols = { false, false, false },
                  words = { false, false, false }, keys = {}, classes = {}, kinds = false, respawn = false }
            byId[id] = T
        end
        local C = { class = row.class, title = row.title, when = {}, nv = {}, cols = {}, words = {}, vars = {}, row = row,
                    available = not (row.available == false or row.available == 0) }
        for k, v in pairs(row.fixed or {}) do C.when[k] = v end
        if type(row.flag) == "table" and row.flag.var then C.nv[row.flag.var] = row.flag.value == true end
        for i, c in ipairs(COLS) do
            local f = field_of(row.cols and row.cols[c])
            C.cols[i] = f
            if f and f.var then C.vars[c] = { var = f.var, comp = f.comp } end
            T.cols[i] = merge(T.cols[i], f)
        end
        for i, w in ipairs(WORDS) do
            local f = field_of(row.words and row.words[w])
            if f then f.int = true end
            C.words[i] = f
            if f and f.var then C.vars[w] = { var = f.var, comp = f.comp } end
            T.words[i] = merge(T.words[i], f)
        end
        local keys = type(row.keys) == "table" and row.keys or {}
        if keys.base then
            T.kinds, T.respawn = true, true
            C.vars.kinds = { var = kinds_var }
            C.vars.respawn = { var = respawn_var }
        end
        for name, f in pairs(keys) do
            if name ~= "base" and type(name) == "string" then
                local fld = field_of(f)
                if fld then T.keys[string.lower(name)] = fld end
            end
        end
        T.classes[#T.classes + 1] = C
        byClass[C.class] = byClass[C.class] or {}
        table.insert(byClass[C.class], { T, C })
        if type(row.expand) == "function" then T.expand = row.expand elseif id == 2 then T.expand = gring_expand end
    end
    return byId, byClass
end

-- the class of a type for a record (the first whose fixed columns the record has); nil: none
function SF.ClassOf(T, r)
    for _, C in ipairs(T.classes) do
        local ok = true
        for k, v in pairs(C.when) do
            if tonumber(r[k]) ~= tonumber(v) then ok = false break end
        end
        if ok then return C end
    end
    return nil
end

-- a value against a field: the value, or nil when it is outside (never clamped: 10.3)
local function in_field(v, f)
    if v == nil or not f then return nil end
    if v < f.lo or v > f.hi then return nil end
    if (f.int or f.bool) and v ~= math.floor(v) then return nil end
    if f.values and not f.values[v] then return nil end
    return v
end
SF.InField = in_field

-- the reader ---------------------------------------------------------------------------------------------------------------
SF.CLEAR = { ["return"] = true, menu = true, next = true, stay = true }
SF.HEAD_ORDER = { "name", "author", "note", "map", "clear", "next_map", "next_set", "shards", "hunters" }

local function refuse(ln, fmt, ...)
    local text = string.format(fmt, ...)
    if ln then return nil, string.format("line %d: %s", ln, text), ln end
    return nil, text, nil
end

-- a header line's value (nil, why: refused)
local function head_value(k, v)
    if k == "name" or k == "author" or k == "note" then return SF.CleanText(v, SF.MAX_TEXT[k]) end
    if k == "map" or k == "next_map" then
        v = string.lower(v)
        if not SF.SafeMap(v) then return nil, k .. " is not a map name" end
        return v
    end
    if k == "next_set" then
        -- a SET name, or a SET name and one of the nine letters ([14.1av]: windy_hill_2.k: that file, whoever plays)
        v = string.lower(v)
        local name, letter = string.match(v, "^([%w_%-]+)%.(%a+)$")
        if name then
            if not (SF.SafeName(name) and SF.IsLetter(letter)) then return nil, "next_set is not a SET name" end
            return v
        end
        if not SF.SafeName(v) then return nil, "next_set is not a SET name" end
        return v
    end
    if k == "clear" then
        if not SF.CLEAR[v] then return nil, "clear is return, menu, next or stay" end
        return v
    end
    if k == "shards" then
        local x = num(v)
        if not x or x ~= math.floor(x) or x < 1 or x > 999 then return nil, "shards is a whole number from 1 to 999" end
        return x
    end
    if k == "hunters" then
        if v ~= "knuckles" and v ~= "all" then return nil, "hunters is knuckles or all" end
        return v
    end
    return false                     -- not a key of this version: ignored and counted
end

-- SF.Parse(text [, opts]) -> set | nil, why, line. opts: { types = (SF.Types()), max = objects (SF.MAX_RECORDS) }.
-- set = { version, head = {...}, records = { r, ... }, skipped = { [id] = n }, skippedTypes, unknownKeys, expanded,
-- unavailable (records of a type this build cannot run), warnings = { text, ... } }; a record r = { id, line, rp, ry, rr,
-- px, py, pz, sx, sy, sz [, wx, wy, wz, kinds, respawn], keys = { [key] = value } [, unavailable = true] }
function SF.Parse(text, opts)
    opts = opts or {}
    if type(text) ~= "string" then return refuse(nil, "this is not a file") end
    if #text > SF.MAX_BYTES then return refuse(nil, "the file is %d bytes (at most %d)", #text, SF.MAX_BYTES) end
    if string.sub(text, 1, 3) == "\239\187\191" then text = string.sub(text, 4) end
    local types = opts.types or SF.Types()
    local cap = math.min(SF.MAX_RECORDS, tonumber(opts.max) or SF.MAX_RECORDS)
    local set = { head = {}, records = {}, skipped = {}, skippedTypes = 0, unknownKeys = 0, expanded = 0, unavailable = 0,
                  warnings = {} }
    local ln, state, want = 0, 0, nil
    local panels = {}                -- the jump panels' numbers and kinds
    local pos, len = 1, #text
    while pos <= len do
        local e = string.find(text, "\n", pos, true) or len + 1
        ln = ln + 1
        local line = string.sub(text, pos, e - 1)
        pos = e + 1
        if string.sub(line, -1) == "\r" then line = string.sub(line, 1, -2) end
        if #line > SF.MAX_LINE then return refuse(ln, "the line is longer than %d bytes", SF.MAX_LINE) end
        if line ~= "" and string.sub(line, 1, 1) ~= "#" then
            if state == 0 then
                local m, v = string.match(line, "^(%S+)%s+(%d+)%s*$")
                if m ~= SF.MAGIC then return refuse(nil, "this is not a G-SA1 SET file") end
                v = tonumber(v)
                if not v or v < 1 then return refuse(nil, "this is not a G-SA1 SET file") end
                if v > SF.VERSION then return refuse(nil, "this SET file needs a newer G-SA1 (format %d)", v) end
                set.version, state = v, 1
            elseif state == 1 then
                local k, v = string.match(line, "^(%S+)%s*(.-)%s*$")
                k = string.lower(k or "")
                if k == "records" then
                    local n = num(v)
                    if not n or n ~= math.floor(n) or n < 0 or n > SF.MAX_RECORDS then
                        return refuse(ln, "a SET holds at most %d objects", SF.MAX_RECORDS)
                    end
                    if n > cap then return refuse(ln, "this SET has %d objects; at most %d may be loaded here", n, cap) end
                    if not set.head.map then return refuse(ln, "no map line") end
                    want, state = n, 2
                elseif k == "end" then
                    return refuse(ln, "no records line")
                else
                    if set.head[k] ~= nil then return refuse(ln, "%s is given twice", k) end
                    local val, why = head_value(k, v)
                    if val == nil then return refuse(ln, "%s", why) end
                    if val == false then
                        set.unknownKeys = set.unknownKeys + 1
                    else
                        set.head[k] = val
                    end
                end
            elseif state == 2 then
                if line == "end" or string.match(line, "^end%s*$") then
                    state = 3
                else
                    if #set.records + set.skippedTypes >= want then
                        return refuse(ln, "more objects than the records line says")
                    end
                    local t, n = {}, 0
                    for tok in string.gmatch(line, "%S+") do
                        n = n + 1
                        if n > SF.MAX_WORDS then return refuse(ln, "more than %d values", SF.MAX_WORDS) end
                        t[n] = tok
                    end
                    if n < 10 then return refuse(ln, "an object needs 10 numbers") end
                    local v = {}
                    for i = 1, 10 do
                        v[i] = num(t[i])
                        if v[i] == nil then return refuse(ln, "value %d is not a plain number", i) end
                    end
                    local id = v[1]
                    if id ~= math.floor(id) or id < 1 or id > 65535 then return refuse(ln, "bad type number") end
                    local T = types[id]
                    if not T then
                        -- an object a newer G-SA1 knows: skipped and counted (3.7)
                        set.skippedTypes = set.skippedTypes + 1
                        set.skipped[id] = (set.skipped[id] or 0) + 1
                        set.firstSkip = set.firstSkip or ln
                    else
                        local r = { id = id, line = ln, rp = v[2], ry = v[3], rr = v[4], px = v[5], py = v[6], pz = v[7],
                                    keys = {} }
                        for i = 2, 4 do
                            if math.abs(v[i]) > SF.MAX_ANGLE then return refuse(ln, "%s: an angle above 360", T.name) end
                        end
                        for i = 5, 7 do
                            if math.abs(v[i]) > SF.MAX_POS then return refuse(ln, "%s: a place outside any map", T.name) end
                        end
                        -- the scales: the type's bounds; a class's own (the O GRING's spacing or radius by its shape) once
                        -- the shape column is known; a column the type does not read is 0 and goes no further
                        for i = 1, 3 do
                            local f = T.cols[i]
                            if f then
                                local val = in_field(v[7 + i], f)
                                if val == nil then
                                    return refuse(ln, "%s: %s %s is out of range", T.name, COLS[i], t[7 + i])
                                end
                                r[COLS[i]] = val
                            else
                                r[COLS[i]] = 0
                            end
                        end
                        local C = SF.ClassOf(T, r)
                        if C then
                            for i = 1, 3 do
                                local f = C.cols[i]
                                if f then
                                    if in_field(r[COLS[i]], f) == nil then
                                        return refuse(ln, "%s: %s %s is out of range", T.name, COLS[i], t[7 + i])
                                    end
                                elseif T.cols[i] then
                                    r[COLS[i]] = 0            -- a column this class does not read
                                end
                            end
                        end
                        local seen = {}
                        for i = 11, n do
                            local k, val = string.match(t[i], "^([%a_]+)=(.+)$")
                            if not k then return refuse(ln, "value %d is not key=value", i) end
                            k = string.lower(k)
                            if seen[k] then return refuse(ln, "%s: %s is given twice", T.name, k) end
                            seen[k] = true
                            local x = num(val)
                            local wi = (k == "wx" and 1) or (k == "wy" and 2) or (k == "wz" and 3) or nil
                            local f = (wi and ((C and C.words[wi]) or (not C and T.words[wi]))) or (k == "kinds" and T.kinds and { lo = 0, hi = 511, int = true })
                                or (k == "respawn" and T.respawn and { lo = 0, hi = 3600 }) or T.keys[k]
                            if f then
                                if in_field(x, f) == nil then return refuse(ln, "%s: %s %s is out of range", T.name, k, val) end
                                if wi or k == "kinds" or k == "respawn" then r[k] = x else r.keys[k] = x end
                            else
                                -- a key this row does not have (kinds= and respawn= on a board box, a newer key): ignored and
                                -- counted (3.5, 3.7)
                                set.unknownKeys = set.unknownKeys + 1
                            end
                        end
                        local ex = T.expand and T.expand(r) or 1
                        set.expanded = set.expanded + ex
                        if set.expanded > SF.MAX_EXPANDED then
                            return refuse(ln, "too many game records once ring lines and circles are split (at most %d)",
                                SF.MAX_EXPANDED)
                        end
                        if id == 13 then panels[#panels + 1] = { n = r.sx, kinds = r.kinds or 0, line = ln } end
                        if not C or not C.available then
                            r.unavailable = true
                            set.unavailable = set.unavailable + 1
                        end
                        set.records[#set.records + 1] = r
                    end
                end
            else
                return refuse(ln, "text after the end line")
            end
        end
    end
    if state == 0 then return refuse(nil, "this is not a G-SA1 SET file (it is empty)") end
    if state == 1 then
        if not set.head.map then return refuse(nil, "no map line") end
        return refuse(nil, "no records line")
    end
    if state ~= 3 then return refuse(nil, "the file is cut short (no end line)") end
    if #set.records + set.skippedTypes ~= want then
        return refuse(nil, "the records line says %d objects, the file has %d", want, #set.records + set.skippedTypes)
    end
    set.panels = panels
    if opts.panels ~= false then
        local why, at = SF.PanelRule(panels)
        if why then return refuse(at, "%s", why) end
    end
    SF.PanelWarnings(set)
    return set
end

-- the jump panels (10.4 with RS.3): for each of the nine characters, panels it runs need a panel 0 it runs too, or the
-- game's flight writes through NULL (READ func_8C05E788). panels = { { n, kinds, line } }: nil, or the sentence and its line
function SF.PanelRule(panels)
    if #panels > 0 then
        for k = 0, 8 do
            local any, zero = nil, false
            local bitk = bit and bit.lshift(1, k) or 2 ^ k
            for _, p in ipairs(panels) do
                local runs = p.kinds == 0 or (bit and bit.band(p.kinds, bitk) ~= 0) or
                    (not bit and math.floor(p.kinds / bitk) % 2 == 1)
                if runs then
                    any = any or p.line
                    if p.n == 0 then zero = true end
                end
            end
            if any and not zero then
                return string.format("jump panels without a panel 0 for %s: the game's flight needs panel 0", SF.KIND_NAME[k]),
                    any
            end
        end
    end
    return nil
end

-- two panels with one number, more than 10: warnings at a load, never refusals (10.4)
function SF.PanelWarnings(set)
    local panels = set.panels or {}
    if #panels > 0 then
        local seen = {}
        for _, p in ipairs(panels) do
            if seen[p.n] then
                set.warnings[#set.warnings + 1] = string.format("two jump panels with number %d (line %d): the last one "
                    .. "made wins", p.n, p.line)
            end
            seen[p.n] = true
        end
        if #panels > 10 then
            set.warnings[#set.warnings + 1] = string.format("%d jump panels: the game has 10 places", #panels)
        end
    end
end

-- the header only, cheaply (the list's map line and name; nil: not a SET file's start). At most the first 4 KB are read
function SF.PeekHead(text)
    if type(text) ~= "string" then return nil end
    if string.sub(text, 1, 3) == "\239\187\191" then text = string.sub(text, 4) end
    text = string.sub(text, 1, 4096)
    local head, state = {}, 0
    for line in string.gmatch(text, "([^\n]*)\n?") do
        line = string.gsub(line, "\r$", "")
        if line ~= "" and string.sub(line, 1, 1) ~= "#" then
            if state == 0 then
                if not string.match(line, "^" .. SF.MAGIC .. "%s+%d+%s*$") then return nil end
                state = 1
            else
                local k, v = string.match(line, "^(%S+)%s*(.-)%s*$")
                k = string.lower(k or "")
                if k == "records" then
                    head.records = num(v)
                    return head
                end
                if (k == "name" or k == "map" or k == "author") and head[k] == nil then
                    local val = head_value(k, v)
                    if val then head[k] = val end
                end
            end
        end
    end
    return state == 1 and head or nil
end

-- the writer ---------------------------------------------------------------------------------------------------------------
-- v on a grid of 1/grid (exact in single precision for the file's ranges), as short as it can be written
local function fmt(v, grid)
    v = math.floor((tonumber(v) or 0) * grid + 0.5) / grid
    local s = string.format("%.7f", v)
    s = string.gsub(s, "0+$", "")
    s = string.gsub(s, "%.$", "")
    if s == "-0" then s = "0" end
    return s
end
SF.Fmt = fmt
SF.GRID = { angle = 128, pos = 32, scale = 4096, respawn = 64, key = 4096 }

local function fmt_field(v, f)
    if f and (f.int or f.bool) then return string.format("%d", math.floor((tonumber(v) or 0) + 0.5)) end
    return fmt(v, SF.GRID.key)
end

-- one record's line (the writer's words: only the columns and keys of its row)
function SF.RecordLine(r, T)
    local s = { string.format("%d", r.id), fmt(r.rp, SF.GRID.angle), fmt(r.ry, SF.GRID.angle), fmt(r.rr, SF.GRID.angle),
                fmt(r.px, SF.GRID.pos), fmt(r.py, SF.GRID.pos), fmt(r.pz, SF.GRID.pos) }
    for i, c in ipairs(COLS) do
        local f = T and T.cols[i]
        s[#s + 1] = f and fmt_field(r[c], f) or (T and "0" or fmt(r[c], SF.GRID.scale))
    end
    for i, w in ipairs(WORDS) do
        if r[w] ~= nil and (not T or T.words[i]) then s[#s + 1] = w .. "=" .. string.format("%d", math.floor(r[w] + 0.5)) end
    end
    if r.kinds ~= nil and r.kinds ~= 0 and (not T or T.kinds) then s[#s + 1] = "kinds=" .. string.format("%d", r.kinds) end
    if r.respawn ~= nil and r.respawn ~= 0 and (not T or T.respawn) then s[#s + 1] = "respawn=" .. fmt(r.respawn, SF.GRID.respawn) end
    local ks = {}
    for k in pairs(r.keys or {}) do
        if not T or T.keys[k] then ks[#ks + 1] = k end
    end
    table.sort(ks)
    for _, k in ipairs(ks) do s[#s + 1] = k .. "=" .. fmt_field(r.keys[k], T and T.keys[k]) end
    return table.concat(s, " ")
end

-- SF.Serialize(set [, types]) -> text. set = { head = {...}, records = {...}, comments = { "saved by ...", ... } }: the lines
-- sorted by type, then place, then the rest of the line, so two versions of a level compare cleanly (3.3)
function SF.Serialize(set, types)
    types = types or SF.Types()
    local out = { SF.MAGIC .. " " .. SF.VERSION }
    for _, c in ipairs(set.comments or {}) do out[#out + 1] = "# " .. SF.CleanText(c, 200) end
    local h = set.head or {}
    for _, k in ipairs(SF.HEAD_ORDER) do
        local v = h[k]
        if v ~= nil and v ~= "" then
            if type(v) == "number" then v = string.format("%d", v) end
            out[#out + 1] = k .. " " .. tostring(v)
        end
    end
    local recs = {}
    for _, r in ipairs(set.records or {}) do
        recs[#recs + 1] = { r = r, line = SF.RecordLine(r, types[r.id]) }
    end
    local g = SF.GRID.pos
    local function q(v) return math.floor((tonumber(v) or 0) * g + 0.5) end
    local function key(a)
        local r = a.r
        return q(r.px), q(r.py), q(r.pz)
    end
    table.sort(recs, function(a, b)
        if a.r.id ~= b.r.id then return a.r.id < b.r.id end
        local ax, ay, az = key(a)
        local bx, by, bz = key(b)
        if ax ~= bx then return ax < bx end
        if ay ~= by then return ay < by end
        if az ~= bz then return az < bz end
        return a.line < b.line
    end)
    out[#out + 1] = "records " .. #recs
    for _, it in ipairs(recs) do out[#out + 1] = it.line end
    out[#out + 1] = "end"
    return table.concat(out, "\n") .. "\n"
end

-- the text a saved file may hold: its grammar's characters only (3.8's test): printable ASCII, the header's own text (UTF-8
-- letters of a name, author or note), newlines
function SF.OnlyGrammar(text)
    for line in string.gmatch(text, "([^\n]*)\n") do
        local k = string.match(line, "^(%S+)")
        if k ~= "name" and k ~= "author" and k ~= "note" and k ~= "#" then
            if string.find(line, "[^%w%s%.%-%+_=#]") then return false, line end
        end
        if string.find(line, "[%z\1-\8\11-\31\127]") then return false, line end
    end
    return true
end
