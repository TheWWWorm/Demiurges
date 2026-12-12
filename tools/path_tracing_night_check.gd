extends SceneTree
## Asset-free checks for night relighting, material identity and preview
## history. A Forward+/Vulkan run also compiles the tracer's programs.
## Append -- --bench-lights for CPU timings with a crowded map light budget.
const Look := preload("res://src/render/path_trace_look.gd")
var failures := 0
var checks := 0

class FixtureLights extends ELPathTracing:
	var lamps := PackedFloat32Array()
	func _effect_lights(_delta := 0.0) -> PackedFloat32Array: return lamps

class CrowdedEffects extends ELAdventureEffects:
	var fixed := []
	var carried := []
	var fixed_reads := 0
	func glow_sources(figures_only := false, _objects_only := false, _frustum: Array[Plane] = [], _with_sources := false) -> Array:
		if not figures_only: fixed_reads += 1
		return carried if figures_only else fixed

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	_materials()
	_glow_coverage()
	_history()
	_lamps()
	_light_packing()
	_crowded_lamps()
	_ranked_lamps()
	_map_glow_collection()
	_fogged_painted_batch()
	_lava_inputs()
	_arena_receiver_inputs()
	_map_context()
	_map_night_share()
	if ELPathTracing.available():
		_compile_programs()
		_fire_history_gpu()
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
	check((ELPathTracing.SURFACE_ARENA_RECEIVER & ELPathTracing.SURFACE_NO_SUN_SHADOW) == 0,
		"receiver fading uses an independent flag and preserves scenery sun shadows")
	part.free()
	tracer.free()

func _map_context() -> void:
	var tracer := ELPathTracing.new()
	tracer._effect = ELPathTracing.Effect.new(Look.setup(1, 1, 1))
	var world := ELAdventureScene.new()
	var arena := ELArena.new()
	var environment := Environment.new()
	environment.set_meta(ELDayNight.LIGHT_GAIN, ELDayNight.NIGHT_AMBIENT)
	for sample: Array in [[world, null, false], [arena, arena, true], [arena, arena, false], [world, null, false]]:
		arena.edge_parameters.w = 1.0 if sample[2] else 0.0
		tracer._switch({"camera": null, "root": sample[0], "sun": null, "environment": environment, "effects": null, "arena": sample[1]})
		tracer._snapshot(0.0)
		var frame: Dictionary = tracer._effect._frame
		check((frame.user[1].z > 0.0) == (sample[0] == world),
			"actual scene handoff marks only adventure snapshots for map-night fill (%s)" % ("map" if sample[0] == world else ("outdoor arena" if sample[2] else "enclosed arena")))
		check(is_equal_approx(frame.user[0].w, Look.sky_share(1.0, ELDayNight.NIGHT_AMBIENT, sample[0] == world, sample[2])), "the sky's share follows the scene")
		check(is_equal_approx(frame.user[1].x, ELDayNight.NIGHT_AMBIENT),
			"map-night context selection preserves the frame's scene light gain")
	tracer._effect = null
	tracer.free()
	arena.free()
	world.free()

## The frame block the hooks read, with the game's own values in it.
func _frame_bytes(values: Dictionary) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(ELPathTracing.Effect.SHADERS.FRAME_BYTES + Look.USER_VEC4 * 16)
	for at: int in values:
		var v: Vector4 = values[at]
		for i in 4: bytes.encode_float(at + i * 4, v[i])
	return bytes

# Places in the block (pt_shaders.gd FRAME).
const SUN_DIRECTION := 224
const SUN_COLOR := 240
const AMBIENT := 256
const USER := 384

