extends "res://../tools/duel_rules_check.gd"
## Focused regressions for the audited native representation and resolvers.
## godot --headless --path game --script res://../tools/audit_native_check.gd
var assertions := 0
var failures: Array[String] = []

func _expect(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(profile.id + ": " + label)
		push_error(failures.back())

func _initialize() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	for edition: String in ["el1", "el2"]:
		profile = ELProfile.new()
		assert(profile.mount(edition, str(paths[edition])))
		_copies()
		_forests()
		_self_trade()
		_unequal()
		_payment()
		_swapped()
		_tick()
		_caster()
		_attraction()
		_capacity()
		_abi_limits()
		_hero_boundaries()
		_approved_resonance()
		_approved_blessing()
		if edition == "el2": _approved_beacon()
		_guarded()
		_book()
		_splash()
	print("AUDIT_NATIVE ", assertions, " checks, ", failures.size(), " failures")
	if not failures.is_empty(): print(JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)

func _base(hand: Array, worn: Array = []) -> ELDuel:
	return Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 100, "hand": hand}, {"health": 20, "mana": 100}], "creatures": [{"card": "GROG", "owner": 0, "enchantments": worn}, {"card": "GROG", "owner": 1}]})

func _model(d: ELDuel, start: ELDuel, moves: Array, name: String) -> Dictionary:
	var model := ELCombatBrain.fight(_context(start.active_side()), start, 4, moves)
	_expect(not model.is_empty(), name + " supplies model result")
	if model.is_empty(): return {}
	_expect(int(model.limit) == 0, name + " modeled completely")
	_expect(int(model.played) == moves.size(), name + " executes all commands")
	var differences := _compare(d, model, _board(start), true)
	_expect(differences.is_empty(), name + ": " + str(differences))
	return model

func _copies() -> void:
	for card: String in ["IMMB", "CLFR", "SLRP"]:
		for packed in [false, true]:
			for remove_count in [1, 2]:
				var d := _base([card, card, "PRFY", "PRFY", "CLIG"])
				var start := d.search_copy()
				var moves: Array = [[3, 0, 0, 0], [3, 1, 0, 0]]
				assert(d.cast(0, 2) and d.cast(0, 2))
				if packed:
					start = d.search_copy()
					moves.clear()
				for i in remove_count:
					var token := ELCombatBrain.enchantment_name(d, 2, d.creatures[2].enchantments[0])
					assert(d.cast(0, 2, int(d.creatures[2].enchantments[0].id)))
					moves.append([3, i if packed else i + 2, 0, token])
				if card == "SLRP":
					assert(d.cast(d.heroes[0].hand.find("CLIG"), 2))
					moves.append([3, 2 if packed else 4, 0, 0])
				else:
					for i in 3:
						assert(d.end_phase())
						moves.append([0, 0, 0, 0])
				_model(d, start, moves, "duplicate " + card + " packed=" + str(packed) + " removals=" + str(remove_count))
	for remove_count in [1, 2]:
		var d := _base(["HAST", "HAST", "PRFY", "PRFY"])
		assert(d.cast(0) and d.cast(0))
		var start := d.search_copy()
		var moves: Array = []
		for i in remove_count:
			var token := ELCombatBrain.enchantment_name(d, 0, d.heroes[0].enchantments[0])
			assert(d.cast(0, 0, int(d.heroes[0].enchantments[0].id)))
			moves.append([3, i, -1, token])
		assert(d.toggle_attack(2) and d.end_phase() and d.end_phase())
		moves.append_array([[1, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]])
		_model(d, start, moves, "HAST copies " + str(remove_count))

func _forests() -> void:
	var d := _base(["DNFR", "ANFR", "PRFY", "PRFY"])
	assert(d.cast(0) and d.cast(0))
	var start := d.search_copy()
	var first := ELCombatBrain.enchantment_name(d, 0, d.heroes[0].enchantments[0])
	var second := ELCombatBrain.enchantment_name(d, 0, d.heroes[0].enchantments[1])
	_expect(first != second, "different forests retain separate identity")
	var listed := _native_moves(d, 0, true)
	_expect(listed.has([3, 0, -1, first]) and listed.has([3, 0, -1, second]), "both forests can be selected")
	assert(d.cast(0, 0, int(d.heroes[0].enchantments[1].id)))
	assert(d.cast(0, 0, int(d.heroes[0].enchantments[0].id)))
	_model(d, start, [[3, 0, -1, second], [3, 1, -1, first]], "forest instances")

