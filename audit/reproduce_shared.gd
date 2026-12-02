extends "res://../audit/reproduce_live.gd"
## Shared hero-damage regressions, with EL2 expectations from final 1.03.

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else {}
	if paths is not Dictionary: paths = {}
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		var folder := _arg(edition)
		if folder.is_empty(): folder = str(paths.get(edition, ""))
		if folder.is_empty() or not profile.mount(edition, folder):
			printerr("Missing game data for ", edition)
			setup_errors += 1
			continue
		if _wanted("DUEL-011"): _reaction_order(profile)
		if _wanted("DUEL-012"): _backlash_kind(profile)
		if _wanted("DUEL-012"): _disturbance_kind(profile)
		if _wanted("DUEL-013"): _specialty_overkill(profile)
		if _wanted("DUEL-014") and edition == "el2": _payment_hand(profile)
		if _wanted("DUEL-015"): _elixir_phase(profile)
		if _wanted("DUEL-016") and edition == "el2": _presented_funding(profile)
		if _wanted("DUEL-017") and edition == "el2": _regeneration_order(profile)
		if _wanted("DUEL-018") and edition == "el2": _plain_script_mastery(profile)
		if _wanted("DUEL-019") and edition == "el2": _plain_script_target(profile)
		if _wanted("DUEL-003") and edition == "el2": _dead_reactions_103(profile)
	var result := {"observations": observations, "differences": differences, "setup_errors": setup_errors, "el2_reference": "final 1.03"}
	if not _arg("output").is_empty():
		var file := FileAccess.open(_arg("output"), FileAccess.WRITE)
		if file == null: setup_errors += 1
		else: file.store_string(JSON.stringify(result, "\t") + "\n")
	print("AUDIT SHARED: ", observations.size(), " cases, ", differences, " differences, ", setup_errors, " setup errors")
	quit(2 if setup_errors else (1 if differences else 0))

func _reaction_order(profile: ELProfile) -> void:
	for enchantment: String in ["REDR", "ETCH", "FDBK"]:
		if profile.id == "el2" and enchantment == "FDBK": continue
		var heroes := _heroes(["ZAPP"])
		heroes[0].spec = "ATMF"
		heroes[0].spec_level = 20
		heroes[0].luck = 3
		heroes[0].enchantments = [] if enchantment == "REDR" else [enchantment]
		var d := _fixture(profile, {"heroes": heroes, "rng": 212, "creatures": [{"card": "TIWR", "owner": 0, "enchantments": ["REDR"] if enchantment == "REDR" else []}]})
		if d == null: continue
		var accepted := d.cast(0, 0)
		var health: Array = [20, 20 if enchantment == "REDR" else (18 if profile.id == "el2" and enchantment == "ETCH" else 19)]
		_record("DUEL-011", profile.id, "ATMF + " + enchantment,
			{"accepted": true, "health": health, "tick_damage": 1 if enchantment == "REDR" else 0},
			{"accepted": accepted, "health": [d.heroes[0].health, d.heroes[1].health], "tick_damage": d.creatures[2].damage})

func _backlash_kind(profile: ELProfile) -> void:
	var cases: Array = ["none", "PALN"] if profile.id == "el1" else ["none", "PALN", "ENBR", "LFGR"]
	for enchantment: String in cases:
		var heroes := _heroes(["ZAPP"])
		heroes[0].spec = "WRBD"
		heroes[0].spec_level = 20
		heroes[0].luck = 3
		heroes[1].enchantments = [enchantment] if enchantment in ["ENBR", "LFGR"] else []
		var d := _fixture(profile, {"heroes": heroes, "rng": 212, "creatures": [{"card": "TIWR", "owner": 1, "enchantments": ["PALN"] if enchantment == "PALN" else []}]})
		if d == null: continue
		var accepted := d.cast(0, 0)
		_record("DUEL-012", profile.id, "WRBD against " + enchantment,
			{"accepted": true, "health": [19, 19], "tick_damage": 1, "guard_retained": enchantment == "LFGR"},
			{"accepted": accepted, "health": [d.heroes[0].health, d.heroes[1].health], "tick_damage": d.creatures[2].damage, "guard_retained": d._enchantment_count(1, "LFGR") > 0})

