extends CharacterBody3D
## The witch: third-person movement, jump, dodge roll and the Firebolt spell.
## Works with keyboard and mouse (desktop testing) and the touch HUD (Android).

signal health_changed(current: float, maximum: float)
signal mana_changed(current: float, maximum: float)
signal nova_cooldown_changed(remaining: float, total: float)
signal chain_cooldown_changed(remaining: float, total: float)
signal died

const FireboltScript := preload("res://scripts/firebolt.gd")

const SPEED := 6.0
const ACCEL := 14.0
const JUMP_VELOCITY := 6.5
const DODGE_SPEED := 15.0
const DODGE_TIME := 0.25
const DODGE_COOLDOWN := 0.7
const CAST_COOLDOWN := 0.35
const FIREBOLT_COST := 12.0
const MANA_REGEN := 10.0
const NOVA_COST := 30.0
const NOVA_COOLDOWN := 5.0
const NOVA_RADIUS := 5.5
const NOVA_DAMAGE := 15.0
const NOVA_SLOW_TIME := 3.0
const HURT_INVULN := 0.5
const AUTO_AIM_RANGE := 22.0
const AIM_FACING_BIAS := 6.0 # metres of "free distance" for targets in front of the witch

const MOUSE_SENSITIVITY := 0.003

const CHAIN_COST := 35.0
const CHAIN_COOLDOWN := 8.0
const CHAIN_RANGE := 14.0
const CHAIN_JUMP := 7.0
const CHAIN_TARGETS := 4
const CHAIN_DAMAGE := 32.0
const CHAIN_FALLOFF := 0.8

var max_health := 100.0
var health := 100.0
var max_mana := 100.0
var mana := 100.0

## Set by the touch joystick; overrides the keyboard when non-zero.
var touch_move := Vector2.ZERO

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var model: Node3D
var cam: CameraRig
var _glide := Glide.new()
var _input := Vector2.ZERO
var _dodge_timer := 0.0
var _dodge_cooldown := 0.0
var _cast_cooldown := 0.0
var _dodge_dir := Vector3.ZERO
var _cast_queued := false
var _nova_cooldown := 0.0
var _hurt_timer := 0.0
var _dead := false
var _rig: WitchRig
var _shake := 0.0
var _kick := 0.0
var _step_t := 0.0
var _chain_cooldown := 0.0
var _target_ring: MeshInstance3D
var _current_target: Node3D
var _chill_timer := 0.0
var _chill_overlay: StandardMaterial3D
var _was_in_air := false
var _air_time := 0.0
## What she walks on, for footsteps: "stone", "grass" or "snow".
var surface := "grass"


func _ready() -> void:
	add_to_group("player")
	max_health = GameState.max_health()
	health = max_health
	max_mana = GameState.max_mana()
	mana = max_mana
	GameState.leveled_up.connect(_on_level_up)
	GameState.gear_changed.connect(_on_gear_changed)
	_build_body()
	cam = CameraRig.new(self)
	cam.name = "CameraRig"
	add_child(cam)
	_build_target_ring()
	_apply_gear_look()
	health_changed.emit(health, max_health)
	mana_changed.emit(mana, max_mana)


func _build_body() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)

	# The model faces +Z (see witch_rig.gd).
	model = Node3D.new()
	model.name = "Model"
	model.rotation.y = PI # start looking ahead, away from the camera
	add_child(model)
	_rig = WitchRig.create()
	_rig.name = "Witch"
	model.add_child(_rig)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("potion"):
		drink_potion()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam.rotate_by(event.relative * MOUSE_SENSITIVITY * float(GameState.settings["sensitivity"]))
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Draws the witch and moves the camera at the screen's own rate.
func _process(delta: float) -> void:
	var at := _glide.at(self)
	model.global_position = at
	var moving := Vector2(velocity.x, velocity.z).length() > 1.0
	cam.follow(at, _input, moving, _shake, _kick, delta)


func is_alive() -> bool:
	return not _dead


