extends SceneTree
## Sustained native-ready map routes, compatible with the unmodified f59c76b
## production checkout. Run through run_day_night_performance.py for real-PID
## OS memory samples. All expensive diagnostics and output occur outside timed
## windows. Clock preview remains zero; held controls pause only the clock.

const MAPS := {
	"desert": {"key": "el2:maps/e2mission43", "centre": Vector3(83, 0, -61), "zoom": 24.0, "yaw": 0.0, "pitch": 0.8, "radius": 18.0},
	"snow": {"key": "el2:maps/e2mission31_41_51", "centre": Vector3(211, 0, -43), "zoom": 24.0, "yaw": 0.0, "pitch": 0.8, "radius": 18.0},
	"dense161": {"key": "el1:maps/mission161", "centre": Vector3(55, 0, -189), "zoom": 50.0, "yaw": PI / 2.0, "pitch": PI / 4.0, "radius": 12.0},
}
const CASES := [
	{"name": "off_day", "enabled": false, "live": false, "phase": 0.5},
	{"name": "live_day", "enabled": true, "live": true, "phase": 0.5},
	{"name": "held_night", "enabled": true, "live": false, "phase": 0.0},
	{"name": "live_night", "enabled": true, "live": true, "phase": 0.0},
	{"name": "held_twilight", "enabled": true, "live": false, "phase": 0.75},
	{"name": "live_twilight", "enabled": true, "live": true, "phase": 0.75},
]
const SETTINGS := {"animated_objects": true, "antialiasing": -1, "enhanced_water": false,
	"frame_generation": false, "light_bounces": 2, "ray_reconstruction": false, "sharpening": 1,
	"sharper_icons": true, "sharper_interface": true, "sharper_textures": false, "sky_light": 1.0,
	"soft_shadows": false, "terrain_detail": false, "upscale_quality": 1, "upscaler": 0,
	"weather": true, "gamma": 0.0, "auto_camera": false, "movies": 0, "show_tutorial": false,
	"day_night_cycle": true, "day_night_preview": 0, "day_night_length": 2}
const SOURCE_PATHS := ["day_night.gd", "path_tracing.gd", "path_trace_shaders.gd", "adventure_view.gd",
	"adventure_scene.gd", "adventure_baked_light.gd", "adventure_object_lights.gd", "adventure_effects.gd",
	"adventure_light_sources.gd", "tree_wind.gd", "model.gd", "figure.gd"]
var view: Node
var adventure: Node
var cycle: ELDayNight
var pt: ELPathTracing
var map_kind := "desert"
var traced := true
var seconds := 10.0
var warmup_seconds := 2.0
var route_seconds := 10.0
var rounds := 2
var output := ""
var only := PackedStringArray()
var spec := {}
var metadata := {}
var records := []
var quality_checkpoints := []
var failures := []
var _properties := {}
var _last_frame := 0

