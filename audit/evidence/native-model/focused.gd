extends "res://../tools/duel_rules_check.gd"
var rows: Array = []

func _initialize() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	for edition: String in ["el1", "el2"]:
		profile = ELProfile.new()
		assert(profile.mount(edition, str(paths[edition])))
		_self_trade()
		_forest()
		_capacity()
		_reaction()
		_dead_hero()
		_drain()
		_swapped_zero()
		_x_payment()
		_tick_order()
		_hero_caster()
		_guarded_mass_destroy()
		_cruel_moves()
		_unequal_copies()
		_unsupported_hand()
		_empty_book()
	var file := FileAccess.open(_arg("output", "C:/projects/Demiurges/build/audit-full/native-model/focused.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"cases": rows}, "\t") + "\n")
	quit(0)

func _unsupported_hand() -> void:
	if profile.id != "el2": return
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["RDCL"]}, {"health": 9, "mana": 0}], "creatures": []})
	var start := d.search_copy()
	var listed := _native_moves(d, 0, true)
	var accepted := d.cast(0, 1)
	var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, -2, 0]])
	_record("RDCL adventure hand card silently omitted", {"accepted": accepted, "health": d.heroes[1].health, "finished": d.phase == ELDuel.Phase.FINISHED}, model, {"choices": listed})

func _empty_book() -> void:
	if profile.id != "el2": return
	var d := Fixtures.build(profile, {"fixed": false, "rng": 212, "heroes": [{"health": 20, "mana": 30}, {"health": 20, "mana": 30, "hand": ["GROG", "GROG"]}], "creatures": [{"card": "GBGN", "owner": 0}]})
	for side in 2:
		d.heroes[side].deck = ["ZAPP"]
		d.heroes[side].spell_uses = [0]
	d._refresh_armies()
	var start := d.search_copy()
	assert(d.toggle_attack(2))
	assert(d.end_phase())
	assert(d.end_phase())
	var model := ELCombatBrain.fight(_context(0), start, 4, [[1, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])
	_record("discarded uncharged card creates phantom draw from exhausted book", {"hand": d.heroes[1].hand, "remaining_uses": d.heroes[1].spell_uses, "health": d.heroes[1].health}, model)

func _record(name: String, live: Dictionary, model: Dictionary, extra: Dictionary = {}) -> void:
	var row := {"edition": profile.id, "case": name, "live": live, "model": model, "crowding": ELCombatBrain.last_crowding.duplicate()}
	row.merge(extra)
	rows.append(row)
	print("FOCUSED ", JSON.stringify(row))

func _self_trade() -> void:
	var d := Fixtures.build(profile, {"heroes": [{"health": 2, "mana": 50, "hand": ["TRAD"]}, {"health": 20, "mana": 50}], "creatures": [{"card": "GROG", "owner": 0}]})
	var start := d.search_copy()
	var listed := _native_moves(d, 0, true)
	var accepted := d.cast(0, 2, 2)
	var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, 0, 0]])
	_record("TRAD self-target excluded from all choices", {"accepted": accepted, "health": d.heroes[0].health}, model, {"all_choices": listed, "self_choice_present": listed.has([3, 0, 0, 0])})

func _forest() -> void:
	for forest: String in ["DNFR", "DRFR", "ANFR"]:
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["PRFY"]}, {"health": 20, "mana": 50, "enchantments": [forest, forest]}], "creatures": [{"card": "STRT", "owner": 0}]})
		var start := d.search_copy()
		assert(d.cast(0, 1, int(d.heroes[1].enchantments[0].id)))
		var may_attack := d.toggle_attack(2)
		var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, -2, ELCombatBrain.CHARMS.size() + 1], [1, 0, 0, 0]])
		_record("dispel one of two " + forest, {"attack_accepted": may_attack, "forests_left": d.heroes[1].enchantments.size()}, model)

func _capacity() -> void:
	var worn: Array = []
	for i in 48: worn.append("STRG")
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 500, "hand": ["STRG", "CLSN"]}, {"health": 20, "mana": 50}], "creatures": [{"card": "GROG", "owner": 0, "enchantments": worn}]})
	var start := d.search_copy()
	assert(d.cast(0, 2))
	assert(d.cast(0))
	var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, 0, 0], [3, 1, -99, 0]])
	_record("48 enchantments then add49 and cleanse", {"power": d.creatures[2].power, "toughness": d.creatures[2].toughness, "worn": d.creatures[2].enchantments.size()}, model)

func _reaction() -> void:
	for charm: String in ["REDR", "ETCH", "FDBK"]:
		var hero_ench: Array = [] if charm == "REDR" else [charm]
		var creature_ench: Array = ["REDR"] if charm == "REDR" else []
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "spec": "ATMF", "spec_level": 20, "luck": 3, "hand": ["ZAPP"], "enchantments": hero_ench}, {"health": 20, "mana": 50}], "creatures": [{"card": "TIWR", "owner": 0, "enchantments": creature_ench}]})
		d.expected_specs = true
		d.fair_specs = true
		var start := d.search_copy()
		assert(d.cast(0, 0))
		var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, -1, 0]])
		_record("ATMF before " + charm, {"health": [d.heroes[0].health, d.heroes[1].health], "damage": d.creatures[2].damage if d.creatures.has(2) else -1}, model)