## Runs `main` with one part of the production hooks, from `from` up to `to`:
## its vec4s shown[] for each of the frame blocks given.
func _probe(what: String, from: String, to: String, main: String, frames: Array[PackedByteArray], size: int, extra := "") -> Array[PackedFloat32Array]:
	var shown: Array[PackedFloat32Array] = []
	var begin := Look.HOOKS.find(from)
	var end := Look.HOOKS.find(to, begin)
	check(begin >= 0 and end > begin, "production %s are available to the GPU probe" % what)
	if begin < 0 or end <= begin: return shown
	var rd := RenderingServer.create_local_rendering_device()
	check(rd != null, "a local GPU device is available for %s" % what)
	if rd == null: return shown
	var source := RDShaderSource.new()
	source.source_compute = "#version 460\n#define PT_USER_VEC4 %d\n" % Look.USER_VEC4 + ELPathTracing.Effect.SHADERS.FRAME + Look.COMMON + Look.HOOKS.substr(begin, end - begin) + extra \
		+ "\nlayout(local_size_x = 1) in;\nlayout(set = 1, binding = 0, std430) buffer Results { vec4 shown[]; };\nvoid main() {\n" + main + "\n}\n"
	var spirv := rd.shader_compile_spirv_from_source(source)
	check(spirv.compile_error_compute.is_empty(), "production %s compile: %s" % [what, spirv.compile_error_compute])
	if not spirv.compile_error_compute.is_empty():
		rd.free()
		return shown
	var shader := rd.shader_create_from_spirv(spirv)
	var pipeline := rd.compute_pipeline_create(shader)
	var buffer := rd.storage_buffer_create(frames[0].size())
	var output := rd.storage_buffer_create(size * 16)
	var common := rd.uniform_set_create([ELPathTracing.Effect._storage(0, buffer)], shader, 0)
	var result_set := rd.uniform_set_create([ELPathTracing.Effect._storage(0, output)], shader, 1)
	for bytes in frames:
		rd.buffer_update(buffer, 0, bytes.size(), bytes)
		var commands := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(commands, pipeline)
		rd.compute_list_bind_uniform_set(commands, common, 0)
		rd.compute_list_bind_uniform_set(commands, result_set, 1)
		rd.compute_list_dispatch(commands, 1, 1, 1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		shown.append(rd.buffer_get_data(output).to_float32_array())
	for rid: RID in [common, result_set, pipeline, shader, buffer, output]: rd.free_rid(rid)
	rd.free()
	return shown

func _fire_history_gpu() -> void:
	var frames: Array[PackedByteArray] = []
	for kind: float in [-1.0, 0.0, 1.0, 2.0]:
		frames.append(_frame_bytes({USER: Vector4(0, kind, 0, 0)}))
	var begin := Look.HOOKS.find("const float EFFECT_LIGHT_KNEE")
	var end := Look.HOOKS.find("// -- lava", begin)
	var shown := _probe("spell fire history", "#define PT_HOOK_LAMP_HISTORY", "#define PT_HOOK_FALLOFF", """
	float history = pt_hook_lamp_history(frame.user[0], 0.75);
	float dim = pt_hook_lamps(vec3(0.75), 0.75).x;
	history += pt_hook_lamp_history(vec4(0.0), 5.25);
	shown[0] = vec4(history, dim, dm_expected, pt_hook_lamps(vec3(6.0), 7.0).x);
""", frames, 1, Look.HOOKS.substr(begin, end - begin))
	if shown.size() != 4: return
	check(shown[0][0] == 0.0 and shown[1][0] == 0.0 and shown[2][0] == -0.75 and shown[3][0] == 0.75,
		"ordinary spells and fire use separate history signals while torches and carried glows stay steady")
	var correct := true
	for row in shown:
		correct = correct and row[1] == 0.75 and row[2] == 6.0 and absf(row[3] - (6.0 - 3.0 * exp(-1.0))) < 0.0001
	check(correct, "all lamp types contribute once to brightness rolloff without dimming a lone weak lamp")

func _arena_edge_gpu() -> void:
	var frames: Array[PackedByteArray] = []
	for outdoors: float in [1.0, 0.0]:
		frames.append(_frame_bytes({USER + 64: Vector4(16.0, 27.5, 0.1, outdoors),
			USER + 80: Vector4(-1.0, 0.0, 0.0, 100.0), USER + 96: Vector4(0.0, 0.0, -1.0, -77.0)}))
	var shown := _probe("arena edge helpers", "float arena_edge_factor(", "// -- sky and sun", """
 shown[0]=vec4(arena_edge_factor(vec3(100.0,0.0,-77.0)), arena_edge_factor(vec3(84.0,0.0,-77.0)),
  arena_edge_factor(vec3(78.25,0.0,-77.0)), arena_edge_factor(vec3(72.5,0.0,-77.0)));""", frames, 1)
	if shown.size() < 2: return
	for i in 2:
		var expected := [1.0, 1.0, 0.55, 0.1] if i == 0 else [1.0, 1.0, 1.0, 1.0]
		var correct := true
		for k in 4: correct = correct and absf(shown[i][k] - expected[k]) < 0.00001
		check(correct, "GPU arena fade matches moved/reversed world coordinates" if i == 0 else "GPU map/indoor path bypasses arena fading exactly")

## The share of the ambient light the traced sky keeps, by time of day.
func _map_night_share() -> void:
	for sky: float in [0.0, 1.0, 2.0]:
		var shares := PackedFloat32Array()
		var bounded := true
		var monotone := true
		var previous := 1.0
		for gain: float in [0.06, 0.09999, 0.1, 0.10001, 0.15, 0.23161533, 0.3, 0.4, 0.44999, 0.45, 0.45001, 0.6, 1.0]:
			var share := Look.sky_share(sky, gain, true, false)
			shares.append(share)
			bounded = bounded and share >= 0.0 and share <= 1.0
			monotone = monotone and share <= previous + 0.000001
			previous = share
		check(bounded and monotone, "the map-night sky share stays bounded as daylight grows (sky %.1f)" % sky)
		check(absf(shares[1] - shares[3]) < 0.0001 and absf(shares[8] - shares[10]) < 0.0001,
			"the map-night sky share is continuous at both twilight boundaries (sky %.1f)" % sky)
		check(shares[0] == 0.0 if sky == 0.0 else shares[0] > 0.28 * sky,
			"a map's night retains extra sky fill while respecting the disabled-sky option (sky %.1f)" % sky)
		check(Look.sky_share(sky, 1.0, true, false) == Look.sky_share(sky, 1.0, false, false), "map daylight has the ordinary sky share (sky %.1f)" % sky)
		var arena_kept := true
		for gain: float in [0.06, 0.275, 1.0]:
			# Fixed legacy contracts: indoor stays .28; outdoor .50/.39/.28.
			var expected := 0.5 if gain < 0.1 else (0.28 if gain > 0.45 else 0.39)
			arena_kept = arena_kept and absf(Look.sky_share(sky, gain, false, false) - 0.28 * sky) < 0.000001 and absf(Look.sky_share(sky, gain, false, true) - expected * sky) < 0.000001
		check(arena_kept, "enclosed and outdoor arenas retain their existing sky response (sky %.1f)" % sky)

## The production sunlight, rather than a second copy of its formula.
func _map_night_gpu() -> void:
	var frames: Array[PackedByteArray] = []
	for sky: float in [0.0, 1.0, 2.0]:
		var gains := [0.06, 0.1, 0.15, 0.3, 0.45, 0.6, 1.0]
		for phase: float in [0.0, 0.23, 0.25, 0.27, 0.5, 0.7, 0.74, 0.75, 0.765, 0.8, 0.99999]: gains.append(ELDayNight.ambient_strength(phase))
		for gain: float in gains:
			# A tiny positive moon energy catches a negative remainder at sky strength 2.
			frames.append(_frame_bytes({SUN_DIRECTION: Vector4(0.0, 0.5, 0.0, 0.0), SUN_COLOR: Vector4(0.000001, 0.000001, 0.000001, 1.0),
				AMBIENT: Vector4(0.7 * gain, 0.7 * gain, 0.7 * gain, 0.0),
				USER: Vector4(0.0, 0.0, 0.0, Look.sky_share(sky, gain, true, false)), USER + 16: Vector4(gain, 1000.0, 0.0, 0.0)}))
	var shown := _probe("sky and sunlight helpers", "const vec3 SKY_TINT", "// A direction to a random point", "shown[0] = vec4(sky_on_level().x, traced_sun(0.5, false));", frames, 1)
	var sound := not shown.is_empty()
	for value in shown:
		for channel in value: sound = sound and is_finite(channel) and channel >= 0.0
	check(sound, "GPU moonlight and sky stay finite and nonnegative at every sky strength and time of day")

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

func _glow_coverage() -> void:
	var tracer := ELPathTracing.new()
	var glow := StandardMaterial3D.new()
	glow.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1, 1, 1, 0.25)
	var model := _model(glow)
	var part: MeshInstance3D = model.parts.body
	var record: PackedByteArray = tracer._material(tracer._surface(part, true))[0]
	var coverage := ELPathTracing.Effect.SURFACE_THIN | ELPathTracing.Effect.SURFACE_ALPHA
	check((record.decode_u32(8) & coverage) == ELPathTracing.Effect.SURFACE_THIN and record.decode_float(28) == 0.25,
		"a fading glow sends its opacity to the tracer as a soft card")
	var source: String = ELPathTracing.Effect.SHADERS.sources(Look.setup(1, 1, 1)).trace
	check(source.get_slice("#define PT_SOFT_CARDS ", 1).begins_with("1"),
		"the game trace shader tests blended glow opacity on bounce rays")
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	glow.alpha_scissor_threshold = 0.125
	record = tracer._material(tracer._surface(part, true))[0]
	check((record.decode_u32(8) & coverage) == ELPathTracing.Effect.SURFACE_ALPHA and record.decode_float(28) == 0.5,
		"cutout glow still uses a hard threshold adjusted for tint alpha")
	model.free()
	tracer.free()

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
	var records := ELPathTracing._light_records(day)
	var look: String = load("res://src/render/path_trace_look.gd").HOOKS
	check(records[13] == -1.0 and records[16 + 13] == 0.0 and look.contains("if (extra.y < -0.5) return dm_receiver == 1.0 ? 0.0") and ground.contains("if (ground_light_count > 0) {"), "a node's lamp colours the painted ground while tracing too, and is not traced on it as well")
	var expected := shrine.light_color.srgb_to_linear() * shrine.light_energy
	check(Vector3(day[4], day[5], day[6]).is_equal_approx(Vector3(expected.r, expected.g, expected.b)), "authored lamp colour and energy survive registration")
	var story := scripted.light_color.srgb_to_linear() * scripted.light_energy
	var packed := PackedFloat32Array([3, 2, -4, 0.15, expected.r, expected.g, expected.b, -shrine.omni_range,
		-3, 2, 4, 0.15, story.r, story.g, story.b, scripted.omni_range])
	check(day.to_byte_array() == packed.to_byte_array(), "map and scripted light pairs match the exact compact layout")
	scripted.light_negative = true
	check(tracer._effect_lights() == day.slice(0, 8), "a negative scripted lamp cannot add light or occupy a ray budget slot")
	scripted.light_negative = false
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
		effects.lights["temporary"] = temporary
		tracer._effect_lights()
		effects.lights.erase("temporary")
		temporary.free()
	check(tracer._raster_lamps.size() <= held + 1, "scripted light create/free churn cannot grow the PT restoration list through a long session")
	window.visible = false
	for i in ELPathTracing.LIGHT_LIMIT + 4:
		var extra := OmniLight3D.new()
		extra.position.x = 20 + i
		effects.add_child(extra)
		effects.lights[str(i)] = extra
	check(tracer._effect_lights().size() == ELPathTracing.LIGHT_LIMIT * 8, "large maps cannot overflow the fixed authored-light buffer")
	check(tracer._raster_lamps.size() == held + ELPathTracing.LIGHT_LIMIT + 4,
		"a batch of lamps drops retired registrations while retaining every live lamp, including those outside the ray budget")
	if OS.get_cmdline_user_args().has("--bench-lights"):
		var samples := []
		for i in 55:
			tracer._restore_effect_lights()
			var start := Time.get_ticks_usec()
			tracer._effect_lights()
			if i >= 4: samples.append(Time.get_ticks_usec() - start)
		samples.sort()
		print("Map lamp registration and packing, %d lamps, median us: %s" % [tracer._raster_lamps.size(), samples[25]])
	tracer._restore_effect_lights()
	check(shrine.light_cull_mask == mask and not shrine.has_meta("cull_mask") and tracer._raster_lamps.is_empty(), "turning tracing off restores every authored raster lamp")
	check(not window.has_meta("cull_mask") and window.light_cull_mask == window_mask, "map object lamps return to raster lighting when tracing stops")
	check(not window.visible, "restoring raster light ownership preserves a live lamp's hidden state")
	map.free()
	effects.free()
	tracer.free()

