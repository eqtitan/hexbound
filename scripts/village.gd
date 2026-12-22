extends Node3D
## Hexhaven: the witches' village and hub. Walk around, shop at Mirelle's stall,
## practise on training dummies, and step up to a portal to travel to a region.
## Provides the same signals and helpers as main.gd so the HUD works here too.

signal wave_started(wave: int)
signal wave_cleared(wave: int)
signal score_changed(score: int)
signal enemies_left_changed(count: int)
signal objective_changed(text: String)
signal boss_appeared(boss: Node)
signal victory(score: int, time: float)

const MainScript := preload("res://scripts/main.gd")
const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")
const DummyScript := preload("res://scripts/dummy.gd")
const ShopMenu := preload("res://scripts/shop_menu.gd")
const DialogBox := preload("res://scripts/dialog_box.gd")
const NPC_SPOTS := {"morwen": Vector3(-4.5, 0, -6.5), "pip": Vector3(5.5, 0, 5.5)}
const LEVEL_SCENE := "res://main.tscn"

const PLAZA_RADIUS := 17.0
const SHOP_POS := Vector3(-9.5, 0, -1)
const PORTAL_Z := -12.0
const PORTAL_X := [-7.0, 0.0, 7.0]

var player: CharacterBody3D
var hud: CanvasLayer
var score := 0
var wave := 0
var enemies_left := 0
var _env: Environment
var _sun: DirectionalLight3D
var _look: Dictionary
## Interaction spots: {pos, radius, kind ("shop" / "portal"), region}
var _spots: Array = []
var _current := {}
var _prompt: Button
var _shop: Control
var _travel: Control
var _travel_title: Label
var _travel_text: Label
var _travel_go: Button
var _travel_region := ""
var _t := 0.0
var _portal_fx: Array = []
var _dialog: Control
var _markers := {}   # npc -> Label3D
var _people := {}    # npc -> VillagerRig
var _close_up: Camera3D
var _key: SpotLight3D
var _rim: OmniLight3D
var _travel_pic: TextureRect


func _enter_tree() -> void:
	MainScript.setup_input()


func _ready() -> void:
	get_tree().paused = false
	_build_environment()
	_build_village()
	_build_npcs()
	Music.play("village")
	Sfx.ambience("village")
	GameState.refill_potions()
	player = PlayerScript.new()
	player.name = "Player"
	player.surface = "stone"
	add_child(player)
	player.global_position = Vector3(0, 0.1, 9)
	hud = HudScript.new()
	hud.name = "HUD"
	hud.player = player
	hud.main = self
	add_child(hud)
	_build_close_up()
	for id in _people:
		_people[id].process_mode = Node.PROCESS_MODE_ALWAYS # they keep moving while the game waits
		_people[id].look_target = player
	_build_ui()
	GameState.apply_graphics(get_viewport(), _env, _sun)
	GameState.settings_changed.connect(func(): GameState.apply_graphics(get_viewport(), _env, _sun))
	_set_objective.call_deferred(_objective_text())
	GameState.quest_changed.connect(_on_quest_changed)
	_refresh_markers()
	GameState.save_game()


func status_text() -> String:
	return "Hexhaven"


func boss_name() -> String:
	return ""


func _set_objective(text: String) -> void:
	objective_changed.emit(text)


func _objective_text() -> String:
	if GameState.npc_marker("morwen") != "":
		return "Talk to Elder Morwen"
	for npc in ["pip", "mirelle"]:
		if GameState.npc_marker(npc) == "?":
			return "Talk to " + Quests.NPCS[npc]["name"]
	for id in Regions.ORDER:
		if GameState.is_unlocked(id) and not id in GameState.cleared_regions:
			return "Step into the %s portal" % Regions.get_region(id)["name"]
	return "Every region is free. Hunt for better gear!"


# --- Interaction ---------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	for fx in _portal_fx:
		fx.rotate_z(delta * 0.8)
	if player == null or _close_up.current:
		return
	var best := {}
	for spot in _spots:
		var d := Vector2(player.global_position.x - spot["pos"].x, player.global_position.z - spot["pos"].z).length()
		if d <= spot["radius"]:
			best = spot
			break
	if best != _current:
		_current = best
		_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _current.is_empty() and not get_tree().paused:
		interact()


