class_name World
extends RefCounted
## Builds the outdoors: sky, moonlight, terrain, forest, rocks, crystals and ruins.
## The levels, the village and the title screen all use it, each with its own palette.

## Extra look settings per region, next to the colours in regions.gd.
const LOOKS := {
	"moonfall": {"ground": Color(0.86, 0.80, 1.0), "bright": 1.0, "wet": 1.0, "a": "leaves", "b": "moss", "cap": "moss", "cap_tint": Color(0.75, 0.75, 1.1), "cap_amount": 0.55,
		"prop": Color(0.85, 0.78, 1.1), "needles": Color(1.1, 1.05, 1.7), "grass": Color(1.2, 1.05, 1.9), "grass_n": 1500, "fern": Color(0.6, 0.75, 1.1), "clouds": Color("8a3cc0"), "motes": Color("7df0ff")},
	"ember": {"ground": Color(1.05, 0.62, 0.55), "bright": 0.8, "wet": 0.8, "a": "leaves", "b": "rock", "cap": "leaves", "cap_tint": Color(0.7, 0.4, 0.35), "cap_amount": 0.25,
		"prop": Color(0.75, 0.55, 0.55), "needles": Color(0.9, 0.4, 0.3), "grass": Color(1.8, 0.8, 0.4), "grass_n": 800, "fern": Color(1.0, 0.45, 0.25), "clouds": Color("a03a1c"), "motes": Color("ff8a2c")},
	"frost": {"ground": Color(0.72, 0.84, 1.1), "bright": 0.75, "wet": 0.15, "a": "snow", "b": "snow", "cap": "snow", "cap_tint": Color(0.8, 0.9, 1.1), "cap_amount": 1.0,
		"prop": Color(0.7, 0.8, 1.05), "needles": Color(1.0, 1.3, 1.7), "grass": Color(1.3, 1.5, 1.9), "grass_n": 350, "fern": Color(0.6, 0.8, 1.1), "clouds": Color("3d6fae"), "motes": Color("e0f4ff")},
}
const LIGHT_FROM := Vector3(-0.42, 0.62, -0.72)

static var _built := {}


# --- Sky and light -------------------------------------------------------------

## Adds sky, fog, moonlight and fill. Returns [Environment, moon light].
static func atmosphere(parent: Node3D, pal: Dictionary, look: Dictionary, moon_dir := Vector3(-0.13, 0.235, -0.96)) -> Array:
	var sm := Kit.shader("sky")
	sm.set_shader_parameter("top", pal["sky_top"])
	sm.set_shader_parameter("horizon", pal["sky_horizon"].darkened(0.25))
	sm.set_shader_parameter("moon_color", pal["moon"].lerp(Color.WHITE, 0.45))
	sm.set_shader_parameter("cloud_color", look["clouds"])
	sm.set_shader_parameter("moon_dir", moon_dir)
	sm.set_shader_parameter("moon_size", 0.10)
	sm.set_shader_parameter("noise_tex", Kit.tex("noise.png"))
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = pal["ambient"]
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.05
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = pal["sky_horizon"].lerp(pal["sky_top"], 0.25)
	env.fog_light_energy = 0.35
	env.fog_density = 0.016
	env.fog_sun_scatter = 0.0 # sun scatter plus height fog blacks out cut-out leaves in the Mobile renderer
	env.fog_sky_affect = 0.15
	env.fog_height = 0.6
	env.fog_height_density = 0.10
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 0.98
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	# The moon hangs ahead of the witch, so everything in the valley gets a bright edge.
	var moon := DirectionalLight3D.new()
	parent.add_child(moon)
	moon.look_at_from_position(LIGHT_FROM * 10.0, Vector3.ZERO)
	moon.light_color = pal["sun"]
	moon.light_energy = 1.35
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 40.0
	moon.shadow_blur = 1.4
	# A soft light from behind the camera keeps faces and fronts readable.
	var fill := DirectionalLight3D.new()
	parent.add_child(fill)
	fill.look_at_from_position(Vector3(5, 5, 9), Vector3.ZERO)
	fill.light_color = pal["ambient"].lerp(Color("ffd9ee"), 0.45)
	fill.light_energy = 0.85
	fill.light_specular = 0.3
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	return [env, moon]


