extends SceneTree
## Optional rendered sanity check for the new outdoor arena fires and sky.
## Use run_day_night_performance.py for isolated APPDATA and actual-PID memory.
## Fixed camera/poses isolate the incremental fire visuals + lamps; shader
## TIME and the fire helper's ordinary 20 Hz bob/flicker still advance.
## Default: about 60 seconds plus asset/shader loading, not a long leak soak.

const ARENAS := ["Red.001", "Blue.002"]
const PHASES := [0.5, 0.68, 0.72, 0.75, 0.0, 0.25, 0.28, 0.32, 0.5]
const SEED := 43123
var view: Node
var arena: ELArena
var camera: Camera3D
var cycle: ELDayNight
var pt: ELPathTracing
var output := ""
var samples := 120
var seconds := 2.0
var warmup := 0.5
var rounds := 2
var rebuild_rounds := 2
var phase_rounds := 3
var sky_style := -1
var base_camera := Transform3D.IDENTITY
var metadata := {}
var scenes: Array = []
var records: Array = []
var failures: Array[String] = []
var checks := 0
var retired: Array[WeakRef] = []

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): output = arg.trim_prefix("--report=")
		elif arg.begins_with("--frames="): samples = maxi(30, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--seconds="): seconds = maxf(0.25, float(arg.get_slice("=", 1)))
		elif arg.begins_with("--warmup="): warmup = maxf(0.1, float(arg.get_slice("=", 1)))
		elif arg.begins_with("--rounds="): rounds = maxi(1, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--phase-rounds="): phase_rounds = maxi(1, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--rebuild-rounds="): rebuild_rounds = maxi(1, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--sky-style="): sky_style = clampi(int(arg.get_slice("=", 1)), 0, 2)
	if DisplayServer.get_name() == "headless" or not ELPathTracing.available():
		printerr("Arena phase performance needs Forward+ Vulkan and hardware path tracing.")
		quit(1)
		return
	seed(SEED)
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.set_process(false)
	for key: String in ["auto_camera", "show_tutorial", "day_night_cycle", "enhanced_water", "terrain_detail", "frame_generation", "ray_reconstruction", "soft_shadows"]:
		view.settings.values[key] = false
	view.settings.values.movies = 0
	view.settings.values.sharpening = 1
	view.settings.values.gamma = 0.0
	view.settings.values.shadows = true
	view.settings.values.animated_objects = true
	view.settings.values.light_bounces = 2
	view.settings.values.sky_light = 1.0
	view.settings.values.upscaler = 0
	cycle = view.get_node("DayNight")
	cycle.set_process(false)
	pt = view.path_tracing
	pt._profile_snapshot = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	metadata = {"pid": OS.get_process_id(), "unix": Time.get_unix_time_from_system(), "edition": "el2",
		"arenas": ARENAS, "resolution": [root.size.x, root.size.y], "gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(),
		"samples_minimum": samples, "measurement_seconds_minimum": seconds, "warmup_seconds_minimum": warmup,
		"rounds": rounds, "phase_rounds": phase_rounds, "rebuild_rounds": rebuild_rounds, "requested_sky_style": sky_style,
		"seed": SEED, "profiled": false, "loaded_sources": _sources(),
		"scope": "Fixed-night paired fires-off/on in the actual duel view. Actor/effect poses, wind and moving sky layers are frozen identically after warmup. Fire helper animation and shader TIME remain live. Timings include the whole fire helper (visuals, lamps, shadows), not only the light kernel. PT/raster differ in their normal AA/bloom/shadow configuration; compare fires within each mode.",
		"limits": "Root viewport timing excludes subviewports. Engine memory monitors can lag; exact owned-object IDs and weak references establish helper reuse/release. Report arrays and finite scene/asset caches also consume memory. A short repeat check does not establish absence of long-session leaks."}
	print("PERF_START " + JSON.stringify(metadata))
	if not view.profiles.has("el2"):
		_check(false, "EL2 installed source profile is available")
		await _finish()
		return
	for scene_id: String in ARENAS:
		if not await _build(scene_id, true):
			await _finish()
			return
		for round_index in rounds:
			var modes := [true, false] if round_index % 2 == 0 else [false, true]
			var toggles := [false, true] if round_index % 2 == 0 else [true, false]
			for traced: bool in modes:
				for fires_on: bool in toggles:
					if not await _measure(traced, fires_on, round_index):
						await _finish()
						return
		await _phases()
	for rebuild_index in rebuild_rounds:
		for scene_id: String in ARENAS:
			if not await _build(scene_id, false):
				await _finish()
				return
			var released := retired.all(func(reference: WeakRef) -> bool: return reference.get_ref() == null)
			_check(released, "%s rebuild %d releases every replaced fire helper" % [scene_id, rebuild_index])
			records.append({"kind": "rebuild", "scene": scene_id, "round": rebuild_index, "unix": Time.get_unix_time_from_system(),
				"retired_helpers": retired.size(), "retired_helpers_released": released, "counts": _counts()})
			_save()
	await _finish()

func _sources() -> Dictionary:
	var result := {}
	for object: Object in [self, view, cycle, pt]:
		var script := object.get_script() as GDScript
		if script != null: result[script.resource_path] = script.source_code.sha256_text()
	for path: String in ["res://src/render/arena.gd", "res://src/render/arena_night_lights.gd", "res://src/render/combat_effects.gd", "res://src/render/path_trace_shaders.gd"]:
		var script := load(path) as GDScript
		result[path] = script.source_code.sha256_text()
	for shader: Shader in [ELArena.BACKDROP_SHADER, ELArenaNightLights.FIRE_SHADER]:
		result[shader.resource_path] = shader.code.sha256_text()
	return result

func _build(scene_id: String, warm_both: bool) -> bool:
	if is_instance_valid(arena) and is_instance_valid(arena.night_lights): retired.append(weakref(arena.night_lights))
	cycle.apply(false, 0, 0.0, ELDayNight.Context.HIDDEN)
	pt.set_enabled(false)
	view._start("el2", {"arena": scene_id}, null, SEED)
	view.menu.hide()
	view._hide_front_menu()
	view.set_process(false)
	arena = view.arena
	camera = view.camera
	if not _check(is_instance_valid(arena) and arena.scene_id == scene_id and arena.errors.is_empty(), scene_id + " builds the actual requested duel arena"): return false
	if sky_style >= 0: arena.set_sky_style(sky_style)
	# Let original emitters reach a populated pose before fixing the scenery.
	_apply_phase(0.0, true)
	await _settle(0.5)
	_freeze_pose(view.stage)
	base_camera = camera.global_transform
	_apply_phase(0.0, true)
	if not await _mode(true): return false
	await _settle(1.0)
	if warm_both:
		if not await _mode(false): return false
		await _settle(1.0)
	var fires: ELArenaNightLights = arena.night_lights
	if not _check(fires.outdoors and fires.native_flame and fires.lamps.size() == 2 and fires.flames.size() == 2 and fires.materials.size() == 2 and _helper_count(view.stage) == 1,
		 scene_id + " has exactly two original-sheet outdoor fires"): return false
	var configuration := {"scene": arena.scene_id, "camera": _camera_data(), "sky_style": arena.sky_style,
		"sky_mask": arena._sky_mask != null, "sky_mask_coverage": arena._sky_mask_coverage, "settings": {}}
	for key: String in ["shadows", "soft_shadows", "enhanced_water", "terrain_detail", "animated_objects", "light_bounces", "sky_light", "upscaler", "frame_generation", "ray_reconstruction", "antialiasing"]:
		configuration.settings[key] = view.settings.values.get(key)
	scenes.append(configuration)
	_save()
	return true

func _freeze_pose(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children(): _freeze_pose(child)

func _apply_phase(phase: float, fires_on: bool) -> void:
	cycle.phase = phase
	cycle.apply(true, 0, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	# These are the production sync paths; the ordinary arena process is
	# otherwise frozen, so it cannot re-enable the controlled off case.
	arena._process(0.0)
	view.effects.sync_scene_light()
	arena.night_lights.set_cycle(fires_on, phase)
	# Compare steady illumination. Real-time fade timing has its own rendered
	# probe; exercising its ordinary steps here avoids measuring partial fires.
	var fires: ELArenaNightLights = arena.night_lights
	for i in ceili(ELArenaNightLights.FADE_SECONDS / ELArenaNightLights.UPDATE_STEP) + 2:
		if is_equal_approx(fires.strength, fires.target_strength): break
		fires._process(ELArenaNightLights.UPDATE_STEP)

func _mode(traced: bool) -> bool:
	view.settings.values.path_tracing = traced
	pt.set_enabled(traced)
	var started := Time.get_ticks_msec()
	while (pt._committed != traced or pt.enabled != traced) and Time.get_ticks_msec() - started < 15000:
		await _frame()
		if not pt.failure_report.is_empty(): break
	_apply_phase(cycle.phase, arena.night_lights.strength > 0.0)
	return _check(pt.enabled == traced and pt._committed == traced and camera == root.get_camera_3d() and (not traced or pt._camera == camera),
		arena.scene_id + " selects " + ("PT" if traced else "raster") + " on the expected camera")

func _frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw

func _settle(duration: float) -> void:
	var until := Time.get_ticks_usec() + int(duration * 1000000.0)
	while Time.get_ticks_usec() < until: await _frame()

func _measure(traced: bool, fires_on: bool, round_index: int) -> bool:
	if not await _mode(traced): return false
	_apply_phase(0.0, fires_on)
	arena.night_lights._clock = 0.0
	arena.night_lights._pending = 0.0
	arena.night_lights._update_lamps()
	await _settle(warmup)
	var before := _counts()
	if not _check(before.fire_visible_lamps == (2 if fires_on else 0) and before.fire_strength == (1.0 if fires_on else 0.0),
		"paired window actually has " + ("two lit fires" if fires_on else "no fire light")): return false
	var values := {}
	var previous := Time.get_ticks_usec()
	var started := previous
	var started_unix := Time.get_unix_time_from_system()
	var measured := 0
	while measured < samples or Time.get_ticks_usec() - started < seconds * 1000000.0:
		await _frame()
		var now := Time.get_ticks_usec()
		_add(values, "frame_ms", (now - previous) / 1000.0)
		previous = now
		_add(values, "root_render_cpu_ms", RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		_add(values, "root_gpu_ms", RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		if traced: _add(values, "snapshot_us", pt._snapshot_us)
		measured += 1
	var timings := _stats(values)
	values.clear()
	var after := _counts()
	_check(camera.global_transform == base_camera, "the paired camera stays fixed")
	_check(before.fire_ids == after.fire_ids and before.fire_material_ids == after.fire_material_ids, "a measured window reuses its fire nodes and materials")
	var result := {"kind": "paired_window", "scene": arena.scene_id, "renderer": "pt" if traced else "raster", "fires": fires_on,
		"round": round_index, "phase": cycle.phase, "frames_measured": measured, "seconds_measured": (previous - started) / 1000000.0,
		"start_unix": started_unix, "end_unix": Time.get_unix_time_from_system(), "timings": timings, "before": before, "after": after}
	records.append(result)
	print("PERF_WINDOW " + JSON.stringify(result))
	_save()
	return true

func _phases() -> void:
	if not await _mode(true): return
	var identity := _owned_ids()
	for round_index in phase_rounds:
		var values := {}
		var before := _counts()
		var states := []
		for phase: float in PHASES:
			var started := Time.get_ticks_usec()
			_apply_phase(phase, true)
			_add(values, "phase_apply_us", Time.get_ticks_usec() - started)
			await _frame()
			await _frame()
			var expected := ELArenaNightLights.strength_at(phase)
			_check(is_equal_approx(arena.night_lights.strength, expected), "phase %.2f applies the production fire envelope" % phase)
			states.append({"phase": phase, "fire_strength": arena.night_lights.strength, "sky_palette_revision": arena._sky_palette_revision})
		_apply_phase(0.0, true)
		# Allow delayed monitors and queued rendering frees to catch up.
		await _settle(1.05)
		_check(identity == _owned_ids(), "phase iteration reuses the same lamps, flames, materials and sky mask")
		records.append({"kind": "phase_iteration", "scene": arena.scene_id, "round": round_index, "unix": Time.get_unix_time_from_system(),
			"states": states, "timings": _stats(values), "before": before, "after": _counts()})
		_save()

func _owned_ids() -> Array:
	var ids := []
	for collection: Array in [arena.night_lights.lamps, arena.night_lights.flames, arena.night_lights.materials, arena._backdrop_materials]:
		for object: Object in collection: ids.append(object.get_instance_id())
	ids.append(arena._sky_mask.get_instance_id() if arena._sky_mask != null else 0)
	return ids

func _counts() -> Dictionary:
	var fires: ELArenaNightLights = arena.night_lights
	return {"static_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)), "video_bytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"fire_helpers_in_stage": _helper_count(view.stage), "fire_lamps": fires.lamps.size(), "fire_flames": fires.flames.size(), "fire_materials": fires.materials.size(),
		"fire_visible_lamps": fires.lamps.filter(func(lamp: OmniLight3D) -> bool: return lamp.is_visible_in_tree() and lamp.light_energy > 0.0).size(),
		"fire_shadow_lamps": fires.lamps.filter(func(lamp: OmniLight3D) -> bool: return lamp.is_visible_in_tree() and lamp.shadow_enabled).size(),
		"fire_strength": fires.strength, "fire_processing": fires.is_processing(),
		"fire_ids": fires.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id()) + fires.flames.map(func(flame: MeshInstance3D) -> int: return flame.get_instance_id()),
		"fire_material_ids": fires.materials.map(func(material: ShaderMaterial) -> int: return material.get_instance_id()),
		"sky_materials": arena._backdrop_materials.size(), "sky_shader_cache": ELArena._sky_shaders.size(), "sky_mask_id": arena._sky_mask.get_instance_id() if arena._sky_mask != null else 0,
		"pt_enabled": pt.enabled, "pt_committed": pt._committed, "pt_contexts": pt._contexts.size(),
		"pt_live_contexts": pt._contexts.filter(func(context: Dictionary) -> bool: return is_instance_valid(context.camera)).size(),
		"pt_lamp_restoration_entries": pt._raster_lamps.size(), "pt_live_lamp_restoration_entries": pt._raster_lamps.filter(func(lamp: Variant) -> bool: return is_instance_valid(lamp)).size(),
		"pt_slots": pt._slots.size(), "pt_meshes": pt._mesh_data.size(), "pt_layers": pt._layers.size(), "pt_limits": pt.limits_report.duplicate(true),
		"msaa_3d": root.msaa_3d, "screen_space_aa": root.screen_space_aa, "active_camera_matches": root.get_camera_3d() == camera}

func _helper_count(node: Node) -> int:
	var count := int(node is ELArenaNightLights)
	for child: Node in node.get_children(): count += _helper_count(child)
	return count

func _camera_data() -> Dictionary:
	var rows := []
	for vector: Vector3 in [camera.global_basis.x, camera.global_basis.y, camera.global_basis.z, camera.global_position]: rows.append([vector.x, vector.y, vector.z])
	return {"transform": rows, "projection": camera.projection, "fov": camera.fov, "near": camera.near, "far": camera.far,
		"active": root.get_camera_3d() == camera, "own_environment": camera.environment == arena.environment_settings}

func _add(series: Dictionary, key: String, value: float) -> void:
	if not series.has(key): series[key] = []
	series[key].append(value)

func _stats(series: Dictionary) -> Dictionary:
	var result := {}
	for key: String in series:
		var values: Array = series[key]
		values.sort()
		var total := 0.0
		for value: float in values: total += value
		result[key] = {"mean": total / values.size(), "p50": values[values.size() / 2], "p95": values[mini(values.size() - 1, int(values.size() * 0.95))], "max": values.back()}
	return result

func _check(ok: bool, message: String) -> bool:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures.append(message)
	return ok

func _save() -> void:
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"metadata": metadata, "scenes": scenes, "records": records, "checks": checks, "failures": failures}, "\t"))

func _finish() -> void:
	_save()
	print("ARENA PHASE PERFORMANCE: %d checks, %d failures" % [checks, failures.size()])
	if is_instance_valid(view):
		if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
		view.queue_free()
		await process_frame
		await process_frame
	quit(0 if failures.is_empty() else 1)
