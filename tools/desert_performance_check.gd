extends SceneTree
## Fixed camera routes through installed desert scenes. Original models, wind,
## particles and PT retain normal animation; game decisions stay frozen.
## Uses run_day_night_performance.py --script ../tools/desert_performance_check.gd
## --scene=arena|map --frames=240 --rounds=2 --path-tracing-profile
## --stage-probe records one detailed window, then unprofiled comparisons.
## The actual e2mission43 map is fully revealed, modelling explored terrain.

const CASES := [
	{"name": "pt_day_still", "pt": true, "moving": false, "mode": 1},
	{"name": "pt_day_move", "pt": true, "moving": true, "mode": 1},
	{"name": "pt_night_move", "pt": true, "moving": true, "mode": 3},
	{"name": "raster_day_still", "pt": false, "moving": false, "mode": 1},
	{"name": "raster_day_move", "pt": false, "moving": true, "mode": 1},
	{"name": "raster_night_move", "pt": false, "moving": true, "mode": 3},
]
var view: Node
var adventure: ELAdventureView
var camera: Camera3D
var cycle: ELDayNight
var pt: ELPathTracing
var scene_kind := "arena"
var edition := "el1"
var map_id := "e2mission43"
var arena_id := "Red.001"
var output := ""
var samples := 240
var rounds := 2
var centre := Vector3(83.0, 0.0, -61.0)
var base_camera := Transform3D.IDENTITY
var records: Array = []
var metadata := {}
var only := PackedStringArray()
var measured_viewports: Array[Viewport] = []
var profiling := false
var stage_probe := false

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="): scene_kind = arg.get_slice("=", 1)
		elif arg.begins_with("--edition="): edition = arg.get_slice("=", 1)
		elif arg.begins_with("--frames="): samples = maxi(60, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--rounds="): rounds = maxi(1, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--report="): output = arg.trim_prefix("--report=")
		elif arg.begins_with("--only="): only = arg.trim_prefix("--only=").split(",", false)
		elif arg == "--path-tracing-profile": profiling = true
		elif arg == "--stage-probe": stage_probe = true
	if DisplayServer.get_name() == "headless" or not ELPathTracing.available():
		printerr("Desert profiling needs Forward+ Vulkan and hardware path tracing.")
		quit(1)
		return
	seed(43123)
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.path_tracing = true
	view.settings.values.sharpening = 1
	view.settings.values.gamma = 0.0
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view.settings.values.weather = true
	view.settings.values.day_night_cycle = false
	cycle = view.get_node("DayNight")
	cycle.set_process(false)
	pt = view.path_tracing
	pt._profile_snapshot = profiling
	pt.set_enabled(true)
	if scene_kind == "map":
		edition = "el2"
		if not view.profiles.has(edition):
			await _finish(1)
			return
		await view._begin_campaign(edition, ELCampaign.find_scenario(view.profiles[edition], map_id), 1)
		adventure = view.campaign_view
		if adventure == null:
			printerr("Map did not open: " + map_id)
			await _finish(1)
			return
		adventure.set_process(false)
		ELFog.reveal_for_console(adventure.state, adventure.state.current_player, true)
		# Keep the original fog session: its normal revision update also restores
		# objects hidden by fog. Re-enabling fog would drop that session early.
		adventure.world.snap_fog = true
		adventure.world.sync_fog()
		for item: Dictionary in adventure.state.objects.values():
			adventure.world.fog_object(item, Vector2i(-1, -1), true)
		adventure.target = centre
		adventure.zoom = 24.0
		adventure.yaw = 0.0
		adventure.pitch = 0.8
		adventure._clamp_target()
		centre = adventure.target
		adventure._update_camera()
		camera = adventure.camera
	else:
		view._start(edition, {"arena": arena_id})
		view.menu.hide()
		view._hide_front_menu()
		camera = view.camera
	view.set_process(false)
	base_camera = camera.global_transform
	for i in 900:
		if pt._committed and pt._camera == camera: break
		await process_frame
	if not pt._committed or pt._camera != camera:
		printerr("PT did not commit: " + pt.failure_report)
		await _finish(1)
		return
	_measure_viewports(root)
	var sources := {}
	for object: Object in [self, pt, cycle, view, adventure, adventure.world if adventure != null else view.arena]:
		if object == null: continue
		var script := object.get_script() as GDScript
		if script != null: sources[script.resource_path] = script.source_code.sha256_text()
	for path: String in ["res://src/render/path_trace_shaders.gd", "res://src/render/tree_wind.gd",
		"res://src/render/adventure_baked_light.gd", "res://src/render/adventure_object_lights.gd",
		"res://src/render/adventure_effects.gd", "res://src/render/adventure_light_sources.gd"]:
		var script := load(path) as GDScript
		sources[path] = script.source_code.sha256_text()
	sources["res://src/render/adventure_terrain.gdshader"] = (load("res://src/render/adventure_terrain.gdshader") as Shader).code.sha256_text()
	var camera_data := {"transform": _transform_rows(base_camera), "projection": camera.projection, "fov": camera.fov,
		"size": camera.size, "near": camera.near, "far": camera.far, "active": camera == root.get_camera_3d(),
		"own_environment": camera.environment == (adventure.world.environment if adventure != null else view.arena.environment_settings),
		"centre": [centre.x, centre.y, centre.z], "map_zoom": 24.0, "map_yaw": 0.0, "map_pitch": 0.8}
	var terrain_counts := {}
	var objects := []
	var effective_settings := {}
	for key: String in ["light_bounces", "sky_light", "upscaler", "upscale_quality", "frame_generation", "ray_reconstruction", "antialiasing", "enhanced_water", "terrain_detail", "sharpening", "sharper_icons", "sharper_interface", "sharper_textures", "weather", "animated_objects", "soft_shadows"]:
		effective_settings[key] = view.settings.values.get(key)
	if adventure != null:
		for value: int in adventure.state.map.terrain:
			var kind := value & ~ELTileSet.GREY
			terrain_counts[str(kind)] = int(terrain_counts.get(str(kind), 0)) + 1
		var ids: Array = adventure.state.objects.keys()
		ids.sort()
		for id: Variant in ids:
			var item: Dictionary = adventure.state.objects[id]
			objects.append([id, item.get("name", ""), item.get("x", 0), item.get("y", 0), item.get("visible", true), item.get("alive", true)])
	metadata = {"pid": OS.get_process_id(), "unix": Time.get_unix_time_from_system(), "scene_kind": scene_kind,
		"edition": edition, "scene": adventure.state.map.id if adventure != null else view.arena.scene_id, "resolution": [root.size.x, root.size.y],
		"samples": samples, "rounds": rounds, "loaded_sources": sources, "view_configuration": camera_data,
		"fully_revealed_map": adventure != null, "terrain_counts": terrain_counts, "objects_sha256": JSON.stringify(objects).sha256_text(),
		"gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(), "settings": effective_settings,
		"profiling": profiling, "stage_probe": stage_probe, "viewport_scale": root.scaling_3d_scale,
		"receiver_update_unit": "One material source-payload update: count plus optional16-vector array; excludes scalar clock updates. Counted only at measurement endpoints.",
		"note": "Same absolute camera poses in each frame-index route. Decisions frozen immediately after load. Original scenery animations retain real time, so animation phases may differ across windows. Root viewport GPU timing excludes other viewports. Last-draw viewport sums are diagnostics only: inactive subviewports can retain stale timings."}
	print("PERF_START " + JSON.stringify(metadata))
	var warmed := Time.get_ticks_usec()
	while Time.get_ticks_usec() - warmed < 5000000:
		for i in samples: await _frame(CASES[1], i)
	if stage_probe:
		pt._profile_snapshot = true
		await _measure(CASES[1], -1)
		pt._profile_snapshot = profiling
	for round_index in rounds:
		var cases := CASES.duplicate()
		if round_index % 2 == 1: cases.reverse()
		for sample: Dictionary in cases:
			if only.is_empty() or sample.name in only: await _measure(sample, round_index)
	await _finish(0)

