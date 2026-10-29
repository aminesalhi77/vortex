# NPC Integration Plan — Vortex Town NPC System

**Project:** `/home/cheester/Projects/vortex`
**Source pack:** `~/Downloads/claude fable/npc/vortex_npc_pack/`
**Icons:** `~/Downloads/claude fable/npc/nano banana enhance/Nano bananapixel_art_portraits_pack/`

This plan covers all six task files (19a–19f). No code is written yet. Review this plan and tell me to proceed.

---

## Critical Constraints (from user)

1. **ICONS ONLY:** The dialogue UI and logic must ALWAYS use the `icon` path from `npcs.json`. Completely ignore the `happy`, `sad`, and `neutral` keys in the JSON. If a file is `.jpeg`, plan to load it as a `.jpeg` (Godot supports JPEG loading natively via ResourceLoader). Do NOT convert to PNG unless Godot cannot load JPEG.
2. **GUIDE NPC:** Acts like Terraria's Guide — gives progression-based tips when talked to (no pickaxe → craft a pickaxe; 0 bosses defeated → explore caves for Buried King).
3. **PLAN ONLY:** Do not write or edit any code yet.

---

## Step 1 — Asset Gathering

### 1.1 Portrait icons (Nano Banana pack)

| Source | Destination | Notes |
|--------|-------------|-------|
| `~/Downloads/claude fable/npc/nano banana enhance/Nano bananapixel_art_portraits_pack/*_icon.png` | `res://assets/npc/portraits/` | Copy as-is |
| `.../*_icon.jpeg` | `res://assets/npc/portraits/` | Copy as-is; Godot loads JPEG via ResourceLoader |

The `npcs.json` references portrait icons like `res://assets/npc/portraits/guide_icon.png`. Most NPCs have `.png` icons; `angler_icon.jpeg`, `arcanist_icon.jpeg`, `beastkeeper_icon.jpeg`, `blacksmith_icon.jpeg`, `chronicler_icon.jpeg`, `cook_icon.jpeg`, `druid_icon.jpeg`, `guide_icon.jpeg`, `gunsmith_icon.jpeg`, `healer_icon.jpeg`, `jeweler_icon.jpeg`, `mayor_icon.jpeg`, `prospector_icon.jpeg` (also has `.png`), `tailor_icon.jpeg`, `tinker_icon.jpeg`, `trader_icon.jpeg`, `wellkeeper_icon.jpeg` have `.jpeg` variants.

**Command plan:**
```bash
mkdir -p /home/cheester/Projects/vortex/assets/npc/portraits/
cp ~/Downloads/claude\ fable/npc/nano\ banana\ enhance/Nano\ bananapixel_art_portraits_pack/*_icon.* /home/cheester/Projects/vortex/assets/npc/portraits/
```

### 1.2 Pylon props (step19)

```bash
mkdir -p /home/cheester/Projects/vortex/assets/props/
mkdir -p /home/cheester/Projects/vortex/assets/items/
cp ~/Downloads/claude\ fable/npc/vortex_npc_pack/cline_tasks/files/step19/assets/props/pylon_*.png /home/cheester/Projects/vortex/assets/props/
cp ~/Downloads/claude\ fable/npc/vortex_npc_pack/cline_tasks/files/step19/assets/items/pylon_*.png /home/cheester/Projects/vortex/assets/items/
```

### 1.3 Data files (step19/data)

