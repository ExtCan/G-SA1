-- feat_skinsuper_real.lua: run by feat_skinmodel_binding_test (the gate's last script, after tests/feat_skinload_real.lua; or alone with --script) in Garry's Mod's
-- own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open through tests/luajit_base.hpp; lua_shared.dll read only) and the disc; never by lua_host
-- with tests/lua_mock.lua. 1.0.0-beta2 (beta 1c's part), lane b2-1c-gsa1: sadc build/research/plan100b2/1c/section.md 7, GM-S and GM-P (the real paths).
--   GM-S  Super Sonic on a file skin made by this script from numbers: a body, a second body-shaped file whose head sits 20 degrees higher (libsa1 tells it as the
--         Super body by measure) and a ball. Created in G-SA1's transforming Sonic's world (create flags CREATE_SKIN + CREATE_SUPER_CAPABLE, super flags GENERAL):
--         gsa1.SuperState capable and general; after gsa1.SuperOrder(id, 46) the skin's archive draws the report's super_triangles and gsa1.SkinFrame's super_pair
--         is true; after 47 the body's again. The owner's answer 52: with a super_glow in the desc (G-SA1's colours on: GLOW without GLOW_GAME) a Light Speed
--         charge while Super glows in it, with GLOW_GAME the Super form's own (libsa1's line says which). A skin without a Super body is refused with answer 39's
--         words; Metal Sonic's desc with CREATE_SUPER_CAPABLE is refused; gsa1.FEATURES.skin_file 2 and gsa1.SKIN_FILE.SUPER 1.
--   GM-P  the upgrade pieces, the aura file and the quills: a body with its own hidden ring and shoe pieces (meshed HIDE nodes at the game's swap points), an
--         aura file (the body's skeleton with two untextured meshes) and a head the game's quill step can sway: upg_own and upg_fit in the report; with game
--         option 5 showing the ring gsa1.SkinFrame's upg_own_drawn, none with it off; during a Light Speed charge aura_passes 3 with the AURA's parts; with the
--         QUILLS bit (gsa1.SetCharOption) during a run quills_found and quills_moved > 0, none without it.
-- Negative control: --script tests/feat_skinsuper_real.lua --module <beta 1b2's gmcl_gsa1_win64.dll> must fail (skin_file 1: the Super create refused).
-- EVERY model file here is made by this script from numbers: no byte of a game or a mod. Taken from the game: Sonic's Dreamcast body's parent list (73 numbers, as
-- tests/feat_skinmodel_real.lua uses it) and the swap points' node numbers 28, 51, 61 (libsa1's code map, sa1_skin_parts.c); the quill head's size is taken at
-- run time from libsa1's own line (its measure of Sonic's head on the disc), never written down.
-- Globals from the test: HOST = { gdi, bsp, addon_lua, args }, host_write, host_read, host_load, host_sleep, host_flat_floor, Vector. Returns checks, fails.
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
info("feat_skinsuper_real.lua: GM-S and GM-P (Garry's Mod's LuaJIT %s, the module %s)", tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION))
if not check(type(gsa1) == "table" and type(gsa1.SkinCheck) == "function" and type(gsa1.Create) == "function", "the module's gsa1.SkinCheck and gsa1.Create are here") then
    return checks, fails
end
local FT, SF, S, CO = gsa1.FEATURES or {}, gsa1.SKIN_FILE or {}, gsa1.SUPER or {}, gsa1.CHAROPT or {}
check(FT.skin_file == 2 and SF.SUPER == 1, "GM-S gsa1.FEATURES.skin_file %s and gsa1.SKIN_FILE.SUPER %s: the module draws a file skin's Super body, upgrade pieces, aura and quills",
    tostring(FT.skin_file), tostring(SF.SUPER))
check(S.CREATE_SKIN == 0x4000 and S.CREATE_SUPER_CAPABLE == 0x800 and S.GENERAL == 0x10 and S.SKIN_ANIM_QUILLS == 0x100000 and S.SKIN_ANIM_AURA_SHELLS == 0x200000
    and S.SKIN_ANIM_UPG_SHIFT == 22 and S.COPT_SKIN_ANIM == 9, "gsa1.SUPER: CREATE_SKIN 0x%X, CREATE_SUPER_CAPABLE 0x%X, GENERAL 0x%X, QUILLS 0x%X, AURA_SHELLS 0x%X (libsa1.h's)",
    S.CREATE_SKIN or -1, S.CREATE_SUPER_CAPABLE or -1, S.GENERAL or -1, S.SKIN_ANIM_QUILLS or -1, S.SKIN_ANIM_AURA_SHELLS or -1)
