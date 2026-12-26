extends "expedition_power_ui_check.gd"
## Focused v14 UI checks. Uses synthetic tables and real Expedition choices;
## does not run either inherited suite or touch a player's checkpoint.
## godot --headless --path game --script ../tools/expedition_opening_ui_check.gd

const OPENING_FOLDER := "user://expedition_opening_ui_check"

func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i.ZERO
	var profile := Fixture.profile_at(OPENING_FOLDER)
	check(profile != null, "Synthetic opening-spell UI profile is available")
	if profile == null:
		_finish()
		return
	_add_power_metadata(profile)
	for language: String in ["en", "ru"]:
		OS.set_environment("DEMIURGES_LANGUAGE", language)
		ELRemakeText.use(profile)
		var screen := ELExpeditionScreen.new()
		root.add_child(screen)
		screen.build(profile)
		screen.choice_made.connect(func(id: String): captured.append(id))
		await _opening_camp_checks(screen, profile, language)
		await _opening_camp_toggle_checks(screen, profile, language)
		await _opening_haven_checks(screen, profile, language)
		await _opening_shrine_checks(screen, profile, language)
		await _opening_change_checks(screen, profile, language)
		await _opening_route_checks(screen, profile, language)
		await _opening_legacy_checks(screen, profile, language)
		screen.queue_free()
		await _frames()
		languages_completed += 1
	OS.unset_environment("DEMIURGES_LANGUAGE")
	ELRemakeText.release()
	Fixture.clean(OPENING_FOLDER)
	_finish()

func _opening_camp_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1401, 14)
	check(_enter_kind(run, "rest"), language + ": opening-spell practice reaches a real camp")
	if run.phase != "rest": return
	run.reserve.assign([run.deck.back()])
	run.keystones.assign(["power_energy_barrier"])
	await _show(screen, run)
	_check_room(screen, language + ": v14 camp")
	_check_all_offered(screen, run, language + ": v14 camp")
	var free := _named(screen, "FreePreparation")
	var main := _named(screen, "CampServices")
	var swap := _offer(screen, _first(run, "swap_select:"))
	var toggle := _offer(screen, _option(run, "suppress_power:power_energy_barrier"))
	var service := _offer(screen, _option(run, "opening_select"))
	check(free != null and main != null and swap != null and toggle != null and free.position.y < swap.position.y and swap.position.y < main.position.y and toggle.position.y < main.position.y, language + ": free swaps and power preparation precede services that end camp")
	check(service != null and service.position.y > main.position.y, language + ": rehearsal is clearly a main camp service")
	if service == null: return
	var before := run.snapshot()
	await _take(screen, run, _option(run, "opening_select"), language + ": rehearsal")
	check(run.choose("opening_select"), language + ": the camp entry opens its selection")
	await _show(screen, run)
	_check_room(screen, language + ": opening spell selector at 720p")
	check(_named(screen, "PlacementStory") != null and _commit(screen).disabled, language + ": the selector explains the lesson and chooses nothing by itself")
	var unique := {}
	for option: Dictionary in run.choices():
		if str(option.id).begins_with("opening_spell:"): unique[str(option.card)] = true
	var active := {}
	for index in run.deck.size():
		active[run.deck[index]] = true
		check(screen._page_options().has(index), language + ": each page of the book can be the opening spell")
	check(unique == active, language + ": the selector offers each active spell")
	var selected := _first(run, "opening_spell:")
	await _select(screen, run, selected, language + ": opening spell")
	check(_commit(screen).text == screen._text("Prepare opening spell", "Подготовить стартовое заклинание") and screen.finding(str(selected.context)), language + ": the confirmation names the action and its cost to the camp")
	captured.clear()
	_escape(screen)
	check(captured == ["back"] and run.choose("back"), language + ": Escape cancels the selector through the core Back action")
	await _show(screen, run)
	check(run.snapshot() == before and _offer(screen, _option(run, "opening_select")) != null, language + ": cancellation preserves the original camp and its main action")
	check(run.choose("opening_select"), language + ": cancelled rehearsal remains available")
	await _show(screen, run)
	await _take(screen, run, selected, language + ": opening spell commit")
	check(run.choose(selected.id) and run.phase == "map" and run.opening_spell == selected.card and run.gold == int(before.gold), language + ": confirmation prepares the chosen spell and consumes exactly the camp action")
	await _show(screen, run)
	check(_marked(screen, run.opening_spell), language + ": the opening spell is marked in the book below")
	var page := _dock_card(screen, run.opening_spell)
	page.pressed.emit()
	await _frames()
	check(_named(screen, "OpeningSpellDetails") != null and screen.finding(run.opening_details().description), language + ": picking it explains opening slots, cost and charges")
	screen._show_book(true, "run")
	await _frames()
	check(_has_text(_named(screen, "BattleReadiness"), str(run.battle_preview().opening_line)), language + ": readiness names the prepared opening spell")
	screen._show_book(false)
	await _frames()

