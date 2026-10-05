# Task 15b — CharacterRig, the palette shader, charsmith and the Route C art

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Needs 15a. Read **`15_character_creation.md` §2.2–2.4, §6 and §7.1–7.4** first.

## What the user wants (read this before anything else)
One character, drawn as a stack of layers that animate together, recoloured live by a palette — so every race × gender × build × outfit × colour works in every animation from **one** set of art:
- `CharacterRig`: 34 sprite nodes back to front (§2.3), lower layers show the locomotion frame, upper layers the action frame, head parts hang on the head anchor;
- a shader that turns index maps into colour through an 8×32 palette and keeps pixels sharp at any scale;
- **charsmith**: the art pipeline. Today it draws a procedural placeholder for every id (Route C, 831 files) so the game works from day one; later it imports the real art (Route A drawings or Route B renders) under the same names;
- a contact sheet so you can *see* every look at once.

Nothing in game uses the rig yet (that is 15c). If the armor pack (tasks 36–40) is in your project, this task also does **armor pack v2** (below).

## What is in the package
Copy `cline_tasks/files/step15b/` into the project root. The tools are already at `cline_tasks/art_tools/`.

| File | What |
|---|---|
| `scripts/entities/character_rig.gd` | `CharacterRig` (Node2D) |
| `assets/shaders/character_layer.gdshader` | palette lookup + 4-tap sharp filter, premultiplied alpha, glow pass (§6.4) |
| `data/character_rig.json` | frame / stride / origin / scale, the 16 animations (§7.1: frames, strips, driver, tier, fps, loop, height mode, strip starts), fallbacks, layer order and kinds, head-space canvases, armor styles, `action_from_rig_kind` |
| `data/character_rig_anchors.json` | per fit (gender × build), per frame: hip, neck, head, hand_front, hand_back, back, torso / head quarter-turns, eyes / mouth / sway states |
| `assets/sprites/character/**` | 831 index-map PNGs + `manifest.json` (Route C): bodies 192, tops 128, bottoms 40, feet 24, armor 164, heads 48, hair 69, ears 24, eyes 18, mouths 18, race features 21, neckwear 24, belts 24, marks 12, accessories 8, brows 6, noses 6, facial hair 5 |
| `tests/rig_probe.gd` | 47 checks; writes `.test_logs/contact_sheet.png` (1,440 looks) and `.test_logs/contact_parts.png` |
| `tests/golden/rig_golden*.png`, `rig_golden.json` | 3 looks composited by charsmith's Python compositor; the GDScript rig must match them pixel for pixel |
| `docs/character_creation/route_c_turnarounds.png` | the 12 default looks (race × gender), for comparing with the real turnarounds |
| `cline_tasks/art_tools/` (already in place) | `charsmith.py` + `cs_*.py`, `route_b/` (Route B kit), `turnaround_prompts.md`, `README_CHARACTER_TOOLS.md` |

## What changes in existing files
1. **`cline_tasks/tools/run_tests.sh`** — add `rig_probe:40:15b` to `TESTS`. If a `rig_probe:…:37` line exists (armor pack), **replace** it with this one.
2. Nothing else — unless the armor pack is in (next section).

### Armor pack v2 — only if `scripts/entities/player_armor.gd` exists (tasks 36–40 applied)
Task 37 made a placeholder `CharacterRig` (9 bones, 13 procedural poses) and task 38 hung one 2D overlay per bone on it. This task's `CharacterRig` lives at the **same path** and replaces it, so tasks 37/38's scripts that used the old rig are replaced too:
1. Copy `cline_tasks/files/step15b_armor/` into the project root. It overwrites:
   - `scripts/entities/player_armor.gd` → **PlayerArmor v2**: no rig of its own; dresses the player's body rig (from 15c on), keeps every other job (ArmorEffects ticks, timed events, ArmorFx, HUD line, the ability);
   - `scripts/entities/armor_layer.gd` → **ArmorLayer v2**: armor drawn by the rig through palette slots 22–29 in the class's style (warrior **plate**, mage **robe**, ranger **leather**, summoner **wraps**; helmets helm / hood / cowl / circlet), coloured with two 6-shade ramps from each piece's `icon_color` / `icon_accent`. Same public API (`refresh`, `show_piece`, `set_glow`, `overlay_for`).
