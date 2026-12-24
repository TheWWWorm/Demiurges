extends SceneTree
## Every button the menus show, the originals' and the remake's own, plays one
## button sound: walks each screen of both games' menus and the screens opened
## from them, lists the buttons without a sound, and presses some of each kind.
## Needs Etherlords and Etherlords II (one of them checks its own screens);
## the Evil Islands screens are walked when its files are there.
##
##   godot --headless --path game --script ../tools/menu_sounds_check.gd
##   ... -- --list    also the number of buttons of every screen

var checks := 0
var failures := 0
var game: Node
var menu: ELFrontMenu
var listing := "--list" in OS.get_cmdline_user_args()

func _want(label: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	printerr("FAIL %s: got %s, expected %s" % [label, got, expected])

func _initialize() -> void:
	_run.call_deferred()

func _buttons(root_node: Node, into: Array[BaseButton]) -> void:
	if root_node.is_queued_for_deletion(): return
	if root_node is BaseButton: into.append(root_node)
	for child in root_node.get_children(true): _buttons(child, into)

func _walk(label: String, root_node: Node) -> void:
	for frame in 2: await process_frame
	if root_node == null:
		_want(label + " opens", false)
		return
	var found: Array[BaseButton] = []
	_buttons(root_node, found)
	var silent: Array[String] = []
	for button in found:
		if not button.has_meta("ui_sound"): silent.append("%s %s '%s'" % [button.get_class(), root_node.get_path_to(button), button.get("text")])
	if listing: print("%s: %d buttons, %d with the common click" % [label, found.size(), found.filter(func(button: BaseButton) -> bool: return button.has_meta(ELUiSounds.COVERED)).size()])
	_want(label + " has buttons", not found.is_empty())
	_want(label + ": buttons without a sound", silent, [] as Array[String])

## One press, one sound.
func _press(label: String, button: BaseButton) -> void:
	if button == null:
		_want(label + " is there", false)
		return
	await process_frame
	ELUiSounds.history.clear()
	button.pressed.emit()
	_want(label + " sounds once", ELUiSounds.history.size(), 1)
	await process_frame

func _run() -> void:
	game = load("res://scenes/duel.tscn").instantiate()
	game.demo = true
	root.add_child(game)
	await process_frame
	var editions: Array = ["el1", "el2"].filter(func(edition: String) -> bool: return game.profiles.has(edition))
	if editions.is_empty():
		print("SKIP: no game files")
		return quit(0)
	game._choose_game(editions[-1])
	game.demo = false
	game._show_front_menu()
	menu = game.front_menu
	for edition: String in editions: await _menus(edition)
	await _over_the_menu(editions)
	print("MENU SOUNDS: %d checks, %d failures" % [checks, failures])
	print("OK" if failures == 0 else "FAILED")
	quit(1 if failures else 0)

func _menus(edition: String) -> void:
	menu.use_edition(edition)
	for name: String in ELFrontMenu.SCREENS[edition]:
		# Screens with a state of their own are opened below.
		if name in ["question", "duel_result", "replay_save", "legend", "mission", "map", "branch", "objectives", "blazon", "blazon_single", "duel_editor", "duel_round"]: continue
		menu.show_screen(name)
		await _walk(edition + " " + name, menu)
	menu.show_screen("options")
	for page: Array in menu.options_ui.remake_host.remake_pages(menu):
		menu.options_ui.show_page(str(page[0]))
		await _walk("%s options %s" % [edition, page[0]], menu)
	menu.show_screen("main")
	await process_frame
	await _press(edition + " main button", menu.buttons.values()[-2])
	menu.show_screen("campaigns")
	await process_frame
	await _press(edition + " campaign card", menu.cards[0])
	menu.select_campaign(menu.cards[0].campaign, true)
	menu._confirm_campaign()
	await _walk(edition + " campaign page", menu)
	menu._open_legend("mission" if edition == "el1" else "map")
	await _walk(edition + " description", menu)
	if edition == "el1":
		menu.show_screen("mission")
		await _walk(edition + " mission", menu)
	for key: String in menu._ai_picks: await _press("%s AI choice %s" % [edition, key], menu._ai_picks[key])
	menu.show_screen("duel")
	await process_frame
	var pool: Array = menu.duel_ui.pool
	menu.duel_ui.open_editor(pool[0], String(pool[0].get("id", "")))
	await _walk(edition + " deck editor", menu)
	if edition == "el2":
		menu.duel_ui.select_tab(1)
		await _walk(edition + " deck editor, other tab", menu)
	menu.show_screen("main")

func _over_the_menu(editions: Array) -> void:
	var profile: ELProfile = menu.profile
	await _press("Evil Islands", menu._allods_button)
	if game.allods != null and game.allods.table.visible:
		await _walk("Evil Islands settings", game.allods.table)
		await _press("Evil Islands Back", game.allods.table.find_child("Back", true, false))
	if "el2" in editions and ELAllodsCampaignCard.offered(menu):
		menu.use_edition("el2")
		menu.show_screen("campaigns")
		await process_frame
		menu.select_campaign(ELAllodsCampaignProfile.CAMPAIGN, true)
		menu._confirm_campaign()
		await _walk("Allods campaign", menu)
		var map: ELAllodsIslandMap = menu.labels.island
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = map._trim.position + map._turn_boxes[0].get_center() * map._trim.scale
		ELUiSounds.history.clear()
		map._gui_input(press)
		_want("the island's arrow sounds once", ELUiSounds.history.size(), 1)
		press.pressed = false
		map._gui_input(press)
	game._open_content_setup()
	await _walk("game files", game.content_setup)
	game.content_setup.closed.emit()
	await process_frame
	game._show_front_menu()
	var art := ELSharperArtScreen.open(game, [], profile, true)
	await _walk("sharper art", art)
	art.queue_free()
	var lobby := ELNetworkLobby.new()
	game.add_child(lobby)
	lobby.build(profile)
	await _walk("network duel", lobby)
	lobby.queue_free()
	var strategy := ELStrategicLobby.new()
	game.add_child(strategy)
	strategy.build(profile)
	await _walk("strategic game", strategy)
	strategy.queue_free()
	if "el1" in editions:
		var random := ELFirstRandomMapScreen.new()
		game.add_child(random)
		random.build(game.profiles.el1)
		await _walk("random map", random)
		random.queue_free()
	game._open_puzzles()
	await _walk("puzzles", game.puzzle_mode)
	game.puzzle_mode.hide()
	var wiki := ELWikiScreen.open(game)
	await _walk("wiki", wiki)
	wiki.close()
	game.menu.show()
	await _walk("remake menu", game.menu)
	game.menu.hide()
	game._open_settings_dialog()
	await _walk("options dialog", game.settings_dialog)
	game.settings_dialog.hide()
	if "el2" in editions:
		game._open_expedition()
		await _walk("expedition", game._expedition_screen)
		game._show_front_menu()
		game._open_arena()
		await _walk("arena", game._arena_screen)
		game._show_front_menu()
		game._open_autochess()
		# Without waiting for the figures behind it.
		game._autochess_lobby.open()
		await _walk("autochess", game._autochess_lobby)
