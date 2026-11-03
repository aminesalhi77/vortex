class_name PlayerAttack
extends Node2D
## Every weapon attack: swing, thrust, whip, shoot, cast, beam, nova, eruption, summon.
## main.gd adds it as a child of the player, next to PlayerCombat, and sets
## held_id / ui_blocking / player_class every frame. It is top_level, so the
## player's flip never mirrors the effects; it follows the feet itself.
##
## WeaponFX (task 12) listens to the signals below and plays the weapon's own
## sprite-sheet animations. While no WeaponFX is attached, the code-drawn
## arcs and flashes in _draw() are shown instead.

signal attack_started(w: Dictionary, aim: Vector2)
signal projectile_fired(w: Dictionary, projectile: Projectile)
signal beam_fired(w: Dictionary, start: Vector2, end: Vector2)
signal area_blast(w: Dictionary, center: Vector2, radius: float, kind: String)
signal minion_summoned(w: Dictionary, minion: Minion)
signal whip_cracked(w: Dictionary, tip: Vector2)

const HAND_OFFSET := Vector2(0.0, -13.0)   # VortexPlayer.HAND.y: hand height above the feet
## Overhead swing, facing right: from above-behind to below-in-front (radians).
## Matches the swing_fx sheets (drawn -165..-5 degrees) tilted down by SWING_TILT.
const SWING_TILT := 0.6
const SWING_FROM := -2.88 + SWING_TILT
const SWING_TO := -0.09 + SWING_TILT

@export var max_minions: int = 2

var held_id: String = ""          # main.gd: id of the selected hotbar item ("" if none)
var player_class: String = ""     # main.gd: class chosen in the character menu, if stored
var ui_blocking: bool = false     # main.gd: true while inventory / crafting / pause is open
var fx: Node = null               # set by WeaponFX.setup() in task 12

var _tex_cache: Dictionary = {}
var _cd: float = 0.0
var _aim: Vector2 = Vector2.RIGHT
var _cursor: Vector2 = Vector2.ZERO
var _forced_aim: Variant = null
var _forced_weapon: String = ""
var _atk: Dictionary = {}
var _atk_t: float = 0.0
var _atk_len: float = 0.0
var _atk_dir: Vector2 = Vector2.RIGHT
var _atk_cursor: Vector2 = Vector2.ZERO
var _atk_hit: Array[int] = []
var _atk_flag: bool = false
var _prev_angle: float = 0.0
var _shots_left: int = 0
var _shot_timer: float = 0.0
var _flash_t: float = 0.0
var _beam_end: Vector2 = Vector2.ZERO


func _ready() -> void:
	top_level = true
	z_index = 12
	z_as_relative = false
	global_position = _body().global_position


func _body() -> Node2D:
	return get_parent() as Node2D


func _life() -> Node:
	return Combat.player_combat


# ---------------------------------------------------------------- public API

func weapon(id: String) -> Dictionary:
	return WeaponCatalog.get_weapon(id)


func is_weapon_held() -> bool:
	return WeaponCatalog.is_weapon(held_id)


func is_attacking() -> bool:
	return _atk_t < _atk_len


func current_weapon() -> Dictionary:
	return _atk


## 0..1 progress of the current attack (1 when idle).
func attack_progress() -> float:
	return clampf(_atk_t / _atk_len, 0.0, 1.0) if _atk_len > 0.0 else 1.0


func attack_dir() -> Vector2:
	return _atk_dir


func hand() -> Vector2:
	return global_position + HAND_OFFSET


## Test / automation hook: attack once with weapon_id, aimed at world_target.
func force_attack(weapon_id: String, world_target: Vector2) -> void:
	_forced_weapon = weapon_id
	_forced_aim = world_target


