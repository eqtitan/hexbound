extends Area3D
## Firebolt projectile (Neon Arcane: a magenta hex-bolt): flies straight, damages the first thing it hits, then bursts.

const COL_FIRE := Color("ff3df2")
const COL_CORE := Color("ffe0fb")

var direction := Vector3.FORWARD
var speed := 24.0
var damage := 25.0
var lifetime := 1.6
var caster: Node = null
var _done := false


func _ready() -> void:
	monitoring = true
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	col.shape = sphere
	add_child(col)

	add_child(FX.bolt(COL_FIRE, COL_CORE, 0.15))
	add_child(FX.trail(COL_FIRE, 0.5, 26))

	var light := OmniLight3D.new()
	light.light_color = COL_FIRE
	light.light_energy = 3.5
	light.omni_range = 6.0
	add_child(light)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _done:
		return
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		_burst()


func _on_body_entered(body: Node) -> void:
	if _done or body == caster:
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
	_burst()


func _burst() -> void:
	_done = true
	set_deferred("monitoring", false)
	FX.impact(get_parent(), global_position, COL_FIRE, 1.0)
	Sfx.play_at("burst", global_position)
	if caster and is_instance_valid(caster) and caster.has_method("feel"):
		caster.feel(global_position, 0.10)
	FX.let_go(self)
