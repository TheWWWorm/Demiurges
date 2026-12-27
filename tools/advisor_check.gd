extends SceneTree
## Headless check of the battle adviser (ELCombatAdvisor) and of what it
## reads, in both games:
## - choosing blockers is judged as one decision with the end of the phase,
##   from the position before the first choice: a hero on 5 health with one
##   1/1 blocker, attacked by a 5/5 and a 1/1, that blocks the 1/1 and ends
##   the phase is told it blundered (it used to be read from the position
##   after the choice, where only the end of the phase was left: BEST, no
##   loss); blocking the 5/5 is the best move; a spell cast with a blocker
##   already chosen is judged as that cast, from the position before the
##   choice;
## - the move it prefers and the chance it shows are the Smarter computer
##   player's own (ELCombatSearch.read), and that player's choices are the same
##   with the adviser reading beside it as without;
## - the duel keeps each command the rules took whole (ELDuel.accepted:
##   every argument and the position it came from), and the adviser compares
##   moves by all of their arguments: a reanimation of the weaker of two
##   graveyard creatures is not taken for the stronger one;
## - specialisations read by their chance (ELDuel.fair_specs) keep each
##   trial's probability, luck and suppression counted; the second game's own
##   expectation (the original computer's think) and the real rolls are as
##   they were;
## - the estimate counts the attack under way and who can stop it: a hero on
##   7 health whose whole army is in the Colourless Plane (second game), at
##   rest or just summoned, attacked by a 9/8 flyer, has next to no chance
##   left; the same army ready to block does; the two heroes' chances still
##   come to one;
## - auto combat taken up halfway takes the side's choices back
##   (ELPracticeAI.release_assignments), leaving attackers that had to attack
##   or paid a tax.
##
##   godot --headless --path game --script ../tools/advisor_check.gd -- [--game=el1|el2]
##
## Needs the original games' files (user://profiles.json); without them a
## game is skipped. Exits 1 on any failure.

const Fixtures := preload("res://../tools/duel_fixtures.gd")

var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
	return fallback

func _run() -> void:
	await process_frame
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var wanted := _arg("game", "both")
	var ran := 0
	for edition: String in ["el1", "el2"]:
		if wanted != "both" and wanted != edition: continue
		if paths is not Dictionary or not paths.has(edition):
			print("SKIP: no %s files configured (user://profiles.json)" % edition)
			continue
		var profile := ELProfile.new()
		if not profile.mount(edition, str(paths[edition])):
			print("SKIP: %s files do not mount" % edition)
			continue
		ran += 1
		_specs(profile)
		_release(profile)
		_record(profile)
		_assignment(profile)
		_attack_under_way(profile)
		_one_source(profile)
		_grave_choice(profile)
	if ran == 0: failures.append("no game was checked")
	print("%d failure(s)" % failures.size())
	quit(1 if not failures.is_empty() else 0)

# --- helpers -----------------------------------------------------------------

func _plain(power: int, toughness: int, owner: int) -> Dictionary:
	return {"card": "GROG", "owner": owner, "power": power, "toughness": toughness, "flags": []}

## Waits for the adviser's verdict on the last move.
func _verdict(advisor: ELCombatAdvisor) -> Dictionary:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 180000:
		advisor.tick()
		if not advisor.pending and not advisor.last.is_empty(): return advisor.last
		OS.delay_msec(20)
	return {}

func _grade(last: Dictionary) -> String:
	if last.is_empty(): return "none"
	return "%s, loss %.1f" % [ELCombatAdvisor.Grade.keys()[int(last.grade)], float(last.loss)]

# --- 1: assignments are one decision -----------------------------------------

func _block_fixture(profile: ELProfile, mana := 0, hand: Array = [], winning := false) -> ELDuel:
	return Fixtures.build(profile, {"attacker": 1, "phase": "defence", "attacks": [3, 4],
		"heroes": [{"health": 5, "maximum": 20, "mana": mana, "hand": hand}, {"health": 20, "mana": 0}],
		"creatures": [_plain(1, 1, 0), _plain(5, 5, 1), _plain(1, 1, 1)] + ([_plain(10, 10, 0).merged({"resting": true}), _plain(10, 10, 0).merged({"resting": true})] if winning else [])})

