-- feat_skinload_real.lua: run by feat_skinmodel_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open through
-- tests/luajit_base.hpp, lua_shared.dll read only), after tests/feat_skinsmooth_real.lua. 1.0.0-beta1b2, lane jit-gsa1: THE OWNER'S LOG OF 2026-11-21 (nine skin
-- folders, six of them Mod Loader mods with 86 model files; frames of 0.25-1.3 s while each skin was checked, beside frames of 29-35 s that came from elsewhere).
-- The addon's own skin files load as the game loads them (feat/sh_skin*.lua, cl_skinpics.lua, cl_skinsfile.lua, cl_skinsmod.lua), on NINE LARGE SKIN FOLDERS this
-- script makes from numbers in the harness's made folder (host_made_data: six skin.ini skins and three Mod Loader mods, each 22 model files of about 1.6 MB and
-- four 512 x 512 pictures, read through the harness's read-only DATA library); then the frames as the game runs them, 60 a second: the one-frame timer (the
-- load's first step), every Think hook, the module's own polls. Each frame's G-SA1 skin work is measured.
--   LD1  every skin checked, none refused; the load spread over frames (feat/cl_skinsfile.lua's job, F.BUDGET_MS a frame) and the module's checks on its own
--        thread (gsa1.SkinCheckStart / SkinCheckPoll: the feature skin_async); NO FRAME OVER 8 MS of G-SA1's skin work on the FIRST load, by the game thread's
--        own processor time (host_cpu_ms), its wall time printed beside it (fix-gsa1: no second try); the Mod Loader mods' SHA-256 made on the module's thread
--   LD2  the same results: each skin's report from the module's thread equals gsa1.SkinCheck's of the same bytes on the game thread, field by field
--   LD3  the load's one log line, with its numbers filled at run time (frames, checks, the worst frame, the module's thread)
--   LD4  a look in the skins folder while the load runs costs one look (fix-gsa1): during the load's own look it finishes that look; while it checks it runs
--        beside it and the check under way is kept; a spawn by saved name; the same results; the module's thread's own answers (state, an unknown job)
--   LD5  the check thread's end after its idle time: checks started while it ends are all answered (fix-gsa1)
-- A world (plain Sonic, gsa1.Tick and Render) is ticked and drawn in the same frames. EVERY file here is made by this script from numbers: no byte of a game or
-- a mod. The one table taken from the game is Sonic's Dreamcast body's parent list (73 numbers, as tests/feat_skinmodel_real.lua uses it: libsa1 tells a body by
-- its parent list). util.SHA256 is Garry's Mod's native function; here it is the module's own SHA-256 (host_sha256), a real hash with its real cost.
-- Globals from the test: HOST = { gdi, addon_lua, args }, host_write, host_read, host_load, host_sleep, host_clock, host_made_data, host_cpu_ms, host_sha256,
-- host_setenv. Returns checks, fails.
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
info("feat_skinload_real.lua: the custom skins' load, a step a frame (Garry's Mod's LuaJIT %s)", tostring(jit and jit.version))
if not (gsa1 and gsa1.SkinCheck and host_made_data) then
    check(false, "the module's gsa1.SkinCheck and the harness's host_made_data are here")
    return checks, fails
end
local clock, floor, sqrt = host_clock, math.floor, math.sqrt
local band, bxor, rshift = bit.band, bit.bxor, bit.rshift

-- ---- the builders (as tests/feat_skinsmooth_real.lua's: this project's own code) -------------------------------------------------------------------------------------------
local schar, concat = string.char, table.concat
local function u16(v) v = v % 65536 return schar(v % 256, floor(v / 256)) end
local function u32(v) v = v % 4294967296 return schar(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216) % 256) end
local function be32(v) v = v % 4294967296 return schar(floor(v / 16777216) % 256, floor(v / 65536) % 256, floor(v / 256) % 256, v % 256) end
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

-- ---- THE MADE SKINS (this script's numbers on Sonic's parent list) ----------------------------------------------------------------------------------------------------------
local SONIC_PARENTS = { -1, 0, 1, 1, 3, 3, 1, 1, 7, 8, 1, 1, 11, 12, 12, 14, 15, 15, 12, 18, 19, 19, 12, 22, 1, 24, 25, 26, 27, 27, 27, 30, 30, 26, 25, 1, 35, 36, 37,
                        38, 38, 38, 41, 41, 37, 36, 1, 46, 47, 48, 49, 49, 49, 52, 48, 47, 1, 56, 57, 58, 59, 59, 59, 62, 58, 57, 1, 66, 67, 67, 1, 70, 71 }
