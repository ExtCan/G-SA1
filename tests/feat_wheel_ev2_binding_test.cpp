// feat_wheel_ev2_binding_test: Dr. Eggman's and Tikal's emote wheels through the module's REAL Lua functions in Garry's Mod's own LuaJIT (G-SA1
// 1.0.0-beta2, lane b2-wheel; sadc docs/research/emotes_ev.md 16.2.2-16.2.4, 16.6 E1 / E4 / W1; gsa1_100_b2.md 4.2 b2-wheel, M-16, 11: the wheel's
// self-check line; 8.2 item 7: the beta-1 lesson).
//
//   feat_wheel_ev2_binding_test [--gdi GAME.gdi] [--bsp gm_construct.bsp] [--module gmcl_gsa1_win64.dll]
//
// --module: a built G-SA1 module of this project in place of the linked one (by hand, the negative control: build/release_1.0.0-beta1b2's copy lists
// none of Dr. Eggman's and Tikal's animations and fails at its list check). build.py --test runs the linked module with --gdi.
// THIS TEST loads Garry's Mod's bin/win64/lua_shared.dll read-only (as tests/lua_host.c does; GMOD_LUA_SHARED overrides the path), opens the module in a
// real LuaJIT state through tests/luajit_base.hpp (gmod13_open: the module's own gsa1 table) and runs the script below there, with the disc:
//   * gsa1.EmoteList(1) and EmoteList(4) as libsa1's step E gives them (E1): Dr. Eggman 24 rows, 3 extras, 20 cutscene animations; Tikal 9, 0, 36;
//   * THE ADDON'S OWN sh_config.lua, feat/sh_wheel.lua and feat/cl_wheel.lua on those real lists: W.HasWheel and W.Entries give both a wheel
//     (wheelIfListed), their default first pages find every slot in the real catalogue (Tikal's four cutscene animations stay on the spot);
//   * in gm_construct (read only from the Garry's Mod install; --bsp overrides) the queue's frames per pair (gsa1.EmoteState's frame, gsa1.Tick's
//     pairs): Dr. Eggman's row a0 and his first extra at 2, Tikal's row a0 at 2 (their queue moves twice a pair: em_gated 0 for kinds 1 and 4,
//     emotes_ev.md 16.2.2; a0's ev_speed is 1 in emote_actions_eggman.tsv / _tikal.tsv), his first cutscene animation that stays on the spot and
//     Tikal's slot 5 (e1, played through the wheel's W.PlayBody) at their cutscene's pace, Sonic's row a0 at 1 (the comparison: once a pair);
//   * the session log's line "wheel: self-check: eggman <n> entries, tikal <m>; pace <f> frames per pair over the first 30 pairs" FILLED AT RUN TIME:
//     the lists at the first character (the wheel's GSA1CharacterCreated hook), then the pace of Dr. Eggman's slot 1 played through W.PlayBody with
//     W.PaceThink in the GSA1PreTick hook before every tick (as cl_character.lua runs it) at 30, 15 (two pairs a tick) and 120 ticks a second, and
//     of Tikal's slot 1.
// Numbers and the catalogue's internal names only: no game text. What only the game shows: the wheel drawn, the animation seen at that pace.
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>

#include "GarrysMod/Lua/Interface.h"
#include "../src/core/config.hpp"
#include "../src/core/util.hpp"
#include "gmod_paths.hpp"
#include "luajit_base.hpp"

extern "C" int gmod13_open(lua_State *L);
extern "C" int gmod13_close(lua_State *L);

