extends SceneTree

# Probe to test _update_armor_visuals in main.gd with actual player node

func _initialize() -> void:
	# Load the main scene
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main_node: Node = main_scene.instantiate()
	root.add_child(main_node)
	
	# Wait a frame for _ready
	await get_tree().process_frame
	await get_tree().process_frame
	
	var main_script: Main = main_node
	var player: Node = main_node.get_node("Player")
	
	# Check node structure
	var equip: Node = player.get_node_or_null("PlayerEquipment")
	var body: Node = player.get_node_or_null("Body")
	print("[PROBE] equip=", equip, " body=", body)
	
	if equip == null or body == null:
		print("[PROBE] FAIL: equip or body null")
		quit(1)
	
	var rig: Node = body.get("rig")
	print("[PROBE] rig=", rig, " has_method=", rig != null and rig.has_method("set_armor_piece"))
	
	if rig == null or not rig.has_method("set_armor_piece"):
		print("[PROBE] FAIL: rig null or missing method")
		quit(1)
	
	# Equip some armor
	var equip_script: PlayerEquipment = equip
	equip_script.equip("head", "iron_helmet")
	equip_script.equip("body", "iron_chestplate")
	equip_script.equip("legs", "iron_leggings")
	equip_script.equip("feet", "iron_boots")
	
	# Call the visual update
	main_script._update_armor_visuals()
	
	await get_tree().process_frame
	
	# Check if sprites have textures
	var rig_script: CharacterRig = rig as CharacterRig
	var helm: Sprite2D = rig_script.layer_sprite("ArmorHelmet")
	var chest: Sprite2D = rig_script.layer_sprite("ArmorChest")
	var legs: Sprite2D = rig_script.layer_sprite("ArmorLegs")
	var boots: Sprite2D = rig_script.layer_sprite("ArmorBoots")
	
	print("[PROBE] helm texture=", helm.texture)
	print("[PROBE] chest texture=", chest.texture)
	print("[PROBE] legs texture=", legs.texture)
	print("[PROBE] boots texture=", boots.texture)
	
	var ok: bool = true
	if helm == null or helm.texture == null:
		print("[PROBE] FAIL: helm missing")
		ok = false
	if chest == null or chest.texture == null:
		print("[PROBE] FAIL: chest missing")
		ok = false
	if legs == null or legs.texture == null:
		print("[PROBE] FAIL: legs missing")
		ok = false
	if boots == null or boots.texture == null:
		print("[PROBE] FAIL: boots missing")
		ok = false
	
	if ok:
		print("[PROBE] PASS: all armor pieces rendered")
		quit(0)
	else:
		quit(1)