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
## Some scripts answer what happens in between as well - a card cast, a
## creature's arrival or death, its ability used. Those cannot be run ahead,
## since nobody acts on that copy; what each does is written down here
## (`_answers`), and the lookahead does it where the event comes about.
##
## Two scripts roll dice, Diamanda's and the White Lord's: what they roll for
## and at what odds is written down here (`_dice`), and a roll comes out as
## often over the turns ahead as its odds say, the likelier way first.
##
## A forecast is {events, draws, kept, answers, marks, later}. `events` lists, in order, {side, turn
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
##   raise   the first of the SPIRITS in the graveyard of `by` rises
##   draw    `by` draws `amount` cards
##   return  the creature `by` lost longest ago of those coming back does so
##   upkeep  `by` casts `card` while fewer than `amount` of it stand on it
##   floor   `by` has no fewer than `amount` ether channels
##   lower   the mark the event names is taken away
## An event with a `mark` is done only while that mark is set (but `lower`).
## The scripts all look at the position as the turn's own rules left it; what
## they cast, deal and give is done after that, in order.
## `draws` holds the cards a hero draws more than usual: {[side, turn]: n}.
## `kept` is each hero's hand as it was last counted.
## `answers` lists {on ("cast", "death", "summon" or "ability"), me (whose
## script it is), own (only what that hero does or has), cards (those that
## call for it: none for every one, "sorcery" for every sorcery), how (HOW_*),
## mark, casts (each [the card, who casts it (-1: whoever did), at what, and
## true where it is cast with its effects shown: such a cast is held to the
## same targets as a hero's, a plain one is not]),
## hurts, whom}, and it may hold `foe` (only what the other hero does or has) and
## `turns` (those of the hero whose script it is, by number, in which it is
## done: a roll that comes out so). `marks` are the marks set now, and `later` the creatures each
## hero has coming back to it.

## A turn on which a boss rolls dice is told in so many ways, all alike in
## their odds, of which the engine reads every one where it can; and in one
## that stands for them all. An event's `ways` are those it belongs to, a bit
## each (every one where it names none).
const WAYS := 4
const EXPECTED := 1 << WAYS
const EVERY := (1 << (WAYS + 1)) - 1

## How many turns of each hero are read ahead.
const AHEAD := 6
const OLDEST := 1000
## Nothing is aimed at.
const NOBODY := -99
const SPIRITS := ["WRSP", "SHSP", "CLSP", "WZSP"]
## Scripts that act by the position as it is when the turn begins: the calls
## of theirs a rule stands for, which are not written down as well.
const RULES := {"etherstir": ["ExCastSpell"], "insanity": ["ExAddPlayerDamage", "HUNG"], "sourceofoblivion": ["ExCastSpell"],
	"ancestraltomb": ["ExCastSpell"], "balancegrounds": ["ExSetManalinks"], "ratholes": ["ExCastSpell"], "monumentofpeace": ["ExCastSpell"],
	"volcaniceruption": ["SMOK"], "e2mission42vhero1.scp": ["ExSetManalinks"], DIAMANDA: DEALT, WHITE_LORD: DEALT}
const DIAMANDA := "e2mission44cdiamanda.scp"
const WHITE_LORD := "e2mission54cwhitelord.scp"
const DEALT := ["ExCastSpell", "ExCastSpellWithEffects", "ExAddSpellToHand"]
## What each of the two bosses enchants itself with as its turn begins: the
## card, the script's own count of those standing, how many may stand, and the
## odds at first and at the last turn they change on.
const WEARS := {DIAMANDA: [["SPTR", "active_sptr", "SPTR_MAX", 1.2, 0.3]],
	WHITE_LORD: [["LFGR", "active_lfgr", "LFGR_MAX", 0.5, 0.0], ["STSK", "active_stsk", "STSK_MAX", 0.5, 0.0], ["ENBR", "active_enbr", "STSK_MAX", 0.5, 0.0]]}
## And the card it is given then for what the other hero did since: the
## script's flag, what raises it, the odds as above, the card, another it may
## be instead, and the odds of its being the first.
const EARNS := {DIAMANDA: [["bEnchant", "cast", "enchantment", 0.8, 0.0, "GEWR", "LEWR", 0.5, 0.5], ["bSorcery", "cast", "sorcery", 0.8, 0.0, "GSWR", "LSWR", 0.5, 0.5],
		["bSummon", "cast", "creature", 0.8, 0.0, "GCWR", "LCWR", 0.5, 0.5]],
	WHITE_LORD: [["bPaleCaster", "summon", "pale_caster", 1.2, 0.0, "ORPL", "OBLS", 0.2, 0.8], ["bPaleFighter", "summon", "pale_fighter", 1.2, 0.0, "OCRP", "", 1.0, 1.0],
		["bEnchant", "cast", "enchantment", 1.2, 0.3, "CLNP", "", 1.0, 1.0]]}
