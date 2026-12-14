-- G-SA1 custom skins, the pure part (1.0.0-beta1b; sadc docs/research/gsa1_100_skins.md 3.9.1-3.9.3, 3.9.8, its lane notes plan100s/gsa1 4.2-4.4 and plan100s2/keys 3, 6.1).
-- Both realms, no engine call but file.Open / file.Size inside I.Open, I.Read and I.ReadHead (DATA only), no state: the tests run it as it is.
--   I.KEYS     every skin.ini key, in one ordered table: { key, kind, default, help, values, doc_default } (the reader, I.Merge, gsa1_skins_help, the guide's test)
--   I.Parse    a skin.ini's bytes -> { keys, given, lines, extra, notes, prose, blank, comments, nlines, bom, unknown, more_notes } | nil, why. Never a Lua error on any input
--   I.Merge    (parsed skin.ini or nil, the Mod Loader branch's from_mod or nil, base) -> fields, key_source: key by key a good skin.ini value, then the mod's, then the default
--   I.Path     a location or a path from a skin's own file -> the path inside the skin folder ("HUD/name.png") | nil, why. Nothing outside the folder can be named
--   I.Open     THE one open function for every read of a skin folder ([RS2.15]): I.Path, then the never-open list (every .dll and .exe in any case, and the paths the caller names, such as a
--              mod.ini's DLLFile), then file.Open(path, "rb", "DATA"). I.Read / I.ReadHead go through it. I.opened counts the opens, I.programs the program files refused
--   I.IdOf     a folder's name -> its console name (lower case, every run of other characters one "_", "skin_" before a digit, at most 32 bytes, "_2", "_3" ... while taken)
-- Answer 36 (rounds plan 14.1bp): G-SA1 never writes a skin.ini or any file of a skin folder; nothing here writes at all. No mod's file name, label or text is in this file (0.3 item 6).
GSA1 = GSA1 or {}
local I = GSA1.SkinsIni or {}
GSA1.SkinsIni = I

I.API = 1                     -- frozen at r1b-gsa1-pure.done (sadc build/research/r100/r1b-gsa1/PURE_API.md); a change of a signature here is a new number

-- THE CAPS (one table; each refusal names its cap)
I.CAPS = {
    ini_bytes = 65536, ini_lines = 2000, line_bytes = 4096, unknown_keys = 64, notes = 32,
    text_bytes = 64,              -- char_name, char_nameplate
    location_bytes = 200,         -- a skin.ini location
    path_bytes = 260, path_levels = 8,    -- [RS2.17] a path from a skin's own file (a Mod Loader mod's data INI, a manifest line)
    folder_name = 64, id_bytes = 32,
    model_files = 32, model_file_bytes = 4 * 1024 * 1024, model_total_bytes = 8 * 1024 * 1024,   -- [RS.3] the slot's 8 MiB window
    model_levels = 3, folder_entries = 128,
    skins_per_character = 99, skin_folders = 256, character_folders = 16,
    picture_bytes = 4 * 1024 * 1024, picture_side = 4096,
}

-- skin_for and the character folders (lower case, letters and digits only) -> the base entry's name (feat/sh_skins.lua K.INI_BASE, with e102)
I.BASES = { sonic = "sonic", miles = "tails", tails = "tails", knuckles = "knuckles", amy = "amy", big = "big", gamma = "gamma", e102 = "gamma",
            eggman = "eggman", tikal = "tikal" }
-- the built-in skins' picture folders (beta 1): a folder named like a built-in skin's id (the registry's, feat/sh_skins.lua: never named here) is that skin's pictures folder, not a custom skin;
-- its skin.ini is not read
function I.IsBuiltinFolder(name)
    local K = GSA1.Skins
    local e = K and K.SKINS and K.SKINS[string.lower(tostring(name or ""))]
    return e ~= nil and not e.custom
end

-- THE KEY TABLE (keys 6.1; the help lines are the guide's, plan100s2/keys Appendix A). kind: base, text, hex, bool, path, enum
I.KEYS = {
    { key = "skin_for", kind = "base", help = "The character the skin is for", values = "Sonic, Miles, Knuckles, Amy, Big, Gamma, Eggman, Tikal",
      doc_default = "the character folder it is in" },
    { key = "char_name", kind = "text", help = "The name under the character on Character Select", values = "text, up to 64 characters",
      doc_default = "the folder's name" },
    { key = "char_color", kind = "hex", help = "The name's colour", values = "6 hex digits, with or without #", doc_default = "the character's own name colour" },
    { key = "auto_generate_name", kind = "bool", default = true,
      help = "true: G-SA1 makes the name picture each time the game starts. false: your picture at name_tex_location is used", values = "true / false", doc_default = "true" },
    { key = "name_tex_location", kind = "path", default = "[skin folder]/HUD/name.png", help = "Your name picture (4:1, for example 1024 x 256)",
      values = "a place in the skin's folder, .png or .jpg", doc_default = "[skin folder]/HUD/name.png" },
    { key = "char_nameplate", kind = "text", help = "The text of the box under the name", values = "text, up to 64 characters", doc_default = "char_name" },
    { key = "auto_generate_nameplate", kind = "bool", default = true, help = "As auto_generate_name, for the nameplate", values = "true / false", doc_default = "true" },
    { key = "nameplate_tex_location", kind = "path", default = "[skin folder]/HUD/nameplate.png", help = "Your nameplate picture (8:1, for example 2048 x 256)",
      values = "a place in the skin's folder", doc_default = "[skin folder]/HUD/nameplate.png" },
    { key = "use_life_icon", kind = "bool", default = false, help = "Your picture in place of the character's icon by the lives", values = "true / false",
      doc_default = "false" },
    { key = "life_icon_location", kind = "path", default = "[skin folder]/HUD/life.png", help = "The life icon (square, for example 128 x 128)",
      values = "a place in the skin's folder", doc_default = "[skin folder]/HUD/life.png" },
    { key = "upgrade_model_compatibility", kind = "enum", enum = { full = true, partial = true, none = true, auto = true }, default = "auto",
      help = "Which upgrade models (the Crystal Ring, the Light Speed Shoes) the skin may show when the game shows them: full = the skin's own pieces, else the game's where they fit "
          .. "the skin; partial = the skin's own pieces only; none = never; auto = G-SA1 measures what fits. The upgrade circle on Character Select shows it: green, yellow or red",
      values = "full, partial, none, auto", doc_default = "auto" },
    { key = "voice", kind = "bool", default = true, help = "false: the skin is silent: no voice lines, every sound effect stays", values = "true / false",
      doc_default = "true (the character's own voice)" },
    { key = "glow_color", kind = "hex", help = "The colour of the glow while a Light Speed Dash is charged; 000000 for no glow", values = "6 hex digits, with or without #",
      doc_default = "the game's blue" },
    { key = "trail_color", kind = "hex",
      help = "The colour of the Light Speed charge's sparkles and streaks. Only the hue is used: the trails keep the game's brightness, so a grey, white or black keeps the game's blue",
      values = "6 hex digits, with or without #", doc_default = "the game's blue" },
    -- 1.0.0-beta2 (the owner's answer 52, rounds plan 14.1bu: "Add a super_glow: in the ini file"): the glow's colour while the skin is Super. The owner wrote it with ':', so the reader
    -- also takes "super_glow:" (this key only), with a note on its line
    { key = "super_glow", kind = "hex",
      help = "The colour of the glow while the skin is Super (a Light Speed Dash charged as Super Sonic); glow_color and trail_color stay the normal form's. 000000: the Super form's own glow",
      values = "6 hex digits, with or without #", doc_default = "the Super form's own glow" },
}
I.KEY = {}
for i, row in ipairs(I.KEYS) do
    row.order = i
    I.KEY[row.key] = row
end

-- small helpers ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local sfind, ssub, slower, sbyte, sgsub, smatch, sformat = string.find, string.sub, string.lower, string.byte, string.gsub, string.match, string.format

-- spaces and tabs off both ends, in time linear in the line's length (r1b-fix-gsa1: the unanchored "[ \t]+$" of the first version tried every start inside a run of blanks, quadratic: a crafted
-- 61,468-byte skin.ini took 2.7 s in I.Parse, r1b-verify-gsa1's fail 1)
local function trim(s)
    local a, b = 1, #s
    while a <= b do
        local c = sbyte(s, a)
        if c ~= 32 and c ~= 9 then break end
        a = a + 1
    end
    while b >= a do
        local c = sbyte(s, b)
        if c ~= 32 and c ~= 9 then break end
        b = b - 1
    end
    return ssub(s, a, b)
end
I.Trim = trim

-- control bytes (below 32, and 127) removed; cut to n bytes, never inside a UTF-8 sequence
function I.CleanText(s, n)
    if type(s) ~= "string" then return nil end
    s = sgsub(s, "[%z\1-\31\127]", "")
    n = n or I.CAPS.text_bytes
    if #s > n then
        local cut = n
        -- back off continuation bytes (0x80-0xBF) so the cut is at a character's start
        while cut > 0 do
            local b = sbyte(s, cut + 1)
            if not b or b < 0x80 or b >= 0xC0 then break end
            cut = cut - 1
        end
        s = ssub(s, 1, cut)
    end
    return s
end

-- "3900b5", "#3900B5", "0x3900b5" -> "3900b5"; anything else nil (keys 3.4)
function I.Hex(v)
    if type(v) ~= "string" then return nil end
    v = trim(v)
    if ssub(v, 1, 1) == "#" then
        v = ssub(v, 2)
    elseif slower(ssub(v, 1, 2)) == "0x" then
        v = ssub(v, 3)
    end
    if #v ~= 6 or not smatch(v, "^%x%x%x%x%x%x$") then return nil end
    return slower(v)
end

local TRUE = { ["true"] = true, yes = true, on = true, ["1"] = true }
local FALSE = { ["false"] = true, no = true, off = true, ["0"] = true }
-- true / false, yes / no, on / off, 1 / 0, any case; anything else nil
function I.Bool(v)
    if type(v) == "boolean" then return v end
    if type(v) ~= "string" then return nil end
    v = slower(trim(v))
    if TRUE[v] then return true end
    if FALSE[v] then return false end
    return nil
end

-- whether a hex colour has a hue (not a grey: the three channels differ), and the hue in degrees (keys 3.3; libsa1 sk_hue_of keeps only the hue)
function I.HasHue(hex)
    hex = I.Hex(hex)
    if not hex then return false end
    local r, g, b = tonumber(ssub(hex, 1, 2), 16), tonumber(ssub(hex, 3, 4), 16), tonumber(ssub(hex, 5, 6), 16)
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    if hi == lo then return false end
    local d, h = hi - lo
    if hi == r then
        h = ((g - b) / d) % 6
    elseif hi == g then
        h = (b - r) / d + 2
    else
        h = (r - g) / d + 4
    end
    return true, h * 60
end

-- the edit distance of two short words, bounded (at most 32 bytes each): exact up to cap, cap + 1 beyond (two reused rows, no table a call; a length difference over cap or a row whose
-- smallest value passes cap ends it at once)
local ROW_A, ROW_B = {}, {}
local function edits(a, b, cap)
    local la, lb = #a, #b
    if la > 32 or lb > 32 then return 99 end
    if la - lb > cap or lb - la > cap then return cap + 1 end
    local prev, cur = ROW_A, ROW_B
    for j = 0, lb do prev[j] = j end
    for i = 1, la do
        cur[0] = i
        local ca, rowmin = sbyte(a, i), i
        for j = 1, lb do
            local v = prev[j] + 1
            local w = cur[j - 1] + 1
            if w < v then v = w end
            w = prev[j - 1] + ((ca == sbyte(b, j)) and 0 or 1)
            if w < v then v = w end
            cur[j] = v
            if v < rowmin then rowmin = v end
        end
        if rowmin > cap then return cap + 1 end
        prev, cur = cur, prev
    end
    return prev[lb]
end
-- a known key an unknown one is near (within two edits, or "colour" for "color"); nil: none
function I.NearKey(k)
    if type(k) ~= "string" or #k > 32 then return nil end
    k = slower(k)
    local c = sgsub(k, "colour", "color")
    if I.KEY[c] and c ~= k then return c end
    local best, bestd
    for _, row in ipairs(I.KEYS) do
        local d = edits(k, row.key, 2)
        if d <= 2 and (not bestd or d < bestd) then best, bestd = row.key, d end
    end
    return best
end

-- the case-insensitive, then byte, order of names (the scan's and the hosts' order: SK4)
function I.Less(a, b)
    local la, lb = slower(a), slower(b)
    if la ~= lb then return la < lb end
    return a < b
end
function I.Sorted(list)
    local out = {}
    for i, v in ipairs(list or {}) do out[i] = v end
    table.sort(out, I.Less)
    return out
end

-- a name file.Find gave, as a folder or file name G-SA1 uses: 1-64 bytes (I.CAPS.folder_name), not "." or "..", no / \ : control * ? " < > |
function I.SafeName(name, max)
    if type(name) ~= "string" or name == "" or #name > (max or I.CAPS.folder_name) then return false end
    if name == "." or name == ".." then return false end
    if sfind(name, "[%z\1-\31\127/\\:%*%?\"<>|]") then return false end
    return true
end

-- PATHS ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- I.Path(location, opts) -> the path inside the skin folder ("HUD/name.png") | nil, why. opts: max (bytes, default 260), levels (folders, default 8), exts ({ png = true, ... }: the ending, lower
-- case), token (false: "[skin folder]" is not allowed). "\" is "/"; "[skin folder]" in any case only at the start, followed by "/"; a leading "/" is the folder's root; refused: an empty, "." or
-- ".." part (and a part of dots only), ":", a control byte, * ? " < > |, longer than max, deeper than levels, an ending not in exts
function I.Path(loc, opts)
    opts = opts or {}
    if type(loc) ~= "string" then return nil, "not text" end
    local max = opts.max or I.CAPS.path_bytes
    if #loc > max then return nil, sformat("longer than %d bytes", max) end
    local s = sgsub(loc, "\\", "/")
    local low = slower(s)
    local TOKEN = "[skin folder]"
    if ssub(low, 1, #TOKEN) == TOKEN then
        if opts.token == false then return nil, "[skin folder] is not allowed here" end
        s = ssub(s, #TOKEN + 1)
        if s ~= "" and ssub(s, 1, 1) ~= "/" then return nil, "[skin folder] must be followed by /" end
    elseif sfind(low, TOKEN, 1, true) then
        return nil, "[skin folder] only at the start"
    end
    if ssub(s, 1, 1) == "/" then s = ssub(s, 2) end
    if s == "" then return nil, "names no file" end
    if sfind(s, "[%z\1-\31\127]") then return nil, "a control character" end
    if sfind(s, ":", 1, true) then return nil, "a ':' (a drive or a stream)" end
    if sfind(s, "[%*%?\"<>|]") then return nil, "one of * ? \" < > |" end
    local parts, n = {}, 0
    local pos = 1
    while true do
        local a = sfind(s, "/", pos, true)
        local part = ssub(s, pos, (a or 0) - 1)
        if not a then part = ssub(s, pos) end
        if part == "" then return nil, "an empty part (//)" end
        if smatch(part, "^%.+$") then return nil, "a '.' or '..' part" end
        n = n + 1
        parts[n] = part
        if not a then break end
        pos = a + 1
    end
    if n - 1 > (opts.levels or I.CAPS.path_levels) then return nil, sformat("deeper than %d folders", opts.levels or I.CAPS.path_levels) end
    if opts.exts then
        local ext = smatch(slower(parts[n]), "%.([%w]+)$")
        if not (ext and opts.exts[ext]) then return nil, "not a picture of the kinds read" end
    end
    return table.concat(parts, "/")
end

-- whether a path names a program file: every .dll and .exe in any case (Windows drops trailing dots and spaces from a name: "x.dll." opens x.dll), or a path of `never` (resolved, case-insensitive)
local function canon(rel)
    rel = slower(sgsub(tostring(rel or ""), "\\", "/"))
    rel = sgsub(rel, "[%. ]+$", "")
    rel = sgsub(rel, "[%. ]+/", "/")
    return rel
end
function I.IsProgram(rel, never)
    local c = canon(rel)
    if smatch(c, "%.dll$") or smatch(c, "%.exe$") then return true end
    for _, p in ipairs(never or {}) do
        local r = I.Path(p, { token = false })
        if r and canon(r) == c then return true end
    end
    return false
end

I.opened, I.programs = I.opened or 0, I.programs or 0
-- THE one open of a skin folder's file ([RS2.15]): folder is "gsa1/skins/<character>/<skin folder>" as the scan found it; rel a path inside it; never the caller's never-open list
function I.Open(folder, rel, never)
    if type(folder) ~= "string" or ssub(folder, 1, 11) ~= "gsa1/skins/" then return nil, "not a skin folder" end
    local r, why = I.Path(rel, { token = false })
    if not r then return nil, why end
    if I.IsProgram(r, never) then
        I.programs = I.programs + 1
        return nil, "a program file: never opened"
    end
    if not (file and file.Open) then return nil, "no file.Open" end
    local ok, f = pcall(file.Open, folder .. "/" .. r, "rb", "DATA")
    if not ok or not f then return nil, "could not be opened" end
    I.opened = I.opened + 1
    return f
end

-- the whole file through I.Open: data, size | nil, why ("read N of M bytes" when Garry's Mod hands fewer bytes than the file has); max: refused before reading when larger
function I.Read(folder, rel, max, never)
    local f, why = I.Open(folder, rel, never)
    if not f then return nil, why end
    local okz, size = pcall(f.Size, f)
    size = okz and tonumber(size) or nil
    if not size or size < 0 then
        pcall(f.Close, f)
        return nil, "its size is not known"
    end
    if max and size > max then
        pcall(f.Close, f)
        return nil, sformat("%d bytes (the most is %d)", size, max)
    end
    local data = ""
    if size > 0 then
        local okr, d = pcall(f.Read, f, size)
        data = okr and type(d) == "string" and d or ""
    end
    pcall(f.Close, f)
    if #data ~= size then return nil, sformat("read %d of %d bytes", #data, size) end
    return data, size
end

-- the first n bytes through I.Open: head, size | nil, why
function I.ReadHead(folder, rel, n, never)
    local f, why = I.Open(folder, rel, never)
    if not f then return nil, why end
    local okz, size = pcall(f.Size, f)
    size = okz and tonumber(size) or -1
    local want = math.max(0, math.min(n or 8, size))
    local data = ""
    if want > 0 then
        local okr, d = pcall(f.Read, f, want)
        data = okr and type(d) == "string" and d or ""
    end
    pcall(f.Close, f)
    if #data ~= want then return nil, sformat("read %d of %d bytes", #data, want) end
    return data, size
end

-- NAMES ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- a folder's name -> its console name; taken(id) -> true while another character, alias, built-in or earlier custom skin has it
function I.IdOf(name, taken)
    local s = slower(tostring(name or ""))
    s = sgsub(s, "[^a-z0-9]+", "_")
    s = sgsub(s, "^_+", "")
    s = sgsub(s, "_+$", "")
    if s == "" then s = "skin" end
    if smatch(s, "^%d") then s = "skin_" .. s end
    local MAX = I.CAPS.id_bytes
    if #s > MAX then s = sgsub(ssub(s, 1, MAX), "_+$", "") end
    local id, n = s, 1
    while type(taken) == "function" and taken(id) and n < 1000 do
        n = n + 1
        local suf = "_" .. n
        id = sgsub(ssub(s, 1, MAX - #suf), "_+$", "") .. suf
    end
    return id
end

-- THE READER -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local PIC_EXTS = { png = true, jpg = true, jpeg = true }

-- one value of a known key, by its row's kind: the value | nil, the rule (never the text written: the log goes to the project)
function I.Value(row, v)
    local k = row.kind
    if k == "base" then
        local n = sgsub(slower(tostring(v)), "[^a-z0-9]", "")
        local b = I.BASES[n]
        if not b then return nil, "is none of Sonic, Miles, Knuckles, Amy, Big, Gamma, Eggman, Tikal" end
        return b
    elseif k == "text" then
        local s = I.CleanText(v, I.CAPS.text_bytes)
        if not s or trim(s) == "" then return nil, "is empty: the default is used" end
        return s
    elseif k == "hex" then
        local h = I.Hex(v)
        if not h then return nil, "is not 6 hex digits like 3900b5: ignored" end
        return h
    elseif k == "bool" then
        local b = I.Bool(v)
        if b == nil then return nil, "is not true or false: the default is used" end
        return b
    elseif k == "path" then
        local r, why = I.Path(v, { max = I.CAPS.location_bytes, exts = PIC_EXTS })
        if not r then return nil, "is not a place in the skin's folder (" .. tostring(why) .. "): the default is used" end
        return "[skin folder]/" .. r
    elseif k == "enum" then
        local e = slower(trim(tostring(v)))
        if not row.enum[e] then return nil, "is not one of " .. row.values .. ": the default is used" end
        return e
    end
    return nil, "is of no known kind"
end

local function parse(bytes)
    local C = I.CAPS
    if type(bytes) ~= "string" then return nil, "not text" end
    if #bytes > C.ini_bytes then return nil, sformat("skin.ini is %d bytes (the most is %d)", #bytes, C.ini_bytes) end
    local z = sfind(bytes, "%z")
    if z then return nil, sformat("not a text file (a zero byte at offset %d)", z - 1) end
    local out = { keys = {}, given = {}, lines = {}, extra = {}, notes = {}, prose = 0, blank = 0, comments = 0, nlines = 0, bom = false, unknown = 0, more_notes = 0,
                  sections = 0 }
    local function note(n, text)
        if #out.notes < C.notes then
            out.notes[#out.notes + 1] = { line = n, text = text }
        else
            out.more_notes = out.more_notes + 1
        end
    end
    local s = bytes
    if ssub(s, 1, 3) == "\239\187\191" then
        s = ssub(s, 4)
        out.bom = true
    end
    s = sgsub(sgsub(s, "\r\n", "\n"), "\r", "\n")
    local pos, len, n = 1, #s, 0
    while pos <= len do
        local nl = sfind(s, "\n", pos, true)
        local line = ssub(s, pos, (nl or (len + 1)) - 1)
        pos = (nl or len) + 1
        n = n + 1
        if n > C.ini_lines then
            note(n, sformat("more than %d lines: the rest is not read", C.ini_lines))
            n = n - 1
            break
        end
        if #line > C.line_bytes then
            note(n, sformat("over %d bytes: skipped", C.line_bytes))
        else
            local cut = sfind(line, "##", 1, true)
            if cut then
                line = ssub(line, 1, cut - 1)
                out.comments = out.comments + 1
            end
            local t = trim(line)
            local first = ssub(t, 1, 1)
            if t == "" then
                if not cut then out.blank = out.blank + 1 end
            elseif first == "#" or first == ";" then
                out.comments = out.comments + 1
            elseif smatch(t, "^%[.*%]$") then
                out.sections = out.sections + 1
                note(n, "a [section] line: skin.ini has none, skipped")
            else
                local key, value = smatch(t, "^([%a_][%w_]*)[ \t]*=(.*)$")
                local colon = false
                if not key then
                    -- (1.0.0-beta2, the owner's answer 52: "super_glow:" as the owner wrote it is read as super_glow=, with a note; every other "key:" line stays plain words)
                    local k2, v2 = smatch(t, "^([%a_][%w_]*)[ \t]*:(.*)$")
                    if k2 and slower(k2) == "super_glow" then key, value, colon = k2, v2, true end
                end
                if colon then note(n, "super_glow written with ':': read as super_glow=") end
                if not key then
                    out.prose = out.prose + 1
                else
                    key = slower(key)
                    value = trim(value)
                    local q = ssub(value, 1, 1)
                    if #value >= 2 and (q == "\"" or q == "'") and ssub(value, -1) == q then value = ssub(value, 2, -2) end
                    local row = I.KEY[key]
                    if row then
                        local v, why = I.Value(row, value)
                        if v == nil then
                            note(n, key .. " " .. why)
                        else
                            if out.given[key] then note(n, key .. " is given twice: the later is used") end
                            out.keys[key], out.given[key], out.lines[key] = v, true, n
                        end
                    else
                        out.unknown = out.unknown + 1
                        -- (the near-miss search only while notes are still kept: the work stays bounded on a file of 2,000 unknown lines)
                        local near = #out.notes < C.notes and I.NearKey(key) or nil
                        if out.nextra == nil then out.nextra = 0 end
                        if out.nextra < C.unknown_keys and #key <= 64 and out.extra[key] == nil then
                            out.extra[key] = I.CleanText(value, 64)
                            out.nextra = out.nextra + 1
                        end
                        note(n, "unknown key" .. (near and ("; did you mean " .. near .. "?") or ": kept, not used"))
                    end
                end
            end
        end
    end
    out.nlines = n
    return out
end

-- skin.ini's bytes -> the parse | nil, why; never raises (a Lua error becomes "G-SA1 error: ...")
function I.Parse(bytes)
    local ok, res, why = pcall(parse, bytes)
    if not ok then return nil, "G-SA1 error while reading skin.ini: " .. tostring(res) end
    return res, why
end

-- THE MERGE (keys 3.5): fields[key] and key_source[key] = "skin.ini" | "mod" | "default". parsed: I.Parse's result or nil. from_mod: the Mod Loader branch's typed values or nil (each checked again here
-- by its row's kind). base = { skin_for = the character folder's base entry name, folder_name = the skin folder's name, color = the base's name colour (6 hex), plate_from = "author" (default) | "name" }:
-- answer 41: with plate_from "name" the mod's plate (BY <author>) is left out, so the plate is the name. A skin.ini's own char_nameplate always wins
function I.Merge(parsed, from_mod, base)
    base = base or {}
    local keys = parsed and parsed.keys or {}
    local fields, source = {}, {}
    for _, row in ipairs(I.KEYS) do
        local k, v, src = row.key, nil, nil
        if keys[k] ~= nil then
            v, src = keys[k], "skin.ini"
        elseif type(from_mod) == "table" and from_mod[k] ~= nil and not (k == "char_nameplate" and base.plate_from == "name") then
            local fm = from_mod[k]
            if row.kind == "path" then
                fm = nil                                   -- a mod's picture is a pack entry, never a path of the mod's text
            elseif row.kind == "text" then
                fm = I.CleanText(type(fm) == "string" and fm or nil, I.CAPS.text_bytes)
                if fm and trim(fm) == "" then fm = nil end
            elseif row.kind == "hex" then
                fm = I.Hex(fm)
            elseif row.kind == "bool" then
                fm = I.Bool(fm)
            elseif row.kind == "base" or row.kind == "enum" then
                fm = I.Value(row, fm)
            end
            if fm ~= nil then v, src = fm, "mod" end
        end
        if v == nil then
            src = "default"
            if k == "skin_for" then
                v = base.skin_for
            elseif k == "char_name" then
                v = I.CleanText(tostring(base.folder_name or ""), I.CAPS.text_bytes)
                if not v or trim(v) == "" then v = "Custom skin" end
            elseif k == "char_color" then
                v = I.Hex(base.color) or "0053fa"
            elseif k == "char_nameplate" then
                v = fields.char_name
            else
                v = row.default
            end
        end
        fields[k], source[k] = v, src
    end
    return fields, source
end

-- HEADERS ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function be16(s, i) local a, b = sbyte(s, i, i + 1) return (a or 0) * 256 + (b or 0) end
local function be32(s, i) local a, b, c, d = sbyte(s, i, i + 3) return (((a or 0) * 256 + (b or 0)) * 256 + (c or 0)) * 256 + (d or 0) end
-- a PNG's or JPEG's size from its first bytes (the HUD's own pictures only: libsa1 reads every model picture): w, h, "png" | "jpeg" | nil, why
function I.PictureSize(head)
    if type(head) ~= "string" or #head < 4 then return nil, "too short to be a picture" end
    if ssub(head, 1, 8) == "\137PNG\r\n\26\n" then
        if #head < 24 or ssub(head, 13, 16) ~= "IHDR" then return nil, "a PNG without its header" end
        local w, h = be32(head, 17), be32(head, 21)
        if w < 1 or h < 1 then return nil, "a PNG of no size" end
        return w, h, "png"
    end
    if sbyte(head, 1) == 0xFF and sbyte(head, 2) == 0xD8 then
        local i, steps = 3, 0
        while i + 3 <= #head and steps < 256 do
            steps = steps + 1
            if sbyte(head, i) ~= 0xFF then return nil, "a JPEG with a broken segment" end
            local m = sbyte(head, i + 1)
            if m == 0xFF then
                i = i + 1
            elseif m == 0xD8 or m == 0x01 or (m >= 0xD0 and m <= 0xD7) then
                i = i + 2
            elseif m == 0xD9 or m == 0xDA then
                return nil, "a JPEG whose size comes after its picture data"
            else
                local L = be16(head, i + 2)
                if L < 2 then return nil, "a JPEG with a broken segment" end
                if m >= 0xC0 and m <= 0xCF and m ~= 0xC4 and m ~= 0xC8 and m ~= 0xCC then
                    if i + 8 > #head then return nil, "a JPEG cut short" end
                    local h, w = be16(head, i + 5), be16(head, i + 7)
                    if w < 1 or h < 1 then return nil, "a JPEG of no size" end
                    return w, h, "jpeg"
                end
                i = i + 2 + L
            end
        end
        return nil, "a JPEG whose size is not in its first bytes"
    end
    return nil, "not a PNG or JPEG picture"
end

-- the kinds of file G-SA1 knows by their first bytes ([RS2.10]: a log names a magic only when it is one of these)
I.MAGICS = {
    { "SA1MDL", "SA1MDL", "a Sonic Adventure model (.sa1mdl)" },
    { "SA2MDL", "SA2MDL", "a Chunk model (.sa2mdl, the Sonic Adventure 2 kind); this version reads .sa1mdl models only (Chunk models come with 2.0)" },
    { "SA2BMDL", "SA2BMDL", "a GameCube model (.sa2bmdl)" },
    { "SA1LVL", "SA1LVL", "a level file, not a model" },
    { "SA2LVL", "SA2LVL", "a level file, not a model" },
    { "SA2BLVL", "SA2BLVL", "a level file, not a model" },
}
-- the first 8 bytes of a model file -> true, version | false, why, magic name (nil: unknown first bytes)
function I.ModelHead(head)
    if type(head) ~= "string" or #head < 8 then return false, "shorter than 8 bytes" end
    if ssub(head, 1, 6) == "SA1MDL" and sbyte(head, 7) == 0 then return true, sbyte(head, 8), "SA1MDL" end
    for _, m in ipairs(I.MAGICS) do
        if ssub(head, 1, #m[2]) == m[2] and m[1] ~= "SA1MDL" then return false, m[3], m[1] end
    end
    return false, "not a model file (unknown first bytes)", nil
end

-- THE IDENTITY'S HASH (gsa1 4.10): 8 hex digits of util.SHA256 where Garry's Mod has it, else of util.CRC, else FNV-1a 32 here; I.HashKind says which
local function fnv(s)
    local h = 2166136261
    for i = 1, #s do
        local b = sbyte(s, i)
        if bit then
            h = bit.bxor(h, b)
            if h < 0 then h = h + 4294967296 end
        else
            h = (h - h % 256) + ((h % 256 + b) % 256)       -- (no bit library: a byte mix in its place, still deterministic)
        end
        -- h * 16777619 mod 2^32 without passing 2^53: 16777619 = 2^24 + 403
        h = (h * 403 + (h % 256) * 16777216) % 4294967296
    end
    return sformat("%08x", h)
end
function I.Hash8(s)
    s = tostring(s or "")
    if util and util.SHA256 then
        local ok, h = pcall(util.SHA256, s)
        if ok and type(h) == "string" and #h >= 8 then return slower(ssub(h, 1, 8)), "SHA-256" end
    end
    if util and util.CRC then
        local ok, h = pcall(util.CRC, s)
        if ok and tonumber(h) then return sformat("%08x", tonumber(h) % 4294967296), "CRC-32" end
    end
    return fnv(s), "FNV-1a"
end
I.Fnv = fnv