if (HOST.gdi or "") == "" then
    check(false, "the disc (--gdi / SA1_TEST_GDI): GM-S and GM-P need it")
    return checks, fails
end
if not (gsa1.IsReady and gsa1.IsReady()) then
    gsa1.Init()
    for _ = 1, 120000 do
        local st = gsa1.InitPoll()
        if gsa1.IsReady() or (st ~= "loading" and st ~= "ready") then break end
        host_sleep(1)
    end
end
if not check(gsa1.IsReady and gsa1.IsReady(), "the disc is loaded (the module's session)") then return checks, fails end
if gsa1.PollLog then gsa1.PollLog() end

-- ---- builders (this project's own code, as tests/feat_skinmodel_real.lua's) -----------------------------------------------------------------------------------
local schar, concat, floor = string.char, table.concat, math.floor
local band = bit.band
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
-- a .sa1mdl (SA1MDL v3, the Dreamcast layout): fig = { nodes = { { parent, model, pos, flags } ... depth first }, models = { { pts, tris, tex, notex } } }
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
            local l = math.sqrt(x * x + y * y + z * z)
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
        local mats = b.take(u32(0xFFFFFFFF) .. u32(0) .. f32(10) .. u32(md.tex or 0) .. u32(md.notex and 0 or USE_TEXTURE))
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
-- Sonic's Dreamcast body's parent list (numbers: the skeleton's structure, depth first)
local SONIC_PARENTS = { -1, 0, 1, 1, 3, 3, 1, 1, 7, 8, 1, 1, 11, 12, 12, 14, 15, 15, 12, 18, 19, 19, 12, 22, 1, 24, 25, 26, 27, 27, 27, 30, 30, 26, 25, 1, 35, 36, 37,
                        38, 38, 38, 41, 41, 37, 36, 1, 46, 47, 48, 49, 49, 49, 52, 48, 47, 1, 56, 57, 58, 59, 59, 59, 62, 58, 57, 1, 66, 67, 67, 1, 70, 71 }
local MESHED = { [10] = 0, [17] = 0, [21] = 0, [22] = 1, [23] = 1, [29] = 0, [30] = 0, [31] = 2, [32] = 0, [33] = 0, [34] = 0, [40] = 1, [41] = 0, [42] = 0, [43] = 1, [44] = 2 }
local SWAP_RING, SWAP_SHOE_R, SWAP_SHOE_L = 28, 51, 61
local HIDE = 0x08                   -- the node's eval flag "hide" (Ninja's NJD_EVAL_HIDE): a part its file keeps hidden
local function box(tex, s, notex)
    s = s or 0.15
    local p = { -s, -s, -s, s, -s, -s, s, s, -s, -s, s, -s, -s, -s, s, s, -s, s, s, s, s, -s, s, s }
    local t = { 0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6, 0, 4, 5, 0, 5, 1, 1, 5, 6, 1, 6, 2, 2, 6, 7, 2, 7, 3, 3, 7, 4, 3, 4, 0 }
    return { pts = p, tris = t, tex = tex, notex = notex }
