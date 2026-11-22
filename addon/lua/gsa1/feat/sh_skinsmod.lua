-- G-SA1 1.0.0-beta1b: Sonic Adventure DX Mod Loader mods as skins, THE PURE READERS (lane r1b-modloader; sadc docs/research/gsa1_100_skins.md 3.13.2-3.13.7 with
-- its Review 2's RS2.5, RS2.9, RS2.10; the lane's detail: sadc build/research/plan100s2/modloader/section.md 2-8). Both realms, no engine call, so the tests run
-- it as it is in Garry's Mod's own LuaJIT (tests/feat_skinsmod_test.lua, MLT1). The client's branch of the skins scan is feat/cl_skinsmod.lua (GSA1.SkinsMod).
-- What a Mod Loader mod folder holds (READ: the Mod Loader's public repository github.com/X-Hax/sadx-mod-loader, no licence named; its INI rules from
-- github.com/sonicretro/mod-loader-common IniFile.cpp, none stated; the Manager's files from github.com/X-Hax/SA-Mod-Manager, MIT; read only, no code copied):
--   mod.ini            the root group's Name, Author, Version, Description, ModID, CHRMODELSData (its data INI), DLLFile (its program: NEVER opened), EXEFile;
--                      the group [Config]'s IncludeDirCount and IncludeDir<N> (each overridden by the first group of config.ini that holds IncludeDir<N>)
--   the data INI       [Exports] (name = type), [Files] (path = type|...), [Item0] .. [Item9998] (Export, Index, Label, Field)
--   configschema.xml   the Manager's settings (Groups > Group > Property > HelpText; Enums > Enum > EnumMember)
--   config.ini         the owner's choices in the Mod Manager ([Group] Property=value); the Loader itself reads only IncludeDir<N> from it
--   mod.manifest       path TAB size TAB sha256, one line a file
-- RULES (gsa1_100_skins.md 0.3 items 6, 10, 11, 13): the Mod Loader's own INI rules, not skin.ini's; nothing is ever written; no string of any mod is in this
-- file (its only words are the Mod Loader's format words and SADX's six character words of its export names); a data INI's indices are the PC game's and
-- never a Dreamcast row, node or table; every reader takes a string and returns a table or nil and why, never raises a Lua error, and checks each cap before
-- the work it bounds. [RS2.5] A mod's text becomes Lua strings only where they are kept: Garry's Mod's LuaJIT hashes a string from four 4-byte windows, so many
-- strings alike outside them would intern in quadratic time. So the readers walk a text by positions, an item's label stays a place in the text (the module
-- reads it there), the XML reader makes at most 2,048 strings longer than 12 bytes (LuaJIT's windows cover every byte of a shorter one), and a manifest line
-- is found through a hash keyed at load, never through a string of its path.
-- The readers are GSA1.SkinsModRead. GSA1.SkinsMod is the client's branch (feat/cl_skinsmod.lua: Claims, Read, the rows), absent until that file loads, so feat/cl_skinsfile.lua's first
-- look (in its own main chunk, before cl_skinsmod.lua loads) says of a mod "this version's Mod Loader reader is not loaded", which is true then; its look one frame later reads it.
GSA1 = GSA1 or {}
local M = GSA1.SkinsModRead or {}
GSA1.SkinsModRead = M

local byte, sub, find, char, fmt, concat, lower = string.byte, string.sub, string.find, string.char, string.format, table.concat, string.lower
local floor = math.floor

-- the caps (gsa1_100_skins.md 3.13.3 with RS2.5; the manifest's "sized" is this lane's: at most 256 listed files are size-checked at a scan, so at most 256
-- path strings are made from it; the rest is counted)
M.CAPS = {
    modini   = { bytes = 65536, lines = 2000, sections = 64, keys = 1000, line = 1023, kept = 64, pairs = 32, includes = 16 },
    config   = { bytes = 65536, lines = 2000, sections = 64, keys = 1000, line = 1023, kept = 256, pairs = 0, includes = 16 },
    data     = { bytes = 524288, lines = 24576, sections = 4200, keys = 20000, line = 1023, exports = 256, files = 64, items = 4096, item_max = 9998,
                 label = 255, index = 65535, path = 260 },
    xml      = { bytes = 65536, depth = 8, elements = 512, attrs = 16, name = 64, value = 256, text = 1024, long = 2048, long_len = 12, settings = 64,
                 enums = 32, members = 64 },
    manifest = { bytes = 262144, lines = 4096, line = 1024, size_digits = 10, path = 260, levels = 8, sized = 256 },
    name = 64,                       -- a skin's name and plate from mod.ini (3.13.6)
}

-- SADX's own export names: ___<CHARACTER>_<ARRAY>; the six character words (the only words of a mod format in code) -> G-SA1's entry names
M.CHARACTERS = { SONIC = "sonic", MILES = "tails", KNUCKLES = "knuckles", AMY = "amy", E102 = "gamma", BIG = "big" }
-- the data INI's export types -> an item's kind (3.13.3): object, action (actionarray with Field=object), attach; motion counted, never used
M.KINDS = { modelarray = "object", basicdxmodelarray = "object", chunkmodelarray = "object", modelsarray = "attach", actionarray = "action",
            motionarray = "motion" }
-- the [Files] types the Mod Loader loads as a model (one loader that decides by the magic: dxfmt, READ DLLData.cpp)
M.MODEL_TYPES = { model = true, basicmodel = true, basicdxmodel = true, chunkmodel = true }
M.FILE_TYPES = { model = true, basicmodel = true, basicdxmodel = true, chunkmodel = true, landtable = true, animation = true }
-- mod.ini: the root keys G-SA1 reads (3.13.2), the [Config] keys, and the groups it looks at
M.MODINI_KEYS = { "Name", "Author", "Version", "Description", "ModID", "Category", "CHRMODELSData", "DLLFile", "EXEFile" }

-- ---- in-place helpers ------------------------------------------------------------------------------------------------------------------------------------

-- the bytes s..e with the Mod Loader's escapes undone (\n LF, \r CR, any other byte itself; a \ at the very end stays). A \ before the line's own CRLF is an
-- escaped LF: the Loader reads the file in text mode, where CRLF reads as LF (walk ends such a range at the LF)
local function unesc(text, s, e, esc)
    if e < s then return "" end
    if not esc then return sub(text, s, e) end
    local out, i, run = {}, s, s
    while i <= e do
        if byte(text, i) == 92 and i < e then
            if i > run then out[#out + 1] = sub(text, run, i - 1) end
            local c = byte(text, i + 1)
            if c == 13 and i + 2 <= e and byte(text, i + 2) == 10 then
                out[#out + 1] = "\n"
                i = i + 3
            else
                out[#out + 1] = (c == 110 and "\n") or (c == 114 and "\r") or char(c)
                i = i + 2
            end
            run = i
        else
            i = i + 1
        end
    end
    if run <= e then out[#out + 1] = sub(text, run, e) end
    return concat(out)
end
M.Unescape = unesc

local function fold(b)
    if b >= 65 and b <= 90 then return b + 32 end
    return b
end

-- whether text[s..e] (escapes undone when esc) equals lit; ci: ignoring ASCII case. No string is made
local function eq_at(text, s, e, esc, lit, ci)
    local L = #lit
    if not esc then
        if e - s + 1 ~= L then return false end
        for i = 0, L - 1 do
            local a, b = byte(text, s + i), byte(lit, i + 1)
            if a ~= b and not (ci and fold(a) == fold(b)) then return false end
        end
        return true
    end
    local i, j = s, 1
    while i <= e do
        local a = byte(text, i)
        if a == 92 and i < e then
            a = byte(text, i + 1)
            if a == 13 and i + 2 <= e and byte(text, i + 2) == 10 then
                a = 10
                i = i + 1
            elseif a == 110 then a = 10 elseif a == 114 then a = 13 end
            i = i + 2
        else
            i = i + 1
        end
        if j > L then return false end
        local b = byte(lit, j)
        if a ~= b and not (ci and fold(a) == fold(b)) then return false end
        j = j + 1
    end
    return j == L + 1
end
M.EqAt = eq_at

-- text[s..e] = prefix .. a decimal number written the way C++'s to_string writes it (no sign, no leading zero), at most max: the number, else nil
local function prefix_num(text, s, e, esc, prefix, max)
    local L = #prefix
    if esc then
        -- escapes undone first, as the Loader names its groups and keys ("Item\5" is Item5); a short string only (at most 2 x (prefix + 5 digits) bytes looked at)
        if e - s + 1 > 2 * (L + 5) then return nil end
        text = unesc(text, s, e, true)
        s, e = 1, #text
    end
    local d = e - s + 1 - L
    if d < 1 or d > 5 then return nil end
    for i = 0, L - 1 do
        if byte(text, s + i) ~= byte(prefix, i + 1) then return nil end
    end
    local v = 0
    for i = s + L, e do
        local b = byte(text, i)
        if b < 48 or b > 57 then return nil end
        v = v * 10 + (b - 48)
    end
    if d > 1 and byte(text, s + L) == 48 then return nil end
    if v > max then return nil end
    return v
end

-- the decimal number of text[s..e] (1 .. digits digits, no sign), else nil
local function digits_at(text, s, e, digits)
    local d = e - s + 1
    if d < 1 or d > digits then return nil end
    local v = 0
    for i = s, e do
        local b = byte(text, i)
        if b < 48 or b > 57 then return nil end
        v = v * 10 + (b - 48)
    end
    return v
end

-- a mod's text as a name: control bytes removed, at most max bytes, never cut inside a UTF-8 character
function M.Clean(s, max)
    if type(s) ~= "string" then return "" end
    s = string.gsub(s, "[%z\1-\31\127]", "")
    max = max or M.CAPS.name
    if #s > max then
        local cut = max
        while cut > 0 do
            local b = byte(s, cut + 1)
            if not b or b < 128 or b >= 192 then break end
            cut = cut - 1
        end
        s = sub(s, 1, cut)
    end
    return s
end

-- ---- the Mod Loader's INI rules (READ IniFile.cpp; gsa1_100_skins.md 3.13.3; re-READ by r1b-fix-modloader, a read-only fetch, summarised) --------------------
-- The Loader opens the file in text mode (CRLF reads as LF) and reads it a line at a time (fgets, 1,023 bytes at most). A line runs to its LF; a blank line is
-- skipped. In a line, \ escapes the next byte (the line's own LF too), and an unescaped ; or CR ends what is read of it (the rest up to the LF is not seen).
-- A line whose first byte is [ and that holds an unescaped ] before that end is a section, named by the bytes after the [ up to the LAST unescaped ], escapes
-- undone ("[]" is the root group; a repeated section merges); a [ line without one is a key line. In a key line the first unescaped = splits key from value;
-- NOTHING is trimmed; keys and sections are case-sensitive; the last duplicate wins; a line without = is a key with the value "". Two deliberate differences,
-- each noted by the caller: a UTF-8 byte-order mark at the start is skipped, a line over 1,023 bytes is skipped whole (the Loader would read it as pieces).
-- walk(text, caps, on_section, on_key): on_section(s, e, line, esc) -> a handle for the section's keys (s nil: the root; e < s: "[]"; esc: escapes in s..e),
-- or nil and why to stop; on_key(handle, ks, ke, kesc, vs, ve, vesc, line) -> false and why to stop. Positions only: no string is made here.
local function walk(text, caps, on_section, on_key)
    if type(text) ~= "string" then return nil, "not text" end
    local n = #text
    if n > caps.bytes then return nil, fmt("%d bytes, more than %d", n, caps.bytes) end
    local info = { lines = 0, sections = 0, keys = 0, bom = false, long = 0, long_first = nil, bytes = n }
    local pos = 1
    if n >= 3 and byte(text, 1) == 239 and byte(text, 2) == 187 and byte(text, 3) == 191 then pos, info.bom = 4, true end
    local sec, why = on_section(nil, nil, 0)
    if sec == nil and why then return nil, why end
    -- the next LF, the next of \ ; = CR, the next of \ ; ] CR: each searched forward once (the scan stays linear)
    local nl, sp, hp = 0, 0, 0
    while pos <= n do
        if nl < pos then nl = find(text, "\n", pos, true) or (n + 1) end
        local stop, nextpos = nl - 1, nl + 1
        if nl <= n and stop >= pos and byte(text, stop) == 13 then stop = stop - 1 end     -- text mode: a CR right before the LF is not read
        local line = info.lines + 1
        info.lines = line
        if line > caps.lines then return nil, fmt("more than %d lines", caps.lines) end
        local len = stop - pos + 1
        -- a \ as the last byte read escapes the line's LF when the LF comes in the same read (the Loader keeps it), else it stays a \
        local lf_esc = nl <= n and len < caps.line
        if len > caps.line then
            info.long = info.long + 1
            info.long_first = info.long_first or line
        elseif len > 0 then
            local header = false
            if byte(text, pos) == 91 then
                local p, last, hesc, esc_seen = pos + 1, nil, false, false
                while true do
                    if hp < p then hp = find(text, "[\\;\r%]]", p) or (n + 1) end
                    if hp > stop then break end
                    local b = byte(text, hp)
                    if b == 92 then
                        esc_seen = true
                        if hp >= stop then break end
                        p = hp + 2
                    elseif b == 93 then
                        last, hesc = hp, esc_seen
                        p = hp + 1
                    else
                        break                                               -- ; or CR: the rest of the line is not read
                    end
                end
                if last then
                    header = true
                    info.sections = info.sections + 1
                    if info.sections > caps.sections then return nil, fmt("more than %d sections", caps.sections) end
                    sec, why = on_section(pos + 1, last - 1, line, hesc)
                    if sec == nil and why then return nil, why end
                end
            end
            if not header then
                local p, eq, kesc, vesc, endp = pos, nil, false, false, stop
                while true do
                    if sp < p then sp = find(text, "[\\;=\r]", p) or (n + 1) end
                    if sp > stop then break end
                    local b = byte(text, sp)
                    if b == 92 then
                        if eq then vesc = true else kesc = true end
                        if sp >= stop then
                            if lf_esc then endp = nl end                    -- the escaped LF is the last byte of the key or value (unesc reads \ CR LF as LF)
                            break
                        end
                        p = sp + 2
                    elseif b == 59 or b == 13 then
                        endp = sp - 1
                        break
                    else
                        eq = eq or sp
                        p = sp + 1
                    end
                end
                local ke, vs, ve
                if eq then ke, vs, ve = eq - 1, eq + 1, endp else ke, vs, ve = endp, endp + 1, endp end
                if ke >= pos then
                    info.keys = info.keys + 1
                    if info.keys > caps.keys then return nil, fmt("more than %d keys", caps.keys) end
                    if sec then
                        local ok, why2 = on_key(sec, pos, ke, kesc, vs, ve, vesc, line)
                        if ok == false then return nil, why2 end
                    end
                end
            end
        end
        pos = nextpos
    end
    return info
end
M.Walk = walk

-- a key of the form system/<archive>.pvm or .prs (either slash, any case; as the Mod Loader reads it, so a backslash is written \\): the archive's base name (at
-- most 64 bytes, a string) and the extension; else nil
local function archive_key(text, s, e, esc)
    local len = e - s + 1
    if len < 12 or len > 2 * (7 + 64 + 4) then return nil end
    if esc then
        text = unesc(text, s, e, true)
        s, e = 1, #text
        len = e
        if len < 12 then return nil end
    end
    if len > 7 + 64 + 4 then return nil end
    if not eq_at(text, s, s + 5, false, "system", true) then return nil end
    local sep = byte(text, s + 6)
    if sep ~= 47 and sep ~= 92 then return nil end
    local ext
    if eq_at(text, e - 3, e, false, ".pvm", true) then ext = "pvm" elseif eq_at(text, e - 3, e, false, ".prs", true) then ext = "prs" else return nil end
    for i = s + 7, e - 4 do
        local b = byte(text, i)
        if b == 47 or b == 92 or b < 33 or b > 126 then return nil end
    end
    return sub(text, s + 7, e - 4), ext
end

-- M.Ini(text, caps, want): the Mod Loader's INI, keeping only what `want` names. want[section] (the root is "", "*" any section) = { names = { exact key
-- names }, prefix = "IncludeDir" (and a number up to caps.includes - 1), pairs = true (system/<archive>.pvm|prs keys only, at most caps.pairs) }.
-- -> { sections = { [name] = { [key] = value } }, pairs = { [section] = { { archive, ext, value, line } } }, lines_of = { [section] = { [key] = line } },
--      kept, other, near = { { line, key } } (a key written like a wanted one in another case), pairs_more, info } or nil, why
function M.Ini(text, caps, want)
    caps, want = caps or M.CAPS.modini, want or {}
    local out = { sections = {}, pairs = {}, lines_of = {}, kept = 0, other = 0, near = {}, pairs_more = 0, other_sections = 0 }
    local named = {}
    for name, spec in pairs(want) do
        if name ~= "" and name ~= "*" then named[#named + 1] = { name = name, spec = spec } end
    end
    table.sort(named, function(a, b) return a.name < b.name end)
    local function on_section(s, e, _, esc)
        if not s or e < s then return { name = "", spec = want[""] } end
        for _, w in ipairs(named) do
            if eq_at(text, s, e, esc, w.name) then return { name = w.name, spec = w.spec } end
        end
        out.other_sections = out.other_sections + 1
        if want["*"] then return { s = s, e = e, esc = esc, spec = want["*"] } end
        return { spec = nil }
    end
    -- a kept key's value is kept as its place (the last duplicate wins) and made a string once, after the walk (RS2.5: a thousand duplicates make one string)
    local function store(sec, key, vs, ve, vesc, line)
        local sname = sec.name
        if not sname then
            sname = unesc(text, sec.s, sec.e, sec.esc)
            sec.name = sname
        end
        local t = out.sections[sname]
        if not t then
            t = {}
            out.sections[sname] = t
            out.lines_of[sname] = {}
        end
        local r = t[key]
        if r == nil then
            out.kept = out.kept + 1
            if out.kept > caps.kept then return false, fmt("more than %d keys G-SA1 reads", caps.kept) end
            r = {}
            t[key] = r
        end
        r[1], r[2], r[3] = vs, ve, vesc
        out.lines_of[sname][key] = line
        return true
    end
    local function on_key(sec, ks, ke, kesc, vs, ve, vesc, line)
        local spec = sec.spec
        local key
        if spec then
            for _, lit in ipairs(spec.names or {}) do
                if eq_at(text, ks, ke, kesc, lit) then key = lit break end
            end
            if not key and spec.prefix then
                local num = prefix_num(text, ks, ke, kesc, spec.prefix, (caps.includes or 16) - 1)
                if num then key = spec.prefix .. num end
            end
            if not key and spec.pairs then
                local sname = sec.name or unesc(text, sec.s, sec.e, sec.esc)
                sec.name = sname
                local list = out.pairs[sname] or {}
                out.pairs[sname] = list
                local total = 0
                for _, l in pairs(out.pairs) do total = total + #l end
                if total >= caps.pairs then
                    out.pairs_more = out.pairs_more + 1
                    return true
                end
                local arc, ext = archive_key(text, ks, ke, kesc)
                if arc then
                    list[#list + 1] = { archive = arc, ext = ext, value = unesc(text, vs, ve, vesc), line = line }
                    return true
                end
            end
        end
        if key then return store(sec, key, vs, ve, vesc, line) end
        out.other = out.other + 1
        if spec and spec.names and not kesc then
            for _, lit in ipairs(spec.names) do
                if eq_at(text, ks, ke, false, lit, true) then
                    out.near[#out.near + 1] = { line = line, key = lit }
                    break
                end
            end
        end
        return true
    end
    local info, why = walk(text, caps, on_section, on_key)
    if not info then return nil, why end
    for _, t in pairs(out.sections) do
        for key, r in pairs(t) do t[key] = unesc(text, r[1], r[2], r[3]) end
    end
    out.info = info
    return out
end

-- the Mod Loader's getBool: true only for "true" in any case
function M.Bool(v)
    return type(v) == "string" and lower(v) == "true"
end

-- the Mod Loader's getInt (IniFile.cpp: std::stoll in base 10, then an int): leading white space skipped, one sign, the digits up to the first other byte;
-- no digit, or past a long long's range: the default; outside an int's range it wraps as the cast does (its low 32 bits). At most 19 digits are looked at
function M.Int(v, default)
    default = default or 0
    if type(v) ~= "string" then return default end
    local i, n = 1, #v
    while i <= n do
        local b = byte(v, i)
        if b == 32 or (b >= 9 and b <= 13) then i = i + 1 else break end
    end
    local neg, b = false, byte(v, i)
    if b == 43 or b == 45 then
        neg = b == 45
        i = i + 1
    end
    local first = i
    while i <= n and byte(v, i) == 48 do i = i + 1 end
    local ds = i
    while i <= n do
        local c = byte(v, i)
        if c < 48 or c > 57 or i - ds >= 20 then break end
        i = i + 1
    end
    if i == first then return default end
    local digits = i - ds
    if digits > 19 then return default end
    if digits == 19 and sub(v, ds, i - 1) > (neg and "9223372036854775808" or "9223372036854775807") then return default end
    local low = 0
    for k = ds, i - 1 do low = (low * 10 + byte(v, k) - 48) % 4294967296 end
    if neg then low = (4294967296 - low) % 4294967296 end
    if low >= 2147483648 then low = low - 4294967296 end
    return low
end

-- ---- mod.ini (3.13.2) --------------------------------------------------------------------------------------------------------------------------------------
-- -> { name, author, version, description, modid, category, chrmodels (the data INI's path as written), dll, exe, include_count, includes = { [n] = folder },
--      pairs = { { group, archive, ext, value, line } } (ReplaceFiles / SwapFiles naming system/<archive>.pvm|prs), keys, read, unused, pc_data (root keys
--      ending in Data other than CHRMODELSData: the PC game's data, not read), groups = { ReplaceFiles = n, ... } (keys of each group G-SA1 names), near, notes,
--      info } or nil, why. Nothing of a value is in a note.
function M.ModIni(text)
    local want = {
        [""] = { names = M.MODINI_KEYS },
        Config = { names = { "IncludeDirCount" }, prefix = "IncludeDir" },
        ReplaceFiles = { pairs = true }, SwapFiles = { pairs = true },
    }
    local ini, why = M.Ini(text, M.CAPS.modini, want)
    if not ini then return nil, why end
    local root, cfg = ini.sections[""] or {}, ini.sections.Config or {}
    local t = { name = root.Name, author = root.Author, version = root.Version, description = root.Description, modid = root.ModID, category = root.Category,
                chrmodels = root.CHRMODELSData, dll = root.DLLFile, exe = root.EXEFile, includes = {}, pairs = {}, near = ini.near, notes = {}, info = ini.info,
                lines_of = ini.lines_of }
    -- the root group's keys: read (the names G-SA1 reads, each once) and not used (every other root key line)
    t.read = 0
    for _ in pairs(root) do t.read = t.read + 1 end
    t.include_count = M.Int(cfg.IncludeDirCount, 0)                 -- as the Loader reads it (" 1" is 1, "2x" is 2, "-1" reads no folder)
    for k = 0, math.min(t.include_count, M.CAPS.modini.includes) - 1 do
        local v = cfg["IncludeDir" .. k]
        if v and v ~= "" then t.includes[k] = v end
    end
    if t.include_count > M.CAPS.modini.includes then t.notes[#t.notes + 1] = fmt("IncludeDirCount is %d: the first %d are read", t.include_count, M.CAPS.modini.includes) end
    for _, g in ipairs({ "ReplaceFiles", "SwapFiles" }) do
        for _, p in ipairs(ini.pairs[g] or {}) do
            t.pairs[#t.pairs + 1] = { group = g, archive = p.archive, ext = p.ext, value = p.value, line = p.line }
        end
    end
    if ini.pairs_more > 0 then t.notes[#t.notes + 1] = fmt("%d more ReplaceFiles / SwapFiles pairs naming a texture archive: not read", ini.pairs_more) end
    -- the root keys ending in Data other than CHRMODELSData, and the groups G-SA1 names but does not use, counted again by position (no string made)
    local pc, groups, root_keys = 0, { IgnoreFiles = 0, CharacterWelds = 0, ReplaceFiles = 0, SwapFiles = 0 }, 0
    local ROOT, OTHER = { r = true }, {}
    walk(text, M.CAPS.modini, function(s, e, _, esc)
        if not s or e < s then return ROOT end
        for g in pairs(groups) do
            if eq_at(text, s, e, esc, g) then return { g = g } end
        end
        return OTHER
    end, function(sec, ks, ke, kesc)
        if sec == ROOT then
            root_keys = root_keys + 1
            if not kesc and ke - ks + 1 > 4 and eq_at(text, ke - 3, ke, false, "Data") and not eq_at(text, ks, ke, false, "CHRMODELSData") then pc = pc + 1 end
        elseif sec.g then
            groups[sec.g] = groups[sec.g] + 1
        end
        return true
    end)
    t.pc_data, t.groups, t.keys = pc, groups, root_keys
    t.unused = math.max(0, root_keys - t.read)
    if ini.info.bom then t.notes[#t.notes + 1] = "a UTF-8 byte-order mark at the start: skipped (the Mod Loader would not see its first line's group)" end
    if ini.info.long > 0 then t.notes[#t.notes + 1] = fmt("%d lines over 1023 bytes skipped whole (first: line %d)", ini.info.long, ini.info.long_first) end
    for _, nk in ipairs(ini.near) do
        t.notes[#t.notes + 1] = fmt("line %d: the key %s in another case: the Mod Loader does not read this key either; not used", nk.line, nk.key)
    end
    return t
end

-- ---- the data INI (READ DLLData.cpp; 3.13.3-3.13.4) ----------------------------------------------------------------------------------------------------
-- -> { text (the data INI itself: an item's label is text[at .. at + len - 1]), name_other, exports = { [name] = type }, nexports, files = { { path, type, line,
--      model } } (in line order; a path over 260 bytes is { bad = why, line }), items = { { n, kind, index, at, len, char, export } } (understood items in
--      Item number order), count = { items, object, action, attach, motion, other_char, not_understood, by_char = { [char] = { object, action, attach, motion } } },
--      not_understood = { first item numbers }, other_sections, notes, info } or nil, why
function M.DataIni(text)
    local caps = M.CAPS.data
    local d = { text = text, exports = {}, export_list = {}, nexports = 0, files = {}, items = {}, notes = {}, other_sections = 0,
                count = { items = 0, object = 0, action = 0, attach = 0, motion = 0, other_char = 0, not_understood = 0, by_char = {} }, not_understood = {} }
    local ROOT, EXPORTS, FILES, OTHER = { root = true }, { exports = true }, { files = true }, { other = true }
    local by_n, nitems, have_exports, have_files = {}, 0, false, false
    local xlines, flines = {}, {}
    local function on_section(s, e, line, esc)
        if not s or e < s then return ROOT end
        if eq_at(text, s, e, esc, "Exports") then
            have_exports = true
            return EXPORTS
        end
        if eq_at(text, s, e, esc, "Files") then
            have_files = true
            return FILES
        end
        local num = prefix_num(text, s, e, esc, "Item", caps.item_max)
        if num then
            local it = by_n[num]
            if not it then
                nitems = nitems + 1
                if nitems > caps.items then return nil, fmt("more than %d items", caps.items) end
                it = { n = num, line = line }
                by_n[num] = it
            end
            return it
        end
        d.other_sections = d.other_sections + 1
        return OTHER
    end
    local function on_key(sec, ks, ke, kesc, vs, ve, vesc, line)
        if sec == ROOT then
            if eq_at(text, ks, ke, kesc, "name") then
                d.name_ok = eq_at(text, vs, ve, vesc, "CHRMODELS", true) or eq_at(text, vs, ve, vesc, "CHRMODELS_orig", true)
                d.has_name = true
            elseif eq_at(text, ks, ke, kesc, "game") then
                d.sa2 = (ve - vs + 1 >= 3) and eq_at(text, vs, vs + 2, false, "sa2", true) or false
                d.has_game = true
            end
        elseif sec == EXPORTS then
            -- kept as places; the strings are made after the walk, at most 2 a line of at most 2 x exports lines (RS2.5)
            if #xlines >= 2 * caps.exports then return false, fmt("more than %d lines in [Exports]", 2 * caps.exports) end
            if ke - ks + 1 > 128 or ve - vs + 1 > 64 then
                d.count.bad_exports = (d.count.bad_exports or 0) + 1
                return true
            end
            xlines[#xlines + 1] = { ks, ke, kesc, vs, ve, vesc }
        elseif sec == FILES then
            if #flines >= 2 * caps.files then return false, fmt("more than %d lines in [Files]", 2 * caps.files) end
            if ke - ks + 1 > caps.path then
                d.files[#d.files + 1] = { bad = fmt("a path of %d bytes, more than %d", ke - ks + 1, caps.path), line = line }
            else
                -- the type: the value up to its first | (at most 32 bytes looked at)
                local te = ve
                for i = vs, math.min(ve, vs + 32) do
                    if byte(text, i) == 124 then
                        te = i - 1
                        break
                    end
                end
                flines[#flines + 1] = { ks, ke, kesc, vs, te, vesc, line }
            end
        elseif sec ~= OTHER and sec.n then
            if eq_at(text, ks, ke, kesc, "Export") then sec.xs, sec.xe, sec.xx = vs, ve, vesc
            elseif eq_at(text, ks, ke, kesc, "Index") then sec.is, sec.ie, sec.ix = vs, ve, vesc
            elseif eq_at(text, ks, ke, kesc, "Label") then sec.ls, sec.le, sec.lx = vs, ve, vesc
            elseif eq_at(text, ks, ke, kesc, "Field") then sec.fs, sec.fe, sec.fx = vs, ve, vesc
            end
        end
        return true
    end
    local info, why = walk(text, caps, on_section, on_key)
    if not info then return nil, why end
    d.info = info
    if not (have_exports and have_files) then return nil, "not a data INI (it needs both [Exports] and [Files])" end
    if d.sa2 then return nil, "a Sonic Adventure 2 data INI (its game= says so): a mod for another game" end
    if d.has_name and not d.name_ok then d.notes[#d.notes + 1] = "its name= is not CHRMODELS: its items are read as the characters' models all the same" end
    -- the exports and files, made strings now (the last duplicate wins; a file keeps the place of its first line)
    for _, x in ipairs(xlines) do
        local name = unesc(text, x[1], x[2], x[3])
        if d.exports[name] == nil then
            d.nexports = d.nexports + 1
            if d.nexports > caps.exports then return nil, fmt("more than %d exports", caps.exports) end
            d.export_list[#d.export_list + 1] = name
        end
        d.exports[name] = unesc(text, x[4], x[5], x[6])
    end
    local file_at = {}
    for _, fl in ipairs(flines) do
        local path = unesc(text, fl[1], fl[2], fl[3])
        local f = file_at[path]
        if not f then
            local good = 0
            for _, g in ipairs(d.files) do
                if not g.bad then good = good + 1 end
            end
            if good >= caps.files then return nil, fmt("more than %d files in [Files]", caps.files) end
            f = { path = path, line = fl[7] }
            file_at[path] = f
            d.files[#d.files + 1] = f
        end
        local ty = (fl[5] - fl[4] + 1 <= 32) and lower(unesc(text, fl[4], fl[5], fl[6])) or ""
        f.type, f.model = ty, M.MODEL_TYPES[ty] == true
    end
    table.sort(d.files, function(a, b) return a.line < b.line end)
    -- the exports by a hash keyed at load (an item's Export is hashed in place: no string, and a mod cannot make them collide), each with its kind and character
    local by_hash = {}
    for _, name in ipairs(d.export_list) do
        local h = M.Hash(name, 1, #name)
        by_hash[h] = by_hash[h] or {}
        local ty = lower(d.exports[name] or "")
        local word = string.match(name, "^___([%u%d]+)_")
        by_hash[h][#by_hash[h] + 1] = { name = name, kind = M.KINDS[ty], char = word and M.CHARACTERS[word] or nil }
    end
    local nums = {}
    for num in pairs(by_n) do nums[#nums + 1] = num end
    table.sort(nums)
    local c = d.count
    c.items = #nums
    local function bad(it)
        c.not_understood = c.not_understood + 1
        if #d.not_understood < 8 then d.not_understood[#d.not_understood + 1] = it.n end
    end
    for _, num in ipairs(nums) do
        local it = by_n[num]
        local ex
        if it.xs and not it.xx and it.xe - it.xs + 1 <= 128 then
            for _, x in ipairs(by_hash[M.Hash(text, it.xs, it.xe)] or {}) do
                if eq_at(text, it.xs, it.xe, false, x.name) then
                    ex = x
                    break
                end
            end
        end
        local kind = ex and ex.kind
        if kind == "action" then
            if it.fs and eq_at(text, it.fs, it.fe, it.fx, "object") then kind = "action"
            elseif it.fs and eq_at(text, it.fs, it.fe, it.fx, "motion") then kind = "motion"
            else kind = nil end
        end
        local index = it.is and not it.ix and digits_at(text, it.is, it.ie, 5)
        local llen = it.ls and (it.le - it.ls + 1) or 0
        local label_ok = it.ls and not it.lx and llen >= 1 and llen <= caps.label
        if label_ok then
            for i = it.ls, it.le do
                local b = byte(text, i)
                if b < 32 or b == 127 then
                    label_ok = false
                    break
                end
            end
        end
        if not ex or not kind or not ex.char then
            bad(it)
        elseif kind == "motion" then
            -- motions are counted, never used (no animation file is read in this version); they need no index or label to be counted
            local bc = c.by_char[ex.char] or { object = 0, action = 0, attach = 0, motion = 0 }
            c.by_char[ex.char] = bc
            bc.motion = bc.motion + 1
            c.motion = c.motion + 1
        elseif not index or index > caps.index or not label_ok then
            bad(it)
        else
            local bc = c.by_char[ex.char] or { object = 0, action = 0, attach = 0, motion = 0 }
            c.by_char[ex.char] = bc
            bc[kind] = bc[kind] + 1
            c[kind] = c[kind] + 1
            d.items[#d.items + 1] = { n = num, kind = kind, index = index, at = it.ls, len = llen, char = ex.char, export = ex.name }
        end
    end
    if info.bom then d.notes[#d.notes + 1] = "a UTF-8 byte-order mark at the start: skipped" end
    if info.long > 0 then d.notes[#d.notes + 1] = fmt("%d lines over 1023 bytes skipped whole (first: line %d)", info.long, info.long_first) end
    if (c.bad_exports or 0) > 0 then d.notes[#d.notes + 1] = fmt("%d exports with a name over 128 or a type over 64 bytes: not read", c.bad_exports) end
    return d
end

-- the items of one character for the module's desc (3.9.3: items = { text = <the data INI>, { kind, index, at, len }, ... }; at is 1-based in text), and the
-- counts: mine (kept), object, action, attach, motion (counted, not used), other_chars (items for another character: counted and named, never used)
function M.ItemsOf(d, base)
    local out = { text = d and d.text or "" }
    local c = { mine = 0, object = 0, action = 0, attach = 0, motion = 0, other_chars = 0, chars = {} }
    if not d then return out, c end
    for ch, bc in pairs(d.count.by_char) do
        if ch == base then
            c.motion = bc.motion
        else
            local n = bc.object + bc.action + bc.attach + bc.motion
            c.other_chars = c.other_chars + n
            if n > 0 then c.chars[#c.chars + 1] = ch end
        end
    end
    table.sort(c.chars)
    for _, it in ipairs(d.items) do
        if it.char == base then
            out[#out + 1] = { kind = it.kind, index = it.index, at = it.at, len = it.len }
            c[it.kind] = c[it.kind] + 1
            c.mine = c.mine + 1
        end
    end
    return out, c
end

-- ---- the XML subset of configschema.xml (3.13.3) -----------------------------------------------------------------------------------------------------------
-- Elements with " or ' quoted attributes (spaces round = allowed), text, one <?xml ...?> declaration first, comments, a UTF-8 BOM, namespace prefixes (the local
-- name is used; xmlns attributes are ignored); entities: the five and numeric references. Refused: <!DOCTYPE, <!ENTITY, <![CDATA[, any other <! or <?, any
-- other &, an unquoted or repeated attribute, a mismatched or open tag, two roots, text outside the root, and every cap.
-- -> the root { name, attrs = { [local name] = value }, kids = { ... }, text } or nil, why
local ENT = { lt = "<", gt = ">", amp = "&", quot = "\"", apos = "'" }

local function utf8(cp)
    if cp < 0x80 then return char(cp) end
    if cp < 0x800 then return char(0xC0 + floor(cp / 64), 0x80 + cp % 64) end
    if cp < 0x10000 then return char(0xE0 + floor(cp / 4096), 0x80 + floor(cp / 64) % 64, 0x80 + cp % 64) end
    return char(0xF0 + floor(cp / 262144), 0x80 + floor(cp / 4096) % 64, 0x80 + floor(cp / 64) % 64, 0x80 + cp % 64)
end

function M.Xml(text)
    local caps = M.CAPS.xml
    if type(text) ~= "string" then return nil, "not text" end
    local n = #text
    if n > caps.bytes then return nil, fmt("%d bytes, more than %d", n, caps.bytes) end
    local long, ampc = 0, 0          -- strings made longer than caps.long_len; the next & (searched forward once: decode is called at rising positions)
    local function keep(s)
        if #s > caps.long_len then
            long = long + 1
            if long > caps.long then return nil end
        end
        return s
    end
    -- the bytes s..e with the entities decoded (nil, why: a bad one); max: the cap of the result
    local function decode(s, e, max, what)
        if ampc < s then ampc = find(text, "&", s, true) or (n + 1) end
        local amp = ampc
        if amp > e then
            if e - s + 1 > max then return nil, fmt("%s of %d bytes, more than %d", what, e - s + 1, max) end
            if e - s + 1 > caps.long_len then
                long = long + 1
                if long > caps.long then return nil, fmt("more than %d names and values longer than %d bytes", caps.long, caps.long_len) end
            end
            return sub(text, s, e)
        end
        if e - s + 1 > max * 10 then return nil, fmt("%s longer than %d bytes", what, max) end
        local out, run, total = {}, s, 0
        local i = amp
        while i and i <= e do
            if i > run then
                out[#out + 1] = sub(text, run, i - 1)
                total = total + (i - run)
            end
            local semi = find(text, ";", i + 1, true)
            if not semi or semi > e or semi - i > 12 then return nil, "an & that starts no entity" end
            local body = sub(text, i + 1, semi - 1)
            local rep = ENT[body]
            if not rep then
                local cp
                if string.match(body, "^#x%x+$") then cp = tonumber(sub(body, 3), 16)
                elseif string.match(body, "^#%d+$") then cp = tonumber(sub(body, 2)) end
                if not cp or cp < 1 or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF) then return nil, "an entity other than the five and a character reference" end
                rep = utf8(cp)
            end
            out[#out + 1] = rep
            total = total + #rep
            if total > max then return nil, fmt("%s longer than %d bytes", what, max) end
            run = semi + 1
            ampc = find(text, "&", run, true) or (n + 1)
            i = ampc
        end
        if run <= e then
            out[#out + 1] = sub(text, run, e)
            total = total + (e - run + 1)
        end
        if total > max then return nil, fmt("%s of %d bytes, more than %d", what, total, max) end
        local s2 = concat(out)
        if #s2 > caps.long_len then
            long = long + 1
            if long > caps.long then return nil, fmt("more than %d names and values longer than %d bytes", caps.long, caps.long_len) end
        end
        return s2
    end
    -- a name at p: its end, or nil
    local function name_end(p)
        local a, b = find(text, "^[%a_:][%w_:%.%-]*", p)
        if not a then return nil end
        return b
    end
    local function local_name(s, e)
        local colon
        for i = s, e do
            if byte(text, i) == 58 then colon = i end
        end
        if colon then s = colon + 1 end
        if e < s then return nil end
        return keep(sub(text, s, e))
    end
    local pos = 1
    if n >= 3 and byte(text, 1) == 239 and byte(text, 2) == 187 and byte(text, 3) == 191 then pos = 4 end
    if find(text, "^<%?xml[ \t\r\n?]", pos) then
        local q = find(text, "?>", pos + 5, true)
        if not q then return nil, "an open <?xml declaration" end
        pos = q + 2
    end
    local stack, root, nelem, lt = {}, nil, 0, 0
    while pos <= n do
        if lt < pos then lt = find(text, "<", pos, true) or (n + 1) end
        if lt > pos then
            -- text up to the next < (kept only when it is not all white space)
            local _, we = find(text, "^[ \t\r\n]*", pos)
            if we < lt - 1 then
                local cur = stack[#stack]
                if not cur then return nil, "text outside the root element" end
                local s2, why = decode(pos, lt - 1, caps.text, "text")
                if not s2 then return nil, why end
                local t = (cur.text or "") .. s2
                if #t > caps.text then return nil, fmt("text of more than %d bytes in one element", caps.text) end
                cur.text = t
            end
            pos = lt
        end
        if pos > n then break end
        -- pos is at a <
        if find(text, "^<!%-%-", pos) then
            local q = find(text, "-->", pos + 4, true)
            if not q then return nil, "an open comment" end
            pos = q + 3
        elseif find(text, "^<!", pos) then
            if find(text, "^<!DOCTYPE", pos) then return nil, "a <!DOCTYPE (not read: no document types)" end
            if find(text, "^<!ENTITY", pos) then return nil, "an <!ENTITY (not read: no entities but the five)" end
            if find(text, "^<!%[CDATA%[", pos) then return nil, "a <![CDATA[ section (not read)" end
            return nil, "a <! that is not a comment"
        elseif find(text, "^<%?", pos) then
            return nil, "a <? other than the first <?xml declaration"
        elseif find(text, "^</", pos) then
            local ne = name_end(pos + 2)
            if not ne then return nil, "a closing tag without a name" end
            local cur = stack[#stack]
            if not cur then return nil, "a closing tag with no open element" end
            if not eq_at(text, pos + 2, ne, false, cur.raw) then return nil, "a closing tag that does not match its element" end
            local _, ge = find(text, "^[ \t\r\n]*>", ne + 1)
            if not ge then return nil, "a closing tag that does not end with >" end
            stack[#stack] = nil
            pos = ge + 1
        else
            local ns = pos + 1
            local ne = name_end(ns)
            if not ne then return nil, "a < that starts no element" end
            if ne - ns + 1 > caps.name then return nil, fmt("a name of more than %d bytes", caps.name) end
            if root and #stack == 0 then return nil, "two root elements" end
            nelem = nelem + 1
            if nelem > caps.elements then return nil, fmt("more than %d elements", caps.elements) end
            if #stack + 1 > caps.depth then return nil, fmt("elements more than %d deep", caps.depth) end
            local raw = sub(text, ns, ne)
            if #raw > caps.long_len then
                long = long + 1
                if long > caps.long then return nil, fmt("more than %d names and values longer than %d bytes", caps.long, caps.long_len) end
            end
            local el = { raw = raw, name = local_name(ns, ne), attrs = {}, kids = {}, nattrs = 0 }
            if not el.name then return nil, fmt("more than %d names and values longer than %d bytes", caps.long, caps.long_len) end
            local seen = {}
            local p = ne + 1
            local closed = false
            while true do
                local _, we = find(text, "^[ \t\r\n]*", p)
                local q = we + 1
                local b = byte(text, q)
                if b == 62 then
                    p = q + 1
                    break
                elseif b == 47 then
                    if byte(text, q + 1) ~= 62 then return nil, "a / in a tag not followed by >" end
                    p, closed = q + 2, true
                    break
                elseif not b then
                    return nil, "an open tag at the end of the file"
                end
                if q == p then return nil, "attributes not separated by a space" end
                local ae = name_end(q)
                if not ae then return nil, "a tag with a byte that starts no attribute" end
                if ae - q + 1 > caps.name then return nil, fmt("a name of more than %d bytes", caps.name) end
                for _, sr in ipairs(seen) do
                    if eq_at(text, q, ae, false, sr) then return nil, "a repeated attribute" end
                end
                local _, eqe = find(text, "^[ \t\r\n]*=[ \t\r\n]*", ae + 1)
                if not eqe then return nil, "an attribute without =" end
                local qc = byte(text, eqe + 1)
                if qc ~= 34 and qc ~= 39 then return nil, "an unquoted attribute value" end
                local vs = eqe + 2
                local ve = find(text, qc == 34 and "\"" or "'", vs, true)
                if not ve then return nil, "an attribute value that never ends" end
                if lt < vs then lt = find(text, "<", vs, true) or (n + 1) end
                if lt < ve then return nil, "a < inside an attribute value" end
                el.nattrs = el.nattrs + 1
                if el.nattrs > caps.attrs then return nil, fmt("more than %d attributes on one element", caps.attrs) end
                local araw = sub(text, q, ae)
                if #araw > caps.long_len then
                    long = long + 1
                    if long > caps.long then return nil, fmt("more than %d names and values longer than %d bytes", caps.long, caps.long_len) end
                end
                seen[#seen + 1] = araw
                local value, why = decode(vs, ve - 1, caps.value, "an attribute value")
                if not value then return nil, why end
                local is_ns = araw == "xmlns" or sub(araw, 1, 6) == "xmlns:"
                if not is_ns then
                    local ln = local_name(q, ae)
                    if not ln then return nil, fmt("more than %d names and values longer than %d bytes", caps.long, caps.long_len) end
                    if el.attrs[ln] ~= nil then return nil, "a repeated attribute" end
                    el.attrs[ln] = value
                end
                p = ve + 1
            end
            local cur = stack[#stack]
            if cur then cur.kids[#cur.kids + 1] = el else root = el end
            if not closed then stack[#stack + 1] = el end
            pos = p
        end
    end
    if #stack > 0 then return nil, "an element that is never closed" end
    if not root then return nil, "no root element" end
    return root
end

-- the children of an element by local name
local function kids(el, name)
    local out = {}
    for _, k in ipairs(el and el.kids or {}) do
        if k.name == name then out[#out + 1] = k end
    end
    return out
end

-- M.Schema(text): the Mod Manager's configschema.xml (READ ConfigSchema.cs) -> { props = { { group, group_display, name, display, type, default, alwaysinclude,
-- min, max, help } }, groups = n, enums = { [name] = { { name, display } } }, nenums, nmembers } or nil, why (a refused schema only greys the settings list)
function M.Schema(text)
    local caps = M.CAPS.xml
    local root, why = M.Xml(text)
    if not root then return nil, why end
    if root.name ~= "ConfigSchema" then return nil, "its root element is not ConfigSchema" end
    local sc = { props = {}, groups = 0, enums = {}, nenums = 0, nmembers = 0 }
    for _, gs in ipairs(kids(root, "Groups")) do
        for _, g in ipairs(kids(gs, "Group")) do
            sc.groups = sc.groups + 1
            for _, p in ipairs(kids(g, "Property")) do
                if #sc.props >= caps.settings then return nil, fmt("more than %d settings", caps.settings) end
                local help = kids(p, "HelpText")[1]
                sc.props[#sc.props + 1] = { group = g.attrs.name or "", group_display = g.attrs.display, name = p.attrs.name or "", display = p.attrs.display,
                                             type = p.attrs.type or "", default = p.attrs.defaultvalue, alwaysinclude = M.Bool(p.attrs.alwaysinclude),
                                             min = tonumber(p.attrs.minvalue), max = tonumber(p.attrs.maxvalue), help = help and help.text or nil }
            end
        end
    end
    for _, es in ipairs(kids(root, "Enums")) do
        for _, en in ipairs(kids(es, "Enum")) do
            sc.nenums = sc.nenums + 1
            if sc.nenums > caps.enums then return nil, fmt("more than %d enums", caps.enums) end
            local list = {}
            for _, m in ipairs(kids(en, "EnumMember")) do
                if #list >= caps.members then return nil, fmt("more than %d members in one enum", caps.members) end
                list[#list + 1] = { name = m.attrs.name or "", display = m.attrs.display }
            end
            sc.nmembers = sc.nmembers + #list
            sc.enums[en.attrs.name or ""] = list
        end
    end
    return sc
end

-- a setting named IncludeDir<N> (any case, as the Manager matches "includedir"): N, else nil
function M.IncludeNumber(name)
    local num = type(name) == "string" and string.match(lower(name), "^includedir(%d+)$")
    num = num and tonumber(num)
    if num and num < M.CAPS.modini.includes then return num end
    return nil
end

-- M.Config(schema, text): the owner's config.ini in the mod folder (the Manager writes [Group] Property=value; a bool True / False, an enum by its member's
-- name); text may be nil (no config.ini: the defaults). -> { values = { [i of schema.props] = { value, from = "config" | "default" } }, includes = { [N] =
-- folder } (IncludeDir<N> from the first group of config.ini that holds it: the Loader's own rule), notes } or nil, why
function M.Config(schema, text)
    local out = { values = {}, includes = {}, notes = {} }
    local ini
    if text then
        local names = {}
        for _, p in ipairs(schema and schema.props or {}) do
            if p.name ~= "" then names[#names + 1] = p.name end
        end
        local why
        ini, why = M.Ini(text, M.CAPS.config, { ["*"] = { names = names, prefix = "IncludeDir" } })
        if not ini then return nil, why end
        -- the two deliberate differences from the Loader's reading, noted (3.13.3); a key in another case is not: its name would be the mod's own word (RS2.10)
        if ini.info.bom then out.notes[#out.notes + 1] = "config.ini: a UTF-8 byte-order mark at the start: skipped (the Mod Loader would not see its first line's group)" end
        if ini.info.long > 0 then out.notes[#out.notes + 1] = fmt("config.ini: %d lines over 1023 bytes skipped whole (first: line %d)", ini.info.long, ini.info.long_first) end
        -- the first group (in file order) that holds IncludeDir<N>
        local first = {}
        for sname, lines in pairs(ini.lines_of) do
            for key, line in pairs(lines) do
                local num = string.match(key, "^IncludeDir(%d+)$")
                num = num and tonumber(num)
                if num and (not first[num] or line < first[num].line) then first[num] = { line = line, value = ini.sections[sname][key] } end
            end
        end
        for num, f in pairs(first) do out.includes[num] = f.value end
    end
    for i, p in ipairs(schema and schema.props or {}) do
        local raw = ini and ini.sections[p.group] and ini.sections[p.group][p.name]
        local ty = lower(p.type or "")
        local function parse(v)
            if v == nil then return nil end
            if ty == "bool" then return M.Bool(v) end
            if ty == "int" or ty == "float" then
                local x = string.match(v, ty == "int" and "^%-?%d+$" or "^%-?%d+%.?%d*$") and tonumber(v)
                if not x or (p.min and x < p.min) or (p.max and x > p.max) then return nil end
                return x
            end
            if ty == "string" then return v end
            local members = schema.enums[p.type]
            if members then
                for _, m in ipairs(members) do
                    if m.name == v then return v end
                end
                return nil
            end
            return v
        end
        local v = parse(raw)
        if raw ~= nil and v == nil then out.notes[#out.notes + 1] = fmt("config.ini: setting %d of the schema holds a value it does not allow: its default is used", i) end
        if v ~= nil then
            out.values[i] = { value = v, from = "config" }
        else
            out.values[i] = { value = parse(p.default), from = "default" }
        end
    end
    return out
end

-- ---- mod.manifest (READ the Manager's ModManifest.cs; 3.13.7) ---------------------------------------------------------------------------------------------
-- path TAB size TAB 64 hex digits, a line a file; \ read as /, compared without case. Each line is kept as positions and a hash of its path keyed at load (so a
-- mod cannot make its lines collide), never as a string of its path. A bad line (its form, a size over 10 digits, a path that is absolute, holds a drive, a .
-- or .. part, a control byte or a wildcard, or is longer than 260 bytes or 8 levels) is counted and skipped.
-- -> { text, n, bad, bad_first, lines = { { s, e, size, hs } }, by = { [hash] = { line, ... } } } or nil, why
M.SEED = M.SEED or (floor((os and os.time and os.time() or 0) % 65536) * 65536 + floor(((os and os.clock and os.clock() or 0) * 1000003) % 65536))
M.MUL = M.MUL or (2 * floor(((M.SEED * 7919) % 500000) + 100000) + 1)   -- odd, under 2^21: every product stays exact in a double

local function hpath(text, s, e)
    local h, mul = M.SEED % 4294967296, M.MUL
    for i = s, e do
        local b = byte(text, i)
        if b >= 65 and b <= 90 then b = b + 32 elseif b == 92 then b = 47 end
        h = (h * mul + b) % 4294967296
    end
    return h
end

-- the same hash over the exact bytes s[i..j] (the data INI's exports)
function M.Hash(s, i, j)
    local h, mul = M.SEED % 4294967296, M.MUL
    for k = i, j do h = (h * mul + byte(s, k)) % 4294967296 end
    return h
end

local BAD_PATH = { [34] = true, [42] = true, [58] = true, [60] = true, [62] = true, [63] = true, [124] = true }
-- the rules of a relative path inside the mod folder, in place (the manifest's own twin of I.Path's: the lookups only ever ask for paths that passed I.Path)
local function path_ok(text, s, e, caps)
    if e < s or e - s + 1 > caps.path then return false end
    local first = byte(text, s)
    if first == 47 or first == 92 then return false end
    local levels, ps = 0, s
    for i = s, e + 1 do
        local b = (i <= e) and byte(text, i) or 47
        if b == 47 or b == 92 then
            local plen = i - ps
            if plen == 0 then return false end
            if plen == 1 and byte(text, ps) == 46 then return false end
            if plen == 2 and byte(text, ps) == 46 and byte(text, ps + 1) == 46 then return false end
            levels = levels + 1
            ps = i + 1
        elseif b < 32 or b == 127 or BAD_PATH[b] then
            return false
        end
    end
    return levels <= caps.levels + 1
end

function M.Manifest(text)
    local caps = M.CAPS.manifest
    if type(text) ~= "string" then return nil, "not text" end
    local n = #text
    if n > caps.bytes then return nil, fmt("%d bytes, more than %d", n, caps.bytes) end
    local man = { text = text, n = 0, bad = 0, lines = {}, by = {} }
    local pos, nl, tb = 1, 0, 0
    if n >= 3 and byte(text, 1) == 239 and byte(text, 2) == 187 and byte(text, 3) == 191 then pos = 4 end
    local count = 0
    while pos <= n do
        if nl < pos then nl = find(text, "[\r\n]", pos) or (n + 1) end
        local stop, nextpos = nl - 1, nl + 1
        if nl <= n and byte(text, nl) == 13 and byte(text, nl + 1) == 10 then nextpos = nl + 2 end
        if stop >= pos then
            count = count + 1
            if count > caps.lines then return nil, fmt("more than %d lines", caps.lines) end
            local ok = stop - pos + 1 <= caps.line
            local t1, t2
            if ok then
                if tb < pos then tb = find(text, "\t", pos, true) or (n + 1) end
                t1 = tb
                if t1 > stop then ok = false end
            end
            if ok then
                tb = find(text, "\t", t1 + 1, true) or (n + 1)
                t2 = tb
                if t2 > stop then ok = false end
            end
            local size
            if ok then
                size = digits_at(text, t1 + 1, t2 - 1, caps.size_digits)
                if not size then ok = false end
            end
            if ok then
                local _, he = find(text, "^%x+", t2 + 1)
                if stop - t2 ~= 64 or he ~= stop then ok = false end
            end
            if ok and not path_ok(text, pos, t1 - 1, caps) then ok = false end
            if ok then
                local L = { s = pos, e = t1 - 1, size = size, hs = t2 + 1 }
                man.lines[#man.lines + 1] = L
                local h = hpath(text, pos, t1 - 1)
                local list = man.by[h]
                if not list then
                    list = {}
                    man.by[h] = list
                end
                list[#list + 1] = L
            else
                man.bad = man.bad + 1
                man.bad_first = man.bad_first or count
            end
        end
        pos = nextpos
    end
    man.n = #man.lines
    return man
end

-- the manifest's line for a path inside the mod folder (either slash, any case), else nil
function M.ManifestFind(man, path)
    if not (man and type(path) == "string") or #path == 0 or #path > M.CAPS.manifest.path then return nil end
    local list = man.by[hpath(path, 1, #path)]
    if not list then return nil end
    local text, L = man.text, #path
    for _, line in ipairs(list) do
        if line.e - line.s + 1 == L then
            local same = true
            for i = 0, L - 1 do
                local a, b = byte(text, line.s + i), byte(path, i + 1)
                if a >= 65 and a <= 90 then a = a + 32 elseif a == 92 then a = 47 end
                if b >= 65 and b <= 90 then b = b + 32 elseif b == 92 then b = 47 end
                if a ~= b then
                    same = false
                    break
                end
            end
            if same then return line end
        end
    end
    return nil
end

-- a line's SHA-256 in lower case, and its path with / (strings made on demand: the scan makes at most CAPS.manifest.sized of them)
function M.ManifestSha(man, line)
    return lower(sub(man.text, line.hs, line.hs + 63))
end
function M.ManifestPath(man, line)
    return (string.gsub(sub(man.text, line.s, line.e), "\\", "/"))
end

-- ---- the defaults of a Mod Loader skin with no skin.ini (3.13.6; the owner's answer 41: the plate) ----------------------------------------------------------
-- mi: M.ModIni's table; o = { base = "sonic", folder = <the folder's name>, plate = "author" (default) | "name" }. -> from_mod (the skin.ini keys by their own
-- names, typed for I.Merge: char_name from Name, char_nameplate "BY <Author>" or nil, use_life_icon, upgrade_model_compatibility "auto"), and what the log and the
-- Mods page say of them (byte counts only: RS2.10)
function M.Defaults(mi, o)
    o = o or {}
    local name = M.Clean(mi and mi.name, M.CAPS.name)
    local name_from = "mod"
    if name == "" then
        name, name_from = M.Clean(o.folder, M.CAPS.name), "folder"
    end
    local author = M.Clean(mi and mi.author, M.CAPS.name - 3)
    local plate_author = author ~= "" and ("BY " .. author) or nil
    -- PURE_API.md (r1b-gsa1): BY <author> or nil; I.Merge and the skin's plate switch (gsa1_skin_<id>_plate) then give the skin's own name where there is none
    local plate = (o.plate ~= "name") and plate_author or nil
    local from_mod = {
        skin_for = o.base, char_name = name, char_nameplate = plate,
        auto_generate_name = true, auto_generate_nameplate = true,
        use_life_icon = true,                       -- shown only when a picture carries the base's lives icon's global index (3.7 T3; the HUD seam decides)
        upgrade_model_compatibility = "auto",       -- what libsa1 finds (3.15.1; beta 1b draws no upgrade piece on a skin)
    }
    local about = { name_from = name_from, name_bytes = #name, author_bytes = #author, plate_from = (o.plate ~= "name" and plate_author) and "author" or "name",
                    plate_author = plate_author, plate_name = name }
    return from_mod, about
end

-- ---- G-SA1's own samples (self-check line 1): made-up text in the formats' shapes (CRLF, ;, \, spaces round =, a comment, both quotes) ---------------------
M.SAMPLES = {
    modini = "; a sample of G-SA1's own\r\nName=G-SA1 sample\\; one\r\nAuthor=G-SA1\r\nVersion=1.0\r\nDescription=made up; not read\r\n"
        .. "CHRMODELSData=sample_data.ini\r\n[Config]\r\nIncludeDirCount=0\r\n",
    data = "name=CHRMODELS_orig\r\ngame=SADX\r\n[Exports]\r\n___SONIC_OBJECTS=modelarray\r\n___SONIC_ACTIONS=actionarray\r\n___SONIC_MODELS=modelsarray\r\n"
        .. "[Files]\r\nmodels/qq.sa1mdl=basicdxmodel|qq\r\n[Item0]\r\nExport=___SONIC_OBJECTS\r\nIndex=0\r\nLabel=qa\r\n[Item2]\r\nExport=___SONIC_ACTIONS\r\n"
        .. "Index=1\r\nLabel=qb\r\nField=object\r\n[Item7]\r\nExport=___SONIC_MODELS\r\nIndex=3\r\nLabel=qc\r\n",
    schema = "\239\187\191<?xml version=\"1.0\"?>\r\n<ConfigSchema xmlns:xsi=\"x\">\r\n  <!-- made up -->\r\n  <Groups>\r\n"
        .. "    <Group name = \"General\" display='General'>\r\n      <Property name=\"OneSwitch\" display=\"A &amp; B\" type=\"bool\" defaultvalue=\"True\">\r\n"
        .. "        <HelpText>made up &#65;</HelpText>\r\n      </Property>\r\n      <Property name='OneList' type='Pick' defaultvalue='First'/>\r\n"
        .. "    </Group>\r\n  </Groups>\r\n  <Enums><Enum name=\"Pick\"><EnumMember name=\"First\"/><EnumMember name=\"Second\"/></Enum></Enums>\r\n</ConfigSchema>\r\n",
    manifest = "models/qq.sa1mdl\t12\t" .. string.rep("0123456789abcdef", 4) .. "\r\nsample_data.ini\t34\t" .. string.rep("FEDCBA9876543210", 4) .. "\r\n",
}

-- -> ok, counts { modini_keys, data_items, schema_settings, manifest_lines, errors }, the line's words
function M.SelfTest()
    local c, errs = { modini_keys = 0, data_items = 0, schema_settings = 0, manifest_lines = 0 }, {}
    local ok, mi = pcall(M.ModIni, M.SAMPLES.modini)
    if ok and mi and mi.name == "G-SA1 sample; one" and mi.chrmodels == "sample_data.ini" and mi.description == "made up" then c.modini_keys = mi.read
    else errs[#errs + 1] = "mod.ini" end
    local ok2, d = pcall(M.DataIni, M.SAMPLES.data)
    if ok2 and d and #d.items == 3 and d.items[2].kind == "action" and sub(d.text, d.items[3].at, d.items[3].at + d.items[3].len - 1) == "qc" then c.data_items = #d.items
    else errs[#errs + 1] = "data INI" end
    local ok3, sc = pcall(M.Schema, M.SAMPLES.schema)
    if ok3 and sc and #sc.props == 2 and sc.props[1].display == "A & B" and sc.props[1].help == "made up A" and #(sc.enums.Pick or {}) == 2 then c.schema_settings = #sc.props
    else errs[#errs + 1] = "configschema" end
    local ok4, man = pcall(M.Manifest, M.SAMPLES.manifest)
    local line = ok4 and man and M.ManifestFind(man, "MODELS\\QQ.SA1MDL")
    if line and man.n == 2 and line.size == 12 and M.ManifestSha(man, M.ManifestFind(man, "sample_data.ini")) == string.rep("fedcba9876543210", 4) then c.manifest_lines = man.n
    else errs[#errs + 1] = "mod.manifest" end
    c.errors = #errs
    local words = fmt("mod.ini %d keys, data INI %d items, configschema %d settings, mod.manifest %d lines, %d errors%s", c.modini_keys, c.data_items,
        c.schema_settings, c.manifest_lines, c.errors, #errs > 0 and (" (" .. concat(errs, ", ") .. ")") or "")
    return #errs == 0, c, words
end
