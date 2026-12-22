class_name Glide
extends RefCounted
## Physics moves bodies 60 times a second, but phones draw up to 120 frames.
## This blends between the last two physics positions so motion looks smooth.

const SNAP := 2.0 # metres in one step: a teleport, so don't blend

var _prev := Vector3.ZERO
var _cur := Vector3.ZERO
var _frame := -1


## Where to draw the body right now. Call once per _process.
func at(body: Node3D) -> Vector3:
	var f := Engine.get_physics_frames()
	if _frame < 0:
		_prev = body.global_position
		_cur = _prev
	elif f != _frame:
		var now := body.global_position
		_prev = _cur.lerp(now, 1.0 - 1.0 / float(f - _frame))
		_cur = now
		if _prev.distance_to(_cur) > SNAP:
			_prev = _cur
	_frame = f
	return _prev.lerp(_cur, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))
