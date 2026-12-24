extends "res://../tools/duel_rules_check.gd"
## Independent lifecycle parity: ABI 13 must execute every command in C.
## godot --headless --path game --script res://../tools/audit_native_lifecycle_check.gd
## Optional: -- --group=retained|queens|horrors|mass|water|eternal|order|mother|quick
var assertions := 0
var failures: Array[String] = []
var native_cases := 0
var records: Array = []

func _expect(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append((profile.id if profile != null else "engine") + ": " + label)
		push_error(failures.back())

func _initialize() -> void:
	call_deferred("_run_lifecycle")

func _run_lifecycle() -> void:
	_expect(ELCombatBrain.VERSION == 13 and ELCombatBrain.available and ClassDB.class_exists(&"ELNativeDuelBrain"), "ABI13 compiled engine is loaded")
	if not ELCombatBrain.available:
		quit(1)
		return
	ELCombatBrain.fight_blind = false
	var group := _arg("group", "")
	for edition: String in ["el1", "el2"]:
		profile = ELProfile.new()
		_expect(profile.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II")), "mount")
		if group in ["", "retained"]: _retained()
		if group in ["", "queens"]: _queens()
		if group in ["", "horrors"]: _horrors()
		if group in ["", "mass"]: _mass()
		if group in ["", "mass"]: _mass_price()
		if group in ["", "water"]: _water()
		if group in ["", "eternal"] and edition == "el1": _eternal()
		if group in ["", "order"] and edition == "el2": _order()
		if group in ["", "mother"]: _mother()
		if group in ["", "quick"]: _quick()
		if group in ["", "controls"]:
			_deferred_controls()
			_hunger()
	_expect(native_cases > 0, "at least one native replay completed")
	print(JSON.stringify({"suite": "audit_native_lifecycle", "abi": ELCombatBrain.VERSION, "native_cases": native_cases, "checks": assertions, "failures": failures, "results": records}))
	quit(0 if failures.is_empty() else 1)

func _base(hand: Array = [], army: Array = [], spec := "NONE") -> ELDuel:
	var d := Fixtures.build(profile, {"rng": 212, "heroes": [
		{"health": 20, "maximum": 20, "mana": 200, "channels": 3, "hand": hand, "grave": [], "skills": {}, "spec": spec, "level": 20, "spec_level": 20, "luck": 0, "suppression": 0},
		{"health": 20, "maximum": 20, "mana": 200, "channels": 3, "hand": [], "grave": [], "skills": {}, "spec": "NONE", "luck": 0, "suppression": 0}], "creatures": army})
	d.setup.specs = true
	return d

func _cast(d: ELDuel, card: String, target := -1, choice := -1, amount := 0) -> bool:
	var index: int = d.heroes[d.active_side()].hand.find(card)
	var ok := index >= 0 and d.cast(index, target, choice, amount)
	_expect(ok, "public cast " + card + ": " + d.error)
	return ok

func _effect(d: ELDuel, target: int, card: String) -> Dictionary:
	for e: Dictionary in d.entity(target).get("enchantments", []):
		if e.card == card: return e
	return {}

func _model(d: ELDuel, start: ELDuel, moves: Array, name: String, expected_health: Array = []) -> Dictionary:
	var model := ELCombatBrain.fight(_context(0), start, 4, moves)
	_expect(not model.is_empty(), name + " supplies compiled result")
	if model.is_empty(): return {}
	native_cases += 1
	_expect(int(model.get("limit", -1)) == 0, name + " modeled completely")
	_expect(int(model.played) == moves.size(), name + " executes all " + str(moves.size()) + " commands")
	var differences := _compare(d, model, _board(start), true)
	_expect(differences.is_empty(), name + ": " + str(differences))
	if not expected_health.is_empty():
		_expect([d.heroes[0].health, d.heroes[1].health] == expected_health, name + " live matches approved expected health")
		_expect(model.health == expected_health, name + " native matches approved expected health: " + str(model.health))
	records.append({"edition": profile.id, "case": name, "played": model.played, "limit": model.get("limit", -1), "live_health": [d.heroes[0].health, d.heroes[1].health], "native_health": model.health, "differences": differences})
	return model

func _retained() -> void:
	for modifier: String in ["WRBN", "ENWO", "WLLV", "WLIF"]:
		for spell: String in ["CANV", "PLMR"]:
			var d := _base([], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "GBAT", "owner": 1}])
			var target := 2
			if modifier in ["WLLV", "WLIF"]:
				d._summon(0, modifier)
				target = 5
				d.creatures[target].sick = false
				_expect(d.use_ability(target, "lava_power" if modifier == "WLLV" else "hellfire_health", -1, -1, 3), "wall temporary setup")
			else:
				d._give_card(0, modifier)
				_cast(d, modifier)
			for code: String in ["REDR", "MNTH"]:
				d._give_card(0, code)
				_cast(d, code, target if code == "REDR" else -1)
			d.creatures[target].damage = d.creatures[target].toughness - 1
			d.heroes[0].health = 20
			d.heroes[0].mana = 50
			d.heroes[1].health = 20
			d._give_card(0, spell)
			var start := d.search_copy()
			var slot := d.creatures.keys().find(target)
			_cast(d, spell, target)
			var stats: Array = {"WRBN": [3, 3], "ENWO": [2, 4], "WLLV": [1, 8], "WLIF": [1, 10]}[modifier]
			var health: Array = [20 + int(stats[1]), 20 - int(stats[0])] if spell == "CANV" else [int(stats[1]) + (int(stats[0]) if profile.id == "el2" else 0), 20]
			_model(d, start, [[3, 0, slot, 0]], "retained " + modifier + " " + spell, health)

