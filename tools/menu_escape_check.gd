extends SceneTree
## Esc steps back one screen, never past the one that opened it. Walks both
## games' menus through their own buttons, presses Esc on every screen it
## reaches and compares what is shown with the screen before.
##
## godot --headless --path game --script ../tools/menu_escape_check.gd -- [--edition=el1|el2] [--part=menus|modes] [--depth=5] [--list]
##
## The menus part opens and closes screens only: nothing that starts a battle,
## connects, saves or quits is pressed. The modes part begins a puzzle and an
## Expedition (never over a saved one) and removes that journey again. Point APPDATA (XDG_DATA_HOME) at a copy of the
## settings folder to keep the player's own files out of reach.

## Controls that leave the menus, join a network or change something.
const LEFT_ALONE := ["QuitButton", "MM_QuitBtn", "MM_Tut_Adventure", "MM_Tut_Combat", "MSGameSpy", "MSGameSpyS", "DuStart", "GMA6Start", "CIStart", "SMStart",
	"SBOK", "OptionsOK", "OP_OK", "MOOK", "CTOK", "SCBOK", "EHOK", "el1", "el2", "Autochess", "LoadButton", "SMLoad", "MapImport0", "editor_save", "DuDelete"]
var view: Node
var menu: ELFrontMenu
var failures := 0
var checks := 0
var listing := false
var depth := 5
var seen := {}

func _initialize() -> void: _run.call_deferred()

func frames(count: int) -> void:
	for i in count: await process_frame

func _arg(name: String, other := "") -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % name): return arg.trim_prefix("--%s=" % name)
	return other

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures += 1
	if not ok or listing: print(("ok    " if ok else "FAIL: ") + what)

