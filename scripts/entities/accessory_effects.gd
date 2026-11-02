class_name AccessoryEffects
extends RefCounted

# ============================================================
#	AccessoryEffects — the effect schema, evaluated
# ============================================================
# Pure static helpers shared by PlayerAccessories, PlayerFlight and
# AccessoryTriggers. An accessory's "effects" (data/accessories.json) is:
#
#   add / pct / final : {stat: number}     -> a PlayerStats mod set
#   flags             : [flag]             -> PlayerStats flags
#   immune            : [status id]        -> StatusEffects ids it blocks
#   abilities         : {name: {params}}   -> PlayerFlight / AccessoryTriggers
#   when              : [{"if": {cond}, add/pct/final/flags/abilities}]
#   on_hit / on_kill / on_hurt : [trigger] -> AccessoryTriggers
#   info              : [info id]          -> AccessoryInfoHUD
#
# Conditions are AND-ed. ctx is the dictionary PlayerStatsRuntime builds each
# tick (see PlayerStatsRuntime.situational_ctx()).

# How two copies of the same ability combine (different items, same ability).
const ABILITY_RULES := {
	"double_jump": {"jumps": "sum", "power": "max"},
	"dash": {"distance": "max", "cooldown": "min", "air": "or", "iframes": "max", "damage": "max"},
	"rocket": {"time": "max", "speed": "max"},
	"slow_fall": {"fall": "min"},
	"wall_cling": {"slide": "min", "jump": "or"},
	"water_walk": {},
	"lava_walk": {},
	"lava_charm": {"time": "max"},
	"second_wind": {"cooldown": "min", "heal": "max"},
	"respawn_at_death": {},
	"quick_respawn": {"time": "min"},
	"low_gravity": {"mult": "min"},
	"reflect": {"chance": "max"},
}

# Tile groups for the "on_tile" condition (the tile under the feet, or the
# liquid the feet stand in).
const TILE_GROUPS := {
	"grass": [Constants.T_GRASS, Constants.T_SWAMP_GRASS],
	"moss": [Constants.T_MOSS_STONE],
	"mud": [Constants.T_MUD],
	"ice": [Constants.T_ICE],
	"snow": [Constants.T_SNOW],
	"ice_stone": [Constants.T_ICE_STONE],
	"honey": [Constants.T_HONEY],
	"sand": [Constants.T_SAND, Constants.T_DUNE_SAND, Constants.T_HARDENED_SAND],
	"stone": [Constants.T_STONE, Constants.T_DARK_STONE, Constants.T_DEEP_STONE],
	"spore": [Constants.T_SPORE_SOIL, Constants.T_MYCELIUM, Constants.T_SPORE_BLOCK],
	"ash": [Constants.T_ASH, Constants.T_ASH_STONE],
}


static func tile_group(tile: int) -> String:
	for g: String in TILE_GROUPS:
		if (TILE_GROUPS[g] as Array).has(tile):
			return g
	return ""


# True when every key of cond holds in ctx. An unknown key, or a key ctx does
# not state, is false: a condition never fires on missing information.
static func condition(cond: Dictionary, ctx: Dictionary) -> bool:
	for k: String in cond:
		var v: Variant = cond[k]
		match k:
			"hp_below":
				if not ctx.has("hp_frac") or float(ctx["hp_frac"]) >= float(v):
					return false
			"hp_above":
				if not ctx.has("hp_frac") or float(ctx["hp_frac"]) <= float(v):
					return false
			"mana_below":
				if not ctx.has("mana_frac") or float(ctx["mana_frac"]) >= float(v):
					return false
			"full_hp":
				if not ctx.has("hp_frac") or (float(ctx["hp_frac"]) >= 0.999) != bool(v):
					return false
			"surface":
				if not ctx.has("underground") or (not bool(ctx["underground"])) != bool(v):
					return false
			"day":
				if not ctx.has("night") or (not bool(ctx["night"])) != bool(v):
					return false
			"grounded":
				if not ctx.has("airborne") or (not bool(ctx["airborne"])) != bool(v):
					return false
			"band":
				var bands: Array = v if v is Array else [v]
				if not bands.has(str(ctx.get("band", ""))):
					return false
			"on_tile":
				var groups: Array = ctx.get("on_tile", [])
				var hit: bool = false
				for g: Variant in (v as Array):
					if groups.has(g):
						hit = true
				if not hit:
					return false
			"in_water", "in_lava", "underground", "night", "airborne", "moving", "still", "sprinting", "crawling", "flying":
				if not ctx.has(k) or bool(ctx[k]) != bool(v):
					return false
			_:
				return false
	return true


# A PlayerStats mod set from one effect block (add / pct / final / flags).
static func modset(source: String, eff: Dictionary) -> Dictionary:
	return {"source": source, "add": eff.get("add", {}), "pct": eff.get("pct", {}),
		"final": eff.get("final", {}), "flags": eff.get("flags", [])}


static func has_stat_part(eff: Dictionary) -> bool:
	return eff.has("add") or eff.has("pct") or eff.has("final") or eff.has("flags")


# Merges ability dictionaries ({name: params}) by ABILITY_RULES.
static func merge_abilities(into: Dictionary, add: Dictionary) -> void:
	for name: String in add:
		var params: Dictionary = add[name]
		if not into.has(name):
			into[name] = params.duplicate(true)
			continue
		var cur: Dictionary = into[name]
		var rules: Dictionary = ABILITY_RULES.get(name, {})
		for p: String in params:
			var val: Variant = params[p]
			if not cur.has(p):
				cur[p] = val
				continue
			match str(rules.get(p, "max")):
				"sum":
					cur[p] = float(cur[p]) + float(val)
				"min":
					cur[p] = minf(float(cur[p]), float(val))
				"or":
					cur[p] = bool(cur[p]) or bool(val)
				_:
					cur[p] = maxf(float(cur[p]), float(val))