func _transform_rows(transform: Transform3D) -> Array:
	var rows := []
	for vector: Vector3 in [transform.basis.x, transform.basis.y, transform.basis.z, transform.origin]:
		rows.append([vector.x, vector.y, vector.z])
	return rows

func _measure_viewports(node: Node) -> void:
	if node is Viewport:
		RenderingServer.viewport_set_measure_render_time(node.get_viewport_rid(), true)
		measured_viewports.append(node)
	for child: Node in node.get_children(): _measure_viewports(child)

func _frame(sample: Dictionary, frame: int) -> Dictionary:
	await process_frame
	var start := Time.get_ticks_usec()
	var angle := float(frame % samples) / samples * TAU
	if adventure != null:
		adventure.target = centre + (Vector3(sin(angle), 0.0, sin(2.0 * angle) * 0.65) * 18.0 if sample.moving else Vector3.ZERO)
		adventure._clamp_target()
		adventure._update_camera()
	else:
		camera.global_transform = base_camera
		if sample.moving:
			camera.global_position += Vector3(sin(angle) * 3.0, 0.0, sin(angle * 2.0) * 1.5)
	var camera_us := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	cycle.apply(true, int(sample.mode), 1.0 / 60.0, ELDayNight.Context.OUTDOOR_PLAYING)
	var cycle_us := Time.get_ticks_usec() - start
	await RenderingServer.frame_post_draw
	return {"camera_us": camera_us, "cycle_us": cycle_us}

