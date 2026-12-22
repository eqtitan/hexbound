extends SceneTree
## Headless smoke test: godot --headless --path . -s res://tests/smoke_test.gd
## Walks the whole Moonfall Hollow level: sandbox checks, both wave areas,
## checkpoints, death, and the boss fight to victory.


var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _imp(main: Node, pos: Vector3) -> CharacterBody3D:
	var e: CharacterBody3D = load("res://scripts/enemy.gd").new()
	e.speed = 0.0
	main.add_child(e)
	e.global_position = pos + Vector3(0, 0.5, 0)
	return e


func _kill_all() -> void:
	for e in get_nodes_in_group("enemies"):
		if not e.is_in_group("boss") and e.is_alive():
			e.take_damage(9999)


func _tough(player: Node) -> void:
	player.max_health = 5000
	player.health = 5000


func _run() -> void:
	var gs := _gs()
	gs.saving_enabled = false
	gs.wipe_memory()
	await _progression_tests()
	await _loot_tests()
	await _region_tests()
	await _quest_tests()
	await _camera_tests()
	await _beta_tests()
	var main: Node = load("res://main.tscn").instantiate()
	main.encounters_enabled = false
	root.add_child(main)
	await _frames(30)
	var player = main.get_node("Player")
	var hud = main.get_node("HUD")
	_check(player != null and player.is_on_floor(), "witch spawns on the ground")
	_check(hud != null, "HUD spawned")
	_check(main.get_node_or_null("HollowWarlock") != null, "boss waits in the Hollow")
	_check(not main.is_barrier_open(0) and not main.is_barrier_open(1), "both barriers start closed")
	_check(player.find_child("Skeleton3D", true, false) != null and player.find_child("Staff", true, false) != null and player._rig.tree.active, "witch model is built")

	# --- Core moves --------------------------------------------------------
	var p0: Vector3 = player.global_position
	var front_imp := _imp(main, p0 + Vector3(0, 0, -6))
	await _frames(5)
	var mana_before: float = player.mana
	player.cast_firebolt()
	_check(player.mana < mana_before, "casting spends mana")
	await _frames(50)
	_check(front_imp.health < front_imp.max_health, "firebolt hits an imp")
	front_imp.take_damage(999)
	await _frames(30)

	var start: Vector3 = player.global_position
	player.touch_move = Vector2(1, 0)
	await _frames(40)
	player.touch_move = Vector2.ZERO
	_check(player.global_position.x - start.x > 1.5, "touch joystick moves the witch")
	player.jump()
	await _frames(10)
	_check(player.global_position.y > 0.4, "jump lifts the witch")
	await _frames(60)
	var before: Vector3 = player.global_position
	player.dodge()
	await _frames(20)
	_check(before.distance_to(player.global_position) > 2.0, "dodge dashes")

	# Auto-aim works behind the camera (stand clear of the south wall).
	player.global_position = p0 + Vector3(0, 0, -3)
	await _frames(5)
	var behind_cam: Vector3 = player.cam.global_basis.z
	behind_cam.y = 0
	var back_imp := _imp(main, player.global_position + behind_cam.normalized() * 6.0)
	await _frames(5)
	_check(player._target_ring.visible, "target ring marks the imp behind the camera")
	player._cast_cooldown = 0
	player.mana = 100
	player.cast_firebolt()
	await _frames(40)
	_check(back_imp.health < back_imp.max_health, "firebolt hits an imp behind the camera")
	back_imp.take_damage(999)
	await _frames(30)

	# --- Hex Chain ---------------------------------------------------------
	player.mana = 100
	player._chain_cooldown = 0
	player.hex_chain()
	_check(is_equal_approx(player.mana, 100.0), "hex chain keeps mana with no enemy near")
	var chain_imps := []
	for i in 3:
		chain_imps.append(_imp(main, p0 + Vector3(i * 2.5 - 2.5, 0, -6 - i)))
	await _frames(5)
	player.hex_chain()
	_check(player.mana < 100.0 and player._chain_cooldown > 0.0, "hex chain spends mana and goes on cooldown")
	var zapped := 0
	for e in chain_imps:
		if not e.is_alive() or e.health < e.max_health:
			zapped += 1
	_check(zapped == 3, "hex chain jumps across 3 imps (%d hit)" % zapped)
	_kill_all()
	await _frames(30)

	# --- Brute -------------------------------------------------------------
	_tough(player)
	player.global_position = p0
	var brute: CharacterBody3D = load("res://scripts/brute.gd").new()
	main.add_child(brute)
	brute.global_position = p0 + Vector3(0, 0.5, -5)
	var hp0: float = player.health
	for i in 400:
		await physics_frame
		if player.health < hp0:
			break
	_check(hp0 - player.health >= 20.0, "brute slams the witch (%d damage)" % (hp0 - player.health))
	_check(brute.max_health > 150.0, "brute is tougher than an imp (%d hp)" % brute.max_health)
	brute.take_damage(9999)
	await _frames(30)

	# --- The Glade ---------------------------------------------------------
	main.encounters_enabled = true
	_tough(player)
	player.global_position = Vector3(0, 0.3, -13)
	await _frames(10)
	_check(main.zone_index == 0 and main.wave == 1, "entering the Glade starts wave 1")
	await _frames(150)
	var imps := get_nodes_in_group("enemies").filter(func(e): return not e.is_in_group("boss"))
	_check(imps.size() == 4, "Glade wave 1 spawns 4 imps (got %d)" % imps.size())
	var imp = imps[0]
	var d0: float = imp.global_position.distance_to(player.global_position)
	await _frames(40)
	var d1: float = imp.global_position.distance_to(player.global_position)
	_check(d1 < d0 - 0.5 or d1 < 2.0, "imps chase the witch (%.1f -> %.1f)" % [d0, d1])
	var hp1: float = player.health
	for i in 600:
		await physics_frame
		if player.health < hp1:
			break
	_check(player.health < hp1, "imps damage the witch")

	player.mana = 100
	player._nova_cooldown = 0
	var near := []
	for e in get_nodes_in_group("enemies"):
		if e.global_position.distance_to(player.global_position) < 5.0 and not e.is_in_group("boss"):
			near.append(e)
	player.frost_nova()
	_check(player._nova_cooldown > 0.0, "frost nova goes on cooldown")
	var slowed := near.size() > 0
	for e in near:
		if is_instance_valid(e) and e.is_alive() and e._slow_timer <= 0.0:
			slowed = false
	_check(slowed, "frost nova slows %d nearby imps" % near.size())

	var score_before: int = main.score
	_kill_all()
	await _frames(20)
	_check(main.enemies_left == 0, "Glade wave 1 defeated")
	_check(main.score >= score_before + 40 + 50, "score counts kills and wave bonus (%d)" % main.score)
	await _frames(60 * 3)
	_check(main.wave == 2, "wave 2 starts after a break")
	await _frames(60 * 3)
	_kill_all()
	await _frames(30)
	_check(main.is_barrier_open(0), "clearing the Glade opens the first barrier")
	_check(_gs().checkpoint == 1, "checkpoint saved after the Glade")

	# --- The Broken Circle -------------------------------------------------
	_tough(player)
	player.global_position = Vector3(0, 0.3, -54)
	await _frames(60 * 4)
	var brutes := get_nodes_in_group("enemies").filter(func(e): return e.score_value == 40)
	_check(main.zone_index == 1 and brutes.size() == 1, "Broken Circle wave 1 brings a brute (%d)" % brutes.size())
	_kill_all()
	await _frames(60 * 6)
	_check(main.wave == 2, "Broken Circle wave 2 starts")
	_kill_all()
	await _frames(30)
	_check(main.is_barrier_open(1), "clearing the Broken Circle opens the second barrier")
	_check(_gs().checkpoint == 2, "checkpoint saved at the boss gate")

	# --- Pause, death, checkpoint ------------------------------------------
	hud._toggle_pause()
	_check(paused and hud._pause_menu.visible, "pause menu opens and pauses")
	hud._toggle_pause()
	_check(not paused, "resume unpauses")

	player.max_health = 100
	player.health = 5
	player._hurt_timer = 0
	player._dodge_timer = 0
	player.take_damage(10)
	_check(not player.is_alive(), "witch can fall")
	await create_timer(1.5).timeout
	_check(hud.is_game_over(), "game over screen shows")

	# "Try again" reloads the level: the witch comes back at the boss gate.
	main.queue_free()
	await _frames(5)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(30)
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	_check(player.global_position.z < -70.0, "retry starts at the last checkpoint (z %.0f)" % player.global_position.z)
	_check(main.is_barrier_open(0) and main.is_barrier_open(1), "cleared barriers stay open after retry")

	# --- Boss --------------------------------------------------------------
	_tough(player)
	var boss = main.get_node("HollowWarlock")
	player.global_position = Vector3(0, 0.3, -90)
	await _frames(10)
	_check(boss._awake, "entering the Hollow wakes the boss")
	_check(hud._boss_panel.visible, "boss health bar shows")
	var orbs_seen := false
	var hp2: float = player.health
	for i in 300:
		await physics_frame
		for n in main.get_children():
			if n is Area3D and n.get_script() == load("res://scripts/enemy_bolt.gd"):
				orbs_seen = true
		if orbs_seen and player.health < hp2:
			break
	_check(orbs_seen, "boss throws orb volleys")
	_check(player.health < hp2, "boss orbs hurt the witch")

	boss.take_damage(boss.max_health * 0.45)
	_check(boss.phase == 2, "boss enters phase 2 at 60%")
	await _frames(90)
	var minions := get_nodes_in_group("enemies").filter(func(e): return not e.is_in_group("boss"))
	_check(minions.size() >= 3, "boss summons imps in phase 2 (%d)" % minions.size())
	boss.take_damage(boss.max_health * 0.3)
	_check(boss.phase == 3, "boss enters phase 3 at 30%")
	var runes_seen := false
	for i in 120:
		await physics_frame
		for n in main.get_children():
			if n.get_script() == load("res://scripts/rune_circle.gd"):
				runes_seen = true
		if runes_seen:
			break
	_check(runes_seen, "boss drops rune circles in phase 3")

	boss.take_damage(99999)
	await _frames(10)
	var boss_items := get_nodes_in_group("loot").filter(func(d): return not d.item.is_empty())
	var best_rarity := -1
	for d in boss_items:
		best_rarity = maxi(best_rarity, int(d.item["rarity"]))
	_check(boss_items.size() >= 2 and best_rarity >= 2, "boss drops 2+ items including a rare or better (%d, best %d)" % [boss_items.size(), best_rarity])
	_check(main.finished, "defeating the boss wins the level")
	_check(_gs().checkpoint == 0 and _gs().best_time > 0.0, "win resets checkpoint and records a best time")
	var left := get_nodes_in_group("enemies").filter(func(e): return is_instance_valid(e) and e.is_alive())
	_check(left.is_empty(), "minions die with the boss")
	await create_timer(2.5).timeout
	_check(hud.is_victory_shown(), "victory screen shows")
	paused = false

	await _title_tests()
	await _polish_tests()

	print("RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(failures)


func _gs() -> Node:
	return root.get_node("GameState")


# --- 100-hour build, part 1: saves, settings, levels, spells, title --------------

func _progression_tests() -> void:
	var gs := _gs()
	# XP and levels.
	var need: int = gs.xp_needed()
	gs.add_xp(need - 1)
	_check(gs.level == 1, "level 1 until the XP bar fills")
	gs.add_xp(1)
	_check(gs.level == 2 and gs.skill_points == 1, "filling the XP bar levels up and gives a skill point")
	_check(gs.max_health() > 100.0 and gs.max_mana() > 100.0, "levels raise max health and mana")

	# Spell upgrades.
	var main: Node = load("res://main.tscn").instantiate()
	main.encounters_enabled = false
	root.add_child(main)
	await _frames(10)
	var player = main.get_node("Player")
	_check(is_equal_approx(player.max_health, gs.max_health()), "witch starts with her level's max health")
	var base_bolt: float = player.firebolt_damage()
	_check(gs.upgrade("firebolt") and gs.skill_points == 0, "spending a point ranks up Firebolt")
	_check(player.firebolt_damage() > base_bolt, "ranked Firebolt hits harder (%.0f -> %.0f)" % [base_bolt, player.firebolt_damage()])
	_check(not gs.upgrade("nova"), "no upgrade without skill points")
	gs.ranks["chain"] = 4
	_check(player.chain_targets() == 6 and player.chain_cooldown_total() < 8.0, "Hex Chain ranks add jumps and cut cooldown")
	gs.ranks["chain"] = 0

	# Level up mid-fight refills the witch.
	player.health = 10
	gs.add_xp(gs.xp_needed())
	await _frames(2)
	_check(gs.level == 3 and is_equal_approx(player.health, player.max_health), "level up mid-fight heals the witch to her new max")

	# Kills grant XP through the level.
	var xp0: int = gs.xp
	var lvl0: int = gs.level
	var e := _imp(main, player.global_position + Vector3(0, 0, -5))
	e.died.connect(main._on_enemy_died)
	e.take_damage(999)
	await _frames(5)
	_check(gs.xp > xp0 or gs.level > lvl0, "defeating an imp gives XP")

	# Settings apply live.
	gs.set_setting("quality", 0)
	_check(is_equal_approx(main.get_viewport().scaling_3d_scale, 0.7), "low graphics lowers render scale")
	gs.set_setting("quality", 2)
	_check(main.get_viewport().msaa_3d == Viewport.MSAA_2X, "high graphics turns on anti-aliasing")
	gs.set_setting("quality", 1)
	gs.set_setting("master", 0.0)
	_check(AudioServer.get_bus_volume_db(0) < -60.0, "master volume slider mutes")
	gs.set_setting("master", 0.8)
	gs.set_setting("sfx", 0.5)
	var sfx_bus := AudioServer.get_bus_index("SFX")
	_check(sfx_bus > 0 and AudioServer.get_bus_volume_db(sfx_bus) < -5.0, "sound effects slider sets the SFX bus")

	# Pause menu panels.
	var hud = main.get_node("HUD")
	hud._toggle_pause()
	hud._open_settings()
	_check(hud._settings.visible, "settings open from the pause menu")
	hud._back()
	_check(not hud._settings.visible and paused, "back closes settings but stays paused")
	hud._open_spellbook()
	_check(hud._spellbook.visible, "spellbook opens from the pause menu")
	hud._back()
	hud._back()
	_check(not paused, "back again resumes")

	# Save and load round trip (to a test file, never the real save).
	gs.saving_enabled = true
	gs.save_path = "user://test_save.json"
	gs.checkpoint = 1
	gs.ranks["nova"] = 2
	gs.set_setting("sensitivity", 1.4)
	gs.save_game()
	var saved_level: int = gs.level
	gs.wipe_memory()
	_check(gs.level == 1 and not gs.has_save, "memory wiped before reload")
	gs.load_game()
	_check(gs.level == saved_level and gs.checkpoint == 1 and gs.rank("nova") == 2 \
			and is_equal_approx(float(gs.settings["sensitivity"]), 1.4) and gs.has_save,
			"save file restores level, checkpoint, spells and settings")
	var f := FileAccess.open(gs.save_path, FileAccess.WRITE)
	f.store_string("{broken")
	f = null
	gs.wipe_memory()
	gs.load_game()
	_check(gs.level == 1, "a corrupt save does not crash and starts fresh")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.save_path))
	gs.saving_enabled = false
	gs.save_path = "user://save.json"

	main.queue_free()
	await _frames(5)
	gs.wipe_memory()