2. `tests/rig_probe.gd` from 15b overwrites task 37's (its in-game armor checks move to `armor_rig_probe` in 15c).
3. **`scripts/core/input_bindings.gd`** — in `DEFAULT_BINDINGS`, after the `"pause"` entry, add
   ```gdscript
   	"armor_ability": KEY_G,      # armor pack v2 (task 15b): set ability; F stays "interact"
   ```
   F is already `interact`; the set ability moves to **G** and becomes rebindable in the settings screen. The HUD line now reads `[G] ready`.
4. Keep task 37's `add_child(PlayerArmor.new())` in `player.gd` and task 40's `var equipment`. Task 38's `armor_palette.gdshader` and overlay PNGs stay on disk (the armor preview page uses them); nothing in game loads them any more.
5. `CharacterRig` keeps two compatibility statics for task 39's `ArmorFx`: `CharacterRig.z_for(layer, bone)` and `CharacterRig.BACK_BONES`.

## How it works (debug reference)

**Layers** (back → front, `CharacterRig.LAYERS`): HairBack, RaceBack, ArmBack, SleeveBack, ArmorArmBack, BodyLower, FootwearUnder, Bottom, ArmorLegs, FootwearOver, ArmorBoots, BodyUpper, Top, ArmorChest, Belt, Neckwear, Head, Ears, Scar, Marking, Eyes, Brows, Nose, Mouth, FacialHair, HairFront, ArmorHelmet, RaceFeature, HeadAccessory, HeldSlot, ArmFront, SleeveFront, ArmorArmFront, Glow. Kinds: `lower` / `upper` strips, or a head-space image hung on an anchor (`head`, `hair`, `neck`, `hip` belt, `back`, `hand`).

**Frames.** Lower strips 56 frames, upper strips 69, 48×72 on a 50×74 stride. Lower layers show `lower_anim/lower_i`, upper layers `upper_anim/upper_i`; the upper layers are offset by *lower hip − (0, height delta) − upper hip*, so legs can walk while arms swing (§6.2). `resolve_anim(anim, need_lower)` follows the fallback chains (run → walk, land → idle …) and `available_tiers`.