func _queens() -> void:
	var pairs: Array = [["TIQN", "TIWR"], ["BEQN", "BEWR"], ["GRFG", "GIFG"]]
	if profile.id == "el1": pairs.append(["TIWK", "TIWR"])
	for pair: Array in pairs:
		for linked: bool in [false, true]:
			var d := _base([pair[0]] + (["WTLK"] if linked else []) + ["RIFT"], [{"card": pair[1], "owner": 0}])
			var damage := int(d.creatures[2].toughness)
			_cast(d, pair[0])
			if linked: _cast(d, "WTLK", 3)
			d.creatures[2].damage = damage
			var start := d.search_copy()
			_cast(d, "RIFT", 3)
			_expect(d.creatures.has(2) == (linked and pair[0] in ["TIQN", "BEQN"]), "Queen revival live control " + str(pair) + " " + str(linked))
			_model(d, start, [[3, 0, 1, 0]], "aura revival " + str(pair[0]) + " linked=" + str(linked))

func _horrors() -> void:
	var d := _base(["WKHR", "WTLK", "RIFT"])
	_cast(d, "WKHR")
	_cast(d, "WTLK", 2)
	var start := d.search_copy()
	_cast(d, "RIFT", 2)
	_expect(d.creatures.size() == 1 and d.creatures.values()[0].damage == 3, "Horror damages revived replacement")
	var model := _model(d, start, [[3, 0, 0, 0]], "Horror wave after revival")
	if not model.is_empty():
		var living_damage: Array = []
		for amount: int in model.units.values():
			if amount >= 0: living_damage.append(amount)
		_expect(living_damage == [3], "native revived Horror has three damage: " + str(living_damage))
	for card: String in ["UNSM", "GRUN"]:
		d = _base(["WKHR", card], [{"card": "GBAT", "owner": 1}])
		_cast(d, "WKHR")
		start = d.search_copy()
		_cast(d, card, 3 if card == "UNSM" else -1)
		_model(d, start, [[3, 0, 1 if card == "UNSM" else -1, 0]], "Horror leave " + card)

