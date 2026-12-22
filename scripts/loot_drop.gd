class_name LootDrop
extends Area3D
## A drop on the ground: gold coins or a piece of gear. Pops out of the enemy,
## floats, drifts to the witch when she is close, and is collected on touch.

const MAGNET_RANGE := 3.0
const MAGNET_SPEED := 9.0

## Set one of these before adding to the tree.
var gold := 0
var item: Dictionary = {}

var lifetime := 45.0
var _t := 0.0
var _vis: Node3D
var _beam: MeshInstance3D
var _player: Node3D
var _vel := Vector3.ZERO
var _landed := false
var _taken := false


func _ready() -> void:
	add_to_group("loot")
	monitoring = true
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.7
	col.shape = s
	add_child(col)
	_vis = Node3D.new()
	add_child(_vis)
	if item.is_empty():
		_build_gold()
	else:
		_build_item()
	body_entered.connect(_on_body_entered)
	# Pop out in a little arc.
	var a := randf() * TAU
	_vel = Vector3(cos(a) * 2.0, 4.5, sin(a) * 2.0)


func _build_gold() -> void:
	var mat := Kit.pbr("metal", Color(1.9, 1.25, 0.45), 1.0, false, 0.45, 1.0)
	for i in clampi(gold / 4 + 1, 1, 4):
		var coin := MeshInstance3D.new()
		coin.mesh = Models.cyl(0.13, 0.13, 0.04, 10)
		coin.material_override = mat
		coin.position = Vector3(randf_range(-0.12, 0.12), i * 0.05, randf_range(-0.12, 0.12))
		coin.rotation = Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
		_vis.add_child(coin)
	lifetime = 30.0


func _build_item() -> void:
	var c := Loot.color(item)
	var gem := MeshInstance3D.new()
	gem.mesh = World._crystal_mesh(int(item["rarity"]) % 3)
	gem.material_override = Kit.crystal(c, 2.2)
	gem.scale = Vector3.ONE * 0.4
	gem.position.y = -0.1
	_vis.add_child(gem)
	add_child(FX.aura(Vector3.ZERO, c, 10, 0.3, 0.12, 0.8))
	# Rare and legendary drops get a light pillar so they are easy to spot.
	if int(item["rarity"]) >= 2:
		_beam = MeshInstance3D.new()
		_beam.mesh = Models.cyl(0.06, 0.12, 6.0, 8)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(c, 0.35)
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_beam.material_override = m
		_beam.position.y = 3.0
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_beam)
	lifetime = 120.0


func _physics_process(delta: float) -> void:
	_t += delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if not _landed:
		_vel.y -= 14.0 * delta
		global_position += _vel * delta
		if global_position.y <= 0.45 and _vel.y < 0.0:
			global_position.y = 0.45
			_landed = true
			if not item.is_empty() and int(item["rarity"]) >= 2:
				Sfx.play_at("drop", global_position)
		return
	_vis.rotation.y += delta * 2.0
	_vis.position.y = sin(_t * 3.0) * 0.08
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _player and _player.is_alive():
		var to := _player.global_position + Vector3(0, 0.6, 0) - global_position
		if to.length() < MAGNET_RANGE:
			global_position += to.normalized() * minf(MAGNET_SPEED * delta, to.length())
			if to.length() < 0.6:
				_collect()


func _on_body_entered(body: Node) -> void:
	if _landed and body.is_in_group("player"):
		_collect()


func _collect() -> void:
	if _taken:
		return
	_taken = true
	if item.is_empty():
		GameState.add_gold(gold)
	else:
		GameState.add_item(item)
	if item.is_empty():
		Sfx.play("coin")
	else:
		Sfx.play(["loot", "loot", "loot_rare", "loot_legend"][clampi(int(item["rarity"]), 0, 3)], 0.02)
	queue_free()


## Spill drops around a point: used by enemies and the boss.
static func spill(parent: Node, at: Vector3, gold_amount: int, items: Array) -> void:
	if gold_amount > 0:
		var g := LootDrop.new()
		g.gold = gold_amount
		parent.add_child(g)
		g.global_position = at + Vector3(0, 0.8, 0)
	for it in items:
		var d := LootDrop.new()
		d.item = it
		parent.add_child(d)
		d.global_position = at + Vector3(0, 0.9, 0)
