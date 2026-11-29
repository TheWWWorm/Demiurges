extends SceneTree
## Player report #378 (first game): the map behind the pre-battle panel
## darkens when the battle begins.
##
## The original's BeginCombat leaves the "Battle 1 of 1" panel up with the
## button disabled; the combat resolution then counts 15 map ticks (0.1 s
## each) before it opens the battle. On the first tick it fades the 3D map to
## black over 1 s with a black quad drawn over the scene and under the
## interface, so the HUD and the panel stay bright; when the count runs out
## the battle opens and the map's brightness comes back over 0.8 s behind it.
## The second game's PreCombatBegin opens its battle at once.
##
##   godot --headless --path game --script ../tools/issue_378_check.gd
##
## Windowed with `-- --capture=<folder>` it also saves the map before Begin
## and 0.55 s after it (the player's screenshot is at about that brightness).
## Needs the first game's files (user://profiles.json). Saves are restored.

var fails := 0
var capture := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el1") or not profile.mount("el1", str(paths.el1)):
		print("SKIP: no first-game files configured (user://profiles.json)")
		quit(0)
		return
	var campaign := ELCampaign.new()
	campaign.load_campaign(profile, "Good")
	var row: Dictionary = campaign.scenarios[0].duplicate()
	row.campaign = "Good"
	var saves := _backup(ELSaveSlots.folder("el1"))
	var settings := ELSettings.new()
	settings.use_edition("el1")
	settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(settings).persist = false
	var map := ELAdventureView.new()
	root.add_child(map)
	var built := map.build(profile, row, settings, 1)
	_restore(ELSaveSlots.folder("el1"), saves)
	check(built, "the first mission map builds: " + map.error)
	if not built: return _finish(map)
	await _wait(5)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	var state := map.state
	var hero := {}
	for item: Dictionary in state.objects.values():
		if hero.is_empty() and item.get("alive", false) and item.get("type") == "hero" and int(item.get("owner", -1)) == state.current_player: hero = item
	var monster := _hostile_monster(state, hero) if not hero.is_empty() else {}
	if monster.is_empty():
		print("SKIP: no hero and creature on the first mission")
		return _finish(map)
	var requested: Array = []
	map.encounter_requested.connect(func(a: int, b: int) -> void: requested.append([a, b]))
	map.director.free_movement = false
	map.director._begin_encounter(hero, monster)
	await _wait(3)
	var hud: ELAdventureHud = map.hud
	check(hud.precombat.visible and hud.begin_button.visible, "the original panel offers the battle")
	check(map.get("world_dim") == null, "the map is at full brightness while the panel waits")
	if not capture.is_empty(): await _shot(map, "before")
	var started := Time.get_ticks_msec()
	hud.begin_button.pressed.emit()
	await _wait(1)
	check(requested.is_empty(), "BeginCombat does not open the battle at once")
	check(hud.precombat.visible and hud.begin_button.mouse_filter == Control.MOUSE_FILTER_IGNORE and not hud.begin_button.disabled,
		"the panel stays up, its button no longer taking clicks but drawn as before (the original's Disabled mask has no art of its own)")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	map._unhandled_input(enter)
	hud.begin_button.pressed.emit()
	await _wait(1)
	check(requested.is_empty(), "Enter or a second click does not open it either")
	check((map.has_method("battle_starting") and map.call("battle_starting")) and not map._can_act(), "the map takes no orders while the battle starts")
	var dim: ColorRect = map.get("world_dim")
	check(dim != null and dim.get_parent() == map.ui and dim.get_index() < hud.get_index(), "the black lies over the 3D map, under the HUD and the panel")
	var early := clampf((Time.get_ticks_msec() - started) / 1000.0 - 0.1, 0.0, 1.0)
	check(dim != null and dim.color.a <= early + 0.15, "the first tick passes before the map darkens (black at %.2f, %.2f expected)" % [dim.color.a if dim != null else -1.0, early])
	await _until(started + 550)
	var mid := dim.color.a if dim != null else 0.0
	check(mid > 0.3 and mid < 0.6, "half a second in the map is darkening (black at %.2f)" % mid)
	if not capture.is_empty(): await _shot(map, "dimmed")
	await _until(started + 1250)
	check(dim != null and dim.color.a > 0.99 and requested.is_empty(), "after 1.1 s the map is black and the battle still counts down")
	await _until(started + 1650)
	check(requested.size() == 1 and requested[0] == [int(hero.uid), int(monster.uid)], "after 15 ticks the battle opens, once, for the panel's pair")
	check(not hud.precombat.visible and hud.begin_button.mouse_filter == Control.MOUSE_FILTER_STOP, "the panel closes and its button takes clicks again")
	await _until(started + 2600)
	check(map.get("world_dim") == null and not is_instance_valid(dim), "the map's brightness comes back behind the battle")
	_finish(map)

func _until(msec: int) -> void:
	while Time.get_ticks_msec() < msec: await process_frame

func _shot(map: ELAdventureView, name: String) -> void:
	await _wait(2)
	var image := map.get_viewport().get_texture().get_image()
	image.save_png(capture.path_join("issue378-%s.png" % name))
	print("captured ", capture.path_join("issue378-%s.png" % name))

func _finish(map: Node) -> void:
	if map != null: map.queue_free()
	await _wait(2)
	print("issue #378: %s" % ("all passed" if fails == 0 else "%d failed" % fails))
	quit(1 if fails > 0 else 0)

func _wait(count: int) -> void:
	for i in count: await process_frame

func _hostile_monster(state: ELAdventureSession, hero: Dictionary) -> Dictionary:
	var best := {}
	var best_distance := INF
	for item: Dictionary in state.objects.values():
		if item.get("type") != "monster" or not item.get("alive", false) or not item.get("visible", true) or int(item.get("x", -1)) < 0: continue
		if not state.hostile(hero, item): continue
		var distance := Vector2(float(item.x), float(item.y)).distance_to(Vector2(float(hero.x), float(hero.y)))
		if distance > 0.5 and distance < best_distance:
			best = item
			best_distance = distance
	return best

func _backup(folder: String) -> Dictionary:
	var files := {}
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder): files[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return files

func _restore(folder: String, files: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file: String in DirAccess.get_files_at(folder):
		if not files.has(file): DirAccess.remove_absolute(folder.path_join(file))
	for file: String in files:
		var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if out != null: out.store_buffer(files[file])
