extends SceneTree
## Checks of the battle panel's runner readout (ELLaneRunner in
## ELCombatGapPanel's "runner" slide): auto mode on opening, an arrow key
## taking control, the restart into auto mode after IDLE_RESTART seconds
## without a key, game over and the restart after it, the autopilot's
## dodging, the pause while hidden, and in a demo battle of each game the
## arrow keys going to the runner only while its readout is shown, and on
## each game's main menu the hidden full-screen run (ELLaneRunnerScreen):
## five clicks on empty background in a row open it (fewer, slower ones or
## a click on a button between do not), the keys and touches go to it and
## not to the menu, swipes and taps steer, and Esc or the X close it.
##
##   godot --headless --path game --script ../tools/lane_runner_check.gd
##
## The game logic is checked without art; the battle part needs the original
## games' files (user://profiles.json) and skips a game without them. With a
## windowed renderer, `-- --shots=<absolute folder>` saves frames of the
## battle screen (whole window and the readout alone). The panel slide is
## set without saving it (never with the arrows, which save the choice).

var failures: Array[String] = []
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.trim_prefix("--shots=")
	if DisplayServer.get_name() == "headless": shots = ""
	_logic()
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	for edition: String in ["el1", "el2"]:
		if paths is not Dictionary or not paths.has(edition):
			print("SKIP: no %s files configured (user://profiles.json)" % edition)
			continue
		await _battle(edition)
	if paths is Dictionary and (paths.has("el1") or paths.has("el2")): await _main_menu(paths)
	print("LANE RUNNER: %d failure(s)" % failures.size())
	if failures.is_empty(): await ELAudio.quiet_quit(self)
	else: quit(1)

func _runner() -> ELLaneRunner:
	var runner := ELLaneRunner.new()
	root.add_child(runner)
	return runner

## Steps `seconds` in 1/60 s frames; `clear` empties the road first each
## frame (so an idle player cannot lose), `no_fumbles` takes away the
## autopilot's planned slips.
func _play(runner: ELLaneRunner, seconds: float, clear := false, no_fumbles := false) -> void:
	for i in int(round(seconds * 60.0)):
		if clear:
			runner.obstacles.clear()
			runner.items.clear()
		if no_fumbles:
			for entry: Dictionary in runner.obstacles: entry.fumble = false
		runner.step(1.0 / 60.0)

