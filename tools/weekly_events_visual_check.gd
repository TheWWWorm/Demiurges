extends SceneTree
## Capture the actual ETH1 mission UI using registered original game files.
## Use isolated APPDATA/XDG_DATA_HOME containing a copy of profiles.json.
## godot --path game --script ../tools/weekly_events_visual_check.gd -- --shots=ABSOLUTE_FOLDER

func _initialize() -> void: _run.call_deferred()

func _capture(path: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A real rendering device is required.")
		quit(1)
		return
	var folder := ProjectSettings.globalize_path("user://weekly-events-shots")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(folder)
	var registered: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var profile := ELProfile.new()
	if not profile.mount("el1", str(registered.get("el1", ""))):
		printerr("Registered ETH1 originals are required.")
		quit(1)
		return
	root.size = Vector2i(1280, 960)
	var preferences := ELSettings.new()
	preferences.values.astronomical_events = false
	ELMoviePlayer.enabled = true
	var menu := ELFrontMenu.new()
	menu.settings = preferences
	root.add_child(menu)
	if not menu.build({"el1": profile}, "el1"):
		quit(1)
		return
	var scenario := {}
	for id: String in ELCampaign.available(profile):
		var campaign := ELCampaign.new()
		if campaign.load_campaign(profile, id) and not campaign.scenarios.is_empty():
			scenario = campaign.scenarios[0].duplicate()
			scenario.campaign = id
			break
	if scenario.is_empty() or not menu.show_chapter_info(scenario, 1):
		quit(1)
		return
	# Let the original chapter movie decode; the first frames are empty.
	var movie: ELMoviePlayer = menu.labels.get("chapter_movie")
	if movie != null:
		for i in 900:
			if movie._state in [ELMoviePlayer.PLAYING, ELMoviePlayer.HELD]: break
			await create_timer(0.1).timeout
	await create_timer(3.0).timeout
	await _capture(folder.path_join("el1-mission-weekly-events-off.png"))
	var checkbox: CheckBox = menu.labels.weekly_events
	assert(not checkbox.button_pressed, "Mission must inherit the global off preference.")
	var center := root.get_final_transform() * checkbox.get_global_transform_with_canvas() * (checkbox.size * 0.5)
	print("CHECKBOX CLICK: ", center, " bounds ", checkbox.get_global_rect())
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = center
		click.global_position = center
		click.pressed = pressed
		Input.parse_input_event(click)
		await process_frame
	if not checkbox.button_pressed:
		printerr("Click did not switch on weekly events.")
		quit(1)
		return
	assert(menu.with_ai(scenario).astronomical_events and not preferences.values.astronomical_events, "The mission changes while the global preference stays off.")
	await _capture(folder.path_join("el1-mission-weekly-events-on.png"))
	print("WEEKLY EVENTS VISUAL: actual ETH1 mission checkbox clicked; mission on, global preference off. Captures: " + folder)
	menu.queue_free()
	await process_frame
	ELMoviePlayer.shutdown()
	if profile.metal_masks != null: profile.metal_masks.stop()
	quit()
