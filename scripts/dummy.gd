extends StaticBody3D
## Training dummy: takes damage, shows floating numbers, falls over and respawns.

const COL_STRAW := Color("d8a868")
const COL_HIT := Color("ffffff")
const RESPAWN_TIME := 3.0

var max_health := 100.0
var health := 100.0
var _visual: Node3D
var _body_mat: StandardMaterial3D
var _hp_label: Label3D
var _collision: CollisionShape3D


func _ready() -> void:
	add_to_group("targets")
	_collision = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.9
	_collision.shape = cap
	_collision.position.y = 0.95
	add_child(_collision)

	_visual = Node3D.new()
	add_child(_visual)
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.09
	pm.height = 1.0
	post.mesh = pm
	post.position.y = 0.5
	post.material_override = Kit.pbr("log", Color(0.9, 0.75, 0.9), 1.0)
	_visual.add_child(post)

	_body_mat = Kit.pbr("cloth", COL_STRAW, 2.0).duplicate()
	var body := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.38
	bm.height = 1.0
	body.mesh = bm
	body.position.y = 1.15
	body.material_override = _body_mat
	_visual.add_child(body)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.26
	hm.height = 0.52
	head.mesh = hm
	head.position.y = 1.85
	head.material_override = _body_mat
	_visual.add_child(head)

	var arms := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.06
	am.bottom_radius = 0.06
	am.height = 1.3
	arms.mesh = am
	arms.rotation.z = PI / 2.0
	arms.position.y = 1.35
	arms.material_override = Kit.pbr("log", Color(0.9, 0.75, 0.9), 1.0)
	_visual.add_child(arms)

	_hp_label = Label3D.new()
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.position.y = 2.4
	_hp_label.font_size = 48
	_hp_label.outline_size = 12
	_hp_label.pixel_size = 0.006
	_visual.add_child(_hp_label)
	_update_label()


func is_alive() -> bool:
	return health > 0.0


func take_damage(amount: float) -> void:
	if not is_alive():
		return
	health = maxf(health - amount, 0.0)
	_update_label()
	_float_number(amount)

	_body_mat.albedo_color = COL_HIT
	create_tween().tween_property(_body_mat, "albedo_color", COL_STRAW, 0.25)
	if health <= 0.0:
		_fall()
		return
	var tw := create_tween()
	tw.tween_property(_visual, "rotation:x", -0.25, 0.06)
	tw.tween_property(_visual, "rotation:x", 0.0, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _fall() -> void:
	_collision.set_deferred("disabled", true)
	_hp_label.visible = false
	var tw := create_tween()
	tw.tween_property(_visual, "rotation:x", -PI / 2.0, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(RESPAWN_TIME)
	tw.tween_property(_visual, "scale", Vector3.ZERO, 0.2)
	tw.tween_callback(_respawn)


func _respawn() -> void:
	health = max_health
	_visual.rotation = Vector3.ZERO
	_collision.disabled = false
	_hp_label.visible = true
	_update_label()
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_label() -> void:
	_hp_label.text = "%d / %d" % [health, max_health]


func _float_number(amount: float) -> void:
	var label := Label3D.new()
	label.text = str(int(amount))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 72
	label.outline_size = 16
	label.pixel_size = 0.006
	label.modulate = Color("ff3df2")
	label.no_depth_test = true
	add_child(label)
	label.position = Vector3(randf_range(-0.3, 0.3), 2.2, 0)
	var tw := label.create_tween().set_parallel(true)
	tw.tween_property(label, "position:y", 3.2, 0.7)
	tw.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.2)
	tw.chain().tween_callback(label.queue_free)