func _title_tests() -> void:
	var gs := _gs()
	paused = false
	for c in root.get_children():
		if not c.name in ["GameState", "Sfx", "Music", "Fade"]:
			c.queue_free()
	await _frames(5)
	gs.wipe_memory()
	var title: Node = load("res://title.tscn").instantiate()
	root.add_child(title)
	await _frames(10)
	var buttons := title.find_children("*", "Button", true, false).map(func(b): return b.text)
	_check("New game" in buttons and not ("Continue" in buttons), "title shows New game, no Continue without a save")
	title.queue_free()
	await _frames(3)
	gs.has_save = true
	gs.level = 4
	title = load("res://title.tscn").instantiate()
	root.add_child(title)
	await _frames(10)
	buttons = title.find_children("*", "Button", true, false).map(func(b): return b.text)
	_check("Continue" in buttons, "title shows Continue when a save exists")
	title._new_game_pressed()
	_check(title._confirm.visible, "New game asks before erasing a save")
	title.queue_free()
	await _frames(3)


# --- 100-hour build, part 2: loot and gear ------------------------------------

func _loot_tests() -> void:
	var gs := _gs()
	gs.wipe_memory()
	var Loot = load("res://scripts/loot.gd")
	var common: Dictionary = Loot.generate(5, 0, "staff")
	var legend: Dictionary = Loot.generate(5, 3, "robe")
	_check(common["stats"].size() == 1 and common["stats"].has("power"), "a common staff rolls spell power only")
	_check(legend["stats"].size() == 4 and legend["stats"].has("vitality"), "a legendary robe rolls 4 stats including health")
	var low: Dictionary = Loot.generate(1, 1, "hat")
	var high: Dictionary = Loot.generate(20, 1, "hat")
	_check(high["stats"]["focus"] > low["stats"]["focus"], "higher item levels roll bigger numbers")
	_check(legend["name"] != "" and Loot.describe(legend).contains("Legendary"), "items get names and descriptions (%s)" % legend["name"])
	var back: Dictionary = Loot.sanitize(JSON.parse_string(JSON.stringify(legend)))
	_check(back["rarity"] == 3 and back["stats"].size() == 4 and typeof(back["ilvl"]) == TYPE_INT, "items survive a trip through JSON")

	# Equip, stats and swap.
	var hp0: float = gs.max_health()
	gs.add_item(legend)
	_check(gs.inventory.size() == 1, "found items go in the bag")
	gs.equip(int(legend["id"]))
	_check(gs.equipped.has("robe") and gs.inventory.is_empty(), "equipping moves the item from the bag to the witch")
	_check(gs.max_health() > hp0, "a robe raises max health (%.0f -> %.0f)" % [hp0, gs.max_health()])
	var robe2: Dictionary = Loot.generate(5, 0, "robe")
	gs.add_item(robe2)
	gs.equip(int(robe2["id"]))
	_check(gs.equipped["robe"]["id"] == robe2["id"] and gs.find_item(int(legend["id"])).size() > 0, "equipping a new robe swaps the old one into the bag")

	var staff: Dictionary = Loot.generate(10, 2, "staff")
	gs.add_item(staff)
	gs.equip(int(staff["id"]))
	_check(gs.spell_power() > 1.0, "a staff adds spell power (x%.2f)" % gs.spell_power())
	gs.equipped["charm"] = {"id": 1, "slot": "charm", "rarity": 3, "ilvl": 99, "name": "t", "stats": {"haste": 90.0}}
	_check(is_equal_approx(gs.stat("haste"), 40.0), "cooldown reduction is capped at 40%")
	gs.equipped.erase("charm")

	# Salvage and a full bag.
	var gold0: int = gs.gold
	var junk: Dictionary = Loot.generate(3, 0, "hat")
	gs.add_item(junk)
	var got: int = gs.salvage(int(junk["id"]))
	_check(got > 0 and gs.gold == gold0 + got, "salvaging gives gold (+%d)" % got)
	while gs.inventory.size() < gs.INVENTORY_SIZE:
		gs.add_item(Loot.generate(2, 0, "charm"))
	var gold1: int = gs.gold
	_check(not gs.add_item(Loot.generate(2, 0, "charm")) and gs.gold > gold1, "a full bag salvages new finds for gold")
	gs.inventory.clear()
	var weak: Dictionary = Loot.generate(1, 0, "staff")
	weak["stats"] = {"power": 1.0}
	gs.add_item(weak)
	_check(gs.salvage_weaker() > 0 and gs.inventory.is_empty(), "Salvage weaker clears gear worse than what is worn")

	# Save and load gear.
	gs.saving_enabled = true
	gs.save_path = "user://test_save.json"
	gs.add_item(Loot.generate(4, 1, "hat"))
	gs.save_game()
	var worn_ids := []
	for k in gs.equipped:
		worn_ids.append(int(gs.equipped[k]["id"]))
	var bag_n: int = gs.inventory.size()
	var gold2: int = gs.gold
	gs.wipe_memory()
	gs.load_game()
	var ids_back := []
	for k in gs.equipped:
		ids_back.append(int(gs.equipped[k]["id"]))
	ids_back.sort()
	worn_ids.sort()
	_check(ids_back == worn_ids and gs.inventory.size() == bag_n and gs.gold == gold2, "save file keeps worn gear, bag and gold")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.save_path))
	gs.saving_enabled = false
	gs.save_path = "user://save.json"

	# In the level: drops, pickup, live stat updates, gear screen.
	var main: Node = load("res://main.tscn").instantiate()
	main.encounters_enabled = false
	root.add_child(main)
	await _frames(10)
	var player = main.get_node("Player")
	var hud = main.get_node("HUD")
	_check(is_equal_approx(player.max_health, gs.max_health()), "witch's max health includes gear")
	var gem: MeshInstance3D = player.find_child("Gem", true, false)
	_check(gem != null and Color(gem.get_active_material(0).get_shader_parameter("color")).is_equal_approx(Loot.color(gs.equipped["staff"])), "staff gem glows in the staff's rarity colour")

	gs.inventory.clear()
	var gold3: int = gs.gold
	var brute: CharacterBody3D = load("res://scripts/brute.gd").new()
	brute.loot_chance = 1.0
	brute.speed = 0.0
	main.add_child(brute)
	brute.global_position = player.global_position + Vector3(0, 0.5, -4)
	await _frames(5)
	brute.take_damage(9999)
	await _frames(5)
	var drops := get_nodes_in_group("loot")
	_check(drops.size() >= 2, "a brute drops gold and gear (%d drops)" % drops.size())
	await _frames(40)
	player.global_position = brute.global_position if is_instance_valid(brute) else player.global_position + Vector3(0, 0, -4)
	for i in 120:
		await physics_frame
		if get_nodes_in_group("loot").is_empty():
			break
	_check(get_nodes_in_group("loot").is_empty(), "walking near drops collects them")
	_check(gs.gold > gold3 and gs.inventory.size() >= 1, "gold and the item reach the witch (gold %d, bag %d)" % [gs.gold, gs.inventory.size()])

	var hp_before: float = player.max_health
	var big: Dictionary = Loot.generate(30, 3, "robe")
	gs.add_item(big)
	hud._toggle_pause()
	hud._open_gear()
	_check(hud._gear.visible, "gear screen opens from the pause menu")
	hud._gear._select_bag(big)
	hud._gear._on_equip()
	_check(gs.equipped["robe"]["id"] == big["id"], "equip button on the gear screen wears the item")
	_check(player.max_health > hp_before, "witch's max health updates live (%.0f -> %.0f)" % [hp_before, player.max_health])
	hud._back()
	hud._back()
	_check(not paused, "back closes the gear screen and resumes")

	main.queue_free()
	await _frames(5)
	gs.wipe_memory()