func _mass() -> void:
	for spell: String in ["CLSN", "DECN"]:
		for reverse: bool in [false, true]:
			var cards: Array = ["ENWO", "WEAK"] if reverse else ["WEAK", "ENWO"]
			var d := _base(cards + ["ZAPP", spell], [{"card": "GBAT", "owner": 0}])
			for card: String in cards: _cast(d, card, 2 if card == "WEAK" else -1)
			_cast(d, "ZAPP", 2)
			var start := d.search_copy()
			_cast(d, spell)
			_expect(d.creatures.has(2), "mass dispel preserves Bat")
			_model(d, start, [[3, 0, -1, 0]], "mass " + spell + " reverse=" + str(reverse))

## The second game's mass dispels cost an ether more for each enchantment they
## remove, and nothing for one on a creature in the plane (#497). With just
## enough ether for that price both the game and the model cast it.
func _mass_price() -> void:
	if profile.id != "el2": return
	for spell: String in ["CLSN", "DECN"]:
		var d := _base(["WEAK", "WEAK", spell], [{"card": "GBAT", "owner": 0}, {"card": "GBAT", "owner": 1}])
		_cast(d, "WEAK", 2)
		_cast(d, "WEAK", 3)
		_expect(d.second_surcharge(spell) == 2, spell + " pays for both enchantments in reach")
		d.creatures[3].plane = true
		_expect(d.second_surcharge(spell) == 1, spell + " pays nothing for the one in the plane")
		d.heroes[0].mana = d.cost(spell) + 1
		var start := d.search_copy()
		_cast(d, spell)
		_expect(d.heroes[0].mana == 0 and not _effect(d, 3, "WEAK").is_empty() and _effect(d, 2, "WEAK").is_empty(), spell + " leaves the one in the plane")
		_model(d, start, [[3, 0, -1, 0]], "price of " + spell + " with one in the plane")

func _water() -> void:
	for modifier: String in ["STAT", "SHSK", "ENWO", "DRGS"]:
		for mastery: bool in [false, true]:
			var d := _base([modifier, "WTLK", "RIFT"], [{"card": "TIWR", "owner": 0}], "UWLS" if mastery else "NONE")
			_cast(d, modifier, 2 if modifier in ["STAT", "SHSK"] else -1)
			_cast(d, "WTLK", 2)
			# Both games heal by the linked creature's base pair, whatever enchants it.
			var row: Dictionary = profile.table("CombatCreatures").TIWR
			d.rng_state = 212
			var start := d.search_copy()
			_cast(d, "RIFT", 2)
			var want := 20 + int(row.Toughness) + (int(row.Power) if mastery else 0)
			_model(d, start, [[3, 0, 0, 0]], "WTLK " + modifier + " mastery=" + str(mastery), [want, 20])
	var d := _base(["WTLK", "SHSK", "RIFT"], [{"card": "TIWR", "owner": 0}])
	_cast(d, "WTLK", 2)
	_cast(d, "SHSK", 2)
	var start := d.search_copy()
	_cast(d, "RIFT", 2)
	_model(d, start, [[3, 0, 0, 0]], "WTLK reversed registration", [20 + int(profile.table("CombatCreatures").TIWR.Toughness), 20])

func _eternal() -> void:
	for route: String in ["RIFT", "UNSM", "PRFY", "ETTD"]:
		var d := _base(["TGSK", "SHSK", route], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 0}], "ETEN")
		_cast(d, "TGSK", 2)
		_cast(d, "SHSK", 2)
		d.rng_state = 212
		var e := _effect(d, 2, "TGSK")
		var token := ELCombatBrain.enchantment_name(d, 2, e)
		if route == "ETTD": token += 2 * ELCombatBrain.ENCH_STRIDE
		var start := d.search_copy()
		_cast(d, route, 3 if route == "ETTD" else 2, int(e.id) if route in ["PRFY", "ETTD"] else -1)
		_model(d, start, [[3, 0, 1 if route == "ETTD" else 0, token if route in ["PRFY", "ETTD"] else 0]], "ETEN " + route)
	var d := _base(["TGSK", "ETTD"], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 0}], "MSEN")
	_cast(d, "TGSK", 2)
	d.rng_state = 212
	var e := _effect(d, 2, "TGSK")
	var token := ELCombatBrain.enchantment_name(d, 2, e) + 2 * ELCombatBrain.ENCH_STRIDE
	var start := d.search_copy()
	_cast(d, "ETTD", 3, int(e.id))
	_expect(not _effect(d, 2, "TGSK").is_empty(), "Sentinel protects sacrifice dispel")
	_model(d, start, [[3, 0, 1, token]], "ETTD Sentinel")

