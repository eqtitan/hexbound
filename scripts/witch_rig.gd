class_name WitchRig
extends Rig
## The witch herself: running and idling blend by speed, casting plays on the upper body
## so she can throw spells on the move, and her cape and hair trail behind her.

const UPPER := ["spine_02", "spine_03", "neck_01", "head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
const SHOTS := {"cast": 1.7, "nova": 0.8, "chain": 1.0, "hit": 1.2, "dodge": 2.7, "power": 0.9}

var tree: AnimationTree
var staff: Node3D
var hand_l: BoneAttachment3D
var _swing: Array[ShaderMaterial] = []
var _gem: ShaderMaterial
var _band: ShaderMaterial
var _trim: ShaderMaterial
var _tattoo: ShaderMaterial
var _staff_light: OmniLight3D
var _drag := Vector3.ZERO
var _last := Vector3.INF
var _yaw := 0.0
var _speed := 0.0


static func create(pal := {}, npc := false) -> WitchRig:
	var r := WitchRig.new()
	r._build(pal, npc)
	return r


func _build(pal: Dictionary, npc: bool) -> void:
	var robe: Color = pal.get("robe", Color("2a0f45"))
	var trim: Color = pal.get("trim", Color("ff3df2"))
	var hair := Kit.shader("hair")
	hair.set_shader_parameter("strands", Kit.tex("hair.png"))
	if pal.has("hair"):
		hair.set_shader_parameter("tint", pal["hair"].lightened(0.2) * 6.0)
	var cape := Kit.cloth(robe.darkened(0.45) if npc else Color("2c1250"), robe.lightened(0.25) if npc else Color("a24dff"))
	var coat := Kit.cloth(robe.darkened(0.6) if npc else Color("1c0f30"), Color("7a3dd0"))
	var lining := Kit.cloth(robe if npc else Color("5a0f5e"), trim)
	_trim = Kit.runes(trim)
	_tattoo = Kit.runes(trim, true, 3.2)
	_gem = Kit.crystal(trim, 2.2)
	_band = Kit.runes(trim, false, 1.6)
	_swing = [cape, coat, lining, _trim, hair]
	var iris := Kit.glow(Color("c03cff"), 0.55)
	var eye := Kit.plain(0.12, 0.0, Color(0.72, 0.68, 0.78))
	body = Kit.scene("witch")
	body.name = "Body"
	add_child(body)
	Kit.dress(body, {
		"Skin": Kit.skin(), "Leather": Kit.pbr("leather", Color(1.7, 1.7, 1.7), 0.8, true, 0.75), "Cloth": Kit.pbr("cloth", Color(1.5, 1.5, 1.5), 1.0, true, 0.9),
		"Metal": Kit.pbr("metal", Color(1.3, 1.3, 1.4), 0.6, true, 0.6, 1.0), "Gold": Kit.gold(), "Eye": eye, "Iris": iris, "Pupil": eye,
		"HairCap": Kit.plain(0.7), "Felt": Kit.pbr("cloth", Color(1.6, 1.6, 1.7), 2.2, true, 1.0, 0.0, false, 1.3), "Band": _band, "Gem": _gem, "Tattoo": _tattoo,
		"Cape": cape, "Coat": coat, "Lining": lining, "RuneTrim": _trim, "Hair": hair,
	})
	anim = body.find_child("AnimationPlayer", true, false)
	skeleton = body.find_child("Skeleton3D", true, false)
	for l in ["idle", "run", "fall", "stand", "talk", "float"]:
		anim.get_animation(l).loop_mode = Animation.LOOP_LINEAR
	if not npc:
		_grip_staff()
	var hand := hold("hand_r")
	staff = Kit.scene("staff")
	staff.name = "Staff"
	Kit.dress(staff, {"Bark": Kit.pbr("bark", Color(1.6, 1.4, 1.6), 1.0, true, 0.8), "Gold": Kit.gold(), "Gem": _gem})
	staff.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.035, 0.10, 0.01))
	hand.add_child(staff)
	staff.visible = not npc # villagers go about unarmed
	hand_l = hold("hand_l")
	if npc:
		anim.play("stand")
		anim.seek(randf() * 1.5)
		return
	_staff_light = OmniLight3D.new()
	_staff_light.light_color = trim
	_staff_light.light_energy = 1.3
	_staff_light.omni_range = 4.5
	_staff_light.position = Vector3(0, 0.85, 0)
	staff.add_child(_staff_light)
	staff.add_child(FX.aura(Vector3(0, 0.84, 0), trim, 10, 0.12, 0.05))
	_build_tree()