# --- 100-hour build, part 3: regions, village, shop ----------------------------

func _region_tests() -> void:
	var gs := _gs()
	gs.wipe_memory()
	var R = load("res://scripts/regions.gd")
	var ok := true
	for id in R.ORDER:
		var r: Dictionary = R.get_region(id)
		ok = ok and r["zones"].size() == 3 and r["outline"].size() > 4 and r.has("boss")
	_check(ok and R.ORDER.size() == 3, "three regions, each with three areas and a boss")
	_check(gs.is_unlocked("moonfall") and not gs.is_unlocked("ember") and not gs.is_unlocked("frost"), "only Moonfall Hollow is open at first")
	gs.record_win(100.0)
	_check(gs.is_unlocked("ember") and not gs.is_unlocked("frost") and gs.shop_stock.size() == 6, "beating Moonfall opens Ember Marsh and restocks the shop")
	gs.checkpoint = 2
	gs.set_region("ember")
	_check(gs.region == "ember" and gs.checkpoint == 0, "travelling to a new region starts at its entrance")
	gs.checkpoint = 1
	gs.set_region("moonfall")
	gs.set_region("ember")
	_check(gs.checkpoint == 1, "each region remembers its own checkpoint")
	gs.checkpoint = 0
	_check(gs.drop_ilvl() >= R.min_ilvl("ember"), "Ember Marsh drops higher item levels (%d)" % gs.drop_ilvl())

	# Ember Marsh level.
	var main: Node = load("res://main.tscn").instantiate()
	main.encounters_enabled = false
	root.add_child(main)
	await _frames(15)
	var player = main.get_node("Player")
	_tough(player)
	_check(main.region_id == "ember" and main.boss_name() == "The Bog Hag", "Ember Marsh builds with the Bog Hag as boss")
	var imp: CharacterBody3D = main.make_enemy("imp")
	_check(imp.max_health > 50.0 and imp.score_value > 10, "Ember Marsh enemies are tougher and worth more (%d hp)" % imp.max_health)
	imp.free()
	var wisp: CharacterBody3D = main.make_enemy("wisp")
	main.add_child(wisp)
	wisp.global_position = player.global_position + Vector3(0, 0.5, -8)
	var hp0: float = player.health
	var bolt_seen := false
	for i in 300:
		await physics_frame
		for n in main.get_children():
			if n is Area3D and n.get_script() == load("res://scripts/enemy_bolt.gd"):
				bolt_seen = true
		if player.health < hp0:
			break
	_check(bolt_seen and player.health < hp0, "fire wisps shoot the witch from range")
	_check(wisp.global_position.distance_to(player.global_position) > 3.5, "wisps keep their distance (%.1f m)" % wisp.global_position.distance_to(player.global_position))
	wisp.take_damage(9999)
	await _frames(20)
	main.encounters_enabled = true
	player.global_position = Vector3(0, 0.3, -13)
	await _frames(60 * 3)
	var kinds := {}
	for e in get_nodes_in_group("enemies"):
		if not e.is_in_group("boss"):
			kinds[e.get_script().resource_path.get_file()] = true
	_check(kinds.has("caster.gd") and kinds.has("enemy.gd"), "Cinder Fen waves mix imps and wisps")
	main.queue_free()
	await _frames(5)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await _frames(3)

	# Frostspire: ice slows the witch.
	gs.cleared_regions.append("ember")
	gs.set_region("frost")
	main = load("res://main.tscn").instantiate()
	main.encounters_enabled = false
	root.add_child(main)
	await _frames(15)
	player = main.get_node("Player")
	_tough(player)
	_check(main.boss_name() == "The Frost Warlock" and main.boss.variant["minion"] == "brute", "Frostspire's boss is the Frost Warlock, who summons golems")
	var ice: CharacterBody3D = main.make_enemy("wisp")
	_check(ice.chill_on_hit > 0.0, "ice wisps chill on hit")
	main.add_child(ice)
	ice.global_position = player.global_position + Vector3(0, 0.5, -8)
	for i in 300:
		await physics_frame
		if player.is_chilled():
			break
	_check(player.is_chilled(), "an ice bolt chills the witch")
	ice.take_damage(99999)
	var start: Vector3 = player.global_position
	player.touch_move = Vector2(1, 0)
	await _frames(30)
	var slow_dist: float = player.global_position.distance_to(start)
	player._chill_timer = 0.0
	player._set_chill_look(false)
	start = player.global_position
	player.touch_move = Vector2(-1, 0)
	await _frames(30)
	player.touch_move = Vector2.ZERO
	var fast_dist: float = player.global_position.distance_to(start)
	_check(slow_dist < fast_dist * 0.8, "chilled witch moves slower (%.1f vs %.1f)" % [slow_dist, fast_dist])
	main.boss.wake()
	main.boss.take_damage(main.boss.max_health * 0.45)
	main.boss._summon(3)
	await _frames(3)
	var golems := get_nodes_in_group("enemies").filter(func(e): return e.get_script().resource_path.ends_with("brute.gd"))
	_check(golems.size() == 1, "the Frost Warlock summons one golem at a time")
	main.queue_free()
	await _frames(5)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await _frames(3)

	# Shop.
	gs.restock_shop()
	gs.gold = 0
	gs.inventory.clear()
	_check(not gs.buy(0), "can't buy without enough gold")
	var price: int = gs.price(gs.shop_stock[0])
	gs.gold = price + 5
	_check(gs.buy(0) and gs.gold == 5 and gs.inventory.size() == 1 and gs.shop_stock.size() == 5, "buying takes gold and puts the item in the bag")
	gs.gold = gs.reroll_cost()
	_check(gs.reroll_shop() and gs.gold == 0 and gs.shop_stock.size() == 6, "paying to restock refills the shop")

	# Village.
	gs.set_region("moonfall")
	gs.cleared_regions = ["moonfall"]
	var village: Node = load("res://village.tscn").instantiate()
	root.add_child(village)
	await _frames(15)
	var vp = village.get_node("Player")
	_check(vp != null and vp.is_on_floor() and village.get_node_or_null("HUD") != null, "Hexhaven loads with the witch and HUD")
	vp.global_position = village.SHOP_POS + Vector3(2.0, 0.1, 0)
	await _frames(5)
	_check(village._prompt.visible and village._prompt.text == "Talk: Mirelle", "walking up to Mirelle with an errand shows Talk")
	village.interact()
	_check(village._dialog.visible and village._dialog.mode == "offer" and paused, "talking to Mirelle offers her errand")
	village._dialog._extra()
	_check(village._shop.visible and not village._dialog.visible and paused, "Browse wares opens the shop")
	village._shop.close()
	_check(not paused, "closing the shop resumes")
	vp.global_position = Vector3(village.PORTAL_X[2], 0.1, village.PORTAL_Z + 1.75 + 1.8)
	await _frames(5)
	_check(village._prompt.text == "Locked", "the Frostspire portal is locked before Ember Marsh is beaten")
	village.interact()
	_check(village._travel.visible and village._travel_go.disabled, "a locked portal explains what to do and can't be used")
	village._close_overlays()
	vp.global_position = Vector3(village.PORTAL_X[1], 0.1, village.PORTAL_Z + 1.8)
	await _frames(5)
	_check(village._prompt.text == "Travel: Ember Marsh", "the Ember Marsh portal offers travel once open")
	village.interact()
	_check(not village._travel_go.disabled, "travel button is enabled for an open region")
	village._close_overlays()
	village.queue_free()
	await _frames(5)

	# Old saves: a past win counts as Moonfall cleared.
	gs.wipe_memory()
	gs.saving_enabled = true
	gs.save_path = "user://test_save.json"
	var f := FileAccess.open(gs.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"level": 4, "wins": 1, "best_time": 300.0, "checkpoint": 0}))
	f = null
	gs.load_game()
	_check("moonfall" in gs.cleared_regions and gs.is_unlocked("ember") and gs.best_time_for("moonfall") == 300.0, "saves from 0.4.0 keep their Moonfall win")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.save_path))
	gs.saving_enabled = false
	gs.save_path = "user://save.json"
	gs.wipe_memory()


