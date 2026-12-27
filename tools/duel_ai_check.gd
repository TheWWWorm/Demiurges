extends SceneTree
## Headless check of the computer opponent's remake option ("smart" mode):
##
## - the compiled combat lookahead (el_duel_brain.c) on small
##   hand-made fights: it takes a win on the board, holds back a creature the
##   hero needs as a blocker, blocks to survive, finishes blocks already begun,
##   and reports the turn that decides a duel;
## - positions from real computer-vs-computer duels (tools/duel_ai_positions)
##   where the opponent once played plainly badly. Each names the side to
##   move and what must come of its play:
##     win      it wins the duel before the turn passes on
##     survive  its hero lives through the fight, with min_health if specified
##              include_opening also checks the defender's next command
##              and min_army sets the minimum surviving army size
##     attack   it attacks and retains min_ether if specified
##     spare    it keeps the named card this phase and attacks if requested;
##              with "ability", uses that ability no more than "most" times (0)
##     keep     it does not lose a creature in a fight that hurts nobody.
##     hold     it ends the phase immediately, even if a creature will expire.
##              min_army includes creatures summoned before the fight.
##              ready names a creature needed for the counterattack.
##              retain lists spells or abilities to keep in an attack plan.
##              hold_back requires no attack declaration.
##     use      it uses the named ability this phase
##     cast     it casts the named card this phase
##     aim      it aims no harm at its own side (a damaging or crippling
##              card, the hero's fireball, a creature's harmful ability on
##              its own hero or creatures) before the turn passes on; with
##              "card", that card cast at all goes to the other side; with
##              "win", it also wins the duel before the turn passes on
##   Both sides are played by the option as shipped, with no thinking between
##   the commands of a chosen plan, as in the game.
##
##   godot --headless --path game --script ../tools/duel_ai_check.gd [-- --only=<text>]
##
## Needs the original games' files (user://profiles.json or --el1=/--el2=); a
## game without them is skipped. Positions come from tools/duel_ai_audit.gd
## and tools/duel_ai_regret.gd (--save), with an "expect" entry added.

const POSITIONS := "res://../tools/duel_ai_positions"
const Fixtures := preload("res://../tools/duel_fixtures.gd")
const FLY := 1
const FIRST := 2
const RESTING := 8192
const SICK := 16384
const ATTACKING := 65536
const NO_UNTAP := 256
## The state the library reads (see ELCombatBrain, which packs a real duel).
const HEADER := ELCombatBrain.HEADER
const HERO := ELCombatBrain.HERO_FIELDS
const TYPICAL := ELCombatBrain.COSTS * ELCombatBrain.TYPICAL_FIELDS
const CARD := ELCombatBrain.CARD_FIELDS
const HAND := ELCombatBrain.SLOTS * CARD
const UNIT := ELCombatBrain.UNIT_FIELDS
const FIXED := ELCombatBrain.FIXED

var failures: Array[String] = []
var profiles := {}

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
	return fallback

func _initialize() -> void:
	var only := _arg("only", "")
	# The positions are put to the compiled engine, as the game does by
	# default; --engine=false puts them to the search written in the game's
	# own language instead.
	ELCombatSearch.smart_engine = _arg("engine", "true") == "true"
	if only.is_empty() or "lookahead".contains(only): _lookahead()
	if only.is_empty() or "fixtures".contains(only): _fixtures()
	if only.is_empty() or "passing".contains(only): _passing()
	if only.is_empty() or "forecast".contains(only): _forecast()
	if only.is_empty() or "leaf_cache".contains(only): _leaf_cache()
	if only.is_empty() or "aftershock".contains(only): _aftershock()
	if only.is_empty() or "chances".contains(only): _chances()
	if only.is_empty() or "defensive_trade".contains(only): _defensive_trade()
	_positions(only)
	print("%d failures" % failures.size())
	quit(1 if not failures.is_empty() else 0)

func _leaf_cache() -> void:
	for game: String in ["el1", "el2"]:
		var profile := _profile(game)
		if profile == null: continue
		var duel := Fixtures.build(profile, {"heroes": [{"health": 20}, {"health": 20}]})
		if duel == null:
			check(false, game + ": leaf evaluation fixture loads")
			continue
		var ctx := ELCombatSearch.Context.new()
		ctx.smart = true
		ctx.edition = game
		ctx.second = game == "el2"
		ctx.w = ELCombatSearch.steady_weights(ctx.second)
		duel.fair_specs = true
		var line := ELCombatSearch.Line.new()
		var value := ELCombatSearch._leaf(ctx, line, duel.search_copy())
		var copy := duel.search_copy()
		check(ELCombatSearch._leaf(ctx, line, copy) == value and ctx.leaf_hits == 1, game + ": identical leaves share their evaluation")
		copy.rng_state += 1
		ELCombatSearch._leaf(ctx, line, copy)
		copy.rng_state = duel.rng_state
		copy.spec_credit = {"0:STHN": 0.75}
		ELCombatSearch._leaf(ctx, line, copy)
		line.depth += 1
		ELCombatSearch._leaf(ctx, line, duel.search_copy())
		check(ctx.leaf_scores.size() == 4 and ctx.leaf_hits == 1, game + ": draw state, specialisation credit and line depth have separate evaluations")
		copy.scripts_began = true
		ELCombatSearch._leaf(ctx, line, copy)
		ELCombatSearch._leaf(ctx, line, copy)
		check(ctx.leaf_scores.size() == 4 and ctx.leaf_hits == 1, game + ": scripted leaves are read individually")

