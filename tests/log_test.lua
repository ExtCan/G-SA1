-- log_test.lua - the session log (cl_log.lua, cl_hitch.lua, cl_module.lua's GSA1.Msg, cl_textures.lua's material lines,
-- cl_warm.lua's summary) in Garry's Mod's own LuaJIT with a mocked GMod client (tests/lua_mock.lua): an in-memory
-- DATA folder, ConVars, hooks, a controllable SysTime.
--   lua_host tests/log_test.lua <tests dir> <addon/lua dir>
-- Returns true when every check passes (sadc docs/research/gsa1_lsd_lag.md 6.5 and its review R.4.4; round 4c).
-- fardraw stage 1 (sadc docs/research/fardraw.md 4.4): the last block: the drawpath and stages lines, the log's read-back: only with gsa1_log, gsa1_log_behind and 9 or more followers, its time in no stage and
-- in no frame's figure, not a hitch, the bound target as found. This file runs without the withheld native files.
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check = M.check
print("G-SA1 log_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")

-- the addon files the log touches (the same order as gsa1_autorun.lua)
GSA1 = nil
M.load("gsa1/sh_config.lua")
local have_log = M.load("gsa1/cl_log.lua")
M.load("gsa1/cl_hitch.lua")
M.load("gsa1/cl_module.lua")
M.load("gsa1/cl_textures.lua")
M.load("gsa1/cl_warm.lua")
check(have_log and type(GSA1.Log) == "function", "the addon has a session log (GSA1.Log)")
if not have_log or type(GSA1.Log) ~= "function" then
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return false
end
local LOG, OLD = "gsa1/log.txt", "gsa1/log_previous.txt"
local function think(dt)
    M.T = M.T + dt
    M.frameNo = M.frameNo + 1
    GSA1.HitchFrame(M.T)
    for _, fn in pairs(M.hooks.Think or {}) do fn() end
end
local function count(pattern, text)
    local n = 0
    for _ in string.gmatch(text or M.files[LOG] or "", pattern) do n = n + 1 end
    return n
end

-- 1. header + messages; the module's line
M.module()
GSA1.LoadModule()
GSA1.Msg("disc loaded from %s", "<disc>/Sonic Adventure.gdi")
think(0.0167)
think(2.1)             -- the 2-second flush
local log = M.files[LOG] or ""
check(count("==== G%-SA1 session", log) == 1, "one session header")
check(string.find(log, "map gm_freespace_13", 1, true) ~= nil and string.find(log, "screen 3440x1440", 1, true) ~= nil,
    "the header names the map and the screen")
check(string.find(log, "upgrades: none", 1, true) ~= nil and string.find(log, "pre-warm 1", 1, true) ~= nil,
    "the header lists the settings (pre-warm) and the upgrades")
check(string.find(log, "Lua heap", 1, true) ~= nil, "the header has the Lua heap")
check(count(" msg +module 0%.6%.0 loaded", log) == 1, "GSA1.Msg lines go into the log")
check(string.find(log, "module +module 0.6.0 %(API 6, build mock build%)") ~= nil, "a module line with its build")
-- G0 (gsa1_lsd_lag.md review R.4.4, the round 4c verifier): the module decides its vector mode when it opens, so the
-- header (written with the module's first message) and the module line name it
local header = string.match(log, "==== G%-SA1 session.-Lua heap") or ""
check(string.find(header, "vector mode 1 (two scratch Vectors written in place)", 1, true) ~= nil and
    string.find(log, "module +module 0%.6%.0 .-; vector mode 1 %(two scratch") ~= nil and
    string.find(header, "features: none", 1, true) ~= nil,
    "the header and the module line name the vector mode (and the features)")
check(#M.console >= 2, "GSA1.Msg still prints to the console")
check(not string.find(log, "C:\\", 1, true) and not string.find(log, "Users", 1, true), "no paths in the log")
check(GSA1.LogLine and string.find(GSA1.LogLine(), "session log: on", 1, true) ~= nil, "the status line: %s",
    GSA1.LogLine and GSA1.LogLine() or "?")

-- 2. repeats are counted, not written
for i = 1, 100 do GSA1.Msg("capacity at (%d %d %d): the NEAR-poly list", 1, 2, 3) end
M.T = M.T + 11
GSA1.Hitch.last = nil       -- (a pause in the game: not a frame)
GSA1.Msg("capacity at (%d %d %d): the NEAR-poly list", 1, 2, 3)
GSA1.LogFlush()
log = M.files[LOG]
check(count("capacity at %(1 2 3%)", log) == 2, "a line repeated 101 times within 10 s is written twice")
check(string.find(log, "repeated 99 more times", 1, true) ~= nil, "... with the count of the ones left out")
GSA1.Note("capacity", "capacity at (%d %d %d): %s", 5, 6, 7, "the matrix stack")
GSA1.LogFlush()
check(count(" capacity +capacity at %(5 6 7%)", M.files[LOG]) == 1 and
    string.find(M.console[#M.console], "capacity at (5 6 7)", 1, true) ~= nil,
    "GSA1.Note: a capacity line in the log (kind \"capacity\") and the console")

-- 3. slow frames: 80 ms -> the log only; 150 ms -> the log and the console; the Lua heap and the GC in hitch lines
GSA1.Char = { id = 1, title = "Sonic", state = { mode = 4, action = 14, ground = true, pairs = 1, x = 1, y = 2, z = 3,
              draws = 40, sprites = 15, blend_layers = 0.21 }, triangles = 2971, batches = { count = 26 },
              blendedBatches = 6, spriteBatches = 2, alpha = 0.5, drawPos = Vector(1, 2, 3) }
local c0 = #M.console
think(0.0167)
GSA1.HitchAdd("EmitBatch", 0.004)
GSA1.HitchAdd("Tick", 0.0006)
think(0.080)
GSA1.HitchAdd("EmitBatch", 0.004)
think(0.150)
GSA1.LogFlush()
log = M.files[LOG]
check(count(" hitch +a frame took 80 ms", log) == 1, "an 80 ms frame is in the log")
check(string.find(log, "EmitBatch 4.0", 1, true) ~= nil and string.find(log, "mode 4 action 14", 1, true) ~= nil and
    string.find(log, "15 sprites", 1, true) ~= nil and string.find(log, "effects cover 0.21 screens", 1, true) ~= nil,
    "with its sections, what the character was doing and drawing, the effects' screen coverage")
check(string.find(log, "a frame took 80 ms[^\n]*elsewhere: Garry's Mod[^\n]*Lua heap [%d.]+ MB") ~= nil,
    "with the time outside G-SA1 and the Lua heap")
check(#M.console - c0 == 1 and string.find(M.console[#M.console], "hitch: a frame took 150 ms", 1, true) ~= nil,
    "only the 150 ms frame goes to the console (gsa1_hitch_ms 100)")
check(count(" hitch +a frame took 150 ms", log) == 1, "the 150 ms frame is in the log once (not twice through Msg)")
do
    -- a frame in which the Lua collector freed memory
    local saved = collectgarbage
    local heap = 50000
    collectgarbage = function(what) if what == "count" then return heap end return saved(what) end
    think(0.0167)
    heap = 42000
    think(0.090)
    collectgarbage = saved
    GSA1.LogFlush()
    check(count("a frame took 90 ms[^\n]*the GC freed 8000 KB in it", M.files[LOG]) == 1,
        "a hitch in which the Lua GC ran says how much it freed")
end

-- 4. performance lines every 10 s, slow seconds under 3/4 of fps_max
for i = 1, 600 do think(1 / 60) end
local slow0 = count(" slow +")
for i = 1, 80 do think(1 / 40) end       -- two seconds at 40 fps
for i = 1, 120 do think(1 / 60) end
GSA1.LogFlush()
log = M.files[LOG]
check(count(" perf +", log) >= 1, "a performance line every 10 s while a character is active (%d)", count(" perf +", log))
check(string.find(log, "mode/action 4/14", 1, true) ~= nil and string.find(log, "perf [^\n]*Lua heap") ~= nil and
    string.find(log, "effects up to 0.21 screens", 1, true) ~= nil,
    "... with the character's mode / action, the Lua heap and the effects' coverage")
check(count(" slow +4%d fps", log) >= 1 and count(" slow +", log) - slow0 <= 3,
    "the 40 fps seconds are reported (%d slow lines)", count(" slow +", log) - slow0)
check(count(" slow +[^\n]*worst frame 150 ms", log) == 1, "the second with the 150 ms frame is reported as slow")

-- 5. stutters (review R.4.4): a frame over twice the median of the second before it and at least 25 ms
local s0 = count(" stutter +")
for i = 1, 60 do think(1 / 60) end
check(count(" stutter +") == s0, "steady frames: no stutter line")
think(0.033)
for i = 1, 30 do think(1 / 60) end
GSA1.LogFlush()
log = M.files[LOG]
check(count(" stutter +", log) - s0 == 1 and string.find(log, "stutter +a frame took 33 ms %(the median of the second "
    .. "before: 16%.7 ms%)[^\n]*mode 4 action 14") ~= nil, "one 33 ms frame among 60 fps frames: exactly one stutter line")
think(0.022)
GSA1.LogFlush()
check(count(" stutter +", M.files[LOG]) - s0 == 1, "a 22 ms frame is no stutter (under 25 ms)")

-- 6. the drawn character jumping (review R.4.4: the 0.5.0 Light Speed release moved it 63 units per frame)
local j0 = count(" jump +")
for i = 1, 10 do
    GSA1.Char.drawPos.x = GSA1.Char.drawPos.x + 5
    think(1 / 60)
end
GSA1.Char.drawPos.x = GSA1.Char.drawPos.x + 63
think(1 / 60)
GSA1.Char.drawPos.x = GSA1.Char.drawPos.x + 63
think(1 / 60)
GSA1.LogFlush()
log = M.files[LOG]
check(count(" jump +", log) - j0 == 1 and string.find(log, "jump +the drawn character moved 63 units in one frame") ~= nil,
    "a drawPos step of 63 units gives one jump line (at most one per second); 5-unit steps none")

-- 6b. 0.8.0 (sadc docs/research/gsa1_060_pops.md F2 / D4, F3 and F4 with the review R.5). step(): one Think (LogFrame
-- judges the move made before it), then this Think's tick and render: a move of `move` units in `dt`, the state's speed
-- and the pairs the tick ran
do
    local C6, H = GSA1.Char, GSA1.Hitch
    local appends0 = M.appends
    local function step(dt, move, speed, pairs)
        think(dt)
        C6.drawPos.x = C6.drawPos.x + move
        C6.state.vx, C6.state.pairs = speed, pairs or 1
    end
    local function steady(n, speed) for i = 1, n do step(1 / 60, speed / 60, speed) end end
    local function jumps() GSA1.LogFlush() return count(" jump +") end
    steady(70, 970)
    -- (a) Sonic rolling at 2430 units/s: 40.5 units every 16.7 ms frame (0.6.0: a line every second)
    local j = jumps()
    steady(120, 2430)
    check(jumps() == j, "D4 (a): rolling at 2430 units/s, 40.5 units per frame: no jump line")
    -- (b) a 92 ms frame moving 89 units at 970 units/s (0.6.0: a line naming the 16.7 ms frame after it)
    steady(70, 970)
    j = jumps()
    step(0.092, 89, 970, 3)
    steady(70, 970)
    check(jumps() == j, "D4 (b): a long frame that moves as far as the speed says: no jump line")
    -- (c) 0.6.0's lurch (section 4.3): 36.2 units in a 119 ms frame (behind), then 65.7 units in 21.0 ms (catching up)
    steady(70, 799)
    j = jumps()
    step(0.119, 36.2, 799, 4)
    step(0.021, 65.7, 799, 0)
    steady(70, 799)
    local log6 = M.files[LOG]
    check(jumps() == j + 1 and string.find(log6, "jump +the drawn character moved 66 units in one frame of 21%.0 ms") ~= nil,
        "D4 (c): the lurch after a long frame: one line naming the 21.0 ms frame that moved")
    -- (e) the owner's 145 ms frame (section 4.4): 46 units in it, then 88, 54, 18 in 16.7 ms frames at 1061 units/s
    -- (F2 as first written printed nothing here)
    steady(70, 1061)
    j = jumps()
    step(0.145, 46, 1061, 5)
    step(1 / 60, 88, 1061, 0)
    step(1 / 60, 54, 1061, 1)
    step(1 / 60, 18, 1061, 1)
    steady(620, 1061)
    log6 = M.files[LOG]
    check(jumps() == j + 1 and string.find(log6, "jump +the drawn character moved 88 units in one frame of 16%.7 ms "
        .. "%(5280 units/s%), more than the game's speed explains %(up to 1061 units/s: at most 35 units%); 0 pairs") ~= nil,
        "D4 (e): the 88-unit frame after the 145 ms one: one line (the 54-unit frame within the second is not repeated)")
    check(string.find(log6, "perf [^\n]*ticks of 2%+ pairs %d+ %(largest 5%)") ~= nil,
        "the perf line counts the ticks of 2 or more pairs (and the largest)")
    -- (f) an uncounted frame (alt-tab), then a move of 200 units: no line (0.6.0 compared across it)
    j = jumps()
    M.focus = false
    think(1 / 60)
    C6.drawPos.x = C6.drawPos.x + 200
    M.focus = true
    think(1 / 60)
    steady(70, 1061)
    check(jumps() == j, "D4 (f): a move across an uncounted frame is not a jump")

    -- F3: pauses are not hitches
    local pr = M.hooks.PostRender and M.hooks.PostRender.gsa1_hitch_pause
    check(pr ~= nil, "cl_hitch.lua counts the drawn frames (a PostRender hook)")
    pr = pr or function() end
    local function hist_sum()
        local n = 0
        for _, v in pairs(GSA1.LogState.hist) do n = n + v end
        return n
    end
    for i = 1, 30 do step(1 / 60, 13, 780) pr() end
    local L6 = GSA1.LogState
    local h0, max0, hit0, p0 = hist_sum(), L6.frameMax, count(" hitch +"), count(" pause +")
    j = jumps()
    -- 45 s of single player paused in the escape menu: 2,700 frames drawn, no Think; the character "moved" in it
    for i = 1, 900 do pr() end
    M.ui = true
    for i = 1, 900 do pr() end
    M.ui = false
    for i = 1, 900 do pr() end
    C6.drawPos.x = C6.drawPos.x + 200
    think(45)
    local paused1 = H.tickPaused
    check(hist_sum() == h0 and L6.frameMax == max0, "F3: the 45 s pause is not in the frame statistics (histogram %d -> %d, "
        .. "worst frame %.0f -> %.0f ms)", h0, hist_sum(), max0 * 1000, L6.frameMax * 1000)
    step(1 / 60, 13, 780)
    pr()
    local paused2 = H.tickPaused
    -- the same pause without the escape menu (frames drawn without a Think only)
    for i = 1, 2700 do pr() end
    think(45)
    local paused3 = H.tickPaused
    for i = 1, 70 do step(1 / 60, 13, 780) pr() end
    GSA1.LogFlush()
    log6 = M.files[LOG]
    check(count(" hitch +", log6) == hit0 and not string.find(log6, "a frame took 45000 ms", 1, true),
        "F3: no hitch line for the pauses")
    check(count(" pause +", log6) == p0 + 2 and string.find(log6, "pause +the game was paused or in the background for "
        .. "45%.0 s %(the escape menu or console was open; 2701 frames drawn without a tick%); not a hitch") ~= nil and
        string.find(log6, "pause +the game was paused or in the background for 45%.0 s %(2701 frames drawn without a "
        .. "tick%)") ~= nil,
        "F3: one pause line each (with the escape menu, and drawn without ticking)")
    check(paused1 == true and paused2 == false and paused3 == true, "F3: the tick after a pause runs no time "
        .. "(GSA1.Hitch.tickPaused %s, then %s; without the menu %s)", tostring(paused1), tostring(paused2), tostring(paused3))
    check(jumps() == j, "F3: the frame after a pause gives no jump line")
    -- a real freeze (one frame drawn in it) is still a hitch
    pr()
    think(0.389)
    local paused4 = H.tickPaused
    GSA1.LogFlush()
    check(count(" hitch +a frame took 389 ms", M.files[LOG]) == 1 and paused4 == false,
        "F3: a 389 ms freeze drawn once is a hitch, and its tick runs")
    steady(70, 780)

    -- F4: the views that draw the character (cl_render.lua is not loaded here: a stand-in DrawCharacter)
    -- C3 (1.0.0-beta2): the views line cuts its "called from" chain at 120 characters (cl_log.lua), and lua_host names
    -- this file's chunk by its whole path, so from a long path (a verifier's or the final check's scratch tree) the main
    -- chunk's entry fell past the cut. The draws are made through a small function in a chunk named after this file
    -- ("@log_test.lua"), the first caller in the chain at any path length; the check matches that name.
    local f4_draw = host_load("return function(C, pass)\n    GSA1.DrawCharacter(C, pass)\nend\n", "@log_test.lua")()
    local calls6 = 0
    GSA1.DrawCharacter = function(C, pass) calls6 = calls6 + 1 end
    think(1 / 60)
    local wrapped = GSA1.DrawCharacter
    local frames6 = 0
    for f = 1, 640 do
        step(1 / 60, 13, 780)
        frames6 = frames6 + 1
        -- the water reflection first (a render target, its own origin), then the screen; two blended passes
        M.render_target = { GetName = function() return "_rt_WaterReflection" end }
        M.view_setup = { origin = Vector(1, 2, 3) }
        f4_draw(C6, 0)
        M.render_target, M.view_setup = nil, nil
        f4_draw(C6, 0)
        f4_draw(C6, 1)
        f4_draw(C6, 1)
    end
    think(1 / 60)
    GSA1.LogFlush()
    log6 = M.files[LOG]
    check(calls6 == 4 * frames6 and wrapped ~= nil, "F4: the draws are counted and still drawn (%d of %d)", calls6,
        4 * frames6)
    check(string.find(log6, "perf [^\n]*; the character drawn in 2%.00 opaque / 2%.00 blended views per frame %(at most "
        .. "2 / 2%)") ~= nil, "F4: the perf line gives the views per frame")
    check(count("views +the character was drawn in", log6) == 1 and string.find(log6, "views +the character was drawn in 2 opaque and 2 blended "
        .. "views in one frame: opaque pass, origin %(1 2 3%), target _rt_WaterReflection, called from log_test%.lua:%d+: "
        .. "in [^;]*f4_draw") ~= nil
        and string.find(log6, "; opaque pass, origin %?, target the screen", 1, false) ~= nil,
        "F4: one views line per session describes each view (origin, render target, the Lua caller)")
    GSA1.DrawCharacter = nil
    check(M.appends - appends0 <= 40, "the log is still appended in batches (%d appends in this section)",
        M.appends - appends0)
    M.appends = appends0             -- (section 10 counts the appends of the original sections)
end
-- 7. errors in guarded hooks
local calls = 0
local guarded = GSA1.Guard("Think", function() calls = calls + 1 error("boom " .. calls) end)
for i = 1, 8 do guarded() end
log = M.files[LOG]
check(calls == 8, "a guarded hook keeps running after errors")
check(count(" error +Lua error in Think: ", log) == 5, "the first 5 errors are logged (%d)",
    count(" error +Lua error in Think: ", log))
check(#M.reported == 5, "... and reported like Garry's Mod reports errors")
local okv = GSA1.Guard("CalcView", function() return { origin = 1 } end)()
check(type(okv) == "table" and okv.origin == 1, "a guarded hook returns its result")

-- 8. materials made at their first use: one line each (the same batches resolved again: none); the pre-warm's
-- materials are not logged one by one
local m0 = count(" material +")
local keys = { "0.3.20.1.0.3.0", "1.5.255.4.1.3.1", "-1.-1.211.1.1.0.1" }
for round = 1, 2 do
    for _, k in ipairs(keys) do
        local a, t, f, s, d, w, p = string.match(k, "^(%-?%d+)%.(%-?%d+)%.(%x+)%.(%d+)%.(%d+)%.(%d+)%.(%d+)$")
        GSA1.Tex.Material(0, { key = k, archive = tonumber(a), tex = tonumber(t), flags = tonumber(f, 16),
                               src = tonumber(s), dst = tonumber(d), wrap = tonumber(w), pass = tonumber(p) })
    end
end
GSA1.LogFlush()
log = M.files[LOG]
check(count(" material +", log) - m0 == 3 and string.find(log, "material +gsa1m_white_x000 %(UnlitGeneric, additive, "
    .. "batch %-1%.%-1%.211%.1%.1%.0%.1%) created at its first use in") ~= nil,
    "3 batches resolved twice: 3 material lines (name, shader, what, the time)")
check(count(" texture +render target gsa1_BGRA8888_0_0_3_3 [^\n]*made at its first use", log) == 1,
    "a render target made for a batch at its first use is logged")
GSA1.Char.kind = 0
GSA1.Char.drawPos = Vector(0, 0, 0)
local n = GSA1.Warm.Start(GSA1.Char)
check(n > 50, "the pre-warm queues %d materials and states for a character", n)
M.material_cost = 0.0002
M.draw_cost = 0.0001
local frames = 0
while GSA1.Warm.total and not GSA1.Warm.total.done and frames < 2000 do
    frames = frames + 1
    M.frameNo = M.frameNo + 1
    GSA1.Warm.Step(GSA1.Char, 0)
    GSA1.Warm.Step(GSA1.Char, 1)
end
M.material_cost, M.draw_cost = 0, 0
GSA1.LogFlush()
log = M.files[LOG]
check(GSA1.Warm.total.done and count(" warm +Sonic: %d+ materials and states prepared in [%d.]+ ms over %d+ frames", log) == 1
    and count(" material +", log) - m0 == 3, "the pre-warm's summary is one warm line (%d frames); its materials are not "
    .. "logged one by one", frames)

-- 9. a session log mark, the summary at the line cap, rotation
GSA1.Log("mark", "%s", "lag here")
check(count(" mark +lag here", M.files[LOG]) == 1, "a mark line is written at once")
GSA1.LOG_MAX_BYTES = 8192
for i = 1, 400 do
    GSA1.Log("test", "line %d %s", i, string.rep("x", 60))
    if i % 50 == 0 then GSA1.LogFlush() end
end
GSA1.LogFlush()
check(M.files[OLD] ~= nil, "log.txt is moved to log_previous.txt at the cap")
check(#M.files[LOG] <= 8192, "log.txt stays under the cap (%d bytes)", #M.files[LOG])
GSA1.LOG_MAX_LINES = GSA1.LogState.lines + 10
for i = 1, 50 do GSA1.Log("test", "capped %d", i) end
GSA1.LogSummary("test")
GSA1.LogSummary("again")
log = M.files[LOG]
check(count("capped %d+", log) == 10, "at most LOG_MAX_LINES lines per session (%d written)", count("capped %d+", log))
check(count(" summary +session end %(test%)", log) == 1 and count("summary +frame times:", log) == 1,
    "one summary per session, written past the line cap")
check(string.find(log, "40 not written", 1, true) ~= nil and string.find(log, "summary +pre%-warm: Sonic") ~= nil and
    string.find(log, "stutters", 1, true) ~= nil and string.find(log, "summary +module 0.6.0 %(build mock build") ~= nil,
    "the summary counts the lines left out, the stutters, the pre-warm and the module's build")

-- 10. gsa1_log 0: nothing more is written; appends are batched
local before = M.files[LOG]
GSA1.cv.log:SetString("0")
GSA1.Log("test", "not written")
GSA1.LogFlush()
check(M.files[LOG] == before, "gsa1_log 0 writes nothing")
check(M.appends < 60, "the log is appended in batches (%d file.Append calls)", M.appends)
check(GSA1.LogLine() == "session log: off (gsa1_log 0)", "the status line says it is off")

-- 11. 0.9.2 (sadc docs/research/gsa1_090_plan.md 6.10 tasks 5 and 7; gsa1_090_player.md review R.5 item 9,
-- gsa1_090_water.md WTR-LOG with its review R3.2, gsa1_090_render.md D1 / review RC3), in a fresh session (cl_log.lua
-- loaded again with a new state): repeats that end inside the 10-s window reach the summary; the player's death with the
-- attacker's class and "dead while a character"; the game's water entered and left, with Garry's Mod's contents at the
-- feet and at the view; the views line with the STUDIO flags, EyePos and cl_render.lua's view kind
GSA1.cv.log:SetString("1")
GSA1.LogState = nil
M.files[LOG], M.files[OLD] = nil, nil
GSA1.LOG_MAX_LINES, GSA1.LOG_MAX_BYTES = 4000, 512 * 1024
M.load("gsa1/cl_log.lua")
local log_think = M.hooks.Think and M.hooks.Think.gsa1_log
local C11 = { id = 11, title = "Sonic", state = { x = 1, y = 2, z = 3, mode = 4, action = 14 }, drawPos = Vector(1, 2, 3),
              batches = { count = 0 } }
GSA1.Char = C11
-- (a) two identical lines 2 s apart, and nothing after them
GSA1.Log("hurt", "the player took %d damage (type %d)", 3, 2)
M.T = M.T + 2
GSA1.Log("hurt", "the player took %d damage (type %d)", 3, 2)
-- (b) the player's death (feat/cl_interact.lua runs the hook with the server's attacker class)
hook.Run("GSA1PlayerDied", C11, "npc_drg_fnaf1_bonnie", 1)
-- (c) dead while a character, for 3 s
M.player.alive = false
log_think()
M.T = M.T + 3
M.player.alive = true
log_think()
-- (d) the game's water: entered (Garry's Mod water at the feet, the view above the surface), left, entered where Garry's Mod
-- has none
M.contents = function(p) return p.z < 0 and CONTENTS_WATER or 0 end
GSA1.view = { origin = Vector(0, 0, 50), angles = Angle(0, 0, 0), frame = FrameNumber() }
C11.hostFlags = 3
local function water11(...) if GSA1.LogWater then GSA1.LogWater(...) end end
water11(C11, { x = 10, y = 20, z = -50, water_attr = 0x400002, water_level = 0 })
M.T = M.T + 1
water11(C11, { x = 10, y = 20, z = 10, water_attr = 0, water_level = 0 })
M.T = M.T + 1
water11(C11, { x = 10, y = 20, z = 100, water_attr = 0x400002, water_level = 300 })
M.T = M.T + 0.5
water11(C11, { x = 10, y = 20, z = 100, water_attr = 0x400002, water_level = 300 })
-- (e) the views line: two opaque views in one frame (the depth pass with its STUDIO flag), described the next frame
GSA1.ViewInfo = function(live, flags)
    return { kind = flags == 134217728 and "ssao" or "main", viewid = flags == 134217728 and 8 or 0,
             shader = flags == 134217728 and "DepthWrite" or "VertexLitGeneric", live = live }
end
local drawn11 = 0
GSA1.DrawCharacter = function(C, pass, flags) drawn11 = drawn11 + 1 end
log_think()                                    -- the draw counter wraps GSA1.DrawCharacter
for f = 1, 3 do
    M.frameNo = M.frameNo + 1
    GSA1.DrawCharacter(C11, 0, 134217728)
    GSA1.DrawCharacter(C11, 0, 1)
    GSA1.DrawCharacter(C11, 1, 1)
end
M.frameNo = M.frameNo + 1
GSA1.DrawCharacter(C11, 0, 1)
GSA1.DrawCharacter = nil
GSA1.ViewInfo = nil
M.contents = nil
GSA1.LogSummary("0.9.2 test")
log = M.files[LOG] or ""
check(count(" player +player died %(npc_drg_fnaf1_bonnie%)", log) == 1 and
    string.find(log, "player died (npc_drg_fnaf1_bonnie): killed outright", 1, true) ~= nil,
    "L7: a mocked player death gives one \"player died (npc_drg_fnaf1_bonnie)\" line, with how")
check(count(" player +dead while a character %(Sonic%)", log) == 1 and
    string.find(log, "the player was dead for 3.0 s while a character (Sonic); alive again", 1, true) ~= nil,
    "L7: \"dead while a character\" and for how long (3.0 s)")
local enter = string.match(log, "water +Sonic entered the game's water at %(10 20 %-50%)[^\n]*")
local leave = string.match(log, "water +Sonic left the game's water at %(10 20 10%)[^\n]*")
check(enter ~= nil and leave ~= nil and string.find(enter, "Garry's Mod: water (0x20) at the feet, empty (0x0) at the view "
    .. "(0 0 50); host flags 3", 1, true) ~= nil and string.find(enter, "its surface at 0", 1, true) ~= nil and
    string.find(leave, "Garry's Mod: empty (0x0) at the feet, empty (0x0) at the view", 1, true) ~= nil,
    "WTR-LOG: a water enter and exit give two lines with Garry's Mod's contents at the feet and at the view")
check(count("water +Sonic entered", log) == 2 and count("water +Sonic left", log) == 1,
    "... one line per change (the same state again writes nothing)")
check(string.find(log, "summary +water: in the game's water 2 times [^\n]*game water where Garry's Mod has none at the "
    .. "feet: 1 times") ~= nil, "the summary counts the game's water where Garry's Mod has none")
local views11 = string.match(log, "views +the character was drawn in 2 opaque and 1 blended views in one frame:[^\n]*") or ""
check(drawn11 == 10 and string.find(views11, "opaque pass, origin %?, target the screen, flags 134217728, called from") ~= nil
    and string.find(views11, "[eye (", 1, true) ~= nil and
    string.find(views11, "kind ssao, view id 8, shader DepthWrite", 1, true) ~= nil and
    string.find(views11, "kind main, view id 0, shader VertexLitGeneric", 1, true) ~= nil,
    "D1: the draw counter forwards the STUDIO flags; the views line has them, EyePos and cl_render.lua's view kind, view id "
    .. "and shader")
check(string.find(log, "summary +repeats: 1 repeat of 1 line within 10 s counted, not written %(1 of them only counted "
    .. "here%)") ~= nil, "two identical lines 2 s apart and nothing after: the summary reports 1 repeat (0.9.1: lost)")
check(string.find(log, "summary +the player: 1 deaths while a character; dead while a character 1 times, 3.0 s") ~= nil and
    string.find(log, "summary +the game: [^\n]*1 player deaths %(npc_drg_fnaf1_bonnie x1%)") ~= nil,
    "the summary counts the player's deaths and the time dead while a character")
GSA1.Char = nil

-- fardraw stage 1 (sadc docs/research/fardraw.md 1.8, 4.4 with its review RF.10): the drawpath and stages lines, the log's sample -------------------------------------------------------------------------
do
    local real_log = GSA1.Log
    local got = {}
    GSA1.Log = function(kind, fmt, ...)
        local okf, text = pcall(string.format, fmt, ...)
        got[#got + 1] = { kind = kind, text = okf and text or tostring(fmt) }
        return real_log(kind, fmt, ...)
    end
    local function lines(kind)
        local out = {}
        for _, l in ipairs(got) do if l.kind == kind then out[#out + 1] = l.text end end
        return out
    end
    local captures, flush = 0, 0
    local stack = {}
    local capture0 = render.CapturePixels
    render.CapturePixels = function()
        -- (cl_textures.lua's texture check reads back too, from its own target)
        if M.render_target and M.render_target.name == "gsa1_log_behind" then
            captures = captures + 1
            M.T = M.T + flush       -- (the read-back waits for the queue: READ, fardraw.md 1.8)
        end
        return capture0()
    end
    local push0, pop0 = render.PushRenderTarget, render.PopRenderTarget
    render.PushRenderTarget = function(rt)
        stack[#stack + 1] = M.render_target or false
        M.render_target = rt
        return push0(rt)
    end
    render.PopRenderTarget = function()
        M.render_target = table.remove(stack) or nil
        return pop0()
    end
    -- one frame: the frame before ends after after_ms; before the views 2 ms, the views 10 ms of which G-SA1's sections 4 ms, then PostRender with the given target bound
    local left, bound_late = 0, nil
    local function stage_frame(after_ms, target)
        think(after_ms / 1000)
        M.T = M.T + 0.002
        M.run_hook("PreRender")
        M.T = M.T + 0.010
        GSA1.HitchAdd("FollowerDraw", 0.003)
        GSA1.HitchAdd("PrepareView", 0.001)
        if GSA1.DrawCounts then
            GSA1.DrawCounts.farStatic = (GSA1.DrawCounts.farStatic or 0) + 18
            GSA1.DrawCounts.farDrawn = (GSA1.DrawCounts.farDrawn or 0) + 1
        end
        M.render_target = target
        M.run_hook("PostRender")
        if M.render_target ~= target then left = left + 1 end
        M.render_target = nil
    end
    local function run(seconds, after_ms, target)
        for _ = 1, math.floor(seconds / (0.012 + after_ms / 1000)) do stage_frame(after_ms, target) end
    end
    local behind = GSA1.cv.log_behind
    check(behind ~= nil and behind:GetBool() and M.convars.gsa1_log_behind.client, "gsa1_log_behind: a client setting, on by default")
    GSA1.Followers = nil
    GSA1.DrawCounts = {}
    run(12, 4)
    check(#lines("drawpath") == 0 and #lines("stages") == 0 and captures == 0, "no followers and no faster drawing: no such lines, no read-back")
    local function followers(n)
        local list = {}
        for i = 1, n do list[i] = { lod = i <= 7 and 1 or (i <= 8 and 3 or 2) } end
        GSA1.Followers = { list = list }
    end
    followers(8)
    run(23, 4)
    local dp, st = lines("drawpath"), lines("stages")
    check(#dp == 2 and #st == 2, "with followers: both lines every 10 s (%d, %d)", #dp, #st)
    check(string.match(dp[#dp] or "", "^faster drawing off %(mat_queue_mode %-1, mat_vsync 1%); levels 7 full, 0 far, 1 not drawn; per frame: 1%.0 far on screen, 0%.0 far pictures; draw calls 18 %(far through the "
        .. "module 0, far static 18, far by Lua 0, near colour 0, near depth 0, you 0%); far over the budget 0%.0; far left out by their size 0%.0; Lua vertex calls %d+; native vertices 0$") ~= nil,
        "the drawpath line, with no module path: %s", dp[#dp] or "-")
    check((st[#st] or "") == "before the views 2.0 ms, views 10.0 ms (G-SA1's part 4.0), after the views 4.0 ms; no sample (gsa1_log_behind off, or under 9 followers); FollowerDraw 3.0 ms, PrepareView 1.0 ms a frame",
        "the stages line, under 9 followers: %s", st[#st] or "-")
    check(captures == 0, "under 9 followers: no read-back (%d)", captures)
    -- 9 or more: the sample, every 10 s; its time is the log's, not the frame's
    got = {}
    followers(9)
    flush = 0.030
    local hitch0, stutter0 = count(" hitch +"), GSA1.LogState.stutters
    GSA1.cv.log_hitch_ms:SetString("40")
    GSA1.LogFlush()
    hitch0 = count(" hitch +")
    run(23, 4)
    GSA1.LogFlush()
    dp, st = lines("drawpath"), lines("stages")
    check(captures == 2 or captures == 3, "9 followers: the read-back every 10 s (%d in 23 s)", captures)
    check((st[#st] or "") == "before the views 2.0 ms, views 10.0 ms (G-SA1's part 4.0), after the views 4.0 ms; the render thread and the GPU were 30.0 ms behind at the sample; FollowerDraw 3.0 ms, PrepareView 1.0 ms a frame",
        "its time is left out of the stages: %s", st[#st] or "-")
    check(count(" hitch +") == hitch0 and GSA1.LogState.stutters == stutter0, "a frame of 46 ms with its sample of 30 ms over a threshold of 40 ms: the log's sample, no hitch line (%d), no stutter (%d)", count(" hitch +") - hitch0,
        GSA1.LogState.stutters - stutter0)
    -- in long frames a sample's 30 ms would show in a window's mean: it is in no stage
    got = {}
    run(23, 200)
    st = lines("stages")
    check((st[#st] or "") == "before the views 2.0 ms, views 10.0 ms (G-SA1's part 4.0), after the views 200.0 ms; the render thread and the GPU were 30.0 ms behind at the sample; FollowerDraw 3.0 ms, PrepareView 1.0 ms a frame",
        "47 frames in the window, one sample: the views and after the views are as they were: %s", st[#st] or "-")
    -- a real hitch in such a frame is one, and it says what it left out
    got = {}
    GSA1.LogState.dp.nextSample = 0
    stage_frame(4)
    M.T = M.T + 0.070       -- this frame's own slowness, on top of the sample's flush
    stage_frame(4)
    local hl = lines("hitch")
    check(#hl == 1 and string.find(hl[1], "a frame took 86 ms", 1, true) ~= nil and string.find(hl[1], "the log's sample 30.0 left out", 1, true) ~= nil, "a frame slow without its sample still is a hitch, and says what it left out: %s", hl[1] or "-")
    GSA1.cv.log_hitch_ms:SetString("50")
    -- the bound target as found, with the sample in the frame (the rule of 0.9.9a's L3: the owner's black screenshots)
    left, flush = 0, 0
    local n0 = captures
    local other = { GetName = function() return "_rt_another_addons" end }
    GSA1.LogState.dp.nextSample = 0
    stage_frame(4)
    stage_frame(4, other)
    GSA1.LogState.dp.nextSample = 0
    stage_frame(4, other)
    check(captures >= n0 + 1 and left == 0 and #stack == 0, "at the end of PostRender the bound target is what it was at its start: %d frames left another, %d pushes not popped, %d samples", left, #stack, captures - n0)
    -- the read-back fails: popped all the same, one error line
    local ce = render.CapturePixels
    render.CapturePixels = function() error("a test's capture error") end
    GSA1.LogState.dp.nextSample = 0
    left = 0
    stage_frame(4, other)
    render.CapturePixels = ce
    local errs = lines("error")
    check(left == 0 and #stack == 0 and #errs >= 1 and string.find(errs[#errs], "a test's capture error", 1, true) ~= nil, "a read-back that fails: the target popped all the same, one error line (%s)", errs[#errs] or "-")
    -- its box, and the log's
    local c0 = captures
    behind:SetString("0")
    got = {}
    run(23, 4)
    check(captures == c0, "gsa1_log_behind 0: no read-back (%d)", captures - c0)
    st = lines("stages")
    check(string.find(st[#st] or "", "no sample", 1, true) ~= nil and #lines("drawpath") >= 1, "the lines stay, the stages line says so: %s", st[#st] or "-")
    behind:SetString("1")
    GSA1.cv.log:SetString("0")
    got = {}
    GSA1.LogState.dp.nextSample = 0
    run(12, 4)
    check(captures == c0, "gsa1_log 0: no read-back (%d)", captures - c0)
    GSA1.cv.log:SetString("1")
    GSA1.Followers = nil
    GSA1.DrawCounts = nil
    render.CapturePixels, render.PushRenderTarget, render.PopRenderTarget = capture0, push0, pop0
    GSA1.Log = real_log
end

-- 0.9.9c: G-SA1's garbage number has a place that is not cut (the verifier of the stutter study: with the sun shadow's field in the perf line 363 of 412 windows lost it), and one "gc" line per
-- cycle of the Lua collector, so the next stutter question reads from the log
do
    local got = {}
    local real_log = GSA1.Log
    GSA1.Log = function(kind, fmt, ...)
        local okf, text = pcall(string.format, fmt, ...)
        got[#got + 1] = { kind = kind, text = okf and text or tostring(fmt) }
        return real_log(kind, fmt, ...)
    end
    local function lines(kind)
        local out = {}
        for _, l in ipairs(got) do if l.kind == kind then out[#out + 1] = l.text end end
        return out
    end
    -- the perf line, as long as the owner's at 5 followers with the sun shadow on, a menu open
    local C0, GM0, VL0 = GSA1.Char, GSA1.GcMeter, GSA1.ViewsLine
    GSA1.Char = { id = 1, title = "Sonic", state = { mode = 4, action = 14, ground = true, pairs = 1, x = 1, y = 2, z = 3, draws = 40, sprites = 15, blend_layers = 0.21 }, triangles = 2971,
                  batches = { count = 26 }, blendedBatches = 6, spriteBatches = 2, alpha = 0.5, drawPos = Vector(1, 2, 3) }
    local FIELD = "Lua garbage 262 KB per frame (all of the game's Lua: the median of 475 frames without a collector free, 83 with one; 14.1 MB/s), of it G-SA1's hooks 77.25 KB (29.5 %: "
        .. "PostDrawOpaqueRenderables / gsa1_sunshadow 38.31, Think / gsa1_tick 14.80, Draw / the character 5.10; 1 hook samples disturbed by the collector, 143 hooks measured; a menu open in "
        .. "562 frames: its pages are not measured)"
    GSA1.GcMeter = { TakeField = function() return FIELD end, Frame = function() end }
    GSA1.ViewsLine = function() return "main 1, depth pass 1, shadow depth 0, water 1, depth after the opaque pass 0, the Faces page's close-up 1, sun shadow 1" end
    local trN = 1000
    GSA1.SunShadowTraces = function()
        trN = trN + 36
        return trN
    end
    local V = GSA1.LogState.views
    got = {}
    for _ = 1, 660 do
        V.frames, V.so, V.sb, V.mo, V.mb, V.soo = 10, 28, 18, 3, 2, 10
        GSA1.HitchAdd("SunShadow", 0.0003)
        GSA1.HitchAdd("FollowerShadow", 0.0003)
        GSA1.HitchAdd("Followers", 0.0007)
        GSA1.HitchAdd("FollowerDraw", 0.0003)
        think(1 / 60)
    end
    GSA1.LogFlush()
    local perf
    for l in string.gmatch(M.files[LOG] or "", "[^\n]*") do
        if string.find(l, " perf ", 1, true) and string.find(l, "sun shadow 0.30 ms per frame", 1, true) then perf = l end
    end
    check(perf and #perf > 830 and string.find(perf, "of it G-SA1's hooks 77.25 KB", 1, true) ~= nil and string.find(perf, "PostDrawOpaqueRenderables / gsa1_sunshadow 38.31", 1, true) ~= nil and
        string.find(perf, "its pages are not measured)", 1, true) ~= nil and string.sub(perf, -4) ~= " ...", "the perf line with the sun shadow's field keeps G-SA1's garbage number, its hooks, its end (%d characters)", perf and #perf or 0)
    check(perf and #perf < 1800, "and it stays well inside its new limit of 2000 (%d characters)", perf and #perf or 0)
    check(perf and string.find(perf, "sun shadow 0.30 ms per frame, ", 1, true) ~= nil and string.find(perf, " traces per frame", 1, true) ~= nil, "the sun shadow's field has its traces per frame")
    -- its number: that window's traces over its frames, each window from its own start, the first one too (099c's second verifier: the first read 0.0), and nothing from before it
    do
        local trs = 12345
        GSA1.SunShadowTraces = function() return trs end
        GSA1.LogState.win, GSA1.LogState.sunTraces0 = nil, nil
        got = {}
        for _ = 1, 1900 do
            V.frames, V.so, V.sb, V.mo, V.mb, V.soo = 10, 28, 18, 3, 2, 10
            GSA1.HitchAdd("SunShadow", 0.0003)
            trs = trs + 5
            think(1 / 60)
        end
        local vals = {}
        for _, l in ipairs(lines("perf")) do
            local v = string.match(l, "([%d.]+) traces per frame")
            if v then vals[#vals + 1] = tonumber(v) end
        end
        local good = #vals >= 3
        for _, v in ipairs(vals) do if v < 4.9 or v > 5.1 then good = false end end
        check(good, "the traces per frame: the true number in every window, the first too (%s)", table.concat(vals, ", "))
        -- a window that began with no such count has no field, rather than a number from nothing
        GSA1.SunShadowTraces = nil
        GSA1.LogState.win, GSA1.LogState.sunTraces0 = nil, nil
        think(1 / 60)
        GSA1.SunShadowTraces = function() return trs end
        got = {}
        for _ = 1, 660 do
            V.frames, V.so, V.sb, V.mo, V.mb, V.soo = 10, 28, 18, 3, 2, 10
            GSA1.HitchAdd("SunShadow", 0.0003)
            trs = trs + 5
            think(1 / 60)
        end
        local first = lines("perf")[1] or ""
        check(string.find(first, "sun shadow 0.30 ms per frame", 1, true) ~= nil and string.find(first, " traces per frame", 1, true) == nil, "a window begun with no count of them: no number")
    end
    GSA1.SunShadowTraces = nil
    GSA1.Log("msg", "%s", string.rep("x", 900))
    GSA1.LogFlush()
    check(string.find(M.files[LOG] or "", string.rep("x", 800) .. " ...", 1, true) ~= nil and not string.find(M.files[LOG] or "", string.rep("x", 801), 1, true), "any other line is still cut at 800")
    GSA1.Char, GSA1.GcMeter, GSA1.ViewsLine = C0, GM0, VL0

    -- the collector's cycles, from a sawtooth as the owner's logs show it. A frame of 16.7 ms; 200 KB a frame; the stall in a frame where the heap still grows; the fall starts 0.2 s later, 2 s long
    local function fresh()
        local G = GSA1.LogState.gcs
        G.state, G.top, G.topPlay, G.floor, G.floorAt, G.fallAt, G.stall, G.m0, G.m1, G.mAt, G.play, G.prevTop = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -1
        G.paused, G.pauseSince, G.cut, G.lostOne, G.n, G.lines, G.lost, G.stallMin, G.stallMax, G.periodMin, G.periodMax, G.periodN, G.topMax = false, false, false, false, 0, 0, 0, 0, 0, 0, 0, 0, 0
        G.pauseAt, G.suspect = -1000, false
        return G
    end
    local clock, heap = 1000, 400 * 1024
    local function feed(dt, counted)
        clock = clock + dt
        GSA1.LogGc(clock, dt, heap, counted ~= false)
    end
    -- grow to the top (MB), the stall there, 12 frames more of growth, then the fall to the floor over 120 frames with some frames growing, then 200 frames of growth
    local function cycle(topMB, floorMB, stallS)
        while heap < topMB * 1024 do
            heap = heap + 200
            feed(1 / 60)
        end
        heap = heap + 160
        feed(stallS)
        for _ = 1, 12 do
            heap = heap + 200
            feed(1 / 60)
        end
        local start = heap
        for i = 1, 120 do
            heap = start + (floorMB * 1024 - start) * i / 120 + (i % 7 == 0 and 300 or 0)
            feed(1 / 60)
        end
        for _ = 1, 200 do
            heap = heap + 200
            feed(1 / 60)
        end
    end
    local G = fresh()
    got = {}
    cycle(825, 403, 0.123)
    cycle(788, 403, 0.113)
    cycle(838, 410, 0.143)
    local gc = lines("gc")
    check(#gc == 3, "one gc line per cycle (%d in 3)", #gc)
    local function num(text, pat) return tonumber(string.match(text or "", pat) or "") end
    local t1, f1, s1 = num(gc[1], "top ([%d.]+) MB"), num(gc[1], "floor ([%d.]+) MB"), num(gc[1], "stall (%d+) ms")
    check(t1 and t1 >= 825 and t1 < 828 and f1 and f1 >= 403 and f1 < 404 and s1 == 123, "the top (the highest reading), the floor (the lowest after it), the stall: %s", gc[1] or "-")
    check(string.find(gc[1] or "", "period not known", 1, true) ~= nil, "the first cycle has no period: %s", gc[1] or "-")
    local p2 = num(gc[2], "period ([%d.]+) s")
    -- from 788's top back: (top2 - floor2 of the first) / 200 KB a frame, in frames of 1/60 s, plus the fall and the stall's own time
    check(p2 and p2 > 30 and p2 < 40 and num(gc[2], "stall (%d+) ms") == 113 and num(gc[3], "stall (%d+) ms") == 143, "the period between two tops, in seconds of play (%s), each with its own stall", tostring(p2))
    check(num(gc[1], "%(([%d.]+) MB freed") and num(gc[1], "freed in ([%d.]+) s") and num(gc[1], "freed in ([%d.]+) s") < 3, "how much it freed and in what time: %s", gc[1] or "-")
    -- a top must not be read from the last reading before a pause
    got = {}
    G = fresh()
    clock, heap = 2000, 400 * 1024
    cycle(800, 400, 0.120)
    for _ = 1, 400 do
        heap = heap + 200
        feed(1 / 60)
    end
    local beforePause = heap
    for _ = 1, 200 do feed(1 / 60, false) end
    heap = 410 * 1024
    feed(1 / 60)
    for _ = 1, 60 do
        heap = heap - 1000
        feed(1 / 60)
    end
    for _ = 1, 200 do
        heap = heap + 200
        feed(1 / 60)
    end
    gc = lines("gc")
    local false1 = false
    for _, l in ipairs(gc) do if num(l, "top ([%d.]+) MB") and math.abs(num(l, "top ([%d.]+) MB") - beforePause / 1024) < 1 then false1 = true end end
    check(#gc == 1 and not false1 and G.lost == 1, "the heap fell across a pause: no line, the last reading before the pause is no top (%d lines, %d lost)", #gc, G.lost)
    cycle(790, 400, 0.118)
    gc = lines("gc")
    check(#gc == 2 and string.find(gc[2] or "", "period not known", 1, true) ~= nil and num(gc[2], "top ([%d.]+) MB") >= 790, "the next cycle's top is real, its period not known: a cycle was missed between (%s)", gc[2] or "-")
    -- a short pause in the growth, nothing fell: the top stands, the period is play time and says so
    cycle(800, 400, 0.120)
    got = {}
    while heap < 600 * 1024 do
        heap = heap + 200
        feed(1 / 60)
    end
    for _ = 1, 300 do feed(1 / 60, false) end
    cycle(800, 400, 0.121)
    gc = lines("gc")
    local p3 = num(gc[1], "period ([%d.]+) s")
    check(#gc == 1 and p3 and p3 > 30 and p3 < 40 and string.find(gc[1], "with a pause", 1, true) ~= nil and num(gc[1], "stall (%d+) ms") == 121, "a pause in the growth: the top stands, the period is the seconds of play, \"with a pause\" (%s)", gc[1] or "-")
    -- a pause in the fall: the top and the stall stand, the floor says so
    got = {}
    while heap < 800 * 1024 do
        heap = heap + 200
        feed(1 / 60)
    end
    heap = heap + 160
    feed(0.122)
    for i = 1, 30 do
        heap = heap - 3000
        feed(1 / 60)
    end
    for _ = 1, 60 do feed(1 / 60, false) end
    -- (the rest of the fall after the pause is read as this cycle's, not as one of its own)
    for i = 1, 60 do
        heap = heap - 5000
        feed(1 / 60)
    end
    for _ = 1, 400 do
        heap = heap + 200
        feed(1 / 60)
    end
    gc = lines("gc")
    check(#gc == 1 and string.find(gc[1], "or lower", 1, true) ~= nil and num(gc[1], "stall (%d+) ms") == 122 and num(gc[1], "top ([%d.]+) MB") >= 800 and num(gc[1], "floor ([%d.]+) MB") < 420,
        "a pause in the fall: one line, the top and the stall stand, the floor read to its end and marked (%s)", gc[1] or "-")
    -- a pause right before the fall: the stall may have been in it, the line says so
    got = {}
    while heap < 800 * 1024 do
        heap = heap + 200
        feed(1 / 60)
    end
    for _ = 1, 30 do feed(1 / 60, false) end
    for _ = 1, 20 do
        heap = heap + 200
        feed(1 / 60)
    end
    for i = 1, 90 do
        heap = heap - 4000
        feed(1 / 60)
    end
    for _ = 1, 400 do
        heap = heap + 200
        feed(1 / 60)
    end
    gc = lines("gc")
    check(#gc == 1 and string.find(gc[1], "stall not seen", 1, true) ~= nil, "a pause just before the fall: the stall is \"not seen\", no 17 ms frame in its place (%s)", gc[1] or "-")
    -- 099c's verifier, fail 6: a top must not be read from the last reading before a pause, however small the first step down after it
    do
        local function to(mb)
            while heap < mb * 1024 do
                heap = heap + 200
                feed(1 / 60)
            end
        end
        -- the fall itself, from the heap now, then the growth that closes the floor
        local function falls(mb)
            local start = heap
            for i = 1, 120 do
                heap = start + (mb * 1024 - start) * i / 120
                feed(1 / 60)
            end
            for _ = 1, 200 do
                heap = heap + 200
                feed(1 / 60)
            end
        end
        local function pause(n) for _ = 1, n do feed(1 / 60, false) end end
        local function tops()
            local t = {}
            for _, l in ipairs(lines("gc")) do t[#t + 1] = string.format("%.1f", num(l, "top ([%d.]+) MB") or -1) end
            return table.concat(t, " ")
        end
        -- the true top inside the pause; the first reading after it 5 MB under the last before it, then the fall: no fall across the pause by the 8 MB rule on that first reading
        got = {}
        G = fresh()
        clock, heap = 7000, 400 * 1024
        to(700)
        pause(3600)
        heap = heap - 5 * 1024
        feed(1 / 60)
        heap = heap - 3 * 1024
        feed(1 / 60)
        heap = heap - 4 * 1024
        feed(1 / 60)
        falls(390)
        check(#lines("gc") == 0 and G.lost == 1, "the top in a pause, the first reading 5 MB under the last before it: no line, it counts as lost (%d lines: %s; %d lost)", #lines("gc"), tops(), G.lost)
        -- the next cycle is real, and has no period
        got = {}
        cycle(800, 400, 0.12)
        gc = lines("gc")
        check(#gc == 1 and (num(gc[1], "top ([%d.]+) MB") or 0) >= 800 and string.find(gc[1], "period not known", 1, true) ~= nil, "after it a real top, its period not known (%s)", gc[1] or "-")
        -- slow readings under the last one before the pause, for seconds, then the fall: the same
        got = {}
        G = fresh()
        clock, heap = 8000, 400 * 1024
        to(700)
        pause(600)
        heap = heap - 1024
        for _ = 1, 300 do feed(1 / 60) end
        falls(380)
        check(#lines("gc") == 0 and G.lost == 1, "the heap stays under the last reading before a pause for 5 s, then falls: no line (%d lines: %s; %d lost)", #lines("gc"), tops(), G.lost)
        -- the very same reading after the pause is no sign of life either
        got = {}
        G = fresh()
        clock, heap = 8500, 400 * 1024
        to(700)
        pause(600)
        for _ = 1, 180 do feed(1 / 60) end
        falls(380)
        check(#lines("gc") == 0 and G.lost == 1, "the same reading after a pause for 3 s, then the fall: no line (%d lines: %s; %d lost)", #lines("gc"), tops(), G.lost)
        -- the first reading after the pause over the last before it, and the heap already falling from a top inside the pause: that first reading is no top either
        got = {}
        G = fresh()
        clock, heap = 8700, 400 * 1024
        to(700)
        pause(600)
        heap = 755 * 1024
        feed(1 / 60)
        heap = heap - 2048
        feed(1 / 60)
        falls(380)
        check(#lines("gc") == 0 and G.lost == 1, "the first reading after a pause over the last before it, then the fall: no line (%d lines: %s; %d lost)", #lines("gc"), tops(), G.lost)
        -- back over the last reading before the pause: a top read in play, with the pause said
        got = {}
        G = fresh()
        clock, heap = 9000, 400 * 1024
        cycle(800, 400, 0.12)
        got = {}
        to(700)
        pause(600)
        heap = heap - 1024
        feed(1 / 60)
        to(760)
        heap = heap + 160
        feed(0.125)
        for _ = 1, 30 do
            heap = heap + 200
            feed(1 / 60)
        end
        falls(380)
        gc = lines("gc")
        check(#gc == 1 and (num(gc[1], "top ([%d.]+) MB") or 0) >= 760 and num(gc[1], "stall (%d+) ms") == 125 and string.find(gc[1], "with a pause", 1, true) ~= nil and G.lost == 0,
            "the heap passes the last reading before a pause: that top is real, the pause said (%s)", gc[1] or "-")
        -- a pause that is over: its mark does not outlive the cycle
        got = {}
        cycle(800, 400, 0.12)
        gc = lines("gc")
        check(#gc == 1 and G.lost == 0 and string.find(gc[1], "with a pause", 1, true) == nil, "the next cycle has no pause in it (%s)", gc[1] or "-")
        -- gsa1_log 0 over a cycle, and on again: those frames are not read, so they count as a pause
        got = {}
        G = fresh()
        clock, heap = 10000, 400 * 1024
        cycle(800, 400, 0.12)
        got = {}
        to(700)
        GSA1.cv.log:SetString("0")
        to(800)
        falls(400)
        GSA1.cv.log:SetString("1")
        to(460)
        for _ = 1, 30 do feed(1 / 60) end
        to(800)
        heap = heap + 160
        feed(0.125)
        for _ = 1, 30 do
            heap = heap + 200
            feed(1 / 60)
        end
        falls(380)
        gc = lines("gc")
        check(#gc == 1 and (num(gc[1], "top ([%d.]+) MB") or 0) >= 800 and string.find(gc[1], "period not known", 1, true) ~= nil and G.lost == 1,
            "gsa1_log 0 then 1 across a cycle: no line from a top before it, the next cycle's is real, its period not known (%d lines: %s; %d lost)", #gc, tops(), G.lost)
        -- gsa1_log 0 then 1 in the growth: the same as a pause
        got = {}
        G = fresh()
        clock, heap = 11000, 400 * 1024
        to(600)
        GSA1.cv.log:SetString("0")
        for _ = 1, 60 do feed(1 / 60) end
        GSA1.cv.log:SetString("1")
        heap = heap - 2048
        for _ = 1, 60 do feed(1 / 60) end
        falls(300)
        check(#lines("gc") == 0 and G.lost == 1, "gsa1_log 0 then 1 just before the fall: the last reading before it is no top (%d lines: %s; %d lost)", #lines("gc"), tops(), G.lost)
    end
    -- 099c's second verifier: a session's first reading can already be on the way down (cl_hitch.lua never counts a session's first frame, the collector may be sweeping after the load): no top from it
    do
        local function grow(from, to_, seconds)
            local n = math.floor(seconds * 60)
            for i = 1, n do
                heap = (from + (to_ - from) * i / n) * 1024
                feed(1 / 60)
            end
        end
        got = {}
        G = fresh()
        clock, heap = 12000, 900 * 1024
        for _ = 1, 30 do feed(1 / 60, false) end
        grow(620, 400, 2)
        grow(400, 460, 10)
        check(#lines("gc") == 0 and G.lost == 1, "the session's first readings falling, after its first uncounted frames: no line, it counts as lost (%d lines: %s; %d lost)", #lines("gc"), lines("gc")[1] or "-", G.lost)
        got = {}
        G = fresh()
        grow(620, 400, 2)
        grow(400, 460, 10)
        check(#lines("gc") == 0 and G.lost == 1, "the same with no uncounted frame before it (%d lines, %d lost)", #lines("gc"), G.lost)
        got = {}
        G = fresh()
        GSA1.cv.log:SetString("0")
        heap = 500 * 1024
        for _ = 1, 30 do feed(1 / 60) end
        GSA1.cv.log:SetString("1")
        grow(480, 300, 2)
        grow(300, 360, 10)
        check(#lines("gc") == 0 and G.lost == 1, "gsa1_log coming on in a fall, off since the session began: no line (%d lines: %s; %d lost)", #lines("gc"), lines("gc")[1] or "-", G.lost)
        -- a first reading that the next one passes: the top is real, as ever
        got = {}
        G = fresh()
        grow(400, 800, 30)
        grow(800, 400, 2)
        grow(400, 460, 10)
        check(#lines("gc") == 1 and G.lost == 0 and (num(lines("gc")[1], "top ([%d.]+) MB") or 0) >= 799, "a session that starts growing: its first top stands (%s)", lines("gc")[1] or "-")
        -- a cycle closed with a mark left on it does not hand the mark on: a fall right after that close, with no rise in between, is a cycle read
        got = {}
        G = fresh()
        heap = 400 * 1024
        grow(400, 700, 30)
        for _ = 1, 60 do feed(1 / 60, false) end
        grow(700, 300, 2)
        grow(300, 300, 9)
        local lost1 = G.lost
        grow(300, 200, 2)
        grow(200, 240, 10)
        check(lost1 == 1 and #lines("gc") == 1 and (num(lines("gc")[1], "top ([%d.]+) MB") or 0) >= 299, "the mark ends with its cycle (%d lost; %s)", lost1, lines("gc")[1] or "no line")
        -- the fall that stays flat: its line comes after GC_SETTLE_S, not at the next rise
        got = {}
        G = fresh()
        heap = 400 * 1024
        grow(400, 800, 30)
        grow(800, 400, 2)
        grow(400, 400, 9)
        check(#lines("gc") == 1, "a floor that stays flat closes after 8 s (%d lines)", #lines("gc"))
        -- the top is the last reading at the highest value: a plateau counts to its end
        got = {}
        G = fresh()
        heap = 400 * 1024
        grow(400, 800, 30)
        grow(800, 400, 2)
        grow(400, 800, 30)
        grow(800, 800, 10)
        grow(800, 400, 2)
        grow(400, 460, 10)
        local p4 = num(lines("gc")[2] or "", "period ([%d.]+) s")
        check(p4 and p4 > 41 and p4 < 43, "a plateau at the top: the period runs to its end (%s)", tostring(p4))
        -- a dip of less than GC_FALL_SHARE of a large heap is no fall: the top stays
        got = {}
        G = fresh()
        heap = 400 * 1024
        grow(400, 2000, 60)
        grow(2000, 1990, 0.5)
        grow(1990, 1990, 9)
        grow(1990, 1000, 2)
        grow(1000, 1060, 10)
        check(#lines("gc") == 1 and (num(lines("gc")[1], "top ([%d.]+) MB") or 0) >= 1999, "a dip under 1 %% of a heap of 2 GB is no fall: the top is the true one (%s)", lines("gc")[1] or "no line")
        -- a free of more than GC_CYCLE_KB and less than GC_CYCLE_SHARE of the heap is no cycle
        got = {}
        G = fresh()
        heap = 400 * 1024
        grow(400, 1000, 30)
        grow(1000, 950, 2)
        grow(950, 1000, 10)
        check(#lines("gc") == 0 and G.n == 0, "a free of 50 MB out of 1000 is no cycle (%d lines)", #lines("gc"))
    end
    -- small frees are no cycle
    got = {}
    G = fresh()
    clock, heap = 3000, 500 * 1024
    for _ = 1, 100 do
        heap = heap + 200
        feed(1 / 60)
    end
    heap = heap - 9000
    feed(1 / 60)
    for _ = 1, 300 do
        heap = heap + 200
        feed(1 / 60)
    end
    check(#lines("gc") == 0 and G.lost == 0, "a free of 9 MB is no cycle (%d lines)", #lines("gc"))
    -- the line cap: at most 10 % of the session's 4000, the rest counted
    got = {}
    G = fresh()
    clock, heap = 4000, 400 * 1024
    local lines0 = GSA1.LogState.lines
    GSA1.LogState.lines = 0
    for _ = 1, GSA1.LOG_GC_LINES_MAX + 25 do cycle(420, 360, 0.05) end
    check(#lines("gc") == GSA1.LOG_GC_LINES_MAX and G.n == GSA1.LOG_GC_LINES_MAX + 25 and GSA1.LOG_GC_LINES_MAX <= GSA1.LOG_MAX_LINES / 10, "at most %d gc lines in a session (%d cycles counted, %d lines), 10 %% of the line cap", GSA1.LOG_GC_LINES_MAX, G.n, #lines("gc"))
    GSA1.LogState.lines = lines0
    -- nothing per frame: no table, no string, between two lines
    G = fresh()
    clock, heap = 5000, 100 * 1024
    feed(1 / 60)
    GSA1.Log = real_log
    local jitWas = jit and jit.status and jit.status()
    if jit and jit.off then jit.off() jit.flush() end
    collectgarbage("collect")
    collectgarbage("stop")
    local h0 = heap
    local k0 = collectgarbage("count")
    for _ = 1, 3000 do
        h0 = h0 + 1
        clock = clock + 1 / 60
        GSA1.LogGc(clock, 1 / 60, h0, true)
    end
    local kb = collectgarbage("count") - k0
    collectgarbage("restart")
    if jit and jit.on and jitWas then jit.on() end
    check(kb * 1024 / 3000 < 1, "no garbage per frame: %.2f bytes in a frame with no line", kb * 1024 / 3000)
    GSA1.Log = function(kind, fmt, ...)
        local okf, text = pcall(string.format, fmt, ...)
        got[#got + 1] = { kind = kind, text = okf and text or tostring(fmt) }
        return real_log(kind, fmt, ...)
    end
    -- off with the log
    GSA1.cv.log:SetString("0")
    got = {}
    G = fresh()
    clock, heap = 6000, 400 * 1024
    cycle(600, 300, 0.1)
    check(#lines("gc") == 0 and G.n == 0, "gsa1_log 0: no line, nothing counted")
    GSA1.cv.log:SetString("1")
    -- through the hitch logger's own frame: the heap it reads, its idea of a pause
    got = {}
    G = fresh()
    local saved = collectgarbage
    local hh = 500 * 1024
    collectgarbage = function(what) if what == "count" then return hh end return saved(what) end
    think(1 / 60)
    think(1 / 60)
    for _ = 1, 60 do
        hh = hh + 200
        think(1 / 60)
    end
    for i = 1, 60 do
        hh = hh - 4000
        think(1 / 60)
    end
    for _ = 1, 200 do
        hh = hh + 200
        think(1 / 60)
    end
    collectgarbage = saved
    gc = lines("gc")
    check(#gc == 1 and num(gc[1], "top ([%d.]+) MB") >= 500 and num(gc[1], "floor ([%d.]+) MB") < 300, "cl_hitch.lua hands every frame's heap over (%s)", gc[1] or "-")
    -- and its idea of a pause: a frame with the menu or without the focus is not counted, nor is the one after it
    do
        local realGc, seen = GSA1.LogGc, {}
        GSA1.LogGc = function(now, dt, h, counted)
            seen[#seen + 1] = counted
            return realGc(now, dt, h, counted)
        end
        think(1 / 60)
        think(1 / 60)
        local before = seen[#seen]
        M.ui = true
        think(1 / 60)
        local inMenu = seen[#seen]
        M.ui = false
        think(1 / 60)
        local afterMenu = seen[#seen]
        think(1 / 60)
        local later = seen[#seen]
        M.focus = false
        think(1 / 60)
        local noFocus = seen[#seen]
        M.focus = true
        think(1 / 60)
        think(1 / 60)
        GSA1.LogGc = realGc
        check(before == true and inMenu == false and afterMenu == false and later == true and noFocus == false, "cl_hitch.lua's counted: a playing frame yes, in the menu no, the frame after it no, then yes, without the focus no (%s %s %s %s %s)",
            tostring(before), tostring(inMenu), tostring(afterMenu), tostring(later), tostring(noFocus))
    end
    -- the summary
    G.lost = 2
    GSA1.LogState.summary = false
    GSA1.LogSummary("0.9.9c test")
    local sum = lines("summary")
    local lc
    for _, l in ipairs(sum) do if string.find(l, "Lua collector:", 1, true) then lc = l end end
    if not lc then
        GSA1.LogFlush()
        for l in string.gmatch(M.files[LOG] or "", "[^\n]*") do if string.find(l, "Lua collector:", 1, true) then lc = l end end
    end
    check(lc and string.find(lc, "1 cycles read from the frames", 1, true) ~= nil and string.find(lc, "2 fell across a pause", 1, true) ~= nil, "the summary counts them (%s)", lc or "no line")
    GSA1.Log = real_log
end

print(string.format("\n%d checks, %d failed", M.checks, M.fails))
if arg[3] == "dump" then
    host_write("---- the log ----\n" .. (M.files[OLD] or "") .. (M.files[LOG] or "") .. "---- end ----\n")
end
return M.fails == 0
