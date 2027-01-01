extends SceneTree
## Expedition presentation checks against real run choices and synthetic
## game tables. No original assets and no real checkpoint are read or written.
## godot --headless --path game --script ../tools/expedition_ui_check.gd
## Optional rendered capture: -- --screenshots=/absolute/output/folder

const Fixture := preload("expedition_fixture.gd")
const FOLDER := "user://expedition_ui_check"
var checks := 0
var failures: Array[String] = []
var captured: Array[String] = []
var languages_completed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func _frames(count := 6) -> void:
	for index in count: await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i.ZERO
	var profile := Fixture.profile_at(FOLDER)
	check(profile != null, "Synthetic Expedition profile is available")
	if profile == null:
		_finish()
		return
	for language: String in ["en", "ru"]:
		OS.set_environment("DEMIURGES_LANGUAGE", language)
		ELRemakeText.use(profile)
		var screen := ELExpeditionScreen.new()
		root.add_child(screen)
		screen.build(profile)
		screen.choice_made.connect(func(id: String): captured.append(id))
		screen.node_chosen.connect(func(id: String): captured.append("room:" + id))
		await _start_checks(screen, language)
		await _opening_checks(screen, profile, language)
		await _shop_checks(screen, profile, language)
		await _room_checks(screen, profile, language)
		await _hands_checks(screen, profile, language)
		await _v9_checks(screen, profile, language)
		await _v10_checks(screen, profile, language)
		await _v11_checks(screen, profile, language)
		await _v12_checks(screen, profile, language)
		await _view_checks(screen, profile, language)
		await _drag_checks(screen, profile, language)
		await _keyboard_checks(screen, profile, language)
		await _shape_checks(screen, profile, language)
		await _wandering_checks(screen, profile, language)
		await _reach_checks(screen, profile, language)
		var legacy := ELExpeditionRun.new()
		check(legacy.create(profile, "ExpeditionFixtureRed", 81, 7), language + ": legacy run creates")
		await _show(screen, legacy)
		check(legacy.route().size() == 6 and screen._road.visible and not screen._choice_pending(), language + ": legacy route retains its six-floor map")
		_check_map(screen, language + ": v7 route")
		screen.queue_free()
		await _frames()
		languages_completed += 1
	OS.unset_environment("DEMIURGES_LANGUAGE")
	ELRemakeText.release()
	Fixture.clean(FOLDER)
	_finish()

# --- Reaching the screen ------------------------------------------------------

func _show(screen: ELExpeditionScreen, run: ELExpeditionRun, frames := 6) -> void:
	screen.show_run(run)
	await _frames(frames)

func _named(screen: ELExpeditionScreen, key: String) -> Control: return screen.find_child(key, true, false) as Control

func _offer(screen: ELExpeditionScreen, option: Dictionary) -> ELExpeditionOffer:
	return null if option.is_empty() else _named(screen, "Choice_" + str(option.id).replace(":", "_")) as ELExpeditionOffer

## The page on the dock that stands for a page choice.
func _dock_page(screen: ELExpeditionScreen, option: Dictionary) -> Button:
	if option.is_empty(): return null
	for index: int in screen._page_options():
		if str(screen._page_options()[index].id) == str(option.id): return _named(screen, "Page_%d" % index) as Button
	for slot: int in screen._reserve_options():
		if str(screen._reserve_options()[slot].id) == str(option.id): return _named(screen, "Reserve_%d" % slot) as Button
	return null

func _commit(screen: ELExpeditionScreen) -> Button: return screen._commit_button()

func _exit(screen: ELExpeditionScreen) -> Button: return _named(screen, "Exit") as Button

func _escape(screen: ELExpeditionScreen) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	screen._unhandled_key_input(event)

## Selects a choice where the player finds it, checks that nothing happened
## yet, and returns the button that would take it.
func _select(screen: ELExpeditionScreen, run: ELExpeditionRun, option: Dictionary, label: String) -> Button:
	var control: Button = _offer(screen, option)
	if control == null: control = _dock_page(screen, option)
	check(control != null, label + ": the choice can be picked")
	if control == null: return null
	var before := run.snapshot()
	captured.clear()
	control.pressed.emit()
	await _frames()
	check(captured.is_empty() and run.snapshot() == before, label + ": picking it only explains it")
	var button := _commit(screen)
	check(button != null and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(button.get_global_rect()), label + ": its confirmation is on screen")
	return button

## Picks and confirms. The screen must ask for exactly that choice.
func _take(screen: ELExpeditionScreen, run: ELExpeditionRun, option: Dictionary, label: String) -> void:
	var button := await _select(screen, run, option, label)
	if button == null: return
	button.pressed.emit()
	check(captured == [str(option.id)], label + ": confirming sends exactly this choice")

func _first(run: ELExpeditionRun, prefix: String) -> Dictionary: return _v11_option_prefix(run, prefix)

# --- Layout -------------------------------------------------------------------

## A question must fit the screen, with its words and both answers in view.
func _check_dialog(screen: ELExpeditionScreen, label: String) -> void:
	var panel := screen._dialog.get_child(0) as Control
	var view := screen._dialog.get_global_rect()
	check(view.encloses(panel.get_global_rect()) and panel.size.y < view.size.y * 0.6, label + ": the question fits the screen (%s)" % panel.size)
	for part: Control in panel.find_children("*", "Label", true, false) + panel.find_children("*", "Button", true, false):
		if part.is_visible_in_tree(): check(view.encloses(part.get_global_rect()) and part.size.y > 0, label + ": every line and answer is in view")

func _check_room(screen: ELExpeditionScreen, label: String) -> void:
	var viewport := Rect2(Vector2.ZERO, Vector2(root.size))
	for part: Control in [screen._stage, screen._info, screen._dock, screen._bar]:
		check(viewport.grow(1.0).encloses(part.get_global_rect()), label + ": every part of the screen fits the window")
	check(not screen._stage.get_global_rect().intersects(screen._info.get_global_rect().grow(-1.0)) and not screen._info.get_global_rect().intersects(screen._dock.get_global_rect().grow(-1.0)), label + ": stage, explanation and book do not overlap")
	var offers: Array = screen._offers.values()
	for i in offers.size():
		for j in range(i + 1, offers.size()):
			check(not offers[i].get_global_rect().grow(-1.0).intersects(offers[j].get_global_rect()), label + ": offers do not overlap")
	for row: Node in screen.find_children("*", "ScrollContainer", true, false):
		if row.is_visible_in_tree(): check(row.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, label + ": nothing scrolls sideways")

func _check_map(screen: ELExpeditionScreen, label: String) -> void:
	var viewport := Rect2(Vector2.ZERO, Vector2(root.size))
	var medals := screen._road.get_children()
	var inside := screen._road.is_visible_in_tree() and not medals.is_empty()
	var overlap := false
	for i in medals.size():
		var rect: Rect2 = medals[i].get_global_rect()
		inside = inside and viewport.encloses(rect) and not rect.intersects(screen._info.get_global_rect()) and not rect.intersects(screen._dock.get_global_rect())
		for j in range(i + 1, medals.size()):
			if medals[i].get_rect().intersects(medals[j].get_rect()): overlap = true
	check(inside, label + ": every room stands clear on the map")
	check(not overlap, label + ": rooms do not overlap")
	for id: String in screen.run.available():
		var medal := screen._road.medal_of(id)
		check(medal != null and medal.focus_mode == Control.FOCUS_ALL, label + ": each reachable room can be picked by mouse and keyboard")

# --- Beginning ----------------------------------------------------------------

func _start_checks(screen: ELExpeditionScreen, language: String) -> void:
	await _show(screen, null)
	_check_room(screen, language + ": start")
	check(not screen._starters.is_empty() and _named(screen, "Starter_" + str(screen._starters[0].id)) != null, language + ": each starting hero has a card")
	var best := ELExpeditionTrials.best_of(str(screen._starters[screen._starter].id))
	var advised: String = ELExpeditionTrials.LEVELS[mini(best + 1, ELExpeditionTrials.LEVELS.size() - 1)]
	check(screen._difficulty == advised and _named(screen, "Difficulty_" + advised).picked, language + ": the road after the hardest one won is picked at first")
	for index in screen._starters.size():
		_named(screen, "Starter_" + str(screen._starters[index].id)).pressed.emit()
		await _frames(2)
		check(screen._starter == index and screen._dock.find_children("Page_*", "", true, false).size() == screen._starters[index].cards.size(), language + ": choosing a hero lays their whole starting book below")
	var veteran := _named(screen, "Difficulty_trial_3") as Button
	veteran.pressed.emit()
	await _frames()
	check(_has_text(_named(screen, "DifficultyDescription"), "15%") and _has_text(_named(screen, "DifficultyDescription"), ELExpeditionTrials.rule(screen.profile, 1)) and veteran.picked, language + ": a trial lists its own rule and those before it")
	var field := _named(screen, "ExpeditionSeed") as LineEdit
	field.text = "12x"
	field.text_changed.emit(field.text)
	check(_commit(screen).disabled and _named(screen, "SeedError") != null, language + ": a wrong seed is explained and cannot start")
	field.text = "31415"
	field.text_changed.emit(field.text)
	check(not _commit(screen).disabled and _named(screen, "SeedError") == null, language + ": a whole number is accepted")
	var starts: Array = []
	var collect := func(preset: String, seed: int, challenge: String): starts.append([preset, seed, challenge])
	screen.started.connect(collect)
	# The question before a save is replaced, without touching a real one.
	screen._ask("Title", "Text", "Yes", "No", func(): starts.append("asked"))
	var cancel := _named(screen, "DialogCancel") as Button
	check(screen._dialog.visible and root.gui_get_focus_owner() == cancel, language + ": the safe answer has the focus")
	_check_dialog(screen, language + ": replacing a saved expedition")
	screen.message("Fixture save error")
	check(_named(screen, "ReplacementError").visible and starts.is_empty(), language + ": a failed save is reported inside the question")
	_escape(screen)
	check(not screen._dialog.visible and starts.is_empty() and screen._seed == "31415" and screen._difficulty == "trial_3", language + ": Escape keeps the saved game, the difficulty and the seed")
	_commit(screen).pressed.emit()
	if screen._dialog.visible: _named(screen, "DialogConfirm").pressed.emit()
	check(starts.size() == 1 and starts[0][0] == str(screen._starters[screen._starter].id) and starts[0][1] == 31415 and starts[0][2] == "trial_3", language + ": start sends the chosen hero, seed and difficulty once")
	screen.started.disconnect(collect)
	screen._dialog.hide()

