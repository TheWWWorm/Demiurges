extends SceneTree
## Renders the cycle on an installed game's adventure map and duel.
## godot --path game --resolution 1280x800 --script ../tools/day_night_capture.gd -- --game=el2 --shots=<folder>
## Add --rendering-method forward_plus before --script and --pt after --
## for path-traced captures; the script verifies tracing is actually active.
## --arena=Blue.001 selects another outdoor backdrop; --duel-only skips the map.
## No player saves or preferences are written.
var view: Node
var folder := ""
var edition := "el2"
var tracing := false
var arena_id := "Green.001"
var duel_only := false

func _initialize() -> void: _run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		view.ai_clock = -1000.0
		await process_frame

func _previews(scene_name: String) -> void:
	var expected: Environment = view.campaign_view.world.environment if scene_name == "map" else view.arena.environment_settings
	if root.get_camera_3d().environment != expected:
		printerr("The active %s camera is using another scene's environment" % scene_name)
		quit(1)
		return
	if tracing:
		for frame in 600:
			if view.path_tracing._committed and view.path_tracing._camera == root.get_camera_3d(): break
			if not view.path_tracing.failure_report.is_empty(): break
			await _frames(1)
		if not view.path_tracing._committed or view.path_tracing._camera != root.get_camera_3d():
			printerr("Path tracing did not activate for %s: %s" % [scene_name, view.path_tracing.failure_report])
			quit(1)
			return
		await _frames(120)
		print("PT ACTIVE: %s, camera=%s" % [scene_name, view.path_tracing._camera.get_path()])
	for mode in [1, 2, 3, 4]:
		view.settings.values.day_night_preview = mode
		await _frames(60 if tracing else 8)
		await RenderingServer.frame_post_draw
		var path := folder.path_join("%s%s-%s-%s.png" % [edition, "-pt" if tracing else "", scene_name, ["", "day", "sunset", "night", "dawn"][mode]])
		var image := root.get_texture().get_image()
		if image == null or image.save_png(path) != OK:
			push_error("Could not capture " + path)
			quit(1)
			return
		print("CAPTURE: " + path)

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--pt": tracing = true
		if arg == "--duel-only": duel_only = true
		if arg.begins_with("--arena="): arena_id = arg.trim_prefix("--arena=")
		if arg.begins_with("--game="): edition = arg.trim_prefix("--game=")
		if arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
	if folder.is_empty(): folder = OS.get_user_data_dir().path_join("day_night_preview")
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0, true)
	if tracing and not ELPathTracing.available():
		printerr("Path tracing requires Forward+ on Vulkan with hardware ray tracing.")
		quit(1)
		return
	root.size = Vector2i(1280, 800)
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	if not view.profiles.has(edition):
		printerr("Install and register " + edition + " first.")
		quit(1)
		return
	view.settings.values.path_tracing = tracing
	view.path_tracing.set_enabled(tracing)
	view.settings.values.sharpening = 1
	view.settings.values.gamma = 0.0
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 1
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view._start(edition, {"arena": arena_id})
	view.menu.hide()
	view._hide_front_menu()
	await _frames(90)
	await _previews("duel")
	if duel_only:
		await _finish()
		return
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(view.profiles[edition], "Good" if edition == "el1" else "Blue") or campaign.scenarios.is_empty():
		printerr("Cannot load the campaign for " + edition)
		quit(1)
		return
	var scenario: Dictionary = campaign.scenarios[0]
	if edition == "el1":
		for entry: Dictionary in campaign.scenarios:
			if str(entry.get("file_name", "")).to_lower() == "mission21": scenario = entry
	await view._begin_campaign(edition, scenario, 1)
	if view.campaign_view == null:
		printerr("The adventure map did not open")
		quit(1)
		return
	await _frames(240)
	# Acknowledge opening text through its ordinary handler, then let the
	# camera return to the playable map. This capture changes no saved game.
	for message in 12:
		if view.campaign_view.director.dialogue.is_empty(): break
		view.campaign_view.director.acknowledge()
		await _frames(45)
	await _frames(60)
	print("MAP: %s (%dx%d)" % [view.campaign_view.state.map.id, view.campaign_view.state.map.width, view.campaign_view.state.map.height])
	await _previews("map")
	await _finish()

func _finish() -> void:
	if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
	view.queue_free()
	await process_frame
	await process_frame
	quit(0)
