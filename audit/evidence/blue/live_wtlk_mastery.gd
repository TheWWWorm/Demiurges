extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void:
	var output: Array = []
	for edition: String in ["el1", "el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II")))
		for mastery: bool in [false, true]:
			for setup: String in ["plain", "STAT", "SHSK", "ENWO", "TIQN", "DRGS"]:
				var hand: Array = ([setup] if setup not in ["plain", "TIQN"] else []) + ["WTLK", "RIFT"]
				var d := Fixtures.build(p, {"rng": 212, "heroes": [{"health": 20, "mana": 30, "hand": hand, "level": 20, "spec_level": 20, "skills": {}, "spec": "UWLS" if mastery else "NONE"}, {"mana": 30, "hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "TIWR", "owner": 0}]})
				d.setup.specs = true
				if setup == "TIQN": d._summon(0, "TIQN")
				elif setup != "plain": assert(d.cast(0, 2 if setup in ["STAT", "SHSK"] else -1))
				for card: String in ["WTLK", "RIFT"]:
					d.rng_state = 212
					var ok := d.cast(0, 2)
					output.append({"edition": edition, "setup": setup, "mastery": mastery, "step": card, "accepted": ok, "health": d.heroes[0].health})
	var f := FileAccess.open("res://../build/audit-full/blue/live-wtlk-mastery.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(output, "\t"))
	print(JSON.stringify(output))
	quit()
