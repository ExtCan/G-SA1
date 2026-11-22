-- G-SA1 1.0.0-beta1b: Sonic Adventure DX Mod Loader mods as skins, THE CLIENT'S BRANCH (lane r1b-modloader; sadc docs/research/gsa1_100_skins.md 3.13 with Review 2's RS2.9, RS2.10,
-- RS2.13, RS2.15; the lane's detail plan100s2/modloader 3, 7, 8, 11, 12; the owner's request, rounds plan 14.1bq: "Our system should have native support for modloader skins"; answers 40, 41).
-- feat/cl_skinsfile.lua's seam (its F.ReadFolder, inside the folder's own pcall: RS2.13) asks GSA1.SkinsMod.Claims(names, e), then GSA1.SkinsMod.Read(folder, names, e), which fills the entry
-- (sadc build/research/r100/r1b-gsa1/PURE_API.md): from_mod (the skin.ini keys a mod.ini gives: its Name, the plate "BY <Author>", use_life_icon, upgrade_model_compatibility auto), models (exactly
-- the model files of its data INI's [Files], as the Mod Loader loads them), items (the data INI's items, each label a place in the text: RS2.5), never (the DLLFile path: I.Open refuses it),
-- hash_extra (mod.ini and the data INI, so a changed mod is a new skin), pic_dirs (the include folders, for feat/cl_skinpics.lua), modloader = true, and mod (this file's own record).
-- What it never does: open, run, hash or read the mod's program (its DLL: name and file.Size only; every read goes through I.Read / I.Open, which refuse every .dll and .exe and the DLLFile path:
-- RS2.15); write any file (answer 36: there is no file.Write here); log a mod.ini value, a setting's name or words, a label or a pack entry's name (RS2.10: the log names a skin by its folder and
-- counts bytes; a mod's own words reach only the Mods page); guess what the mod's program would choose (its settings other than IncludeDir<N> are shown greyed as the program's).
-- The rows: Q menu > Options > G-SA1 > Mods (feat/cl_modspage.lua, order 300): "Read Sonic Adventure DX Mod Loader mods as skins" (gsa1_skins_modloader), "Check Mod Loader mods' files against
-- their mod.manifest" (gsa1_skins_manifest), and in each Mod Loader skin's block its program line, its settings (IncludeDir<N> as working combos kept in gsa1_skins_modsettings, the rest greyed with
-- the reason), its data INI, its items and its manifest (live lines). The manifest's SHA-256 of a model file is taken where the check pass reads it: this file passes feat/cl_skinsfile.lua's
-- F.ReadModels through (its result unchanged) to see those bytes, so no file is read twice.
GSA1 = GSA1 or {}
local R, I, K = GSA1.SkinsModRead, GSA1.SkinsIni, GSA1.Skins
if not (R and I and K) then error("gsa1/feat/sh_skinsmod.lua, sh_skinsini.lua and sh_skins.lua did not load: the Mod Loader reader needs them") end
local B = GSA1.SkinsMod or {}
GSA1.SkinsMod = B
B.R = R
local P = GSA1.ModsPage
local sformat, slower = string.format, string.lower

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("skins", fmt, ...) end
end
B.said = B.said or {}
local function once(key, fmt, ...)
    if B.said[key] then return end
    B.said[key] = true
    log(fmt, ...)
end

-- THE SETTINGS (gsa1_100_skins.md 4's rows 2 and 17; SK22's include-folder choices) ----------------------------------------------------------------------------------------------------------------------
B.cv = B.cv or {}
local cv = B.cv
cv.modloader = cv.modloader or GSA1.ConVar("gsa1_skins_modloader", 1, "G-SA1: read Sonic Adventure DX Mod Loader mods as skins (a mod folder as downloaded; its program is never run); 0: only "
    .. "folders with a skin.ini are skins", 0, 1)
cv.manifest = cv.manifest or GSA1.ConVar("gsa1_skins_manifest", 1, "G-SA1: check Mod Loader mods' files against their mod.manifest (size and SHA-256; a difference is only reported)", 0, 1)
cv.modsettings = cv.modsettings or GSA1.ConVar("gsa1_skins_modsettings", "", "G-SA1: your choice of the Mod Loader mods' include folders (the Mods page): <console name>/IncludeDir<N>=<folder>;...")

-- small helpers --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- (1.0.0-beta1b2: inside the custom skins' load, feat/cl_skinsfile.lua's job, each file asked gives the frame back once its budget is spent: F.Yield)
local function yield()
    local SF = GSA1.SkinsFile
    if SF and SF.Yield then SF.Yield() end
end
local function list(dir)
    if not (file and file.Find) then return {}, {} end
    local ok, f, d = pcall(file.Find, dir .. "/*", "DATA")
    yield()
    if not ok then return {}, {} end
    return f or {}, d or {}
end
local function find_ci(names, want)
    want = slower(want)
    for _, n in ipairs(names or {}) do
        if slower(n) == want then return n end
    end
    return nil
end
local function fsize(path)
    local ok, s = pcall(file.Size, path, "DATA")
    yield()
    return ok and tonumber(s) or -1
end
local function isdir(path)
    if file.IsDir then
        local ok, r = pcall(file.IsDir, path, "DATA")
        yield()
        if ok and r ~= nil then return r == true end
    end
    local f, d = list(path)
    return #f + #d > 0
end
-- util.SHA256 where Garry's Mod has it (UNVERIFIED until self-check line 1 says so), else nil
local function sha(data)
    if util and util.SHA256 then
        local ok, h = pcall(util.SHA256, data)
        if ok and type(h) == "string" and #h == 64 then return slower(h) end
    end
    return nil
end
B.Sha = sha
local function where_of(e) return tostring(e.char_folder) .. "/" .. tostring(e.folder_name) end
B.Where = where_of

-- gsa1_skins_modsettings: <id>/IncludeDir<N>=<folder>;... (% ; = written as %XX)
local function pct(s) return (string.gsub(s, "[%%;=]", function(c) return sformat("%%%02X", string.byte(c)) end)) end
local function unpct(s) return (string.gsub(s, "%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
function B.ParseSettings(text)
    local out = {}
    for entry in string.gmatch(tostring(text or ""), "[^;]+") do
        local id, n, v = string.match(entry, "^([a-z][a-z0-9_]*)/IncludeDir(%d+)=(.*)$")
        n = tonumber(n)
        if id and n and n < R.CAPS.modini.includes then
            out[id] = out[id] or {}
            out[id][n] = unpct(v)
        end
    end
    return out
end
function B.FormatSettings(t)
    local ids, parts = {}, {}
    for id in pairs(t) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local ns = {}
        for n in pairs(t[id]) do ns[#ns + 1] = n end
        table.sort(ns)
        for _, n in ipairs(ns) do parts[#parts + 1] = id .. "/IncludeDir" .. n .. "=" .. pct(tostring(t[id][n])) end
    end
    return table.concat(parts, ";")
end

-- the model files of a folder by kind (at most I.CAPS.model_levels deep, I.CAPS.folder_entries a folder), and whether it has pictures (a textures or system folder)
function B.CountModels(folder)
    local C = I.CAPS
    local c = { sa1 = 0, sa2 = 0, sa2b = 0, pictures = false }
    local function walk(rel, depth)
        local dir = rel == "" and folder or (folder .. "/" .. rel)
        local files, dirs = list(dir)
        for i, n in ipairs(files) do
            if i > C.folder_entries then break end
            local l = slower(n)
            if string.match(l, "%.sa1mdl$") then c.sa1 = c.sa1 + 1
            elseif string.match(l, "%.sa2bmdl$") then c.sa2b = c.sa2b + 1
            elseif string.match(l, "%.sa2mdl$") then c.sa2 = c.sa2 + 1 end
        end
        if depth < C.model_levels then
            for i, d in ipairs(dirs) do
                if i > C.folder_entries then break end
                if depth == 0 and (slower(d) == "textures" or slower(d) == "system") then c.pictures = true end
                walk(rel == "" and d or (rel .. "/" .. d), depth + 1)
            end
        end
    end
    walk("", 0)
    return c
end

-- THE MANIFEST'S CHECK OF ONE FILE G-SA1 READ ANYWAY (3.13.7: a check that only reports; never an extra read): the words for the log, and the count in mod.manifest_state.
-- hex (fix-gsa1): the file's SHA-256 as the module's check thread made it (gsa1.SkinCheckPoll's third answer), used in place of util.SHA256
function B.ShaCheck(e, rel, data, hex)
    local mod = e.mod
    local ms = mod and mod.manifest_state
    if not ms then return nil end
    if ms.sha[rel] then return ms.sha[rel] end
    local words
    if not cv.manifest:GetBool() then
        words, ms.off = "not compared (Q menu > Options > G-SA1 > Mods: the mod.manifest check is off)", true
    else
        local line = R.ManifestFind(ms.man, rel)
        if not line then
            words = "is not listed in the mod's mod.manifest"
            ms.unlisted = ms.unlisted + 1
        elseif line.size ~= #data then
            words = sformat("differs from the mod's mod.manifest (size %d, listed %d): changed after download; used as it is", #data, line.size)
            ms.sha_differ = ms.sha_differ + 1
        else
            local h = (type(hex) == "string" and #hex == 64) and slower(hex) or sha(data)
            if not h then
                words = "equals the mod's mod.manifest by size (Garry's Mod has no util.SHA256 here: size only)"
                ms.size_only = ms.size_only + 1
            elseif h == R.ManifestSha(ms.man, line) then
                words = "equals the mod's mod.manifest: yes"
                ms.sha_equal = ms.sha_equal + 1
            else
                words = "differs from the mod's mod.manifest (SHA-256): changed after download; used as it is"
                ms.sha_differ = ms.sha_differ + 1
            end
        end
    end
    ms.sha[rel] = words
    ms.read = ms.read + 1
    return words
end

-- THE INCLUDE FOLDERS (3.13.7): the owner's choice here (gsa1_skins_modsettings) over config.ini's value over mod.ini's IncludeDir<N>, then the schema's default; only N below IncludeDirCount, as
-- the Loader; each must be a folder inside the mod (I.Path) -> { [n] = { value, from, rel, why } }, the relative folders that exist (for feat/cl_skinpics.lua's e.pic_dirs)
function B.Includes(e)
    local mod = e.mod or {}
    local mi, cfg, sc = mod.mi or { includes = {}, include_count = 0 }, mod.config or { includes = {}, values = {} }, mod.schema
    local inc = {}
    for i, p in ipairs(sc and sc.props or {}) do
        local n = R.IncludeNumber(p.name)
        if n and p.default and p.default ~= "" then inc[n] = { value = p.default, from = "the schema's default", prop = i } end
    end
    for n, v in pairs(mi.includes or {}) do inc[n] = { value = v, from = "mod.ini" } end
    for n, v in pairs(cfg.includes or {}) do inc[n] = { value = v, from = "config.ini (your choice in the Mod Manager)" } end
    local mine = B.ParseSettings(cv.modsettings:GetString())[tostring(e.id)] or {}
    for n, v in pairs(mine) do inc[n] = { value = v, from = "your choice here" } end
    local dirs = {}
    local count = math.min(tonumber(mi.include_count) or 0, R.CAPS.modini.includes)
    for n, x in pairs(inc) do
        if n >= count then
            x.why = sformat("the mod's mod.ini has IncludeDirCount %d: the Mod Loader does not use IncludeDir%d", tonumber(mi.include_count) or 0, n)
        elseif x.value == "" then
            x.why = "empty: none"
        else
            local rel, pw = I.Path(x.value, { token = false })
            if not rel then
                x.why = "not a folder inside the mod (" .. tostring(pw) .. ")"
            elseif not isdir(e.folder .. "/" .. rel) then
                x.why = "not in the mod's folder"
            else
                x.rel = rel
            end
        end
    end
    for n = 0, count - 1 do
        if inc[n] and inc[n].rel then dirs[#dirs + 1] = inc[n].rel end
    end
    return inc, dirs
end

-- THE SEAM (PURE_API.md): a folder with a mod.ini (any case) is the Mod Loader branch's while gsa1_skins_modloader is 1 -----------------------------------------------------------------------------------
function B.Claims(names, e)
    local mod = find_ci(type(names) == "table" and names.files or nil, "mod.ini")
    if not mod then return false end
    if not cv.modloader:GetBool() then
        if type(e) == "table" and e.has_ini then
            once("off|" .. tostring(e.folder), "%s: a mod.ini beside its skin.ini: Mod Loader mods are off (Q menu > Options > G-SA1 > Mods): read as a skin.ini skin", where_of(e))
        end
        return false
    end
    return true
end

local SA2_PROGRAMS = { ["sonic2app.exe"] = true }
local FILE_TYPE_WORDS = { "basicdxmodel", "basicmodel", "model", "chunkmodel", "animation", "landtable" }

-- read a small text file of the mod through I.Read: bytes or nil, why; the read noted for self-check line 2
local function read_text(e, mod, rel, cap)
    local size = fsize(e.folder .. "/" .. rel)
    if size < 0 then return nil, "not in the folder" end
    if size > cap then return nil, sformat("%d bytes (the most is %d)", size, cap) end
    local bytes, why = I.Read(e.folder, rel, cap, e.never)
    yield()
    if not bytes then return nil, why end
    mod.reads[#mod.reads + 1] = { rel = rel, got = #bytes, size = size }
    return bytes
end

-- READ (PURE_API.md): fills e and returns it, or nil, why (the folder is listed "refused: <why>")
function B.Read(folder, names, e)
    local where = where_of(e)
    local files = type(names) == "table" and names.files or {}
    local mod = { reads = {}, notes = {}, pc = {}, items = nil }
    e.mod, e.modloader, e.never = mod, true, {}
    -- mod.ini (the Mod Loader's own INI rules: R.ModIni)
    local mname = find_ci(files, "mod.ini")
    if not mname then return nil, "no mod.ini" end
    local mbytes, why = read_text(e, mod, mname, R.CAPS.modini.bytes)
    if not mbytes then return nil, "mod.ini: " .. tostring(why) end
    local mi, why2 = R.ModIni(mbytes)
    if not mi then return nil, "mod.ini: " .. tostring(why2) end
    mod.mi, mod.modini_rel, mod.modini_bytes = mi, mname, #mbytes
    -- the reader's notes (a byte-order mark, a line over 1,023 bytes, a known key in another case, more include folders or pairs than read: 3.13.3, each noted)
    -- reach the log and the Mods page with the other notes; they hold line numbers and G-SA1's own key names, never a value (RS2.10)
    for _, n in ipairs(mi.notes or {}) do mod.notes[#mod.notes + 1] = "its mod.ini: " .. n end
    -- its program: NAME AND SIZE ONLY; I.Open refuses its path ([RS2.15]) as it refuses every .dll and .exe
    if type(mi.dll) == "string" and mi.dll ~= "" then
        local rel = I.Path(mi.dll, { token = false })
        if rel then
            e.never[#e.never + 1] = rel
            local dir, base = string.match(rel, "^(.*)/([^/]+)$")
            local fl = list(dir and (folder .. "/" .. dir) or folder)
            local name = find_ci(fl, base or rel)
            mod.dll = { rel = rel, size = fsize(folder .. "/" .. rel), name = name and ((dir and (dir .. "/") or "") .. name) or nil }
        else
            mod.dll = { bad = true, bytes = #mi.dll }
            mod.notes[#mod.notes + 1] = "its DLLFile names no file inside the folder: ignored (a program is never opened)"
        end
    end
    -- another game's mod (3.13.1)
    if type(mi.exe) == "string" then
        local exe = slower(string.match(string.gsub(mi.exe, "\\", "/"), "([^/]*)$") or "")
        if SA2_PROGRAMS[exe] then return nil, "a mod for another game (its EXEFile names Sonic Adventure 2's program)" end
    end
    -- the data INI (CHRMODELSData; [RS2.9]: every path from a mod's own file through I.Path inside the folder)
    local data, data_bytes, data_rel
    if type(mi.chrmodels) == "string" and mi.chrmodels ~= "" then
        local rel, pw = I.Path(mi.chrmodels, { token = false })
        if not rel then
            mod.notes[#mod.notes + 1] = sformat("its CHRMODELSData (%d bytes) is not a path inside the folder (%s): refused; the model files are found by looking", #mi.chrmodels, tostring(pw))
        else
            local b, w = read_text(e, mod, rel, R.CAPS.data.bytes)
            if not b then
                mod.notes[#mod.notes + 1] = sformat("its data INI %s: %s: the model files are found by looking", rel, tostring(w))
            else
                local d, dw = R.DataIni(b)
                if not d then
                    if dw and string.find(dw, "another game", 1, true) then return nil, tostring(dw) end
                    mod.notes[#mod.notes + 1] = sformat("its data INI %s: %s: the model files are found by looking", rel, tostring(dw))
                else
                    data, data_bytes, data_rel = d, b, rel
                    for _, n in ipairs(d.notes) do mod.notes[#mod.notes + 1] = sformat("its data INI: %s", n) end
                end
            end
        end
    else
        mod.notes[#mod.notes + 1] = "its mod.ini names no CHRMODELSData: the model files are found by looking"
    end
    -- the models: exactly the model-typed files of [Files] (3.13.4), each resolved inside the folder
    local counts = B.CountModels(folder)
    mod.counts = counts
    local models
    if data then
        models = {}
        local listed, types, sa1, sa2 = {}, {}, 0, 0
        for _, f in ipairs(data.files) do
            if f.bad then
                mod.notes[#mod.notes + 1] = sformat("its data INI line %d: %s: not used", f.line, f.bad)
            else
                types[f.type] = (types[f.type] or 0) + 1
                if f.model then
                    local rel, pw = I.Path(f.path, { token = false })
                    if not rel then
                        mod.notes[#mod.notes + 1] = sformat("its data INI line %d: a [Files] path that is not inside the folder (%s): not used", f.line, tostring(pw))
                    elseif listed[slower(rel)] then
                        -- the same file twice (another case): once
                    elseif I.IsProgram(rel, e.never) then
                        mod.notes[#mod.notes + 1] = sformat("its data INI line %d: a program file: never opened", f.line)
                    elseif fsize(folder .. "/" .. rel) < 0 then
                        mod.notes[#mod.notes + 1] = sformat("%s: listed in its data INI, not in the folder: not used", rel)
                    else
                        listed[slower(rel)] = true
                        local l = slower(rel)
                        if string.match(l, "%.sa2b?mdl$") then sa2 = sa2 + 1 else sa1 = sa1 + 1 end
                        models[#models + 1] = { rel = rel }
                    end
                end
            end
        end
        mod.types, mod.sa2_listed = types, sa2
        if sa1 == 0 and sa2 > 0 then return nil, "a mod for another game (its data INI lists Sonic Adventure 2 models only: .sa2mdl / .sa2bmdl)" end
        local SF = GSA1.SkinsFile
        local all = SF and SF.FindModels and SF.FindModels(folder) or {}
        local extra = 0
        for _, m in ipairs(all) do
            if not listed[slower(m.rel)] then extra = extra + 1 end
        end
        mod.unlisted_models = extra
        if extra > 0 then mod.notes[#mod.notes + 1] = sformat("%d model files in the folder are not in the mod's data INI: not used, as the Mod Loader", extra) end
        table.sort(models, function(a, b) return I.Less(a.rel, b.rel) end)
        if #models == 0 then
            if counts.pictures then return nil, "pictures only, no model: not a skin in this version" end
            return nil, "its data INI lists no model file of Sonic Adventure (.sa1mdl)"
        end
        e.models = models
        -- the items (3.13.4): for the folder's character only; the others counted and named
        local items, c = R.ItemsOf(data, e.base)
        e.items = #items > 0 and items or nil
        mod.items = c
        if c.mine + c.motion == 0 and c.other_chars > 0 then
            mod.notes[#mod.notes + 1] = sformat("its data INI's items are for %s, none for %s: the folder decides (a skin of %s); its models' roles come from the measure alone",
                table.concat(c.chars, ", "), tostring(e.base), tostring(e.base))
        end
        mod.data = { rel = data_rel, bytes = #data_bytes, exports = data.nexports, files = #data.files, count = data.count, not_understood = data.not_understood }
    else
        if counts.sa1 == 0 then
            if counts.sa2 + counts.sa2b > 0 then return nil, "a mod for another game (only Sonic Adventure 2 models: .sa2mdl / .sa2bmdl)" end
            if counts.pictures then return nil, "pictures only, no model: not a skin in this version" end
        end
        e.models = nil                                    -- feat/cl_skinsfile.lua finds every *.sa1mdl (the first design's scan), with the note above
    end
    -- the mod's settings (configschema.xml) and the owner's choices in the Mod Manager (config.ini)
    local sname = find_ci(files, "configschema.xml")
    local sbytes
    if sname then
        local b, w = read_text(e, mod, sname, R.CAPS.xml.bytes)
        if not b then
            mod.schema_why = tostring(w)
        else
            sbytes = b
            local sc, sw = R.Schema(b)
            if sc then mod.schema = sc else mod.schema_why = tostring(sw) end
        end
        mod.schema_rel = sname
    end
    local cname = find_ci(files, "config.ini")
    local ctext
    if cname then
        local b, w = read_text(e, mod, cname, R.CAPS.config.bytes)
        if b then ctext = b else mod.notes[#mod.notes + 1] = sformat("its config.ini: %s: the mod's defaults", tostring(w)) end
        mod.config_rel = cname
    end
    local cfg, cw = R.Config(mod.schema, ctext)
    if not cfg then
        mod.notes[#mod.notes + 1] = sformat("its config.ini: %s: the mod's defaults", tostring(cw))
        cfg = R.Config(mod.schema, nil)
        ctext = nil
    end
    for _, n in ipairs(cfg.notes) do mod.notes[#mod.notes + 1] = n end
    mod.config, mod.has_config = cfg, ctext ~= nil
    -- the include folders (3.13.7: what the Loader itself honours from config.ini) -> e.pic_dirs (feat/cl_skinpics.lua)
    mod.includes, e.pic_dirs = B.Includes(e)
    -- ReplaceFiles / SwapFiles naming a texture archive: handed as e.pic_replace; read only where the picture reader says it reads them
    mod.replace = {}
    for _, p in ipairs(mi.pairs) do
        local rel = I.Path(p.value, { token = false })
        if rel then mod.replace[#mod.replace + 1] = { archive = p.archive, ext = p.ext, rel = rel, group = p.group } end
    end
    e.pic_replace = #mod.replace > 0 and mod.replace or nil
    -- mod.manifest: a check that only reports (3.13.7)
    local fname = find_ci(files, "mod.manifest")
    if fname then
        local b, w = read_text(e, mod, fname, R.CAPS.manifest.bytes)
        local man, mw
        if b then man, mw = R.Manifest(b) else mw = w end
        if man then
            local ms = { man = man, n = man.n, bad = man.bad, sized = 0, size_equal = 0, size_differ = 0, missing = 0, missing_names = {}, unsized = 0, sha = {}, read = 0, sha_equal = 0,
                         sha_differ = 0, size_only = 0, unlisted = 0, dll = nil }
            mod.manifest_state = ms
            if cv.manifest:GetBool() then
                for i, line in ipairs(man.lines) do
                    if i > R.CAPS.manifest.sized then
                        ms.unsized = man.n - i + 1
                        break
                    end
                    local path = I.Path(R.ManifestPath(man, line), { token = false })    -- [RS2.9] a manifest line through I.Path too
                    local s = path and fsize(folder .. "/" .. path) or -1
                    path = path or "(a path outside the folder)"
                    ms.sized = ms.sized + 1
                    local is_dll = mod.dll and mod.dll.rel and slower(path) == slower(mod.dll.rel)
                    if s < 0 then
                        ms.missing = ms.missing + 1
                        if #ms.missing_names < 4 then ms.missing_names[#ms.missing_names + 1] = path end
                    elseif s == line.size then
                        ms.size_equal = ms.size_equal + 1
                    else
                        ms.size_differ = ms.size_differ + 1
                        mod.notes[#mod.notes + 1] = sformat("%s differs from the mod's mod.manifest (size %d, listed %d): changed after download; used as it is", path, s, line.size)
                    end
                    if is_dll then ms.dll = (s == line.size) and "by size only: equal (never read)" or "by size only: differs (never read)" end
                end
                -- the files read so far: mod.ini, the data INI, the schema (the models at the check pass; the pictures by size)
                B.ShaCheck(e, mname, mbytes)
                if data_bytes then B.ShaCheck(e, data_rel, data_bytes) end
                if sbytes then B.ShaCheck(e, sname, sbytes) end
            else
                ms.off = true
            end
        else
            mod.manifest_why = tostring(mw)
        end
    end
    -- the defaults (3.13.6) for I.Merge; the identity covers mod.ini and the data INI (3.8)
    e.from_mod, mod.about = R.Defaults(mi, { base = e.base, folder = e.folder_name })
    e.hash_extra = mbytes .. "\0" .. (data_bytes or "")
    mod.data_text_bytes = data_bytes and #data_bytes or 0
    B.LogRead(e, I.Hash8(e.hash_extra))
    return e
end

-- THE WORDS --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
function B.ProgramLine(e)
    local d = e.mod and e.mod.dll
    if not d then return nil end
    if d.bad then return "Its mod.ini names a program that is not a file of the folder: nothing is run either way." end
    if d.name then
        return sformat("Its program %s (%d bytes) is never run. Whatever it does in the PC game is not done here.", d.name, d.size)
    end
    return "Its mod.ini names a program that is not in the folder: nothing is run either way."
end

-- the schema's settings as the page shows them: { { i, prop, include = n | nil, value, from, words } }
function B.Settings(e)
    local mod = e.mod or {}
    local sc, cfg = mod.schema, mod.config or { values = {} }
    local out = {}
    for i, p in ipairs(sc and sc.props or {}) do
        local v = cfg.values[i] or { value = nil, from = "default" }
        local shown = v.value
        if type(shown) == "boolean" then shown = shown and "on" or "off" end
        local members = sc.enums[p.type]
        if members then
            for _, m in ipairs(members) do
                if m.name == v.value then shown = m.display or m.name end
            end
        end
        out[#out + 1] = { i = i, prop = p, include = R.IncludeNumber(p.name), value = v.value, shown = shown == nil and "(none)" or tostring(shown),
                          from = v.from == "config" and "your choice in the Mod Manager" or "the mod's default", members = members }
    end
    return out
end

function B.DataLine(e)
    local mod = e.mod or {}
    if not mod.data then return "Its data INI: none read (the model files were found by looking)." end
    local d, c, cnt = mod.data, mod.items or {}, mod.data.count
    local tw = {}
    for _, w in ipairs(FILE_TYPE_WORDS) do
        if mod.types and (mod.types[w] or 0) > 0 then tw[#tw + 1] = sformat("%d %s", mod.types[w], w) end
    end
    local s = sformat("Its data INI %s (%d bytes): %d exports, %d files (%s), %d items for %s (%d objects, %d animations, %d attaches, %d motions: not read), %d for other characters%s, %d not understood",
        tostring(d.rel), d.bytes, d.exports, d.files, #tw > 0 and table.concat(tw, ", ") or "none", (c.mine or 0) + (c.motion or 0), tostring(e.base), c.object or 0, c.action or 0, c.attach or 0,
        c.motion or 0, c.other_chars or 0, (c.chars and #c.chars > 0) and (" (" .. table.concat(c.chars, ", ") .. ")") or "", cnt.not_understood or 0)
    local rep = e.report
    if type(rep) == "table" and rep.items_found then
        s = s .. sformat("; of the %d items handed to libsa1 (the motions are not read), %s name a label in its files, %s in none (ignored)", c.mine or 0, tostring(rep.items_found), tostring(rep.items_missing or "?"))
        local words = B.AgreementWords(rep)
        if words then s = s .. "; " .. words end
    elseif e.checking then
        s = s .. "; its labels: checking"
    end
    return s .. "."
end

-- the roles against the data INI (libsa1's told_agrees: 1 the measure and the votes agree, 0 they disagree, -1 only one of them speaks): the files whose role stands
-- (agree + alone), of all, and how many were told by both, by one alone, and disagree
function B.Agreement(rep)
    local both, alone, against, n = 0, 0, 0, 0
    for _, f in ipairs(type(rep) == "table" and type(rep.files) == "table" and rep.files or {}) do
        local a = type(f) == "table" and tonumber(f.told_agrees)
        if a then
            n = n + 1
            if a == 1 then both = both + 1 elseif a == 0 then against = against + 1 else alone = alone + 1 end
        end
    end
    return both + alone, n, both, alone, against
end
function B.AgreementWords(rep)
    local agree, n, both, alone, against = B.Agreement(rep)
    if n == 0 then return nil end
    return sformat("the data INI and the measure agree on %d of %d files (%d told by both, %d by one alone), %d disagree%s", agree, n, both, alone, against,
        (tonumber(rep.roles_disagree) or 0) > 0 and sformat("; %d files the data INI uses fit no role: not drawn", tonumber(rep.roles_disagree)) or "")
end

function B.ManifestLine(e)
    local mod = e.mod or {}
    local ms = mod.manifest_state
    if not ms then
        if mod.manifest_why then return "Its mod.manifest could not be read (" .. mod.manifest_why .. "): no check." end
        return "No mod.manifest: no check."
    end
    if ms.off then return sformat("Its mod.manifest: %d files; not checked (the check is off above).", ms.n) end
    return sformat("Its mod.manifest: %d files (%d bad lines), %d sizes equal, %d differ, %d missing%s; SHA-256 equal for %d of the %d files read so far%s%s; its program %s.", ms.n, ms.bad,
        ms.size_equal, ms.size_differ, ms.missing, ms.unsized > 0 and sformat(", %d more not checked", ms.unsized) or "", ms.sha_equal, ms.read,
        ms.sha_differ > 0 and sformat(", %d differ (used as they are)", ms.sha_differ) or "", ms.size_only > 0 and sformat(", %d by size only (no util.SHA256)", ms.size_only) or "",
        ms.dll or (mod.dll and "not listed" or "none"))
end

function B.NotReadLine(e)
    local mod = e.mod or {}
    local mi = mod.mi or {}
    local w = {}
    if (mi.pc_data or 0) > 0 then w[#w + 1] = sformat("%d keys of the PC game's data (EXEData, stage and boss data)", mi.pc_data) end
    local g = mi.groups or {}
    if (g.CharacterWelds or 0) > 0 then w[#w + 1] = sformat("CharacterWelds (%d)", g.CharacterWelds) end
    if (g.IgnoreFiles or 0) > 0 then w[#w + 1] = sformat("IgnoreFiles (%d)", g.IgnoreFiles) end
    local nrep = #(mod.replace or {})
    if nrep > 0 and not (GSA1.SkinPics and GSA1.SkinPics.REPLACE_FILES) then w[#w + 1] = sformat("%d ReplaceFiles / SwapFiles pairs naming a texture archive", nrep) end
    local other = (g.ReplaceFiles or 0) + (g.SwapFiles or 0) - nrep
    if other > 0 then w[#w + 1] = sformat("%d other ReplaceFiles / SwapFiles pairs (the PC game's files)", other) end
    if mod.items and (mod.items.motion or 0) > 0 then w[#w + 1] = sformat("%d motions", mod.items.motion) end
    if mod.types and (mod.types.animation or 0) > 0 then w[#w + 1] = sformat("%d animation files", mod.types.animation) end
    if #w == 0 then return nil end
    return "Not read in this version: " .. table.concat(w, ", ") .. "."
end

-- THE LOG (5's Mod Loader lines; [RS2.10]: by the folder, with byte counts for a mod's own words) ------------------------------------------------------------------------------------------------------------
function B.LogRead(e, key)
    local mod, where = e.mod, where_of(e)
    if B.said["read|" .. e.folder] == key then return end
    B.said["read|" .. e.folder] = key
    local mi, about = mod.mi, mod.about or {}
    log("%s is a Mod Loader mod: mod.ini %d bytes (%d keys read, %d not used), %s; name from mod.ini (%d bytes)%s", where, mod.modini_bytes, mi.read, mi.unused,
        e.has_ini and "a skin.ini beside it wins key by key" or "no skin.ini: G-SA1's defaults", about.name_bytes or 0,
        about.plate_author and sformat(", plate from the mod's Author (%d bytes)", about.author_bytes or 0) or ", no Author: the plate is the name")
    local reads = {}
    for _, r in ipairs(mod.reads) do reads[#reads + 1] = sformat("%s read %d of %d bytes", r.rel, r.got, r.size) end
    log("self-check: %s: file.Find gives the folder as \"%s\"; %s", where, tostring(e.folder_name), table.concat(reads, "; "))
    if mod.data then log("%s: %s", where, B.DataLine(e)) end
    local st = B.Settings(e)
    local incl, lists, switches = 0, 0, 0
    for _, s in ipairs(st) do
        if s.include then incl = incl + 1 end
        if s.members then lists = lists + 1 elseif slower(s.prop.type or "") == "bool" then switches = switches + 1 end
    end
    local prog = B.ProgramLine(e)
    if mod.dll and mod.dll.name then
        log("%s: its program %s (%d bytes) is never run: what it does is not done here; its %d settings are listed as its own", where, mod.dll.name, mod.dll.size, #st - incl)
    elseif prog then
        log("%s: %s", where, prog)
    end
    if mod.schema then
        log("%s settings: %d (%d lists, %d switches, %d other), %d of them include folders G-SA1 uses, the rest read only by its program; %s", where, #st, lists, switches,
            #st - lists - switches, incl, mod.has_config and "config.ini: your choices in the Mod Manager" or "no config.ini (the mod's defaults)")
    elseif mod.schema_why then
        log("%s: its configschema.xml could not be read (%s): its settings are not listed", where, mod.schema_why)
    end
    local n_inc = 0
    for _ in pairs(mod.includes or {}) do n_inc = n_inc + 1 end
    if n_inc > 0 then
        log("%s: include folders: %d used of %d named (%s)", where, #(e.pic_dirs or {}), n_inc, #(e.pic_dirs or {}) > 0 and table.concat(e.pic_dirs, ", ") or "none")
    end
    if mod.manifest_state then
        local ms = mod.manifest_state
        log("%s mod.manifest: %d files, %d sizes equal, %d differ, %d missing%s; SHA-256 equal for the %d read so far, the models and pictures not read yet; its program %s",
            where, ms.n, ms.size_equal, ms.size_differ, ms.missing, ms.off and " (the check is off)" or "", ms.sha_equal, ms.dll or (mod.dll and "not listed" or "none"))
        for _, n in ipairs(ms.missing_names) do log("%s: %s: listed in mod.manifest, missing", where, n) end
    elseif mod.manifest_why then
        log("%s: its mod.manifest could not be read (%s): no check", where, mod.manifest_why)
    end
    local nr = B.NotReadLine(e)
    if nr then log("%s: %s", where, nr) end
    for i, n in ipairs(mod.notes) do
        if i > 16 then
            log("%s: ... and %d more notes (Q menu > Options > G-SA1 > Mods)", where, #mod.notes - 16)
            break
        end
        log("%s: %s", where, n)
    end
end

-- THE MODEL FILES' BYTES at the check pass and the first use (feat/cl_skinsfile.lua F.ReadModels, passed through unchanged): the manifest's SHA-256, self-check line 2.
-- fix-gsa1 (v-gsa1's MEDIUM 3): inside the load's job, a check the module's thread makes (skin_async 2) hashes the files there: e.sha_later is set and nothing is
-- hashed here; feat/cl_skinsfile.lua F.Check then hands the module's hashes (or nil: util.SHA256 here, as before) to F.ModelHashes after the check
local function hashes_later(phase)
    local SF = GSA1.SkinsFile
    local ft = gsa1 and gsa1.FEATURES
    return phase == "check" and SF ~= nil and SF.InJob ~= nil and SF.InJob() and SF.job ~= nil and not SF.job.sync and gsa1.SkinCheckStart ~= nil
        and type(ft) == "table" and (tonumber(ft.skin_async) or 0) >= 2
end
function B.ModelBytes(e, files, phase, hashes)
    local mod = e.mod
    if not (mod and mod.manifest_state) then return end
    local ms = mod.manifest_state
    if ms.off then return end
    if hashes == nil and hashes_later(phase) and cv.manifest:GetBool() then
        e.sha_later = true
        return
    end
    local new = 0
    for _, f in ipairs(files or {}) do
        if type(f) == "table" and type(f.data) == "string" and type(f.name) == "string" and not ms.sha[f.name] then
            local words = B.ShaCheck(e, f.name, f.data, type(hashes) == "table" and hashes[f.name] or nil)
            new = new + 1
            if words then log("self-check: %s: SHA-256 of %s (%d bytes) %s", where_of(e), f.name, #f.data, words) end
            yield()
        end
    end
    if new > 0 then
        log("%s mod.manifest: %d files, %d sizes equal; SHA-256 equal for the %d read so far%s%s, the pictures by size; its program %s; %d differ, %d missing", where_of(e), ms.n,
            ms.size_equal, ms.sha_equal, ms.size_only > 0 and sformat(" (%d by size only: no util.SHA256)", ms.size_only) or "",
            ms.unlisted > 0 and sformat(", %d not listed", ms.unlisted) or "", ms.dll or (mod.dll and "not listed" or "none"), ms.size_differ + ms.sha_differ, ms.missing)
    end
end

-- pass F.ReadModels through (its result unchanged), once
local SF = GSA1.SkinsFile
if SF and type(SF.ReadModels) == "function" and SF.ReadModels ~= B.readModels then
    B.innerReadModels = SF.ReadModels
    B.readModels = function(e, phase)
        local files, total, lines = B.innerReadModels(e, phase)
        if type(e) == "table" and e.modloader and type(e.mod) == "table" then
            local ok, err = pcall(B.ModelBytes, e, files, phase)
            if not ok then log("%s: the mod.manifest check failed (%s)", where_of(e), tostring(err)) end
        end
        return files, total, lines
    end
    -- (after the check: the module thread's hashes, or false: util.SHA256 here)
    SF.ModelHashes = function(e, files, hashes)
        if type(e) == "table" and e.modloader and type(e.mod) == "table" then B.ModelBytes(e, files, "after the check", type(hashes) == "table" and hashes or false) end
    end
    SF.ReadModels = B.readModels
end

-- after the check: the items' labels and the roles against the data INI (from libsa1's report), once a skin
local next_look = 0
hook.Add("Think", "gsa1_skinsmod", function()
    if SysTime() < next_look then return end
    next_look = SysTime() + 0.25
    for _, id in ipairs(K.ORDER) do
        local e = K.SKINS[id]
        if e and e.custom and e.modloader and type(e.mod) == "table" and type(e.report) == "table" and not e.mod.after_said then
            e.mod.after_said = true
            local rep, c = e.report, e.mod.items or {}
            if rep.items_found ~= nil then
                log("%s: %s of the %d items handed to libsa1 name a label in its files; %s in none: ignored (the Mod Loader would leave those entries empty)", where_of(e), tostring(rep.items_found),
                    c.mine or 0, tostring(rep.items_missing or "?"))
            elseif e.items then
                log("%s: the module's report says nothing of the %d items (module %s)", where_of(e), c.mine or 0, tostring(gsa1 and gsa1.VERSION))
            end
            local words = B.AgreementWords(rep)
            if words then log("%s: %s", where_of(e), words) end
        end
    end
end)

-- a change of the include-folder choices: the pictures of each Mod Loader skin whose folders changed, at once (feat/cl_skinpics.lua)
function B.SetInclude(e, n, value)
    local all = B.ParseSettings(cv.modsettings:GetString())
    local id = tostring(e.id)
    all[id] = all[id] or {}
    if value == nil or value == "" then all[id][n] = nil else all[id][n] = value end
    if next(all[id]) == nil then all[id] = nil end
    RunConsoleCommand("gsa1_skins_modsettings", B.FormatSettings(all))
end
function B.IncludesChanged()
    for _, id in ipairs(K.ORDER) do
        local e = K.SKINS[id]
        if e and e.custom and e.modloader and type(e.mod) == "table" then
            local before = table.concat(e.pic_dirs or {}, "|")
            e.mod.includes, e.pic_dirs = B.Includes(e)
            local now = table.concat(e.pic_dirs or {}, "|")
            if now ~= before then
                log("%s: include folders now %s: its pictures are read again", where_of(e), now ~= "" and table.concat(e.pic_dirs, ", ") or "none")
                local SP = GSA1.SkinPics
                if SP and SP.Rescan then
                    local ok, err = pcall(SP.Rescan, e)
                    if not ok then log("%s: the pictures could not be read again (%s)", where_of(e), tostring(err)) end
                end
            end
        end
    end
    if P and P.Refresh then P.Refresh("a Mod Loader include folder") end
end
if cvars and cvars.AddChangeCallback then
    cvars.AddChangeCallback("gsa1_skins_modsettings", function() B.IncludesChanged() end, "gsa1_skinsmod")
    cvars.AddChangeCallback("gsa1_skins_modloader", function(_, _, v)
        local SF2 = GSA1.SkinsFile
        if SF2 and SF2.Rescan then SF2.Rescan(v == "0" and "Mod Loader mods off" or "Mod Loader mods on") end
    end, "gsa1_skinsmod")
    cvars.AddChangeCallback("gsa1_skins_manifest", function()
        local SF2 = GSA1.SkinsFile
        if SF2 and SF2.Rescan then SF2.Rescan("the mod.manifest check changed") end
    end, "gsa1_skinsmod")
end

-- THE MODS PAGE'S ROWS (feat/cl_modspage.lua, order 300: MODSPAGE_API.md) ----------------------------------------------------------------------------------------------------------------------------------
B.ROW_ORDER = 300
if P and P.AddGlobalRows then
    P.AddGlobalRows(B.ROW_ORDER, "gsa1_skinsmod", function(panel)
        panel:CheckBox("Read Sonic Adventure DX Mod Loader mods as skins", "gsa1_skins_modloader")
        panel:ControlHelp("A mod folder dropped in as you downloaded it is a skin: G-SA1 reads its mod.ini, its list of models and its picture packs the way the Mod Loader does. The mod's "
            .. "program (DLL) is never run; what only the program does is listed under the mod. A skin.ini beside the mod.ini still wins. Off: only folders with a skin.ini are skins.")
        panel:CheckBox("Check Mod Loader mods' files against their mod.manifest", "gsa1_skins_manifest")
        panel:ControlHelp("Compares the size and fingerprint (SHA-256) of each file G-SA1 reads with the list the mod's maker shipped. A difference is only reported; the file is still used.")
    end)
end
if P and P.AddSkinRows then
    P.AddSkinRows(B.ROW_ORDER, "gsa1_skinsmod", function(panel, e)
        if not e.modloader then
            if e.has_modini then P.Greyed(panel, "A mod.ini is beside its skin.ini, but reading Mod Loader mods is off (the rows at the top): it is read as a skin.ini skin.") end
            return
        end
        local mod = e.mod or {}
        local where = where_of(e)
        local prog = B.ProgramLine(e)
        if prog then P.Greyed(panel, prog) end
        -- the mod's settings: IncludeDir<N> a working choice, every other one the program's (greyed, with its words and value)
        if mod.schema then
            local dll = mod.dll and mod.dll.name or "its program"
            local count = math.min(tonumber(mod.mi and mod.mi.include_count) or 0, R.CAPS.modini.includes)
            for _, s in ipairs(B.Settings(e)) do
                local p = s.prop
                local label = tostring(p.display or p.name)
                -- an include folder the Loader uses (N below IncludeDirCount) is always a working choice, even while the folder chosen is not usable, so a
                -- choice can always be changed back here ("As the mod is set")
                if s.include and s.include < count then
                    local x = mod.includes and mod.includes[s.include]
                    local mine = B.ParseSettings(cv.modsettings:GetString())[tostring(e.id)] or {}
                    local combo = panel:ComboBox(where .. ": " .. label)
                    if combo then
                        combo:AddChoice("As the mod is set", "", mine[s.include] == nil)
                        local seen = {}
                        for _, m in ipairs(s.members or {}) do
                            if not seen[m.name] then
                                seen[m.name] = true
                                combo:AddChoice(tostring(m.display or m.name), m.name, mine[s.include] == m.name)
                            end
                        end
                        local mv = mod.mi and mod.mi.includes and mod.mi.includes[s.include]
                        if mv and not seen[mv] then
                            seen[mv] = true
                            combo:AddChoice(mv, mv, mine[s.include] == mv)
                        end
                        local own = mine[s.include]
                        if own and not seen[own] then combo:AddChoice(own, own, true) end
                        combo.OnSelect = function(_, _, _, data) B.SetInclude(e, s.include, data) end
                        combo.gsa1ConVar = "gsa1_skins_modsettings"
                    end
                    local now
                    if x and x.rel then now = sformat("now %s, from %s", tostring(x.rel), x.from)
                    elseif x and x.why and x.value == "" then now = sformat("now none: left empty (from %s)", x.from)
                    elseif x and x.why then now = sformat("now none: %s is %s (from %s)", tostring(x.value), x.why, x.from)
                    else now = "now none: the mod names no folder for it" end
                    panel:ControlHelp(sformat("%s (an include folder of the mod: its pictures are used; %s)", tostring(p.help or label), now))
                else
                    local why = s.include and ((mod.includes and mod.includes[s.include] and mod.includes[s.include].why)
                        or sformat("the mod's mod.ini has IncludeDirCount %d: the Mod Loader does not use IncludeDir%d", tonumber(mod.mi and mod.mi.include_count) or 0, s.include))
                    P.Greyed(panel, sformat("%s: %s (%s). %s", label, s.shown, s.from,
                        why and ("An include folder G-SA1 cannot use: " .. why .. ".") or ("The mod's own program (" .. dll .. ") reads this; G-SA1 never runs it.")))
                    if p.help then P.Greyed(panel, "    " .. tostring(p.help)) end
                end
            end
        elseif mod.schema_why then
            P.Greyed(panel, "The mod's settings could not be read (" .. mod.schema_why .. "): not listed.")
        else
            P.Greyed(panel, "No configschema.xml: the mod has no settings of its own.")
        end
        if P.Live then
            P.Live(panel, function() return B.DataLine(e) end)
            P.Live(panel, function() return B.ManifestLine(e) end)
        else
            panel:ControlHelp(B.DataLine(e))
            panel:ControlHelp(B.ManifestLine(e))
        end
        local nr = B.NotReadLine(e)
        if nr then P.Greyed(panel, nr) end
        for i, n in ipairs(mod.notes or {}) do
            if i > 8 then
                panel:ControlHelp(sformat("... and %d more notes (the log's skins lines naming %s)", #mod.notes - 8, where))
                break
            end
            panel:ControlHelp(n)
        end
    end)
end

-- AT LOAD: the readers' self-check on G-SA1's own samples (self-check line 1), the include-folder choices kept from the last session ------------------------------------------------------------------------
function B.SelfCheckLine()
    local ok, _, words = R.SelfTest()
    return sformat("self-check: the Mod Loader readers on G-SA1's own samples: %s%s; util.SHA256: %s", words, ok and "" or " (FAILED)", (util and util.SHA256) and "yes" or "no")
end
log("%s", B.SelfCheckLine())
log("self-check: Mod Loader include-folder choices from your last session: %s", cv.modsettings:GetString() ~= "" and cv.modsettings:GetString() or "none")
do
    local waiting = 0
    for _, row in ipairs(GSA1.SkinsFile and GSA1.SkinsFile.found or {}) do
        local pending = GSA1.SkinsFile and GSA1.SkinsFile.PENDING_MOD
        if type(row) == "table" and type(row.why) == "string" and ((pending and row.why == pending) or string.find(row.why, "Mod Loader reader", 1, true)) then waiting = waiting + 1 end
    end
    if waiting > 0 then
        log("the Mod Loader reader loaded after the first look in the skins folder: the %d Mod Loader mod%s it put aside %s read at the next look, one frame later", waiting,
            waiting == 1 and "" or "s", waiting == 1 and "is" or "are")
    end
end
