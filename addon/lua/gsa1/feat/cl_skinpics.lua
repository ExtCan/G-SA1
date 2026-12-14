-- G-SA1 custom skins' pictures, the client part (1.0.0-beta1b, lane r1b-module; sadc docs/research/gsa1_100_skins.md 3.7 T1-T11, 3.9.1, 3.9.3, 4 rows
-- 6-8 and 20, 5; its API for the other lanes: sadc/build/research/r100/r1b-module/API.md). The owner's answers 31 (a missing picture is a magenta and
-- black checkerboard, one per missing picture), 34 (PVM and PVMX are read), 40 (the Mods page lists each skin's picture sets as choices, changes apply
-- at once and are remembered).
-- What it does: finds a skin folder's picture sources (textures/ and system/, sh_skinpics.lua's rules), reads their bytes through I.Open (RS2.15:
-- never a program file), hands them to the module in the skin's description (GSA1.SkinPics.DescFields, merged by feat/cl_skinsfile.lua into
-- K.DescOf's file branch), and turns libsa1's reports into log lines, the self-check lines and the Mods page's choices. libsa1 decodes every picture
-- into the skin's own archive (64 + its slot); cl_textures.lua paints them exactly as it paints the game's own textures (T1: the path the owner's game
-- has drawn since 0.4), its render targets named _g<generation> for a file skin's archive (T10: GSA1.Tex.DropArchive). G-SA1 never parses or decodes
-- a picture, never writes a file, and never writes in a skin folder. Log lines name a skin by its folder (or its skin.ini name), never by a mod.ini
-- name (RS2.10), and carry no texel of any picture.
-- The module's gsa1.SkinCheck, SkinPreload and SkinRelease are observed here (each answer passed on unchanged), so every check, first use and
-- release of a custom skin reaches GSA1.SkinPics.Checked / Loaded / Released whoever calls them; the state is kept by the skin's identity, so a rescan
-- that makes new entries keeps it.
GSA1 = GSA1 or {}
local P = GSA1.SkinPics or {}
GSA1.SkinPics = P
local format, lower, sub = string.format, string.lower, string.sub

P.version = P.version or 0
local function bump() P.version = P.version + 1 end
function P.Version() return P.version end

P.MISSING_WORD = { [0] = "checker", [1] = "white", [2] = "sonic" }
P.MISSING_TEXT = { checker = "a magenta and black checkerboard", white = "white", sonic = "Sonic's own picture" }
P.FILL_ORDER = { "checker", "white", "sonic" }
P.SET_ONE = { base = "Sonic's picture", super = "Super Sonic's picture", hud = "the lives icon's picture" }
-- the HUD single picture's number (a skin.ini's life_icon_location; libsa1.h SA1_SKIN_SET_HUD: the base's lives icon, Sonic's CON_REGULAR texture 12)
P.HUD_NUMBER = 12
P.POLL = 2                      -- seconds: the watch's looks at a loaded custom skin's picture files while the Mods page is shown, and a change's second look (P.Watch)

P.HELP = "The model's pictures go in the skin's textures folder as the mod ships them: a .pvmx pack or a folder with an index.txt named after the "
    .. "game's archive (SONIC for Sonic, SUPERSONIC for Super Sonic), or for a skin.ini skin textures/index.txt or 0.png, 1.png, ...; PNG, JPG, DDS, "
    .. "PVR, PVM and PVMX are read. A missing or broken picture shows as a magenta and black checkerboard. Picture settings show at once; changed "
    .. "picture files show a few seconds after this page sees them (while it is open). Changing them many times in one session uses video memory until "
    .. "Garry's Mod restarts."

-- rows 6, 7 and 8 of gsa1_100_skins.md 4 (their controls are on the Mods page: GSA1.SkinPics.Rows, GSA1.SkinPics.Sets)
local cv_missing = GSA1.ConVar("gsa1_skins_missing", "0", "A missing picture of a custom skin is drawn as: 0 a magenta and black checkerboard, "
    .. "1 white, 2 Sonic's own Dreamcast picture of that number", 0, 2)
local cv_picmax = GSA1.ConVar("gsa1_skins_pic_max", "1024", "Largest picture of a custom skin (1024, 512 or 256 pixels a side): bigger ones are "
    .. "made smaller when the skin loads", 256, 1024)
local cv_picsets = GSA1.ConVar("gsa1_skins_picsets", "", "Your choice of picture set per custom skin (the Mods page): "
    .. "<console name>/<set>=<file>, separated by ;")
GSA1.cv = GSA1.cv or {}
GSA1.cv.skins_missing, GSA1.cv.skins_pic_max, GSA1.cv.skins_picsets = cv_missing, cv_picmax, cv_picsets

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("skins", fmt, ...) end
end

-- the missing-picture word and the largest side the ConVars ask for now
function P.Missing()
    local v = cv_missing and math.floor(tonumber(cv_missing:GetString()) or 0) or 0
    return P.MISSING_WORD[v] or "checker"
end
function P.PicMax()
    local v = cv_picmax and tonumber(cv_picmax:GetString()) or 1024
    if v and v <= 256 then return 256 elseif v and v <= 512 then return 512 end
    return 1024
end

