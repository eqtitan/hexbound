extends SceneTree
## Saves a screenshot after a short scripted moment:
## godot --path . -s res://tests/screenshot.gd -- out.png [glade|circle|boss] [--touch-ui]

func _initialize() -> void:
	_run.call_deferred()


func _face(player: Node, target: Vector3) -> void:
	var to: Vector3 = target - player.global_position
	player.cam.yaw = atan2(-to.x, -to.z)
	player.cam.snap()
	player.model.rotation.y = atan2(to.x, to.z)


func _run() -> void:
	var out := "user://shot.png"
	var scene := "glade"
	for a in OS.get_cmdline_user_args():
		if a.ends_with(".png"):
			out = a
		elif a in ["pip", "pause", "low", "over", "glade", "circle", "boss", "title", "spellbook", "settings", "gear", "loot", "village", "shop", "ember", "frost", "travel", "npcs", "dialog", "questlog", "petals"]:
			scene = a
	var gs := root.get_node("GameState")
	gs.saving_enabled = false
	gs.settings["quality"] = 2
	RenderingServer.render_loop_enabled = false # skip drawing while the scene settles
	gs.wipe_memory()
	if scene == "title":
		gs.has_save = true
		gs.level = 4
		gs.checkpoint = 1
		var t: Node = load("res://title.tscn").instantiate()
		root.add_child(t)
		for i in 50: await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 8: await process_frame
		_save(out)
		return
	if scene in ["npcs", "dialog", "pip"]:
		gs.level = 3
		gs.gold = 120
		var v: Node = load("res://village.tscn").instantiate()
		root.add_child(v)
		for i in 20: await physics_frame
		var vp = v.get_node("Player")
		if scene == "npcs":
			vp.global_position = Vector3(-1, 0.1, 2)
			vp.cam.yaw = 0.55
			vp.cam.pitch = -0.25
			vp.cam.snap()
		else:
			vp.global_position = v.NPC_SPOTS["pip" if scene == "pip" else "morwen"] + Vector3(1.4, 0.1, 1.6)
			vp.cam.yaw = 0.75
			vp.cam.pitch = -0.2
			vp.cam.snap()
			for i in 10: await process_frame
			v.interact()
			for i in 60: await process_frame
		for i in 30: await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 8: await process_frame
		_save(out)
		return
	if scene in ["questlog", "petals"]:
		gs.level = 5
		gs.accept_quest("story1")
		gs.accept_quest("pip1")
		gs.quests["pip1"]["n"] = 9
		gs.accept_quest("mirelle1")
		gs.petals = 3
		gs.potion_max = 2
		gs.potions = 2
	if scene in ["village", "shop", "travel"]:
		gs.level = 7
		gs.gold = 860
		gs.cleared_regions = ["moonfall"]
		var v: Node = load("res://village.tscn").instantiate()
		root.add_child(v)
		for i in 20: await physics_frame
		var vp = v.get_node("Player")
		if scene == "village":
			vp.global_position = Vector3(2, 0.1, 9)
			vp.cam.yaw = 0.15
			vp.cam.pitch = -0.32
			vp.cam.snap()
		elif scene == "shop":
			vp.global_position = v.SHOP_POS + Vector3(2.0, 0.1, 0)
			for i in 5: await physics_frame
			v.interact()
			v._dialog._extra()
			v._shop._sel = 4
			v._shop._refresh()
		else:
			vp.global_position = Vector3(0, 0.1, v.PORTAL_Z + 1.8)
			for i in 5: await physics_frame
			v.interact()
		for i in 30: await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 8: await process_frame
		_save(out)
		return
	if scene in ["ember", "frost"]:
		gs.level = 9
		gs.cleared_regions = ["moonfall", "ember"]
		gs.set_region(scene)
	if scene in ["gear", "loot"]:
		var L = load("res://scripts/loot.gd")
		gs.level = 6
		gs.gold = 340
		for slot in ["hat", "robe", "staff"]:
			var it: Dictionary = L.generate(5, [1, 2, 2][["hat", "robe", "staff"].find(slot)], slot)
			gs.equipped[slot] = it
		for r in [0, 1, 0, 2, 1, 3, 0, 1, 2]:
			gs.inventory.append(L.generate(randi_range(4, 7), r))
	if scene in ["spellbook", "settings"]:
		gs.level = 5
		gs.skill_points = 2
		gs.ranks["firebolt"] = 2
		gs.ranks["chain"] = 1
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 20: await physics_frame
	var player = main.get_node("Player")
	player.max_health = 1000
	player.health = 1000

	match scene:
		"loot":
			player.global_position = Vector3(0, 0.3, -2)
			for i in 20: await physics_frame
			var L = load("res://scripts/loot.gd")
			var LD = load("res://scripts/loot_drop.gd")
			var spots := [Vector3(-2, 0, -6), Vector3(1.5, 0, -7), Vector3(3.5, 0, -5), Vector3(-0.5, 0, -9), Vector3(-3.5, 0, -8)]
			var rar := [3, 2, 1, 0, 2]
			for i in spots.size():
				var d = LD.new()
				if i == 3:
					d.gold = 12
				else:
					d.item = L.generate(5, rar[i])
				main.add_child(d)
				d.global_position = player.global_position + spots[i] + Vector3(0, 1, 0)
			player.cam.yaw = 0.0
			player.cam.pitch = -0.3
			player.cam.snap()
			for i in 70: await physics_frame
			main.get_node("HUD").toast("Found: " + gs.inventory[5]["name"], L.color(gs.inventory[5]))
			for i in 5: await process_frame
			_save(out)
			return
		"gear":
			player.global_position = Vector3(0, 0.3, -2)
			for i in 20: await physics_frame
			var hud = main.get_node("HUD")
			hud._toggle_pause()
			hud._open_gear()
			hud._gear._select_bag(gs.inventory[5])
			for i in 10: await process_frame
			_save(out)
			return
		"questlog":
			player.global_position = Vector3(0, 0.3, -2)
			for i in 30: await physics_frame
			var hud = main.get_node("HUD")
			hud._toggle_pause()
			hud._open_quests()
			for i in 10: await process_frame
			_save(out)
			return
		"petals":
			player.global_position = Vector3(-4, 0.3, -11)
			player.cam.yaw = 0.9
			player.cam.pitch = -0.3
			player.cam.snap()
			for i in 60: await physics_frame
			main.get_node("HUD").toast("Petals for a Tonic  3/5", Color("3de1ff"))
			for i in 5: await process_frame
			_save(out)
			return
		"pause", "low", "over":
			player.global_position = Vector3(0, 0.3, -2)
			for i in 30: await physics_frame
			var hud = main.get_node("HUD")
			if scene == "pause":
				hud._toggle_pause()
			elif scene == "over":
				hud._over_text.text = "Score 340  ·  You'll return to the last checkpoint"
				hud._over_menu.visible = true
			else:
				RenderingServer.render_loop_enabled = true
				player.max_health = 100
				player.health = 14
				player.health_changed.emit(14.0, 100.0)
				hud._show_banner("Wave cleared!")
				for i in 14: await process_frame
			for i in 10: await process_frame
			_save(out)
			return
		"spellbook", "settings":
			player.global_position = Vector3(0, 0.3, -2)
			for i in 30: await physics_frame
			var hud = main.get_node("HUD")
			hud._toggle_pause()
			if scene == "spellbook":
				hud._open_spellbook()
			else:
				hud._open_settings()
			for i in 10: await process_frame
			_save(out)
			return
		"glade", "ember", "frost":
			player.global_position = Vector3(0, 0.3, -9)
			for i in 150: await physics_frame
			if "--clean" in OS.get_cmdline_user_args(): # a picture of the place for the travel screen
				main.get_node("HUD").set_shown(false)
				player.health = 72
				for foe in get_nodes_in_group("enemies"): foe.visible = false
				_face(player, player.global_position + Vector3(0, 0, -10))
				player.cam.pitch = -0.06
				player.cam.snap()
				for i in 3: await process_frame
				_save(out)
				return
		"circle":
			for i in 2:
				main._cleared[i] = i == 0
			main._open_barrier(0, true)
			main._cleared[0] = true
			player.global_position = Vector3(0, 0.3, -48)
			for i in 200: await physics_frame
		"boss":
			main._cleared[0] = true
			main._cleared[1] = true
			main._open_barrier(0, true)
			main._open_barrier(1, true)
			player.global_position = Vector3(0, 0.3, -88)
			for i in 150: await physics_frame
			main.boss.take_damage(main.boss.max_health * 0.45)
			for i in 40: await physics_frame

	RenderingServer.render_loop_enabled = true
	player.health = 72
	player.max_health = 100
	player.health_changed.emit(72.0, 100.0)
	var foes: Array = get_nodes_in_group("enemies")
	if scene == "boss":
		_face(player, main.boss.global_position)
	elif foes.size() > 0:
		_face(player, foes[0].global_position)
	for i in 3: await physics_frame
	if scene == "glade":
		player.frost_nova()
	elif scene == "circle":
		player.hex_chain()
	for i in 4: await physics_frame
	player.cast_firebolt()
	for i in 8: await physics_frame
	await process_frame
	await process_frame
	_save(out)


func _save(out: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	var vp := root.get_viewport_rid()
	for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		print("triangles ", RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), "  draw calls ", RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	print("saved ", out)
	quit()
