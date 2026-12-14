-- feat_setrow_test.lua - the SET row on Character Select (1.0.0-beta2, lane b2-setrow; sadc docs/research/gsa1_100_set.md 7.4,
-- 7.5, 8.1-8.4, 12, 13.1 with RS.6, RS.7, RX.1, RY.12 and [14.1av] / [14.1bl]; gsa1_100_select.md 4.9; gsa1_100_b2.md 4.1, 8.1):
-- feat/sh_setrow.lua and feat/cl_setrow.lua with the REAL Character Select (feat/sh_charselect.lua, cl_charselect.lua,
-- cl_charselect_bar.lua and the upgrade band, as tests/feat_charselect_test.lua loads them; that test is read, never edited), the
-- REAL client side of the SET files (feat/sh_setfile.lua, cl_setfile.lua: lane b2-set's public face) and the real cl_character.lua,
-- in Garry's Mod's own LuaJIT (tests/lua_host.c) with tests/lua_mock.lua.
--   lua_host tests/feat_setrow_test.lua <tests dir> <addon/lua dir>
-- The test's own mocks live in this file only (tests/lua_mock.lua is not changed): the vgui panels with children, focus and the
-- mouse; the keyboard; a model of the game's screen (the module's feature "frontend", as feat_charselect_test.lua's, with a
-- shorter pose); and a small model of the server's side of the SET files: every net message the client sends to the server is
-- decoded as GSA1.SetFile.Send writes it (op, name, letter, flags, how, folder, author), kept, and answered the way
-- feat/sv_setfile.lua answers (GSA1SetLoading's info before the first removal, the finished load's info, No SET, a reset), one
-- frame later. The server's own reader, writer and loader are lane b2-set's and are tested by tests/feat_setfile_test.lua.
-- Checks (13.1's rows of the row, the switch and No SET): the pure rules; the row in both designs (R and S), a child of the
-- screen's panel at the top right with the keyboard off; Tab and X cycle, Y does nothing to it, a click (right: back), the focus
-- given back after a click and each Tab, Tab skipped when it is the screen's own key; the words for the character under the
-- cursor and a SET with no file skipped; no input while the Upgrades band is up; Escape and Start take the same path with and
-- without the row (S.stats and the close reason); the picks (Keep, No SET, a SET, the same SET again, a changed SET, a SET with no
-- file, any file); a refused file red before the pick (8.3: the row reads and parses the selected file, on selection only; its pick
-- loads nothing; a mended file loads; another map's file; a Workshop copy; over the cap unread; a reset reads none; a multiplayer
-- client without the server's files reads none); a pick waiting for the disc fires later, no pick disarms, a pick whose spawn fails disarms (RS.6); TakePick in
-- both orders of two listeners; SF.Loading() from the pick (RS.7); the first selection by every case of 8.2; No SET remembered on
-- the map; THE SWITCH ROWS: every route of 7.4 for every pair of the nine kinds: no op reaches the server, the server's Set.info
-- byte-identical, no object made or removed, TakePick "no load", the chat line once when the new kind has its own file; a static
-- check that no GSA1CharacterCreated / GSA1CharacterRemoved listener in feat/*setfile*.lua or feat/*setrow*.lua calls
-- SF.FileFor, a load or TakePick's load path; the page's three settings with their controls; the self-check lines in the log;
-- nothing allocated with Character Select closed; D2's SHA-1s of cl_charselect.lua and sh_charselect.lua.
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_setrow_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")

local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end

local MAP = "gm_setrow_test"
game.GetMap = function() return MAP end

-- D2 (master): the two Character Select files are never edited (gsa1_100_b2.md 8.2 item 6) ---------------------------------------
local D2 = { ["cl_charselect.lua"] = "8026614c50fdb080999c55eda228088bc091730f", ["sh_charselect.lua"] = "2614c900933d44233b5a62d3e14280fa421b5d08" }
local function sha1(s)
    local band, bor, bxor, bnot, rol, lshift, rshift, tobit = bit.band, bit.bor, bit.bxor, bit.bnot, bit.rol, bit.lshift, bit.rshift, bit.tobit
    local h0, h1, h2, h3, h4 = tobit(0x67452301), tobit(0xEFCDAB89), tobit(0x98BADCFE), tobit(0x10325476), tobit(0xC3D2E1F0)
    local ml = #s * 8
    local function be32(n) return string.char(band(rshift(n, 24), 255), band(rshift(n, 16), 255), band(rshift(n, 8), 255), band(n, 255)) end
    s = s .. "\128" .. string.rep("\0", (55 - #s) % 64) .. be32(math.floor(ml / 4294967296)) .. be32(ml % 4294967296)
    local w = {}
    for i = 1, #s, 64 do
        for j = 0, 15 do
            local a, b, c, d = string.byte(s, i + j * 4, i + j * 4 + 3)
            w[j] = bor(lshift(a, 24), lshift(b, 16), lshift(c, 8), d)
        end
        for j = 16, 79 do w[j] = rol(bxor(w[j - 3], w[j - 8], w[j - 14], w[j - 16]), 1) end
        local a, b, c, d, e = h0, h1, h2, h3, h4
        for j = 0, 79 do
            local f, k
            if j < 20 then f, k = bor(band(b, c), band(bnot(b), d)), 0x5A827999
            elseif j < 40 then f, k = bxor(b, c, d), 0x6ED9EBA1
            elseif j < 60 then f, k = bor(band(b, c), band(b, d), band(c, d)), 0x8F1BBCDC
            else f, k = bxor(b, c, d), 0xCA62C1D6 end
            local t = tobit(rol(a, 5) + f + e + k + w[j])
            e, d, c, b, a = d, c, rol(b, 30), a, t
        end
        h0, h1, h2, h3, h4 = tobit(h0 + a), tobit(h1 + b), tobit(h2 + c), tobit(h3 + d), tobit(h4 + e)
    end
    return bit.tohex(h0, 8) .. bit.tohex(h1, 8) .. bit.tohex(h2, 8) .. bit.tohex(h3, 8) .. bit.tohex(h4, 8)
end
do
    check(sha1("abc") == "a9993e364706816aba3e25717850c26c9cd0d89d" and sha1("") == "da39a3ee5e6b4b0d3255bfef95601890afd80709",
        "the test's SHA-1 gives the known answers for \"abc\" and \"\"")
    for name, want in pairs(D2) do
        local src = host_read(root .. "/gsa1/feat/" .. name)
        local got = src and sha1(src) or "missing"
        check(got == want, "D2: feat/%s is unchanged (SHA-1 %s, wants %s)", name, got, want)
    end
end

-- only Character Select's files (as feat_charselect_test.lua keeps them), the SET files' and the row's --------------------------------
local real_list = host_list
host_list = function(dir, pat, dirs)
    local out = real_list and real_list(dir, pat, dirs) or {}
    if dirs then return out end
    if string.find(dir, "/gsa1/feat$") then
        local keep = {}
        for _, n in ipairs(out) do
            if string.find(n, "_charselect%.lua$") or string.find(n, "_jukebox%.lua$") or n == "cl_hud.lua" or n == "cl_charselect_bar.lua" or
                string.find(n, "_upgrades%.lua$") or string.find(n, "_skins%.lua$") or string.find(n, "_skinhud%.lua$") or string.find(n, "_text%.lua$") or
                string.find(n, "_setfile%.lua$") or string.find(n, "_setrow%.lua$") then keep[#keep + 1] = n end
        end
        return keep
    end
    return out
end

-- the stubs -----------------------------------------------------------------------------------------------------------------------
local lists = {}
list = {
    Set = function(name, k, v) lists[name] = lists[name] or {} lists[name][k] = v end,
    Get = function(name) return lists[name] or {} end,
    GetForEdit = function(name) lists[name] = lists[name] or {} return lists[name] end,
}
local KEY_TAB_, KEY_ESC, KEY_ENTER_, KEY_U_ = KEY_TAB or 67, KEY_ESCAPE or 70, KEY_ENTER or 64, KEY_U or 31
local M_LEFT, M_RIGHT = MOUSE_LEFT or 107, MOUSE_RIGHT or 108
local keys, binds, keybinds, codes = {}, {}, {}, {}
input = {
    IsButtonDown = function(code) return keys[code] == true end,
    IsKeyDown = function(code) return keys[code] == true end,
    IsMouseDown = function(code) return keys[code] == true end,
    LookupBinding = function(b) return binds[b] end,
    LookupKeyBinding = function(code) return keybinds[code] end,
    GetKeyCode = function(name) return codes[name] end,
    GetKeyName = function(code) return "key" .. tostring(code) end,
}
-- the panels: vgui.Create(class, parent); a parent's Remove removes its children (as vgui does); RequestFocus counted
local panels = {}
local PANEL = {}
PANEL.__index = PANEL
function PANEL:SetPos(x, y) self.x, self.y = x, y end
function PANEL:SetSize(w, h) self.w, self.h = w, h end
function PANEL:GetWide() return self.w or 0 end
function PANEL:GetTall() return self.h or 0 end
function PANEL:MakePopup() self.popup = true end
function PANEL:SetKeyboardInputEnabled(b) self.keyboard = b end
function PANEL:SetMouseInputEnabled(b) self.mouse = b end
function PANEL:CursorPos() return self.cx or 0, self.cy or 0 end
function PANEL:SetConVar(c) self.convar = c end
function PANEL:SetTall() end
function PANEL:SetImage(p) self.image = p end
function PANEL:SetCursor(c) self.cursor = c end
function PANEL:GetParent() return self.parent end
function PANEL:GetChildren() return self.children or {} end
function PANEL:IsVisible() return not self.removed and self.visible ~= false end
function PANEL:IsValid() return not self.removed end
function PANEL:RequestFocus() self.focusCount = (self.focusCount or 0) + 1 end
function PANEL:Remove()
    if self.removed then return end
    self.removed = true
    for _, c in ipairs(self.children or {}) do c:Remove() end
    if self.OnRemove then self:OnRemove() end
end
local function new_panel(cls, parent)
    local p = setmetatable({ cls = cls, parent = parent }, PANEL)
    if parent then
        parent.children = parent.children or {}
        parent.children[#parent.children + 1] = p
    end
    panels[#panels + 1] = p
    return p
end
vgui = {
    Create = function(cls, parent) return new_panel(cls, parent) end,
    CursorVisible = function()
        for _, p in ipairs(panels) do if p.popup and not p.removed then return true end end
        return false
    end,
}
gui.HideGameUI = function() M.ui = false end
gui.IsConsoleVisible = function() return false end
local texts = {}
surface.CreateFont = function() end
surface.DrawTexturedRect = function() end
surface.SetDrawColor = function() end
surface.SetFont = function() end
surface.GetTextSize = function(t) return #tostring(t) * 9, 18 end
draw.RoundedBox = function() end
draw.SimpleText = function(t, font, x, y, col) texts[#texts + 1] = { t = t, font = font, col = col } end
ents.FindByClass = function() return {} end
local CHATS = {}
chat.AddText = function(...)
    local t = {}
    for _, v in ipairs({ ... }) do if type(v) == "string" then t[#t + 1] = v end end
    CHATS[#CHATS + 1] = table.concat(t)
end
Derma_Query = function() end
local cookies = {}
cookie = { GetNumber = function(k, d) return tonumber(cookies[k]) or d end, Set = function(k, v) cookies[k] = v end }

-- the module: the jukebox (Character Select's music), the controller, and the game's screen (below) -------------------------------------
local G = M.module({ features = { jukebox = 1 } })
local jb = { [0] = "idle", [1] = "idle" }
function G.MusicList() return nil, "loading" end
function G.JukeboxPlay(ch) jb[ch] = "playing" return true, "loading" end
function G.JukeboxStop(ch) jb[ch] = "idle" return true end
function G.JukeboxPause() return true end
function G.JukeboxSeek() return true end
function G.JukeboxVolume() return true end
function G.JukeboxUpdate() return jb[1] == "playing" and 1 or 0 end
function G.JukeboxState(ch, out)
    out = out or {}
    out.music, out.state = -1, jb[ch] or "idle"
    return out
end
function G.JukeboxStatus() return { ready = true } end
function G.AudioOpen() return true, "ok" end
function G.AudioDuck() return true end
local pad = { connected = false, raw = 0, sx = 0, sy = 0 }
function G.PadPoll(dt, paused, out)
    out = out or {}
    out.connected, out.active, out.yaw, out.pitch, out.reset = pad.connected, false, 0, 0, false
    out.raw, out.sx, out.sy, out.buttons = pad.raw, pad.sx, pad.sy, 0
    return out
end

-- the game's screen (Design R): a model as feat_charselect_test.lua's (LEFT / RIGHT slide 20 frames, A or START picks and the pose
-- runs FE.POSE frames before "done", B leaves after 9 frames)
local FE = { open = false, opens = 0, closes = 0, events = {}, POSE = 30 }
local FE_NAMES = { [0] = { [0] = "AVA_BACK00" }, [1] = { [0] = "sphe_7", [1] = "title", [2] = "sinkou_0", [3] = "dlg" } }
G.FRONTEND = { KIND = 32, PRI_3D = -20, LEFT = 1, RIGHT = 2, UP = 4, DOWN = 8, A = 16, B = 32, START = 64, SLOTS = 7 }
local F = G.FRONTEND
function G.FrontendTextureArchives() return { { name = "AVA_BACK", count = 1 }, { name = "ADV_WINDOW", count = 4 } } end
function G.FrontendTextureCount(a) return a == 1 and 4 or 1 end
function G.FrontendTexture(index, archive)
    local n = FE_NAMES[archive or 0] and FE_NAMES[archive or 0][index]
    if not n then return nil, "no such texture" end
    return { w = 8, h = 8, fmt = 0, dfmt = 0, alpha = 0, name = n, runs = string.rep("\0\0\0\0\8\0\255\255\255\255", 8), nruns = 8, canary = false }
end
function G.FrontendTexturePixel() return 255, 255, 255, 255 end
function G.FrontendStats(out) return out or {} end
function G.FrontendUpgradeModels() return true end
local function fe_emit(kind, id) FE.events[#FE.events + 1] = { kind = kind, id = id } end
function G.FrontendOpen(a)
    if FE.open then return nil, "a front end is open already", "open" end
    FE.open, FE.opens = true, FE.opens + 1
    FE.slot, FE.slots, FE.frame, FE.phase, FE.pose, FE.acc, FE.prev = a.slot or 0, 7, 0, 0, 0, 0, 0
    FE.events = {}
    fe_emit("music", 24)
    return true
end
function G.FrontendClose()
    if FE.open then FE.closes = FE.closes + 1 end
    FE.open = false
    return true
end
function G.FrontendTick(dt, sx, sy, buttons)
    if not FE.open then return nil, "no front end is open", "not_ready" end
    FE.acc = FE.acc + dt
    local n = 0
    while FE.acc >= 1 / 60 - 1e-9 and n < 8 do
        FE.acc = FE.acc - 1 / 60
        n = n + 1
        FE.frame = FE.frame + 1
        local down = n == 1 and buttons or FE.prev
        local edge = bit.band(down, bit.bnot(FE.prev))
        FE.prev = down
        if FE.phase == 0 then
            if bit.band(edge, F.LEFT + F.RIGHT) ~= 0 then
                FE.phase, FE.slideEnd, FE.dir = 1, FE.frame + 20, bit.band(edge, F.RIGHT) ~= 0 and 1 or -1
            elseif bit.band(edge, F.A + F.START) ~= 0 then
                FE.phase, FE.pose = 3, 0
                fe_emit("pick", FE.slot)
            elseif bit.band(edge, F.B) ~= 0 then
                FE.phase, FE.leave = 4, FE.frame + 9
            end
        elseif FE.phase == 1 then
            if FE.frame >= FE.slideEnd then
                FE.slot = (FE.slot + FE.dir) % FE.slots
                FE.phase = 0
                fe_emit("select", FE.slot)
            end
        elseif FE.phase == 3 then
            FE.pose = FE.pose + 1
            if FE.pose == FE.POSE then fe_emit("done", FE.slot) end
        elseif FE.phase == 4 then
            if FE.frame >= FE.leave then fe_emit("cancel", -1) end
        end
    end
    return n
end
function G.FrontendState(out)
    if not FE.open then return nil, "no front end is open", "not_ready" end
    out = out or {}
    out.slot, out.slots, out.phase, out.frame, out.pose_frames, out.kind, out.faults = FE.slot, FE.slots, FE.phase, FE.frame, FE.pose, 0, 0
    return out
end
function G.FrontendEvents(out)
    if not FE.open then return nil, "no front end is open", "not_ready" end
    out = out or {}
    local n = #FE.events
    for i = 1, n do
        out[i] = out[i] or {}
        out[i].kind, out[i].id = FE.events[i].kind, FE.events[i].id
    end
    FE.events = {}
    out.count = n
    return n, out
end
local function fe_quad(D, V, d, archive, tex, flags, pri, x0, y0, x1, y1)
    local nv = #V / 8
    local k = d * 11
    D[k + 1], D[k + 2], D[k + 3], D[k + 4], D[k + 5], D[k + 6], D[k + 7], D[k + 8], D[k + 9], D[k + 10], D[k + 11] = 0, nv, 6, archive, tex, flags, 1, 0, pri, 0, 0
    for _, p in ipairs({ { x0, y0, 0, 0 }, { x1, y0, 1, 0 }, { x1, y1, 1, 1 }, { x0, y0, 0, 0 }, { x1, y1, 1, 1 }, { x0, y1, 0, 1 } }) do
        local o = #V
        V[o + 1], V[o + 2], V[o + 3], V[o + 4], V[o + 5], V[o + 6], V[o + 7], V[o + 8] = p[1], p[2], p[3], p[4], 255, 255, 255, 255
    end
end
function G.FrontendScreen(out, force)
    if not FE.open then return nil, "no front end is open", "not_ready" end
    if out.gen == FE.frame and not force then return FE.frame, false end
    local D, V = {}, {}
    out.d, out.v, out.s = D, V, {}
    out.gen, out.w, out.h, out.ns = FE.frame, 640, 480, 0
    fe_quad(D, V, 0, 0, 0, 0, -100, 0, 0, 640, 480)
    fe_quad(D, V, 1, 1, 1, 1, -60, 0, 0, 640, 40)
    local ring0 = #V / 8
    for k = 0, 8 do fe_quad(D, V, 2, 1, 0, 1, -40, 100 + 60 * k, 420, 132 + 60 * k, 452) end
    D[2 * 11 + 2], D[2 * 11 + 3] = ring0, 9 * 6
    out.nd, out.nv = 3, #V / 8
    return FE.frame, true
end
function G.FrontendRender()
    if not FE.open then return nil, "no front end is open", "not_ready" end
    return 0, FE.frame, 0
end
function G.FrontendBatches(out)
    out = out or {}
    out.gen, out.count, out.triangles = FE.frame, 0, 0
    return 0, out
end
function G.FrontendPrepareView() return true end
function G.FrontendEmitBatch() return 0 end
function G.FrontendView() return Vector(0, 0, 0), Angle(0, -90, 0), 70 end

-- the network: every message the client sends is decoded; the SET files' commands go to the server's model ----------------------------
local NET = { cur = nil, sent = {} }
local SV
net.Start = function(name) NET.cur = { name = name, v = {} } end
local function put(v) if NET.cur then NET.cur.v[#NET.cur.v + 1] = v end end
net.WriteUInt, net.WriteString, net.WriteBool, net.WriteFloat, net.WriteVector, net.WriteInt = put, put, put, put, put, put
net.SendToServer = function()
    local m = NET.cur
    NET.cur = nil
    if not m then return end
    NET.sent[#NET.sent + 1] = m
    if m.name == "gsa1_setf_cmd" and SV then SV.receive(m.v) end
end

-- the addon ------------------------------------------------------------------------------------------------------------------------
GSA1 = nil
M.included = {}
local ok_load, err_load = pcall(M.load, "autorun/gsa1_autorun.lua")
local feat_errors = GSA1 and GSA1.FeatureFileErrors or {}
local loaded = {}
for _, n in ipairs(GSA1 and GSA1.FeatureFiles or {}) do loaded[n] = true end
check(ok_load and #feat_errors == 0 and loaded["sh_setrow.lua"] and loaded["cl_setrow.lua"] and loaded["cl_setfile.lua"] and loaded["cl_charselect.lua"],
    "the addon's client files load with Character Select, the SET files' client side and the row (%s)", tostring(err_load or feat_errors[1] or "no error"))
if not ok_load or #feat_errors > 0 or not (GSA1 and GSA1.SetRow and GSA1.SetFile) then return done() end
GSA1.LoadModule()
GSA1.World.state, GSA1.World.info = "applied", { min_z = -10000 }
GSA1.worldMap, GSA1.worldInfo = game.GetMap(), { min_z = -10000 }
local S, R, CSF = GSA1.CharSelect, GSA1.SetRow, GSA1.SetFile
check(type(CSF.TakePick) == "function" and CSF.TakePick == R.TakePick and type(CSF.Load) == "function" and type(CSF.None) == "function" and
    type(CSF.Info) == "function" and type(CSF.List) == "function", "GSA1.SetFile.TakePick is the row's; the SET files' public face is there")

-- every call of TakePick and what it answered (the row's listener and any other caller)
local takes = {}
local real_take = CSF.TakePick
CSF.TakePick = function(C, how)
    local a, w, f = real_take(C, how)
    takes[#takes + 1] = { C = C, how = how, a = a, w = w, f = f }
    return a, w, f
end

-- the server's model of the SET files ------------------------------------------------------------------------------------------------
local OPNAME = { [1] = "save", [2] = "load", [3] = "again", [4] = "delete", [5] = "none", [6] = "list", [7] = "reset", [8] = "status" }
SV = { info = { loaded = false }, files = {}, objects = 0, made = 0, removed = 0, fresh = 0, ops = {}, queue = {}, loadId = 0, changed = false, seq = 0 }
local function sv_msg(extra)
    local I = SV.info
    local t = { loaded = I.loaded == true, name = I.name, letter = I.letter, how = I.how, title = I.title, folder = I.folder, map = MAP,
                objects = SV.objects, changed = SV.changed, loading = false, loadId = SV.loadId, on = true }
    for k, v in pairs(extra or {}) do t[k] = v end
    return t
end
local function queue(fn) SV.queue[#SV.queue + 1] = fn end
function SV.text()
    local ks, out = {}, {}
    for k in pairs(SV.info) do ks[#ks + 1] = k end
    table.sort(ks)
    for _, k in ipairs(ks) do out[#out + 1] = k .. "=" .. tostring(SV.info[k]) end
    return table.concat(out, ";") .. "|objects=" .. SV.objects .. "|changed=" .. tostring(SV.changed)
end
function SV.receive(v)
    local op, name, li, flags, hi, folder = v[1], v[2], v[3], v[4], v[5], v[6]
    local letter, how = CSF.LETTERS[li], CSF.HOW[hi]
    SV.ops[#SV.ops + 1] = { op = OPNAME[op] or tostring(op), name = name, letter = letter, flags = flags, how = how, folder = folder }
    if op == CSF.OP.LOAD then
        local f = SV.files[name] and SV.files[name][letter]
        if not f then
            queue(function() CSF.OnResult({ kind = "refused", op = op, name = name, letter = letter, text = "no such SET file", why = "no such SET file" }) end)
            return
        end
        SV.loadId = SV.loadId + 1
        local id = SV.loadId
        local m1 = sv_msg({ loading = true, loadId = id, loadingName = name, loadingLetter = letter })
        SV.removed, SV.objects, SV.made = SV.removed + SV.objects, f.n, SV.made + f.n
        SV.info = { loaded = true, name = name, letter = letter, how = how, title = f.title, folder = folder }
        SV.changed = false
        local m2 = sv_msg({ done = id, made = f.n, refused = 0, counts = "" })
        queue(function() CSF.OnInfo(m1) end)
        queue(function() CSF.OnInfo(m2) end)
    elseif op == CSF.OP.NONE then
        SV.info = { loaded = false }
        queue(function() CSF.OnResult({ kind = "ok", op = op, text = "No SET: every object stays" }) end)
        local m = sv_msg()
        queue(function() CSF.OnInfo(m) end)
    elseif op == CSF.OP.RESET then
        SV.loadId = SV.loadId + 1
        SV.fresh = SV.fresh + 1
        local m = sv_msg({ done = SV.loadId, reset = true, made = SV.objects, counts = "" })
        queue(function() CSF.OnInfo(m) end)
    elseif op == CSF.OP.STATUS then
        local m = sv_msg()
        queue(function() CSF.OnInfo(m) end)
    end
end
function SV.deliver()
    local q = SV.queue
    SV.queue = {}
    for _, fn in ipairs(q) do fn() end
end
-- the list the server sends: folder \t name \t letter \t source \t map \t objects \t title
function SV.sendList()
    local lines = {}
    local names = {}
    for n in pairs(SV.files) do names[#names + 1] = n end
    table.sort(names)
    for _, n in ipairs(names) do
        for _, l in ipairs(CSF.SAVE_ORDER) do
            local f = SV.files[n][l]
            if f then lines[#lines + 1] = table.concat({ MAP, n, l, f.workshop and "workshop" or "own", MAP, tostring(f.n), f.title or "" }, "\t") end
        end
    end
    SV.seq = SV.seq + 1
    CSF.OnListPart(SV.seq, 1, true, table.concat(lines, "\n"))
end
-- the map's state: files { name = { letter = { title, n } } }, a SET loaded (name, letter) or not, objects
local function setup(files, loadedName, loadedLetter, objects, changed)
    SV.files = files or {}
    SV.queue = {}
    if loadedName then
        local f = SV.files[loadedName][loadedLetter]
        SV.info = { loaded = true, name = loadedName, letter = loadedLetter, how = "hand", title = f and f.title, folder = MAP }
    else
        SV.info = { loaded = false }
    end
    SV.objects = objects or 0
    SV.changed = changed == true
    SV.sendList()
    CSF.OnInfo(sv_msg())
    CSF.cl.loading = false
end
local function nops() return #SV.ops end

-- frames: Garry's Mod's Think hooks, then the panels' Think (the screen's, then the row's), their Paint, then the server's answers
local function open_panel() return S.st and S.st.panel or nil end
local function row_panel()
    local p = R.row and R.row.panel
    if p and not p.removed then return p end
    return nil
end
local function frames(n)
    for _ = 1, n or 1 do
        M.frame(1 / 60)
        local p = open_panel()
        if p and p.Think then p:Think() end
        local rp = row_panel()
        if rp and rp.Think then rp:Think() end
        p = open_panel()
        if p and p.Paint then p:Paint(p.w, p.h) end
        rp = row_panel()
        if rp and rp.Paint then rp:Paint(rp.w or 0, rp.h or 0) end
        SV.deliver()
    end
end
local function press(code)
    local p = open_panel()
    if p and p.OnKeyCodePressed then p:OnKeyCodePressed(code) end
end
local function tab()
    keys[KEY_TAB_] = true
    press(KEY_TAB_)                        -- (the popup gets Tab too: the screen does nothing with it)
    frames(1)
    keys[KEY_TAB_] = false
    frames(1)
end
local function padpress(bits)
    pad.connected = true
    pad.raw = bits
    frames(2)
    pad.raw = 0
    frames(2)
end
local function click_row(code)
    local rp = row_panel()
    if rp and rp.OnMousePressed then rp:OnMousePressed(code or M_LEFT) end
    frames(1)
end
local function sel_key() return R.row and R.row.entries and R.row.sel and R.row.entries[R.row.sel] and R.row.entries[R.row.sel].key end
local function row_words() return R.row and R.row.line end
local function keys_of(entries)
    local t = {}
    for i, e in ipairs(entries or {}) do t[i] = e.key end
    return table.concat(t, " ")
end
local function open_cs(design)
    G.FEATURES.frontend = design == "R" and 1 or nil
    S.Open("test")
    frames(2)
end
local function close_cs()
    if S.st then S.Close("test") end
    frames(2)
end
local function count_chat(pat)
    local n = 0
    for _, c in ipairs(CHATS) do if string.find(c, pat, 1, true) then n = n + 1 end end
    return n
end
local function logtext()
    if GSA1.LogFlush then GSA1.LogFlush() end
    return M.files["gsa1/log.txt"] or ""
end
-- every way out of the screen ends in S.Close(why): the reasons, in order (the log folds repeated lines, so it is not read for them)
local closes = {}
do
    local real_close = S.Close
    S.Close = function(why, ...)
        if S.st then closes[#closes + 1] = tostring(why) end
        return real_close(why, ...)
    end
end
local function close_lines() return closes end
-- Tab until the row is on this entry (at most 40 presses)
local function go(key)
    for _ = 1, 40 do
        if sel_key() == key then return true end
        tab()
    end
    return sel_key() == key
end

-- 1. the settings and the pure rules ------------------------------------------------------------------------------------------------------
do
    local want = { gsa1_setfile_pick = "1", gsa1_setfile_autopick = "1", gsa1_setfile_anyfile = "0" }
    local bad = {}
    for name, d in pairs(want) do
        local c = GSA1.CONVARS[name]
        if not (c and c.default == d and c.min == 0 and c.max == 1 and not c.server and GetConVar(name)) then bad[#bad + 1] = name end
    end
    check(#bad == 0, "the three settings of set 12: gsa1_setfile_pick 1, _autopick 1, _anyfile 0 (0..1, client)%s", #bad > 0 and (": " .. table.concat(bad, " ")) or "")
    check(string.find(GSA1.CONVARS.gsa1_setfile_autopick.help, "Off: Character Select starts on No SET", 1, true) ~= nil,
        "gsa1_setfile_autopick's help says \"Off: Character Select starts on No SET\"")
end
local SONIC, KNUX, BIG, METAL = GSA1.CharacterByName("sonic"), GSA1.CharacterByName("knuckles"), GSA1.CharacterByName("big"), { kind = 0, form = "skin", title = "Metal Sonic", name = "metalsonic" }
do
    local sets = { { name = "windy_hill", title = "Windy Hill", letters = { s = true, k = true }, workshop = {} },
                   { name = "knux_only", letters = { k = true }, workshop = {} } }
    local none = { loaded = false }
    local wh = { loaded = true, name = "windy_hill", letter = "s", title = "Windy Hill", folder = MAP }
    check(#R.Entries(none, {}, {}) == 0, "no SET saved and none loaded: no entries (no row)")
    check(keys_of(R.Entries(none, sets, {})) == "none set:windy_hill set:knux_only", "no SET loaded: No SET, then the SETs (%s)", keys_of(R.Entries(none, sets, {})))
    check(keys_of(R.Entries(wh, sets, {})) == "keep none set:windy_hill set:knux_only", "a SET loaded: Keep first, then No SET, then the SETs")
    check(keys_of(R.Entries(wh, {}, {})) == "keep none", "a SET loaded and none listed: Keep and No SET")
    check(keys_of(R.Entries(none, sets, { anyfile = true })) == "none file:windy_hill.s file:windy_hill.k file:knux_only.k",
        "gsa1_setfile_anyfile 1: the files themselves (%s)", keys_of(R.Entries(none, sets, { anyfile = true })))
    local ws = { { name = "lvl", letters = { s = true }, workshop = { s = true } } }
    check(#R.Entries(none, ws, { workshop = false }) == 0 and #R.Entries(none, ws, { workshop = true }) == 2,
        "a Workshop level's file is offered unless \"Show SETs from Workshop levels\" is off")
    local e = R.Entries(none, sets, {})
    local function lab(i, def, title) return (R.Label(e[i], none, { def = def, title = title })) end
    check(lab(2, KNUX, "Knuckles") == "windy_hill: Knuckles' own file" and lab(2, BIG, "Big") == "windy_hill: the S file (no file for Big)" and
        lab(2, SONIC, "Sonic") == "windy_hill: Sonic's own file" and lab(2, METAL, "Metal Sonic") == "windy_hill: the S file",
        "the words for the character under the cursor: own file, the S file (no file for Big), Sonic's own, a skin's S file")
    local t, red = R.Label(e[3], none, { def = BIG, title = "Big" })
    check(t == "knux_only: no file for Big" and red == true and not R.Playable(e[3], { def = BIG }) and R.Playable(e[3], { def = KNUX }) and
        R.Playable(e[1], { def = BIG }), "a SET with no file for the character: red, skipped by Tab (%s)", t)
    check((R.Label({ kind = "keep" }, wh)) == "Keep Windy Hill as it is" and (R.Label({ kind = "none" }, wh)) == "No SET" and
        (R.Label(R.Entries(none, sets, { anyfile = true })[3], none, {})) == "windy_hill: Knuckles' (K)", "Keep <name> as it is, No SET, a file's words")
    -- the first selection (8.2 [14.1bl])
    local def = { { name = "default", letters = { s = true }, workshop = {} }, { name = "other", letters = { s = true }, workshop = {} } }
    local one = { { name = "only", letters = { s = true }, workshop = {} }, { name = "_unsaved", letters = { s = true }, workshop = {} } }
    local function first(i, s, c) local en = R.Entries(i, s, {}) return en[R.FirstIndex(en, i, c) or 0] and en[R.FirstIndex(en, i, c)].key end
    check(first(wh, sets, { objects = 0 }) == "keep" and first(none, sets, { objects = 12 }) == "none" and
        first(none, def, { objects = 0, noSetHere = true, autopick = true }) == "none" and first(none, def, { objects = 0, autopick = true }) == "set:default" and
        first(none, def, { objects = 0, autopick = false }) == "none" and first(none, one, { objects = 0, autopick = true }) == "set:only" and
        first(none, sets, { objects = 0, autopick = true }) == "none",
        "the first selection: loaded Keep; objects No SET; No SET remembered No SET; default; tick off No SET; one SET (G-SA1's _unsaved not counted); two No SET")
    local fen = R.Entries(none, def, { anyfile = true })
    check(fen[R.FirstIndex(fen, none, { objects = 0, autopick = true, def = KNUX })].key == "file:default.s", "any file: the default SET's file the character would play")
    -- what a pick does (8.3)
    local a1 = R.PickAction(e[2], none, KNUX, MAP)
    local a2 = R.PickAction(e[2], none, BIG, MAP)
    local a3 = R.PickAction(e[2], wh, SONIC, MAP)
    local a4 = R.PickAction(e[2], { loaded = true, name = "windy_hill", letter = "s", folder = MAP, changed = true }, SONIC, MAP)
    local a5 = R.PickAction(e[3], wh, BIG, MAP)
    local a6 = R.PickAction(e[3], none, BIG, MAP)
    local a7 = R.PickAction(R.Entries(none, sets, { anyfile = true })[3], none, BIG, MAP)
    check(a1.op == "load" and a1.letter == "k" and a1.how == "charselect" and a2.op == "load" and a2.letter == "s" and a3.op == "reset" and
        a4.op == "load" and a5.op == "nofile" and a5.to == "keep" and a6.op == "nofile" and a6.to == "none" and a7.op == "load" and a7.letter == "k" and
        a7.how == "anyfile" and R.PickAction({ kind = "keep" }, wh).op == "keep" and R.PickAction({ kind = "none" }, wh).forget == true,
        "a pick: own file, else S; the same file loaded and unchanged: a reset; changed: a load; no file: Keep / No SET with a sentence; any file whoever plays")
    check((R.Label({ kind = "keep" }, { loaded = true, name = "x", title = "%s%n%d" })) == "Keep %s%n%d as it is", "a title with format characters is only text")
end

-- 2. the SET Files page: the three rows through the page's hook ----------------------------------------------------------------------------
do
    local calls = {}
    local P = setmetatable({}, { __index = function(t, k)
        return function(self, a, b)
            calls[#calls + 1] = { k, a, b }
            local c = { AddChoice = function() end, Clear = function() end, SetValue = function() end, GetValue = function() end,
                        SetEnabled = function() end, SetText = function() end, InvalidateLayout = function() end }
            return c
        end
    end })
    M.menu = {}
    M.run_hook("PopulateToolMenu")
    local entry
    for _, e in ipairs(M.menu) do if e.name == "SET Files" then entry = e end end
    if entry then entry.cpanel(P) end
    local boxes, helps = {}, {}
    local after = false
    for _, c in ipairs(calls) do
        if c[1] == "CheckBox" then boxes[c[3]] = c[2] end
        if c[1] == "ControlHelp" then helps[#helps + 1] = tostring(c[2]) end
    end
    check(entry ~= nil and boxes.gsa1_setfile_pick == "Offer SETs on Character Select" and
        boxes.gsa1_setfile_autopick == "Choose a level's own SET for me when nothing is placed" and
        boxes.gsa1_setfile_anyfile == "Choose any character's file, whoever you play",
        "Q menu > Options > G-SA1 > SET Files has the row's three tick boxes, each with its ConVar")
    local autohelp = false
    for i, c in ipairs(calls) do
        if c[1] == "CheckBox" and c[3] == "gsa1_setfile_autopick" and calls[i + 1] and calls[i + 1][1] == "ControlHelp" and
            calls[i + 1][2] == "Off: Character Select starts on No SET" then autohelp = true end
    end
    check(autohelp, "the tick's help line: \"Off: Character Select starts on No SET\"")
    local mine, missing = 0, {}
    for name in pairs(GSA1.CONVARS) do
        if name == "gsa1_setfile_pick" or name == "gsa1_setfile_autopick" or name == "gsa1_setfile_anyfile" then
            mine = mine + 1
            if not boxes[name] then missing[#missing + 1] = name end
        end
    end
    check(mine == 3 and #missing == 0, "every setting of the row has its control on the page (%d)", mine)
end

-- 3. no SET saved, none loaded: no row; the self-check line says why -----------------------------------------------------------------------
setup({})
GSA1.Spawn("sonic")
frames(2)
open_cs("S")
check(S.st ~= nil and R.row ~= nil and row_panel() == nil, "no SET saved for this map and none loaded: no row at all, the screen as it was")
close_cs()
check(string.find(logtext(), "setrow   self-check: no row on Character Select (no SET saved for this map and none loaded)", 1, true) ~= nil,
    "the log: \"setrow   self-check: no row on Character Select (no SET saved for this map and none loaded)\"")

-- 4. the row in Design S: a child of the screen's panel, top right, keyboard off; Tab, X, a click; Y does nothing; the words ----------------
local FILES = { windy_hill = { s = { title = "Windy Hill", n = 12 }, k = { title = "Windy Hill", n = 9 } }, knux_only = { k = { title = "Knux", n = 3 } } }
setup(FILES)
local ops0 = nops()
open_cs("S")
do
    local rp, sp = row_panel(), open_panel()
    check(rp ~= nil and rp.parent == sp and rp.keyboard == false and rp.mouse == true and rp.x and rp.y and rp.x > sp.w / 2 and rp.y < sp.h / 10,
        "Design S: the row is a child of S.st.panel at the top right (%s, %s of %sx%s), keyboard input off, mouse on", tostring(rp and rp.x),
        tostring(rp and rp.y), tostring(sp and sp.w), tostring(sp and sp.h))
    check(sel_key() == "none" and row_words() == "SET: No SET", "two SETs, nothing placed: the row starts on No SET (%s)", tostring(row_words()))
    local f0 = sp.focusCount or 0
    tab()
    check(sel_key() == "set:windy_hill" and row_words() == "SET: windy_hill: Sonic's own file" and (sp.focusCount or 0) == f0 + 1,
        "Tab: the next SET, named with Sonic's own file; the screen's panel gets the focus back (%s)", tostring(row_words()))
    tab()
    check(sel_key() == "none", "Tab again: knux_only (no file for Sonic) is skipped, back to No SET (%s)", tostring(sel_key()))
    S.st.slot = 2
    frames(1)
    tab()
    check(sel_key() == "set:knux_only" and row_words() == "SET: knux_only: Knuckles' own file", "the cursor on Knuckles: knux_only is offered (%s)", tostring(row_words()))
    S.st.slot = 4
    frames(1)
    check(row_words() == "SET: knux_only: no file for Big" and R.row.red == true, "the cursor on Big: \"knux_only: no file for Big\" in red")
    S.st.slot = 0
    frames(1)
    padpress(0x4000)
    check(sel_key() == "set:windy_hill", "X on the controller: the next entry (%s)", tostring(sel_key()))
    padpress(0x4000)
    check(sel_key() == "none", "X again (%s)", tostring(sel_key()))
    padpress(0x4000)
    padpress(0x8000)
    check(sel_key() == "set:windy_hill", "Y does nothing to the row (%s)", tostring(sel_key()))
    if S.st and S.st.panel_up and GSA1.UpgradeModels and GSA1.UpgradeModels.PanelClose then GSA1.UpgradeModels.PanelClose(S.st, "test") frames(2) end
    local f1 = sp.focusCount or 0
    click_row(M_LEFT)
    check(sel_key() == "none" and (sp.focusCount or 0) == f1 + 1, "a click on the row: the next entry; the screen's panel gets the focus back")
    click_row(M_RIGHT)
    check(sel_key() == "set:windy_hill", "a right click: the one before (%s)", tostring(sel_key()))
    check(nops() == ops0, "moving through the row sends nothing to the server")
    -- the screen's own key is Tab: Tab closes the screen and the row does not move
    binds.gsa1_charselect = "TAB"
    codes.TAB = KEY_TAB_
    local before = sel_key()
    keys[KEY_TAB_] = true
    frames(1)
    local row_after = sel_key()
    press(KEY_TAB_)
    frames(1)
    keys[KEY_TAB_] = false
    binds.gsa1_charselect, codes.TAB = nil, nil
    check(row_after == before and S.st == nil, "Tab bound to gsa1_charselect: the row skips it and Tab closes the screen as before")
    frames(2)
end

-- 5. no input while the Upgrades band is up; a click on the row goes to the screen then --------------------------------------------------
do
    GSA1.Spawn("sonic")
    frames(1)
    open_cs("S")
    press(KEY_U_)
    frames(1)
    local up = S.st and S.st.panel_up == true
    local k0 = sel_key()
    tab()
    padpress(0x4000)
    keys[M_LEFT] = nil
    click_row(M_LEFT)
    check(up and sel_key() == k0 and S.st and S.st.panel_up == true, "the Upgrades band up: Tab, X and a click leave the row alone (band %s)", tostring(up))
    click_row(M_RIGHT)
    check(S.st and not S.st.panel_up, "a right click on the row while the band is up reaches the screen: the band closes, as a right click anywhere")
    close_cs()
end

-- 6. Escape and Start take the same path with and without the row (S.stats, the close reason) -------------------------------------------
local function scenario(design, withRow)
    R.cv.pick:SetString(withRow and "1" or "0")
    setup(FILES)
    GSA1.Spawn("sonic")
    frames(2)
    local out = {}
    local function snap(tag)
        local s = S.stats
        out[#out + 1] = string.format("%s: open %s, picked %d, cancelled %d, char %s, last close %s", tag, tostring(S.st ~= nil), s.picked - out.p0,
            s.cancelled - out.c0, tostring(GSA1.Char and GSA1.Char.name), tostring(close_lines()[#close_lines()]))
    end
    out.p0, out.c0 = S.stats.picked, S.stats.cancelled
    -- Escape right after Tab, and right after a click on the row
    open_cs(design)
    tab()
    click_row(M_LEFT)
    press(KEY_ESC)
    frames(2)
    snap("Escape after Tab and a click")
    -- Escape through the game menu after a Tab
    open_cs(design)
    tab()
    M.ui = true
    frames(2)
    M.ui = false
    frames(1)
    snap("the game menu after Tab")
    -- Escape where the engine asks first, after a click
    open_cs(design)
    click_row(M_LEFT)
    local r = M.run_hook("OnPauseMenuShow")
    frames(1)
    snap("OnPauseMenuShow after a click " .. tostring(r))
    -- Start after Tab picks (the screen's own Start)
    open_cs(design)
    S.st.slot = 2
    if design == "R" then
        FE.slot = 2
        S.st.slot = 2
    end
    tab()
    pad.connected = true
    pad.raw = S.PAD_START
    frames(2)
    pad.raw = 0
    frames(design == "R" and FE.POSE + 6 or 2)
    snap("Start after Tab")
    -- Enter after a click
    open_cs(design)
    click_row(M_LEFT)
    press(KEY_ENTER_)
    frames(design == "R" and FE.POSE + 6 or 2)
    snap("Enter after a click")
    -- the band up: Escape closes; Start picks
    open_cs(design)
    if design == "S" then press(KEY_U_) else padpress(0x8000) end
    frames(1)
    tab()
    press(KEY_ESC)
    frames(2)
    snap("Escape with the band up")
    open_cs(design)
    if design == "S" then press(KEY_U_) else padpress(0x8000) end
    frames(1)
    pad.connected = true
    pad.raw = S.PAD_START
    frames(2)
    pad.raw = 0
    frames(design == "R" and FE.POSE + 6 or 2)
    snap("Start with the band up")
    pad.connected = false
    close_cs()
    out.p0, out.c0 = nil, nil
    return out
end
for _, design in ipairs({ "S", "R" }) do
    local with = scenario(design, true)
    local shown = R.stats.shown
    local without = scenario(design, false)
    local same, diff = #with == #without and #with == 7, {}
    for i = 1, math.max(#with, #without) do
        if with[i] ~= without[i] then
            same = false
            diff[#diff + 1] = tostring(with[i]) .. " / " .. tostring(without[i])
        end
    end
    check(same, "Design %s: Escape and Start take the same path with and without the row (7 cases: S.stats and the close reason)%s", design,
        #diff > 0 and (": " .. table.concat(diff, "; ")) or "")
    info("Design %s with the row: %s", design, table.concat(with, " | "))
    check(shown > 0, "Design %s: the row was shown in the runs with it", design)
    local want = { "Escape", "Escape", "Escape", "the pick", "the pick", "Escape", "the pick" }
    local right = true
    for i, w in ipairs(want) do right = right and with[i] ~= nil and string.find(with[i], "last close " .. w, 1, true) ~= nil end
    check(right and string.find(with[4] or "", "char knuckles", 1, true) ~= nil, "Design %s: Escape closes and Start or Enter picks, right after Tab, "
        .. "after a click on the row and with the band up", design)
end
R.cv.pick:SetString("1")

-- 7. Design R: the row on the game's screen, Tab cycles, a pick through the screen's pose loads the picked character's file ----------------
do
    setup(FILES)
    GSA1.Spawn("sonic")
    frames(2)
    open_cs("R")
    local rp = row_panel()
    check(S.st and S.st.design == "R" and rp ~= nil and rp.parent == open_panel() and rp.keyboard == false and sel_key() == "none",
        "Design R: the row on the game's screen, a child of its panel, keyboard off, on No SET")
    tab()
    check(sel_key() == "set:windy_hill", "Design R: Tab (%s)", tostring(sel_key()))
    FE.slot = 2
    frames(1)
    local o0 = nops()
    pad.connected = true
    pad.raw = S.PAD_START
    frames(2)
    pad.raw = 0
    frames(3)
    local k_pick = sel_key()
    tab()
    check(S.st and S.st.picked ~= nil and sel_key() == k_pick, "while the game's screen plays the pose, the row takes no input")
    frames(FE.POSE + 4)
    local op = SV.ops[#SV.ops]
    check(S.st == nil and GSA1.Char and GSA1.Char.kind == 3 and nops() == o0 + 1 and op.op == "load" and op.name == "windy_hill" and op.letter == "k" and
        op.how == "charselect" and op.folder == MAP and bit.band(op.flags, CSF.FLAG.CONFIRM_UNSAVED) ~= 0,
        "the pick: Knuckles comes up and windy_hill.k.txt is loaded, Replace with the unsaved objects kept (op %s %s.%s, how %s)",
        tostring(op and op.op), tostring(op and op.name), tostring(op and op.letter), tostring(op and op.how))
    pad.connected = false
end

-- 8. the picks of 8.3 (Design S), SF.Loading() from the pick (RS.7) -----------------------------------------------------------------------
local function pick_slot(slot, design)
    S.st.slot = slot
    if design == "R" then FE.slot = slot end
    press(KEY_ENTER_)
end
local loading_runs = function() return M.hook_runs.GSA1SetLoading or 0 end
local loaded_runs = function() return M.hook_runs.GSA1SetLoaded or 0 end
do
    -- a SET, not loaded: the picked character's own file; SF.Loading() true until GSA1SetLoaded
    setup(FILES)
    GSA1.Spawn("sonic")
    frames(2)
    open_cs("S")
    tab()
    local o0, l0, d0 = nops(), loading_runs(), loaded_runs()
    pick_slot(4)
    local now_loading = CSF.Loading()
    local t = takes[#takes]
    check(nops() == o0 + 1 and SV.ops[#SV.ops].op == "load" and SV.ops[#SV.ops].letter == "s" and t.a == "load" and t.f == "windy_hill.s.txt" and now_loading,
        "Big picks windy_hill: its S file (no B file), TakePick \"load\" windy_hill.s.txt, SF.Loading() true from the pick")
    frames(2)
    check(not CSF.Loading() and loading_runs() == l0 + 1 and loaded_runs() == d0 + 1 and CSF.Info().name == "windy_hill" and CSF.Info().letter == "s",
        "then GSA1SetLoading, GSA1SetLoaded once each, SF.Loading() false, the SET loaded")
    -- the same file again, unchanged: a reset
    open_cs("S")
    check(sel_key() == "keep" and row_words() == "SET: Keep Windy Hill as it is", "a SET loaded: the row starts on \"Keep Windy Hill as it is\" (%s)", tostring(row_words()))
    tab()
    tab()
    local fresh0 = SV.fresh
    o0 = nops()
    pick_slot(4)
    frames(2)
    check(nops() == o0 + 1 and SV.ops[#SV.ops].op == "reset" and SV.fresh == fresh0 + 1 and takes[#takes].w == "reset",
        "the same file again, unchanged: every object fresh (the op reset), TakePick \"load\" (a reset)")
    -- changed since saved: a load (Replace, the unsaved kept)
    SV.changed = true
    CSF.OnInfo(sv_msg())
    open_cs("S")
    tab()
    tab()
    o0 = nops()
    pick_slot(4)
    frames(2)
    check(nops() == o0 + 1 and SV.ops[#SV.ops].op == "load" and bit.band(SV.ops[#SV.ops].flags, CSF.FLAG.CONFIRM_UNSAVED) ~= 0,
        "the same file, changed since saved: loaded again, the unsaved objects kept first")
    -- Keep: nothing
    open_cs("S")
    o0 = nops()
    local text0 = SV.text()
    pick_slot(2)
    frames(2)
    check(nops() == o0 and SV.text() == text0 and takes[#takes].a == "no load" and takes[#takes].w == "keep" and GSA1.Char.kind == 3,
        "Keep Windy Hill as it is, Knuckles picked: nothing sent, the SET stays, TakePick \"no load\"")
    -- a SET with no file for the picked character: Keep, with a sentence
    open_cs("S")
    S.st.slot = 2
    frames(1)
    go("set:knux_only")
    check(sel_key() == "set:knux_only", "Knuckles under the cursor: knux_only (%s)", tostring(sel_key()))
    o0 = nops()
    local c0 = #CHATS
    pick_slot(4)
    frames(2)
    check(nops() == o0 and takes[#takes].w == "no file" and #CHATS > c0 and string.find(CHATS[#CHATS], "knux_only has no file for Big. Keep Windy Hill as it is: nothing changes.", 1, true),
        "knux_only picked as Big: nothing loads, the chat says why (%s)", tostring(CHATS[#CHATS]))
    -- No SET with a SET loaded: the op none, the objects kept, no GSA1SetLoading, SF.Loading() false; remembered on the map
    open_cs("S")
    tab()
    o0 = nops()
    local l1, objs, made0, rem0 = loading_runs(), SV.objects, SV.made, SV.removed
    pick_slot(0)
    local loading_now = CSF.Loading()
    frames(2)
    check(nops() == o0 + 1 and SV.ops[#SV.ops].op == "none" and not SV.info.loaded and SV.objects == objs and SV.made == made0 and SV.removed == rem0 and
        loading_runs() == l1 and not loading_now and not CSF.Loading() and takes[#takes].a == "no load" and takes[#takes].w == "none" and not CSF.Info().loaded,
        "No SET picked with a SET loaded: the op none, Set.info empty, every object kept, no GSA1SetLoading, SF.Loading() false, TakePick \"no load\"")
    check(R.noSet[MAP] == true, "No SET is remembered on this map for the session")
    -- any file, whoever plays
    R.cv.anyfile:SetString("1")
    setup(FILES)
    open_cs("S")
    local en = keys_of(R.row.entries)
    check(en == "none file:knux_only.k file:windy_hill.s file:windy_hill.k", "any file: the row lists the files (%s)", en)
    while sel_key() ~= "file:windy_hill.k" and R.stats.cycles < 10000 do tab() end
    check(row_words() == "SET: windy_hill: Knuckles' (K)", "any file: \"windy_hill: Knuckles' (K)\" (%s)", tostring(row_words()))
    o0 = nops()
    pick_slot(4)
    frames(2)
    local op = SV.ops[#SV.ops]
    check(nops() == o0 + 1 and op.op == "load" and op.letter == "k" and op.how == "anyfile" and GSA1.Char.kind == 7,
        "any file: Knuckles' file played as Big, how \"anyfile\" (pinned)")
    R.cv.anyfile:SetString("0")
end

-- 9. a pick that waits for the disc fires later; no pick disarms; a pick whose spawn fails disarms (RS.6) ----------------------------------
do
    local real_ready = GSA1.EnsureReady
    setup({ windy_hill = FILES.windy_hill })
    R.noSet[MAP] = nil
    GSA1.Remove(true)
    frames(1)
    open_cs("S")
    check(sel_key() == "set:windy_hill", "nothing placed, one SET: the row starts on it (%s)", tostring(sel_key()))
    GSA1.EnsureReady = function() return false, "loading" end
    local o0 = nops()
    pick_slot(2)
    frames(3)
    check(S.st == nil and GSA1.pendingSpawn == "knuckles" and R.armed ~= nil and nops() == o0, "the disc still loading: the pick is armed, nothing sent yet")
    frames(10)
    check(R.armed ~= nil, "it stays armed while the spawn is pending")
    GSA1.EnsureReady = real_ready
    local pend = GSA1.pendingSpawn
    GSA1.pendingSpawn = nil
    GSA1.Spawn(pend)
    frames(2)
    check(GSA1.Char and GSA1.Char.kind == 3 and R.armed == nil and nops() == o0 + 1 and SV.ops[#SV.ops].op == "load" and SV.ops[#SV.ops].letter == "k",
        "the spawn comes: the armed pick loads windy_hill.k.txt then")
    -- the old character is still there while the pick waits for the disc: its respawn or re-creation never takes the pick
    setup({ windy_hill = FILES.windy_hill })
    R.noSet[MAP] = nil
    GSA1.Spawn("sonic")
    frames(2)
    open_cs("S")
    go("set:windy_hill")
    GSA1.EnsureReady = function() return false, "loading" end
    o0 = nops()
    pick_slot(2)
    frames(2)
    GSA1.EnsureReady = real_ready
    local still = GSA1.Char and GSA1.Char.kind == 0 and R.armed ~= nil
    GSA1.Respawn("test")
    GSA1.Recreate("test")
    frames(1)
    local untouched = nops() == o0 and R.armed ~= nil and takes[#takes].w == "no pick"
    pend = GSA1.pendingSpawn
    GSA1.pendingSpawn = nil
    GSA1.Spawn(pend)
    frames(2)
    check(still and untouched and GSA1.Char.kind == 3 and nops() == o0 + 1 and SV.ops[#SV.ops].letter == "k",
        "while the pick waits, Sonic's respawn and re-creation take nothing (TakePick \"no load\"); Knuckles' spawn then loads his file")
    -- no pick: nothing armed, a later spawn loads nothing
    setup({ windy_hill = FILES.windy_hill })
    GSA1.Remove(true)
    open_cs("S")
    press(KEY_ESC)
    frames(2)
    o0 = nops()
    GSA1.Spawn("tails")
    frames(2)
    check(R.armed == nil and nops() == o0 and takes[#takes].w == "no pick", "closed without a pick: nothing armed, a later spawn loads nothing")
    -- a pick whose spawn fails (no character, nothing pending): gone, a later spawn loads nothing
    GSA1.Remove(true)
    open_cs("S")
    GSA1.EnsureReady = function() return false, "no disc" end
    pick_slot(2)
    frames(3)
    GSA1.EnsureReady = real_ready
    check(S.st == nil and GSA1.Char == nil and R.armed == nil and nops() == o0, "a pick that made no character: disarmed at once, nothing sent")
    GSA1.Spawn("tails")
    frames(2)
    check(nops() == o0 and takes[#takes].w == "no pick", "a later spawn from the Character page loads nothing")
    -- a pending pick whose spawn is given up: gone one frame later
    GSA1.Remove(true)
    open_cs("S")
    GSA1.EnsureReady = function() return false, "loading" end
    pick_slot(2)
    frames(2)
    GSA1.EnsureReady = real_ready
    local armed = R.armed ~= nil
    GSA1.pendingSpawn = nil
    frames(3)
    GSA1.Spawn("knuckles")
    frames(2)
    check(armed and R.armed == nil and nops() == o0 and takes[#takes].w == "no pick", "a pending spawn given up: the armed pick is gone a frame later; a later spawn loads nothing")
end

-- 10. TakePick in both orders of two listeners (the row's and another feature's, as the shards' hunt) ------------------------------------
do
    local mine = M.hooks.GSA1CharacterCreated.gsa1_setrow
    for order = 1, 2 do
        setup({ windy_hill = FILES.windy_hill })
        GSA1.Spawn("sonic")
        frames(1)
        local answers = {}
        local function other(C, how) answers[#answers + 1] = table.concat({ tostring((CSF.TakePick(C, how))), tostring(takes[#takes].f) }, " ") end
        M.hooks.GSA1CharacterCreated.gsa1_setrow = nil
        M.hooks.GSA1CharacterCreated.zz_test_both = function(C, how, old)
            if order == 1 then other(C, how) mine(C, how, old) else mine(C, how, old) other(C, how) end
        end
        open_cs("S")
        go("set:windy_hill")
        local o0, t0 = nops(), #takes
        pick_slot(2)
        frames(2)
        M.hooks.GSA1CharacterCreated.zz_test_both = nil
        M.hooks.GSA1CharacterCreated.gsa1_setrow = mine
        local same = #takes == t0 + 2 and takes[t0 + 1].a == "load" and takes[t0 + 2].a == "load" and takes[t0 + 1].f == "windy_hill.k.txt" and
            takes[t0 + 2].f == takes[t0 + 1].f
        check(same and nops() == o0 + 1 and answers[1] == "load windy_hill.k.txt", "TakePick, %s: both callers get \"load windy_hill.k.txt\", one load sent",
            order == 1 and "the other listener first" or "the row's listener first")
    end
end

-- 11. the first selection on the screen, by every case of 8.2; No SET remembered; the tick off ----------------------------------------------
do
    local DEF = { default = { s = { title = "Default", n = 5 } }, other = { s = { title = "Other", n = 4 } } }
    local function first_on(files, loadedName, objects)
        setup(files, loadedName, loadedName and "s", objects)
        open_cs("S")
        local k = sel_key()
        close_cs()
        return k
    end
    R.noSet[MAP] = nil
    check(first_on(DEF, "other", 0) == "keep", "a SET loaded: Keep")
    check(first_on(DEF, nil, 7) == "none", "objects placed, no SET loaded: No SET")
    check(first_on(DEF, nil, 0) == "set:default", "nothing placed, a SET named default: that SET")
    R.cv.autopick:SetString("0")
    check(first_on(DEF, nil, 0) == "none", "\"Choose a level's own SET for me when nothing is placed\" off: No SET")
    R.cv.autopick:SetString("1")
    check(first_on({ only = { s = { n = 2 } } }, nil, 0) == "set:only", "nothing placed, exactly one SET: that SET")
    check(first_on(FILES, nil, 0) == "none", "nothing placed, two SETs and no default: No SET")
    -- the page's "Play with No SET" is remembered too (GSA1.SetFile.None)
    setup(DEF, "default", 0)
    CSF.PageNone()
    frames(2)
    check(R.noSet[MAP] == true and not CSF.Info().loaded, "\"Play with No SET\" on the page: No SET, remembered on this map")
    check(first_on(DEF, nil, 0) == "none", "No SET chosen on this map before: the row starts on No SET (not the default SET)")
    -- Tab cycles all of them in both designs
    for _, design in ipairs({ "S", "R" }) do
        setup(DEF, "default", 0)
        open_cs(design)
        local seen = { sel_key() }
        for _ = 1, 3 do
            tab()
            seen[#seen + 1] = sel_key()
        end
        close_cs()
        check(table.concat(seen, " ") == "keep none set:default set:other", "Design %s: Tab goes through Keep, No SET and the SETs (%s)", design, table.concat(seen, " "))
    end
    R.noSet[MAP] = nil
end

-- 12. THE SWITCH ROWS (7.4 [14.1bl]): every route, every pair of the nine kinds, a SET with files for both ------------------------------------
do
    local KINDS = { { "sonic", "s" }, { "eggman", "eg" }, { "tails", "m" }, { "knuckles", "k" }, { "tikal", "ti" }, { "amy", "a" }, { "gamma", "e" },
                    { "big", "b" }, { "supersonic", "l" } }
    local RING = { sonic = 0, tails = 1, knuckles = 2, amy = 3, big = 4, gamma = 5, supersonic = 6 }
    local ALL = { allnine = {} }
    for _, k in ipairs(KINDS) do ALL.allnine[k[2]] = { title = "All Nine", n = 40 } end
    local runs, bad, lines_bad = 0, {}, {}
    local function client_objects()
        local n = 0
        for _, e in ipairs(M.entities) do if not e.removed and e.cls ~= "gsa1_render" then n = n + 1 end end
        return n
    end
    local function route(from, to, how)
        setup(ALL, "allnine", from[2], 40)
        GSA1.Spawn(from[1])
        frames(2)
        if not (GSA1.Char and GSA1.Char.name == from[1]) then
            bad[#bad + 1] = how .. " " .. from[1] .. ": the character did not come up"
            return
        end
        R.lineSaid = {}
        local o0, t0, text0, info0 = nops(), #takes, SV.text(), CSF.Info()
        local made0, rem0, ce0, c0 = SV.made, SV.removed, client_objects(), #CHATS
        if how == "Spawn" then
            GSA1.Spawn(to[1])
        elseif how == "gsa1_spawn" then
            M.cmds.gsa1_spawn(nil, "gsa1_spawn", { to[1] })
        elseif how == "leave and come back" then
            GSA1.Remove(true)
            frames(1)
            GSA1.Spawn(to[1])
        elseif how == "respawn" then
            GSA1.Respawn("test")
        elseif how == "re-creation" then
            GSA1.Recreate("test")
        elseif how == "Character Select on Keep" then
            open_cs("S")
            if sel_key() ~= "keep" then bad[#bad + 1] = how .. " " .. from[1] .. ": the first entry is " .. tostring(sel_key()) end
            pick_slot(RING[to[1]])
        end
        frames(3)
        runs = runs + 1
        local target = (how == "respawn" or how == "re-creation") and from or to
        local info1 = CSF.Info()
        local why = nil
        if not (GSA1.Char and GSA1.Char.name == target[1]) then why = "the character is " .. tostring(GSA1.Char and GSA1.Char.name)
        elseif nops() ~= o0 then why = "an op reached the server: " .. tostring(SV.ops[#SV.ops].op)
        elseif SV.text() ~= text0 then why = "Set.info changed: " .. SV.text()
        elseif SV.made ~= made0 or SV.removed ~= rem0 or client_objects() ~= ce0 then why = "an object was made or removed"
        elseif info1.name ~= info0.name or info1.letter ~= info0.letter or info1.how ~= info0.how then why = "the client's copy changed"
        else
            for i = t0 + 1, #takes do if takes[i].a ~= "no load" then why = "TakePick answered " .. tostring(takes[i].a) end end
            if #takes == t0 then why = "TakePick was not asked" end
        end
        if why then bad[#bad + 1] = string.format("%s %s -> %s: %s", how, from[1], to[1], why) end
        local want = (target[2] ~= from[2]) and 1 or 0
        local got = #CHATS - c0
        local said = 0
        for i = c0 + 1, #CHATS do if string.find(CHATS[i], "All Nine stays as it is. It has ", 1, true) then said = said + 1 end end
        if said ~= want or got ~= want then lines_bad[#lines_bad + 1] = string.format("%s %s -> %s: %d line(s), want %d", how, from[1], to[1], said, want) end
    end
    for _, from in ipairs(KINDS) do
        for _, to in ipairs(KINDS) do
            route(from, to, "Spawn")
            route(from, to, "gsa1_spawn")
            route(from, to, "leave and come back")
            if RING[to[1]] then route(from, to, "Character Select on Keep") end
        end
        route(from, from, "respawn")
        route(from, from, "re-creation")
    end
    check(runs == 81 * 3 + 9 * 7 + 18 and #bad == 0, "a switch never changes the SET: %d runs (every pair of the nine kinds by GSA1.Spawn, gsa1_spawn, leaving and "
        .. "coming back, Character Select on Keep; each kind's respawn and re-creation): no op reached the server, Set.info byte-identical, no object made or "
        .. "removed, TakePick \"no load\"%s", runs, #bad > 0 and (": " .. table.concat(bad, "; ", 1, math.min(#bad, 6))) or "")
    check(#lines_bad == 0, "the switch's chat line comes once when the new kind has its own file (none for the same file, a respawn or a re-creation)%s",
        #lines_bad > 0 and (": " .. table.concat(lines_bad, "; ", 1, math.min(#lines_bad, 6))) or "")
    -- once: the same switch again says nothing more
    setup(ALL, "allnine", "s", 40)
    GSA1.Spawn("sonic")
    frames(1)
    R.lineSaid = {}
    local c0 = #CHATS
    GSA1.Spawn("knuckles")
    GSA1.Spawn("sonic")
    GSA1.Spawn("knuckles")
    frames(2)
    check(#CHATS - c0 == 1 and string.find(CHATS[#CHATS], "All Nine stays as it is. It has a Knuckles file: choose it on the SET row of Character Select, or Load it on the SET Files page.", 1, true),
        "back and forth Sonic / Knuckles: the line once (%s)", tostring(CHATS[#CHATS]))
    -- the next stage after a switch still plays the kind at the clear's file: a pick after a switch loads the picked kind's file
    open_cs("S")
    while sel_key() ~= "set:allnine" and R.stats.cycles < 100000 do tab() end
    local o0 = nops()
    pick_slot(2)
    frames(2)
    check(nops() == o0 + 1 and SV.ops[#SV.ops].letter == "k", "after a switch a pick of the SET on the row loads Knuckles' own file")
end

-- 12b. a refused file is red before the pick (8.3): the row reads and parses the file the selected entry would load --------------------
-- (the SET files as the client sees them in single player: M.files, the mock's file store; the server's model above still answers the
-- ops. No O.ROWS in this test, so the reader skips and counts every object line: only a file's own shape decides here, and
-- tests/feat_setfile_test.lua tests the reader itself)
do
    local DIR, STATIC = "gsa1/sets/" .. MAP, "data_static/gsa1/sets/" .. MAP
    local function set_text(map, n, bad)
        local t = { "GSA1SET 1", "name Windy Hill", "map " .. map, "records " .. n }
        for i = 1, n do t[#t + 1] = bad == i and "1 0 0 0 x 20 30 0 0 0" or string.format("1 0 0 0 %d 20 30 0 0 0", i * 10) end
        t[#t + 1] = "end"
        return table.concat(t, "\n") .. "\n"
    end
    local good, why0 = CSF.Parse(set_text(MAP, 3))
    local bad, why1, line1 = CSF.Parse(set_text(MAP, 3, 2))
    check(good ~= nil and bad == nil and line1 == 6, "the test's SET texts: one the reader takes, one it refuses at line 6 (%s / %s)", tostring(why0), tostring(why1))
    local function files(k)
        M.files[DIR .. "/windy_hill.s.txt"] = set_text(MAP, 2)
        M.files[DIR .. "/windy_hill.k.txt"] = k
    end
    -- the cursor on Sonic: his own file reads well; on Knuckles: his own file is refused at line 6, in red, before any pick
    setup(FILES)
    R.noSet[MAP] = nil
    files(set_text(MAP, 3, 2))
    GSA1.Spawn("sonic")
    frames(2)
    open_cs("S")
    S.st.slot = 0
    frames(1)
    local r0 = R.reads
    go("set:windy_hill")
    local sonic_words, sonic_red = row_words(), R.row.red
    S.st.slot = 2
    frames(1)
    local knux_words, knux_red = row_words(), R.row.red
    check(sonic_words == "SET: windy_hill: Sonic's own file" and not sonic_red and knux_words == "SET: windy_hill: Knuckles' own file, refused at line 6" and
        knux_red == true and R.reads >= r0 + 2,
        "the row reads the selected file: Sonic's reads well; Knuckles' is refused, in red before the pick (%s / %s)", tostring(sonic_words), tostring(knux_words))
    check(string.find(logtext(), "windy_hill.k.txt is refused (line 6: value 5 is not a plain number): the SET row on Character Select shows it in red", 1, true) ~= nil,
        "the log says which file is refused and why")
    -- on selection only: frames that change neither the entry nor the character read nothing
    local r1 = R.reads
    frames(90)
    check(R.reads == r1, "on selection only: 90 frames with the same entry and character read no file (%d reads)", R.reads - r1)
    -- Tab does not skip a refused file (its words are to be seen), unlike a SET with no file for the character
    tab()
    local away = sel_key()
    go("set:windy_hill")
    check(away ~= "set:windy_hill" and sel_key() == "set:windy_hill" and R.row.red == true, "Tab leaves the refused file and comes back to it (%s)", tostring(away))
    -- its pick: nothing is sent, Set.info stays, TakePick "no load"; Knuckles comes up as chosen; the chat says why, once
    local o0, t0, text0, c0 = nops(), #takes, SV.text(), #CHATS
    pick_slot(2)
    frames(2)
    check(nops() == o0 and SV.text() == text0 and #takes > t0 and takes[#takes].a == "no load" and takes[#takes].w == "refused" and GSA1.Char and GSA1.Char.kind == 3 and
        count_chat("windy_hill.k.txt is refused (line 6: value 5 is not a plain number). No SET: nothing is loaded.") == 1 and #CHATS == c0 + 1,
        "a pick of the refused file: nothing sent, Set.info unchanged, TakePick \"no load\" (refused), Knuckles comes up, the chat says why once (%s)",
        tostring(CHATS[#CHATS]))
    -- the file mended in Notepad: read again (it changed), no longer red, and the pick loads it
    files(set_text(MAP, 4))
    open_cs("S")
    S.st.slot = 2
    frames(1)
    go("set:windy_hill")
    local mended_words, mended_red = row_words(), R.row.red
    o0 = nops()
    pick_slot(2)
    frames(2)
    check(mended_words == "SET: windy_hill: Knuckles' own file" and not mended_red and nops() == o0 + 1 and SV.ops[#SV.ops].op == "load" and
        SV.ops[#SV.ops].letter == "k", "the file mended: read again, not red, and the pick loads windy_hill.k.txt (%s)", tostring(mended_words))
    -- a file whose map line is another map (the server refuses it from Character Select): red, with no line number
    setup(FILES)
    files(set_text("gm_other", 3))
    open_cs("S")
    S.st.slot = 2
    frames(1)
    go("set:windy_hill")
    check(row_words() == "SET: windy_hill: Knuckles' own file, refused" and R.row.red == true and
        string.find(logtext(), "windy_hill.k.txt is refused (it was made for gm_other, not this map)", 1, true) ~= nil,
        "a file made for another map: red, the log says so (%s)", tostring(row_words()))
    close_cs()
    -- a Workshop level's copy (no copy of your own): read from data_static as the server reads it
    setup(FILES)
    M.files[DIR .. "/windy_hill.k.txt"] = nil
    M.files[STATIC .. "/windy_hill.k.txt"] = set_text(MAP, 5, 3)
    open_cs("S")
    S.st.slot = 2
    frames(1)
    go("set:windy_hill")
    check(row_words() == "SET: windy_hill: Knuckles' own file, refused at line 7" and R.row.red == true, "a Workshop level's copy is read too (%s)", tostring(row_words()))
    close_cs()
    M.files[STATIC .. "/windy_hill.k.txt"] = nil
    -- a file over the reader's cap: refused unread
    files(string.rep("#", CSF.MAX_BYTES + 1))
    local r2 = R.reads
    open_cs("S")
    S.st.slot = 2
    frames(1)
    go("set:windy_hill")
    check(row_words() == "SET: windy_hill: Knuckles' own file, refused" and R.row.red == true and R.reads == r2, "a file over 1 MiB: refused unread (%s)", tostring(row_words()))
    close_cs()
    -- any file, whoever plays: the chosen file is the one read; Knuckles' refused file chosen for Big is red, and its pick loads nothing
    R.cv.anyfile:SetString("1")
    files(set_text(MAP, 3, 2))
    setup(FILES)
    open_cs("S")
    S.st.slot = 4
    frames(1)
    go("file:windy_hill.k")
    local any_words, any_red = row_words(), R.row.red
    o0 = nops()
    pick_slot(4)
    frames(2)
    R.cv.anyfile:SetString("0")
    check(any_words == "SET: windy_hill: Knuckles' (K), refused at line 6" and any_red == true and nops() == o0 and takes[#takes].w == "refused" and
        GSA1.Char and GSA1.Char.kind == 7, "any file: Knuckles' refused file chosen for Big is red, and its pick loads nothing (%s)", tostring(any_words))
    -- the SET loaded and unchanged: its pick is a reset, which reads no file (no mark, even with the file on the disk refused now)
    setup(FILES, "windy_hill", "k")
    open_cs("S")
    S.st.slot = 2
    frames(1)
    go("set:windy_hill")
    local reset_red = R.row.red
    o0 = nops()
    pick_slot(2)
    frames(2)
    check(not reset_red and nops() == o0 + 1 and SV.ops[#SV.ops].op == "reset", "the loaded, unchanged file: its pick is a reset (no file read, no mark)")
    -- multiplayer, not the host: this client has not the server's files, so it reads none and nothing is red; the server decides at the pick.
    -- The listen server's host has them: read, red
    setup(FILES)
    local sp = game.SinglePlayer
    game.SinglePlayer = function() return false end
    local r3 = R.reads
    open_cs("S")
    S.st.slot = 2
    frames(1)
    go("set:windy_hill")
    local mp_words, mp_red = row_words(), R.row.red
    o0 = nops()
    pick_slot(2)
    frames(2)
    local mp_sent, mp_reads = nops() == o0 + 1 and SV.ops[#SV.ops].op == "load", R.reads - r3
    M.player.IsListenServerHost = function() return true end
    setup(FILES)
    open_cs("S")
    S.st.slot = 2
    frames(1)
    go("set:windy_hill")
    local host_words, host_red = row_words(), R.row.red
    close_cs()
    M.player.IsListenServerHost = nil
    game.SinglePlayer = sp
    check(mp_words == "SET: windy_hill: Knuckles' own file" and not mp_red and mp_reads == 0 and mp_sent and host_red == true and
        host_words == "SET: windy_hill: Knuckles' own file, refused at line 6",
        "multiplayer: a client without the server's files reads none (%d) and its pick goes to the server; the listen host's row reads it (%s)", mp_reads,
        tostring(host_words))
    M.files[DIR .. "/windy_hill.s.txt"], M.files[DIR .. "/windy_hill.k.txt"] = nil, nil
end

-- 13. the static check: no listener on a character change in the SET files' or the row's files calls FileFor, a load or the pick's load path --
do
    local dir = root .. "/gsa1/feat"
    local names = {}
    for _, n in ipairs(real_list(dir, "*.lua") or {}) do
        if string.find(n, "setfile") or string.find(n, "setrow") then names[#names + 1] = n end
    end
    local FORBID = { "FileFor", "%.Load%s*%(", "%.Reset%s*%(", "%.None%s*%(", "Send%s*%(", "PageLoad", "PageNone", "RunConsoleCommand", "net%.", "do_pick",
                     "take_pick", "pick_row" }
    local found, listeners = {}, 0
    -- the text of a function defined as "local function NAME(" or "function R.NAME(" (to its "end" at column 0)
    local function body_of(src, name)
        local a = string.find(src, "\nlocal function " .. name .. "%(") or string.find(src, "\nfunction " .. name:gsub("%.", "%%.") .. "%(")
        if not a then return nil end
        local b = string.find(src, "\nend\n", a, true)
        return b and string.sub(src, a, b + 4) or nil
    end
    for _, n in ipairs(names) do
        local src = host_read(dir .. "/" .. n) or ""
        for ev, fn in string.gmatch(src, "hook%.Add%(%s*\"(GSA1Character%a+)\"%s*,%s*[^,]+,%s*([^\n]+)") do
            if ev == "GSA1CharacterCreated" or ev == "GSA1CharacterRemoved" then
                listeners = listeners + 1
                local fname = string.match(fn, "Guard%(%s*\"[^\"]*\"%s*,%s*([%w_%.]+)") or string.match(fn, "^([%w_%.]+)")
                local body = fname and fname ~= "function" and body_of(src, fname) or fn
                if not body then found[#found + 1] = n .. ": " .. ev .. "'s listener is not a named function" body = "" end
                -- the listener's own text, and the text of every R.<name> it calls
                local texts = { body }
                for callee in string.gmatch(body, "R%.([%w_]+)%(") do texts[#texts + 1] = body_of(src, "R." .. callee) or "" end
                for _, t in ipairs(texts) do
                    for _, pat in ipairs(FORBID) do
                        if string.find(t, pat) then found[#found + 1] = string.format("%s: %s's listener reaches %s", n, ev, pat) end
                    end
                end
                if not string.find(body, "TakePick", 1, true) then found[#found + 1] = n .. ": " .. ev .. "'s listener does not go through TakePick" end
            end
        end
    end
    check(#names >= 5 and listeners >= 1 and #found == 0, "no GSA1CharacterCreated / GSA1CharacterRemoved listener in %d files (feat/*setfile*.lua, "
        .. "*setrow*.lua) calls SF.FileFor, a load or the pick's load path; the row's one listener only asks TakePick (%d listener(s))%s", #names, listeners,
        #found > 0 and (": " .. table.concat(found, "; ")) or "")
    -- and the load path is reached only with an armed pick: TakePick with no pick, every how, answers "no load" and sends nothing
    local o0 = nops()
    local all = true
    for _, how in ipairs({ "spawned", "switched to", "respawned", "re-created", "created" }) do
        local a, w = real_take({ kind = 3, title = "Knuckles" }, how)
        all = all and a == "no load" and w == "no pick"
    end
    check(all and nops() == o0, "TakePick with no pick, for every how: \"no load\", nothing sent")
end

-- 14. the self-check line; nothing allocated while Character Select is closed; no Lua error ------------------------------------------------
do
    local text = logtext()
    local line = string.match(text, "setrow   (self%-check: row shown on Character Select %b(), first entry \"[^\n]-\"; a pick: [^\n]+)")
    check(line ~= nil and string.find(line, "(design S), first entry \"No SET\"; a pick: ", 1, true) ~= nil,
        "the log has the self-check line, filled at run time: %s", tostring(line))
    local n = 0
    for _ in string.gmatch(text, "self%-check: row shown") do n = n + 1 end
    check(n == 1, "it is written once a session (%d)", n)
    check(string.find(text, "setrow   pick: ", 1, true) ~= nil, "each pick has its log line")
    close_cs()
    R.armed = nil
    local think = M.hooks.Think.gsa1_setrow
    for _ = 1, 2000 do think() end
    collectgarbage("collect")
    collectgarbage("stop")
    local k0 = collectgarbage("count")
    for _ = 1, 2000 do think() end
    local kb = collectgarbage("count") - k0
    collectgarbage("restart")
    check(kb * 1024 / 2000 < 1, "the row's Think hook with Character Select closed: %.3f B a frame (nothing allocated)", kb * 1024 / 2000)
    check(#M.reported == 0, "no Lua error reported (%s)", tostring(M.reported[1]))
end

return done()
