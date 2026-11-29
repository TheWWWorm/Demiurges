extends SceneTree
## Opens a second-game campaign chapter straight from the command line, as the
## chapter list starts it (White row 0 is the White Lord's interlude), and
## saves frames of it while its opening cutscene plays. Not headless: it
## renders.
##
##   godot --path game --resolution 1280x720 --script ../tools/interlude_capture.gd -- \
##       --capture=unused.png --capture-after=99999 --shots=<folder> \
##       [--campaign=White] [--row=0] [--times=4,10,20] [--every=<s> --until=<s>]
##
## --times: seconds after the map opened for each frame (shot-<s>.png);
## --every/--until: a frame every <s> seconds up to <until> instead.
## --read=<s>: each text box is answered (its accept button) after it has been
##   up this long (default 4), so the cutscene plays through.
## --open-fog: lifts the fog as the console's open_fog does (to see what
##   stands under it).
## --look=<x>,<y>: keeps the camera on that map cell (the cutscene's own
##   moves are overridden).
## The game's own --capture flag keeps the front end closed.

var _view: Node
var _box_since := -1.0
var _read := 4.0

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _shot(folder: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("frame ", folder.path_join(name + ".png"))

func _run() -> void:
	if _arg("capture", "").is_empty():
		printerr("Pass --capture=<unused.png> --capture-after=99999 after -- to keep the front end closed.")
		quit(1)
		return
	var scene: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 5: await process_frame
	if not scene.profiles.has("el2"):
		printerr("Etherlords II is required (user://profiles.json).")
		quit(1)
		return
	var profile: ELProfile = scene.profiles["el2"]
	var campaign_id := _arg("campaign", "White")
	var campaign := ELCampaign.new()
	var row_index := int(_arg("row", "0"))
	if not campaign.load_campaign(profile, campaign_id) or row_index >= campaign.scenarios.size():
		printerr("No chapter %s/%d" % [campaign_id, row_index])
		quit(1)
		return
	var row: Dictionary = campaign.scenarios[row_index].duplicate()
	row.campaign = campaign_id
	await scene._begin_campaign("el2", row, 1)
	var view: Node = scene.campaign_view
	if view == null:
		printerr("The chapter did not open")
		quit(1)
		return
	var folder := _arg("shots", OS.get_user_data_dir().path_join("interlude_capture"))
	DirAccess.make_dir_recursive_absolute(folder)
	var opened := Time.get_ticks_msec()
	var times: Array = []
	if not _arg("every", "").is_empty():
		var t := float(_arg("every", "1"))
		while t <= float(_arg("until", "30")) + 0.001:
			times.append(t)
			t += float(_arg("every", "1"))
	else:
		for time: String in _arg("times", "6").split(","): times.append(float(time))
	_view = view
	if OS.get_cmdline_user_args().has("--open-fog"): ELFog.reveal_for_console(view.state, view.state.current_player, true)
	_read = float(_arg("read", "4"))
	for time: float in times:
		while Time.get_ticks_msec() - opened < time * 1000.0:
			_answer()
			_look()
			await process_frame
		await _shot(folder, "shot-%05.1f" % time)
	quit()

func _answer() -> void:
	var button: Variant = _view.get("accept")
	var up: bool = button is BaseButton and is_instance_valid(button) and button.is_visible_in_tree()
	var now := Time.get_ticks_msec() / 1000.0
	if not up:
		_box_since = -1.0
		return
	if _box_since < 0.0: _box_since = now
	elif now - _box_since >= _read:
		_box_since = -1.0
		button.pressed.emit()

func _look() -> void:
	var at := _arg("look", "").split(",")
	if at.size() != 2: return
	_view.following = -1
	_view.target = ELAdventureScene.world_position(float(at[0]), float(at[1]))
