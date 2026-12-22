extends Node3D
## A region level (Moonfall Hollow, Ember Marsh, Frostspire: see regions.gd).
## A valley running north (-Z) through three areas:
##   1. First area: two waves.
##   2. Second area: two tougher waves.
##   3. Boss arena.
## Rune barriers block the way on until an area is cleared. Clearing an area
## sets a checkpoint, so "Try again" starts from there.
## Everything is created in code so the project stays easy to read and diff.

signal wave_started(wave: int)
signal wave_cleared(wave: int)
signal score_changed(score: int)
signal enemies_left_changed(count: int)
signal objective_changed(text: String)
signal boss_appeared(boss: Node)
signal victory(score: int, time: float)

const PetalScript := preload("res://scripts/petal.gd")
const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const BruteScript := preload("res://scripts/brute.gd")
const CasterScript := preload("res://scripts/caster.gd")
const WarlockScript := preload("res://scripts/warlock.gd")
const HudScript := preload("res://scripts/hud.gd")

const WAVE_BREAK := 2.5
const SPAWN_GAP := 0.5
const WAVE_BONUS := 50

# Region palette (filled from regions.gd in _enter_tree).
var COL_GRASS: Color
var COL_GRASS_DARK: Color
var COL_TREE: Color
var COL_TRUNK: Color
var COL_ROCK: Color
var COL_STONE: Color
var COL_SKY_TOP: Color
var COL_SKY_HORIZON: Color
var COL_MOON: Color
var COL_BARRIER: Color
var COL_ACCENT: Color
var region_id := "moonfall"
var region: Dictionary

## The three areas, filled from the region data.
var ZONES: Array = []
const CHECKPOINT_POS := Regions.CHECKPOINTS

## Outline of the walkable valley, west side (x < 0), from south to north.
## The east side mirrors it.
var OUTLINE: Array = []

var player: CharacterBody3D
var boss: Node3D
var wave := 0
var score := 0
var enemies_left := 0
var zone_index := -1
var elapsed := 0.0
var finished := false
## Tests can turn encounters off to get a quiet sandbox.
var encounters_enabled := true

var _zone_waves: Array = []
var _spawn_queue: Array = []
var _spawn_timer := 0.0
var _break_timer := -1.0
var _zone_active := false
var _barriers: Array = []
var _cleared: Array[bool] = [false, false, false]
var _env: Environment
var _sun: DirectionalLight3D
var _look: Dictionary


func _enter_tree() -> void:
	setup_input()
	_load_region()


func _load_region() -> void:
	region_id = GameState.region
	region = Regions.get_region(region_id)
	var p: Dictionary = region["palette"]
	COL_GRASS = p["grass"]
	COL_GRASS_DARK = p["grass_dark"]
	COL_TREE = p["tree"]
	COL_TRUNK = p["trunk"]
	COL_ROCK = p["rock"]
	COL_STONE = p["stone"]
	COL_SKY_TOP = p["sky_top"]
	COL_SKY_HORIZON = p["sky_horizon"]
	COL_MOON = p["moon"]
	COL_BARRIER = p["barrier"]
	COL_ACCENT = p["accent"]
	OUTLINE = region["outline"]
	ZONES = []
	for i in 3:
		var z: Dictionary = region["zones"][i].duplicate()
		z["center"] = Regions.ZONE_CENTERS[i]
		z["radius"] = Regions.ZONE_RADII[i]
		if i == 2:
			z["boss"] = true
		ZONES.append(z)


