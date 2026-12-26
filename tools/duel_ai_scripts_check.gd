extends SceneTree
## Headless check of what the smarter computer opponent makes of the second
## game's battleground buildings and of two spells it used to waste
## (reported by players):
## - for every battleground script, a creature summoned in its lookahead is
##   the creature the duel itself makes of the card (Rat Holes makes its rats
##   ready, first to strike and robbers; the lookahead took them for plain
##   ones), and the compiled engine is told the same;
## - the rat that Rat Holes returns to each hero as its turn begins is
##   expected, and no command ever names a creature that is only expected;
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

func _rats(profile: ELProfile) -> void:
	var d := _duel(profile, [{"health": 20, "mana": 1, "hand": ["STRT"]}, {"health": 20, "mana": 1, "hand": ["STRT"]}], [], "RatHoles")
	var shapes := ELCombatBrain._shapes(d, ["STRT", "KBWR"])
	check(not shapes.has("") and shapes.has("STRT") and shapes.STRT[1] == [0, 0, ELCombatBrain.FLAGS.FS, 0, 1, 1] and not shapes.has("KBWR"), "the engine is told what Rat Holes makes of a rat: %s" % shapes)
	check(ELCombatSearch.script_arrivals(d).is_empty(), "with no rat dead none is expected")
	for side in 2: d._summon(side, "DRAT")
	d.scripts.drain()
	for id: int in d.creatures.keys(): d._kill(id)
	d.scripts.drain()
	var came := ELCombatSearch.script_arrivals(d)
	check(came.map(func(c: Dictionary) -> Array: return [c.card, int(c.owner)]) == [["DRAT", 1], ["DRAT", 0]], "each hero's dead rat is expected back: %s" % str(came.map(func(c: Dictionary) -> Array: return [c.card, c.owner])))
	check(d.creatures.is_empty() and d.scripts.queue.is_empty(), "looking ahead leaves the duel as it was")
	for turn in 4:
		var side := d.attacker
		for step in 12:
			if d.phase == ELDuel.Phase.FINISHED or d.attacker != side: break
			var command := _think(d)
			check(not ELCombatSearch._names_expected(d, command), "a command names only creatures in play: %s" % command)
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