func _initialize() -> void: _run.call_deferred()
func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _run() -> void:
	map_kind = _arg("map", "desert")
	traced = _arg("renderer", "pt") == "pt"
	seconds = maxf(10.0, float(_arg("seconds", "10")))
	warmup_seconds = maxf(2.0, float(_arg("warmup-seconds", "2")))
	route_seconds = seconds
	rounds = maxi(1, int(_arg("rounds", "2")))
	output = _arg("report", "")
	only = _arg("only", "").split(",", false)
	if not MAPS.has(map_kind):
		printerr("Unknown map fixture: " + map_kind)
		quit(1)
		return
	spec = MAPS[map_kind].duplicate(true)
	var selected := CASES.filter(func(c: Dictionary) -> bool: return only.is_empty() or c.name in only)
	if selected.is_empty():
		printerr("No selected benchmark cases")
		quit(1)
		return
	if "--describe" in OS.get_cmdline_user_args():
		print(JSON.stringify({"map": spec, "cases": selected, "seconds": seconds, "rounds": rounds,
			"warmup_seconds": warmup_seconds, "timed_seconds": selected.size() * rounds * seconds}))
		quit(0)
		return
	if DisplayServer.get_name() == "headless" or (traced and not ELPathTracing.available()):
		printerr("This fixture requires a renderer and hardware PT when selected.")
		quit(1)
		return
	print("PERF_START " + JSON.stringify({"pid": OS.get_process_id(), "unix": Time.get_unix_time_from_system(), "stage": "boot"}))
	seed(43123)
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	for key: String in SETTINGS: view.settings.values[key] = SETTINGS[key]
	view.settings.values.path_tracing = false
	pt = view.path_tracing
	pt.set_enabled(false)
	pt._profile_snapshot = false
	cycle = view.get_node("DayNight")
	cycle.set_process(false)
	cycle.scene_light = _scene_light
	view.set_process(false)
	var catalog_path := _arg("catalog", ProjectSettings.globalize_path("res://../build/world-map-lighting/catalog.json"))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(catalog_path))
	var scene := {}
	for item: Dictionary in catalog.get("maps", []):
		if item.key == spec.key: scene = item
	if scene.is_empty():
		failures.append("Catalog fixture absent: " + str(spec.key))
		await _finish()
		return
	seed(43123)
	await view._begin_campaign(scene.edition, scene.load_scenario.duplicate(true), 1)
	adventure = view.campaign_view
	if adventure == null:
		failures.append("Native campaign did not open")
		await _finish()
		return
	view.menu.hide()
	view._hide_front_menu()
	var startup := await _startup()
	metadata.startup = startup
	if startup.status != "ready":
		failures.append("Native startup did not reach gameplay: " + str(startup.status))
		await _finish()
		return
	adventure.set_process(false)
	adventure.ui.hide()
	adventure.following = -1
	adventure.script_camera_attached = false
	adventure.yaw_goal = INF
	adventure.view_goal = Vector2(-1, -1)
	ELFog.reveal_for_console(adventure.state, adventure.state.current_player, true)
	adventure.world.snap_fog = true
	adventure.world.sync_fog()
	for item: Dictionary in adventure.state.objects.values(): adventure.world.fog_object(item, Vector2i(-1, -1), true)
	_route(0.0)
	view.settings.values.path_tracing = traced
	pt.set_enabled(traced)
	var ready_at := Time.get_ticks_msec()
	while traced and (not pt._committed or pt._camera != adventure.camera) and Time.get_ticks_msec() - ready_at < 30000:
		await process_frame
	if traced and (not pt._committed or pt._camera != adventure.camera):
		failures.append("PT did not commit to the map")
		await _finish()
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var objects := []
	var ids: Array = adventure.state.objects.keys()
	ids.sort()
	for id: Variant in ids:
		var item: Dictionary = adventure.state.objects[id]
		objects.append([id, item.get("name"), item.get("figure"), item.get("x"), item.get("y"), item.get("alive", true), item.get("visible", true)])
	var sources := {}
	for file: String in SOURCE_PATHS:
		var script := load("res://src/render/" + file) as GDScript
		if script != null: sources[script.resource_path] = script.source_code.sha256_text()
	sources[get_script().resource_path] = (get_script() as GDScript).source_code.sha256_text()
	sources["res://src/render/adventure_terrain.gdshader"] = (load("res://src/render/adventure_terrain.gdshader") as Shader).code.sha256_text()
	metadata.merge({"pid": OS.get_process_id(), "map": adventure.state.map.id, "fixture": map_kind, "scenario": scene.load_scenario,
		"catalog_sha256": FileAccess.get_sha256(catalog_path), "loaded_sources": sources, "settings": SETTINGS,
		"renderer": "pt" if traced else "raster", "resolution": [root.size.x, root.size.y], "viewport_scale": root.scaling_3d_scale,
		"gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(), "engine": Engine.get_version_info(),
		"objects_sha256": JSON.stringify(objects).sha256_text(), "route": {"centre": _v3(spec.centre), "radius": spec.radius,
			"period_seconds": route_seconds, "zoom": spec.zoom, "yaw": spec.yaw, "pitch": spec.pitch,
			"formula": "centre + radius * (sin(2pi*t/T),0,.65*sin(4pi*t/T))", "clock": "wall time; same continuous path, per-frame sample cadence follows performance"},
		"camera": _camera(), "seconds_per_window": seconds, "warmup_seconds": warmup_seconds, "rounds": rounds,
		"cycle_seconds": cycle.cycle_seconds(), "preview": 0, "night_ambient_override": 0.06, "moon_override": 0.08,
		"fully_revealed": true, "profiling": false,
		"note": "Native-ready gameplay; game decisions frozen, ordinary actor/wind/effect clocks advance. Production nightly calibration overridden identically in both builds. Diagnostics outside timed windows. GPU is root viewport only. Counts with missing geometry/materials disqualify an equal-quality no-regression claim."}, true)
	print("PERF_SETUP " + JSON.stringify(metadata))
	# First traverse the complete route, then sample the exact same eight
	# poses independently of FPS. This is diagnostic work, not timing data.
	await _warm(CASES[0], route_seconds)
	for i in 8:
		for frame in 24: await _frame(CASES[0], i * route_seconds / 8.0, false)
		quality_checkpoints.append({"route_seconds": i * route_seconds / 8.0, "camera": _camera(), "counts": _counts()})
	_save()
	for round_index in rounds:
		var order := selected.duplicate()
		if round_index % 2: order.reverse()
		for sample: Dictionary in order:
			await _measure(sample, round_index)
			if not failures.is_empty(): break
		if not failures.is_empty(): break
	await _finish()

