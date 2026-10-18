Use when touching the player's look, character art, customisation, character animation frames, held weapons, or the art pipeline (SB pack).

# HD Character Art (SB pack)

## The model
- **Set** = one race × gender × outfit. Full-body frames for every animation, one PNG per animation in `assets/sprites/character_hd/sets/<set_id>/<anim>.png` (one row of square cells, 2 px gutter). Pixels are **index maps**: `R = slot*8 + shade`, `G = B = 0`, `A = 255` (0 = empty). Sets are drawn **bald and beardless** (except placeholder sets with `has_hair: true`).
- **Parts** = hair (per race_gender), beard (per race), headwear (shared). One image each, hung on the frame's **head anchor**: `part.position = head_local - part.anchor`.
- **Palette** = 8×32 texture (column = shade, row = slot) shared by every layer of one character, decoded by `assets/shaders/character_layer.gdshader` (unchanged since task 15b). A set's `palette` in `data/character_art.json` is its generated colours ("original"); a colour the player picks replaces that slot's row with a ramp from `data/character_palettes.json`.
- **Anchors per frame** (`data/character_art.json` → sets → anims → anchors): `head` = face point (hair / beard / headwear), `weapon` = `{grip [x,y], angle deg (0 right, 90 down), length}` where the magenta stand-in stick was. Frames without `weapon` hold nothing.
- **Scale**: `scale = 48 / art_height` so every set is 3 tiles tall in the world whatever its pixel size. Hitbox stays 14 × 44 (crawl 14 × 28).

## Palette slots used by the art
outline 0 · skin 1 · lips 5 · hair 6 · iris 10 · sclera 11 · hand 12 · cloth_main 14 · cloth_trim 15 · cloth_bottom 16 · leather 17 · metal 18 · ink 19 · feature 20 · glow 21. Armor without its own art recolours: chest → cloth_main + cloth_trim, legs → cloth_bottom, boots → leather. Helmets are headwear parts.

## API (`CharacterSprite`)
`set_look(race, gender, appearance)` · `set_frame(anim, i)` · `set_facing(right)` · `frame_count(anim)` · `has_anim(anim)` · `head_in_parent()` · `weapon_in_parent()` → `{grip, angle (radians, facing applied), length}` · `set_armor_colors(piece, main, accent)` · `set_headwear(id, hair_mode)` · static `has_art()`, `find_set()`, `reload()`.
Missing animations fall back (`FALLBACK` in the script): walk↔run, throw→whip→swing→attack, bow→aim→attack, slam/thrust/cast→swing, swim→fall, roll→crouch…

## Animations (names are fixed; sheets from ART_PROMPTS.md §5)
idle 4 · walk 8 · run 8 · jump 4 · fall 3 · land 2 · crouch 1 · crawl 6 · swing 6 · thrust 4 · slam 6 · aim 3 (up / forward / down) · bow 4 · cast 5 · whip 5 (also used for throw) · hurt 2 · die 6 · climb 6 · swim 6 · roll 6 (gear dodge only).

## Pipeline (never skip a review image)
```
python cline_tasks/starbound_pack/tools/sbclean.py clean SHEET.png --out WORK/<name> --rows idle,walk,run
python cline_tasks/starbound_pack/tools/sbclean.py materials WORK/<name> --no-hair   -> look at materials.png
   (wrong slot? edit materials.json "slot" fields, then: materials WORK/<name> --apply)
python cline_tasks/starbound_pack/tools/sbclean.py anchors WORK/<name>              -> look at anchors.png
python cline_tasks/starbound_pack/tools/sbclean.py install <race>_<gender>_<outfit> WORK/<s1> WORK/<s2> ... --split land=land:2+crouch:1,whip=whip:5
```
Parts: `clean` the parts sheet (one row) → `materials` → `parts --kind hair --names a,b,c --out WORK/hair_x --ref WORK/<body sheet 1>` → `install-parts hair <race>_<gender> WORK/hair_x --materials WORK/<cleaned>`.

## Rules
- Never hand-edit installed art or the manifest; re-run the pipeline.
- One shared palette per sheet; materials must be reviewed (materials.png) before install.
- The weapon is never baked into body frames; the game draws the real weapon icon at `weapon.grip`, rotated by `weapon.angle` (+ the weapon's `hold` offset from WeaponCatalog).
- Contact sheet after every art change: `xvfb-run -a godot --path . --rendering-driver opengl3 -s res://cline_tasks/starbound_pack/tools/sprite_capture.gd -- race=<r> gender=<g> anims=idle,walk,run,jump,swing weapon=ember_blade out=.test_logs/<name>.png` and look at it.
