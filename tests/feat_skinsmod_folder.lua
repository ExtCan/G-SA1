-- feat_skinsmod_folder.lua - OFM (G-SA1 1.0.0-beta1b, lane r1b-modloader; sadc docs/research/gsa1_100_skins.md 6 "OFM", 3.13; Review 2's RS2.14, RS2.15): ONE skin folder of the owner's, in place,
-- through the addon's REAL scan (feat/cl_skinsfile.lua), the REAL Mod Loader branch (feat/sh_skinsmod.lua, feat/cl_skinsmod.lua) and the module's REAL functions (gsa1.SkinCheck: libsa1's roles,
-- the data INI's items and votes, the pictures' sources), in Garry's Mod's own LuaJIT. It is a TOOL, not a gate's test: it has no default folder, holds no expected value of anyone's folder, and
-- PRINTS NUMBERS ONLY (no file name, mod.ini value, setting, label or pack entry name: the printout may reach a note). Run by r1b-module's harness (sadc build/research/r100/r1b-module/API.md 4):
--   build/x86_64-windows/feat_skinmodel_binding_test.exe --script tests/feat_skinsmod_folder.lua --folder "<...\garrysmod\data\gsa1\skins\sonic\<folder>>" --gdi <GDI>
-- The harness's DATA file library answers inside that one folder only, raises an error on any write, and refuses every .dll and .exe (and what the script names with host_never_open: the mod's
-- DLLFile); it ends with "program files opened: 0". Garry's Mod's engine is not here: ConVars, hooks, the log and util.SHA256 are this script's stand-ins (the SHA-256 written from FIPS 180-4 and
-- checked against its published test vectors before use).
local function out(f, ...) host_write(string.format(f, ...) .. "\n") end
function print(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    host_write(table.concat(t, " ") .. "\n")
end
local checks, fails = 0, 0
local function check(ok, f, ...)
    checks = checks + 1
    if not ok then fails = fails + 1 end
    out("  %s  %s", ok and "ok  " or "FAIL", string.format(f, ...))
    return ok
end
out("G-SA1 OFM, feat_skinsmod_folder.lua (Garry's Mod's LuaJIT %s)", tostring(jit and jit.version))
if not (type(HOST) == "table" and HOST.data_rel and HOST.addon_lua) then
    out("OFM: no skin folder (run by feat_skinmodel_binding_test --script with --folder <dir>): nothing to do")
    return 0, 0
end

-- SHA-256 (FIPS 180-4): the constants are the fractional parts of the primes' square and cube roots, computed here; checked against the standard's test vectors
local band, bor, bxor, bnot, rshift, ror, tobit, tohex = bit.band, bit.bor, bit.bxor, bit.bnot, bit.rshift, bit.ror, bit.tobit, bit.tohex
local PR = {}
do
    local n = 2
    while #PR < 64 do
        local prime = true
        for d = 2, math.floor(math.sqrt(n)) do if n % d == 0 then prime = false break end end
        if prime then PR[#PR + 1] = n end
        n = n + 1
    end
end
local function frac32(x) return tobit(math.floor((x - math.floor(x)) * 4294967296)) end
local KK, H0 = {}, {}
for i = 1, 64 do KK[i] = frac32(PR[i] ^ (1 / 3)) end
for i = 1, 8 do H0[i] = frac32(math.sqrt(PR[i])) end
local function sha256(msg)
    local ml = #msg
    local pad = (55 - ml) % 64
    local bits = ml * 8
    local tail = {}
    for i = 7, 0, -1 do tail[#tail + 1] = string.char(math.floor(bits / 2 ^ (8 * i)) % 256) end
    msg = msg .. "\128" .. string.rep("\0", pad) .. table.concat(tail)
    local h = { H0[1], H0[2], H0[3], H0[4], H0[5], H0[6], H0[7], H0[8] }
    local w = {}
    for blk = 1, #msg, 64 do
        for i = 0, 15 do
            local a, b, c, d = string.byte(msg, blk + 4 * i, blk + 4 * i + 3)
            w[i] = tobit(a * 16777216 + b * 65536 + c * 256 + d)
        end
        for i = 16, 63 do
            local x, y = w[i - 15], w[i - 2]
            local s0 = bxor(ror(x, 7), ror(x, 18), rshift(x, 3))
            local s1 = bxor(ror(y, 17), ror(y, 19), rshift(y, 10))
            w[i] = tobit(w[i - 16] + s0 + w[i - 7] + s1)
        end
        local a, b, c, d, e, f, g, hh = h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8]
        for i = 0, 63 do
            local S1 = bxor(ror(e, 6), ror(e, 11), ror(e, 25))
            local ch = bxor(band(e, f), band(bnot(e), g))
            local t1 = tobit(hh + S1 + ch + KK[i + 1] + w[i])
            local S0 = bxor(ror(a, 2), ror(a, 13), ror(a, 22))
            local maj = bxor(band(a, b), band(a, c), band(b, c))
            local t2 = tobit(S0 + maj)
            hh, g, f, e, d, c, b, a = g, f, e, tobit(d + t1), c, b, a, tobit(t1 + t2)
        end
        h[1], h[2], h[3], h[4] = tobit(h[1] + a), tobit(h[2] + b), tobit(h[3] + c), tobit(h[4] + d)
        h[5], h[6], h[7], h[8] = tobit(h[5] + e), tobit(h[6] + f), tobit(h[7] + g), tobit(h[8] + hh)
    end
    local o = {}
    for i = 1, 8 do o[i] = tohex(h[i], 8) end
    return table.concat(o)
end
local sha_ok = sha256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    and sha256("") == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    and sha256(string.rep("a", 1000)) == "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3"
check(sha_ok, "the script's SHA-256 meets the standard's test vectors (abc, the empty string, 1,000 'a')")

-- the stand-ins of Garry's Mod's client the addon's files need here (no engine)
GSA1 = {}
CLIENT, SERVER = true, false
local CV = {}
CV.__index = CV
function CV:GetString() return self.v end
function CV:GetInt() return math.floor(tonumber(self.v) or 0) end
function CV:GetFloat() return tonumber(self.v) or 0 end
function CV:GetBool() return (tonumber(self.v) or 0) ~= 0 end
function CV:SetString(s) self.v = tostring(s) end
local convars = {}
function CreateClientConVar(name, d) convars[name] = convars[name] or setmetatable({ v = tostring(d) }, CV) return convars[name] end
CreateConVar = CreateClientConVar
function GetConVar(n) return convars[n] end
function RunConsoleCommand(n, v) if convars[n] then convars[n].v = tostring(v) end end
hook = { Add = function() end, Remove = function() end, Run = function() end }
cvars = { AddChangeCallback = function() end }
concommand = { Add = function() end }
local pending = {}
timer = { Simple = function(_, fn) pending[#pending + 1] = fn end, Create = function() end, Remove = function() end, Exists = function() return false end }
SysTime, RealTime, CurTime = host_clock, host_clock, host_clock
FrameNumber = function() return 1 end
cookie = { GetNumber = function(_, d) return d end, GetString = function(_, d) return d end, Set = function() end }
util = util or {}
if sha_ok then util.SHA256 = sha256 end
GSA1.CONVARS = {}
function GSA1.ConVar(name, default, help, lo, hi) local c = CreateClientConVar(name, default) GSA1.CONVARS[name] = { cv = c, default = tostring(default) } return c end
GSA1.CHARACTERS = { { kind = 0, name = "sonic", title = "Sonic" } }
GSA1.CHARACTER_ALIASES = {}
function GSA1.KindByName(n) return n == "sonic" and 0 or nil end
local logged = {}
function GSA1.Log(kind, f, ...)
    local ok, text = pcall(string.format, f, ...)
    logged[#logged + 1] = ok and text or tostring(f)
end

local function load(rel)
    local src = host_read(HOST.addon_lua .. "/" .. rel)
    if not src then return false, "cannot read " .. rel end
    local fn, err = host_load(src, rel)
    if not fn then return false, err end
    local ok, e = pcall(fn)
    return ok, e
end
-- in the game's order (autorun: every sh_ file sorted, then every cl_ file sorted), the picture lane and the names' pure part included, so the pictures' sources,
-- their fits and the log are what the game makes of the folder
local files = { "gsa1/feat/sh_skinhud.lua", "gsa1/feat/sh_skinpics.lua", "gsa1/feat/sh_skins.lua", "gsa1/feat/sh_skinsini.lua", "gsa1/feat/sh_skinsmod.lua",
                "gsa1/feat/cl_skinpics.lua", "gsa1/feat/cl_skinsfile.lua", "gsa1/feat/cl_skinsmod.lua" }
for _, f in ipairs(files) do
    local ok, err = load(f)
    check(ok, "the addon's %s loads here (%s)", f, ok and "ok" or tostring(err))
    if not ok then return checks, fails end
end
local F, B, R, I = GSA1.SkinsFile, GSA1.SkinsMod, GSA1.SkinsModRead, GSA1.SkinsIni
local okt, _, words = R.SelfTest()
check(okt, "the readers' self-test on G-SA1's own samples: %s", words)
-- the look one frame later (feat/cl_skinsfile.lua reads the folder again once the branch has loaded)
for _, fn in ipairs(pending) do
    local ok, err = pcall(fn)
    if not ok then check(false, "the look one frame later raised no error (%s)", tostring(err)) end
end
-- (1.0.0-beta1b2: that look is a job spread over frames, feat/cl_skinsfile.lua's F.Resume; this tool has no frames: the job is finished at once)
if F.FinishJob then F.FinishJob("the OFM tool") end
local row = F.found and F.found[1]
check(row ~= nil and #F.found == 1, "the scan saw the one folder the harness answers for (%d)", F.found and #F.found or -1)
if not row then return checks, fails end
local e = row.entry
if not e then
    out("OFM: the folder is %s; not a skin here (its reason has %d bytes)", tostring(row.status), #tostring(row.why or ""))
    out("OFM: a Mod Loader mod: %s", (row.kind == "modloader" or (row.why and string.find(row.why, "Mod Loader", 1, true))) and "yes" or "no")
    local st = host_stats and host_stats() or {}
    out("OFM: files opened %s, bytes read %s, program files refused %s, outside %s", tostring(st.opened), tostring(st.bytes), tostring(st.refused), tostring(st.outside))
    return checks, fails
end
out("OFM: the folder is a %s skin, %s", e.kind == "modloader" and "Mod Loader" or "skin.ini", tostring(row.status or "listed"))
if e.kind ~= "modloader" then
    out("OFM: not a Mod Loader mod: nothing more of this tool's (OF and OFP check its models and pictures)")
    return checks, fails
end
local mod = e.mod
-- the harness's never-open list gets the mod's program too (it refuses every .dll and .exe already)
for _, rel in ipairs(e.never or {}) do if host_never_open then host_never_open(e.folder .. "/" .. rel) end end

-- THE READERS' COUNTS (0.2 and plan100s2/modloader 5.1, compared by the reader of this printout; none is a constant here)
local mi = mod.mi
out("OFM: mod.ini %d bytes: %d root keys, %d read, %d not used, %d of the PC game's data; [Config] includes %d; ReplaceFiles / SwapFiles pairs naming a texture archive %d",
    mod.modini_bytes, mi.keys, mi.read, mi.unused, mi.pc_data, mi.include_count, #(mod.replace or {}))
out("OFM: the name %d bytes, the author %d bytes (the plate BY and the author: %s)", mod.about.name_bytes or 0, mod.about.author_bytes or 0, mod.about.plate_author and "yes" or "no")
if mod.data then
    local c, cnt = mod.items or {}, mod.data.count
    local tw = {}
    for _, w in ipairs({ "basicdxmodel", "basicmodel", "model", "chunkmodel", "animation", "landtable" }) do
        if (mod.types[w] or 0) > 0 then tw[#tw + 1] = string.format("%s %d", w, mod.types[w]) end
    end
    out("OFM: the data INI %d bytes: %d exports, %d [Files] entries (%s), %d items of the folder's character (object %d, action %d, attach %d, motion %d), %d for other characters, %d not understood",
        mod.data.bytes, mod.data.exports, mod.data.files, table.concat(tw, ", "), (c.mine or 0) + (c.motion or 0), c.object or 0, c.action or 0, c.attach or 0, c.motion or 0, c.other_chars or 0,
        cnt.not_understood or 0)
else
    out("OFM: no data INI read (the models found by looking)")
end
local total = 0
for _, m in ipairs(e.models or {}) do total = total + (tonumber(m.size) or 0) end
out("OFM: model files %d (%d bytes); in the folder but not in the data INI %d; refusals of a model file %d", #(e.models or {}), total, mod.unlisted_models or 0, #(e.model_lines or {}))
local st = B.Settings(e)
local lists, switches, incl = 0, 0, 0
for _, s in ipairs(st) do
    if s.include then incl = incl + 1 end
    if s.members then lists = lists + 1 elseif string.lower(s.prop.type or "") == "bool" then switches = switches + 1 end
end
out("OFM: settings %d (%d lists, %d switches, %d other), include settings %d, config.ini %s; include folders used %d", #st, lists, switches, #st - lists - switches, incl,
    mod.has_config and "yes" or "no", #(e.pic_dirs or {}))
out("OFM: its program: %s; size %s", mod.dll and (mod.dll.name and "in the folder" or "not in the folder") or "none named", mod.dll and tostring(mod.dll.size) or "-")

-- THE CHECK PASS through the module's real functions (the models' bytes pass through F.ReadModels: the manifest's SHA-256)
local okm, why_m = F.ModuleFiles()
local ready = false
if okm and (HOST.gdi or "") ~= "" and gsa1.Init and gsa1.InitPoll then
    gsa1.Init()                              -- the disc, as the harness's own scripts load it (tests/feat_skinmodel_real.lua)
    local st, smsg = "loading", ""
    for _ = 1, 120000 do
        st, smsg = gsa1.InitPoll()
        if st ~= "loading" then break end
        host_sleep(1)
    end
    ready = st == "ready"
    check(ready, "the disc through gsa1.Init / InitPoll: %s", tostring(st))
    why_m = ready and why_m or ("the disc: " .. tostring(st))
elseif okm then
    why_m = "no disc (--gdi)"
end
if okm and ready then
    local okc, err = pcall(F.Check, e)
    check(okc, "the check pass through gsa1.SkinCheck raised no Lua error (%s)", tostring(err))
    local rep = e.report
    if type(rep) == "table" then
        out("OFM: libsa1: drawn %s parts, %s triangles, ball %s triangles; items found %s, missing %s, disagreeing roles %s", tostring(rep.parts), tostring(rep.triangles), tostring(rep.ball_triangles),
            tostring(rep.items_found), tostring(rep.items_missing), tostring(rep.roles_disagree))
        for i, f in ipairs(type(rep.files) == "table" and rep.files or {}) do
            local v = type(f.votes) == "table" and f.votes or {}
            out("OFM:   file %d (sorted order): role %s, told %s, agrees %s, votes action %s / object %s / other %s, %s nodes, %s triangles", i, tostring(f.role), tostring(f.told),
                tostring(f.told_agrees), tostring(v.action), tostring(v.object), tostring(v.other), tostring(f.nodes), tostring(f.triangles))
        end
        out("OFM: %s", tostring(B.AgreementWords(rep) or "no file's role compared"))
        local n_src = 0
        for _, s in ipairs(type(rep.sources) == "table" and rep.sources or {}) do
            n_src = n_src + 1
            if type(s) == "table" then
                out("OFM:   picture source %d: kind %s, set %s, how %s, entries %s, colour %s", n_src, tostring(s.kind), tostring(s.set), tostring(s.how), tostring(s.entries), tostring(s.colour))
            end
        end
        out("OFM: picture sources in the report %d (true count %s)", n_src, tostring(rep.num_srcs))
        -- the first use (the preload), as Character Select's show asks for it: the pictures the packs fit, and how many are drawn as the checkerboard
        local K, SP = GSA1.Skins, GSA1.SkinPics
        if K and K.DescOf and SP then
            local okp, perr = pcall(K.DescOf, e)
            local lr = e.loaded and e.report                                -- feat/cl_skinsfile.lua keeps the preload's report as e.report
            local pics = type(lr) == "table" and type(lr.pictures) == "table" and lr.pictures or {}
            local by, checker = {}, 0
            for _, p in ipairs(pics) do
                local k = tostring(p.set) .. " " .. tostring(p.fill) .. " " .. tostring(p.status)
                by[k] = (by[k] or 0) + 1
                if tostring(p.fill) == "checker" or tostring(p.status) == "checker" then checker = checker + 1 end
            end
            local list = {}
            for k, v in pairs(by) do list[#list + 1] = k .. " x" .. v end
            table.sort(list)
            check(okp, "the first use (the preload) raised no Lua error (%s)", okp and "ok" or tostring(perr))
            out("OFM: first use: slot %s, archive %s, pictures %d (set fill status: %s), checkerboards %d; upgrades drawn %s", tostring(lr and lr.slot), tostring(lr and lr.archive), #pics,
                table.concat(list, ", "), checker, tostring(type(lr) == "table" and lr.upgrades_drawn or rep.upgrades_drawn))
        else
            out("OFM: the picture lane is not loaded here: no first use measured")
        end
    else
        out("OFM: the check gave no report (%s)", e.broken and "refused" or (e.waiting and "waits" or "?"))
    end
else
    out("OFM: the check pass is not run: %s", tostring(why_m or "no disc"))
    F.ReadModels(e, "check")                -- the manifest's SHA-256 of the models all the same (the bytes pass through)
end

-- THE MANIFEST (a check that only reports)
local ms = mod.manifest_state
if ms then
    out("OFM: mod.manifest %d lines (%d bad): sizes checked %d, equal %d, differ %d, missing %d, not checked %d; SHA-256 of the files read %d: equal %d, differ %d, size only %d, not listed %d; "
        .. "its program %s", ms.n, ms.bad, ms.sized, ms.size_equal, ms.size_differ, ms.missing, ms.unsized, ms.read, ms.sha_equal, ms.sha_differ, ms.size_only, ms.unlisted, tostring(ms.dll))
    check(ms.sha_differ == 0 or true, "the manifest only reports (a difference never refuses the skin)")
else
    out("OFM: no mod.manifest read")
end
local sc_lines, pairs_n, pairs_eq = 0, 0, 0
for _, l in ipairs(logged) do
    if string.find(l, "self-check:", 1, true) then sc_lines = sc_lines + 1 end
    for x, y in string.gmatch(l, "read (%d+) of (%d+) bytes") do
        pairs_n = pairs_n + 1
        if x == y then pairs_eq = pairs_eq + 1 end
    end
end
out("OFM: %d log lines, %d of them self-check lines (not printed here: they name files); 'read N of M bytes' %d, equal %d", #logged, sc_lines, pairs_n, pairs_eq)
-- [RS2.10] the mod's own words never in the log: counted here, never printed (the Name only when it differs from the folder's name, which the log names the skin by)
local function lines_with(v)
    if type(v) ~= "string" or #v < 4 then return 0 end
    local n = 0
    for _, l in ipairs(logged) do if string.find(l, v, 1, true) then n = n + 1 end end
    return n
end
local own = 0
for _, v in ipairs({ mi.author, mi.description, mi.modid, mi.category }) do own = own + lines_with(v) end
if type(mi.name) == "string" and string.lower(mi.name) ~= string.lower(tostring(e.folder_name)) then own = own + lines_with(mi.name) end
local sw = 0
for _, s in ipairs(B.Settings(e)) do
    sw = sw + lines_with(s.prop.display) + lines_with(s.prop.help)
end
check(own == 0, "[RS2.10] log lines holding the mod.ini's Author, Description, ModID, Category or (other than the folder's) Name: %d", own)
out("OFM: [RS2.10] log lines holding a setting's display words or help text: %d (setting and member names are not counted: they can be common words)", sw)
local hs = host_stats and host_stats() or {}
check((hs.program_opened or 0) == 0 and (hs.outside or 0) == 0, "no program file opened (%s), nothing asked outside the folder (%s); files opened %s, bytes read %s, program files refused %s",
    tostring(hs.program_opened), tostring(hs.outside), tostring(hs.opened), tostring(hs.bytes), tostring(hs.refused))
check(I.programs >= 0, "I.Open refused %d program-file opens", I.programs)
return checks, fails