## A duplicate rune can draw from a different slot than the first copy.
## Compare the engine input to actual draws, including EL1's free cantrips.
func _forecast() -> void:
	if not ELCombatBrain.available: return
	for game: String in ["el1", "el2"]:
		var profile := _profile(game)
		if profile == null: continue
		var hero_setup := {"skills": {}, "health": 100, "spec": "NONE"}
		var duel := Fixtures.build(profile, {"fixed": false, "heroes": [hero_setup, hero_setup]})
		if duel == null:
			check(false, game + ": forecast fixture loads")
			continue
		for hero: Dictionary in duel.heroes:
			hero.deck = ["WTEL", "WTEL", "SPFG"]
			hero.spell_uses = [1, 3, -1 if game == "el1" else 2]
			hero.drawn = []
		var ctx := Fixtures.context(profile, 0)
		for restricted: bool in [false, true]:
			ctx.restricted = restricted
			ELCombatBrain.ask(ctx, duel, 1, 1000, true, 5)
			var words := ELCombatBrain.last_packed.to_int32_array()
			var copy := duel.search_copy()
			var matched := true
			var second_copy := false
			var free_cantrip := false
			for draw in ELCombatBrain.DRAWS:
				for side: int in [1, 0]:
					var before: int = copy.heroes[side].hand.size()
					if not copy.end_phase() or copy.active_side() != side:
						matched = false
						break
					var dealt: bool = copy.heroes[side].hand.size() > before
					var page := int(copy.heroes[side].hand_slots.back()) if dealt else -1
					var slot := HEADER + 2 * HERO + 2 * TYPICAL + side * HAND + (ELCombatBrain.HAND + draw) * CARD
					if not dealt:
						matched = matched and words[slot] == -2
						continue
					var card := String(copy.heroes[side].hand.back())
					if card not in ["WTEL", "SPFG"]: continue
					second_copy = second_copy or page == 1
					free_cantrip = free_cantrip or (side == 0 and card == "SPFG" and page < 0)
					if restricted and side == 0 and page >= 0:
						matched = matched and words[slot] == -1
					else:
						var uses := int(copy.heroes[side].spell_uses[page]) + 1 if page >= 0 else 0
						matched = matched and words[slot] == copy.cost(card) and ((words[slot + 23] >> 16) & 63) == page + 1 and ((words[slot + 23] >> 22) & 127) == uses
			check(matched and second_copy and (game != "el1" or free_cantrip),
				"%s: forecast matches dealt rune slots, charges and free cards (restricted=%s)" % [game, restricted])
		# Two identical hidden cards from different pages must look alike
		# under fair information, including the charges sent to the engine.
		var previous := ELCombatSearch.smart_engine_info
		for policy: String in ["full", "fair"]:
			ELCombatSearch.smart_engine_info = policy
			var packed := []
			for page in 2:
				var hidden := duel.search_copy()
				hidden._give_card(1, "WTEL", page)
				ELCombatBrain.ask(ctx, hidden, 1, 1000, true, 5)
				packed.append(ELCombatBrain.last_packed)
			check((packed[0] == packed[1]) == (policy == "fair"),
				"%s: hidden duplicate rune follows %s information" % [game, policy])
		ELCombatSearch.smart_engine_info = previous

# --- The compiled lookahead ------------------------------------------------------

## One call of the library. heroes: [health, ether, channels] per side; units:
## [id, owner, power, toughness, flags, attacker it blocks or -1, enfeeblements,
## damage taken];
## hand: the computer's creature cards as [cost, power, toughness].
func _ask(ai: int, attacker: int, phase: int, turns: int, heroes: Array, units: Array, cards := false, hand: Array = []) -> Dictionary:
	var state := PackedInt32Array()
	state.resize(FIXED + units.size() * UNIT)
	state[0] = ELCombatBrain.VERSION
	state[1] = ai
	state[2] = attacker
	state[3] = phase
	state[4] = turns
	state[5] = 200000
	state[7] = 1600
	state[10] = 1
	state[11] = units.size()
	state[12] = 1 if cards else 0
	state[13] = 1 if phase == 0 else 0
	for side in 2:
		var at := HEADER + side * HERO
		var hero: Array = heroes[side]
		state[at] = hero[0]
		state[at + 1] = hero[1] if hero.size() > 1 else 5
		state[at + 2] = hero[2] if hero.size() > 2 else 5
	var hands := HEADER + 2 * HERO + 2 * TYPICAL
	for i in 2 * ELCombatBrain.SLOTS: state[hands + i * CARD] = -1
	for i in hand.size():
		var slot := hands + ai * HAND + i * CARD
		state[slot] = hand[i][0]
		state[slot + 1] = hand[i][1]
		state[slot + 2] = hand[i][2]
		state[slot + 3] = SICK
		state[slot + 5] = int((600 + 800 * int(hand[i][2]) + 1200 * int(hand[i][1])) * 0.7) - 800
		state[slot + 6] = state[slot + 5] - 350
		state[slot + 8] = 1
	var u := FIXED
	for unit: Array in units:
		for i in 5: state[u + i] = unit[i]
		state[u + 8] = 600 + 800 * int(unit[3]) + 1200 * int(unit[2])
		state[u + 9] = state[u + 8] - 500
		state[u + 11] = unit[5] if unit.size() > 5 else -1
		state[u + 12] = unit[6] if unit.size() > 6 else 0
		state[u + 13] = unit[7] if unit.size() > 7 else 0
		u += UNIT
	var out: PackedInt32Array = (ClassDB.class_call_static(&"ELNativeDuelBrain", &"search", state.to_byte_array()) as PackedByteArray).to_int32_array()
	if out.size() < 5: return {"status": 0, "value": 0, "choice": [], "searched": 0}
	return {"status": out[0], "value": out[1], "searched": out[3], "choice": Array(out.slice(5, 5 + out[4]))}

