class_name WeaponFX
extends Node
## Task 12: plays each weapon's own animation sheets (from the Vortex Armory /
## task 10A catalog) on top of the attacks in PlayerAttack:
##   swing_fx   slash arc at the hand, synced to the swing
##   thrust_fx  stab streak from the hand along the aim
##   slam_fx    hammer shockwave on the ground
##   cast_fx    flash at the staff tip / summon portal
##   muzzle_fx  gun / bow flash at the muzzle
##   trail_fx   puffs left behind flying projectiles
##   exhaust_fx looping flame behind rockets
##   beam_fx    looping beam stretched from the hand to the beam's end
##   nova_fx    ring around the player (orbs)
##   erupt_fx   pillar rising from the ground under the target (rune tablets)
##   cloud_fx   censer cloud: drawn by the Projectile itself (WeaponCatalog)
##   hit_fx     impact on every enemy hit, wall hit and explosion
## A weapon without a sheet keeps the code-drawn effect from PlayerAttack.
## main.gd: add as a child of main, named "WeaponFX", and call setup(player_attack).

## Catalog sprite names per event, first match wins. Add names here if the
## 208-weapon catalog uses others (weapon_fx_probe prints any unknown ones).
const KEYS := {
	"swing": ["swing_fx", "slash_fx"],
	"thrust": ["thrust_fx", "stab_fx"],
	"slam": ["slam_fx", "shockwave_fx", "quake_fx"],
	"cast": ["cast_fx", "summon_fx", "portal_fx"],
	"muzzle": ["muzzle_fx", "flash_fx"],
	"trail": ["trail_fx"],
	"exhaust": ["exhaust_fx"],
	"beam": ["beam_fx", "ray_fx"],
	"nova": ["nova_fx", "ring_fx", "burst_fx"],
	"erupt": ["erupt_fx", "eruption_fx", "pillar_fx"],
	"hit": ["hit_fx", "impact_fx", "explosion_fx", "explode_fx"],
}
## Sprite names that are not effects (drawn elsewhere).
const NOT_FX := ["icon", "projectile", "minion", "whip_handle", "whip_segment", "whip_tip", "cloud_fx"]
## The swing_fx sheets are drawn for a 30 px reach; bigger weapons scale up.
const SWING_ART_REACH := 30.0
const THRUST_ART_LEN := 58.0
const TRAIL_EVERY := 0.05

var attack: PlayerAttack = null
var _trails: Array = []          # [{p: Projectile, w: Dictionary, t: float}]
var _beam: FxSprite = null
var _last_muzzle: float = -1.0


func setup(p_attack: PlayerAttack) -> void:
	attack = p_attack
	attack.fx = self
	attack.attack_started.connect(_on_attack_started)
	attack.projectile_fired.connect(_on_projectile_fired)
	attack.beam_fired.connect(_on_beam)
	attack.area_blast.connect(_on_area)
	attack.minion_summoned.connect(_on_summon)
	attack.whip_cracked.connect(_on_whip_crack)
	Combat.hit_landed.connect(_on_hit_landed)


## PlayerAttack asks before drawing its own fallback effect for `event`.
func covers(w: Dictionary, event: String) -> bool:
	if w.is_empty():
		return false
	match event:
		"swing", "thrust", "beam", "hit":
			return _has(w, event)
		"slam":
			return _has(w, "slam")
		"muzzle":
			return _has(w, "muzzle") or (String(w["rig"]) == "cast" and _has(w, "cast"))
		"summon":
			return _has(w, "cast")
		"nova":
			return _has(w, "nova")
		"eruption":
			return _has(w, "erupt") or _has(w, "nova")
		"whip_crack":
			return _has(w, "hit")
	return false


# ---------------------------------------------------------------- sheets

func _sheet(w: Dictionary, event: String) -> Dictionary:
	var sheets: Dictionary = w.get("sheets", {})
	for k: String in KEYS[event]:
		if sheets.has(k):
			return sheets[k]
	return {}


