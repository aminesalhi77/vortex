extends Boss
## O4 · The Silence — the trapper that never strikes. It hides inside stone and
## takes things away: your light (torches really go out and drop), the ground
## under you (3x3 tiles vanish for 6 s), your sound and spells (Hush), your HUD
## (Unremember). Its door is the art's second part: Portal Door warps you 20
## tiles, and in phase 3 it stands at the door while the world erases inward.

const SPARSE := "res://assets/audio/music/bosses/boss_o4_the_silence_unwritten_sparse.ogg"

var door: Sprite2D
var _door_pos: Vector2 = Vector2.ZERO
var _door_on: bool = false
var _gap_r: float = 0.0
var _gap_t: float = 0.0
var _swim_to: Vector2 = Vector2.ZERO


func setup_boss() -> void:
	mode = "burrow"
	gravity = 0.0
	contact_on = false
	glow_color = Color(0.8, 0.9, 1.0, 0.45)
	glow_radius = 50.0
	light_color = Color(0.8, 0.9, 1.0)
	light_tiles = 5.0
	leash_tiles = 999.0
	enrage_time = 180.0
	door = Sprite2D.new()
	door.texture = BossData.sprite(id, "door")
	door.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	door.top_level = true
	door.visible = false
	door.z_index = 7
	add_child(door)


func flips() -> bool:
	return true