end
-- a figure of Sonic's parent list: o.pos[node] (its offset), o.models[node] (a model there instead of MESHED's box), o.only (only these models), o.hide[node]
local function body_fig(o)
    o = o or {}
    local fig = { nodes = {}, models = {} }
    for i, par in ipairs(SONIC_PARENTS) do
        local node = i - 1
        local nd = { parent = par, pos = { ((node * 37) % 11 - 5) * 0.21, ((node * 53) % 13 - 6) * 0.17 + 0.4, ((node * 29) % 7 - 3) * 0.23 } }
        if o.pos and o.pos[node] then nd.pos = o.pos[node] end
        local md
        if o.only then md = o.only[node] else md = (o.models and o.models[node]) or (MESHED[node] and box(MESHED[node])) end
        if md then
            fig.models[#fig.models + 1] = md
            nd.model = #fig.models
        end
        if o.hide and o.hide[node] then nd.flags = HIDE end
        fig.nodes[i] = nd
    end
    return fig
end
local function ball_fig(r, tex)
    return { nodes = { { parent = -1, model = 1 } }, models = { { pts = { r, 0, 0, -r, 0, 0, 0, r, 0, 0, -r, 0, 0, 0, r, 0, 0, -r },
                                                         tris = { 0, 2, 4, 2, 1, 4, 1, 3, 4, 3, 0, 4, 2, 0, 5, 1, 2, 5, 3, 1, 5, 0, 3, 5 }, tex = tex or 3 } } }
end
local function desc(id, files, extra)
    local d = { source = "file", id = id, base_kind = 0, upgrade_compat = 3, glow_inflate = 0.30, files = files }
    for k, v in pairs(extra or {}) do d[k] = v end
    return d
end
local function role_of(rep, name)
    for _, f in ipairs(type(rep) == "table" and type(rep.files) == "table" and rep.files or {}) do
        if f.name == name then return f end
    end
    return {}
end
-- the frames: n pairs of gsa1.Tick, each drawn (gsa1.Render) and read (gsa1.SkinFrame); each(fr, pair) may stop them early by answering true
local function pairs_run(id, n, sx, sy, buttons, each)
    for k = 1, n do
        gsa1.Tick(id, sx or 0, sy or 0, 0, buttons or 0, 1 / 30)
        gsa1.Render(id, -1)
        local fr = gsa1.SkinFrame(id)
        if each and each(type(fr) == "table" and fr or {}, k) then return k end
    end
    return n
end
local function archive_tris(id, A)
    local B = {}
    gsa1.Batches(id, B)
    local mine, tris = 0, 0
    for i = 1, tonumber(B.count) or 0 do
        local b = B[i]
        if type(b) == "table" and b.archive == A then mine, tris = mine + 1, tris + (b.tris or 0) end
    end
    return tris, mine
end
local function world_create(kind, pos, yaw, ups, rings, extras)
    local id, err = gsa1.Create(kind, pos, yaw, ups, rings, extras)
    if not id and host_flat_floor and string.find(tostring(err), "world", 1, true) then
        host_flat_floor()
        id, err = gsa1.Create(kind, pos, yaw, ups, rings, extras)
    end
    return id, err
end
-- a world for gsa1.Create (run alone with --script, no earlier script loaded one: gm_construct from Garry's Mod's maps, read only, as tests/feat_skinmodel_real.lua),
-- then a flat floor for this script's characters (the harness's: tests/feat_skinmodel_binding_test.cpp host_flat_floor; earlier scripts are done)
if not (gsa1.Status and gsa1.Status().world) and gsa1.WorldLoadData then
    local bsp = host_read(HOST.bsp or "")
    local wok, wmsg = bsp and gsa1.WorldLoadData(bsp, "gm_construct")
    info("a world: gsa1.WorldLoadData(gm_construct) %s %s", tostring(wok), tostring(wmsg or ""))
end
if host_flat_floor then
    local fok, fmsg = host_flat_floor()
    check(fok, "a flat SOLID floor for this script's characters (%s)", tostring(fmsg))
end

