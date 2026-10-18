# SB-01b — Rename the races (real names, own identities)

**Goal:** the five peoples become **Dwarf, Elf, Orc, Demon, Alien** (Human stays) everywhere: ids, files, texts, saves. Each keeps its gameplay traits (they already fit), except one Orc trait swap. Do this BEFORE any art is generated, so art files use the new ids.

| Old id | New id | Display | Plural |
|---|---|---|---|
| hollin | dwarf | Dwarf | Dwarves |
| vessari | elf | Elf | Elves |
| murrow | orc | Orc | Orcs |
| cindrel | demon | Demon | Demons |
| hushed | alien | Alien | Aliens |

## Read first
`cline_tasks/starbound_pack/data/races_v2.json` (new names, lore, faces, trait names, lines), `cline_tasks/starbound_pack/tools/rename_races.py` (docstring), `scripts/core/character_data.gd` (load / migration), `scripts/core/save_manager.gd`.

## Steps
1. Commit first. Dry run: `python cline_tasks/starbound_pack/tools/rename_races.py` and read its summary.
2. `python cline_tasks/starbound_pack/tools/rename_races.py --apply`. It renames ids in data / scripts / scenes / tests / assets, renames files and folders (voice files `assets/audio/voice/player/<race>_*`, the v2 character art, their `.import` files), writes the new texts into `data/races.json` and the race lines into `data/player_speech.json`, applies the Orc change (Soft Hands −10 % damage → **Thick Skull −40 max mana**, budget unchanged) and fixes the known plurals.
3. **Save migration:** in `CharacterData` where a character dict is loaded (`from_dict` / migrate), add
   ```gdscript
   const RACE_RENAME := {"hollin": "dwarf", "vessari": "elf", "murrow": "orc", "cindrel": "demon", "hushed": "alien"}
   ```
   and map `race` plus every appearance value that contains an old id (`skin_hollin_granite` → `skin_dwarf_granite`, `hollin_m_heavy_brow` → ...: replace the substring). Do the same in any other loader that stores a race id (search `"race"` in `scripts/core/save_manager.gd` and `scripts/core/game_session.gd`).
4. Read `.test_logs/rename_review.txt`: every line where a display name changed in prose. Fix grammar the script could not (plurals, "a Elf" → "an Elf"), and rewrite any remaining old-flavour sentence about a race so it fits the new identity (`races_v2.json` lore is the reference). The "leftovers" section must be empty or only English words.
5. `godot --headless --path . --import`, then fix every `SCRIPT ERROR` the import or boot shows (a missed id in a `match` or a hard-coded path).
6. Update the probes that hard-code race ids or numbers (`tests/character_probe.gd`, `race_probe.gd`, voice / speech probes...): ids renamed, and the Orc's stats now have −40 max mana and no −10 % damage (re-derive the expected numbers from `PlayerStats.compute`, do not guess).
7. `docs/CHARACTER_CREATION.md`: add one line at the top: "Races renamed by SB-01b: Hollin→Dwarf, Vessari→Elf, Murrow→Orc, Cindrel→Demon, Hushed→Alien. Lore and looks: cline_tasks/starbound_pack/data/races_v2.json and ART_PROMPTS.md."
8. Probe `tests/race_rename_probe.gd`: no data file mentions an old id; the 6 race ids load with names Human/Dwarf/Elf/Orc/Demon/Alien; a saved character with `race: "hollin"` and `skin: "skin_hollin_granite"` loads as `dwarf` / `skin_dwarf_granite`; every voice file referenced by `data/player_voice.json` exists (or is listed as missing in the same way as before the rename, nothing new missing).

## Done when
In the creator the six cards read Human, Dwarf, Elf, Orc, Demon, Alien with their new lore; an old save loads; probe green, ALL GREEN, boot clean.