func _dock_card(screen: ELExpeditionScreen, card: String) -> ELExpeditionDock.Page:
	for page: ELExpeditionDock.Page in screen._dock.find_children("Page_*", "", true, false) + screen._dock.find_children("Reserve_*", "", true, false):
		if page.card == card: return page
	return null

func _marked(screen: ELExpeditionScreen, card: String) -> bool:
	for page: ELExpeditionDock.Page in screen._dock.find_children("Page_*", "", true, false):
		if page.card == card and page.marked: return true
	return false

func _opening_haven(profile: ELProfile) -> ELExpeditionRun:
	var run := _new(profile, 1402, 14)
	for chapter in 2:
		if not _enter_kind(run, "boss") or not _win(run) or not _settle_room(run): return null
	if not _enter_kind(run, "boss") or run.phase != "haven": return null
	return run

func _opening_haven_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _opening_haven(profile)
	check(run != null, language + ": rehearsal reaches the final Haven through three acts")
	if run == null: return
	run.opening_spell = run.deck[0]
	run.gold = 0
	await _show(screen, run)
	var entry := _option(run, "opening_select")
	var service := _offer(screen, entry)
	check(service != null and service.closed and int(service.spec.gold) == int(entry.cost), language + ": unaffordable Haven rehearsal remains visible with its price")
	service.pressed.emit()
	await _frames()
	check(_commit(screen).disabled and screen.finding(str(entry.get("reason", entry.get("disabled_reason", "")))) and not run.opening_selecting, language + ": an unaffordable rehearsal says why and cannot open")
	run.gold = 999
	check(run.choose("opening_select"), language + ": affordable Haven rehearsal opens")
	await _show(screen, run)
	check(str(screen._exit().id) == "back", language + ": the selector has a fixed Back without a premature final-battle exit")
	var current := _option(run, "opening_spell:" + run.opening_spell)
	captured.clear()
	_dock_card(screen, run.opening_spell).pressed.emit()
	await _frames()
	check(_commit(screen).disabled and screen.finding(str(current.get("reason", current.get("disabled_reason", "")))), language + ": the already-prepared spell explains why no purchase is needed")
	screen._commit()
	check(captured.is_empty(), language + ": the current opening spell cannot spend gold again")
	var selected := _first(run, "opening_spell:")
	var gold := run.gold
	await _take(screen, run, selected, language + ": Haven rehearsal")
	check(_has_text(_named(screen, "PriceLine"), screen._text("Gold %d → %d", "Золото %d → %d") % [gold, gold - int(selected.cost)]), language + ": Haven shows the actual charge before it is paid")
	check(run.choose(selected.id) and run.gold == gold - int(selected.cost) and run.phase == "haven" and run.opening_spell == selected.card, language + ": Haven charges once on the confirmed spell and stays open")
	await _show(screen, run)
	check(str(screen._exit().id) == "enter_guardian" and _marked(screen, run.opening_spell), language + ": Haven restores its final-battle action and marks the new opening spell")
	await _opening_toggle_checks(screen, run, language)

func _opening_camp_toggle_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1406, 14)
	check(_enter_kind(run, "rest"), language + ": free opening-preparation toggle reaches a camp")
	if run.phase != "rest": return
	# Controlled learned-page state; acquisition is exercised separately above.
	run.opening_spell = run.deck[0]
	await _opening_toggle_checks(screen, run, language)