func _assignment(profile: ELProfile) -> void:
	var game := profile.id
	# With two 10/10 creatures that rise next turn the hero wins, if it lives.
	for row: Array in [[4, true], [3, true], [4, false]]:
		var blocked: int = row[0]
		var duel := _block_fixture(profile, 0, [], row[1])
		if duel == null:
			check(false, "%s: the blocking position restores" % game)
			return
		var advisor := ELCombatAdvisor.new()
		advisor.observe(duel, true, 0)
		var assigned := duel.assign_block(2, blocked)
		advisor.observe(duel, true, 0)
		var ended := duel.end_phase()
		advisor.observe(duel, duel.phase != ELDuel.Phase.FINISHED and duel.active_side() == 0, 0)
		var last := _verdict(advisor)
		advisor.finish()
		if not assigned or not ended:
			check(false, "%s: the blocks are taken (%s)" % [game, duel.error])
			continue
		if blocked == 4:
			check(not last.is_empty() and int(last.grade) == ELCombatAdvisor.Grade.BLUNDER and (float(last.loss) > 14.0 or not row[1]),
				"%s: blocking the 1/1 and dying to the 5/5 is a blunder from the position before the choice%s (%s)" % [game, "" if row[1] else ", though the duel was lost anyway", _grade(last)])
			check(not last.is_empty() and String(last.move.get("kind", "")) == "block" and String(last.best.get("kind", "")) == "block",
				"%s: the verdict names the block and prefers a block (%s / %s)" % [game, str(last.get("move", {})), str(last.get("best", {}))])
		else:
			check(not last.is_empty() and float(last.loss) <= ELCombatAdvisor.LOSS[0] and int(last.grade) == ELCombatAdvisor.Grade.BEST,
				"%s: blocking the 5/5 is the best move (%s)" % [game, _grade(last)])
	# A spell with a blocker already chosen: the cast, judged from before the choice.
	var spell := ""
	for card: String in ELDuel.DEFENCE_SPELLS.get(game, []):
		if profile.table("CombatSpells").has(card) and not ELCatalog.rule(profile, card).is_empty() and ELCatalog.rule(profile, card).get("target", "") == "none":
			spell = card
			break
	if spell.is_empty():
		check(false, "%s: a defence spell without a target to cast" % game)
		return
	var duel := _block_fixture(profile, 30, [spell])
	var advisor := ELCombatAdvisor.new()
	advisor.observe(duel, true, 0)
	duel.assign_block(2, 4)
	advisor.observe(duel, true, 0)
	var cast := duel.cast(0)
	advisor.observe(duel, duel.phase != ELDuel.Phase.FINISHED and duel.active_side() == 0, 0)
	var last := _verdict(advisor)
	advisor.finish()
	check(cast and not last.is_empty() and String(last.move.get("kind", "")) == "cast" and String(last.move.get("card", "")) == spell,
		"%s: %s cast with a blocker chosen is judged as the cast (%s, %s)" % [game, spell, _grade(last), str(last.get("move", {}))])

# --- 1b: the attack under way ---------------------------------------------------

## A hero on 7 health with four 3/3 flyers and a 9/8 flyer coming at it;
## `state` keeps the four from blocking. The cards are as printed: a position
## with a creature in the plane restores to the printed strengths.
func _flyer_fixture(profile: ELProfile, phase: String, state: Dictionary) -> ELDuel:
	var creatures: Array = []
	for i in 4:
		var c := {"card": "WNMG", "owner": 0}
		c.merge(state)
		creatures.append(c)
	creatures.append({"card": "RDDG", "owner": 1})
	var position := {"attacker": 1, "phase": phase, "heroes": [{"health": 7, "maximum": 20, "mana": 0}, {"health": 20, "mana": 0}], "creatures": creatures}
	if phase == "defence": position.attacks = [6]
	return Fixtures.build(profile, position)

func _estimate(duel: ELDuel, side: int) -> float:
	var advisor := ELCombatAdvisor.new()
	advisor.observe(duel, false, side)
	var start := Time.get_ticks_msec()
	while not advisor.known and Time.get_ticks_msec() - start < 60000:
		advisor.tick()
		OS.delay_msec(5)
	advisor.finish()
	return advisor.chance if advisor.known else -1.0

