-- feat_skinmodel_real.lua: run by feat_skinmodel_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open through
-- tests/luajit_base.hpp); never by lua_host with tests/lua_mock.lua. 1.0.0-beta1b, lane r1b-module (sadc docs/research/gsa1_100_skins.md 6, GM1 with GM1p, GM1-S,
-- GM1-K, MLT3, RS2.4, the Super rule of beta 1b). Globals from the test: HOST = { gdi, bsp, root, tests, addon_lua, args }, host_write, host_read, host_load,
-- host_sleep, host_clock, host_flat_floor, Vector, Angle. Returns checks, fails.
-- EVERY model file, picture and archive here is made by this script from numbers and made-up names: no byte of a game or a mod. The one table taken from the
-- game is Sonic's Dreamcast body's parent list below (73 numbers, the skeleton's structure, measured from the disc while this test was written): libsa1 tells a
-- body by its parent list (gsa1_100_skins.md 3.4), so a made body must have Sonic's. The figure's offsets, meshes and pictures are this script's own.
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end

check(type(gsa1) == "table" and type(gsa1.Texture) == "function", "gsa1 in Garry's Mod's LuaJIT %s: the module %s's own functions", tostring(jit and jit.version),
    tostring(gsa1 and gsa1.VERSION))
local F = gsa1.FEATURES or {}
if not F.skin_file then
    info("this module has no skin_file feature (libsa1 without SA1_API_SKIN_FILE): the custom skins' calls are not built in, nothing more to test")
    check(gsa1.SkinCheck == nil and gsa1.SkinPreload == nil, "and none of their functions is there")
    return checks, fails
end
for _, n in ipairs({ "SkinCheck", "SkinPreload", "SkinRelease", "SkinFrame", "SkinState", "SkinHeld", "TextureNames", "SkinPictures", "SkinPicSelfTest" }) do
    check(type(gsa1[n]) == "function", "gsa1.%s is the module's function (features skin_file %s, skin_pics %s)", n, tostring(F.skin_file), tostring(F.skin_pics))
end
local C = gsa1.SKIN_FILE or {}
check(C.MAX_FILES == 32 and C.MAX_SIZE == 4194304 and C.MAX_TOTAL == 8388608 and C.ID_MAX == 200 and C.NAME_MAX == 260 and C.ITEMS_MAX == 4096 and C.TEX_MAX == 128
    and C.PIC_SOURCES_MAX == 544 and C.SRC_INFO_MAX == 64, "gsa1.SKIN_FILE: libsa1's caps (32 files, 4 / 8 MiB, ids 200, names 260, 4096 items, 128 positions, 544 sources)")
-- GM1-S: the render options' constants (gsa1.SUPER, bind_super.cpp), each only when libsa1 names it
local S = gsa1.SUPER or {}
check(S.SKIN_ANIM_GLOW_GAME == 32 and S.SKIN_ANIM_NO_STITCH == 64 and S.SKIN_ANIM_STITCH_HALF == 128 and S.SKIN_ANIM_NO_PLANT == 16 and S.SKIN_ANIM_SUPER_OWN == 0x80000
    and S.SKIN_ANIM_QUILLS == 0x100000 and S.SKIN_ANIM_AURA_SHELLS == 0x200000 and S.SKIN_ANIM_UPG_SHIFT == 22 and S.SKIN_ANIM_UPG_MASK == 0xC00000,
    "GM1-S gsa1.SUPER.SKIN_ANIM_*: GLOW_GAME %s, NO_STITCH %s, STITCH_HALF %s, NO_PLANT %s (beta 1c's SUPER_OWN, QUILLS, AURA_SHELLS, UPG reserved)", tostring(S.SKIN_ANIM_GLOW_GAME),
    tostring(S.SKIN_ANIM_NO_STITCH), tostring(S.SKIN_ANIM_STITCH_HALF), tostring(S.SKIN_ANIM_NO_PLANT))

if (HOST.gdi or "") == "" then
    info("no disc (--gdi / SA1_TEST_GDI): the behaviour part is skipped")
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

-- ---- builders (this script's own numbers) ---------------------------------------------------------------------------------------------------------------
local band, bxor, rshift = bit.band, bit.bxor, bit.rshift
local schar, sbyte, concat, floor = string.char, string.byte, table.concat, math.floor
local function u16(v) v = v % 65536 return schar(v % 256, floor(v / 256)) end
local function u32(v) v = v % 4294967296 return schar(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216) % 256) end
local function be32(v) v = v % 4294967296 return schar(floor(v / 16777216) % 256, floor(v / 65536) % 256, floor(v / 256) % 256, v % 256) end
local function u64(v) return u32(v % 4294967296) .. u32(floor(v / 4294967296)) end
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

-- a .sa1mdl (SA1MDL v3, the Dreamcast layout) in SA Tools' order: models, then the objects children and later siblings first, then LABL and END.
-- fig = { nodes = { { parent, model, pos, flags } ... depth first }, models = { { pts = {x, y, z, ...}, tris = { a, b, c, ... }, tex, uv } }, labels = { { node, text } } }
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
    local labels = fig.labels or {}
    if #labels > 0 then
        local ents, strs, base = {}, {}, 8 * (#labels + 1)
        local so = base
        for j, lb in ipairs(labels) do
            ents[j] = u32(noff[lb.node + 1]) .. u32(so)
            local s = lb.text .. "\0"
            local pad = (4 - #s % 4) % 4
            strs[j] = s .. string.rep("\0", pad)
            so = so + #s + pad
        end
        local data = concat(ents) .. string.rep("\255", 8) .. concat(strs)
        b.take(u32(0x4C42414C) .. u32(#data) .. data)
    end
    b.take(u32(0x00444E45) .. u32(0))
    b.parts[1] = "SA1MDL\0\3" .. u32(noff[1]) .. u32(meta)
    return concat(b.parts)
end

-- Sonic's Dreamcast body's parent list (numbers: the skeleton's structure, depth first)
local SONIC_PARENTS = { -1, 0, 1, 1, 3, 3, 1, 1, 7, 8, 1, 1, 11, 12, 12, 14, 15, 15, 12, 18, 19, 19, 12, 22, 1, 24, 25, 26, 27, 27, 27, 30, 30, 26, 25, 1, 35, 36, 37,
                        38, 38, 38, 41, 41, 37, 36, 1, 46, 47, 48, 49, 49, 49, 52, 48, 47, 1, 56, 57, 58, 59, 59, 59, 62, 58, 57, 1, 66, 67, 67, 1, 70, 71 }
local MESHED = { [10] = 0, [17] = 0, [21] = 0, [22] = 1, [23] = 1, [29] = 0, [30] = 0, [31] = 2, [32] = 0, [33] = 0, [34] = 0, [40] = 1, [41] = 0, [42] = 0, [43] = 1, [44] = 2 }
local function box(tex, s)
    s = s or 0.15
    local p = { -s, -s, -s, s, -s, -s, s, s, -s, -s, s, -s, -s, -s, s, s, -s, s, s, s, s, -s, s, s }
    local t = { 0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6, 0, 4, 5, 0, 5, 1, 1, 5, 6, 1, 6, 2, 2, 6, 7, 2, 7, 3, 3, 7, 4, 3, 4, 0 }
    return { pts = p, tris = t, tex = tex }
end
-- a body of Sonic's parent list, 16 meshed nodes (textures 0, 1, 2), every node at its own offset
local function body_fig(labels)
    local fig = { nodes = {}, models = {}, labels = labels }
    for i, par in ipairs(SONIC_PARENTS) do
        local node = i - 1
        local nd = { parent = par, pos = { ((node * 37) % 11 - 5) * 0.21, ((node * 53) % 13 - 6) * 0.17 + 0.4, ((node * 29) % 7 - 3) * 0.23 } }
        if MESHED[node] then
            fig.models[#fig.models + 1] = box(MESHED[node])
            nd.model = #fig.models
        end
        fig.nodes[i] = nd
    end
    return fig
end
local function ball_fig(r, tex)
    return { nodes = { { parent = -1, model = 1 } }, models = { { pts = { r, 0, 0, -r, 0, 0, 0, r, 0, 0, -r, 0, 0, 0, r, 0, 0, -r },
                                                         tris = { 0, 2, 4, 2, 1, 4, 1, 3, 4, 3, 0, 4, 2, 0, 5, 1, 2, 5, 3, 1, 5, 0, 3, 5 }, tex = tex or 3 } } }
end
local BODY, BALL = sa1mdl(body_fig()), sa1mdl(ball_fig(4.25, 3))
info("made: a body of %d bytes (73 nodes, 16 boxes), a ball of %d bytes (an octahedron 8.5 units across)", #BODY, #BALL)

-- PNG (8-bit RGBA, zlib with stored blocks), PVMX (the Mod Loader's pack: typed fields, offsets from the file's start)
local CRC = {}
for i = 0, 255 do
    local c = i
    for _ = 1, 8 do
        if band(c, 1) == 1 then c = bxor(rshift(c, 1), 0xEDB88320) else c = rshift(c, 1) end
    end
    CRC[i] = c
end
local function crc32(s)
    local c = 0xFFFFFFFF
    for i = 1, #s do c = bxor(CRC[band(bxor(c, sbyte(s, i)), 0xFF)], rshift(c, 8)) end
    c = bxor(c, 0xFFFFFFFF)
    return c < 0 and c + 4294967296 or c
end
local function adler(s)
    local a, b = 1, 0
    for i = 1, #s do
        a = (a + sbyte(s, i)) % 65521
        b = (b + a) % 65521
    end
    return b * 65536 + a
end
local function chunk(ty, data) return be32(#data) .. ty .. data .. be32(crc32(ty .. data)) end
-- pix(x, y) -> r, g, b, a; returns the file and the RGBA as a string (top row first)
local function png(w, h, pix)
    local rows, rgba = {}, {}
    for y = 0, h - 1 do
        local r = { "\0" }
        for x = 0, w - 1 do
            local s = schar(pix(x, y))
            r[#r + 1] = s
            rgba[#rgba + 1] = s
        end
        rows[#rows + 1] = concat(r)
    end
    local raw = concat(rows)
    local z = { "\120\1" }
    local pos = 1
    repeat
        local part = raw:sub(pos, pos + 65534)
        pos = pos + #part
        z[#z + 1] = schar(pos > #raw and 1 or 0) .. u16(#part) .. u16(65535 - #part) .. part
    until pos > #raw
    z[#z + 1] = be32(adler(raw))
    return "\137PNG\r\n\26\n" .. chunk("IHDR", be32(w) .. be32(h) .. "\8\6\0\0\0") .. chunk("IDAT", concat(z)) .. chunk("IEND", ""), concat(rgba)
end
local function pvmx(entries)
    local isz = 1
    for _, e in ipairs(entries) do isz = isz + 5 + 2 + #e.name + 9 + 1 + 16 end
    local at = 5 + isz
    local idx, data = {}, {}
    for _, e in ipairs(entries) do
        idx[#idx + 1] = "\1" .. u32(e.gbix) .. "\2" .. e.name .. "\0" .. "\3" .. u32(e.w) .. u32(e.h) .. "\0" .. u64(at) .. u64(#e.data)
        data[#data + 1] = e.data
        at = at + #e.data
    end
    return "PVMX\1" .. concat(idx) .. "\0" .. concat(data)
end

-- the runs of gsa1.Texture as an RGBA string (w x h, absent texels 0 0 0 0)
local function runs_rgba(t)
    local px = {}
    for i = 1, t.w * t.h do px[i] = "\0\0\0\0" end
    local nruns = t.nruns or 0
    for r = 0, nruns - 1 do
        local x0, x1, y0, y1, l0, l1, cr, cg, cb, ca = sbyte(t.runs, 10 * r + 1, 10 * r + 10)
        local x, y, l = x0 + 256 * x1, y0 + 256 * y1, l0 + 256 * l1
        for k = 0, l - 1 do px[y * t.w + x + k + 1] = schar(cr, cg, cb, ca) end
    end
    return concat(px)
end
local function checker_ok(t)
    if not (type(t) == "table" and t.w == 64 and t.h == 64 and t.nruns == 512) then return false end
    for r = 0, 511 do
        local x0, x1, y0, y1, l0, l1, cr, cg, cb, ca = sbyte(t.runs, 10 * r + 1, 10 * r + 10)
        local x, y = x0 + 256 * x1, y0 + 256 * y1
        local magenta = ((floor(x / 8) + floor(y / 8)) % 2) == 0
        if l0 + 256 * l1 ~= 8 or ca ~= 255 or (magenta and not (cr == 255 and cg == 0 and cb == 255)) or (not magenta and not (cr == 0 and cg == 0 and cb == 0)) then
            return false
        end
    end
    return true
end
local function words(t)
    local out = {}
    for _, v in ipairs(type(t) == "table" and t or {}) do out[#out + 1] = tostring(v) end
    return concat(out, ",")
end

-- ---- GM1: a made skin, checked, loaded, worn, released --------------------------------------------------------------------------------------------------------
local ID = "file:sonic/gm1test#00000001"
local function desc(extra)
    local d = { source = "file", id = ID, base_kind = 0, upgrade_compat = 3, glow_inflate = 0.30 }
    for k, v in pairs(extra or {}) do d[k] = v end
    return d
end
local FILES = { { name = "models/a_body.sa1mdl", data = BODY }, { name = "models/b_ball.sa1mdl", data = BALL } }
local ok, rep = gsa1.SkinCheck(desc({ files = FILES }))
if type(rep) == "table" and string.find(tostring(rep.reason), "not built yet", 1, true) then
    info("libsa1 answers \"%s\": its skins from files are not built in this libsa1 yet (r1b-lib's stub); the rest waits for it", tostring(rep.reason))
    check(ok == false and rep.fault ~= nil, "the stub's answer reaches Lua as false and a report table (fault \"%s\")", tostring(rep.fault))
    return checks, fails
end
check(ok == true and type(rep) == "table" and rep.fault == "", "GM1 gsa1.SkinCheck of a made body and ball: %s (fault \"%s\", %s)", tostring(ok), tostring(rep and rep.fault),
    tostring(rep and rep.reason))
rep = type(rep) == "table" and rep or { files = {} }
local f1, f2 = rep.files[1] or {}, rep.files[2] or {}
check(f1.role == "body" and f2.role == "ball" and f1.name == "models/a_body.sa1mdl" and f1.nodes == 73 and type(f1.shape) == "string" and #f1.shape == 8 and f1.version == 3
    and f1.models == 16 and f1.bytes == #BODY, "GM1 the report's files: %s %s (%s nodes, shape %s, %s models, %s bytes), %s %s", tostring(f1.name), tostring(f1.role),
    tostring(f1.nodes), tostring(f1.shape), tostring(f1.models), tostring(f1.bytes), tostring(f2.name), tostring(f2.role))
check(rep.parts == 16 and rep.triangles == 192 and rep.ball_triangles == 8 and rep.archive == nil and rep.slot == nil, "GM1 the BODY drawn: %s parts, %s triangles, ball %s; the check takes no slot",
    tostring(rep.parts), tostring(rep.triangles), tostring(rep.ball_triangles))
check(type(rep.pictures) == "table" and #rep.pictures == 4 and type(rep.sources) == "table" and rep.num_srcs == 0, "GM1 the check's pictures: %d positions (numbers 0, 1, 2, 3), no source",
    type(rep.pictures) == "table" and #rep.pictures or -1)
check(gsa1.SkinHeld() == 0, "the module holds no byte of a file after the call (SkinHeld 0)")
local rok, rwhy, rcode = gsa1.SkinRelease(ID)
check(rok == false and rcode == "not_found", "GM1 SkinRelease of a skin never loaded: false, %s (%s)", tostring(rwhy), tostring(rcode))

-- the preload: four checkerboards (no picture handed), dense positions
ok, rep = gsa1.SkinPreload(desc({ files = FILES }))
local A, SLOT, GEN = rep and rep.archive, rep and rep.slot, rep and rep.generation
check(ok == true and type(A) == "number" and A >= 64 and A <= 79 and A == 64 + SLOT and type(GEN) == "number" and GEN >= 0, "GM1 gsa1.SkinPreload: slot %s, archive %s, generation %s", tostring(SLOT),
    tostring(A), tostring(GEN))
local nt = type(A) == "number" and gsa1.TextureCount(0, A) or nil
check(nt == 4, "GM1p gsa1.TextureCount(0, %s) = %s: the positions", tostring(A), tostring(nt))
local nchk = 0
for i = 0, (nt or 0) - 1 do
    local t = gsa1.Texture(0, i, A)
    if checker_ok(t) then nchk = nchk + 1 end
end
check(nchk == 4, "GM1p every missing picture is the 64 x 64 checkerboard through gsa1.Texture: 512 runs of 8, FF00FF / 000000, the top-left magenta (%d of 4)", nchk)
local pics_ok = type(rep.pictures) == "table" and #rep.pictures == 4
for i, p in ipairs(type(rep.pictures) == "table" and rep.pictures or {}) do
    if not (p.status == "no source" and p.fill == "checker" and p.position == i - 1 and p.set == "base") then pics_ok = false end
end
check(pics_ok, "GM1p the report's pictures: 4 positions, each \"no source\", fill \"checker\", set base")
local names = type(A) == "number" and gsa1.TextureNames(0, A) or nil
check(type(names) == "table" and #names == 4 and string.match(tostring(names[1]), "^s0n0") ~= nil and string.find(tostring(names[1]), "_missing", 1, true) ~= nil,
    "gsa1.TextureNames(0, %s): the positions' own names (%s), never a pack entry's", tostring(A), words(names))
local n0, g0 = gsa1.TextureNames(0, 0)
check(type(n0) == "table" and #n0 == gsa1.TextureCount(0, 0) and type(g0) == "table" and #g0 == #n0, "gsa1.TextureNames(0, 0): %d names and global indexes of Sonic's archive 0",
    type(n0) == "table" and #n0 or -1)
local nb, eb = gsa1.TextureNames(0, 80)
check(nb == nil and eb ~= nil, "gsa1.TextureNames(0, 80): nil and \"%s\"", tostring(eb))

-- worn: gsa1.Create with the skin (no files: the loaded one by its id)
local wok, wmsg = gsa1.WorldLoadData and host_read(HOST.bsp or "") and gsa1.WorldLoadData(host_read(HOST.bsp), "gm_construct")
info("a world: gsa1.WorldLoadData(gm_construct) %s %s", tostring(wok), tostring(wmsg or ""))
local fok, fmsg = host_flat_floor()
check(fok, "a flat SOLID floor (%s)", tostring(fmsg))
local id, cerr = gsa1.Create(0, Vector(0, 0, 8), 0, nil, nil, { create_flags = S.CREATE_SKIN, skin = desc({}) })
if check(type(id) == "number" and id > 0, "GM1 gsa1.Create(0, ..., {create_flags = CREATE_SKIN, skin = the desc without files}) = %s %s", tostring(id), tostring(cerr or "")) then
    for _ = 1, 40 do gsa1.Tick(id, 0, 0, 0, 0, 1 / 30) end
    gsa1.Render(id, -1)
    local B = {}
    gsa1.Batches(id, B)
    local mine, tris = 0, 0
    for i = 1, tonumber(B.count) or 0 do
        local b = B[i]
        if type(b) == "table" and b.archive == A then mine, tris = mine + 1, tris + (b.tris or 0) end
    end
    check(gsa1.SkinArchive(id) == A and mine > 0 and tris > 0, "GM1 worn: gsa1.SkinArchive = %s, %d batches (%d triangles) draw from it", tostring(gsa1.SkinArchive(id)), mine, tris)
    local fr, ferr = gsa1.SkinFrame(id)
    check(type(fr) == "table" and (fr.pairs or 0) > 0 and (fr.parts or 0) > 0 and fr.super_pair == false, "GM1 gsa1.SkinFrame: %s pairs, %s parts, %s triangles, super pair %s %s",
        tostring(fr and fr.pairs), tostring(fr and fr.parts), tostring(fr and fr.triangles), tostring(fr and fr.super_pair), tostring(ferr or ""))
    local ss = gsa1.SkinState(id)
    check(type(ss) == "table" and ss.archive == A and ss.slot == SLOT and ss.voiceless == false and ss.voices_muted == 0, "GM1-K gsa1.SkinState: archive %s, slot %s, voiceless %s, muted %s",
        tostring(ss and ss.archive), tostring(ss and ss.slot), tostring(ss and ss.voiceless), tostring(ss and ss.voices_muted))
    -- GM1-S: the render options of beta 1b taken by libsa1 (SA1_COPT_SKIN_ANIM 9)
    local taken = {}
    for _, v in ipairs({ 4, 4 + 32, 4 + 64, 4 + 128, 4 + 16, 36 + 0x80000 }) do
        local r1 = gsa1.SetCharOption(id, S.COPT_SKIN_ANIM, v)
        if r1 then taken[#taken + 1] = v end
    end
    check(#taken == 6, "GM1-S gsa1.SetCharOption(id, COPT_SKIN_ANIM, v) taken for GLOW, GLOW_GAME, NO_STITCH, STITCH_HALF, NO_PLANT, SUPER_OWN: %s", words(taken))
    local q = gsa1.SetCharOption(id, S.COPT_SKIN_ANIM, 4 + S.SKIN_ANIM_QUILLS)
    -- (1.0.0-beta1b2, lane jit-gsa1: bind_interact.cpp's range is -1000000 .. 4294967295 now, as SetGameOption's, so this answers true; beta 1b's answered nil)
    info("beta 1c: SetCharOption with QUILLS (0x100000) answers %s: since 1.0.0-beta1b2 every value of the render option's 32 bits is taken (bind_interact.cpp: -1000000 .. 4294967295); "
        .. "beta 1b's -1000000 .. 1000000 answered nil; libsa1 reads QUILLS from beta 1c", tostring(q))
    gsa1.SetCharOption(id, S.COPT_SKIN_ANIM, 36)
    rok, rwhy, rcode = gsa1.SkinRelease(ID)
    check(rok == false and rcode == "worn", "GM1 SkinRelease while worn: false, %s (%s)", tostring(rwhy), tostring(rcode))
    -- a follower wears the same loaded skin (gsa1.FollowerCreate reads the desc through skin_args.hpp, as Create does)
    local fid, ferr2 = gsa1.FollowerCreate and gsa1.FollowerCreate(0, Vector(60, 0, 8), 0, id, { skin = desc({}), voiceless = true })
    if check(type(fid) == "number" and fid > 0, "GM1 gsa1.FollowerCreate(0, ..., leader, {skin = the desc}) = %s %s", tostring(fid), tostring(ferr2 or "")) then
        local out = {}
        for _ = 1, 20 do
            gsa1.Tick(id, 0, 0, 0, 0, 1 / 30)
            gsa1.FollowersTick(1 / 30, 0, nil, nil, out)
        end
        check(gsa1.SkinArchive(fid) == A, "GM1 the follower draws from the same archive %s (%s)", tostring(A), tostring(gsa1.SkinArchive(fid)))
        gsa1.Destroy(fid)
    end
    -- Character Select's circle wears it too (gsa1.FrontendSkin reads the same desc)
    local feo = gsa1.FrontendOpen and gsa1.FrontendOpen()
    if feo then
        local fs, fse = gsa1.FrontendSkin(desc({}))
        check(fs == true, "GM1 gsa1.FrontendSkin(the desc): %s %s", tostring(fs), tostring(fse or ""))
        gsa1.FrontendSkin(nil)
        gsa1.FrontendClose()
    end
    gsa1.Destroy(id)
end
-- the Super rule of beta 1b: no skin is Super capable (beta 1c builds it)
local sid, serr = gsa1.Create(0, Vector(0, 200, 8), 0, nil, nil, { create_flags = S.CREATE_SKIN + S.CREATE_SUPER_CAPABLE, super_flags = S.GENERAL or 0, skin = desc({}) })
check(sid == nil, "beta 1b: a file skin with CREATE_SUPER_CAPABLE and GENERAL is refused (%s): Super Sonic on custom skins is beta 1c", tostring(serr))
if type(sid) == "number" then gsa1.Destroy(sid) end
rok, rwhy = gsa1.SkinRelease(ID)
check(rok == true, "GM1 SkinRelease once nothing wears it: %s %s", tostring(rok), tostring(rwhy or ""))
rok, rwhy, rcode = gsa1.SkinRelease(ID)
check(rok == false and rcode == "not_found", "GM1 SkinRelease again: false, %s (%s)", tostring(rwhy), tostring(rcode))

-- ---- GM1p: pictures from a made PVMX and a made index.txt folder ----------------------------------------------------------------------------------------------
local P0, RGBA0 = png(8, 4, function(x, y) return (x * 30) % 256, (y * 60) % 256, 200, 255 end)
local P1, RGBA1 = png(4, 4, function(x, y) return 10, 250, (x + y) * 20, 255 end)
local P3, RGBA3 = png(16, 8, function(x, y) return (x * 13) % 256, 99, (y * 31) % 256, 255 end)
local PACK = pvmx({ { gbix = 5000, name = "aa", w = 8, h = 4, data = P0 }, { gbix = 5001, name = "bb", w = 4, h = 4, data = P1 } })
local ID2 = "file:sonic/gm1pics#00000002"
local function pdesc(pics)
    return { source = "file", id = ID2, base_kind = 0, upgrade_compat = 3, glow_inflate = 0.30, files = FILES, pics = pics, missing = "checker", pic_max = 1024 }
end
ok, rep = gsa1.SkinPreload(pdesc({ { kind = "archive", set = "base", number = 0, group = 0, name = "textures/SONIC.pvmx", data = PACK, file_size = #PACK } }))
local A2 = rep and rep.archive
check(ok == true and type(A2) == "number", "GM1p gsa1.SkinPreload with a made PVMX of 2 PNG entries named for Sonic's set: archive %s %s", tostring(A2), tostring(rep and rep.reason))
local src = rep and rep.sources and rep.sources[1] or {}
check(rep and rep.num_srcs == 1 and src.name == "textures/SONIC.pvmx" and src.kind == "archive" and src.set == "base" and (src.how == "named" or src.how == "chosen") and src.entries == 2,
    "GM1p the sources: %s %s, set %s, how %s, %s entries", tostring(src.name), tostring(src.kind), tostring(src.set), tostring(src.how), tostring(src.entries))
local function pic_rows(r)
    local t = {}
    for _, p in ipairs(type(r) == "table" and type(r.pictures) == "table" and r.pictures or {}) do t[#t + 1] = p.number .. ":" .. p.status .. ":" .. p.fill .. ":" .. p.format end
    return concat(t, " ")
end
check(pic_rows(rep) == "0:ok:picture:png 1:ok:picture:png 2:no entry:checker: 3:no entry:checker:", "GM1p the pictures: %s", pic_rows(rep))
local t0, t1 = gsa1.Texture(0, 0, A2), gsa1.Texture(0, 1, A2)
check(type(t0) == "table" and t0.w == 8 and t0.h == 4 and runs_rgba(t0) == RGBA0 and type(t1) == "table" and runs_rgba(t1) == RGBA1,
    "GM1p gsa1.Texture of positions 0 and 1: runs that decode back to the builder's RGBA exactly (8 x 4, 4 x 4)")
check(checker_ok(gsa1.Texture(0, 2, A2)) and checker_ok(gsa1.Texture(0, 3, A2)), "GM1p positions 2 and 3 (the pack has 2 entries): the checkerboard")
local G2 = rep and rep.generation
-- the pictures again, in place: an index.txt folder of numbers 0, 1 and 3 (line 2's file is not there: no row for it)
ok, rep = gsa1.SkinPictures(pdesc({
    { kind = "picture", set = "base", number = 0, group = 1, gbix = 7000, name = "textures/SONIC/0.png", data = P1, file_size = #P1 },
    { kind = "picture", set = "base", number = 1, group = 1, gbix = 7001, name = "textures/SONIC/1.png", data = P0, file_size = #P0 },
    { kind = "picture", set = "base", number = 3, group = 1, gbix = 7003, name = "textures/SONIC/3.png", data = P3, file_size = #P3 } }))
check(ok == true and rep and rep.archive == A2 and rep.generation == (G2 or 0) + 1, "GM1p gsa1.SkinPictures: the same archive %s, generation %s -> %s", tostring(rep and rep.archive),
    tostring(G2), tostring(rep and rep.generation))
check(pic_rows(rep) == "0:ok:picture:png 1:ok:picture:png 2:no entry:checker: 3:ok:picture:png", "GM1p after the re-make: %s", pic_rows(rep))
local q0, q3 = gsa1.Texture(0, 0, A2), gsa1.Texture(0, 3, A2)
check(type(q0) == "table" and runs_rgba(q0) == RGBA1 and type(q3) == "table" and q3.w == 16 and q3.h == 8 and runs_rgba(q3) == RGBA3 and checker_ok(gsa1.Texture(0, 2, A2)),
    "GM1p the re-made positions: 0 is the folder's 0.png, 3 its 3.png (16 x 8), 2 the checkerboard")
local stok, stline = gsa1.SkinPicSelfTest()
check(stok == true and string.find(tostring(stline), "PNG ok", 1, true) ~= nil, "GM1p gsa1.SkinPicSelfTest(): %s, \"%s\"", tostring(stok), tostring(stline))
gsa1.SkinRelease(ID2)
-- [RS2.4] 65 sources: the true count, 64 rows
local many = {}
for i = 1, 65 do many[i] = { kind = "picture", set = "auto", number = i % 8, group = i, gbix = 9000 + i, name = string.format("textures/g%02d/0.png", i), data = P1, file_size = #P1 } end
ok, rep = gsa1.SkinCheck(pdesc(many))
check(rep and rep.num_srcs == 65 and type(rep.sources) == "table" and #rep.sources == 64 and rep.sources_more == 1, "RS2.4 65 picture sources: num_srcs %s, %s rows, %s more not listed",
    tostring(rep and rep.num_srcs), tostring(rep and rep.sources and #rep.sources), tostring(rep and rep.sources_more))

-- ---- MLT3: a Mod Loader data INI's items (labels by their place in the text), the votes ---------------------------------------------------------------------
local BODY_A = sa1mdl(body_fig({ { node = 0, text = "qa" }, { node = 10, text = "qb" } }))
local BODY_B = sa1mdl(body_fig({ { node = 0, text = "qc" }, { node = 10, text = "qd" } }))
local text = "qa\nqc\nqd\nqz\n"
local function item(kind, idx, at, len) return { kind = kind, index = idx, at = at, len = len } end
local ID3 = "file:sonic/mlt3#00000003"
local two = { { name = "models/a_one.sa1mdl", data = BODY_A }, { name = "models/b_two.sa1mdl", data = BODY_B } }
local items = { text = text, item("object", 0, 1, 2), item("action", 1, 4, 2), item("action", 2, 4, 2), item("action", 3, 4, 2), item("object", 4, 7, 2), item("object", 5, 10, 2) }
ok, rep = gsa1.SkinCheck({ source = "file", id = ID3, base_kind = 0, upgrade_compat = 3, files = two, items = items })
local it = rep and rep.items or {}
check(ok == true and #it == 6 and it[1].file == 1 and it[1].found == "node" and it[2].file == 2 and it[2].found == "node" and it[5].file == 2 and it[5].node == 10 and it[6].file == 0
    and it[6].found == "none", "MLT3 the items: %s", (function()
        local w = {}
        for _, x in ipairs(it) do w[#w + 1] = tostring(x.file) .. "/" .. tostring(x.found) .. "/" .. tostring(x.node) end
        return concat(w, " ")
    end)())
check(rep and rep.items_found == 5 and rep.items_missing == 1, "MLT3 items_found %s, items_missing %s", tostring(rep and rep.items_found), tostring(rep and rep.items_missing))
local ra, rb = rep and rep.files[1] or {}, rep and rep.files[2] or {}
check(rb.role == "body" and ra.role ~= "body" and rb.votes and rb.votes.action == 3 and rb.told == "host", "MLT3 two body-shaped files the measure cannot tell: the second (3 action items) is the BODY "
    .. "(%s / %s, told by %s; the first %s)", tostring(rb.role), tostring(rb.votes and rb.votes.action), tostring(rb.told), tostring(ra.role))
ok, rep = gsa1.SkinCheck({ source = "file", id = ID3, base_kind = 0, upgrade_compat = 3, files = two })
check(ok == true and rep.files[1].role == "body" and rep.files[1].told == "order", "MLT3 no items: the host's order (%s, told by %s)", tostring(rep.files[1].role), tostring(rep.files[1].told))
local bad1 = { text = string.rep("l", 300), item("object", 0, 1, 256) }
local b1ok, b1why = gsa1.SkinCheck({ source = "file", id = ID3, files = two, items = bad1 })
local many_items = { text = text }
for i = 1, 4097 do many_items[i] = item("object", i % 7, 1, 2) end
local b2ok, b2why = gsa1.SkinCheck({ source = "file", id = ID3, files = two, items = many_items })
local b3ok, b3why = gsa1.SkinCheck({ source = "file", id = ID3, files = two, items = "qa" })
check(b1ok == false and type(b1why) == "string" and b2ok == false and type(b2why) == "string" and b3ok == false and type(b3why) == "string",
    "MLT3 a 256-byte label (%s), 4,097 items (%s), items not a table (%s): each false and a line", tostring(b1why), tostring(b2why), tostring(b3why))

-- ---- GM1-K: a desc from the addon's own K.DescOf (feat/sh_skins.lua's file branch, K.FileDesc) with the three keys --------------------------------------------
GSA1 = { CHARACTERS = { { kind = 0, name = "sonic", title = "Sonic" } } }
for _, f in ipairs({ "sh_skinsini.lua", "sh_skins.lua" }) do
    local chunkf, lerr = host_load(host_read(HOST.addon_lua .. "/gsa1/feat/" .. f) or "", f)
    if check(chunkf ~= nil, "the addon's feat/%s loads in this LuaJIT (%s)", f, tostring(lerr or "")) then chunkf() end
end
local K = GSA1.Skins
if K and K.DescOf then
    local e = { source = "file", identity = "file:sonic/gm1k#00000004", base_kind = 0, ini_upgrades = "none", glow_color = "7f00ff", trail_color = "00ffcc", custom = true }
    local d = K.DescOf(e, { files = FILES })
    check(d.source == "file" and d.id == e.identity and math.abs((d.glow_r or 0) - 127 / 255) < 1e-6 and (d.trail_g or 0) > 0.7 and d.upgrade_compat == 0,
        "GM1-K K.DescOf of a custom entry: source file, id, glow_r %.3f, trail_g %.3f, upgrade_compat %s", d.glow_r or -1, d.trail_g or -1, tostring(d.upgrade_compat))
    ok, rep = gsa1.SkinCheck(d)
    check(ok == true, "GM1-K gsa1.SkinCheck takes it (%s)", tostring(rep and rep.reason))
    d.glow_r = 2
    local gok, gwhy = gsa1.SkinCheck(d)
    check(gok == false and type(gwhy) == "string" and string.find(gwhy, "0 to 1", 1, true) ~= nil, "GM1-K glow_r = 2: false and \"%s\"", tostring(gwhy))
end
check(gsa1.SkinHeld() == 0, "the module holds no byte of a file after all of it (SkinHeld 0)")
-- THE MEASURE that the module keeps no byte of a file (r1b-fix-module; r1b-verify-module's fail 8: SkinHeld is 0 between calls by construction, so it
-- cannot see a kept copy): the process's private bytes over 32 checks of a 4 MiB file of this test's own bytes grow by far less than the 128 MiB handed
if host_private_bytes and host_private_bytes() > 0 then
    local PAD = string.rep("\0\1\2\3", 1024 * 1024)
    local FP = { FILES[1], FILES[2], { name = "models/c_pad.sa1mdl", data = PAD } }
    for _ = 1, 4 do gsa1.SkinCheck(desc({ files = FP })) end
    collectgarbage("collect")
    local b0 = host_private_bytes()
    local answered = 0
    for _ = 1, 32 do
        local okp, repp = gsa1.SkinCheck(desc({ files = FP }))
        if okp ~= nil and type(repp) == "table" then answered = answered + 1 end
    end
    collectgarbage("collect")
    local b1 = host_private_bytes()
    local grew = (b1 - b0) / 1048576
    check(answered == 32 and grew < 16, "the module keeps no byte of a file: private bytes %.1f MiB before 32 checks of a 4 MiB file, %.1f MiB after (%+.1f MiB; "
        .. "128 MiB handed; %d answered) and SkinHeld %s", b0 / 1048576, b1 / 1048576, grew, answered, tostring(gsa1.SkinHeld()))
end
return checks, fails
