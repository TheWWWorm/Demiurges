extends SceneTree
## Actual-time entry fade in a real, path-traced duel. Use isolated APPDATA.
## godot --path game --rendering-method forward_plus --rendering-driver vulkan
##   --script ../tools/arena_fire_transition_capture.gd -- --out=<folder>
## Original viewport frames are saved without image alteration. Their JSON
## timestamps are authoritative if rendering cannot maintain the requested
## ten captures per second. PNG compression happens after the timed capture.
const CAPTURE_FPS := 10.0
var folder := ProjectSettings.globalize_path("res://../build/night-gradient/fire-transition")
var hero_fixture := ProjectSettings.globalize_path("res://../build/night-gradient/hero-pairs.json")
var edition := "el2"
var arena_id := "Red.001"
var view: Node
var records: Array[Dictionary] = []
var pictures: Array[Image] = []
var failures: Array[String] = []

func _initialize() -> void: _run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		view.ai_clock = -1000.0
		await process_frame

func _write(name: String, data: Variant) -> void:
	var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(data, "\t"))

func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="): folder = argument.trim_prefix("--out=")
		if argument.begins_with("--heroes="): hero_fixture = argument.trim_prefix("--heroes=")
		if argument.begins_with("--edition="): edition = argument.trim_prefix("--edition=")
		if argument.begins_with("--arena="): arena_id = argument.trim_prefix("--arena=")
	DirAccess.make_dir_recursive_absolute(folder)
	if not ELPathTracing.available():
		printerr("Fire transition capture requires Forward+ Vulkan and hardware PT.")
		quit(1)
		return
	var pairs: Variant = JSON.parse_string(FileAccess.get_file_as_string(hero_fixture))
	var selected := {}
	if pairs is Dictionary:
		for candidate: Dictionary in pairs.get(edition, []):
			if candidate.get("id") == "dark-synthets":
				selected = candidate
				break
	if selected.get("players", []).size() != 2 or not ELDayNight.outdoor_arena(arena_id):
		printerr("Missing dark-synthets fixture or the selected arena is not outdoors.")
		quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.sharpening = 1
	view.settings.values.gamma = 0.0
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 1
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view.settings.values.shadows = true
	view.settings.values.soft_shadows = true
	view.settings.values.enhanced_water = true
	view.settings.values.path_tracing = false
	view.path_tracing.set_enabled(false)
	view._start(edition, {"arena": arena_id, "players": selected.players})
	view.menu.hide()
	view._hide_front_menu()
	await _frames(45)
	view.set_process(false)
	for model: ELModel in view.models.values():
		model.play("cidle")
		model.frame = minf(12.0, model.clip_frames() - 1.0)
		model.apply_frame(model.frame)
		model.set_process(false)
	var arena: ELArena = view.arena
	if arena.scene_id != arena_id or not arena.errors.is_empty():
		failures.append("The requested arena did not build successfully.")
	var cycle: ELDayNight = view.get_node("DayNight")
	cycle.set_process(false)
	view.settings.values.day_night_preview = 0
	cycle.phase = 0.0
	cycle.apply(true, 0, 0.0, view._day_night_context())
	arena._process(0.0)
	# Hold the already-night world steady. Its normal phase forwarding would
	# otherwise immediately re-enable a fire explicitly kept off for warmup.
	arena.set_process(false)
	var fires: ELArenaNightLights = arena.night_lights
	fires.set_cycle(false, 0.0)
	var camera: Camera3D = view.camera
	var camera_pose := camera.global_transform
	view.settings.values.path_tracing = true
	view.path_tracing.set_enabled(true)
	for i in 600:
		if view.path_tracing._committed or not view.path_tracing.failure_report.is_empty(): break
		await _frames(1)
	if not view.path_tracing._committed:
		failures.append("PT did not activate: " + str(view.path_tracing.failure_report))
		await _finish({})
		return
	await _frames(120)
	var heroes := _hero_state()
	if not heroes.no_hero_light: failures.append("The fixture contains an emitting hero; native effects were not disabled.")
	if fires.strength != 0.0 or fires.target_strength != 0.0: failures.append("Fire was not off during the settled night warmup.")
	if not failures.is_empty():
		await _finish({"heroes": heroes})
		return
	await RenderingServer.frame_post_draw
	var before := root.get_texture().get_image()
	var began := Time.get_ticks_usec()
	fires.set_cycle(true, 0.0)
	_record(0.0, before, fires)
	var next_at := 1.0 / CAPTURE_FPS
	var duration := ELArenaNightLights.FADE_SECONDS + 0.5
	# At most roughly eighty uncompressed frames are held for this one short
	# capture. This keeps PNG compression from delaying the real-time fade.
	var max_frames := ceili((duration + 2.0) * CAPTURE_FPS) + 2
	while records.size() < max_frames:
		await process_frame
		var elapsed := float(Time.get_ticks_usec() - began) / 1000000.0
		if elapsed < next_at: continue
		await RenderingServer.frame_post_draw
		elapsed = float(Time.get_ticks_usec() - began) / 1000000.0
		_record(elapsed, root.get_texture().get_image(), fires)
		next_at = (floorf(elapsed * CAPTURE_FPS) + 1.0) / CAPTURE_FPS
		if elapsed >= duration and is_equal_approx(fires.strength, fires.target_strength): break
		if elapsed >= duration + 2.0: break
	fires.set_process(false)
	if not camera.global_transform.is_equal_approx(camera_pose): failures.append("The camera moved during the transition.")
	if fires.strength != 1.0 or fires.target_strength != 1.0: failures.append("The actual-time night fade did not settle at full strength.")
	var previous := 0.0
	var intermediate := false
	for record: Dictionary in records:
		if float(record.strength) < previous: failures.append("Applied entry strength decreased during the fade.")
		previous = record.strength
		if float(record.strength) > 0.2 and float(record.strength) < 0.8: intermediate = true
	if not intermediate: failures.append("No intermediate fade frame was captured.")
	var metadata := {"edition": edition, "arena": arena_id, "renderer": RenderingServer.get_current_rendering_method(),
		"path_tracing": view.path_tracing._committed, "phase": cycle.phase, "heroes": heroes,
		"description": "Actual-time entry into the fire effect. Night world settled with fires off, then enabled at phase0; native idle poses and camera fixed. Original viewport pixels, no image edits.",
		"requested_fps": CAPTURE_FPS, "fade_seconds": ELArenaNightLights.FADE_SECONDS,
		"width": before.get_width(), "height": before.get_height(),
		"camera_position": _vector(camera.position), "camera_rotation": _vector(camera.rotation), "camera_fov": camera.fov,
		"ambient_energy": arena.environment_settings.ambient_light_energy, "sun_energy": arena.light.light_energy}
	for i in pictures.size():
		var path := folder.path_join("frame-%04d.png" % i)
		if pictures[i].save_png(path) != OK: failures.append("Could not save " + path)
		pictures[i] = null
	pictures.clear()
	await _finish(metadata)

