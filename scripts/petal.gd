extends Area3D
## Moonpetal: a glowing flower found in every region. Walk into it to pick it.

const COL_PETAL := Color("e6dcff")
const COL_CORE := Color("3de1ff")
var _t := 0.0
var _head: Node3D


func _ready() -> void:
	add_to_group("petal")
	scale = Vector3.ONE * 1.7
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.9
	col.shape = s
	col.position.y = 0.5
	add_child(col)
	var stem := MeshInstance3D.new()
	stem.mesh = Models.cyl(0.03, 0.04, 0.5, 5)
	stem.position.y = 0.25
	stem.material_override = Kit.plain(0.6, 0.0, Color("1f5a4a"))
	add_child(stem)
	_head = Node3D.new()
	_head.position.y = 0.55
	add_child(_head)
	var petal_mat := Kit.crystal(COL_PETAL, 1.4)
	for ring in 2:
		for i in 6:
			var turn := Node3D.new()
			turn.rotation.y = TAU * (i + 0.5 * ring) / 6.0
			_head.add_child(turn)
			var p := MeshInstance3D.new()
			p.mesh = Models.sphere(0.1, -1, 10)
			p.scale = Vector3(0.62, 0.16, 1.5)
			p.rotation.x = -0.35 - 0.55 * ring
			p.position = Vector3(0, 0.05 + 0.05 * ring, 0.15 - 0.05 * ring)
			p.material_override = petal_mat
			turn.add_child(p)
	add_child(FX.aura(Vector3(0, 0.6, 0), COL_CORE, 8, 0.25, 0.06, 0.4))
	var core := MeshInstance3D.new()
	core.mesh = Models.sphere(0.07, -1, 8)
	core.material_override = Kit.glow(COL_CORE, 3.0)
	_head.add_child(core)
	var light := OmniLight3D.new()
	light.light_color = COL_PETAL
	light.light_energy = 1.4
	light.omni_range = 3.0
	light.position.y = 0.7
	add_child(light)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	_head.rotation.y = _t * 0.8
	_head.position.y = 0.55 + sin(_t * 2.0) * 0.05


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		GameState.add_petal()
		Sfx.play("petal", 0.04)
		queue_free()
