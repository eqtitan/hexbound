class_name VillagerRig
extends Rig
## One of the people of Hexhaven. Each has a face, hair and clothes of their own.
## They blink, look at the witch when she is near, and their lips move while they talk.

const LOOKS := {
	"morwen": {"robe": Color("23265c"), "robe_sheen": Color("7fd8ff"), "mantle": Color("110f2e"), "mantle_sheen": Color("6f7dff"), "lining": Color("20306e"),
		"trim": Color("3de1ff"), "gem": Color("3de1ff"), "potion": Color("6f7dff"), "scale": 1.03, "pitch": 0.94},
	"pip": {"robe": Color("1c5a36"), "robe_sheen": Color("9dff8a"), "mantle": Color("6a3a14"), "mantle_sheen": Color("7dffa0"), "lining": Color("8a4a16"),
		"trim": Color("ff9f1c"), "gem": Color("ff9f1c"), "potion": Color("58ff9a"), "scale": 0.80, "pitch": 1.25},
	"mirelle": {"robe": Color("431252"), "robe_sheen": Color("ff6df2"), "mantle": Color("5e1430"), "mantle_sheen": Color("ffb060"), "lining": Color("7a3a10"),
		"trim": Color("ffb040"), "gem": Color("ff3d7a"), "potion": Color("ff3df2"), "scale": 1.0, "pitch": 1.0},
}
const GESTURES := ["greet", "yes"]

var who := ""
var look_target: Node3D
var _face: MeshInstance3D
var _eyes: ShaderMaterial
var _talk := 0.0
var _blink_in := 1.5
var _blink := 0.0
var _gaze := Vector2.ZERO
var _t := 0.0
var _head := -1
var _neck: LookAtModifier3D
var _focus: Node3D


static func create(id: String) -> VillagerRig:
	var r := VillagerRig.new()
	r._build(id)
	return r


func _build(id: String) -> void:
	who = id
	var look: Dictionary = LOOKS[id]
	body = Kit.scene(id)
	body.name = "Body"
	body.scale = Vector3.ONE * float(look["scale"])
	add_child(body)
	var hair := Kit.shader("hair")
	hair.set_shader_parameter("strands", Kit.tex("hair.png"))
	hair.set_shader_parameter("tip_glow", 0.0)
	_eyes = Kit.shader("eye")
	_eyes.set_shader_parameter("eye_tex", Kit.tex("eye_%s.png" % id))
	var trim := Kit.runes(look["trim"])
	Kit.dress(body, {
		"Face": _skin(id), "Lash": _lash(), "Teeth": Kit.plain(0.35), "Eyeball": _eyes, "Skin": Kit.skin(), "Hair": hair,
		"Leather": Kit.pbr("leather", Color(1.7, 1.7, 1.7), 0.8, true, 0.75), "Gold": Kit.gold(), "Paper": Kit.plain(0.9),
		"Gem": Kit.crystal(look["gem"], 1.8), "Potion": Kit.crystal(look["potion"], 1.2), "RuneTrim": trim, "Band": Kit.runes(look["trim"], false, 1.4),
		"Robe": Kit.cloth(look["robe"], look["robe_sheen"].darkened(0.55)), "Mantle": Kit.cloth(look["mantle"], look["mantle_sheen"].darkened(0.55)), "Lining": Kit.cloth(look["lining"], look["trim"].darkened(0.6)),
		"Felt": Kit.pbr("cloth", Color(1.6, 1.6, 1.7), 2.2, true, 1.0, 0.0, false, 1.3), "Feather": _feather(look["trim"]),
		"Shawl": _pattern("shawl.png", Vector2(1.5, 1.5)), "Scarf": _pattern("scarf.png", Vector2.ONE),
	})
	anim = body.find_child("AnimationPlayer", true, false)
	skeleton = body.find_child("Skeleton3D", true, false)
	_head = skeleton.find_bone("head")
	_face = surface("Face")
	for l in ["idle", "talk", "listen"]:
		anim.get_animation(l).loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(func(_c): play("talk" if _talk > 0.0 else "idle", 0.4))
	_focus = Node3D.new()
	add_child(_focus)
	_focus.position = Vector3(0, 1.6, 3)
	_neck = LookAtModifier3D.new()
	_neck.bone_name = "head"
	_neck.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
	_neck.primary_rotation_axis = Vector3.AXIS_Y
	_neck.use_secondary_rotation = true
	_neck.use_angle_limitation = true
	_neck.symmetry_limitation = true
	_neck.primary_limit_angle = deg_to_rad(110.0)
	_neck.secondary_limit_angle = deg_to_rad(50.0)
	_neck.influence = 0.75
	skeleton.add_child(_neck)
	_neck.target_node = _neck.get_path_to(_focus)
	play("idle")
	anim.seek(randf() * 2.0)


