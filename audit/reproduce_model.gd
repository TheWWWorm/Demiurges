extends "res://../tools/duel_rules_check.gd"
## Live/native interaction diagnostics for DUEL-007 and DUEL-008.
## DUEL-008 uses final EL2 1.03: the native model is the correct side.
## Exit 1 means a recorded mismatch remains; exit 2 means setup failed.

var audit_rows: Array = []
var audit_differences := 0
var audit_errors := 0

func _initialize() -> void:
	if not ELCombatBrain.available:
		printerr("The native duel model is not loaded.")
		quit(2)
		return
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else {}
	if paths is not Dictionary: paths = {}
	for edition: String in ["el1", "el2"]:
		profile = ELProfile.new()
		var folder := _arg(edition, str(paths.get(edition, "")))
		if folder.is_empty() or not profile.mount(edition, folder):
			printerr("Missing game data for ", edition)
			audit_errors += 1
			continue
		_regeneration(false)
		_regeneration(true)
		if edition == "el2": _quick_fix_guard()
	var result := {"observations": audit_rows, "differences": audit_differences, "setup_errors": audit_errors}
	var output := _arg("output", "")
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file == null: audit_errors += 1
		else: file.store_string(JSON.stringify(result, "\t") + "\n")
	print("AUDIT MODEL: ", audit_rows.size(), " cases, ", audit_differences, " differences, ", audit_errors, " setup errors")
	quit(2 if audit_errors > 0 else (1 if audit_differences > 0 else 0))

func _record(id: String, variant: String, d: ELDuel, model: Dictionary, expected_alive: bool, creature: int) -> void:
	if model.is_empty() or not model.get("units", {}).has(creature):
		audit_errors += 1
		return
	var live := {"survives": d.creatures.has(creature), "ether": d.heroes[0].mana}
	var modeled := {"survives": int(model.units[creature]) >= 0, "ether": model.ether[0]}
	var matches: bool = live == modeled and live.survives == expected_alive
	var row := {"finding": id, "edition": profile.id, "case": variant, "expected_survival": expected_alive,
		"live": live, "model": modeled, "matches": matches, "blind": model.get("blind", -1), "limit": model.get("limit", -1), "crowding": ELCombatBrain.last_crowding.duplicate()}
	audit_rows.append(row)
	print("AUDIT ", JSON.stringify(row))
	if not matches: audit_differences += 1
	if row.blind != 0 or row.limit != 0 or not row.crowding.is_empty(): audit_errors += 1

func _regeneration(packed: bool) -> void:
	var hand: Array = ["SLRP", "SLRP", "PRFY", "PRFY", "CLIG"] if packed else ["SLRP", "SLRP", "PRFY", "CLIG"]
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": hand}, {"health": 20, "mana": 50}], "creatures": [{"card": "TIWR", "owner": 0}]})
	if d == null:
		audit_errors += 1
		return
	if packed:
		if not d.cast(0, 2) or not d.cast(0, 2):
			audit_errors += 1
			return
	var start := d.search_copy()
	var remaining: Array = d.heroes[0].hand.duplicate()
	var moves: Array = []
	for i in remaining.size():
		var card: String = remaining[i]
		var choice := int(d.creatures[2].enchantments[0].id) if card == "PRFY" else -1
		if not d.cast(0, 2, choice):
			audit_errors += 1
			return
		moves.append([3, i, 0, ELCombatBrain._code(profile, "SLRP") if card == "PRFY" else 0])
	var model := ELCombatBrain.fight(_context(0), start, 4, moves)
	_record("DUEL-007", "remove both packed copies" if packed else "cast two copies and remove one", d, model, not packed, 2)

func _quick_fix_guard() -> void:
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["QKFX", "LFGR", "PRFY"], "grave": ["GBAT"]}, {"health": 20, "mana": 50}], "creatures": []})
	if d == null or not d.cast(0, 0, 0) or not d.cast(0, 2):
		audit_errors += 1
		return
	var start := d.search_copy()
	var quick_fix := int(d.creatures[2].enchantments[0].id)
	if not d.cast(0, 2, quick_fix):
		audit_errors += 1
		return
	var model := ELCombatBrain.fight(_context(0), start, 4, [[3, 0, 0, ELCombatBrain._code(profile, "QKFX")]])
	_record("DUEL-008", "dispel Quick Fix protected by Lifeguard (1.03 direct death)", d, model, false, 2)
