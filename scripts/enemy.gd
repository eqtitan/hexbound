extends CharacterBody3D
## Base enemy, and the Imp: a small horned enemy that chases the witch and claws
## her up close. It winds up before each strike (it rears back and its eyes flare)
## so the player can dodge. Frost Nova slows it.
## Other enemies (brute.gd) extend this and override _build_model, _start_windup,
## _strike and _animate.

signal died(enemy: Node)

const COL_EYE_ANGRY := Color("ffffff")
const COL_FROST := Color("3de1ff")
const HealthOrbScript := preload("res://scripts/health_orb.gd")

@export var max_health := 50.0
@export var speed := 3.6
@export var damage := 10.0
@export var attack_range := 1.7
@export var windup := 0.45
@export var attack_cooldown := 1.2
@export var orb_drop_chance := 0.25
@export var loot_chance := 0.12
@export var gold_min := 2
@export var gold_max := 5
@export var score_value := 10
@export var collision_radius := 0.45
@export var collision_height := 1.2
## Ranged enemies back off when the witch is closer than this.
@export var keep_away := 0.0
## Enemy type for quests: "imp", "brute" or "wisp".
var kind := "imp"
## Colour overrides for the model (regions recolour their enemies).
var pal := {}
## Seconds of chill this enemy's hits apply (Frostspire).
var chill_on_hit := 0.0

var health := 50.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _target: Node3D
var _model: Node3D
var _glide := Glide.new()
var _rig: Rig
var _eye_mat: StandardMaterial3D
var _slow_timer := 0.0
var _attack_timer := 0.0
var _cooldown := 0.0
var _dead := false
var _anim_t := 0.0
var _eye_color := Color("ffb340")
var _frost_overlay: StandardMaterial3D
var die_sound := "imp_die"


func _ready() -> void:
	health = max_health
	add_to_group("targets")
	add_to_group("enemies")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = collision_radius
	cap.height = collision_height
	col.shape = cap
	col.position.y = collision_height / 2.0
	add_child(col)
	_model = Node3D.new()
	add_child(_model)
	_build_model()
	_target = get_tree().get_first_node_in_group("player")
	_frost_overlay = StandardMaterial3D.new()
	_frost_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_frost_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_frost_overlay.albedo_color = Color(COL_FROST, 0.45)


func _build_model() -> void:
	_rig = Creatures.imp(pal.get("skin", Color("b0407a")), _eye_color)
	_model.add_child(_rig)
	_eye_mat = _rig.surface("Eyes").get_active_material(0)
	_rig.play("idle")
	_rig.anim.seek(randf() * 2.0)


func is_alive() -> bool:
	return not _dead


func is_slowed() -> bool:
	return _slow_timer > 0.0


func _process(_delta: float) -> void:
	_model.global_position = _glide.at(self)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	var was_slowed := _slow_timer > 0.0
	_slow_timer = maxf(_slow_timer - delta, 0.0)
	if was_slowed and _slow_timer <= 0.0:
		_set_frost(false)
	_cooldown = maxf(_cooldown - delta, 0.0)
	var slow := 0.45 if _slow_timer > 0.0 else 1.0

	if _target == null or not is_instance_valid(_target) or not _target.is_alive():
		velocity.x = move_toward(velocity.x, 0, 20 * delta)
		velocity.z = move_toward(velocity.z, 0, 20 * delta)
		move_and_slide()
		_animate(delta, 0.0)
		return

	var to := _target.global_position - global_position
	to.y = 0
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else Vector3.ZERO
	if dir != Vector3.ZERO and _attack_timer <= 0.0:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(dir.x, dir.z), minf(1.0, 10.0 * delta))

	var moving := 0.0
	if _attack_timer > 0.0:
		# Winding up: stand still, then strike.
		_attack_timer -= delta * slow
		velocity.x = 0
		velocity.z = 0
		if _attack_timer <= 0.0:
			_strike(dist)
	elif dist <= attack_range and _cooldown <= 0.0:
		_start_windup()
	elif dist > attack_range * 0.8:
		velocity.x = dir.x * speed * slow
		velocity.z = dir.z * speed * slow
		moving = slow
	elif keep_away > 0.0 and dist < keep_away:
		velocity.x = -dir.x * speed * slow
		velocity.z = -dir.z * speed * slow
		moving = slow
	else:
		velocity.x = 0
		velocity.z = 0
	move_and_slide()
	_animate(delta, moving)


## Picks the idle or run clip. Override for other enemies.
func _animate(_delta: float, moving: float) -> void:
	if _attack_timer > 0.0 or _rig.busy():
		return
	_rig.play("run" if moving > 0.0 else "idle", 0.2, 1.25 * moving if moving > 0.0 else 1.0)


