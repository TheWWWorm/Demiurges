extends SceneTree
## Asset-free strategic-map presentation checks. Uses generated atlas/ground
## pixels and production selection, fog-shadow and reflection code.
##   godot --headless --path game --script ../tools/adventure_presentation_check.gd
## For real shader compilation and screenshots, run without --headless with:
##   ... -- --render --shots=/absolute/output/folder

var failures: Array[String] = []
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_first_map_controls()
	_selection()
	_map_materials()
	_waterline()
	_baked_night_light()
	_fog_and_pickups()
	if OS.get_cmdline_user_args().has("--render"):
		if DisplayServer.get_name() == "headless": check(false, "render probes require a real renderer")
		else:
			await _selection_render()
			await _fog_render()
			await _reflection_render()
			await _night_render()
	print("Adventure presentation: %d checks, %d failure(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)

func _solid(colour: Color, side := 8) -> ImageTexture:
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	image.fill(colour)
	return ImageTexture.create_from_image(image)

func _rings(atlas: Texture2D) -> ELSelectionRing:
	var rings := ELSelectionRing.new()
	var prepared := ELSelectionRing._edge_texture(atlas)
	rings.textures.assign([prepared, prepared])
	rings._hover = rings._quad()
	rings._selected = rings._quad()
	return rings

class RosterView extends ELAdventureView:
	var opened := -1

	func _close_hero_screen() -> void:
		hero_screen = null

	func open_hero_screen(id: int) -> void:
		opened = id

class TargetPrompt extends ELGlobalSpellsView:
	func open_prompt() -> void:
		prompt_scrolls = [0, 0]
		prompt_picks = [0, 0]
		_targets[1].pop_back()

func _first_map_controls() -> void:
	var view := RosterView.new()
	root.add_child(view)
	view.dialogue_blocker = Control.new()
	view.add_child(view.dialogue_blocker)
	view.dialogue_blocker.hide()
	view.building_message = ELBuildingMessageView.new()
	view.add_child(view.building_message)
	view.building_message.first_box = ELFirstMessageBox.new()
	view.building_message.add_child(view.building_message.first_box)
	var answers := []
	view.building_message.first_box.answered.connect(func(value: bool): answers.append(value))
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	view._input(enter)
	check(answers == [true] and root.is_input_handled(), "the map notice consumes Enter before the focused End Day button")
	view.hud = ELAdventureHud.new()
	view.add_child(view.hud)
	view.hero_screen = ELHeroScreenView.new()
	view.add_child(view.hero_screen)
	view.hero_screen.heroes.assign([1])
	view.world = ELAdventureScene.new()
	view.add_child(view.world)
	view.state = ELAdventureSession.new()
	view.state.objects[2] = {"x": 5, "y": 3}
	var portrait := ELAdventureHud.PortraitSlot.new()
	view.hud.add_child(portrait)
	view.hud.slots.append(portrait)
	portrait.set_hero(2, null, false)
	portrait.position = Vector2(40, 20)
	portrait.size = Vector2(71, 49)
	view.hud.scale = Vector2(2, 2)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(150, 70)
	view._hero_roster_input(click)
	check(view.opened == 2 and view.scroll_gliding and view.target != view.scroll_goal, "a scaled portrait switches the open hero sheet and starts a camera glide")
	view.free()
	var spells := TargetPrompt.new()
	spells.prompt = ELGlobalSpellsView.Canvas.new()
	spells.add_child(spells.prompt)
	for key in ["SelectOK", "SelectCancel", "GSScrollL_1", "GSScrollR_1", "GSScrollL_2", "GSScrollR_2"]:
		spells.prompt_buttons[key] = Button.new()
		spells.add_child(spells.prompt_buttons[key])
	spells._targets = [range(10), range(12)]
	spells._params = ["Hero", "Shop"]
	spells.prompt_picks = [0, 2]
	spells.prompt_scrolls = [4, 7]
	spells.reopen_prompt()
	check(spells.prompt_picks == [0, 2] and spells.prompt_scrolls == [4, 6], "inspection keeps both target offsets, clamped to the remaining shops")
	spells._press_prompt(spells.prompt_cell(1, 1).get_center())
	check(spells.pressed_target == [1, 7] and spells.prompt_picks[1] == 7, "the depressed target follows the scrolled shop index")
	spells.free()
	var seen := {}
	for digit in [1, 2, 3, 4, 6, 7, 8, 9]:
		var key := InputEventKey.new()
		key.keycode = KEY_KP_0 + digit
		var action := ELSettings.hotkey_action(null, "el1", "Map", key)
		if not ELAdventureView.STEP_DIRECTIONS.has(action): continue
		var direction: Vector2i = ELAdventureView.STEP_DIRECTIONS[action]
		seen[ELAdventureView.step_offset(direction, ELAdventureView.FIRST_YAW)] = true
	check(seen.size() == 8 and not seen.has(Vector2i.ZERO), "eight keypad directions reach eight distinct neighbours")
	check(ELAdventureView.step_offset(Vector2i.UP, ELAdventureView.FIRST_YAW) == Vector2i.LEFT, "keypad up follows the initial west-facing camera")
	check(ELAdventureView.step_offset(Vector2i.RIGHT, 0) == Vector2i.RIGHT, "keypad right follows a rotated camera")
	var slot := ELAdventureHud.PortraitSlot.new()
	slot.set_hero(4, null, true)
	slot.set_steps("3/8")
	slot.set_hero(-1, null, false)
	slot.set_hero(4, null, false)
	check(slot.steps.is_empty(), "a building or spell reusing the portrait has no movement text")
	slot.free()
	var presentation := ELFirstMapPresentation.new()
	presentation.effects = ELAdventureEffects.new()
	presentation.add_child(presentation.effects)
	for uid in [3, 4]:
		var node := Node3D.new()
		presentation.effects.add_child(node)
		presentation.effects.effects["idle:%d" % uid] = {"node": node, "rain": false}
	presentation._state_event({"kind": "object_killed", "id": 3})
	check(presentation.effects.effects.keys() == ["idle:4"], "pickup clears only its own sparkle before the map resumes")
	presentation.free()

func _selection() -> void:
	var poisoned := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	poisoned.fill(Color(1, 0, 1, 0))
	poisoned.set_pixel(10, 10, Color(0.8, 0.6, 0.2, 1.0))
	poisoned.set_pixel(11, 10, Color(0.8, 0.6, 0.2, 0.5))
	var source := ImageTexture.create_from_image(poisoned)
	var prepared := ELSelectionRing._edge_texture(source)
	var repaired := prepared.get_image()
	var intact := true
	for y in 64:
		for x in 64:
			var old := poisoned.get_pixel(x, y)
			var fresh := repaired.get_pixel(x, y)
			intact = intact and is_equal_approx(old.a, fresh.a) and (old.a == 0.0 or old.is_equal_approx(fresh))
	check(intact and source.get_image().get_data() == poisoned.get_data(), "selection edge repair preserves all alpha, visible RGB and the original atlas")
	check(prepared == ELSelectionRing._edge_texture(source) and repaired.get_pixel(10, 9).g > repaired.get_pixel(10, 9).b, "invisible fringe RGB is repaired once and its texture is reused")
	var boundary := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	boundary.fill(Color(0, 1, 0, 0))
	boundary.set_pixel(63, 32, Color.BLUE)
	boundary.set_pixel(65, 32, Color.RED)
	# Also poison the row boundary between the two race-colour halves.
	boundary.set_pixel(32, 255, Color.BLUE)
	boundary.set_pixel(32, 257, Color.RED)
	var boundary_source := ImageTexture.create_from_image(boundary)
	var fixed_boundary := ELSelectionRing._edge_texture(boundary_source).get_image()
	var red_edge := fixed_boundary.get_pixel(64, 32)
	var race_edge := fixed_boundary.get_pixel(32, 256)
	check(red_edge.r > 0.99 and red_edge.b < 0.01 and is_zero_approx(red_edge.a) and fixed_boundary.get_pixel(62, 32).b > 0.99,
		"RGB repair cannot copy the adjacent blue frame into a red frame's transparent edge")
	check(race_edge.r > 0.99 and race_edge.b < 0.01 and is_zero_approx(race_edge.a), "RGB repair also stays inside the selected race-colour half")
	check(boundary_source.get_image().get_data() == boundary.get_data() and fixed_boundary.get_pixel(63, 32) == Color.BLUE and fixed_boundary.get_pixel(65, 32) == Color.RED,
		"frame-isolated repair leaves the boundary source and opaque artwork unchanged")
	var irregular := _solid(Color.WHITE, 17)
	check(ELSelectionRing._edge_texture(irregular) == irregular, "an irregular atlas is retained without speculative frame repair")
	var rings := _rings(_solid(Color.WHITE, 64))
	root.add_child(rings)
	rings.colour = 2 # Top half of Selection01, the blue-race atlas slot.
	rings._clock = 31.5 * rings.TICK
	rings._place(rings._selected, true, Vector3(3, 0, -2), Vector2i.ZERO, 1.0, 1.0, 31)
	var material := rings._selected.material_override as ShaderMaterial
	check(material.get_shader_parameter("frame_from") == Vector2(0.875, 0.375) and material.get_shader_parameter("frame_to") == Vector2.ZERO,
		"last selection frame wraps within its own race-colour half")
	check(is_equal_approx(material.get_shader_parameter("frame_mix"), 0.5), "selection supplies a fractional blend between authored map ticks")
	check(rings._selected.position.is_equal_approx(Vector3(3, 0.03, -2)) and is_equal_approx(rings._selected.scale.x, rings.SPREAD), "ring placement and original footprint remain unchanged")
	check(rings._selected.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and rings._selected.gi_mode == GeometryInstance3D.GI_MODE_DISABLED and rings._selected.get_meta("raster_only"), "map rings cast no shadows, GI or traced geometry")
	check(is_equal_approx(rings.pulse_phase(rings.TICK * 0.5), 1.0 / 32.0) and is_equal_approx(rings.pulse_phase(rings.TICK * 16.0), 1.0), "danger pulse interpolates within ticks without changing its period or peak")
	rings.show_rings(0.01, 7, Vector3.ZERO, Vector2i.ONE, 7, Vector3.ZERO, Vector2i.ZERO)
	check(not rings._hover.visible and rings._selected.visible, "hover and selection never double-draw the same object")
	rings.hide_rings()
	check(not rings._selected.visible and not rings._hover.visible, "a modal or hidden map can hide both rings immediately")
	rings.free()

func _map_fixture(wet := false) -> ELAdventureMap:
	var map := ELAdventureMap.new()
	map.id = "generated-presentation-map"
	map.width = 4
	map.height = 4
	map.profile = ELProfile.new()
	map.profile.id = "el2"
	map.profile.terrain_tiles = ELTileSet.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://src/render/adventure_terrain.gdshader")
	var atlas := _solid(Color(0.42, 0.43, 0.34), 40)
	material.set_shader_parameter("tiles", atlas)
	material.set_shader_parameter("columns", 1)
	# The production atlas computes these dimensions as integers.
	material.set_shader_parameter("tile_side", 32)
	material.set_shader_parameter("pitch", 40)
	material.set_shader_parameter("tile_margin", 4)
	material.set_shader_parameter("atlas_size", Vector2(40, 40))
	var cells := PackedInt32Array()
	cells.resize(map.width * map.height)
	var plans: Array[Dictionary] = [{"offset": 0, "frames": 1, "water": wet, "layers": []}]
	map.profile.adventure_terrain_cache = {"map": map.id, "material": material, "atlas": atlas, "frames": 1, "combinations": 1,
		"cells": cells, "plans": plans, "water_format": Image.FORMAT_R8 if wet else Image.FORMAT_MAX}
	if wet:
		map.terrain.resize((map.width+1)*(map.height+1))
		map.terrain.fill(16)
		map.profile.adventure_terrain_cache.water_weights = _solid(Color(1, 0, 0, 1), 34)
	return map

func _waterline() -> void:
	var map := _map_fixture(true)
	for y in 5: map.terrain[5*y] = 4
	map.terrain[18] = 16 | ELTileSet.GREY
	map.terrain[24] = ELTileSet.BOG_KIND
	var depths := ELAdventureTerrain.shore_depth(map.terrain, Vector2i(5,5)).get_data()
	check(depths[0] == 0 and depths[1] == 8 and depths[2] == 16 and depths[18] == 11 and depths[24] == 0, "depth follows shore distance, including grey water and bog edges")
	var surface := ELAdventureScene.new()
	surface.map = map
	var terrain := ELAdventureTerrain.new()
	surface.add_child(terrain)
	terrain.build(map)
	var lake := surface.ground_position(2, 1)
	check(is_equal_approx(lake.y, ELAdventureMap.WATER_LEVEL), "water sits below the original land grade")
	check(map.surface_height(Vector2(0,1)) == 0 and map.surface_height(Vector2(4,4)) == 0, "land and bog retain their original grade")
	var ray := Vector3(1, -6, -2)
	var picked: Variant = surface.ground_intersection(lake-ray, ray.normalized())
	check(picked is Vector3 and picked.distance_to(lake) < 0.002, "an oblique click reaches the lowered water surface")
	var arrays := (terrain.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var aligned := true
	for i in range(0,ids.size(),3):
		var mid := (positions[ids[i]] + positions[ids[i+1]] + positions[ids[i+2]])/3.0
		var cell := Vector2(mid.x,-mid.z)/ELAdventureTerrain.CELL
		aligned = aligned and absf(mid.y-map.surface_height(cell)) < 0.001
	check(aligned and ids.size() > 4*4*6, "bank and water mesh triangles agree with object placement")
	surface.free()

func _map_materials() -> void:
	var map := _map_fixture()
	var template: ShaderMaterial = map.profile.adventure_terrain_cache.material
	template.set_shader_parameter("water_reflection_enabled", true)
	template.set_shader_parameter("water_reflection", _solid(Color.RED))
	template.set_shader_parameter("fog_enabled", true)
	var first := ELAdventureTerrain.new()
	var second := ELAdventureTerrain.new()
	root.add_child(first)
	root.add_child(second)
	check(first.build(map) and second.build(map), "two generated map views build from the same cached atlas")
	check(first.atlas == second.atlas and first.material != second.material and first.material != template, "cached atlas pixels are shared while each view owns its material")
	check(first.material.get_shader_parameter("tiles") == first.atlas
		and first.material.get_shader_parameter("columns") == 1
		and first.material.get_shader_parameter("atlas_size") == Vector2(40, 40),
		"a new scene keeps its atlas texture and layout")
	for uniform in ["tile_side", "pitch", "tile_margin"]:
		var value: Variant = first.material.get_shader_parameter(uniform)
		check(value is float and value == float(template.get_shader_parameter(uniform)),
			"%s keeps the original atlas dimension with the shader's float type" % uniform)
	check(first.material.get_shader_parameter("water_reflection") == null and not first.material.get_shader_parameter("water_reflection_enabled") and not first.material.get_shader_parameter("fog_enabled"), "a reopened map starts without stale reflection or fog bindings")
	first.material.set_shader_parameter("fog_enabled", true)
	first.set_detail(true)
	check(not second.material.get_shader_parameter("fog_enabled") and not second.material.get_shader_parameter("detail_enabled"), "fog/detail changes to one map do not alter another live view")
	var scene := ELAdventureScene.new()
	scene.map = map
	scene.terrain = first
	scene.sun = DirectionalLight3D.new()
	scene.add_child(scene.sun)
	scene.sun.rotation_degrees = ELAdventureScene.SUN_ROTATION + Vector3(0, 90, 0)
	scene.set_blob_shadows(true)
	check((first.material.get_shader_parameter("detail_sun") as Vector3).is_equal_approx(scene.sun.basis.z.normalized()), "map relief and water highlights follow the actual first-game sun rotation")
	check(not (first.material.get_shader_parameter("detail_sun") as Vector3).is_equal_approx(Vector3(0.6634, 0.6428, -0.3830)), "rotated first-game lighting no longer uses the second-game default direction")
	scene.sync_time_of_day(0.06)
	check(is_equal_approx(first.material.get_shader_parameter("time_of_day_gain"), 0.06) and second.material.get_shader_parameter("time_of_day_gain") == null, "night dims only the active map's painted terrain")
	scene.sun.set_meta("traced_shadow", true)
	scene.sync_time_of_day(0.06)
	check(is_equal_approx(first.material.get_shader_parameter("time_of_day_gain"), 1.0), "path tracing receives neutral terrain pixels for its own illumination")
	check(first.material.get_shader_parameter("traced_lighting"), "path tracing takes ownership of authored ground lamps")
	check(is_equal_approx(first.material.get_shader_parameter("reflection_light_gain"), 0.06), "path-traced water still accounts for the reflected viewport's existing night light")
	scene.sun.remove_meta("traced_shadow")
	scene.sync_time_of_day(0.06)
	check(is_equal_approx(first.material.get_shader_parameter("time_of_day_gain"), 0.06), "leaving path tracing restores raster night illumination")
	check(not first.material.get_shader_parameter("traced_lighting"), "leaving path tracing restores raster ground lamps")
	scene.sync_time_of_day(1.0)
	check(is_equal_approx(first.material.get_shader_parameter("time_of_day_gain"), 1.0), "disabling the cycle restores the original painted terrain")
	first.free()
	check(second.material.get_shader_parameter("water_reflection") == null and not second.material.get_shader_parameter("water_reflection_enabled"), "closing one view leaves the other map's reflection state intact")
	scene.terrain = null
	scene.free()
	second.free()

func _baked_night_light() -> void:
	var scene := ELAdventureScene.new()
	var source := StandardMaterial3D.new()
	source.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	source.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	source.albedo_color = Color(0.7, 0.6, 0.5)
	var material := scene.baked_light.material_for(source)
	var moving := scene.tree_wind.material_for(material, Vector3.ZERO)
	scene.baked_light.remember(moving)
	var fogged := scene._look_material(moving, 0.3, true, 0.5) as ShaderMaterial
	scene.sync_time_of_day(0.06)
	check(is_equal_approx(material.get_shader_parameter("time_of_day_gain"), 0.06)
		and is_equal_approx(moving.get_shader_parameter("time_of_day_gain"), 0.06)
		and is_equal_approx(fogged.get_shader_parameter("time_of_day_gain"), 0.06), "painted scenery, tree wind and fog copies share the current night illumination")
	check(source.albedo_color == Color(0.7, 0.6, 0.5) and ELAdventureBakedLight.base(ELTreeWind.base(moving)) == source, "night leaves authored albedo intact for traced bounces and other views")
	var copies := scene.baked_light._copies.size()
	for i in 100: scene.sync_time_of_day(0.06 + i * 0.009)
	check(scene.baked_light._copies.size() == copies, "a running cycle changes uniforms without creating a material per frame")
	var model := ELModel.new()
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	var glow := source.duplicate() as StandardMaterial3D
	glow.emission_enabled = true
	part.material_override = glow
	model.parts["glow"] = part
	model.add_child(part)
	scene.baked_light.dress(model)
	check(part.material_override == glow, "an explicitly emissive map object keeps its own light")
	var painted := MeshInstance3D.new()
	painted.mesh = BoxMesh.new()
	painted.material_override = source
	model.parts["painted"] = painted
	model.add_child(painted)
	var trunk := MeshInstance3D.new()
	trunk.mesh = BoxMesh.new()
	trunk.material_override = StandardMaterial3D.new()
	model.parts["trunk"] = trunk
	model.add_child(trunk)
	scene.baked_light.dress(model)
	check(painted.material_override is ShaderMaterial and trunk.material_override is StandardMaterial3D and part.material_override == glow,
		"mixed scenery dims painted leaves while preserving its lit trunk and explicit glow")
	model.free()
	scene.free()

func _blob_layer(scene: ELAdventureScene) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://src/render/adventure_blob_shadow.gdshader")
	material.set_shader_parameter("mask_texture", _solid(Color.WHITE))
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	instances.mesh = PlaneMesh.new()
	instances.instance_count = 1
	instances.set_instance_transform(0, Transform3D.IDENTITY)
	instances.set_instance_custom_data(0, Color(0.5, 0, 0, 0))
	scene.blobs = MultiMeshInstance3D.new()
	scene.blobs.multimesh = instances
	scene.blobs.material_override = material
	scene.blobs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(scene.blobs)
	return material

func _fog_and_pickups() -> void:
	var scene := ELAdventureScene.new()
	scene.map = _map_fixture()
	scene.terrain = ELAdventureTerrain.new()
	scene.add_child(scene.terrain)
	root.add_child(scene)
	scene.set_process(false)
	scene.terrain.build(scene.map)
	var shadow := _blob_layer(scene)
	var session := ELAdventureSession.new()
	session.map = scene.map
	session.explored.resize(16)
	session.explored.fill(2)
	var seen := session.explored.duplicate()
	session.fog = {"visible": seen, "revision": 1}
	scene.enable_fog(session)
	check(shadow.get_shader_parameter("fog_enabled") == true and shadow.get_shader_parameter("fog_from") == scene.terrain.material.get_shader_parameter("fog_from") and shadow.get_shader_parameter("fog_to") == scene.terrain.material.get_shader_parameter("fog_to"), "blob shadows share the terrain's exact fog masks")
	scene.fog_since = 0.6
	scene._sync_mist()
	check(is_equal_approx(shadow.get_shader_parameter("fog_fade"), scene.terrain.material.get_shader_parameter("fog_fade")), "blob and terrain fog use the same in-progress reveal fade")
	scene.enable_fog(null)
	check(not shadow.get_shader_parameter("fog_enabled") and not scene.terrain.material.get_shader_parameter("fog_enabled"), "turning fog off restores both ordinary terrain and blob shadows")
	var model := ELModel.new()
	scene.add_child(model)
	model.position = Vector3(2, 0, -2)
	model.scale = Vector3.ONE * 2.0
	scene.object_models[9] = model
	scene._blob_slots[9] = {"index": 0, "local": Transform3D(Basis.from_scale(Vector3(2, 1, 1)), Vector3(0.5, 0, 0)), "base": model.transform}
	check(scene.retire_pickup(9), "a visible generated pickup starts its existing retirement animation")
	scene._fade_pickups(scene.PICKUP_FADE * 0.5)
	var half: Transform3D = scene._blob_slots[9].placed
	check(is_equal_approx(half.basis.x.length(), 2.0) and is_equal_approx(half.origin.x, 2.5), "a modelled pickup's shadow shrinks and recentres with its figure")
	scene._fade_pickups(scene.PICKUP_FADE)
	check(not scene._blob_slots[9].present and scene._retiring_pickups.is_empty(), "the pickup's final frame removes its blob with the figure")
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = MultiMesh.new()
	instances.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	instances.multimesh.mesh = BoxMesh.new()
	instances.multimesh.instance_count = 1
	instances.set_meta(scene.PLACEMENT_REVISION, 0)
	scene.add_child(instances)
	var base := Transform3D(Basis.from_scale(Vector3.ONE * 2), Vector3(4, 0, -2))
	scene._instances[10] = [{"node": instances, "index": 0, "transform": base}]
	scene._blob_slots[10] = {"index": 0, "local": Transform3D(Basis.from_scale(Vector3(2, 1, 1)), Vector3(0.5, 0, 0)), "base": base}
	# Directly seed retirement to avoid dummy-renderer GPU instance readback.
	scene._retiring_pickups[10] = {"elapsed": 0.0, "basis": Basis.IDENTITY}
	scene._fade_pickups(scene.PICKUP_FADE * 0.5)
	var instanced_half: Transform3D = scene._blob_slots[10].placed
	check(is_equal_approx(instanced_half.basis.x.length(), 2.0) and is_equal_approx(instanced_half.origin.x, 4.5), "an instanced pickup's independently batched shadow follows the same shrink")
	scene.free()

func _stage(title: String) -> Dictionary:
	root.size = Vector2i(960, 640)
	var stage := Node3D.new()
	root.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.16, 0.18, 0.21)
	stage.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.0
	stage.add_child(camera)
	camera.position = Vector3(0, 8, 0)
	camera.look_at(Vector3.ZERO, Vector3.FORWARD)
	camera.current = true
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.76, 0.77, 0.73)
	ground.material_override = material
	stage.add_child(ground)
	var overlay := CanvasLayer.new()
	stage.add_child(overlay)
	var label := Label.new()
	label.text = "Generated map fixture: " + title + "\nSynthetic art only; original game assets are not loaded."
	label.position = Vector2(22, 18)
	label.add_theme_color_override("font_color", Color(0.12, 0.16, 0.20))
	label.add_theme_font_size_override("font_size", 18)
	overlay.add_child(label)
	return {"stage": stage, "camera": camera, "ground": ground, "label": label}