## Overhead swing angle at progress k (0..1), mirrored when facing left.
func swing_angle(k: float) -> float:
	var e: float = 1.0 - pow(1.0 - k, 2.2)
	var a: float = lerpf(SWING_FROM, SWING_TO, e)
	return a if _atk_dir.x >= 0.0 else PI - a


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	global_position = _body().global_position
	var life: Node = _life()
	if life != null and bool(life.get("dead")):
		_atk_len = 0.0
		_forced_weapon = ""
		queue_redraw()
		return
	_cd -= delta
	_flash_t -= delta
	_aim = _aim_dir()
	var was_attacking: bool = is_attacking()
	_atk_t = minf(_atk_t + delta, 999.0)
	if was_attacking:
		_update_attack(delta)
		_face(_atk_dir)
	if _cd <= 0.0:
		if _forced_weapon != "":
			var fw := weapon(_forced_weapon)
			_forced_weapon = ""
			if not fw.is_empty():
				_start_attack(fw)
		elif _wants_attack():
			var w := weapon(held_id)
			if not w.is_empty():
				_start_attack(w)
	if _forced_aim != null and _forced_weapon == "" and not is_attacking():
		_forced_aim = null
	queue_redraw()


func _wants_attack() -> bool:
	if ui_blocking or not is_weapon_held():
		return false
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _aim_dir() -> Vector2:
	_cursor = get_global_mouse_position()
	if _forced_aim != null:
		_cursor = _forced_aim
	var d: Vector2 = _cursor - hand()
	return d.normalized() if d.length() > 0.5 else Vector2.RIGHT


func _face(dir: Vector2) -> void:
	var p: Node = _body()
	if "facing" in p and absf(dir.x) > 0.01:
		p.set("facing", Vector2(signf(dir.x), 0.0))


# ---------------------------------------------------------------- attacks

func _start_attack(w: Dictionary) -> void:
	var cost: int = int(w["mana"])
	var life: Node = _life()
	if cost > 0 and life != null and not bool(life.call("spend_mana", cost)):
		_cd = 0.2
		return
	_atk = w
	_atk_t = 0.0
	_atk_len = float(w["use_time"])
	_cd = _atk_len
	_atk_hit.clear()
	_atk_dir = _aim
	_atk_cursor = _cursor
	_atk_flag = false
	_shots_left = 0
	_prev_angle = swing_angle(0.0)
	_face(_atk_dir)
	attack_started.emit(w, _atk_dir)
	# Muted: player action sound (hurt kept). Swing SFX disabled.
	# if AudioManager != null:
	# 	var swing_sfx: String = "swing_heavy" if bool(w.get("heavy", false)) else "swing_light"
	# 	AudioManager.play_sfx_2d(swing_sfx)
	match String(w["rig"]):
		"shoot", "cast":
			if bool(w["from_sky"]):
				_sky_fall(w)
			else:
				_fire(w, hand() + _atk_dir * 10.0, _atk_dir)
				_shots_left = int(w["burst"]) - 1
				_shot_timer = 0.08
			_flash_t = 0.07
		"beam":
			_beam(w)
		"nova":
			_nova(w, hand(), float(w["aoe"]), _dmg(w), "nova")
		"eruption":
			_nova(w, _ground_below(_atk_cursor), float(w["aoe"]), _dmg(w), "eruption")
		"summon":
			_summon(w)


func _update_attack(delta: float) -> void:
	var k: float = attack_progress()
	var side: float = 1.0 if _atk_dir.x >= 0.0 else -1.0
	match String(_atk["rig"]):
		"swing":
			var a: float = swing_angle(k)
			for t in Combat.query_arc(hand(), float(_atk["reach"]) + 6.0, _prev_angle, a, DamageInfo.Team.PLAYER):
				_melee_hit(t)
			_prev_angle = a
			if not _atk_flag and k >= 0.45:
				if bool(_atk["crescent"]):
					_atk_flag = true
					var pr := _spawn_projectile(_atk, hand(), _atk_dir)
					pr.velocity = _atk_dir * 340.0
					pr.pierce = 4
					pr.lifetime = 0.55
					pr.size = 1.8
					pr.radius = 8.0
					pr.gravity = 0.0
				elif bool(_atk["shockwave"]) and k >= 0.7:
					_atk_flag = true
					_nova(_atk, global_position + Vector2(side * 26.0, -4.0), 32.0, roundi(_dmg(_atk) * 0.6), "slam")
		"thrust":
			var tip: Vector2 = hand() + _atk_dir * float(_atk["reach"]) * sin(k * PI)
			for t in Combat.query_segment(hand(), tip, 3.0, DamageInfo.Team.PLAYER):
				_melee_hit(t)
		"whip":
			var ext: float = _whip_ext(k)
			if ext >= 0.8:
				var whip_tip: Vector2 = hand() + _atk_dir * float(_atk["reach"]) * ext
				for t in Combat.query_segment(hand(), whip_tip, 4.0, DamageInfo.Team.PLAYER):
					_melee_hit(t)
				if not _atk_flag:
					_atk_flag = true
					whip_cracked.emit(_atk, whip_tip)
					if not _fx_covers("whip_crack"):
						Combat.spawn_burst(whip_tip, _atk["color"], 6, 60.0)
		"shoot", "cast":
			if _shots_left > 0:
				_shot_timer -= delta
				if _shot_timer <= 0.0:
					_fire(_atk, hand() + _atk_dir * 10.0, _atk_dir)
					_shots_left -= 1
					_shot_timer = 0.08
					_flash_t = 0.05


