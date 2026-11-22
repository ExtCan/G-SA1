-- G-SA1 custom skins' pictures, the pure part (1.0.0-beta1b, lane r1b-module; sadc docs/research/gsa1_100_skins.md 3.7 T3, T4, T6 and 3.9.1, with
-- sadc/build/research/plan100s2/tex/section.md 2.2, T3, 5.1). Both realms, no engine call, no state: the tests run it as it is. It touches the
-- skins' registry only inside functions (RS.18: this file loads before sh_skins.lua). feat/cl_skinpics.lua (the client) does the scan, the reads
-- and the reports with these rules. The owner's answers: 31 (a missing picture is a magenta and black checkerboard: libsa1 makes it), 34 (PVM and
-- PVMX are read, as PNG, JPEG, DDS and PVR are: libsa1 decodes every one; G-SA1 never parses a picture, it only finds the files and hands their bytes).
--   P.ParseIndex(bytes)        a texture pack's index.txt (the Mod Loader's format: "<global index>,<file name>[,<W>x<H>]", "#" lines and blank lines
--                              skipped). EVERY counted line is a number, even a bad one (its picture is missing, with its line): the Mod Loader drops
--                              the whole pack at a bad line; the owner asked to see exactly which pictures are missing (answer 31).
--   P.Forms(listing, opts)     which files of a skin folder are picture sources, and which set each serves by its name (T3's table, as data)
--   P.GroupItems(src, parsed, files)   the pictures of an index.txt folder: line k -> number k, each file looked up in its own folder, never as a path
--   P.SetOfName(name, base)    "base" / "super" / "hud" for a source named after the base's archive (Sonic: SONIC, SUPERSONIC, CON_REGULAR), else nil
--   P.Choices(s) / P.FormatChoices(t)   the text of gsa1_skins_picsets: "<console name>/<set>=<relative path>" entries separated by ";"
--   P.SortNames(list)          the host's order (lower case, then bytes): the order libsa1 breaks its last ties by
GSA1 = GSA1 or {}
local P = GSA1.SkinPics or {}
GSA1.SkinPics = P

-- T6's caps (libsa1 and the module check the same numbers: libsa1.h SA1_SKIN_PIC_*; these are G-SA1's, checked before a byte is read)
P.CAPS = {
    index_bytes = 65536,          -- an index.txt
    index_lines = 4096,           -- its counted lines
    line_bytes = 1024,            -- a line
    folder_names = 256,           -- names in one folder (files and folders)
    sub_folders = 64,             -- sub-folders of textures/
    archives = 32,                -- PVMX / PVM / PRS files of a skin
    singles = 512,                -- single pictures of a skin
    picture_file = 8 * 1048576,   -- a picture file (SA1_SKIN_PIC_FILE_MAX)
    archive_file = 32 * 1048576,  -- an archive file (SA1_SKIN_PIC_ARCHIVE_MAX)
    total = 64 * 1048576,         -- all picture bytes of a skin handed in one call (SA1_SKIN_PIC_TOTAL_MAX)
    check_archive = 1048576,      -- the check reads a PVMX's first 1 MiB (RS2.8; a PVM or PRS whole)
    check_picture = 65536,        -- and a picture's first 64 KiB
    name_bytes = 260,             -- a relative path (SA1_SKIN_NAME_MAX, I.Path)
    numbers = 256,                -- texture numbers 0 .. 255 a set (SA1_SKIN_TEX_NUMBERS)
}
P.SETS = { "base", "super", "hud" }
P.SET_LABEL = { base = "Sonic's pictures", super = "Super Sonic's pictures", hud = "the lives icon" }
-- the base's archives a source may be named after (the Mod Loader's own rule: a pack replaces the archive of its name; READ FileMap.cpp, tex 2.3).
-- Only Sonic wears a skin in 1.0.0 (sh_skins.lua K.Register)
P.SET_NAMES = { sonic = { sonic = "base", supersonic = "super", con_regular = "hud" } }
P.SET_ARCHIVE = { base = "SONIC", super = "SUPERSONIC", hud = "CON_REGULAR" }
P.PICTURE_EXT = { png = "png", jpg = "jpeg", jpeg = "jpeg", dds = "dds", pvr = "pvr" }
P.ARCHIVE_EXT = { pvmx = "pvmx", pvm = "pvm", prs = "prs" }
P.NOT_READ_EXT = { bmp = "a BMP picture", tga = "a TGA picture", gif = "a GIF picture", gvm = "a GameCube texture archive (GVM)" }