func _logic() -> void:
	var runner := _runner()
	# Hidden: nothing moves and keys are not taken.
	runner.step(1.0)
	check(runner.distance == 0.0, "a hidden runner does not run")
	check(not runner.press(KEY_LEFT), "a hidden runner takes no arrow key")
	runner.set_active(true)
	check(runner.auto and runner.phase == ELLaneRunner.Phase.INTRO, "opening the readout starts a run in auto mode with the camera pan")
	var start_camera := runner.camera.position
	_play(runner, ELLaneRunner.INTRO_TIME * 0.5)
	check(runner.camera.position.distance_to(start_camera) > 1.0, "the opening camera pans")
	check(start_camera.z < 0.0, "the pan opens in front of the runner, the orc behind it")
	_play(runner, ELLaneRunner.INTRO_TIME * 0.6)
	check(runner.phase == ELLaneRunner.Phase.RUN, "the pan ends and the run goes on")
	check(runner.camera.position.z > 2.0 and runner.camera.position.y > 1.0, "the camera ends behind and above the runner")
	# The autopilot dodges: two minutes without its planned slips.
	var runs := runner.runs
	_play(runner, 120.0, false, true)
	check(runner.runs == runs and runner.phase != ELLaneRunner.Phase.OVER, "the autopilot runs two minutes without a hit (%.0f units)" % runner.distance)
	check(runner.auto, "the autopilot keeps auto mode")
	# A key takes control.
	var lane := runner.lane
	check(runner.press(KEY_LEFT if lane > -1 else KEY_RIGHT), "an arrow key is taken while shown")
	check(not runner.auto and runner.lane != lane, "an arrow key takes control and moves a lane")
	check(not runner.press(KEY_SPACE), "other keys are not taken")
	runner.press(KEY_UP)
	check(runner.jump_age >= 0.0, "Up jumps")
	_play(runner, 0.1)
	runner.press(KEY_DOWN)
	check(runner.jump_age < 0.0 and runner.ducking(), "Down in the air drops and ducks")
	# Ten idle seconds: a new run in auto mode.
	runs = runner.runs
	_play(runner, ELLaneRunner.IDLE_RESTART - 0.5, true)
	check(not runner.auto and runner.runs == runs, "under ten idle seconds the player keeps control")
	_play(runner, 0.6, true)
	check(runner.auto and runner.runs == runs + 1 and runner.phase == ELLaneRunner.Phase.INTRO, "ten idle seconds restart the run in auto mode")
	# Game over.
	_play(runner, ELLaneRunner.INTRO_TIME + 0.1, true)
	runner.press(KEY_RIGHT)
	_play(runner, 0.3, true)
	_block(runner)
	runner.step(1.0 / 60.0)
	check(runner.phase == ELLaneRunner.Phase.OVER, "a statue in the lane ends the run")
	var lit := 0
	var dark := 0
	for i in 60:
		runner.step(1.0 / 60.0)
		if runner.over_shown(): lit += 1
		else: dark += 1
	check(lit > 10 and dark > 10, "GAME OVER blinks (%d lit, %d dark frames of 60)" % [lit, dark])
	var distance := runner.distance
	_play(runner, 0.5)
	check(runner.distance == distance, "the road stops at game over")
	runs = runner.runs
	_play(runner, ELLaneRunner.OVER_TIME)
	check(runner.runs == runs + 1 and runner.auto and runner.phase == ELLaneRunner.Phase.INTRO, "after game over an idle player's run restarts in auto mode")
	_play(runner, ELLaneRunner.INTRO_TIME + 0.1, true)
	runner.press(KEY_LEFT)
	_play(runner, 0.3, true)
	_block(runner)
	runner.step(1.0 / 60.0)
	runner.press(KEY_UP)
	_play(runner, ELLaneRunner.OVER_TIME + 0.05)
	check(not runner.auto and runner.phase == ELLaneRunner.Phase.INTRO, "a key during game over restarts in the player's hands")
	# Low and high obstacles are passed by jumping and ducking.
	_play(runner, ELLaneRunner.INTRO_TIME + 0.1, true)
	runner.obstacles.clear()
	runner.obstacles.append({"ahead": runner.speed * 0.3, "lane": runner.lane, "kind": "low", "passed": false, "fumble": false, "node": null})
	runner.press(KEY_UP)
	_play(runner, 0.6)
	check(runner.phase == ELLaneRunner.Phase.RUN, "a jump clears a stone")
	runner.obstacles.clear()
	runner.obstacles.append({"ahead": runner.speed * 0.2, "lane": runner.lane, "kind": "high", "passed": false, "fumble": false, "node": null})
	runner.press(KEY_DOWN)
	_play(runner, 0.5)
	check(runner.phase == ELLaneRunner.Phase.RUN, "ducking passes an arch")
	# A long frame does not carry the runner through a statue.
	runner.speed = ELLaneRunner.MAX_SPEED
	runner.obstacles.clear()
	runner.obstacles.append({"ahead": 0.5, "lane": runner.lane, "kind": "block", "passed": false, "fumble": false, "node": null})
	runner.lane_x = runner.lane * ELLaneRunner.LANE_WIDTH
	runner.step(0.1)
	check(runner.phase == ELLaneRunner.Phase.OVER, "a statue passed within one long frame still ends the run")
	_play(runner, ELLaneRunner.OVER_TIME + 0.05)
	# Lands: one after another along the road.
	runner.restart(true, 2)
	_play(runner, ELLaneRunner.INTRO_TIME + 0.1, true)
	check(runner.zone() == 2, "a run starts in its land")
	runner.travel_to(ELLaneRunner.ZONE_LENGTH - 1.0)
	_play(runner, 0.5, true)
	check(runner.zone() == 3, "the road goes on into the next land")
	runner.travel_to(ELLaneRunner.ZONE_LENGTH * 2.0 - 1.0)
	_play(runner, 0.5, true)
	check(runner.zone() == 0, "after the last land the first comes again")
	check(ELLaneRunner.expand(["Tree_{8-10}", "Bush0{1-2}_1", "Rock"]) == ["Tree_8", "Tree_9", "Tree_10", "Bush01_1", "Bush02_1", "Rock"], "piece name runs expand")
	# Rows always leave a way through.
	var fair := true
	for i in 400:
		runner.obstacles.clear()
		runner._spawn_row(10.0)
		var blocked := 0
		for entry: Dictionary in runner.obstacles: if entry.kind == "block": blocked += 1
		fair = fair and blocked < 3
	check(fair, "no row blocks all three lanes")
	# Hidden again: paused.
	runner.set_active(false)
	distance = runner.distance
	runner.step(1.0)
	check(runner.distance == distance and runner.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "hiding the readout pauses the run and its rendering")
	runner.set_active(true, true)
	check(not runner.auto, "opening with an arrow key held starts in the player's hands")
	runner.queue_free()

