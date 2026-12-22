extends "res://scripts/enemy.gd"
## Wisp: a floating flame spirit. It hangs back at range, flares up, and throws
## a bolt at the witch. Close the gap or dodge sideways. Region palettes recolour
## it (ice wisps in Frostspire chill on hit).

const BoltScript := preload("res://scripts/enemy_bolt.gd")

var bolt_color := Color("ff9f1c")
var _body: Node3D
var _core_mat: ShaderMaterial
var _cage: Node3D


func _init() -> void:
	kind = "wisp"
	die_sound = "wisp_die"
	max_health = 40.0
	speed = 3.0
	damage = 11.0
	attack_range = 9.0
	keep_away = 5.0
	windup = 0.7
	attack_cooldown = 2.4
	orb_drop_chance = 0.2
	loot_chance = 0.18
	gold_min = 4
	gold_max = 8
	score_value = 20
	collision_radius = 0.4
	collision_height = 1.6


## A burning crystal heart inside a cage of drifting stone shards.
func _build_model() -> void:
	bolt_color = pal.get("flame", bolt_color)
	var core: Color = pal.get("core", Color("ff9f1c"))
	_eye_color = core
	_body = Node3D.new()
	_body.name = "Body"
	_body.position.y = 1.2
	_model.add_child(_body)
	_core_mat = Kit.crystal(core, 2.6)
	var heart := MeshInstance3D.new()
	heart.mesh = World._crystal_mesh(1)
	heart.material_override = _core_mat
	heart.scale = Vector3.ONE * 0.42
	heart.position.y = -0.25
	_body.add_child(heart)
	_cage = Node3D.new()
	_body.add_child(_cage)
	var stones := Kit.meshes("rockb")
	for i in 6:
		var a := TAU * i / 6.0
		var shard := MeshInstance3D.new()
		shard.mesh = stones[i]
		shard.material_override = Creatures._stone("rockb", bolt_color)
		shard.scale = Vector3(0.10, 0.24, 0.10)
		shard.position = Vector3(cos(a) * 0.5, -0.12 + 0.16 * (i % 2), sin(a) * 0.5)
		shard.rotation = Vector3(0.3, a, 0.25)
		_cage.add_child(shard)
	_eye_mat = Creatures._eyes(COL_EYE_ANGRY, 4.0)
	for x in [-0.1, 0.1]:
		var eye := MeshInstance3D.new()
		eye.mesh = Models.sphere(0.045, 0.06, 8)
		eye.material_override = _eye_mat
		eye.position = Vector3(x, 0.12, 0.26)
		_body.add_child(eye)
	_body.add_child(World.fire(Vector3(0, 0.05, 0), bolt_color, 0.34))
	var l := OmniLight3D.new()
	l.light_color = bolt_color
	l.light_energy = 1.8
	l.omni_range = 5.0
	_body.add_child(l)


func _animate(delta: float, moving: float) -> void:
	_anim_t += delta * (3.0 + 3.0 * moving)
	_body.position.y = 1.2 + sin(_anim_t) * 0.15
	_cage.rotation.y += delta * (1.2 + (6.0 if _attack_timer > 0.0 else 0.0))


func _start_windup() -> void:
	_attack_timer = windup
	_core_mat.set_shader_parameter("energy", 6.0)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3(1.4, 1.4, 1.4), windup)


func _strike(_dist: float) -> void:
	_cooldown = attack_cooldown
	_core_mat.set_shader_parameter("energy", 2.6)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3.ONE, 0.15)
	Sfx.play_at("orb", global_position)
	var origin := global_position + Vector3(0, 1.2, 0)
	var aim := _target.global_position + Vector3(0, 1.0, 0) - origin
	var bolt: Area3D = BoltScript.new()
	bolt.direction = aim.normalized()
	bolt.speed = 11.0
	bolt.damage = damage
	bolt.color = bolt_color
	bolt.chill = chill_on_hit
	get_parent().add_child(bolt)
	bolt.global_position = origin + bolt.direction * 0.6


func _flinch() -> void:
	pass


func _death_scene() -> void:
	FX.impact(get_parent(), global_position + Vector3(0, 1.2, 0), bolt_color, 1.2)
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3.ONE * 0.05, 0.18).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