```bash
mkdir -p /home/cheester/Projects/vortex/data/npc/
cp ~/Downloads/claude\ fable/npc/vortex_npc_pack/cline_tasks/files/step19/data/npcs.json /home/cheester/Projects/vortex/data/npc/npcs.json
cp ~/Downloads/claude\ fable/npc/vortex_npc_pack/cline_tasks/files/step19/data/happiness.json /home/cheester/Projects/vortex/data/npc/happiness.json
cp ~/Downloads/claude\ fable/npc/vortex_npc_pack/cline_tasks/files/step19/data/shops.json /home/cheester/Projects/vortex/data/npc/shops.json
cp ~/Downloads/claude\ fable/npc/vortex_npc_pack/cline_tasks/files/step19/data/placeables_19.json /home/cheester/Projects/vortex/data/npc/placeables_19.json
cp ~/Downloads/claude\ fable/npc/vortex_npc_pack/cline_tasks/files/step19/data/items_catalog_19.json /home/cheester/Projects/vortex/data/npc/items_catalog_19.json
cp -r ~/Downloads/claude\ fable/npc/vortex_npc_pack/cline_tasks/files/step19/data/dialogue/ /home/cheester/Projects/vortex/data/npc/dialogue/
```

**Merge:** `placeables_19.json` items appended to `data/placeables.json`; `items_catalog_19.json` items appended to `data/items_catalog.json`. Dialogue JSON files placed under `data/npc/dialogue/`.

---

## Step 2 — Implementation Plan

### Architecture overview

All new scripts live under `scripts/npc/`. `Town` is a new autoload registered in `project.godot` (after `Bosses`). `NpcRegistry` is a static class (RefCounted, not autoload). `TownNPC` is a Node2D spawned into `entities_root` in `main.gd`.

### File inventory

| File | Purpose |
|------|---------|
| `scripts/npc/npc_registry.gd` | `class_name NpcRegistry` — loads `npcs.json`, validates, queries |
| `scripts/npc/town_state.gd` | `class_name Town` autoload — present NPCs, houses, flags, save/load, signals |
| `scripts/npc/town_npc.gd` | `class_name TownNPC` — Node2D + CharacterRig, wander/go-home/talk |
| `scripts/npc/housing.gd` | `class_name Housing` — room validation, housing check |
| `scripts/npc/wallet.gd` | `class_name Wallet` — copper/silver/gold coin math |
| `scripts/npc/npc_talk_ui.gd` | Talk window UI (bottom-left panel, portrait at 2x, typewriter) |
| `scripts/npc/npc_shop_ui.gd` | Shop window (buy/sell/buy-back, price rows) |
| `scripts/npc/happiness.gd` | `class_name Happiness` — biome/neighbour/crowding multiplier |
| `scripts/npc/pylon.gd` | Pylon placement/teleport logic |
| `scripts/npc/services/` | One GDScript per service (guide_tips, recipe_browser, town_report, etc.) |
| `tests/npc_probe.gd` | 35 checks (N1–N35) |
| `data/npc/npcs.json` | 20 NPC definitions |
| `data/npc/happiness.json` | Happiness multipliers |
| `data/npc/shops.json` | Shop inventories + trader config |
| `data/npc/dialogue/*.json` | 20 dialogue files |
| `data/npc/placeables_19.json` | 10 pylon placeable definitions |
| `data/npc/items_catalog_19.json` | 10 pylon item definitions |

---

### 2.1 NpcRegistry (`scripts/npc/npc_registry.gd`)

**Static class** (extends RefCounted, no autoload registration needed; used as `NpcRegistry.all()`).

**Responsibilities:**
- Loads `data/npc/npcs.json`
- `all() -> Array[Dictionary]` — returns all NPC definitions
- `get_def(id: String) -> Dictionary` — returns one NPC definition
- `item_tag(tag: String) -> Array[String]` — returns item ids for a tag key
- `biome_name(id: String) -> String` — returns human-readable biome name
- Validation on load:
  - Every NPC id unique
  - Every `npcs.*` relationship target exists as an npc id
  - Every `character.appearance` passes `CharacterData.normalize()` validation (push_error otherwise)

---

### 2.2 TownState / Town autoload (`scripts/npc/town_state.gd`)

Registered in `project.godot` as `Town="*res://scripts/npc/town_state.gd"`, loaded **after** `Bosses`.