func _light_packing() -> void:
	var lights := PackedFloat32Array()
	var expected := PackedFloat32Array()
	check(ELPathTracing._light_records(lights).is_empty(), "a dark frame has no light records")
	var radius := ELPathTracing.SPELL_SHADOW_SIZE / 0.7
	for i in ELPathTracing.LIGHT_LIMIT / 4:
		# Ordinary lamp, painted map node, narrow spell and broad fire.
		lights.append_array([i, 1, 2, 0.3, 0.1, 0.2, 0.3, 7,
			i, 4, 5, 0.1, 1, 2, 3, -9,
			i, 6, 7, -0.5, 4, 5, 6, 12,
			i, 8, 9, -1.5, 7, 8, 9, -16])
		expected.append_array([i, 1, 2, 0.3, 0.1, 0.2, 0.3, 7, 0, 0, 0, -2, 0.3, 0, 0, 0,
			i, 4, 5, 0.1, 1, 2, 3, 9, 0, 0, 0, -2, 0.1, -1, 0, 0,
			i, 6, 7, radius, 4, 5, 6, 12, 0, 0, 0, -2, 0.5, 1, ELPathTracing.SPELL_BODY_CLEARANCE, 0,
			i, 8, 9, radius, 7, 8, 9, 16, 0, 0, 0, -2, 1.5, 2, 1.5, 0])
	var records := ELPathTracing._light_records(lights)
	check(records.to_byte_array() == expected.to_byte_array(), "all four lamp types preserve exact packed values, flags, clearance and padding")
	var tracer := FixtureLights.new()
	tracer._root = Node3D.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	tracer.lamps = lights.slice(0, 24)
	tracer._snapshot(0.016)
	check(not tracer._effect._frame.track_lamp_colour and tracer._effect._frame.lights == expected.slice(0, 48),
		"ordinary lamps, painted nodes and non-fire spells need no lamp colour history")
	check(not tracer._effect._frame.has("tracked_lamps"), "untracked lights omit the optional index list")
	tracer.lamps = lights.slice(0, 32)
	tracer._snapshot(0.016)
	var queued: PackedFloat32Array = tracer._effect._frame.lights
	var queued_indices: PackedInt32Array = tracer._effect._frame.get("tracked_lamps", PackedInt32Array())
	tracer._snapshot(0.016)
	check(tracer._effect._frame.track_lamp_colour and queued == expected.slice(0, 64) and tracer._effect._frame.lights == queued,
		"a fire in the last slot enables colour history even on an unchanged benchmark frame")
	check(queued_indices == PackedInt32Array([3]) and tracer._effect._frame.get("tracked_lamps") == queued_indices,
		"sparse fire tracking uses final zero-based lamp indices on first and cached frames")
	tracer.lamps[31] = 16.0
	tracer._snapshot(0.016)
	check(not tracer._effect._frame.track_lamp_colour and tracer._effect._frame.lights[61] == 1.0 and queued[61] == 2.0,
		"changing a fire to a spell clears history tracking and preserves queued records")
	check(not tracer._effect._frame.has("tracked_lamps") and queued_indices == PackedInt32Array([3]),
		"extinguishing the last fire drops the list without mutating queued indices")
	tracer.lamps = lights.duplicate()
	tracer._snapshot(0.016)
	check(tracer._effect._frame.get("tracked_lamps") == PackedInt32Array(range(3, ELPathTracing.LIGHT_LIMIT, 4)),
		"a full mixed budget reports every fire through the final lamp slot")
	tracer.lamps = lights.slice(24, 32)
	tracer._snapshot(0.016)
	check(tracer._effect._frame.track_lamp_colour and not tracer._effect._frame.has("tracked_lamps"),
		"an all-fire frame retains full history tracking without an index list")
	tracer.lamps.clear()
	tracer._snapshot(0.016)
	check(not tracer._effect._frame.track_lamp_colour and tracer._effect._frame.lights.is_empty(),
		"a dark snapshot drops all cached records and tracking")
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	tracer._sun = sun
	sun.light_negative = true
	tracer._snapshot(0.016)
	check(tracer._effect._frame.sun_color == Vector4.ZERO, "a negative sun contributes no positive radiance")
	sun.light_negative = false
	tracer._snapshot(0.016)
	check(tracer._effect._frame.sun_color == Vector4.ONE, "restoring a positive sun restores traced sunlight")
	tracer._sun = null
	sun.free()
	if OS.get_cmdline_user_args().has("--bench-lights"):
		var samples := []
		var cached := []
		var changing := []
		var sparse := []
		var moving := lights.duplicate()
		var single := lights.duplicate()
		for i in range(31, single.size() - 1, 32): single[i] = 16.0
		for i in 55:
			var start := Time.get_ticks_usec()
			for j in 100: ELPathTracing._light_records(lights)
			if i >= 4: samples.append((Time.get_ticks_usec() - start) / 100.0)
			start = Time.get_ticks_usec()
			for j in 100: tracer._frame_light_records(lights)
			if i >= 4: cached.append((Time.get_ticks_usec() - start) / 100.0)
			start = Time.get_ticks_usec()
			for j in 100:
				moving[0] = j
				tracer._frame_light_records(moving)
			if i >= 4: changing.append((Time.get_ticks_usec() - start) / 100.0)
			start = Time.get_ticks_usec()
			for j in 100:
				single[0] = j
				tracer._frame_light_records(single)
			if i >= 4: sparse.append((Time.get_ticks_usec() - start) / 100.0)
		samples.sort()
		cached.sort()
		changing.sort()
		sparse.sort()
		print("Mixed light packing CPU median us/frame: ", samples[25])
		print("Mixed light unchanged CPU median us/frame: ", cached[25])
		print("Mixed light changing CPU median us/frame: ", changing[25])
		print("Mixed light one fire changing CPU median us/frame: ", sparse[25])
		_bench_moving_lights(tracer, single)
	tracer._root.free()
	tracer._effect = null
	tracer.free()

