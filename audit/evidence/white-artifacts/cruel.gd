## Standalone form of the native-model agent's focused Cruel check.
extends "res://../tools/duel_rules_check.gd"

func _initialize() -> void:
	profile = ELProfile.new()
	assert(profile.mount("el2", "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"))
	var rows: Array = []
	for card: String in ["OUS1", "OUS2", "OUS3"]:
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50}, {"health": 20, "mana": 50}], "creatures": [{"card": card, "owner": 0, "resting": true}, {"card": "STRT", "owner": 0}]})
		var start := d.search_copy()
		var moves := _native_moves(d, 0, true)
		var command := [11, 0, 1, 3 << 16]
		var accepted := d.use_ability(2, "cruel", 3)
		var model := ELCombatBrain.fight(_context(0), start, 4, [command])
		rows.append({"edition": "el2", "case": "resting bright " + card + " cruel choice", "live": {"accepted": accepted, "sacrifice_alive": d.creatures.has(3)}, "model": model, "listed": moves.has(command), "all_choices": moves})
	var file := FileAccess.open("res://../audit/evidence/white-artifacts/cruel-live-model.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"cases": rows}, "\t") + "\n")
	print(JSON.stringify({"cases": rows}))
	quit()
