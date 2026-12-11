extends SceneTree
## Asset-free checks for night relighting, material identity and preview
## history. A Forward+/Vulkan run also compiles the ray and RR programs.
var failures := 0
var checks := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	_materials()
	_history()
	_lamps()
	_fogged_painted_batch()
	_lava_inputs()
	_arena_receiver_inputs()
	_map_context()
	if ELPathTracing.available():
		_compile_programs()
		_lava_composite()
		_arena_edge_gpu()
		_map_night_gpu()
	print("PATH TRACING NIGHT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _arena_receiver_inputs() -> void:
	var tracer := ELPathTracing.new()
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	part.set_meta("albedo", ImageTexture.create_from_image(image))
	var material := ShaderMaterial.new()
	part.material_override = material
	var flagged := true
	for shader: Shader in [ELArena.LIT_SHADER, ELArena.GROUND_SHADER]:
		material.shader = shader
		flagged = flagged and (int(tracer._surface(part).flags) & ELPathTracing.SURFACE_ARENA_RECEIVER) != 0
	check(flagged, "ordinary arena floor and H/S scenery receive the edge flag independently of secondary-light classification")
	var source := StandardMaterial3D.new()
	source.emission_enabled = true
	part.material_override = source
	check((int(tracer._surface(part).flags) & ELPathTracing.SURFACE_ARENA_RECEIVER) == 0, "genuine emitted light and ordinary figures never receive the arena edge flag")
	check(ELPathTracing.Effect.FRAME_BYTES == 416, "arena fade parameters and inverse transform extend the shared frame to 416 bytes")
	check((ELPathTracing.SURFACE_ARENA_RECEIVER & ELPathTracing.SURFACE_NO_SUN_SHADOW) == 0,
		"receiver fading uses an independent flag and preserves scenery sun shadows")
	part.free()
	tracer.free()

func _map_context() -> void:
	var tracer := ELPathTracing.new()
	tracer._effect = ELPathTracing.Effect.new()
	var world := ELAdventureScene.new()
	var arena := ELArena.new()
	var environment := Environment.new()
	environment.set_meta(ELDayNight.LIGHT_GAIN, ELDayNight.NIGHT_AMBIENT)
	for sample: Array in [[world, null, false], [arena, arena, true], [arena, arena, false], [world, null, false]]:
		arena.edge_parameters.w = 1.0 if sample[2] else 0.0
		tracer._switch({"camera": null, "root": sample[0], "sun": null, "environment": environment, "effects": null, "arena": sample[1]})
		tracer._snapshot(0.0)
		var frame: Dictionary = tracer._effect._frame
		check(frame.has("map_lighting") and bool(frame.map_lighting) == (sample[0] == world),
			"actual scene handoff marks only adventure snapshots for map-night fill (%s)" % ("map" if sample[0] == world else ("outdoor arena" if sample[2] else "enclosed arena")))
		check(frame.time_of_day == Vector4.ONE * ELDayNight.NIGHT_AMBIENT,
			"map-night context selection preserves the frame's scene light gain")
	tracer._effect = null
	tracer.free()
	arena.free()
	world.free()

func _arena_edge_gpu() -> void:
	var rd := RenderingServer.create_local_rendering_device()
	var source := RDShaderSource.new()
	source.source_compute = ELPathTraceShaders.FRAME + '''
layout(local_size_x=1) in;
layout(set=1,binding=0,std430) buffer Results { float shown[]; };
void main() {
 shown[0]=arena_edge_factor(vec3(100.0,0.0,-77.0));
 shown[1]=arena_edge_factor(vec3(84.0,0.0,-77.0));
 shown[2]=arena_edge_factor(vec3(78.25,0.0,-77.0));
 shown[3]=arena_edge_factor(vec3(72.5,0.0,-77.0));
}
'''
	var spirv := rd.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		check(false, "arena edge GPU probe compiles: " + spirv.compile_error_compute)
		rd.free()
		return
	var shader := rd.shader_create_from_spirv(spirv)
	var pipeline := rd.compute_pipeline_create(shader)
	var bytes := PackedByteArray()
	bytes.resize(ELPathTracing.Effect.FRAME_BYTES)
	for item: Array in [[368,16.0],[372,27.5],[376,0.1],[380,1.0],[384,-1.0],[396,100.0],[408,-1.0],[412,-77.0]]:
		bytes.encode_float(item[0], item[1])
	var frame := rd.storage_buffer_create(bytes.size(), bytes)
	var output := rd.storage_buffer_create(16)
	var common := rd.uniform_set_create([ELPathTracing.Effect._storage(0, frame)], shader, 0)
	var result_set := rd.uniform_set_create([ELPathTracing.Effect._storage(0, output)], shader, 1)
	for enabled in [true, false]:
		bytes.encode_float(380, 1.0 if enabled else 0.0)
		rd.buffer_update(frame, 0, bytes.size(), bytes)
		var commands := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(commands, pipeline)
		rd.compute_list_bind_uniform_set(commands, common, 0)
		rd.compute_list_bind_uniform_set(commands, result_set, 1)
		rd.compute_list_dispatch(commands, 1, 1, 1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		var shown := rd.buffer_get_data(output)
		var expected := [1.0,1.0,0.55,0.1] if enabled else [1.0,1.0,1.0,1.0]
		var correct := true
		for i in 4: correct = correct and absf(shown.decode_float(i * 4) - expected[i]) < 0.00001
		check(correct, "GPU arena fade matches moved/reversed world coordinates" if enabled else "GPU map/indoor path bypasses arena fading exactly")
	for rid: RID in [common, result_set, pipeline, shader, frame, output]: rd.free_rid(rid)
	rd.free()

## Execute the production lighting helpers, rather than a second copy of the
## candidate formula. The tiny compute stage needs no geometry or ray scene.
func _map_night_gpu() -> void:
	var rd := RenderingServer.create_local_rendering_device()
	check(rd != null, "a local GPU device is available for map-night fill checks")
	if rd == null: return
	var begin := ELPathTraceShaders.RAYGEN.find("const vec3 SKY_TINT")
	var end := ELPathTraceShaders.RAYGEN.find("// The arena's vertex light", begin)
	if begin < 0 or end <= begin:
		check(false, "production sky and sunlight helpers are available to the GPU probe")
		rd.free()
		return
	var source := RDShaderSource.new()
	source.source_compute = ELPathTraceShaders.FRAME + ELPathTraceShaders.RAYGEN.substr(begin, end - begin) + '''
layout(local_size_x=1) in;
layout(set=1,binding=0,std430) buffer Results { vec4 shown; };
void main() { shown = vec4(SKY_SHARE, sunlight(0.5, false)); }
'''
	var spirv := rd.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		check(false, "production map-night lighting probe compiles: " + spirv.compile_error_compute)
		rd.free()
		return
	var shader := rd.shader_create_from_spirv(spirv)
	var pipeline := rd.compute_pipeline_create(shader)
	var bytes := PackedByteArray()
	bytes.resize(ELPathTracing.Effect.FRAME_BYTES)
	# A tiny positive moon energy catches a negative remainder at sky strength2.
	for item: Array in [[228,0.5],[240,0.000001],[244,0.000001],[248,0.000001],[252,1.0],[268,1000.0]]:
		bytes.encode_float(item[0], item[1])
	var frame := rd.storage_buffer_create(bytes.size(), bytes)
	var output := rd.storage_buffer_create(16)
	var common := rd.uniform_set_create([ELPathTracing.Effect._storage(0, frame)], shader, 0)
	var result_set := rd.uniform_set_create([ELPathTracing.Effect._storage(0, output)], shader, 1)
	var probe := {"rd": rd, "bytes": bytes, "frame": frame, "output": output, "pipeline": pipeline, "common": common, "result": result_set}
	for sky: float in [0.0, 1.0, 2.0]:
		var gains := [0.06, 0.09999, 0.1, 0.10001, 0.15, 0.23161533, 0.3, 0.4, 0.44999, 0.45, 0.45001, 0.6, 1.0]
		var shares := PackedFloat32Array()
		var bounded := true
		var monotone := true
		var previous := 1.0
		for gain: float in gains:
			var value := _night_sample(probe, 16, gain, sky, false).to_float32_array()
			shares.append(value[0])
			bounded = bounded and value[0] >= 0.0 and value[0] <= 1.0 and value[1] >= 0.0 and value[2] >= 0.0 and value[3] >= 0.0
			monotone = monotone and value[0] <= previous + 0.000001
			previous = value[0]
		check(bounded and monotone, "GPU map-night share and moonlight stay bounded/nonnegative as daylight grows (sky %.1f)" % sky)
		check(absf(shares[1] - shares[3]) < 0.0001 and absf(shares[8] - shares[10]) < 0.0001,
			"GPU map-night fill is continuous at both twilight boundaries (sky %.1f)" % sky)
		check(shares[0] == 0.0 if sky == 0.0 else shares[0] > 0.28 * sky,
			"GPU map night retains extra sky fill while respecting the disabled-sky option (sky %.1f)" % sky)
		var day := _night_sample(probe, 0, 1.0, sky, false)
		check(_night_sample(probe, 16, 1.0, sky, false) == day,
			"GPU map daylight is bit-identical to the original non-map path (sky %.1f)" % sky)
		var arena_kept := true
		for gain: float in [0.06, 0.275, 1.0]:
			var indoor := _night_sample(probe, 0, gain, sky, false).to_float32_array()[0]
			var outdoor := _night_sample(probe, 0, gain, sky, true).to_float32_array()[0]
			# Fixed legacy contracts: indoor stays .28; outdoor .50/.39/.28.
			var expected := 0.5 if gain < 0.1 else (0.28 if gain > 0.45 else 0.39)
			arena_kept = arena_kept and absf(indoor - 0.28 * sky) < 0.000001 and absf(outdoor - expected * sky) < 0.000001
		check(arena_kept, "GPU enclosed and outdoor arenas retain their existing sky response (sky %.1f)" % sky)
		var cycle_kept := true
		for phase: float in [0.0, 0.23, 0.25, 0.27, 0.5, 0.7, 0.74, 0.75, 0.765, 0.8, 0.99999]:
			var value := _night_sample(probe, 16, ELDayNight.ambient_strength(phase), sky, false).to_float32_array()
			for channel: float in value: cycle_kept = cycle_kept and is_finite(channel) and channel >= 0.0
		check(cycle_kept, "GPU map fill remains finite/nonnegative through the real clock's phase curve (sky %.1f)" % sky)
	for rid: RID in [common, result_set, pipeline, shader, frame, output]: rd.free_rid(rid)
	rd.free()

func _night_sample(probe: Dictionary, flags: int, gain: float, sky: float, outdoor: bool) -> PackedByteArray:
	var rd: RenderingDevice = probe.rd
	var bytes: PackedByteArray = probe.bytes
	bytes.encode_u32(284, flags)
	for item: Array in [[256,0.7 * gain],[260,0.7 * gain],[264,0.7 * gain],[304,sky],[332,gain],[380,1.0 if outdoor else 0.0]]:
		bytes.encode_float(item[0], item[1])
	rd.buffer_update(probe.frame, 0, bytes.size(), bytes)
	var commands := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(commands, probe.pipeline)
	rd.compute_list_bind_uniform_set(commands, probe.common, 0)
	rd.compute_list_bind_uniform_set(commands, probe.result, 1)
	rd.compute_list_dispatch(commands, 1, 1, 1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	return rd.buffer_get_data(probe.output)

func _model(source: StandardMaterial3D) -> ELModel:
	var model := ELModel.new()
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.material_override = source
	model.parts["body"] = part
	model.add_child(part)
	return model

func _materials() -> void:
	var tracer := ELPathTracing.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	paint.albedo_color = Color(0.8, 0.6, 0.4)
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.6, 0.5, 0.4))
	paint.albedo_texture = ImageTexture.create_from_image(image)
	var model := _model(paint)
	var part: MeshInstance3D = model.parts.body
	var light := ELAdventureBakedLight.new()
	light.dress(model)
	var day := tracer._surface(part)
	check((int(day.flags) & ELPathTracing.SURFACE_UNLIT_SHADOWED) != 0, "painted map scenery is traced as a receiver of night light")
	light.set_gain(ELDayNight.NIGHT_AMBIENT)
	var night := tracer._surface(part)
	check(day == night and night.texture == paint.albedo_texture and night.tint == paint.albedo_color.srgb_to_linear(), "night illumination leaves the ray scene's cached albedo and material identity unchanged")
	var wind := ELTreeWind.new()
	part.material_override = wind.material_for(part.material_override, Vector3.ZERO)
	check(tracer._surface(part) == night, "wind-deformed painted scenery keeps the same traced surface")
	var magic := _model(paint)
	var magic_look := tracer._surface(magic.parts.body)
	check((int(magic_look.flags) & ELPathTracing.SURFACE_FULLBRIGHT) != 0 and (int(magic_look.flags) & ELPathTracing.SURFACE_UNLIT_SHADOWED) == 0, "unwrapped figure magic remains luminous instead of receiving the scenery gain")
	var emission: StandardMaterial3D = paint.duplicate()
	emission.emission_enabled = true
	emission.emission = Color(1.0, 0.2, 0.05)
	var fire := _model(emission)
	light.dress(fire)
	var fire_look := tracer._surface(fire.parts.body)
	check((int(fire_look.flags) & ELPathTracing.SURFACE_EMISSION) != 0 and (int(fire_look.flags) & ELPathTracing.SURFACE_UNLIT_SHADOWED) == 0, "explicit emission remains a light source even on a fullbright map model")
	for node: Node in [model, magic, fire, tracer]: node.free()

func _sample(sun: DirectionalLight3D, environment: Environment) -> PackedVector3Array:
	var direct := sun.light_color.srgb_to_linear() * sun.light_energy
	var ambient := environment.ambient_light_color.srgb_to_linear() * environment.ambient_light_energy
	return PackedVector3Array([Vector3(direct.r, direct.g, direct.b), Vector3(ambient.r, ambient.g, ambient.b), sun.basis.z.normalized(), Vector3.ONE * float(environment.get_meta(ELDayNight.LIGHT_GAIN, 1.0))])

func _history() -> void:
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(-Vector3(0, 0.8, -0.6), Vector3.UP)
	var environment := Environment.new()
	environment.ambient_light_energy = 0.38
	var cycle := ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return {"light": sun, "environment": environment}
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	var day := _sample(sun, environment)
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	var night := _sample(sun, environment)
	check(ELPathTracing.lighting_changed(day, night), "a fixed night preview discards old daylight accumulation")
	cycle.apply(false, 0, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(ELPathTracing.lighting_changed(night, _sample(sun, environment)), "disabling the cycle discards old night accumulation")
	var gradual := true
	for phase: float in [0.0, 0.14, 0.26, 0.3, 0.5, 0.7, 0.76, 0.9]:
		cycle.phase = phase
		cycle.apply(true, 0, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
		var previous := _sample(sun, environment)
		cycle.apply(true, 0, 1.0 / 60.0, ELDayNight.Context.OUTDOOR_PLAYING)
		gradual = gradual and not ELPathTracing.lighting_changed(previous, _sample(sun, environment))
	check(gradual, "normal cycle motion retains accumulated ray samples through day, twilight and night")
	cycle.free()
	sun.free()

func _lamps() -> void:
	var effects := ELAdventureEffects.new()
	root.add_child(effects)
	effects.set_process(false)
	var shrine := OmniLight3D.new()
	shrine.position = Vector3(3, 2, -4)
	shrine.light_color = Color(0.9, 0.4, 0.2)
	shrine.light_energy = 4.0
	shrine.omni_range = 10.0
	effects.add_child(shrine)
	effects._spec_lights[1] = {"node": shrine}
	var scripted := OmniLight3D.new()
	scripted.position = Vector3(-3, 2, 4)
	effects.add_child(scripted)
	effects.lights["story"] = scripted
	var tracer := ELPathTracing.new()
	tracer._adventure_effects.assign([effects])
	tracer._env = Environment.new()
	var mask := shrine.light_cull_mask
	var day := tracer._effect_lights()
	check(day.size() == 16 and Vector3(day[0], day[1], day[2]).is_equal_approx(shrine.global_position) and is_equal_approx(day[7], -shrine.omni_range) and day[3] > 0.0 and is_equal_approx(day[15], scripted.omni_range), "authored shrine and scripted map lamps enter the ray scene at their own positions and reach")
	# The ray program reads a node's lamp from its negative reach: figures take
	# it there, and the terrain shader itself adds it to the ground (#457).
	var ground := FileAccess.get_file_as_string("res://src/render/adventure_terrain.gdshader")
	check(ELPathTraceShaders.RAYGEN.contains("receiver == ON_GROUND && node_lamp") and ground.contains("if (ground_light_count > 0) {"), "a node's lamp colours the painted ground while tracing too, and is not traced on it as well")
	var expected := shrine.light_color.srgb_to_linear() * shrine.light_energy
	check(Vector3(day[4], day[5], day[6]).is_equal_approx(Vector3(expected.r, expected.g, expected.b)), "authored lamp colour and energy survive registration")
	tracer._env.set_meta(ELDayNight.LIGHT_GAIN, ELDayNight.NIGHT_AMBIENT)
	check(tracer._effect_lights() == day, "actual map lamps retain their light energy at night")
	check(shrine.light_cull_mask != mask and shrine.has_meta("cull_mask"), "registered map lamps leave opaque raster lighting to the tracer")
	var map := ELAdventureScene.new()
	root.add_child(map)
	var window := OmniLight3D.new()
	window.position = Vector3(7, 3, 5)
	map.object_lights.add_child(window)
	map.object_lights.lamps.append(window)
	var window_mask := window.light_cull_mask
	tracer._root = map
	var with_window := tracer._effect_lights()
	check(with_window.size() == day.size() + 8 and window.has_meta("cull_mask"), "map window, portal and lava lamps share the authored ray-light path")
	window.set_meta(ELAdventureObjectLights.INFERRED_GLOW, true)
	check(tracer._effect_lights().size() == day.size() and window.has_meta("cull_mask"), "a particle's pooled raster lamp is suppressed without adding the same source twice in PT")
	window.set_meta(ELAdventureObjectLights.INFERRED_GLOW, false)
	check(tracer._effect_lights().size() == with_window.size(), "a pooled lamp reused for an authored window regains its PT contribution")
	var held := tracer._raster_lamps.size()
	for i in 80:
		var temporary := OmniLight3D.new()
		effects.add_child(temporary)
		tracer._authored_lamp(temporary, [])
		temporary.free()
	check(tracer._raster_lamps.size() <= held + 1, "scripted light create/free churn cannot grow the PT restoration list through a long session")
	window.visible = false
	for i in ELPathTracing.LIGHT_LIMIT + 4:
		var extra := OmniLight3D.new()
		extra.position.x = 20 + i
		effects.add_child(extra)
		effects.lights[str(i)] = extra
	check(tracer._effect_lights().size() == ELPathTracing.LIGHT_LIMIT * 8, "large maps cannot overflow the fixed authored-light buffer")
	tracer._restore_effect_lights()
	check(shrine.light_cull_mask == mask and not shrine.has_meta("cull_mask") and tracer._raster_lamps.is_empty(), "turning tracing off restores every authored raster lamp")
	check(not window.has_meta("cull_mask") and window.light_cull_mask == window_mask, "map object lamps return to raster lighting when tracing stops")
	check(not window.visible, "restoring raster light ownership preserves a live lamp's hidden state")
	map.free()
	effects.free()
	tracer.free()

func _fogged_painted_batch() -> void:
	var world := ELAdventureScene.new()
	root.add_child(world)
	var source := StandardMaterial3D.new()
	source.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	source.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	var baked := ELAdventureBakedLight.new()
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_colors = true
	batch.multimesh.mesh = BoxMesh.new()
	batch.multimesh.instance_count = 1
	batch.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	batch.multimesh.set_instance_color(0, Color(0.25, 0.25, 0.25))
	batch.material_override = baked.material_for(source)
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	world.add_child(batch)
	var tracer := ELPathTracing.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._static_nodes.assign([batch])
	tracer._scan_statics([])
	var saved: Array = tracer._static_cache.get(batch.get_instance_id(), [])
	check(not saved.is_empty() and int(saved[3]) == 1 and not source.vertex_color_use_as_albedo, "painted map batches forward their per-instance fog tint without mutating shared source materials")
	if DisplayServer.get_name() != "headless":
		check(saved[2].size() == 1 and saved[2][0].size() == 3 and saved[2][0][2] == 64, "the rendered batch's actual remembered tint reaches its ray instance")
	tracer.free()
	world.free()

func _compile_programs() -> void:
	var rd := RenderingServer.get_rendering_device()
	var rays := RDShaderSource.new()
	rays.set_stage_source(RenderingDevice.SHADER_STAGE_RAYGEN, ELPathTraceShaders.RAYGEN)
	rays.set_stage_source(RenderingDevice.SHADER_STAGE_CLOSEST_HIT, ELPathTraceShaders.CLOSEST_HIT)
	rays.set_stage_source(RenderingDevice.SHADER_STAGE_MISS, ELPathTraceShaders.MISS)
	var spirv := rd.shader_compile_spirv_from_source(rays)
	var errors := ""
	for stage: int in [RenderingDevice.SHADER_STAGE_RAYGEN, RenderingDevice.SHADER_STAGE_CLOSEST_HIT, RenderingDevice.SHADER_STAGE_MISS]: errors += spirv.get_stage_compile_error(stage)
	check(errors.is_empty(), "night ray programs compile: " + errors)
	for guides: bool in [false, true]:
		var source := RDShaderSource.new()
		source.source_compute = ELPathTraceShaders.reconstruction_filter() if guides else ELPathTraceShaders.FILTER
		var compiled := rd.shader_compile_spirv_from_source(source)
		check(compiled.compile_error_compute.is_empty(), "%s compiles: %s" % ["Ray Reconstruction guides" if guides else "night light composite", compiled.compile_error_compute])

func _lava_inputs() -> void:
	var tracer := ELPathTracing.new()
	var world := ELAdventureScene.new()
	world.terrain = ELAdventureTerrain.new()
	world.add_child(world.terrain)
	tracer._root = world
	check(tracer._map_lava_frame().is_empty(), "a map without authored lava sends no emission input")
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 0.3, 0.05, 0.5))
	world.terrain.lava_emission = ImageTexture.create_from_image(image)
	world.terrain.lava_bounds = Vector2(20, 12)
	var day := tracer._map_lava_frame()
	check(day.texture == world.terrain.lava_emission and day.bounds == Vector2(20, 12), "lava uses the terrain-owned authored mask and world bounds")
	tracer._env = Environment.new()
	tracer._env.set_meta(ELDayNight.LIGHT_GAIN, ELDayNight.NIGHT_AMBIENT)
	check(tracer._map_lava_frame() == day, "lava radiance is independent of daylight and reuses the same texture")
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/render/adventure_terrain.gdshader")
	material.set_shader_parameter("fog_enabled", true)
	material.set_shader_parameter("fog_from", world.terrain.lava_emission)
	material.set_shader_parameter("fog_to", world.terrain.lava_emission)
	material.set_shader_parameter("fog_size", Vector2i(10, 6))
	material.set_shader_parameter("fog_fade", 0.4)
	world.terrain.material = material
	var fog := tracer._map_lava_frame()
	check(fog.fog == Vector4(10, 6, 0.4, 1) and fog.fog_from == world.terrain.lava_emission and fog.fog_to == world.terrain.lava_emission, "lava visibility follows the terrain's live fog masks and fade")
	var battle := Node3D.new()
	tracer._root = battle
	check(tracer._map_lava_frame().is_empty(), "switching from the map to a battle removes the lava input")
	battle.free()
	world.free()
	tracer.free()

## Execute the real production composite on a tiny GPU image: full lava,
## rock, a transition, and a second animation colour under zero illumination.
## This catches both the surface-flag contract and accidental night scaling.
func _lava_composite() -> void:
	var rd := RenderingServer.create_local_rendering_device()
	check(rd != null, "a local GPU device is available for the lava composite probe")
	if rd == null: return
	var source := RDShaderSource.new()
	source.source_compute = ELPathTraceShaders.FILTER
	var spirv := rd.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		check(false, "lava composite probe compiles: " + spirv.compile_error_compute)
		rd.free()
		return
	var shader := rd.shader_create_from_spirv(spirv)
	var pipeline := rd.compute_pipeline_create(shader)
	var frame := PackedByteArray()
	frame.resize(ELPathTracing.Effect.FRAME_BYTES)
	frame.encode_u32(276, 4)
	frame.encode_u32(280, 1)
	for at in [320, 324, 328, 332]: frame.encode_float(at, ELDayNight.NIGHT_AMBIENT)
	var buffer := rd.storage_buffer_create(frame.size(), frame)
	var pixels := [Color(0.7, 0.12, 0.01), Color(0.2, 0.3, 0.4), Color(0.8, 0.2, 0.02), Color(0.2, 0.6, 0.1)]
	var coverage := [1.0, 0.0, 0.5, 1.0]
	var images: Array[RID] = []
	var format := RDTextureFormat.new()
	format.width = 4
	format.height = 1
	format.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	for index in 6:
		var data := Image.create(4, 1, false, Image.FORMAT_RGBAH)
		data.fill(Color(0, 0, 0, 0))
		for x in 4:
			if index == 1: data.set_pixel(x, 0, Color(0, 1, 0, 1))
			elif index == 3: data.set_pixel(x, 0, pixels[x])
			elif index == 4: data.set_pixel(x, 0, Color(coverage[x], coverage[x], coverage[x], 3.0))
		images.append(rd.texture_create(format, RDTextureView.new(), [data.get_data()]))
	var common := rd.uniform_set_create([ELPathTracing.Effect._storage(0, buffer)], shader, 0)
	var uniforms: Array[RDUniform] = []
	for i in 6: uniforms.append(ELPathTracing.Effect._image(i, images[i]))
	var surfaces := rd.uniform_set_create(uniforms, shader, 1)
	var commands := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(commands, pipeline)
	rd.compute_list_bind_uniform_set(commands, common, 0)
	rd.compute_list_bind_uniform_set(commands, surfaces, 1)
	var push := PackedInt32Array([1, 1, 0, 0]).to_byte_array()
	rd.compute_list_set_push_constant(commands, push, push.size())
	rd.compute_list_dispatch(commands, 1, 1, 1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var shown := Image.create_from_data(4, 1, false, Image.FORMAT_RGBAH, rd.texture_get_data(images[3], 0))
	var correct := true
	for x in 4:
		var expected: Color = pixels[x] * coverage[x]
		var actual := shown.get_pixel(x, 0)
		correct = correct and Vector3(actual.r, actual.g, actual.b).distance_to(Vector3(expected.r, expected.g, expected.b)) < 0.002
	check(correct, "the GPU composite preserves animated lava, darkens rock, and blends shore coverage under zero illumination")
	for rid: RID in [common, surfaces, pipeline, shader, buffer]: rd.free_rid(rid)
	for rid in images: rd.free_rid(rid)
	rd.free()