func _physics_process(delta: float) -> void:
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	if _chill_timer > 0.0:
		_chill_timer = maxf(_chill_timer - delta, 0.0)
		if _chill_timer <= 0.0:
			_set_chill_look(false)
	if _nova_cooldown > 0.0:
		_nova_cooldown = maxf(_nova_cooldown - delta, 0.0)
		if _nova_cooldown <= 0.0 and not _dead:
			Sfx.play("ready", 0.0)
		nova_cooldown_changed.emit(_nova_cooldown, nova_cooldown_total())
	if _chain_cooldown > 0.0:
		_chain_cooldown = maxf(_chain_cooldown - delta, 0.0)
		if _chain_cooldown <= 0.0 and not _dead:
			Sfx.play("ready", 0.0)
		chain_cooldown_changed.emit(_chain_cooldown, chain_cooldown_total())
	_animate(delta)
	if _dead:
		_input = Vector2.ZERO
		velocity.x = 0
		velocity.z = 0
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		return
	_dodge_cooldown = maxf(_dodge_cooldown - delta, 0.0)
	_cast_cooldown = maxf(_cast_cooldown - delta, 0.0)
	if mana < max_mana:
		mana = minf(mana + MANA_REGEN * GameState.regen_mult() * delta, max_mana)
		mana_changed.emit(mana, max_mana)

	if not is_on_floor():
		velocity.y -= gravity * delta

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if touch_move.length() > 0.05:
		input = touch_move.limit_length(1.0)
	var move_dir := Basis(Vector3.UP, cam.yaw) * Vector3(input.x, 0, input.y)
	_input = input
	_update_target_ring()

	if Input.is_action_just_pressed("jump"):
		jump()
	if Input.is_action_just_pressed("dodge"):
		dodge()
	if Input.is_action_just_pressed("nova"):
		frost_nova()
	if Input.is_action_just_pressed("chain"):
		hex_chain()
	if Input.is_action_pressed("cast") or _cast_queued:
		_cast_queued = false
		cast_firebolt()

	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		velocity.x = _dodge_dir.x * DODGE_SPEED
		velocity.z = _dodge_dir.z * DODGE_SPEED
	else:
		var target := move_dir * SPEED * GameState.speed_mult() * (2.0 if GameState.cheat("speed") else 1.0) * (0.6 if _chill_timer > 0.0 else 1.0)
		velocity.x = move_toward(velocity.x, target.x, ACCEL * SPEED * delta)
		velocity.z = move_toward(velocity.z, target.z, ACCEL * SPEED * delta)
		if move_dir.length() > 0.1:
			_face(move_dir, delta)

	move_and_slide()


func _face(dir: Vector3, delta: float) -> void:
	var target_yaw := atan2(dir.x, dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_yaw, minf(1.0, 12.0 * delta))


func jump() -> void:
	if is_on_floor() and not _dead:
		velocity.y = JUMP_VELOCITY
		Sfx.play("jump")


func dodge() -> void:
	if _dead or _dodge_cooldown > 0.0 or _dodge_timer > 0.0:
		return
	var flat := Vector3(velocity.x, 0, velocity.z)
	_dodge_dir = flat.normalized() if flat.length() > 0.5 else model.global_basis.z.normalized()
	_dodge_timer = DODGE_TIME
	_dodge_cooldown = DODGE_COOLDOWN
	model.rotation.y = atan2(_dodge_dir.x, _dodge_dir.z)
	_rig.shot("dodge")
	Sfx.play("dodge")
	_kick = maxf(_kick, 0.7)
	var at := global_position + Vector3(0, 0.9, 0)
	FX.burst(get_parent(), at, Color("7a1fa2"), {"count": 9, "life": 0.7, "speed": 1.6, "size": 1.3, "tex": "p_smoke", "radius": 0.4, "damping": 1.5})
	FX.burst(get_parent(), at, Color("ff3df2"), {"count": 18, "life": 0.6, "speed": 3.0, "size": 0.12, "radius": 0.5, "damping": 2.0})


