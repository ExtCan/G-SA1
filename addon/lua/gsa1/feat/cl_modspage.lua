-- G-SA1: the Mods page, Q menu > Options > G-SA1 > Mods (1.0.0-beta1b; the owner's answer 40, rounds plan 14.1br: "A mod page in the Options (Q-Menu) that dynamically updates with new skins and lets
-- you toggle options"; answer 41: "Togglable. Uses either mod creator's name or character's name"). Every skin folder found under garrysmod/data/gsa1/skins (skin.ini skins and Sonic Adventure DX
-- Mod Loader mods, found or refused with the reason), each with its block of toggles, every toggle a ConVar with its control (the owner's rule). The page looks in the skins folder by itself while
-- it is shown: a cheap look (folder and file names, sizes and times, no file opened: feat/cl_skinsfile.lua F.QuickSignature) at most once every P.RESCAN_PERIOD seconds, never while it is
-- hidden; a change re-reads the skins (F.Rescan) and the blocks are made again, no restart. The rows of the old "Custom skins" block of the Character page (gsa1_100_skins.md 4) live here now.
-- UNVERIFIED IN THE GAME (r1b-fix-gsa1; r1b-verify-gsa1's fail 6): that the Q menu runs the zero-height host's Think while this page is shown and never while another page or no menu is
-- shown (the Followers page's list uses the same host, cl_follower.lua Fo.BuildPage), and that the blocks made again in place show at once. The first look of a session logs a self-check
-- line, a change and the page made again log theirs, and gsa1_skins_list prints the looks so far; the owner's checklist has the lines (sadc build/research/r100/r1b-fix-gsa1/NOTES.md).
-- THE API other files call (frozen at r1b-modspage-api.done, sadc build/research/r100/r1b-gsa1/MODSPAGE_API.md):
--   P.AddGlobalRows(order, id, builder)          builder(panel): rows for every custom skin at once ("All custom skins", the page's top)
--   P.AddSkinRows(order, id, builder)            builder(panel, e): rows inside the block of the custom skin e (feat/sh_skins.lua's entry, e.custom); called each time the block is made
--   P.SkinConVar(e, key, default, help, lo, hi)  a ConVar of one skin, gsa1_skin_<id>_<key>, archived, listed in GSA1.CONVARS; made once (later calls return it); key [a-z0-9]+, at most 10 bytes
--   P.SkinConVarName(e_or_id, key), P.SkinValue(e, key, default)
--   P.Combo(panel, label, cvname, choices)        a combo bound to a ConVar ({ { value, "text" }, ... }); P.Greyed(panel, text): a line that sets nothing
--   P.Refresh(why)                               the blocks are made again at the page's next look (a file whose rows changed)
-- Loads before feat/cl_skinsfile.lua ("cl_m" < "cl_s"), so it uses GSA1.SkinsFile only inside functions.
GSA1 = GSA1 or {}
local P = GSA1.ModsPage or {}
GSA1.ModsPage = P

P.API = 1
P.RESCAN_PERIOD = 2         -- s: the page's look in the skins folder, at most this often while shown (answer 40)
P.TEXT_PERIOD = 0.5         -- s: the blocks' status lines while shown (checking -> ready)
P.GlobalRows = P.GlobalRows or {}
P.SkinRows = P.SkinRows or {}
P.cvs = P.cvs or {}         -- [id][key] = ConVar
P.stats = P.stats or { looks = 0, hidden_skips = 0, changes = 0, builds = 0 }

local function log(fmt, ...)
    if GSA1.Log then GSA1.Log("skins", fmt, ...) end
end

local function add_row(list, order, id, builder, what)
    if type(id) ~= "string" or not string.match(id, "^[%w_]+$") or type(builder) ~= "function" then
        error(what .. "(order, id, builder): id a word, builder a function", 3)
    end
    for i, r in ipairs(list) do
        if r.id == id then
            table.remove(list, i)
            break
        end
    end
    list[#list + 1] = { order = tonumber(order) or 1000, id = id, builder = builder }
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.id < b.id
    end)
end
function P.AddGlobalRows(order, id, builder) add_row(P.GlobalRows, order, id, builder, "GSA1.ModsPage.AddGlobalRows") P.dirty = true end
function P.AddSkinRows(order, id, builder) add_row(P.SkinRows, order, id, builder, "GSA1.ModsPage.AddSkinRows") P.dirty = true end

-- PER-SKIN CONVARS --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
function P.SkinConVarName(e, key)
    local id = type(e) == "table" and e.id or e
    return "gsa1_skin_" .. tostring(id) .. "_" .. tostring(key)
end
function P.SkinConVar(e, key, default, help, lo, hi)
    if not (type(e) == "table" and type(e.id) == "string" and string.match(e.id, "^[a-z][a-z0-9_]*$")) then return nil end
    if type(key) ~= "string" or not string.match(key, "^[a-z0-9]+$") or #key > 10 then error("GSA1.ModsPage.SkinConVar: key [a-z0-9]+, at most 10 bytes", 2) end
    local t = P.cvs[e.id]
    if not t then
        t = {}
        P.cvs[e.id] = t
    end
    if t[key] then return t[key] end
    local cv = GSA1.ConVar and GSA1.ConVar(P.SkinConVarName(e, key), default, help, lo, hi) or nil
    t[key] = cv
    return cv
end
-- the number a skin's ConVar holds (default when it was never made)
function P.SkinValue(e, key, default)
    local t = e and P.cvs[e.id]
    local cv = t and t[key]
    if not cv then return default end
    local n = tonumber(cv:GetString())
    if n == nil then return default end
    return n
end

-- CONTROLS (the Followers page's combo, which the owner's game has drawn right since 0.9.6) ---------------------------------------------------------------------------------------------------------------
function P.Combo(panel, label, cvname, choices)
    local combo = panel:ComboBox(label)
    if not combo then return nil end
    for _, c in ipairs(choices) do combo:AddChoice(c[2], tostring(c[1])) end
    combo.OnSelect = function(_, _, _, data)
        RunConsoleCommand(cvname, tostring(data))
    end
    local baseThink = combo.Think
    combo.Think = function(self)
        if baseThink then baseThink(self) end
        local c = GetConVar(cvname)
        local v = c and c:GetString() or ""
        if v == self.gsa1Value then return end
        self.gsa1Value = v
        local n = tonumber(v)
        for _, ch in ipairs(choices) do
            if (n ~= nil and tonumber(ch[1]) == n) or tostring(ch[1]) == v then
                if self.SetText then self:SetText(ch[2]) end
                return
            end
        end
        if self.SetText then self:SetText(v) end
    end
    combo.gsa1ConVar = cvname
    return combo
end
-- a line that sets nothing (a setting G-SA1 cannot carry out, or one that comes later), shown greyed
function P.Greyed(panel, text)
    local lbl = panel:ControlHelp(text)
    if lbl and lbl.SetTextColor and Color then lbl:SetTextColor(Color(128, 128, 128)) end
    if lbl then lbl.gsa1Greyed = true end
    return lbl
end

function P.Refresh(why)
    P.dirty = true
    P.dirtyWhy = why
end

-- THE PAGE ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function F() return GSA1.SkinsFile end

-- whether the page can be seen (its own Think runs only while it is drawn; besides, the host and every panel above it visible, and the Q menu's own flag)
function P.Shown(host)
    local p, depth = host, 0
    while p and depth < 32 do
        if p.IsVisible and not p:IsVisible() then return false end
        p = p.GetParent and p:GetParent() or nil
        depth = depth + 1
    end
    if g_SpawnMenu and IsValid and IsValid(g_SpawnMenu) and g_SpawnMenu.IsVisible and not g_SpawnMenu:IsVisible() then return false end
    return true
end

local function run(builder, panel, ...)
    local ok, err = xpcall(builder, debug.traceback, panel, ...)
    if not ok then
        panel:ControlHelp("(These rows could not be made: " .. tostring(err) .. ")")
        if GSA1.Log then GSA1.Log("error", "the Mods page: %s", tostring(err)) end
    end
end

-- a label whose text is fn(), made again at 2 Hz while shown (the Followers page's live list)
local function live(panel, fn)
    local lbl = panel:Help(fn())
    if not lbl then return nil end
    local baseThink = lbl.Think
    lbl.Think = function(self)
        if baseThink then baseThink(self) end
        if RealTime() < (self.gsa1Next or 0) then return end
        self.gsa1Next = RealTime() + P.TEXT_PERIOD
        local text = fn()
        if text ~= self.gsa1Text then
            self.gsa1Text = text
            if self.SetText then self:SetText(text) end
            if self.InvalidateLayout then self:InvalidateLayout(true) end
        end
    end
    lbl.gsa1Live = fn
    return lbl
end
P.Live = live

-- a skin's stitch line (1.0.0-beta1b2: sadc docs/research/gsa1_100_jitter.md 4.7, 4.9): what libsa1 counted at load for each model file it stitches, met (exact and near),
-- held and left; nil when the module hands none of these counts (an older module: the page then shows no stitch line, as in beta 1b)
function P.StitchLine(e)
    local rep = type(e) == "table" and e.report
    if type(rep) ~= "table" or type(rep.files) ~= "table" then return nil end
    -- (fix-gsa1, v-gsa1's LOW 9: a model file with nothing met, held or left is counted, not listed: a 32-file pack gave about 30 such parts in one line)
    local parts, none, counted = {}, 0, 0
    for _, f in ipairs(rep.files) do
        local s = type(f) == "table" and f.stitch
        if type(s) == "table" and s.exact ~= nil then
            counted = counted + 1
            local met, held, left = tonumber(s.points) or 0, tonumber(s.rims) or 0, tonumber(s.open) or 0
            if met > 0 or held > 0 or left > 0 then
                local how = s.game ~= nil and string.format("%d exact, %d by the game's own welds (%d joints), %d near", tonumber(s.exact) or 0, tonumber(s.game) or 0,
                    tonumber(s.game_joints) or 0, tonumber(s.near) or 0) or string.format("%d exact, %d near", tonumber(s.exact) or 0, tonumber(s.near) or 0)
                parts[#parts + 1] = string.format("%s: met %d points at %d joins (%s), held %d edge points at %d joins, left %d near their joint%s", tostring(f.role or "?"),
                    met, tonumber(s.joins) or 0, how, held, tonumber(s.rim_joins) or 0, left, left > 0 and string.format(" (the farthest %.3f units)", tonumber(s.open_far) or 0) or "")
            else
                none = none + 1
            end
        end
    end
    if counted == 0 then return nil end
    if #parts == 0 then
        return string.format("Stitch (libsa1's count at load): nothing met, held or left in its %d model file%s", none, none == 1 and "" or "s")
    end
    if none > 0 then parts[#parts + 1] = string.format("%d other model file%s: nothing met, held or left", none, none == 1 and "" or "s") end
    local joins = {}
    for _, j in ipairs(type(rep.stitch_rim_joins) == "table" and rep.stitch_rim_joins or {}) do
        if type(j) == "table" and #joins < 16 then joins[#joins + 1] = string.format("%s > %s: %s", tostring(j.src), tostring(j.dst), tostring(j.points)) end
    end
    return "Stitch (libsa1's count at load): " .. table.concat(parts, "; ") .. (#joins > 0 and ("; edge points held by join (node > node): " .. table.concat(joins, ", ")) or "")
end

-- one skin folder's block: its line (live: checking -> ready), its rows (each file's), its notes
function P.BuildBlock(panel, row)
    live(panel, function()
        local f = F()
        return f and f.HeadLine and f.HeadLine(row) or tostring(row.folder or "?")
    end)
    local f = F()
    local e = row.entry
    if e and e.custom then
        for _, r in ipairs(P.SkinRows) do run(r.builder, panel, e) end
    end
    local lines = f and f.DetailLines and f.DetailLines(row) or {}
    local sl = e and P.StitchLine(e)
    if sl then lines[#lines + 1] = sl end
    if #lines > 0 then panel:ControlHelp(table.concat(lines, "\n")) end
end

-- the page's look while it is shown: true when something changed and the page must be made again. A look starts at most every P.RESCAN_PERIOD s; its walk (F.QuickSignature) is spread over
-- frames, at most about P.LOOK_BUDGET_MS of it a frame (r1b-fix-gsa1: one look over 99 made-up skin folders of 32 files each took 0.26 to 0.77 s in one piece, MEASURED in lua_host on NTFS,
-- two of them 6 to 8 ms); hidden, a look in progress is dropped
P.LOOK_BUDGET_MS = 1.5
function P.Look(host, now)
    now = now or RealTime()
    if not P.Shown(host) then
        P.stats.hidden_skips = P.stats.hidden_skips + 1
        P.lookCo = nil
        return false
    end
    local f = F()
    if not (f and f.QuickSignature) then return false end
    if not P.lookCo then
        if now < (host.gsa1NextLook or 0) then return false end
        host.gsa1NextLook = now + P.RESCAN_PERIOD
        P.stats.looks = P.stats.looks + 1
        P.stats.lastLook = now
        P.look = { scans = f.stats and f.stats.scans, work = 0, frames = 0, slice = SysTime() }
        P.lookCo = coroutine.create(function()
            return f.QuickSignature(function()
                if (SysTime() - P.look.slice) * 1000 >= P.LOOK_BUDGET_MS then coroutine.yield() end
            end)
        end)
    end
    local L = P.look
    L.slice = SysTime()
    L.frames = L.frames + 1
    local ok, sig = coroutine.resume(P.lookCo)
    L.work = L.work + (SysTime() - L.slice) * 1000
    if ok and coroutine.status(P.lookCo) ~= "dead" then return false end          -- (the rest of this look in the next frames)
    P.lookCo = nil
    if not ok then
        log("the Mods page's look in the skins folder failed: %s", tostring(sig))
        return false
    end
    if not P.lookSaid then
        -- the real-path proof that the Q menu runs the page's Think while it is shown (UNVERIFIED until the owner's log shows it)
        P.lookSaid = true
        log("self-check: the Mods page is shown and looked in the skins folder (look %d: %d names with their sizes and times, %.1f ms of work over %d frames, no file opened); it looks "
            .. "again at most every %d s while shown, never while hidden", P.stats.looks, tonumber(f.lookNames) or 0, L.work, L.frames, P.RESCAN_PERIOD)
    end
    if f.stats and L.scans ~= f.stats.scans then return P.dirty == true end        -- (the skins were read again while this look ran: theirs is the newer signature)
    if f.lastSignature == nil then
        f.lastSignature = sig
    elseif sig ~= f.lastSignature then
        P.stats.changes = P.stats.changes + 1
        local what = f.Rescan and f.Rescan("the Mods page saw a change in the skins folder") or ""
        log("the Mods page saw a change in the skins folder (look %d): %s", P.stats.looks, tostring(what))
        P.changeSeen = true
        return true
    end
    if P.dirty then return true end
    return false
end

function P.BuildPage(panel)
    P.stats.builds = P.stats.builds + 1
    P.dirty = false
    panel:Help("Every skin in garrysmod/data/gsa1/skins/<character>/<skin>/: a folder with a skin.ini, or a Sonic Adventure DX Mod Loader mod as you downloaded it. This page looks in "
        .. "the folder by itself every 2 seconds while it is open: add, change or remove a skin and it shows here, no restart. Each skin has its own switches below; the first rows are for "
        .. "every custom skin at once. G-SA1 never changes any file in a skin folder and never runs a program that comes with a mod.")
    -- (1.0.0-beta2, beta 1c's part: the help line of the rows "Custom skins can turn Super Sonic", "Upgrade models on custom skins", "A custom skin's Light Speed glow" and "Custom skins' quills sway like Sonic's")
    if F() and F().Has1c and F().Has1c() then
        panel:ControlHelp("A custom skin with its own Super Sonic files turns Super Sonic; its upgrade pieces show as its skin.ini says; its own aura model glows in a Light Speed charge; its "
            .. "quills sway like Sonic's only if you tick it. The four rows under \"All custom skins\" choose for every skin at once; each skin's block has its own Quills row.")
    else
        P.Greyed(panel, "Super Sonic, the upgrade pieces, the aura model and the quills on custom skins need the 1.0.0-beta2 module: this G-SA1 module draws a custom skin's plain parts only.")
    end
    panel:Help("All custom skins")
    for _, r in ipairs(P.GlobalRows) do run(r.builder, panel) end
    -- the look while shown, and the blocks' status lines
    local host = vgui.Create("DPanel", panel)
    if host then
        if host.SetPaintBackground then host:SetPaintBackground(false) end
        if host.SetTall then host:SetTall(0) end
        local baseThink = host.Think
        host.Think = function(self)
            if baseThink then baseThink(self) end
            if P.Look(self) then P.Rebuild(panel) end
        end
        panel:AddItem(host)
        P.host = host
    end
    local f = F()
    local found = f and f.found or {}
    panel:Help(string.format("The skins found (%d)", #found))
    if #found == 0 then
        panel:ControlHelp("No skin folder yet. Put one in garrysmod/data/gsa1/skins/sonic/ (only Sonic can wear a custom skin in 1.0.0).")
    end
    for _, row in ipairs(found) do
        panel:Help(" ")
        P.BuildBlock(panel, row)
    end
    panel:Help(" ")
    local helps = f and f.HelpLines and f.HelpLines() or {}
    for _, h in ipairs(helps) do panel:ControlHelp(h) end
    P.panel = panel
end

-- the page made again in place (a change the look saw, or a P.Refresh)
function P.Rebuild(panel)
    if not panel then return end
    if panel.ClearControls then panel:ClearControls() end
    local ok, err = xpcall(P.BuildPage, debug.traceback, panel)
    if not ok then
        if panel.Help then panel:Help("This page could not be built: " .. tostring(err)) end
        if GSA1.Log then GSA1.Log("error", "the Mods page: %s", tostring(err)) end
    elseif P.changeSeen then
        P.changeSeen = nil
        local f = F()
        log("the Mods page made again in place after the change: %d skin folders listed (build %d)", f and f.found and #f.found or 0, P.stats.builds)
    end
end

if GSA1.AddMenuPage then GSA1.AddMenuPage(292, "mods", "Mods", P.BuildPage) end
-- the old "Custom skins" block of the Character page (gsa1_100_skins.md 4): one line that says where they are now
if GSA1.AddCharacterOption then
    GSA1.AddCharacterOption(179, "customskins", function(panel)
        panel:Help("Custom skins (your own skins and Sonic Adventure DX Mod Loader mods): Q menu > Options > G-SA1 > Mods. Metal Sonic's and Mecha Sonic's settings stay here, above.")
    end)
end
