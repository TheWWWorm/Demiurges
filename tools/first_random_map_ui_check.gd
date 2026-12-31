extends SceneTree
## Setup-screen checks using synthetic first-game content. Pass
## -- --el1=/path/to/Etherlords to check the installed mission selection too.
## godot --headless --path game --script ../tools/first_random_map_ui_check.gd
## Use an isolated XDG_DATA_HOME: this checks the remembered setup on launch.

const Fixture := preload("first_random_map_fixture.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: " + message)

func _frames(count := 4) -> void:
	for i in count: await process_frame

func _preview_cells() -> void:
	var map := ELAdventureMap.new()
	map.profile = Fixture.profile()
	map.width = 5
	map.height = 5
	map.terrain.resize(36)
	map.terrain[35] = ELTileSet.OPEN_WATER_KIND
	map.roads.resize(25)
	map.profile.tables.TerrObj["Bend"] = {"TileSize": [3, 2], "Substrate1": [0, 1, 1], "Substrate2": [0, 0, 1]}
	map.objects.append({"group": "terrain_objects", "name": "Bend", "x": 1, "y": 1, "rotation": 4})
	var overview := ELFirstRandomMapScreen._overview(map)
	var image: Image = overview.image
	var open := image.get_pixel(4, 10)
	check(overview.cover == roundi(300.0 / 24.0), "cover counts solid cells and excludes the wet corner")
	check(image.get_pixel(4, 7) == open, "the gap in a rotated prop stays open")
	for pixel: Vector2i in [Vector2i(4, 4), Vector2i(7, 4), Vector2i(7, 7)]:
		check(image.get_pixelv(pixel).v < open.v, "the rotated footprint shades cell center %s" % pixel)

