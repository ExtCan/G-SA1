-- lua_mock.lua - a mock of the Garry's Mod client for the addon's Lua, run in Garry's Mod's own LuaJIT by
-- tests/lua_host.c (build.py --test, Windows). Loaded by the test scripts:
--   local M = host_load(host_read(tests_dir .. "/lua_mock.lua"), "lua_mock.lua")()
--   M.root = <addon/lua directory>; M.load("gsa1/sh_config.lua"); ...
-- It provides the GMod globals the client files use (hooks, ConVars, console commands, an in-memory DATA folder,
-- Vector / Angle, render / mesh / cam / surface / draw, CreateMaterial, GetRenderTargetEx, entities, a local player)
-- with a controllable clock (M.T: SysTime, RealTime), and a mock of the module (M.module(): the gsa1 table, a character
-- whose draws can change every game pair, as during the Light Speed charge). M.frame(dt) runs one client frame the way
-- Garry's Mod does: Think, CreateMove, CalcView, the character entity's Draw and DrawTranslucent, PostRender.
-- G0 (the feature seam): include / AddCSLuaFile (M.included, M.cslua), file.Find on the "LUA" path (the addon's real
-- files under M.root through host_list, plus M.virtual[path] = source for test files that exist only in the test), the
-- spawn menu's options recorded in M.menu, FCVAR_* constants, gsa1.FEATURES in the mock module (opts.features).
-- 0.8.0: Model, weapons.Register / GetStored (the scripted weapons registered, M.weapons), NULL, the local player's
-- active weapon (M.player.active) and NW2 values, render.GetViewSetup / GetRenderTarget (M.view_setup, M.render_target;
-- nil unless a test sets them) - the shared file registers the character's empty hands (sh_net.lua, gsa1_060_weapon.md
-- review R.3.1) and the session log describes the views that draw the character (cl_log.lua, F4).
-- 0.9.2 (092-gsa1-char): util.PointContents (M.contents(pos) -> CONTENTS_* bits, 0 = empty) and the CONTENTS_* constants,
-- the local player's Alive (M.player.alive: false = dead), the user command's GetButtons / SetButtons (M.keys in, M.cmdOut
-- = the buttons left after the hooks), the mock module's host flags and host camera in Tick (M.ticks: the last tick's
-- arguments), the start rings in Create (M.creates), the game's water in GetState (M.mchars[id].water_attr /
-- water_level), the module's 0.9.2 constants (opts.host_flags = false / opts.host_camera = true change them).
-- 0.9.5 (095-gsa1-render): cam.Start (a table view, also orthographic: M.camStarts), render.BlurRenderTarget and
-- render.OverrideDepthEnable (counted), surface.SetMaterial / DrawTexturedRectUV (counted), util.TraceLine (M.traceLine(t)
-- -> a result; none: no hit; M.traces records each trace's start / end), file.Open on an in-memory file of the "GAME" path
-- (M.gamefiles[path] = its bytes as a string; Read / Seek / Tell / Size / Close; M.fileReads = { bytes of each Read }).
-- 0.9.8 (098-gsa1-followlua, this file's only editor): an entity's SetNoDraw (e.nodraw), the local player's GetVelocity
-- (M.player.vel) and OnGround (M.player.on_ground: false = in the air).
-- 0.9.9 (099-gsa1-playable, this file's only editor): gsa1.BUTTON_X (opts.button_x = false: a module without it); a render target remembers its
-- size mode and flags (M.rts[name].flags: the clamp bits).
-- No GMod code or data is used; the mock only follows the documented function signatures.
local M = {
    T = 1000.0, frameNo = 0, dt = 1 / 60, paused = false, ui = false, focus = true,
    console = {}, reported = {}, hooks = {}, cmds = {}, convars = {}, cvcb = {}, files = {}, appends = 0,
    classes = {}, entities = {}, materials = {}, nmaterials = 0, rts = {}, nrts = 0, calls = {},
    pitch = 10, yaw = 0, fov = 92.5, scrw = 3440, scrh = 1440, root = "addon/lua",
    material_cost = 0, draw_cost = 0, virtual = {}, included = {}, cslua = {}, menu = {}, weapons = {},
}
local noop = function() end
local function count(name) M.calls[name] = (M.calls[name] or 0) + 1 end

-- clock and frames
function SysTime() return M.T end
RealTime = SysTime
CurTime = SysTime
function FrameNumber() return M.frameNo end
function FrameTime() return M.paused and 0 or M.dt end
function RealFrameTime() return M.dt end
VERSION, VERSIONSTR, BRANCH = 251015, "2025.10.15", "x86-64"
CLIENT, SERVER = true, false

-- console
function print(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    host_write(table.concat(t, " ") .. "\n")
end
function MsgC(...)
    local t = {}
    for _, v in ipairs({ ... }) do if type(v) == "string" then t[#t + 1] = v end end
    M.console[#M.console + 1] = table.concat(t)
end
Msg = MsgC
function ErrorNoHalt(e) M.reported[#M.reported + 1] = tostring(e) end
ErrorNoHaltWithStack = ErrorNoHalt
function Color(r, g, b, a) return { r = r, g = g, b = b, a = a or 255 } end
color_white, color_black = Color(255, 255, 255), Color(0, 0, 0)

-- GMod's additions to the standard libraries
function math.Clamp(v, lo, hi) return math.min(math.max(v, lo), hi) end
function math.NormalizeAngle(a) return (a + 180) % 360 - 180 end
function string.Trim(s) return (string.gsub(s, "^%s*(.-)%s*$", "%1")) end
function string.StartWith(s, p) return string.sub(s, 1, #p) == p end

-- Vector / Angle (tables with metatables; GMod's are userdata)
local VMT = {}
VMT.__index = VMT
function Vector(x, y, z)
    if type(x) == "table" then return setmetatable({ x = x.x, y = x.y, z = x.z }, VMT) end
    return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, VMT)
end
function VMT.__add(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
function VMT.__sub(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
function VMT.__mul(a, b)
    if type(a) == "number" then return Vector(b.x * a, b.y * a, b.z * a) end
    return Vector(a.x * b, a.y * b, a.z * b)
end
function VMT.__unm(a) return Vector(-a.x, -a.y, -a.z) end
function VMT:Set(v) self.x, self.y, self.z = v.x, v.y, v.z end
function VMT:SetUnpacked(x, y, z) self.x, self.y, self.z = x, y, z end
function VMT:Add(v) self.x, self.y, self.z = self.x + v.x, self.y + v.y, self.z + v.z end
function VMT:Sub(v) self.x, self.y, self.z = self.x - v.x, self.y - v.y, self.z - v.z end
function VMT:Mul(k) self.x, self.y, self.z = self.x * k, self.y * k, self.z * k end
function VMT:Length() return math.sqrt(self.x * self.x + self.y * self.y + self.z * self.z) end
function VMT:Distance(v) return (self - v):Length() end
function VMT:Unpack() return self.x, self.y, self.z end

local AMT = {}
AMT.__index = AMT
function Angle(p, y, r)
    if type(p) == "table" then return setmetatable({ p = p.p, y = p.y, r = p.r }, AMT) end
    return setmetatable({ p = p or 0, y = y or 0, r = r or 0 }, AMT)
end
function AMT:Forward()
    local p, y = math.rad(self.p), math.rad(self.y)
    return Vector(math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), -math.sin(p))
end
function AMT:Right()
    local y = math.rad(self.y)
    return Vector(math.sin(y), -math.cos(y), 0)
end
function AMT:Up()
    local f, r = self:Forward(), self:Right()
    return Vector(r.y * f.z - r.z * f.y, r.z * f.x - r.x * f.z, r.x * f.y - r.y * f.x)
end

-- hooks, commands, ConVars
hook = {
    Add = function(ev, name, fn) M.hooks[ev] = M.hooks[ev] or {} M.hooks[ev][name] = fn end,
    Remove = function(ev, name) if M.hooks[ev] then M.hooks[ev][name] = nil end end,
}
function M.run_hook(ev, ...)
    local first
    for _, fn in pairs(M.hooks[ev] or {}) do
        local r = fn(...)
        if first == nil and r ~= nil then first = r end
    end
    return first
end
-- hook.Run (0.9.1: the character hooks of cl_character.lua, GSA1CharacterCreated ...): every listener, recorded in
-- M.hook_runs[name]
M.hook_runs = {}
hook.Run = function(ev, ...)
    M.hook_runs[ev] = (M.hook_runs[ev] or 0) + 1
    return M.run_hook(ev, ...)
end
concommand = { Add = function(name, fn) M.cmds[name] = fn end }
cvars = {
    AddChangeCallback = function(name, fn)
        M.cvcb[name] = M.cvcb[name] or {}
        table.insert(M.cvcb[name], fn)
    end,
}
local CVMT = {}
CVMT.__index = CVMT
function CVMT:GetString() return self.v end
function CVMT:GetFloat() return tonumber(self.v) or 0 end
function CVMT:GetInt() return math.floor(tonumber(self.v) or 0) end
function CVMT:GetBool() return (tonumber(self.v) or 0) ~= 0 end
function CVMT:SetString(s)
    local old = self.v
    self.v = tostring(s)
    for _, fn in ipairs(M.cvcb[self.name] or {}) do fn(self.name, old, self.v) end
end
CVMT.SetFloat, CVMT.SetInt = CVMT.SetString, CVMT.SetString
function CVMT:SetBool(b) self:SetString(b and "1" or "0") end
function M.cv(name, default)
    local cv = M.convars[name]
    if cv then return cv end
    cv = setmetatable({ name = name, v = tostring(default) }, CVMT)
    M.convars[name] = cv
    return cv
end
function CreateClientConVar(name, default, save, userinfo, help, lo, hi)
    local cv = M.cv(name, default)
    cv.save, cv.help, cv.lo, cv.hi, cv.client = save, help, lo, hi, true
    return cv
end
function CreateConVar(name, default, flags, help, lo, hi)
    local cv = M.cv(name, default)
    cv.flags, cv.help, cv.lo, cv.hi, cv.client = flags, help, lo, hi, false
    return cv
end
FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY = 128, 8192, 256
function GetConVar(name) return M.convars[name] end
function RunConsoleCommand(name, ...)
    local cv = M.convars[name]
    if cv then
        cv:SetString((...))
    elseif M.cmds[name] then
        M.cmds[name](nil, name, { ... }, table.concat({ ... }, " "))
    end
end
M.cv("fps_max", "60.19"); M.cv("mat_queue_mode", "-1"); M.cv("fov_desired", "92.5"); M.cv("mat_vsync", "1")
M.cv("volume", "1"); M.cv("snd_mute_losefocus", "1"); M.cv("host_timescale", "1"); M.cv("cl_forwardspeed", "10000")
M.cv("cl_sidespeed", "10000"); M.cv("joystick", "0")

-- the game, the system, files
system = {
    HasFocus = function() return M.focus end,
    IsWindows = function() return true end,
    IsLinux = function() return false end,
}
gui = { IsGameUIVisible = function() return M.ui end }
vgui = { CursorVisible = function() return false end }
game = { GetMap = function() return "gm_freespace_13" end, SinglePlayer = function() return true end }
engine = { ActiveGamemode = function() return "sandbox" end }
function ScrW() return M.scrw end
function ScrH() return M.scrh end
timer = { Simple = noop, Create = noop, Remove = noop }
chat = { AddText = noop }
spawnmenu = {
    AddToolCategory = noop,
    AddToolMenuOption = function(tab, category, class, name, cmd, config, cpanel)
        M.menu[#M.menu + 1] = { tab = tab, category = category, class = class, name = name, cpanel = cpanel }
    end,
}
net = {
    Start = noop, SendToServer = noop, WriteVector = noop, WriteUInt = noop, WriteFloat = noop, WriteBool = noop,
    Receive = noop, ReadVector = function() return Vector() end, ReadUInt = function() return 0 end,
    ReadFloat = function() return 0 end, ReadBool = function() return false end,
    WriteString = noop, ReadString = function() return "" end,               -- 0.9.2: the attacker's class (interact)
}
util = {
    IsBinaryModuleInstalled = function() return true end,
    NetworkStringToID = function() return 0 end,
    AddNetworkString = noop,
    IsInWorld = function() return true end,
    -- 0.9.2: the contents at a point (M.contents(pos) -> CONTENTS_* bits; none: empty)
    PointContents = function(p)
        count("PointContents")
        return M.contents and M.contents(p) or 0
    end,
    TraceHull = function(t)
        count("TraceHull")
        local out = t.output or {}
        out.HitPos = Vector(t.endpos)
        out.Hit = false
        return out
    end,
    -- 0.9.5: M.traceLine(t) -> the result (Hit, HitPos, Fraction, ...); without it nothing is hit
    TraceLine = function(t)
        count("TraceLine")
        if M.traces then M.traces[#M.traces + 1] = { start = Vector(t.start), endpos = Vector(t.endpos), mask = t.mask } end
        if M.traceLine then return M.traceLine(t) end
        local out = t.output or {}
        out.Hit, out.HitWorld, out.Fraction = false, false, 1
        out.HitPos = Vector(t.endpos)
        return out
    end,
}
file = {
    Size = function(p) return M.files[p] and #M.files[p] or -1 end,
    Exists = function(p) return M.files[p] ~= nil end,
    Delete = function(p) M.files[p] = nil end,
    Rename = function(a, b) M.files[b] = M.files[a] M.files[a] = nil return true end,
    Write = function(p, s) M.files[p] = s end,
    Read = function(p) return M.files[p] end,
    Append = function(p, s) M.files[p] = (M.files[p] or "") .. s M.appends = M.appends + 1 end,
    CreateDir = noop,
    -- the "LUA" path: the addon's files below M.root (host_list) and the test's virtual ones; other paths: nothing
    Find = function(pattern, path)
        if path ~= "LUA" then return {}, {} end
        local dir, filepat = string.match(pattern, "^(.*)/([^/]*)$")
        if not dir then dir, filepat = "", pattern end
        local out, seen = {}, {}
        for _, n in ipairs(host_list and host_list(M.root .. "/" .. dir, filepat) or {}) do
            seen[n] = true
            out[#out + 1] = n
        end
        local lpat = "^" .. string.gsub(string.gsub(filepat, "%.", "%%."), "%*", ".*") .. "$"
        for rel in pairs(M.virtual) do
            local d, n = string.match(rel, "^(.*)/([^/]*)$")
            if d == dir and string.match(n, lpat) and not seen[n] then out[#out + 1] = n end
        end
        table.sort(out)
        return out, {}
    end,
    -- 0.9.5: an in-memory file of M.gamefiles (path = the string of its bytes), else nil as before
    Open = function(path, mode, where)
        local data = M.gamefiles and M.gamefiles[path]
        if not data then return nil end
        count("file.Open")
        local f = { pos = 0 }
        function f:Read(n)
            n = math.max(0, math.min(n or 0, #data - self.pos))
            M.fileReads = M.fileReads or {}
            M.fileReads[#M.fileReads + 1] = n
            if n == 0 then return nil end
            local out = string.sub(data, self.pos + 1, self.pos + n)
            self.pos = self.pos + n
            return out
        end
        function f:Seek(p) self.pos = math.max(0, math.min(p, #data)) end
        function f:Tell() return self.pos end
        function f:Size() return #data end
        function f:EndOfFile() return self.pos >= #data end
        function f:Close() self.closed = true end
        M.openFiles = M.openFiles or {}
        M.openFiles[#M.openFiles + 1] = f
        return f
    end,
}

-- 1.0.0-beta1b (r1b-gsa1, gsa1_100_skins.md 6 G1-G6): a DATA tree, OFF unless a test turns it on (every older test sees the file functions above unchanged):
--   M.data = { [path] = bytes | { data = bytes, time = n } }  an in-memory tree (folders are the paths' prefixes; M.dataDirs[path] = true for an empty one), names kept as given
--   M.dataRoot = "<a real folder>"                           the DATA path on the disk (tests/lua_host.c host_list / host_stat / host_read): NTFS's own names and case (G6)
-- Windows-like: every lookup ignores case. Garry's Mod's own rules: file.Write and file.CreateDir lower-case the path, and file.Write refuses an ending outside the wiki's list (.txt, .dat,
-- .json, .xml, .csv, .dem, .vcd, .gma, .mdl, .phy, .vvd, .vtx, .ani, .vtf, .vmt, .png, .jpg, .jpeg, .mp3, .wav, .ogg). M.dataReads = { path, ... } (each Open, Read and Size of a DATA path),
-- M.dataWrites = { { op, path, refused } } (every write, delete, rename and folder made on DATA, refused or not), M.dataOpens = { path, ... } (file.Open on DATA)
do
    local base = {}
    for k, v in pairs(file) do base[k] = v end
    local WRITE_OK = { txt = true, dat = true, json = true, xml = true, csv = true, dem = true, vcd = true, gma = true, mdl = true, phy = true, vvd = true, vtx = true, ani = true,
                       vtf = true, vmt = true, png = true, jpg = true, jpeg = true, mp3 = true, wav = true, ogg = true }
    local function on(where) return where == "DATA" and (M.data ~= nil or M.dataRoot ~= nil) end
    local function norm(p) return string.lower((string.gsub(tostring(p or ""), "\\", "/"))) end
    local function rec(list, v) M[list] = M[list] or {} table.insert(M[list], v) end
    -- the in-memory tree: the entry of a path (any case), its bytes, its time
    local function mem_entry(p)
        local want = norm(p)
        for k, v in pairs(M.data) do
            if norm(k) == want then return k, v end
        end
        return nil
    end
    local function mem_bytes(v) if type(v) == "table" then return v.data or "" end return v end
    local function mem_isdir(p)
        local want = norm(p) .. "/"
        for k in pairs(M.data) do if string.sub(norm(k), 1, #want) == want then return true end end
        for k in pairs(M.dataDirs or {}) do if norm(k) == norm(p) then return true end end
        return false
    end
    local function disk(p) return M.dataRoot .. "/" .. p end
    local function lpat(filepat) return "^" .. string.gsub(string.gsub(string.lower(filepat), "%.", "%%."), "%*", ".*") .. "$" end
    function file.Find(pattern, path)
        if not on(path) then return base.Find(pattern, path) end
        rec("dataReads", "find " .. pattern)
        local dir, filepat = string.match(pattern, "^(.*)/([^/]*)$")
        if not dir then dir, filepat = "", pattern end
        if M.dataRoot then
            local files = host_list(disk(dir), filepat) or {}
            local dirs = host_list(disk(dir), filepat, 1) or {}
            return files, dirs
        end
        local want, pat = norm(dir) .. "/", lpat(filepat)
        local files, dirs, seen = {}, {}, {}
        local function add(k)
            local nk = norm(k)
            if string.sub(nk, 1, #want) ~= want then return end
            local rest = string.sub(k, #want + 1)
            local first, more = string.match(rest, "^([^/]+)(/?)")
            if not first or seen[string.lower(first)] then return end
            if not string.match(string.lower(first), pat) then return end
            seen[string.lower(first)] = true
            if more == "/" then dirs[#dirs + 1] = first else files[#files + 1] = first end
        end
        for k in pairs(M.data) do add(k) end
        for k in pairs(M.dataDirs or {}) do add(k .. "/") end
        table.sort(files)
        table.sort(dirs)
        return files, dirs
    end
    function file.Size(p, where)
        if not on(where) then return base.Size(p, where) end
        rec("dataReads", "size " .. p)
        if M.dataRoot then
            local size, _, isdir = host_stat(disk(p))
            if not size or isdir == 1 then return -1 end
            return size
        end
        local k, v = mem_entry(p)
        if not k then return -1 end
        return #mem_bytes(v)
    end
    function file.Time(p, where)
        if not on(where) then return 0 end
        if M.dataRoot then
            local _, t = host_stat(disk(p))
            return t or 0
        end
        local k, v = mem_entry(p)
        return k and type(v) == "table" and v.time or (k and 1700000000 or 0)
    end
    function file.Exists(p, where)
        if not on(where) then return base.Exists(p, where) end
        if M.dataRoot then return host_stat(disk(p)) ~= nil end
        return mem_entry(p) ~= nil or mem_isdir(p)
    end
    function file.IsDir(p, where)
        if not on(where) then return false end
        if M.dataRoot then
            local _, _, isdir = host_stat(disk(p))
            return isdir == 1
        end
        return mem_isdir(p)
    end
    function file.Read(p, where)
        if not on(where) then return base.Read(p, where) end
        rec("dataReads", "read " .. p)
        if M.dataRoot then return host_read(disk(p)) end
        local k, v = mem_entry(p)
        return k and mem_bytes(v) or nil
    end
    function file.Open(p, mode, where)
        if not on(where) then return base.Open(p, mode, where) end
        rec("dataOpens", p)
        rec("dataReads", "open " .. p)
        if M.dataOpenHook then M.dataOpenHook(p, mode) end
        if mode ~= "rb" and mode ~= "r" then
            rec("dataWrites", { "open " .. tostring(mode), p, false })
            return nil
        end
        local data
        if M.dataRoot then
            local _, _, isdir = host_stat(disk(p))
            if isdir == 1 then return nil end
            data = host_read(disk(p))
        else
            local k, v = mem_entry(p)
            data = k and mem_bytes(v) or nil
        end
        if not data then return nil end
        local f = { pos = 0 }
        function f:Read(n)
            n = math.max(0, math.min(n or 0, #data - self.pos))
            if M.dataReadHook then n = M.dataReadHook(p, n) or n end
            if n == 0 then return nil end
            local out = string.sub(data, self.pos + 1, self.pos + n)
            self.pos = self.pos + n
            return out
        end
        function f:Size() return #data end
        function f:Tell() return self.pos end
        function f:Seek(q) self.pos = math.max(0, math.min(q, #data)) end
        function f:EndOfFile() return self.pos >= #data end
        function f:Close() self.closed = true end
        return f
    end
    local function write_rule(p)
        local ext = string.match(string.lower(p), "%.([%w]+)$")
        return ext ~= nil and WRITE_OK[ext] == true
    end
    function file.Write(p, s, where)
        if not (M.data ~= nil or M.dataRoot ~= nil) then return base.Write(p, s, where) end
        local lp = norm(p)
        local ok = write_rule(lp)
        rec("dataWrites", { "write", lp, not ok })
        if ok and M.data then M.data[lp] = s end
    end
    function file.Append(p, s, where)
        if not (M.data ~= nil or M.dataRoot ~= nil) then return base.Append(p, s, where) end
        local lp = norm(p)
        local ok = write_rule(lp)
        rec("dataWrites", { "append", lp, not ok })
        if ok and M.data then M.data[lp] = (M.data[lp] or "") .. s end
    end
    function file.Delete(p, where)
        if not (M.data ~= nil or M.dataRoot ~= nil) then return base.Delete(p, where) end
        rec("dataWrites", { "delete", norm(p), false })
        if M.data then
            local k = mem_entry(p)
            if k then M.data[k] = nil end
        end
    end
    function file.Rename(a, b, where)
        if not (M.data ~= nil or M.dataRoot ~= nil) then return base.Rename(a, b, where) end
        rec("dataWrites", { "rename", norm(a) .. " -> " .. norm(b), false })
        return false
    end
    function file.CreateDir(p, where)
        if not (M.data ~= nil or M.dataRoot ~= nil) then return base.CreateDir(p, where) end
        rec("dataWrites", { "mkdir", norm(p), false })
        if M.data then
            M.dataDirs = M.dataDirs or {}
            M.dataDirs[norm(p)] = true
        end
    end
end

-- drawing
render = {}
for _, n in ipairs({ "OverrideBlend", "OverrideAlphaWriteEnable", "PushRenderTarget", "PopRenderTarget", "Clear",
                     "CapturePixels", "SuppressEngineLighting", "SetLightingOrigin", "ResetModelLighting",
                     "SetModelLighting", "SetLocalModelLights" }) do
    render[n] = function() count(n) end
end
function render.SetMaterial(m)
    count("SetMaterial")
    M.current = m
end
function render.GetDXLevel() return 95 end
function render.ComputeLighting() return Vector(0.5, 0.5, 0.5) end
function render.ReadPixel() return nil end
function render.GetViewSetup() return M.view_setup end            -- (a table with origin, angles, ... in GMod)
function render.GetRenderTarget() return M.render_target end      -- nil: the screen
mesh = {}
local in_mesh = {}
function mesh.Begin(a, b, c)
    count("mesh.Begin")
    in_mesh.mat, in_mesh.verts = M.current, 0
    M.inMesh = in_mesh
end
function mesh.End()
    count("mesh.End")
    if M.draw_cost > 0 then M.T = M.T + M.draw_cost end
    if M.onDraw and M.inMesh then M.onDraw(M.inMesh) end
    M.inMesh = nil
end
function mesh.Position() count("mesh.Position") end
function mesh.Normal() count("mesh.Normal") end
function mesh.TexCoord() count("mesh.TexCoord") end
function mesh.Color() count("mesh.Color") end
function mesh.AdvanceVertex()
    count("mesh.AdvanceVertex")
    if M.inMesh then M.inMesh.verts = M.inMesh.verts + 1 end
end
cam = { Start2D = noop, End2D = noop, Start3D = noop, End3D = noop }
-- 0.9.5: a view from a table (cam.Start: type, origin, angles, x, y, w, h, fov | ortho = { left, right, top, bottom })
M.camStarts = {}
function cam.Start(t)
    count("cam.Start")
    if M.camStarts then M.camStarts[#M.camStarts + 1] = t end
end
function render.BlurRenderTarget() count("BlurRenderTarget") end
function render.OverrideDepthEnable() count("OverrideDepthEnable") end
surface = { SetDrawColor = noop, DrawRect = function() count("DrawRect") end,
            SetMaterial = function() count("surface.SetMaterial") end,
            DrawTexturedRectUV = function() count("DrawTexturedRectUV") end }
draw = { NoTexture = noop, SimpleText = noop, SimpleTextOutlined = noop }
local MATMT = {}
MATMT.__index = MATMT
function MATMT:GetName() return self.name end
-- (the names fix after 1.0.0-beta1a: feat/cl_skinhud.lua's self-check asks what a material samples) IMaterial:GetTexture(key): the texture its parameter names (a render target of
-- GetRenderTargetEx by its name; Garry's Mod's error texture for a name no texture has, IsError true); ITexture:GetName / Width / Height / IsError (a render target here is the same kind of table)
function MATMT:GetTexture(key)
    local v = self.params and self.params[key]
    if type(v) == "table" then return v end
    if v == nil then return nil end
    return M.rts[tostring(v)] or setmetatable({ name = "error", w = 32, h = 32, error = true }, MATMT)
end
function MATMT:IsError() return self.error == true end
function MATMT:Width() return self.w or 0 end
function MATMT:Height() return self.h or 0 end
function CreateMaterial(name, shader, params)
    count("CreateMaterial")
    if M.material_cost > 0 then M.T = M.T + M.material_cost end
    local m = setmetatable({ name = name, shader = shader, params = params }, MATMT)
    M.nmaterials = M.nmaterials + 1
    M.materials[name] = m
    return m
end
function GetRenderTargetEx(name, w, h, size_mode, depth_mode, flags)
    count("GetRenderTargetEx")
    local rt = M.rts[name]
    if not rt then
        rt = setmetatable({ name = name, w = w, h = h, size_mode = size_mode, flags = flags }, MATMT)
        M.rts[name] = rt
        M.nrts = M.nrts + 1
    end
    return rt
end
function Mesh(mat) return { mat = mat, Draw = noop, Destroy = noop } end
MATERIAL_TRIANGLES, BLENDFUNC_ADD, BLEND_ONE, BLEND_ZERO = 2, 0, 1, 0
IMAGE_FORMAT_BGRA8888, IMAGE_FORMAT_RGBA8888, RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_NONE = 12, 0, 5, 2
MASK_SOLID_BRUSHONLY, RENDERGROUP_BOTH, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, TEXT_ALIGN_CENTER = 16395, 2, 0, 3, 1
IN_JUMP, IN_DUCK, IN_ATTACK, IN_ATTACK2, IN_RELOAD, IN_WALK = 2, 4, 1, 2048, 8192, 262144
CONTENTS_SOLID, CONTENTS_SLIME, CONTENTS_WATER = 1, 16, 32
COLLISION_GROUP_DEBRIS, COLLISION_GROUP_WORLD = 1, 20

-- entities and the local player
scripted_ents = { Register = function(t, name) M.classes[name] = t end }
function Model(path) return path end                              -- (precaches the model in GMod)
weapons = {
    Register = function(t, name)
        t.ClassName = name
        M.weapons[name] = t
    end,
    GetStored = function(name) return M.weapons[name] end,
}
NULL = setmetatable({ removed = true }, { __tostring = function() return "[NULL Entity]" end })
local function new_entity(cls)
    local e = setmetatable({ cls = cls, pos = Vector() }, { __index = M.classes[cls] or {} })
    e.Spawn, e.DrawShadow, e.SetRenderBounds = noop, noop, noop
    e.SetNoDraw = function(self, b) self.nodraw = b end
    e.SetPos = function(self, p) self.pos:Set(p) end
    e.GetPos = function(self) return Vector(self.pos) end
    e.Remove = function(self)
        self.removed = true
        if self.OnRemove then self:OnRemove() end
    end
    e.GetClass = function(self) return self.cls end
    return e
end
ents = {
    CreateClientside = function(cls)
        local e = new_entity(cls)
        M.entities[#M.entities + 1] = e
        if e.Initialize then e:Initialize() end
        return e
    end,
    FindInSphere = function() return {} end,
}
function IsValid(x)
    return x ~= nil and x ~= false and not (type(x) == "table" and x.removed)
end
M.player = new_entity("player")
M.player.pos = Vector(704, 132, -143)
M.player.EyeAngles = function() return Angle(M.pitch, M.yaw, 0) end
M.player.EyePos = function(self) return self.pos + Vector(0, 0, 64) end
M.player.IsPlayer = function() return true end
M.player.GetVelocity = function(self) return self.vel or Vector() end
M.player.OnGround = function(self) return self.on_ground ~= false end
M.player.Alive = function(self) return self.alive ~= false end     -- 0.9.2 (CreateMove while dead)
M.player.nw2 = {}
M.player.GetActiveWeapon = function(self) return self.active or NULL end
-- the view entity: the player itself unless a test looks through a camera (M.player.view_entity)
M.player.GetViewEntity = function(self) return self.view_entity or self end
M.player.GetNW2Bool = function(self, k, d)
    local v = self.nw2[k]
    if v == nil then return d end
    return v
end
M.player.SetNW2Bool = function(self, k, v) self.nw2[k] = v end
function LocalPlayer() return M.player end
function EyePos() return M.view_origin or Vector(0, 0, 0) end
function EyeAngles() return Angle(M.pitch, M.yaw, 0) end

-- require("gsa1"): the mock module (M.module() makes it)
function require(name)
    if name == "gsa1" and gsa1 then return gsa1 end
    error("module '" .. tostring(name) .. "' not found")
end

-- loading the addon's files (M.virtual[rel]: a file that exists only in the test)
function M.load(rel)
    local src = M.virtual[rel] or host_read(M.root .. "/" .. rel)
    if not src then return false end
    local fn, err = host_load(src, rel)
    if not fn then error(err) end
    fn()
    return true
end

-- GMod's include (a missing file is an error here, so a test notices it) and AddCSLuaFile (recorded)
function include(rel)
    M.included[#M.included + 1] = rel
    if not M.load(rel) then error("include: no file " .. tostring(rel)) end
end
function AddCSLuaFile(rel) M.cslua[#M.cslua + 1] = rel end

-- the mock module -------------------------------------------------------------------------------------------------
-- opts.archives: { [kind] = { count of archive 0, of archive 1, ... } }; opts.batches(pair, kind) -> list of
-- { archive, tex, flags, src, dst, wrap, pass, tris, prims }: the character's batches for a game pair
function M.module(opts)
    opts = opts or {}
    local G = {
        VERSION = "0.6.0", API_VERSION = 6, LIBSA1_VERSION = "0.2.0", SCALE = 4.0,
        BUTTON_JUMP = 1, BUTTON_ACTION = 2, BUTTON_ACTION2 = 4, BUTTON_X = opts.button_x ~= false and 0x40 or nil,
        FEATURES = opts.features or {}, FEATURE_ERRORS = opts.feature_errors or {},
        -- 0.9.2: the tick's host flags and host camera, the start rings
        TICK_HOST_FLAGS = opts.host_flags ~= false, TICK_HOST_CAMERA = opts.host_camera == true,
        INPUT_HOST_WATER_KNOWN = 1, INPUT_HOST_IN_WATER = 2, START_RINGS_MAX = 99,
    }
    local chars, nextId = {}, 1
    M.mchars, M.ticks, M.creates = chars, {}, {}
    local mesh_calls = 0
    function G.IsReady() return true end
    function G.Init() return true, "already initialised" end
    function G.InitPoll() return "ready", "", 0, false end
    function G.Status()
        return { ready = true, version = G.VERSION, api = 6, libsa1 = "0.2.0", build = "mock build", mesh_calls = mesh_calls,
                 mesh_errors = 0, mesh_saved = 0, vector_mode = 1, characters = 1, config = "<config>", disc_ms = 1,
                 disc_state = "ready" }
    end
    function G.Upgrades()
        local out = {}
        for _, u in ipairs(GSA1.UPGRADES) do out[#out + 1] = { kind = u.kind, name = u.name } end
        return out
    end
    function G.CharacterInfo() return { radius = 16, height = 40, eyes = 28, center = 20 } end
    function G.TextureArchives(kind)
        local a = (opts.archives or {})[kind] or { 4, 3 }
        local out = {}
        for i, n in ipairs(a) do out[i] = { name = "ARCHIVE" .. (i - 1), count = n } end
        return out
    end
    function G.Texture(kind, index, archive)
        return { w = 16, h = 16, fmt = 0, dfmt = 0, alpha = 0, name = "tex" .. archive .. "_" .. index,
                 runs = string.rep("\0\0\0\0\16\0\255\255\255\255", 16), nruns = 16, canary = false }
    end
    function G.Create(kind, pos, yaw, ups, rings)
        local id = nextId
        nextId = nextId + 1
        chars[id] = { kind = kind, pos = Vector(pos), acc = 0, pair = 0, gen = 1, bgen = 1, batches = nil,
                      startRings = rings }
        M.creates[#M.creates + 1] = { id = id, kind = kind, pos = Vector(pos), yaw = yaw, rings = rings }
        return id
    end
    function G.Destroy(id) chars[id] = nil return true end
    function G.Tick(id, sx, sy, yaw, buttons, dt, raw, hflags, co, ct)
        local c = chars[id]
        M.ticks.last = { id = id, sx = sx, sy = sy, yaw = yaw, buttons = buttons, dt = dt, raw = raw, hflags = hflags,
                         co = co and Vector(co), ct = ct and Vector(ct) }
        if not c then return nil, "no such character", "not_found" end
        c.hflags = hflags
        c.acc = c.acc + dt
        local n = 0
        while c.acc >= 1 / 30 do
            c.acc = c.acc - 1 / 30
            n = n + 1
            c.pair = c.pair + 1
            c.gen = c.gen + 1
            c.pos.x = c.pos.x + (opts.speed or 0) / 30
        end
        c.buttons = buttons
        return n
    end
    function G.GetState(id, out)
        local c = chars[id]
        if not c then return nil end
        out = out or {}
        out.x, out.y, out.z, out.vx, out.vy, out.vz, out.yaw = c.pos.x, c.pos.y, c.pos.z, opts.speed or 0, 0, 0, 0
        out.action, out.mode, out.ground, out.frame, out.step, out.pairs = 14, 4, true, 0, c.pair * 2, 1
        out.alpha, out.tick_ms, out.render_ms, out.view_ms, out.equipment, out.upgrades_ok = c.acc * 30, 0.05, 0.05,
            0.01, 0, true
        out.draws, out.sprites, out.lines, out.blended, out.sprite_batches = 40, 15, 0, 6, 2
        out.vertices, out.blend_layers, out.sprite_layers, out.sprite_max = 6000, 0.2, 0.1, 49.6
        out.water_attr, out.water_level, out.host_flags = c.water_attr or 0, c.water_level or 0, c.hflags or 0
        out.in_water = (c.water_attr or 0) % 4 >= 2
        return out
    end
    -- opts.batches returns the same list object for the same batch structure (a new object: a new structure)
    local default = { { 0, 0, 0x20, 1, 0, 3, 0, 500, 1 }, { 0, 1, 0x20, 1, 0, 3, 0, 300, 1 } }
    local function batches_of(c)
        if c.bpair == c.pair and c.batches then return c.batches end
        local list = opts.batches and opts.batches(c.pair, c.kind) or default
        if list ~= c.batches then c.bgen = c.bgen + 1 end
        c.batches, c.bpair = list, c.pair
        return list
    end
    -- the batch keys (made once per batch entry, as the module's strings are interned by Lua)
    local keys = setmetatable({}, { __mode = "k" })
    local function key_of(b)
        local k = keys[b]
        if not k then
            k = string.format("%d.%d.%X.%d.%d.%d.%d", b[1], b[2], b[3], b[4], b[5], b[6], b[7])
            keys[b] = k
        end
        return k
    end
    function G.Render(id, alpha)
        local c = chars[id]
        if not c then return nil, "no such character" end
        local list = batches_of(c)
        local tris = 0
        for _, b in ipairs(list) do tris = tris + b[8] end
        local a = alpha < 0 and c.acc * 30 or alpha
        return c.gen, c.bgen, c.pos.x, c.pos.y, c.pos.z, 0, true, a, tris, false
    end
    function G.Batches(id, out)
        local c = chars[id]
        if not c then return nil end
        local list = batches_of(c)
        local tris = 0
        for i, b in ipairs(list) do
            local e = out[i]
            if type(e) ~= "table" then
                e = {}
                out[i] = e
            end
            e.key = key_of(b)
            e.archive, e.tex, e.flags, e.src, e.dst, e.wrap, e.pass, e.tris, e.prims =
                b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9]
            e.all, e.mat, e.order, e.source = b[3], 0, i, 0
            tris = tris + b[8]
        end
        out.gen, out.count, out.triangles = c.bgen, #list, tris
        return #list
    end
    function G.PrepareView() return true end
    function G.EmitBatch(id, i)
        local c = chars[id]
        local b = c and c.batches and c.batches[i]
        if not b then return nil, "EmitBatch(id, batch)" end
        mesh_calls = mesh_calls + b[8] * 3 * 5
        return b[8] * 3
    end
    function G.PollEvents(out)
        out = out or {}
        out.pool = out.pool or {}
        local e = out.pool[1] or {}
        out.pool[1] = e
        e.type, e.id, e.bank, e.x, e.y, e.z, e.arg, e.step, e.character = 1, 724, 0, 0, 0, 0, 0, 0, 1
        out[1], out[2], out.count = e, nil, 1
        return out
    end
    function G.PollLog() return {} end
    function G.AudioUpdate() return 0 end
    function G.AudioStatus() return { open = false, active = 0 } end
    function G.AudioSettings() return true end
    function G.MoverCommit() return 0, 0 end
    function G.MoverUpdate() return true end
    function G.MoverForget() end
    function G.MoverStatus() return {} end
    function G.ShapeKnown() return false end
    function G.PadSettings() return true end
    function G.PadPoll(dt, paused, out)
        out = out or {}
        out.connected, out.active, out.yaw, out.pitch, out.reset = false, false, 0, 0, false
        return out
    end
    function G.PadStatus() return { enabled = true, available = false, backend = "mock" } end
    function G.WorldInfo() return nil end
    gsa1 = G
    return G
end

-- one client frame, the way Garry's Mod runs it: Think, CreateMove, CalcView, the entities' Draw / DrawTranslucent,
-- PostRender
local CMD = {}
CMD.__index = CMD
function CMD:GetSideMove() return 0 end
function CMD:GetForwardMove() return M.forward or 0 end
function CMD:KeyDown(k) return (M.keys or 0) % (2 * k) >= k end
function CMD:ClearMovement() end
function CMD:ClearButtons() M.cmdOut = 0 end
function CMD:GetButtons() return M.keys or 0 end
function CMD:SetButtons(b) M.cmdOut = b end
function CMD:GetViewAngles() return Angle(M.pitch, M.yaw, 0) end
function CMD:SetViewAngles() end
function CMD:GetMouseX() return 0 end
function CMD:GetMouseY() return 0 end
local cmd = setmetatable({}, CMD)
function M.frame(dt)
    dt = dt or M.dt
    M.dt = dt
    M.T = M.T + dt
    M.frameNo = M.frameNo + 1
    M.run_hook("Think")
    M.run_hook("CreateMove", cmd)
    local view = M.run_hook("CalcView", M.player, M.player:EyePos(), Angle(M.pitch, M.yaw, 0), M.fov, 3, 30000)
    M.view_origin = view and view.origin or M.player:EyePos()
    for _, e in ipairs(M.entities) do
        if not e.removed and e.Draw then e:Draw() end
    end
    for _, e in ipairs(M.entities) do
        if not e.removed and e.DrawTranslucent then e:DrawTranslucent() end
    end
    M.run_hook("PostRender")
end

-- check(cond, fmt, ...) with counters
M.fails, M.checks = 0, 0
function M.check(cond, fmt, ...)
    M.checks = M.checks + 1
    local msg = string.format(fmt, ...)
    print((cond and "  ok    " or "  FAIL  ") .. msg)
    if not cond then M.fails = M.fails + 1 end
    return cond
end
function M.info(fmt, ...) print("  info  " .. string.format(fmt, ...)) end

return M
