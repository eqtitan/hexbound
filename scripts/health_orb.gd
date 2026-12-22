extends Area3D
## Health orb dropped by enemies. Floats, then heals the witch on touch.

const COL_ORB := Color("ff4f7a")
var heal := 15.0
var lifetime := 12.0
var _t := 0.0
var _mesh: MeshInstance3D


func _ready() -> void:
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.6
	col.shape = s
	add_child(col)
	_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.26
	_mesh.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = COL_ORB
	m.emission_enabled = true
	m.emission = COL_ORB
	m.emission_energy_multiplier = 2.5
	_mesh.material_override = m
	add_child(_mesh)
	add_child(FX.aura(Vector3.ZERO, COL_ORB, 10, 0.25, 0.14, 0.8))
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	_mesh.position.y = sin(_t * 3.0) * 0.12
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("heal"):
		body.heal(heal)
		Sfx.play("orb_heal")
		queue_free()
