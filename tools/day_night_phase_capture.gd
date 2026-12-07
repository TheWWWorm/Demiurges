extends SceneTree
## Duel captures at explicit clock phases, raster or path traced, for
## reviewing the day/night cycle on a battlefield (tools/day_night_sheet.py
## lays them out). The clock is held, so every shot of a phase is the same.
## -- --game=el1 --arena=Blue.002 --shots=<folder> [--pt] --phases=sunset:0.73,night:0.0
## [--sweep] also prints the light through both twilights, step by step.
## [--faction=Blue] puts both heroes in that faction (Kinet heroes' blades and
## wings glow, as do Chaot and Vitals heroes' weapons).
## [--close=0] also shoots every phase close up on that hero
## (<kind>-close-<phase>.png).
var view: Node
var cycle: ELDayNight

func _initialize() -> void: _run.call_deferred()

func _hold(phase: float, count: int) -> void:
	for i in count:
		view.ai_clock = -1000.0
		cycle.phase = phase
		cycle.apply(true, 0, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
		await process_frame

func _run() -> void:
	var edition := "el1"
	var arena_id := "Blue.002"
	var folder := ""
	var tracing := false
	var sweep := false
	var phases := []
	var faction := ""
	var close := -1
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--pt": tracing = true
		elif arg == "--sweep": sweep = true
		elif arg.begins_with("--game="): edition = arg.trim_prefix("--game=")
		elif arg.begins_with("--arena="): arena_id = arg.trim_prefix("--arena=")
		elif arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
		elif arg.begins_with("--faction="): faction = arg.trim_prefix("--faction=")
		elif arg.begins_with("--close="): close = int(arg.trim_prefix("--close="))
		elif arg.begins_with("--phases="):
			for item: String in arg.trim_prefix("--phases=").split(","): phases.append([item.get_slice(":", 0), float(item.get_slice(":", 1))])
	if folder.is_empty():
		printerr("--shots=<folder> is required")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.path_tracing = tracing
	view.path_tracing.set_enabled(tracing)
	view.settings.values.sharpening = 1
	view.settings.values.gamma = 0.0
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 0
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	cycle = view.get_node("DayNight")
	cycle.set_process(false)
	var options := {"arena": arena_id}
	if not faction.is_empty(): options.players = [{"faction": faction}, {"faction": faction}]
	view._start(edition, options)
	view.menu.hide()
	view._hide_front_menu()
	await _hold(0.5, 90)
	if tracing:
		for frame in 600:
			if view.path_tracing._committed and view.path_tracing._camera == root.get_camera_3d(): break
			await _hold(0.5, 1)
		if not view.path_tracing._committed:
			printerr("PT did not activate: ", view.path_tracing.failure_report)
			quit(1)
			return
	if sweep:
		for start: float in [0.68, 0.24]:
			for i in 41:
				var p := start + i * 0.002
				await _hold(p, 1)
				var light: DirectionalLight3D = view.arena.light
				print("SWEEP %.3f colour=%s energy=%.4f toward=%s ambient=%.4f" % [p, light.light_color, light.light_energy, light.global_basis.z, view.arena.environment_settings.ambient_light_energy])
	var shots := [""]
	if close >= 0 and view.models.has(close): shots.append("close-")
	var overview := [view.camera_target, view.camera_distance]
	for shot: String in shots:
		view.camera_target = overview[0]
		view.camera_distance = overview[1]
		if not shot.is_empty():
			view.camera_target = (view.models[close] as Node3D).global_position + Vector3(0, 1.2, 0)
			view.camera_distance = view.DISTANCE_LIMITS.x
		view._place_orbit()
		for entry: Array in phases:
			await _hold(entry[1], 90 if tracing else 12)
			await RenderingServer.frame_post_draw
			var path: String = folder.path_join("%s-%s%s.png" % ["pt" if tracing else "raster", shot, entry[0]])
			root.get_texture().get_image().save_png(path)
			print("CAPTURE: " + path)
	if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
	view.queue_free()
	await process_frame
	quit(0)
