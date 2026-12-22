extends Node3D
## Title screen: a small moonlit scene with the witch and a warlock facing off,
## plus Continue / New game / Settings / Quit.

const SettingsMenu := preload("res://scripts/settings_menu.gd")
const LEVEL_SCENE := "res://village.tscn"

var _witch: WitchRig
var _warlock: Node3D
var _cam: Camera3D
var _t := 0.0
var _confirm: Control
var _settings: Control
var _env: Environment
var _sun: DirectionalLight3D


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_scene()
	Music.play("title")
	Sfx.ambience("moonfall")
	_build_ui()
	GameState.apply_graphics(get_viewport(), _env, _sun)
	GameState.settings_changed.connect(func(): GameState.apply_graphics(get_viewport(), _env, _sun))


func _process(delta: float) -> void:
	_t += delta
	if _witch:
		_witch.motion(0.0, false, delta)
	if _warlock:
		_warlock.position.y = 0.3 + sin(_t * 1.3) * 0.12
	_cam.position = Vector3(1.1 + sin(_t * 0.15) * 0.5, 1.25, 6.2)
	_cam.look_at(Vector3(0.9, 1.75, 0.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _settings and _settings.visible:
			_settings.close()
		elif _confirm and _confirm.visible:
			_confirm.visible = false
		else:
			get_tree().quit()


# --- Scene -------------------------------------------------------------------

func _build_scene() -> void:
	var pal: Dictionary = Regions.get_region("moonfall")["palette"]
	var look: Dictionary = World.LOOKS["moonfall"]
	var made := World.atmosphere(self, pal, look, Vector3(0.16, 0.30, -0.94))
	_env = made[0]
	_sun = made[1]
	var outside := func(x, z): return Vector2((x - 2.0) * 0.75, z).length() - 9.0
	var height := func(x, z): return World.hill(Vector2((x - 2.0) * 0.75, z).length() - 9.0, x, z) if z < 3.0 else 0.0
	World.terrain(self, height, World.ground_mat(look, Vector3(3.4, -1.5, 4.5)), -36, 40, -48, 14)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	World.dress_slopes(self, outside, height, Rect2(-28, -40, 60, 40), "pine", look, rng, 0.8)
	var tufts := []
	for i in 420:
		var p := Vector3(rng.randf_range(-9, 13), -0.02, rng.randf_range(-9, 4.2))
		if Vector2(p.x - 3.4, p.z + 1.5).length() > 4.8:
			tufts.append(World.place(p, rng.randf() * TAU, rng.randf_range(0.6, 1.2)))
	World.grass(self, tufts, look)
	var ring := FX.circle_mesh(3.6, Color("ff3df2"), 1.4)
	ring.position = Vector3(3.4, 0.04, -1.5)
	add_child(ring)
	for q in [[-0.6, -3.2, 5.0], [7.4, -3.6, 5.6], [9.4, 0.2, 2.2]]:
		var stone := World.pillar(q[2], int(q[2] * 10), look, Color("3de1ff"), q[2] < 3.0)
		stone.position = Vector3(q[0], 0, q[1])
		add_child(stone)
	World.crystals(self, [World.place(Vector3(-3.6, 0, -2.4), 0.4, 1.5), World.place(Vector3(7.6, 0, 0.6), 1.0, 1.0), World.place(Vector3(0.0, 0, -5.4), 2.0, 1.3)], Color("3de1ff"))
	World.lamp(self, Vector3(-3.2, 1.2, -1.6), Color("3de1ff"), 2.5, 7.0)
	World.motes(self, Vector3(2, 1.6, 0), Vector3(8, 1.6, 5), look["motes"], 40)
	World.mist(self, Vector3(2, 0.5, -3), Vector3(10, 0.3, 5), _env.fog_light_color.lightened(0.25), 9)

	_witch = WitchRig.create()
	add_child(_witch)
	_witch.position = Vector3(2.35, 0, 2.3)
	_witch.rotation.y = deg_to_rad(12)
	var key := OmniLight3D.new()
	key.light_color = Color("ffd0f0")
	key.light_energy = 1.6
	key.omni_range = 5.0
	key.position = Vector3(1.2, 2.3, 4.6)
	add_child(key)
	_warlock = Node3D.new()
	_warlock.add_child(Creatures.warlock())
	_warlock.add_child(Creatures.orbs(Color("ff9f1c")))
	_warlock.get_child(0).play("idle")
	_warlock.position = Vector3(5.0, 0.3, -3.0)
	_warlock.rotation.y = deg_to_rad(-30)
	add_child(_warlock)

	_cam = Camera3D.new()
	_cam.fov = 48
	add_child(_cam)


# --- UI ----------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# A soft shade behind the menu so the text stays readable over the scene.
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.04, 0.02, 0.09, 0.85), Color(0.04, 0.02, 0.09, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 760
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.offset_left = 80
	col.add_theme_constant_override("separation", 8)
	root.add_child(col)

	var t := UI.title("Hexbound", 112)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.add_theme_constant_override("line_spacing", -30)
	t.add_theme_constant_override("shadow_outline_size", 34)
	col.add_child(t)
	var rule := UI.divider(470)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)
	var sub := UI.label("Witches. Warlocks. One very bad night.", 20, UI.COL_DIM)
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	col.add_child(gap)

	if GameState.has_save:
		var cont := UI.button("Continue", 340, 64, 24, "moon")
		cont.pressed.connect(_continue)
		cont.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cont.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(cont)
		var info := UI.label(_save_summary(), 16, UI.COL_DIM)
		col.add_child(info)
		cont.grab_focus.call_deferred()
	var ng := UI.button("New game", 340, 64, 24, "gear")
	ng.pressed.connect(_new_game_pressed)
	ng.alignment = HORIZONTAL_ALIGNMENT_LEFT
	ng.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(ng)
	var st := UI.button("Settings", 340, 64, 24, "settings")
	st.pressed.connect(func(): _settings.open())
	st.alignment = HORIZONTAL_ALIGNMENT_LEFT
	st.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(st)
	var q := UI.button("Quit", 340, 64, 24, "exit")
	q.pressed.connect(func(): get_tree().quit())
	q.alignment = HORIZONTAL_ALIGNMENT_LEFT
	q.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(q)

	var ver := UI.label("v" + str(ProjectSettings.get_setting("application/config/version", "")), 14, UI.COL_DIM)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_left = -120
	ver.offset_top = -36
	ver.offset_right = -20
	ver.offset_bottom = -12
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(ver)

	# "Start over?" confirmation.
	_confirm = UI.overlay(root)
	var panel := UI.panel()
	_confirm.get_child(0).add_child(panel)
	var pc := VBoxContainer.new()
	pc.add_theme_constant_override("separation", 16)
	panel.add_child(pc)
	pc.add_child(UI.heading("Start a new game?", 38))
	var warn := UI.label("Your witch's level, spells and checkpoint will be erased.", 18, UI.COL_DIM)
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(warn)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	pc.add_child(row)
	var yes := UI.button("Start over", 220)
	yes.pressed.connect(_new_game)
	row.add_child(yes)
	var no := UI.button("Keep my save", 220)
	no.pressed.connect(func(): _confirm.visible = false)
	row.add_child(no)

	_settings = SettingsMenu.new()
	root.add_child(_settings)


func _save_summary() -> String:
	return "Witch level %d  ·  %d gold  ·  %d of %d regions freed" % [GameState.level, GameState.gold,
			GameState.cleared_regions.size(), Regions.ORDER.size()]


func _continue() -> void:
	Sfx.play("portal", 0.0)
	Fade.go(LEVEL_SCENE)


func _new_game_pressed() -> void:
	if GameState.has_save:
		UI.reveal(_confirm)
	else:
		_new_game()


func _new_game() -> void:
	GameState.new_game()
	_continue()