func _opening_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile)
	if run == null: return
	await _show(screen, run)
	check(run.phase == "boon" and screen._choice_pending() and not screen._road.visible, language + ": the starting relic is chosen before the map")
	_check_room(screen, language + ": boon")
	check(_commit(screen).disabled, language + ": nothing is chosen for the player")
	await _capture("expedition-boon-" + language)
	var boon := _first_enabled(run)
	await _take(screen, run, boon, language + ": starting relic")
	check(run.choose(boon.id), language + ": starting relic can be taken")
	await _show(screen, run)
	check(run.route().size() == 8 and screen._road.visible, language + ": all eight route floors are visible after the relic")
	_check_map(screen, language + ": map at 720p")
	await _capture("expedition-map-" + language)
	var goal := str(run.available().back())
	screen._road.medal_of(goal).pressed.emit()
	await _frames()
	captured.clear()
	_commit(screen).pressed.emit()
	check(captured == ["room:" + goal], language + ": the button enters the room picked on the map")
	run._prepared = true
	run._contract_remaining = 2
	await _show(screen, run)
	for effect: String in run.journey_effects(): check(screen.finding(effect), language + ": active journey effect is visible on the route")
	screen._show_book(true, "gear")
	await _frames()
	for relic: Dictionary in run.relic_details(): check(screen.finding(relic.title) and screen.finding(relic.description), language + ": collected relic has a readable name and effect")
	screen._show_book(true, "run")
	await _frames()
	for effect: String in run.journey_effects(): check(screen.finding(effect), language + ": active journey effect is visible in the book")
	screen._show_book(false)
	await _frames()
	check(screen._road.visible, language + ": closing the book returns to the map")

func _room_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	for kind: String in ["treasure", "elite", "event", "rest"]:
		var room := _new(profile)
		check(_enter_kind(room, kind), language + ": " + kind + " room is reachable")
		if kind == "elite": _win(room)
		await _show(screen, room)
		_check_room(screen, language + ": " + kind)
		check(not screen._road.visible, language + ": " + kind + " choices replace the map")
		_check_all_offered(screen, room, language + ": " + kind)

## Every choice of the run has its place: an offer, a page service or the exit.
func _check_all_offered(screen: ELExpeditionScreen, run: ELExpeditionRun, label: String) -> void:
	for option: Dictionary in run.choices():
		var id := str(option.id)
		var prefix := id.get_slice(":", 0)
		if id in ["back", "skip", "leave", "enter_guardian"]: check(_exit(screen) != null and str(screen._exit().id) == id, label + ": " + id + " has its fixed button")
		elif prefix in ELExpeditionScreen.PAGE_CHOICES: check(_named(screen, "Group_" + prefix) != null or not screen._groups().is_empty(), label + ": " + prefix + " is offered as one service")
		else:
			var offer := _offer(screen, option)
			check(offer != null and offer.closed == bool(option.get("disabled", false)), label + ": " + id + " is offered and shows whether it is open")

## While a reward or a merchant waits, the road ahead and the opponents on it
## can be read, and reading them changes nothing.
func _road_ahead_checks(screen: ELExpeditionScreen, run: ELExpeditionRun, language: String) -> void:
	var before := run.snapshot()
	captured.clear()
	screen._show_journey(true)
	await _frames()
	check(screen._road.visible and not run.upcoming().is_empty(), language + ": the road ahead is shown while a choice waits")
	for id: String in run.upcoming():
		var medal := screen._road.medal_of(id)
		check(medal != null and medal.reachable and medal.focus_mode == Control.FOCUS_ALL, language + ": the next room can be read before choosing")
		medal.pressed.emit()
		await _frames(2)
		check(_commit(screen) != null and _commit(screen).disabled, language + ": reading the road does not enter a room")
		var foe := run.opponent_at(id)
		if foe.is_empty(): continue
		check(screen.finding(str(foe.title)), language + ": the opponent ahead is named")
		(_named(screen, "InspectRoom") as Button).pressed.emit()
		await _frames(2)
		check(screen._view in ["opponent", "guardian"], language + ": the opponent's book opens from the road")
		_escape(screen)
		await _frames(2)
		check(screen._view == "journey", language + ": closing the book returns to the road")
	_escape(screen)
	await _frames()
	check(screen._view.is_empty() and not screen._offers.is_empty() and run.snapshot() == before and captured.is_empty(), language + ": the waiting choice is untouched")

func _tap(code: int) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(2)

func _focused() -> String:
	var control := root.gui_get_focus_owner()
	return "" if control == null else str(control.name)

func _double_click(at: Vector2) -> void:
	for step: Array in [[true, false], [false, false], [true, true], [false, false]]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = step[0]
		event.double_click = step[1]
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if step[0] else 0
		event.position = at
		event.global_position = at
		root.push_input(event, true)

## Enter picks, Enter again commits; a double click never does; a dialog and
## the save warning keep the keyboard to themselves.
func _hands_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile)
	await _show(screen, run)
	var first := str(_first_enabled(run).id)
	var offer: Button = screen._offers[first]
	captured.clear()
	_double_click(offer.get_global_rect().get_center())
	await _frames(3)
	check(captured.is_empty() and str(screen._selected.get("id", "")) == first, language + ": a double click only picks")
	await _show(screen, run)
	await _tap(KEY_SHIFT)
	screen._offers[first].grab_focus()
	captured.clear()
	await _tap(KEY_ENTER)
	check(captured.is_empty() and _focused() == "Commit", language + ": Enter picks and moves on to the button")
	await _tap(KEY_ENTER)
	check(captured == [first], language + ": the next Enter takes it")
	await _show(screen, run)
	var page: Button = screen._dock.find_children("Page_*", "", true, false)[0]
	page.grab_focus()
	await _tap(KEY_ENTER)
	check(_focused() == str(page.name) if is_instance_valid(page) else _focused().begins_with("Page_"), language + ": reading a page keeps the focus on it")
	screen._ask("Title", "Text", "Yes", "No", func(): captured.append("yes"))
	await _frames()
	for turn in 5:
		await _tap(KEY_TAB)
		check(_focused() in ["DialogCancel", "DialogConfirm"], language + ": Tab stays inside the question")
	screen._dialog.hide()
	screen.show_run(run, "The save failed")
	await _frames()
	check(_focused() == "RetrySave", language + ": a failed save puts Retry first")
	await _show(screen, run)

# --- Merchant -----------------------------------------------------------------

