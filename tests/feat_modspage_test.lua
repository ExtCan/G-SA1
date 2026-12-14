-- feat_modspage_test.lua - the Mods page (1.0.0-beta1b; the owner's answers 40 and 41, rounds plan 14.1br): Q menu > Options > G-SA1 > Mods (feat/cl_modspage.lua) with the custom skins' rows
-- (feat/cl_skinsfile.lua). Every row a ConVar with its control; the page changes by itself while it is shown when a skin folder is added, changed or removed (a look at most every 2 s, none while
-- hidden), in tests/lua_mock.lua's DATA tree and again on a real NTFS folder the test makes and removes (tests/lua_host.c host_mkdir / host_writefile / host_remove); answer 41's plate switch; a
-- skin's own on / off. The whole addon through its autorun in Garry's Mod's own LuaJIT; the page drawn into a recording stand-in of a DForm (the panel the menu gives a page). The other R1b lanes'
-- files are left out here (their rows are theirs to test). Every input is this test's own words and numbers.
-- 1.0.0-beta2 (beta 1c's part, lane b2-1c-gsa1; sadc build/research/plan100b2/1c section 7 MP-1c): the rows of Super Sonic, the upgrade models, the Light Speed glow and the quills and
-- each skin's own Quills row, each a ConVar with its control, greyed with a module before skin_file 2 (this test's module is beta 1b2's) and usable with one at 2.
--   lua_host tests/feat_modspage_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_modspage_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
local cookies = {}
cookie = { GetNumber = function(k, d) return tonumber(cookies[k]) or d end, Set = function(k, v) cookies[k] = v end, GetString = function(k, d) return cookies[k] or d end }
for _, f in ipairs({ "gsa1/feat/sh_skinsmod.lua", "gsa1/feat/cl_skinsmod.lua", "gsa1/feat/sh_skinpics.lua", "gsa1/feat/cl_skinpics.lua" }) do M.virtual[f] = "-- (left out by feat_modspage_test)" end

-- a recording stand-in of a DForm and of the panels a page makes
local panels = {}
local function new_panel(kind, parent)
    local p = { kind = kind, parent = parent, visible = true }
    function p:SetText(t) self.text = t end
    function p:SetTall(h) self.tall = h end
    function p:IsVisible() return self.visible end
    function p:InvalidateLayout() end
    function p:SetPaintBackground() end
    function p:SetTextColor(c) self.color = c end
    function p:AddChoice(t, d) self.items = self.items or {} self.items[#self.items + 1] = { t, d } end
    function p:SetEnabled(on) self.enabled = on end
    function p:Remove() self.removed = true end
    panels[#panels + 1] = p
    return p
end
vgui.Create = function(kind, parent) return new_panel(kind, parent) end
local function new_form()
    local F = { rows = {} }
    local function add(kind, a, b, c)
        local p = new_panel(kind, F)
        p.a, p.b, p.c = a, b, c
        if kind == "Help" or kind == "ControlHelp" then p.text = a end
        F.rows[#F.rows + 1] = p
        return p
    end
    function F:Help(t) return add("Help", t) end
    function F:ControlHelp(t) return add("ControlHelp", t) end
    function F:CheckBox(label, cv) return add("CheckBox", label, cv) end
    function F:NumSlider(label, cv, lo, hi) return add("NumSlider", label, cv) end
    function F:ComboBox(label, cv) return add("ComboBox", label, cv) end
    function F:Button(text, cmd, ...) return add("Button", text, cmd) end
    function F:AddItem(p) F.rows[#F.rows + 1] = p end
    function F:ClearControls()
        for _, r in ipairs(F.rows) do r.removed = true end
        F.rows = {}
    end
    return F
end
local function texts(F)
    local out = {}
    for _, r in ipairs(F.rows) do if r.text then out[#out + 1] = tostring(r.text) end end
    return table.concat(out, "\n")
end
local function bound(F)
    local b = {}
    for _, r in ipairs(F.rows) do
        if (r.kind == "CheckBox" or r.kind == "NumSlider") and type(r.b) == "string" then b[r.b] = r.kind end
        if r.kind == "ComboBox" and r.gsa1ConVar then b[r.gsa1ConVar] = "combo" end
        if r.kind == "Button" and type(r.b) == "string" then b[r.b] = "button" end
    end
    return b
end
-- every live label's and the host's Think, as a frame of the shown page runs them
local function think(F)
    for _, r in ipairs(F.rows) do
        if not r.removed and r.Think then r:Think() end
    end
end

local function model(n) return "SA1MDL\0\3" .. string.rep("\0", n or 24) end
local function ini(t) return table.concat(t, "\r\n") .. "\r\n" end
M.data = {
    ["gsa1/skins/sonic/Alpha Skin/skin.ini"] = ini({ "char_name=Alpha", "char_color=ff8000" }),
    ["gsa1/skins/sonic/Alpha Skin/models/a.sa1mdl"] = model(),
    ["gsa1/skins/sonic/Plate Mod/mod.ini"] = "Name=x",
    ["gsa1/skins/sonic/Plate Mod/m.sa1mdl"] = model(),
}
-- a stand-in Mod Loader branch (feat/cl_skinsmod.lua's seam), for answer 41
GSA1 = nil
local G = M.module({ speed = 300, features = { super = 5, frontend = 1, follower = 2, skin_file = 1 } })
G.LIBSA1_VERSION = "0.6.2"
G.SUPER = { KIND = 8, KIND_SONIC = 0, CREATE_SKIN = 0x4000, COPT_SKIN_ANIM = 9, SKIN_ANIM_FLY = 1, SKIN_ANIM_WALK = 2, SKIN_ANIM_GLOW = 4, SKIN_ANIM_TRAIL = 8, SKIN_ANIM_NO_PLANT = 16,
            SKIN_ANIM_GLOW_GAME = 32, SKIN_ANIM_NO_STITCH = 64, SKIN_ANIM_STITCH_HALF = 128, CREATE_QUESTION = 0x2000, ARCHIVE_QUESTION = 62 }
function G.SkinCheck(desc) return true, { fault = "", files = {}, parts = 1, triangles = 2 } end
function G.SkinPreload(desc) return desc.files ~= nil, { fault = desc.files and "" or "host", archive = 66 } end
local okload, err = pcall(M.load, "autorun/gsa1_autorun.lua")
local errs = GSA1 and GSA1.FeatureFileErrors or {}
check(okload and #errs == 0, "the addon's client files load (%s)", tostring(err or errs[1] or "no error"))
if not okload or #errs > 0 then return done() end
GSA1.LoadModule()
local K, F, P = GSA1.Skins, GSA1.SkinsFile, GSA1.ModsPage
-- the log, recorded from here on (the page's self-check line, the change lines)
local logged = {}
do
    local real_log = GSA1.Log
    GSA1.Log = function(kind, fmt, ...)
        local okf, text = pcall(string.format, fmt, ...)
        logged[#logged + 1] = kind .. "  " .. (okf and text or tostring(fmt))
        if real_log then return real_log(kind, fmt, ...) end
    end
end
local function said(pat)
    for _, l in ipairs(logged) do if string.find(l, pat, 1, true) then return l end end
    return nil
end
GSA1.SkinsMod = {
    Claims = function(names) for _, n in ipairs(names.files) do if string.lower(n) == "mod.ini" then return true end end return false end,
    Read = function(folder, names, e)
        e.from_mod = { char_name = "Plate Title", char_nameplate = "BY MAKER", upgrade_model_compatibility = "auto" }
        return e
    end,
}
F.Scan("the test")

-- the page is there, with the Character page's pointer
do
    local page
    for _, p in ipairs(GSA1.MenuPages) do if p.id == "mods" then page = p end end
    check(page and page.title == "Mods", "Q menu > Options > G-SA1 > Mods: the page")
    local ptr
    for _, o in ipairs(GSA1.CharacterOptions) do if o.id == "customskins" then ptr = o end end
    local fp = new_form()
    if ptr then ptr.builder(fp) end
    check(ptr and string.find(texts(fp), "Q menu > Options > G-SA1 > Mods", 1, true) ~= nil, "the Character page's old Custom skins block: one line that points to the Mods page")
end

local form = new_form()
P.BuildPage(form)
-- every row a ConVar with its control
do
    local b = bound(form)
    local missing = {}
    for name in pairs(GSA1.CONVARS) do
        if string.find(name, "^gsa1_skins_") or string.find(name, "^gsa1_skin_") then
            if not b[name] then missing[#missing + 1] = name end
        end
    end
    table.sort(missing)
    check(#missing == 0, "every gsa1_skins_* and gsa1_skin_<id>_* ConVar has its control on the page%s", #missing > 0 and (": missing " .. table.concat(missing, " ")) or "")
    local mine = { "gsa1_skins_custom", "gsa1_skins_plant", "gsa1_skins_stitch", "gsa1_skins_colors", "gsa1_skins_voice", "gsa1_skins_life_icon",
                   "gsa1_skin_alpha_skin_on", "gsa1_skin_alpha_skin_stitch", "gsa1_skin_alpha_skin_colors", "gsa1_skin_alpha_skin_voice", "gsa1_skin_alpha_skin_name",
                   "gsa1_skin_alpha_skin_platepic", "gsa1_skin_alpha_skin_life", "gsa1_skin_plate_mod_plate",
                   -- 1.0.0-beta2 (beta 1c's part)
                   "gsa1_skins_super", "gsa1_skins_upgrades", "gsa1_skins_aura", "gsa1_skins_quills", "gsa1_skin_alpha_skin_quills", "gsa1_skin_plate_mod_quills" }
    local absent = {}
    for _, n in ipairs(mine) do if not (GSA1.CONVARS[n] and b[n]) then absent[#absent + 1] = n end end
    check(#absent == 0, "this lane's %d settings, each made and on the page (%s)", #mine, table.concat(absent, " "))
    check(b.gsa1_skins_rescan == "button" and M.cmds.gsa1_skins_rescan ~= nil, "the button Look in the skins folder again, and its command")
    check(GSA1.CONVARS.gsa1_skin_alpha_skin_plate == nil, "answer 41's switch only for a Mod Loader skin")
    local t = texts(form)
    check(string.find(t, "sonic/Alpha Skin: Alpha (skin.ini skin)", 1, true) and string.find(t, "sonic/Plate Mod: Plate Title (Mod Loader mod)", 1, true), "a block for each skin, with its head line")
    check(string.find(t, "Super Sonic, the upgrade pieces, the aura model and the quills on custom skins need the 1.0.0-beta2 module", 1, true) ~= nil and not string.find(t, "beta 1c", 1, true),
        "with a module before skin_file 2 the page says Super Sonic, the upgrade pieces, the aura model and the quills on custom skins need the 1.0.0-beta2 module (no \"beta 1c\" word)")
    -- 1.0.0-beta2 (MP-1c): the four rows for every custom skin and each skin's Quills row, their controls, greyed with this module (skin_file 1)
    check(b.gsa1_skins_super == "CheckBox" and b.gsa1_skins_upgrades == "combo" and b.gsa1_skins_aura == "combo" and b.gsa1_skins_quills == "CheckBox"
        and b.gsa1_skin_alpha_skin_quills == "combo" and b.gsa1_skin_plate_mod_quills == "combo",
        "MP-1c: Super Sonic on custom skins and the quills a box each, the upgrade models and the glow a combo each, each skin's own Quills a combo")
    local grey = {}
    for _, r in ipairs(form.rows) do
        local cvn = (r.kind == "CheckBox" and r.b) or r.gsa1ConVar
        if cvn == "gsa1_skins_super" or cvn == "gsa1_skins_upgrades" or cvn == "gsa1_skins_aura" or cvn == "gsa1_skins_quills" or string.match(tostring(cvn), "^gsa1_skin_[%w_]+_quills$") then
            grey[#grey + 1] = cvn .. "=" .. tostring(r.enabled)
        end
    end
    table.sort(grey)
    check(table.concat(grey, " ") == "gsa1_skin_alpha_skin_quills=false gsa1_skin_plate_mod_quills=false gsa1_skins_aura=false gsa1_skins_quills=false gsa1_skins_super=false gsa1_skins_upgrades=false",
        "MP-1c: the six controls greyed with a module before skin_file 2 (%s)", table.concat(grey, " "))
    check(GSA1.CONVARS.gsa1_skins_super.default == "1" and GSA1.CONVARS.gsa1_skins_upgrades.default == "0" and GSA1.CONVARS.gsa1_skins_aura.default == "0"
        and GSA1.CONVARS.gsa1_skins_quills.default == "0" and GSA1.CONVARS.gsa1_skin_alpha_skin_quills.default == "-1",
        "MP-1c's defaults: custom skins turn Super 1, upgrade models 0, the glow 0, the quills 0 (answer 38), each skin's Quills -1")
    check(string.find(t, "never changes any file in a skin folder", 1, true) ~= nil, "answer 36 on the page")
    for _, n in ipairs({ "gsa1_skins_custom", "gsa1_skins_plant", "gsa1_skins_stitch", "gsa1_skins_colors", "gsa1_skins_voice", "gsa1_skins_life_icon" }) do
        if GSA1.CONVARS[n].default ~= "1" then check(false, "%s defaults to 1", n) end
    end
    check(GSA1.CONVARS.gsa1_skin_alpha_skin_on.default == "1" and GSA1.CONVARS.gsa1_skin_alpha_skin_stitch.default == "-1" and GSA1.CONVARS.gsa1_skin_plate_mod_plate.default == "0",
        "the defaults: every skin on, its rows as for every custom skin, the plate by the author")
end

-- answer 41: the plate switch
do
    local e = K.SKINS.plate_mod
    check(e and e.char_nameplate == "BY MAKER", "answer 41: the plate BY and the mod's author by default (%s)", e and tostring(e.char_nameplate) or "-")
    RunConsoleCommand("gsa1_skin_plate_mod_plate", "1")
    check(K.SKINS.plate_mod.char_nameplate == "Plate Title", "answer 41: the skin's own name at once (%s)", tostring(K.SKINS.plate_mod.char_nameplate))
    RunConsoleCommand("gsa1_skin_plate_mod_plate", "0")
    check(K.SKINS.plate_mod.char_nameplate == "BY MAKER", "and the author again")
end

-- the skin's own on / off
do
    RunConsoleCommand("gsa1_skin_alpha_skin_on", "0")
    local list = table.concat(K.ForCharacter("sonic"), " ")
    check(not string.find(list, "alpha_skin", 1, true) and string.find(F.HeadLine(F.found[1]), "off", 1, true) ~= nil, "a skin's own switch off: out of Character Select, its block says off (%s)", list)
    RunConsoleCommand("gsa1_skin_alpha_skin_on", "1")
    check(string.find(table.concat(K.ForCharacter("sonic"), " "), "alpha_skin", 1, true) ~= nil, "on: back")
end

-- THE LIVE UPDATE (answer 40) --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function run_frames(seconds)
    local n = math.floor(seconds * 60 + 0.5)
    for _ = 1, n do
        M.T = M.T + 1 / 60
        think(form)
        if P.host and not P.host.removed and P.host.Think then P.host:Think() end
    end
end
do
    -- the first look takes the folder's signature; nothing changes
    run_frames(3)          -- (the refresh the steps above asked for: the page is made again once)
    local b0, l0, o0 = P.stats.builds, P.stats.looks, #(M.dataOpens or {})
    run_frames(10)
    local looks = P.stats.looks - l0
    check(P.stats.builds == b0 and looks >= 4 and looks <= 6, "shown and unchanged: a look at most every 2 s (%d in 10 s), the page not made again", looks)
    check(#(M.dataOpens or {}) == o0, "the looks open no file (%d opens in 10 s)", #(M.dataOpens or {}) - o0)
    local sc = said("self-check: the Mods page is shown and looked in the skins folder (look 1: ")
    check(sc ~= nil and string.find(sc, "names with their sizes and times, ", 1, true) ~= nil and string.find(sc, "no file opened", 1, true) ~= nil,
        "the first look's self-check line, once (%s)", tostring(sc))
    -- a skin folder added while the page is shown
    M.data["gsa1/skins/sonic/Beta Skin/skin.ini"] = ini({ "char_name=Beta" })
    M.data["gsa1/skins/sonic/Beta Skin/models/b.sa1mdl"] = model()
    local c0, t0 = P.stats.changes, M.T
    while P.stats.changes == c0 and M.T - t0 < 3 do run_frames(1 / 60) end
    local waited = M.T - t0
    check(P.stats.changes == c0 + 1 and waited <= 2.05 and string.find(texts(form), "sonic/Beta Skin: Beta (skin.ini skin)", 1, true) ~= nil and K.SKINS.beta_skin ~= nil,
        "a folder added: the page shows it %.2f s later, no restart, and it is on Character Select's list", waited)
    local order = table.concat(K.ForCharacter("sonic"), " ")
    check(order == "sonic metalsonic mechasonic alpha_skin beta_skin plate_mod", "the new skin takes its sorted place on Character Select's Up / Down list (%s)", order)
    -- a skin changed (its skin.ini's size)
    M.data["gsa1/skins/sonic/Beta Skin/skin.ini"] = ini({ "char_name=Beta Two" })
    c0, t0 = P.stats.changes, M.T
    while P.stats.changes == c0 and M.T - t0 < 3 do run_frames(1 / 60) end
    check(string.find(texts(form), "Beta Two", 1, true) ~= nil and K.SKINS.beta_skin and K.SKINS.beta_skin.title == "Beta Two", "a folder changed: the page shows the new name")
    check(said("the Mods page saw a change in the skins folder") ~= nil and said("the Mods page made again in place after the change") ~= nil, "the change's lines in the log")
    -- r1b-fix-gsa1 (r1b-verify-gsa1's fail 3): changes of the same size, seen by their time; a picture added to a folder that was there; a model replaced by one of the same size; a model under a
    -- subfolder; then quiet again
    local function wait_change()
        local c1, t1 = P.stats.changes, M.T
        while P.stats.changes == c1 and M.T - t1 < 3 do run_frames(1 / 60) end
        return P.stats.changes > c1, M.T - t1
    end
    local n_ini = #M.data["gsa1/skins/sonic/Beta Skin/skin.ini"]
    M.data["gsa1/skins/sonic/Beta Skin/skin.ini"] = { data = ini({ "char_name=Beta Six" }), time = 1700000500 }
    local ok1, w1 = wait_change()
    check(ok1 and #M.data["gsa1/skins/sonic/Beta Skin/skin.ini"].data == n_ini and K.SKINS.beta_skin and K.SKINS.beta_skin.title == "Beta Six"
        and string.find(texts(form), "Beta Six", 1, true) ~= nil, "skin.ini edited to the same size (%d bytes): seen by its time %.2f s later, the page shows the new name", n_ini, w1)
    M.data["gsa1/skins/sonic/Beta Skin/textures/0.png"] = "\137PNG\r\n\26\n"
    local ok2 = wait_change()
    M.data["gsa1/skins/sonic/Beta Skin/textures/1.png"] = "\137PNG\r\n\26\n"
    local ok3, w3 = wait_change()
    check(ok2 and ok3, "a picture added to a textures folder that was already there: seen %.2f s later", w3)
    local id0 = K.SKINS.beta_skin and K.SKINS.beta_skin.identity
    M.data["gsa1/skins/sonic/Beta Skin/models/b.sa1mdl"] = { data = model(), time = 1700000600 }
    local ok4, w4 = wait_change()
    check(ok4 and K.SKINS.beta_skin and K.SKINS.beta_skin.identity ~= id0, "a model replaced by one of the same size: seen by its time %.2f s later, with a new identity", w4)
    M.data["gsa1/skins/sonic/Beta Skin/models/extra/c.sa1mdl"] = model()
    local ok5, w5 = wait_change()
    check(ok5 and K.SKINS.beta_skin and #K.SKINS.beta_skin.models == 2, "a model added under a subfolder: seen %.2f s later (%d model files)", w5,
        K.SKINS.beta_skin and #K.SKINS.beta_skin.models or -1)
    local c6, o6 = P.stats.changes, #(M.dataOpens or {})
    run_frames(6)
    check(P.stats.changes == c6 and #(M.dataOpens or {}) == o6, "then quiet: no change seen, no file opened in 6 s")
    -- a look spread over frames (P.LOOK_BUDGET_MS; here each folder listed is one frame's share) still sees a change
    local keepb = P.LOOK_BUDGET_MS
    P.LOOK_BUDGET_MS = -1
    M.data["gsa1/skins/sonic/Beta Skin/notes.txt"] = "x"
    local okS, wS = wait_change()
    local frames = P.look and P.look.frames or -1
    M.data["gsa1/skins/sonic/Beta Skin/notes.txt"] = nil
    wait_change()
    P.LOOK_BUDGET_MS = keepb
    check(okS and frames > 3, "one look spread over %d frames still sees a change (%.2f s)", frames, wS)
    -- (back to the skin as the steps below expect it)
    M.data["gsa1/skins/sonic/Beta Skin/skin.ini"] = ini({ "char_name=Beta Two" })
    for _, k in ipairs({ "textures/0.png", "textures/1.png", "models/extra/c.sa1mdl" }) do M.data["gsa1/skins/sonic/Beta Skin/" .. k] = nil end
    M.data["gsa1/skins/sonic/Beta Skin/models/b.sa1mdl"] = model()
    wait_change()
    -- hidden: no look at all
    P.host.visible = false
    local reads, l1 = #(M.dataReads or {}), P.stats.looks
    M.data["gsa1/skins/sonic/Gamma Skin/skin.ini"] = ini({ "char_name=Gamma" })
    M.data["gsa1/skins/sonic/Gamma Skin/models/g.sa1mdl"] = model()
    run_frames(10)
    check(P.stats.looks == l1 and #(M.dataReads or {}) == reads and K.SKINS.gamma_skin == nil and P.stats.hidden_skips > 0, "hidden: no look and no file asked for in 10 s (%d reads)",
        #(M.dataReads or {}) - reads)
    P.host.visible = true
    c0, t0 = P.stats.changes, M.T
    while P.stats.changes == c0 and M.T - t0 < 3 do run_frames(1 / 60) end
    check(K.SKINS.gamma_skin ~= nil and string.find(texts(form), "sonic/Gamma Skin", 1, true) ~= nil, "shown again: the next look finds it")
    -- removed
    for k in pairs(M.data) do if string.find(k, "Beta Skin", 1, true) or string.find(k, "Gamma Skin", 1, true) then M.data[k] = nil end end
    c0, t0 = P.stats.changes, M.T
    while P.stats.changes == c0 and M.T - t0 < 3 do run_frames(1 / 60) end
    check(K.SKINS.beta_skin == nil and K.SKINS.gamma_skin == nil and not string.find(texts(form), "Beta Skin", 1, true), "folders removed: gone from the page and the list, no restart")
end

-- the quick look when Character Select opens (its S.Open wrapped by feat/cl_skinsfile.lua; feat/cl_charselect.lua untouched)
do
    local S = GSA1.CharSelect
    check(S and S.gsa1SkinsOpen ~= nil and S.Open ~= S.gsa1SkinsOpen, "Character Select's S.Open looks in the skins folder first")
    check(F.QuickLook("the test") == false, "nothing changed: the quick look reads nothing more")
    M.data["gsa1/skins/sonic/Delta Skin/skin.ini"] = ini({ "char_name=Delta" })
    M.data["gsa1/skins/sonic/Delta Skin/d.sa1mdl"] = model()
    check(F.QuickLook("the test") == true and K.SKINS.delta_skin ~= nil, "a new folder: the quick look reads the skins again")
    M.data["gsa1/skins/sonic/Delta Skin/skin.ini"] = { data = ini({ "char_name=Delts" }), time = 1700000700 }
    check(F.QuickLook("the test") == true and K.SKINS.delta_skin and K.SKINS.delta_skin.title == "Delts", "skin.ini edited to the same size: Character Select's quick look sees it by its time")
    M.data["gsa1/skins/sonic/Delta Skin/skin.ini"], M.data["gsa1/skins/sonic/Delta Skin/d.sa1mdl"] = nil, nil
    F.QuickLook("the test")
    check(K.SKINS.delta_skin == nil, "and gone again")
end

-- THE LIVE UPDATE ON A REAL NTFS FOLDER ----------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    local base = tests .. "/../build/test_skins_live"
    -- (a folder left by an interrupted earlier run is removed first: host_remove takes only paths with "/test_skins" in them)
    local function rmtree(dir)
        for _, f in ipairs(host_list(dir, "*") or {}) do host_remove(dir .. "/" .. f) end
        for _, d in ipairs(host_list(dir, "*", 1) or {}) do rmtree(dir .. "/" .. d) end
        host_remove(dir)
    end
    rmtree(base)
    local made = {}
    local function mk(p) if host_mkdir(p) then made[#made + 1] = p end end
    local function wr(p, s) if host_writefile(p, s) then made[#made + 1] = p end end
    mk(base)
    mk(base .. "/gsa1")
    mk(base .. "/gsa1/skins")
    mk(base .. "/gsa1/skins/sonic")
    mk(base .. "/gsa1/skins/sonic/Disk One")
    wr(base .. "/gsa1/skins/sonic/Disk One/skin.ini", ini({ "char_name=Disk One" }))
    wr(base .. "/gsa1/skins/sonic/Disk One/one.sa1mdl", model())
    check(#made == 7, "the test's own folder on the disk (%d made)", #made)
    local keep = M.data
    M.data, M.dataRoot = nil, base
    GSA1.SkinsMod = nil
    F.Scan("the live test on the disk")
    form = new_form()
    P.BuildPage(form)
    run_frames(2.5)
    check(K.SKINS.disk_one ~= nil and string.find(texts(form), "sonic/Disk One", 1, true) ~= nil, "on NTFS: the page lists the skin")
    -- a second skin written while the page is shown
    local d2 = base .. "/gsa1/skins/sonic/Disk Two"
    mk(d2)
    wr(d2 .. "/skin.ini", ini({ "char_name=Disk Two" }))
    wr(d2 .. "/two.sa1mdl", model())
    local c0, t0 = P.stats.changes, M.T
    while P.stats.changes == c0 and M.T - t0 < 3 do run_frames(1 / 60) end
    check(K.SKINS.disk_two ~= nil and string.find(texts(form), "sonic/Disk Two: Disk Two", 1, true) ~= nil, "on NTFS: a skin folder written while the page is shown appears %.2f s later",
        M.T - t0)
    local tq = host_clock()
    F.QuickSignature()
    info("on NTFS: one look, %d names with their sizes and times, %.3f ms (host_clock)", tonumber(F.lookNames) or -1, (host_clock() - tq) * 1000)
    -- r1b-fix-gsa1 (r1b-verify-gsa1's fail 3): skin.ini rewritten to the same size once Windows' clock has passed the second of its last write (file.Time and host_stat are in seconds); a
    -- model two folders down
    local old_size, old_time = host_stat(d2 .. "/skin.ini")
    local touched, tw = false, host_clock()
    repeat
        local s0 = host_clock()
        while host_clock() - s0 < 0.05 do end
        host_writefile(d2 .. "/skin.ini", ini({ "char_name=Disk Owt" }))
        local _, tnow = host_stat(d2 .. "/skin.ini")
        touched = tnow ~= nil and tnow ~= old_time
    until touched or host_clock() - tw > 3
    local new_size = host_stat(d2 .. "/skin.ini")
    c0, t0 = P.stats.changes, M.T
    while P.stats.changes == c0 and M.T - t0 < 3 do run_frames(1 / 60) end
    check(touched and new_size == old_size and K.SKINS.disk_two and K.SKINS.disk_two.title == "Disk Owt" and string.find(texts(form), "Disk Owt", 1, true) ~= nil,
        "on NTFS: skin.ini rewritten to the same size (%s bytes): seen by its time %.2f s later", tostring(new_size), M.T - t0)
    mk(d2 .. "/models")
    mk(d2 .. "/models/deep")
    wr(d2 .. "/models/deep/three.sa1mdl", model())
    c0, t0 = P.stats.changes, M.T
    while P.stats.changes == c0 and M.T - t0 < 3 do run_frames(1 / 60) end
    check(K.SKINS.disk_two and #K.SKINS.disk_two.models == 2, "on NTFS: a model added two folders down: seen %.2f s later (%d model files)", M.T - t0,
        K.SKINS.disk_two and #K.SKINS.disk_two.models or -1)
    -- and removed
    host_remove(d2 .. "/models/deep/three.sa1mdl")
    host_remove(d2 .. "/models/deep")
    host_remove(d2 .. "/models")
    host_remove(d2 .. "/two.sa1mdl")
    host_remove(d2 .. "/skin.ini")
    host_remove(d2)
    c0, t0 = P.stats.changes, M.T
    while P.stats.changes == c0 and M.T - t0 < 3 do run_frames(1 / 60) end
    check(K.SKINS.disk_two == nil and not string.find(texts(form), "Disk Two", 1, true), "on NTFS: removed, gone from the page")
    M.dataRoot, M.data = nil, keep
    for i = #made, 1, -1 do host_remove(made[i]) end
    check(host_stat(base) == nil, "the test's folder removed")
    F.Scan("after the live test")
end

-- 1.0.0-beta2 (beta 1c's part; MP-1c): with a module that draws a custom skin's Super Sonic, upgrade pieces, aura model and quills (gsa1.FEATURES.skin_file 2) the six controls are
-- usable and the page's line says what they do, with no greyed line about them
do
    G.FEATURES.skin_file = 2
    local f2 = new_form()
    local host_keep = P.host
    P.BuildPage(f2)
    P.host = host_keep
    local t2 = texts(f2)
    local b2 = bound(f2)
    local used = {}
    for _, r in ipairs(f2.rows) do
        local cvn = (r.kind == "CheckBox" and r.b) or r.gsa1ConVar
        if cvn == "gsa1_skins_super" or cvn == "gsa1_skins_upgrades" or cvn == "gsa1_skins_aura" or cvn == "gsa1_skins_quills" or string.match(tostring(cvn), "^gsa1_skin_[%w_]+_quills$") then
            used[#used + 1] = cvn .. "=" .. tostring(r.enabled)
        end
    end
    table.sort(used)
    -- (the skins left at this point: Alpha Skin; the Mod Loader stand-in is gone since the NTFS part, so Plate Mod is refused and has no block)
    check(table.concat(used, " ") == "gsa1_skin_alpha_skin_quills=nil gsa1_skins_aura=nil gsa1_skins_quills=nil gsa1_skins_super=nil gsa1_skins_upgrades=nil"
        and b2.gsa1_skins_super == "CheckBox" and b2.gsa1_skins_upgrades == "combo" and b2.gsa1_skins_aura == "combo" and b2.gsa1_skins_quills == "CheckBox"
        and b2.gsa1_skin_alpha_skin_quills == "combo", "MP-1c with skin_file 2: the controls usable (never greyed) (%s)", table.concat(used, " "))
    check(string.find(t2, "A custom skin with its own Super Sonic files turns Super Sonic; its upgrade pieces show as its skin.ini says", 1, true) ~= nil
        and not string.find(t2, "need the 1.0.0-beta2 module", 1, true) and not string.find(t2, "needs the 1.0.0-beta2 module", 1, true) and not string.find(t2, "beta 1c", 1, true),
        "MP-1c with skin_file 2: the page's line says what the rows do; no greyed line about them")
    G.FEATURES.skin_file = 1
end

-- nothing written
do
    local w = {}
    for _, x in ipairs(M.dataWrites or {}) do if string.find(x[2], "skins", 1, true) or string.find(x[2], "%.ini$") then w[#w + 1] = x[1] .. " " .. x[2] end end
    check(#w == 0, "the page wrote nothing in any skins folder (%s)", table.concat(w, ", "))
end

return done()
