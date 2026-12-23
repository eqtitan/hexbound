extends ColorRect
## Settings overlay used by the title screen and the pause menu.
## Changes apply at once and are saved when the panel closes.

signal closed

var _pages: Array[Control] = []
var _hint: Label
var _camera_row: HBoxContainer


func _ready() -> void:
	UI.veil(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	col.add_child(UI.heading("Settings", 42))
	var tabs := UI.choice("", ["General", "Camera"], 0, _show_page)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.get_child(0).visible = false
	col.add_child(tabs)
	var s: Dictionary = GameState.settings

	var general := _page(col)
	general.add_child(UI.slider("Master volume", 0.0, 1.0, 0.05, s["master"],
			func(v): GameState.set_setting("master", v)))
	general.add_child(UI.slider("Music", 0.0, 1.0, 0.05, s["music"],
			func(v): GameState.set_setting("music", v)))
	general.add_child(UI.slider("Sound effects", 0.0, 1.0, 0.05, s["sfx"],
			func(v): GameState.set_setting("sfx", v)))
	general.add_child(UI.slider("Button size", 0.8, 1.3, 0.05, s["button_scale"],
			func(v): GameState.set_setting("button_scale", v)))
	general.add_child(UI.choice("Vibration", ["Off", "On"], 1 if s.get("vibration", true) else 0,
			func(i):
				GameState.set_setting("vibration", i == 1)
				if i == 1:
					Input.vibrate_handheld(80)))
	general.add_child(UI.choice("Graphics", ["Low", "Medium", "High"], int(s["quality"]),
			func(i): GameState.set_setting("quality", i)))
	var credit := UI.label("Witch based on \"Sintel\" by Blender Studio (sintel.org), CC BY, modified. Sounds include \"Oculus Audio Pack 01\" by Oculus VR, LLC, CC BY 4.0, mixed. Faces: MakeHuman. Surface scans: Poly Haven and ambientCG. Motion: Mesh2Motion.", 12, UI.COL_DIM)
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	general.add_child(credit)

	var cam := _page(col)
	_camera_row = UI.choice("View", CameraRig.NAMES, int(s.get("camera", 0)), _pick_camera)
	cam.add_child(_camera_row)
	_hint = UI.label("", 18, UI.COL_CYAN)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cam.add_child(_hint)
	cam.add_child(UI.slider("Distance", 0.7, 1.6, 0.05, s.get("camera_distance", 1.0),
			func(v): GameState.set_setting("camera_distance", v)))
	cam.add_child(UI.slider("Drag speed", 0.4, 2.0, 0.1, s["sensitivity"],
			func(v): GameState.set_setting("sensitivity", v)))
	cam.add_child(UI.choice("Screen shake", ["Off", "On"], 1 if s.get("shake", true) else 0,
			func(i): GameState.set_setting("shake", i == 1)))
	_show_page(0)
	_show_hint()

	var done := UI.button("Done")
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close)
	col.add_child(done)


func _page(parent: Control) -> VBoxContainer:
	var p := VBoxContainer.new()
	p.add_theme_constant_override("separation", 8)
	parent.add_child(p)
	_pages.append(p)
	return p


func _show_page(i: int) -> void:
	for k in _pages.size():
		_pages[k].visible = k == i


func _pick_camera(i: int) -> void:
	GameState.set_setting("camera", i)
	_show_hint()


func _show_hint() -> void:
	_hint.text = CameraRig.HINTS[clampi(int(GameState.settings.get("camera", 0)), 0, 4)]


func open() -> void:
	# The View button may have changed the camera since this panel was built.
	var picked := int(GameState.settings.get("camera", 0))
	(_camera_row.get_child(1 + clampi(picked, 0, 4)) as Button).set_pressed_no_signal(true)
	_show_hint()
	UI.reveal(self)


func close() -> void:
	visible = false
	Sfx.play("close", 0.0)
	GameState.save_game()
	closed.emit()
