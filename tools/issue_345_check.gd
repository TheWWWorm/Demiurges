extends SceneTree
## Headless check of player report #345 (second game): after a won map
## battle the original plays the hero's reward effect, then opens the level-up
## choice, the cards received, the experience gained and a new specialisation,
## and only then the dialogue the battle's script starts.
##
## The Synthets' third chapter (e2mission43): the main hero beats the
## settlement's attacker (Avatar.Settlement "Attack"), whose battle script
## queues a dialogue. The battle also gains a level, cards and a
## specialisation from the battle's script.
##
##   godot --headless --path game --script ../tools/issue_345_check.gd
##
## Needs the second game's files (user://profiles.json); skipped without them.

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has("el2"):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	var saves := _backup(ELSaveSlots.folder("el2"))
	view.settings.values.show_tutorial = false
	var campaign := ELCampaign.new()
	campaign.load_campaign(view.profiles.el2, "Black")
	var row: Dictionary = campaign.scenarios[2].duplicate()
	row.campaign = "Black"
	var progress := ELSecondCampaign.for_chapter(view.profiles.el2, "Black", row, 3)
	if not progress.is_empty(): row[ELSecondCampaign.KEY] = progress
	await view._begin_campaign("el2", row, 3)
	var map: ELAdventureView = view.campaign_view
	check(map != null and str(row.file_name).to_lower() == "e2mission43", "the Synthets' third chapter opens")
	if map == null: return _finish(view, saves)
	for i in 1500:
		await process_frame
		if not map.director.dialogue.is_empty(): map.director.acknowledge("OK")
		if map.building_message != null: map.building_message.closed.emit()
		if map._mission_fade == null and map.director.dialogue.is_empty() and i > 200 and map.director.can_move(): break
	var state := map.state
	state.vm._table_set(state.vm.globals.Avatar, "Settlement", "Attack")
	var opponent := int(state.vm.globals.ID_OUTER_02)
	var hero := state.object(state.main_hero)
	hero.experience = ELHeroProgression.threshold(state.map.profile, int(hero.get("level", 1)) + 1) - 1
	var codes: Array[String] = []
	for code: String in state.map.profile.table("HeroesSpecs"):
		if code != "NONE" and ELSpecs.valid(state.map.profile, code) and not state.specializations(hero).has(code): codes.append(code)
	var encounter := ELAdventureEncounter.new()
	check(encounter.prepare(state, state.main_hero, opponent), "the settlement's attacker can be fought (%s)" % encounter.error)
	if encounter.error != "": return _finish(view, saves)
	map.director.encounter = encounter
	# The battle's script gives cards and a specialisation as the battle ends.
	map.director.encounter_finishing.connect(func() -> void:
		state.event.emit({"kind": "loot", "items": [{"kind": "spell", "card": "ZAPP"}], "none": false})
		state.learn_specialization(state.main_hero, codes[0]), CONNECT_ONE_SHOT)
	view._begin_encounter(state.main_hero, opponent)
	var duel: ELDuel = view.duel
	var side: int = view._battle_player_side(duel)
	var wait_until := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < wait_until:
		await process_frame
		if view._human_turn() and not view.end_button.disabled: break
	duel.heroes[1 - side].health = 1
	duel.heroes[side].mana = 20
	# The deciding blow; the battle is ended outright if the cast was refused.
	if not duel.cast_free(side, "ZAPP", [1 - side], true) or duel.phase != ELDuel.Phase.FINISHED:
		duel.heroes[1 - side].health = 0
		duel._check_winner()
	check(duel.phase == ELDuel.Phase.FINISHED and int(duel.winner) == side, "the player wins the battle")
	var order: Array[String] = []
	var effect_under_fade := false
	var dialogue_over_report := false
	var report_before_effect := false
	var effect_seen := false
	var shown_for := 0
	var until := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < until:
		view.ai_clock = -1000.0
		await process_frame
		var effect := map._reward_wait > map.REWARD_DIALOG_GAP + 0.05
		if map._mission_fade != null and map._reward_wait > 0.0 and map._reward_wait < map.REWARD_CUE_TICKS * map.director.script_tick() - 0.01: effect_under_fade = true
		if effect: effect_seen = true
		var now := ""
		if map.skills != null: now = "skills"
		elif map.building_message != null:
			var data: Dictionary = map.building_message.data
			now = "specialization" if data.get("specialization", false) else str(data.get("key", ""))
			if not effect_seen: report_before_effect = true
		elif map.second_dialogue.visible: now = "dialogue"
		if map.second_dialogue.visible and map._battle_reports_waiting(): dialogue_over_report = true
		if now != "" and (order.is_empty() or order[-1] != now): order.append(now)
		shown_for = shown_for + 1 if now != "" else 0
		if shown_for > 20:
			shown_for = 0
			if map.skills != null: map._close_skills()
			elif map.building_message != null: map.building_message.closed.emit()
			elif map.second_dialogue.visible: map.director.acknowledge("OK")
		if order.count("dialogue") > 0 and now == "": break
	print("  order: %s" % [order])
	check(not effect_under_fade, "the reward effect waits for the map to be uncovered")
	check(effect_seen and not report_before_effect, "the reward effect plays before the first report")
	var first := order.find("skills")
	var cards := order.find("T_MB_RECEIVE_LOOT")
	var experience := order.find("T_MB_LOOT_MONSTER_OR_HERO_1")
	var learned := order.find("specialization")
	var talk := order.find("dialogue")
	check(first == 0, "the level-up choice opens first")
	check(cards > first and experience > cards, "the cards come before the experience")
	check(learned > experience, "the new specialisation follows the experience")
	check(talk > learned and talk > experience, "the battle's dialogue comes after every report")
	check(not dialogue_over_report, "no dialogue shows while a report is open or waiting")
	_finish(view, saves)

func _finish(view: Node, saves: Dictionary) -> void:
	if view.campaign_view != null: view._leave_campaign()
	view.queue_free()
	_restore(ELSaveSlots.folder("el2"), saves)
	print("ISSUE 345: %d failure(s)" % failures)
	quit(int(failures > 0))

func _backup(folder: String) -> Dictionary:
	var kept := {}
	if not DirAccess.dir_exists_absolute(folder): return kept
	for file in DirAccess.get_files_at(folder): kept[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return kept

func _restore(folder: String, kept: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file in DirAccess.get_files_at(folder):
		if not kept.has(file): DirAccess.remove_absolute(folder.path_join(file))
	for file: String in kept:
		var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if out != null: out.store_buffer(kept[file])
