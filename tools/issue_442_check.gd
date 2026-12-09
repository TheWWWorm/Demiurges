extends SceneTree
## Player report #442 (second game): F9 in a battle loaded the last quick
## save at once, so a stray key threw the battle's progress away.
##
## F9 now asks the original T_MB_LOAD_GAME question first, as F8 / F9 do on
## the adventure map: Esc (Cancel) keeps the battle as it is, a second F9 (or
## OK) loads the quick save. Without a quick save F9 only says so.
##
##   godot --headless --path game --script ../tools/issue_442_check.gd
##
## Needs the original games' files (user://profiles.json). Writes and removes
## the edition's duel quick save in user://: run it with a scratch APPDATA.

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no original game files configured (user://profiles.json)")
		quit(0)
		return
	for edition: String in ["el2", "el1"]:
		if paths.has(edition): await _quick_load(edition)
	print("ISSUE 442: %d failure(s)" % fails)
	quit(fails)

func _key(code: Key, pressed := true) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = pressed
	root.push_input(key)
	await frames(3)

func _press(code: Key) -> void:
	await _key(code)
	await _key(code, false)

func _box_open(view: Node) -> bool:
	return view.options_host != null and view.options_host.is_visible_in_tree() and view.options_host.duel_ui.message_open()

func _quick_load(edition: String) -> void:
	var tag := edition + ": "
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	await frames(3)
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		return
	view._hide_front_menu()
	view._start(edition, {"first_side": 0}, null, 442)
	view._skip_battle_presentation()
	await frames(5)
	check(ELSettings.hotkey_action(view.settings, edition, "Battle", _event(KEY_F9)) == "battle_load", tag + "F9 is the battle's quick load key")
	var path := ELMatchSave.quick_save_path(edition)
	var kept := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	# No quick save: F9 says so and asks nothing.
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	await _press(KEY_F9)
	check(not _box_open(view), tag + "without a quick save F9 asks nothing")
	# A quick save, then play on.
	view._save_duel()
	check(FileAccess.file_exists(path), tag + "the battle is quick-saved")
	var saved_health: int = view.duel.heroes[1].health
	view.duel.heroes[1].health = saved_health - 3
	var played: ELDuel = view.duel
	await _press(KEY_F9)
	check(_box_open(view), tag + "F9 asks T_MB_LOAD_GAME first (#442)")
	var question: String = view.options_host.duel_ui.message.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text).reduce(func(a: String, b: String) -> String: return a + b, "") if view.options_host != null else ""
	check(question.contains(view.profile.text("T_MB_LOAD_GAME").strip_edges().left(12)), tag + "the question is the original's text")
	check(view.duel == played and view.duel.heroes[1].health == saved_health - 3, tag + "nothing is loaded while the question waits")
	await _press(KEY_ESCAPE)
	check(not _box_open(view) and view.duel == played and view.duel.heroes[1].health == saved_health - 3, tag + "Esc keeps the battle as it is")
	# A second F9 confirms, as the map's question does.
	await _press(KEY_F9)
	check(_box_open(view), tag + "F9 asks again")
	await _press(KEY_F9)
	await frames(10)
	check(not _box_open(view), tag + "a second F9 answers the question")
	check(view.duel != played and view.duel.heroes[1].health == saved_health, tag + "the quick save is loaded (health %d)" % view.duel.heroes[1].health)
	if kept.is_empty(): DirAccess.remove_absolute(path)
	else:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(kept)
	view.queue_free()
	await frames(5)

func _event(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	return key
