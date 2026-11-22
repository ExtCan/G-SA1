-- feat_mirror_test.lua - the mirror fix's addon side (1.0.0-beta1b, sadc/build/research/mirror; the owner, beta 1a2: Mecha Sonic's chest "looks like it
-- should be mirrored instead of repeated") in Garry's Mod's own LuaJIT, on tests/lua_mock_rt.lua's render-target pixel model.
--   lua_host tests/feat_mirror_test.lua <tests dir> <addon/lua dir>
-- THE FIX (session.hpp WRAP_FLIP_U 0x20 / WRAP_FLIP_V 0x40): a batch whose axis is mirrored (the Dreamcast's SA1_MAT_FLIP_U / _V without the clamp)
-- samples a render target twice the texture's size along that axis - the texture, then its mirror image - with plain repeat, and the module halves its
-- UVs on that axis. THE CLAIM this test proves on the painted pixels: sampling the doubled target D with repeat at u / 2 gives exactly what sampling the
-- texture T with mirrored repeat (texel i of period 2n: i < n ? i : 2n - 1 - i) gives at u, per tap, for point sampling and for every bilinear tap,
-- across the seams at 0, 1, 2 and below 0. Also: the target's size and sampler flags per combination, the painter's runs (x copies, the alpha-0 pass,
-- the budget), the clear by drawing over the whole target, the first-use line's new tail, the "mirror check" self-check line, gsa1_texcheck's mirrored
-- samples, T.DropArchive with the new keys, and every non-mirrored target as before (name, size, flags, one rectangle per run).
-- The textures are generated patterns (no game data). What only the game shows: Source's own sampler on these targets, on screen.
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local R = host_load(host_read(tests .. "/lua_mock_rt.lua"), "lua_mock_rt.lua")()(M)
local check, info = M.check, M.info
print("G-SA1 feat_mirror_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")

GSA1 = nil
M.load("gsa1/sh_config.lua")
M.load("gsa1/cl_log.lua")
M.load("gsa1/cl_hitch.lua")
M.load("gsa1/cl_module.lua")
M.load("gsa1/cl_textures.lua")
local G = M.module({})
local T = GSA1.Tex
local band = bit.band

-- synthetic textures, run-length encoded like the module (u16 x, y, length, u8 r, g, b, a; (0, 0, 0, 0) runs left out)
local function make(name, w, h, px)
    local img, runs, n = {}, {}, 0
    for y = 0, h - 1 do
        local x = 0
        while x < w do
            local r, g, b, a = px(x, y)
            local len = 1
            while x + len < w do
                local r2, g2, b2, a2 = px(x + len, y)
                if r2 ~= r or g2 ~= g or b2 ~= b or a2 ~= a then break end
                len = len + 1
            end
            if r + g + b + a > 0 then
                runs[#runs + 1] = string.char(x % 256, math.floor(x / 256), y % 256, math.floor(y / 256), len % 256, math.floor(len / 256), r, g, b, a)
                n = n + 1
            end
            for k = 0, len - 1 do img[y * w + x + k + 1] = { r, g, b, a } end
            x = x + len
        end
    end
    return { w = w, h = h, fmt = 0, dfmt = 0, alpha = 0, name = name, runs = table.concat(runs), nruns = n, canary = false, img = img }
end
-- every texel distinct (a mirror error shows), a run of 4 equal texels (row 2, x 2..5), an alpha-0 texel with RGB (7, 0), a fully transparent one
-- (0, 3: left out of the runs, the clear's), a half-transparent one (3, 1)
local ASYM = make("asym", 8, 4, function(x, y)
    if x == 0 and y == 3 then return 0, 0, 0, 0 end
    if x == 7 and y == 0 then return 90, 60, 30, 0 end
    if y == 2 and x >= 2 and x <= 5 then return 33, 66, 99, 255 end
    return 10 + x * 29, 5 + y * 61, 100 + ((x * 7 + y * 13) % 97), (x == 3 and y == 1) and 128 or 255
end)
local SHADOWISH = make("shadowish", 4, 4, function(x, y) return 0, 0, 0, (x + y) * 30 end)
local EMPTY = { w = 4, h = 4, fmt = 0, dfmt = 0, alpha = 0, name = "empty", runs = "", nruns = 0, canary = false, img = {} }
for i = 1, 16 do EMPTY.img[i] = { 0, 0, 0, 0 } end
local TEX = { ["1_0"] = ASYM, ["1_1"] = SHADOWISH, ["1_2"] = EMPTY, ["65_2"] = ASYM }
function G.Texture(kind, index, archive)
    local t = TEX[archive .. "_" .. index]
    if not t then return nil, "no such texture" end
    return t
end
function G.TexturePixel(kind, archive, index, x, y)
    local t = TEX[archive .. "_" .. index]
    local p = t and t.img[y * t.w + x + 1]
    if not p then return nil end
    return p[1], p[2], p[3], p[4]
end
function G.TextureArchives(kind)
    return { { name = "SONIC", count = 1 }, { name = "MECHA", count = 3 } }
end
G.SUPER = G.SUPER or {}
G.SUPER.ARCHIVE_SKIN_FIRST, G.SUPER.ARCHIVE_SKIN_LAST = G.SUPER.ARCHIVE_SKIN_FIRST or 64, G.SUPER.ARCHIVE_SKIN_LAST or 79
GSA1.LoadModule()
-- the addon's log and messages, kept
local LOG, MSG = {}, {}
local log0, msg0 = GSA1.Log, GSA1.Msg
GSA1.Log = function(cat, fmt, ...)
    LOG[#LOG + 1] = cat .. " " .. string.format(fmt, ...)
    if log0 then return log0(cat, fmt, ...) end
end
GSA1.Msg = function(fmt, ...)
    MSG[#MSG + 1] = string.format(fmt, ...)
end
local function last_line(list, needle)
    for i = #list, 1, -1 do
        if string.find(list[i], needle, 1, true) then return list[i] end
    end
    return nil
end

local function paint_all()
    for _ = 1, 4000 do
        if #T.queue == 0 then break end
        T.PaintFrame()
    end
end

-- 0. the probe (the first PostRender, the painter's own path), as texture_alpha_test does
T.probe = nil
M.run_hook("PostRender")
check(T.a0mode == "exact" and T.clearMode == "clear", "the alpha probe on the model: alpha-0 texels exact, colour-only clears (%s, %s)", tostring(T.a0mode), tostring(T.clearMode))
check(T.WRAP_FLIP_U == 0x20 and T.WRAP_FLIP_V == 0x40, "T.WRAP_FLIP_U 0x20 and T.WRAP_FLIP_V 0x40 (session.hpp's)")

-- the D3D9 sampler on one axis: "wrap" (repeat), "clamp" (clamp to edge), "mirror" (mirrored repeat, D3DTADDRESS_MIRROR / GL_MIRRORED_REPEAT)
local function addr(i, n, mode)
    if mode == "clamp" then return math.min(math.max(i, 0), n - 1) end
    if mode == "wrap" then return i % n end
    local p = 2 * n
    local m = i % p
    return m >= n and (p - 1 - m) or m
end
local function point(get, w, h, u, v, mu, mv)
    return get(addr(math.floor(u * w), w, mu), addr(math.floor(v * h), h, mv))
end
local function bilinear(get, w, h, u, v, mu, mv)
    local fx, fy = u * w - 0.5, v * h - 0.5
    local x0, y0 = math.floor(fx), math.floor(fy)
    local ax, ay = fx - x0, fy - y0
    local xa, xb, ya, yb = addr(x0, w, mu), addr(x0 + 1, w, mu), addr(y0, h, mv), addr(y0 + 1, h, mv)
    local out = {}
    local t00, t10, t01, t11 = { get(xa, ya) }, { get(xb, ya) }, { get(xa, yb) }, { get(xb, yb) }
    for c = 1, 4 do
        out[c] = (t00[c] * (1 - ax) + t10[c] * ax) * (1 - ay) + (t01[c] * (1 - ax) + t11[c] * ax) * ay
    end
    return out[1], out[2], out[3], out[4]
end
local function tex_get(tex)
    return function(x, y)
        local p = tex.img[y * tex.w + x + 1]
        return p[1], p[2], p[3], p[4]
    end
end
local function rt_get(rt)
    return function(x, y) return rt:Get(x, y) end
end

-- 1. each combination: the target's size and flags, every texel, the sampling equivalence
local TF_POINT, TF_CLAMPS, TF_CLAMPT, TF_NOMIP, TF_NOLOD = 0x1, 0x4, 0x8, 0x100, 0x200
local CASES = {
    { wrap = 0x20, what = "FLIP_U", fu = true, fv = false, mu = "mirror", mv = "wrap", du = "wrap", dv = "wrap", flags = TF_NOMIP + TF_NOLOD },
    { wrap = 0x22, what = "FLIP_U + CLAMP_V (the chest: 34)", fu = true, fv = false, mu = "mirror", mv = "clamp", du = "wrap", dv = "clamp", flags = TF_NOMIP + TF_NOLOD + TF_CLAMPT },
    { wrap = 0x40, what = "FLIP_V", fu = false, fv = true, mu = "wrap", mv = "mirror", du = "wrap", dv = "wrap", flags = TF_NOMIP + TF_NOLOD },
    { wrap = 0x41, what = "FLIP_V + CLAMP_U (65)", fu = false, fv = true, mu = "clamp", mv = "mirror", du = "clamp", dv = "wrap", flags = TF_NOMIP + TF_NOLOD + TF_CLAMPS },
    { wrap = 0x60, what = "FLIP_U + FLIP_V (96)", fu = true, fv = true, mu = "mirror", mv = "mirror", du = "wrap", dv = "wrap", flags = TF_NOMIP + TF_NOLOD },
    { wrap = 0x24, what = "FLIP_U, point sampled (36)", fu = true, fv = false, mu = "mirror", mv = "wrap", du = "wrap", dv = "wrap", flags = TF_NOMIP + TF_NOLOD + TF_POINT, point = true },
    { wrap = 0x21, what = "FLIP_U + CLAMP_U (defensive: the module never sends it; clamp wins)", fu = false, fv = false, mu = "clamp", mv = "wrap", du = "clamp", dv = "wrap", flags = TF_NOMIP + TF_NOLOD + TF_CLAMPS },
    { wrap = 0x02, what = "CLAMP_V (before the fix's every target: unchanged)", fu = false, fv = false, mu = "wrap", mv = "clamp", du = "wrap", dv = "clamp", flags = TF_NOMIP + TF_NOLOD + TF_CLAMPT },
}
local W, H = ASYM.w, ASYM.h
for _, C in ipairs(CASES) do
    local rects0 = M.calls.DrawRect or 0
    local e = T.Get(0, 1, 0, C.wrap, true)
    paint_all()
    local rects = (M.calls.DrawRect or 0) - rects0
    local tw, th = W * (C.fu and 2 or 1), H * (C.fv and 2 or 1)
    local copies = (C.fu and 2 or 1) * (C.fv and 2 or 1)
    local name = "gsa1_" .. T.format.name .. "_0_1_0_" .. C.wrap
    check(e and e.done and e.rt.name == name and e.rt.w == tw and e.rt.h == th and e.rt.flags == C.flags and e.copies == copies and e.tw == tw and e.th == th,
        "%s: render target %s, %dx%d (the texture %dx%d), sampler flags %X (want %X), %d cop%s", C.what, tostring(e and e.rt.name), e and e.rt.w or -1, e and e.rt.h or -1,
        W, H, e and e.rt.flags or -1, C.flags, copies, copies == 1 and "y" or "ies")
    -- (rectangles: the runs once per copy; vgui draws nothing for the alpha-0 run, the second pass draws it with alpha 255)
    check(rects == ASYM.nruns * copies, "%s: %d rectangles painted = %d runs x %d", C.what, rects, ASYM.nruns, copies)
    -- every texel of the target: the texture's, mirrored in the mirrored copies
    local wrong, first = 0, nil
    for y = 0, th - 1 do
        for x = 0, tw - 1 do
            local ox = x >= W and (2 * W - 1 - x) or x
            local oy = y >= H and (2 * H - 1 - y) or y
            local want = ASYM.img[oy * W + ox + 1]
            local r, g, b, a = e.rt:Get(x, y)
            if not (r == want[1] and g == want[2] and b == want[3] and a == want[4]) then
                wrong = wrong + 1
                first = first or string.format("(%d, %d): %d %d %d %d, want %d %d %d %d", x, y, r, g, b, a, want[1], want[2], want[3], want[4])
            end
        end
    end
    check(wrong == 0, "%s: all %d texels are the texture's%s (alpha-0 texels with their RGB, the transparent one cleared)%s", C.what, tw * th,
        copies > 1 and ", mirrored in the mirrored copies" or "", first and (": " .. wrong .. " wrong, e.g. " .. first) or "")
    -- the claim: D sampled with the target's own address modes at the module's UVs (u x 0.5 on a mirrored axis) = T sampled with the game's at u
    local su, sv = C.fu and 0.5 or 1, C.fv and 0.5 or 1
    local n, bad, worst, bad1 = 0, 0, 0, nil
    local Tget, Dget = tex_get(ASYM), rt_get(e.rt)
    local us, vs = {}, {}
    for k = -2 * 4 * W, 4 * 4 * W do us[#us + 1] = k / (4 * W) us[#us + 1] = k / (4 * W) + 1 / (16 * W) end   -- texel centres, edges, quarters, from -2 to 4
    for k = -2 * 4 * H, 4 * 4 * H do vs[#vs + 1] = k / (4 * H) vs[#vs + 1] = k / (4 * H) + 3 / (16 * H) end
    for _, u in ipairs(us) do
        for _, v in ipairs(vs) do
            for pass = 1, C.point and 1 or 2 do
                local f = pass == 1 and point or bilinear
                local t1, t2, t3, t4 = f(Tget, W, H, u, v, C.mu, C.mv)
                local d1, d2, d3, d4 = f(Dget, tw, th, u * su, v * sv, C.du, C.dv)
                n = n + 1
                local d = math.max(math.abs(t1 - d1), math.abs(t2 - d2), math.abs(t3 - d3), math.abs(t4 - d4))
                if d > 0 then
                    bad = bad + 1
                    worst = math.max(worst, d)
                    bad1 = bad1 or string.format("%s at u %.4f v %.4f", pass == 1 and "point" or "bilinear", u, v)
                end
            end
        end
    end
    check(n > 10000 and bad == 0, "%s: %d samples (%s, u -2 .. 4, v -2 .. 4, the seams included): the target at the module's UVs = the texture with the game's address "
        .. "modes (%s U, %s V), exactly (%d differ, worst %s%s)", C.what, n, C.point and "point" or "point and bilinear", C.mu, C.mv, bad, tostring(worst),
        bad1 and (", e.g. " .. bad1) or "")
end

-- 2. a mirrored mask (the shadow's WRAP_MASK path: RGB = the alpha) and an empty texture (clear_only)
do
    local e = T.Get(0, 1, 1, bit.bor(8, 0x20), true)
    paint_all()
    local wrong = 0
    for y = 0, 3 do
        for x = 0, 7 do
            local ox = x >= 4 and (7 - x) or x
            local a = SHADOWISH.img[y * 4 + ox + 1][4]
            local r, g, b, al = e.rt:Get(x, y)
            local want = a > 0 and { a, a, a, 255 } or { 0, 0, 0, 0 }
            if not (r == want[1] and g == want[2] and b == want[3] and al == want[4]) then wrong = wrong + 1 end
        end
    end
    check(e.mask and e.rt.w == 8 and wrong == 0, "a mirrored mask target (wrap 40): 8x4, RGB = the texel's alpha in both copies (%d wrong)", wrong)
    T.clearMode = "draw"
    R.colour_clear_works = false
    local z = T.Get(0, 1, 2, 0x60, true)
    z.rt:Fill(9, 9, 9, 255)
    paint_all()
    local left = 0
    for y = 0, z.rt.h - 1 do
        for x = 0, z.rt.w - 1 do
            local r, g, b, a = z.rt:Get(x, y)
            if r + g + b + a ~= 0 then left = left + 1 end
        end
    end
    check(z.done and z.rt.w == 8 and z.rt.h == 8 and left == 0, "an empty texture mirrored on both axes, cleared by drawing (the probe's fallback): all 8x8 texels cleared (%d left)", left)
    local e2 = T.entries["0_1_0_96"]
    e2.rt:Fill(9, 9, 9, 255)
    T.RepaintAll("test")
    paint_all()
    local r, g, b, a = e2.rt:Get(0, 3)
    local r2, g2, b2, a2 = e2.rt:Get(15, 3)
    local r3, g3, b3, a3 = e2.rt:Get(15, 4)
    check(r + g + b + a == 0 and r2 + g2 + b2 + a2 == 0 and r3 + g3 + b3 + a3 == 0, "cleared by drawing, mirrored on both: the transparent texel and its mirror images cleared (%d %d %d)",
        r + g + b + a, r2 + g2 + b2 + a2, r3 + g3 + b3 + a3)
    T.clearMode = "clear"
    R.colour_clear_works = true
end

-- 3. the budget counts rectangles
do
    local bud = GSA1.cv.paint_budget
    local old = bud:GetInt()
    RunConsoleCommand("gsa1_texture_runs_per_frame", "8")
    local e = T.Get(0, 65, 2, 0x60, true)
    local frames = 0
    for _ = 1, 400 do
        if #T.queue == 0 then break end
        T.PaintFrame()
        frames = frames + 1
    end
    RunConsoleCommand("gsa1_texture_runs_per_frame", tostring(old))
    local want = math.ceil(ASYM.nruns / 2)
    check(bud:GetInt() == old and e.done and frames == want, "a 4-copy target at 8 rectangles a frame: 2 runs (8 rectangles) a frame, %d frames for %d runs (%d)", frames, ASYM.nruns, want)
end

-- 4. the first-use line, the self-check line
do
    LOG = {}
    local e = T.Get(0, 65, 2, 0x22, true, "first use")
    local l = last_line(LOG, "render target gsa1_" .. T.format.name .. "_0_65_2_34 ")
    check(l and string.find(l, "(asym, 8x4, address mode 34) made at its first use in", 1, true) and string.sub(l, -#"; mirrored along U: 16x4") == "; mirrored along U: 16x4",
        "the first-use line: \"%s\"", tostring(l))
    local p = T.Get(0, 65, 2, 0x02, true, "first use")
    local lp = last_line(LOG, "render target gsa1_" .. T.format.name .. "_0_65_2_2 ")
    check(lp and not string.find(lp, "mirrored", 1, true) and string.sub(lp, -#" runs to paint") == " runs to paint", "a plain target's first-use line as before: \"%s\"", tostring(lp))
    local f = T.Get(0, 65, 2, 0x64, true, "first use")
    local lf = last_line(LOG, "render target gsa1_" .. T.format.name .. "_0_65_2_100 ")
    check(lf and string.sub(lf, -#"; mirrored along U and V: 16x8") == "; mirrored along U and V: 16x8", "mirrored on both, point sampled (100): \"%s\"", tostring(lf))
    paint_all()
    -- (the session's first mirrored target got the check: the hook runs once the painting is idle)
    T.mirrorChecked, T.mirrorPending = nil, e
    M.run_hook("PostRender")
    local mc = last_line(LOG, "mirror check: ")
    check(mc == "texture mirror check: render target gsa1_" .. T.format.name .. "_0_65_2_34 (asym, mirrored along U, 16x4): 8 of 8 texels read back equal in their "
        .. "mirror image (within 2 of 255; the colours themselves: the skin textures line)" and T.mirrorChecked and T.mirrorPending == nil, "THE SELF-CHECK LINE: \"%s\"", tostring(mc))
    LOG = {}
    M.run_hook("PostRender")
    check(last_line(LOG, "mirror check: ") == nil, "once a session: no second line")
    local mc2 = T.MirrorCheck(f)
    check(mc2 and string.find(mc2, "_0_65_2_100 (asym, mirrored along U and V, 16x8): 8 of 8 texels read back equal in their mirror images (within 2 of 255", 1, true),
        "mirrored on both: \"%s\"", tostring(mc2))
    -- land-b1b (the mirror verifier's MEDIUM): the check judges ONLY the mirror. Both copies read back darker than the module's colours by Garry's Mod's gamma
    -- curve (255 * sRGB((v / 255) ^ 2.2), the owner's log: 90 85 8 read 90 84 2): still 8 of 8, no "first wrong", and never the module's colours in the line
    local function curve(v)
        local x = (v / 255) ^ 2.2
        x = x <= 0.0031308 and x * 12.92 or 1.055 * x ^ (1 / 2.4) - 0.055
        return math.floor(255 * x + 0.5)
    end
    local moved, keep = 0, {}
    for i = 1, 16 * 4 do
        local r0, g0, b0 = e.rt.r[i], e.rt.g[i], e.rt.b[i]
        keep[i] = { r0, g0, b0 }
        e.rt.r[i], e.rt.g[i], e.rt.b[i] = curve(r0), curve(g0), curve(b0)
        if math.max(math.abs(curve(r0) - r0), math.abs(curve(g0) - g0), math.abs(curve(b0) - b0)) > 2 then moved = moved + 1 end
    end
    local gam = T.MirrorCheck(e)
    check(moved > 0 and gam and string.find(gam, ": 8 of 8 texels read back equal in their mirror image (within 2 of 255", 1, true) and not string.find(gam, "first wrong", 1, true),
        "both copies moved by the gamma curve (%d texels by more than 2): the mirror check passes, it judges the mirror only: \"%s\"", moved, tostring(gam))
    for i = 1, 16 * 4 do e.rt.r[i], e.rt.g[i], e.rt.b[i] = keep[i][1], keep[i][2], keep[i][3] end
    -- a wrong mirror image: the check says where
    for y = 0, 3 do for x = 8, 15 do e.rt.r[y * 16 + x + 1] = 1 end end
    local bad = T.MirrorCheck(e)
    check(bad and string.find(bad, ": 0 of 8 texels read back", 1, true) and string.find(bad, "; first wrong at ", 1, true) and string.find(bad, "(its mirror image at ", 1, true),
        "a target whose mirror image is wrong: \"%s\"", tostring(bad))
    -- 5. gsa1_texcheck: the mirror images too
    T.RepaintAll("test")
    paint_all()
    MSG = {}
    RunConsoleCommand("gsa1_texcheck")
    M.run_hook("PostRender")
    local tc, tm = last_line(MSG, "texture check: "), last_line(MSG, "texture check, mirrored: ")
    local nm = 0
    for _, x in pairs(T.entries) do if x and x.done and not x.mask and (x.fu or x.fv) then nm = nm + 1 end end
    check(tc and string.find(tc, " samples, 0 differ by more than 2 (worst 0)", 1, true) and tm and string.find(tm, string.format("%d mirrored render targets, ", nm), 1, true)
        and string.find(tm, " differ by more than 2 (worst 0)", 1, true) and string.find(tm, ", 0 differ", 1, true), "gsa1_texcheck: \"%s\"; \"%s\"", tostring(tc), tostring(tm))
    for y = 0, 3 do for x = 8, 15 do e.rt.g[y * 16 + x + 1] = 3 end end
    MSG = {}
    RunConsoleCommand("gsa1_texcheck")
    M.run_hook("PostRender")
    tm = last_line(MSG, "texture check, mirrored: ")
    check(tm and not string.find(tm, ", 0 differ", 1, true) and last_line(MSG, "its mirror image at "), "gsa1_texcheck finds a wrong mirror image: \"%s\"", tostring(tm))
    -- land-b1b: its mirrored line judges each mirror image against the texel's own read-back: both copies darker by the same amount, 0 differ there (the main
    -- line, against the module, says what it says)
    T.RepaintAll("test")
    paint_all()
    for i = 1, 16 * 4 do e.rt.g[i] = math.max(0, e.rt.g[i] - 5) end
    MSG = {}
    RunConsoleCommand("gsa1_texcheck")
    M.run_hook("PostRender")
    tm = last_line(MSG, "texture check, mirrored: ")
    tc = last_line(MSG, "texture check: ")
    check(tm and string.find(tm, ", 0 differ by more than 2 (worst 0)", 1, true) and tc and not string.find(tc, ", 0 differ", 1, true),
        "gsa1_texcheck, both copies 5 darker: the mirrored line 0 differ (\"%s\"), the main line against the module not (\"%s\")", tostring(tm), tostring(tc))
    T.RepaintAll("test")
    paint_all()
end

-- 4b. land-b1b, the mirror verifier's LOWs: the first-use tail while the pre-warm runs, a mirrored target made ahead of its first use, the paint line's runs
do
    LOG = {}
    local wr, wt = GSA1.WarmRunning, GSA1.WarmTarget
    local warmed = 0
    GSA1.WarmRunning, GSA1.WarmTarget = function() return true end, function() warmed = warmed + 1 end
    T.Get(0, 65, 2, 0x24, true, "first use")
    T.Get(0, 65, 2, 0x06, true, "first use")
    GSA1.WarmRunning, GSA1.WarmTarget = wr, wt
    local lw = last_line(LOG, "render target gsa1_" .. T.format.name .. "_0_65_2_36 ")
    check(warmed == 2 and lw and string.find(lw, "(asym, 8x4, address mode 36) made at its first use while the pre-warm runs (its time counted with the pre-warm); ", 1, true)
        and string.sub(lw, -#"; mirrored along U: 16x4") == "; mirrored along U: 16x4", "while the pre-warm runs, a mirrored target's line is written too: \"%s\"", tostring(lw))
    check(last_line(LOG, "_0_65_2_6 ") == nil, "a plain target while the pre-warm runs: no line, as before (counted with the pre-warm)")
    T.Get(0, 65, 2, 0x44, true)
    local la = last_line(LOG, "render target gsa1_" .. T.format.name .. "_0_65_2_68 ")
    check(la and string.find(la, "(asym, 8x4, address mode 68) made ahead of its first use; ", 1, true) and string.sub(la, -#"; mirrored along V: 8x8") == "; mirrored along V: 8x8",
        "a mirrored target made ahead of its first use: \"%s\"", tostring(la))
    paint_all()
    local pl = last_line(LOG, "paint ")
    local want = string.format("paint 3 textures (%d runs, drawn as %d rectangles with the mirror images) painted in ", 3 * ASYM.nruns, 2 * 2 * ASYM.nruns + ASYM.nruns)
    check(pl and string.sub(pl, 1, #want) == want, "the paint line counts the module's runs, and the rectangles only with mirror images: \"%s\" (want \"%s...\")", tostring(pl), want)
    LOG = {}
    T.Get(0, 65, 2, 0x07, true)
    paint_all()
    pl = last_line(LOG, "paint ")
    want = string.format("paint 1 textures (%d runs) painted in ", ASYM.nruns)
    check(pl and string.sub(pl, 1, #want) == want, "a plain target only: the paint line as before: \"%s\"", tostring(pl))
end

-- 6. T.DropArchive (a file skin's archive) with the new keys: forgotten, re-made with the generation suffix and the picture's size
do
    local before = T.entries["0_65_2_34"]
    local left = T.DropArchive(65, 7, "someone", "a skin")
    local e = T.Get(0, 65, 2, 0x22, true)
    check(before and left >= 3 and T.entries["0_65_2_96"] == nil and e and e.rt.name == "gsa1_" .. T.format.name .. "_0_65_2_34_g7_8x4" and e.rt.w == 16 and e.rt.h == 4,
        "T.DropArchive(65): %d targets forgotten (the mirrored keys among them), re-made as %s %dx%d (the suffix names the picture's size)", left, tostring(e and e.rt.name),
        e and e.rt.w or -1, e and e.rt.h or -1)
    T.DropArchive(65, nil)
end

-- 6b. land-b1b (the mirror verifier's LOW): a pending mirror check whose target is dropped and made again checks the remade one; one dropped for good hands
-- the check to another mirrored target
do
    T.mirrorChecked, T.mirrorPending = nil, nil
    local a = T.Get(0, 65, 2, 0x22, true)
    T.DropArchive(65, 9, "someone", "a skin")
    local b = T.Get(0, 65, 2, 0x22, true)
    check(a and b and b ~= a and T.mirrorPending == b, "dropped and made again before the check ran: the remade target is the one to check")
    paint_all()
    LOG = {}
    M.run_hook("PostRender")
    local l = last_line(LOG, "mirror check: ")
    check(l and string.find(l, "_0_65_2_34_g9_8x4 (asym, mirrored along U, 16x4): 8 of 8 texels read back equal", 1, true) and T.mirrorChecked,
        "its line: \"%s\"", tostring(l))
    T.mirrorChecked, T.mirrorPending = nil, nil
    local c = T.Get(0, 65, 2, 0x20, true)
    T.DropArchive(65, 10, "someone", "a skin")
    paint_all()
    LOG = {}
    M.run_hook("PostRender")
    local nxt = T.mirrorPending
    M.run_hook("PostRender")
    l = last_line(LOG, "mirror check: ")
    check(c and nxt and nxt ~= c and (nxt.fu or nxt.fv) and nxt.archive ~= 65 and l and string.find(l, nxt.rt.name, 1, true) and T.mirrorChecked,
        "dropped for good: another mirrored target takes the check (%s): \"%s\"", tostring(nxt and nxt.key), tostring(l))
    T.DropArchive(65, nil)
end

check(#M.reported == 0, "no Lua error%s", #M.reported > 0 and (": " .. M.reported[1]) or "")
print(string.format("\n%d checks, %d failed", M.checks, M.fails))
return M.fails == 0
