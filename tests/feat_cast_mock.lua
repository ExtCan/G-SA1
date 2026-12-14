-- feat_cast_mock.lua - 1.0.0-beta2: track P's one module mock (the cast, the photo menu and the wheels' Lua lanes share it): the module calls of photo mode's cast, from the frozen call list of
-- sadc docs/research/gsa1_100_photo.md 8.2 (gsa1.MotionLoad, MotionFits, MotionInfo, MotionFree, gsa1.EmoteQueue, gsa1.CastDrawTransform, gsa1.SetSilent; feature "cast" 1), on top of tests/lua_mock.lua's
-- M.module(). Not a test itself (the suite runs tests/feat_*_test.lua only).
--   local CM = host_load(host_read(tests .. "/feat_cast_mock.lua"), "feat_cast_mock.lua")()
--   CM.install(M, G [, opts])        G = M.module(...): adds the calls (each kept if the test made its own), G.FEATURES.cast = 1 (opts.feature: another version; false: none); opts.others: also the
--                                    other features' calls the cast uses (EmoteList, EmoteEventLoad / Ready, EmoteStop, FaceSequence, FaceMode, FaceStop, Look, HoldAir)
--   CM.saanim(spec) -> bytes         a made-up .saanim in photo 6.2's layout (never anyone's file): { parts = 73, frames = 10, type = 3 or 7, version = 2, rot16 = false, desc = "...", curves = false }
-- STRICTER THAN THE REAL BINDING on types: an argument of the wrong type raises a Lua error here (the real module answers nil, its usage line, "bad_argument" and never raises), so a call shape the real
-- module refuses fails loudly in the test that makes it; every other refusal is answered as the module answers it (nil, reason, code; READ src/module/bind_cast.cpp's Lua API). Every call is counted in CM.calls[name] and kept in CM.log (name and arguments). tests/feat_cast_lua_real.lua drives the
-- REAL module with the cast's own Lua (sadc docs/research/gsa1_100_b2.md M-17): what this mock accepts and the module refuses shows there.
-- Numbers only: the parts of each kind's body are photo 6.5's (MEASURED there in the owner's log and files); no game bytes, no game text.
local CM = { calls = {}, log = {}, motions = {}, queues = {}, xform = {}, silent = {}, faces = {}, looks = {}, stops = {} }

-- photo 6.5: each kind's body (kind 8: the Super body, Sonic's rows)
CM.PARTS = { [0] = 73, [1] = 24, [2] = 68, [3] = 73, [4] = 103, [5] = 78, [6] = 77, [7] = 73, [8] = 73 }
CM.TITLES = { [0] = "Sonic", [1] = "Dr. Eggman", [2] = "Tails", [3] = "Knuckles", [4] = "Tikal", [5] = "Amy", [6] = "E-102", [7] = "Big", [8] = "Super Sonic" }
CM.MAX_FILE, CM.MAX_LOADED, CM.MAX_STEPS = 16 * 1024 * 1024, 4096, 32
CM.SOURCES = { row = 0, extra = 1, event = 2, file = 3 }
CM.PLAYS = { once = true, loop = true, hold = true }

local band = bit.band

local function arg_error(fn, n, what, got)
    error(string.format("bad argument #%d to '%s' (%s expected, got %s)", n, fn, what, type(got)), 3)
end
local function check_number(fn, n, v) if type(v) ~= "number" then arg_error(fn, n, "number", v) end return v end
local function check_string(fn, n, v) if type(v) ~= "string" then arg_error(fn, n, "string", v) end return v end
local function check_table(fn, n, v) if type(v) ~= "table" then arg_error(fn, n, "table", v) end return v end
local function opt_number(fn, n, v) if v ~= nil and type(v) ~= "number" then arg_error(fn, n, "number", v) end return v end

local function record(name, ...)
    CM.calls[name] = (CM.calls[name] or 0) + 1
    CM.log[#CM.log + 1] = { name = name, args = { ... } }
end

-- little-endian readers (off from 0)
local function u8(s, off) return string.byte(s, off + 1) or 0 end
local function u16(s, off) return u8(s, off) + u8(s, off + 1) * 256 end
local function u32(s, off) return u8(s, off) + u8(s, off + 1) * 256 + u8(s, off + 2) * 65536 + u8(s, off + 3) * 16777216 end

-- the mock's own reading of a file: the header fields and the motion, with photo 6.4's sentences for what it checks (the real parser checks every field: LIB tests/motion_test.c)
local function parse(s)
    local n = #s
    if n > CM.MAX_FILE then return nil, "too big (over 16 MB)" end
    if n < 32 or string.sub(s, 1, 6) ~= "SAANIM" or u8(s, 6) ~= 0 then return nil, "not an SA Tools animation" end
    local version = u8(s, 7)
    if version ~= 2 then return nil, string.format("made by an older or newer SA Tools (version %d)", version) end
    local mo, meta, parts = u32(s, 8), u32(s, 12), u32(s, 16)
    if mo % 4 ~= 0 or mo < 20 or mo + 12 > n then return nil, "damaged (the motion is outside the file)" end
    if meta ~= 0 and (meta < mo + 12 or meta + 8 > n) then return nil, "damaged (the description is outside the file)" end
    if parts >= 2147483648 then return nil, "uses 16-bit rotations (chao-style); not in 1.0.0" end
    if parts < 1 or parts > 128 then return nil, "damaged (parts)" end
    local mdata, frames, typ, inp = u32(s, mo), u32(s, mo + 4), u16(s, mo + 8), u16(s, mo + 10)
    if frames < 2 then return nil, "too short" end
    if frames > 36000 then return nil, "longer than 10 minutes" end
    if typ ~= 3 and typ ~= 7 then return nil, "a face, camera or other kind of animation: only body animations" end
    local ch = typ == 7 and 3 or 2
    if band(inp, 0x0F) ~= ch or band(inp, 0xFF30) ~= 0 then return nil, "damaged (channels)" end
    if mdata < 20 or mdata + parts * ch * 8 > n then return nil, "damaged (the part table is outside the file)" end
    local desc = ""
    if meta ~= 0 then
        local at, chunks = meta, 0
        while at + 8 <= n and chunks < 64 do
            local tag, size = string.sub(s, at + 1, at + 4), u32(s, at + 4)
            chunks = chunks + 1
            if size > n - at - 8 then return nil, "damaged (description chunks)" end
            if tag == "DESC" then
                local raw = string.sub(s, at + 9, at + 8 + size)
                desc = string.sub(string.gsub(string.gsub(raw, "%z.*$", ""), "[^\32-\126]", ""), 1, 127)
            elseif tag == "END\0" or tag == "END " or string.sub(tag, 1, 3) == "END" then
                break
            end
            at = at + 8 + size
        end
    end
    return { parts = parts, frames = frames, type = typ, curves = band(inp, 0xC0) ~= 0, desc = desc, copy_bytes = n + 16 * parts * ch }
end
CM.Parse = parse

-- a float as 4 little-endian bytes (IEEE 754 single), for the made-up files
local function f32(x)
    if x == 0 then return "\0\0\0\0" end
    local sign = 0
    if x < 0 then sign, x = 1, -x end
    local m, e = math.frexp(x)                  -- x = m * 2^e, 0.5 <= m < 1
    e = e + 126
    local mant
    if e <= 0 then
        mant = math.floor(m * 2 ^ (23 + e) + 0.5)
        e = 0
    else
        mant = math.floor((m * 2 - 1) * 2 ^ 23 + 0.5)
        if mant >= 2 ^ 23 then mant, e = 0, e + 1 end
    end
    local b0, b1, b2 = mant % 256, math.floor(mant / 256) % 256, math.floor(mant / 65536) % 128 + (e % 2) * 128
    local b3 = math.floor(e / 2) + sign * 128
    return string.char(b0, b1, b2, b3)
end
local function le32(v)
    v = v % 4294967296
    return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 16777216) % 256)