func _ring_atlas() -> ImageTexture:
	var image := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	# Deliberately wrong RGB under zero alpha catches fringe contamination.
	image.fill(Color(1, 0, 1, 0))
	for frame in 32:
		for y in 64:
			for x in 64:
				var uv := (Vector2(x, y) + Vector2.ONE * 0.5) / 64.0 - Vector2.ONE * 0.5
				var radius := uv.length()
				var angle := atan2(uv.y, uv.x) - TAU * frame / 32.0
				var band := 1.0 - smoothstep(0.018, 0.036, absf(radius - 0.33))
				var teeth := (1.0 - smoothstep(0.016, 0.032, absf(radius - 0.395))) * pow(maxf(cos(angle * 7.0), 0.0), 3.0)
				var opacity := maxf(band, teeth)
				if opacity > 0.0: image.set_pixel(frame % 8 * 64 + x, frame / 8 * 64 + y, Color(1.0, 0.70, 0.18, opacity))
	# Solid green in the other race half makes incorrect wrap/edge taps obvious.
	image.fill_rect(Rect2i(0, 256, 512, 256), Color(0, 1, 0, 1))
	return ImageTexture.create_from_image(image)

func _selection_render() -> void:
	var fixture := _stage("selection interpolation and contour")
	var rings := _rings(_ring_atlas())
	fixture.stage.add_child(rings)
	rings.colour = 2
	var material := rings._selected.material_override as ShaderMaterial
	rings._clock = 31.0 * rings.TICK
	rings._place(rings._selected, true, Vector3.ZERO, Vector2i.ZERO, 1.0, 1.0, 31)
	material.set_shader_parameter("outline_strength", 0.0)
	var first := await _frame("map_selection_frame31")
	rings._clock = 31.5 * rings.TICK
	rings._place(rings._selected, true, Vector3.ZERO, Vector2i.ZERO, 1.0, 1.0, 31)
	material.set_shader_parameter("outline_strength", 0.0)
	var middle := await _frame("map_selection_interpolated")
	rings._clock = 0.0
	rings._place(rings._selected, true, Vector3.ZERO, Vector2i.ZERO, 1.0, 1.0, 0)
	material.set_shader_parameter("outline_strength", 0.0)
	var last := await _frame("map_selection_frame0")
	var whole := _difference(first, last)
	check(whole > 0.001 and _difference(first, middle) > whole * 0.15 and _difference(middle, last) > whole * 0.15,
		"rendered selection has an intermediate pose between the last and first authored frames")
	var wrong_colour := 0
	for y in range(100, 600, 2):
		for x in range(120, 840, 2):
			var colour := middle.get_pixel(x, y)
			if colour.g > colour.r + 0.08 or colour.b > colour.g + 0.02: wrong_colour += 1
	check(wrong_colour == 0, "interpolation leaks neither the next race colour nor transparent magenta RGB")
	material.set_shader_parameter("outline_strength", 0.44)
	var outlined := await _frame("map_selection_contour")
	check(_difference(last, outlined) > 0.0001, "a rendered contour improves the original artwork's edge separation")
	check(_colour_delta(last.get_pixel(480, 320), outlined.get_pixel(480, 320)) < 0.005, "the contour leaves the ring's empty centre transparent")
	fixture.stage.free()
	await process_frame