func _block(runner: ELLaneRunner) -> void:
	runner.obstacles.append({"ahead": 0.1, "lane": runner.lane, "kind": "block", "passed": false, "fumble": false, "node": null})
	runner.lane_x = runner.lane * ELLaneRunner.LANE_WIDTH

func _key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _frames(count: int) -> void:
	for i in count: await process_frame

func _battle(edition: String) -> void:
	root.size = Vector2i(1920, 1080)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await process_frame
		return
	view._start(edition)
	await _frames(30)
	var panel: ELCombatGapPanel = view.gap_panel
	check(panel.is_visible_in_tree() and panel.roomy(), "%s: the readout panel is shown at 1920x1080" % edition)
	var before_slide := panel.slide
	panel.show_slide(0)
	await _frames(3)
	var runner: ELLaneRunner = view.lane_runner
	check(runner != null and not runner.active, "%s: the runner sleeps while another readout is shown" % edition)
	# Another slide: the arrows turn the camera as before.
	var yaw: float = view.camera_yaw
	_key(KEY_LEFT, true)
	await _frames(10)
	_key(KEY_LEFT, false)
	check(not is_equal_approx(view.camera_yaw, yaw), "%s: without the runner shown, Left still turns the camera" % edition)
	check(not runner.active and runner.distance == 0.0, "%s: the hidden runner did not take the key" % edition)
	# Its stop on the arrows.
	# (show_slide, not the arrows' step: a step saves the choice.)
	var stops: Array[int] = panel._stops()
	check(stops[stops.find(4) + 1] == ELCombatGapPanel.SLIDES.find("runner"), "%s: the panel's arrows reach the runner after the battle camera" % edition)
	panel.show_slide(ELCombatGapPanel.SLIDES.find("runner"))
	await _frames(3)
	runner = view.lane_runner
	check(runner.active and runner.auto, "%s: switching to the runner opens it in auto mode" % edition)
	check(runner._hero != null and runner._orc != null, "%s: the gibberling and the orc guard are built from the game's creatures" % edition)
	for _wait in 600:
		if not runner.building(): break
		await process_frame
	check(not runner.building(), "%s: the world is built over the first frames" % edition)
	print("%s: %d templates, %d scenery and wanderer places, built in %.1f ms spread over frames" % [edition, runner._templates.size(), runner._decor.size(), runner.build_usec / 1000.0])
	var lands_ok := true
	for z in ELLaneRunner.ZONES.size():
		var missing: Array = []
		for key: String in ["low", "high", "block", "pickup", "verge", "trees", "forest", "mountains", "creatures"]:
			if runner._zone_names(z, key).is_empty(): missing.append(key)
		var houses: Array = runner._zone_names(z, "houses")
		print("%s: %s land: %d verge, %d trees, %d houses, %d forest, %d mountain pieces, creatures %s, pickup %s%s" % [edition, ELLaneRunner.ZONES[z].id,
			runner._zone_names(z, "verge").size(), runner._zone_names(z, "trees").size(), houses.size(), runner._zone_names(z, "forest").size(),
			runner._zone_names(z, "mountains").size(), runner._zone_names(z, "creatures"), runner._zone_names(z, "pickup"), (" MISSING " + str(missing)) if not missing.is_empty() else ""])
		lands_ok = lands_ok and missing.is_empty()
	check(lands_ok, "%s: every land has its road pieces, scenery and creatures" % edition)
	var dressed := runner._decor.filter(func(slot): return slot.node != null).size()
	check(dressed >= runner._decor.size() * 0.8, "%s: the roadside is dressed (%d of %d places)" % [edition, dressed, runner._decor.size()])
	check(panel.content.get("runner", {}).get("texture") == runner.texture(), "%s: the panel shows the runner's picture" % edition)
	runner.restart(true)
	await _frames(3)
	await _shot(view, edition + "_1_intro")
	await _frames(25)
	await _shot(view, edition + "_2_pan")
	await _frames(90)
	await _shot(view, edition + "_3_auto")
	# A key takes control and does not turn the camera.
	yaw = view.camera_yaw
	_key(KEY_RIGHT, true)
	await _frames(10)
	_key(KEY_RIGHT, false)
	await process_frame
	check(not runner.auto, "%s: Right takes control of the runner" % edition)
	check(is_equal_approx(view.camera_yaw, yaw), "%s: while the runner is shown the arrows do not turn the camera" % edition)
	_key(KEY_UP, true)
	await _frames(6)
	_key(KEY_UP, false)
	await _shot(view, edition + "_4_jump")
	# Game over on screen.
	runner.obstacles.append({"ahead": 0.1, "lane": runner.lane, "kind": "block", "passed": false, "fumble": false, "art": runner._road_art("block", 0.1), "node": null})
	runner.jump_age = -1.0
	runner.lane_x = runner.lane * ELLaneRunner.LANE_WIDTH
	var lit := false
	for i in 40:
		await process_frame
		lit = lit or panel.content.get("runner", {}).get("over", false)
	check(runner.phase == ELLaneRunner.Phase.OVER and lit, "%s: a hit shows GAME OVER in the panel" % edition)
	while not panel.content.get("runner", {}).get("over", false): await process_frame
	await _frames(2)
	await _shot(view, edition + "_5_game_over")
	# Each land, a little into it, and the edge between two.
	for z in ELLaneRunner.ZONES.size():
		runner.restart(true, z)
		runner.phase = ELLaneRunner.Phase.RUN
		runner.phase_age = 5.0
		runner.travel_to(60.0)
		while runner.building(): await process_frame
		await _frames(8)
		print("%s: %s draw calls %d, objects %d" % [edition, ELLaneRunner.ZONES[z].id,
			runner.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			runner.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)])
		await _shot(view, "%s_6_land_%d_%s" % [edition, z, ELLaneRunner.ZONES[z].id])
	runner.restart(true, 0)
	runner.phase = ELLaneRunner.Phase.RUN
	runner.phase_age = 5.0
	runner.travel_to(ELLaneRunner.ZONE_LENGTH - 14.0)
	while runner.building(): await process_frame
	await _frames(8)
	await _shot(view, edition + "_7_edge")
	# Looking back at the start: land behind the runner too.
	runner.restart(true, 1)
	await _frames(4)
	await _shot(view, edition + "_8_back")
	# A menu over the battle: the keys are the game's again.
	if view.esc_menu != null:
		view.esc_menu.visible = true
		check(not view._runner_takes_keys(), "%s: with the menu open the runner takes no keys" % edition)
		view.esc_menu.visible = false
	panel.show_slide(before_slide)
	await _frames(3)
	check(not runner.active, "%s: leaving the slide pauses the runner" % edition)
	view.queue_free()
	await _frames(3)