func _shop_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile)
	check(_enter_kind(run, "shop"), language + ": a real merchant room is reachable")
	if run.phase != "shop": return
	run.gold = 0
	await _show(screen, run)
	_check_room(screen, language + ": merchant")
	_check_all_offered(screen, run, language + ": merchant")
	var priced := 0
	for option: Dictionary in run.choices():
		var offer := _offer(screen, option)
		if offer == null or int(option.get("cost", 0)) <= 0: continue
		priced += 1
		check(offer.closed and int(offer.spec.gold) == int(option.cost), language + ": stock that costs too much keeps its price and is shown closed")
		captured.clear()
		offer.pressed.emit()
		await _frames(1)
		check(_commit(screen).disabled and screen.finding(str(option.get("reason", option.get("disabled_reason", "")))), language + ": closed stock can be read and says why it is closed")
		_commit(screen).pressed.emit()
		screen._commit()
		check(captured.is_empty(), language + ": closed stock cannot be bought")
	check(priced > 0, language + ": merchant shows unaffordable stock instead of hiding it")
	var service := _named(screen, "Group_shop_remove") as ELExpeditionOffer
	check(service != null and service.closed, language + ": unaffordable removal is one clearly closed service")
	if service != null: service.pressed.emit()
	check(screen._group.is_empty(), language + ": a closed service does not open")
	await _capture("expedition-merchant-" + language)
	run.relics.append("purifier_stone")
	var removal := {}
	for option: Dictionary in run.choices():
		if str(option.id).begins_with("shop_remove:"): removal = option
	run.gold = int(removal.cost)
	await _show(screen, run)
	service = _named(screen, "Group_shop_remove") as ELExpeditionOffer
	check(service != null and not service.closed and int(service.spec.gold) == run.gold, language + ": Purifier removal shows its actual price and accepts exact funds")
	service.pressed.emit()
	await _frames()
	check(screen._group == "shop_remove" and _exit(screen) != null, language + ": removal opens over the merchant with a way back")
	_check_room(screen, language + ": removal service")
	check(not screen._page_options().is_empty() and _commit(screen).disabled, language + ": the pages to remove are picked in the book below")
	_exit(screen).pressed.emit()
	await _frames()
	check(screen._group.is_empty() and _named(screen, "Group_shop_remove") != null and run.phase == "shop", language + ": Back returns to the stock without spending")
	_named(screen, "Group_shop_remove").pressed.emit()
	await _frames()
	removal = _first(run, "shop_remove:")
	var size := run.deck.size()
	await _take(screen, run, removal, language + ": merchant removal")
	check(screen.finding(screen._text("Gold %d → %d", "Золото %d → %d") % [run.gold, 0]), language + ": removal shows what will be left of the gold")
	check(run.choose(removal.id) and run.deck.size() == size - 1 and run.gold == 0, language + ": discounted removal pays the shown price")
	await _show(screen, run)
	service = _named(screen, "Group_shop_remove") as ELExpeditionOffer
	check(service != null and service.closed and screen._group.is_empty(), language + ": a used removal stays visible and closed")
	run.gold = 999
	await _show(screen, run)
	var bought := _first(run, "buy_card:")
	await _take(screen, run, bought, language + ": merchant spell")
	check(run.choose(bought.id), language + ": merchant spell opens a placement choice")
	await _show(screen, run)
	check(screen._groups() == ["replace"] and screen._page_options().size() == run.deck.size() - run.deck.count(bought.card), language + ": every different page of the book can make room for it")
	var replacement := _first(run, "replace:")
	await _take(screen, run, replacement, language + ": spell replacement")
	check(_named(screen, "BookChangePreview") != null and _named(screen, "BookLedger") != null and screen.finding(screen._text("Gold %d → %d", "Золото %d → %d") % [run.gold, run.gold - int(replacement.cost)]), language + ": replacement shows the change and the payment")
	await _capture("expedition-replacement-" + language)
	var gold := run.gold
	check(run.choose(replacement.id) and run.gold == gold - int(replacement.cost), language + ": confirmed replacement pays the shown price")
	await _show(screen, run)
	var sold := _offer(screen, bought)
	check(sold != null and sold.closed, language + ": purchased stock stays visible and cannot be bought again")
	captured.clear()
	_exit(screen).pressed.emit()
	check(captured == ["leave"], language + ": leaving the merchant has one fixed button")

# --- Versions 8 to 10 ---------------------------------------------------------

func _level_line(screen: ELExpeditionScreen, run: ELExpeditionRun) -> String:
	return screen._text("Next duel · hero level %d", "Следующий бой · уровень героя %d") % int(run.battle_preview().level)

func _v9_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var veteran := _new(profile, 9020, 9, "veteran")
	veteran.choose(_first_enabled(veteran).id)
	veteran.relics.append_array(["aether_prism", "duelists_crest"])
	veteran._prepared = true
	await _show(screen, veteran)
	check(screen.finding(screen._difficulty_name("veteran")), language + ": the running expedition identifies Veteran difficulty")
	screen._show_book(true, "gear")
	await _frames()
	check(screen.finding(_level_line(screen, veteran)), language + ": readiness shows actual relic and provision level")
	check(screen.finding(veteran.relic_status("duelists_crest")), language + ": the book explains the inactive Crest requirement")
	for bonus: String in veteran.battle_preview().bonus_lines: check(screen.finding(bonus), language + ": the book explains each active combat-level bonus")
	veteran.deck.resize(12)
	await _show(screen, veteran)
	screen._show_book(true, "gear")
	await _frames()
	check(screen.finding(veteran.relic_status("duelists_crest")), language + ": the Crest status updates after the deck reaches its condition")
	screen._show_book(false)
	screen._show_guardian(ELExpeditionRun.ACTS)
	await _frames()
	var last := veteran.guardian_at(ELExpeditionRun.ACTS)
	check(screen.finding(screen._text("%d life · level %d", "%d здоровья · ур. %d") % [last.health, last.level]) and screen.finding(str(last.title)), language + ": future guardian scouting uses the actual Veteran opponent")
	var reward := _new(profile)
	check(_enter_kind(reward, "fight") and _win(reward), language + ": a real battle reaches the new reward screen")
	reward.gold = 100
	await _show(screen, reward)
	check(_has_text(_named(screen, "RewardReceipt"), reward.room_summary().receipt), language + ": the receipt shows the actual settled gold and recovery")
	_check_all_offered(screen, reward, language + ": reward")
	await _take(screen, reward, _option(reward, "reroll_reward"), language + ": reward redraw")
	check(reward.choose("reroll_reward"), language + ": actual reward redraw succeeds")
	await _show(screen, reward)
	var redraw := _offer(screen, _option(reward, "reroll_reward"))
	check(redraw != null and redraw.closed, language + ": spent redraw remains visible in the same place")
	await _haven_checks(screen, profile, language)
	await _broker_checks(screen, profile, language)
	var legacy := _new(profile, 81, 8)
	check(_enter_kind(legacy, "shop"), language + ": v8 merchant is still reachable")
	legacy.relics.append("purifier_stone")
	legacy.gold = 0
	await _show(screen, legacy)
	var service := _named(screen, "Group_shop_remove") as ELExpeditionOffer
	check(service != null and not service.closed and int(service.spec.gold) == 0, language + ": v8 retains free Purifier removal")

func _haven_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile)
	run.choose(_first_enabled(run).id)
	run._reset(profile, run.preset, run.seed_value, ELExpeditionRun.ACTS)
	run.health = run.max_health
	check(_enter_kind(run, "boss") and run.phase == "haven", language + ": the final route room opens preparations")
	if run.phase != "haven": return
	run.gold = 999
	await _show(screen, run)
	_check_room(screen, language + ": final preparations")
	_check_all_offered(screen, run, language + ": final preparations")
	var inspect := _named(screen, "InspectWarden") as Button
	check(inspect != null, language + ": the final guardian can be inspected before spending")
	if inspect != null:
		inspect.pressed.emit()
		await _frames()
		check(_named(screen, "OpponentBook") != null, language + ": the final guardian's book is open")
		_escape(screen)
		await _frames()
		check(screen._view.is_empty() and run.phase == "haven" and _exit(screen) != null, language + ": Escape returns to preparations without starting combat")
	await _take(screen, run, _option(run, "shop_prepare"), language + ": provisions")
	check(run.choose("shop_prepare"), language + ": the final merchant sells one-duel provisions")
	await _show(screen, run)
	check(_offer(screen, _option(run, "shop_prepare")).closed, language + ": bought provisions visibly cannot stack")
	screen._show_book(true, "run")
	await _frames()
	check(screen.finding(_level_line(screen, run)), language + ": final-battle readiness immediately includes bought provisions")
	screen._show_book(false)
	await _frames()
	captured.clear()
	_exit(screen).pressed.emit()
	await _frames()
	check(captured.is_empty() and _commit(screen).text == screen._text("Face White Lord", "Бросить вызов Белому Лорду"), language + ": the last duel is asked for by name before it begins")
	_commit(screen).pressed.emit()
	check(captured == ["enter_guardian"] and run.choose("enter_guardian") and run.phase == "battle", language + ": the confirmed action starts the actual guardian encounter")

func _broker_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run: ELExpeditionRun
	for seed in 64:
		var candidate := _new(profile, seed)
		if not _path_to_kind(candidate, "event", 12).is_empty():
			run = candidate
			break
	check(run != null and _enter_kind(run, "event", 12), language + ": a real Relic Broker event is reachable")
	if run == null or run.phase != "event": return
	run.gold = 999
	await _show(screen, run)
	var selected := _first(run, "broker_select:")
	await _take(screen, run, selected, language + ": broker relic")
	check(run.choose(selected.id), language + ": the broker can prepare a relic exchange")
	var gold := run.gold
	await _show(screen, run)
	_check_room(screen, language + ": relic exchange")
	var incoming := ELExpeditionContent.relic(profile, run.pending_relic, true)
	check(_named(screen, "IncomingRelic") != null and screen.finding(incoming.description), language + ": pending exchange shows the incoming effect before commitment")
	captured.clear()
	_escape(screen)
	check(captured == ["back"] and run.choose("back") and run.pending_relic.is_empty() and run.gold == gold, language + ": Escape cancels a pending relic exchange and keeps the gold")

