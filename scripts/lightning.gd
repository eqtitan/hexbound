extends MeshInstance3D
## A branching, flickering lightning bolt drawn as camera-facing ribbons.

var from := Vector3.ZERO
var to := Vector3.ZERO
var color := Color("ff3df2")
const LIFE := 0.42
var _t := 0.0
var _next := 0.0
var _im := ImmediateMesh.new()
static var _mat: StandardMaterial3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
	material_override = _mat
	_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	_next -= delta
	if _next <= 0.0:
		_next = 0.045
		_redraw()


func _path(a: Vector3, b: Vector3, rough: float) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	for k in 4:
		var out := PackedVector3Array()
		for i in pts.size() - 1:
			out.append(pts[i])
			out.append((pts[i] + pts[i + 1]) * 0.5 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * rough)
		out.append(pts[-1])
		pts = out
		rough *= 0.52
	return pts


func _redraw() -> void:
	_im.clear_surfaces()
	var fade := 1.0 - _t / LIFE
	var main := _path(from, to, from.distance_to(to) * 0.09)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(main, 0.26, Color(color, 0.28 * fade))
	_ribbon(main, 0.10, Color(color, 0.9 * fade))
	_ribbon(main, 0.035, Color(1, 0.95, 1, fade))
	for i in 4:
		var s := main[randi_range(2, main.size() - 3)]
		var side := (to - from).normalized() * randf_range(0.3, 1.0) + Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1))
		var br := _path(s, s + side * randf_range(0.5, 1.3), 0.14)
		_ribbon(br, 0.07, Color(color, 0.55 * fade), true)
		_ribbon(br, 0.02, Color(1, 0.95, 1, 0.8 * fade), true)
	_im.surface_end()


func _ribbon(p: PackedVector3Array, w: float, c: Color, taper := false) -> void:
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3(0, 5, 5)
	for i in p.size() - 1:
		var d := p[i + 1] - p[i]
		var s := d.cross(eye - p[i]).normalized()
		var w0 := w * (1.0 - float(i) / p.size() if taper else 1.0) * 0.5
		var w1 := w * (1.0 - float(i + 1) / p.size() if taper else 1.0) * 0.5
		var q := [p[i] - s * w0, p[i] + s * w0, p[i + 1] + s * w1, p[i + 1] - s * w1]
		_im.surface_set_color(c)
		for k in [0, 1, 2, 0, 2, 3]:
			_im.surface_add_vertex(q[k])
