-- feat_photomenu_real.lua: run by feat_photomenu_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open through tests/luajit_base.hpp, lua_shared.dll
-- read only); never by lua_host with tests/lua_mock.lua. 1.0.0-beta2, lane b2-menu (sadc docs/research/gsa1_100_photo.md 4.12, 10 MN5; gsa1_100_b2.md 4.2 b2-menu, 8.2 item 7).
-- ADVANCE ONE FRAME ON REAL WORLDS: the plan of each press is the addon's own (feat/sh_photomenu.lua's PM.StepPlan, loaded from addon/lua as it ships); the calls are the ones feat/cl_photomenu.lua makes
-- for it (gsa1.SetSilent around the step; one gsa1.Tick of 1/30 s with a still pad: photo mode's P.StepOnce through cl_character.lua's tick; gsa1.Render(id, alpha): PM.RenderAt). Three scenes: plain Sonic,
-- Mecha Sonic (the addon's feat/sh_skins.lua entry) and a custom skin made by this script from numbers (tests/feat_skinsmooth_real.lua's builders: no byte of a game or a mod). Each has
--   A  the stepped world: 40 ordinary pairs, then the freeze, then three presses of Advance one frame at 60 (the game's last picture; one pair and the picture halfway; the game's picture);
--   B  its twin on the ORDINARY 60 Hz path from the same freeze: three ticks of 1/60 s, each drawn with the clock's own alpha (gsa1.Render(id, -1)), as a running game draws;
--   N  the teeth: a twin whose pair never runs.
-- Checked: the plan's sequence; A's RAM after the presses = B's after its one pair, word for word (host_ram_diff over the 16 MB), N's differs; A's picture at 0.5 = B's in-between picture of the
-- same two pairs (gsa1.EmitBatch's whole vertex stream: the plain lerp beta 1b2 makes, also for Mecha and a file skin), between the pictures at 0 and 1; A's at 1 = B's at 1; the silent switch's answers.
-- THE NEGATIVE CONTROLS: beta 1b2's DLL (--module) has no gsa1.SetSilent and no RAM this process can read: it fails. HOST.skip_pair (--skip-pair): the press's tick left out, the RAM and the picture
-- checks fail. Globals from the test: HOST = { gdi, bsp, root, tests, addon_lua, skip_pair, other_module }, host_write, host_read, host_load, host_sleep, host_ram_hash, host_ram_diff, Vector.
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
local sformat, floor, sqrt, abs = string.format, math.floor, math.sqrt, math.abs

check(type(gsa1) == "table" and type(gsa1.Tick) == "function" and type(gsa1.Render) == "function" and type(gsa1.EmitBatch) == "function", "gsa1 in Garry's Mod's LuaJIT %s: the module %s's own functions (libsa1 %s)",
    tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION), tostring(gsa1 and gsa1.LIBSA1_VERSION))
local FT = gsa1.FEATURES or {}
local HAVE_SILENT = type(gsa1.SetSilent) == "function"
check(HAVE_SILENT and (tonumber(FT.cast) or 0) >= 1, "the module's feature \"cast\" %s with gsa1.SetSilent (the per-character silent switch Advance one frame steps with)", tostring(FT.cast))
check(not HOST.other_module, "the module under test is the one this test is linked with (its worlds' RAM can be read)%s", HOST.other_module and ": another DLL (the negative control)" or "")
if (HOST.gdi or "") == "" then
    check(false, "no disc (--gdi / SA1_TEST_GDI): nothing can be measured")
    return checks, fails
end
gsa1.Init()
local st, smsg = "loading", ""
for _ = 1, 120000 do
    st, smsg = gsa1.InitPoll()
    if st ~= "loading" then break end
    host_sleep(1)
end
if not check(st == "ready", "the disc through gsa1.Init / InitPoll: %s %s", tostring(st), tostring(smsg)) then return checks, fails end
if gsa1.PollLog then gsa1.PollLog() end