func _opening_toggle_checks(screen: ELExpeditionScreen, run: ELExpeditionRun, language: String) -> void:
	var haven := run.phase == "haven"
	var place := "Haven" if haven else "camp"
	await _show(screen, run)
	var option := _option(run, "suppress_opening")
	var toggle := _offer(screen, option)
	check(toggle != null and not toggle.closed and not option.has("cost") and not option.has("card"), language + ": " + place + " offers a free opening toggle without another spell purchase")
	if toggle == null: return
	if not haven: check(toggle.position.y < _named(screen, "CampServices").position.y, language + ": opening preparation is grouped before consuming camp services")
	var before := run.snapshot()
	var stock := run._shop_bought.duplicate()
	var rect := toggle.get_global_rect()
	await _take(screen, run, option, language + ": " + place + " suppression")
	check(run.choose("suppress_opening"), language + ": " + place + " applies the suppression")
	await _show(screen, run)
	check(_offer(screen, _option(run, "prepare_opening")) != null and _offer(screen, _option(run, "prepare_opening")).get_global_rect().is_equal_approx(rect), language + ": " + place + " preserves the toggle's position")
	var detail := run.opening_details()
	check(run.opening_suppressed and not bool(detail.prepared) and not bool(detail.active) and run.opening_spell == str(before.opening_spell), language + ": setting aside preparation keeps the learned spell but removes its opening guarantee")
	check(_unspent(run, before, stock), language + ": " + place + " suppression preserves life, gold, book, reserve, stock and visit")
	_dock_card(screen, run.opening_spell).pressed.emit()
	await _frames()
	check(screen.finding(str(detail.status)) and screen.finding(str(detail.reason)), language + ": the page shows the exact set-aside status and reason")
	screen._show_book(true, "run")
	await _frames()
	check(_has_text(_named(screen, "BattleReadiness"), str(run.battle_preview().opening_line)), language + ": " + place + " readiness reports suppression")
	screen._show_book(false)
	await _frames()
	var resumed := ELExpeditionRun.new()
	check(resumed.restore_snapshot(run.profile, run.snapshot()) and resumed.snapshot() == run.snapshot(), language + ": " + place + " restores the exact suppressed preparation checkpoint")
	if resumed.phase != run.phase: return
	run = resumed
	check(run.choose("opening_select"), language + ": the resumed lesson can still inspect a different spell")
	await _show(screen, run)
	var current := _option(run, "opening_spell:" + run.opening_spell)
	_dock_card(screen, run.opening_spell).pressed.emit()
	await _frames()
	check(_commit(screen).disabled and screen.finding(str(current.reason)), language + ": relearning a suppressed spell is disabled with its free-preparation explanation")
	check(run.choose("back"), language + ": cancelling another lesson preserves the suppressed choice")
	await _show(screen, run)
	await _take(screen, run, _option(run, "prepare_opening"), language + ": " + place + " preparation")
	check(run.choose("prepare_opening") and not run.opening_suppressed and bool(run.opening_details().active), language + ": " + place + " prepares the learned spell again without buying another lesson")
	check(_unspent(run, before, stock) and (haven or not _option(run, "forage").is_empty()), language + ": free preparation leaves all resources and the main service available")

func _unspent(run: ELExpeditionRun, before: Dictionary, stock: Array) -> bool:
	return run.phase == str(before.phase) and run.gold == int(before.gold) and run.health == int(before.health) and run.deck == before.deck and run.reserve == before.reserve and run._shop_bought == stock

func _opening_event(profile: ELProfile) -> ELExpeditionRun:
	for seed in 128:
		var run := _new(profile, 1410 + seed, 14)
		if not _path_to_kind(run, "event", 17).is_empty() and _enter_kind(run, "event", 17): return run
	return null

func _opening_shrine_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _opening_event(profile)
	check(run != null, language + ": the scholar encounter is reachable on a real route")
	if run == null: return
	await _show(screen, run)
	var entry := _option(run, "opening_select")
	check(not entry.has("cost"), language + ": the scholar's lesson is offered without a gold fee")
	await _take(screen, run, entry, language + ": scholar's lesson")
	var gold := run.gold
	check(run.choose("opening_select"), language + ": the scholar opens the same safe selector")
	await _show(screen, run)
	var selected := _first(run, "opening_spell:")
	await _take(screen, run, selected, language + ": scholar's spell")
	check(screen.finding(str(selected.context)) and str(selected.context).contains("12"), language + ": confirmation states the forgone 12-gold alternative")
	check(run.choose(selected.id) and run.phase == "map" and run.gold == gold and run.opening_spell == selected.card, language + ": the free lesson prepares its spell instead of collecting the alternative gold")