func _whip_ext(k: float) -> float:
	return sin(clampf((k - 0.05) / 0.8, 0.0, 1.0) * PI)


func _melee_hit(t: Node2D) -> void:
	var id: int = t.get_instance_id()
	if _atk_hit.has(id):
		return
	_atk_hit.append(id)
	var side: float = signf(t.global_position.x - global_position.x)
	if side == 0.0:
		side = 1.0 if _atk_dir.x >= 0.0 else -1.0
	var kb: float = float(_atk["knockback"])
	var info := DamageInfo.make(_dmg(_atk), DamageInfo.Team.PLAYER, Vector2(side * kb, -kb * 0.55), self)
	info.crit = Combat.roll(float(_atk["crit"]))
	info.element = String(_atk["element"])
	info.weapon_id = String(_atk["id"])
	if Combat.hit(t, info) > 0:
		# Hit sound
		if AudioManager != null:
			var hit_pos: Vector2 = t.global_position
			if info.crit:
				AudioManager.play_sfx("hit_crit", hit_pos)
			elif _is_armored(t):
				AudioManager.play_sfx("hit_armor", hit_pos)
			else:
				AudioManager.play_sfx("hit_flesh", hit_pos)
		if not _fx_covers("hit"):
			var r: Rect2 = t.call("hurt_rect")
			Combat.spawn_burst(r.get_center(), _atk["color"], 6, 90.0)


func _dmg(w: Dictionary) -> int:
	var d: float = float(w["damage"])
	if player_class != "" and player_class == String(w["class"]):
		d *= 1.15
	return maxi(1, roundi(d * Combat.rng.randf_range(0.92, 1.08)))


func _is_armored(target: Node2D) -> bool:
	# Check if target has armor (defense > 0 or specific armored type)
	var defense: Variant = target.get("defense")
	if defense != null and int(defense) > 0:
		return true
	var h: Node = target.get("health")
	if h != null:
		var def: Variant = h.get("defense")
		if def != null and int(def) > 0:
			return true
	# Enemy types that are typically armored
	var enemy_type: Variant = target.get("enemy_type")
	if enemy_type != null:
		var et: String = String(enemy_type)
		return et in ["brute", "golem", "construct", "armored"]
	return false


func _fire(w: Dictionary, origin: Vector2, dir: Vector2) -> void:
	var count: int = int(w["count"])
	var spread: float = float(w["spread"])
	for i in count:
		var a: float = dir.angle()
		if count > 1:
			if spread >= TAU - 0.01:
				a += TAU * i / count
			else:
				a += lerpf(-spread * 0.5, spread * 0.5, float(i) / (count - 1)) + Combat.rng.randf_range(-0.03, 0.03)
		_spawn_projectile(w, origin, Vector2.from_angle(a))


func _spawn_projectile(w: Dictionary, origin: Vector2, dir: Vector2) -> Projectile:
	var pr := Projectile.new()
	pr.velocity = dir * float(w["proj_speed"])
	pr.gravity = float(w["gravity"])
	pr.damage = _dmg(w)
	pr.knockback = float(w["knockback"])
	pr.crit_chance = float(w["crit"])
	pr.pierce = int(w["pierce"])
	pr.homing = float(w["homing"])
	pr.explode_radius = float(w["explode"])
	pr.lifetime = float(w["lifetime"])
	pr.radius = float(w["radius"])
	pr.size = float(w["size"])
	pr.hits_tiles = bool(w.get("hits_tiles", true))
	pr.color = w["color"]
	pr.element = String(w["element"])
	pr.weapon_id = String(w["id"])
	if bool(w["returns"]):
		pr.returns_to = self
	var s: Dictionary = w["projectile"]
	var tex := sheet_texture(s)
	if tex != null:
		pr.sheet = tex
		pr.frames = sheet_frames(s, tex)
		pr.fps = float(s["fps"])
		pr.glow = false
	pr.upright = bool(w.get("upright", false))
	Combat.root().add_child(pr)
	pr.global_position = origin
	pr.rotation = 0.0 if pr.upright else dir.angle()
	projectile_fired.emit(w, pr)
	return pr