**Height** is a runtime band: rows 49–63 (thigh–shin) of every lower frame are stretched or squeezed with the integer formula `band_source_row(y, delta)` (charsmith's `band_rows` is its Python twin). delta = race average − 67 + {short −4, average 0, tall +3}, total height clamped at 71 px. Stretched textures are cached. Crawl, dodge, die and swim frames don't stretch.

**Head-space canvases** (pivot = the anchor pixel): head 24×24 (12,21), hair 32×40 (16,30), neck 24×24 (12,8), belt 24×14 (12,7), back 24×24 (12,12), hand 12×12 (6,6). On die / dodge frames `head_rot` / `torso_rot` quarter-turn them.

**Race posture** is a runtime layer of offsets ≤ 1 px (lean, head bob, arm swing, Hushed drift): `posture_offsets()`. All races of one fit still share anchors ±1 px.

**Shader.** One `ShaderMaterial` per rig, `blend_premul_alpha`. Each pixel decodes R = slot·8 + shade, looks the colour up in the palette texture (8 × 32), and the sharp filter blends 4 `texelFetch` taps of *decoded colours* (never raw indices) with weights `clamp((uv − seam)/fwidth(uv), −0.5, 0.5)`, so a 2/3- or 4×-scaled sprite stays crisp without shimmering. The Glow node redraws the same textures with `glow_only` (slot 21, plus `glow_slot_extra` for a glowing skin pattern).

| API | Does |
|---|---|
| `set_character(c)` / `set_look(race, appearance, class)` | builds keys, palette, height delta, posture |
| `set_frames(l_anim, l_i, u_anim, u_i)`, `set_facing(right)`, `set_face(eyes, mouth, sway)` | per-frame state (15c drives them) |
| `set_armor_piece(piece, key, main, accent, hair_mode)`, `clear_armor()`, `armor_pieces()` | armor (slots 22–29); helmet `hair_mode` full / partial / hidden; chest armor hides the top, sleeves and belt |
| `anchor_local(name)`, `hand_front_local()`, `hand_front_in_parent()` | where to put the held item |
| `render_index(...)`, `colorize(img)`, `thumbnail(kind, size)` | CPU compositor (goldens, portraits for 15d) |
| statics: `texture_for(key)`, `band_texture(key, delta)`, `anchors_for(fit, kind, anim, i)`, `has_art()`, `rig_data()` | data access |

**charsmith** (`cline_tasks/art_tools/charsmith.py`; `README_CHARACTER_TOOLS.md`): `build` (Route C, ~4 min), `verify` (sizes, gutters, anchors ±1 px), `contact`, `golden`, `import` (key-palette PNG → index map, fails loudly on a foreign colour), `anchors` (marker pixels → JSON), `height`, `keypal`, `selftest`. **Route B** (`art_tools/route_b/`): `vortex_render.py` renders rigged Blender bodies and garments into the same strips (same resolve, outline and anchors), `ROUTE_B.md` has the conventions, `--selftest` renders a mannequin.

## Known limits
- The art is Route C: readable, consistent, plain. It is replaced file by file by Route B renders (or drawings); nothing in code changes.
- Tier-2/3 animations exist as Route C frames already; their gameplay drivers arrive in 15e.
- With the armor pack: until 15c the body isn't drawn by the rig, so armor isn't visible for one task (bonuses, ability and HUD keep working).

## Tested
| Probe | Expected |
|---|---|
| `rig_probe` (new) | **PASS=47 FAIL=0**: rig data (16 anims, 56 / 69 frames, fallbacks), every art file present and 48×72 in 50×74 cells with clean gutters, anchors on every frame and shared ±1 px across races, palette texture = JSON, 500 random looks (every visible layer has a texture), the GDScript compositor equals the 3 Python goldens pixel for pixel, flip symmetry, held slot on the hand anchor, contact sheets written |
| armor pack in | `armor_probe` 90 and `set_bonus_probe` 136 unchanged; task 37's `rig_probe` line replaced by this one |
| every other probe | unchanged |

## Steps
1. Copy `cline_tasks/files/step15b/` into the project root.
2. Armor pack in? Do the "Armor pack v2" section.
3. `run_tests.sh`: add (or replace task 37's line with) `rig_probe:40:15b`.
4. Import — 831 PNGs, give it a minute — then `godot --headless --path . -s res://tests/rig_probe.gd`, then `run_tests.sh` → **ALL GREEN**.
5. Open `.test_logs/contact_sheet.png` and `contact_parts.png` and look at them.

## Visual failure list (contact sheet)
- Colours look like noise / rainbow speckles → the shader blends raw indices; the 4 taps must be decoded first (`decode()` helper; `TEXTURE` can't be passed to a function).
- Random wrong colours on some pixels → the PNGs were imported with VRAM / lossy compression; index maps must import **Lossless** (Godot's default for 2D) with no mipmaps. The shader reads them with `texelFetch`, so filtering doesn't matter.
- Faint lines between frames, or a neighbouring frame bleeding in → frames read at the wrong stride; frame k is at x = k·50 + 1.
- Heads float above or sink into bodies on some frames → anchors for that fit are wrong; `charsmith.py verify` names the frame.
- A race's body looks cut off at the knees when tall → the height band; delta must stay within the 71 px clamp.
- Hair covers the face → wrong head-space pivot (hair pivot is (16,30) on a 32×40 canvas).
- Armor pack: armor still drawn as flat overlays → task 38's `armor_layer.gd` wasn't replaced by v2.

## Commit message
```
Task 15b: CharacterRig, palette shader, charsmith + Route C art

The layered character (34 nodes, lower/upper frames, head-space parts on
anchors, runtime height band and race posture), the index-map palette shader
with a 4-tap sharp filter, and charsmith with procedural placeholders for every
id (831 files). Contact sheet + Python goldens in rig_probe. With tasks 36-40:
armor pack v2 (armor drawn by the rig, slots 22-29; set ability on G).
```
