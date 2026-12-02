extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var p := ELProfile.new()
	assert(p.mount("el2", str(paths.el2)))
	var d := Fixtures.build(p, {"rng": 212, "heroes": [{"health": 20, "mana": 30, "spec": "BMWM", "spec_level": 1, "luck": 0, "hand": ["MDWP", "ZAPP", "STRG", "SHSK", "PSBR", "MGHT"]}, {"health": 20, "mana": 30, "hand": ["ZAPP", "WEAK"]}], "creatures": []})
	d.setup.specs = true
	var accepted := d.cast(0, 1)
	var row := {"edition": "el2", "case": "BMWM trial interleaved with WEAK discard retort", "seed": 212, "level": 1, "threshold": ELSpecs.chance(p, "BMWM", 1), "accepted": accepted, "live_health": d.heroes[1].health, "live_caster_hand": d.heroes[0].hand, "live_rng": d.rng_state, "events": d.history}
	var file := FileAccess.open("C:/projects/Demiurges/build/audit-full/native-model/bmwm-retort-live.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(row, "\t") + "\n")
	print(JSON.stringify(row))
	quit(0)
