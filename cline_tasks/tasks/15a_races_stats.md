# Task 15a — Races, classes, the stats pipeline and the character block (data only)

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
No dependencies. First task of the task-15 pack (`15_INDEX.md`). Read **`15_character_creation.md` §1, §2.1–2.2, §4 and §5** first — it is the authority for every number here.

## What the user wants (read this before anything else)
The player gets a people, a calling and a look. This task lays the foundation the other seven build on, **without changing anything you can see in game**:
- six races (Human, Hollin, Vessari, Murrow, Cindrel, Hushed), each with lore, traits that do real things, a starting item and a signature moment; four classes (Warrior, Mage, Ranger, Summoner);
- every customisation option of §2.1 (22 type categories, 15 colour categories, per-race lists) and every colour ramp of §2.2;
- `PlayerStats`: every stat computed from scratch from race, class, level, gear, buffs and the situation — never from appearance;
- `CharacterData`: the character block of §4.1 with the §4.2 rules (string ids, defaults, warnings, version check), names, randomize, the 8×32 palette;
- `docs/CHARACTER_CREATION.md`: the design doc plus the enriched lore, trait texts, voice, speech and the decisions this pack made.

## What is in the package
Copy `cline_tasks/files/step15a/` into the project root (same paths).

| File | What |
|---|---|
| `data/stats_base.json` | the 25 stats of §1.2 with base values, units, clamps, which system reads each one |
| `data/races.json` | 6 races: lore (3 paragraphs), tagline, wants, fears, silhouette, average height, posture numbers, stat mods (add / pct / final), flags, situational rules, traits with card text + effect + budget, looks (§1.5 lists), defaults, starting item, signature moment, name rules |
| `data/classes.json` | 4 classes: §5.1 bonuses as mod sets, style, weapon, blurb, weapon family (swing / cast / aim) |
| `data/character_options.json` | every type and colour category of §2.1: options, per-race / per-gender lists, defaults (★), tabs, which fields are race-specific, randomize weights |
| `data/character_palettes.json` | the 32 palette slots (§2.2) with shade counts, and 162 hand-tuned ramps (skin, hair, eyes, cloth, leather, metal, features, patterns, ink…) |
| `scripts/entities/player_stats.gd` | `PlayerStats` (RefCounted) — the 11-step pipeline |
| `scripts/core/character_data.gd` | `CharacterData` (RefCounted, all static) — the character block |
| `tests/character_probe.gd` | 84 checks |
| `docs/CHARACTER_CREATION.md` | the enriched design doc (sections 0–8 unchanged + Parts II–VII) |

## What changes in existing files

1. **`scripts/core/game_session.gd`** (autoload `GameSession`)
   - Under `var character_draft: Dictionary = {}` add the full block:
     ```gdscript
     # Task 15a: the full character block (15_character_creation.md §4.1). Empty until
     # the creation screen confirms one; character_draft stays for older callers.
     var character: Dictionary = {}
     ```
   - `character_name()` returns `character.name` when `character` is set, else the old draft name. `character_class()` keeps returning the **display name** ("Warrior") — from `CharacterData.class_info(id).name` when `character` is set. Add three accessors:
     ```gdscript
     # Lower-case id ("warrior"), what PlayerStats and classes.json use.
     func character_class_id() -> String:
     	if not character.is_empty():
     		return str(character.get("class", ""))
     	return str(character_draft.get("class", "")).to_lower()

     func has_character() -> bool:
     	return not character.is_empty()

     # The confirmed character, or a default Human built from the old draft,
     # so a run that skips the creation screen still has a valid block.
     func character_or_default() -> Dictionary:
     	if not character.is_empty():
     		return character
     	return CharacterData.new_character("human", "male", character_class_id(), character_name())
     ```
   Keep every line other tasks added to this file (renown, save slots, boss flags…).
2. **`cline_tasks/tools/run_tests.sh`** — add `character_probe:60:15a` to the `TESTS` list.

### Saving (task 07) — manual, 4 lines
If task 07's save code is in your project, add the character block next to the player data:
```gdscript
# saving
data["character"] = GameSession.character_or_default()
# loading (before the player is built)
var n: Dictionary = CharacterData.normalize(data.get("character", {}))
if n["ok"]:
	GameSession.character = n["character"]
for w in n.get("warnings", []):
	push_warning(w)
```
A newer `version` is refused (`ok` false, `error` set); missing fields get defaults, unknown ids fall back to the race default with a warning (§4.2). If your save has a probe (`save 86`), add one check: save, load, compare the character block.

## How it works (debug reference)

**`PlayerStats`** — `value = (base + Σadd) · (1 + Σpct) · Πfinal`. All pct mods (race, class, level, gear, buffs, situational) share one additive pool, which is how a Hollin Ranger walks at 150 · (1 − 0.12 + 0.30) = **177** px/s and a Human Ranger at **195** (§1.3 examples). Order (§5.2): 1 base → 2 race → 3 class → 4 level → 5 talents → 6 equipment → 7 buffs → 8 situational → 9 final → 10 flags → 11 clamp.

