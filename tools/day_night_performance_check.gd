extends SceneTree
## Controlled real-map timing and resource snapshots; no preferences saved.
## Use isolated APPDATA with the installed profiles.json. --render needs GPU.
## --frames=240 --rounds=2 --soak=600 --raster --unculled-weather --snow
## --wall-soak=180 traverses a full cycle with the supported 3-minute option.
## --report=<absolute JSON path>. Without --render: cycle CPU microbenchmark.

const CASES := [
	{"name": "off_still_weather", "mode": -1, "moving": false, "weather": true},
	{"name": "night_still_weather", "mode": 3, "moving": false, "weather": true},
	{"name": "live_still_weather", "mode": 0, "moving": false, "weather": true},
	{"name": "off_move_weather", "mode": -1, "moving": true, "weather": true},
	{"name": "night_move_weather", "mode": 3, "moving": true, "weather": true},
	{"name": "live_move_weather", "mode": 0, "moving": true, "weather": true},
	{"name": "live_move_no_weather", "mode": 0, "moving": true, "weather": false},
]
var view: Node
var adventure: ELAdventureView
var cycle: ELDayNight
var samples := 240
var rounds := 2
var soak := 600
var traced := true
var unculled_weather := false
var snow_workload := false
var output := ""
var records: Array = []
var soak_records: Array = []
var wall_soak := 0.0
var only := PackedStringArray()
var loaded_sources := {}
var view_configuration := {}
var startup := {}
var scenario := {}
var _wall_clock := false
var _last_frame_usec := 0
var centre := Vector3.ZERO
var _callback_count := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var render := false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--render": render = true
		elif arg == "--raster": traced = false
		elif arg == "--unculled-weather": unculled_weather = true
		elif arg == "--snow": snow_workload = true
		elif arg.begins_with("--frames="): samples = maxi(30, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--rounds="): rounds = maxi(1, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--soak="): soak = maxi(0, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--wall-soak="): wall_soak = maxf(0.0, float(arg.get_slice("=", 1)))
		elif arg.begins_with("--only="): only = arg.trim_prefix("--only=").split(",", false)
		elif arg.begins_with("--report="): output = arg.trim_prefix("--report=")
	if not render:
		_microbenchmark()
		quit()
		return
	if DisplayServer.get_name() == "headless" or (traced and not ELPathTracing.available()):
		printerr("Rendered performance measurement needs a real renderer, and hardware PT when selected.")
		quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.path_tracing = traced
	view.path_tracing.set_enabled(traced)
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view.settings.values.day_night_cycle = false
	view.settings.values.weather = true
	view.settings.values.gamma = 0.0
	view.settings.values.sharpening = 1
	cycle = view.get_node("DayNight")
	cycle.set_process(false)
	var campaign := ELCampaign.new()
	if not view.profiles.has("el2") or not campaign.load_campaign(view.profiles.el2, "Blue") or campaign.scenarios.is_empty():
		printerr("Installed EL2 Blue campaign is required.")
		await _finish(1)
		return
	scenario = campaign.scenarios[0].duplicate(true)
	# The real chapter picker supplies this. It selects native Blue campaign
	# progress/hero setup; the scenario file alone is an incomplete startup.
	scenario.campaign = campaign.id
	await view._begin_campaign("el2", scenario, 1)
	adventure = view.campaign_view
	if adventure == null:
		printerr("Map did not open.")
		await _finish(1)
		return
	startup = await _settle_startup()
	if startup.status != "ready":
		printerr("Snow benchmark startup did not reach gameplay: " + JSON.stringify(startup))
		_save()
		await _finish(1)
		return
	# Hold game decisions and hero movement; scenery, snow, fog, wind and PT
	# retain their normal clocks. The same camera route repeats in every case.
	view.set_process(false)
	adventure.set_process(false)
	# Explicit coordinates make separate processes use the same camera route,
	# independent of how fast the opening dialogue/camera animation advanced.
	centre = Vector3(211.0, 0.0, -43.0)
	adventure.target = centre
	adventure.zoom = 24.0
	adventure.yaw = 0.0
	adventure.pitch = 0.8
	adventure._clamp_target()
	centre = adventure.target
	adventure._update_camera()
	var hero := adventure.state.object(adventure.state.main_hero)
	view_configuration = {"centre": [centre.x, centre.y, centre.z], "zoom": adventure.zoom,
		"yaw": adventure.yaw, "pitch": adventure.pitch, "active_camera": root.get_camera_3d() == adventure.camera,
		"own_environment": adventure.camera.environment == adventure.world.environment, "main_hero": adventure.state.main_hero,
		"hero_cell": [hero.get("x", -1), hero.get("y", -1)], "dialogue_count": adventure.director.dialogue.size()}
	view_configuration.hero_name = hero.get("name", "")
	view_configuration.hero_figure = hero.get("figure", "")
	view_configuration.script_name = adventure.state.script_name
	if snow_workload:
		# Original authored PFX on a controlled 6x4 grid, not a claim about
		# this campaign's natural weather. Twelve seconds reaches steady state.
		for i in 24:
			var at := centre + Vector3((i % 6) - 2.5, 0.0, (i / 6) - 1.5) * 32.0
			adventure.effects.start("snow_perf:%d" % i, {"file": "TerrainPFX/SnowN.pfx", "x": at.x, "y": -at.z, "z": 0.0}, 12.0)
	if traced:
		for i in 900:
			if view.path_tracing._committed and view.path_tracing._camera == adventure.camera: break
			await process_frame
		if not view.path_tracing._committed:
			printerr("PT did not commit: " + view.path_tracing.failure_report)
			await _finish(1)
			return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in samples: await _frame(CASES[5], i)
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.get_basename() + "-view.png")
	for node: Object in [self, cycle, view.path_tracing, adventure, adventure.world, adventure.effects, adventure.world.baked_light, adventure.world.object_lights]:
		var script := node.get_script() as GDScript
		if script != null: loaded_sources[script.resource_path] = script.source_code.sha256_text()
	for path: String in ["res://src/render/adventure_light_sources.gd", "res://src/render/path_trace_shaders.gd"]:
		var script := load(path) as GDScript
		loaded_sources[path] = script.source_code.sha256_text()
	loaded_sources["res://src/render/adventure_terrain.gdshader"] = (load("res://src/render/adventure_terrain.gdshader") as Shader).code.sha256_text()
	print("PERF_START " + JSON.stringify({"pid": OS.get_process_id(), "unix": Time.get_unix_time_from_system(), "map": adventure.state.map.id, "pt": traced, "unculled_weather": unculled_weather, "snow_workload": snow_workload, "samples": samples, "rounds": rounds, "loaded_sources": loaded_sources, "view_configuration": view_configuration, "startup": startup, "scenario": scenario}))
	for round_index in rounds:
		for sample: Dictionary in CASES:
			if only.is_empty() or sample.name in only: await _measure(sample, round_index)
		if round_index + 1 < rounds:
			adventure.effects.set_enabled(true)
			for i in soak: await _frame(CASES[5], i)
	if wall_soak > 0.0: await _wall_soak()
	_save()
	await _finish(0)

