extends Node
## A test scene for the editor and mobile test builds. Add as a child of an
## otherwise empty scene. The opponent thinks on the real worker, the battle
## view plays every animation and the local player passes with the Tab key.
## --auto lets the computer play both sides. --skip=N presses Space every
## N frames. --ai=0/1/2, --seed=N and --only=6463/6464/6465 narrow a run.
## --queue-only checks queued actions and the handoff to the opponent.

var targets := [6463, 6464, 6465]
var computer := 2
var battle_seed := 1
var autoplay := false
var skip := 0
var view: Node
var state := ELAdventureSession.new()
var director := ELAdventureDirector.new()
var failures := 0
var speed := 2.0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): targets = [int(arg.get_slice("=", 1))]
		if arg.begins_with("--ai="): computer = int(arg.get_slice("=", 1))
		if arg.begins_with("--seed="): battle_seed = int(arg.get_slice("=", 1))
		if arg.begins_with("--speed="): speed = float(arg.get_slice("=", 1))
		if arg.begins_with("--skip="): skip = int(arg.get_slice("=", 1))
		if arg.begins_with("--think-ms="): ELCombatSearch.smart_engine_ms = int(arg.get_slice("=", 1))
		if arg.begins_with("--workers="): ELCombatSearch.smart_engine_workers = int(arg.get_slice("=", 1))
		if arg == "--auto": autoplay = true
	_run.call_deferred()

func _run() -> void:
	print("[hive] Starting %s, AI %s, native %s, seed %s, auto %s, skip %s" % [OS.get_name(), computer, ELCombatBrain.available, battle_seed, autoplay, skip])
	view = load("res://scenes/duel.tscn").instantiate()
	view.launch_profile = "el2"
	view.demo = true
	add_child(view)
	await get_tree().process_frame
	view.demo = false
	view.mode_select.select(0)
	view.settings.values.duel_ai = computer
	view.settings.values.use_spells = true
	if not view.profiles.has("el2"):
		print("[hive] Missing Etherlords II game files")
		failures += 1
	else:
		Engine.time_scale = speed
		if await _queued_cast() != true:
			print("[hive] FAIL: queued Bee Worker did not settle")
			failures += 1
		for skip_cast: bool in [false, true]:
			if await _queued_trap(skip_cast) != true:
				print("[hive] FAIL: the next summon overtook the trap or did not settle")
				failures += 1
		if await _queued_sacrifice() != true:
			print("[hive] FAIL: sacrificed Pale Avenger did not settle")
			failures += 1
		if not targets.is_empty() and "--queue-only" not in OS.get_cmdline_user_args():
			if _chapter() != true:
				print("[hive] Cannot open the Vital campaign's third chapter")
				failures += 1
			else:
				for target: int in targets:
					if await _battle(target) != true: failures += 1
					ELPracticeAI.finish()
					view._drop_battle()
					await get_tree().process_frame
	Engine.time_scale = 1.0
	view.queue_free()
	await get_tree().process_frame
	ELPracticeAI.finish()
	state.close()
	print("[hive] DONE failures=%d" % failures)
	get_tree().quit(1 if failures else 0)

func _start_queue_test(cards: Array) -> ELDuel:
	var player := {"faction": "Green", "level": 7, "cards": ELCatalog.deck(view.profiles.el2, "PRG3")}
	view._start("el2", {"players": [player, player.duplicate(true)], "first_side": 0}, null, 234)
	view.ai_clock = -1000.0
	view.settings.values.hide_cast = false
	var duel: ELDuel = view.duel
	duel.heroes[0].mana = 25
	duel.heroes[0].hand = cards
	duel.heroes[0].hand_slots = []
	for card in cards: duel.heroes[0].hand_slots.append(-1)
	return duel

