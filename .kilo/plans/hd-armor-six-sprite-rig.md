# HD Armor Pack Integration — Six-Sprite Rig Plan

## Context / findings from research

**Actual file paths (differ from user's stated paths):**
- `scripts/entities/character_rig.gd` (not `scripts/core/character_rig.gd`)
- `scripts/main.gd`
- `scripts/entities/player_body.gd` — owns `rig: CharacterRig` child named "Body"
- `scripts/entities/player_equipment.gd` — 4 slots (head, body, legs, feet), emits `equipment_changed(slot)`
- `assets/sprites/character/armor_hd/` — 913 HD sprites (not `ARMOR_HD_PACK/side_view/armor_hd/`)
- `data/armor_catalog.json` — item IDs like `iron_chestplate`, `abyssal_robe`, `ash_walkers_cloak_jerkin`
- `ARMOR_HD_PACK/ARMOR_IMPLEMENTATION_TASKS.md` and `reference/character_rig.PATCHED.gd` → **do not exist**

**armor_hd naming patterns confirmed (from directory listing):**
- Chest: `_chestplate`, `_plate`, `_robe` (also `_jerkin`, `_vestment`, `_coat`, `_shell` exist)
- Legs: `_leggings`, `_greaves`, `_breeches`
- Boots: `_boots`, `_treads`, `_slippers`, `_sandals`
- Arms: always `_arm_back` and `_arm_front`
- Head: `_helm`, `_helmet`, `_hood`, `_cowl`

Example base → files: `iron` → `iron_helmet.png`, `iron_chestplate.png`, `iron_leggings.png`, `iron_boots.png`, `iron_chestplate_arm_back.png`, `iron_chestplate_arm_front.png`
Example: `abyssal` → `abyssal_helm.png`, `abyssal_robe.png`, `abyssal_greaves.png`, `abyssal_boots.png`
Example: `ash_walkers_cloak` → `ash_walkers_cloak_cowl.png`, `ash_walkers_cloak_jerkin.png`, `ash_walkers_cloak_breeches.png`, `ash_walkers_cloak_treads.png`

**Current armor flow:** `main.gd:_update_armor_visuals()` → `player.Body.rig` (CharacterRig) → `rig.set_armor_piece(piece, art_key, main_ramp, accent_ramp, hair_mode)`. All armor sprites use `material_main` (palette shader `character_layer.gdshader`). Existing armor nodes: ArmorHelmet, ArmorChest, ArmorArmFront, ArmorArmBack, ArmorLegs, ArmorBoots within the 24-layer rig.

---

## Plan

### Task 1 — Add HD armor base-string resolution to `item_registry.gd`

Add a static helper that derives the HD armor base string from an equipped item ID, using the known slot suffixes. The base string is what gets passed to CharacterRig to look up `armor_hd/` textures.

- `static func armor_hd_base(item_id: String, slot: String) -> String`
- Strip the slot-specific suffix from the end of `item_id`:
  - head: try `_helm`, `_helmet`, `_hood`, `_cowl`
  - body: try `_chestplate`, `_plate`, `_robe`
  - legs: try `_leggings`, `_greaves`, `_breeches`
  - feet: try `_boots`, `_treads`, `_slippers`, `_sandals`
- Return the stripped base (e.g. `iron_chestplate` + "body" → `iron`; `abyssal_robe` + "body" → `abyssal`; `ash_walkers_cloak_jerkin` + "body" → `ash_walkers_cloak`).
- If no known suffix matches, return `item_id` unchanged (caller treats as no-HD).
- Do NOT modify `ItemDef` or the catalog JSON; derive purely from the id string.

**Why:** `main.gd` needs a base string to pass to CharacterRig; `item_registry.gd` is the natural home since it already owns item id lookups.

### Task 2 — Add 6 HD Sprite2D nodes + helper + loader to `character_rig.gd`

Add six new Sprite2D children of CharacterRig (created in `_init`, alongside existing layers):
- `HDArmBack`, `HDTorso`, `HDLegs`, `HDBoots`, `HDHead`, `HDArmFront`

Z-index ordering (relative, set via `z_index` or `z_as_relative`):
- `HDArmBack` = -2 (behind torso)
- `HDTorso` = -1
- `HDLegs` = 0
- `HDBoots` = 1
- `HDHead` = 2
- `HDArmFront` = 3 (in front of torso)

All six: `material = null` (bypass palette shader), `centered = false`, `texture_filter = NEAREST`, hidden by default.

Add constants:
- `HD_ART_DIR := "res://assets/sprites/character/armor_hd/"`
- `HD_CHEST_SUFFIXES := ["_chestplate", "_plate", "_robe"]`
- `HD_LEGS_SUFFIXES := ["_leggings", "_greaves", "_breeches"]`
- `HD_BOOTS_SUFFIXES := ["_boots", "_treads", "_slippers", "_sandals"]`
- `HD_HEAD_SUFFIXES := ["_helm", "_helmet", "_hood", "_cowl"]`
- `HD_PIECE_NODES := {"helmet": "HDHead", "chest": "HDTorso", "legs": "HDLegs", "boots": "HDBoots"}` plus arm nodes handled separately.

Add static helper:
- `static func _find_hd(base: String, suffixes: Array[String]) -> String` — for each suffix, check `ResourceLoader.exists(HD_ART_DIR + base + suffix + ".png")`; return the first matching full key (`armor_hd/<base><suffix>`), or `""` if none.

Add public method:
- `func load_hd_armor(base: String) -> void`
  - Resolve chest/legs/boots/head textures via `_find_hd` with the appropriate suffix list.
  - Resolve arms as `<base>_arm_back` / `<base>_arm_front` (always these two suffixes).
  - For each of the 6 nodes: set `texture` from the resolved key (or null if missing), set `visible = texture != null`.
  - Arms: chest texture drives the arm key (e.g. `iron_chestplate_arm_back`), falling back to `<base>_arm_back` if the chest variant is missing.
  - Clear nodes (texture=null, visible=false) for any piece with no match — never crash on missing files.
  - Call `apply()` / queue redraw so sprites render immediately.

Graceful fallback rules:
- Missing chest → try next suffix; if all missing, `HDTorso` hidden.
- Missing legs/boots/head → same per-piece, hidden.
- Missing arms → hidden (not fatal).
- Missing all → all six hidden, rig falls back to existing palette armor or player sprite.

### Task 3 — Route equipping through `main.gd` → `character_rig.gd`

Modify `main.gd:_update_armor_visuals()`:
- After the existing per-slot loop that calls `rig.set_armor_piece(...)` (palette armor), derive the base string via `ItemRegistry.armor_hd_base(item_id, slot)`.
- Track which slots have HD armor available. When any equipped piece has an HD base, call `rig.load_hd_armor(base)` once (using the "primary" base — e.g. the body/chest piece, or the first non-empty base among equipped slots).
- When a slot is emptied, recompute from remaining equipped pieces; if none have HD, call `rig.load_hd_armor("")` to clear all six HD sprites.
- Keep palette-armor path intact for armors without HD textures (backward compatibility).

Where to hook: `main.gd` line ~305 already connects `equip.equipment_changed.connect(_update_armor_visuals)`; `_update_armor_visuals` is also called once at boot (line ~308). No new signal needed.

### Task 4 — Validation (no code changes, verification steps)

- Confirm `ResourceLoader.exists("res://assets/sprites/character/armor_hd/iron_helmet.png")` etc. return true for known armors.
- Confirm `ItemRegistry.armor_hd_base("iron_chestplate", "body") == "iron"`.
- Confirm `ItemRegistry.armor_hd_base("abyssal_robe", "body") == "abyssal"`.
- Confirm `ItemRegistry.armor_hd_base("ash_walkers_cloak_jerkin", "body") == "ash_walkers_cloak"`.
- Confirm unknown/non-armor item returns a value that results in no HD textures (no crash).
- Confirm equipping a full set shows 6 HD sprites with correct Z order; equipping partial set shows only matched pieces; unequipping all hides all six.

---

## Open decisions (to confirm before implementation)

1. **Primary base selection** when multiple equipped pieces have different bases (e.g. mixing sets): use the body/chest piece's base as primary, or load each piece's HD texture independently by its own base? Recommended: load each of the 6 slots independently using that slot's item base — this supports mix-and-match. The `load_hd_armor(base)` signature would then need to accept a dictionary of slot→base, or be called per-piece. The plan currently assumes a single base; recommend per-slot bases instead.

2. **HD vs palette coexistence:** when HD textures exist for a piece, should the palette armor node for that slot be hidden? Recommended: yes — hide the corresponding `Armor*` node when the HD counterpart is shown, to avoid double-drawing.

3. **Positioning:** HD sprites are full-frame (48x72, origin at feet). Should they be positioned at rig origin (0,0) and follow `scale.x`/facing only, or follow per-frame animation anchors? Recommended: position at rig origin, follow facing via `scale.x`, no per-frame offset — simplest and matches "side-view armor pack" intent.

4. **Existing plan file:** `HD_ARMOR_INTEGRATION_PLAN.md` already exists in `.kilo/plans/` and takes a different approach (reuses palette armor nodes). This plan supersedes it for the 6-sprite approach; the old plan can be archived or left as reference.

---

## Files to modify (implementation phase)

1. `scripts/items/item_registry.gd` — add `armor_hd_base()` static helper.
2. `scripts/entities/character_rig.gd` — add 6 HD Sprite2D nodes, suffix constants, `_find_hd()`, `load_hd_armor()`.
3. `scripts/main.gd` — `_update_armor_visuals()` derives base string(s) and calls `rig.load_hd_armor()`.

No changes to `data/armor_catalog.json`, `ItemDef`, or asset files required for this plan (assets already in place).