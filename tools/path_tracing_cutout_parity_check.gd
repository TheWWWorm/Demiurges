extends "world_map_lighting_capture.gd"
## Same-process shader comparison on a frozen native map. The original capture
## startup/fog/camera path is reused; no player data is written (use isolated
## APPDATA). Both ray programs use the same GPU geometry, textures, lights,
## raster depth/normals, frame seed and zero history. This is a parity fixture,
## never an FPS benchmark. --check-only is safe without a rendering device.
##
## godot --headless --path game --script ../tools/path_tracing_cutout_parity_check.gd -- --check-only
## godot --path game --rendering-method forward_plus --rendering-driver vulkan \
##   --script ../tools/path_tracing_cutout_parity_check.gd -- \
##   --only=el1:maps/mmission05 --points=point-01 --phases=day,night --modes=pt \
##   --out=../build/dense-map-pt-performance/cutout-parity

const BASELINE_DEFAULT := "res://../build/dense-map-pt-performance/shader-deferred-hit-baseline.gd"
var baseline_programs := {}
var parity := {"checks": [], "cases": [], "failures": []}
var runtime_log := RuntimeLog.new()
var runtime_errors_seen := 0

class RuntimeLog extends Logger:
	var mutex := Mutex.new()
	var errors: Array[Dictionary] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING: return
		mutex.lock()
		errors.append({"function": function, "file": file, "line": line, "code": code, "rationale": rationale, "type": error_type})
		mutex.unlock()

	func snapshot() -> Array[Dictionary]:
		mutex.lock()
		var result := errors.duplicate(true)
		mutex.unlock()
		return result

class ProbeEffect extends ELPathTracing.Effect:
	var proof_shader := RID()
	var proof_pipeline := RID()
	var proof_buffer := RID()
	var output_buffer := RID()
	var proof_frames := 0
	var proof_seed := 19
	const INPUT_PROOF := '''#version 450
layout(local_size_x=8, local_size_y=8) in;
layout(set=0,binding=0) uniform sampler2D depth_image;
layout(set=0,binding=1) uniform sampler2D normal_image;
layout(set=0,binding=2,std430) writeonly buffer Proof { uint data[]; } proof;
layout(set=0,binding=3) uniform sampler2D lighting_image;
layout(set=0,binding=4) uniform sampler2D guide_image;
layout(set=0,binding=5) uniform sampler2D sun_image;
layout(set=0,binding=6,std430) writeonly buffer Output { uint data[]; } output_proof;
layout(push_constant,std430) uniform Push { ivec4 size; } push;
void main() {
	ivec2 p=ivec2(gl_GlobalInvocationID.xy);
	if(any(greaterThanEqual(p,push.size.xy))) return;
	uint at=uint(p.y*push.size.x+p.x)*5u;
	proof.data[at]=floatBitsToUint(texelFetch(depth_image,p,0).r);
	vec4 n=texelFetch(normal_image,p,0);
	for(uint i=0u;i<4u;i++) proof.data[at+1u+i]=floatBitsToUint(n[i]);
	uint pixel=uint(p.y*push.size.x+p.x);
	uint span=uint(push.size.x*push.size.y)*2u;
	vec4 light=texelFetch(lighting_image,p,0);
	vec4 guide=texelFetch(guide_image,p,0);
	// The depth<=0 early return does not write sun_out. These texels are
	// undefined and outside the output proof, unlike all light/guide texels.
	vec4 sun=guide.w!=0.0 ? texelFetch(sun_image,p,0) : vec4(0.0);
	output_proof.data[pixel*2u]=packHalf2x16(light.xy);
	output_proof.data[pixel*2u+1u]=packHalf2x16(light.zw);
	output_proof.data[span+pixel*2u]=packHalf2x16(guide.xy);
	output_proof.data[span+pixel*2u+1u]=packHalf2x16(guide.zw);
	output_proof.data[span*2u+pixel*2u]=packHalf2x16(sun.xy);
	output_proof.data[span*2u+pixel*2u+1u]=packHalf2x16(sun.zw);
}'''

	func _trace(buffers: RenderSceneBuffersRD, scene: RenderSceneData, frame: Dictionary, size: Vector2i) -> void:
		# Reset inside the actual render callback, not asynchronously between
		# frames. The unmodified production shader sees identical frame inputs.
		_frame_number = proof_seed
		history_reset = true
		super._trace(buffers, scene, frame, size)
		if not proof_pipeline.is_valid(): return
		var set := UniformSetCacheRD.get_cache(proof_shader, 0, [
			_sampled(0, buffers.get_depth_layer(0), _nearest),
			_sampled(1, buffers.get_texture("forward_clustered", "normal_roughness"), _nearest),
			_storage(2, proof_buffer),
			_sampled(3, _images[_parity], _nearest),
			_sampled(4, _images[2 + _parity], _nearest),
			_sampled(5, _images[8 + _parity], _nearest),
			_storage(6, output_buffer)])
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, proof_pipeline)
		_rd.compute_list_bind_uniform_set(list, set, 0)
		var push := PackedInt32Array([size.x, size.y, 0, 0]).to_byte_array()
		_rd.compute_list_set_push_constant(list, push, push.size())
		_rd.compute_list_dispatch(list, (size.x + 7) / 8, (size.y + 7) / 8, 1)
		_rd.compute_list_end()
		proof_frames += 1

	func prepare_proof() -> bool:
		var source := RDShaderSource.new()
		source.source_compute = INPUT_PROOF
		var spirv := _rd.shader_compile_spirv_from_source(source)
		if not spirv.compile_error_compute.is_empty():
			printerr(spirv.compile_error_compute)
			return false
		proof_shader = _rd.shader_create_from_spirv(spirv, "Cutout parity input proof")
		if not proof_shader.is_valid(): return false
		proof_pipeline = _rd.compute_pipeline_create(proof_shader)
		if not proof_pipeline.is_valid(): return false
		proof_buffer = _rd.storage_buffer_create(_size.x * _size.y * 20)
		output_buffer = _rd.storage_buffer_create(_size.x * _size.y * 24)
		return proof_shader.is_valid() and proof_pipeline.is_valid() and proof_buffer.is_valid() and output_buffer.is_valid()

	func free_proof() -> void:
		for rid: RID in [proof_pipeline, proof_shader, proof_buffer, output_buffer]:
			if rid.is_valid(): _rd.free_rid(rid)
		proof_pipeline = RID()
		proof_shader = RID()
		proof_buffer = RID()
		output_buffer = RID()

