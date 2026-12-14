-- G-SA1 feature "objects", shared part (both realms; round 0.9.4: spawnable Rings and Item Boxes; sadc
-- docs/research/gsa1_094_plan.md 6.5 with its Review R.1 / R.3 / R.15 / R.17, gsa1_090_rings.md 4.2 / 4.4 / 4.5 with its
-- review, gsa1_094_items.md 5, v1_arch.md 4 / 6 with its review).
--
-- The owner: "Spawnable Rings and Item Boxes. You already have them in-game, there's just no way to spawn them." Five
-- entities under Q menu > Entities > G-SA1 (addon/lua/entities/gsa1_obj_*.lua on the base gsa1_base.lua): a Ring, a
-- Ring line, a Ring circle, an Item Box on the ground and an Item Box in the air. They are only places: the game's own
-- code runs them in each character's world (the module's feature "objects", libsa1's SET objects), so the rings, the
-- boxes, their sounds, sparkles, items and the HUD are the game's. The server keeps the shared state - a Ring taken, a
-- box broken, a line's or circle's rings taken (NetworkVars State, Broken, TakenBits) - and checks each report against
-- the character's own positions (feat/sv_objects.lua); every client puts that state into its worlds (feat/cl_objects.lua).
--
-- This file: the catalogue (classes, sizes, defaults, the nine contents), the settings (ConVars with their controls on
-- the Objects page: cl_objects.lua), the network strings, the cleanup and the limit, the context-menu properties
-- ("Contents", "Respawn now"), and the pure rules both realms share - where the game puts a line's or circle's rings
-- (the same layout as the module's src/core/objects.cpp, read from the game's code_8C087B80.c), and the server's check of
-- a report (the touch, the reach per cause, the character's path at the report's age).
--
-- 0.9.4.1 (the owner's test of 0.9.4: "the ring circle is limited to only having 7 rings per circle. You can't do more?
-- Ideally, the line and the circle should be able to have at most 128 rings."; "selecting any object in the Context menu
-- (C Key) is very difficult. Nothing can be moved after being added."; and in his log, unnoted, "the server refused Ring
-- line 250: the touch was 216 units from it (at most 64)"):
--   * a Ring line and a Ring circle hold up to 128 rings. The game's limits are per record (a line record 8 rings, a
--     circle record 7 with a bit): a circle of N rings is m = N / n records of n rings each (n = the largest of 7..1 that
--     divides N), record k turned by k * 360 / N about the circle's axis, so the game's own circle layout puts record
--     k's ring i on the circle's place (i * m + k) mod N (O.CircleSplit, O.RingPositions; the module's objects.cpp; the
--     game's places measured with the disc in feat_objects_binding_test). A circle of a prime number of rings above 7
--     is that many records of 1 ring. The shared state of every record is the String NetworkVar TakenBits (two hex
--     digits per record; 0.9.4: Int NetworkVars UserBits0..7, too few for 127 records): O.BitsGet / O.BitsSet;
--   * the refusals were not a layout error (measured: the game's ring tasks sit within 0.01 HU of O.RingPositions at
--     every angle tried, and a touch on a ring names exactly its record and bit): a USERBITS event carries the touch of
--     the record's LAST touched ring while the bits it adds are of rings taken up to ~18 steps before (a ring's bit is
--     set after its 16-step sparkle), up to ~180 HU away at a run. O.CheckEvent now checks the touch against every ring
--     of the record and each added ring against the character's path in the half second before the touch;
--   * the pick hull (O.Hull, O.PickTrace, gsa1_base.lua TestCollision): the whole object (a line's length, a circle's
--     diameter, a box), hit by the Physics Gun's, the Tool Gun's and the context menu's traces only.
--
-- 0.9.4b (sadc docs/research/objects2_plan.md 6.3 task 5, section 7, owner answers 11.0; the owner's notes on 0.9.4: "big
-- pop-in with the spawnables. They should be visible from a much further distance."; "only bounding boxes can be seen
-- when not in Sonic Adventure mode"; "the menu icons should be rendered instead of SVG graphics"): the settings of the
-- range (gsa1_set_range: the game's own per-type range of the object list, 1,600 - the Dreamcast's - to 12,000 HU, the
-- far plane; default 4,800), the screen width (gsa1_set_view_wide), the pictures of the real objects (gsa1_set_view: no
-- character; gsa1_set_view_edit / gsa1_set_view_far: with one; gsa1_set_view_dist; gsa1_set_view_smooth, owner answer O6:
-- optional, off), the spawn-menu pictures (gsa1_set_icons, gsa1_set_icons_save), and the windows' new defaults and
-- limits (128 / 48 of 200 / 100: the ceiling of the game's own collision lists). feat/cl_objects.lua sends them to the
-- module and has their controls; feat/cl_objview.lua draws the pictures, feat/cl_objicons.lua the spawn-menu pictures.
GSA1 = GSA1 or {}
GSA1.Objects = GSA1.Objects or {}
local O = GSA1.Objects

O.NEEDS = { feature = "objects", version = 2, module = "0.9.4.1" }      -- 2: 128-ring lines and circles (0.9.4.1)
O.RANGE_VERSION = 3              -- feature "objects" 3 (0.9.4b): SetConfig's range and view_tan, SetLive

-- libsa1's numbers (libsa1.h "SET objects"; the module's gsa1.OBJECTS has the same, cl_objects.lua prefers it)
O.TYPE = { RING = 1, O_GRING = 2, ITEMBOX = 3, ITEMBOX_AIR = 4 }
O.STATE_PRESENT, O.STATE_BROKEN = 1, 2
O.EV = { SPAWNED = 1, DESPAWNED = 2, GONE = 3, USERBITS = 4, BROKEN = 7 }
-- 1.0.0-beta2 (plan 3.4 "Host rules that stay plain": the server's gsa1_obj_ev gains one report): a switch pressed, checked as a
-- touch like a box's (the report's own kind, libsa1's reserved SA1_SET_EVENT 5 "TOGGLE"; never a libsa1 event in 1.0)
O.EV.TOGGLE = 5
O.TYPE.O_SWITCH, O.TYPE.O_SAVE_POINT = 15, 14
O.CAUSE = { UNKNOWN = 0, BODY = 1, PROJECTILE = 2, MAGNET = 3 }
O.CAUSE_NAME = { [0] = "unknown", [1] = "body", [2] = "projectile", [3] = "magnet" }
O.GOPT_ITEM_ICON_LIMIT = 4
O.DRAW_OBJECT = 0x1000
O.LINE_MAX, O.LINE_GROUP, O.CIRCLE_MAX, O.CIRCLE_GROUP = 128, 8, 128, 7   -- 0.9.4: 64, 8, 7 (one circle record)
O.MAX_RECORDS = 128                              -- records of one object (a circle of 127 rings: 127 records of 1)
-- libsa1's SA1_SET_RING_WINDOW_MAX / BOX_WINDOW_MAX since 0.9.4b (0.9.4: 70 / 32; review R.14): the ConVars' own limits
-- (review R.9: CreateClientConVar clamps every value to its max before the module loads); the module's gsa1.OBJECTS
-- maxima clamp where the window is sent (cl_objects.lua O.Sync) and on the page's sliders
O.RING_WINDOW_MAX, O.BOX_WINDOW_MAX = 200, 100
O.RING_WINDOW_DEFAULT, O.BOX_WINDOW_DEFAULT = 128, 48   -- 0.9.4: 64 / 32 (a saved 64 / 32 moves to these once)
O.RANGE_GAME = 1600              -- HU: the game's spawner reaches 400 SA1 units around the character (attribute 0)
O.RANGE_MAX = 12000              -- HU: 3,000 SA1 units, the world's far plane (owner answer O1; libsa1's SA1_SET_RANGE_MAX)
O.RANGE_DEFAULT = 4800           -- HU: three times the Dreamcast's
O.RANGE = O.RANGE_DEFAULT        -- HU: the range in use (cl_objects.lua O.Sync keeps it at gsa1_set_range)
O.MARGIN = 400                   -- HU: the window's margin beyond the range (libsa1's default 100 SA1 units)
O.VIEW_DIST_MIN, O.VIEW_DIST_MAX, O.VIEW_DIST_DEFAULT = 1000, 32768, 8000   -- HU: the pictures' distance
O.KIND_GAMMA, O.KIND_BIG = 6, 7

O.NET = { EV = "gsa1_obj_ev", ST = "gsa1_obj_st" }

-- the game's nine contents (scl.x of both boxes: the table D_8C1B9BA0; names: the debug print's D_8C1B9C8C)
O.CONTENTS = {
    { value = 0, title = "Speed Shoes (HAYAASI)" },
    { value = 1, title = "Invincibility (MUTEKI)" },
    { value = 2, title = "5 Rings (5RING)" },
    { value = 3, title = "10 Rings (10RING)" },
    { value = 4, title = "Random Rings (RANDOMRING)" },
    { value = 5, title = "Barrier (BARIA)" },
    { value = 6, title = "Extra Life (1UP)" },
    { value = 7, title = "Bomb (EKUSUPUROSYON)" },
    { value = 8, title = "Magnetic Barrier (ITEM_TH_BARIA)" },
}
O.DEFAULT_CONTENTS = 3                           -- 10 Rings: the disc's most common box (110 + 128 placements)

-- the classes (the entity files carry the same fields; this table is what the rules, the page and the tests read)
--   count / spacing / radius: { min, max, default } (HU for sizes); lift: HU above the surface aimed at
O.CLASSES = {
    { class = "gsa1_obj_ring", title = "Ring", type = 1, lift = 32, ring = 16 },
    { class = "gsa1_obj_ring_line", title = "Ring line", type = 2, shape = 0, lift = 32, ring = 16,
      count = { 1, 128, 10 }, size = { 8, 400, 40 }, size_name = "Spacing" },
    { class = "gsa1_obj_ring_circle", title = "Ring circle", type = 2, shape = 1, lift = 32, ring = 16,
      count = { 1, 128, 7 }, size = { 16, 800, 80 }, size_name = "Radius" },
    { class = "gsa1_obj_itembox", title = "Item Box", type = 3, lift = 0, contents = true,
      mins = Vector(-20, -20, 0), maxs = Vector(20, 20, 60) },
    { class = "gsa1_obj_itembox_air", title = "Item Box (Air)", type = 4, lift = 40, contents = true,
      mins = Vector(-40, -40, -20), maxs = Vector(40, 40, 60) },
}
O.BY_CLASS = {}
for _, c in ipairs(O.CLASSES) do O.BY_CLASS[c.class] = c end

