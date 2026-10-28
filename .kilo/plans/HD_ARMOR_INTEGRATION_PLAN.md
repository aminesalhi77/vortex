# HD Armor Pack Integration Plan

## Overview
Integrate the HD Armor Pack (103 inventory icons + 913 side-view sprites + manifest) replacing grayscale templates with full-color HD sprites.

---

## Step 1 — File Copy Operations

### 1.1 Copy Inventory Icons
```
Source: ~/Downloads/claude fable/armors side view/ARMOR_HD_PACK/inventory_icons/*.png
Dest:   /home/cheester/Projects/vortex/assets/items/
```
- 103 PNG files (32x32 icons)
- Import settings: **Compress → Lossless**, **Mipmaps off**

### 1.2 Copy Side-View Sprites
```
Source: ~/Downloads/claude fable/armors side view/ARMOR_HD_PACK/side_view/armor_hd/*.png
Dest:   /home/cheester/Projects/vortex/assets/sprites/character/armor_hd/
```
- 913 PNG files (48x72, facing right, origin at 24,72)
- Import settings: **Compress → Lossless**, **Mipmaps off**

### 1.3 Copy Manifest
```
Source: ~/Downloads/claude fable/armors side view/ARMOR_HD_PACK/armor_hd_manifest.json
Dest:   /home/cheester/Projects/vortex/data/armor_hd_manifest.json
```
- Used for `hair_mode` lookup on helmets

---

## Step 2 — Patch `character_rig.gd`

### 2.1 Add HD_PREFIX Constant (after line 33, near ART_DIR)
```gdscript
const ART_DIR := "res://assets/sprites/character/"
const HD_PREFIX := "armor_hd/"   # full-colour single-frame armor art, bypasses the palette shader
const SHADER_PATH := "res://assets/shaders/character_layer.gdshader"
```

### 2.2 Modify `_refresh_keys()` (lines 425-441)

**Current code (lines 427-435):**
```gdscript
for layer: String in _sprites:
	var s: Sprite2D = _sprites[layer]
	var key: String = str(_keys.get(layer, ""))
	var tex: Texture2D = null
	if not key.is_empty():
		tex = band_texture(key, height_delta) if LOWER_LAYERS.has(layer) else texture_for(key)
	s.texture = tex
	s.region_enabled = KIND[layer] in ["lower", "upper"]
	s.visible = tex != null
```

**Replace with:**
```gdscript
for layer: String in _sprites:
	var s: Sprite2D = _sprites[layer]
	var key: String = str(_keys.get(layer, ""))
	var tex: Texture2D = null
	if not key.is_empty():
		if key.begins_with(HD_PREFIX):
			tex = texture_for(key) if height_delta == 0 or not LOWER_LAYERS.has(layer) else ImageTexture.create_from_image(_band_frame(image_for(key), height_delta))
		else:
			tex = band_texture(key, height_delta) if LOWER_LAYERS.has(layer) else texture_for(key)
	s.texture = tex
	var hd: bool = key.begins_with(HD_PREFIX)
	s.material = null if hd else material_main
	s.region_enabled = KIND[layer] in ["lower", "upper"] and not hd
	s.visible = tex != null
```

### 2.3 Modify `apply()` (after line 617, after `s.offset = Vector2.ZERO`)

**Insert after line 617 (`s.offset = Vector2.ZERO`):**
```gdscript
if str(_keys.get(layer, "")).begins_with(HD_PREFIX):
	var hd_off := Vector2i.ZERO
	if k == "upper":
		hd_off = _off
	elif k == "hair":   # helmet: follow the head anchor relative to the idle pose it was drawn on
		hd_off = _v(uA.get("head", [25, 20])) + _off - _v(anchors_for(fit, "upper", "idle", 0).get("head", [25, 20]))
	s.position = top_left + Vector2(hd_off + po)
	continue
```

---

## Step 3 — Patch `main.gd` → `_update_armor_visuals()`

### 3.1 Load Manifest at Start of Function
```gdscript
func _update_armor_visuals(_slot: String = "") -> void:
	print("[ARMOR] called")
	# ... existing equip/body/rig checks ...

	# Load HD armor manifest for hair_mode lookup
	var hd_manifest: Dictionary = {}
	var manifest_path: String = "res://data/armor_hd_manifest.json"
	if ResourceLoader.exists(manifest_path):
		var json_text: String = FileAccess.get_file_as_string(manifest_path)
		var parse_result: Variant = JSON.parse_string(json_text)
		if parse_result is Dictionary and parse_result.has("pieces"):
			for piece: Variant in parse_result["pieces"]:
				if piece is Dictionary and piece.has("id") and piece.has("hair_mode"):
					hd_manifest[str(piece["id"])] = str(piece["hair_mode"])
```