func _arg(name: String, fallback: String) -> String:
	if name == "modes": fallback = "pt"
	elif name == "phases": fallback = "day,night"
	elif name == "pt-frames": fallback = "12"
	elif name == "out": fallback = ProjectSettings.globalize_path("res://../build/dense-map-pt-performance/cutout-parity")
	return super._arg(name, fallback)

func _check(ok: bool, message: String) -> void:
	parity.checks.append({"ok": ok, "message": message})
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		parity.failures.append(message)
		failures.append(message)

func _load_baseline() -> bool:
	var path := _arg("baseline", BASELINE_DEFAULT)
	if not FileAccess.file_exists(path):
		_check(false, "Baseline shader source exists")
		return false
	var frozen := GDScript.new()
	frozen.source_code = FileAccess.get_file_as_string(path).replace("class_name ELPathTraceShaders\r\n", "").replace("class_name ELPathTraceShaders\n", "")
	if frozen.reload() != OK:
		_check(false, "Baseline shader source parses as an anonymous read-only script")
		return false
	baseline_programs = frozen.get_script_constant_map()
	var current := (load("res://src/render/path_trace_shaders.gd") as Script).get_script_constant_map()
	for key: String in ["FRAME", "SCENE", "CLOSEST_HIT", "MISS", "EXPAND", "FILTER"]:
		_check(baseline_programs.get(key) == current.get(key), key + " is unchanged by deferred hit resolution")
	_check(baseline_programs.RAYGEN != current.RAYGEN, "Parity compares distinct baseline and candidate ray programs")
	parity.baseline = {"path": ProjectSettings.globalize_path(path), "sha256": FileAccess.get_sha256(path)}
	parity.current = {"path": "res://src/render/path_trace_shaders.gd", "sha256": FileAccess.get_sha256("res://src/render/path_trace_shaders.gd")}
	parity.method = "Native scene startup and camera from world_map_lighting_capture. Frozen simulation/poses, then both original ray programs swapped on one Effect with unchanged scene buffers. ProbeEffect fixes seed19 and forces history reset each render callback. Raster depth/normal samples and geometry/frame/light buffers are hashed. A diagnostic compute pass samples the original RGBA16F outputs and repacks their half-float values into an SSBO; lighting/guides and valid-pixel sun must be byte-identical with exact nonempty byte counts. Sun pixels with zero guide distance are excluded because depth<=0 does not write sun_out. Display PNGs are supporting evidence; procedural raster colour may differ if shader TIME cannot be frozen."
	return parity.failures.is_empty()