# --- Materials -----------------------------------------------------------------

static func prop_mat(tex: String, look: Dictionary, triplanar := false, scale := 0.4) -> ShaderMaterial:
	var m := Kit.shader("prop")
	m.set_shader_parameter("col", Kit.tex(tex + "_a.jpg"))
	m.set_shader_parameter("nrm", Kit.tex(tex + "_n.jpg"))
	m.set_shader_parameter("orm", Kit.tex(tex + "_r.jpg"))
	m.set_shader_parameter("cap_col", Kit.tex(look["cap"] + "_a.jpg"))
	m.set_shader_parameter("tint", look["prop"])
	m.set_shader_parameter("cap_tint", look["cap_tint"])
	m.set_shader_parameter("cap", look["cap_amount"])
	m.set_shader_parameter("triplanar", triplanar)
	m.set_shader_parameter("tri_scale", scale)
	return m


static func ground_mat(look: Dictionary, circle_a := Vector3.ZERO, circle_b := Vector3.ZERO) -> ShaderMaterial:
	var m := Kit.shader("ground")
	for k in [["a", look["a"]], ["b", look["b"]], ["c", "cobble"]]:
		m.set_shader_parameter(k[0] + "_col", Kit.tex(k[1] + "_a.jpg"))
		m.set_shader_parameter(k[0] + "_nrm", Kit.tex(k[1] + "_n.jpg"))
	m.set_shader_parameter("noise_tex", Kit.tex("noise.png"))
	m.set_shader_parameter("tint", look["ground"])
	m.set_shader_parameter("brightness", look["bright"])
	m.set_shader_parameter("wet", look["wet"])
	m.set_shader_parameter("stone_a", circle_a)
	m.set_shader_parameter("stone_b", circle_b)
	return m


static func leaf_mat(tex: String, tint: Color, grass: bool, back: Color) -> ShaderMaterial:
	var m := Kit.shader("foliage")
	m.set_shader_parameter("leaf", Kit.tex(tex))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("grass", grass)
	m.set_shader_parameter("sway", 0.09 if grass else 0.12)
	m.set_shader_parameter("back", back)
	return m


# --- Terrain -------------------------------------------------------------------

static func _noise() -> FastNoiseLite:
	if not _built.has("noise"):
		var n := FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.045
		_built["noise"] = n
	return _built["noise"]


## Height of the hills, given how far a point is outside the walkable area.
static func hill(outside: float, x: float, z: float) -> float:
	if outside <= 0.6:
		return 0.0
	var d := outside - 0.6
	var n := _noise().get_noise_2d(x, z)
	return (12.0 * (1.0 - exp(-d * 0.034 - d * d * 0.0011))) * (1.0 + n * 0.9) + _noise().get_noise_2d(x * 3.0, z * 3.0) * minf(d * 0.2, 0.7)


## Distance outside a valley outline (negative inside). Points run from +z to -z on the west side.
static func outside_valley(outline: Array, x: float, z: float) -> float:
	var best := INF
	for i in outline.size() - 1:
		var a := Vector2(absf(outline[i].x), outline[i].y)
		var b := Vector2(absf(outline[i + 1].x), outline[i + 1].y)
		var p := Geometry2D.get_closest_point_to_segment(Vector2(absf(x), z), a, b)
		best = minf(best, p.distance_to(Vector2(absf(x), z)))
	if z > outline[0].y:
		return maxf(z - outline[0].y, 0.0) if absf(x) < absf(outline[0].x) else best
	var inside := false
	for i in outline.size() - 1:
		var z0: float = outline[i].y
		var z1: float = outline[i + 1].y
		if z <= z0 and z >= z1 and z0 != z1:
			inside = absf(x) < lerpf(absf(outline[i].x), absf(outline[i + 1].x), (z - z0) / (z1 - z0))
			break
	return -best if inside else best