const RATS := ["STRT", "DRAT", "PRAT", "DMRT"]
## How an answer goes. PLAYED: only to a card a hero played itself. ONCE: not
## while its mark is set, and it sets it. CLEARS: it only takes the mark away.
## TURNS: a mark that is set is taken away and nothing else done; else as ONCE.
## PALE: only for what is aimed at a pale creature. LATER: what died comes back
## on a turn of the hero that summoned it.
const PLAYED := 1
const ONCE := 2
const CLEARS := 4
const TURNS := 8
const PALE := 16
const LATER := 32
## At what an answer's card is cast: nothing, or what the event was about (the
## creature that arrived, what the card or the ability was aimed at). A hero
## is given by its number.
const IT := -2

var events: Array[Dictionary] = []
var draws := {}
## Health lent to both heroes while what comes is read.
const SPARE := 10000
## What each roll has built up towards its next success.
var _built := {}
## How many turns of bosses that roll dice were read.
var _diced := 0
## The turn now beginning, [side, number]; empty between turn starts.
var _turn: Array = []

static func of(duel: ELDuel) -> Dictionary:
	if duel.searching or duel.scripts == null or duel.scripts.search_only or duel.phase == ELDuel.Phase.FINISHED or not duel.scripts.acts_on_turns(): return {}
	var copy := duel.search_copy()
	copy.script_turns = {}
	if copy.scripts != null: copy.scripts.close()
	copy.scripts = null
	copy.rng_state = hash([int(duel.turn_serial), "script turns"]) & 0xffffffff
	# What comes is read past a blow that would fell a hero were nothing done.
	for hero: Dictionary in copy.heroes: hero.health = int(hero.health) + SPARE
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
	found.merge(_answers(duel.scripts))
	for event: Dictionary in found.events:
		if event.has("flag"): event.mark = int(found.flags[event.flag])
	found.erase("flags")
	return {} if found.events.is_empty() and found.answers.is_empty() else found

static func _answer(on: String, me: int, own: bool, cards: Array, how: int, casts: Array, more := {}) -> Dictionary:
	var answer := {"on": on, "me": me, "own": own, "cards": cards, "how": how, "mark": -1, "casts": casts, "hurts": 0, "whom": 0}
	answer.merge(more, true)
	return answer