func _build_tree() -> void:
	var bt := AnimationNodeBlendTree.new()
	for n in ["idle", "run", "fall"]:
		var a := AnimationNodeAnimation.new()
		a.animation = n
		bt.add_node(n, a)
	bt.add_node("pace", AnimationNodeTimeScale.new())
	bt.connect_node("pace", 0, "run")
	bt.add_node("move", AnimationNodeBlend2.new())
	bt.connect_node("move", 0, "idle")
	bt.connect_node("move", 1, "pace")
	bt.add_node("air", AnimationNodeBlend2.new())
	bt.connect_node("air", 0, "move")
	bt.connect_node("air", 1, "fall")
	var prev := "air"
	var skel_path := _rel(body, skeleton)
	for shot in SHOTS:
		var a := AnimationNodeAnimation.new()
		a.animation = shot
		bt.add_node(shot + "_clip", a)
		var ts := AnimationNodeTimeScale.new()
		bt.add_node(shot + "_speed", ts)
		bt.connect_node(shot + "_speed", 0, shot + "_clip")
		var os := AnimationNodeOneShot.new()
		os.fadein_time = 0.05
		os.fadeout_time = 0.22
		if shot in ["cast", "chain", "hit", "nova"]:
			os.filter_enabled = true
			for b in skeleton.get_bone_count():
				var bn := skeleton.get_bone_name(b)
				if bn in UPPER or bn.begins_with("thumb") or bn.begins_with("index") or bn.begins_with("middle") or bn.begins_with("ring") or bn.begins_with("pinky"):
					os.set_filter_path(NodePath(skel_path + ":" + bn), true)
		bt.add_node(shot, os)
		bt.connect_node(shot, 0, prev)
		bt.connect_node(shot, 1, shot + "_speed")
		prev = shot
	bt.connect_node("output", 0, prev)
	tree = AnimationTree.new()
	tree.tree_root = bt
	body.add_child(tree)
	tree.anim_player = NodePath("../" + _rel(body, anim))
	tree.active = true
	for shot in SHOTS:
		tree.set("parameters/%s_speed/scale" % shot, SHOTS[shot])


## The stock clips swing an empty right arm. These poses make her carry the staff instead:
## upright like a walking staff when idle, slung forward when running.
func _grip_staff() -> void:
	var lib := {
		"idle": [Vector3(-0.42, -0.9, -0.08), Vector3(-0.22, 0.12, 1.0), Vector3(-0.10, 1.0, 0.06), 0.03],
		"stand": [Vector3(-0.42, -0.9, -0.08), Vector3(-0.22, 0.12, 1.0), Vector3(-0.10, 1.0, 0.06), 0.02],
		"run": [Vector3(-0.42, -0.85, -0.35), Vector3(-0.30, -0.12, 1.0), Vector3(-0.22, 0.75, 0.62), 0.16],
		"fall": [Vector3(-0.80, -0.5, -0.1), Vector3(-0.5, 0.35, 0.8), Vector3(-0.45, 0.9, 0.1), 0.05],
	}
	for clip in lib:
		var a := anim.get_animation(clip)
		if a.has_meta("grip"):
			continue
		a.set_meta("grip", true)
		var p: Array = lib[clip]
		var n := int(ceil(a.length / 0.08)) + 1
		var arm := [[], [], []]
		for i in n:
			var t := minf(i * 0.08, a.length)
			var sway := sin(t / a.length * TAU) * float(p[3])
			var g := _pose_at(a, "clavicle_r", t).basis.orthonormalized()
			var up := _aim(p[0] + Vector3(0, 0, sway), Vector3(0, 0, 1))
			var low := _aim(p[1] + Vector3(0, sway * 0.4, 0), p[2])
			var hand := _aim(p[1] + Vector3(0.12, 0, 0), p[2] + Vector3(0, 0, sway * 0.5))
			arm[0].append([t, (g.inverse() * up).get_rotation_quaternion()])
			arm[1].append([t, (up.inverse() * low).get_rotation_quaternion()])
			arm[2].append([t, (low.inverse() * hand).get_rotation_quaternion()])
		_set_track(a, "upperarm_r", arm[0])
		_set_track(a, "lowerarm_r", arm[1])
		_set_track(a, "hand_r", arm[2])
	# Fingers stay closed around the staff in every clip.
	for clip in anim.get_animation_list():
		var a := anim.get_animation(clip)
		if a.has_meta("fist"):
			continue
		a.set_meta("fist", true)
		for f in ["index", "middle", "ring", "pinky"]:
			for j in 3:
				var bone := "%s_0%d_r" % [f, j + 1]
				var b := skeleton.find_bone(bone)
				if b >= 0:
					_set_track(a, bone, [[0.0, skeleton.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, [1.0, 1.25, 0.8][j])]])