namespace {

int g_checks = 0, g_fail = 0;

[[maybe_unused]] void check(bool ok, const std::string &what)
{
    g_checks++;
    if (!ok) {
        g_fail++;
    }
    std::printf("  %s  %s\n", ok ? "ok  " : "FAIL", what.c_str());
}

int finish()
{
    std::printf("\n%d checks, %d failed\n", g_checks, g_fail);
    return g_fail ? 1 : 0;
}

// the script, run in Garry's Mod's LuaJIT with the module's real gsa1 (never by lua_host with tests/lua_mock.lua). Globals from the test: EV2 = { gdi,
// bsp, config (the addon's sh_config.lua), wheel_sh (feat/sh_wheel.lua), wheel_cl (feat/cl_wheel.lua) }, host_write, host_read, host_load,
// host_sleep, host_now. Returns checks, fails.
[[maybe_unused]] const char kScript[] = R"EV2LUA(
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
local function near(v, want) return type(v) == "number" and type(want) == "number" and want > 0 and math.abs(v - want) <= 0.1 * want + 1e-6 end
local function num(v) return type(v) == "number" and v or -1 end

-- 1. the module's functions
local E = type(gsa1) == "table" and type(gsa1.EMOTE) == "table" and gsa1.EMOTE or {}
local fns = type(gsa1) == "table" and type(gsa1.EmoteList) == "function" and type(gsa1.Emote) == "function" and
    type(gsa1.EmoteState) == "function" and type(gsa1.EmoteStop) == "function" and type(gsa1.EmoteEventLoad) == "function" and
    type(gsa1.EmoteEventReady) == "function" and type(gsa1.GetState) == "function" and type(gsa1.Tick) == "function" and
    type(gsa1.Create) == "function" and type(gsa1.WorldLoadData) == "function"
check(fns and (tonumber(gsa1.FEATURES and gsa1.FEATURES.emote) or 0) >= 4 and E.SOURCE_EVENT == 2 and E.STATE_PLAYING ~= nil and E.LOOP ~= nil,
    "gsa1 in Garry's Mod's LuaJIT %s: the module %s's EmoteList, Emote, EmoteState, EmoteStop, EmoteEventLoad / Ready, GetState, Tick, Create, "
    .. "WorldLoadData; feature \"emote\" %s", tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION),
    tostring(gsa1 and gsa1.FEATURES and gsa1.FEATURES.emote))
if not fns then return checks, fails end
if (EV2.gdi or "") == "" then
    info("no disc (--gdi / SA1_TEST_GDI): Dr. Eggman's and Tikal's lists, the world and the pace need the disc; not run")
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

-- 3. their lists as step E gives them (emotes_ev.md 16.6 E1); the first extra, the first cutscene animation that stays on the spot
local STAYS = bit.bor(tonumber(E.F_ROOT_MOVES) or 0, tonumber(E.F_LIFTED) or 0, tonumber(E.F_RESTS_ON) or 0)
local function census(kind)
    local l = gsa1.EmoteList(kind)
    local c = { rows = 0, extras = 0, events = 0, n = type(l) == "table" and (tonumber(l.n) or 0) or 0 }
    for i = 1, c.n do
        local e = l[i]
        if e.source == 0 then
            c.rows = c.rows + 1
        elseif e.source == 1 then
            c.extras = c.extras + 1
            c.extra = c.extra or e
        elseif e.source == E.SOURCE_EVENT then
            c.events = c.events + 1
            if not c.event and bit.band(tonumber(e.flags) or 0, STAYS) == 0 and (tonumber(e.lift) or 0) == 0 then c.event = e end
        end
    end
    return c
end
local EG, TI = census(1), census(4)
if not check(EG.rows == 24 and EG.extras == 3 and EG.events == 20 and TI.rows == 9 and TI.extras == 0 and TI.events == 36 and EG.event ~= nil,
    "gsa1.EmoteList(1), Dr. Eggman: %d rows, %d extras, %d cutscene animations (step E's E1: 24, 3, 20); gsa1.EmoteList(4), Tikal: %d, %d, %d "
    .. "(9, 0, 36)", EG.rows, EG.extras, EG.events, TI.rows, TI.extras, TI.events) then
    info("their lists are not step E's (an older module, or libsa1's step E gate closed: emotes_ev.md 16.2.4): the wheel keeps them off")
    return checks, fails
end

-- 4. THE ADDON on the real module: sh_config.lua as shipped (GSA1.CHARACTERS), feat/sh_wheel.lua and feat/cl_wheel.lua, with stand-ins for the
-- Garry's Mod globals they touch; hook.Add keeps the functions, so the test runs the wheel's own hooks as cl_character.lua does
local logs, HOOKS, cvs, writes = {}, {}, {}, 0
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
hook = {
    Add = function(name, id, fn) HOOKS[name] = HOOKS[name] or {} HOOKS[name][id] = fn end,
    Remove = function(name, id) if HOOKS[name] then HOOKS[name][id] = nil end end,
    Run = noop,
}
cvars = { AddChangeCallback = noop }
concommand = { Add = noop }
file = { Read = function() return nil end, Write = function() writes = writes + 1 end, Append = function() writes = writes + 1 end,
         CreateDir = noop, Exists = function() return false end }
