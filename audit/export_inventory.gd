extends SceneTree
## Export the mounted spell rules for audit inventory reconciliation.

func _arg(key: String) -> String:
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with("--" + key + "="): return value.substr(key.length() + 3)
	return ""

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else {}
	if paths is not Dictionary: paths = {}
	var records: Array = []
	for edition: String in ["el1", "el2"]:
		var folder := _arg(edition)
		if folder.is_empty(): folder = str(paths.get(edition, ""))
		var profile := ELProfile.new()
		if folder.is_empty() or not profile.mount(edition, folder):
			printerr("Cannot mount ", edition)
			quit(2)
			return
		var spells: Dictionary = profile.table("CombatSpells")
		var creatures: Dictionary = profile.table("CombatCreatures")
		for code: String in spells:
			var spell := {}
			for key: String in ["Color", "Class", "IsArtifact", "Support", "Use", "UseIn", "Cost", "OriginalCost", "Rarity", "Ability"]:
				if spells[code].has(key): spell[key] = spells[code][key]
			var creature := {}
			for key: String in ["Power", "Toughness", "Race", "Flags"]:
				if creatures.get(code, {}).has(key): creature[key] = creatures[code][key]
			records.append({"edition": edition, "code": code, "release": profile.second_release if edition == "el2" else "el1",
				"spell": spell, "creature": creature, "rule": ELCatalog.rule(profile, code),
				"ability": ELCatalog.first_ability(profile, code), "aura": ELCatalog.creature_aura(profile, code)})
	var output := _arg("output")
	if output.is_empty():
		printerr("Pass --output=<JSON path>")
		quit(2)
		return
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"cards": records}, "\t") + "\n")
	print("AUDIT INVENTORY: ", records.size(), " mounted spell records")
	quit()
