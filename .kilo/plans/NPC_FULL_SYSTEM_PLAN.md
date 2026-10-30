# Full NPC System Implementation Plan (Tasks 19a–19f)

**Project:** `/home/cheester/Projects/vortex`
**Plan file:** `.kilo/plans/NPC_FULL_SYSTEM_PLAN.md`

## Current State (already implemented)

| Component | Status |
|-----------|--------|
| `npc_registry.gd` | ✅ Loads npcs.json, all()/get_def()/item_tag()/biome_name()/validate() |
| `town_state.gd` | ✅ Autoload "Town", present/houses/flags, arrival evaluation, save/load, signals |
| `town_npc.gd` | ✅ CharacterRig, wandering AI, night behavior, speech bubbles, collision |
| `housing.gd` | ✅ Iterative flood fill room check, returns ok/reason/furniture |
| `wallet.gd` | ✅ Coin math (total/pay/give), integer copper |
| `npc_shop_ui.gd` | ✅ Buy/sell panel, item rows, price display |
| `services/guide_tips.gd` | ✅ Progression-based tips |
| `ui/npc_talk_ui.gd` | ✅ Talk UI, icon portrait at 2×, typewriter effect, buttons |
| `project.godot` | ✅ Town autoload registered (after Bosses) |
| `save_manager.gd` | ✅ "town" key save/load integration |
| `main.gd` | ✅ Guide spawn at world spawn, NPC spawn/despawn by distance, hourly arrivals |
| `constants.gd` | ✅ Furniture tile IDs (147–162), PALETTES colors, T_DOOR_OPEN |
| `item_registry.gd` | ✅ PLACEABLE dict, tile_to_item() reverse lookup |
| `world_renderer.gd` | ✅ Furniture overlay drawing with PNG textures |
| Data files | ✅ npcs.json (20), shops.json, happiness.json, dialogue/ (20), placeables_19.json, items_catalog_19.json |
| Assets | ✅ Portrait icons (mix of .png/.jpeg), props/items copied |

## Remaining Work (what this plan covers)

### 1. Portrait JPEG → PNG conversion (asset prep)
Some portrait icons are `.jpeg` (angler, arcanist, beastkeeper, blacksmith, chronicler, cook, druid, guide, gunsmith, healer, jeweler, mayor, tailor, tinker, trader, wellkeeper). Godot loads JPEG natively, but the plan from earlier phases said to convert. Either:
- Keep `.jpeg` as-is (Godot handles it natively) — zero code changes
- OR convert to `.png` with ImageMagick and delete `.jpeg` files

**Recommendation:** Keep `.jpeg` as-is. Godot's ResourceLoader handles JPEG natively. No conversion needed.

### 2. Happiness system (19e core)
**New file:** `scripts/npc/happiness.gd` (`class_name Happiness`, static)

- `biome_at(world, x, z) -> String` — surface biome or subsurface biome (caverns/crystal/fungal/ash/mouth)
- `multiplier(npc_id, house_x, house_z) -> {mult, reasons}` — Terraria 1.4 rules using happiness.json factors:
  - biome love/like/dislike/hate (0.88/0.94/1.06/1.12)
  - neighbour love/like/dislike/hate within 25 tiles (same factors)
  - solitude (≤2 neighbours → ×0.95)
  - crowded (>3 neighbours → ×1.05^(n-3))
  - clamp to [0.75, 1.5]
- Homeless NPCs: mult=1.0, reason="I need a home."
- Trader: mult=1.25 (fixed)
- Cache results; recompute on move-in/move-out/house change and every in-game hour
- Golden examples must match exactly (Druid alone in Forest = 0.836, etc.)

### 3. Talk UI integration with Happiness (19c completion)
**File:** `scripts/ui/npc_talk_ui.gd`

- `_get_happiness_multiplier()` — currently returns hardcoded 1.0; must call `Happiness.multiplier()` for the NPC's house
- Mood portrait: multiplier ≤0.92 → happy, ≤1.05 → neutral, else sad (from happiness.json moods)
- Line picker weighted pool: greet/progress/weather/night/day/happy/unhappy/biome_love/biome_hate/npc_love/npc_hate/crowded/alone/lore
- RNG seeded by (world seed, day, npc id, talk count) for deterministic replay
- Never repeat previous line
- `{npc:<id>}` placeholder: skip line if target NPC not present
- Happiness button shows up to 3 reason strings

### 4. Shop UI completion (19d)
**File:** `scripts/npc/npc_shop_ui.gd`

