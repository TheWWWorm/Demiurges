extends SceneTree
## #370: the adventure fog's edge followed the map cells as squares. The
## original draws each cell of its mist pass as two triangles whose corners
## carry the corner opacities, with the diagonal chosen from the fogged corners
## (a lone fogged or clear corner gets a triangle of its own), so a revealed
## area's corners are cut diagonally. The remake interpolated the four corners
## bilinearly across the cell.
##
## Renders the ground shadow shader (which shares the terrain's fog sampling,
## adventure_fog.gdshaderinc) over a 2 x 2 cell map whose only fogged corner
## is the middle one, and reads the fog it leaves at points where the two
## interpolations differ. Needs a renderer, so not headless:
##
##   godot --path game --script ../tools/issue_370_check.gd

var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: needs a renderer (run without --headless)")
		quit(0)
		return
	for path: String in ["res://src/render/adventure_terrain.gdshader", "res://src/render/adventure_blob_shadow.gdshader"]:
		var source := FileAccess.get_file_as_string(path)
		check(source.contains("adventure_fog.gdshaderinc") and not source.contains("texture(fog_to"), path.get_file() + " samples the fog per triangle")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 128)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.WHITE
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.0
	viewport.add_child(camera)
	camera.look_at_from_position(Vector3(2, 10, -2), Vector3(2, 0, -2), Vector3(0, 0, -1))
	# Map cells (x, y) are world (2x, -2y); corners on a 3 x 3 grid.
	var corners := PackedByteArray([0, 0, 0, 0, 255, 0, 0, 0, 0])
	var fog := ImageTexture.create_from_image(Image.create_from_data(3, 3, false, Image.FORMAT_R8, corners))
	var white := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	var material := ShaderMaterial.new()
	material.shader = load("res://src/render/adventure_blob_shadow.gdshader")
	material.set_shader_parameter("mask_texture", ImageTexture.create_from_image(white))
	material.set_shader_parameter("fog_enabled", true)
	material.set_shader_parameter("fog_from", fog)
	material.set_shader_parameter("fog_to", fog)
	material.set_shader_parameter("fog_size", Vector2i(2, 2))
	material.set_shader_parameter("fog_fade", 1.0)
	var quad := PlaneMesh.new()
	quad.size = Vector2(4, 4)
	quad.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = 1
	multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(2, 0, -2)))
	multimesh.set_instance_custom_data(0, Color(1, 0, 0, 0))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	viewport.add_child(instance)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	# Black shadow fades out under the fog: a pixel's brightness is the fog.
	var at := func(x: float, y: float) -> float:
		var pixel := camera.unproject_position(Vector3(x * 2.0, 0, -y * 2.0))
		return image.get_pixelv(Vector2i(pixel)).r
	# Cell (0, 0), only its far corner (1, 1) fogged: the near triangle of
	# the 0-1 / 1-0 diagonal stays clear (bilinear would give 0.12 here).
	check(at.call(0.6, 0.2) < 0.03, "a lone fogged corner fogs only its own triangle (%.3f)" % at.call(0.6, 0.2))
	check(at.call(0.2, 0.6) < 0.03, "the other side of the diagonal is clear too (%.3f)" % at.call(0.2, 0.6))
	# Towards the corner the fog rises linearly across that triangle.
	check(absf(at.call(0.8, 0.8) - 0.6) < 0.06, "inside the corner's triangle the fog is linear (%.3f)" % at.call(0.8, 0.8))
	check(at.call(0.97, 0.97) > 0.85, "next to the fogged corner the fog is near full (%.3f)" % at.call(0.97, 0.97))
	# Cell (1, 1) has the fogged corner at its near corner (0, 0).
	check(absf(at.call(1.2, 1.6) - 0.2) < 0.06, "the diagonal turns with the corner (%.3f)" % at.call(1.2, 1.6))
	print("ISSUE 370: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)