func _shot(view: Node, name: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(shots.path_join(name + ".png"))
	var panel: ELCombatGapPanel = view.gap_panel
	var rect: Rect2 = panel.get_global_transform_with_canvas() * panel.watch_rect()
	var scale: Vector2 = root.get_final_transform().get_scale()
	var region := Rect2i((rect.position * scale).floor(), (rect.size * scale).ceil()).grow(6).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x > 0 and region.size.y > 0: image.get_region(region).save_png(shots.path_join(name + "_panel.png"))

## Main menu --------------------------------------------------------------

func _mouse(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _touch(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = down
	event.position = at
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _click(at: Vector2) -> void:
	_mouse(at, true)
	_mouse(at, false)

## Window points where the pointer is over the menu itself (empty
## background), and one over a button.
func _spots(menu: ELFrontMenu) -> Dictionary:
	var empty: Array = []
	var button := Vector2(-1, -1)
	var control: BaseButton = null
	var size := Vector2(root.size)
	for row in range(1, 12):
		for column in range(1, 16):
			var at := Vector2(size.x * column / 16.0, size.y * row / 12.0)
			_move(at)
			var hovered := root.gui_get_hovered_control()
			if hovered == menu: empty.append(at)
			elif hovered is BaseButton and button.x < 0:
				button = at
				control = hovered
	return {"empty": empty, "button": button, "control": control}

func _main_menu(paths: Dictionary) -> void:
	root.size = Vector2i(1920, 1080)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	for i in 150:
		await create_timer(0.1).timeout
		if view.front_menu != null and view.front_menu.is_visible_in_tree(): break
	if view.front_menu == null: view._show_front_menu()
	await create_timer(0.5).timeout
	for edition: String in ["el1", "el2"]:
		if not paths.has(edition): continue
		var menu: ELFrontMenu = view.front_menu
		if menu == null:
			check(false, "%s: the main menu is shown" % edition)
			continue
		if menu.edition != edition:
			menu._choice.selected.emit(edition)
			await create_timer(1.5).timeout
			menu = view.front_menu
		if menu == null or menu.edition != edition or menu.screen != "main":
			print("SKIP: %s main menu not shown" % edition)
			continue
		await _menu_runner(view, menu, edition)
	view.queue_free()
	await _frames(3)

func _menu_runner(view: Node, menu: ELFrontMenu, edition: String) -> void:
	var spots := _spots(menu)
	var empty: Array = spots.empty
	check(empty.size() >= 5, "%s: the main menu has empty background to click (%d spots)" % [edition, empty.size()])
	if empty.size() < 5: return
	# Four clicks are not enough.
	for i in 4:
		_click(empty[(i * 7) % empty.size()])
		await process_frame
	check(menu.runner_screen == null, "%s: four clicks on the background open nothing" % edition)
	# A pause longer than SECRET_GAP starts the count again.
	await create_timer(ELFrontMenu.SECRET_GAP + 0.2).timeout
	_click(empty[0])
	await process_frame
	check(menu.runner_screen == null, "%s: a fifth click after a pause opens nothing" % edition)
	await create_timer(ELFrontMenu.SECRET_GAP + 0.2).timeout
	# A click on a button between breaks the row. The menu's buttons act on
	# the press, so this one is disabled for it: it still takes the click.
	if spots.button.x >= 0:
		var pressed: BaseButton = spots.control
		var was := pressed.disabled
		pressed.disabled = true
		for i in 4:
			_click(empty[i])
			await process_frame
		_click(spots.button)
		await process_frame
		pressed.disabled = was
		_click(empty[5 % empty.size()])
		await process_frame
		check(menu.runner_screen == null and menu.screen == "main", "%s: a press on a button between the clicks breaks the row" % edition)
		await create_timer(ELFrontMenu.SECRET_GAP + 0.2).timeout
	else:
		print("SKIP: %s: no menu button found to press" % edition)
	# Five in a row, anywhere on the background.
	for i in 5:
		_click(empty[(i * 5 + 3) % empty.size()])
		await process_frame
	var screen: ELLaneRunnerScreen = menu.runner_screen
	check(screen != null and screen.runner.active and screen.runner.auto, "%s: five clicks in a row open the full-screen run in auto mode" % edition)
	if screen == null: return
	check(screen.runner.built and screen.runner._hero != null and screen.runner._orc != null, "%s: the full-screen run has the gibberling and the orc guard" % edition)
	var menu_music: AudioStream = menu._audio.stream if menu._audio != null else null
	check(screen.audio != null and menu._audio != null and menu._audio.stream_paused, "%s: the full-screen run owns its audio and pauses menu music" % edition)
	menu.sync_music()
	check(menu._audio.stream_paused, "%s: syncing the menu cannot resume music over the run" % edition)
	for _wait in 900:
		if not screen.runner.building(): break
		await process_frame
	await _frames(4)
	await _full_shot(edition + "_menu_1_intro")
	await create_timer(1.6).timeout
	await _full_shot(edition + "_menu_2_auto")
	# Keys go to the run, not to the menu.
	_key(KEY_LEFT, true)
	_key(KEY_LEFT, false)
	await process_frame
	check(not screen.runner.auto, "%s: an arrow key takes control of the full-screen run" % edition)
	check(menu.screen == "main", "%s: the menu does not see keys while the run is open" % edition)
	# Clicks on the menu's background no longer count while it is open.
	for i in 5:
		_click(empty[i])
	await process_frame
	check(menu.runner_screen == screen and menu._secret_count == 0, "%s: clicks under the open run do not reach the menu" % edition)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _frames(2)
	check(menu.runner_screen == null and not is_instance_valid(screen), "%s: Esc closes the full-screen run" % edition)
	check(menu._audio.stream == menu_music and not menu._audio.stream_paused, "%s: closing resumes the same menu music stream" % edition)
	check(menu.screen == "main" and menu.is_visible_in_tree(), "%s: the main menu is as it was after Esc (Esc did not step back)" % edition)
	# Touch: swipes and taps steer, the X closes.
	screen = menu.open_runner()
	screen.show_close = true
	await _frames(3)
	var size := Vector2(root.size)
	var middle := size * 0.5
	var runner := screen.runner
	_touch(middle, true)
	_touch(middle + Vector2(size.y * 0.2, 0), false)
	await process_frame
	check(runner.lane == 1 and not runner.auto, "%s: a swipe right moves a lane right and takes control" % edition)
	_touch(middle, true)
	_touch(middle - Vector2(0, size.y * 0.2), false)
	await process_frame
	check(runner.jump_age >= 0.0, "%s: a swipe up jumps" % edition)
	_touch(middle, true)
	_touch(middle + Vector2(0, size.y * 0.2), false)
	await process_frame
	check(runner.ducking(), "%s: a swipe down ducks" % edition)
	_touch(Vector2(size.x * 0.1, size.y * 0.6), true)
	_touch(Vector2(size.x * 0.1, size.y * 0.6), false)
	await process_frame
	check(runner.lane == 0, "%s: a tap in the left third moves a lane left" % edition)
	await _frames(20)
	await _full_shot(edition + "_menu_3_touch_close")
	# Game over, full screen (once the opening pan is over: hits count from then).
	while runner.phase != ELLaneRunner.Phase.RUN: await process_frame
	runner.obstacles.append({"ahead": 0.1, "lane": runner.lane, "kind": "block", "passed": false, "fumble": false, "art": runner._road_art("block", 0.1), "node": null})
	runner.jump_age = -1.0
	runner.duck_age = -1.0
	runner.lane_x = runner.lane * ELLaneRunner.LANE_WIDTH
	await _frames(3)
	check(runner.phase == ELLaneRunner.Phase.OVER, "%s: a hit ends the full-screen run" % edition)
	while not runner.over_shown(): await process_frame
	await _frames(2)
	await _full_shot(edition + "_menu_4_game_over")
	# The X, tapped (its emulated click must not reach the menu under it).
	var x := screen.close_rect().get_center()
	_touch(x, true)
	_mouse(x, true)
	_touch(x, false)
	_mouse(x, false)
	await _frames(2)
	check(menu.runner_screen == null and not is_instance_valid(screen), "%s: the X closes the full-screen run" % edition)
	check(menu.screen == "main" and menu.is_visible_in_tree(), "%s: the main menu is as it was after the X" % edition)

func _full_shot(name: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))
