extends "res://../tools/duel_rules_check.gd"
var rows: Array = []

func _initialize() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	for edition: String in ["el1", "el2"]:
		for forced in [0, 1]:
			profile = ELProfile.new()
			assert(profile.mount(edition, str(paths[edition])))
			for key: String in ["SpecChanceULow", "SpecChanceLow", "SpecChanceMed", "SpecChanceHigh"]:
				profile.table("HeroesStats")[key].Level20 = float(forced)
			for spec: String in ["BENG", "BRST"]:
				var is_energy := spec == "BENG"
				var spell := "ENRG" if is_energy else "RPST"
				var cfg := {"heroes": [{"health": 20, "mana": 50, "spec": spec, "spec_level": 20, "enchantments": [spell]}, {"health": 20, "mana": 50}], "creatures": []}
				if is_energy:
					cfg.creatures = [{"card": "KBWR", "owner": 0, "resting": true}, {"card": "STRT", "owner": 0, "resting": true}]
				else: cfg.heroes[0].grave = ["STRT", "STRT"]
				var d := Fixtures.build(profile, cfg)
				d.setup.specs = true
				d.expected_specs = true
				d.fair_specs = true
				var start := d.search_copy()
				var ability: Dictionary = d.abilities(0)[0]
				var accepted := d.use_ability(0, ability.key, 2 if is_energy else 0, -1 if is_energy else 0)
				var repeated := d.use_ability(0, ability.key, 3 if is_energy else 0, -1 if is_energy else 0)
				var kind := ELCombatBrain.HERO_KEYS.find(str(ability.effect))
				var commands := [[8, kind, 0 if is_energy else -1, 0], [8, kind, 1 if is_energy else -1, 0]]
				var model := ELCombatBrain.fight(_context(0), start, 4, commands)
				rows.append({"edition": edition, "case": "specialization preserves ability use", "spec": spec, "forced": forced, "accepted": accepted, "repeated": repeated, "model_played": model.played, "model_limit": model.limit, "model_blind": model.blind})
		if edition == "el2":
			for card: String in ["SMVL", "BGVL"]:
				var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50}, {"health": 20, "mana": 50}], "creatures": [{"card": card, "owner": 0, "enchantments": ["ENBR"]}]})
				var start := d.search_copy()
				assert(d.end_phase())
				var model := ELCombatBrain.fight(_context(0), start, 4, [[0, 0, 0, 0]])
				rows.append({"edition": edition, "case": "Fatalism under Energy Barrier", "card": card, "original_final_expected_alive": false, "live_alive": d.creatures.has(2), "model_army_count": model.counts.armies[0], "model_limit": model.limit, "model_blind": model.blind})
	var file := FileAccess.open("C:/projects/Demiurges/build/audit-full/native-model/supplemental.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "\t") + "\n")
	print(JSON.stringify(rows))
	quit(0)