func _sky_fall(w: Dictionary) -> void:
	for i in int(w["count"]):
		var origin := Vector2(_atk_cursor.x + Combat.rng.randf_range(-50.0, 50.0) - _atk_dir.x * 80.0, _atk_cursor.y - 300.0)
		var target: Vector2 = _atk_cursor + Vector2(Combat.rng.randf_range(-24.0, 24.0), 0.0)
		var pr := _spawn_projectile(w, origin, (target - origin).normalized())
		pr.hits_tiles = false
		pr.lifetime = origin.distance_to(target) / maxf(pr.velocity.length(), 1.0) + Combat.rng.randf_range(0.0, 0.15)


func _beam(w: Dictionary) -> void:
	var start: Vector2 = hand()
	var end: Vector2 = start
	for i in 60:
		end += _atk_dir * 4.0
		if Combat.is_solid_px(end):
			break
	_beam_end = end
	for t in Combat.query_segment(start, end, 3.0, DamageInfo.Team.PLAYER):
		var info := DamageInfo.make(_dmg(w), DamageInfo.Team.PLAYER, _atk_dir * 40.0, self)
		info.crit = Combat.roll(float(w["crit"]))
		info.element = String(w["element"])
		info.weapon_id = String(w["id"])
		Combat.hit(t, info)
	beam_fired.emit(w, start, end)


func _nova(w: Dictionary, center: Vector2, radius: float, dmg: int, kind: String) -> void:
	for t in Combat.query_circle(center, radius, DamageInfo.Team.PLAYER):
		var away: Vector2 = (t.global_position - center).normalized()
		var info := DamageInfo.make(dmg, DamageInfo.Team.PLAYER, away * float(w["knockback"]) + Vector2(0.0, -120.0), self)
		info.crit = Combat.roll(float(w["crit"]))
		info.element = String(w["element"])
		info.weapon_id = String(w["id"])
		Combat.hit(t, info)
	area_blast.emit(w, center, radius, kind)
	if not _fx_covers(kind):
		Combat.spawn_ring(center, radius, w["color"], 0.35)
		Combat.spawn_burst(center, w["color"], 16, radius * 2.0)


func _ground_below(p: Vector2) -> Vector2:
	var q: Vector2 = p
	for i in 16:
		if Combat.is_solid_px(q + Vector2(0.0, 2.0)):
			return q
		q.y += Combat.TILE * 0.5
	return p


func _summon(w: Dictionary) -> void:
	var mins := get_tree().get_nodes_in_group("minions")
	var alive: Array = []
	for m in mins:
		if not m.is_queued_for_deletion():
			alive.append(m)
	if alive.size() >= max_minions:
		alive[0].queue_free()
		alive.remove_at(0)
	var m := Minion.new()
	m.owner_pc = self
	m.slot = alive.size() % maxi(max_minions, 1)
	m.damage = _dmg(w)
	m.mode = String(w["minion_mode"])
	m.color = w["color"]
	m.element = String(w["element"])
	m.weapon_id = String(w["id"])
	var ms: Dictionary = w["minion"]
	var tex := sheet_texture(ms)
	if tex != null:
		m.sheet = tex
		m.frames = sheet_frames(ms, tex)
		m.fps = float(ms["fps"])
	var ps: Dictionary = w["projectile"]
	var ptex := sheet_texture(ps)
	if ptex != null:
		m.shot_sheet = ptex
		m.shot_frames = sheet_frames(ps, ptex)
	Combat.root().add_child(m)
	m.global_position = hand() + Vector2(0.0, -16.0)
	minion_summoned.emit(w, m)
	if not _fx_covers("summon"):
		Combat.spawn_burst(m.global_position, m.color, 14, 90.0)


# ---------------------------------------------------------------- sheets

