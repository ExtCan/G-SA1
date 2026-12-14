-- feat_emotelines_real.lua: run by feat_emotelines_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open
-- through tests/luajit_base.hpp); never by lua_host with tests/lua_mock.lua. G-SA1 1.0.0-beta2, lane b2-wheel (sadc docs/research/emotes_ev.md 16.3.5-16.3.7,
-- 16.6 H5 with RY.7). Globals from the test: EMOTELINES = { gdi, wheel_sh (the addon's feat/sh_wheel.lua), wheel_cl (feat/cl_wheel.lua) }, host_write,
-- host_read, host_load, host_sleep, host_now. Returns checks, fails.
-- NO LINE OF THE GAME'S TEXT LEAVES MEMORY: this script prints, writes and returns only counts, lengths and numbers; the lines it reads are compared in
-- memory and dropped.
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
local ELL = "\226\128\166"                -- U+2026
local function cps(s)                      -- UTF-8 code points
    local n = 0
    for i = 1, #s do
        local b = string.byte(s, i)
        if b < 0x80 or b >= 0xC0 then n = n + 1 end
    end
    return n
end
local function valid_utf8(s)
    local i, n = 1, #s
    while i <= n do
        local b = string.byte(s, i)
        local k = b < 0x80 and 0 or (b >= 0xC2 and b < 0xE0) and 1 or (b >= 0xE0 and b < 0xF0) and 2 or (b >= 0xF0 and b < 0xF5) and 3 or -1
        if k < 0 then return false end
        for j = 1, k do
            local c = string.byte(s, i + j)
            if not c or c < 0x80 or c >= 0xC0 then return false end
        end
        if b < 0x20 and b ~= 10 then return false end
        i = i + k + 1
    end
    return true
end

-- 1. the module's functions (beta 1b2's module has none of them: the negative control fails here)
local fns = type(gsa1) == "table" and type(gsa1.EmoteLinesLoad) == "function" and type(gsa1.EmoteLines) == "function" and
    type(gsa1.EmoteLine) == "function" and type(gsa1.EmoteLinesInfo) == "function"
local E = gsa1 and gsa1.EMOTE or {}
check(fns and gsa1.FEATURES and gsa1.FEATURES.emote == 5 and E.LINES_ENGLISH == 1 and E.LINES_GERMAN == 4 and E.LINE_NEXT == 2 and
    E.LINE_AS_STARTS == 1 and E.LINE_SHORT_MAX == 28,
    "gsa1 in Garry's Mod's LuaJIT %s: the module %s's own EmoteLinesLoad, EmoteLines, EmoteLine, EmoteLinesInfo, feature \"emote\" %s, "
    .. "gsa1.EMOTE.LINES_* / LINE_*", tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION), tostring(gsa1 and gsa1.FEATURES and gsa1.FEATURES.emote))
if not fns then return checks, fails end
local r1, m1, c1 = gsa1.EmoteLinesLoad(3)
check(r1 == nil and c1 == "not_ready", "before the disc: EmoteLinesLoad(3) -> nil, %s", tostring(c1))
if (EMOTELINES.gdi or "") == "" then
    info("no disc (--gdi / SA1_TEST_GDI): the behaviour part is skipped")
    return checks, fails
end

-- 2. the disc
gsa1.Init()
local st, smsg = "loading", ""
for _ = 1, 120000 do
    st, smsg = gsa1.InitPoll()
    if st ~= "loading" then break end
    host_sleep(1)
end
if not check(st == "ready", "the disc through gsa1.Init / InitPoll: %s %s", tostring(st), tostring(smsg)) then return checks, fails end