func _ready() -> void:
	randomize()
	_build_environment()
	_build_level()
	_spawn_petals()
	Music.play(GameState.region)
	Sfx.ambience(GameState.region)
	Sfx.prepare(["cast", "burst", "hit", "nova", "chain", "arc", "dodge", "hurt", "imp_attack", "imp_die", "brute_wake", "brute_die", "slam", "orb", "wisp_die", "spawn", "coin", "loot", "wave", "step_grass", "step_snow"])

	player = PlayerScript.new()
	player.name = "Player"
	player.surface = "snow" if GameState.region == "frost" else "grass"
	add_child(player)
	FX.prewarm(self, CHECKPOINT_POS[GameState.checkpoint] + Vector3(0, -3, -6))
	player.global_position = CHECKPOINT_POS[GameState.checkpoint]
	for i in GameState.checkpoint:
		_cleared[i] = true
		_open_barrier(i, true)

	var hud: CanvasLayer = HudScript.new()
	hud.name = "HUD"
	hud.player = player
	hud.main = self
	add_child(hud)
	_set_objective.call_deferred(("%s: head north" % region["name"]) if GameState.checkpoint == 0 else "Press on north")


# --- Encounters --------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if finished or not player.is_alive():
		return
	elapsed += delta
	if not encounters_enabled:
		return
	if not _zone_active:
		_check_zone_entry()
		return
	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = SPAWN_GAP
			_spawn_enemy(_spawn_queue.pop_front())
	elif _break_timer > 0.0:
		_break_timer -= delta
		if _break_timer <= 0.0:
			_start_wave(wave + 1)


func _check_zone_entry() -> void:
	for i in ZONES.size():
		if _cleared[i]:
			continue
		var z: Dictionary = ZONES[i]
		var c: Vector3 = z["center"]
		var flat := Vector2(player.global_position.x - c.x, player.global_position.z - c.z)
		if flat.length() < float(z["radius"]) - 1.0:
			_enter_zone(i)
		return # only the first uncleared zone can start


func _enter_zone(i: int) -> void:
	zone_index = i
	_zone_active = true
	var z: Dictionary = ZONES[i]
	if z.get("boss", false):
		_set_objective("Defeat %s" % boss_name())
		boss.wake()
		boss_appeared.emit(boss)
		return
	_zone_waves = z["waves"]
	wave = 0
	_start_wave(1)


func _start_wave(n: int) -> void:
	wave = n
	_spawn_queue.clear()
	for entry in _zone_waves[n - 1]:
		for k in int(entry[1]):
			_spawn_queue.append(entry[0])
	_spawn_queue.shuffle()
	enemies_left = _spawn_queue.size()
	_spawn_timer = 0.3
	Sfx.play("wave", 0.0)
	_set_objective("%s: wave %d of %d" % [ZONES[zone_index]["name"], wave, _zone_waves.size()])
	wave_started.emit(wave)
	enemies_left_changed.emit(enemies_left)


## A region-styled enemy of a kind: "imp", "brute" or "wisp".
func make_enemy(kind: String) -> CharacterBody3D:
	var e: CharacterBody3D
	match kind:
		"brute":
			e = BruteScript.new()
		"wisp":
			e = CasterScript.new()
		_:
			e = EnemyScript.new()
	e.pal = region["enemy_pal"].get(kind, {})
	e.apply_region(Regions.power(region_id), Regions.reward(region_id))
	if region_id == "frost" and kind != "imp":
		e.chill_on_hit = 1.5
	return e