func _order() -> void:
	for first: bool in [false, true]:
		var hand: Array = ["BATT", "BASO", "CLIG"] if first else ["BASO", "BATT", "CLIG"]
		var d := _base(hand)
		d._give_card(1, "WEAK")
		for card: String in hand.slice(0, 2): _cast(d, card)
		d.heroes[0].deck = ["STRT"]
		d.heroes[0].spell_uses = [1]
		d.heroes[1].deck = []
		d.heroes[1].spell_uses = []
		d.setup.puzzle_fixed_hands = false
		var start := d.search_copy()
		_cast(d, "CLIG", 2)
		_model(d, start, [[3, 0, 0, 0]], "BATT/BASO first=" + str(first))
	for first: bool in [false, true]:
		var d := _base(["ENVM", "LFGR"])
		if first: d._summon(0, "IRMZ")
		_cast(d, "ENVM", 0)
		if not first: d._summon(0, "IRMZ")
		_cast(d, "LFGR", 0)
		var start := d.search_copy()
		_expect(d.end_phase(), "parasite end")
		_model(d, start, [[0, 0, 0, 0]], "parasite first=" + str(first), [18 if first else 16, 20])

func _mother() -> void:
	# CNBL and Brood are legal in defence. A later Bee is awake at its next
	# turn, so compulsory combat demonstrates its native Berserk membership.
	for packed: bool in [false, true]:
		var d := _base(["CNBL"], [{"card": "MOBE", "owner": 0}, {"card": "MOBE", "owner": 0}, {"card": "TIWR", "owner": 1}])
		d.attacker = 1
		d.phase = ELDuel.Phase.DEFENCE
		d.attacks = [4]
		var start := d.search_copy()
		var moves: Array = [[3, 0, 0, 0]]
		_cast(d, "CNBL", 2)
		if packed:
			start = d.search_copy()
			moves.clear()
		var mother_slot := start.creatures.keys().find(3)
		_expect(d.use_ability(3, "brood"), "Mother Brood during defence")
		moves.append([7, mother_slot, -99, 0])
		_expect(d.has_flag(5, "Berserk"), "future Bee receives Mother aura")
		_expect(d.end_phase(), "finish enemy attack")
		moves.append([0, 0, 0, 0])
		_expect(d.attacks.has(5), "future Bee compelled to attack")
		_expect(d.end_phase() and d.end_phase(), "resolve compelled Bee attack")
		moves.append_array([[0, 0, 0, 0], [0, 0, 0, 0]])
		_model(d, start, moves, "Mother future Bee packed=" + str(packed))
	# A Mother killed by gas during its controller's own end callback grants
	# Berserk through the next attack phase; the original instant expiry is held.
	var d := _base(["ENWO", "WEAK", "SFGS"], [{"card": "MOBE", "owner": 0}, {"card": "BEWR", "owner": 0}])
	_cast(d, "ENWO")
	_cast(d, "WEAK", 2)
	_cast(d, "SFGS")
	d.heroes[0].mana = 0
	var start := d.search_copy()
	var moves: Array = []
	_expect(d.end_phase(), "Mother gas death end")
	moves.append([0, 0, 0, 0])
	_expect(not d.creatures.has(2) and d.has_flag(3, "Berserk"), "Mother same-end expiry remains deferred")
	_expect(d.end_phase(), "enemy empty turn")
	moves.append([0, 0, 0, 0])
	_expect(d.attacks.has(3), "Mother same-end grant forces next Bee attack")
	_expect(d.end_phase() and d.end_phase(), "Mother deferred grant attack resolves")
	moves.append_array([[0, 0, 0, 0], [0, 0, 0, 0]])
	_model(d, start, moves, "Mother same-end deferred expiry")