func _quest_tests() -> void:
	var gs := _gs()
	gs.wipe_memory()
	_check(gs.npc_marker("morwen") == "!" and gs.next_offer("morwen") == "story1", "Elder Morwen starts with the first story quest")
	_check(gs.npc_marker("pip") == "!" and gs.npc_marker("mirelle") == "!", "Pip and Mirelle have quests from the start")
	_check(not gs.is_available("story2") and not gs.accept_quest("story2"), "story quests unlock in order")
	_check(gs.accept_quest("story1") and gs.quest_state("story1") == "active", "accepting a quest makes it active")
	_check("Hollow Moon" in gs.tracked_text(), "the tracker shows the active quest")
	_check(gs.npc_marker("morwen") == "", "no marker while the quest is under way")
	gs.set_region("moonfall")
	gs.record_win(200.0)
	_check(gs.quest_state("story1") == "ready" and gs.npc_marker("morwen") == "?", "beating the boss readies the story quest (? marker)")
	var gold: int = gs.gold
	var bag: int = gs.inventory.size()
	_check(gs.turn_in("story1") and gs.gold == gold + 100 and gs.inventory.size() == bag + 1, "turning in pays gold and gives the reward item")
	_check(gs.inventory[-1]["slot"] == "staff" and int(gs.inventory[-1]["rarity"]) == 1, "story reward is a Magic staff")
	_check(gs.quest_state("story1") == "done" and gs.next_offer("morwen") == "story2", "the story moves on to Ember Marsh")
	# Old saves that already beat a boss finish the quest as soon as it's taken.
	gs.cleared_regions.append("ember")
	gs.accept_quest("story2")
	_check(gs.quest_state("story2") == "ready", "a boss beaten before taking the quest counts")
	gs.cleared_regions.erase("ember")

	gs.accept_quest("pip1")
	gs.notify_kill("brute")
	_check(gs.quest_n("pip1") == 0, "brutes don't count for an imp quest")
	for i in 14:
		gs.notify_kill("imp")
	_check(gs.quest_state("pip1") == "active" and gs.quest_n("pip1") == 14, "kills are counted (14/15)")
	gs.notify_kill("imp")
	_check(gs.quest_state("pip1") == "ready", "the 15th imp completes Imp Trouble")
	gs.turn_in("pip1")
	_check(gs.is_available("pip2") and gs.is_available("pip4") and not gs.is_available("pip3"), "Pip's next quests open; the wisp hunt waits for Ember Marsh")

	_check(gs.accept_quest("mirelle1"), "Mirelle's petal errand can be taken")
	for i in 4:
		gs.add_petal()
	_check(gs.quest_state("mirelle1") == "active" and gs.quest_n("mirelle1") == 4, "petals count toward the errand")
	gs.add_petal()
	_check(gs.quest_state("mirelle1") == "ready", "five petals complete it")
	_check(gs.turn_in("mirelle1") and gs.petals == 0 and gs.potion_max == 2 and gs.potions == 2, "petals are handed over and two tonics unlocked")
	_check(gs.use_potion() and gs.potions == 1, "drinking a tonic uses a charge")
	gs.refill_potions()
	_check(gs.potions == 2, "tonics refill")

	# Bounties after Pip's list.
	for id in ["pip2", "pip3", "pip4"]:
		gs.quests[id] = {"state": "done", "n": 0}
	_check(gs.next_offer("pip") == "bounty" and not gs.bounty.is_empty(), "Pip posts a bounty once his list is done")
	gs.accept_quest("bounty")
	var g: Dictionary = gs.bounty["goal"]
	for i in int(g["count"]):
		gs.notify_kill(g["kind"])
	_check(gs.quest_state("bounty") == "ready", "the bounty fills up")
	gs.turn_in("bounty")
	_check(gs.bounties_done == 1 and gs.bounty.is_empty() and gs.next_offer("pip") == "bounty", "bounty claimed and a fresh one is posted")

	# Save and load keep quest progress.
	gs.saving_enabled = true
	gs.save_path = "user://test_save.json"
	gs.save_game()
	var q_before: Dictionary = gs.quests.duplicate(true)
	var pm: int = gs.potion_max
	gs.wipe_memory()
	gs.load_game()
	_check(gs.quest_state("story1") == "done" and gs.quest_state("story2") == "ready" and gs.potion_max == pm and gs.quests.size() == q_before.size(), "quests and tonics survive save and load")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.save_path))
	gs.saving_enabled = false
	gs.save_path = "user://save.json"

	# Every sound the scripts ask for is in the game, and so is every picture.
	var sfx := root.get_node("Sfx")
	var ask := RegEx.create_from_string("Sfx\\.play(?:_at)?\\(\"([a-z_]+)\"")
	var see := RegEx.create_from_string("UI\\.(tex|icon)\\(\"([a-z_]+)\"\\)")
	var missing := []
	var asked := {}
	for file in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):
			continue
		var code := FileAccess.get_file_as_string("res://scripts/" + file)
		for m in ask.search_all(code):
			var name := m.get_string(1)
			asked[name] = true
			# "step_" and "boss_" get the rest of their name while playing.
			var full: Array = {"step_": ["step_stone", "step_grass", "step_snow"], "boss_": ["boss_moonfall", "boss_ember", "boss_frost"]}.get(name, [name])
			for n in full:
				if not sfx.has(n):
					missing.append(n)
		for m in see.search_all(code):
			var pic := ("ic_" if m.get_string(1) == "icon" else "") + m.get_string(2)
			if not ResourceLoader.exists("res://ui/%s.png" % pic):
				missing.append(pic)
	_check(asked.size() > 25 and missing.is_empty(), "every sound and picture the game asks for exists (%d sounds) %s" % [asked.size(), missing])

	# Hexhaven: talk to Morwen, take a quest.
	gs.wipe_memory()
	var village: Node = load("res://village.tscn").instantiate()
	root.add_child(village)
	await _frames(15)
	var vp = village.get_node("Player")
	var faces := {}
	for id in village._people:
		var who = village._people[id]
		faces[who._face.get_surface_override_material(0).albedo_texture.resource_path] = true
		for shape in ["blink", "open", "smile", "brows"]:
			_check(who._face.find_blend_shape_by_name(shape) >= 0, "%s can move: %s" % [id, shape])
		for clip in ["idle", "talk", "listen", "yes"]:
			_check(who.anim.has_animation(clip), "%s has the gesture %s" % [id, clip])
	_check(faces.size() == 3, "the three villagers have three different faces")
	_check(village._markers["morwen"].text == "!" and village._markers["pip"].text == "!", "! markers float over the villagers")
	var hud = village.get_node("HUD")
	_check(hud._objective.text == "Talk to Elder Morwen", "the objective points new witches to Morwen")
	vp.global_position = village.NPC_SPOTS["morwen"] + Vector3(0, 0.1, 1.5)
	await _frames(5)
	_check(village._prompt.visible and village._prompt.text == "Talk: Elder Morwen", "walking up to Morwen shows Talk")
	village.interact()
	_check(village._dialog.visible and village._dialog.mode == "offer" and paused, "Morwen offers The Hollow Moon")
	var elder = village._people["morwen"]
	_check(village._close_up.current and not hud._root.visible, "talking cuts to a close-up and clears the screen")
	var widest := 0.0
	for i in 60:
		await process_frame
		widest = maxf(widest, elder.expression("open"))
	_check(widest > 0.15, "Morwen's lips move while she talks (%.2f)" % widest)
	_check(village._dialog._text.visible_ratio > 0.0 and village._dialog._text.text.length() > 40, "her words appear letter by letter")
	village._dialog._accept()
	_check(not village._dialog.visible and not paused and gs.quest_state("story1") == "active", "Accept takes the quest and closes the dialog")
	_check(vp.cam.camera.current and vp.visible and hud._root.visible, "the camera and HUD come back afterwards")
	await _frames(3)
	_check("Hollow Moon" in hud._tracker.text and village._markers["morwen"].text == "", "tracker updates and Morwen's marker clears")
	village.interact()
	_check(village._dialog.mode == "active", "talking again gives a reminder")
	village._dialog.close()
	gs.set_region("moonfall")
	gs.record_win(100.0)
	await _frames(2)
	_check(village._markers["morwen"].text == "?", "? marker once the quest is done")
	village.interact()
	_check(village._dialog.mode == "turn_in", "Morwen thanks you and offers the reward")
	village._dialog._claim()
	_check(gs.quest_state("story1") == "done" and village._dialog.visible and village._dialog.mode == "offer", "claiming leads straight into the next story quest")
	village._dialog.close()
	hud._open_gear()
	_check(hud._gear.visible and hud._gear._doll != null, "the Gear screen shows the witch")
	hud._back()
	_check(not hud._gear.visible, "back closes the Gear screen")
	hud._hp_bar.value = 40.0
	hud._hp_bar.max_value = 100.0
	_check(is_equal_approx(hud._hp_bar.share(), 0.4), "the health bar follows her health")
	hud._open_quests()
	_check(hud._quest_log.visible, "the quest log opens from the pause menu")
	hud._back()
	_check(not hud._quest_log.visible, "back closes the quest log")
	village.queue_free()
	await _frames(5)

	# Regions: petals grow, enemies count for quests, tonics heal.
	gs.wipe_memory()
	gs.accept_quest("pip1")
	gs.accept_quest("mirelle1")
	gs.potion_max = 2
	gs.refill_potions()
	var main: Node = load("res://main.tscn").instantiate()
	main.encounters_enabled = false
	root.add_child(main)
	await _frames(20)
	var player = main.get_node("Player")
	_tough(player)
	var petals := get_nodes_in_group("petal")
	_check(petals.size() == 6, "six Moonpetals grow in the region")
	player.global_position = petals[0].global_position + Vector3(0, 0.1, 0)
	await _frames(5)
	_check(gs.petals == 1 and get_nodes_in_group("petal").size() == 5, "walking into a Moonpetal picks it")
	var imp := _imp(main, player.global_position + Vector3(0, 0, -4))
	await _frames(2)
	imp.take_damage(9999)
	await _frames(2)
	_check(gs.quest_n("pip1") == 1, "an imp killed in a region counts for Imp Trouble")
	player.health = player.max_health * 0.3
	var hp: float = player.health
	player.drink_potion()
	_check(player.health > hp and gs.potions == 1, "drinking a tonic heals and uses a charge")
	var ev := InputEventAction.new()
	ev.action = "potion"
	ev.pressed = true
	player.health = player.max_health * 0.3
	Input.parse_input_event(ev)
	await _frames(3)
	_check(gs.potions == 0, "the tonic key drinks one")
	player.health = player.max_health * 0.3
	_check(not player.drink_potion(), "no tonics left: nothing happens")
	main.queue_free()
	await _frames(5)
	gs.wipe_memory()


