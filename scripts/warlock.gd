extends CharacterBody3D
## The Hollow Warlock: the boss of Moonfall Hollow.
## Phase 1: hovers at range and throws fans of slow orbs.
## Phase 2 (60% health): also summons imps.
## Phase 3 (30% health): also drops erupting rune circles under the witch, and
## attacks faster. Blinks away if the witch gets too close.

signal died(enemy: Node)
signal health_changed(current: float, maximum: float)
signal phase_changed(phase: int)

const BoltScript := preload("res://scripts/enemy_bolt.gd")
const RuneScript := preload("res://scripts/rune_circle.gd")
const ImpScript := preload("res://scripts/enemy.gd")

@export var max_health := 1200.0
var health := 1200.0
var score_value := 500
## Centre and radius of the arena the boss stays inside.
var arena_center := Vector3.ZERO
var arena_radius := 14.0

var phase := 1
## Region look and abilities (see regions.gd "boss"). Set before adding.
var variant := {}
## Makes one minion of a given kind, region-styled (set by the level).
var make_minion: Callable
var bolt_color := Color("ff9f1c")
var bolt_damage := 12.0
var rune_damage := 20.0
var _target: Node3D
var _model: Node3D
var _rig: Rig
var _orbs: Node3D
var _dead := false
var _awake := false
var _glide := Glide.new()
var _t := 0.0
var _volley_timer := 2.5
var _summon_timer := 4.0
var _rune_timer := 2.0
var _blink_timer := 0.0
var _slow_timer := 0.0
var _strafe_dir := 1.0


func _ready() -> void:
	health = max_health
	add_to_group("targets")
	add_to_group("enemies")
	add_to_group("boss")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.0
	cap.height = 3.6
	col.shape = cap
	col.position.y = 1.8
	add_child(col)
	bolt_color = variant.get("bolt", bolt_color)
	_model = Node3D.new()
	add_child(_model)
	_rig = Creatures.warlock(variant.get("pal", {}))
	_model.add_child(_rig)
	_rig.play("idle")
	_orbs = Creatures.orbs(bolt_color)
	_model.add_child(_orbs)
	_target = get_tree().get_first_node_in_group("player")


func is_alive() -> bool:
	return not _dead


## Called by the level when the witch enters the arena.
func wake() -> void:
	if _awake:
		return
	_awake = true
	Sfx.play("boss_" + String(variant.get("voice", "moonfall")), 0.0)
	Music.duck(3.0)
	health_changed.emit(health, max_health)
	phase_changed.emit(phase)


func _process(_delta: float) -> void:
	_model.global_position = _glide.at(self)


func _physics_process(delta: float) -> void:
	_t += delta
	_rig.position.y = 0.25 + sin(_t * 1.5) * 0.15
	_orbs.rotation.y += delta * (1.5 + phase)
	if not _dead and not _rig.busy():
		_rig.play("idle", 0.3)
	if _target == null:
		_target = get_tree().get_first_node_in_group("player")
	if _dead or not _awake or _target == null or not _target.is_alive():
		return
	_slow_timer = maxf(_slow_timer - delta, 0.0)
	var pace := 0.7 if _slow_timer > 0.0 else 1.0
	pace *= 1.0 + 0.25 * (phase - 1)

	var to := _target.global_position - global_position
	to.y = 0
	var dist := to.length()
	var dir := to.normalized()
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(dir.x, dir.z), minf(1.0, 6.0 * delta))

	# Keep at range: back off when close, approach when far, strafe otherwise.
	var want := Vector3.ZERO
	if dist < 7.0:
		want = -dir
	elif dist > 11.0:
		want = dir
	want += dir.cross(Vector3.UP) * _strafe_dir * 0.6
	if randf() < delta * 0.3:
		_strafe_dir = -_strafe_dir
	var next := global_position + want * 3.0 * delta
	if (next - arena_center).length() > arena_radius:
		want = (arena_center - global_position).normalized()
	velocity = want * 3.0 * pace
	velocity.y = 0
	move_and_slide()

	_blink_timer = maxf(_blink_timer - delta, 0.0)
	if dist < 3.5 and _blink_timer <= 0.0:
		_blink()

	_volley_timer -= delta * pace
	if _volley_timer <= 0.0:
		_volley_timer = 3.2 if phase < 3 else 2.2
		_volley(5 if phase == 1 else 7)

	if phase >= 2:
		_summon_timer -= delta * pace
		if _summon_timer <= 0.0:
			_summon_timer = 14.0
			_summon(3)
	if phase >= 3:
		_rune_timer -= delta * pace
		if _rune_timer <= 0.0:
			_rune_timer = 4.0
			_runes()


func _volley(count: int) -> void:
	Sfx.play_at("volley", global_position)
	_rig.play("cast", 0.12, 0.9)
	var origin := global_position + Vector3(0, 2.0, 0)
	var aim := (_target.global_position + Vector3(0, 1.0, 0) - origin)
	aim.y *= 0.5
	aim = aim.normalized()
	FX.circle(get_parent(), origin + aim * 1.1, 1.3, bolt_color, 0.6, aim, 2.2)
	FX.light(get_parent(), origin + aim, bolt_color, 6.0, 9.0, 0.4)
	var spread := 0.9
	for i in count:
		var angle := lerpf(-spread / 2.0, spread / 2.0, float(i) / maxf(count - 1, 1))
		var bolt: Area3D = BoltScript.new()
		bolt.direction = aim.rotated(Vector3.UP, angle)
		bolt.color = bolt_color
		bolt.damage = bolt_damage
		if variant.get("special", "") == "ice":
			bolt.chill = 1.2
		get_parent().add_child(bolt)
		bolt.global_position = origin + bolt.direction * 1.2