func _scene_light() -> Dictionary:
	var result: Dictionary = view._day_night_light()
	result.night_ambient = 0.06
	result.moon_energy = 0.08
	return result

func _startup() -> Dictionary:
	var started := Time.get_ticks_msec()
	var steady := started
	var previous: Transform3D = adventure.camera.global_transform
	var result := {"status": "timeout", "acknowledged_intro_lines": []}
	adventure.paused = false
	adventure.set_process(true)
	while Time.get_ticks_msec() - started < 30000:
		view.ai_clock = -1000.0
		await process_frame
		var director: ELAdventureDirector = adventure.director
		if not director.error.is_empty() or not adventure.error.is_empty(): result.status = "error"; break
		if director.encounter != null or not adventure.state.outcome.is_empty(): result.status = "encounter_or_outcome"; break
		if not director.dialogue.is_empty():
			if director.dialogue.get("question", false): result.status = "question"; break
			if result.acknowledged_intro_lines.size() >= 16: result.status = "intro_limit"; break
			result.acknowledged_intro_lines.append(director.dialogue.duplicate(true))
			director.acknowledge()
		var now := Time.get_ticks_msec()
		if not adventure.camera.global_transform.is_equal_approx(previous): steady = now
		previous = adventure.camera.global_transform
		var initialized: bool = adventure.state.map.profile.id == "el1" or int(adventure.state.ambience.get("tick", 0)) >= 2
		if initialized and director.can_move() and director.movement.is_empty() and not director.actions_running() and adventure.state.commands.is_empty() and not adventure.state.camera_locked and adventure._mission_fade == null and now - steady >= 250 and now - started >= 300:
			result.status = "ready"
			break
	result.elapsed_ms = Time.get_ticks_msec() - started
	result.script_name = adventure.state.script_name
	result.main_hero = adventure.state.main_hero
	result.hero = adventure.state.object(adventure.state.main_hero).duplicate(true)
	result.ambience_tick = adventure.state.ambience.get("tick", 0)
	result.dialogue = adventure.director.dialogue.duplicate(true)
	result.pending_commands = adventure.state.commands.size()
	print("PERF_STARTUP " + JSON.stringify(result))
	return result

func _route(time: float) -> void:
	var angle := time / route_seconds * TAU
	adventure.target = spec.centre + Vector3(sin(angle), 0.0, sin(2.0 * angle) * 0.65) * float(spec.radius)
	adventure.zoom = spec.zoom
	adventure.yaw = spec.yaw
	adventure.pitch = spec.pitch
	adventure._clamp_target()
	adventure._update_camera()

func _frame(sample: Dictionary, route_time: float, advance := true) -> Array:
	await process_frame
	var now := Time.get_ticks_usec()
	var delta := minf(ELDayNight.MAX_STEP, maxf(0.0, (now - _last_frame) / 1000000.0)) if _last_frame > 0 else 0.0
	_last_frame = now
	_route(route_time)
	var camera_us := Time.get_ticks_usec() - now
	now = Time.get_ticks_usec()
	cycle.apply(sample.enabled, 0, delta if advance else 0.0, ELDayNight.Context.OUTDOOR_PLAYING if sample.live else ELDayNight.Context.OUTDOOR_PAUSED)
	var cycle_us := Time.get_ticks_usec() - now
	await RenderingServer.frame_post_draw
	return [camera_us, cycle_us]