func _start_windup() -> void:
	_attack_timer = windup
	_glare(true)
	_rig.play("attack", 0.1, 0.58 / windup)
	Sfx.play_at("imp_attack", global_position)


## Eyes blaze white while an attack is coming.
func _glare(on: bool) -> void:
	_eye_mat.albedo_color = COL_EYE_ANGRY if on else _eye_color
	_eye_mat.emission = COL_EYE_ANGRY if on else _eye_color
	_eye_mat.emission_energy_multiplier = 12.0 if on else 5.0


func _strike(dist: float) -> void:
	_cooldown = attack_cooldown
	_glare(false)
	var front := global_position + _model.global_basis.z.normalized() * 0.9 + Vector3(0, 1.0, 0)
	FX.burst(get_parent(), front, _eye_color, {"count": 9, "life": 0.25, "speed": 7.0, "size": 0.16, "stretch": true, "dir": _model.global_basis.x, "spread": 25.0})
	if dist <= attack_range + 0.4:
		_target.take_damage(damage)
		if chill_on_hit > 0.0:
			_target.chill(chill_on_hit)


## Scale toughness and rewards for harder regions. Call before adding to the tree.
func apply_region(power_mult: float, reward_mult: float) -> void:
	max_health *= power_mult
	damage *= power_mult
	score_value = int(round(score_value * reward_mult))
	gold_min = int(round(gold_min * reward_mult))
	gold_max = int(round(gold_max * reward_mult))


func take_damage(amount: float) -> void:
	if _dead:
		return
	if GameState.cheat("onehit"):
		amount = maxf(amount, health)
	health -= amount
	Sfx.play_at("hit", global_position)
	_spawn_number(amount)
	Models.flash(_model, Color.WHITE, 0.15)
	if health <= 0.0:
		_die()
	elif _attack_timer <= 0.0:
		_flinch()


func _flinch() -> void:
	_rig.play("hit", 0.05, 1.3)


func apply_slow(duration: float) -> void:
	if _dead:
		return
	_slow_timer = maxf(_slow_timer, duration)
	_set_frost(true)


func _set_frost(on: bool) -> void:
	var meshes: Array[MeshInstance3D] = []
	Models._collect_meshes(_model, meshes)
	for mi in meshes:
		mi.material_overlay = _frost_overlay if on else null


func _die() -> void:
	_dead = true
	remove_from_group("targets")
	Sfx.play_at(die_sound, global_position)
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	if randf() < orb_drop_chance:
		var orb: Area3D = HealthOrbScript.new()
		get_parent().add_child(orb)
		orb.global_position = global_position + Vector3(0, 0.6, 0)
	var items := []
	if randf() < loot_chance:
		items.append(Loot.generate(GameState.drop_ilvl()))
	LootDrop.spill(get_parent(), global_position, randi_range(gold_min, gold_max), items)
	GameState.notify_kill(kind)
	died.emit(self)
	_death_scene()


## Falls, then burns away into sparks that rise.
func _death_scene() -> void:
	if _target and _target.has_method("feel"):
		_target.feel(global_position, 0.16)
	FX.hitstop(self, 0.045)
	_rig.play("die", 0.08, 1.6)
	var c := _soul_color()
	FX.burst(get_parent(), global_position + Vector3(0, collision_height * 0.5, 0), c, {"count": 20, "life": 0.6, "speed": 6.0, "size": 0.15, "gravity": -7.0})
	var tw := create_tween()
	tw.tween_interval(0.75)
	tw.tween_callback(func():
		FX.burst(get_parent(), global_position + Vector3(0, 0.3, 0), c, {"count": 26, "life": 1.3, "speed": 2.2, "size": 0.16, "radius": collision_radius + 0.3, "spread": 20.0, "burst": 0.5}))
	tw.tween_property(_model, "scale", Vector3(0.75, 0.02, 0.75), 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _soul_color() -> Color:
	return _eye_color


func _spawn_number(amount: float) -> void:
	var label := Label3D.new()
	label.text = str(int(amount))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.outline_size = 14
	label.pixel_size = 0.006
	label.modulate = Color("ff3df2")
	label.no_depth_test = true
	get_parent().add_child(label)
	label.global_position = global_position + Vector3(randf_range(-0.3, 0.3), collision_height + 0.4, 0)
	var tw := label.create_tween().set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y + 1.0, 0.6)
	tw.tween_property(label, "modulate:a", 0.0, 0.6).set_delay(0.15)
	tw.chain().tween_callback(label.queue_free)