func _spawn_enemy(kind: String) -> void:
	var e := make_enemy(kind)
	var z: Dictionary = ZONES[zone_index]
	var c: Vector3 = z["center"]
	var r: float = z["radius"]
	var pos := c
	for attempt in 10:
		var a := randf() * TAU
		pos = c + Vector3(cos(a), 0, sin(a)) * randf_range(r * 0.4, r * 0.85)
		if pos.distance_to(player.global_position) > 6.0:
			break
	e.died.connect(_on_enemy_died)
	add_child(e)
	e.global_position = pos + Vector3(0, 0.5, 0)
	# Pop-in effect.
	e.scale = Vector3(0.1, 0.1, 0.1)
	e.create_tween().tween_property(e, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play_at("spawn", pos)
	FX.circle(self, pos + Vector3(0, 0.05, 0), 1.6 if kind == "brute" else 1.0, COL_BARRIER, 0.9)
	FX.burst(self, pos + Vector3(0, 0.3, 0), COL_BARRIER, {"count": 14, "life": 0.7, "speed": 4.0, "size": 0.14, "spread": 25.0, "radius": 0.5})


func _on_enemy_died(enemy: Node) -> void:
	enemies_left -= 1
	score += int(enemy.score_value)
	score_changed.emit(score)
	GameState.kills += 1
	GameState.add_xp(int(enemy.score_value))
	enemies_left_changed.emit(enemies_left)
	if enemies_left <= 0 and _spawn_queue.is_empty():
		score += WAVE_BONUS
		score_changed.emit(score)
		wave_cleared.emit(wave)
		if wave < _zone_waves.size():
			Sfx.play("cleared", 0.0)
			_break_timer = WAVE_BREAK
		else:
			_clear_zone()


func _clear_zone() -> void:
	_cleared[zone_index] = true
	_zone_active = false
	_break_timer = -1.0
	GameState.checkpoint = maxi(GameState.checkpoint, zone_index + 1)
	GameState.save_game()
	_open_barrier(zone_index)
	Sfx.play("barrier", 0.0)
	_set_objective("%s cleared. The way north is open." % ZONES[zone_index]["name"])


## Beta menu: finish the fight that is going on. False when there is none.
func beta_win_area() -> bool:
	if not _zone_active or finished:
		return false
	if ZONES[zone_index].get("boss", false):
		boss.take_damage(boss.max_health * 10.0)
		return true
	_spawn_queue.clear()
	wave = _zone_waves.size()
	var alive := get_tree().get_nodes_in_group("enemies").filter(func(e): return e != boss and e.is_alive())
	enemies_left = alive.size()
	if alive.is_empty():
		_clear_zone()
	for e in alive:
		e.take_damage(e.max_health * 10.0)
	return true


func boss_name() -> String:
	return region["boss"]["name"]


func _on_boss_died(_b: Node) -> void:
	score += int(boss.score_value)
	score_changed.emit(score)
	finished = true
	_cleared[2] = true
	_zone_active = false
	GameState.record_win(elapsed)
	GameState.add_xp(int(boss.score_value))
	GameState.save_game()
	Sfx.play("victory", 0.0)
	Music.duck(4.5, -20.0)
	_set_objective("%s is free!" % region["name"])
	victory.emit(score, elapsed)


func _apply_graphics() -> void:
	GameState.apply_graphics(get_viewport(), _env, _sun)


func _set_objective(text: String) -> void:
	objective_changed.emit(text)


## Short status line for the HUD.
func status_text() -> String:
	if _zone_active and zone_index >= 0 and not ZONES[zone_index].get("boss", false):
		return "Wave %d/%d  ·  %d left  ·  Score %d" % [wave, _zone_waves.size(), enemies_left, score]
	return "Score %d" % score


# --- Input -------------------------------------------------------------------

static func setup_input() -> void:
	_bind_keys("move_forward", [KEY_W, KEY_UP])
	_bind_keys("move_back", [KEY_S, KEY_DOWN])
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("jump", [KEY_SPACE])
	_bind_keys("dodge", [KEY_SHIFT, KEY_Q])
	_bind_keys("cast", [KEY_F, KEY_E])
	_bind_keys("nova", [KEY_R])
	_bind_keys("chain", [KEY_T, KEY_C])
	_bind_keys("pause", [KEY_ESCAPE, KEY_P])
	_bind_keys("interact", [KEY_G, KEY_ENTER])
	_bind_keys("potion", [KEY_H, KEY_1])
	_bind_keys("lock", [KEY_TAB, KEY_X])
	_bind_keys("view", [KEY_V])
	_bind_keys("admin", [KEY_F1])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	if not InputMap.action_has_event("cast", click):
		InputMap.action_add_event("cast", click)


static func _bind_keys(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)


# --- Level -------------------------------------------------------------------

func _build_environment() -> void:
	_look = World.LOOKS[region_id]
	var made := World.atmosphere(self, region["palette"], _look)
	_env = made[0]
	_sun = made[1]
	_apply_graphics()
	GameState.settings_changed.connect(_apply_graphics)


## Moonpetals: a handful of glowing flowers in each region (they grow back).
const PETAL_SPOTS := [Vector3(-8, 0, -17), Vector3(8, 0, -9), Vector3(0, 0, -33),
	Vector3(8, 0, -58), Vector3(-8, 0, -50), Vector3(-9, 0, -95)]


func _spawn_petals() -> void:
	var flip := -1.0 if GameState.region == "ember" else 1.0
	for spot in PETAL_SPOTS:
		var p: Area3D = PetalScript.new()
		p.position = Vector3(spot.x * flip, 0, spot.z)
		add_child(p)


func _outside(x: float, z: float) -> float:
	return World.outside_valley(OUTLINE, x, z)


func _height(x: float, z: float) -> float:
	return World.hill(_outside(x, z), x, z)


func _build_level() -> void:
	# Flat ground to walk on; the hills around it are only scenery behind the walls.
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var shape := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(80, 1, 160)
	shape.shape = gbox
	shape.position = Vector3(0, -0.5, -55)
	ground.add_child(shape)
	add_child(ground)
	var c1: Vector3 = ZONES[1]["center"]
	var c2: Vector3 = ZONES[2]["center"]
	World.terrain(self, _height, World.ground_mat(_look, Vector3(c1.x, c1.z, 10.0), Vector3(c2.x, c2.z, 13.0)), -46.0, 46.0, -148.0, 36.0)
	for side in [-1.0, 1.0]:
		for i in OUTLINE.size() - 1:
			_add_wall(OUTLINE[i] * Vector2(side, 1), OUTLINE[i + 1] * Vector2(side, 1))
	_add_wall(OUTLINE[0], OUTLINE[0] * Vector2(-1, 1))

	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var style: String = region.get("trees", "pine")
	World.dress_slopes(self, _outside, _height, Rect2(-34, -140, 68, 164), style, _look, rng)
	_dress_path(rng)

	# Area dressing.
	_add_ruins(c1, 9.5)
	_add_boss_floor(c2, 12.0)
	for z in [-9.0, -33.0, -54.0, -75.0, -98.0]:
		World.motes(self, Vector3(0, 1.6, z), Vector3(12, 1.5, 11), _look["motes"], 26)
		World.mist(self, Vector3(0, 0.7, z), Vector3(13, 0.3, 10), _env.fog_light_color.lightened(0.25), 7)

	# Rune barriers between areas.
	_barriers = [_add_barrier(-26.0, 10.0), _add_barrier(-68.0, 10.0), null]

	# The boss waits in the Hollow.
	boss = WarlockScript.new()
	boss.name = "HollowWarlock"
	boss.variant = region["boss"]
	boss.make_minion = make_enemy
	var bp := Regions.power(region_id)
	boss.max_health *= bp
	boss.bolt_damage *= bp
	boss.rune_damage *= bp
	boss.score_value = int(boss.score_value * Regions.reward(region_id))
	boss.arena_center = ZONES[2]["center"]
	boss.arena_radius = 12.0
	add_child(boss)
	boss.global_position = ZONES[2]["center"] + Vector3(0, 0, -6)
	boss.died.connect(_on_boss_died)


func _add_wall(a: Vector2, b: Vector2) -> void:
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(a.distance_to(b) + 1.0, 8, 1)
	col.shape = box
	wall.add_child(col)
	var mid := (a + b) * 0.5
	wall.position = Vector3(mid.x, 4, mid.y)
	wall.rotation.y = -atan2(b.y - a.y, b.x - a.x)
	add_child(wall)


func _add_barrier(z: float, width: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = Vector3(0, 0, z)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 6, 0.6)
	col.shape = box
	col.position.y = 3
	b.add_child(col)
	var m := Kit.shader("barrier")
	m.set_shader_parameter("noise_tex", Kit.tex("noise.png"))
	m.set_shader_parameter("rune_tex", Kit.tex("runes.png"))
	m.set_shader_parameter("color", COL_BARRIER)
	var wall := MeshInstance3D.new()
	wall.name = "Wall"
	var quad := QuadMesh.new()
	quad.size = Vector2(width, 4.6)
	wall.mesh = quad
	wall.position.y = 2.2
	wall.material_override = m
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(wall)
	World.lamp(b, Vector3(0, 1.8, 1.0), COL_BARRIER, 2.0, 8.0).name = "Glow"
	for side in [-1, 1]:
		var post := World.pillar(4.8, 60 + side, _look, COL_BARRIER, false, 0.42)
		post.position = Vector3(width / 2.0 * side, 0, 0)
		b.add_child(post)
		World.crystals(b, [World.place(Vector3(width / 2.0 * side, 4.85, 0), side, 0.75)], COL_BARRIER)
	add_child(b)
	return b


func _open_barrier(i: int, instant := false) -> void:
	if i >= _barriers.size() or _barriers[i] == null:
		return
	var b: StaticBody3D = _barriers[i]
	for c in b.get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	var wall: MeshInstance3D = b.get_node("Wall")
	b.get_node("Glow").visible = false
	if instant:
		wall.visible = false
		return
	var m: ShaderMaterial = wall.material_override
	FX.burst(self, b.global_position + Vector3(0, 2, 0), COL_BARRIER, {"count": 40, "life": 1.2, "speed": 5.0, "size": 0.2, "radius": 2.5})
	var tw := create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("open", v), 0.0, 1.0, 0.8)
	tw.tween_callback(func(): wall.visible = false)


