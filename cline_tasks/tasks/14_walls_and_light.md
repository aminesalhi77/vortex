# TASK — Wall mining (hammers only) + player base light off

Two related changes that together make walls a real building layer and
make torches matter:

  1. Walls become mineable and placeable. The player mines a wall out
     with a hammer, gets the wall item, places it back. Today
     `dig_wall()` / `place_wall()` in `world_data.gd` have zero
     gameplay callers.
  2. The player no longer emits light by default. Torches, lanterns,
     braziers, lava and glowing tiles become the only light sources.
     No race currently emits light, so this is behaviourally inert
     today — but the trait math becomes additive so a future
     light-emitting race will still glow from a zero base.

Place this file at `cline_tasks/tasks/14_walls_and_light.md`.

---

## CONTEXT — verified in a prior investigation

**Hammers already exist.** 13 of them, one per pickaxe tier:
`wooden_hammer` (tier 1), `copper_hammer` (2), `meteorite_hammer` (2),
`iron_hammer` (3), `gold_hammer` (4), `mythril_hammer` (4),
`crystal_hammer` (5), `sporesteel_hammer` (6), `adamantite_hammer` (6),
`obsidian_hammer` (7), `emberite_hammer` (8), `aether_hammer` (8),
`vortexium_hammer` (9). Each has `tool_kind: "hammer"`, `tool_tier`,
`tool_power`. Icons exist at `assets/items/*_hammer.png`. This task
adds a `wall_power` field to each and wires the mining path — it
does not create new hammer items.

**No race emits light.** A full search of `data/races.json` for
`light_radius` and `dark_floor` returns zero results across all six
races (human, hollin, vessari, murrow, cindrel, hushed).

**The base light lives at** `scripts/entities/player_stats_runtime.gd:26`:
    const BASE_LIGHT_RADIUS := 8.0

and the trait push is around lines 126-128:
    (r as Object).set("player_light_radius", BASE_LIGHT_RADIUS * float(v.get("light_radius", 1.0)))
    (r as Object).set("player_light_min", float(v.get("dark_floor", 0.5)))

**Wall system** (shipped in tasks 44c + 08):
  - `grid.walls: PackedByteArray`, `id + 1`, 0 = no wall.
  - 17 wall types: `T_DIRT_WALL`=90, `T_STONE_WALL`=91,
    `T_DARK_STONE_WALL`=92, `T_CRYSTAL_WALL`=93, `T_FUNGAL_WALL`=94,
    `T_ASH_WALL`=95, `T_VOID_WALL`=96, plus 97–106 (arena walls, if
    present in the tree).
  - `WorldData.get_wall()` / `dig_wall()` / `place_wall()` /
    `load_wall_edits()` exist at `world_data.gd:266,286,296,307` but
    have zero gameplay callers.
  - `world.wall_changed(x, y, z)` signal exists.
  - `world_renderer.gd:1030` already polls `wall_edits` and rebuilds
    wall meshes on the `wall_changed` signal. Do not touch the
    renderer.
  - Wall tiles are in `TileGenerator.TYPES`, `IMAGE_TILES`,
    `Constants.PALETTES`, `Constants.tile_name()`.

**Mining entry point** is `scripts/entities/mining_controller.gd:142`
— `MiningController._is_valid_target` gates on
`tool_kind != "pickaxe"`, so a hammer is rejected today.

**Placement entry point** is `scripts/main.gd:753` — `_place_at()` →
`ItemRegistry.tile_for_item`.

**Item drop entry** is `scripts/main.gd:707` — `_on_tile_broken()` →
`ItemRegistry.item_for_tile(tile)` → spawns drop. Reuse this pattern
for wall drops.

**Probe baselines** (`cline_tasks/tools/run_tests.sh:34-61`):
lighting 18, cave 125, gameplay 28, ui 29, worldgen 34, ore 29.

---

## STEP 0 — INVESTIGATE

Paste raw output of each. Do not write code yet.

### 0.1 — The hammer list