func _can_pay(cost: float) -> bool:
	return mana >= cost or GameState.cheat("mana")


func _pay(cost: float) -> void:
	if not GameState.cheat("mana"):
		mana -= cost
	mana_changed.emit(mana, max_mana)


## Tells the player that a spell cannot be cast because mana is short.
func _refuse(cost: float) -> void:
	if not _dead and not _can_pay(cost):
		Sfx.play("denied")


## Called by the touch Cast button.
func request_cast() -> void:
	_cast_queued = true


func cast_firebolt() -> void:
	if _dead or _cast_cooldown > 0.0 or not _can_pay(FIREBOLT_COST):
		return
	Sfx.play("cast")
	_cast_cooldown = CAST_COOLDOWN
	_pay(FIREBOLT_COST)

	# Aim where the witch faces (or where she is running), and let auto-aim
	# pick the best enemy in any direction, so the camera never limits aiming.
	var aim := model.global_basis.z
	var flat_vel := Vector3(velocity.x, 0, velocity.z)
	if flat_vel.length() > 1.0:
		aim = flat_vel
	aim.y = 0
	aim = aim.normalized()
	var origin := global_position + Vector3(0, 1.3, 0)
	var target := _find_target(origin, aim)
	var dir := aim
	if target:
		dir = (target.global_position + Vector3(0, 1.1, 0) - origin).normalized()
	model.rotation.y = atan2(dir.x, dir.z)

	var bolt: Area3D = FireboltScript.new()
	bolt.caster = self
	bolt.direction = dir
	bolt.damage = firebolt_damage()
	get_parent().add_child(bolt)
	bolt.global_position = origin + Vector3(dir.x, 0, dir.z).normalized() * 0.8
	_rig.shot("cast")
	_rig.flare(Color("ff3df2"))
	FX.circle(get_parent(), bolt.global_position - dir * 0.15, 0.62, Color("ff3df2"), 0.38, dir, 2.4)
	FX.burst(get_parent(), bolt.global_position, Color("ff3df2"), {"count": 10, "life": 0.35, "speed": 6.0, "size": 0.13, "stretch": true, "dir": dir, "spread": 35.0, "damping": 6.0})
	_kick = maxf(_kick, 0.25)


## Mobile-friendly auto-aim: the nearest target in ANY direction, with a bias
## toward targets in front of the witch so the player can still choose by facing.
## Real enemies win over the practice dummy. A locked target always wins.
func _find_target(origin: Vector3, aim: Vector3) -> Node3D:
	if cam.locked and CameraRig._is_foe(cam.locked):
		return cam.locked
	var best: Node3D = null
	var best_score := INF
	for t in get_tree().get_nodes_in_group("targets"):
		if not (t is Node3D) or not t.is_alive():
			continue
		var to: Vector3 = t.global_position - origin
		to.y = 0
		var dist := to.length()
		if dist > AUTO_AIM_RANGE:
			continue
		var facing := aim.dot(to.normalized()) if dist > 0.01 else 1.0
		var score := dist - facing * AIM_FACING_BIAS
		if not t.is_in_group("enemies"):
			score += 100.0
		if score < best_score:
			best = t
			best_score = score
	return best


func _build_target_ring() -> void:
	_target_ring = FX.circle_mesh(0.95, Color("ff3df2"), 1.6)
	_target_ring.top_level = true
	_target_ring.visible = false
	add_child(_target_ring)


## Shows which enemy the next Firebolt will fly at.
func _update_target_ring() -> void:
	var aim := model.global_basis.z
	aim.y = 0
	_current_target = _find_target(global_position + Vector3(0, 1.3, 0), aim.normalized()) if not _dead else null
	if _current_target and _current_target.is_in_group("enemies"):
		_target_ring.visible = true
		_target_ring.global_position = _current_target.global_position + Vector3(0, 0.05, 0)
		_target_ring.rotate_y(0.05)
	else:
		_target_ring.visible = false