-- ---- GM-S: SUPER SONIC ON A FILE SKIN ---------------------------------------------------------------------------------------------------------------------------
local RISE = 20
local BODY_S = sa1mdl(body_fig({ pos = { [22] = { 1.0, 0, 0 } } }))
local SUPER_S = sa1mdl(body_fig({ pos = { [22] = { math.cos(math.rad(RISE)), math.sin(math.rad(RISE)), 0 } }, models = { [12] = box(2) } }))
local BALL = sa1mdl(ball_fig(4.25, 3))
info("made: a body of %d bytes (16 boxes, the head level with the neck), a second body of %d bytes (17 boxes, the head %d degrees higher), a ball of %d bytes",
    #BODY_S, #SUPER_S, RISE, #BALL)
local ID_S = "file:sonic/gm_super#0000c1c5"
local FILES_S = { { name = "models/a_body.sa1mdl", data = BODY_S }, { name = "models/b_ball.sa1mdl", data = BALL }, { name = "models/c_second.sa1mdl", data = SUPER_S } }
local ok, rep = gsa1.SkinCheck(desc(ID_S, FILES_S))
rep = type(rep) == "table" and rep or { files = {} }
local fb, fs, fl = role_of(rep, "models/a_body.sa1mdl"), role_of(rep, "models/c_second.sa1mdl"), role_of(rep, "models/b_ball.sa1mdl")
check(ok == true and fb.role == "body" and fs.role == "super_body" and fl.role == "ball" and fs.told == "measure",
    "GM-S gsa1.SkinCheck: the body \"%s\", the second \"%s\" (told by %s), the ball \"%s\" (fault \"%s\")", tostring(fb.role), tostring(fs.role), tostring(fs.told), tostring(fl.role),
    tostring(rep.fault))
check(math.abs((fb.head_rise or -99) - 0) < 0.5 and math.abs((fs.head_rise or -99) - RISE) < 0.5, "GM-S the heads' rise as measured: the body %.2f, the Super body %.2f degrees",
    fb.head_rise or -99, fs.head_rise or -99)
check(rep.parts == 16 and rep.triangles == 192 and rep.super_parts == 17 and rep.super_triangles == 204,
    "GM-S the report: the body %s parts, %s triangles; the Super body %s parts, %s triangles (ball %s, Super ball %s)", tostring(rep.parts), tostring(rep.triangles),
    tostring(rep.super_parts), tostring(rep.super_triangles), tostring(rep.ball_triangles), tostring(rep.super_ball_triangles))
local pok, prep = gsa1.SkinPreload(desc(ID_S, FILES_S))
local A = type(prep) == "table" and prep.archive or nil
check(pok == true and type(A) == "number", "GM-S gsa1.SkinPreload: archive %s (slot %s)", tostring(A), tostring(type(prep) == "table" and prep.slot))
local id, cerr = gsa1.Create(0, Vector(0, 0, 8), 0, nil, 50, { create_flags = S.CREATE_SKIN + S.CREATE_SUPER_CAPABLE, super_flags = S.GENERAL, skin = desc(ID_S) })
if check(type(id) == "number" and id > 0, "GM-S gsa1.Create(0, ..., {create_flags = CREATE_SKIN + CREATE_SUPER_CAPABLE (0x%X), super_flags = GENERAL, skin = the desc}) = %s %s",
    (S.CREATE_SKIN or 0) + (S.CREATE_SUPER_CAPABLE or 0), tostring(id), tostring(cerr or "")) then
    gsa1.SetCharOption(id, S.COPT_SKIN_ANIM, 36)
    local st0 = gsa1.SuperState(id)
    check(type(st0) == "table" and st0.capable == true and st0.general == true and st0.super == false, "GM-S gsa1.SuperState: capable %s, general %s, super %s",
        tostring(st0 and st0.capable), tostring(st0 and st0.general), tostring(st0 and st0.super))
    pairs_run(id, 20)
    local t0 = archive_tris(id, A)
    local f0 = gsa1.SkinFrame(id) or {}
    check(t0 == rep.triangles and f0.super_pair == false, "GM-S before the order: the archive draws %d triangles (the body's %s), super_pair %s", t0, tostring(rep.triangles),
        tostring(f0.super_pair))
    local o1, o1e = gsa1.SuperOrder(id, 46)
    local at = pairs_run(id, 90, 0, 0, 0, function(fr) return fr.super_pair == true end)
    local st1 = gsa1.SuperState(id) or {}
    local t1 = archive_tris(id, A)
    local f1 = gsa1.SkinFrame(id) or {}
    check(o1 == true and st1.super == true and f1.super_pair == true and t1 == rep.super_triangles,
        "GM-S gsa1.SuperOrder(id, 46) %s %s: Super (%s) and a Super pair (%s) after %d pairs; the archive draws %d triangles = the report's super_triangles %s", tostring(o1),
        tostring(o1e or ""), tostring(st1.super), tostring(f1.super_pair), at, t1, tostring(rep.super_triangles))
    info("GM-S the Super frame: %s pairs, %s parts, %s triangles (gsa1.SkinFrame)", tostring(f1.pairs), tostring(f1.parts), tostring(f1.triangles))
    local o2 = gsa1.SuperOrder(id, 47)
    local back = pairs_run(id, 90, 0, 0, 0, function(fr) return fr.super_pair == false end)
    local st2 = gsa1.SuperState(id) or {}
    local t2 = archive_tris(id, A)
    local f2 = gsa1.SkinFrame(id) or {}
    check(o2 == true and st2.super == false and f2.super_pair == false and t2 == rep.triangles,
        "GM-S gsa1.SuperOrder(id, 47): back after %d pairs (super %s, super_pair %s); the archive draws %d triangles = the body's %s", back, tostring(st2.super),
        tostring(f2.super_pair), t2, tostring(rep.triangles))
    gsa1.Destroy(id)
end
gsa1.SkinRelease(ID_S)

-- the owner's answer 52: a skin's super_glow is its Super form's Light Speed glow (the desc's super_glow_r/_g/_b: bind_skinmodel.cpp read_desc -> libsa1's Super
-- pair), with the render option's GLOW and without GLOW_GAME (G-SA1's own colours on, feat/cl_skinsfile.lua F.AnimValue); with GLOW_GAME (its colours off) the
-- Super form's own glow, as a skin without one (libsa1 sa1_skin_super.c, b2-1c-gsa1's note glow). libsa1 says which in its line at the first charged pair
local ID_G = "file:sonic/gm_superglow#0000c1c8"
local gpre = gsa1.SkinPreload(desc(ID_G, FILES_S, { super_glow_r = 1, super_glow_g = 215 / 255, super_glow_b = 0 }))
local function super_glow_line(anim)
    local gid, gerr = gsa1.Create(0, Vector(0, 600, 8), 0, { "light_speed_shoes" }, 50, { create_flags = S.CREATE_SKIN + S.CREATE_SUPER_CAPABLE, super_flags = S.GENERAL,
                                                                                            skin = desc(ID_G) })
    if type(gid) ~= "number" then return nil, false, tostring(gerr) end
    gsa1.SetCharOption(gid, S.COPT_SKIN_ANIM, anim)
    gsa1.SuperOrder(gid, 46)
    pairs_run(gid, 90, 0, 0, 0, function(fr) return fr.super_pair == true end)
    pairs_run(gid, 10)          -- (the transformation's own pairs: a press during them is not a new press for the charge)
    if gsa1.PollLog then gsa1.PollLog() end
    local said, sup = nil, false
    pairs_run(gid, 150, 0, 0, gsa1.BUTTON_ACTION or 2, function(fr)
        sup = sup or fr.super_pair == true
        for _, l in ipairs(gsa1.PollLog and gsa1.PollLog() or {}) do
            if string.find(tostring(l), "the Light Speed glow while Super", 1, true) then said = string.match(tostring(l), "the Light Speed glow while Super.*") end
        end
        return said ~= nil
    end)
    gsa1.Destroy(gid)
    return said, sup, ""
end
local GLOW_BIT = S.SKIN_ANIM_GLOW or 4
local g1, sup1, e1 = super_glow_line(GLOW_BIT)
check(gpre == true and sup1 and g1 ~= nil and string.find(g1, "super_glow FFD700", 1, true) ~= nil,
    "GM-S answer 52: a skin with super_glow ffd700 and the shoes, its colours on (GLOW): a Light Speed charge while Super (a Super pair %s) glows in it: libsa1 says \"%s\" %s",
    tostring(sup1), tostring(g1 or "nothing"), e1)
local g2, sup2, e2 = super_glow_line(GLOW_BIT + (S.SKIN_ANIM_GLOW_GAME or 32))
check(sup2 and g2 ~= nil and string.find(g2, "the Super form's own", 1, true) ~= nil and string.find(g2, "super_glow", 1, true) == nil,
    "GM-S answer 52: the same with its colours off (GLOW + GLOW_GAME): the Super form's own glow: libsa1 says \"%s\" %s", tostring(g2 or "nothing"), e2)gsa1.SkinRelease(ID_G)

-- a skin without a Super body: refused with answer 39's words (libsa1's "has no Super Sonic body file")
local ID_N = "file:sonic/gm_nosuper#0000c1c6"
local FILES_N = { { name = "models/a_body.sa1mdl", data = BODY_S }, { name = "models/b_ball.sa1mdl", data = BALL } }
local nok = gsa1.SkinPreload(desc(ID_N, FILES_N))
local nid, nerr = gsa1.Create(0, Vector(0, 300, 8), 0, nil, 50, { create_flags = S.CREATE_SKIN + S.CREATE_SUPER_CAPABLE, super_flags = S.GENERAL, skin = desc(ID_N) })
check(nok == true and nid == nil and string.find(tostring(nerr), "no Super Sonic body", 1, true) ~= nil,
    "GM-S a skin without a Super body, created Super capable: nil and \"%s\" (answer 39)", tostring(nerr))