func is_barrier_open(i: int) -> bool:
	var b: StaticBody3D = _barriers[i]
	for c in b.get_children():
		if c is CollisionShape3D:
			return c.disabled
	return true


## Undergrowth, stones and fallen wood along the walkable part, kept off the fighting ground.
func _dress_path(rng: RandomNumberGenerator) -> void:
	var tufts := []
	var fern := []
	var stones := []
	for i in int(_look["grass_n"]):
		var x := rng.randf_range(-20, 20)
		var z := rng.randf_range(-118, 12)
		var d := _outside(x, z)
		if d > 5.0:
			continue
		# Thick along the edges, thin in the middle, none on the paving.
		if rng.randf() > (1.0 if d > -2.5 else 0.45):
			continue
		if Vector2(x, z + 54.0).length() < 9.0 or Vector2(x, z + 98.0).length() < 12.5:
			continue
		var p := Vector3(x, _height(x, z) - 0.03, z)
		for k in 3:
			tufts.append(World.place(p + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)), rng.randf() * TAU, rng.randf_range(0.55, 1.25)))
		if rng.randf() < 0.10:
			fern.append(World.place(p + Vector3(0, 0.02, 0), rng.randf() * TAU, rng.randf_range(1.0, 1.9)))
	for i in 150:
		var x := rng.randf_range(-16, 16)
		var z := rng.randf_range(-116, 9)
		var d := _outside(x, z)
		if d < 0.4 and d > -1.6:
			stones.append(World.place(Vector3(x, -0.08, z), rng.randf() * TAU, rng.randf_range(0.35, 0.95)))
	World.grass(self, tufts, _look)
	World.ferns(self, fern, _look)
	World.rocks(self, stones, _look, rng)

	# Landmarks just outside the walls: cliffs at the narrow gates, boulders, dead wood.
	var spots := {"cliffa": [], "cliffb": [], "boulder": [], "log": [], "stump": [], "roots": []}
	for gate in [[-29.0, 6.8], [-37.0, 6.9], [-71.0, 6.8], [-78.0, 6.9]]:
		for side in [-1.0, 1.0]:
			var kind: String = "cliffa" if rng.randf() < 0.6 else "cliffb"
			var x: float = side * (gate[1] + rng.randf_range(0.6, 1.4))
			spots[kind].append(World.place(Vector3(x, -0.4, gate[0] + rng.randf_range(-1, 1)), side * PI / 2.0 + rng.randf_range(-0.3, 0.3), rng.randf_range(1.1, 1.6)))
	for i in OUTLINE.size() - 1:
		for side in [-1.0, 1.0]:
			var q: Vector2 = OUTLINE[i].lerp(OUTLINE[i + 1], rng.randf())
			var kind: String = ["boulder", "log", "stump", "roots", "boulder", "stump"][rng.randi() % 6]
			var x: float = side * (absf(q.x) + rng.randf_range(0.9, 1.8))
			spots[kind].append(World.place(Vector3(x, _height(x, q.y) - 0.1, q.y), rng.randf() * TAU, rng.randf_range(0.9, 1.5)))
	for k in spots:
		World.prop(self, k, _look, spots[k])

	# Crystals light the way.
	var gems := []
	for q in [[-8.2, -1.5, 1.2], [12.2, -9.0, 1.7], [-12.4, -17.0, 1.5], [5.6, -27.5, 1.1], [-5.8, -39.0, 1.2], [12.6, -47.0, 1.5], [-12.6, -61.5, 1.6], [5.8, -80.0, 1.2], [-14.3, -88.0, 1.6], [14.4, -106.0, 1.9]]:
		for side in ([1.0, -1.0] if q == null else [1.0]):
			var x: float = q[0] * side
			while _outside(x, q[1]) < 0.5:
				x += signf(x) * 0.3
			var p := Vector3(x, _height(x, q[1]), q[1])
			gems.append(World.place(p, rng.randf() * TAU, q[2]))
			gems.append(World.place(p + Vector3(rng.randf_range(-1.2, 1.2), -0.05, rng.randf_range(0.8, 1.5)), rng.randf() * TAU, q[2] * 0.5))
			World.lamp(self, p + Vector3(-signf(x) * 0.8, 1.3, 0), COL_ROCK, 2.2, 7.5)
	World.crystals(self, gems, COL_ROCK)