func _self_trade() -> void:
	var d := _base(["TRAD"])
	var start := d.search_copy()
	_expect(_native_moves(d, 0, true).has([3, 0, 0, 0]), "self Trade appears in complete move list")
	assert(d.cast(0, 2, 2))
	_model(d, start, [[3, 0, 0, 0]], "self Trade")

func _unequal() -> void:
	for card: String in ["PSBR", "SHFR"]:
		var d := _base([card, card, "PRFY", "PRFY"])
		assert(d.cast(0, 2, -1, 1) and d.cast(0, 2, -1, 5))
		var start := d.search_copy()
		var first := ELCombatBrain.enchantment_name(d, 2, d.creatures[2].enchantments[0])
		var second := ELCombatBrain.enchantment_name(d, 2, d.creatures[2].enchantments[1])
		var listed := _native_moves(d, 0, true)
		_expect(listed.has([3, 0, 0, first]) and listed.has([3, 0, 0, second]), card + " both unequal copies selectable")
		_expect(ELCombatBrain.enchantment_named(d, 2, second) == int(d.creatures[2].enchantments[1].id), card + " exact move decoding")
		assert(d.cast(0, 2, int(d.creatures[2].enchantments[1].id)))
		_model(d, start, [[3, 0, 0, second]], card + " remove larger copy")
		assert(d.cast(0, 2, int(d.creatures[2].enchantments[0].id)))
		_model(d, start, [[3, 0, 0, second], [3, 1, 0, first]], card + " remove both unequal copies")

func _payment() -> void:
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["WNFL"], "enchantments": ["MNTH"]}, {"health": 20, "mana": 50}], "creatures": [{"card": "STRT", "owner": 0, "enchantments": ["REDR"]}]})
	var start := d.search_copy()
	assert(d.cast(0, -1, -1, 5))
	_model(d, start, [[3, 0, -99, 5]], "separate base/X payments")

func _swapped() -> void:
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["WEAK"]}, {"health": 20, "mana": 50}], "creatures": [{"card": "STRT", "owner": 1, "enchantments": ["DELS"]}]})
	var start := d.search_copy()
	assert(d.cast(0, 2))
	_model(d, start, [[3, 0, 0, 0]], "Delusion zero toughness")

func _tick() -> void:
	for ordered: Array in [["ETCH", "WETX"], ["WETX", "ETCH"]]:
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50}, {"health": 20, "mana": 50, "enchantments": ordered}], "creatures": []})
		var start := d.search_copy()
		assert(d.end_phase())
		_model(d, start, [[0, 0, 0, 0]], "tick registration order " + str(ordered))

func _caster() -> void:
	if profile.id != "el1": return
	var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["ENVM", "PRFY"], "spec": "ETEN", "spec_level": 20, "luck": 3}, {"health": 20, "mana": 50}], "creatures": []})
	d.expected_specs = true
	d.fair_specs = true
	assert(d.cast(0, 0))
	var start := d.search_copy()
	var token := ELCombatBrain.enchantment_name(d, 0, d.heroes[0].enchantments[0])
	assert(d.cast(0, 0, int(d.heroes[0].enchantments[0].id)))
	_model(d, start, [[3, 0, -1, token]], "self-cast ENVM caster retention")

func _attraction() -> void:
	var d := _base(["PRFY"])
	d._enchant("TRLB", 0, 0, ELCatalog.rule(profile, "TRLB"))
	var start := d.search_copy()
	var token := ELCombatBrain.enchantment_name(d, 0, d.heroes[0].enchantments[0])
	assert(d.cast(0, 0, int(d.heroes[0].enchantments[0].id)))
	_model(d, start, [[3, 0, -1, token]], "TRLB removal snapshot")

func _capacity() -> void:
	var worn: Array = []
	for i in 48: worn.append("STRG")
	var d := _base(["STRG", "CLSN"], worn)
	var model := ELCombatBrain.fight(_context(0), d, 4, [[3, 0, 0, 0], [3, 1, -99, 0]])
	_expect(not model.is_empty() and int(model.limit) == 1, "dynamic enchantment overflow explicitly incomplete")
	var too_many := _base([], worn + ["STRG"])
	var proof := ELCombatBrain.prove(_context(0), too_many, 1, 1000)
	_expect(proof.get("incomplete", false) and proof.get("status", "") == "unsupported" and int(proof.get("turns", 0)) == 0, "overflow cannot produce an exact proof")

