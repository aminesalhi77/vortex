extends SceneTree

func _initialize() -> void:
	print("[TEST] CharacterRig.has_art() = ", CharacterRig.has_art())
	
	# Create a minimal main node manually to avoid full world gen
	var main_script: Node = (load("res://scripts/main.gd") as Script).new()
	root.add_child(main_script)
	
	# Create a small world
	var world: WorldData = WorldData.new(12345, "test")
	Combat.world = world
	main_script.set("world", world)
	
	# Build minimal setup
	main_script.call("_build_renderer")
	main_script.call("_build_entities")
	main_script.call("_build_player")
	
	call_deferred("_check_after_ready", main_script)
	
func _check_after_ready(main_script: Node) -> void:
	var entities: Node = main_script.get_node_or_null("Entities")
	if entities == null:
		print("[TEST] Entities node not found")
		quit(1)
	
	var player: Node = entities.get_node_or_null("Player")
	print("[TEST] player=", player)
	
	if player == null:
		print("[TEST] Player node not found")
		quit(1)
	
	var equip: Node = player.get_node_or_null("PlayerEquipment")
	var body: Node = player.get_node_or_null("Body")
	print("[TEST] equip=", equip, " body=", body)
	
	if body != null:
		var rig: Node = body.get("rig")
		print("[TEST] rig=", rig, " rig_type=", rig.get_class() if rig else "null")
		print("[TEST] body.active=", body.get("active"))
		if rig != null:
			print("[TEST] rig.fit = ", rig.get("fit"))
		
		# Equip a full set - berserkers_harness (T0 warrior)
		equip.call("equip", "head", "berserkers_harness_helm")
		equip.call("equip", "body", "berserkers_harness_plate")
		equip.call("equip", "legs", "berserkers_harness_greaves")
		equip.call("equip", "feet", "berserkers_harness_boots")
		
		# Call visual update
		main_script.call("_update_armor_visuals")
		
		call_deferred("_check_armor", rig)
	
func _check_armor(rig: Node) -> void:
	var helm: Sprite2D = rig.call("layer_sprite", "ArmorHelmet")
	var chest: Sprite2D = rig.call("layer_sprite", "ArmorChest")
	var legs: Sprite2D = rig.call("layer_sprite", "ArmorLegs")
	var boots: Sprite2D = rig.call("layer_sprite", "ArmorBoots")
	
	print("[TEST] helm texture=", helm.texture, " path=", helm.texture.resource_path if helm.texture else "null")
	print("[TEST] chest texture=", chest.texture, " path=", chest.texture.resource_path if chest.texture else "null")
	print("[TEST] legs texture=", legs.texture, " path=", legs.texture.resource_path if legs.texture else "null")
	print("[TEST] boots texture=", boots.texture, " path=", boots.texture.resource_path if boots.texture else "null")
	
	var ok: bool = true
	if helm == null or helm.texture == null:
		print("[TEST] FAIL: helm missing")
		ok = false
	if chest == null or chest.texture == null:
		print("[TEST] FAIL: chest missing")
		ok = false
	if legs == null or legs.texture == null:
		print("[TEST] FAIL: legs missing")
		ok = false
	if boots == null or boots.texture == null:
		print("[TEST] FAIL: boots missing")
		ok = false
	
	if ok:
		print("[TEST] PASS: all armor pieces rendered")
		quit(0)
	else:
		quit(1)