func _add_ruins(center: Vector3, r: float) -> void:
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var broken := i % 3 == 0
		var h := 1.9 if broken else 5.0
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.6
		cs.height = h
		col.shape = cs
		col.position.y = h / 2.0
		body.add_child(col)
		body.add_child(World.pillar(h, 20 + i, _look, COL_ROCK, broken, 0.55))
		add_child(body)
		body.position = center + Vector3(cos(a) * r, 0, sin(a) * r)
		body.rotation.y = -a
		# Neighbouring whole pillars still carry their lintel.
		if not broken and (i + 1) % 3 != 0 and i + 1 < 8:
			var a2 := TAU * (i + 1) / 8.0 + 0.2
			var p1 := center + Vector3(cos(a), 0, sin(a)) * r
			var p2 := center + Vector3(cos(a2), 0, sin(a2)) * r
			var beam := World.block(Vector3(p1.distance_to(p2) + 1.3, 0.7, 1.0), _look, i)
			beam.position = (p1 + p2) * 0.5 + Vector3(0, h + 0.34, 0)
			beam.rotation.y = -atan2(p2.z - p1.z, p2.x - p1.x)
			add_child(beam)
	var ring := FX.circle_mesh(6.5, COL_ROCK, 0.8)
	ring.position = center + Vector3(0, 0.04, 0)
	add_child(ring)
	for s in [-1.0, 1.0]:
		World.brazier(self, center + Vector3(5.4 * s, 0, 10.4), COL_ACCENT if region_id != "ember" else Color("ff9f1c"))


func _add_boss_floor(center: Vector3, r: float) -> void:
	var c: Color = COL_ACCENT if region_id != "moonfall" else Color("ff9f1c")
	var ring := FX.circle_mesh(r * 0.95, c, 1.1)
	ring.position = center + Vector3(0, 0.04, 0)
	add_child(ring)
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var p := center + Vector3(cos(a), 0, sin(a)) * (r + 1.2)
		var stone := World.pillar(6.2 if i % 3 else 2.6, 80 + i, _look, c, i % 3 == 0, 0.7)
		stone.position = p
		add_child(stone)
	for i in 4:
		var a := TAU * i / 4.0
		World.brazier(self, center + Vector3(cos(a), 0, sin(a)) * (r - 0.6), c)
