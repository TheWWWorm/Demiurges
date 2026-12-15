extends SceneTree
## Synthetic checks of arena ground detail, water, mist and bundled sky masks.
## No installed profiles are mounted and no preferences are read or written.
##
##   godot --headless --path game --script ../tools/arena_presentation_check.gd
##
## To exercise the actual shaders, use a windowed renderer and append
## -- --render --shots=/absolute/output/folder. The pictures are synthetic
## material fixtures, not screenshots of either original game's arenas.

var failures: Array[String] = []
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var fixture := _fixture()
	var arena: ELArena = fixture.arena
	var ground: MeshInstance3D = fixture.ground
	var original: Material = ground.material_override
	var grain: Texture2D = fixture.grain
	var original_bytes := grain.get_image().get_data()
	arena.set_detail(true)
	var detail := ground.material_override as ShaderMaterial
	check(detail != null and detail != original, "terrain detail installs its own material")
	check(detail.get_shader_parameter("base_texture") == fixture.albedo, "ground detail keeps the authored base texture")
	check(detail.get_shader_parameter("detail_texture") == grain, "ground detail uses the provided grain texture")
	check(grain.get_image().get_data() == original_bytes and grain.get_width() == 64, "finding the neutral grain leaves its pixels and size intact")
	arena.set_detail(false)
	check(ground.material_override == original, "turning detail off restores the exact original material")
	arena.set_detail(true)
	check(ground.material_override == detail and arena._detail_materials.size() == 1, "repeated toggles reuse one detail material")
	check(arena._lit_materials.count(detail) == 1, "repeated toggles register detail lighting once")
	_sun_shadow_checks(arena)
	_sky_light_checks()
	_sky_phase_checks()
	_sky_mask_checks()
	_edge_fade_checks()
	_environment_material_checks()

	var fog := ELArena.GroundFog.new()
	fog.build(Color(0.67, 0.70, 0.69, 0.39), 0.0)
	arena.add_child(fog)
	arena._ground_fog = fog
	var sea := MeshInstance3D.new()
	sea.mesh = PlaneMesh.new()
	sea.material_override = ShaderMaterial.new()
	sea.material_override.shader = ELArena.SEA_SHADER
	arena.add_child(sea)
	arena._sea = sea
	arena._atmosphere_reference = arena._surface_light()
	arena._sync_light()
	var sea_material := sea.material_override as ShaderMaterial
	var fog_material := fog.material_override as ShaderMaterial
	check((sea_material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(Vector3.ONE), "water preserves its palette at the authored light level")
	check((sea_material.get_shader_parameter("scene_sky_gain") as Vector3).is_equal_approx(Vector3.ONE), "reflected skies preserve the authored daytime water palette")
	check((fog_material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(Vector3.ONE), "mist preserves its palette at the authored light level")
	var mist_colour: Color = fog_material.get_shader_parameter("fog_colour")
	var mist_wake: Texture2D = fog_material.get_shader_parameter("wake_mask")
	var ambient := arena.environment_settings.ambient_light_energy
	var sunlight := arena.light.light_energy
	arena.environment_settings.ambient_light_energy = ambient * 0.25
	arena.light.light_energy = sunlight * 0.25
	arena._sync_light()
	check((sea_material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(Vector3.ONE * 0.25), "water follows a quarter-strength light in linear space")
	check((sea_material.get_shader_parameter("scene_sky_gain") as Vector3).is_equal_approx(ELArena.sky_gain(Vector3.ONE * 0.25)), "water reflections follow the same darker exposure as the visible sky")
	check((fog_material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(Vector3.ONE * 0.25), "mist follows the same live light change")
	check(fog_material.get_shader_parameter("fog_colour") == mist_colour and fog_material.get_shader_parameter("wake_mask") == mist_wake, "lighting leaves mist density, palette and creature wake texture intact")
	arena.environment_settings.ambient_light_energy = 0.0
	arena.light.light_energy = 0.0
	arena._sync_light()
	check((sea_material.get_shader_parameter("scene_light_gain") as Vector3).is_zero_approx(), "fully extinguished scene light does not leave bright sea behind")
	check((fog_material.get_shader_parameter("scene_light_gain") as Vector3).is_zero_approx(), "fully extinguished scene light does not leave luminous mist behind")
	arena.environment_settings.ambient_light_energy = ambient
	arena.light.light_energy = sunlight
	arena._sync_light()
	check((sea_material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(Vector3.ONE), "the water palette recovers after scene light returns")
	check((sea_material.get_shader_parameter("scene_sky_gain") as Vector3).is_equal_approx(Vector3.ONE), "reflected skies recover their original exposure after scene light returns")
	var sun_colour := arena.light.light_color
	arena.light.light_color = Color(1.0, 0.4, 0.2)
	arena._sync_light()
	var tinted: Vector3 = sea_material.get_shader_parameter("scene_light_gain")
	check(tinted.y < tinted.x and tinted.z < tinted.x, "a sun-only colour change tints water even with unchanged ambient light")
	arena.light.light_color = sun_colour
	arena.environment_settings.set_meta(ELEffectLook.TRACED, true)
	arena.set_secondary_traced(true)
	arena.light.shadow_enabled = false
	arena._sync_light()
	check((sea_material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(Vector3.ONE), "switching to traced shadows does not recolour the atmosphere")
	arena.environment_settings.remove_meta(ELEffectLook.TRACED)
	arena.set_secondary_traced(false)
	arena.light.shadow_enabled = true
	arena._sync_light()
	check((fog_material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(Vector3.ONE), "restoring raster shadows preserves the mist palette")
	var before_sun: Vector3 = sea_material.get_shader_parameter("sun_direction")
	arena.light.rotation.x += 0.15
	arena._sync_light()
	check(not (sea_material.get_shader_parameter("sun_direction") as Vector3).is_equal_approx(before_sun), "water highlights follow a changed sun direction even if ambient colour stays fixed")
	check(ELArena.atmosphere_gain(Vector3(8, 0, 0.3), Vector3(0, 0.2, 0.3)).is_finite(), "a black authored light channel produces finite atmosphere colour")
	check(ELArena.atmosphere_gain(Vector3(8, 8, 8), Vector3.ONE).is_equal_approx(Vector3.ONE * 2.0), "an extreme light flash is bounded")
	check(ELArena.atmosphere_gain(Vector3.ZERO, Vector3.ZERO).is_equal_approx(Vector3.ONE), "an all-black reference has a stable neutral ratio")
	var ocean := ELArena._sea_surface(PackedVector3Array([Vector3.ZERO, Vector3.RIGHT*4, Vector3.BACK*4]),
		PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN]), PackedInt32Array([0,1,2]))
	var sea_vertices: PackedVector3Array = ocean[Mesh.ARRAY_VERTEX]
	var sea_uv: PackedVector2Array = ocean[Mesh.ARRAY_TEX_UV]
	var matches := sea_vertices.size() > 3
	for i in sea_vertices.size():
		var vertex := sea_vertices[i]
		matches = matches and (sea_uv[i]*4).is_equal_approx(Vector2(vertex.x,vertex.z))
	check(matches, "sea subdivision preserves the painted mapping under moving waves")
	var deck := MeshInstance3D.new()
	var authored := PlaneMesh.new()
	var split := ArrayMesh.new()
	arena._ship_surface = deck
	arena._ship_original_mesh = authored
	arena._ship_deck_mesh = split
	arena.set_water(true)
	check(deck.mesh == split and sea.visible, "enhanced water selects the deck-only surface and shows the sea")
	arena.set_water(false)
	check(deck.mesh == authored and not sea.visible, "water off restores the complete original surface")
	deck.free()
	arena.free()
	_hanging_scenery_checks()
	if OS.get_cmdline_user_args().has("--render"):
		if DisplayServer.get_name() == "headless":
			check(false, "shader probes require a real renderer; do not use --headless with --render")
		else:
			await _render_probes()
	print("ARENA PRESENTATION: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

## A tall piece of scenery: one box part spanning `low` to `high` (arena space).
func _scenery(arena: ELArena, low: Vector3, high: Vector3) -> ELModel:
	var model := ELModel.new()
	arena.add_child(model)
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = high - low
	part.mesh = box
	part.position = (low + high) * 0.5
	model.add_child(part)
	model.parts.body = part
	arena._camera_obstacles.append(model)
	return model

## Banners hanging over the fight (the White Lord's hall) give way to the
## battle camera wherever they cover a hero's or a creature's place (player
## report: a banner across the enemy's creatures); a tree crown or a pillar
## standing on the ground keeps the older corridor test.
func _hanging_scenery_checks() -> void:
	var arena := ELArena.new()
	root.add_child(arena)
	var hero: Vector3 = ELMeleePlayback.hero_position(1)
	var camera := Vector3(-20, 12, 0)
	# On the line from the camera to the far hero's chest, short of the target line.
	var across := camera.lerp(hero + Vector3(0, 1.5, 0), 0.75)
	var covering := _scenery(arena, across - Vector3(0.3, 1.0, 0.6), across + Vector3(0.3, 5.0, 0.6))
	var aside := _scenery(arena, Vector3(0, 3, 20), Vector3(0.6, 10, 21.2))
	var crown := _scenery(arena, across - Vector3(4, 0, 4) + Vector3(0, 0.2, 0), across + Vector3(4, 6, 4))
	var pillar := _scenery(arena, Vector3(-8, 0, 6), Vector3(-7.4, 10, 6.6))
	var hanging := arena._hanging_models()
	check(hanging.has(covering) and hanging.has(aside), "slender scenery hung clear of the ground counts as hanging over the fight")
	check(not hanging.has(crown) and not hanging.has(pillar), "wide crowns and pillars standing on the ground do not")
	arena.clear_camera_view(camera, Vector3(0, 0, 8))
	check(not covering.visible, "a hanging banner between the camera and a hero's place is hidden")
	check(aside.visible and pillar.visible, "hanging scenery clear of every place stays in view")
	arena.clear_camera_view(Vector3(20, 12, 0), Vector3(0, 0, 8))
	check(covering.visible, "the banner returns once the camera no longer looks through it")
	arena.free()

func _texture(colour: Color, grain := false) -> ImageTexture:
	var image := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
	image.fill(colour)
	if grain:
		for y in 64:
			for x in 64:
				var grain_value := 0.5 + 0.22 * sin(x * TAU / 16.0) * cos(y * TAU / 12.8) + 0.08 * sin((x + y) * TAU / 8.0)
				image.set_pixel(x, y, Color(grain_value, grain_value, grain_value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _fixture() -> Dictionary:
	var arena := ELArena.new()
	var profile := ELProfile.new()
	var grain := _texture(Color.WHITE, true)
	profile._textures[ELArchive.key("CombatScenes/probe-grain")] = grain
	arena._profile = profile
	arena.definition = {"DetailTextureName": "probe-grain", "DetailTextureTileSize": 2.0}
	var ground := ELModel.new()
	arena._ground = ground
	arena.add_child(ground)
	var part := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	part.mesh = plane
	var albedo := _texture(Color(0.38, 0.33, 0.24))
	var base := ShaderMaterial.new()
	base.shader = ELArena.LIT_SHADER
	base.set_shader_parameter("albedo_texture", albedo)
	base.set_shader_parameter("albedo_tint", Color.WHITE)
	base.set_shader_parameter("alpha_cutoff", 0.5)
	part.material_override = base
	part.set_meta("albedo", albedo)
	ground.add_child(part)
	ground.parts.surface = part
	arena._lit_materials.append(base)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.025, 0.03, 0.04)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	world.environment.ambient_light_energy = 0.25
	arena.environment_settings = world.environment
	arena._background_reference = world.environment.background_color
	arena.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	light.light_color = Color(1.0, 0.92, 0.8)
	light.light_energy = 0.75
	arena.light = light
	arena.add_child(light)
	root.add_child(arena)
	return {"arena": arena, "ground": part, "albedo": albedo, "grain": grain}

## Ordinary imported scenery reflects light even though its FIG calls it
## Magic. Actual emitted light and unrelated scenery retain their treatment.
func _environment_material_checks() -> void:
	var water := StandardMaterial3D.new()
	water.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	check(ELArena.reflected_water("coob69", "CombatScenes/Alpha32/W_Ani1", water), "the imported waterfall receives scene light despite its Magic material")
	check(ELArena.reflected_water("COOB70", "CombatScenes\\Alpha32\\W_Ani2", water), "the matching upper stream receives scene light in either edition")
	check(ELArena.reflected_water("coob250", "CombatScenes/Alpha32/W_Ani4", water)
		and ELArena.reflected_water("coob251", "CombatScenes/Alpha32/W_Ani3", water), "the second blue arena's waterfall and upper stream receive scene light")
	check(not ELArena.reflected_water("coob69", "CombatScenes/Alpha32/Lava", water)
		and not ELArena.reflected_water("coob99", "CombatScenes/Alpha32/W_Ani1", water), "unrelated luminous scenery is not classified as ordinary water")
	water.emission_enabled = true
	check(not ELArena.reflected_water("coob69", "CombatScenes/Alpha32/W_Ani1", water), "explicitly emissive custom water retains its light")
	water.emission_enabled = false
	water.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	check(not ELArena.reflected_water("coob69", "CombatScenes/Alpha32/W_Ani1", water), "additive glow is never converted to reflected water")
	var city := StandardMaterial3D.new()
	city.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	city.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	city.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	check(ELArena.reflected_scenery("COOB600", "CombatScenes\\Mask\\Chaots_Obj00", city)
		and ELArena.reflected_scenery("coob606", "CombatScenes/Mask/Chaots_Obj01", city)
		and ELArena.reflected_scenery("coob500", "CombatScenes/Synth_Obj01", city)
		and ELArena.reflected_scenery("coob509", "CombatScenes/Mask/Synth_Obj00", city), "verified city walls, stairs and palms receive scene light")
	check(not ELArena.reflected_scenery("coob600", "CombatScenes/Mask/MagicFire", city)
		and not ELArena.reflected_scenery("spell", "CombatScenes/Mask/Chaots_Obj00", city), "unknown fullbright art and non-scenery effects keep their authored light")
	city.emission_enabled = true
	check(not ELArena.reflected_scenery("coob600", "CombatScenes/Mask/Chaots_Obj00", city), "explicitly emissive custom city surfaces retain their light")
	city.emission_enabled = false
	city.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	check(not ELArena.reflected_scenery("coob600", "CombatScenes/Mask/Chaots_Obj00", city), "additive city effects retain their glow")
	var part := MeshInstance3D.new()
	part.mesh = QuadMesh.new()
	var lit := ShaderMaterial.new()
	lit.shader = ELArena.LIT_BLEND_SHADER
	part.material_override = lit
	var texture := _texture(Color(0.5, 0.8, 0.9))
	part.set_meta("albedo", texture)
	var tracer := ELPathTracing.new()
	check(tracer._surface(part).is_empty(), "the lit translucent waterfall is not an emissive surface in path tracing")
	lit.shader = ELArena.LIT_SHADER
	var city_surface := tracer._surface(part)
	check((int(city_surface.flags) & ELPathTracing.SURFACE_SCENERY) != 0
		and (int(city_surface.flags) & (ELPathTracing.SURFACE_FULLBRIGHT | ELPathTracing.SURFACE_EMISSION)) == 0, "city geometry is a light receiver rather than an emitter in path tracing")
	water.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	water.emission_enabled = true
	water.albedo_texture = texture
	part.material_override = water
	check((int(tracer._surface(part).flags) & ELPathTracing.SURFACE_EMISSION) != 0, "genuine fullbright emission still reaches the path tracer")
	part.free()
	tracer.free()

## The sky must follow scene illumination even in arenas without water or
## ground mist. These materials model the atlas, clouds, overlay and distant
## backdrop pieces; their coverage and scrolling are independent of light.
func _sky_light_checks() -> void:
	var monotonic := true
	var previous := 0.0
	var largest_step := 0.0
	for i in 1001:
		var shown := ELArena.sky_gain(Vector3.ONE * (i / 1000.0)).x
		monotonic = monotonic and shown >= previous
		largest_step = maxf(largest_step, shown - previous)
		previous = shown
	check(monotonic and largest_step < 0.0023, "sky exposure brightens and darkens smoothly through dawn and dusk")
	var midnight := ELArena.sky_gain(Vector3.ONE * 0.073)
	check(midnight.x > 0.001 and midnight.x < 0.004, "white daylight clouds retain their dark exposure independently of stronger night fill")
	var tinted := Vector3(0.1, 0.2, 0.3)
	check(ELArena.sky_gain(tinted).normalized().is_equal_approx(tinted.normalized())
		and ELArena.sky_gain(Vector3.ONE) == Vector3.ONE
		and ELArena.sky_gain(Vector3.ONE * 2.0) == Vector3.ONE * 2.0, "sky exposure preserves light hue, exact daylight and bright flashes")
	var fixture := _fixture()
	var arena: ELArena = fixture.arena
	var sky := arena._sky_material(_texture(Color(0.7, 0.8, 0.9)))
	var clouds := arena._sky_material(_texture(Color.WHITE), true)
	var authored := Color(0.8, 0.9, 1.0, 0.37)
	clouds.set_shader_parameter("albedo_tint", authored)
	clouds.set_shader_parameter("uv_offset", Vector2(0.3, 0.0))
	clouds.render_priority = 2
	var distant := ShaderMaterial.new()
	distant.shader = ELArena.BACKDROP_SHADER
	arena._unlit[sky] = distant
	arena._backdrop_reference = Color(0.3, 0.4, 0.6)
	arena._atmosphere_reference = arena._surface_light()
	var background := arena.environment_settings.background_color
	var ambient := arena.environment_settings.ambient_light_energy
	var sunlight := arena.light.light_energy
	arena._sync_light()
	check(sky.get_shader_parameter("scene_light_gain") == Vector3.ONE and clouds.get_shader_parameter("albedo_tint") == authored, "painted skies preserve exact authored daylight tints")
	arena.environment_settings.ambient_light_energy = ambient * 0.25
	arena.light.light_energy = sunlight * 0.25
	arena._sync_light()
	var sky_light := ELArena.sky_gain(Vector3.ONE * 0.25)
	check((sky.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(sky_light), "sky materials use their stronger low-light response without water or mist")
	check(clouds.get_shader_parameter("albedo_tint") == authored and clouds.get_shader_parameter("uv_offset") == Vector2(0.3, 0.0) and clouds.render_priority == 2, "sky lighting preserves cloud coverage, scrolling and draw order")
	check((distant.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(sky_light), "distant backdrop pieces darken with the sky atlas")
	check(arena.backdrop_colour.is_equal_approx(arena._backdrop_reference * Color(sky_light.x, sky_light.y, sky_light.z)), "path-traced reflections receive the same darkened linear backdrop colour")
	check(arena.environment_settings.background_color.is_equal_approx(ELArena.atmosphere_colour(background, sky_light)), "uncovered background follows the same sky exposure")
	arena.environment_settings.ambient_light_energy = 0.0
	arena.light.light_energy = 0.0
	arena._sync_light()
	check((sky.get_shader_parameter("scene_light_gain") as Vector3).is_zero_approx() and arena.backdrop_colour == Color.BLACK, "extinguished lighting leaves no bright sky or reflection")
	arena.environment_settings.ambient_light_energy = ambient
	arena.light.light_energy = sunlight
	arena._sync_light()
	check(sky.get_shader_parameter("scene_light_gain") == Vector3.ONE and clouds.get_shader_parameter("albedo_tint") == authored and arena.environment_settings.background_color == background, "restoring scene light restores original sky and background colours")
	check(arena.backdrop_colour == arena._backdrop_reference, "the reflected backdrop returns to its authored average")
	arena.moving_layers.append(clouds)
	arena.layer_speeds.append(0.2)
	arena._process(0.5)
	check((clouds.get_shader_parameter("uv_offset") as Vector2).is_equal_approx(Vector2(0.4, 0.0)), "cloud layers keep scrolling with the lighting shader")
	arena.free()

func _render_probes() -> void:
	root.size = Vector2i(960, 640)
	var fixture := _fixture()
	var arena: ELArena = fixture.arena
	var camera := Camera3D.new()
	arena.add_child(camera)
	camera.position = Vector3(0.0, 5.0, 6.0)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	arena.set_detail(true)
	arena._sync_light()
	var material := fixture.ground.material_override as ShaderMaterial
	material.set_shader_parameter("detail_height", 0.0)
	var flat := await _frame("terrain_grain")
	material.set_shader_parameter("detail_height", 0.028)
	var relief := await _frame("terrain_relief")
	check(_difference(flat, relief) > 0.0001, "rendered surface relief changes the floor's directional shading")
	check(absf(_brightness(flat) - _brightness(relief)) < 0.04, "rendered relief preserves the overall ground brightness")
	var sky_material := arena._sky_material(fixture.albedo)
	arena._atmosphere_reference = arena._surface_light()
	fixture.ground.material_override = sky_material
	var sky := await _frame("sky_day")
	var ambient := arena.environment_settings.ambient_light_energy
	var sunlight := arena.light.light_energy
	arena.environment_settings.ambient_light_energy = ambient * 0.25
	arena.light.light_energy = sunlight * 0.25
	var dark_sky := await _frame("sky_dimmed")
	# Compare with a separately CPU-baked linear exposure through the same
	# renderer. Compatibility's low-value output conversion does not roundtrip
	# exact sRGB, even for an unshaded constant colour.
	var baked_sky := StandardMaterial3D.new()
	baked_sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	baked_sky.cull_mode = BaseMaterial3D.CULL_DISABLED
	baked_sky.albedo_texture = _texture(ELArena.atmosphere_colour(fixture.albedo.get_image().get_pixel(0, 0), ELArena.sky_gain(Vector3.ONE * 0.25)))
	fixture.ground.material_override = baked_sky
	var baked_night := await _frame("sky_cpu_reference")
	var night_pixel := dark_sky.get_pixel(480, 320)
	var expected_pixel := baked_night.get_pixel(480, 320)
	check(Vector3(night_pixel.r, night_pixel.g, night_pixel.b).distance_to(Vector3(expected_pixel.r, expected_pixel.g, expected_pixel.b)) < 0.008
		and _brightness(dark_sky) < _brightness(sky) * 0.5, "rendered sky uses its own linear night exposure without a screen filter")
	var distant := ShaderMaterial.new()
	distant.shader = ELArena.BACKDROP_SHADER
	distant.set_shader_parameter("albedo_texture", fixture.albedo)
	distant.set_shader_parameter("scene_light_gain", ELArena.sky_gain(Vector3.ONE * 0.25))
	fixture.ground.material_override = distant
	var dark_distant := await _frame("sky_distant_dimmed")
	check(_difference(dark_sky, dark_distant) < 0.005, "rendered distant backdrop matches the darkened sky atlas")
	arena.environment_settings.ambient_light_energy = ambient
	arena.light.light_energy = sunlight
	var water_material := ShaderMaterial.new()
	water_material.shader = ELArena.SEA_SHADER
	water_material.set_shader_parameter("ship_atlas", fixture.albedo)
	water_material.set_shader_parameter("sun_direction", Vector3(0.25, 0.8, 0.45).normalized())
	fixture.ground.material_override = water_material
	fixture.ground.position.z = 17.0
	camera.position = Vector3(0.0, 6.0, 23.0)
	camera.look_at(Vector3(0.0, 0.0, 17.0))
	var water := await _frame("water_lit")
	water_material.set_shader_parameter("scene_light_gain", Vector3.ONE * 0.25)
	water_material.set_shader_parameter("scene_sky_gain", Vector3.ONE * 0.25)
	var dim := await _frame("water_dimmed")
	check(_brightness(dim) < _brightness(water) * 0.8, "rendered water visibly follows dimmed scene light")
	water_material.set_shader_parameter("scene_sky_gain", ELArena.sky_gain(Vector3.ONE * 0.25))
	var night_reflection := await _frame("water_night_reflection")
	check(_brightness(night_reflection) < _brightness(dim) - 0.005, "rendered sea reflections darken when the painted sky gets darker")
	water_material.set_shader_parameter("horizon_colour", Color.BLACK)
	water_material.set_shader_parameter("sky_colour", Color.BLACK)
	water_material.set_shader_parameter("scene_sky_gain", Vector3.ONE)
	var body := await _frame("water_body")
	water_material.set_shader_parameter("scene_sky_gain", Vector3.ZERO)
	var same_body := await _frame("water_body_dark_sky")
	check(_difference(body, same_body) < 0.003, "changing sky exposure leaves the water body's own lighting intact")
	fixture.ground.position.z = 0.0
	fixture.ground.material_override = material
	camera.position = Vector3(0.0, 5.0, 6.0)
	camera.look_at(Vector3.ZERO)
	var fog := ELArena.GroundFog.new()
	fog.build(Color(0.67, 0.70, 0.69, 0.39), 0.0)
	arena.add_child(fog)
	fog.stir(Vector2(-3, 0), Vector2(3, 0), 1.0)
	await _frame("mist_wake")
	arena.free()
	await _render_edge_probe()
	await _render_sky_phase_probe()

func _edge_fade_checks() -> void:
	var fixture := _fixture()
	var arena: ELArena = fixture.arena
	arena.scene_id = "Red.001"
	arena.environment_settings.set_meta(ELDayNight.LIGHT_GAIN, 0.08)
	arena._atmosphere_reference = arena._surface_light()
	var ambient := arena.environment_settings.ambient_light_energy
	var sunlight := arena.light.light_energy
	arena.environment_settings.ambient_light_energy *= 0.08
	arena.light.light_energy *= 0.08
	arena._sync_light()
	var clear := true
	for side in 2:
		for slot in 20:
			for line in [ELMeleePlayback.Line.HOME, ELMeleePlayback.Line.FRONT]:
				clear = clear and arena.edge_factor(ELMeleePlayback.slot_position(side, slot, line)) == 1.0
	check(clear and arena.edge_factor(Vector3(16, 0, 0)) == 1.0, "night edge fade leaves every playable slot and the inner16 units untouched")
	var expected := pow(0.08, ELArena.SKY_EXPOSURE_POWER)
	check(is_equal_approx(arena.edge_factor(Vector3(27.5, 0, 0)), expected)
		and is_equal_approx(arena.edge_factor(Vector3(21.75, 0, 0)), (1.0 + expected) * 0.5), "distant receivers smoothly reach the dark backdrop exposure at the arena edge")
	var smooth := true
	var previous := 1.0
	for i in 1001:
		var gain := arena.edge_factor(Vector3(16.0 + 11.5 * i / 1000.0, 0, 0))
		smooth = smooth and gain <= previous + 0.000001 and previous - gain < 0.0016
		previous = gain
	check(smooth, "the receiver fade has no hard spatial brightness step")
	arena.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(1.2, 1, 0.8)), Vector3(100, 3, -77))
	arena._sync_light()
	check(is_equal_approx(arena.edge_factor(arena.to_global(Vector3(21.75, 0, 0))), (1.0 + expected) * 0.5), "moving, scaling and reversing the arena preserves the same local fade bounds")
	arena.set_secondary_lights(PackedFloat32Array([0, 4, 0, 1, 0.2, 0.3, 0.4, 12]))
	var overlays := arena._secondary_overlays.values()
	check(not overlays.is_empty() and overlays[0] in arena._lit_materials
		and overlays[0].get_shader_parameter("arena_edge") == arena.edge_parameters, "secondary receivers join the existing light update list with the current fade")
	arena.environment_settings.ambient_light_energy = ambient
	arena.light.light_energy = sunlight
	arena._sync_light()
	check(arena.edge_factor(arena.to_global(Vector3(30, 0, 0))) == 1.0
		and overlays[0].get_shader_parameter("arena_edge") == arena.edge_parameters, "daylight restores exact receiver gain including cached secondary overlays")
	arena.scene_id = "Dungeon.001"
	arena.environment_settings.ambient_light_energy *= 0.08
	arena.light.light_energy *= 0.08
	arena._sync_light()
	check(arena.edge_parameters.w == 0.0 and arena.edge_factor(arena.to_global(Vector3(30, 0, 0))) == 1.0, "enclosed arenas never receive the outdoor edge fade")
	arena.scene_id = "Red.001"
	arena.environment_settings.remove_meta(ELDayNight.LIGHT_GAIN)
	arena._sync_light()
	check(arena.edge_parameters.w == 0.0 and arena.edge_factor(arena.to_global(Vector3(30, 0, 0))) == 1.0, "scene-light spells with the cycle disabled do not change arena edges")
	arena.free()

func _sky_phase_checks() -> void:
	var luma := Vector3(0.2126, 0.7152, 0.0722)
	var conserved := true
	for phase in [0.0, 0.25, 0.5, 0.70, 0.75]:
		var weights := ELArena.sky_phase_weights(phase)
		for region in 3:
			var palette := ELArena.sky_palette(weights, region)
			conserved = conserved and absf(palette.dot(luma) - 1.0) < 0.00001
			for colour in [Color(0.03, 0.08, 0.12, 0.37), Color(0.7, 0.9, 1.0, 0.5), Color(1.2, 0.8, 0.4)]:
				var toned := ELArena.sky_tone_linear(colour, palette, 0.86)
				conserved = conserved and absf(Vector3(toned.r - colour.r, toned.g - colour.g, toned.b - colour.b).dot(luma)) < 0.000001 and toned.a == colour.a
	check(conserved, "both temporal sky palettes preserve lit luminance and alpha without relighting painted land")
	var night := ELArena.sky_phase_weights(0.0)
	check(ELArena.sky_palette(night) == ELArena.sky_palette(night, 1) and ELArena.sky_palette(night, 1) == ELArena.sky_palette(night, 2), "both sky prototypes converge to uniform dark night without a brighter horizon")
	check(ELArena.sky_phase_weights(0.5) == Vector3.ZERO and ELArena.sky_phase_weights(-1.0) == Vector3.ZERO
		and ELArena.sky_phase_weights(0.999999).is_equal_approx(ELArena.sky_phase_weights(0.000001)), "sky phase weights preserve noon/off and wrap smoothly through midnight")
	var bounded := true
	for i in 2001:
		var strength := ELArena.sky_palette_strength(ELArena.sky_phase_weights(i / 2000.0))
		bounded = bounded and strength >= 0.0 and strength <= 0.750001
	check(bounded and ELArena.sky_palette_strength(ELArena.sky_phase_weights(0.75)) < 0.71,
		"overlapping golden-hour and evening weights stay gently blended rather than adding to a full sky replacement")
	var fixture := _fixture()
	var arena: ELArena = fixture.arena
	# Configure the fixture before its authored reference light is captured.
	arena.sky_style = 1
	arena._sky_mask = _texture(Color.WHITE)
	arena._sky_mask_coverage = 0.5
	arena._backdrop_reference = Color(0.2, 0.3, 0.4)
	arena._atmosphere_reference = arena._surface_light()
	var sky := arena._sky_material(_texture(Color(0.38, 0.57, 0.88)))
	var background := arena.environment_settings.background_color
	arena.environment_settings.set_meta(ELDayNight.LIGHT_PHASE, 0.5)
	arena._sync_light()
	check(arena._sky_palette_strength == 0.0 and arena.backdrop_colour == arena._backdrop_reference and arena.environment_settings.background_color == background, "authored noon sky, reflection and uncovered background remain exact")
	var gain := arena._atmosphere_seen
	arena.environment_settings.set_meta(ELDayNight.LIGHT_PHASE, 0.66)
	arena._sync_light()
	var revision := arena._sky_palette_revision
	arena.environment_settings.set_meta(ELDayNight.LIGHT_PHASE, 0.70)
	arena._sync_light()
	check(arena._sky_palette_revision > revision and arena._atmosphere_seen == gain
		and arena._sky_palette_flat.x > arena._sky_palette_flat.z, "golden-hour sky colour updates even while scene illumination is held on a plateau")
	revision = arena._sky_palette_revision
	for i in 100: arena._sync_light()
	check(arena._sky_palette_revision == revision, "a fixed sky preview does not rewrite palette uniforms on idle frames")
	arena.environment_settings.set_meta(ELDayNight.SUN_DIRECTION, Vector3.RIGHT)
	arena._sync_light()
	check(arena._sky_palette_revision == revision, "the flat sky palette ignores solar motion that cannot change its pixels")
	arena.set_sky_style(2)
	check(sky.get_shader_parameter("sky_palette_style") == 2 and arena._sky_palette_horizon != arena._sky_palette_zenith,
		"the directional prototype exposes separate warm horizon and cool zenith colours")
	revision = arena._sky_palette_revision
	var authored_basis := arena.light.basis
	arena.light.rotation = Vector3(0.5, 1.8, 0.3)
	arena._sync_light()
	check(arena._sky_palette_revision == revision and sky.get_shader_parameter("sky_sun_direction") == Vector3.RIGHT,
		"the directional sunset follows continuous solar metadata rather than the moon lamp's handover")
	arena.environment_settings.set_meta(ELDayNight.LIGHT_PHASE, 0.0)
	arena._sync_light()
	revision = arena._sky_palette_revision
	arena.environment_settings.set_meta(ELDayNight.SUN_DIRECTION, Vector3.LEFT)
	for i in 100: arena._sync_light()
	check(arena._sky_palette_revision == revision, "uniform midnight sky colours do not rewrite materials as the sun moves below the horizon")
	arena.environment_settings.remove_meta(ELDayNight.LIGHT_PHASE)
	arena.environment_settings.remove_meta(ELDayNight.SUN_DIRECTION)
	arena.light.basis = authored_basis
	arena._sync_light()
	check(arena._sky_palette_style == 0 and arena._sky_palette_strength == 0.0
		and arena.backdrop_colour == arena._backdrop_reference and arena.environment_settings.background_color == background,
		"turning the cycle off removes temporal sky colour and restores exact authored references")
	arena.free()

func _sky_mask_checks() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sky_masks/mask_manifest.json"))
	var manifest: Dictionary = parsed if parsed is Dictionary else {}
	var scenes: Dictionary = manifest.get("scenes", {})
	var profiles := {}
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		profile.id = edition
		profiles[edition] = profile
	var loaded := scenes.size() == 28
	var covered := true
	var reused := true
	var outdoors := 0
	var controls := 0
	for key: String in scenes:
		var arena := ELArena.new()
		arena.scene_id = key.get_slice(":", 1)
		var profile: ELProfile = profiles[key.get_slice(":", 0)]
		arena._load_sky_mask(profile)
		var mask := arena._sky_mask
		loaded = loaded and mask != null
		if mask == null:
			arena.free()
			continue
		if ELDayNight.outdoor_arena(arena.scene_id):
			outdoors += 1
			covered = covered and arena._sky_mask_coverage > 0.01 and arena._sky_mask_coverage < 1.0 and mask.get_size() == Vector2(1024, 1024)
		else:
			controls += 1
			covered = covered and arena._sky_mask_coverage == 0.0
		var count := profile._textures.size()
		arena._load_sky_mask(profile)
		var material := arena._sky_material(_texture(Color.WHITE))
		reused = reused and mask == arena._sky_mask and profile._textures.size() == count
		reused = reused and material.get_shader_parameter("sky_mask") == mask and bool(material.get_shader_parameter("sky_mask_enabled"))
		arena.free()
	check(loaded and outdoors == 22 and controls == 6, "all 28 arena entries resolve their bundled sky masks")
	check(covered, "all outdoor masks select sky while enclosed and Ether control masks remain exactly zero")
	check(reused, "sky materials bind the same profile-cached mask without allocating replacements")

func _render_edge_probe() -> void:
	var fixture := _fixture()
	var arena: ELArena = fixture.arena
	var panel: MeshInstance3D = fixture.ground
	var material := panel.material_override as ShaderMaterial
	var camera := Camera3D.new()
	arena.add_child(camera)
	camera.current = true
	panel.position.x = 28.0
	camera.position = Vector3(28, 5, 6)
	camera.look_at(Vector3(28, 0, 0))
	arena._sync_light()
	material.set_shader_parameter("arena_edge", Vector4(16, 27.5, 0.1, 1))
	var faded := await _frame("edge_linear_fade")
	material.set_shader_parameter("arena_edge", Vector4(16, 27.5, 1, 0))
	var source: Color = fixture.albedo.get_image().get_pixel(0, 0)
	material.set_shader_parameter("albedo_texture", _texture(ELArena.atmosphere_colour(source, Vector3.ONE * 0.1)))
	var reference := await _frame("edge_cpu_reference")
	var a := faded.get_pixelv(faded.get_size() / 2)
	var b := reference.get_pixelv(reference.get_size() / 2)
	check(Vector3(a.r, a.g, a.b).distance_to(Vector3(b.r, b.g, b.b)) < 0.009, "rendered receiver fade matches a CPU linear-light reference on the active renderer")
	material.set_shader_parameter("albedo_texture", fixture.albedo)
	panel.position.x = 0.0
	camera.position = Vector3(0, 5, 6)
	camera.look_at(Vector3.ZERO)
	var playable := await _frame("edge_playable_day")
	material.set_shader_parameter("arena_edge", Vector4(16, 27.5, 0.1, 1))
	var same_playable := await _frame("edge_playable_night")
	check(_difference(playable, same_playable) < 0.00001, "the rendered edge fade leaves the playable centre's pixels unchanged")
	arena.free()

func _render_sky_phase_probe() -> void:
	var fixture := _fixture()
	var arena: ELArena = fixture.arena
	var panel: MeshInstance3D = fixture.ground
	var camera := Camera3D.new()
	arena.add_child(camera)
	camera.current = true
	camera.position = Vector3(0, 5, 6)
	camera.look_at(Vector3.ZERO)
	arena._sync_light()
	var material := arena._sky_material(fixture.albedo)
	panel.material_override = material
	material.set_shader_parameter("scene_light_gain", Vector3.ONE * 0.35)
	material.set_shader_parameter("sky_mask", _texture(Color.WHITE))
	material.set_shader_parameter("sky_mask_enabled", true)
	material.set_shader_parameter("sky_palette_style", 1)
	material.set_shader_parameter("sky_palette_strength", 0.86)
	var weights := ELArena.sky_phase_weights(0.70)
	material.set_shader_parameter("sky_palette_flat", ELArena.sky_palette(weights))
	material.set_shader_parameter("sky_palette_horizon", ELArena.sky_palette(weights, 1))
	material.set_shader_parameter("sky_palette_zenith", ELArena.sky_palette(weights, 2))
	var golden := await _frame("sky_palette_golden")
	var source: Color = fixture.albedo.get_image().get_pixel(0, 0)
	var baked_colour := ELArena.sky_tone_linear(source.srgb_to_linear() * Color(0.35, 0.35, 0.35), ELArena.sky_palette(weights), 0.86).linear_to_srgb()
	var baked := StandardMaterial3D.new()
	baked.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	baked.albedo_texture = _texture(baked_colour)
	panel.material_override = baked
	var reference := await _frame("sky_palette_cpu_reference")
	var a := golden.get_pixelv(golden.get_size() / 2)
	var b := reference.get_pixelv(reference.get_size() / 2)
	check(Vector3(a.r, a.g, a.b).distance_to(Vector3(b.r, b.g, b.b)) < 0.009, "rendered golden-hour sky matches the CPU luminance-preserving palette")
	panel.material_override = material
	material.set_shader_parameter("sky_palette_style", 2)
	var directional := await _frame("sky_palette_directional")
	check(_difference(golden, directional) > 0.01, "the two sky-only prototypes render visibly distinct palette and directional treatments")
	material.set_shader_parameter("sky_mask", _texture(Color.BLACK))
	var protected_land := await _frame("sky_palette_protected_land")
	material.set_shader_parameter("sky_palette_style", 0)
	var original := await _frame("sky_palette_plain")
	check(_difference(protected_land, original) < 0.00001, "the sky mask leaves painted terrain pixels completely unchanged")
	material.set_shader_parameter("sky_mask", _texture(Color.WHITE))
	material.set_shader_parameter("sky_palette_style", 1)
	material.set_shader_parameter("sky_palette_strength", 0.0)
	material.set_shader_parameter("scene_light_gain", Vector3.ONE)
	var noon := await _frame("sky_palette_noon")
	material.set_shader_parameter("sky_palette_style", 0)
	var noon_original := await _frame("sky_palette_original_noon")
	check(_difference(noon, noon_original) < 0.00001, "temporal sky colouring preserves exact authored daytime pixels")
	arena.free()

func _frame(label: String) -> Image:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			var directory := arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(directory)
			image.save_png(directory.path_join("%s_%s.png" % [RenderingServer.get_current_rendering_method(), label]))
	return image

func _brightness(image: Image) -> float:
	var sum := 0.0
	var count := 0
	for y in range(80, mini(image.get_height(), 560), 4):
		for x in range(120, mini(image.get_width(), 840), 4):
			var colour := image.get_pixel(x, y)
			sum += colour.r * 0.2126 + colour.g * 0.7152 + colour.b * 0.0722
			count += 1
	return sum / maxf(1.0, count)

func _difference(a: Image, b: Image) -> float:
	var sum := 0.0
	var count := 0
	for y in range(80, mini(a.get_height(), 560), 4):
		for x in range(120, mini(a.get_width(), 840), 4):
			var first := a.get_pixel(x, y)
			var second := b.get_pixel(x, y)
			sum += absf(first.r - second.r) + absf(first.g - second.g) + absf(first.b - second.b)
			count += 3
	return sum / maxf(1.0, count)

## Tall scenery on the camera's side casts no traced sun shadow; the far side
## keeps its shadow, and the split follows the camera round.
func _sun_shadow_checks(arena: ELArena) -> void:
	var near := ELModel.new()
	var far := ELModel.new()
	for pair: Array in [[near, Vector3(-14, 0, 10)], [far, Vector3(14, 0, -10)]]:
		var model: ELModel = pair[0]
		arena.add_child(model)
		model.position = pair[1]
		arena._camera_obstacles.append(model)
	arena.clear_camera_view(Vector3(-28, 12, -2.5), Vector3.ZERO)
	check(not arena.shades_from_sun(near) and arena.shades_from_sun(far), "standing view: near-side tall scenery casts no traced sun shadow, the far side does")
	check(near.visible and far.visible, "the traced sun rule hides nothing from the raster view")
	arena.clear_camera_view(Vector3(28, 12, 2.5), Vector3.ZERO)
	check(arena.shades_from_sun(near) and not arena.shades_from_sun(far), "the near side follows the camera to the other end")
	arena.show_all_scenery()
	check(arena.shades_from_sun(near) and arena.shades_from_sun(far), "the walker's view lets all scenery shade from the sun")
	for model: ELModel in [near, far]:
		arena._camera_obstacles.erase(model)
		model.free()
