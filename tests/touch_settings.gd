extends SceneTree
## Works every control in Settings with real finger events, then restarts the save.
## Needs a window (headless drops touches):
##   xvfb-run -a godot --path . --audio-driver Dummy -s res://tests/touch_settings.gd

const SAVE := "user://touch_settings_test.json"
var gs: Node
var fails := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _finger(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = root.get_final_transform() * at
	e.pressed = down
	Input.parse_input_event(e)
	await _frames()


func _slide(from: Vector2, to: Vector2) -> void:
	await _finger(from, true)
	for i in 6:
		var e := InputEventScreenDrag.new()
		e.position = root.get_final_transform() * from.lerp(to, (i + 1) / 6.0)
		e.relative = (to - from) / 6.0
		Input.parse_input_event(e)
		await _frames(1)
	await _finger(to, false)


func _tap(c: Control) -> void:
	var at := c.get_global_rect().get_center()
	await _finger(at, true)
	await _finger(at, false)


func _row(menu: Control, text: String) -> Control:
	for l in menu.find_children("*", "Label", true, false):
		if l.text == text:
			return l.get_parent()
	return null


## Loudest moment on a bus over the next second, in dB.
func _loudest(bus: String) -> float:
	var top := -200.0
	for i in 20:
		await create_timer(0.05).timeout
		top = maxf(top, AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(bus), 0))
	return top


## Moves the volumes by finger and measures the sound that really comes out.
func _listen(menu: Control, where: String) -> void:
	for pair in [["Music", "Music"], ["Sound effects", "SFX"], ["Master volume", "Master"]]:
		var s: HSlider = _row(menu, pair[0]).find_children("*", "HSlider", true, false)[0]
		var r := s.get_global_rect()
		var y := r.get_center().y
		await _slide(Vector2(r.position.x + r.size.x * 0.5, y), Vector2(r.end.x + 60, y))
		if pair[1] == "SFX":
			root.get_node("Sfx").play("burst", 0.0)
		var loud := await _loudest(pair[1])
		await _slide(Vector2(r.position.x + r.size.x * 0.5, y), Vector2(r.position.x - 60, y))
		await create_timer(0.3).timeout
		if pair[1] == "SFX":
			root.get_node("Sfx").play("burst", 0.0)
		var quiet := await _loudest(pair[1])
		_check(loud > -45.0 and quiet < -70.0, "%s: %s is heard at full (%.0f dB) and silent at zero (%.0f dB)" % [where, pair[0], loud, quiet])
		await _slide(Vector2(r.position.x + r.size.x * 0.5, y), Vector2(r.end.x + 60, y))


func _use(menu: Control, where: String) -> void:
	for page in [["General", {"Master volume": "master", "Music": "music", "Sound effects": "sfx", "Button size": "button_scale"},
			{"Vibration": "vibration", "Graphics": "quality"}],
			["Camera", {"Distance": "camera_distance", "Drag speed": "sensitivity"}, {"View": "camera", "Screen shake": "shake"}]]:
		for b in menu.find_children("*", "Button", true, false):
			if b.text == page[0]:
				await _tap(b)
		for text in page[1]:
			var key: String = page[1][text]
			var s: HSlider = _row(menu, text).find_children("*", "HSlider", true, false)[0]
			var r := s.get_global_rect()
			var y := r.get_center().y
			_check(s.is_visible_in_tree(), "%s: %s is on the page" % [where, text])
			await _slide(Vector2(r.position.x + r.size.x * 0.5, y), Vector2(r.end.x + 60, y))
			_check(is_equal_approx(gs.settings[key], s.max_value), "%s: dragging %s right sets the most (%s)" % [where, text, gs.settings[key]])
			await _slide(Vector2(r.position.x + r.size.x * 0.5, y), Vector2(r.position.x - 60, y))
			_check(is_equal_approx(gs.settings[key], s.min_value), "%s: dragging %s left sets the least (%s)" % [where, text, gs.settings[key]])
			await _finger(Vector2(r.position.x + r.size.x * 0.75, y), true)
			await _finger(Vector2(r.position.x + r.size.x * 0.75, y), false)
			var v: float = gs.settings[key]
			_check(v > lerpf(s.min_value, s.max_value, 0.65) and v < lerpf(s.min_value, s.max_value, 0.85), "%s: tapping %s jumps there (%s)" % [where, text, v])
			if key in ["master", "music", "sfx"]:
				var bus := AudioServer.get_bus_index({"master": "Master", "music": "Music", "sfx": "SFX"}[key])
				_check(absf(db_to_linear(AudioServer.get_bus_volume_db(bus)) - v) < 0.01, "%s: %s changes what is heard" % [where, text])
		for text in page[2]:
			var key: String = page[2][text]
			var row := _row(menu, text)
			for i in range(row.get_child_count() - 1, 0, -1):
				await _tap(row.get_child(i))
				_check(int(gs.settings[key]) == i - 1, "%s: %s can be set to %s" % [where, text, row.get_child(i).text])
			# leave it on something other than the default
			await _tap(row.get_child(1 if int(gs.DEFAULT_SETTINGS[key]) != 0 else 2))


func _run() -> void:
	gs = root.get_node("GameState")
	gs.save_path = SAVE
	gs.saving_enabled = true
	gs.settings = gs.DEFAULT_SETTINGS.duplicate()
	for place in ["title", "main"]:
		change_scene_to_file("res://%s.tscn" % place)
		await create_timer(1.0).timeout
		root.disable_3d = true # only the menus matter here, and this is much faster
		var menu: Control
		if place == "title":
			menu = current_scene._settings
			menu.open()
		else:
			var hud: Node = current_scene.get_node("HUD")
			paused = true
			menu = hud._settings
			hud._open_settings()
		await create_timer(0.5).timeout
		await _listen(menu, place)
		await _use(menu, place)
		if place == "main":
			var vp := root.get_viewport()
			_check(is_equal_approx(vp.scaling_3d_scale, 0.7), "graphics Low lowers the picture detail")
		for b in menu.find_children("*", "Button", true, false):
			if b.text == "Done":
				await _tap(b)
		_check(not menu.visible, place + ": Done closes the panel")
		var want: Dictionary = gs.settings.duplicate()
		gs.settings = gs.DEFAULT_SETTINGS.duplicate()
		gs.load_game()
		for k in want:
			_check(is_equal_approx(float(gs.settings[k]), float(want[k])), "%s: %s is kept after a restart" % [place, k])
		paused = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	root.disable_3d = false
	print("RESULT: %d failures" % fails)
	quit(1 if fails else 0)