-- ---- the world: gm_construct, at its info_player_start ----------------------------------------------------------------------------------------------------------------------------------------------------------
local map = host_read(HOST.bsp or "")
local SPAWN
if map then
    local function le32(s, o) local a, b, c, d = string.byte(s, o + 1, o + 4) return a + 256 * b + 65536 * c + 16777216 * d end
    local ents = string.sub(map, le32(map, 8) + 1, le32(map, 8) + le32(map, 12))
    for blk in string.gmatch(ents, "%b{}") do
        if string.find(blk, '"classname"%s*"info_player_start"') then
            local x, y, z = string.match(blk, '"origin"%s*"([%-%d%.]+) ([%-%d%.]+) ([%-%d%.]+)"')
            if x then SPAWN = { tonumber(x), tonumber(y), tonumber(z) } break end
        end
    end
end
local wok, wmsg = map and gsa1.WorldLoadData(map, "gm_construct")
map = nil
if not check(wok == true and SPAWN ~= nil, "a world: gsa1.WorldLoadData(gm_construct) %s %s; info_player_start %s", tostring(wok), tostring(wmsg or ""), SPAWN and table.concat(SPAWN, " ") or "none") then
    return checks, fails
end
local AT = Vector(SPAWN[1], SPAWN[2], SPAWN[3] + 16)
local EYE, EYE_F, EYE_U = Vector(SPAWN[1] + 220, SPAWN[2] + 30, SPAWN[3] + 60), Vector(0, 1, 0), Vector(0, 0, 1)

-- ---- the addon's own model of the menu (feat/sh_photomenu.lua, as it ships) and its skins' registry (feat/sh_skins.lua) -------------------------------------------------------------------------------------
GSA1 = { ConVar = function() return nil end, CHARACTERS = { { kind = 0, name = "sonic", title = "Sonic" } } }
local function load_addon(rel)
    local src = host_read(HOST.addon_lua .. "/" .. rel)
    local fn, err = src and host_load(src, rel)
    if not fn then return false, err or "missing" end
    return pcall(fn)
end
local okm, errm = load_addon("gsa1/feat/sh_photomenu.lua")
local PM = GSA1.PhotoMenu
if not check(okm and PM and PM.StepPlan and PM.StepDone, "the addon's feat/sh_photomenu.lua loads: PM.StepPlan, PM.StepDone (%s)", tostring(errm)) then return checks, fails end
local oks, errs = load_addon("gsa1/feat/sh_skins.lua")
local K = GSA1.Skins
local MECHA = K and K.SKINS and K.SKINS.mechasonic
check(oks and MECHA ~= nil, "the addon's feat/sh_skins.lua: Mecha Sonic's entry (%s)", tostring(errs))

-- ---- a custom skin made from numbers (tests/feat_skinsmooth_real.lua's builders: this project's own code) --------------------------------------------------------------------------------------------------------
local schar, concat = string.char, table.concat
local function u16(v) v = v % 65536 return schar(v % 256, floor(v / 256)) end
local function u32(v) v = v % 4294967296 return schar(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216) % 256) end
local function i16(v) if v < 0 then v = v + 65536 end return u16(v) end
local function f32(x)
    if x == 0 then return "\0\0\0\0" end
    local sign = 0
    if x < 0 then sign, x = 1, -x end
    local m, e = math.frexp(x)
    local exp = e + 126
    local mant = floor((m * 2 - 1) * 8388608 + 0.5)
    if mant >= 8388608 then mant, exp = 0, exp + 1 end
    if exp <= 0 then exp, mant = 0, floor(x / 2 ^ -149 + 0.5) end
    return u32(sign * 2147483648 + exp * 8388608 + mant)
