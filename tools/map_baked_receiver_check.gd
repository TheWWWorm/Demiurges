extends SceneTree
## CPU-side ownership/cache checks. The native rendered regression is
## world_map_receiver_probe.gd (raster and PT), run separately with a GPU.
var checks := 0
var failures := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.6, 0.3, 0.15, 1.0))
	image.set_pixel(0, 0, Color(0.2, 0.4, 0.8, 0.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	var original := texture.get_image().get_data()
	var source := StandardMaterial3D.new()
	source.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	source.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	source.albedo_texture = texture
	source.albedo_color = Color(0.8, 0.9, 0.7, 0.75)
	source.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	source.alpha_scissor_threshold = 0.42
	source.cull_mode = BaseMaterial3D.CULL_DISABLED
	source.uv1_scale = Vector3(0.5, 0.75, 1.0)
	source.uv1_offset = Vector3(0.1, 0.2, 0)
	source.texture_repeat = false
	source.render_priority = 3
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.set_process(false)
	world.object_lights.set_process(false)
	world.sun = DirectionalLight3D.new()
	world.add_child(world.sun)
	world.environment = Environment.new()
	world.terrain = ELAdventureTerrain.new()
	world.add_child(world.terrain)
	world.terrain.material = ShaderMaterial.new()
	world.terrain.material.shader = load("res://src/render/adventure_terrain.gdshader")
	var helper := world.baked_light
	var material := helper.material_for(source)
	check(helper.material_for(source) == material, "the same painted source shares one receiver material")
	check(material.get_shader_parameter("time_of_day_gain") == 1.0 and material.get_shader_parameter("local_light_count") == 0, "authored daylight starts with no added receiver light")
	check(ELAdventureBakedLight.base(material) == source and source.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "the original authored material remains unchanged and accessible to PT")
	check(material.get_shader_parameter("albedo_texture") == texture and material.get_shader_parameter("albedo_tint") == source.albedo_color, "receiver keeps authored texture and tint")
	check(material.get_shader_parameter("skin_uv") == Vector4(0.5, 0.75, 0.1, 0.2) and is_equal_approx(material.get_shader_parameter("alpha_cutoff"), 0.42), "native UV transform and cutout threshold survive wrapping")
	check(material.render_priority == 3 and material.shader.code.contains("cull_disabled") and material.shader.code.contains("repeat_disable"), "native blend ordering, double-sided cutouts and texture clamp remain intact")
	var lights := PackedVector4Array([Vector4(1, 2, 3, 8), Vector4(0.8, 0.3, 0.1, 0), Vector4(5, 4, 2, 6), Vector4(0.1, 0.5, 0.9, 0)])
	helper.set_lights(lights)
	check(material.get_shader_parameter("local_light_count") == 2, "painted scenery receives the selected nearby source count")
	var sent: PackedVector4Array = material.get_shader_parameter("local_lights")
	check(sent.size() == 16 and sent.slice(0, 4) == lights and sent[15] == Vector4.ZERO, "the receiver uploads a fixed bounded padded payload")
	var writes := helper.light_updates
	for i in 300: helper.set_lights(lights)
	check(helper.light_updates == writes, "300 unchanged source updates do not rewrite materials")
	lights[0] = Vector4(4, 3, 2, 8)
	check((material.get_shader_parameter("local_lights") as PackedVector4Array)[0] == Vector4(1, 2, 3, 8), "mutating a reused selector buffer cannot change the active or cached payload")
	helper.set_lights(lights)
	check(helper.light_updates == writes + 1 and (material.get_shader_parameter("local_lights") as PackedVector4Array)[0] == lights[0], "a moved source uploads exactly once to the existing receiver")
	world.sync_time_of_day(ELDayNight.NIGHT_AMBIENT)
	check(is_equal_approx(material.get_shader_parameter("time_of_day_gain"), ELDayNight.NIGHT_AMBIENT) and material.get_shader_parameter("local_light_count") == 2, "night gain leaves the local source strength independent of the clock")
	var windy := world.tree_wind.material_for(material, Vector3.ZERO) as ShaderMaterial
	helper.remember(windy)
	check(windy.get_shader_parameter("local_light_count") == 2 and is_equal_approx(windy.get_shader_parameter("time_of_day_gain"), ELDayNight.NIGHT_AMBIENT), "a new wind wrapper immediately inherits the current lamps and night gain")
	var fogged := world._look_material(windy, 0.3, false) as ShaderMaterial
	var fog_source := ELAdventureBakedLight.base(ELTreeWind.base(fogged)) as StandardMaterial3D
	check(fogged.get_shader_parameter("local_light_count") == 2 and fog_source.albedo_color.is_equal_approx(Color(0.24, 0.27, 0.21, 0.75)), "new fog/wind variants preserve fog dimming while receiving current nearby light")
	var shown := helper._shown.size()
	check(shown == 4, "plain, wind, fog and fog-wind variants register once each")
	writes = helper.light_updates
	for i in 100:
		helper.remember(windy)
		helper.remember(fogged)
	check(helper.light_updates == writes and helper._shown.size() == shown, "revisiting shared wrappers does not add registrations or uniform writes")
	world.sun.set_meta("traced_shadow", true)
	world.sync_time_of_day(ELDayNight.NIGHT_AMBIENT)
	check(_counts(helper, 0) and world.terrain.material.get_shader_parameter("traced_lighting"), "PT takeover immediately disables every painted raster receiver and terrain overlay")
	writes = helper.light_updates
	for i in 30:
		lights[0] = Vector4(i, 2, 3, 8)
		helper.set_lights(lights)
	check(helper.light_updates == writes and _counts(helper, 0), "moving lamps during PT update only the CPU cache, without raster payload writes")
	var fresh_source := source.duplicate() as StandardMaterial3D
	fresh_source.albedo_color = Color(0.5, 0.5, 0.5, 0.75)
	var fresh := helper.material_for(fresh_source)
	check(fresh.get_shader_parameter("local_light_count") == 0, "a material first revealed during PT cannot double the traced light")
	world.sun.remove_meta("traced_shadow")
	world.sync_time_of_day(ELDayNight.NIGHT_AMBIENT)
	check(_counts(helper, 2) and (fresh.get_shader_parameter("local_lights") as PackedVector4Array)[0] == lights[0], "raster return restores the latest lamp state immediately, including newly revealed material")
	var emission_source := source.duplicate() as StandardMaterial3D
	emission_source.emission_enabled = true
	emission_source.emission_texture = texture
	emission_source.emission = Color(0.4, 0.7, 0.2)
	emission_source.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	emission_source.emission_energy_multiplier = 1.4
	emission_source.set_meta(ELAdventureObjectLights.MASKED_EMISSION, true)
	var emitting := helper.material_for(emission_source)
	check(emitting.get_shader_parameter("emission_texture") == texture and emitting.get_shader_parameter("emission_tint") == emission_source.emission and is_equal_approx(emitting.get_shader_parameter("emission_energy"), 1.4), "masked self-emission retains its independent texture, tint and energy")
	var part := MeshInstance3D.new()
	part.mesh = QuadMesh.new()
	part.material_override = emitting
	world.add_child(part)
	var tracer := ELPathTracing.new()
	var look := tracer._surface(part)
	check((int(look.flags) & ELPathTracing.SURFACE_UNLIT_SHADOWED) != 0 and (int(look.flags) & ELPathTracing.SURFACE_EMISSION) != 0 and look.emission_texture == texture, "PT still sees painted receiver plus distinct emission, never the raster lamp payload")
	tracer.free()
	var many := PackedVector4Array()
	for i in 12: many.append_array([Vector4(i, 2, 0, 10), Vector4.ONE])
	many.append(Vector4.ONE)
	helper.set_lights(many)
	check(_counts(helper, 8) and (emitting.get_shader_parameter("local_lights") as PackedVector4Array).size() == 16, "oversized or incomplete source input cannot exceed eight complete lamps")
	helper.set_lights(PackedVector4Array())
	check(_counts(helper, 0), "removed sources clear every registered receiver")
	world.sync_time_of_day(1.0)
	check(is_equal_approx(material.get_shader_parameter("time_of_day_gain"), 1.0) and _counts(helper, 0), "return to authored daylight leaves no stale source contribution")
	check(texture.get_image().get_data() == original and source.albedo_texture == texture and not source.emission_enabled, "all receiver updates leave original pixels and shared source materials untouched")
	world.free()
	print("MAP BAKED RECEIVERS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _counts(helper: ELAdventureBakedLight, expected: int) -> bool:
	for material: ShaderMaterial in helper._shown:
		if int(material.get_shader_parameter("local_light_count")) != expected: return false
	return true