end
local function le16(v) return string.char(v % 256, math.floor(v / 256) % 256) end
CM.f32, CM.le32, CM.le16 = f32, le32, le16

-- a made-up .saanim in photo 6.2's layout: the key lists from byte 20, then the per-node table, then the motion, then DESC and END. Every node has a rotation list of two keys (frame 0 and the last frame,
-- angles from spec.angle(node, key) or small numbers of the node's index); the root also a position list; type 7 a scale list of 1.0 on every node
function CM.saanim(spec)
    spec = spec or {}
    local parts, frames, typ = spec.parts or 73, spec.frames or 10, spec.type or 3
    local ch = typ == 7 and 3 or 2
    local lists, at = {}, 20
    local entries = {}
    local function add_list(keys)
        local off = at
        local b = {}
        for _, k in ipairs(keys) do
            b[#b + 1] = le32(k[1])
            for i = 2, 4 do
                local v = k[i]
                if k.int then b[#b + 1] = le32(v) else b[#b + 1] = f32(v) end
            end
        end
        lists[#lists + 1] = table.concat(b)
        at = at + #keys * 16
        return off, #keys
    end
    for node = 0, parts - 1 do
        local e = { offs = {}, counts = {} }
        -- position
        if node == 0 then
            local o, c = add_list({ { 0, 0, 0, 0 }, { frames - 1, 0, spec.lift or 0, 0 } })
            e.offs[1], e.counts[1] = o, c
        else
            e.offs[1], e.counts[1] = 0, 0
        end
        -- rotation (32-bit angles, 65536 a turn)
        local a = spec.angle or function(n, k) return (n * 37 + k * 911) % 4096 end
        local o, c = add_list({ { 0, a(node, 0), a(node, 1), a(node, 2), int = true }, { frames - 1, a(node, 3), a(node, 4), a(node, 5), int = true } })
        e.offs[2], e.counts[2] = o, c
        if ch == 3 then
            local so, sc = add_list({ { 0, 1, 1, 1 }, { frames - 1, 1, 1, 1 } })
            e.offs[3], e.counts[3] = so, sc
        end
        entries[#entries + 1] = e
    end
    local mdata = at
    local tb = {}
    for _, e in ipairs(entries) do
        for i = 1, ch do tb[#tb + 1] = le32(e.offs[i]) end
        for i = 1, ch do tb[#tb + 1] = le32(e.counts[i]) end
    end
    local table_bytes = table.concat(tb)
    at = at + #table_bytes
    local pad = (4 - at % 4) % 4
    at = at + pad
    local motion = at
    local inp = ch + (spec.curves and 0x80 or 0)
    local mot = le32(mdata) .. le32(frames) .. le16(typ) .. le16(inp)
    local meta = motion + 12
    local desc = spec.desc or "made-up test motion"
    local dpad = (4 - (#desc + 1) % 4) % 4
    local metab = "DESC" .. le32(#desc + 1 + dpad) .. desc .. "\0" .. string.rep("\0", dpad) .. "END\0" .. le32(0)
    local parts_word = parts + (spec.rot16 and 2147483648 or 0)
    local head = "SAANIM\0" .. string.char(spec.version or 2) .. le32(spec.motion_at or motion) .. le32(meta) .. le32(parts_word)
    return head .. table.concat(lists) .. table_bytes .. string.rep("\0", pad) .. mot .. metab
end

-- the gameplay and cutscene catalogue a test can use when it has none of its own (gsa1.EmoteList's shape, READ src/module/bind_emote.cpp): two rows, an extra motion, one cutscene animation
function CM.catalogue(kind, opts)
    opts = opts or {}
    if (kind == 1 or kind == 4) and not opts.eggman then return { n = 0 } end
    local t = {
        { key = "a14", source = 0, index = 14, name = "s_wait0", label = "", class = 0, group = "stand", frames = 60, play = "loop", flags = 0, dup = 0, dup_key = "" },
        { key = "a30", source = 0, index = 30, name = "s_pose1", label = "", class = 2, group = "pose", frames = 40, play = "once", flags = 0, dup = 0, dup_key = "" },
        { key = "x2", source = 1, index = 2, name = "s_extra2", label = "", class = 2, group = "pose", frames = 30, play = "hold", flags = 0, dup = 0, dup_key = "" },
        { key = "e5", source = 2, index = 5, name = "ev_motion5", label = "", class = 9, group = "cutscene", frames = 120, play = "once", flags = 0, dup = 0, dup_key = "", event = 3, event_order = 2,
          pace = 1, lift = 0, ready = true, cast = { "sonic" } },
    }
    t.n = #t
    return t
end

function CM.install(M, G, opts)
    opts = opts or {}
    CM.M, CM.G = M, G
    if opts.feature ~= false then G.FEATURES = G.FEATURES or {} G.FEATURES.cast = opts.feature or 1 end
    -- gsa1.EMOTE is bind_emote.cpp's table (the test's own when it has one); gsa1.CAST bind_cast.cpp's (READ src/module/bind_cast.cpp's Lua API, b2-p2-module, 2026-11-22)
    G.EMOTE = G.EMOTE or {}
    local E = G.EMOTE
    -- (the module's numbers, b2-p2-module's api.md 1: LOOP 0x100, KEEP_INPUT 0x8; the addon reads them from gsa1.EMOTE, never as numbers)
    E.LOOP, E.HOLD, E.KEEP_INPUT, E.IN_AIR = E.LOOP or 0x100, E.HOLD or 0x20, E.KEEP_INPUT or 0x8, E.IN_AIR or 4
    E.SPEED_MIN, E.SPEED_MAX = E.SPEED_MIN or 1 / 64, E.SPEED_MAX or 16
    G.CAST = G.CAST or { MAX_STEPS = CM.MAX_STEPS, APPEND = 0x40, SCALE_MIN = 0.25, SCALE_MAX = 4, OFFSET_MAX = 65536, MOTION_MAX_FILE = CM.MAX_FILE, MOTION = opts.motion ~= false, SILENT_KEEPS_LOOPS = true }
    local K = G.CAST
    local next_id = 1
    local gen = {}
    local function chars() return M.mchars or {} end
    local function own(name, fn) if not G[name] or opts.replace then G[name] = fn end end
    local function fps_ok(f) return f == nil or f == 60 or f == 30 end
    local function info_of(id, m, fps)
        local out = {}
        for k, v in pairs(m) do out[k] = v end
        out.id, out.seconds = id, m.frames / (fps or 60)
        return out
    end

    own("MotionLoad", function(bytes, name, fps)
        check_string("MotionLoad", 1, bytes)
        if name ~= nil then check_string("MotionLoad", 2, name) end
        opt_number("MotionLoad", 3, fps)
        record("MotionLoad", #bytes, name, fps)
        if not fps_ok(fps) then return nil, "MotionLoad(bytes, name, fps 60 or 30)", "bad_argument" end
        if not K.MOTION then return nil, "this libsa1 reads no animation files (SA1_API_MOTION)", "unsupported" end
        if #bytes < 32 then return nil, "too short to be an animation file", "bad_argument" end
        local loaded = 0
        for _ in pairs(CM.motions) do loaded = loaded + 1 end
        if loaded >= CM.MAX_LOADED then return nil, "too many animation files loaded at once (4096)", "limit" end
        local info, why = parse(bytes)
        if not info then return nil, why, "bad_argument" end
        local id = next_id
        next_id = next_id + 1
        info.name = name and (string.gsub(string.sub(name, 1, 96), "%c", "?")) or ""
        CM.motions[id] = info
        return id, info_of(id, info, fps)
    end)
    own("MotionFits", function(id, kind)
        check_number("MotionFits", 1, id)
        check_number("MotionFits", 2, kind)
        record("MotionFits", id, kind)
        if not K.MOTION then return nil, "this libsa1 reads no animation files (SA1_API_MOTION)", "unsupported" end
        local m = CM.motions[id]
        if not m then return nil, "no such animation", "not_found" end
        local want = CM.PARTS[kind]
        if not want then return nil, "MotionFits(id, kind 0..8)", "bad_argument" end
        if m.parts ~= want then
            return nil, string.format("made for a model with %d parts; %s has %d", m.parts, CM.TITLES[kind] or "?", want), "unsupported"      -- (libsa1's SA1_ERR_UNSUPPORTED: api.md 4)
        end
        return true, (opts.warn and opts.warn[id]) and true or false
    end)
    own("MotionInfo", function(id, fps)
        check_number("MotionInfo", 1, id)
        opt_number("MotionInfo", 2, fps)
        record("MotionInfo", id, fps)
        if not fps_ok(fps) then return nil, "MotionInfo(id [, fps 60 | 30])", "bad_argument" end
        local m = CM.motions[id]
        if not m then return nil, "no such animation", "not_found" end
        return info_of(id, m, fps)
    end)
    -- (the real one: the id is gone at once; "busy" a second value while a world's queue still plays its copy)
    own("MotionFree", function(id)
        check_number("MotionFree", 1, id)
        record("MotionFree", id)
        if not CM.motions[id] then return nil, "no such animation", "not_found" end
        CM.motions[id] = nil
        for _, q in pairs(CM.queues) do
            for _, st in ipairs(q.steps) do
                if st.src == "file" and st.index == id then return true, "busy" end
            end
        end
        return true
    end)
    own("EmoteQueue", function(id, steps, flags, link, fps)
        check_number("EmoteQueue", 1, id)
        check_table("EmoteQueue", 2, steps)
        opt_number("EmoteQueue", 3, flags)
        opt_number("EmoteQueue", 4, link)
        opt_number("EmoteQueue", 5, fps)
        record("EmoteQueue", id, steps, flags, link, fps)
        if link ~= nil and (link % 1 ~= 0 or link < -1 or link > 120) then return nil, "EmoteQueue(id, steps, flags, link -1 (8 pairs), 0 or 1..120)", "bad_argument" end
        if not fps_ok(fps) then return nil, "EmoteQueue(id, steps, flags, link, fps 60 or 30)", "bad_argument" end
        local n = #steps
        if n > K.MAX_STEPS then return nil, "at most " .. K.MAX_STEPS .. " steps", "bad_argument" end
        if n < 1 then return nil, "EmoteQueue(id, steps): at least one step", "bad_argument" end
        local c = chars()[id]
        if not c then return nil, "no such character (EmoteQueue(id of a character of yours, steps))", "not_found" end
        local copy = {}
        for i, st in ipairs(steps) do
            if type(st) ~= "table" then error(string.format("bad argument #2 to 'EmoteQueue' (step %d: table expected, got %s)", i, type(st)), 2) end
            local function no(why) return nil, "step " .. i .. ": " .. why, "bad_argument" end
            if type(st.src) ~= "string" or not CM.SOURCES[st.src] then return no("src \"row\", \"extra\", \"event\" or \"file\"") end
            if type(st.index) ~= "number" or st.index < 0 or st.index % 1 ~= 0 then return no("index a whole number (the row, the extra, the cutscene animation or a MotionLoad id)") end
            if st.play ~= nil and not (CM.PLAYS[st.play] or st.play == "default") then return no("play \"default\", \"once\", \"loop\" or \"hold\"") end
            if (st.play == "loop" or st.play == "hold") and i < n then return no("only the last step may loop or hold") end
            if st.speed ~= nil and (type(st.speed) ~= "number" or (st.speed ~= 0 and (st.speed < E.SPEED_MIN or st.speed > E.SPEED_MAX))) then return no("speed 0 (its own rate) or gsa1.EMOTE.SPEED_MIN .. SPEED_MAX") end
            if st.link ~= nil and (type(st.link) ~= "number" or st.link % 1 ~= 0 or st.link < -1 or st.link > 120) then return no("link -1 (the list's), 0 (none) or 1..120 pairs of blend") end
            if st.src == "file" then
                local m = CM.motions[st.index]
                if not m then return nil, "step " .. i .. ": no such animation", "not_found" end
                local want = CM.PARTS[c.kind]
                if want and m.parts ~= want then return no("made for another body") end
            end
            copy[i] = { src = st.src, index = st.index, play = st.play or "default", speed = st.speed or 0, link = st.link == nil and -1 or st.link }
        end
        if not K.MOTION then return nil, "this libsa1 has no longer animation queue (SA1_API_EMOTE_EX)", "unsupported" end
        local append = flags ~= nil and band(flags, K.APPEND) ~= 0
        if append and not CM.queues[id] then return nil, "nothing plays to append to", "unsupported" end
        if append then
            for _, st in ipairs(copy) do CM.queues[id].steps[#CM.queues[id].steps + 1] = st end
            CM.queues[id].appended = (CM.queues[id].appended or 0) + 1
        else
            CM.queues[id] = { steps = copy, flags = flags or 0, link = link, fps = fps, pair = c.pair }
        end
        return true
    end)
    own("CastDrawTransform", function(id, x, y, z, yaw, scale)
        check_number("CastDrawTransform", 1, id)
        record("CastDrawTransform", id, x, y, z, yaw, scale)
        if not chars()[id] then return nil, "no such character", "not_found" end
        gen[id] = (gen[id] or 0) + 1
        if x == nil and y == nil and z == nil and yaw == nil and scale == nil then
            CM.xform[id] = nil
            return true, gen[id]
        end
        check_number("CastDrawTransform", 2, x)
        check_number("CastDrawTransform", 3, y)
        check_number("CastDrawTransform", 4, z)
        opt_number("CastDrawTransform", 5, yaw)
        opt_number("CastDrawTransform", 6, scale)
        yaw, scale = yaw or 0, scale or 1
        if math.abs(x) > K.OFFSET_MAX or math.abs(y) > K.OFFSET_MAX or math.abs(z) > K.OFFSET_MAX then return nil, "CastDrawTransform(id, x, y, z host units, each within +-65536 [, yaw [, scale]])", "bad_argument" end
        if scale < K.SCALE_MIN or scale > K.SCALE_MAX then return nil, "CastDrawTransform(id, x, y, z, yaw, scale 0.25 .. 4)", "bad_argument" end
        if x == 0 and y == 0 and z == 0 and yaw == 0 and scale == 1 then CM.xform[id] = nil else CM.xform[id] = { x = x, y = y, z = z, yaw = yaw, scale = scale } end
        return true, gen[id]
    end)
    -- what the last PrepareView wrote with the transform (the mock: the character's vertices once a transform is set; nil without one)
    own("CastDrawBounds", function(id)
        check_number("CastDrawBounds", 1, id)
        record("CastDrawBounds", id)
        local xf = CM.xform[id]
        local c = chars()[id]
        if not (xf and c) then return nil end
        local v = opts.vertices or 6000
        return v, c.pos.x + xf.x - 20, c.pos.y + xf.y - 20, c.pos.z + xf.z, c.pos.x + xf.x + 20, c.pos.y + xf.y + 20, c.pos.z + xf.z + 40 * xf.scale, gen[id] or 0
    end)
    own("SetSilent", function(id, on)
        check_number("SetSilent", 1, id)
        if type(on) ~= "boolean" then arg_error("SetSilent", 2, "boolean", on) end
        record("SetSilent", id, on)
        if not chars()[id] then return nil, "no such character", "not_found" end
        CM.silent[id] = on or nil
        return true, 0, 0
    end)    -- the calls of other features the cast uses, only with opts.others (their real shapes: bind_emote.cpp, bind_faces.cpp, bind_look.cpp): without it a test's other features see the module as it made it
    if not opts.others then return CM end
    own("EmoteList", function(kind)
        check_number("EmoteList", 1, kind)
        record("EmoteList", kind)
        return CM.catalogue(kind, opts)
    end)
    own("EmoteStop", function(id)
        check_number("EmoteStop", 1, id)
        record("EmoteStop", id)
        CM.queues[id] = nil
        CM.stops[id] = (CM.stops[id] or 0) + 1
        return true
    end)
    own("FaceStop", function(id) check_number("FaceStop", 1, id) record("FaceStop", id) CM.faces[id] = nil return true end)
    own("EmoteEventLoad", function(kind, index) record("EmoteEventLoad", kind, index) return true end)
    own("EmoteEventReady", function(kind, index) record("EmoteEventReady", kind, index) return true end)
    own("FaceSequence", function(id, list, loop)
        check_number("FaceSequence", 1, id)
        record("FaceSequence", id, list, loop)
        CM.faces[id] = { list = list, loop = loop }
        return true
    end)
    own("FaceMode", function(id, mode) check_number("FaceMode", 1, id) record("FaceMode", id, mode) CM.faces[id] = CM.faces[id] or {} CM.faces[id].mode = mode return true end)
    own("Look", function(id, mode, a, b, c)
        check_number("Look", 1, id)
        record("Look", id, mode, a, b, c)
        CM.looks[id] = { mode = mode, a = a, b = b, c = c }
        return true
    end)
    own("HoldAir", function(id, on) record("HoldAir", id, on) return true end)
    return CM
end

-- a test's view of what a character's queue holds
function CM.QueueOf(id) return CM.queues[id] end
function CM.Reset()
    CM.calls, CM.log = {}, {}
end
return CM