func sheet_texture(s: Dictionary) -> Texture2D:
	if s.is_empty():
		return null
	var path: String = s["path"]
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


func sheet_frames(s: Dictionary, tex: Texture2D) -> int:
	var f: int = int(s.get("frames", 0))
	if f > 0:
		return f
	var fw: int = int(s.get("w", 0))
	if fw > 0:
		return maxi(1, tex.get_width() / fw)
	return maxi(1, int(float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)))


func weapon_icon(w: Dictionary) -> Texture2D:
	var sheets: Dictionary = w.get("sheets", {})
	var tex: Texture2D = sheet_texture(sheets.get("icon", {}))
	if tex == null:
		tex = ItemRegistry.icon(String(w["id"]))
	return tex


func _fx_covers(event: String) -> bool:
	return fx != null and is_instance_valid(fx) and bool(fx.call("covers", _atk, event))


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	var life: Node = _life()
	if (life != null and bool(life.get("dead"))) or _atk.is_empty() or _atk_t >= _atk_len + 0.05:
		return
	var col: Color = _atk["color"]
	var h: Vector2 = HAND_OFFSET
	var k: float = attack_progress()
	match String(_atk["rig"]):
		"swing":
			var a: float = swing_angle(k)
			if not _fx_covers("swing"):
				var a0: float = swing_angle(maxf(k - 0.4, 0.0))
				var reach: float = float(_atk["reach"])
				for i in 4:
					draw_arc(h, reach + 4.0 - i * 4.0, a0, a, 14, Color(col, 0.5 - i * 0.11), 3.0)
				draw_arc(h, reach + 6.0, a0 + (a - a0) * 0.55, a, 8, Color(1.0, 1.0, 0.95, 0.9), 2.0)
			draw_weapon(h, a)
		"thrust":
			var ext: float = sin(k * PI)
			var reach2: float = float(_atk["reach"])
			var tip: Vector2 = h + _atk_dir * reach2 * ext
			if not _fx_covers("thrust"):
				draw_line(h, tip, Color(col, 0.35), 5.0)
				draw_line(h.lerp(tip, 0.45), tip, Color(1.0, 1.0, 0.95, 0.85), 1.5)
			draw_weapon(h + _atk_dir * maxf(reach2 * ext - 24.0, -6.0), _atk_dir.angle())
		"whip":
			_draw_whip(h, k, col)
		"beam":
			if not _fx_covers("beam"):
				_draw_beam(h, col)
			draw_weapon(h - _atk_dir * 6.0, _atk_dir.angle())
		"shoot", "cast":
			draw_weapon(h - _atk_dir * 6.0, _atk_dir.angle())
			if _flash_t > 0.0 and not _fx_covers("muzzle"):
				var muzzle: Vector2 = h + _atk_dir * 16.0
				draw_circle(muzzle, 5.0, Color(col, 0.45))
				draw_circle(muzzle, 2.5, Color(1.0, 1.0, 0.9, 0.95))
		_:
			var up: float = -PI * 0.5 + (0.35 if _atk_dir.x >= 0.0 else -0.35)
			draw_weapon(h, up)
			if not _fx_covers(String(_atk["rig"])):
				draw_circle(h + Vector2.from_angle(up) * 26.0, 4.0 + 2.0 * sin(k * PI), Color(col, 0.55))


