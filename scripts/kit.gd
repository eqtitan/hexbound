class_name Kit
extends RefCounted
## The art kit: loads models and scanned textures, and gives every surface its material.
## Models carry only material names ("Leather", "Skin", "Metal"...); the look lives here.
## Where each asset comes from, and its licence, is listed in CREDITS.md.

static var _mats := {}
static var _meshes := {}


static func tex(file: String) -> Texture2D:
	return load("res://tex/" + file)


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	return m


## Scanned surface: albedo, normal and occlusion/roughness/metal maps, cached by its settings.
static func pbr(name: String, tint := Color.WHITE, uv := 1.0, vertex_tint := false, rough := 1.0, metal := 0.0, triplanar := false, bump := 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s|%s|%s|%s" % [name, tint.to_html(), uv, vertex_tint, rough, metal, triplanar, bump]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name + "_a.jpg")
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = vertex_tint
	m.normal_enabled = true
	m.normal_texture = tex(name + "_n.jpg")
	m.normal_scale = bump
	var orm := tex(name + "_r.jpg")
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_light_affect = 0.4
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = rough
	m.metallic = metal
	m.uv1_scale = Vector3.ONE * uv
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m


static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func crystal(color: Color, energy := 1.0) -> ShaderMaterial:
	var m := shader("crystal")
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("noise_tex", tex("noise.png"))
	return m


static func cloth(tint: Color, sheen: Color) -> ShaderMaterial:
	var m := shader("cloth")
	m.set_shader_parameter("albedo_tex", tex("cloth_a.jpg"))
	m.set_shader_parameter("normal_tex", tex("cloth_n.jpg"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("sheen", sheen)
	return m


static func runes(color: Color, cutout := false, energy := 2.2) -> ShaderMaterial:
	var m := shader("runes")
	m.set_shader_parameter("rune_tex", tex("runes.png"))
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("cutout", cutout)
	m.set_shader_parameter("energy", energy)
	return m


static func skin() -> StandardMaterial3D:
	if _mats.has("skin"):
		return _mats["skin"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.normal_enabled = true
	m.normal_texture = tex("skin_n.png")
	m.normal_scale = 0.2
	m.albedo_color = Color(1.25, 1.06, 0.98)
	m.uv1_scale = Vector3.ONE * 2.0
	m.roughness = 0.46
	m.metallic_specular = 0.45
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.7
	_mats["skin"] = m
	return m


static func plain(rough: float, metal := 0.0, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "plain%s|%s|%s" % [rough, metal, tint.to_html()]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_color = tint
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


## Gold and other bright metal. It reflects the sky, so it reads as metal at night too.
static func gold(tint := Color.WHITE) -> StandardMaterial3D:
	return pbr("metal", tint * 1.5, 0.35, true, 0.55, 1.0)


## Gives every surface under root the material that `map` lists for its name.
static func dress(root: Node, map: Dictionary) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			var n := src.resource_name.get_slice(".", 0) if src else ""
			if map.has(n):
				mi.set_surface_override_material(s, map[n])


static func scene(name: String) -> Node3D:
	return load("res://models/%s.glb" % name).instantiate()


## Every mesh in a model file, by node name order, for scattering with MultiMesh.
static func meshes(name: String) -> Array:
	if not _meshes.has(name):
		var root := scene(name)
		var found := root.find_children("*", "MeshInstance3D", true, false)
		found.sort_custom(func(a, b): return String(a.name).naturalnocasecmp_to(String(b.name)) < 0)
		var out := []
		for mi in found:
			out.append(mi.mesh)
		root.free()
		_meshes[name] = out
	return _meshes[name]


## A scanned prop as one MeshInstance3D.
static func prop(name: String, index := 0, tint := Color.WHITE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = meshes(name)[index]
	mi.material_override = pbr(name, tint)
	return mi


## Rounds up drawn copies of one mesh. `items` holds Transform3D values.
static func scatter(parent: Node, mesh: Mesh, items: Array, mats: Array, shadows := true, fade_out := 0.0) -> void:
	# Split along the valley so the phone can skip what is off screen.
	var chunks := {}
	for t in items:
		var k := int(floor(t.origin.z / 22.0)) * 2 + (1 if t.origin.x > 0.0 else 0)
		if not chunks.has(k):
			chunks[k] = []
		chunks[k].append(t)
	for k in chunks:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = chunks[k].size()
		for i in chunks[k].size():
			mm.set_instance_transform(i, chunks[k][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if mats.size() == 1:
			mi.material_override = mats[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if fade_out > 0.0:
			mi.visibility_range_end = fade_out
		parent.add_child(mi)


## Copy of a mesh with its surfaces' materials filled in (MultiMesh has no per-surface override).
static func dressed_mesh(mesh: Mesh, map: Dictionary) -> Mesh:
	var m: Mesh = mesh.duplicate()
	for s in m.get_surface_count():
		var src := m.surface_get_material(s)
		var n := src.resource_name.get_slice(".", 0) if src else ""
		if map.has(n):
			m.surface_set_material(s, map[n])
	return m