func _v10_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1020, 10)
	run.choose(_first_enabled(run).id)
	await _show(screen, run)
	await _capture("expedition-v10-study-" + language)
	check(run.phase == "discipline", language + ": v10 opens the school choice after the starting relic")
	_check_room(screen, language + ": school")
	for option: Dictionary in run.choices(): check(_offer(screen, option) != null and screen.finding(str(option.description)), language + ": each school explains itself before it is chosen")
	var study := _first_enabled(run)
	await _take(screen, run, study, language + ": school")
	check(run.choose(study.id) and run.phase == "map", language + ": choosing a school reaches the route")
	await _show(screen, run)
	_check_map(screen, language + ": v10 route")
	await _capture("expedition-v10-map-" + language)
	var gear := screen._dock.find_children("Gear_school_*", "", true, false)
	check(gear.size() == 1, language + ": the chosen school stays among the hero's gear")
	gear[0].pressed.emit()
	await _frames()
	check(screen.finding(run.study_details().title) and screen.finding(run.study_details().description), language + ": picking the school explains it")
	screen._show_journey(true)
	await _frames()
	check(_named(screen, "MapKey") != null and _named(screen, "JourneyLog") != null, language + ": the signs of the road are explained beside the journey")
	check(screen._road.visible, language + ": the journey shows the road itself")
	_escape(screen)
	await _frames()
	for id: String in run.available():
		var foe := run.opponent_at(id)
		screen._road.medal_of(id).pressed.emit()
		await _frames(2)
		if foe.is_empty(): continue
		check(screen.finding(str(foe.title)) and _named(screen, "InspectRoom") != null, language + ": a reachable opponent is named and can be inspected")
	check(_enter_kind(run, "fight"), language + ": v10 reaches a normal battle")
	run.health = maxi(1, run.max_health - 5)
	check(_win(run), language + ": v10 victory reaches spell rewards")
	await _show(screen, run)
	await _capture("expedition-v10-reward-" + language)
	_check_all_offered(screen, run, language + ": v10 reward")
	await _road_ahead_checks(screen, run, language)
	var incoming := _first(run, "card:")
	await _take(screen, run, incoming, language + ": reward spell")
	check(run.deck.count(incoming.card) == 0 or screen.finding(screen._owned_context(incoming.card)), language + ": reward spells show the copies already owned")
	run.choose(incoming.id)
	await _show(screen, run)
	var replacement := _first(run, "replace:")
	await _select(screen, run, replacement, language + ": reward replacement")
	check(_named(screen, "BookChangePreview") != null, language + ": a picked page shows the exchange")
	await _capture("expedition-v10-replacement-" + language)
	captured.clear()
	_exit(screen).pressed.emit()
	check(captured == ["back"] and run.choose("back"), language + ": a pending reward can be cancelled by its fixed button")
	run.keystones.append("prismatic_quill")
	run.gold = 0
	await _show(screen, run)
	var redraw := _offer(screen, _option(run, "reroll_reward"))
	check(redraw != null and not redraw.closed and int(redraw.spec.gold) == 0, language + ": Prismatic Quill visibly makes the redraw free")
	run.keystones.append("blood_crown")
	await _show(screen, run)
	check(_option(run, "recover_reward").is_empty() and _named(screen, "Choice_recover_reward") == null, language + ": Blood Crown removes recovery without leaving a stale offer")
	await _elite_gate_checks(screen, profile, language)
	await _keystone_route_checks(screen, profile, language)

func _elite_gate_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var early := _new(profile, 1021, 10)
	check(_enter_kind(early, "elite") and early.phase == "elite_gate", language + ": an Act I elite opens its challenge gate")
	if early.phase != "elite_gate": return
	await _show(screen, early)
	_check_room(screen, language + ": challenge gate")
	await _capture("expedition-v10-elite-gate-act1-" + language)
	check(screen._stage.find_children("GateOpponent", "", true, false).size() == 1, language + ": the opponent is pictured once, not once per challenge")
	var locked := _option(early, "elite:fortified")
	var offer := _offer(screen, locked)
	var reason := str(locked.get("disabled_reason", locked.get("reason", "")))
	check(offer != null and offer.closed and not offer.spec.has("table") and not reason.is_empty() and screen.finding(reason), language + ": Fortified is visibly locked in Act I and says when it unlocks")
	offer.pressed.emit()
	await _frames()
	check(_named(screen, "InspectElite_fortified") == null and _commit(screen).disabled, language + ": a locked challenge opens no empty inspection and cannot be accepted")
	var run := _new(profile, 1021, 10)
	check(_enter_kind(run, "boss") and _win(run) and _settle_room(run) and run.act == 2, language + ": the first guardian leads to Act II before testing all challenge profiles")
	check(_enter_kind(run, "elite") and run.phase == "elite_gate", language + ": an Act II elite opens all challenge profiles")
	if run.phase != "elite_gate": return
	var usual := run.elite_preview(run.current, "standard")
	for option: Dictionary in run.choices():
		var description := str(option.get("description", ""))
		check(not description.is_empty() and not description.contains("%d") and not description.contains("%%"), language + ": elite risk and reward copy is fully formatted")
	for variant: String in ["standard", "overcharged", "fortified"]:
		await _show(screen, run)
		if variant == "standard": await _capture("expedition-v10-elite-gate-" + language)
		var expected := run.elite_preview(run.current, variant)
		var way := _offer(screen, _option(run, "elite:" + variant))
		var table: Array = way.spec.get("table", [])
		check(table.size() == 3 and table[0][1] == str(expected.health) and table[1][1] == str(expected.level) and table[0][2] == int(expected.health) - int(usual.health) and table[1][2] == int(expected.level) - int(usual.level), language + ": " + variant + " compares the exact life and level")
		await _select(screen, run, _option(run, "elite:" + variant), language + ": " + variant + " challenge")
		var before := run.snapshot()
		var inspect := _named(screen, "InspectElite_" + variant) as Button
		check(inspect != null, language + ": " + variant + " can be inspected before committing")
		if inspect == null: continue
		inspect.pressed.emit()
		await _frames()
		check(screen.finding(screen._text("%d life · level %d", "%d здоровья · ур. %d") % [expected.health, expected.level]), language + ": " + variant + " preview shows the exact opponent")
		_exit(screen).pressed.emit()
		await _frames()
		check(run.snapshot() == before and screen._view_variant.is_empty() and str(screen._selected.get("id", "")) == "elite:" + variant, language + ": inspection returns to the same challenge without committing it")
	var chosen := run.elite_preview(run.current, "overcharged")
	await _show(screen, run)
	await _take(screen, run, _option(run, "elite:overcharged"), language + ": overcharged challenge")
	check(run.choose("elite:overcharged"), language + ": the inspected overcharged challenge can be accepted")
	var duel := run.build_battle()
	check(duel != null and duel.heroes[1].health == chosen.health and duel.heroes[1].level == chosen.level, language + ": accepted elite stats match the inspection")

func _keystone_route_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1022, 10)
	check(_enter_kind(run, "boss") and _win(run) and run.phase == "keystone_reward", language + ": the first guardian opens its distinct keystone reward")
	if run.phase != "keystone_reward": return
	await _show(screen, run)
	await _capture("expedition-v10-keystone-" + language)
	_check_room(screen, language + ": guardian legacy")
	_check_all_offered(screen, run, language + ": guardian legacy")
	var choice := _first_enabled(run)
	await _take(screen, run, choice, language + ": guardian legacy")
	check(screen.finding(str(choice.description)), language + ": guardian rewards expose their full effect before commitment")
	check(run.choose(choice.id) and run.phase == "reward", language + ": a guardian legacy leads into the spell reward")
	await _show(screen, run)
	screen._show_book(true, "gear")
	await _frames()
	for item: Dictionary in run.keystone_details(): check(screen.finding(item.title) and screen.finding(item.description), language + ": claimed guardian legacy is explained in the book")
	run.choose("skip")
	if not run.keystones.has("wayfarer_compass"): run.keystones.append("wayfarer_compass")
	check(run.choose_node(run.available()[0]) and _settle_room(run), language + ": Compass route reaches a real next-floor fork")
	var detour := ""
	for id: String in run.available():
		if run.is_detour(id): detour = id
	check(not detour.is_empty(), language + ": Compass exposes a disconnected next-floor choice")
	if detour.is_empty(): return
	await _show(screen, run)
	await _capture("expedition-v10-compass-" + language)
	var medal := screen._road.medal_of(detour)
	check(medal != null and medal.detour, language + ": Compass detour is marked on the map")
	medal.pressed.emit()
	await _frames()
	check(screen.finding(screen._detour_hint()) and not _commit(screen).disabled, language + ": Compass detour shows its cost and can be taken")
	check(run.choose_node(detour) and _settle_room(run), language + ": selecting the marked detour uses the real route action")
	await _show(screen, run)
	for effect: String in run.journey_effects(): check(screen.finding(effect), language + ": route effects include the settled Compass state")

# --- Version 11: the reserve and the workshop ----------------------------------