func _fog_render() -> void:
	var fixture := _stage("a ground shadow fading through fog")
	var scene := ELAdventureScene.new()
	scene.set_process(false)
	fixture.stage.add_child(scene)
	var material := _blob_layer(scene)
	var radial := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var uv := (Vector2(x, y) + Vector2.ONE * 0.5) / 64.0 - Vector2.ONE * 0.5
			radial.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(0.12, 0.49, uv.length())))
	radial.generate_mipmaps()
	material.set_shader_parameter("mask_texture", ImageTexture.create_from_image(radial))
	scene.blobs.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(1.8, 1, 1.8)), Vector3(0, 0.02, 0)))
	material.set_shader_parameter("fog_enabled", true)
	material.set_shader_parameter("fog_size", Vector2i.ONE)
	material.set_shader_parameter("fog_from", _solid(Color.WHITE, 2))
	material.set_shader_parameter("fog_to", _solid(Color.BLACK, 2))
	material.set_shader_parameter("fog_fade", 0.0)
	var hidden := await _frame("map_shadow_fog_hidden")
	material.set_shader_parameter("fog_fade", 0.5)
	var revealing := await _frame("map_shadow_fog_revealing")
	material.set_shader_parameter("fog_fade", 1.0)
	var clear := await _frame("map_shadow_fog_clear")
	var light_hidden := hidden.get_pixel(480, 320).r
	var light_revealing := revealing.get_pixel(480, 320).r
	var light_clear := clear.get_pixel(480, 320).r
	check(light_clear + 0.08 < light_revealing and light_revealing + 0.08 < light_hidden, "rendered blob fades gradually with fog instead of appearing at full darkness")
	scene.blobs.hide()
	var none := await _frame("map_shadow_disabled")
	check(_difference(hidden, none) < 0.001, "complete fog cover hides the entire blob exactly")
	fixture.stage.free()
	await process_frame