## The player casts Thief on Mother Bee, then Bee Worker and ends the
## phase. The old spell's release and the next cast fall in one frame.
## Process runs before scene timers, so the first release is still pending
## when the queued cast starts. Every spell must own its own callback.
func _queued_cast() -> bool:
	var duel := _start_queue_test(["THIF", "BEWK"])
	duel._summon(1, "MOBE")
	view._skip_battle_presentation()
	var worker := duel.next_id
	if not duel.cast(0, duel.army(1)[0].id) or not duel.cast(0) or not duel.end_phase(): return false
	await get_tree().process_frame
	if not view._effect_cast.get("camera_shown", false) or view._effect_cast.get("card") != "THIF": return false
	view.elapsed = view.presentation.cast_until
	view._step_cast_queue()
	var ready: bool = await _opponent_ready(duel) and view.models.has(worker) and view.models[worker].visible
	print("[hive] Thief then Bee Worker, opponent ready=%s" % ready)
	return ready

## Channel's trap belongs to the first spell, even if a long frame leaves
## its release timer pending when the next queued spell becomes due.
func _queued_trap(skip_cast: bool) -> bool:
	var duel := _start_queue_test(["CHNL", "BEWK"])
	duel.cast_free(0, "OST1", [], true)
	view._skip_battle_presentation()
	var avenger := duel.next_id
	if not duel.cast(0, -1, -1, 1): return false
	var worker := duel.next_id
	if not duel.cast(0) or not duel.end_phase(): return false
	await get_tree().process_frame
	if not view._effect_cast.has("trap_jammers") or not view.models.has(avenger): return false
	view.elapsed = view.presentation.cast_until
	view._step_cast_queue()
	if skip_cast: view._skip_battle_step()
	var since: float = view.elapsed
	var deadline := Time.get_ticks_msec() + 30000
	while not view.models.has(worker) and view.elapsed - since < 10.0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var first: bool = view.models[avenger].visible
	var ready: bool = await _opponent_ready(duel) and view.models.has(worker) and view.models[worker].visible
	print("[hive] Channel, skip=%s, Avenger before Bee Worker=%s, opponent ready=%s" % [skip_cast, first, ready])
	return first and ready

## Channel springs the hero's trap. Sacrifice the Avenger before the cast
## finishes on screen. Its arrival and its death both have to play.
func _queued_sacrifice() -> bool:
	var duel := _start_queue_test(["CHNL"])
	duel.cast_free(0, "SACR", [], true)
	var sacrifice := "sacrifice:%d" % duel.heroes[0].enchantments.back().id
	duel.cast_free(0, "OST1", [], true)
	view._skip_battle_presentation()
	var avenger := duel.next_id
	if not duel.cast(0, -1, -1, 1) or not duel.use_ability(0, sacrifice, avenger) or not duel.end_phase(): return false
	if duel.creatures.has(avenger) or not view.models.has(avenger): return false
	var ready: bool = await _opponent_ready(duel) and view._arrival_results.is_empty()
	print("[hive] Channel then Sacrifice, opponent ready=%s" % ready)
	return ready

func _opponent_ready(duel: ELDuel) -> bool:
	var since: float = view.elapsed
	var deadline := Time.get_ticks_msec() + 30000
	while view.elapsed - since < 15.0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if view._ai_may_act(): return duel.active_side() == 1
	_dump(duel)
	return false

func _chapter() -> bool:
	var profile: ELProfile = view.profiles.el2
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(profile, "Green"): return false
	var scenario: Dictionary = campaign.scenarios[2]
	var map := ELAdventureMap.new()
	if not map.load_map(profile, str(scenario.file_name)): return false
	if not state.start(map, 1, 212, str(scenario.script), int(scenario.get("player", "1")), true): return false
	if not director.build(state): return false
	ELSecondCampaign.start_chapter(state, ELSecondCampaign.for_chapter(profile, "Green", scenario, 1))
	for frame in 400:
		director.advance(0.05)
		if not director.dialogue.is_empty(): director.acknowledge("OK")
		elif frame > 5 and director.can_move(): break
	var hero := state.object(state.main_hero)
	if hero.is_empty(): return false
	# Starting here without a book carried from the previous chapter.
	if hero.cards.is_empty(): hero.cards = Array(ELCatalog.deck(profile, "PRG3"))
	return not hero.cards.is_empty()