func _update_prompt() -> void:
	if _current.is_empty():
		_prompt.visible = false
		return
	_prompt.visible = true
	if _current["kind"] == "shop":
		_prompt.text = "Talk: Mirelle" if GameState.npc_marker("mirelle") != "" else "Shop"
	elif _current["kind"] == "npc":
		_prompt.text = "Talk: " + Quests.NPCS[_current["npc"]]["name"]
	else:
		var r: Dictionary = Regions.get_region(_current["region"])
		_prompt.text = ("Travel: " + r["name"]) if GameState.is_unlocked(_current["region"]) else "Locked"


## Use whatever the witch is standing at (also the on-screen button).
func interact() -> void:
	if _current.is_empty():
		return
	if _current["kind"] == "shop":
		_focus("mirelle")
		_open_overlay(_shop)
		if GameState.npc_marker("mirelle") != "":
			_dialog.open("mirelle", "Browse wares", _open_shop)
		else:
			_shop.open()
	elif _current["kind"] == "npc":
		_focus(_current["npc"])
		_open_overlay(_dialog)
		_dialog.open(_current["npc"])
	else:
		_show_travel(_current["region"])


# --- Close-ups -----------------------------------------------------------------

func _build_close_up() -> void:
	_close_up = Camera3D.new()
	_close_up.fov = 30
	_close_up.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_close_up)
	_key = SpotLight3D.new()
	_key.light_color = Color("ffe2c4")
	_key.light_energy = 1.1
	_key.spot_range = 4.0
	_key.spot_angle = 32.0
	_key.visible = false
	add_child(_key)
	_rim = OmniLight3D.new()
	_rim.light_energy = 1.6
	_rim.omni_range = 2.6
	_rim.visible = false
	add_child(_rim)


## Cuts to a villager's face for a conversation.
func _focus(npc: String) -> void:
	var who: VillagerRig = _people[npc]
	var face := who.to_global(Vector3(0, who.face_height(), 0.0))
	var ahead := who.global_basis.z.normalized()
	var side := ahead.cross(Vector3.UP).normalized()
	var reach := 1.75 * who.body.scale.y
	_close_up.position = face + ahead * reach + side * 0.42 + Vector3(0, 0.02, 0)
	# Look past the villager so that they stand on the left, clear of the words.
	_close_up.look_at(face - side * 0.0 + Vector3(0, -0.10, 0))
	_close_up.h_offset = 0.30 * who.body.scale.y
	_close_up.current = true
	_key.position = face + ahead * 1.5 - side * 0.9 + Vector3(0, 0.75, 0)
	_key.look_at(face)
	_key.visible = true
	_rim.position = face - ahead * 0.7 + side * 0.6 + Vector3(0, 0.45, 0)
	_rim.light_color = VillagerRig.LOOKS[npc]["trim"]
	_rim.visible = true
	who.look_target = _close_up
	player.visible = false
	get_tree().set_group("jars", "visible", false) # they would stand in front of the lens
	_prompt.visible = false
	hud.set_shown(false)
	for m in _markers.values():
		m.visible = false
	Music.duck(0.6, -4.0)


func _end_focus() -> void:
	if not _close_up.current:
		return
	player.cam.camera.make_current()
	_key.visible = false
	_rim.visible = false
	for id in _people:
		_people[id].look_target = player
		_people[id].hush()
	player.visible = true
	get_tree().set_group("jars", "visible", true)
	hud.set_shown(true)
	for m in _markers.values():
		m.visible = true
	_current = {} # look again at where she stands, so the button comes back


func _on_spoke(npc: String, seconds: float, mode: String) -> void:
	_people[npc].say(seconds)
	if mode == "turn_in":
		_people[npc].gesture("yes")


func _open_shop() -> void:
	_open_overlay(_shop)
	_shop.open()


func _on_quest_changed() -> void:
	_refresh_markers()
	_set_objective(_objective_text())
	_update_prompt()


func _refresh_markers() -> void:
	for npc in _markers:
		var m: Label3D = _markers[npc]
		var mk := GameState.npc_marker(npc)
		m.text = mk
		m.modulate = UI.COL_ORANGE if mk == "!" else UI.COL_CYAN


func _open_overlay(_c: Control) -> void:
	get_tree().paused = true
	player.touch_move = Vector2.ZERO