func _guarded() -> void:
	if profile.id != "el2": return
	for card: String in ["ANHL", "FRNT"]:
		var d := _base([card], ["LFGR"])
		var start := d.search_copy()
		assert(d.cast(0))
		_model(d, start, [[3, 0, -99, 0]], card + " preserves guarded creature")

func _book() -> void:
	if profile.id != "el2": return
	var d := Fixtures.build(profile, {"fixed": false, "rng": 212, "heroes": [{"health": 20, "mana": 30}, {"health": 20, "mana": 30, "hand": ["GROG", "GROG"]}], "creatures": [{"card": "GBGN", "owner": 0}]})
	for side in 2:
		d.heroes[side].deck = ["ZAPP"]
		d.heroes[side].spell_uses = [0]
	d._refresh_armies()
	var start := d.search_copy()
	assert(d.toggle_attack(2) and d.end_phase() and d.end_phase())
	_model(d, start, [[1, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]], "exhausted charged book and free discard")

func _splash() -> void:
	if profile.id != "el2": return
	var d := _base(["RDCL"])
	var start := d.search_copy()
	_expect(_native_moves(d, 0, true).has([3, 0, 1, 0]), "RDCL hand card target is listed")
	assert(d.cast(0, 3))
	_model(d, start, [[3, 0, 1, 0]], "RDCL primary and splash targets")

func _abi_limits() -> void:
	var d := _base([])
	ELCombatBrain.fight(_context(0), d, 4)
	var legacy := ELCombatBrain.last_packed.duplicate()
	legacy.encode_s32(0, ELCombatBrain.VERSION - 1)
	var rejected: PackedByteArray = ClassDB.class_call_static(&"ELNativeDuelBrain", &"search", legacy)
	_expect(rejected.to_int32_array() == PackedInt32Array([0, 0, 0, 0, 0]), "stale ABI returns unsupported response without result")
	for i in ELCombatBrain.MAX_HERO_ENCH + 1:
		d._enchant("ENVM", 0, 0, ELCatalog.rule(profile, "ENVM"))
	var report := ELCombatBrain.fight(_context(0), d, 4)
	_expect(not report.is_empty() and int(report.limit) == 1, "hero instance capacity marks replay incomplete")
	_expect(ELCombatBrain.last_crowding.has("hero_enchantments"), "hero overflow has named fallback reason")
	var proof := ELCombatBrain.prove(_context(0), d, 1, 1000)
	_expect(proof.get("incomplete", false) and proof.get("status", "") == "unsupported", "hero overflow cannot claim exact proof")
	d = _base([])
	d.next_enchantment = ELCombatBrain.ENCH_TOKEN
	report = ELCombatBrain.fight(_context(0), d, 4)
	_expect(not report.is_empty() and int(report.limit) == 1 and ELCombatBrain.last_crowding.has("enchantment_ids"), "instance token exhaustion is explicit")

func _hero_boundaries() -> void:
	for charms: Array in [[], ["FDBK"], ["ETCH"], ["FDBK", "ETCH"]]:
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "spec": "ATMF", "spec_level": 20, "luck": 3, "hand": ["ZAPP", "ZAPP"], "enchantments": charms}, {"health": 20, "mana": 50}], "creatures": [{"card": "TIWR", "owner": 0, "enchantments": ["REDR"] if charms.is_empty() else []}]})
		d.expected_specs = true
		d.fair_specs = true
		var start := d.search_copy()
		assert(d.cast(0, 0) and d.cast(0, 0))
		_model(d, start, [[3, 0, -1, 0], [3, 1, -1, 0]], "bounded hero reactions " + str(charms))
	var fatal := Fixtures.build(profile, {"heroes": [{"health": 1, "mana": 0, "enchantments": ["SPWB", "SFGS"]}, {"health": 20, "mana": 0}], "creatures": [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "GBAT", "owner": 1}]})
	var before := fatal.search_copy()
	assert(fatal.end_phase())
	_model(fatal, before, [[0, 0, 0, 0]], "fatal gas followed by healing")
	_expect(fatal.phase == ELDuel.Phase.FINISHED and fatal.heroes[0].get("fallen", false), "healing preserves fatal decision")
	for charm: String in (["ENBR", "LFGR", "ETCH"] if profile.id == "el2" else ["ETCH"]):
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 0}, {"health": 20, "maximum": 20, "mana": 50, "channels": 20, "hand": ["ZAPP"], "enchantments": [charm]}], "creatures": [{"card": "TIWR", "owner": 1, "enchantments": ["REDR"]}]})
		d.heroes[1].turns = 12
		d.heroes[1].level = 1
		var start := d.search_copy()
		assert(d.end_phase())
		_model(d, start, [[0, 0, 0, 0]], "raw disturbance through " + charm)