if type(nid) == "number" then gsa1.Destroy(nid) end
local pid = gsa1.Create(0, Vector(0, 300, 8), 0, nil, nil, { create_flags = S.CREATE_SKIN, skin = desc(ID_N) })
check(type(pid) == "number", "GM-S the same skin in its own world (CREATE_SKIN only) is made: %s", tostring(pid))
if type(pid) == "number" then gsa1.Destroy(pid) end
gsa1.SkinRelease(ID_N)

-- Metal Sonic's desc (the addon's own, feat/sh_skins.lua) with CREATE_SUPER_CAPABLE: refused; without it: made
local function metal_desc()
    local K = GSA1 and GSA1.Skins
    if not (K and K.SKINS and K.SKINS.metalsonic and K.DescOf) then
        GSA1 = GSA1 or {}
        GSA1.CHARACTERS = GSA1.CHARACTERS or { { kind = 0, name = "sonic", title = "Sonic" } }
        local src = host_read(tostring(HOST.addon_lua) .. "/gsa1/feat/sh_skins.lua")
        local fn = src and host_load(src, "sh_skins.lua")
        if fn then pcall(fn) end
        K = GSA1.Skins
    end
    local e = K and K.SKINS and K.SKINS.metalsonic
    return e and K.DescOf(e) or nil