func _show_travel(id: String) -> void:
	_travel_region = id
	var r: Dictionary = Regions.get_region(id)
	_travel_title.text = r["name"]
	_travel_title.add_theme_color_override("font_color", r["palette"]["barrier"].lightened(0.35))
	_travel_pic.texture = load("res://ui/region_%s.jpg" % id)
	_travel_pic.modulate = Color.WHITE if GameState.is_unlocked(id) else Color(0.35, 0.28, 0.5)
	var lines: Array = [r["blurb"], ""]
	var tier := int(r["tier"])
	lines.append("Danger: " + ["", "low", "medium", "high"][tier] + "   ·   Gear drops at item level %d+" % Regions.min_ilvl(id))
	lines.append("Boss: " + r["boss"]["name"])
	if id in GameState.cleared_regions:
		lines.append("Cleared  ·  best time %s" % _fmt_time(GameState.best_time_for(id)))
	var cp := int(GameState.checkpoints.get(id, 0)) if id != GameState.region else GameState.checkpoint
	if cp > 0:
		lines.append("You will return to your checkpoint (area %d)." % (cp + 1))
	var unlocked := GameState.is_unlocked(id)
	if not unlocked:
		var prev: String = Regions.ORDER[Regions.ORDER.find(id) - 1]
		lines.append("")
		lines.append("Locked: defeat the boss of %s first." % Regions.get_region(prev)["name"])
	_travel_text.text = "\n".join(lines)
	_travel_go.disabled = not unlocked
	UI.reveal(_travel)
	_open_overlay(_travel)


func travel(id: String) -> void:
	if not GameState.is_unlocked(id):
		return
	GameState.set_region(id)
	GameState.save_game()
	get_tree().paused = false
	Sfx.play("portal", 0.0)
	Fade.go(LEVEL_SCENE)


func _close_overlays() -> void:
	_travel.visible = false
	Sfx.play("close", 0.0)
	get_tree().paused = false