func _quick() -> void:
	for route: String in ["UNSM", "CLNP"]:
		var d := _base(["QKFX"] + (["LFGR"] if profile.id == "el2" else []) + [route])
		d.heroes[0].grave = ["TIWR"]
		_cast(d, "QKFX", 0, 0)
		if profile.id == "el2": _cast(d, "LFGR", 2)
		var e := _effect(d, 2, "QKFX")
		var token := ELCombatBrain.enchantment_name(d, 2, e)
		var start := d.search_copy()
		_cast(d, route, 2, int(e.id) if route == "CLNP" else -1)
		_model(d, start, [[3, 0, 0, token if route == "CLNP" else 0]], "QKFX " + route)

func _deferred_controls() -> void:
	if profile.id == "el1":
		var d := _base(["FTDS", "CHCM", "RIFT"], [{"card": "TNSA", "owner": 1}])
		_cast(d, "FTDS")
		_cast(d, "CHCM", 2)
		var start := d.search_copy()
		_cast(d, "RIFT", 2)
		_expect(d.creatures.has(2) and d.creatures[2].regenerated, "FTDS dynamic current-controller recovery stays")
		_model(d, start, [[3, 0, 0, 0]], "FTDS deferred control membership")
	else:
		for spell: String in ["CLNP", "PRFY"]:
			var d := _base(["SHSK", "COMT", spell], [{"card": "SMFX", "owner": 0}])
			_cast(d, "SHSK", 2)
			_cast(d, "COMT", 2, -1, 4)
			var e := _effect(d, 2, "SHSK")
			var token := ELCombatBrain.enchantment_name(d, 2, e)
			var start := d.search_copy()
			_cast(d, spell, 2, int(e.id))
			_expect(d.creatures.has(2) and d.in_plane(2), "selective dispel preserves deferred Pale dissipation")
			_model(d, start, [[3, 0, 0, token]], "Pale deferred " + spell)

func _hunger() -> void:
	for packed: bool in [false, true]:
		var d := _base(["SHSK", "SLRP", "HUNG", "RIFT"], [{"card": "STRT", "owner": 1}], "UHGW")
		_cast(d, "SHSK", 2)
		_cast(d, "SLRP", 2)
		d.rng_state = 212
		var start := d.search_copy()
		var moves: Array = [[3, 0, 0, 0], [3, 1, 0, 0]]
		_cast(d, "HUNG", 2)
		_expect(d.has_flag(2, "NoRegen"), "Hunger persistent flag exists")
		if packed:
			start = d.search_copy()
			moves = [[3, 0, 0, 0]]
		_cast(d, "RIFT", 2)
		_expect(not d.creatures.has(2) and d.heroes[1].mana == 200, "Hunger blocks later Self Repair")
		_model(d, start, moves, "Hunger persistent packed=" + str(packed))
	var d := _base(["SHSK", "SLRP", "HUNG"], [{"card": "STRT", "owner": 1}], "UHGW")
	_cast(d, "SHSK", 2)
	_cast(d, "SLRP", 2)
	d.rng_state = 212
	_cast(d, "HUNG", 2)
	d._give_card(1, "RIFT")
	d.heroes[1].channels = 20
	var start := d.search_copy()
	_expect(d.end_phase() and not d.has_flag(2, "NoRegen"), "Hunger expires at caster turn end")
	_cast(d, "RIFT", 2)
	_expect(d.creatures.has(2) and d.creatures[2].regenerated, "expired Hunger permits Self Repair")
	_model(d, start, [[0, 0, 0, 0], [3, 0, 0, 0]], "Hunger expiry")