func _reflection_render() -> void:
	var fixture := _stage("bounded, antialiased water reflections")
	fixture.ground.hide()
	var map := _map_fixture(true)
	var terrain := ELAdventureTerrain.new()
	fixture.stage.add_child(terrain)
	terrain.build(map)
	var camera: Camera3D = fixture.camera
	camera.position = Vector3(4, 5, 2)
	camera.look_at(Vector3(4, 0, -4))
	camera.frustum_offset = Vector2(0.12, -0.08)
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.position = Vector3(4, 0.9, -4)
	box.scale = Vector3(1.1, 1.8, 1.1)
	box.layers = 1 | terrain.REFLECTION_LAYER
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color(0.86, 0.24, 0.12)
	box.material_override = look
	fixture.stage.add_child(box)
	var previous := root.msaa_3d
	root.msaa_3d = Viewport.MSAA_4X
	terrain.set_water(true)
	await _frame("map_water_reflection")
	check(terrain._reflection != null and terrain._mirror_active, "visible generated water starts its own reflected viewport")
	if terrain._reflection != null:
		check(terrain._reflection.msaa_3d == Viewport.MSAA_2X and terrain._reflection.size.x <= 1024 and terrain._reflection.size.y <= 1024, "reflection AA is capped at 2x and resolution stays bounded")
		check(terrain._mirror_camera.frustum_offset == Vector2(-0.12, -0.08), "asymmetric camera projection mirrors its horizontal frustum offset")
		check(is_equal_approx(terrain._mirror_camera.global_position.y + camera.global_position.y, 2.0 * ELAdventureMap.WATER_LEVEL), "reflections mirror around the waterline")
		var reflected := terrain._reflection.get_texture().get_image()
		var visible_pixels := 0
		for y in range(0, reflected.get_height(), 2):
			for x in range(0, reflected.get_width(), 2):
				var colour := reflected.get_pixel(x, y)
				if colour.a > 0.3 and colour.r > colour.g + 0.1: visible_pixels += 1
		check(visible_pixels > 30, "the actual reflected framebuffer contains the generated figure")
		var reflected_viewport := terrain._reflection
		fixture.stage.remove_child(terrain)
		check(not terrain._mirror_active and terrain.material.get_shader_parameter("water_reflection") == null, "removing a map releases its live reflection sampler")
		fixture.stage.add_child(terrain)
		terrain._update_water_reflection()
		check(terrain._mirror_active and terrain._reflection == reflected_viewport and terrain.material.get_shader_parameter("water_reflection") == reflected_viewport.get_texture(), "a re-entered map rebinds its existing reflection viewport")
		check(terrain._reflection.world_3d == camera.get_world_3d(), "resumed reflection uses the source camera's current world")
		var isolated := SubViewport.new()
		isolated.size = Vector2i(320, 240)
		isolated.own_world_3d = true
		fixture.stage.add_child(isolated)
		var other_camera := Camera3D.new()
		isolated.add_child(other_camera)
		other_camera.transform = camera.transform
		other_camera.current = true
		terrain.reparent(isolated)
		terrain._update_water_reflection()
		check(terrain._mirror_active and terrain._reflection.world_3d == other_camera.get_world_3d() and terrain._reflection.world_3d != camera.get_world_3d(), "moving a map to another World3D updates its reused reflection scene")
		terrain.reparent(fixture.stage)
		terrain._update_water_reflection()
		isolated.free()
		root.msaa_3d = Viewport.MSAA_DISABLED
		terrain._update_water_reflection()
		check(terrain._reflection.msaa_3d == Viewport.MSAA_DISABLED, "AA off also disables reflection multisampling")
		terrain.hide()
		check(not terrain._mirror_active and terrain._reflection.render_target_update_mode == SubViewport.UPDATE_DISABLED and not terrain.material.get_shader_parameter("water_reflection_enabled"), "a hidden map stops its reflection viewport and clears sampling")
		terrain.show()
		terrain.set_water(true)
		terrain.set_water(false)
		check(not terrain._mirror_active and not terrain.is_processing(), "water off stops reflected rendering and update work")
	root.msaa_3d = previous
	fixture.stage.free()
	await process_frame