## Time both CPU stages together, excluding the GPU upload. Alternate
## between two packets so the compact input and all positions change.
func _bench_moving_lights(tracer: FixtureLights, packet: PackedFloat32Array) -> void:
	var other := packet.duplicate()
	for at in range(0, packet.size(), 8):
		other[at + 2] += 0.125
	var effect := tracer._effect
	effect._light_count = packet.size() / 8
	effect._lights_sent = tracer._frame_light_records(packet).to_byte_array()
	var empty := PackedInt32Array()
	var times := [[], []]
	for rep in 19:
		for mode in 2:
			var start := Time.get_ticks_usec()
			for j in 100:
				var records := tracer._frame_light_records(other if j % 2 == 0 else packet).to_byte_array()
				effect._grid_changed = false
				effect._lamp_changes(records, effect._light_count, true, empty if mode == 0 else tracer._tracked_lamps)
				effect._lights_sent = records
			if rep >= 4: times[mode].append((Time.get_ticks_usec() - start) / 100.0)
	for samples: Array in times: samples.sort()
	print("Moving lights with one fire, packing and comparison CPU median us/frame, full %.2f, selected %.2f" % [times[0][7], times[1][7]])

func _map_glow_collection() -> void:
	var effects := ELAdventureEffects.new()
	root.add_child(effects)
	effects.set_process(false)
	var node := MultiMeshInstance3D.new()
	effects.add_child(node)
	node.position = Vector3(3, 0, 0)
	var patches := [[Vector3.UP, 0.3, Vector3.ONE], [Vector3.BACK, 0.1, Vector3.RIGHT]]
	var fixed := {"node": node, "file": ELParticleFile.new(), "frame": 1, "glow_frame": 1,
		"glow_class": [1, -1], "glows": patches, "light_owner": "fort", "light_piece": 2}
	var carried := fixed.duplicate()
	carried.anchor = node
	effects.effects.cast = carried
	effects.effects.lamp = fixed
	var world := [[Vector3(3, 1, 0), 0.3, Vector3.ONE, false, 0], [Vector3(3, 0, 1), 0.1, Vector3.RIGHT, false, 0]]
	var figures := ELCombatEffects._figure_lights(world)
	check(effects.glow_sources(true) == figures and effects.glow_sources(false, true) == world and effects.glow_sources() == figures + world,
		"map glow collection preserves carried grouping, object patches and combined order")
	var labelled := effects.glow_sources(false, true, [], true)
	check(labelled[0] == world[0] + [false, "fort", "lamp", 2] and patches[0].size() == 3,
		"raster source labels leave cached local glow patches intact")
	node.position.y += 1
	check(effects.glow_sources(false, true)[0][0] == Vector3(3, 2, 0), "cached glow patches follow their current world transform")
	if OS.get_cmdline_user_args().has("--bench-lights"):
		var dark := fixed.duplicate()
		dark.glow_class = [0, -1]
		for i in 998:
			effects.effects[str(i)] = carried if i < 23 else (fixed if i < 150 else dark)
		for figures_only in [true, false]:
			var samples := []
			for i in 55:
				var start := Time.get_ticks_usec()
				for j in 10: effects.glow_sources(figures_only, not figures_only)
				if i >= 4: samples.append((Time.get_ticks_usec() - start) / 10.0)
			samples.sort()
			print("1000 map effects, figures_only=%s median us/call: %s" % [figures_only, samples[25]])
	effects.free()