## Same startup contract as world_map_lighting_capture: acknowledge authored
## non-question intro lines only, then require initialized, movable gameplay
## and a steady camera. Fixed frame delays can freeze a faster build mid-intro.
func _settle_startup() -> Dictionary:
	var started := Time.get_ticks_msec()
	var steady_since := started
	var previous := adventure.camera.global_transform
	var result := {"status": "timeout", "frames": 0, "acknowledged_intro_lines": [], "elapsed_ms": 0}
	adventure.paused = false
	adventure.set_process(true)
	while true:
		view.ai_clock = -1000.0
		await process_frame
		result.frames += 1
		var director := adventure.director
		if not director.error.is_empty() or not adventure.error.is_empty():
			result.status = "error"
			result.error = director.error + " " + adventure.error
			break
		if director.encounter != null or not adventure.state.outcome.is_empty():
			result.status = "encounter_or_outcome"
			break
		if not director.dialogue.is_empty():
			if director.dialogue.get("question", false):
				result.status = "question"
				break
			if result.acknowledged_intro_lines.size() >= 16:
				result.status = "intro_limit"
				break
			result.acknowledged_intro_lines.append(director.dialogue.duplicate(true))
			director.acknowledge()
		var now := Time.get_ticks_msec()
		if not adventure.camera.global_transform.is_equal_approx(previous): steady_since = now
		previous = adventure.camera.global_transform
		var initialized := int(adventure.state.ambience.get("tick", 0)) >= 2
		var ready := initialized and director.can_move() and director.movement.is_empty() and not director.actions_running() and adventure.state.commands.is_empty() and not adventure.state.camera_locked and adventure._mission_fade == null
		if ready and now - steady_since >= 250 and now - started >= 300:
			result.status = "ready"
			break
		if now - started >= 30000: break
	result.elapsed_ms = Time.get_ticks_msec() - started
	result.ambience_tick = adventure.state.ambience.get("tick", 0)
	result.current_player = adventure.state.current_player
	result.pending_commands = adventure.state.commands.size()
	result.camera_locked = adventure.state.camera_locked
	result.visible_player_heroes = []
	for item: Dictionary in adventure.state.objects.values():
		if item.get("type", "") == "hero" and item.get("alive", true) and item.get("visible", true) and item.get("owner", -1) == adventure.state.current_player:
			result.visible_player_heroes.append({"uid": item.uid, "name": item.name, "tile": [item.x, item.y], "figure": item.get("figure", "")})
	print("PERF_STARTUP " + JSON.stringify(result))
	return result