func _v11_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1101, 11)
	while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
	run.deck.assign(["STRT", "STRT", "KBWR", "KBSH", "ORWR", "ZAPP", "FRWA", "FRST"])
	run.reserve.assign(["ZAPP", "KBSH"])
	await _show(screen, run)
	_check_map(screen, language + ": v11 route")
	var before := run.snapshot()
	var metrics := screen._book_metrics(run.deck)
	check(metrics.pages == 8 and metrics.creatures == 5 and metrics.sorceries == 3 and metrics.enchantments == 0, language + ": book guidance counts active copies by printed class")
	check(metrics.cheap_creatures == 3 and metrics.curve == [3, 2, 2, 1] and is_equal_approx(float(metrics.average), 2.625), language + ": base-cost curve and low-cost creature count match the fixture pages")
	check(metrics.charges == 16 and metrics.copies.STRT == 2 and run.snapshot() == before, language + ": reserve pages add no charges and inspecting composition is read-only")
	check(screen._owned_context("ZAPP").contains("2 / 4") and not screen._study_context("STRT").is_empty(), language + ": card context distinguishes ownership and school membership")
	run._training.PRVD = 1
	check(screen._book_metrics(run.deck).charges == 32, language + ": displayed capacity follows the actual trained Providence charges")
	run._training.clear()
	check(screen._dock.find_children("Page_*", "", true, false).size() == run.deck.size() and screen._dock.find_children("Reserve_*", "", true, false).size() == run.reserve.size(), language + ": the whole book and the reserve lie under the map")
	var old_tooltip: Variant = profile.tables.CombatSpells.STRT.get("ToolTip")
	profile.tables.CombatSpells.STRT.ToolTip = "Fixture spell description for keyboard inspection."
	screen._show_book(true)
	await _frames()
	var curve := _named(screen, "BookCostCurve")
	check(curve != null and _named(screen, "HeroDetails") != null, language + ": the book opens as its cost curve beside the hero")
	var page := _named(screen, "BookPage_STRT") as Button
	check(page != null and page.count == 2 and page.focus_mode == Control.FOCUS_ALL, language + ": copies are stacked, counted and open to the keyboard")
	if page != null:
		page.pressed.emit()
		await _frames()
		check(screen.finding("Fixture spell description for keyboard inspection."), language + ": picking a page reads its description")
	var stored := _named(screen, "Reserve_0") as Button
	stored.pressed.emit()
	await _frames()
	check(screen.finding(screen._text("In reserve", "В запасе")), language + ": a stored page says that it is not drawn in duels")
	await _capture("expedition-v11-book-" + language)
	check(run.snapshot() == before, language + ": reading the book changes nothing")
	screen._show_book(false)
	await _frames()
	if old_tooltip == null: profile.tables.CombatSpells.STRT.erase("ToolTip")
	else: profile.tables.CombatSpells.STRT.ToolTip = old_tooltip
	await _v11_reward_checks(screen, profile, language)
	await _v11_reserve_checks(screen, profile, language)
	await _v11_crafting_checks(screen, profile, language)
	await _library_checks(screen, _v11_event(profile, ELExpeditionRun.LIBRARY_EVENT), language)

func _v11_reward_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1102, 11)
	check(_enter_kind(run, "fight") and _win(run), language + ": v11 reaches an actual spell reward")
	await _show(screen, run)
	var incoming := _first(run, "card:")
	await _select(screen, run, incoming, language + ": v11 reward")
	_offer(screen, incoming).grab_focus()
	var before := run.snapshot()
	screen._show_book(true)
	await _frames()
	screen._show_book(false)
	await _frames()
	var focused := root.gui_get_focus_owner()
	check(str(screen._selected.get("id", "")) == str(incoming.id) and focused == _offer(screen, incoming) and run.snapshot() == before, language + ": reading the book keeps the chosen offer and its focus")
	check(run.choose(incoming.id), language + ": a reward spell can be selected for active or reserve placement")
	await _show(screen, run)
	_check_room(screen, language + ": v11 placement")
	var add := _option(run, "add")
	var hold := _option(run, "reserve_add")
	var added := screen._change_preview(add)
	var stored := screen._change_preview(hold)
	check(not added.is_empty() and added.active.size() == run.deck.size() + 1 and added.reserve == run.reserve, language + ": add preview increases only the active book")
	check(not stored.is_empty() and stored.active == run.deck and stored.reserve == [run.pending_card], language + ": reserve placement preview leaves active capacity unchanged")
	await _select(screen, run, add, language + ": add to book")
	check(_has_text(_named(screen, "BookChangePreview"), screen._change_text(added, false)), language + ": adding shows its effect first")
	var ledger := _named(screen, "BookLedger")
	check(ledger != null and ledger.rows.any(func(row: Array) -> bool: return str(row[1]) == str(run.deck.size()) and str(row[2]) == str(run.deck.size() + 1)), language + ": the ledger between the cards counts the new page")
	await _capture("expedition-v11-placement-" + language)
	await _take(screen, run, hold, language + ": keep in reserve")
	check(_has_text(_named(screen, "BookChangePreview"), screen._change_text(stored, false)), language + ": storing shows its effect first")
	check(run.choose("reserve_add") and run.deck == stored.active and run.reserve == stored.reserve and run.phase == "map", language + ": actual reward storage matches the preview")
	await _show(screen, run)
	check(_named(screen, "EncounterOutcome") != null and screen.finding(run.outcome_details().description), language + ": the map reports the core's actual result")

func _v11_reserve_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	for haven: bool in [false, true]:
		var place := "Haven" if haven else "camp"
		var run := _new(profile, 1103 + int(haven), 11)
		if haven:
			while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
			run._reset(profile, run.preset, run.seed_value, 3)
			run.health = run.max_health
		check(_enter_kind(run, "boss" if haven else "rest"), language + ": reserve exchange reaches the " + place)
		run.reserve.assign([_spare(run)])
		run.gold = 999
		await _show(screen, run)
		var prepare := _first(run, "swap_select:")
		await _take(screen, run, prepare, language + ": stored page at the " + place)
		_named(screen, "Reserve_0").pressed.emit()
		await _frames(2)
		check(str(screen._selected.get("id", "")) == str(prepare.id), language + ": the stored page itself also starts the exchange")
		var gold := run.gold
		check(run.choose(prepare.id) and run.gold == gold, language + ": choosing a reserved page does not charge for the exchange")
		await _show(screen, run)
		_check_room(screen, language + ": exchange")
		captured.clear()
		_escape(screen)
		check(captured == ["back"] and str(screen._exit().id) == "back", language + ": Escape and Back cancel a pending reserve selection")
		var exchange := _first(run, "swap_with:")
		var preview := screen._change_preview(exchange)
		check(preview.active.size() == run.deck.size() and preview.reserve.size() == 1, language + ": exchange preview keeps both inventory sizes")
		await _take(screen, run, exchange, language + ": reserve exchange")
		check(_has_text(_named(screen, "BookChangePreview"), screen._change_text(preview, false)), language + ": the exchange shows both active and reserve changes")
		check(run.choose(exchange.id) and run.deck == preview.active and run.reserve == preview.reserve and run.gold == gold - int(exchange.get("cost", 0)), language + ": actual exchange matches both books and the displayed price")
		await _show(screen, run)
		if not haven:
			check(run.phase == "map" and _named(screen, "EncounterOutcome") != null, language + ": exchanging at a v11 camp consumes that visit and shows its result")
			continue
		var used := _offer(screen, _option(run, "swap_select:0"))
		check(run.phase == "haven" and used != null and used.closed and str(screen._exit().id) == "enter_guardian", language + ": the paid Haven exchange stays visible as spent and restores the exit")
		var purchase := _first(run, "buy_card:")
		gold = run.gold
		check(not purchase.is_empty() and run.choose(purchase.id), language + ": Haven stock can still be bought after the exchange")
		await _show(screen, run)
		check(not _option(run, "add").is_empty() and not _first(run, "replace:").is_empty() and _option(run, "reserve_add").is_empty() and screen._reserve_options().is_empty(), language + ": a Haven purchase offers active placement without unusable reserve storage")
		check(run.choose("back") and run.gold == gold, language + ": Haven placement can be cancelled without payment")
	var removal := _new(profile, 1105, 11)
	check(_enter_kind(removal, "rest"), language + ": a camp removal can be reviewed")
	await _show(screen, removal)
	_named(screen, "Group_remove").pressed.emit()
	await _frames()
	var offer := _first(removal, "remove:")
	await _select(screen, removal, offer, language + ": v11 removal")
	var expected := screen._change_preview(offer)
	check(_named(screen, "BookChangePreview") != null and expected.active.size() == removal.deck.size() - 1 and screen._book_metrics(expected.active).charges == screen._book_metrics(removal.deck).charges - removal.charges_per_page(), language + ": removing one page previews the exact lost duel charges")

func _spare(run: ELExpeditionRun) -> String:
	for code: String in run._eligible_spells():
		if code not in run.deck: return code
	return run._eligible_spells()[0]

func _v11_crafting_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	for event_index: int in [1, 7, ELExpeditionRun.ANVIL_EVENT]: await _craft_checks(screen, _v11_event(profile, event_index), event_index, language)

