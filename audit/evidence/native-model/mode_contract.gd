extends SceneTree
func _initialize() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var first := ELProfile.new()
	var second := ELProfile.new()
	assert(first.mount("el1", str(paths.el1)))
	assert(second.mount("el2", str(paths.el2)))
	var saved := {}
	for name: String in ["CombatSpells", "CombatCreatures", "HeroesSpecs", "HeroesStats", "Artefacts", "HeroTemplates"]:
		saved[name] = JSON.stringify(first.table(name), "", true)
	var object_id := first.get_instance_id()
	assert(ELSecondBalance.apply(first, second, true))
	var issues: Array = []
	var checked := 0
	for card: String in first.second_cards:
		checked += 1
		for key: String in ELSecondBalance.SPELL_KEYS:
			if first.table("CombatSpells")[card].get(key) != second.table("CombatSpells")[card].get(key): issues.append(card + ": " + key)
		if first.table("CombatCreatures").has(card):
			for key: String in ELSecondBalance.CREATURE_KEYS:
				if first.table("CombatCreatures")[card].get(key) != second.table("CombatCreatures")[card].get(key): issues.append(card + ": " + key)
		if not ELCatalog.second_rules(first, card): issues.append(card + ": rule selection")
		var one := ELCatalog.rule(first, card).duplicate(true)
		var two := ELCatalog.rule(second, card).duplicate(true)
		if two.has("amount_el2"): two.amount = two.amount_el2
		if one != two: issues.append(card + ": normalized rule differs from imported edition")
	for name: String in ["HeroesSpecs", "HeroesStats", "Artefacts", "HeroTemplates"]:
		if JSON.stringify(first.table(name), "", true) != saved[name]: issues.append(name + ": first-edition subsystem changed")
	var identity_preserved := first.get_instance_id() == object_id
	var second_battle := ELCatalog.second_battle(first)
	ELSecondBalance.apply(first, null, false)
	var restored := true
	for name: String in saved:
		if JSON.stringify(first.table(name), "", true) != saved[name]:
			restored = false
			issues.append(name + ": restoration differs")
	var result := {"imported_cards": checked, "checks": ["cost/original cost/class", "power/toughness/flags", "normalized per-card rule selection", "first-edition hero/spec/artifact tables preserved", "profile identity", "global battle selector", "restoration of every captured table"], "issues": issues, "profile_identity_preserved": identity_preserved, "second_battle_while_enabled": second_battle, "restored": restored, "first_battle_after_disable": not ELCatalog.second_battle(first)}
	var file := FileAccess.open("C:/projects/Demiurges/build/audit-full/native-model/mode-contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t") + "\n")
	print(JSON.stringify(result))
	quit(0)