func _run() -> void:
	OS.add_logger(runtime_log)
	if not _load_baseline():
		quit(1)
		return
	if "--check-only" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		print("CUTOUT PARITY PREFLIGHT: %d checks, %d failures; GPU comparison not run" % [parity.checks.size(), parity.failures.size()])
		quit(0 if parity.failures.is_empty() else 1)
		return
	if _arg("only", "").is_empty() or _arg("points", "").is_empty() or _arg("modes", "pt") != "pt":
		printerr("Parity needs an explicit --only map, --points and --modes=pt")
		quit(1)
		return
	await super._run()

func _collect_runtime_errors() -> void:
	var errors := runtime_log.snapshot()
	for i in range(runtime_errors_seen, errors.size()):
		var error: Dictionary = errors[i]
		_check(false, "Fixture runtime error: %s (%s:%d)" % [error.code, error.file, error.line])
	runtime_errors_seen = errors.size()
	parity.runtime_errors = errors

func _save() -> void:
	_collect_runtime_errors()
	super._save()
	_save_parity()

func _map(sample: Dictionary) -> bool:
	if not await super._map(sample): return false
	var adventure: ELAdventureView = view.campaign_view
	var tracer: ELPathTracing = view.path_tracing
	tracer.set_enabled(false)
	var prior := tracer._effect
	var probe := ProbeEffect.new()
	tracer._effect = probe
	tracer.register(adventure.camera, adventure.world, adventure.world.sun, adventure.world.environment)
	prior.release()
	tracer.set_enabled(true)
	for i in 600:
		await _frames(1)
		if tracer.traced(): break
		if probe.state() == ELPathTracing.Effect.FAILED: break
	if not tracer.traced():
		_check(false, "Parity Effect becomes ready")
		return false
	await _frames(8)
	var setup := {}
	RenderingServer.call_on_render_thread(func() -> void:
		setup.original = _program_handles(probe)
		setup.baseline = _make_program(probe, baseline_programs)
		setup.proof = probe.prepare_proof()
		setup.done = true)
	while not setup.get("done", false): await process_frame
	_check(setup.proof and not setup.baseline.is_empty(), "Baseline ray pipeline and input-proof compute pipeline compile")
	if not setup.proof or setup.baseline.is_empty():
		RenderingServer.call_on_render_thread(func() -> void:
			_free_program(probe, setup.baseline)
			probe.free_proof())
		_save_parity()
		await _frames(2)
		return false
	var shader_time_frozen := RenderingServer.has_method("set_shader_time_scale")
	var selected: Array = sample.points.filter(func(p: Dictionary) -> bool: return p.id in points)
	for point: Dictionary in selected:
		_focus(adventure, point)
		_refresh(adventure, 0.0)
		for phase: String in phases:
			cycle.phase = PHASES[phase]
			cycle.apply(true, 0, 0.0, view._day_night_context())
			_refresh(adventure, 0.0)
			await _frames(16)
			tracer.set_process(false)
			var time_scale := Engine.time_scale
			Engine.time_scale = 0.0
			if shader_time_frozen: RenderingServer.call("set_shader_time_scale", 0.0)
			await _frames(4)
			var pair := {}
			var id: String = sample.key.replace(":", "-").replace("/", "-") + "-" + point.id + "-" + phase
			for variant: String in ["baseline", "current"]:
				var handles: Dictionary = setup.baseline if variant == "baseline" else setup.original
				RenderingServer.call_on_render_thread(func() -> void: _use_program(probe, handles))
				await _frames(4)
				await RenderingServer.frame_post_draw
				var snapshot := {}
				RenderingServer.call_on_render_thread(func() -> void:
					snapshot.assign(_gpu_snapshot(probe))
					snapshot.done = true)
				while not snapshot.get("done", false): await process_frame
				var png := folder.path_join(id + "-parity-" + variant + ".png")
				var picture := root.get_texture().get_image()
				_check(picture != null and picture.save_png(png) == OK, id + ": saves " + variant + " native image")
				snapshot.image = {"path": png, "sha256": FileAccess.get_sha256(png)}
				pair[variant] = snapshot
			var a: Dictionary = pair.baseline
			var b: Dictionary = pair.current
			_check(a.readback.complete and b.readback.complete, id + ": complete nonempty input and output readback at expected sizes")
			_check(a.readback.complete and b.readback.complete and a.inputs == b.inputs, id + ": exact geometry, frame, lights and raster depth/normal inputs")
			_check(a.geometry == b.geometry and int(b.geometry.get("skipped", -1)) == 0, id + ": equal complete geometry participation")
			var outputs := {}
			for channel: String in ["lighting", "guide", "sun"]:
				var exact: bool = a.readback.complete and b.readback.complete and a.raw[channel] == b.raw[channel]
				outputs[channel] = {"exact": exact, "bytes": b.raw[channel].size(), "baseline_sha256": _digest(a.raw[channel]), "current_sha256": _digest(b.raw[channel])}
				_check(exact, id + ": byte-identical raw " + channel)
			parity.cases.append({"id": id, "map_key": sample.key, "point_id": point.id, "phase": phase,
				"seed": probe.proof_seed, "history_reset_every_frame": true, "shader_time_frozen": shader_time_frozen,
				"camera": _point_state(adventure, point), "baseline_inputs": a.inputs, "current_inputs": b.inputs,
				"geometry": b.geometry, "outputs": outputs, "readback": {"baseline": a.readback, "current": b.readback}, "images": [a.image, b.image]})
			if shader_time_frozen: RenderingServer.call("set_shader_time_scale", 1.0)
			Engine.time_scale = time_scale
			tracer.set_process(true)
			_save_parity()
	RenderingServer.call_on_render_thread(func() -> void:
		_use_program(probe, setup.original)
		_free_program(probe, setup.baseline)
		probe.free_proof())
	await _frames(2)
	_collect_runtime_errors()
	_check(runtime_errors_seen == 0, "No renderer or script errors during parity fixture")
	_save_parity()
	return parity.failures.is_empty()

