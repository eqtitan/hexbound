extends Node3D
## A glowing rune circle on the ground that erupts after a short warning.

var color := Color("ff9f1c")
var chill := 0.0
var radius := 2.2
var delay := 1.2
var damage := 20.0
var _mat: ShaderMaterial


func _ready() -> void:
	var disc := FX.circle_mesh(radius, color, 2.2)
	_mat = disc.material_override
	disc.position.y = 0.06
	add_child(disc)
	add_child(FX.aura(Vector3(0, 0.2, 0), color, 14, radius * 0.7, 0.12, 1.6))
	_warn.call_deferred()
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v): _mat.set_shader_parameter("reveal", v), 0.05, 1.0, delay * 0.8)
	tw.tween_property(disc, "rotation:y", 1.2, delay)
	tw.chain().tween_callback(_erupt)


## Deferred, because the boss places the circle after adding it.
func _warn() -> void:
	Sfx.play_at("rune_warn", global_position)


func _erupt() -> void:
	Sfx.play_at("erupt", global_position)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.is_alive():
		var d := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
		if d <= radius:
			player.take_damage(damage)
			if chill > 0.0:
				player.chill(chill)
	FX.wave(get_parent(), global_position, radius, 4.5, color, 0.6)
	FX.light(get_parent(), global_position + Vector3(0, 1.0, 0), color, 8.0, 9.0, 0.5)
	FX.burst(get_parent(), global_position + Vector3(0, 0.2, 0), color, {"count": 30, "life": 0.8, "speed": 11.0, "size": 0.2, "stretch": true, "spread": 14.0, "radius": radius * 0.6, "gravity": -10.0})
	if player and player.has_method("feel"):
		player.feel(global_position, 0.25)
	var tw := create_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("color", Color(color, v)), 1.0, 0.0, 0.4)
	tw.tween_callback(queue_free)