func _lookahead() -> void:
	if not ClassDB.class_exists(&"ELNativeDuelBrain"):
		print("SKIP: the compiled lookahead is not built for this platform")
		return
	var a := _ask(0, 0, 0, 2, [[10], [3]], [[2, 0, 3, 3, 0], [3, 0, 3, 3, 0], [4, 1, 1, 1, 0]])
	check(a.choice == [2, 3] and a.status == 1 and a.value == 1, "lookahead: two 3/3 against 3 health and one blocker both attack, a win this turn")
	a = _ask(0, 0, 0, 2, [[10], [5]], [[2, 0, 3, 3, 0], [3, 0, 3, 3, 0], [4, 1, 1, 1, 0]])
	check(a.choice == [2, 3] and a.status == 0, "lookahead: against 5 health they still both attack, with no win yet")
	a = _ask(0, 0, 0, 3, [[3], [10]], [[2, 0, 2, 2, 0], [3, 1, 3, 3, RESTING]])
	check(a.choice == [], "lookahead: at 3 health the only blocker stays home from a resting 3/3")
	a = _ask(0, 0, 0, 3, [[20], [10]], [[2, 0, 2, 2, 0], [3, 1, 3, 3, RESTING]])
	check(a.choice == [2], "lookahead: at 20 health it attacks past the resting 3/3")
	a = _ask(0, 0, 0, 3, [[20], [20]], [[2, 0, 2, 2, 0], [3, 1, 3, 3, 0]])
	check(a.choice == [], "lookahead: a 2/2 does not run into a ready 3/3")
	a = _ask(0, 1, 1, 2, [[4], [10]], [[2, 0, 2, 2, 0], [3, 0, 5, 5, 0], [4, 1, 4, 4, ATTACKING], [5, 1, 1, 1, ATTACKING]])
	check(a.choice == [2, 5, 3, 4], "lookahead: at 4 health the 5/5 blocks the 4/4 and the 2/2 the 1/1")
	a = _ask(0, 1, 1, 1, [[4], [10]], [[2, 0, 1, 1, 0], [4, 1, 4, 4, ATTACKING], [5, 1, 4, 4, ATTACKING]])
	check(a.status == -1 and a.value == 1, "lookahead: one blocker against two 4/4 at 4 health is a loss this turn")
	# Blocks already begun: two blockers stand on one attacker, three are free
	# and five attackers are open; stopping the two strongest and one more
	# leaves 14 damage at 21 health.
	var fight := [[2, 1, 9, 6, ATTACKING], [3, 1, 9, 6, ATTACKING], [4, 1, 9, 6, ATTACKING], [5, 1, 7, 4, ATTACKING], [6, 1, 7, 4, ATTACKING], [7, 1, 7, 4, ATTACKING],
		[8, 0, 9, 6, 0, 4], [9, 0, 7, 4, 0, 4], [10, 0, 9, 6, 0], [11, 0, 9, 6, 0], [12, 0, 7, 4, 0]]
	a = _ask(0, 1, 1, 1, [[21], [21]], fight)
	var stopped := {}
	for i in range(1, a.choice.size(), 2): stopped[a.choice[i]] = true
	check(a.status == 0 and stopped.has(2) and stopped.has(3) and stopped.size() == 3 and not stopped.has(4), "lookahead: with blocks begun on one attacker, the free blockers stop three others and the hero lives")
	# Three flyers at home against two dragons, one of them resting: two of
	# the three can kill an attacker together, so none is sent to die first.
	a = _ask(0, 0, 0, 2, [[25], [33]], [[3, 0, 5, 3, FLY | FIRST], [5, 0, 3, 3, FLY], [7, 0, 6, 7, FLY | SICK], [4, 1, 9, 8, FLY | RESTING], [6, 1, 8, 9, FLY]])
	check(a.choice == [], "lookahead: a third blocker is not thrown away so that the other two can block together")
	a = _ask(0, 0, 0, 3, [[4, 3, 3], [12, 3, 3]], [[2, 0, 3, 3, 0], [3, 1, 4, 4, RESTING | NO_UNTAP, -1, 1]])
	check(a.choice == [2], "lookahead: armies only, it attacks past an enfeebled 4/4")
	a = _ask(0, 0, 0, 3, [[4, 3, 3], [12, 3, 3]], [[2, 0, 3, 3, 0], [3, 1, 4, 4, RESTING | NO_UNTAP, -1, 1]], true)
	check(a.choice == [], "lookahead: with cards, the enemy can wake its 4/4, so the blocker stays")
	a = _ask(0, 0, 0, 3, [[3, 2, 2], [10, 0, 0]], [[2, 0, 2, 2, 0], [3, 1, 3, 3, RESTING]], true, [[2, 2, 2]])
	check(a.choice == [2], "lookahead: with cards, a 2/2 in hand will block, so the 2/2 in play attacks")
	# Two 2/6 alike but for wounds are not one kind: the wounded one (five
	# damage taken) would die to the ready 1/3 for nothing, so it stays home
	# (the two once counted as one, and so went or stayed together).
	a = _ask(0, 0, 0, 2, [[20], [20]], [[2, 0, 2, 6, 0, -1, 0, 5], [3, 0, 2, 6, 0], [4, 1, 1, 3, 0]])
	check(not a.choice.has(2), "lookahead: of two 2/6, the one at five damage is not sent into a ready 1/3 (%s)" % [a.choice])

func _passing() -> void:
	if not ELCombatBrain.available: return
	var previous := ELCombatSearch.smart_engine
	ELCombatSearch.smart_engine = true
	for game: String in ["el1", "el2"]:
		var profile := _profile(game)
		if profile == null: continue
		var duel := Fixtures.build(profile, {
			"heroes": [{"mana": 2, "hand": ["ERQA"]}, {"mana": 0, "health": 1}],
			"creatures": [{"owner": 0, "card": "GBAT", "power": 1, "flags": ["Fly"]}, {"owner": 1, "card": "KBGD", "toughness": 1, "flags": []}],
			"attacks": [2],
		})
		if duel == null:
			check(false, game + ": Earthquake fixture loads")
			continue
		duel.smart_sides = [0]
		var ctx := Fixtures.context(profile, 0)
		var offered := ELCombatBrain.weigh(ctx, duel, 2, 20000, 4)
		var offered_pass := offered.any(func(item: Dictionary) -> bool: return item.command.kind == "end_phase")
		var offered_quake := offered.any(func(item: Dictionary) -> bool: return item.command.get("card") == "ERQA")
		check(duel.maximum_power("ERQA") == 0 and offered_pass and not offered_quake,
			game + ": an Earthquake with zero damage is left out of the ordinary search")
		var tied := duel.search_copy()
		tied.heroes[0].mana = 3
		var prove := ELCombatSearch.smart_engine_prove
		ELCombatSearch.smart_engine_prove = 0
		var answer := ELCombatBrain.choose(ctx, tied, 2, 20000, 4)
		ELCombatSearch.smart_engine_prove = prove
		check(answer.get("command", {}).get("kind") == "end_phase",
			game + ": ordinary search passes when casting Earthquake wins just as soon")
		ELPracticeAI.step(duel)
		check(duel.phase != ELDuel.Phase.ATTACK and duel.heroes[0].hand.has("ERQA"),
			game + ": smart AI passes with lethal damage already attacking and keeps Earthquake")
		duel = Fixtures.build(profile, {
			"heroes": [{"mana": 3, "hand": ["ERQA"]}, {"mana": 0, "health": 1}],
			"creatures": [{"owner": 0, "card": "GBAT", "power": 1, "toughness": 2, "flags": []}, {"owner": 1, "card": "KBGD", "toughness": 1, "flags": []}],
			"attacks": [2],
		})
		if duel == null:
			check(false, game + ": positive Earthquake fixture loads")
			continue
		duel.smart_sides = [0]
		var command := ELCombatSearch.think(duel)
		check(command.get("card") == "ERQA" and command.get("power") == 1 and ELCombatSearch.apply(duel, command) and duel.army(1).is_empty(),
			game + ": smart AI casts Earthquake to remove the blocker for lethal damage")
		_discard_targets(profile, ctx)
		_defensive_ether(profile)
	ELCombatSearch.smart_engine = previous

## A short search used to lose the 1/3 without killing either attacker.
## More blockers on the 6/4 take it down for the same cost.
func _defensive_trade() -> void:
	var profile := _profile("el1")
	if profile == null: return
	var duel := Fixtures.build(profile, {
		"attacker": 1, "phase": "defence", "attacks": [6, 7],
		"heroes": [{"health": 30, "mana": 0}, {"health": 30, "mana": 0}],
		"creatures": [{"owner": 0, "card": "KBWR"}, {"owner": 0, "card": "PRAT"},
			{"owner": 0, "card": "KBGD"}, {"owner": 0, "card": "ORGD"},
			{"owner": 1, "card": "OREL"}, {"owner": 1, "card": "PRAT"}],
	})
	if duel == null:
		check(false, "el1: defensive trade fixture loads")
		return
	var line := [{"kind": "block", "id": 3, "target": 7}, {"kind": "block", "id": 4, "target": 6},
		{"kind": "block", "id": 5, "target": 6}, {"kind": "end_phase"}]
	var improved := ELCombatSearch._surviving_defence(Fixtures.context(profile, 0), duel, line, true)
	for step: Dictionary in improved.get("line", line):
		if not ELCombatSearch.apply(duel, step): break
	check(duel.phase == ELDuel.Phase.ATTACK and duel.heroes[0].health == 30
		and duel.army(0).size() >= 3 and not duel.creatures.has(6),
		"el1: a short defence kills the 6/4 while preserving three blockers and all hero health")
	# The 1/1 stays ready after attacking. Blocking the 6/4 instead saves
	# five health but lets the 1/1 stop the winning counterattack.
	duel = Fixtures.build(profile, {
		"attacker": 1, "phase": "defence", "attacks": [3, 4],
		"heroes": [{"health": 20, "mana": 0}, {"health": 6, "mana": 0}],
		"creatures": [{"owner": 0, "card": "WLBL", "flags": []},
			{"owner": 1, "card": "OREL", "flags": []}, {"owner": 1, "card": "STRT", "flags": ["Restless"]}],
	})
	if duel == null:
		check(false, "el1: restless counterattack fixture loads")
		return
	line = [{"kind": "block", "id": 2, "target": 4}, {"kind": "end_phase"}]
	improved = ELCombatSearch._surviving_defence(Fixtures.context(profile, 0), duel, line, true)
	for step: Dictionary in improved.get("line", line):
		if not ELCombatSearch.apply(duel, step): break
	check(duel.toggle_attack(2) and duel.end_phase() and not duel.block_problem(4, 2).is_empty()
		and duel.end_phase() and duel.winner == 0,
		"el1: the only ready blocker is removed for the winning counterattack")

