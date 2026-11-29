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
## interpolations differ. That part needs a renderer, so not headless; the
## node lamps' part (see _node_lamps) runs either way:
##
##   godot --path game --script ../tools/issue_370_check.gd

var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await _node_lamps()
	await _corpse_places()
	if DisplayServer.get_name() == "headless":
		print("ISSUE 370: %d failure(s); the fog part needs a renderer (run without --headless)" % failures.size())
		quit(0 if failures.is_empty() else 1)
		return
	await _fog_edges()
	print("ISSUE 370: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

## The sacrifice scene: the four dead heroes lie between the White Lord's
## power nodes, whose effects carry coloured lamps (red, black and blue; the
## green node has none) that light the ground and the corpses. The remake drew
## the nodes' particles without their lamps, so the scene had no coloured
## light. Needs the second game's files.
func _node_lamps() -> void:
	var source := FileAccess.get_file_as_string("res://src/render/adventure_terrain.gdshader")
	check(source.contains("ground_lights[") and source.contains("ground_light_falloff"), "the terrain adds the object lamps' light")
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files for the node lamps")
		return
	var expected := {"Red": Color(0.3, 0.1, 0.0), "Black": Color(0.2, 0.0, 0.5), "Blue": Color(0.0, 0.0, 0.5), "Green": Color(0, 0, 0, 0)}
	for color: String in expected:
		var node := {"uid": 1, "group": "additional_buildings", "name": ELSecondBuildings.POWER_NODE + color, "x": 10, "y": 10}
		var lamp := ELAdventureEffects.spec_light(profile, node)
		check(lamp.is_equal_approx(expected[color]), "the %s power node's lamp is %s (%s)" % [color, expected[color], lamp])
	# A node's lamp lights the ground through the terrain and the figures
	# through a point light, pulsing between 0.6 and 1 of its colour.
	var effects := ELAdventureEffects.new()
	effects.profile = profile
	root.add_child(effects)
	var item := {"uid": 7, "group": "additional_buildings", "name": "PowerNodeBlack", "x": 10, "y": 10}
	var row := ELAdventureEffects.spec_row(profile, item)
	effects._spec_objects[7] = {"item": item, "row": row, "file": ELAdventureEffects.spec_effect(profile, item), "light": ELAdventureEffects.spec_light(profile, item)}
	var sent := []
	effects.ground_lights_changed.connect(func(lights: PackedVector4Array, falloff: Texture2D) -> void: sent.append([lights, falloff]))
	effects._sync_spec_light(7)
	var lit := false
	for frame in 3:
		effects._step_spec_lights(0.4)
		if sent.is_empty(): continue
		var lights: PackedVector4Array = sent.back()[0]
		var level := lights[1].z / 0.5 if lights.size() == 2 else 0.0
		lit = lights.size() == 2 and sent.back()[1] != null and absf(lights[0].z - 10.0) < 0.01 and level > 0.59 and level < 1.01 \
			and is_equal_approx(lights[1].x / lights[1].z, 0.4)
	check(lit, "the black node lights the ground round it in violet, pulsing (%s)" % [sent.back() if not sent.is_empty() else "nothing"])
	var omni: OmniLight3D = null
	for child in effects.get_children(): if child is OmniLight3D: omni = child
	check(omni != null and absf(omni.omni_range - 10.0) < 0.01, "the black node has a point light for the figures")
	item.alive = false
	effects._sync_spec_light(7)
	check(effects._spec_lights.is_empty(), "a node taken away puts its lamp out")
	effects.queue_free()

## The sacrifice scene's four corpses. The original sets a corpse down so
## that the middle of its death pose's bounding box, measured before the
## corpse is turned to the dead hero's facing, lies on the tile's middle;
## the remake put each figure's origin there, so the green hero's corpse
## (turned half round) lay about 70 pixels left of the original's at
## 1024 x 768 and the other three 25 to 50 pixels off. The figure origins
## below put all four within 3 pixels of a capture of the original.
## Needs the second game's files.
func _corpse_places() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files for the corpses")
		return
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(profile, "White"):
		check(false, "the White campaign loads")
		return
	var row: Dictionary = campaign.scenarios[0].duplicate()
	row.campaign = "White"
	row[ELSecondCampaign.KEY] = ELSecondCampaign.for_chapter(profile, "White", row, 1)
	var settings := ELSettings.new()
	settings.use_edition("el2")
	var view := ELAdventureView.new()
	root.add_child(view)
	check(view.build(profile, row, settings, 1), "the interlude builds: " + view.error)
	for i in 30: await process_frame
	# Figure origin (world x, z) of each hero's corpse, from its tile's middle.
	var expected := {"BlackHero": Vector2(-0.66, -0.55), "GreenHero": Vector2(1.15, -0.94), "BlueHero": Vector2(0.28, -0.90), "RedHero": Vector2(-0.14, 1.26)}
	var seen := 0
	for item: Dictionary in view.state.objects.values():
		if item.get("type") != "corpse" or not expected.has(item.get("name")): continue
		seen += 1
		var model: ELModel = view.world.object_models.get(int(item.uid))
		if model == null:
			check(false, "%s's corpse has a figure" % item.name)
			continue
		var tile := ELAdventureScene.world_position(float(item.x), float(item.y))
		var off := Vector2(model.position.x - tile.x, model.position.z - tile.z)
		check(off.distance_to(expected[item.name]) < 0.05, "%s's corpse (turned %d) is set off its tile by %s, as the original (%s)" % [item.name, int(item.rotation), off, expected[item.name]])
		var middle := ELAdventureScene.corpse_offset(model)
		check(Vector2(model.position.x + middle.x, model.position.z + middle.z).distance_to(Vector2(tile.x, tile.z)) < 0.01, "%s's corpse has its unturned box's middle on the tile's middle" % item.name)
	check(seen == 4, "the four sacrificed heroes leave corpses (%d)" % seen)
	view.queue_free()
	for i in 3: await process_frame

func _fog_edges() -> void:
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
	viewport.queue_free()
