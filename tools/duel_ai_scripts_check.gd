extends SceneTree
## Headless check of what the smarter computer opponent makes of the second
## game's battleground buildings and of two spells it used to waste
## (reported by players):
## - for every battleground script, a creature summoned in its lookahead is
##   the creature the duel itself makes of the card (Rat Holes makes its rats
##   ready, first to strike and robbers; the lookahead took them for plain
##   ones), and the compiled engine is told the same;
## - what every battleground does as the coming turns begin (earthquakes and
##   storms, toxins, wolves, cards drawn or lost, channels, risen spirits,
##   returned rats...) leaves the lookahead's copies and the compiled engine
##   where it leaves the duel itself, turn after turn; and the original
##   computer opponent is told nothing of it; so do several of them at once,
##   and the bosses that act in a fixed way;
## - what the two bosses that roll dice may do, at the odds they do it;
## - what a battleground or a boss does as something happens during a turn (a
##   card cast, a creature's arrival, death or ability) is foreseen the same
##   way;
## - Ether Might is not laid on the other hero's creature;
## - Transformation is not cast at full health for a creature that leaves the
##   hero all but dead, and is still cast where it is worth it.
##
##   godot --headless --path game --script ../tools/duel_ai_scripts_check.gd [-- --engine=false]
##
## --engine=false asks the search of the browser version, which has no
## compiled engine.
##
## Needs the second game's files (user://profiles.json); without them it is
## skipped.