- Price = entry.price × happiness multiplier, rounded to nearest copper, min 1
- `when` condition support for moon, biome, housed (currently only after/night/day/rain/housed partially)
- Greyed entries with reason text for failed `when` conditions
- Buy-back tab: last 12 sold items this visit, at sell price
- Shift-click to buy stack up to item stack size
- Pylons appended at runtime (19e)
- Sell price = price × sell_back_share (0.2); boss/quest items unsellable

### 5. Housing menu + move-in improvements (19b completion)
**File:** `scripts/main.gd` — `_update_town_arrivals()`

Current code is basic — spawns NPC at player pos without house validation. Must:
- Use `Housing.check()` to validate rooms before assigning
- Spawn NPC walking in from nearest screen edge (not at player pos)
- One NPC per room enforcement
- Cached candidate house list rebuilt when tiles change in a room rect
- Homeless NPCs (house destroyed) take next valid room automatically

**New UI:** Housing panel in inventory screen — NPC icons with house status, "?" query tool, click NPC then room to assign, banner flag above assigned rooms.

### 6. Services (19d)
**New files:** `scripts/npc/services/` — one GDScript per service:

| Service | NPC | Implementation |
|---------|-----|---------------|
| `guide_tips` | Guide | ✅ Already exists |
| `recipe_browser` | Guide | Open 17e's browser on held item; skip if 17e absent |
| `town_report` | Mayor | List all NPCs: icon, mood, multiplier, top 3 reasons |
| `housing_check` | Mayor | Run Housing.check on player's room, read reason aloud |
| `salvage` | Blacksmith | Metal item → half crafting bars from recipes.json; boss items refused |
| `buy_ore` | Prospectors | Buy ores at 1.5× sell price |
| `heal` | Healer | Full heal; price = missing HP × (1 + bosses defeated) copper; free <10 HP missing |
| `cure` | Healer | Remove poison/burn/slow via StatusEffects API |
| `gem_trade` | Jeweler | 2 of one gem → 1 of another |
| `hatch_egg` | Beastkeeper | Explain pet egg system (pets not yet implemented) |
| `read_the_land` | Druid | Biome of room + which NPCs love/hate it |
| `daily_fish` | Angler | Request one fish per day; reward coins + bait/potion |
| `restyle` | Tailor | Character customiser (clothes/colours only) for 50 silver |
| `translate` | Chronicler | Consume tablet/scroll → lore entry + 1 renown |
| `lore_codex` | Chronicler | Codex screen (lore lines read + translated entries) |
| `recall` | Well-Keeper | Teleport to world spawn for 20 silver |
| `well_lore` | Well-Keeper | List found sigils |
| `counterfeit_coin` | Trader | 19f |

Each service is a static class with a `run(npc_id, ...)` method called from the talk UI's service_requested signal.

### 7. Pylons (19e)
**File:** `scripts/npc/pylon.gd` (or integrate into town_state.gd)

- Pylon tile IDs 163–171 already in Constants; EXTRA_TILES already includes them
- Selling: every housed NPC (not Trader) with multiplier ≤0.90 sells their biome's pylon at 10 gold
- Well-Keeper sells Well Pylon after The Mouth defeated
- Placing: only in own biome; one of each kind per world; 2×2 footprint; light from JSON
- Working: biome pylon works when ≥2 housed NPCs within 60 tiles
- Interacting with working pylon: pylon menu (biome name, depth, works status), choose → fade (0.4s), teleport player beside destination
- Refused during boss fight or enemy within 8 tiles
- Pylon state: scan `edits` for tile IDs 163–171 on load, keep list in Town

### 8. Wandering Trader (19f)
**File:** `scripts/npc/trader.gd` (or integrate into town_state/main)

- Dawn visits: if ≥3 housed NPCs, roll 25% with RNG seeded by (world seed, day)
- Trader walks in from nearest screen edge to town centre (Mayor's house, else Guide's)
- Stays until hour 9.0, then leaves
- Stock: 4 special weapons (tier ≤ unlocked) + 2 extras; price ×1.25, never happiness-affected
- Unlocked tiers: none→2, Buried King→3, Choir→4, Rotmother→5, Mouth's Keeper→7, First Visitor→9
- Counterfeit coin: service button "Show him a coin" → summon `grinning_trader` boss at Trader's pos, trader despawns
- After boss defeated: `traders_ledger` key → honest vendor, price mult 1.0

### 9. NPC Probe tests (19f)
**New file:** `tests/npc_probe.gd`

