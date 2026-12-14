-- G-SA1 emote wheel, the pure part (round 0.9.4a: sadc docs/research/faces_wheel_plan.md 4.6, 5.5, 7.1, 8.1, 8.3 with its
-- Review R.9 / R.18 and the owner's answers 10.1; faces_wheel_ui.md 2, 3; super2_plan.md 10.2, the CORRECTED reading;
-- round 0.9.4b, objects2_plan.md 11.2: the per-slot "Hold the last pose", the fonts per wheel size, the wheel's design;
-- round 0.9.4e, gsa1_rounds_plan.md 14.1aa: the per-slot play rate and the file's speed column; round 100-EV, G-SA1
-- 1.0.0-beta1, sadc docs/research/emotes_ev.md 4.2, 5, 7.3: the cutscene animations, keys "e<n>").
-- GSA1.Wheel = W: the wheel's geometry (the slot of a direction, the 4-degree hysteresis, the centre, the quads the HUD
-- draws), the file data/gsa1/emote_wheel.txt (parse, serialize, the read-only mirror), the default wheels (names only), how
-- a slot finds its animation again (by key while the key's entry still has the stored internal name, else by that name -
-- internal names are not unique: review R.9), the keys the wheel may not use. No GMod calls at load: feat/cl_wheel.lua
-- (input, the HUD, the page) and the tests use it. The animations themselves are the game's (libsa1's catalogue through
-- the module's gsa1.EmoteList); this file holds only names and numbers.
GSA1 = GSA1 or {}
GSA1.Wheel = GSA1.Wheel or {}
local W = GSA1.Wheel

W.NEEDS = { feature = "emote", version = 1, module = "0.9.4a" }
W.PAGES, W.SLOTS = 4, 8
W.FILE = "gsa1/emote_wheel.txt"
W.CENTRE = 0.35                 -- inside this part of the radius nothing is highlighted (the centre)
W.HYSTERESIS = 4                -- degrees past a border before the highlight changes
W.CURSOR_MAX = 1.2              -- the mouse cursor's reach (the rim = 1)
W.MOUSE_COUNTS = 300            -- mouse counts from the centre to the rim at sensitivity 1
W.TAP = 0.2                     -- s: a release this soon with nothing highlighted is a tap
-- a slot's options (the file's options column): loop = "loop it"; nohold = "Hold the last pose" switched OFF (round 0.9.4b,
-- objects2_plan.md 11.2: on by default, so only the exception is written)
W.OPTIONS = { loop = true, nohold = true }
-- round 0.9.4b: the end mode HOLD needs the module's feature "emote" version 2 (gsa1.EMOTE.HOLD); older modules play the
-- animation as 0.9.4a did (back to standing)
W.HOLD_NEEDS = { feature = "emote", version = 2, module = "0.9.4b" }