func _ranked_lamps() -> void:
	var effects := CrowdedEffects.new()
	root.add_child(effects)
	effects.set_process(false)
	var tracer := ELPathTracing.new()
	tracer._adventure_effects.assign([effects])
	# Unsorted distances, each shared by two lamps of distinct colours.
	for i in 256:
		var lamp := OmniLight3D.new()
		lamp.position.z = -1 - ((i / 2 * 73) % 128)
		lamp.light_color = Color.RED if i % 2 == 0 else Color.BLUE
		effects.add_child(lamp)
		effects.lights[str(i)] = lamp
	var lamps := tracer._effect_lights(0.016)
	var ordered := lamps.size() == ELPathTracing.LIGHT_LIMIT * 8
	for i in lamps.size() / 8:
		ordered = ordered and lamps[i * 8 + 2] == -1 - i / 2 and lamps[i * 8 + (4 if i % 2 == 0 else 6)] > 0
	check(ordered, "equal-distance lamps keep collection order inside the nearest-light budget")
	if OS.get_cmdline_user_args().has("--bench-lights"):
		var samples := []
		for i in 55:
			var start := Time.get_ticks_usec()
			for j in 10: tracer._effect_lights(0.016)
			if i >= 4: samples.append((Time.get_ticks_usec() - start) / 10.0)
		samples.sort()
		print("256 map lamps, median us/frame: ", samples[25])
	for lamp: OmniLight3D in effects.lights.values(): lamp.hide()
	for i in 128:
		effects.fixed.append([Vector3(i * 8, 1, -8), 0.4, Vector3.ONE * (0.01 + 0.0001 * (i / 2))])
	var glows := tracer._effect_lights(0.1)
	var merged: Array = tracer._merged_glows[effects]
	var strongest := glows.size() == ELPathTracing.LIGHT_LIMIT * 8
	for i in glows.size() / 8:
		strongest = strongest and glows[i * 8] == merged[i][0].x and is_equal_approx(glows[i * 8 + 4], 0.01 + 0.0001 * (63 - i / 2))
	check(strongest, "brightest particle glows win the remaining budget and retain merged order for equal energy")
	var mixed := [[Vector3.ZERO, 0.4, Vector3.ZERO], [Vector3.LEFT, 0.4, Vector3.UP],
		[Vector3.RIGHT, 0.4, Vector3.RIGHT], [Vector3.BACK, 0.4, Vector3.ONE]]
	check(ELPathTracing._rank_lights(mixed, 2, false) == [mixed[3], mixed[1]],
		"the first of equally bright glow records wins a tie at the budget boundary")
	if OS.get_cmdline_user_args().has("--bench-lights"):
		var samples := []
		for i in 55:
			var start := Time.get_ticks_usec()
			for j in 4: tracer._effect_lights(1.0 / 60.0)
			if i >= 4: samples.append((Time.get_ticks_usec() - start) / 4.0)
		samples.sort()
		print("128 particle glows, median us/frame: ", samples[25])
	tracer._restore_effect_lights()
	tracer.free()
	effects.free()