static func _skin(id: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Kit.tex(id + "_a.jpg")
	m.albedo_color = Color(0.92, 0.88, 0.84) if id == "mirelle" else (Color(0.88, 0.78, 0.74) if id == "morwen" else Color(0.80, 0.66, 0.60)) # moonlight is cold and bright
	m.normal_enabled = true
	m.normal_texture = Kit.tex(id + "_n.jpg")
	m.normal_scale = 0.8
	m.roughness = 0.52
	m.metallic_specular = 0.42
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.7
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func _lash() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Kit.tex("lash.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	return m


static func _feather(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Kit.tex("hair.png")
	m.albedo_color = c * 1.5
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _pattern(file: String, uv: Vector2) -> ShaderMaterial:
	var m := Kit.shader("pattern_cloth")
	m.set_shader_parameter("pattern", Kit.tex(file))
	m.set_shader_parameter("normal_tex", Kit.tex("cloth_n.jpg"))
	m.set_shader_parameter("uv_scale", uv)
	return m


## Talks for so many seconds: gestures, and the mouth moves.
func say(seconds: float) -> void:
	_talk = maxf(seconds, 0.6)
	play("talk", 0.35)


func hush() -> void:
	_talk = 0.0


func gesture(clip: String) -> void:
	play(clip, 0.3)


## Where a camera should look to see the face.
func face_point() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(_head) * Vector3(0, 0.085, 0.03)


func expression(shape: String) -> float:
	return _face.get("blend_shapes/" + shape)


func _express(shape: String, amount: float) -> void:
	_face.set("blend_shapes/" + shape, amount)


func _process(delta: float) -> void:
	_t += delta
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = randf_range(2.0, 5.5)
		_blink = 1.0
	_blink = maxf(_blink - delta * 5.5, 0.0)
	_express("blink", clampf(sin(_blink * PI) * 1.15, 0.0, 1.0))
	var mouth := 0.0
	if _talk > 0.0:
		_talk -= delta
		# Syllables of uneven length, with short pauses between phrases.
		var beat := absf(sin(_t * 9.0)) * (0.55 + 0.45 * sin(_t * 3.7 + 1.0))
		mouth = beat * smoothstep(-0.75, -0.35, sin(_t * 1.6))
		if _talk <= 0.0 and _now == "talk":
			play("listen", 0.5)
	_express("open", lerpf(expression("open"), mouth * 0.62, minf(1.0, delta * 18.0)))
	_express("smile", lerpf(expression("smile"), 0.35 + 0.25 * sin(_t * 0.6), delta * 2.0))
	_express("brows", lerpf(expression("brows"), maxf(0.0, sin(_t * 1.3) * (0.7 if _talk > 0.0 else 0.25)), delta * 4.0))
	_look(delta)


## The eyes find the witch first, then the head follows.
func _look(delta: float) -> void:
	var rest := Vector3(0, face_height(), 3.0)
	var at := rest
	if look_target and is_instance_valid(look_target):
		var to: Vector3 = to_local(look_target.global_position + (Vector3.ZERO if look_target is Camera3D else Vector3(0, 1.55, 0)))
		if to.length() < 7.0 and to.z > 0.2:
			at = to
	var before := _focus.position
	_focus.position = before.lerp(at, minf(1.0, delta * 3.0))
	var lead := (at - before) / maxf(at.length(), 1.0)
	_gaze = _gaze.lerp(Vector2(clampf(lead.x, -0.5, 0.5), clampf(lead.y, -0.3, 0.3)) + Vector2(sin(_t * 0.7), cos(_t * 0.9)) * 0.04, minf(1.0, delta * 9.0))
	_eyes.set_shader_parameter("gaze", Vector2(-_gaze.x, _gaze.y) * 0.22)


func face_height() -> float:
	return 1.62 * body.scale.y
