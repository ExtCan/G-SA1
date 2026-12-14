-- feat_photomenu_test.lua - 1.0.0-beta2: photo mode's menu (sadc docs/research/gsa1_100_photo.md 4.11-4.13, 4.15, 4.16 with RY.9, 9, 10 MN1-MN10; gsa1_100_b2.md 4.2 b2-menu, 8.1; the owner's answer 6,
-- rounds plan 14.1bl, and 14.1bm's additions, sadc/build/research/b2/b2-menu/design_14_1bm.md MN11-MN19): feat/sh_photomenu.lua alone (MN1, no engine), then feat/cl_photomenu.lua with photo mode
-- (feat/cl_photo.lua) and its cast (feat/cl_cast.lua) through the autorun against tests/lua_mock.lua and track P's module mock (tests/feat_cast_mock.lua), in Garry's Mod's own LuaJIT.
--   lua_host tests/feat_photomenu_test.lua <tests dir> <addon/lua dir>
-- FAILS on beta 1b2 (<addon/lua dir> = build/release_1.0.0-beta1b2/addon/lua): feat/sh_photomenu.lua does not exist. The real module: tests/feat_photomenu_binding_test.cpp with tests/feat_photomenu_real.lua.
-- C13 (photo mode's own tests with the menu on and off) is tests/feat_photo_test.lua's fourth pass (gsa1_photo_menu 0) and its P11.
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_photomenu_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
IN_SPEED, IN_FORWARD = IN_SPEED or 131072, IN_FORWARD or 8
local band, bor = bit.band, bit.bor
local function near(a, b, e) return math.abs((tonumber(a) or 1e9) - (tonumber(b) or -1e9)) <= (e or 1e-6) end

-- ---- MN1: the model alone (feat/sh_photomenu.lua, no engine: the ConVars are nil without GSA1.ConVar's client side) ----------------------------------------------------------------------------------
do
    GSA1 = { ConVar = function() return nil end }
    local src = host_read(root .. "/gsa1/feat/sh_photomenu.lua")
    check(src ~= nil, "MN1 feat/sh_photomenu.lua is there")
    if not src then return done() end
    local fn, ferr = host_load(src, "sh_photomenu.lua")
    local ok, err = pcall(fn or error, ferr)
    local PM = GSA1.PhotoMenu
    check(ok and PM ~= nil and PM.New ~= nil and PM.AddPage ~= nil, "MN1 the model loads alone (%s)", tostring(err))
    if not (ok and PM) then return done() end
    -- pages, in order; the same id again replaces it; a page that is off is not listed; a page from another file
    PM.AddPage(30, "b", "Page B", function() return { { id = "b1", label = "B one" } } end)
    PM.AddPage(20, "a", "Page A", function() return { { id = "a1", label = "A one" }, { id = "a2", label = "A two" } } end)
    PM.AddPage(25, "off", "Off page", function() return nil, "its feature is off" end)
    PM.AddRootLine(10, "first", function() return { label = "First", act = function(Mm) Mm.didFirst = (Mm.didFirst or 0) + 1 end } end)
    PM.AddRootLine(1000, "last", function() return { label = "Last", close = true, act = function() end } end)
    PM.AddPage(30, "b", "Page B again", function() return { { id = "b1", label = "B one" }, { id = "b2", label = "B two", why = "greyed for a reason" } } end)
    PM.AddSubPage("sub", "A sub page", function() return { { id = "s1", label = "Sub one" } } end)
    local M1 = PM.New()
    local ctx = { now = 0, who = { { key = "you", name = "Sonic" }, { key = "f1", name = "Tails" }, { key = "s2", name = "Knuckles" } } }
    PM.OpenModel(M1, 0, "test")
    local lines = PM.Refresh(M1, ctx)
    local labels = {}
    for i, l in ipairs(lines) do labels[i] = l.label end
    check(table.concat(labels, "|") == "First|Page A|Page B again|Last", "MN1 the root: its lines and the pages in order, one replaced, the one that is off not listed, no sub page (%s)", table.concat(labels, "|"))
    -- moving and wrapping
    PM.Move(M1, -1)
    check(PM.Top(M1).cursor == 4, "MN1 up from the first line wraps to the last (%d)", PM.Top(M1).cursor)
    PM.Move(M1, 1)
    check(PM.Top(M1).cursor == 1, "MN1 down from the last wraps to the first (%d)", PM.Top(M1).cursor)
    check(PM.Choose(M1, ctx, "test") == "act" and M1.didFirst == 1, "MN1 A on a line: its action")
    PM.Move(M1, 1)
    check(PM.Choose(M1, ctx) == "page" and #M1.stack == 2 and M1.title == "Page A" and #M1.lines == 2, "MN1 A on a page's line: the page (%s, %d lines)", tostring(M1.title), #M1.lines)
    check(PM.Back(M1, 0) == "back" and #M1.stack == 1 and M1.open, "MN1 B: back one page")
    PM.Refresh(M1, ctx)
    PM.Move(M1, 1)
    PM.Choose(M1, ctx)
    PM.Move(M1, 1)
    local r, why = PM.Choose(M1, ctx)
    check(r == nil and why == "greyed for a reason", "MN1 a greyed line does nothing and says why (%s)", tostring(why))
    PM.Back(M1, 0)
    PM.Refresh(M1, ctx)
    check(PM.Back(M1, 1) == "closed" and not M1.open, "MN1 B at the top closes the menu")
    PM.OpenModel(M1, 2, "again")
    PM.Refresh(M1, ctx)
    check(PM.Top(M1).cursor == 3, "MN1 opened again: the root's cursor where it was (%d)", PM.Top(M1).cursor)
    -- the repeats: once at the press, again after 0.35 s, then every 0.1 s
    local rr, fired = {}, 0
    for f = 0, 60 do fired = fired + PM.Repeat(rr, true, f / 60) end
    check(fired == 1 + 1 + 6, "MN1 a held direction over 1 s: 1 + 1 (0.35 s) + 6 (every 0.1 s) moves (%d)", fired)
    check(PM.Repeat(rr, false, 2) == 0 and PM.Repeat(rr, true, 2.01) == 1, "MN1 let go and pressed again: once at once")
    -- X twice within 2 s
    local M2 = PM.New()
    PM.AddPage(40, "x", "X page", function() return { { id = "x1", label = "Removable", second = function(Mm) Mm.removed = true end } } end)
    PM.OpenModel(M2, 0)
    PM.Refresh(M2, ctx)
    for _ = 1, 3 do PM.Move(M2, 1) end
    check(PM.Current(M2).id == "x", "MN1 the new page is listed in its order (%s)", tostring(PM.Current(M2).id))
    PM.Choose(M2, ctx)
    check(PM.Second(M2, ctx, 10) == "armed" and not M2.removed, "MN1 X once: armed, nothing removed")
    check(PM.Second(M2, ctx, 13) == "armed" and not M2.removed, "MN1 X again after 3 s: armed again, nothing removed")
    check(PM.Second(M2, ctx, 14) == "done" and M2.removed, "MN1 X twice within 2 s: removed")
    -- LB / RB: the chosen character on any page; gone: you again
    local M3 = PM.New()
    check(PM.Chosen(M3, ctx.who).key == "you", "MN1 at the start the chosen one is you")
    PM.ChooseCharacter(M3, ctx.who, 1)
    check(M3.chosen == "f1", "MN1 RB: the next one (%s)", tostring(M3.chosen))
    PM.ChooseCharacter(M3, ctx.who, -1)
    PM.ChooseCharacter(M3, ctx.who, -1)
    check(M3.chosen == "s2", "MN1 LB from you wraps to the last (%s)", tostring(M3.chosen))
    PM.Chosen(M3, { { key = "you", name = "Sonic" } })
    check(M3.chosen == "you", "MN1 the chosen one gone: you again")
    -- Advance one frame's plan (4.12)
    local S = { shown = 0.37 }
    local seq = {}
    for _ = 1, 5 do
        local p = PM.StepPlan(S, 60, true)
        seq[#seq + 1] = (p.run and "run" or "show") .. string.format("%.1f", p.alpha)
        S.shown = p.alpha
    end
    check(table.concat(seq, " ") == "show1.0 run0.5 show1.0 run0.5 show1.0", "MN5 (model) at 60 the first press after a freeze shows the game's picture, then a pair at 0.5, then the game's (%s)", table.concat(seq, " "))
    S.shown, seq = 1, {}
    for _ = 1, 3 do
        local p = PM.StepPlan(S, 30, true)
        seq[#seq + 1] = (p.run and "run" or "show") .. string.format("%.1f", p.alpha)
        S.shown = p.alpha
    end
    check(table.concat(seq, " ") == "run1.0 run1.0 run1.0", "MN5 (model) at 30 a pair and the game's picture every press (%s)", table.concat(seq, " "))
    local p0 = PM.StepPlan({ shown = 0.3 }, 60, false)
    check(p0.run and p0.alpha == 1, "MN5 (model) with no interpolation: always 1/30 s")
    check(PM.StepWord(60, true) == "1/60 s" and PM.StepWord(30, true) == "1/30 s" and PM.StepWord(60, false) == "1/30 s", "MN5 (model) the line's value")
    local M4 = PM.New()
    PM.StepDone(M4, { run = true, alpha = 0.5 })
    PM.StepDone(M4, { run = false, alpha = 1 })
    check(M4.steps == 2 and near(M4.stepped, 1 / 30) and M4.shown == 1, "MN5 (model) two presses: 2 steps, one pair of game time (%.4f)", M4.stepped or -1)
    -- the look's numbers
    local lo, hi = 9, -9
    for i = 0, 300 do
        local s = PM.Pulse(i * 0.0025)
        lo, hi = math.min(lo, s), math.max(hi, s)
    end
    check(near(lo, 0.77, 0.005) and near(hi, 1.23, 0.005) and near(PM.Pulse(0), PM.Pulse(0.75), 1e-9), "MN1 the pulse: %.3f .. %.3f, one beat in 0.75 s (select's curve)", lo, hi)
    local r0, g0, b0, a0 = PM.BandAt(0)
    local r2, g2, b2 = PM.BandAt(200)
    local _, _, _, a3 = PM.BandAt(214)
    local _, _, _, a5 = PM.BandAt(500)
    check(r0 == 32 and g0 == 122 and b0 == 1 and a0 == 1 and r2 == 189 and g2 == 246 and b2 == 4 and a3 == 1 and a5 == 0, "MN1 the band: green 207A01 at the left edge, BDF604 at game x 200, solid to 214, gone at 500")
    local parts = PM.StatusParts({ frozen_s = 72.5, in_shot = 4, chosen = "Tails", driving = nil })
    check(parts[1][1] == "FROZEN 1:12" and parts[2][1] == "4 IN THE SHOT" and parts[3][1] == "CHOSEN: TAILS" and parts[4][2] == false, "MN1 the status line, the parts that do not apply greyed (%s %s %s)",
        parts[1][1], parts[2][1], parts[3][1])
    -- ten lines at a time: the window follows the cursor
    local M5 = PM.New()
    PM.AddPage(50, "long", "Long", function() local t = {} for i = 1, 25 do t[i] = { id = "l" .. i, label = "Line " .. i, live = true } end return t end)
    PM.OpenModel(M5, 0)
    PM.Refresh(M5, ctx)
    for _ = 1, 4 do PM.Move(M5, 1) end
    PM.Choose(M5, ctx)
    for _ = 1, 14 do PM.Move(M5, 1) end
    check(PM.Top(M5).cursor == 15 and PM.Top(M5).top == 6, "MN1 a long page: line 15 shown in the window 6-15 (%d, %d)", PM.Top(M5).cursor, PM.Top(M5).top)
    PM.PageMove(M5, 1)
    check(PM.Top(M5).cursor == 25 and PM.Top(M5).top == 16, "MN1 a page down (LT / RT, Page Down) (%d, %d)", PM.Top(M5).cursor, PM.Top(M5).top)
    PM.Home(M5, false)
    check(PM.Top(M5).cursor == 1 and PM.Top(M5).top == 1, "MN1 Home")
    check(PM.FIXED["Page A"] and PM.FIXED["Choose"] and not PM.FIXED["Line 7"], "MN9 (model) the fixed words are known; a live line's label is not one")
end

-- ---- the client: the autorun with photo mode, its cast and the menu (feat_cast_test.lua's harness) ----------------------------------------------------------------------------------------------------------
local KEYS, BINDS, cursor = {}, {}, false
input = {
    IsButtonDown = function(c) return KEYS[c] == true end, IsKeyDown = function(c) return KEYS[c] == true end, IsMouseDown = function(c) return KEYS[c] == true end,
    LookupBinding = function(b) return BINDS[b] end, GetKeyCode = function(n) return tonumber(n) end, GetKeyName = function(c) return "key" .. tostring(c) end,
    LookupKeyBinding = function(c) for b, k in pairs(BINDS) do if tonumber(k) == c then return b end end end,
}
for i = 0, 9 do BINDS["slot" .. i] = tostring(i == 0 and 1 or i + 1) end
BINDS["+reload"] = "28"                     -- (the owner's: bind "r" "+reload"; KEY_R = 28)
vgui.CursorVisible = function() return cursor end
gui.IsConsoleVisible = function() return false end
gui.EnableScreenClicker = function(on) cursor = on and true or false end
local MOUSE = { x = 0, y = 0 }
gui.MousePos = function() return MOUSE.x, MOUSE.y end
-- a stand-in panel for the menu's mouse panel and the Q menu's controls
local PANELS = {}
local function standin(cls)
    local t = { cls = cls, calls = {} }
    PANELS[#PANELS + 1] = t
    return setmetatable(t, { __index = function(self, k)
        return function(_, ...)
            rawget(self, "calls")[#rawget(self, "calls") + 1] = { k, ... }
            if k == "IsValid" then return true end
            if k == "CursorPos" then return MOUSE.x, MOUSE.y end
            return nil
        end
    end })
end
vgui.Create = function(cls) return standin(cls) end
M.player.IsTyping = function() return false end
surface.SetFont = surface.SetFont or function() end
surface.GetTextSize = surface.GetTextSize or function(s) return 15 * #s, 32 end
surface.DrawOutlinedRect = surface.DrawOutlinedRect or function() end
surface.CreateFont = surface.CreateFont or function() end
local DRAWN = { rects = {}, texts = {}, polys = 0 }
surface.DrawRect = function(x, y, w, h) DRAWN.rects[#DRAWN.rects + 1] = { x, y, w, h } end
surface.DrawPoly = function() DRAWN.polys = DRAWN.polys + 1 end
draw.SimpleText = function(t, font, x, y) DRAWN.texts[#DRAWN.texts + 1] = { t = t, font = font, x = x, y = y } end
draw.SimpleTextOutlined = function(t, font, x, y) DRAWN.texts[#DRAWN.texts + 1] = { t = t, font = font, x = x, y = y } end
draw.RoundedBox = function() end
local CMDS = {}
local rcc0 = RunConsoleCommand
RunConsoleCommand = function(name, ...)
    CMDS[#CMDS + 1] = name
    return rcc0(name, ...)
end

-- the module: followers (feat_photo_test.lua's model), the cast's calls (track P's mock)
local BATCHES = { { 0, 0, 0x20, 1, 0, 3, 0, 500, 1 }, { 0, 1, 0x20, 1, 0, 3, 0, 300, 1 }, { 0, 2, 0x860, 1, 0, 3, 0, 4, 1 } }
local G = M.module({ features = { follower = 2, board = 1, emote = 3, preview = 2, render = 1, interact = 1, super = 2 }, host_camera = true, batches = function() return BATCHES end })
local CM = host_load(host_read(tests .. "/feat_cast_mock.lua"), "feat_cast_mock.lua")()
CM.install(M, G, { others = true })
-- the module's silent switch with its counts (bind_cast.cpp: SetSilent -> true, dropped, kept): a silent character's one-shot sound events are counted as held
local SILENT, DROPPED = {}, {}
G.SetSilent = function(id, on)
    if type(on) ~= "boolean" then error("bad argument #2 to 'SetSilent' (boolean expected)") end
    CM.calls.SetSilent = (CM.calls.SetSilent or 0) + 1
    SILENT[id] = on or nil
    return true, DROPPED[id] or 0, 0
end
local poll0 = G.PollEvents
G.PollEvents = function(out)
    local r = poll0(out)
    for i = 1, r.count or #r do
        local e = r[i]
        if e and e.type == 1 and SILENT[e.character] then DROPPED[e.character] = (DROPPED[e.character] or 0) + 1 end
    end
    return r
end
local FM = { chars = {}, order = {}, ticks = 0 }
function G.FollowerKinds(out) out = out or {} for _, k in ipairs({ 0, 2, 3, 5, 6, 7 }) do out[k] = true end return out end
local create0, destroy0 = G.Create, G.Destroy
function G.FollowerCreate(kind, pos, yaw, leader, opts)
    local id = create0(kind, pos, yaw, nil, nil)
    FM.chars[id] = { id = id, kind = kind, opts = opts }
    FM.order[#FM.order + 1] = id
    return id
end
function G.Destroy(id)
    if FM.chars[id] then
        FM.chars[id] = nil
        for i, v in ipairs(FM.order) do if v == id then table.remove(FM.order, i) break end end
    end
    return destroy0(id)
end
for _, n in ipairs({ "FollowerLeader", "FollowerFeed", "FollowerHostFlags", "FollowerHold", "FollowerRespawn", "FollowerStand", "FollowerSpeed" }) do G[n] = function() return true end end
function G.FollowerDraw() return true end
function G.FollowerInfo(id, out) out = out or {} out.leader, out.mode, out.held = nil, 0, false return out end
function G.FollowerThreads(n) return n == 0 and 3 or n end
function G.FollowersStats(out) out = out or {} out.followers, out.workers, out.ms_tick, out.ms_render, out.ms_join, out.frames = #FM.order, 3, 1, 1, 0.1, 60 return out end
G.FOLLOWER = { MAX = 112, MAX_CHARACTERS = 128, OBJECTS_NONE = 0, OBJECTS_OWN = 1, DRAW_FULL = 1, DRAW_FAR = 2, DRAW_NONE = 3, RATE_MIN = 5, RATE_MAX = 30, RATE_DEFAULT = 15, POOL_MAX = 16, LIB_PARALLEL = false,
               SPEED_MAX = 8, SKIN = true, MODE = { PLACE = 0, RESPAWN = 2, NORMAL = 4, TAKEOVER = 5, PARKED = 6 } }
function G.FollowersTick(dt, yaw, co, ct, out)
    FM.ticks = FM.ticks + 1
    local n = 0
    for _, id in ipairs(FM.order) do
        n = n + 1
        local r = out[n] or {}
        out[n] = r
        local c = M.mchars[id]
        r.id, r.pairs, r.ok, r.rendered, r.restructured, r.x, r.y, r.z, r.yaw, r.interpolated, r.alpha, r.tris = id, 0, true, true, false, c.pos.x, c.pos.y, c.pos.z, 0, true, 0.5, 800
    end
    out.count, out.workers, out.ms, out.ms_join = n, 3, 1, 0.1
    return out
end
G.SUPER = { CREATE_SKIN = 0x10, COPT_SKIN_ANIM = 9, SKIN_ANIM_FLY = 1, SKIN_ANIM_WALK = 2, SKIN_ANIM_GLOW = 4, SKIN_ANIM_TRAIL = 8, ORDER_SUPER = 1, ORDER_NORMAL = 2 }
function G.SetCharOption() return true end
function G.SetVoiceless() return true end
function G.SetGameOption() return true end
function G.StateEx(id, out) out = out or {} out.rings, out.lives, out.mode, out.hurt_steps, out.held, out.held_object = 0, 4, 2, -1, 0, 0 return out end
function G.Damage() return true end
G.LOOK_OFF, G.LOOK_POINT, G.LOOK_CAMERA, G.LOOK_ANGLES = 0, 1, 3, 2
-- every Tick and Render, per id
local TICKS, RENDERS = {}, {}
local tick0, render0 = G.Tick, G.Render
G.Tick = function(id, sx, sy, yaw, buttons, dt, ...)
    TICKS[id] = TICKS[id] or {}
    local t = TICKS[id]
    t[#t + 1] = { sx = sx, sy = sy, yaw = yaw, buttons = buttons, dt = dt }
    return tick0(id, sx, sy, yaw, buttons, dt, ...)
end
G.Render = function(id, alpha)
    RENDERS[id] = RENDERS[id] or {}
    local t = RENDERS[id]
    t[#t + 1] = alpha
    return render0(id, alpha)
end
local function nticks(id) return TICKS[id] and #TICKS[id] or 0 end
local function last_tick(id) return TICKS[id] and TICKS[id][#TICKS[id]] end
local function nrenders(id) return RENDERS[id] and #RENDERS[id] or 0 end
local function last_render(id) return RENDERS[id] and RENDERS[id][#RENDERS[id]] end

GSA1 = nil
M.included = {}
local ok_load, err_load = pcall(M.load, "autorun/gsa1_autorun.lua")
check(ok_load and GSA1 ~= nil, "the addon loads (%s)", tostring(err_load))
if not (ok_load and GSA1) then return done() end
GSA1.LoadModule()
GSA1.World.state, GSA1.World.info = "applied", { min_z = -10000 }
GSA1.worldMap, GSA1.worldInfo = game.GetMap(), { min_z = -10000 }
GSA1.cv.prewarm:SetString("0")
local PM, P, Ca = GSA1.PhotoMenu, GSA1.Photo, GSA1.Cast
local loaded = {}
for _, n in ipairs(GSA1.FeatureFiles or {}) do loaded[n] = true end
check(loaded["sh_photomenu.lua"] and loaded["cl_photomenu.lua"] and #(GSA1.FeatureFileErrors or {}) == 0, "feat/sh_photomenu.lua and cl_photomenu.lua load, no feature file fails (%s)",
    table.concat(GSA1.FeatureFileErrors or {}, "; "))
check(PM and PM.Open and PM.Advance and PM.Think and GSA1.PhotoMenuOpen and GSA1.PhotoMenuEscape and GSA1.PhotoMenuTakesReload and GSA1.PhotoMenuCursor, "GSA1.PhotoMenu and its seams for photo mode exist")
if not (PM and PM.Open and P and Ca) then return done() end
local MM = PM.M
-- the log, read back (the self-check lines), and every console line (MN9's spy)
local LOG, OUT = {}, {}
local log0 = GSA1.Log
GSA1.Log = function(kind, fmt, ...)
    local okf, s = pcall(string.format, fmt, ...)
    LOG[#LOG + 1] = tostring(kind) .. ": " .. (okf and s or tostring(fmt))
    return log0(kind, fmt, ...)
end
local function log_has(pat)
    for _, l in ipairs(LOG) do if string.find(l, pat, 1, true) then return l end end
    return nil
end
local print0, msg0, msgc0 = print, Msg, MsgC
print = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end OUT[#OUT + 1] = table.concat(t, " ") return print0(...) end
Msg = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end OUT[#OUT + 1] = table.concat(t, " ") if msg0 then return msg0(...) end end
MsgC = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end OUT[#OUT + 1] = table.concat(t, " ") if msgc0 then return msgc0(...) end end

-- the frame and the user command (feat_photo_test.lua's)
local cmdv = { buttons = 0, side = 0, forward = 0, mx = 0, my = 0 }
local CMD = {}
CMD.__index = CMD
function CMD:GetSideMove() return cmdv.side end
function CMD:GetForwardMove() return cmdv.forward end
function CMD:KeyDown(k) return band(cmdv.buttons, k) ~= 0 end
function CMD:ClearMovement() cmdv.side, cmdv.forward = 0, 0 end
function CMD:ClearButtons() cmdv.buttons = 0 end
function CMD:GetButtons() return cmdv.buttons end
function CMD:SetButtons(b) cmdv.buttons = b end
function CMD:GetViewAngles() return Angle(M.pitch, M.yaw, 0) end
function CMD:SetViewAngles(a) M.pitch, M.yaw = a.p, a.y end
function CMD:GetMouseX() return cmdv.mx end
function CMD:GetMouseY() return cmdv.my end
function CMD:SetMouseX(v) cmdv.mx = v end
function CMD:SetMouseY(v) cmdv.my = v end
local cmdo = setmetatable({}, CMD)
local held = { buttons = 0, side = 0, forward = 0 }
local RAW = 0
GSA1.PadUpdate = function() GSA1.pad = { connected = true, active = RAW ~= 0, sx = 0, sy = 0, buttons = 0, raw = RAW, yaw = 0, pitch = 0, reset = false, rx = 0, ry = 0, cx = 0, cy = 0 } end
local function hook_frame(dt)
    dt = dt or 1 / 60
    M.dt = dt
    M.T = M.T + dt
    M.frameNo = M.frameNo + 1
    cmdv.buttons, cmdv.side, cmdv.forward = held.buttons, held.side, held.forward
    M.run_hook("Think")
    M.run_hook("CreateMove", cmdo)
    local view = M.run_hook("CalcView", M.player, M.player:EyePos(), Angle(M.pitch, M.yaw, 0), M.fov, 3, 30000)
    M.lastView = view
    M.run_hook("DrawOverlay")
    M.run_hook("PostRender")
end
local function frames(n, dt) for _ = 1, n do hook_frame(dt) end end
local function bind(b, pressed, code) return M.run_hook("PlayerBindPress", M.player, b, pressed ~= false, code) end
local function pad(bits, n)
    RAW = bits
    frames(n or 1)
    RAW = 0
    frames(1)
end
local function key(code, n)
    KEYS[code] = true
    frames(n or 1)
    KEYS[code] = nil
    frames(1)
end
local function photo(on)
    if (P.state ~= "off") ~= on then
        RunConsoleCommand("gsa1_photo")
        frames(on and 2 or 5)
    end
end
GSA1.Spawn("sonic")
local C = GSA1.Char
check(C ~= nil, "Sonic spawned")
if not C then return done() end
local Fo = GSA1.Followers
RunConsoleCommand("gsa1_follower_spawn", "tails")
local F1 = Fo.list[1]
check(F1 ~= nil, "a follower (Tails)")
frames(20)

-- ---- the settings and their controls (photo 9, "The photo menu", and 4.16's three) ---------------------------------------------------------------------------------------------------------------------------------
do
    local WANT = { gsa1_photo_menu = { "1", 0, 1 }, gsa1_photo_menu_pad = { "32768", 0, 262143 }, gsa1_photo_menu_reload = { "1", 0, 1 }, gsa1_photo_menu_key = { "0", 0, 200 },
                   gsa1_photo_menu_size = { "1", 0.6, 1.6 }, gsa1_photo_step = { "60", 30, 60 }, gsa1_photo_step_repeat = { "10", 1, 30 }, gsa1_photo_step_sounds = { "0", 0, 1 },
                   gsa1_photo_touch = { "0", 0, 1 }, gsa1_photo_timer = { "3", 3, 10 }, gsa1_photo_guides = { "0", 0, 2 }, gsa1_photo_guides_closed = { "0", 0, 1 } }
    local bad = {}
    for name, w in pairs(WANT) do
        local c = M.convars[name]
        if not (c and c.client and c.save and c.v == w[1] and c.lo == w[2] and c.hi == w[3] and GSA1.CONVARS[name]) then bad[#bad + 1] = name end
    end
    table.sort(bad)
    check(#bad == 0, "the twelve settings, client, saved, with photo 9's defaults and bounds%s", #bad > 0 and (": wrong " .. table.concat(bad, " ")) or "")
    -- the Photo mode page builds the menu's section through its hook (GSA1PhotoPageExtra): every one of the twelve has its control
    local page
    for _, p in ipairs(GSA1.MenuPages) do if p.id == "photo" then page = p end end
    local calls = {}
    local any = setmetatable({}, { __index = function(t) return function() return t end end, __call = function(t) return t end })
    local PN = setmetatable({}, { __index = function(_, k) return function(_, ...) calls[#calls + 1] = { k, ... } return any end end })
    local vc = vgui.Create
    vgui.Create = function() return any end
    local okp, errp = pcall(page and page.builder or error, PN)
    vgui.Create = vc
    check(okp, "the Photo mode page builds with the menu's section (%s)", tostring(errp))
    local has = {}
    for _, c in ipairs(calls) do for i = 2, #c do if type(c[i]) == "string" then has[c[i]] = has[c[i]] or c[1] end end end
    local missing = {}
    for name in pairs(WANT) do if not has[name] then missing[#missing + 1] = name end end
    table.sort(missing)
    check(#missing == 0, "every setting of the menu has its control on Q menu > Options > G-SA1 > Photo mode%s", #missing > 0 and (": missing " .. table.concat(missing, " ")) or "")
    check(has["gsa1_photo_menu"] == "CheckBox" and has["gsa1_photo_menu_size"] == "NumSlider" and has["gsa1_photo_menu_pad"] == "ComboBox" and has["gsa1_photo_timer"] == "ComboBox"
        and has["gsa1_photo_menu_key"] == "Button", "the kinds of control: check boxes, sliders, combos with their ConVar, the key's binder and its No key button")
    -- the text elements (4.11.2): four, on the Text page with the others, each the owner's font, then a family Windows has, then the engine's
    local T = GSA1.Text
    local okE = T and T.ELEMENTS
    local inorder = {}
    for _, n in ipairs(T and T.ELEMENT_ORDER or {}) do inorder[n] = true end
    for _, n in ipairs({ "photo_menu_title", "photo_menu_line", "photo_menu_value", "photo_menu_hint" }) do
        local e = okE and T.ELEMENTS[n]
        if not (e and T.FONTS[e.font] and T.FONTS[e.font].file and e.system and T.FONTS[e.system] and T.FONTS[e.system].system and e.fallback and inorder[n]) then okE = false end
    end
    check(okE, "the four text elements: rodin / gill / bauhaus first, then Arial Black or Impact, then DermaLarge; listed on the Text page")
end

-- ---- MN2: the keys ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    check(bind("+reload", true, 28) == nil and not MM.open, "MN2 outside photo mode the reload bind passes through (Sandbox's)")
    photo(true)
    check(P.state == "on", "photo mode on")
    local fov0 = P.cam.fov
    check(bind("+reload", true, 28) == true and MM.open and cursor, "MN2 in photo mode the +reload bind by its name opens the menu and is swallowed; the cursor shows")
    frames(2)
    check(PM.lastHow == "+reload key", "MN2 opened by the reload key (%s)", tostring(PM.lastHow))
    check(bind("+reload", true, 28) == true and not MM.open and not cursor, "MN2 the reload bind again closes it; the cursor goes")
    frames(1)
    check(log_has("photo menu: self-check: opened by +reload key; the bind came with the cursor shown: yes") ~= nil, "MN2 the self-check line: %s", tostring(log_has("self-check: opened by")))
    -- R in the user command no longer resets in photo mode (cmd_body asks GSA1.PhotoMenuTakesReload)
    P.cam.fov, P.cam.ang.r = 40, 7
    held.buttons = IN_RELOAD
    frames(2)
    held.buttons = 0
    frames(2)
    check(P.cam.fov == 40 and P.cam.ang.r == 7, "MN2 R in photo mode does not reset the zoom and tilt any more (%.1f, %.1f)", P.cam.fov, P.cam.ang.r)
    P.cam.fov, P.cam.ang.r = fov0, 0
    -- a rebound reload: by its name, so the menu follows the bind
    BINDS["+reload"] = "16"
    check(bind("+reload", true, 16) == true and MM.open, "MN2 +reload bound to another key: the menu answers the bind there")
    frames(2)
    bind("+reload", true, 16)
    frames(2)
    check(not MM.open, "MN2 ... and closes it there")
    BINDS["+reload"] = "28"
    -- the controller's button, read raw
    pad(0x8000)
    check(MM.open and PM.lastHow == "pad Y", "MN2 the controller's Y (raw 0x8000) opens it (%s)", tostring(PM.lastHow))
    pad(0x8000)
    check(not MM.open, "MN2 Y again closes it")
    -- the menu's own key
    RunConsoleCommand("gsa1_photo_menu_key", "30")
    key(30)
    check(MM.open and PM.lastHow == "own key", "MN2 gsa1_photo_menu_key opens it (%s)", tostring(PM.lastHow))
    key(30)
    check(not MM.open, "MN2 the own key closes it")
    RunConsoleCommand("gsa1_photo_menu_key", "21")
    check(PM.cv.key:GetInt() == 30 and PM.keyNote and string.find(PM.keyNote, "photo mode key", 1, true), "MN2 the photo mode key refused as the menu's key (%s)", tostring(PM.keyNote))
    RunConsoleCommand("gsa1_photo_menu_key", "28")
    check(PM.cv.key:GetInt() == 30, "MN2 the reload key refused as the menu's own key (it opens the menu already)")
    RunConsoleCommand("gsa1_photo_menu_key", "0")
    RunConsoleCommand("gsa1_photo_pad", "32")
    RunConsoleCommand("gsa1_photo_menu_pad", "32")
    check(PM.cv.pad:GetInt() == 32768, "MN2 the photo mode button refused as the menu's button (%d)", PM.cv.pad:GetInt())
    RunConsoleCommand("gsa1_photo_menu_pad", "4096")
    check(PM.cv.pad:GetInt() == 32768, "MN2 the menu's own A refused as its button")
    RunConsoleCommand("gsa1_photo_pad", "0")
    -- the reload key off for the menu: R passes through and resets again
    RunConsoleCommand("gsa1_photo_menu_reload", "0")
    check(bind("+reload", true, 28) == nil and not MM.open, "MN2 gsa1_photo_menu_reload 0: the bind is not the menu's")
    RunConsoleCommand("gsa1_photo_menu_reload", "1")
    -- followers alone (no character of yours): no menu, the bind passes through
    photo(false)
    local C0 = GSA1.Char
    GSA1.Char = nil
    check(bind("+reload", true, 28) == nil, "MN2 with no character of yours the bind passes through")
    GSA1.Char = C0
    -- the fallback: the menu's cursor shows and no bind comes, the key itself is read (K11)
    photo(true)
    pad(0x8000)
    check(MM.open, "the menu open again")
    PM.selfcheck.open = nil
    key(28)
    check(not MM.open and PM.stats.fallback >= 1, "MN2 with the cursor shown and no bind the reload key closes it all the same (read as a key; %d)", PM.stats.fallback)
    check(log_has("the bind came with the cursor shown: no, fallback used") ~= nil, "MN2 the self-check line says the fallback was used")
    photo(false)
end

-- ---- MN3: Escape and Start; MN4: K with the menu's cursor; MN8: the binds while it is open ---------------------------------------------------------------------------------------------------------------------------
do
    photo(true)
    pad(0x8000)
    check(MM.open and cursor, "the menu open, its cursor shown")
    local r = M.run_hook("OnPauseMenuShow")
    frames(2)
    check(r == false and not MM.open and P.state == "on", "MN3 Escape with the menu open closes only the menu (%s, %s)", tostring(r), P.state)
    frames(30)
    r = M.run_hook("OnPauseMenuShow")
    frames(3)
    check(r == false and P.state ~= "on", "MN3 a second Escape leaves photo mode (%s)", P.state)
    frames(5)
    photo(true)
    pad(0x8000)
    RAW = 0x0010
    frames(1)
    r = M.run_hook("OnPauseMenuShow")
    RAW = 0
    frames(2)
    check(not MM.open and P.state == "on", "MN3 Start closes the menu, and the Escape Start makes then closes nothing more (%s)", P.state)
    frames(30)
    pad(0x8000)
    check(MM.open and cursor, "the menu open again")
    -- MN8: the binds of the keys the menu reads are swallowed while it is open; the number keys pass on to photo mode's cast
    check(bind("undo", true, 88) == true and bind("+forward", true, 33) == true and bind("+jump", true, 65) == true, "MN8 the arrows' undo, W and Space never reach Sandbox while the menu is open")
    check(bind("invnext", true, 113) == true, "MN8 the wheel moves in the menu")
    pad(0x8000)
    check(bind("undo", true, 88) == nil, "MN8 closed: the undo bind passes through")
    pad(0x8000)
    -- MN4: K leaves photo mode with the menu's cursor showing
    key(21)
    frames(5)
    check(P.state == "off" and not MM.open and not cursor, "MN4 K leaves photo mode with the menu open; the menu and its cursor go (%s)", P.state)
end

-- ---- MN5: Advance one frame -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
do
    photo(true)
    pad(0x8000)
    PM.Home(MM, false)
    PM.Refresh(MM, PM.Ctx(SysTime()))
    local l = PM.Current(MM)
    check(l and l.id == "advance", "MN5 Advance one frame is the menu's first line (%s)", tostring(l and l.id))
    MM.shown = 0.4
    local t0, r0, f0 = nticks(C.id), nrenders(C.id), FM.ticks
    local s0 = CM.calls.SetSilent or 0
    pad(0x1000)
    check(nticks(C.id) == t0 and last_render(C.id) == 1 and FM.ticks == f0, "MN5 the first press after a freeze: the game's last picture (alpha %s), nothing runs", tostring(last_render(C.id)))
    pad(0x1000)
    local tk = last_tick(C.id)
    check(nticks(C.id) == t0 + 1 and tk and near(tk.dt, 1 / 30) and tk.sx == 0 and tk.sy == 0 and tk.buttons == 0, "MN5 the second press: one tick of 1/30 s with a still pad (%s)", tk and tostring(tk.dt) or "none")
    check(last_render(C.id) == 0.5, "MN5 ... and the picture halfway to it (alpha %s)", tostring(last_render(C.id)))
    check(FM.ticks == f0 + 1, "MN5 the followers ran their leader's new pair once (%d)", FM.ticks - f0)
    check((CM.calls.SetSilent or 0) >= s0 + 2, "MN5 the silent switch around the stepped worlds (%d calls)", (CM.calls.SetSilent or 0) - s0)
    frames(3)
    check(next(PM.silentIds) == nil and SILENT[C.id] == nil, "MN5 ... and off again a frame later")
    check(near(P.stepped, 1 / 30), "MN5 P.ShiftClocks takes the stepped pair off (photo mode's P.stepped %.4f)", P.stepped or -1)
    check(log_has("photo menu: self-check: advance one frame: 2 characters, 1 pair, alpha 0.50, 1 one-shot sounds held (the module's count)") ~= nil, "MN5 the self-check line: %s", tostring(log_has("advance one frame:")))
    pad(0x1000)
    check(nticks(C.id) == t0 + 1 and last_render(C.id) == 1, "MN5 the third press: the game's own picture, nothing runs")
    RunConsoleCommand("gsa1_photo_step", "30")
    pad(0x1000)
    check(nticks(C.id) == t0 + 2 and last_render(C.id) == 1, "MN5 at 30: one pair and the game's picture every press")
    RunConsoleCommand("gsa1_photo_step", "60")
    -- held A: after 0.4 s at gsa1_photo_step_repeat (10) a second
    local th = nticks(C.id)
    RAW = 0x1000
    frames(60)
    RAW = 0
    frames(2)
    local n = nticks(C.id) - th
    check(n >= 3 and n <= 5, "MN5 A held for 1 s: slow motion, %d pairs (presses at 0, 0.4, 0.5 ... 1.0 s: 8, half of them run)", n)
    -- only Held characters step: you Live (the cast's play) are not touched
    P.Release(C, true)
    local tl = nticks(C.id)
    local plan, why = PM.Advance(SysTime())
    frames(2)
    check(nticks(C.id) - tl <= 2 and (plan == nil or true), "MN5 you Live: the press does not step you (%s)", tostring(why))
    P.Release(C, false)
    pad(0x8000)
    photo(false)
end

-- ---- MN6: everyone in the shot; MN7: control, touching nothing; MN10 ---------------------------------------------------------------------------------------------------------------------------------------------------
do
    photo(true)
    local ok, m = Ca.Add("knuckles")
    check(ok and m and m.slot == 2, "a cast member (Knuckles) for the list")
    frames(2)
    local who = PM.Who()
    local keys = {}
    for i, w in ipairs(who) do keys[i] = w.key .. "=" .. tostring(w.state) end
    check(#who == 3 and who[1].you and who[2].follower and who[3].member, "MN6 the list: you, your follower, the cast by its number (%s)", table.concat(keys, " "))
    pad(0x8000)
    PM.SetChosen(MM, "s2")
    check(Ca.chosen == 2 and PM.ChosenEntry().member == m, "MN6 choosing in the menu chooses in the cast (its bar and number keys)")
    Ca.Choose(1)
    check(PM.ChosenEntry().you, "MN6 the cast's number 1 chosen: the menu's chosen one is you")
    -- removing: X twice on the member's line
    MM.stack = { { id = "root", cursor = 1, top = 1 }, { id = "everyone", cursor = 3, top = 1 } }
    PM.Refresh(MM, PM.Ctx(SysTime()))
    check(PM.Current(MM) and PM.Current(MM).id == "who_s2", "MN6 the member's line (%s)", tostring(PM.Current(MM) and PM.Current(MM).id))
    pad(0x4000)
    pad(0x4000)
    check(Ca.members[2] == nil, "MN6 X twice removes the member")
    MM.stack[2].cursor = 1
    PM.Refresh(MM, PM.Ctx(SysTime()))
    pad(0x4000)
    pad(0x4000)
    check(GSA1.Char == C, "MN6 you cannot be removed")
    pad(0x8000)
    -- MN7: drive yourself
    local okd, wd = PM.DriveYourself(true)
    check(okd and P.released[C] and PM.Driving() == "you", "MN7 Drive yourself: your world ticks in photo mode (%s)", tostring(wd))
    local t0 = nticks(C.id)
    held.forward = 10000
    frames(10)
    held.forward = 0
    local tk = last_tick(C.id)
    check(nticks(C.id) >= t0 + 8 and tk and tk.sy > 0.9, "MN7 ... with your keys (%d ticks, stick %.2f)", nticks(C.id) - t0, tk and tk.sy or -1)
    check(math.abs((tk and tk.yaw or 0) - PM.orbit.yaw) < 1e-6 and M.lastView and M.lastView.origin and PM.orbitEye and M.lastView.origin == PM.orbitEye, "MN7 ... the stick's frame and the view: the orbit camera on you")
    local I = GSA1.Interact
    local hits0 = I.stats.hits
    I.OnHit(C, { ent = 5, attack = 1, level = 1, flags = 0 })
    local lifted = CM.calls.ObjRelease or 0
    check(I.stats.hits == hits0, "MN7 I.OnHit sends nothing in photo mode")
    local rel0 = 0
    G.ObjRelease = function() rel0 = rel0 + 1 return true end
    I.OnLifted(C, { ent = 9 })
    check(rel0 == 1 and I.held == nil, "MN7 I.OnLifted: the game's lift let go at once, nothing held")
    G.Contacts = function() return {} end
    local roll = I.prevRoll
    I.ContactsThink(C)
    check((PM.stats.held_contacts or 0) >= 1, "MN7 I.ContactsThink pushes nothing in photo mode")
    RunConsoleCommand("gsa1_photo_touch", "1")
    I.OnHit(C, { ent = 5, attack = 1, level = 1, flags = 0 })
    check(I.stats.hits == hits0 + 1, "MN7 gsa1_photo_touch 1 in single player: the hit goes through again")
    RunConsoleCommand("gsa1_photo_touch", "0")
    -- a still pad while the menu is open
    pad(0x8000)
    held.forward = 10000
    frames(5)
    held.forward = 0
    tk = last_tick(C.id)
    check(MM.open and tk and tk.sy == 0, "MN7 the menu open: a still pad (%.2f)", tk and tk.sy or -1)
    pad(0x8000)
    -- MN10: the menu's button held back from the driven character (the Controller page maps Y to the game's Y: BUTTON_ACTION2); the other buttons reach it
    RunConsoleCommand("gsa1_pad_y", "3")
    local pad0 = GSA1.pad
    GSA1.pad = { connected = true, active = true, sx = 0, sy = 0, buttons = bor(4, 1), raw = 0x8000, yaw = 0, pitch = 0 }
    local b = GSA1.FilterButtons(C, 0)
    GSA1.pad = { connected = true, active = true, sx = 0, sy = 0, buttons = bor(4, 1), raw = 0x0000, yaw = 0, pitch = 0 }
    local b2 = GSA1.FilterButtons(C, 0)
    GSA1.pad = pad0
    check(band(b, 4) == 0 and band(b, 1) == 1 and band(b2, 4) == 4, "MN10 the menu's Y does not reach the game while photo mode is on; jump does; without the menu's button the game's Y does (%d, %d)", b, b2)
    -- MN10: Dr. Eggman driven: the debug key still sends the debug button (gsa1_debug_key, H)
    local k0 = C.kind
    C.kind = 1
    KEYS[18] = true
    local bx = PM.DriveButtons(C)
    KEYS[18] = nil
    local bx0 = PM.DriveButtons(C)
    C.kind = k0
    check(band(bx, G.BUTTON_X or 0x40) ~= 0 and band(bx0, G.BUTTON_X or 0x40) == 0, "MN10 Dr. Eggman driven: the debug key (H) still sends the debug button (%d, %d)", bx, bx0)
    -- handing back
    PM.StopDriving("test")
    check(PM.Driving() == nil and P.released[C], "MN7 Stop driving: you go Live (stand and idle), nobody driven")
    PM.DriveYourself(true)
    photo(false)
    frames(5)
    check(P.state == "off" and not PM.drivingYou and GSA1.Char == C, "MN7 leaving photo mode while driving yourself: you simply play on")
end

-- ---- MN9 with RY.7: the text cache; every page browsed and drawn; no cutscene line ever reaches the cache, the console or the log ----------------------------------------------------------------------------------
do
    local T = GSA1.Text
    -- a made-up cutscene row whose name holds a marker, and long lists: 340 cutscene rows, 1,024 animation files
    local MARK = "ZQXMARK7"
    local cat = { { key = "a14", source = 0, index = 14, name = "s_wait0", label = "", class = 0, group = "stand", frames = 60, play = "loop" } }
    for i = 1, 340 do cat[#cat + 1] = { key = "e" .. i, source = 2, index = i, name = (i == 7 and (MARK .. " a line of a cutscene") or ("ev_motion" .. i)), label = "", group = "cutscene", frames = 100, play = "once", event = 1 + (i % 40), event_order = i } end
    cat.n = #cat
    G.EmoteList = function() return cat end
    if Ca.catalogue then Ca.catalogue = {} end
    local A = GSA1.Anims
    if A then
        A.ListFor = function() local t = {} for i = 1, 1024 do t[i] = { name = "file" .. i .. ".saanim", pose = false, frames = 60 } end return t end
        A.StepOf = function(e) return { src = "file", index = 1, frames = 60, title = e.name, play = "once", speed = 1, link = -1 } end
    end
    local writes = {}
    local fw, fa = file.Write, file.Append
    file.Write = function(p, s) writes[#writes + 1] = tostring(s) return fw(p, s) end
    file.Append = function(p, s) writes[#writes + 1] = tostring(s) return fa(p, s) end
    -- the fonts as if the engine took them (the owner's PC): the text cache makes pictures, so its queue shows what the menu hands it
    local pick0 = T.Pick
    T.Pick = function(name) local e = T.ELEMENTS[name] return e and (e.system or e.font) or nil end
    local jobs, jobBad = {}, false
    local get0 = T.Get
    T.Get = function(text, name, ...)
        local n0 = #T.queue
        local r = get0(text, name, ...)
        if #T.queue > n0 then
            jobs[tostring(name) .. "|" .. tostring(text)] = true
            if string.find(tostring(text), MARK, 1, true) then jobBad = true end
        end
        return r
    end
    local function draw_frames(n) for _ = 1, n do hook_frame() end end
    photo(true)
    pad(0x8000)
    local pages = 0
    -- every page of the root, and the Pose page's four sources, each scrolled to its end
    local function browse(id)
        MM.stack = { { id = "root", cursor = 1, top = 1 }, { id = id, cursor = 1, top = 1 } }
        PM.Refresh(MM, PM.Ctx(SysTime()))
        pages = pages + 1
        draw_frames(3)
        local n = #(MM.lines or {})
        for _ = 1, math.min(n, 400) do
            PM.Move(MM, 1)
            hook_frame()
        end
    end
    for _, p in ipairs(PM.pages) do if p.build then browse(p.id) end end
    MM.stack = { { id = "root", cursor = 1, top = 1 } }
    PM.Refresh(MM, PM.Ctx(SysTime()))
    for _ = 1, #(MM.lines or {}) do PM.Move(MM, 1) hook_frame() end
    -- what the text cache was asked to make (its queue) and the pictures the menu asked for
    T.Get = get0
    local made, bad = 0, {}
    for _ in pairs(jobs) do made = made + 1 end
    if jobBad then bad[#bad + 1] = "queue" end
    local npics = 0
    for k in pairs(PM.pictures) do npics = npics + 1 if string.find(k, MARK, 1, true) then bad[#bad + 1] = "picture" end end
    check(pages >= 10 and npics <= 80 and made >= 20 and made <= 80, "MN9 %d pages browsed to their ends (340 cutscene rows, 1,024 files): %d pictures asked of the text cache, %d made (at most 80)", pages, npics, made)
    for _, l in ipairs(LOG) do if string.find(l, MARK, 1, true) then bad[#bad + 1] = "log" end end
    for _, l in ipairs(OUT) do if string.find(l, MARK, 1, true) then bad[#bad + 1] = "console" end end
    for _, l in ipairs(writes) do if string.find(l, MARK, 1, true) then bad[#bad + 1] = "file" end end
    local drawn_live = false
    for _, t in ipairs(DRAWN.texts) do if string.find(t.t, MARK, 1, true) then drawn_live = true end end
    check(#bad == 0, "MN9 [RY.7] the cutscene row with the marker never reached the text cache, a picture, the log, the console or a file (%s)", table.concat(bad, " "))
    check(drawn_live, "MN9 ... it is drawn as live text in the element's font")
    file.Write, file.Append = fw, fa
    T.Pick = pick0
    pad(0x8000)
    photo(false)
end

-- ---- MN11-MN19: the 14.1bm additions (each designed in sadc/build/research/b2/b2-menu/design_14_1bm.md) ---------------------------------------------------------------------------------------------------------------
local function page_lines(id)
    MM.stack = { { id = "root", cursor = 1, top = 1 }, { id = id, cursor = 1, top = 1 } }
    local lines = PM.Refresh(MM, PM.Ctx(SysTime()))
    local by = {}
    for i, l in ipairs(lines or {}) do by[l.id] = i end
    return lines or {}, by
end
local function choose(id, lineid, how)
    local lines, by = page_lines(id)
    MM.stack[2].cursor = by[lineid] or 1
    return PM.Choose(MM, PM.Ctx(SysTime()), how)
end
local function change(id, lineid, dir)
    local lines, by = page_lines(id)
    MM.stack[2].cursor = by[lineid] or 1
    return PM.Change(MM, PM.Ctx(SysTime()), dir)
end
do
    photo(true)
    pad(0x8000)
    -- MN11 the field of view and the tilt, and R's old reset
    P.cam.fov, P.cam.ang.r = 75, 0
    change("camera", "cam_fov", 1)
    change("camera", "cam_roll", -1)
    check(P.cam.fov == 80 and P.cam.ang.r == -5, "MN11 Field of view +5, Tilt -5 (%.0f, %.0f)", P.cam.fov, P.cam.ang.r)
    P.cam.fov = 148
    change("camera", "cam_fov", 1)
    P.cam.ang.r = 88
    change("camera", "cam_roll", 1)
    check(P.cam.fov == 150 and P.cam.ang.r == 90, "MN11 clamped at 150 and 90 (%.0f, %.0f)", P.cam.fov, P.cam.ang.r)
    choose("camera", "cam_reset")
    check(P.cam.fov == P.cam.fov0 and P.cam.ang.r == 0, "MN11 the Camera page's Reset zoom and tilt (R's old job)")
    -- MN12 look at the camera: the game's look task with the free camera's eye; E-102 greyed
    local looks = {}
    local look0 = G.Look
    G.Look = function(id, mode, x, y, z) looks[#looks + 1] = { id = id, mode = mode, x = x, y = y, z = z } return true end
    PM.SetChosen(MM, "you")
    choose("face", "look_cam")
    local lk = looks[#looks]
    check(lk and lk.id == C.id and lk.mode == G.LOOK_POINT and P.cam.started and near(lk.x, P.cam.pos.x) and near(lk.z, P.cam.pos.z), "MN12 Look at the camera: gsa1.Look(you, POINT, the camera's eye)")
    local okE, whyE = PM.LookAtCamera({ kind = 6, id = 99 }, true)
    check(okE == nil and string.find(tostring(whyE), "E-102", 1, true), "MN12 E-102 refused with its reason (%s)", tostring(whyE))
    choose("face", "look_off")
    check(looks[#looks].mode == G.LOOK_OFF and next(PM.lookWish) == nil, "MN12 Stop looking: LOOK_OFF, the wish gone")
    G.Look = look0
    -- MN13 hide or show: drawing only
    local drawn = {}
    local inner = P.menuPrevDraw
    P.menuPrevDraw = function(Cx) drawn[#drawn + 1] = Cx.id end
    PM.Hide(C.id, true)
    GSA1.DrawCharacter(C, 0, 0)
    GSA1.DrawCharacter(F1, 0, 0)
    check(#drawn == 1 and drawn[1] == F1.id, "MN13 a hidden character draws nothing; the others draw (%s)", table.concat(drawn, ","))
    choose("everyone", "hide_followers")
    drawn = {}
    GSA1.DrawCharacter(F1, 0, 0)
    check(#drawn == 0 and PM.IsHidden(F1.id), "MN13 Hide every follower")
    -- MN14 duplicate with its pose
    local ok, m = Ca.Add("knuckles")
    if ok then Ca.SetList(m, { { src = "row", index = 14, title = "s_wait0", play = "hold", speed = 1, link = -1 } }) end
    PM.SetChosen(MM, "s" .. tostring(m and m.slot))
    local n0 = Ca.Count()
    choose("everyone", "duplicate")
    local dup = Ca.members[3]
    check(Ca.Count() == n0 + 1 and dup and dup.kind == m.kind and dup.entry == m.entry and #(dup.list or {}) == 1 and dup.list[1] ~= m.list[1] and dup.list[1].index == 14,
        "MN14 Duplicate: a new cast world of the same entry beside it, with a copy of its list (%d in the cast)", Ca.Count())
    -- MN15 drop to the floor: a trace down, then the cast's re-make there
    local traces = 0
    M.traceLine = function(t)
        traces = traces + 1
        local out = t.output or {}
        out.Hit, out.HitPos, out.Fraction = true, Vector(t.start.x, t.start.y, -100), 0.5
        return out
    end
    PM.SetChosen(MM, "s" .. tostring(m.slot))
    m.drawPos.z = 300
    choose("freemove", "fm_drop")
    local nm = Ca.members[m.slot]
    check(traces >= 1 and nm and nm ~= m and near(nm.drawPos.z, -99, 1.5), "MN15 Drop to the floor: traced down and made again on the floor (z %.1f)", nm and nm.drawPos.z or 0)
    M.traceLine = nil
    PM.SetChosen(MM, "you")
    local lines, by = page_lines("freemove")
    check(lines[by.fm_drop] and lines[by.fm_drop].why == "your character stands on its game", "MN15 for yourself greyed with its reason")
    -- MN18 swap a skin: the cast's re-make with another entry of its kind; yourself greyed
    local _, by2 = page_lines("everyone")
    check(PM.Current(MM) and (page_lines("everyone"))[by2.skin].why == "change yourself on Character Select", "MN18 for yourself: change yourself on Character Select")
    PM.SetChosen(MM, "s3")
    -- a second entry of the same kind (a skin of Knuckles, made up: the picker's shape)
    local entries0 = Ca.Entries
    local base = Ca.EntryByName("knuckles")
    Ca.Entries = function()
        local t = entries0()
        t[#t + 1] = { name = "knuckles_test_skin", title = "Test Skin", kind = base.kind, group = "Skins", def = base.def }
        return t
    end
    local entries = PM.SkinEntries(Ca.members[3])
    local list3 = Ca.members[3].list
    local sw, swy = PM.SwapSkin(Ca.members[3], 1)
    check(#entries == 2 and sw and sw.slot == 3 and sw.entry.name == "knuckles_test_skin" and sw.list == list3, "MN18 Skin: the member made again with the next skin of its kind, its number and list kept (%s)", tostring(sw and sw.entry.name or swy))
    local sw2 = PM.SwapSkin(sw, 1)
    check(sw2 and sw2.entry.name == "knuckles", "MN18 ... and back to its own")
    Ca.Entries = entries0
    -- MN19 the light switches: each line sets exactly its ConVar
    local before = M.convars.gsa1_sunshadow.v
    choose("settings", "light_sun")
    check(M.convars.gsa1_sunshadow.v ~= before, "MN19 Sun shadow toggles gsa1_sunshadow (%s -> %s)", before, M.convars.gsa1_sunshadow.v)
    change("settings", "light_dark", 1)
    check(tonumber(M.convars.gsa1_sunshadow_dark.v) == 10, "MN19 Sun shadow darkness +10 (%s)", M.convars.gsa1_sunshadow_dark.v)
    choose("settings", "light_map")
    choose("settings", "light_map")
    check(M.convars.gsa1_lighting.v == "1", "MN19 Map lighting off and on again")
    -- MN17 the guides: drawing only, while the menu is open; thirds at 1920 x 1080
    RunConsoleCommand("gsa1_photo_guides", "1")
    PM.guideLines = nil
    check(PM.PaintGuides(1920, 1080) and PM.guideLines[1] == 640 and PM.guideLines[2] == 1280 and PM.guideLines[3] == 360 and PM.guideLines[4] == 720, "MN17 thirds at 1920 x 1080: 640, 1280, 360, 720")
    RunConsoleCommand("gsa1_photo_guides", "2")
    check(PM.PaintGuides(3440, 1440) and PM.guideLines[1] == 1720 and PM.guideLines[2] == 720, "MN17 centre at 3440 x 1440")
    pad(0x8000)
    check(not MM.open and PM.PaintGuides(1920, 1080) == false, "MN17 none while the menu is closed")
    RunConsoleCommand("gsa1_photo_guides_closed", "1")
    check(PM.PaintGuides(1920, 1080) == true, "MN17 ... unless kept while closed")
    -- MN16 the self-timer: the menu closes, a count, Garry's Mod's own screenshot once, the clean frames have no guides
    pad(0x8000)
    CMDS = {}
    choose("camera", "cam_timer")
    check(not MM.open and PM.timer and PM.timer.n == 3, "MN16 the self-timer: the menu closes, 3 s")
    local cleanGuide = false
    for _ = 1, 200 do
        hook_frame()
        if GSA1.PhotoMenuCleanFrame() and PM.PaintGuides(1920, 1080) then cleanGuide = true end
    end
    local jpegs = 0
    for _, c in ipairs(CMDS) do if c == "jpeg" then jpegs = jpegs + 1 end end
    check(jpegs == 1 and PM.timer == nil and not cleanGuide, "MN16 one screenshot (%d), no guides in its clean frames", jpegs)
    RunConsoleCommand("gsa1_photo_guides_closed", "0")
    RunConsoleCommand("gsa1_photo_guides", "0")
    CMDS = {}
    PM.TimerStart(SysTime())
    photo(false)
    frames(200)
    jpegs = 0
    for _, c in ipairs(CMDS) do if c == "jpeg" then jpegs = jpegs + 1 end end
    check(jpegs == 0, "MN16 photo mode ended first: no picture")
    check(next(PM.hidden) == nil, "MN13 photo mode ended: everyone is shown again")
    P.menuPrevDraw = inner
    Ca.Clear("the test")
end

-- ---- the drawing: the band, the title, the lines, the hints (a frame with the menu open), no error ---------------------------------------------------------------------------------------------------------------
do
    photo(true)
    pad(0x8000)
    DRAWN.rects, DRAWN.texts, DRAWN.polys = {}, {}, 0
    frames(30)
    local band_rects, x_max = 0, 0
    for _, r in ipairs(DRAWN.rects) do
        if r[2] == 0 and r[4] == ScrH() then band_rects = band_rects + 1 x_max = math.max(x_max, r[1] + r[3]) end
    end
    local seen = {}
    for _, t in ipairs(DRAWN.texts) do seen[t.t] = true end
    check(band_rects > 50 and x_max > 0.5 * 440 * ScrH() / 480 and x_max <= 441 * ScrH() / 480 + 2, "the band: %d strips the full height, to x %d px", band_rects, x_max)
    check(seen["PHOTO MODE"] and seen["Advance one frame"] and seen["Choose"] and seen["Character"], "the title, the lines and the hints drawn (fallback font: no picture ready in the mock)")
    check(not PM.broken, "no error in the menu's think or drawing")
    pad(0x8000)
    photo(false)
end
return done()
