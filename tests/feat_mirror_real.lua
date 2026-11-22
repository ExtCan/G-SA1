-- feat_mirror_real.lua: run by feat_mirror_binding_test in Garry's Mod's own LuaJIT with the module's REAL functions (gsa1, opened by gmod13_open through
-- tests/luajit_base.hpp). 1.0.0-beta1b, the mirror fix (sadc/build/research/mirror). Globals from the test: MIRROR = { gdi, bsp, skins (the addon's
-- feat/sh_skins.lua), textures (the addon's cl_textures.lua, or another build's with --textures), model (tests/lua_mock_rt.lua), dump, against },
-- host_write, host_read, host_load, host_sleep, host_writefile, Vector, Angle. Returns checks, fails.
-- The world is gm_construct as the map loads it (no test floor), so a run of an unpatched build (--module, --textures) sees the same game.
local checks, fails = 0, 0
local function check(ok, fmt, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    host_write(string.format("  %s  " .. fmt .. "\n", ok and "ok  " or "FAIL", ...))
    return ok
end
local function info(fmt, ...) host_write(string.format("  info  " .. fmt .. "\n", ...)) end
local band, bor = bit.band, bit.bor
local FLIP_U, FLIP_V, CLAMP_U, CLAMP_V = 0x40000, 0x20000, 0x10000, 0x8000
local WFU, WFV = 0x20, 0x40

check(type(gsa1) == "table" and type(gsa1.EmitBatch) == "function" and type(gsa1.DrawList) == "function" and type(gsa1.FrontendEmitBatch) == "function"
    and type(gsa1.PreviewEmitBatch) == "function", "gsa1 in Garry's Mod's LuaJIT %s: the module %s's own functions (EmitBatch, DrawList, FrontendEmitBatch, PreviewEmitBatch)",
    tostring(jit and jit.version), tostring(gsa1 and gsa1.VERSION))
if (MIRROR.gdi or "") == "" then
    info("no disc (--gdi / SA1_TEST_GDI): the behaviour part is skipped")
    return checks, fails
end

-- ---- the disc, gm_construct, its info_player_start ----------------------------------------------------------------------------------------------------
gsa1.Init()
local st, smsg = "loading", ""
for _ = 1, 120000 do
    st, smsg = gsa1.InitPoll()
    if st ~= "loading" then break end
    host_sleep(1)
end
if not check(st == "ready", "the disc through gsa1.Init / InitPoll: %s %s", tostring(st), tostring(smsg)) then return checks, fails end
local map = host_read(MIRROR.bsp)
if not map then
    info("no gm_construct at %s: the behaviour part is skipped", tostring(MIRROR.bsp))
    return checks, fails
end
local function le32(s, o) local a, b, c, d = string.byte(s, o + 1, o + 4) return a + 256 * b + 65536 * c + 16777216 * d end
local ents = string.sub(map, le32(map, 8) + 1, le32(map, 8) + le32(map, 12))
local SPAWN = nil
for blk in string.gmatch(ents, "%b{}") do
    if string.find(blk, '"classname"%s*"info_player_start"') then
        local x, y, z = string.match(blk, '"origin"%s*"([%-%d%.]+) ([%-%d%.]+) ([%-%d%.]+)"')
        if x then SPAWN = { tonumber(x), tonumber(y), tonumber(z) } break end
    end
end
local wok, wmsg = gsa1.WorldLoadData(map, "gm_construct")
map = nil
check(wok == true and SPAWN ~= nil, "gsa1.WorldLoadData(gm_construct): %s; info_player_start %s", tostring(wmsg), SPAWN and table.concat(SPAWN, " ") or "none")
SPAWN = SPAWN or { 0, 0, 0 }
local function at(dx, dy, dz) return Vector(SPAWN[1] + (dx or 0), SPAWN[2] + (dy or 0), SPAWN[3] + (dz or 16)) end

GSA1 = { CHARACTERS = { { kind = 0, name = "sonic", title = "Sonic" } } }
local chunk, lerr = host_load(host_read(MIRROR.skins) or "", "sh_skins.lua")
if not check(chunk ~= nil, "the addon's feat/sh_skins.lua loads (%s)", tostring(lerr)) then return checks, fails end
chunk()
local K = GSA1.Skins
local METAL, MECHA = K and K.SKINS.metalsonic, K and K.SKINS.mechasonic
if not check(METAL and MECHA, "its registry has Metal Sonic and Mecha Sonic") then return checks, fails end

-- ---- the mesh library EmitBatch streams into (Garry's Mod's mesh.Position / Normal / TexCoord / Color / AdvanceVertex) ---------------------------------------
local CAP = { n = 0 }
local cur = {}
local function reset_cur() cur.x, cur.y, cur.z, cur.nx, cur.ny, cur.nz, cur.u, cur.v, cur.r, cur.g, cur.b, cur.a = 0, 0, 0, false, 0, 0, false, 0, 0, 0, 0, 0 end
reset_cur()
mesh = {
    Begin = function() end, End = function() end,
    Position = function(p) cur.x, cur.y, cur.z = p.x, p.y, p.z end,
    Normal = function(n) cur.nx, cur.ny, cur.nz = n.x, n.y, n.z end,
    TexCoord = function(stage, u, v) cur.u, cur.v = u, v end,
    Color = function(r, g, b, a) cur.r, cur.g, cur.b, cur.a = r, g, b, a end,
    AdvanceVertex = function()
        local n = CAP.n + 1
        CAP.n = n
        CAP[n] = { cur.x, cur.y, cur.z, cur.nx, cur.ny, cur.nz, cur.u, cur.v, cur.r, cur.g, cur.b, cur.a }
        reset_cur()
    end,
}

-- ---- the ADDON'S OWN cl_textures.lua on the render-target pixel model (as feat_skintex_real.lua's section 5) ----------------------------------------------------
local noop = function() end
render = setmetatable({ SetMaterial = noop }, { __index = function() return noop end })
surface = { DrawRect = noop }
cam = setmetatable({}, { __index = function() return noop end })
draw = setmetatable({}, { __index = function() return noop end })
local hooks = {}
hook = { Add = function(ev, name, fn) hooks[ev] = hooks[ev] or {} hooks[ev][name] = fn end, Remove = noop, Run = noop }
concommand = { Add = noop }
system = { HasFocus = function() return true end }
SysTime, RealTime, CurTime = os.clock, os.clock, os.clock
local MATMT = { __index = { GetName = function(self) return self.name end } }
function CreateMaterial(name, shader, params) return setmetatable({ name = name, shader = shader, params = params }, MATMT) end
local MR = { calls = {}, rts = {}, nrts = 0 }
local mchunk = host_load(host_read(MIRROR.model) or "", "lua_mock_rt.lua")
if not check(mchunk ~= nil, "tests/lua_mock_rt.lua loads") then return checks, fails end
mchunk()(MR)
local function cvar(v) return { GetInt = function() return v end, GetBool = function() return v ~= 0 end, GetFloat = function() return v end } end
local LOG = {}
GSA1.cv = { paint_budget = cvar(6000), nocull = cvar(0), lighting = cvar(1) }
GSA1.Msg = function(fmt, ...) LOG[#LOG + 1] = "msg      " .. string.format(fmt, ...) end
GSA1.Log = function(cat, fmt, ...) LOG[#LOG + 1] = string.format("%-8s ", cat) .. string.format(fmt, ...) end
GSA1.mod = true
local tchunk, terr = host_load(host_read(MIRROR.textures) or "", "cl_textures.lua")
if not check(tchunk ~= nil, "the addon's cl_textures.lua loads: %s (%s)", tostring(MIRROR.textures), tostring(terr)) then return checks, fails end
tchunk()
local T = GSA1.Tex
T.probe = { [T.format.name] = { readable = true, ok = true, clearMode = "clear", a0mode = "exact" } }
local fixed_addon = T.WRAP_FLIP_U == WFU and T.WRAP_FLIP_V == WFV and type(T.MirrorCheck) == "function"
info("the addon's cl_textures.lua %s", fixed_addon and "has the mirror fix (T.WRAP_FLIP_U / _V, T.MirrorCheck)" or "has NO mirror fix (an unpatched build's: dump only)")
local function paint_idle()
    for _ = 1, 20000 do
        if #T.queue == 0 then break end
        for _, fn in pairs(hooks.PostRender or {}) do fn() end
    end
    for _, fn in pairs(hooks.PostRender or {}) do fn() end
end

-- ---- a small exact hash of a string (two 31-bit polynomial hashes) ---------------------------------------------------------------------------------------------
local function hash(s)
    local h1, h2 = 7, 11
    local byte = string.byte
    local len = #s
    for i = 1, len, 48 do
        local t = { byte(s, i, math.min(len, i + 47)) }
        for k = 1, #t do
            h1 = (h1 * 31 + t[k]) % 2147483629
            h2 = (h2 * 37 + t[k]) % 2147483587
        end
    end
    return string.format("%08x%08x", h1, h2)
end
local function vstr(q, su, sv)
    local nrm = q[4] and string.format("%.17g %.17g %.17g", q[4], q[5], q[6]) or "-"
    local uv = q[7] and string.format("%.17g %.17g", q[7] * su, q[8] * sv) or "-"
    return string.format("%.17g %.17g %.17g|%s|%s|%d %d %d %d", q[1], q[2], q[3], nrm, uv, q[9], q[10], q[11], q[12])
end

-- ---- the scenes -----------------------------------------------------------------------------------------------------------------------------------------------
local REC = {}            -- every batch of every sample: { scene, frame, idx, key, wrap, tris, pass, archive, tex, mat, h, h2, umin, umax, vmin, vmax, rt, rtw, rth }
local DRAWRULE = { checked = 0, bad = 0, first = nil }
local CENSUS = {}         -- [scene] = { [tex .. ":" .. wrap] = true }
local CHEST = nil         -- Mecha Sonic's chest batch in play: { verts, wrap, key, archive }
local function wrap_of_mat(m)
    local w = 0
    if band(m, CLAMP_U) ~= 0 then w = bor(w, 1) elseif band(m, FLIP_U) ~= 0 then w = bor(w, WFU) end
    if band(m, CLAMP_V) ~= 0 then w = bor(w, 2) elseif band(m, FLIP_V) ~= 0 then w = bor(w, WFV) end
    return w
end
-- one sample: every batch of B emitted by emit(b) after prepare()
local function sample(scene, frame, kind, B, DL, prepare, emit)
    prepare()
    if DL then
        for i = 1, DL.count or 0 do
            local d = DL[i]
            if d.batch and d.batch > 0 and d.prim == 0 and (d.mat or 0) ~= 0 and B[d.batch] and B[d.batch].archive >= 0 then
                DRAWRULE.checked = DRAWRULE.checked + 1
                local want = wrap_of_mat(d.mat)
                local got = band(B[d.batch].wrap, bor(1, 2, WFU, WFV))
                if got ~= want then
                    DRAWRULE.bad = DRAWRULE.bad + 1
                    DRAWRULE.first = DRAWRULE.first or string.format("%s frame %d: draw %d tex %d mat %08X in batch %d wrap %d (want %d)", scene, frame, i, d.tex,
                        d.mat, d.batch, B[d.batch].wrap, want)
                end
            end
        end
    end
    CENSUS[scene] = CENSUS[scene] or {}
    for b = 1, B.count or 0 do
        local bt = B[b]
        CAP.n = 0
        mesh.Begin(MATERIAL_TRIANGLES or 2, bt.tris or 0)
        local nv = emit(b)
        mesh.End()
        local su, sv = band(bt.wrap, WFU) ~= 0 and 2 or 1, band(bt.wrap, WFV) ~= 0 and 2 or 1
        local parts, parts2 = {}, {}
        local umin, umax, vmin, vmax = 1e9, -1e9, 1e9, -1e9
        for q = 1, CAP.n do
            local c = CAP[q]
            parts[q] = vstr(c, 1, 1)
            parts2[q] = (su ~= 1 or sv ~= 1) and vstr(c, su, sv) or parts[q]
            if c[7] then
                umin, umax, vmin, vmax = math.min(umin, c[7]), math.max(umax, c[7]), math.min(vmin, c[8]), math.max(vmax, c[8])
            end
        end
        local rtname, rtw, rth = "-", 0, 0
        if bt.archive >= 0 and bt.tex >= 0 then
            local m = T.Material(kind, { key = bt.key, archive = bt.archive, tex = bt.tex, wrap = bt.wrap, flags = bt.flags, src = bt.src, dst = bt.dst, pass = bt.pass })
            local e = T.entries[kind .. "_" .. bt.archive .. "_" .. bt.tex .. "_" .. bt.wrap]
            if e then rtname, rtw, rth = e.rt.name, e.rt.w, e.rt.h end
        end
        CENSUS[scene][bt.tex .. ":" .. bt.wrap] = true
        -- each triangle's own hash (its three vertices; a mirrored batch's with its UVs doubled back on the mirrored axis): the comparison of batches the
        -- unpatched build had merged
        local th = {}
        for t = 0, math.floor(CAP.n / 3) - 1 do th[t + 1] = hash(parts2[t * 3 + 1] .. "\n" .. parts2[t * 3 + 2] .. "\n" .. parts2[t * 3 + 3]) end
        REC[#REC + 1] = { scene = scene, frame = frame, idx = b, key = bt.key, wrap = bt.wrap, tris = bt.tris or 0, pass = bt.pass, archive = bt.archive, tex = bt.tex,
                          mat = bt.mat or 0, nv = CAP.n, emitted = nv, h = hash(table.concat(parts, "\n")), h2 = hash(table.concat(parts2, "\n")),
                          umin = umin, umax = umax, vmin = vmin, vmax = vmax, rt = rtname, rtw = rtw, rth = rth, th = th }
        if scene == "Mecha Sonic" and bt.tex == 18 and bt.archive >= 64 and band(bt.mat or 0, FLIP_U) ~= 0 and not CHEST then
            local vs = {}
            for q = 1, CAP.n do vs[q] = CAP[q] end
            CHEST = { verts = vs, wrap = bt.wrap, key = bt.key, archive = bt.archive, frame = frame }
        end
    end
end

local SCRIPT = { { 30, 0, 0, 0 }, { 40, 0, 1, 0 }, { 3, 0, 1, 1 }, { 30, 0, 1, 0 }, { 40, 0, 0, 0 } }
local function run_char(scene, id, kind)
    local DL, B = {}, {}
    local pn = 0
    for _, g in ipairs(SCRIPT) do
        for _ = 1, g[1] do
            pn = pn + 1
            gsa1.Tick(id, g[2], g[3], 0, g[4], 1 / 30)
            if pn % 30 == 1 or pn == 143 then
                local gen, bgen, x, y, z = gsa1.Render(id, 1)
                if gen then
                    gsa1.Batches(id, B)
                    gsa1.DrawList(id, DL)
                    sample(scene, pn, kind, B, DL, function() gsa1.PrepareView(id, Vector(x + 200, y, z + 40), Vector(0, 1, 0), Vector(0, 0, 1)) end,
                        function(b) return gsa1.EmitBatch(id, b) end)
                end
            end
        end
    end
end
local ids = {}
for _, S in ipairs({ { "Sonic", nil }, { "Metal Sonic", METAL }, { "Mecha Sonic", MECHA } }) do
    local ex = S[2] and K.ExtrasFor(S[2], gsa1.SUPER) or nil
    local id, cerr = gsa1.Create(0, at(0, 0, 16), 0, nil, nil, ex)
    if check(type(id) == "number" and id > 0, "%s: gsa1.Create = %s %s", S[1], tostring(id), cerr and tostring(cerr) or "") then
        run_char(S[1], id, 0)
        ids[S[1]] = id
        if S[1] == "Mecha Sonic" then info("Mecha Sonic: gsa1.SkinArchive = %s", tostring(gsa1.SkinArchive(id))) end
    end
end
-- the follower wearing Mecha Sonic
do
    local lead = gsa1.Create(0, at(0, 200, 16), 0)
    local fid, ferr = gsa1.FollowerCreate(0, at(-60, 200, 16), 0, lead, { skin = K.DescOf(MECHA), voiceless = true })
    if check(type(fid) == "number" and fid > 0, "a Mecha Sonic follower: gsa1.FollowerCreate = %s %s", tostring(fid), ferr and tostring(ferr) or "") then
        local DL, B, out = {}, {}, {}
        for pn = 1, 90 do
            gsa1.Tick(lead, 0, pn > 30 and 1 or 0, 0, 0, 1 / 30)
            gsa1.FollowersTick(1 / 30, 0, nil, nil, out)
            if pn % 30 == 0 then
                local gen, bgen, x, y, z = gsa1.Render(fid, 1)
                if gen then
                    gsa1.Batches(fid, B)
                    gsa1.DrawList(fid, DL)
                    sample("Mecha Sonic follower", pn, 0, B, DL, function() gsa1.PrepareView(fid, Vector(x + 200, y, z + 40), Vector(0, 1, 0), Vector(0, 0, 1)) end,
                        function(b) return gsa1.EmitBatch(fid, b) end)
                end
            end
        end
        gsa1.Destroy(fid)
    end
    if lead then gsa1.Destroy(lead) end
end
-- Character Select's circle: plain, wearing Metal Sonic, wearing Mecha Sonic (feat/cl_charselect.lua paint_3d: T.Material(kind, b), gsa1.FrontendEmitBatch)
do
    local ook, oerr = gsa1.FrontendOpen({ slot = 0 })
    if check(ook == true, "gsa1.FrontendOpen (%s)", tostring(oerr)) then
        for _ = 1, 30 do gsa1.FrontendTick(1 / 60, 0, 0, 0) end
        for _, S in ipairs({ { "Character Select", nil }, { "Character Select wearing Metal Sonic", METAL }, { "Character Select wearing Mecha Sonic", MECHA } }) do
            if S[2] then gsa1.FrontendSkin(K.DescOf(S[2]), true) else gsa1.FrontendSkin() end
            for f = 1, 6 do
                gsa1.FrontendTick(1 / 60, 0, 0, 0)
                if f % 3 == 0 then
                    local n, _, kind = gsa1.FrontendRender()
                    local B = {}
                    gsa1.FrontendBatches(B)
                    sample(S[1], f, kind or 0, B, nil, function() gsa1.FrontendPrepareView(Vector(0, -300, 60), Vector(1, 0, 0), Vector(0, 0, 1)) end,
                        function(b) return gsa1.FrontendEmitBatch(b) end)
                end
            end
        end
        gsa1.FrontendSkin()
        gsa1.FrontendClose()
    end
end
-- a preview (the spawn menu's ring)
do
    local O = gsa1.OBJECTS or {}
    local pid, perr = O.RING and gsa1.PreviewAdd({ kind = 0, type = O.RING, params = { 0, 0, 0 }, state = 1 })
    if check(pid ~= nil, "a preview of the Ring: gsa1.PreviewAdd = %s %s", tostring(pid), perr and tostring(perr) or "") then
        for f = 1, 30 do
            gsa1.PreviewTick(1 / 30)
            if f % 15 == 0 and gsa1.PreviewRender(pid, 1) then
                local B = {}
                gsa1.PreviewBatches(pid, B)
                sample("preview Ring", f, 0, B, nil, function() gsa1.PreviewPrepareView(pid, Vector(100, 0, 0), Vector(0, 1, 0), Vector(0, 0, 1)) end,
                    function(b) return gsa1.PreviewEmitBatch(pid, b) end)
            end
        end
        gsa1.PreviewRemove(pid)
    end
end
local nrec = #REC
info("%d batches sampled over %d scenes", nrec, 7)

-- ---- what the module gives ---------------------------------------------------------------------------------------------------------------------------------
check(DRAWRULE.checked > 500 and DRAWRULE.bad == 0, "every textured triangle draw's batch wrap follows its Ninja material word per axis (CLAMP clamps, FLIP without CLAMP mirrors: "
    .. "WRAP_FLIP_U 32 / _V 64): %d draws, %d not%s", DRAWRULE.checked, DRAWRULE.bad, DRAWRULE.first and (" (first: " .. DRAWRULE.first .. ")") or "")
local function flips_in(scene)
    local n, all = 0, 0
    for _, r in ipairs(REC) do
        if r.scene == scene then
            all = all + 1
            if band(r.wrap, WFU + WFV) ~= 0 then n = n + 1 end
        end
    end
    return n, all
end
for _, s in ipairs({ "Sonic", "Metal Sonic", "Character Select", "Character Select wearing Metal Sonic", "preview Ring" }) do
    local n, all = flips_in(s)
    check(all > 0 and n == 0, "%s: %d batches, none mirrored (MEASURED before the fix: only Mecha Sonic draws a FLIP material)", s, all)
end
for _, s in ipairs({ "Mecha Sonic", "Mecha Sonic follower", "Character Select wearing Mecha Sonic" }) do
    local n, all = flips_in(s)
    local cs = {}
    for k in pairs(CENSUS[s] or {}) do
        local tx, w = string.match(k, "^(%-?%d+):(%d+)$")
        if band(tonumber(w), WFU + WFV) ~= 0 then cs[#cs + 1] = "t" .. tx .. " " .. w end
    end
    table.sort(cs)
    check(n > 0 and (CENSUS[s] or {})["18:34"], "%s: %d of %d batches mirrored, the chest (texture 18) in wrap 34 (FLIP_U + CLAMP_V); the mirrored ones: %s", s, n, all, table.concat(cs, ", "))
end
do
    local m = CENSUS["Mecha Sonic"] or {}
    local want = { "18:34", "16:34", "17:34", "4:34", "15:64", "14:96", "21:65", "9:65", "4:65", "3:65", "13:3" }
    local miss = {}
    for _, k in ipairs(want) do if not m[k] then miss[#miss + 1] = k end end
    check(#miss == 0, "Mecha Sonic in play: the design's MEASURED combinations (t4/t16/t17/t18 -> 34, t15 -> 64, t14 -> 96, t21/t9/t4/t3 -> 65, t13 stays 3) %s",
        #miss == 0 and "all there" or ("missing " .. table.concat(miss, ", ")))
end
local chest_ok = CHEST ~= nil
if check(chest_ok, "Mecha Sonic's chest batch (texture 18, a FLIP_U material) in play: key %s, wrap %s", CHEST and CHEST.key or "none", CHEST and tostring(CHEST.wrap) or "-") then
    local umin, umax, vmin, vmax = 1e9, -1e9, 1e9, -1e9
    for _, q in ipairs(CHEST.verts) do
        umin, umax, vmin, vmax = math.min(umin, q[7]), math.max(umax, q[7]), math.min(vmin, q[8]), math.max(vmax, q[8])
    end
    check(CHEST.wrap == 34 and string.match(CHEST.key, "^" .. CHEST.archive .. "%.18%.%x+%.%d+%.%d+%.34%.%d+") ~= nil and umin >= 0 and umax <= 1.0 and umax > 0.9 and vmin >= 0
        and vmax <= 1, "THE CHEST: wrap 34, key %s, the UVs gsa1.EmitBatch hands mesh.TexCoord: u %.3f .. %.3f (the game's 0.01 .. 1.98, halved), v %.3f .. %.3f (as the game's)",
        CHEST.key, umin, umax, vmin, vmax)
end
local guard = 0
for _, l in ipairs(gsa1.PollLog and gsa1.PollLog() or {}) do
    if string.find(l, "clamp and mirror", 1, true) then guard = guard + 1 end
end
check(guard == 0, "the session log: no \"a material sets both clamp and mirror\" line (Mecha Sonic's clamp + mirror axes stay inside 0..1, as MEASURED): %d", guard)

-- ---- the addon's render targets on these batches --------------------------------------------------------------------------------------------------------
paint_idle()
local a65 = CHEST and CHEST.archive
if fixed_addon and a65 then
    local e = T.entries["0_" .. a65 .. "_18_34"]
    local ok = e and e.done
    check(ok and e.rt.w == 128 and e.rt.h == 64 and e.rt.flags == 0x308 and e.info.w == 64 and e.info.h == 64,
        "the chest's render target %s: %dx%d (the texture %dx%d, twice along U), sampler flags %X (TF_NOMIP + TF_NOLOD + TF_CLAMPT: U repeats, V clamps)",
        e and e.rt.name or "none", e and e.rt.w or -1, e and e.rt.h or -1, e and e.info.w or -1, e and e.info.h or -1, e and e.rt.flags or -1)
    -- every texel of every mirrored target against libsa1's decoded texture, at its mirrored place
    local ents, texels, bad, first = 0, 0, 0, nil
    for _, x in pairs(T.entries) do
        if x and x.done and (x.fu or x.fv) and not x.mask and not x.gold then
            ents = ents + 1
            for y = 0, x.rt.h - 1 do
                for xx = 0, x.rt.w - 1 do
                    texels = texels + 1
                    local ox = xx >= x.info.w and (2 * x.info.w - 1 - xx) or xx
                    local oy = y >= x.info.h and (2 * x.info.h - 1 - y) or y
                    local pr, pg, pb, pa = x.rt:Get(xx, y)
                    local er, eg, eb, ea = gsa1.TexturePixel(x.kind, x.archive, x.index, ox, oy)
                    if not (er ~= nil and pa == ea and (ea == 0 or (pr == er and pg == eg and pb == eb))) then
                        bad = bad + 1
                        first = first or string.format("%s (%d,%d)", x.rt.name, xx, y)
                    end
                end
            end
        end
    end
    check(ents >= 9 and texels > 0 and bad == 0, "%d mirrored render targets painted by the addon's painter from the module's runs, %d texels: each the decoded texel at its "
        .. "mirrored place (gsa1.TexturePixel), %d differ%s", ents, texels, bad, first and (" (first: " .. first .. ")") or "")
    -- the claim on the real chest: the painted target at the module's halved UVs = the game's texture with the game's address modes at the game's UVs
    if ok then
        local W, H = 64, 64
        local img = {}
        for y = 0, H - 1 do
            for x = 0, W - 1 do img[y * W + x + 1] = { gsa1.TexturePixel(0, a65, 18, x, y) } end
        end
        local function addr(i, n, mode)
            if mode == "clamp" then return math.min(math.max(i, 0), n - 1) end
            if mode == "wrap" then return i % n end
            local p = 2 * n
            local m = i % p
            return m >= n and (p - 1 - m) or m
        end
        local function samp(get, w, h, u, v, mu, mv, bil)
            if not bil then return get(addr(math.floor(u * w), w, mu), addr(math.floor(v * h), h, mv)) end
            local fx, fy = u * w - 0.5, v * h - 0.5
            local x0, y0 = math.floor(fx), math.floor(fy)
            local ax, ay = fx - x0, fy - y0
            local xa, xb, ya, yb = addr(x0, w, mu), addr(x0 + 1, w, mu), addr(y0, h, mv), addr(y0 + 1, h, mv)
            local t00, t10, t01, t11 = { get(xa, ya) }, { get(xb, ya) }, { get(xa, yb) }, { get(xb, yb) }
            local out = {}
            for c = 1, 4 do out[c] = (t00[c] * (1 - ax) + t10[c] * ax) * (1 - ay) + (t01[c] * (1 - ax) + t11[c] * ax) * ay end
            return out[1], out[2], out[3], out[4]
        end
        local Tget = function(x, y) local p = img[y * W + x + 1] return p[1], p[2], p[3], p[4] end
        local Dget = function(x, y) return e.rt:Get(x, y) end
        local n, badS, mirrored, firstS = 0, 0, 0, nil
        local V = CHEST.verts
        local pts = {}
        for i = 1, #V do pts[#pts + 1] = { V[i][7], V[i][8] } end
        for t = 0, math.floor(#V / 3) - 1 do      -- (and each triangle's centroid)
            local a, b, c = V[t * 3 + 1], V[t * 3 + 2], V[t * 3 + 3]
            pts[#pts + 1] = { (a[7] + b[7] + c[7]) / 3, (a[8] + b[8] + c[8]) / 3 }
        end
        for _, p in ipairs(pts) do
            local u2, v = p[1], p[2]
            if u2 * 2 >= 1 then mirrored = mirrored + 1 end
            for _, bil in ipairs({ false, true }) do
                local t1, t2, t3, t4 = samp(Tget, W, H, u2 * 2, v, "mirror", "clamp", bil)
                local d1, d2, d3, d4 = samp(Dget, 2 * W, H, u2, v, "wrap", "clamp", bil)
                n = n + 1
                if math.max(math.abs(t1 - d1), math.abs(t2 - d2), math.abs(t3 - d3), math.abs(t4 - d4)) > 0 then
                    badS = badS + 1
                    firstS = firstS or string.format("u %.4f v %.4f %s", u2 * 2, v, bil and "bilinear" or "point")
                end
            end
        end
        check(n > 0 and badS == 0 and mirrored > 0, "THE CHEST, SAMPLED: at its %d vertices and centroids (%d in the mirrored period u 1 .. 2), point and bilinear: the painted 128x64 target "
            .. "with repeat U / clamp V at the module's UVs = the game's 64x64 texture with MIRRORED U / clamp V at the game's UVs (u x 2), exactly: %d samples, %d differ%s",
            #pts, mirrored, n, badS, firstS and (" (first: " .. firstS .. ")") or "")
        local line = T.MirrorCheck(e)
        check(type(line) == "string" and string.find(line, ": 8 of 8 texels read back equal in their mirror image (within 2 of 255", 1, true) ~= nil,
            "the self-check line on the real chest: \"%s\"", tostring(line))
        local auto = nil
        for _, l in ipairs(LOG) do if string.find(l, "mirror check: ", 1, true) then auto = auto or l end end
        check(auto ~= nil and string.find(auto, " texels read back equal in their mirror image (within 2 of 255", 1, true) ~= nil and not string.find(auto, "first wrong", 1, true),
            "the self-check the addon wrote by itself (PostRender, once the painting was idle): \"%s\"", tostring(auto))
        local fl = nil
        for _, l in ipairs(LOG) do if string.find(l, "_" .. a65 .. "_18_34 (", 1, true) and string.find(l, "made at its first use", 1, true) then fl = l end end
        check(fl ~= nil and string.sub(fl, -#"; mirrored along U: 128x64") == "; mirrored along U: 128x64", "the chest's first-use line: \"%s\"", tostring(fl))
    end
elseif not fixed_addon then
    info("the addon has no mirror fix: its render targets are not checked")
end

-- ---- the dump, and the comparison with an unpatched build's ------------------------------------------------------------------------------------------------
local function rec_line(r)
    return table.concat({ "B", r.scene, r.frame, r.idx, r.key, r.wrap, r.tris, r.pass, r.archive, r.tex, string.format("%08X", r.mat % 4294967296), r.nv, r.h, r.h2,
        r.rt, r.rtw, r.rth, string.format("%.6f", r.umin), string.format("%.6f", r.umax), string.format("%.6f", r.vmin), string.format("%.6f", r.vmax),
        #r.th > 0 and table.concat(r.th, ",") or "-" }, "\t")
end
if (MIRROR.dump or "") ~= "" then
    local out = {}
    for _, r in ipairs(REC) do out[#out + 1] = rec_line(r) end
    check(host_writefile(MIRROR.dump, table.concat(out, "\n") .. "\n"), "the dump: %d batches written to %s", #out, MIRROR.dump)
end
-- the key of a batch as the unpatched module made it: the wrap field (the 6th) without the mirror bits
local function unflip_key(key, wrap)
    if band(wrap, WFU + WFV) == 0 then return key end
    local f = {}
    for x in string.gmatch(key, "[^%.]+") do f[#f + 1] = x end
    f[6] = tostring(band(wrap, bit.bnot(WFU + WFV)))
    return table.concat(f, ".")
end
if (MIRROR.against or "") ~= "" then
    local txt = host_read(MIRROR.against)
    if check(txt ~= nil, "the unpatched build's dump %s", MIRROR.against) then
        -- groups: (scene, frame, the unpatched key) -> the unpatched batches and this build's, in order
        local G, order = {}, {}
        local function group(k)
            local g = G[k]
            if not g then
                g = { base = {}, pat = {} }
                G[k] = g
                order[#order + 1] = k
            end
            return g
        end
        local nb = 0
        for line in string.gmatch(txt, "[^\n]+") do
            local f = {}
            for x in string.gmatch(line, "[^\t]+") do f[#f + 1] = x end
            if f[1] == "B" then
                local th = {}
                if f[22] and f[22] ~= "-" then for x in string.gmatch(f[22], "[^,]+") do th[#th + 1] = x end end
                local g = group(f[2] .. "|" .. f[3] .. "|" .. f[5])
                g.base[#g.base + 1] = { key = f[5], tris = tonumber(f[7]), nv = tonumber(f[12]), h = f[13], rt = f[15], rtw = tonumber(f[16]), rth = tonumber(f[17]), th = th }
                nb = nb + 1
            end
        end
        for _, r in ipairs(REC) do
            local g = group(r.scene .. "|" .. r.frame .. "|" .. unflip_key(r.key, r.wrap))
            g.pat[#g.pat + 1] = r
        end
        local same, plain_bad, mir, mir_ok, split_plain, split_ok, lonely, firstd = 0, 0, 0, 0, 0, 0, 0, nil
        local merged = {}
        for _, k in ipairs(order) do
            local g = G[k]
            local nflip = 0
            for _, r in ipairs(g.pat) do if band(r.wrap, WFU + WFV) ~= 0 then nflip = nflip + 1 end end
            if #g.base == 0 or #g.pat == 0 then
                lonely = lonely + 1
                firstd = firstd or ("no partner for " .. k)
            elseif nflip == 0 and #g.base == #g.pat then
                -- no mirrored axis: batch for batch, byte for byte
                for i, r in ipairs(g.pat) do
                    local b = g.base[i]
                    if b.key == r.key and b.tris == r.tris and b.nv == r.nv and b.h == r.h and b.rt == r.rt and b.rtw == r.rtw and b.rth == r.rth then
                        same = same + 1
                    else
                        plain_bad = plain_bad + 1
                        firstd = firstd or string.format("%s: tris %d/%d, vertices %s/%s, target %s %dx%d / %s %dx%d", k, r.tris, b.tris, r.h, b.h, r.rt, r.rtw, r.rth, b.rt, b.rtw, b.rth)
                    end
                end
            else
                -- mirrored batches (and the plain ones the unpatched build had merged them with): every triangle exactly once, in the game's order, the mirrored
                -- ones' UVs doubled back = the unpatched ones; the render targets: the plain ones' the same, the mirrored ones' twice the size on the mirrored axis
                local L, count = {}, {}
                for _, b in ipairs(g.base) do for _, h in ipairs(b.th) do L[#L + 1] = h count[h] = (count[h] or 0) + 1 end end
                local ok, total = true, 0
                local b1 = g.base[1]
                for _, r in ipairs(g.pat) do
                    local p = 1
                    for _, h in ipairs(r.th) do
                        while p <= #L and L[p] ~= h do p = p + 1 end
                        if p > #L then ok = false break end
                        p = p + 1
                        count[h] = (count[h] or 0) - 1
                    end
                    total = total + #r.th
                    local fl = band(r.wrap, WFU + WFV) ~= 0
                    local ww = b1.rtw * ((fl and band(r.wrap, WFU) ~= 0) and 2 or 1)
                    local wh = b1.rth * ((fl and band(r.wrap, WFV) ~= 0) and 2 or 1)
                    if r.rtw ~= ww or r.rth ~= wh or (not fl and r.rt ~= b1.rt) then ok = false end
                end
                for _, n in pairs(count) do if n ~= 0 then ok = false end end
                ok = ok and total == #L
                mir = mir + nflip
                split_plain = split_plain + (#g.pat - nflip)
                if ok then
                    mir_ok = mir_ok + nflip
                    split_ok = split_ok + (#g.pat - nflip)
                else
                    firstd = firstd or string.format("%s: %d unpatched batches (%d triangles), %d here (%d mirrored, %d triangles)", k, #g.base, #L, #g.pat, nflip, total)
                end
                if #g.pat > #g.base then merged[#merged + 1] = string.match(k, "^([^|]+)|") .. " t" .. (string.match(k, "|%-?%d+%.(%-?%d+)%.") or "?") end
            end
        end
        local mset, mlist = {}, {}
        for _, m in ipairs(merged) do if not mset[m] then mset[m] = true mlist[#mlist + 1] = m end end
        table.sort(mlist)
        check(nb > 0 and lonely == 0, "AGAINST THE UNPATCHED BUILD: %d batches there, %d here, every one in a group of the same scene, frame and unpatched key (%d groups without a partner)",
            nb, #REC, lonely)
        check(same > 0 and plain_bad == 0, "every batch of a group without a mirrored axis is byte for byte the unpatched one: %d the same (key, triangles, every emitted vertex's "
            .. "position, normal, UV and colour, its render target's name and size), %d differ%s", same, plain_bad, firstd and plain_bad > 0 and (" (first: " .. firstd .. ")") or "")
        check(mir > 0 and mir_ok == mir and split_ok == split_plain, "every mirrored batch is the unpatched one's triangles, in the game's order, with the UVs halved on the mirrored "
            .. "axis and nothing else changed, its render target twice as large there: %d of %d; %d plain batches split from a merge with mirrored draws, their triangles and "
            .. "render targets the unpatched ones': %d of %d%s", mir_ok, mir, split_plain, split_ok, split_plain, firstd and (mir_ok < mir or split_ok < split_plain)
            and (" (first: " .. firstd .. ")") or "")
        info("the unpatched build merged mirrored and plain draws of one texture in: %s (they need different render targets now)", #mlist > 0 and table.concat(mlist, ", ") or "nothing")
    end
end
return checks, fails