## The ground as one mesh per 30 m strip. `height` takes x and z.
static func terrain(parent: Node3D, height: Callable, mat: Material, x0: float, x1: float, z0: float, z1: float, step := 1.6) -> void:
	var nx := int((x1 - x0) / step)
	var nz := int((z1 - z0) / step)
	var hs := PackedFloat32Array()
	hs.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			hs[j * (nx + 1) + i] = height.call(x0 + i * step, z0 + j * step)
	var strip := 18
	for s in range(0, nz, strip):
		var rows := mini(strip, nz - s)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var t := PackedFloat32Array()
		var u := PackedVector2Array()
		var idx := PackedInt32Array()
		for j in rows + 1:
			for i in nx + 1:
				var gj := j + s
				var h := hs[gj * (nx + 1) + i]
				var p := Vector3(x0 + i * step, h, z0 + gj * step)
				var hx := hs[gj * (nx + 1) + mini(i + 1, nx)] - hs[gj * (nx + 1) + maxi(i - 1, 0)]
				var hz := hs[mini(gj + 1, nz) * (nx + 1) + i] - hs[maxi(gj - 1, 0) * (nx + 1) + i]
				v.append(p)
				n.append(Vector3(-hx, 2.0 * step, -hz).normalized())
				t.append_array([1.0, 0.0, 0.0, -1.0])
				u.append(Vector2(p.x, p.z) * 0.3)
				if i < nx and j < rows:
					var a := j * (nx + 1) + i
					idx.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = t
		arr[Mesh.ARRAY_TEX_UV] = u
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


# --- Scattered things ------------------------------------------------------------

static func place(p: Vector3, yaw: float, s: float, tilt := Vector2.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(tilt.x, yaw, tilt.y)).scaled(Vector3.ONE * s), p)


## spots: Transform3D list. style: pine, snow or dead.
static func forest(parent: Node3D, spots: Array, style: String, look: Dictionary, rng: RandomNumberGenerator, shadows := true) -> void:
	var bark := prop_mat("bark", look)
	bark.set_shader_parameter("cap", 0.0 if style != "snow" else 0.5)
	var needles := leaf_mat("fir.png", look["needles"], false, look["needles"] * 0.22)
	var kinds := [3, 4] if style == "dead" else [0, 1, 2]
	var sets := {}
	for t in spots:
		var k: int = kinds[rng.randi() % kinds.size()]
		if style != "dead" and rng.randf() < 0.07:
			k = 3
		if not sets.has(k):
			sets[k] = []
		sets[k].append(t)
	for k in sets:
		var key := "tree%d%s%s" % [k, style, look["needles"].to_html()]
		var mesh := Kit.dressed_mesh(Kit.meshes("trees")[k], {"Bark": bark, "Needles": needles})
		_built[key] = mesh
		Kit.scatter(parent, mesh, sets[k], [], shadows, 95.0)


static func rocks(parent: Node3D, spots: Array, look: Dictionary, rng: RandomNumberGenerator) -> void:
	for set_name in ["rocka", "rockb"]:
		var ms := Kit.meshes(set_name)
		var mat := prop_mat(set_name, look)
		var by := {}
		for i in spots.size():
			if (i % 2 == 0) != (set_name == "rocka"):
				continue
			var k := rng.randi() % ms.size()
			if not by.has(k):
				by[k] = []
			by[k].append(spots[i])
		for k in by:
			Kit.scatter(parent, ms[k], by[k], [mat], true, 70.0)


static func prop(parent: Node3D, name: String, look: Dictionary, spots: Array) -> void:
	Kit.scatter(parent, Kit.meshes(name)[0], spots, [prop_mat(name, look)], true, 80.0)