-- 3. before and after a load (EV0003, the owner's example)
local b0, _, bc0 = gsa1.EmoteLines(3)
local bl, _, blc = gsa1.EmoteLine(3, 1, 0)
local ld = gsa1.EmoteLinesLoad(3)
local n3
local t0 = host_now()
repeat
    local n, _, code = gsa1.EmoteLines(3)
    if type(n) == "number" then n3 = n elseif code ~= "not_loaded" then break end
    host_sleep(2)
until n3 or host_now() - t0 > 10
local ms = (host_now() - t0) * 1000
check(b0 == nil and bc0 == "not_loaded" and bl == nil and blc == "not_loaded" and ld == true and type(n3) == "number" and n3 > 0,
    "EV0003 before a load: EmoteLines -> %s, EmoteLine -> %s; EmoteLinesLoad -> %s at once; %s lines after %.0f ms on the module's lines loader",
    tostring(bc0), tostring(blc), tostring(ld), tostring(n3), ms)
-- every line of EV0003 in the four languages: valid UTF-8, the short form at most 28 characters and cut at a word end
local nl, bad, cut, whole = 0, 0, 0, 0
for lang = 1, 4 do
    for i = 0, (n3 or 0) - 1 do
        local full, short = gsa1.EmoteLine(3, lang, i)
        nl = nl + 1
        if type(full) ~= "string" or full == "" or type(short) ~= "string" or not valid_utf8(full) or not valid_utf8(short) then
            bad = bad + 1
        else
            local joined = string.gsub(full, "\n", " ")
            if cps(short) > 28 then
                bad = bad + 1
            elseif cps(joined) <= 28 then
                if short ~= joined then bad = bad + 1 else whole = whole + 1 end
            else
                -- cut: "<a prefix of the line>..." and the line goes on with a space right after the prefix (a word end), unless one word
                -- is longer than the form itself
                local pre = string.sub(short, -#ELL) == ELL and string.sub(short, 1, #short - #ELL) or nil
                local nextc = pre and string.sub(joined, #pre + 1, #pre + 1)
                if not pre or string.sub(joined, 1, #pre) ~= pre or string.sub(pre, -1) == " " or
                    not (nextc == " " or not string.find(string.sub(joined, 1, #pre + 1), " ", 1, true)) then
                    bad = bad + 1
                else
                    cut = cut + 1
                end
            end
        end
    end
end
local l0, _, l0c = gsa1.EmoteLine(3, 0, 0)
local lx, _, lxc = gsa1.EmoteLine(3, 1, n3 or 0)
check(nl > 0 and bad == 0 and l0 == nil and l0c == "bad_argument" and lx == nil and lxc == "bad_argument",
    "EV0003's %d lines in English, French, Spanish and German: valid UTF-8 (\"\\n\" between rows); the short form at most 28 characters (%d whole, %d cut "
    .. "at a word end with an ellipsis, %d wrong); Japanese (0) -> %s; line %s -> %s", nl, whole, cut, bad, tostring(l0c), tostring(n3), tostring(lxc))
local inf = gsa1.EmoteLinesInfo(3)
check(type(inf) == "table" and inf.status == "loaded" and inf.lines == n3 and (inf.bytes or 0) > 0 and type(inf.dropped) == "table" and
    inf.dropped[1] == 0, "EmoteLinesInfo(3): %s, %s lines, %s bytes held, %s English bytes dropped", tostring(inf and inf.status),
    tostring(inf and inf.lines), tostring(inf and inf.bytes), tostring(inf and inf.dropped and inf.dropped[1]))

-- 4. the catalogue's line beside each cutscene animation (no disc read): the owner's example EV0003 #2 = line 0 "said next", #1 = line 4 "said as
-- it starts" (emotes_ev.md 16.3.3); every row's line below its cutscene's count
local list = gsa1.EmoteList(0)
local e6, e5, evs, rows, below, howsOK = nil, nil, {}, 0, 0, true
for i = 1, list and list.n or 0 do
    local e = list[i]
    if e.source == E.SOURCE_EVENT then
        rows = rows + 1
        if e.name == "ev0003_2" then e6 = e end
        if e.name == "ev0003_1" then e5 = e end
        if type(e.lines_by_event) ~= "table" or type(e.line) ~= "number" or type(e.line_how) ~= "number" then howsOK = false end
        for _, ev in ipairs(e.events or {}) do evs[ev] = true end
    end
end
check(e6 and e6.line == 0 and e6.line_how == E.LINE_NEXT and e5 and e5.line == 4 and e5.line_how == E.LINE_AS_STARTS and howsOK and rows > 0,
    "EmoteList(0): %d cutscene animations, each with line, line_how, lines_by_event; ev0003_2 line %s how %s (said next), ev0003_1 line %s how %s "
    .. "(said as it starts)", rows, tostring(e6 and e6.line), tostring(e6 and e6.line_how), tostring(e5 and e5.line), tostring(e5 and e5.line_how))

-- 5. THE ADDON'S OWN WHEEL on the real module: feat/sh_wheel.lua and feat/cl_wheel.lua with stand-ins for the Garry's Mod globals they touch at load,
-- the page's background reading of Sonic's cutscenes (W.LinesRead / W.LinesThink) and its self-check line in the session log
local logs, writes, cvs = {}, 0, {}
local noop = function() end
local function convar(name, default)
    local c = { name = name, v = tostring(default) }
    function c:GetString() return self.v end
    function c:GetInt() return math.floor(tonumber(self.v) or 0) end
    function c:GetFloat() return tonumber(self.v) or 0 end
    function c:GetBool() return (tonumber(self.v) or 0) ~= 0 end
    function c:SetString(v) self.v = tostring(v) end
    function c:SetBool(b) self.v = b and "1" or "0" end
    cvs[name] = c
    return c
end
math.Clamp = math.Clamp or function(v, lo, hi) return math.min(math.max(v, lo), hi) end
string.Trim = string.Trim or function(s) return (string.gsub(s, "^%s*(.-)%s*$", "%1")) end
SysTime, RealTime = host_now, host_now
hook = { Add = noop, Remove = noop, Run = noop }
cvars = { AddChangeCallback = noop }
concommand = { Add = noop }
file = { Read = function() return nil end, Write = function() writes = writes + 1 end, Append = function() writes = writes + 1 end, CreateDir = noop }
Color = function(r, g, b, a) return { r = r, g = g, b = b, a = a or 255 } end
vgui = { CursorVisible = function() return false end }
gui = { IsGameUIVisible = function() return false end }
input = {}
LocalPlayer = function() return nil end
IsValid = function(x) return x ~= nil end
GetConVar = function(n) return cvs[n] end
RunConsoleCommand = function(n, v) if cvs[n] then cvs[n]:SetString(v) end end
GSA1 = {
    CHARACTERS = { { kind = 0, name = "sonic", title = "Sonic" }, { kind = 2, name = "tails", title = "Tails" } },
    ConVar = function(name, default) return convar(name, default) end,
    HasFeature = function(f, v) return gsa1.FEATURES ~= nil and (tonumber(gsa1.FEATURES[f]) or 0) >= v end,
    Log = function(cat, fmt, ...) logs[#logs + 1] = tostring(cat) .. " " .. string.format(fmt, ...) end,
    AddMenuPage = noop,
    mod = true,
}
local okW, errW = pcall(function()
    host_load(host_read(EMOTELINES.wheel_sh), "gsa1/feat/sh_wheel.lua")()
    host_load(host_read(EMOTELINES.wheel_cl), "gsa1/feat/cl_wheel.lua")()
end)
local W = GSA1.Wheel
if not check(okW and W and W.LinesRead and W.LinesThink, "the addon's feat/sh_wheel.lua and feat/cl_wheel.lua load on the real module (%s)", tostring(errW)) then
    return checks, fails
end
local asked = W.LinesRead("sonic")
local R = W.linesRead
t0 = host_now()
while R and not R.done and host_now() - t0 < 60 do
    W.LinesThink(host_now())
    host_sleep(5)
end
local read, with, pending, refused = W.LinesCount(R)
local line
for _, l in ipairs(logs) do
    if string.find(l, "cutscene lines:", 1, true) then line = l end
end
local n, m, dropped = nil, nil, nil
if line then n, m, dropped = string.match(line, "^emote cutscene lines: (%d+) of (%d+) cutscenes read for Sonic %(English%), (%d+) bytes dropped$") end
check(R and R.done and asked > 0 and line ~= nil and tonumber(n) == read and tonumber(m) == with and read == with and with > 0 and
    tonumber(dropped) == 0 and pending == 0 and #refused == 0,
    "the wheel's background reading of Sonic's cutscenes on the real module: %d asked, done in %.1f s; the session log's self-check line \"%s\"",
    asked, host_now() - t0, tostring(line))
-- the page's words on the real lines: the Cutscene list's label of EV0003, the Line column of ev0003_2 in EV0003 with its how word
local cs3
for _, cs in ipairs(W.EvCutscenes(W.ListOf("sonic"))) do
    if cs.event == 3 then cs3 = cs end
end
local label = cs3 and W.EvComboLabel(cs3, "sonic") or ""
local q = string.find(label, ' - "', 1, true)
local short3 = q and string.sub(label, q + 4, -2) or ""
local rowShort, words = "", nil
for i = 1, W.ListOf("sonic").n do
    local e = W.ListOf("sonic")[i]
    if e.name == "ev0003_2" then rowShort, words = W.RowLine(e, 3) end
end
local _, real0short = gsa1.EmoteLine(3, 1, 0)
check(q ~= nil and short3 == real0short and cps(short3) <= 28 and rowShort == real0short and words ~= nil and string.sub(words, -11) == "(said next)",
    "the page on the real lines: EV0003's Cutscene list label carries its first line's short form (%d characters); ev0003_2's Line column in EV0003 is "
    .. "line 0's short form and its tooltip says \"said next\"", cps(short3))
-- nothing of a line reached the log or a file (compared in memory)
local leak = 0
for _, l in ipairs(logs) do
    for i = 0, (n3 or 0) - 1 do
        local full = gsa1.EmoteLine(3, 1, i)
        if full and #full >= 8 and string.find(l, (string.gsub(full, "\n", " ")), 1, true) then leak = leak + 1 end
        local first = full and string.match(full, "^[^\n]*")
        if first and #first >= 8 and string.find(l, first, 1, true) then leak = leak + 1 end
    end
end
check(leak == 0 and writes == 0, "no line of EV0003 in the %d log lines the wheel wrote, no file written by the reading (%d)", #logs, writes)
return checks, fails