## What the scripts in play answer, in the order they are told of things.
static func _answers(scripts: ELBattleScripts) -> Dictionary:
	var answers: Array[Dictionary] = []
	var marks := 0
	var next := 0
	var later: Array = [[], []]
	var rats := false
	var leading := 0
	var flags := {}
	for state: Dictionary in scripts.states:
		var me := int(state.side)
		var foe := 1 - me
		var globals: Dictionary = state.vm.globals
		match _name(state):
			"wormdecomposition":
				answers.append(_answer("death", me, false, ["MCWU"], 0, [["MCWO", me, NOBODY]]))
				answers.append(_answer("death", me, false, ["MCWY"], 0, [["MCWO", me, NOBODY], ["MCWO", me, NOBODY]]))
			"lifeprotector":
				answers.append(_answer("cast", me, true, ["GLDT"], CLEARS, [], {"mark": next}))
				answers.append(_answer("death", me, true, [], ONCE, [["GLDT", me, NOBODY]], {"mark": next}))
				if _raised(globals.get("ng")): marks |= 1 << next
				next += 1
			"crackofearth": answers.append(_answer("cast", me, true, ["sorcery"], PLAYED, [["NOIS", me, me], ["TREM", foe, NOBODY]]))
			"thundersky":
				answers.append(_answer("cast", me, false, ["ZAPP"], PLAYED, [["ZAPP", -1, IT]]))
				answers.append(_answer("cast", me, false, ["CLIG"], PLAYED, [["CLIG", -1, IT]]))
				answers.append(_answer("cast", me, false, ["LGST"], PLAYED, [["LGST", -1, NOBODY]]))
			"painlink": answers.append(_answer("summon", me, true, [], 0, [["PALN", me, IT]]))
			"fingusmalady": answers.append(_answer("ability", me, false, ["SPFG", "CAFG", "GIFG", "GRFG"], 0, [["ELKS", me, IT]]))
			"truepurify": answers.append(_answer("cast", me, true, ["PRFY"], PALE, [["EXIL", me, IT]], {"hurts": 3, "whom": foe}))
			"tickswarm":
				answers.append(_answer("summon", me, false, ["TIWK", "TIWR", "TIQN", "MOTI"], TURNS, [["TIWR", -1, NOBODY]], {"mark": next}))
				if _raised(globals.get("twr")): marks |= 1 << next
				next += 1
			"ratholes":
				# Each hero's script calls the same rat back: it is told of once.
				if rats: continue
				rats = true
				answers.append(_answer("death", me, false, RATS, LATER, []))
				var buried: Variant = globals.get("drat")
				for i in int(globals.get("drc", 0)):
					var rat: Variant = buried.values.get(float(i), buried.values.get(i)) if buried is ELLuaVM.Table else null
					if rat is ELLuaVM.Table and rat.values.get("owner") != null: later[int(rat.values.owner)].append(str(rat.values.type))
			"e2mission12cminihopper.scp": answers.append(_answer("summon", me, true, [], 0, [["DELS", me, IT, true], ["TWEN", me, IT, true]]))
			"e2mission13cdragonboss.scp":
				# It is told of an arrival before the others are.
				answers.insert(leading, _answer("summon", me, true, [], 0, [["ETAM", me, IT]]))
				leading += 1
			WHITE_LORD:
				# Its creatures arrive guarded by a chance that wanes with the turns.
				var guarded: Array[int] = []
				var built := {}
				var now := int(globals.get("gturn", 0))
				for turn in range(now, now + AHEAD + 1):
					if _come_out(built, "guard", _amount(globals, 1.0, 0.0, turn), globals) > 0: guarded.append(turn)
				answers.append(_answer("summon", me, true, [], 0, [["LFGR", me, IT, true]], {"turns": guarded}))
			DIAMANDA: answers.append(_answer("summon", me, true, [], 0, [["GIFT", me, IT, true]]))
		# What the other hero does raises a boss's flags, for its next turn.
		for earned: Array in EARNS.get(_name(state), []):
			answers.append(_answer(earned[1], me, false, [earned[2]], ONCE, [], {"mark": next, "foe": true}))
			flags["%d %s" % [me, earned[0]]] = next
			if _raised(globals.get(earned[0])): marks |= 1 << next
			next += 1
	return {"answers": answers, "marks": marks, "later": later, "flags": flags}

## A boss's odds: how many of something, whole and a part, on that turn of its.
static func _amount(globals: Dictionary, first: float, last: float, turn: int) -> float:
	var most := int(globals.get("MAX_TURN", 1))
	return last if turn > most else first + (last - first) * float(turn) / float(maxi(1, most))

## How many a roll at those odds comes to: the whole ones, and one more as
## often as the part says. `built` keeps what each roll has built up; one is
## due from a half on. An easy duel takes the worse of two throws for the boss
## and a hard one the better.
static func _come_out(built: Dictionary, what: String, amount: float, globals: Dictionary) -> int:
	var whole := floori(amount)
	var part := amount - whole
	part = _part(part, globals)
	built[what] = float(built.get(what, 0.5)) + part
	if built[what] < 1.0 - 1e-6: return whole
	built[what] -= 1.0
	return whole + 1

## The odds of one more, by how hard the duel is.
static func _part(part: float, globals: Dictionary) -> float:
	match int(globals.get("diflevel", 1)):
		0: return part * part
		1: return part
		2: return 1.0 - (1.0 - part) * (1.0 - part)
	return ceilf(part)

## Whether a script's own flag is up: it may hold nothing or a zero.
static func _raised(value: Variant) -> bool:
	return value != null and not (typeof(value) in [TYPE_INT, TYPE_FLOAT] and int(value) == 0)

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
	var globals: Dictionary = state.vm.globals
	var me := int(state.side)
	var mine: bool = int(_turn[0]) == me
	match _name(state):
		"etherstir": _note("cast", me, "UNSM", 0, OLDEST)
		"insanity":
			if mine: _note("cast", me, "HUNG", 0, OLDEST)
			else: _note("count", me)
		"sourceofoblivion": _note("forget", int(_turn[0]))
		"ancestraltomb": _note("raise", me, "GRPL")
		"balancegrounds": _note("even", me)
		"ratholes": _note("return", int(_turn[0]))
		"monumentofpeace":
			if mine and globals.get("weAreHero") != null: _note("upkeep", me, "SPTR" if int(_turn[1]) % 2 == 0 else "LSDS", int(globals.get("active_max", 4)))
		"volcaniceruption":
			if mine: _note("upkeep", me, "SMOK", 1)
		"e2mission42vhero1.scp":
			if mine: _note("floor", me, "", mini(2 * int(_turn[1]), 9))
		DIAMANDA, WHITE_LORD:
			if mine: _dice(_name(state), globals, me, int(_turn[1]))
	super(state, function, arguments)
	if _name(state) == "insanity" and mine and int(_turn[1]) > 2: _note("holding", me)