func _run() -> void:
	_preview_cells()
	root.gui_embed_subwindows = true
	root.size = Vector2i(1000, 740)
	var profile: ELProfile = Fixture.profile()
	for language: String in ELRemakeText.LANGUAGES:
		OS.set_environment("DEMIURGES_LANGUAGE", language)
		ELRemakeText.use(profile)
		for scale: Vector2i in [Vector2i.ZERO, Vector2i(1440, 900)]:
			await _first_open_bounds(profile, language, scale)
		root.content_scale_size = Vector2i.ZERO
		root.size = Vector2i(1000, 740)
		var screen := ELFirstRandomMapScreen.new()
		root.add_child(screen)
		screen.build(profile, 2, {"duel_ai": 2, "world_ai": 2}, true)
		screen.configuration = ELFirstRandomMap.defaults()
		screen.configuration.merge({"seed": "ui-check-" + language, "size": 64, "players": 2}, true)
		screen._sync_fields()
		screen.popup_centered_clamped(Vector2i(920, 680), 0.94)
		await _frames()
		check(ELFirstRandomMap.normalize(screen.options()) == screen.configuration, language + ": fields reproduce the recipe")
		var weekly := screen.find_child("WeeklyEvents", true, false) as CheckBox
		check(weekly != null and weekly.button_pressed and screen.weekly_events, language + ": random mission shows the inherited weekly-events preference")
		if weekly != null:
			weekly.button_pressed = false
			check(not screen.weekly_events and ELFirstRandomMap.normalize(screen.options()) == screen.configuration, language + ": weekly-events choice changes the mission without changing its map recipe")
		check(screen._presets.item_count >= 4, language + ": usable preset choices")
		for index in range(1, screen._presets.item_count):
			screen._preset_selected(index)
			check(not ELFirstRandomMap.normalize(screen.options()).is_empty(), language + ": preset %d normalizes" % index)
		check(screen._seed.text == "ui-check-" + language, language + ": presets retain the chosen seed")
		# A player can choose a preset midway through replacing the seed.
		# Rejection at Generate must still leave the form editable.
		for blank: String in ["", "   "]:
			screen._seed.text = blank
			screen._seed.text_changed.emit(blank)
			var revision := screen._revision
			screen._preset_selected(1)
			check(screen._seed.text == blank and screen._revision > revision and not screen._syncing,
				language + ": a preset accepts an unfinished seed without freezing the form")
			var invalid: bool = await screen.generate_preview()
			check(not invalid and screen.preview_map == null and not screen._busy, language + ": a blank seed cannot generate a map")
			revision = screen._revision
			screen._seed.text = "replacement"
			screen._seed.text_changed.emit(screen._seed.text)
			check(screen._revision > revision and not ELFirstRandomMap.normalize(screen.options()).is_empty(),
				language + ": editing resumes after a rejected seed")
			check(screen._presets.selected == 0 and screen._description.text == screen._t(ELFirstRandomMapScreen.CUSTOM_DESCRIPTION),
				language + ": a custom map drops the preset description")
		screen.configuration = ELFirstRandomMap.defaults()
		screen.configuration.merge({"seed": "ui-check-" + language, "size": 64, "players": 2, "faction": "Blue", "layout": "archipelago", "naval": true, "water": "normal", "coast": "rugged"}, true)
		screen._sync_fields()
		var before := screen.options()
		screen.copy_setup()
		var code := screen._code.text
		check(code.begins_with(ELFirstRandomMapScreen.CODE_PREFIX), language + ": copy produces versioned setup code")
		screen._seed.text = "changed"
		screen._code.text = code
		screen.load_setup()
		check(screen.options() == before, language + ": setup code round-trips all settings")
		check(screen.options().naval == true and screen.options().water == "normal" and screen.options().coast == "rugged", language + ": naval and coastal controls survive sharing")
		screen._code.text = "not a configuration"
		screen.load_setup()
		check(screen.options() == before, language + ": bad setup leaves fields untouched")
		var mission := ELFirstRandomMap.defaults()
		mission.scenario = ELRestoredMissions.EVIL_DALE
		screen._code.text = ELFirstRandomMapScreen.CODE_PREFIX + Marshalls.utf8_to_base64(JSON.stringify(mission))
		screen.load_setup()
		check(screen.options() == before and not screen.configuration.has("scenario"),
			language + ": restored mission rules cannot be silently lost on import")
		for version: int in range(1, ELFirstRandomMap.VERSION):
			var legacy := ELFirstRandomMap.defaults(version)
			legacy.seed = "old-shape-recipe"
			var prefix := "EL1R%d:" % version
			screen._code.text = prefix + Marshalls.utf8_to_base64(JSON.stringify(legacy))
			screen.load_setup()
			check(screen.options() == legacy, language + ": loading an old code preserves its exact generator version and recipe")
			screen.copy_setup()
			check(screen._code.text.begins_with(prefix), language + ": unchanged legacy recipes retain their sharing prefix")
		screen._seed.text = "edited-old-shape"
		screen._changed()
		check(int(screen.options().version) == ELFirstRandomMap.VERSION and screen.options().has("naval"), language + ": editing a legacy recipe explicitly moves it to the current version")
		screen._code.text = code
		screen.load_setup()
		var built: bool = await screen.generate_preview()
		check(built and screen.preview_map != null and screen._preview.texture != null, language + ": real generated preview is available")
		if built:
			check(screen.preview_map.players.size() == 2, language + ": preview matches player count")
			check(ELFirstRandomMap.configuration(screen.preview_map) == before, language + ": preview matches exact recipe")
			var summary := screen._summary.text.split("\n")
			var budget := int(screen.report.wilderness_travel_ap)
			check(summary.size() == 3 and summary[1].contains(str(budget)) and summary[2].contains("%"),
				language + ": preview reports the actual land travel limit and scenery cover")
			var sync := ELFirstRandomMap.new().generate(profile, before)
			var replay := ELFirstRandomMap.new().generate_reused(profile, before)
			var fingerprint := ELFirstRandomMapV2.content_hash(screen.preview_map)
			check(screen.preview_map.profile == profile and ELFirstRandomMapV2.content_hash(sync) == fingerprint,
				language + ": the background preview reproduces the regular generator on the mounted profile")
			check(replay != screen.preview_map and ELFirstRandomMapV2.content_hash(replay) == fingerprint,
				language + ": starting a preview gets an independent copy of the same world")
			replay.terrain[0] ^= 1
			replay.relief.append(1)
			if replay.has_meta("wilderness_detail"):
				var detail: PackedByteArray = replay.get_meta("wilderness_detail")
				detail.append(1)
			var cached := ELFirstRandomMap.new().generate_reused(profile, before)
			check(ELFirstRandomMapV2.content_hash(screen.preview_map) == fingerprint and ELFirstRandomMapV2.content_hash(cached) == fingerprint,
				language + ": changing terrain buffers in one copy leaves the preview and cache untouched")
			_check_cached_join(profile, before, cached, language)
		# Keep the narrow supported game window usable in every language.
		root.size = Vector2i(800, 600)
		screen.size = Vector2i(740, 550)
		await _frames()
		check(screen.size.x <= 800 and screen.size.y <= 600, language + ": dialog fits the minimum game window")
		var bounds := Rect2(Vector2.ZERO, Vector2(screen.size))
		for button: Button in [screen._generate, screen._play]:
			check(bounds.encloses(button.get_global_rect()), language + ": action remains inside dialog: " + button.name)
		check(screen._preview.size.x > 100 and screen._preview.size.y > 100, language + ": map preview remains useful at 800 by 600")
		screen._seed.text = "new seed"
		screen._seed.text_changed.emit(screen._seed.text)
		check(screen.preview_map == null, language + ": changed settings invalidate the old preview")
		check(screen._summary.tooltip_text.is_empty(), language + ": the tooltip drops stale map statistics")
		await _cancel_waiting_preview(screen, before.seed, language)
		screen._seed.text = before.seed
		screen._seed.text_changed.emit(screen._seed.text)
		var captured: Array = []
		screen.requested.connect(func(config: Dictionary, level: int, ai: Dictionary): captured.append([config, level, ai]))
		screen._start()
		screen.hide()
		await _frames()
		check(captured.is_empty() and screen.preview_map == null, language + ": closing during queued generation cancels launch")
		screen.popup_centered_clamped(Vector2i(740, 550), 0.94)
		await screen._start()
		check(captured.size() == 1, language + ": start emits one game request")
		if not captured.is_empty():
			check(captured[0][0] == before and captured[0][1] == 2 and captured[0][2].world_ai == 2, language + ": launch carries the checked map and AI options")
		check(not screen.visible, language + ": setup closes after launching")
		screen.queue_free()
		await _frames()
		root.size = Vector2i(1000, 740)
	OS.unset_environment("DEMIURGES_LANGUAGE")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--el1="): await _installed_entry(argument.trim_prefix("--el1="))
	ELRemakeText.release()
	print("FIRST RANDOM MAP UI: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _ask_for_map(profile: ELProfile, settings: Dictionary, result: Array) -> void:
	var map := await ELFirstRandomMap.new().generate_async(profile, settings)
	result.append(map)

func _cancel_waiting_preview(screen: ELFirstRandomMapScreen, cached_seed: String, language: String) -> void:
	# Another job owns the worker. Editing or closing after the preview
	# has queued must not start a build when that worker becomes free.
	var generation := screen.profile.generation
	for action: String in ["edit", "close"]:
		screen._seed.text = "queued-" + action
		screen._seed.text_changed.emit(screen._seed.text)
		var pending := ELFirstRandomMap.Build.new()
		ELFirstRandomMap.Build.active[generation] = pending
		screen.generate_preview()
		await _frames(2)
		check(screen._busy, language + ": the preview is waiting for its turn")
		if action == "edit":
			screen._seed.text = cached_seed
			screen._seed.text_changed.emit(screen._seed.text)
			screen.generate_preview()
			await _frames(2)
			check(not screen._busy and screen.preview_map != null, language + ": a cached replacement can open immediately")
		else: screen.hide()
		var current := screen.preview_map
		ELFirstRandomMap.Build.active.erase(generation)
		pending.finished.emit()
		pending.free()
		check(not ELFirstRandomMap.Build.active.has(generation) and not screen._busy and screen.preview_map == current,
			language + ": " + action + " discards the queued preview without starting another build")
		if ELFirstRandomMap.Build.active.has(generation): await ELFirstRandomMap.Build.active[generation].finished
		if not screen.visible: screen.popup_centered_clamped(Vector2i(740, 550), 0.94)

func _check_cached_join(profile: ELProfile, settings: Dictionary, cached: ELAdventureMap, language: String) -> void:
	# Another map is still generating after closing its dialog. Hold
	# the worker's completion signal until the cached request returns.
	var pending := ELFirstRandomMap.Build.new()
	ELFirstRandomMap.Build.active[profile.generation] = pending
	var result := []
	_ask_for_map(profile, settings, result)
	var immediate := not result.is_empty()
	ELFirstRandomMap.Build.active.erase(profile.generation)
	pending.finished.emit()
	pending.free()
	check(immediate and result.size() == 1 and result[0] != cached and ELFirstRandomMap.network_hash(result[0]) == ELFirstRandomMap.network_hash(cached),
		language + ": a cached join need not wait for a different map")

func _first_open_bounds(profile: ELProfile, language: String, scale: Vector2i) -> void:
	root.size = Vector2i(800, 600)
	root.content_scale_size = scale
	await _frames()
	var screen := ELFirstRandomMapScreen.new()
	root.add_child(screen)
	screen.build(profile, 2, {"duel_ai": 2, "world_ai": 2})
	screen.popup_centered_clamped(Vector2i(920, 680), 0.94)
	# This is the first opening: no assignment to screen.size is allowed
	# before these assertions, which catch transient autowrap minimum sizes.
	await _frames(8)
	var label := "%s first opening, content scale%s" % [language, scale]
	var viewport := root.get_visible_rect()
	var popup := Rect2(Vector2(screen.position), Vector2(screen.size))
	check(screen.visible and viewport.encloses(popup), label + ": the entire dialog is on screen (popup=%s, viewport=%s)" % [popup, viewport])
	var bounds := Rect2(Vector2.ZERO, Vector2(screen.size))
	for button: Button in [screen._generate, screen._play]:
		check(bounds.encloses(button.get_global_rect()), label + ": action is visible without manual resizing: " + button.name)
	check(bounds.encloses(screen._preview.get_global_rect()) and screen._preview.size.x > 100 and screen._preview.size.y > 100, label + ": preview is visible at the initial size")
	check(bounds.encloses(screen._code.get_global_rect()), label + ": sharing controls are visible at the initial size")
	screen.queue_free()
	await _frames()

func _installed_entry(folder: String) -> void:
	var profile := ELProfile.new()
	var mounted := profile.mount("el1", folder)
	check(mounted, "installed menu content mounts: " + profile.error)
	if not mounted: return
	ELRemakeText.use(profile)
	var menu := ELFrontMenu.new()
	root.add_child(menu)
	var built := menu.build({"el1": profile}, "el1")
	check(built, "the installed first-game menu builds")
	if built:
		menu.show_screen("single")
		var button: BaseButton = menu.buttons.get("RandomMap")
		check(button != null and button.is_visible_in_tree(), "Single Mission exposes Random map with the original button positions")
		if button != null:
			for key: String in ["SMBack", "SMStart"]:
				check(not button.get_rect().intersects(menu.buttons[key].get_rect()), "Random map leaves %s accessible" % key)
			check(not button.get_rect().intersects(menu.single_ui.slots.get_rect()), "Random map leaves the player slots accessible")
			button.pressed.emit()
			await _frames()
			check(menu.single_ui._random_map_dialog.visible, "the installed menu's Random map button opens setup")
	menu.queue_free()
	await _frames()
