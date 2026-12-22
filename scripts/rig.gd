class_name Rig
extends Node3D
## An animated creature: a model from res://models with its clips and materials.

var anim: AnimationPlayer
var skeleton: Skeleton3D
var body: Node3D
var _now := ""


static func make(model: String, mats: Dictionary, loops: Array) -> Rig:
	var r := Rig.new()
	r.body = Kit.scene(model)
	r.body.name = "Body"
	r.add_child(r.body)
	Kit.dress(r.body, mats)
	r.anim = r.body.find_child("AnimationPlayer", true, false)
	r.skeleton = r.body.find_child("Skeleton3D", true, false)
	for l in loops:
		r.anim.get_animation(l).loop_mode = Animation.LOOP_LINEAR
	return r


## Plays a clip from the start unless it is already the looping clip in use.
func play(clip: String, blend := 0.18, speed := 1.0) -> void:
	if _now == clip and anim.is_playing() and anim.get_animation(clip).loop_mode != Animation.LOOP_NONE:
		anim.speed_scale = speed
		return
	_now = clip
	anim.speed_scale = speed
	anim.stop(true)
	anim.play(clip, blend)


func busy() -> bool:
	return anim.is_playing() and anim.get_animation(_now).loop_mode == Animation.LOOP_NONE


## A node that follows a bone, for held items and lights.
func hold(bone: String) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	skeleton.add_child(a)
	a.bone_name = bone
	return a


func surface(mat_name: String) -> MeshInstance3D:
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(s)
			if m and m.resource_name.get_slice(".", 0) == mat_name:
				return mi
	return null