func _craft_checks(screen: ELExpeditionScreen, run: ELExpeditionRun, event_index: int, language: String) -> void:
	check(run != null, language + ": a crafting event has a real seeded route")
	if run == null: return
	run.gold = 999
	run.health = run.max_health
	await _show(screen, run)
	_check_room(screen, language + ": workshop")
	_named(screen, "Group_craft_select").pressed.emit()
	await _frames()
	var source := _first(run, "craft_select:")
	await _take(screen, run, source, language + ": crafting source")
	var gold := run.gold
	var life := run.health
	var book := run.deck.duplicate()
	check(run.choose(source.id) and run.deck == book and run.gold == gold and run.health == life, language + ": choosing a crafting source spends no page, gold, or life")
	await _show(screen, run)
	_check_room(screen, language + ": recipes")
	check(_named(screen, "CraftSource") != null, language + ": the page given up stands beside what it can become")
	var recipe := _first(run, "craft:")
	var preview := screen._change_preview(recipe)
	await _select(screen, run, recipe, language + ": recipe")
	check(_has_text(_named(screen, "BookChangePreview"), screen._change_text(preview, false)) and run.deck == book, language + ": the recipe shows the change without making it")
	var consume := 2 if event_index == ELExpeditionRun.ANVIL_EVENT else 1
	check(preview.active.size() == book.size() - consume + 1 and preview.reserve == run.reserve, language + ": the recipe preview consumes the specified number of active pages")
	check(_commit(screen).text == (screen._text("Combine two copies", "Объединить две копии") if consume > 1 else screen._text("Rewrite spell", "Переписать заклинание")), language + ": the button names the actual craft")
	if event_index == 1: check(screen.finding(screen._text("Life %d → %d", "Здоровье %d → %d") % [life, life - 3]), language + ": Mirror shows its actual life payment")
	if event_index == ELExpeditionRun.ANVIL_EVENT: await _capture("expedition-v11-anvil-" + language)
	captured.clear()
	_escape(screen)
	check(captured == ["back"], language + ": Escape can cancel the pending crafting source")
	check(run.choose(recipe.id) and run.deck == preview.active and run.reserve == preview.reserve and run.gold == gold - int(recipe.get("cost", 0)) and run.health == life - int(recipe.get("life_cost", 0)), language + ": committed recipe matches the preview and its exact payment")
	await _show(screen, run)
	check(_named(screen, "EncounterOutcome") != null and screen.finding(run.outcome_details().description), language + ": completed crafting reports the settled outcome")

func _library_checks(screen: ELExpeditionScreen, run: ELExpeditionRun, language: String) -> void:
	check(run != null, language + ": the Abandoned Library is reachable")
	if run == null: return
	await _show(screen, run)
	var offered := _first(run, "library_card:")
	await _take(screen, run, offered, language + ": Library page")
	var others: Array[String] = []
	for code: String in run._eligible_spells():
		if code != offered.card and others.size() < 2: others.append(code)
	run.reserve.assign(others)
	check(run.choose(offered.id), language + ": a Library page opens its placement")
	await _show(screen, run)
	check(_option(run, "reserve_add").is_empty() and screen._reserve_options().size() == 2, language + ": a full reserve can only trade one of its two pages")
	var replace := _first(run, "reserve_replace:")
	var preview := screen._change_preview(replace)
	check(preview.active == run.deck and preview.reserve.size() == 2, language + ": reserve replacement leaves the active book alone")
	await _take(screen, run, replace, language + ": reserve replacement")
	check(_has_text(_named(screen, "BookChangePreview"), screen._change_text(preview, false)), language + ": reserve replacement says what stays unchanged")
	check(run.choose(replace.id) and run.deck == preview.active and run.reserve == preview.reserve, language + ": the actual reserve replacement matches its preview")

# --- Version 12: camps, merchants and havens reopen -----------------------------

func _v12_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var meal := _v12_event(profile, 11)
	check(meal != null, language + ": v12 reaches a narrative encounter")
	if meal != null:
		await _show(screen, meal)
		check(_named(screen, "Scene") != null and screen.finding(str(meal.room_summary().description)), language + ": an encounter without cards shows its scene and story")
		_check_all_offered(screen, meal, language + ": encounter")
	await _v12_camp_checks(screen, profile, language)
	await _v12_merchant_checks(screen, profile, language)
	for event_index: int in [1, ELExpeditionRun.ANVIL_EVENT]: await _craft_checks(screen, _v12_event(profile, event_index), event_index, language)
	var library := _v12_event(profile, ELExpeditionRun.LIBRARY_EVENT)
	check(library != null and library.choose(_first(library, "library_card:").id), language + ": v12 Library page opens normal placement")
	await _show(screen, library)
	var preview := screen._change_preview(_option(library, "add"))
	await _take(screen, library, _option(library, "add"), language + ": Library page into the book")
	check(library.choose("add") and library.deck == preview.active and library.phase == "map", language + ": a Library spell can be used immediately without a later swap")
	await _v11_removal_regression(screen, profile, language)

func _v12_camp_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1202, 12)
	check(_enter_kind(run, "rest"), language + ": v12 camp is reachable")
	run.reserve.assign([_spare(run)])
	await _show(screen, run)
	_check_room(screen, language + ": v12 camp")
	check(_named(screen, "Group_remove") != null and screen._stage.find_children("Choice_remove_*", "", true, false).is_empty(), language + ": camp has one removal entry instead of its entire book")
	var unchanged := run.snapshot()
	_named(screen, "Group_remove").pressed.emit()
	await _frames()
	captured.clear()
	_escape(screen)
	await _frames()
	check(screen._group.is_empty() and captured.is_empty() and run.snapshot() == unchanged and root.gui_get_focus_owner() == _named(screen, "Group_remove"), language + ": Escape leaves the removal without spending the visit and returns the focus")
	for pass_index in 2:
		var prepare := _first(run, "swap_select:")
		var gold := run.gold
		check(not prepare.is_empty() and run.choose(prepare.id), language + ": free camp swap can be selected repeatedly")
		await _show(screen, run)
		var swap := _first(run, "swap_with:")
		var preview := screen._change_preview(swap)
		check(not swap.has("cost"), language + ": v12 camp swap has no gold fee")
		await _take(screen, run, swap, language + ": camp swap")
		check(_commit(screen).text == screen._text("Swap spells", "Обменять заклинания") and _named(screen, "PriceLine") == null, language + ": swap confirmation names the action and no price")
		check(run.choose(swap.id) and run.deck == preview.active and run.reserve == preview.reserve and run.gold == gold and run.phase == "rest", language + ": the free swap matches its preview and leaves the camp open")
		await _show(screen, run)
		check(_named(screen, "EncounterOutcome") != null and screen.finding(run.outcome_details().description), language + ": the unspent camp shows the completed swap")
		check(_offer(screen, _option(run, "forage")) != null and _named(screen, "Group_remove") != null, language + ": a main camp service remains available after rearranging")
	_named(screen, "Group_remove").pressed.emit()
	await _frames()
	var removal := _first(run, "remove:")
	var preview := screen._change_preview(removal)
	await _take(screen, run, removal, language + ": camp removal")
	check(_commit(screen).text == screen._text("Remove spell", "Удалить заклинание"), language + ": removal keeps its specific confirmation")
	var ledger := _named(screen, "BookLedger")
	check(ledger != null and ledger.spoken().contains("%d → %d" % [run.deck.size() * run.charges_per_page(), preview.active.size() * run.charges_per_page()]), language + ": removal shows the lost duel charges")
	check(run.choose(removal.id) and run.deck == preview.active and run.phase == "map", language + ": confirmed removal still consumes the main camp service")

func _v12_merchant_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1203, 12)
	check(_enter_kind(run, "shop"), language + ": v12 merchant is reachable")
	run.gold = 999
	run.health = maxi(1, run.max_health - 5)
	await _show(screen, run)
	var heal := _option(run, "shop_heal")
	var place := _offer(screen, heal).get_global_rect()
	await _take(screen, run, heal, language + ": merchant healing")
	_offer(screen, heal).grab_focus()
	check(run.choose("shop_heal"), language + ": healing is bought")
	await _show(screen, run)
	var bought := _offer(screen, _option(run, "shop_heal"))
	check(bought != null and bought.closed and bought.get_global_rect().is_equal_approx(place), language + ": bought stock keeps its place on the stage")
	check(root.gui_get_focus_owner() != null and screen.is_ancestor_of(root.gui_get_focus_owner()), language + ": buying keeps the keyboard focus on the screen")
	var purchase := _first(run, "buy_card:")
	_offer(screen, purchase).grab_focus()
	var gold := run.gold
	check(run.choose(purchase.id), language + ": merchant card opens its placement choice")
	await _show(screen, run)
	check(run.choose("back") and run.gold == gold, language + ": cancelling placement leaves gold unchanged")
	await _show(screen, run)
	check(_offer(screen, purchase) != null and not _offer(screen, purchase).closed, language + ": the cancelled purchase is still for sale")
	_named(screen, "Group_shop_remove").pressed.emit()
	await _frames()
	var removal := _first(run, "shop_remove:")
	await _take(screen, run, removal, language + ": merchant removal")
	check(_has_text(_named(screen, "PriceLine"), str(run.gold - int(removal.cost))), language + ": merchant removal keeps its price in sight")
	var haven := _new(profile, 1204, 12)
	while haven.phase in ["boon", "discipline", "folio"]: haven.choose(_first_enabled(haven).id)
	haven._reset(profile, haven.preset, haven.seed_value, 3)
	haven.health = haven.max_health
	check(_enter_kind(haven, "boss"), language + ": v12 Last Haven is reachable")
	haven.reserve.assign(["STRT", "ZAPP"])
	haven.gold = 0
	for pass_index in 2:
		var prepare := _first(haven, "swap_select:")
		check(not prepare.is_empty() and haven.choose(prepare.id), language + ": even an empty purse allows another Haven reserve swap")
		await _show(screen, haven)
		var swap := _first(haven, "swap_with:")
		await _take(screen, haven, swap, language + ": Haven swap")
		check(not swap.has("cost") and haven.choose(swap.id) and haven.gold == 0 and haven.phase == "haven", language + ": repeated Haven swaps are free and preserve final preparations")
		await _show(screen, haven)
		check(str(screen._exit().id) == "enter_guardian", language + ": Haven restores its exit after a swap")