# --- 100-hour build, part 5: music and polish -----------------------------------

func _polish_tests() -> void:
	var gs := _gs()
	var music: Node = root.get_node("Music")
	var fade: Node = root.get_node("Fade")
	for t in ["title", "village", "moonfall", "ember", "frost", "boss"]:
		var st = load("res://music/%s.ogg" % t)
		_check(st is AudioStreamOggVorbis and st.get_length() > 10.0, "music track %s is there (%.0fs)" % [t, st.get_length() if st else 0.0])
	music.play("ember")
	_check(music.current == "ember" and music._players[music._active].stream.loop, "music plays and loops")
	music.play("")
	_check(music.current == "", "music can fade out")
	gs.set_setting("music", 0.5)
	var bus := AudioServer.get_bus_index("Music")
	_check(bus != -1 and absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.5)) < 0.01, "music volume setting drives the Music bus")
	gs.set_setting("vibration", false)
	_check(gs.settings["vibration"] == false, "vibration can be turned off")
	gs.set_setting("vibration", true)
	gs.set_setting("music", 0.6)
	_check(load("res://art/icon_192.png") != null and load("res://art/splash.png") != null, "launcher icon and splash load")
	# Scene changes fade and start the right music.
	for c in root.get_children():
		if not c.name in ["GameState", "Sfx", "Music", "Fade"]:
			c.queue_free()
	await _frames(3)
	gs.wipe_memory()
	fade.go("res://village.tscn")
	await create_timer(1.2).timeout
	_check(current_scene != null and current_scene.name == "Village" and not fade.busy, "fading into Hexhaven works")
	_check(music.current == "village", "Hexhaven plays the village theme")
	gs.set_region("ember")
	gs.cleared_regions = ["moonfall"]
	current_scene.travel("ember")
	await create_timer(1.5).timeout
	_check(current_scene != null and current_scene.name == "Main" and music.current == "ember", "travelling to Ember Marsh plays its music")
	current_scene.queue_free()
	await _frames(5)