func _has(w: Dictionary, event: String) -> bool:
	var s := _sheet(w, event)
	return not s.is_empty() and attack.sheet_texture(s) != null


## A new FxSprite for the event's sheet, added to the world. null if the weapon has none.
func play(w: Dictionary, event: String, at: Vector2, rot: float = 0.0, flip_x: bool = false, scale_k: float = 1.0) -> FxSprite:
	var s := _sheet(w, event)
	var tex: Texture2D = attack.sheet_texture(s)
	if tex == null:
		return null
	var f := FxSprite.make(tex, attack.sheet_frames(s, tex), float(s.get("fps", 14.0)), bool(s.get("loop", false)))
	f.rotation = rot
	f.scale = Vector2(-scale_k if flip_x else scale_k, scale_k)
	if f.loop:
		f.life = f.duration()   # a looping sheet played for one event ends after one cycle
	Combat.root().add_child(f)
	f.global_position = at
	return f


# ---------------------------------------------------------------- events

func _on_attack_started(w: Dictionary, aim: Vector2) -> void:
	var left: bool = aim.x < 0.0
	var hand: Vector2 = attack.hand()
	match String(w["rig"]):
		"swing":
			var k: float = maxf(float(w["reach"]) / SWING_ART_REACH, 0.6)
			var f := play(w, "swing", hand, -PlayerAttack.SWING_TILT if left else PlayerAttack.SWING_TILT, left, k)
			if f != null:
				f.fps = float(f.frames) / maxf(float(w["use_time"]), 0.05)
				f.follow_call = attack.hand
		"thrust":
			var len_k: float = (float(w["reach"]) + 12.0) / THRUST_ART_LEN
			var f2 := play(w, "thrust", hand, aim.angle(), false, 1.0)
			if f2 != null:
				f2.anchor = "left"
				f2.scale = Vector2(len_k, -1.0 if left else 1.0)
				f2.fps = float(f2.frames) / maxf(float(w["use_time"]), 0.05)
				f2.follow_call = attack.hand
		"cast", "nova", "eruption", "beam":
			var f3 := play(w, "cast", hand + aim * 14.0)
			if f3 != null:
				f3.follow = attack
				f3.follow_offset = PlayerAttack.HAND_OFFSET + aim * 14.0


func _on_projectile_fired(w: Dictionary, p: Projectile) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var from_player: bool = p.global_position.distance_to(attack.hand()) < 24.0
	if from_player and String(w["rig"]) == "shoot" and now - _last_muzzle > 0.05:
		_last_muzzle = now
		var aim: Vector2 = p.velocity.normalized()
		var m := play(w, "muzzle", attack.hand() + aim * 14.0, aim.angle())
		if m != null:
			m.anchor = "left"
			m.scale = Vector2(1.0, -1.0 if aim.x < 0.0 else 1.0)
	if _has(w, "exhaust"):
		var s := _sheet(w, "exhaust")
		var tex: Texture2D = attack.sheet_texture(s)
		var ex := FxSprite.make(tex, attack.sheet_frames(s, tex), float(s.get("fps", 14.0)), true)
		var pw: float = 12.0
		if p.sheet != null:
			pw = float(p.sheet.get_width()) / maxi(p.frames, 1) * p.size
		ex.position = Vector2(-pw * 0.5 - float(tex.get_width()) / maxi(ex.frames, 1) * 0.5 + 2.0, 0.0)
		ex.z_index = 19
		p.add_child(ex)
	if _has(w, "trail"):
		p.draw_trail = false
		_trails.append({"p": p, "w": w, "t": 0.0})
	if _has(w, "hit"):
		p.quiet_burst = true
	p.expired.connect(_on_projectile_expired.bind(w))