func _program_handles(effect: ELPathTracing.Effect) -> Dictionary:
	return {"shader": effect._trace_shader, "pipeline": effect._trace_pipeline, "sbt": effect._sbt, "hit_range": effect._hit_range}

func _use_program(effect: ELPathTracing.Effect, handles: Dictionary) -> void:
	effect._trace_shader = handles.shader
	effect._trace_pipeline = handles.pipeline
	effect._sbt = handles.sbt
	effect._hit_range = handles.hit_range
	effect._static_dirty = true
	effect.history_reset = true

func _make_program(effect: ELPathTracing.Effect, programs: Dictionary) -> Dictionary:
	var source := RDShaderSource.new()
	for pair: Array in [[RenderingDevice.SHADER_STAGE_RAYGEN, "RAYGEN"], [RenderingDevice.SHADER_STAGE_CLOSEST_HIT, "CLOSEST_HIT"], [RenderingDevice.SHADER_STAGE_MISS, "MISS"]]:
		source.set_stage_source(pair[0], programs[pair[1]])
	var compiled := effect._rd.shader_compile_spirv_from_source(source)
	for stage: int in [RenderingDevice.SHADER_STAGE_RAYGEN, RenderingDevice.SHADER_STAGE_CLOSEST_HIT, RenderingDevice.SHADER_STAGE_MISS]:
		if not compiled.get_stage_compile_error(stage).is_empty():
			printerr(compiled.get_stage_compile_error(stage))
			return {}
	var shader := effect._rd.shader_create_from_spirv(compiled, "Frozen baseline ray parity")
	if not shader.is_valid(): return {}
	var program := RDPipelineShader.new()
	program.shader = shader
	var group := RDHitGroup.new()
	group.closest_hit_shader = program
	var pipeline := effect._rd.raytracing_pipeline_create([program], [program], [group], 1)
	if not pipeline.is_valid():
		effect._rd.free_rid(shader)
		return {}
	var sbt := effect._rd.hit_sbt_create(pipeline, 1)
	if not sbt.is_valid():
		effect._rd.free_rid(pipeline)
		effect._rd.free_rid(shader)
		return {}
	var hit_range := effect._rd.hit_sbt_range_alloc(sbt, 1)
	effect._rd.hit_sbt_range_update(sbt, hit_range, 0, [0])
	return {"shader": shader, "pipeline": pipeline, "sbt": sbt, "hit_range": hit_range}

