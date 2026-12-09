extends SceneTree
## The second game's save list sorts by a header click (GitHub #440), as
## update 1.03 does: SMSortRace / SMSortName / SMSortDate / SMSortTime. The
## list opens unsorted (name order); each column's first click sorts it
## descending and the next ascending; rows of equal key keep list order
## (reversed when descending); the chosen row stays chosen and in sight;
## the sort survives a delete and Enter still loads the chosen row. The
## first game's captions stay plain.
##
##   godot --headless --path game --script ../tools/save_sort_check.gd
##   godot --path game --script ../tools/save_sort_check.gd -- --capture=<png>
##
## Writes real slots under user://saves/el2, so run it with APPDATA pointed
## at a scratch folder holding a copy of user://profiles.json: it refuses to
## run when the second game's save folder already holds saves, removes what it
## wrote and puts back the last-used record.

const KIND := ELSaveSlots.KIND_CAMPAIGN
## Name, race, local date and time. Listed (name) order: alpha, Bravo,
## delta, Echo, foxtrot, Чарли.
const ROWS := [
	["alpha", "Red", [2026, 3, 5, 10, 30]],
	["Bravo", "Green", [2025, 12, 20, 8, 15]],
	["Чарли", "Blue", [2026, 3, 5, 22, 45]],
	["delta", "Black", [2024, 7, 1, 10, 30]],
	["Echo", "White", [2026, 1, 15, 0, 5]],
	["foxtrot", "Red", [2025, 12, 20, 23, 59]],
]
const LISTED := ["alpha", "Bravo", "delta", "Echo", "foxtrot", "Чарли"]
## Per control: the order after its first click (descending), then its second.
const EXPECTED := {
	"SMSortRace": [["Echo", "delta", "Чарли", "Bravo", "foxtrot", "alpha"], ["alpha", "foxtrot", "Bravo", "Чарли", "delta", "Echo"]],
	"SMSortName": [["Чарли", "foxtrot", "delta", "alpha", "Echo", "Bravo"], ["Bravo", "Echo", "alpha", "delta", "foxtrot", "Чарли"]],
	"SMSortDate": [["Чарли", "alpha", "Echo", "foxtrot", "Bravo", "delta"], ["delta", "Bravo", "foxtrot", "Echo", "alpha", "Чарли"]],
	"SMSortTime": [["foxtrot", "Чарли", "delta", "alpha", "Bravo", "Echo"], ["Echo", "Bravo", "alpha", "delta", "Чарли", "foxtrot"]],
}

var failures: Array[String] = []
var written: Array[String] = []
var capture := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.get_slice("=", 1)
	_run.call_deferred()