Color = function(r, g, b, a) return { r = r, g = g, b = b, a = a or 255 } end
vgui = { CursorVisible = function() return false end }
gui = { IsGameUIVisible = function() return false end }
input = {}
LocalPlayer = function() return nil end
IsValid = function(x) return x ~= nil end
GetConVar = function(n) return cvs[n] end
RunConsoleCommand = function(n, v) if cvs[n] then cvs[n]:SetString(v) end end
local function run(path, name)
    local src = host_read(path or "")
    if not src then error("cannot read " .. tostring(path)) end
    local f, err = host_load(src, name)
    if not f then error(tostring(err)) end
    return f()
end
GSA1, CLIENT, SERVER = nil, nil, nil
local okC, errC = pcall(run, EV2.config, "@gsa1/sh_config.lua")      -- (the shared part: its CLIENT block makes Garry's Mod ConVars, not run here)
CLIENT = true
GSA1 = GSA1 or {}
GSA1.ConVar = function(name, default) return convar(name, default) end
GSA1.HasFeature = function(f, v) return gsa1.FEATURES ~= nil and (tonumber(gsa1.FEATURES[f]) or 0) >= v end
GSA1.Log = function(cat, fmt, ...) logs[#logs + 1] = tostring(cat) .. " " .. string.format(fmt, ...) end
GSA1.AddMenuPage = noop
GSA1.mod = true
local okW, errW = false, errC
if okC then
    okW, errW = pcall(function()
        run(EV2.wheel_sh, "@gsa1/feat/sh_wheel.lua")
        run(EV2.wheel_cl, "@gsa1/feat/cl_wheel.lua")
    end)
end
local W = GSA1.Wheel
if not check(okC and okW and W ~= nil and W.PaceThink ~= nil and W.PlayBody ~= nil and HOOKS.GSA1PreTick ~= nil,
    "the addon's sh_config.lua, feat/sh_wheel.lua and feat/cl_wheel.lua load on the real module (%s)", tostring(errW)) then
    return checks, fails
end

-- 5. their wheels on the real lists (emotes_ev.md 16.2.3; 16.6 W1, W2's defaults, W4's reason, W6's folders)
local inE = {}
for _, c in ipairs(W.Entries()) do inE[c.name] = true end
local eggDef, tikDef = W.EntryOf("eggman"), W.EntryOf("tikal")
check(eggDef ~= nil and tikDef ~= nil and eggDef.wheelIfListed and tikDef.wheelIfListed and W.HasWheel("eggman") and W.HasWheel("tikal") and
    inE.eggman and inE.tikal and not inE.question and W.NoWheelText("eggman") == nil and W.NoWheelText("tikal") == nil and
    W.ListCount("eggman") == EG.n and W.ListCount("tikal") == TI.n,
    "sh_config.lua's Dr. Eggman and Tikal (wheelIfListed) have a wheel on the real lists: W.HasWheel %s / %s, in W.Entries() %s / %s (the \"?\" %s), "
    .. "W.ListCount %d / %d, no \"has no emote wheel yet\" reason", tostring(W.HasWheel("eggman")), tostring(W.HasWheel("tikal")), tostring(inE.eggman),
    tostring(inE.tikal), inE.question and "too" or "not", W.ListCount("eggman"), W.ListCount("tikal"))
local function defaults(entry)
    local list, w = W.ListOf(entry), W.DefaultWheel(entry)
    local found, bad, evs = 0, {}, 0
    for s = 1, W.SLOTS do
        local o = w.pages[1][s]
        if o and o.body then
            local e, how = W.Resolve(list, o.body, o.name)
            local good = e ~= nil and ((o.body == "x" and how == "name" and e.source == 1) or (o.body ~= "x" and how == "key"))
            if good and W.IsEv(e) then
                evs = evs + 1
                good = bit.band(tonumber(e.flags) or 0, STAYS) == 0 and (tonumber(e.lift) or 0) == 0
            end
            if good then found = found + 1 else bad[#bad + 1] = string.format("slot %d %s: %s", s, tostring(o.body), tostring(how)) end
        end
    end
    return found, bad, evs
end
local en, ebad = defaults("eggman")
local tn, tbad, tev = defaults("tikal")
check(en == 8 and #ebad == 0 and tn == 8 and #tbad == 0 and tev == 4,
    "their default first pages in the real catalogue: Dr. Eggman's 8 slots, %d found (rows by key, the three extras by name); Tikal's 8, %d found, her "
    .. "%d cutscene animations stay on the spot (no F_ROOT_MOVES, F_LIFTED, F_RESTS_ON, no lift)%s", en, tn, tev,
    (#ebad + #tbad > 0) and (": " .. table.concat(ebad, ", ") .. " " .. table.concat(tbad, ", ")) or "")
check(W.NO_FACE_WHY.eggman ~= nil and W.NO_FACE_WHY.tikal ~= nil and W.AnimFolder("eggman") == "eggman" and W.AnimFolder("tikal") == "tikal" and
    W.COLOURS.eggman ~= nil and W.COLOURS.tikal ~= nil, "their faces' reason, colours and animation folders (anims/%s/, anims/%s/)",
    tostring(W.AnimFolder("eggman")), tostring(W.AnimFolder("tikal")))

-- 6. a world: gm_construct as the map loads it, the characters at its info_player_start
local map = host_read(EV2.bsp or "")
if not check(map ~= nil, "gm_construct at %s (the characters need a world)", tostring(EV2.bsp)) then return checks, fails end
local function le32(s, o) local a, b, c, d = string.byte(s, o + 1, o + 4) return a + 256 * b + 65536 * c + 16777216 * d end
local ents = string.sub(map, le32(map, 8) + 1, le32(map, 8) + le32(map, 12))
local SPAWN = nil
for blk in string.gmatch(ents, "%b{}") do
    if string.find(blk, '"classname"%s*"info_player_start"') then
        local x, y, z = string.match(blk, '"origin"%s*"([%-%d%.]+) ([%-%d%.]+) ([%-%d%.]+)"')
        if x then SPAWN = { tonumber(x), tonumber(y), tonumber(z) } break end
    end
end
local wok, wmsg = gsa1.WorldLoadData(map, "gm_construct")
map = nil
if not check(wok == true and SPAWN ~= nil, "gsa1.WorldLoadData(gm_construct): %s; info_player_start %s", tostring(wmsg),
    SPAWN and table.concat(SPAWN, " ") or "none") then return checks, fails end

local hookErr, tickErr
local function call_hook(name, ...)
    local f = HOOKS[name] and HOOKS[name].gsa1_wheel
    if not f then return end
    local ok, err = pcall(f, ...)
    if not ok and not hookErr then hookErr = name .. ": " .. tostring(err) end
end
-- one tick of character C as cl_character.lua runs it: GSA1PreTick (the wheel's W.Think: W.PaceThink), gsa1.Tick, gsa1.GetState; its pairs
local function tick(C, dt)
    call_hook("GSA1PreTick", C)
    local np, err, code = gsa1.Tick(C.id, 0, 0, 0, 0, dt or (1 / 30))
    if not np then
        tickErr = tickErr or string.format("%s (%s)", tostring(err), tostring(code))
        return 0
    end
    gsa1.GetState(C.id, C.state)
    return np
end
local function ticks(C, n, dt) for _ = 1, n do tick(C, dt) end end
local function spawn(kind, name)
    local def = W.EntryOf(name)
    local id, err = gsa1.Create(kind, Vector(SPAWN[1], SPAWN[2], SPAWN[3] + 16), 0)
    if not id then return nil, tostring(err) end
    local C = { id = id, kind = kind, name = name, title = def and def.title or name, def = def, state = {} }
    GSA1.Char = C
    call_hook("GSA1CharacterCreated", C, "spawn")
    ticks(C, 40)
    return C
end
local function remove(C)
    if not C then return end
    call_hook("GSA1CharacterRemoved", C)
    gsa1.Destroy(C.id)
    if GSA1.Char == C then GSA1.Char = nil end
end
local function load_ev(kind, index)
    if not gsa1.EmoteEventLoad(kind, index) then return false end
    local t0 = host_now()
    while host_now() - t0 < 20 do
        local r = gsa1.EmoteEventReady(kind, index)
        if r == true then return true end
        if r == nil then return false end
        host_sleep(5)
    end
    return false
end
-- the queue's frames per pair of what start() plays on C: up to 20 pairs after the frame first moves (the start blends in), at 30 ticks a second;
-- a loop's wrap is skipped. nil, why when it did not play or hardly moved
local function measure(C, start)
    gsa1.EmoteStop(C.id, E.STOP_NOW or 0)
    ticks(C, 10)
    local ok, why, code = start()
    if not ok then return nil, string.format("refused: %s (%s)", tostring(why), tostring(code)) end
    local last, sum, n, moving = nil, 0, 0, false
    for _ = 1, 150 do
        local np = tick(C, 1 / 30)
        local s, _, _, f = gsa1.EmoteState(C.id)
        f = tonumber(f)
        if s == E.STATE_PLAYING and f then
            if last and f > last and np > 0 then
                if moving then sum, n = sum + (f - last), n + np end
                moving = true
            end
            last = f
        elseif moving then
            break
        end
        if n >= 20 then break end
    end
    gsa1.EmoteStop(C.id, E.STOP_NOW or 0)
    ticks(C, 5)
    if n < 5 then return nil, string.format("%d pairs measured", n) end
    return sum / n, n
end
local function key_of(C, key) return function() return gsa1.Emote(C.id, key, E.LOOP) end end
-- the wheel's own self-check line of a slot played through W.PlayBody: W.PaceThink runs in the GSA1PreTick hook before each tick at dt
local PAT = "^emote wheel: self%-check: eggman (%d+) entries, tikal (%d+); pace ([%d%.]+) frames per pair over the first (%d+) pairs %((.+)%)$"
local function pace_line(C, entry, s, dt, how)
    gsa1.EmoteStop(C.id, E.STOP_NOW or 0)
    ticks(C, 10)
    W.playing, W.paceDone, W.paceProbe = nil, nil, nil       -- (each run measures again: the game measures once a session)
    local before = #logs
    local played = W.PlayBody(C, W.WheelOf(entry).pages[1][s], 1, s, "the test, " .. how, nil, entry)
    for _ = 1, 400 do
        tick(C, dt)
        if W.paceDone then break end
    end
    local line
    for i = before + 1, #logs do
        if string.find(logs[i], "wheel: self-check:", 1, true) then line = logs[i] end
    end
    local ne, nt, pace, pairs, what
    if line then ne, nt, pace, pairs, what = string.match(line, PAT) end
    return played, line, tonumber(ne), tonumber(nt), tonumber(pace), tonumber(pairs), what
end

-- 7. Sonic, the comparison (his queue moves once a pair); the self-check line at the first character of the session
local S, serr = spawn(0, "sonic")
local first
for _, l in ipairs(logs) do
    if string.find(l, "wheel: self-check:", 1, true) then first = l end
end
local fe, ft
if first then fe, ft = string.match(first, "^emote wheel: self%-check: eggman (%d+) entries, tikal (%d+); pace not measured yet") end
check(S ~= nil and tonumber(fe) == EG.n and tonumber(ft) == TI.n,
    "the session log's wheel self-check line at the first character (the GSA1CharacterCreated hook), filled from the real lists: \"%s\"%s",
    tostring(first), S and "" or (" - Sonic not made: " .. tostring(serr)))
local s_row, sw = nil, "no Sonic"
if S then s_row, sw = measure(S, key_of(S, "a0")) end
check(near(s_row, 1), "Sonic, the comparison: his row a0 %.3f frames a pair (his queue moves once a pair: 1)%s", num(s_row),
    s_row and "" or (" - " .. tostring(sw)))
remove(S)

-- 8. Dr. Eggman: his row a0, his first extra, his first cutscene animation that stays on the spot; his wheel's slot 1 and the self-check line
local G, gerr = spawn(1, "eggman")
check(G ~= nil, "Dr. Eggman made in gm_construct (%s)", tostring(G and G.id or gerr))
if G then
    local e_row, w1 = measure(G, key_of(G, "a0"))
    local e_x, w2 = measure(G, key_of(G, EG.extra.key))
    local ev = EG.event
    local e_ev, w3 = nil, "its cutscene file did not load"
    if load_ev(1, ev.index) then e_ev, w3 = measure(G, key_of(G, ev.key)) end
    check(near(e_row, 2) and near(e_x, 2) and near(e_ev, tonumber(ev.pace)),
        "Dr. Eggman's queue moves twice a pair (em_gated 0): his row a0 %.3f frames a pair (want 2), his extra %s (%s) %.3f (want 2), his cutscene "
        .. "animation %s (%s, EV%04X) %.3f (want its cutscene's pace %.3f: %.3f a step, two steps a pair)%s%s%s", num(e_row), tostring(EG.extra.key),
        tostring(EG.extra.name), num(e_x), tostring(ev.key), tostring(ev.name), tonumber(ev.event) or 0, num(e_ev), num(tonumber(ev.pace)),
        num(tonumber(ev.pace)) / 2, e_row and "" or (" - row: " .. tostring(w1)), e_x and "" or (" - extra: " .. tostring(w2)),
        e_ev and "" or (" - cutscene: " .. tostring(w3)))
    for _, r in ipairs({ { 1 / 30, "30 ticks a second (a pair a tick)" }, { 1 / 15, "15 ticks a second (two pairs a tick)" },
                         { 1 / 120, "120 ticks a second (a pair every fourth tick)" } }) do
        local played, line, ne, nt, pace, pairs, what = pace_line(G, "eggman", 1, r[1], r[2])
        check(played == true and ne == EG.n and nt == TI.n and near(pace, 2) and (pairs or 0) >= 30 and what ~= nil and
            string.find(what, "g_g0001_eggman", 1, true) ~= nil,
            "his wheel's slot 1 through W.PlayBody, W.PaceThink in the GSA1PreTick hook at %s: the session log's line \"%s\"", r[2], tostring(line))
    end
end
remove(G)

-- 9. Tikal: her row a0; her wheel's slot 5 (e1, fetched by the GSA1CharacterCreated hook) through W.PlayBody; her slot 1 and the self-check line
local T, terr = spawn(4, "tikal")
check(T ~= nil, "Tikal made in gm_construct (%s)", tostring(T and T.id or terr))
if T then
    local fetched
    for _, l in ipairs(logs) do
        if string.find(l, "Tikal's wheel: 4 cutscene animations fetched from the disc", 1, true) then fetched = true end
    end
    local t_row, w4 = measure(T, key_of(T, "a0"))
    local slot5 = W.WheelOf("tikal").pages[1][5]
    local e1 = W.Resolve(W.ListOf("tikal"), slot5.body, slot5.name)
    local t_ev, w5 = nil, "her slot 5 is not in the catalogue"
    if e1 then
        t_ev, w5 = nil, "its cutscene file did not load"
        if load_ev(4, e1.index) then
            t_ev, w5 = measure(T, function()
                W.playing = nil
                return W.PlayBody(T, slot5, 1, 5, "the test", nil, "tikal")
            end)
        end
    end
    check(fetched == true and near(t_row, 2) and e1 ~= nil and near(t_ev, tonumber(e1.pace)),
        "Tikal's queue moves twice a pair: her row a0 %.3f frames a pair (want 2); her wheel's slot 5 %s (%s, EV%04X), fetched when she appeared (%s), "
        .. "through W.PlayBody %.3f (want its cutscene's pace %.3f)%s%s", num(t_row), tostring(e1 and e1.key), tostring(e1 and e1.name),
        tonumber(e1 and e1.event) or 0, tostring(fetched), num(t_ev), num(tonumber(e1 and e1.pace)), t_row and "" or (" - row: " .. tostring(w4)),
        t_ev and "" or (" - slot 5: " .. tostring(w5)))
    local played, line, ne, nt, pace, pairs, what = pace_line(T, "tikal", 1, 1 / 30, "30 ticks a second")
    check(played == true and ne == EG.n and nt == TI.n and near(pace, 2) and (pairs or 0) >= 30 and what ~= nil and
        string.find(what, "ti_wait", 1, true) ~= nil,
        "her wheel's slot 1 through W.PlayBody at 30 ticks a second: the session log's line \"%s\"", tostring(line))
end
remove(T)

-- 10. the hooks ran clean; nothing written
local errs = 0
for _, l in ipairs(logs) do
    if string.find(l, "error", 1, true) then errs = errs + 1 end
end
check(hookErr == nil and tickErr == nil and errs == 0 and writes == 0,
    "the wheel's hooks (GSA1CharacterCreated, GSA1PreTick, GSA1CharacterRemoved) and gsa1.Tick without an error (%s), %d error lines in the %d log "
    .. "lines of the wheel, %d files written", tostring(hookErr or tickErr or "none"), errs, #logs, writes)
return checks, fails
)EV2LUA";

#ifdef _WIN32
using luajit::LuajitBase;
using luajit::State;

LuajitBase &lb() { return *LuajitBase::self(); }

// the script's helpers (raw C functions of the test, not the module's)
int host_write(State *J)
{
    size_t n = 0;
    const char *s = lb().a.lua_tolstring(J, 1, &n);
    if (s) {
        std::fwrite(s, 1, n, stdout);
    }
    std::fflush(stdout);
    return 0;
}

int host_read(State *J)
{
    size_t n = 0;
    const char *p = lb().a.lua_tolstring(J, 1, &n);
    std::string data, err;
    if (!p || n == 0 || !gsa1::read_small_file(std::string(p, n), 512u << 20, data, err)) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    lb().a.lua_pushlstring(J, data.data(), data.size());
    return 1;
}

int host_load(State *J)
{
    size_t n = 0;
    const char *src = lb().a.lua_tolstring(J, 1, &n);
    const char *name = lb().a.lua_tolstring(J, 2, nullptr);
    if (!src) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    if (lb().a.luaL_loadbuffer(J, src, n, name ? name : "chunk") != 0) {
        lb().a.lua_pushnil(J);
        lb().a.lua_insert(J, -2);
        return 2;
    }
    return 1;
}

int host_sleep(State *J)
{
    double ms = lb().a.lua_tonumber(J, 1);
    std::this_thread::sleep_for(std::chrono::microseconds((long long)(ms * 1000.0)));
    return 0;
}

// seconds on a steady clock (the wheel's SysTime stand-in)
int host_now(State *J)
{
    static const auto t0 = std::chrono::steady_clock::now();
    lb().a.lua_pushnumber(J, std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count());
    return 1;
}
#endif

}  // namespace

int main(int argc, char **argv)
{
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    std::printf("G-SA1 feat_wheel_ev2_binding_test\n");
    std::string gdi;
    std::string bsp = gsa1_garrysmod_dir()[0] ? std::string(gsa1_garrysmod_dir()) + "\\maps\\gm_construct.bsp" : std::string();
    std::string module_dll;     // --module DLL: a BUILT G-SA1 module of this project instead of the linked one (the negative control: beta 1b2's frozen copy)
    if (const char *e = std::getenv("SA1_TEST_GDI")) gdi = e;
    for (int i = 1; i + 1 < argc; i++) {
        if (std::string(argv[i]) == "--gdi") gdi = argv[++i];
        else if (std::string(argv[i]) == "--bsp") bsp = argv[++i];
        else if (std::string(argv[i]) == "--module") module_dll = argv[++i];
    }
#ifndef _WIN32
    std::printf("  info  Garry's Mod's lua_shared.dll is a Windows DLL: this test runs on Windows\n");
    return finish();
#else
    std::string dll;
    if (const char *e = std::getenv("GMOD_LUA_SHARED")) dll = e;
    char buf[1100];
    if (dll.empty() && gsa1_garrysmod_rel(buf, sizeof buf, 1, "bin\\win64\\lua_shared.dll")) dll = buf;
    if (dll.empty() || !gsa1::file_exists(dll)) {
        std::printf("SKIP the real binding: Garry's Mod's lua_shared.dll is not here (%s): set GMOD_LUA_SHARED or GARRYSMOD_DIR\n", dll.c_str());
        return finish();
    }
    // where the addon is: <g-sa1>/build/<target>/this.exe
    std::string self = gsa1::parent_dir(argv[0]);
    std::string root = gsa1::parent_dir(gsa1::parent_dir(self.empty() ? std::string(".") : self));
    char full[4096];
    if (GetFullPathNameA(root.empty() ? "." : root.c_str(), sizeof full, full, nullptr)) root = full;
    std::string gsa1_dir = gsa1::join_path(gsa1::join_path(gsa1::join_path(root, "addon"), "lua"), "gsa1");
    std::string feat = gsa1::join_path(gsa1_dir, "feat");
    std::string config = gsa1::join_path(gsa1_dir, "sh_config.lua");
    std::string wsh = gsa1::join_path(feat, "sh_wheel.lua"), wcl = gsa1::join_path(feat, "cl_wheel.lua");
    check(gsa1::file_exists(config) && gsa1::file_exists(wsh) && gsa1::file_exists(wcl),
          "the addon's sh_config.lua, feat/sh_wheel.lua and feat/cl_wheel.lua: " + config + ", " + wsh + ", " + wcl);

    // the module's config in a scratch APPDATA (as every binding test)
    std::string fake_appdata = gsa1::join_path(self.empty() ? "." : self, "feat_wheel_ev2_appdata");
    GetFullPathNameA(fake_appdata.c_str(), sizeof full, full, nullptr);
    fake_appdata = full;
    SetEnvironmentVariableW(L"APPDATA", gsa1::widen(fake_appdata).c_str());
    std::string err;
    if (!gdi.empty()) {
        gsa1::make_dirs(fake_appdata);
        gsa1::Config cfg;
        cfg.disc = gdi;
        check(gsa1::save_config(cfg, err), "the config in the scratch APPDATA (" + err + ")");
    }

    static LuajitBase base;
    bool loaded = base.load(dll, err);
    check(loaded, "Garry's Mod's LuaJIT, loaded read-only: " + dll + (loaded ? "" : " (" + err + ")"));
    if (!loaded || !base.open()) {
        check(false, "a LuaJIT state");
        return finish();
    }
    base.global_fn("host_write", host_write);
    base.global_fn("host_read", host_read);
    base.global_fn("host_load", host_load);
    base.global_fn("host_sleep", host_sleep);
    base.global_fn("host_now", host_now);
    luajit::Api &a = base.a;
    State *J = base.main;
    a.lua_createtable(J, 0, 5);
    a.lua_pushstring(J, gdi.c_str());
    a.lua_setfield(J, -2, "gdi");
    a.lua_pushstring(J, bsp.c_str());
    a.lua_setfield(J, -2, "bsp");
    a.lua_pushstring(J, config.c_str());
    a.lua_setfield(J, -2, "config");
    a.lua_pushstring(J, wsh.c_str());
    a.lua_setfield(J, -2, "wheel_sh");
    a.lua_pushstring(J, wcl.c_str());
    a.lua_setfield(J, -2, "wheel_cl");
    a.lua_setfield(J, luajit::kGlobals, "EV2");

    int (*open_fn)(lua_State *) = gmod13_open;
    int (*close_fn)(lua_State *) = gmod13_close;
    if (!module_dll.empty()) {
        HMODULE m = LoadLibraryW(gsa1::widen(module_dll).c_str());
        *(FARPROC *)&open_fn = m ? GetProcAddress(m, "gmod13_open") : nullptr;
        *(FARPROC *)&close_fn = m ? GetProcAddress(m, "gmod13_close") : nullptr;
        std::printf("  info  the module under test: %s (not the linked one)\n", module_dll.c_str());
        if (!open_fn || !close_fn) {
            check(false, "load " + module_dll);
            return finish();
        }
    }
    int rc = base.call_module(open_fn);
    a.lua_getfield(J, luajit::kGlobals, "gsa1");
    bool has_gsa1 = a.lua_type(J, -1) == 5;
    a.lua_settop(J, 0);
    check(rc == 0 && has_gsa1, "gmod13_open in Garry's Mod's LuaJIT: the module's gsa1 table is a real Lua table");

    if (a.luaL_loadbuffer(J, kScript, std::strlen(kScript), "=feat_wheel_ev2_binding_test's script") != 0 || a.lua_pcall(J, 0, 2, 0) != 0) {
        size_t n = 0;
        const char *m = a.lua_tolstring(J, -1, &n);
        check(false, std::string("the script ran: ") + (m ? std::string(m, n) : "?"));
    } else {
        int lc = (int)a.lua_tonumber(J, -2), lf = (int)a.lua_tonumber(J, -1);
        g_checks += lc;
        g_fail += lf;
        std::printf("  info  the script: %d checks, %d failed; %llu calls of the module's functions through LuaJIT\n", lc, lf, (unsigned long long)base.calls);
        check(lc > 0, "the script made its checks");
    }
    a.lua_settop(J, 0);
    base.call_module(close_fn);
    base.close();
    return finish();
#endif
}
