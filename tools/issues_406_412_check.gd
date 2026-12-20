extends SceneTree
## Player reports #406, #407, #410, #411 and #412 (first game, the campaign's
## last step: the laboratory with free exchange, then the White Lord battles).
##
## - #406: the laboratory opens at once, with no "captured building" message.
## - #412: its cross is greyed out and Escape does not close it; the check
##   mark (even with nothing bought) goes on to the battles.
## - #411: no rune count shows on the book's spells, bought ones included.
## - #407: each White Lord battle opens with no pre-battle panel or dome; the
##   map fades to black first, and the second battle follows the first with
##   no experience box between them.
## - #410: a restart in the second battle goes back to the start of the first.
##
##   godot --headless --path game --script ../tools/issues_406_412_check.gd
##
## Needs the first game's files (user://profiles.json). Saves are restored.

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el1") or not profile.mount("el1", str(paths.el1)):
		print("SKIP: no first-game files configured (user://profiles.json)")
		quit(0)
		return
	var campaign := ELCampaign.new()
	campaign.load_campaign(profile, "Evil")
	var row := {}
	for scenario: Dictionary in campaign.scenarios:
		if str(scenario.file_name) == "mission171": row = scenario.duplicate()
	if row.is_empty():
		print("SKIP: the Evil campaign has no mission171")
		quit(0)
		return
	row.campaign = "Evil"
	var saves := _backup(ELSaveSlots.folder("el1"))
	var settings := ELSettings.new()
	settings.use_edition("el1")
	settings.values.show_tutorial = false
	settings.values.research_rules = true
	ELFirstTutorial.for_settings(settings).persist = false
	var dome := ELProfile.new()
	var map := ELAdventureView.new()
	if paths.has("el2") and dome.mount("el2", str(paths.el2)): map.dome_source = dome
	root.add_child(map)
	var requested: Array = []
	var black_at_open: Array = []
	map.encounter_requested.connect(func(a: int, b: int) -> void:
		requested.append([a, b])
		var shade: ColorRect = map.get("world_dim")
		black_at_open.append(shade.color.a if shade != null else -1.0))
	var built := map.build(profile, row, settings, 1)
	check(built, "the last step builds: " + map.error)
	if not built: return _finish(map, saves)
	await _wait(10)
	var state := map.state
	var director := map.director
	# #406
	check(map.first_shop != null, "the laboratory opens with the chapter")
	check(map.building_message == null and map.building_messages.is_empty(), "no capture message comes before or over it")
	if map.first_shop == null: return _finish(map, saves)
	var shop := map.first_shop
	check(ELFirstResearch.enabled(state) and shop.trade.problem().is_empty(), "research grants are included in the opening laboratory inventory")
	# #412
	check(shop.buttons.DeclineBuy.disabled, "its cross is greyed out")
	shop.cancel()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	map._unhandled_input(escape)
	await _wait(2)
	check(map.first_shop == shop and not shop.trade.finished, "neither the cross nor Escape closes it")
	# #411: buy a spell (not a cantrip) over the first slot.
	var hero := state.object(shop.trade.hero_id)
	var slot := 0
	var bought := ""
	for card: String in shop.trade.stock:
		if bought.is_empty() and not ELRunes.unlimited(profile, hero, card) and card != hero.cards[slot]: bought = card
	shop.pick = shop.trade.stock.find(bought)
	shop.buy()
	check(not bought.is_empty() and shop.trade.pending[slot] == bought and not shop.buttons.AcceptBuy.disabled and shop.trade.bill().values().all(func(v: Variant) -> bool: return int(v) == 0), "a spell is exchanged for free")
	check(int(shop.trade.uses[slot]) == ELRunes.FREE_EXCHANGE, "it takes the free exchange's endless runes")
	check(shop.book_uses(0).all(func(v: Variant) -> bool: return not ELRunes.shown(int(v))), "no spell in the book shows a rune count (%s)" % str(shop.book_uses(0)))
	requested.clear()
	shop.accept()
	await _wait(2)
	check(map.first_shop == null, "the check mark closes the laboratory")
	if not bought.is_empty(): check(hero.cards[slot] == bought, "the exchange is kept")
	# #407: the first battle.
	await _wait(2)
	check(not map.hud.precombat.visible, "no pre-battle panel for the first White Lord")
	check(not map.effects.effects.has(ELAdventureView.BATTLE_DOME), "no battle dome either")
	var started := Time.get_ticks_msec()
	while requested.is_empty() and Time.get_ticks_msec() - started < 3000: await process_frame
	var lords := {}
	for item: Dictionary in state.objects.values():
		if item.get("type") == "hero" and str(item.get("name", "")).begins_with("White Lord"): lords[item.name] = int(item.uid)
	check(requested.size() == 1 and int(requested[0][1]) == int(lords.get("White Lord I", -2)), "the first battle opens with White Lord I (%s)" % str(requested))
	check(not black_at_open.is_empty() and black_at_open[0] > 0.85 and black_at_open[0] < 0.95, "after the usual 15-tick count, the map nearly black (%.2f)" % (black_at_open[0] if not black_at_open.is_empty() else -1.0))
	if requested.is_empty() or director.encounter == null: return _finish(map, saves)
	var first: Dictionary = ELAdventureSave.new().encode(director, map.camera_state()).duplicate(true)
	# Win the first battle and come back through the real director.
	map.set_suspended(true)
	var battle: ELDuel = director.encounter.battle
	battle._declare_victory(director.encounter.player_side())
	requested.clear()
	black_at_open.clear()
	var experience := int(state.object(state.main_hero).get("experience", 0))
	check(director.finish_encounter(), "the first battle finishes: " + director.error)
	check(state.outcome.is_empty(), "winning the first battle does not end the chapter")
	check(int(state.object(state.main_hero).get("experience", 0)) > experience, "the hero still gains the experience (%d -> %d)" % [experience, int(state.object(state.main_hero).get("experience", 0))])
	check(map._reward_cues.is_empty() and map.first_level_ups.is_empty(), "with no level-up cue and no skill pick before the second battle")
	map.set_suspended(false)
	started = Time.get_ticks_msec()
	while requested.is_empty() and Time.get_ticks_msec() - started < 3000: await process_frame
	check(map.building_message == null and map.building_messages.is_empty(), "no experience box between the battles")
	check(not map.hud.precombat.visible, "no pre-battle panel for White Lord II")
	check(requested.size() == 1 and int(requested[0][1]) == int(lords.get("White Lord II", -2)), "the second battle follows with White Lord II (%s)" % str(requested))
	check(not black_at_open.is_empty() and black_at_open[0] > 0.85 and black_at_open[0] < 0.95, "after its own count (%.2f)" % (black_at_open[0] if not black_at_open.is_empty() else -1.0))
	check(int(director.strategy.get("index", 0)) == 2 and int(first.get("director", {}).get("strategy", {}).get("index", -1)) in [1, -1], "the queue moved on to the second battle")
	if director.encounter != null:
		check(director.watch_encounter().is_empty(), "the second battle in progress decides nothing")
		director.encounter.battle._declare_victory(director.encounter.player_side())
		check(director.watch_encounter() == "win" and state.outcome == "win", "beating White Lord II wins the chapter as the duel ends")
	map.queue_free()
	await _wait(3)
	await _restart(row)
	_finish(null, saves)

