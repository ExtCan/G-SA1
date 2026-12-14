-- G-SA1 animation files (1.0.0-beta2; the owner, rounds plan 14.1ax "the ability to load .saanim files for custom animations", 14.1bl answer 10 "The custom .saanim support will also be able to be added
-- the emote wheel"; sadc docs/research/gsa1_100_photo.md 6.5-6.8 with RX.13, 9; gsa1_100_b2.md 4.2 b2-cast): the folders garrysmod/data/gsa1/anims/<character>/, reading them, and what the cast, the emote wheel
-- and the Emote wheel page's "Animation files" list use.
--   * WHERE: gsa1/anims/<folder>/<name>.saanim (a person's file: SA Tools, Blender) and <name>.saanim.dat (a pose G-SA1 made: Garry's Mod writes .dat, not .saanim; photo 6.9). <folder> is the character's
--     (photo 6.5): sonic (Sonic, both Super Sonics, every Sonic skin), tails, knuckles, amy, big, gamma, eggman, tikal. The folder says whose a file is; the part count only checks it.
--   * READING: names only from file.Find of that folder (RX.13: a name read back, from emote_wheel.txt or a cast list, is only matched among them, by exact name, never joined into a path); a name with a control
--     character, a tab, a slash, a colon or two dots, or over 96 characters, is skipped with a line; file.Size first and nothing over 16 MB read; read again only when its size or time changed. The module never
--     opens a file: Lua gives gsa1.MotionLoad the bytes (libsa1 checks every field, photo 6.4). At most 1,024 files a folder are listed.
--   * PLAYING: gsa1.EmoteQueue with a "file" step (the cast's Animation Player, feat/cl_cast.lua; the wheel's "file" body through feat/cl_wheel.lua's seams). Speed 1 = gsa1_anim_fps frames a second (60, or 30).
-- Nothing of a file is shipped, copied or written by this file; it never writes in the folders but to make them (file.CreateDir) so the owner sees where to put files.
GSA1 = GSA1 or {}
GSA1.Anims = GSA1.Anims or {}
local A = GSA1.Anims
local Ca = GSA1.Cast or {}
local cv = Ca.cv or {}

A.ROOT = "gsa1/anims"
A.folders = A.folders or {}         -- [folder] = { files = { [name] = entry }, order = { names }, skipped = { lines }, more = n, scanned = time }
A.made = A.made or false

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("anims", fmt, ...) end
end

function A.On()
    return not (cv.anims and not cv.anims:GetBool())
end
function A.Fps()
    local f = cv.fps and cv.fps:GetInt() or 60
    return f == 30 and 30 or 60
end
function A.HaveModule()
    return GSA1.mod ~= nil and gsa1 ~= nil and gsa1.MotionLoad ~= nil and (not GSA1.HasFeature or (GSA1.HasFeature("cast", 1)))
end
-- why the files cannot be read now (nil: they can)
function A.WhyNot()
    if not A.On() then return "Read animation files is off" end
    if not A.HaveModule() then return "this G-SA1 module has no animation files (the feature \"cast\" is needed)" end
    if gsa1.CAST and gsa1.CAST.MOTION == false then return "this libsa1 reads no animation files" end
    return nil
end

function A.PathOf(folder, name) return A.ROOT .. "/" .. folder .. "/" .. name end

-- the folders made on first use (DATA), so the owner sees where to put files
function A.MakeFolders()
    if A.made or not file or not file.CreateDir then return end
    A.made = true
    file.CreateDir("gsa1")
    file.CreateDir(A.ROOT)
    for _, f in ipairs(Ca.FOLDER_LIST or {}) do file.CreateDir(A.ROOT .. "/" .. f) end
end

-- the kinds a folder's files are for (photo 6.5)
function A.KindsOf(folder)
    local out = {}
    for k = 0, 8 do
        if Ca.FOLDERS and Ca.FOLDERS[k] == folder then out[#out + 1] = k end
    end
    return out
end

local function free_entry(e)
    if e and e.id and gsa1 and gsa1.MotionFree then
        local ok = gsa1.MotionFree(e.id)
        if not ok then A.busy = A.busy or {} A.busy[#A.busy + 1] = e.id end
    end
end

-- one file: its size first, the bytes only when it may be read, then the module's parser and the fit for each of its folder's kinds
local function read_one(folder, name, old)
    local path = A.PathOf(folder, name)
    local size = file.Size(path, "DATA") or -1
    local time = file.Time and file.Time(path, "DATA") or 0
    if old and old.size == size and old.time == time and (old.id or old.why) then return old, false end
    local e = { name = name, folder = folder, size = size, time = time, pose = Ca.IsPose and Ca.IsPose(name) or false, fits = {} }
    if size < 0 then
        e.why = "cannot be read"
    elseif size > (Ca.FILE_MAX or 16777216) then
        e.why = "too big (over 16 MB)"
    else
        local bytes = file.Read(path, "DATA")
        if type(bytes) ~= "string" then
            e.why = "cannot be read"
        else
            local id, info, code = gsa1.MotionLoad(bytes, name, A.Fps())      -- (bind_cast.cpp: MotionLoad(bytes [, name [, fps]]); the name is kept for MotionInfo and the log only)
            if not id then
                e.why = tostring(info or "refused")
                e.code = code
            else
                -- the module's own account of what it keeps (gsa1.MotionInfo: parts, frames, type, curves, desc, what a world's copy takes), else the load's answer
                if type(info) ~= "table" then info = {} end
                if gsa1.MotionInfo then
                    local mi = gsa1.MotionInfo(id, A.Fps())
                    if type(mi) == "table" then info = mi end
                end
                e.id, e.info = id, info
                e.parts, e.frames = tonumber(info.parts), tonumber(info.frames)
                e.desc = type(info.desc) == "string" and info.desc or ""
                for _, k in ipairs(A.KindsOf(folder)) do
                    local ok, warn = gsa1.MotionFits(id, k)
                    e.fits[k] = ok and (warn and "warn" or "ok") or tostring(warn or "does not fit")
                end
                local first = A.KindsOf(folder)[1]
                local f = first and e.fits[first]
                if f ~= "ok" and f ~= "warn" then e.why = f end
                e.warn = f == "warn" or nil
            end
        end
    end
    if old then free_entry(old) end
    return e, true
end

-- a folder's files, read again where they changed (force: everything again). Returns its table
function A.Scan(folder, force)
    if not (Ca.FOLDERS and A.KindsOf(folder)[1]) then return nil end
    local F = A.folders[folder] or { files = {}, order = {}, skipped = {}, more = 0 }
    A.folders[folder] = F
    if A.WhyNot() then return F end
    A.MakeFolders()
    local names = {}
    for _, pat in ipairs({ "*.saanim", "*.saanim.dat" }) do
        local found = file.Find(A.ROOT .. "/" .. folder .. "/" .. pat, "DATA") or {}
        for _, n in ipairs(found) do names[#names + 1] = n end
    end
    table.sort(names)
    local seen, order, skipped, more = {}, {}, {}, 0
    local changed = 0
    for _, n in ipairs(names) do
        if not seen[n] then
            seen[n] = true
            local ok, why = Ca.FileNameOK(n)
            if not ok then
                skipped[#skipped + 1] = string.format("a file skipped: %s", why)
            elseif #order >= (Ca.LIST_MAX or 1024) then
                more = more + 1
            else
                local e, new = read_one(folder, n, (not force) and F.files[n] or nil)
                if force and F.files[n] then free_entry(F.files[n]) end
                F.files[n] = e
                order[#order + 1] = n
                if new then changed = changed + 1 end
            end
        end
    end
    -- files gone: their animations freed (busy ones go when no world plays them)
    for n, e in pairs(F.files) do
        if not seen[n] then
            free_entry(e)
            F.files[n] = nil
        end
    end
    F.order, F.skipped, F.more, F.scanned = order, skipped, more, SysTime()
    if changed > 0 or #skipped > 0 then
        log("%s: %d animation files (%d read now)%s%s", folder, #order, changed, #skipped > 0 and string.format(", %d skipped", #skipped) or "", more > 0 and string.format(", %d more not listed", more) or "")
    end
    return F
end

function A.Rescan()
    A.busy = nil
    local n = 0
    for _, f in ipairs(Ca.FOLDER_LIST or {}) do
        local F = A.Scan(f)
        n = n + (F and #F.order or 0)
    end
    return n
end

-- RX.13: a name read back (a wheel line, a cast list) is matched only among the folder's own file.Find names, exactly; else nil, "missing" (nothing is read)
function A.Find(folder, name)
    if type(name) ~= "string" or not Ca.FileNameOK(name) then return nil, "missing" end
    local F = A.folders[folder]
    if not F or not F.scanned then F = A.Scan(folder) end
    local e = F and F.files[name]
    if not e then return nil, "missing" end
    return e
end

-- the entries a character can play (its folder's, that fit its body; a warning kept): a list for the Animation Player and the wheel's body chooser
function A.ListFor(kind)
    local folder = Ca.FolderOf and Ca.FolderOf(kind)
    if not folder then return {} end
    local F = A.folders[folder]
    if not F or not F.scanned then F = A.Scan(folder) end
    local out = {}
    for _, n in ipairs(F and F.order or {}) do
        local e = F.files[n]
        local fit = e and e.fits and e.fits[kind]
        if e and e.id and (fit == "ok" or fit == "warn") then out[#out + 1] = e end
    end
    return out
end

-- seconds at the set rate
function A.Seconds(e, speed)
    if not (e and e.frames) then return 0 end
    return e.frames / (A.Fps() * (tonumber(speed) or 1))
end

-- the Animation Player's step of a file (photo 4.7): { src = "file", index = its motion id, frames, name }
function A.StepOf(e, play, speed, link)
    if not (e and e.id) then return nil end
    return { src = "file", index = e.id, frames = e.frames, name = e.name, folder = e.folder, play = play or "once", speed = speed or 1, link = link }
end

-- plays one file on a character (the wheel's "file" body and the page's Preview on your character): one step through gsa1.EmoteQueue
function A.Play(C, name, opts)
    opts = opts or {}
    if not (C and C.id) then return false, "no character" end
    local why = A.WhyNot()
    if why then return false, why end
    local folder = Ca.FolderOf(C.kind)
    if not folder then return false, "this character has no animation folder" end
    local e, miss = A.Find(folder, name)
    if not e then return false, "missing: " .. tostring(name) end
    if not e.id then return false, tostring(e.why or miss) end
    local fit = e.fits and e.fits[C.kind]
    if fit ~= "ok" and fit ~= "warn" then return false, tostring(fit or "does not fit") end
    local steps = Ca.StepsOf({ A.StepOf(e, opts.play or (opts.loop and "loop") or (opts.hold and "hold") or "once", opts.speed, opts.link) })
    if not steps then return false, "no step" end
    local ok, err, code = gsa1.EmoteQueue(C.id, steps, opts.flags or 0, nil, A.Fps())
    if not ok then return false, tostring(err), code end
    return true
end

-- the page's line for a file
function A.RowText(e)
    if not e then return "" end
    local s
    if e.id then
        s = string.format("%s: %.1f s at %d a second, %d parts", e.name, A.Seconds(e), A.Fps(), e.parts or 0)
        if e.why then s = s .. "; " .. e.why elseif e.warn then s = s .. "; may be made for another character with the same number of parts (Sonic, Knuckles and Big have 73)" else s = s .. "; OK" end
        if e.info and e.info.curves then s = s .. "; asks for curves: plays with straight lines, as the game" end
        if e.desc and e.desc ~= "" then s = s .. " (" .. e.desc .. ")" end
    else
        s = string.format("%s: refused: %s", e.name, tostring(e.why))
    end
    return s
end

-- the Emote wheel page's section "Animation files" (photo 6.8, 9): the two settings, each folder's files, Rescan, Preview. Built through feat/cl_wheel.lua's page hook (GSA1.Anims.PageSection)
function A.PageSection(panel)
    if not panel then return end
    panel:Help("Animation files")
    panel:CheckBox("Read animation files (.saanim) from garrysmod/data/gsa1/anims/<character>/", "gsa1_anims")
    panel:ControlHelp("Folders: sonic (Sonic, both Super Sonics and every Sonic skin), tails, knuckles, amy, big, gamma, eggman, tikal. Poses G-SA1 saves are .saanim.dat files there too (take the .dat off to open one in SA Tools).")
    local combo = panel:ComboBox("Animation files play at", "gsa1_anim_fps")
    if combo and combo.AddChoice then
        combo:AddChoice("60 frames a second", "60")
        combo:AddChoice("30 frames a second", "30")
    end
    panel:ControlHelp("At speed 1. Which one SA Tools and Meme Maker mean is not known: compare by eye.")
    panel:Button("Rescan the folders", "gsa1_anims_rescan")
    panel:Button("Preview the chosen file on your character", "gsa1_anims_preview")
    local why = A.WhyNot()
    panel:Help(why and ("Not read now: " .. why) or "Each folder's files (name, length, parts, OK or why it was refused):")
    for _, f in ipairs(Ca.FOLDER_LIST or {}) do
        local F = A.folders[f]
        local n = F and #F.order or 0
        panel:ControlHelp(string.format("%s (%d)", f, n))
        if F then
            for _, name in ipairs(F.order) do panel:ControlHelp("  " .. A.RowText(F.files[name])) end
            for _, s in ipairs(F.skipped) do panel:ControlHelp("  " .. s) end
            if (F.more or 0) > 0 then panel:ControlHelp(string.format("  %d more files are not listed (at most 1,024 a folder)", F.more)) end
        end
    end
end

-- the page's chosen file for Preview (the cast panel's list sets it too)
A.chosen = A.chosen or nil
if concommand then
    concommand.Add("gsa1_anims_rescan", function()
        local n = A.Rescan()
        if GSA1.Chat then GSA1.Chat("animation files: %d listed (%s)", n, A.WhyNot() or "read") end
    end, nil, "G-SA1: read the animation folders again (Q menu > Options > G-SA1 > Emote wheel, Animation files)")
    concommand.Add("gsa1_anims_preview", function(_, _, args)
        local C = GSA1.Char
        local name = (args and args[1]) or A.chosen
        if not C then if GSA1.Chat then GSA1.Chat("Preview: become a character first") end return end
        if not name then
            local list = A.ListFor(C.kind)
            name = list[1] and list[1].name
        end
        if not name then if GSA1.Chat then GSA1.Chat("Preview: %s has no animation files", C.title or "?") end return end
        local ok, err = A.Play(C, name, { play = "once" })
        if GSA1.Chat then GSA1.Chat("Preview %s: %s", name, ok and "playing on " .. tostring(C.title) or tostring(err)) end
    end, nil, "G-SA1: play an animation file once on your character")
end

-- THE WHEEL'S "file" BODY (photo 6.8; feat/cl_wheel.lua's seam W.FileBody, b2-wheel's): Resolve(entry, name, folder) answers from what is read already (it is asked by the HUD and the page every frame:
-- it reads no file; a folder not read yet is read at the next Think, once); Play(C, e, flags, rate, how) plays it on character C (yours, or the cast member you drive) through gsa1.EmoteQueue: the wheel's
-- LOOP and HOLD flags are the step's play, its other flags go along, rate is its speed
A.wantScan = A.wantScan or {}
local function emote_flag(name)
    local E = gsa1 and gsa1.EMOTE
    return E and tonumber(E[name]) or 0
end
A.FileBody = {
    Resolve = function(entry, name, folder)
        if type(name) ~= "string" or name == "" then return nil, "missing: (no file name)" end
        if not (Ca.FileNameOK and Ca.FileNameOK(name)) then return nil, "missing: " .. name end
        if type(folder) ~= "string" then return nil, "missing: " .. name end
        local why = A.WhyNot()
        if why then return nil, "animation files: " .. why end
        local F = A.folders[folder]
        if not (F and F.scanned) then
            A.wantScan[folder] = true
            return nil, "reading the animation files ..."
        end
        local e = F.files[name]
        if not e then return nil, "missing: " .. name end
        if not e.id then return nil, name .. ": " .. tostring(e.why) end
        return { name = e.name, frames = math.floor((e.frames or 0) * 60 / A.Fps() + 0.5), play = "once", motion = e.id, folder = folder, parts = e.parts, seconds = A.Seconds(e) }
    end,
    Play = function(C, e, flags, rate, how)
        if not (C and C.id and e) then return nil, "nobody to play it", "bad_argument" end
        local folder = Ca.FolderOf and Ca.FolderOf(C.kind)
        local f = (folder and A.folders[folder] and A.folders[folder].files[e.name]) or nil
        if not (f and f.id) then return nil, "missing: " .. tostring(e.name), "not_found" end
        local fit = f.fits and f.fits[C.kind]
        if fit ~= "ok" and fit ~= "warn" then return nil, tostring(fit or "does not fit"), "bad_argument" end
        flags = tonumber(flags) or 0
        local loop, hold = emote_flag("LOOP"), emote_flag("HOLD")
        local play = (loop ~= 0 and bit.band(flags, loop) ~= 0) and "loop" or ((hold ~= 0 and bit.band(flags, hold) ~= 0) and "hold" or "once")
        local rest = flags
        if loop ~= 0 then rest = bit.band(rest, bit.bnot(loop)) end
        if hold ~= 0 then rest = bit.band(rest, bit.bnot(hold)) end
        local steps = Ca.StepsOf({ A.StepOf(f, play, tonumber(rate) or 1, -1) })
        if not steps then return nil, "no step", "bad_argument" end
        return gsa1.EmoteQueue(C.id, steps, rest, nil, A.Fps())
    end,
}
function A.WheelPlay(C, name, opts) return A.Play(C, name, opts) end
-- filled into the wheel's table (feat/sh_wheel.lua made it before any cl_ file; feat/cl_wheel.lua only reads W.FileBody), now and again at the first Think
if GSA1.Wheel then GSA1.Wheel.FileBody = A.FileBody end
local function wheel_seams()
    local W = GSA1.Wheel
    if W and W.FileBody ~= A.FileBody then W.FileBody = A.FileBody end
end
if hook and hook.Add then
    hook.Add("Think", "gsa1_anims", function()
        if not A.seamsDone then
            A.seamsDone = true
            wheel_seams()
        end
        local f = next(A.wantScan)
        if f then
            A.wantScan[f] = nil
            A.Scan(f)
        end
    end)
end

-- the Emote wheel page's third list, "Animation files" (feat/cl_wheel.lua's hooks GSA1WheelPageExtra(panel, E) and GSA1WheelPageRefresh(E)): the settings, then the files of the page's character's folder; a
-- double click (or the button) puts the chosen one on the selected slot (E.AssignFile)
function A.FillList(lv, E)
    if not (lv and lv.Clear and lv.AddLine) then return end
    lv:Clear()
    local W = GSA1.Wheel
    local folder = E and E.entry and W and W.AnimFolder and W.AnimFolder(E.entry)
    if not folder then return end
    local F = A.folders[folder]
    if not (F and F.scanned) then F = A.Scan(folder) end
    for _, name in ipairs(F and F.order or {}) do
        local e = F.files[name]
        local line = lv:AddLine((e.pose and "Pose: " or "") .. name, e.id and string.format("%.1f s", A.Seconds(e)) or "-", e.why or (e.warn and "may be another character's") or "OK")
        if line then line.gsa1Name, line.gsa1Ok = name, e.id ~= nil and e.why == nil end
    end
end
hook.Add("GSA1WheelPageExtra", "gsa1_anims", function(panel, E)
    A.PageSection(panel)
    if not (vgui and vgui.Create) then return end
    local lv = vgui.Create("DListView", panel)
    if not lv then return end
    if lv.AddColumn then
        lv:AddColumn("Animation file")
        lv:AddColumn("Length")
        lv:AddColumn("Fit")
    end
    if lv.SetTall then lv:SetTall(160) end
    if panel.AddItem then panel:AddItem(lv) end
    lv.DoDoubleClick = function(_, _, line)
        if line and line.gsa1Name and E and E.AssignFile then E.AssignFile(line.gsa1Name) end
    end
    A.pageList, A.pageE = lv, E
    A.FillList(lv, E)
    local b = panel:Button("Put the chosen animation file on the selected slot")
    if b then
        b.DoClick = function()
            local sel = lv.GetSelectedLine and lv:GetSelectedLine()
            local line = sel and lv.GetLine and lv:GetLine(sel)
            if line and line.gsa1Name and E and E.AssignFile then E.AssignFile(line.gsa1Name) end
        end
    end
end)
hook.Add("GSA1WheelPageRefresh", "gsa1_anims", function(E)
    if A.pageList and A.pageE == E then A.FillList(A.pageList, E) end
end)

-- map start: the files the wheel names are read when first needed; ShutDown frees nothing (the module goes with the map)
if hook and hook.Add then
    hook.Add("ShutDown", "gsa1_anims", function() A.folders = {} end)
end
