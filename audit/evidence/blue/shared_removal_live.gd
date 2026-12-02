extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void:
	var p := ELProfile.new()
	assert(p.mount("el1", "C:/Program Files (x86)/Steam/steamapps/common/Etherlords"))
	var output: Array = []
	for test: Array in [["ETEN","RIFT",["TGSK"]],["ETEN","RIFT",["TGSK","SHSK"]],["ETEN","UNSM",["TGSK"]],["ETEN","PRFY",["TGSK"]],["MSEN","PRFY",["TGSK"]],["ETEN","expiry",["BLSS"]],["GBLP","expiry",["BLSS"]]]:
		var cards: Array = test[2]
		var route: String = test[1]
		var hand: Array = cards + ([route] if route != "expiry" else [])
		var d := Fixtures.build(p, {"fixed": true, "rng": 212, "heroes": [{"health": 20, "mana": 30, "hand": hand, "level": 20, "spec_level": 20, "skills": {}, "spec": test[0]}, {"mana": 30, "hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "GBAT", "owner": 1}]})
		d.setup.specs = true
		for card in cards: assert(d.cast(0, 2))
		d.rng_state = 212
		var ok: bool
		if route == "expiry": ok = d.end_phase() and d.end_phase()
		else: ok = d.cast(0, 2, int(d.creatures[2].enchantments[0].id) if route == "PRFY" else -1)
		output.append({"spec": test[0], "route": route, "cards": cards, "accepted": ok, "hand": [d.heroes[0].hand.duplicate(), d.heroes[1].hand.duplicate()], "rng": d.rng_state, "target_remains": d.creatures.has(2), "enchants": d.creatures.get(2,{}).get("enchantments",[])})
	FileAccess.open("res://../build/audit-full/blue/shared-removal-live.json", FileAccess.WRITE).store_string(JSON.stringify(output,"\t"))
	print(JSON.stringify(output))
	quit()
