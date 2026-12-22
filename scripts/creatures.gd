class_name Creatures
extends RefCounted
## The things that hunt the witch.


static func _eyes(color: Color, energy := 5.0) -> StandardMaterial3D:
	return Kit.glow(color, energy)


## Winged imp. `skin` recolours the hide for each region.
static func imp(skin := Color("b13cff"), eyes := Color("ffb340")) -> Rig:
	var hide := Kit.pbr("hide", skin.lerp(Color.WHITE, 0.15) * 1.6, 1.5, true, 0.7, 0.0, false, 1.4).duplicate()
	hide.rim_enabled = true
	hide.rim = 0.6
	hide.rim_tint = 0.4
	var wing: StandardMaterial3D = Kit.pbr("hide", skin * 1.3, 1.2, true, 0.6).duplicate()
	wing.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing.emission_enabled = true # light through the thin skin
	wing.emission = skin.lerp(Color("ff3d8a"), 0.4)
	wing.emission_energy_multiplier = 0.12
	var r := Rig.make("imp", {"Hide": hide, "Horn": Kit.plain(0.35, 0.0, Color(1.3, 1.2, 1.2)), "Membrane": wing, "Eyes": _eyes(eyes)}, ["idle", "run"])
	r.scale = Vector3.ONE * 0.68
	return r


static func _stone(tex: String, vein: Color) -> ShaderMaterial:
	var m := Kit.shader("golem")
	m.set_shader_parameter("col", Kit.tex(tex + "_a.jpg"))
	m.set_shader_parameter("nrm", Kit.tex(tex + "_n.jpg"))
	m.set_shader_parameter("noise_tex", Kit.tex("noise.png"))
	m.set_shader_parameter("tint", Color(1.7, 1.6, 1.8))
	m.set_shader_parameter("vein", vein)
	return m


## Rune-veined stone golem.
static func brute(vein := Color("ff3df2")) -> Rig:
	var r := Rig.make("brute", {"rocka": _stone("rocka", vein), "rockb": _stone("rockb", vein), "Crystal": Kit.crystal(vein, 1.6), "Eyes": _eyes(vein)}, ["idle", "run"])
	r.scale = Vector3.ONE * 1.45
	return r


## The warlock bosses. The palette recolours robe, trim and eyes for each region.
static func warlock(pal := {}) -> Rig:
	var base: Color = pal.get("robe", Color("2b0f5c"))
	var light: Color = pal.get("robe_light", Color("7a1fa2"))
	var ember: Color = pal.get("ember", Color("ff9f1c"))
	var robe := Kit.cloth(base.darkened(0.55), light)
	var over := Kit.cloth(base.darkened(0.25), light)
	var lining := Kit.cloth(light.darkened(0.45), ember)
	var hollow := StandardMaterial3D.new()
	hollow.albedo_color = Color("050208")
	hollow.roughness = 1.0
	var r := Rig.make("warlock", {
		"Gold": Kit.gold(), "Bone": Kit.plain(0.6, 0.0, Color(1.1, 1.05, 1.0)), "Eyes": _eyes(ember, 6.0),
		"Metal": Kit.pbr("metal", Color(1.2, 1.1, 1.3), 0.6, true, 0.6, 1.0),
		"Robe": robe, "Robe2": over, "Lining": lining, "Void": hollow,
	}, ["idle"])
	r.scale = Vector3.ONE * 1.75
	return r


## Burning orbs that circle the warlock.
static func orbs(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Orbs"
	root.position.y = 1.9
	for i in 3:
		var a := TAU * i / 3.0
		var o := Node3D.new()
		o.position = Vector3(cos(a) * 1.7, 0.25 * sin(a * 2.0), sin(a) * 1.7)
		root.add_child(o)
		var m := MeshInstance3D.new()
		m.mesh = Models.sphere(0.13, -1, 12)
		m.material_override = Kit.glow(color.lerp(Color.WHITE, 0.35), 2.6)
		o.add_child(m)
		o.add_child(World.fire(Vector3.ZERO, color, 0.24))
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 2.5
	l.omni_range = 7.0
	root.add_child(l)
	return root