## Draws the held weapon with its grip at `origin`, pointing along `angle`.
## Icons are drawn three ways (see WeaponCatalog "hold"):
##   diag - handle bottom-left, tip top-right (swords, staffs, wands, whips)
##   gun  - barrel to the right, grip lower-left (guns, crossbows, launchers)
##   bow  - upright, facing right
##   book - held flat in front, never rotated (tomes)
## Facing left flips the icon instead of turning it upside down.
func draw_weapon(origin: Vector2, angle: float) -> void:
	var tex: Texture2D = weapon_icon(_atk)
	if tex == null:
		draw_line(origin, origin + Vector2.from_angle(angle) * float(_atk["reach"]), Color(0.85, 0.85, 0.9), 2.0)
		return
	var tw: float = float(tex.get_width())
	var th: float = float(tex.get_height())
	var flip: float = -1.0 if cos(angle) < 0.0 else 1.0
	var hold: String = String(_atk.get("hold", "diag"))
	var xf: Transform2D
	var at: Vector2
	match hold:
		"gun":
			xf = Transform2D(angle, origin) * Transform2D(0.0, Vector2(1.0, flip), 0.0, Vector2.ZERO)
			at = Vector2(-8.0, -th * 0.5 - 2.0)
		"bow":
			xf = Transform2D(angle, origin) * Transform2D(0.0, Vector2(1.0, flip), 0.0, Vector2.ZERO)
			at = Vector2(-tw * 0.5 + 6.0, -th * 0.5)
		"book":
			xf = Transform2D(0.0, Vector2(flip * 0.75, 0.75), 0.0, origin + _atk_dir * 8.0)
			at = Vector2(-tw * 0.5, -th * 0.5)
		_:
			xf = Transform2D(angle, origin) * Transform2D(0.0, Vector2(1.0, flip), 0.0, Vector2.ZERO) * Transform2D(PI * 0.25, Vector2.ZERO)
			at = Vector2(-5.0, -th + 5.0)
	draw_set_transform_matrix(xf)
	draw_texture(tex, at)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## The lash: a curve from the hand to the tip. Uses the weapon's whip_handle /
## whip_segment / whip_tip sheets when it has them, a drawn line otherwise.
func _draw_whip(h: Vector2, k: float, col: Color) -> void:
	var ext: float = _whip_ext(k)
	var tip: Vector2 = h + _atk_dir * float(_atk["reach"]) * maxf(ext, 0.15)
	var side: float = 1.0 if _atk_dir.x >= 0.0 else -1.0
	var perp := Vector2(-_atk_dir.y, _atk_dir.x) * side
	var ctrl: Vector2 = h.lerp(tip, 0.5) - perp * 34.0 * (1.0 - ext)
	var pts: Array[Vector2] = []
	for i in range(0, 15):
		var s: float = i / 14.0
		pts.append(h.lerp(ctrl, s).lerp(ctrl.lerp(tip, s), s))
	var sheets: Dictionary = _atk.get("sheets", {})
	var seg_tex: Texture2D = sheet_texture(sheets.get("whip_segment", {}))
	var tip_tex: Texture2D = sheet_texture(sheets.get("whip_tip", {}))
	var handle_tex: Texture2D = sheet_texture(sheets.get("whip_handle", {}))
	if seg_tex != null:
		for i in range(1, pts.size() - 1):
			_draw_piece(seg_tex, pts[i], (pts[i + 1] - pts[i - 1]).angle(), side)
		if tip_tex != null:
			_draw_piece(tip_tex, pts[pts.size() - 1], (pts[pts.size() - 1] - pts[pts.size() - 2]).angle(), side)
		if handle_tex != null:
			_draw_piece(handle_tex, pts[0], (pts[1] - pts[0]).angle(), side)
	else:
		for i in range(1, pts.size()):
			draw_line(pts[i - 1], pts[i], Color(0.12, 0.07, 0.05), 3.0)
			draw_line(pts[i - 1], pts[i], col.darkened(0.15), 1.5)
		draw_rect(Rect2(tip - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), col.lightened(0.45))
		draw_weapon(h, _atk_dir.angle() - side * 0.6 * (1.0 - ext))


func _draw_piece(tex: Texture2D, at: Vector2, angle: float, _side: float) -> void:
	var flip: float = -1.0 if cos(angle) < 0.0 else 1.0
	draw_set_transform_matrix(Transform2D(angle, at) * Transform2D(0.0, Vector2(1.0, flip), 0.0, Vector2.ZERO))
	draw_texture(tex, Vector2(-tex.get_width() * 0.5, -tex.get_height() * 0.5))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_beam(h: Vector2, col: Color) -> void:
	var end: Vector2 = _beam_end - global_position
	var pts := PackedVector2Array()
	var n: int = maxi(2, int(h.distance_to(end) / 10.0))
	var perp := Vector2(-_atk_dir.y, _atk_dir.x)
	for i in n + 1:
		var s: float = float(i) / n
		var j: float = 0.0 if i == 0 or i == n else Combat.rng.randf_range(-2.5, 2.5)
		pts.append(h.lerp(end, s) + perp * j)
	draw_polyline(pts, Color(col, 0.35), 6.0)
	draw_polyline(pts, col, 2.5)
	draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.9), 1.0)
	draw_circle(end, 4.0, Color(col, 0.6))