**Persistent state (saved under world save key `"town"`):**
```gdscript
{
  "present": { id: { name: String, house: Vector2i or null, pos: Vector2, arrived_day: int } },
  "flags": { max_depth: int, placed_blocks: int },
  "pylons": [ {id: String, tile: Vector3i, biome: String}, ... ],
  "trader": { visited_days: Array[int], ledger: bool }  # 19f
}
```

**Methods:**
- `save_dict() -> Dictionary` — serializes town state
- `load_dict(d: Dictionary)` — restores town state (additive: missing `"town"` key → empty town)
- `npc_arrived(id)` signal, `npc_left(id)` signal, `town_changed` signal
- Tracks `flags.max_depth` (updated from player z each second)
- Tracks `flags.placed_blocks` (+1 per successful tile placement in `main.gd` `_place_at`)
- Name assignment on arrival: `names[hash(world_seed, id) % names.size()]` — deterministic per world seed

**Integration with SaveManager:**
- `SaveManager.build_world_data()` adds `"town": Town.save_dict()` to world.json
- `SaveManager.load_into()` calls `Town.load_dict(meta.get("town", {}))` after world is built
- `SaveManager.apply_player_state()` calls `Town.load_dict()` after player exists (for pos/houses referencing spawned NPCs)

---

### 2.3 TownNPC entity (`scripts/npc/town_npc.gd`)

**Node2D** with a child `CharacterRig` node.

**Setup:**
- `rig.set_character(def.character)` — uses NPC's appearance from `npcs.json`
- Scale like player (2/3) — `set_scale(Vector2(2.0/3.0, 2.0/3.0))`
- Faces left/right via `rig.set_facing()`

**State machine** (rolled when a state ends, seeded from NPC id + time via `RandomNumberGenerator` seeded with `id.hash() ^ time_seed`):
- `idle` (2–6 s) → `wander` (walk 2–8 tiles within 12 of home, turn at walls/ledges, never jump gaps > 1) → `idle` …
- **Night** (`DayNight.is_night()` or `Bosses.is_night()`): walk home and `stand` inside
- **Talking**: face the player, stop moving
- **Homeless**: wander near spawn

**Collision:** X then Y, uses `Constants.is_solid`, own small implementation (does not import `player.gd`). Gravity, 1-tile step-up.

**Speech bubbles:** Every 25–60 s when player within 12 tiles, show random line from `day`/`night`/`rain`/`happy`/`unhappy` lists, in boss `SpeechBubble` style (from `scripts/bosses/speech_bubble.gd`).

**Interaction:** Within 3 tiles + interact key (E) → `Town.open_talk(id)`. Small "E" prompt above head.

**Not damageable;** enemies ignore (combat groups exclude NPCs).

---

### 2.4 Spawning (in `main.gd`)

In `_build_entities()` or `_process`, for every present NPC in `Town.present`:
- If within `CHEST_SPAWN_RADIUS` (20 tiles) of player and no node exists → spawn `TownNPC`
- If beyond `CHEST_DESPAWN_RADIUS` (40 tiles) → queue_free the node (state stays in `Town`)

**Guide on new world:** `Town` marks Guide as present from day 0, standing at spawn position.

---

### 2.5 Housing check (`scripts/npc/housing.gd`)

`class_name Housing`, static. `check(world, x, z) -> Dictionary`.

**Algorithm:**
1. Iterative flood fill (explicit stack, never recursion) over non-solid cells from `(x, z)`, 4-way. Solid tiles stop it. A door object (`door`, `iron_door` from placeables.json) stops the fill and counts as the entrance. Other furniture objects are passable.
2. Abort as "too big / not enclosed" past 750 cells or when fill reaches a cell with open sky above it (`z >= top solid of column`).
3. Too small below 40 cells; interior must be at least 3 tall somewhere and 6 wide.
4. Needs anywhere inside: a **light** (torch, candle, lantern, crystal/spore/void torch, campfire), a **table** (table, workbench, alchemy table, sawmill, loom, anvil), a **chair** (chair, bed), and **>= 1 door**. Object tags come from `placeables.json` → add `housing` field: `"light" \| "table" \| "chair" \| "door"`.
5. Not already claimed by another NPC (one NPC per room).

