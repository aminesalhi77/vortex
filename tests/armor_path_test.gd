extends SceneTree

func _initialize() -> void:
	# Test the armor visual logic directly without full world gen
	print("[TEST] CharacterRig.has_art() = ", CharacterRig.has_art())
	
	# Load the rig and test with a known armor set
	var RigScript := load("res://scripts/entities/character_rig.gd")
	var rig: CharacterRig = RigScript.new()
	root.add_child(rig)
	
	# Set up a character with male_average fit
	rig.set_character({
		"race": "human",
		"appearance": {"gender": "male", "body": "average"},
		"class": "warrior"
	})
	
	# Test with a T0 warrior set - berserkers_harness
	var set_data: Dictionary = ArmorSets.get_set("berserkers_harness")
	print("[TEST] set_data = ", set_data)
	
	var overlay_paths: Dictionary = set_data.get("overlay", {})
	print("[TEST] overlay_paths = ", overlay_paths)
	
	var overlay_piece: String = "body"
	var overlay_path: String = str(overlay_paths[overlay_piece])
	print("[TEST] overlay_path = ", overlay_path)
	
	var filename: String = overlay_path.get_file().get_basename()
	print("[TEST] filename = ", filename)
	
	var rig_fit: String = "male_average"
	var fit_overlay_tex: String = "res://assets/armor/overlays/%s/%s.png" % [rig_fit, filename]
	print("[TEST] fit_overlay_tex = ", fit_overlay_tex, " exists = ", ResourceLoader.exists(fit_overlay_tex))
	
	var overlay_key: String = ""
	if ResourceLoader.exists(fit_overlay_tex):
		overlay_key = "../../armor/overlays/%s/%s" % [rig_fit, filename]
		print("[TEST] overlay_key = ", overlay_key)
	
	var tex_path: String = "res://assets/sprites/character/%s.png" % overlay_key
	print("[TEST] tex_path = ", tex_path, " exists = ", ResourceLoader.exists(tex_path))
	
	# Now test setting it on the rig
	if not overlay_key.is_empty():
		rig.set_armor_piece("chest", overlay_key, ["#5e3522"], ["#7a4a2e"], "full")
		
		var chest: Sprite2D = rig.layer_sprite("ArmorChest")
		print("[TEST] chest texture = ", chest.texture)
		print("[TEST] chest texture path = ", chest.texture.resource_path if chest.texture else "null")
	
	# Also test the fallback path (class-affinity sprite)
	var armor_type: String = "plate"
	var piece: String = "chest"
	var art_key: String = "armor/%s_%s_%s" % [armor_type, piece, rig_fit]
	print("[TEST] fallback art_key = ", art_key)
	
	var fallback_tex_path: String = "res://assets/sprites/character/%s.png" % art_key
	print("[TEST] fallback tex_path = ", fallback_tex_path, " exists = ", ResourceLoader.exists(fallback_tex_path))
	
	if ResourceLoader.exists(fallback_tex_path):
		rig.set_armor_piece("chest", art_key, ["#5e3522"], ["#7a4a2e"], "full")
		var chest2: Sprite2D = rig.layer_sprite("ArmorChest")
		print("[TEST] chest2 texture = ", chest2.texture)
		print("[TEST] chest2 texture path = ", chest2.texture.resource_path if chest2.texture else "null")
	
	quit(0)