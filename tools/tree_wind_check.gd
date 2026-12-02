extends SceneTree
## Tree wind: anchored roots, mirrored/scaled instances, fog/colourless looks,
## animation settings, and per-instance ray poses. --render compares the GPU
## displacement against the CPU geometry used by path tracing, pixel by pixel.
## godot --headless --path game --script ../tools/tree_wind_check.gd
## godot --path game --script ../tools/tree_wind_check.gd -- --render

var failures := 0
var wind := ELTreeWind.new()

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _mesh(vertices: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("source_arrays", arrays)
	return mesh

func _run() -> void:
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.3, 0.75, 0.2))
	var base := ELFigure.material(ImageTexture.create_from_image(image))
	base.vertex_color_use_as_albedo = true
	var material := wind.material_for(base, Vector3.ZERO) as ShaderMaterial
	var vertices := PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 5, 0)])
	var template := ELModel.new()
	var part := MeshInstance3D.new()
	part.name = "tree"
	part.mesh = _mesh(vertices)
	part.position.y = -2.0
	template.add_child(part)
	template.parts["tree"] = part
	template.position = Vector3(20, 7, 30)
	template.hide()
	check(is_equal_approx(ELTreeWind.local_bounds(template).position.y, -2.0), "roots use local bounds even for detached, hidden or placed tree templates")
	template.free()
	wind.step(0.8)
	var bent := ELTreeWind.vertices(vertices, Transform3D.IDENTITY, material)
	check(bent[0] == vertices[0] and bent[1] == vertices[1], "roots remain fixed")
	check(bent[2].distance_to(vertices[2]) > 0.01 and bent[2].distance_to(vertices[2]) < 0.2, "canopies move gently")
	check(ELTreeWind.vertices(vertices, Transform3D(Basis.IDENTITY, Vector3(20, 0, 7)), material)[2] != bent[2], "nearby placements have different gust phases")
	var transform := Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3(-1.4, 0.8, 1.1)), Vector3(2, 0, 3))
	var posed := ELTreeWind.vertices(vertices, transform, material)
	check(posed[0] == vertices[0] and posed[1] == vertices[1], "mirrored, scaled roots remain fixed")
	var zero := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	check(ELTreeWind.vertices(vertices, zero, material) == vertices, "fog-hidden zero-scale instances never invert a singular basis")
	wind.set_enabled(false)
	check(ELTreeWind.vertices(vertices, transform, material) == vertices, "Animated objects off restores the original geometry")
	var phase := wind.phase
	wind.step(10.0)
	check(wind.phase == phase, "disabled wind stops its clock")
	wind.set_enabled(true)
	var scene := ELAdventureScene.new()
	scene.tree_wind = wind
	var grey := scene._look_material(material, 0.3, true) as ShaderMaterial
	var grey_base := ELTreeWind.base(grey) as StandardMaterial3D
	check(ELTreeWind.moving(grey) and is_equal_approx(grey_base.albedo_color.r, 0.3) and grey_base.albedo_texture != base.albedo_texture, "fog dimming and colourless textures survive the wind wrapper")
	var other: Vector3 = grey.get_shader_parameter("tree_phase")
	wind.step(0.5)
	check(grey.get_shader_parameter("tree_phase") != other, "new colourless variants share the scene wind clock")
	check(wind.material_for(base, Vector3.ZERO) == material, "matching parts reuse materials")
	for title: String in ["GreenTree01", "V.Forest_01", "K.Pine1_01", "BlueEl_1", "GreenBush07"]:
		check(ELTreeWind.accepts({"METitle": title}), "tree classification: " + title)
	for title: String in ["GreenStone01", "BlackCrater", "TreeStump", "FallenTree", "Mushroom"]:
		check(not ELTreeWind.accepts({"METitle": title}), "rigid scenery stays still: " + title)
	scene.free()
	_batches(vertices, material, transform, zero)
	if "--render" in OS.get_cmdline_user_args(): await _render(vertices, base, material, transform)
	print("TREE WIND: %d failures" % failures)
	quit(0 if failures == 0 else 1)