# --- 0.8.1: cameras and the beta menu --------------------------------------------

func _off(player: Node, t: Node3D) -> float:
	var to: Vector3 = t.global_position - player.global_position
	return absf(angle_difference(player.cam.yaw, atan2(-to.x, -to.z)))


func _sees(player: Node, t: Node3D) -> bool:
	return player.cam.camera.is_position_in_frustum(t.global_position + Vector3(0, 0.8, 0)) \
			and player.cam.camera.is_position_in_frustum(player.global_position + Vector3(0, 0.9, 0))


func _camera_tests() -> void:
	var gs := _gs()
	gs.wipe_memory()
	var main: Node = load("res://main.tscn").instantiate()
	main.encounters_enabled = false
	root.add_child(main)
	await _frames(20)
	var player = main.get_node("Player")
	var cam = player.cam
	var touch = load("res://scripts/hud.gd").TouchControls.new()
	touch.player = player
	touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.get_node("HUD").add_child(touch)
	_tough(player)
	player.global_position = Vector3(0, 0.1, -10)
	await _frames(20)

	# Smart turns to a foe at her side, and keeps both in the picture.
	cam.yaw = 0.0
	var imp := _imp(main, player.global_position + Vector3(6, 0, 1))
	await _frames(150)
	_check(cam.subject == imp and _off(player, imp) < 0.35, "Smart camera turns to an enemy at the side (%.2f rad off)" % _off(player, imp))
	_check(_sees(player, imp), "Smart camera keeps witch and enemy in the picture")
	# A drag wins over the automatic turning for a moment.
	var was: float = cam.yaw
	cam.touch_drag(Vector2(-150, 0))
	var dragged: float = cam.yaw
	await _frames(20)
	_check(absf(angle_difference(was, dragged)) > 0.5 and absf(angle_difference(cam.yaw, dragged)) < 0.05, "dragging holds the camera where it was put")
	# Someone standing behind the camera must not shove it forward.
	cam.yaw = 0.0
	gs.settings["camera"] = _rigs().FREE
	await _frames(60)
	var open_len: float = cam._len
	var blocker := _imp(main, player.global_position + Vector3(0, 0, 3))
	await _frames(20)
	_check(cam._len > open_len - 0.3, "an enemy behind the camera doesn't push it in (%.1f m)" % cam._len)
	_check(absf(cam.yaw) < 0.01, "Free camera stays still in a fight")

	# Lock-on: holds, switches by swipe, moves on, lets go.
	gs.settings["camera"] = _rigs().LOCK
	await _frames(90)
	_check(cam.locked != null and _off(player, cam.locked) < 0.12, "Lock-on faces its target")
	var first: Node3D = cam.locked
	_check(player._find_target(player.global_position, Vector3.FORWARD) == first, "spells aim at the locked enemy")
	var down := InputEventScreenTouch.new()
	down.index = 3
	down.pressed = true
	down.position = Vector2(700, 300)
	touch._on_touch(down)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = Vector2(860, 300)
	touch._on_drag(drag)
	_check(cam.locked != null and cam.locked != first, "swiping switches the locked target")
	var second: Node3D = cam.locked
	await _frames(30)
	second.take_damage(9999)
	await _frames(10)
	_check(cam.locked == first, "when the target dies, the lock moves to the next enemy")
	first.take_damage(9999)
	await _frames(10)
	_check(cam.locked == null, "no enemies left: the lock lets go")
	await _frames(60)

	# The Lock button works in the other modes, and never picks the sleeping boss.
	gs.settings["camera"] = _rigs().SMART
	cam.press_lock()
	_check(cam.locked == null, "nothing to lock: the button does nothing")
	var third := _imp(main, player.global_position + Vector3(-4, 0, -5))
	await _frames(5)
	touch._press("Lock")
	_check(cam.locked == third, "the Lock button locks on")
	touch._press("Lock")
	_check(cam.locked == null, "pressing it again lets go")
	third.take_damage(9999)
	await _frames(70)

	# Steering turns the view; nothing ever jumps.
	for m in 5:
		gs.settings["camera"] = m
		cam.yaw = 0.0
		player.global_position = Vector3(-4, 0.1, -14)
		await _frames(40)
		var y0: float = cam.yaw
		player.touch_move = Vector2(0.8, -0.6)
		var worst := 0.0
		var foe: Node3D = null
		var last: Vector3 = cam.camera.global_position
		var stamp := Time.get_ticks_usec()
		for i in 100:
			if i == 40:
				foe = _imp(main, player.global_position + Vector3(4, 0, 4))
			await process_frame
			var now := Time.get_ticks_usec()
			var p: Vector3 = cam.camera.global_position
			worst = maxf(worst, p.distance_to(last))
			last = p
		player.touch_move = Vector2.ZERO
		var turned := absf(angle_difference(y0, cam.yaw))
		_check(worst < 1.2, "%s camera moves without jumps (largest step %.2f m)" % [_rigs().NAMES[m], worst])
		if m == _rigs().FOLLOW:
			_check(turned > 0.5, "Follow camera swings round behind her")
		if m in [_rigs().OVERHEAD, _rigs().FREE]:
			_check(turned < 0.01, "%s camera doesn't turn by itself" % _rigs().NAMES[m])
		if m == _rigs().OVERHEAD:
			_check(cam.pitch < -0.9 and cam._len > 8.0, "Overhead camera looks down from high up")
		cam.set_lock(null)
		foe.take_damage(9999)
		await _frames(5)
	gs.settings["camera"] = _rigs().SMART

	# Back against the wall she still can be seen.
	player.global_position = Vector3(0, 0.1, 7.5)
	cam.yaw = 0.0
	cam.pitch = _rigs().REST_PITCH
	await _frames(120)
	var eye: Vector3 = cam.camera.global_position
	_check(player.model.visible and eye.distance_to(player.global_position + Vector3(0, 1, 0)) > 1.5, "back to a wall, the camera rises instead of pressing into her (%.1f m)" % eye.distance_to(player.global_position))
	main.queue_free()
	await _frames(5)

	# A real wave, in every mode: is the fight on screen?
	for m in 5:
		gs.wipe_memory()
		gs.settings["camera"] = m
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		await _frames(10)
		player = main.get_node("Player")
		_tough(player)
		player.global_position = Vector3(0, 0.1, -9)
		var seen := 0
		var total := 0
		for i in 420:
			player.touch_move = Vector2(sin(i * 0.02), cos(i * 0.013)) * 0.8
			await physics_frame
			if i > 120 and player._current_target and player._current_target.is_in_group("enemies"):
				total += 1
				if player.cam.camera.is_position_in_frustum(player._current_target.global_position + Vector3(0, 0.8, 0)):
					seen += 1
		var share := 100.0 * seen / maxi(total, 1)
		print("INFO  %s: the enemy she aims at is on screen %d%% of a real fight" % [_rigs().NAMES[m], share])
		if m == _rigs().SMART:
			_check(share > 75.0, "Smart camera shows the enemy she is aiming at")
		if m == _rigs().LOCK:
			_check(share > 85.0, "Lock-on camera shows its target")
		main.queue_free()
		await _frames(5)
	gs.wipe_memory()


