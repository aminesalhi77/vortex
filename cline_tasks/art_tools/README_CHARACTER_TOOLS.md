# Character art + audio tools (task 15)

Everything here is offline tooling: the game never imports it. Python 3 with `numpy` and `pillow` (`soundfile` for the voices, Blender or `pip install bpy` for Route B). Run from `cline_tasks/art_tools/`. Fish shell: wrap commands as `bash -c '...'`.

| Tool | What it makes | Task |
|---|---|---|
| `charsmith.py` | Route C art for every id + importer / anchors / height / checks | 15b |
| `cs_*.py` | charsmith's modules (see below) | 15b |
| `route_b/vortex_render.py` | Route B: Blender bodies and garments → the same index-map strips | art track |
| `route_b/ROUTE_B.md` | Route B scene conventions, commands, order of work | art track |
| `turnaround_prompts.md` | the 12 race × gender reference prompts (§7.5) | art track |
| `voicesmith.py` | 156 placeholder voice sounds, 96 speech syllables, the creation ambience | 15g / 15h |
| `voice_prompts.md` | a prompt per final voice recording + the per-race speech recipe | 15g / 15h |

## charsmith

```bash
python3 charsmith.py build   --project ../..        # Route C: every strip + head-space image + manifest + rig data (~4 min, all cores)
python3 charsmith.py build   --project ../.. --only head   # parts: body,clothes,head,armor (comma list)
python3 charsmith.py verify  --project ../..        # strip sizes, clean gutters, anchors shared ±1 px per fit
python3 charsmith.py contact --project ../..        # .test_logs/contact_sheet_py.png
python3 charsmith.py golden  --project ../..        # tests/golden/rig_golden.json (rig_probe compares the GDScript compositor)
python3 charsmith.py selftest                       # importer, anchors and height round trips
# final art (Route A drawings or any authoring PNG painted with a key palette)
python3 charsmith.py keypal  --project ../..        # assets/reference/character/key_palette_<race>.png/.json
python3 charsmith.py import  art.png --race hollin --out ../../assets/sprites/character/body/hollin_female_average_lower.png
python3 charsmith.py anchors markers.png --kind lower   # marker colours → anchors JSON
python3 charsmith.py height  strip.png -4 out.png       # preview a short / tall variant (the game does it at runtime)
```

**Index maps** (§2.2): R = slot·8 + shade, G = B = 0, A = 255 (transparent = A 0). **Strips**: 48×72 frames on a 50×74 stride, frame k at x = k·50 + 1, y = 1, 1 px clean gutter. Lower strips 56 frames, upper strips 69 (`data/character_rig.json` has every anim's start). **Head-space images** are small canvases whose pivot sits on an anchor: head 24×24 pivot (12,21), hair 32×40 (16,30), neck 24×24 (12,8), belt 24×14 (12,7), back 24×24 (12,12), hand 12×12 (6,6).

The importer fails loudly on any colour that is not in the race's key palette — paint only with the key palette's swatches. Marker colours for anchors: head `#ff00ff`, neck `#00ffff`, hip `#ffff00`, hand_front `#ff0000`, hand_back `#00ff00`, back `#0000ff` (exactly one pixel each per frame).

| Module | Role |
|---|---|
| `cs_raster.py` | supersampled primitives, light (0.38, −0.72, 0.58), shade bands, inner-edge shadow, 1 px outline — shared with Route B |
| `cs_pose.py` | the shared skeleton and the 16 animations (generated poses; `_fit_frame` keeps every joint in the 48×72 frame) |
| `cs_body.py` | race bodies per fit (gender × build), race proportions (±1 px on anchors), skin patterns |
| `cs_head.py` | heads, ears, eyes, brows, noses, mouths, facial hair, hair (3 sway states), marks, accessories, race features |
| `cs_clothes.py` | tops (+ sleeves), bottoms, footwear, neckwear, belts — per fit, shared by all races |
| `cs_armor.py` | armor pack v2 base shapes: plate / robe / leather / wraps + 4 helmets, slots 22–29 |
| `cs_palette.py` | Python twin of `CharacterData.palette_rows` (the 8×32 palette texture) |
| `cs_compose.py` | the reference compositor — the GDScript rig must match it pixel for pixel (goldens) |
| `cs_provider.py` | art from the renderer (build) or from disk (checks, contact sheet) |

Replacing placeholders: drop real files under the same names in `assets/sprites/character/**` (import, or Route B render), run `verify`, then `bash cline_tasks/tools/run_tests.sh`. Nothing in code changes. A full `build` overwrites everything — after real art lands, build only the parts that are still placeholders (`--only`).

## voicesmith

```bash
python3 voicesmith.py --project ../..           # assets/audio/voice/player/*.ogg (156), speech/*.ogg (96), ambient/creation_dark.ogg
python3 voicesmith.py --prompts voice_prompts.md
```

A small source-filter voice (glottal pulses or breath noise through three formants) with a colour per people: Hollin gravel, Vessari shimmer and echo, Murrow wet breath, Cindrel crackle, Hushed whisper and delay. Deterministic audio (the Ogg container serial differs per run). Real recordings: same file names, OGG Vorbis mono, peak −3 dB.
