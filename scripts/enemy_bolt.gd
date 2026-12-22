extends Area3D
## A slow, glowing orb thrown by the Hollow Warlock. Easy to see, meant to be dodged.

var color := Color("ff9f1c")
## Seconds of chill applied to the witch on hit (ice bolts).
var chill := 0.0
var direction := Vector3.FORWARD
var speed := 9.0
var damage := 12.0
var lifetime := 3.0
var _done := false


func _ready() -> void:
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.35
	col.shape = s
	add_child(col)
	add_child(FX.bolt(color, color.lerp(Color.WHITE, 0.4), 0.17))
	add_child(FX.trail(color, 0.55, 16))
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _done:
		return
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		_pop()


func _on_body_entered(body: Node) -> void:
	if _done or body.is_in_group("enemies"):
		return
	if body.is_in_group("player"):
		body.take_damage(damage)
		if chill > 0.0 and body.has_method("chill"):
			body.chill(chill)
	_pop()


func _pop() -> void:
	_done = true
	set_deferred("monitoring", false)
	FX.impact(get_parent(), global_position, color, 0.6)
	FX.let_go(self)