func _batches(vertices: PackedVector3Array, material: ShaderMaterial, transform: Transform3D, zero: Transform3D) -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: the dummy renderer does not store MultiMesh transforms; batch checks run with --render")
		return
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_colors = true
	batch.multimesh.mesh = _mesh(vertices)
	batch.multimesh.instance_count = 3
	batch.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	batch.multimesh.set_instance_transform(1, transform)
	batch.multimesh.set_instance_transform(2, zero)
	batch.multimesh.set_instance_color(0, Color(0.3, 0.3, 0.3))
	batch.multimesh.set_instance_color(1, Color.WHITE)
	batch.material_override = material
	root.add_child(batch)
	var tracer := ELPathTracing.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._wind_nodes.append(batch)
	var ops := []
	var instances := []
	var live := {}
	tracer._trace_wind_batches(ops, instances, live)
	check(instances.size() == 2 and live.size() == 2, "only visible tree instances get ray geometry")
	check(absf(float(instances[0][2]) - 0.3 * 255.0) <= 1.0, "traced trees retain fog brightness")
	var poses := ops.filter(func(op: Array): return op[0] == "pose")
	check(poses.size() == 2 and poses[0][2] != poses[1][2], "each mirrored placement traces its own wind pose")
	ops.clear()
	instances.clear()
	live.clear()
	tracer._trace_wind_batches(ops, instances, live)
	check(ops.is_empty(), "unchanged wind samples do not re-upload geometry")
	wind.step(0.1)
	tracer._trace_wind_batches(ops, [], {})
	check(ops.size() == 2 and ops.all(func(op: Array): return op[0] == "pose"), "moving trees update poses without rebuilding materials or mesh slots")
	var morph := vertices.duplicate()
	morph[2].x += 0.4
	batch.multimesh.mesh.set_meta("morph_positions", [vertices, morph])
	ops.clear()
	tracer._update_slot(ops, 100, batch.multimesh.mesh, 1, tracer._surface(batch), -1, 0.0, material, transform)
	poses = ops.filter(func(op: Array): return op[0] == "pose")
	check(poses.size() == 1 and poses[0][2] == ELTreeWind.vertices(morph, transform, material).to_byte_array(), "traced wind preserves an authored morph pose")
	tracer._region = Rect2(100, 100, 10, 10)
	instances.clear()
	tracer._trace_wind_batches([], instances, {})
	check(instances.is_empty(), "wind tracing stays inside the camera region")
	var scene := ELAdventureScene.new()
	scene._instances[0] = [{"node": batch, "index": 0, "transform": Transform3D.IDENTITY}]
	check(scene._corpse_blocked(Vector3(0, 2, 10), Vector3(0, 2, -10)), "wind foliage still occludes corpse picking")
	check(not scene._corpse_blocked(Vector3(4, 2, 10), Vector3(4, 2, -10)), "picking beside the moving canopy stays clear")
	scene.free()
	batch.free()
	tracer.free()

func _render(vertices: PackedVector3Array, base: StandardMaterial3D, material: ShaderMaterial, transform: Transform3D) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 480)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.02, 0.02, 0.02)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 1.0
	viewport.add_child(environment)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(2, 3, 15)
	camera.look_at(Vector3(2, 2, 2))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.0
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = _mesh(vertices)
	node.multimesh.instance_count = 1
	node.multimesh.set_instance_transform(0, transform)
	node.multimesh.set_instance_color(0, Color(0.6, 0.6, 0.6))
	node.material_override = material
	viewport.add_child(node)
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var gpu := viewport.get_texture().get_image()
	node.multimesh.mesh = _mesh(ELTreeWind.vertices(vertices, transform, material))
	node.material_override = base
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var cpu := viewport.get_texture().get_image()
	var difference := 0
	var visible := 0
	for y in gpu.get_height():
		for x in gpu.get_width():
			var a := gpu.get_pixel(x, y)
			var b := cpu.get_pixel(x, y)
			if a.g > 0.1: visible += 1
			if absf(a.g - b.g) > 0.03: difference += 1
	check(visible > 2000, "GPU wind shader draws the canopy")
	check(difference < 100, "raster and traced vertex deformation match (%d different pixels)" % difference)
	viewport.free()
