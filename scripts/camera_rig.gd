class_name CameraRig
extends Node3D
## The third-person camera. Five modes, picked in Settings or with the View button:
##   Smart    follows while exploring, then turns to frame the enemy you are fighting
##   Lock-on  always faces the nearest enemy; swipe to switch target
##   Follow   stays behind the witch and never looks at enemies
##   Overhead looks down from high up
##   Free     only moves when you drag it
## The Lock button holds one enemy in view in any mode.

signal lock_changed(target: Node3D)

enum { SMART, LOCK, FOLLOW, OVERHEAD, FREE }
const NAMES := ["Smart", "Lock-on", "Follow", "Overhead", "Free"]
const HINTS := [
	"Follows you, and turns to face enemies in a fight",
	"Always faces the nearest enemy. Swipe to switch target",
	"Stays behind you and ignores enemies",
	"Looks down from high above",
	"Only moves when you drag",
]

const FOV := 62.0
const HEIGHT := 1.65
const DISTANCE := 5.8
const OVERHEAD_DISTANCE := 11.0
const OVERHEAD_PITCH := -0.98
const REST_PITCH := -0.25
const FIGHT_PITCH := -0.31
const PITCH_MIN := -1.2
const PITCH_MAX := 0.25
const TOUCH_SPEED := Vector2(0.0052, 0.0034) # radians per pixel
const FIGHT_RANGE := 13.0
const LEAVE_RANGE := 17.0
const LOCK_RANGE := 22.0
const MANUAL_HOLD := 1.4 # seconds the camera stays where it was dragged
const SWIPE := 110.0 # pixels of swipe that switch the locked target
const BALL := 0.24 # the camera keeps this much room from walls

var player: CharacterBody3D
var camera: Camera3D
var yaw := 0.0
var pitch := REST_PITCH
## Enemy held in view by the Lock button or the Lock-on mode.
var locked: Node3D
## Enemy the Smart mode is framing.
var subject: Node3D

var _pos := Vector3.ZERO
var _spin := 0.0
var _len := DISTANCE
var _lift := 0.0
var _bias := Vector3.ZERO
var _reach := 0.0
var _hold := 0.0
var _wish_t := 0.0
var _swipe := 0.0
var _swipe_rest := 0.0
var _shake_t := 0.0
var _shape := SphereShape3D.new()
var _noise := FastNoiseLite.new()


func _init(p: CharacterBody3D = null) -> void:
	player = p


func _ready() -> void:
	top_level = true
	_shape.radius = BALL
	_noise.frequency = 1.0
	camera = Camera3D.new()
	camera.fov = FOV
	add_child(camera)
	camera.current = true
	snap()


func mode() -> int:
	return clampi(int(GameState.settings.get("camera", SMART)), 0, NAMES.size() - 1)


func cycle_mode() -> int:
	var m := (mode() + 1) % NAMES.size()
	GameState.set_setting("camera", m)
	set_lock(null)
	subject = null
	return m


## Jump straight to the witch, without gliding there (scene start, teleports).
func snap() -> void:
	_spin = 0.0
	_pos = player.global_position + Vector3(0, HEIGHT, 0)
	_place(0.0, 0.0, true)


# --- Turning by hand -----------------------------------------------------------

func rotate_by(delta_rad: Vector2) -> void:
	yaw = wrapf(yaw - delta_rad.x, -PI, PI)
	pitch = clampf(pitch - delta_rad.y, PITCH_MIN, PITCH_MAX)


func touch_drag(px: Vector2) -> void:
	var speed := float(GameState.settings["sensitivity"])
	if locked:
		# The camera is holding a target: a sideways swipe picks another one.
		pitch = clampf(pitch - px.y * TOUCH_SPEED.y * speed, PITCH_MIN, PITCH_MAX)
		_swipe += px.x
		if absf(_swipe) > SWIPE and _swipe_rest <= 0.0:
			_switch(signf(_swipe))
		return
	_hold = MANUAL_HOLD
	_spin = 0.0
	rotate_by(px * TOUCH_SPEED * speed)


func touch_end() -> void:
	_swipe = 0.0


# --- Targets -------------------------------------------------------------------

## The Lock button. Locks on, or lets go. In Lock-on mode it moves to the next enemy.
func press_lock() -> void:
	if mode() == LOCK and locked:
		_switch(1.0)
	elif locked:
		set_lock(null)
	else:
		set_lock(_nearest(LOCK_RANGE, true))