local lower, sub, find, byte, format = string.lower, string.sub, string.find, string.byte, string.format

-- the host's order: lower case first, then the bytes (gsa1_100_skins.md SK4)
function P.SortNames(list)
    table.sort(list, function(a, b)
        local la, lb = lower(a), lower(b)
        if la ~= lb then return la < lb end
        return a < b
    end)
    return list
end

-- a name's stem and extension (lower case); "" when there is no dot
local function split_ext(name)
    local stem, ext = string.match(name, "^(.*)%.([^%.]*)$")
    if not stem then return name, "" end
    return stem, lower(ext)
end
P.SplitExt = split_ext

-- a file name that is no path: no "/", "\", ":", "..", control byte; 1 .. 255 bytes
local function plain_name(s)
    if type(s) ~= "string" or s == "" or #s > 255 then return false end
    if find(s, "/", 1, true) or find(s, "\\", 1, true) or find(s, ":", 1, true) or find(s, "..", 1, true) then return false end
    for i = 1, #s do
        local c = byte(s, i)
        if c < 32 or c == 127 then return false end
    end
    return true
end
P.PlainName = plain_name

function P.SetOfName(name, base)
    local t = P.SET_NAMES[lower(tostring(base or "sonic"))]
    if not t or type(name) ~= "string" then return nil end
    return t[lower(name)]
end

-- the number of a numbered picture ("0.png" .. "255.dds"): up to 3 decimal digits; nil: not one
function P.NumberOfName(name)
    local digits, ext = string.match(tostring(name), "^(%d%d?%d?)%.([%w]+)$")
    if not digits or not P.PICTURE_EXT[lower(ext)] then return nil end
    local n = tonumber(digits)
    if not n or n > 255 then return nil end
    return n
end