## A version 11 save must keep its original, once-only paid removal.
func _v11_removal_regression(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var source := _new(profile, 1205, 11)
	check(_enter_kind(source, "shop"), language + ": legacy v11 merchant removal reaches a real shop")
	source.gold = 999
	var run := ELExpeditionRun.new()
	check(run.restore_snapshot(profile, source.snapshot()), language + ": the v11 merchant snapshot resumes under current rules")
	await _show(screen, run)
	_named(screen, "Group_shop_remove").pressed.emit()
	await _frames()
	var removal := _first(run, "shop_remove:")
	await _take(screen, run, removal, language + ": resumed v11 removal")
	var gold := run.gold
	var pages := run.deck.size()
	check(run.choose(removal.id) and run.deck.size() == pages - 1 and run.gold == gold - int(removal.cost), language + ": the resumed removal performs its exact original transaction")
	await _show(screen, run)
	var service := _named(screen, "Group_shop_remove") as ELExpeditionOffer
	check(run.phase == "shop" and service != null and service.closed, language + ": v11 merchant returns with its removal spent once")

# --- Reading, dragging, keys and window shapes -----------------------------------

func _view_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1301, 12)
	while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
	await _show(screen, run)
	var before := run.snapshot()
	screen._show_guardian(run.act)
	await _frames()
	var foe := run.guardian_at(run.act)
	var pages := screen._stage.find_children("FoePage_*", "", true, false)
	var kinds := {}
	for card: String in foe.cards: kinds[card] = true
	check(pages.size() == kinds.size(), language + ": the guardian's whole book is laid out by price")
	if not pages.is_empty():
		pages[0].pressed.emit()
		await _frames()
		check(screen.finding(ELEncyclopaedia.name(profile, pages[0].card)), language + ": an opponent's spell can be read")
	_named(screen, "SwitchGuardian").pressed.emit()
	await _frames()
	check(screen.finding(str(run.guardian_at(ELExpeditionRun.ACTS).title)), language + ": the final guardian can be scouted from the first act")
	_escape(screen)
	await _frames()
	check(screen._view.is_empty() and screen._road.visible and run.snapshot() == before, language + ": scouting changes nothing")
	for terminal: String in ["won", "lost"]:
		run.phase = terminal
		await _show(screen, run)
		_check_room(screen, language + ": " + terminal)
		check(_named(screen, "Verdict") != null and _named(screen, "JourneyLog") != null and _named(screen, "NewExpedition") != null and _named(screen, "RetryRoute") != null, language + ": the " + terminal + " screen shows the verdict, the road and what to do next")
	var tries: Array = []
	var count := func(): tries.append(1)
	screen.retried.connect(count)
	_named(screen, "RetryRoute").pressed.emit()
	await _frames()
	check(not screen._dialog.visible and tries.size() == 1, language + ": a finished journey's seed is repeated without a question")
	screen.retried.disconnect(count)
	run.phase = "map"
	check(_enter_kind(run, "fight") and run.phase == "battle", language + ": a fight can be entered from the map")
	await _show(screen, run)
	check(screen._road.visible and screen.finding(str(run.opponent_at(run.current).title)) and _commit(screen).disabled, language + ": a fight under way shows its opponent and cannot be entered twice")
	screen.show_run(run, "Fixture save error")
	await _frames()
	_check_room(screen, language + ": failed save")
	captured.clear()
	screen._commit()
	check(captured.is_empty() and _named(screen, "RetrySave") != null and _named(screen, "SaveMenu") != null and _commit(screen) == null, language + ": nothing but saving again or leaving is possible while a save is pending")

func _drag_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1302, 12)
	check(_enter_kind(run, "fight") and _win(run), language + ": dragging starts from a real reward")
	await _show(screen, run)
	var incoming := _first(run, "card:")
	var offer := _offer(screen, incoming)
	check(offer.cargo == str(incoming.id), language + ": a spell offer can be dragged")
	var target := _named(screen, "Page_2") as ELExpeditionDock.Page
	var cargo := {"expedition_offer": offer.cargo}
	check(target._can_drop_data(Vector2.ZERO, cargo) and not target._can_drop_data(Vector2.ZERO, "something else"), language + ": the book receives spells and nothing else")
	var before := run.snapshot()
	captured.clear()
	target._drop_data(Vector2.ZERO, cargo)
	await _frames(2)
	check(captured == [str(incoming.id)] and run.snapshot() == before and run.choose(incoming.id), language + ": dropping it asks for that spell")
	await _show(screen, run)
	check(str(screen._selected.get("id", "")).begins_with("replace:") and int(screen._selected.get("index", -1)) == 2 and not _commit(screen).disabled and run.pending_card == str(incoming.card), language + ": the page it fell on is picked, and the button still decides")

func _keyboard_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1303, 12)
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.pressed = true
	screen._input(key)
	await _show(screen, run)
	var focused := root.gui_get_focus_owner()
	check(focused is ELExpeditionOffer and focused.has_focus(true), language + ": with the keyboard, the first offer has a visible focus")
	var move := InputEventMouseMotion.new()
	screen._input(move)
	await _show(screen, run)
	focused = root.gui_get_focus_owner()
	check(focused != null and not focused.has_focus(true), language + ": with the mouse no offer looks chosen by itself")
	var offer := _first_enabled(run)
	_offer(screen, offer).pressed.emit()
	captured.clear()
	_escape(screen)
	check(screen._selected.is_empty() and captured.is_empty() and run.phase == "boon", language + ": Escape puts a picked offer down")
	var lefts: Array = []
	var count := func(): lefts.append(1)
	screen.left.connect(count)
	_escape(screen)
	check(lefts.is_empty(), language + ": Escape does not leave while a choice waits")
	while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
	await _show(screen, run)
	var asides: Array = []
	var aside := func(): asides.append(1)
	screen.set_aside.connect(aside)
	_escape(screen)
	check(asides.size() == 1 and lefts.is_empty(), language + ": Escape on the map goes back to the start page, not past it")
	screen.show_run(null)
	_escape(screen)
	check(asides.size() == 1 and lefts.size() == 1, language + ": Escape on the start page goes to the main menu")
	screen.set_aside.disconnect(aside)
	screen.left.disconnect(count)

## The same rooms in a narrow, a wide and a very large window.
func _shape_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var reward := _new(profile, 1304, 12)
	check(_enter_kind(reward, "fight") and _win(reward), language + ": window shapes use a real reward")
	var road := _new(profile, 1305, 12)
	while road.phase in ["boon", "discipline", "folio"]: road.choose(_first_enabled(road).id)
	for shape: Vector2i in [Vector2i(1024, 768), Vector2i(2560, 1080), Vector2i(3840, 2160)]:
		root.size = shape
		await _frames()
		for run: ELExpeditionRun in [null, reward, road]:
			await _show(screen, run)
			var label := "%s: %d×%d" % [language, shape.x, shape.y]
			_check_room(screen, label)
			if run == road: _check_map(screen, label)
	root.size = Vector2i(1280, 720)
	await _frames()