func _crowded_lamps() -> void:
	var effects := CrowdedEffects.new()
	root.add_child(effects)
	effects.set_process(false)
	var camera := Camera3D.new()
	effects.add_child(camera)
	var tracer := ELPathTracing.new()
	tracer._camera = camera
	tracer._adventure_effects.assign([effects])
	for i in 72:
		var lamp := OmniLight3D.new()
		lamp.position.z = -91 + i
		effects.add_child(lamp)
		effects.lights[str(i)] = lamp
	for i in 96:
		effects.fixed.append([Vector3(i * 4, 1, -8), 0.4, Vector3.ONE * (0.25 + 0.01 * i)])
	for i in 32:
		effects.carried.append([Vector3(i * 0.1, 2, -4), 0.3, Vector3.ONE, false, 1])
	var data := tracer._effect_lights(1.0 / 60.0)
	var ordered := data.size() == ELPathTracing.LIGHT_LIMIT * 8
	for i in data.size() / 8: ordered = ordered and data[i * 8 + 2] == -20 - i
	check(ordered, "the nearest 64 authored lamps take priority over brighter particle glows")
	if OS.get_cmdline_user_args().has("--bench-lights"):
		var samples := []
		for i in 35:
			var start := Time.get_ticks_usec()
			# Four 60 Hz frames include one 15 Hz map glow refresh.
			for frame in 4:
				var lights := tracer._effect_lights(1.0 / 60.0)
				ELPathTracing._light_records(lights)
			if i >= 4: samples.append((Time.get_ticks_usec() - start) / 4.0)
		samples.sort()
		print("Crowded lamp CPU median us/frame: ", samples[15])
	check(effects.fixed_reads == 0, "a full authored budget skips stationary particle collection entirely")
	for lamp: OmniLight3D in effects.lights.values(): lamp.hide()
	effects.fixed.clear()
	effects.carried.clear()
	data = tracer._effect_lights(0.1)
	check(data.size() == 32 * 8 and data[2] == -4, "carried glows keep their fade history even while authored lamps fill the budget")
	for lamp: OmniLight3D in effects.lights.values(): lamp.show()
	tracer._effect_lights(0.001)
	effects.fixed.append([Vector3(10, 2, -11), 0.4, Vector3.ONE])
	for lamp: OmniLight3D in effects.lights.values(): lamp.hide()
	data = tracer._effect_lights(0.001)
	check(data.size() == 33 * 8 and data[2] == -11 and effects.fixed_reads == 2,
		"the first unsaturated frame samples current particle lights even between map refreshes")
	var held := [[Vector3.ZERO, 0.3, Vector3.ONE, -4.0], [Vector3.LEFT, 0.3, Vector3.ONE, 4.0],
		[Vector3.RIGHT * 0.25, 0.3, Vector3.ONE, 4.0], [Vector3.LEFT * 0.25, 0.3, Vector3.ONE, 4.0]]
	var settled := tracer._steady_lights([[Vector3.ZERO, 0.3, Vector3.ONE, 4.0]], held, 0.1, 0.2, 0.25)
	check(settled.size() == 4 and is_equal_approx(settled[0][0].x, 0.25 * exp(-0.5)) and settled[1][3] < 0.0,
		"settling skips a coincident fire and keeps the first equally close matching lamp")
	tracer._restore_effect_lights()
	tracer.free()
	effects.free()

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
		check(saved[2].size() == 1 and saved[2][0].size() == 4 and saved[2][0][3] == 64, "the rendered batch's actual remembered tint reaches its ray instance")
	tracer.free()
	world.free()