-- index.txt. Returns { lines = { { number = k, line = <line in the file>, gbix = n | nil, name = s | nil, bad = why | nil }, ... }, count = n,
-- notes = { ... } } or nil, why (not text at all, or over the cap)
function P.ParseIndex(bytes)
    if type(bytes) ~= "string" then return nil, "no bytes" end
    local C = P.CAPS
    if #bytes > C.index_bytes then return nil, format("index.txt is over %d bytes", C.index_bytes) end
    local out = { lines = {}, count = 0, notes = {} }
    local pos, n, lineno = 1, #bytes, 0
    -- (a UTF-8 byte-order mark at the start is skipped)
    if sub(bytes, 1, 3) == "\239\187\191" then pos = 4 end
    while pos <= n do
        local e = find(bytes, "\n", pos, true)
        local last = (e or (n + 1)) - 1
        lineno = lineno + 1
        local len = last - pos + 1
        if len > 0 and byte(bytes, last) == 13 then last, len = last - 1, len - 1 end
        if len > C.line_bytes then
            if out.count >= C.index_lines then
                out.notes[#out.notes + 1] = format("more than %d lines: line %d and later not read", C.index_lines, lineno)
                break
            end
            out.lines[#out.lines + 1] = { number = out.count, line = lineno, bad = format("line %d is over %d bytes", lineno, C.line_bytes) }
            out.count = out.count + 1
        elseif len > 0 and byte(bytes, pos) ~= 35 then
            local s = sub(bytes, pos, last)
            if not string.match(s, "^%s*$") then
                if out.count >= C.index_lines then
                    out.notes[#out.notes + 1] = format("more than %d lines: line %d and later not read", C.index_lines, lineno)
                    break
                end
                local rec = { number = out.count, line = lineno }
                local comma = find(s, ",", 1, true)
                if not comma then
                    rec.bad = format("line %d has no comma (global index, file name)", lineno)
                else
                    local gtext = string.match(sub(s, 1, comma - 1), "^%s*(%d+)%s*$")
                    local g = gtext and #gtext <= 10 and tonumber(gtext) or nil
                    if not g or g > 4294967295 then
                        rec.bad = format("line %d: the global index is not a whole number from 0 to 4294967295", lineno)
                    else
                        rec.gbix = g
                        local rest = sub(s, comma + 1)
                        local c2 = find(rest, ",", 1, true)
                        local name = c2 and sub(rest, 1, c2 - 1) or rest
                        if name == "" then
                            rec.bad = format("line %d names no file", lineno)
                        elseif not plain_name(name) then
                            rec.bad = format("line %d names a path, not a file in its folder", lineno)
                        else
                            rec.name = name
                        end
                    end
                end
                out.lines[#out.lines + 1] = rec
                out.count = out.count + 1
            end
        end
        if not e then break end
        pos = e + 1
    end
    return out
end

-- one folder's names as file.Find gave them: { files = {...}, dirs = {...} }; the caps of T6 applied (the rest counted in notread)
local function cap_names(t, notread, where)
    local files, dirs = {}, {}
    local total = 0
    for _, nm in ipairs(t and t.files or {}) do
        total = total + 1
        if total <= P.CAPS.folder_names then files[#files + 1] = nm end
    end
    for _, nm in ipairs(t and t.dirs or {}) do
        total = total + 1
        if total <= P.CAPS.folder_names then dirs[#dirs + 1] = nm end
    end
    if total > P.CAPS.folder_names then
        notread[#notread + 1] = { path = where, why = format("%d names: only the first %d are read", total, P.CAPS.folder_names) }
    end
    return P.SortNames(files), P.SortNames(dirs)
end

-- T3's table. listing = { textures = { files = {...}, dirs = {...}, sub = { [dir name] = { files = {...}, dirs = {...} } } } | nil,
-- system = { files = {...}, dirs = {...} } | nil, prefix = "" | "<include folder>/", textures_name = <the folder's own spelling of "textures">,
-- system_name = <of "system"> }; opts = { modloader = bool, base = "sonic" }.
-- Returns { sources = { { kind = "archive" | "group", form = "pvmx" | "pvm" | "prs" | "index" | "numbered", path = <relative path: the archive,
-- or the group's index.txt / folder>, dir = <the group's folder>, files = <the group's folder's names>, items = <numbered: { { number, name } }>,
-- set = "base" | "super" | "hud" | "auto", named = bool, stem = <the name the set was told by> }, ... }, notread = { { path, why }, ... },
-- archives = n, folders = n, singles = n }
function P.Forms(listing, opts)
    opts = opts or {}
    local base = opts.base or "sonic"
    local pre = listing and listing.prefix or ""
    local tdir = (listing and listing.textures_name or "textures") .. "/"
    local sdir = (listing and listing.system_name or "system") .. "/"
    local out = { sources = {}, notread = {}, archives = 0, folders = 0, singles = 0 }
    local function add(s)
        if s.kind == "archive" then
            if out.archives >= P.CAPS.archives then
                out.notread[#out.notread + 1] = { path = s.path, why = format("more than %d picture archives in the skin", P.CAPS.archives) }
                return
            end
            out.archives = out.archives + 1
        else
            out.folders = out.folders + 1
        end
        out.sources[#out.sources + 1] = s
    end
    local function named(stem)
        local set = P.SetOfName(stem, base)
        return set or "auto", set ~= nil
    end
    local tex = listing and listing.textures
    if tex then
        local files, dirs = cap_names(tex, out.notread, pre .. tdir)
        local has_root_index = false
        for _, nm in ipairs(files) do
            if lower(nm) == "index.txt" then has_root_index = nm end
        end
        -- sub-folders: a texture pack folder when it has an index.txt (any case), named after the archive it replaces
        local nsub = 0
        for _, d in ipairs(dirs) do
            nsub = nsub + 1
            local path = pre .. tdir .. d
            if nsub > P.CAPS.sub_folders then
                out.notread[#out.notread + 1] = { path = path, why = format("more than %d folders in textures/", P.CAPS.sub_folders) }
            else
                local st = tex.sub and tex.sub[d]
                local sfiles = st and cap_names(st, out.notread, path .. "/") or {}
                local idx = nil
                for _, nm in ipairs(sfiles) do
                    if lower(nm) == "index.txt" then idx = nm end
                end
                if idx then
                    local set, isnamed = named(d)
                    add({ kind = "group", form = "index", path = path .. "/" .. idx, dir = path, files = sfiles, set = set, named = isnamed, stem = d })
                else
                    out.notread[#out.notread + 1] = { path = path, why = "a folder without an index.txt" }
                end
            end
        end
        local numbered, seen = {}, {}
        for _, nm in ipairs(files) do
            local stem, ext = split_ext(nm)
            local path = pre .. tdir .. nm
            if lower(nm) == "index.txt" then
                if opts.modloader then
                    out.notread[#out.notread + 1] = { path = path, why = "in a Mod Loader mod it lists single PVR replacements by entry name, which no skin part uses" }
                end
            elseif ext == "pvmx" then
                local set, isnamed = named(stem)
                add({ kind = "archive", form = "pvmx", path = path, set = set, named = isnamed, stem = stem })
            elseif ext == "pvm" and not opts.modloader then
                local set, isnamed = named(stem)
                add({ kind = "archive", form = "pvm", path = path, set = set, named = isnamed, stem = stem })
            elseif P.PICTURE_EXT[ext] and not opts.modloader and not has_root_index and P.NumberOfName(nm) then
                local k = P.NumberOfName(nm)
                if seen[k] then
                    out.notread[#out.notread + 1] = { path = path, why = format("picture number %d twice (%s is used)", k, seen[k]) }
                else
                    seen[k] = nm
                    numbered[#numbered + 1] = { number = k, name = nm }
                end
            elseif P.NOT_READ_EXT[ext] then
                out.notread[#out.notread + 1] = { path = path, why = P.NOT_READ_EXT[ext] .. ": not read" }
            elseif opts.modloader then
                out.notread[#out.notread + 1] = { path = path, why = "a loose file in textures/: the Mod Loader skips it" }
            elseif has_root_index and P.PICTURE_EXT[ext] then
                -- (a picture of the root index.txt's group: listed by the group, not here)
            else
                out.notread[#out.notread + 1] = { path = path, why = "not a picture source of a skin" }
            end
        end
        if has_root_index and not opts.modloader then
            add({ kind = "group", form = "index", path = pre .. tdir .. has_root_index, dir = pre .. string.sub(tdir, 1, -2), files = files, set = "base",
                  named = true, stem = "textures/index.txt" })
        elseif #numbered > 0 then
            table.sort(numbered, function(a, b) return a.number < b.number end)
            add({ kind = "group", form = "numbered", path = pre .. string.sub(tdir, 1, -2), dir = pre .. string.sub(tdir, 1, -2), files = files, items = numbered, set = "base",
                  named = true, stem = "numbered pictures" })
        end
    end
    local sys = listing and listing.system
    if sys then
        local files, dirs = cap_names(sys, out.notread, pre .. sdir)
        for _, nm in ipairs(files) do
            local stem, ext = split_ext(nm)
            local path = pre .. sdir .. nm
            if ext == "pvm" or ext == "prs" then
                local set, isnamed = named(stem)
                add({ kind = "archive", form = ext, path = path, set = set, named = isnamed, stem = stem })
            elseif ext == "gvm" then
                out.notread[#out.notread + 1] = { path = path, why = P.NOT_READ_EXT.gvm .. ": not read" }
            else
                out.notread[#out.notread + 1] = { path = path, why = "a system/ file that is not a texture archive: the PC game's data, not read" }
            end
        end
        for _, d in ipairs(dirs) do
            out.notread[#out.notread + 1] = { path = pre .. sdir .. d, why = "a folder in system/: not read" }
        end
    end
    return out
end

-- the pictures of a group: { { number = k, name = <file name in its folder> | nil, gbix = x | nil, why = <why it is missing> | nil }, ... }.
-- An index.txt's line k is number k (every counted line, a bad one included); a file is found in its own folder's names case-insensitively, never
-- as a path. Numbers past 255 are counted and not read (T4)
function P.GroupItems(src, parsed, files)
    local out, notes = {}, {}
    local byLower = {}
    for _, nm in ipairs(files or src.files or {}) do
        local l = lower(nm)
        if byLower[l] == nil then byLower[l] = nm end
    end
    if src.form == "numbered" then
        for _, it in ipairs(src.items or {}) do
            out[#out + 1] = { number = it.number, name = it.name }
        end
        return out, notes
    end
    for _, rec in ipairs(parsed and parsed.lines or {}) do
        if rec.number >= P.CAPS.numbers then
            notes[#notes + 1] = format("line %d is picture number %d: numbers 0 to %d are read", rec.line, rec.number, P.CAPS.numbers - 1)
            break
        end
        local it = { number = rec.number, gbix = rec.gbix, line = rec.line }
        if rec.bad then
            it.why = rec.bad
        else
            local found = byLower[lower(rec.name)]
            local _, ext = split_ext(rec.name)
            if not found then
                it.why = format("index.txt line %d names a file that is not there", rec.line)
            elseif lower(found) == "index.txt" then
                it.why = format("index.txt line %d names the index itself", rec.line)
            elseif P.NOT_READ_EXT[ext] then
                it.why = format("index.txt line %d names %s, which is not read", rec.line, P.NOT_READ_EXT[ext])
            elseif not P.PICTURE_EXT[ext] then
                it.why = format("index.txt line %d names a file that is not a PNG, JPEG, DDS or PVR picture", rec.line)
            else
                it.name = found
            end
        end
        out[#out + 1] = it
    end
    return out, notes
end

-- gsa1_skins_picsets: "<console name>/<set>=<relative path>;..."; "%", ";" and "=" in a path are written %25, %3B, %3D
local function enc(s) return (string.gsub(s, "[%%;=]", function(c) return format("%%%02X", byte(c)) end)) end
local function dec(s) return (string.gsub(s, "%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local SET_OK = { base = true, super = true, hud = true }

-- { [console name] = { [set] = relative path } } (a bad entry is left out)
function P.Choices(s)
    local t = {}
    if type(s) ~= "string" or #s > 65536 then return t end
    for part in string.gmatch(s, "[^;]+") do
        local id, set, val = string.match(part, "^%s*([a-z][a-z0-9_]*)/(%a+)=(.+)$")
        if id and SET_OK[set] then
            val = dec(val)
            if #val <= P.CAPS.name_bytes and plain_name(string.gsub(val, "/", "_")) then
                t[id] = t[id] or {}
                t[id][set] = val
            end
        end
    end
    return t
end

function P.FormatChoices(t)
    local ids = {}
    for id in pairs(t or {}) do
        if type(id) == "string" and string.match(id, "^[a-z][a-z0-9_]*$") then ids[#ids + 1] = id end
    end
    table.sort(ids)
    local parts = {}
    for _, id in ipairs(ids) do
        for _, set in ipairs(P.SETS) do
            local v = t[id][set]
            if type(v) == "string" and v ~= "" then parts[#parts + 1] = id .. "/" .. set .. "=" .. enc(v) end
        end
    end
    return table.concat(parts, ";")
end
