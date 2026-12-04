extends SceneTree
## Writes the Etherlords II duel data that a standalone duel app needs as one
## JSON file: the game tables the duel rules read, after the 1.03 card
## balance (ELPatch103), the game texts those tables name, and the shipped
## duel presets as ELDuel.start player entries.
##
##   godot --headless --path game --script ../tools/export_duel_data.gd -- \
##       --out=<file.json> [--el2=<game folder>]
##
## Needs the player's Etherlords II files (user://profiles.json or --el2=).

const TABLES := ["CombatSpells", "CombatCreatures", "Artefacts", "HeroTemplates", "HeroesStats", "HeroesSkills",
	"HeroesSpecs", "CombatManaIncome", "DuelResourceLevels", "DuelPresets", "CombatDecks", "CombatSceneDB",
	"AdditionalBuildings", "Shapes", "ScenesNames"]

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
	return fallback

func _initialize() -> void:
	var folder := _arg("el2", "")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get("el2", ""))
	var profile := ELProfile.new()
	if folder.is_empty() or not profile.mount("el2", folder):
		printerr("Etherlords II files are required: pass --el2=<folder>")
		quit(1)
		return
	var out := _arg("out", "")
	if out.is_empty():
		printerr("Pass --out=<file.json>")
		quit(1)
		return
	var tables := {}
	for name: String in TABLES: tables[name] = profile.table(name)
	# Every string a table holds that the game's text files translate.
	var texts := {}
	var strings := {}
	_collect(tables, strings)
	for key: String in strings:
		if profile.texts.has(key): texts[key] = profile.text(key)
	var presets: Array = []
	for preset: Dictionary in ELDuelPresets.shipped(profile):
		presets.append({"id": preset.id, "name": preset.name, "faction": preset.faction, "level": preset.level,
			"resource_level": preset.resource_level, "player": ELDuelPresets.choice(profile, preset)})
	var factions := {}
	for faction: String in ELCatalog.FACTIONS:
		factions[faction] = {"hero": ELDuelPresets.default_template(profile, faction), "cards": ELCatalog.available_cards(profile, faction)}
	# Rows in the game's own order: a JavaScript object would put keys such
	# as "1" first, and the rules go through some tables in order.
	var order := {}
	for name: String in TABLES: order[name] = tables[name].keys()
	var document := {"format": "etherlords-duel-data", "version": 1, "game": "el2", "release": profile.second_release,
		"tables": tables, "table_order": order, "texts": texts, "presets": presets, "factions": factions}
	var file := FileAccess.open(out, FileAccess.WRITE)
	if file == null:
		printerr("Cannot write " + out)
		quit(1)
		return
	file.store_string(JSON.stringify(document, "", false, true))
	file.close()
	print("Wrote %s: %d tables, %d texts, %d presets" % [out, tables.size(), texts.size(), presets.size()])
	quit(0)

func _collect(value: Variant, into: Dictionary) -> void:
	if value is String: into[value] = true
	elif value is Dictionary:
		for key: Variant in value: _collect(value[key], into)
	elif value is Array:
		for item: Variant in value: _collect(item, into)
