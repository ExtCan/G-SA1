-- feat_skinsmooth_real.lua: run by feat_skinmodel_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open through
-- tests/luajit_base.hpp, lua_shared.dll read only); never by lua_host with tests/lua_mock.lua. 1.0.0-beta1b2, lane jit-gsa1 (sadc docs/research/gsa1_100_jitter.md 5.4,
-- SM1-SM4, with its Review and the owner's answers 44-48, rounds plan 14.1bs). The paths Garry's Mod really uses: gsa1.Tick(dt), gsa1.Render(id, -1), gsa1.Batches,
-- gsa1.PrepareView and gsa1.EmitBatch into a recorded mesh.Position, every frame, at 60, 75, 100, 120, 144 and 165 Hz and at the uneven frame times U (5.2: the beta 1b
-- session's histogram, a fixed LCG seed), with plain Sonic created in the same world and ticked with the same input (lockstep).
--   SM1  smoothness: the body centroid's height z, each piece's root-relative centroid p and its turn a (RMS second difference over the real dt), the made body worn
--        as a custom skin three ways (feet like Sonic's own = the default, NO_PLANT, PLANT_FLOOR); GJ1: the default at most 1.10 times NO_PLANT in every moving
--        segment at every rate; the feet (GC): the default's lowest point against plain Sonic's own (|mean| 0.10; p95 0.30, or this made body's own spread
--        + 0.05 where larger: its joints are this script's, not Sonic's, so its lowest point alone moves against his by NO_PLANT's spread, printed; fix-gsa1;
--        b1b2-finish: where the p95 of every frame is over it, the plan's 5.7 fallback for the follower's settling time after the input changes: the frames
--        after the segment's first 0.3 s within the bound and its first 0.3 s within 0.75, MEASURED in sadc docs/research/gsa1_100_jitter.md "b1b2-finish"),
--        PLANT_FLOOR's over the floor at the game's steps (the Review's R.3 rule; b1b2-finish: the 0.2 s after a fall of the drawn root left out, as LIB's JS2 leaves
--        a landing's first 6 pairs).
--   SM2  the seams through mesh.Position: MET (a ring 0.002 apart at a joint the game welds, and an exact ring) bit-equal in every frame in both stitch modes; RIM (a
--        limb's open edge overlapping its joint's other piece by 0.12, at a joint the game welds) within 0.02 at the game's steps and 0.05 between; LEFT none. "At the
--        steps" for a seam is a frame drawn at a step exactly (alpha within 1e-4 of 0 or 1; fix-gsa1), never one 0.05 of a pair away.
--   SM3  the options: gsa1.SUPER's new bits are libsa1.h's; gsa1.SetCharOption takes them (bind_interact.cpp: -1000000 .. 4294967295, as SetGameOption) and refuses
--        what it must; NO_RIMS opens the held edge again, PLANT_FLOOR puts the lowest point on the floor.
--   SM4  libsa1's self-check lines (gsa1.PollLog) with their numbers filled at run time, equal to the report's; the report's new fields reach Lua.
-- THE NEGATIVE CONTROL (5.6): the verifier runs this script with --module set to beta 1b's DLL (g-sa1/build/release_1.0.0-beta1b/gmcl_gsa1_win64.dll); SM1-SM4 must
-- FAIL there. Where a constant is missing the script says so and measures what it can.
-- Globals from the test: HOST = { gdi, bsp, root, tests, addon_lua, args }, host_write, host_read, host_sleep, host_clock, host_flat_floor, Vector. HOST.args: the
-- rates to run (numbers; 0 = U), default all seven. Returns checks, fails.
-- EVERY model file here is made by this script from numbers: no byte of a game or a mod. The one table taken from the game is Sonic's Dreamcast body's parent list
-- (73 numbers, as tests/feat_skinmodel_real.lua uses it: libsa1 tells a body by its parent list). The joints are the game's own welded ones by their node numbers
-- (sadc docs/research/gsa1_100_jitter.md, Review R.3 HIGH 4: thigh > knee 55>54 / 65>64, knee > shin 54>51 / 64>61, shoe > toe 52>53 / 62>63); the offsets, the
-- meshes and their sizes are this script's own.
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
local sformat, floor, sqrt, abs, huge = string.format, math.floor, math.sqrt, math.abs, math.huge

check(type(gsa1) == "table" and type(gsa1.Render) == "function" and type(gsa1.EmitBatch) == "function", "gsa1 in Garry's Mod's LuaJIT %s: the module %s's own functions (libsa1 %s)",
    tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION), tostring(gsa1 and gsa1.LIBSA1_VERSION))
local FT = gsa1.FEATURES or {}
if not FT.skin_file then
    check(false, "this module has no skin_file feature: no custom skin can be measured")
    return checks, fails
end
-- SM3 (constants): the render option's bits, libsa1.h's numbers; the new two only in the fixed module
local S = gsa1.SUPER or {}
local NO_PLANT, NO_STITCH, HALF = S.SKIN_ANIM_NO_PLANT, S.SKIN_ANIM_NO_STITCH, S.SKIN_ANIM_STITCH_HALF
local NO_RIMS, FLOOR = S.SKIN_ANIM_NO_RIMS, S.SKIN_ANIM_PLANT_FLOOR
check(NO_PLANT == 16 and NO_STITCH == 64 and HALF == 128 and S.COPT_SKIN_ANIM == 9, "SM3 gsa1.SUPER: NO_PLANT %s, NO_STITCH %s, STITCH_HALF %s, COPT_SKIN_ANIM %s (beta 1b's bits)",
    tostring(NO_PLANT), tostring(NO_STITCH), tostring(HALF), tostring(S.COPT_SKIN_ANIM))
check(NO_RIMS == 0x1000000 and FLOOR == 0x2000000, "SM3 gsa1.SUPER.SKIN_ANIM_NO_RIMS = %s (0x1000000) and SKIN_ANIM_PLANT_FLOOR = %s (0x2000000), libsa1.h's%s", tostring(NO_RIMS),
    tostring(FLOOR), (NO_RIMS == nil or FLOOR == nil) and ": missing in this module (beta 1b's?): the script measures what it can" or "")
NO_PLANT, NO_STITCH, HALF = NO_PLANT or 16, NO_STITCH or 64, HALF or 128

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
if gsa1.PollLog then gsa1.PollLog() end   -- (the lines before this script's own)

-- ---- the world: the suite's gm_construct, every character at its info_player_start --------------------------------------------------------------------------------
local map = host_read(HOST.bsp or "")
local SPAWN
local CANDS = {}
if map then
    local function le32(s, o) local a, b, c, d = string.byte(s, o + 1, o + 4) return a + 256 * b + 65536 * c + 16777216 * d end
    local ents = string.sub(map, le32(map, 8) + 1, le32(map, 8) + le32(map, 12))
    for blk in string.gmatch(ents, "%b{}") do
        local x, y, z = string.match(blk, '"origin"%s*"([%-%d%.]+) ([%-%d%.]+) ([%-%d%.]+)"')
        if x then
            if not SPAWN and string.find(blk, '"classname"%s*"info_player_start"') then SPAWN = { tonumber(x), tonumber(y), tonumber(z) } end
            if #CANDS < 32 then CANDS[#CANDS + 1] = { tonumber(x), tonumber(y), tonumber(z) } end
        end
    end
end
local wok, wmsg = map and gsa1.WorldLoadData(map, "gm_construct")
map = nil
check(wok == true and SPAWN ~= nil, "a world: gsa1.WorldLoadData(gm_construct) %s %s; info_player_start %s", tostring(wok), tostring(wmsg or ""), SPAWN and table.concat(SPAWN, " ") or "none")
SPAWN = SPAWN or { 0, 0, 0 }
local AT = Vector(SPAWN[1], SPAWN[2], SPAWN[3] + 16)
local OPEN_TRY   -- (set below, once the input script is known: a start in the open, so the walk, jog and run are reached)

-- ---- the builders (as tests/feat_skinmodel_real.lua's: this project's own code) -------------------------------------------------------------------------------------------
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

-- ---- THE MADE BODY (this script's numbers on Sonic's parent list) -----------------------------------------------------------------------------------------------------------
-- Sonic's Dreamcast body's parent list (numbers: the skeleton's structure, depth first; as tests/feat_skinmodel_real.lua)
local SONIC_PARENTS = { -1, 0, 1, 1, 3, 3, 1, 1, 7, 8, 1, 1, 11, 12, 12, 14, 15, 15, 12, 18, 19, 19, 12, 22, 1, 24, 25, 26, 27, 27, 27, 30, 30, 26, 25, 1, 35, 36, 37,
                        38, 38, 38, 41, 41, 37, 36, 1, 46, 47, 48, 49, 49, 49, 52, 48, 47, 1, 56, 57, 58, 59, 59, 59, 62, 58, 57, 1, 66, 67, 67, 1, 70, 71 }
local RING = 12
-- the rest places (SA1 units, Y up, Z forward) of the nodes that carry something; every other node sits on its parent. The legs are this script's own and about 1.2
-- times the length the plant would find on Sonic, so the plant has something to correct ("a longer leg", 5.4)
local REST = { [1] = { 0, 3.6, 0 }, [10] = { 0, 4.4, 0 }, [11] = { 0, 5.0, 0 }, [12] = { 0, 5.0, 0 }, [22] = { 0, 5.6, 0 } }
for side, sx in ipairs({ -0.6, 0.6 }) do
    local o = (side - 1) * 10              -- the right leg's nodes 46-55, the left's 56-65
    REST[46 + o] = { sx, 3.6, 0 }          -- the hip
    REST[47 + o] = { sx, 3.5, 0 }          -- the thigh's joint: the thigh piece 55 / 65 hangs from it
    REST[48 + o] = { sx, 1.7, 0 }          -- the knee's joint: the knee piece 54 / 64
    REST[49 + o] = { sx, 0.25, 0 }         -- the ankle's joint: the shin piece 51 / 61 and the shoe 52 / 62
    REST[55 + o] = { sx, 3.5, 0 }
    REST[54 + o] = { sx, 1.7, 0 }
    REST[51 + o] = { sx, 0.25, 0 }
    REST[52 + o] = { sx, 0.25, 0 }
    REST[53 + o] = { sx, 0.12, 0.55 }      -- the toe 53 / 63, under the shoe
end
-- the arms (libsa1 takes a body of Sonic's skeleton with at least 14 parts): the shoulder 24 / 35, the upper arm's joint 25 / 36 (its piece 34 / 45), the elbow's 26 / 37 (the
-- forearm 33 / 44), the wrist's 27 / 38; closed boxes, so nothing of them is stitched
for side, sx in ipairs({ -1, 1 }) do
    local o = (side - 1) * 11
    REST[24 + o] = { 0.9 * sx, 5.0, 0 }
    REST[25 + o] = { 1.0 * sx, 5.0, 0 }
    REST[26 + o] = { 1.9 * sx, 5.0, 0 }
    REST[27 + o] = { 2.7 * sx, 5.0, 0 }
    REST[34 + o] = { 1.0 * sx, 5.0, 0 }
    REST[33 + o] = { 1.9 * sx, 5.0, 0 }
end
local WREST = {}
for i, par in ipairs(SONIC_PARENTS) do
    local n = i - 1
    WREST[n] = REST[n] or (par >= 0 and WREST[par]) or { 0, 0, 0 }
end
-- a closed box, and a tube of rings ({ cx, cy, cz, radius, axis "y" or "z" }); ring k's point i is k * RING + i; both ends of a tube are open edges
local function box(s)
    return { -s, -s, -s, s, -s, -s, s, s, -s, -s, s, -s, -s, -s, s, s, -s, s, s, s, s, -s, s, s },
           { 0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6, 0, 4, 5, 0, 5, 1, 1, 5, 6, 1, 6, 2, 2, 6, 7, 2, 7, 3, 3, 7, 4, 3, 4, 0 }
end
local function tube(rings)
    local pts, tris = {}, {}
    for _, g in ipairs(rings) do
        for i = 0, RING - 1 do
            local th = 2 * math.pi * i / RING
            local c, s = math.cos(th) * g[4], math.sin(th) * g[4]
            if g[5] == "z" then pts[#pts + 1], pts[#pts + 2], pts[#pts + 3] = g[1] + c, g[2] + s, g[3]
            else pts[#pts + 1], pts[#pts + 2], pts[#pts + 3] = g[1] + c, g[2], g[3] + s end
        end
    end
    for k = 0, #rings - 2 do
        for i = 0, RING - 1 do
            local a, b = k * RING + i, k * RING + (i + 1) % RING
            tris[#tris + 1], tris[#tris + 2], tris[#tris + 3] = a, a + RING, b
            tris[#tris + 1], tris[#tris + 2], tris[#tris + 3] = b, a + RING, b + RING
        end
    end
    return pts, tris
end
local PIECES, BYTEX = {}, {}
local function piece(node, tex, name, pts, tris)
    local P = { node = node, tex = tex, name = name, pts = pts, tris = tris, np = #pts / 3 }
    PIECES[#PIECES + 1] = P
    BYTEX[tex] = P
    return P
end
piece(10, 0, "torso", box(0.7))
piece(22, 1, "head", box(0.6))
piece(34, 12, "upper arm R", box(0.25))
piece(33, 13, "forearm R", box(0.25))
piece(45, 14, "upper arm L", box(0.25))
piece(44, 15, "forearm L", box(0.25))
local LEGS = {}
for side = 1, 2 do
    local o, t = (side - 1) * 10, 2 + (side - 1) * 5
    local L = { side = side == 1 and "R" or "L" }
    L.thigh = piece(55 + o, t, "thigh " .. L.side, tube({ { 0, 0, 0, 0.36 }, { 0, -1.8, 0, 0.35 } }))                       -- its bottom ring: world y 1.7, r 0.35
    L.knee = piece(54 + o, t + 1, "knee " .. L.side, tube({ { 0, 0, 0, 0.352 }, { 0, -0.35, 0, 0.35 }, { 0, -0.8, 0, 0.35 } }))  -- its top ring 0.002 outside the thigh's
    L.shin = piece(51 + o, t + 2, "shin " .. L.side, tube({ { 0, 0.77, 0, 0.30 }, { 0, 0.05, 0, 0.28 } }))                -- its top ring 0.12 inside the knee piece
    L.shoe = piece(52 + o, t + 3, "shoe " .. L.side, tube({ { 0, -0.05, -0.25, 0.22, "z" }, { 0, -0.05, 0.30, 0.22, "z" } }))
    L.toe = piece(53 + o, t + 4, "toe " .. L.side, tube({ { 0, 0.08, -0.25, 0.22, "z" }, { 0, 0.02, 0.15, 0.14, "z" } }))   -- its back ring on the shoe's front ring exactly
    LEGS[side] = L
end
-- a piece's point i (0-based) at the file's rest, world (SA1 units)
local function rest_of(P, i)
    local w = WREST[P.node]
    return w[1] + P.pts[3 * i + 1], w[2] + P.pts[3 * i + 2], w[3] + P.pts[3 * i + 3]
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
local BALL_TEX = 16
local BODY = sa1mdl(body_fig())
local BALL = sa1mdl({ nodes = { { parent = -1, model = 1 } }, models = { { pts = { 4.25, 0, 0, -4.25, 0, 0, 0, 4.25, 0, 0, -4.25, 0, 0, 0, 4.25, 0, 0, -4.25 },
                                                                           tris = { 0, 2, 4, 2, 1, 4, 1, 3, 4, 3, 0, 4, 2, 0, 5, 1, 2, 5, 3, 1, 5, 0, 3, 5 }, tex = BALL_TEX } } })
local ntris = 0
for _, P in ipairs(PIECES) do ntris = ntris + #P.tris / 3 end
info("made: a body of %d bytes (73 nodes on Sonic's parent list, %d pieces, %d triangles: a ring 0.002 apart at thigh > knee, an edge 0.12 inside the knee at knee > shin, "
    .. "an exact ring at shoe > toe, on both legs), a ball of %d bytes", #BODY, #PIECES, ntris, #BALL)

local ID = "file:sonic/smoothtest#00000001"
local FILES = { { name = "models/a_body.sa1mdl", data = BODY }, { name = "models/b_ball.sa1mdl", data = BALL } }
local function desc(extra)
    local d = { source = "file", id = ID, base_kind = 0, upgrade_compat = 3, glow_inflate = 0.30 }
    for k, v in pairs(extra or {}) do d[k] = v end
    return d
end
local pok, rep = gsa1.SkinPreload(desc({ files = FILES }))
local A = type(rep) == "table" and rep.archive
if not check(pok == true and type(A) == "number" and rep.parts == #PIECES, "the made body loaded: gsa1.SkinPreload %s, archive %s, %s parts (%s %s)", tostring(pok), tostring(A),
    tostring(rep and rep.parts), tostring(rep and rep.fault), tostring(rep and rep.reason)) then return checks, fails end
local LOAD_LINES = gsa1.PollLog and gsa1.PollLog() or {}

-- SM4 (the report): the widened stitch's counts reach Lua (bind_skinmodel.cpp), and they are what the made body was built for
local fst = type(rep.files) == "table" and type(rep.files[1]) == "table" and rep.files[1].stitch or {}
check(fst.exact ~= nil and fst.near ~= nil and fst.rims ~= nil and fst.rim_joins ~= nil and fst.open ~= nil and fst.open_far ~= nil and fst.game ~= nil and fst.game_joints ~= nil
    and type(rep.stitch_rim_joins) == "table", "SM4 the report's new fields reach Lua: files[1].stitch = { points %s, joins %s, exact %s, game %s (%s joints), near %s, rims %s, rim_joins %s, "
    .. "open %s, open_far %s }, stitch_rim_joins %s", tostring(fst.points), tostring(fst.joins), tostring(fst.exact), tostring(fst.game), tostring(fst.game_joints), tostring(fst.near),
    tostring(fst.rims), tostring(fst.rim_joins), tostring(fst.open), tostring(fst.open_far), type(rep.stitch_rim_joins) == "table" and tostring(#rep.stitch_rim_joins) or "absent")
local rj = {}
for _, j in ipairs(type(rep.stitch_rim_joins) == "table" and rep.stitch_rim_joins or {}) do rj[#rj + 1] = sformat("%s>%s %s", tostring(j.src), tostring(j.dst), tostring(j.points)) end
check((tonumber(fst.near) or 0) >= 2 * RING and (tonumber(fst.exact) or 0) >= 2 * RING and (tonumber(fst.rims) or 0) >= 2 * RING and (tonumber(fst.rim_joins) or 0) >= 2,
    "SM4 the made body's seams counted at load: near %s (the two knee rings: %d), exact %s (the two toe rings: %d), held %s (the two shin edges: %d) at %s joins (%s)", tostring(fst.near),
    2 * RING, tostring(fst.exact), 2 * RING, tostring(fst.rims), 2 * RING, tostring(fst.rim_joins), table.concat(rj, ", "))
-- SM4 (the load line): libsa1's line with its numbers filled at run time, equal to the report's
local lline
for _, l in ipairs(LOAD_LINES) do
    if string.find(l, "points met at", 1, true) and string.find(l, "stitch:", 1, true) then lline = l break end
end
local m, j, e, g, k = string.match(lline or "", "stitch: (%d+) points met at (%d+) joins %((%d+) exact, (%d+) by the game's own welds, (%d+) within")
local r, h = string.match(lline or "", "(%d+) points of %d+ open edges held at (%d+) joins")
local o = string.match(lline or "", "left near their joint: (%d+) points")
check(lline ~= nil and tonumber(m) == fst.points and tonumber(j) == fst.joins and tonumber(e) == fst.exact and tonumber(g) == fst.game and tonumber(k) == fst.near and tonumber(r) == fst.rims
    and tonumber(h) == fst.rim_joins and tonumber(o) == fst.open, "SM4 libsa1's load line, its numbers equal to the report's: \"%s\"", tostring(lline or "(no such line)"))
for _, l in ipairs(LOAD_LINES) do
    if string.find(l, "stitch", 1, true) then info("libsa1 at load: %s", l) end
end

-- ---- THE RUN: 5.1's moves by the input (in pairs of the game's steps, 30 a second): stand, walk, jog, run, sprint, a full turn, a stop ---------------------------------
local SEGN = { "stand", "walk", "jog", "run", "sprint", "turn", "stop" }
local SEGE = { 30, 75, 120, 195, 240, 285, 315 }
local MOVING = { walk = true, jog = true, run = true, sprint = true, turn = true }
local function seg_of(p) for s = 1, #SEGE do if p < SEGE[s] then return s end end return nil end
local function input(p)
    local s = seg_of(p)
    -- (MEASURED with plain Sonic through gsa1.Tick's raw stick: 0.5 and below barely move him; 0.8 walks, about 46 HU a second; 0.85-0.9 jogs, 230-260; 1 runs, 500 and up)
    if s == 2 then return 0, 0.8 elseif s == 3 then return 0, 0.88 elseif s == 4 or s == 5 then return 0, 1 end
    if s == 6 then local th = 2 * math.pi * (p - 240) / 45 return math.sin(th), math.cos(th) end
    return 0, 0
end
-- U (5.2): the beta 1b session's frame times (38.8 % 16.4-16.8 ms, 40.3 % 16.8-20.1, 14.8 % 20.1-25.1, 3.7 % 25.1-33.4, 2.4 % 33.4-60), uniform in a bucket, a fixed seed
local lcg = 12345
local function rnd() lcg = (lcg * 1664525 + 1013904223) % 4294967296 return floor(lcg / 256) / 16777216 end
local function dt_of(hz)
    if hz > 0 then return 1 / hz end
    local u, v = rnd(), rnd()
    local ms
    if u < 0.388 then ms = 16.4 + 0.4 * v elseif u < 0.791 then ms = 16.8 + 3.3 * v elseif u < 0.939 then ms = 20.1 + 5.0 * v elseif u < 0.976 then ms = 25.1 + 8.3 * v
    else ms = 33.4 + 26.6 * v end
    return ms / 1000
end

-- the start: info_player_start lies in a room, where the run ends at a wall; so every character starts at the one of the map's first 32 entity origins (and the
-- player start) from which plain Sonic, given this script's input at 60 Hz, covers the longest path in the run and the sprint (the same map, the same choice, every run)
do
    local best, bestd = { SPAWN[1], SPAWN[2], SPAWN[3] }, -1
    local tried = { { SPAWN[1], SPAWN[2], SPAWN[3] } }
    for _, c in ipairs(CANDS) do tried[#tried + 1] = c end
    for _, c in ipairs(tried) do
        local id = gsa1.Create(0, Vector(c[1], c[2], c[3] + 16), 0)
        if id then
            local tt, path, lx, ly = 0, 0, nil, nil
            while true do
                local pp = floor(tt * 30 + 1e-9)
                if pp >= 240 then break end
                local sx, sy = input(pp)
                gsa1.Tick(id, sx, sy, 0, 0, 1 / 60, true)
                tt = tt + 1 / 60
                local gen, _, x, y = gsa1.Render(id, -1)
                if gen and pp >= 120 then
                    if lx then path = path + sqrt((x - lx) ^ 2 + (y - ly) ^ 2) end
                    lx, ly = x, y
                end
            end
            gsa1.Destroy(id)
            if path > bestd then best, bestd = c, path end
        end
    end
    AT = Vector(best[1], best[2], best[3] + 16)
    info("the start: %.0f %.0f %.0f of %d tried (the run and the sprint cover %.0f HU there at 60 Hz)", best[1], best[2], best[3], #tried, bestd)
end

-- the mesh library Garry's Mod's builder would be: every corner's mesh.Position recorded (HU), in the order EmitBatch hands them
local CAP, nv, px, py, pz = {}, 0, 0, 0, 0
local function nop() end
mesh = { Begin = nop, End = nop, Normal = nop, TexCoord = nop, Color = nop, UserData = nop, Specular = nop,
         Position = function(v) px, py, pz = v.x, v.y, v.z end,
         AdvanceVertex = function() nv = nv + 1 local b = 3 * nv CAP[b - 2], CAP[b - 1], CAP[b] = px, py, pz end }
MATERIAL_TRIANGLES = MATERIAL_TRIANGLES or 2
local SCALE = gsa1.SCALE or 4
local EYE_UP, EYE_RIGHT = Vector(0, 0, 1), Vector(0, 1, 0)

-- one character's frame: Render(id, -1), Batches when they changed, PrepareView, EmitBatch of its own archive's opaque batches; spans[tex] = { first corner (0-based), corners }
local function emit(W)
    local gen, bgen, x, y, z, yaw, interp, alpha = gsa1.Render(W.id, -1)
    if not gen then return false end
    if bgen ~= W.bgen then W.bgen = bgen gsa1.Batches(W.id, W.B) end
    gsa1.PrepareView(W.id, Vector(x + 200, y, z + 40), EYE_RIGHT, EYE_UP)
    W.x, W.y, W.z, W.alpha = x / SCALE, y / SCALE, z / SCALE, alpha or 0
    nv = 0
    local spans, arch = W.spans, W.arch
    for kk in pairs(spans) do spans[kk] = nil end
    for i = 1, W.B.count or 0 do
        local b = W.B[i]
        if type(b) == "table" and (b.pass or 0) == 0 and b.archive == arch then
            local first = nv
            mesh.Begin(MATERIAL_TRIANGLES, b.tris or 0)
            gsa1.EmitBatch(W.id, i)
            mesh.End()
            if b.tex ~= nil then spans[b.tex] = { first, nv - first } end
        end
    end
    local out = W.cap
    for i = 1, 3 * nv do out[i] = CAP[i] / SCALE end
    W.nv = nv
    return true
end
local function corner(W, k) local b = 3 * k return W.cap[b + 1], W.cap[b + 2], W.cap[b + 3] end
local function d3(ax, ay, az, bx, by, bz) local dx, dy, dz = ax - bx, ay - by, az - bz return sqrt(dx * dx + dy * dy + dz * dz) end

-- which emitted corner is which point of a piece: corner c of triangle t is the piece's tris[3 t + PERM[c]]; found once, on a wearer drawn without the stitch, where
-- every corner of one point must sit on its other corners (within 1e-3 units) and the corner counts must be the pieces' own
local PERMS = { { 0, 1, 2 }, { 0, 2, 1 }, { 1, 0, 2 }, { 1, 2, 0 }, { 2, 0, 1 }, { 2, 1, 0 } }
local MAP, MAPWHY
local function find_map(W)
    local why = "no piece"
    for _, pm in ipairs(PERMS) do
        local ok, map = true, {}
        for _, P in ipairs(PIECES) do
            local sp = W.spans[P.tex]
            if not sp then ok, why = false, "no batch of texture " .. P.tex .. " (" .. P.name .. ")" break end
            if sp[2] ~= #P.tris then ok, why = false, sformat("%s: %d corners drawn, %d made", P.name, sp[2], #P.tris) break end
            local first = {}
            for t = 0, #P.tris / 3 - 1 do
                for cc = 0, 2 do
                    local pi = P.tris[3 * t + pm[cc + 1] + 1]
                    local kk = sp[1] + 3 * t + cc
                    local f = first[pi]
                    if f == nil then first[pi] = kk
                    else
                        local ax, ay, az = corner(W, f)
                        local bx, by, bz = corner(W, kk)
                        if d3(ax, ay, az, bx, by, bz) > 1e-3 then ok, why = false, sformat("%s: the corners of point %d apart (order %d%d%d)", P.name, pi, pm[1], pm[2], pm[3]) break end
                    end
                end
                if not ok then break end
            end
            if not ok then break end
            for pi, kk in pairs(first) do first[pi] = kk - sp[1] end      -- (each point's corner within its piece's span: the same on every wearer)
            map[P] = first
        end
        if ok then return map, sformat("triangle corners in the order %d %d %d", pm[1], pm[2], pm[3]) end
    end
    return nil, why
end
local function pos(W, P, i) return corner(W, W.spans[P.tex][1] + MAP[P][i]) end

-- the knee piece's drawn frame from four of its points that nothing moves (its middle and bottom rings), an affine map rest -> drawn; the held place of a point at rest
local function solve3(m)   -- the inverse of a 3 x 3 (rows), nil when singular
    local a, b, c, d, e, f, g, h, i = m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9]
    local A, B, C = e * i - f * h, -(d * i - f * g), d * h - e * g
    local det = a * A + b * B + c * C
    if abs(det) < 1e-12 then return nil end
    return { A / det, -(b * i - c * h) / det, (b * f - c * e) / det, B / det, (a * i - c * g) / det, -(a * f - c * d) / det, C / det, -(a * h - b * g) / det, (a * e - b * d) / det }
end
local KNEE_REF = { RING + 0, RING + 4, 2 * RING + 0, 2 * RING + 6 }
local KR = {}
for side, L in ipairs(LEGS) do
    local r = {}
    for q, idx in ipairs(KNEE_REF) do r[q] = { rest_of(L.knee, idx) } end
    -- columns r1 - r0, r2 - r0, r3 - r0 as the matrix's columns: Rm[row][col]
    local Rm = {}
    for row = 1, 3 do for col = 1, 3 do Rm[(row - 1) * 3 + col] = r[col + 1][row] - r[1][row] end end
    KR[side] = { r0 = r[1], inv = solve3(Rm) }
end
-- RIM of one leg's shin edge: the largest distance of its 12 edge points from their held places (K_ds p through the knee's drawn frame)
local function rim_of(W, side)
    local L, R = LEGS[side], KR[side]
    local d = {}
    for q, idx in ipairs(KNEE_REF) do d[q] = { pos(W, L.knee, idx) } end
    local Dm = {}
    for row = 1, 3 do for col = 1, 3 do Dm[(row - 1) * 3 + col] = d[col + 1][row] - d[1][row] end end
    local inv, M = R.inv, {}
    for row = 1, 3 do
        for col = 1, 3 do
            M[(row - 1) * 3 + col] = Dm[(row - 1) * 3 + 1] * inv[col] + Dm[(row - 1) * 3 + 2] * inv[3 + col] + Dm[(row - 1) * 3 + 3] * inv[6 + col]
        end
    end
    local worst, over = 0, 0
    for i = 0, RING - 1 do
        local rx, ry, rz = rest_of(L.shin, i)
        rx, ry, rz = rx - R.r0[1], ry - R.r0[2], rz - R.r0[3]
        local hx = d[1][1] + M[1] * rx + M[2] * ry + M[3] * rz
        local hy = d[1][2] + M[4] * rx + M[5] * ry + M[6] * rz
        local hz = d[1][3] + M[7] * rx + M[8] * ry + M[9] * rz
        local sx, sy, sz = pos(W, L.shin, i)
        local g = d3(sx, sy, sz, hx, hy, hz)
        if g > worst then worst = g end
        if g > 0.05 then over = over + 1 end
    end
    return worst, over
end
-- MET of one leg: the near ring (knee's top ring on the thigh's bottom ring) and the exact ring (toe's back ring on the shoe's front ring), the largest distance
local function met_of(W, side)
    local L = LEGS[side]
    local near, exact = 0, 0
    for i = 0, RING - 1 do
        local ax, ay, az = pos(W, L.knee, i)
        local bx, by, bz = pos(W, L.thigh, RING + i)
        local g = d3(ax, ay, az, bx, by, bz)
        if g > near then near = g end
        ax, ay, az = pos(W, L.toe, i)
        bx, by, bz = pos(W, L.shoe, RING + i)
        g = d3(ax, ay, az, bx, by, bz)
        if g > exact then exact = g end
    end
    return near, exact
end

-- ---- the measures (5.1): RMS of the second difference over the real dt of a series of vectors, frames i0 .. i1 ---------------------------------------------------------------
local function d2rms(T, get, i0, i1)
    local s, n = 0, 0
    for f = i0 + 1, i1 - 1 do
        local h1, h2 = T[f] - T[f - 1], T[f + 1] - T[f]
        if h1 > 0 and h2 > 0 then
            local a, b, c = get(f - 1), get(f), get(f + 1)
            for q = 1, #b do
                local acc = 2 * ((c[q] - b[q]) / h2 - (b[q] - a[q]) / h1) / (h1 + h2)
                s = s + acc * acc
            end
            n = n + 1
        end
    end
    return n > 0 and sqrt(s / n) or 0
end
local function p95(t)
    if #t == 0 then return 0 end
    local c = {}
    for i, v in ipairs(t) do c[i] = abs(v) end
    table.sort(c)
    return c[math.max(1, math.ceil(0.95 * #c))]
end
local function mean(t) local s = 0 for _, v in ipairs(t) do s = s + v end return #t > 0 and s / #t or 0 end
-- the q-th percentile of the values themselves (signed; p95 above takes them as |v|)
local function pct(t, q)
    if #t == 0 then return 0 end
    local c = {}
    for i, v in ipairs(t) do c[i] = v end
    table.sort(c)
    return c[math.max(1, math.ceil(q * #c))]
end
local function ratio(a, b) return b > 1e-12 and a / b or (a > 1e-12 and huge or 1) end
local function is_pair(alpha) return alpha <= 0.05 or alpha >= 0.95 end
-- the seams "at the game's steps": only a frame drawn AT a step (alpha within 1e-4 of 0 or 1). 0.05 of a pair is too wide for a point that moves between the steps:
-- at 144 Hz alpha 1/24 and 23/24 come every 5 pairs, and U's alpha falls anywhere (fix-gsa1: v-gsa1's 144 Hz "LEFT 12" and "RIM 0.0839 at the steps" were those
-- frames, between two steps). A rate that draws no frame at a step (U) is measured between the steps only, and says so. The feet keep is_pair's window (so U has
-- frames near its steps); their frames at a step exactly are printed beside them
local function is_step(alpha) return alpha <= 1e-4 or alpha >= 1 - 1e-4 end
-- (b1b2-finish) the follower's settling time after the input changes: 9 pairs, 0.3 s (SK_PLANT_GAIN 0.4's two stages take 93 % of a step in 9 pairs), MEASURED on this
-- script's made body: every frame of the walk over its bound lies in the walk's first 0.22 s (the stand's level of T left behind: the made body's lowest point jumps
-- 0.86-0.99 against Sonic's as it starts walking, then sits 0.5 lower), the frames after it at p95 0.205-0.213 (under the plan's own 0.30); of 12 followers that
-- follow faster there (gains 0.5-0.7, three stages, a catch-up gain, a median) none meets the walk's bound with GJ1 under 1.10: the two that meet it cost the
-- walk's height jerk 1.56 and 1.57 x NO_PLANT's (GJ1, the owner's jitter)
local SETTLE, SETTLE_MAX = 0.3, 0.75
-- (b1b2-finish) a landing (LIB's JS2, gsa1_100_jitter.md 5.3: "back on the floor within 6 pairs"): the game's own on-ground flag of the PLANT_FLOOR wearer back after
-- a time in the air with the root FALL units or more under its last place on the ground (gsa1.GetState); its frames within LAND_S after it. At 100 and 165 Hz this
-- script's path steps off a 1.3-unit ledge of gm_construct in the turn, one tick in the air (MEASURED: the game's action 18; the skin's lowest point +1.16 over the
-- floor at the landing pair, +0.52 two pairs later, in the band after 4)
local FALL, LAND_S = 0.3, 0.2

-- ---- the wearers: the made body worn as a custom skin (gsa1.Create with CREATE_SKIN, then the render option as K.ApplyAnim sends it), and plain Sonic -------------------
local function wear(name, v)
    local id, err = gsa1.Create(0, AT, 0, nil, nil, { create_flags = S.CREATE_SKIN, skin = desc({}) })
    if not id then return nil, tostring(err) end
    local ok, why, code = gsa1.SetCharOption(id, S.COPT_SKIN_ANIM, v)
    return { name = name, id = id, v = v, ok = ok == true, why = sformat("%s %s", tostring(why or ""), tostring(code or "")), B = {}, bgen = -1, spans = {}, cap = {}, arch = A,
             rec = { t = {}, seg = {}, alpha = {}, zc = {}, low = {}, rz = {}, rx = {}, ry = {}, pp = {} } }
end
local function plain_sonic()
    local id, err = gsa1.Create(0, AT, 0)
    if not id then return nil, tostring(err) end
    return { name = "sonic", id = id, v = 0, ok = true, B = {}, bgen = -1, spans = {}, cap = {}, rec = { t = {}, seg = {}, alpha = {}, zc = {}, low = {}, rz = {}, rx = {}, ry = {} } }
end
-- plain Sonic's own archive: the one with most opaque triangles in his batches
local function pick_arch(W)
    local gen, bgen = gsa1.Render(W.id, -1)
    if not gen then return end
    gsa1.Batches(W.id, W.B)
    W.bgen = bgen
    local tri = {}
    for i = 1, W.B.count or 0 do
        local b = W.B[i]
        if type(b) == "table" and (b.pass or 0) == 0 then tri[b.archive] = (tri[b.archive] or 0) + (b.tris or 0) end
    end
    local best, bn = nil, -1
    for a, n in pairs(tri) do if n > bn then best, bn = a, n end end
    W.arch = best
end
local function rec_frame(w, s, t, pieces)
    local R = w.rec
    local n = #R.t + 1
    R.t[n], R.seg[n], R.alpha[n], R.rz[n], R.rx[n], R.ry[n] = t, s, w.alpha, w.z, w.x, w.y
    local zs, low = 0, huge
    for k = 0, w.nv - 1 do
        local z = w.cap[3 * k + 3]
        zs = zs + z
        if z < low then low = z end
    end
    R.zc[n], R.low[n] = w.nv > 0 and zs / w.nv or 0, low
    if not pieces then return end
    local pp = {}
    for _, P in ipairs(PIECES) do
        local sp = w.spans[P.tex]
        local cx, cy, cz = 0, 0, 0
        for kk = sp[1], sp[1] + sp[2] - 1 do
            local x, y, z = corner(w, kk)
            cx, cy, cz = cx + x, cy + y, cz + z
        end
        local m = sp[2]
        local ax, ay, az = pos(w, P, P.tris[1])
        local bx, by, bz = pos(w, P, P.tris[2])
        local qx, qy, qz = pos(w, P, P.tris[3])
        local l1, l2 = d3(bx, by, bz, ax, ay, az), d3(qx, qy, qz, ax, ay, az)
        l1, l2 = l1 > 1e-12 and l1 or 1, l2 > 1e-12 and l2 or 1
        local o = #pp
        pp[o + 1], pp[o + 2], pp[o + 3] = cx / m - w.x, cy / m - w.y, cz / m - w.z
        pp[o + 4], pp[o + 5], pp[o + 6] = (bx - ax) / l1, (by - ay) / l1, (bz - az) / l1
        pp[o + 7], pp[o + 8], pp[o + 9] = (qx - ax) / l2, (qy - ay) / l2, (qz - az) / l2
    end
    R.pp[n] = pp
end
local function hash_cap(h, w)
    for q = 1, 3 * w.nv do h = bit.tobit(bit.bxor(h, floor(w.cap[q] * 65536 + 0.5)) * 16777619 % 4294967296) end
    return h
end
local function seam_acc() return { near_pair = 0, near_btw = 0, exact_pair = 0, exact_btw = 0, rim_pair = 0, rim_btw = 0, left = 0, n = 0, steps = 0, rims = {} } end

local RATES = {}
for _, a in ipairs(HOST.args or {}) do if tonumber(a) then RATES[#RATES + 1] = tonumber(a) end end
if #RATES == 0 then RATES = { 60, 75, 100, 120, 144, 165, 0 } end
local function rname(hz) return hz > 0 and sformat("%d Hz", hz) or "U (about 52 fps, uneven)" end
local WLINES = {}
local RES = {}

-- ---- THE RATES --------------------------------------------------------------------------------------------------------------------------------------------------------------
for _, hz in ipairs(RATES) do
    local clock0 = host_clock and host_clock() or 0
    local list = { { "default", 0 }, { "no_plant", NO_PLANT }, { "half", HALF }, { "no_stitch", NO_STITCH } }
    if FLOOR then list[#list + 1] = { "floor", FLOOR } end
    if NO_RIMS then list[#list + 1] = { "no_rims", NO_RIMS } end
    if hz == 60 then list[#list + 1] = { "gold_f", NO_PLANT + NO_STITCH } end
    local W, all = {}, {}
    for _, x in ipairs(list) do
        local w, err = wear(x[1], x[2])
        if not check(w ~= nil and w.ok, "%s: the made body worn \"%s\" (render option %d): %s", rname(hz), x[1], x[2], w and (w.ok and "taken" or ("refused " .. w.why)) or tostring(err)) then
            for _, q in ipairs(all) do gsa1.Destroy(q.id) end
            return checks, fails
        end
        W[x[1]] = w
        all[#all + 1] = w
    end
    local SON = plain_sonic()
    if not check(SON ~= nil, "%s: plain Sonic in the same world", rname(hz)) then return checks, fails end
    W.sonic = SON
    all[#all + 1] = SON
    lcg = 12345
    local t, frames, gold_s, gold_f, gold_s4, gold_f4 = 0, 0, 0, 0, 0, 0
    local FLAND, FST = { air = false, zg = nil, z0 = 0, last = -huge }, {}     -- (b1b2-finish) the PLANT_FLOOR wearer's last landing
    local seams = { default = seam_acc(), half = seam_acc(), no_rims = seam_acc(), no_stitch = seam_acc() }
    local mapped = MAP ~= nil
    while true do
        local p = floor(t * 30 + 1e-9)
        local s = seg_of(p)
        if not s then break end
        local sx, sy = input(p)
        local dt = dt_of(hz)
        for _, w in ipairs(all) do gsa1.Tick(w.id, sx, sy, 0, 0, dt, true) end
        t = t + dt
        if W.floor and gsa1.GetState then
            local st = gsa1.GetState(W.floor.id, FST)
            if type(st) == "table" and st.z then
                local z = st.z / (gsa1.SCALE or 4)
                if not st.ground and not FLAND.air then
                    FLAND.air, FLAND.z0 = true, FLAND.zg or z
                elseif st.ground then
                    if FLAND.air and FLAND.z0 - z >= FALL then FLAND.last = t end
                    FLAND.air, FLAND.zg = false, z
                end
            end
        end
        if not SON.arch then pick_arch(SON) end
        local drawn = true
        for _, w in ipairs(all) do if not emit(w) then drawn = false end end
        if drawn and not MAP then
            MAP, MAPWHY = find_map(W.no_stitch)
            if not check(MAP ~= nil, "the emitted corners are the made pieces' points (on the wearer drawn without the stitch): %s", tostring(MAPWHY)) then
                for _, q in ipairs(all) do gsa1.Destroy(q.id) end
                return checks, fails
            end
        end
        local complete = drawn
        if drawn then
            for _, w in ipairs(all) do
                if w ~= SON then
                    for _, P in ipairs(PIECES) do
                        local sp = w.spans[P.tex]
                        if not sp or sp[2] ~= #P.tris then complete = false end
                    end
                end
            end
        end
        if complete then
            frames = frames + 1
            for _, nm in ipairs({ "default", "no_plant", "floor" }) do if W[nm] then rec_frame(W[nm], s, t, true) end end
            rec_frame(SON, s, t, false)
            if W.floor then
                local R = W.floor.rec
                R.land = R.land or {}
                R.land[#R.t] = FLAND.last
            end
            local pair = is_step(W.default.alpha)
            for nm, a in pairs(seams) do
                local w = W[nm]
                if w then
                    a.n = a.n + 1
                    if pair then a.steps = a.steps + 1 end
                    local rw = 0
                    for side = 1, 2 do
                        local near, exact = met_of(w, side)
                        local rim, over = rim_of(w, side)
                        if rim > rw then rw = rim end
                        if pair then
                            a.near_pair, a.exact_pair, a.rim_pair = math.max(a.near_pair, near), math.max(a.exact_pair, exact), math.max(a.rim_pair, rim)
                            a.left = math.max(a.left, over)
                        else
                            a.near_btw, a.exact_btw, a.rim_btw = math.max(a.near_btw, near), math.max(a.exact_btw, exact), math.max(a.rim_btw, rim)
                        end
                    end
                    if not pair then a.rims[#a.rims + 1] = rw end
                end
            end
            if W.gold_f then
                gold_s = hash_cap(gold_s, SON)
                gold_f = hash_cap(gold_f, W.gold_f)
                -- (from the 4th frame on as well: frames 1-3 draw the create's own pair, posed with the create's default render option before SetCharOption reached it:
                -- jit-plant's S-GOLD-F is pinned from pair 1 on for that reason; v-gsa1 found exactly frames 1-3 differ from beta 1b's)
                if frames > 3 then
                    gold_s4 = hash_cap(gold_s4, SON)
                    gold_f4 = hash_cap(gold_f4, W.gold_f)
                end
            end
        end
    end
    if hz == 60 or #WLINES == 0 then
        for _, l in ipairs(gsa1.PollLog and gsa1.PollLog() or {}) do WLINES[#WLINES + 1] = l end
    end
    local res = { hz = hz, frames = frames, seams = seams, seg = {} }
    RES[#RES + 1] = res
    -- the numbers of each segment: z, p, a of each wearer, ratios, reversals, the feet
    local D, N, FL, SR = W.default.rec, W.no_plant.rec, W.floor and W.floor.rec, SON.rec
    for si, sn in ipairs(SEGN) do
        local i0, i1 = nil, nil
        for f = 1, #D.t do
            if D.seg[f] == si then i0 = i0 or f i1 = f end
        end
        if i0 and i1 - i0 >= 3 then
            local function zget(R) return function(f) return { R.zc[f] } end end
            local function pget(R) return function(f) local q, o = R.pp[f], {} for k = 0, #PIECES - 1 do o[#o + 1], o[#o + 2], o[#o + 3] = q[9 * k + 1], q[9 * k + 2], q[9 * k + 3] end return o end end
            local function aget(R) return function(f) local q, o = R.pp[f], {} for k = 0, #PIECES - 1 do for c = 4, 9 do o[#o + 1] = q[9 * k + c] end end return o end end
            local x = { name = sn }
            x.speed = d3(D.rx[i1], D.ry[i1], 0, D.rx[i0], D.ry[i0], 0) / math.max(1e-6, D.t[i1] - D.t[i0])
            x.zD, x.zN, x.zS = d2rms(D.t, zget(D), i0, i1), d2rms(N.t, zget(N), i0, i1), d2rms(SR.t, zget(SR), i0, i1)
            x.pD, x.pN = d2rms(D.t, pget(D), i0, i1), d2rms(N.t, pget(N), i0, i1)
            x.aD, x.aN = d2rms(D.t, aget(D), i0, i1), d2rms(N.t, aget(N), i0, i1)
            if FL then x.zF, x.pF, x.aF = d2rms(FL.t, zget(FL), i0, i1), d2rms(FL.t, pget(FL), i0, i1), d2rms(FL.t, aget(FL), i0, i1) end
            -- reversals of the centroid's height
            local function rev(R)
                local n, last = 0, 0
                for f = i0 + 1, i1 do
                    local dz = R.zc[f] - R.zc[f - 1]
                    local sg = dz > 1e-7 and 1 or (dz < -1e-7 and -1 or 0)
                    if sg ~= 0 then
                        if last ~= 0 and sg ~= last then n = n + 1 end
                        last = sg
                    end
                end
                return n
            end
            x.revD, x.revN, x.revS = rev(D), rev(N), rev(SR)
            -- the feet: the default's lowest point against plain Sonic's own (every frame); PLANT_FLOOR's over the floor through the drawn root (at the game's steps), and
            -- between steps its dip and lift from the line between two steps, beside plain Sonic's own
            local cd, cf, devF, devS = {}, {}, { lo = 0, hi = 0 }, { lo = 0, hi = 0 }
            local cdp, cdb, cfs, cn = {}, {}, {}, {}
            local cds, ctr = {}, 0                                                                   -- (b1b2-finish: after the settling time; its worst before)
            for f = i0, i1 do
                if D.t[f] >= 0.5 then                                                                -- (after the landing from the spawn's 16 HU)
                    local c = D.low[f] - SR.low[f]
                    cd[#cd + 1] = c
                    if D.t[f] - D.t[i0] >= SETTLE then cds[#cds + 1] = c elseif abs(c) > ctr then ctr = abs(c) end
                    if is_pair(D.alpha[f]) then cdp[#cdp + 1] = c else cdb[#cdb + 1] = c end
                    -- (fix-gsa1, printed only: NO_PLANT's lowest minus plain Sonic's, the made body's own shape before the plant corrects it; the gate is the default's)
                    cn[#cn + 1] = N.low[f] - SR.low[f]
                end
            end
            x.cmean, x.cp95 = mean(cd), p95(cd)
            x.cp95s, x.ctrmax = p95(cds), ctr
            x.nmean, x.nsd = mean(cn), 0
            do
                local s2 = 0
                for _, v in ipairs(cn) do s2 = s2 + (v - x.nmean) ^ 2 end
                x.nsd = #cn > 1 and sqrt(s2 / (#cn - 1)) or 0
                local s3, m3 = 0, mean(cd)
                for _, v in ipairs(cd) do s3 = s3 + (v - m3) ^ 2 end
                x.csd = #cd > 1 and sqrt(s3 / (#cd - 1)) or 0
                -- (the made body's own spread around its mean, NO_PLANT's p95: what its shape alone puts between its lowest point and Sonic's)
                local cc = {}
                for i, v in ipairs(cn) do cc[i] = v - x.nmean end
                x.np95c = p95(cc)
            end
            -- (fix-gsa1: the same split at the game's steps, where the plant's target T is made, and between them, where render_interp draws the two steps' poses; the
            -- gate stays the plan's every-frame measure)
            x.cpm, x.cpp, x.cpn, x.cbm, x.cbp, x.cbn = mean(cdp), p95(cdp), #cdp, mean(cdb), p95(cdb), #cdb
            local function dev(R, out)
                local last
                for f = i0, i1 do
                    if is_pair(R.alpha[f]) then
                        if last and f - last > 1 then
                            local xa, xb = R.low[last] - R.rz[last], R.low[f] - R.rz[f]
                            for g = last + 1, f - 1 do
                                local u = (R.t[g] - R.t[last]) / (R.t[f] - R.t[last])
                                local d = (R.low[g] - R.rz[g]) - (xa + (xb - xa) * u)
                                if d < out.lo then out.lo = d end
                                if d > out.hi then out.hi = d end
                            end
                        end
                        last = f
                    end
                end
            end
            if FL then
                local cs = {}
                x.fland, x.flandmax = 0, -huge
                for f = i0, i1 do
                    if is_pair(FL.alpha[f]) then
                        cf[#cf + 1] = FL.low[f] - FL.rz[f]
                        cs[#cs + 1] = SR.low[f] - SR.rz[f]
                    end
                    if is_step(FL.alpha[f]) then
                        -- (b1b2-finish) a landing's own pairs (JS2), counted and printed, not in the at-step mean / 95th percentile
                        local landing = FL.land and FL.land[f] and FL.t[f] - FL.land[f] <= LAND_S
                        if landing then
                            x.fland = x.fland + 1
                            x.flandmax = math.max(x.flandmax, FL.low[f] - FL.rz[f])
                        else
                            cfs[#cfs + 1] = FL.low[f] - FL.rz[f]
                        end
                    end
                end
                x.fmean, x.fp95, x.fn = mean(cf), p95(cf), #cf
                x.fsm, x.fsp, x.fsn = mean(cfs), p95(cfs), #cfs
                -- (fix-gsa1: the Review's R.3 "p95 <= 0.35 over the floor" is the height OVER it, signed: how far the feet float, beta 1's complaint; the first
                -- version took the p95 of |height| and so also bounded a dip, which the rule leaves to "between steps no deeper than Sonic's own" and which the
                -- floor rule allows at the steps as deep as Sonic's own lowest point goes under the same plane: both printed)
                -- (and the rule's "pair frames" are the frames drawn AT a step: x.fshi95 of those, as the seams are judged; a frame 0.05 of a pair away is between two
                -- steps and is judged by the between-steps rule; U draws no frame at a step and is judged between the steps only)
                x.fshi95 = pct(cfs, 0.95)
                x.fhi95, x.fmin, x.smin = pct(cf, 0.95), huge, huge
                for _, v in ipairs(cf) do if v < x.fmin then x.fmin = v end end
                for _, v in ipairs(cs) do if v < x.smin then x.smin = v end end
                if x.fmin == huge then x.fmin = 0 end
                if x.smin == huge then x.smin = 0 end
                dev(FL, devF)
                dev(SR, devS)
                -- (fix-gsa1: and the made body's own, NO_PLANT's: between two steps the plant's shift is the render's straight line, so the dip and lift there are
                -- the body's own legs' chords; LIB's JS2 as fix-plant repaired it takes NO_PLANT's own + 0.02 where that is over plain Sonic's + 0.25)
                local devN = { lo = 0, hi = 0 }
                dev(N, devN)
                x.devF, x.devS, x.devN = devF, devS, devN
            end
            -- at a stand (the last half second of the first segment, after the landing): the lowest points over the floor
            if sn == "stand" then
                local sd, sf, ss = {}, {}, {}
                for f = i0, i1 do
                    if D.t[f] > 0.5 then
                        sd[#sd + 1], ss[#ss + 1] = D.low[f] - D.rz[f], SR.low[f] - SR.rz[f]
                        if FL then sf[#sf + 1] = FL.low[f] - FL.rz[f] end
                    end
                end
                x.standD, x.standS, x.standF = mean(sd), mean(ss), FL and mean(sf) or nil
            end
            res.seg[#res.seg + 1] = x
        end
    end
    res.gold_s, res.gold_f = gold_s, gold_f
    res.ms = ((host_clock and host_clock() or 0) - clock0) * 1000
    -- every number of this rate
    for _, x in ipairs(res.seg) do
        info("SM1 %s %-6s (the root %.1f units a second) z: default/no_plant %.3f%s, no_plant/Sonic %.3f, default/Sonic %.3f | p: default/no_plant %.3f%s | a: default/no_plant %.3f%s | reversals default %d, no_plant %d, "
            .. "Sonic %d | feet: default's lowest - Sonic's mean %+.3f, p95 %.3f, sd %.3f (at the steps (%d) mean %+.3f p95 %.3f, between (%d) mean %+.3f p95 %.3f; NO_PLANT's lowest - Sonic's "
            .. "mean %+.3f sd %.3f: the made body's own)%s%s", rname(hz), x.name, x.speed,
            ratio(x.zD, x.zN), x.zF and sformat(", floor/no_plant %.3f", ratio(x.zF, x.zN)) or "",
            ratio(x.zN, x.zS), ratio(x.zD, x.zS), ratio(x.pD, x.pN), x.pF and sformat(", floor/no_plant %.3f", ratio(x.pF, x.pN)) or "", ratio(x.aD, x.aN),
            x.aF and sformat(", floor/no_plant %.3f", ratio(x.aF, x.aN)) or "", x.revD, x.revN, x.revS, x.cmean, x.cp95, x.csd or 0, x.cpn, x.cpm, x.cpp, x.cbn, x.cbm, x.cbp,
            x.nmean or 0, x.nsd or 0,
            x.fmean and sformat("; PLANT_FLOOR over the floor at the steps (%d) mean %+.3f, 95th percentile %+.3f, p95 of |height| %.3f, the deepest %+.3f (plain Sonic's own "
                .. "lowest point there %+.3f) (exactly at a step (%d) mean %+.3f, 95th percentile %+.3f, p95 of |height| %.3f), between the steps %+.3f .. %+.3f (Sonic's own %+.3f "
                .. ".. %+.3f)", x.fn, x.fmean, x.fhi95, x.fp95, x.fmin, x.smin, x.fsn, x.fsm, x.fshi95, x.fsp, x.devF.lo, x.devF.hi, x.devS.lo, x.devS.hi) or "",
            x.standD and sformat("; at a stand over the floor: default %+.3f, Sonic %+.3f%s", x.standD, x.standS, x.standF and sformat(", PLANT_FLOOR %+.3f", x.standF) or "") or "")
        info("SM1 %s %-6s feet after the follower's settling time (%.1f s): default's p95 %.3f, its worst in the first %.1f s %.3f (the plan's fallback %.2f)%s", rname(hz),
            x.name, SETTLE, x.cp95s or 0, SETTLE, x.ctrmax or 0, SETTLE_MAX, (x.fland or 0) > 0 and sformat("; PLANT_FLOOR: %d frames at a step within %.1f s after a fall "
            .. "of the drawn root (a landing, JS2's first pairs) left out of its at-step rule, the highest %+.3f over the floor", x.fland, LAND_S, x.flandmax) or "")
    end
    for _, nm in ipairs({ "default", "half", "no_rims", "no_stitch" }) do
        local a = seams[nm]
        if W[nm] then
            local over = 0
            for _, v in ipairs(a.rims) do if v > 0.05 then over = over + 1 end end
            info("SM2 %s %-9s MET near ring %.6f at the steps / %.6f between, exact ring %.6f / %.6f; RIM %.4f / %.4f (between: p95 %.4f, over 0.05 in %.1f %% of %d frames); "
                .. "shin edge points left open at the steps %d (%d frames, %d of them at a step%s)", rname(hz), nm, a.near_pair, a.near_btw, a.exact_pair, a.exact_btw, a.rim_pair,
                a.rim_btw, p95(a.rims), #a.rims > 0 and 100 * over / #a.rims or 0, #a.rims, a.left, a.n, a.steps, a.steps == 0 and ": this rate draws none, so it is measured between the steps only" or "")
        end
    end
    info("%s: %d frames measured in %.0f ms%s", rname(hz), frames, res.ms, hz == 60 and sformat("; draw hashes (the verifier compares them with beta 1b's): plain Sonic %08x, "
        .. "the made body with NO_PLANT | NO_STITCH %08x; from the 4th frame on (after the create's own pair): plain Sonic %08x, the made body %08x",
        bit.band(gold_s, 0xFFFFFFFF) % 4294967296, bit.band(gold_f, 0xFFFFFFFF) % 4294967296, bit.band(gold_s4, 0xFFFFFFFF) % 4294967296,
        bit.band(gold_f4, 0xFFFFFFFF) % 4294967296) or "")
    for _, w in ipairs(all) do gsa1.Destroy(w.id) end
end

-- ---- THE GATES (5.7 through the real paths; each line names every rate's worst) ----------------------------------------------------------------------------------------------
local gj1_bad, gc_bad, fl_bad, met_bad, rim_bad, left_bad, gj1_worst = {}, {}, {}, {}, {}, {}, { 0, "" }
local gc_settle, fl_land = {}, {}
for _, res in ipairs(RES) do
    local rn = rname(res.hz)
    for _, x in ipairs(res.seg) do
        if MOVING[x.name] then
            local rz, rp, ra = ratio(x.zD, x.zN), ratio(x.pD, x.pN), ratio(x.aD, x.aN)
            local w = math.max(rz, rp, ra)
            if w > gj1_worst[1] then gj1_worst = { w, sformat("%s %s", rn, x.name) } end
            if rz > 1.10 or rp > 1.10 or ra > 1.10 then gj1_bad[#gj1_bad + 1] = sformat("%s %s: z %.2f p %.2f a %.2f", rn, x.name, rz, rp, ra) end
        end
        -- (fix-gsa1: the plan's p95 0.30 assumes a body shaped like Sonic's; this made body's joints are the script's own, so its lowest point alone moves
        -- against Sonic's by NO_PLANT's spread, which no smooth plant can take away (that was the push, J1). Its bound: 0.30, or that own spread + 0.05 where it
        -- is larger. The plan's 0.30 on Sonic-shaped bodies is LIB's JF2 and the verifiers' runs on the owner's folders, 5.5)
        local gcb = math.max(0.30, (x.np95c or 0) + 0.05)
        x.gcb = gcb
        -- (b1b2-finish) the plan's 5.7 fallback in the follower's settling time (SETTLE above, with the measurement)
        local settled = x.cp95 > gcb and (x.cp95s or huge) <= gcb and (x.ctrmax or huge) <= SETTLE_MAX
        if settled then gc_settle[#gc_settle + 1] = sformat("%s %s: p95 %.3f of every frame, %.3f after %.1f s (bound %.3f), the first %.1f s at most %.3f (%.2f)", rn, x.name, x.cp95,
            x.cp95s, SETTLE, gcb, SETTLE, x.ctrmax, SETTLE_MAX) end
        if abs(x.cmean) > 0.10 or (x.cp95 > gcb and not settled) then gc_bad[#gc_bad + 1] = sformat("%s %s: mean %+.3f p95 %.3f (bound %.3f; after %.1f s %.3f, the first %.1f s at most %.3f)",
            rn, x.name, x.cmean, x.cp95, gcb, SETTLE, x.cp95s or 0, SETTLE, x.ctrmax or 0) end
        local blo = x.devS and math.min(x.devS.lo - 0.25, x.devN.lo - 0.02) or 0
        local bhi = x.devS and math.max(x.devS.hi + 0.25, x.devN.hi + 0.02) or 0
        if (x.fland or 0) > 0 then fl_land[#fl_land + 1] = sformat("%s %s: %d (the highest %+.3f)", rn, x.name, x.fland, x.flandmax) end
        if x.fmean and x.fn > 0 and ((x.fsn > 0 and (x.fsm > 0.15 or x.fshi95 > 0.35)) or x.devF.lo < blo or x.devF.hi > bhi) then
            fl_bad[#fl_bad + 1] = sformat("%s %s: at a step (%d) mean %+.3f, 95th percentile %+.3f; between %+.3f .. %+.3f (bounds %+.3f .. %+.3f: Sonic's %+.3f .. %+.3f, NO_PLANT's %+.3f .. %+.3f)",
                rn, x.name, x.fsn, x.fsm, x.fshi95, x.devF.lo, x.devF.hi, blo, bhi, x.devS.lo, x.devS.hi, x.devN.lo, x.devN.hi)
        end
    end
    for _, nm in ipairs({ "default", "half" }) do
        local a = res.seams[nm]
        local met = math.max(a.near_pair, a.near_btw, a.exact_pair, a.exact_btw)
        if met > 1e-6 then met_bad[#met_bad + 1] = sformat("%s %s: near %.6f / %.6f, exact %.6f / %.6f", rn, nm, a.near_pair, a.near_btw, a.exact_pair, a.exact_btw) end
        if a.rim_pair > 0.02 or a.rim_btw > 0.05 then
            local over = 0
            for _, v in ipairs(a.rims) do if v > 0.05 then over = over + 1 end end
            rim_bad[#rim_bad + 1] = sformat("%s %s: %.4f at the steps (%d frames), %.4f between (p95 %.4f, over 0.05 in %.1f %%)", rn, nm, a.rim_pair, a.steps, a.rim_btw, p95(a.rims),
                #a.rims > 0 and 100 * over / #a.rims or 0)
        end
        if a.left > 0 then left_bad[#left_bad + 1] = sformat("%s %s: %d", rn, nm, a.left) end
    end
end
check(#RES > 0 and #gj1_bad == 0, "SM1 GJ1 through mesh.Position: the default (feet like Sonic's own) at most 1.10 times NO_PLANT in z, p and a, in the walk, jog, run, sprint and turn, "
    .. "at %d rates (the worst %.3f, %s)%s", #RES, gj1_worst[1], gj1_worst[2], #gj1_bad > 0 and (": over in " .. table.concat(gj1_bad, "; ")) or "")
do
    local worst_gc = { -huge, "none" }
    for _, res in ipairs(RES) do
        for _, x in ipairs(res.seg) do
            if x.gcb and x.cp95 - x.gcb > worst_gc[1] then
                worst_gc = { x.cp95 - x.gcb, sformat("%s %s: mean %+.3f, p95 %.3f, bound %.3f, NO_PLANT's own spread %.3f", rname(res.hz), x.name, x.cmean, x.cp95, x.gcb, x.np95c or 0) }
            end
        end
    end
    check(#RES > 0 and #gc_bad == 0, "SM1 GC (the owner's answer 44: like Sonic's own, never snapped to the floor): the default's lowest point on plain Sonic's own, |mean| <= 0.10 and p95 <= 0.30 "
        .. "(or this made body's own spread + 0.05 where larger: its shape is not Sonic's) in every segment, every rate, or the plan's fallback in the follower's settling time "
        .. "(the first %.1f s within %.2f, after it the bound) (the nearest the bound: %s)%s%s", SETTLE, SETTLE_MAX, worst_gc[2],
        #gc_settle > 0 and ("; by the fallback: " .. table.concat(gc_settle, "; ")) or "", #gc_bad > 0 and (": not in " .. table.concat(gc_bad, "; ")) or "")
end
if FLOOR then
    check(#fl_bad == 0, "SM1 GC (PLANT_FLOOR, the Review's R.3 rule): on the floor in the frames drawn at a game step (over it: mean <= 0.15, 95th percentile <= 0.35; U draws "
        .. "none; the %.1f s after a fall of the drawn root left out, a landing's own pairs as LIB's JS2 leaves them) and between steps within plain Sonic's own dip and lift "
        .. "+ 0.25 (or the made body's own, NO_PLANT's, + 0.02 where larger), every segment and rate%s%s", LAND_S,
        #fl_land > 0 and ("; frames left out after a fall: " .. table.concat(fl_land, "; ")) or "", #fl_bad > 0 and (": not in " .. table.concat(fl_bad, "; ")) or "")
else
    check(false, "SM1 GC PLANT_FLOOR: not measured: this module has no SKIN_ANIM_PLANT_FLOOR")
end
check(#RES > 0 and #met_bad == 0, "SM2 GW1 MET through mesh.Position: the ring 0.002 apart at rest (thigh > knee) and the exact ring (shoe > toe) bit-equal in every frame, type 2 and halfway%s",
    #met_bad > 0 and (": open in " .. table.concat(met_bad, "; ")) or "")
local rim_steps_ok = true
for _, res in ipairs(RES) do for _, nm in ipairs({ "default", "half" }) do if res.seams[nm].rim_pair > 0.02 then rim_steps_ok = false end end end
check(#RES > 0 and #rim_bad == 0, "SM2 GW2 RIM through mesh.Position: the shin's open edge 0.12 inside the knee piece (knee > shin) within 0.02 of its held place at the game's steps and 0.05 between, "
    .. "type 2 and halfway%s%s", #rim_bad > 0 and (": over in " .. table.concat(rim_bad, "; ")) or "",
    (#rim_bad > 0 and rim_steps_ok) and " (held at every step, open between them: the frames between two steps do not put the edge back on the knee piece)" or "")
check(#RES > 0 and #left_bad == 0, "SM2 GW3 LEFT: no point of the held edge left open at the game's steps%s", #left_bad > 0 and (": " .. table.concat(left_bad, "; ")) or "")

-- SM3: NO_RIMS opens the held edge again (where the motion opens it without the stitch); PLANT_FLOOR puts the lowest point on the floor at a stand
if NO_RIMS then
    local opened, rows = 0, {}
    for _, res in ipairs(RES) do
        local nr, ns = res.seams.no_rims, res.seams.no_stitch
        local o1, o0 = math.max(nr.rim_pair, nr.rim_btw), math.max(ns.rim_pair, ns.rim_btw)
        rows[#rows + 1] = sformat("%s %.3f (without the stitch %.3f)", rname(res.hz), o1, o0)
        if o1 > 0.05 then opened = opened + 1 end
    end
    check(opened == #RES, "SM3 gsa1.SetCharOption(COPT_SKIN_ANIM, NO_RIMS) opens the held edge again at every rate: RIM %s", table.concat(rows, ", "))
else
    check(false, "SM3 NO_RIMS: not measured: this module has no SKIN_ANIM_NO_RIMS")
end
if FLOOR then
    local ok3, rows = true, {}
    for _, res in ipairs(RES) do
        for _, x in ipairs(res.seg) do
            if x.name == "stand" and x.standF then
                rows[#rows + 1] = sformat("%s: PLANT_FLOOR %+.3f, the default %+.3f, plain Sonic %+.3f", rname(res.hz), x.standF, x.standD, x.standS)
                if abs(x.standF) > 0.05 or abs(x.standD - x.standS) > 0.05 then ok3 = false end
            end
        end
    end
    check(ok3 and #rows > 0, "SM3 at a stand, the lowest point over the floor: PLANT_FLOOR on it (within 0.05), the default on plain Sonic's own (within 0.05): %s", table.concat(rows, "; "))
end

-- SM3: gsa1.SetCharOption's value (bind_interact.cpp, as SetGameOption: a whole number -1000000 .. 4294967295; one past 2^31 - 1 goes to libsa1 as its 32 bits)
local rw = wear("range", 0)
if check(rw ~= nil and rw.ok, "SM3 a wearer for the option's range") then
    for _ = 1, 40 do gsa1.Tick(rw.id, 0, 0, 0, 0, 1 / 60, true) end
    -- SM4 (the frame read-out): the new fields of sa1_skin_frame_info
    local fr = gsa1.SkinFrame(rw.id)
    check(type(fr) == "table" and fr.rims_held ~= nil and fr.plant_target ~= nil and (tonumber(fr.rims_held) or 0) >= 2 * RING, "SM4 gsa1.SkinFrame's new fields: rims_held %s (the two shin "
        .. "edges: %d), plant_target %s, plant_shift %s", tostring(fr and fr.rims_held), 2 * RING, tostring(fr and fr.plant_target), tostring(fr and fr.plant_shift))
    local taken, refused = {}, {}
    for _, v in ipairs({ 0, 36, -1, -1000000, 1000000, 0x1000000, 0x2000000, 36 + 0x2000000 + 0x1000000, 4294967295 }) do
        local r1, m1, c1 = gsa1.SetCharOption(rw.id, S.COPT_SKIN_ANIM, v)
        taken[#taken + 1] = sformat("%.0f %s", v, r1 == true and "taken" or ("refused (" .. tostring(m1) .. ", " .. tostring(c1) .. ")"))
        if r1 ~= true then taken.bad = true end
    end
    for _, v in ipairs({ 4294967296, 1.5, -1000001, 0x100000000 + 36 }) do
        local r1, m1, c1 = gsa1.SetCharOption(rw.id, S.COPT_SKIN_ANIM, v)
        refused[#refused + 1] = sformat("%s %s", tostring(v), r1 == nil and ("nil, \"" .. tostring(m1) .. "\"") or tostring(r1))
        if not (r1 == nil and m1 == "SetCharOption(id, option, value)" and c1 == nil) then refused.bad = true end
    end
    check(not taken.bad, "SM3 gsa1.SetCharOption(id, COPT_SKIN_ANIM, v) takes every whole number -1000000 .. 4294967295: %s", table.concat(taken, ", "))
    check(not refused.bad, "SM3 and refuses the rest with nil and its usage line, no code (as beta 1b's refusal): %s", table.concat(refused, ", "))
    -- 4294967295 reaches libsa1 as -1 (its 32 bits): two wearers, one sent each, draw the same
    local X, Y = wear("minus_one", -1), wear("all_bits", 4294967295)
    if check(X ~= nil and X.ok and Y ~= nil and Y.ok, "SM3 two wearers sent -1 and 4294967295 (%s, %s)", X and X.why or "?", Y and Y.why or "?") then
        local same, n = true, 0
        for f = 1, 60 do
            for _, w in ipairs({ X, Y }) do gsa1.Tick(w.id, 0, f > 20 and 1 or 0, 0, 0, 1 / 60, true) end
            if emit(X) and emit(Y) then
                n = n + 1
                if X.nv ~= Y.nv then same = false end
                for q = 1, 3 * X.nv do if X.cap[q] ~= Y.cap[q] then same = false break end end
            end
        end
        check(same and n > 0, "SM3 -1 and 4294967295 are one value to libsa1: the two draws equal in all %d frames", n)
    end
    if X then gsa1.Destroy(X.id) end
    if Y then gsa1.Destroy(Y.id) end
    gsa1.Destroy(rw.id)
end

-- SM4 (the per-wearer lines): libsa1's self-check lines of section 9 written at run time
for _, l in ipairs(gsa1.PollLog and gsa1.PollLog() or {}) do WLINES[#WLINES + 1] = l end
local function has(sub)
    for _, l in ipairs(WLINES) do if string.find(l, sub, 1, true) then return l end end
    return nil
end
local want = { "feet like Sonic's own (smooth)", "feet always on the floor (smooth)", "feet off", "no push", "rim points held" }
local miss = {}
for _, sub in ipairs(want) do
    local l = has(sub)
    if l then info("libsa1 said: %s", l) else miss[#miss + 1] = sub end
end
check(#miss == 0, "SM4 libsa1's per-wearer lines of section 9 at run time (feet like Sonic's own / always on the floor / off, no push, rim points held)%s",
    #miss > 0 and (": missing \"" .. table.concat(miss, "\", \"") .. "\"") or "")
local rl = has("rim points held")
local rn = rl and tonumber(string.match(rl, "(%d+) rim points held"))
check(rn == nil or rn == 2 * RING, "SM4 its rim count is the made body's: %s of %d", tostring(rn), 2 * RING)
local rok = gsa1.SkinRelease(ID)
info("the made body released: %s", tostring(rok))
return checks, fails