func _attack_under_way(profile: ELProfile) -> void:
	var game := profile.id
	var states := {"at rest": {"resting": true}, "just summoned": {"sick": true}}
	if game == "el2": states["in the Colourless Plane"] = {"plane": true}
	for phase: String in ["attack", "defence"]:
		var ready := _flyer_fixture(profile, phase, {})
		if ready == null:
			check(false, "%s: the flyer's position restores" % game)
			return
		var open := _estimate(ready, 0)
		for state: String in states:
			var duel := _flyer_fixture(profile, phase, states[state])
			var chance := _estimate(duel, 0)
			check(chance < 0.05 and chance < open - 0.1, "%s, %s: with its army %s a hero about to die has little chance (%.3f, ready to block %.3f)" % [game, phase, state, chance, open])
			check(absf(chance + _estimate(duel, 1) - 1.0) < 0.0001, "%s, %s: and the two chances come to one" % [game, phase])
	# A blocker already chosen goes on counting as one.
	var blocking := _flyer_fixture(profile, "defence", {})
	var before := _estimate(blocking, 0)
	var taken := blocking.assign_block(2, 6)
	check(taken and _estimate(blocking, 0) >= before - 0.0001, "%s: choosing the block that saves the hero does not lower the estimate (%.3f, %.3f)" % [game, before, _estimate(blocking, 0)])

## Three rounds of a duel between two computer players: the adviser's chance
## and preferred move are the reading's, and the players play the same with it.
func _one_source(profile: ELProfile) -> void:
	var game := profile.id
	var played := []
	var workers := ELCombatSearch.smart_engine_workers
	var ms := ELCombatSearch.smart_engine_ms
	ELCombatSearch.smart_engine_workers = 1
	ELCombatSearch.smart_engine_ms = 0
	for advised in [false, true]:
		ELCombatSearch.reset_caches()
		var duel := ELDuel.new()
		var players := []
		for faction: String in ["Green", "Red"]: players.append({"faction": faction, "deck": ELCatalog.STARTERS[faction], "level": 6})
		duel.start(profile, 31, {"players": players})
		var both: Array[int] = [0, 1]
		duel.smart_sides = both
		var advisor := ELCombatAdvisor.new()
		var commands := []
		var alike := 0
		var seen := 0
		while duel.phase != ELDuel.Phase.FINISHED and duel.round_number <= 3 and commands.size() < 60:
			if advised:
				advisor.observe(duel, false, 0)
				var study: ELCombatAdvisor.Study = advisor._latest
				while study != null and study.task >= 0:
					advisor.tick()
					OS.delay_msec(2)
				advisor.tick()
				var read := ELCombatSearch.read(ELCombatSearch.reading_of(duel))
				seen += 1
				if study != null and study.result.command == read.command and is_equal_approx(study.result.value, read.value) and absf(advisor.chance - (read.chance if read.side == 0 else 1.0 - read.chance)) < 0.0001: alike += 1
			var asked := ELCombatSearch.request(duel)
			asked.budget = 200000
			var command := ELCombatSearch.think(duel, {}, false, asked)
			commands.append(command)
			if command.is_empty() or not ELCombatSearch.apply(duel, command): duel.end_phase()
		advisor.finish()
		if advised: check(seen > 0 and alike == seen, "%s: the adviser shows the Smarter player's own choice and chance (%d of %d positions)" % [game, alike, seen])
		played.append([commands, duel.rng_state])
	ELCombatSearch.smart_engine_workers = workers
	ELCombatSearch.smart_engine_ms = ms
	check(not played[0][0].is_empty() and played[0] == played[1], "%s: the computer plays the same with the adviser reading as without (%d commands)" % [game, played[0][0].size()])

# --- 2: the command's whole identity ------------------------------------------

func _record(profile: ELProfile) -> void:
	var game := profile.id
	var duel := _block_fixture(profile)
	var before := ELCombatSearch._position(duel)
	duel.assign_block(2, 3)
	var entry: Dictionary = duel.accepted.back() if not duel.accepted.is_empty() else {}
	check(entry.get("kind") == "block" and int(entry.get("id", -1)) == 2 and int(entry.get("target", -1)) == 3 and int(entry.get("side", -1)) == 0 and int(entry.get("before", 0)) == before,
		"%s: a block is kept whole with the position it came from (%s)" % [game, str(entry)])
	var copy := duel.search_copy()
	copy.assign_block(2, 4)
	check(duel.accepted.size() == 1 and copy.accepted.is_empty(), "%s: lookahead copies keep no commands" % game)
	check(not duel.assign_block(2, 2) and duel.accepted.size() == 1, "%s: a refused command is not kept" % game)
	# Moves are compared by every argument.
	var position := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 30, "hand": ["GROG", "GROG"]}, {"health": 20, "mana": 0}]})
	var cast := {"kind": "cast", "index": 0, "card": "GROG", "target": 1, "grave": 0, "power": 0}
	var ability := {"kind": "ability", "id": 2, "key": "x", "target": 1, "choice": 5, "amount": 3}
	check(ELCombatAdvisor._canonical(position, 0, cast) == ELCombatAdvisor._canonical(position, 0, cast.merged({"serial": 4})), "%s: a command is itself" % game)
	for change: Dictionary in [{"index": 1}, {"grave": 1}]:
		check(ELCombatAdvisor._canonical(position, 0, cast) != ELCombatAdvisor._canonical(position, 0, cast.merged(change, true)), "%s: a cast with another %s is another move" % [game, change.keys()[0]])
	for change: Dictionary in [{"amount": 2}, {"choice": 4}, {"target": 0}, {"id": 3}]:
		check(ELCombatAdvisor._canonical(position, 0, ability) != ELCombatAdvisor._canonical(position, 0, ability.merged(change, true)), "%s: an ability with another %s is another move" % [game, change.keys()[0]])