func _summon(count: int) -> void:
	var kind: String = variant.get("minion", "imp")
	_rig.play("summon", 0.15, 0.8)
	Sfx.play_at("spawn", global_position, 0.0, 6.0)
	FX.circle(get_parent(), Vector3(global_position.x, 0.05, global_position.z), 4.0, bolt_color, 1.6)
	if kind == "brute":
		count = 1
	for i in count:
		var imp: CharacterBody3D = make_minion.call(kind) if make_minion.is_valid() else ImpScript.new()
		imp.orb_drop_chance = 0.4
		imp.loot_chance = 0.0
		var a := randf() * TAU
		get_parent().add_child(imp)
		imp.global_position = global_position + Vector3(cos(a) * 2.5, 0.5, sin(a) * 2.5)


func _runes() -> void:
	var special: String = variant.get("special", "runes")
	_rig.play("rune", 0.12, 0.6)
	var count := 5 if special == "pools" else 3
	for i in count:
		var rune: Node3D = RuneScript.new()
		rune.color = bolt_color
		rune.damage = rune_damage
		if special == "ice":
			rune.chill = 2.0
		if special == "pools":
			rune.radius = 1.8
			rune.delay = 0.9
		get_parent().add_child(rune)
		var spread := 5.0 if special == "pools" else 3.0
		var offset := Vector3.ZERO if i == 0 else Vector3(randf_range(-spread, spread), 0, randf_range(-spread, spread))
		rune.global_position = Vector3(_target.global_position.x, 0, _target.global_position.z) + offset


func _blink() -> void:
	_blink_timer = 5.0
	Sfx.play_at("blink", global_position)
	var a := randf() * TAU
	var spot := arena_center + Vector3(cos(a), 0, sin(a)) * arena_radius * 0.7
	_smoke()
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3(0.1, 1.5, 0.1), 0.15)
	tw.tween_callback(func(): global_position = Vector3(spot.x, global_position.y, spot.z))
	tw.tween_callback(_smoke)
	tw.tween_property(_model, "scale", Vector3.ONE, 0.15)


func _smoke() -> void:
	var at := global_position + Vector3(0, 1.6, 0)
	FX.burst(get_parent(), at, Color(0.2, 0.08, 0.3, 0.8), {"count": 18, "life": 0.9, "speed": 3.0, "size": 2.2, "tex": "p_smoke", "radius": 0.8, "damping": 2.0})
	FX.burst(get_parent(), at, bolt_color, {"count": 26, "life": 0.8, "speed": 6.0, "size": 0.18, "radius": 0.8, "damping": 3.0})


func apply_slow(duration: float) -> void:
	_slow_timer = maxf(_slow_timer, duration)


func take_damage(amount: float) -> void:
	if _dead:
		return
	if not _awake:
		wake()
	if GameState.cheat("onehit"):
		amount = maxf(amount, health)
	health = maxf(health - amount, 0.0)
	Sfx.play_at("hit", global_position)
	Models.flash(_model, Color.WHITE, 0.12)
	health_changed.emit(health, max_health)
	var new_phase := 1
	if health <= max_health * 0.3:
		new_phase = 3
	elif health <= max_health * 0.6:
		new_phase = 2
	if new_phase != phase:
		phase = new_phase
		phase_changed.emit(phase)
		FX.wave(get_parent(), global_position, 8.0, 3.0, bolt_color, 0.9)
		FX.light(get_parent(), global_position + Vector3(0, 2, 0), bolt_color, 9.0, 16.0, 0.9)
		if _target and _target.has_method("feel"):
			_target.feel(global_position, 0.45)
		_summon_timer = 1.0
		_rune_timer = 1.0
		if health > 0.0:
			Sfx.play("boss_rage", 0.03)
	if health <= 0.0:
		_die()


func _die() -> void:
	_dead = true
	remove_from_group("targets")
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	# The boss's minions crumble with it.
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.has_method("take_damage") and e.is_alive():
			e.take_damage(9999)
	Sfx.play("boss_die", 0.0)
	Music.duck(4.0)
	# The boss always drops a rare-or-better piece and a second roll.
	var lvl: int = GameState.drop_ilvl() + 1
	LootDrop.spill(get_parent(), global_position, 100, [Loot.generate(lvl, Loot.roll_rarity(2)), Loot.generate(lvl, Loot.roll_rarity(1))])
	died.emit(self)
	# He sinks to his knees, comes apart in embers, then the light takes him.
	_rig.play("die", 0.2, 1.7)
	_orbs.visible = false
	FX.hitstop(self, 0.14)
	FX.wave(get_parent(), global_position, 10.0, 3.5, bolt_color, 1.2)
	if _target and _target.has_method("feel"):
		_target.feel(global_position, 0.5)
	var tw := create_tween()
	for i in 4:
		tw.tween_callback(func(): FX.impact(get_parent(), global_position + Vector3(randf_range(-0.8, 0.8), randf_range(0.8, 2.6), randf_range(-0.6, 0.6)), bolt_color, 0.8))
		tw.tween_interval(0.45)
	tw.tween_callback(func():
		FX.impact(get_parent(), global_position + Vector3(0, 1.0, 0), bolt_color, 2.4)
		_smoke())
	tw.tween_property(_model, "scale", Vector3(0.05, 1.6, 0.05), 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