func set_lock(t: Node3D) -> void:
	if t == locked:
		return
	locked = t
	_swipe = 0.0
	lock_changed.emit(t)


static func _is_foe(t: Variant) -> bool:
	return is_instance_valid(t) and t is Node3D and t.is_inside_tree() and t.is_alive() and not (t.get("_awake") == false)


func _flat(t: Node3D) -> Vector3:
	var to := t.global_position - player.global_position
	to.y = 0.0
	return to


## Closest enemy, preferring what the camera already sees. Dummies only when asked for.
func _nearest(reach: float, dummies := false, skip: Node3D = null) -> Node3D:
	var best: Node3D = null
	var score := INF
	var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	for t in get_tree().get_nodes_in_group("targets"):
		if t == skip or not _is_foe(t):
			continue
		var real: bool = t.is_in_group("enemies")
		if not real and not dummies:
			continue
		var to := _flat(t)
		var d := to.length()
		if d > reach:
			continue
		var s := d - ahead.dot(to / maxf(d, 0.01)) * 3.0 + (0.0 if real else 100.0)
		if s < score:
			score = s
			best = t
	return best


## Next enemy to the right (+1) or left (-1) of the locked one.
func _switch(side: float) -> void:
	_swipe = 0.0
	_swipe_rest = 0.35
	if not locked:
		return
	var from := _flat(locked)
	var best: Node3D = null
	var turn := INF
	for t in get_tree().get_nodes_in_group("targets"):
		if t == locked or not _is_foe(t) or not (t.is_in_group("enemies") or not locked.is_in_group("enemies")):
			continue
		var to := _flat(t)
		if to.length() > LOCK_RANGE:
			continue
		# Turning right is a negative angle; always count round in the swipe's direction.
		var a := fposmod(-side * from.signed_angle_to(to, Vector3.UP), TAU)
		if a < turn:
			turn = a
			best = t
	if best:
		set_lock(best)


func _update_targets(delta: float) -> void:
	if locked and (not _is_foe(locked) or _flat(locked).length() > LOCK_RANGE + 3.0):
		var old: Variant = locked if is_instance_valid(locked) else null
		set_lock(_nearest(FIGHT_RANGE, false, old))
	if mode() == LOCK and not locked:
		set_lock(_nearest(FIGHT_RANGE))
	if mode() != SMART or locked:
		subject = null
		return
	if subject and (not _is_foe(subject) or _flat(subject).length() > LEAVE_RANGE):
		subject = null
	if subject == null:
		subject = _nearest(FIGHT_RANGE)
		_wish_t = 0.0
		return
	# Move on to the enemy she is actually aiming at, but not at every flicker.
	var wish: Node3D = player._current_target
	if wish != subject and _is_foe(wish) and wish.is_in_group("enemies") and _flat(wish).length() < FIGHT_RANGE:
		_wish_t += delta
		if _wish_t > 0.6:
			subject = wish
			_wish_t = 0.0
	else:
		_wish_t = 0.0


# --- Every frame ---------------------------------------------------------------

