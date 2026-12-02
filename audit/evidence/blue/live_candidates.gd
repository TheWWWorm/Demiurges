extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
var output: Array = []
func _initialize() -> void:
	for edition: String in ["el1", "el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II")))
		var d := Fixtures.build(p, {"heroes": [{"mana": 30, "hand": ["LSUS"], "skills": {}, "spec": "NONE"}, {"mana": 30, "hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "LMWD", "owner": 0}, {"card": "LMWD", "owner": 0}, {"card": "LMMN", "owner": 1}]})
		var effective := d.cost("LMMN")
		var ok := d.cast(0, 4)
		output.append({"edition": edition, "case": "LSUS discounted LMMN", "effective_cost": effective, "accepted": ok, "hand1": d.heroes[1].hand, "target_remains": d.creatures.has(4)})
		if edition == "el2":
			d = Fixtures.build(p, {"heroes": [{"mana": 30, "hand": ["LSUS"], "enchantments": ["LCWR"], "skills": {}, "spec": "NONE"}, {"hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "TIWR", "owner": 1}]})
			effective = d.cost("TIWR")
			ok = d.cast(0, 2)
			output.append({"edition": edition, "case": "LSUS warded TIWR", "effective_cost": effective, "accepted": ok, "error": d.error})
		for seed in [1, 2, 212]:
			d = Fixtures.build(p, {"rng": seed, "heroes": [{"mana": 30, "hand": ["CURS"], "skills": {}, "spec": "NONE"}, {"mana": 30, "hand": ["TIWR", "KBWR", "AVAS", "GBAT", "GROG"], "skills": {}, "spec": "NONE"}], "creatures": []})
			ok = d.cast(0, 1)
			output.append({"edition": edition, "case": "CURS random selection", "seed": seed, "accepted": ok, "hand": d.heroes[1].hand, "rng": d.rng_state})
		d = Fixtures.build(p, {"rng": 212, "heroes": [{"mana": 30, "hand": ["SHSK", "SLRP", "HUNG", "RIFT"], "level": 20, "spec_level": 20, "skills": {}, "spec": "UHGW"}, {"mana": 30, "hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "STRT", "owner": 1}]})
		d.setup.specs = true
		assert(d.cast(0, 2))
		assert(d.cast(0, 2))
		d.rng_state = 212
		assert(d.cast(0, 2))
		output.append({"edition": edition, "case": "HUNG persistent no-regeneration", "spell": "HUNG", "damage": d.creatures[2].damage, "no_regen": d.has_flag(2, "NoRegen"), "enchants": d.creatures[2].enchantments.duplicate(true)})
		assert(d.cast(0, 2))
		output.append({"edition": edition, "case": "HUNG persistent no-regeneration", "spell": "RIFT", "target_remains": d.creatures.has(2), "mana1": d.heroes[1].mana})
		d = Fixtures.build(p, {"heroes": [{"mana": 30, "hand": ["STAT", "CHCM", "PRFY", "FRWA"], "skills": {}, "spec": "NONE"}, {"mana": 30, "hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "STRT", "owner": 1, "enchantments": ["SLRP"]}, {"card": "STRT", "owner": 1, "enchantments": ["SLRP"]}]})
		assert(d.cast(0, 2))
		assert(d.cast(0, 2))
		assert(d.cast(0, 2, d.creatures[2].enchantments[2].id))
		d.heroes[1].mana = 1
		var order := d.army(1).map(func(c: Dictionary): return [c.id, c.power])
		assert(d.cast(0))
		output.append({"edition": edition, "case": "CHCM army order", "before_order": order, "after_army": d.army(1).map(func(c: Dictionary): return [c.id, c.power])})
	var f := FileAccess.open("res://../build/audit-full/blue/live-candidates.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(output, "\t"))
	print(JSON.stringify(output))
	quit()