func _fmt_time(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _travel and _travel.visible:
		_close_overlays()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and _dialog and _dialog.visible:
		_dialog.close()


# --- UI ------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	_prompt = UI.button("", 360, 70, 24)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -180
	_prompt.offset_right = 180
	_prompt.offset_top = -250
	_prompt.offset_bottom = -180
	_prompt.visible = false
	_prompt.pressed.connect(interact)
	root.add_child(_prompt)

	_shop = ShopMenu.new()
	root.add_child(_shop)
	_shop.closed.connect(func():
		_end_focus()
		get_tree().paused = false)

	_dialog = DialogBox.new()
	root.add_child(_dialog)
	_dialog.spoke.connect(_on_spoke)
	_dialog.closed.connect(func():
		_end_focus()
		get_tree().paused = false)

	_travel = UI.overlay(root)
	var panel := UI.panel()
	_travel.get_child(0).add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.custom_minimum_size.x = 640
	panel.add_child(col)
	_travel_pic = UI.picture(null, Vector2(640, 220))
	_travel_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_travel_pic.clip_contents = true
	col.add_child(_travel_pic)
	_travel_title = UI.title("", 42)
	col.add_child(_travel_title)
	col.add_child(UI.divider())
	_travel_text = UI.label("", 18)
	_travel_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_travel_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_travel_text.custom_minimum_size.x = 640
	col.add_child(_travel_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	_travel_go = UI.button("Travel", 240, 64, 24, "chain")
	_travel_go.pressed.connect(func(): travel(_travel_region))
	row.add_child(_travel_go)
	var cancel := UI.button("Not yet", 240)
	cancel.pressed.connect(_close_overlays)
	row.add_child(cancel)


# --- World ---------------------------------------------------------------------

func _build_environment() -> void:
	_look = World.LOOKS["moonfall"].duplicate()
	_look["wet"] = 0.7
	var made := World.atmosphere(self, Regions.get_region("moonfall")["palette"], _look)
	_env = made[0]
	_sun = made[1]
	_env.ambient_light_energy = 1.0


func _outside(x: float, z: float) -> float:
	return Vector2(x, z).length() - PLAZA_RADIUS - 1.0


## Gentle rise where the cottages stand, then hills.
func _height(x: float, z: float) -> float:
	return World.hill(_outside(x, z) - 6.5, x, z)


func _build_village() -> void:
	var ground := StaticBody3D.new()
	var gcol := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(80, 1, 80)
	gcol.shape = gbox
	gcol.position.y = -0.5
	ground.add_child(gcol)
	add_child(ground)
	World.terrain(self, _height, World.ground_mat(_look, Vector3(0, 0, PLAZA_RADIUS - 1.0)), -52, 52, -60, 48)

	# Invisible ring wall.
	var n := 24
	for i in n:
		var a1 := TAU * i / n
		var a2 := TAU * (i + 1) / n
		_wall(Vector2(cos(a1), sin(a1)) * PLAZA_RADIUS, Vector2(cos(a2), sin(a2)) * PLAZA_RADIUS)

	_fountain()
	_shop_stall()
	for i in 3:
		_portal(Regions.ORDER[i], Vector3(PORTAL_X[i], 0, PORTAL_Z + absf(PORTAL_X[i]) * 0.25))
	for p in [Vector3(9, 0, 3), Vector3(11, 0, -0.5), Vector3(8.5, 0, -3.5)]:
		var d: StaticBody3D = DummyScript.new()
		add_child(d)
		d.position = p
	var sign := Label3D.new()
	sign.text = "Training yard"
	sign.font = UI.display_font()
	sign.font_size = 92
	sign.outline_size = 14
	sign.pixel_size = 0.008
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color("ff9f1c")
	sign.position = Vector3(10, 3.2, 0)
	add_child(sign)

	# Cottages around the plaza, with forest behind them.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var angles := [0.35, 0.95, 2.2, 2.75, 3.45, 3.95]
	for a in angles:
		_cottage(Vector3(cos(a) * 21.0, 0, sin(a) * 21.0), rng)
	var outside := func(x, z): return _outside(x, z) - 6.5
	World.dress_slopes(self, outside, _height, Rect2(-46, -50, 92, 92), "pine", _look, rng, 0.75)
	var tufts := []
	var stones := []
	for i in 700:
		var a := rng.randf() * TAU
		var r := rng.randf_range(PLAZA_RADIUS - 1.6, PLAZA_RADIUS + 8.0)
		tufts.append(World.place(Vector3(cos(a) * r, -0.03, sin(a) * r), rng.randf() * TAU, rng.randf_range(0.6, 1.2)))
		if i % 14 == 0:
			stones.append(World.place(Vector3(cos(a) * r, -0.06, sin(a) * r), rng.randf() * TAU, rng.randf_range(0.3, 0.7)))
	World.grass(self, tufts, _look)
	World.rocks(self, stones, _look, rng)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		_lantern(Vector3(cos(a), 0, sin(a)) * (PLAZA_RADIUS - 2.5), i % 2 == 0)
	World.motes(self, Vector3(0, 2, 0), Vector3(15, 2, 15), Color("ffb860"), 50)
	World.mist(self, Vector3(0, 0.6, -4), Vector3(18, 0.3, 14), _env.fog_light_color.lightened(0.25), 9)


func _fountain() -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 2.4
	cs.height = 1.0
	col.shape = cs
	col.position.y = 0.5
	body.add_child(col)
	add_child(body)
	var basin := MeshInstance3D.new()
	basin.mesh = World.column([[-0.1, 2.75], [0.12, 2.75], [0.16, 2.5], [0.62, 2.35], [0.7, 2.6], [0.88, 2.6], [0.9, 2.2], [0.72, 2.15]], 9, false, 24)
	basin.material_override = World.prop_mat("wall", _look, true, 0.45)
	body.add_child(basin)
	var water := MeshInstance3D.new()
	water.mesh = Models.cyl(2.15, 2.15, 0.02, 28)
	water.position.y = 0.76
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("0a3040")
	wm.roughness = 0.05
	wm.metallic = 0.3
	wm.normal_enabled = true
	wm.normal_texture = Kit.tex("snow_n.jpg")
	wm.normal_scale = 0.3
	wm.emission_enabled = true
	wm.emission = Color("3de1ff")
	wm.emission_energy_multiplier = 0.35
	water.material_override = wm
	body.add_child(water)
	var ring := FX.circle_mesh(2.0, Color("3de1ff"), 1.3)
	ring.position.y = 0.79
	body.add_child(ring)
	# The gem grows out of a stone mound that stands in the water.
	var mound := MeshInstance3D.new()
	mound.mesh = World.column([[0.3, 1.25], [0.78, 1.15], [0.95, 1.0], [1.0, 0.82], [1.3, 0.72], [1.42, 0.55]], 17, false, 11)
	mound.material_override = World.prop_mat("wall", _look, true, 0.45)
	body.add_child(mound)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rocks := []
	var shards := [World.place(Vector3(0, 1.3, 0), 0.0, 1.45)]
	for i in 7:
		var a := TAU * i / 7.0
		var out := Vector3(cos(a), 0, sin(a))
		rocks.append(World.place(out * 1.02 + Vector3(0, 0.72, 0), a * 2.0, rng.randf_range(0.4, 0.62)))
		if i % 2 == 0:
			shards.append(World.place(out * 0.66 + Vector3(0, 1.15, 0), a, rng.randf_range(0.42, 0.6), Vector2(out.z, -out.x) * 0.45))
	World.rocks(body, rocks, _look, rng)
	World.crystals(body, shards, Color("ff3df2"))
	body.add_child(FX.aura(Vector3(0, 1.4, 0), Color("ff3df2"), 22, 0.9, 0.12, 1.2))
	World.lamp(body, Vector3(0, 2.4, 0), Color("ff6df2"), 3.0, 9.0)


func _shop_stall() -> void:
	var stall := StaticBody3D.new()
	stall.position = SHOP_POS
	stall.rotation.y = PI / 2.0
	add_child(stall)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.0, 1.2, 1.2)
	col.shape = bs
	col.position = Vector3(0, 0.6, 0)
	stall.add_child(col)
	var counter := MeshInstance3D.new()
	counter.mesh = Models.box(Vector3(4.0, 1.1, 1.1))
	counter.position.y = 0.55
	counter.material_override = _wood()
	stall.add_child(counter)
	for x in [-1.9, 1.9]:
		var post := MeshInstance3D.new()
		post.mesh = Models.cyl(0.08, 0.1, 3.0, 6)
		post.position = Vector3(x, 1.5, -0.6)
		post.material_override = _wood()
		stall.add_child(post)
	var canopy := MeshInstance3D.new()
	canopy.mesh = Models.box(Vector3(4.6, 0.12, 2.2))
	canopy.position = Vector3(0, 3.0, -0.1)
	canopy.rotation.x = 0.2
	canopy.material_override = Kit.pbr("cloth", Color("ff9f1c"), 3.0)
	stall.add_child(canopy)
	for i in 5:
		var jar := MeshInstance3D.new()
		jar.mesh = Models.sphere(0.16, -1, 14)
		jar.position = Vector3(-1.5 + i * 0.75, 1.27, 0.1)
		jar.material_override = Kit.crystal(Loot.RARITY_COLORS[i % 4], 1.8)
		stall.add_child(jar)
		jar.add_to_group("jars")
	World.lamp(stall, Vector3(0, 2.4, 0.4), Color("ffb860"), 2.5, 6.0)
	var merchant := VillagerRig.create("mirelle")
	merchant.position = Vector3(0, 0, -1.0)
	stall.add_child(merchant)
	_people["mirelle"] = merchant
	var name_tag := Label3D.new()
	name_tag.text = "Mirelle's Curios"
	name_tag.font = UI.display_font()
	name_tag.font_size = 92
	name_tag.outline_size = 14
	name_tag.pixel_size = 0.008
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.modulate = Color("ff9f1c")
	name_tag.position = Vector3(0, 3.7, 0)
	stall.add_child(name_tag)
	_markers["mirelle"] = _marker(stall, Vector3(0, 4.5, -1.0))
	_spots.append({"pos": SHOP_POS + Vector3(2.0, 0, 0), "radius": 3.0, "kind": "shop", "region": ""})


func _portal(id: String, pos: Vector3) -> void:
	var r: Dictionary = Regions.get_region(id)
	var unlocked := GameState.is_unlocked(id)
	var c: Color = r["palette"]["barrier"] if unlocked else Color("6b5a8a")
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	for side in [-1.0, 1.0]:
		var stone := StaticBody3D.new()
		stone.position = Vector3(side * 1.75, 0, 0)
		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.45
		cs.height = 4.0
		col.shape = cs
		col.position.y = 2.0
		stone.add_child(col)
		stone.add_child(World.pillar(4.0, 30 + int(side), _look, c, false, 0.38))
		root.add_child(stone)
	var lintel := World.block(Vector3(4.9, 0.6, 1.0), _look)
	lintel.position.y = 4.28
	root.add_child(lintel)
	var veil := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.0, 4.0)
	veil.mesh = quad
	veil.position.y = 2.0
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vm := Kit.shader("barrier")
	vm.set_shader_parameter("noise_tex", Kit.tex("noise.png"))
	vm.set_shader_parameter("rune_tex", Kit.tex("runes.png"))
	vm.set_shader_parameter("color", c if unlocked else Color(c, 0.3).darkened(0.6))
	veil.material_override = vm
	root.add_child(veil)
	var step := FX.circle_mesh(1.7, c, 1.6 if unlocked else 0.25)
	step.position = Vector3(0, 0.05, 1.8)
	root.add_child(step)
	if unlocked:
		var swirl := FX.circle_mesh(1.35, c, 2.0)
		swirl.rotation.x = PI / 2.0
		swirl.position = Vector3(0, 2.1, 0.06)
		root.add_child(swirl)
		_portal_fx.append(swirl)
		World.lamp(root, Vector3(0, 2.0, 1.2), c, 2.8, 7.0)
		root.add_child(FX.aura(Vector3(0, 1.8, 0.2), c, 24, 1.2, 0.1, 0.8))
	var tag := Label3D.new()
	tag.text = r["name"] + ("" if unlocked else "\n(locked)")
	if id in GameState.cleared_regions:
		tag.text += "\ncleared"
	tag.font = UI.display_font()
	tag.font_size = 84
	tag.outline_size = 12
	tag.pixel_size = 0.008
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = c
	tag.position.y = 5.2
	root.add_child(tag)
	_spots.append({"pos": pos + Vector3(0, 0, 1.8), "radius": 2.2, "kind": "portal", "region": id})


