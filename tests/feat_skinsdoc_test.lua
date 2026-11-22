-- feat_skinsdoc_test.lua - GK-DOC (1.0.0-beta1b, lane r1b-gsa1b; sadc docs/research/gsa1_100_skins.md 3.9.1, 6; plan100s2/keys 9): the guide docs/custom_skins.md ("Making a custom skin") against
-- the reader's own key table (feat/sh_skinsini.lua I.KEYS) and the console's gsa1_skins_help, so the guide can never drift from what G-SA1 reads. Through the addon's own autorun on tests/lua_mock.lua,
-- in Garry's Mod's own LuaJIT. Pure: no picture, no module call that matters, no file of any mod (the guide names none: checked by shape here, by name by the round's verifier and final check).
--   lua_host tests/feat_skinsdoc_test.lua <tests dir> <addon/lua dir>
local tests, root = arg[1] or "tests", arg[2] or "addon/lua"
local M = host_load(host_read(tests .. "/lua_mock.lua"), "lua_mock.lua")()
M.root = root
local check, info = M.check, M.info
print("G-SA1 feat_skinsdoc_test (Garry's Mod's LuaJIT " .. tostring(jit and jit.version) .. ")")
local function done()
    print(string.format("\n%d checks, %d failed", M.checks, M.fails))
    return M.fails == 0
end
M.module({ speed = 300, features = { super = 5, frontend = 1 } })
GSA1 = nil
M.included = {}
do
    local ok, err = pcall(M.load, "autorun/gsa1_autorun.lua")
    local errs = GSA1 and GSA1.FeatureFileErrors or {}
    check(ok and #errs == 0, "the addon's client files load (%s)", tostring(err or errs[1] or "no error"))
end
local I = GSA1 and GSA1.SkinsIni
check(I ~= nil and type(I.KEYS) == "table" and #I.KEYS > 0, "feat/sh_skinsini.lua's key table I.KEYS is there (%d keys)", I and I.KEYS and #I.KEYS or 0)
if not (I and I.KEYS) then return done() end

-- the guide (docs/ beside tests/)
local base = string.gsub(tests, "[/\\]+$", "")
local doc = host_read(base .. "/../docs/custom_skins.md")
check(type(doc) == "string" and #doc > 1000, "docs/custom_skins.md is there (%d bytes)", type(doc) == "string" and #doc or 0)
if type(doc) ~= "string" then return done() end
doc = string.gsub(doc, "\r\n", "\n")
local lines = {}
for l in string.gmatch(doc .. "\n", "([^\n]*)\n") do lines[#lines + 1] = l end
local function trim(s) return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", "")) end
local function cells(l)
    local out = {}
    local body = string.match(l, "^|(.*)|%s*$")
    if not body then return nil end
    for c in string.gmatch(body .. "|", "([^|]*)|") do out[#out + 1] = trim(c) end
    return out
end

-- THE KEY TABLE: under "## skin.ini", the table whose head is | Key | What it does | Values | Default | Example |
local rows, head_at, section = {}, nil, nil
for i, l in ipairs(lines) do
    if string.match(l, "^## ") then section = trim(string.sub(l, 4)) end
    if section == "skin.ini" and not head_at then
        local c = cells(l)
        if c and c[1] == "Key" and c[2] == "What it does" and c[3] == "Values" and c[4] == "Default" and c[5] == "Example" then head_at = i end
    elseif head_at and not rows.done then
        local c = cells(l)
        if not c then
            rows.done = true
        elseif not string.match(c[1] or "", "^%-+$") then
            rows[#rows + 1] = c
        end
    end
end
check(head_at ~= nil, "GK-DOC the guide's skin.ini section has the key table (Key, What it does, Values, Default, Example), line %s", tostring(head_at))
check(#rows == #I.KEYS, "GK-DOC the table has one row for each key of I.KEYS (%d rows, %d keys): no key it lacks, none the reader lacks", #rows, #I.KEYS)
local in_doc = {}
for i, c in ipairs(rows) do
    local row = I.KEYS[i]
    in_doc[c[1]] = true
    if row then
        check(c[1] == row.key and #c == 5, "GK-DOC row %d is %s, in the reader's order (%s)", i, row.key, tostring(c[1]))
        check(c[2] == row.help, "GK-DOC %s: what it does, word for word as I.KEYS' help (the in-game help and the guide are one text)", row.key)
        check(c[3] == row.values, "GK-DOC %s: its values as I.KEYS says (%s)", row.key, tostring(c[3]))
        check(c[4] == row.doc_default, "GK-DOC %s: its default as I.KEYS says (%s; the reader: %s)", row.key, tostring(c[4]), tostring(row.doc_default))
        -- the example is a line the reader takes, for its own key, with no note
        local p = I.Parse((c[5] or "") .. "\n")
        local k, v = string.match(c[5] or "", "^([%w_]+)=(.*)$")
        check(k == row.key and p and p.given[row.key] == true and #p.notes == 0, "GK-DOC %s: the example \"%s\" is read as written (no note)", row.key, tostring(c[5]))
        if row.kind == "bool" and p then check(p.keys[row.key] == I.Bool(v), "GK-DOC %s: the example's value is a true / false", row.key) end
    end
end
for _, row in ipairs(I.KEYS) do
    check(in_doc[row.key] == true, "GK-DOC I.KEYS' %s is in the guide's table", row.key)
end
-- the minimal skin.ini of the guide reads with no note
do
    local block = string.match(doc, "A minimal skin%.ini:\n\n(.-)\n\n")
    local text = block and string.gsub(block, "\n    ", "\n") or nil
    if text then text = string.gsub(text, "^    ", "") end
    local p = text and I.Parse(text .. "\n")
    check(p and #p.notes == 0 and p.given.skin_for and p.given.char_name and p.given.char_color and p.comments >= 1,
        "GK-DOC the guide's minimal skin.ini is read with no note: skin_for, char_name, char_color and its ## line (%s)", tostring(p and #p.notes))
end

-- gsa1_skins_help lists every key with its default (the console's copy of the same table)
do
    -- (every way a console line can go: GSA1.Msg, print, Msg, MsgN, MsgC; a Color's table is not text)
    local said = {}
    local msg0, print0, Msg0, MsgN0, MsgC0 = GSA1.Msg, print, Msg, MsgN, MsgC
    local function grab(...)
        local t = {}
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            if type(v) ~= "table" then t[#t + 1] = tostring(v) end
        end
        said[#said + 1] = table.concat(t, "")
    end
    GSA1.Msg = function(fmt, ...) local ok, s = pcall(string.format, fmt, ...) said[#said + 1] = ok and s or tostring(fmt) end
    print, Msg, MsgN, MsgC = grab, grab, grab, grab
    local cmd = M.cmds and M.cmds.gsa1_skins_help
    if cmd then pcall(cmd, nil, "gsa1_skins_help", {}, "") end
    GSA1.Msg, print, Msg, MsgN, MsgC = msg0, print0, Msg0, MsgN0, MsgC0
    local text = table.concat(said, "\n")
    local missing = {}
    for _, row in ipairs(I.KEYS) do
        if not string.find(text, row.key .. ":", 1, true) or not string.find(text, "Default: " .. row.doc_default, 1, true) then missing[#missing + 1] = row.key end
    end
    check(cmd ~= nil and #said >= #I.KEYS and #missing == 0, "GK-DOC gsa1_skins_help prints every key with its default (%d lines; missing: %s)", #said, #missing > 0 and table.concat(missing, ", ") or "none")
end

-- WHAT THE GUIDE MUST SAY (beta 1b's scope, answer 36, the Mods page) and must not (a mod's file by name, a program by name)
do
    local function has(s) return string.find(doc, s, 1, true) ~= nil end
    check(has("Super Sonic and upgrades on custom skins: beta 1c"), "GK-DOC the guide says Super Sonic and upgrades on custom skins come in beta 1c")
    check(has("Options > G-SA1 > **Mods**") and has("## The Mods page"), "GK-DOC the guide has the Mods page (Q menu > Options > G-SA1 > Mods)")
    check(has("## The name and nameplate pictures") and has("G-SA1 never writes your `skin.ini`") and has("| false | missing,"), "GK-DOC the guide has answer 36's table: skin.ini never written, false and missing gives the made one")
    check(has("magenta and black") and has("checkerboard"), "GK-DOC the guide says a missing picture is a magenta and black checkerboard")
    check(has("never loads, runs or reads that program") and has("## A Sonic Adventure DX Mod Loader mod as a skin"), "GK-DOC the guide says what a mod's program (DLL) means: never run")
    check(has("trail_color` gives the trails the colour's hue only"), "GK-DOC [RS2.21] the guide says trail_color gives the hue only")
    -- by shape: no program, model, pack or split name of any mod (its name would have to be written out); the generic forms only
    local bad = {}
    for w in string.gmatch(doc, "[%w_%-%.]+%.[Dd][Ll][Ll]") do bad[#bad + 1] = w end
    for w in string.gmatch(doc, "[%w_%-]+%.nja") do bad[#bad + 1] = w end
    for w in string.gmatch(doc, "[%w_%-]+%.[Pp][Vv][Mm][Xx]") do bad[#bad + 1] = w end
    for w in string.gmatch(doc, "[%w_%-]+%.sa1mdl") do bad[#bad + 1] = w end
    for w in string.gmatch(doc, "[%w_%-]+%.[Ee][Xx][Ee]") do bad[#bad + 1] = w end
    check(#bad == 0, "GK-DOC the guide names no program, model, pack or split file of any mod, only the forms (<ARCHIVE>.pvmx, .sa1mdl, a .dll): %s", #bad > 0 and table.concat(bad, ", ") or "none")
    local gen = 0
    for _ in string.gmatch(doc, "%f[%a][Hh][Ee]%f[%A]") do gen = gen + 1 end
    info("the guide speaks to the reader as \"you\" (%d words \"he\")", gen)
end
-- THE REPAIR (r1b-verify-gsa1b's LOWs): what the guide says of the followers, the log's kinds, the Mods page's own labels and the texts' bytes is what the code does
do
    local function has(s) return string.find(doc, s, 1, true) ~= nil end
    local function src(p) return host_read(root .. "/gsa1/" .. p) or "" end
    local fol, hud, tex, mod, file_ = src("feat/cl_follower.lua"), src("feat/cl_skinhud.lua"), src("cl_textures.lua"), src("cl_module.lua"), src("feat/cl_skinsfile.lua")
    check(not has("the G-SA1 spawn tab, or") and has("the G-SA1 spawn tab has no icon for a custom skin") and string.find(fol, "and not d.custom then", 1, true) ~= nil,
        "GK-DOC the guide says a custom skin is spawned from the Followers page or the console, not the spawn tab (cl_follower.lua leaves custom skins out of it)")
    check(not has("every line about custom skins has the word") and has("`skins` (the scan") and has("`skinhud` (the") and has("`texture` (the lines that start `skin textures:`")
        and has("`libsa1` (the lines that start `skin `)") and string.find(hud, "GSA1.Log(\"skinhud\"", 1, true) ~= nil and string.find(hud, "GSA1.Log(\"skins\"", 1, true) ~= nil
        and string.find(tex, "GSA1.Log(\"texture\", \"%s\", line)", 1, true) ~= nil and string.find(mod, "GSA1.Log(\"libsa1\"", 1, true) ~= nil,
        "GK-DOC the guide names the log's kinds of a custom skin's lines as the code writes them (skins, skinhud, texture, libsa1)")
    local labels = { "As its skin.ini says", "As for every custom skin", "Made by G-SA1", "Your own picture", "Name picture", "Nameplate picture", "Nameplate text" }
    local miss = {}
    for _, l in ipairs(labels) do
        if not (has("\"" .. l) and string.find(file_, "\"" .. l, 1, true)) then miss[#miss + 1] = l end
    end
    check(#miss == 0 and not has("each \"as every custom skin\""), "GK-DOC the guide's Mods page rows use the page's own labels and defaults (feat/cl_skinsfile.lua; missing: %s)", #miss > 0 and table.concat(miss, ", ") or "none")
    local name_row = nil
    for _, row in ipairs(I.KEYS) do if row.key == "char_name" then name_row = row end end
    local cut = I.CleanText and I.CleanText(string.rep("\195\169", 40), I.CAPS.text_bytes)
    check(has("counts bytes") and name_row and string.find(name_row.values, "64", 1, true) and I.CAPS.text_bytes == 64 and cut and #cut == 64 and string.len((string.gsub(cut, "[\128-\191]", ""))) == 32,
        "GK-DOC the guide says a text's 64 counts bytes: 40 letters of two bytes keep 32 (%s bytes)", tostring(cut and #cut))
end
check(#M.reported == 0, "no Lua error reported (%s)", tostring(M.reported[1]))
return done()