**Return:** `{ok: bool, reason: String, cells: int, rect: Rect2i, furniture: {light, table, chair, door}}`

**Failure reasons:** "This room is missing a chair.", "This is not enclosed — I can see the sky.", "Too small. I need room to breathe.", "Someone already lives here."

**Data change:** Add `housing` field to relevant items in `data/placeables.json`.

---

### 2.6 Housing menu

Button in inventory screen → panel with:
- Every present NPC's 32×32 icon (from `icon` path) with house status
- "?" query tool — click any cell to see `check()` result
- Click NPC icon then a room to assign it (if valid)
- Banner (NPC icon on a flag, drawn by HUD) at top of each assigned room

---

### 2.7 Move-in conditions (arrival evaluator)

**One function** `evaluate_arrival(def: Dictionary, town: Town) -> bool`, reused by shops/services. Keys:
- `always: true` → always
- `coins_copper: n` → total coin value carried >= n (via Wallet.total)
- `housed_npcs: n` → count of present housed NPCs
- `placed_object: "item_id"` → one exists anywhere in loaded world (scan world.edits for tile matching item)
- `placed_blocks: n` → Town flag `placed_blocks`
- `defeated: "boss_id"` → `Bosses.is_defeated(id)`
- `counter: ["counter_name", n]` → `Bosses.counters[name] >= n`
- `item: "item_id"` → player carries item
- `item_tag: "tag"` → any item of `NpcRegistry.item_tag(tag)` carried
- `max_depth: n` → Town flag `max_depth`
- `any: [cond1, cond2, ...]` → true if one holds
- `visitor: true` → never moves in (19f Wandering Trader)

Unknown keys → false + `push_error`.

**Move-in schedule:** Every in-game hour, daytime only, one NPC per check. For each NPC in `npcs.json` order not present, not visitor, arrival condition true, and free valid house exists → assign house, spawn walking in from nearest screen edge, toast "`{name} the {title} has arrived!`" with icon.

Homeless NPCs (house destroyed) keep living in town and take next valid room automatically.

---

### 2.8 Guide Tips (Terraria's Guide)

**Service:** `guide_tips` on the Guide NPC.

**Function:** `GuideTips.get_tip() -> String` — checks player progression:
- No pickaxe in inventory → "You should craft a pickaxe."
- 0 bosses defeated → "Explore the caves to find the Buried King."
- Has pickaxe, Buried King defeated → tip for next ore/boss
- etc.

Implementation reads from `Bosses.defeated`, `Bosses.counters`, player inventory (via `Bosses.inventory()` or `Player.inventory`), and `Town.flags.max_depth`.

Tips are data-driven where possible; progression checks reference boss ids and item ids from JSON.

---

### 2.9 Talk UI (`scripts/npc/npc_talk_ui.gd`)

**Built in code**, using `UITheme`. Bottom-left panel.

**Layout:**
- Portrait: `icon` texture at 64×64, rendered at **2× size** (128×128), in an inset frame on the left
- **ALWAYS use `icon` path.** Ignore `happy`, `sad`, `neutral` keys entirely.
- Name plate: `"{name} the {title}"`
- Mood + price multiplier at top right (green ≤ 0.92, white ≤ 1.05, red above) — mood determined by multiplier thresholds from `happiness.json`
- Typewriter text in middle (40 chars/s, click to finish)
- Up to 3 happiness reasons under text (when Happiness button pressed)
- Button row: **Talk · Shop · {service names} · Happiness · Close**
- Esc closes; player cannot move while open

**Portrait mood:** From `happiness.json → moods`:
- multiplier ≤ 0.82 → ecstatic → `happy` portrait key
- ≤ 0.92 → happy → `happy`
- ≤ 1.05 → content → `neutral`
- ≤ 1.2 → unhappy → `sad`
- else → miserable → `sad`

