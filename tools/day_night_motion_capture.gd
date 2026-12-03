extends SceneTree
## Captures the actual imported battlefield with a fixed camera and hero pose.
## Use an isolated APPDATA, with only profiles.json copied into its user data.
## godot --path game --rendering-method forward_plus --rendering-driver vulkan --script ../tools/day_night_motion_capture.gd -- --shots=<folder>
## --animate adds a sun/moon sweep; --map adds the adventure map. --map-only
## skips battlefield captures. No player saves or preferences are written.
var view: Node
var folder := ""
var edition := "el1"
var include_map := false
var animate := false
var map_only := false
var cycle: ELDayNight
var records: Array[Dictionary] = []

func _initialize() -> void: _run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		view.ai_clock = -1000.0
		await process_frame

func _capture(name: String) -> Image:
	await _frames(8)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(folder.path_join(name + ".png")) != OK:
		push_error("Could not capture " + name)
		quit(1)
	print("CAPTURE: " + folder.path_join(name + ".png"))
	return image

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--game="): edition = arg.trim_prefix("--game=")
		if arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
		if arg == "--map": include_map = true
		if arg == "--animate": animate = true
		if arg == "--map-only":
			map_only = true
			include_map = true
	if folder.is_empty(): folder = OS.get_user_data_dir().path_join("day_night_motion")
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	if not view.profiles.has(edition):
		printerr("Install and register " + edition + " first.")
		quit(1)
		return
	view.settings.values.path_tracing = false
	view.path_tracing.set_enabled(false)
	view.settings.values.sharpening = 1
	view.settings.values.gamma = 0.0
	view.settings.values.shadows = true
	view.settings.values.soft_shadows = true
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 0
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view._start(edition, {"arena": "Green.001"})
	view.menu.hide()
	view._hide_front_menu()
	await _frames(90)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	cycle = view.get_node("DayNight")
	cycle.set_process(false)
	var hero: ELModel = view.models[0]
	view.camera_target = hero.position + Vector3(1.0, 0.6, 0.0)
	view.camera_yaw = -0.15
	view.camera_pitch = 0.8
	view.camera_distance = 13.0
	view._place_orbit()
	var camera: Camera3D = view.camera
	var foot := camera.unproject_position(hero.global_position)
	print("SCENE: %s %s, hero=%s foot=%s, camera=%s" % [edition, view.arena.scene_id, hero.template, foot, camera.global_transform])
	for sample: Dictionary in ([] if map_only else [
		{"name": "morning", "phase": 0.36},
		{"name": "noon", "phase": 0.5},
		{"name": "evening", "phase": 0.64},
		{"name": "moonrise", "phase": 0.86},
		{"name": "midnight", "phase": 0.0},
		{"name": "moonset", "phase": 0.14}]):
		cycle.phase = sample.phase
		cycle.apply(true, 0, 0.0, int(view._day_night_context()))
		view.arena.light.shadow_enabled = true
		await _capture(edition + "-duel-" + sample.name)
		var toward: Vector3 = view.arena.light.global_basis.z.normalized()
		var tip := camera.unproject_position(hero.global_position - Vector3(toward.x, 0.0, toward.z) * 2.0 / toward.y)
		records.append({"scene": "duel", "phase": sample.phase, "name": sample.name,
			"light_direction": [toward.x, toward.y, toward.z], "energy": view.arena.light.light_energy,
			"hero_foot": [foot.x, foot.y], "shadow_tip_for_2m_height": [tip.x, tip.y]})
		print("LIGHT: " + JSON.stringify(records[-1]))
		view.arena.light.shadow_enabled = false
		await _capture(edition + "-duel-" + sample.name + "-without-shadow")
	view.arena.light.shadow_enabled = true
	if animate and not map_only: await _animation("duel")
	if include_map: await _map()
	var report := FileAccess.open(folder.path_join(edition + "-measurements.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(records, "\t"))
	report.close()
	# The tutorial is cached on its settings and itself holds those settings;
	# break that application-lifetime cache when closing this capture harness.
	if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
	view.queue_free()
	await process_frame
	await process_frame
	quit(0)

func _animation(scene_name: String) -> void:
	for body in ["sun", "moon"]:
		for frame in 49:
			cycle.phase = fposmod(0.35 + frame * 0.3 / 48.0 + (0.5 if body == "moon" else 0.0), 1.0)
			cycle.apply(true, 0, 0.0, int(view._day_night_context()))
			await _capture("%s-%s-%s-%03d" % [edition, scene_name, body, frame])

func _map() -> void:
	view.process_mode = Node.PROCESS_MODE_INHERIT
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(view.profiles[edition], "Good" if edition == "el1" else "Blue") or campaign.scenarios.is_empty():
		push_error("Cannot load the campaign for " + edition)
		quit(1)
		return
	var scenario: Dictionary = campaign.scenarios[0]
	if edition == "el1":
		for entry: Dictionary in campaign.scenarios:
			if str(entry.get("file_name", "")).to_lower() == "mission21": scenario = entry
	await view._begin_campaign(edition, scenario, 1)
	if view.campaign_view == null:
		push_error("The adventure map did not open")
		quit(1)
		return
	await _frames(240)
	for message in 12:
		if view.campaign_view.director.dialogue.is_empty(): break
		view.campaign_view.director.acknowledge()
		await _frames(45)
	await _frames(60)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	var adventure: ELAdventureView = view.campaign_view
	var hero_id := adventure.state.main_hero
	if not adventure.world.actors.has(hero_id):
		hero_id = -1
		for id: int in adventure.world.actors:
			var actor: Dictionary = adventure.state.object(id)
			if actor.get("owner", -1) == adventure.state.current_player and actor.get("type", "") == "hero":
				hero_id = id
				break
	if hero_id < 0:
		push_error("No player's hero found")
		print("ACTORS: ", adventure.world.actors.keys())
		quit(1)
		return
	var hero: Node3D = adventure.world.actors[hero_id]
	adventure.target = hero.position
	adventure.zoom = 25.0
	adventure.yaw = -PI * 0.5
	adventure.pitch = 0.95
	adventure._update_camera()
	print("MAP: %s, hero=%s, position=%s" % [adventure.state.map.id, hero_id, hero.position])
	for sample: Dictionary in [
		{"name": "morning", "phase": 0.36},
		{"name": "noon", "phase": 0.5},
		{"name": "evening", "phase": 0.64},
		{"name": "moonrise", "phase": 0.86},
		{"name": "midnight", "phase": 0.0},
		{"name": "moonset", "phase": 0.14}]:
		cycle.phase = sample.phase
		cycle.apply(true, 0, 0.0, int(view._day_night_context()))
		await _capture(edition + "-map-" + sample.name)
		var toward: Vector3 = adventure.world.sun.global_basis.z.normalized()
		var foot := adventure.camera.unproject_position(hero.global_position)
		records.append({"scene": "map", "phase": sample.phase, "name": sample.name,
			"light_direction": [toward.x, toward.y, toward.z], "energy": adventure.world.sun.light_energy,
			"hero_foot": [foot.x, foot.y]})
		print("LIGHT: " + JSON.stringify(records[-1]))
	if animate: await _animation("map")