local RING = 12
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
-- a tube from the first ring to the last in n rings (a large file: many points)
local function tube(a, z, n, wob)
    local pts, tris = {}, {}
    for k = 0, n - 1 do
        local t = k / (n - 1)
        local cx, cy, cz = a[1] + (z[1] - a[1]) * t, a[2] + (z[2] - a[2]) * t, a[3] + (z[3] - a[3]) * t
        local r = a[4] + (z[4] - a[4]) * t + (wob or 0) * math.sin(k * 0.7)
        for i = 0, RING - 1 do
            local th = 2 * math.pi * i / RING
            pts[#pts + 1], pts[#pts + 2], pts[#pts + 3] = cx + math.cos(th) * r, cy, cz + math.sin(th) * r
        end
    end
    for k = 0, n - 2 do
        for i = 0, RING - 1 do
            local p, q = k * RING + i, k * RING + (i + 1) % RING
            tris[#tris + 1], tris[#tris + 2], tris[#tris + 3] = p, p + RING, q
            tris[#tris + 1], tris[#tris + 2], tris[#tris + 3] = q, p + RING, q + RING
        end
    end
    return pts, tris
end
local function body_fig(n)
    local fig = { nodes = {}, models = {} }
    local model_of, tex = {}, 0
    local function add(node, pts, tris)
        fig.models[#fig.models + 1] = { pts = pts, tris = tris, tex = tex }
        model_of[node] = #fig.models
        tex = tex + 1
    end
    add(10, box(0.7))
    add(22, box(0.6))
    for _, nd in ipairs({ 34, 33, 45, 44 }) do add(nd, box(0.25)) end
    for side = 1, 2 do
        local o = (side - 1) * 10
        add(55 + o, tube({ 0, 0, 0, 0.36 }, { 0, -1.8, 0, 0.35 }, n))
        add(54 + o, tube({ 0, 0, 0, 0.352 }, { 0, -0.8, 0, 0.35 }, n))
        add(51 + o, tube({ 0, 0.77, 0, 0.30 }, { 0, 0.05, 0, 0.28 }, n))
        add(52 + o, tube({ 0, -0.05, -0.25, 0.22 }, { 0, -0.05, 0.30, 0.22 }, n))
        add(53 + o, tube({ 0, 0.08, -0.25, 0.22 }, { 0, 0.02, 0.15, 0.14 }, n))
    end
    for i, par in ipairs(SONIC_PARENTS) do
        local nd = i - 1
        local w, pw = WREST[nd], par >= 0 and WREST[par] or { 0, 0, 0 }
        fig.nodes[i] = { parent = par, model = model_of[nd], pos = { w[1] - pw[1], w[2] - pw[2], w[3] - pw[3] } }
    end
    return fig
end
local t_make = clock()
local BODY = sa1mdl(body_fig(100))
local BALL = sa1mdl({ nodes = { { parent = -1, model = 1 } }, models = { { pts = { 4.25, 0, 0, -4.25, 0, 0, 0, 4.25, 0, 0, -4.25, 0, 0, 0, 4.25, 0, 0, -4.25 },
                                                                           tris = { 0, 2, 4, 2, 1, 4, 1, 3, 4, 3, 0, 4, 2, 0, 5, 1, 2, 5, 3, 1, 5, 0, 3, 5 }, tex = 16 } } })
local PARTS = {}
for k = 1, 20 do
    local pts, tris = tube({ 0, 0, 0, 0.2 + k * 0.01 }, { 0, 1 + k * 0.05, 0, 0.15 }, 60, 0.01 * k)
    PARTS[k] = sa1mdl({ nodes = { { parent = -1, model = 1 } }, models = { { pts = pts, tris = tris, tex = 20 + k } } })
end
-- a 512 x 512 RGBA picture, stored (no compression: a large file), with its CRCs
local CRC = {}
for i = 0, 255 do
    local c = i
    for _ = 1, 8 do if band(c, 1) == 1 then c = bxor(rshift(c, 1), 0xEDB88320) else c = rshift(c, 1) end end
    CRC[i] = c
end
local function crc32(s)
    local c = 0xFFFFFFFF
    for i = 1, #s do c = bxor(CRC[band(bxor(c, s:byte(i)), 255)], rshift(c, 8)) end
    return bxor(c, 0xFFFFFFFF) % 4294967296
end
local function adler32(s)
    local a, b = 1, 0
    for i = 1, #s do
        a = (a + s:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return b * 65536 + a
end
local function chunk(kind, data) return be32(#data) .. kind .. data .. be32(crc32(kind .. data)) end
local function png(w, h, k)
    local px = {}
    for x = 0, w - 1 do px[#px + 1] = schar((x * 3 + k * 40) % 256, (x * 7) % 256, (k * 60) % 256, 255) end
    local row = "\0" .. concat(px)
    local raw = string.rep(row, h)
    local blocks, pos = {}, 1
    while pos <= #raw do
        local part = raw:sub(pos, pos + 65534)
        pos = pos + #part
        blocks[#blocks + 1] = schar(pos > #raw and 1 or 0) .. u16(#part) .. u16(65535 - #part) .. part
    end
    local z = "\120\1" .. concat(blocks) .. be32(adler32(raw))
    return "\137PNG\r\n\26\n" .. chunk("IHDR", be32(w) .. be32(h) .. "\8\6\0\0\0") .. chunk("IDAT", z) .. chunk("IEND", "")
end
local PNGS = {}
for k = 1, 4 do PNGS[k] = png(512, 512, k) end
-- util.SHA256: Garry's Mod's is native; here the module's own SHA-256 (host_sha256, bind_skinmodel.cpp), a real hash that costs its time on the game thread
-- (fix-gsa1: v-gsa1's MEDIUM 3, the first version's stand-in cost nothing); the manifests are written with it. Without host_sha256 (an older harness) the stand-in
local function sha_stand_in(s)
    local h = #s
    for i = 1, #s, math.max(1, floor(#s / 64)) do h = (h * 33 + s:byte(i)) % 4294967296 end
    return string.rep(string.format("%08x", h), 8)
end
local sha_real = host_sha256 ~= nil
local SHA = sha_real and host_sha256 or sha_stand_in
local SHA_GAME = { n = 0, bytes = 0 }        -- (what the addon hashed on the game thread: util.SHA256's calls)
util = util or {}
util.SHA256 = function(s)
    SHA_GAME.n, SHA_GAME.bytes = SHA_GAME.n + 1, SHA_GAME.bytes + #s
    return SHA(s)
end
if sha_real then
    check(host_sha256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" and host_sha256("") == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        and #host_sha256(string.rep("a", 1000)) == 64, "util.SHA256 here is a real SHA-256 (the module's own, FIPS 180-4's vectors \"abc\" and \"\")")
end

local SK = "gsa1/skins/sonic/"
local made, bytes_made = {}, 0
local function put(rel, data)
    local ok, why = host_made_data("write", rel, data)
    if not ok then error("host_made_data write " .. rel .. ": " .. tostring(why)) end
    bytes_made = bytes_made + #data
    made[#made + 1] = rel
end
local mk_ok, mk_err = host_made_data("reset")
if not check(mk_ok == true, "the made folder (host_made_data reset: %s)", tostring(mk_err or "ok")) then return checks, fails end
local NAMES = {}
local CRLF = "\r\n"
for s = 1, 9 do
    local modl = s > 6
    local folder = SK .. string.format("Load Test %d", s)
    NAMES[s] = string.format("Load Test %d", s)
    local files = { { "figure/sonic/body.sa1mdl", BODY }, { "figure/sonic/ball.sa1mdl", BALL } }
    for k = 1, 20 do files[#files + 1] = { string.format("figure/sonic/part_%02d.sa1mdl", k), PARTS[k] } end
    local index = {}
    for k = 1, 4 do
        files[#files + 1] = { string.format("textures/SONIC/pic_%d.png", k), PNGS[k] }
        index[#index + 1] = string.format("%d,pic_%d.png", 4000 + k, k)
    end
    files[#files + 1] = { "textures/SONIC/index.txt", concat(index, CRLF) .. CRLF }
    if modl then
        local fl = { "name=CHRMODELS_test", "game=SADX", "[Exports]", "___SONIC_OBJECTS=modelarray", "[Files]" }
        for _, f in ipairs(files) do
            if string.find(f[1], "%.sa1mdl$") then fl[#fl + 1] = f[1] .. "=basicdxmodel" end
        end
        fl[#fl + 1] = "[Item0]"
        fl[#fl + 1] = "Export=___SONIC_OBJECTS"
        fl[#fl + 1] = "Index=0"
        fl[#fl + 1] = "Label=lbl_load_test"
        files[#files + 1] = { "data/chr.ini", concat(fl, CRLF) .. CRLF }
        files[#files + 1] = { "mod.ini", concat({ "Name=Load Test Mod " .. s, "Author=The Test", "Version=1", "CHRMODELSData=data/chr.ini" }, CRLF) .. CRLF }
        local man = {}
        for _, f in ipairs(files) do man[#man + 1] = string.gsub(f[1], "/", "\\") .. "\t" .. #f[2] .. "\t" .. SHA(f[2]) end
        files[#files + 1] = { "mod.manifest", concat(man, CRLF) .. CRLF }
    else
        files[#files + 1] = { "skin.ini", concat({ "skin_for=Sonic", "char_name=Load Test " .. s, "char_color=2050c0" }, CRLF) .. CRLF }
    end
    for _, f in ipairs(files) do put(folder .. "/" .. f[1], f[2]) end
end
info("made: 9 skin folders (6 skin.ini skins, 3 Mod Loader mods), %d files, %d bytes (each: a body of %d bytes, a ball, 20 parts of about %d bytes, 4 pictures of %d bytes), in %.0f ms",
    #made, bytes_made, #BODY, #PARTS[1], #PNGS[1], (clock() - t_make) * 1000)

-- ---- the client's stand-ins (as tests/feat_skinsmod_folder.lua), the hooks and the one-frame timer kept and run ---------------------------------------------------------
GSA1 = {}
CLIENT, SERVER = true, false
local CV = {}
CV.__index = CV
function CV:GetString() return self.v end
function CV:GetInt() return floor(tonumber(self.v) or 0) end
function CV:GetFloat() return tonumber(self.v) or 0 end
function CV:GetBool() return (tonumber(self.v) or 0) ~= 0 end
function CV:SetString(s) self.v = tostring(s) end
local convars = {}
function CreateClientConVar(name, d) convars[name] = convars[name] or setmetatable({ v = tostring(d) }, CV) return convars[name] end
CreateConVar = CreateClientConVar
function GetConVar(n) return convars[n] end
function RunConsoleCommand(n, v) if convars[n] then convars[n].v = tostring(v) end end
local hooks = {}
hook = { Add = function(ev, id, fn) hooks[ev] = hooks[ev] or {} hooks[ev][id] = fn end, Remove = function(ev, id) if hooks[ev] then hooks[ev][id] = nil end end, Run = function() end }
cvars = { AddChangeCallback = function() end }
concommand = { Add = function() end }
local pending = {}
timer = { Simple = function(_, fn) pending[#pending + 1] = fn end, Create = function() end, Remove = function() end, Exists = function() return false end }
SysTime, RealTime, CurTime = host_clock, host_clock, host_clock
local frame_no = 0
FrameNumber = function() return frame_no end
cookie = { GetNumber = function(_, d) return d end, GetString = function(_, d) return d end, Set = function() end }
GSA1.CONVARS = {}
function GSA1.ConVar(name, default, help, lo, hi) local c = CreateClientConVar(name, default) GSA1.CONVARS[name] = { cv = c, default = tostring(default) } return c end
GSA1.CHARACTERS = { { kind = 0, name = "sonic", title = "Sonic" } }
GSA1.CHARACTER_ALIASES = {}
function GSA1.KindByName(n) return n == "sonic" and 0 or nil end
GSA1.mod = true
local logged = {}
function GSA1.Log(kind, f, ...)
    local ok, text = pcall(string.format, f, ...)
    logged[#logged + 1] = ok and text or tostring(f)
end
local function said(prefix, from)
    for i = #logged, from or 1, -1 do
        if string.sub(logged[i], 1, #prefix) == prefix then return logged[i] end
    end
    return nil
end
-- the disc (the earlier scripts of this state loaded it: then it is ready at once)
if gsa1.Init and gsa1.IsReady and not gsa1.IsReady() then
    gsa1.Init()
    for _ = 1, 120000 do
        local st = gsa1.InitPoll and gsa1.InitPoll()
        if gsa1.IsReady() or (st and st ~= "loading" and st ~= "ready") then break end
        host_sleep(1)
    end
end
if not check(gsa1.IsReady and gsa1.IsReady(), "the disc is loaded (the module's session)") then return checks, fails end
local async = gsa1.SkinCheckStart ~= nil and gsa1.SkinCheckPoll ~= nil
info("the module %s: the check on its own thread (feature skin_async %s): %s", tostring(gsa1.VERSION), tostring(gsa1.FEATURES and gsa1.FEATURES.skin_async), async and "yes" or "no")

local function load(rel)
    local src = host_read(HOST.addon_lua .. "/" .. rel)
    if not src then return false, "cannot read " .. rel end
    local fn, err = host_load(src, rel)
    if not fn then return false, err end
    return pcall(fn)
end
check(host_made_data("use") == true, "the read-only DATA library on the made folder")
-- file.AsyncRead (fix-gsa1): Garry's Mod's reads a file on its own thread and calls back on the game thread in a later frame. Here: host_async_read (the
-- harness's one open function, a thread that reads the file whole), the callbacks called once a frame by the frames below (async_pump), before the timers and
-- the hooks. ASYNC_MODE (LD6) makes it misbehave on purpose: "never" (no answer), "status" (an error status), "short" (fewer bytes)
FSASYNC_OK = 0
local AQ, ASYNC_MODE, ASYNC_ASKED = {}, nil, 0
if host_async_read and host_async_take then
    file.AsyncRead = function(name, path, cb)
        ASYNC_ASKED = ASYNC_ASKED + 1
        local id, why = host_async_read(name, path)
        if not id then return -1 end
        AQ[#AQ + 1] = { id = id, name = name, path = path, cb = cb }
        return FSASYNC_OK
    end
end
local function async_pump()
    if #AQ == 0 then return end
    local keep = {}
    for _, q in ipairs(AQ) do
        local st, data = host_async_take(q.id)
        if st == nil then
            keep[#keep + 1] = q
        elseif ASYNC_MODE ~= "never" then
            if ASYNC_MODE == "status" then st, data = -4, nil elseif ASYNC_MODE == "short" then data = string.sub(data, 1, math.max(0, #data - 1)) end
            q.cb(q.name, q.path, st, data)
        end
    end
    AQ = keep
end
local FILES = { "gsa1/feat/sh_skinhud.lua", "gsa1/feat/sh_skinpics.lua", "gsa1/feat/sh_skins.lua", "gsa1/feat/sh_skinsini.lua", "gsa1/feat/sh_skinsmod.lua",
                "gsa1/feat/cl_skinpics.lua", "gsa1/feat/cl_skinsfile.lua", "gsa1/feat/cl_skinsmod.lua" }
local t_load = clock()
for _, f in ipairs(FILES) do
    local ok, err = load(f)
    if not check(ok, "the addon's %s loads here (%s)", f, ok and "ok" or tostring(err)) then return checks, fails end
end
local F, K = GSA1.SkinsFile, GSA1.Skins
info("the addon's skin files loaded with the first look in the skins folder in %.0f ms (at load: no frame yet)", (clock() - t_load) * 1000)

-- ---- THE FRAMES: the one-frame timer, then every Think hook, 60 a second; G-SA1's skin work per frame ---------------------------------------------------------------------
-- Each frame is timed two ways (fix-gsa1; v-gsa1's MEDIUM 3): its wall time, and the game thread's own processor time in it (host_cpu_ms: the cycles this thread
-- ran, user and kernel, so a read from the file cache counts). The gate is G-SA1's own work: no frame of more than 8 ms of the thread's processor time, on the
-- FIRST load (no second try). A frame whose wall time is over 8 ms while its processor time is not is time the machine gave other programs (another build, a
-- disk): it is printed with its step and both numbers, and the line says how many. The first version judged wall time only and retried, so a busy machine
-- could make it fail, and the retry could hide a first load's long step.
-- A world is ticked and drawn in the same frames (fix-gsa1; v-gsa1's LOW 11): plain Sonic, gsa1.Tick and gsa1.Render(id, -1), as cl_character.lua does, so the
-- module's check thread runs beside a ticking world as in the game; that time is G-SA1's character work, not the skins', and is printed apart
local cpu = host_cpu_ms
local WORLD
if gsa1.Create and gsa1.Tick and gsa1.Render and Vector then
    local wid = gsa1.Create(0, Vector(0, 0, 64), 0)
    if not wid and host_flat_floor then
        -- (run alone, --script: no world loaded by an earlier script; the harness's flat floor then)
        host_flat_floor()
        wid = gsa1.Create(0, Vector(0, 0, 64), 0)
    end
    if wid then WORLD = { id = wid, ms = 0, frames = 0 } end
end
info("the frames: a world ticked and drawn beside the load: %s; the game thread's processor time: %s", WORLD and "plain Sonic (gsa1.Tick, gsa1.Render)" or "none (gsa1.Create gave none)",
    cpu and "host_cpu_ms" or "not here (wall time only)")
local function run_frames(max_frames)
    local r = { frames = 0, worst = 0, worst_i = 0, over8 = 0, over4 = 0, total = 0, hist = {}, cworst = 0, cworst_i = 0, cover8 = 0, ctotal = 0, busy = {}, steps = {} }
    for _ = 1, max_frames do
        r.frames = r.frames + 1
        frame_no = frame_no + 1
        if WORLD then
            local w0 = clock()
            gsa1.Tick(WORLD.id, 0, 0, 0, 0, 1 / 60, true)
            gsa1.Render(WORLD.id, -1)
            WORLD.ms, WORLD.frames = WORLD.ms + (clock() - w0) * 1000, WORLD.frames + 1
        end
        local c0 = cpu and cpu() or 0
        local f0 = clock()
        async_pump()
        local tl = pending
        pending = {}
        for _, fn in ipairs(tl) do fn() end
        for _, fn in pairs(hooks.Think or {}) do fn() end
        local ms = (clock() - f0) * 1000
        local cms = cpu and (cpu() - c0) or ms
        local step = F.job and tostring(F.job.step) or (F.loads[#F.loads] and tostring(F.loads[#F.loads].step)) or "-"
        r.total, r.ctotal = r.total + ms, r.ctotal + cms
        if ms > r.worst then r.worst, r.worst_i, r.worst_step, r.worst_cpu = ms, r.frames, step, cms end
        if cms > r.cworst then r.cworst, r.cworst_i, r.cworst_step = cms, r.frames, step end
        if ms > 8 then
            r.over8 = r.over8 + 1
            if cms <= 8 then
                r.nbusy = (r.nbusy or 0) + 1
                if #r.busy < 8 then r.busy[#r.busy + 1] = string.format("frame %d %.1f ms of which the thread's own %.2f ms (%s)", r.frames, ms, cms, step) end
            end
        end
        if cms > 8 then
            r.cover8 = r.cover8 + 1
            if #r.steps < 8 then r.steps[#r.steps + 1] = string.format("frame %d: the thread's own %.2f ms, wall %.1f ms (%s)", r.frames, cms, ms, step) end
        end
        if ms > 4 then r.over4 = r.over4 + 1 end
        local b = cms < 2 and "<2" or cms < 4 and "2-4" or cms < 6 and "4-6" or cms < 8 and "6-8" or cms < 16 and "8-16" or ">=16"
        r.hist[b] = (r.hist[b] or 0) + 1
        if not F.job and #F.queue == 0 and #pending == 0 and r.frames > 2 then break end
        local spent = (clock() - f0) * 1000
        if spent < 16.7 then host_sleep(16.7 - spent) end
    end
    r.async_line = F.async and string.format("file.AsyncRead: %d files (%d bytes) read off the game thread in all%s", F.async.used, F.async.bytes,
        F.async.off and (", then off: " .. F.async.off) or "") or "no F.async"
    local hs = {}
    for _, k in ipairs({ "<2", "2-4", "4-6", "6-8", "8-16", ">=16" }) do if r.hist[k] then hs[#hs + 1] = k .. " ms " .. r.hist[k] end end
    r.hist_words = concat(hs, ", ")
    r.busy_words = #r.busy > 0 and (": " .. concat(r.busy, "; ")) or ""
    r.step_words = #r.steps > 0 and (": " .. concat(r.steps, "; ")) or ""
    return r
end
-- the gate's words for one load
local function frames_line(R)
    return string.format("the thread's own time: the worst frame %.2f ms (frame %d, %s), over 8 ms %d%s; wall: the worst frame %.2f ms (frame %d, %s, of it the thread's own %.2f ms), "
        .. "over 8 ms %d, of them the machine's (the thread's own under 8 ms) %d%s", R.cworst, R.cworst_i, tostring(R.cworst_step), R.cover8, R.step_words, R.worst, R.worst_i,
        tostring(R.worst_step), tonumber(R.worst_cpu) or 0, R.over8, R.nbusy or 0, R.busy_words)
end
local function entries()
    local t = {}
    for _, row in ipairs(F.found or {}) do if row.entry then t[#t + 1] = row.entry end end
    return t
end
local log0 = #logged
local sha0n, sha0b = SHA_GAME.n, SHA_GAME.bytes
local R = run_frames(4000)
local sha_n, sha_b = SHA_GAME.n - sha0n, SHA_GAME.bytes - sha0b
local E = entries()
local nchk, nref = 0, 0
for _, e in ipairs(E) do
    if e.broken then nref = nref + 1 elseif e.checked then nchk = nchk + 1 end
end
info("LD1 the load: %d frames, G-SA1's skin work %.1f ms in all (the thread's own %.1f ms), the worst frame %.2f ms (frame %d), frames over 4 ms %d, over 8 ms %d; by the thread's "
    .. "own time a frame: %s%s", R.frames, R.total, R.ctotal, R.worst, R.worst_i, R.over4, R.over8, R.hist_words,
    WORLD and string.format("; the world beside it (plain Sonic ticked and drawn) %.1f ms in %d frames", WORLD.ms, WORLD.frames) or "")
check(#E == 9 and nchk == 9 and nref == 0, "LD1 the nine made skins found and checked, none refused (%d entries, %d checked, %d refused)", #E, nchk, nref)
check(R.frames >= 10 and R.total >= 20, "LD1 the load is spread over frames (%d frames, %.1f ms of work in all)", R.frames, R.total)
local LL = said("custom skins loaded (", log0 + 1)
info("LD3 %s", tostring(LL))
check(LL ~= nil and string.find(LL, "9 checked, 0 refused, 0 waiting", 1, true) ~= nil and string.find(LL, "1 look in the skins folder", 1, true) ~= nil,
    "LD3 the load's line: 9 checked, 0 refused, 1 look in the skins folder")
local worst_ll = LL and tonumber(string.match(LL, "at most ([%d%.]+) ms in one frame"))
local nthread = LL and tonumber(string.match(LL, "the module checked (%d+) on its own thread"))
check(worst_ll ~= nil and worst_ll > 0 and worst_ll <= R.worst + 0.5, "LD3 the line's worst frame (%s ms) is within what this script measured (%.2f ms: the line counts the job's own steps, the script every Think hook)",
    tostring(worst_ll), R.worst)
check(async and nthread == 9, "LD1 the module checked all nine on its own thread (%s; the module %s gsa1.SkinCheckStart)", tostring(nthread), async and "has" or "has NO")
-- LD1: no frame over 8 ms of G-SA1's own work, the FIRST load (no second try: fix-gsa1); the wall time printed beside it
check(R.cover8 == 0 and (cpu ~= nil or R.over8 == 0), "LD1 NO FRAME OVER 8 MS of G-SA1's skin work while nine large skins load, the first load: %s", frames_line(R))
check(not host_async_read or ((F.async.used or 0) >= 9 * 22 and not F.async.off and LL ~= nil and string.find(LL, "files read off the game thread (file.AsyncRead)", 1, true) ~= nil),
    "LD1 the model and picture files read off the game thread (file.AsyncRead: %d asked; %s)", ASYNC_ASKED, R.async_line)
-- the manifests' SHA-256 (the three Mod Loader mods): made on the module's thread inside the job (skin_async 2), equal to the manifests util.SHA256 wrote
do
    local eq, n3, ex = 0, 0, ""
    for i = log0 + 1, #logged do
        local l = logged[i]
        local nf, neq, ndiff = string.match(l, "mod%.manifest: (%d+) files, %d+ sizes equal; SHA%-256 equal for the (%d+) read so far.-; (%d+) differ")
        if nf then
            n3 = n3 + 1
            ex = l
            if tonumber(neq) >= 22 and tonumber(ndiff) == 0 then eq = eq + 1 end
        end
    end
    local ft = tonumber(gsa1.FEATURES and gsa1.FEATURES.skin_async) or 0
    -- (on the module's thread, the game thread hashes no model file during the load: util.SHA256 there only the mods' small text files, if any)
    check(eq >= 3 and eq == n3 and (ft < 2 or sha_b < 65536), "LD1 the three mods' model files: SHA-256 equal to their mod.manifest, none differs (%d of %d manifest lines, e.g. \"%s\"); "
        .. "util.SHA256 on the game thread during the load: %d calls, %d bytes (%s)", eq, n3, ex, sha_n, sha_b,
        ft >= 2 and "the model files hashed on the module's thread, skin_async 2" or "this module has no skin_async 2: all on the game thread")
end

-- ---- LD2: the same results: each report from the module's thread against gsa1.SkinCheck on the game thread, the same bytes ----------------------------------------------
local function canon(v, depth)
    if type(v) ~= "table" then return type(v) == "number" and string.format("%.9g", v) or tostring(v) end
    if (depth or 0) > 6 then return "{...}" end
    local keys = {}
    for k in pairs(v) do
        if k ~= "check_ms" and k ~= "pics_ms" then keys[#keys + 1] = k end
    end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local o = {}
    for _, k in ipairs(keys) do o[#o + 1] = tostring(k) .. "=" .. canon(v[k], (depth or 0) + 1) end
    return "{" .. concat(o, ",") .. "}"
end
local SP = GSA1.SkinPics
local same, diff_at = 0, {}
for i, e in ipairs(E) do
    local files = F.ReadModels(e, "check")
    local extra = { files = files, items = e.items }
    for k, v in pairs(SP.DescFields(e, "check")) do extra[k] = v end
    local ok, rep = gsa1.SkinCheck(K.DescOf(e, extra))
    if ok == true and type(e.report) == "table" and canon(rep) == canon(e.report) then same = same + 1 else diff_at[#diff_at + 1] = tostring(i) end
end
check(#E == 9 and same == 9, "LD2 the same reports: the module's thread's equal gsa1.SkinCheck's of the same bytes on the game thread, field by field, for %d of %d skins%s", same, #E,
    #diff_at > 0 and (" (not equal: " .. concat(diff_at, ", ") .. ")") or "")

-- ---- LD4: a look meanwhile costs one look (fix-gsa1; v-gsa1's LOW 4), with the same results; the thread's own answers ---------------------------------------------------
local BEFORE = {}
for _, e in ipairs(E) do BEFORE[e.id] = canon(e.report) end
local function fresh_job(why)
    for _, e in ipairs(entries()) do K.Unregister(e.id) end
    F.found, F.queue = {}, {}
    return F.StartJob(why, why)
end
local function results()
    local n, eq = 0, 0
    for _, e in ipairs(entries()) do
        if e.checked and not e.broken then n = n + 1 end
        if BEFORE[e.id] and BEFORE[e.id] == canon(e.report) then eq = eq + 1 end
    end
    return n, eq
end
local function timed(fn)
    local c0, t0 = cpu and cpu() or 0, clock()
    fn()
    local ms = (clock() - t0) * 1000
    return ms, cpu and (cpu() - c0) or ms
end
-- (a) during the load's own look: that look is finished in this frame and is this look; the checks go on a step a frame
do
    local l4 = #logged
    local j = fresh_job("the test, a look during its look")
    frame_no = frame_no + 1
    F.Resume(j, F.BUDGET_MS)
    local mid = F.job == j and not j.scanned
    local reg_before = #entries()
    local ms, cms = timed(function() F.Scan("the test: Character Select's look") end)
    local reg, still = #entries(), F.job == j and j.scanned == true
    local R4 = run_frames(4000)
    local n4, eq4 = results()
    local l = said("custom skins loaded (the test, a look during its look)", l4 + 1)
    check(mid and reg_before == 0 and reg == 9 and still and n4 == 9 and eq4 == 9 and R4.cover8 == 0 and l ~= nil
        and string.find(l, "its look in the skins folder finished at once for a look in the skins folder (the test: Character Select's look)", 1, true) ~= nil,
        "LD4 a look during the load's own look: one look in that frame (%.1f ms, the thread's own %.2f ms: %d skins registered, then %d), the job went on (%s); then %d checked, %d reports "
        .. "as before; after it %s (%s)", ms, cms, reg_before, reg, still and "yes" or "no", n4, eq4, frames_line(R4), tostring(l))
end
-- (b) while the load checks: the look runs beside it (one look); the check under way is kept for its skin, so nine checks in all
do
    local l4 = #logged
    local s0 = gsa1.SkinCheckState and gsa1.SkinCheckState() or {}
    local j = fresh_job("the test, a look while it checks")
    local spins = 0
    while F.job == j and not (j.scanned and j.current) and spins < 4000 do
        spins = spins + 1
        frame_no = frame_no + 1
        F.Resume(j, F.BUDGET_MS)
    end
    local mid = F.job == j and j.current ~= nil
    local ms, cms = timed(function() F.Scan("the test: a look while it checks") end)
    local R4 = run_frames(4000)
    local n4, eq4 = results()
    local s1 = gsa1.SkinCheckState and gsa1.SkinCheckState() or {}
    local nchecks = (tonumber(s1.checks) or 0) - (tonumber(s0.checks) or 0)
    local l = said("custom skins loaded (the test, a look while it checks)", l4 + 1)
    check(mid and n4 == 9 and eq4 == 9 and R4.cover8 == 0 and (not async or nchecks == 9) and l ~= nil and string.find(l, "1 look in the skins folder beside it (1 check under way kept)", 1, true) ~= nil,
        "LD4 a look while the load checks: one look beside it (%.1f ms, the thread's own %.2f ms), the check under way kept (the module's thread made %d checks for 9 skins); %d checked, "
        .. "%d reports as before; after it %s (%s)", ms, cms, nchecks, n4, eq4, frames_line(R4), tostring(l))
end
-- a spawn by a saved name while the load's look runs (cl_character.lua asks F.SavedGone): the look ends at once, the checks go on a step a frame
do
    local E5 = entries()
    for _, e in ipairs(E5) do K.Unregister(e.id) end
    F.found, F.queue = {}, {}
    local l5 = #logged
    local j = F.StartJob("the test, a spawn meanwhile", "the test, a spawn meanwhile")
    frame_no = frame_no + 1
    F.Resume(j, F.BUDGET_MS)
    local gone = F.SavedGone("load_test_1")
    local reg = K.SKINS.load_test_1 ~= nil and K.SKINS.load_test_1.custom == true
    local still = F.job == j and j.scanned == true and #F.queue + (j.current and 1 or 0) > 0
    local R5 = run_frames(4000)
    local n5 = 0
    for _, e in ipairs(entries()) do if e.checked and not e.broken then n5 = n5 + 1 end end
    local l = said("custom skins loaded (the test, a spawn meanwhile)", l5 + 1)
    check(gone == false and reg and still and n5 == 9 and R5.cover8 == 0 and l ~= nil and string.find(l, "its look in the skins folder finished at once for a spawn", 1, true) ~= nil,
        "LD4 a spawn by its saved name during the look: the look finished at once (registered %s, the saved name %s), the checks went on a step a frame (%s; %d checked; "
        .. "after it %s)", tostring(reg), gone and "gone" or "wearable", still and "yes" or "no", n5, frames_line(R5))
end
if async then
    local s = gsa1.SkinCheckState()
    check(type(s) == "table" and (tonumber(s.checks) or 0) >= 18 and (s.state == "ready" or s.state == "idle") and (tonumber(s.load_ms) or 0) > 0,
        "LD4 the module's thread: %s checks, state %s, its own disc load %.0f ms", tostring(s and s.checks), tostring(s and s.state), tonumber(s and s.load_ms) or 0)
    local a, b = gsa1.SkinCheckPoll(999999)
    check(a == nil and type(b) == "string", "LD4 gsa1.SkinCheckPoll of no such job: nil and \"%s\"", tostring(b))
    check(gsa1.SkinCheckDrop(999999) == false, "LD4 gsa1.SkinCheckDrop of no such job: false")
    local okb, wb = gsa1.SkinCheckStart(5)
    check(okb == false and type(wb) == "string", "LD4 gsa1.SkinCheckStart(5): false and \"%s\"", tostring(wb))
end
-- ---- LD5: the check thread's end after its idle time (fix-gsa1; v-gsa1's MEDIUM 2: a start in the few ms while the thread unloaded was queued for a thread that was
-- ending, and waited for ever; a start just after could assign a thread still running: std::terminate). The idle time made 20 ms (GSA1_CHECK_IDLE_MS through
-- host_setenv), then checks started 14-26 ms after each answer, so many land while the thread ends and unloads: every one must be answered, with the same report
if async and host_setenv and SP and SP.DescFields then
    local e1 = entries()[1]
    local files = F.ReadModels(e1, "check")
    local extra = { files = files, items = e1.items }
    for k, v in pairs(SP.DescFields(e1, "check")) do extra[k] = v end
    local desc = K.DescOf(e1, extra)
    local s0 = gsa1.SkinCheckState()
    host_setenv("GSA1_CHECK_IDLE_MS", "20")
    local N, answered, orphans, worst_ms, bad = 48, 0, 0, 0, {}
    local t_all = clock()
    for k = 1, N do
        local job, why = gsa1.SkinCheckStart(desc)
        if type(job) ~= "number" then bad[#bad + 1] = "start: " .. tostring(why) break end
        local t0 = clock()
        local ok, rep
        while true do
            local a, b = gsa1.SkinCheckPoll(job)
            if a ~= nil then ok, rep = a, b break end
            if b ~= "busy" then bad[#bad + 1] = "poll: " .. tostring(b) break end
            if clock() - t0 > 10 then
                orphans = orphans + 1
                gsa1.SkinCheckDrop(job)
                break
            end
            host_sleep(1)
        end
        local ms = (clock() - t0) * 1000
        if ms > worst_ms then worst_ms = ms end
        if ok == true and type(rep) == "table" and canon(rep) == BEFORE[e1.id] then answered = answered + 1 end
        host_sleep(14 + (k % 13))
    end
    host_setenv("GSA1_CHECK_IDLE_MS", "")
    local s1 = gsa1.SkinCheckState()
    local restarts = (tonumber(s1.starts) or 0) - (tonumber(s0.starts) or 0)
    check(orphans == 0 and #bad == 0 and answered == N and restarts >= N / 4,
        "LD5 the check thread's end after its idle time (20 ms here): %d checks started 14-26 ms after the last answer: %d answered with the same report, %d with no answer in 10 s%s; "
        .. "the thread ended and was started again %d times (gsa1.SkinCheckState().starts %s); the longest wait for an answer %.0f ms; %.1f s in all", N, answered, orphans,
        #bad > 0 and (" (" .. concat(bad, "; ") .. ")") or "", restarts, tostring(s1.starts), worst_ms, clock() - t_all)
end
-- ---- LD6: file.AsyncRead misbehaving (fix-gsa1): no answer, an error status, fewer bytes: each time the load reads in pieces on the game thread instead,
-- file.AsyncRead is off for the rest of the session and the load line says why, with the same results ------------------------------------------------------------------
if host_async_read then
    local rows, all_ok = {}, true
    for _, mode in ipairs({ "never", "status", "short" }) do
        F.async.off, ASYNC_MODE, F.ASYNC_WAIT_S = nil, mode, 1
        local l6 = #logged
        fresh_job("the test, file.AsyncRead " .. mode)
        frame_no = frame_no + 1
        F.Resume(F.job, F.BUDGET_MS)
        local R6 = run_frames(4000)
        local n6, eq6 = results()
        local l = said("custom skins loaded (the test, file.AsyncRead " .. mode .. ")", l6 + 1)
        local off = F.async.off
        local ok = n6 == 9 and eq6 == 9 and off ~= nil and l ~= nil and string.find(l, "files read in pieces on the game thread (file.AsyncRead", 1, true) ~= nil and R6.cover8 == 0
        all_ok = all_ok and ok
        rows[#rows + 1] = string.format("%s: %d checked, %d reports as before, off: %s, the thread's own worst frame %.2f ms", mode, n6, eq6, tostring(off), R6.cworst)
    end
    ASYNC_MODE, F.ASYNC_WAIT_S, F.async.off = nil, 10, nil
    check(all_ok, "LD6 file.AsyncRead misbehaving, each time read in pieces instead with the same results: %s", concat(rows, "; "))
end
if WORLD and gsa1.Destroy then gsa1.Destroy(WORLD.id) end
-- (HOST.args "keep": the made folder stays, for a measure by hand; the gate passes none)
local keep = false
for _, a in ipairs(HOST.args or {}) do if a == "keep" then keep = true end end
if not keep then host_made_data("clean") end
return checks, fails
