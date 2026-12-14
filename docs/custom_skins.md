# Making a custom skin for G-SA1

A custom skin dresses a character in your own model. The character still plays exactly as the game's own: only what you see
changes. G-SA1 reads your files while you play. It never changes them, never copies them anywhere and never runs a program that
comes with a skin.

This guide is for G-SA1 1.0.0-beta2. In this version only Sonic can wear a custom skin.

## What a custom skin does

* It joins Character Select on its character, after the built-in skins (Up / Down on the character; the counter shows its place,
  for example 4/5). Its name and nameplate are drawn in the game's own look, in its own colour.
* It can be spawned as a follower: on the Followers page, or with `gsa1_follower_spawn <its console name>` in the console. (In
  this version the G-SA1 spawn tab has no icon for a custom skin.)
* Its body moves with Sonic's moves, at Sonic's size. Its feet stand where Sonic's own feet are and it bobs with him in a run
  (Mods > "Custom skins: feet": like Sonic's own, the default; always on the floor; or off), never snapped to the floor, and
  smooth at every frame rate. A skin without a spin ball of its own shows Sonic's own ball in a jump, and when it lands standing its
  feet are on Sonic's at once (since beta 1b2). With "always on the floor", a landing (also a step down off a ledge) brings the
  feet back onto the floor within a few game steps. A skin whose legs are not shaped like Sonic's cannot have its lowest foot on
  Sonic's in every frame of a stride without the old shaking: its feet follow his, a step at a time. Its spin ball and its
  curled-up body (when the skin has them) are used. Its pieces are stitched
  together at the joints the game welds on Sonic (elbows, wrists, knees, toes, fingers): by the game's own weld list where the
  skin is built on Sonic's numbering, where its points meet or lie very close together, and by holding a limb's open edge to the
  next piece ("Hold the limbs' edges together where the game welds Sonic's"). The limbs that sit inside the body piece
  (shoulders, hips, neck, wrist to hand, ankles) are left as its maker built them, as on Sonic.
* **Super Sonic and upgrades on custom skins: beta 1c**, which comes as part of 1.0.0-beta2. A skin with its own Super Sonic files
  turns Super the way Sonic does; the Crystal Ring and the Light Speed Shoes show on it as its `skin.ini` says; its own aura model is
  its Light Speed glow; and its quills can sway like Sonic's (see "Super Sonic, the upgrades, the glow and the quills" below). These
  need G-SA1's 1.0.0-beta2 module: with an older one a custom skin draws its plain parts only and never turns Super, and their rows
  on the Mods page are greyed.
* Its pictures are read from its own folder. A picture it does not have is drawn as a magenta and black checkerboard, one for
  each missing picture, so you can see exactly which ones are missing.

## Where a skin goes

Every skin is a folder of its own:

    garrysmod/data/gsa1/skins/<character>/<your skin>/

* `<character>` is the character the skin is for: `sonic` (only Sonic can wear a custom skin in 1.0.0; the others come later).
  `miles` or `tails`, `knuckles`, `amy`, `big`, `gamma` or `e102`, `eggman` and `tikal` are known names, for later versions.
* `<your skin>` can be any name; spaces and capitals are fine. In the console the skin's name is the folder's name in lower case,
  with every run of other characters made one `_` (a folder "My Skin (2)" is `my_skin_2`); a name that is taken gets `_2`, `_3` ...
* The folders `metalsonic` and `mechasonic` are not custom skins: they hold the built-in Metal Sonic's and Mecha Sonic's own
  pictures.

A folder is a skin when it has **a `skin.ini`** (a skin made for G-SA1) or **a `mod.ini`** (a Sonic Adventure DX Mod Loader mod,
exactly as you downloaded it). It may have both: then every line of the `skin.ini` wins over what G-SA1 reads from the mod.

### A skin made for G-SA1 (with a skin.ini)

    garrysmod/data/gsa1/skins/sonic/<your skin>/
        skin.ini       G-SA1's settings for the skin (below)
        models/        the model files (.sa1mdl), in sub-folders up to three levels down
        textures/      the model's pictures (see "The pictures")
        system/        texture archives (.pvm, or .prs), if your pictures come that way
        HUD/           your own name.png, nameplate.png and life.png, used only when skin.ini says so

### A Sonic Adventure DX Mod Loader mod (as downloaded, no skin.ini needed)

    garrysmod/data/gsa1/skins/sonic/<the mod's folder>/
        mod.ini            the mod's name, author and the files it uses
        (its data INI)     the file that mod.ini's CHRMODELSData names: which model files the mod uses
        (its models)       the .sa1mdl files, where its data INI says
        textures/          its picture packs (.pvmx), or folders of pictures with an index.txt
        system/            texture archives (.pvm, .prs), if it has any
        configschema.xml   the mod's own settings (shown on the Mods page)
        config.ini         your choices in the Mod Manager, if you made any
        mod.manifest       the list of the mod's files with their sizes and fingerprints (a check that only reports)
        (its program)      a .dll: never loaded, never run, never read

A mod for another game (Sonic Adventure 2), or a mod with pictures but no model, is not a skin; the Mods page says why.

### When G-SA1 looks

At load; when the Mods page is open (it looks by itself every 2 seconds while it is shown, at the folder names and sizes only,
and updates its list at once); when you press "Look in the skins folder again"; and each time Character Select opens. A skin you
are wearing keeps its look until you switch character.

At load the reading is spread over the first frames (since 1.0.0 beta 1b2): G-SA1 reads a little of the skins folder each frame,
and the module checks each skin's models on its own thread, so many or large skins no longer stop the game while they load. On
that thread it also makes the SHA-256 of a Mod Loader mod's model files for its mod.manifest check. A skin's model files are read
by Garry's Mod in the background where it can (file.AsyncRead); when it cannot, G-SA1 reads them itself a piece a frame, and the
load line says which. A look in the skins folder
while the skins load (Character Select, the Mods page, a setting, "Look in the skins folder again") costs one look, as before, and
the load goes on afterwards. A skin that is not checked yet can still be worn: its first use reads its own files, in that frame.
The log's line `skins  custom skins loaded (at load): ...` says how long the load took, over how many frames, the most G-SA1 worked
in one of them, its longest step without a pause, and the longest frame meanwhile with G-SA1's share of it.

## What the model needs

* Model files in the Sonic Adventure model format (`.sa1mdl`, as SA Tools saves them: Ninja Basic models in the Dreamcast
  layout). A Mod Loader mod's "basicdxmodel" files are the same kind of file and are read. Chunk models (`.sa2mdl`) and GameCube
  models (`.sa2bmdl`) are refused with a clear line (they come with 2.0).
* A body built on Sonic's own Dreamcast skeleton: the same 73 joints on the same parents, with at least 14 drawn parts, so that
  Sonic's moves drive it. Every stored offset, angle and scale of the file is used as it is.
* G-SA1 tells what each file is by its shape, never by its file name: the body, the curled-up body, the spin ball, the Super Sonic
  body and ball, the head, the aura, the upgrade pieces and the item pickups. The body, the curled-up body (when it has meshes),
  the spin ball, the Super Sonic body and ball, the upgrade pieces and the aura are drawn, and the quills sway on the head (Super
  Sonic, the upgrade pieces, the aura and the quills since 1.0.0-beta2); the pickups are only listed (later). Two files of the same
  shape (two balls, for example) are told apart by a Mod Loader mod's own data INI, else by their file names' order; the log says
  which way.
* A part the file hides (its hide bit, or a scale of zero) is never drawn.
* Limits: 32 model files, 4 MiB a file, 8 MiB in all for one skin. A file G-SA1 cannot read is refused alone, with one line in the
  log, and never stops the skin's other files or another skin.

## The pictures

G-SA1 decodes the pictures itself and paints them the way it paints the game's own textures. They go in the skin's folder in any
of these forms:

* `textures/<ARCHIVE>.pvmx`: a PVMX pack (the Mod Loader's texture pack) that replaces the game's archive of that name;
* `textures/<ARCHIVE>/index.txt` with its pictures: a folder of pictures, one line of `index.txt` for each texture, in order
  (`<global index>,<file name>`); a line that cannot be used leaves its texture missing, the others are still used;
* `system/<ARCHIVE>.pvm` or `system/<ARCHIVE>.prs`: a Dreamcast texture archive (a `.prs` is a packed one);
* for a skin with a `skin.ini` also: `textures/index.txt` with its pictures, numbered pictures `textures/0.png`, `textures/1.png`,
  ..., and `textures/*.pvm`.

`<ARCHIVE>` is the name of the game's own archive the pictures replace: `SONIC` for Sonic's body, ball and head, `SUPERSONIC` for
Super Sonic's body and ball (a skin without Super Sonic pictures paints its Super form with its normal pictures). A pack named
otherwise is matched to the right set by measuring it against the game's own archives on your disc.

* Picture kinds read: PNG (every kind), JPEG (baseline and progressive), DDS (DXT1 to DXT5 and the plain colour formats), PVR,
  PVM and PVMX (each entry PNG, JPEG or DDS), and PRS-packed archives. Not read (listed only): BMP, TGA, GIF and GameCube texture
  archives.
* Texture number n of the model is the pack's entry n (or the n-th line of `index.txt`, or `n.png`). Numbers 0 to 255 are read.
* **A missing picture** (no source, no entry at its number, or a file that is refused) is drawn as a **magenta and black
  checkerboard**, one for each missing picture, and the log names its number. The Mods page can show it white, or as Sonic's own
  Dreamcast picture of that number, instead.
* **A mod with several sets of pictures** (two styles, for example): G-SA1 takes the set whose pictures are nearest the game's own
  colours (and for Super Sonic the set in the same style). In the Mod Loader the mod's own program chooses between its sets;
  G-SA1 never runs it, so you can choose another set on the Mods page. Your choice is remembered.
* Sizes: a picture bigger than "Largest picture of a custom skin" (1024, 512 or 256 pixels a side) is made smaller when the skin
  loads; a side that is not a power of two is resized to the next one. Limits: 8 MiB a picture file, 32 MiB a pack, 64 MiB of
  pictures for one skin, 4096 pixels a side.
* Transparency follows the game's own rule for each material of the model (a part that is drawn solid in the game is drawn solid).
* **The lives icon:** a `skin.ini` skin's `life_icon_location` picture (with `use_life_icon=true`; square, 128 x 128 recommended);
  a Mod Loader mod's is the entry of its packs that carries the game's lives icon's global index.

## Super Sonic, the upgrades, the glow and the quills

Since 1.0.0-beta2, with G-SA1's 1.0.0-beta2 module. With an older module a custom skin draws its plain parts only, and the rows
below are greyed on the Mods page ("needs the 1.0.0-beta2 module").

**Super Sonic**

* A skin turns Super only when it has **its own Super Sonic body**: a model file shaped like the game's Super Sonic body (G-SA1
  tells it by its shape, like every file; the skin's load line in the log names what it found). A skin without one never turns
  Super, and nothing stands in for it: not the game's Super Sonic, not the skin's normal body in the aura. Its block on the Mods page
  and the Super Sonic page say "it has no Super Sonic files".
* It turns Super exactly as Sonic does, with the Super Sonic page's settings: "Super transformation" on, enough rings ("Rings
  needed", 50 at first), then a jump and the action button in the air ("Jump, then the action button in the air") or the
  transformation key; it turns back the same way as Sonic. The game plays exactly as it does for G-SA1's own Sonic: only what you
  see changes.
* While Super it wears its own Super body, moved by Super Sonic's moves, its head facing forward, floating as high as the game's
  Super Sonic, inside the golden aura. In a spin it shows its own Super ball; a skin with a Super body but no Super ball shows the
  game's own Super ball.
* Its Super pictures are a set that replaces the game's `SUPERSONIC` archive (see "The pictures"); without one, its Super form is
  painted with its normal pictures. A Mod Loader mod with several Super sets: choose one on the Mods page ("Super Sonic's
  pictures"); your choice is remembered.
* A skin with `voice=false` says nothing when it turns Super.
* Followers wearing a custom skin, Metal Sonic and Mecha Sonic never turn Super.
* On the Mods page, "Custom skins can turn Super Sonic" (on at first) switches it for every custom skin; a change re-makes the
  skin you are wearing where it stands.

**The upgrades**

* The Crystal Ring and the Light Speed Shoes show on a custom skin when the game shows them on Sonic (the Upgrades panel decides
  which). A skin may have its own pieces (model files shaped like the game's ring and shoes); where it has none, the game's own
  pieces can be worn on its hand and feet where they fit its skeleton.
* `upgrade_model_compatibility` in its `skin.ini` says which: `full` its own pieces, else the game's where they fit; `partial` its
  own pieces only; `none` never; `auto` (the default) what G-SA1 measures. The upgrade circle on Character Select shows the result:
  green, yellow or red.
* On the Mods page, "Upgrade models on custom skins" ("As each skin says", "Only a skin's own pieces" or "None") applies to every
  custom skin, at once, and the circle follows it.
* No upgrade piece is drawn while the skin is Super: the game's Super Sonic wears none either.

**The Light Speed glow**

* When a Light Speed Dash is charged, a skin with its own aura model (a file shaped like the game's aura) draws it the way the game
  draws Sonic's aura, in the game's three passes; a skin's own aura can be small, and then its glow is small too. A skin without
  one glows in its own shape, like Metal Sonic.
* On the Mods page, "A custom skin's Light Speed glow": "Its own aura model when it has one" (the default) or "Always a glow in the
  skin's shape".
* Its colours: `glow_color` (and `trail_color` for the sparkles and streaks) in the normal form; while Super, its `super_glow`, or
  without one the Super form's own glow (gold with the Super Sonic page's "Golden Light Speed Dash"). See the notes under the table
  below.

**The quills**

* "Custom skins' quills sway like Sonic's" on the Mods page (off at first) moves the quills of the skin's head with the game's own
  quill sway, at the angles the game works out for Sonic at that moment.
* Each skin's own "Quills" row can choose for it alone: "As for every custom skin (the rows above)", "Sway like Sonic's" or "Stay
  still".
* A skin whose head is not built like Sonic's keeps its quills still; its block on the Mods page and the log say so.

## skin.ini

One setting a line, `key=value`. `##` starts a note to the end of the line. A line that is not `key=value` is ignored, so plain
words are fine. Keys may be in any case. `[skin folder]` at the start of a place means your skin's folder; a place without it is
inside the skin's folder too. Every line is optional: a missing or unreadable line takes its default, and the log says which line
of the file it was.

| Key | What it does | Values | Default | Example |
|---|---|---|---|---|
| skin_for | The character the skin is for | Sonic, Miles, Knuckles, Amy, Big, Gamma, Eggman, Tikal | the character folder it is in | skin_for=Sonic |
| char_name | The name under the character on Character Select | text, up to 64 characters | the folder's name | char_name=My Skin |
| char_color | The name's colour | 6 hex digits, with or without # | the character's own name colour | char_color=ff8000 |
| auto_generate_name | true: G-SA1 makes the name picture each time the game starts. false: your picture at name_tex_location is used | true / false | true | auto_generate_name=false |
| name_tex_location | Your name picture (4:1, for example 1024 x 256) | a place in the skin's folder, .png or .jpg | [skin folder]/HUD/name.png | name_tex_location=[skin folder]/HUD/name.png |
| char_nameplate | The text of the box under the name | text, up to 64 characters | char_name | char_nameplate=My Skin Deluxe |
| auto_generate_nameplate | As auto_generate_name, for the nameplate | true / false | true | auto_generate_nameplate=true |
| nameplate_tex_location | Your nameplate picture (8:1, for example 2048 x 256) | a place in the skin's folder | [skin folder]/HUD/nameplate.png | nameplate_tex_location=HUD/plate.png |
| use_life_icon | Your picture in place of the character's icon by the lives | true / false | false | use_life_icon=true |
| life_icon_location | The life icon (square, for example 128 x 128) | a place in the skin's folder | [skin folder]/HUD/life.png | life_icon_location=[skin folder]/HUD/life.png |
| upgrade_model_compatibility | Which upgrade models (the Crystal Ring, the Light Speed Shoes) the skin may show when the game shows them: full = the skin's own pieces, else the game's where they fit the skin; partial = the skin's own pieces only; none = never; auto = G-SA1 measures what fits. The upgrade circle on Character Select shows it: green, yellow or red | full, partial, none, auto | auto | upgrade_model_compatibility=full |
| voice | false: the skin is silent: no voice lines, every sound effect stays | true / false | true (the character's own voice) | voice=false |
| glow_color | The colour of the glow while a Light Speed Dash is charged; 000000 for no glow | 6 hex digits, with or without # | the game's blue | glow_color=#7f00ff |
| trail_color | The colour of the Light Speed charge's sparkles and streaks. Only the hue is used: the trails keep the game's brightness, so a grey, white or black keeps the game's blue | 6 hex digits, with or without # | the game's blue | trail_color=00ffcc |
| super_glow | The colour of the glow while the skin is Super (a Light Speed Dash charged as Super Sonic); glow_color and trail_color stay the normal form's. 000000: the Super form's own glow | 6 hex digits, with or without # | the Super form's own glow | super_glow=ffd700 |

Notes:

* true and false may also be written yes / no, on / off, 1 / 0.
* A colour is six hex digits (0-9, a-f), with or without a `#` (or `0x`) in front: `ff8000`, `#FF8000` and `0xff8000` are the
  same. `##ff8000` is a note, not a colour.
* `trail_color` gives the trails the colour's hue only, at the game's own brightness: a dark or a pale colour shows as bright as
  the game's own sparkles, and a grey, white or black keeps the game's blue (the log says so).
* A key written twice: the later one counts. A key G-SA1 does not know is kept and ignored; if it looks like a known key misspelt
  (`glow_colour`), the log asks "did you mean glow_color?". A note in the log names the line number and the rule, never what you
  wrote.
* `super_glow` is the glow's colour while the skin is Super; `glow_color` and `trail_color` are its normal form's only. Without a
  `super_glow` (or with `000000`) the Super form has its own glow: the game's colours, gold with the Super Sonic page's "Golden
  Light Speed Dash". `glow_color=000000` (no glow) leaves the Super form without a glow as well. With "Custom skins use their own
  glow and trail colours" off (or the skin's own "Glow and trail colours" on "The game's blue") both forms take the game's colours.
  G-SA1 also reads `super_glow:` with a colon, as in `super_glow: ffd700`, as `super_glow=` (with a note in the log); every other
  key needs its `=`.
* `upgrade_model_compatibility`: the upgrade circle on Character Select shows your word: green for `full`, yellow for `partial`,
  red for `none`; with `auto` (or no line) it shows what is drawn. The Mods page's "Upgrade models on custom skins" can narrow it
  for every custom skin, and the circle follows it. With a G-SA1 module older than 1.0.0-beta2 no upgrade piece is drawn on a
  custom skin.
* A text's "up to 64 characters" counts bytes: a plain English letter is one, but a letter such as é or ü takes two and most
  Japanese letters three, so such a name keeps fewer letters (the cut never splits a letter).
* Limits: 64 KiB and 2,000 lines a file, 4,096 bytes a line.
* In the console, `gsa1_skins_help` prints this table.

A minimal skin.ini:

    ## my skin for Sonic
    skin_for=Sonic
    char_name=My Skin
    char_color=ff8000

## The name and nameplate pictures

G-SA1 never writes your `skin.ini` or any file of a skin folder. `auto_generate_name` means what your file says:

| auto_generate_name | A picture at name_tex_location | Shown on Character Select | The log |
|---|---|---|---|
| true (or no line) | none | the name made by G-SA1, each time the game starts | how it was made |
| true | there | the made name: your picture is not used | one line: set auto_generate_name=false to show yours |
| false | there, and G-SA1 can read it | **your picture**, as it is (its own transparency) | `self-check: ...: your own HUD/name.png ... read back 8 of 8 texels as the file has them` |
| false | missing, not a PNG or JPEG G-SA1 reads, too big (over 4096 pixels a side or 4 MiB), or Garry's Mod does not load it | the made name (never the game's own "SONIC") | one line saying why |

The nameplate works the same with `auto_generate_nameplate`, `nameplate_tex_location` and `char_nameplate`. If your picture is
copied wrongly (what G-SA1 reads back is not what the file holds), the made one is shown instead and the log says so. The made
name is your `char_name` in your `char_color`, in capitals, in the game's own look; the made nameplate is your `char_nameplate`.
Your own name.png or nameplate.png is loaded by Garry's Mod itself, which may keep the first version it loaded: after you change
one of them, look in the skins folder again, and if the old one still shows, start Garry's Mod again.

On the Mods page, "Name picture" and "Nameplate picture" can override your file's word for G-SA1 only ("Made by G-SA1" or "Your
own picture"; "As its skin.ini says" until you choose); your `skin.ini` is never changed.

## A Sonic Adventure DX Mod Loader mod as a skin

Drop the mod's folder, as you downloaded it, into `garrysmod/data/gsa1/skins/sonic/`. G-SA1 reads its files the way the Mod
Loader does: its `mod.ini` (the name, the author, which data INI lists its models, its include folders), its data INI (exactly the
model files it names; its items say which file the mod uses for what, which only orders files that the shape alone cannot tell
apart), its picture packs (`textures/`, `system/`, and the include folders), its `configschema.xml` and your `config.ini`, and its
`mod.manifest`.

Without a `skin.ini`, such a skin gets:

| Setting | From the mod |
|---|---|
| The character | the character folder it is in |
| The name | its mod.ini's Name (empty: the folder's name) |
| The name's colour | Sonic's own |
| The nameplate | "BY" and its mod.ini's Author, or the skin's own name: your choice on the Mods page ("Nameplate text") |
| The name and nameplate pictures | made by G-SA1 |
| The lives icon | its own, when its packs carry one |
| Upgrade models | auto |
| Voice, glow, trails | Sonic's voice and the game's colours |
| Super Sonic | when its files have a Super Sonic body (told by its shape) |

To set any of G-SA1's own settings on such a skin, put a `skin.ini` next to its `mod.ini` with just those lines: every line you
write there wins over what G-SA1 reads from the mod (a `char_nameplate=` line always wins over the Nameplate text choice);
everything else stays as the mod has it.

**What only the mod's program does.** A Mod Loader mod may come with a program (a `.dll`). In the PC game the Mod Loader runs it,
and it can do things no file says: animate parts of the model, choose between its picture styles, change the game's code. G-SA1
never loads, runs or reads that program, so whatever it does is not done in G-SA1. The Mods page names the program under the mod,
and the mod's own settings that only its program reads are shown there greyed, with that reason. The settings the Mod Loader
itself carries out (its include folders) work as choices on the Mods page.

**mod.manifest** is only a report: a file that is not as the mod's maker listed it is still used, and the log says so.

**Privacy of the log.** A line in the log names a Mod Loader skin by its folder and its console name, never by its mod.ini's name
or author (they show on the screen only).

## The Mods page

Q menu > Options > G-SA1 > **Mods** lists every skin folder G-SA1 found: ready, checking, waiting (and why) or refused (and why).
It updates by itself while it is open, when a skin folder is added, changed or removed: no restart.

At the top, **All custom skins**: "Load custom skins from garrysmod/data/gsa1/skins", "Look in the skins folder again", "Custom
skins: feet" (like Sonic's own / always on the floor / off), "Stitch custom skins where their pieces meet" (like Sonic's own
welds / both pieces meet halfway / off), "Hold the limbs' edges together where the game welds Sonic's", "Custom skins use their own glow and trail colours", "Custom skins follow their skin.ini voice setting", "Skins use
their own life icon in the HUD", "Custom skins can turn Super Sonic", "Upgrade models on custom skins" (as each skin says / only a
skin's own pieces / none), "A custom skin's Light Speed glow" (its own aura model when it has one / always a glow in the skin's
shape), "Custom skins' quills sway like Sonic's", "A missing picture of a custom skin is drawn as" (the checkerboard, white, or
Sonic's own), "Largest picture of a custom skin", "Read Sonic Adventure DX Mod Loader mods as skins" and "Check Mod Loader mods'
files against their mod.manifest". The four rows of Super Sonic, the upgrades, the glow and the quills are greyed with a G-SA1
module older than 1.0.0-beta2.

Under each skin, its own block: the skin on or off; its picture sets as choices (Sonic's pictures and Super Sonic's pictures); its
own stitch, glow and trail colours, voice, life icon and quills (each "As for every custom skin" until you choose); its name
picture and nameplate picture ("As its skin.ini says" until you choose, or "Made by G-SA1", or "Your own picture"); for a Mod
Loader skin the nameplate text (BY and the mod's author, or the skin's own name) and the mod's own settings; whether it turns Super
Sonic (and if not, why); and what G-SA1 found in its files.

Metal Sonic's and Mecha Sonic's own settings stay on the Character page.

## When something is wrong

Look at the skin's block on the Mods page, or at `garrysmod/data/gsa1/log.txt`. A line there is its time, its kind, then its
text. The lines about custom skins are of the kinds `skins` (the scan, the files, the models and the pictures), `skinhud` (the
name and nameplate pictures: made, drawn, checked, or replaced by the made one), `texture` (the lines that start `skin textures:`,
the pictures painted) and `libsa1` (the lines that start `skin `), so a search for `skin` finds them all; a fault G-SA1 did not
expect has the kind `error`. The lines `self-check: ...` say what really happened in your game (what was read, decoded, painted and
read back; whether the skin's world turns Super, and what it drew when it did). A refused skin or file says why. A skin that does
not turn Super: its block on the Mods page and the Super Sonic page say why (no Super Sonic files, a row on the Mods page, or the
Super transformation off). In the console: `gsa1_skins_list`, `gsa1_skins_check` (each skin's files and what G-SA1 read in
them), `gsa1_skins_help` (every skin.ini line), `gsa1_skins_pics` (the pictures) and `gsa1_skins_rescan` (look again).
