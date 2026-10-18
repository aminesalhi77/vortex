# SB-02 — The art pipeline (procedure + probe)

**Goal:** you can turn any image the human generates (ART_PROMPTS.md) into installed game art, and a probe guards the manifest.

## Read first
`docs/skills/character-art-hd.md`, `cline_tasks/starbound_pack/ART_PROMPTS.md` §1–§5 (what the sheets contain), `cline_tasks/starbound_pack/tools/sbclean.py` (docstring + `--help` of each command).

## The procedure (also used by SB-11 every time new art arrives)
Images arrive in `art_src/generated/` named `<race>_<gender>_<outfit>_sheet<N>.png`, `<race>_<gender>_hair.png`, `<race>_beard.png`, `headwear.png`. Work folders go in `art_src/work/` (git-ignored).

**Body sheets** (one `clean` per image; the `--rows` are fixed per sheet number):

| Sheet | `--rows` | install `--split` |
|---|---|---|
| 1 | `idle,walk,run` | — |
| 2 | `jump,fall,land,crawl` | `land=land:2+crouch:1` |
| 3 | `swing,thrust,slam` | — |
| 4 | `aim,bow,cast,whip` | — |
| 5 | `hurt,die,climb,swim` (+`,roll` if the row exists) | — |

```
python cline_tasks/starbound_pack/tools/sbclean.py clean art_src/generated/human_male_wanderer_sheet1.png --out art_src/work/human_male_wanderer_s1 --rows idle,walk,run
python cline_tasks/starbound_pack/tools/sbclean.py materials art_src/work/human_male_wanderer_s1 --no-hair
```
**Look at `materials.png`** (you can read images: open it). Each row is one material with its colours lit up on a sample frame. Check the labels: skin on the skin, cloth_main on the main garment, cloth_bottom on the trousers, leather on boots/gloves/straps, metal on buckles. Race-coloured parts (horns, crystals, mushroom cap, glowing cracks) should be `feature`, glowing ones `glow`. Fix wrong labels in `materials.json` (`"slot"`), then `materials ... --apply`.
For sheets 3 and 4 run `anchors` and **look at `anchors.png`**: the yellow square sits on the same spot of the face in every frame, the magenta line follows the stand-in stick, and the stick is gone from the sprites. If a frame is wrong, edit `anchors.json` for that frame and add `"manual": true` (it is then never overwritten).
Run `anchors` on sheets 1, 2 and 5 too (head anchors only).
```
python cline_tasks/starbound_pack/tools/sbclean.py install human_male_wanderer art_src/work/human_male_wanderer_s1 art_src/work/human_male_wanderer_s2 art_src/work/human_male_wanderer_s3 art_src/work/human_male_wanderer_s4 art_src/work/human_male_wanderer_s5 --split land=land:2+crouch:1
```
**Armor looks** (ART_PROMPTS §10) are installed exactly like outfits: set id `<race>_<gender>_armor_<class>_<style>` (or `<race>_<gender>_unique_<set_id>`). Armor helmet sheets: `parts --kind headwear --names helmet_<class>_0,helmet_<class>_1,helmet_<class>_2,helmet_<class>_3,helmet_<class>_4`, then `install-parts headwear all ...`.

Every sheet of one set must use the **same** `materials.json` slots for the same garment. Copy the first sheet's `materials.json` into the next sheet's folder before `materials --apply` when the colours match (they should: same character).

**Parts sheets:**
```
python cline_tasks/starbound_pack/tools/sbclean.py clean art_src/generated/human_male_hair.png --out art_src/work/human_male_hair --rows hair
python cline_tasks/starbound_pack/tools/sbclean.py materials art_src/work/human_male_hair
python cline_tasks/starbound_pack/tools/sbclean.py parts art_src/work/human_male_hair --kind hair --names windswept,cropped,long_loose,ponytail,side_braid,topknot,undercut,curly --out art_src/work/human_male_hair_parts --ref art_src/work/human_male_wanderer_s1
python cline_tasks/starbound_pack/tools/sbclean.py install-parts hair human_male art_src/work/human_male_hair_parts --materials art_src/work/human_male_hair
```
Beards: `--kind beard`, group = race (`install-parts beard human ...`), names `stubble,mustache,goatee,short_beard,full_beard,braided_beard`. Headwear: `--kind headwear`, group `all`, names `open_steel_helmet,plate_helm,leather_cap,cloth_hood,mage_hat,circlet,bandana,goggles`. Hair ids come from `ART_PROMPTS.md` §6 in the same order, in snake_case (human: `windswept,cropped,long_loose,ponytail,side_braid,topknot,undercut,curly`; dwarf: `braided_topknot,wild_mane,crest,long_braids,short_crop,double_braids,slicked_back,side_tufts`; elf: `long_straight,braided_crown,high_ponytail,silver_waves,side_swept,half_up_braids,elegant_crop,crystal_braids`; orc: `mohawk,war_topknot,war_braids,dreadlocks,bristle,tied_mane,side_braid,mossy_tangle`; demon: `flame_mane,ash_braids,burnt_crop,flame_crest,ember_mohawk,smouldering_topknot,singed_shaggy,char_braids`; alien: `bald_dome,head_ridges,antennae,glow_fronds,crystal_crest,head_fins,light_dots,silver_fuzz`).
`--ref` must be the same race and gender's body sheet-1 folder: the part is anchored on the same face point as the body frames, so it lands correctly in every animation.

**After every install:** contact sheet with `tools/sprite_capture.gd` (see the skill doc) and look at it.

## Steps for this task
1. Run the whole procedure once on `cline_tasks/starbound_pack/art/style_reference.png` as a dry run into `art_src/work/dryrun` (rows `idle,run,jump,attack`, do NOT install). Confirm `materials.png` and `anchors.png` look right. This proves the tools work on this machine.
2. Write `tests/character_art_probe.gd` (register it in `run_tests.sh`). Checks, over every set and part in `data/character_art.json`:
   - every anim PNG exists, width = frames × (cell + 2·gutter), height = cell + 2·gutter, gutters empty;
   - every opaque pixel is a valid index (`R/8` is a slot listed in `CharacterSprite.SLOT`, `G = B = 0`, `A = 255`);
   - anchors count = frames; every `head` inside the cell; every `weapon.grip` inside the cell, `angle` in [-180, 180];
   - every set has `idle`; `scale` × `art_height` = 48 ± 0.5;
   - every set's palette has `outline` and `skin`;
   - `CharacterSprite.find_set()` returns an installed set for all 6 races × 2 genders × every outfit id (fallbacks work);
   - a `CharacterSprite` built for each set renders `set_frame` on every anim without errors, and `has_art()` is true.
3. Add the probe's expected PASS count to `.clinerules` "Test workflow".

## Done when
Dry run reviewed, probe green, ALL GREEN, boot clean.
