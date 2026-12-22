extends SceneTree
## Renders the gear icons and the witch's portrait from the game's own models:
## godot --path . --rendering-method mobile --rendering-driver vulkan -s res://tools/render_icons.gd

const SIZE := 256


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var loot = load("res://scripts/loot.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE) * 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("a890d8")
	we.environment.ambient_light_energy = 0.8
	we.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	var sky := Sky.new()
	var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color("8a6ac0")
	ps.sky_horizon_color = Color("fff0dc")
	ps.ground_horizon_color = Color("6a3a80")
	ps.ground_bottom_color = Color("1a0f33")
	sky.sky_material = ps
	we.environment.sky = sky
	we.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.7, 0.7, 0)
	key.light_energy = 1.7
	key.light_color = Color("ffe9d6")
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.3, 3.7, 0)
	rim.light_energy = 1.6
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 22
	vp.add_child(cam)
	cam.current = true
	var none := StandardMaterial3D.new()
	none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	none.albedo_color = Color(0, 0, 0, 0)
	for r in 4:
		var c: Color = loot.RARITY_COLORS[r]
		rim.light_color = c
		for slot in loot.SLOTS:
			var at := Node3D.new()
			vp.add_child(at)
			var focus := Vector3.ZERO
			var dist := 3.0
			var from := Vector3(0.35, 0.12, 1.0)
			if slot == "staff":
				var staff: Node3D = Kit.scene("staff")
				Kit.dress(staff, {"Bark": Kit.pbr("bark", Color(1.9, 1.6, 1.9), 1.0, true, 0.8), "Gold": Kit.gold(), "Gem": Kit.crystal(c, 2.4)})
				staff.rotation.z = -0.62
				at.add_child(staff)
				focus = staff.transform * Vector3(0, 0.62, 0)
				dist = 2.0
			elif slot == "charm":
				_charm(at, c)
				dist = 2.6
			else:
				var w := WitchRig.create({"trim": c})
				at.add_child(w)
				var hide: Array = ["Skin", "Eye", "Iris", "Pupil", "HairCap", "Hair", "Tattoo"]
				if slot == "hat":
					hide += ["Cloth", "Leather", "Metal", "Cape", "Coat", "Lining", "RuneTrim"]
				else:
					hide += ["Felt", "Band", "Gem"]
				var map := {}
				for h in hide:
					map[h] = none
				Kit.dress(w, map)
				w.staff.visible = false
				for i in 3:
					await process_frame
				focus = Vector3(0, 1.955, -0.03) if slot == "hat" else Vector3(0, 1.0, 0)
				dist = 1.95 if slot == "hat" else 3.7
				if slot == "hat":
					cam.near = 1.2
			cam.position = focus + from.normalized() * dist
			cam.look_at(focus)
			await _shoot(vp, "res://ui/item_%s_%d.png" % [slot, r])
			cam.near = 0.05
			at.free()
	# Portrait for the health bars.
	rim.light_color = Color("ff3df2")
	var me := WitchRig.create()
	vp.add_child(me)
	for i in 3:
		await process_frame
	key.light_energy = 0.7
	cam.position = Vector3(0.22, 1.70, 0.98)
	cam.look_at(Vector3(0.0, 1.69, 0))
	await _shoot(vp, "res://ui/portrait.png")
	quit()


func _charm(at: Node3D, c: Color) -> void:
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.26
	t.outer_radius = 0.32
	ring.mesh = t
	ring.rotation.x = PI / 2
	ring.material_override = Kit.gold(Color("e8bc70"))
	at.add_child(ring)
	for i in 8:
		var spike := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.028
		cone.height = 0.12 if i % 2 == 0 else 0.07
		spike.mesh = cone
		var a := TAU * i / 8.0
		spike.position = Vector3(sin(a), cos(a), 0) * (0.31 + cone.height * 0.5)
		spike.rotation.z = -a
		spike.material_override = Kit.gold(Color("e8bc70"))
		at.add_child(spike)
	var gem := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.17
	s.height = 0.40
	s.radial_segments = 6
	s.rings = 1
	gem.mesh = s
	gem.material_override = Kit.crystal(c, 0.9)
	at.add_child(gem)
	for i in 9:
		var link := MeshInstance3D.new()
		var l := TorusMesh.new()
		l.inner_radius = 0.016
		l.outer_radius = 0.028
		link.mesh = l
		link.position = Vector3(0, 0.44 + i * 0.036, 0)
		link.rotation = Vector3(PI / 2, 0, 0) if i % 2 == 0 else Vector3(0, 0, PI / 2)
		link.scale = Vector3(1, 1, 1.3)
		link.material_override = Kit.gold(Color("e8bc70"))
		at.add_child(link)


func _shoot(vp: SubViewport, file: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(file))