-- the skin folder's DATA path, the name a log line uses (RS2.10), the skin.ini reader's module (r1b-gsa1's sh_skinsini.lua: I.Open, I.Read, I.ReadHead)
local function folder_of(e)
    if type(e.folder) == "string" and e.folder ~= "" then return e.folder end
    local K = GSA1.Skins
    return K and K.Folder and K.Folder(e) or ("gsa1/skins/sonic/" .. tostring(e.id))
end
P.FolderOf = folder_of
local function name_of(e)
    if type(e.log_name) == "string" and e.log_name ~= "" then return e.log_name end
    local F = GSA1.SkinsFile
    if F and F.LogName then
        local ok, n = pcall(F.LogName, e)
        if ok and type(n) == "string" and n ~= "" and n ~= "?" then return n end
    end
    return tostring(e.folder_name or string.match(folder_of(e), "([^/]+)$") or e.id)
end
P.NameOf = name_of
local function ini()
    return GSA1.SkinsIni
end
local function is_modloader(e)
    return e.kind == "modloader" or e.modloader == true
end

-- the skin's state, kept by its identity (feat/cl_skinsfile.lua makes a new entry at each scan and keeps the identity while the files do not change)
P.state = P.state or {}
local function key_of(e)
    return tostring(e.identity or ("id:" .. tostring(e.id)))
end
local function st(e)
    local k = key_of(e)
    local s = P.state[k]
    if not s then
        s = { logged = {}, picks = {} }
        P.state[k] = s
    end
    e.pics, e.picks, e.pics_loaded = s.pics, s.picks, s.loaded
    return s
end
P.StateOf = st

-- the never-open list of a skin as I.Open takes it (an array of paths: e.never, r1b-modloader's resolved DLLFile)
local function never_of(e)
    local out = {}
    if type(e.never) == "table" then
        for _, p in ipairs(e.never) do out[#out + 1] = p end
    end
    if type(e.never_open) == "table" then
        for p, on in pairs(e.never_open) do if on == true then out[#out + 1] = p end end
    end
    return out
end
-- a program file is never opened (RS2.15): every .dll and .exe in any case, and every path of the never-open list
local function is_program(e, rel)
    local I = ini()
    if I and I.IsProgram then return I.IsProgram(rel, never_of(e)) end
    local l = lower(rel)
    if string.match(l, "%.dll[%. ]*$") or string.match(l, "%.exe[%. ]*$") then return true end
    for _, p in ipairs(never_of(e)) do
        if lower(string.gsub(p, "\\", "/")) == l then return true end
    end
    return false
end
P.IsProgram = is_program

-- (1.0.0-beta1b2: inside the custom skins' load, feat/cl_skinsfile.lua's job, each file asked gives the frame back once its budget is spent, and a file is
-- read in pieces: F.Yield, F.ReadFile)
local function yield()
    local SF = GSA1.SkinsFile
    if SF and SF.Yield then SF.Yield() end
end
local function in_job()
    local SF = GSA1.SkinsFile
    return SF and SF.InJob and SF.InJob() and SF.ReadFile ~= nil
end

-- the bytes of rel (relative to the skin folder): its first `head` bytes, or the whole file; at most `cap` bytes a file. Returns data, size | nil,
-- why, size. Through I.Read / I.ReadHead (the one open function of a skin folder); the bytes read must be the bytes asked ("read N of M bytes")
function P.ReadBytes(e, rel, cap, head)
    local folder = folder_of(e)
    if is_program(e, rel) then return nil, "a program file: never opened", 0 end
    local size = file.Size(folder .. "/" .. rel, "DATA")
    yield()
    if type(size) ~= "number" or size < 0 then return nil, "is not there", 0 end
    if size > cap then return nil, format("is %d bytes: at most %d are read", size, cap), size end
    local I = ini()
    if I and I.Read and I.ReadHead then
        local data, s2
        local SF = in_job() and GSA1.SkinsFile or nil
        if head and head < size then
            if SF then data, s2 = SF.ReadFile(folder, rel, cap, never_of(e), head) else data, s2 = I.ReadHead(folder, rel, head, never_of(e)) end
        else
            if SF then data, s2 = SF.ReadFile(folder, rel, cap, never_of(e)) else data, s2 = I.Read(folder, rel, cap, never_of(e)) end
        end
        if not data then return nil, tostring(s2 or "cannot be read"), size end
        return data, tonumber(s2) or size
    end
    local want = head and math.min(head, size) or size
    local f = file.Open(folder .. "/" .. rel, "rb", "DATA")
    if not f then return nil, "cannot be opened", size end
    local ok, data = pcall(function() return want > 0 and f:Read(want) or "" end)
    pcall(function() f:Close() end)
    if not ok then return nil, "the read failed", size end
    data = data or ""
    if #data ~= want then return nil, format("read %d of %d bytes", #data, want), size end
    return data, size
end

-- a folder's names (file.Find, DATA); the sub-folder of `names` whose name is `want` in any case
local function list(path)
    local files, dirs = file.Find(path .. "/*", "DATA")
    yield()
    return { files = files or {}, dirs = dirs or {} }
end
local function find_dir(dirs, want)
    for _, d in ipairs(dirs or {}) do
        if lower(d) == want then return d end
    end
    return nil
end

-- the listing of one folder (the skin folder, or an include folder relative to it) for P.Forms
local function listing_of(e, rel)
    local base = folder_of(e) .. (rel ~= "" and ("/" .. rel) or "")
    local root = list(base)
    local L = { prefix = rel ~= "" and (rel .. "/") or "" }
    local t = find_dir(root.dirs, "textures")
    if t then
        local tl = list(base .. "/" .. t)
        tl.sub = {}
        for i, d in ipairs(tl.dirs) do
            if i > P.CAPS.sub_folders then break end
            tl.sub[d] = list(base .. "/" .. t .. "/" .. d)
        end
        L.textures, L.textures_name = tl, t
    end
    local s = find_dir(root.dirs, "system")
    if s then L.system, L.system_name = list(base .. "/" .. s), s end
    return L
end

-- a skin.ini's life_icon_location relative to the skin folder (inside it only), or nil, why. The reader gives "[skin folder]/<rel>"; a DATA path inside
-- the folder is taken too
local function hud_rel(e)
    local loc = e.life_icon_location
    if not (e.use_life_icon and type(loc) == "string" and loc ~= "") then return nil end
    local I = ini()
    local rel
    if lower(sub(loc, 1, 13)) == "[skin folder]" then
        if I and I.Path then
            local r, why = I.Path(loc)
            if not r then return nil, "life_icon_location: " .. tostring(why) end
            rel = r
        else
            rel = string.gsub(sub(loc, 15), "\\", "/")
        end
    else
        local root = folder_of(e) .. "/"
        if lower(sub(loc, 1, #root)) ~= lower(root) then return nil, "life_icon_location is not inside the skin folder" end
        rel = sub(loc, #root + 1)
    end
    if rel == "" or string.find(rel, "..", 1, true) or string.find(rel, ":", 1, true) or string.find(rel, "\\", 1, true) then
        return nil, "life_icon_location is not a file of the skin folder"
    end
    return rel
end

-- the stamp of the picture files (names, sizes and times; no read): a change re-makes the pictures (T10). yield (nil, or a function): called after each
-- folder listed and each file asked, so the watch (P.Watch) spreads one look over frames
local function stamp_of(e, yield)
    local parts = {}
    local root = folder_of(e)
    local function walk(rel, depth)
        local l = list(root .. (rel ~= "" and ("/" .. rel) or ""))
        if yield then yield() end
        for _, n in ipairs(l.files) do
            local p = (rel ~= "" and (rel .. "/") or "") .. n
            parts[#parts + 1] = p .. ":" .. tostring(file.Size(root .. "/" .. p, "DATA")) .. ":" .. tostring(file.Time(root .. "/" .. p, "DATA"))
            if yield then yield() end
        end
        if depth > 0 then
            for i, d in ipairs(l.dirs) do
                if i > P.CAPS.sub_folders then break end
                walk((rel ~= "" and (rel .. "/") or "") .. d, depth - 1)
            end
        end
    end
    local dirs = { "" }
    for _, d in ipairs(type(e.pic_dirs) == "table" and e.pic_dirs or {}) do dirs[#dirs + 1] = d end
    for _, base in ipairs(dirs) do
        local top = list(root .. (base ~= "" and ("/" .. base) or ""))
        if yield then yield() end
        local t, s = find_dir(top.dirs, "textures"), find_dir(top.dirs, "system")
        if t then walk((base ~= "" and (base .. "/") or "") .. t, 1) end
        if s then walk((base ~= "" and (base .. "/") or "") .. s, 0) end
    end
    local hrel = hud_rel(e)
    if hrel then parts[#parts + 1] = "hud:" .. hrel .. ":" .. tostring(file.Size(root .. "/" .. hrel, "DATA")) .. ":" .. tostring(file.Time(root .. "/" .. hrel, "DATA")) end
    P.SortNames(parts)
    return table.concat(parts, "|"), #parts
end

local function not_read_words(list_)
    if #list_ == 0 then return "none" end
    local w = {}
    for i, n in ipairs(list_) do
        if i > 4 then
            w[#w + 1] = format("and %d more", #list_ - 4)
            break
        end
        w[#w + 1] = n.path .. " (" .. n.why .. ")"
    end
    return format("%d: %s", #list_, table.concat(w, "; "))
end

-- THE SCAN of a skin's pictures (no picture byte read: the index.txt files only). Kept in the skin's state; returns it
function P.Scan(e)
    local t0 = SysTime()
    local s0 = st(e)
    local S = { sources = {}, notread = {}, archives = 0, folders = 0, singles = 0, bytes = 0, notes = {} }
    local dirs = { "" }
    for _, d in ipairs(type(e.pic_dirs) == "table" and e.pic_dirs or {}) do
        if type(d) == "string" and d ~= "" then dirs[#dirs + 1] = d end
    end
    local any_folder = false
    for _, d in ipairs(dirs) do
        local L = listing_of(e, d)
        if L.textures or L.system then any_folder = true end
        local F = P.Forms(L, { modloader = is_modloader(e), base = e.base or "sonic" })
        for _, s in ipairs(F.sources) do
            if s.kind == "archive" and S.archives >= P.CAPS.archives then
                S.notread[#S.notread + 1] = { path = s.path, why = format("more than %d picture archives in the skin", P.CAPS.archives) }
            else
                if s.kind == "archive" then S.archives = S.archives + 1 else S.folders = S.folders + 1 end
                S.sources[#S.sources + 1] = s
            end
        end
        for _, n in ipairs(F.notread) do S.notread[#S.notread + 1] = n end
    end
    -- the HUD single picture of a skin.ini (use_life_icon=true)
    local hrel, hwhy = hud_rel(e)
    if hrel then
        local dir, nm = string.match(hrel, "^(.*)/([^/]+)$")
        if not dir then dir, nm = "", hrel end
        S.sources[#S.sources + 1] = { kind = "group", form = "hud", path = hrel, dir = dir, set = "hud", named = true, stem = "life_icon_location",
                                      items = { { number = P.HUD_NUMBER, name = nm } } }
        S.folders = S.folders + 1
    elseif hwhy then
        S.notes[#S.notes + 1] = hwhy
    end
    -- the groups' pictures (an index.txt read and parsed; the numbered ones as they are), at most CAPS.singles in all
    for _, s in ipairs(S.sources) do
        if s.kind == "archive" then
            local sz = file.Size(folder_of(e) .. "/" .. s.path, "DATA")
            yield()
            s.size = type(sz) == "number" and sz or -1
            if s.size > 0 then S.bytes = S.bytes + s.size end
        else
            local items, notes = s.items, {}
            if s.form == "index" then
                local bytes, why = P.ReadBytes(e, s.path, P.CAPS.index_bytes)
                local parsed, perr
                if bytes then parsed, perr = P.ParseIndex(bytes) else perr = why end
                if not parsed then
                    s.refused = tostring(perr)
                    items = {}
                else
                    items, notes = P.GroupItems(s, parsed, s.files)
                    for _, n in ipairs(parsed.notes) do notes[#notes + 1] = n end
                    s.lines, s.bad = parsed.count, 0
                    for _, it in ipairs(items) do
                        if it.why then s.bad = s.bad + 1 end
                    end
                end
            elseif s.form ~= "hud" then
                items = P.GroupItems(s)
            end
            for _, it in ipairs(items or {}) do
                if it.name then
                    if S.singles >= P.CAPS.singles then
                        it.why, it.name = format("more than %d single pictures in the skin", P.CAPS.singles), nil
                    else
                        S.singles = S.singles + 1
                        local rel = (s.dir ~= "" and (s.dir .. "/") or "") .. it.name
                        local sz = file.Size(folder_of(e) .. "/" .. rel, "DATA")
                        yield()
                        it.rel, it.size = rel, type(sz) == "number" and sz or -1
                        if it.size > 0 then S.bytes = S.bytes + it.size end
                    end
                end
            end
            s.items, s.notes = items or {}, notes
        end
    end
    S.stamp = stamp_of(e, in_job() and yield or nil)
    S.any_folder = any_folder
    S.ms = (SysTime() - t0) * 1000
    S.check = s0.pics and s0.pics.stamp == S.stamp and s0.pics.check or nil
    s0.pics = S
    e.pics = S
    -- the scan line (once per change of the files)
    local key = "scan " .. S.stamp
    if not s0.logged[key] then
        s0.logged[key] = true
        if not any_folder and not hrel then
            log("%s: pictures: no textures folder", name_of(e))
        else
            log("%s: pictures: %d archive files, %d folders with pictures, %d single pictures (%d bytes); not read: %s", name_of(e),
                S.archives, S.folders, S.singles, S.bytes, not_read_words(S.notread))
        end
        for _, s in ipairs(S.sources) do
            if s.refused then
                log("%s: %s refused: %s", name_of(e), s.path, s.refused)
            elseif s.form == "index" then
                log("%s: %s: %d lines, %d pictures missing by their line%s", name_of(e), s.path, s.lines or 0, s.bad or 0,
                    (#(s.notes or {}) > 0) and ("; " .. table.concat(s.notes, "; ")) or "")
            end
        end
        for _, n in ipairs(S.notes) do log("%s: %s", name_of(e), n) end
    end
    bump()
    return S
end

-- the owner's choices of this skin: { [set] = relative path }
local function choices_of(e)
    return P.Choices(cv_picsets and cv_picsets:GetString() or "")[tostring(e.id)] or {}
end

-- what the check said of a source (by its path)
local HOW_SERVES = { named = true, chosen = true, measure = true, colour = true }
local function check_of(e, s)
    local S = st(e).pics
    local C = S and S.check
    return C and C.by_path[s.path] or nil
end

-- 1.0.0-beta2 (beta 1c's part; sadc build/research/plan100b2/1c 4.4): whether the skin's Super Sonic pictures are handed at its first use: when it may turn Super
-- (feat/cl_skinsfile.lua F.SuperWanted: the module's skin_file 2, "Custom skins can turn Super Sonic", the transformation) and its report does not say it has no Super
-- Sonic body (before its check, so a skin worn at once is painted right); a module before skin_file 2 never draws them
local function super_wanted(e)
    local F = GSA1.SkinsFile
    if not (F and F.SuperWanted and F.SuperBody) then return false end
    return F.SuperWanted(e) and F.SuperBody(e) ~= false
end
P.SuperWanted = super_wanted
-- whether the module can draw a skin's Super Sonic at all (the Super row's greying)
local function super_module()
    local F = GSA1.SkinsFile
    return F ~= nil and F.Has1c ~= nil and F.Has1c()
end
P.SUPER_GREYED = "Super Sonic on custom skins needs the 1.0.0-beta2 module"

-- the source's set for the desc at this phase, or nil (not handed). A Super source is read at the check (it is listed and told); at the first use it is
-- decoded only while the skin may turn Super (super_wanted)
local function hand_set(e, s, phase, choices, picks)
    local chosen_set = nil
    for set, v in pairs(choices) do
        if v == s.path then chosen_set = set end
    end
    if phase == "check" then
        if s.named then return s.set end
        return chosen_set or "auto"
    end
    local c = check_of(e, s)
    local told = (s.named and s.set) or chosen_set or (c and c.set ~= "none" and c.set) or nil
    if told == "super" and not super_wanted(e) then return nil end
    if told then
        -- one source serves a set once it is chosen or picked: the other candidates of that set are not handed
        local want = choices[told] or picks[told]
        if want and want ~= s.path then return nil end
        if s.named or chosen_set or picks[told] == s.path then return told end
        return "auto"
    end
    -- (a source that matched no model set is read whole only for the lives icon it may carry: its global index; a Super source only as above)
    if c and c.how == "none" and not (e.use_life_icon and c.score and (c.score.hud or 0) > 0) then return nil end
    return "auto"
end

-- THE DESC'S PICTURE FIELDS (API.md 2.1). phase "check": every source's first bytes (a PVMX's first 1 MiB, a picture's first 64 KiB, a PVM or PRS
-- whole: RS2.8); "preload" / "pictures": whole files of the sources that serve a set, and every candidate of a set not yet picked (RS2.3)
function P.DescFields(e, phase)
    local out = { pics = {}, missing = P.Missing(), pic_max = P.PicMax() }
    if type(e) ~= "table" or not e.custom then return out end
    -- (libsa1.h sa1_skin_file_desc.life_icon: a skin.ini's use_life_icon=true, or a Mod Loader skin's lives icon found by its global index)
    out.life_icon = e.use_life_icon and 1 or 0
    phase = phase == "check" and "check" or "preload"
    local ok, err = pcall(function()
        local s0 = st(e)
        if not (s0.pics and s0.pics.sources) then P.Scan(e) end
        local S = s0.pics
        local choices, picks = choices_of(e), s0.picks
        local total, gid = 0, 0
        S.pic_to_src = {}
        local reads = {}
        for _, s in ipairs(S.sources) do
            local set = not s.refused and hand_set(e, s, phase, choices, picks) or nil
            if set then
                if s.kind == "archive" then
                    local head = (phase == "check" and s.form == "pvmx") and P.CAPS.check_archive or nil
                    local data, size = P.ReadBytes(e, s.path, P.CAPS.archive_file, head)
                    if not data then
                        reads[#reads + 1] = format("%s %s", s.path, tostring(size))
                    elseif total + #data > P.CAPS.total then
                        reads[#reads + 1] = format("%s over the skin's %d bytes of pictures in one call: not read", s.path, P.CAPS.total)
                    else
                        total = total + #data
                        out.pics[#out.pics + 1] = { kind = "archive", set = set, number = 0, group = 0, name = s.path, data = data, file_size = size }
                        S.pic_to_src[s.path] = s.path
                        if phase ~= "check" then reads[#reads + 1] = format("%s read %d of %d bytes", s.path, #data, size) end
                    end
                else
                    gid = gid + 1
                    local gn, gb, gs = 0, 0, 0
                    for _, it in ipairs(s.items or {}) do
                        if it.rel then
                            local head = phase == "check" and P.CAPS.check_picture or nil
                            local data, size = P.ReadBytes(e, it.rel, P.CAPS.picture_file, head)
                            if not data then
                                it.read_why = tostring(size)
                                reads[#reads + 1] = format("%s %s", it.rel, tostring(size))
                            elseif total + #data > P.CAPS.total then
                                reads[#reads + 1] = format("%s over the skin's %d bytes of pictures in one call: not read", it.rel, P.CAPS.total)
                            else
                                it.read_why = nil
                                total = total + #data
                                out.pics[#out.pics + 1] = { kind = "picture", set = set, number = it.number, group = gid, gbix = it.gbix, name = it.rel,
                                                            data = data, file_size = size }
                                S.pic_to_src[it.rel] = s.path
                                gn, gb, gs = gn + 1, gb + #data, gs + size
                            end
                        end
                    end
                    if phase ~= "check" and gn > 0 then
                        reads[#reads + 1] = format("%s: %d pictures read, %d of %d bytes", s.path, gn, gb, gs)
                    end
                end
            end
        end
        -- self-check 2: "read N of M bytes" per source read whole (equal numbers: Garry's Mod's file.Open / Read gave every byte), and every failure
        local key = phase .. " " .. tostring(S.stamp) .. " " .. P.FormatChoices({ x = choices }) .. " " .. tostring(picks.base)
        if not s0.logged[key] then
            s0.logged[key] = true
            for _, r in ipairs(reads) do log("%s: %s", name_of(e), r) end
        end
        local sup_n = 0
        for _, x in ipairs(out.pics) do if x.set == "super" then sup_n = sup_n + 1 end end
        -- (super: whether this hand-over was made for a skin that may turn Super, true or false; nil at the check, which hands every source's first bytes)
        local sw = nil
        if phase ~= "check" then sw = super_wanted(e) and true or false end
        S.handed = { phase = phase, pics = #out.pics, bytes = total, super = sw, super_pics = sup_n }
    end)
    if not ok then
        log("%s: the pictures could not be handed over (G-SA1 error %s): every picture of it is drawn as %s", name_of(e), tostring(err),
            P.MISSING_TEXT[out.missing] or out.missing)
        out.pics = {}
    end
    return out
end

-- the plain words of how a source serves its set
local HOW_WORDS = {
    named = "named after the game's archive", chosen = "your choice on the Mods page", measure = "by its global indexes",
    colour = "of the candidates the nearest the game's own colours", candidate = "a candidate", none = "matched no set",
}

local function src_name_of(e, row)
    local S = st(e).pics
    local nm = row and row.name
    if nm and S and S.pic_to_src and S.pic_to_src[nm] then return S.pic_to_src[nm] end
    return nm
end

-- AFTER gsa1.SkinCheck (API.md 2.2): the sources' sets and candidates, the check's picture lines
function P.Checked(e, report)
    if type(e) ~= "table" or not e.custom then return end
    local s0 = st(e)
    if not s0.pics then P.Scan(e) end
    local S = s0.pics
    S.check = { by_path = {}, rows = {}, report = type(report) == "table" }
    if type(report) ~= "table" then bump() return end
    for _, row in ipairs(report.sources or {}) do
        local path = src_name_of(e, row)
        if path then
            local r = { set = row.set or "none", how = row.how or "none", entries = row.entries, score = row.score or {}, by_names = row.by_names,
                        colour = row.colour, fault = row.fault, path = path }
            S.check.by_path[path] = r
            S.check.rows[#S.check.rows + 1] = r
        end
    end
    S.check.more = tonumber(report.sources_more) or 0
    S.check.pictures = report.pictures
    local key = "check " .. tostring(S.stamp)
    if not s0.logged[key] then
        s0.logged[key] = true
        local nm = name_of(e)
        for _, r in ipairs(S.check.rows) do
            local sc = r.score or {}
            local verdict
            if r.fault and r.fault ~= "" and r.fault ~= "none" then
                verdict = "refused: " .. tostring(r.fault)
            elseif r.how == "none" or r.set == "none" then
                verdict = (sc.hud or 0) > 0 and "matched no model set; it carries the lives icon's global index" or "matched no set"
            else
                verdict = (r.how == "candidate" and "a candidate for " or "serves ") .. (P.SET_LABEL[r.set] or r.set)
                    .. (r.set == "super" and (super_module() and " (drawn while the skin is Super)" or " (not drawn: Super Sonic on custom skins needs the 1.0.0-beta2 module)") or "")
            end
            log("%s: %s, %s entries; global indexes shared with SONIC %d, SUPERSONIC %d, CON_REGULAR %d%s: %s", nm, r.path,
                tostring(r.entries or "?"), sc.base or 0, sc.super or 0, sc.hud or 0, r.by_names and " (by entry names)" or "", verdict)
        end
        if S.check.more > 0 then log("%s: %d more picture sources not listed", nm, S.check.more) end
        for _, set in ipairs(P.SETS) do
            local serving, cands = nil, {}
            for _, r in ipairs(S.check.rows) do
                if r.set == set then
                    if HOW_SERVES[r.how] then serving = r end
                    cands[#cands + 1] = r.path
                end
            end
            if serving then
                log("%s: %s from %s (%s)", nm, P.SET_LABEL[set], serving.path, HOW_WORDS[serving.how] or serving.how)
            elseif #cands > 1 then
                log("%s: %s: %d candidates (%s): the one nearest the game's own colours is taken at first use; the mod's own program chooses "
                    .. "between them in the Mod Loader: pick another on the Mods page", nm, P.SET_LABEL[set], #cands, table.concat(cands, ", "))
            elseif #cands == 1 then
                log("%s: %s from %s", nm, P.SET_LABEL[set], cands[1])
            elseif set == "base" then
                log("%s: %s: none in the folder", nm, P.SET_LABEL[set])
            end
        end
    end
    bump()
end

local STATUS_WORDS = {
    ["no source"] = "no pictures for the set", ["no entry"] = "no entry or line for it", refused = "refused", over = "over the skin's picture caps",
    budget = "over the call's decoding budget",
}

-- the reason a missing picture of (set, number) is missing, in words (the scan's index.txt reasons first)
local function missing_why(e, p)
    local S = st(e).pics
    for _, s in ipairs(S and S.sources or {}) do
        if s.kind == "group" and (s.set == p.set or s.set == "auto") then
            for _, it in ipairs(s.items or {}) do
                if it.number == p.number and (it.why or it.read_why) then return it.why or it.read_why end
            end
        end
    end
    local w = STATUS_WORDS[p.status] or tostring(p.status or "missing")
    if p.why_text and p.why_text ~= "" then w = w .. ": " .. p.why_text end
    if p.status == "no source" and S and not S.any_folder and #(S.sources or {}) == 0 then w = w .. " (no textures folder)" end
    return w
end

-- every drawn character's batch materials made again at its next frame (cl_render.lua GSA1.ResolveMaterials): after a drop their old materials name the old
-- render targets (your character, the followers; Character Select's circle asks T.Material every frame)
local function mats_dirty()
    local C = GSA1.Char
    if type(C) == "table" then C.matsDirty = true end
    local Fo = GSA1.Followers
    for _, F in ipairs(type(Fo) == "table" and type(Fo.list) == "table" and Fo.list or {}) do
        if type(F) == "table" then F.matsDirty = true end
    end
end
P.MatsDirty = mats_dirty

-- AFTER gsa1.SkinPreload or gsa1.SkinPictures (API.md 2.3): the picks, the loaded state, self-check line 3 (or the re-make line), and the archive's
-- render targets named after the new generation (GSA1.Tex.DropArchive: T10). The same archive and generation again (a wear's probe): nothing new
function P.Loaded(e, report, why, ms)
    if type(e) ~= "table" or not e.custom or type(report) ~= "table" then return end
    local s0 = st(e)
    if not s0.pics then P.Scan(e) end
    local S = s0.pics
    local nm = name_of(e)
    local archive, gen = tonumber(report.archive), tonumber(report.generation)
    if not why and s0.loaded and s0.loaded.archive == archive and s0.loaded.generation == gen then return end
    local picks = {}
    local cand_n, colours = {}, {}
    for _, row in ipairs(report.sources or {}) do
        local path = src_name_of(e, row)
        if path and row.set and row.set ~= "none" then
            cand_n[row.set] = (cand_n[row.set] or 0) + 1
            if row.colour then colours[#colours + 1] = { set = row.set, path = path, colour = row.colour, how = row.how } end
            if HOW_SERVES[row.how] then picks[row.set] = path end
        end
    end
    for set, p in pairs(picks) do s0.picks[set] = p end
    -- (the report's source rows also refresh what the check said of them: a re-make after a change of the files keeps the Mods page's choices)
    S.check = S.check or { by_path = {}, rows = {}, report = true }
    for _, row in ipairs(report.sources or {}) do
        local path = src_name_of(e, row)
        if path then
            local r = S.check.by_path[path]
            if not r then
                r = { path = path }
                S.check.by_path[path] = r
                S.check.rows[#S.check.rows + 1] = r
            end
            r.set, r.how, r.entries, r.score, r.colour, r.fault = row.set or "none", row.how or "none", row.entries, row.score or r.score or {}, row.colour, row.fault
        end
    end
    -- the pick by colour, with each candidate's distance (RS2.3)
    for _, set in ipairs(P.SETS) do
        if (cand_n[set] or 0) > 1 and s0.picks[set] then
            local others = {}
            local mine = nil
            for _, c in ipairs(colours) do
                if c.set == set then
                    if c.path == s0.picks[set] then mine = c.colour else others[#others + 1] = format("%.1f", c.colour) end
                end
            end
            local key = "pick " .. set .. " " .. s0.picks[set]
            if not s0.logged[key] then
                s0.logged[key] = true
                log("%s: %s from %s (of %d candidates the nearest the game's own colours%s; the mod's own program chooses between them in the "
                    .. "Mod Loader: pick another on the Mods page)", nm, P.SET_LABEL[set], s0.picks[set], cand_n[set],
                    mine and format(", %.1f against %s", mine, table.concat(others, ", ")) or "")
            end
        end
    end
    -- the pictures in detail: what libsa1 decoded for each set, the checkerboards on purpose. (Self-check line 3 itself is feat/cl_skinsfile.lua's
    -- F.PictureLine at first use, gsa1_100_skins.md RS.8's fix; r1b-fix-module, r1b-verify-module's fail 3: this line said "self-check: ..." as well, so
    -- the owner's log had two of them. It also comes after a re-make, where cl_skinsfile.lua writes none.)
    local per = {}
    local held, small, big, reduced, resampled, formats = 0, nil, nil, 0, 0, {}
    local missing = {}
    for _, p in ipairs(report.pictures or {}) do
        local set = p.set or "base"
        local t = per[set] or { found = 0, n = 0, numbers = {}, miss = {}, got = {} }
        per[set] = t
        t.n = t.n + 1
        t.numbers[#t.numbers + 1] = tostring(p.number)
        held = held + 1
        if p.status == "ok" and p.fill == "picture" then
            t.found = t.found + 1
            t.got[#t.got + 1] = tostring(p.number)
            local w, h = tonumber(p.w) or 0, tonumber(p.h) or 0
            if not small or w * h < small[1] * small[2] then small = { w, h } end
            if not big or w * h > big[1] * big[2] then big = { w, h } end
            if p.reduced then reduced = reduced + 1 end
            if p.resampled then resampled = resampled + 1 end
            if p.format and p.format ~= "" then formats[string.upper(p.format)] = (formats[string.upper(p.format)] or 0) + 1 end
        else
            t.miss[#t.miss + 1] = tostring(p.number)
            missing[#missing + 1] = p
        end
    end
    local words, fw = {}, {}
    for f, k in pairs(formats) do fw[#fw + 1] = k .. " " .. f end
    table.sort(fw)
    for _, set in ipairs(P.SETS) do
        local t = per[set]
        if t then
            local s = format("%s %d of %d found", P.SET_LABEL[set], t.found, t.n)
            if #t.miss == 0 then
                s = s .. format(" (numbers %s)", table.concat(t.numbers, ", "))
            elseif t.found == 0 then
                s = s .. format(" (numbers %s missing)", table.concat(t.miss, ", "))
            else
                s = s .. format(" (numbers %s found; %s missing)", table.concat(t.got, ", "), table.concat(t.miss, ", "))
            end
            words[#words + 1] = s
        end
    end
    -- (each missing position's fill as the report gives it, never the ConVar's word: with "sonic", a number Sonic's archive lacks is still a checkerboard,
    -- design H4; r1b-verify-module's fail 6)
    local fills = {}
    for _, p in ipairs(missing) do
        local k = tostring(p.fill or "unknown")
        fills[k] = (fills[k] or 0) + 1
    end
    local fill_w = {}
    for _, k in ipairs(P.FILL_ORDER) do
        if fills[k] then
            fill_w[#fill_w + 1] = format("%d drawn as %s", fills[k], k == "checker" and "magenta and black checkerboards on purpose" or P.MISSING_TEXT[k])
        end
    end
    local odd = {}
    for k, n in pairs(fills) do
        if not P.MISSING_TEXT[k] then odd[#odd + 1] = format("%d drawn as %s", n, k) end
    end
    table.sort(odd)
    for _, w in ipairs(odd) do fill_w[#fill_w + 1] = w end
    local line = format("%s: the pictures in detail: %s%s; archive %s, %d textures: %s%s", nm,
        #words > 0 and table.concat(words, ", ") or "none used",
        (small and format("; %s, %d x %d to %d x %d; %d made smaller, %d resampled", #fw > 0 and table.concat(fw, ", ") or "?", small[1], small[2],
            big[1], big[2], reduced, resampled)) or "",
        tostring(archive), held, #missing == 0 and "none missing" or format("%d missing (%s)", #missing, table.concat(fill_w, ", ")),
        (report.pics_ms and format("; decoded in %.1f ms", tonumber(report.pics_ms) or 0) or "") .. format("; painted into render targets of generation %s", tostring(gen)))
    if why then
        log("%s: pictures made again (%s): %d textures, generation %s, in %.1f ms (render targets left from earlier pictures this session: %d)", nm,
            tostring(why), held, tostring(gen), (ms or 0) * 1000, P.leftRTs or 0)
    end
    log("%s", line)
    for i, p in ipairs(missing) do
        if i > 32 then
            log("%s: and %d more missing pictures", nm, #missing - 32)
            break
        end
        log("%s: %s %s is missing (%s): %s", nm, P.SET_ONE[p.set or "base"] or "picture", tostring(p.number), missing_why(e, p),
            P.MISSING_TEXT[p.fill] or tostring(p.fill))
    end
    -- the HUD position (GSA1.Hud.LifeFilter) and the render targets of this generation
    S.hud_pos = nil
    for _, p in ipairs(report.pictures or {}) do
        if p.set == "hud" and p.status == "ok" then S.hud_pos = tonumber(p.position) end
    end
    S.load = { per = per, held = held, missing = #missing, archive = archive, generation = gen, fills = fills }
    s0.loaded = archive and { archive = archive, generation = gen, slot = tonumber(report.slot) } or nil
    e.pics_loaded, e.picks = s0.loaded, s0.picks
    if archive and GSA1.Tex and GSA1.Tex.DropArchive then
        P.leftRTs = (P.leftRTs or 0) + (tonumber(GSA1.Tex.DropArchive(archive, gen, key_of(e), nm)) or 0)
        mats_dirty()
    end
    bump()
end

-- AFTER gsa1.SkinRelease (or a lost slot): the archive is no longer this skin's
function P.Released(e)
    if type(e) ~= "table" then return end
    local s0 = P.state[key_of(e)]
    local L = s0 and s0.loaded
    if s0 then s0.loaded = nil end
    e.pics_loaded = nil
    if L and L.archive and GSA1.Tex and GSA1.Tex.DropArchive then
        P.leftRTs = (P.leftRTs or 0) + (tonumber(GSA1.Tex.DropArchive(L.archive, nil)) or 0)
        mats_dirty()
    end
    bump()
end

function P.Forget(e)
    if type(e) ~= "table" then return end
    P.Released(e)
    P.state[key_of(e)] = nil
    e.pics, e.picks = nil, nil
    bump()
end

-- RE-MAKE the pictures of a loaded skin in place (T10): gsa1.SkinPictures(K.DescOf(e, the picture fields)), no model file read (PURE_API.md: an
-- `extra` table never runs prepare); true | false, why
function P.Remake(e, why)
    if type(e) ~= "table" or not e.custom then return false, "not a custom skin" end
    local s0 = st(e)
    if not (s0.loaded or (type(e.loaded) == "table" and e.loaded.archive)) then return false, "not loaded: its next first use takes the pictures" end
    if not (gsa1 and gsa1.SkinPictures) then return false, "this module has no gsa1.SkinPictures" end
    local K = GSA1.Skins
    local f = P.DescFields(e, "pictures")
    local ok, d = pcall(function() return K and K.DescOf and K.DescOf(e, f) end)
    if not ok or type(d) ~= "table" then return false, "the skin's description could not be made (" .. tostring(d) .. ")" end
    d.files = nil
    local t0 = SysTime()
    local rok, res, rep = pcall(gsa1.SkinPictures, d)
    local dt = SysTime() - t0
    if not rok or res ~= true then
        local w = not rok and tostring(res) or tostring(type(rep) == "table" and rep.reason or rep or res)
        log("%s: the pictures could not be made again (%s): the last ones stay", name_of(e), w)
        return false, w
    end
    if type(rep) == "table" then
        e.report = e.report or rep
        if type(e.loaded) == "table" then e.loaded.generation = rep.generation end
        P.Loaded(e, rep, why or "a picture setting changed", dt)
    end
    return true
end

-- AT A RESCAN (API.md 2.5): true when the picture files changed; a loaded skin gets them at once
function P.Rescan(e)
    if type(e) ~= "table" or not e.custom then return false end
    local ok, sp = pcall(stamp_of, e)
    if not ok then return false end
    local s0 = st(e)
    if s0.pics and s0.pics.stamp == sp then return false end
    local had = s0.pics ~= nil
    local old_n = had and #(s0.pics.sources or {}) or 0
    P.Scan(e)
    if had and (s0.loaded or (type(e.loaded) == "table" and e.loaded.archive)) then
        s0.picks = {}
        P.Remake(e, format("the picture files changed: %d sources before, %d now", old_n, #s0.pics.sources))
    end
    return had
end

-- every custom skin of the registry
local function customs()
    local out = {}
    local K = GSA1.Skins
    for _, id in ipairs(K and K.ORDER or {}) do
        local e = K.SKINS[id]
        if type(e) == "table" and e.custom then out[#out + 1] = e end
    end
    return out
end
local function entry_of_identity(id)
    for _, e in ipairs(customs()) do
        if e.identity == id or ("id:" .. tostring(e.id)) == id then return e end
    end
    return nil
end

-- every loaded custom skin's pictures made again (a ConVar of rows 6-8 changed)
local function remake_all(why)
    for _, e in ipairs(customs()) do
        local s0 = P.state[key_of(e)]
        if s0 and s0.loaded then P.Remake(e, why) end
    end
    bump()
end
if cvars and cvars.AddChangeCallback then
    cvars.AddChangeCallback("gsa1_skins_missing", function() remake_all("a missing picture is now drawn as " .. (P.MISSING_TEXT[P.Missing()] or "?")) end,
        "gsa1_skinpics")
    cvars.AddChangeCallback("gsa1_skins_pic_max", function() remake_all("the largest picture is now " .. P.PicMax() .. " a side") end, "gsa1_skinpics")
    -- 1.0.0-beta2 (beta 1c's part): a loaded skin whose Super Sonic pictures were handed, or not, and now the other way ("Custom skins can turn Super Sonic", the Super
    -- transformation): its pictures made again, so its Super form is painted with its own Super set
    local function super_changed(why)
        for _, e in ipairs(customs()) do
            local s0 = P.state[key_of(e)]
            local h = s0 and s0.pics and s0.pics.handed
            if s0 and s0.loaded and h and h.super ~= nil and h.super ~= super_wanted(e) then P.Remake(e, why) end
        end
        bump()
    end
    P.SuperChanged = super_changed
    cvars.AddChangeCallback("gsa1_skins_super", function() super_changed("Custom skins can turn Super Sonic changed") end, "gsa1_skinpics")
    cvars.AddChangeCallback("gsa1_super_transform", function() super_changed("the Super transformation changed") end, "gsa1_skinpics")
end

-- THE MODULE'S CALLS, OBSERVED (each answer passed on unchanged): every gsa1.SkinCheck / SkinPreload / SkinRelease of a custom skin reaches Checked /
-- Loaded / Released here, whoever made the call (feat/cl_skinsfile.lua's check pass, first use and rescans)
P.wrapped = P.wrapped or setmetatable({}, { __mode = "k" })
local function pack(...) return { n = select("#", ...), ... } end
local function observe(name, after)
    local orig = gsa1 and gsa1[name]
    if type(orig) ~= "function" or P.wrapped[orig] then return end
    local w = function(...)
        local r = pack(orig(...))
        local ok, err = pcall(after, r, ...)
        if not ok then log("the pictures' bookkeeping after gsa1.%s failed (G-SA1 error %s); the call itself is unchanged", name, tostring(err)) end
        return unpack(r, 1, r.n)
    end
    P.wrapped[w] = true
    gsa1[name] = w
end
function P.Attach()
    if not (gsa1 and gsa1.FEATURES and gsa1.FEATURES.skin_file) or P.attached == gsa1 then return end
    P.attached = gsa1
    observe("SkinCheck", function(r, desc)
        local e = type(desc) == "table" and entry_of_identity(desc.id)
        if e then P.Checked(e, type(r[2]) == "table" and r[2] or nil) end
    end)
    -- (1.0.0-beta1b2: the check on the module's own thread, feature skin_async: its answer reaches Checked when a poll gives it; a thread that could not
    -- check answers async = "failed" and the caller asks gsa1.SkinCheck, which is observed above)
    P.jobs = P.jobs or {}
    observe("SkinCheckStart", function(r, desc)
        local e = type(desc) == "table" and entry_of_identity(desc.id)
        if e and type(r[1]) == "number" then P.jobs[r[1]] = e end
    end)
    observe("SkinCheckPoll", function(r, job)
        local e = P.jobs[job]
        if r[1] == nil then
            if r[2] ~= "busy" then P.jobs[job] = nil end
            return
        end
        P.jobs[job] = nil
        if e and not (r[1] == false and type(r[2]) == "table" and r[2].async == "failed") then P.Checked(e, type(r[2]) == "table" and r[2] or nil) end
    end)
    observe("SkinCheckDrop", function(r, job) P.jobs[job] = nil end)
    observe("SkinPreload", function(r, desc)
        local e = type(desc) == "table" and entry_of_identity(desc.id)
        if e and r[1] == true and type(r[2]) == "table" then P.Loaded(e, r[2]) end
    end)
    observe("SkinRelease", function(r, id)
        local e = entry_of_identity(id)
        if r[1] == true and e then
            P.Released(e)
        elseif r[1] == true and type(id) == "string" and P.state[id] then
            P.Released({ identity = id })
        end
    end)
end

-- THE MODS PAGE'S DATA (API.md 3) ------------------------------------------------------------------------------------------------------------------
function P.Rows()
    return {
        { convar = "gsa1_skins_missing", control = "combo", label = "A missing picture of a custom skin is drawn as",
          choices = { { value = "0", text = "A magenta and black checkerboard (shows which pictures are missing)" }, { value = "1", text = "White" },
                      { value = "2", text = "Sonic's own Dreamcast picture of that number" } },
          help = "0 A magenta and black checkerboard, so you can see exactly which pictures are missing (the log names their numbers). 1 White. 2 Sonic's "
              .. "own Dreamcast picture of that number (coloured, but usually painted in the wrong places). At once." },
        { convar = "gsa1_skins_pic_max", control = "combo", label = "Largest picture of a custom skin",
          choices = { { value = "1024", text = "1024 pixels a side" }, { value = "512", text = "512 pixels a side" }, { value = "256", text = "256 pixels a side" } },
          help = "Pictures bigger than this are made smaller when the skin loads: 1024, 512 or 256 pixels a side. Smaller is quicker to load and uses less "
              .. "memory; a big picture on a small figure can shimmer. At once." },
    }
end

local SET_HELP = "This mod has more than one set of pictures for this. In the Mod Loader its own program chooses between them from its settings; G-SA1 "
    .. "never runs that program, so \"automatic\" takes the set whose pictures are nearest the game's own (and Super Sonic's set in the same style), and "
    .. "you can choose another here. The change shows at once."

function P.Sets(e)
    local rows = {}
    if type(e) ~= "table" or not e.custom then return rows end
    local s0 = st(e)
    if not s0.pics then
        local ok = pcall(P.Scan, e)
        if not ok then return rows end
    end
    local S = s0.pics
    local choices, picks = choices_of(e), s0.picks
    -- the owner's choices from the last session (self-check 9's second half), once
    if not s0.logged.choices then
        s0.logged.choices = true
        for _, set in ipairs(P.SETS) do
            if choices[set] then log("self-check: %s picture choices from your last session: %s \"%s\"", name_of(e), P.SET_LABEL[set], choices[set]) end
        end
    end
    local per = S.load and S.load.per or {}
    for _, set in ipairs(P.SETS) do
        local cands, how = {}, nil
        for _, s in ipairs(S.sources) do
            local c = check_of(e, s)
            if (s.named and s.set == set) or (c and c.set == set) then
                cands[#cands + 1] = s.path
                if c and HOW_SERVES[c.how] then how = HOW_WORDS[c.how] end
                if s.named then how = HOW_WORDS.named end
            end
        end
        local t = per[set]
        if #cands > 0 or t then
            local row = { set = set, label = P.SET_LABEL[set], value = choices[set] or "", choices = {}, shown = picks[set], found = t and t.found or 0,
                          needed = t and t.n or 0, help = SET_HELP }
            if choices[set] then how = HOW_WORDS.chosen end
            row.how = how or (#cands > 1 and "the nearest the game's own colours, taken at first use") or (#cands == 0 and "none in the folder") or "the only one"
            if set ~= "hud" and #cands > 1 then
                row.choices[1] = { value = "", text = "automatic: the set nearest the game's own pictures" }
                for _, p in ipairs(cands) do row.choices[#row.choices + 1] = { value = p, text = p } end
            elseif set ~= "hud" and #cands == 1 then
                row.choices[1] = { value = "", text = cands[1] }
            end
            if set == "super" and not super_module() then row.greyed = P.SUPER_GREYED end      -- (1.0.0-beta2: no longer greyed with the module's skin_file 2)
            rows[#rows + 1] = row
        end
    end
    return rows
end

function P.Choose(e, set, value)
    if type(e) ~= "table" or not e.custom then return false, "not a custom skin" end
    if set ~= "base" and set ~= "super" and set ~= "hud" then return false, "no such picture set" end
    if set == "hud" then return false, "the lives icon is found by the skin's files" end
    if set == "super" and not super_module() then return false, P.SUPER_GREYED end
    value = value or ""
    if value ~= "" then
        local okv = false
        for _, row in ipairs(P.Sets(e)) do
            if row.set == set then
                for _, c in ipairs(row.choices) do
                    if c.value == value then okv = true end
                end
            end
        end
        if not okv then return false, "not one of this skin's picture sets" end
    end
    local all = P.Choices(cv_picsets:GetString())
    local id = tostring(e.id)
    all[id] = all[id] or {}
    if (all[id][set] or "") == value then return true end
    all[id][set] = value ~= "" and value or nil
    cv_picsets:SetString(P.FormatChoices(all))
    local s0 = st(e)
    s0.picks[set] = nil
    log("%s: %s: %s", name_of(e), P.SET_LABEL[set], value ~= "" and ("your choice " .. value) or "automatic again")
    if s0.loaded or (type(e.loaded) == "table" and e.loaded.archive) then P.Remake(e, "your choice of " .. P.SET_LABEL[set]) end
    bump()
    return true
end

-- how the missing pictures are drawn: the last load's report (each position's own fill), or before a load the ConVar's word (what the load will ask)
local function fill_text(L)
    local w = {}
    for _, k in ipairs(P.FILL_ORDER) do
        if L and L.fills and L.fills[k] then w[#w + 1] = P.MISSING_TEXT[k] end
    end
    if #w > 0 then return table.concat(w, " or ") end
    return P.MISSING_TEXT[P.Missing()] or "?"
end

function P.Line(e)
    if type(e) ~= "table" or not e.custom then return "" end
    local S = st(e).pics
    if not S then return "pictures: checking" end
    if not S.any_folder and #(S.sources or {}) == 0 then
        local L = S.load
        if L then return format("pictures: 0 of %d found: drawn as %s (no textures folder)", L.held or 0, fill_text(L)) end
        return "pictures: no textures folder (each picture drawn as " .. (P.MISSING_TEXT[P.Missing()] or "?") .. ")"
    end
    local w = {}
    local per = S.load and S.load.per or {}
    for _, row in ipairs(P.Sets(e)) do
        local t = per[row.set]
        local n = #row.choices > 1 and (#row.choices - 1) or #row.choices
        local s = row.label
        if t then s = s .. format(" %d of %d", t.found, t.n) end
        if n > 1 then s = s .. format(" (1 of %d sets%s)", n, row.greyed and ", greyed: it needs the 1.0.0-beta2 module" or "")
        elseif row.greyed then s = s .. " (greyed: it needs the 1.0.0-beta2 module)" end
        w[#w + 1] = s
    end
    if #w == 0 then return "pictures: none found" end
    return "pictures: " .. table.concat(w, ", ")
end

function P.HudPosition(e)
    local S = type(e) == "table" and st(e).pics
    return S and S.hud_pos or nil
end

-- the Mods page's rows (feat/cl_modspage.lua, r1b-gsa1's API: orders 200-299 are this file's)
local MP = GSA1.ModsPage
if MP and MP.AddGlobalRows and MP.AddSkinRows then
    MP.AddGlobalRows(200, "pictures", function(panel)
        for _, row in ipairs(P.Rows()) do
            local ch = {}
            for _, c in ipairs(row.choices) do ch[#ch + 1] = { c.value, c.text } end
            MP.Combo(panel, row.label, row.convar, ch)
            if panel.ControlHelp then panel:ControlHelp(row.help) end
        end
        if panel.Help then panel:Help(P.HELP) end
    end)
    MP.AddSkinRows(200, "pictures", function(panel, e)
        for _, row in ipairs(P.Sets(e)) do
            if row.greyed then
                MP.Greyed(panel, format("%s: %s", row.label, row.greyed))
            elseif #row.choices > 1 then
                local combo = panel:ComboBox(row.label)
                if combo then
                    for _, c in ipairs(row.choices) do combo:AddChoice(c.text, c.value, c.value == row.value) end
                    combo.OnSelect = function(_, _, _, value)
                        local ok, why = P.Choose(e, row.set, value)
                        if not ok then log("%s: %s: not taken (%s)", name_of(e), row.label, tostring(why)) end
                    end
                    combo.gsa1ConVar = "gsa1_skins_picsets"
                    if panel.ControlHelp then panel:ControlHelp(row.help) end
                end
            elseif row.set ~= "hud" or row.found > 0 then
                MP.Greyed(panel, format("%s: %s (%s)", row.label, row.shown or (row.choices[1] and row.choices[1].text) or "none", row.how))
            end
        end
        if MP.Live then MP.Live(panel, function() return P.Line(e) end) end
    end)
end

-- THE WATCH OF A LOADED SKIN'S PICTURE FILES (T10; r1b-fix-module, r1b-verify-module's fail 2: the first version looked every 2 s for the whole session,
-- the Mods page shown or not, all of it in one frame). Never a timed look during play. A look (stamp_of: names, sizes and times; no file opened) is made
-- of each loaded custom skin
--   * after each read of the skins folder (feat/cl_skinsfile.lua F.Scan, counted in F.stats.scans: at load, when the Mods page's own look saw a change,
--     when Character Select's quick look saw one, the page's "look again"), and
--   * while the Mods page is shown (GSA1.ModsPage.Shown of its host), at most every P.POLL s; never while it is hidden (answer 40's rule).
-- One skin at a time, spread over frames (at most about P.LOOK_BUDGET_MS of work a frame). A change re-makes the pictures only when the next look, P.POLL s
-- later, finds the same files (a file still being copied makes no re-make: each re-make leaves render targets in video memory until Garry's Mod
-- restarts); a change still moving after P.SETTLE_LOOKS looks is taken as it is. UNVERIFIED IN THE GAME: the cost of file.Find / Size / Time on the
-- owner's disk (the console extra gsa1_skins_pics prints the looks so far and the longest slice of one in a frame).
P.LOOK_BUDGET_MS = 1.0
P.SETTLE_LOOKS = 5
P.watch = P.watch or { queue = {}, queued = {}, stats = { looks = 0, waits = 0, remakes = 0, frames = 0, worst_ms = 0 } }

-- whether the Mods page is shown now (r1b-gsa1's GSA1.ModsPage.Shown of the page's host panel)
local function page_shown()
    local MP = GSA1.ModsPage
    local host = MP and MP.host
    if not (host and MP.Shown) then return false end
    if IsValid and not IsValid(host) then return false end
    local ok, shown = pcall(MP.Shown, host)
    return ok and shown == true
end
P.PageShown = page_shown

local function watch_queue(e, why)
    local W = P.watch
    local k = key_of(e)
    if W.queued[k] then return end
    W.queued[k] = true
    W.queue[#W.queue + 1] = { key = k, why = why }
end

-- a look's end: true when the pictures were made again
local function look_done(e, sp, now)
    local W = P.watch
    W.stats.looks = W.stats.looks + 1
    local s0 = P.state[key_of(e)]
    if not (s0 and s0.loaded and s0.pics) then return false end
    if sp == s0.pics.stamp then
        s0.seen, s0.seen_n, s0.confirm_at = nil, nil, nil
        return false
    end
    if s0.seen ~= sp and (s0.seen_n or 0) < P.SETTLE_LOOKS then
        -- (changed, or still changing: looked at once more P.POLL s later)
        s0.seen, s0.seen_n, s0.confirm_at = sp, (s0.seen_n or 0) + 1, now + P.POLL
        W.stats.waits = W.stats.waits + 1
        return false
    end
    s0.seen, s0.seen_n, s0.confirm_at = nil, nil, nil
    W.stats.remakes = W.stats.remakes + 1
    local ok, r = pcall(P.Rescan, e)
    return ok and r == true
end

-- the watch's step (the Think hook's; `slice_only`: only the next slice of a look under way)
function P.Watch(now, slice_only)
    local W = P.watch
    now = now or RealTime()
    if not slice_only then
        local F = GSA1.SkinsFile
        local scans = F and F.stats and F.stats.scans or nil
        local after_scan = scans ~= W.scans
        W.scans = scans
        local page_due = false
        if page_shown() then
            page_due = now >= (W.page_next or 0)
            if page_due then W.page_next = now + P.POLL end
        end
        for _, e in ipairs(customs()) do
            local s0 = P.state[key_of(e)]
            if s0 and s0.loaded and s0.pics then
                if after_scan or page_due then
                    watch_queue(e, after_scan and "a read of the skins folder" or "the Mods page shown")
                elseif s0.confirm_at and now >= s0.confirm_at then
                    s0.confirm_at = nil
                    watch_queue(e, "a change seen, looked at again")
                end
            end
        end
    end
    if not W.co then
        if slice_only then return end
        local item = table.remove(W.queue, 1)
        if not item then return end
        W.queued[item.key] = nil
        local e = entry_of_identity(item.key)
        if not e then return end
        W.co, W.key = coroutine.create(function()
            return stamp_of(e, function()
                if (SysTime() - W.slice) * 1000 >= P.LOOK_BUDGET_MS then coroutine.yield() end
            end)
        end), item.key
    end
    W.slice = SysTime()
    local ok, sp = coroutine.resume(W.co)
    local ms = (SysTime() - W.slice) * 1000
    W.stats.frames = W.stats.frames + 1
    if ms > W.stats.worst_ms then W.stats.worst_ms = ms end
    if ok and coroutine.status(W.co) ~= "dead" then return end
    local key = W.key
    W.co, W.key = nil, nil
    local e = entry_of_identity(key)
    if not e then return end
    if not ok then
        log("%s: the look at its picture files failed (G-SA1 error %s)", name_of(e), tostring(sp))
        return
    end
    look_done(e, sp, now)
end

-- SELF-CHECK 1 (T11): the decoders of the installed module on G-SA1's own samples, once the module is loaded; the module's calls observed; the watch
hook.Add("Think", "gsa1_skinpics", function()
    local now = RealTime()
    if P.watch.co then pcall(P.Watch, now, true) end
    if P.think_next and now < P.think_next then return end
    P.think_next = now + 0.25
    if not (GSA1.mod and gsa1) then return end
    P.Attach()
    -- (1.0.0-beta1b2: not in a frame the custom skins' load works in, feat/cl_skinsfile.lua's job: the two together would pass a frame's budget)
    local SF = GSA1.SkinsFile
    if not P.selftest and not (SF and SF.job) then
        if not gsa1.SkinPicSelfTest then
            P.selftest = "absent"
            log("self-check: picture readers: this module has no gsa1.SkinPicSelfTest (custom skins' pictures need the 1.0.0-beta1b module)")
        else
            local ok, a, b = pcall(gsa1.SkinPicSelfTest)
            P.selftest = ok and a and "ok" or "failed"
            log("self-check: picture readers on G-SA1's own samples: %s (libsa1 %s)", tostring(ok and b or a), tostring(gsa1.LIBSA1_VERSION))
        end
    end
    if not P.watch.co then
        local ok, err = pcall(P.Watch, now)
        if not ok then
            P.watch.co, P.watch.key = nil, nil
            log("the watch of the custom skins' picture files failed (G-SA1 error %s)", tostring(err))
        end
    end
end)

-- the console extra (row 19's list has the same words): gsa1_skins_pics [name]. The console only, never the session log (RS2.10)
local function console(fmt, ...)
    local text = format(fmt, ...)
    if MsgC and Color then MsgC(Color(80, 160, 255), "[G-SA1] ", Color(255, 255, 255), text, "\n") else print("[G-SA1] " .. text) end
end
concommand.Add("gsa1_skins_pics", function(ply, cmd, args)
    local want = args and args[1] and lower(args[1]) or nil
    local n = 0
    for _, e in ipairs(customs()) do
        if not want or lower(tostring(e.id)) == want then
            n = n + 1
            local s0 = st(e)
            if not s0.pics then pcall(P.Scan, e) end
            local S = s0.pics or { sources = {}, notread = {} }
            console("%s (%s): %s", name_of(e), tostring(e.id), P.Line(e))
            for _, s in ipairs(S.sources or {}) do
                local c = check_of(e, s)
                console("  %s %s: %s%s%s", s.kind, s.path, s.named and ("named " .. s.set) or "by measure",
                    c and format("; the check: %s, %s", tostring(c.set), tostring(c.how)) or "", s.refused and ("; refused: " .. s.refused) or "")
            end
            for _, nr in ipairs(S.notread or {}) do console("  not read: %s (%s)", nr.path, nr.why) end
            for set, p in pairs(s0.picks or {}) do console("  in use for %s: %s", P.SET_LABEL[set] or set, p) end
            if s0.loaded then console("  archive %d, generation %s", s0.loaded.archive, tostring(s0.loaded.generation)) end
        end
    end
    if n == 0 then console("no custom skin%s", want and (" named " .. want) or "") end
    local ws = P.watch.stats
    console("the watch of loaded skins' picture files: %d looks, %d changes looked at again, %d re-makes; the longest slice of a look %.2f ms in one frame "
        .. "(%d frames); the Mods page shown now: %s", ws.looks, ws.waits, ws.remakes, ws.worst_ms, ws.frames, tostring(page_shown()))
end, nil, "G-SA1: the pictures of every custom skin (or of one, by its console name): sources, sets, what is in use")
