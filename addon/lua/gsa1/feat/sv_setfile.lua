-- G-SA1 feature "setfile", server part (1.0.0-beta2, lane b2-set; sadc docs/research/gsa1_100_set.md 2, 5-7, 9, 10 with its
-- reviews; gsa1_100_b2.md 4.1 and M-18). Pure Lua: a dedicated server needs no module and no disc for it.
--
-- The entity is the record (2): Save walks the server's objects (feat/sv_objects.lua O.all) and, beside them, the Board On
-- and Board Off boxes (GSA1Trigger entities, never in O.all: READ sh_objects.lua O.IsObject), and writes one line each
-- through feat/sh_setfile.lua; Load reads a file whole, checks all of it before touching anything (all or nothing: 7.3),
-- and makes the entities again the way O.ServerSpawn and B.ServerSpawn do, at most 64 a tick. Nothing else keeps a list.
--   * Files: your own under garrysmod/data/gsa1/sets/<map>/<name>.<letter>.txt (read and written), a Workshop level's
--     under data_static/gsa1/sets/<map>/ through the "GAME" path (read only, "(Workshop)"); your own copy wins, file by
--     file (6). A Workshop folder that file.Find cannot list still offers its known names default.<letter>.txt
--     (file.Exists, as Garry's Mod's own TTT reads data_static: READ ent_replace.lua:570).
--   * Save (7.2): written to <name>.<letter>.tmp.txt, read back, parsed, its count compared, then put over the old file;
--     a failed write says so and leaves the old one (moved aside to <name>.<letter>.old.txt, never deleted, until the new
--     one reads back; the new text then stays in the .tmp file). An object with a value outside its row (or not a finite
--     number) is left out and counted, so Save never writes a file its own Load refuses.
--   * Load (7.3): the file's size first (over 1 MiB refused unread), then the whole parse, the server's cap
--     (gsa1_sv_setfile_max) and the free entities; the map line against this map (by hand: the page asks; Character Select
--     only offers the map's own); Replace writes the objects on the map to _unsaved.<letter>.txt first when they changed
--     since saved (by hand the page asks), then removes them; "Add to what is here" keeps them and is one undo block. One
--     load at a time. GSA1SetLoading goes out before the first removal, GSA1SetLoaded when the last entity is made (and on
--     each client when it has seen them all, or after 5 s: feat/cl_setfile.lua).
--   * No SET (7.5, the owner's answer 5, question 23's default): op none forgets the loaded SET and keeps every object.
--   * Every op asks O.MayReset(ply) (an admin, the listen host, single player) and a rate limit; gsa1_sv_setfile 0 refuses
--     them. A request carries a name of at most 48 bytes, a letter as an index into the table of nine and a map folder
--     name, never a path and never file contents (9). No message from a client can send a file. A status request (the
--     page's poll) is inside the same rate limit, dropped without a word past it; it is answered to every player, also
--     with gsa1_sv_setfile 0, because it is the info message every client gets on join and on each change (9) and the
--     page's status line says "SET files are off on this server" from it.
-- No listener here loads anything on a character change (7.4): the only loads are a load by hand, a pick on Character
-- Select (b2-setrow's row, through GSA1.SetFile.Load) and a next stage.
GSA1 = GSA1 or {}
local SF = GSA1.SetFile
if not SF then return end

for _, n in pairs(SF.NET) do util.AddNetworkString(n) end

SF.PER_TICK = 64                 -- entities a tick (7.3 step 4)
SF.EDICT_MAX, SF.EDICT_MARGIN = 8192, 512
SF.RATE, SF.BURST = 4, 8         -- ops a second per player
SF.CHANGED_CACHE = 2.5           -- s: "changed since saved" for the status is worked out at most this often (a
                                 -- serialisation of the map: about 30 ms at 4,096 objects, MEASURED by
                                 -- tests/feat_setfile_test.lua's full file); a load works it out fresh (SF.Changed(true))

SF.sv = SF.sv or {}
local S = SF.sv
S.info = S.info or { loaded = false }      -- the loaded SET (empty under No SET)
S.last = S.last                            -- the SET loaded or saved last ({ name, letter, folder }): Load again
S.loadId = S.loadId or 0
S.peek = S.peek or {}                      -- [path] = { size, time, head }: the list's headers

local function now() return CurTime() end
-- a folder of DATA, each level made (gsa1, gsa1/sets, gsa1/sets/<map>)
local function mkdirs(path)
    local acc = nil
    for part in string.gmatch(path, "[^/]+") do
        acc = acc and (acc .. "/" .. part) or part
        if not file.IsDir(acc, "DATA") then file.CreateDir(acc) end
    end
end
local function map_now() return string.lower(game.GetMap() or "") end
local function valid(e) return e ~= nil and e ~= NULL and IsValid(e) end

local function board_classes()
    local B = GSA1.Board
    local out = {}
    if B and B.CLASSES then
        for _, c in ipairs(B.CLASSES) do out[#out + 1] = c.class end
    else
        out = { "gsa1_board_on", "gsa1_board_off" }
    end
    return out
end
SF.BoardClasses = board_classes

-- every entity a SET holds: the objects and the board boxes (each with a row of O.ROWS)
function SF.Entities()
    local _, byClass = SF.Types()
    local out, seen = {}, {}
    local O = GSA1.Objects
    for ent in pairs(O and O.all or {}) do
        if valid(ent) and byClass[ent:GetClass()] and not seen[ent] then
            seen[ent] = true
            out[#out + 1] = ent
        end
    end
    for _, cls in ipairs(board_classes()) do
        for _, ent in ipairs(ents.FindByClass(cls) or {}) do
            if valid(ent) and byClass[ent:GetClass()] and not seen[ent] then
                seen[ent] = true
                out[#out + 1] = ent
            end
        end
    end
    return out
end

-- an entity's NetworkVar (nil: it has none); v = a name or { var, comp } (comp: a Vector's x / y / z, the Rocket's Target)
local function get(ent, v)
    local var, comp = v, nil
    if type(v) == "table" then var, comp = v.var, v.comp end
    local f = var and ent["Get" .. var]
    if not f then return nil end
    local x = f(ent)
    if comp then return x ~= nil and x[comp] or nil end
    return x
end
local function set(ent, v, value)
    local var, comp = v, nil
    if type(v) == "table" then var, comp = v.var, v.comp end
    local f = var and ent["Set" .. var]
    if not f then return end
    if comp then
        local g = ent["Get" .. var]
        local cur = g and g(ent)
        local vec = cur and Vector(cur.x, cur.y, cur.z) or Vector(0, 0, 0)
        vec[comp] = value
        f(ent, vec)
    else
        f(ent, value)
    end
end
SF.GetVar, SF.SetVar = get, set
local function finite(v) return type(v) == "number" and v == v and v > -1e300 and v < 1e300 end

-- the row of an entity: the type and class whose NetworkVars (nv) it has (a Rocket armed or not); nil when none
local function same(a, b)
    if type(a) == "boolean" or type(b) == "boolean" then return (a == true or a == 1) == (b == true or b == 1) end
    return tonumber(a) == tonumber(b)
end
function SF.RowOf(ent)
    local _, byClass = SF.Types()
    local list = byClass[ent:GetClass()]
    if not list then return nil end
    for _, tc in ipairs(list) do
        local ok = true
        for var, v in pairs(tc[2].nv) do
            if not same(get(ent, var), v) then ok = false break end
        end
        if ok then return tc[1], tc[2] end
    end
    return nil
end

-- the record of an entity (nil, why: not one, or a value its row does not allow)
function SF.RecordOf(ent)
    local T, C = SF.RowOf(ent)
    if not T then return nil, "not a SET object" end
    local pos, ang = ent:GetPos(), ent:GetAngles()
    local r = { id = T.id, rp = ang.p, ry = ang.y, rr = ang.r, px = pos.x, py = pos.y, pz = pos.z, keys = {} }
    for _, k in ipairs({ "rp", "ry", "rr", "px", "py", "pz" }) do
        if not finite(r[k]) then return nil, "not a finite number" end
    end
    if math.abs(r.px) > SF.MAX_POS or math.abs(r.py) > SF.MAX_POS or math.abs(r.pz) > SF.MAX_POS then
        return nil, "a place outside any map"
    end
    for _, k in ipairs({ "rp", "ry", "rr" }) do
        if math.abs(r[k]) > SF.MAX_ANGLE then r[k] = math.NormalizeAngle(r[k]) end
    end
    for i, c in ipairs(SF.COLS) do
        local f = C.cols[i]
        if f then
            local v = C.when[c]
            if v == nil then v = tonumber(get(ent, C.vars[c])) end
            if v == nil then v = f.default end
            if f.int then v = math.floor(v + 0.5) end
            if not finite(v) then return nil, "not a finite number" end
            if SF.InField(v, f) == nil then return nil, string.format("%s %s is out of range", c, tostring(v)) end
            r[c] = v
        else
            r[c] = 0
        end
    end
    for i, w in ipairs(SF.WORDS) do
        local f = C.words[i]
        if f and C.vars[w] then
            local v = math.floor((tonumber(get(ent, C.vars[w])) or 0) + 0.5)
            if SF.InField(v, f) == nil then return nil, string.format("%s %d is out of range", w, v) end
            r[w] = v
        end
    end
    if T.kinds and C.vars.kinds then
        local v = math.floor(tonumber(get(ent, C.vars.kinds)) or 0)
        if v < 0 or v > 511 then return nil, "kinds out of range" end
        r.kinds = v
    end
    if T.respawn and C.vars.respawn then
        local v = tonumber(get(ent, C.vars.respawn)) or 0
        if not finite(v) or v < 0 or v > 3600 then return nil, "respawn out of range" end
        r.respawn = v
    end
    for k, f in pairs(T.keys) do
        if f.var then
            local v = get(ent, f.var)
            if f.bool or type(v) == "boolean" then v = (v == true or v == 1) and 1 or 0 end
            v = tonumber(v) or f.default
            if f.int or f.bool then v = math.floor(v + 0.5) end
            if SF.InField(v, f) == nil then return nil, string.format("%s %s is out of range", k, tostring(v)) end
            r.keys[k] = v
        end
    end
    return r
end

-- the records of the map now, and how many were left out (with the first reason)
function SF.CurrentRecords()
    local recs, left, why = {}, 0, nil
    for _, ent in ipairs(SF.Entities()) do
        local r, w = SF.RecordOf(ent)
        if r then
            recs[#recs + 1] = r
        else
            left = left + 1
            why = why or w
        end
    end
    return recs, left, why
end

-- the records' text alone (no header): what "changed since saved" compares
function SF.RecordsText(recs)
    return SF.Serialize({ head = {}, records = recs })
end

-- changed since saved (7.2): the map's records against those of the last save or load. For the status it is cached
-- SF.CHANGED_CACHE seconds; fresh = true works it out now (a load: an object moved a moment ago is unsaved work, and a
-- load by hand asks before it removes it, question 23)
function SF.Changed(fresh)
    local t = now()
    if not fresh and S.changedAt and t - S.changedAt < SF.CHANGED_CACHE then return S.changedVal, S.count end
    local recs = SF.CurrentRecords()
    S.count = #recs
    if S.lastText == nil then
        S.changedVal = #recs > 0          -- nothing saved or loaded (or No SET): objects on the map are unsaved work
    else
        S.changedVal = SF.RecordsText(recs) ~= S.lastText
    end
    S.changedAt = t
    return S.changedVal, S.count
end
local function clean_now()
    S.lastText = SF.RecordsText((SF.CurrentRecords()))
    S.changedAt = nil
end
SF.MarkClean = clean_now

-- files ------------------------------------------------------------------------------------------------------------------
-- where a SET's file is: (path, where, source) of your own copy, else the Workshop's; nil when neither is there
function SF.Locate(folder, name, letter)
    local own, static = SF.MapDir(folder)
    local fname = SF.FileName(name, letter)
    if not (own and fname) then return nil end
    if file.Exists(own .. "/" .. fname, "DATA") then
        local workshop = file.Exists(static .. "/" .. fname, "GAME") and not file.Exists("data/" .. own .. "/" .. fname, "GAME")
        return own .. "/" .. fname, "DATA", workshop and "workshop" or "own"
    end
    if file.Exists(static .. "/" .. fname, "GAME") then return static .. "/" .. fname, "GAME", "workshop" end
    return nil
end

-- the first 4 KB of a file (the list's header; cached by size and time)
local function peek(path, where)
    local size = file.Size(path, where) or -1
    local time = file.Time and file.Time(path, where) or 0
    local key = where .. ":" .. path
    local c = S.peek[key]
    if c and c.size == size and c.time == time then return c.head end
    local text
    if size >= 0 and size <= SF.MAX_BYTES then
        local f = file.Open and file.Open(path, "rb", where)
        if f then
            text = f:Read(math.min(size, 4096))
            f:Close()
        else
            text = file.Read(path, where)
        end
    end
    local head = SF.PeekHead(text)
    S.peek[key] = { size = size, time = time, head = head or false }
    return head or false
end

-- the SET files of one map folder: { [name] = { [letter] = { source, map, objects, title } } }, and how many files that are
-- not SET files were seen
function SF.ListFolder(folder, withWorkshop)
    local own, static = SF.MapDir(folder)
    local out, odd, nfiles = {}, 0, 0
    if not own then return out, 0 end
    local function add(fname, path, where, source)
        local name, letter = SF.SplitFile(fname)
        if not name then
            odd = odd + 1
            return
        end
        if nfiles >= SF.MAX_FILES then return end
        out[name] = out[name] or {}
        if out[name][letter] and out[name][letter].source == "own" then return end      -- your own copy wins
        nfiles = nfiles + (out[name][letter] and 0 or 1)
        local head = peek(path, where)
        out[name][letter] = { source = source, map = head and head.map or nil, objects = head and head.records or nil,
                              title = head and head.name or nil, broken = head == false or nil }
    end
    for _, fname in ipairs((file.Find(own .. "/*.txt", "DATA")) or {}) do
        local workshop = file.Exists(static .. "/" .. fname, "GAME") and
            not file.Exists("data/" .. own .. "/" .. fname, "GAME")
        add(string.lower(fname), own .. "/" .. fname, "DATA", workshop and "workshop" or "own")
    end
    if withWorkshop ~= false then
        for _, fname in ipairs((file.Find(static .. "/*.txt", "GAME")) or {}) do
            add(string.lower(fname), static .. "/" .. fname, "GAME", "workshop")
        end
        -- the known names (file.Find may not see into a mounted .gma: UNVERIFIED, set 6)
        for i = 0, 8 do
            local fname = "default." .. SF.LETTERS[i] .. ".txt"
            if not (out.default and out.default[SF.LETTERS[i]]) and file.Exists(static .. "/" .. fname, "GAME") then
                add(fname, static .. "/" .. fname, "GAME", "workshop")
            end
        end
    end
    return out, odd
end

-- the map folders that hold SETs (your own and the Workshop's), this map's first
function SF.Folders()
    local seen, list = {}, {}
    local here = map_now()
    local function add(d)
        d = string.lower(d)
        if SF.SafeMap(d) and not seen[d] then
            seen[d] = true
            list[#list + 1] = d
        end
    end
    add(here)
    local _, dirs = file.Find(SF.DIR .. "/*", "DATA")
    for _, d in ipairs(dirs or {}) do add(d) end
    local _, sdirs = file.Find(SF.STATIC_DIR .. "/*", "GAME")
    for _, d in ipairs(sdirs or {}) do add(d) end
    return list
end

-- the list as text lines: folder, name, letter, source, map line, objects, title (tabs; the client's own reader takes it)
function SF.ListText()
    local lines, odd = {}, 0
    for _, folder in ipairs(SF.Folders()) do
        if #lines >= SF.MAX_LIST then break end
        local sets, o = SF.ListFolder(folder, true)
        odd = odd + o
        local names = {}
        for name in pairs(sets) do names[#names + 1] = name end
        table.sort(names)
        for _, name in ipairs(names) do
            for _, l in ipairs(SF.SAVE_ORDER) do
                local e = sets[name][l]
                if e and #lines < SF.MAX_LIST then
                    lines[#lines + 1] = table.concat({ folder, name, l, e.source, e.map or "", tostring(e.objects or ""),
                        SF.CleanText(e.title or "", 64) }, "\t")
                end
            end
        end
    end
    return table.concat(lines, "\n"), #lines, odd
end

-- the messages ------------------------------------------------------------------------------------------------------------
-- a table of plain words as key \t value lines (the client reads it with string matching only; never a table decoder)
local function kv(t)
    local out, keys = {}, {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v = t[k]
        if v ~= nil and type(v) ~= "table" then
            if type(v) == "boolean" then v = v and "1" or "0" end
            out[#out + 1] = k .. "\t" .. SF.CleanText(tostring(v), 256)
        end
    end
    return table.concat(out, "\n")
end
SF.KV = kv

-- what the clients get: the loaded SET (or No SET), the last one, the count on the map, changed since saved, a load running
function SF.InfoFields(extra)
    local I = S.info
    local changed, count = false, 0
    if not S.job then changed, count = SF.Changed() end
    local t = { loaded = I.loaded == true, name = I.name, letter = I.letter, how = I.how, folder = I.folder, source = I.source,
                title = I.head and I.head.name, author = I.head and I.head.author, note = I.head and I.head.note,
                setmap = I.head and I.head.map, clear = I.head and I.head.clear, next_map = I.head and I.head.next_map,
                next_set = I.head and I.head.next_set, shards = I.head and I.head.shards, hunters = I.head and I.head.hunters,
                map = map_now(), objects = count, changed = changed, loading = S.job ~= nil, loadId = S.loadId,
                last_name = S.last and S.last.name, last_letter = S.last and S.last.letter,
                last_folder = S.last and S.last.folder, on = SF.cv.sv_on:GetBool(), max = SF.MaxObjects() }
    for k, v in pairs(extra or {}) do t[k] = v end
    return t
end

function SF.SendInfo(to, extra)
    net.Start(SF.NET.INFO)
    net.WriteString(kv(SF.InfoFields(extra)))
    if to then net.Send(to) else net.Broadcast() end
end

-- a result to one player: kind "ok" / "refused" / "ask" (ask: the request again, to send with the confirmation)
function SF.SendResult(ply, kind, text, req)
    if not valid(ply) then
        if text then print("[G-SA1] SET: " .. text) end
        return
    end
    local t = { kind = kind, text = text }
    if req then
        t.op, t.name, t.letter, t.flags, t.how, t.folder, t.ask = req.op, req.name, req.letter, req.flags, req.how, req.folder,
            req.ask
        t.line, t.why = req.line, req.why
    end
    net.Start(SF.NET.RES)
    net.WriteString(kv(t))
    net.Send(ply)
end

-- the list in parts of at most 32 KB (a net message holds 64 KB)
function SF.SendList(ply)
    local text, n = SF.ListText()
    S.listSeq = (S.listSeq or 0) + 1
    local parts, i = {}, 1
    while i <= #text do
        parts[#parts + 1] = string.sub(text, i, i + 32767)
        i = i + 32768
    end
    if #parts == 0 then parts[1] = "" end
    for k, p in ipairs(parts) do
        net.Start(SF.NET.LIST)
        net.WriteUInt(S.listSeq % 65536, 16)
        net.WriteUInt(k, 8)
        net.WriteBool(k == #parts)
        net.WriteString(p)
        net.Send(ply)
    end
    return n
end

-- Save --------------------------------------------------------------------------------------------------------------------
-- SF.Save(ply, name, letter [, author]) -> ok, sentence
function SF.Save(ply, name, letter, author)
    name = string.lower(tostring(name or ""))
    if not SF.UserName(name) then
        return false, "a SET name is 1 to 48 letters, digits, _ or - (no spaces, no dots, not beginning with _)"
    end
    if not SF.IsLetter(letter) then return false, "no such character letter" end
    local map = map_now()
    local own = SF.MapDir(map)
    if not own then
        return false, string.format("this map's name (%s) cannot hold a SET: only letters, digits, _, - and . are allowed",
            SF.CleanText(map, 64))
    end
    if S.job then return false, "a SET is still loading" end
    local recs, left, why = SF.CurrentRecords()
    if #recs == 0 then return false, "there are no G-SA1 objects on the map to save" end
    -- the loaded SET's header (its title and stage clear properties, 4.4) goes with it; saved under another name, the title
    -- is the new name
    local head = {}
    for k, v in pairs(S.info.head or {}) do head[k] = v end
    head.map = map
    if not (S.info.loaded and S.info.name == name) or not head.name or head.name == "" then head.name = name end
    author = SF.CleanText(author or "", SF.MAX_TEXT.author)
    if author ~= "" then head.author = author end
    local set = { head = head, records = recs, comments = { "saved by G-SA1 " .. tostring(GSA1.VERSION or "?"),
        "for " .. (letter == "s" and "Sonic, and for every character without a file of their own (S)" or
        SF.LETTER_TITLE[letter]) } }
    local text = SF.Serialize(set)
    local fname = SF.FileName(name, letter)
    local final = own .. "/" .. fname
    local tmp = own .. "/" .. name .. "." .. letter .. ".tmp.txt"
    mkdirs(own)
    file.Write(tmp, text)
    local back = file.Read(tmp, "DATA")
    -- a jump panel chain without its panel 0 is saved (a person may be mid-work), with a warning; its load is refused (10.4)
    local parsed, perr = SF.Parse(back or "", { panels = false })
    if back ~= text or not parsed or #parsed.records ~= #recs then
        if file.Exists(tmp, "DATA") then file.Delete(tmp) end
        return false, "the file could not be written (" .. tostring(perr or "it did not read back") .. "); the old one is kept"
    end
    -- the new file in place. A rename may not write over a file (Windows' does not; Garry's Mod's: UNVERIFIED), so the old
    -- one is first renamed aside to <name>.<letter>.old.txt (never deleted before the new one reads back); with no rename,
    -- a plain write over it. When neither puts the new text there, the old file comes back (renamed back, else written
    -- back) and the new text stays in the .tmp file (7.2: a failed write says so and leaves the old one). Every step is
    -- judged by what reads back.
    local old = file.Exists(final, "DATA") and file.Read(final, "DATA") or nil
    local aside = own .. "/" .. name .. "." .. letter .. ".old.txt"
    local moved = false
    if old ~= nil and file.Rename then
        if file.Exists(aside, "DATA") then file.Delete(aside) end
        file.Rename(final, aside)
        moved = not file.Exists(final, "DATA") and file.Read(aside, "DATA") == old
    end
    if file.Rename and not file.Exists(final, "DATA") then file.Rename(tmp, final) end
    if file.Read(final, "DATA") ~= text then file.Write(final, text) end
    if file.Read(final, "DATA") ~= text then
        if moved then
            if file.Exists(final, "DATA") then file.Delete(final) end
            file.Rename(aside, final)
        end
        if old ~= nil and file.Read(final, "DATA") ~= old then file.Write(final, old) end
        if file.Read(tmp, "DATA") ~= text then file.Write(tmp, text) end
        local msg = "the file could not be written"
        if old ~= nil then
            if file.Read(final, "DATA") == old then
                msg = msg .. "; the old one is kept"
            elseif file.Read(aside, "DATA") == old then
                msg = msg .. string.format("; the old one is in %s.%s.old.txt", name, letter)
            else
                msg = msg .. "; the old one could not be put back"
            end
        end
        if file.Read(tmp, "DATA") == text then
            msg = msg .. string.format(" (the new one is in %s.%s.tmp.txt)", name, letter)
        end
        return false, msg
    end
    if moved and file.Exists(aside, "DATA") then file.Delete(aside) end
    if file.Exists(tmp, "DATA") then file.Delete(tmp) end
    S.info = { loaded = true, name = name, letter = letter, how = "saved", folder = map, source = "own", head = head }
    S.last = { name = name, letter = letter, folder = map }
    S.lastText = SF.RecordsText(recs)
    S.changedAt = nil
    local msg = string.format("Saved %s.%s.txt: %d objects", name, letter, #recs)
    if left > 0 then msg = msg .. string.format(" (%d left out: %s)", left, tostring(why)) end
    for _, w in ipairs(parsed.warnings or {}) do msg = msg .. "; " .. w end
    local pwhy = SF.PanelRule(parsed.panels or {})
    if pwhy then msg = msg .. "; it will not load until it has one: " .. pwhy end
    return true, msg
end

-- Load --------------------------------------------------------------------------------------------------------------------
-- remove the objects and boxes a Replace removes
local function remove_all()
    local n = 0
    for _, ent in ipairs(SF.Entities()) do
        ent:Remove()
        n = n + 1
    end
    return n
end

-- the value a NetworkVar's setter gets for a field of a record: a Bool true or false (the file's 1 / 0), a whole number
-- for an Int, else the number. Never a number for a Bool: Garry's Mod's setter passes its value on unchanged to SetDTBool
-- (READ Garry's Mod's own extensions/entity.lua, NetworkVar's "Set" .. name), and in Lua the number 0 is true
local function nv_value(f, v)
    if type(v) == "boolean" then
        if f.bool then return v end
        v = v and 1 or 0
    end
    v = tonumber(v) or 0
    if f.bool then return v ~= 0 end
    if f.int then return math.floor(v) end
    return v
end
SF.NVValue = nv_value

-- the board boxes' classes get their defaults first (gsa1_trigger.lua's B.Defaults), so a key a file leaves out is the
-- class's default; then every column and key of the record
function SF.MakeEntity(r, owner)
    local types = SF.Types()
    local T = types[r.id]
    local C = T and SF.ClassOf(T, r)
    if not (T and C) then return nil, "this build has no such object" end
    if not C.available then return nil, "this build of G-SA1 cannot run " .. T.name end
    -- a class this addon does not have (a newer file, or a part left out of this build): skipped and counted
    if scripted_ents and scripted_ents.GetStored and not scripted_ents.GetStored(C.class) then
        return nil, "this G-SA1 has no " .. tostring(C.title or C.class)
    end
    local ent = ents.Create(C.class)
    if not valid(ent) then return nil, "Garry's Mod could not make a " .. C.class, true end
    ent:SetPos(Vector(r.px, r.py, r.pz))
    ent:SetAngles(Angle(r.rp, r.ry, r.rr))
    local B, O = GSA1.Board, GSA1.Objects
    local box = B and B.BY_CLASS and B.BY_CLASS[C.class] ~= nil
    if box and B.Defaults then B.Defaults(ent) end
    if not box and O and O.RowDefaults then O.RowDefaults(ent, C.row) end
    if box and ent.SetPlacer and valid(owner) then ent:SetPlacer(owner) end       -- ("Reset this box", as B.ServerSpawn)
    for var, v in pairs(C.nv) do set(ent, var, v) end
    for i, c in ipairs(SF.COLS) do
        local f = C.cols[i]
        if f and C.vars[c] then set(ent, C.vars[c], nv_value(f, r[c])) end
    end
    for i, w in ipairs(SF.WORDS) do
        if C.words[i] and C.vars[w] then set(ent, C.vars[w], math.floor(r[w] or 0)) end
    end
    if T.kinds and C.vars.kinds then set(ent, C.vars.kinds, math.floor(r.kinds or 0)) end
    if T.respawn and C.vars.respawn then set(ent, C.vars.respawn, r.respawn or 0) end
    for k, v in pairs(r.keys or {}) do
        local f = T.keys[k]
        if f and f.var then set(ent, f.var, nv_value(f, v)) end          -- (enabled=0: false, not the number 0)
    end
    ent.GSA1FromSet = true
    ent:Spawn()
    if ent.Activate then ent:Activate() end
    if valid(owner) and owner.AddCleanup then owner:AddCleanup(box and "gsa1_triggers" or "gsa1_objects", ent) end
    return ent
end

-- the room for entities (7.3 step 2; ents.GetEdictCount guarded: UNVERIFIED in this Garry's Mod)
local function edict_room(need)
    if not (ents.GetEdictCount and need > 0) then return true end
    local ok, used = pcall(ents.GetEdictCount)
    if not ok or type(used) ~= "number" then return true end
    return SF.EDICT_MAX - used - SF.EDICT_MARGIN >= need
end

local function fire(ev, info)
    if hook and hook.Run then hook.Run(ev, info) end
end

-- SF.Load(ply, req) -> ok, sentence [, "ask"]. req = { name, letter, folder, flags, how }: the checks, then a job made by
-- the Think below
function SF.Load(ply, req)
    if S.job then return false, "a SET is still loading" end
    local name, letter = string.lower(tostring(req.name or "")), req.letter
    local folder = string.lower(tostring(req.folder or map_now()))
    local fname = SF.FileName(name, letter)
    if not fname or not SF.SafeMap(folder) then return false, "no such SET" end
    local path, where, source = SF.Locate(folder, name, letter)
    if not path then return false, string.format("%s is not there", fname) end
    local size = file.Size(path, where) or -1
    if size > SF.MAX_BYTES then
        local why = string.format("the file is %d bytes (at most %d)", size, SF.MAX_BYTES)
        return false, string.format("%s is refused unread, nothing changed: %s", fname, why), nil, nil, why
    end
    local text = file.Read(path, where)
    if not text then return false, fname .. " could not be read" end
    local set, why, line = SF.Parse(text, { max = SF.MaxObjects() })
    local label = fname
    if not set then
        S.refusal = { file = label, line = line, why = why }
        return false, string.format("%s is refused, nothing changed: %s", label, why), nil, line, why
    end
    local flags = tonumber(req.flags) or 0
    local function has(f) return bit.band(flags, f) ~= 0 end
    local add = has(SF.FLAG.ADD)
    -- the map line (5): by hand the page asks; Character Select and a next stage only take the map's own
    if set.head.map ~= map_now() and not has(SF.FLAG.CONFIRM_MAP) then
        if req.how == "hand" then
            return false, string.format("This SET was made for %s. Its objects may float or sit inside walls here. Load "
                .. "anyway?", set.head.map), "map"
        end
        return false, string.format("%s was made for %s, not this map", label, set.head.map)
    end
    local present = #SF.Entities()
    local changed = present > 0 and SF.Changed(true)          -- fresh: never the status's cache (an edit a moment ago)
    if not add and changed and not has(SF.FLAG.CONFIRM_UNSAVED) and req.how == "hand" then
        local ul = S.info.letter or "s"
        return false, string.format("The objects on the map are not saved. They will be kept as %s.%s.txt first, then "
            .. "removed. Load %s?", SF.UNSAVED, ul, label), "unsaved"
    end
    if not edict_room(#set.records - (add and 0 or present)) then
        return false, string.format("%s needs more entities than this map has room for", label)
    end
    -- Replace: the objects on the map to _unsaved.<letter>.txt first when they changed since saved (7.3 step 3)
    local unsaved
    if not add and changed then
        local recs = SF.CurrentRecords()
        local own = SF.MapDir(map_now())
        if own and #recs > 0 then
            local ul = S.info.letter or "s"
            local head = { name = "unsaved objects", map = map_now() }
            mkdirs(own)
            file.Write(own .. "/" .. SF.UNSAVED .. "." .. ul .. ".txt", SF.Serialize({ head = head, records = recs,
                comments = { "the objects that were on the map before a load (G-SA1 keeps them here)" } }))
            unsaved = SF.UNSAVED .. "." .. ul .. ".txt"
        end
    end
    S.loadId = S.loadId + 1
    local job = { ply = ply, set = set, name = name, letter = letter, folder = folder, source = source, how = req.how or "hand",
                  add = add, i = 1, made = {}, refused = set.skippedTypes, first = nil, byClass = {}, t0 = SysTime(),
                  unsaved = unsaved, id = S.loadId }
    if set.skippedTypes > 0 then
        job.first = { line = set.firstSkip, why = "an object a newer G-SA1 knows" }
    end
    S.job = job
    -- GSA1SetLoading before the first removal (7.3 step 7, RS.7)
    local info = SF.InfoFields({ loading = true, name = name, letter = letter, how = job.how, loaded = true })
    SF.SendInfo(nil, { loading = true, loadingName = name, loadingLetter = letter })
    fire("GSA1SetLoading", info)
    if not add then remove_all() end
    return true, string.format("loading %s", label)
end

-- the job's end: the SET is the loaded one, its counts by class go out (each client fires GSA1SetLoaded when it has them)
local function finish(job)
    S.job = nil
    local head = job.set.head
    S.info = { loaded = true, name = job.name, letter = job.letter, how = job.how, folder = job.folder, source = job.source,
               head = head }
    S.last = { name = job.name, letter = job.letter, folder = job.folder }
    -- one undo block for "Add to what is here" (7.3 step 3)
    if job.add and undo and undo.Create and valid(job.ply) and #job.made > 0 then
        undo.Create("gsa1_setfile")
        for _, e in ipairs(job.made) do if valid(e) then undo.AddEntity(e) end end
        undo.SetPlayer(job.ply)
        if undo.SetCustomUndoText then undo.SetCustomUndoText("Undone G-SA1 SET " .. job.name) end
        undo.Finish()
    end
    if job.add then
        S.lastText = nil       -- added to unsaved objects: the map is not the file
        S.changedAt = nil
    else
        clean_now()
    end
    local counts, parts = {}, {}
    for cls, n in pairs(job.byClass) do counts[#counts + 1] = cls .. "=" .. n end
    table.sort(counts)
    for _, ent in ipairs(SF.Entities()) do parts[ent:GetClass()] = (parts[ent:GetClass()] or 0) + 1 end
    local totals = {}
    for cls, n in pairs(parts) do totals[#totals + 1] = cls .. "=" .. n end
    table.sort(totals)
    local extra = { done = job.id, made = #job.made, refused = job.refused, firstLine = job.first and job.first.line,
                    firstWhy = job.first and job.first.why, counts = table.concat(totals, " "),
                    madeByClass = table.concat(counts, " "), add = job.add, unsaved = job.unsaved,
                    warnings = table.concat(job.set.warnings or {}, "; "), ms = math.floor((SysTime() - job.t0) * 1000) }
    SF.SendInfo(nil, extra)
    local info = SF.InfoFields(extra)
    fire("GSA1SetLoaded", info)
    return info
end
SF.Finish = finish

-- every tick: at most 64 entities of the running load
function SF.Step()
    local job = S.job
    if not job then return end
    local recs = job.set.records
    local n = 0
    while job.i <= #recs and n < SF.PER_TICK do
        local r = recs[job.i]
        job.i = job.i + 1
        n = n + 1
        local ent, why, full = SF.MakeEntity(r, job.ply)
        if ent then
            job.made[#job.made + 1] = ent
            job.byClass[ent:GetClass()] = (job.byClass[ent:GetClass()] or 0) + 1
        else
            job.refused = job.refused + 1
            if not job.first or (r.line or 0) < (job.first.line or math.huge) then
                job.first = { line = r.line, why = why }
            end
            if full then
                -- ents.Create gave nothing (the entity limit): the load ends where it is (7.3 step 4)
                job.refused = job.refused + (#recs - job.i + 1)
                job.i = #recs + 1
            end
        end
    end
    if job.i > #recs then return finish(job) end
end

hook.Add("Think", "gsa1_setfile", function()
    if S.job then SF.Step() end
end)

-- No SET (7.5): nothing loaded, nothing removed, the last SET kept for Load again
function SF.None()
    if S.job then return false, "a SET is still loading" end
    S.info = { loaded = false }
    S.lastText = nil
    S.changedAt = nil
    return true, "No SET (the objects stay)"
end

-- every object fresh: taken rings and broken boxes back, the boxes' uses and boards back (a SET chosen again, 8.3)
function SF.Reset()
    if S.job then return false, "a SET is still loading" end
    local O, B = GSA1.Objects, GSA1.Board
    local n = 0
    for _, ent in ipairs(SF.Entities()) do
        if O and O.IsObject and O.IsObject(ent) and O.Respawn then
            O.Respawn(ent, "SET reset")
            n = n + 1
        elseif B and B.ResetBox and B.IsBox and B.IsBox(ent) then
            B.ResetBox(ent, nil)
            n = n + 1
        end
    end
    S.loadId = S.loadId + 1
    local extra = { done = S.loadId, reset = true, made = 0, refused = 0, counts = "" }
    SF.SendInfo(nil, extra)
    fire("GSA1SetLoaded", SF.InfoFields(extra))
    return true, string.format("%d objects fresh", n)
end

-- Delete: your own file only (a Workshop copy stays, and is then shown as "(Workshop)")
function SF.Delete(folder, name, letter)
    local own = SF.MapDir(folder)
    local fname = SF.FileName(name, letter)
    if not (own and fname) then return false, "no such SET" end
    local path = own .. "/" .. fname
    local _, _, source = SF.Locate(folder, name, letter)
    if not file.Exists(path, "DATA") or source == "workshop" then
        return false, fname .. " is not your own file (a Workshop level's file cannot be deleted)"
    end
    file.Delete(path)
    if S.last and S.last.name == name and S.last.letter == letter and S.last.folder == folder then
        if not SF.Locate(folder, name, letter) then S.last = nil end
    end
    if file.Exists(path, "DATA") then return true, fname .. " deleted; a Workshop level's copy is still there" end
    return true, fname .. " deleted"
end

-- a cleanup of the map: "loaded" goes, the name stays for Load again (2.1)
hook.Add("PostCleanupMap", "gsa1_setfile", function()
    S.job = nil
    if S.info.loaded then S.last = { name = S.info.name, letter = S.info.letter, folder = S.info.folder } end
    S.info = { loaded = false }
    S.lastText = nil
    S.changedAt = nil
    SF.SendInfo(nil)
end)

-- the requests ------------------------------------------------------------------------------------------------------------
function SF.MayUse(ply)
    local O = GSA1.Objects
    if O and O.MayReset then return O.MayReset(ply) end
    if not valid(ply) then return true end
    if game.SinglePlayer() then return true end
    return ply.IsAdmin ~= nil and ply:IsAdmin() == true
end

local function rate_ok(ply)
    if not valid(ply) then return true end
    local t = now()
    local b = ply.GSA1SetRate or { tokens = SF.BURST, t = t }
    ply.GSA1SetRate = b
    b.tokens = math.min(SF.BURST, b.tokens + (t - b.t) * SF.RATE)
    b.t = t
    if b.tokens < 1 then return false end
    b.tokens = b.tokens - 1
    return true
end

-- one request (also the server console's and other server code's: ply nil)
function SF.Request(ply, req)
    local O = SF.OP
    local op = req.op
    if not rate_ok(ply) then
        -- a status poll past the limit is dropped without a word (the page asks again in 3 s); every other op is told
        if op == O.STATUS then return false end
        SF.SendResult(ply, "refused", "too many SET requests at once")
        return false
    end
    if op == O.STATUS then
        -- the info message every client gets on join and on each change (9): to every player, also with gsa1_sv_setfile 0
        -- (the page's status line says "SET files are off on this server" from it), inside the rate limit above
        SF.SendInfo(ply)
        return true
    end
    if not SF.cv.sv_on:GetBool() then
        SF.SendResult(ply, "refused", "SET files are off on this server (gsa1_sv_setfile 0)")
        return false
    end
    if not SF.MayUse(ply) then
        SF.SendResult(ply, "refused", "only an admin or the server's host may save or load a SET")
        return false
    end
    local ok, text, ask, line, why
    if op == O.LIST then
        SF.SendList(ply)
        return true
    elseif op == O.SAVE then
        ok, text = SF.Save(ply, req.name, req.letter, req.author)
    elseif op == O.LOAD then
        ok, text, ask, line, why = SF.Load(ply, req)
    elseif op == O.AGAIN then
        if not S.last then
            ok, text = false, "no SET was loaded on this map yet"
        else
            local r = { name = S.last.name, letter = S.last.letter, folder = S.last.folder, flags = req.flags, how = req.how or "hand" }
            ok, text, ask, line, why = SF.Load(ply, r)
            req.name, req.letter, req.folder = r.name, r.letter, r.folder
            if ask then req.op = O.LOAD end
        end
    elseif op == O.DELETE then
        ok, text = SF.Delete(req.folder or map_now(), req.name, req.letter)
    elseif op == O.NONE then
        ok, text = SF.None()
    elseif op == O.RESET then
        ok, text = SF.Reset()
    else
        ok, text = false, "not a SET request"
    end
    if ask then
        req.ask = ask
        SF.SendResult(ply, "ask", text, req)
    else
        -- ok or refused, always with its op (the client tells a load's answer from the others' by it, and logs No SET by it)
        SF.SendResult(ply, ok and "ok" or "refused", text, { op = op, name = req.name, letter = req.letter, line = line,
            why = why or text })
    end
    if op ~= O.LOAD and op ~= O.AGAIN or not ok then
        if op == O.SAVE or op == O.DELETE then SF.SendList(ply) end
        SF.SendInfo(nil)
    end
    return ok, text
end

net.Receive(SF.NET.CMD, function(len, ply)
    if not valid(ply) then return end
    local op = net.ReadUInt(4)
    local name = string.lower(string.sub(net.ReadString() or "", 1, SF.NAME_MAX))
    local li = net.ReadUInt(4)
    local flags = net.ReadUInt(4)
    local how = SF.HOW[net.ReadUInt(3)] or "hand"
    local folder = string.lower(string.sub(net.ReadString() or "", 1, SF.MAP_MAX))
    if folder == "" then folder = map_now() end
    local author = SF.CleanText(net.ReadString() or "", SF.MAX_TEXT.author)
    SF.Request(ply, { op = op, name = name, letter = SF.LetterAt(li), flags = flags, how = how, folder = folder,
                      author = author })
end)

-- a player who joins gets the loaded SET's copy (9)
hook.Add("PlayerInitialSpawn", "gsa1_setfile", function(ply)
    if timer and timer.Simple then
        timer.Simple(2, function() if valid(ply) then SF.SendInfo(ply) end end)
    end
end)
