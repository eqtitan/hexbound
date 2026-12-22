extends "res://scripts/enemy.gd"
## Brute: a slow, tanky rune-golem. It raises both fists, a glowing circle marks
## the ground, and then it slams everything inside. Dodge out of the circle.

const SLAM_RADIUS := 3.2
const COL_WARN := Color("ff4f7a")

var _warn_ring: MeshInstance3D
var _warn_mat: ShaderMaterial


func _init() -> void:
	kind = "brute"
	die_sound = "brute_die"
	max_health = 220.0
	speed = 2.3
	damage = 25.0
	attack_range = 2.6
	windup = 1.0
	attack_cooldown = 2.2
	orb_drop_chance = 0.6
	loot_chance = 0.45
	gold_min = 8
	gold_max = 15
	score_value = 40
	collision_radius = 0.8
	collision_height = 2.4


func _build_model() -> void:
	_eye_color = pal.get("rune", Color("3de1ff"))
	_rig = Creatures.brute(_eye_color)
	_model.add_child(_rig)
	_eye_mat = _rig.surface("Eyes").get_active_material(0)
	_rig.play("idle")
	_warn_ring = FX.circle_mesh(SLAM_RADIUS, COL_WARN, 2.0)
	_warn_mat = _warn_ring.material_override
	_warn_ring.position.y = 0.06
	_warn_ring.visible = false
	add_child(_warn_ring)


func _animate(_delta: float, moving: float) -> void:
	if _attack_timer > 0.0 or _rig.busy():
		return
	_rig.play("run" if moving > 0.0 else "idle", 0.25, 0.8 * moving if moving > 0.0 else 0.8)


func _start_windup() -> void:
	_attack_timer = windup
	_glare(true)
	_rig.play("slam", 0.15, 0.84 / windup)
	Sfx.play_at("brute_wake", global_position)
	_warn_ring.visible = true
	_warn_ring.rotation.y = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v): _warn_mat.set_shader_parameter("reveal", v), 0.1, 1.0, windup * 0.85)
	tw.tween_property(_warn_ring, "rotation:y", 0.7, windup)


func _strike(_dist: float) -> void:
	_cooldown = attack_cooldown
	_warn_ring.visible = false
	_glare(false)
	Sfx.play_at("slam", global_position)
	_shockwave()
	if _target.has_method("feel"):
		_target.feel(global_position, 0.45)
	var d := Vector2(_target.global_position.x - global_position.x, _target.global_position.z - global_position.z).length()
	if d <= SLAM_RADIUS + 0.3:
		_target.take_damage(damage)
		if chill_on_hit > 0.0:
			_target.chill(chill_on_hit)


## Stone does not flinch.
func _flinch() -> void:
	pass


func _shockwave() -> void:
	var at := global_position
	var w := get_parent()
	FX.wave(w, at, SLAM_RADIUS, 1.2, _eye_color, 0.4)
	FX.light(w, at + Vector3(0, 0.8, 0), _eye_color, 6.0, 8.0, 0.4)
	FX.burst(w, at + Vector3(0, 0.2, 0), Color(0.45, 0.38, 0.5, 0.55), {"count": 16, "life": 1.0, "speed": 4.0, "size": 1.6, "tex": "p_smoke", "radius": 1.2, "ring": true, "damping": 3.0})
	FX.burst(w, at + Vector3(0, 0.2, 0), _eye_color, {"count": 24, "life": 0.7, "speed": 9.0, "size": 0.16, "spread": 60.0, "gravity": -14.0, "radius": 1.0})


func _die() -> void:
	_warn_ring.visible = false
	super._die()