func _defensive_ether(profile: ELProfile) -> void:
	var duel := Fixtures.build(profile, {
		"heroes": [{"health": 12, "mana": 1, "hand": ["MNTP", "FOGG"]}, {"health": 20, "mana": 0}],
		"creatures": [{"owner": 1, "card": "GROG", "power": 3, "toughness": 4},
			{"owner": 0, "card": "KBWR", "power": 2, "toughness": 2, "resting": true}],
	})
	if duel == null:
		check(false, profile.id + ": defensive ether fixture loads")
		return
	duel.smart_sides = [0]
	ELPracticeAI.step(duel)
	check(duel.heroes[0].hand == ["FOGG"] and duel.available_mana(0) >= duel.cost("FOGG"),
		profile.id + ": Ether Tap funds Fog on the opponent's turn")
	for i in 4:
		if duel.active_side() != 0: break
		ELPracticeAI.step(duel)
	if not duel.toggle_attack(2) or not duel.end_phase():
		check(false, profile.id + ": the ogre can attack")
		return
	for i in 4:
		if duel.phase != ELDuel.Phase.DEFENCE: break
		ELPracticeAI.step(duel)
	check(duel.phase == ELDuel.Phase.ATTACK and duel.heroes[0].hand.is_empty() and duel.heroes[0].health == 12,
		profile.id + ": the AI casts Fog in defence and prevents the ogre's damage")

func _aftershock() -> void:
	if not ELCombatSearch.smart_engine or not ELCombatBrain.available: return
	var profile := _profile("el2")
	if profile == null: return
	var puzzles := ELPuzzles.list("el2")
	var index := puzzles.find_custom(func(entry: Dictionary) -> bool: return entry.id == "el2_tactical_v2_battlecraft_aftershock")
	var run := ELPuzzles.Run.new()
	var opened := index >= 0 and run.begin(profile, index)
	check(opened, "Aftershock opens")
	if not opened: return
	var duel := run.duel
	var hand: Array = duel.heroes[0].hand
	var defending := (duel.cast(hand.find("WEAK"), 4) and duel.cast(hand.find("LGST"))
		and duel.toggle_attack(2) and duel.toggle_attack(3) and duel.end_phase())
	check(defending, "Aftershock reaches its first defence")
	if not defending: return
	duel.smart_sides = [1]
	for step in 8:
		if duel.phase != ELDuel.Phase.DEFENCE: break
		ELPracticeAI.step(duel)
	check(duel.phase == ELDuel.Phase.ATTACK and duel.attacker == 1 and int(duel.heroes[1].health) == 11,
		"Aftershock: the defender keeps the Fingus block and takes only 7 damage")

## What a turn's end is worth to the hero giving it, as chance may have it.
func _end_worth(profile: ELProfile, spec: Dictionary, setup := {}) -> float:
	var duel := Fixtures.build(profile, spec)
	if duel == null: return NAN
	duel.setup.merge(setup, true)
	var ctx := ELCombatSearch.Context.new()
	ctx.smart = true
	ctx.ai = duel.active_side()
	ctx.edition = profile.id
	ctx.second = profile.id == "el2"
	ctx.w = ELCombatSearch.steady_weights(ctx.second)
	for item: Dictionary in ELCombatBrain.weigh(ctx, duel, 2, 400000, 6):
		if item.command.get("kind") == "end_phase": return float(item.value)
	return NAN

## What chance decides is known beforehand: the card a creature's blow takes
## out of a hand, whether a week's event strikes as a turn begins and what it
## strikes. The engine ends up where the duel does, whatever the dice.
func _chances() -> void:
	if not ELCombatSearch.smart_engine or not ELCombatBrain.available: return
	for game: String in ["el1", "el2"]:
		var profile := _profile(game)
		if profile == null: continue
		var off: Array[String] = []
		var taken := {}
		for week: String in ["", "ADMN", "CRDS", "CRRG", "ENDS"] if game == "el1" else [""]:
			for seed in 12:
				var duel := Fixtures.build(profile, {"attacker": 1, "phase": "defence", "attacks": [2], "rng": 7 + seed * 4099, "heroes": [
					{"health": 20, "mana": 0, "channels": 4, "turns": 6, "hand": ["OREL", "ZAPP", "GROG", "MGHT"], "grave": ["OREL", "GROG"], "enchantments": ["LSDS"]},
					{"health": 20, "mana": 0, "channels": 4, "turns": 6}],
					"creatures": [{"card": "GBGN", "owner": 1}, {"card": "ORSH", "owner": 0}, {"card": "GROG", "owner": 0}, {"card": "OREL", "owner": 1}]})
				if duel == null: continue
				for side in 2:
					duel.heroes[side].deck = ["ZAPP", "MGHT", "GROG", "OREL", "LSDS", "ORSH"]
					duel.heroes[side].spell_uses = [9, 9, 9, 9, 9, 9]
				if not week.is_empty(): duel.setup.merge({"astronomical_events": true, "combat_event": week}, true)
				var ctx := ELCombatSearch.Context.new()
				ctx.smart = true
				ctx.ai = duel.active_side()
				ctx.edition = game
				ctx.second = game == "el2"
				ctx.w = ELCombatSearch.steady_weights(ctx.second)
				var start := duel.search_copy()
				var before := duel.history.size()
				var commands: Array = []
				for step in 7:
					if duel.phase == ELDuel.Phase.FINISHED or not duel.end_phase(): break
					commands.append([0, 0, 0, 0])
				var told := ELCombatBrain.fight(ctx, start, 4, commands, 200000)
				var events := duel.history.slice(before)
				for e: Dictionary in events:
					if e.kind == "discard": taken[e.card] = true
				var real: Array = duel.heroes.map(func(h: Dictionary) -> Array: return [int(h.health), int(h.mana), int(h.channels), h.hand.size(), h.grave.size()])
				var read: Array = [0, 1].map(func(side: int) -> Array: return [told.health[side], told.ether[side], told.channels[side], told.counts.hands[side], told.counts.graves[side]] if not told.is_empty() else [])
				if real != read or not told.get("dice", false) or int(told.get("rng", -1)) != duel.rng_state: off.append("%s %d: %s, not %s" % [week, seed, read, real])
		check(off.is_empty(), "chances, %s: the engine knows every roll (%s)" % [game, off.slice(0, 3)])
		check(taken.size() > 1, "chances, %s: the dice take different cards (%s)" % [game, taken.keys()])