func _approved_resonance() -> void:
	var second := profile.id == "el2"
	var cases: Array = [
		{"name": "actual overkill", "hp": 2, "damage": 5, "charms": ["ETCH"], "health": [16 if second else 18, 0]},
		{"name": "two Resonance copies", "damage": 3, "charms": ["ETCH", "ETCH"], "health": [14, 17]},
		{"name": "Feedback plus Resonance", "damage": 3, "charms": ["FDBK", "ETCH"], "health": [17, 20]},
		{"name": "Lunar Rod plus Resonance", "damage": 3, "charms": ["LNRD", "ETCH"], "health": [17, 20]},
		{"name": "two redirects plus Resonance", "damage": 3, "charms": ["FDBK", "LNRD", "ETCH"], "health": [14, 20]},
		{"name": "redirected secondary does not resonate", "damage": 3, "charms": ["FDBK", "ETCH"], "own": ["ETCH"], "health": [17, 20]},
		{"name": "creature Redirect plus Resonance", "damage": 1, "charms": ["ETCH"], "redirect": true, "health": [20, 20], "wounds": 1}
	]
	if second:
		cases.append_array([
			{"name": "barrier fully prevents Resonance", "damage": 2, "charms": ["ENBR", "ETCH"], "health": [20, 20]},
			{"name": "barrier reduces Resonance", "damage": 5, "charms": ["ENBR", "ETCH"], "health": [16, 18]},
			{"name": "barrier before Feedback", "damage": 4, "charms": ["ENBR", "FDBK", "ETCH"], "health": [19, 20]},
			{"name": "barrier before Redirect", "damage": 4, "charms": ["ENBR", "ETCH"], "redirect": true, "health": [20, 20], "wounds": 1},
			{"name": "Lifeguard before Feedback", "damage": 4, "charms": ["LFGR", "FDBK", "ETCH"], "health": [20, 20], "guard": 0},
			{"name": "Lifeguard before Redirect", "damage": 4, "charms": ["LFGR", "ETCH"], "redirect": true, "health": [20, 20], "wounds": 0, "guard": 0},
			{"name": "full barrier preserves Lifeguard", "damage": 2, "charms": ["ENBR", "LFGR", "FDBK", "ETCH"], "redirect": true, "health": [20, 20], "wounds": 0, "guard": 1}
		])
	for case: Dictionary in cases:
		var units: Array = [{"card": "TIWR", "owner": 1, "enchantments": ["REDR"]}] if case.get("redirect", false) else []
		var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "hand": ["COMT"], "enchantments": case.get("own", [])}, {"health": case.get("hp", 20), "mana": 50, "enchantments": case.charms}], "creatures": units})
		var start := d.search_copy()
		assert(d.cast(0, 1, -1, int(case.damage)))
		var label: String = "approved " + case.name
		_model(d, start, [[3, 0, -2, int(case.damage)]], label)
		_expect([int(d.heroes[0].health), int(d.heroes[1].health)] == case.health, label + " expected health")
		if case.has("wounds"): _expect(d.creatures.has(2) and d.creatures[2].damage == case.wounds, label + " expected redirect wounds")
		if case.has("guard"): _expect(d._enchantment_count(1, "LFGR") == case.guard, label + " expected guard consumption")
	# Energy Barrier protects magic, not the physical blow sent to a hero.
	if second:
		for charms: Array in [["ENBR", "ETCH"], ["ENBR", "FDBK", "ETCH"], ["ENBR", "LFGR", "ETCH"]]:
			var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50}, {"health": 20, "mana": 50, "enchantments": charms}], "creatures": [{"card": "GBAT", "owner": 0}]})
			var power := int(d.creatures[2].power)
			var start := d.search_copy()
			assert(d.toggle_attack(2) and d.end_phase() and d.end_phase())
			_model(d, start, [[1, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]], "approved combat barrier bypass " + str(charms))
			var expected := [20, 20] if charms.has("LFGR") else ([20 - power, 20] if charms.has("FDBK") else [20 - 2 * power, 20 - power])
			_expect([int(d.heroes[0].health), int(d.heroes[1].health)] == expected, "combat bypass has expected actual damage " + str(charms))

