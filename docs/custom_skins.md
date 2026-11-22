# Making a custom skin for G-SA1

A custom skin dresses a character in your own model. The character still plays exactly as the game's own: only what you see
changes. G-SA1 reads your files while you play. It never changes them, never copies them anywhere and never runs a program that
comes with a skin.

This guide is for G-SA1 1.0.0-beta1b. In this version only Sonic can wear a custom skin.

## What a custom skin does in beta 1b

* It joins Character Select on its character, after the built-in skins (Up / Down on the character; the counter shows its place,
  for example 4/5). Its name and nameplate are drawn in the game's own look, in its own colour.
* It can be spawned as a follower: on the Followers page, or with `gsa1_follower_spawn <its console name>` in the console. (In
  beta 1b the G-SA1 spawn tab has no icon for a custom skin.)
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
* It draws its plain parts only. **Super Sonic and upgrades on custom skins: beta 1c.** In beta 1b a custom skin never turns
  Super, and the Crystal Ring and the Light Speed Shoes are not drawn on it; its own aura model and the quill sway come in beta 1c too.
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
  body and ball, the head, the aura, the upgrade pieces and the item pickups. In beta 1b the body, the curled-up body (when it has
  meshes) and the spin ball are drawn; the others are listed (Super Sonic, the upgrade pieces and the aura: beta 1c; the pickups:
  later). Two files of the same shape (two balls, for example) are told apart by a Mod Loader mod's own data INI, else by their
  file names' order; the log says which way.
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
Super Sonic's (beta 1c). A pack named otherwise is matched to the right set by measuring it against the game's own archives on
your disc.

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

Notes:

* true and false may also be written yes / no, on / off, 1 / 0.
* A colour is six hex digits (0-9, a-f), with or without a `#` (or `0x`) in front: `ff8000`, `#FF8000` and `0xff8000` are the
  same. `##ff8000` is a note, not a colour.
* `trail_color` gives the trails the colour's hue only, at the game's own brightness: a dark or a pale colour shows as bright as
  the game's own sparkles, and a grey, white or black keeps the game's blue (the log says so).
* A key written twice: the later one counts. A key G-SA1 does not know is kept and ignored; if it looks like a known key misspelt
  (`glow_colour`), the log asks "did you mean glow_color?". A note in the log names the line number and the rule, never what you
  wrote.
* `upgrade_model_compatibility`: in beta 1b no upgrade model is drawn on a custom skin yet (beta 1c). The upgrade circle on
  Character Select shows your word now: green for `full`, yellow for `partial`, red for `none`; with `auto` (or no line) it shows
  what is drawn.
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
their own life icon in the HUD", "A missing picture of a custom skin is drawn as" (the checkerboard, white, or Sonic's own),
"Largest picture of a custom skin", "Read Sonic Adventure DX Mod Loader mods as skins" and "Check Mod Loader mods' files against
their mod.manifest".

Under each skin, its own block: the skin on or off; its picture sets as choices (Sonic's pictures; Super Sonic's are shown greyed
until beta 1c); its own stitch, glow and trail colours, voice and life icon (each "As for every custom skin" until you choose);
its name picture and nameplate picture ("As its skin.ini says" until you choose, or "Made by G-SA1", or "Your own picture"); for a
Mod Loader skin the nameplate text (BY and the mod's author, or the skin's own name) and the mod's own settings; and what G-SA1
found in its files.

Metal Sonic's and Mecha Sonic's own settings stay on the Character page.

## When something is wrong

Look at the skin's block on the Mods page, or at `garrysmod/data/gsa1/log.txt`. A line there is its time, its kind, then its
text. The lines about custom skins are of the kinds `skins` (the scan, the files, the models and the pictures), `skinhud` (the
name and nameplate pictures: made, drawn, checked, or replaced by the made one), `texture` (the lines that start `skin textures:`,
the pictures painted) and `libsa1` (the lines that start `skin `), so a search for `skin` finds them all; a fault G-SA1 did not
expect has the kind `error`. The lines `self-check: ...` say what really happened in your game (what was read, decoded, painted and
read back). A refused skin or file says why. In the console: `gsa1_skins_list`, `gsa1_skins_check` (each skin's files and what G-SA1 read in
them), `gsa1_skins_help` (every skin.ini line), `gsa1_skins_pics` (the pictures) and `gsa1_skins_rescan` (look again).
