-- G-SA1 custom skins, the client part (1.0.0-beta1b; sadc docs/research/gsa1_100_skins.md 3.9 with its lane notes plan100s/gsa1 4 and plan100s2/keys 3, 6; the owner's answers 31-42, rounds plan
-- 14.1bp, 14.1br). THE SCAN of garrysmod/data/gsa1/skins/<character>/<skin>/ (a folder with a skin.ini, or a Sonic Adventure DX Mod Loader mod through feat/cl_skinsmod.lua's seam), THE ENTRIES
-- (feat/sh_skins.lua's registry: Character Select's Up / Down list and its counter, the followers, the console), THE CHECK PASS (gsa1.SkinCheck, one skin a frame once the disc is ready), THE FIRST
-- USE (gsa1.SkinPreload, through the entry's prepare(e) that K.DescOf runs before every wear), the render option of a custom skin (anim_value), its created line (describe), the life icon filter
-- (GSA1.Hud.LifeFilter), the rows of the Mods page (feat/cl_modspage.lua: Q menu > Options > G-SA1 > Mods), the log and self-check lines (kind "skins"), the console extras.
-- What it never does: write any file (answer 36: no skin.ini, nothing in a skin folder: there is no file.Write here at all), open a program file (every read goes through I.Open, [RS2.15]), name
-- a mod's own text in the log ([RS2.10]: a skin named by its mod.ini is named by its folder), or let one folder's error stop another ([RS2.13]: each folder's step in its own pcall, an error
-- never retried that session). 1.0.0-BETA2 (beta 1c's part: sadc build/research/plan100b2/1c section 4.4; gsa1_100_skins.md 3.12, 3.15; the owner's answers 35, 37-39 and 52): a custom skin
-- with its own Super Sonic body turns Super the way Sonic does (K.TurnsSuper; feat/cl_super.lua asks it), one without never does (answer 39); its upgrade pieces as its skin.ini says
-- (gsa1_skins_upgrades lowers it), its own aura model in the game's three passes (gsa1_skins_aura), the quill sway only when ticked (gsa1_skins_quills, off by default: answer 38; or a skin's
-- own Quills row); skin.ini super_glow, the glow while Super (answer 52). Each needs the module's feature skin_file 2 (libsa1's SA1_API_SKIN_SUPER): without it the rows are greyed and nothing
-- of them is sent, as in beta 1b2.
GSA1 = GSA1 or {}
local K, I = GSA1.Skins, GSA1.SkinsIni
if not (K and I) then error("gsa1/feat/sh_skins.lua and sh_skinsini.lua did not load: the custom skins need them") end
local F = GSA1.SkinsFile or {}
GSA1.SkinsFile = F
local P = GSA1.ModsPage           -- feat/cl_modspage.lua (loads before this file)

local sformat, slower = string.format, string.lower
local ROOT = "gsa1/skins"
F.NEEDS_B2 = "needs the 1.0.0-beta2 module"      -- (1.0.0-beta2: the greyed rows' words while the module's skin_file is below 2)
F.PENDING_MOD = "a Mod Loader mod: read when the Mod Loader reader has loaded"

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("skins", fmt, ...) end
end
-- the console extras' lines: the console only, never the session log ([RS2.10]: a Mod Loader skin's own name may be in them)
local function say(fmt, ...)
    local ok, text = pcall(sformat, fmt, ...)
    text = ok and text or tostring(fmt)
    if MsgC and Color then MsgC(Color(80, 160, 255), "[G-SA1] ", color_white or Color(255, 255, 255), text, "\n") else print(text) end
end