## Frost Nova: a burst of cold around the witch that hurts and slows enemies.
func frost_nova() -> void:
	if _dead or _nova_cooldown > 0.0 or not _can_pay(NOVA_COST):
		_refuse(NOVA_COST)
		return
	_pay(NOVA_COST)
	_nova_cooldown = 0.0 if GameState.cheat("cooldowns") else nova_cooldown_total()
	nova_cooldown_changed.emit(_nova_cooldown, nova_cooldown_total())
	Sfx.play("nova")
	_rig.shot("power")
	_rig.flare(Color("3de1ff"), 9.0)
	_shake_camera(0.22)
	_kick = 1.0
	for e in get_tree().get_nodes_in_group("targets"):
		if e is Node3D and e.global_position.distance_to(global_position) <= nova_radius():
			if e.has_method("apply_slow"):
				e.apply_slow(NOVA_SLOW_TIME)
			e.take_damage(nova_damage())
	_nova_effect()


## Hex Chain: magenta lightning that leaps from enemy to enemy.
func hex_chain() -> void:
	if _dead or _chain_cooldown > 0.0 or not _can_pay(CHAIN_COST):
		_refuse(CHAIN_COST)
		return
	var origin := global_position + Vector3(0, 1.3, 0)
	var aim := model.global_basis.z
	aim.y = 0
	var first := _find_target(origin, aim.normalized())
	if first == null or not first.is_in_group("enemies") \
			or first.global_position.distance_to(global_position) > CHAIN_RANGE:
		return # nothing to hit: keep the mana
	_pay(CHAIN_COST)
	_chain_cooldown = 0.0 if GameState.cheat("cooldowns") else chain_cooldown_total()
	chain_cooldown_changed.emit(_chain_cooldown, chain_cooldown_total())
	Sfx.play("chain")
	_rig.shot("chain")
	_rig.flare(Color("ff3df2"), 10.0)
	_shake_camera(0.18)
	_kick = 0.8
	FX.circle(get_parent(), global_position + Vector3(0, 0.05, 0), 1.5, Color("ff3df2"), 0.9)
	var to_first := first.global_position - global_position
	model.rotation.y = atan2(to_first.x, to_first.z)

	var hit: Array[Node3D] = [first]
	var from := _rig.staff_tip()
	var current: Node3D = first
	var dmg := chain_damage()
	while current:
		var to_pos := current.global_position + Vector3(0, 0.8, 0)
		_lightning(from, to_pos)
		current.take_damage(dmg)
		dmg *= CHAIN_FALLOFF
		from = to_pos
		if hit.size() >= chain_targets():
			break
		var next: Node3D = null
		var best := CHAIN_JUMP
		for e in get_tree().get_nodes_in_group("enemies"):
			if e in hit or not is_instance_valid(e) or not e.is_alive():
				continue
			var d: float = e.global_position.distance_to(current.global_position)
			if d < best:
				best = d
				next = e
		if next:
			hit.append(next)
		current = next


func _lightning(a: Vector3, b: Vector3) -> void:
	FX.lightning(get_parent(), a, b, Color("ff3df2"))
	FX.impact(get_parent(), b, Color("ff3df2"), 0.7)
	Sfx.play_at("arc", b)


## A circle of frost snaps open, a wall of cold rolls out, and ice bursts from the ground.
func _nova_effect() -> void:
	var c := Color("3de1ff")
	var at := global_position
	var r := nova_radius()
	var world := get_parent()
	FX.circle(world, at + Vector3(0, 0.05, 0), r, c, 1.3, Vector3.UP, 2.2)
	FX.wave(world, at, r, 1.9, c, 0.55)
	FX.light(world, at + Vector3(0, 1.2, 0), c, 8.0, r * 1.8, 0.6)
	FX.burst(world, at + Vector3(0, 0.4, 0), c, {"count": 44, "life": 0.7, "speed": r * 2.2, "size": 0.2, "stretch": true, "dir": Vector3.UP, "spread": 85.0, "damping": 6.0, "gravity": -6.0})
	FX.burst(world, at + Vector3(0, 0.3, 0), Color("d8f8ff"), {"count": 30, "life": 1.4, "speed": 1.4, "size": 0.12, "radius": r * 0.8, "gravity": 0.5})
	FX.burst(world, at + Vector3(0, 0.3, 0), Color(0.5, 0.8, 1.0, 0.35), {"count": 14, "life": 1.3, "speed": 2.0, "size": 2.2, "tex": "p_smoke", "radius": r, "ring": true, "damping": 1.0})
	FX.ice(world, at, r, c)


