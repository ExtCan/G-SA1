-- feat_wheel_ev2_test.lua - Dr. Eggman's and Tikal's emote wheels (G-SA1 1.0.0-beta2, lane b2-wheel; sadc docs/research/emotes_ev.md
-- 16.2.3 (G-SA1 1-5), 16.2.4, 16.6 W1-W6, 16.12 Q1's default; gsa1_100_b2.md 4.2 b2-wheel, 11): feat/sh_wheel.lua, feat/cl_wheel.lua,
-- sh_config.lua's wheelIfListed and feat/cl_follower.lua's followers, in Garry's Mod's own LuaJIT against tests/lua_mock.lua and a MOCK
-- MODULE (feature "emote" 5) whose catalogue for kinds 1 and 4 is switched on and off:
--   W1 W.Entries() / W.HasWheel list Dr. Eggman and Tikal only while their catalogue is not empty (both ways; the "?" never); the page's
--      Character list; W.Open refuses while empty, with the reason on the page and once in the log;
--   W2 their default wheels (16.12 Q1) parse and print back unchanged (the golden slot lines below);
--   W3 a wheel file from before (no Eggman, no Tikal) reads and prints back unchanged; a session in which they are not listed never
--      drops their slots from the file (W.FileEntries);
--   W4 their face column greyed with its reason;
--   W5 an Eggman follower and a Tikal follower play the same slot of their own wheels when you play one (feat/cl_follower.lua's own
--      Fo.EmoteStart / Fo.EmoteThink through W.ON_PLAYED);
--   W6 the `file` body on their wheels asks only their own folders anims/eggman/ and anims/tikal/ and plays through W.FileBody;
--   and the wheel's self-check line: "wheel: self-check: eggman <n> entries, tikal <m>; pace <f> frames per pair over the first 30 pairs".
--   lua_host tests/feat_wheel_ev2_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_wheel_ev2_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end

-- only the wheel's files, the skins' registry and the followers
local real_list = host_list
host_list = function(dir, pat)
    local out = real_list and real_list(dir, pat) or {}
    if string.find(dir, "/gsa1/feat$") then
        local keep = {}
        for _, n in ipairs(out) do
            if string.find(n, "_wheel[%w_]*%.lua$") or n == "sh_skins.lua" or n == "sh_follower.lua" or n == "cl_follower.lua" then
                keep[#keep + 1] = n
            end
        end
        return keep
    end
    return out
end

-- the mock module: feature "emote" 5; the catalogues per "kind:form"; the lists of kinds 1 and 4 can be emptied (LISTED)
GSA1 = nil
local G = M.module({ features = { emote = 5 } })
local R = { calls = {}, state = {}, frame = {} }
local function rec(name, ...) R.calls[#R.calls + 1] = { name, ... } end
local function calls_of(name, id)
    local out = {}
    for _, c in ipairs(R.calls) do
        if c[1] == name and (id == nil or c[2] == id) then out[#out + 1] = c end
    end
    return out
end
G.EMOTE = { LOOP = 0x100, IN_AIR = 4, KEEP_INPUT = 8, NO_PROPS = 0x10, NO_TRAIL = 2, CHAIN = 1, STOP_NOW = 0, STOP_BLEND = 1,
            STATE_NONE = 0, STATE_PLAYING = 1, STATE_ENDING = 2, STATE_HOLDING = 3, ROW = 0, EXTRA = 1, FORM_NORMAL = 0,
            FORM_SUPER = 1, HOLD = 0x20, SPEED_MIN = 1 / 64, SPEED_MAX = 16, SOURCE_EVENT = 2, EVENT = 2, CLASS_EVENT = 15,
            COPT_LIFT = 10 }
local function L(rows)
    local out = { n = #rows }
    for i, r in ipairs(rows) do
        local c = string.sub(r[1], 1, 1)
        out[i] = { key = r[1], source = c == "x" and 1 or (c == "e" and 2 or 0), index = tonumber(string.sub(r[1], 2)), name = r[2],
                   label = "", frames = r[3], play = r[4], group = r[5], class = 0, flags = 0, dup = 0, dup_key = "",
                   event = c == "e" and r[6] or nil, event_order = 1, events = c == "e" and { r[6] } or nil, cast = { "x" } }
    end
    return out
end
local LISTS = {
    ["0:0"] = L({ { "a0", "s_wait0", 32, "loop", "stand" }, { "a3", "s_wait3", 66, "once", "idle" },
                  { "a5", "s_wait_a1", 39, "once", "idle" }, { "a26", "s_rollfly", 33, "loop", "air" },
                  { "a47", "s_tukamari0", 20, "once", "setpiece" }, { "a70", "s_zitabata", 30, "loop", "air" },
                  { "a75", "s_kimepose0", 65, "once", "pose" }, { "a81", "s_furatsuki0", 60, "loop", "idle" },
                  { "a84", "s_awa0", 40, "once", "swim" } }),
    ["1:0"] = L({ { "a0", "g_g0001_eggman", 30, "loop", "stand" }, { "a4", "g_g0002_eggman", 40, "loop", "move" },
                  { "a6", "g_g0003_eggman", 40, "loop", "move" }, { "a15", "g_g0004_eggman", 30, "once", "brake" },
                  { "a16", "g_g0005_eggman", 30, "once", "brake" }, { "x0", "g_g0006_eggman", 31, "once", "pose" },
                  { "x1", "g_g0007_eggman", 90, "once", "pose" }, { "x2", "g_g0008_eggman", 90, "once", "pose" },
                  { "e0", "ev00b1_1", 30, "once", "cutscene", 0xB1 } }),
    ["4:0"] = L({ { "a0", "ti_wait", 32, "loop", "stand" }, { "a1", "ti_walk", 32, "loop", "move" },
                  { "a6", "ti_dame", 41, "once", "pose" }, { "a8", "(no label) TIKAL_PROG_0CB356C0", 36, "once", "pose" },
                  { "e1", "ev0022_2", 36, "loop", "cutscene", 0x22 }, { "e2", "ev0022_3", 90, "once", "cutscene", 0x22 },
                  { "e7", "ev0068_1", 20, "once", "cutscene", 0x68 }, { "e35", "ev00fe_3", 40, "once", "cutscene", 0xFE } }),
}
local LISTED = true
function G.EmoteList(kind, form)
    rec("EmoteList", kind, form)
    if (kind == 1 or kind == 4) and not LISTED then return { n = 0 } end
    local l = LISTS[kind .. ":" .. (form or 0)]
    if not l then return { n = 0 } end
    local out = { n = l.n }
    for i = 1, l.n do
        local e = {}
        for k, v in pairs(l[i]) do e[k] = v end
        out[i] = e
    end
    return out
end
function G.Emote(id, key, flags, speed)
    rec("Emote", id, key, flags, speed)
    if type(key) ~= "string" or not string.match(key, "^[axe]%d+$") then return nil, "unknown animation key", "bad_argument" end
    R.state[id], R.frame[id] = { 1, key }, 0
    return true
end
function G.EmoteStop(id, how)
    rec("EmoteStop", id, how)
    R.state[id] = nil
    return true
end
-- the queue's frame: 2 a call while playing (Eggman's and Tikal's queue moves twice a pair: emotes_ev.md 16.2.2)
function G.EmoteState(id)
    local s = R.state[id]
    if not s then return 0, nil, -1, 0 end
    R.frame[id] = (R.frame[id] or 0) + 2
    return s[1], s[2], 0, R.frame[id]
end
G.EmoteEventLoad = function() return true end
G.EmoteEventReady = function() return true end
G.SetCharOption = function() return true end

-- the faces' contract (feat/cl_faces.lua is not loaded): a stub that has faces for everyone, so only the wheel's own reasons grey them
GSA1 = GSA1 or {}
local function faces_stub()
    return { Library = function() return { { name = "Happy" } } end, HasFaces = function() return true end,
             CanShow = function() return true end, Play = function(C, name) rec("FacePlay", C and C.id, name) return true end }
end
-- the page's stand-ins (vgui records the calls)
local made, METHODS = {}, nil
local function standin(kind)
    local P = { kind = kind, calls = {}, lines = {} }
    made[#made + 1] = P
    return setmetatable(P, { __index = function(t, k)
        if METHODS[k] then return METHODS[k] end
        if type(k) ~= "string" or not string.match(k, "^%u") then return nil end
        return function(self, ...)
            t.calls[#t.calls + 1] = { k, ... }
            return standin(k)
        end
    end })
end
METHODS = {
    SetText = function(self, s) self.text = s end,
    SetConVar = function(self, c) self.convar = c end,
    SetTooltip = function(self, s) self.tooltip = s end,
    SetEnabled = function(self, b) self.enabled = b end,
    GetValue = function(self) return self.value or "" end,
    Clear = function(self) self.lines = {} self.choices = {} end,
    AddLine = function(self, ...)
        local l = standin("Line")
        l.cols = { ... }
        self.lines[#self.lines + 1] = l
        return l
    end,
    AddChoice = function(self, text, data, sel)
        self.choices = self.choices or {}
        self.choices[#self.choices + 1] = { text, data, sel }
    end,
}
vgui.Create = function(cls) return standin(cls) end
local keys = {}
input = { IsButtonDown = function(code) return keys[code] == true end, IsKeyDown = function(code) return keys[code] == true end,
          LookupBinding = function() return nil end, GetKeyCode = function() return nil end,
          GetKeyName = function(code) return "key" .. tostring(code) end, LookupKeyBinding = function() return nil end }
surface.DrawPoly, surface.SetFont, surface.GetTextSize = function() end, function() end, function(s) return #tostring(s) * 8, 16 end
surface.CreateFont, surface.SetDrawColor, surface.DrawRect = function() end, function() end, function() end
draw.SimpleText = function() end

M.included = {}
local ok_load, err_load = pcall(M.load, "autorun/gsa1_autorun.lua")
local ferr = GSA1 and GSA1.FeatureFileErrors or {}
local W, Fo = GSA1 and GSA1.Wheel, GSA1 and GSA1.Followers
check(ok_load and #ferr == 0 and W ~= nil and W.HasWheel ~= nil and Fo ~= nil and Fo.EmoteStart ~= nil,
    "the autorun loads feat/sh_wheel.lua, cl_wheel.lua and the followers (%s)", ok_load and table.concat(GSA1.FeatureFiles or {}, " ")
    or tostring(err_load or ferr[1]))
if not (ok_load and W and Fo) then return done() end
GSA1.Faces = faces_stub()
GSA1.LoadModule()
GSA1.World.state, GSA1.World.info = "applied", { min_z = -10000 }
GSA1.worldMap, GSA1.worldInfo = game.GetMap(), { min_z = -10000 }
local function frames(n) for _ = 1, n or 1 do M.frame(1 / 60) end end
local function log_text()
    GSA1.LogFlush()
    return M.files["gsa1/log.txt"] or ""
end
local function count(text, pat) return select(2, string.gsub(text, pat, "")) end
local entry
M.menu = {}
M.run_hook("PopulateToolMenu")
for _, e in ipairs(M.menu) do
    if e.class == "gsa1_feat_wheel" then entry = e end
end
local E, panel
local function build_page()
    made = {}
    panel = standin("DForm")
    entry.cpanel(panel)
    E = W.editor
end
local function names(list)
    local out = {}
    for _, c in ipairs(list) do out[#out + 1] = c.name end
    return table.concat(out, " ")
end

-- the entries of sh_config.lua: wheelIfListed for kinds 1 and 4, the "?" keeps nowheel
local de, dt, dq = W.EntryOf("eggman"), W.EntryOf("tikal"), W.EntryOf("question")
check(de and de.wheelIfListed and dt and dt.wheelIfListed and dq and dq.nowheel and not dq.wheelIfListed,
    "sh_config.lua: Dr. Eggman and Tikal have wheelIfListed (nowheel kept beside it for older readers); the \"?\" keeps nowheel alone")

-- W1: listed -> on the wheel; empty -> not, the page and the log say why
W.ResetHave()
W.lists = {}
LISTED = true
local withE = W.HasWheel("eggman") and W.HasWheel("tikal") and string.find(" " .. names(W.Entries()) .. " ", " eggman ", 1, true) ~= nil
    and string.find(" " .. names(W.Entries()) .. " ", " tikal ", 1, true) ~= nil and not W.HasWheel("question")
build_page()
local inCombo = 0
for _, P in ipairs(made) do
    for _, ch in ipairs(P.choices or {}) do
        if ch[2] == "eggman" or ch[2] == "tikal" then inCombo = inCombo + 1 end
    end
end
W.lists = {}
LISTED = false
local withoutE = not W.HasWheel("eggman") and not W.HasWheel("tikal") and
    not string.find(" " .. names(W.Entries()) .. " ", " eggman ", 1, true) and W.NoWheelText("eggman") ~= nil
local status = table.concat(W.StatusLines(E), "\n")
local Ce = GSA1.Spawn("eggman")
frames(2)
Ce = GSA1.Char
W.Open(Ce, "a test")
local refused = W.open == false and W.toastText == "Dr. Eggman has no emotes"
local said = count(log_text(), "Dr%. Eggman has no emote wheel yet")
check(withE and inCombo == 2 and withoutE and refused and said == 1 and
    string.find(status, "Dr. Eggman has no emote wheel yet: the module lists none of his animations", 1, true) ~= nil and
    string.find(status, "Tikal has no emote wheel yet: the module lists none of her animations", 1, true) ~= nil,
    "(W1) listed: Dr. Eggman and Tikal on the wheel and the page's Character list (%d); empty: off the wheel, W.Open refuses "
    .. "(\"%s\"), the page's status says why for both, the log once (%d)", inCombo, tostring(W.toastText), said)
W.lists = {}
LISTED = true

-- W2: their default wheels (16.12 Q1) parse and print back unchanged
local GOLD_E = { "eggman\t1\t1\ta0\tg_g0001_eggman\t-\t-\t", "eggman\t1\t2\ta4\tg_g0002_eggman\t-\t-\t",
                 "eggman\t1\t3\ta6\tg_g0003_eggman\t-\t-\t", "eggman\t1\t4\ta15\tg_g0004_eggman\t-\t-\t",
                 "eggman\t1\t5\ta16\tg_g0005_eggman\t-\t-\t", "eggman\t1\t6\tx\tg_g0006_eggman\t-\t-\t",
                 "eggman\t1\t7\tx\tg_g0007_eggman\t-\t-\t", "eggman\t1\t8\tx\tg_g0008_eggman\t-\t-\t",
                 "eggman\t0\t0\t-\t-\t-\t-\t" }
local GOLD_T = { "tikal\t1\t1\ta0\tti_wait\t-\t-\t", "tikal\t1\t2\ta1\tti_walk\t-\t-\t", "tikal\t1\t3\ta6\tti_dame\t-\t-\t",
                 "tikal\t1\t4\ta8\t(no label) TIKAL_PROG_0CB356C0\t-\t-\t", "tikal\t1\t5\te1\tev0022_2\t-\t-\t",
                 "tikal\t1\t6\te2\tev0022_3\t-\t-\t", "tikal\t1\t7\te7\tev0068_1\t-\t-\t", "tikal\t1\t8\te35\tev00fe_3\t-\t-\t",
                 "tikal\t0\t0\t-\t-\t-\t-\t" }
local text2 = W.Serialize({ eggman = W.DefaultWheel("eggman"), tikal = W.DefaultWheel("tikal") })
local p2, b2 = W.Parse(text2)
local back2 = W.Serialize(p2)
local gold = true
for _, l in ipairs(GOLD_E) do gold = gold and string.find(text2, l .. "\n", 1, true) ~= nil end
for _, l in ipairs(GOLD_T) do gold = gold and string.find(text2, l .. "\n", 1, true) ~= nil end
local listE, listT = W.ListOf("eggman"), W.ListOf("tikal")
local resolved = 0
for s = 1, 8 do
    if W.SlotEntry(W.DefaultWheel("eggman").pages[1][s], listE, "eggman") then resolved = resolved + 1 end
    if W.SlotEntry(W.DefaultWheel("tikal").pages[1][s], listT, "tikal") then resolved = resolved + 1 end
end
check(gold and b2 == 0 and back2 == text2 and count(text2, "\neggman\t") == 33 and count(text2, "\ntikal\t") == 33 and
    resolved == 16,
    "(W2) their default wheels: Dr. Eggman's standing, walking, jogging, braking, turning round, laugh, success gesture, double "
    .. "arm sweep; Tikal's standing, running, ducking, her fourth move and four cutscene animations; the golden slot lines, %d bad "
    .. "lines, printed back unchanged; all 16 slots found in the catalogue (%d)", b2, resolved)

-- W3: a file from before reads unchanged; their slots are never dropped while they are not listed
local OLD = table.concat({ "# G-SA1 emote wheel (0.9.9g)", "version\t1", "sonic\t1\t1\ta75\ts_kimepose0\tHappy\t-\t",
    "sonic\t2\t3\ta3\ts_wait3\t-\tloop\t\t2", "sonic\t0\t0\t-\t-\tHappy\t-\t" }, "\n") .. "\n"
local p3, b3 = W.Parse(OLD)
local out3 = W.Serialize(p3)
local kept3 = string.find(out3, "sonic\t1\t1\ta75\ts_kimepose0\tHappy\t-\t\n", 1, true) and
    string.find(out3, "sonic\t2\t3\ta3\ts_wait3\t-\tloop\t\t2\n", 1, true) and not string.find(out3, "\neggman\t", 1, true) and
    not string.find(out3, "\ntikal\t", 1, true) and p3.eggman == nil
W.lists = {}
LISTED = false
local edited = W.Parse("eggman\t2\t1\ta4\tg_g0002_eggman\t-\tloop\t\n")
local out3b = W.Serialize(edited)
W.lists = {}
LISTED = true
check(b3 == 0 and kept3 and string.find(out3b, "eggman\t2\t1\ta4\tg_g0002_eggman\t-\tloop\t\n", 1, true) ~= nil,
    "(W3) a wheel file from before (no Dr. Eggman, no Tikal) reads (%d bad lines) and prints back unchanged; with their catalogue "
    .. "empty, an Eggman slot of the file is still written back (W.FileEntries)", b3)

-- W4: the face column greyed with its reason
build_page()
E.SetEntry("eggman")
local fe = E.faceCombo and E.faceCombo.enabled
local ne = E.faceNote and E.faceNote.text
local sfE = E.SetFace("Happy")
local noteE = E.note
E.SetEntry("tikal")
local ft, nt = E.faceCombo and E.faceCombo.enabled, E.faceNote and E.faceNote.text
E.SetEntry("sonic")
local fs = E.faceCombo and E.faceCombo.enabled
check(fe == false and ne == "Dr. Eggman has no faces in the game's code: no face animations." and sfE == false and
    noteE == "Dr. Eggman has no faces in the game's code" and ft == false and
    nt == "Tikal's faces are not in libsa1 yet: no face animations." and fs == true,
    "(W4) the face column greyed on Dr. Eggman's (\"%s\") and Tikal's (\"%s\") wheels, a face refused with the reason; Sonic's "
    .. "stays on", tostring(ne), tostring(nt))

-- W5: an Eggman follower and a Tikal follower play the same slot of their own wheels (feat/cl_follower.lua's own record)
local C = GSA1.Spawn("sonic")
frames(2)
C = GSA1.Char
local F1 = { id = 501, kind = 1, name = "eggman", title = "Dr. Eggman", uid = 1, follower = true, target = { type = "me" } }
local F2 = { id = 502, kind = 4, name = "tikal", title = "Tikal", uid = 2, follower = true, target = { type = "me" } }
local keepList, keepById = Fo.list, Fo.byId
Fo.list, Fo.byId = { F1, F2 }, { [501] = F1, [502] = F2 }
R.calls, R.state = {}, {}
W.lists = {}
local okP = W.PlayBody(C, W.WheelOf("sonic").pages[1][6], 1, 6, "a test", nil, "sonic")       -- Sonic's slot 6: s_furatsuki0
for _ = 1, 4 do Fo.EmoteThink(SysTime() + 1) M.T = M.T + 0.25 end
local e1, e2 = calls_of("Emote", 501), calls_of("Emote", 502)
Fo.list, Fo.byId = keepList, keepById
Fo.emote = nil
check(okP and #e1 >= 1 and e1[1][3] == "x0" and #e2 >= 1 and e2[1][3] == "e2",
    "(W5) you play slot 6: the Eggman follower plays his slot 6 (%s: g_g0006_eggman, the laugh), the Tikal follower hers (%s: "
    .. "ev0022_3), through feat/cl_follower.lua's own Fo.EmoteStart / Fo.EmoteThink", e1[1] and tostring(e1[1][3]) or "none",
    e2[1] and tostring(e2[1][3]) or "none")

-- W6: the `file` body on their wheels: only anims/eggman/ and anims/tikal/; it plays through W.FileBody
local asked, played = {}, {}
W.FileBody = {
    Resolve = function(en, name, folder)
        asked[#asked + 1] = tostring(en) .. ":" .. tostring(folder)
        if name == "dance.saanim" then return { name = name, frames = 60, play = "once" } end
    end,
    Play = function(Cx, e, flags, rate) played[#played + 1] = { Cx.id, e.name } return true end,
}
local fslot = { body = "file", name = "dance.saanim" }
W.SlotText(fslot, W.ListOf("eggman"), 40, "eggman")
W.SlotText(fslot, W.ListOf("tikal"), 40, "tikal")
Ce = GSA1.Spawn("eggman")
frames(2)
Ce = GSA1.Char
R.calls = {}
local okF = W.PlayBody(Ce, fslot, 2, 1, "a test", nil, "eggman")
W.FileBody = nil
local fold = table.concat(asked, " ")
check(string.find(fold, "eggman:eggman", 1, true) and string.find(fold, "tikal:tikal", 1, true) and
    not string.find(fold, ":sonic", 1, true) and okF and played[1] and played[1][1] == Ce.id and #calls_of("Emote") == 0,
    "(W6) a file slot on their wheels asks only their own folders (%s) and plays on Dr. Eggman through W.FileBody, no gsa1.Emote", fold)

-- the self-check line: their lists once a session; the pace of the first animation of theirs the wheel plays
local lt0 = log_text()
local first = string.match(lt0, "wheel: self%-check: eggman %d+ entries, tikal %d+; pace not measured yet[^\n]*")
W.paceDone, W.paceProbe = nil, nil
R.calls, R.state = {}, {}
local okE = W.PlayBody(Ce, W.WheelOf("eggman").pages[1][1], 1, 1, "a test", nil, "eggman")
for _ = 1, 40 do W.PaceThink() end
local lt1 = log_text()
local pace = string.match(lt1, "wheel: self%-check: eggman (%d+) entries, tikal (%d+); pace ([%d%.]+) frames per pair over the first (%d+) pairs")
local pn, pm, pf, pp = string.match(lt1, "wheel: self%-check: eggman (%d+) entries, tikal (%d+); pace ([%d%.]+) frames per pair over the first (%d+) pairs")
check(first ~= nil and okE and tonumber(pn) == 9 and tonumber(pm) == 8 and tonumber(pf) == 2 and tonumber(pp) == 30,
    "the wheel's self-check lines: \"%s\" at the first character, then the pace of Dr. Eggman's first animation from the wheel: "
    .. "eggman %s entries, tikal %s, pace %s frames per pair over %s pairs (the mock's queue moves 2 frames a pair)", tostring(first),
    tostring(pn), tostring(pm), tostring(pf), tostring(pp))
GSA1.LogFlush()
check(#M.reported == 0 and not string.find(M.files["gsa1/log.txt"] or "", "Lua error in wheel", 1, true),
    "no Lua error in the wheel's hooks%s", #M.reported > 0 and (": " .. M.reported[1]) or "")
return done()