func _opening_change_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1403, 14)
	check(_enter_kind(run, "rest"), language + ": opening-book changes reach a camp")
	if run.phase != "rest": return
	var card := run.deck[0]
	while run.deck.count(card) > 1: run.deck.erase(card)
	run.opening_spell = card
	var spare: String = run.deck.back()
	if spare == card: spare = run.deck[1]
	run.reserve.assign([spare])
	check(run.choose("swap_select:0"), language + ": reserve swap can select a real stored spell")
	await _show(screen, run)
	var swap := _option(run, "swap_with:%d" % run.deck.find(card))
	var preview := screen._change_preview(swap)
	var after := run.opening_details_for(preview.active, preview.reserve)
	await _select(screen, run, swap, language + ": opening spell to reserve")
	check(not bool(after.active) and bool(after.owned) and _has_text(_named(screen, "BookChangePreview"), str(after.reason)), language + ": swapping out the last active copy warns that preparation moves to reserve")
	check(run.choose(swap.id) and run.opening_spell == card and not bool(run.opening_details().active) and run.phase == "rest", language + ": reserve storage retains the selection without pretending it is battle-ready")
	await _show(screen, run)
	screen._show_book(true, "run")
	await _frames()
	check(screen.finding(str(run.opening_details().reason)), language + ": the book says how to restore the reserved opening spell")
	screen._show_book(false)
	await _frames()
	check(run.choose("swap_select:%d" % run.reserve.find(card)), language + ": the retained spell can be selected from reserve again")
	await _show(screen, run)
	swap = _first(run, "swap_with:")
	await _select(screen, run, swap, language + ": opening spell back")
	check(_has_text(_named(screen, "BookChangePreview"), screen._text("%s returns to your opening hand.", "%s снова будет в стартовой руке.") % ELEncyclopaedia.name(profile, card)), language + ": returning the page previews restoration of its opening guarantee")
	check(run.choose(swap.id) and bool(run.opening_details().active), language + ": returning the retained spell restores readiness for free")
	await _show(screen, run)
	_named(screen, "Group_remove").pressed.emit()
	await _frames()
	var removal := _option(run, "remove:%d" % run.deck.find(card))
	preview = screen._change_preview(removal)
	after = run.opening_details_for(preview.active, preview.reserve)
	await _select(screen, run, removal, language + ": opening spell removal")
	check(not bool(after.owned) and _has_text(_named(screen, "BookChangePreview"), str(after.reason)), language + ": removing the final owned copy previews the permanent loss of preparation")
	check(run.choose(removal.id) and run.opening_spell.is_empty(), language + ": final-copy removal clears the preparation exactly as warned")

func _opening_route_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1404, 14)
	check(_settle_room(run), language + ": v14 route navigation fixture starts")
	run.keystones.assign(["power_transfer_aspects", "power_energy_barrier"])
	run.opening_spell = run.deck[0]
	await _show(screen, run)
	_check_map(screen, language + ": v14 route")
	var id := str(run.available().back())
	var medal := screen._road.medal_of(id)
	medal.pressed.emit()
	await _frames()
	var inspect := _named(screen, "InspectRoom") as Button
	check(inspect != null, language + ": a reachable opponent can be inspected")
	if inspect == null: return
	inspect.grab_focus()
	var before := run.snapshot()
	inspect.pressed.emit()
	await _frames()
	_exit(screen).pressed.emit()
	await _frames()
	check(str(screen._selected.get("id", "")) == id and str(root.gui_get_focus_owner().name) == "InspectRoom" and run.snapshot() == before, language + ": leaving an inspection restores the room and the focus")

func _opening_legacy_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1405, 13)
	check(_enter_kind(run, "rest"), language + ": v13 compatibility fixture reaches camp")
	await _show(screen, run)
	check(_option(run, "opening_select").is_empty() and _named(screen, "FreePreparation") == null, language + ": v13 keeps its previous services")
	_check_all_offered(screen, run, language + ": v13 camp")
	screen._show_book(true, "run")
	await _frames()
	check(_named(screen, "OpeningSpellDetails") == null and screen._dock.find_children("Page_*", "", true, false).all(func(page: Node) -> bool: return not page.marked), language + ": v13 marks no opening spell")

func _finish() -> void:
	check(languages_completed == 2, "Both opening-spell UI language passes reached completion")
	print("EXPEDITION OPENING UI: %d checks, %d failure(s)" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
