extends SceneTree
## Player reports #434 and #436 (adventure maps).
## - #434: the right button held to turn the camera, a dialogue (or a fade,
##   a message box, the menu) opens over the map, the button is let go while
##   it is up; once it closes, moving the pointer must not turn the view.
##   Also when the release never reached the map at all (a window over it
##   took it, or the game lost focus): a move with the button up ends the
##   drag. Second game and first game.
## - #436 (#342 again): with the option "Screen edges turn the camera
##   (Etherlords II)" on, real pointer moves to a side edge turn the view and
##   leave it on the walking hero, a click there keeps the hero followed, the
##   top and bottom edges do nothing, and the option survives a save and load
##   of the settings. Off (the default) the edges pan, as before.
##
##   godot --headless --path game --script ../tools/issue_434_436_check.gd
##
## It needs the games' files (user://profiles.json); a missing game is
## skipped. Saves the maps write are put back as they were.
var failures := 0
var _at := Vector2.ZERO
var _held := false

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

## `at` (viewport units) in window pixels, as input events carry it.
func window(at: Vector2) -> Vector2:
	return root.get_final_transform() * at

## The pointer to `at`; the event carries the right button as held or not
## (`mask` -1), or the given mask.
func move(at: Vector2, mask := -1) -> void:
	var event := InputEventMouseMotion.new()
	event.position = window(at)
	event.global_position = event.position
	event.relative = window(at) - window(_at)
	event.button_mask = (MOUSE_BUTTON_MASK_RIGHT if _held else 0) if mask < 0 else mask
	_at = at
	Input.parse_input_event(event)
	await frames(2)

