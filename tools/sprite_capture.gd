extends SceneTree
# SB pack: renders CharacterSprite looks + animations to a PNG contact sheet,
# with a real weapon icon drawn at each frame's grip. Needs a display (on Linux
# CI: xvfb-run). From the project root:
#   godot --path . --rendering-driver opengl3 -s res://cline_tasks/starbound_pack/tools/sprite_capture.gd -- race=human gender=male anims=idle,run,jump,attack weapon=ember_blade out=.test_logs/sprite_capture.png
var args: Dictionary = {}
var cell := Vector2i(96, 96)
var vp: SubViewport
var holder: Node2D
var sprite: CharacterSprite
var weapon: Sprite2D
var jobs: Array = []
var shots: Array = []
var wait: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	vp = SubViewport.new()
	vp.size = cell
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("2a2f45")
	bg.size = Vector2(cell)
	vp.add_child(bg)
	holder = Node2D.new()
	holder.position = Vector2(cell.x * 0.5, cell.y - 12)
	holder.scale = Vector2(1.5, 1.5)
	vp.add_child(holder)
	sprite = CharacterSprite.new()
	holder.add_child(sprite)
	weapon = Sprite2D.new()
	weapon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(weapon)
	var looks: Array = [{}]
	if args.has("colors"):
		# colors=hair_color:hair_black|top_color:cloth_wine;hair_color:hair_white
		looks = []
		for l: String in str(args["colors"]).split(";"):
			var d: Dictionary = {}
			for kv: String in l.split("|"):
				var p: PackedStringArray = kv.split(":")
				if p.size() == 2:
					d[p[0]] = p[1]
			looks.append(d)
	for look: Variant in looks:
		for an: String in str(args.get("anims", "idle,run,jump,attack")).split(","):
			jobs.append({"look": look, "anim": an})


func _process(_d: float) -> bool:
	if jobs.is_empty():
		_save()
		return true
	var job: Dictionary = jobs[0]
	if wait == 0:
		sprite.set_look(str(args.get("race", "human")), str(args.get("gender", "male")), job["look"])
		job["n"] = sprite.frame_count(job["anim"])
		job["i"] = 0
		job["row"] = []
	if wait % 3 == 0:
		sprite.set_frame(job["anim"], job["i"])
		_place_weapon()
	wait += 1
	if wait % 3 != 0:
		return false
	(job["row"] as Array).append(vp.get_texture().get_image())
	job["i"] = int(job["i"]) + 1
	if int(job["i"]) >= int(job["n"]):
		shots.append(job["row"])
		jobs.pop_front()
		wait = 0
	return false


func _place_weapon() -> void:
	var w: Dictionary = sprite.weapon_in_parent()
	var id: String = str(args.get("weapon", ""))
	weapon.visible = not w.is_empty() and not id.is_empty()
	if not weapon.visible:
		return
	var wd: Dictionary = WeaponCatalog.get_weapon(id)
	var icon: Dictionary = (wd.get("sheets", {}) as Dictionary).get("icon", {})
	weapon.texture = load(str(icon.get("path", ""))) as Texture2D if not icon.is_empty() else null
	weapon.position = w["grip"]
	weapon.rotation = float(w["angle"]) + PI * 0.25
	weapon.offset = Vector2(10, -10)


func _save() -> void:
	var cols: int = 0
	for r: Variant in shots:
		cols = maxi(cols, (r as Array).size())
	var out := Image.create(cols * cell.x, shots.size() * cell.y, false, Image.FORMAT_RGBA8)
	out.fill(Color("1b1e2c"))
	for y: int in shots.size():
		var row: Array = shots[y]
		for x: int in row.size():
			var im: Image = row[x]
			im.convert(Image.FORMAT_RGBA8)
			out.blit_rect(im, Rect2i(Vector2i.ZERO, cell), Vector2i(x * cell.x, y * cell.y))
	var path: String = str(args.get("out", ".test_logs/sprite_capture.png"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + path.get_base_dir()))
	out.save_png("res://" + path)
	print("sprite_capture: %d rows -> %s" % [shots.size(), path])