### 3.2 Swap Art Key Logic (inside the equipped items loop, around line 1137-1189)

**Current logic builds `art_key` from template paths. Replace with HD key:**

```gdscript
# Build HD art key
var hd_key: String = "armor_hd/" + item_id

# Get hair_mode from manifest for helmets
var hd_hair_mode: String = "full"
if piece == "helmet" and hd_manifest.has(item_id):
	hd_hair_mode = hd_manifest[item_id]

# Use HD key instead of template key
rig.set_armor_piece(piece, hd_key, main_ramp, accent_ramp, hd_hair_mode)
```

**Remove or skip the entire template key building block (lines 1137-1183) and the texture existence check (lines 1170-1183).**

---

## Step 4 — Add World-Set Items to `data/items_catalog.json`

### 4.1 World Sets Requiring New Entries (19 sets, 76 pieces)

| Set | New Pieces (slot) | Existing Pieces |
|---|---|---|
| `abyssal` | abyssal_helm (head), abyssal_boots (feet) | abyssal_robe (body), abyssal_greaves (legs) |
| `ashwarden` | ashwarden_helm (head), ashwarden_plate (body), ashwarden_boots (feet) | ashwarden_greaves (legs) |
| `barkskin` | barkskin_helm (head), barkskin_plate (body), barkskin_greaves (legs) | barkskin_boots (feet) |
| `boiler` | boiler_helm (head), boiler_plate (body), boiler_boots (feet) | boiler_greaves (legs) |
| `chitin` | chitin_helm (head), chitin_plate (body), chitin_boots (feet) | chitin_greaves (legs) |
| `chorister` | chorister_hood (head), chorister_leggings (legs), chorister_slippers (feet) | chorister_robe (body) |
| `finery` | finery_cap (head), finery_coat (body), finery_leggings (legs) | finery_boots (feet) |
| `glass` | glass_hood (head), glass_leggings (legs) | glass_robe (body), glass_slippers (feet) |
| `keeper` | keeper_helm (head), keeper_greaves (legs), keeper_boots (feet) | keeper_plate (block, ignored) |
| `mossbone` | mossbone_helm (head), mossbone_plate (body), mossbone_boots (feet) | mossbone_greaves (legs) |
| `pilgrim` | pilgrim_jerkin (body), pilgrim_breeches (legs) | pilgrim_hood (head), pilgrim_treads (feet) |
| `psalm` | psalm_helm (head), psalm_greaves (legs), psalm_boots (feet) | psalm_plate (block, ignored) |
| `resonant` | resonant_helm (head), resonant_plate (body), resonant_boots (feet) | resonant_greaves (legs) |
| `rime` | rime_helm (head), rime_greaves (legs), rime_boots (feet) | rime_plate (block, ignored) |
| `rimeguard` | rimeguard_helm (head), rimeguard_boots (feet) | rimeguard_plate (body), rimeguard_greaves (legs) |
| `unwritten` | unwritten_veil (head), unwritten_vestment (body), unwritten_sandals (feet) | unwritten_wraps (legs) |
| `visitor` | visitor_plate (body), visitor_boots (feet) | visitor_hood (head), visitor_greaves (legs) |
| `vortex` | vortex_helm (head), vortex_plate (body), vortex_boots (feet) | vortex_greaves (legs) |
| `wreck` | wreck_helm (head), wreck_plate (body), wreck_greaves (legs) | wreck_boots (feet) |

### 4.2 Item Entry Template
```json
{
  "id": "<item_id>",
  "name": "<Display Name>",
  "category": "armor",
  "desc": "<Description>",
  "stack_size": 1,
  "slot": "<head|body|legs|feet>",
  "defense": <int>,
  "tier": <int>,
  "icon": "res://assets/items/<item_id>.png",
  "icon_color": "<hex from manifest or sibling>",
  "icon_accent": "<hex from manifest or sibling>",
  "armor_set_id": "<set_id>",
  "class_affinity": "<warrior|mage|ranger|summoner>"
}
```

