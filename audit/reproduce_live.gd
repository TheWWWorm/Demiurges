extends SceneTree
## Diagnostics for the findings in audit/README.md. Expected failures until fixed.
## godot --headless --path game --script ../audit/reproduce_live.gd -- \
##   [--el1=<folder>] [--el2=<folder>] [--output=<json path>] [--only=DUEL-001]

const Fixtures := preload("res://../tools/duel_fixtures.gd")
var observations: Array = []
var differences := 0
var setup_errors := 0

func _arg(key: String) -> String:
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with("--" + key + "="): return value.substr(key.length() + 3)
	return ""

func _wanted(id: String) -> bool:
	return _arg("only").is_empty() or _arg("only") == id

func _record(id: String, edition: String, variant: String, expected: Dictionary, actual: Dictionary) -> void:
	var matches := expected == actual
	var row := {"finding": id, "edition": edition, "case": variant, "expected": expected, "actual": actual, "matches": matches}
	observations.append(row)
	print("AUDIT ", JSON.stringify(row))
	if not matches: differences += 1

func _fixture(profile: ELProfile, spec: Dictionary) -> ELDuel:
	var d := Fixtures.build(profile, spec)
	if d == null:
		setup_errors += 1
		push_error("Audit fixture could not be restored for " + profile.id)
	return d

func _heroes(hand: Array = []) -> Array:
	return [{"health": 20, "maximum": 30, "mana": 50, "channels": 3, "hand": hand, "skills": {}, "spec": "NONE", "luck": 0, "suppression": 0},
		{"health": 20, "maximum": 30, "mana": 50, "channels": 3, "hand": [], "skills": {}, "spec": "NONE", "luck": 0, "suppression": 0}]

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else {}
	if paths is not Dictionary: paths = {}
	var profiles := {}
	for edition: String in ["el1", "el2"]:
		var folder := _arg(edition)
		if folder.is_empty(): folder = str(paths.get(edition, ""))
		var profile := ELProfile.new()
		if folder.is_empty() or not profile.mount(edition, folder):
			printerr("Missing game data for ", edition, "; pass --", edition, "=<folder>")
			setup_errors += 1
			continue
		profiles[edition] = profile
		if _wanted("DUEL-001"): _quick_fix(profile)
		if _wanted("DUEL-002"): _payment_target(profile)
		if _wanted("DUEL-003") and edition == "el1": _dead_reactions(profile)
		if _wanted("DUEL-004"): _death_latch(profile)
		if _wanted("DUEL-005"): _bless_mastery(profile)
		if _wanted("DUEL-006") and edition == "el1": _ether_trade(profile)
		if _wanted("DUEL-010") and edition == "el2": _lifeguard_mecho(profile)
	if _wanted("DUEL-009") and profiles.has("el1") and profiles.has("el2"):
		_balance_defence(profiles.el1, profiles.el2)
	var result := {"observations": observations, "differences": differences, "setup_errors": setup_errors}
	if not _arg("output").is_empty():
		var file := FileAccess.open(_arg("output"), FileAccess.WRITE)
		if file == null: setup_errors += 1
		else: file.store_string(JSON.stringify(result, "\t") + "\n")
	print("AUDIT LIVE: ", observations.size(), " cases, ", differences, " differences, ", setup_errors, " setup errors")
	quit(2 if setup_errors > 0 else (1 if differences > 0 else 0))

func _quick_fix(profile: ELProfile) -> void:
	var heroes := _heroes(["QKFX", "UNSM"])
	heroes[0].grave = ["GBAT"]
	var d := _fixture(profile, {"heroes": heroes, "creatures": []})
	if d == null: return
	var raised := d.cast(0, 0, 0)
	var returned := d.cast(0, 2)
	_record("DUEL-001", profile.id, "Quick Fix then Unsummon", {"casts": [true, true], "hand": ["GBAT", "QKFX"]}, {"casts": [raised, returned], "hand": d.heroes[0].hand.duplicate()})

func _payment_target(profile: ELProfile) -> void:
	for card: String in ["CANV", "CNBL", "CLON"]:
		var heroes := _heroes([card])
		heroes[0].enchantments = ["MNTH"]
		var d := _fixture(profile, {"heroes": heroes, "creatures": [{"card": "TIWR", "owner": 0, "enchantments": ["REDR"]}]})
		if d == null: return
		var ok := d.cast(0, 2)
		var expected := {"accepted": true, "health": [22, 18] if card == "CANV" else ([22, 20] if card == "CNBL" else [20, 20]), "own_creatures": 1 if card == "CLON" else 0}
		_record("DUEL-002", profile.id, card + " target dies during payment", expected,
			{"accepted": ok, "health": [d.heroes[0].health, d.heroes[1].health], "own_creatures": d.army(0).size()})