func _wood() -> StandardMaterial3D:
	return Kit.pbr("log", Color(0.9, 0.72, 0.85), 0.5, false, 1.0, 0.0, true)


## A crooked stone cottage: timber frame, steep shingled roof and a lit window.
func _cottage(pos: Vector3, rng: RandomNumberGenerator) -> void:
	var house := StaticBody3D.new()
	house.position = pos
	house.look_at_from_position(pos, Vector3.ZERO, Vector3.UP)
	add_child(house)
	var w := rng.randf_range(3.8, 4.8)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, 3, w)
	col.shape = bs
	col.position.y = 1.5
	house.add_child(col)
	var walls := World.block(Vector3(w, 2.9, w), _look)
	walls.position.y = 1.4
	house.add_child(walls)
	var wood := _wood()
	# Gable front and back under the roof.
	for z in [-0.5, 0.5]:
		var gable := MeshInstance3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(w, 3.0, 0.2)
		gable.mesh = pr
		gable.position = Vector3(0, 4.35, z * (w - 0.2))
		gable.material_override = wood
		house.add_child(gable)
	var slope := Vector2(w * 0.5, 3.0)
	var roof_mat := Kit.pbr("bark", Color(0.75, 0.6, 1.0), 0.6, false, 1.0, 0.0, true)
	for side in [-1.0, 1.0]:
		var slab := MeshInstance3D.new()
		slab.mesh = Models.box(Vector3(slope.length() + 0.7, 0.16, w + 0.9))
		slab.rotation.z = -side * atan2(slope.y, slope.x)
		slab.position = Vector3(side * (w * 0.25 + 0.12), 4.38, 0)
		slab.material_override = roof_mat
		house.add_child(slab)
		for z in [-0.5, 0.5]:
			var beam := MeshInstance3D.new()
			beam.mesh = Models.box(Vector3(0.24, 3.0, 0.24))
			beam.position = Vector3(side * w * 0.5, 1.45, z * w)
			beam.material_override = wood
			house.add_child(beam)
	var plank := MeshInstance3D.new()
	plank.mesh = Models.box(Vector3(w + 0.3, 0.24, 0.2))
	plank.position = Vector3(0, 2.85, -w / 2.0 - 0.05)
	plank.material_override = wood
	house.add_child(plank)
	var flue := World.block(Vector3(0.7, 2.6, 0.7), _look)
	flue.position = Vector3(w * 0.28, 5.1, w * 0.2)
	house.add_child(flue)
	var smoke := FX.emitter(Color(0.6, 0.5, 0.8, 0.16), {"count": 7, "life": 5.0, "loop": true, "size": 1.8, "speed": 0.9, "spread": 10.0, "tex": "p_smoke"})
	smoke.position = Vector3(w * 0.28, 6.5, w * 0.2)
	smoke.emitting = true
	house.add_child(smoke)
	var warm := Color("ffa63d")
	for q in [[Vector3(-w * 0.2, 1.65, -w / 2.0 - 0.03), Vector2(0.9, 0.9)], [Vector3(0, 4.1, -w / 2.0 - 0.02), Vector2(0.6, 0.7)]]:
		var win := MeshInstance3D.new()
		win.mesh = Models.box(Vector3(q[1].x, q[1].y, 0.06))
		win.position = q[0]
		win.material_override = Kit.glow(warm, 1.8)
		house.add_child(win)
		for bar in [Vector3(q[1].x + 0.16, 0.1, 0.12), Vector3(0.08, q[1].y, 0.12)]:
			var b := MeshInstance3D.new()
			b.mesh = Models.box(bar)
			b.position = q[0]
			b.material_override = wood
			house.add_child(b)
	var door := MeshInstance3D.new()
	door.mesh = Models.box(Vector3(1.0, 1.9, 0.12))
	door.position = Vector3(w * 0.25, 0.95, -w / 2.0 - 0.03)
	door.material_override = Kit.pbr("log", Color(0.6, 0.4, 0.7), 1.0)
	house.add_child(door)
	World.lamp(house, Vector3(-w * 0.2, 1.7, -w / 2.0 - 0.9), warm, 2.0, 6.0)