-- round 0.9.4e (gsa1_rounds_plan.md 14.1aa; the owner: "being able to change the animation's play rate"): each slot has a
-- play rate (W.SPEEDS, default 1x: the game's own rate) and gsa1_wheel_speed (W.SPEED_MIN..W.SPEED_MAX, default 1)
-- multiplies every one; the product goes to the module as gsa1.Emote's 4th argument, libsa1's sa1_emote_item.speed ("a
-- multiplier of the game's rate"; libsa1 takes 1/64..16: W.LIB_SPEED_MIN / MAX). It needs the module's feature "emote"
-- version 3; an older module plays at the game's rate. Only the body animation: a slot's face animation keeps its own
-- timing (the frames of its sequence, the Faces page).
W.SPEED_NEEDS = { feature = "emote", version = 3, module = "0.9.4e" }
W.SPEEDS = { 0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4 }
W.SPEED_MIN, W.SPEED_MAX = 0.25, 4
W.LIB_SPEED_MIN, W.LIB_SPEED_MAX = 1 / 64, 16

-- a slot's own play rate (nil, a bad or out-of-range value: 1)
function W.SlotSpeed(slot)
    local v = slot and tonumber(slot.speed)
    if not v or v ~= v or v < W.SPEED_MIN or v > W.SPEED_MAX then return 1 end
    return v
end
-- the rate an animation plays at: the slot's x the global one (gsa1_wheel_speed; nil / bad: 1), kept inside libsa1's range
function W.PlayRate(slot, global)
    local g = tonumber(global)
    if not g or g ~= g or g <= 0 then g = 1 end
    local r = W.SlotSpeed(slot) * g
    return math.min(math.max(r, W.LIB_SPEED_MIN), W.LIB_SPEED_MAX)
end
-- "2x", "0.5x", "0.75x", "1.5x", "0.0625x" (4 decimals at most)
function W.SpeedText(v)
    return string.format("%gx", math.floor((tonumber(v) or 1) * 10000 + 0.5) / 10000)
end
-- the file's speed column: "" -> nil (1x); a number in W.SPEED_MIN..W.SPEED_MAX -> it (1 -> nil); else nil, why
function W.ParseSpeed(text)
    text = tostring(text or "")
    if text == "" then return nil end
    local v = string.match(text, "^%d+%.?%d*$") and tonumber(text) or nil
    if not v or v < W.SPEED_MIN or v > W.SPEED_MAX then return nil, "speed " .. text end
    if v == 1 then return nil end
    return v
end

-- does a slot hold its animation's last frame (round 0.9.4b): its "Hold the last pose" is on (the default), it is not
-- looped ("loop it") and the animation plays once (a looping animation loops until the player moves). e: the catalogue
-- entry ({ play = "loop" / "once" / "hold" }); nil: unknown -> false
function W.HoldApplies(slot, e)
    if not slot or not e or slot.loop or slot.nohold then return false end
    return e.play ~= "loop"
end

-- the slot of a direction: degrees clockwise from up (0 = up, 90 = right); slot 1 up, then clockwise
function W.SlotOfAngle(deg)
    local a = (tonumber(deg) or 0) % 360
    return math.floor(((a + 22.5) % 360) / 45) + 1
end

-- the direction of a slot's middle (degrees clockwise from up)
function W.AngleOfSlot(slot)
    return ((tonumber(slot) or 1) - 1) * 45
end

-- degrees clockwise from up of a vector (x right, y UP); the mouse's y grows downwards: pass -dy
function W.Angle(x, y)
    return math.deg(math.atan2(x, y)) % 360
end

-- the highlighted slot for a direction with the hysteresis: prev stays while the direction is inside its sector widened
-- by W.HYSTERESIS degrees on both sides
function W.Pick(prev, deg)
    if prev and prev >= 1 and prev <= W.SLOTS then
        local d = math.abs(((deg - W.AngleOfSlot(prev)) + 180) % 360 - 180)
        if d <= 22.5 + W.HYSTERESIS then return prev end
    end
    return W.SlotOfAngle(deg)
end

-- the mouse cursor (x right, y up; the rim = 1) after a mouse move of (dx, dy) counts (dy down) at a sensitivity
function W.MoveCursor(cx, cy, dx, dy, sens)
    local k = (tonumber(sens) or 1) / W.MOUSE_COUNTS
    cx = cx + (tonumber(dx) or 0) * k
    cy = cy - (tonumber(dy) or 0) * k
    local len = math.sqrt(cx * cx + cy * cy)
    if len > W.CURSOR_MAX then
        cx, cy = cx * W.CURSOR_MAX / len, cy * W.CURSOR_MAX / len
    end
    return cx, cy
end

-- the slot the cursor points at (0: the centre)
function W.CursorSlot(prev, cx, cy)
    if math.sqrt(cx * cx + cy * cy) < W.CENTRE then return 0 end
    return W.Pick(prev ~= 0 and prev or nil, W.Angle(cx, cy))
end

-- the slot a point of a drawn wheel is in (x right, y DOWN from the wheel's centre; radii in the same unit): 0 the centre
-- (inside the inner radius), nil outside the wheel
function W.SlotAt(x, y, rin, rout)
    local len = math.sqrt(x * x + y * y)
    if len > rout then return nil end
    if len < rin then return 0 end
    return W.SlotOfAngle(W.Angle(x, -y))
end

-- the wheel's drawing: per slot `steps` convex quads (an annular sector is not convex) of { {x =, y =}, ... } in screen
-- coordinates (y down), clockwise on screen (surface.DrawPoly draws clockwise polygons), a gap of `gap` degrees between
-- sectors. Computed once per screen and wheel size (feat/cl_wheel.lua keeps them).
function W.SectorQuads(cx, cy, rin, rout, gap, steps)
    steps = steps or 6
    gap = gap or 1.5
    local out = {}
    for s = 1, W.SLOTS do
        local a0 = W.AngleOfSlot(s) - 22.5 + gap / 2
        local a1 = W.AngleOfSlot(s) + 22.5 - gap / 2
        local quads = {}
        for i = 0, steps - 1 do
            local b0 = math.rad(a0 + (a1 - a0) * i / steps)
            local b1 = math.rad(a0 + (a1 - a0) * (i + 1) / steps)
            local s0, c0, s1, c1 = math.sin(b0), math.cos(b0), math.sin(b1), math.cos(b1)
            quads[#quads + 1] = {
                { x = cx + s0 * rout, y = cy - c0 * rout },
                { x = cx + s1 * rout, y = cy - c1 * rout },
                { x = cx + s1 * rin, y = cy - c1 * rin },
                { x = cx + s0 * rin, y = cy - c0 * rin },
            }
        end
        out[s] = quads
    end
    return out
end

-- where a slot's label goes (the sector's middle, half-way between the radii)
function W.LabelPos(cx, cy, rin, rout, slot)
    local a = math.rad(W.AngleOfSlot(slot))
    local r = (rin + rout) / 2
    return cx + math.sin(a) * r, cy - math.cos(a) * r
end

-- a point at `r` from (cx, cy) in the direction `deg` (clockwise from up; screen y down)
function W.Polar(cx, cy, r, deg)
    local a = math.rad(deg)
    return cx + math.sin(a) * r, cy - math.cos(a) * r
end

-- a full ring (r0 < r1) as n convex quads, clockwise on screen (round 0.9.4b: the wheel's rims)
function W.RingQuads(cx, cy, r0, r1, n)
    n = n or 48
    local out = {}
    for i = 0, n - 1 do
        local a0, a1 = i * 360 / n, (i + 1) * 360 / n
        local x0, y0 = W.Polar(cx, cy, r1, a0)
        local x1, y1 = W.Polar(cx, cy, r1, a1)
        local x2, y2 = W.Polar(cx, cy, r0, a1)
        local x3, y3 = W.Polar(cx, cy, r0, a0)
        out[#out + 1] = { { x = x0, y = y0 }, { x = x1, y = y1 }, { x = x2, y = y2 }, { x = x3, y = y3 } }
    end
    return out
end

-- a filled circle as one convex polygon of n points, clockwise on screen
function W.Disc(cx, cy, r, n)
    n = n or 32
    local out = {}
    for i = 0, n - 1 do
        local x, y = W.Polar(cx, cy, r, i * 360 / n)
        out[#out + 1] = { x = x, y = y }
    end
    return out
end

-- twice the signed area of a polygon in screen coordinates (y down): > 0 when it runs clockwise on screen, the way
-- surface.DrawPoly needs it
function W.PolyArea2(poly)
    local a = 0
    for i = 1, #poly do
        local p, q = poly[i], poly[i % #poly + 1]
        a = a + p.x * q.y - q.x * p.y
    end
    return a
end

-- the separators: a thin radial bar (width px) in the middle of each gap between two sectors, from rin to rout; one
-- convex quad per border, clockwise on screen
function W.SeparatorQuads(cx, cy, rin, rout, width)
    local out = {}
    local h = (tonumber(width) or 2) / 2
    for s = 1, W.SLOTS do
        local b = math.rad(W.AngleOfSlot(s) - 22.5)
        local dx, dy = math.sin(b), -math.cos(b)          -- outwards
        local nx, ny = -dy, dx                            -- across (clockwise side)
        local q = {
            { x = cx + dx * rout - nx * h, y = cy + dy * rout - ny * h },
            { x = cx + dx * rout + nx * h, y = cy + dy * rout + ny * h },
            { x = cx + dx * rin + nx * h, y = cy + dy * rin + ny * h },
            { x = cx + dx * rin - nx * h, y = cy + dy * rin - ny * h },
        }
        if W.PolyArea2(q) < 0 then q = { q[4], q[3], q[2], q[1] } end
        out[s] = q
    end
    return out
end

-- the wheel's radii in pixels for a screen height and the size setting (faces_wheel_ui.md 2.2: 0.30 / 0.12 x ScrH)
function W.Radii(sh, size)
    local k = (tonumber(sh) or 768) * math.max(tonumber(size) or 1, 0.1)
    return 0.30 * k, 0.12 * k
end

-- the wheel's fonts (round 0.9.4b, the owner: "The animation wheel's font doesn't resize with the wheel ... the font
-- sucks"): fonts Garry's Mod ships (garrysmod/resource/fonts: "Roboto", "Roboto Cn" = Roboto Condensed, "Roboto Bk" =
-- Roboto Black - the tool gun's own font) or that Windows always has; never a font file of G-SA1's. Per choice (the
-- setting gsa1_wheel_font, 0-based) the face and weight of each role: label (a slot's animation name), small (numbers,
-- details, the hint), big (the centre's name: condensed, so long internal names fit), toast (what plays).
W.FONT_CHOICES = {
    { title = "Roboto (Garry's Mod's own)", label = { "Roboto Cn", 700 }, small = { "Roboto", 500 },
      big = { "Roboto Cn", 700 }, toast = { "Roboto Bk", 900 } },
    { title = "Segoe UI (Windows)", label = { "Segoe UI", 700 }, small = { "Segoe UI", 400 }, big = { "Segoe UI", 800 },
      toast = { "Segoe UI", 800 } },
    { title = "Bahnschrift (Windows 10 and 11)", label = { "Bahnschrift", 600 }, small = { "Bahnschrift", 400 },
      big = { "Bahnschrift", 700 }, toast = { "Bahnschrift", 700 } },
    { title = "Coolvetica (Garry's Mod's classic)", label = { "Coolvetica", 500 }, small = { "Roboto", 500 },
      big = { "Coolvetica", 500 }, toast = { "Coolvetica", 500 } },
}
W.FONT_ROLES = { "label", "small", "big", "toast" }
-- an even pixel size (fewer distinct fonts while the size slider moves), clamped
local function even_px(v, lo, hi)
    return math.max(lo, math.min(hi, math.floor(v / 2 + 0.5) * 2))
end
-- the pixel sizes of the roles for a screen height and the wheel's size: label / small / big follow the wheel's outer
-- radius (so they scale with gsa1_wheel_size and the screen), toast the screen only
function W.FontSizes(sh, size)
    local rout = W.Radii(sh, size)
    return { label = even_px(rout * 0.072, 10, 96), small = even_px(rout * 0.050, 10, 64),
             big = even_px(rout * 0.105, 14, 128), toast = even_px((tonumber(sh) or 768) * 0.030, 14, 96) }
end
-- the Garry's Mod font name of a role at a choice and size (made once per name by feat/cl_wheel.lua)
function W.FontName(role, choice, px)
    return string.format("gsa1_wheel_%s_%d_%d", role, tonumber(choice) or 0, tonumber(px) or 0)
end
-- the surface.CreateFont data of a role
function W.FontData(role, choice, px)
    local c = W.FONT_CHOICES[(tonumber(choice) or 0) + 1] or W.FONT_CHOICES[1]
    local f = c[role] or c.label
    return { font = f[1], size = px, weight = f[2], antialias = true, extended = true }
end

-- the wheel's accent colour (round 0.9.4b): the character's (Sonic blue, Tails orange, Knuckles red, Amy pink, E-102 grey,
-- Big purple), gold for Super Sonic - both entries, and Sonic while he is Super (super: true)
W.GOLD = { 255, 196, 40 }
function W.Accent(entry, super)
    if super then return W.GOLD end
    return W.COLOURS[entry] or W.COLOURS.sonic
end

-- the open / close animation (round 0.9.4b): 0..1 eased (ease-out cubic)
W.OPEN_TIME, W.CLOSE_TIME = 0.14, 0.12
function W.Ease(t)
    t = math.min(math.max(tonumber(t) or 0, 0), 1)
    local u = 1 - t
    return 1 - u * u * u
end
-- one step of a highlight's glow toward its target (0 or 1) over dt seconds (about 60 ms to most of the way)
function W.GlowStep(g, target, dt)
    local k = 1 - math.exp(-math.max(tonumber(dt) or 0, 0) * 22)
    return g + (target - g) * k
end

-- a text shortened with "..." to at most n characters
function W.Shorten(s, n)
    s = tostring(s or "")
    n = math.max(tonumber(n) or 12, 4)
    if #s <= n then return s end
    return string.sub(s, 1, n - 3) .. "..."
end

-- the controller buttons the wheel and its face trigger can use (XInput bits as the module reports them in GSA1.pad.raw;
-- feat/sh_super.lua's list, the same bits)
W.PAD_BUTTONS = {
    { 0, "None" }, { 0x0002, "D-pad down" }, { 0x0001, "D-pad up" }, { 0x0004, "D-pad left" }, { 0x0008, "D-pad right" },
    { 0x10000, "Left trigger (LT)" }, { 0x20000, "Right trigger (RT)" }, { 0x0100, "Left bumper (LB)" },
    { 0x0200, "Right bumper (RB)" }, { 0x0080, "Right stick click (RS)" }, { 0x0040, "Left stick click (LS)" },
    { 0x8000, "Y" }, { 0x4000, "X" }, { 0x0020, "Back / View" },
}
function W.PadTitle(b)
    for _, p in ipairs(W.PAD_BUTTONS) do
        if p[1] == b then return p[2] end
    end
    return string.format("button 0x%X", tonumber(b) or 0)
end
-- the pad bits the open wheel reads itself: A, B (cancel), LB / RB (pages)
W.PAD_A, W.PAD_B, W.PAD_LB, W.PAD_RB = 0x1000, 0x2000, 0x0100, 0x0200
W.PAD_DPAD = 0x000F
W.MOUSE_LEFT, W.MOUSE_RIGHT = 107, 108

-- the entries (GSA1.CHARACTERS): kind and the catalogue's form (1 = the General form while Super), the HUD's colour
W.COLOURS = {
    sonic = { 35, 110, 255 }, tails = { 250, 150, 30 }, knuckles = { 230, 45, 45 }, amy = { 245, 110, 180 },
    gamma = { 150, 160, 175 }, big = { 150, 90, 220 }, supersonic = { 255, 196, 40 }, supersonic_general = { 255, 196, 40 },
    -- 1.0.0-beta2 (emotes_ev.md 16.2.3): Dr. Eggman's red coat, Tikal's orange (G-SA1's own choice of shades)
    eggman = { 205, 45, 40 }, tikal = { 240, 135, 80 },
}
-- (1.0.0, sadc docs/research/gsa1_100_select.md 4.1: a skin's colour is its registry entry's char_color, feat/sh_skins.lua)
for _, id in ipairs(GSA1.Skins and GSA1.Skins.ORDER or {}) do
    local r, g, b = GSA1.Skins.ColorOf(GSA1.Skins.SKINS[id])
    if r then W.COLOURS[id] = { r, g, b } end
end
-- (0.9.9: Dr. Eggman, Tikal and "?" have no wheel: nowheel, sh_config.lua.) 1.0.0-beta2 (emotes_ev.md 16.2.3; the owner's answer
-- 10): an entry with wheelIfListed (Dr. Eggman, Tikal) has a wheel when the module lists its animations: on the client W.IsListed
-- (feat/cl_wheel.lua: gsa1.EmoteList of its kind is not empty), on the server (no module) always; the "?" keeps nowheel
function W.HasWheelDef(c, name)
    if type(c) ~= "table" then return false end
    if not c.nowheel then return true end
    if not c.wheelIfListed then return false end
    if CLIENT and W.IsListed then return W.IsListed(name or c.name) == true end
    return not CLIENT
end
function W.HasWheel(name)
    return W.HasWheelDef(W.EntryOf(name), name)
end
function W.Entries()
    local out = {}
    for _, c in ipairs(GSA1.CHARACTERS or {}) do
        if W.HasWheelDef(c, c.name) then out[#out + 1] = c end
    end
    return out
end
-- the entries the wheel file may hold (1.0.0-beta2): every one with a wheel or one if listed, so a session in which the module
-- lists nothing for Dr. Eggman (an older module, no disc yet) never drops his slots from the file
function W.FileEntries()
    local out = {}
    for _, c in ipairs(GSA1.CHARACTERS or {}) do
        if not c.nowheel or c.wheelIfListed then out[#out + 1] = c end
    end
    return out
end
-- why an entry of wheelIfListed has no wheel now (nil: it has one, or it never has one)
function W.NoWheelText(name)
    local c = W.EntryOf(name)
    if not (c and c.nowheel and c.wheelIfListed) or W.HasWheel(name) then return nil end
    return string.format("%s has no emote wheel yet: the module lists none of %s animations (an older G-SA1 module or libsa1, "
        .. "the disc not loaded yet, or this build's check of their pace and welds, L7, not passed)", c.title or name,
        c.kind == 4 and "her" or "his")
end
-- the faces' reason on the wheel's page (1.0.0-beta2, emotes_ev.md 16.2.3 item 3)
W.NO_FACE_WHY = { eggman = "Dr. Eggman has no faces in the game's code", tikal = "Tikal's faces are not in libsa1 yet" }
function W.EntryOf(name)
    for _, c in ipairs(GSA1.CHARACTERS or {}) do
        if c.name == name then return c end
    end
    return nil
end
-- kind, form of an entry's catalogue (nil: not an entry)
function W.KindForm(name)
    local c = W.EntryOf(name)
    if not c then return nil end
    return c.kind, c.form == "general" and 1 or 0
end
function W.Title(name)
    local c = W.EntryOf(name)
    return c and c.title or tostring(name)
end

-- the default wheels (faces_wheel_plan.md 8.3; bodies from emote_wheel_lib.md 3.4, every one offered in the research's
-- TSVs; faces are the face animations of feat/sh_faces.lua's defaults; "x" = an extra motion found by its name). Page 1 only.
local function d(body, name, face) return { body = body, name = name, face = face } end
W.DEFAULTS = {
    sonic = { centre = "Happy",
        d("a75", "s_kimepose0", "Happy"), d("a3", "s_wait3"), d("a5", "s_wait_a1", "Blink"), d("a26", "s_rollfly", "Surprised"),
        d("a70", "s_zitabata", "Shock"), d("a81", "s_furatsuki0", "Eyes closed"), d("a84", "s_awa0"), d("a47", "s_tukamari0") },
    tails = { centre = "Happy",
        d("a54", "m_kimepose0", "Happy"), d("a56", "m_losepose0", "Sad"), d("x", "m_taiki0", "Sleepy"),
        d("a5", "m_wait_a1", "Blink"), d("a33", "m_rollfly0", "Surprised"), d("a94", "m_zitabata", "Shock"),
        d("a37", "m_flyup"), d("a43", "m_atack_1") },
    knuckles = { centre = "Happy",
        d("a39", "k_kimepose0", "Happy"), d("x", "k_taiki1", "Angry talk"), d("x", "k_wait_b1"), d("x", "k_item_fg1"),
        d("a5", "k_wait_a1", "Blink"), d("a54", "k_panch0"), d("a56", "k_panch2"), d("a30", "k_rollfly0", "Surprised") },
    amy = { centre = "Happy",
        d("a42", "a_kimepose0", "Happy"), d("x", "a_taiki0", "Angry talk"), d("x", "a_kakure0", "Surprised"),
        d("x", "a_mogura1"), d("a5", "a_wait_a1", "Blink"), d("a85", "a_rollat0"), d("a81", "a_attack1"),
        d("a87", "a_rollat2", "Eyes closed") },
    gamma = {
        d("a67", "e_taiki0"), d("x", "e_kimepose0"), d("a43", "e_wait2"), d("a46", "e_wwait0"), d("a49", "e_hover1"),
        d("a77", "e_item_f1"), d("a80", "e_item_g1"), d("a62", "e_shoot0") },
    big = { centre = "Talk",
        d("a48", "b_kimepose0", "Talk"), d("a2", "b_wait_a1", "Blink"), d("a60", "b_joysmall", "Talk"),
        d("a61", "b_joymiddle"), d("a62", "b_joybig0", "Talk"), d("a47", "b_zitabata0"), d("a92", "b_wwait0", "Sleepy"),
        d("x", "b_item_u1") },
    supersonic = {
        d("a130", "ss_wait0"), d("a139", "s_kimepose0"), d("a131", "ss_move0"), d("a132", "ss_move1"),
        d("a133", "ss_move2"), d("a3", "s_wait3"), d("a5", "s_wait_a1"), d("a81", "s_furatsuki0") },
}
W.DEFAULTS.supersonic_general = W.DEFAULTS.supersonic
-- 1.0.0-beta2 (emotes_ev.md 16.12 Q1, the default, and master 25a): Dr. Eggman's standing, walking, jogging, braking and turning
-- round, then his laugh, success gesture and double arm sweep (the three extras, found by name); Tikal's standing, running,
-- ducking and her fourth move, then four of her cutscene animations that stay on the spot and do not lie down (libsa1's EVENT
-- entries 1, 2, 7 and 35: no SA1_EMOTE_F_ROOT_MOVES, F_LIFTED or F_RESTS_ON, no lift). No faces (W.NO_FACE_WHY). Names from
-- libsa1's catalogue (src/sa1_emote_names.c, src/sa1_emote_events.c: the motions' file names)
W.DEFAULTS.eggman = {
    d("a0", "g_g0001_eggman"), d("a4", "g_g0002_eggman"), d("a6", "g_g0003_eggman"), d("a15", "g_g0004_eggman"),
    d("a16", "g_g0005_eggman"), d("x", "g_g0006_eggman"), d("x", "g_g0007_eggman"), d("x", "g_g0008_eggman") }
W.DEFAULTS.tikal = {
    d("a0", "ti_wait"), d("a1", "ti_walk"), d("a6", "ti_dame"), d("a8", "(no label) TIKAL_PROG_0CB356C0"),
    d("e1", "ev0022_2"), d("e2", "ev0022_3"), d("e7", "ev0068_1"), d("e35", "ev00fe_3") }
-- 0.9.9f: Metal Sonic plays Sonic's rows (sadc docs/research/metal099e.md 4.6); he has no face, so none of the faces
do
    local own = { }
    for i, it in ipairs(W.DEFAULTS.sonic) do
        local c = {}
        for k, v in pairs(it) do c[k] = v end
        c.face = nil
        own[i] = c
    end
    -- (1.0.0, select 4.1: every skin of the registry plays its base's rows; Sonic's are the only base in 1.0.0)
    for _, id in ipairs(GSA1.Skins and GSA1.Skins.ORDER or {}) do
        if GSA1.Skins.SKINS[id].base == "sonic" then W.DEFAULTS[id] = own end
    end
end

-- a wheel: { pages = { [1..4] = { [1..8] = slot } }, centre = { face = name | nil } }; slot = { body = "a75" | "x3" | "x" |
-- "stop" | nil, name = internal name | nil, face = name | nil, loop = true | nil, nohold = true | nil (round 0.9.4b: "Hold
-- the last pose" switched off), label = "", speed = 0.25..4 | nil (round 0.9.4e: the play rate; nil = 1x) }
function W.EmptyWheel()
    local w = { pages = {}, centre = {} }
    for p = 1, W.PAGES do
        w.pages[p] = {}
        for s = 1, W.SLOTS do w.pages[p][s] = {} end
    end
    return w
end
function W.CopyWheel(src)
    local w = W.EmptyWheel()
    if not src then return w end
    for p = 1, W.PAGES do
        for s = 1, W.SLOTS do
            local o = src.pages and src.pages[p] and src.pages[p][s]
            if o then
                w.pages[p][s] = { body = o.body, name = o.name, face = o.face, loop = o.loop, nohold = o.nohold,
                                  label = o.label, speed = o.speed }
            end
        end
    end
    w.centre = { face = src.centre and src.centre.face or nil }
    return w
end
-- an entry's default wheel (page 1 of W.DEFAULTS, pages 2-4 empty)
function W.DefaultWheel(entry)
    local w = W.EmptyWheel()
    local def = W.DEFAULTS[entry]
    if not def then return w end
    for s = 1, W.SLOTS do
        local o = def[s]
        if o then w.pages[1][s] = { body = o.body, name = o.name, face = o.face } end
    end
    w.centre.face = def.centre
    return w
end

-- something in a slot (a body or a face)
function W.SlotUsed(slot)
    return slot ~= nil and (slot.body ~= nil or slot.face ~= nil)
end
function W.PageUsed(w, p)
    for s = 1, W.SLOTS do
        if W.SlotUsed(w.pages[p] and w.pages[p][s]) then return true end
    end
    return false
end
-- the pages to show: page 1 always, then every page with something on it
function W.Pages(w)
    local out = { 1 }
    for p = 2, W.PAGES do
        if W.PageUsed(w, p) then out[#out + 1] = p end
    end
    return out
end
-- the next page to show from p in direction dir (+1 / -1), empty pages skipped, round
function W.NextPage(w, p, dir)
    local list = W.Pages(w)
    local at = 1
    for i, q in ipairs(list) do
        if q == p then at = i end
    end
    at = ((at - 1 + (dir < 0 and -1 or 1)) % #list) + 1
    return list[at]
end
-- slots used / 33 (32 slots and the centre)
function W.UsedCount(w)
    local n = 0
    for p = 1, W.PAGES do
        for s = 1, W.SLOTS do
            if W.SlotUsed(w.pages[p][s]) then n = n + 1 end
        end
    end
    if w.centre and w.centre.face then n = n + 1 end
    return n
end

-- the file (faces_wheel_plan.md 8.1) -----------------------------------------------------------------------------------
W.HEADER = {
    "# G-SA1 emote wheel - written by Q menu > Options > G-SA1 > Emote wheel; one line per slot, tab-separated:",
    "# entry  page  slot  body  name  face  options  label  [speed]",
    "#   entry    a GSA1.CHARACTERS name: sonic tails knuckles amy gamma big supersonic supersonic_general",
    "#   page     1-4 and slot 1-8 (1 = up, then clockwise); page 0 slot 0 = the centre (its body is always \"-\")",
    "#   body     a<row> (an action row) | x<extra> (an extra motion) | e<n> (a cutscene animation, G-SA1 1.0.0) | stop | -",
    "#            | file (an animation file, G-SA1 1.0.0-beta2: the name column is the file's name in its character's",
    "#            folder garrysmod/data/gsa1/anims/<folder>/; a file not there is kept and shown as \"missing: <name>\")",
    "#   name     the body's internal name (\"-\" for stop / -): the key is used while its entry has this name, else the name",
    "#            finds the entry again (a renumbered row; names are not unique, so never the name alone); a name found",
    "#            nowhere is kept in the file and shown as \"missing: <name>\"",
    "#   face     a face animation's name in face_anims.txt, or \"-\"",
    "#   options  comma list (loop: loop it; nohold: \"Hold the last pose\" off) or \"-\"",
    "#   label    reserved for custom names (later); empty",
    "#   speed    (G-SA1 0.9.4e, only when not 1) the slot's play rate: 0.25-4 times the game's rate; absent = 1",
}

local function valid_body(b)
    return b == "-" or b == "stop" or b == "x" or string.match(b, "^a%d+$") ~= nil or string.match(b, "^x%d+$") ~= nil or
        string.match(b, "^e%d+$") ~= nil or b == "file"        -- (1.0.0-beta2: an animation file, W.IsFile)
end

-- text -> wheels { [entry] = wheel }, bad lines (count), notes { "line 7: ..." }
function W.Parse(text)
    local out, bad, notes = {}, 0, {}
    if type(text) ~= "string" then return out, 0, notes end
    local n = 0
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        n = n + 1
        line = string.gsub(line, "\r$", "")
        if line ~= "" and string.sub(line, 1, 1) ~= "#" and not string.match(line, "^version\t") then
            local f = {}
            for field in string.gmatch(line .. "\t", "([^\t]*)\t") do f[#f + 1] = field end
            local entry, page, slot = f[1], tonumber(f[2]), tonumber(f[3])
            local body, name, face, opts = f[4], f[5], f[6], f[7]
            -- 0.9.4e: the 9th column, the slot's play rate (absent in older files: 1x)
            local speed, swhy = W.ParseSpeed(f[9])
            local why
            if not (entry and W.EntryOf(entry)) then
                why = "unknown character " .. tostring(entry)
            elseif not (page and slot and page == math.floor(page) and slot == math.floor(slot) and
                ((page == 0 and slot == 0) or (page >= 1 and page <= W.PAGES and slot >= 1 and slot <= W.SLOTS))) then
                why = "page / slot " .. tostring(f[2]) .. " / " .. tostring(f[3])
            elseif not (body and valid_body(body)) then
                why = "body " .. tostring(body)
            elseif page == 0 and body ~= "-" then
                why = "the centre has no body animation"
            elseif not (name and name ~= "" and face and face ~= "" and opts and opts ~= "") then
                why = "too few columns"
            elseif swhy then
                why = swhy
            else
                local loop, nohold = false, false
                if opts ~= "-" then
                    for o in string.gmatch(opts, "[^,]+") do
                        if o == "loop" then
                            loop = true
                        elseif o == "nohold" then
                            nohold = true
                        elseif not W.OPTIONS[o] then
                            why = "option " .. o
                        end
                    end
                end
                if not why then
                    local w = out[entry]
                    if not w then
                        w = W.EmptyWheel()
                        out[entry] = w
                    end
                    if page == 0 then
                        w.centre.face = face ~= "-" and face or nil
                    else
                        w.pages[page][slot] = {
                            body = body ~= "-" and body or nil, name = name ~= "-" and name or nil,
                            face = face ~= "-" and face or nil, loop = loop or nil, nohold = nohold or nil,
                            label = f[8] or "", speed = speed,
                        }
                    end
                end
            end
            if why then
                bad = bad + 1
                notes[#notes + 1] = string.format("line %d: %s", n, why)
            end
        end
    end
    return out, bad, notes
end

local function clean(s)
    s = tostring(s or "")
    s = string.gsub(s, "[\t\r\n]", " ")
    return s
end

-- wheels -> text (the edited entries, each written whole: 32 slots and the centre, in GSA1.CHARACTERS order). The speed
-- column (0.9.4e) is written only for a slot with an animation whose rate is not 1x: without changed rates the slot lines
-- are exactly 0.9.4d's (the header has one comment line more), and 0.9.4d's reader takes a line with the 9th column (it
-- reads columns 1-8 and ignores the rest), so going back to 0.9.4d loses only the rates
function W.Serialize(wheels)
    local lines = {}
    for _, l in ipairs(W.HEADER) do lines[#lines + 1] = l end
    lines[#lines + 1] = "version\t1"
    for _, c in ipairs(W.FileEntries()) do       -- (1.0.0-beta2: never drops a wheel the module does not list now)
        local w = wheels and wheels[c.name]
        if w then
            for p = 1, W.PAGES do
                for s = 1, W.SLOTS do
                    local o = w.pages[p][s] or {}
                    local opts = {}
                    if o.loop then opts[#opts + 1] = "loop" end
                    if o.nohold then opts[#opts + 1] = "nohold" end
                    local cols = { c.name, tostring(p), tostring(s), clean(o.body or "-"),
                        clean(o.body and o.body ~= "stop" and o.name or "-"), clean(o.face or "-"),
                        #opts > 0 and table.concat(opts, ",") or "-", clean(o.label or "") }
                    local sp = W.SlotSpeed(o)
                    if o.body and o.body ~= "stop" and sp ~= 1 then cols[#cols + 1] = string.format("%g", sp) end
                    lines[#lines + 1] = table.concat(cols, "\t")
                end
            end
            lines[#lines + 1] = table.concat({ c.name, "0", "0", "-", "-", clean(w.centre and w.centre.face or "-"), "-",
                "" }, "\t")
        end
    end
    return table.concat(lines, "\n") .. "\n"
end

-- the read-only mirror for the session log: "sonic 9/33; big 9/33" (the edited entries), "" when none
function W.MirrorString(wheels)
    local out = {}
    for _, c in ipairs(W.FileEntries()) do
        local w = wheels and wheels[c.name]
        if w then out[#out + 1] = string.format("%s %d/33", c.name, W.UsedCount(w)) end
    end
    return table.concat(out, "; ")
end

-- the catalogue ------------------------------------------------------------------------------------------------------------
-- a list from gsa1.EmoteList ({ n, [i] = { key, name, dup, ... } }) gets its key index (list.byKey) once
function W.Index(list)
    if not list then return nil end
    if list.byKey then return list end
    local by = {}
    for i = 1, tonumber(list.n) or #list do
        local e = list[i]
        if e and e.key then
            e.pos = i
            by[e.key] = e
        end
    end
    list.byKey = by
    return list
end

-- round 0.9.9a: names the catalogue gave up, by the entry's new name. Knuckles' row 39 is his level clear pose (the game requests
-- it where Sonic requests 75 and Tails 54); the SA Tools labels called it k_panch0. A slot saved as "a39 k_panch0" stays on row 39.
W.OLD_NAMES = { k_kimepose0 = "k_panch0" }

-- the entry a slot plays (review R.9): the stored key while its entry still has the stored internal name (or the name that entry
-- had, W.OLD_NAMES); else the first entry with that name that is no duplicate of another (dup 0); nil, "missing" when the name
-- is nowhere. A body without a name (an old line, a hand edit) goes by its key.
function W.Resolve(list, body, name)
    if not body or body == "-" or body == "stop" then return nil end
    -- 1.0.0-beta2: an animation file is never looked up in the catalogue (not even by its name): feat/cl_wheel.lua W.FileEntry
    if body == "file" then return nil, "file" end
    list = W.Index(list)
    if not list then return nil, "no list" end
    local named = name ~= nil and name ~= "" and name ~= "-"
    local e = list.byKey[body]
    if e and (not named or e.name == name or W.OLD_NAMES[e.name] == name) then return e, "key" end
    if named then
        local first
        for i = 1, tonumber(list.n) or #list do
            local x = list[i]
            if x and x.name == name then
                if (tonumber(x.dup) or 0) == 0 then return x, "name" end
                first = first or x
            end
        end
        if first then return first, "name" end
    end
    return nil, "missing"
end

-- the keys the wheel key may not be (faces_wheel_ui.md 2.5): the character's own input (the binds below, found with
-- input.LookupBinding), the interact key (+use), the voice chat key and the Super key (gsa1_super_key); the face trigger
-- may be a mouse button (it acts only while the wheel is open) but not the wheel key itself. Returns the reason or nil.
W.RESERVED_BINDS = {
    { "+jump", "the jump key" }, { "+duck", "the action key (crouch)" }, { "+attack", "the action key (attack)" },
    { "+attack2", "the action key (attack 2)" }, { "+reload", "the second action key" }, { "+forward", "a movement key" },
    { "+back", "a movement key" }, { "+moveleft", "a movement key" }, { "+moveright", "a movement key" },
    { "+use", "the interact key" }, { "+voicerecord", "the voice chat key" },
}
-- 0.9.5 (gsa1_095_plan.md 6.4 task 5): board_key (gsa1_board_key) is refused too; the board key's own refusals are
-- feat/cl_board.lua B.KeyRefused (this function plus the wheel's, the faces' and the interaction feature's keys)
function W.KeyRefusal(code, lookup, keycode, super_key, board_key)
    code = tonumber(code) or 0
    if code <= 0 then return nil end
    if super_key and code == super_key then return "the Super transformation key" end
    if board_key and board_key > 0 and code == board_key then return "the board key" end
    if lookup and keycode then
        for _, b in ipairs(W.RESERVED_BINDS) do
            local name = lookup(b[1])
            local k = name and keycode(name)
            if k and k == code then return b[2] .. " (" .. b[1] .. ")" end
        end
    elseif code == W.MOUSE_LEFT or code == W.MOUSE_RIGHT then
        return "a mouse button (the action key)"
    end
    return nil
end

-- the cutscene animations (round 100-EV, G-SA1 1.0.0-beta1; sadc docs/research/emotes_ev.md 4.2, 5, 7.3) -------------------
-- The characters' animations of the game's cutscenes, on the wheel as "e<n>" keys (n: the place among the character's
-- cutscene animations; the internal name "ev0003_2" = cutscene EV0003, the character's 2nd animation in it). They need the
-- module's feature "emote" version 4 (gsa1.EmoteEventLoad / EmoteEventReady); with an older module none is listed. Each is
-- read from the owner's disc the first time it is needed, in the background: a play waits up to W.EV_WAIT s for it (the
-- waiting rule, W.EvWait), "loading the cutscene animation..." shows after W.EV_SHOW s.
W.EV_NEEDS = { feature = "emote", version = 4, module = "1.0.0-beta1" }
W.EV_GROUP = "cutscene"
W.EV_WAIT, W.EV_SHOW = 1.5, 0.2
-- the owner's question 9 (gsa1_100_master.md 12) is open: its default, the story names in the Cutscene list, the number
-- always shown beside them. One switch here
W.EV_STORY_NAMES = true
-- the stories by the cutscenes' number ranges (MEASURED from the casts, emotes_ev.md 5.2; the names UNVERIFIED: the owner's
-- checklist); past them "other"
W.EV_STORIES = {
    { 0x0001, 0x002F, "Sonic's story" }, { 0x0030, 0x005F, "Tails' story" }, { 0x0060, 0x007F, "Amy's story" },
    { 0x0080, 0x00AF, "Knuckles' story" }, { 0x00B0, 0x00CF, "E-102's story" }, { 0x00D0, 0x00EF, "Big's story" },
    { 0x00F0, 0x00FF, "the last story" },
}
W.CAST_TITLES = { sonic = "Sonic", eggman = "Eggman", tails = "Tails", knuckles = "Knuckles", tikal = "Tikal", amy = "Amy",
                  gamma = "E-102", big = "Big", supersonic = "Super Sonic" }
-- a cast's name of each kind (SA1_CHAR_*): an entry's own is its kind's (a skin plays its base kind's animations)
W.CAST_OF_KIND = { [0] = "sonic", [1] = "eggman", [2] = "tails", [3] = "knuckles", [4] = "tikal", [5] = "amy", [6] = "gamma",
                   [7] = "big", [8] = "supersonic" }

-- "EV0003"
function W.EvName(event)
    return string.format("EV%04X", tonumber(event) or 0)
end
-- the story of a cutscene number ("Sonic's story"; "other")
function W.EvStory(event)
    local n = tonumber(event) or 0
    for _, s in ipairs(W.EV_STORIES) do
        if n >= s[1] and n <= s[2] then return s[3] end
    end
    return "other"
end
-- a catalogue row of a cutscene animation (its source 2, or its "e" key)
function W.IsEv(e)
    return e ~= nil and (tonumber(e.source) == 2 or string.match(tostring(e.key or ""), "^e%d+$") ~= nil)
end
-- the short text of a cutscene animation: "EV0003 #2"
function W.EvShort(e)
    return string.format("%s #%d", W.EvName(e.event), tonumber(e.event_order) or 0)
end
-- the Cutscene list's label: "EV0003 - Sonic's story - with Tails (4)": the number, the story (W.EV_STORY_NAMES), the other
-- characters with animations in it, the count of this character's animations in it
function W.EvLabel(event, entry, cast, count)
    local kind = W.KindForm(entry)
    local own = kind and W.CAST_OF_KIND[kind] or entry
    local others = {}
    for _, nm in ipairs(cast or {}) do
        if nm ~= own then others[#others + 1] = W.CAST_TITLES[nm] or nm end
    end
    local parts = { W.EvName(event) }
    if W.EV_STORY_NAMES then parts[#parts + 1] = W.EvStory(event) end
    if #others > 0 then parts[#parts + 1] = "with " .. table.concat(others, ", ") end
    return table.concat(parts, " - ") .. string.format(" (%d)", tonumber(count) or 0)
end
-- the cutscenes of a list: { { event, count, cast } } in number order; an animation several cutscenes use counts in each
function W.EvCutscenes(list)
    local by, out = {}, {}
    for i = 1, list and (tonumber(list.n) or #list) or 0 do
        local e = list[i]
        if W.IsEv(e) then
            local evs = (type(e.events) == "table" and #e.events > 0) and e.events or { e.event }
            for _, ev in ipairs(evs) do
                ev = tonumber(ev) or 0
                local c = by[ev]
                if not c then
                    c = { event = ev, count = 0, cast = ev == tonumber(e.event) and e.cast or nil }
                    by[ev] = c
                    out[#out + 1] = c
                end
                c.count = c.count + 1
                if not c.cast and ev == tonumber(e.event) then c.cast = e.cast end
            end
        end
    end
    table.sort(out, function(a, b) return a.event < b.event end)
    return out
end
-- does a cutscene animation belong to cutscene `ev` (nil: every cutscene)
function W.EvIn(e, ev)
    if ev == nil then return true end
    ev = tonumber(ev)
    if tonumber(e.event) == ev then return true end
    for _, x in ipairs(type(e.events) == "table" and e.events or {}) do
        if tonumber(x) == ev then return true end
    end
    return false
end
-- the waiting rule (emotes_ev.md 4.2) as a pure function. w: the waiting play { at = when it was asked }; ready: what
-- gsa1.EmoteEventReady says now (true, false, or nil with err). Returns "play" | "wait" | "fail" | "late" and, for "wait",
-- whether "loading the cutscene animation..." shows now (after W.EV_SHOW s; never before)
function W.EvWait(w, now, ready)
    if ready == true then return "play", false end
    if ready == nil then return "fail", false end
    local t = (tonumber(now) or 0) - (tonumber(w and w.at) or 0)
    if t >= W.EV_WAIT then return "late", false end
    return "wait", t >= W.EV_SHOW
end

-- the animation files on the wheel (G-SA1 1.0.0-beta2; sadc docs/research/gsa1_100_b2.md M-5, gsa1_100_photo.md 6.5, 6.6,
-- 6.8 with RX.13) --------------------------------------------------------------------------------------------------------------
-- A slot { body = "file", name = "<the file's name>" } holds an animation file of its character's folder
-- garrysmod/data/gsa1/anims/<W.AnimFolder(entry)>/ (a .saanim file, or a made pose .saanim.dat). The file keeps the slot as
-- written (the name column is the file's name; W.Parse / W.Serialize change nothing), a file that is not there is kept and
-- shown as "missing: <name>". Reading and playing the files is the feature that fills feat/cl_wheel.lua's W.FileBody (photo
-- mode's cast, feat/cl_anims.lua): this file has only the names.
function W.IsFile(slot)
    return slot ~= nil and slot.body == "file"
end
-- the folder of an entry's files (photo 6.5): its kind's; both Super Sonics and every skin of Sonic use "sonic"
W.ANIM_FOLDERS = { [0] = "sonic", [1] = "eggman", [2] = "tails", [3] = "knuckles", [4] = "tikal", [5] = "amy", [6] = "gamma",
                   [7] = "big", [8] = "sonic" }
function W.AnimFolder(entry)
    local kind = W.KindForm(entry)
    return kind and W.ANIM_FOLDERS[kind] or nil
end
-- a file's name as the wheel shows it: without ".saanim" / ".saanim.dat"
function W.FileTitle(name)
    name = tostring(name or "")
    local t = string.match(name, "^(.+)%.saanim%.dat$") or string.match(name, "^(.+)%.saanim$")
    return t or name
end
-- a name that may be looked up among a folder's file.Find names (RX.13: never joined into a path; a name with a path
-- character, "..", a control character or a tab, or longer than 96 characters, matches nothing and shows "missing")
W.FILE_NAME_MAX = 96
function W.FileNameSafe(name)
    if type(name) ~= "string" or name == "" or #name > W.FILE_NAME_MAX then return false end
    if string.find(name, "[%c/\\:]") or string.find(name, "..", 1, true) then return false end
    return string.match(name, "%.saanim$") ~= nil or string.match(name, "%.saanim%.dat$") ~= nil
end

-- the cutscenes' lines (G-SA1 1.0.0-beta2; sadc docs/research/emotes_ev.md 16.3.3, 16.3.6 with RY.7; the owner's answer 11: a
-- cutscene's line as a hint in the Cutscene list) ---------------------------------------------------------------------------
-- The pure parts: the words, the labels, which line sits beside an animation, the reading's counts. The lines themselves come
-- from the owner's disc through the module (feature "emote" 5: gsa1.EmoteLinesLoad / EmoteLines / EmoteLine) and live only in
-- feat/cl_wheel.lua's W.evLines (memory; never a file, the log, the clipboard, a picture or a network message).
W.LINES_NEEDS = { feature = "emote", version = 5, module = "1.0.0-beta2" }
-- gsa1_wheel_ev_lines: 0 off, else the game's language numbers (Japanese, 0 in the game, is not offered)
W.LINE_LANGUAGES = { { 0, "Off" }, { 1, "English" }, { 2, "French" }, { 3, "Spanish" }, { 4, "German" } }
function W.LanguageName(n)
    for _, l in ipairs(W.LINE_LANGUAGES) do
        if l[1] == tonumber(n) then return l[2] end
    end
    return "Off"
end
-- how a line sits beside an animation (libsa1's SA1_LINE_*: 0 none)
W.LINE_HOW = { [1] = "said as it starts", [2] = "said next", [3] = "said before it", [4] = "the cutscene's first line" }
-- the Cutscene list's label with the short form of the cutscene's first line: EV0003 - Sonic's story - with Tails (4) - "..."
function W.EvLabelLine(label, short)
    if type(short) ~= "string" or short == "" then return label end
    return label .. ' - "' .. short .. '"'
end
-- the line beside cutscene animation e in cutscene ev (nil or its home: e.line / e.line_how; another one of e.events:
-- e.lines_by_event[ev]): line number (-1 none), how (W.LINE_HOW's number; 0 none)
function W.LineOf(e, ev)
    if type(e) ~= "table" then return -1, 0 end
    ev = tonumber(ev)
    if ev ~= nil and ev ~= tonumber(e.event) then
        local t = type(e.lines_by_event) == "table" and e.lines_by_event[ev] or nil
        if type(t) ~= "table" then return -1, 0 end
        return tonumber(t.line) or -1, tonumber(t.how) or 0
    end
    return tonumber(e.line) or -1, tonumber(e.line_how) or 0
end
-- the reading of a character's cutscenes: R = { events = { ev, ... }, state = { [ev] = "pending" | "read" | "none" | a code } }
-- -> read, with lines (every one but "none"), pending, refused { "EV0012 (bad_disc)", ... }
function W.LinesCount(R)
    local read, with, pending, refused = 0, 0, 0, {}
    for _, ev in ipairs(R and R.events or {}) do
        local st = R.state and R.state[ev]
        if st ~= "none" then with = with + 1 end
        if st == "read" then
            read = read + 1
        elseif st == "pending" or st == nil then
            pending = pending + 1
        elseif st ~= "none" then
            refused[#refused + 1] = string.format("%s (%s)", W.EvName(ev), tostring(st))
        end
    end
    return read, with, pending, refused
end
-- the page's status: "dialogue lines: 41 of 68 cutscenes read"
function W.LinesStatusText(R)
    local read, with, pending = W.LinesCount(R)
    return string.format("dialogue lines: %d of %d cutscenes read%s", read, with, pending > 0 and " (reading)" or "")
end
-- the session log's self-check line (numbers and the cutscenes' numbers only: never a line)
function W.LinesSelfCheck(title, language, R, dropped)
    local read, with, _, refused = W.LinesCount(R)
    return string.format("cutscene lines: %d of %d cutscenes read for %s (%s), %d bytes dropped%s", read, with, tostring(title),
        W.LanguageName(language), tonumber(dropped) or 0, #refused > 0 and ("; refused: " .. table.concat(refused, ", ")) or "")
end

