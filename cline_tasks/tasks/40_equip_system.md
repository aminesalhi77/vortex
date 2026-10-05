# Task 40 — Equip system: four working armor slots and the active set

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Task 36 must already be applied. Apply this before 37.

## What the user wants (read this before anything else)
The four equipment slots beside the portrait (head, body, legs, feet) are decorative today. Make them real:
- right-click armor in the bag to wear it; left/right-click a worn piece to take it off; drop a piece from the cursor onto its slot;
- defense of the worn pieces sums into the player's defense;
- when all four slots hold pieces of the **same** set, that set's bonus switches on — mixed sets give no bonus;
- the HUD shows the active bonus's name;
- the save keeps what is worn.

If your project already has task 16 (armor equip), keep its UI and make it call `PlayerEquipment` — the rest of the pack only talks to `player.equipment`.

## How it works
`PlayerEquipment` (`scripts/entities/player_equipment.gd`) is a RefCounted owned by the player as `player.equipment`.

| Call | Does |
|---|---|
| `slot_of(item_id)` (static) | `head`/`body`/`legs`/`feet` for any armor piece, `""` otherwise (shields are `offhand`, refused) |
| `equip(item_id)` | wears it; returns the id it replaced (`""` if none), or `null` if it cannot be worn |
| `unequip(slot)` | returns the removed id |
| `equip_from_inventory(inv, area, index)` | moves one piece from a bag cell onto the body; the old piece goes back to that cell. Refuses if it would lose anything |
| `unequip_to_inventory(inv, slot)` | moves the worn piece into the bag; refuses if the bag is full |
| `total_defense(ctx)` | worn defense + set bonus flat defense, x set bonus defense multiplier |
| `piece_stat(name)` | sum of a per-piece class stat over the worn pieces (e.g. `melee_damage`) |
| `minion_slots_bonus()` | whole minion slots from the summoner pieces' fractional `minion_count` |
| `active_set`, `bonus_name()`, `bonus_text()` | the complete set, if any |
| `effects` | the `ArmorEffects` engine once task 39 is in (loaded by path, so this task works alone) |
| `to_dict()` / `from_dict(d)` | save / load |

Signals: `changed` on any change, `set_changed(set_id)` when the active set changes.

Base ore armor (iron helmet etc.) can be worn too; it simply has no set bonus.

## Inventory sheet
`scripts/ui/inventory_ui.gd` gets four edits (all made by the apply script):
1. the four `_make_deco_slot(TIN_EQUIP, ghost)` slots become `_make_equip_slot(slot, ghost)`: the ghost art still shows while the slot is empty, the worn piece's icon shows otherwise;
2. `on_slot_right_pressed()`: right-click on armor in the bag (with nothing on the cursor) wears it;
3. `refresh()` also refreshes the equipment slots; `setup()` listens to `player.equipment.changed`;
4. new functions at the end of the file: `_make_equip_slot`, `_on_equip_input`, `on_equip_pressed`, `_try_equip_from`, `_refresh_equip`.

## HUD
`PlayerArmor` (task 37) draws one line, top-left under the HUD: `Set bonus: First Blood`, and for signature sets `   [F] ready` / `[F] 42s`. Move it into your HUD scene when you like; read `player.equipment.bonus_name()` and `player.equipment.effects.cooldown_left()`.

## Saving
This zip has no save system, so this step is manual. In your task 07 save code:

```gdscript
# when saving
data["equipment"] = player.equipment.to_dict()
# when loading, after the inventory is restored
player.equipment.from_dict(data.get("equipment", {}))
```

`to_dict()` is `{"version": 1, "equipped": {"head": id, ...}, "active_set": id}`. `from_dict()` re-checks every id: an unknown item or one in the wrong slot is dropped with a warning, the rest load, and the active set is recomputed from what was actually loaded — a hand-edited save cannot fake a bonus. If your save has its own probe (`save 86` in your baselines), add one check: save with a full set worn, load, compare `equipped` and `active_set`.

## Files created
- `scripts/entities/player_equipment.gd`

## Files edited
- `scripts/entities/player.gd` — one line after `var inventory`: `var equipment: PlayerEquipment = PlayerEquipment.new()`
- `scripts/ui/inventory_ui.gd` — the four edits above
- `cline_tasks/tools/run_tests.sh` — `armor_probe` minimum raised to 90

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 40` (use `--check` first).
2. Add the two save lines above to your save code.
3. Import, then `run_tests.sh`.

## Done when
- `armor_probe` PASS >= 90 (its equipment checks switch on): empty start, defense sum, set detection, mixed sets off, shields refused, bag round trip, save round trip through JSON, bad save entries dropped.
- In game: right-click a T0 piece in the bag and it appears in its slot; wear all four Berserker's Harness pieces and the HUD reads `Set bonus: First Blood`; swap one for another set's piece and the line disappears.
- Every existing baseline unchanged.

## Commit message
```
Task 40: equip system — four live armor slots, set detection, save hook

PlayerEquipment owns head/body/legs/feet, sums defense, detects a full class
set and exposes it to the HUD and the set-bonus engine. The inventory sheet's
equipment slots now wear and remove armor; right-click wears from the bag.
```