func _night_render() -> void:
	var fixture := _stage("painted night light without dimming emissions")
	var scene := ELAdventureScene.new()
	fixture.stage.add_child(scene)
	scene.set_process(false)
	var source := fixture.ground.material_override as StandardMaterial3D
	fixture.ground.material_override = scene.baked_light.material_for(source)
	var glow := MeshInstance3D.new()
	glow.mesh = BoxMesh.new()
	glow.position = Vector3(1.5, 0.6, 0)
	var emission := StandardMaterial3D.new()
	emission.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emission.albedo_color = Color(0.82, 0.3, 0.12)
	glow.material_override = emission
	fixture.stage.add_child(glow)
	var day := await _frame("map_baked_day")
	scene.sync_time_of_day(0.06)
	var night := await _frame("map_baked_night")
	var original := day.get_pixel(480, 320)
	var expected := (original.srgb_to_linear() * 0.06).linear_to_srgb()
	check(_colour_delta(night.get_pixel(480, 320), expected) < 0.035, "painted scenery darkens by a linear illumination gain in the active renderer")
	var point := Vector2i((fixture.camera as Camera3D).unproject_position(glow.position) * Vector2(root.size) / root.get_visible_rect().size)
	check(day.get_pixelv(point).r > 0.7 and _colour_delta(day.get_pixelv(point), night.get_pixelv(point)) < 0.005, "night leaves independent luminous geometry unchanged")
	fixture.ground.hide()
	glow.hide()
	scene.map = _map_fixture()
	scene.terrain = ELAdventureTerrain.new()
	scene.add_child(scene.terrain)
	scene.terrain.build(scene.map)
	fixture.camera.position = Vector3(4, 8, -4)
	fixture.camera.look_at(Vector3(4, 0, -4), Vector3.FORWARD)
	scene.sync_time_of_day(1.0)
	var ground_day := await _frame("map_terrain_day")
	scene.sync_time_of_day(0.06)
	var ground_night := await _frame("map_terrain_night")
	expected = (ground_day.get_pixel(480, 320).srgb_to_linear() * 0.06).linear_to_srgb()
	check(_colour_delta(ground_night.get_pixel(480, 320), expected) < 0.035, "painted ground uses the same linear night gain without a screen filter")
	var lamps := PackedVector4Array()
	lamps.resize(64)
	lamps[0] = Vector4(4, 4, 10, 0)
	lamps[1] = Vector4(0.2, 0, 0, 0)
	scene.terrain.material.set_shader_parameter("ground_light_count", 1)
	scene.terrain.material.set_shader_parameter("ground_lights", lamps)
	scene.terrain.material.set_shader_parameter("ground_light_falloff", _solid(Color.WHITE))
	var lamp_night := await _frame("map_terrain_night_lamp")
	scene.sync_time_of_day(1.0)
	var lamp_day := await _frame("map_terrain_day_lamp")
	var night_added := lamp_night.get_pixel(480, 320).r - ground_night.get_pixel(480, 320).r
	var day_added := lamp_day.get_pixel(480, 320).r - ground_day.get_pixel(480, 320).r
	check(night_added > 0.15 and absf(night_added - day_added) < 0.025, "an authored ground lamp keeps its brightness as the daylight fades")
	# Painted ground lights remain active with tracing. Object lamps do not.
	scene.terrain.material.set_shader_parameter("ground_light_count", 0)
	lamps.resize(16)
	lamps[0] = Vector4(4, 2, -4, 10)
	lamps[1] = Vector4(0.7, 0, 0, 0)
	scene.terrain.material.set_shader_parameter("object_light_count", 1)
	scene.terrain.material.set_shader_parameter("object_lights", lamps)
	var object_day := await _frame("map_terrain_object_lamp")
	check(object_day.get_pixel(480, 320).r > ground_day.get_pixel(480, 320).r + 0.05, "an object lamp lights the raster terrain")
	scene.sun = DirectionalLight3D.new()
	scene.add_child(scene.sun)
	scene.sun.set_meta("traced_shadow", false)
	scene.sync_time_of_day(0.06)
	var trace_input := await _frame("map_terrain_trace_input")
	check(_colour_delta(trace_input.get_pixel(480, 320), ground_day.get_pixel(480, 320)) < 0.01, "the tracer receives unlit terrain without a second raster copy of object lamps")
	fixture.stage.free()
	await process_frame

func _frame(label: String) -> Image:
	for frame in 5: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			var directory := arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(directory)
			image.save_png(directory.path_join("%s_%s.png" % [RenderingServer.get_current_rendering_method(), label]))
	return image

func _difference(a: Image, b: Image) -> float:
	var total := 0.0
	var count := 0
	for y in range(100, 600, 2):
		for x in range(120, 840, 2):
			total += _colour_delta(a.get_pixel(x, y), b.get_pixel(x, y))
			count += 1
	return total / maxf(1, count)

func _colour_delta(a: Color, b: Color) -> float:
	return (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
