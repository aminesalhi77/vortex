class_name StructurePass
extends GenPass

# Base for every structure stamper (structures pack). A stamper builds the
# sites structures_plan gave its family and nothing else: it may read tiles
# inside its own claim to fit a site, never outside it, so disabling one
# stamper never moves another family's buildings.

const C := preload("res://scripts/world/gen/worldgen_config.gd")
const L := preload("res://scripts/world/gen/structures/structure_lib.gd")

# Site row layout (see p27_structures_plan.gd).
const S_FAMILY := 0
const S_VARIANT := 1
const S_STYLE := 2
const S_LAYER := 3
const S_X := 4
const S_Z := 5
const S_W := 6
const S_H := 7
const S_SEED := 8
const S_FLIP := 9
const S_EXTRA := 10

const NO_FIT := Vector2i(-999999, -999999)

var family_id: String = ""
var built: int = 0				# sites built this run (probes and the timing report read it)
var skipped: int = 0			# sites that found no fit


func _init(name_: String, family_: String) -> void:
	super(name_, 7)
	family_id = family_


func fam() -> Dictionary:
	return L.family(family_id)


func sites(grid: WorldGrid) -> Array:
	var out: Array = []
	for s: Array in (grid.plans.get("structures_plan", {}) as Dictionary).get("sites", []):
		if String(s[S_FAMILY]) == family_id:
			out.append(s)
	return out


func run(grid: WorldGrid) -> void:
	built = 0
	skipped = 0
	for s: Array in sites(grid):
		if build(grid, s):
			built += 1
		else:
			skipped += 1


# Subclasses override. Return false when the site was dropped.
func build(grid: WorldGrid, site: Array) -> bool:
	return true


func layer_name(site: Array) -> String:
	return C.LAYER_NAMES[int(site[S_LAYER])]


# Per-layer value of a family field that is either a scalar or {layer: value}.
func per_layer(key: String, site: Array, def: Variant) -> Variant:
	var v: Variant = fam().get(key, def)
	if v is Dictionary:
		var d: Dictionary = v
		var layer: int = int(site[S_LAYER])
		if d.has(layer_name(site)):
			return d[layer_name(site)]
		if d.has(str(layer)):
			return d[str(layer)]
		return def
	return v