func _dead_hero() -> void:
	var d := Fixtures.build(profile, {"heroes": [{"health": 1, "mana": 0, "enchantments": ["SPWB", "SFGS"]}, {"health": 20, "mana": 0}], "creatures": [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "GBAT", "owner": 1}]})
	var start := d.search_copy()
	assert(d.end_phase())
	var model := ELCombatBrain.fight(_context(0), start, 4, [[0, 0, 0, 0]])
	_record("lethal gas then web heal", {"health": [d.heroes[0].health, d.heroes[1].health], "finished": d.phase == ELDuel.Phase.FINISHED}, model)

func _drain() -> void:
	if profile.id == "el1": return
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["TPLF"]}, {"health": 20, "mana": 50, "enchantments": ["ENBR"]}], "creatures": []})
	var start := d.search_copy()
	var rule := ELCatalog.rule(profile, "TPLF")
	var variable := d.variable_power("TPLF")
	var accepted := d.cast(0, -1, -1, 5 if variable else 0)
	var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, -99, 5 if variable else 0]])
	_record("TPLF into energy barrier", {"accepted": accepted, "health": [d.heroes[0].health, d.heroes[1].health]}, model, {"rule": rule})

func _swapped_zero() -> void:
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["WEAK"]}, {"health": 20, "mana": 50}], "creatures": [{"card": "STRT", "owner": 1, "enchantments": ["DELS"]}]})
	var start := d.search_copy()
	assert(d.cast(0, 2))
	var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, 0, 0]])
	_record("DELS then WEAK reaches zero swapped toughness", {"alive": d.creatures.has(2)}, model)

func _x_payment() -> void:
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["WNFL"], "enchantments": ["MNTH"]}, {"health": 20, "mana": 50}], "creatures": [{"card": "STRT", "owner": 0, "enchantments": ["REDR"]}]})
	var start := d.search_copy()
	assert(d.cast(0, -1, -1, 5))
	var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, -99, 5]])
	_record("base and X payments under thorns and redirection", {"health": [d.heroes[0].health, d.heroes[1].health], "ether": d.heroes[0].mana, "alive": d.creatures.has(2)}, model)

func _tick_order() -> void:
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["WETX"]}, {"health": 20, "mana": 50, "enchantments": ["ETCH"]}], "creatures": []})
	assert(d.cast(0))
	var start := d.search_copy()
	assert(d.end_phase())
	var model := ELCombatBrain.fight(_context(0), start, 4, [[0, 0, 0, 0]])
	_record("earlier ETCH expires before later WETX tick", {"health": [d.heroes[0].health, d.heroes[1].health]}, model)

func _hero_caster() -> void:
	if profile.id != "el1": return
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["ENVM", "PRFY"], "spec": "ETEN", "spec_level": 20, "luck": 3}, {"health": 20, "mana": 50}], "creatures": []})
	d.expected_specs = true
	d.fair_specs = true
	assert(d.cast(0, 0))
	var start := d.search_copy()
	assert(d.cast(0, 0, int(d.heroes[0].enchantments[0].id)))
	var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, -1, ELCombatBrain.CHARMS.find("ENVM")]])
	_record("ETEN self-cast ENVM caster identity", {"hand": d.heroes[0].hand}, model)

func _guarded_mass_destroy() -> void:
	if profile.id != "el2": return
	for card: String in ["ANHL", "FRNT"]:
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": [card]}, {"health": 20, "mana": 50}], "creatures": [{"card": "GROG", "owner": 0, "enchantments": ["LFGR"]}]})
		var start := d.search_copy()
		assert(d.cast(0))
		var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, -99, 0]])
		_record(card + " into Lifeguard", {"alive": d.creatures.has(2), "guards": d.creatures[2].enchantments.size() if d.creatures.has(2) else 0}, model)

func _cruel_moves() -> void:
	if profile.id != "el2": return
	for card: String in ["OUS1", "OUS2", "OUS3"]:
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50}, {"health": 20, "mana": 50}], "creatures": [{"card": card, "owner": 0, "resting": true}, {"card": "STRT", "owner": 0}]})
		var start := d.search_copy()
		var moves := _native_moves(d, 0, true)
		var command := [11, 0, 1, 3 << 16]
		var accepted := d.use_ability(2, "cruel", 3)
		var model := ELCombatBrain.fight(_context(0), start, 4, [command])
		_record("resting bright " + card + " cruel choice", {"accepted": accepted, "sacrifice_alive": d.creatures.has(3)}, model, {"listed": moves.has(command), "all_choices": moves})

func _unequal_copies() -> void:
	for card: String in ["PSBR", "SHFR"]:
		for mode: String in ["remove_both", "remove_second"]:
			var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 100, "hand": [card, card, "PRFY", "PRFY"]}, {"health": 20, "mana": 50}], "creatures": [{"card": "GROG", "owner": 0}]})
			assert(d.cast(0, 2, -1, 1))
			assert(d.cast(0, 2, -1, 5))
			var start := d.search_copy()
			var what := ELCombatBrain.enchantment_name(d, 2, d.creatures[2].enchantments[0])
			var moves: Array = []
			if mode == "remove_both":
				assert(d.cast(0, 2, int(d.creatures[2].enchantments[0].id)))
				assert(d.cast(0, 2, int(d.creatures[2].enchantments[0].id)))
				moves = [[3, 0, 0, what], [3, 1, 0, what]]
			else:
				assert(d.cast(0, 2, int(d.creatures[2].enchantments[1].id)))
				moves = [[3, 0, 0, what]]
			var model := ELCombatBrain.fight(_context(0), start, 4, moves)
			_record(card + " unequal X1/X5 " + mode, {"power": d.creatures[2].power, "toughness": d.creatures[2].toughness, "worn": d.creatures[2].enchantments.size()}, model)