func _approved_blessing() -> void:
	for holder: int in [0, 1]:
		for specialist: int in [-1, 0, 1]:
			for packed: bool in [false, true]:
				var heroes: Array = [{"health": 20, "mana": 50, "hand": ["WNBL"]}, {"health": 20, "mana": 50}]
				if specialist >= 0: heroes[specialist].merge({"spec": "GBLP", "spec_level": 20, "luck": 0, "suppression": 0})
				var d := Fixtures.build(profile, {"heroes": heroes, "creatures": [{"card": "TIWR", "owner": holder}]})
				d.expected_specs = true
				d.fair_specs = true
				var start := d.search_copy()
				assert(d.cast(0, 2))
				var moves: Array = [[3, 0, 0, 0]]
				if packed:
					start = d.search_copy()
					moves.clear()
				for end in (2 if holder == 0 else 1):
					assert(d.end_phase())
					moves.append([0, 0, 0, 0])
				var label := "approved WNBL holder%d mastery%d packed=%s" % [holder, specialist, packed]
				_model(d, start, moves, label)
				_expect(d.creatures[2].enchantments.size() == (1 if specialist == 0 else 0), label + " only caster preserves")

func _approved_beacon() -> void:
	for warded: bool in [false, true]:
		for enemy_mana: int in ([50, 1] if warded else [50]):
			var d := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "enchantments": ["PRWR"] if warded else []}, {"health": 20, "mana": enemy_mana, "enchantments": ["PRWR", "PRWR"] if warded else []}], "creatures": [{"card": "OUS1", "owner": 0, "enchantments": ["PRGD"]}, {"card": "OUS2", "owner": 0, "enchantments": ["PRGD"]}, {"card": "OUS3", "owner": 1}, {"card": "OUS1", "owner": 1}, {"card": "OUD1", "owner": 1}, {"card": "STRT", "owner": 0}]})
			for id: int in [2, 3, 4, 6]:
				d.creatures[id].plane = true
				d._refresh_stats(d.creatures[id])
			var start := d.search_copy()
			assert(d.use_ability(2, "cruel", 7))
			_model(d, start, [[11, 0, 5, ELCombatBrain.PALE_KEYS.find("cruel") << 16]], "approved Beacon both armies warded=%s mana=%d" % [warded, enemy_mana])
			_expect(not d.in_plane(2) and not d.in_plane(3) and d.in_plane(4) == (warded and enemy_mana < 2), "Beacon follows both armies subject to wards")
			_expect(not d.in_plane(5) and d.in_plane(6), "Beacon leaves bright and other-race creatures unchanged")
	# A source that immediately dissipates again never starts a Beacon wave.
	var unstable := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 50, "channels": 3, "hand": ["WEAK", "PRGD", "OBLS", "ZAPP"]}, {"health": 20, "mana": 50}], "creatures": [{"card": "OUD1", "owner": 0}, {"card": "OUD2", "owner": 1}]})
	unstable.creatures[3].plane = true
	unstable._refresh_stats(unstable.creatures[3])
	assert(unstable.cast(0, 2) and unstable.cast(0, 2))
	assert(unstable.use_ability(2, "dissipate") and unstable.cast(0, 2))
	var start := unstable.search_copy()
	var accepted := unstable.use_ability(2, "fiendish")
	_expect(accepted, "unstable Beacon fiendish setup: " + unstable.error)
	if not accepted: return
	# Colour-stat awakening already belongs to the full live-state search.
	# Diagnostic mode4 bypasses that fallback and is not an exact proof here.
	_expect(ELCombatBrain.ask(_context(0), start, 1, 100, true, 8).is_empty(), "coloured Beacon source explicitly falls back to live-state search")
	_expect(unstable.in_plane(2) and unstable.in_plane(3), "a source still in the Plane does not propagate Beacon")