## Iron lantern post. Only every other one casts light, to stay light on the phone.
func _lantern(pos: Vector3, lit: bool) -> void:
	var iron := Kit.pbr("metal", Color(0.45, 0.4, 0.5), 1.0, false, 0.75, 1.0)
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var post := MeshInstance3D.new()
	post.mesh = World.column([[-0.1, 0.2], [0.14, 0.2], [0.2, 0.08], [2.3, 0.055], [2.35, 0.16], [2.4, 0.16]], 5, false, 8)
	post.material_override = iron
	root.add_child(post)
	var lamp := MeshInstance3D.new()
	lamp.mesh = Models.cyl(0.15, 0.1, 0.34, 6)
	lamp.position.y = 2.58
	lamp.material_override = Kit.glow(Color("ffa63d"), 2.6)
	root.add_child(lamp)
	var cap := MeshInstance3D.new()
	cap.mesh = Models.cyl(0.0, 0.24, 0.26, 6)
	cap.position.y = 2.88
	cap.material_override = iron
	root.add_child(cap)
	if lit:
		World.lamp(root, Vector3(0, 2.6, 0), Color("ffa63d"), 2.2, 7.0)


func _wall(a: Vector2, b: Vector2) -> void:
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(a.distance_to(b) + 1.0, 8, 1)
	col.shape = box
	wall.add_child(col)
	var mid := (a + b) * 0.5
	wall.position = Vector3(mid.x, 4, mid.y)
	wall.rotation.y = -atan2(b.y - a.y, b.x - a.x)
	wall.add_to_group("camera_ignores")
	add_child(wall)