func right(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.position = window(_at)
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
	_held = pressed
	Input.parse_input_event(event)
	await frames(2)

func left_click(at: Vector2) -> void:
	_at = at
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = window(at)
		event.global_position = event.position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(event)
		await frames(1)
	await frames(1)

## Right press in the middle of the map and a drag past the threshold: the
## view turns.
func start_drag(map: ELAdventureView, what: String) -> bool:
	var middle := root.get_visible_rect().size * 0.5
	await move(middle)
	await right(true)
	await move(middle + Vector2(30, 0))
	var yaw := map.yaw
	await move(middle + Vector2(60, 0))
	var ok := map.dragging and map.yaw != yaw
	check(ok, "%s: the right button held over the map turns the view" % what)
	return ok

## After the window closed: moves of the pointer with the button up leave
## the view alone.
func view_still(map: ELAdventureView, what: String) -> void:
	# A speaker's box lowers the camera and puts it back once it closes.
	for i in 300:
		if map.view_goal.x < 0 and map.yaw_goal == INF: break
		await process_frame
	var yaw := map.yaw
	var pitch := map.pitch
	for step in 3: await move(_at + Vector2(-40, 15))
	check(not map.dragging and map.yaw == yaw and map.pitch == pitch, "%s: after it closes the view no longer turns with the pointer (dragging=%s, yaw %+.4f, pitch %+.4f)" % [what, map.dragging, map.yaw - yaw, map.pitch - pitch])

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	current_scene = view
	await frames(3)
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	var rotate_before: Variant = view.settings.values.get("edge_rotate", false)
	if view.profiles.has("el2"): await _second(view)
	else: print("SKIP: no second-game files configured (user://profiles.json)")
	if view.profiles.has("el1"): await _first(view)
	else: print("SKIP: no first-game files configured (user://profiles.json)")
	view.settings.values.edge_rotate = rotate_before
	view.queue_free()
	await frames(2)
	print("ISSUES 434/436: %d failure(s)" % failures)
	quit(int(failures > 0))

func _open_el2(view: Node) -> ELAdventureView:
	var campaign := ELCampaign.new()
	campaign.load_campaign(view.profiles.el2, "Black")
	var row: Dictionary = campaign.scenarios[2].duplicate()
	row.campaign = "Black"
	var progress := ELSecondCampaign.for_chapter(view.profiles.el2, "Black", row, 3)
	if not progress.is_empty(): row[ELSecondCampaign.KEY] = progress
	await view._begin_campaign("el2", row, 3)
	var map: ELAdventureView = view.campaign_view
	if map == null: return null
	for i in 1500:
		await process_frame
		if not map.director.dialogue.is_empty(): map.director.acknowledge("OK")
		if map.building_message != null: map.building_message.closed.emit()
		if map._mission_fade == null and map.director.dialogue.is_empty() and i > 200 and map.director.can_move(): break
	return map

## A script box from the director, as a scenario shows one.
func _open_box(map: ELAdventureView, box: String) -> void:
	map.director.boxes.append({"speaker": map.state.main_hero, "text": "Check", "question": false, "hook": false, "box": box})
	map.director._show_box()
	await frames(4)

func _close_box(map: ELAdventureView) -> void:
	map.director.acknowledge("OK")
	await frames(4)

func _second(view: Node) -> void:
	var saves := _backup(ELSaveSlots.folder("el2"))
	var map := await _open_el2(view)
	check(map != null and map.second_hud != null, "el2: the Synthets' third chapter opens")
	if map == null or map.second_hud == null:
		_restore(ELSaveSlots.folder("el2"), saves)
		return
	map.state.camera_locked = false
	map._mouse_inside = true
	# #434 as reported: a character speaks while the button is held, and it
	# is let go before the box closes.
	for box: String in ["text", "message"]:
		var what := "#434 el2 %s box" % box
		if not await start_drag(map, what): continue
		await _open_box(map, box)
		check(not map.director.dialogue.is_empty(), "%s: the box is open" % what)
		await move(_at + Vector2(20, 0))
		await right(false)
		await _close_box(map)
		await view_still(map, what)
	# Let go during the map's fade from black.
	if await start_drag(map, "#434 el2 fade"):
		map._fade_in_mission(0.3)
		await right(false)
		await create_timer(0.5).timeout
		await view_still(map, "#434 el2 fade")
	# The Escape menu.
	if await start_drag(map, "#434 el2 menu"):
		map.open_options()
		await frames(2)
		await right(false)
		map.close_options()
		await frames(2)
		await view_still(map, "#434 el2 menu")
	# The release never came (a window over the map took it, or the game lost
	# focus): the next move with the button up ends the drag.
	if await start_drag(map, "#434 el2 lost release"):
		_held = false
		await view_still(map, "#434 el2 lost release")
		# The system's button state up again for the rest.
		await right(false)
	await _edge_turn(view, map)
	view._leave_campaign()
	await frames(4)
	_restore(ELSaveSlots.folder("el2"), saves)

## #436: the original edge turn, driven by pointer moves through the map's
## own input handlers.
func _edge_turn(view: Node, map: ELAdventureView) -> void:
	var settings: ELSettings = view.settings
	check(map.settings == settings, "#436: the map reads the Options' own settings")
	var size := root.get_visible_rect().size
	var middle := size * 0.5
	map.edge_enabled = true
	map._mouse_inside = true
	var hero := map._hero_id()
	# Off (the default): the edges pan, as before.
	settings.values.edge_rotate = false
	map._centre_hero()
	await move(middle, 0)
	await move(Vector2(size.x - 1, middle.y), 0)
	await create_timer(0.3).timeout
	check(map.edge_direction() == Vector2i(1, 0) and map.following < 0, "#436: with the option off the right edge pans away from the hero, as before")
	await move(middle, 0)
	# On: a side edge turns the view and keeps the hero.
	settings.values.edge_rotate = true
	map._centre_hero()
	await frames(2)
	var yaw := map.yaw
	await move(Vector2(size.x - 1, middle.y), 0)
	await create_timer(0.3).timeout
	check(map.edge_direction() == Vector2i(1, 0) and map.yaw != yaw and map.following == hero and map._edge_pan == Vector2.ZERO,
		"#436: with the option on the right edge turns the view and the camera stays on the hero (following=%d, hero=%d)" % [map.following, hero])
	# A click at the edge: no pan holds the view away from the hero.
	var point := Vector2(size.x - 2, middle.y)
	await left_click(point)
	await move(point, 0)
	await create_timer(0.3).timeout
	check(map._edge_pan == Vector2.ZERO and not map._panning_view(), "#436: a click at the side edge starts no pan, so a move order keeps the hero in view")
	map._centre_hero()
	for edge: Vector2 in [Vector2(middle.x, 0), Vector2(middle.x, size.y - 1)]:
		var target := map.target
		await move(edge, 0)
		await create_timer(0.3).timeout
		check(map.edge_direction() == Vector2i.ZERO and map.following == hero, "#436: with the option on the %s edge does nothing" % ("top" if edge.y == 0 else "bottom"))
	await move(middle, 0)
	# The option survives saving and loading the settings.
	var path := "user://issue_436_settings.json"
	settings.save_file(path)
	var loaded := ELSettings.new()
	loaded.load_file(path)
	check(bool(loaded.values.get("edge_rotate", false)), "#436: the option is kept in the settings file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _first(view: Node) -> void:
	var saves := _backup(ELSaveSlots.folder("el1"))
	var row := {}
	var campaign := ELCampaign.new()
	if campaign.load_campaign(view.profiles.el1, "Good"):
		for scenario: Dictionary in campaign.scenarios:
			if str(scenario.get("file_name", "")).to_lower() == "mission21":
				row = scenario.duplicate()
				row.campaign = "Good"
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	await frames(30)
	check(map != null and map.hud != null, "el1: the first game's map opens")
	if map == null or map.hud == null:
		_restore(ELSaveSlots.folder("el1"), saves)
		return
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	for i in 600:
		await process_frame
		if map._mission_fade == null and i > 30: break
	map.state.camera_locked = false
	# Let go during a fade over the map.
	if await start_drag(map, "#434 el1 fade"):
		map._fade_in_mission(0.3)
		await right(false)
		await create_timer(0.5).timeout
		await view_still(map, "#434 el1 fade")
	if await start_drag(map, "#434 el1 lost release"):
		_held = false
		await view_still(map, "#434 el1 lost release")
		await right(false)
	view._leave_campaign()
	await frames(4)
	_restore(ELSaveSlots.folder("el1"), saves)

func _backup(folder: String) -> Dictionary:
	var kept := {}
	if not DirAccess.dir_exists_absolute(folder): return kept
	for file in DirAccess.get_files_at(folder): kept[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return kept

func _restore(folder: String, kept: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file in DirAccess.get_files_at(folder):
		if not kept.has(file): DirAccess.remove_absolute(folder.path_join(file))
	for file: String in kept:
		var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if out != null: out.store_buffer(kept[file])