### 4.3 Example: Abyssal Set New Entries
```json
{
  "id": "abyssal_helm",
  "name": "Abyssal Helm",
  "category": "armor",
  "desc": "Forged in the lightless deep.",
  "stack_size": 1,
  "slot": "head",
  "defense": 8,
  "tier": 4,
  "icon": "res://assets/items/abyssal_helm.png",
  "icon_color": "#1a1014",
  "icon_accent": "#4a3a5a",
  "armor_set_id": "abyssal",
  "class_affinity": "warrior"
},
{
  "id": "abyssal_boots",
  "name": "Abyssal Boots",
  "category": "armor",
  "desc": "Forged in the lightless deep.",
  "stack_size": 1,
  "slot": "feet",
  "defense": 4,
  "tier": 4,
  "icon": "res://assets/items/abyssal_boots.png",
  "icon_color": "#1a1014",
  "icon_accent": "#4a3a5a",
  "armor_set_id": "abyssal",
  "class_affinity": "warrior"
}
```

### 4.4 Defense/Tier Guidelines by Set Type
| Set Category | Tier | Head | Body | Legs | Feet |
|---|---|---|---|---|---|
| Ore (copper, iron, silver, gold, mythril, adamantite, crystal, emberite, vortexium) | 2-9 | 2-10 | 4-18 | 2-10 | 2-10 |
| Class sets (120 sets) | 1-5 | 1-8 | 2-15 | 1-8 | 1-8 |
| World sets (19 sets) | 3-6 | 4-10 | 8-18 | 4-10 | 4-10 |

---

## Step 5 — Verification Checklist

### 5.1 File Operations
- [ ] All 103 icons copied to `assets/items/` with correct import settings
- [ ] All 913 sprites copied to `assets/sprites/character/armor_hd/` with correct import settings
- [ ] Manifest copied to `data/armor_hd_manifest.json`

### 5.2 Code Changes
- [ ] `HD_PREFIX` constant added to `character_rig.gd`
- [ ] `_refresh_keys()` handles HD prefix (loads texture directly, disables shader, disables region)
- [ ] `apply()` handles HD prefix (adjusts position for chest/helmet, continues)
- [ ] `_update_armor_visuals()` loads manifest, uses HD keys, passes `hair_mode` from manifest

### 5.3 Catalog Entries
- [ ] 76 new items added to `items_catalog.json` for 19 world sets
- [ ] Each entry has correct `icon` path, `armor_set_id`, `slot`, `defense`, `tier`

### 5.4 Runtime Testing
- [ ] Equip full abyssal set → verify HD sprites render correctly (no palette shader artifacts)
- [ ] Equip helm with `hair_mode: "hidden"` → verify hair hidden
- [ ] Equip helm with `hair_mode: "partial"` → verify hair shows partially
- [ ] Walk/run → chest/arms/helmet follow body bob
- [ ] Short/tall heights → HD legs/boots stretch correctly
- [ ] Facing left → HD art flips with `scale.x`
- [ ] Inventory → new icons appear for 51 class-set heads

---

## Known Limitations (from ARMOR_IMPLEMENTATION_TASKS.md)

1. **Single idle frame per piece** — legs/boots stay in idle pose during walk/run; arms stay idle during attacks
2. **Fit is per body type** — drawn for average build; other fits may need small offsets
3. **CPU thumbnails** (`render_index`/`colorize`/`thumbnail`) assume index-map art — HD keys show wrong colors; skip `armor_hd/` keys or composite as plain RGBA
4. **Frame height** — head sits ~2px from top of 48x72 frame; tall features (plumes, horns) kept short

---

## Manifest Structure Reference

```json
{
  "version": 1,
  "frame": [48, 72],
  "origin": [24, 72],
  "facing": "right",
  "art_dir": "res://assets/sprites/character/armor_hd/",
  "icon_dir": "res://assets/items/",
  "pieces": [
    {
      "id": "abyssal_helm",
      "set": "abyssal",
      "slot": "head",
      "rig_piece": "helmet",
      "rig_key": "armor_hd/abyssal_helm",
      "files": ["abyssal_helm.png"],
      "hair_mode": "hidden",
      "new_inventory_icon": true
    },
    ...
  ]
}
```

---

## Files to Modify

1. `/home/cheester/Projects/vortex/scripts/entities/character_rig.gd` — 3 edits
2. `/home/cheester/Projects/vortex/scripts/main.gd` — `_update_armor_visuals()` rewrite
3. `/home/cheester/Projects/vortex/data/items_catalog.json` — 76 new item entries
4. File copies (3 operations)

---

**Plan created. Ready for implementation.**