func _dead_reactions(profile: ELProfile) -> void:
	for copies in [1, 2]:
		var heroes := _heroes()
		heroes[0].health = 3
		heroes[0].mana = 5
		heroes[0].enchantments = ["MNBN", "ETCH"] if copies == 1 else ["MNBN", "MNBN", "ETCH"]
		heroes[1].health = 7
		var d := _fixture(profile, {"heroes": heroes, "creatures": []})
		if d == null: return
		var ok := d.end_phase()
		_record("DUEL-003", profile.id, str(copies) + " Mana Burns", {"ended": true, "health": [0, 2], "winner": 1}, {"ended": ok, "health": [d.heroes[0].health, d.heroes[1].health], "winner": d.winner})

func _death_latch(profile: ELProfile) -> void:
	for initial_health in [1, 2, 3]:
		var heroes := _heroes()
		heroes[0].health = initial_health
		heroes[0].enchantments = ["SPWB", "SFGS"]
		var d := _fixture(profile, {"heroes": heroes, "creatures": [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "GBAT", "owner": 1}]})
		if d == null: return
		var ok := d.end_phase()
		_record("DUEL-004", profile.id, "gas and web at " + str(initial_health) + " health", {"ended": true, "finished": initial_health == 1, "winner": 1 if initial_health == 1 else -1},
			{"ended": ok, "finished": d.phase == ELDuel.Phase.FINISHED, "winner": d.winner})

func _bless_mastery(profile: ELProfile) -> void:
	var heroes := _heroes()
	heroes[0].spec = "GBLP"
	heroes[0].spec_level = 20
	var d := _fixture(profile, {"rng": 212, "heroes": heroes, "creatures": [{"card": "TIWR", "owner": 1}]})
	if d == null: return
	var artifact := ""
	for key: String in profile.table("Artefacts"):
		if profile.table("Artefacts")[key].get("SpellType") == "WNBL": artifact = key
	d.heroes[0].artifacts = [{"name": artifact, "spell": "WNBL", "charges": 1, "ready_round": 0}]
	var used := d.use_artifact(0, 0, 2)
	var ended := d.end_phase()
	_record("DUEL-005", profile.id, "Scroll of Blessing with successful GBLP roll", {"used": true, "ended": true, "stats": [6, 6]}, {"used": used, "ended": ended, "stats": [d.creatures[2].power, d.creatures[2].toughness]})

func _ether_trade(profile: ELProfile) -> void:
	for spec: String in ["MSEN", "ETEN"]:
		var heroes := _heroes(["ETTD"])
		heroes[1].spec = spec
		heroes[1].spec_level = 20
		heroes[1].luck = 3
		var d := _fixture(profile, {"rng": 212, "heroes": heroes, "creatures": [{"card": "KBWR", "owner": 0}, {"card": "GROG", "owner": 1}]})
		if d == null: return
		d._enchant("STRG", 1, 3, ELCatalog.rule(profile, "STRG"))
		var ok := d.cast(0, 2, int(d.creatures[3].enchantments[0].id))
		_record("DUEL-006", profile.id, "Ether Trade against " + spec, {"accepted": true, "enchantments": 1 if spec == "MSEN" else 0, "hand": [] if spec == "MSEN" else ["STRG"]},
			{"accepted": ok, "enchantments": d.creatures[3].enchantments.size(), "hand": d.heroes[1].hand.duplicate()})

func _balance_defence(first: ELProfile, second: ELProfile) -> void:
	if not ELSecondBalance.apply(first, second, true):
		setup_errors += 1
		return
	for profile: ELProfile in [second, first]:
		var heroes := _heroes()
		heroes[1].hand = ["CMBN"]
		var d := _fixture(profile, {"phase": "defence", "attacker": 0, "attacks": [2], "heroes": heroes, "creatures": [{"card": "TIWR", "owner": 0}]})
		if d == null: continue
		var ok := d.cast(0)
		_record("DUEL-009", profile.id, "Self-Sacrifice in defence with second-game rules", {"second_rules": true, "accepted": true}, {"second_rules": d.second_rules("CMBN"), "accepted": ok})
	ELSecondBalance.apply(first, null, false)

func _lifeguard_mecho(profile: ELProfile) -> void:
	for card: String in ["BRMC", "MAHO", "MYHO", "GBAT"]:
		var d := _fixture(profile, {"heroes": _heroes(), "creatures": [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1},
			{"card": "GBAT", "owner": 1, "enchantments": ["LFGR"], "caster": 0}, {"card": card, "owner": 0}]})
		if d == null: return
		if card == "GBAT":
			d._enchant("SGHT", 0, 5, ELCatalog.rule(profile, "SGHT"))
			d._enchant("LSST", 0, 4, ELCatalog.rule(profile, "LSST"))
		var ok := d.toggle_attack(5) and d.end_phase() and d.assign_block(4, 5) and d.end_phase()
		var expected := {"commands": true, "bat_survives": true, "attacker_survives": false}
		var actual := {"commands": ok, "bat_survives": d.creatures.has(4), "attacker_survives": d.creatures.has(5)}
		if card == "GBAT":
			expected.stats = [6, 5]
			actual.stats = [d.creatures[4].power, d.creatures[4].toughness] if d.creatures.has(4) else []
		_record("DUEL-010", profile.id, "Lifeguard absorbs " + ("SGHT" if card == "GBAT" else card) + " hit", expected, actual)