func _record(elapsed: float, picture: Image, fires: ELArenaNightLights) -> void:
	var sources := []
	for lamp: OmniLight3D in fires.lamps:
		sources.append({"position": _vector(lamp.global_position), "energy": lamp.light_energy,
			"visible": lamp.is_visible_in_tree(), "raster_mask": lamp.light_cull_mask})
	var i := records.size()
	records.append({"index": i, "path": folder.path_join("frame-%04d.png" % i), "elapsed_seconds": elapsed,
		"strength": fires.strength, "target_strength": fires.target_strength, "lamps": sources})
	pictures.append(picture)

func _hero_state() -> Dictionary:
	var rows := []
	var no_light := true
	for side in 2:
		var model: ELModel = view.models[side]
		var emissive := []
		for name: String in model.parts:
			var material := ELTreeWind.base(model.parts[name].material_override)
			if material is StandardMaterial3D and (material.emission_enabled or material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED): emissive.append(name)
		var emitter: Dictionary = view.effects._figure_emitters.get(model.get_instance_id(), {})
		var patches: int = emitter.glow.size() if not emitter.is_empty() and emitter.active else 0
		no_light = no_light and emissive.is_empty() and patches == 0
		rows.append({"side": side, "hero": view.duel.heroes[side].template, "model": model.template,
			"clip": model.clip, "frame": model.frame, "emissive_parts": emissive, "native_glow_patches": patches})
	return {"no_hero_light": no_light, "figures": rows}

func _vector(value: Vector3) -> Array:
	return [value.x, value.y, value.z]

func _finish(metadata: Dictionary) -> void:
	metadata.frames = records
	metadata.failures = failures
	metadata.completed = failures.is_empty()
	_write("transition.json", metadata)
	print("FIRE TRANSITION: %d frames, failures=%s" % [records.size(), JSON.stringify(failures)])
	if is_instance_valid(view):
		if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
		view.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)