func _discard_targets(profile: ELProfile, ctx: ELCombatSearch.Context) -> void:
	for card: String in ["MALS", "CURS"]:
		var discard := "ERQA" if card == "MALS" else "MTPT"
		var keep := "MTPT" if card == "MALS" else "ERQA"
		for eligible: bool in [false, true]:
			var duel := Fixtures.build(profile, {"heroes": [
				{"mana": 3, "hand": [card]}, {"mana": 0, "hand": [discard if eligible else keep]},
			]})
			var label := "%s: %s against %s" % [profile.id, card, discard if eligible else keep]
			if duel == null:
				check(false, label + " loads")
				continue
			var offered := ELCombatBrain.weigh(ctx, duel, 2, 20000, 4)
			var cast := offered.any(func(item: Dictionary) -> bool: return item.command.get("card") == card and item.command.get("target") == 1)
			check(cast == eligible, label + (" is worth considering" if eligible else " is omitted from the ordinary search"))

# --- Positions from real duels -----------------------------------------------------

func _profile(game: String) -> ELProfile:
	if profiles.has(game): return profiles[game]
	var folder := _arg(game, "")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get(game, ""))
	var profile := ELProfile.new()
	profiles[game] = profile if not folder.is_empty() and profile.mount(game, folder) else null
	if profiles[game] == null: print("SKIP: no files of %s" % game)
	return profiles[game]

func _positions(only: String) -> void:
	var folder := ProjectSettings.globalize_path("res://").path_join("../tools/duel_ai_positions").simplify_path()
	var names := Array(DirAccess.get_files_at(folder))
	names.sort()
	if names.is_empty(): check(false, "positions found in " + folder)
	for name: String in names:
		if not name.ends_with(".json") or (not only.is_empty() and not name.contains(only)): continue
		var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(name)))
		if document is not Dictionary or not document.has("expect"):
			check(false, name + ": readable, with an expectation")
			continue
		if document.expect.has("retired") and only.is_empty():
			print("NOTE: %s: %s" % [name.get_basename(), document.expect.retired])
			continue
		var profile := _profile(String(document.state.profile))
		if profile == null: continue
		var duel := ELDuel.new()
		if not duel.restore(profile, document):
			check(false, "%s: restores (%s)" % [name, duel.error])
			continue
		var budget := ELCombatSearch.smart_engine_budget
		var time_cap := ELCombatSearch.smart_engine_ms
		var workers := ELCombatSearch.smart_engine_workers
		ELCombatSearch.smart_engine_workers = int(document.expect.get("workers", workers))
		if document.expect.has("engine_budget"):
			ELCombatSearch.smart_engine_budget = int(document.expect.engine_budget)
			ELCombatSearch.smart_engine_ms = 0
		# --budget=N puts every position to another depth than its own.
		if not _arg("budget", "").is_empty():
			ELCombatSearch.smart_engine_budget = int(_arg("budget", ""))
			ELCombatSearch.smart_engine_ms = 0
		# What was right without knowing the draws and rolls to come is asked
		# of a player who doesn't: knowing them, another move may be as good.
		var info := ELCombatSearch.smart_engine_info
		if document.expect.get("fair", false) or _arg("fair", "") == "1": ELCombatSearch.smart_engine_info = "fair"
		var result := _play(duel, document.expect)
		ELCombatSearch.smart_engine_info = info
		ELCombatSearch.smart_engine_budget = budget
		ELCombatSearch.smart_engine_ms = time_cap
		ELCombatSearch.smart_engine_workers = workers
		check(result.is_empty(), "%s: %s%s" % [name.get_basename(), document.get("about", ""), "" if result.is_empty() else " -- " + result])

