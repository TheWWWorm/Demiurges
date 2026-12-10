extends "res://../tools/audit_native_lifecycle_check.gd"
## Approved existing rules: reuse lifecycle controls, add missing public
## command/native checks and complete control/turn lifecycles.
## godot --headless --path game --script res://../tools/audit_approved_retained_check.gd
## OST3's five existing native controls remain in audit_native_casting_check.gd.

func _initialize() -> void:
	call_deferred("_run_approved_retained")

func _run_approved_retained() -> void:
	_expect(ELCombatBrain.VERSION == 13 and ELCombatBrain.available and ClassDB.class_exists(&"ELNativeDuelBrain"), "ABI13 compiled engine is loaded")
	if not ELCombatBrain.available:
		quit(1)
		return
	ELCombatBrain.fight_blind = false
	ELCombatSearch.smart_engine_blind = false
	for edition: String in ["el1", "el2"]:
		profile = ELProfile.new()
		_expect(profile.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II")), "mount")
		_quick()
		_quick_death_return()
		_defence_translocation()
		_newest_grave()
		_forest_lifecycle()
		_water()
		_mother()
		_mother_control_lifecycle()
		_deferred_controls()
		if edition == "el1":
			_paid_enfeeblement_wake()
			_disease_control_roundtrip()
		else:
			_ritual_stasis_channel()
			_plane_guard_wave()
	_expect(native_cases > 0, "native cases executed")
	var result := {"suite": "audit_approved_retained", "abi": ELCombatBrain.VERSION, "checks": assertions, "native_cases": native_cases, "failures": failures, "results": records}
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func _quick_death_return() -> void:
	var d := _base(["QKFX", "RIFT"])
	d.heroes[0].grave = ["TIWR"]
	_cast(d, "QKFX", 0, 0)
	var start := d.search_copy()
	_cast(d, "RIFT", 2)
	_expect(d.creatures.is_empty() and d.heroes[0].hand == ["QKFX"] and d.heroes[0].grave == ["TIWR"], "QKFX destruction returns enchantment, complementing unsummon control")
	_model(d, start, [[3, 0, 0, 0]], "approved QKFX destruction return")

func _defence_translocation() -> void:
	var d := _base(["FOGG", "FOGG"], [{"card": "TIWR", "owner": 1}], "CEXC")
	d.heroes[0].luck = 3
	d.heroes[0].deck = ["STRT"]
	d.heroes[0].spell_uses = [1]
	d.setup.puzzle_fixed_hands = false
	d.expected_specs = true
	d.fair_specs = true
	d.attacker = 1
	d.phase = ELDuel.Phase.DEFENCE
	d.attacks = [2]
	var start := d.search_copy()
	_cast(d, "FOGG")
	_cast(d, "FOGG")
	_expect(d.heroes[0].hand == ["STRT"], "CEXC defence casts reach deterministic extra draw")
	_model(d, start, [[3, 0, -1, 0], [3, 1, -1, 0]], "approved CEXC defence draws")

func _newest_grave() -> void:
	var d := _base(["JRRG"])
	d.heroes[0].grave = ["GBAT", "TIWR"]
	var start := d.search_copy()
	_cast(d, "JRRG")
	_expect(d.heroes[0].hand == ["TIWR"] and d.heroes[0].grave == ["GBAT"], "JRRG returns newest creature and preserves older card")
	_model(d, start, [[3, 0, -1, 0]], "approved JRRG newest grave")

func _forest_lifecycle() -> void:
	for forest: String in ["DNFR", "DRFR", "ANFR"]:
		var d := _base(["STRG", "FAIL", "FAIL", "FAIL", "FAIL"], [{"card": "GBAT", "owner": 0}])
		d._enchant(forest, 1, 1, ELCatalog.rule(profile, forest))
		_cast(d, "STRG", 2)
		_expect(d.toggle_attack(2), forest + " strong attacker declares")
		var start := d.search_copy()
		var moves: Array = []
		var limit := d.forest_limit(forest)
		while int(d.creatures[2].power) > limit:
			_cast(d, "FAIL", 2)
			moves.append([3, moves.size(), 0, 0])
			_expect(d.attacks.has(2) == (int(d.creatures[2].power) > limit), forest + " declaration tracks active threshold")
		_expect(d.end_phase(), forest + " end withdrawn attack")
		moves.append([0, 0, 0, 0])
		_expect(d.attacker == 1 and d.heroes[1].health == 20 and not d.creatures[2].resting, forest + " withdrawn creature does not fight or rest")
		_model(d, start, moves, "approved continuous forest " + forest)

func _ritual_stasis_channel() -> void:
	var d := _base(["LSST"], [{"card": "ORSH", "owner": 0}, {"card": "TIWR", "owner": 1}])
	d.heroes[0].channels = 3
	d._enchant("STSI", 0, 0, ELCatalog.rule(profile, "STSI"))
	_cast(d, "LSST", 3)
	var e := _effect(d, 3, "LSST")
	var token := ELCombatBrain.enchantment_name(d, 3, e)
	var start := d.search_copy()
	_expect(d.use_ability(2, "orc_rite", 3, int(e.id)), "Orc Ritual accepted under Stasis")
	_expect(d.heroes[0].channels == 2 and _effect(d, 3, "LSST").is_empty(), "Orc Ritual pays channel and removes selected enchantment")
	_model(d, start, [[7, 0, 1, token]], "approved ORSH channel under STSI")

func _paid_enfeeblement_wake() -> void:
	var d := _base(["ENFL"], [{"card": "TIWR", "owner": 0}])
	_expect(d.toggle_attack(2), "Enfeeblement attacker setup")
	_cast(d, "ENFL", 2)
	var start := d.search_copy()
	# Enfeeblement withdraws the declared attacker, and a rested creature cannot be sent again.
	_expect(d.creatures[2].resting and not d.attacks.has(2) and not d.toggle_attack(2), "Enfeeblement withdraws the attacker and denies a free wake")
	_expect(not _native_moves(start, 0, true).has([1, 0, 0, 0]), "native move list omits Enfeeblement free recall")
	var rejected := ELCombatBrain.fight(_context(0), start, 4, [[1, 0, 0, 0]])
	_expect(not rejected.is_empty(), "native Enfeeblement rejection result exists")
	if not rejected.is_empty():
		native_cases += 1
		_expect(int(rejected.get("limit", -1)) == 0 and int(rejected.played) == 0, "native Enfeeblement explicitly rejects free recall")
		var differences := _compare(d, rejected, _board(start), true)
		_expect(differences.is_empty(), "native rejected recall preserves state: " + str(differences))
		records.append({"edition": profile.id, "case": "approved ENFL free recall rejection", "played": rejected.played, "expected_played": 0, "limit": rejected.limit, "differences": differences})
	var mana := int(d.heroes[0].mana)
	_expect(d.use_ability(2, "wake") and d.heroes[0].mana == mana - 3 and not d.creatures[2].resting, "Enfeeblement wake costs three ether")
	_expect(not d.attacks.has(2) and d.end_phase(), "the woken creature stays out of the attack")
	_expect(d.attacker == 1 and d.heroes[1].health == 20, "the withdrawn attacker does not fight")
	_model(d, start, [[4, 0, 0, 0], [0, 0, 0, 0]], "approved ENFL paid wake of a withdrawn attacker")

func _plane_guard_wave() -> void:
	for plane: bool in [false, true]:
		var d := _base(["LFGR", "LGST"], [{"card": "SMFX", "owner": 0}])
		_cast(d, "LFGR", 2)
		if plane: _expect(d.plane_change(2, true), "Lifeguard Plane fixture")
		var start := d.search_copy()
		_cast(d, "LGST")
		_expect(d.creatures.has(2) and d.creatures[2].damage == 0 and d._enchantment_count(2, "LFGR") == int(plane), "Plane immunity preserves guard while bright control consumes it")
		_model(d, start, [[3, 0, -1, 0]], "approved Plane Lifeguard plane=" + str(plane))

func _disease_control_roundtrip() -> void:
	var d := _base(["FTDS", "CHCM", "RIFT"], [{"card": "TNSA", "owner": 1}])
	_cast(d, "FTDS")
	_cast(d, "CHCM", 2)
	_cast(d, "RIFT", 2)
	_expect(d.creatures.has(2) and d.creatures[2].regenerated, "friendly stolen creature regenerates under Fatal Disease")
	d._give_card(1, "PRFY")
	d._give_card(1, "RIFT")
	d.heroes[1].channels = 30
	var e := _effect(d, 2, "CHCM")
	var token := ELCombatBrain.enchantment_name(d, 2, e)
	var start := d.search_copy()
	_expect(d.end_phase(), "reach former owner's turn")
	_cast(d, "PRFY", 2, int(e.id))
	_expect(d.creatures[2].owner == 1 and d.regeneration_blocked(2), "restored enemy controller is diseased again")
	_cast(d, "RIFT", 2)
	_expect(not d.creatures.has(2), "restored enemy cannot regenerate")
	_model(d, start, [[0, 0, 0, 0], [3, 0, 0, token], [3, 1, 0, 0]], "approved FTDS control restoration")

func _mother_control_lifecycle() -> void:
	var d := _base(["TWST", "CHCM"], [{"card": "MOBE", "owner": 0}, {"card": "BEWR", "owner": 0}, {"card": "MOBE", "owner": 1}, {"card": "BEWR", "owner": 1}])
	d.heroes[0].channels = 50
	d.heroes[1].channels = 50
	d._give_card(1, "CHCM")
	d.attacker = 1
	_cast(d, "CHCM", 2)
	_expect(d.end_phase(), "Mother stolen before opponent's turn")
	var start := d.search_copy()
	var mother_slot := start.creatures.keys().find(2)
	var moved_bee_slot := start.creatures.keys().find(5)
	var attacking_bee_slot := start.creatures.keys().find(3)
	var living_mother_slot := start.creatures.keys().find(4)
	var moves: Array = [[3, 0, mother_slot, 0], [3, 1, moved_bee_slot, 0], [1, attacking_bee_slot, 0, 0], [0, 0, 0, 0], [7, living_mother_slot, -99, 0]]
	_cast(d, "TWST", 2)
	_expect(d.has_flag(5, "Berserk") and not d.has_flag(3, "Berserk"), "Mother death uses current controller, not original owner")
	_cast(d, "CHCM", 5)
	_expect(d.creatures[5].owner == 0 and d.has_flag(5, "Berserk"), "granted Bee keeps frenzy after controller changes")
	_expect(d.toggle_attack(3) and d.end_phase(), "reach defence for later Bee arrival")
	_expect(d.use_ability(4, "brood"), "later Bee arrives under frenzy owner during defence")
	_expect(d.has_flag(6, "Berserk"), "later matching Bee inherits active frenzy")
	_expect(d.end_phase(), "begin frenzy owner's next attack phase")
	moves.append([0, 0, 0, 0])
	_expect(d.attacks.has(6), "later Bee attacks during next eligible phase")
	_expect(d.end_phase() and d.end_phase(), "complete frenzy owner's next attack phase")
	moves.append_array([[0, 0, 0, 0], [0, 0, 0, 0]])
	_expect(not d.has_flag(5, "Berserk") and not d.has_flag(6, "Berserk"), "frenzy expiry removes all grants including moved Bee")
	_expect(d.attacks.is_empty() and d.end_phase(), "moved Bee has no forced attack after frenzy expires")
	moves.append([0, 0, 0, 0])
	_model(d, start, moves, "approved Mother control and next-phase lifecycle")