-- THE GLOBAL SETTINGS (gsa1_100_skins.md 4's rows 1, 4, 5, 9, 10, 16; on the Mods page) -------------------------------------------------------------------------------------------------------------
F.cv = F.cv or {}
local cv = F.cv
cv.custom = GSA1.ConVar("gsa1_skins_custom", 1, "G-SA1: load custom skins from garrysmod/data/gsa1/skins (a folder with a skin.ini, or a Sonic Adventure DX Mod Loader mod)", 0, 1)
-- 1.0.0-beta1b2 (sadc docs/research/gsa1_100_jitter.md 4.9 with its Review; the owner's answers 44-48, rounds plan 14.1bs): the feet are a choice of three, each smooth (no push between
-- two game steps, the plant smoothed per step), and the limbs' open edges are held where the game itself welds Sonic's (never the limbs that sit inside the body piece: answer 46)
cv.plant = GSA1.ConVar("gsa1_skins_plant", 1, "G-SA1: custom skins' feet: 1 like Sonic's own (smooth: where Sonic's own feet are, with his bob, never snapped to the floor), 2 always on the floor (smooth), 0 off (where Sonic's body puts the skin)", 0, 2)
cv.stitch = GSA1.ConVar("gsa1_skins_stitch", 1, "G-SA1: stitch custom skins where their pieces meet: 1 like Sonic's own welds, 2 both pieces meet halfway, 0 off (solid pieces)", 0, 2)
cv.rims = GSA1.ConVar("gsa1_skins_rims", 1, "G-SA1: custom skins: hold a limb's open edge to the next piece where the game welds Sonic's (elbows, wrists, knees, toes, fingers); 0: only the points that meet are joined", 0, 1)
cv.colors = GSA1.ConVar("gsa1_skins_colors", 1, "G-SA1: custom skins use their own glow and trail colours (skin.ini glow_color, trail_color); 0: the game's blue", 0, 1)
cv.voice = GSA1.ConVar("gsa1_skins_voice", 1, "G-SA1: custom skins follow their skin.ini voice setting; 0: every custom skin speaks with Sonic's voice", 0, 1)
cv.life = GSA1.ConVar("gsa1_skins_life_icon", 1, "G-SA1: skins use their own life icon in the HUD (a skin.ini's use_life_icon, or a Mod Loader mod's icon); 0: always the game's", 0, 1)
-- 1.0.0-beta2 (beta 1c's part; sadc build/research/plan100b2/1c section 10; the owner's answers 35, 37-39): Super Sonic, the upgrade pieces, the Light Speed glow and the quills
cv.super = GSA1.ConVar("gsa1_skins_super", 1, "G-SA1: a custom skin with its own Super Sonic files turns Super the way Sonic does (the Super Sonic page's rings, jump and key); "
    .. "0: no custom skin turns Super (a skin without Super Sonic files never does)", 0, 1)
cv.upgrades = GSA1.ConVar("gsa1_skins_upgrades", 0, "G-SA1: upgrade models on custom skins: 0 as each skin says (its own pieces, and the game's where they fit), 1 only a skin's own pieces, "
    .. "2 none", 0, 2)
cv.aura = GSA1.ConVar("gsa1_skins_aura", 0, "G-SA1: a custom skin's Light Speed glow: 0 its own aura model when it has one (else a glow in its shape), 1 always a glow in the skin's shape", 0, 1)
cv.quills = GSA1.ConVar("gsa1_skins_quills", 0, "G-SA1: custom skins' quills sway like Sonic's (the game's own quill step on the skin's head); 0: they stay still (the default)", 0, 1)

-- the state ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
F.found = F.found or {}           -- the skin folders, in the scan's order: { folder, folder_name, char_folder, kind, status, why, entry }
F.erred = F.erred or {}           -- [folder] = where a Lua error happened: never retried this session ([RS2.13])
F.queue = F.queue or {}           -- entries waiting for the check pass
F.said = F.said or {}             -- once-lines said
F.stats = F.stats or { scans = 0, looks = 0 }

-- THE LOAD, A STEP A FRAME (1.0.0-beta1b2; the owner's log of 2026-11-21: with nine skin folders the game stood still for seconds while they loaded) -----------
-- The scan after load (and every check pass after a scan) is one job: a coroutine the Think hook resumes once a frame, which gives the frame back as soon as
-- F.BUDGET_MS of G-SA1's work is spent. It yields at F.Yield: after each folder listed, each file asked, each F.CHUNK bytes read and each file hashed (here,
-- in feat/cl_skinsmod.lua and in feat/cl_skinpics.lua), and while the module checks a skin on its own thread (gsa1.SkinCheckStart / SkinCheckPoll, the
-- module's feature skin_async; without it the check is the game thread's one call, as before). What a frame sees meanwhile is the state before the job: a
-- scan registers its skins at its end, as before, and a skin not checked yet is worn as before (its first use reads its own files). Anything that reads the
-- skins folder at once (Character Select's look, the Mods page, a setting, the console) costs one look, as in beta 1b (fix-gsa1): the job's own look, when it
-- is under way, is finished in that frame and is that look (F.FinishScan); a job already checking goes on beside it with what the look queued. F.FinishJob
-- (the whole job at once) is for a tool that needs every check now. The same results as one frame's work: the same functions on the same bytes in the same
-- order. One line when it ends (F.LoadLine).
F.BUDGET_MS = 4.0
F.CHUNK = 262144
F.CHECK_WAIT_S = 60
F.job = F.job or nil
F.loads = F.loads or {}
-- true inside the job's coroutine
function F.InJob()
    local j = F.job
    return j ~= nil and j.co ~= nil and coroutine.running() == j.co
end
-- the longest stretch of work between two yield points (the load line names it: a step that alone takes longer than a frame's budget)
local function stretch(j, now)
    local d = (now - (j.mark or now)) * 1000
    if d > (j.stretch or 0) then j.stretch, j.stretch_step = d, j.step end
    j.mark = now
end
-- the frame back once the budget is spent (a no-op outside the job, and while F.FinishJob runs it to its end)
function F.Yield()
    local j = F.job
    if not j or coroutine.running() ~= j.co then return end
    local now = SysTime()
    stretch(j, now)
    if j.sync then return end
    if (now - j.slice0) * 1000 >= j.budget then coroutine.yield() end
end
-- the frame back now (waiting for the module's thread or the disc)
local function job_wait()
    local j = F.job
    stretch(j, SysTime())
    coroutine.yield()
end
-- what the job is doing (the load line names the step of its worst frame)
local function job_step(fmt, ...)
    local j = F.job
    if j and coroutine.running() == j.co then
        stretch(j, SysTime())             -- (the work so far is the last step's)
        j.step = sformat(fmt, ...)
    end
end
F.JobStep = job_step
-- a skin's number among Sonic's skins (the log's "skin k/n of Sonic"), for the job's steps (numbers only)
function F.SkinNo(e)
    local k = K.IndexOf and K.IndexOf(e and e.id)
    return tonumber(k) or 0
end

-- a skin's name in a log line ([RS2.10]: by its folder when the name comes from a mod.ini)
function F.LogName(e)
    if type(e) ~= "table" then return "?" end
    local H = GSA1.SkinHud
    if H and H.LogName then return H.LogName(e) end
    if e.key_source and e.key_source.char_name == "mod" then return tostring(e.folder_name or e.id) end
    return tostring(e.title or e.id)
end
local function once(key, fmt, ...)
    if F.said[key] then return end
    F.said[key] = true
    log(fmt, ...)
end

-- the base's own name colour (Sonic's: feat/sh_upgrades.lua U.KIND_COLOR)
local function base_color(base)
    local U = GSA1.Upgrades
    local kind = 0
    for _, c in ipairs(GSA1.CHARACTERS or {}) do
        if c.name == base and not c.form then kind = c.kind end
    end
    return I.Hex(U and U.KIND_COLOR and U.KIND_COLOR[kind] or "") or "0053fa"
end

-- a skin's own setting over the global one (-1: as for every custom skin)
local function own(e, key, global)
    local v = P and P.SkinValue and P.SkinValue(e, key, -1) or -1
    if v == nil or v < 0 then return global end
    return v
end
function F.Colors(e) return own(e, "colors", cv.colors:GetInt()) ~= 0 end
function F.Stitch(e) return own(e, "stitch", cv.stitch:GetInt()) end
-- the feet (gsa1_skins_plant): 1 like Sonic's own, 2 always on the floor, 0 off; a value outside 0 .. 2 is the default's
function F.Plant()
    local v = cv.plant:GetInt()
    if v ~= 0 and v ~= 1 and v ~= 2 then return 1 end
    return v
end
-- the limbs' edges held (gsa1_skins_rims), as libsa1 can carry it out: false when the box is off, the stitch is off, or the module has no SKIN_ANIM_NO_RIMS
function F.RimsOn(e)
    local sup = gsa1 and gsa1.SUPER or {}
    return cv.rims:GetBool() and F.Stitch(e) ~= 0 and sup.SKIN_ANIM_NO_RIMS ~= nil
end
-- whether any custom skin is stitched: the global stitch on, or a skin's own Stitch row on (fix-gsa1, v-gsa1's LOW 10: the box's greying and the rims line's
-- "the stitch is off" followed the global stitch only, while a skin with its own Stitch row on still takes the box's value)
function F.AnyStitched()
    if cv.stitch:GetInt() ~= 0 then return true end
    for _, id in ipairs(K.ORDER or {}) do
        local e = K.SKINS[id]
        if e and e.custom and F.Stitch(e) ~= 0 then return true end
    end
    return false
end
function F.VoiceFollows(e) return own(e, "voice", cv.voice:GetInt()) ~= 0 end
function F.LifeOn(e) return own(e, "life", cv.life:GetInt()) ~= 0 end

-- 1.0.0-beta2 (beta 1c's part, plan100b2/1c D-1c-8): the module draws a custom skin's Super body, upgrade pieces, aura file and quills (its feature skin_file 2, libsa1's
-- SA1_API_SKIN_SUPER). Without it every new row is greyed and nothing of them is sent (beta 1b2's bytes)
function F.Has1c()
    local ft = gsa1 and gsa1.FEATURES
    return type(ft) == "table" and (tonumber(ft.skin_file) or 0) >= 2
end
-- the upgrade models (gsa1_skins_upgrades): 0 as each skin says, 1 only its own pieces, 2 none; a value outside 0 .. 2 is the default's
function F.Upgrades()
    local v = cv.upgrades:GetInt()
    if v ~= 0 and v ~= 1 and v ~= 2 then return 0 end
    return v
end
-- the Light Speed glow (gsa1_skins_aura 1): always a glow in the skin's shape (D6's shells), even with an aura model of its own
function F.AuraShells() return cv.aura:GetInt() == 1 end
-- the quills (D17; the owner's answer 38: off by default): the skin's own row (-1 as every custom skin, 1 sway, 0 still) over the global box
function F.QuillsOn(e) return own(e, "quills", cv.quills:GetInt()) == 1 end

-- SUPER SONIC ON A CUSTOM SKIN (gsa1_100_skins.md 3.12.2; plan100b2/1c D-1c-1, D-1c-3; the owner's answer 39: no Super Sonic files, no transformation)
-- whether libsa1's report names a Super Sonic body: true | false (it was checked and has none) | nil (not checked yet)
function F.SuperBody(e)
    local rep = type(e) == "table" and e.report
    if type(rep) ~= "table" then return nil end
    if (tonumber(rep.super_parts) or 0) > 0 then return true end
    for _, f in ipairs(type(rep.files) == "table" and rep.files or {}) do
        if type(f) == "table" and f.role == "super_body" then return true end
    end
    return false
end
-- the entry's super table from its report (3.12.5): { body, ball, told_body, told_ball, rise = { body, super } } (ball nil: the game's own golden Super ball), or false
function F.SuperOf(rep)
    if type(rep) ~= "table" then return false end
    local s = { rise = {} }
    for _, f in ipairs(type(rep.files) == "table" and rep.files or {}) do
        if type(f) == "table" then
            if f.role == "super_body" and not s.body then s.body, s.told_body, s.rise.super = tostring(f.name), f.told, tonumber(f.head_rise) end
            if f.role == "super_ball" and not s.ball then s.ball, s.told_ball = tostring(f.name), f.told end
            if f.role == "body" and not s.rise.body then s.rise.body = tonumber(f.head_rise) end
        end
    end
    if not s.body then return false end
    return s
end
-- why a custom skin does not turn Super now by the settings and the module alone (nil: none of them stops it; its files decide)
function F.SuperBlock(e)
    if not (type(e) == "table" and e.custom) then return "not a custom skin" end
    if not F.Has1c() then return "this G-SA1 module " .. F.NEEDS_B2 end
    if not cv.super:GetBool() then return "Options: Mods" end
    local tr = GetConVar and GetConVar("gsa1_super_transform")
    if tr and not tr:GetBool() then return "the Super transformation is off: Options: Super Sonic" end
    local sup = gsa1 and gsa1.SUPER
    if not (type(sup) == "table" and sup.GENERAL ~= nil and sup.CREATE_SKIN ~= nil) then return "this module has no General form" end
    return nil
end
function F.SuperWanted(e) return F.SuperBlock(e) == nil end
-- 3.12.2: a custom skin turns Super when its settings and the module allow it and libsa1's report names its Super Sonic body (feat/cl_super.lua S.Extras asks this at every create)
function K.TurnsSuper(e) return F.SuperWanted(e) and F.SuperBody(e) == true end
-- the words: the created line, the Super Sonic page's line, self-check 4
function F.SuperWords(e)
    if F.SuperBody(e) == false then return "does not turn Super: it has no Super Sonic files" end
    local b = F.SuperBlock(e)
    if b then return "does not turn Super (" .. b .. ")" end
    if F.SuperBody(e) == nil then return "turns Super once its files are checked, if it has Super Sonic files" end
    return "turns Super with its own Super Sonic body"
end

-- THE LISTING ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- the files and folders of a DATA folder, each name by the folder-name rule, sorted (lower case, then bytes); bad names counted
local function list(dir, max)
    if not (file and file.Find) then return {}, {}, 0 end
    local ok, files, dirs = pcall(file.Find, dir .. "/*", "DATA")
    F.Yield()
    if not ok then return {}, {}, 0 end
    local fo, dout, bad = {}, {}, 0
    for _, n in ipairs(files or {}) do
        if I.SafeName(n, 255) then fo[#fo + 1] = n else bad = bad + 1 end
    end
    for _, n in ipairs(dirs or {}) do
        if I.SafeName(n) then dout[#dout + 1] = n else bad = bad + 1 end
    end
    fo, dout = I.Sorted(fo), I.Sorted(dout)
    if max then
        while #fo > max do fo[#fo] = nil end
        while #dout > max do dout[#dout] = nil end
    end
    return fo, dout, bad
end
F.List = list
local function fsize(path)
    local ok, s = pcall(file.Size, path, "DATA")
    F.Yield()
    return ok and tonumber(s) or -1
end
local function ftime(path)
    if not file.Time then return 0 end
    local ok, t = pcall(file.Time, path, "DATA")
    F.Yield()
    return ok and tonumber(t) or 0
end
local function find_ci(names, want)
    for _, n in ipairs(names) do
        if slower(n) == want then return n end
    end
    return nil
end

-- the model files of a skin folder: every *.sa1mdl (any case) at most I.CAPS.model_levels below it, at most I.CAPS.folder_entries looked at a folder ({ rel, size, time }, sorted); lines for the skipped
function F.FindModels(folder)
    local C = I.CAPS
    local out, skipped = {}, {}
    local function walk(rel, depth)
        local dir = rel == "" and folder or (folder .. "/" .. rel)
        local files, dirs = list(dir, C.folder_entries)
        for _, n in ipairs(files) do
            if string.match(slower(n), "%.sa1mdl$") then out[#out + 1] = { rel = rel == "" and n or (rel .. "/" .. n) } end
        end
        if depth < C.model_levels then
            for _, d in ipairs(dirs) do walk(rel == "" and d or (rel .. "/" .. d), depth + 1) end
        end
    end
    walk("", 0)
    table.sort(out, function(a, b) return I.Less(a.rel, b.rel) end)
    return out, skipped
end

-- each model file's size and first 8 bytes (I.ModelHead): the usable ones, with a line for each skipped
local function check_models(e, models)
    local C = I.CAPS
    local good, lines, total = {}, {}, 0
    for _, m in ipairs(models or {}) do
        local path = e.folder .. "/" .. m.rel
        local size = tonumber(m.size) or fsize(path)
        m.size, m.time = size, m.time or ftime(path)
        if #good >= C.model_files then
            lines[#lines + 1] = sformat("%s: more than %d model files: not used", m.rel, C.model_files)
        elseif size < 0 then
            lines[#lines + 1] = sformat("%s: not found", m.rel)
        elseif size > C.model_file_bytes then
            lines[#lines + 1] = sformat("%s: %d bytes (the most is %d a file): not used", m.rel, size, C.model_file_bytes)
        elseif total + size > C.model_total_bytes then
            lines[#lines + 1] = sformat("%s: the skin's model files would pass %d bytes: not used", m.rel, C.model_total_bytes)
        else
            local head, why = I.ReadHead(e.folder, m.rel, 8, e.never)
            F.Yield()
            local ok, why2 = false, why
            if head then ok, why2 = I.ModelHead(head) end
            if ok then
                good[#good + 1] = m
                total = total + size
            else
                lines[#lines + 1] = sformat("%s: %s: not used", m.rel, tostring(why2))
            end
        end
    end
    return good, lines, total
end

-- the HUD pictures a skin.ini names (name, plate, life): whether each is there and, if so, a picture G-SA1 reads by its header (e.pic_bad[which] = why, for feat/cl_skinhud.lua's H.Want)
local function hud_pictures(e)
    local bad, there = {}, {}
    for which, key in pairs({ name = "name_tex_location", plate = "nameplate_tex_location", life = "life_icon_location" }) do
        local loc = e[key]
        local rel = type(loc) == "string" and I.Path(loc, { max = I.CAPS.location_bytes }) or nil
        if rel then
            local size = fsize(e.folder .. "/" .. rel)
            if size >= 0 then
                there[which] = true
                if size > I.CAPS.picture_bytes then
                    bad[which] = sformat("is %d bytes (the most is %d)", size, I.CAPS.picture_bytes)
                else
                    local head = I.ReadHead(e.folder, rel, 4096, e.never)
                    F.Yield()
                    local w, h = I.PictureSize(head or "")
                    if not w then
                        bad[which] = "is not a PNG or JPEG picture G-SA1 reads"
                    elseif w > I.CAPS.picture_side or h > I.CAPS.picture_side then
                        bad[which] = sformat("is %d x %d (the most is %d a side)", w, h, I.CAPS.picture_side)
                    end
                end
            end
        end
    end
    e.pic_bad, e.pic_there = bad, there
end

-- ONE SKIN FOLDER (run inside its own pcall by F.Scan): the entry, or nil, why (nil, nil: an empty folder, silent) --------------------------------------------------------------------------------------
function F.ReadFolder(info)
    local folder = info.folder
    local files, dirs = list(folder, 512)
    local names = { files = files, folders = dirs }
    if #files == 0 and #dirs == 0 then return nil, nil end
    local ini_name, mod_name = find_ci(files, "skin.ini"), find_ci(files, "mod.ini")
    local e = { folder = folder, folder_name = info.folder_name, char_folder = info.char_folder, base = info.base, id = info.id, names = names,
                has_ini = ini_name ~= nil, has_modini = mod_name ~= nil, kind = "ini" }
    if ini_name then
        local size = fsize(folder .. "/" .. ini_name)
        if size > I.CAPS.ini_bytes then return nil, sformat("skin.ini is %d bytes (the most is %d)", size, I.CAPS.ini_bytes) end
        local bytes, why = I.Read(folder, ini_name, I.CAPS.ini_bytes)
        if not bytes then return nil, "skin.ini: " .. tostring(why) end
        local p, why2 = I.Parse(bytes)
        if not p then return nil, tostring(why2) end
        e.ini, e.ini_bytes, e.ini_file = p, bytes, ini_name
    end
    local claimed = false
    local SM = GSA1.SkinsMod
    if SM and SM.Claims and SM.Claims(names, e) then
        local got, why = SM.Read(folder, names, e)
        if not got then return nil, tostring(why or "the Mod Loader reader refused it") end
        claimed = true
        e.kind = "modloader"
    end
    if not claimed and not ini_name then
        if mod_name then
            if SM then return nil, "a Mod Loader mod: reading them is off (Q menu > Options > G-SA1 > Mods)" end
            if F.loading then return nil, F.PENDING_MOD end          -- (the reader's file loads after this one: read again one frame later, no line now)
            return nil, "a Mod Loader mod: this version's Mod Loader reader is not loaded"
        end
        return nil, "no skin.ini or mod.ini"
    end
    -- the models: the branch's list (a Mod Loader mod's data INI) or every *.sa1mdl of the folder
    local models = e.models
    if type(models) ~= "table" then models = F.FindModels(folder) end
    local good, lines, total = check_models(e, models)
    e.models, e.model_lines, e.model_bytes = good, lines, total
    if #good == 0 then return nil, "no usable model file" .. (#lines > 0 and (" (" .. lines[1] .. ")") or "") end
    return e
end

-- the per-skin settings (the Mods page's rows; P.SkinConVar: gsa1_skin_<id>_<key>), made when the skin is registered so a saved value is there
local function skin_cvars(e)
    if not (P and P.SkinConVar) then return end
    local where = tostring(e.char_folder) .. "/" .. tostring(e.folder_name)
    P.SkinConVar(e, "on", 1, "G-SA1: the custom skin " .. where .. " is on (Character Select, followers, the console)", 0, 1)
    P.SkinConVar(e, "stitch", -1, "G-SA1: " .. where .. ": stitch (-1 as every custom skin, 1 like Sonic's welds, 2 halfway, 0 off)", -1, 2)
    P.SkinConVar(e, "colors", -1, "G-SA1: " .. where .. ": glow and trail colours (-1 as every custom skin, 1 its own, 0 the game's)", -1, 1)
    P.SkinConVar(e, "voice", -1, "G-SA1: " .. where .. ": voice (-1 as every custom skin, 1 its skin.ini's voice line, 0 Sonic's voice)", -1, 1)
    P.SkinConVar(e, "name", 0, "G-SA1: " .. where .. ": name picture (0 as its skin.ini says, 1 made by G-SA1, 2 your own picture)", 0, 2)
    P.SkinConVar(e, "platepic", 0, "G-SA1: " .. where .. ": nameplate picture (0 as its skin.ini says, 1 made by G-SA1, 2 your own picture)", 0, 2)
    P.SkinConVar(e, "life", -1, "G-SA1: " .. where .. ": life icon (-1 as every custom skin, 1 its own, 0 the game's)", -1, 1)
    -- 1.0.0-beta2 (plan100b2/1c section 10; the owner's answer 38): the skin's own quills row
    P.SkinConVar(e, "quills", -1, "G-SA1: " .. where .. ": quills (-1 as every custom skin, 1 sway like Sonic's, 0 still)", -1, 1)
    if e.kind == "modloader" then P.SkinConVar(e, "plate", 0, "G-SA1: " .. where .. ": nameplate text (0 BY and the mod's author, 1 the skin's own name)", 0, 1) end
end

-- the fields the per-skin settings decide (at registration and on each change): the voice, the name pictures, on / off, the plate text
function F.ApplySettings(e)
    e.voice = not (F.VoiceFollows(e) and e.ini_voice == false)
    local function pic(key, ini)
        local v = P and P.SkinValue and P.SkinValue(e, key, 0) or 0
        if v == 1 then return true end
        if v == 2 then return false end
        return ini
    end
    e.auto_generate_name = pic("name", e.ini_auto_generate_name)
    e.auto_generate_nameplate = pic("platepic", e.ini_auto_generate_nameplate)
    e.off = (P and P.SkinValue and P.SkinValue(e, "on", 1) or 1) == 0
    e.upgrade_model_compatibility = F.UpgradeClass(e)       -- (1.0.0-beta2: gsa1_skins_upgrades lowers the circle's class at once)
    if e.kind == "modloader" and e.fields then
        local plate_by_name = (P and P.SkinValue and P.SkinValue(e, "plate", 0) or 0) == 1
        if e.key_source and e.key_source.char_nameplate ~= "skin.ini" then
            local fm = e.from_mod and I.CleanText(type(e.from_mod.char_nameplate) == "string" and e.from_mod.char_nameplate or nil, I.CAPS.text_bytes)
            if plate_by_name or not fm or fm == "" then
                e.char_nameplate = e.char_name
                e.key_source.char_nameplate = "default"
            else
                e.char_nameplate = fm
                e.key_source.char_nameplate = "mod"
            end
        end
    end
end

-- the upgrade circle's class (keys 5, 3.9.4): what libsa1's report says the skin draws (the skin.ini's word goes to libsa1 as upgrade_compat and decides there: the owner's answer 37); red
-- while checking. e.ini_upgrades keeps the file's word for the list and the log (r1b-fix-gsa1: r1b-verify-gsa1's fail 8, a skin.ini full / partial showed green / yellow over nothing drawn).
-- 1.0.0-beta2 (beta 1c's part, R-U2): libsa1 draws the pieces and its report's upgrades_drawn says with which word; gsa1_skins_upgrades lowers it (1: only the skin's own pieces, so a
-- "full" counts its own ring and shoes; 2: none). A module before skin_file 2 has its libsa1 report none (beta 1b2's red)
function F.UpgradeClass(e)
    local rep = e.report
    local d = type(rep) == "table" and rep.upgrades_drawn or nil
    if d ~= "full" and d ~= "partial" and d ~= "none" then return "none" end
    if not F.Has1c() then return d end
    local u = F.Upgrades()
    if u == 2 then return "none" end
    if u == 1 and d == "full" then
        local mine = {}
        for _, w in ipairs(type(rep.upg_own) == "table" and rep.upg_own or {}) do mine[w] = true end
        local n = (mine.ring and 1 or 0) + (mine.shoes and 1 or 0)
        return n == 2 and "full" or (n == 1 and "partial" or "none")
    end
    return d
end
local CIRCLE = { full = "green", partial = "yellow", none = "red" }
-- the upgrades' words (the listed line, the Mods page's read-out)
function F.UpgradeWords(e)
    if not F.Has1c() then return "this G-SA1 module draws no upgrade piece on a custom skin: it " .. F.NEEDS_B2 end
    local u = F.Upgrades()
    if u == 2 then return "no upgrade pieces on custom skins: Options: Mods" end
    local how = u == 1 and "only its own pieces (Options: Mods)" or "its own pieces, and the game's where they fit"
    local d = type(e) == "table" and type(e.report) == "table" and e.report.upgrades_drawn or nil
    if d == nil then return how .. "; checking" end
    return how .. "; libsa1 draws them as " .. tostring(d)
end

-- an entry from its folder's step: the merge, the checks, the identity, the fields, the functions (nil, why: refused)
function F.Finish(e)
    local base = { skin_for = e.base, folder_name = e.folder_name, color = base_color(e.base), plate_from = "author" }
    local fields, src = I.Merge(e.ini, e.from_mod, base)
    if fields.skin_for ~= e.base then
        return nil, sformat("skin_for says %s but the folder is under %s", tostring(fields.skin_for), tostring(e.char_folder))
    end
    local be = K.BaseEntry(e.base)
    if not be or be.kind ~= 0 then return nil, "only Sonic can wear a skin in 1.0.0" end
    e.fields, e.key_source = fields, src
    for _, row in ipairs(I.KEYS) do e[row.key] = fields[row.key] end
    -- the title (lists, and every generic log line such as "<title> spawned at ..."): the name, but a name from a mod.ini by the folder's name ([RS2.10]: a mod's text reaches only the screen,
    -- through char_name's picture on Character Select and the Mods page)
    e.title = (src.char_name == "mod") and tostring(e.folder_name) or fields.char_name
    e.ini_upgrades = fields.upgrade_model_compatibility
    e.ini_voice = nil
    if src.voice ~= "default" then e.ini_voice = fields.voice end      -- (true / false as the file says; nil: no line)
    e.ini_auto_generate_name, e.ini_auto_generate_nameplate = fields.auto_generate_name, fields.auto_generate_nameplate
    e.glow_off = fields.glow_color == "000000"
    e.trail_nohue = fields.trail_color ~= nil and not I.HasHue(fields.trail_color)
    e.custom, e.source, e.base_kind = true, "file", 0
    e.option_keys = {}                 -- no row of its own in the Character page's block 178 (feat/cl_skins.lua K.BuildOptions)
    -- THE IDENTITY (3.8): skin.ini, the mod's own files (hash_extra) and each model file's path, size and time; never the pictures (T10)
    local parts = { e.ini_bytes or "", tostring(e.hash_extra or "") }
    for _, m in ipairs(e.models) do parts[#parts + 1] = sformat("%s|%d|%d", m.rel, tonumber(m.size) or -1, tonumber(m.time) or 0) end
    local h, how = I.Hash8(table.concat(parts, "\n"))
    e.identity, e.hash_kind = "file:" .. e.base .. "/" .. e.id .. "#" .. h, how
    e.anim_value, e.describe, e.prepare = F.AnimValue, F.Describe, F.Prepare
    e.upgrade_model_compatibility = F.UpgradeClass(e)
    hud_pictures(e)
    skin_cvars(e)
    F.ApplySettings(e)
    return e
end

-- THE SCAN -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- the names a custom skin may not take (every character, alias and built-in skin)
local function reserved()
    local r = {}
    for _, c in ipairs(GSA1.CHARACTERS or {}) do
        if not c.custom then r[c.name] = true end
    end
    for a, to in pairs(GSA1.CHARACTER_ALIASES or {}) do
        local e = K.SKINS[to]
        if not (e and e.custom) then r[a] = true end
    end
    return r
end

function F.Scan(why)
    -- a look while the load's job runs (fix-gsa1; v-gsa1's LOW 4: the first version finished the whole job in that frame, every check waited on the module's
    -- thread, then looked again: 0.3-1 s on the owner's folders). Now it costs one look, as in beta 1b: the job's own look, when it is under way, is finished
    -- in this frame and is this look (F.FinishScan); a job already checking goes on with what this look queues, a step a frame, and a check under way when
    -- this look ran is kept for its skin (job_body)
    local jb = F.job
    if jb and not F.InJob() then
        if jb.scan and not jb.scanned then
            F.FinishScan("a look in the skins folder (" .. tostring(why) .. ")")
            if jb.scanned and jb.scan_result ~= nil then return jb.scan_result end
        end
        jb.looks_beside = (jb.looks_beside or 0) + 1
    end
    local t0 = SysTime()
    F.stats.scans = F.stats.scans + 1
    if F.InJob() then F.job.scans = (F.job.scans or 0) + 1 end
    local old = {}
    for _, id in ipairs(K.ORDER) do
        local e = K.SKINS[id]
        if e and e.custom then old[id] = e end
    end
    local found, n_new, n_changed, n_gone = {}, 0, 0, 0
    if not cv.custom:GetBool() then
        local left = 0
        for id in pairs(old) do
            K.Unregister(id)
            left = left + 1
        end
        F.found, F.queue = {}, {}
        F.lastSignature = F.QuickSignature()
        if left > 0 or why ~= "load" then log("custom skins off: %d left the lists; your character keeps its look until you switch", left) end
        return "off"
    end
    local C = I.CAPS
    local _, chars = list(ROOT, C.character_folders)
    local taken = reserved()
    local counts = { chars = {}, builtin = 0, ini = 0, mod = 0, other = 0, files = 0, bytes = 0, folders = 0 }
    local per_base = {}
    local entries = {}
    for _, cname in ipairs(chars) do
        local base = I.BASES[string.gsub(slower(cname), "[^a-z0-9]", "")]
        if not base then
            once("char_" .. cname, "%s/%s: not a character folder (sonic, miles, knuckles, amy, big, gamma, eggman, tikal): skipped", ROOT, cname)
        else
            counts.chars[#counts.chars + 1] = cname
            local _, skins = list(ROOT .. "/" .. cname, C.skin_folders)
            for _, sname in ipairs(skins) do
                local folder = ROOT .. "/" .. cname .. "/" .. sname
                counts.folders = counts.folders + 1
                if counts.folders > C.skin_folders then break end
                if I.IsBuiltinFolder(sname) then
                    counts.builtin = counts.builtin + 1
                else
                    local row = { folder = folder, folder_name = sname, char_folder = cname, base = base }
                    if F.erred[folder] then
                        row.status, row.why = "refused", "G-SA1 error (" .. F.erred[folder] .. "): not read again this session"
                    else
                        local id = I.IdOf(sname, function(x) return taken[x] == true end)
                        job_step("the scan, folder %d", counts.folders)
                        local ok, e, why = pcall(function()
                            local got, w = F.ReadFolder({ folder = folder, folder_name = sname, char_folder = cname, base = base, id = id })
                            if not got then return nil, w end
                            return F.Finish(got)
                        end)
                        if not ok then
                            local where = string.match(tostring(e), "([%w_/%.]+%.lua:%d+)") or tostring(e)
                            F.erred[folder] = where
                            row.status, row.why = "refused", "G-SA1 error (" .. where .. ")"
                            log("%s refused: G-SA1 error (%s)", folder, tostring(e))
                        elseif not e then
                            if why ~= nil then row.status, row.why = "refused", why else row = nil end
                        else
                            per_base[base] = (per_base[base] or 0) + 1
                            if per_base[base] > C.skins_per_character then
                                row.status, row.why = "refused", sformat("more than %d skins for one character", C.skins_per_character)
                            else
                                taken[id] = true
                                row.entry, row.id, row.kind = e, id, e.kind
                                entries[#entries + 1] = row
                                if e.kind == "modloader" then counts.mod = counts.mod + 1 else counts.ini = counts.ini + 1 end
                                counts.files, counts.bytes = counts.files + #e.models, counts.bytes + (e.model_bytes or 0)
                            end
                        end
                        if row and row.status == "refused" then counts.other = counts.other + 1 end
                    end
                    if row then found[#found + 1] = row end
                end
            end
        end
    end
    -- registration, in the scan's order (every custom skin out first, so a folder added later still takes its sorted place on Character Select): a skin whose identity did not change keeps
    -- its state (its check, its load)
    for id in pairs(old) do K.Unregister(id) end
    local seen = {}
    for _, row in ipairs(entries) do
        local e = row.entry
        local prev = old[e.id]
        if prev and prev.identity == e.identity and prev.folder == e.folder then
            for _, k in ipairs({ "report", "checked", "checking", "broken", "waiting", "loaded", "said", "items_out", "super" }) do e[k] = prev[k] end
            e.upgrade_model_compatibility = F.UpgradeClass(e)
        else
            if prev then n_changed = n_changed + 1 else n_new = n_new + 1 end
            e.checking = true
            if prev and prev.loaded and gsa1 and gsa1.SkinRelease and not F.Worn(prev) then pcall(gsa1.SkinRelease, prev.identity) end
        end
        if not e.checked then F.queue[#F.queue + 1] = e end
        local ok, err = pcall(K.Register, e.id, e)
        if not ok or err ~= true then
            local w = ok and (K.why[e.id] or "refused by the registry") or tostring(err)
            row.status, row.why, row.entry = "refused", w, nil
        else
            seen[e.id] = true
            if not prev or prev.identity ~= e.identity then row.say = true end
        end
    end
    for id, e in pairs(old) do
        if not seen[id] then
            n_gone = n_gone + 1
            if e.loaded and gsa1 and gsa1.SkinRelease and not F.Worn(e) then pcall(gsa1.SkinRelease, e.identity) end
        end
    end
    F.found = found
    for _, row in ipairs(entries) do
        if row.say and row.entry then F.LogFound(row.entry) end
        row.say = nil
    end
    if F.HookSkinConVars then F.HookSkinConVars() end
    job_step("the scan's signature")
    F.lastSignature = F.QuickSignature(F.InJob() and F.Yield or nil)
    local ms = (SysTime() - t0) * 1000
    local cnames = #counts.chars > 0 and (" (" .. table.concat(counts.chars, ", ") .. ")") or ""
    log("looked in garrysmod/data/gsa1/skins (%s): %d character folder%s%s, %d skin folders (%d built-in picture folders, %d skin.ini skins, %d Mod Loader mods, %d refused), "
        .. "%d model files (%d bytes) in %.1f ms", tostring(why or "load"), #counts.chars, #counts.chars == 1 and "" or "s", cnames, counts.folders, counts.builtin, counts.ini, counts.mod,
        counts.other, counts.files, counts.bytes, ms)
    F.pending = false
    for _, row in ipairs(found) do
        if row.why == F.PENDING_MOD then F.pending = true end
        if row.status == "refused" and row.why ~= F.PENDING_MOD then once("refused_" .. row.folder .. "_" .. tostring(row.why), "%s/%s refused: %s", row.char_folder, row.folder_name, tostring(row.why)) end
    end
    if why ~= "load" then log("looked again (%s): %d new, %d changed, %d gone", tostring(why), n_new, n_changed, n_gone) end
    if #entries > 0 then
        -- (1.0.0-beta2: what this module draws on a custom skin, once a session for each answer)
        if F.Has1c() then
            once("parts_b2", "custom skins in this version: Super Sonic with its own Super Sonic files, the upgrade pieces as each skin.ini says, its own aura model and the quill sway "
                .. "(Super %s, upgrades %d, glow %d, quills %d: Q menu > Options > G-SA1 > Mods)", cv.super:GetBool() and "on" or "off", F.Upgrades(), cv.aura:GetInt(), cv.quills:GetInt())
        else
            once("parts_b1", "custom skins in this version: the plain parts only: Super Sonic, the upgrade pieces, the aura model and the quill sway on a custom skin need the 1.0.0-beta2 "
                .. "module (module %s)", tostring(gsa1 and gsa1.VERSION or "?"))
        end
    end
    if P and P.Refresh then P.Refresh("the scan") end
    return sformat("%d new, %d changed, %d gone", n_new, n_changed, n_gone)
end
function F.Rescan(why) return F.Scan(why or "look again") end

-- the quick look when Character Select opens (3.9.2 "When": sizes and times, F.QuickSignature); a change reads the skins again. feat/cl_charselect.lua stays byte for byte (select T8): its
-- S.Open is wrapped here, once
function F.QuickLook(why)
    local sig = F.QuickSignature()
    if F.lastSignature ~= nil and sig == F.lastSignature then return false end
    F.Scan(why or "a quick look")
    return true
end
do
    local S = GSA1.CharSelect
    if S and S.Open and not S.gsa1SkinsOpen then
        local open = S.Open
        S.gsa1SkinsOpen = open
        S.Open = function(how, ...)
            if not S.st then pcall(F.QuickLook, "Character Select opened") end
            return open(how, ...)
        end
    end
end

-- THE CHEAP LOOK (the Mods page's, answer 40, and Character Select's quick look, 3.9.2 "sizes and times"): the character and skin folder names; in each skin folder the name, size and time of
-- every file and the name of every folder down to I.CAPS.model_levels below it (models/no_unite/, textures/<set>/), at most 512 entries in the skin folder itself and I.CAPS.folder_entries in
-- each folder below, at most F.LOOK_NAMES names a look in all; and the known model files' sizes and times (a Mod Loader data INI's may lie deeper). file.Find, file.Size and file.Time only: NO
-- FILE IS OPENED. The built-in skins' picture folders (beta 1a writes their hud/ itself) are named, not walked. r1b-fix-gsa1 (r1b-verify-gsa1's fail 3): the first version took
-- the top-level files' sizes only, so a skin.ini edited to the same size, a picture added to a textures folder that was there, a model replaced by one of the same size and a model added
-- under a subfolder were not seen. file.Time is in seconds: a second edit of the same size within the same second shows at the next change (or "Look in the skins folder again").
-- yield (nil, or a function): called after each folder listed and each file asked, so the Mods page spreads one look over frames (cl_modspage.lua P.LOOK_BUDGET_MS);
-- Character Select's quick look and the scan take it in one piece
F.LOOK_NAMES = 4096
function F.QuickSignature(yield)
    if not cv.custom:GetBool() then return "off" end
    local C = I.CAPS
    local t0 = SysTime()
    local parts, names = {}, 0
    local by_folder = {}
    for _, id in ipairs(K.ORDER) do
        local x = K.SKINS[id]
        if x and x.custom and type(x.folder) == "string" then by_folder[x.folder] = x end
    end
    local _, chars = list(ROOT, C.character_folders)
    for _, c in ipairs(chars) do
        parts[#parts + 1] = "c:" .. c
        local _, skins = list(ROOT .. "/" .. c, C.skin_folders)
        for _, s in ipairs(skins) do
            local folder = ROOT .. "/" .. c .. "/" .. s
            local t, seen = { "s:" .. s }, {}
            local function walk(rel, depth)
                local dir = rel == "" and folder or (folder .. "/" .. rel)
                local files, dirs = list(dir, depth == 0 and 512 or C.folder_entries)
                if yield then yield() end
                for _, f in ipairs(files) do
                    if names >= F.LOOK_NAMES then
                        t[#t + 1] = "..."
                        return
                    end
                    names = names + 1
                    local p = rel == "" and f or (rel .. "/" .. f)
                    seen[slower(p)] = true
                    t[#t + 1] = p .. "=" .. fsize(folder .. "/" .. p) .. "@" .. ftime(folder .. "/" .. p)
                    if yield then yield() end
                end
                for _, d in ipairs(dirs) do
                    if names >= F.LOOK_NAMES then
                        t[#t + 1] = "..."
                        return
                    end
                    names = names + 1
                    local p = rel == "" and d or (rel .. "/" .. d)
                    t[#t + 1] = p .. "/"
                    if depth < C.model_levels then walk(p, depth + 1) end
                end
            end
            if not I.IsBuiltinFolder(s) then walk("", 0) end
            local e = by_folder[folder]
            for _, m in ipairs(e and e.models or {}) do       -- (only those the walk did not reach: deeper, or past a folder's cap)
                if not seen[slower(m.rel)] then t[#t + 1] = m.rel .. "=" .. fsize(folder .. "/" .. m.rel) .. "@" .. ftime(folder .. "/" .. m.rel) end
            end
            parts[#parts + 1] = table.concat(t, ";")
        end
    end
    F.lookNames, F.lookMs = names, (SysTime() - t0) * 1000
    return table.concat(parts, "\n")
end

-- the found and listed lines of a new skin (5's "Found" and "Listed")
function F.LogFound(e)
    local name = F.LogName(e)
    local where = tostring(e.char_folder) .. "/" .. tostring(e.folder_name)
    if e.ini then
        local p = e.ini
        local nk = 0
        for _ in pairs(p.given) do nk = nk + 1 end
        local function ga(k) return p.given[k] and "given" or "absent" end
        log("found %s: skin.ini %d lines, %d keys (voice %s, glow_color %s, trail_color %s, super_glow %s), %d lines of plain words, %d unknown keys, %d notes; %d model files, %d bytes; "
            .. "textures folder: %s", where, p.nlines, nk, ga("voice"), ga("glow_color"), ga("trail_color"), ga("super_glow"), p.prose, p.unknown, #p.notes + p.more_notes, #e.models,
            e.model_bytes or 0, find_ci(e.names.folders, "textures") and "yes" or "no")
        for i, n in ipairs(p.notes) do
            if i > 8 then
                log("%s: ... and %d more notes (Q menu > Options > G-SA1 > Mods)", where, #p.notes - 8 + p.more_notes)
                break
            end
            log("%s: skin.ini line %d: %s", where, n.line, n.text)
        end
    end
    for _, l in ipairs(e.model_lines or {}) do log("%s: %s", where, l) end
    local H = GSA1.SkinHud
    -- (the texts drawn, so a name or plate from a mod.ini is counted in its own bytes: [RS2.10]; r1b-fix-gsa1, r1b-verify-gsa1's fail 5: the folder's name was counted, and "plate plate ...")
    local title = (H and H.LogText) and H.LogText(e, "name", e.char_name or e.title) or ("\"" .. tostring(e.title) .. "\"")
    local plate = (H and H.LogText) and H.LogText(e, "plate", e.char_nameplate) or ("\"" .. tostring(e.char_nameplate) .. "\"")
    if string.sub(plate, 1, 6) ~= "plate " then plate = "plate " .. plate end
    local k, n = K.IndexOf(e.id)
    local srcs = {}
    for _, s in ipairs({ "skin.ini", "mod", "default" }) do
        local c = 0
        for _, v in pairs(e.key_source) do if v == s then c = c + 1 end end
        if c > 0 then srcs[#srcs + 1] = sformat("%d from %s", c, s == "mod" and "the mod" or (s == "default" and "defaults" or s)) end
    end
    log("%s is %s (console name %s), skin %d/%d of Sonic; %s, colour %s; voice %s; glow %s; trails %s; glow while Super %s; upgrades %s (%s), the upgrade circle %s (%s); keys %s; "
        .. "identity %s (%s)", where, title, e.id, k, n, plate, tostring(e.char_color), F.VoiceWords(e), F.GlowWords(e), F.TrailWords(e), F.SuperGlowWords(e), tostring(e.ini_upgrades),
        e.key_source.upgrade_model_compatibility == "skin.ini" and "skin.ini" or "found", CIRCLE[e.upgrade_model_compatibility] or "red", F.UpgradeWords(e), table.concat(srcs, ", "),
        string.sub(e.identity, -8), tostring(e.hash_kind))
    if e.trail_nohue then log("%s: trail_color has no hue (a grey): the trails can only change hue, so they stay the game's blue", where) end
end

function F.VoiceWords(e)
    if e.voice then return (e.ini_voice == false) and "Sonic's (Options)" or "Sonic's" end
    return "off (voice=false)"
end
function F.GlowWords(e)
    if not e.glow_color then return "the game's" end
    if not F.Colors(e) then return "the game's (Options)" end
    if e.glow_off then return "none (glow_color=000000)" end
    return "its colour " .. e.glow_color
end
-- the owner's answer 52 (rounds plan 14.1bu): skin.ini super_glow, the glow's colour while the skin is Super; absent: the Super form's own glow (gold with the golden Light Speed charge)
function F.SuperGlowWords(e)
    if F.Colors(e) and e.glow_off then return "none (glow_color=000000)" end
    if not F.SuperGlowRgb(e) then return "the Super form's own" end
    if not F.Has1c() then return "its super_glow " .. e.super_glow .. " (this G-SA1 module " .. F.NEEDS_B2 .. ")" end
    if not F.Colors(e) then return "the game's (Options)" end
    return "its super_glow " .. e.super_glow
end
function F.TrailWords(e)
    if not e.trail_color then return "the game's" end
    if e.trail_nohue then return "the game's (trail_color is a grey)" end
    if not F.Colors(e) then return "the game's (Options)" end
    local _, h = I.HasHue(e.trail_color)
    return sformat("hue %d (trail_color %s)", math.floor((h or 0) + 0.5), e.trail_color)
end

-- whether anything wears the skin now (your character, a follower)
function F.Worn(e)
    for _, C in ipairs(K.Worn and K.Worn() or {}) do
        if C.skin == e or (C.skin and C.skin.identity == e.identity) then return true end
    end
    return false
end

-- THE RENDER OPTION (3.9.7, 3.9.8): the whole sum, each new bit only when the module names it (no number is guessed: RS.1's lesson) ----------------------------------------------------------------------
function F.AnimValue(e)
    local sup = gsa1 and gsa1.SUPER or {}
    local colors = F.Colors(e)
    local v = 0
    if not (colors and e.glow_off) then v = v + (sup.SKIN_ANIM_GLOW or 4) end
    -- (1.0.0-beta2, the owner's answer 52: a skin with a super_glow and no glow_color sends no GLOW_GAME while its colours are on, with the module's skin_file 2: GLOW_GAME would
    -- also hold the Super pair's glow in the passes' own colours (READ libsa1 sa1_skin_file.c sk_glow_state); its normal form keeps the game's colours by its glow_color of 0)
    local sg_own = colors and e.glow_color == nil and F.Has1c() and F.SuperGlowRgb(e) ~= nil
    if (e.glow_color == nil or not colors) and not sg_own and sup.SKIN_ANIM_GLOW_GAME then v = v + sup.SKIN_ANIM_GLOW_GAME end
    if e.trail_color and not e.trail_nohue and colors and sup.SKIN_ANIM_TRAIL then v = v + sup.SKIN_ANIM_TRAIL end
    -- the feet (1.0.0-beta1b2): 1 like Sonic's own is libsa1's default (no bit); 2 adds PLANT_FLOOR only when the module names it (an older module's plant is
    -- its own floor rule, so 2 then sends what 1 sends); 0 adds NO_PLANT (16 without the name: beta 1a's number, which every module since has had)
    local plant = F.Plant()
    if plant == 0 then v = v + (sup.SKIN_ANIM_NO_PLANT or 16) end
    if plant == 2 and sup.SKIN_ANIM_PLANT_FLOOR then v = v + sup.SKIN_ANIM_PLANT_FLOOR end
    local st = F.Stitch(e)
    if st == 0 and sup.SKIN_ANIM_NO_STITCH then v = v + sup.SKIN_ANIM_NO_STITCH end
    if st == 2 and sup.SKIN_ANIM_STITCH_HALF then v = v + sup.SKIN_ANIM_STITCH_HALF end
    -- the limbs' edges (1.0.0-beta1b2): off adds NO_RIMS, only while the stitch is on (NO_STITCH turns everything off) and only when the module names it
    if st ~= 0 and not cv.rims:GetBool() and sup.SKIN_ANIM_NO_RIMS then v = v + sup.SKIN_ANIM_NO_RIMS end
    -- 1.0.0-beta2 (beta 1c's part; plan100b2/1c 4.4): the upgrade field (gsa1_skins_upgrades 1 or 2 in bits 22-23), D6's shells over an aura model (gsa1_skins_aura 1) and the quill
    -- sway (the skin's own row, else gsa1_skins_quills: answer 38's positive bit), each only with the module's skin_file 2 and only when it names the bit. SUPER_OWN is never sent
    -- (answer 39, D-1c-1)
    if F.Has1c() then
        local u = F.Upgrades()
        if u ~= 0 and sup.SKIN_ANIM_UPG_SHIFT and sup.SKIN_ANIM_UPG_MASK then v = v + u * 2 ^ sup.SKIN_ANIM_UPG_SHIFT end
        if F.AuraShells() and sup.SKIN_ANIM_AURA_SHELLS then v = v + sup.SKIN_ANIM_AURA_SHELLS end
        if F.QuillsOn(e) and sup.SKIN_ANIM_QUILLS then v = v + sup.SKIN_ANIM_QUILLS end
    end
    return v
end
local STITCH_WORDS = { [0] = "not stitched (Options)", [1] = "stitched like Sonic's welds", [2] = "stitched halfway" }
F.STITCH_WORDS = STITCH_WORDS
-- the feet's words: in the created and self-check lines (FEET_WORDS) and in the log line of a change (FEET_LOG: sadc docs/research/gsa1_100_jitter.md 9)
local FEET_WORDS = { [0] = "feet off (where Sonic's body puts it)", [1] = "feet like Sonic's own (smooth)", [2] = "feet always on the floor (smooth)" }
local FEET_LOG = { [0] = "off", [1] = "like Sonic's own", [2] = "always on the floor" }
F.FEET_WORDS, F.FEET_LOG = FEET_WORDS, FEET_LOG
function F.FeetWords()
    local sup = gsa1 and gsa1.SUPER or {}
    local p = F.Plant()
    if p == 2 and not sup.SKIN_ANIM_PLANT_FLOOR then return "feet always on the floor (this module's own way: it has no smooth one)" end
    return FEET_WORDS[p]
end
-- the limbs' edges' words
function F.RimsWords(e)
    local sup = gsa1 and gsa1.SUPER or {}
    if F.Stitch(e) == 0 then return "no limb edges held (not stitched)" end
    if not sup.SKIN_ANIM_NO_RIMS then return "limb edges as this module does them (it cannot hold them)" end
    if not cv.rims:GetBool() then return "limb edges not held (Options)" end
    return "limb edges held where the game welds Sonic's"
end
-- the upgrade pieces', the glow's and the quills' words (1.0.0-beta2: the created line, the spawn's self-check)
local UPG_WORDS = { [0] = "upgrade pieces as its skin.ini says", [1] = "only its own upgrade pieces (Options)", [2] = "no upgrade pieces (Options)" }
function F.PartsWords(e)
    if not F.Has1c() then return "its plain parts only (upgrade pieces, its aura model and the quill sway: this G-SA1 module " .. F.NEEDS_B2 .. ")" end
    return sformat("%s; the Light Speed glow %s; the quills %s", UPG_WORDS[F.Upgrades()] or UPG_WORDS[0],
        F.AuraShells() and "in its shape (Options)" or "from its own aura model when it has one", F.QuillsOn(e) and "sway like Sonic's" or "still")
end
-- the created line's words (cl_skins.lua's seam; keys 6.6)
function F.Describe(e)
    local glow = F.GlowWords(e)
    return sformat("its own model on Sonic's moves; voice %s; glow %s; trails %s; %s; %s; %s; %s; %s", F.VoiceWords(e), glow, F.TrailWords(e), F.FeetWords(),
        STITCH_WORDS[F.Stitch(e)] or "stitched", F.RimsWords(e), F.SuperWords(e), F.PartsWords(e))
end

-- a saved character name (gsa1_character) that names no character now, or a custom skin refused, waiting or turned off: cl_character.lua spawns Sonic with a line, as a locked "?"
function F.SavedGone(name)
    F.FinishScan("a spawn by the saved name")
    name = slower(tostring(name or ""))
    if name == "" then return false end
    local e = K.SKINS[name]
    if e and e.custom then return not K.Usable(e) end
    return GSA1.KindByName(name) == nil and string.match(name, "^[a-z][a-z0-9_]*$") ~= nil
end

-- a name given to GSA1.Spawn (gsa1_spawn <name>, the Character page's buttons, the menubar): why a custom skin cannot be worn now (turned off, refused, waiting), or nil. cl_character.lua then
-- spawns Sonic with a chat line, as for a saved name (r1b-fix-gsa1: r1b-verify-gsa1's fail 4, gsa1_spawn <name> spawned a skin turned off on the Mods page)
function F.Unwearable(name)
    F.FinishScan("a spawn by name")
    name = slower(tostring(name or ""))
    name = (GSA1.CHARACTER_ALIASES and GSA1.CHARACTER_ALIASES[name]) or name
    local e = K.SKINS[name]
    if not (e and e.custom) or K.Usable(e) then return nil end
    if e.off then return "turned off on Q menu > Options > G-SA1 > Mods" end
    if e.broken then return "refused: " .. tostring(e.broken) end
    if e.waiting then return "waits: " .. tostring(e.waiting) end
    return "not usable now"
end

-- THE CHECK PASS AND THE FIRST USE ------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function module_files()
    if not gsa1 then return false, "the G-SA1 module is not loaded" end
    if not (gsa1.SkinCheck and gsa1.SkinPreload and gsa1.FEATURES and gsa1.FEATURES.skin_file) then
        return false, "this module cannot load model files (it needs the 1.0.0-beta1b module)"
    end
    return true
end
F.ModuleFiles = module_files

-- A WHOLE FILE OFF THE GAME THREAD (fix-gsa1; v-gsa1's MEDIUM 3: a read is a blocking call of the game thread, and on a busy disk one 256 KiB piece took
-- 0.1-0.9 s while G-SA1 itself worked under a millisecond): inside the job, Garry's Mod's file.AsyncRead reads the file on its own thread and the job waits
-- a frame at a time for its answer. The path passes the same checks as I.Open's first ([RS2.15]: a skin folder, a path inside it, never a program file).
-- Any doubt and the read in pieces below does it, as before: no file.AsyncRead, an answer that is not FSASYNC_OK, not a string or not the file's size, no
-- answer in F.ASYNC_WAIT_S seconds, or the job finished at once meanwhile (F.FinishJob: no callback can come in that frame). After one such case
-- file.AsyncRead is not used again this session (F.async.off says why; the load line and the Mods page's self-check say it). UNVERIFIED in the game
-- until its load line says "read off the game thread": only Garry's Mod's own file system shows how it answers
F.ASYNC_WAIT_S = 10
F.async = F.async or { used = 0, fell = 0, bytes = 0, off = nil }
F.asked = {}                  -- [DATA path] = an answer asked ahead (F.AskFiles: a skin's model files at once, so they arrive in one frame, not one a frame)
-- one file asked of file.AsyncRead: its answer table | false (it cannot: the read in pieces) | nil, why (refused, as I.Open refuses)
local function async_ask(folder, rel, max, never)
    local A = F.async
    if A.off or not (file and file.AsyncRead) then return false end
    if type(folder) ~= "string" or string.sub(folder, 1, 11) ~= "gsa1/skins/" then return nil, "not a skin folder" end
    local r, why = I.Path(rel, { token = false })
    if not r then return nil, why end
    if I.IsProgram(r, never) then
        I.programs = (I.programs or 0) + 1
        return nil, "a program file: never opened"
    end
    local path = folder .. "/" .. r
    local res = F.asked[path]
    if res then return res end
    local size = fsize(path)
    if size < 0 then return false end
    if max and size > max then return nil, sformat("%d bytes (the most is %d)", size, max) end
    res = { path = path, size = size, t0 = SysTime() }
    local okc, st = pcall(file.AsyncRead, path, "DATA", function(_, _, status, data) res.done, res.status, res.data = true, status, data end)
    local OK = FSASYNC_OK or 0
    if not okc or (st ~= OK and st ~= nil) then
        A.off = sformat("file.AsyncRead answered %s", okc and tostring(st) or ("an error: " .. tostring(st)))
        return false
    end
    I.opened = (I.opened or 0) + 1
    F.asked[path] = res
    return res
end
-- a skin's files asked at once, ahead of their reads (inside the job; nothing when file.AsyncRead is not used)
function F.AskFiles(folder, rels, max, never)
    if not F.InJob() or F.job.sync then return end
    for _, rel in ipairs(rels) do
        if async_ask(folder, rel, max, never) == false and F.async.off then return end
    end
end
local function read_async(folder, rel, max, never)
    local A = F.async
    local res, why = async_ask(folder, rel, max, never)
    if not res then return res, why end
    F.asked[res.path] = nil
    local size = res.size
    local OK = FSASYNC_OK or 0
    local t0 = res.t0
    while not res.done do
        local j = F.job
        if not j or j.sync then
            res.late = true
            return false                  -- (finished at once: the read in pieces, now; a late answer is thrown away)
        end
        if SysTime() - t0 > F.ASYNC_WAIT_S then
            res.late = true
            A.off = sformat("file.AsyncRead gave no answer in %d s", F.ASYNC_WAIT_S)
            A.fell = A.fell + 1
            return false
        end
        job_wait()
    end
    local data = res.data
    res.data = nil
    if res.status ~= OK or type(data) ~= "string" or #data ~= size then
        A.off = sformat("file.AsyncRead answered status %s with %s", tostring(res.status), type(data) == "string" and sformat("%d of %d bytes", #data, size) or type(data))
        A.fell = A.fell + 1
        return false
    end
    A.used, A.bytes = A.used + 1, A.bytes + size
    if F.job then F.job.async_reads = (F.job.async_reads or 0) + 1 end
    return data, size
end
F.ReadAsync = read_async

-- a whole file through I.Open (the one open of a skin folder, [RS2.15]) as I.Read reads it, in F.CHUNK pieces with a yield between them inside the job
-- (first through file.AsyncRead, above, when it can); head: its first head bytes only (I.ReadHead's answer). Outside the job: I.Read / I.ReadHead themselves
function F.ReadFile(folder, rel, max, never, head)
    if not F.InJob() or F.job.sync then
        if head then return I.ReadHead(folder, rel, head, never) end
        return I.Read(folder, rel, max, never)
    end
    if not head then
        local data, size = read_async(folder, rel, max, never)
        if data ~= false then return data, size end
    end
    local f, why = I.Open(folder, rel, never)
    if not f then return nil, why end
    local okz, size = pcall(f.Size, f)
    size = okz and tonumber(size) or nil
    if head then
        size = size or -1
    elseif not size or size < 0 then
        pcall(f.Close, f)
        return nil, "its size is not known"
    elseif max and size > max then
        pcall(f.Close, f)
        return nil, sformat("%d bytes (the most is %d)", size, max)
    end
    local want = head and math.max(0, math.min(head, size)) or size
    local parts, got = {}, 0
    while got < want do
        local okr, d = pcall(f.Read, f, math.min(F.CHUNK, want - got))
        if not (okr and type(d) == "string") or #d == 0 then break end
        parts[#parts + 1] = d
        got = got + #d
        F.Yield()
    end
    pcall(f.Close, f)
    local data = table.concat(parts)
    parts = nil
    if #data ~= want then return nil, sformat("read %d of %d bytes", #data, want) end
    return data, size
end

-- every model file's bytes through I.Read: { { name, data } }, total bytes, the lines (self-check 2: "read N of M bytes")
function F.ReadModels(e, phase)
    local files, total, lines = {}, 0, {}
    if F.InJob() and not F.job.sync then
        local rels = {}
        for _, m in ipairs(e.models or {}) do rels[#rels + 1] = m.rel end
        job_step("skin %d's model files asked", F.SkinNo(e))
        F.AskFiles(e.folder, rels, I.CAPS.model_file_bytes, e.never)
    end
    for k, m in ipairs(e.models or {}) do
        job_step("skin %d's model file %d", F.SkinNo(e), k)
        local data, why = F.ReadFile(e.folder, m.rel, I.CAPS.model_file_bytes, e.never)
        if data then
            files[#files + 1] = { name = m.rel, data = data }
            total = total + #data
            lines[#lines + 1] = sformat("%s read %d of %d bytes", m.rel, #data, tonumber(m.size) or #data)
        else
            lines[#lines + 1] = sformat("%s: %s: not used", m.rel, tostring(why))
        end
    end
    return files, total, lines
end

local function fault_of(rep)
    if type(rep) ~= "table" then return "host", tostring(rep or "no report") end
    return tostring(rep.fault or ""), tostring(rep.reason or rep.message or "")
end
local ROLE_WORDS = { body = "body", curled = "curled", ball = "ball", ring = "ring piece", shoes = "shoe piece", super_body = "super body", super_ball = "super ball", head = "head",
                     aura = "aura", pickup_ring = "Crystal Ring pickup", pickup_shoes = "Light Speed Shoes pickup", other = "other", refused = "refused" }
-- the report's lines: each model file (libsa1's numbers), the roles, the stitch (5)
function F.ReportLines(e, rep)
    local name = F.LogName(e)
    local roles = {}
    for _, f in ipairs(type(rep) == "table" and type(rep.files) == "table" and rep.files or {}) do
        if type(f) == "table" then
            log("%s: %s: %s bytes, SA1MDL v%s, %s nodes (depth %s, shape %s), %s models, %s vertices, %s triangles: %s%s%s", name, tostring(f.name), tostring(f.bytes), tostring(f.version),
                tostring(f.nodes), tostring(f.depth), tostring(f.shape), tostring(f.models), tostring(f.points), tostring(f.triangles), ROLE_WORDS[tostring(f.role)] or tostring(f.role),
                (tonumber(f.vcolors) or 0) > 0 and sformat("; note: %d meshsets carry per-corner colours", f.vcolors) or "",
                (tonumber(f.unit_over) or 0) > 0 and sformat("; note: %d nodes set an ignore bit over a stored offset, angle or scale; the stored values are used", f.unit_over) or "")
            roles[#roles + 1] = (ROLE_WORDS[tostring(f.role)] or tostring(f.role)) .. " " .. tostring(f.name) .. (f.told and (" (told by " .. tostring(f.told) .. ")") or "")
            local s = f.stitch
            if type(s) == "table" and s.exact ~= nil then
                -- 1.0.0-beta1b2 (sadc docs/research/gsa1_100_jitter.md 4.7): met (exact and near), held, left, as libsa1 counts them at load
                if (tonumber(s.points) or 0) > 0 or (tonumber(s.rims) or 0) > 0 or (tonumber(s.open) or 0) > 0 then
                    local how = s.game ~= nil and sformat("%d exact, %d by the game's own welds, %d near", tonumber(s.exact) or 0, tonumber(s.game) or 0, tonumber(s.near) or 0)
                        or sformat("%d exact, %d near", tonumber(s.exact) or 0, tonumber(s.near) or 0)
                    log("%s: stitch: %s: %d points met at %d joins (%s), %d edge points held at %d joins; open edges left near their joint: %d points (the farthest %.4f units)%s",
                        name, ROLE_WORDS[tostring(f.role)] or tostring(f.role), tonumber(s.points) or 0, tonumber(s.joins) or 0, how, tonumber(s.rims) or 0, tonumber(s.rim_joins) or 0,
                        tonumber(s.open) or 0, tonumber(s.open_far) or 0, s.game_joints ~= nil and sformat("; game welds: %d joints", tonumber(s.game_joints) or 0) or "")
                end
            elseif type(s) == "table" and (tonumber(s.points) or 0) > 0 then
                log("%s: stitch: %s %d points at %d joins, the nearest pieces that do not meet %.4f apart", name, ROLE_WORDS[tostring(f.role)] or tostring(f.role), tonumber(s.points) or 0,
                    tonumber(s.joins) or 0, tonumber(s.margin) or 0)
            end
        end
    end
    if #roles > 0 then
        log("%s: roles: %s; drawn: %s parts, %s triangles, ball %s triangles", name, table.concat(roles, ", "), tostring(rep.parts), tostring(rep.triangles), tostring(rep.ball_triangles))
    end
    F.PartsLines(e, rep)
end

-- 1.0.0-beta2 (beta 1c's part; plan100b2/1c section 11, gsa1_100_skins.md 5's rows "Super", "Upgrades", "Aura, quills"): what libsa1's report says of the Super roles, the upgrade
-- pieces, the aura model and the quills, once a skin identity (the check's report, or the first use's when it came first); numbers from the report only
local PIECE = { ring = 1, shoes = 2 }
function F.PartsLines(e, rep)
    if not (F.Has1c() and type(rep) == "table" and type(e) == "table") then return end
    local key = "parts_" .. tostring(e.identity)
    if F.said[key] then return end
    F.said[key] = true
    local name = F.LogName(e)
    local s = F.SuperOf(rep)
    if s then
        log("%s: Super Sonic: super body %s (head rise %.1f against the body's %.1f: told by %s), %s; drawn while Super: %s parts, %s triangles, ball %s", name, s.body, s.rise.super or 0,
            s.rise.body or 0, tostring(s.told_body or "measure"), s.ball and ("super ball " .. s.ball) or "the game's Super ball", tostring(rep.super_parts), tostring(rep.super_triangles),
            (tonumber(rep.super_ball_triangles) or 0) > 0 and (tostring(rep.super_ball_triangles) .. " triangles") or "the game's")
    else
        log("%s: Super Sonic: no Super Sonic files: it does not turn Super", name)
    end
    local dh = rep.disc_head_rise
    if type(dh) == "table" and (tonumber(dh.sonic) or 0) ~= 0 then
        once("disc_heads", "the disc's own heads rise %.1f (Sonic) and %.1f (Super) degrees", tonumber(dh.sonic) or 0, tonumber(dh.super) or 0)
    end
    local own_, fit = {}, {}
    for _, w in ipairs(type(rep.upg_own) == "table" and rep.upg_own or {}) do own_[w] = true end
    for _, w in ipairs(type(rep.upg_fit) == "table" and rep.upg_fit or {}) do fit[w] = true end
    local dist = type(rep.upg_dist) == "table" and rep.upg_dist or {}
    local function piece(w)
        local d = w == "ring" and (tonumber(dist[1]) or 0) or math.max(tonumber(dist[2]) or 0, tonumber(dist[3]) or 0)
        if own_[w] then return "its own" end
        if fit[w] then return sformat("the game's (fits: the largest distance %.3f units)", d) end
        return sformat("none of its own, the game's does not fit (%.3f units)", d)
    end
    log("%s: upgrades: Crystal Ring: %s; Light Speed Shoes: %s; skin.ini says %s; drawn as %s", name, piece("ring"), piece("shoes"), tostring(e.ini_upgrades), tostring(rep.upgrades_drawn))
    if (tonumber(rep.aura_parts) or 0) > 0 then
        log("%s: the Light Speed glow: its own aura model (%d parts, %d triangles, in the game's three passes)%s", name, tonumber(rep.aura_parts) or 0, tonumber(rep.aura_triangles) or 0,
            F.AuraShells() and "; shown as a glow in its shape (Options: Mods)" or "")
    else
        log("%s: the Light Speed glow: a glow in its shape (%s parts)", name, tostring(rep.parts))
    end
    if (tonumber(rep.quills_points) or 0) > 0 then
        log("%s: the quills %s (%d points, %d behind the game's line)", name, F.QuillsOn(e) and "sway" or "stay still (Options: Mods)", tonumber(rep.quills_points) or 0,
            tonumber(rep.quills_moved) or 0)
    else
        log("%s: the quills stay still: its head is not built like Sonic's", name)
    end
end
F.PIECE = PIECE

-- 0..1 of a 6-hex colour (nil: none)
local function rgb01(hex)
    hex = I.Hex(hex)
    if not hex then return nil end
    return tonumber(string.sub(hex, 1, 2), 16) / 255, tonumber(string.sub(hex, 3, 4), 16) / 255, tonumber(string.sub(hex, 5, 6), 16) / 255
end
F.Rgb01 = rgb01
-- the owner's answer 52: a skin's super_glow as three values 0..1 (nil: none, or 000000: the Super form's own glow)
function F.SuperGlowRgb(e)
    local r, g, b = rgb01(type(e) == "table" and e.super_glow or nil)
    if r and (r + g + b) > 0 then return r, g, b end
    return nil
end
local function desc_with(e, phase, files)
    local extra = { files = files, items = e.items }
    -- the owner's answer 52 (rounds plan 14.1bu): skin.ini super_glow, the glow while the skin is Super, read by libsa1 at the load (src/module/bind_skinmodel.cpp hands it on as
    -- sa1_skin_file_desc.super_glow_rgb); absent or 000000: the Super form's own glow. glow_color and trail_color stay the normal form's
    local sr, sg, sb = F.SuperGlowRgb(e)
    if sr then extra.super_glow_r, extra.super_glow_g, extra.super_glow_b = sr, sg, sb end
    local SP = GSA1.SkinPics
    if SP and SP.DescFields then
        local ok, t = pcall(SP.DescFields, e, phase)
        if ok and type(t) == "table" then
            for k, v in pairs(t) do extra[k] = v end
        elseif not ok then
            log("%s: the pictures could not be handed (%s): every picture a checkerboard", F.LogName(e), tostring(t))
        end
    end
    return K.DescOf(e, extra)
end

-- the module's check of one skin inside the job: on the module's own thread (gsa1.SkinCheckStart, then gsa1.SkinCheckPoll once a frame until it answers;
-- while F.FinishJob runs, the poll waits); a module without that thread, or a thread that has no disc, checks on the game thread (gsa1.SkinCheck): the
-- answer is the same call's. pcall's answers: true, ok, report[, sha256s] | false, error. want_sha (skin_async 2): the module's thread also hashes the model
-- files (the mod.manifest check: feat/cl_skinsmod.lua), so no SHA-256 of a large file is a step of the game thread
local function check_off_thread(e, desc, want_sha)
    local j = F.job
    local okc, a, b = pcall(gsa1.SkinCheckStart, desc, want_sha == true)
    if not okc then return false, a end
    if a == false then
        if type(b) == "table" and b.async == "failed" then
            j.game_thread = (j.game_thread or 0) + 1
            job_step("skin %d's check on the game thread", F.SkinNo(e))
            return pcall(gsa1.SkinCheck, desc)
        end
        return true, a, b
    end
    j.async = (j.async or 0) + 1
    local t_ask = SysTime()
    while true do
        job_step("skin %d's check (the module's thread)", F.SkinNo(e))
        local okp, r1, r2, r3 = pcall(gsa1.SkinCheckPoll, a, j.sync == true)
        if not okp then return false, r1 end
        if r1 ~= nil then
            if r1 == false and type(r2) == "table" and r2.async == "failed" then
                j.game_thread = (j.game_thread or 0) + 1
                job_step("skin %d's check on the game thread", F.SkinNo(e))
                return pcall(gsa1.SkinCheck, desc)
            end
            if type(r2) == "table" and tonumber(r2.check_ms) then j.module_ms = (j.module_ms or 0) + tonumber(r2.check_ms) end
            return true, r1, r2, type(r3) == "table" and r3 or nil
        end
        if r2 ~= "busy" then return false, "gsa1.SkinCheckPoll: " .. tostring(r2) end
        -- (fix-gsa1: a check the module's thread has not answered in F.CHECK_WAIT_S seconds is dropped and done on the game thread, so no skin waits
        -- for ever; the module also never leaves a job without a thread, bind_skinmodel.cpp)
        if SysTime() - t_ask > F.CHECK_WAIT_S then
            pcall(gsa1.SkinCheckDrop, a)
            j.game_thread, j.timeouts = (j.game_thread or 0) + 1, (j.timeouts or 0) + 1
            log("%s: the module's check thread gave no answer in %d s: checked on the game thread instead", F.LogName(e), F.CHECK_WAIT_S)
            job_step("skin %d's check on the game thread (the module's thread gave no answer)", F.SkinNo(e))
            return pcall(gsa1.SkinCheck, desc)
        end
        job_wait()
    end
end

-- the check (after the disc): gsa1.SkinCheck parses, tells the roles and the picture sets; keeps nothing
function F.Check(e)
    local in_job = F.InJob()
    if not in_job then e.checking = nil end
    local okm, why = module_files()
    if not okm then
        e.checking = nil
        e.broken = why
        once("module_" .. why, "%s", why)
        return false
    end
    local files, total, lines = F.ReadModels(e, "check")
    -- (fix-gsa1: feat/cl_skinsmod.lua leaves the mod.manifest's SHA-256 of these files to the module's thread when the job checks there: e.sha_later)
    local sha_later = e.sha_later == true
    e.sha_later = nil
    for _, l in ipairs(lines) do log("%s: %s", F.LogName(e), l) end
    if #files == 0 then
        e.checking = nil
        e.broken = "no model file could be read"
        log("%s refused: %s", F.LogName(e), e.broken)
        return false
    end
    job_step("skin %d's pictures", F.SkinNo(e))
    local desc = desc_with(e, "check", files)
    local ok, res, rep, hashes
    if in_job and gsa1.SkinCheckStart and gsa1.SkinCheckPoll then
        ok, res, rep, hashes = check_off_thread(e, desc, sha_later)
    else
        if in_job then
            F.job.game_thread = (F.job.game_thread or 0) + 1
            job_step("skin %d's check on the game thread (this module has no check thread)", F.SkinNo(e))
        end
        ok, res, rep = pcall(gsa1.SkinCheck, desc)
    end
    if sha_later and F.ModelHashes then
        -- (the module's hashes when it gave them; else util.SHA256 here, as before: a check that fell back to the game thread)
        job_step("skin %d's mod.manifest check", F.SkinNo(e))
        local okh, herr = pcall(F.ModelHashes, e, files, hashes)
        if not okh then log("%s: the mod.manifest check failed (%s)", F.LogName(e), tostring(herr)) end
    end
    files, desc = nil, nil
    e.checking = nil
    job_step("skin %d's report", F.SkinNo(e))
    -- (a first use while the check was on the module's thread holds the skin's own report: the preload's, as when the check came first)
    if in_job and e.loaded and ok and res == true then
        e.checked = true
        if P and P.Refresh then P.Refresh("a check") end
        return true
    end
    if not ok then
        e.broken = "the module failed: " .. tostring(res)
        log("%s refused by the module: %s", F.LogName(e), tostring(res))
        return false
    end
    e.checked = true
    if res ~= true then
        local fault, reason = fault_of(rep or res)
        if fault == "not_now" then
            e.waiting = reason
            log("%s waits: %s; it comes back after a map change or a restart", F.LogName(e), reason)
        else
            e.broken = reason ~= "" and reason or "refused"
            log("%s refused by libsa1: %s (%s): left out of Character Select and the followers until its files change", F.LogName(e), e.broken, fault)
        end
        if P and P.Refresh then P.Refresh("a check") end
        return false
    end
    e.report = type(rep) == "table" and rep or {}
    e.super = F.SuperOf(e.report)
    e.upgrade_model_compatibility = F.UpgradeClass(e)
    F.ReportLines(e, e.report)
    if P and P.Refresh then P.Refresh("a check") end
    return true
end

-- the pictures' self-check at first use (5's line 3), from the report's picture table
function F.PictureLine(e, rep)
    local pics = type(rep) == "table" and type(rep.pictures) == "table" and rep.pictures or nil
    if not pics then return sformat("self-check: %s pictures: the module gave no picture table (module %s)", F.LogName(e), tostring(gsa1 and gsa1.VERSION)) end
    local used, found, checker, missing = 0, 0, 0, {}
    for _, p in ipairs(pics) do
        if type(p) == "table" then
            used = used + 1
            if p.status == "ok" and (p.fill == nil or p.fill == "picture") then found = found + 1 else missing[#missing + 1] = tostring(p.number) .. (p.why and (" " .. tostring(p.why)) or "") end
            if p.fill == "checker" then checker = checker + 1 end
        end
    end
    return sformat("self-check: %s pictures: %d of %d found%s%s; archive %s holds %d textures (%d checkerboards)", F.LogName(e), found, used,
        #missing > 0 and (" (numbers " .. table.concat(missing, ", ") .. " missing)") or "",
        checker > 0 and ": each missing one drawn as a magenta and black checkerboard on purpose" or "", tostring(rep.archive), used, checker)
end

-- the first use (K.DescOf runs it before every wear): a probe by id; not loaded: the files read and handed to gsa1.SkinPreload
function F.Prepare(e, where)
    if not (gsa1 and gsa1.SkinPreload and gsa1.FEATURES and gsa1.FEATURES.skin_file) then return false end
    if e.broken or e.waiting then return false end
    if gsa1.IsReady and not gsa1.IsReady() then return false end     -- (no disc yet: libsa1 would answer "not now"; the wear itself waits for the disc)
    local ok, res, rep = pcall(gsa1.SkinPreload, K.FileDesc(e, {}))
    if ok and res == true then
        if type(rep) == "table" and rep.archive then e.loaded = { slot = rep.slot, archive = rep.archive, generation = rep.generation } end
        return true
    end
    local t0 = SysTime()
    local files, total, lines = F.ReadModels(e, "preload")
    for _, l in ipairs(lines) do log("%s: %s", F.LogName(e), l) end
    if #files == 0 then
        e.broken = "no model file could be read"
        return false
    end
    ok, res, rep = pcall(gsa1.SkinPreload, desc_with(e, "preload", files))
    files = nil
    local ms = (SysTime() - t0) * 1000
    if not ok then
        e.broken = "the module failed: " .. tostring(res)
        log("%s refused by the module: %s", F.LogName(e), tostring(res))
        return false
    end
    if res ~= true then
        local fault, reason = fault_of(rep or res)
        if fault == "not_now" then
            e.waiting = reason
            log("%s waits: %s; it comes back after a map change or a restart", F.LogName(e), reason)
        else
            e.broken = reason ~= "" and reason or "refused"
            log("%s refused by libsa1: %s (%s): left out of Character Select and the followers until its files change", F.LogName(e), e.broken, fault)
        end
        if P and P.Refresh then P.Refresh("a first use") end
        return false
    end
    rep = type(rep) == "table" and rep or {}
    e.report, e.checked = rep, true
    e.super = F.SuperOf(rep)
    e.loaded = { slot = rep.slot, archive = rep.archive, generation = rep.generation }
    e.upgrade_model_compatibility = F.UpgradeClass(e)
    log("%s worn (%s): %d files handed over (%d bytes) in %.1f ms; libsa1: %s parts, %s triangles, ball %s; archive %s", F.LogName(e), tostring(where or "first use"), #e.models, total,
        ms, tostring(rep.parts), tostring(rep.triangles), tostring(rep.ball_triangles), tostring(rep.archive))
    log("%s", F.PictureLine(e, rep))
    F.PartsLines(e, rep)
    return true
end

-- the job's body: the scan (when it has one), then every skin of the queue, each check in its own pcall ([RS2.13]); without the disc it waits a frame at a
-- time (and, finished at once by F.FinishJob, leaves the rest of the queue to the next frames' check pass)
local function job_body(j)
    if j.scan then
        j.step = "the scan"
        j.scan_result = F.Scan(j.scan)
    end
    j.scanned = true
    if j.stop_after_scan then             -- (F.FinishScan: the registry is what a spawn asks; the checks go on a step a frame)
        j.stop_after_scan, j.sync = nil, nil
        coroutine.yield()
    end
    while #F.queue > 0 do
        if not (gsa1 and gsa1.IsReady and gsa1.IsReady()) then
            if j.sync then return end
            j.step = "waiting for the disc"
            job_wait()
        else
            local e = table.remove(F.queue, 1)
            if e and K.SKINS[e.id] == e and not e.checked and not e.broken then
                j.current = e
                local ok, err = pcall(F.Check, e)
                j.current = nil
                if not ok then
                    e.checking = nil
                    e.broken = "G-SA1 error (" .. (string.match(tostring(err), "([%w_/%.]+%.lua:%d+)") or tostring(err)) .. ")"
                    F.erred[e.folder] = e.broken
                    log("%s refused: %s", F.LogName(e), tostring(err))
                end
                -- (fix-gsa1: a look ran while this check was under way, F.Scan beside the job: the skin it registered again, the same files, takes this check's
                -- answer, so it is not checked twice)
                local now = K.SKINS[e.id]
                if now and now ~= e and now.custom and now.identity == e.identity and now.folder == e.folder and not now.checked and not now.broken and not now.waiting then
                    for _, k in ipairs({ "report", "checked", "broken", "waiting", "upgrade_model_compatibility", "super" }) do
                        if e[k] ~= nil then now[k] = e[k] end
                    end
                    now.checking = nil
                    j.kept = (j.kept or 0) + 1
                    if P and P.Refresh then P.Refresh("a check") end
                end
                if e.broken then j.refused = j.refused + 1 elseif e.waiting then j.waits = j.waits + 1 else j.checked = j.checked + 1 end
            end
        end
    end
end

-- a new job: why (the load line's words), scan (a scan's why, or nil: a check pass only)
function F.StartJob(why, scan)
    if F.job then return F.job end
    local j = { why = why, scan = scan, t0 = SysTime(), frames = 0, work = 0, worst = 0, worst_step = "", worst_frame = 0, longest = 0, longest_work = 0,
                checked = 0, refused = 0, waits = 0, scans = 0, async = 0, game_thread = 0, module_ms = 0, step = "", budget = F.BUDGET_MS, slice0 = SysTime() }
    j.co = coroutine.create(function() job_body(j) end)
    F.job = j
    return j
end

-- one frame's step of the job (budget in ms; math.huge: to its end). The frame's own length is the time since the last step (the longest frame meanwhile)
function F.Resume(j, budget)
    -- (one step a frame: the one-frame timer's first step and the Think hook's would otherwise both fall in that frame)
    if budget ~= math.huge and FrameNumber then
        local fn = FrameNumber()
        if fn ~= nil and fn == j.frame_no then return 0 end
        j.frame_no = fn
    end
    local now = SysTime()
    if j.last then
        local gap = (now - j.last) * 1000
        if gap > j.longest then j.longest, j.longest_work = gap, j.prev or 0 end
    end
    j.slice0, j.budget, j.mark = now, budget, now
    local ok, err = coroutine.resume(j.co)
    local done = SysTime()
    if coroutine.status(j.co) == "dead" then stretch(j, done) end
    local ms = (done - now) * 1000
    j.frames = j.frames + 1
    j.work = j.work + ms
    if ms > j.worst then j.worst, j.worst_step, j.worst_frame = ms, j.step, j.frames end
    j.prev, j.last = ms, done
    if not ok then
        j.error = tostring(err)
        log("the custom skins' load stopped at %s: G-SA1 error (%s); what it had not read waits for the next look in the skins folder", tostring(j.step), tostring(err))
    end
    if not ok or coroutine.status(j.co) == "dead" then
        if F.job == j then F.job = nil end
        F.asked = {}                      -- (answers asked ahead and never read: thrown away with the job)
        j.ms = (done - j.t0) * 1000
        F.loads[#F.loads + 1] = j
        while #F.loads > 8 do table.remove(F.loads, 1) end
        log("%s", F.LoadLine(j))
        if P and P.Refresh then P.Refresh("the load") end
    end
    return ms
end

-- the job to its end in this frame (a scan asked for meanwhile, Character Select's look, the console); the module's check waits on its thread
function F.FinishJob(why)
    local j = F.job
    if not j or coroutine.running() == j.co then return false end
    j.sync, j.sync_why = true, tostring(why or "")
    local n = 0
    while F.job == j and coroutine.status(j.co) ~= "dead" and n < 100000 do
        F.Resume(j, math.huge)
        n = n + 1
    end
    if F.job == j then F.job = nil end
    return true
end

-- the job's look in the skins folder to its end in this frame, the checks left to the next frames (a spawn by a saved name asks the registry: cl_character.lua)
function F.FinishScan(why)
    local j = F.job
    if not j or j.scanned or coroutine.running() == j.co then return false end
    j.sync, j.stop_after_scan, j.scan_why = true, true, tostring(why or "")
    local n = 0
    while F.job == j and not j.scanned and coroutine.status(j.co) ~= "dead" and n < 100000 do
        F.Resume(j, math.huge)
        n = n + 1
    end
    j.sync, j.stop_after_scan = nil, nil
    return true
end

-- the load's line (sadc docs/research/gsa1_100_jitter.md 9's G-SA1 lines; numbers only)
function F.LoadLine(j)
    local sync = (j.sync and sformat("; finished at once in its last frame for %s", j.sync_why) or "")
        .. (j.scan_why and sformat("; its look in the skins folder finished at once for %s", j.scan_why) or "")
        .. ((j.looks_beside or 0) > 0 and sformat("; %d look%s in the skins folder beside it (%d check%s under way kept)", j.looks_beside, j.looks_beside == 1 and "" or "s",
            j.kept or 0, (j.kept or 0) == 1 and "" or "s") or "")
        .. ((j.timeouts or 0) > 0 and sformat("; %d check%s the module's thread did not answer in %d s, made on the game thread", j.timeouts, j.timeouts == 1 and "" or "s",
            F.CHECK_WAIT_S) or "")
        .. ((j.async_reads or 0) > 0 and sformat("; %d file%s read off the game thread (file.AsyncRead)", j.async_reads, j.async_reads == 1 and "" or "s") or "")
        .. (F.async and F.async.off and sformat("; files read in pieces on the game thread (%s)", F.async.off)
            or ((not (file and file.AsyncRead)) and "; files read in pieces on the game thread (no file.AsyncRead)" or ""))
    return sformat("custom skins loaded (%s): %.0f ms from the first step to the last, over %d frames; %d checked, %d refused, %d waiting%s; G-SA1's work for it %.1f ms in all, "
        .. "at most %.1f ms in one frame (frame %d, at %s), its longest step without a pause %.1f ms (%s); the module checked %d on its own thread (%.1f ms there) and %d on the "
        .. "game thread; the longest frame meanwhile %.0f ms (of it G-SA1's skin work %.1f ms)%s%s", tostring(j.why), tonumber(j.ms) or 0, j.frames, j.checked,
        j.refused, j.waits, j.scans > 0 and sformat(", %d look%s in the skins folder", j.scans, j.scans == 1 and "" or "s") or "", j.work, j.worst, j.worst_frame,
        tostring(j.worst_step), tonumber(j.stretch) or 0, tostring(j.stretch_step or "-"), j.async, j.module_ms, j.game_thread, j.longest, j.longest_work, sync,
        j.error and (" (stopped: " .. j.error .. ")") or "")
end

-- every frame: the job's step; a queue left by a scan outside the job starts a check pass (once the disc is ready)
function F.Think()
    local j = F.job
    if not j then
        if #F.queue == 0 then return end
        if not (gsa1 and gsa1.IsReady and gsa1.IsReady()) then return end
        j = F.StartJob("the check pass")
    end
    F.Resume(j, F.BUDGET_MS)
end

-- THE SELF-CHECKS AT EACH SPAWN, AT THE FIRST DRAW, WHILE VOICELESS ----------------------------------------------------------------------------------------------------------------------------------------
hook.Add("GSA1CharacterCreated", "gsa1_skinsfile", function(C, how)
    local e = C and C.skin
    if not (e and e.custom) then return end
    local took = K.ApplyAnim and K.ApplyAnim(C)
    local vok = K.ApplyVoice and K.ApplyVoice(C)
    local v = K.AnimValue(e)
    log("self-check: %s: render option %d %s libsa1 %s (glow %s, trails %s, %s, %s, %s); voice %s: gsa1.SetVoiceless(%s) %s", F.LogName(e), v,
        took and "taken by" or ("refused (" .. tostring(C.skinAnimErr) .. ") by"), tostring(gsa1 and gsa1.LIBSA1_VERSION or "?"), F.GlowWords(e), F.TrailWords(e),
        F.FeetWords(), STITCH_WORDS[F.Stitch(e)] or "stitched", F.RimsWords(e), e.voice and "Sonic's" or "off", tostring(K.Voiceless(e)), vok and "taken" or "refused")
    log("%s", F.SuperCheckLine(C))
    C.gsa1SkinDrawnSaid = nil
    C.gsa1SuperDrawnSaid, C.gsa1PartsSaid, C.gsa1PartsFrom = nil, nil, nil
end)

-- SELF-CHECK 4 (1.0.0-beta2; plan100b2/1c section 11): each spawn of a custom skin, its world as the create made it (C.extras: cl_character.lua keeps the create's extras on the character)
function F.SuperCheckLine(C)
    local e = C and C.skin
    local name = F.LogName(e)
    local ex = type(C.extras) == "table" and C.extras or {}
    local cf, sf = tonumber(ex.create_flags) or 0, tonumber(ex.super_flags) or 0
    local Su = GSA1.Super
    local cap = (Su and Su.Const and Su.Const("CREATE_SUPER_CAPABLE")) or 0x800
    if bit.band(cf, cap) ~= 0 then
        return sformat("self-check: %s's world is Sonic's General Super world (create flags 0x%X, super flags 0x%X): it turns Super with its own Super body", name, cf, sf)
    end
    if F.SuperBody(e) == false then
        return sformat("self-check: %s's world is Sonic's own (create flags 0x%X): it has no Super Sonic files: it does not turn Super", name, cf)
    end
    local b = F.SuperBlock(e)
    return sformat("self-check: %s's world is Sonic's own (create flags 0x%X): it does not turn Super (%s)", name, cf,
        b or (F.SuperBody(e) == nil and "its files are not checked yet" or "the create did not ask for it: the super lines say why"))
end

-- the custom skin turned Super or back (feat/cl_super.lua's GSA1SuperForm), with the game step of the change
hook.Add("GSA1SuperForm", "gsa1_skinsfile", function(C, super, why)
    local e = C and C.skin
    if not (e and e.custom) then return end
    local Su = GSA1.Super
    local st = Su and Su.State and Su.State(C)
    local s = e.super
    if super then
        log("%s turned Super at step %d (%s): %s", F.LogName(e), st and tonumber(st.change_step) or 0, tostring(why),
            type(s) == "table" and ("its own Super body" .. (s.ball and " and ball" or ", the game's Super ball")) or "?")
    else
        log("%s turned back at step %d (%s)", F.LogName(e), st and tonumber(st.change_step) or 0, tostring(why))
    end
end)

-- SELF-CHECKS 5 AND 6 (1.0.0-beta2; plan100b2/1c section 11): the first Super frame of a custom wearer, the first pair the world shows an upgrade, the first aura pass, and with the
-- quills on the first pair with the head step found (or none in 300 pairs); every number from gsa1.SkinFrame, libsa1's report and the frame's batches. Looked at four times a second
-- while one of them is unsaid
F.SELF_PERIOD = 0.25
F.QUILLS_PAIRS = 300
local function parts_check(C, e)
    if not (F.Has1c() and gsa1 and gsa1.SkinFrame and e.loaded) then return end
    local now = SysTime()
    if now < (C.gsa1PartsNext or 0) then return end
    local said = C.gsa1PartsSaid or {}
    C.gsa1PartsSaid = said
    local quills = F.QuillsOn(e)
    if said.super and said.upg and said.aura and (said.quills or not quills) then return end
    C.gsa1PartsNext = now + F.SELF_PERIOD
    local ok, fr = pcall(gsa1.SkinFrame, C.id)
    if not (ok and type(fr) == "table") then return end
    local name, rep = F.LogName(e), e.report or {}
    local Su = GSA1.Super
    if not said.super and Su and Su.NoSuper and Su.NoSuper(C) then said.super = "never" end      -- (a wearer whose world cannot turn Super: nothing to wait for)
    if not said.super and C.superForm and fr.super_pair == true then
        local mine = 0
        for i = 1, tonumber(C.batches and C.batches.count) or 0 do
            local b = C.batches[i]
            if type(b) == "table" and b.archive == e.loaded.archive then mine = mine + (tonumber(b.tris) or 0) end
        end
        if mine > 0 then
            said.super = true
            log("self-check: %s drawn Super (play): %d triangles of its Super parts this frame (libsa1's report: %s parts, %s triangles, ball %s); the head from joint 12, the Dreamcast "
                .. "Super head's own turn left out", name, mine, tostring(rep.super_parts), tostring(rep.super_triangles),
                (tonumber(rep.super_ball_triangles) or 0) > 0 and tostring(rep.super_ball_triangles) or "the game's")
        end
    end
    local shown = tonumber(fr.upg_shown) or 0
    if not said.upg and shown ~= 0 then
        said.upg = true
        local words = {}
        for _, w in ipairs({ { "ring", "the Crystal Ring" }, { "shoes", "the Light Speed Shoes" } }) do
            local b = PIECE[w[1]]
            if bit.band(shown, b) ~= 0 then
                local how = bit.band(tonumber(fr.upg_own_drawn) or 0, b) ~= 0 and "drawn as its own piece" or (bit.band(tonumber(fr.upg_game_drawn) or 0, b) ~= 0 and "the game's piece")
                    or sformat("its plain part (skin.ini %s, Options %d)", tostring(e.ini_upgrades), F.Upgrades())
                words[#words + 1] = sformat("%s shown by the game: %s", w[2], how)
            end
        end
        if #words == 0 then words[1] = sformat("an upgrade without a piece shown by the game (0x%X)", shown) end
        log("self-check: %s: %s", name, table.concat(words, "; "))
    end
    if not said.aura and (tonumber(fr.aura_passes) or 0) > 0 then
        said.aura = true
        if (tonumber(fr.aura_parts) or 0) > 0 then
            log("self-check: %s: the Light Speed glow drawn: %d passes, %d parts each (its own aura model)", name, tonumber(fr.aura_passes) or 0, tonumber(fr.aura_parts) or 0)
        else
            log("self-check: %s: the Light Speed glow drawn: %d passes, shells of %s parts", name, tonumber(fr.aura_passes) or 0, tostring(rep.parts))
        end
    end
    if quills and not said.quills then
        local pairs_now = tonumber(fr.pairs) or 0
        C.gsa1PartsFrom = C.gsa1PartsFrom or pairs_now
        if (tonumber(fr.quills_found) or 0) > 0 and (tonumber(fr.quills_moved) or 0) > 0 then
            said.quills = true
            log("self-check: %s: the quills sway: the game's head step found, %d of %d points moved, the largest by %.4f units", name, tonumber(fr.quills_moved) or 0,
                tonumber(rep.quills_points) or 0, tonumber(fr.quills_largest) or 0)
        elseif (tonumber(rep.quills_points) or 0) == 0 then
            said.quills = true
            log("self-check: %s: the quills stay still: its head is not built like Sonic's", name)
        elseif pairs_now - C.gsa1PartsFrom >= F.QUILLS_PAIRS then
            said.quills = true
            log("self-check: %s: the head step was not found in %d pairs: the quills stay still", name, F.QUILLS_PAIRS)
        end
    end
end
F.PartsCheck = parts_check

-- 5's line 5 on Character Select (r1b-fix-gsa1: r1b-verify-gsa1's fail 7): the first frame the screen's batches (what gsa1.FrontendBatches gave feat/cl_charselect.lua's paint, that file
-- unchanged: select T8) carry a custom skin's archive, once a skin identity a session; looked at four times a second while Character Select is open and a loaded custom skin has not been said
local cs_next = 0
function F.CsDrawn()
    local S = GSA1.CharSelect
    local st = S and S.st
    local b = type(st) == "table" and st.batches
    if not (type(b) == "table" and (tonumber(b.count) or 0) > 0) then return false end
    if SysTime() < cs_next then return false end
    cs_next = SysTime() + 0.25
    local want
    for _, id in ipairs(K.ORDER) do
        local e = K.SKINS[id]
        if e and e.custom and type(e.loaded) == "table" and e.loaded.archive and not F.said["csdrawn_" .. tostring(e.identity)] then
            want = want or {}
            want[e.loaded.archive] = e
        end
    end
    if not want then return false end
    local tris, mine = 0, {}
    for i = 1, tonumber(b.count) or 0 do
        local x = b[i]
        if type(x) == "table" then
            local n = tonumber(x.tris) or 0
            tris = tris + n
            local e = want[x.archive]
            if e and n > 0 then mine[e] = (mine[e] or 0) + n end
        end
    end
    local any = false
    for e, n in pairs(mine) do
        any = true
        local rep = e.report or {}
        once("csdrawn_" .. tostring(e.identity), "self-check: %s drawn (Character Select): %d triangles of its parts this frame, of %d (libsa1's report: %s parts, %s triangles, ball %s)",
            F.LogName(e), n, tris, tostring(rep.parts), tostring(rep.triangles), tostring(rep.ball_triangles))
    end
    return any
end

-- the first frame the module draws a wearer (play), and the voice line kept out while a voiceless custom skin is worn (5's lines 5 and 8)
local voice_next = 0
hook.Add("Think", "gsa1_skinsfile", function()
    F.Think()
    F.CsDrawn()
    local C = GSA1.Char
    local e = C and C.skin
    if not (e and e.custom) then return end
    if not C.gsa1SkinDrawnSaid and C.batches and e.loaded then
        local tris, mine = 0, 0
        for i = 1, tonumber(C.batches.count) or 0 do
            local b = C.batches[i]
            if type(b) == "table" then
                tris = tris + (tonumber(b.tris) or 0)
                if b.archive == e.loaded.archive then mine = mine + (tonumber(b.tris) or 0) end
            end
        end
        if tris > 0 then
            C.gsa1SkinDrawnSaid = true
            local rep = e.report or {}
            log("self-check: %s drawn (play): %d triangles of its parts this frame, of %d (libsa1's report: %s parts, %s triangles, ball %s)", F.LogName(e), mine, tris,
                tostring(rep.parts), tostring(rep.triangles), tostring(rep.ball_triangles))
        end
    end
    parts_check(C, e)
    if not e.voice and gsa1 and gsa1.SkinState and SysTime() >= voice_next then
        voice_next = SysTime() + 1
        local ok, st = pcall(gsa1.SkinState, C.id)
        if ok and type(st) == "table" and (tonumber(st.voices_muted) or 0) > 0 and not C.gsa1VoiceSaid then
            C.gsa1VoiceSaid = true
            local a = gsa1.AudioStatus and gsa1.AudioStatus() or {}
            log("self-check: %s: voice off: %d voice lines kept out of the mixer so far; the mixer took %s sound events meanwhile (all characters)", F.LogName(e), tonumber(st.voices_muted) or 0,
                tostring(a.events or "?"))
        end
    end
end)

-- THE LIFE ICON (3.9.6, H2): the HUD's seam (feat/cl_hud.lua H.Paint) asks for a lives record of CON_REGULAR 12-19; a material of the skin archive's HUD position, or nil (the game's)
GSA1.Hud = GSA1.Hud or {}
function F.HudPosition(e)
    local rep = e and e.report
    for _, p in ipairs(type(rep) == "table" and type(rep.pictures) == "table" and rep.pictures or {}) do
        if type(p) == "table" and p.set == "hud" and p.status == "ok" then return tonumber(p.position) end
    end
    return nil
end
GSA1.Hud.LifeFilter = function(C, part, archive, tex, flags, sharp)
    if not (part and bit.band(part, 2) ~= 0 and tex and tex >= 12 and tex <= 19) then return nil end
    local e = C and C.skin
    if not (e and e.custom and e.use_life_icon and e.loaded and F.LifeOn(e)) then return nil end
    local H = GSA1.Hud
    local con = H.ConArchive and H.ConArchive(C.kind)
    if con == nil or archive ~= con or not H.Material then return nil end
    local pos = F.HudPosition(e)
    if not pos then return nil end
    local m = H.Material(0, e.loaded.archive, pos, flags or 0, sharp)
    if m and not e.lifeSaid then
        e.lifeSaid = true
        log("self-check: %s's life icon drawn over the lives icon (CON_REGULAR %d), archive %s position %d", F.LogName(e), tex, tostring(e.loaded.archive), pos)
    end
    return m
end

-- CHANGES AT ONCE ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function worn_custom(e)
    local out = {}
    for _, C in ipairs(K.Worn and K.Worn() or {}) do
        if C.skin and C.skin.custom and (e == nil or C.skin.id == e.id) then out[#out + 1] = C end
    end
    return out
end
function F.ApplyAll(e, what)
    for _, x in ipairs(e and { e } or (function()
        local t = {}
        for _, id in ipairs(K.ORDER) do if K.SKINS[id] and K.SKINS[id].custom then t[#t + 1] = K.SKINS[id] end end
        return t
    end)()) do F.ApplySettings(x) end
    local n = 0
    for _, C in ipairs(worn_custom(e)) do
        if C.skin ~= e and e ~= nil then C.skin.voice = e.voice end
        if what ~= "voice" and K.ApplyAnim then K.ApplyAnim(C) end
        if what ~= "anim" and K.ApplyVoice then K.ApplyVoice(C) end
        n = n + 1
    end
    return n
end
if cvars and cvars.AddChangeCallback then
    -- (land-b1b, r1b-final's LOW: the owner's log records the choice; Character Select's circle wears a skin with libsa1's defaults, sa1_frontend.c:592's anim 0)
    -- (1.0.0-beta1b2: sadc docs/research/gsa1_100_jitter.md 9's G-SA1 lines; the words of the value now in use, F.Plant's)
    cvars.AddChangeCallback("gsa1_skins_plant", function(_, _, v)
        local n = F.ApplyAll(nil, "anim")
        log("custom skins' feet: %s (gsa1_skins_plant %s): %d worn skins changed at once", FEET_LOG[F.Plant()] or "?", tostring(v), n)
    end, "gsa1_skinsfile")
    cvars.AddChangeCallback("gsa1_skins_rims", function(_, _, v)
        local n = F.ApplyAll(nil, "anim")
        local sup = gsa1 and gsa1.SUPER or {}
        log("custom skins' limb edges held where the game welds Sonic's: %s (gsa1_skins_rims %s): %d worn skins changed at once%s", v == "0" and "off" or "on", tostring(v), n,
            (not sup.SKIN_ANIM_NO_RIMS) and "; this G-SA1 module cannot hold them (it has no SKIN_ANIM_NO_RIMS)" or ((not F.AnyStitched()) and "; the stitch is off, so nothing is held" or ""))
    end, "gsa1_skinsfile")
    cvars.AddChangeCallback("gsa1_skins_stitch", function(_, _, v)
        local n = F.ApplyAll(nil, "anim")
        log("custom skins' stitch: %s (gsa1_skins_stitch %s): %d worn skins changed at once; Character Select's circle always shows Sonic's own way (like Sonic's welds)",
            STITCH_WORDS[tonumber(v) or -1] or "?", tostring(v), n)
    end, "gsa1_skinsfile")
    cvars.AddChangeCallback("gsa1_skins_colors", function(_, _, v)
        local n = F.ApplyAll(nil, "anim")
        log("custom skins' own colours %s: %d worn skins now in %s colours", v == "0" and "off" or "on", n, v == "0" and "the game's" or "their own")
    end, "gsa1_skinsfile")
    cvars.AddChangeCallback("gsa1_skins_voice", function(_, _, v)
        local n = F.ApplyAll(nil, "voice")
        log("custom skins' voice setting %s: %d worn skins %s", v == "0" and "off" or "on", n, v == "0" and "speak with Sonic's voice" or "follow their skin.ini")
    end, "gsa1_skinsfile")
    cvars.AddChangeCallback("gsa1_skins_custom", function() F.Scan("Load custom skins changed") end, "gsa1_skinsfile")
    -- 1.0.0-beta2 (beta 1c's part): the upgrades, the glow and the quills at once on every custom wearer; Super Sonic re-makes a custom wearer where it stands (feat/cl_super.lua's
    -- option_changed, after S.RECREATE_DELAY)
    local function needs() return F.Has1c() and "" or ("; this G-SA1 module " .. F.NEEDS_B2 .. ": nothing is sent") end
    cvars.AddChangeCallback("gsa1_skins_super", function(_, _, v)
        if P and P.Refresh then P.Refresh("Super Sonic on custom skins") end
        log("custom skins can turn Super Sonic: %s (gsa1_skins_super %s): a custom skin you wear is made again where it stands%s", v == "0" and "off" or "on", tostring(v), needs())
    end, "gsa1_skinsfile")
    cvars.AddChangeCallback("gsa1_skins_upgrades", function(_, _, v)
        local n = F.ApplyAll(nil, "anim")
        log("upgrade models on custom skins: %s (gsa1_skins_upgrades %s): %d worn skins changed at once%s", UPG_WORDS[F.Upgrades()] or "?", tostring(v), n, needs())
    end, "gsa1_skinsfile")
    cvars.AddChangeCallback("gsa1_skins_aura", function(_, _, v)
        local n = F.ApplyAll(nil, "anim")
        log("a custom skin's Light Speed glow: %s (gsa1_skins_aura %s): %d worn skins changed at once%s", F.AuraShells() and "always a glow in its shape" or "its own aura model when it has one",
            tostring(v), n, needs())
    end, "gsa1_skinsfile")
    cvars.AddChangeCallback("gsa1_skins_quills", function(_, _, v)
        local n = F.ApplyAll(nil, "anim")
        log("custom skins' quills sway like Sonic's: %s (gsa1_skins_quills %s): %d worn skins changed at once (a skin's own Quills row wins)%s", v == "1" and "on" or "off", tostring(v), n,
            needs())
    end, "gsa1_skinsfile")
end
-- a skin's own setting changed (the Mods page's rows): at once. (land-b1b, r1b-final's LOW: one log line, so the owner's log records the choice; the skin by
-- F.LogName: its folder when its name comes from a mod.ini)
function F.SkinChanged(e, key)
    if not e then return end
    local name = P and P.SkinConVarName and P.SkinConVarName(e, key)
    local c = name and GetConVar and GetConVar(name)
    local v = c and c:GetString() or "?"
    if key == "on" then
        F.ApplySettings(e)
        log("%s: its own setting \"%s\" is now %s (%s): %s", F.LogName(e), key, tostring(v), tostring(name), v == "0" and "left the lists at once" or "on the lists at once")
        if P and P.Refresh then P.Refresh("on / off") end
        return
    end
    local n = F.ApplyAll(e, (key == "voice") and "voice" or ((key == "stitch" or key == "colors" or key == "quills") and "anim" or nil))
    local now = ""
    if key == "stitch" then
        now = sformat("; now %s%s; Character Select's circle always shows Sonic's own way (like Sonic's welds)", STITCH_WORDS[F.Stitch(e)] or "stitched",
            (tonumber(v) or -1) < 0 and " (as every custom skin)" or "")
    elseif key == "quills" then
        now = sformat("; the quills now %s%s%s", F.QuillsOn(e) and "sway like Sonic's" or "stay still", (tonumber(v) or -1) < 0 and " (as every custom skin)" or "",
            F.Has1c() and "" or ("; this G-SA1 module " .. F.NEEDS_B2 .. ": nothing is sent"))
    end
    log("%s: its own setting \"%s\" is now %s (%s): %d worn changed at once%s", F.LogName(e), key, tostring(v), tostring(name), tonumber(n) or 0, now)
end

-- THE MODS PAGE'S ROWS (feat/cl_modspage.lua) -----------------------------------------------------------------------------------------------------------------------------------------------------------
local STATUS = { refused = "refused", waits = "waits", off = "off" }
function F.Status(row)
    local e = row.entry
    if not e then return "refused: " .. tostring(row.why or "?") end
    if e.broken then return "refused: " .. tostring(e.broken) end
    if e.waiting then return "waits: " .. tostring(e.waiting) end
    if e.off then return "off (its own switch below)" end
    if e.checking then return "checking" end
    local k, n = K.IndexOf(e.id)
    return sformat("ready, %d/%d on Sonic", k, n)
end
-- a block's first line (live on the page: checking -> ready)
function F.HeadLine(row)
    local e = row.entry
    local kind = row.kind == "modloader" and "Mod Loader mod" or (row.entry and "skin.ini skin" or "a folder")
    local title = e and tostring(e.char_name or e.title) or tostring(row.folder_name)      -- (the page is the screen: a mod's own name may show here, never in the log)
    return sformat("%s/%s: %s (%s), %s", tostring(row.char_folder), tostring(row.folder_name), title, kind, F.Status(row))
end
-- the block's read-out under its rows: the files, the roles, the keys' sources, the notes
function F.DetailLines(row)
    local e = row.entry
    if not e then return {} end
    local out = {}
    out[#out + 1] = sformat("Console name %s; %d model files (%d bytes)%s; upgrades %s (the upgrade circle %s: %s); voice %s; glow %s; trails %s; glow while Super %s", e.id, #e.models,
        e.model_bytes or 0, e.kind == "modloader" and " from its data INI" or "", tostring(e.ini_upgrades), CIRCLE[e.upgrade_model_compatibility] or "red", F.UpgradeWords(e),
        F.VoiceWords(e), F.GlowWords(e), F.TrailWords(e), F.SuperGlowWords(e))
    -- 1.0.0-beta2 (beta 1c's part): Super Sonic on this skin, and its parts (the report's numbers)
    local sx = type(e.super) == "table" and e.super or nil
    out[#out + 1] = sformat("Super Sonic: it %s%s", F.SuperWords(e), sx and sformat(" (super body %s%s)", sx.body, sx.ball and (", super ball " .. sx.ball) or ", the game's Super ball") or "")
    local rep = e.report
    if type(rep) == "table" and type(rep.files) == "table" then
        local roles = {}
        for _, f in ipairs(rep.files) do
            if type(f) == "table" then roles[#roles + 1] = (ROLE_WORDS[tostring(f.role)] or tostring(f.role)) .. " " .. tostring(f.name) end
        end
        if #roles > 0 then out[#out + 1] = "Files: " .. table.concat(roles, ", ") end
        out[#out + 1] = sformat("Drawn: %s parts, %s triangles, ball %s triangles", tostring(rep.parts), tostring(rep.triangles), tostring(rep.ball_triangles))
        if F.Has1c() then
            out[#out + 1] = sformat("Its own aura model: %s; quills: %s", (tonumber(rep.aura_parts) or 0) > 0 and sformat("%d parts", tonumber(rep.aura_parts) or 0) or "none (a glow in its shape)",
                (tonumber(rep.quills_points) or 0) > 0 and sformat("%d points, %d behind the game's line, %s", tonumber(rep.quills_points) or 0, tonumber(rep.quills_moved) or 0,
                    F.QuillsOn(e) and "they sway" or "still")
                or "its head is not built like Sonic's: still")
        end
    else
        local rels = {}
        for _, m in ipairs(e.models) do rels[#rels + 1] = m.rel end
        out[#out + 1] = "Files: " .. table.concat(rels, ", ")
    end
    for _, l in ipairs(e.model_lines or {}) do out[#out + 1] = l end
    local srcs = {}
    for _, r in ipairs(I.KEYS) do
        local s = e.key_source and e.key_source[r.key]
        if s and s ~= "default" then srcs[#srcs + 1] = r.key .. " from " .. (s == "mod" and "the mod" or s) end
    end
    if #srcs > 0 then out[#out + 1] = "Keys: " .. table.concat(srcs, ", ") .. "; the others their defaults" end
    if e.ini then
        if e.ini.prose > 0 then out[#out + 1] = sformat("skin.ini: %d lines of plain words skipped; %d unknown keys", e.ini.prose, e.ini.unknown) end
        for _, n in ipairs(e.ini.notes) do out[#out + 1] = sformat("skin.ini line %d: %s", n.line, n.text) end
    end
    if e.trail_nohue then out[#out + 1] = "trail_color has no hue (a grey): the trails stay the game's blue" end
    return out
end
function F.HelpLines()
    return {
        "G-SA1 never changes your skin.ini or any file in a skin folder. auto_generate_name=true: the name is made each time the game starts; false: your picture at name_tex_location is used "
            .. "(if it is missing or unreadable, the made one, and the log says why). The same for the nameplate. Each skin's \"Name picture\" choice below can override it without changing your file.",
        "The model's pictures go in the skin's textures folder as the mod ships them (a .pvmx pack, a .pvm, or a folder with an index.txt named after the game's archive, SONIC for Sonic); for a "
            .. "skin.ini skin also textures/index.txt or 0.png, 1.png, ...; PNG, JPG, DDS, PVR, PVM and PVMX are read. A missing picture is drawn as a magenta and black checkerboard.",
        "Every line of skin.ini, with its default: type gsa1_skins_help in the console, or read \"Making a custom skin\" in G-SA1's documents. The log's lines about skins start with \"skins\".",
    }
end

if P and P.AddGlobalRows then
    P.AddGlobalRows(10, "gsa1_skins", function(panel)
        panel:CheckBox("Load custom skins from garrysmod/data/gsa1/skins", "gsa1_skins_custom")
        panel:ControlHelp("Each folder garrysmod/data/gsa1/skins/<character>/<skin>/ with a skin.ini, or a Sonic Adventure DX Mod Loader mod with its mod.ini, is a skin: on Character Select "
            .. "(Up / Down), as a follower, by its name in the console. Off: none is read and they leave the lists at once; one you are wearing keeps its look until you switch character.")
        panel:Button("Look in the skins folder again", "gsa1_skins_rescan")
        panel:ControlHelp("After you add, change or remove a skin, its pictures or its skin.ini. This page also looks by itself every 2 seconds while it is open, and opening Character Select looks too.")
        local sup = gsa1 and gsa1.SUPER or {}
        -- 1.0.0-beta1b2 (sadc docs/research/gsa1_100_jitter.md 4.9; the owner's answer 44): the feet are a choice of three
        P.Combo(panel, "Custom skins: feet", "gsa1_skins_plant", { { 1, "Feet like Sonic's own (smooth)" }, { 2, "Always on the floor (smooth)" }, { 0, "Off: where Sonic's body puts the skin" } })
        panel:ControlHelp("Feet like Sonic's own (the default): the skin's feet stand where Sonic's own feet are, and its body bobs with his in a run, so it moves like Sonic and is never snapped "
            .. "to the floor; only the skin's own size is corrected, smoothly from one game step to the next. Always on the floor: its lowest foot is on the floor at each game step and moves "
            .. "smoothly in between (flatter, like beta 1b but without its shaking). Off: drawn where Sonic's body puts it, so a skin of other proportions may sink into the floor or stand off it. "
            .. "In play at once; Character Select's circle always shows feet like Sonic's own.")
        if not sup.SKIN_ANIM_PLANT_FLOOR then P.Greyed(panel, "(This G-SA1 module has no smooth feet: the two \"on\" choices both keep its own feet rule; it needs the 1.0.0-beta1b2 module.)") end
        P.Combo(panel, "Stitch custom skins where their pieces meet", "gsa1_skins_stitch", { { 1, "On, like Sonic's own welds" }, { 2, "On, both pieces meet halfway" }, { 0, "Off: solid pieces" } })
        panel:ControlHelp("The pieces of a custom skin are joined where they meet, as the game joins Sonic's own limbs (elbows, wrists, knees, toes, fingers), so no gap opens there: the game's own "
            .. "welds where the skin is built on Sonic's numbering, and the points its maker put on top of each other or very close together. Like Sonic's own welds: the lower piece joins the "
            .. "upper one. Halfway: both meet in the middle (fewer creases on a bent knee). Off: solid pieces (small gaps can open in a sprint). In play at once; Character Select's circle "
            .. "always shows Sonic's own way (like Sonic's welds).")
        if not (sup.SKIN_ANIM_NO_STITCH and sup.SKIN_ANIM_STITCH_HALF) then P.Greyed(panel, "(This G-SA1 module cannot stitch: it needs the 1.0.0-beta1b module.)") end
        -- 1.0.0-beta1b2 (4.6 with its Review; the owner's answer 46: "only join the limbs that should be joined"): the edges held at the game's own welds only; greyed while it can do nothing
        local rims = panel:CheckBox("Hold the limbs' edges together where the game welds Sonic's", "gsa1_skins_rims")
        if rims then
            local baseThink = rims.Think
            rims.Think = function(self)
                if baseThink then baseThink(self) end
                local s = gsa1 and gsa1.SUPER or {}
                local usable = s.SKIN_ANIM_NO_RIMS ~= nil and F.AnyStitched()
                if usable ~= self.gsa1Usable then
                    self.gsa1Usable = usable
                    if self.SetEnabled then self:SetEnabled(usable and true or false) end
                end
            end
        end
        panel:ControlHelp("Where the game itself welds Sonic's limbs (elbows, wrists, knees, toes, fingers), a limb piece's open edge that lies close to the next piece is held to that piece at "
            .. "every game step, so no gap opens there even where its maker's points do not meet exactly. The limbs that sit inside the body piece (shoulders, hips, neck, wrist to hand, ankles) "
            .. "are never held: the game does not weld them on Sonic either. Off: only the points that meet are joined. In play at once; greyed while no custom skin is stitched (the stitch "
            .. "off, and no skin's own Stitch row on). Character Select's circle always holds them.")
        if not sup.SKIN_ANIM_NO_RIMS then P.Greyed(panel, "(This G-SA1 module cannot hold the limbs' edges: it needs the 1.0.0-beta1b2 module.)") end
        panel:CheckBox("Custom skins use their own glow and trail colours", "gsa1_skins_colors")
        panel:ControlHelp("A skin.ini's glow_color and trail_color (the Light Speed glow and its sparkles and streaks). trail_color gives the colour's hue only, at the game's own brightness: a "
            .. "grey, white or black keeps the game's blue (the log says so). Off: the game's blue for every custom skin. At once.")
        if not sup.SKIN_ANIM_GLOW_GAME then P.Greyed(panel, "(This G-SA1 module cannot switch the glow colour at once: it needs the 1.0.0-beta1b module.)") end
        panel:CheckBox("Custom skins follow their skin.ini voice setting", "gsa1_skins_voice")
        panel:ControlHelp("A skin.ini with voice=false is silent: no voice lines, every sound effect stays. Off: every custom skin speaks with Sonic's voice. At once (on Character Select from the "
            .. "next time the skin is shown).")
        panel:CheckBox("Skins use their own life icon in the HUD", "gsa1_skins_life_icon")
        panel:ControlHelp("A skin's own lives icon (its skin.ini's use_life_icon, or the icon a Mod Loader mod's pictures carry) replaces the character's icon by the lives. Off: always the game's icon.")
        -- 1.0.0-beta2 (beta 1c's part; plan100b2/1c section 10; the owner's answers 35, 37-39): each greyed, and sending nothing, while the module's skin_file is below 2
        local has = F.Has1c()
        local function grey(ctl)
            if not has and ctl and ctl.SetEnabled then ctl:SetEnabled(false) end
            return ctl
        end
        grey(panel:CheckBox("Custom skins can turn Super Sonic", "gsa1_skins_super"))
        panel:ControlHelp("A custom skin that has its own Super Sonic files turns Super the way Sonic does (the Super Sonic page: its rings, the jump and the action button, the key), with its "
            .. "own Super body and ball. A skin without Super Sonic files never turns Super. Off: no custom skin turns Super. Changing it re-makes a custom skin you are wearing where it "
            .. "stands. Metal Sonic, Mecha Sonic and followers never turn Super.")
        grey(P.Combo(panel, "Upgrade models on custom skins", "gsa1_skins_upgrades", { { 0, "As each skin says" }, { 1, "Only a skin's own pieces" }, { 2, "None" } }))
        panel:ControlHelp("As each skin says (its skin.ini's upgrade_model_compatibility, or for a Mod Loader skin what its files carry): its own upgrade pieces, and the game's where they "
            .. "fit its skeleton. Only a skin's own pieces: never the game's. None: every custom skin keeps its plain parts. The Upgrades panel still decides which upgrades show. At once.")
        grey(P.Combo(panel, "A custom skin's Light Speed glow", "gsa1_skins_aura", { { 0, "Its own aura model when it has one" }, { 1, "Always a glow in the skin's shape" } }))
        panel:ControlHelp("Its own aura model when it has one: drawn the way the game draws its aura (some skins' aura is small), else a glow in the skin's shape. Always a glow in the "
            .. "skin's shape, like Metal Sonic's. At once.")
        grey(panel:CheckBox("Custom skins' quills sway like Sonic's", "gsa1_skins_quills"))
        panel:ControlHelp("The game's own quill sway on the skin's head, with the angles the game works out for Sonic at that moment. Off (the default): the quills stay as the model has "
            .. "them. A skin whose head is not built like Sonic's stays still (its block below says so). Each skin's own Quills row can choose for it alone. At once.")
        if not has then P.Greyed(panel, "(These four rows need the 1.0.0-beta2 module: this G-SA1 module draws a custom skin's plain parts only.)") end
    end)
end
local PIC_CHOICES = { { 0, "As its skin.ini says (auto_generate_...)" }, { 1, "Made by G-SA1" }, { 2, "Your own picture (the skin.ini's place)" } }
local OWN = "As for every custom skin (the rows above)"
if P and P.AddSkinRows then
    P.AddSkinRows(100, "gsa1_skin", function(panel, e)
        local where = tostring(e.char_folder) .. "/" .. tostring(e.folder_name)
        panel:CheckBox("On: " .. where .. " is on Character Select, a follower and in the console", P.SkinConVarName(e, "on"))
        panel:ControlHelp("Off: it leaves Character Select and the followers at once, and gsa1_spawn with its name gives Sonic. The Character page's own list and the menubar's are made once a "
            .. "session, so they may still name it until you restart; picking it there gives Sonic too.")
        P.Combo(panel, "Stitch", P.SkinConVarName(e, "stitch"), { { -1, OWN }, { 1, "On, like Sonic's own welds" }, { 2, "On, both pieces meet halfway" }, { 0, "Off: solid pieces" } })
        P.Combo(panel, "Glow and trail colours", P.SkinConVarName(e, "colors"), { { -1, OWN }, { 1, "Its own (glow_color, trail_color)" }, { 0, "The game's blue" } })
        P.Combo(panel, "Voice", P.SkinConVarName(e, "voice"), { { -1, OWN }, { 1, "As its skin.ini's voice line" }, { 0, "Sonic's voice" } })
        P.Combo(panel, "Name picture", P.SkinConVarName(e, "name"), PIC_CHOICES)
        P.Combo(panel, "Nameplate picture", P.SkinConVarName(e, "platepic"), PIC_CHOICES)
        panel:ControlHelp("Your own picture is used only where the skin.ini's place has one G-SA1 reads; otherwise the made one, and the log says why. Your skin.ini is never changed.")
        P.Combo(panel, "Life icon", P.SkinConVarName(e, "life"), { { -1, OWN }, { 1, "Its own, when it has one" }, { 0, "The game's" } })
        if e.kind == "modloader" then
            if e.key_source and e.key_source.char_nameplate == "skin.ini" then
                P.Greyed(panel, "Nameplate text: its skin.ini's char_nameplate (a skin.ini line always wins)")
            else
                P.Combo(panel, "Nameplate text", P.SkinConVarName(e, "plate"), { { 0, "BY and the mod's author" }, { 1, "The skin's own name" } })
            end
        end
        -- 1.0.0-beta2 (beta 1c's part; plan100b2/1c section 10; the owner's answer 38): this skin's own quills row; its Super Sonic, live (checking -> what its files say)
        local qc = P.Combo(panel, "Quills", P.SkinConVarName(e, "quills"), { { -1, OWN }, { 1, "Sway like Sonic's" }, { 0, "Stay still" } })
        if not F.Has1c() then
            if qc and qc.SetEnabled then qc:SetEnabled(false) end
            P.Greyed(panel, "Quills, Super Sonic and the upgrade pieces on custom skins need the 1.0.0-beta2 module")
        end
        if P.Live then P.Live(panel, function() return "Super Sonic: it " .. F.SuperWords(e) end) end
    end)
end
-- each per-skin ConVar's change, at once (the ConVars are made at registration: callbacks are added once per name)
F.cbs = F.cbs or {}
local function hook_skin_cvars()
    if not (cvars and cvars.AddChangeCallback and P and P.cvs) then return end
    for id, t in pairs(P.cvs) do
        for key in pairs(t) do
            local name = P.SkinConVarName(id, key)
            if not F.cbs[name] then
                F.cbs[name] = true
                cvars.AddChangeCallback(name, function() F.SkinChanged(K.SKINS[id], key) end, "gsa1_skinsfile")
            end
        end
    end
end
F.HookSkinConVars = hook_skin_cvars

-- THE CONSOLE'S EXTRAS (each beside a control or a read-out) ---------------------------------------------------------------------------------------------------------------------------------------------
if concommand and concommand.Add then
    concommand.Add("gsa1_skins_rescan", function()
        local r = F.Scan("Look in the skins folder again")
        hook_skin_cvars()
        say("G-SA1: looked in the skins folder: %s", tostring(r))
    end, nil, "G-SA1: look in garrysmod/data/gsa1/skins again (Q menu > Options > G-SA1 > Mods)")
    concommand.Add("gsa1_skins_list", function()
        for _, row in ipairs(F.found) do say("%s", F.HeadLine(row)) end
        if #F.found == 0 then say("no custom skin folder found") end
        local ps = P and P.stats
        if ps then say("the Mods page this session: %d looks while shown (the last %s), %d changes seen, %d frames skipped while hidden", ps.looks, ps.lastLook and sformat("%.0f s ago",
            RealTime() - ps.lastLook) or "never", ps.changes, ps.hidden_skips) end
    end, nil, "G-SA1: list the custom skins found (Q menu > Options > G-SA1 > Mods)")
    concommand.Add("gsa1_skins_check", function()
        for _, row in ipairs(F.found) do
            say("%s", F.HeadLine(row))
            for _, l in ipairs(F.DetailLines(row)) do say("    %s", l) end
        end
    end, nil, "G-SA1: each custom skin's files and libsa1's numbers (Q menu > Options > G-SA1 > Mods)")
    concommand.Add("gsa1_skins_help", function()
        for _, r in ipairs(I.KEYS) do say("%s: %s. Values: %s. Default: %s.", r.key, r.help, r.values, r.doc_default) end
    end, nil, "G-SA1: every line a skin.ini may have, with its default")
end

-- AT LOAD: the reader's self-check on G-SA1's own sample, the scan, the module ------------------------------------------------------------------------------------------------------------------------------
function F.SelfCheckReader()
    local sample = table.concat({ "## G-SA1's own sample", "skin_for=Sonic", "char_name=Sample Rider (Two)", "char_color=#12ab9f ## a colour",
        "name_tex_location=[skin folder]/HUD/name.png", "This line is plain words.", "voice=false", "glow_color=7f00ff", "trail_color=00ffcc", "use_life_icon=no", "" }, "\r\n")
    local p, why = I.Parse(sample)
    if not p then return sformat("self-check: the skin.ini reader on G-SA1's own sample: failed (%s)", tostring(why)) end
    local n = 0
    for _ in pairs(p.given) do n = n + 1 end
    local _, hue = I.HasHue(p.keys.trail_color or "")
    return sformat("self-check: the skin.ini reader on G-SA1's own sample: %d keys, %d line of plain words, %d notes; the three keys of answer 33: voice %s, glow %s, trail hue %d read "
        .. "from the sample", n, p.prose, #p.notes, tostring(p.keys.voice), tostring(p.keys.glow_color), math.floor((hue or 0) + 0.5))
end
function F.NamesLine()
    local _, chars = list(ROOT, I.CAPS.character_folders)
    local out = {}
    for _, c in ipairs(chars) do
        local _, skins = list(ROOT .. "/" .. c, 16)
        out[#out + 1] = "\"" .. c .. "\"" .. (#skins > 0 and (" (" .. table.concat((function()
            local q = {}
            for i, s in ipairs(skins) do q[i] = "\"" .. s .. "\"" end
            return q
        end)(), ", ") .. ")") or "")
    end
    local okm, why = module_files()
    -- file.Time on a found skin's model file: a date (seconds since 1970), so the Mods page's look sees an edit of the same size (r1b-fix-gsa1)
    local tword = "no custom skin to ask"
    for _, row in ipairs(F.found) do
        local e = row.entry
        local m = e and e.models and e.models[1]
        if m then
            local t = ftime(e.folder .. "/" .. m.rel)
            tword = t > 1e9 and "yes (a model file's time is a date)" or sformat("no (it gives %s): an edit of the same size shows only after Look in the skins folder again", tostring(t))
            break
        end
    end
    return sformat("self-check: file.Find in DATA: names as found %s; module file skins: %s; file.Time in DATA: %s", #out > 0 and table.concat(out, ", ") or "(no skins folder)",
        okm and ("yes (libsa1 " .. tostring(gsa1.LIBSA1_VERSION) .. ")") or ("no: " .. tostring(why)), tword)
end
function F.SettingsLine()
    local out = {}
    for id, t in pairs(P and P.cvs or {}) do
        for key, c in pairs(t) do
            local d = GSA1.CONVARS[P.SkinConVarName(id, key)]
            if c and d and c:GetString() ~= d.default then out[#out + 1] = sformat("%s %s", P.SkinConVarName(id, key), c:GetString()) end
        end
    end
    table.sort(out)
    return sformat("self-check: per-skin settings from your last session: %s", #out > 0 and table.concat(out, ", ") or "none changed")
end

F.loading = true
F.Scan("load")
F.loading = nil
hook_skin_cvars()
log("%s", F.SelfCheckReader())
log("%s", F.NamesLine())
log("%s", F.SettingsLine())
-- the Mod Loader reader (feat/cl_skinsmod.lua) loads after this file: one frame later the folder is read again with it (cl_skinsmod.lua may also call GSA1.SkinsFile.Rescan at its own end)
if timer and timer.Simple then
    timer.Simple(0, function()
        if F.pending then
            local why = GSA1.SkinsMod and "the Mod Loader reader loaded" or "after load"
            F.Resume(F.StartJob("at load", why), F.BUDGET_MS)       -- (its first step in this frame, the rest in the next frames' Think)
        end
    end)
end