func _run() -> void:
	listing = "--list" in OS.get_cmdline_user_args()
	depth = int(_arg("depth", "5"))
	view = load("res://scenes/duel.tscn").instantiate()
	view.launch_as_game = true
	root.add_child(view)
	for i in 900:
		if view.front_menu != null and view.front_menu.is_visible_in_tree(): break
		await process_frame
	menu = view.front_menu
	if menu == null:
		print("MENU ESCAPE: the menu did not open")
		quit(1)
		return
	for edition: String in ["el1", "el2"]:
		if not view.profiles.has(edition) or _arg("edition", edition) != edition: continue
		menu._choice._chosen(edition)
		await frames(4)
		seen.clear()
		if _arg("part", "menus") == "menus": await _walk([])
		if _arg("part", "modes") == "modes": await _modes()
	print("MENU ESCAPE: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

## The remake's own modes, a step or two inside each.
func _modes() -> void:
	view._open_puzzles()
	await frames(10)
	check(view.puzzle_mode._list.is_visible_in_tree(), menu.edition + ": the puzzle list opens")
	await _escape()
	check(_at_main(), menu.edition + ": Esc closes the puzzle list")
	view._open_puzzles()
	view._begin_puzzle(0)
	await frames(20)
	view._open_puzzles()
	await frames(5)
	await _escape()
	check(not view.puzzle_mode._list.visible and view._in_puzzle() and not menu.is_visible_in_tree(), menu.edition + ": over a puzzle, Esc closes the list back to it")
	view.puzzle_mode.leave_puzzles()
	view._show_front_menu()
	await frames(5)
	menu._choice.wiki_button.pressed.emit()
	await frames(5)
	var wiki := ELWikiScreen.instance
	var first := wiki.page
	wiki.navigate("controls")
	wiki.navigate("combat-phases")
	await _escape()
	check(ELWikiScreen.is_open() and wiki.page == "controls", menu.edition + ": Esc goes back to the wiki page before")
	await _escape()
	check(ELWikiScreen.is_open() and wiki.page == first, menu.edition + ": and to the one the wiki opened on")
	await _escape()
	check(_at_main(), menu.edition + ": then closes the wiki")
	if menu.edition != "el2": return
	# The journey is written to the settings folder: never over a player's own.
	if ELExpeditionRun.has_save():
		print("SKIP: an Expedition is saved in this settings folder")
		return
	# A new player would first be asked for a name.
	if ELExpeditionRivals.saved_name().is_empty(): ELLadder.keep_name("Esc check", true)
	view._open_expedition()
	await frames(5)
	var screen: ELExpeditionScreen = view._expedition_screen
	view._new_expedition(str(ELExpeditionRun.starters(view.profiles.el2)[0].id), 5)
	while view.expedition_run != null and view.expedition_run.phase != "map": view._expedition_choice(str(view.expedition_run.choices()[0].id))
	await frames(5)
	var kept: Dictionary = view.expedition_run.snapshot()
	screen._open_view("book")
	screen._refresh()
	await _escape()
	check(screen.is_visible_in_tree() and screen._view.is_empty() and screen.run != null, "Expedition: Esc closes the book")
	await _escape()
	check(screen.is_visible_in_tree() and screen.run == null and view.expedition_run == null and not menu.is_visible_in_tree(), "Expedition: Esc on the road goes to its start page")
	view._resume_expedition()
	await frames(5)
	check(view.expedition_run != null and view.expedition_run.snapshot() == kept, "Expedition: the journey resumes where it was")
	await _escape()
	await _escape()
	check(menu.is_visible_in_tree() and menu.screen == "main" and not screen.is_visible_in_tree(), "Expedition: Esc on the start page goes to the main menu")
	DirAccess.remove_absolute(ELExpeditionRun.SAVE_PATH)
	view._open_arena()
	await frames(5)
	await _escape()
	check(_at_main(), "Arena: Esc goes back to the main menu")
	# Its loading screen waits for drawn frames, which a headless run has none
	# of: the start page opens without it.
	view._open_autochess()
	view._autochess_screen._load_tasks.clear()
	view._autochess_lobby.open()
	await frames(5)
	check(view._autochess_lobby.is_visible_in_tree(), "Autochess: the start page opens")
	view._autochess_lobby._online_page = true
	view._autochess_lobby._rebuild()
	await _escape()
	check(view._autochess_lobby.is_visible_in_tree() and not view._autochess_lobby._online_page, "Autochess: Esc on the online page goes to the start page")
	await _escape()
	check(_at_main(), "Autochess: Esc on the start page goes to the main menu")

## What is on screen: every shown caption, and which screens carry them.
func _shown() -> String:
	var lines: PackedStringArray = [menu.screen if menu.is_visible_in_tree() else "-"]
	for node: Node in view.find_children("*", "", true, false):
		if node is Window:
			if node.visible: lines.append("window " + str(node.name).rstrip("0123456789@") + " " + node.title)
		elif node is Control and node.is_visible_in_tree() and (node is Label or node is Button) and not node.is_queued_for_deletion(): lines.append(str(node.text))
	for node: Node in root.get_children():
		if node != view and node is CanvasItem and node.visible: lines.append("over " + str(node.name).rstrip("0123456789@"))
	return "\n".join(lines)

## The windows and other modes that lie over the menu.
func _layers() -> Array:
	var result: Array = []
	for node: Node in view.find_children("*", "Window", true, false):
		if node.visible: result.append(node)
	if _covered(): result.append("mode")
	if menu.duel_ui != null and is_instance_valid(menu.duel_ui.message): result.append(menu.duel_ui.message)
	return result

func _at_main() -> bool: return menu.is_visible_in_tree() and menu.screen == "main" and not _covered()

## The buttons a player could press now, by name.
func _open_buttons() -> Dictionary:
	var result := {}
	# A message box holds everything under it.
	if menu.duel_ui != null and is_instance_valid(menu.duel_ui.message): return result
	if menu.is_visible_in_tree() and not _covered():
		for control: String in menu.buttons:
			var button: Variant = menu.buttons[control]
			if button is BaseButton and is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled: result[control] = button
		if menu._choice.is_visible_in_tree():
			for child: Node in menu._choice.get_children():
				if child is BaseButton and child.visible and not child.disabled: result[str(child.name)] = child
	return result

func _covered() -> bool:
	return ELWikiScreen.is_open() or view.find_children("*", "Window", true, false).any(func(node: Node) -> bool: return node.visible) \
		or (view._expedition_screen != null and view._expedition_screen.is_visible_in_tree()) or (view._arena_screen != null and view._arena_screen.is_visible_in_tree()) \
		or (view._autochess_layer != null and view._autochess_layer.visible) or (view.puzzle_mode != null and view.puzzle_mode._list != null and view.puzzle_mode._list.is_visible_in_tree())

func _escape() -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.physical_keycode = KEY_ESCAPE
		key.pressed = pressed
		# The root hands keys on to the window that has the focus.
		root.push_input(key)
		if pressed: await frames(2)
	await frames(6)
	# The second game's credits fade out first.
	for i in 400:
		if menu.screen != "credits" or menu.credits_ui.closing < 0.0: break
		await process_frame

## Back to the state `path` leads to, from the main menu.
func _go(path: Array) -> bool:
	for i in 8:
		if menu.is_visible_in_tree() and menu.screen == "main" and not _covered(): break
		await _escape()
	for node: Node in view.find_children("*", "Window", true, false):
		if node.visible: node.hide()
	if not menu.is_visible_in_tree() or _covered(): return false
	if menu.screen != "main": menu.show_screen("main")
	await frames(3)
	for name: String in path:
		var button: BaseButton = _open_buttons().get(name)
		if button == null: return false
		button.pressed.emit()
		await frames(8)
	return true

func _walk(path: Array) -> void:
	if not await _go(path): return
	var before := _shown()
	var from := menu.screen
	if seen.has(before): return
	seen[before] = true
	if path.size() >= depth: return
	var names := _open_buttons().keys()
	for name: String in names:
		if name in LEFT_ALONE or ["Back", "ancel", "Quit", "Close", "OkBtn", "MBOK", "Exit"].any(func(part: String) -> bool: return part in name): continue
		if not await _go(path): 
			check(false, "%s cannot be reached again" % " > ".join(path))
			return
		before = _shown()
		var button: BaseButton = _open_buttons().get(name)
		if button == null: continue
		var over := _layers()
		button.pressed.emit()
		await frames(12)
		var opened := _shown()
		# A tab or a sort order of the same page is no step to take back.
		if opened == before or (menu.screen == from and _layers() == over): continue
		var where := menu.edition + ": " + " > ".join(path + [name])
		var there := menu.screen
		var boxes := _layers().size()
		await _escape()
		var after := _shown()
		# A message box over the screen below is a step of its own.
		var back := after == before or (there != "main" and menu.screen == there and _layers().size() < boxes)
		check(back, "%s [%s], Esc %s" % [where, there, "goes back" if back else ("does nothing" if after == opened else "leads to %s instead of %s" % [menu.screen if menu.is_visible_in_tree() else "elsewhere", from])])
		if there != from and not seen.has(opened): await _walk(path + [name])