35 checks total (N1–N35):
- N1–N8: NPC loading, validation, uniqueness, determinism, save/load round-trip, TownNPC behavior
- N9–N18: Housing validation, move-in conditions
- N19–N23: Dialogue files, line picker determinism, progress lines, weather/night lines, portrait mood
- N24–N28: Shop items, Wallet pay, when conditions, sell/buyback, services
- N29–N32: Happiness golden examples, price multiplier, pylon rules, teleport
- N33–N35: Trader visit rate, stock determinism/tier limits, counterfeit coin

Register in `run_tests.sh` with `PASS>=35`.

### 10. project.godot — no changes needed (Town already autoloaded)

## Architecture Notes

- **Renderer**: Manual `_draw()` in WorldRenderer; furniture drawn as colored quads from PALETTES with optional PNG overlay via `_draw_furniture_overlay()` using `draw_texture_rect()`.
- **Talk UI buttons**: Built in code in `_rebuild_buttons()`. Iterates over `def.get("services", [])` plus `["Talk", "Happiness", "Close"]`. Meta stored via `set_meta`/`get_meta` (Bug B already fixed).
- **NPC movement**: Manual `global_position` updates in `_walk_toward()`, collision via `_is_solid_at()` checking `WorldData.get_tile()`. Body-height offset check already applied (Bug D fixed).
- **Happiness**: New static class; no autoload needed. Called from talk UI, shop UI, pylon logic.
- **Services**: Static classes in `scripts/npc/services/`; dispatched from talk UI's `service_requested` signal.

## Proposed Fix/Order

1. **Happiness class** (`scripts/npc/happiness.gd`) — foundation for talk mood, shop prices, pylons
2. **Talk UI happiness integration** — wire `Happiness.multiplier()` into `_get_happiness_multiplier()`, mood portrait, reason strings
3. **Shop UI completion** — happiness price multiplier, `when` conditions (moon/biome), buy-back tab, greyed entries
4. **Housing menu + move-in fixes** — proper house validation, screen-edge spawning, one NPC per room
5. **Services** — 16 new service scripts + dispatch from talk UI
6. **Pylons** — selling, placement, working condition, teleport menu, state tracking
7. **Wandering Trader** — dawn visits, stock rolling, counterfeit coin, grinning_trader summon
8. **npc_probe.gd** — 35 checks, register in run_tests.sh
9. **Verify & import check** — `godot --headless --import` must be clean

## Risks

- **Happiness biome_at()**: Depends on `SkyLayer.SURFACE_BAND_DEPTH` and `grid.biome` — verify these exist in WorldData/grid. Before 14c every column is `verdant_hills`, so the system still works with one surface biome.
- **Pylon teleport**: Needs fade-in/out (0.4s) — verify existing fade system (18a sleep) can be reused.
- **Trader summon**: `grinning_trader` summon entry point in bosses.gd — verify it exists; if not, emit `Town.trader_unmasked` signal and add one-line hook in bosses.gd.
- **Portrait .jpeg files**: Godot loads JPEG natively via ResourceLoader; no conversion needed unless Godot rejects them.
- **Shop `when` conditions**: Moon/biome checks need Weather/DayNight/biome APIs — verify availability.

## Estimated scope

- Happiness class: ~80 lines
- Talk UI integration: ~30 lines (modify existing)
- Shop UI completion: ~60 lines (modify existing)
- Housing menu + move-in: ~120 lines (modify main.gd + new UI)
- Services: ~400 lines (16 new scripts)
- Pylons: ~100 lines
- Wandering Trader: ~80 lines
- npc_probe.gd: ~200 lines
- Total: ~1,070 lines across ~22 files

## Validation Plan

1. `godot --headless --import` — no Parse/Script/Compile errors
2. Game boots to main menu without NPC print spam
3. New world: Guide stands at spawn
4. Build house (walls, door, torch, table, chair), carry 5 silver → Merchant moves in
5. Talk to NPCs by day/night/rain — portraits smile/frown with mood
6. House Druid in Forest next to Alchemist → "Ecstatic", sells Forest Pylon
7. Build second town in Crystal Caverns with 2 NPCs + Crystal Pylon → teleport between them
8. Mayor's town report lists every NPC with reasons
9. Trader morning — rare weapons in stock; show counterfeit coin → Grinning Trader summoned
10. All 35 npc_probe checks pass; all other suites unchanged or higher; perf_walk PERF PASS with 20 NPCs