## Plays the position until the expectation is settled; "" when it is met.
func _play(duel: ELDuel, expect: Dictionary) -> String:
	var side := int(expect.side)
	var kind := String(expect.kind)
	var turn := [duel.round_number, duel.attacker]
	var phase := duel.phase
	var attacked := false
	var uses := 0
	var army := duel.army(side).size()
	var foes := duel.army(1 - side).size()
	var health := int(duel.heroes[1 - side].health)
	var said: Array[String] = []
	var retain: Array = expect.get("retain", []).duplicate()
	# An ability or spell may be given turns of its hero to be used in (`within`): one
	# that costs health is as well used a turn later as at once.
	var within := int(expect.get("within", 1))
	var own_turns := 1
	var last := turn
	for step in 80 * within:
		if duel.phase == ELDuel.Phase.FINISHED: break
		var over := [duel.round_number, duel.attacker] != turn
		if [duel.round_number, duel.attacker] != last:
			last = [duel.round_number, duel.attacker]
			if duel.attacker == side: own_turns += 1
		match kind:
			"win", "keep", "aim": if over: break
			"survive":
				if over or duel.phase != ELDuel.Phase.DEFENCE:
					if not expect.get("include_opening", false): break
					if not over or duel.active_side() != side or duel.phase != ELDuel.Phase.ATTACK:
						return "expected defender's next attack phase: " + ", ".join(said)
			"attack", "spare", "develop": if over or duel.phase != phase: break
			"use", "cast":
				if within > 1:
					if own_turns > within: break
				elif over or duel.phase != phase: break
		var acting := duel.active_side()
		var smart: Array[int] = [acting]
		duel.smart_sides = smart
		var command := ELCombatSearch.think(duel)
		var harm := own_harm(duel, acting, command)
		# A command counts only once the rules have taken it.
		var applied := not command.is_empty() and ELCombatSearch.apply(duel, command)
		if kind == "hold":
			return "" if applied and acting == side and command.kind == "end_phase" else "expected a pass, got " + str(command)
		if kind == "survive" and over:
			if not applied: return "invalid opening command: " + _describe(command)
			said.append(_describe(command))
			break
		if acting == side:
			said.append(_describe(command) + ("" if applied or command.is_empty() else " (refused)"))
			if applied and not retain.is_empty():
				if command.kind == "cast": retain.erase(command.card)
				if command.kind == "ability": retain.erase(command.key)
			if applied and command.get("kind", "") == "attack": attacked = true
			if attacked and kind == "keep" and expect.get("hold_back", false):
				return "committed to the attack: " + ", ".join(said)
			if applied and kind == "spare" and command.get("kind", "") == "cast" and command.get("card", "") == expect.get("card", ""): return "cast it: " + ", ".join(said)
			if applied and kind == "spare" and command.get("kind", "") == "ability" and command.get("key", "") == expect.get("ability", ""):
				uses += 1
				if uses > int(expect.get("most", 0)): return "used it: " + ", ".join(said)
			if applied and kind == "use" and attacked and expect.get("before_attack", false): return "attacked first: " + ", ".join(said)
			if applied and kind == "use" and command.get("kind", "") == "ability" and command.get("key", "") == expect.ability: return ""
			if applied and kind == "cast" and command.get("kind", "") == "cast" and command.get("card", "") == expect.card: return ""
			if applied and kind == "aim" and not harm.is_empty(): return "aimed at the wrong side: " + harm + " (" + ", ".join(said) + ")"
		if not applied: duel.end_phase()
	var finished := duel.phase == ELDuel.Phase.FINISHED
	var line := ", ".join(said)
	match kind:
		"win": return "" if finished and duel.winner == side else "no win: " + line
		"survive":
			if duel.phase == ELDuel.Phase.DEFENCE and [duel.round_number, duel.attacker] == turn:
				return "defence never ended: " + line
			if finished and duel.winner != side: return "the hero died: " + line
			if expect.has("remove") and duel.creatures.has(int(expect.remove)):
				return "left the attacker alive: " + line
			for id in expect.get("ready_ids", []):
				if not duel.ready(int(id)): return "lost or exhausted #%d: %s" % [int(id), line]
			if duel.army(side).size() < int(expect.get("min_army", 0)):
				return "too few defenders left: " + line
			if expect.has("army_card") and not duel.army(side).any(func(unit: Dictionary) -> bool: return unit.card == expect.army_card):
				return "missing %s after defending: %s" % [expect.army_card, line]
			if expect.has("min_health") and int(duel.heroes[side].health) < int(expect.min_health):
				return "defended with %d health: %s" % [int(duel.heroes[side].health), line]
			return ""
		"develop":
			if not retain.is_empty(): return "dropped planned actions %s: %s" % [str(retain), line]
			if expect.get("clear_creatures", false) and (not duel.army(1 - side).is_empty() \
					or duel.heroes[1 - side].hand.any(func(card: String) -> bool: return duel.profile.table("CombatCreatures").has(card))):
				return "opponent can still field a creature: " + line
			if duel.creatures.has(int(expect.remove)): return "left the opposing creature alive: " + line
			if not duel.army(side).any(func(unit: Dictionary) -> bool: return unit.card == expect.army_card):
				return "missing %s after development: %s" % [expect.army_card, line]
			return ""
		"attack":
			if finished and duel.winner == side: return ""
			if not attacked: return "no attack: " + line
			if duel.attacks.size() < int(expect.get("min_attackers", 0)): return "too few attackers: " + line
			if not retain.is_empty(): return "dropped planned actions %s: %s" % [str(retain), line]
			if expect.has("min_second_power"):
				var powers := duel.attacks.map(func(id: int) -> int: return duel.creatures[id].power)
				powers.sort()
				if powers.size() < 2 or powers[-2] < expect.min_second_power: return "only one strong attacker: " + line
			if duel.global_enchantment_count("LSDS") < int(expect.get("min_attack_tax", 0)):
				return "lifted the attack tax before the counterattack: " + line
			if int(duel.heroes[side].mana) < int(expect.get("min_ether", 0)):
				return "only %d ether left after declaring attackers: %s" % [duel.heroes[side].mana, line]
			return ""
		"spare":
			if expect.has("army_card") and not duel.army(side).any(func(unit: Dictionary) -> bool: return unit.card == expect.army_card):
				return "missing %s after saving the spell: %s" % [expect.army_card, line]
			return "no attack: " + line if expect.get("attack", false) and not attacked else ""
		"use": return "not used: " + line
		"cast": return "not cast: " + line
		"aim": return "" if not expect.get("win", false) or (finished and duel.winner == side) else "no win: " + line
		"keep":
			if finished: return ""
			if not retain.is_empty(): return "dropped planned actions %s: %s" % [str(retain), line]
			for target in expect.get("withstand_sting", []):
				var tested := false
				for unit: Dictionary in duel.army(1 - side):
					if not duel.can_use_ability(unit.id, "sting", duel.abilities(unit.id)): continue
					var trial := duel.search_copy()
					tested = trial.use_ability(unit.id, "sting", int(target))
					var alive := trial.creatures.has(int(target))
					if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
					if tested and not alive: return "one Sting kills #%d: %s" % [int(target), line]
					if tested: break
				if not tested: return "could not test Sting on #%d: %s" % [int(target), line]
			for id in expect.get("ready_ids", []):
				if not duel.ready(int(id)): return "lost or exhausted #%d: %s" % [int(id), line]
			if expect.has("ready") and not duel.ready(int(expect.ready)):
				return "left the counterattack uncovered: " + line
			var lost := duel.army(side).size() < int(expect.get("min_army", army))
			var gained := duel.army(1 - side).size() < foes or int(duel.heroes[1 - side].health) < health
			return "" if not lost or gained else "lost a creature for nothing: " + line
	return ""

## What a command of `side` aims at its own side that harms it ("" for
## nothing): the cards the original opponent keeps for the other side
## (ELCombatSearch.SPELL_SIDES, bit 1 creatures, bit 3 heroes), the hero's
## fireball and the creatures' harmful abilities.
static func own_harm(duel: ELDuel, side: int, command: Dictionary) -> String:
	var target := int(command.get("target", -1))
	if target < 0 or command.get("kind", "") not in ["cast", "ability"]: return ""
	var own := target == side if target < 2 else duel.creatures.has(target) and int(duel.creatures[target].owner) == side
	var flags := 0
	if command.kind == "cast": flags = int(ELCombatSearch.SPELL_SIDES.get(duel.profile.id, {}).get(String(command.card), 0))
	# A spell for its own creatures laid on one of the other side's (ether
	# breeze and storm pay their caster wherever they lie).
	if not own and target >= 2 and duel.creatures.has(target) and flags & 3 == 1 and String(command.get("card", "")) not in ELCombatSearch.ANY_SIDE_HOSTS:
		return "%s on the other side's %s" % [command.card, String(duel.creatures[target].card)]
	if not own: return ""
	elif String(command.get("key", "")).get_slice(":", 0) in ["fireball", "sting", "gaze", "hunt", "spores", "tap_target", "tap_race", "pale_devour"]: flags = 0xa
	if not (flags & (8 if target < 2 else 2)): return ""
	return "%s at %s" % [command.get("card", command.get("key", "")), "its hero" if target < 2 else String(duel.creatures[target].card)]

func _describe(command: Dictionary) -> String:
	match String(command.get("kind", "")):
		"cast": return "cast %s%s" % [command.card, " at #%d" % int(command.target) if int(command.get("target", -1)) >= 0 else ""]
		"attack": return "attack #%d" % command.id
		"block": return "#%d blocks #%d" % [command.id, command.target]
		"ability": return "%s of #%d" % [command.key, command.id]
	return "end"

