extends SceneTree
## Player report #430: the picture of a save showed a mess of pixels in place
## of the map. The picture is drawn by a viewport made for it, and was read
## before the engine had drawn that viewport when Forward+ draws on its own
## thread (--render-thread separate). This opens a first-game mission, takes
## the save picture as each kind of save does, and compares each with the map
## drawn from the same camera for several frames. Run it windowed, on both
## thread models:
##
##   godot --path game --rendering-method forward_plus --rendering-driver vulkan \
##       --render-thread separate --resolution 1280x720 --script ../tools/issue_430_check.gd
##
## Exported builds (no --script there) run the same check from the front end:
##   Demiurges.exe --render-thread separate -- --campaign-probe=save-picture --probe-dir=<folder>
##
## Set ISSUE_430_OUT to a folder to keep the pictures (save-*.png, the save
## picture, reference-*.png and screen-*.png, the window), and
## ISSUE_430_ROUNDS to the rounds to take (three pictures each, default 6).
var fails := 0
var out := OS.get_environment("ISSUE_430_OUT")

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: the save picture needs a window")
		quit(0)
		return
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	await frames(5)
	if not view.profiles.has("el1"):
		print("SKIP: no first-game files configured")
		quit(0)
		return
	print("Renderer: " + RenderingServer.get_current_rendering_method())
	var row := {}
	var campaign := ELCampaign.new()
	if campaign.load_campaign(view.profiles.el1, "Good"):
		for scenario: Dictionary in campaign.scenarios:
			if str(scenario.get("file_name", "")).to_lower() == "mission21":
				row = scenario.duplicate()
				row.campaign = "Good"
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	check(map != null, "the mission opens")
	if map == null:
		quit(1)
		return
	await frames(90)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	await frames(10)
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	var rounds := maxi(1, int(OS.get_environment("ISSUE_430_ROUNDS"))) if not OS.get_environment("ISSUE_430_ROUNDS").is_empty() else 6
	var attempt := 0
	for round in rounds:
		for context: String in ["process", "deferred", "post-draw"]:
			await frames(1 + round % 3)
			var preview := await ELCampaignProbe.save_picture(map, context)
			var what := "save picture %d (taken from %s)" % [attempt, context]
			check(preview != null and preview.get_size() == ELSaveSlots.PREVIEW_SIZE, what + " is taken")
			if preview != null:
				var reference := await ELCampaignProbe.reference_picture(map)
				var screen := await ELCampaignProbe.screen_picture(root)
				var difference := ELCampaignProbe.picture_difference(preview, reference)
				check(difference < ELCampaignProbe.SAVE_PICTURE_LIMIT, what + " shows the map (difference %.3f)" % difference)
				check(not ELSaveSlots.encode_preview(preview).is_empty(), what + " is stored with the save")
				if not out.is_empty():
					preview.save_png(out.path_join("save-%02d-%s.png" % [attempt, context]))
					reference.save_png(out.path_join("reference-%02d-%s.png" % [attempt, context]))
					screen.save_png(out.path_join("screen-%02d-%s.png" % [attempt, context]))
			attempt += 1
	print("issue 430 check: %d failure(s)" % fails)
	if fails > 0:
		quit(1)
		return
	ELAudio.quiet_quit(self)