## #410 through the battle screen: win the first battle, then restart the
## second; the first White Lord stands again.
func _restart(row: Dictionary) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	await _wait(3)
	view.settings.values.first_battle_start_still = true
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	if map == null or map.first_shop == null:
		check(false, "#410: the last step opens on the battle screen")
		view.queue_free()
		return
	map.battle_start_still = true
	map.first_shop.accept()
	var started := Time.get_ticks_msec()
	while view._campaign_battle() == null and Time.get_ticks_msec() - started < 10000: await process_frame
	var first: ELDuel = view._campaign_battle()
	check(first != null, "#410: the first battle opens")
	if first == null:
		view.queue_free()
		return
	var lord := func() -> String:
		var shown: ELAdventureView = view.campaign_view
		var encounter: ELAdventureEncounter = shown.director.encounter if shown != null else null
		if encounter == null: return ""
		var names := [str(shown.state.object(encounter.hero_id).get("name", "")), str(shown.state.object(encounter.opponent_id).get("name", ""))]
		return names[0] if names[0].begins_with("White Lord") else names[1]
	check(lord.call() == "White Lord I", "#410: against White Lord I (%s)" % lord.call())
	first._declare_victory(view._battle_player_side(first))
	view._return_from_encounter()
	started = Time.get_ticks_msec()
	while (view._campaign_battle() == null or view._campaign_battle() == first) and Time.get_ticks_msec() - started < 10000: await process_frame
	map = view.campaign_view
	check(view._campaign_battle() != null and lord.call() == "White Lord II", "#410: the second battle opens against White Lord II (%s)" % lord.call())
	check(view._can_retry_battle(), "#410: it can be restarted")
	await view._retry_battle()
	await _wait(5)
	map = view.campaign_view
	check(view._campaign_battle() != null and lord.call() == "White Lord I", "#410: the restart goes back to the first White Lord (%s)" % lord.call())
	# A loss: the chapter is lost as the duel ends, with no experience box.
	var again: ELDuel = view._campaign_battle()
	if again != null:
		again._declare_victory(1 - view._battle_player_side(again))
		started = Time.get_ticks_msec()
		while view._campaign_battle() != null and Time.get_ticks_msec() - started < 30000: await process_frame
		map = view.campaign_view
		await _wait(30)
		check(map != null and map.state.outcome == "lose", "losing to White Lord I loses the chapter (%s)" % (map.state.outcome if map != null else "no map"))
		check(map != null and map.building_messages.all(func(m: Dictionary) -> bool: return not m.get("loot", false)) and (map.building_message == null or not map.building_message.data.get("loot", false)), "with no after-battle box")
	view.queue_free()
	await _wait(3)

func _finish(map: Node, saves: Dictionary) -> void:
	_restore(ELSaveSlots.folder("el1"), saves)
	if is_instance_valid(map): map.queue_free()
	print("ISSUES 406-412: %d failure(s)" % fails)
	quit(0 if fails == 0 else 1)

func _wait(count: int) -> void:
	for i in count: await process_frame

func _backup(folder: String) -> Dictionary:
	var result := {}
	if not DirAccess.dir_exists_absolute(folder): return result
	for file: String in DirAccess.get_files_at(folder): result[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return result

func _restore(folder: String, saved: Dictionary) -> void:
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder):
			if not saved.has(file): DirAccess.remove_absolute(folder.path_join(file))
	else: DirAccess.make_dir_recursive_absolute(folder)
	for file: String in saved:
		var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if out != null: out.store_buffer(saved[file])