-- 1.0.0-beta2 (lane b2-o-gsa1; sadc docs/research/gsa1_100_set.md 3.5 and 11.3, gsa1_100_plan.md 3.4, the design
-- gsa1_100_b2.md 4.1 and M-18): THE SET CATALOGUE OF THE ADDON, O.ROWS. One row per type a SET file names (the file's
-- first number): libsa1's stable SET type (gen/objtypes.tsv, SA1_OBJTYPE_*) for 1 .. 24, host types 1001 / 1002 for the
-- board boxes. The file reader and writer (feat/*_setfile.lua), the classes' properties (entities/gsa1_base.lua makes
-- every row class's NetworkVars from O.CLASS_VARS), the spawn tab's categories, the module's records (cl_objects.lua)
-- and the tests all read it. FROZEN (set 11): ids, column meanings, NetworkVar names and slots never change; bounds may
-- only widen; a later object takes the next id (29, host 1003). Rows 25 .. 28 (the capsule, the balloon, the shard, the
-- hint orb) and 1000 (Shard Placement) come with their own rounds: a file line of such a type is skipped and counted.
--   row = { id, name (the game's list name), class, title, category, lib (SA1_OBJTYPE_*, nil for a host row),
--           rot = { x, y, z }: "E" the entity's rotation (libsa1 makes the words), "Y" its yaw only, "W" a raw word of
--                 the file (words below), "-" never used (0), "S" stored only (the board boxes; the ground box: upright),
--           cols = { sx =, sy =, sz = }: a column the game reads, else nil ("not read": written 0, never passed on);
--                 a column = { var (the NetworkVar), comp (a Vector var's x / y / z), lo, hi (the file's bounds), int
--                 (whole numbers only), default, unit ("game": as the game reads it; "hu": a host value in Hammer units;
--                 "rel": HU relative to the entity's position, a point) },
--           words = { wx =, wy =, wz = }: { var, lo, hi, values (the allowed words, nil = any in lo .. hi) },
--           fixed = { col = value }: a column this row always has (the ring line's sz 0, the circle's 1),
--           flag = { var, value }: the class's Bool that tells two rows of one class apart (a rocket's Armed),
--           keys = { name = { var, lo, hi, int, bool } }: the line's key=value words besides the columns; base = true:
--                 kinds= and respawn= (only classes on gsa1_base: the board boxes have neither),
--           own = true: the class file makes its own NetworkVars (the 0.9.4 rings and boxes, the 0.9.5 board boxes) }
O.ROWS_VERSION = "1.0"           -- "SET catalogue 1.0" (the self-check line)
O.HOST_TYPES = { BOARD_ON = 1001, BOARD_OFF = 1002 }
O.SWITCH_KINDS = {               -- the game's O SWITCH kinds (READ staging/100/B1 code_8C067480.c, func_8C0676AC)
    { value = 0, title = "Toggle (each press turns it on or off)" },
    { value = 1, title = "Push (on while you stand on it)" },
    { value = 2, title = "Off after a while (Timer)" },
    { value = 3, title = "On only (stays on)" },
    { value = 4, title = "4 (the game runs it as Toggle)" },
}
O.SPIKE_ORIENTATIONS = { 0, 0x4000, 0x8000, 0xC000 }   -- O TOGE's ang.x & 0xC000 (READ 8C0682A0)
local BASE_KEYS = { base = true }
local GAME = "game"

O.ROWS = {
    -- 100 (0.9.4): rings and item boxes; their classes make their own NetworkVars
    { id = 1, name = "RING", lib = 1, class = "gsa1_obj_ring", title = "Ring", category = "Rings and Item Boxes",
      rot = { "-", "Y", "-" }, cols = {}, keys = BASE_KEYS, own = true },
    { id = 2, name = "O GRING", lib = 2, class = "gsa1_obj_ring_line", title = "Ring line", category = "Rings and Item Boxes",
      rot = { "E", "E", "E" }, fixed = { sz = 0 }, keys = BASE_KEYS, own = true,
      cols = { sx = { var = "Count", lo = 1, hi = 128, int = true, default = 10, unit = "hu" },
               sy = { var = "Spacing", lo = 8, hi = 400, default = 40, unit = "hu" },
               sz = { lo = 0, hi = 0, int = true, default = 0, unit = GAME } } },
    { id = 2, name = "O GRING", lib = 2, class = "gsa1_obj_ring_circle", title = "Ring circle",
      category = "Rings and Item Boxes", rot = { "E", "E", "E" }, fixed = { sz = 1 }, keys = BASE_KEYS, own = true,
      cols = { sx = { var = "Count", lo = 1, hi = 128, int = true, default = 7, unit = "hu" },
               sy = { var = "Radius", lo = 16, hi = 800, default = 80, unit = "hu" },
               sz = { lo = 1, hi = 1, int = true, default = 1, unit = GAME } } },
    { id = 3, name = "O ITEMBOX", lib = 3, class = "gsa1_obj_itembox", title = "Item Box", category = "Rings and Item Boxes",
      rot = { "S", "S", "S" }, keys = BASE_KEYS, own = true,
      cols = { sx = { var = "Contents", lo = 0, hi = 8, int = true, default = 3, unit = GAME } } },
    { id = 4, name = "O ItemBoxAir", lib = 4, class = "gsa1_obj_itembox_air", title = "Item Box (Air)",
      category = "Rings and Item Boxes", rot = { "E", "E", "E" }, keys = BASE_KEYS, own = true,
      cols = { sx = { var = "Contents", lo = 0, hi = 8, int = true, default = 3, unit = GAME } } },
    -- 100-A: the invisible volumes (CCL list 4; WALL list 8). Sizes as the game reads them (game units; the game adds
    -- 10 to each: READ staging/100/A code_8C02D980.c func_8C02DD8E)
    { id = 5, name = "C CUBE", lib = 5, class = "gsa1_vol_cube", title = "Invisible Box", category = "Invisible",
      rot = { "E", "E", "E" }, keys = BASE_KEYS, volume = "box",
      cols = { sx = { var = "SizeX", lo = -10, hi = 4000, default = 6, unit = GAME },
               sy = { var = "SizeY", lo = -10, hi = 4000, default = 6, unit = GAME },
               sz = { var = "SizeZ", lo = -10, hi = 4000, default = 6, unit = GAME } } },
    { id = 6, name = "C CYLINDER", lib = 6, class = "gsa1_vol_cylinder", title = "Invisible Cylinder", category = "Invisible",
      rot = { "E", "E", "E" }, keys = BASE_KEYS, volume = "cylinder",
      cols = { sx = { var = "SizeX", lo = -10, hi = 4000, default = 6, unit = GAME },
               sy = { var = "SizeY", lo = -10, hi = 4000, default = 6, unit = GAME },
               sz = { var = "SizeZ", lo = -10, hi = 4000, default = 6, unit = GAME } } },
    { id = 7, name = "C SPHERE", lib = 7, class = "gsa1_vol_sphere", title = "Invisible Sphere", category = "Invisible",
      rot = { "E", "E", "E" }, keys = BASE_KEYS, volume = "sphere",
      cols = { sx = { var = "SizeX", lo = -10, hi = 4000, default = 6, unit = GAME },
               sy = { var = "SizeY", lo = -10, hi = 4000, default = 6, unit = GAME },
               sz = { var = "SizeZ", lo = -10, hi = 4000, default = 6, unit = GAME } } },
    { id = 8, name = "WALL", lib = 8, class = "gsa1_vol_wall", title = "Invisible Wall", category = "Invisible",
      rot = { "E", "E", "E" }, keys = BASE_KEYS, volume = "wall",
      cols = { sx = { var = "SizeX", lo = -10, hi = 4000, default = 22, unit = GAME },
               sy = { var = "SizeY", lo = -10, hi = 4000, default = 6, unit = GAME },
               sz = { var = "SizeZ", lo = -10, hi = 4000, default = 0, unit = GAME } } },
    -- 100-A: springs and panels
    { id = 9, name = "SPRING", lib = 9, class = "gsa1_obj_spring", title = "Spring", category = "Springs and Panels",
      rot = { "E", "E", "E" }, keys = BASE_KEYS,
      cols = { sy = { var = "AddYSpeed", lo = -5, hi = 60, default = 0, unit = GAME } } },
    { id = 10, name = "SPRINGB", lib = 10, class = "gsa1_obj_spring_air", title = "Air Spring", category = "Springs and Panels",
      rot = { "E", "E", "E" }, keys = BASE_KEYS,
      cols = { sx = { var = "NoControl", lo = 0, hi = 300, default = 0, unit = GAME },
               sy = { var = "AddYSpeed", lo = -5, hi = 60, default = 0, unit = GAME } } },
    { id = 11, name = "O SPRING H", lib = 11, class = "gsa1_obj_spring_wide", title = "Wide Spring",
      category = "Springs and Panels", rot = { "E", "E", "E" }, keys = BASE_KEYS,
      cols = { sx = { var = "XScale", lo = 0, hi = 16, default = 1, unit = GAME },
               sy = { var = "AddYSpeed", lo = -5, hi = 60, default = 0, unit = GAME } } },
    { id = 12, name = "O AXPNL", lib = 12, class = "gsa1_obj_dash", title = "Dash Panel", category = "Springs and Panels",
      rot = { "E", "E", "E" }, keys = BASE_KEYS,
      cols = { sx = { var = "Speed", lo = 0, hi = 100, default = 14, unit = GAME },
               sy = { var = "DisableTime", lo = 0, hi = 600, default = 60, unit = GAME } } },
    { id = 13, name = "O JPanel", lib = 13, class = "gsa1_obj_jump_panel", title = "Jump Panel",
      category = "Springs and Panels", rot = { "E", "E", "E" }, keys = BASE_KEYS,
      cols = { sx = { var = "PanelNumber", lo = 0, hi = 9, int = true, default = 0, unit = GAME } } },
    -- 100-B: checkpoints and switches (the classes: lane b2-o-state's entity files on this table)
    { id = 14, name = "O Save Point", lib = 14, class = "gsa1_obj_checkpoint", title = "Checkpoint",
      category = "Checkpoints and Switches", rot = { "E", "E", "E" }, keys = BASE_KEYS, cols = {} },
    { id = 15, name = "O SWITCH", lib = 15, class = "gsa1_obj_switch", title = "Switch", category = "Checkpoints and Switches",
      rot = { "E", "E", "E" }, keys = BASE_KEYS,
      cols = { sx = { var = "Kind", lo = 0, hi = 4, int = true, default = 0, unit = GAME },
               sy = { var = "SwitchId", lo = 0, hi = 31, int = true, default = 0, unit = GAME },
               sz = { var = "Timer", lo = 0, hi = 3600, default = 60, unit = GAME } } },
    { id = 16, name = "O LINE RING", lib = 16, class = "gsa1_obj_switch_rings", title = "Switch Ring Line",
      category = "Checkpoints and Switches", rot = { "W", "Y", "-" }, keys = BASE_KEYS,
      words = { wx = { var = "SwitchId", lo = 0, hi = 31, default = 0 } },
      cols = { sx = { var = "XLength", lo = 0, hi = 1000, default = 40, unit = GAME },
               sy = { var = "YLength", lo = 0, hi = 1000, default = 0, unit = GAME },
               sz = { var = "RingInterval", lo = -18, hi = 1000, default = 0, unit = GAME } } },
    { id = 17, name = "O LINE RING V", lib = 17, class = "gsa1_obj_switch_rings_v", title = "Switch Ring Line (Vertical)",
      category = "Checkpoints and Switches", rot = { "W", "Y", "-" }, keys = BASE_KEYS,
      words = { wx = { var = "SwitchId", lo = 0, hi = 31, default = 0 } },
      cols = { sx = { var = "RLength", lo = 0, hi = 1000, default = 12, unit = GAME },
               sy = { var = "YLength", lo = 0, hi = 1000, default = 30, unit = GAME },
               sz = { var = "RingInterval", lo = -18, hi = 1000, default = 0, unit = GAME } } },
    -- 100-B: hazards
    { id = 18, name = "O TOGE", lib = 18, class = "gsa1_obj_spikes", title = "Spikes", category = "Hazards",
      rot = { "W", "Y", "-" }, keys = BASE_KEYS,
      words = { wx = { var = "Orientation", lo = 0, hi = 0xC000, default = 0, values = O.SPIKE_ORIENTATIONS } },
      cols = { sx = { var = "XNumber", lo = 0, hi = 16, int = true, default = 1, unit = GAME },
               sz = { var = "ZNumber", lo = 0, hi = 16, int = true, default = 1, unit = GAME } } },
    { id = 19, name = "O IRONB", lib = 19, class = "gsa1_obj_ironball", title = "Iron Ball", category = "Hazards",
      rot = { "E", "W", "E" }, keys = BASE_KEYS,
      words = { wy = { var = "SpinSpeed", lo = 0, hi = 0xFFFF, default = 0x100 } },
      cols = { sx = { var = "ArmLength", lo = -100, hi = 100, default = 20, unit = GAME },
               sy = { var = "YTravelRange", lo = -1000, hi = 1000, default = 0, unit = GAME },
               sz = { var = "Packed", lo = -20000, hi = 20000, default = 111, unit = GAME } } },
    { id = 20, name = "O FeBJG", lib = 20, class = "gsa1_obj_ironball_moving", title = "Moving Iron Ball", category = "Hazards",
      rot = { "E", "E", "W" }, keys = BASE_KEYS,
      words = { wz = { var = "GroundMove", lo = 0, hi = 1, default = 0, values = { 0, 1 } } },
      cols = { sx = { var = "YTravelRange", lo = 0, hi = 1000, default = 40, unit = GAME },
               sy = { var = "YTravelSpeed", lo = 0, hi = 1000, default = 10, unit = GAME } } },
    -- 100-B: rockets. The target is relative to the rocket (HU, the map's axes): a moved or pasted rocket keeps it (set
    -- 3.5, 11.3: the module adds the entity's position). Armed (HS / VS): the same class, the row by its Armed box
    { id = 21, name = "Rocket H", lib = 21, class = "gsa1_obj_rocket_h", title = "Rocket", category = "Rockets",
      rot = { "-", "Y", "-" }, keys = BASE_KEYS, flag = { var = "Armed", value = false },
      cols = { sx = { var = "Target", comp = "x", lo = -32768, hi = 32768, default = 0, unit = "rel" },
               sy = { var = "Target", comp = "y", lo = -32768, hi = 32768, default = 512, unit = "rel" },
               sz = { var = "Target", comp = "z", lo = -32768, hi = 32768, default = 0, unit = "rel" } } },
    { id = 22, name = "Rocket V", lib = 22, class = "gsa1_obj_rocket_v", title = "Vertical Rocket", category = "Rockets",
      rot = { "-", "Y", "-" }, keys = BASE_KEYS, flag = { var = "Armed", value = false },
      cols = { sx = { var = "Target", comp = "x", lo = -32768, hi = 32768, default = 0, unit = "rel" },
               sy = { var = "Target", comp = "y", lo = -32768, hi = 32768, default = 0, unit = "rel" },
               sz = { var = "Target", comp = "z", lo = -32768, hi = 32768, default = 512, unit = "rel" } } },
    { id = 23, name = "Rocket HS", lib = 23, class = "gsa1_obj_rocket_h", title = "Rocket (armed by a switch)",
      category = "Rockets", rot = { "W", "Y", "-" }, keys = BASE_KEYS, flag = { var = "Armed", value = true },
      words = { wx = { var = "SwitchId", lo = 0, hi = 15, default = 0 } },
      cols = { sx = { var = "Target", comp = "x", lo = -32768, hi = 32768, default = 0, unit = "rel" },
               sy = { var = "Target", comp = "y", lo = -32768, hi = 32768, default = 512, unit = "rel" },
               sz = { var = "Target", comp = "z", lo = -32768, hi = 32768, default = 0, unit = "rel" } } },
    { id = 24, name = "Rocket VS", lib = 24, class = "gsa1_obj_rocket_v", title = "Vertical Rocket (armed by a switch)",
      category = "Rockets", rot = { "W", "Y", "-" }, keys = BASE_KEYS, flag = { var = "Armed", value = true },
      words = { wx = { var = "SwitchId", lo = 0, hi = 15, default = 0 } },
      cols = { sx = { var = "Target", comp = "x", lo = -32768, hi = 32768, default = 0, unit = "rel" },
               sy = { var = "Target", comp = "y", lo = -32768, hi = 32768, default = 0, unit = "rel" },
               sz = { var = "Target", comp = "z", lo = -32768, hi = 32768, default = 512, unit = "rel" } } },
    -- host rows: the 0.9.5 board boxes (GSA1Trigger entities, not in O.all; READ entities/gsa1_trigger.lua,
    -- gsa1_board_on.lua): the size (HU) in the columns, the rest as keys; no kinds= or respawn= (they have neither)
    { id = 1001, name = "Board On", class = "gsa1_board_on", title = "Board On", category = "Board", host = true,
      rot = { "S", "S", "S" }, own = true,
      cols = { sx = { var = "Width", lo = 32, hi = 8192, default = 128, unit = "hu" },
               sy = { var = "Length", lo = 32, hi = 8192, default = 128, unit = "hu" },
               sz = { var = "Height", lo = 32, hi = 8192, default = 128, unit = "hu" } },
      keys = { enabled = { var = "Enabled", bool = true }, uses = { var = "Uses", lo = 0, hi = 1, int = true },
               refill = { var = "Refill", bool = true }, refillafter = { var = "RefillAfter", lo = 0, hi = 600 },
               push = { var = "Push", lo = 0, hi = 2, int = true }, ground = { var = "Ground", lo = 0, hi = 3, int = true } } },
    { id = 1002, name = "Board Off", class = "gsa1_board_off", title = "Board Off", category = "Board", host = true,
      rot = { "S", "S", "S" }, own = true,
      cols = { sx = { var = "Width", lo = 32, hi = 8192, default = 128, unit = "hu" },
               sy = { var = "Length", lo = 32, hi = 8192, default = 128, unit = "hu" },
               sz = { var = "Height", lo = 32, hi = 8192, default = 128, unit = "hu" } },
      keys = { enabled = { var = "Enabled", bool = true }, uses = { var = "Uses", lo = 0, hi = 1, int = true } } },
}
-- the keys every gsa1_base object may carry (set 3.5): kinds= a mask of 1 << SA1_CHAR_* (0 or missing = all), respawn=
-- seconds (missing = 0, never the server's gsa1_sv_set_respawn)
O.BASE_KEYS = { kinds = { var = "Kinds", lo = 0, hi = 511, int = true }, respawn = { var = "RespawnAfter", lo = 0, hi = 3600 } }
O.KINDS_ALL = 0x1FF

-- the NetworkVars of the row classes (made by entities/gsa1_base.lua from this table: O.MakeRowVars; never the 0.9.4 /
-- 0.9.5 classes, which make their own). { type, slot, name, Edit table }. Frozen names and slots (saves and dupes store
-- them by name). Base slots in use: Int 0 State, 1 Moved, 31 Kinds; Bool 0 Broken; Float 0 RespawnAfter, 1 RespawnAt
local function fedit(order, title, lo, hi, ty) return { type = ty or "Float", order = order, min = lo, max = hi, title = title } end
local VOL = function(a, b, c)
    return { { "Float", 2, "SizeX", { KeyName = "sizex", Edit = fedit(1, a, -10, 4000) } },
             { "Float", 3, "SizeY", { KeyName = "sizey", Edit = fedit(2, b, -10, 4000) } },
             { "Float", 4, "SizeZ", { KeyName = "sizez", Edit = fedit(3, c, -10, 4000) } } }
end
local function combo(order, title, list)
    local values = {}
    for _, e in ipairs(list) do values[e.title] = e.value end
    return { type = "Combo", order = order, title = title, values = values }
end
local ADDY = { "Float", 3, "AddYSpeed", { KeyName = "addyspeed", Edit = fedit(2, "Add Y speed (the game's ADD YSPD)", -5, 60) } }
local SWITCH_ID = function(order, hi)
    return { "Int", 2, "SwitchId", { KeyName = "switchid", Edit = fedit(order, "Switch ID (0.." .. hi .. ")", 0, hi, "Int") } }
end
local ROCKET = { { "Vector", 0, "Target", { KeyName = "target" } },      -- set by Tools > G-SA1 > Link
                 { "Bool", 1, "Armed", { KeyName = "armed", Edit = { type = "Boolean", order = 1,
                     title = "Armed by a switch (launches only while its switch is on)" } } },
                 SWITCH_ID(2, 15) }
O.CLASS_VARS = {
    gsa1_vol_cube = VOL("Size X (game units; the box reaches this + 10 to each side, 1 unit = 4 HU)",
        "Size Y, up (game units, + 10)", "Size Z, forward (game units, + 10)"),
    gsa1_vol_cylinder = VOL("Radius (game units, + 10; 1 unit = 4 HU)", "Height (game units, + 10)",
        "Size Z (not used by a cylinder)"),
    gsa1_vol_sphere = VOL("Radius (game units, + 10; 1 unit = 4 HU)", "Size Y (not used by a sphere)",
        "Size Z (not used by a sphere)"),
    gsa1_vol_wall = VOL("Width (the game's YOKO; game units, + 10)", "Height (the game's TATE; game units, + 10)",
        "Size Z (not used by a wall)"),
    gsa1_obj_spring = { { "Float", 3, "AddYSpeed", { KeyName = "addyspeed",
        Edit = fedit(1, "Add Y speed (the game's ADD YSPD)", -5, 60) } } },
    gsa1_obj_spring_air = { { "Float", 2, "NoControl", { KeyName = "nocontrol",
        Edit = fedit(1, "No-control steps (the game's NO TIMER; 60 = 1 s)", 0, 300) } }, ADDY },
    gsa1_obj_spring_wide = { { "Float", 2, "XScale", { KeyName = "xscale", Edit = fedit(1, "X scale (its width)", 0, 16) } },
        ADDY },
    gsa1_obj_dash = { { "Float", 2, "Speed", { KeyName = "speed",
            Edit = fedit(1, "Speed (game units a step; 14 = 3,360 HU/s; 0 = 14)", 0, 100) } },
        { "Float", 3, "DisableTime", { KeyName = "disabletime",
            Edit = fedit(2, "Disable time (steps the push lasts; 60 = 1 s; 0 = 60)", 0, 600) } } },
    gsa1_obj_jump_panel = { { "Int", 2, "PanelNumber", { KeyName = "panelnumber",
        Edit = fedit(1, "Panel number (0 first; you fly from one to the next)", 0, 9, "Int") } } },
    gsa1_obj_checkpoint = {},
    gsa1_obj_switch = { { "Int", 2, "Kind", { KeyName = "kind", Edit = combo(1, "Kind", O.SWITCH_KINDS) } },
        { "Int", 3, "SwitchId", { KeyName = "switchid", Edit = fedit(2, "Switch ID (0..31)", 0, 31, "Int") } },
        { "Float", 2, "Timer", { KeyName = "timer", Edit = fedit(3, "Timer (steps, for Off after a while; under 5 = 5)",
            0, 3600) } } },
    gsa1_obj_switch_rings = { SWITCH_ID(1, 31),
        { "Float", 2, "XLength", { KeyName = "xlength", Edit = fedit(2, "X length (game units)", 0, 1000) } },
        { "Float", 3, "YLength", { KeyName = "ylength", Edit = fedit(3, "Y length (game units)", 0, 1000) } },
        { "Float", 4, "RingInterval", { KeyName = "ringinterval",
            Edit = fedit(4, "Ring interval (game units; the game adds 20)", -18, 1000) } } },
    gsa1_obj_switch_rings_v = { SWITCH_ID(1, 31),
        { "Float", 2, "RLength", { KeyName = "rlength", Edit = fedit(2, "R length (game units)", 0, 1000) } },
        { "Float", 3, "YLength", { KeyName = "ylength", Edit = fedit(3, "Y length (game units)", 0, 1000) } },
        { "Float", 4, "RingInterval", { KeyName = "ringinterval",
            Edit = fedit(4, "Ring interval (game units; the game adds 20)", -18, 1000) } } },
    gsa1_obj_spikes = { { "Int", 2, "Orientation", { KeyName = "orientation", Edit = combo(1, "Orientation", {
            { value = 0, title = "Up" }, { value = 0x4000, title = "Turned a quarter (0x4000)" },
            { value = 0x8000, title = "Upside down (0x8000)" }, { value = 0xC000, title = "Turned three quarters (0xC000)" } }) } },
        { "Int", 3, "XNumber", { KeyName = "xnumber", Edit = fedit(2, "X number (spikes across)", 0, 16, "Int") } },
        { "Int", 4, "ZNumber", { KeyName = "znumber", Edit = fedit(3, "Z number (spikes deep)", 0, 16, "Int") } } },
    gsa1_obj_ironball = { { "Int", 2, "SpinSpeed", { KeyName = "spinspeed",
            Edit = fedit(1, "Rotation speed (the game's ROTATION Y SPEED word, 0..65535)", 0, 65535, "Int") } },
        { "Float", 2, "ArmLength", { KeyName = "armlength", Edit = fedit(2, "Arm length (the game keeps -5..50)", -100, 100) } },
        { "Float", 3, "YTravelRange", { KeyName = "ytravelrange", Edit = fedit(3, "Y travel range", -1000, 1000) } },
        { "Float", 4, "Packed", { KeyName = "packed", Edit = fedit(4,
            "Y travel speed x 1000 + chain x 100 + shadow x 10 + ball (the game's number)", -20000, 20000) } } },
    gsa1_obj_ironball_moving = { { "Int", 2, "GroundMove", { KeyName = "groundmove", Edit = combo(1, "Ground move", {
            { value = 0, title = "Off" }, { value = 1, title = "On (the game's =1 Ground Move)" } }) } },
        { "Float", 2, "YTravelRange", { KeyName = "ytravelrange", Edit = fedit(2, "Y travel range", 0, 1000) } },
        { "Float", 3, "YTravelSpeed", { KeyName = "ytravelspeed", Edit = fedit(3, "Y travel speed", 0, 1000) } } },
    gsa1_obj_rocket_h = ROCKET,
    gsa1_obj_rocket_v = ROCKET,
}

-- a raw word is a whole number
for _, r in ipairs(O.ROWS) do
    for _, w in pairs(r.words or {}) do w.int = true end
end

-- the lookups: O.ROW_BY_ID[id] = { rows of that id } (two for 2: the line and the circle), O.ROWS_BY_CLASS[class] = { rows of
-- that class } (two for a rocket: plain and armed), O.ROW_CLASSES = every row class once, in O.ROWS's order
O.ROW_BY_ID, O.ROWS_BY_CLASS, O.ROW_CLASSES = {}, {}, {}
for _, r in ipairs(O.ROWS) do
    O.ROW_BY_ID[r.id] = O.ROW_BY_ID[r.id] or {}
    table.insert(O.ROW_BY_ID[r.id], r)
    if not O.ROWS_BY_CLASS[r.class] then
        O.ROWS_BY_CLASS[r.class] = {}
        O.ROW_CLASSES[#O.ROW_CLASSES + 1] = r.class
    end
    table.insert(O.ROWS_BY_CLASS[r.class], r)
end
-- the 1.0 classes (rows 5 ..) join the rules' class table (O.BY_CLASS: O.Describe, O.Hull, O.CanSpawn, O.SpawnPlace);
-- O.CLASSES stays the five rings and boxes of the "Rings and Item Boxes" group
O.ROW_LIFT = { gsa1_vol_cube = 64, gsa1_vol_cylinder = 64, gsa1_vol_sphere = 64, gsa1_vol_wall = 0,
               gsa1_obj_spring_air = 96, gsa1_obj_jump_panel = 0, gsa1_obj_switch_rings = 32,
               gsa1_obj_switch_rings_v = 32, gsa1_obj_ironball = 160, gsa1_obj_ironball_moving = 64 }
for _, r in ipairs(O.ROWS) do
    if not r.own and not O.BY_CLASS[r.class] then
        O.BY_CLASS[r.class] = { class = r.class, title = r.title, type = r.lib, row = r, lift = O.ROW_LIFT[r.class] or 0,
                                category = r.category }
    end
end

-- the row of an entity (its class, and the flag that tells two rows of one class apart), or nil
function O.RowOf(ent)
    local cls = ent and ent.GetClass and ent:GetClass() or nil
    local rows = cls and O.ROWS_BY_CLASS[cls]
    if not rows then return nil end
    if #rows == 1 then return rows[1] end
    for _, r in ipairs(rows) do
        local f = r.flag
        if f then
            local get = ent["Get" .. f.var]
            if get and (get(ent) == true) == (f.value == true) then return r end
        end
    end
    return rows[1]
end

-- the row of a file line (its type and the value of a column the row fixes: the ring group's sz), or nil (an unknown id)
function O.RowFor(id, cols)
    local rows = O.ROW_BY_ID[tonumber(id) or -1]
    if not rows then return nil end
    for _, r in ipairs(rows) do
        local ok = true
        for k, v in pairs(r.fixed or {}) do
            if tonumber(cols and cols[k]) ~= v then ok = false end
        end
        if ok then return r end
    end
    return nil
end

-- a value against a column / word / key spec: true, or false with a plain sentence
function O.ValueOk(spec, v)
    if spec.bool then
        if v == true or v == false or v == 0 or v == 1 then return true end
        return false, "0 or 1"
    end
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return false, "a number" end
    local lo, hi = spec.lo or -math.huge, spec.hi or math.huge
    if v < lo or v > hi then return false, string.format("%s .. %s", tostring(lo), tostring(hi)) end
    if (spec.int or spec.values) and math.floor(v) ~= v then return false, "a whole number" end
    if spec.values then
        for _, a in ipairs(spec.values) do
            if a == v then return true end
        end
        local t = {}
        for _, a in ipairs(spec.values) do t[#t + 1] = tostring(a) end
        return false, "one of " .. table.concat(t, ", ")
    end
    return true
end

-- an entity's values as a row reads them: { sx, sy, sz, wx, wy, wz } (numbers; a column the row does not read: 0), and
-- the row; nil for an entity without a row
function O.RowValues(ent, row)
    row = row or O.RowOf(ent)
    if not row then return nil end
    local out = { sx = 0, sy = 0, sz = 0, wx = 0, wy = 0, wz = 0 }
    for k, v in pairs(row.fixed or {}) do out[k] = v end
    for _, k in ipairs({ "sx", "sy", "sz" }) do
        local c = row.cols and row.cols[k]
        local get = c and c.var and ent["Get" .. c.var]
        if get then
            local v = get(ent)
            if c.comp then v = type(v) ~= "number" and v and v[c.comp] or 0 end
            out[k] = tonumber(v) or c.default or 0
        end
    end
    for _, k in ipairs({ "wx", "wy", "wz" }) do
        local w = row.words and row.words[k]
        local get = w and ent["Get" .. w.var]
        if get then out[k] = math.floor(tonumber(get(ent)) or w.default or 0) end
    end
    return out, row
end

-- the module's opts of an entity (gsa1.SetAdd / SetUpdate's 9th / 7th argument, feature "objects" 4): its raw words and its
-- characters ({ wx =, wy =, wz =, kinds = }: only the words its row has), or nil when it has none of them
function O.RowOpts(ent, row, out)
    row = row or O.RowOf(ent)
    if not row then return nil end
    out = out or {}
    out.wx, out.wy, out.wz, out.kinds = nil, nil, nil, nil
    local any = false
    if row.words then
        local v = O.RowValues(ent, row)
        for k in pairs(row.words) do
            out[k] = v[k]
            any = true
        end
    end
    local kinds = ent.GetKinds and math.floor(tonumber(ent:GetKinds()) or 0) or 0
    if kinds ~= 0 and kinds ~= O.KINDS_ALL then
        out.kinds = kinds
        any = true
    end
    return any and out or nil
end

-- the class's NetworkVars from O.CLASS_VARS (entities/gsa1_base.lua's SetupDataTables; nothing for a class that makes its
-- own): true when it made any
function O.MakeRowVars(ent)
    local cls = ent.ClassName or (ent.GetClass and ent:GetClass()) or ent.GSA1Class
    local vars = cls and O.CLASS_VARS[cls]
    if not vars or not ent.NetworkVar then return false end
    for _, v in ipairs(vars) do
        ent:NetworkVar(v[1], v[2], v[3], v[4])
    end
    return #vars > 0
end

-- a row's default values { sx, sy, sz, wx, wy, wz } (the spawn-menu picture of its class: feat/cl_objicons.lua)
function O.RowDefaultValues(row)
    local out = { sx = 0, sy = 0, sz = 0, wx = 0, wy = 0, wz = 0 }
    for k, v in pairs(row and row.fixed or {}) do out[k] = v end
    for _, k in ipairs({ "sx", "sy", "sz" }) do
        local c = row and row.cols and row.cols[k]
        if c then out[k] = c.default or 0 end
    end
    for _, k in ipairs({ "wx", "wy", "wz" }) do
        local w = row and row.words and row.words[k]
        if w then out[k] = w.default or 0 end
    end
    return out
end

-- a new row entity's defaults (the server, before Spawn; a value the file or a paste gives wins later)
function O.RowDefaults(ent, row)
    row = row or O.RowOf(ent)
    if not row or row.own then return end
    local vec = nil
    for _, k in ipairs({ "sx", "sy", "sz" }) do
        local c = row.cols and row.cols[k]
        if c and c.var then
            if c.comp then
                vec = vec or Vector(0, 0, 0)
                vec[c.comp] = c.default or 0
            else
                local set = ent["Set" .. c.var]
                if set then set(ent, c.default or 0) end
            end
        end
    end
    if vec and row.cols.sx and ent["Set" .. row.cols.sx.var] then ent["Set" .. row.cols.sx.var](ent, vec) end
    for _, w in pairs(row.words or {}) do
        local set = ent["Set" .. w.var]
        if set then set(ent, w.default or 0) end
    end
    if row.flag and ent["Set" .. row.flag.var] then ent["Set" .. row.flag.var](ent, row.flag.value == true) end
end

-- [set 2, RS.10] how an object looks: "solid" (the real object's picture, or the game's own draw), "holo" (see-through:
-- a Shard Placement in Garry's Mod mode, gsa1_100_shards.md 2.2) or "hidden" (nothing: the invisible volumes; their
-- outline while editing is gsa1_set_markers')
function O.LookOf(ent)
    local cls = ent and ent.GetClass and ent:GetClass() or ""
    local c = O.BY_CLASS[cls]
    if c and c.row and c.row.volume then return "hidden" end
    if cls == "gsa1_shard_placement" then
        return (CLIENT and GSA1.Char ~= nil) and "hidden" or "holo"
    end
    return "solid"
end

-- the row classes of a spawn-tab category, in O.ROWS's order (feat/cl_spawntab.lua's groups)
function O.CategoryClasses(name)
    local out, seen = {}, {}
    for _, r in ipairs(O.ROWS) do
        if r.category == name and not r.own and not seen[r.class] then
            seen[r.class] = true
            out[#out + 1] = r.class
        end
    end
    return out
end

-- the pick hull of a row class (entity frame: x forward, y left, z up; HU). The game's local x is the entity's left, y
-- up, z forward (cl_objects.lua / objects.cpp record_matrix). The volumes: the game's shape around the place, (size + 10)
-- game units each way (READ func_8C02DD8E: CCL a, b, c = scl + 10; the box's half sizes, UNVERIFIED for the cylinder's
-- height); the rest: boxes around the game's model, editing aids only (UNVERIFIED against the models)
local U = 4
local function vbox(fx, ly, uz) return Vector(-fx, -ly, -uz), Vector(fx, ly, uz) end
function O.RowHull(cls, v)
    v = v or { sx = 0, sy = 0, sz = 0 }
    local function g(x) return math.max(1, (tonumber(x) or 0) + 10) * U end
    if cls == "gsa1_vol_cube" then return vbox(g(v.sz), g(v.sx), g(v.sy)) end
    if cls == "gsa1_vol_cylinder" then return vbox(g(v.sx), g(v.sx), g(v.sy)) end
    if cls == "gsa1_vol_sphere" then return vbox(g(v.sx), g(v.sx), g(v.sx)) end
    if cls == "gsa1_vol_wall" then return vbox(4, g(v.sx), g(v.sy)) end
    if cls == "gsa1_obj_spring" then return Vector(-24, -24, 0), Vector(24, 24, 28) end
    if cls == "gsa1_obj_spring_air" then return vbox(24, 24, 24) end
    if cls == "gsa1_obj_spring_wide" then
        local w = 24 * math.Clamp(tonumber(v.sx) or 1, 1, 16)
        return Vector(-24, -w, 0), Vector(24, w, 28)
    end
    if cls == "gsa1_obj_dash" then return Vector(-40, -24, 0), Vector(40, 24, 8) end
    if cls == "gsa1_obj_jump_panel" then return Vector(-28, -28, -4), Vector(28, 28, 16) end
    if cls == "gsa1_obj_checkpoint" then return Vector(-12, -48, 0), Vector(12, 48, 112) end
    if cls == "gsa1_obj_switch" then return Vector(-28, -28, 0), Vector(28, 28, 12) end
    if cls == "gsa1_obj_switch_rings" or cls == "gsa1_obj_switch_rings_v" then
        local l = 24 + U * math.max(math.abs(tonumber(v.sx) or 0), math.abs(tonumber(v.sy) or 0))
        return vbox(l, l, l)
    end
    if cls == "gsa1_obj_spikes" then
        local x = 20 * math.Clamp(math.floor(tonumber(v.sx) or 1), 1, 16)
        local z = 20 * math.Clamp(math.floor(tonumber(v.sz) or 1), 1, 16)
        return Vector(-z, -x, 0), Vector(z, x, 32)
    end
    if cls == "gsa1_obj_ironball" then
        local r = 24 + U * (math.Clamp(math.abs(tonumber(v.sx) or 0), 5, 50) + 10)
        return vbox(r, r, r)
    end
    if cls == "gsa1_obj_ironball_moving" then
        return Vector(-32, -32, -32), Vector(32, 32, 32 + U * math.Clamp(tonumber(v.sx) or 0, 0, 1000))
    end
    if cls == "gsa1_obj_rocket_h" or cls == "gsa1_obj_rocket_v" then return Vector(-32, -32, 0), Vector(32, 32, 80) end
    return vbox(24, 24, 24)
end
-- 0.9.5 (gsa1_095_plan.md 5.5, review R.10): a G-SA1 trigger box (GSA1Trigger: Board On / Off, a left board) carries
-- GSA1Object for the collision and interaction scanners but is not one of these objects
function O.IsObject(ent)
    return ent ~= nil and ent ~= NULL and type(ent) ~= "number" and ent.GSA1Object == true
        and ent.GSA1Trigger ~= true
end

-- the settings --------------------------------------------------------------------------------------------------------
-- client (GSA1.ConVar: nil on the server)
O.cv = O.cv or {}
local cv = O.cv
cv.on = GSA1.ConVar("gsa1_set", 1, "G-SA1 objects in your game: 1 = the G-SA1 objects on the map run in your "
    .. "character's world (the game's own rings, boxes, springs, panels and the rest); 0 = none (they are removed from your "
    .. "worlds)", 0, 1)
cv.draw = GSA1.ConVar("gsa1_set_draw", 1, "Draw the rings and item boxes (also in first person, whatever the Effects "
    .. "setting says); 0 = they still work, unseen", 0, 1)
cv.ring_window = GSA1.ConVar("gsa1_set_ring_window", O.RING_WINDOW_DEFAULT, "Rings the game handles at once around your "
    .. "character (each ring of a line or circle counts; the nearest first, then those in front of you)", 16,
    O.RING_WINDOW_MAX)
cv.box_window = GSA1.ConVar("gsa1_set_box_window", O.BOX_WINDOW_DEFAULT, "Item boxes the game handles at once around your "
    .. "character (the nearest first, then those in front of you)", 4, O.BOX_WINDOW_MAX)
-- 0.9.4b: the range and the screen width (objects2_plan.md section 7)
cv.range = GSA1.ConVar("gsa1_set_range", O.RANGE_DEFAULT, "How far away (HU) your character's game runs rings and item "
    .. "boxes: 1600 = the Dreamcast's own distance, up to 12000 (the game's far plane). Farther costs frame rate with many "
    .. "rings on screen", O.RANGE_GAME, O.RANGE_MAX)
cv.view_wide = GSA1.ConVar("gsa1_set_view_wide", 1, "Rings and boxes use your whole screen width (1) or the game's 4:3 "
    .. "view (0): only their drawing changes", 0, 1)
-- 0.9.4b: the pictures of the real objects (feat/cl_objview.lua) and the spawn-menu pictures (feat/cl_objicons.lua)
cv.view = GSA1.ConVar("gsa1_set_view", 1, "Show the real rings and item boxes (pictures from your disc) when you have no "
    .. "character; 0 = outlines", 0, 1)
cv.view_edit = GSA1.ConVar("gsa1_set_view_edit", 1, "With a character, show the rings and boxes your game is not running "
    .. "as pictures while you hold the Physics Gun or the Tool Gun", 0, 1)
cv.view_far = GSA1.ConVar("gsa1_set_view_far", 1, "While playing, show far rings and item boxes (beyond your game's "
    .. "distance) as pictures; they become the real ones as you get close", 0, 1)
cv.view_dist = GSA1.ConVar("gsa1_set_view_dist", O.VIEW_DIST_DEFAULT, "How far away (HU) the pictures of rings and item "
    .. "boxes are drawn", O.VIEW_DIST_MIN, O.VIEW_DIST_MAX)
cv.view_smooth = GSA1.ConVar("gsa1_set_view_smooth", 0, "Smooth the pictures to your frame rate (1) or turn them at the "
    .. "game's own 30 steps a second (0, the Dreamcast's)", 0, 1)
cv.icons = GSA1.ConVar("gsa1_set_icons", 1, "Spawn-menu pictures of the real objects, drawn from your disc (0 = "
    .. "G-SA1's own drawings)", 0, 1)
cv.icons_save = GSA1.ConVar("gsa1_set_icons_save", 1, "Keep the spawn-menu pictures in garrysmod/data/gsa1/icons so they "
    .. "show at once next time (they stay on your computer; G-SA1 never uploads or shares them)", 0, 1)
cv.icon_guard = GSA1.ConVar("gsa1_set_icon_guard", 1, "Keep the game's item icon list safe: 1 = when 20 item pictures "
    .. "are already on screen the next one is skipped (you still get the item); 0 = the game's own list, which breaking "
    .. "more than 20 boxes within about 2 seconds overruns", 0, 1)
cv.markers = GSA1.ConVar("gsa1_set_markers", 1, "Show the objects' outlines while you hold the Physics Gun or the Tool "
    .. "Gun (and, without a character, whenever the real objects' pictures are not shown)", 0, 1)
cv.debug = GSA1.ConVar("gsa1_set_debug", 0, "Show the objects' range around your character and a line with the records "
    .. "and events (debugging)", 0, 1)
-- 1.0.0-beta2 (plan 3.2 / 9, set 11.1: the third budget, libsa1's sa1_set_config.other_window; feature "objects" 4)
O.OTHER_WINDOW_MIN, O.OTHER_WINDOW_MAX, O.OTHER_WINDOW_DEFAULT = 8, 256, 64
cv.other_window = GSA1.ConVar("gsa1_set_other_window", O.OTHER_WINDOW_DEFAULT, "Other objects the game handles at once "
    .. "around your character (springs, panels, invisible walls, checkpoints, hazards, rockets: the nearest first; spikes "
    .. "and iron balls count more)", O.OTHER_WINDOW_MIN, O.OTHER_WINDOW_MAX)
O.ROWS_FEATURE = 4               -- the module's feature "objects" version with the SET catalogue (types 5 ..)
-- review R.15: GSA1.ConVar makes no userinfo ConVar (the server reads this one when you place a box) and takes only
-- gsa1_ names (the sandbox limit is sbox_max<name>): both made here and listed in GSA1.CONVARS by hand
if CLIENT then
    cv.box_content = CreateClientConVar("gsa1_set_box_content", tostring(O.DEFAULT_CONTENTS), true, true,
        "What a new item box you place holds: 0 Speed Shoes, 1 Invincibility, 2 5 Rings, 3 10 Rings, 4 Random Rings, "
        .. "5 Barrier, 6 Extra Life, 7 Bomb, 8 Magnetic Barrier", 0, 8)
end
GSA1.CONVARS = GSA1.CONVARS or {}
GSA1.CONVARS.gsa1_set_box_content = { cv = cv.box_content, default = tostring(O.DEFAULT_CONTENTS),
    help = "What a new item box you place holds (0..8)", min = 0, max = 8, server = false, userinfo = true }
-- server (replicated, archived: both realms)
cv.sv_on = GSA1.ConVar("gsa1_sv_set", 1, "G-SA1 objects on this server: 1 = players can place rings and item boxes and "
    .. "take them; 0 = no new ones, and nothing is taken", 0, 1, { server = true })
cv.sv_respawn = GSA1.ConVar("gsa1_sv_set_respawn", 0, "Respawn after (seconds) for newly placed G-SA1 objects: a taken "
    .. "ring or broken box comes back after this long (0 = never, the game's rule; not the game's own behaviour, a host "
    .. "option)", 0, 3600, { server = true })
cv.sv_slack = GSA1.ConVar("gsa1_sv_set_reach_slack", 128, "Allowed distance slack (Hammer units) when the server checks "
    .. "where a character took a ring or broke a box against where it was (network lag)", 0, 2048, { server = true })
local LIMIT_FLAGS = bit.bor(FCVAR_ARCHIVE or 128, FCVAR_NOTIFY or 256, FCVAR_REPLICATED or 8192)
cv.sv_limit = GetConVar("sbox_maxgsa1_objects") or CreateConVar("sbox_maxgsa1_objects", "1000", LIMIT_FLAGS,
    "Most G-SA1 objects (rings, ring lines and circles, item boxes) one player may place", 0, 100000)
GSA1.CONVARS.sbox_maxgsa1_objects = { cv = cv.sv_limit, default = "1000", help = "Most G-SA1 objects per player",
    min = 0, max = 100000, server = true }

-- the cleanup (Utilities > Cleanup > G-SA1 objects) and the limit's text ------------------------------------------------
if cleanup and cleanup.Register then cleanup.Register("gsa1_objects") end
if CLIENT and language and language.Add then
    language.Add("Cleanup_gsa1_objects", "G-SA1 objects")
    language.Add("Cleaned_gsa1_objects", "Cleaned up the G-SA1 objects")
    language.Add("SBoxLimit_gsa1_objects", "You have reached the G-SA1 objects limit!")
    for _, c in ipairs(O.CLASSES) do language.Add(c.class, "G-SA1 " .. c.title) end
    for _, r in ipairs(O.ROWS) do
        if not r.own and r.id == (O.ROWS_BY_CLASS[r.class][1] or r).id then language.Add(r.class, "G-SA1 " .. r.title) end
    end
end

-- the layout ------------------------------------------------------------------------------------------------------------
-- an entity's shared description: type, shape, count, size (HU), contents (accessors may be missing: the class defaults)
function O.Describe(ent)
    local c = O.BY_CLASS[ent.GetClass and ent:GetClass() or ""] or {}
    local d = { class = c.class, type = c.type, shape = c.shape or 0, count = 1, size = 0, contents = O.DEFAULT_CONTENTS }
    if c.count then
        d.count = math.Clamp(math.floor(tonumber(ent.GetCount and ent:GetCount()) or c.count[3]), c.count[1], c.count[2])
    end
    if c.size then
        local getter = c.shape == 1 and ent.GetRadius or ent.GetSpacing
        d.size = math.Clamp(tonumber(getter and getter(ent)) or c.size[3], c.size[1], c.size[2])
    end
    if c.contents then
        d.contents = math.Clamp(math.floor(tonumber(ent.GetContents and ent:GetContents()) or O.DEFAULT_CONTENTS), 0, 8)
    end
    -- 1.0.0-beta2: a row class (O.ROWS): its row (the rocket's by its Armed box), the values as the row reads them
    if c.row then
        local v, row = O.RowValues(ent)
        d.row, d.vals = row or c.row, v or { sx = 0, sy = 0, sz = 0, wx = 0, wy = 0, wz = 0 }
        d.type = d.row.lib or c.type
    end
    return d
end

-- a Ring circle of `count` rings as game records (the module's objects.cpp circle_split): n rings per record (the
-- largest of 7..1 that divides count: a game circle record has a bit for 7 rings at most) and m = count / n records
function O.CircleSplit(count)
    count = math.max(1, math.floor(tonumber(count) or 1))
    for n = O.CIRCLE_GROUP, 1, -1 do
        if count % n == 0 then return n, count / n end
    end
    return 1, count
end

-- how many records the game gets for d (a line: one per 8 rings; a circle: m)
function O.RecordCount(d)
    if d.type ~= O.TYPE.O_GRING then return 1 end
    if d.shape == 1 then
        local _, m = O.CircleSplit(d.count)
        return m
    end
    return math.floor((d.count + O.LINE_GROUP - 1) / O.LINE_GROUP)
end

-- the user bits of record k's rings (a line record of k rings: bits 0 .. k-1; a circle record of n rings: bits 1 .. n)
function O.RecordMask(d, k)
    if d.type ~= O.TYPE.O_GRING or k < 0 then return 0 end
    if d.shape == 1 then
        local n, m = O.CircleSplit(d.count)
        if k >= m then return 0 end
        return bit.band(bit.lshift(1, n + 1) - 2, 0xFF)
    end
    local n = math.min(O.LINE_GROUP, d.count - O.LINE_GROUP * k)
    if n <= 0 then return 0 end
    return bit.lshift(1, n) - 1
end

-- the shared state of a ring group (its rings taken, per record): two hex digits per record - record k at characters
-- 2k + 1 .. 2k + 2 - in the entity's String NetworkVar TakenBits; missing digits are 0, trailing zero records are left
-- out (an empty string: nothing taken)
function O.BitsGet(s, k)
    if type(s) ~= "string" or k < 0 then return 0 end
    return bit.band(tonumber(string.sub(s, 2 * k + 1, 2 * k + 2), 16) or 0, 0xFF)
end

function O.BitsSet(s, k, v)
    s = type(s) == "string" and s or ""
    local n = math.max(math.floor(#s / 2), k + 1)
    local parts = {}
    for j = 0, n - 1 do
        parts[j + 1] = string.format("%02X", j == k and bit.band(tonumber(v) or 0, 0xFF) or O.BitsGet(s, j))
    end
    local out = table.concat(parts)
    while #out >= 2 and string.sub(out, -2) == "00" do out = string.sub(out, 1, -3) end
    return out
end

-- record k's bits of an entity (its TakenBits; an entity without them: 0)
function O.BitsOf(ent, k)
    local get = ent and ent.GetTakenBits
    return get and O.BitsGet(get(ent), k) or 0
end

-- where the game puts the rings (host space; the module's objects.cpp ring_positions, the game's func_8C087EEE /
-- func_8C088000): { {record, bit, place, pos}, ... }; a RING: its own place. pos / ang: the entity's
function O.RingPositions(d, pos, ang)
    local out = {}
    if d.type == O.TYPE.RING then
        out[1] = { record = 0, bit = 0, place = 0, pos = Vector(pos) }
        return out
    end
    if d.type ~= O.TYPE.O_GRING then return out end
    local fwd = ang:Forward()
    local left = -ang:Right()
    local s = d.size
    if d.shape == 1 then
        -- record k's ring i (bit 1 << i) on the place (i * m + k) mod count, place p at p * 360 / count degrees from the
        -- entity's forward towards its left (func_8C088000 on the record turned by k * 360 / count)
        local n, m = O.CircleSplit(d.count)
        for k = 0, m - 1 do
            for i = 1, n do
                local place = (i * m + k) % d.count
                local a = math.rad(place * 360 / d.count)
                local p = Vector(pos)
                p:Add(fwd * (s * math.cos(a)))
                p:Add(left * (s * math.sin(a)))
                out[#out + 1] = { record = k, bit = bit.lshift(1, i), place = place, pos = p }
            end
        end
        return out
    end
    local groups = O.RecordCount(d)
    for g = 0, groups - 1 do
        local k = math.min(O.LINE_GROUP, d.count - O.LINE_GROUP * g)
        local centre = O.LINE_GROUP * g + math.floor((k - 1) / 2)
        for i = 0, k - 1 do
            local rel = (i % 2 == 1) and (i + 1) / 2 or -(i / 2)
            local place = centre + rel
            local p = Vector(pos)
            p:Add(fwd * (s * (place - (d.count - 1) / 2)))
            out[#out + 1] = { record = g, bit = bit.lshift(1, i), place = place, pos = p }
        end
    end
    return out
end

-- THE PICK HULL (0.9.4.1; the owner on 0.9.4: "selecting any object in the Context menu (C Key) is very difficult.
-- Nothing can be moved after being added."). 0.9.4 made a frozen physics box of the hull, then SOLID_VPHYSICS; the
-- likely cause (UNVERIFIED, not measurable offline): Garry's Mod traces such an entity against its MODEL's collision
-- (models/hunter/blocks/cube025x025x025, 12 HU at the centre; the client had no physics object at all), so a line or
-- circle could only be picked at its middle, and nothing made a trace hit the rest of it. Now, for every
-- object (entities/gsa1_base.lua, sv_objects.lua O.ApplyHull, cl_objects.lua):
--   * the hull is the WHOLE object in the entity's frame (x forward, y left, z up: a line's full length, a circle's
--     diameter, a box's size; rings padded to 24 HU around each ring) - O.Hull;
--   * SOLID_OBB with these collision bounds (both realms: the collision bounds and the solid type are networked) and
--     Entity:EnableCustomCollisions (FSOLID_CUSTOMRAYTEST | FSOLID_CUSTOMBOXTEST), so the engine asks ENT:TestCollision
--     for every trace that reaches the box (the GMod wiki, ENTITY:TestCollision: "must have Entity:EnableCustomCollisions
--     enabled ... should have SOLID_OBB or SOLID_VPHYSICS ... collision bounds set accordingly"; the pattern of GMod's own
--     lua/entities/widget_base.lua: COLLISION_GROUP_WORLD, EnableCustomCollisions, a TestCollision that answers rays and
--     returns nothing for hull traces);
--   * TestCollision (O.PickTrace) answers only RAYS that start at the shoot position of a player holding the Physics Gun
--     or the Tool Gun (O.PICK_WEAPONS), or any client ray while the context menu (C) is open: the physgun's, the tool
--     gun's and the context menu's own traces hit the hull exactly (O.RayHull, the oriented box), bullets and every other
--     trace pass through; HULL traces (isbox: player and NPC movement) never hit it, so players walk through;
--   * COLLISION_GROUP_WORLD ("Doesn't collide with players/props", what the sandbox's "Disable Collisions" sets) for the
--     physics object: props and NPCs do not bump into it, the world still holds it while it is carried;
--   * a physics box (server, PhysicsInitBox: the Physics Gun moves physics objects) of the hull, at most O.PHYS_MAX from
--     the centre on each axis, frozen and without gravity; ENT:PhysgunPickup (the sandbox's GM:PhysgunPickup asks it)
--     allows the Physics Gun; GM:OnPhysgunPickup marks it held and lets it move; GM:PhysgunDrop freezes it again where it
--     was dropped and raises Moved (the clients move the game's object at once); a frozen box is frozen again within
--     0.1 s whatever unfroze it (the Physics Gun's reload, the duplicator);
--   * no custom collision check (Entity:SetCustomCollisionCheck + GM:ShouldCollide): that hook decides pairs of entities
--     (physics, movement), not which ray hits the hull, and the wiki warns it "can cause all physics to break"; the
--     collision group and TestCollision already give both halves;
--   * the context menu leaves out the properties that make no sense on a place in the game (O.NO_PROPERTIES: "Enable
--     Collisions" would make the hull solid for players again, gravity, drive, ignite, ...).
-- Only the owner can confirm in game (UNVERIFIED offline): that Garry's Mod's Physics Gun grabs a SOLID_OBB entity with a
-- physics box through a TestCollision hit, the context menu's halo / menu on the hull, and that nothing else (an
-- addon's traces from a player holding the Physics Gun) is bothered by the hull.
O.PICK_PAD = 8                       -- HU added around a ring's 16 (a ring is small to aim at)
O.PICK_WEAPONS = { weapon_physgun = true, gmod_tool = true }
O.PICK_START = 72                    -- HU: a ray starting this close to an editing player's shoot position is his
O.PHYS_MAX = 2048                    -- HU: the physics box's half size at most (a line of 128 rings 400 HU apart is
                                     -- 50,800 HU long: the traces use the whole hull, the physics a part of it)

-- the entity's box (local): the whole object (see above)
function O.Hull(d)
    local c = O.BY_CLASS[d.class or ""] or {}
    if c.mins then return Vector(c.mins), Vector(c.maxs) end
    if c.row then return O.RowHull(c.class, d.vals) end        -- (1.0.0-beta2: the row classes)
    local r = (c.ring or 16) + O.PICK_PAD
    if d.type == O.TYPE.O_GRING and d.shape == 0 then
        local half = d.size * (d.count - 1) / 2 + r
        return Vector(-half, -r, -r), Vector(half, r, r)
    elseif d.type == O.TYPE.O_GRING then
        local e = d.size + r
        return Vector(-e, -e, -r), Vector(e, e, r)
    end
    return Vector(-r, -r, -r), Vector(r, r, r)
end

-- the physics box of a hull (at most O.PHYS_MAX from the centre on each axis)
function O.PhysBox(mins, maxs)
    local L = O.PHYS_MAX
    return Vector(math.max(mins.x, -L), math.max(mins.y, -L), math.max(mins.z, -L)),
        Vector(math.min(maxs.x, L), math.min(maxs.y, L), math.min(maxs.z, L))
end

-- the hull as the entity's collision (both realms: the server's is networked, a client sets the same at once): SOLID_OBB
-- with the hull as its collision bounds and custom collisions (gsa1_base.lua TestCollision)
function O.ApplyPickShape(ent, mins, maxs)
    if not mins then mins, maxs = O.Hull(O.Describe(ent)) end
    if ent.SetSolid then ent:SetSolid(SOLID_OBB or 3) end
    if ent.SetCollisionBounds then ent:SetCollisionBounds(mins, maxs) end
    if ent.EnableCustomCollisions then ent:EnableCustomCollisions(true) end
end

-- a trace starting at `start` is an editing one: from the shoot position of a player holding the Physics Gun or the
-- Tool Gun, or (client) any while the context menu is open
function O.EditorRay(start)
    if not start then return false end
    if CLIENT and g_ContextMenu and g_ContextMenu.IsVisible and g_ContextMenu:IsVisible() then return true end
    local list = (player and player.GetAll) and player.GetAll() or {}
    if CLIENT and LocalPlayer then list = { LocalPlayer(), unpack(list) } end
    local lim = O.PICK_START * O.PICK_START
    for _, ply in ipairs(list) do
        if IsValid(ply) and ply.GetActiveWeapon then
            local w = ply:GetActiveWeapon()
            if IsValid(w) and O.PICK_WEAPONS[w:GetClass()] then
                local sp = (ply.GetShootPos and ply:GetShootPos()) or (ply.EyePos and ply:EyePos())
                if sp then
                    local dx, dy, dz = start.x - sp.x, start.y - sp.y, start.z - sp.z
                    if dx * dx + dy * dy + dz * dz <= lim then return true end
                end
            end
        end
    end
    return false
end

-- a ray (start, start + delta) against the entity's oriented hull (its collision bounds in its own frame): the trace
-- result GMod takes from TestCollision ({HitPos, Fraction, Normal}), or nil (a miss, or a ray starting inside)
function O.RayHull(ent, start, delta)
    local mins, maxs = ent:OBBMins(), ent:OBBMaxs()
    local pos, ang = ent:GetPos(), ent:GetAngles()
    local f, r, u = ang:Forward(), ang:Right(), ang:Up()
    local axes = { f, -r, u }
    local rel = start - pos
    local o = { rel:Dot(f), -rel:Dot(r), rel:Dot(u) }
    local dv = { delta:Dot(f), -delta:Dot(r), delta:Dot(u) }
    local lo, hi = { mins.x, mins.y, mins.z }, { maxs.x, maxs.y, maxs.z }
    local t0, t1, axis, sign = 0, 1, nil, 0
    for i = 1, 3 do
        if math.abs(dv[i]) < 1e-9 then
            if o[i] < lo[i] or o[i] > hi[i] then return nil end
        else
            local a, b, sg = (lo[i] - o[i]) / dv[i], (hi[i] - o[i]) / dv[i], -1
            if a > b then a, b, sg = b, a, 1 end
            if a > t0 then t0, axis, sign = a, i, sg end
            if b < t1 then t1 = b end
            if t0 > t1 then return nil end
        end
    end
    if not axis then return nil end
    return { HitPos = start + delta * t0, Fraction = t0, Normal = axes[axis] * sign }
end

-- ENT:TestCollision's answer: the hull for an editing ray, nothing for anything else (hull traces included)
function O.PickTrace(ent, start, delta, isbox)
    if isbox or not O.EditorRay(start) then return nil end
    return O.RayHull(ent, start, delta)
end

-- may ply pick ent with the Physics Gun (ENT:PhysgunPickup; the sandbox has checked persistence before)
function O.MayPick(ply, ent)
    return O.IsObject(ent)
end

-- the context menu's properties that make no sense on a G-SA1 object (the gamemode's CanProperty)
O.NO_PROPERTIES = { collision = true, gravity = true, drive = true, keepupright = true, ignite = true, extinguish = true,
                    statue = true, bonemanipulate = true, skin = true, bodygroups = true }
if hook and hook.Add then
    hook.Add("CanProperty", "gsa1_objects", function(ply, property, ent)
        if O.NO_PROPERTIES[property] and O.IsObject(ent) then return false end
    end)
end

-- where a new entity goes for a trace and a player: position, angles (yaw = the player's; the ground box upright, its
-- base AT the surface; the others lifted along the surface's normal)
function O.SpawnPlace(class, tr, yaw)
    local c = O.BY_CLASS[class] or {}
    local pos = Vector(tr.HitPos)
    local lift = c.lift or 0
    if c.type == O.TYPE.ITEMBOX then
        pos.z = pos.z + 0.5
    elseif tr.HitNormal then
        pos:Add(tr.HitNormal * lift)
    end
    return pos, Angle(0, math.NormalizeAngle(tonumber(yaw) or 0), 0)
end

-- the server's check of a report ---------------------------------------------------------------------------------------
O.AGE_ERROR = 0.3        -- s: how far the report's age may be off (the client's frame, the network's jitter)
O.GROUP_LAG = 0.5        -- s: a group's ring is taken this long at most before the touch its bits come with (the ring's
                         -- 16-step sparkle + 2: measured 18 steps, feat_objects_binding_test; 0.5 s with a margin)
O.MAX_AGE = 2.0          -- s: older reports are not believed
O.SPEED_CAP = 6000       -- HU/s: the fastest a character goes (Light Speed Dash) - the speed slack's ceiling
O.REACH = {              -- HU (gsa1_094_items.md 5.2, review R.3)
    ring_body = 64,      -- a ring touches the character's collision
    box_body = 80,       -- a box broken by the body (Big: 62 HU measured)
    projectile = 80,     -- the attacker (E-102's shot) near the box ...
    projectile_char = 1040,   -- ... and the character within its lock-on reach (250 units)
    unknown = 80,        -- no touch seen: the object's place
    unknown_far = 1040,  -- ... E-102 and Big
    magnet = 320,        -- the Magnetic Barrier pulls a ring from 50 units (200 HU); libsa1's set_test 'magnet' measured a
                         -- pulled ring caught 275 HU from its place while the character ran away (0.9.4 verifier): + margin
    magnet_att = 64,     -- the pulled ring (the attacker) at the touch
    switch_body = 80,    -- 1.0.0-beta2: a switch pressed by standing on it (the game: within 7 units of its centre, 28 HU)
}

local function vdist(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
O.Dist = vdist

-- distance from p to the segment a..b (tables or Vectors with x, y, z)
local function seg_dist(p, a, b)
    local abx, aby, abz = b.x - a.x, b.y - a.y, b.z - a.z
    local l2 = abx * abx + aby * aby + abz * abz
    local t = 0
    if l2 > 1e-9 then
        t = math.Clamp(((p.x - a.x) * abx + (p.y - a.y) * aby + (p.z - a.z) * abz) / l2, 0, 1)
    end
    local dx, dy, dz = p.x - (a.x + abx * t), p.y - (a.y + aby * t), p.z - (a.z + abz * t)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- the character's path (hist: { {t, x, y, z}, ... } oldest first) around time t (+- err): the shortest distance from p to
-- it, and the speed there. Outside the history the nearest end counts, with speed x the time beyond it added
function O.PathDistance(hist, t, p, err)
    local n = #hist
    if n == 0 then return math.huge, 0 end
    err = err or O.AGE_ERROR
    local lo, hi = t - err, t + err
    local function at(time)
        if time <= hist[1].t then return hist[1] end
        if time >= hist[n].t then return hist[n] end
        for i = 2, n do
            local b = hist[i]
            if b.t >= time then
                local a = hist[i - 1]
                local f = (b.t > a.t) and (time - a.t) / (b.t - a.t) or 0
                return { t = time, x = a.x + (b.x - a.x) * f, y = a.y + (b.y - a.y) * f, z = a.z + (b.z - a.z) * f }
            end
        end
        return hist[n]
    end
    local pts = { at(lo) }
    for i = 1, n do
        if hist[i].t > lo and hist[i].t < hi then pts[#pts + 1] = hist[i] end
    end
    pts[#pts + 1] = at(hi)
    local best = math.huge
    if #pts == 1 then best = vdist(p, pts[1]) end
    for i = 2, #pts do best = math.min(best, seg_dist(p, pts[i - 1], pts[i])) end
    -- the speed near t (the samples around it)
    local speed = 0
    for i = 2, n do
        local a, b = hist[i - 1], hist[i]
        if b.t > a.t and b.t >= lo - 0.5 and a.t <= hi + 0.5 then
            speed = math.max(speed, vdist(a, b) / (b.t - a.t))
        end
    end
    speed = math.min(speed, O.SPEED_CAP)
    -- a report from beyond the history's ends (just spawned, or the packets came late): the time beyond, at that speed
    local beyond = math.max(0, hist[1].t - hi, lo - hist[n].t)
    return best, speed, beyond
end

-- the report e (kind, index, bits, age, pos = the touch, cause, att = the attacker) about object obj ({type, pos, d
-- (O.Describe), state, broken, bits = {[record] = its bits}, rings = O.RingPositions}) from a character of kind ckind with
-- path hist (hist.synthetic: single player's stand-in of one point),
-- received at `now` with the slack (HU). Returns ok, why (a plain sentence when not), the bits it adds (USERBITS)
function O.CheckEvent(e, obj, hist, now, slack, ckind)
    local T, EV, C = O.TYPE, O.EV, O.CAUSE
    local kind, typ = e.kind, obj.type
    local age = tonumber(e.age) or -1
    if not (age >= 0 and age <= O.MAX_AGE) then return false, string.format("a report %.2f s old", age) end
    local targets, add, added = {}, 0, {}
    if kind == EV.GONE then
        if typ ~= T.RING and typ ~= T.ITEMBOX_AIR then return false, "this object is never taken whole" end
        if (obj.state or 1) == 0 then return false, "it was taken already" end
        targets[1] = obj.pos
    elseif kind == EV.BROKEN then
        if typ ~= T.ITEMBOX then return false, "only an item box on the ground breaks" end
        if obj.broken then return false, "it was broken already" end
        targets[1] = obj.pos
    elseif kind == EV.TOGGLE then
        -- 1.0.0-beta2: a switch pressed (on or off: e.bits 1 / 0); the touch near the switch as a box's
        if typ ~= T.O_SWITCH then return false, "only a switch is pressed" end
        targets[1] = obj.pos
    elseif kind == EV.USERBITS then
        if typ ~= T.O_GRING then return false, "only a ring line or circle has rings of its own" end
        local k = tonumber(e.index) or -1
        if k < 0 or k >= O.RecordCount(obj.d) then return false, "no such part of the ring group" end
        local mask = O.RecordMask(obj.d, k)
        local have = (obj.bits and obj.bits[k]) or 0
        add = bit.band(tonumber(e.bits) or 0, bit.bnot(have))
        if add == 0 then return false, "no ring that was not taken already" end
        if bit.band(add, bit.bnot(mask)) ~= 0 then return false, "a ring the group does not have" end
        -- 0.9.4.1: the touch a USERBITS event carries is the record's LAST touched ring (libsa1 freezes its latch when a
        -- ring of the group is taken), the bits it adds belong to rings taken up to ~18 steps earlier (a ring's bit
        -- comes after its sparkle): at a run up to ~180 HU from them (the owner's 0.9.4 refusals, 67-226 HU). The touch
        -- is checked against EVERY ring of the record; each added ring against the path before the touch (below)
        for _, r in ipairs(obj.rings or {}) do
            if r.record == k then
                targets[#targets + 1] = r.pos
                if bit.band(r.bit, add) ~= 0 then added[#added + 1] = r.pos end
            end
        end
        if #added == 0 then return false, "no ring of the group there" end
    else
        return false, "not a report the server takes"
    end
    -- the reach per cause: the nearest of the object's places that changed
    local touch, att = e.pos, e.att or e.pos
    local function nearest(p)
        local best = math.huge
        for _, q in ipairs(targets) do best = math.min(best, vdist(p, q)) end
        return best
    end
    local rings = typ == T.RING or typ == T.O_GRING
    local far = ckind == O.KIND_GAMMA or ckind == O.KIND_BIG
    local cause = tonumber(e.cause) or C.UNKNOWN
    local R = O.REACH
    local path_extra = 0             -- UNKNOWN: the touch is the object's place; the path must pass within the reach
    if cause == C.BODY then
        local reach = rings and R.ring_body or (kind == EV.TOGGLE and R.switch_body) or R.box_body
        if nearest(touch) > reach then
            return false, string.format("the touch was %.0f units from it (at most %d)", nearest(touch), reach)
        end
    elseif cause == C.MAGNET and rings then
        if nearest(touch) > R.magnet then
            return false, string.format("a pulled ring %.0f units away (at most %d)", nearest(touch), R.magnet)
        end
        if vdist(att, touch) > R.magnet_att then
            return false, string.format("the pulled ring %.0f units from the character (at most %d)", vdist(att, touch),
                R.magnet_att)
        end
    elseif cause == C.PROJECTILE then
        if nearest(att) > R.projectile then
            return false, string.format("the shot was %.0f units from it (at most %d)", nearest(att), R.projectile)
        end
        if nearest(touch) > R.projectile_char then
            return false, string.format("the shooter was %.0f units from it (at most %d)", nearest(touch),
                R.projectile_char)
        end
    else
        -- no touch seen (libsa1 gives the object's place): the character's path within the reach of the object
        path_extra = far and R.unknown_far or R.unknown
        touch = added[1] or targets[1]
    end
    -- the touch against the character's own path at the report's age (never the player's position now)
    local d, speed, beyond = O.PathDistance(hist or {}, now - age, touch, O.AGE_ERROR)
    if d == math.huge then return false, "the server has no position of this character yet" end
    local allowed = (tonumber(slack) or 128) + path_extra + speed * (beyond or 0)
    if d > allowed then
        return false, string.format("the character was %.0f units from that place then (at most %.0f)", d, allowed)
    end
    -- a ring group's added rings: each on the character's path within GROUP_LAG before the touch (a ring is taken by
    -- touching it; a pulled one from the Magnetic Barrier's reach). Not with the stand-in path of single player
    if kind == EV.USERBITS and not (hist and hist.synthetic) then
        local reach = cause == C.MAGNET and R.magnet or (cause == C.UNKNOWN and path_extra) or R.ring_body
        local mid, half = now - age - O.GROUP_LAG / 2, O.GROUP_LAG / 2 + O.AGE_ERROR
        for _, q in ipairs(added) do
            local d2, sp2, beyond2 = O.PathDistance(hist or {}, mid, q, half)
            local allowed2 = (tonumber(slack) or 128) + reach + sp2 * (beyond2 or 0)
            if d2 > allowed2 then
                return false, string.format("the character passed %.0f units from a ring it took (at most %.0f)", d2,
                    allowed2)
            end
        end
    end
    return true, nil, add
end

-- the character kinds of the "Characters" menu (SA1_CHAR_* 0 .. 8; the titles of sh_config.lua's GSA1.CHARACTERS, one per
-- kind: the first entry of each)
O.KIND_FALLBACK = { [0] = "Sonic", [1] = "Dr. Eggman", [2] = "Tails", [3] = "Knuckles", [4] = "Tikal", [5] = "Amy",
                    [6] = "E-102 Gamma", [7] = "Big", [8] = "Super Sonic" }
function O.KindChoices()
    local out = {}
    for k = 0, 8 do
        local title = O.KIND_FALLBACK[k]
        for _, c in ipairs(GSA1.CHARACTERS or {}) do
            if c.kind == k and not c.form and not c.secret then
                title = c.title or title
                break
            end
        end
        out[#out + 1] = { kind = k, title = title }
    end
    return out
end

-- the context menu (properties: both realms) ----------------------------------------------------------------------------
if properties and properties.Add then
    properties.Add("gsa1_contents", {
        MenuLabel = "Contents",
        Order = 600,
        MenuIcon = "icon16/box.png",
        Filter = function(self, ent, ply)
            if not O.IsObject(ent) or not ent.GetContents then return false end
            if gamemode and gamemode.Call and not gamemode.Call("CanProperty", ply, "gsa1_contents", ent) then return false end
            return true
        end,
        MenuOpen = function(self, option, ent, tr)
            local sub = option:AddSubMenu()
            for _, c in ipairs(O.CONTENTS) do
                local opt = sub:AddOption(c.title)
                if opt.SetRadio then opt:SetRadio(true) end
                if opt.SetChecked then opt:SetChecked(ent:GetContents() == c.value) end
                if opt.SetIsCheckable then opt:SetIsCheckable(true) end
                opt.OnChecked = function(s, checked) if checked then self:SetContents(ent, c.value) end end
            end
        end,
        Action = function(self, ent) end,
        SetContents = function(self, ent, v)
            self:MsgStart()
            net.WriteEntity(ent)
            net.WriteUInt(v, 4)
            self:MsgEnd()
        end,
        Receive = function(self, length, ply)
            local ent = net.ReadEntity()
            local v = net.ReadUInt(4)
            if not properties.CanBeTargeted(ent, ply) or not self:Filter(ent, ply) then return end
            if v > 8 then return end
            ent:SetContents(v)
        end,
    })
    -- 1.0.0-beta2 (plan 3.4, set 3.5): "Characters": which characters' worlds run the object (the NetworkVar Kinds, a mask
    -- of 1 << SA1_CHAR_*; 0 = all, the default). One tick per character kind; all ticked = 0
    properties.Add("gsa1_kinds", {
        MenuLabel = "Characters",
        Order = 602,
        MenuIcon = "icon16/group.png",
        Filter = function(self, ent, ply)
            if not O.IsObject(ent) or not ent.GetKinds then return false end
            if gamemode and gamemode.Call and not gamemode.Call("CanProperty", ply, "gsa1_kinds", ent) then return false end
            return true
        end,
        MenuOpen = function(self, option, ent, tr)
            local sub = option:AddSubMenu()
            local mask = math.floor(tonumber(ent:GetKinds()) or 0)
            if mask == 0 then mask = O.KINDS_ALL end
            local all = sub:AddOption("Every character")
            if all.SetChecked then all:SetChecked(mask == O.KINDS_ALL) end
            if all.SetIsCheckable then all:SetIsCheckable(true) end
            all.OnChecked = function(s, checked) if checked then self:SetKinds(ent, 0) end end
            for _, k in ipairs(O.KindChoices()) do
                local opt = sub:AddOption(k.title)
                if opt.SetIsCheckable then opt:SetIsCheckable(true) end
                if opt.SetChecked then opt:SetChecked(bit.band(mask, bit.lshift(1, k.kind)) ~= 0) end
                opt.OnChecked = function(s, checked)
                    local m = math.floor(tonumber(ent:GetKinds()) or 0)
                    if m == 0 then m = O.KINDS_ALL end
                    m = checked and bit.bor(m, bit.lshift(1, k.kind)) or bit.band(m, bit.bnot(bit.lshift(1, k.kind)))
                    if m == O.KINDS_ALL then m = 0 end
                    self:SetKinds(ent, m)
                end
            end
        end,
        Action = function(self, ent) end,
        SetKinds = function(self, ent, v)
            self:MsgStart()
            net.WriteEntity(ent)
            net.WriteUInt(v, 9)
            self:MsgEnd()
        end,
        Receive = function(self, length, ply)
            local ent = net.ReadEntity()
            local v = net.ReadUInt(9)
            if not properties.CanBeTargeted(ent, ply) or not self:Filter(ent, ply) then return end
            ent:SetKinds(v)
        end,
    })
    properties.Add("gsa1_respawn", {
        MenuLabel = "Respawn now",
        Order = 601,
        MenuIcon = "icon16/arrow_refresh.png",
        Filter = function(self, ent, ply)
            if not O.IsObject(ent) then return false end
            if gamemode and gamemode.Call and not gamemode.Call("CanProperty", ply, "gsa1_respawn", ent) then return false end
            return true
        end,
        Action = function(self, ent)
            self:MsgStart()
            net.WriteEntity(ent)
            self:MsgEnd()
        end,
        Receive = function(self, length, ply)
            local ent = net.ReadEntity()
            if not properties.CanBeTargeted(ent, ply) or not self:Filter(ent, ply) then return end
            if O.Respawn then O.Respawn(ent, "Respawn now") end
        end,
    })
end