func _frame(sample: Dictionary, frame: int) -> Dictionary:
	await process_frame
	var now := Time.get_ticks_usec()
	var delta := maxf(0.0, float(now - _last_frame_usec) / 1000000.0) if _wall_clock and _last_frame_usec > 0 else 1.0 / 60.0
	_last_frame_usec = now
	# A deterministic route is important: each window sees identical content.
	if sample.moving:
		var angle := float(frame % samples) / samples * TAU
		adventure.target = centre + Vector3(sin(angle), 0.0, sin(angle * 2.0) * 0.65) * adventure.zoom * 0.75
	else: adventure.target = centre
	adventure._clamp_target()
	adventure._update_camera()
	var camera_us := Time.get_ticks_usec() - now
	if unculled_weather:
		for effect: Dictionary in adventure.effects.effects.values():
			if effect.optional:
				effect.erase("cull")
				effect.node.visible = true
	now = Time.get_ticks_usec()
	cycle.apply(int(sample.mode) >= 0, maxi(0, int(sample.mode)), delta, ELDayNight.Context.OUTDOOR_PLAYING)
	var cycle_us := Time.get_ticks_usec() - now
	await RenderingServer.frame_post_draw
	return {"camera_us": camera_us, "cycle_us": cycle_us}

func _measure(sample: Dictionary, round_index: int) -> void:
	adventure.effects.set_enabled(sample.weather)
	cycle.phase = 0.28
	for i in samples: await _frame(sample, i)
	var before := _counts()
	var phase_before := cycle.phase
	var times: Array[float] = []
	var totals := {"root_render_cpu_ms": 0.0, "root_gpu_ms": 0.0, "snapshot_ms": 0.0, "cycle_us": 0.0, "camera_us": 0.0}
	var previous := Time.get_ticks_usec()
	var started := Time.get_unix_time_from_system()
	for i in samples:
		var costs := await _frame(sample, i)
		var now := Time.get_ticks_usec()
		times.append((now - previous) / 1000.0)
		previous = now
		totals.root_render_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		totals.root_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		totals.snapshot_ms += view.path_tracing._snapshot_us / 1000.0 if traced else 0.0
		totals.cycle_us += costs.cycle_us
		totals.camera_us += costs.camera_us
	for key: String in totals: totals[key] /= samples
	times.sort()
	var mean := 0.0
	for value: float in times: mean += value / samples
	var record := {"name": sample.name, "round": round_index, "start_unix": started, "end_unix": Time.get_unix_time_from_system(), "phase_before": phase_before, "phase_after": cycle.phase, "frame_mean_ms": mean, "frame_p50_ms": times[samples / 2], "frame_p95_ms": times[mini(samples - 1, int(samples * 0.95))], "frame_max_ms": times.back(), "costs": totals, "before": before, "after": _counts()}
	records.append(record)
	print("PERF_WINDOW " + JSON.stringify(record))
	_save()

func _wall_soak() -> void:
	adventure.effects.set_enabled(true)
	cycle.settings.values.day_night_length = 0
	cycle.phase = 0.28
	_wall_clock = true
	_last_frame_usec = Time.get_ticks_usec()
	var started := Time.get_ticks_usec()
	var next_sample := 0.0
	var frame_count := 0
	var frames: Array[float] = []
	var cycle_us := 0.0
	var snapshot_us := 0.0
	var previous := started
	while float(Time.get_ticks_usec() - started) / 1000000.0 < wall_soak:
		var elapsed := float(Time.get_ticks_usec() - started) / 1000000.0
		var costs := await _frame(CASES[5], int(elapsed * samples / 12.0))
		var now := Time.get_ticks_usec()
		frames.append((now - previous) / 1000.0)
		previous = now
		cycle_us += costs.cycle_us
		snapshot_us += view.path_tracing._snapshot_us if traced else 0
		frame_count += 1
		if elapsed >= next_sample or float(now - started) / 1000000.0 >= wall_soak:
			var count := frames.size()
			var sum := 0.0
			for value: float in frames: sum += value
			frames.sort()
			var sample := {"elapsed_seconds": float(now - started) / 1000000.0, "unix": Time.get_unix_time_from_system(), "phase": cycle.phase, "frames": frame_count, "window_frames": count, "frame_mean_ms": sum / count, "frame_p95_ms": frames[mini(count - 1, int(count * 0.95))], "cycle_us": cycle_us / count, "snapshot_ms": snapshot_us / (count * 1000.0), "counts": _counts()}
			soak_records.append(sample)
			print("PERF_SOAK " + JSON.stringify(sample))
			_save()
			next_sample += 15.0
			frames.clear()
			cycle_us = 0.0
			snapshot_us = 0.0
	_wall_clock = false