func heal(amount: float) -> void:
	if _dead:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


func take_damage(amount: float) -> void:
	if _dead or _dodge_timer > 0.0 or _hurt_timer > 0.0 or GameState.cheat("god"):
		return # dodging grants a brief moment of invulnerability
	_hurt_timer = HURT_INVULN
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	if health > 0.0:
		Sfx.play("hurt")
	Models.flash(model, Color("ff4f7a"), 0.3)
	_rig.shot("hit")
	_shake_camera(0.3)
	FX.burst(get_parent(), global_position + Vector3(0, 1.2, 0), Color("ff4f7a"), {"count": 14, "life": 0.5, "speed": 5.0, "size": 0.13, "gravity": -6.0})
	if GameState.settings.get("vibration", true):
		Input.vibrate_handheld(int(clampf(amount * 3.0, 30.0, 120.0)))
	if health <= 0.0:
		_die()


## Drink a healing tonic (Mirelle's quest reward): heals 45% of max health.
func drink_potion() -> bool:
	if _dead or health >= max_health or not GameState.use_potion():
		return false
	heal(max_health * 0.45)
	Sfx.play("tonic", 0.02)
	Models.flash(model, Color("5dff9a"), 0.4)
	FX.circle(get_parent(), global_position + Vector3(0, 0.05, 0), 1.2, Color("5dff9a"), 0.9)
	FX.burst(get_parent(), global_position + Vector3(0, 0.3, 0), Color("5dff9a"), {"count": 22, "life": 1.1, "speed": 2.5, "size": 0.14, "radius": 0.6, "spread": 12.0})
	return true


## Ice attacks slow the witch for a moment (40% slower).
func chill(duration: float) -> void:
	if _dead:
		return
	if _chill_timer <= 0.0:
		Sfx.play("chilled")
	_chill_timer = maxf(_chill_timer, duration)
	_set_chill_look(true)


func is_chilled() -> bool:
	return _chill_timer > 0.0


func _set_chill_look(on: bool) -> void:
	if _chill_overlay == null:
		_chill_overlay = StandardMaterial3D.new()
		_chill_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_chill_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_chill_overlay.albedo_color = Color(0.6, 0.9, 1.0, 0.35)
	var meshes: Array[MeshInstance3D] = []
	Models._collect_meshes(model, meshes)
	for mi in meshes:
		if on and mi.material_overlay == null:
			mi.material_overlay = _chill_overlay
		elif not on and mi.material_overlay == _chill_overlay:
			mi.material_overlay = null


func _die() -> void:
	_dead = true
	Sfx.play("fall", 0.0)
	_target_ring.visible = false
	touch_move = Vector2.ZERO
	_rig.fall_down()
	died.emit()


## Adds camera shake that settles by itself.
func _shake_camera(strength: float) -> void:
	_shake = minf(maxf(_shake, strength), 0.5)


## Shake for hits that land near the witch, fading with distance.
func feel(at: Vector3, strength: float) -> void:
	_shake_camera(strength * clampf(1.0 - at.distance_to(global_position) / 18.0, 0.0, 1.0))


# --- Animation -------------------------------------------------------------