func _free_program(effect: ELPathTracing.Effect, program: Dictionary) -> void:
	for key: String in ["sbt", "pipeline", "shader"]:
		var rid: RID = program.get(key, RID())
		if rid.is_valid(): effect._rd.free_rid(rid)

func _gpu_snapshot(effect: ProbeEffect) -> Dictionary:
	var rd := effect._rd
	var input_proof := rd.buffer_get_data(effect.proof_buffer)
	var output_proof := rd.buffer_get_data(effect.output_buffer)
	var span := effect._size.x * effect._size.y * 8
	var complete := input_proof.size() == effect._size.x * effect._size.y * 20 and output_proof.size() == span * 3 and span > 0 and effect.proof_frames > 0
	var inputs := {"raster_depth_normals": _digest(input_proof),
		"frame": _digest(rd.buffer_get_data(effect._frame_buffer)),
		"instances": _digest(var_to_bytes(effect._instances)), "statics": _digest(var_to_bytes(effect._statics)),
		"instance_groups": _digest(var_to_bytes(effect._frame.get("groups", [])))}
	for row: Array in [["positions", effect._source, effect._vertex_ranges.high * 12],
		["indices", effect._indices, effect._corner_ranges.high * 4],
		["corners", effect._corners, effect._corner_ranges.high * 12],
		["uv", effect._corner_uv, effect._corner_ranges.high * 8],
		["slots", effect._slot_buffer, ELPathTracing.Effect.SLOT_CAPACITY * ELPathTracing.Effect.SLOT_BYTES],
		["normals", effect._corner_normals, ELPathTracing.Effect.NORMAL_HEADER_BYTES + effect._normal_ranges.high * 12],
		["lights", effect._light_buffer, (effect._frame.lights.size() + effect._frame.secondary_lights.size()) * 4]]:
		inputs[row[0]] = _digest(rd.buffer_get_data(row[1], 0, row[2])) if row[2] > 0 else "empty"
	return {"inputs": inputs, "geometry": effect.limits(), "proof_frames": effect.proof_frames,
		"readback": {"complete": complete, "input_proof_bytes": input_proof.size(), "output_proof_bytes": output_proof.size(), "expected_channel_bytes": span},
		"raw": {"lighting": output_proof.slice(0, span), "guide": output_proof.slice(span, span * 2), "sun": output_proof.slice(span * 2, span * 3)}}

func _digest(data: PackedByteArray) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	if not data.is_empty(): digest.update(data)
	return digest.finish().hex_encode()

func _save_parity() -> void:
	_collect_runtime_errors()
	parity.source_sha256 = _hashes()
	parity.tool_sha256 = FileAccess.get_sha256("res://../tools/path_tracing_cutout_parity_check.gd")
	parity.status = "pass" if parity.failures.is_empty() and not parity.cases.is_empty() else "failed_or_incomplete"
	var file := FileAccess.open(folder.path_join("shader-parity.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(parity, "\t"))