end
local function buf()
    local b = { parts = {}, n = 0 }
    function b.take(s) local o = b.n b.parts[#b.parts + 1] = s b.n = b.n + #s return o end
    function b.align(a) local r = b.n % a if r ~= 0 then b.take(string.rep("\0", a - r)) end end
    return b
end
local USE_TEXTURE = 0x00200000
local function sa1mdl(fig)
    local b = buf()
    b.take(string.rep("\0", 16))
    local moff = {}
    for k, md in ipairs(fig.models) do
        b.align(4)
        local np = #md.pts / 3
        local pv = {}
        for j = 1, #md.pts do pv[j] = f32(md.pts[j]) end
        local pts = b.take(concat(pv))
        local nv = {}
        for j = 0, np - 1 do
            local x, y, z = md.pts[3 * j + 1], md.pts[3 * j + 2], md.pts[3 * j + 3]
            local l = sqrt(x * x + y * y + z * z)
            if l < 1e-9 then x, y, z, l = 0, 1, 0, 1 end
            nv[#nv + 1] = f32(x / l) .. f32(y / l) .. f32(z / l)
        end
        local nrm = b.take(concat(nv))
        b.align(4)
        local iv = {}
        for j = 1, #md.tris do iv[j] = u16(md.tris[j]) end
        local poly = b.take(concat(iv))
        b.align(4)
        local uv = {}
        for j = 1, #md.tris do uv[j] = i16((j * 37) % 255) .. i16((j * 91) % 255) end
        local uvs = b.take(concat(uv))
        b.align(4)
        local msa = b.take(u16(0) .. u16(#md.tris / 3) .. u32(poly) .. u32(0) .. u32(0) .. u32(0) .. u32(uvs))
        local mats = b.take(u32(0xFFFFFFFF) .. u32(0) .. f32(10) .. u32(md.tex) .. u32(USE_TEXTURE))
        moff[k] = b.take(u32(pts) .. u32(nrm) .. u32(np) .. u32(msa) .. u32(mats) .. u16(1) .. u16(1) .. f32(0) .. f32(0) .. f32(0) .. f32(1))
    end
    local n = #fig.nodes
    local child, sib = {}, {}
    for i = 1, n do
        for j = i + 1, n do
            if fig.nodes[j].parent == i - 1 and not child[i] then child[i] = j end
            if fig.nodes[j].parent == fig.nodes[i].parent and not sib[i] then sib[i] = j end
        end
    end
    local noff = {}
    for i = n, 1, -1 do
        local nd = fig.nodes[i]
        b.align(4)
        local p = nd.pos or { 0, 0, 0 }
        noff[i] = b.take(u32(nd.flags or 0) .. u32(nd.model and moff[nd.model] or 0) .. f32(p[1]) .. f32(p[2]) .. f32(p[3]) .. u32(0) .. u32(0) .. u32(0)
            .. f32(1) .. f32(1) .. f32(1) .. u32(child[i] and noff[child[i]] or 0) .. u32(sib[i] and noff[sib[i]] or 0))
    end
    b.align(4)
    local meta = b.n
    b.take(u32(0x00444E45) .. u32(0))
    b.parts[1] = "SA1MDL\0\3" .. u32(noff[1]) .. u32(meta)
    return concat(b.parts)
end
-- Sonic's Dreamcast body's parent list (numbers: the skeleton's structure, as tests/feat_skinmodel_real.lua), the made body's rest places and pieces (this script's numbers)
local SONIC_PARENTS = { -1, 0, 1, 1, 3, 3, 1, 1, 7, 8, 1, 1, 11, 12, 12, 14, 15, 15, 12, 18, 19, 19, 12, 22, 1, 24, 25, 26, 27, 27, 27, 30, 30, 26, 25, 1, 35, 36, 37,
                        38, 38, 38, 41, 41, 37, 36, 1, 46, 47, 48, 49, 49, 49, 52, 48, 47, 1, 56, 57, 58, 59, 59, 59, 62, 58, 57, 1, 66, 67, 67, 1, 70, 71 }
local REST = { [1] = { 0, 3.6, 0 }, [10] = { 0, 4.4, 0 }, [11] = { 0, 5.0, 0 }, [12] = { 0, 5.0, 0 }, [22] = { 0, 5.6, 0 } }
for side, sx in ipairs({ -0.6, 0.6 }) do
    local o = (side - 1) * 10
    REST[46 + o], REST[47 + o], REST[48 + o], REST[49 + o] = { sx, 3.6, 0 }, { sx, 3.5, 0 }, { sx, 1.7, 0 }, { sx, 0.25, 0 }
    REST[55 + o], REST[54 + o], REST[51 + o], REST[52 + o], REST[53 + o] = { sx, 3.5, 0 }, { sx, 1.7, 0 }, { sx, 0.25, 0 }, { sx, 0.25, 0 }, { sx, 0.12, 0.55 }
end
for side, sx in ipairs({ -1, 1 }) do
    local o = (side - 1) * 11
    REST[24 + o], REST[25 + o], REST[26 + o], REST[27 + o] = { 0.9 * sx, 5.0, 0 }, { 1.0 * sx, 5.0, 0 }, { 1.9 * sx, 5.0, 0 }, { 2.7 * sx, 5.0, 0 }
    REST[34 + o], REST[33 + o] = { 1.0 * sx, 5.0, 0 }, { 1.9 * sx, 5.0, 0 }
end
local WREST = {}
for i, par in ipairs(SONIC_PARENTS) do
    local n = i - 1
    WREST[n] = REST[n] or (par >= 0 and WREST[par]) or { 0, 0, 0 }
end
local function box(s)
    return { -s, -s, -s, s, -s, -s, s, s, -s, -s, s, -s, -s, -s, s, s, -s, s, s, s, s, -s, s, s },
           { 0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6, 0, 4, 5, 0, 5, 1, 1, 5, 6, 1, 6, 2, 2, 6, 7, 2, 7, 3, 3, 7, 4, 3, 4, 0 }
end
local PIECES = {}
local function piece(node, tex, pts, tris) PIECES[#PIECES + 1] = { node = node, tex = tex, pts = pts, tris = tris } end
piece(10, 0, box(0.7))
piece(22, 1, box(0.6))
piece(34, 12, box(0.25))
piece(33, 13, box(0.25))
piece(45, 14, box(0.25))
piece(44, 15, box(0.25))
for side = 1, 2 do
    local o, t = (side - 1) * 10, 2 + (side - 1) * 5
    piece(55 + o, t, box(0.35))
    piece(54 + o, t + 1, box(0.33))
    piece(51 + o, t + 2, box(0.3))
    piece(52 + o, t + 3, box(0.25))
    piece(53 + o, t + 4, box(0.18))
end
local function body_fig()
    local fig = { nodes = {}, models = {} }
    local model_of = {}
    for k, P in ipairs(PIECES) do
        fig.models[k] = { pts = P.pts, tris = P.tris, tex = P.tex }
        model_of[P.node] = k
    end
    for i, par in ipairs(SONIC_PARENTS) do
        local n = i - 1
        local w, pw = WREST[n], par >= 0 and WREST[par] or { 0, 0, 0 }
        fig.nodes[i] = { parent = par, model = model_of[n], pos = { w[1] - pw[1], w[2] - pw[2], w[3] - pw[3] } }
    end
    return fig
end
local BODY = sa1mdl(body_fig())
local BALL = sa1mdl({ nodes = { { parent = -1, model = 1 } }, models = { { pts = { 4.25, 0, 0, -4.25, 0, 0, 0, 4.25, 0, 0, -4.25, 0, 0, 0, 4.25, 0, 0, -4.25 },
                                                                           tris = { 0, 2, 4, 2, 1, 4, 1, 3, 4, 3, 0, 4, 2, 0, 5, 1, 2, 5, 3, 1, 5, 0, 3, 5 }, tex = 16 } } })
local SKIN_ID = "file:sonic/photomenutest#00000001"
local function desc(extra)
    local d = { source = "file", id = SKIN_ID, base_kind = 0, upgrade_compat = 3, glow_inflate = 0.30 }
    for k, v in pairs(extra or {}) do d[k] = v end
    return d
end
local S = gsa1.SUPER or {}
local FILE_OK = false
if FT.skin_file and gsa1.SkinPreload then
    local pok, rep = gsa1.SkinPreload(desc({ files = { { name = "models/a_body.sa1mdl", data = BODY }, { name = "models/b_ball.sa1mdl", data = BALL } } }))
    FILE_OK = check(pok == true and type(rep) == "table" and rep.parts == #PIECES, "the made custom skin loaded: gsa1.SkinPreload %s, %s parts (%s)", tostring(pok), tostring(type(rep) == "table" and rep.parts),
        tostring(type(rep) == "table" and (rep.reason or rep.fault) or rep))
else
    check(false, "this module has no feature skin_file: no custom skin can be stepped")
end

-- ---- the pictures: gsa1.Render(id, alpha), Batches, PrepareView from one fixed eye, every batch's EmitBatch into a recorded mesh (Garry's Mod's mesh.* calls) ------------------------------------------------
local CAP = { n = 0 }
local cur = {}
mesh = {
    Begin = function() end, End = function() end,
    Position = function(p) cur.x, cur.y, cur.z = p.x, p.y, p.z end,
    Normal = function(n) cur.nx, cur.ny, cur.nz = n.x, n.y, n.z end,
    TexCoord = function(stage, u, v) cur.u, cur.v = u, v end,
    Color = function(r, g, b, a) cur.r, cur.g, cur.b, cur.a = r, g, b, a end,
    AdvanceVertex = function()
        local n = CAP.n + 1
        CAP.n = n
        CAP[n] = sformat("%.4f %.4f %.4f", cur.x or 0, cur.y or 0, cur.z or 0)
        CAP.sx, CAP.sy, CAP.sz = (CAP.sx or 0) + (cur.x or 0), (CAP.sy or 0) + (cur.y or 0), (CAP.sz or 0) + (cur.z or 0)
    end,
}
local function picture(id, alpha)
    local gen, bgen, x, y, z, yaw, interp, a = gsa1.Render(id, alpha)
    if not gen then return nil, bgen end
    local B = {}
    gsa1.Batches(id, B)
    gsa1.PrepareView(id, EYE, EYE_F, EYE_U)
    CAP.n, CAP.sx, CAP.sy, CAP.sz = 0, 0, 0, 0
    for i = 1, B.count or 0 do
        mesh.Begin(2, (B[i] and B[i].tris) or 0)
        gsa1.EmitBatch(id, i)
        mesh.End()
    end
    local n = CAP.n
    local t = {}
    for i = 1, n do t[i] = CAP[i] end
    return { n = n, s = concat(t, "|"), cx = n > 0 and CAP.sx / n or 0, cy = n > 0 and CAP.sy / n or 0, cz = n > 0 and CAP.sz / n or 0, alpha = a, root = { x, y, z } }
end
local function same(p, q) return p ~= nil and q ~= nil and p.n == q.n and p.n > 0 and p.s == q.s end
-- the largest coordinate difference between two pictures of the same vertex count (diagnostics)
local function maxdiff(p, q)
    if not (p and q and p.n == q.n) then return -1 end
    local m, at = 0, 0
    local i = 0
    local ps, qs = {}, {}
    for v in string.gmatch(p.s, "[^|]+") do ps[#ps + 1] = v end
    for v in string.gmatch(q.s, "[^|]+") do qs[#qs + 1] = v end
    for k = 1, #ps do
        local a1, a2, a3 = string.match(ps[k], "(%S+) (%S+) (%S+)")
        local b1, b2, b3 = string.match(qs[k] or "", "(%S+) (%S+) (%S+)")
        if a1 and b1 then
            local d = math.max(abs(a1 - b1), abs(a2 - b2), abs(a3 - b3))
            if d > m then m, at = d, k end
        end
    end
    return m, at
end
-- where p lies on the way from p0 to p1 (the centroids: 0 = at p0, 1 = at p1)
local function between(p, p0, p1)
    local dx, dy, dz = p1.cx - p0.cx, p1.cy - p0.cy, p1.cz - p0.cz
    local l2 = dx * dx + dy * dy + dz * dz
    if l2 < 1e-8 then return nil, sqrt(l2) end
    return ((p.cx - p0.cx) * dx + (p.cy - p0.cy) * dy + (p.cz - p0.cz) * dz) / l2, sqrt(l2)
end

-- ---- the scenes ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local SCENES = { { "plain Sonic", nil } }
if MECHA and K.ExtrasFor then SCENES[#SCENES + 1] = { "Mecha Sonic", K.ExtrasFor(MECHA, gsa1.SUPER) } end
if FILE_OK then SCENES[#SCENES + 1] = { "a made custom skin", { create_flags = S.CREATE_SKIN, skin = desc({}) } } end
local PAIR = 1 / 30
local function make(extras)
    local id, err = gsa1.Create(0, AT, 0, nil, nil, extras)
    return id, err
end
local function warm(id)
    -- 40 ordinary pairs: stand, then a jog forward (so the in-between picture is not a pair's)
    for p = 1, 40 do gsa1.Tick(id, 0, p > 10 and 0.88 or 0, 0, 0, PAIR) end
end
local silent_counts = nil
for _, SC in ipairs(SCENES) do
    local name, ex = SC[1], SC[2]
    local A, ea = make(ex)
    local B, eb = make(ex)
    local N, en = make(ex)
    if check(A and B and N, "%s: three worlds made (the stepped one, its twin, the one whose pair is skipped) %s %s %s", name, tostring(ea or ""), tostring(eb or ""), tostring(en or "")) then
        warm(A) warm(B) warm(N)
        -- the freeze: every world drawn at its clock's alpha (the frame photo mode froze on)
        local fa = picture(A, -1)
        picture(B, -1)
        picture(N, -1)
        local d0 = host_ram_diff(A, B)
        check(d0 == 0, "%s: before the presses the stepped world and its twin are the same, word for word (%s words differ)", name, tostring(d0))
        -- the three presses, by the addon's own plan
        local M = { shown = fa and fa.alpha or 1, steps = 0, stepped = 0 }
        local plans, ticks = {}, 0
        local p05, p1a, sil0, sil1 = nil, nil, nil, nil
        for press = 1, 3 do
            local plan = PM.StepPlan(M, 60, true)
            plans[#plans + 1] = (plan.run and "run" or "show") .. sformat("%.1f", plan.alpha)
            if plan.run then
                if HAVE_SILENT then sil0 = { gsa1.SetSilent(A, true) } end
                if not HOST.skip_pair then
                    gsa1.Tick(A, 0, 0, 0, 0, PAIR)
                    ticks = ticks + 1
                end
            end
            local pic = picture(A, plan.alpha)
            if press == 2 then p05 = pic end
            if press == 3 then p1a = pic end
            if plan.run and HAVE_SILENT then sil1 = { gsa1.SetSilent(A, false) } end
            PM.StepDone(M, plan)
        end
        check(table.concat(plans, " ") == "show1.0 run0.5 show1.0" and M.steps == 3 and abs((M.stepped or 0) - PAIR) < 1e-9,
            "%s: the addon's plan of three presses after a freeze at alpha %.2f: %s (one pair of game time)", name, fa and fa.alpha or -1, table.concat(plans, " "))
        -- the twin on the ordinary 60 Hz path: three ticks of 1/60 s, each drawn at the clock's own alpha; the third is the in-between picture of the same two pairs
        local b1, b2, b3
        gsa1.Tick(B, 0, 0, 0, 0, PAIR / 2)
        b1 = picture(B, -1)
        gsa1.Tick(B, 0, 0, 0, 0, PAIR / 2)
        b2 = picture(B, -1)
        gsa1.Tick(B, 0, 0, 0, 0, PAIR / 2)
        b3 = picture(B, -1)
        check(b3 and abs((b3.alpha or -1) - 0.5) < 1e-3 and b2 and abs(b2.alpha or -1) < 1e-3, "%s: the twin's ordinary frames: alpha %.3f, %.3f, %.3f (a pair runs at the second)", name, b1 and b1.alpha or -1,
            b2 and b2.alpha or -1, b3 and b3.alpha or -1)
        -- (MEASURED 2026-11-22: the clock's own alpha after 1/60 s is 0.500002146, libsa1's accumulator in single precision: its picture lies within 0.0001 units of the exact 0.5)
        local b05 = picture(B, 0.5)
        local md = maxdiff(p05, b3)
        check(same(p05, b05), "%s: the stepped picture at alpha 0.5 = the twin's picture at 0.5 after its ordinary pair, vertex for vertex (%d / %d vertices): the plain lerp of the renderer", name,
            p05 and p05.n or 0, b05 and b05.n or 0)
        check(md >= 0 and md <= 1e-3, "%s: ... and the running game's own in-between frame (its clock's alpha %.6f) within %.5f units of it", name, b3 and b3.alpha or -1, md)
        -- it lies between the game's two pictures
        local q0, q1 = picture(B, 0), picture(B, 1)
        local t, len = between(p05 or q0, q0, q1)
        check(t ~= nil and t > 0.2 and t < 0.8, "%s: ... between the pictures of the pair before and of the new pair (%.2f of the way; they are %.2f units apart)", name, t or -1, len or 0)
        check(same(p1a, q1), "%s: the third press: the game's own picture of the new pair = the twin's (%d vertices)", name, p1a and p1a.n or 0)
        -- the game: one pair, no more, nothing else
        local dA = host_ram_diff(A, B)
        local dN, firstN = host_ram_diff(N, B)
        check(dA == 0 and ticks == 1, "%s: after the presses the stepped world's RAM = its twin's after one ordinary pair, word for word (%s words differ; %d tick)", name, tostring(dA), ticks)
        check(dN ~= nil and dN > 0, "%s: the world whose pair never ran differs from the twin (%s words, the first at %s): the comparison sees one pair", name, tostring(dN), dN and sformat("%08X", firstN or 0) or "-")
        local hA, hB = host_ram_hash(A), host_ram_hash(B)
        check(hA ~= nil and hA == hB, "%s: the RAM's hash %s = the twin's %s", name, tostring(hA), tostring(hB))
        if HAVE_SILENT then
            check(sil0 and sil0[1] == true and sil1 and sil1[1] == true and type(sil1[2]) == "number" and type(sil0[2]) == "number" and sil1[2] >= sil0[2],
                "%s: gsa1.SetSilent around the step: on -> %s (held %s), off -> %s (held %s, lasting kept %s): the one-shots it held, %d", name, tostring(sil0 and sil0[1]), tostring(sil0 and sil0[2]),
                tostring(sil1 and sil1[1]), tostring(sil1 and sil1[2]), tostring(sil1 and sil1[3]), (sil1 and tonumber(sil1[2]) or 0) - (sil0 and tonumber(sil0[2]) or 0))
            silent_counts = silent_counts or {}
            silent_counts[#silent_counts + 1] = sformat("%s %d", name, (sil1 and tonumber(sil1[2]) or 0) - (sil0 and tonumber(sil0[2]) or 0))
        end
    end
    if A then gsa1.Destroy(A) end
    if B then gsa1.Destroy(B) end
    if N then gsa1.Destroy(N) end
end
if silent_counts then info("one-shot sounds the silent switch held in the stepped pair: %s", table.concat(silent_counts, ", ")) end
if gsa1.SkinRelease and FILE_OK then gsa1.SkinRelease(SKIN_ID) end
return checks, fails