## A reanimation of the weaker of two graveyard creatures, judged against the
## stronger one.
func _grave_choice(profile: ELProfile) -> void:
	var game := profile.id
	var spell := ""
	for card: String in profile.table("CombatSpells"):
		var rule := ELCatalog.rule(profile, card)
		if rule.get("effect", "") == "reanimate" and rule.get("target", "") == "grave" and not rule.get("enchantment", false) and profile.table("CombatSpells")[card].get("UseIn", "Both") != "Defence":
			spell = card
			break
	if spell.is_empty():
		print("SKIP: %s has no plain reanimation" % game)
		return
	var strong := ""
	var weak := ""
	var creatures: Dictionary = profile.table("CombatCreatures")
	for card: String in creatures:
		if ELCatalog.rule(profile, card).get("effect", "") != "summon": continue
		var size := int(creatures[card].Power) + int(creatures[card].Toughness)
		if strong.is_empty() or size > int(creatures[strong].Power) + int(creatures[strong].Toughness): strong = card
		if size > 0 and (weak.is_empty() or size < int(creatures[weak].Power) + int(creatures[weak].Toughness)): weak = card
	var duel := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 60, "channels": 20, "hand": [spell], "grave": [strong, weak]}, {"health": 20, "mana": 0}]})
	if duel == null or duel.heroes[0].grave.size() != 2:
		print("SKIP: %s: the graveyard position does not restore" % game)
		return
	# The command that brings the weak creature back.
	var chosen := {}
	for target: int in duel.valid_targets(spell):
		for grave: int in duel.valid_grave_targets(spell, target):
			var trial := duel.search_copy()
			if not trial.cast(0, target, grave): continue
			for c: Dictionary in trial.creatures.values():
				if c.card == weak: chosen = {"target": target, "grave": grave}
	if chosen.is_empty():
		print("SKIP: %s: %s cannot bring back %s here" % [game, spell, weak])
		return
	var advisor := ELCombatAdvisor.new()
	advisor.observe(duel, true, 0)
	var cast := duel.cast(0, int(chosen.target), int(chosen.grave))
	var entry: Dictionary = duel.accepted.back() if not duel.accepted.is_empty() else {}
	check(cast and int(entry.get("grave", -9)) == int(chosen.grave) and int(entry.get("target", -9)) == int(chosen.target) and String(entry.get("card", "")) == spell,
		"%s: the cast is kept with its graveyard choice (%s)" % [game, str(entry)])
	advisor.observe(duel, duel.phase != ELDuel.Phase.FINISHED and duel.active_side() == 0, 0)
	var last := _verdict(advisor)
	advisor.finish()
	check(not last.is_empty() and int(last.grade) != ELCombatAdvisor.Grade.BEST and float(last.loss) > 0.0,
		"%s: bringing back %s instead of %s is not the best move (%s)" % [game, weak, strong, _grade(last)])

# --- 3: specialisations in expected mode --------------------------------------

