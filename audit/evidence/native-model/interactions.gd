extends "res://../tools/duel_rules_check.gd"
## Native model audit: all enchantments, real repeated casts followed by removal.

var observations: Array = []
var setup_notes: Array = []
var mappings: Array = []

func _initialize() -> void:
	if not ELCombatBrain.available:
		quit(2)
		return
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	for edition: String in ["el1", "el2"]:
		profile = ELProfile.new()
		if not profile.mount(edition, str(paths.get(edition, ""))):
			quit(2)
			return
		for card: String in profile.table("CombatSpells"):
			var rule := ELCatalog.rule(profile, card)
			var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 100, "hand": []}, {"health": 20, "mana": 100}], "creatures": [{"card": "GROG", "owner": 0}, {"card": "GROG", "owner": 1}]})
			var record := ELCombatBrain._card(_context(0), d, card)
			mappings.append({"edition": edition, "code": card, "rule": rule, "native": record})
			if String(rule.get("effect", "")) != "enchant" or rule.is_empty() or record.is_empty(): continue
			var aim := String(rule.get("target", "none"))
			if aim in ["creature", "any"]:
				for target in [2, 3]:
					for packed in [false, true]:
						for removals in [1, 2]:
							for tail in ["none", "damage", "turns", "attack"]:
								_trial(card, target, packed, removals, tail)
			if aim in ["none", "hero", "any"]:
				for target in [0, 1]:
					for packed in [false, true]:
						for removals in [1, 2]:
							for tail in ["none", "turns", "attack"]:
								_trial(card, target, packed, removals, tail)
	var output := _arg("output", "../build/audit-full/native-model/interactions.json")
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"cases": observations, "setup_notes": setup_notes, "mappings": mappings}, "\t") + "\n")
	var differences := observations.filter(func(row: Dictionary) -> bool: return not row.differences.is_empty())
	print("INTERACTIONS ", observations.size(), " cases; ", differences.size(), " differing cases; ", setup_notes.size(), " unavailable variants")
	quit(0)

func _trial(card: String, target: int, packed: bool, removals: int, tail: String) -> void:
	var hand := [card, card, "PRFY", "PRFY", "CLIG"]
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 100, "hand": hand}, {"health": 20, "mana": 100}], "creatures": [{"card": "GROG", "owner": 0}, {"card": "GROG", "owner": 1}]})
	var before := _board(d)
	var start := d.search_copy()
	var moves: Array = []
	var native_target := target - 2 if target >= 2 else -1 - target
	var power := 1 if d.variable_power(card) else 0
	for i in 2:
		if not d.cast(0, target, -1, power):
			if not packed and removals == 1 and tail == "none": setup_notes.append({"edition": profile.id, "code": card, "target": target, "casts": i, "error": d.error})
			return
		moves.append([3, i, native_target, power])
	if packed:
		start = d.search_copy()
		before = _board(d)
		moves.clear()
	for i in removals:
		var ench := -1
		for e: Dictionary in d.entity(target).get("enchantments", []):
			if String(e.card) == card and d.dispellable(target, e):
				ench = int(e.id)
				break
		if ench < 0: return
		if not d.cast(0, target, ench): return
		moves.append([3, i if packed else 2 + i, native_target, ELCombatBrain.enchantment_name(start, target, {"card": card})])
	if tail == "damage":
		if target < 2 or not d.creatures.has(target): return
		if not d.cast(d.heroes[0].hand.find("CLIG"), target): return
		moves.append([3, 2 if packed else 4, native_target, 0])
	elif tail == "turns":
		for i in 3:
			if not d.end_phase(): break
			moves.append([0, 0, 0, 0])
	elif tail == "attack":
		# An attack may expose lost Fly/Unblockable/NoAttack/stat restrictions.
		if not d.creatures.has(2) or not d.can_attack(2): return
		if not d.toggle_attack(2): return
		moves.append([1, 0, 0, 0])
		if not d.end_phase(): return
		moves.append([0, 0, 0, 0])
		if d.creatures.has(3):
			if d.assign_block(3, 2): moves.append([2, 1, 0, 0])
		if d.end_phase(): moves.append([0, 0, 0, 0])
	var model := ELCombatBrain.fight(_context(0), start, 4, moves)
	var problems := ["empty model"] if model.is_empty() else _compare(d, model, before, true)
	if not model.is_empty() and int(model.played) != moves.size(): problems.append("played %d / %d" % [int(model.played), moves.size()])
	var row := {"edition": profile.id, "code": card, "target": target, "packed": packed, "removals": removals, "tail": tail, "moves": moves, "differences": problems, "blind": model.get("blind", -1), "limit": model.get("limit", -1), "crowding": ELCombatBrain.last_crowding.duplicate()}
	observations.append(row)
	if not problems.is_empty(): print("INTERACTION ", JSON.stringify(row))