## Share of the way to go this frame. (Not named "ease": that is a built-in.)
static func glide(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


## `at` is where the witch is drawn, `input` is the move stick.
func follow(at: Vector3, input: Vector2, moving: bool, shake: float, kick: float, delta: float) -> void:
	delta = minf(delta, 0.05) # a slow frame must not become a sudden swing
	_hold = maxf(_hold - delta, 0.0)
	_swipe_rest = maxf(_swipe_rest - delta, 0.0)
	_update_targets(delta)
	_auto_turn(input, moving, delta)

	var goal := at + Vector3(0, HEIGHT, 0)
	if goal.distance_to(_pos) > 5.0:
		_pos = goal
	else:
		var k := glide(16.0, delta)
		_pos.x = lerpf(_pos.x, goal.x, k)
		_pos.z = lerpf(_pos.z, goal.z, k)
		_pos.y = lerpf(_pos.y, goal.y, glide(9.0, delta))
	_place(shake, kick, false, delta)


func _auto_turn(input: Vector2, moving: bool, delta: float) -> void:
	var rate := 0.0
	var foe := locked if locked else subject
	var m := mode()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not locked:
		_spin = 0.0
		return
	if foe:
		var to := _flat(foe)
		var off := angle_difference(yaw, atan2(-to.x, -to.z))
		var near := clampf((to.length() - 0.9) / 2.5, 0.12, 1.0)
		if locked:
			rate = clampf(off * 5.0, -3.6, 3.6) * near
		elif _hold <= 0.0:
			# Leave a relaxed zone in the middle, so the view isn't always moving.
			var past := signf(off) * maxf(absf(off) - 0.24, 0.0)
			rate = clampf(past * 3.0, -2.4, 2.4) * near
			# Running away from a fight: don't spin round under the thumb.
			if moving and input.y < -0.3 and absf(off) > 1.3:
				rate = -input.x * 1.5
		if _hold <= 0.0:
			pitch = lerpf(pitch, OVERHEAD_PITCH if m == OVERHEAD else FIGHT_PITCH, glide(1.6, delta))
	elif _hold <= 0.0:
		if moving and m in [SMART, LOCK, FOLLOW]:
			# Steering: running sideways turns the view the same way, in a steady curve.
			rate = -input.x * (2.3 if m == FOLLOW else 1.5)
			pitch = lerpf(pitch, REST_PITCH, glide(0.8, delta))
	if m == OVERHEAD:
		pitch = lerpf(pitch, OVERHEAD_PITCH, glide(5.0, delta))
	_spin = lerpf(_spin, rate, glide(9.0, delta))
	yaw = wrapf(yaw + _spin * delta, -PI, PI)


func _place(shake: float, kick: float, at_once: bool, delta := 0.0) -> void:
	var foe := locked if locked else subject
	var m := mode()
	# In a fight, look a little past the witch towards the enemy, and step back
	# far enough to keep both in the picture.
	var bias := Vector3.ZERO
	var back := 0.0
	if foe and is_instance_valid(foe) and foe.is_inside_tree():
		var to := _flat(foe)
		if m != OVERHEAD:
			bias = to.limit_length(9.0) * 0.16 + Basis(Vector3.UP, yaw) * Vector3(0.5, 0, 0)
		back = clampf(to.length() * 0.12, 0.0, 1.5)
		if foe.has_signal("phase_changed"):
			back += 1.6 # the boss is tall
	_bias = bias if at_once else _bias.lerp(bias, glide(3.0, delta))
	_reach = back if at_once else lerpf(_reach, back, glide(2.0, delta))
	var want := (OVERHEAD_DISTANCE if m == OVERHEAD else DISTANCE) * float(GameState.settings.get("camera_distance", 1.0)) + _reach

	var skip := _see_through()
	var focus := _pos + _bias * _room(_pos, _bias, skip)
	# With a wall close behind, rise and look down instead of pressing into her back.
	var free := _room(focus, _back(pitch) * want, skip)
	var lift := clampf((0.75 - free) / 0.6, 0.0, 1.0)
	_lift = lift if at_once else lerpf(_lift, lift, glide(4.0, delta))
	var p := lerpf(pitch, minf(pitch, -1.0), _lift)
	var room := maxf(want * _room(focus, _back(p) * want, skip), 0.6)
	# Come in fast so walls never hide her, go back out slowly so posts don't make it pump.
	_len = room if at_once else lerpf(_len, room, glide(18.0 if room < _len else 2.5, delta))
	global_transform = Transform3D(Basis.from_euler(Vector3(p, yaw, 0)), focus)
	camera.position = Vector3(0, 0, _len)
	if player.model:
		player.model.visible = _len > 1.0

	_shake_t += delta * 22.0
	var amp := shake * 0.32 if GameState.settings.get("shake", true) else 0.0
	camera.h_offset = _noise.get_noise_2d(_shake_t, 0.0) * amp * 2.0
	camera.v_offset = _noise.get_noise_2d(0.0, _shake_t) * amp * 2.0
	camera.fov = FOV + (kick * kick * 4.0 if GameState.settings.get("shake", true) else 0.0)


func _back(p: float) -> Vector3:
	return Basis.from_euler(Vector3(p, yaw, 0)) * Vector3.BACK


## Creatures and the village's invisible fence never push the camera.
func _see_through() -> Array[RID]:
	var out: Array[RID] = [player.get_rid()]
	for g in ["targets", "camera_ignores"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is CollisionObject3D:
				out.append(n.get_rid())
	return out


## Share (0..1) of a move that is clear of walls.
func _room(from: Vector3, move: Vector3, skip: Array[RID]) -> float:
	if move.length_squared() < 0.0001:
		return 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = move
	q.exclude = skip
	return get_world_3d().direct_space_state.cast_motion(q)[0]