# --- Proofs on hand-made duels -----------------------------------------------------

## A proof of `side` winning within `turns` own turns, on a duel restored
## from a fixture (tools/duel_fixtures.gd).
func _proof(profile: ELProfile, duel: ELDuel, side: int, turns: int, budget := 2000000) -> Dictionary:
	ELCombatSearch._proofs.clear()
	ELCombatSearch._plans.clear()
	return ELCombatBrain.prove(Fixtures.context(profile, side), duel, turns, budget)

func _fixtures() -> void:
	if not ClassDB.class_exists(&"ELNativeDuelBrain") or not ELCombatBrain.available:
		print("SKIP: the compiled engine is not built for this platform")
		return
	var el1 := _profile("el1")
	if el1 == null: return
	# A defence of one choice among several: an unblockable 5/5 attacks a hero
	# at 1 health and 1 ether, whose creatures both rest. Sacrificing the 5/5
	# (ether + power + toughness - 1) pays for three Lesser Healings and the
	# hero lives at 2; the 1/1 pays for only two.
	var duel := Fixtures.build(el1, {"attacker": 1, "phase": "defence", "attacks": [4],
		"heroes": [{"health": 1, "mana": 1, "enchantments": ["SACR", "LSHE", "LSHE", "LSHE"]}, {"health": 20, "mana": 0}],
		"creatures": [{"card": "KBWR", "owner": 0, "power": 1, "toughness": 1, "resting": true},
			{"card": "GROG", "owner": 0, "power": 5, "toughness": 5, "resting": true},
			{"card": "STAB", "owner": 1, "power": 5, "toughness": 5, "flags": ["UB"]}]})
	check(duel != null, "fixture: sacrifice defence restores")
	if duel != null:
		var proof := _proof(el1, duel, 1, 1)
		check(not proof.is_empty() and int(proof.turns) == 0 and int(proof.get("settled", 0)) >= 1,
			"proof: the attack is no win, for sacrificing the 5/5 heals the hero out of reach (%s)" % _proof_said(proof))
	# Attacks strike in the order sent: the disenchanting 3/5 first strips the
	# Stone Skin (1 + 6 = 7 against 7 health), the 6/5 first does not.
	var el2 := _profile("el2")
	duel = null if el2 == null else Fixtures.build(el2, {"heroes": [{"health": 20, "mana": 0}, {"health": 7, "mana": 0, "enchantments": ["STSK"]}],
		"creatures": [{"card": "GROG", "owner": 0, "power": 6, "toughness": 5},
			{"card": "IRAB", "owner": 0, "power": 3, "toughness": 5, "flags": ["Disenchant"]}]})
	if el2 != null: check(duel != null, "fixture: stone skin restores")
	if duel != null:
		var proof := _proof(el2, duel, 0, 1)
		check(int(proof.get("turns", 0)) == 1, "proof: the disenchanter attacks first and the hero falls (%s)" % _proof_said(proof))
		check(Fixtures.play_proof(el2, duel, 0, 1, 2000000) == 0, "proof: the stone skin win holds when played by the rules")
	# Hero abilities deal damage too: two Fireballs (2 each) and 2 ether
	# against 3 health.
	duel = Fixtures.build(el1, {"heroes": [{"health": 20, "mana": 2, "enchantments": ["FRBL", "FRBL"]}, {"health": 3, "mana": 0}], "creatures": []})
	check(duel != null, "fixture: two fireballs restore")
	if duel != null:
		var proof := _proof(el1, duel, 0, 1)
		check(int(proof.get("turns", 0)) == 1 and int(proof.get("positions", 0)) > 0, "proof: two fireballs at 3 health are a win (%s)" % _proof_said(proof))
		check(Fixtures.play_proof(el1, duel, 0, 1, 2000000) == 0, "proof: the fireball win holds when played by the rules")
	# A hand of one card more than the model holds: no proof stands.
	var nine: Array = []
	for i in ELCombatBrain.HAND + 1: nine.append("MGHT")
	duel = Fixtures.build(el1, {"heroes": [{"health": 20, "mana": 0, "hand": nine}, {"health": 20, "mana": 0}], "creatures": []})
	if duel != null:
		var proof := _proof(el1, duel, 0, 1)
		check(bool(proof.get("incomplete", false)) and int(proof.get("turns", 0)) == 0, "proof: a hand of one card too many is told as more than the model holds (%s)" % _proof_said(proof))
	# A spell of any power is read at every power: two 6/6 against 12 health
	# and blockers 1/2 and 1/5 win only by Comets (1 + X) of X2 and X5, which
	# 9 ether pays for and 8 does not. (Comet is no defence spell: the hero
	# attacked cannot answer with it.)
	if el2 != null:
		for ether: int in [9, 8]:
			duel = Fixtures.build(el2, {"heroes": [{"health": 20, "mana": ether, "hand": ["COMT", "COMT"]}, {"health": 12, "mana": 0}],
				"creatures": [{"card": "GROG", "owner": 0, "power": 6, "toughness": 6, "flags": []}, {"card": "GROG", "owner": 0, "power": 6, "toughness": 6, "flags": []},
					{"card": "GROG", "owner": 1, "power": 1, "toughness": 2, "flags": []}, {"card": "GROG", "owner": 1, "power": 1, "toughness": 5, "flags": []}]})
			check(duel != null, "fixture: two comets restore")
			if duel == null: continue
			var proof := _proof(el2, duel, 0, 1)
			check((int(proof.get("turns", 0)) == 1) == (ether == 9), "proof: two Comets and %d ether %s both blockers (%s)" % [ether, "clear" if ether == 9 else "do not clear", _proof_said(proof)])
			if ether == 9 and int(proof.get("turns", 0)) == 1: check(Fixtures.play_proof(el2, duel, 0, 1, 2000000) == 0, "proof: the Comet win holds when played by the rules")
		# Combine gives up any creature for any other: the 9/9 for the flying
		# 1/1, which then stops a flying, trampling 10/10 whole.
		duel = Fixtures.build(el2, {"heroes": [{"health": 20, "mana": 0}, {"health": 5, "mana": 5, "enchantments": ["CMBN"]}],
			"creatures": [{"card": "GROG", "owner": 0, "power": 10, "toughness": 10, "flags": ["Fly", "Trample"]},
				{"card": "GROG", "owner": 1, "power": 9, "toughness": 9, "flags": []}, {"card": "GROG", "owner": 1, "power": 1, "toughness": 1, "flags": ["Fly"]}]})
		check(duel != null, "fixture: combine defence restores")
		if duel != null:
			var proof := _proof(el2, duel, 0, 1)
			check(int(proof.get("turns", 0)) == 0, "proof: the attack is no win, for the 9/9 combined into the flier stops it (%s)" % _proof_said(proof))
		# Blocks fight in the order they were set: the trampling 6/1 stopped by
		# the 0/5 first and the walking horror second sends nothing on, and the
		# flying 5/4 alone leaves the hero at 1.
		duel = Fixtures.build(el2, {"heroes": [{"health": 1, "mana": 0}, {"health": 6, "mana": 0}],
			"creatures": [{"card": "GROG", "owner": 0, "power": 1, "toughness": 1, "flags": []},
				{"card": "GROG", "owner": 0, "power": 5, "toughness": 4, "flags": ["Fly"]},
				{"card": "GROG", "owner": 0, "power": 6, "toughness": 1, "flags": ["Trample"], "enchantments": ["LFGR"]},
				{"card": "WKHR", "owner": 1, "power": 0, "toughness": 1}, {"card": "GROG", "owner": 1, "power": 0, "toughness": 5, "flags": []},
				{"card": "GROG", "owner": 1, "power": 0, "toughness": 1, "flags": []}]})
		check(duel != null, "fixture: ordered blocks restore")
		if duel != null:
			var proof := _proof(el2, duel, 0, 1)
			check(int(proof.get("turns", 0)) == 0, "proof: the attack is no win against blocks set in the right order (%s)" % _proof_said(proof))
			if int(proof.get("turns", 0)) > 0: check(Fixtures.play_proof(el2, duel, 0, 1, 2000000) == 0, "proof: the claimed win holds when played by the rules")
	# What the engine is told under the full policy (the default) hangs on
	# the cards the other hero drew and on the duel's run of chance, which
	# holds the cards both heroes will draw; under the fair policy, set here
	# by name, it hangs on neither. A card that came into the other hand in the
	# open is told by name either way, and a puzzle is always told in full.
	var info_default := ELCombatSearch.smart_engine_info
	check(info_default == "full", "information: the smarter player's policy is \"full\" by default")
	for policy: String in ["full", "fair"]:
		(ELCombatSearch as Script).set("smart_engine_info", policy)
		for what: String in ["the cards the other hero drew", "the duel's run of chance", "a card the other hero was given in the open"]:
			var told: Array = []
			for variant in 2:
				var other: Array = [["MGHT", "MGHT"], ["DELS", "ENFL"]][variant if what != "the duel's run of chance" else 0]
				duel = Fixtures.drawn_hands(el1, other, variant if what == "the duel's run of chance" else 0, what.begins_with("a card"))
				if duel == null: continue
				ELCombatBrain.ask(Fixtures.context(el1, 0), duel, 1, 1000, true, 5)
				told.append(ELCombatBrain.last_packed)
			var hangs: bool = policy == "full" or what.begins_with("a card")
			check(told.size() == 2 and (told[0] != told[1]) == hangs,
				"information: under \"%s\" the packed position %s on %s" % [policy, "hangs" if hangs else "does not hang", what])
	(ELCombatSearch as Script).set("smart_engine_info", "fair")
	# Under the fair policy no win is proved over a hero that may hold a card
	# to stop it: an ogre attacks a hero at 1 health with no blocker, whose
	# book holds a Fog and whose hand a card it drew. With ether for the Fog
	# the win is not proved; with none it is.
	for ether: int in [0, 10]:
		duel = Fixtures.drawn_hands(el1, ["MGHT"])
		if duel == null: continue
		duel.creatures.erase(3)
		duel.heroes[1].health = 1
		duel.heroes[1].mana = ether
		duel.heroes[1].deck = ["STRT", "FOGG"]
		duel.heroes[1].spell_uses = [-1, -1]
		var proof := _proof(el1, duel, 0, 1)
		check((int(proof.get("turns", 0)) == 1) == (ether == 0), "information: a win over a hero with %d ether, a Fog in its book and a card nobody saw is %s (%s)" % [ether, "proved" if ether == 0 else "not proved", _proof_said(proof)])
	duel = Fixtures.drawn_hands(el1, ["DELS", "ENFL"])
	if duel != null:
		check(ELCombatSearch.info_policy(duel) == "fair", "information: with the policy set to \"fair\" a duel whose books deal is read under it")
		(ELCombatSearch as Script).set("smart_engine_info", "full")
		check(ELCombatSearch.info_policy(duel) == "full", "information: with the policy left at \"full\" such a duel is read in full")
		(ELCombatSearch as Script).set("smart_engine_info", "fair")
		duel.setup["puzzle_fixed_hands"] = true
		check(ELCombatSearch.info_policy(duel) == "full", "information: a duel of fixed hands (a puzzle) is read in full")
		duel.setup["puzzle_fixed_hands"] = false
		duel.setup["puzzle_goal"] = {"type": "win", "side": 0}
		check(ELCombatSearch.info_policy(duel) == "full", "information: a duel with a puzzle's objective is read in full")
	(ELCombatSearch as Script).set("smart_engine_info", info_default)
	# Packed puzzles proved from their start, without their solutions, each
	# for a choice a proof once left out: Gnaw on its own graveyard, a sting
	# on its own creature, the exact health to channel, a creature with no
	# power sent beside the guards, and objectives other than a kill.
	ELPuzzles.remember = false
	for wanted: Array in [["el1", "count_the_ashes"], ["el1", "room_for_two"], ["el1", "empty_handed_standard"], ["el1", "dangerous_promotion"],
			["el1", "wings_outlive_wizard"], ["el1", "borrowed_armour"], ["el2", "exact_price"], ["el2", "last_line_of_defence"],
			# A gain laid on a deluded creature and a beholder mother's ban on walls.
			["el1", "curiosity_inferno_geometry"], ["el2", "curiosity_needed_enemy"],
			# An enchantment's card that comes back to the hand and is cast
			# again, one a weaver copies, and a water link an older position
			# keeps on its creature.
			["el1", "paradox_riot_on_repeat"], ["el2", "curiosity_glass"], ["el1", "curiosity_two_mouths"]]:
		var profile := _profile(String(wanted[0]))
		if profile == null: continue
		var entries := ELPuzzles.list(profile.id)
		for i in entries.size():
			if not String(entries[i].id).ends_with(String(wanted[1])): continue
			var run := ELPuzzles.Run.new()
			if not run.begin(profile, i):
				check(false, "puzzle %s: begins" % wanted[1])
				continue
			var proof := _proof(profile, run.duel, ELPuzzles.Run.SIDE, int(entries[i].turns), 5000000)
			check(int(proof.get("turns", 0)) > 0, "puzzle %s (%s): proved from the start (%s)" % [wanted[1], String(entries[i].get("objective", {}).get("type", "win")), _proof_said(proof)])

func _proof_said(proof: Dictionary) -> String:
	if proof.is_empty(): return "no answer"
	return "turns=%d settled=%d positions=%d aborted=%s unknown=%s incomplete=%s" % [int(proof.get("turns", 0)), int(proof.get("settled", -1)),
		int(proof.get("positions", 0)), str(proof.get("aborted", false)), str(proof.get("unknown", "-")), str(proof.get("incomplete", "-"))]