func _dead_reactions_103(profile: ELProfile) -> void:
	for copies in [1, 2]:
		var heroes := _heroes()
		heroes[0].health = 3
		heroes[0].mana = 5
		heroes[0].enchantments = ["MNBN", "ETCH"] if copies == 1 else ["MNBN", "MNBN", "ETCH"]
		heroes[1].health = 11
		var d := _fixture(profile, {"heroes": heroes, "creatures": []})
		if d == null: continue
		var accepted := d.end_phase()
		_record("DUEL-003", profile.id, str(copies) + " Mana Burns with final 1.03 resonance",
			{"ended": true, "health": [0, 1], "winner": 1},
			{"ended": accepted, "health": [d.heroes[0].health, d.heroes[1].health], "winner": d.winner})

func _disturbance_kind(profile: ELProfile) -> void:
	for enchantment: String in (["none", "REDR"] if profile.id == "el1" else ["none", "REDR", "ENBR", "LFGR"]):
		var heroes := _heroes()
		heroes[1].level = 1
		heroes[1].turns = 12
		heroes[1].enchantments = [enchantment] if enchantment in ["ENBR", "LFGR"] else []
		var d := _fixture(profile, {"heroes": heroes, "creatures": [{"card": "TIWR", "owner": 1, "enchantments": ["REDR"] if enchantment == "REDR" else []}]})
		if d == null: continue
		var accepted := d.end_phase()
		_record("DUEL-012", profile.id, "ether disturbance against " + enchantment,
			{"ended": true, "health": [20, 19], "tick_damage": 0, "guard_retained": enchantment == "LFGR"},
			{"ended": accepted, "health": [d.heroes[0].health, d.heroes[1].health], "tick_damage": d.creatures[2].damage, "guard_retained": d._enchantment_count(1, "LFGR") > 0})

func _specialty_overkill(profile: ELProfile) -> void:
	for item: Array in [["RBTD", "GBAT"], ["BFGL", "FMFI"], ["GTRL", "GRTN"]]:
		var heroes := _heroes()
		heroes[0].spec = item[0]
		heroes[0].spec_level = 20
		heroes[0].luck = 3
		heroes[1].health = 1
		var d := _fixture(profile, {"heroes": heroes, "rng": 212, "creatures": [{"card": item[1], "owner": 0}]})
		if d == null: continue
		var declared := d.attacks.has(2) or d.toggle_attack(2)
		var attacking := d.end_phase()
		var defending := d.end_phase() if d.phase == ELDuel.Phase.DEFENCE else false
		_record("DUEL-013", profile.id, str(item[0]) + " against 1 health",
			{"commands": [true, true, true], "attacker_health": 21},
			{"commands": [declared, attacking, defending], "attacker_health": d.heroes[0].health})

func _payment_hand(profile: ELProfile) -> void:
	for reverse in [false, true]:
		var heroes := _heroes(["STRT", "ZAPP"] if not reverse else ["ZAPP", "STRT"])
		heroes[0].enchantments = ["MNTH"]
		var d := _fixture(profile, {"heroes": heroes, "rng": 212, "creatures": [{"card": "WKHR", "owner": 0, "damage": 8, "enchantments": ["REDR"]}, {"card": "BATT", "owner": 1}]})
		if d == null: continue
		var accepted := d.cast(0 if reverse else 1, 1)
		_record("DUEL-014", profile.id, "Zap at hand index " + ("0" if reverse else "1"),
			{"accepted": true, "hand": [], "foe_health": 19},
			{"accepted": accepted, "hand": d.heroes[0].hand.duplicate(), "foe_health": d.heroes[1].health})

