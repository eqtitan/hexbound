class_name FX
extends RefCounted
## Spell and impact effects. Every helper cleans up after itself.

const LightningScript := preload("res://scripts/lightning.gd")

static var _draw := {}


static func _sprite(tex_name: String, size: float, stretch := false) -> QuadMesh:
	var key := "%s%s%s" % [tex_name, size, stretch]
	if not _draw.has(key):
		var q := QuadMesh.new()
		q.size = Vector2(size * (0.35 if stretch else 1.0), size * (1.8 if stretch else 1.0))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX if tex_name == "p_smoke" else BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = Kit.tex(tex_name + ".png")
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED if stretch else BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.disable_receive_shadows = true
		if stretch:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		q.material = m
		_draw[key] = q
	return _draw[key]


static func _ramp(c: Color, hot: bool) -> GradientTexture1D:
	var key := "ramp%s%s" % [c.to_html(), hot]
	if not _draw.has(key):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		g.colors = PackedColorArray([c.lerp(Color.WHITE, 0.75 if hot else 0.1), c, Color(c.darkened(0.4), 0.0)])
		var t := GradientTexture1D.new()
		t.gradient = g
		t.width = 64
		_draw[key] = t
	return _draw[key]


static func _shrink() -> CurveTexture:
	if not _draw.has("shrink"):
		var c := Curve.new()
		c.add_point(Vector2(0, 0.5))
		c.add_point(Vector2(0.15, 1.0))
		c.add_point(Vector2(1, 0.0))
		var t := CurveTexture.new()
		t.curve = c
		_draw["shrink"] = t
	return _draw["shrink"]


static func _grow() -> CurveTexture:
	if not _draw.has("grow"):
		var c := Curve.new()
		c.add_point(Vector2(0, 0.35))
		c.add_point(Vector2(1, 1.0))
		var t := CurveTexture.new()
		t.curve = c
		_draw["grow"] = t
	return _draw["grow"]


## Options: count, life, speed, size, spread, gravity, dir, radius, tex, stretch, damping, loop, world
static func emitter(color: Color, o := {}) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var tex_name: String = o.get("tex", "p_glow")
	var stretch: bool = o.get("stretch", false)
	p.amount = maxi(1, o.get("count", 16))
	p.lifetime = o.get("life", 0.6)
	p.one_shot = not o.get("loop", false)
	p.explosiveness = 0.0 if o.get("loop", false) else o.get("burst", 0.95)
	p.local_coords = not o.get("world", true)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.draw_pass_1 = _sprite(tex_name, o.get("size", 0.2), stretch)
	if stretch:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var m := ParticleProcessMaterial.new()
	m.direction = o.get("dir", Vector3.UP)
	m.spread = o.get("spread", 180.0)
	var sp: float = o.get("speed", 3.0)
	m.initial_velocity_min = sp * 0.35
	m.initial_velocity_max = sp
	m.gravity = Vector3(0, o.get("gravity", 0.0), 0)
	m.damping_min = o.get("damping", 0.0)
	m.damping_max = o.get("damping", 0.0)
	m.scale_min = 0.45
	m.scale_max = 1.0
	m.scale_curve = _grow() if tex_name == "p_smoke" else _shrink()
	m.color_ramp = _ramp(color, tex_name != "p_smoke")
	if not stretch:
		m.angle_min = 0.0
		m.angle_max = 360.0
	var r: float = o.get("radius", 0.0)
	if r > 0.0:
		if o.has("ring"):
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			m.emission_ring_axis = Vector3.UP
			m.emission_ring_radius = r
			m.emission_ring_inner_radius = r * 0.85
			m.emission_ring_height = 0.1
		else:
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = r
	p.process_material = m
	return p


static func burst(parent: Node, at: Vector3, color: Color, o := {}) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := emitter(color, o)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	_free_later(p, p.lifetime * 2.0 + 0.1)


static func _free_later(n: Node, t: float) -> void:
	var tw := n.create_tween()
	tw.tween_interval(t)
	tw.tween_callback(n.queue_free)


## A steady cloud of motes around something.
static func aura(at: Vector3, color: Color, count: int, radius: float, size: float, rise := 0.4) -> GPUParticles3D:
	var p := emitter(color, {"count": count, "life": 1.1, "loop": true, "radius": radius, "size": size, "speed": rise, "spread": 30.0})
	p.position = at
	p.emitting = true
	return p