func on_phase(p: int) -> void:
	if p == 3:
		Bosses.audio.play_music(SPARSE, 2.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	door.visible = _door_on
	if _door_on:
		door.global_position = _door_pos + Vector2(0, -32.0)
		door.modulate.a = 0.7 + 0.3 * sin(fight_time * 4.0)


# ---------------------------------------------------------------- hide & surface

func tele_submerged() -> void:
	sfx("spell")


func on_submerged() -> void:
	hidden_body = true
	targetable = false
	_swim_to = _wall_spot()


func tick_submerged(delta: float) -> void:
	global_position = global_position.move_toward(_swim_to, 9 * TILE * delta * speed_mult)
	if fmod(t, 0.12) < delta:
		Combat.spawn_burst(global_position + Vector2(0, -20), Color(0.85, 0.9, 1.0, 0.6), 2, 20.0)


## A spot on the floor or a wall near the player, where it leans out.
func _wall_spot() -> Vector2:
	var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
	for d in range(3, 12):
		var x: float = ppos().x + side * d * TILE
		if Combat.is_solid_px(Vector2(x, ppos().y - 12.0)):
			return Vector2(x - side * TILE * 0.6, ppos().y)
	return Vector2(ppos().x + side * 5.0 * TILE, floor_y_at(ppos().x + side * 5.0 * TILE, ppos().y - 3 * TILE, 10))


func tele_surface() -> void:
	sfx("roar")


func on_surface() -> void:
	hidden_body = false
	targetable = true
	face_player()
	Combat.spawn_burst(center(), Color(0.85, 0.9, 1.0), 16, 90.0)
	say("taunt")


func end_surface() -> void:
	pass


# ---------------------------------------------------------------- erasures

func tele_erase_light() -> void:
	hidden_body = false
	targetable = true


func on_erase_light() -> void:
	sfx("spell")
	var n: int = Bosses.snuff_torches(ppos(), int(S("erase_light", "radius_tiles", 20)))
	Bosses.darkness(0.7, 8.0)
	Bosses.fx_flash(Color(0, 0, 0), 0.3)
	if n > 0:
		Bosses.hud.toast("%d lights go out." % n, Color(0.85, 0.9, 1.0))


func tele_erase_ground() -> void:
	hidden_body = false
	targetable = true
	var r := Rect2(ppos().x - 1.5 * TILE, ppos().y, 3 * TILE, 3 * TILE)
	var h: BossHazard = zone_rect(r, float(st.get("tele", 0.8)), 0, "", 0.05)
	h.color = Color(0.85, 0.9, 1.0)


func on_erase_ground() -> void:
	sfx("aoe")
	var tx: int = floori(ppos().x / TILE)
	var ty: int = floori(ppos().y / TILE)
	var cells: Array = []
	var size: int = int(S("erase_ground", "size", 3))
	for dy in size:
		for dx in range(-size / 2, size - size / 2):
			cells.append(Vector2i(tx + dx, ty + dy))
	Bosses.erase_tiles(cells, float(S("erase_ground", "restore", 6.0)))
	Bosses.status_apply("erased_step", self)


func tele_hush() -> void:
	hidden_body = false
	targetable = true
	sfx("spell")


func on_hush() -> void:
	Bosses.status_apply("silenced", self)
	Bosses.fx_flash(Color(0.9, 0.9, 1.0), 0.1)


func tele_unremember() -> void:
	hidden_body = false
	targetable = true


func on_unremember() -> void:
	Bosses.status_apply("unremembered", self)
	sfx("spell")


func on_portal_door() -> void:
	hidden_body = false
	targetable = true
	_door_on = true
	_door_pos = Vector2(ppos().x + (2.0 if _rng.randf() < 0.5 else -2.0) * TILE, floor_y_at(ppos().x, ppos().y - 3 * TILE, 10))
	sfx("summon")


func tick_portal_door(_delta: float) -> void:
	if player_in_rect(Rect2(_door_pos - Vector2(16, 60), Vector2(32, 60))):
		_door_on = false
		var warp: float = float(S("portal_door", "warp_tiles", 20)) * TILE * (1.0 if _rng.randf() < 0.5 else -1.0)
		var x: float = ppos().x + warp
		var y: float = ppos().y
		for k in 30:
			var fy: float = floor_y_at(x, y - (20 - k) * TILE, 40)
			if not Combat.box_hits(Rect2(Vector2(x - 8, fy - 28), Vector2(16, 28))):
				y = fy
				break
		var p: Node2D = Bosses.player()
		if p != null and p.has_method("set_tile_pos"):
			p.call("set_tile_pos", Vector2(x / TILE, roundf(-y / TILE)))
		Bosses.fx_flash(Color(0.9, 0.95, 1.0), 0.2)
		say("taunt")


func end_portal_door() -> void:
	_door_on = false


func tele_the_gap() -> void:
	hidden_body = false
	targetable = true
	_door_on = true
	_door_pos = global_position + Vector2(-facing * 30.0, 0)
	_gap_r = 22.0 * TILE
	sfx("roar")


func on_the_gap() -> void:
	hold = true
	_gap_t = 0.0


func tick_the_gap(delta: float) -> void:
	_gap_r = maxf(_gap_r - TILE * delta * speed_mult, 3.0 * TILE)
	_gap_t -= delta
	if pcenter().distance_to(center()) > _gap_r and _gap_t <= 0.0:
		_gap_t = 0.5
		var info := DamageInfo.make(maxi(int(12 * dmg_mult), 1), DamageInfo.Team.ENEMY, Vector2.ZERO, self)
		info.dot = true
		Combat.hit(pc(), info)
		Bosses.status_apply("forgotten", self)
	if fmod(t, 0.05) < delta:
		var a: float = _rng.randf() * TAU
		Combat.spawn_burst(center() + Vector2.from_angle(a) * _gap_r, Color(0.9, 0.95, 1.0, 0.8), 1, 10.0)
	if _gap_r <= 3.0 * TILE:
		_gap_r = 22.0 * TILE


func draw_fx(ci: Node2D) -> void:
	if state == "the_gap" and not telegraphing:
		ci.draw_arc(ci.to_local(center()), _gap_r, 0.0, TAU, 96, Color(0.9, 0.95, 1.0, 0.75), 2.0)
		ci.draw_arc(ci.to_local(center()), _gap_r + 6.0, 0.0, TAU, 96, Color(0.9, 0.95, 1.0, 0.25), 6.0)
	if not hidden_body:
		return
	var p: Vector2 = ci.to_local(global_position + Vector2(0, -12))
	for k in 3:
		var w: float = 10.0 + k * 8.0 + 4.0 * sin(anim_t * 3.0 + k)
		ci.draw_arc(p, w, PI * 1.1, PI * 1.9, 12, Color(0.85, 0.9, 1.0, 0.35 - k * 0.1), 1.0)


func _move(delta: float) -> void:
	global_position += velocity * delta
