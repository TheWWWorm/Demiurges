extends SceneTree
## The map before a chapter of the Allods campaign (ELAllodsIslandMap): every
## chapter's marks stand on the island and their places have names in both
## languages, the pointer finds a place, the island turns, the page's buttons
## stay clickable, and without the map's files, and in the second game's own
## campaigns, the world map is shown. Needs Etherlords II and Evil Islands.
##
##   godot --headless --path game --script ../tools/allods_island_map_check.gd
##   ... --picture=DIR    in a window: a picture of a turned island too
const Island := preload("res://src/allods/island_map.gd")

var checks := 0
var failures := 0

func _want(label: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	printerr("FAIL %s: got %s, expected %s" % [label, got, expected])

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var capture := ""
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--picture="): capture = word.trim_prefix("--picture=")
	var game: Node = load("res://scenes/duel.tscn").instantiate()
	game.demo = true
	root.add_child(game)
	await process_frame
	game._choose_game("el2")
	game.demo = false
	game._show_front_menu()
	var menu: ELFrontMenu = game.front_menu
	menu.use_edition("el2")
	menu.show_screen("campaigns")
	await process_frame
	if not ELAllodsCampaignCard.offered(menu):
		print("SKIP: the Allods campaign is not offered here")
		return quit(0)
	menu.select_campaign(ELAllodsCampaignProfile.CAMPAIGN, true)
	menu._confirm_campaign()
	await _the_ways(game, menu)
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://campaigns/allods/strings.json"))
	for key: String in ["AL_PLACE_GIPATH"] + Island.ZONES.values() + Island.HOUSES.values().map(func(house: Array) -> String: return house[1]):
		for language: String in ["en", "ru"]: _want(key + " in " + language, not str(words.get(key, {}).get(language, "")).is_empty())
	var chapters := ELAllodsCampaignProfile.chapters()
	for row in chapters.size():
		var id := str(chapters[row].id)
		menu.second.merge({"row": row, "index": row, "played": range(row)}, true)
		menu.show_screen("map")
		await process_frame
		var map: ELAllodsIslandMap = menu.labels.get("island")
		_want(id + " has the island's screen", map != null)
		_want(id + " has one map", menu.labels.has("map"), map == null)
		for button: String in ["GMA6Diff1", "GMA6Diff2", "GMA6Diff3", "GMA6Briefing", "GMA6Start"]: _want(id + " has " + button, menu.buttons.has(button))
		if map == null: continue
		_the_marks(id, map)
		await _the_words(id, menu, map)
		for frame in 3: await process_frame
		if map._arrow != null: _want(id + ": the arrow waits for the way", map._arrow.visible, map.arrived())
		map._time = 60.0
		await process_frame
		if map._arrow != null: _want(id + ": the arrow stands", map._arrow.visible)
		await _the_pointer(id, menu, map)
		await _the_sounds(id, menu, map)
	if not capture.is_empty():
		menu.labels.island.angle = 2.6
		menu.labels.island._turn()
		await create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(capture.path_join("turned.jpg"), 0.92)
	await _without_files(menu)
	print("ALLODS ISLAND MAP: %d checks, %d failures" % [checks, failures])
	print("OK" if failures == 0 else "FAILED")
	quit(1 if failures else 0)

## Every way to the page: a new campaign, the difficulty, the description and
## back, the save between two chapters, and the way back from it.
func _the_ways(game: Node, menu: ELFrontMenu) -> void:
	var shown := func(way: String) -> void:
		await process_frame
		_want(way + ": the island and not the world map", [menu.screen, menu.labels.get("island") is ELAllodsIslandMap, menu.labels.has("map"), menu.art.visible], ["map", true, false, false])
	await shown.call("New")
	_want("New opens the first chapter", str(menu.labels.island.chapter.id), str(ELAllodsCampaignProfile.chapters()[0].id))
	for level in 3:
		menu.buttons["GMA6Diff%d" % (level + 1)].pressed.emit()
		await shown.call("difficulty %d" % level)
	menu._open_legend("map")
	menu.go_back()
	await shown.call("back from the description")
	menu._open_legend("map")
	menu.buttons.CTOK.pressed.emit()
	await shown.call("OK on the description")
	var story := ELSecondCampaign.new_story(1)
	var rows := ELAllodsCampaignProfile.chapters().size()
	for row in range(1, rows):
		ELSecondCampaign.complete_chapter(story, {"heroes": []}, rows)
		_want("the story goes on", int(story.row), row)
		var file := "user://island-map-check.save"
		if not ELSecondCampaign.write(file, story):
			_want("the save is written", false)
			break
		game._show_campaign_map(ELSecondCampaign.read(file))
		DirAccess.remove_absolute(file)
		await shown.call("load before chapter %d" % row)
		_want("and its chapter", str(menu.labels.island.chapter.id), str(ELAllodsCampaignProfile.chapters()[row].id))
	menu.show_screen("campaigns")
	menu.select_campaign(ELAllodsCampaignProfile.CAMPAIGN, true)
	menu._confirm_campaign()

func _the_marks(id: String, map: ELAllodsIslandMap) -> void:
	var here: Dictionary = map.chapter.island
	if not here.has("at"):
		_want(id + ": no marks on the island", [here.keys(), map._arrow == null, map._dots.is_empty()], [["place"], true, true])
		_want(id + ": no piece of it is lit", map.places.any(func(place: Dictionary) -> bool: return place.zone and place.bright), false)
		_want(id + ": its place is named", map.overlay.texts.has(str(here.place)))
		_want(id + ": over the briefing", map._place_label.text, map.overlay.text(str(here.place)))
		_want(id + ": and Gipath is not", map._island_label.text, "")
		return
	_want(id + ": its place is named", map.overlay.texts.has(str(here.place)))
	for zone: String in here.zones: _want(id + ": zone " + zone, Island.ZONES.has(zone))
	var points: Array = [["the arrow", here.at]]
	for flag: Array in here.flags:
		points.append(["the %s banner" % flag[0], [flag[1], flag[2]]])
		_want(id + ": colour " + str(flag[0]), Island.FLAGS.has(flag[0]))
	for point: Array in here.route: points.append(["the way", point])
	for point: Array in points: _want("%s: %s at %s stands on the island" % [id, point[0], point[1]], map.on_island(Vector2(point[1][0], point[1][1])))
	if not here.route.is_empty(): _want(id + ": the way ends at the arrow", here.route[-1], here.at)

func _the_words(id: String, menu: ELFrontMenu, map: ELAllodsIslandMap) -> void:
	for window: Vector2 in [Vector2(1920, 1080), Vector2(1024, 768), Vector2(1280, 720), Vector2(2560, 1080), Vector2(1280, 800)]:
		var factor := minf(window.x / 1024.0, window.y / 768.0)
		map.arrange(window, (window - Vector2(1024, 768) * factor) * 0.5, factor)
		var inside := Rect2(-map._trim.position / factor, window / factor)
		var bar := Rect2(Island.BUTTON_BAR.position + Vector2(0, Island.BUTTONS_DOWN), Island.BUTTON_BAR.size)
		for box: Rect2 in map._boxes + map._turn_boxes:
			_want("%s at %s: %s in the window" % [id, window, box], inside.encloses(box.grow(4)))
			_want("%s at %s: %s clear of the buttons" % [id, window, box], not bar.intersects(box))
		_want("%s at %s: the briefing fits" % [id, window], map._story.position.y + map._story.get_minimum_size().y <= map._boxes[0].end.y + 1.0)
	menu._layout()
	await process_frame

func _the_pointer(id: String, menu: ELFrontMenu, map: ELAllodsIslandMap) -> void:
	var house := Island._body(map._pivot.get_node("ingm2base"))
	var middle := map.camera.unproject_position(house.global_transform * house.get_aabb().get_center())
	var found := map.place_at(middle)
	_want(id + ": the Village under the pointer", str(map.places[found].name) if found >= 0 else "", map.overlay.text("AL_PLACE_VILLAGE"))
	_want(id + ": nothing in the astral", map.place_at(Vector2(4, map.size.y * 0.5)), -1)
	map._hover(found)
	_want(id + ": its name is shown", map._island_label.text.ends_with(map.overlay.text("AL_PLACE_VILLAGE")))
	map._hover(-1)
	var before := map.angle
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = map._trim.position + map._turn_boxes[0].get_center() * map._trim.scale
	map._gui_input(press)
	for frame in 5: await process_frame
	_want(id + ": the arrow turns the island", map.angle != before)
	var release: InputEventMouseButton = press.duplicate()
	release.pressed = false
	map._gui_input(release)
	await process_frame
	before = map.angle
	await process_frame
	_want(id + ": and stops", map.angle, before)
	# What a click on the page's buttons meets first.
	for button: String in ["GMA6Start", "GMA6Briefing", "GMA6Diff1"]:
		var control: Control = menu.buttons[button]
		_want(id + ": %s lies over the map" % button, control.get_index() > map.get_index() and control.is_visible_in_tree())

## The narrator reads the briefing on the map; behind a mission all is still.
func _the_sounds(id: String, menu: ELFrontMenu, map: ELAllodsIslandMap) -> void:
	menu._open_briefing()
	_want(id + ": the briefing is read on the map", [menu.screen, menu.briefing.current().is_empty()], ["map", false])
	if map._voices.has("wind"): _want(id + ": the wind blows", map._voices.wind.stream_paused, false)
	menu.hide()
	await process_frame
	_want(id + ": nothing moves behind a mission", map.is_processing(), false)
	if map._voices.has("wind"): _want(id + ": nor blows", map._voices.wind.stream_paused)
	menu.show()
	await process_frame
	_want(id + ": and goes on", map.is_processing())

func _without_files(menu: ELFrontMenu) -> void:
	var figures: ELArchive = menu.labels.island.overlay.packs.EI.figures
	var kept: Variant = figures.entries.get("ingm109.fig")
	figures.entries.erase("ingm109.fig")
	menu.show_screen("map")
	await process_frame
	_want("without a piece of the island: the world map", [menu.labels.has("island"), menu.labels.has("map"), menu.art.visible], [false, true, true])
	figures.entries["ingm109.fig"] = kept
	menu.campaign_data = menu._campaign("Red")
	if menu.campaign_data == null: return
	menu.selected_campaign = "Red"
	menu.second.merge({"current": "Red", "row": 0, "index": 0, "played": []}, true)
	menu.show_screen("map")
	await process_frame
	_want("the second game's own campaign: the world map", [menu.labels.has("island"), menu.labels.has("map")], [false, true])