func _specs(profile: ELProfile) -> void:
	var game := profile.id
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 0}, {"health": 20, "mana": 0}]})
	for p: float in [0.3, 0.6, 0.8, 0.89, 0.9]:
		d.spec_credit = {}
		var hits := 0
		for i in 1000: hits += ELSpecs._fair(d, 0, "TEST", 1, p)
		check(absi(hits - roundi(p * 1000.0)) <= 1, "%s: a %d%% trial succeeds %d times in 1000 in the adviser's lookahead" % [game, roundi(p * 100.0), hits])
		d.spec_credit = {}
		var many := 0
		for i in 100: many += ELSpecs._fair(d, 0, "TEST", 3, p)
		check(absi(many - roundi(p * 300.0)) <= 1, "%s: %d%% over three trials a time counts %d in 300" % [game, roundi(p * 100.0), many])
	check(is_equal_approx(ELSpecs.trial_chance(0.3, 2), 1.0 - pow(0.7, 3)) and is_equal_approx(ELSpecs.trial_chance(0.3, -2), pow(0.3, 3)) and is_equal_approx(ELSpecs.trial_chance(0.3, 0), 0.3),
		"%s: luck takes the best of 1 + k draws, suppression the worst" % game)
	# A real specialisation on a hero: the adviser's lookahead, the computer
	# opponent's think and the real roll.
	var code := ""
	var level := 1
	for candidate: String in profile.table("HeroesSpecs"):
		for l in range(1, 21):
			var c := ELSpecs.chance(profile, candidate, l)
			if c > 0.25 and c < 0.85:
				code = candidate
				level = l
				break
		if not code.is_empty(): break
	if code.is_empty():
		check(false, "%s: a specialisation of middling chance" % game)
		return
	var p := ELSpecs.chance(profile, code, level)
	var hero := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 0, "spec": code, "spec_level": level, "luck": 1}, {"health": 20, "mana": 0, "suppression": 0}]})
	var fair := hero.search_copy(true)
	fair.fair_specs = true
	var fair_hits := 0
	for i in 200: fair_hits += ELSpecs.roll(fair, 0, code)
	var want := ELSpecs.trial_chance(p, 1)
	check(absi(fair_hits - roundi(want * 200.0)) <= 1 and fair.rng_state == hero.rng_state,
		"%s: %s at %d%% with luck counts %d of 200 in the adviser's lookahead (%.0f expected), drawing nothing" % [game, code, roundi(p * 100.0), fair_hits, want * 200.0])
	check(is_equal_approx(ELSpecs.expected(hero, 0, code), want), "%s: ELSpecs.expected counts luck" % game)
	var nested := fair.search_copy()
	check(nested.fair_specs and nested.spec_credit == fair.spec_credit, "%s: a copy of a fair copy stays fair" % game)
	var think := hero.search_copy(true)
	var percent := int(p * 100.0)
	check(ELSpecs.roll(think, 0, code) == (percent + 10) / 100 and ELSpecs.roll(think, 0, code, 5) == (percent * 5 + 10) / 100,
		"%s: the computer opponent's own expectation is as it was" % game)
	var real := hero.search_copy()
	var reference := hero.search_copy()
	var same := true
	for i in 50:
		var hits := ELSpecs.roll(real, 0, code, 2)
		var expected := 0
		for trial in 2:
			var r := _draw(reference)
			r = minf(r, _draw(reference))
			if r < p: expected += 1
		if hits != expected: same = false
	check(same and real.rng_state == reference.rng_state, "%s: the real roll draws as it did" % game)

func _draw(d: ELDuel) -> float:
	d.rng_state = (d.rng_state * 0x343fd + 0x269ec3) & 0xffffffff
	return float((d.rng_state >> 16) & 0x7fff) / 32767.0

# --- 5: auto combat taken up halfway -------------------------------------------

func _release(profile: ELProfile) -> void:
	var game := profile.id
	var duel := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 0}, {"health": 20, "mana": 0}],
		"creatures": [_plain(2, 2, 0), _plain(3, 3, 0), {"card": "GROG", "owner": 0, "power": 2, "toughness": 2, "flags": ["Berserk"]}]})
	for id: int in [2, 3, 4]: duel.toggle_attack(id)
	var sent := duel.attacks.size()
	var released := ELPracticeAI.release_assignments(duel)
	check(sent == 3 and released == 2 and Array(duel.attacks) == [4], "%s: auto combat takes back the attackers that may be recalled (%d sent, %d back, %s left)" % [game, sent, released, str(duel.attacks)])
	var blocking := _block_fixture(profile)
	blocking.assign_block(2, 3)
	var freed := ELPracticeAI.release_assignments(blocking)
	check(freed == 1 and blocking.blocks.is_empty(), "%s: auto combat takes back the blockers chosen" % game)
	# The adviser stops judging once the computer has the phase.
	var advisor := ELCombatAdvisor.new()
	var again := _block_fixture(profile)
	advisor.observe(again, true, 0)
	again.assign_block(2, 4)
	advisor.observe(again, true, 0)
	ELPracticeAI.release_assignments(again)
	advisor.observe(again, false, 0)
	again.assign_block(2, 3)
	again.end_phase()
	advisor.observe(again, false, 0)
	var start := Time.get_ticks_msec()
	while advisor.pending and Time.get_ticks_msec() - start < 60000:
		advisor.tick()
		OS.delay_msec(20)
	advisor.tick()
	advisor.finish()
	check(advisor.last.is_empty(), "%s: a phase finished by auto combat is not judged as the player's" % game)
