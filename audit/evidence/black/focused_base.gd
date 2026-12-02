extends SceneTree

const Fixtures := preload("res://../tools/duel_fixtures.gd")
const ROOT := "res://../audit/evidence/black/"
var profiles := {}
var report: Array = []

# Shared fixture and snapshot helpers for the focused audit probes.

func build_board(profile: ELProfile, board: String) -> ELDuel:
	var heroes: Array = []
	for side in 2: heroes.append({"health": 20, "maximum": 20, "mana": 30, "channels": 3, "level": 1, "turns": 0, "skills": {}, "spec": "NONE", "hand": []})
	var d := Fixtures.build(profile, {"fixed": false, "rng": 212, "heroes": heroes, "creatures": []})
	assert(d != null)
	d.searching = true
	d.turn_serial = 0
	d.round_number = 1
	d.setup.first_side = 0
	d.setup.combat_tutorial = true
	d.heroes[0].turns = 1
	for h: Dictionary in d.heroes:
		h.deck = []
		h.spell_uses = []
	var army: Array = [[0,"TIWR"],[1,"TIWR"],[1,"GBAT"]]
	if board == "wide": army = [[0,"TIWR"],[0,"GBAT"],[0,"BRMC"],[1,"TIWR"],[1,"GBAT"],[1,"BRMC"]]
	elif board == "graveyard": army += [[0,"GBAT"],[1,"BRMC"]]
	elif board == "kin": army += [[0,"STRT"],[0,"WRSP"],[0,"LMWA"],[0,"TIWR"]]
	for row: Array in army:
		d._summon(row[0], row[1])
		d.creatures[d.next_id - 1].sick = false
	if board == "kin":
		for id in [5,6,7,8]: d._kill(id)
		for h: Dictionary in d.heroes: h.health = 20
	var setups := {
		"enchanted": [[0,"LSST",2],[1,"LSST",3]],
		"cursed": [[0,"LSST",2],[0,"WEAK",3],[1,"ENVM",0],[1,"MNVR",-1]],
		"aura": [[0,"STWO",-1],[0,"HAST",-1],[1,"ENWO",-1],[1,"CRBL",-1]],
		"stolen": [[1,"STWO",-1],[0,"CHCM",3]],
		"graveyard": [[0,"BRRD",5],[0,"BRRD",6]]}
	for row: Array in setups.get(board, []):
		if row[1] == "BRRD":
			d._kill(row[2])
			continue
		d.attacker = row[0]
		d._give_card(row[0], row[1])
		assert(d.cast(d.heroes[row[0]].hand.size() - 1, row[2]), "setup " + row[1] + ": " + d.error)
	d.attacker = 0
	d.phase = ELDuel.Phase.ATTACK
	for h: Dictionary in d.heroes: h.mana = 30
	d.rng_state = 212
	if board in ["defence", "blocking", "attacking"]:
		assert(d.toggle_attack(2))
		if board != "attacking":
			assert(d.end_phase())
			if board == "blocking": assert(d.assign_block(3, 2))
	return d

func target_args(d: ELDuel, test: Dictionary) -> Array[int]:
	var target := -1
	var secondary := -1
	var amount := 0
	var at := 0
	var e_at := 0
	for k: int in test.kinds:
		if k == 7:
			target = int(test.run.targets[at])
			secondary = int(test.run.targets[at+1])
			at += 2
			continue
		var value := int(test.run.targets[at])
		at += 1
		if k == 8:
			secondary = value
			if target < 0: target = d.active_side()
		elif k == 10:
			var sought: Array = test.run.enchantment_targets[e_at]
			e_at += 1
			target = int(sought[0])
			for e: Dictionary in d.entity(target).get("enchantments", []):
				if e.card == sought[1]: secondary = int(e.id); break
		elif k in [5,6,11]: amount = value
		else: target = value
	return [target, secondary, amount]

func snapshot(d: ELDuel) -> Dictionary:
	var armies: Array = [[], []]
	var enchants: Array = []
	for side in 2:
		for e: Dictionary in d.heroes[side].enchantments: enchants.append([side, e.card])
		for c: Dictionary in d.army(side):
			armies[side].append({"id": c.id, "card": c.card, "power": c.power, "toughness": c.toughness, "damage": c.damage, "tapped": int(c.resting), "sick": int(c.sick)})
			for e: Dictionary in c.enchantments: enchants.append([c.id, e.card])
	enchants.sort_custom(func(a,b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	return {"health": [d.heroes[0].health,d.heroes[1].health], "mana": [d.heroes[0].mana,d.heroes[1].mana], "army": armies, "grave": [d.heroes[0].grave.duplicate(),d.heroes[1].grave.duplicate()], "hand": [d.heroes[0].hand.size(),d.heroes[1].hand.size()], "enchantments": enchants, "channels": [d.heroes[0].channels,d.heroes[1].channels]}

func compare(diffs: Array, stage: String, expected: Dictionary, actual: Dictionary) -> void:
	for key: String in actual:
		if not expected.has(key): continue
		var want: Variant = expected[key]
		if key == "enchantments": want = want.filter(func(e): return e[0] >= 0)
		if key == "health": want = [maxi(0, want[0]), maxi(0, want[1])]
		if JSON.stringify(want) != JSON.stringify(actual[key]): diffs.append({"stage": stage, "key": key, "expected": want, "actual": actual[key]})
