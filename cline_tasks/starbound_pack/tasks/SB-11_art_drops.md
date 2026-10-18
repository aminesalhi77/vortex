# SB-11 — Process new art (repeat whenever the human adds images)

**Trigger:** the human says "process new art" (or new files appear in `art_src/generated/`).

## Steps
1. List the new files in `art_src/generated/` that have no `art_src/work/` folder yet. Group them by set (`<race>_<gender>_<outfit>`), hair sheets, beard sheets, headwear.
2. For each body sheet: `clean` → `materials` (look at `materials.png`, fix slots, `--apply`) → `anchors` (look at `anchors.png`). Use the procedure and the rows table of SB-02 exactly. For sheets 2–5 of a set, start from sheet 1's `materials.json`.
3. Quality gate before installing (regenerate rather than patch when one fails, and tell the human which image and why):
   - the character is the same person in every frame (same face, same outfit);
   - feet on one line per row in `preview_x4.png`; no frame cut by the cell edge;
   - attack sheets: every frame has a stand-in stick found (anchors.png shows a magenta line), and no magenta is left in the sprite;
   - parts sheets: 8 (hair) / 6 (beard) / 8 (headwear) cells found.
4. `install` the set once all its sheets pass (a set may be installed with only sheet 1 at first; missing anims fall back). `install-parts` for parts (with `--ref` = that race × gender's sheet 1 folder).
5. When the first real set of a race × gender is installed, check `default_outfit` still points to an installed outfit for that race.
6. When the real `human_male_*` set exists, set `fallback_set` in `data/character_art.json` to it (edit through a one-line Python call, not by hand), then delete the placeholder set folder and its manifest entry.
7. Contact sheet (`sprite_capture.gd`) for every installed or changed set, all anims, with a sword and a bow; look at it.
8. Run the probes (`character_art_probe`, `character_sprite_probe`, `weapon_handling_probe`) → green.
9. Report to the human: what was installed, what failed the gate (with the reason), and what is still missing (sets × anims, hair/beard sheets), as a short table.