func _compile_programs() -> void:
	var rd := RenderingServer.get_rendering_device()
	var programs: Dictionary = ELPathTracing.Effect.SHADERS.sources(Look.setup(ELPathTracing.LIGHT_LIMIT, ELPathTracing.LAYERS, ELPathTracing.LAYER_SIZE))
	for name: String in ["trace", "expand", "skin", "lamps", "filter", "composite"]:
		var source := RDShaderSource.new()
		source.source_compute = programs[name]
		var compiled := rd.shader_compile_spirv_from_source(source)
		check(compiled.compile_error_compute.is_empty(), "the %s program compiles: %s" % [name, compiled.compile_error_compute])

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
	source.source_compute = ELPathTracing.Effect.SHADERS.sources(Look.setup(1, 1, 1)).composite
	var spirv := rd.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		check(false, "lava composite probe compiles: " + spirv.compile_error_compute)
		rd.free()
		return
	var shader := rd.shader_create_from_spirv(spirv)
	var pipeline := rd.compute_pipeline_create(shader)
	var night := ELDayNight.NIGHT_AMBIENT
	var frame := _frame_bytes({USER + 16: Vector4(night, 1000.0, 0.0, 1.5 * night)})
	frame.encode_u32(276, 4)
	frame.encode_u32(280, 1)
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
			if index == 1 or index == 2: data.set_pixel(x, 0, Color(0, 1, 0, 1))
			elif index == 3: data.set_pixel(x, 0, pixels[x])
			# (lava's share of the texel and its tag, else the plain ground's)
			elif index == 4: data.set_pixel(x, 0, Color(coverage[x], coverage[x], coverage[x], 6.0 if coverage[x] > 0.0 else 4.0))
		images.append(rd.texture_create(format, RDTextureView.new(), [data.get_data()]))
	var common := rd.uniform_set_create([ELPathTracing.Effect._storage(0, buffer)], shader, 0)
	var uniforms: Array[RDUniform] = []
	for i in 6: uniforms.append(ELPathTracing.Effect._image(i, images[i]))
	var surfaces := rd.uniform_set_create(uniforms, shader, 1)
	var commands := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(commands, pipeline)
	rd.compute_list_bind_uniform_set(commands, common, 0)
	rd.compute_list_bind_uniform_set(commands, surfaces, 1)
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
