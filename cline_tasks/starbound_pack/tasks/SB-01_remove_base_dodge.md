# SB-01 — Dodge only from gear

**Goal:** the dodge roll is not a base move any more. A player can roll only while wearing gear that grants it. Everything else about the roll (distance, i-frames, cooldown, crawl-height hitbox) stays as task 15e built it.

## Read first
`scripts/entities/player_motion.gd` (dodge section), `scripts/entities/player.gd` (`_reset_locomotion_state`), `scripts/entities/player_equipment.gd`, `data/armor_catalog.json` (30 pieces have `stats.dash_distance`), `data/movement_feel.json` → `dodge`.

## Rule
- **Granted** when any equipped piece (all equipment slots, accessories included when they exist) has `raw.stats.dash_distance > 0` **or** `raw.grants_dodge == true`.
- **Distance** = `movement_feel.dodge.base_distance × (1 + Σ dash_distance)` over equipped pieces. Time, i-frames and cooldown from `movement_feel.dodge`.
- Without the grant: Ctrl and double-tap do nothing (no sound, no animation, no i-frames).

## Steps
1. `PlayerMotion`: add
   ```gdscript
   # 0.0 = no gear grants the roll; otherwise the distance multiplier (1 + sum of dash_distance).
   static func dodge_grant(p: Node) -> float:
   	var eq: Node = p.get_node_or_null("PlayerEquipment")
   	if eq == null or not eq.has_method("get_all_equipped"):
   		return 0.0
   	var total: float = 0.0
   	var granted: bool = false
   	for slot: Variant in (eq.call("get_all_equipped") as Dictionary):
   		var id: String = str((eq.call("get_all_equipped") as Dictionary)[slot])
   		var def: ItemDef = ItemRegistry.get_item(id)
   		if def == null:
   			continue
   		var d: float = float((def.raw.get("stats", {}) as Dictionary).get("dash_distance", 0.0))
   		if d > 0.0 or bool(def.raw.get("grants_dodge", false)):
   			granted = true
   			total += d
   	return 1.0 + total if granted else 0.0
   ```
   (Read `get_all_equipped()`'s real return shape first and adapt the loop to it.)
2. `can_dodge(p)` also requires `dodge_grant(p) > 0.0`.
3. Replace the `DODGE_*` constants with values read once from `data/movement_feel.json` (`dodge` block); `DODGE_DIST` becomes `base_distance × dodge_grant(p)` at `start_dodge`, stored in a meta (`dodge_len`) that `update_dodge` / `dodge_velocity` use instead of the constant.
4. `update_dodge`: return before reading Ctrl / double-tap when `dodge_grant(p) == 0.0` (the timers above it still tick).
5. Keybind menu: keep the "Dodge" binding, but show the hint "(needs gear that grants dodge)" next to it.
6. Creation screen preview: remove the "Dodge" preview button from `ANIM_BUTTONS` in `scripts/ui/character_select.gd` (SB-09 rebuilds that screen anyway).
7. Probe `tests/dodge_gear_probe.gd` (follow the style of the existing probes; register it in `cline_tasks/tools/run_tests.sh`):
   - no gear: `start_dodge` returns false; Ctrl press never sets `dodging`.
   - equip one piece with `dash_distance` 0.04: roll starts; distance 96 × 1.04 ± 2 px on open ground.
   - two such pieces: 96 × 1.08 ± 2 px.
   - i-frames 0.26 s, cooldown 0.8 s unchanged; never ends inside tiles (reuse the 15e fuzz with gear equipped).

## Done when
Probe green, ALL GREEN, boot clean. In game without gear: Ctrl does nothing. With a dash piece: the roll works as before.