func _measure(sample: Dictionary, round_index: int) -> void:
	view.settings.values.path_tracing = sample.pt
	pt.set_enabled(sample.pt)
	# Complete routes with a wall-time floor: fast scenes must still exercise
	# several normal 0.5-second membership scans and 30 Hz wind updates.
	var warmed := Time.get_ticks_usec()
	while Time.get_ticks_usec() - warmed < 2000000:
		for i in samples: await _frame(sample, i)
	if pt.enabled != sample.pt or pt._committed != sample.pt or (sample.pt and pt._camera != camera) or camera != root.get_camera_3d():
		printerr("Unexpected camera/PT state during " + sample.name)
		await _finish(1)
		return
	var before := _counts()
	var started := Time.get_unix_time_from_system()
	var values := {}
	var counts := {}
	var previous := Time.get_ticks_usec()
	var measured := previous
	var frame_count := 0
	var scan_frames := 0
	while frame_count < samples or Time.get_ticks_usec() - measured < 3000000 or frame_count % samples != 0:
		var costs := await _frame(sample, frame_count)
		frame_count += 1
		var now := Time.get_ticks_usec()
		_add(values, "frame_ms", (now - previous) / 1000.0)
		previous = now
		_add(values, "camera_us", costs.camera_us)
		_add(values, "cycle_us", costs.cycle_us)
		_add(values, "root_render_cpu_ms", RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		_add(values, "root_gpu_ms", RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		var render_cpu_ms := 0.0
		var gpu_ms := 0.0
		for viewport: Viewport in measured_viewports:
			render_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(viewport.get_viewport_rid())
			gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid())
		_add(values, "diagnostic_last_draw_viewport_render_cpu_sum_ms", render_cpu_ms)
		_add(values, "diagnostic_last_draw_viewport_gpu_sum_ms", gpu_ms)
		if sample.pt:
			_add(values, "snapshot_us", pt._snapshot_us)
			if pt._profile_snapshot:
				for key: String in pt.snapshot_profile_us: _add(values, "pt_" + key + "_us", pt.snapshot_profile_us[key])
				for key: String in pt.snapshot_profile_counts: _add(counts, key, pt.snapshot_profile_counts[key])
				if float(pt.snapshot_profile_us.get("collect_statics", 0)) > 100.0: scan_frames += 1
	var result := {"name": sample.name, "round": round_index, "profiled": pt._profile_snapshot, "frames_measured": frame_count, "start_unix": started, "end_unix": Time.get_unix_time_from_system(),
		"timings": _stats(values), "pt_counts": _stats(counts), "scan_frames_over_100us": scan_frames, "before": before, "after": _counts()}
	records.append(result)
	print("PERF_WINDOW " + JSON.stringify(result))
	_save()
	if round_index == 0 and not output.is_empty():
		await _frame(sample, 0)
		root.get_texture().get_image().save_png(output.get_basename() + "-" + sample.name + ".png")

func _add(series: Dictionary, key: String, value: float) -> void:
	if not series.has(key): series[key] = []
	series[key].append(value)

func _stats(series: Dictionary) -> Dictionary:
	var result := {}
	for key: String in series:
		var values: Array = series[key]
		values.sort()
		var sum := 0.0
		for value: float in values: sum += value
		result[key] = {"mean": sum / values.size(), "p50": values[values.size() / 2], "p95": values[mini(values.size() - 1, int(values.size() * 0.95))], "max": values.back()}
	return result

func _counts() -> Dictionary:
	var result := {"static_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)), "video_bytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "slots": pt._slots.size(), "meshes": pt._mesh_data.size(),
		"wind_batches": pt._wind_nodes.size(), "models": pt._models.size(), "layers": pt._layers.size(), "limits": pt.limits_report.duplicate(true),
		"msaa_3d": root.msaa_3d, "screen_space_aa": root.screen_space_aa, "ray_reconstruction": pt.ray_reconstruction_report,
		"pt_enabled": pt.enabled, "pt_committed": pt._committed, "active_camera_matches": pt._camera == camera and root.get_camera_3d() == camera,
		"fog_present_objects": adventure.world._fog_presence.values().count(true) if adventure != null else 0}
	if adventure != null:
		var receiver := adventure.world.baked_light
		result.baked_materials = receiver._shown.size()
		result.receiver_material_updates = receiver.light_updates
		result.receiver_cached_lights = receiver._lights.size() / 2
		result.receiver_traced = receiver._traced
		result.receiver_uniform_lights = 0 if receiver._traced else receiver._lights.size() / 2
		result.object_lamps = adventure.world.object_lights.lamps.size()
		result.object_source_materials = adventure.world.object_lights._materials.size()
	return result

func _save() -> void:
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"metadata": metadata, "records": records}, "\t"))

func _finish(code: int) -> void:
	if is_instance_valid(view):
		if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
		view.queue_free()
		await process_frame
		await process_frame
	quit(code)
