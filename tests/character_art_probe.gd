extends SceneTree

var _pass := 0
var _fail := 0


func _initialize() -> void:
	var art: Dictionary = CharacterSprite.art()
	_check(not art.is_empty(), "character_art.json loaded")
	_check(CharacterSprite.has_art(), "CharacterSprite.has_art() true")

	var sets: Dictionary = art.get("sets", {})
	var gutter: int = int(art.get("gutter", 2))

	for sid: String in sets.keys():
		var s: Dictionary = sets[sid] as Dictionary
		var cell: int = int(s.get("cell", 64))
		var scale: float = float(s.get("scale", 1.0))
		var art_height: float = float(s.get("art_height", 48))
		var anims: Dictionary = s.get("anims", {}) as Dictionary
		var palette: Dictionary = s.get("palette", {}) as Dictionary

		_check(anims.has("idle"), "set %s has idle" % sid)
		_check(absf(scale * art_height - 48.0) <= 0.5, "set %s scale * art_height ~= 48" % sid)
		_check(palette.has("outline"), "set %s palette has outline" % sid)
		_check(palette.has("skin"), "set %s palette has skin" % sid)

		for aid: String in anims.keys():
			var ad: Dictionary = anims[aid] as Dictionary
			var frames: int = int(ad.get("frames", 0))
			var anchors: Array = ad.get("anchors", []) as Array

			var png_path: String = "res://assets/sprites/character_hd/sets/%s/%s.png" % [sid, aid]
			_check(ResourceLoader.exists(png_path), "set %s anim %s PNG exists" % [sid, aid])

			if ResourceLoader.exists(png_path):
				var tex: Texture2D = load(png_path) as Texture2D
				var exp_w: int = frames * (cell + 2 * gutter)
				var exp_h: int = cell + 2 * gutter
				_check(tex.get_width() == exp_w, "set %s anim %s width %d = %d x (%d + 2 x %d)" % [sid, aid, tex.get_width(), frames, cell, gutter])
				_check(tex.get_height() == exp_h, "set %s anim %s height %d = %d + 2 x %d" % [sid, aid, tex.get_height(), cell, gutter])
				_check_pixels(tex, sid, aid)
				_check(anchors.size() == frames, "set %s anim %s anchors %d = frames" % [sid, aid, anchors.size(), frames])
				_check_anchors(anchors, cell, sid, aid)

		var cs: CharacterSprite = CharacterSprite.new()
		_check(cs != null, "CharacterSprite can be instantiated")
		for aid: String in anims.keys():
			cs.set_frame(aid, 0)
		_check(cs.has_art(), "CharacterSprite.has_art() true after building")

	print("find_set: testing 6 races × 2 genders × 6 outfits = 72 combos")
	var races: Array[String] = ["human", "dwarf", "elf", "orc", "demon", "alien"]
	var genders: Array[String] = ["male", "female"]
	var outfits: Array[String] = ["wanderer", "miner", "robe", "tribal", "smith", "voidsuit"]
	var found := 0
	for r: String in races:
		for g: String in genders:
			for o: String in outfits:
				var sid2: String = CharacterSprite.find_set(r, g, o)
				if not sid2.is_empty():
					found += 1
	_check(found == 72, "find_set returns set for all 72 race/gender/outfit combos")

	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0)


func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: %s" % msg)


func _check_pixels(tex: Texture2D, sid: String, aid: String) -> void:
	var img: Image = tex.get_image()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var slots: Array[int] = [0, 1, 5, 6, 10, 11, 12, 14, 15, 16, 17, 18, 19, 20, 21]
	var bad := 0
	var checked := 0
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5:
				checked += 1
				var slot: int = int(c.r * 255) / 8
				if not slots.has(slot) or c.g > 0.01 or c.b > 0.01:
					bad += 1
					if bad > 5:
						break
		if bad > 5:
			break
	_check(bad == 0, "set %s anim %s: %d opaque pixels valid (bad=%d)" % [sid, aid, checked, bad])


func _check_anchors(anchors: Array, cell: int, sid: String, aid: String) -> void:
	var ok := true
	for i in range(min(anchors.size(), 20)):
		var anch: Dictionary = anchors[i] as Dictionary
		var head: Array = anch.get("head", [])
		if head.size() >= 2:
			var hx: int = head[0]
			var hy: int = head[1]
			if hx < 0 or hx >= cell or hy < 0 or hy >= cell:
				ok = false
		var weapon: Dictionary = anch.get("weapon", {})
		if not weapon.is_empty():
			var grip: Array = weapon.get("grip", [])
			if grip.size() >= 2:
				var gx: int = grip[0]
				var gy: int = grip[1]
				if gx < 0 or gx >= cell or gy < 0 or gy >= cell:
					ok = false
			var ang: float = float(weapon.get("angle", 0.0))
			if ang < -180.0 or ang > 180.0:
				ok = false
	_check(ok, "set %s anim %s anchors valid" % [sid, aid])
