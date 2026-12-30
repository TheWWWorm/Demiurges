extends SceneTree
## Second game, between the rounds of a Duel mode match (player report #501):
## OK on a round's result opens the original round-end screen, where the
## player changes the deck; in hot seat one player after the other, online
## with the time left. A player without reserve spells goes straight on.
## Saves a deck in the user folder and removes it: run with a disposable
## APPDATA.
##
##   godot --headless --path game --script ../tools/round_deck_check.gd
##   ... -- --picture=DIR    in a window: pictures of the screens too
const NAME := "Round deck check"

var checks := 0
var failures := 0
var out := ""
var view: Node
var profile: ELProfile
var spare := ""

func _want(label: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	printerr("FAIL %s: got %s, expected %s" % [label, got, expected])

func _until(condition: Callable, seconds := 25.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if condition.call(): return true
		await process_frame
	return false

func _shot(name: String) -> void:
	if out.is_empty(): return
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

func _initialize() -> void:
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--picture="): out = word.trim_prefix("--picture=")
	_run.call_deferred()

func _run() -> void:
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has("el2"):
		print("SKIP: needs Etherlords II")
		return quit(0)
	profile = view.profiles.el2
	view._choose_game("el2")
	view.demo = false
	view._show_front_menu()
	if DisplayServer.get_name() == "headless":
		_want("a headless match never starts the 3D menu loader", view.front_menu._diamanda_stage == null)
	# A shipped deck that can afford a spell in reserve.
	var preset := {}
	for shipped: Dictionary in ELDuelPresets.shipped(profile):
		for card: String in ELCatalog.available_cards(profile, String(shipped.faction)):
			var tried: Dictionary = shipped.duplicate(true)
			tried.reserve = {card: 1}
			if shipped.cards.has(card) or not ELDuelCosts.errors(profile, tried).is_empty(): continue
			preset = tried
			spare = card
			break
		if not preset.is_empty(): break
	if preset.is_empty():
		print("SKIP: no shipped deck can afford a reserve")
		return quit(0)
	await _hot_seat(preset)
	await _against_the_computer(preset)
	await _online(preset)
	print("ROUND DECKS: %d checks, %d failures" % [checks, failures])
	print("OK" if failures == 0 else "FAILED")
	quit(1 if failures else 0)

func _begin(first: Dictionary, second: Dictionary, hot: bool) -> ELDuelMatch:
	var played := ELDuelMatch.new()
	_want("the match begins", played.begin(profile, [first, second], [first, second], int(first.resource_level), 3, ELDuelMatch.RANDOM, 77), "")
	played.hot_seat = hot
	if hot: played.names = ["Ann", "Bob"]
	await view._begin_duel_match(played)
	return played

func _to_the_result() -> void:
	view._surrender_round()
	_want("the result is shown", await _until(func() -> bool: return view.front_menu.is_visible_in_tree() and view.front_menu.screen == "duel_round"))
	_want("without a button for the deck", view.front_menu.buttons.has("network_deck"), false)

## The middle of a cell in the window.
func _at(screen: ELRoundEndDuelView, zone: String, index: int) -> Vector2:
	return screen.cell_rect(zone, index).get_center()

func _mouse(screen: ELRoundEndDuelView, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	screen._edit_input(event)

func _drag(screen: ELRoundEndDuelView, from: Vector2, to: Vector2) -> void:
	_mouse(screen, from, true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = to
	screen._edit_input(motion)
	_mouse(screen, to, false)

func _hot_seat(preset: Dictionary) -> void:
	var played: ELDuelMatch = await _begin(preset, preset, true)
	view._confirm_handover()
	await _to_the_result()
	await _shot("result")
	view.front_menu.buttons.RROK.pressed.emit()
	await process_frame
	_want("the first player is called", [view._battle_host().visible, view._round_deck == null], [true, true])
	await _shot("notice")
	view._battle_host()._close_inform()
	var screen: ELRoundEndDuelView = view._round_deck
	_want("the deck screen opens", screen != null and not view.front_menu.is_visible_in_tree())
	if screen == null: return
	_want("for the first player", screen.labels.RED_HdrHeroName.text, "Ann")
	_want("no clock", screen.labels.RED_Timeout.visible, false)
	await _shot("first_player")
	var old: String = played.presets[0].cards[2]
	_mouse(screen, _at(screen, "bag", 0), true)
	_mouse(screen, _at(screen, "bag", 0), false)
	_want("a click picks a spell up", screen._picked, ["bag", 0])
	await _shot("carried")
	_mouse(screen, _at(screen, "deck", 2), true)
	_mouse(screen, _at(screen, "deck", 2), false)
	_want("a second one exchanges it", [played.presets[0].cards[2], played.presets[0].reserve.get(old)], [spare, 1])
	_want("and lays it down", screen._picked, [])
	_drag(screen, _at(screen, "deck", 2), _at(screen, "deck", 5))
	_want("a drag changes the order", played.presets[0].cards[5], spare)
	_drag(screen, _at(screen, "deck", 5), Vector2(5, 5))
	_want("a drop beside the cells puts it back", [played.presets[0].cards[5], screen._picked], [spare, []])
	await _shot("changed")
	screen.buttons.RED_OkBtn.pressed.emit()
	await process_frame
	screen = view._round_deck
	_want("then the second player", screen.labels.RED_HdrHeroName.text if screen != null else "", "Bob")
	_want("whose deck is untouched", played.presets[1].cards == preset.cards)
	await _shot("second_player")
	var before: ELDuel = view.duel
	screen.buttons.RED_OkBtn.pressed.emit()
	_want("and the next round", await _until(func() -> bool: return view.duel != before))
	_want("no deck screen in it", view._round_deck == null)
	_want("with the changed deck", (Array(view.duel.heroes[0].deck) + Array(view.duel.heroes[0].hand)).has(spare))
	# Surrender on the deck screen ends the match with its summary.
	view._confirm_handover()
	await _to_the_result()
	view.front_menu.buttons.RROK.pressed.emit()
	await process_frame
	view._battle_host()._close_inform()
	view._round_deck.buttons.RED_Surrender.pressed.emit()
	await process_frame
	_want("Surrender asks first", view._round_deck != null and view._battle_host().visible)
	view._battle_host().buttons.MBOK.pressed.emit()
	await process_frame
	_want("then the summary", view.front_menu.screen, "duel_result")
	view._duel_round_closed(true)
	await process_frame

func _against_the_computer(preset: Dictionary) -> void:
	await _begin(preset, preset, false)
	await _to_the_result()
	view.front_menu.buttons.RROK.pressed.emit()
	_want("against the computer the player's deck", view._round_deck != null)
	if view._round_deck != null:
		var before: ELDuel = view.duel
		view._round_deck.accept()
		_want("and the next round at once", view.duel != before)
	var plain := preset.duplicate(true)
	plain.reserve = {}
	view.duel_match = null
	await _begin(plain, plain, false)
	await _to_the_result()
	var last: ELDuel = view.duel
	view.front_menu.buttons.RROK.pressed.emit()
	_want("without reserve spells the next round at once", [view._round_deck == null, view.duel != last], [true, true])
	view.duel_match = null

func _online(preset: Dictionary) -> void:
	_want("the deck is saved", ELDuelPresets.save_user(profile, preset, NAME), "")
	var level := int(preset.resource_level)
	var host := ELNetworkDuel.new()
	var guest := ELNetworkDuel.new()
	var port := 43117
	_want("the host opens", host.host(profile, port, "user:" + NAME, ELDuelMatch.arenas(profile)[0], level, 7, false, 0, 60), OK)
	view.network_duel = host
	host.started.connect(view._begin_network_duel)
	host.round_ready.connect(view._wait_for_network_round)
	host.closed.connect(view._network_closed)
	var offered := [false]
	guest.offer_received.connect(func(_a: int, _b: String, _c: int, _d: int, _e: int): offered[0] = true)
	guest.join(profile, "127.0.0.1", port)
	var both := func(done: Callable) -> bool:
		return await _until(func() -> bool:
			if not view.network_duel == host or not host.live: host.poll(true)
			guest.poll(true)
			return done.call())
	await both.call(func() -> bool: return offered[0])
	guest.confirm_preset("user:" + NAME)
	_want("both are in", await both.call(func() -> bool: return host.live and guest.live and view.duel == host.duel))
	(host if host.duel.active_side() == 0 else guest).surrender()
	_want("the online result is shown", await both.call(func() -> bool: return view.front_menu.is_visible_in_tree() and view.front_menu.screen == "duel_round"))
	_want("with the time left", view.front_menu.labels.has("deck_change_clock"))
	await _shot("online_result")
	view.front_menu.buttons.RROK.pressed.emit()
	var screen: ELRoundEndDuelView = view._round_deck
	_want("OK opens the online deck", screen != null)
	if screen == null: return
	await both.call(func() -> bool: return screen.labels.RED_Timeout.visible)
	_want("with its clock", screen.labels.RED_Timeout.visible)
	screen.click(["bag", 0])
	screen.click(["deck", 0])
	_want("a spell is exchanged", host.round_preset().cards[0], spare)
	await _shot("online")
	screen.buttons.RED_OkBtn.pressed.emit()
	_want("then the player waits", [view._round_deck == null, view.front_menu.is_visible_in_tree(), view.front_menu.buttons.RROK.disabled], [true, true, true])
	var before: ELDuel = view.duel
	guest.continue_round()
	_want("until the other is ready", await both.call(func() -> bool: return view.duel != before and guest.duel == guest.duel and not view.front_menu.is_visible_in_tree()))
	_want("the round has the changed deck", (Array(view.duel.heroes[0].deck) + Array(view.duel.heroes[0].hand)).has(spare))
	(host if host.duel.active_side() == 0 else guest).surrender()
	screen = await _next_online_deck(both)
	if screen == null: return
	# The time runs out over an open deck, with a spell in hand and the
	# question about surrendering open.
	var changed: Array = host.round_preset().cards
	screen.click(["deck", 1])
	screen.buttons.RED_Surrender.pressed.emit()
	host._deck_deadline = Time.get_ticks_msec() + 300
	_want("the time runs out", await both.call(func() -> bool: return view._round_deck == null))
	_want("then the player waits with the deck as it was", [view.front_menu.is_visible_in_tree(), view.front_menu.buttons.RROK.disabled, host.round_preset().cards == changed], [true, true, true])
	await _shot("online_time_out")
	before = view.duel
	guest.continue_round()
	_want("the next round follows", await both.call(func() -> bool: return view.duel != before and not view.front_menu.is_visible_in_tree()))
	if view._battle_host().visible: view._battle_host().buttons.MBOK.pressed.emit()
	await process_frame
	_want("a late yes to surrendering changes nothing", [view.duel == host.duel, view.duel.phase == ELDuel.Phase.FINISHED, view.network_duel == host], [true, false, true])
	# The other player leaves while the deck is open.
	(host if host.duel.active_side() == 0 else guest).surrender()
	screen = await _next_online_deck(both)
	if screen == null: return
	screen.click(["bag", 0])
	guest.close()
	_want("the other player leaves", await _until(func() -> bool: return view._round_deck == null))
	_want("and the player reads so in the menu", [view.network_duel == null, view.front_menu.is_visible_in_tree(), view.front_menu.screen], [true, true, "question"])
	_want("in the game's language", ELRemakeText.language(profile) == "en" or ELRemakeText.t("The other player left the duel.", profile) != "The other player left the duel.")
	await _shot("online_left")
	host.close()
	view.network_duel = null
	ELDuelPresets.delete_user(profile, NAME)

## The deck screen after the online round that was just given up.
func _next_online_deck(both: Callable) -> ELRoundEndDuelView:
	await both.call(func() -> bool: return view.front_menu.is_visible_in_tree() and view.front_menu.screen == "duel_round" and view.match_result_shown)
	view.front_menu.buttons.RROK.pressed.emit()
	_want("the online deck opens again", view._round_deck != null)
	return view._round_deck