const Fixtures := preload("res://../tools/duel_fixtures.gd")
var failures := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + what)

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	ELCombatSearch.smart_engine = "--engine=false" not in OS.get_cmdline_user_args()
	_shapes(profile)
	_turns(profile)
	_events(profile)
	_dice(profile)
	_rats(profile)
	_spells(profile)
	print("DUEL AI SCRIPTS: %d checks, %d failure(s)" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _duel(profile: ELProfile, heroes: Array, creatures: Array, script := "") -> ELDuel:
	var d := Fixtures.build(profile, {"fixed": false, "attacker": 0, "heroes": heroes, "creatures": creatures})
	for side in 2:
		d.heroes[side].deck = ["STRT", "KBWR", "GROG", "MGHT", "DRAT", "STRT"]
		d.heroes[side].spell_uses = [-1, -1, -1, -1, -1, -1]
	d.smart_sides.assign([0, 1])
	if not script.is_empty():
		d.scripts = ELBattleScripts.new(d)
		d.scripts.load_all([{"name": script, "side": 1}])
		d.scripts.in_combat = true
	return d

func _think(d: ELDuel) -> Dictionary:
	var asked := ELCombatSearch.request(d)
	asked.budget = 150000
	return ELCombatSearch.think(d, {}, false, asked)

func _made(c: Dictionary) -> Array:
	return [c.flags, bool(c.sick), str(c.get("base", ""))]

func _shapes(profile: ELProfile) -> void:
	var names := {}
	var table: Dictionary = profile.table("AdditionalBuildings")
	for key: String in table:
		if str(table[key].get("Class", "")).begins_with("Combat"): names[str(table[key].get("Script", ""))] = true
	var hero := {"health": 20, "mana": 5}
	for script: String in names:
		if script.is_empty(): continue
		var d := _duel(profile, [hero, hero], [], script)
		if d.scripts.states.is_empty(): continue
		var wrong: Array[String] = []
		for card: String in profile.table("CombatCreatures"):
			var copy := d.search_copy()
			var read := copy.next_id
			copy._summon(0, card)
			var made := d.next_id
			d._summon(0, card)
			d.scripts.queue.clear()
			if copy.creatures.has(read) and d.creatures.has(made) and _made(copy.creatures[read]) != _made(d.creatures[made]): wrong.append(card)
			d.creatures.erase(made)
			if copy.scripts != null: copy.scripts.close()
		check(wrong.is_empty(), "%s: the lookahead summons what the duel does (not %s)" % [script, wrong])
		d.scripts.close()

## The board and heroes of a duel, for comparing it with a copy of it.
func _state(d: ELDuel) -> Dictionary:
	var seen := {"attacker": d.attacker}
	for side in 2:
		var h: Dictionary = d.heroes[side]
		seen[side] = [int(h.health), int(h.mana), int(h.channels), h.hand.size(), h.grave.size()]
	for c: Dictionary in d.creatures.values(): seen["#%d" % c.id] = [c.card, c.owner, int(c.damage), bool(c.resting), int(c.power), int(c.toughness)]
	return seen

## Where the engine's own replay of the commands differs from `d`.
func _engine_state(ctx: ELCombatSearch.Context, start: ELDuel, commands: Array, d: ELDuel) -> Array:
	var told := ELCombatBrain.fight(ctx, start, 4, commands, 200000)
	if told.is_empty(): return ["no answer"]
	var off := []
	if told.attacker != d.attacker: off.append(["attacker", d.attacker, told.attacker])
	for side in 2:
		var h: Dictionary = d.heroes[side]
		var real := [int(h.health), int(h.mana), int(h.channels), h.hand.size(), h.grave.size(), d.army(side).size()]
		var read := [told.health[side], told.ether[side], told.channels[side], told.counts.hands[side], told.counts.graves[side], told.counts.armies[side]]
		if real != read: off.append([side, real, read])
	for id: int in d.creatures:
		if not told.units.has(id): continue
		var c: Dictionary = d.creatures[id]
		var real := [int(c.damage), bool(c.resting), int(c.power), int(c.toughness)]
		var read := [told.units[id], told.resting[id], told.stats[id].power, told.stats[id].toughness]
		if real != read: off.append([c.card, real, read])
	return off

const POOL := ["KBWR", "GROG", "BATT", "STRT", "DRAT", "WRSP", "SHSP", "ORSH"]

func _turns(profile: ELProfile) -> void:
	var names := {}
	var table: Dictionary = profile.table("AdditionalBuildings")
	for key: String in table:
		if str(table[key].get("Class", "")).begins_with("Combat"): names[str(table[key].get("Script", ""))] = true
	var rng := RandomNumberGenerator.new()
	# One at a time, and then the mixes in which the order they act in tells.
	var sets: Array = names.keys().filter(func(n: String) -> bool: return not n.is_empty()).map(func(n: String) -> Array: return [n])
	sets.append_array([["Insanity", "AncestralTomb"], ["Wolves", "Insanity", "MonumentOfPeace"], ["SourceOfOblivion", "DataFlow"], ["SourceOfOblivion", "LightningGen"],
		["SourceOfOblivion", "SourceOfOblivion"], ["WormDecomposition", "NatureRevolt", "RatHoles"], ["PainLink", "RatHoles"], ["LifeProtector", "LightningGen"], ["EtherStir", "Insanity", "DataFlow"]])
	for boss: String in ["12cMiniHopper", "13cBlueBoss", "13cDragonBoss", "42VHero1", "43cPteros", "44cWall", "41cWormQueen"]: sets.append(["maps\\e2mission%s.scp" % boss])
	for scripts: Array in sets:
		var script := " + ".join(scripts.map(func(n: String) -> String: return n.get_file()))
		rng.seed = hash(script)
		var copies: Array[String] = []
		var engine: Array[String] = []
		var foreseen := false
		for case in 8:
			var heroes := []
			for side in 2:
				heroes.append({"health": rng.randi_range(25, 60), "mana": 3, "channels": rng.randi_range(2, 6), "turns": 3 + case % 6,
					"hand": [POOL[rng.randi() % POOL.size()], "ZAPP"].slice(0, rng.randi_range(0, 2))})
			var d := Fixtures.build(profile, {"fixed": false, "attacker": case % 2, "rng": 77 + case, "heroes": heroes, "creatures": []})
			for side in 2:
				# No creatures in the books: the engine would suppose some summoned.
				d.heroes[side].deck = ["ZAPP", "MGHT", "LASN", "ZAPP", "MGHT", "LASN", "ZAPP", "MGHT"]
				d.heroes[side].spell_uses = [9, 9, 9, 9, 9, 9, 9, 9]
				d.heroes[side].grave = ["GROG", "WRSP", "KBWR", "SHSP"].slice(0, rng.randi_range(0, 4))
			d.smart_sides.assign([0, 1])
			d.scripts = ELBattleScripts.new(d)
			var entries: Array = []
			for name: String in scripts:
				for side in ([case / 2 % 2] if name.contains(".scp") else [0, 1]): entries.append({"name": name, "side": side})
			d.scripts.load_all(entries)
			if d.scripts.states.is_empty(): break
			d.scripts.in_combat = true
			for i in rng.randi_range(0, 4): d._summon(i % 2, POOL[rng.randi() % POOL.size()])
			d.scripts.drain()
			var asked := ELCombatSearch.request(d)
			foreseen = foreseen or not asked.turns.is_empty()
			d.smart_sides.clear()
			check(ELCombatSearch.request(d).turns.is_empty(), "%s: the original opponent is not told what comes" % script)
			d.smart_sides.assign([0, 1])
			d.expect_scripts(asked.turns)
			var copy := d.search_copy()
			var start := d.search_copy()
			var ctx := ELCombatSearch.Context.new()
			ctx.ai = d.attacker
			ctx.edition = "el2"
			ctx.second = true
			ctx.w = ELCombatSearch.steady_weights(true)
			ctx.remember = true
			var ends := 0
			for turn in 5:
				var mover := d.attacker
				for step in 3:
					if d.phase == ELDuel.Phase.FINISHED or d.attacker != mover: break
					if d.end_phase(): ends += 1
				for step in 3:
					if copy.phase == ELDuel.Phase.FINISHED or copy.attacker != mover: break
					copy.end_phase()
				d.scripts.drain()
				if d.phase == ELDuel.Phase.FINISHED: break
				# A card robbed by chance may answer, which nobody can foresee.
				if d.history.any(func(e: Dictionary) -> bool: return e.kind == "discard_answer"): break
				if _state(d) != _state(copy): copies.append("case %d turn %d: %s not %s" % [case, turn, _state(copy), _state(d)])
				if ELCombatSearch.smart_engine:
					var off := _engine_state(ctx, start, range(ends).map(func(_i: int) -> Array: return [0, 0, 0, 0]), d)
					if not off.is_empty(): engine.append("case %d turn %d: %s" % [case, turn, off])
			for x: ELDuel in [copy, start]:
				if x.scripts != null: x.scripts.close()
			d.scripts.close()
		check(copies.is_empty(), "%s: the lookahead's copies end up where the duel does (%d times not; %s)" % [script, copies.size(), copies.slice(0, 1)])
		check(engine.is_empty(), "%s: the engine ends up where the duel does (%d times not; %s)" % [script, engine.size(), engine.slice(0, 1)])
		if script in ["DataFlow", "VolcanicEruption", "LightningGen", "ToxinDump", "Wolves", "Insanity"]: check(foreseen, "%s: something is foreseen" % script)

## Moments in a turn that a script answers: the script and whose it is (-1 for
## both heroes), hero 0's hand, the creatures in play (numbered from 2), what
## hero 0 does, and the cards the script is then to have cast, as the duel tells.
const EVENTS := [
	["WormDecomposition", 1, ["ZAPP"], [["MCWU", 1]], [["cast", 0, 2]], ["MCWO"]],
	["WormDecomposition", 0, ["ZAPP"], [["MCWY", 1]], [["cast", 0, 2]], ["MCWO", "MCWO"]],
	["LifeProtector", 1, ["ZAPP"], [["STRT", 1], ["GROG", 0], ["BATT", 0]], [["cast", 0, 2]], ["GLDT"]],
	["LifeProtector", 1, ["ZAPP", "ZAPP"], [["STRT", 1], ["STRT", 1], ["GROG", 0]], [["cast", 0, 2], ["cast", 0, 3]], ["GLDT", "GLDT"]],
	["CrackOfEarth", 0, ["ZAPP"], [["STRT", 1], ["GROG", 0]], [["cast", 0, 1]], ["NOIS", "TREM"]],
	["ThunderSky", 1, ["ZAPP"], [["GROG", 1]], [["cast", 0, 1]], ["ZAPP"]],
	["ThunderSky", -1, ["LGST"], [["ORSH", 1], ["GROG", 0]], [["cast", 0, -1]], ["LGST", "LGST"]],
	["PainLink", 0, ["GROG"], [], [["cast", 0, -1], ["end"]], ["PALN"]],
	["FingusMalady", 1, [], [["SPFG", 0], ["GROG", 1]], [["use", 2, 3]], ["ELKS"]],
	["TickSwarm", 1, ["TIWR"], [], [["cast", 0, -1]], ["TIWR"]],
	["RatHoles", -1, ["ZAPP"], [["DRAT", 1]], [["cast", 0, 2], ["end"]], ["DRAT"]],
	["maps\\e2mission12cMiniHopper.scp", 0, ["GROG"], [], [["cast", 0, -1]], ["DELS", "TWEN"]],
	["maps\\e2mission13cDragonBoss.scp", 0, ["GROG"], [], [["cast", 0, -1]], ["ETAM"]],
]

func _events(profile: ELProfile) -> void:
	for told: Array in EVENTS:
		var name := "%s, %s" % [String(told[0]).get_file(), told[4]]
		var hero := {"health": 30, "mana": 15, "channels": 6, "turns": 4}
		# The other hero has no ether to save a creature with.
		var d := Fixtures.build(profile, {"fixed": false, "attacker": 0, "rng": 5, "heroes": [hero.merged({"hand": told[2]}), hero.merged({"hand": [], "mana": 0}, true)], "creatures": []})
		for side in 2:
			d.heroes[side].deck = ["ZAPP", "MGHT", "LASN", "ZAPP", "MGHT", "LASN", "ZAPP", "MGHT"]
			d.heroes[side].spell_uses = [9, 9, 9, 9, 9, 9, 9, 9]
		d.scripts = ELBattleScripts.new(d)
		d.scripts.load_all(([0, 1] if int(told[1]) < 0 else [told[1]]).map(func(side: int) -> Dictionary: return {"name": told[0], "side": side}))
		# What a boss brings along as the battle begins has come.
		if String(told[0]).contains("Dragon"): d.scripts.states[0].vm.globals["drturn"] = 1.0
		d.scripts.in_combat = true
		d.smart_sides.assign([0, 1])
		# Summoned under the script's eyes, and one blow from death where a
		# lightning is to strike it.
		for c: Array in told[3]: d._summon(c[1], c[0])
		d.scripts.drain()
		for c: Dictionary in d.creatures.values():
			c.sick = false
			c.resting = false
			if c.owner == 1 and "ZAPP" in told[2]: c.damage = int(c.toughness) - 1
		var first: int = d.creatures.keys().min() if not d.creatures.is_empty() else 2
		d.expect_scripts(ELCombatSearch.request(d).turns)
		var start := d.search_copy()
		var copy := d.search_copy()
		var ids: Array = d.creatures.keys()
		var before := d.history.size()
		var commands: Array = []
		var held: Array = range(told[2].size())
		var played := true
		for told_act: Array in told[4]:
			var act := told_act.duplicate()
			# The creatures are numbered from 2 in the list, whatever they are here.
			if act.size() > 2 and int(act[2]) >= 2: act[2] = int(act[2]) - 2 + first
			if act[0] == "use": act[1] = int(act[1]) - 2 + first
			for x: ELDuel in [d, copy]:
				match String(act[0]):
					"cast": played = x.cast(act[1], act[2]) and played
					"use": played = x.use_ability(act[1], String(x.abilities(act[1])[0].key), act[2]) and played
					"end":
						var mover := x.attacker
						for step in 3:
							if x.attacker != mover: break
							if x.end_phase() and x == d: commands.append([0, 0, 0, 0])
			if act[0] == "end": continue
			var aim := int(act[2])
			commands.append([3 if act[0] == "cast" else 7, held.pop_at(act[1]) if act[0] == "cast" else ids.find(act[1]), -99 if aim < 0 else (-1 - aim if aim < 2 else ids.find(aim)), 0])
		check(played, "%s: the duel takes the commands (%s)" % [name, d.error])
		var called: Array = d.history.slice(before).filter(func(e: Dictionary) -> bool: return e.kind == "script_cast" or (e.kind == "cast" and e.get("script", false))).map(func(e: Dictionary) -> String: return e.card)
		for card: String in told[5]:
			check(called.has(card), "%s: the script casts %s (it cast %s)" % [name, told[5], called])
			called.erase(card)
		check(_state(d) == _state(copy), "%s: the lookahead's copy ends up where the duel does (%s, not %s)" % [name, _state(copy), _state(d)])
		if ELCombatSearch.smart_engine:
			var ctx := ELCombatSearch.Context.new()
			ctx.ai = 0
			ctx.edition = "el2"
			ctx.second = true
			ctx.w = ELCombatSearch.steady_weights(true)
			ctx.remember = true
			var off := _engine_state(ctx, start, commands, d)
			check(off.is_empty(), "%s: the engine ends up where the duel does (%s)" % [name, off])
		for x: ELDuel in [copy, start]:
			if x.scripts != null: x.scripts.close()
		d.scripts.close()

## Two bosses roll dice as their turn begins. What is expected of them has to
## come at the rate their scripts really do it, and the engine and the copies
## have to agree on what that comes to. The ways the engine reads the next two
## of those turns in have to come to the same rate together.
func _dice(profile: ELProfile) -> void:
	for boss: String in ["44cDiamanda", "54cWhiteLord"]:
		var script := "maps\\e2mission%s.scp" % boss
		for level in 3:
			var real := {}
			var told := {}
			var near := {}
			var ways := {}
			const DUELS := 120
			# How the ways share the odds among them differs from turn to turn.
			const ASKED := 24
			const FROM := 2
			const TURNS := 4
			for seed in DUELS:
				var d := _boss(profile, script, level, FROM, seed)
				var globals: Dictionary = d.scripts.states[0].vm.globals
				if seed < ASKED:
					var serial := d.turn_serial
					d.turn_serial += seed * 7
					var found := ELCombatSearch.ScriptTurns.of(d)
					d.turn_serial = serial
					for event: Dictionary in found.get("events", []):
						if int(event.turn) >= FROM + TURNS or event.do == "lower": continue
						var card := "DRCD" if event.do == "draw" else String(event.card)
						var falls := int(event.get("ways", ELCombatSearch.ScriptTurns.EVERY))
						if int(event.turn) < FROM + 2:
							for way in ELCombatSearch.ScriptTurns.WAYS:
								if falls >> way & 1: ways[card] = float(ways.get(card, 0.0)) + (float(event.amount) if event.do == "draw" else 1.0) / (ELCombatSearch.ScriptTurns.WAYS * ASKED)
						if seed > 0 or not falls & ELCombatSearch.ScriptTurns.EXPECTED: continue
						told[card] = int(told.get(card, 0)) + (int(event.amount) if event.do == "draw" else 1)
				for turn in range(FROM, FROM + TURNS):
					# What it answers has been done, and nothing it wore still stands.
					for flag: String in ["bEnchant", "bSorcery", "bSummon", "bPaleCaster", "bPaleFighter"]: globals[flag] = 1.0
					for worn: String in ["active_sptr", "active_lfgr", "active_stsk", "active_enbr"]: globals[worn] = 0.0
					d.heroes[0].enchantments.clear()
					var before := d.history.size()
					d.scripts.turn_start(0, turn)
					d.scripts.drain()
					for e: Dictionary in d.history.slice(before):
						if e.kind == "script_cast" or e.kind == "script_card" or (e.kind == "cast" and e.get("script", false)):
							real[e.card] = float(real.get(e.card, 0.0)) + 1.0 / DUELS
							if turn < FROM + 2: near[e.card] = float(near.get(e.card, 0.0)) + 1.0 / DUELS
					d.heroes[0].hand = d.heroes[0].hand.slice(0, 2)
				d.scripts.close()
			var off := []
			for card: String in real.keys() + told.keys():
				if absf(float(real.get(card, 0.0)) - float(told.get(card, 0))) > 0.95: off.append("%s %.2f, told %d" % [card, real.get(card, 0.0), told.get(card, 0)])
			check(off.is_empty() and not told.is_empty(), "%s, level %d: what is expected comes as often as it does (%s)" % [boss, level, off])
			off = []
			for card: String in near.keys() + ways.keys():
				if absf(float(near.get(card, 0.0)) - float(ways.get(card, 0.0))) > 0.25: off.append("%s %.2f, told %.2f" % [card, near.get(card, 0.0), ways.get(card, 0.0)])
			check(off.is_empty() and not ways.is_empty(), "%s, level %d: the ways it is told in come as often together (%s)" % [boss, level, off])
			var parted := []
			for case in 12:
				var d := _boss(profile, script, level, 1 + case, 500 + case)
				for flag: String in ["bEnchant", "bSorcery", "bSummon", "bPaleCaster", "bPaleFighter"]: d.scripts.states[0].vm.globals[flag] = 1.0
				d.expect_scripts(ELCombatSearch.request(d).turns)
				var start := d.search_copy()
				var copy := d.search_copy()
				var ctx := ELCombatSearch.Context.new()
				ctx.ai = 0
				ctx.edition = "el2"
				ctx.second = true
				ctx.w = ELCombatSearch.steady_weights(true)
				ctx.remember = true
				var ends := 0
				for step in 12:
					if copy.phase == ELDuel.Phase.FINISHED: break
					if copy.end_phase(): ends += 1
				if ELCombatSearch.smart_engine: parted.append_array(_engine_state(ctx, start, range(ends).map(func(_i: int) -> Array: return [0, 0, 0, 0]), copy))
				for x: ELDuel in [copy, start]:
					if x.scripts != null: x.scripts.close()
				d.scripts.close()
			check(parted.is_empty(), "%s, level %d: the engine and the copies agree (%s)" % [boss, level, parted.slice(0, 2)])

func _boss(profile: ELProfile, script: String, level: int, turn: int, seed: int) -> ELDuel:
	var d := Fixtures.build(profile, {"fixed": false, "attacker": 1, "rng": 31 + seed * 977, "heroes": [{"health": 60, "mana": 9, "channels": 5, "turns": turn - 1, "hand": []}, {"health": 60, "mana": 9, "channels": 5, "turns": turn, "hand": []}], "creatures": []})
	for side in 2:
		d.heroes[side].deck = ["ZAPP", "MGHT", "LASN", "ZAPP", "MGHT", "LASN", "ZAPP", "MGHT"]
		d.heroes[side].spell_uses = [99, 99, 99, 99, 99, 99, 99, 99]
	d.smart_sides.assign([0, 1])
	d.scripts = ELBattleScripts.new(d)
	d.scripts.load_all([{"name": script, "side": 0}])
	d.scripts.in_combat = true
	d.scripts.states[0].vm.globals["diflevel"] = float(level)
	d.scripts.states[0].vm.globals["gturn"] = float(turn - 1)
	return d

## The heroes to whom a rat is expected back, in the order they come.
func _arrivals(d: ELDuel) -> Array:
	return ELCombatSearch.ScriptTurns.of(d).get("events", []).filter(func(e: Dictionary) -> bool: return e.do == "return" and not _waiting(d)[e.by].is_empty()).map(func(e: Dictionary) -> int: return e.by).slice(0, 2)

func _waiting(d: ELDuel) -> Array: return ELCombatSearch.ScriptTurns.of(d).later

func _rats(profile: ELProfile) -> void:
	var d := _duel(profile, [{"health": 20, "mana": 1, "hand": ["STRT"]}, {"health": 20, "mana": 1, "hand": ["STRT"]}], [], "RatHoles")
	var shapes := ELCombatBrain._shapes(d, ["STRT", "KBWR"])
	check(not shapes.has("") and shapes.has("STRT") and shapes.STRT[1] == [0, 0, ELCombatBrain.FLAGS.FS, 0, 1, 1] and not shapes.has("KBWR"), "the engine is told what Rat Holes makes of a rat: %s" % shapes)
	check(_arrivals(d).is_empty(), "with no rat dead none is expected")
	for side in 2: d._summon(side, "DRAT")
	d.scripts.drain()
	for id: int in d.creatures.keys(): d._kill(id)
	d.scripts.drain()
	var came := _arrivals(d)
	check(came == [1, 0] or came == [0, 1], "each hero's dead rat is expected back: %s" % str(came))
	check(d.creatures.is_empty() and d.scripts.queue.is_empty(), "looking ahead leaves the duel as it was")
	for turn in 4:
		var side := d.attacker
		for step in 12:
			if d.phase == ELDuel.Phase.FINISHED or d.attacker != side: break
			var command := _think(d)
			for key: String in ["id", "target", "blocker", "attacker", "source", "creature"]:
				check(not command.get(key) is int or int(command[key]) < d.next_id, "a command names only creatures in play: %s" % command)
			if not ELCombatSearch.apply(d, command): d.end_phase()
		if turn == 0: check(d.army(1).any(func(c: Dictionary) -> bool: return c.card == "DRAT" and not c.sick), "the rat does come back, ready")
	d.scripts.close()

## The command by which hero 0 casts `card` before its next turn begins, its
## defence included, or {}.
func _cast(d: ELDuel, card: String) -> Dictionary:
	var turn := d.turn_serial
	for step in 24:
		if d.phase == ELDuel.Phase.FINISHED or (d.attacker == 0 and d.turn_serial != turn): break
		var command := _think(d)
		if d.active_side() == 0 and command.get("card", "") == card: return command
		if command.is_empty() or not ELCombatSearch.apply(d, command): d.end_phase()
	return {}

func _spells(profile: ELProfile) -> void:
	for foe: String in ["OUS2", "ORSH", "STRT", "GBIN"]:
		var d := _duel(profile, [{"health": 24, "mana": 6, "channels": 6, "turns": 2, "hand": ["PSBR"]}, {"health": 24, "mana": 2, "channels": 3, "turns": 2, "hand": ["STRT", "DRAT", "KBWR"]}], [{"card": foe, "owner": 1}])
		check(_cast(d, "PSBR").is_empty(), "Ether Might is kept with only %s of the other hero in play" % foe)
	# Hands and boards of played duels in which it was cast at full health.
	for told: Array in [[4, "DRAT", ["PLMR", "GROG", "GROG", "DMRT"], ["GROG", "ZAPP", "KBWR"]], [2, "DRAT", ["PLMR", "GROG", "GROG", "DRAT"], ["DRAT", "GROG", "DRAT"]],
			[3, "DRAT", ["PLMR", "GROG", "ZAPP", "GROG"], ["DMRT", "DRAT", "DRAT"]], [2, "KBWR", ["PLMR", "DMRT", "STRT", "GROG"], ["PRAT", "STRT", "DMRT"]],
			[3, "KBWR", ["PLMR", "GROG", "GROG", "PRAT"], ["STRT", "STRT", "PRAT"]]]:
		var d := _duel(profile, [{"health": 24, "mana": told[0], "channels": told[0], "turns": 3, "hand": told[2]}, {"health": 24, "mana": told[0], "channels": told[0], "turns": 3, "hand": told[3]}],
			[{"card": "BATT", "owner": 1}, {"card": told[1], "owner": 0}])
		check(_cast(d, "PLMR").is_empty(), "Transformation is not cast to fall from 24 health to 5: %s" % [told])
	# With a deadly attack coming at three health, the same trade saves the hero.
	var low := Fixtures.build(profile, {"attacker": 1, "phase": "defence", "attacks": [2], "heroes": [{"health": 3, "mana": 1, "channels": 1, "turns": 3, "hand": ["PLMR"]}, {"health": 24, "mana": 1, "channels": 1, "turns": 3, "hand": []}],
		"creatures": [{"card": "PRAT", "owner": 1}]})
	low.smart_sides.assign([0, 1])
	var saving := _think(low)
	check(saving.get("card", "") == "PLMR", "Transformation is still cast by a hero about to fall: %s" % saving)
