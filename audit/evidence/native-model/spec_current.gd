extends "res://../tools/duel_rules_check.gd"
var rows: Array = []

func _initialize() -> void:
	var originals: Array = JSON.parse_string(FileAccess.get_file_as_string("C:/projects/Demiurges/build/audit-full/native-model/spec-original.json"))
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	for edition: String in ["el1", "el2"]:
		profile = ELProfile.new()
		assert(profile.mount(edition, str(paths[edition])))
		for old: Dictionary in originals:
			if old.edition != edition or old.has("error"): continue
			_trial(old)
	var file := FileAccess.open("C:/projects/Demiurges/build/audit-full/native-model/spec-current.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "\t") + "\n")
	print("SPEC CURRENT ", rows.size())
	quit(0)

func _trial(old: Dictionary) -> void:
	var cfg: Dictionary = old.config
	var fixture := {"fixed": false, "rng": 212, "heroes": [{"health": 20, "mana": 200, "channels": 3, "level": 20, "hand": []}, {"health": 20, "mana": 200, "channels": 3, "level": 20, "hand": []}], "creatures": []}
	for unit: Array in cfg.units: fixture.creatures.append({"card": unit[1], "owner": unit[0]})
	for step: Array in cfg.setup: fixture.heroes[int(step[0])].hand.append(step[1])
	var d: ELDuel = Fixtures.build(profile, fixture)
	var row := {"edition": profile.id, "case_index": old.case_index, "spec": old.spec, "forced": old.forced}
	if d == null:
		row.error = "fixture failed"
		rows.append(row)
		return
	d._refresh_armies()
	for step: Array in cfg.setup:
		d.attacker = int(step[0])
		d.phase = ELDuel.Phase.ATTACK
		if not d.cast(0, int(step[2][0]) if not step[2].is_empty() else -1):
			row.error = "setup " + str(step) + ": " + d.error
			rows.append(row)
			return
	for id: float in cfg.get("resting", []): d.creatures[int(id)].resting = true
	for side in 2:
		d.heroes[side].health = int(cfg.get("health", [20, 20])[side])
		d.heroes[side].mana = int(cfg.get("mana", [30, 30])[side])
		d.heroes[side].hand.assign(cfg.get("hands", [[], []])[side])
		d.heroes[side].hand_slots = []
		d.heroes[side].hand_ids = []
		for code: String in d.heroes[side].hand:
			d.heroes[side].hand_slots.append(-1)
			d.heroes[side].hand_ids.append(d.next_card)
			d.next_card += 1
		d.heroes[side].deck = []
		d.heroes[side].spell_uses = []
		for book: Array in cfg.get("books", [[], []])[side]:
			d.heroes[side].deck.append(book[0])
			d.heroes[side].spell_uses.append(int(book[1]))
		d.heroes[side].spec = cfg.spec if int(cfg.side) == side else "NONE"
		d.heroes[side].spec_level = 20
		d.heroes[side].luck = 0
		d.heroes[side].suppression = 0
	for key: String in ["SpecChanceULow", "SpecChanceLow", "SpecChanceMed", "SpecChanceHigh"]:
		profile.table("HeroesStats")[key].Level20 = float(old.forced)
	d.expected_specs = true
	d.fair_specs = true
	d.setup.specs = true
	d.attacker = 0
	d.phase = ELDuel.Phase.ATTACK
	var action: Array = cfg.action
	if action[0] == "cast":
		var side := int(action[1])
		d.heroes[side].hand.append(str(action[2]))
		d.heroes[side].hand_slots.append(0 if cfg.get("charged", false) else -1)
		d.heroes[side].hand_ids.append(d.next_card)
		d.next_card += 1
	var start := d.search_copy()
	row.live_before = _summary(d)
	var before := _board(d)
	var ids: Array = d.creatures.keys()
	var commands: Array = []
	var ok := true
	if action[0] == "cast":
		var target := -1
		var choice := -1
		if not action[3].is_empty():
			if action[3][0] is Dictionary:
				var e: Array = action[3][0].enchant
				target = int(e[0])
				var matches: Array = d.entity(target).enchantments.filter(func(v: Dictionary) -> bool: return v.card == e[1])
				choice = int(matches[int(e[2])].id)
			else: target = int(action[3][0])
		var slot: int = d.heroes[int(action[1])].hand.size() - 1
		var extra := ELCombatBrain.enchantment_name(d, target, d.entity(target).enchantments.filter(func(e: Dictionary) -> bool: return int(e.id) == choice)[0]) if choice >= 0 else 0
		commands.append([3, slot, -99 if target < 0 else -1-target if target < 2 else ids.find(target), extra])
		ok = d.cast(slot, target, choice)
	elif action[0] == "hero":
		var side := int(action[1])
		var ab: Dictionary = d.abilities(side)[0]
		var effect := str(ab.effect)
		var target := int(action[3][0])
		var choice := int(action[3][1]) if action[3].size() > 1 else -1
		if effect == "repair":
			target = side
			choice = int(action[3][0])
		commands.append([8, ELCombatBrain.HERO_KEYS.find(effect), -1-target if target < 2 else ids.find(target), choice if effect == "repair" else -1-choice if choice >= 0 and choice < 2 else ids.find(choice) if choice >= 2 else 0])
		ok = d.use_ability(side, str(ab.key), target, choice)
	elif action[0] == "creature":
		var uid := int(action[2])
		var target := int(action[3][0])
		commands.append([7, ids.find(uid), ids.find(target), 0])
		ok = d.use_ability(uid, str(d.abilities(uid)[0].key), target)
	elif action[0] == "combat":
		var attacker := int(action[1])
		var blocker := int(action[2])
		ok = d.toggle_attack(attacker)
		commands.append([1, ids.find(attacker), 0, 0])
		ok = d.end_phase() and ok
		commands.append([0, 0, 0, 0])
		if blocker >= 0:
			row.blocked = d.assign_block(blocker, attacker)
			if row.blocked: commands.append([2, ids.find(blocker), ids.find(attacker), 0])
		ok = d.end_phase() and ok
		commands.append([0, 0, 0, 0])
	else:
		for i in int(action[1]):
			ok = d.end_phase() and ok
			commands.append([0, 0, 0, 0])
	row.accepted = ok
	row.live = _summary(d)
	var model := ELCombatBrain.fight(_context(0), start, 4, commands)
	row.model = model
	row.model_differences = _compare(d, model, before, true) if not model.is_empty() else ["empty model"]
	row.moves = commands
	row.error = d.error
	rows.append(row)
	print("SPEC ", profile.id, " ", cfg.spec, " ", old.forced, " ", row.model_differences)

func _summary(d: ELDuel) -> Dictionary:
	var result := {"health": [], "mana": [], "hand": [], "grave": [], "book": [], "army": [[], []], "enchantments": []}
	for side in 2:
		result.health.append(d.heroes[side].health)
		result.mana.append(d.heroes[side].mana)
		result.hand.append(d.heroes[side].hand.duplicate())
		result.grave.append(d.heroes[side].grave.duplicate())
		result.book.append(d.heroes[side].spell_uses.duplicate())
		for e: Dictionary in d.heroes[side].enchantments: result.enchantments.append([side, e.card])
	for id: int in d.creatures:
		var u: Dictionary = d.creatures[id]
		result.army[int(u.owner)].append({"id": id, "card": u.card, "power": u.power, "toughness": u.toughness, "damage": u.damage, "tapped": int(u.resting), "sick": int(u.sick)})
		for e: Dictionary in u.enchantments: result.enchantments.append([id, e.card])
	return result
