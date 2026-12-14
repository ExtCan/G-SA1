-- feat_wheel_test.lua - the emote wheel's addon side (round 0.9.4a: addon/lua/gsa1/feat/sh_wheel.lua, cl_wheel.lua,
-- cl_wheel_rows.lua and cl_character.lua's seams GSA1.FilterStick / GSA1.BindOverride; sadc docs/research/
-- faces_wheel_plan.md 6.5 with its Review R.9 / R.16 / R.18, the owner's answers 10.1 and super2_plan.md 10.2's CORRECTED
-- reading) in Garry's Mod's own LuaJIT with a mocked GMod (tests/lua_mock.lua) and a mock of the module's feature "emote"
-- (bind_emote.cpp: every call recorded, the arguments checked) and of feat/cl_faces.lua's GSA1.Faces (the Lua contract of
-- faces_wheel_plan.md 5.5, recorded). Checks (the numbers of 6.5's test list):
--   (1) every gsa1_wheel* setting with its default, each with a control on the "Emote wheel" page;
--   (2) holding the key opens the wheel within a frame; the HUD draws only while it is open; a release at the centre
--       plays nothing;
--   (3) the mouse: InputMouseApply moves the wheel's cursor and returns true, the mouse is zeroed, the 8 directions light
--       slots 1-8, the centre none, the view does not turn; closed: nil;
--   (4) the right stick (XInput's thumb y grows upwards: src/core/pad.cpp) lights a slot, the slot stays lit for
--       gsa1_wheel_stick_keep s after the stick rests, then the centre (0: it stays); a release plays slot 1 once; B cancels;
--   (5) no view turn and no stored turn through GSA1.PadView while open, a camera reset dropped;
--   (6) presses that start while open are held back from GSA1.FilterButtons until released (the chained filter after it
--       never sees them); a jump held before opening stays held; GSA1.ExtraButtons is 0 while open (review R.18);
--   (7) the mouse wheel pages through GSA1.BindOverride while open and leaves gsa1_cam_distance alone; closed it changes
--       the camera distance as before;
--   (8) the wheel key's own bind (TAB = +showscores) is blocked only while a character exists;
--   (9) closing on: the character removed, the vgui cursor, the game UI, typing, GSA1.InputBlocked - nothing plays;
--   (10) pages: empty ones skipped, LB / RB and keys 1-8, "Clear page" survives a reload;
--   (11) storage: the format of faces_wheel_plan.md 8.1 round trip, the face column and the centre line, a missing name
--        kept and shown, a renumbered row found by name, bad lines counted, the mirror; a39 (round 0.9.9a: the old name k_panch0 of k_kimepose0, W.OLD_NAMES) / a54 and
--        a75 / a139 (both s_kimepose0) keep their own keys after a reload (review R.9);
--   (12) the page lists the module's rows by internal name and number, the game's variants folded by dup (two motions with
--        one name are two rows), the find box and the group filter, double-click fills the selected slot, another entry's
--        wheel is editable without a character; the rows that cannot play are greyed with the reason as the tooltip and
--        cannot be assigned (owner answer FQ19);
--   (13) a refusal shows libsa1's reason in the toast and an "emote ... refused" log line ("moving": the stick hint);
--   (14) gsa1_wheel_move 0: GSA1.FilterStick gives 0, 0 only while open;
--   (15) the face trigger (left click, LT): the slot's face animation and its body animation once each, the wheel closes,
--        the release plays nothing; at the centre only the centre's face animation; E-102: the body only; a face the
--        entry cannot show: the body plays and the toast says why; rebinding the trigger moves it;
--   (16) GSA1FaceLibraryChanged: a renamed face is renamed in every slot and the centre, a deleted one cleared, the file
--        saved;
--   (17) the playing animation chosen again -> EmoteStop(STOP_BLEND); "(stop)" -> EmoteStop(STOP_NOW);
--   (18) "loop it" sends EMOTE.LOOP, gsa1_wheel_air 1 sends EMOTE.IN_AIR (0: neither);
--   round 0.9.4b (objects2_plan.md 11.2, the owner's 0.9.4a notes):
--   (19) "Hold the last pose": the per-slot option (default on) reaches the module - an animation that plays once gets
--        gsa1.EMOTE.HOLD, one switched off, looped ("loop it") or looping does not; a module without HOLD gets 0.9.4a's
--        flags; the held pose chosen again (EmoteState HOLDING) -> EmoteStop(STOP_BLEND); the file keeps "nohold"; the
--        page's check box sets it and is greyed for a looping animation;
--   (20) the fonts: made with surface.CreateFont per wheel size and screen (the label, small, big and toast fonts follow
--        gsa1_wheel_size and ScrH), Garry's Mod's own Roboto by default, gsa1_wheel_font picks another; nothing is made
--        while the size and the screen stay (100 frames of the open wheel: no font made), a size seen before reuses its
--        fonts;
--   (21) the design: the highlighted slot lit in the accent colour (Sonic blue; gold for Super Sonic) and fading in, a
--        gold marker on slots with a face animation, the highlighted animation's name in the big font in the centre, the
--        page markers, the open animation and the fade after closing (nothing drawn after it).
--   round 0.9.4e (gsa1_rounds_plan.md 14.1aa; the owner: "An option for hiding the wheel for recording purposes would be
--   great, also being able to change the animation's play rate"):
--   (22) "Hide the wheel" (gsa1_wheel_hidden 1): the HUD draws nothing - no polygon, text, rectangle, colour or font, no
--        fade after the close, no toast - while the mouse, the right stick, keys 1-8, the release, the face trigger and the
--        centre work exactly as usual (the same calls as shown); shown again, the same sequence draws (negative control);
--   (23) the toggle key (gsa1_wheel_hide_key) flips it once per press (held: once; a menu open: not), turning it on shows
--        nothing, turning it off one small note (notification.AddLegacy), both logged; gsa1_wheel_hide_toggle the same; the
--        wheel key, the face trigger and the character's keys are refused as the hide key;
--   (24) the play rate: the slot's (W.SPEEDS) x gsa1_wheel_speed reaches gsa1.Emote's 4th argument (2 x 1 = 2, 2 x 1.5 = 3,
--        1 x 0.5 = 0.5, 0.25 x 0.25 = 1/16, 4 x 4 = 16), the face animation is played as before (no rate), the page's rate
--        box sets it (the file's 9th column; 1x writes none; 8 refused), the centre and the toast say it; a module without
--        feature "emote" 3 gets 0.9.4d's three arguments and the page says why;
--   (25) an old (0.9.4d) wheel file without speeds loads as 1x everywhere (Emote gets 1) and prints back unchanged; bad
--        speeds are bad lines; 0.9.4d's own reader (build/release_0.9.4d's sh_wheel.lua, when present) reads a new file with
--        rates (it ignores the 9th column).
--   API NOTES (round 0.9.4e, lane 094e-gsa1-wheel; files: feat/sh_wheel.lua, feat/cl_wheel.lua, src/module/bind_emote.cpp,
--   this test, tests/feat_emote_binding_test.cpp):
--     module  gsa1.FEATURES.emote = 3 (with libsa1's SA1_API_EMOTE_HOLD; without it 1, as before). gsa1.Emote(id, key
--             [, flags [, speed]]): speed = sa1_emote_item.speed, a multiplier of the game's rate for every entry of the
--             item's chain; nil or 0 = 1 (versions 1 / 2 behaviour); gsa1.EMOTE.SPEED_MIN = 1/64, SPEED_MAX = 16; outside,
--             or not a number: nil, message, "bad_argument" (checked before the character). bind_emote.cpp builds the
--             sa1_emote itself (emote_play_speed: the core's gsa1::emote_play plus the speed; src/core/emote.* unchanged).
--     Lua     W.SPEEDS {0.25 .. 4}, W.SPEED_MIN / MAX 0.25 / 4, W.LIB_SPEED_MIN / MAX 1/64 / 16, W.SPEED_NEEDS {emote 3,
--             0.9.4e}; W.SlotSpeed(slot), W.PlayRate(slot, global) (slot x global, clamped to libsa1's range),
--             W.SpeedText(v) ("2x"), W.ParseSpeed(text) (the file's 9th column), W.SpeedSupported(); slot.speed (nil =
--             1x). W.PlayBody sends the rate only when the module has emote 3. W.ToggleHidden(how) (the note rule: none
--             when hiding, one notification.AddLegacy line when showing again), W.HideKeyThink() (Think hook
--             "gsa1_wheel_hide"), W.Hidden(); console gsa1_wheel_hide_toggle; the editor's E.SetSpeed(v), E.SpeedNote(),
--             E.speedCombo, E.speedNote.
--     ConVars gsa1_wheel_hidden 0 (check box), gsa1_wheel_hide_key 0 (binder + "No hide key"), gsa1_wheel_speed 1
--             (slider 0.25-4) - all on Q menu > Options > G-SA1 > Emote wheel; the per-slot rate is a combo box there.
--     file    data/gsa1/emote_wheel.txt: an optional 9th column "speed" (written only for an animation slot not at 1x;
--             0.25-4; anything else a bad line); files without it load as 1x; 0.9.4d's reader ignores it.
--   and task 3 / review R.18: every W.DEFAULTS slot of the 8 entries resolves by name to an offered entry that played in
--   feat_emote_test.cpp (its build/<target>/emote_lists.txt; skipped with a note when the file is missing), and the
--   generated greyed rows (cl_wheel_rows.lua) are exactly the table rows the disc's catalogue leaves out.
--   round 100-EV (G-SA1 1.0.0-beta1, sadc docs/research/emotes_ev.md 10.2): (26) the cutscene animations - e<n> lines in the
--        file, a 0.9.9g file golden, the fallback by name, the waiting rule (at once / after 3 frames / never, the toast
--        after 0.2 s), a bad disc file said once, the prefetch and the lift option, gsa1_wheel_ev 0, the page's group,
--        Cutscene list, Notes column and previous / next, W.BuildPicker.
--   lua_host tests/feat_wheel_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
-- C2 (1.0.0-beta2; sadc build/research/plan100b2/r2/section.md 3): SHA-1 (FIPS 180-4) of a Lua string, for the numbers of the
-- old releases' files stored in this test (LuaJIT's bit library, 32-bit words); slot_lines keeps a wheel file's slot lines,
-- each cut to its first n tab columns
local function sha1(msg)
    local band, bor, bxor, bnot, rol, lshift, tobit = bit.band, bit.bor, bit.bxor, bit.bnot, bit.rol, bit.lshift, bit.tobit
    local h0, h1, h2, h3, h4 = tobit(0x67452301), tobit(0xEFCDAB89), tobit(0x98BADCFE), tobit(0x10325476), tobit(0xC3D2E1F0)
    local ml = #msg
    local bits, tail = ml * 8, {}
    for i = 7, 0, -1 do tail[#tail + 1] = string.char(math.floor(bits / 2 ^ (8 * i)) % 256) end
    msg = msg .. "\128" .. string.rep("\0", (55 - ml) % 64) .. table.concat(tail)
    local w = {}
    for c = 1, #msg, 64 do
        for i = 0, 15 do
            local b1, b2, b3, b4 = string.byte(msg, c + 4 * i, c + 4 * i + 3)
            w[i] = bor(lshift(b1, 24), lshift(b2, 16), lshift(b3, 8), b4)
        end
        for i = 16, 79 do w[i] = rol(bxor(w[i - 3], w[i - 8], w[i - 14], w[i - 16]), 1) end
        local a, b, cc, dd, e = h0, h1, h2, h3, h4
        for i = 0, 79 do
            local f, k
            if i < 20 then
                f, k = bor(band(b, cc), band(bnot(b), dd)), 0x5A827999
            elseif i < 40 then
                f, k = bxor(b, cc, dd), 0x6ED9EBA1
            elseif i < 60 then
                f, k = bor(band(b, cc), band(b, dd), band(cc, dd)), 0x8F1BBCDC
            else
                f, k = bxor(b, cc, dd), 0xCA62C1D6
            end
            local t = tobit(rol(a, 5) + f + e + k + w[i])
            e, dd, cc, b, a = dd, cc, rol(b, 30), a, t
        end
        h0, h1, h2, h3, h4 = tobit(h0 + a), tobit(h1 + b), tobit(h2 + cc), tobit(h3 + dd), tobit(h4 + e)
    end
    return bit.tohex(h0) .. bit.tohex(h1) .. bit.tohex(h2) .. bit.tohex(h3) .. bit.tohex(h4)
end
local function slot_lines(text, n)
    local out = {}
    for l in string.gmatch(text or "", "[^\n]+") do
        if string.sub(l, 1, 1) ~= "#" and not string.match(l, "^version\t") then
            local f = {}
            for field in string.gmatch(l .. "\t", "([^\t]*)\t") do f[#f + 1] = field end
            out[#out + 1] = table.concat(f, "\t", 1, math.min(n, #f)) .. "\n"
        end
    end
    return table.concat(out)
end
check(sha1("") == "da39a3ee5e6b4b0d3255bfef95601890afd80709" and sha1("abc") == "a9993e364706816aba3e25717850c26c9cd0d89d" and
    sha1("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq") == "84983e441c3bd26ebaae4aa1f95129e5e54670f1",
    "C2: the test's SHA-1 gives FIPS 180-4's three reference values (one block, the empty string, two blocks)")
print("G-SA1 feat_wheel_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")

local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end

-- only this feature's files (the faces' contract is stubbed below: faces_wheel_plan.md 5.5)
local real_list = host_list
host_list = function(dir, pat)
    local out = real_list and real_list(dir, pat) or {}
    if string.find(dir, "/gsa1/feat$") then
        local keep = {}
        for _, n in ipairs(out) do
            if string.find(n, "_wheel[%w_]*%.lua$") or n == "sh_skins.lua" then keep[#keep + 1] = n end      -- (1.0.0: the skins' rows and wheels come from the registry)
        end
        return keep
    end
    return out
end

-- the mock module's feature "emote" ------------------------------------------------------------------------------------------
GSA1 = nil
local G = M.module({ features = { emote = 3 } })       -- 0.9.4e: the play rate
local R = { calls = {}, bad = {}, refuse = nil, state = {}, pad = { connected = false, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0,
            yaw = 0, pitch = 0, reset = false } }
local function rec(name, ...) R.calls[#R.calls + 1] = { name, ... } end
local function calls_of(name)
    local out = {}
    for _, c in ipairs(R.calls) do
        if c[1] == name then out[#out + 1] = c end
    end
    return out
end
local function reset_calls()
    R.calls = {}
    R.state = {}
end
G.EMOTE = { LOOP = 0x100, IN_AIR = 4, KEEP_INPUT = 8, NO_PROPS = 0x10, NO_TRAIL = 2, CHAIN = 1, STOP_NOW = 0,
            STOP_BLEND = 1, STATE_NONE = 0, STATE_PLAYING = 1, STATE_ENDING = 2, ROW = 0, EXTRA = 1, FORM_NORMAL = 0,
            FORM_SUPER = 1, F_NEEDS_PROP = 1, F_HOLD = 2, F_SUPER_ONLY = 4, F_BOARD = 8, F_OTHER_OBJECT = 0x10,
            F_EXTRA = 0x20, HOLD = 0x20, STATE_HOLDING = 3,       -- version 2 (0.9.4b): HOLD, STATE_HOLDING
            SPEED_MIN = 1 / 64, SPEED_MAX = 16 }                  -- version 3 (0.9.4e): Emote's play rate
-- the catalogues: { key, name, frames, play, group, dup (1-based position of the first, 0 none) } per (kind, form)
local function L(rows)
    local out = { n = #rows }
    for i, r in ipairs(rows) do
        local src = string.sub(r[1], 1, 1) == "x" and 1 or 0
        out[i] = { key = r[1], source = src, index = tonumber(string.sub(r[1], 2)), name = r[2], label = "LABEL_" .. r[2],
                   frames = r[3], play = r[4], group = r[5], class = 0, flags = 0, dup = r[6] or 0,
                   dup_key = "" }
    end
    return out
end
local SONIC = {
    { "a0", "s_wait0", 32, "loop", "stand" }, { "a3", "s_wait3", 66, "once", "idle" }, { "a5", "s_wait_a1", 39, "once", "idle" },
    { "a14", "s_spin0", 8, "loop", "ball" }, { "a15", "s_spin0", 8, "loop", "ball", 4 },
    { "a26", "s_rollfly", 33, "loop", "air" }, { "a47", "s_tukamari0", 20, "once", "setpiece" },
    { "a70", "s_zitabata", 30, "loop", "air" }, { "a75", "s_kimepose0", 65, "once", "pose" },
    { "a76", "s_kimepose1", 50, "loop", "pose" }, { "a81", "s_furatsuki0", 60, "loop", "idle" },
    { "a84", "s_awa0", 40, "once", "swim" },
}
local SUPER = {
    { "a3", "s_wait3", 66, "once", "idle" }, { "a5", "s_wait_a1", 39, "once", "idle" }, { "a75", "s_kimepose0", 65, "once", "pose" },
    { "a81", "s_furatsuki0", 60, "loop", "idle" }, { "a130", "ss_wait0", 32, "loop", "super" },
    { "a131", "ss_move0", 8, "loop", "super" }, { "a132", "ss_move1", 8, "loop", "super" },
    { "a133", "ss_move2", 8, "loop", "super" }, { "a134", "ss_move2", 8, "loop", "super", 8 },
    { "a139", "s_kimepose0", 65, "once", "pose", 3 },
}
local LISTS = {
    ["0:0"] = L(SONIC), ["0:1"] = L(SUPER), ["8:0"] = L(SUPER), ["8:1"] = L(SUPER),
    ["2:0"] = L({ { "a5", "m_wait_a1", 39, "once", "idle" }, { "a33", "m_rollfly0", 33, "loop", "air" },
                  { "a37", "m_flyup", 20, "loop", "air" }, { "a43", "m_atack_1", 20, "once", "attack" },
                  { "a54", "m_kimepose0", 65, "once", "pose" }, { "a56", "m_losepose0", 65, "once", "pose" },
                  { "a94", "m_zitabata", 30, "loop", "air" }, { "x0", "m_taiki0", 90, "once", "idle" } }),
    ["3:0"] = L({ { "a5", "k_wait_a1", 39, "once", "idle" }, { "a30", "k_rollfly0", 33, "loop", "air" },
                  { "a39", "k_kimepose0", 75, "hold", "pose" }, { "a40", "k_kimepose1", 14, "once", "pose" },
                  { "a54", "k_panch0", 32, "once", "attack" }, { "a56", "k_panch2", 32, "once", "attack" },
                  { "x0", "k_taiki0", 40, "once", "idle" }, { "x1", "k_taiki1", 16, "loop", "idle" },
                  { "x2", "k_wait_b1", 40, "loop", "idle" }, { "x3", "k_item_fg1", 23, "loop", "idle" } }),
    ["5:0"] = L({ { "a5", "a_wait_a1", 39, "once", "idle" }, { "a42", "a_kimepose0", 65, "once", "pose" },
                  { "a81", "a_attack1", 20, "once", "attack" }, { "a85", "a_rollat0", 20, "loop", "attack" },
                  { "a87", "a_rollat2", 20, "loop", "attack" }, { "x0", "a_taiki0", 40, "once", "idle" },
                  { "x1", "a_kakure0", 40, "once", "idle" }, { "x2", "a_mogura1", 40, "once", "idle" } }),
    ["6:0"] = L({ { "a43", "e_wait2", 39, "loop", "stand" }, { "a46", "e_wwait0", 39, "loop", "stand" },
                  { "a49", "e_hover1", 20, "loop", "air" }, { "a62", "e_shoot0", 20, "once", "attack" },
                  { "a67", "e_taiki0", 90, "once", "pose" }, { "a77", "e_item_f1", 40, "once", "idle" },
                  { "a80", "e_item_g1", 40, "once", "idle" }, { "x0", "e_kimepose0", 90, "once", "pose" } }),
    ["7:0"] = L({ { "a2", "b_wait_a1", 39, "once", "idle" }, { "a47", "b_zitabata0", 30, "loop", "air" },
                  { "a48", "b_kimepose0", 65, "once", "pose" }, { "a60", "b_joysmall", 40, "once", "pose" },
                  { "a61", "b_joymiddle", 40, "once", "pose" }, { "a62", "b_joybig0", 40, "once", "pose" },
                  { "a92", "b_wwait0", 40, "loop", "swim" }, { "x0", "b_item_u0", 40, "once", "idle" },
                  { "x1", "b_item_u1", 40, "once", "idle" } }),
}
local function int_in(v, lo, hi) return type(v) == "number" and v == math.floor(v) and v >= lo and v <= hi end
function G.EmoteList(kind, form)
    rec("EmoteList", kind, form)
    if not int_in(kind, 0, 8) or not (form == nil or int_in(form, 0, 1)) then
        R.bad[#R.bad + 1] = "EmoteList"
        return nil, "EmoteList(kind, form)", "bad_argument"
    end
    local l = LISTS[kind .. ":" .. (form or 0)]
    if not l then return { n = 0 } end
    -- a fresh copy each call (the module makes new tables)
    local out = { n = l.n }
    for i = 1, l.n do
        local e = {}
        for k, v in pairs(l[i]) do e[k] = v end
        out[i] = e
    end
    return out
end
function G.Emote(id, key, flags, speed, ...)
    rec("Emote", id, key, flags, speed)
    local known = 0x100 + 4 + 8 + 0x10 + 2 + (G.EMOTE.HOLD and 0x20 or 0)
    -- 0.9.4e (bind_emote.cpp): speed nil, 0 (= 1) or 1/64..16; only with feature "emote" 3
    local speed_ok = speed == nil or (type(speed) == "number" and (speed == 0 or (speed >= 1 / 64 and speed <= 16)) and
        (tonumber(G.FEATURES.emote) or 0) >= 3)
    if not (int_in(id, 1, 1e9) and type(key) == "string" and string.match(key, "^[ax]%d+$") and
        (flags == nil or (int_in(flags, 0, 0xFFFF) and bit.band(flags, bit.bnot(known)) == 0)) and speed_ok and
        select("#", ...) == 0) then
        R.bad[#R.bad + 1] = "Emote"
        return nil, "unknown animation key", "bad_argument"
    end
    if R.refuse then return nil, R.refuse, "unsupported" end
    R.state[id] = { 1, key }
    return true
end
function G.EmoteStop(id, how)
    rec("EmoteStop", id, how)
    if not (int_in(id, 1, 1e9) and (how == nil or how == 0 or how == 1)) then
        R.bad[#R.bad + 1] = "EmoteStop"
        return nil, "EmoteStop(id, how)", "bad_argument"
    end
    R.state[id] = nil
    return true
end
function G.EmoteState(id)
    local s = R.state[id]
    if not s then return 0, nil, -1, 0 end
    return s[1], s[2], 0, 3
end
function G.PadPoll(dt, paused, out)
    out = out or {}
    for k, v in pairs(R.pad) do out[k] = v end
    out.active, out.buttons, out.sx, out.sy = R.pad.active or false, R.pad.buttons or 0, 0, 0
    return out
end

-- the faces' contract (feat/cl_faces.lua, faces_wheel_plan.md 5.5), recorded
local FACES = { { name = "Happy" }, { name = "Blink" }, { name = "Surprised" }, { name = "Talk" }, { name = "Shock" },
                { name = "Eyes closed" }, { name = "Sad" }, { name = "Sleepy" }, { name = "Angry talk" } }
local NO_FACE = { gamma = true, supersonic = true, supersonic_general = true }
local function faces_stub()
    return {
        Library = function() return FACES end,
        Find = function(name)
            for _, f in ipairs(FACES) do if f.name == name then return f end end
        end,
        HasFaces = function(entry) return not NO_FACE[entry] end,
        CanShow = function(name, entry)
            if entry == "big" and (name == "Happy" or name == "Surprised") then return false, "Big can't show b" end
            return true
        end,
        Play = function(C, name, why)
            rec("FacePlay", C and C.id, name, why)
            return true
        end,
        Stop = function(C) rec("FaceStop", C and C.id) end,
    }
end

-- the GMod parts the feature uses that lua_mock.lua does not have
local keys, binds, codes = {}, {}, {}
local KEYNAMES = { [67] = "TAB", [107] = "MOUSE1", [108] = "MOUSE2", [17] = "G", [16] = "F", [65] = "SPACE", [33] = "W" }
input = {
    IsButtonDown = function(code) return keys[code] == true end,
    IsKeyDown = function(code) return keys[code] == true end,
    IsMouseDown = function(code) return keys[code] == true end,
    LookupBinding = function(b) return binds[b] end,
    GetKeyCode = function(name) return codes[name] end,
    GetKeyName = function(code) return KEYNAMES[code] or ("key" .. tostring(code)) end,
    LookupKeyBinding = function(code) if code == 67 then return "+showscores" end end,
}
binds["+jump"], codes["SPACE"] = "SPACE", 65
binds["+forward"], codes["W"] = "W", 33
binds["+attack"], codes["MOUSE1"] = "MOUSE1", 107
M.player.IsTyping = function() return M.typing == true end
local cursor, blocked = false, false
vgui.CursorVisible = function() return cursor end
local polys = 0
surface.DrawPoly = function() polys = polys + 1 end
surface.SetFont = function() end
surface.GetTextSize = function(s) return #tostring(s) * 8, 16 end
-- 0.9.4b: the fonts made (surface.CreateFont: name, data) and what the HUD draws (colours, texts, rectangles)
local fonts_made = {}
surface.CreateFont = function(name, data) fonts_made[#fonts_made + 1] = { name = name, data = data } end
local drawcol, drawn = { 0, 0, 0, 0 }, { colours = {}, texts = {}, rects = 0 }
surface.SetDrawColor = function(r, g, b, a)
    drawcol = { r, g, b, a }
    drawn.colours[#drawn.colours + 1] = drawcol
end
surface.DrawRect = function() drawn.rects = drawn.rects + 1 end
draw.SimpleText = function(text, font, x, y, col)
    drawn.texts[#drawn.texts + 1] = { text = text, font = font, x = x, y = y, a = col and col.a }
end
local function reset_drawn() drawn = { colours = {}, texts = {}, rects = 0 } end
local KEY_TAB, MOUSE_LEFT, MOUSE_RIGHT = 67, 107, 108

-- 1. loading and the settings ---------------------------------------------------------------------------------------------------
M.included = {}
local ok_load, err_load = pcall(M.load, "autorun/gsa1_autorun.lua")
local ferr = GSA1 and GSA1.FeatureFileErrors or {}
local W = GSA1 and GSA1.Wheel
check(ok_load and #ferr == 0 and W ~= nil and W.BuildPage ~= nil and W.UNPLAYABLE ~= nil,
    "the autorun loads feat/sh_wheel.lua, cl_wheel.lua and cl_wheel_rows.lua (%s)", ok_load and
    table.concat(GSA1.FeatureFiles or {}, " ") or tostring(err_load or ferr[1]))
if not (ok_load and W) then return done() end
GSA1.Faces = faces_stub()
local prevBlocked = GSA1.InputBlocked
GSA1.InputBlocked = function() return blocked end
local WANT = {
    gsa1_wheel = { "1", 0, 1 }, gsa1_wheel_key = { "67", 0, 511 }, gsa1_wheel_pad = { "2", 0, 0x30000 },
    gsa1_wheel_face_key = { "107", 0, 511 }, gsa1_wheel_face_pad = { "65536", 0, 0x30000 },
    gsa1_wheel_mouse = { "1", 0.25, 4 }, gsa1_wheel_deadzone = { "0.5", 0.2, 0.9 }, gsa1_wheel_stick_keep = { "0.5", 0, 2 },
    gsa1_wheel_size = { "1", 0.5, 2 }, gsa1_wheel_opacity = { "0.75", 0.2, 1 }, gsa1_wheel_move = { "1", 0, 1 },
    gsa1_wheel_air = { "0", 0, 1 }, gsa1_wheel_tap = { "0", 0, 1 }, gsa1_wheel_toast = { "1", 0, 1 },
    gsa1_wheel_summary = { "", nil, nil },
    gsa1_wheel_font = { "0", 0, 3 },                -- 0.9.4b
    gsa1_wheel_hidden = { "0", 0, 1 }, gsa1_wheel_hide_key = { "0", 0, 511 }, gsa1_wheel_speed = { "1", 0.25, 4 },  -- 0.9.4e
    gsa1_wheel_ev = { "1", 0, 1 }, gsa1_wheel_ev_lift = { "1", 0, 1 },                                   -- round 100-EV
    gsa1_wheel_ev_lines = { "1", 0, 4 },                                                                  -- 1.0.0-beta2
}
local bad = {}
for name, w in pairs(WANT) do
    local c = M.convars[name]
    if not (c and c.client and c.save and c.v == w[1] and c.lo == w[2] and c.hi == w[3] and GSA1.CONVARS[name]) then
        bad[#bad + 1] = name
    end
end
local mine = 0
for name in pairs(GSA1.CONVARS) do if string.find(name, "^gsa1_wheel") then mine = mine + 1 end end
table.sort(bad)
check(#bad == 0 and mine == 22, "(1) 22 client settings with faces_wheel_plan.md 7.1's defaults (TAB, D-pad down, the left "
    .. "mouse button and LT, sensitivity 1, dead zone 0.5, keep 0.5 s, size 1, background 0.75, moving on, in the air off, "
    .. "tap off, the toast on, the read-only mirror; 0.9.4b: the font 0 = Roboto; 0.9.4e: hidden 0, no hide key, play rate "
    .. "1; round 100-EV: the cutscene animations offered, lifted onto the floor; 1.0.0-beta2: the cutscenes' lines in "
    .. "English, 0-4)%s (%d)",
    #bad > 0 and (": wrong " .. table.concat(bad, " ")) or "", mine)

-- the page: every setting has a control (vgui stand-ins record the calls)
local made = {}
local METHODS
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
M.menu = {}
M.run_hook("PopulateToolMenu")
local entry
for _, e in ipairs(M.menu) do
    if e.class == "gsa1_feat_wheel" then entry = e end
end
check(entry and entry.name == "Emote wheel" and entry.category == "G-SA1", "the page Options -> G-SA1 -> Emote wheel")
GSA1.LoadModule()
GSA1.World.state, GSA1.World.info = "applied", { min_z = -10000 }
GSA1.worldMap, GSA1.worldInfo = game.GetMap(), { min_z = -10000 }
local E, panel
local function build_page()
    made = {}
    panel = standin("DForm")
    entry.cpanel(panel)
    E = W.editor
end
if entry then
    build_page()
    local bound, combos = {}, {}
    for _, P in ipairs(made) do
        for _, c in ipairs(P.calls) do
            if (c[1] == "CheckBox" or c[1] == "NumSlider") and type(c[3]) == "string" then bound[c[3]] = true end
            if c[1] == "Button" and c[3] == "gsa1_wheel_key" then bound.key_none = true end
            if c[1] == "Button" and c[3] == "gsa1_wheel_face_key" then bound.face_none = true end
            if c[1] == "Button" and c[3] == "gsa1_wheel_hide_key" then bound.hide_none = true end      -- 0.9.4e
        end
        if P.convar then bound[P.convar] = true end
        if P.kind == "ComboBox" and P.OnSelect then combos[#combos + 1] = P end
    end
    -- the combo boxes that set a ConVar (OnSelect -> RunConsoleCommand)
    for _, P in ipairs(combos) do
        local before = { pad = M.convars.gsa1_wheel_pad.v, fpad = M.convars.gsa1_wheel_face_pad.v,
                         font = M.convars.gsa1_wheel_font.v, lines = M.convars.gsa1_wheel_ev_lines.v }
        pcall(P.OnSelect, P, 1, "x", "8")
        if M.convars.gsa1_wheel_pad.v == "8" then bound.gsa1_wheel_pad = true end
        if M.convars.gsa1_wheel_face_pad.v == "8" then bound.gsa1_wheel_face_pad = true end
        if M.convars.gsa1_wheel_font.v == "8" then bound.gsa1_wheel_font = true end
        if M.convars.gsa1_wheel_ev_lines.v == "8" then bound.gsa1_wheel_ev_lines = true end     -- (1.0.0-beta2)
        M.convars.gsa1_wheel_pad.v, M.convars.gsa1_wheel_face_pad.v = before.pad, before.fpad
        M.convars.gsa1_wheel_font.v, M.convars.gsa1_wheel_ev_lines.v = before.font, before.lines
    end
    -- the page's own combos (character, face, group) took "8" too: back to a clean state
    M.files[W.FILE] = nil
    W.data = nil
    W.Load()
    E.groupValue = "All"
    local missing = {}
    for name in pairs(WANT) do
        if not bound[name] and name ~= "gsa1_wheel_summary" then missing[#missing + 1] = name end
    end
    table.sort(missing)
    local status = table.concat(W.StatusLines(E), "\n")
    check(#missing == 0 and bound.key_none and bound.face_none and bound.hide_none and
        string.find(status, "your changed wheels", 1, true) ~= nil,
        "(1) every setting has a control on the page (check boxes, sliders, three key binders with \"No key\" - 0.9.4e: the "
        .. "hide key -, the two controller combos) and the status shows the read-only mirror%s", #missing > 0 and
        (": missing " .. table.concat(missing, " ")) or "")
end

-- a character ------------------------------------------------------------------------------------------------------------------
local function frames(n, dt)
    for _ = 1, n or 1 do M.frame(dt or 1 / 60) end
end
local function log_has(pat)
    GSA1.LogFlush()
    return string.find(M.files["gsa1/log.txt"] or "", pat) ~= nil
end
local function spawn(name)
    GSA1.Spawn(name)
    frames(2)
    return GSA1.Char
end
local C = spawn("sonic")
check(C ~= nil and C.name == "sonic", "Sonic spawned (the wheel's entry: sonic)")
if not C then return done() end
local function open()
    keys[KEY_TAB] = true
    frames(1)
end
local function release()
    keys[KEY_TAB] = nil
    frames(1)
end
local function emotes() return calls_of("Emote") end

local CMD = {}
CMD.__index = CMD
function CMD:SetMouseX(v) self.mx = v end
function CMD:SetMouseY(v) self.my = v end
function CMD:GetViewAngles() return Angle(10, 20, 0) end
function CMD:SetViewAngles(a) self.set = (self.set or 0) + 1 end
function CMD:GetMouseX() return 0 end
function CMD:GetMouseY() return 0 end
local function newcmd() return setmetatable({}, CMD) end

-- 2. opening, the HUD, a release at the centre --------------------------------------------------------------------------------
do
reset_calls()
polys = 0
M.run_hook("HUDPaint")
local closed_polys = polys
open()
local opened = W.open
polys = 0
M.run_hook("HUDPaint")
local open_polys = polys
release()
-- 0.9.4b: after the close the wheel fades out for W.CLOSE_TIME, then nothing is drawn
polys = 0
M.run_hook("HUDPaint")
local fade_polys = polys
frames(math.ceil(W.CLOSE_TIME * 60) + 2)
polys = 0
M.run_hook("HUDPaint")
local after_polys = polys
check(closed_polys == 0 and opened and open_polys >= 49 and not W.open and #emotes() == 0 and fade_polys > 0 and
    after_polys == 0,
    "(2) holding TAB opens the wheel in the same frame; the HUD draws only while it is open (%d polygons: 8 sectors x 6 and "
    .. "the centre; %d closed) and fades out after the close (%d polygons, then %d); a release with nothing highlighted "
    .. "plays nothing (%d calls)", open_polys, closed_polys, fade_polys, after_polys, #emotes())

end
-- 3. the mouse ----------------------------------------------------------------------------------------------------------------------
do
local cmd = newcmd()
local closed_r = M.run_hook("InputMouseApply", cmd, 0, -400, Angle())
open()
local r = M.run_hook("InputMouseApply", cmd, 0, -400, Angle())
local lit1 = W.sel
local dirs = { { 0, -400 }, { 300, -300 }, { 400, 0 }, { 300, 300 }, { 0, 400 }, { -300, 300 }, { -400, 0 }, { -300, -300 } }
local got = {}
for i, d in ipairs(dirs) do
    W.cx, W.cy, W.sel = 0, 0, 0
    M.run_hook("InputMouseApply", cmd, d[1], d[2], Angle())
    got[i] = W.sel
end
W.cx, W.cy, W.sel = 0, 0, 0
M.run_hook("InputMouseApply", cmd, 60, 0, Angle())
local centre = W.sel
release()
check(closed_r == nil and r == true and cmd.mx == 0 and cmd.my == 0 and lit1 == 1 and table.concat(got, " ") ==
    "1 2 3 4 5 6 7 8" and centre == 0 and cmd.set == nil,
    "(3) InputMouseApply(cmd, 0, -400) returns true, zeroes the mouse and lights slot 1; the 8 directions light slots %s; "
    .. "a small move stays in the centre (%d); the view is never set; closed: nil", table.concat(got, " "), centre)

end
-- 4. the right stick ---------------------------------------------------------------------------------------------------------------
do
reset_calls()
R.pad = { connected = true, raw = 0, rx = 0, ry = 1, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }
open()
frames(1)
local s_up = W.sel
R.pad.rx, R.pad.ry = 0, 0
frames(10)                -- 10 / 60 s < gsa1_wheel_stick_keep 0.5
local s_kept = W.sel
frames(30)                -- past 0.5 s
local s_after = W.sel
R.pad.ry = 1
frames(1)
R.pad.ry = 0
RunConsoleCommand("gsa1_wheel_stick_keep", "0")
frames(40)
local s_zero = W.sel
RunConsoleCommand("gsa1_wheel_stick_keep", "0.5")
release()
local e1 = emotes()
check(s_up == 1 and s_kept == 1 and s_after == 0 and s_zero == 1 and #e1 == 1 and e1[1][2] == C.id and e1[1][3] == "a75" and
    e1[1][4] == G.EMOTE.HOLD, "(4) the right stick up (XInput's ry +1) lights slot 1; at rest it stays lit for 0.5 s (%d), then the "
    .. "centre (%d); with keep 0 it stays (%d); the release plays slot 1 once: Emote(%s, %s, %s)", s_kept, s_after, s_zero,
    tostring(e1[1] and e1[1][2]), tostring(e1[1] and e1[1][3]), tostring(e1[1] and e1[1][4]))
reset_calls()
open()
R.pad.ry = 1
frames(1)
R.pad.ry, R.pad.raw = 0, W.PAD_B
frames(1)
local b_closed = not W.open
R.pad.raw = 0
release()
check(b_closed and #emotes() == 0, "(4) B cancels: the wheel closes and the release plays nothing")

end
-- 5. the controller's view turn and camera reset while open ------------------------------------------------------------------
do
R.pad = { connected = true, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 25, pitch = 5, reset = true }
open()
GSA1.PadUpdate(false)           -- a turn and a reset pending (cl_pad.lua)
local c5 = newcmd()
GSA1.PadView(c5)
local while_open = c5.set
R.pad.yaw, R.pad.pitch, R.pad.reset = 0, 0, false
release()
GSA1.PadUpdate(false)
local c6 = newcmd()
GSA1.PadView(c6)
check(while_open == nil and c6.set == nil, "(5) a pad turn and a camera reset while open: the view is not set then, and "
    .. "nothing pending turns it after the close (the original PadView used them up through the stand-in)")
R.pad = { connected = false, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }

end
-- 6. buttons while open: GSA1.FilterButtons (through the real input path: CreateMove -> the tick), GSA1.ExtraButtons -----------
do
local seen = {}
local realPrev = W.prevFilter
W.prevFilter = function(Cc, b)
    seen[#seen + 1] = { b, W.open }
    return realPrev and realPrev(Cc, b) or b
end
local JUMP, ACTION, SA1L = 1, 2, 8
local function tick_buttons() return M.ticks.last and M.ticks.last.buttons or -1 end
M.keys = IN_JUMP
frames(3)                                         -- jump held before opening
local f0 = tick_buttons()
open()
M.keys = IN_JUMP + IN_DUCK                        -- the action press starts while open
frames(3)
local f1 = tick_buttons()
R.pad = { connected = true, active = true, buttons = SA1L, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0,
          reset = false }
frames(3)                                         -- SA1 L (LB on the controller) while open
local f2 = tick_buttons()
R.pad = { connected = false, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }
release()
frames(3)
local f3 = tick_buttons()                         -- the action still held after the close: held back
M.keys = IN_JUMP
frames(3)
local f4 = tick_buttons()
M.keys = IN_JUMP + IN_DUCK                        -- a new press after the close goes through
frames(3)
local f5 = tick_buttons()
M.keys = 0
frames(3)
W.prevFilter = realPrev
local sees_action = false
for _, x in ipairs(seen) do
    if x[2] and bit.band(x[1], ACTION) ~= 0 then sees_action = true end
end
local extra_prev = W.prevExtra
W.prevExtra = function() return ACTION end
open()
local ex_open = GSA1.ExtraButtons(C)
release()
local ex_closed = GSA1.ExtraButtons(C)
W.prevExtra = extra_prev
check(f0 == JUMP and f1 == JUMP and f2 == JUMP and f3 == JUMP and f4 == JUMP and f5 == JUMP + ACTION and not sees_action
    and ex_open == 0 and ex_closed == ACTION, "(6) a press that starts while open is held back until released (the game "
    .. "gets %d, %d, %d, then %d after the release and %d for a new press) and the filter chained after the wheel's never "
    .. "sees it; SA1 L is held back; a jump held before opening stays held (%d); the interact key's synthetic press "
    .. "(GSA1.ExtraButtons) is 0 while open, %d after", f1, f2, f3, f4, f5, f0, ex_closed)

end
-- 7. the mouse wheel ----------------------------------------------------------------------------------------------------------------
do
local w7 = W.Edit("sonic")
w7.pages[2][1] = { body = "a3", name = "s_wait3" }
W.Save()
local cam0 = GSA1.cv.cam_dist:GetFloat()
open()
local p0 = W.page
M.run_hook("PlayerBindPress", M.player, "invnext", true, 113)
local p1 = W.page
local cam1 = GSA1.cv.cam_dist:GetFloat()
release()
M.run_hook("PlayerBindPress", M.player, "invnext", true, 113)
local cam2 = GSA1.cv.cam_dist:GetFloat()
GSA1.cv.cam_dist:SetFloat(cam0)
check(p0 == 1 and p1 == 2 and cam1 == cam0 and cam2 == cam0 + 20, "(7) the mouse wheel through GSA1.BindOverride turns "
    .. "the page while open (%d -> %d) and leaves gsa1_cam_distance alone (%g); closed it changes the camera distance as "
    .. "before (%g -> %g)", p0, p1, cam1, cam0, cam2)

end
-- 8. TAB's own bind ---------------------------------------------------------------------------------------------------------------
do
local b_with = M.run_hook("PlayerBindPress", M.player, "+showscores", true, KEY_TAB)
local b_other = M.run_hook("PlayerBindPress", M.player, "+showscores", true, 22)
GSA1.Remove(true)
local b_without = M.run_hook("PlayerBindPress", M.player, "+showscores", true, KEY_TAB)
C = spawn("sonic")
check(b_with == true and b_other == nil and b_without == nil, "(8) TAB's bind (the scoreboard) is blocked while a character "
    .. "exists and only then; another key's bind is not")

end
-- 9. closing without playing --------------------------------------------------------------------------------------------------
do
local function try_close(setup, undo, what)
    reset_calls()
    open()
    W.sel = 1
    setup()
    frames(1)
    local closed = not W.open
    undo()
    release()
    return closed and #emotes() == 0, what
end
local res9 = {}
res9[#res9 + 1] = { try_close(function() cursor = true end, function() cursor = false end, "the vgui cursor") }
res9[#res9 + 1] = { try_close(function() M.ui = true end, function() M.ui = false end, "the game UI") }
res9[#res9 + 1] = { try_close(function() M.typing = true end, function() M.typing = false end, "typing") }
res9[#res9 + 1] = { try_close(function() blocked = true end, function() blocked = false end, "GSA1.InputBlocked") }
reset_calls()
open()
W.sel = 1
GSA1.Remove(true)
frames(1)
local removed_ok = not W.open
release()
res9[#res9 + 1] = { removed_ok and #emotes() == 0, "the character removed" }
C = spawn("sonic")
local fails9 = {}
for _, x in ipairs(res9) do if not x[1] then fails9[#fails9 + 1] = x[2] end end
check(#fails9 == 0, "(9) the wheel closes and nothing plays on: the vgui cursor, the game UI, typing, GSA1.InputBlocked, "
    .. "the character removed%s", #fails9 > 0 and (": failed " .. table.concat(fails9, ", ")) or "")

end
-- 10. pages -----------------------------------------------------------------------------------------------------------------------
do
local w10 = W.Edit("sonic")
w10.pages[2] = {}
for s = 1, 8 do w10.pages[2][s] = {} end
w10.pages[3][2] = { body = "a5", name = "s_wait_a1" }
W.Save()
R.pad = { connected = true, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }
open()
R.pad.raw = W.PAD_RB
frames(1)
local pr = W.page
R.pad.raw = 0
frames(1)
R.pad.raw = W.PAD_RB
frames(1)
local pr2 = W.page
R.pad.raw = W.PAD_LB
frames(1)
local pl = W.page
R.pad.raw = 0
keys[(KEY_1 or 2) + 3] = true
frames(1)
local k4 = W.sel
keys[(KEY_1 or 2) + 3] = nil
W.sel = 0
release()
R.pad = { connected = false, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }
-- "Clear page" survives a reload
E.SetEntry("sonic")
E.SetPage(1)
E.ClearPage()
W.data = nil
W.Load()
local survived = not W.PageUsed(W.WheelOf("sonic"), 1)
check(pr == 3 and pr2 == 1 and pl == 3 and k4 == 4 and survived, "(10) pages: RB skips the empty page 2 (1 -> %d), turns "
    .. "round (%d), LB back (%d); key 4 lights slot %d; \"Clear page\" survives a reload (page 1 empty, no defaults)", pr,
    pr2, pl, k4)
W.ResetEntry("sonic")

end
-- 11. storage --------------------------------------------------------------------------------------------------------------------
do
local text11 = table.concat({
    "# comment", "version\t1",
    "sonic\t1\t1\ta75\ts_kimepose0\tHappy\tloop\t",
    "sonic\t1\t2\ta3\ts_kimepose0\t-\t-\t",           -- renumbered: a3 is s_wait3 now, the name finds a75
    "sonic\t1\t3\ta200\ts_nothing\t-\t-\t",            -- a name found nowhere: kept, shown missing
    "sonic\t1\t4\tstop\t-\t-\t-\t",
    "sonic\t0\t0\t-\t-\tBlink\t-\t",
    "knuckles\t1\t1\ta39\tk_panch0\t-\t-\t",
    "knuckles\t1\t2\ta54\tk_panch0\t-\t-\t",
    "supersonic\t1\t1\ta75\ts_kimepose0\t-\t-\t",
    "supersonic\t1\t2\ta139\ts_kimepose0\t-\t-\t",
    "tails\t9\t1\ta3\tx\t-\t-\t",                       -- bad: page 9
    "nobody\t1\t1\ta3\tx\t-\t-\t",                      -- bad: no such entry
    "sonic\t1\t5\ta3",                                  -- bad: too few columns
}, "\n") .. "\n"
M.files[W.FILE] = text11
W.data = nil
W.Load()
local ws = W.WheelOf("sonic")
local ls = W.ListOf("sonic")
local s1, s2, s3 = ws.pages[1][1], ws.pages[1][2], ws.pages[1][3]
local e2 = W.Resolve(ls, s2.body, s2.name)
local miss = W.SlotText(s3, ls, 30)
local rt = W.Serialize(W.data)
local again = W.Parse(rt)
local rt2 = W.Serialize(again)
local lk = W.ListOf("knuckles")
local wk = W.WheelOf("knuckles")
local k39 = W.Resolve(lk, wk.pages[1][1].body, wk.pages[1][1].name)
local k54 = W.Resolve(lk, wk.pages[1][2].body, wk.pages[1][2].name)
local lsu = W.ListOf("supersonic")
local wsu = W.WheelOf("supersonic")
local u75 = W.Resolve(lsu, wsu.pages[1][1].body, wsu.pages[1][1].name)
local u139 = W.Resolve(lsu, wsu.pages[1][2].body, wsu.pages[1][2].name)
W.Save()
W.data = nil
W.Load()
local k39b = W.Resolve(lk, W.WheelOf("knuckles").pages[1][1].body, W.WheelOf("knuckles").pages[1][1].name)
local k54b = W.Resolve(lk, W.WheelOf("knuckles").pages[1][2].body, W.WheelOf("knuckles").pages[1][2].name)
local u139b = W.Resolve(lsu, W.WheelOf("supersonic").pages[1][2].body, W.WheelOf("supersonic").pages[1][2].name)
local kept = string.find(M.files[W.FILE], "sonic\t1\t3\ta200\ts_nothing\t", 1, true) ~= nil
-- round 0.9.9a: the top of Knuckles' wheel is his level clear pose (row 39), not its way back to standing (row 40); the real first punch is row 54
check(W.DEFAULTS.knuckles[1].body == "a39" and W.DEFAULTS.knuckles[1].name == "k_kimepose0" and W.DEFAULTS.knuckles[6].body == "a54" and W.DEFAULTS.knuckles[6].name == "k_panch0",
    "(11) the top of Knuckles' default wheel is k_kimepose0 a39 (%s %s), its punch k_panch0 a54 (%s %s)", tostring(W.DEFAULTS.knuckles[1].body), tostring(W.DEFAULTS.knuckles[1].name),
    tostring(W.DEFAULTS.knuckles[6].body), tostring(W.DEFAULTS.knuckles[6].name))
check(s1.body == "a75" and s1.face == "Happy" and s1.loop == true and ws.centre.face == "Blink" and e2 and e2.key == "a75"
    and miss == "missing: s_nothing" and kept and s3.body == "a200" and ws.pages[1][4].body == "stop" and rt == rt2 and
    W.badLines == 0 and k39b and k39b.key == "a39" and k54b and k54b.key == "a54" and u139b and u139b.key == "a139",
    "(11) the file: the face and loop columns and the centre line (%s, %s, %s); a renumbered row found by its name "
    .. "(a3 s_kimepose0 -> %s); a name found nowhere kept and shown (\"%s\"); a round trip is identical; a39 saved as k_panch0 (its old name) stays on a39, a54 k_panch0 and "
    .. "s_kimepose0 a75 / a139 keep their own keys after a reload (%s %s %s %s)", tostring(s1.body), tostring(s1.face),
    tostring(ws.centre.face), e2 and e2.key or "nil", miss, k39 and k39.key or "nil", k54 and k54.key or "nil",
    u75 and u75.key or "nil", u139 and u139.key or "nil")
local _, bad11 = W.Parse(text11)
local mirror = M.convars.gsa1_wheel_summary.v
check(bad11 == 3 and string.find(mirror, "sonic %d+/33") ~= nil and string.find(mirror, "knuckles 2/33", 1, true) ~= nil and
    string.find(mirror, "supersonic 2/33", 1, true) ~= nil, "(11) bad lines counted (%d of 3: a page 9, an unknown entry, "
    .. "too few columns); the read-only mirror gsa1_wheel_summary = \"%s\"", bad11, mirror)
M.files[W.FILE] = nil
W.data = nil
W.Load()

end
-- 12. the page's list ---------------------------------------------------------------------------------------------------------
do
GSA1.Remove(true)
build_page()
E.SetEntry("knuckles")
local function line_of(name, num)
    for _, l in ipairs(E.list.lines) do
        if l.cols[2] == name and (num == nil or l.cols[1] == num) then return l end
    end
end
local kp39, kp54 = line_of("k_kimepose0", "39"), line_of("k_panch0", "54")
E.SetEntry("sonic")
local nlines = #E.list.lines
local spin = 0
for _, l in ipairs(E.list.lines) do if l.cols[2] == "s_spin0" then spin = spin + 1 end end
local spinLine = line_of("s_spin0")
local grey40 = line_of("(no label) STG02_0C9E2060", "40")
local grey130 = line_of("ss_wait0", "130")
E.find.value = "kimepose0"
E.Fill()
local found = #E.list.lines
E.find.value = "81"
E.Fill()
local found81 = #E.list.lines == 1 and E.list.lines[1].cols[2] == "s_furatsuki0"
E.find.value = ""
E.groupValue = "air"
E.Fill()
local air = #E.list.lines
E.groupValue = "not usable yet"
E.Fill()
local notusable = #E.list.lines
E.groupValue = "All"
E.Fill()
-- double-click into the selected slot (page 1 slot 3), then the next slot is selected
E.Select(3)
local l3 = line_of("s_awa0")
E.list.DoDoubleClick(E.list, 1, l3)
local w12 = W.WheelOf("sonic")
local put = w12.pages[1][3]
local nextSel = E.sel
-- a greyed row cannot go on the wheel
local before40 = W.WheelOf("sonic").pages[1][4].body
if grey40 then E.list.DoDoubleClick(E.list, 1, grey40) end
local after40 = W.WheelOf("sonic").pages[1][4].body
check(kp39 ~= nil and kp54 ~= nil and spin == 1 and spinLine and string.find(spinLine.tooltip or "", "+1 variant", 1, true)
    and found == 2 and found81 and air == 2 and put.body == "a84" and put.name == "s_awa0" and nextSel == 4 and
    GSA1.Char == nil, "(12) the page lists the rows by internal name and number (%d for Sonic); Knuckles' k_kimepose0 39 "
    .. "and k_panch0 54 are two rows, Sonic's s_spin0 variants one (\"%s\"); the find box (\"kimepose0\": %d (a75 and the greyed 139), \"81\": %s) and the group "
    .. "filter (air: %d) work; a double-click fills the selected slot (p1 s3 = %s) and selects the next (%d); edited "
    .. "without a character", nlines, spinLine and spinLine.tooltip or "?", found, tostring(found81), air,
    tostring(put.body), nextSel)
check(grey40 ~= nil and grey40.gsa1Row and grey40.gsa1Row.greyed ~= nil and string.find(grey40.tooltip or "",
    "Windy Valley", 1, true) and grey130 and string.find(grey130.tooltip or "", "Super Sonic", 1, true) and
    after40 == before40 and notusable == 35, "(12) owner answer FQ19: the rows that cannot play are listed greyed with "
    .. "the reason as the tooltip (\"%s\"), %d for Sonic, and a double-click does not put one on the wheel",
    grey40 and grey40.tooltip or "missing", notusable)
-- C5 (1.0.0-beta2; the owner's answer 54): no SA Tools label in a row's tooltip, even from a module that still gives one (this mock gives every row
-- the label "LABEL_<name>")
local tips, labelled = 0, 0
for _, l in ipairs(E.list.lines) do
    if l.tooltip then tips = tips + 1 end
    if string.find(l.tooltip or "", "LABEL_", 1, true) then labelled = labelled + 1 end
end
check(tips == #E.list.lines and tips > 0 and labelled == 0, "C5: no row's tooltip carries the catalogue's label (%d rows with a tooltip, %d with a "
    .. "label; the mock gives every row one)", tips, labelled)
W.ResetEntry("sonic")
C = spawn("sonic")

end
-- 13. a refusal -------------------------------------------------------------------------------------------------------------------
do
reset_calls()
R.refuse = "moving"
open()
W.sel = 1
release()
local toast13 = W.toastText or ""
R.refuse = nil
check(#emotes() == 1 and string.find(toast13, "moving", 1, true) and string.find(toast13, "let go of the stick", 1, true) and
    log_has("emote%s+s_kimepose0 refused %(unsupported%): moving"), "(13) a refusal: the toast gives libsa1's reason "
    .. "(\"%s\") and an \"emote ... refused\" log line", toast13)

end
-- 14. "stop while choosing" -------------------------------------------------------------------------------------------------------
do
RunConsoleCommand("gsa1_wheel_move", "0")
local cx1, cy1 = GSA1.FilterStick(C, 0.5, 0.25)
open()
local ox, oy = GSA1.FilterStick(C, 0.5, 0.25)
release()
RunConsoleCommand("gsa1_wheel_move", "1")
open()
local mx, my = GSA1.FilterStick(C, 0.5, 0.25)
release()
check(cx1 == 0.5 and cy1 == 0.25 and ox == 0 and oy == 0 and mx == 0.5 and my == 0.25, "(14) gsa1_wheel_move 0: "
    .. "GSA1.FilterStick gives 0, 0 only while the wheel is open (closed: the stick; with 1: the stick while open)")

end
-- 15. the face trigger ---------------------------------------------------------------------------------------------------------
do
local function face_calls() return calls_of("FacePlay") end
local function trigger_click()
    keys[MOUSE_LEFT] = true
    frames(1)
    keys[MOUSE_LEFT] = nil
end
reset_calls()
open()
W.sel = 1
trigger_click()
local closed15 = not W.open
release()
local e15, f15 = emotes(), face_calls()
check(closed15 and #e15 == 1 and e15[1][3] == "a75" and #f15 == 1 and f15[1][2] == C.id and f15[1][3] == "Happy" and
    f15[1][4] == "wheel", "(15) the left click in the open wheel on slot 1 (s_kimepose0 with Happy): Emote(a75) and "
    .. "GSA1.Faces.Play(C, Happy, wheel) once each, the wheel closes and the release plays nothing more (%d / %d calls)",
    #e15, #f15)
reset_calls()
R.pad = { connected = true, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }
open()
W.sel = 1
R.pad.raw = 0x10000
frames(1)
R.pad.raw = 0
release()
local eLT, fLT = emotes(), face_calls()
reset_calls()
open()
W.sel = 0
trigger_click()
release()
local eC, fC = emotes(), face_calls()
check(#eLT == 1 and #fLT == 1 and #eC == 0 and #fC == 1 and fC[1][3] == "Happy", "(15) LT (pad bit 0x10000) the same; "
    .. "at the centre only the centre's face animation (%s), no body animation", fC[1] and fC[1][3] or "none")
GSA1.Remove(true)
C = spawn("gamma")
reset_calls()
open()
W.sel = 1
trigger_click()
release()
local eG, fG = emotes(), face_calls()
GSA1.Remove(true)
C = spawn("big")
local wb = W.Edit("big")
wb.pages[1][1].face = "Happy"           -- a face Big cannot show
reset_calls()
open()
W.sel = 1
trigger_click()
release()
local eB, fB = emotes(), face_calls()
local toastB = W.toastText or ""
W.ResetEntry("big")
GSA1.Remove(true)
C = spawn("sonic")
RunConsoleCommand("gsa1_wheel_face_key", "16")
RunConsoleCommand("gsa1_wheel_face_pad", "131072")
reset_calls()
open()
W.sel = 1
trigger_click()                         -- the left click is no trigger now
local still = W.open
keys[16] = true
frames(1)
keys[16] = nil
release()
local eR, fR = emotes(), face_calls()
RunConsoleCommand("gsa1_wheel_face_key", "107")
RunConsoleCommand("gsa1_wheel_face_pad", "65536")
check(#eG == 1 and #fG == 0 and #eB == 1 and #fB == 0 and string.find(toastB, "Big can't show b", 1, true) and still and
    #eR == 1 and #fR == 1, "(15) E-102: the body only; Big with a face he cannot show: the body plays and the toast says "
    .. "why (\"%s\"); rebound to F / RT: the left click does nothing, F triggers", toastB)
R.pad = { connected = false, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }

end
-- 16. the face library changed ----------------------------------------------------------------------------------------------------
do
local w16 = W.Edit("sonic")
w16.pages[2][1] = { body = "a3", name = "s_wait3", face = "Happy" }
W.Save()
hook.Run("GSA1FaceLibraryChanged", { renamed = { Happy = "Grin" }, deleted = { Blink = true } })
local s16 = W.WheelOf("sonic")
local t16 = W.WheelOf("tails")
local file16 = M.files[W.FILE] or ""
check(s16.pages[1][1].face == "Grin" and s16.pages[2][1].face == "Grin" and s16.centre.face == "Grin" and
    s16.pages[1][3].face == nil and t16.pages[1][1].face == "Grin" and t16.pages[1][4].face == nil and
    string.find(file16, "\tGrin\t", 1, true) and not string.find(file16, "\tHappy\t", 1, true),
    "(16) GSA1FaceLibraryChanged: Happy renamed to Grin in every slot and the centre (also in a wheel still on its "
    .. "defaults), Blink deleted -> cleared, the file saved")
M.files[W.FILE] = nil
W.data = nil
W.Load()

end
-- 17. the playing one again, "(stop)" ------------------------------------------------------------------------------------------------
do
reset_calls()
open()
W.sel = 1
release()                         -- plays a75
R.calls = {}
open()
W.sel = 1
release()                         -- the playing one again
local stops = calls_of("EmoteStop")
local e17 = #emotes()
local w17 = W.Edit("sonic")
w17.pages[1][2] = { body = "stop" }
W.Save()
reset_calls()
open()
W.sel = 2
release()
local stops2 = calls_of("EmoteStop")
check(e17 == 0 and #emotes() == 0 and #stops == 1 and stops[1][3] == 1 and #stops2 == 1 and stops2[1][3] == 0,
    "(17) the playing animation chosen again -> EmoteStop(id, STOP_BLEND); \"(stop)\" -> EmoteStop(id, STOP_NOW)")
W.ResetEntry("sonic")

end
-- 18. "loop it", "in the air" ----------------------------------------------------------------------------------------------------
do
local w18 = W.Edit("sonic")
w18.pages[1][3].loop = true
W.Save()
reset_calls()
open()
W.sel = 3
release()
local fl1 = emotes()[1]
RunConsoleCommand("gsa1_wheel_air", "1")
R.state = {}
reset_calls()
open()
W.sel = 5
release()
local fl2 = emotes()[1]
RunConsoleCommand("gsa1_wheel_air", "0")
R.state = {}
reset_calls()
open()
W.sel = 5
release()
local fl3 = emotes()[1]
W.ResetEntry("sonic")
check(fl1 and fl1[3] == "a5" and fl1[4] == 0x100 and fl2 and fl2[3] == "a70" and fl2[4] == 4 and fl3 and fl3[4] == 0,
    "(18) \"loop it\" sends EMOTE.LOOP (%s), gsa1_wheel_air 1 sends EMOTE.IN_AIR (%s), 0 neither (%s)",
    tostring(fl1 and fl1[4]), tostring(fl2 and fl2[4]), tostring(fl3 and fl3[4]))

end
-- 19. "Hold the last pose" (round 0.9.4b, objects2_plan.md 11.2) ----------------------------------------------------------------
do
local HOLD, LOOP = G.EMOTE.HOLD, G.EMOTE.LOOP
local pure = W.HoldApplies({}, { play = "once" }) and W.HoldApplies({}, { play = "hold" }) and
    not W.HoldApplies({}, { play = "loop" }) and not W.HoldApplies({ loop = true }, { play = "once" }) and
    not W.HoldApplies({ nohold = true }, { play = "once" }) and not W.HoldApplies({}, nil)
W.ResetEntry("sonic")
reset_calls()
open()
W.sel = 1                                   -- a75 s_kimepose0, plays once: holds by default
release()
local f1 = emotes()[1]
local toast19 = W.toastText or ""
local logged = log_has("played s_kimepose0 %(#75%) from page 1 slot 1 of Sonic's wheel %(release%), holds its last pose")
-- the held pose chosen again: back to standing with a blend
R.state[C.id] = { 3, "a75" }                -- EmoteState: HOLDING
R.calls = {}
open()
W.sel = 1
release()
local again = calls_of("EmoteStop")
local again_e = #emotes()
R.state = {}
-- the page's check box: switched off for slot 1 -> the file keeps "nohold", the release sends no HOLD
build_page()
E.SetEntry("sonic")
E.Select(1)
local function last_of(P, name)
    local v
    for _, c in ipairs(P and P.calls or {}) do if c[1] == name then v = c[2] end end
    return v
end
local checked1 = last_of(E.holdBox, "SetChecked")
local enabled1 = last_of(E.holdBox, "SetEnabled")
if E.holdBox and E.holdBox.OnChange then E.holdBox.OnChange(E.holdBox, false) end
local file19 = M.files[W.FILE] or ""
local off_note = E.HoldNote()
reset_calls()
open()
W.sel = 1
release()
local f2 = emotes()[1]
R.state = {}
W.data = nil
W.Load()
local kept = W.WheelOf("sonic").pages[1][1].nohold == true
-- a looping animation (slot 4: a26 s_rollfly loops) gets no HOLD, and its box is greyed
E.Select(4)
local enabled4 = last_of(E.holdBox, "SetEnabled")
reset_calls()
open()
W.sel = 4
release()
local f4 = emotes()[1]
R.state = {}
-- an animation from the console (gsa1_emote) holds too
reset_calls()
M.cmds.gsa1_emote(nil, "gsa1_emote", { "s_kimepose0" }, "s_kimepose0")
local fc = emotes()[1]
R.state = {}
-- a module without HOLD (0.9.4a's feature "emote" 1): 0.9.4a's flags
G.EMOTE.HOLD = nil
reset_calls()
open()
W.sel = 2                                   -- a3 s_wait3, once
release()
local f0 = emotes()[1]
local old_note = E.HoldNote()
G.EMOTE.HOLD = HOLD
R.state = {}
-- the file's options column: "loop,nohold" both ways
local parsed, badp = W.Parse("sonic\t1\t2\ta3\ts_wait3\t-\tloop,nohold\t\n")
local ps = parsed.sonic and parsed.sonic.pages[1][2]
local back = W.Serialize(parsed)
check(pure and f1 and f1[3] == "a75" and f1[4] == HOLD and string.find(toast19, "holds the pose", 1, true) and logged and
    again_e == 0 and #again == 1 and again[1][3] == G.EMOTE.STOP_BLEND,
    "(19) \"Hold the last pose\" is on by default: an animation that plays once is sent with gsa1.EMOTE.HOLD (a75: %s; "
    .. "the toast \"%s\", the log says so); the held pose chosen again (HOLDING) -> EmoteStop(STOP_BLEND)",
    tostring(f1 and f1[4]), toast19)
check(checked1 == true and enabled1 == true and string.find(file19, "sonic\t1\t1\ta75\ts_kimepose0\tHappy\tnohold\t", 1, true)
    and f2 and f2[4] == 0 and kept and string.find(off_note, "back to standing", 1, true) and enabled4 == false and
    f4 and f4[3] == "a26" and f4[4] == 0 and fc and fc[3] == "a75" and fc[4] == HOLD,
    "(19) the page's check box (on and enabled for a75) switched off: the file keeps \"nohold\" and the release sends %s "
    .. "(kept after a reload: %s); greyed for a looping animation (a26 sends %s); gsa1_emote s_kimepose0 holds (%s)",
    tostring(f2 and f2[4]), tostring(kept), tostring(f4 and f4[4]), tostring(fc and fc[4]))
check(f0 and f0[3] == "a3" and f0[4] == 0 and string.find(old_note, "0.9.4b", 1, true) and badp == 0 and ps and
    ps.loop == true and ps.nohold == true and string.find(back, "\tloop,nohold\t", 1, true),
    "(19) a module without HOLD gets 0.9.4a's flags (%s) and the page says why; the file's options \"loop,nohold\" parse "
    .. "and print back", tostring(f0 and f0[4]))
W.ResetEntry("sonic")

end
-- 20. the fonts follow the wheel's size and the screen; none is made per frame (round 0.9.4b) ------------------------------
do
local function made_since(n0)
    local out = {}
    for i = n0 + 1, #fonts_made do out[#out + 1] = fonts_made[i] end
    return out
end
local function size_of(name)
    for _, f in ipairs(fonts_made) do if f.name == name then return f.data.size end end
end
local function paint(n)
    for _ = 1, n or 1 do M.run_hook("HUDPaint") end
end
W.fontMade, W.fontH, W.geo = {}, nil, nil
fonts_made = {}
RunConsoleCommand("gsa1_wheel_size", "1")
open()
W.sel = 1
paint(3)
local first = made_since(0)
local faces = {}
for _, f in ipairs(first) do faces[f.data.font] = true end
local label1, big1 = W.font.label, W.font.big
local px1 = { label = size_of(label1), big = size_of(big1), small = size_of(W.font.small) }
local n0 = #fonts_made
for _ = 1, 100 do
    M.frame()
    paint(1)
end
local per_frame = #fonts_made - n0
RunConsoleCommand("gsa1_wheel_size", "2")
paint(2)
local made2 = #made_since(n0)
local px2 = { label = size_of(W.font.label), big = size_of(W.font.big), small = size_of(W.font.small) }
local label_texts = 0
reset_drawn()
paint(1)
for _, t in ipairs(drawn.texts) do if t.font == W.font.label then label_texts = label_texts + 1 end end
local n2 = #fonts_made
RunConsoleCommand("gsa1_wheel_size", "1")
paint(2)
local reused = #fonts_made == n2 and W.font.label == label1
RunConsoleCommand("gsa1_wheel_size", "0.5")
paint(1)
local px05 = size_of(W.font.label)
RunConsoleCommand("gsa1_wheel_size", "1")
RunConsoleCommand("gsa1_wheel_font", "1")
local n3 = #fonts_made
paint(1)
local segoe = made_since(n3)
local segoe_ok = #segoe == 4
for _, f in ipairs(segoe) do segoe_ok = segoe_ok and f.data.font == "Segoe UI" end
RunConsoleCommand("gsa1_wheel_font", "0")
-- a new screen: the fonts are made again at the new height
M.scrh = 720
M.run_hook("OnScreenSizeChanged", 3440, 1440)
local n4 = #fonts_made
paint(1)
local px720 = size_of(W.font.label)
local made720 = #made_since(n4)
M.scrh = 1440
M.run_hook("OnScreenSizeChanged", 3440, 720)
paint(1)
release()
R.state = {}
local ratio = px2.label / px1.label
check(#first == 4 and faces["Roboto Cn"] and faces["Roboto"] and faces["Roboto Bk"] and W.FontData("big", 0, 40).font ==
    "Roboto Cn" and per_frame == 0 and made2 == 3 and
    ratio > 1.85 and ratio < 2.15 and px2.big > px1.big * 1.85 and px2.small > px1.small * 1.8 and reused and px05 and
    px05 < px1.label * 0.6 and label_texts == 16,
    "(20) the fonts: %d made at the first draw (Garry's Mod's own Roboto: Roboto Cn / Roboto / Roboto Bk); %d made in 100 "
    .. "more frames; size 2: %d new (the toast's follows the screen only), label %d -> %d px (x%.2f), big %d -> %d, small %d -> %d, the 8 labels drawn with it "
    .. "(%d texts with their shadows); size 1 again reuses the first fonts (%s); size 0.5: label %s px", #first, per_frame,
    made2, px1.label or -1, px2.label or -1, ratio, px1.big or -1, px2.big or -1, px1.small or -1, px2.small or -1,
    label_texts, tostring(reused), tostring(px05))
check(segoe_ok and made720 == 4 and px720 and math.abs(px720 - px1.label / 2) <= 2,
    "(20) gsa1_wheel_font 1 makes the Segoe UI fonts; a screen of 720 lines makes them again at half the size (label %s px)",
    tostring(px720))

end
-- 21. the design: lit slot, accent colours, face markers, the centre, page markers, the animations (round 0.9.4b) --------------
do
local function paint(n)
    for _ = 1, n or 1 do M.run_hook("HUDPaint") end
end
local function has_colour(rgb, amin, amax)
    for _, c in ipairs(drawn.colours) do
        if c[1] == rgb[1] and c[2] == rgb[2] and c[3] == rgb[3] and (c[4] or 0) >= amin and (c[4] or 0) <= (amax or 255) then
            return true
        end
    end
    return false
end
local function count_colour(rgb)
    local n = 0
    for _, c in ipairs(drawn.colours) do
        if c[1] == rgb[1] and c[2] == rgb[2] and c[3] == rgb[3] then n = n + 1 end
    end
    return n
end
W.ResetEntry("sonic")
reset_drawn()
open()
paint(1)
local bg0 = drawn.colours[1] and drawn.colours[1][4] or -1    -- the first sector's glass at the start of the opening
W.sel = 1
for _ = 1, 12 do
    M.frame()
    paint(1)
end
reset_drawn()
paint(1)
local bg1 = drawn.colours[1] and drawn.colours[1][4] or -1
local blue = W.COLOURS.sonic
local lit_blue = has_colour(blue, 190)
local glow1 = W.glow[1] or 0
local marks = count_colour({ 255, 206, 72 })
local big
for _, t in ipairs(drawn.texts) do if t.font == W.font.big and t.text == "s_kimepose0" then big = t end end
local rects1 = drawn.rects
-- another slot: the highlight fades over, it does not jump
W.sel = 2
paint(1)
local g1, g2 = W.glow[1] or 0, W.glow[2] or 0
paint(12)
local g1b, g2b = W.glow[1] or 0, W.glow[2] or 0
-- the mouse: a pointer toward it
M.run_hook("InputMouseApply", newcmd(), 400, 0, Angle())
reset_drawn()
paint(1)
local pointer = has_colour(blue, 230, 230) and W.pointDeg ~= nil
-- Sonic turned Super: gold
C.superForm = true
reset_drawn()
paint(1)
local gold_lit = has_colour(W.GOLD, 190) and not has_colour(blue, 190)
C.superForm = nil
-- a second page: page markers above the wheel
local w21 = W.Edit("sonic")
w21.pages[2][1] = { body = "a3", name = "s_wait3" }
W.wheel = W.WheelOf("sonic")
reset_drawn()
paint(1)
local rects2 = drawn.rects
-- every shape runs clockwise on screen (surface.DrawPoly draws nothing otherwise)
local geo = W.Geometry()
local wrong_way, shapes = 0, 0
local function clockwise(list)
    for _, q in ipairs(list) do
        shapes = shapes + 1
        if W.PolyArea2(q) <= 0 then wrong_way = wrong_way + 1 end
    end
end
for sl = 1, 8 do
    clockwise(geo.sectors[sl])
    clockwise(geo.rims[sl])
    clockwise(geo.lit[sl])
    clockwise(geo.litRims[sl])
    clockwise({ geo.marks[sl] })
    clockwise({ W.NeedlePoly(geo, sl * 45 - 30) })
end
clockwise(geo.ring)
clockwise(geo.seps)
clockwise({ geo.disc })
W.Close("test", false)
release()
W.fadeFrom = nil
W.ResetEntry("sonic")
R.state = {}
check(bg0 == 0 and bg1 > 180 and lit_blue and glow1 > 0.95 and marks == 5 and big ~= nil and rects1 == 0 and rects2 == 2 and
    W.Accent("supersonic")[1] == W.GOLD[1] and W.Accent("supersonic_general")[3] == W.GOLD[3],
    "(21) the wheel opens from transparent (glass alpha %s, then %s); the highlighted slot is lit in Sonic blue (glow %.2f); "
    .. "the 5 slots with a face animation carry a gold marker (%d); the centre shows \"s_kimepose0\" in the big font; page "
    .. "markers only with more than one page (%d, then %d); both Super Sonic entries are gold", tostring(bg0),
    tostring(bg1), glow1, marks, rects1, rects2)
check(g1 > 0.5 and g1 < 0.99 and g2 > 0.05 and g2 < 0.5 and g1b < 0.02 and g2b > 0.95 and pointer and gold_lit and
    wrong_way == 0 and shapes > 250,
    "(21) the highlight fades from slot 1 to slot 2 (first frame %.2f / %.2f, then %.2f / %.2f); the mouse shows a pointer; "
    .. "Sonic turned Super lights the wheel in gold; all %d shapes run clockwise on screen (%d do not)", g1, g2, g1b, g2b,
    shapes, wrong_way)

end
-- 22. "Hide the wheel" (round 0.9.4e): it works as usual and draws nothing --------------------------------------------------
local function trigger_click22()
    keys[MOUSE_LEFT] = true
    frames(1)
    keys[MOUSE_LEFT] = nil
end
-- one run of the wheel with every input (the same for hidden and shown): what played and what was drawn
local function wheel_run()
    W.ResetEntry("sonic")
    reset_calls()
    R.state = {}
    polys = 0
    reset_drawn()
    local fonts0 = #fonts_made
    W.fontMade, W.fontH, W.geo = {}, nil, nil
    W.toastText, W.toastUntil = nil, 0
    local out = {}
    -- the mouse lights slot 1, the release plays it
    open()
    M.run_hook("HUDPaint")
    local cmd = newcmd()
    out.mouse = M.run_hook("InputMouseApply", cmd, 0, -400, Angle())
    out.mouseZero = cmd.mx == 0 and cmd.my == 0
    out.sel1 = W.sel
    for _ = 1, 10 do
        M.frame()
        M.run_hook("HUDPaint")
    end
    release()
    out.fadeAfterRelease = W.fadeFrom ~= nil
    for _ = 1, 3 do
        M.frame()
        M.run_hook("HUDPaint")
    end
    -- the right stick lights slot 3 (right), the release plays it
    R.state = {}
    R.pad = { connected = true, raw = 0, rx = 1, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }
    open()
    frames(1)
    out.stick = W.sel
    M.run_hook("HUDPaint")
    release()
    R.pad = { connected = false, raw = 0, rx = 0, ry = 0, lx = 0, ly = 0, yaw = 0, pitch = 0, reset = false }
    -- key 5 lights slot 5, the face trigger plays its animation with its face (slot 5: a70 with Shock)
    R.state = {}
    open()
    keys[(KEY_1 or 2) + 4] = true
    frames(1)
    keys[(KEY_1 or 2) + 4] = nil
    out.key5 = W.sel
    M.run_hook("HUDPaint")
    trigger_click22()
    out.closedByFace = not W.open
    release()
    -- the centre: the face trigger plays only the centre's face animation (Happy)
    open()
    W.sel = 0
    M.run_hook("HUDPaint")
    trigger_click22()
    release()
    for _ = 1, 3 do
        M.frame()
        M.run_hook("HUDPaint")
    end
    local e, f = {}, {}
    for _, c in ipairs(calls_of("Emote")) do e[#e + 1] = c[3] end
    for _, c in ipairs(calls_of("FacePlay")) do f[#f + 1] = c[3] end
    out.emotes, out.faces = table.concat(e, " "), table.concat(f, " ")
    out.polys, out.texts, out.rects, out.colours = polys, #drawn.texts, drawn.rects, #drawn.colours
    out.fonts = #fonts_made - fonts0
    out.toastShown = (W.toastUntil or 0) > SysTime()
    R.state = {}
    return out
end
do
RunConsoleCommand("gsa1_wheel_hidden", "1")
local h = wheel_run()
local hlog = log_has("emote%s+played s_kimepose0")
RunConsoleCommand("gsa1_wheel_hidden", "0")
local v = wheel_run()
check(h.mouse == true and h.mouseZero and h.sel1 == 1 and h.stick == 3 and h.key5 == 5 and h.closedByFace and
    h.emotes == "a75 a5 a70" and h.faces == "Shock Happy" and h.emotes == v.emotes and h.faces == v.faces and hlog,
    "(22) hidden, the wheel works exactly as usual: the mouse lights slot %s (the mouse zeroed), the right stick slot %s, "
    .. "key 5 slot %s, the releases and the face trigger play %s with the faces %s, the centre's face alone (shown: %s / "
    .. "%s - the same calls); the session log still says what played", tostring(h.sel1), tostring(h.stick),
    tostring(h.key5), h.emotes, h.faces, v.emotes, v.faces)
check(h.polys == 0 and h.texts == 0 and h.rects == 0 and h.colours == 0 and h.fonts == 0 and not h.fadeAfterRelease and
    not h.toastShown and v.polys > 100 and v.texts > 20 and v.fadeAfterRelease and v.toastShown,
    "(22) hidden, the HUD draws nothing: %d polygons, %d texts, %d rectangles, %d colours, %d fonts made, no fade after the "
    .. "release, no toast (shown, the same run draws %d polygons and %d texts, fades out and shows the toast)", h.polys,
    h.texts, h.rects, h.colours, h.fonts, v.polys, v.texts)
-- hidden while the toast and the fade are on screen: both end at once
W.ResetEntry("sonic")
reset_calls()
open()
W.sel = 1
release()
local before = (W.toastUntil or 0) > SysTime() and W.fadeFrom ~= nil
RunConsoleCommand("gsa1_wheel_hidden", "1")
polys = 0
reset_drawn()
M.run_hook("HUDPaint")
RunConsoleCommand("gsa1_wheel_hidden", "0")
M.run_hook("HUDPaint")
local after = polys == 0 and #drawn.texts == 0 and W.fadeFrom == nil and (W.toastUntil or 0) <= SysTime()
R.state = {}
check(before and after, "(22) hiding while the fade and the toast are on screen ends both at once (nothing drawn then, "
    .. "nothing left over when it is shown again)")

end
-- 23. the hide key (round 0.9.4e) -------------------------------------------------------------------------------------------------
do
local notes = {}
local prevNotification = notification
notification = { AddLegacy = function(text, kind, len) notes[#notes + 1] = { text = text, len = len } end }
local KEY_H = 18
RunConsoleCommand("gsa1_wheel_hide_key", tostring(KEY_H))
local set = M.convars.gsa1_wheel_hide_key.v
local function press(n)
    keys[KEY_H] = true
    frames(n or 1)
    keys[KEY_H] = nil
    frames(1)
end
press(1)
local h1, n1 = M.convars.gsa1_wheel_hidden.v, #notes
local logOn = log_has("emote%s+wheel hidden by the hide key")
press(5)                                        -- held 5 frames: one toggle
local h2, n2 = M.convars.gsa1_wheel_hidden.v, #notes
local noteText = notes[1] and notes[1].text or ""
local logOff = log_has("emote%s+wheel shown by the hide key")
cursor = true                                   -- a menu has the input: the key does nothing
press(1)
local h3 = M.convars.gsa1_wheel_hidden.v
cursor = false
-- the console command: the same toggle and the same rule
M.cmds.gsa1_wheel_hide_toggle(nil, "gsa1_wheel_hide_toggle", {}, "")
local h4, n4 = M.convars.gsa1_wheel_hidden.v, #notes
M.cmds.gsa1_wheel_hide_toggle(nil, "gsa1_wheel_hide_toggle", {}, "")
local h5, n5 = M.convars.gsa1_wheel_hidden.v, #notes
-- refused as the hide key: the wheel key, the face trigger, the jump key (the old key stays); the wheel key and the face
-- trigger refuse the hide key
RunConsoleCommand("gsa1_wheel_hide_key", "67")
local r1 = M.convars.gsa1_wheel_hide_key.v
RunConsoleCommand("gsa1_wheel_hide_key", "107")
local r2 = M.convars.gsa1_wheel_hide_key.v
RunConsoleCommand("gsa1_wheel_hide_key", "65")
local r3 = M.convars.gsa1_wheel_hide_key.v
RunConsoleCommand("gsa1_wheel_key", tostring(KEY_H))
local r4 = M.convars.gsa1_wheel_key.v
RunConsoleCommand("gsa1_wheel_face_key", tostring(KEY_H))
local r5 = M.convars.gsa1_wheel_face_key.v
-- the wheel works while the hide key is held (no interference) and "No hide key" (0) stops the key
RunConsoleCommand("gsa1_wheel_hide_key", "0")
press(1)
local h6 = M.convars.gsa1_wheel_hidden.v
notification = prevNotification
check(set == "18" and h1 == "1" and n1 == 0 and logOn and h2 == "0" and n2 == 1 and
    string.find(noteText, "shown again", 1, true) and logOff and h3 == "0" and h4 == "1" and n4 == 1 and h5 == "0" and
    n5 == 2 and h6 == "0",
    "(23) the hide key: a press hides (%s) and shows NOTHING (%d notes), held it toggles once (%s), turning it off shows one "
    .. "small note (\"%s\"), both logged; with a menu open it does nothing (%s); gsa1_wheel_hide_toggle the same (%s, %d "
    .. "notes; %s, %d); key 0 does nothing (%s)", h1, n1, h2, noteText, h3, h4, n4, h5, n5, h6)
check(r1 == "18" and r2 == "18" and r3 == "18" and r4 == "67" and r5 == "107",
    "(23) refused as the hide key: the wheel key, the face trigger, the jump key (it stays %s, %s, %s); the wheel key and "
    .. "the face trigger refuse the hide key (%s, %s)", r1, r2, r3, r4, r5)

end
-- 24. the play rate (round 0.9.4e): the slot's x gsa1_wheel_speed reaches gsa1.Emote's 4th argument ---------------------------
do
W.ResetEntry("sonic")
local w24 = W.Edit("sonic")
w24.pages[1][1].speed = 2              -- a75 s_kimepose0 (Happy)
w24.pages[1][2].speed = 0.25           -- a3 s_wait3
w24.pages[1][4].speed = 4              -- a26 s_rollfly
W.Save()
local function play_slot(sel)
    R.state = {}
    reset_calls()
    open()
    W.sel = sel
    release()
    local e = emotes()[1]
    R.state = {}
    return e
end
local function rate_of(e) return e and e[5] end
local a1 = play_slot(1)
local toast24 = W.toastText or ""
local log24 = log_has("played s_kimepose0 %(#75%) from page 1 slot 1 of Sonic's wheel %(release%), holds its last pose, at 2x")
RunConsoleCommand("gsa1_wheel_speed", "1.5")
local a2 = play_slot(1)
RunConsoleCommand("gsa1_wheel_speed", "0.5")
local a3 = play_slot(3)                -- a26 s_rollfly: own 1x
RunConsoleCommand("gsa1_wheel_speed", "0.25")
local a4 = play_slot(2)                -- 0.25 x 0.25
RunConsoleCommand("gsa1_wheel_speed", "4")
local a5 = play_slot(4)                -- 4 x 4 = 16 (libsa1's top)
RunConsoleCommand("gsa1_wheel_speed", "1")
-- the face trigger: the body at its rate, the face animation as before (no rate: it keeps its own timing)
reset_calls()
open()
W.sel = 1
keys[MOUSE_LEFT] = true
frames(1)
keys[MOUSE_LEFT] = nil
release()
local fe, ff = emotes()[1], calls_of("FacePlay")[1]
R.state = {}
-- the centre line of the open wheel says the rate
open()
W.sel = 1
local lines = W.CentreLines()
W.Close("test", false)
release()
check(rate_of(a1) == 2 and a1[4] == G.EMOTE.HOLD and string.find(toast24, "at 2x", 1, true) and log24 and
    rate_of(a2) == 3 and rate_of(a3) == 0.5 and math.abs((rate_of(a4) or 0) - 1 / 16) < 1e-9 and rate_of(a5) == 16 and
    fe and rate_of(fe) == 2 and ff and ff[3] == "Happy" and #ff == 4 and string.find(lines[3] or "", "at 2x", 1, true),
    "(24) the slot's rate x gsa1_wheel_speed reaches gsa1.Emote's 4th argument: 2 x 1 = %s (with HOLD; the toast \"%s\" "
    .. "and the log say it), 2 x 1.5 = %s, 1 x 0.5 = %s, 0.25 x 0.25 = %s, 4 x 4 = %s; the face trigger: the body at %s, "
    .. "the face animation Faces.Play(C, %s, wheel) as before; the centre: \"%s\"", tostring(rate_of(a1)), toast24,
    tostring(rate_of(a2)), tostring(rate_of(a3)), tostring(rate_of(a4)), tostring(rate_of(a5)),
    tostring(fe and rate_of(fe)), tostring(ff and ff[3]), tostring(lines[3]))
-- the page: the rate box of the selected slot, the file's 9th column
build_page()
E.SetEntry("sonic")
E.Select(3)                            -- a5 s_wait_a1 (Blink)
local box = E.speedCombo
local nchoices = box and box.choices and #box.choices or 0
local boxOk = box ~= nil and box.OnSelect ~= nil and nchoices == 8
if box and box.OnSelect then box.OnSelect(box, 6, "2x", "2") end
local file24 = M.files[W.FILE] or ""
local col9 = string.find(file24, "sonic\t1\t3\ta5\ts_wait_a1\tBlink\t-\t\t2\n", 1, true) ~= nil
local note24 = E.SpeedNote()
local refused = E.SetSpeed(8) == false and W.WheelOf("sonic").pages[1][3].speed == 2
E.SetSpeed(1)
local file24b = M.files[W.FILE] or ""
local back1 = string.find(file24b, "sonic\t1\t3\ta5\ts_wait_a1\tBlink\t-\t\n", 1, true) ~= nil
W.data = nil
W.Load()
local kept = W.WheelOf("sonic").pages[1][1].speed == 2 and W.WheelOf("sonic").pages[1][3].speed == nil
check(boxOk and col9 and refused and back1 and kept and string.find(note24, "keeps its own timing", 1, true),
    "(24) the page's \"Play rate\" box (%d choices 0.25x-4x) sets the selected slot: the file's 9th column \"2\"; 1x writes "
    .. "none; 8 is refused; kept after a reload; the note: \"%s\"", nchoices, note24)
-- a module without the play rate (feature "emote" 2, 0.9.4d): three arguments, as before; the page says why
G.FEATURES.emote = 2
W.ResetHave()
local o1 = play_slot(1)
local oldNote = E.SpeedNote()
local oldStatus = table.concat(W.StatusLines(E), "\n")
G.FEATURES.emote = 3
W.ResetHave()
check(o1 and o1[3] == "a75" and o1[4] == G.EMOTE.HOLD and o1[5] == nil and string.find(oldNote, "0.9.4e", 1, true) and
    string.find(oldStatus, "0.9.4e", 1, true),
    "(24) a module with feature \"emote\" 2 gets Emote(id, a75, HOLD) without a rate (%s) and the page says play rates "
    .. "need 0.9.4e", tostring(o1 and o1[5]))
W.ResetEntry("sonic")

end
-- 25. an old wheel file (0.9.4d: no speeds) loads as 1x; the 9th column; 0.9.4d's reader --------------------------------------
do
-- C2 (1.0.0-beta2): 0.9.4d's own writer's file (build/release_0.9.4d's sh_wheel.lua W.Serialize of the wheel W094D below),
-- stored here with its SHA-1 so a tree without the release (a scratch copy, the public repository, a clean clone) compares
-- too; with the release here, its writer must make exactly this file again (below)
local OLD_094D_SHA1 = "ed2e63cd01e9d174f413c6905c869e138bb247d2"
local OLD_094D = table.concat({
    "# G-SA1 emote wheel - written by Q menu > Options > G-SA1 > Emote wheel; one line per slot, tab-separated:",
    "# entry  page  slot  body  name  face  options  label",
    "#   entry    a GSA1.CHARACTERS name: sonic tails knuckles amy gamma big supersonic supersonic_general",
    "#   page     1-4 and slot 1-8 (1 = up, then clockwise); page 0 slot 0 = the centre (its body is always \"-\")",
    "#   body     a<row> (an action row) | x<extra> (an extra motion) | stop | - (no body animation)",
    "#   name     the body's internal name (\"-\" for stop / -): the key is used while its entry has this name, else the name",
    "#            finds the entry again (a renumbered row; names are not unique, so never the name alone); a name found",
    "#            nowhere is kept in the file and shown as \"missing: <name>\"",
    "#   face     a face animation's name in face_anims.txt, or \"-\"",
    "#   options  comma list (loop: loop it; nohold: \"Hold the last pose\" off) or \"-\"",
    "#   label    reserved for custom names (later); empty",
    "version\t1",
    "sonic\t1\t1\ta75\ts_kimepose0\tHappy\t-\t",
    "sonic\t1\t2\ta3\ts_wait3\t-\tloop\t",
    "sonic\t1\t3\ta26\ts_rollfly\tSurprised\tnohold\t",
    "sonic\t1\t4\t-\t-\t-\t-\t",
    "sonic\t1\t5\t-\t-\t-\t-\t",
    "sonic\t1\t6\t-\t-\t-\t-\t",
    "sonic\t1\t7\t-\t-\t-\t-\t",
    "sonic\t1\t8\t-\t-\t-\t-\t",
    "sonic\t2\t1\t-\t-\t-\t-\t",
    "sonic\t2\t2\t-\t-\t-\t-\t",
    "sonic\t2\t3\t-\t-\t-\t-\t",
    "sonic\t2\t4\t-\t-\t-\t-\t",
    "sonic\t2\t5\t-\t-\t-\t-\t",
    "sonic\t2\t6\t-\t-\t-\t-\t",
    "sonic\t2\t7\t-\t-\t-\t-\t",
    "sonic\t2\t8\t-\t-\t-\t-\t",
    "sonic\t3\t1\t-\t-\t-\t-\t",
    "sonic\t3\t2\t-\t-\t-\t-\t",
    "sonic\t3\t3\t-\t-\t-\t-\t",
    "sonic\t3\t4\t-\t-\t-\t-\t",
    "sonic\t3\t5\t-\t-\t-\t-\t",
    "sonic\t3\t6\t-\t-\t-\t-\t",
    "sonic\t3\t7\t-\t-\t-\t-\t",
    "sonic\t3\t8\t-\t-\t-\t-\t",
    "sonic\t4\t1\t-\t-\t-\t-\t",
    "sonic\t4\t2\t-\t-\t-\t-\t",
    "sonic\t4\t3\t-\t-\t-\t-\t",
    "sonic\t4\t4\t-\t-\t-\t-\t",
    "sonic\t4\t5\t-\t-\t-\t-\t",
    "sonic\t4\t6\t-\t-\t-\t-\t",
    "sonic\t4\t7\t-\t-\t-\t-\t",
    "sonic\t4\t8\t-\t-\t-\t-\t",
    "sonic\t0\t0\t-\t-\tBlink\t-\t",
}, "\n") .. "\n"
local function W094D(Wx)
    local w4 = Wx.EmptyWheel()
    w4.pages[1][1] = { body = "a75", name = "s_kimepose0", face = "Happy" }
    w4.pages[1][2] = { body = "a3", name = "s_wait3", loop = true }
    w4.pages[1][3] = { body = "a26", name = "s_rollfly", face = "Surprised", nohold = true }
    w4.centre.face = "Blink"
    return w4
end
local old = OLD_094D
check(sha1(old) == OLD_094D_SHA1 and #slot_lines(old, 8) > 0, "(25) C2: the stored copy of 0.9.4d's writer's file is intact "
    .. "(SHA-1 %s)", sha1(old))
M.files[W.FILE] = old
W.data = nil
W.Load()
local ws = W.WheelOf("sonic")
local all1 = true
for p = 1, W.PAGES do
    for sl = 1, W.SLOTS do
        local o = ws.pages[p][sl]
        if o.speed ~= nil or W.SlotSpeed(o) ~= 1 then all1 = false end
    end
end
R.state = {}
reset_calls()
open()
W.sel = 2
release()
local e25 = emotes()[1]
R.state = {}
local out = W.Serialize(W.data)
local same = true
for line in string.gmatch(old, "[^\n]+") do
    if string.sub(line, 1, 6) == "sonic\t" and not string.find(out, line .. "\n", 1, true) then same = false end
end
-- the speed column: good and bad values
local p1, b1 = W.Parse("sonic\t1\t1\ta75\ts_kimepose0\t-\t-\t\t0.5\nsonic\t1\t2\ta3\ts_wait3\t-\t-\t\t1\n")
local p2, b2 = W.Parse("sonic\t1\t1\ta75\ts_kimepose0\t-\t-\t\t8\nsonic\t1\t2\ta3\ts_wait3\t-\t-\t\tfast\n" ..
    "sonic\t1\t3\ta3\ts_wait3\t-\t-\t\t-1\nsonic\t1\t4\ta3\ts_wait3\t-\t-\t\t1e1\n")
local good = b1 == 0 and p1.sonic and p1.sonic.pages[1][1].speed == 0.5 and p1.sonic.pages[1][2].speed == nil
check(all1 and e25 and e25[3] == "a3" and e25[4] == 0x100 and e25[5] == 1 and same and good and b2 == 4,
    "(25) a 0.9.4d wheel file without speeds loads as 1x everywhere (slot 2 plays Emote(a3, LOOP, %s)) and its slot lines "
    .. "print back unchanged; the 9th column \"0.5\" reads 0.5, \"1\" nothing; 8, \"fast\", -1 and 1e1 are bad lines (%d of 4)",
    tostring(e25 and e25[5]), b2)
-- 0.9.4d's own reader takes a file with rates (it reads columns 1-8): loaded in a sandbox from the frozen release.
-- C2 (1.0.0-beta2): what it keeps of the new writer's file (its own writer's output after reading it, made by the release)
-- is stored as numbers: the SHA-1 of that whole file and of its slot lines. Every tree compares the new writer's slot lines,
-- cut to the 8 columns 0.9.4d reads, with the stored number; with the release here its reader runs too.
local R094D_SHA1, R094D_SLOTS_SHA1 = "4d0ce33680460510912d05638d0ade6acd27566d", "0c23aa287ba34cc97a5d2f43f19fb8e76c251868"
local wr = W.EmptyWheel()
wr.pages[1][1] = { body = "a75", name = "s_kimepose0", face = "Happy", speed = 2 }
wr.pages[1][2] = { body = "a3", name = "s_wait3", loop = true, speed = 0.5 }
local newText = W.Serialize({ sonic = wr })
check(sha1(slot_lines(newText, 8)) == R094D_SLOTS_SHA1 and string.find(newText, "\t2\n", 1, true) ~= nil,
    "(25) C2: the new writer's file with rates, cut to the 8 columns 0.9.4d's reader reads, is what 0.9.4d's reader kept of it "
    .. "(slot lines SHA-1 %s, stored from build/release_0.9.4d)", sha1(slot_lines(newText, 8)))
local oldsrc = host_read(tests .. "/../build/release_0.9.4d/addon/lua/gsa1/feat/sh_wheel.lua")
if not oldsrc then
    info("build/release_0.9.4d is not here: 0.9.4d's writer and reader are compared through the file and the numbers stored "
        .. "in this test")
else
    local mine = GSA1
    local W2
    local okOld, errOld = pcall(function()
        GSA1 = { CHARACTERS = mine.CHARACTERS }
        host_load(oldsrc, "sh_wheel_094d.lua")()
        W2 = GSA1.Wheel
    end)
    GSA1 = mine
    local o, ob = nil, -1
    if okOld and W2 and W2.Parse then o, ob = W2.Parse(newText) end
    local back = (o and W2.Serialize) and W2.Serialize(o) or ""
    check(okOld and o and ob == 0 and o.sonic and o.sonic.pages[1][1].body == "a75" and o.sonic.pages[1][1].face == "Happy" and
        o.sonic.pages[1][2].loop == true and string.find(newText, "\t2\n", 1, true) ~= nil and sha1(back) == R094D_SHA1 and
        sha1(slot_lines(back, 8)) == R094D_SLOTS_SHA1,
        "(25) 0.9.4d's reader (the frozen release's sh_wheel.lua) takes a file with rates: %s bad lines, the slots kept "
        .. "(it ignores the 9th column); what it writes back has the stored SHA-1 (%s)%s", tostring(ob), sha1(back),
        okOld and "" or (": " .. tostring(errOld)))
    local made = (okOld and W2 and W2.Serialize) and W2.Serialize({ sonic = W094D(W2) }) or ""
    check(made == OLD_094D and sha1(made) == OLD_094D_SHA1, "(25) C2: 0.9.4d's own writer makes exactly the stored copy "
        .. "(SHA-1 %s)", sha1(made))
end
M.files[W.FILE] = nil
W.data = nil
W.Load()

end
-- the key refusal ----------------------------------------------------------------------------------------------------------------
do
RunConsoleCommand("gsa1_wheel_key", "65")         -- SPACE: the jump key
local k1 = M.convars.gsa1_wheel_key.v
RunConsoleCommand("gsa1_wheel_key", "17")         -- G: the Super key (gsa1_super_key, when that feature is there)
M.cv("gsa1_super_key", "17")
RunConsoleCommand("gsa1_wheel_key", "67")
RunConsoleCommand("gsa1_wheel_key", "17")
local k2 = M.convars.gsa1_wheel_key.v
RunConsoleCommand("gsa1_wheel_key", "67")
RunConsoleCommand("gsa1_wheel_face_key", "67")
local k3 = M.convars.gsa1_wheel_face_key.v
RunConsoleCommand("gsa1_wheel_face_key", "107")
check(k1 == "67" and k2 == "67" and k3 == "107", "the wheel key refuses the jump key and the Super key (the old key stays: "
    .. "%s, %s); the face trigger may not be the wheel key (%s)", k1, k2, k3)
check(#R.bad == 0, "every module call had valid arguments%s", #R.bad > 0 and (": " .. table.concat(R.bad, ", ")) or "")

end
-- task 3 / review R.18: the defaults against the disc's catalogues (feat_emote_test.cpp's emote_lists.txt) ------------------------
do
local lists_text = host_read(tests .. "/../build/x86_64-windows/emote_lists.txt")
if not lists_text then
    info("build/x86_64-windows/emote_lists.txt is missing (feat_emote_test runs with the disc first): the defaults are not "
        .. "checked against the disc")
else
    local disc = {}
    for line in string.gmatch(lists_text, "[^\n]+") do
        if string.sub(line, 1, 1) ~= "#" then
            local f = {}
            for x in string.gmatch(line .. "\t", "([^\t]*)\t") do f[#f + 1] = x end
            local en = f[1]
            disc[en] = disc[en] or { n = 0 }
            local l = disc[en]
            l.n = l.n + 1
            l[l.n] = { key = f[5], name = f[6], dup = tonumber(f[7]) or 0, played = f[8] }
        end
    end
    local unresolved, notplayed, total = {}, {}, 0
    for _, c in ipairs(W.Entries()) do      -- (0.9.9: Dr. Eggman, Tikal and "?" have no wheel)
        local sk = GSA1.Skins and GSA1.Skins.SKINS and GSA1.Skins.SKINS[c.name]
        local l = disc[sk and sk.base or c.name]     -- (0.9.9f: he plays Sonic's list; 1.0.0: every skin its base's)
        local d = W.DEFAULTS[c.name]
        for s = 1, 8 do
            local o = d and d[s]
            if o then
                total = total + 1
                local e = l and W.Resolve(l, o.body, o.name)
                if not e or e.name ~= o.name then
                    unresolved[#unresolved + 1] = c.name .. " " .. tostring(o.name)
                elseif e.played ~= "ok" then
                    notplayed[#notplayed + 1] = c.name .. " " .. o.name .. " (" .. tostring(e.played) .. ")"
                end
            end
        end
    end
    local nwheels = 8 + (GSA1.Skins and #GSA1.Skins.ORDER or 1)
    check(#unresolved == 0 and #notplayed == 0 and total == 8 * nwheels, "every default slot of the " .. nwheels .. " wheels (%d) resolves by name to "
        .. "an offered entry of its (kind, form) list on the disc that played without a fault%s%s", total,
        #unresolved > 0 and (": unresolved " .. table.concat(unresolved, ", ")) or "",
        #notplayed > 0 and ("; did not play: " .. table.concat(notplayed, ", ")) or "")
    -- the greyed rows are exactly the table rows the disc's catalogue leaves out
    local wrong = {}
    for _, c in ipairs(W.Entries()) do
        local l = disc[c.name]
        local rows = {}
        for i = 1, l and l.n or 0 do
            local num = tonumber(string.match(l[i].key or "", "^a(%d+)$"))
            if num then rows[num] = true end
        end
        local grey = {}
        for _, u in ipairs(W.UNPLAYABLE[c.name] or {}) do
            grey[u[1]] = true
            if rows[u[1]] then wrong[#wrong + 1] = c.name .. " a" .. u[1] .. " is offered" end
        end
        for n = 0, (W.TABLE_ROWS[c.name] or 0) - 1 do
            if not rows[n] and not grey[n] then wrong[#wrong + 1] = c.name .. " a" .. n .. " is in neither" end
        end
    end
    check(#wrong == 0, "the generated greyed rows (cl_wheel_rows.lua) are exactly the action-table rows the disc's "
        .. "catalogue does not offer%s", #wrong > 0 and (": " .. table.concat(wrong, ", ", 1, math.min(#wrong, 8))) or "")
end

end
-- 0.9.5 (gsa1_095_plan.md 6.4 tasks 5 and 7): the open wheel's actions (W.OPEN_ACTIONS: feat/cl_board.lua's board key), their
-- hint, and the board's two rows on the page
do
    if not GSA1.Char then spawn("sonic") end
    if W.open then release() end
    local acted, mode = 0, "close"
    W.OPEN_ACTIONS = W.OPEN_ACTIONS or {}
    W.OPEN_ACTIONS[#W.OPEN_ACTIONS + 1] = { name = "test", down = function(c) return keys[12] == true end,
        act = function(c)
            acted = acted + 1
            if mode == "close" then W.Close(nil, true) end
        end,
        hint = function(c) return "B: test" end }
    open()
    local hint = W.HintLine()
    keys[12] = true
    frames(1)
    local closed, guard = not W.open, (W.guardTicks or 0) > 0
    keys[12] = nil
    release()
    -- held while opening: no press; an action that does not close leaves the wheel open
    keys[12] = true
    open()
    frames(2)
    local held_ok = acted == 1 and W.open
    keys[12] = nil
    frames(1)
    mode = "stay"
    keys[12] = true
    frames(1)
    local stayed = acted == 2 and W.open
    keys[12] = nil
    release()
    table.remove(W.OPEN_ACTIONS)
    check(acted == 2 and closed and guard and held_ok and stayed and string.find(hint, "B: test", 1, true) ~= nil,
        "(0.9.5) an open-wheel action (W.OPEN_ACTIONS) fires on its key's edge right after the cancel: it closed the wheel "
        .. "(the press held back); a key held while opening is no press; an action that does not close leaves it open; "
        .. "its hint is in the hint line")
    -- the board's two rows (shown with the board's settings: feat/sh_board.lua makes them)
    local before = false
    build_page()
    for _, P in ipairs(made) do if P.convar == "gsa1_board_key" then before = true end end
    CreateClientConVar("gsa1_board_key", "12", true, false)
    CreateClientConVar("gsa1_board_pad", "128", true, false)
    build_page()
    local bk, bp = false, false
    for _, P in ipairs(made) do
        if P.convar == "gsa1_board_key" then bk = true end
        if P.kind == "ComboBox" and P.OnSelect then
            local v0 = M.convars.gsa1_board_pad.v
            pcall(P.OnSelect, P, 1, "x", "64")
            if M.convars.gsa1_board_pad.v == "64" then bp = true end
            M.convars.gsa1_board_pad.v = v0
        end
    end
    local note = false
    for _, P in ipairs(made) do
        for _, c in ipairs(P.calls) do
            if c[1] == "ControlHelp" and string.find(tostring(c[2]), "to ride one: Board page", 1, true) then note = true end
        end
    end
    check(not before and bk and bp and note, "(0.9.5) with the board's settings the page has the board key binder and the "
        .. "board button combo; the board rows' note points to the Board page")
end
-- 26. round 100-EV (G-SA1 1.0.0-beta1; sadc docs/research/emotes_ev.md 4.2, 5, 7.3, 9, 10.2): the cutscene animations -----
--   e<n> lines parse and print back; a 0.9.9g wheel file (written by build/release_0.9.9g's own sh_wheel.lua when it is
--   there) reads and prints back with its slot lines unchanged, and 0.9.9g's reader counts an e<n> line as a bad line (the
--   downgrade of the release notes); a key whose entry has another name falls back by name; the waiting rule (ready at once
--   / after 3 frames / never); the toast after 0.2 s; prefetch and the lift option on a new character; gsa1_wheel_ev 0;
--   the page's group, Cutscene list, Notes column, previous / next; W.BuildPicker.
do
local EVROWS = {
    { key = "e0", source = 2, index = 0, name = "ev0001_1", frames = 15, play = "once", group = "cutscene", class = 15,
      flags = 0x100, dup = 0, dup_key = "", event = 1, event_order = 1, cast = { "sonic" }, events = { 1, 3 },
      pace = 1, lift = 0.29, notes = "lifted onto the floor, in 2 cutscenes", ready = false, label = "" },
    { key = "e5", source = 2, index = 5, name = "ev0003_1", frames = 15, play = "once", group = "cutscene", class = 15,
      flags = 0x100, dup = 0, dup_key = "", event = 3, event_order = 1, cast = { "sonic", "tails" }, events = { 3 },
      pace = 0.25, lift = 0, notes = "", ready = false, label = "" },
    { key = "e6", source = 2, index = 6, name = "ev0003_2", frames = 30, play = "loop", group = "cutscene", class = 15,
      flags = 0x500, dup = 0, dup_key = "", event = 3, event_order = 2, cast = { "sonic", "tails" }, events = { 3 },
      pace = 0.7, lift = 1.87, notes = "lifted onto the floor", ready = false, label = "" },
}
local base = LISTS["0:0"]
local list26 = { n = base.n + #EVROWS }
for i = 1, base.n do list26[i] = base[i] end
for i, r in ipairs(EVROWS) do list26[base.n + i] = r end
LISTS["0:0"] = list26
local evReady, evLoads, evOpts = {}, {}, {}
local oldEmote, oldFeat = G.Emote, G.FEATURES.emote
G.FEATURES.emote = 4
G.EMOTE.SOURCE_EVENT, G.EMOTE.EVENT, G.EMOTE.CLASS_EVENT, G.EMOTE.COPT_LIFT = 2, 2, 15, 10
G.EmoteEventLoad = function(kind, index)
    rec("EmoteEventLoad", kind, index)
    evLoads[#evLoads + 1] = { kind, index }
    return true
end
G.EmoteEventReady = function(kind, index)
    rec("EmoteEventReady", kind, index)
    local r = evReady[index]
    if r == "bad" then return nil, "your disc's EV0003.PRS does not match the US 1.005 disc", "bad_disc" end
    return r == true
end
G.SetCharOption = function(id, opt, v)
    evOpts[#evOpts + 1] = { id, opt, v }
    return true
end
G.Emote = function(id, key, flags, speed)
    if type(key) == "string" and string.match(key, "^e%d+$") then
        rec("Emote", id, key, flags, speed)
        local ix = tonumber(string.sub(key, 2))
        if evReady[ix] ~= true then return nil, "the cutscene animation is not loaded yet", "not_loaded" end
        R.state[id] = { 1, nil }
        return true
    end
    return oldEmote(id, key, flags, speed)
end
W.ResetHave()
W.lists = {}
W.data = W.data or {}
local L26 = W.ListOf("sonic")

-- the file
local line = "sonic\t1\t4\te6\tev0003_2\t-\tloop\t"
local p26, b26 = W.Parse(line .. "\n")
local out26 = W.Serialize(p26)
local e_by_key = p26.sonic and W.Resolve(L26, p26.sonic.pages[1][4].body, p26.sonic.pages[1][4].name)
local e_by_name = W.Resolve(L26, "e99", "ev0003_2")
check(b26 == 0 and p26.sonic and p26.sonic.pages[1][4].body == "e6" and p26.sonic.pages[1][4].loop == true and
    string.find(out26, line .. "\n", 1, true) ~= nil and e_by_key and e_by_key.key == "e6" and e_by_name and
    e_by_name.key == "e6" and string.find(out26, "e<n> (a cutscene animation", 1, true) ~= nil,
    "(26) an e<n> line parses (0 bad), prints back the same, resolves by key; a key whose entry has another name (e99) "
    .. "falls back by the name ev0003_2; the header documents e<n>")
-- a 0.9.9g file. C2 (1.0.0-beta2): 0.9.9g's own writer's file (build/release_0.9.9g's sh_wheel.lua W.Serialize of its
-- default Sonic wheel with two slots changed) is stored here with its SHA-1, so a tree without the release compares too; with
-- the release here its writer must make exactly this file again, and its reader counts an e<n> line as a bad line
do
    local GOLDEN_099G = table.concat({
        "# G-SA1 emote wheel - written by Q menu > Options > G-SA1 > Emote wheel; one line per slot, tab-separated:",
        "# entry  page  slot  body  name  face  options  label  [speed]",
        "#   entry    a GSA1.CHARACTERS name: sonic tails knuckles amy gamma big supersonic supersonic_general",
        "#   page     1-4 and slot 1-8 (1 = up, then clockwise); page 0 slot 0 = the centre (its body is always \"-\")",
        "#   body     a<row> (an action row) | x<extra> (an extra motion) | stop | - (no body animation)",
        "#   name     the body's internal name (\"-\" for stop / -): the key is used while its entry has this name, else the name",
        "#            finds the entry again (a renumbered row; names are not unique, so never the name alone); a name found",
        "#            nowhere is kept in the file and shown as \"missing: <name>\"",
        "#   face     a face animation's name in face_anims.txt, or \"-\"",
        "#   options  comma list (loop: loop it; nohold: \"Hold the last pose\" off) or \"-\"",
        "#   label    reserved for custom names (later); empty",
        "#   speed    (G-SA1 0.9.4e, only when not 1) the slot's play rate: 0.25-4 times the game's rate; absent = 1",
        "version\t1",
        "sonic\t1\t1\ta75\ts_kimepose0\tHappy\t-\t",
        "sonic\t1\t2\ta3\ts_wait3\t-\t-\t",
        "sonic\t1\t3\ta5\ts_wait_a1\tBlink\t-\t",
        "sonic\t1\t4\ta26\ts_rollfly\tSurprised\t-\t",
        "sonic\t1\t5\ta70\ts_zitabata\tShock\t-\t",
        "sonic\t1\t6\ta81\ts_furatsuki0\tEyes closed\t-\t",
        "sonic\t1\t7\ta84\ts_awa0\t-\t-\t",
        "sonic\t1\t8\ta47\ts_tukamari0\t-\t-\t",
        "sonic\t2\t1\t-\t-\t-\t-\t",
        "sonic\t2\t2\t-\t-\t-\t-\t",
        "sonic\t2\t3\ta3\ts_wait3\t-\tloop\t\t2",
        "sonic\t2\t4\tx0\tm_taiki0\t-\tnohold\t",
        "sonic\t2\t5\t-\t-\t-\t-\t",
        "sonic\t2\t6\t-\t-\t-\t-\t",
        "sonic\t2\t7\t-\t-\t-\t-\t",
        "sonic\t2\t8\t-\t-\t-\t-\t",
        "sonic\t3\t1\t-\t-\t-\t-\t",
        "sonic\t3\t2\t-\t-\t-\t-\t",
        "sonic\t3\t3\t-\t-\t-\t-\t",
        "sonic\t3\t4\t-\t-\t-\t-\t",
        "sonic\t3\t5\t-\t-\t-\t-\t",
        "sonic\t3\t6\t-\t-\t-\t-\t",
        "sonic\t3\t7\t-\t-\t-\t-\t",
        "sonic\t3\t8\t-\t-\t-\t-\t",
        "sonic\t4\t1\t-\t-\t-\t-\t",
        "sonic\t4\t2\t-\t-\t-\t-\t",
        "sonic\t4\t3\t-\t-\t-\t-\t",
        "sonic\t4\t4\t-\t-\t-\t-\t",
        "sonic\t4\t5\t-\t-\t-\t-\t",
        "sonic\t4\t6\t-\t-\t-\t-\t",
        "sonic\t4\t7\t-\t-\t-\t-\t",
        "sonic\t4\t8\t-\t-\t-\t-\t",
        "sonic\t0\t0\t-\t-\tHappy\t-\t",
    }, "\n") .. "\n"
    local GOLDEN_099G_SHA1 = "e7181c2426854f6ef80c3add264421f191d4723a"
    local golden = GOLDEN_099G
    check(sha1(golden) == GOLDEN_099G_SHA1, "(26) C2: the stored copy of 0.9.9g's writer's file is intact (SHA-1 %s)",
        sha1(golden))
    local oldsrc = host_read(tests .. "/../build/release_0.9.9g/addon/lua/gsa1/feat/sh_wheel.lua")
    local W2, made
    local mine = GSA1
    if oldsrc then
        local okOld = pcall(function()
            GSA1 = { CHARACTERS = mine.CHARACTERS }
            host_load(oldsrc, "sh_wheel_099g.lua")()
            W2 = GSA1.Wheel
        end)
        GSA1 = mine
        if okOld and W2 then
            local wg = W2.DefaultWheel("sonic")
            wg.pages[2][3] = { body = "a3", name = "s_wait3", loop = true, speed = 2 }
            wg.pages[2][4] = { body = "x0", name = "m_taiki0", nohold = true }
            made = W2.Serialize({ sonic = wg })
        end
        check(made == GOLDEN_099G and sha1(made or "") == GOLDEN_099G_SHA1, "(26) C2: 0.9.9g's own writer (the frozen "
            .. "release's sh_wheel.lua) makes exactly the stored copy (SHA-1 %s)", sha1(made or ""))
    else
        info("build/release_0.9.9g is not here: the 0.9.9g file is the copy stored in this test (its SHA-1 checked); 0.9.9g's "
            .. "reader is not run")
    end
    local pg, bg = W.Parse(golden)
    local back = W.Serialize(pg)
    local same, slots = true, 0
    for l in string.gmatch(golden, "[^\n]+") do
        if string.sub(l, 1, 6) == "sonic\t" then
            slots = slots + 1
            if not string.find(back, l .. "\n", 1, true) then same = false end
        end
    end
    local downgrade = "?"
    if W2 then
        local _, bad2 = W2.Parse(golden .. line .. "\n")
        downgrade = tostring(bad2)
    end
    check(bg == 0 and same and slots >= 3 and (W2 == nil or downgrade == "1"),
        "(26) a 0.9.9g wheel file (%s) reads (0 bad lines) and its %d slot lines print back unchanged; 0.9.9g's reader counts "
        .. "an e<n> line as %s bad line (dropped on a downgrade: the release notes)", made and "made by 0.9.9g's own "
        .. "sh_wheel.lua, equal to the stored copy" or "the stored copy of 0.9.9g's writer's file", slots, downgrade)
end
-- the waiting rule, pure
local a1, s1 = W.EvWait({ at = 10 }, 10.1, false)
local a2, s2 = W.EvWait({ at = 10 }, 10.25, false)
local a3 = W.EvWait({ at = 10 }, 11.6, false)
local a4 = W.EvWait({ at = 10 }, 10.0, true)
local a5 = W.EvWait({ at = 10 }, 10.0, nil)
check(a1 == "wait" and s1 == false and a2 == "wait" and s2 == true and a3 == "late" and a4 == "play" and a5 == "fail",
    "(26) W.EvWait: wait (no text) before 0.2 s, wait with \"loading...\" after it, late after 1.5 s, play when ready, fail "
    .. "on an error")
-- through the wheel: ready at once / after 3 frames / never
local slot = { body = "e6", name = "ev0003_2" }
R.state = {}
reset_calls()
evReady[6] = true
local okNow = W.PlayBody(C, slot, 1, 1, "test")
local nNow = #emotes()
R.state = {}
reset_calls()
evReady[6] = nil
W.PlayBody(C, slot, 1, 1, "test")
local waiting = W.evWait ~= nil
frames(3)
local nWait = #emotes()
evReady[6] = true
frames(1)
local nAfter = #emotes()
local played = W.playing and W.playing.key == "e6"
R.state = {}
reset_calls()
evReady[6] = nil
W.toastText = nil
W.PlayBody(C, slot, 1, 1, "test")
frames(6)                       -- 0.1 s: no text yet
local early = W.toastText
frames(12)                      -- 0.3 s
local loading = W.toastText
frames(90)                      -- past 1.5 s
local gaveUp = W.toastText
check(okNow and nNow == 1 and waiting and nWait == 1 and nAfter == 2 and played and not (early and
    string.find(early, "loading", 1, true)) and loading == "loading the cutscene animation..." and W.evWait == nil and
    gaveUp and string.find(gaveUp, "still loading", 1, true) ~= nil,
    "(26) the waiting rule: loaded -> plays at once; not loaded -> no second Emote while waiting, played the frame "
    .. "EmoteEventReady says yes; never -> \"%s\" after 0.2 s, \"%s\" after 1.5 s", tostring(loading), tostring(gaveUp))
-- a load error: the plain words, logged once
evReady[6] = "bad"
W.PlayBody(C, slot, 1, 1, "test")
frames(1)
local badToast = W.toastText
W.PlayBody(C, slot, 1, 1, "test")
frames(1)
evReady[6] = nil
GSA1.LogFlush()
local _, nlog = string.gsub(M.files["gsa1/log.txt"] or "", "not loaded: your disc's EV0003%.PRS", "")
check(badToast and string.find(badToast, "does not match the US 1.005 disc", 1, true) ~= nil and nlog == 1,
    "(26) a bad disc file: the toast says \"%s\"; the log keeps it once (%d)", tostring(badToast), nlog)
-- prefetch and the lift option when a character appears
do
    local wf = W.Edit("sonic")
    wf.pages[1][5] = { body = "e5", name = "ev0003_1" }
    evLoads, evOpts = {}, {}
    hook.Run("GSA1CharacterCreated", C, "test")
    local fetched5, lift = false, nil
    for _, l in ipairs(evLoads) do if l[1] == 0 and l[2] == 5 then fetched5 = true end end
    for _, o in ipairs(evOpts) do if o[1] == C.id and o[2] == 10 then lift = o[3] end end
    RunConsoleCommand("gsa1_wheel_ev_lift", "0")
    local lift0 = nil
    W.EvApplyLift(C.id)
    for _, o in ipairs(evOpts) do if o[1] == C.id and o[2] == 10 then lift0 = o[3] end end
    RunConsoleCommand("gsa1_wheel_ev_lift", "1")
    W.ResetEntry("sonic")
    check(fetched5 and lift == 1 and lift0 == 0, "(26) a new character: its wheel's cutscene animation e5 fetched "
        .. "(EmoteEventLoad(0, 5)), the lift option 10 set from gsa1_wheel_ev_lift (1, then 0)")
end
-- gsa1_wheel_ev 0: hidden, and a slot holding one plays nothing
RunConsoleCommand("gsa1_wheel_ev", "0")
reset_calls()
local rowsOff = W.PageRows("sonic", L26)
local anyEv = false
for _, r in ipairs(rowsOff) do if r.ev then anyEv = true end end
W.toastText = nil
local offPlayed = W.PlayBody(C, slot, 1, 1, "test")
local offToast = W.toastText
local nOff = #emotes()
RunConsoleCommand("gsa1_wheel_ev", "1")
check(not anyEv and not offPlayed and nOff == 0 and offToast == "cutscene animations are off",
    "(26) gsa1_wheel_ev 0: no cutscene row on the page; a slot holding one plays nothing (\"%s\")", tostring(offToast))
-- the page: the group, the Cutscene list, the Notes column, previous / next
if entry then
    build_page()
    local groupHas, evCombo, notesCol, boxes = false, nil, false, {}
    for _, P in ipairs(made) do
        if P.kind == "ComboBox" and P.choices then
            for _, ch in ipairs(P.choices) do
                if ch[1] == "cutscene" then groupHas = true end
                if string.find(tostring(ch[1]), "EV0003 - Sonic's story - with Tails (3)", 1, true) then evCombo = P end
            end
        end
        for _, c in ipairs(P.calls) do
            if c[1] == "AddColumn" and c[2] == "Notes" then notesCol = true end
            if c[1] == "CheckBox" and (c[3] == "gsa1_wheel_ev" or c[3] == "gsa1_wheel_ev_lift") then boxes[c[3]] = true end
        end
    end
    E.SetGroup("cutscene")
    E.SetEv(3)
    local shown = {}
    for _, s in ipairs(E.shown or {}) do shown[#shown + 1] = s.row.short end
    R.state = {}
    reset_calls()
    evReady[0], evReady[5], evReady[6] = true, true, true
    E.PickRow(E.shown[1] and E.shown[1].row)
    E.PlayStep(1)
    local stepped = emotes()
    local k1 = stepped[1] and stepped[1][3]
    E.PlayStep(1)
    local k2 = (emotes()[2] or {})[3]
    E.Select(1)
    check(groupHas and evCombo ~= nil and notesCol and boxes.gsa1_wheel_ev and boxes.gsa1_wheel_ev_lift and
        table.concat(shown, ",") == "EV0001 #1,EV0003 #1,EV0003 #2" and k1 == "e5" and k2 == "e6",
        "(26) the page: the group \"cutscene\", the Cutscene list (\"EV0003 - Sonic's story - with Tails (3)\"), the Notes "
        .. "column, both check boxes; EV0003 lists %s (EV0001 #1 is used there too); \"Play the next one\" plays %s, "
        .. "then %s", table.concat(shown, ", "), tostring(k1), tostring(k2))
    -- W.BuildPicker
    local picked
    made = {}
    local pp = standin("DForm")
    local P = W.BuildPicker(pp, "sonic", function(r) picked = r.e.key end)
    P.SetEv(3)
    local lv = P.list
    local n3 = lv and #lv.lines or 0
    if lv and lv.DoDoubleClick and lv.lines[3] then lv.DoDoubleClick(lv, 3, lv.lines[3]) end
    check(P and P.combo and n3 == 3 and picked == "e6",
        "(26) W.BuildPicker: a Cutscene list and the chosen cutscene's rows (%d for EV0003); a double-click hands the row "
        .. "to the caller (%s)", n3, tostring(picked))
end
LISTS["0:0"] = base
G.Emote, G.FEATURES.emote = oldEmote, oldFeat
G.EmoteEventLoad, G.EmoteEventReady, G.SetCharOption = nil, nil, nil
W.ResetHave()
W.lists = {}
W.evWait = nil
R.state = {}
end
-- 27. 1.0.0-beta2 (sadc docs/research/gsa1_100_b2.md M-5; gsa1_100_photo.md 4.4, 6.5, 6.8 with RX.13): the cast's wheel seams -
--   GSA1.WheelTarget (your own character by default; a replacement opens the wheel on its answer and plays there, the
--   followers' hook not asked; an error in it counts as the default); the slot body "file" (parsed and written back
--   unchanged; without W.FileBody, or a name it does not know, kept and shown as "missing: <name>"; with it shown by its
--   title and played through W.FileBody.Play, never gsa1.Emote; asked with its folder, W.AnimFolder); W.Resolve never by a
--   file's name; W.FileNameSafe; the followers' gate "file"; the page's hooks GSA1WheelPageExtra / GSA1WheelPageRefresh and
--   E.AssignFile.
do
if not GSA1.Char then spawn("sonic") end
local C27 = GSA1.Char
local prevTarget = GSA1.WheelTarget
check(type(prevTarget) == "function" and prevTarget() == C27 and W.Target() == C27,
    "(27) GSA1.WheelTarget is there and answers your own character by default")
-- a replacement: a stand-in member (Knuckles, id 77)
local member = { id = 77, name = "knuckles", kind = 3, title = "Knuckles", def = {} }
local hooked = 0
local hookFn = function() hooked = hooked + 1 end
W.ON_PLAYED[#W.ON_PLAYED + 1] = hookFn
GSA1.WheelTarget = function() return member end
W.data = {}
W.lists = {}
W.playing = nil
reset_calls()
open()
local onMember = W.open == true and W.char == member and W.entry == "knuckles"
W.sel = 1
release()
local em = emotes()
local playedOnMember = #em == 1 and em[1][2] == 77 and em[1][3] == "a39"
-- nobody: the wheel stays shut
GSA1.WheelTarget = function() return nil end
open()
local shutNil = W.open == false
release()
-- an error: the default, said once
GSA1.WheelTarget = function() error("a test's error") end
local errTarget = W.Target()
GSA1.WheelTarget = prevTarget
for i = #W.ON_PLAYED, 1, -1 do
    if W.ON_PLAYED[i] == hookFn then table.remove(W.ON_PLAYED, i) end
end
check(onMember and playedOnMember and hooked == 0 and shutNil and errTarget == C27 and
    log_has("error in GSA1.WheelTarget %(your own character is used%)"),
    "(27) a replaced GSA1.WheelTarget: TAB opens Knuckles' wheel on the member (%s) and plays its slot there (%s), the "
    .. "followers' hook not asked (%d); nil keeps it shut (%s); an error counts as your own character, said in the log",
    tostring(onMember), em[1] and (tostring(em[1][2]) .. " " .. tostring(em[1][3])) or "none", hooked, tostring(shutNil))

-- the file body in the file
local FLINE = "sonic\t1\t5\tfile\tGangnam Style Knuckles.saanim\t-\tloop\t\t2"
local pf, bf = W.Parse(FLINE .. "\n" .. "sonic\t1\t6\tfile\t-\t-\t-\t\n")
local outf = W.Serialize(pf)
local fslot = pf.sonic and pf.sonic.pages[1][5]
check(bf == 0 and fslot ~= nil and fslot.body == "file" and fslot.name == "Gangnam Style Knuckles.saanim" and fslot.loop == true
    and fslot.speed == 2 and string.find(outf, FLINE .. "\n", 1, true) ~= nil and
    string.find(outf, "sonic\t1\t6\tfile\t-\t-\t-\t\n", 1, true) ~= nil and
    string.find(outf, "| file (an animation file", 1, true) ~= nil,
    "(27) a file body parses (%d bad lines) and prints back unchanged (its name, loop and 2x kept; one without a name "
    .. "too); the header documents it", bf)
-- without W.FileBody: kept and shown as missing; nothing plays
W.FileBody = nil
local listS = W.ListOf("sonic")
local t0 = W.SlotText(fslot, listS, 40, "sonic")
local e0, why0 = W.SlotEntry(fslot, listS, "sonic")
reset_calls()
local p0 = W.PlayBody(C27, fslot, 1, 5, "a test", nil, "sonic")
check(t0 == "missing: Gangnam Style Knuckles.saanim" and e0 == nil and why0 == t0 and p0 == false and #emotes() == 0 and
    W.Resolve(listS, "file", "s_wait3") == nil,
    "(27) without the animation files' entry point a file slot shows \"%s\", plays nothing (no module call), and W.Resolve "
    .. "never finds a file by its name (s_wait3 is a row's name)", t0)
-- with a stand-in W.FileBody
local asked, playedF = {}, {}
W.FileBody = {
    Resolve = function(entry, name, folder)
        asked[#asked + 1] = { entry, name, folder }
        if name == "dance.saanim" then return { name = name, frames = 120, play = "once" } end
        return nil
    end,
    Play = function(Cx, e, flags, rate, how)
        playedF[#playedF + 1] = { Cx and Cx.id, e.name, e.key, flags, rate, how and how.entry, how and how.page, how and how.s }
        return true
    end,
}
local dslot = { body = "file", name = "dance.saanim" }
local tD = W.SlotText(dslot, listS, 40, "sonic")
local tM = W.SlotText({ body = "file", name = "nope.saanim" }, listS, 40, "sonic")
reset_calls()
W.playing = nil
local pD = W.PlayBody(C27, dslot, 2, 4, "a test", nil, "sonic")
local pl = W.playing
local pf1 = playedF[1]
check(tD == "dance" and tM == "missing: nope.saanim" and pD == true and #emotes() == 0 and pf1 ~= nil and pf1[1] == C27.id and
    pf1[2] == "dance.saanim" and pf1[3] == "file" and pf1[4] == G.EMOTE.HOLD and pf1[5] == 1 and pf1[6] == "sonic" and
    pf1[7] == 2 and pf1[8] == 4 and pl and pl.key == "file:dance.saanim" and asked[1] and asked[1][3] == "sonic" and
    log_has("played dance%.saanim %(#file%) from page 2 slot 4"),
    "(27) with W.FileBody: the slot shows its title (%s), an unknown name \"%s\"; the play goes to W.FileBody.Play with the "
    .. "wheel's flags (HOLD for a pose), rate and place, never to gsa1.Emote; W.playing %s; asked in the folder %s",
    tD, tM, pl and pl.key or "nil", asked[1] and tostring(asked[1][3]) or "nil")
-- the folders: whose files a wheel asks for (photo 6.5); eggman and tikal only their own
local folders = {}
for _, nm in ipairs({ "sonic", "supersonic", "supersonic_general", "tails", "knuckles", "amy", "gamma", "big", "eggman",
                      "tikal" }) do
    folders[#folders + 1] = nm .. "=" .. tostring(W.AnimFolder(nm))
end
local skinOK = true
for _, id in ipairs(GSA1.Skins and GSA1.Skins.ORDER or {}) do
    local sk = GSA1.Skins.SKINS[id]
    if sk and sk.base == "sonic" and W.EntryOf(id) and W.AnimFolder(id) ~= "sonic" then skinOK = false end
end
asked = {}
W.SlotText(dslot, nil, 40, "eggman")
W.SlotText(dslot, nil, 40, "tikal")
check(table.concat(folders, " ") == "sonic=sonic supersonic=sonic supersonic_general=sonic tails=tails knuckles=knuckles "
    .. "amy=amy gamma=gamma big=big eggman=eggman tikal=tikal" and skinOK and asked[1] and asked[1][3] == "eggman" and
    asked[2] and asked[2][3] == "tikal",
    "(27) W.AnimFolder: %s; every skin of Sonic in \"sonic\"; a file slot on Eggman's and Tikal's wheels asks only their "
    .. "own folders (%s, %s)", table.concat(folders, " "), asked[1] and tostring(asked[1][3]) or "nil",
    asked[2] and tostring(asked[2][3]) or "nil")
-- an error in the entry point: missing, said once
W.FileBody = { Resolve = function() error("a test's error") end }
local tE = W.SlotText(dslot, listS, 40, "sonic")
check(tE == "missing: dance.saanim" and log_has("error in the animation files' W%.FileBody%.Resolve"),
    "(27) an error in W.FileBody.Resolve: the slot shows \"%s\", one log line", tE)
-- RX.13: names that may be looked up
local safe = {}
for _, nm in ipairs({ "ok.saanim", "pose.saanim.dat", "a/b.saanim", "..\\x.saanim", "c:x.saanim", "x\ty.saanim",
                      string.rep("a", 90) .. ".saanim", "noext", "" }) do
    safe[#safe + 1] = W.FileNameSafe(nm) and "1" or "0"
end
check(table.concat(safe) == "110000000", "(27) W.FileNameSafe (RX.13): .saanim and .saanim.dat names only; a path "
    .. "character, \"..\", a tab, more than 96 characters or no ending matches nothing (%s)", table.concat(safe))
-- the followers' gate
local fgate
for _, g in ipairs(W.PLAY_GATES or {}) do
    if g.name == "file" then fgate = g.gate end
end
local efile = { file = true, key = "file", name = "dance.saanim" }
check(fgate ~= nil and fgate({ id = 5 }, efile) ~= nil and fgate(C27, efile) == nil and fgate({ id = 5 }, { key = "a3" }) == nil,
    "(27) the gate \"file\": a follower skips an animation file with a reason (%s); your own character and rows pass",
    fgate and tostring(fgate({ id = 5 }, efile)) or "no gate")
-- the page's hooks and E.AssignFile
W.FileBody = nil
local extra, refreshed = nil, 0
hook.Add("GSA1WheelPageExtra", "b2_wheel_test", function(p, Ed) extra = { p, Ed } end)
hook.Add("GSA1WheelPageRefresh", "b2_wheel_test", function(Ed) if Ed == W.editor then refreshed = refreshed + 1 end end)
if entry then
    build_page()
    local gotExtra = extra ~= nil and extra[1] == panel and extra[2] == E
    local r0 = refreshed
    E.SetEntry("sonic")
    E.SetPage(2)
    E.Select(3)
    local okA = E.AssignFile("dance.saanim")
    local s23 = W.data.sonic and W.data.sonic.pages[2][3]
    check(gotExtra and refreshed > r0 and okA and s23 and s23.body == "file" and s23.name == "dance.saanim" and
        string.find(M.files[W.FILE] or "", "sonic\t2\t3\tfile\tdance.saanim\t-\t-\t\n", 1, true) ~= nil and E.sel == 4,
        "(27) the page runs GSA1WheelPageExtra(panel, E) once built and GSA1WheelPageRefresh(E) on every refresh (%d); "
        .. "E.AssignFile puts the file into the selected slot (body file, its name; saved) and selects the next",
        refreshed - r0)
end
hook.Remove("GSA1WheelPageExtra", "b2_wheel_test")
hook.Remove("GSA1WheelPageRefresh", "b2_wheel_test")
W.data = {}
M.files[W.FILE] = nil
W.Load()
W.playing = nil
W.lists = {}
reset_calls()
end
-- 28. 1.0.0-beta2 (sadc docs/research/emotes_ev.md 16.3.5-16.3.7, 16.6 H6-H8 with RY.7; the owner's answer 11): the cutscenes'
--   lines through a mock of the module's feature "emote" 5, with MADE-UP lines (never the game's). H6: the page opens on Sonic
--   and asks for his cutscenes' lines (EmoteLinesLoad), reads them at 4 Hz in the background (EmoteLines), then the Cutscene
--   list's labels carry the start of each first line, the label under it the whole first line, the Line column the line beside
--   each animation in the cutscene shown (its home under "All cutscenes"), the tooltips the whole line with how it sits; the
--   open list's choices get the whole line; the list is never rebuilt while open; French; W.BuildPicker the same; the
--   self-check line once a language; gsa1_wheel_ev_lines 0 asks for no load. H7: a marker in every made-up line reaches none
--   of file.Write, file.Append, the log, SetClipboardText, net, print, Msg, MsgC and the text cache (feat/cl_text.lua T.Make,
--   T.queue, T.Get, T.Draw) through the page, the picker, a wheel save, a slot assignment, "Copy name" and the map's end. H8:
--   a beta-1 wheel file (the frozen 1.0.0-beta1b2 writer's, stored with its SHA-1 like C2's) reads and prints back unchanged.
do
local MARK = "ZQX7MARK"            -- a made-up marker in every made-up line
local base28 = LISTS["0:0"]
local function evrow(key, idx, name, frames, ev, order, cast, events, line, how, byev)
    return { key = key, source = 2, index = idx, name = name, frames = frames, play = "once", group = "cutscene", class = 15,
             flags = 0x100, dup = 0, dup_key = "", event = ev, event_order = order, cast = cast, events = events, pace = 1,
             lift = 0, notes = "", ready = false, label = "", line = line, line_how = how, lines_by_event = byev }
end
local EV28 = {
    evrow("e0", 0, "ev0001_1", 15, 1, 1, { "sonic" }, { 1, 3 }, 0, 4, { [1] = { line = 0, how = 4 }, [3] = { line = 2, how = 3 } }),
    evrow("e5", 5, "ev0003_1", 15, 3, 1, { "sonic", "tails" }, { 3 }, 4, 1, { [3] = { line = 4, how = 1 } }),
    evrow("e6", 6, "ev0003_2", 30, 3, 2, { "sonic", "tails" }, { 3 }, 0, 2, { [3] = { line = 0, how = 2 } }),
    evrow("e7", 7, "ev0012_1", 20, 0x12, 1, { "sonic" }, { 0x12 }, -1, 0, {}),
}
local l28 = { n = base28.n + #EV28 }
for i = 1, base28.n do l28[i] = base28[i] end
for i, r in ipairs(EV28) do l28[base28.n + i] = r end
LISTS["0:0"] = l28
local NL = { [1] = 2, [3] = 5 }    -- made-up line counts; EV0012 has none
local loaded, loads = {}, {}
local function made(ev, lang, i)
    return string.format("Made-up line %d of %s, language %d %s\nits second row", i, W.EvName(ev), lang, MARK)
end
local function made_short(ev, lang, i) return string.format("Made-up %d %s %d %s...", i, W.EvName(ev), lang, MARK) end
local oldFeat28 = G.FEATURES.emote
G.FEATURES.emote = 5
G.EMOTE.SOURCE_EVENT, G.EMOTE.EVENT, G.EMOTE.CLASS_EVENT, G.EMOTE.COPT_LIFT = 2, 2, 15, 10
G.EmoteEventLoad = function() return true end
G.EmoteEventReady = function() return false end
G.EmoteLinesLoad = function(ev)
    loads[#loads + 1] = ev
    if not NL[ev] then return nil, "no lines", "not_found" end
    return true
end
G.EmoteLines = function(ev)
    if not NL[ev] then return nil, "no lines", "not_found" end
    if not loaded[ev] then return nil, "not loaded yet", "not_loaded" end
    return NL[ev]
end
G.EmoteLine = function(ev, lang, i)
    if not (loaded[ev] and NL[ev] and i >= 0 and i < NL[ev] and lang >= 1 and lang <= 4) then return nil, "no", "bad_argument" end
    return made(ev, lang, i), made_short(ev, lang, i)
end
G.EmoteLinesInfo = function(ev)
    return { status = loaded[ev] and "loaded" or "not_loaded", lines = NL[ev] or 0, bytes = 99,
             dropped = { [1] = 0, [2] = 2, [3] = 0, [4] = 1 }, why = "" }
end
W.ResetHave()
W.lists, W.evLines, W.linesRead = {}, {}, nil
M.convars.gsa1_wheel_ev_lines.v = "1"

-- H7's spies, from here to the end of the actions
local leaks, clipped = {}, nil
local function spy(where, ...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        local vals = type(v) == "table" and v or { v }
        for _, x in pairs(vals) do
            if type(x) == "string" and string.find(x, MARK, 1, true) then leaks[where] = (leaks[where] or 0) + 1 end
        end
    end
end
local keep = { print = print, Msg = Msg, MsgC = MsgC, fw = file.Write, fa = file.Append, clip = SetClipboardText,
               net = {}, dm = DermaMenu }
for _, k in ipairs({ "Start", "WriteString", "WriteData", "SendToServer", "Send", "Broadcast" }) do keep.net[k] = net[k] end
print = function(...) spy("print", ...) return keep.print(...) end
Msg = function(...) spy("Msg", ...) if keep.Msg then return keep.Msg(...) end end
MsgC = function(...) spy("MsgC", ...) if keep.MsgC then return keep.MsgC(...) end end
file.Write = function(n, data) spy("file.Write", n, data) return keep.fw(n, data) end
file.Append = function(n, data) spy("file.Append", n, data) return keep.fa(n, data) end
SetClipboardText = function(t)
    spy("SetClipboardText", t)
    clipped = t
end
for k, fn in pairs(keep.net) do net[k] = function(...) spy("net", ...) if fn then return fn(...) end end end
-- the text cache: the addon's own feat/cl_text.lua when it loads here, else a stand-in with the same four entries
local T = GSA1.Text
local tload = T ~= nil
if not T then
    tload = pcall(M.load, "gsa1/feat/sh_text.lua") and pcall(M.load, "gsa1/feat/cl_text.lua")
    T = GSA1.Text
end
local realT = tload and T ~= nil and type(T.Make) == "function" and type(T.Get) == "function" and type(T.Draw) == "function"
if not realT then
    GSA1.Text = { queue = {}, Make = function() end, Get = function() end, Draw = function() end }
    T = GSA1.Text
end
local keepT = { Make = T.Make, Get = T.Get, Draw = T.Draw, queue = T.queue }
T.Make = function(...) spy("T.Make", ...) return keepT.Make(...) end
T.Get = function(...) spy("T.Get", ...) return keepT.Get(...) end
T.Draw = function(...) spy("T.Draw", ...) return keepT.Draw(...) end
T.queue = setmetatable({}, { __newindex = function(t, k, v)
    spy("T.queue", v)
    rawset(t, k, v)
end })
-- "Copy name": a stand-in of Garry's Mod's DermaMenu that keeps its options
local menuOpts = {}
DermaMenu = function()
    local m = {}
    function m:AddOption(text, fn) menuOpts[#menuOpts + 1] = { text, fn } return m end
    function m:Open() end
    return m
end

-- H6: the page opens on Sonic: his cutscenes are asked for, read in the background
loads = {}
build_page()
E.SetEntry("sonic")
local asked = table.concat(loads, ",")
frames(20)
local pendingLine = W.LinesStatusLine()
local labelsBefore = {}
for _, ch in ipairs(E.evCombo and E.evCombo.choices or {}) do labelsBefore[#labelsBefore + 1] = ch[1] end
loaded[1], loaded[3] = true, true
frames(20)
GSA1.LogFlush()
local logNow = M.files["gsa1/log.txt"] or ""
local selfEn = select(2, string.gsub(logNow, "cutscene lines: 2 of 2 cutscenes read for Sonic %(English%), 0 bytes dropped", ""))
E.SetGroup("cutscene")
local lab3, lab12, lab1
for _, ch in ipairs(E.evCombo.choices or {}) do
    if string.find(ch[1], "EV0003 - Sonic's story - with Tails (3)", 1, true) then lab3 = ch[1] end
    if string.find(ch[1], "EV0012", 1, true) then lab12 = ch[1] end
    if string.find(ch[1], "EV0001", 1, true) then lab1 = ch[1] end
end
local noLinesBefore = true
for _, t in ipairs(labelsBefore) do
    if string.find(t, MARK, 1, true) then noLinesBefore = false end
end
check(asked == "1,3,18" and string.find(pendingLine, "dialogue lines: 0 of 2 cutscenes read (reading)", 1, true) ~= nil and
    noLinesBefore and lab3 == "EV0003 - Sonic's story - with Tails (3) - \"" .. made_short(3, 1, 0) .. "\"" and lab1 ~= nil and
    lab1 == "EV0001 - Sonic's story (1) - \"" .. made_short(1, 1, 0) .. "\"" and lab12 ~= nil and
    not string.find(lab12, " - \"", 1, true) and selfEn == 1,
    "(28) H6: the page asks for Sonic's cutscenes' lines (%s) and reads them in the background (%s); then the Cutscene list "
    .. "has each first line's start (EV0003, EV0001), EV0012 (no lines) none; the self-check line once", asked,
    pendingLine)
-- the label under the list, the Line column, the tooltips
E.SetEv(3)
local function row_of(name)
    for _, ln in ipairs(E.list.lines or {}) do
        if ln.gsa1Row and ln.gsa1Row.name == name then return ln end
    end
end
local r5, r6, r0 = row_of("ev0003_1"), row_of("ev0003_2"), row_of("ev0001_1")
local underOK = E.evLineText == "First line: " .. made(3, 1, 0)
local colOK = r5 and r6 and r0 and r5.cols[8] == made_short(3, 1, 4) and r6.cols[8] == made_short(3, 1, 0) and
    r0.cols[8] == made_short(3, 1, 2)
local tipOK = r5 and r6 and r0 and string.find(r5.tooltip or "", made(3, 1, 4) .. "\" (said as it starts)", 1, true) and
    string.find(r6.tooltip or "", made(3, 1, 0) .. "\" (said next)", 1, true) and
    string.find(r0.tooltip or "", made(3, 1, 2) .. "\" (said before it)", 1, true)
E.SetEv(nil)
local h0 = row_of("ev0001_1")
local homeOK = h0 and h0.cols[8] == made_short(1, 1, 0) and string.find(h0.tooltip or "", "(the cutscene's first line)", 1, true)
E.SetGroup("All")
local plainRow = row_of("s_wait3")
E.SetGroup("cutscene")
check(underOK and colOK and tipOK and homeOK and plainRow and plainRow.cols[8] == "",
    "(28) H6: under the list the chosen cutscene's whole first line (EV0003); the Line column has the line beside each "
    .. "animation in EV0003 (#1 line 4, #2 line 0, EV0001 #1 line 2) and under \"All cutscenes\" its home's; the tooltips "
    .. "the whole line with \"said as it starts\", \"said next\", \"said before it\", \"the cutscene's first line\"; a "
    .. "row that is no cutscene animation has an empty Line")
-- the open list's choices, and never rebuilt while open
local optA = { GetText = function() return "All cutscenes" end, SetTooltip = function(self, t) self.tip = t end }
local opt3 = { GetText = function() return lab3 end, SetTooltip = function(self, t) self.tip = t end }
local fakeMenu = { GetCanvas = function() return { GetChildren = function() return { optA, opt3 } end } end }
local ntips = E.ChoiceTips(fakeMenu)
E.evCombo.choices = { { "sentinel" } }
E.evCombo.IsMenuOpen = function() return true end
E.LinesChanged()
local keptWhileOpen = #E.evCombo.choices == 1 and E.evPendingFill == true
E.evCombo.IsMenuOpen = function() return false end
E.evCombo.Think(E.evCombo)
check(ntips == 1 and opt3.tip == made(3, 1, 0) and optA.tip == nil and keptWhileOpen and #E.evCombo.choices > 1 and
    E.evPendingFill == nil,
    "(28) H6: the open Cutscene list's choice gets its whole first line as a tooltip (%d); a reading that ends while the "
    .. "list is open waits (%s) and the list is made again once it is shut", ntips, tostring(keptWhileOpen))
-- French
RunConsoleCommand("gsa1_wheel_ev_lines", "2")
frames(20)
GSA1.LogFlush()
logNow = M.files["gsa1/log.txt"] or ""
local selfFr = select(2, string.gsub(logNow, "cutscene lines: 2 of 2 cutscenes read for Sonic %(French%), 4 bytes dropped", ""))
local fr3
for _, ch in ipairs(E.evCombo.choices or {}) do
    if string.find(ch[1], "EV0003", 1, true) then fr3 = ch[1] end
end
check(selfFr == 1 and fr3 ~= nil and string.find(fr3, made_short(3, 2, 0), 1, true) ~= nil and
    string.find(table.concat(W.StatusLines(E), "\n"), "dialogue lines: 2 of 2 cutscenes read for Sonic (French)", 1, true),
    "(28) H6: French: the lists in French, the self-check line for French once (with its 4 dropped bytes), the status line")
-- W.BuildPicker
made = {}
local pp = standin("DForm")
local picked28
local P28 = W.BuildPicker(pp, "sonic", function(r) picked28 = r end)
P28.SetEv(3)
local pr6
for _, ln in ipairs(P28.list.lines or {}) do
    if ln.gsa1Row and ln.gsa1Row.name == "ev0003_2" then pr6 = ln end
end
local pc3
for _, ch in ipairs(P28.combo.choices or {}) do
    if string.find(ch[1], "EV0003", 1, true) then pc3 = ch[1] end
end
check(pr6 and pr6.cols[6] == made_short(3, 2, 0) and string.find(pr6.tooltip or "", "(said next)", 1, true) and pc3 and
    string.find(pc3, made_short(3, 2, 0), 1, true) ~= nil,
    "(28) H6: W.BuildPicker (photo mode's Animation Player) shows the same: the combo's first lines, the Line column, the "
    .. "tooltip's words")
-- H7: a wheel save, a slot assignment, "Copy name", the map's end
E.SetEntry("sonic")
E.SetGroup("cutscene")
E.SetEv(3)
E.SetPage(3)
E.Select(1)
local rA = row_of("ev0003_2")
local assigned = rA and E.Assign(rA.gsa1Row)
W.Save()
menuOpts = {}
if rA then E.Menu(rA.gsa1Row) end
for _, o in ipairs(menuOpts) do
    if o[1] == "Copy name" then o[2]() end
end
local ok7 = pcall(W.HUDPaint)
GSA1.LogFlush()
M.hooks.ShutDown.gsa1_wheel_lines()
local emptied = next(W.evLines) == nil and W.linesRead == nil
-- the spies off
print, Msg, MsgC, file.Write, file.Append, SetClipboardText, DermaMenu = keep.print, keep.Msg, keep.MsgC, keep.fw, keep.fa,
    keep.clip, keep.dm
for k, fn in pairs(keep.net) do net[k] = fn end
T.Make, T.Get, T.Draw, T.queue = keepT.Make, keepT.Get, keepT.Draw, keepT.queue
local logAll = M.files["gsa1/log.txt"] or ""
local inFiles = {}
for name, data in pairs(M.files) do
    if type(data) == "string" and string.find(data, MARK, 1, true) then inFiles[#inFiles + 1] = name end
end
local where = {}
for k, n in pairs(leaks) do where[#where + 1] = k .. " " .. n end
table.sort(where)
check(assigned and clipped == "ev0003_2" and ok7 and emptied and #where == 0 and #inFiles == 0 and
    not string.find(logAll, MARK, 1, true) and string.find(M.files[W.FILE] or "", "sonic\t3\t1\te6\tev0003_2\t", 1, true),
    "(28) H7: the marker of the made-up lines reaches none of file.Write, file.Append, the log, SetClipboardText (\"Copy "
    .. "name\" copies the internal name %s), net, print, Msg, MsgC, the text cache's T.Make, T.queue, T.Get, T.Draw (%s); "
    .. "the wheel file keeps the slot's key and name; at the map's end nothing of the lines is kept%s", tostring(clipped),
    realT and "feat/cl_text.lua's own" or "a stand-in", #where > 0 and (": LEAKED " .. table.concat(where, ", ")) or
    (#inFiles > 0 and (": in " .. table.concat(inFiles, ", ")) or ""))
-- gsa1_wheel_ev_lines 0: no load at all
RunConsoleCommand("gsa1_wheel_ev_lines", "0")
loads = {}
W.evLines, W.linesRead = {}, nil
build_page()
E.SetEntry("sonic")
E.SetEntry("tails")
E.SetEntry("sonic")
frames(20)
E.SetGroup("cutscene")
local anyLine = false
for _, ch in ipairs(E.evCombo.choices or {}) do
    if string.find(ch[1], " - \"", 1, true) then anyLine = true end
end
local hidden = false
for _, c in ipairs(E.lineColumn and E.lineColumn.calls or {}) do
    if c[1] == "SetFixedWidth" and c[2] == 0 then hidden = true end
end
check(#loads == 0 and not anyLine and string.find(W.LinesStatusLine(), "dialogue lines: off", 1, true) ~= nil and hidden,
    "(28) H6: \"Cutscene dialogue in the lists\" Off asks for no load (%d), shows no line and hides the Line column", #loads)
RunConsoleCommand("gsa1_wheel_ev_lines", "1")
-- H8: a beta-1 wheel file (the frozen 1.0.0-beta1b2 writer's: its e<n> slots, a rate, nohold), stored with its SHA-1
do
    local GOLDEN_B1B2 = table.concat({
        "# G-SA1 emote wheel - written by Q menu > Options > G-SA1 > Emote wheel; one line per slot, tab-separated:",
        "# entry  page  slot  body  name  face  options  label  [speed]",
        "#   entry    a GSA1.CHARACTERS name: sonic tails knuckles amy gamma big supersonic supersonic_general",
        "#   page     1-4 and slot 1-8 (1 = up, then clockwise); page 0 slot 0 = the centre (its body is always \"-\")",
        "#   body     a<row> (an action row) | x<extra> (an extra motion) | e<n> (a cutscene animation, G-SA1 1.0.0) | stop | -",
        "#   name     the body's internal name (\"-\" for stop / -): the key is used while its entry has this name, else the name",
        "#            finds the entry again (a renumbered row; names are not unique, so never the name alone); a name found",
        "#            nowhere is kept in the file and shown as \"missing: <name>\"",
        "#   face     a face animation's name in face_anims.txt, or \"-\"",
        "#   options  comma list (loop: loop it; nohold: \"Hold the last pose\" off) or \"-\"",
        "#   label    reserved for custom names (later); empty",
        "#   speed    (G-SA1 0.9.4e, only when not 1) the slot's play rate: 0.25-4 times the game's rate; absent = 1",
        "version\t1",
        "sonic\t1\t1\ta75\ts_kimepose0\tHappy\t-\t",
        "sonic\t1\t2\ta3\ts_wait3\t-\t-\t",
        "sonic\t1\t3\ta5\ts_wait_a1\tBlink\t-\t",
        "sonic\t1\t4\ta26\ts_rollfly\tSurprised\t-\t",
        "sonic\t1\t5\ta70\ts_zitabata\tShock\t-\t",
        "sonic\t1\t6\ta81\ts_furatsuki0\tEyes closed\t-\t",
        "sonic\t1\t7\ta84\ts_awa0\t-\t-\t",
        "sonic\t1\t8\ta47\ts_tukamari0\t-\t-\t",
        "sonic\t2\t1\te6\tev0003_2\t-\tloop\t",
        "sonic\t2\t2\te0\tev0001_1\t-\t-\t\t0.5",
        "sonic\t2\t3\ta3\ts_wait3\t-\tnohold\t\t2",
        "sonic\t2\t4\t-\t-\t-\t-\t",
        "sonic\t2\t5\t-\t-\t-\t-\t",
        "sonic\t2\t6\t-\t-\t-\t-\t",
        "sonic\t2\t7\t-\t-\t-\t-\t",
        "sonic\t2\t8\t-\t-\t-\t-\t",
        "sonic\t3\t1\t-\t-\t-\t-\t",
        "sonic\t3\t2\t-\t-\t-\t-\t",
        "sonic\t3\t3\t-\t-\t-\t-\t",
        "sonic\t3\t4\t-\t-\t-\t-\t",
        "sonic\t3\t5\t-\t-\t-\t-\t",
        "sonic\t3\t6\t-\t-\t-\t-\t",
        "sonic\t3\t7\t-\t-\t-\t-\t",
        "sonic\t3\t8\t-\t-\t-\t-\t",
        "sonic\t4\t1\t-\t-\t-\t-\t",
        "sonic\t4\t2\t-\t-\t-\t-\t",
        "sonic\t4\t3\t-\t-\t-\t-\t",
        "sonic\t4\t4\t-\t-\t-\t-\t",
        "sonic\t4\t5\t-\t-\t-\t-\t",
        "sonic\t4\t6\t-\t-\t-\t-\t",
        "sonic\t4\t7\t-\t-\t-\t-\t",
        "sonic\t4\t8\t-\t-\t-\t-\t",
        "sonic\t0\t0\t-\t-\tHappy\t-\t",
    }, "\n") .. "\n"
    local GOLDEN_B1B2_SHA1 = "7e083813a685db127011cc32a0b9f64a0c61d677"
    local src = host_read(tests .. "/../build/release_1.0.0-beta1b2/addon/lua/gsa1/feat/sh_wheel.lua")
    local madeB
    if src then
        local mine = GSA1
        local okB = pcall(function()
            GSA1 = { CHARACTERS = mine.CHARACTERS }
            host_load(src, "sh_wheel_b1b2.lua")()
            local W2 = GSA1.Wheel
            local w = W2.DefaultWheel("sonic")
            w.pages[2][1] = { body = "e6", name = "ev0003_2", loop = true }
            w.pages[2][2] = { body = "e0", name = "ev0001_1", speed = 0.5 }
            w.pages[2][3] = { body = "a3", name = "s_wait3", nohold = true, speed = 2 }
            madeB = W2.Serialize({ sonic = w })
        end)
        GSA1 = mine
        check(okB and madeB == GOLDEN_B1B2 and sha1(madeB or "") == GOLDEN_B1B2_SHA1, "(28) H8: 1.0.0-beta1b2's own writer "
            .. "(the frozen release's sh_wheel.lua) makes exactly the stored copy (SHA-1 %s)", sha1(madeB or ""))
    else
        info("build/release_1.0.0-beta1b2 is not here: the beta-1 file is the copy stored in this test (its SHA-1 checked)")
    end
    local pb, bb = W.Parse(GOLDEN_B1B2)
    local backB = W.Serialize(pb)
    local sameB, nB = true, 0
    for l in string.gmatch(GOLDEN_B1B2, "[^\n]+") do
        if string.sub(l, 1, 6) == "sonic\t" then
            nB = nB + 1
            if not string.find(backB, l .. "\n", 1, true) then sameB = false end
        end
    end
    check(sha1(GOLDEN_B1B2) == GOLDEN_B1B2_SHA1 and bb == 0 and sameB and nB == 33,
        "(28) H8: a beta-1 wheel file (%s; SHA-1 %s) reads (%d bad lines) and its %d slot lines print back unchanged",
        madeB and "made by 1.0.0-beta1b2's own sh_wheel.lua" or "the stored copy", sha1(GOLDEN_B1B2), bb, nB)
end
LISTS["0:0"] = base28
G.FEATURES.emote = oldFeat28
G.EmoteLinesLoad, G.EmoteLines, G.EmoteLine, G.EmoteLinesInfo = nil, nil, nil, nil
G.EmoteEventLoad, G.EmoteEventReady = nil, nil
W.ResetHave()
W.lists, W.evLines, W.linesRead = {}, {}, nil
M.files[W.FILE] = nil
W.Load()
reset_calls()
end
GSA1.LogFlush()
local errs = {}
for _, e in ipairs(M.reported) do errs[#errs + 1] = e end
check(#errs == 0 and not string.find(M.files["gsa1/log.txt"] or "", "Lua error in wheel", 1, true),
    "no Lua error in the wheel's hooks%s", #errs > 0 and (": " .. errs[1]) or "")
GSA1.InputBlocked = prevBlocked
return done()