# --- NPCs ----------------------------------------------------------------------

func _build_npcs() -> void:
	for npc in NPC_SPOTS:
		var pos: Vector3 = NPC_SPOTS[npc]
		var body := StaticBody3D.new()
		body.position = pos
		add_child(body)
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.45
		cap.height = 1.8
		col.shape = cap
		col.position.y = 0.9
		body.add_child(col)
		var model := VillagerRig.create(npc)
		_people[npc] = model
		# Face the plaza centre.
		model.rotation.y = atan2(-pos.x, -pos.z)
		body.add_child(model)
		var tag := Label3D.new()
		tag.text = Quests.NPCS[npc]["name"]
		tag.font = UI.display_font()
		tag.font_size = 72
		tag.outline_size = 12
		tag.pixel_size = 0.008
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.modulate = Quests.NPCS[npc]["pal"]["trim"]
		tag.position.y = 2.1 if npc == "pip" else 2.6
		body.add_child(tag)
		_markers[npc] = _marker(body, Vector3(0, tag.position.y + 0.8, 0))
		_spots.append({"pos": pos, "radius": 2.4, "kind": "npc", "npc": npc, "region": ""})


func _marker(parent: Node3D, pos: Vector3) -> Label3D:
	var m := Label3D.new()
	m.font_size = 160
	m.outline_size = 24
	m.pixel_size = 0.008
	m.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.position = pos
	parent.add_child(m)
	return m