**IMPORTANT:** The user rule says always use `icon` path. The mood/portrait selection above determines WHICH mood concept to show, but the actual texture loaded is always `def["icon"]`. The mood affects the tint/color overlay or text description, not a different texture file.

**Line picker (weighted pool, RNG seeded by world seed + day + npc id + talk count):**
| Source | Weight | When |
|--------|--------|------|
| `greet` | 3 | first line only |
| `progress` | 6 each | after boss defeated, not shown today |
| `storm`/`rain`/`snow` | 4 | current weather |
| `night` / `day` | 2 | by period |
| `happy` / `unhappy` | 3 | mult ≤ 0.92 / ≥ 1.08 |
| `biome_love` / `biome_hate` | 3 | living in that biome |
| `npc_love` / `npc_hate` | 3 | neighbour within 25 tiles |
| `crowded` / `alone` | 2 | > 3 / ≤ 1 neighbours |
| `lore` | 2 each | always |

Never repeat previous line. Placeholders: `{player}`, `{name}`, `{npc:<id>}`, `{biome}`, `{moon}`, `{day}`.

**Lore Codex hook:** `Town.lore_seen: Array[String]` — every `lore` line read is added.

---

### 2.10 Wallet (`scripts/npc/wallet.gd`)

`class_name Wallet`, static. Coins are items (`copper_coin`, `silver_coin`, `gold_coin`; 100 → 1 of next).

- `total(inventory) -> int` — copper value
- `pay(inventory, copper) -> bool` — all-or-nothing, makes change (removes fewest coins, gives change back as coin items)
- `give(inventory, copper)` — largest coins first

Never floats; all integer copper math.

---

### 2.11 Shops (`scripts/npc/npc_shop_ui.gd`)

**Right panel in talk UI mockups.**

- Rows: icon, name, price as `Xg Ys Zc` in gold/silver/copper colors
- Price = `entry.price × happiness multiplier` (19e; 1.0 until then), rounded to nearest copper, minimum 1
- Entries whose `when` fails: greyed with reason ("after Buried King", "at night", "full moon", "in the Desert", "town of 5")
- **Buy**: click; shift-click buys stack up to item's stack size if affordable
- **Sell**: drag or right-click inventory item; pays `price × sell_back_share (0.2)`; boss items and quest items cannot be sold
- **Buy back tab**: last 12 sold items this visit, at sell price
- Pylons appended at runtime (19e). Trader stock from 19f.

**`when` condition evaluator** (same keys as arrival evaluator plus: `night`, `day`, `rain`, `moon`, `biome`, `housed`).

---

### 2.12 Services (`scripts/npc/services/`)

One GDScript per service file. All data-driven where possible.

| Service | NPC | Implementation notes |
|---------|-----|---------------------|
| `guide_tips` | Guide | Progression-based tips (see 2.8) |
| `recipe_browser` | Guide | Opens 17e's browser on held item; skip button if 17e absent |
| `town_report` | Mayor | List of every NPC: icon, mood, multiplier, top 3 reasons |
| `housing_check` | Mayor | Runs `Housing.check` on room player stands in, reads reason aloud |
| `salvage` | Blacksmith | Metal tool/weapon/armour → half crafting bars from `recipes.json`; boss items refused |
| `buy_ore` | Prospectors | Buys ores at 1.5× sell price |
| `heal` | Healer | Full heal; price = missing HP × (1 + bosses defeated) copper; free under 10 HP missing |
| `cure` | Healer | Removes poison/burn/slow via existing `StatusEffects` API (read-only) |
| `gem_trade` | Jeweler | 2 of one gem → 1 of another (gems from `item_tags.any_gem`) |
| `hatch_egg` | Beastkeeper | Turns pet egg into pet item when pets system exists; until then explains it |
| `read_the_land` | Druid | For room player stands in: biome and which NPCs love/hate living there |
| `daily_fish` | Angler | Asks for one fish per day (seeded by day); reward = coins + random bait/potion |
| `restyle` | Tailor | Opens character customiser limited to clothes/colours for 50 silver |
| `translate` | Chronicler | Consumes `carved_tablet`/`ancient_scroll`/journal → Lore Codex entry + 1 renown |
| `lore_codex` | Chronicler | Codex screen (every lore line read + translated entries) |
| `recall` | Well-Keeper | Teleport to world spawn for 20 silver (fade like 18a sleep) |
| `well_lore` | Well-Keeper | Lists which of the nine sigils found |
| `counterfeit_coin` | Trader | 19f |