func _on_projectile_expired(at: Vector2, exploded: bool, reason: String, w: Dictionary) -> void:
	if exploded or reason == "wall":
		var k: float = 1.0
		if exploded:
			var s := _sheet(w, "hit")
			var fw: float = float(s.get("w", 32))
			k = clampf(float(w["explode"]) * 2.0 / maxf(fw, 1.0), 0.6, 2.5)
		play(w, "hit", at, 0.0, false, k)


func _on_hit_landed(target: Node2D, info: DamageInfo, _dealt: int) -> void:
	if info.weapon_id == "" or info.team != DamageInfo.Team.PLAYER:
		return
	var w: Dictionary = WeaponCatalog.get_weapon(info.weapon_id)
	if w.is_empty():
		return
	if info.source is Projectile and float(w["explode"]) > 0.0:
		return   # the explosion animation covers it
	var at: Vector2 = target.global_position
	if target.has_method("hurt_rect"):
		at = (target.call("hurt_rect") as Rect2).get_center()
	play(w, "hit", at, 0.0, Combat.rng.randf() < 0.5)


func _on_beam(w: Dictionary, start: Vector2, end: Vector2) -> void:
	var s := _sheet(w, "beam")
	var tex: Texture2D = attack.sheet_texture(s)
	if tex == null:
		return
	if _beam != null and is_instance_valid(_beam):
		_beam.queue_free()
	var frames: int = attack.sheet_frames(s, tex)
	_beam = FxSprite.make(tex, frames, float(s.get("fps", 20.0)), true)
	_beam.anchor = "left"
	_beam.life = float(w["use_time"]) + 0.03
	var fw: float = float(tex.get_width()) / frames
	_beam.stretch_x = maxf(start.distance_to(end), 4.0) / fw
	_beam.rotation = (end - start).angle()
	Combat.root().add_child(_beam)
	_beam.global_position = start


func _on_area(w: Dictionary, center: Vector2, radius: float, kind: String) -> void:
	if kind == "slam":
		var f := play(w, "slam", center + Vector2(0.0, 4.0), 0.0, attack.attack_dir().x < 0.0)
		if f != null:
			f.anchor = "bottom"
		return
	if kind == "eruption" and _has(w, "erupt"):
		var es := _sheet(w, "erupt")
		var e := play(w, "erupt", center + Vector2(0.0, 2.0), 0.0, false, clampf(radius / maxf(float(es.get("w", 32)), 1.0), 0.8, 2.0))
		if e != null:
			e.anchor = "bottom"
		return
	var s := _sheet(w, "nova")
	if s.is_empty():
		return
	var fw: float = float(s.get("w", 48))
	var k: float = clampf(radius * 2.0 / maxf(fw, 1.0), 0.5, 4.0)
	var n := play(w, "nova", center, 0.0, false, k * 0.15)
	if n != null:
		# Like the Armory page: the ring grows out of the player and fades in 0.7 s.
		n.life = 0.7
		var tw := n.create_tween().set_parallel(true)
		tw.tween_property(n, "scale", Vector2(k, k), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(n, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)


func _on_summon(w: Dictionary, m: Minion) -> void:
	play(w, "cast", m.global_position)


func _on_whip_crack(w: Dictionary, tip: Vector2) -> void:
	play(w, "hit", tip, 0.0, false, 0.75)


func _process(delta: float) -> void:
	for i in range(_trails.size() - 1, -1, -1):
		var e: Dictionary = _trails[i]
		var p: Variant = e["p"]
		if not is_instance_valid(p):
			_trails.remove_at(i)
			continue
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) <= 0.0:
			e["t"] = TRAIL_EVERY
			var f := play(e["w"], "trail", (p as Node2D).global_position)
			if f != null:
				f.z_index = 18


## Sprite names in a catalog that no event uses (for the probe report).
static func unknown_keys(w: Dictionary) -> Array:
	var known: Array = NOT_FX.duplicate()
	for ev: String in KEYS:
		known.append_array(KEYS[ev])
	var out: Array = []
	for k: Variant in (w.get("sheets", {}) as Dictionary):
		if not known.has(String(k)):
			out.append(String(k))
	return out
