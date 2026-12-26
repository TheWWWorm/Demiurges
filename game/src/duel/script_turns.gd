extends ELBattleScripts
## What the second game's battle scripts will do as each coming turn begins,
## for the smarter player's lookahead (ELDuel.script_turns): Volcanic
## Eruption's earthquakes, the storms of the Temple of Frost Wind, the wolves
## of the Wolves Dens and the like. The scripts themselves are run ahead on a
## copy of the duel in which nobody acts, and what they call for is written
## down with the turn it comes on. A few of them go by what the board or a
## hand then holds; of those the rule is written down in place of what it
## made of the copy (`RULES`).
##
## A forecast is {events, draws, kept}. `events` lists, in order, {side, turn
## (the number of that hero's turn), do, by (the caster), card, amount,
## target}; `do` is one of
##   cast    `by` casts `card` for nothing, at `target` (OLDEST: the creature
##           `by` summoned longest ago), with `amount` poured into it
##   give    `card` comes into the hand of `by`
##   ether   `by` gains `amount` ether
##   links   `by` gains `amount` ether channels
##   even    both heroes have as many channels as the one with more
##   hurt    `by` loses `amount` health (`target`: the kind of damage)
##   holding `by` loses as much health as it held cards when last counted
##   count   the cards `by` holds are counted
##   forget  `by`, holding more than one card, gives them all up for a new one
##   raise   the first creature of `cards` in the graveyard of `by` rises
## `draws` holds the cards a hero draws more than usual: {[side, turn]: n}.
## `kept` is each hero's hand as it was last counted.

## How many turns of each hero are read ahead.
const AHEAD := 6
const OLDEST := 1000
## Nothing is aimed at.
const NOBODY := -99
const SPIRITS := ["WRSP", "SHSP", "CLSP", "WZSP"]
## Scripts that act by the position as it is when the turn begins: the calls
## of theirs a rule stands for, which are not written down as well.
const RULES := {"etherstir": ["ExCastSpell"], "insanity": ["ExAddPlayerDamage", "HUNG"], "sourceofoblivion": ["ExCastSpell"],
	"ancestraltomb": ["ExCastSpell"], "balancegrounds": ["ExSetManalinks"]}

var events: Array[Dictionary] = []
var draws := {}
## The turn now beginning, [side, number]; empty between turn starts.
var _turn: Array = []
## Whether the hook now running asked for a random number: nobody can know
## what it will do then.
var _rolled := false

static func of(duel: ELDuel) -> Dictionary:
	if duel.searching or duel.scripts == null or duel.scripts.search_only or duel.phase == ELDuel.Phase.FINISHED or not duel.scripts.acts_on_turns(): return {}
	var copy := duel.search_copy()
	copy.script_turns = {}
	if copy.scripts != null: copy.scripts.close()
	copy.scripts = null
	copy.rng_state = hash([int(duel.turn_serial), "script turns"]) & 0xffffffff
	var reader: ELBattleScripts = load("res://src/duel/script_turns.gd").new(copy)
	if not reader.restore(duel.scripts.snapshot()).is_empty(): return {}
	copy.scripts = reader
	var kept := [0, 0]
	for state: Dictionary in reader.states:
		if _name(state) == "insanity": kept[int(state.side)] = int(state.vm.globals.get("handSize", 0))
	for turn in 2 * AHEAD:
		var mover := copy.attacker
		for step in 3:
			if copy.phase == ELDuel.Phase.FINISHED or copy.attacker != mover: break
			copy.end_phase()
		if copy.phase == ELDuel.Phase.FINISHED or copy.attacker == mover: break
	var found := {"events": reader.events, "draws": reader.draws, "kept": kept}
	reader.close()
	copy.scripts = null
	return {} if found.events.is_empty() and found.draws.is_empty() else found

static func _name(state: Dictionary) -> String:
	return str(state.name).strip_edges().replace("\\", "/").get_file().to_lower()

func turn_start(side: int, turn: int) -> void:
	_turn = [side, turn]
	super(side, turn)
	_turn = []

func _call(state: Dictionary, function: Variant, arguments: Array) -> void:
	if _turn.is_empty():
		super(state, function, arguments)
		return
	var before := events.size()
	var drawn := draws.duplicate()
	_rolled = false
	var me := int(state.side)
	var mine: bool = int(_turn[0]) == me
	match _name(state):
		"etherstir": _note("cast", me, "UNSM", 0, OLDEST)
		"insanity":
			if mine: _note("cast", me, "HUNG", 0, OLDEST)
			else:
				# Counted at once, before what the turn's other hooks cast lands.
				_note("count", me)
				var place := events.size() - 1
				while place > 0 and int(events[place - 1].side) == int(_turn[0]) and int(events[place - 1].turn) == int(_turn[1]) and events[place - 1].do != "count": place -= 1
				events.insert(place, events.pop_back())
		"sourceofoblivion": _note("forget", int(_turn[0]))
		"ancestraltomb": _note("raise", me, "GRPL")
		"balancegrounds": _note("even", me)
	super(state, function, arguments)
	if _name(state) == "insanity" and mine and int(_turn[1]) > 2: _note("holding", me)
	if _rolled:
		events.resize(before)
		draws = drawn

func _note(what: String, by: int, card := "", amount := 0, target := NOBODY) -> void:
	events.append({"side": int(_turn[0]), "turn": int(_turn[1]), "do": what, "by": by, "card": card, "amount": amount, "target": target})

func _native(args: Array, name: String) -> Array:
	if not _turn.is_empty():
		if name == "ExGetSyncRandom": _rolled = true
		else: _hear(args, name)
	return super(args, name)

func _hear(args: Array, name: String) -> void:
	if args.is_empty() or typeof(args[0]) not in [TYPE_INT, TYPE_FLOAT] or int(args[0]) not in [0, 1]: return
	var ruled: Array = RULES.get(_name(_running), [])
	if name in ruled or (args.size() > 1 and str(args[1]) in ruled): return
	var by := int(args[0])
	match name:
		"ExAddSpellToHand": _note("give", by, str(args[1]) if args.size() > 1 else "")
		"ExAddMana": _note("ether", by, "", _integer(args[1] if args.size() > 1 else 0))
		"ExSetManalinks":
			var gain := maxi(0, _integer(args[1] if args.size() > 1 else 0)) - int(duel().heroes[by].channels)
			if gain != 0: _note("links", by, "", gain)
		"ExAddPlayerDamage":
			var amount := _integer(args[1] if args.size() > 1 else 0)
			if amount > 0: _note("hurt", by, "", amount, clampi(_integer(args[2] if args.size() > 2 else 0), 0, 2))
		"ExCastSpell", "ExCastSpellWithEffects":
			if args.size() < 2: return
			var d := duel()
			var card := str(args[1])
			var rule := ELCatalog.rule(d.profile, card)
			if rule.is_empty(): return
			var values: Array = args.slice(2)
			var target := NOBODY
			if d.target_kind(card) != "none" and not values.is_empty(): target = _integer(values.pop_front())
			var amount := _integer(values.pop_front()) if d.variable_power(card) and not values.is_empty() else 0
			if String(rule.effect) == "draw" and target == int(_turn[0]):
				var key := [target, int(_turn[1])]
				draws[key] = int(draws.get(key, 0)) + int(rule.get("amount", 1))
			else: _note("cast", by, card, amount, target)
