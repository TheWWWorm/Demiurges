extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void:
	var output: Array = []
	for edition: String in ["el1", "el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II")))
		for mass: String in ["CLSN", "DECN"]:
			for order: Array in [["WEAK", "ENWO"], ["ENWO", "WEAK"]]:
				var d := Fixtures.build(p, {"heroes": [{"mana": 30, "hand": order + ["ZAPP", mass], "skills": {}, "spec": "NONE"}, {"mana": 30, "hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "GBAT", "owner": 0}]})
				for card: String in order + ["ZAPP", mass]:
					var ok := d.cast(0, 2 if card in ["WEAK", "ZAPP"] else -1)
					output.append({"edition": edition, "mass": mass, "order": order, "step": card, "accepted": ok, "army": d.army(0).map(func(c: Dictionary): return [c.card,c.power,c.toughness,c.damage])})
	var f := FileAccess.open("res://../build/audit-full/blue/live-cleanse-order.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(output, "\t"))
	print(JSON.stringify(output))
	quit()