func _beta_tests() -> void:
	var gs := _gs()
	gs.wipe_memory()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(10)
	var player = main.get_node("Player")
	var hud = main.get_node("HUD")
	var beta = hud._beta
	_check(beta != null, "beta menu is there in a test build")
	hud._open_beta()
	_check(beta.visible and paused, "the BETA button opens it and pauses")
	beta._on_switch(true, "god", "")
	beta._on_switch(true, "mana", "")
	beta._on_switch(true, "cooldowns", "")
	beta._on_switch(true, "onehit", "")
	hud._back()
	_check(not beta.visible and not paused, "back closes it")
	var hp: float = player.health
	player.take_damage(50)
	_check(player.health == hp, "cheat: can't be hurt")
	player.mana = 0.0
	player.frost_nova()
	player.frost_nova()
	_check(player.mana >= 0.0 and player._nova_cooldown == 0.0, "cheat: endless mana and no cooldowns")
	var e := _imp(main, player.global_position + Vector3(0, 0, -5))
	e.take_damage(1)
	_check(not e.is_alive(), "cheat: one-hit kills")
	beta._levels()
	beta._spells()
	beta._gold()
	beta._gear()
	beta._tonics()
	_check(gs.level == 6 and gs.rank("chain") == gs.MAX_RANK and gs.gold == 1000 and gs.potions == 5, "gifts: levels, spells, gold, tonics")
	_check(gs.equipped.size() == load("res://scripts/loot.gd").SLOTS.size() and int(gs.equipped["staff"]["rarity"]) == 3, "gifts: a Legendary set")
	_check(not main.beta_win_area(), "no fight on: nothing to win")
	player.global_position = Vector3(0, 0.1, -9)
	await _frames(60)
	_check(main.beta_win_area(), "win this area works in a fight")
	await _frames(5)
	_check(main.is_barrier_open(0) and gs.checkpoint == 1, "winning opens the way on")
	gs.cheats["god"] = true
	main.queue_free()
	await _frames(5)
	gs.wipe_memory()
	_check(not gs.cheat("god"), "cheats are off after a reset")


## Test scripts load before the autoloads, so game classes are fetched at run time.
func _rigs() -> GDScript:
	return load("res://scripts/camera_rig.gd")