func _elixir_phase(profile: ELProfile) -> void:
	for phase_name: String in ["attack", "defence"]:
		var side := 0 if phase_name == "attack" else 1
		var heroes := _heroes()
		heroes[side].hand = ["FOGG"]
		heroes[side].deck = ["STRT"]
		heroes[side].spell_uses = [-1] if profile.id == "el1" else [1]
		heroes[side].drawn = []
		heroes[side].spec = "CEXC"
		heroes[side].spec_level = 20
		heroes[side].luck = 3
		var d := _fixture(profile, {"fixed": false, "phase": phase_name, "rng": 212, "heroes": heroes, "creatures": []})
		if d == null: continue
		var accepted := d.cast(0)
		_record("DUEL-015", profile.id, "CEXC Fog in " + phase_name,
			{"accepted": true, "hand": ["STRT"] if phase_name == "attack" else []},
			{"accepted": accepted, "hand": d.heroes[side].hand.duplicate()})

func _presented_funding(profile: ELProfile) -> void:
	for ward: String in ["none", "LSWR", "STSI"]:
		var heroes := _heroes()
		heroes[0].mana = 5
		heroes[0].enchantments = [] if ward == "none" else [ward]
		var d := _fixture(profile, {"heroes": heroes, "creatures": []})
		if d == null: continue
		var accepted := d.cast_free(0, "ZAPP", [1], true)
		_record("DUEL-016", profile.id, "scripted presented Zap with " + ward,
			{"accepted": true, "ether": 5 if ward == "none" else (3 if ward == "LSWR" else 4)},
			{"accepted": accepted, "ether": d.heroes[0].mana})

func _regeneration_order(profile: ELProfile) -> void:
	var heroes := _heroes(["OEXC", "ZAPP"])
	heroes[1].maximum = 20
	heroes[1].skills = {"REGN": 2}
	heroes[1].enchantments = ["PRWR", "SPWB"]
	var d := _fixture(profile, {"heroes": heroes, "creatures": [{"card": "TIWR", "owner": 1}, {"card": "STRT", "owner": 1}]})
	if d == null: return
	d._summon(0, "SMFX")
	var commands: Array = [d.cast(0)]
	commands.append(d.use_ability(0, d.abilities(0)[0].key, 4, 2))
	commands.append(d.cast(0, 3))
	if not commands.all(func(ok: bool) -> bool: return ok) or d.heroes[1].health != 20 or not d.in_plane(2):
		setup_errors += 1
		return
	commands.append(d.end_phase())
	_record("DUEL-017", profile.id, "Aspect Ward return before Regeneration",
		{"commands": [true, true, true, true], "health": 20, "plane": false},
		{"commands": commands, "health": d.heroes[1].health, "plane": d.in_plane(2)})

func _plain_script_mastery(profile: ELProfile) -> void:
	var heroes := _heroes()
	heroes[0].deck = ["STRT"]
	heroes[0].spell_uses = [1]
	heroes[0].drawn = []
	heroes[0].spec = "CEXC"
	heroes[0].spec_level = 20
	heroes[0].luck = 3
	var d := _fixture(profile, {"fixed": false, "rng": 212, "heroes": heroes, "creatures": []})
	if d == null: return
	var accepted := d.cast_free(0, "ZAPP", [1], false)
	_record("DUEL-018", profile.id, "plain ExCastSpell with CEXC",
		{"accepted": true, "hand": ["STRT"]},
		{"accepted": accepted, "hand": d.heroes[0].hand.duplicate()})

func _plain_script_target(profile: ELProfile) -> void:
	for creature: String in ["BRMC", "BRMZ"]:
		var d := _fixture(profile, {"heroes": _heroes(), "creatures": [{"card": creature, "owner": 1}]})
		if d == null: continue
		var accepted := d.cast_free(0, "PALN", [2], false)
		_record("DUEL-019", profile.id, "plain Pain Link on " + creature,
			{"accepted": true, "enchantments": 1},
			{"accepted": accepted, "enchantments": d._enchantment_count(2, "PALN")})
