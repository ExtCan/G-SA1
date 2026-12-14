-- G-SA1 photo mode's menu, the pure part (1.0.0-beta2, lane b2-menu; sadc docs/research/gsa1_100_photo.md 4.11-4.13, 4.15, 4.16 with RY.9, 9, 10 MN1-MN10; the owner's answer 6, rounds plan 14.1bl:
-- "When you press the Y button on controller (the equivalent on keyboard) you open a menu"; 14.1bm: "if you can think of any more ideas for options you can add them").
-- Both realms, no engine call but the ConVars (GSA1.ConVar: nil on the server), so tests/feat_photomenu_test.lua runs it as it is (MN1). feat/cl_photomenu.lua draws it and reads the input.
--   THE MODEL (PM.New): the pages (PM.AddPage(order, id, title, build): build(M, ctx) -> its lines, or nil and a reason when its feature is off: then it is simply not listed; beta 3's posing and
--   beta 4's people add pages from their own files this way), the root's own lines (Advance one frame, Leave photo mode), the stack of open pages with a cursor and a scroll each, the repeats (a
--   held direction moves again after 0.35 s, then every 0.1 s), the chosen character (by its key in ctx.who()'s list: LB / RB on any page), "pressed twice" for a line's second action, the
--   open / close times of the slide, and the plan of Advance one frame (PM.StepPlan).
--   A LINE: { id, label, value = string or function(M, ctx), why = nil or the reason it cannot be used now (greyed, the reason as its value), act = function(M, ctx, how), page = an id (opens it),
--   change = function(M, ctx, dir) (left / right), second = function(M, ctx) with second_label (X or Delete, pressed twice), hold = true (A held repeats, Advance one frame), live = true (its label
--   is never a picture: names, files, numbers, cutscene rows; MN9), close = true (choosing it closes the menu first) }.
--   NEVER GAME LOGIC: every line is drawing, the camera, or a call photo mode or the cast already makes (4.16's rule); the settings are ConVars, each with its control on Q menu > Options >
--   G-SA1 > Photo mode, "The photo menu" (feat/cl_photomenu.lua, through the page's GSA1PhotoPageExtra hook).
GSA1 = GSA1 or {}
GSA1.PhotoMenu = GSA1.PhotoMenu or {}
local PM = GSA1.PhotoMenu
local floor, min, max, sin, pi = math.floor, math.min, math.max, math.sin, math.pi

-- the settings (photo 9, "The photo menu", and 4.16's three new ones) ---------------------------------------------------------------------------------------------------------------------------------
PM.cv = PM.cv or {}
local cv = PM.cv
cv.menu = GSA1.ConVar("gsa1_photo_menu", 1, "The photo menu: Y on the controller or your reload key opens it in photo mode (off: photo mode's keys only)", 0, 1)
cv.pad = GSA1.ConVar("gsa1_photo_menu_pad", 32768, "The controller button that opens the photo menu (XInput bits; 32768 = Y; 0 = none; never the photo mode button)", 0, 262143)
cv.reload = GSA1.ConVar("gsa1_photo_menu_reload", 1, "Your reload key (+reload, R on most keyboards: G-SA1's key for the game's Y) opens the photo menu in photo mode", 0, 1)
cv.key = GSA1.ConVar("gsa1_photo_menu_key", 0, "Another key that opens the photo menu (0 = none; refused as the photo mode key is)", 0, 200)
cv.size = GSA1.ConVar("gsa1_photo_menu_size", 1, "The photo menu's size", 0.6, 1.6)
cv.step = GSA1.ConVar("gsa1_photo_step", 60, "Advance one frame goes 1/60 s (60: the picture between two of the game's, then the game's) or 1/30 s (30: the game's own pictures)", 30, 60)
cv.step_repeat = GSA1.ConVar("gsa1_photo_step_repeat", 10, "Holding Advance one frame steps this many frames a second", 1, 30)
cv.step_sounds = GSA1.ConVar("gsa1_photo_step_sounds", 0, "Sounds of stepped frames play (off: stepping is quiet)", 0, 1)
cv.touch = GSA1.ConVar("gsa1_photo_touch", 0, "A character you drive in photo mode can push props and hit NPCs (single player; off: it touches nothing, as nothing touches it)", 0, 1)
-- 4.16 (the orchestrator's additions, 14.1bm; each the first to drop)
cv.timer = GSA1.ConVar("gsa1_photo_timer", 3, "The photo menu's self-timer picture waits this many seconds (3 or 10)", 3, 10)
cv.guides = GSA1.ConVar("gsa1_photo_guides", 0, "Composition guides while the photo menu is open: 0 none, 1 thirds, 2 centre", 0, 2)
cv.guides_closed = GSA1.ConVar("gsa1_photo_guides_closed", 0, "Keep the composition guides while the photo menu is closed (then a Steam or F12 screenshot has them too)", 0, 1)

-- the controller's bits (XInput, as the module reports them in GSA1.pad.raw: cl_pad.lua's PAD_BITS)
PM.PAD = { A = 0x1000, B = 0x2000, X = 0x4000, Y = 0x8000, LB = 0x0100, RB = 0x0200, LT = 0x10000, RT = 0x20000, START = 0x0010, BACK = 0x0020,
           UP = 0x0001, DOWN = 0x0002, LEFT = 0x0004, RIGHT = 0x0008 }
-- the look (game px of the 640 x 480 picture, scaled by the screen's height / 480; photo 4.11.2, from the owner's CHOOSE YOUR UPGRADE: select 4.6, feat/sh_upgrades.lua U.LAYOUT)
PM.LAYOUT = {
    from = { 32, 122, 1 }, to = { 189, 246, 4 }, to_x = 200, solid_to = 214, fade_to = 500, seen_to = 440, click_to = 380,
    title = "PHOTO MODE", title_x = 19, title_y = 42, title_h = 23, status_y = 70, status_h = 19,
    line_y = 96, pitch = 34, line_h = 24.5, value_h = 19, shown = 10, x = 19,
    white = { 252, 251, 252 }, grey = { 136, 136, 136 },
    slide = 0.25, fade = 0.2, fade_at = 0.1, fade_each = 0.04, close = 0.15,
    pulse_lo = 0.77, pulse_hi = 1.23, beat = 0.75,
    hint_y = 452, hint_h = 19,
}
PM.REPEAT_FIRST, PM.REPEAT_EVERY = 0.35, 0.1          -- a held direction (4.11.3)
PM.HOLD_FIRST = 0.4                                     -- Advance one frame held: then gsa1_photo_step_repeat a second (4.12)
PM.TWICE = 2                                            -- s: the second press of a line's second action
PM.PAIR = 1 / 30                                        -- the game's pair (two 60 Hz steps; libsa1's tick)

-- the pulse of the line under the cursor: 0.77 .. 1.23 of its size, one beat in 0.75 s (select's curve, feat/sh_upgrades.lua U.PulseScale: the game's ring of 0x5B0 a frame, on the host's clock)
function PM.Pulse(t)
    local L = PM.LAYOUT
    local s = (0.1845 * (sin((tonumber(t) or 0) * 2 * pi / L.beat) + 1) + 0.615) / 0.7995
    return s
end
-- the band's colour and alpha at game x (as U.BandAlpha: green to yellow-green over 0..200, solid to 214, fading as (1 - t)^4 to 500)
function PM.BandAt(x)
    local L = PM.LAYOUT
    local t = max(0, min(1, x / L.to_x))
    local r = L.from[1] + (L.to[1] - L.from[1]) * t
    local g = L.from[2] + (L.to[2] - L.from[2]) * t
    local b = L.from[3] + (L.to[3] - L.from[3]) * t
    local a = 1
    if x > L.solid_to then a = x >= L.fade_to and 0 or (1 - (x - L.solid_to) / (L.fade_to - L.solid_to)) ^ 4 end
    return r, g, b, a
end
local function ease_out(t)
    t = max(0, min(1, t))
    return 1 - (1 - t) * (1 - t) * (1 - t)
end
PM.EaseOut = ease_out

-- the pages ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
PM.pages = PM.pages or {}           -- { order, id, title, build, root_line } sorted by order, then id
PM.FIXED = PM.FIXED or {}           -- the menu's fixed words: only these may become pictures of the text cache (4.11.2, MN9)
local function fixed(s)
    if type(s) == "string" and s ~= "" then PM.FIXED[s] = true end
end
PM.Fixed = fixed
local function sort_pages()
    table.sort(PM.pages, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.id < b.id
    end)
end
-- GSA1.PhotoMenu.AddPage(order, id, title, build): the page's line on the root, in order; the same id again replaces it (a Lua refresh)
function PM.AddPage(order, id, title, build)
    if type(id) ~= "string" or not string.match(id, "^[%w_]+$") or type(title) ~= "string" or type(build) ~= "function" then
        error("GSA1.PhotoMenu.AddPage(order, id, title, build): id a word, title a string, build a function", 2)
    end
    for i, p in ipairs(PM.pages) do
        if p.id == id then
            table.remove(PM.pages, i)
            break
        end
    end
    PM.pages[#PM.pages + 1] = { order = tonumber(order) or 1000, id = id, title = title, build = build }
    fixed(title)
    sort_pages()
end
-- a page reached only from another page's line (line.page = its id), never listed on the root itself
function PM.AddSubPage(id, title, build)
    PM.AddPage(100000, id, title, build)
    local p = PM.Page(id)
    if p then p.sub = true end
end
-- a line of the root that is no page (Advance one frame, Leave photo mode): make(M, ctx) -> the line, or nil (not listed)
function PM.AddRootLine(order, id, make)
    if type(id) ~= "string" or type(make) ~= "function" then error("GSA1.PhotoMenu.AddRootLine(order, id, make)", 2) end
    for i, p in ipairs(PM.pages) do
        if p.id == id then
            table.remove(PM.pages, i)
            break
        end
    end
    PM.pages[#PM.pages + 1] = { order = tonumber(order) or 1000, id = id, root_line = make }
    sort_pages()
end
function PM.Page(id)
    for _, p in ipairs(PM.pages) do
        if p.id == id then return p end
    end
    return nil
end

-- the lines of a page now: the root lists every page whose build gives lines (a page that is off is not listed) and the root lines
local function safe(fn, ...)
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil, "error: " .. tostring(a) end
    return a, b
end
function PM.BuildPage(M, ctx, id)
    if id == "root" then
        local out = {}
        for _, p in ipairs(PM.pages) do
            if p.root_line then
                local l = safe(p.root_line, M, ctx)
                if type(l) == "table" then
                    l.id = l.id or p.id
                    out[#out + 1] = l
                end
            elseif not p.sub then
                local lines = safe(p.build, M, ctx)
                if type(lines) == "table" then out[#out + 1] = { id = p.id, label = p.title, page = p.id, value = lines.value } end
            end
        end
        return out, "PHOTO MODE"
    end
    local p = PM.Page(id)
    if not p or not p.build then return nil, nil end
    local lines, why = safe(p.build, M, ctx)
    if type(lines) ~= "table" then return nil, why end
    return lines, p.title
end

-- the state of one menu (one per client) -----------------------------------------------------------------------------------------------------------------------------------------------------------------------
function PM.New()
    return { open = false, stack = { { id = "root", cursor = 1, top = 1 } }, chosen = nil, t_open = -1e9, t_close = -1e9, how = nil,
             rep = {}, armed = nil, steps = 0, stepped = 0, shown = 1, lines = nil, title = nil, said = {} }
end
function PM.Top(M) return M.stack[#M.stack] end
function PM.OpenModel(M, now, how)
    if M.open then return false end
    M.open, M.t_open, M.how, M.armed = true, now or 0, how, nil
    M.stack = { { id = "root", cursor = M.rootCursor or 1, top = 1 } }
    M.rep = {}
    return true
end
function PM.CloseModel(M, now, why)
    if not M.open then return false end
    M.rootCursor = M.stack[1] and M.stack[1].cursor or 1
    M.open, M.t_close, M.closeWhy, M.armed = false, now or 0, why, nil
    M.rep = {}
    return true
end
-- the lines of the page on top, made again each call (cheap: a few tables); the cursor kept inside them
function PM.Refresh(M, ctx)
    local top = PM.Top(M)
    local lines, title = PM.BuildPage(M, ctx, top.id)
    if not lines then
        -- the page went away (its feature was switched off, or a character it was about left): back to the one below it
        if #M.stack > 1 then
            table.remove(M.stack)
            return PM.Refresh(M, ctx)
        end
        lines, title = {}, "PHOTO MODE"
    end
    M.lines, M.title = lines, title
    local n = #lines
    if n == 0 then
        top.cursor, top.top = 1, 1
    else
        top.cursor = max(1, min(top.cursor or 1, n))
        PM.Scroll(M)
    end
    return lines
end
-- the window of shown lines follows the cursor (PM.LAYOUT.shown at a time)
function PM.Scroll(M)
    local top, n, k = PM.Top(M), #(M.lines or {}), PM.LAYOUT.shown
    if n <= k then
        top.top = 1
        return
    end
    if top.cursor < top.top then top.top = top.cursor end
    if top.cursor > top.top + k - 1 then top.top = top.cursor - k + 1 end
    top.top = max(1, min(top.top, n - k + 1))
end
function PM.Current(M)
    local top = PM.Top(M)
    return M.lines and M.lines[top.cursor] or nil
end
-- up / down: wraps round at both ends
function PM.Move(M, dir, n)
    n = n or #(M.lines or {})
    if n == 0 then return end
    local top = PM.Top(M)
    top.cursor = ((top.cursor or 1) - 1 + dir) % n + 1
    M.armed = nil
    PM.Scroll(M)
end
-- a page of a long list (LT / RT, Page Up / Down), Home / End
function PM.PageMove(M, dir)
    local n = #(M.lines or {})
    if n == 0 then return end
    local top = PM.Top(M)
    top.cursor = max(1, min(n, (top.cursor or 1) + dir * PM.LAYOUT.shown))
    M.armed = nil
    PM.Scroll(M)
end
function PM.Home(M, last)
    local n = #(M.lines or {})
    if n == 0 then return end
    PM.Top(M).cursor = last and n or 1
    M.armed = nil
    PM.Scroll(M)
end
-- the mouse: a line under the pointer (k: its place among the shown lines, from 1)
function PM.Point(M, k)
    local top = PM.Top(M)
    local i = (top.top or 1) + k - 1
    if M.lines and M.lines[i] then
        if top.cursor ~= i then M.armed = nil end
        top.cursor = i
        return true
    end
    return false
end
-- A: the line's action, or its page. Returns what happened: "page", "act", "closed", or nil and the reason it cannot be used
function PM.Choose(M, ctx, how)
    local l = PM.Current(M)
    if not l then return nil, "nothing here" end
    if l.why then return nil, l.why end
    if l.page then
        local p = PM.Page(l.page)
        if not p then return nil, "that page is gone" end
        M.stack[#M.stack + 1] = { id = l.page, cursor = 1, top = 1 }
        M.armed = nil
        PM.Refresh(M, ctx)
        return "page"
    end
    if l.act then
        if l.close and ctx and ctx.now then PM.CloseModel(M, ctx.now, "the line " .. tostring(l.id)) end
        local ok, err = pcall(l.act, M, ctx, how)
        if not ok then return nil, "error: " .. tostring(err) end
        if M.open then PM.Refresh(M, ctx) end
        return l.close and "closed" or "act"
    end
    return nil, "nothing to do"
end
-- left / right on a value
function PM.Change(M, ctx, dir)
    local l = PM.Current(M)
    if not l or l.why or not l.change then return false end
    local ok = pcall(l.change, M, ctx, dir)
    if ok and M.open then PM.Refresh(M, ctx) end
    return ok
end
-- B: back one page; at the top it closes
function PM.Back(M, now)
    M.armed = nil
    if #M.stack > 1 then
        table.remove(M.stack)
        return "back"
    end
    PM.CloseModel(M, now, "back")
    return "closed"
end
-- X twice: the line's second action (Remove ...); the first press arms it for PM.TWICE s
function PM.Second(M, ctx, now)
    local l = PM.Current(M)
    if not l or not l.second or l.why then return nil end
    local a = M.armed
    if a and a.id == l.id and now - a.t <= PM.TWICE then
        M.armed = nil
        local ok, err = pcall(l.second, M, ctx)
        if M.open then PM.Refresh(M, ctx) end
        return ok and "done" or nil, err
    end
    M.armed = { id = l.id, t = now }
    return "armed"
end
function PM.Armed(M, l, now)
    local a = M.armed
    return a ~= nil and l ~= nil and a.id == l.id and now - a.t <= PM.TWICE
end

-- the chosen character: its key in ctx.who() (a list of { key, name, ... }, you first); LB / RB step through it on any page; gone: you again
function PM.Chosen(M, who)
    who = who or {}
    for i, w in ipairs(who) do
        if w.key == M.chosen then return w, i end
    end
    M.chosen = who[1] and who[1].key or nil
    return who[1], who[1] and 1 or nil
end
function PM.ChooseCharacter(M, who, dir)
    who = who or {}
    local n = #who
    if n == 0 then return nil end
    local _, i = PM.Chosen(M, who)
    i = ((i or 1) - 1 + dir) % n + 1
    M.chosen = who[i].key
    return who[i]
end
function PM.SetChosen(M, key) M.chosen = key end

-- the repeats: a held input fires once at the press, again after `first` s, then every `every` s. r: its own little table (kept between frames). Returns how many times it fires this frame
function PM.Repeat(r, down, now, first, every)
    first, every = first or PM.REPEAT_FIRST, every or PM.REPEAT_EVERY
    if not down then
        r.down, r.next = false, nil
        return 0
    end
    if not r.down then
        r.down, r.t0, r.next = true, now, now + first
        return 1
    end
    local n = 0
    while r.next and now >= r.next and n < 8 do
        n = n + 1
        r.next = r.next + every
    end
    if r.next and now >= r.next then r.next = now + every end     -- (a long hitch: at most 8 at once, no backlog)
    return n
end
function PM.Rep(M, name) M.rep[name] = M.rep[name] or {} return M.rep[name] end

-- ADVANCE ONE FRAME (4.12): what one press does. S: { shown = the alpha the frozen picture shows now (1 = the game's own picture) }. rate 60 or 30 (gsa1_photo_step); interp: gsa1_interpolate.
-- 60: a picture not at the game's (the freeze's in-between, or the half of the last press) is first brought to the game's (alpha 1, nothing runs); at the game's picture one pair runs and the picture
-- halfway to it shows (alpha 0.5). So the first press after a freeze shows the game's last picture as it is, and every later press is 1/60 s of drawn time.
-- 30, or no interpolation: one pair and the game's own picture every press (after the first, which also first brings the freeze's in-between picture to the game's).
-- Returns { run = true / false, alpha = 0.5 or 1 }
function PM.StepPlan(S, rate, interp)
    local shown = tonumber(S and S.shown) or 1
    if interp ~= false and shown < 1 - 1e-6 then return { run = false, alpha = 1 } end
    if (tonumber(rate) or 60) >= 60 and interp ~= false then return { run = true, alpha = 0.5 } end
    return { run = true, alpha = 1 }
end
-- a press applied to the model's own counts (steps so far, the game time stepped, the alpha shown)
function PM.StepDone(M, plan)
    M.steps = (M.steps or 0) + 1
    if plan.run then M.stepped = (M.stepped or 0) + PM.PAIR end
    M.shown = plan.alpha
end
-- the drawn time a press shows: "1/60 s" or "1/30 s"
function PM.StepWord(rate, interp)
    if (tonumber(rate) or 60) >= 60 and interp ~= false then return "1/60 s" end
    return "1/30 s"
end

-- the status line under the title (4.11.2): its parts, each with whether it applies now ({ text, on }). info: { frozen_s, in_shot, chosen, driving }
function PM.StatusParts(info)
    info = info or {}
    local t = max(0, floor(tonumber(info.frozen_s) or 0))
    local parts = {
        { string.format("FROZEN %d:%02d", floor(t / 60), t % 60), true },
        { string.format("%d IN THE SHOT", tonumber(info.in_shot) or 0), (tonumber(info.in_shot) or 0) > 0 },
        { "CHOSEN: " .. string.upper(tostring(info.chosen or "-")), info.chosen ~= nil },
        { "YOU DRIVE: " .. string.upper(tostring(info.driving or "-")), info.driving ~= nil },
    }
    return parts
end

-- the button hints at the bottom left, by the device used last (4.11.2): { tab, word } pairs; pad true: the controller's
function PM.Hints(pad, at_root)
    if pad then
        return { { "A", "Choose" }, { "B", at_root and "Close" or "Back" }, { "Y", "Close" }, { "LB RB", "Character" } }
    end
    return { { "Enter", "Choose" }, { "Backspace", at_root and "Close" or "Back" }, { "R", "Close" }, { "[ ]", "Character" } }
end
for _, s in ipairs({ "A", "B", "Y", "LB RB", "Enter", "Backspace", "R", "[ ]", "Choose", "Back", "Close", "Character", "PHOTO MODE" }) do fixed(s) end

-- the keys of the reload bind: the name of the key +reload is bound to (nil: none). lookup: input.LookupBinding
function PM.ReloadKeyName(lookup)
    if type(lookup) ~= "function" then return nil end
    local ok, name = pcall(lookup, "+reload")
    if ok and type(name) == "string" and name ~= "" then return name end
    return nil
end