## What a boss that rolls dice does as its turn begins.
func _dice(boss: String, globals: Dictionary, me: int, turn: int) -> void:
	_diced += 1
	if boss == WHITE_LORD:
		var each := int(ELCatalog.rule(duel().profile, "DRCD").get("amount", 1))
		var falls := _falls("cards", _amount(globals, 2.0, 0.0, turn), globals)
		if falls[WAYS] > 0: draws[[me, turn]] = int(draws.get([me, turn], 0)) + falls[WAYS] * each
		for count: int in range(1, falls.max() + 1): _note_ways(_where(falls, func(fell: int) -> bool: return fell == count), "draw", me, "", count * each)
	for worn: Array in WEARS[boss]:
		var falls := _falls(worn[0], _amount(globals, worn[3], worn[4], turn), globals)
		# The script counts only those it laid itself.
		var others: int = duel()._enchantment_count(me, worn[0]) - int(globals.get(worn[1], 0))
		if _note_ways(_where(falls, func(fell: int) -> bool: return fell > 0), "upkeep", me, worn[0], int(globals.get(worn[2], 2)) + others, me if duel().target_kind(worn[0]) != "none" else NOBODY):
			events.back().shown = true
	for earned: Array in EARNS[boss]:
		var flag := "%d %s" % [me, earned[0]]
		var given := _where(_falls(earned[0], _amount(globals, earned[3], earned[4], turn), globals), func(fell: int) -> bool: return fell > 0)
		var first := EVERY
		if given and not String(earned[6]).is_empty():
			# Which of a ward's two is an even throw whatever the level.
			var even: bool = earned[7] == earned[8]
			var odds := 0.5 if even else _amount(globals, earned[7], earned[8], turn)
			first = _where(_falls(earned[0] + "?", odds, {"diflevel": 1} if even else globals, bool(given & EXPECTED)), func(fell: int) -> bool: return fell > 0)
		if _note_ways(given & first, "give", me, earned[5]): events.back().flag = flag
		if _note_ways(given & ~first, "give", me, earned[6]): events.back().flag = flag
		_note("lower", me)
		events.back().flag = flag

## How often a roll comes out in each of the WAYS a turn is told in, and last
## in the one that stands for them all (`_come_out`; not `counted`: that one is
## not asked). The ways share out the odds among them: a roll of one in four
## comes out in one of the four. Only the next two turns are told in ways.
func _falls(what: String, amount: float, globals: Dictionary, counted := true) -> Array[int]:
	var usual := _come_out(_built, what, amount, globals) if counted else 0
	var out: Array[int] = []
	var whole := floori(amount)
	var part := _part(amount - whole, globals)
	var from := float(hash([int(duel().turn_serial), int(_turn[0]), _diced, what]) & 0xffff) / 65536.0
	for way in WAYS: out.append(usual if _diced > 2 else whole + floori(from + (way + 1) * part + 1e-6) - floori(from + way * part + 1e-6))
	out.append(usual)
	return out

static func _where(falls: Array[int], wanted: Callable) -> int:
	var ways := 0
	for way in falls.size(): if wanted.call(falls[way]): ways |= 1 << way
	return ways

## Notes an event of some of the ways a turn may go; whether there are any.
func _note_ways(ways: int, what: String, by: int, card := "", amount := 0, target := NOBODY) -> bool:
	if ways == 0: return false
	_note(what, by, card, amount, target)
	if ways != EVERY: events.back().ways = ways
	return true

func _note(what: String, by: int, card := "", amount := 0, target := NOBODY) -> void:
	events.append({"side": int(_turn[0]), "turn": int(_turn[1]), "do": what, "by": by, "card": card, "amount": amount, "target": target})

func _native(args: Array, name: String) -> Array:
	if not _turn.is_empty():
		# The duel's own dice are not asked: what the two scripts that roll do
		# is told by their odds (`_dice`).
		if name == "ExGetSyncRandom": return [float((_integer(args[0] if not args.is_empty() else 0) + _integer(args[1] if args.size() > 1 else 0)) / 2)]
		_hear(args, name)
		if name == "ExGetPlayerHealth": return super(args, name).map(func(told: Variant) -> Variant: return told - SPARE if told is float else told)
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
				_note("draw", by, "", int(rule.get("amount", 1)))
			else:
				_note("cast", by, card, amount, target)
				if name == "ExCastSpellWithEffects": events.back().shown = true