static func light(parent: Node, at: Vector3, color: Color, energy: float, reach: float, time: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	parent.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(l.queue_free)


## A magic circle. Lies on the ground, or faces `normal`.
static func circle(parent: Node, at: Vector3, radius: float, color: Color, time: float, normal := Vector3.UP, energy := 2.0) -> MeshInstance3D:
	var mi := circle_mesh(radius, color, energy)
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("reveal", 0.0)
	parent.add_child(mi)
	mi.global_position = at
	if normal != Vector3.UP:
		mi.quaternion = Quaternion(Vector3.UP, normal.normalized())
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_method(func(v): m.set_shader_parameter("reveal", v), 0.0, 1.0, time * 0.3)
	tw.tween_method(func(v): m.set_shader_parameter("color", Color(color, v)), 1.0, 0.0, time * 0.6).set_delay(time * 0.4)
	tw.tween_property(mi, "rotation:y", 0.9, time).as_relative() if normal == Vector3.UP else null
	tw.chain().tween_callback(mi.queue_free)
	return mi


static func circle_mesh(radius: float, color: Color, energy := 2.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radius * 2.0
	mi.mesh = q
	var m := Kit.shader("fx_ring")
	m.set_shader_parameter("tex", Kit.tex("circle.png"))
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("energy", energy)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A wall of energy that rolls outward.
static func wave(parent: Node, at: Vector3, radius: float, height: float, color: Color, time: float) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.12
	c.bottom_radius = 1.0
	c.height = 1.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 40
	c.rings = 1
	mi.mesh = c
	var m := Kit.shader("fx_wave")
	m.set_shader_parameter("noise_tex", Kit.tex("noise.png"))
	m.set_shader_parameter("color", color)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = at + Vector3(0, height * 0.5, 0)
	mi.scale = Vector3(radius * 0.12, height, radius * 0.12)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, height * 0.55, radius), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(v): m.set_shader_parameter("color", Color(color, v)), 1.0, 0.0, time * 0.55).set_delay(time * 0.45)
	tw.chain().tween_callback(mi.queue_free)


static func lightning(parent: Node, a: Vector3, b: Vector3, color: Color) -> void:
	var l := LightningScript.new()
	l.from = a
	l.to = b
	l.color = color
	parent.add_child(l)


## Spell impact: flash, sparks, embers and smoke.
static func impact(parent: Node, at: Vector3, color: Color, power := 1.0) -> void:
	light(parent, at, color, 5.0 * power, 6.0 * power, 0.35)
	burst(parent, at, color, {"count": 1, "life": 0.16, "speed": 0.0, "size": 2.6 * power})
	burst(parent, at, color, {"count": int(16 * power), "life": 0.5, "speed": 9.0 * power, "size": 0.16, "stretch": true, "gravity": -9.0, "damping": 4.0})
	burst(parent, at, color, {"count": int(14 * power), "life": 0.9, "speed": 2.6 * power, "size": 0.13, "gravity": 1.2, "damping": 1.5, "radius": 0.2})
	burst(parent, at, Color(color.darkened(0.55), 0.5), {"count": 6, "life": 0.9, "speed": 1.4, "size": 1.3 * power, "tex": "p_smoke", "gravity": 0.6, "damping": 1.5})


## A magic missile: white-hot core in a coloured halo.
static func bolt(color: Color, core: Color, r: float) -> Node3D:
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = Models.sphere(r, -1, 14)
	m.material_override = Kit.glow(core, 2.6)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	var halo := MeshInstance3D.new()
	halo.mesh = _sprite("p_glow", r * 9.0)
	var hm: StandardMaterial3D = halo.mesh.material.duplicate()
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.albedo_color = color
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	root.name = "Core"
	return root


## Embers that hang in the air behind a moving spell.
static func trail(color: Color, life: float, count: int) -> GPUParticles3D:
	var p := emitter(color, {"count": count, "life": life, "loop": true, "size": 0.34, "speed": 0.7, "radius": 0.07})
	p.name = "Trail"
	p.emitting = true
	return p


## Hides a finished projectile but lets its trail burn out.
static func let_go(node: Node3D) -> void:
	for c in node.get_children():
		if c is GPUParticles3D:
			c.emitting = false
		elif c is VisualInstance3D or c.name == "Core":
			c.visible = false
	_free_later(node, 0.7)


## Ice spikes that burst from the ground around a point, then melt away.
static func ice(parent: Node, at: Vector3, radius: float, color: Color) -> void:
	var mat := Kit.crystal(color.lerp(Color.WHITE, 0.25), 1.2)
	for i in 14:
		var a := TAU * i / 14.0 + randf_range(-0.15, 0.15)
		var r := radius * (0.86 if i % 2 == 0 else 0.6) * randf_range(0.9, 1.05)
		var mi := MeshInstance3D.new()
		mi.mesh = World._crystal_mesh(i % 3)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.global_position = at + Vector3(cos(a) * r, -0.1, sin(a) * r)
		mi.rotation = Vector3(0, randf() * TAU, 0)
		var s := randf_range(0.45, 0.85)
		mi.scale = Vector3(s, 0.02, s)
		var tw := mi.create_tween()
		tw.tween_interval(r / radius * 0.16)
		tw.tween_property(mi, "scale", Vector3(s, s, s), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(randf_range(0.7, 1.1))
		tw.tween_property(mi, "scale", Vector3(s * 0.4, 0.02, s * 0.4), 0.4).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)


## Freezes the action for a few hundredths of a second so big hits land.
static func hitstop(node: Node, time := 0.05) -> void:
	if DisplayServer.get_name() == "headless" or Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.08
	node.get_tree().create_timer(time, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


## Draws each effect once out of sight so the phone compiles it before the first fight.
static func prewarm(parent: Node, at: Vector3) -> void:
	impact(parent, at, Color("ff3df2"), 0.3)
	circle(parent, at, 0.5, Color("ff3df2"), 0.3)
	wave(parent, at, 0.5, 0.3, Color("3de1ff"), 0.3)
	lightning(parent, at, at + Vector3(0.5, 0, 0), Color("ff3df2"))