func _aim(dir: Vector3, thumb: Vector3) -> Basis:
	var y := dir.normalized()
	var z := (thumb - y * thumb.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func _track(a: Animation, bone: String) -> int:
	for i in a.get_track_count():
		if a.track_get_type(i) == Animation.TYPE_ROTATION_3D and String(a.track_get_path(i)).ends_with(":" + bone):
			return i
	return -1


func _pose_at(a: Animation, bone: String, t: float) -> Transform3D:
	var out := Transform3D.IDENTITY
	var b := skeleton.find_bone(bone)
	while b >= 0:
		var local := skeleton.get_bone_rest(b)
		var tr := _track(a, skeleton.get_bone_name(b))
		if tr >= 0:
			local.basis = Basis(a.rotation_track_interpolate(tr, t))
		out = local * out
		b = skeleton.get_bone_parent(b)
	return out


func _set_track(a: Animation, bone: String, keys: Array) -> void:
	var tr := _track(a, bone)
	if tr >= 0:
		a.remove_track(tr)
	tr = a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(tr, NodePath(_rel(body, skeleton) + ":" + bone))
	for k in keys:
		a.rotation_track_insert_key(tr, k[0], k[1])


static func _rel(from: Node, to: Node) -> String:
	var p := PackedStringArray()
	var n := to
	while n != from:
		p.insert(0, String(n.name))
		n = n.get_parent()
	return "/".join(p)


func shot(clip: String) -> void:
	if tree:
		tree.set("parameters/%s/request" % clip, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func cancel_shots() -> void:
	for s in ["cast", "nova", "chain", "hit"]:
		tree.set("parameters/%s/request" % s, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## speed01: 0 standing, 1 full run.
func motion(speed01: float, airborne: bool, delta: float) -> void:
	_speed = move_toward(_speed, speed01, delta * 6.0)
	tree.set("parameters/move/blend_amount", _speed)
	tree.set("parameters/pace/scale", lerpf(0.8, 1.15, _speed))
	tree.set("parameters/air/blend_amount", move_toward(float(tree.get("parameters/air/blend_amount")), 0.8 if airborne else 0.0, delta * 6.0))


func fall_down() -> void:
	tree.active = false
	anim.play("die", 0.15, 1.6)


func staff_tip() -> Vector3:
	return staff.global_transform * Vector3(0, 0.84, 0)


func flare(color: Color, energy := 6.0) -> void:
	_staff_light.light_color = color
	_staff_light.light_energy = energy
	_gem.set_shader_parameter("energy", 6.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_staff_light, "light_energy", 1.3, 0.45)
	tw.tween_method(func(v): _gem.set_shader_parameter("energy", v), 6.0, 2.2, 0.45)


## Worn gear colours the staff crystal, hat band and robe runes.
func set_gear(staff_c: Color, hat_c: Color, robe_c: Color) -> void:
	_gem.set_shader_parameter("color", staff_c)
	_band.set_shader_parameter("color", hat_c)
	_trim.set_shader_parameter("color", robe_c)
	_tattoo.set_shader_parameter("color", robe_c)
	if _staff_light:
		_staff_light.light_color = staff_c


## Cape and hair lag behind movement and turning.
func _process(delta: float) -> void:
	if _last == Vector3.INF or delta <= 0.0:
		_last = global_position
		_yaw = global_rotation.y
		return
	var v := (global_position - _last) / delta
	_last = global_position
	var turn := angle_difference(_yaw, global_rotation.y) / delta
	_yaw = global_rotation.y
	if v.length() > 30.0:
		v = Vector3.ZERO
	var local := global_basis.inverse() * v
	var want := Vector3(-local.x * 0.05 - clampf(turn, -8.0, 8.0) * 0.03, clampf(-local.y * 0.05, -0.1, 0.45) + minf(absf(local.z), 8.0) * 0.022, -maxf(local.z, 0.0) * 0.085)
	_drag = _drag.lerp(want, minf(1.0, delta * 7.0))
	for m in _swing:
		m.set_shader_parameter("drag", _drag)