```bash
python3 -c "
import json
d = json.load(open('data/items_catalog.json'))['items']
for i in d:
    if i.get('tool_kind') == 'hammer':
        print(i['id'], '| tier', i.get('tool_tier'), '| power', i.get('tool_power'), '| wall_power', i.get('wall_power'))
"
0.2 — Wall ids and names
bash
grep -n "^const T_.*_WALL :=" scripts/core/constants.gd
grep -n "T_.*_WALL: return" scripts/core/constants.gd
0.3 — Mining controller validity check
bash
sed -n '135,155p' scripts/entities/mining_controller.gd
0.4 — Placement entry
bash
sed -n '745,805p' scripts/main.gd
0.5 — Wall API
bash
grep -n "func get_wall\|func dig_wall\|func place_wall\|func load_wall_edits\|signal wall_changed\|var wall_edits" scripts/world/world_data.gd
0.6 — Light push site
bash
sed -n '10,30p' scripts/entities/player_stats_runtime.gd
sed -n '118,132p' scripts/entities/player_stats_runtime.gd
0.7 — Baselines
bash
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -2
godot --headless -s res://tests/save_probe.gd 2>&1 | tail -2
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -2
godot --headless -s res://tests/cave_probe.gd 2>&1 | tail -2
STEP 1 — wall_power on every hammer
In data/items_catalog.json, add "wall_power" to each of the 13
hammers. Set it equal to the existing tool_power for now.

Verify:

bash
python3 -c "
import json
d = json.load(open('data/items_catalog.json'))['items']
missing = [i['id'] for i in d if i.get('tool_kind') == 'hammer' and 'wall_power' not in i]
print('hammers missing wall_power:', missing)
"
Should print [].

STEP 2 — Wall items
Add one wall item per wall id (90–106, only ids that exist in the tree).
Pattern: <block_name>_wall_item, e.g. dirt_wall_item,
stone_wall_item, dark_stone_wall_item, etc.

json
{
  "id": "dirt_wall_item",
  "name": "Dirt Wall",
  "category": "placeable",
  "places_wall": 90,
  "stack_size": 999,
  "icon": "res://assets/items/dirt_wall_item.png",
  "icon_color": "#855c38",
  "desc": "A background wall. Place it behind you to build a room."
}
Recipes: 1 source block → 4 wall items, at the workbench:

json
{
  "id": "dirt_wall_item",
  "output": { "item_id": "dirt_wall_item", "count": 4 },
  "inputs": [ { "item_id": "dirt", "count": 1 } ],
  "station": "workbench",
  "unlocked_by_default": true
}
Skip a wall whose source block does not exist. Report every skip.

STEP 3 — Wall id → item id mapping
In scripts/items/item_registry.gd, add:

gdscript
const WALL_ITEMS := {
    90: "dirt_wall_item",
    91: "stone_wall_item",
    92: "dark_stone_wall_item",
    93: "crystal_wall_item",
    94: "fungal_wall_item",
    95: "ash_wall_item",
    96: "void_wall_item",
    # ... continue for 97-106 only if those wall ids actually exist
}
Read the ids from Step 0.2. Do not assume the full list.

STEP 4 — Wall mining in the raycast
MiningController._is_valid_target currently gates on
tool_kind != "pickaxe". Extend it:

If the held item's tool_kind == "hammer": target is valid when
world.get_wall(tx, 0, tz) != Constants.WALL_NONE.

If the held item's tool_kind == "pickaxe": unchanged — target is
a solid block.

Any other tool: current behaviour.

In the mine-progress completion path:

text
if held is hammer:
    var wall_id = world.get_wall(tx, 0, tz)
    if wall_id != WALL_NONE:
        var item_id = ItemRegistry.WALL_ITEMS.get(wall_id, "")
        world.dig_wall(tx, 0, tz)   # fires wall_changed
        if item_id != "":
            spawn drop of item_id at tile centre
Do not fall through to block mining when a hammer is held. A hammer
is for walls only.

STEP 5 — Wall placing in the placement raycast
In main.gd _place_at():

If the held item has places_wall (a wall item), route to a new
wall-placement branch:

target must not already have a wall — refuse if it does.

target must have a solid block or air adjacent (match the
existing block-placement adjacency rule).

world.place_wall(tx, 0, tz, item.raw["places_wall"]).

consume one item from the inventory.

Otherwise, existing block-placement path is unchanged.

Add as a sibling path. Do not modify block placement.

STEP 6 — Player base light off
In scripts/entities/player_stats_runtime.gd:

Line 26, change const BASE_LIGHT_RADIUS := 8.0 to 0.0.

Around lines 126-128, change the push from multiplicative to additive:

gdscript
if r is Object and "player_light_radius" in (r as Object):
    # Light is additive on a zero base, so a future race with a
    # light_radius trait glows from 0, and a race without it does not
    # glow at all. Do not make this multiplicative — with a 0 base, a
    # multiplier would erase the trait.
    var trait_light: float = float(v.get("light_radius", 0.0))
    var trait_floor: float = float(v.get("dark_floor", 0.0))
    (r as Object).set("player_light_radius", BASE_LIGHT_RADIUS + trait_light)
    (r as Object).set("player_light_min", trait_floor)
Also check scripts/world/world_renderer.gd:282-299 — the
LIGHT_RADIUS default. Set the base default to 0.0 there too if
it is currently non-zero and used as a fallback before the runtime
push fires.

Do not touch LIGHT_MIN or SOLID_FALLOFF or AIR_FALLOFF —
those are tuned elsewhere.

STEP 7 — Wall item icons
Create cline_tasks/art_tools/make_wall_item_icons.py:

Tabs, no RNG, deterministic, idempotent.

--src DIR, --out DIR, --preview PATH, --check.

For each <name>_wall_16x16.png in assets/tiles/vortex/:

Open the 16×16 image.
Upscale 2× to 32×32 with NEAREST.
Draw a 1px dark navy (#1a1a2e) outline around opaque pixels.
Save to assets/items/<name>_wall_item.png.
Print a table of source → output.

Run it. Expect one PNG per wall type.

Do not regenerate hammer icons — they already exist.

STEP 8 — Tests
Add to tests/gameplay_probe.gd (or a new
tests/wall_mining_probe.gd):

Every wall id has a matching entry in WALL_ITEMS.

Every wall item in the catalog has a matching recipe.

Every hammer has a wall_power field.

Mining a wall with a hammer drops the correct wall item.

Mining a wall with a pickaxe does nothing.

Mining a block with a hammer does nothing.

Placing a wall item creates an entry in world.wall_edits.

Placing a wall item where a wall already exists refuses.

Placing a wall item with nothing adjacent refuses.

wall_changed fires on dig and on place.

get_wall after dig_wall returns WALL_NONE.

get_wall after place_wall returns the placed id.

Save → load → placed walls persist.

BASE_LIGHT_RADIUS == 0.0.

A default human has player_light_radius == 0.0 after tick().

A fake race with light_radius: 2.0 gives
player_light_radius == 2.0.

Register the new probe in cline_tasks/tools/run_tests.sh if you
create one.

CONSTRAINTS
Tabs, not spaces, in GDScript and Python.

Type every variable. absf() / absi().

No randf() / randi().

Never sleep in any command.

Do not lower any existing probe's PASS count.

Do not change LIGHT_MIN, SOLID_FALLOFF, or AIR_FALLOFF.

Do not change worldgen.

Do not add new tiles or new wall types — use the existing ones.

Do not touch combat, armor, bosses, renown, existing weapons.

Append-only for item ids.

Save format stays backward compatible.

A hammer cannot mine blocks. A pickaxe cannot mine walls.

VERIFY
bash
godot --headless --import

godot --headless -s res://tests/gameplay_probe.gd
godot --headless -s res://tests/save_probe.gd
godot --headless -s res://tests/lighting_probe.gd
godot --headless -s res://tests/cave_probe.gd
godot --headless -s res://tests/worldgen_probe.gd

godot --headless --path . res://scenes/main.tscn --quit-after 400
# zero SCRIPT ERROR
Manual check:

Load a world at the surface. Confirm no player glow.

Place a torch. Confirm local light.

Craft a copper hammer.

Mine a wall behind an air tile. Confirm drop.

Place the wall item back. Confirm it renders.

Switch to pickaxe. Confirm it cannot mine walls.

Switch to hammer. Confirm it cannot mine blocks.

COMMIT
text
Walls: player mining and placing with hammers; player base light off
REPORT BACK
STEP 0 output, raw.

Every file changed, one line each.

Which walls got an item, which were skipped, and why.

Every verification command and its output.

Probe table baseline → final.

Boot check result.

Manual in-game check results.

git log -1 --format="%H %s" and git status --porcelain.

Anything you could not do and the exact blocker.

ORDER
STEP 0 — investigate, paste.

STEP 1 — wall_power.

STEP 2 — wall items + recipes.

STEP 3 — the mapping.

STEP 7 — icons.

STEP 4 — wall mining.

STEP 5 — wall placing.

STEP 6 — base light off.

STEP 8 — tests.

VERIFY.

COMMIT.

REPORT BACK.

text

## Step 2 — Verify the file exists

```fish
ls -la ~/Projects/vortex/cline_tasks/tasks/14_walls_and_light.md
Should print the file with a nonzero size. If it says "No such file," the paste didn't save — try again.