func _run() -> void:
	var folder := ELSaveSlots.folder("el2")
	if DirAccess.dir_exists_absolute(folder) and not DirAccess.get_files_at(folder).is_empty():
		print("FAIL: %s already holds saves; run with APPDATA pointed at a scratch folder" % ProjectSettings.globalize_path(folder))
		quit(1)
		return
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el2"):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	var profiles := {}
	for edition: String in ["el1", "el2"]:
		if not paths.has(edition): continue
		var profile := ELProfile.new()
		if profile.mount(edition, str(paths[edition])): profiles[edition] = profile
	if not profiles.has("el2"):
		print("SKIP: the second game's files could not be mounted")
		quit(0)
		return
	# Loading records the row as the last used save; that record is put back.
	var last_used := FileAccess.get_file_as_string(ELSaveSlots.LAST_USED) if FileAccess.file_exists(ELSaveSlots.LAST_USED) else ""
	DirAccess.make_dir_recursive_absolute(folder)
	# The clicks land on the 1024x768 layout of the menu.
	root.size = Vector2i(1024, 768)
	for row: Array in ROWS: _slot(row[0], row[1], row[2])
	await _second(profiles.el2)
	if profiles.has("el1"): await _first(profiles.el1)
	for path: String in written + [ELSaveSlots.LAST_USED]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not last_used.is_empty():
		var restore := FileAccess.open(ELSaveSlots.LAST_USED, FileAccess.WRITE)
		if restore != null: restore.store_string(last_used)
	for empty: String in [folder, ELSaveSlots.ROOT]:
		if DirAccess.dir_exists_absolute(empty) and DirAccess.get_files_at(empty).is_empty() and DirAccess.get_directories_at(empty).is_empty():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(empty))
	print("SAVE SORT: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

## A named second-game campaign slot with its list index.
func _slot(name: String, race: String, when: Array) -> void:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var created := Time.get_unix_time_from_datetime_dict({"year": when[0], "month": when[1], "day": when[2], "hour": when[3], "minute": when[4], "second": 0}) - bias
	var path := ELSaveSlots.save_path("el2", name)
	var meta := ELSaveSlots.meta_path("el2", name)
	var save := FileAccess.open(path, FileAccess.WRITE)
	save.store_string("{}")
	save.close()
	var index := FileAccess.open(meta, FileAccess.WRITE)
	index.store_string(JSON.stringify({"format": ELSaveSlots.META_FORMAT, "version": 1, "edition": "el2", "file": path.get_file(), "kind": KIND,
		"type": ELSaveSlots.SLOT, "name": name, "map": "check", "day": 1, "players": 1, "title": "Check", "campaign": "", "created": created, "race": race}))
	index.close()
	written.append_array([path, meta])

func _names(ui: ELMissionLoadScreen) -> Array:
	return ui.entries.map(func(row: Dictionary) -> String: return str(row.name))

func _chosen(ui: ELMissionLoadScreen) -> String:
	return str(ui.entries[ui.selected].name) if ui.selected >= 0 and ui.selected < ui.entries.size() else ""

## A real left click at the centre of a control.
func _click(control: Control) -> void:
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		root.push_input(event, true)
	await frames(1)

func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		root.push_input(event)
	await frames(1)

func _menu(profile: ELProfile, edition: String) -> ELFrontMenu:
	var menu := ELFrontMenu.new()
	menu.settings = ELSettings.new()
	menu.settings.use_edition(edition)
	root.add_child(menu)
	check(menu.build({edition: profile}, edition), "the %s menu builds" % edition)
	return menu

func _second(profile: ELProfile) -> void:
	var menu := _menu(profile, "el2")
	var ui := menu.mission_load_ui
	ui.prepare("load", KIND)
	menu.show_screen("load_campaign")
	await frames(2)
	check(_names(ui) == LISTED, "the list opens unsorted, in list order (got %s)" % [_names(ui)])
	for control: String in ELMissionLoadScreen.SORT_CONTROLS:
		var button: BaseButton = menu.buttons.get(control)
		check(button != null and button.is_visible_in_tree() and button.focus_mode == Control.FOCUS_NONE, "%s is a header button that takes no focus" % control)
	var race: BaseButton = menu.buttons.get("SMSortRace")
	check(race is ELFrontMenu.CutButton and not race.parts.normal.is_empty() and not race.parts.pressed.is_empty(), "SMSortRace shows the original four-colour Free / Push art")
	check(str(menu.buttons.SMSortName.tooltip_text) == profile.text("CtrlTTSMSortName").strip_edges(), "the name header has the original tooltip")
	ui.choose_row(LISTED.find("delta"))
	for control: String in ELMissionLoadScreen.SORT_CONTROLS:
		var button: BaseButton = menu.buttons[control]
		for click in 2:
			await _click(button)
			var want: Array = EXPECTED[control][click]
			check(_names(ui) == want, "%s click %d sorts %s (got %s)" % [control, click + 1, "descending" if click == 0 else "ascending", _names(ui)])
			check(_chosen(ui) == "delta", "%s click %d keeps the chosen row (got %s)" % [control, click + 1, _chosen(ui)])
	# Each column remembers its own direction.
	await _click(menu.buttons.SMSortName)
	await _click(menu.buttons.SMSortDate)
	await _click(menu.buttons.SMSortName)
	check(_names(ui) == EXPECTED.SMSortName[1], "Name, Date, Name: the name column flips from its own last direction (got %s)" % [_names(ui)])
	# The sort lasts when the list opens again, and after a delete. Date was
	# last descending (in Name, Date, Name), so this click sorts ascending.
	await _click(menu.buttons.SMSortDate)
	menu.show_screen("campaign_menu")
	await frames(1)
	ui.prepare("load", KIND)
	menu.show_screen("load_campaign")
	await frames(2)
	check(_names(ui) == EXPECTED.SMSortDate[1], "the list opens again in the chosen sort (got %s)" % [_names(ui)])
	ui.choose_row(_names(ui).find("Echo"))
	ui.ask_delete()
	await frames(1)
	await _key(KEY_ENTER)
	var left: Array = EXPECTED.SMSortDate[1].filter(func(name: String) -> bool: return name != "Echo")
	check(_names(ui) == left, "after a delete the list keeps the sort (got %s)" % [_names(ui)])
	# Enter loads the chosen row of the sorted list.
	ui.choose_row(_names(ui).find("Bravo"))
	var loaded := []
	menu.slot_load_requested.connect(func(row: Dictionary): loaded.append(str(row.name)))
	await _key(KEY_ENTER)
	check(loaded == ["Bravo"], "Enter loads the chosen row of the sorted list (got %s)" % [loaded])
	# A chosen row that a sort moves out of sight is scrolled to.
	for index in 20: _slot("zz filler %02d" % index, "", [2020, 1, 1, 12, 0])
	ui.sort_column = -1
	ui.sort_up.assign([true, true, true, true])
	ui.prepare("load", KIND)
	menu.show_screen("load_campaign")
	await frames(2)
	ui.choose_row(_names(ui).find("alpha"))
	await _click(menu.buttons.SMSortName)
	var visible := ui.list.visible_rows()
	check(_chosen(ui) == "alpha" and ui.selected >= ui.list.offset and ui.selected < ui.list.offset + visible,
		"a chosen row sorted out of sight is scrolled into it (row %d, rows %d..%d)" % [ui.selected, ui.list.offset, ui.list.offset + visible - 1])
	# Save mode: the headers leave the typed name and its focus alone.
	ui.prepare("save", KIND, true)
	ui.saver = func(_name: String) -> String: return ""
	menu.show_screen("save_game")
	await frames(2)
	check(ui.name_edit != null and ui.name_edit.has_focus(), "save mode: the name field has focus")
	await _click(menu.buttons.SMSortTime)
	check(ui.name_edit.has_focus(), "save mode: a header click leaves the focus in the name field")
	if not capture.is_empty():
		ui.prepare("load", KIND)
		menu.show_screen("load_campaign")
		await frames(2)
		await _click(menu.buttons.SMSortDate)
		ui.choose_row(0)
		ui.list.scroll(-ui.entries.size())
		await frames(3)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image != null and image.save_png(capture) == OK, "capture written: %s" % capture)
	menu.queue_free()
	await frames(2)

## The first game's columns are captions only, as its registry has them.
func _first(profile: ELProfile) -> void:
	var menu := _menu(profile, "el1")
	var ui := menu.mission_load_ui
	ui.prepare("load", ELSaveSlots.KIND_SINGLE)
	menu.show_screen("load_mission")
	await frames(1)
	check(ELMissionLoadScreen.SORT_CONTROLS.all(func(control: String) -> bool: return not menu.buttons.has(control)), "el1: no sort buttons over the captions")
	ui.sort_by(ELMissionLoadScreen.SORT_NAME)
	check(ui.sort_column == -1, "el1: the list does not sort")
	menu.queue_free()
	await frames(2)