func _warm(sample: Dictionary, duration: float) -> void:
	cycle.phase = sample.phase
	_last_frame = 0
	var start := Time.get_ticks_usec()
	while (Time.get_ticks_usec() - start) / 1000000.0 < duration:
		await _frame(sample, (Time.get_ticks_usec() - start) / 1000000.0 - duration)
	cycle.phase = sample.phase
	for i in 2: await _frame(sample, 0.0, false)

func _measure(sample: Dictionary, round_index: int) -> void:
	await _warm(sample, warmup_seconds)
	if pt.enabled != traced or pt._committed != traced or root.get_camera_3d() != adventure.camera or (traced and pt._camera != adventure.camera):
		failures.append("PT/camera mismatch during " + sample.name)
		return
	var before := _counts()
	var phase_before := cycle.phase
	var gain_before: float = adventure.world.environment.get_meta(ELDayNight.LIGHT_GAIN, 1.0)
	var started := Time.get_ticks_usec()
	var started_unix := Time.get_unix_time_from_system()
	var previous := started
	_last_frame = started
	var values := {"frame_ms": [], "camera_us": [], "cycle_us": [], "snapshot_us": [], "root_render_cpu_ms": [], "root_gpu_ms": []}
	var max_cached_skips := 0
	var max_cached_fallbacks := 0
	while (Time.get_ticks_usec() - started) / 1000000.0 < seconds:
		var costs := await _frame(sample, (Time.get_ticks_usec() - started) / 1000000.0)
		var now := Time.get_ticks_usec()
		values.frame_ms.append((now - previous) / 1000.0)
		previous = now
		values.camera_us.append(costs[0])
		values.cycle_us.append(costs[1])
		values.snapshot_us.append(pt._snapshot_us if traced else 0)
		values.root_render_cpu_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		values.root_gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		max_cached_skips = maxi(max_cached_skips, int(pt.limits_report.get("skipped", 0)))
		max_cached_fallbacks = maxi(max_cached_fallbacks, int(pt.limits_report.get("textures", {}).get("active_without_layer", 0)))
	var ended_unix := Time.get_unix_time_from_system()
	var phase_after := cycle.phase
	var gain_after: float = adventure.world.environment.get_meta(ELDayNight.LIGHT_GAIN, 1.0)
	var after := _counts()
	var stats := {}
	for key: String in values: stats[key] = _stats(values[key])
	var spikes := {}
	for limit: float in [16.667, 33.333, 50.0, stats.frame_ms.p50 * 2.0]:
		spikes[str(limit)] = values.frame_ms.filter(func(value: float) -> bool: return value > limit).size()
	var row := {"name": sample.name, "round": round_index, "live": sample.live, "enabled": sample.enabled,
		"start_unix": started_unix, "end_unix": ended_unix, "elapsed_seconds": (previous - started) / 1000000.0,
		"frames": values.frame_ms.size(), "timings": stats, "spike_counts_ms": spikes,
		"phase_before": phase_before, "phase_after": phase_after, "gain_before": gain_before, "gain_after": gain_after,
		"max_periodic_cached_skips": max_cached_skips, "max_periodic_cached_fallbacks": max_cached_fallbacks,
		"before": before, "after": after, "camera_after": _camera()}
	if sample.live and is_equal_approx(phase_before, phase_after): failures.append(sample.name + ": live phase did not advance")
	if sample.name == "live_twilight" and is_equal_approx(gain_before, gain_after): failures.append("Live twilight gain did not change")
	if not sample.live and not is_equal_approx(phase_before, phase_after): failures.append(sample.name + ": held phase advanced")
	records.append(row)
	print("PERF_WINDOW " + JSON.stringify(row))
	_save()
	if not output.is_empty() and round_index == 0:
		cycle.phase = sample.phase
		for i in 12: await _frame(sample, 0.0, false)
		root.get_texture().get_image().save_png(output.get_basename() + "-" + sample.name + ".png")

func _stats(values: Array) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value: float in values: total += value
	return {"mean": total / values.size(), "p50": sorted[sorted.size() / 2],
		"p95": sorted[mini(sorted.size() - 1, int(sorted.size() * 0.95))], "max": sorted.back()}

func _read_property(object: Object, property: String, fallback: Variant = null) -> Variant:
	if object == null: return fallback
	var id := object.get_instance_id()
	if not _properties.has(id):
		var names := {}
		for item: Dictionary in object.get_property_list(): names[item.name] = true
		_properties[id] = names
	return object.get(property) if _properties[id].has(property) else fallback