func _battle(target: int) -> bool:
	var hero := state.object(state.main_hero)
	var other := state.object(target)
	if other.is_empty(): return false
	hero.x = other.x
	hero.y = other.y
	seed(battle_seed)
	if state.vm != null and state.vm.has_function("Hook_OnPreUse"):
		state.vm.invoke("Hook_OnPreUse", [float(target), float(state.main_hero)])
		state.commands.clear()
	var encounter := ELAdventureEncounter.new()
	if not encounter.prepare(state, state.main_hero, target) or encounter.battle == null:
		print("[hive] Encounter %d failed %s" % [target, encounter.error])
		return false
	var duel := encounter.battle
	view._start("el2", duel.setup, duel, battle_seed)
	if view.duel != duel: return false
	if autoplay: view._set_auto(true)
	print("[hive] START #%s %s arena=%s level=%s" % [target, other.name, duel.setup.arena, view._duel_ai_level()])
	var last := -1
	var change := Time.get_ticks_msec()
	var began := change
	var keys := 0
	var frame := 0
	var checked := false
	while duel.phase != ELDuel.Phase.FINISHED or not _settled():
		await get_tree().process_frame
		frame += 1
		var now := Time.get_ticks_msec()
		if last != duel.accepted_serial:
			last = duel.accepted_serial
			change = now
			checked = false
			print("[hive] #%s round=%s side=%s phase=%s accepted=%s creatures=%s last=%s" % [target, duel.round_number, duel.active_side(), duel.phase, last, duel.creatures.size(), ELPracticeAI.last_decision.get("command", {})])
		if not autoplay and not checked and view._human_turn() and not view.end_button.disabled:
			ELTouchInput.tap_key(KEY_TAB)
			checked = true
			keys += 1
		if skip > 0 and frame % skip == 0: ELTouchInput.tap_key(KEY_SPACE)
		if now - change > 30000 or now - began > 600000 or duel.round_number > 40:
			print("[hive] STALLED #%s round=%s accepted=%s" % [target, duel.round_number, last])
			_dump(duel)
			return false
	print("[hive] FINISHED #%s round=%s winner=%s accepted=%s passes=%s seconds=%.1f" % [target, duel.round_number, duel.winner, last, keys, (Time.get_ticks_msec() - began) * 0.001])
	return (autoplay or keys > 0) and last > 1

## The rules can finish while the last blow is still queued. Wait for the
## actual ending, even if the winner keeps the last frame of an attack clip.
func _settled() -> bool:
	return (not view.ending.is_empty() and view.ending_over() and not view._shown_held()
		and not view._cast_busy() and view._effect_cast.is_empty() and view._battle_cues.is_empty()
		and view._arrivals.is_empty() and view._arrival_results.is_empty())

func _dump(duel: ELDuel) -> void:
	print("[hive] ending=%s waiting=%s display_lag=%s arrival_results=%s" % [view.ending.get("stage", ""), not view._ending_waiting.is_empty(), view._display_lagging(), view._arrival_results.keys()])
	print("[hive] thinking=%s overlay=%s human=%s melee=%s presenting=%s events=%s cast=%s hits=%s cues=%s arrivals=%s" % [ELPracticeAI.thinking(duel), view._overlay_open(), view._human_turn(), view._melee_busy(), view._presenting(), view.presentation.events.size(), view._effect_cast.get("card", ""), view._hits_waiting, view._battle_cues.keys(), view._arrivals.size()])
	for id: int in view.models:
		var model: ELModel = view.models[id]
		print("[hive] model=%s template=%s clip=%s frame=%s playing=%s" % [id, model.template, model.clip, model.frame, model.playing])