| Call | Does |
|---|---|
| `PlayerStats.compute(character, ctx)` (static) | → `{values, flags, sources}`; pure, ~0.05 ms |
| `stats.update(character, ctx)` | the same, stored in `stats.values / flags / sources` |
| `stats.value(id, fallback)`, `stats.has_flag(id)` | reads |
| `PlayerStats.damage_mult(values, "melee")` | shared `damage` + the category's add |
| `PlayerStats.source_total(sources, stat, "race:")` | the character sheet's breakdown |
| `PlayerStats.condition(when, ctx)` | situational rules: `in_water`, `underground`, `surface` (needs `ctx.underground` known), `crawling`, `in_lava` |
| `PlayerStats.light_hook` (static bool) | false until 15f's 2-line renderer hook exists; light traits then use their fallbacks (§1.4) |

`ctx` keys are all optional; a missing key means "not known", so no situational rule fires on it. Mod sets look like `{source, add: {}, pct: {}, final: {}, flags: []}`. `sources` lists only the stats a source actually touches.

**`CharacterData`** — `new_character(race, gender, class, name)`, `normalize(d)` → `{ok, character, warnings, error}`, `to_json` / `from_json` (bad JSON → `ok` false, no engine error spam), `allowed(field, race, gender)`, `default_appearance(race, gender)`, `switch_race(app, race)` (resets only race-specific fields), `switch_gender(app, race, gender)`, `randomize(rng, app, race, locks, tab)` (seeded; harmonious scheme most of the time, a wild one now and then; contrast stays legible), `palette_image(app)` (8×32 RGBA8; rows = slots, columns = shades), `palette_rows(app)`, `set_armor_row(img, slot, ramp)`, `random_name(rng, race)`, `clean_name` / `is_valid_name` (Unicode letters, 1–20 chars).

Palette rules worth knowing when something looks off: slot 30 `hair_back` carries the hair colour (or the highlight colour for two-tone styles); slot 7 `hair_highlight` columns 0–2 are "tips" and 3–5 "streak" — the unselected group equals hair shades 2–4; pattern slots 2–4 are only ever painted over skin shades 2–4.

## Known limits (systems that don't exist yet)
- Levels, talents and gear feed `ctx.level_mods / talents / equipment`; until those systems pass them, those steps add nothing.
- Situational context and live recomputing arrive in 15f; this task only provides the pipeline.
- Hollin's "Glassbones"-style future traits (fall damage, etc.) are listed in the doc as "once it exists": they're in the trait text, not in the numbers.

## Tested
On the October 2 snapshot (Godot 4.7.2):

| Probe | Expected |
|---|---|
| `character_probe` (new) | **PASS=84 FAIL=0**: Human = base; every race 1–3 positives + 1–3 negatives with budget ±1; Hollin Ranger 177 / Human Ranger 195; flags beat numbers; appearance never changes stats (1,000 random looks); 1,000 recomputes identical and < 0.1 ms; dict and JSON round trips; missing → defaults; unknown / foreign-race id → race default + warning; higher version refused; name rules; ids unique; every race has 8 skins, 3 patterns, 4 heads × 2 genders, 4 ears, features (Human none); every ramp has its slot's shade count |
| every existing probe | unchanged (nothing in game changes) |

## Steps
1. Copy `cline_tasks/files/step15a/` into the project root.
2. Edit `game_session.gd` as above (keep other tasks' lines).
3. Add the save lines if task 07 is in.
4. Add `character_probe:60:15a` to `run_tests.sh`.
5. Import (`godot --headless --path . --import`), run `godot --headless --path . -s res://tests/character_probe.gd`, then `bash cline_tasks/tools/run_tests.sh` → **ALL GREEN**.

## Visual failure list
Nothing should look different in game after this task.
- The game looks or plays differently → something outside the list above was edited; revert it.
- `SCRIPT ERROR` mentioning `CharacterData` or `PlayerStats` at boot → a class name clashes with an existing script; search the project for another `class_name CharacterData` / `PlayerStats`.
- `character_probe` fails "appearance never changes stats" → a stat read from `appearance`; the pipeline must only read race, class and ctx.
- Main menu shows the class in lower case → `character_class()` was changed to return the id; it returns the display name, `character_class_id()` returns the id.

## Commit message
```
Task 15a: races, classes, stats pipeline, character block (data only)

Six races and four classes with the doc's numbers and new lore, every
customisation option and colour ramp, PlayerStats (11-step pipeline, flags
beat numbers, appearance never changes stats) and CharacterData (string ids,
§4.2 save rules, randomize, names, palette). GameSession gains `character`.
No visible change yet.
```