func _counts() -> Dictionary:
	if traced: pt._update_limits()
	var receiver: Object = adventure.world.baked_light
	var lamps: Object = adventure.world.object_lights
	var fx: Object = adventure.effects
	var receiver_lights: Variant = _read_property(receiver, "_lights")
	var receiver_traced: Variant = _read_property(receiver, "_traced")
	var result := {"unix": Time.get_unix_time_from_system(), "limits_sample": "explicit_after_frame_post_draw",
		"static_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)), "video_bytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "pt_limits": pt.limits_report.duplicate(true),
		"pt_slots": pt._slots.size(), "pt_meshes": pt._mesh_data.size(), "pt_layers": pt._layers.size(), "pt_held_models": pt._held_models.size(),
		"receiver_materials": _read_property(receiver, "_shown", {}).size(), "receiver_updates": _read_property(receiver, "light_updates"),
		"receiver_cached_lights": null if receiver_lights == null else receiver_lights.size() / 2,
		"receiver_traced": receiver_traced,
		"receiver_uniform_lights": null if receiver_lights == null else (0 if receiver_traced else receiver_lights.size() / 2),
		"object_lamps": _read_property(lamps, "lamps", []).size(), "object_source_materials": _read_property(lamps, "_materials", {}).size(),
		"frame_cache_entries": _read_property(fx, "_frame_cache", {}).size(), "frame_cache_bytes": _read_property(fx, "_frame_bytes", 0),
		"weather_optional_effects": 0, "visible_effects": 0, "effects": _read_property(fx, "effects", {}).size(),
		"msaa_3d": root.msaa_3d, "screen_space_aa": root.screen_space_aa, "pt_committed": pt._committed}
	for effect: Dictionary in _read_property(fx, "effects", {}).values():
		if effect.get("optional", false): result.weather_optional_effects += 1
		if effect.node.is_visible_in_tree(): result.visible_effects += 1
	var vertices := 0
	var corners := 0
	var missing := []
	for id: int in pt._slots:
		var slot: Dictionary = pt._slots[id]
		var data: Dictionary = pt._mesh_data.get(slot.get("mesh"), {})
		vertices += data.get("vertex", PackedVector3Array()).size()
		corners += data.get("index", PackedInt32Array()).size()
		var look: Dictionary = slot.get("look", {})
		var emission := (int(look.get("flags", 0)) & ELPathTracing.SURFACE_EMISSION) != 0
		var textures := [look.get("texture"), look.get("emission_texture") if emission else look.get("metal_texture")]
		for i in 2:
			if textures[i] != null and int(slot.get("layers", [-1, -1])[i]) < 0:
				var node := instance_from_id(id) as Node if id > 0 else null
				var model := node.get_parent() as ELModel if node != null else null
				missing.append({"model": model.template if model != null else "", "part": node.name if node != null else "wind",
					"role": "albedo" if i == 0 else ("emission" if emission else "metal"), "texture": textures[i].resource_path})
	result.cpu_requested_geometry = {"slots": pt._slots.size(), "vertices": vertices, "corners": corners}
	result.missing_material_bindings = missing
	result.geometry_matches = not traced or (int(pt.limits_report.get("objects", {}).get("used", -1)) == pt._slots.size() and int(pt.limits_report.get("vertices", {}).get("used", -1)) == vertices and int(pt.limits_report.get("corners", {}).get("used", -1)) == corners)
	result.material_counts_include_retained_slots = true
	return result

func _v3(value: Vector3) -> Array: return [value.x, value.y, value.z]
func _camera() -> Dictionary:
	var transform: Transform3D = adventure.camera.global_transform
	return {"target": _v3(adventure.target), "position": _v3(transform.origin), "basis": [_v3(transform.basis.x), _v3(transform.basis.y), _v3(transform.basis.z)],
		"fov": adventure.camera.fov, "near": adventure.camera.near, "far": adventure.camera.far,
		"logical_viewport": str(adventure.camera.get_viewport().get_visible_rect().size)}

func _save() -> void:
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"metadata": metadata, "quality_checkpoints": quality_checkpoints, "records": records, "failures": failures}, "\t"))

func _finish() -> void:
	_save()
	if is_instance_valid(view):
		if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
		view.queue_free()
		await process_frame
		await process_frame
	quit(0 if failures.is_empty() else 1)