---

### 2.13 Happiness (`scripts/npc/happiness.gd`)

`class_name Happiness`, static.

**`biome_at(world, x, z) -> String`:**
- Above or within `SkyLayer.SURFACE_BAND_DEPTH` of surface → column's surface biome (`grid.biome` id → `verdant_hills, forest, desert, tundra`; before 14c every column is `verdant_hills`)
- Below: topsoil/stonebeds → `caverns`, crystal → `crystal`, fungal → `fungal`, ash → `ash`, mouth → `caverns`

**Multiplier (Terraria 1.4 rules):**
```
m = 1.0
m *= biome[love|like|dislike|hate] of house biome   (0.88 / 0.94 / 1.06 / 1.12)
for each other present NPC housed within 25 tiles:
    m *= npc[love|like|dislike|hate] if opinion exists (same factors)
n = neighbours within 25 tiles
if n <= 2:  m *= 0.95     # solitude
if n > 3:   m *= 1.05^(n-3)  # crowded
m = clamp(m, 0.75, 1.5)
```

- Homeless NPCs: 1.0, reason "I need a home."
- Trader: always 1.25 (fixed).
- Every factor recorded as reason string.
- Recomputed when NPC moves in/out or house changes, and every in-game hour.

**Golden examples (must match exactly):**
- Druid alone in Forest: 0.88 × 0.95 = **0.836**
- Druid in Forest with Alchemist + Beastkeeper neighbours: 0.88³ × 0.95 = 0.647 → **0.75** (clamp)
- Blacksmith in Tundra next to Arcanist + Stonemason: 1.12 × 1.12 × 0.88 × 0.95 = **1.0487**
- Merchant in Verdant Hills with 5 neighbours, no opinions: 0.88 × 1.05² = **0.9702**

---

### 2.14 Pylons

**Placeables** (from `placeables_19.json`): 10 pylons, tile ids 163–171, 2×2 footprint, one per biome + Well Pylon.

**Selling:** Every housed NPC (not Trader) with multiplier ≤ `pylon_max_mult` (0.90) adds their biome's pylon to shop at 10 gold. Well-Keeper also sells Well Pylon after `the_mouth` defeated.

**Placing:** Only in its own biome; one of each kind per world. Light from JSON.

**Working:** Biome pylon works when ≥ 2 housed NPCs within 60 tiles (`crowd_radius_tiles`). Well Pylon always works.

**Interacting with working pylon:** Opens Pylon menu: every other placed pylon with biome name, depth, works status. Choose one → screen fades (0.4 s), player appears on floor beside destination, fades in. Refused during boss fight or enemy within 8 tiles ("Something is too close.").

**Pylon state:** Just tiles; on load, scan `world.edits` for ids 163–171 and keep list in `Town`.

---

### 2.15 Wandering Trader

**Visits:** At each dawn, if ≥ 3 NPCs housed, roll 25% with RNG seeded by (world seed, day). On success Trader walks in from nearest screen edge to town centre (Mayor's house, else Guide's), stays until hour 9.0, then leaves. Toast "`{name} the Wandering Trader has arrived!`"