## Body motion, camera shake and the field-of-view kick that sells big spells.
func _animate(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * (0.5 + _shake * 3.0))
	_kick = move_toward(_kick, 0.0, delta * 3.2)
	if _dead:
		return
	var in_air := not is_on_floor()
	if _was_in_air and not in_air and _air_time > 0.25:
		Sfx.play("land")
	_air_time = _air_time + delta if in_air else 0.0
	_was_in_air = in_air
	var speed01 := clampf(Vector2(velocity.x, velocity.z).length() / SPEED, 0.0, 1.0)
	_rig.motion(speed01, not is_on_floor() and absf(velocity.y) > 1.5, delta)
	if speed01 > 0.6 and is_on_floor():
		_step_t += delta
		if _step_t > 0.3:
			_step_t = 0.0
			Sfx.play("step_" + surface, 0.08)
			FX.burst(get_parent(), global_position + Vector3(0, 0.08, 0), Color(0.6, 0.45, 0.85, 0.22), {"count": 3, "life": 0.7, "speed": 0.7, "size": 0.7, "tex": "p_smoke", "spread": 70.0, "damping": 1.0})


# --- Progression ---------------------------------------------------------------
# Spell strength grows with ranks bought in the spellbook (GameState.ranks).

func firebolt_damage() -> float:
	return 25.0 * (1.0 + 0.2 * GameState.rank("firebolt")) * GameState.spell_power()


func nova_damage() -> float:
	return NOVA_DAMAGE * (1.0 + 0.25 * GameState.rank("nova")) * GameState.spell_power()


func nova_radius() -> float:
	return NOVA_RADIUS + 0.4 * GameState.rank("nova")


func chain_damage() -> float:
	return CHAIN_DAMAGE * (1.0 + 0.2 * GameState.rank("chain")) * GameState.spell_power()


func chain_targets() -> int:
	return CHAIN_TARGETS + GameState.rank("chain") / 2


func chain_cooldown_total() -> float:
	return (CHAIN_COOLDOWN - 0.5 * GameState.rank("chain")) * GameState.cooldown_mult()


func nova_cooldown_total() -> float:
	return NOVA_COOLDOWN * GameState.cooldown_mult()


## New gear: keep the same share of health and mana, update the look.
func _on_gear_changed() -> void:
	var hp_share := health / max_health
	var mp_share := mana / max_mana
	max_health = GameState.max_health()
	max_mana = GameState.max_mana()
	if not _dead:
		health = max_health * hp_share
		mana = max_mana * mp_share
	health_changed.emit(health, max_health)
	mana_changed.emit(mana, max_mana)
	_apply_gear_look()


## Worn gear colours the witch: staff crystal, hat band and robe runes take the
## colour of the item's rarity.
func _apply_gear_look() -> void:
	var cols := {}
	for slot in ["staff", "hat", "robe"]:
		var item: Dictionary = GameState.equipped.get(slot, {})
		cols[slot] = Color("ff3df2") if item.is_empty() or int(item["rarity"]) == 0 else Loot.color(item)
	_rig.set_gear(cols["staff"], cols["hat"], cols["robe"])


func _on_level_up(_level: int) -> void:
	if _dead:
		return
	max_health = GameState.max_health()
	max_mana = GameState.max_mana()
	health = max_health
	mana = max_mana
	health_changed.emit(health, max_health)
	mana_changed.emit(mana, max_mana)
	_level_up_burst()


func _level_up_burst() -> void:
	var c := Color("ff9f1c")
	var at := global_position
	_rig.shot("chain")
	_rig.flare(c, 10.0)
	FX.circle(get_parent(), at + Vector3(0, 0.05, 0), 2.4, c, 1.8, Vector3.UP, 2.4)
	FX.wave(get_parent(), at, 1.6, 3.2, c, 0.9)
	FX.light(get_parent(), at + Vector3(0, 1.5, 0), c, 7.0, 9.0, 1.1)
	FX.burst(get_parent(), at + Vector3(0, 0.2, 0), c, {"count": 46, "life": 1.5, "speed": 5.0, "size": 0.16, "spread": 10.0, "radius": 1.0, "burst": 0.3})
	Sfx.play("levelup", 0.0)
	Music.duck(1.6)