static func ferns(parent: Node3D, spots: Array, look: Dictionary) -> void:
	var ms := Kit.meshes("fern")
	var m := Kit.pbr("fern", look["fern"]).duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = look["fern"] * 1.5
	for k in ms.size():
		var part := []
		for i in range(k, spots.size(), ms.size()):
			part.append(spots[i])
		Kit.scatter(parent, ms[k], part, [m], false, 34.0)


static func _tuft() -> Mesh:
	if _built.has("tuft"):
		return _built["tuft"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := PI * k / 3.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a)) * 0.55
		var off := Vector3(-d.z, 0, d.x) * 0.15 * (k - 1)
		var lean := Vector3(-d.z, 0, d.x) * 0.2
		var c := [off - d, off + d, off + d + lean + Vector3(0, 0.52, 0), off - d + lean + Vector3(0, 0.52, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.add_vertex(c[i])
	_built["tuft"] = st.commit()
	return _built["tuft"]


static func grass(parent: Node3D, spots: Array, look: Dictionary) -> void:
	Kit.scatter(parent, _tuft(), spots, [leaf_mat("grass.png", look["grass"], true, look["grass"] * 0.2)], false, 38.0)


# --- Crystals --------------------------------------------------------------------

static func _crystal_mesh(seed_n: int) -> Mesh:
	var key := "crystal%d" % seed_n
	if _built.has(key):
		return _built[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + seed_n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var main := k == 0
		var a := rng.randf() * TAU
		var tilt := Vector3.ZERO if main else Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.35, 0.85)
		var axis := (Vector3.UP + tilt).normalized()
		var h := 1.6 if main else rng.randf_range(0.45, 1.05)
		var r := h * rng.randf_range(0.12, 0.17)
		var base := Vector3.ZERO if main else tilt * 0.22
		var sx := axis.cross(Vector3(0.3, 0.1, 1.0)).normalized()
		var sz := sx.cross(axis)
		var ring := []
		for i in 6:
			var q := TAU * i / 6.0
			ring.append((sx * cos(q) + sz * sin(q)) * r * rng.randf_range(0.85, 1.12))
		var tip := base + axis * h
		for i in 6:
			var p0: Vector3 = ring[i]
			var p1: Vector3 = ring[(i + 1) % 6]
			var lo0 := base + p0 * 0.8 - axis * 0.15
			var lo1 := base + p1 * 0.8 - axis * 0.15
			var hi0 := base + p0 + axis * h * 0.74
			var hi1 := base + p1 + axis * h * 0.74
			for tri in [[lo0, hi1, lo1], [lo0, hi0, hi1], [hi0, tip, hi1]]:
				var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				if n.dot((tri[0] + tri[1] + tri[2]) / 3.0 - base - axis * h * 0.4) < 0.0:
					n = -n
					tri = [tri[0], tri[2], tri[1]]
				for p in tri:
					st.set_normal(n)
					st.add_vertex(p)
	_built[key] = st.commit()
	return _built[key]


static func crystals(parent: Node3D, spots: Array, color: Color) -> void:
	var mat := Kit.crystal(color, 1.3)
	for k in 3:
		var part := []
		for i in range(k, spots.size(), 3):
			part.append(spots[i])
		Kit.scatter(parent, _crystal_mesh(k), part, [mat], true, 90.0)


static func lamp(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	l.distance_fade_enabled = true
	l.distance_fade_begin = 35.0
	l.distance_fade_length = 10.0
	parent.add_child(l)
	return l


# --- Stonework -------------------------------------------------------------------

## A worn octagonal column. `profile` holds [height, radius] pairs from bottom to top.
static func column(profile: Array, seed_n: int, broken := false, sides := 10) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for k in profile.size():
		var ring := []
		for i in sides:
			var a := TAU * i / sides
			var chip := 1.0 - rng.randf() * 0.05
			var y: float = profile[k][0]
			if broken and k >= profile.size() - 1:
				y -= rng.randf() * 0.7
			ring.append(Vector3(cos(a) * profile[k][1] * chip, y, sin(a) * profile[k][1] * chip))
		rings.append(ring)
	for k in rings.size() - 1:
		for i in sides:
			var a: Vector3 = rings[k][i]
			var b: Vector3 = rings[k][(i + 1) % sides]
			var c: Vector3 = rings[k + 1][(i + 1) % sides]
			var d: Vector3 = rings[k + 1][i]
			for p in [a, b, d, b, c, d]:
				st.add_vertex(p)
	var top: Array = rings[-1]
	var mid := Vector3.ZERO
	for p in top:
		mid += p / sides
	for i in sides:
		for p in [mid, top[i], top[(i + 1) % sides]]:
			st.add_vertex(p)
	st.generate_normals()
	st.index()
	var m := st.commit()
	# Tangents are only needed by the normal map; the texture is projected from world space.
	var arr := m.surface_get_arrays(0)
	var t := PackedFloat32Array()
	for nn in arr[Mesh.ARRAY_NORMAL]:
		var tan: Vector3 = Vector3.UP.cross(nn)
		tan = tan.normalized() if tan.length() > 0.1 else Vector3.RIGHT
		t.append_array([tan.x, tan.y, tan.z, -1.0])
	arr[Mesh.ARRAY_TANGENT] = t
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


static func pillar(h: float, seed_n: int, look: Dictionary, glow: Color, broken := false, radius := 0.5) -> Node3D:
	var root := Node3D.new()
	var r := radius
	var prof := [[-0.2, r * 1.45], [0.28, r * 1.45], [0.34, r * 1.2], [0.5, r * 1.15], [0.55, r]]
	var drums := int(h / 0.75)
	for i in range(1, drums):
		var y := 0.55 + (h - 1.1) * i / drums
		prof.append([y - 0.02, r * (1.0 - 0.10 * i / drums)])
		prof.append([y, r * (0.95 - 0.10 * i / drums)])
		prof.append([y + 0.02, r * (1.0 - 0.10 * i / drums)])
	if broken:
		prof.append([h, r * 0.9])
	else:
		prof.append_array([[h - 0.55, r * 0.9], [h - 0.45, r * 1.05], [h - 0.35, r * 1.05], [h - 0.28, r * 1.4], [h, r * 1.45]])
	var mi := MeshInstance3D.new()
	mi.mesh = column(prof, seed_n, broken)
	mi.material_override = prop_mat("wall", look, true, 0.45)
	root.add_child(mi)
	var band := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r * 1.03
	c.bottom_radius = r * 1.03
	c.height = 0.34
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 20
	c.rings = 1
	band.mesh = c
	band.position.y = minf(h * 0.52, 1.7)
	var rm := Kit.runes(glow, true, 2.6)
	rm.set_shader_parameter("repeat", Vector2(2.6, 2.0))
	band.material_override = rm
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(band)
	return root


## A rough stone block, for lintels, walls and steps.
static func block(size: Vector3, look: Dictionary, seed_n := 1, tex := "wall") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = prop_mat(tex, look, true, 0.45)
	mi.rotation.y = (seed_n % 7 - 3) * 0.01
	return mi


## An iron brazier with a live flame.
static func brazier(parent: Node3D, at: Vector3, flame: Color, light := true) -> Node3D:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	var metal := Kit.pbr("metal", Color(0.45, 0.4, 0.5), 1.0, false, 0.75, 1.0)
	var bowl := MeshInstance3D.new()
	bowl.mesh = column([[0.0, 0.34], [0.06, 0.34], [0.1, 0.08], [0.85, 0.06], [0.92, 0.12], [1.0, 0.3], [1.16, 0.42], [1.2, 0.42], [1.14, 0.36]], 3, false, 12)
	bowl.material_override = metal
	root.add_child(bowl)
	root.add_child(fire(Vector3(0, 1.2, 0), flame, 0.32))
	if light:
		lamp(root, Vector3(0, 1.8, 0), flame, 2.4, 8.0)
	return root


static func fire(at: Vector3, color: Color, size: float) -> GPUParticles3D:
	var p := FX.emitter(color, {"count": 18, "life": 0.75, "loop": true, "radius": size * 0.55, "size": size * 2.4, "speed": 1.9, "spread": 12.0, "gravity": 1.6})
	p.position = at
	p.emitting = true
	return p


## Slow motes that fill the air around the path.
static func motes(parent: Node3D, at: Vector3, extent: Vector3, color: Color, count: int) -> void:
	var p := FX.emitter(color, {"count": count, "life": 7.0, "loop": true, "size": 0.09, "speed": 0.35, "spread": 180.0})
	var m: ParticleProcessMaterial = p.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = extent
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.15
	p.preprocess = 6.0
	p.position = at
	p.visibility_aabb = AABB(-extent * 1.4, extent * 2.8)
	p.emitting = true
	parent.add_child(p)


## Low drifting mist.
static func mist(parent: Node3D, at: Vector3, extent: Vector3, color: Color, count: int) -> void:
	var p := FX.emitter(Color(color, 0.10), {"count": count, "life": 14.0, "loop": true, "size": 9.0, "speed": 0.5, "spread": 180.0, "tex": "p_smoke"})
	var m: ParticleProcessMaterial = p.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = extent
	m.direction = Vector3.RIGHT
	m.flatness = 1.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.09), Color(color, 0.09), Color(color, 0.0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	m.color_ramp = t
	p.preprocess = 12.0
	p.position = at
	p.visibility_aabb = AABB(-extent - Vector3.ONE * 6.0, extent * 2.0 + Vector3.ONE * 12.0)
	p.emitting = true
	parent.add_child(p)


## Fills the slopes outside the walkable area with forest and undergrowth.
static func dress_slopes(parent: Node3D, outside: Callable, height: Callable, area: Rect2, style: String, look: Dictionary, rng: RandomNumberGenerator, density := 1.0) -> void:
	var trees := []
	var far_trees := []
	var stones := []
	var fern := []
	var tries := int(area.size.x * area.size.y * 0.10 * density)
	for i in tries:
		var x := rng.randf_range(area.position.x, area.end.x)
		var z := rng.randf_range(area.position.y, area.end.y)
		var d: float = outside.call(x, z)
		if d < 1.2 or d > 26.0:
			continue
		if rng.randf() > (0.75 if d < 7.0 else 0.42 if d < 15.0 else 0.25):
			continue
		var p := Vector3(x, float(height.call(x, z)) - 0.15, z)
		var close := false
		for t in trees + far_trees:
			if t.origin.distance_squared_to(p) < 5.0:
				close = true
				break
		if not close:
			# Only the front row casts shadows: the rest would cost a lot and hardly show.
			(trees if d < 4.5 else far_trees).append(place(p, rng.randf() * TAU, rng.randf_range(0.75, 1.35), Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05))))
	for i in int(tries * 0.35):
		var x := rng.randf_range(area.position.x, area.end.x)
		var z := rng.randf_range(area.position.y, area.end.y)
		var d: float = outside.call(x, z)
		if d < 0.1 or d > 9.0:
			continue
		var p := Vector3(x, float(height.call(x, z)) - 0.12, z)
		if rng.randf() < 0.4:
			stones.append(place(p, rng.randf() * TAU, rng.randf_range(0.5, 1.5), Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))))
		else:
			fern.append(place(p + Vector3(0, 0.1, 0), rng.randf() * TAU, rng.randf_range(1.2, 2.4)))
	forest(parent, trees, style, look, rng)
	forest(parent, far_trees, style, look, rng, false)
	rocks(parent, stones, look, rng)
	ferns(parent, fern, look)
