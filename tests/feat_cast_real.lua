-- feat_cast_real.lua: run by feat_cast_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open through
-- tests/luajit_base.hpp); never by lua_host with tests/lua_mock.lua. 1.0.0-beta2, lane b2-p2-module (sadc docs/research/gsa1_100_photo.md 4.5, 4.12,
-- 6.2, 8.2; gsa1_100_b2.md 4.2). Globals from the test: HOST = { gdi, skins (the addon's feat/sh_skins.lua), bsp (gm_construct, read only), dump,
-- against, native (the recording fake of the game's mesh is installed: host_native_reset / host_native_take), other_module (--module) },
-- host_write, host_read, host_load, host_sleep, host_flat_floor, host_writefile, Vector, Angle. Returns checks, fails.
-- EVERY animation file and model here is made by this script from numbers (photo 6.2's layout; a body of Sonic's parent list): no byte of a game,
-- of a mod or of Meme Maker 2's sample. The sections:
--   C0 the feature: gsa1.FEATURES.cast 1, its eight functions, gsa1.CAST; bad arguments answered nil, message, code (never a Lua error)
--   C1 identity when unset: Sonic, Metal Sonic, Mecha Sonic and a file skin, every batch's emitted stream byte for byte the same before a transform was
--      ever set and after one was set and cleared (--dump / --against: the same streams against another build's, S-GOLD on the module side)
--   C2 the transform on the real gsa1.PrepareView / EmitBatch: every vertex root + scale x turn(yaw) x (p - root) + offset, normals turned; camera-
--      relative; gsa1.CastDrawBounds; C3 the native path: gsa1.DrawBatchNative into the fake: the same moved positions bit for bit
--   C4 animation files: gsa1.MotionLoad of made-up files (types 3 and 7, 73 and 68 parts), MotionInfo, MotionFits, refusals with libsa1's sentences
--   C5 a three-step gsa1.EmoteQueue (a row, the made-up file, a looping row) on a real world: the queue goes through its three steps, no fault;
--      33 steps, a loop before the end, APPEND with nothing playing refused; MotionFree busy while a world holds it
--   C6 gsa1.SetSilent on the real mixer path (the sound banks open): a silent jump's one-shots never reach the mixer (gsa1.AudioStatus().events),
--      its events still reach Lua (gsa1.PollEvents); off: they do
--   C7 the module's self-check lines in gsa1.PollLog
--   NC negative controls: the script's own checks fail on data they must reject (an untransformed stream against the transform, a moved one
--      against the identity)
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
local band = bit.band
local schar, concat, floor = string.char, table.concat, math.floor

check(type(gsa1) == "table" and type(gsa1.Create) == "function", "gsa1 in Garry's Mod's LuaJIT %s: the module %s's own functions", tostring(jit and jit.version),
    tostring(gsa1 and gsa1.VERSION))
local F = gsa1.FEATURES or {}
local HAS = F.cast == 1
check(HAS, "gsa1.FEATURES.cast = %s (1: this module has photo mode's cast calls)", tostring(F.cast))
local NAMES = { "MotionLoad", "MotionInfo", "MotionFits", "MotionFree", "EmoteQueue", "CastDrawTransform", "CastDrawBounds", "SetSilent" }
if HAS then
    local all = true
    for _, n in ipairs(NAMES) do all = all and type(gsa1[n]) == "function" end
    check(all, "gsa1.%s: the module's functions", concat(NAMES, ", "))
    local K = gsa1.CAST or {}
    check(K.MAX_STEPS == 32 and K.APPEND == 0x40 and K.SCALE_MIN == 0.25 and K.SCALE_MAX == 4 and K.OFFSET_MAX == 65536 and K.MOTION_MAX_FILE == 16777216
        and K.SILENT_KEEPS_LOOPS == true, "gsa1.CAST: MAX_STEPS %s, APPEND %s, SCALE %s .. %s, OFFSET_MAX %s, MOTION_MAX_FILE %s, MOTION %s, SILENT_KEEPS_LOOPS %s",
        tostring(K.MAX_STEPS), tostring(K.APPEND), tostring(K.SCALE_MIN), tostring(K.SCALE_MAX), tostring(K.OFFSET_MAX), tostring(K.MOTION_MAX_FILE), tostring(K.MOTION),
        tostring(K.SILENT_KEEPS_LOOPS))
    -- bad arguments: nil (or false), a message, a code; never a Lua error
    local bad = {
        { "MotionLoad", {} }, { "MotionLoad", { 5 } }, { "MotionLoad", { "SAANIM" } }, { "MotionLoad", { string.rep("x", 40), 7 } }, { "MotionLoad", { string.rep("x", 40), "n", 45 } },
        { "MotionInfo", { 0 } }, { "MotionInfo", { 1.5 } }, { "MotionFits", { 1, 9 } }, { "MotionFits", { "a", 0 } }, { "MotionFree", { -1 } },
        { "EmoteQueue", { 1, "steps" } }, { "EmoteQueue", { 1, {} } }, { "EmoteQueue", { 1, { { src = "row", index = 3 } }, 0x8000 } },
        { "EmoteQueue", { 1, { { src = "row", index = 3 } }, 0, 121 } }, { "EmoteQueue", { 1, { { src = "row", index = 3 } }, 0, -1, 45 } },
        { "CastDrawTransform", { "x" } }, { "CastDrawTransform", { 1, 0, 0 } }, { "CastDrawTransform", { 1, 0, 0, 0, 0, 5 } },
        { "CastDrawTransform", { 1, 1e6, 0, 0 } }, { "CastDrawTransform", { 1, 0 / 0, 0, 0 } }, { "SetSilent", { 1, "yes" } }, { "SetSilent", { 1 } },
    }
    local answered, codes = 0, {}
    for _, b in ipairs(bad) do
        local ok, r1, r2, r3 = pcall(gsa1[b[1]], unpack(b[2]))
        if ok and not r1 and type(r2) == "string" and r3 == "bad_argument" then answered = answered + 1 else codes[#codes + 1] = b[1] .. ":" .. tostring(r3) end
    end
    check(answered == #bad, "C0 bad arguments: %d of %d answered nil, message, \"bad_argument\" with no Lua error%s", answered, #bad,
        #codes > 0 and (" (not: " .. concat(codes, ", ") .. ")") or "")
    local nc = { gsa1.CastDrawTransform(424242, 1, 2, 3) }
    local ns = { gsa1.SetSilent(424242, true) }
    local nq = { gsa1.EmoteQueue(424242, { { src = "row", index = 3 } }) }
    check(nc[1] == nil and nc[3] == "not_found" and ns[1] == nil and ns[3] == "not_found" and nq[1] == nil and gsa1.CastDrawBounds(424242) == nil,
        "C0 no such character: CastDrawTransform %s, SetSilent %s, EmoteQueue %s; CastDrawBounds nil", tostring(nc[3]), tostring(ns[3]), tostring(nq[3]))
end
if (HOST.gdi or "") == "" then
    info("no disc (--gdi / SA1_TEST_GDI): the behaviour part is not run here")
    return checks, fails
end

-- ---- the disc ----------------------------------------------------------------------------------------------------------------------------------------
gsa1.Init()
local st, smsg = "loading", ""
for _ = 1, 120000 do
    st, smsg = gsa1.InitPoll()
    if st ~= "loading" then break end
    host_sleep(1)
end
if not check(st == "ready", "the disc through gsa1.Init / InitPoll: %s %s", tostring(st), tostring(smsg)) then return checks, fails end

-- ---- builders (this script's own numbers) ------------------------------------------------------------------------------------------------------------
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

-- a made-up .saanim in photo 6.2's layout (MEASURED there): "SAANIM", 0, version; the motion's offset, the metadata's offset, the parts; the key lists from
-- byte 20; the per-node table; the motion (mdata, frames, type, inp_fn); DESC and END. Every node a rotation list of 2..3 keys from frame 0 to the last
-- (32-bit angles, 65536 a turn, small numbers of this script), the root a position list, type 7 a scale list of 1.0
local function saanim(spec)
    spec = spec or {}
    local parts, frames, typ = spec.parts or 73, spec.frames or 20, spec.type or 3
    local ch = typ == 7 and 3 or 2
    local lists, at, entries = {}, 20, {}
    local function list(keys, int)
        local off, b = at, {}
        for _, k in ipairs(keys) do
            b[#b + 1] = u32(k[1])
            for i = 2, 4 do b[#b + 1] = int and u32(k[i] % 4294967296) or f32(k[i]) end
        end
        lists[#lists + 1] = concat(b)
        at = at + #keys * 16
        return off, #keys
    end
    local mid = floor((frames - 1) / 2)
    for node = 0, parts - 1 do
        local e = { o = {}, c = {} }
        if node == 0 then
            e.o[1], e.c[1] = list({ { 0, 0, 0, 0 }, { frames - 1, 0, 0.5, 0 } })
        else
            e.o[1], e.c[1] = 0, 0
        end
        local function ang(k) return ((node * 37 + k * 211) % 1024) - 512 end
        local keys = { { 0, ang(0), ang(1), ang(2) } }
        if mid > 0 and mid < frames - 1 then keys[#keys + 1] = { mid, ang(3), ang(4), ang(5) } end
        keys[#keys + 1] = { frames - 1, ang(6), ang(7), ang(8) }
        e.o[2], e.c[2] = list(keys, true)
        if ch == 3 then e.o[3], e.c[3] = list({ { 0, 1, 1, 1 }, { frames - 1, 1, 1, 1 } }) end
        entries[#entries + 1] = e
    end
    local mdata = at
    local tb = {}
    for _, e in ipairs(entries) do
        for i = 1, ch do tb[#tb + 1] = u32(e.o[i]) end
        for i = 1, ch do tb[#tb + 1] = u32(e.c[i]) end
    end
    local tbs = concat(tb)
    at = at + #tbs
    local pad = (4 - at % 4) % 4
    at = at + pad
    local motion = at
    local mot = u32(mdata) .. u32(frames) .. u16(typ) .. u16(ch)
    local desc = spec.desc or "b2-p2-module made-up motion"
    local dpad = (4 - (#desc + 1) % 4) % 4
    local meta = "DESC" .. u32(#desc + 1 + dpad) .. desc .. "\0" .. string.rep("\0", dpad) .. "END\0" .. u32(0)
    local head = "SAANIM\0" .. schar(spec.version or 2) .. u32(motion) .. u32(motion + 12) .. u32(parts)
    return head .. concat(lists) .. tbs .. string.rep("\0", pad) .. mot .. meta
end

-- a .sa1mdl body of Sonic's parent list (the builder of tests/feat_skinmodel_real.lua, this project's own test; body only): 16 boxes, made-up offsets
local function buf()
    local b = { parts = {}, n = 0 }
    function b.take(s) local o = b.n b.parts[#b.parts + 1] = s b.n = b.n + #s return o end
    function b.align(a) local r = b.n % a if r ~= 0 then b.take(string.rep("\0", a - r)) end end
    return b
end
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
        local mats = b.take(u32(0xFFFFFFFF) .. u32(0) .. f32(10) .. u32(md.tex) .. u32(0x00200000))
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
local SONIC_PARENTS = { -1, 0, 1, 1, 3, 3, 1, 1, 7, 8, 1, 1, 11, 12, 12, 14, 15, 15, 12, 18, 19, 19, 12, 22, 1, 24, 25, 26, 27, 27, 27, 30, 30, 26, 25, 1, 35, 36, 37,
                        38, 38, 38, 41, 41, 37, 36, 1, 46, 47, 48, 49, 49, 49, 52, 48, 47, 1, 56, 57, 58, 59, 59, 59, 62, 58, 57, 1, 66, 67, 67, 1, 70, 71 }
local MESHED = { [10] = 0, [17] = 0, [21] = 0, [22] = 1, [23] = 1, [29] = 0, [30] = 0, [31] = 2, [32] = 0, [33] = 0, [34] = 0, [40] = 1, [41] = 0, [42] = 0, [43] = 1, [44] = 2 }
local function box(tex, s)
    s = s or 0.15
    return { pts = { -s, -s, -s, s, -s, -s, s, s, -s, -s, s, -s, -s, -s, s, s, -s, s, s, s, s, -s, s, s },
             tris = { 0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6, 0, 4, 5, 0, 5, 1, 1, 5, 6, 1, 6, 2, 2, 6, 7, 2, 7, 3, 3, 7, 4, 3, 4, 0 }, tex = tex }
end
local function body_fig()
    local fig = { nodes = {}, models = {} }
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

-- ---- the mesh library EmitBatch streams into ---------------------------------------------------------------------------------------------------------
local CAP = { n = 0 }
local cur = {}
local function reset_cur() cur.x, cur.y, cur.z, cur.nx, cur.ny, cur.nz, cur.u, cur.v, cur.r, cur.g, cur.b, cur.a = 0, 0, 0, false, 0, 0, false, 0, 0, 0, 0, 0 end
reset_cur()
mesh = {
    Begin = function() end, End = function() end,
    Position = function(p) cur.x, cur.y, cur.z = p.x, p.y, p.z end,
    Normal = function(n) cur.nx, cur.ny, cur.nz = n.x, n.y, n.z end,
    TexCoord = function(_, u, v) cur.u, cur.v = u, v end,
    Color = function(r, g, b, a) cur.r, cur.g, cur.b, cur.a = r, g, b, a end,
    AdvanceVertex = function()
        local n = CAP.n + 1
        CAP.n = n
        CAP[n] = { cur.x, cur.y, cur.z, cur.nx, cur.ny, cur.nz, cur.u, cur.v, cur.r, cur.g, cur.b, cur.a }
        reset_cur()
    end,
}
local function vstr(q)
    local nrm = q[4] and string.format("%.17g %.17g %.17g", q[4], q[5], q[6]) or "-"
    local uv = q[7] and string.format("%.17g %.17g", q[7], q[8]) or "-"
    return string.format("%.17g %.17g %.17g|%s|%s|%d %d %d %d", q[1], q[2], q[3], nrm, uv, q[9], q[10], q[11], q[12])
end
local function hash(s)
    local h1, h2 = 7, 11
    local byte = string.byte
    for i = 1, #s, 48 do
        local t = { byte(s, i, math.min(#s, i + 47)) }
        for k = 1, #t do
            h1 = (h1 * 31 + t[k]) % 2147483629
            h2 = (h2 * 37 + t[k]) % 2147483587
        end
    end
    return string.format("%08x%08x", h1, h2)
end
-- every batch of a character for one eye: { [b] = { key, verts = {{...}}, text } }
local EYE_OFF, RIGHT, UP = { 180, -60, 50 }, Vector(0.31622777, 0.9486833, 0), Vector(0, 0, 1)
local function stream(id, x, y, z, origin)
    local B = {}
    gsa1.Batches(id, B)
    local eye = Vector(x + EYE_OFF[1], y + EYE_OFF[2], z + EYE_OFF[3])
    if origin then
        gsa1.PrepareView(id, eye, RIGHT, UP, false, true, 2, true, nil, nil, nil, origin)
    else
        gsa1.PrepareView(id, eye, RIGHT, UP)
    end
    local out = { count = B.count or 0 }
    for b = 1, B.count or 0 do
        CAP.n = 0
        local nv = gsa1.EmitBatch(id, b)
        local verts, parts = {}, {}
        for q = 1, CAP.n do
            verts[q] = CAP[q]
            parts[q] = vstr(CAP[q])
        end
        local text = concat(parts, "\n")
        out[b] = { key = B[b].key, tris = B[b].tris, emitted = nv, verts = verts, text = text, h = hash(text), pass = B[b].pass, flags = B[b].flags }
    end
    return out
end
local function same_stream(a, b)
    if a.count ~= b.count then return false, "batch count " .. a.count .. " / " .. b.count end
    for i = 1, a.count do
        if a[i].key ~= b[i].key or a[i].text ~= b[i].text then return false, "batch " .. i .. " (" .. tostring(a[i].key) .. ")" end
    end
    return true
end
local function nverts(s)
    local n = 0
    for i = 1, s.count do n = n + #s[i].verts end
    return n
end

-- ---- the world: gm_construct for the comparison scenes when it is there (the same in another module's run), then a flat floor ---------------------------
local map = (HOST.bsp or "") ~= "" and host_read(HOST.bsp) or nil
local function le32(s, o) local a, b, c, d = string.byte(s, o + 1, o + 4) return a + 256 * b + 65536 * c + 16777216 * d end
local SPAWN = { 0, 0, 8 }
local on_map = false
if map then
    local ents = string.sub(map, le32(map, 8) + 1, le32(map, 8) + le32(map, 12))
    for blk in string.gmatch(ents, "%b{}") do
        if string.find(blk, '"classname"%s*"info_player_start"') then
            local x, y, z = string.match(blk, '"origin"%s*"([%-%d%.]+) ([%-%d%.]+) ([%-%d%.]+)"')
            if x then SPAWN = { tonumber(x), tonumber(y), tonumber(z) + 16 } break end
        end
    end
    local wok, wmsg = gsa1.WorldLoadData(map, "gm_construct")
    on_map = wok == true
    info("the comparison scenes' world: gm_construct %s %s", tostring(wok), tostring(wmsg or ""))
end
map = nil
if not on_map then
    local fok, fmsg = host_flat_floor()
    check(fok, "a flat SOLID floor for the comparison scenes (%s)", tostring(fmsg))
end
local function at(dx, dy) return Vector(SPAWN[1] + (dx or 0), SPAWN[2] + (dy or 0), SPAWN[3]) end

GSA1 = { CHARACTERS = { { kind = 0, name = "sonic", title = "Sonic" } } }
local chunk, lerr = host_load(host_read(HOST.skins) or "", "sh_skins.lua")
if not check(chunk ~= nil, "the addon's feat/sh_skins.lua loads (%s)", tostring(lerr)) then return checks, fails end
chunk()
local K = GSA1.Skins
local METAL, MECHA = K and K.SKINS.metalsonic, K and K.SKINS.mechasonic
check(METAL and MECHA, "its registry has Metal Sonic and Mecha Sonic")
local S = gsa1.SUPER or {}

-- the file skin from numbers
local FID = "file:sonic/b2castident#00000001"
local FDESC = { source = "file", id = FID, base_kind = 0, upgrade_compat = 3, glow_inflate = 0.30 }
local fskin = false
if gsa1.SkinPreload then
    local pd = {}
    for k, v in pairs(FDESC) do pd[k] = v end
    pd.files = { { name = "models/a_body.sa1mdl", data = sa1mdl(body_fig()) } }
    local pok, prep = gsa1.SkinPreload(pd)
    fskin = pok == true
    check(fskin, "a file skin made from numbers (a body of Sonic's parent list): gsa1.SkinPreload %s %s", tostring(pok),
        tostring(type(prep) == "table" and (prep.reason or prep.fault) or prep))
end

-- ---- C1: identity when unset ---------------------------------------------------------------------------------------------------------------------------
local SCENES = { { "Sonic", nil }, { "Metal Sonic", METAL }, { "Mecha Sonic", MECHA }, { "a file skin", "file" } }
local DUMP = {}
local ident_ok, ident_n = 0, 0
for si, sc in ipairs(SCENES) do
    local ex = nil
    if sc[2] == "file" then
        ex = fskin and { create_flags = S.CREATE_SKIN, skin = FDESC } or false
    elseif sc[2] then
        ex = K.ExtrasFor(sc[2], gsa1.SUPER)
    end
    if ex ~= false then
        local id, cerr = gsa1.Create(0, at(0, 120 * si), 0, nil, nil, ex)
        if check(type(id) == "number" and id > 0, "C1 %s: gsa1.Create = %s %s", sc[1], tostring(id), cerr and tostring(cerr) or "") then
            local frames = 0
            for pn = 1, 70 do
                gsa1.Tick(id, 0, pn > 30 and pn <= 50 and 1 or 0, 0, (pn == 55) and gsa1.BUTTON_JUMP or 0, 1 / 30)
                if pn == 40 or pn == 58 or pn == 70 then
                    local gen, bgen, x, y, z = gsa1.Render(id, 1)
                    if gen then
                        local a = stream(id, x, y, z)
                        for b = 1, a.count do DUMP[#DUMP + 1] = string.format("%s\t%d\t%d\t%s\t%d\t%s", sc[1], pn, b, tostring(a[b].key), #a[b].verts, a[b].h) end
                        if HAS then
                            local o1 = gsa1.CastDrawTransform(id, 37.5, -12.25, 8, 33, 1.75)
                            local moved = stream(id, x, y, z)
                            local o2 = gsa1.CastDrawTransform(id)
                            local back = stream(id, x, y, z)
                            local same1, why1 = same_stream(a, back)
                            local moved_differs = not same_stream(a, moved)
                            ident_n = ident_n + 1
                            if o1 and o2 and same1 and moved_differs then ident_ok = ident_ok + 1
                            else info("C1 %s pair %d: set %s, clear %s, back the same %s (%s), moved differs %s", sc[1], pn, tostring(o1), tostring(o2), tostring(same1),
                                tostring(why1), tostring(moved_differs)) end
                        end
                        frames = frames + 1
                    end
                end
            end
            gsa1.Destroy(id)
        end
    end
end
if HAS then
    check(ident_n >= 12 and ident_ok == ident_n, "C1 IDENTITY WHEN UNSET: Sonic, Metal Sonic, Mecha Sonic and a file skin at 3 moments each: every batch's stream "
        .. "(positions, normals, UVs, colours) byte for byte the same after a transform was set and cleared, and different while it was set (%d of %d)", ident_ok, ident_n)
end
if (HOST.dump or "") ~= "" then
    check(host_writefile(HOST.dump, concat(DUMP, "\n") .. "\n"), "--dump: %d batch lines written to %s", #DUMP, HOST.dump)
end
if (HOST.against or "") ~= "" then
    local other = host_read(HOST.against)
    if check(other ~= nil, "--against %s read", HOST.against) then
        local theirs, nt = {}, 0
        for line in string.gmatch(other, "[^\n]+") do
            local sc, pn, b, key, nv, h = string.match(line, "^(.-)\t(%d+)\t(%d+)\t(.-)\t(%d+)\t(%x+)$")
            if sc then theirs[sc .. "/" .. pn .. "/" .. b] = { key = key, nv = tonumber(nv), h = h } nt = nt + 1 end
        end
        local gold, gold_same, fs, fs_same = 0, 0, 0, 0
        local first = nil
        for _, line in ipairs(DUMP) do
            local sc, pn, b, key, nv, h = string.match(line, "^(.-)\t(%d+)\t(%d+)\t(.-)\t(%d+)\t(%x+)$")
            local t = theirs[sc .. "/" .. pn .. "/" .. b]
            local same = t ~= nil and t.key == key and t.nv == tonumber(nv) and t.h == h
            if sc == "a file skin" then
                fs, fs_same = fs + 1, fs_same + (same and 1 or 0)
            else
                gold, gold_same = gold + 1, gold_same + (same and 1 or 0)
                if not same and not first then first = line end
            end
        end
        check(gold > 0 and gold_same == gold and nt == #DUMP, "C1 --against: plain Sonic's, Metal's and Mecha's batches byte for byte the other build's (%d of %d; %d lines there, %d here)%s",
            gold_same, gold, nt, #DUMP, first and (", first different: " .. first) or "")
        info("C1 --against: the file skin's batches the same in %d of %d (information only: beta 1c's lanes change file skins on purpose)", fs_same, fs)
    end
end
if not HAS then
    info("no feature cast: the rest needs it (this is the negative control's run when --module names a module without it)")
    return checks, fails
end

-- ---- C2 / C3: the transform on the real PrepareView, EmitBatch and the native path -------------------------------------------------------------------
if on_map then
    local fok, fmsg = host_flat_floor()
    check(fok or HOST.other_module, "a flat SOLID floor for the rest (%s)", tostring(fmsg))
end
local id = gsa1.Create(0, Vector(0, 0, 8), 0)
check(type(id) == "number" and id > 0, "C2 Sonic on the floor: id %s", tostring(id))
for pn = 1, 40 do gsa1.Tick(id, 0, pn > 10 and pn <= 25 and 1 or 0, 0, 0, 1 / 30) end
local gen, bgen, rx, ry, rz = gsa1.Render(id, 1)
local P0 = stream(id, rx, ry, rz)
local OX, OY, OZ, YAW, SC = 100, -50, 25, 90, 2
local tok, tgen = gsa1.CastDrawTransform(id, OX, OY, OZ, YAW, SC)
local P1 = stream(id, rx, ry, rz)
local c, s = math.cos(math.rad(YAW)), math.sin(math.rad(YAW))
local function moved_ok(a, m, ox, oy, oz, scale, O)
    -- every vertex of m is a's moved (positions within 0.02 HU of a double computation; normals turned within 1e-5, z equal)
    O = O or { 0, 0, 0 }
    local worst, nworst, n = 0, 0, 0
    for b = 1, a.count do
        local va, vm = a[b].verts, m[b].verts
        if #va ~= #vm then return false, 1e9, 1e9, n end
        for q = 1, #va do
            local p, r = va[q], vm[q]
            local qx, qy, qz = p[1] - rx, p[2] - ry, p[3] - rz
            local ex, ey, ez = rx + scale * (c * qx - s * qy) + ox - O[1], ry + scale * (s * qx + c * qy) + oy - O[2], rz + scale * qz + oz - O[3]
            worst = math.max(worst, math.abs(r[1] - ex), math.abs(r[2] - ey), math.abs(r[3] - ez))
            if p[4] and r[4] then
                nworst = math.max(nworst, math.abs(r[4] - (c * p[4] - s * p[5])), math.abs(r[5] - (s * p[4] + c * p[5])), math.abs(r[6] - p[6]))
            end
            n = n + 1
        end
    end
    return worst < 0.02 and nworst < 1e-5, worst, nworst, n
end
local m_ok, worst, nworst, nv1 = moved_ok(P0, P1, OX, OY, OZ, SC)
check(tok == true and type(tgen) == "number" and m_ok and nv1 > 100, "C2 gsa1.CastDrawTransform(id, 100, -50, 25, 90, 2) -> %s, gen %s: on the real PrepareView and EmitBatch "
    .. "every one of %d vertices is root + 2 x turn(90) x (p - root) + offset (worst %.4f HU), normals turned (worst %.2g)", tostring(tok), tostring(tgen), nv1, worst, nworst)
-- NC: the same check on the untransformed stream must fail
local nc1 = moved_ok(P0, P0, OX, OY, OZ, SC)
check(not nc1, "NC the transform check rejects the untransformed stream (as if the call were skipped): %s", tostring(nc1))
-- the box of what it wrote
local bv, bx0, by0, bz0, bx1, by1, bz1, bgen2 = gsa1.CastDrawBounds(id)
local lo, hi = { 1e30, 1e30, 1e30 }, { -1e30, -1e30, -1e30 }
for b = 1, P1.count do
    for _, q in ipairs(P1[b].verts) do
        for k = 1, 3 do lo[k], hi[k] = math.min(lo[k], q[k]), math.max(hi[k], q[k]) end
    end
end
check(bv == nverts(P1) and math.abs(bx0 - lo[1]) < 1e-3 and math.abs(by0 - lo[2]) < 1e-3 and math.abs(bz0 - lo[3]) < 1e-3 and math.abs(bx1 - hi[1]) < 1e-3
    and math.abs(by1 - hi[2]) < 1e-3 and math.abs(bz1 - hi[3]) < 1e-3 and bgen2 == tgen, "C2 gsa1.CastDrawBounds: %s vertices (%d emitted), box %.1f %.1f %.1f .. %.1f %.1f %.1f",
    tostring(bv), nverts(P1), bx0 or 0, by0 or 0, bz0 or 0, bx1 or 0, by1 or 0, bz1 or 0)
-- camera-relative (PrepareView's origin): the moved points less the origin
local ORG = Vector(rx - 7.5, ry + 3.25, rz - 1)
local P1r = stream(id, rx, ry, rz, ORG)
local r_ok, rworst = moved_ok(P0, P1r, OX, OY, OZ, SC, { ORG.x, ORG.y, ORG.z })
check(r_ok, "C2 camera-relative (PrepareView's origin): the moved points less the origin (worst %.4f HU)", rworst)
P1 = stream(id, rx, ry, rz)
-- C3: the native path
if HOST.native then
    local nb, nsame, nvs = 0, 0, 0
    local opened = false
    for b = 1, P1.count do
        host_native_reset()
        local ook = gsa1.NativeMeshOpen and gsa1.NativeMeshOpen()
        opened = opened or ook == true
        local n = gsa1.DrawBatchNative and gsa1.DrawBatchNative(id, b)
        local pos = host_native_take()
        nb = nb + 1
        local same = type(n) == "number" and pos ~= nil and #pos == 3 * #P1[b].verts
        for q = 1, same and #P1[b].verts or 0 do
            local v = P1[b].verts[q]
            if pos[3 * q - 2] ~= v[1] or pos[3 * q - 1] ~= v[2] or pos[3 * q] ~= v[3] then same = false break end
        end
        nsame = nsame + (same and 1 or 0)
        nvs = nvs + (type(n) == "number" and n or 0)
    end
    check(opened and nb > 0 and nsame == nb, "C3 THE NATIVE PATH: gsa1.DrawBatchNative into the recording fake of the game's mesh draws the moved positions bit for bit "
        .. "as EmitBatch (%d of %d batches, %d vertices)", nsame, nb, nvs)
    -- NC: against the untransformed stream the native positions differ
    host_native_reset()
    gsa1.NativeMeshOpen()
    gsa1.DrawBatchNative(id, 1)
    local pos = host_native_take() or {}
    local differs = P0[1] and pos[1] ~= nil and (pos[1] ~= P0[1].verts[1][1] or pos[2] ~= P0[1].verts[1][2] or pos[3] ~= P0[1].verts[1][3])
    check(differs, "NC the native stream is not the untransformed one")
else
    info("C3: this build has no native mesh path (the public build): the transform draws on the Lua mesh path (C2)")
end
local cok, cgen = gsa1.CastDrawTransform(id)
local P2 = stream(id, rx, ry, rz)
local back_same = same_stream(P0, P2)
check(cok == true and cgen == tgen + 1 and back_same and gsa1.CastDrawBounds(id) == nil, "C2 cleared: gen %s, the stream byte for byte the untransformed one, no box",
    tostring(cgen))
local nc2 = same_stream(P0, P1)
check(not nc2, "NC the identity check rejects the moved stream: %s", tostring(nc2))

-- ---- C4: animation files ------------------------------------------------------------------------------------------------------------------------------
local K2 = gsa1.CAST or {}
local FILE3 = saanim({ parts = 73, frames = 20, type = 3 })
local FILE7 = saanim({ parts = 73, frames = 12, type = 7, desc = "seven" })
local FILE68 = saanim({ parts = 68, frames = 16, type = 3 })
local mid, minfo, mcode = gsa1.MotionLoad(FILE3, "made-up 73.saanim")
local motion_ok = type(mid) == "number"
check(motion_ok and type(minfo) == "table" and minfo.parts == 73 and minfo.frames == 20 and minfo.type == 3 and minfo.desc == "b2-p2-module made-up motion"
    and minfo.name == "made-up 73.saanim" and math.abs((minfo.seconds or 0) - 20 / 60) < 1e-9 and minfo.curves == false,
    "C4 gsa1.MotionLoad of a made-up file (photo 6.2's layout, %d bytes, 73 parts, 20 frames, type 3): id %s, parts %s, frames %s, type %s, desc \"%s\", seconds %s %s",
    #FILE3, tostring(mid), tostring(minfo and minfo.parts or minfo), tostring(minfo and minfo.frames), tostring(minfo and minfo.type), tostring(minfo and minfo.desc),
    tostring(minfo and minfo.seconds), mcode and tostring(mcode) or "")
local m7, i7 = gsa1.MotionLoad(FILE7, "seven", 30)
check(type(m7) == "number" and type(i7) == "table" and i7.type == 7 and i7.frames == 12 and math.abs(i7.seconds - 12 / 30) < 1e-9 and i7.desc == "seven",
    "C4 a type-7 file at 30 frames a second: id %s, type %s, seconds %s", tostring(m7), tostring(i7 and i7.type or i7), tostring(i7 and i7.seconds))
local m68 = gsa1.MotionLoad(FILE68, "tails")
local inf = motion_ok and gsa1.MotionInfo(mid) or nil
check(type(inf) == "table" and inf.parts == 73 and inf.id == mid and inf.frames == 20, "C4 gsa1.MotionInfo(id): parts %s, frames %s", tostring(inf and inf.parts), tostring(inf and inf.frames))
local f0, w0 = gsa1.MotionFits(mid or 0, 0)
local f2, w2, c2 = gsa1.MotionFits(mid or 0, 2)
local ft, wt = gsa1.MotionFits(m68 or 0, 2)
check(f0 == true and type(w0) == "boolean" and f2 == nil and type(w2) == "string" and ft == true, "C4 MotionFits: Sonic (73) %s warn %s; Tails (68) %s \"%s\" %s; a 68-part file on Tails %s",
    tostring(f0), tostring(w0), tostring(f2), tostring(w2), tostring(c2), tostring(ft))
local refusals = {
    { "version 3", saanim({ version = 3 }), "version" },
    { "cut short", string.sub(FILE3, 1, 200), "" },
    { "not SAANIM", "XXXXXX" .. string.sub(FILE3, 7), "" },
    { "one frame", saanim({ frames = 1 }), "" },
}
local ref_ok, rtext = 0, {}
for _, r in ipairs(refusals) do
    local a1, a2, a3 = gsa1.MotionLoad(r[2], r[1])
    if a1 == nil and type(a2) == "string" and #a2 > 0 and (r[3] == "" or string.find(a2, r[3], 1, true)) and type(a3) == "string" then ref_ok = ref_ok + 1 end
    rtext[#rtext + 1] = r[1] .. ": \"" .. tostring(a2) .. "\" " .. tostring(a3)
end
check(ref_ok == #refusals, "C4 refusals with libsa1's sentence (%d of %d): %s", ref_ok, #refusals, concat(rtext, "; "))

-- ---- C5: a three-step EmoteQueue on a real world -----------------------------------------------------------------------------------------------------
local L0 = gsa1.EmoteList(0) or { n = 0 }
local once, loop = nil, nil
for i = 1, L0.n or 0 do
    local e = L0[i]
    if e.source == 0 and e.play == "once" and (e.frames or 0) >= 10 and (e.frames or 0) <= 120 and band(e.flags or 0, 0x1 + 0x8 + 0x10) == 0 and not once then once = e end
    if e.source == 0 and e.play == "loop" and (e.class == 0 or e.class == 1) and band(e.flags or 0, 0x1 + 0x8 + 0x10) == 0 and not loop then loop = e end
end
check(once ~= nil and loop ~= nil, "C5 from Sonic's own catalogue (gsa1.EmoteList): a once row %s (%s frames), a looping row %s", tostring(once and once.key), tostring(once and once.frames),
    tostring(loop and loop.key))
local qid = gsa1.Create(0, Vector(200, 0, 8), 90)
for _ = 1, 30 do gsa1.Tick(qid, 0, 0, 0, 0, 1 / 30) end
if once and loop and motion_ok then
    local steps = { { src = "row", index = once.index, play = "once" }, { src = "file", index = mid, play = "once", speed = 1, link = 4 },
                    { src = "row", index = loop.index, play = "loop" } }
    local qok, qwhy, qcode = gsa1.EmoteQueue(qid, steps, 0)
    check(qok == true, "C5 gsa1.EmoteQueue(Sonic, {row %s once, the made-up file, row %s loop}) -> %s %s %s", once.key, loop.key, tostring(qok), tostring(qwhy or ""), tostring(qcode or ""))
    local busy, bwhy, bcode = gsa1.MotionFree(mid)
    local seen, order = {}, {}
    local first_play, last_at, faulted = nil, nil, false
    local limit = 4 * ((once.frames or 60) + 20 + 60) + 120
    for pn = 1, limit do
        gsa1.Tick(qid, 0, 0, 0, 0, 1 / 30)
        local stt, key = gsa1.EmoteState(qid)
        local tag = (stt == 0 and "none") or tostring(key)
        if stt ~= 0 and not first_play then first_play = pn end
        if order[#order] ~= tag then order[#order + 1] = tag end
        seen[tag] = (seen[tag] or 0) + 1
        if key == loop.key and not last_at then last_at = pn end
        local gs = gsa1.GetState(qid)
        if type(gs) == "table" and gs.faulted then faulted = true end
        if last_at and pn > last_at + 30 then break end
    end
    -- the order of what EmoteState reported: the first row, then something that is neither row (the file), then the looping row
    local i1, i3 = nil, nil
    for i, t in ipairs(order) do
        if t == once.key and not i1 then i1 = i end
        if t == loop.key and not i3 then i3 = i end
    end
    local middle = false
    if i1 and i3 then for i = i1 + 1, i3 - 1 do if order[i] ~= once.key and order[i] ~= loop.key and order[i] ~= "none" then middle = true end end end
    check(first_play ~= nil and first_play <= 4 and i1 ~= nil and i3 ~= nil and i1 < i3 and middle and not faulted,
        "C5 the queue plays its three steps in order on the real world: playing from pair %s; EmoteState's keys %s; the looping row from pair %s; no fault",
        tostring(first_play), concat(order, " > "), tostring(last_at))
    -- (libsa1's sa1_motion_free: SA1_PARTIAL while a world's emote holds a copy: the id is gone at once, the copy plays on)
    local gone = { gsa1.MotionInfo(mid) }
    check(busy == true and bwhy == "busy" and gone[1] == nil and gone[3] == "not_found", "C5 gsa1.MotionFree while the world holds the file: %s, \"%s\"; the id gone at once "
        .. "(MotionInfo %s) while the queue plays on", tostring(busy), tostring(bwhy), tostring(gone[3]))
    -- refusals of the queue itself
    local many = {}
    for i = 1, 33 do many[i] = { src = "row", index = once.index, play = "once" } end
    local r33 = { gsa1.EmoteQueue(qid, many) }
    local rl = { gsa1.EmoteQueue(qid, { { src = "row", index = loop.index, play = "loop" }, { src = "row", index = once.index } }) }
    local rs = { gsa1.EmoteQueue(qid, { { src = "nothing", index = 1 } }) }
    local fresh = gsa1.Create(0, Vector(-200, 0, 8), 0)
    for _ = 1, 30 do gsa1.Tick(fresh, 0, 0, 0, 0, 1 / 30) end
    local ra = { gsa1.EmoteQueue(fresh, { { src = "row", index = once.index } }, gsa1.CAST.APPEND) }
    check(r33[1] == nil and r33[3] == "bad_argument" and rl[1] == nil and rl[3] == "bad_argument" and rs[1] == nil and rs[3] == "bad_argument" and ra[1] == nil
        and ra[3] == "unsupported", "C5 refused: 33 steps (%s), a loop before the end (%s), an unknown source (%s); APPEND with nothing playing: %s \"%s\"",
        tostring(r33[3]), tostring(rl[3]), tostring(rs[3]), tostring(ra[3]), tostring(ra[2]))
    gsa1.EmoteStop(qid)
    for _ = 1, 10 do gsa1.Tick(qid, 0, 0, 0, 0, 1 / 30) end
    gsa1.Destroy(qid)
    gsa1.Destroy(fresh)
    local freed, fwhy = gsa1.MotionFree(m7 or 0)
    local again = { gsa1.MotionFree(m7 or 0) }
    check(freed == true and fwhy == nil and gsa1.MotionInfo(m7 or 0) == nil and again[1] == nil and again[3] == "not_found",
        "C5 gsa1.MotionFree of a file no world holds: %s %s; MotionInfo then nil; freed again: %s", tostring(freed), tostring(fwhy or ""), tostring(again[3]))
    if m68 then gsa1.MotionFree(m68) end
else
    check(false, "C5 the three-step queue needs a once row, a looping row and the loaded file")
end

-- ---- C6: SetSilent on the real mixer path ----------------------------------------------------------------------------------------------------------------
local aok, amsg = gsa1.AudioOpen(false)
local opened = false
for _ = 1, 30000 do
    local r, m = gsa1.AudioPoll()
    if r ~= nil then opened = r == true amsg = m break end
    host_sleep(1)
end
if check(aok and opened, "C6 the sound banks open: %s", tostring(amsg)) then
    local sid = gsa1.Create(0, Vector(0, 300, 8), 0)
    local EV = { n = 0 }
    local function jump_count(silent)
        for _ = 1, 30 do gsa1.Tick(sid, 0, 0, 0, 0, 1 / 30) end
        gsa1.PollEvents(EV)
        local e0 = gsa1.AudioStatus().events
        local _, d0, k0 = gsa1.SetSilent(sid, silent)
        local sounds, passing = 0, 0
        for pn = 1, 40 do
            gsa1.Tick(sid, 0, 0, 0, pn <= 8 and gsa1.BUTTON_JUMP or 0, 1 / 30)
            gsa1.PollEvents(EV)
            for i = 1, EV.count or 0 do
                local e = EV[i]
                if e.character == sid then
                    if e.type == 1 or e.type == 3 then sounds = sounds + 1 end
                    if e.type == 2 or e.type == 4 then passing = passing + 1 end
                end
            end
        end
        local e1 = gsa1.AudioStatus().events
        local _, d1, k1 = gsa1.SetSilent(sid, false)
        return sounds, passing, e1 - e0, d1 - d0, k1 - k0
    end
    local s1, p1, mixed1, drop1, kept1 = jump_count(true)
    check(s1 > 0 and drop1 > 0 and drop1 + kept1 == s1 and mixed1 == p1 + kept1, "C6 SILENT: a jump's %d sounds and voices reach Lua (gsa1.PollEvents); %d one-shots held out of the "
        .. "mixer, %d lasting kept; the mixer got %d sound events (= %d stops and jingles + the %d kept)", s1, drop1, kept1, mixed1, p1, kept1)
    local s2, p2, mixed2, drop2, kept2 = jump_count(false)
    check(s2 > 0 and drop2 == 0 and kept2 == 0 and mixed2 == s2 + p2, "C6 not silent: the same jump's %d sounds all reach the mixer (%d events), none held", s2, mixed2)
    -- NC: the silent count check on the non-silent run must fail
    check(not (drop2 > 0 and drop2 + kept2 == s2), "NC the silent check rejects the run that was not silent")
    gsa1.Destroy(sid)
end

-- ---- C7: the module's self-check lines -----------------------------------------------------------------------------------------------------------------
local lines = gsa1.PollLog() or {}
local tline, sline = nil, nil
for _, l in ipairs(lines) do
    if string.find(l, "cast: module self-check: the drawing transform moved", 1, true) then tline = l end
    if string.find(l, "cast: module self-check: silent switch on character", 1, true) then sline = l end
end
check(tline ~= nil and string.find(tline, "vertices of character", 1, true) ~= nil, "C7 the transform's self-check line in the log: \"%s\"", tostring(tline))
check(sline ~= nil and string.find(sline, "one-shot sounds held", 1, true) ~= nil and string.find(sline, "tell loops apart: yes", 1, true) ~= nil,
    "C7 the silent switch's self-check line in the log: \"%s\"", tostring(sline))
gsa1.Destroy(id)
return checks, fails