func _counts() -> Dictionary:
	var fx := adventure.effects
	var visible := 0
	var optional := 0
	var files := {}
	for effect: Dictionary in fx.effects.values():
		if effect.node.is_visible_in_tree(): visible += 1
		if effect.optional: optional += 1
		files[effect.file] = true
	var source_frames := 0
	var source_bytes := 0
	for file: ELParticleFile in files:
		source_frames += file._instances.size()
		for buffer: PackedFloat32Array in file._instances.values(): source_bytes += buffer.size() * 4
	var pt: ELPathTracing = view.path_tracing
	var model_caches := {}
	for model: ELModel in pt._models:
		if not is_instance_valid(model) or model.clips.is_empty(): continue
		model_caches[model.template] = {"meshes": model._mesh_cache.size(), "clips": model.clips.keys()}
	var counts := {"static_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)), "video_bytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "orphan_nodes": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "baked_materials": adventure.world.baked_light._shown.size(), "fog_materials": adventure.world._look_materials.size(), "effects": fx.effects.size(), "visible_effects": visible, "optional_effects": optional, "frame_cache_bytes": fx._frame_bytes, "frame_cache_entries": fx._frame_cache.size(), "source_cached_frames": source_frames, "source_cached_bytes": source_bytes, "pt_slots": pt._slots.size(), "pt_held_models": pt._held_models.size(), "pt_meshes": pt._mesh_data.size(), "pt_static_cache": pt._static_cache.size(), "pt_wind_ids": pt._wind_ids.size(), "pt_wind_placements": pt._wind_placements.size(), "pt_layers": pt._layers.size(), "pt_averages": pt._averages.size(), "pt_static_entries": pt._static_entries.size(), "pt_static_objects": pt._static_objects.size(), "pt_wind_nodes": pt._wind_nodes.size(), "pt_models": pt._models.size(), "model_caches": model_caches, "pt_limits": pt.limits_report.duplicate(true)}
	var lamps := adventure.world.object_lights
	var receiver := adventure.world.baked_light
	counts.receiver_material_updates = receiver.light_updates
	counts.receiver_cached_lights = receiver._lights.size() / 2
	counts.receiver_traced = receiver._traced
	counts.receiver_uniform_lights = 0 if receiver._traced else receiver._lights.size() / 2
	counts.object_lamps = lamps.lamps.size()
	counts.object_source_materials = lamps._materials.size()
	counts.object_source_objects = lamps.objects.size()
	counts.object_effect_providers = lamps.effects.size()
	counts.particle_glow_cache_variants = 0
	for frame: Dictionary in fx._frame_cache.values():
		counts.particle_glow_cache_variants += (frame.get("glow_variants", {}) as Dictionary).size()
	return counts

func _save() -> void:
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"map": adventure.state.map.id, "path_tracing": traced, "unculled_weather": unculled_weather, "snow_workload": snow_workload, "resolution": [root.size.x, root.size.y], "samples": samples, "rounds": rounds, "soak_frames": soak, "wall_soak_seconds": wall_soak, "soak_cycle_seconds": 180 if wall_soak > 0.0 else 0, "loaded_sources": loaded_sources, "view_configuration": view_configuration, "startup": startup, "scenario": scenario, "records": records, "soak_records": soak_records}, "\t"))

func _callback(_value: float) -> void: _callback_count += 1

func _microbenchmark() -> void:
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-40, 120, 0)
	var env := Environment.new()
	cycle = ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return {"light": sun, "environment": env, "sync": _callback, "time_of_day": _callback}
	for mode in [-1, 3, 0]:
		_callback_count = 0
		var before := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		var start := Time.get_ticks_usec()
		for i in 10000: cycle.apply(mode >= 0, maxi(0, mode), 1.0 / 60.0, ELDayNight.Context.OUTDOOR_PLAYING)
		print("CYCLE_MICRO " + JSON.stringify({"mode": mode, "calls": 10000, "usec_per_call": float(Time.get_ticks_usec() - start) / 10000.0, "callbacks": _callback_count, "resource_delta": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)) - before}))
	cycle.free()
	sun.free()

func _finish(code: int) -> void:
	if is_instance_valid(view):
		if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
		view.queue_free()
		await process_frame
		await process_frame
	quit(code)
