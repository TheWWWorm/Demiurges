extends SceneTree
## Expedition rules 19: Diamanda keeps the Portal with a book of dragons.
##
##   godot --headless --path game --script ../tools/expedition_v19_check.gd -- --el2=<folder> [--parts=lady,trials,duel,return,journeys]
##
## Everything else on the road is held to rules 18, choice by choice.

var source: ELProfile
var checks := 0
var failures := 0

func _arg(name: String, fallback := "") -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return fallback

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition: failures += 1
	if not condition or not label.begins_with("  "): print("PASS: " if condition else "FAIL: ", label.strip_edges())

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	source = ELProfile.new()
	if not source.mount("el2", _arg("el2")):
		printerr("Etherlords II was not found: --el2=<folder>")
		quit(1)
		return
	for part: String in _arg("parts", "lady,trials,duel,return,journeys").split(","): call("_" + part)
	print("EXPEDITION VERSION 19: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

## A journey standing before the keeper.
func _before_her(version := 19, difficulty := "standard") -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	check(run.create(source, str(ELExpeditionRun.starters(source)[1].id), 77, version, difficulty), "  a journey begins")
	run.shards.assign(ELExpeditionRun.SHARDS)
	run._reset(source, run.preset, 77, 4)
	run.shards.assign(ELExpeditionRun.SHARDS)
	run.current = str(run.route().back()[0].id)
	run.phase = "battle"
	return run

func _lady() -> void:
	var foe := ELExpeditionEncounters.keeper(source, 1, 19)
	var old := ELExpeditionEncounters.keeper(source, 1, 18)
	check(foe.id == ELExpeditionEncounters.LADY_ID and not foe.has("scripts") and old.has("scripts") and old.id != foe.id, "She has a book of her own and no script that gives it away")
	for key: String in ["title", "shape", "hero", "skills", "specialization", "arena"]: check(foe[key] == old[key], "  her %s is as before" % key)
	check(foe.specialization == "RVVE", "She still rises once after death")
	check(foe.cards.all(func(card: String) -> bool: return foe.cards.count(card) <= ELDuelCosts.EL2_COPIES and ELExpeditionThemes.usable(source, card)), "Her cards are lawful, at most four of each")
	check(foe.cards.filter(func(card: String) -> bool: return str(source.table("CombatCreatures").get(card, {}).get("Race", "")) == "Dragon").size() == 4, "All four great dragons are there")
	check(foe.champion.card in foe.cards and foe.marks.keys().all(func(card: String) -> bool: return card in foe.cards and foe.marks[card].all(func(key: String) -> bool: return ELExpeditionBuilds.fits(source, str(foe.faction), card, key, []))), "Her champion and inscriptions fit it")
	check(not preload("res://src/expedition/presenter.gd").GUARDIAN_HINTS.get(foe.id, []).is_empty(), "The scout has advice")
	var run := _before_her()
	check(run.guardian().id == foe.id and run.guardian().champion == foe.champion and run.guardian().marks == foe.marks, "The road adds nothing to what she brings")
	var before := _before_her(18)
	check(before.guardian().id == old.id and before.guardian().has("scripts") and int(before.guardian().level) == int(old.level), "A journey of rules 18 still meets her as she was")

func _trials() -> void:
	var last := {}
	for level: String in ELExpeditionTrials.LEVELS:
		var foe := _before_her(19, level).guardian()
		if not last.is_empty(): check(int(foe.health) > int(last.health) and int(foe.level) >= int(last.level) and int(foe.level) <= 20 and int(foe.champion.power) >= int(last.champion.power) and int(foe.champion.power) <= 9, "  every trial makes her stronger")
		last = foe
	check(int(last.level) == 20 and int(last.health) > 130, "On the last trial she is at her strongest: level %d, %d life" % [last.level, last.health])
	check(int(ELExpeditionEncounters.keeper(source, 1, 19).champion.power) == int(ELExpeditionEncounters.LADY.champion.power), "The trials leave her own numbers alone")

## The whole road to her, walked and won, so that every part of it can be saved.
func _walked() -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	check(run.create(source, str(ELExpeditionRun.starters(source)[1].id), 5, 19), "  a journey begins")
	run.shards.assign(ELExpeditionRun.SHARDS)
	for step in 260:
		if run.finished(): break
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle":
			if run.act == 4 and run._nodes[run.current].kind == "boss": break
			var duel := run.build_battle()
			duel.phase = ELDuel.Phase.FINISHED
			duel.winner = 0
			duel.heroes[1].health = 0
			run.resolve_battle(duel)
		else:
			var open := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
			var easy := open.filter(func(option: Dictionary) -> bool: return option.id in ["skip", "leave", "skip_relic", "heal", "enter_guardian", "portal_enter"])
			run.choose(str((easy if not easy.is_empty() else open)[0].id))
	return run

func _duel() -> void:
	var run := _walked()
	check(run.phase == "battle" and run.opponent_at(run.current).id == ELExpeditionEncounters.LADY_ID, "The road through the Portal ends with her")
	var duel := run.build_battle()
	check(duel != null and duel.heroes[1].deck == ELExpeditionEncounters.LADY.cards and int(duel.heroes[1].health) == int(ELExpeditionEncounters.LADY.life), "The duel begins: " + run.error)
	if duel == null: return
	check(run.save_battle(duel), "  it is saved")
	var again := ELExpeditionRun.new()
	check(again.restore_snapshot(source, JSON.parse_string(JSON.stringify(run.snapshot()))) and again.build_battle() != null, "  and resumed: " + again.error)
	ELCombatSearch.smart_engine_budget = 2500 # Not seconds on every move.
	duel.smart_sides.assign([0, 1])
	var seen := {}
	for step in 400:
		if duel.phase == ELDuel.Phase.FINISHED: break
		ELPracticeAI.step(duel)
		for creature: Dictionary in duel.creatures.values(): seen["%s %d" % [creature.card, int(creature.get("owner", creature.get("controller", -1)))]] = true
	check(seen.keys().any(func(key: String) -> bool: return key.get_slice(" ", 0) in ELExpeditionEncounters.LADY.cards), "She brings creatures to the field: %s" % ", ".join(seen.keys()))
	check(duel.phase == ELDuel.Phase.FINISHED, "The duel is played to its end, round %d, winner %d" % [duel.round_number, duel.winner])

## Whoever falls to her meets her in the third act of the next journey.
func _return() -> void:
	var run := _before_her(19, "trial_6")
	var duel := run.build_battle()
	duel.heroes[0].health = 0
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 1
	check(run.resolve_battle(duel) and run.phase == "lost", "  the hero falls to her")
	run.begun = 5
	var enemy := ELExpeditionLegacy.checked(source, JSON.parse_string(JSON.stringify(run.grudge())))
	check(not enemy.is_empty() and enemy.kind == "elite" and int(enemy.act) == 3 and int(enemy.foe.level) == ELExpeditionRun.OUTER_LEVEL and int(enemy.foe.health) < int(ELExpeditionEncounters.LADY.life), "She returns in the third act, weakened")
	var next := ELExpeditionRun.new()
	check(next.create(source, str(ELExpeditionRun.starters(source)[1].id), 41, 19, "standard", {"nemesis": enemy}), "  on the next road")

func _journeys() -> void:
	for number in 4:
		var old := ELExpeditionRun.new()
		var new := ELExpeditionRun.new()
		var hero := str(ELExpeditionRun.starters(source)[number].id)
		var level: String = ELExpeditionTrials.LEVELS[number * 2]
		check(old.create(source, hero, number * 61, 18, level) and new.create(source, hero, number * 61, 19, level), "  both begin")
		var steps := 0
		for step in 260:
			if old.finished(): break
			steps += 1
			var a := old.snapshot()
			var b := new.snapshot()
			for state: Dictionary in [a, b]:
				state.erase("version")
				state.erase("begun")
			if a != b:
				check(false, "Rules 18 and 19 part at step %d (%s)" % [step, old.phase])
				break
			if old.phase == "map":
				var id: String = old.available()[step % old.available().size()]
				old.choose_node(id)
				new.choose_node(id)
			elif old.phase == "battle":
				check(old.opponent_at(old.current) == new.opponent_at(new.current), "  the same opponents")
				for run: ELExpeditionRun in [old, new]:
					var duel := run.build_battle()
					duel.phase = ELDuel.Phase.FINISHED
					duel.winner = 0
					duel.heroes[1].health = 0
					run.resolve_battle(duel)
			else:
				var open := old.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
				var easy := open.filter(func(option: Dictionary) -> bool: return option.id in ["skip", "leave", "skip_relic", "heal", "enter_guardian"])
				var id := str((easy if not easy.is_empty() else open)[0].id)
				old.choose(id)
				new.choose(id)
		check(old.finished() and new.phase == old.phase, "Rules 18 and 19 walked the same road to its end, %d steps, %s" % [steps, old.phase])