## Rules 17: the enemy of the last journey, the fallen hero, the Portal, and
## before a journey the daily road and the journeys behind.
func _wandering_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var ru := language == "ru"
	ELExpeditionLegacy.path = "user://expedition-legacy-ui-check.json"
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	var lost := _new(profile, 20261120, 17)
	_enter_kind(lost, "fight")
	var duel := lost.build_battle()
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 1
	duel.heroes[0].health = 0
	check(lost.resolve_battle(duel) and lost.phase == "lost", language + ": a journey is lost")
	ELExpeditionLegacy.note(lost)
	await _show(screen, lost)
	check(_named(screen, "Grudge") != null, language + ": the result says who will be waiting")
	await _show(screen, null)
	for view: String in ["daily", "history"]:
		var open := _named(screen, "Open_" + view) as Button
		check(open != null and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(open.get_global_rect()), "%s: %s is on the start page" % [language, view])
		open.pressed.emit()
		await _frames()
		check(screen._view == view and _exit(screen) != null, "%s: %s opens" % [language, view])
		if view == "daily":
			var daily_title := _commit(screen).text
			for pattern in ["Gear_*", "Page_0"]:
				var items := screen._dock.find_children(pattern, "Button", true, false)
				check(not items.is_empty(), language + ": daily dock has " + pattern)
				if items.is_empty(): continue
				(items[0] as Button).pressed.emit()
				await _frames()
				check(_commit(screen).text == daily_title, language + ": daily action survives " + pattern)
			var dates: Array[String] = []
			screen.daily_started.connect(func(date: String): dates.append(date), CONNECT_ONE_SHOT)
			if ELExpeditionRun.has_open_save(): check(not _commit(screen).disabled, language + ": the daily road can be taken")
			else:
				_commit(screen).pressed.emit()
				check(dates == [ELExpeditionDaily.today()], language + ": the daily road starts for today")
		else:
			check(_named(screen, "Past_0") != null and _named(screen, "PastResult") != null, language + ": the lost journey is listed")
			(_named(screen, "Page_0") as Button).pressed.emit()
			await _frames()
			check(str(screen._selected.get("kind", "")) == "page", language + ": a page of an old book can be read")
		_escape(screen)
		await _frames()
		check(screen._view.is_empty(), "%s: Esc closes %s" % [language, view])
	var run := ELExpeditionRun.new()
	check(run.create(profile, "ExpeditionFixtureRed", 20261121, 17, "standard", {"nemesis": ELExpeditionLegacy.nemesis(profile)}) and not run.nemesis.is_empty(), language + ": the enemy comes along")
	while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
	await _show(screen, run)
	var room := run._returning_room()
	var medal := screen._road.medal_of(room)
	check(medal != null and medal.caption() == ("Вернувшийся враг" if ru else "Returning enemy") and medal.returning, language + ": the road marks the returning enemy")
	screen._select({"kind": "room", "id": room})
	await _frames()
	check(_named(screen, "ReturningEnemy") != null, language + ": the scout explains who it is")
	run.current = room
	run.visited.assign([room])
	run.phase = "battle"
	check(_win(run) and run.phase == "fallen", language + ": the enemy falls")
	await _show(screen, run)
	check(_named(screen, "FallenBook") != null and _exit(screen) != null, language + ": the fallen hero's book is open")
	var card := ""
	for option: Dictionary in run.choices():
		if str(option.id).begins_with("fallen:") and not bool(option.get("disabled", false)): card = str(option.card)
	var page := _named(screen, "FallenPage_" + card) as Button
	check(page != null, language + ": its pages can be picked")
	page.pressed.emit()
	await _frames()
	captured.clear()
	_commit(screen).pressed.emit()
	check(captured == ["fallen:" + card], language + ": taking one asks for exactly that page")
	run.choose("fallen:" + card)
	await _show(screen, run)
	check(_named(screen, "Choice_add") != null, language + ": and then for its place")
	# The same enemy, after winning too often, comes to help instead.
	var often := ELExpeditionLegacy.nemesis(profile)
	often.losses = ELExpeditionRun.ADVICE_AFTER
	var helped := ELExpeditionRun.new()
	check(helped.create(profile, "ExpeditionFixtureRed", 20261121, ELExpeditionRun.SAVE_VERSION, "standard", {"nemesis": often}), language + ": a journey with a helper begins")
	while helped.phase in ["boon", "discipline", "folio"]: helped.choose(_first_enabled(helped).id)
	check(helped.phase == "adviser", language + ": the helper waits at the start")
	await _show(screen, helped)
	check(_named(screen, "Adviser") != null and _named(screen, "AdviserStory") != null and _exit(screen) != null, language + ": the helper speaks")
	if not helped.advice_cards().is_empty():
		var gift := "advice:" + helped.advice_cards()[0]
		await _take(screen, helped, _first(helped, gift), language + " Helper")
		helped.choose(gift)
		await _show(screen, helped)
		check(_named(screen, "Choice_add") != null, language + ": the gift gets its place")
		helped.choose("add")
	else: helped.choose("advice_leave")
	check(helped.phase == "map", language + ": and the journey begins")
	var gate := _new(profile, 20261122, 17)
	gate._reset(profile, gate.preset, gate.seed_value, 3)
	gate.shards.assign(ELExpeditionRun.SHARDS)
	gate.current = str(gate.route().back()[0].id)
	gate.phase = "portal"
	await _show(screen, gate)
	await _take(screen, gate, _first(gate, "portal_enter"), language + " Portal")
	gate.choose("portal_enter")
	await _show(screen, gate)
	check(gate.act == 4 and screen._road.visible, language + ": the road goes on beyond the Portal")
	DirAccess.remove_absolute(ELExpeditionLegacy.path)

## Pointing at a relic lights up the cards it works on, and its words answer.
func _reach_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 91, ELExpeditionRun.SAVE_VERSION)
	while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
	run.relics.append_array(["spiked_gauntlet", "duelists_crest"])
	await _show(screen, run)
	var pages := screen._dock.get_children().filter(func(node: Node) -> bool: return node is ELExpeditionDock.Page and not node.card.is_empty())
	check(pages.all(func(page: Node) -> bool: return page.reached == -1), language + ": no card is marked at first")
	screen._dock.gear_pointed.emit("relic", "spiked_gauntlet", true)
	check(pages.all(func(page: Node) -> bool: return page.reached == int(ELExpeditionBuilds.is_creature(profile, page.card))), language + ": the gauntlet marks the creatures")
	screen._dock.gear_pointed.emit("relic", "spiked_gauntlet", false)
	check(pages.all(func(page: Node) -> bool: return page.reached == -1), language + ": and no longer once the pointer leaves")
	screen._select({"kind": "gear", "gear": "relic", "id": "duelists_crest"})
	await _frames(4)
	var words := screen.find_child("Keywords", true, false) as ELExpeditionKeywords
	var lines := get_nodes_in_group(ELExpeditionKeywords.GROUP).filter(func(node: Node) -> bool: return node is ELExpeditionKeywords.Words and not node._areas.is_empty())
	check(not lines.is_empty(), language + ": its text has underlined words")
	if not lines.is_empty():
		words.forced = lines[0].get_global_transform() * (lines[0]._areas[0][0] as Rect2).get_center()
		await _frames(3)
		check(words._panel.visible and words._shown.size() == 1 and words._shown[0] == lines[0]._areas[0][1], language + ": the word under the pointer is explained")
		check(Rect2(Vector2.ZERO, screen.size).encloses(words._panel.get_rect()), language + ": within the window")
	words.forced = Vector2.INF
	await _frames(2)
	check(not words._panel.visible, language + ": and only while asked")

func _option(run: ELExpeditionRun, id: String) -> Dictionary:
	for option: Dictionary in run.choices():
		if option.id == id: return option
	return {}

func _v11_option_prefix(run: ELExpeditionRun, prefix: String) -> Dictionary:
	for option: Dictionary in run.choices():
		if str(option.id).begins_with(prefix) and not bool(option.get("disabled", false)): return option
	return {}

func _v11_event(profile: ELProfile, event_index: int) -> ELExpeditionRun:
	for seed in 96:
		var run := _new(profile, 1110 + seed, 11)
		if not _path_to_kind(run, "event", event_index).is_empty() and _enter_kind(run, "event", event_index): return run
	return null

func _v12_event(profile: ELProfile, event_index: int) -> ELExpeditionRun:
	for seed in 96:
		var run := _new(profile, 1210 + seed, 12)
		if not _path_to_kind(run, "event", event_index).is_empty() and _enter_kind(run, "event", event_index): return run
	return null

func _new(profile: ELProfile, seed := 20261120, version := 9, challenge := "standard") -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	if not run.create(profile, "ExpeditionFixtureRed", seed, version, challenge):
		check(false, "Create current Expedition: " + run.error)
		return null
	return run

func _first_enabled(run: ELExpeditionRun) -> Dictionary:
	for option: Dictionary in run.choices():
		if not bool(option.get("disabled", false)): return option
	return {}

func _path_to_kind(run: ELExpeditionRun, kind: String, event_index := -1) -> Array[String]:
	var paths := {}
	for row: Array in run.route():
		for node: Dictionary in row:
			if node.floor == 1: paths[node.id] = [node.id]
			if not paths.has(node.id): continue
			if node.kind == kind and (event_index < 0 or int(node.get("event", -1)) == event_index):
				var result: Array[String] = []
				result.assign(paths[node.id])
				return result
			for next: String in node.next:
				if not paths.has(next): paths[next] = paths[node.id] + [next]
	return []

func _enter_kind(run: ELExpeditionRun, kind: String, event_index := -1) -> bool:
	if run == null: return false
	while run.phase in ["boon", "discipline", "folio"]:
		if not run.choose(_first_enabled(run).id): return false
	var path := _path_to_kind(run, kind, event_index)
	if path.is_empty(): return false
	for id: String in path:
		if not run.choose_node(id): return false
		if id == path.back(): return true
		if not _settle_room(run): return false
	return false

func _win(run: ELExpeditionRun) -> bool:
	if run.phase != "battle": return false
	var duel := run.build_battle()
	if duel == null: return false
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 0
	duel.heroes[0].health = mini(run.max_health, maxi(1, run.health))
	duel.heroes[1].health = 0
	return run.resolve_battle(duel)

func _settle_room(run: ELExpeditionRun) -> bool:
	for attempt in 8:
		if run.phase == "map": return true
		if run.phase == "battle":
			if not _win(run): return false
			continue
		var selected := _first_enabled(run)
		for option: Dictionary in run.choices():
			if option.id in ["leave", "skip", "skip_relic", "heal"] and not bool(option.get("disabled", false)):
				selected = option
				break
		if selected.is_empty() or not run.choose(selected.id): return false
	return run.phase == "map"

func _has_text(node: Node, fragment: String) -> bool:
	if node == null: return false
	if (node is Label or node is Button) and str(node.text).contains(fragment): return true
	for child: Node in node.get_children():
		if _has_text(child, fragment): return true
	return false

func _capture(name: String) -> void:
	var folder := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="): folder = arg.trim_prefix("--screenshots=")
	if folder.is_empty(): return
	await _frames()
	var image := root.get_texture().get_image()
	if image == null or image.is_empty(): return
	DirAccess.make_dir_recursive_absolute(folder)
	image.save_png(folder.path_join(name + ".png"))

func _finish() -> void:
	check(checks >= 50, "The complete UI suite executed in both languages")
	check(languages_completed == 2, "Both language passes reached completion")
	print("EXPEDITION UI: %d checks, %d failure(s)" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