end
local md = metal_desc()
if check(type(md) == "table" and md.model_file ~= nil, "Metal Sonic's desc from feat/sh_skins.lua (K.DescOf)") then
    local mid, merr = gsa1.Create(0, Vector(300, 0, 8), 0, nil, 50, { create_flags = S.CREATE_SKIN + S.CREATE_SUPER_CAPABLE, super_flags = S.GENERAL, skin = md })
    check(mid == nil, "GM-S Metal Sonic with CREATE_SUPER_CAPABLE: nil (%s)", tostring(merr))
    if type(mid) == "number" then gsa1.Destroy(mid) end
    local mid2, merr2 = gsa1.Create(0, Vector(300, 0, 8), 0, nil, nil, { create_flags = S.CREATE_SKIN, skin = md })
    check(type(mid2) == "number", "GM-S Metal Sonic in its own world is made: %s %s", tostring(mid2), tostring(merr2 or ""))
    if type(mid2) == "number" then gsa1.Destroy(mid2) end
end
-- ---- GM-P: THE UPGRADE PIECES, THE AURA FILE AND THE QUILLS ------------------------------------------------------------------------------------------------------
-- a head the game's quill step can sway (libsa1's load check, sa1_skin_parts.c sp_quills: 15-60 % of its points behind the line x < -1.2, the farthest of them
-- from the pivot (0, -2, 0) within 25 % of Sonic's own head's): 6 of 20 points behind the line, each `reach` from the pivot; 14 in front, near the face
local function quill_head(reach)
    local pts = {}
    for _, d in ipairs({ { -1, 0.3, 0 }, { -1, -0.3, 0 }, { -1, 0, 0.3 }, { -1, 0, -0.3 }, { -1, 0.2, 0.2 }, { -1, -0.2, -0.2 } }) do
        local l = math.sqrt(d[1] * d[1] + d[2] * d[2] + d[3] * d[3])
        pts[#pts + 1] = reach * d[1] / l
        pts[#pts + 1] = -2 + reach * d[2] / l
        pts[#pts + 1] = reach * d[3] / l
    end
    for k = 0, 13 do
        local a = k * math.pi * 2 / 14
        pts[#pts + 1] = 0.4 + 0.3 * math.cos(a)
        pts[#pts + 1] = -1.0 + 0.3 * math.sin(a)
        pts[#pts + 1] = 0.2 * ((k % 3) - 1)
    end
    local tris = {}
    for k = 1, 18 do
        tris[#tris + 1] = 0
        tris[#tris + 1] = k
        tris[#tris + 1] = k + 1
    end
    return { pts = pts, tris = tris, tex = 1 }
end
local AURA = sa1mdl(body_fig({ only = { [52] = box(0, 0.2, true), [62] = box(0, 0.2, true) } }))
local function body_p(reach)
    return sa1mdl(body_fig({ models = { [22] = quill_head(reach), [SWAP_RING] = box(5), [SWAP_SHOE_R] = box(5), [SWAP_SHOE_L] = box(5) },
                             hide = { [SWAP_RING] = true, [SWAP_SHOE_R] = true, [SWAP_SHOE_L] = true } }))
end
local ID_P = "file:sonic/gm_parts#0000c1c7"
local function files_p(reach)
    return { { name = "models/a_body.sa1mdl", data = body_p(reach) }, { name = "models/b_ball.sa1mdl", data = BALL }, { name = "models/d_aura.sa1mdl", data = AURA } }
end
-- the head's size: libsa1 measures Sonic's own head on the disc and says it in its load line ("reach R against Sonic's S"); a first check with 3.5 units asks
local reach, sonic_reach = 3.5, nil
if gsa1.PollLog then gsa1.PollLog() end   -- (the earlier scripts' lines: this check's own are read next)
local _, rep0 = gsa1.SkinCheck(desc(ID_P, files_p(reach), { upgrade_compat = 1 }))
for _, l in ipairs(gsa1.PollLog and gsa1.PollLog() or {}) do
    local r, s = string.match(tostring(l), "reach ([%d%.]+) against Sonic's ([%d%.]+)")
    if s then sonic_reach = tonumber(s) end
end
if type(rep0) == "table" and (rep0.quills_points or 0) == 0 and sonic_reach and sonic_reach > 1.3 then reach = sonic_reach end
info("GM-P the quill head: Sonic's own head reaches %s units from the pivot (libsa1's load line); this head's %.2f", tostring(sonic_reach), reach)
local FILES_P = files_p(reach)
local okp, rp = gsa1.SkinCheck(desc(ID_P, FILES_P, { upgrade_compat = 1 }))
rp = type(rp) == "table" and rp or { files = {} }
local function words(t)
    local out = {}
    for _, v in ipairs(type(t) == "table" and t or {}) do out[#out + 1] = tostring(v) end
    table.sort(out)
    return concat(out, ",")
end
check(okp == true and role_of(rp, "models/d_aura.sa1mdl").role == "aura" and rp.aura_parts == 2,
    "GM-P gsa1.SkinCheck: the aura file \"%s\", %s parts (%s triangles)", tostring(role_of(rp, "models/d_aura.sa1mdl").role), tostring(rp.aura_parts), tostring(rp.aura_triangles))
local ud4 = {}
for i = 1, 4 do ud4[i] = string.format("%.2f", tonumber(type(rp.upg_dist) == "table" and rp.upg_dist[i]) or 0) end
check(words(rp.upg_own) == "ring,shoes" and type(rp.upg_fit) == "table",
    "GM-P upg_own {%s} (its own hidden ring and shoe pieces), upg_fit {%s} (the game's pieces that fit; the largest distance per swap %s), upgrades drawn \"%s\"",
    words(rp.upg_own), words(rp.upg_fit), concat(ud4, " "), tostring(rp.upgrades_drawn))
check((rp.quills_points or 0) == 20 and (rp.quills_moved or 0) == 6, "GM-P the quills' load check: %s points, %s behind the game's line (the head the step runs on)",
    tostring(rp.quills_points), tostring(rp.quills_moved))
local qok, qrep = gsa1.SkinPreload(desc(ID_P, FILES_P, { upgrade_compat = 1 }))
check(qok == true, "GM-P gsa1.SkinPreload: archive %s", tostring(type(qrep) == "table" and qrep.archive))
local pid2, perr = gsa1.Create(0, Vector(0, -300, 8), 0, { "light_speed_shoes", "crystal_ring" }, nil, { create_flags = S.CREATE_SKIN, skin = desc(ID_P) })
if check(type(pid2) == "number", "GM-P gsa1.Create(0, ..., {the shoes, the ring}, nil, {create_flags = CREATE_SKIN, skin = the desc}) = %s %s", tostring(pid2), tostring(perr or "")) then
    local GLOW = S.SKIN_ANIM_GLOW or 4
    gsa1.SetCharOption(pid2, S.COPT_SKIN_ANIM, GLOW)
    -- the upgrade pieces: game option 5 shows the ring, then nothing
    local on = gsa1.SetGameOption(pid2, CO.UPGRADE_MODELS, (CO.UPGRADE_MODELS_ON or 2147483648) + 1)
    local own_on, shown_on = 0, 0
    pairs_run(pid2, 30, 0, 0, 0, function(fr)
        if band(tonumber(fr.upg_shown) or 0, 1) ~= 0 then shown_on = shown_on + 1 end
        if band(tonumber(fr.upg_own_drawn) or 0, 1) ~= 0 then own_on = own_on + 1 end
    end)
    local off = gsa1.SetGameOption(pid2, CO.UPGRADE_MODELS, CO.UPGRADE_MODELS_ON or 2147483648)
    local own_off = 0
    pairs_run(pid2, 30, 0, 0, 0, function(fr, k)
        if k > 2 and (tonumber(fr.upg_own_drawn) or 0) ~= 0 then own_off = own_off + 1 end
    end)
    check(on == true and off == true and shown_on >= 25 and own_on >= 25 and own_off == 0,
        "GM-P game option 5 showing the ring: shown in %d of 30 pairs, its own piece drawn (upg_own_drawn) in %d; shown none: %d pairs with a piece drawn", shown_on, own_on, own_off)
    gsa1.SetGameOption(pid2, CO.UPGRADE_MODELS, 0)
    -- the aura file: a Light Speed charge (the action button held standing, with the shoes)
    local passes, parts_at3 = 0, -1
    pairs_run(pid2, 150, 0, 0, gsa1.BUTTON_ACTION or 2, function(fr)
        local ap = tonumber(fr.aura_passes) or 0
        if ap > passes then passes = ap end
        if ap == 3 then parts_at3 = tonumber(fr.aura_parts) or -1 end
    end)
    pairs_run(pid2, 20)
    check(passes == 3 and parts_at3 == rp.aura_parts, "GM-P a Light Speed charge: the aura file drawn in %d passes, %d parts each (the AURA's %s)", passes, parts_at3,
        tostring(rp.aura_parts))
    -- the quills: none without the bit, then a run with it
    local found0 = 0
    pairs_run(pid2, 40, 0, 1, 0, function(fr) if (tonumber(fr.quills_found) or 0) ~= 0 then found0 = found0 + 1 end end)
    local qset = gsa1.SetCharOption(pid2, S.COPT_SKIN_ANIM, GLOW + (S.SKIN_ANIM_QUILLS or 0))
    local found, moved, largest = 0, 0, 0
    pairs_run(pid2, 120, 0, 1, 0, function(fr, k)
        if (tonumber(fr.quills_found) or 0) ~= 0 then found = found + 1 end
        if (tonumber(fr.quills_moved) or 0) > moved then moved = tonumber(fr.quills_moved) end
        if (tonumber(fr.quills_largest) or 0) > largest then largest = tonumber(fr.quills_largest) end
        if k % 40 == 20 then gsa1.Tick(pid2, 0, 1, 0, gsa1.BUTTON_JUMP or 1, 1 / 30) end
    end)
    check(found0 == 0 and qset == true and found > 0 and moved > 0,
        "GM-P the quills: without the bit found in %d pairs; with QUILLS (gsa1.SetCharOption %s) during a run the game's head step found in %d of 120 pairs, %d points moved, "
        .. "the largest by %.4f units", found0, tostring(qset), found, moved, largest)
    gsa1.Destroy(pid2)
end
gsa1.SkinRelease(ID_P)
for _, l in ipairs(gsa1.PollLog and gsa1.PollLog() or {}) do
    if string.find(tostring(l), "self-check", 1, true) or string.find(tostring(l), "drawn Super", 1, true) then info("libsa1: %s", tostring(l)) end
end
return checks, fails