**Stock:** Rolled once per visit (same seed): 4 special weapons from `loot/special_weapons.json` (sources `chest` or `elite`, tier ≤ unlocked tier) + 2 extras from `extras` list. Price = computed × 1.25, never affected by happiness.

**Unlocked tiers:** none → 2, Buried King → 3, Choir → 4, Rotmother → 5, Mouth's Keeper → 7, First Visitor → 9.

Trader never takes a house, never sells pylons, leaves at dusk even mid-conversation.

**Counterfeit coin:** Service button "Show him a coin" when player carries `counterfeit_coin`. Plays service line, removes coin, closes window, calls Bosses summon for `grinning_trader` at Trader's position. Trader despawns (he is the boss). After boss defeated, his `progress` line plays on future visits (`traders_ledger` key makes him regular, honest vendor — price mult 1.0).

---

### 2.16 project.godot changes

Add to `[autoload]`:
```
Town="*res://scripts/npc/town_state.gd"
```

---

### 2.17 Save/load integration

`SaveManager.build_world_data()` — add `"town": Town.save_dict()` to data dict.
`SaveManager.load_into()` — after world edits loaded, call `Town.load_dict(meta.get("town", {}))`.
`SaveManager.apply_player_state()` — call `Town.load_dict()` if not already done (for NPC positions referencing spawned nodes).

Old saves without `"town"` key load empty town; Guide appears on first load.

---

### 2.18 Tests (`tests/npc_probe.gd`)

35 checks total (N1–N35). Register in `run_tests.sh` with `PASS>=35`.

**N1–N8** (19a): NPC loading, validation, uniqueness, determinism, save/load round-trip, TownNPC behavior.
**N9–N18** (19b): Housing validation, move-in conditions.
**N19–N23** (19c): Dialogue files, line picker determinism, progress lines, weather/night lines, portrait mood.
**N24–N28** (19d): Shop items, Wallet pay, when conditions, sell/buyback, services.
**N29–N32** (19e): Happiness golden examples, price multiplier, pylon rules, teleport.
**N33–N35** (19f): Trader visit rate, stock determinism/tier limits, counterfeit coin.

---

## Step 3 — Key Design Decisions

| Decision | Rationale |
|----------|-----------|
| Always use `icon` path, ignore `happy/sad/neutral` | User requirement. Godot loads JPEG natively; no conversion needed. |
| `Town` autoload after `Bosses` | Needs `Bosses.is_defeated()`, `Bosses.counters`, `Bosses.inventory()`. |
| `NpcRegistry` static, not autoload | Pure data loader; no state; matches `SaveManager` pattern. |
| TownNPC collision independent of player.gd | Task spec: "do not import player.gd". Reuses `Constants.is_solid`. |
| Happiness multiplier cached, recomputed hourly + on move | Avoids per-frame recomputation; matches Terraria behavior. |
| Pylon "works" = 2 NPCs within 60 tiles | Terraria 1.4 rule. |
| Trader price mult 1.25, never happiness-affected | From `shops.json` trader config. |
| Guide tips data-driven with hardcoded progression logic | Tips reference boss ids/item ids from JSON; logic checks `Bosses.defeated`/inventory. |

---

## Step 4 — Validation / Acceptance Criteria

1. New world: Guide stands at spawn.
2. Build house (walls, door, torch, table, chair), carry 5 silver → Merchant moves in.
3. Talk by day/night/rain; portrait uses `icon` texture at 2×.
4. House Druid in Forest next to Alchemist → "Ecstatic", sells Forest Pylon.
5. Build second town in Crystal Caverns with 2 NPCs + Crystal Pylon → teleport between them.
6. Mayor's town report lists every NPC with reasons.
7. Trader morning: rare weapons in stock; show counterfeit coin → Grinning Trader summoned.
8. All 35 `npc_probe` checks pass; all other suites unchanged or higher; `perf_walk` PERF PASS with 20 NPCs spawned.

---

**Next step:** Review this plan and tell me to proceed with implementation.