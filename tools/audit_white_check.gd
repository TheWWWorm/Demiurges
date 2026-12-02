extends SceneTree
## Focused regression checks for the White/artifact audit resolutions.
## Requires installed game data. Does not change saves or user settings.
## godot --headless --path game --script ../tools/audit_white_check.gd

const Fixtures := preload("res://../tools/duel_fixtures.gd")
var checks := 0
var failures := 0
var results: Array[Dictionary] = []

func _option(key: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + key + "="): return arg.get_slice("=", 1)
	return fallback

func _check(ok: bool, label: String, actual: Variant = null) -> bool:
	checks += 1
	results.append({"check": label, "passed": ok, "actual": actual})
	if not ok:
		failures += 1
		push_error(label + ": " + str(actual))
	return ok

func _initialize() -> void:
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		var path := _option(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II"))
		if not _check(profile.mount(edition, path), edition + " data mounted"): continue
		_blessing(profile)
		_bless_preservation(profile)
		_army_order(profile)
		_control_aura_death(profile)
		_cutter_return(profile)
		if edition == "el1": _artifact_returns(profile)
		else:
			_cruel(profile)
			_aspect_ward(profile)
			_pale_warp(profile)
			_deferred_trap(profile)
			_beacon_both_armies(profile)
			_beacon_control(profile)
			_bless_copy(profile)
	var output := _option("output")
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify({"checks": checks, "failures": failures, "results": results}, "\t") + "\n")
	print("AUDIT WHITE: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func _fixture(profile: ELProfile, heroes: Array, creatures: Array) -> ELDuel:
	var prepared: Array = []
	for side in 2:
		var hero := {"health": 20, "maximum": 20, "mana": 50, "channels": 3, "skills": {}, "spec": "NONE", "hand": []}
		hero.merge(heroes[side], true)
		prepared.append(hero)
	return Fixtures.build(profile, {"fixed": true, "rng": 212, "heroes": prepared, "creatures": creatures})

func _artifact(d: ELDuel, code: String, target := -1, side := 0) -> bool:
	var name := ""
	for key: String in d.profile.table("Artefacts"):
		if d.profile.table("Artefacts")[key].get("SpellType") == code:
			name = key
			break
	if name.is_empty(): return false
	d.heroes[side].artifacts = [{"name": name, "spell": code, "charges": 10, "ready_round": 0}]
	return d.use_artifact(side, 0, target)

func _hand(d: ELDuel, side: int, cards: Array) -> void:
	d.heroes[side].hand = cards.duplicate()
	d.heroes[side].hand_slots = []
	for card in cards: d.heroes[side].hand_slots.append(-1)
	d.heroes[side].hand_view = []

func _artifact_returns(p: ELProfile) -> void:
	for code: String in ["ETAM", "DMRD", "WRBN", "LNRD", "RDIS", "WNPZ", "RDCM", "RDDF", "WNBL"]:
		var d := _fixture(p, [{"spec": "ETEN", "spec_level": 20, "luck": 0, "suppression": 0, "hand": ["CLSN"]}, {"suppression": 0}], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}])
		var target := 3 if code in ["ETAM", "RDIS", "WNPZ", "RDCM", "WNBL"] else -1
		if code == "RDDF":
			d.attacker = 1
			d.phase = ELDuel.Phase.DEFENCE
		if not _check(_artifact(d, code, target), "EL1 artifact use " + code, d.error): continue
		d.attacker = 0
		d.phase = ELDuel.Phase.ATTACK
		d.rng_state = 212
		if not _check(d.cast(0), "ETEN Cleanse " + code, d.error): continue
		if not _check(d.heroes[0].hand == [code], "ETEN returns " + code, d.heroes[0].hand): continue
		var charges: int = d.heroes[0].artifacts[0].charges
		if code == "RDDF":
			_check(not d.can_cast_from_hand(0), "Returned defence rod refuses attack phase")
			d.attacker = 1
			d.phase = ELDuel.Phase.DEFENCE
		_check(d.cast(0, target), "Recast returned " + code, d.error)
		_check(d.heroes[0].artifacts[0].charges == charges and d.heroes[0].artifact_uses == 1, "Returned copy is separate from activation " + code)
		var colour := String(p.table("CombatSpells")[code].Color)
		_check(not ELCatalog.available_cards(p, colour).has(code) and not ELDuelCosts.spell_allowed(p, code, colour, 3), "Artifact stays outside spellbook " + code)
	for code: String in ["RDKN", "WNMG", "WNHR"]:
		var d := _fixture(p, [{"hand": ["GRUN"]}, {}], [])
		if not _check(_artifact(d, code), "Summon artifact creature " + code, d.error): continue
		if not _check(d.cast(0) and d.heroes[0].hand == [code], "Unsummon artifact creature " + code, d.heroes[0].hand): continue
		_check(d.cast(0) and d.army(0).size() == 1 and d.army(0)[0].card == code, "Recast artifact creature " + code, d.error)
	# ETEN's documented opponent-dispel route also returns an artifact effect;
	# its eligibility does not rely on the pre-existing own-dispel behavior.
	var opposed := _fixture(p, [{"spec": "ETEN", "spec_level": 20, "luck": 0, "suppression": 0}, {"hand": ["CLSN"], "suppression": 0}], [{"card": "TIWR", "owner": 0}])
	if not _check(_artifact(opposed, "DMRD"), "Opponent dispel artifact setup", opposed.error): return
	opposed.attacker = 1
	opposed.rng_state = 212
	if not _check(opposed.cast(0) and opposed.heroes[0].hand == ["DMRD"], "Opponent Cleanse returns caster's artifact effect", opposed.heroes[0].hand): return
	opposed.attacker = 0
	_check(opposed.cast(0) and opposed.creatures[2].power == 3 and opposed.heroes[0].artifact_uses == 1, "Opponent-returned artifact copy recasts", opposed.error)

func _blessing(p: ELProfile) -> void:
	var label := p.id + " WNBL "
	var d := _fixture(p, [{"hand": ["CLSN"]}, {}], [{"card": "TIWR", "owner": 1}])
	if not _check(_artifact(d, "WNBL", 2), label + "artifact used", d.error): return
	if not _check(d.creatures[2].enchantments.size() == 1, label + "ordinary enchantment"): return
	var e: Dictionary = d.creatures[2].enchantments[0]
	_check(e.card == "WNBL" and e.owner == 0 and d.enchantment_price(e) == 0 and d.dispellable(2, e), label + "caster, price and dispel target", e)
	_check(d.cast(0) and d.creatures[2].power == 2 and d.creatures[2].toughness == 2, label + "Cleanse removes bonus", d.error)
	if p.id != "el2": return
	d = _fixture(p, [{}, {}], [{"card": "OUS1", "owner": 0}])
	if _check(_artifact(d, "WNBL", 2), label + "Plane setup", d.error):
		_check(d.use_ability(2, "dissipate") and d.in_plane(2) and d.creatures[2].power == 0 and d.creatures[2].toughness == 1 and d.creatures[2].enchantments.size() == 1, label + "dormant in Plane", d.error)
		_check(d.end_phase() and d.end_phase() and d.creatures[2].enchantments.is_empty(), label + "expires while dormant", d.error)
	d = _fixture(p, [{}, {}], [{"card": "OUS1", "owner": 1}])
	var id := d.next_enchantment
	d.next_enchantment += 1
	d.creatures[2].temporary = [{"id": id, "kind": "bless", "power": 4, "toughness": 4, "keeper": 0}]
	d.creatures[2].plane = true
	d._refresh_stats(d.creatures[2])
	var loaded := _roundtrip(d)
	if loaded != null:
		_check(loaded.creatures[2].enchantments.size() == 1 and loaded.creatures[2].enchantments[0].id == id and loaded.creatures[2].enchantments[0].owner == 0 and loaded.creatures[2].power == 0, label + "legacy blessing migrates with identity")

func _bless_preservation(p: ELProfile) -> void:
	for caster: int in [0, 1]:
		for trial: Dictionary in [{"caster_mastery": true, "seed": 1, "kept": true}, {"caster_mastery": false, "seed": 1, "kept": false}, {"caster_mastery": true, "seed": 10000, "kept": false}]:
			var heroes: Array = [{"luck": 0, "suppression": 0}, {"luck": 0, "suppression": 0}]
			var specialist: int = caster if trial.caster_mastery else 1 - caster
			heroes[specialist].merge({"spec": "GBLP", "spec_level": 4})
			var d := _fixture(p, heroes, [{"card": "TIWR", "owner": caster}])
			d.attacker = caster
			var label := "%s WNBL caster%d mastery%d seed%d " % [p.id, caster, specialist, trial.seed]
			if not _check(_artifact(d, "WNBL", 2, caster), label + "setup", d.error): continue
			var effect: int = d.creatures[2].enchantments[0].id
			if not _check(d.end_phase() and d.creatures[2].enchantments.size() == 1, label + "no expiry on holder's turn", d.error): continue
			d = _roundtrip(d)
			if d == null: continue
			d.rng_state = int(trial.seed)
			var accepted := d.end_phase()
			var kept: bool = d.creatures[2].enchantments.size() == 1
			_check(accepted and kept == trial.kept and d.creatures[2].power == (6 if trial.kept else 2), label + "caster decides preservation", [d.error, d.creatures[2].enchantments])
			if kept:
				_check(d.creatures[2].enchantments[0].owner == caster and d.creatures[2].enchantments[0].id == effect, label + "saved caster and effect identity retained")
				_check(d.end_phase(), label + "next holder turn ends", d.error)
				d.rng_state = 10000
				_check(d.end_phase() and d.creatures[2].enchantments.is_empty(), label + "later failed roll expires bonus", d.error)
	# A caster can also bless an enemy: its controller never supplies the roll.
	var d := _fixture(p, [{"spec": "GBLP", "spec_level": 20, "luck": 0, "suppression": 0}, {"luck": 0, "suppression": 0}], [{"card": "TIWR", "owner": 1}])
	if _check(_artifact(d, "WNBL", 2), p.id + " enemy blessing setup", d.error):
		d.rng_state = 1
		_check(d.end_phase() and d.creatures[2].enchantments.size() == 1, p.id + " caster preserves enemy's blessing", d.error)
	if p.id != "el2": return
	d = _fixture(p, [{"spec": "GBLP", "spec_level": 20, "luck": 0, "suppression": 0}, {"luck": 0, "suppression": 0}], [{"card": "OUS1", "owner": 0}])
	if _check(_artifact(d, "WNBL", 2) and d.use_ability(2, "dissipate") and d.end_phase(), "Dormant blessing preservation setup", d.error):
		d.rng_state = 1
		_check(d.end_phase() and d.in_plane(2) and d.creatures[2].power == 0 and d.creatures[2].enchantments.size() == 1, "Caster preserves dormant blessing without waking its bonus", d.error)

func _bless_copy(p: ELProfile) -> void:
	var d := _fixture(p, [{"luck": 0, "suppression": 0}, {"spec": "GBLP", "spec_level": 20, "luck": 0, "suppression": 0}], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "OUE2", "owner": 1}])
	if not _check(_artifact(d, "WNBL", 2) and d.end_phase(), "Copied blessing setup", d.error): return
	var source: int = d.creatures[2].enchantments[0].id
	if not _check(d.use_ability(4, "weave", 2, source) and d.heroes[1].hand == ["WNBL"] and d.cast(0, 3), "Weave and recast blessing", d.error): return
	_check(d.creatures[2].enchantments[0].owner == 0 and d.creatures[3].enchantments[0].owner == 1, "Copied blessing belongs to its new caster")
	if not _check(d.end_phase() and d.creatures[2].enchantments.is_empty(), "Original caster cannot borrow copier's mastery", d.error): return
	d = _roundtrip(d)
	if d == null: return
	d.rng_state = 1
	_check(d.end_phase() and d.creatures[3].enchantments.size() == 1 and d.creatures[3].power == 6, "Copied blessing preserves with saved new caster", d.error)

func _roundtrip(d: ELDuel) -> ELDuel:
	var encoded := JSON.stringify({"format": "etherlords-duel", "version": 1, "state": d.snapshot()}, "", true, true)
	var restored := ELDuel.new()
	if not _check(restored.restore(d.profile, JSON.parse_string(encoded)), d.profile.id + " save roundtrip", restored.error): return null
	return restored

func _army_order(p: ELProfile) -> void:
	var d := _fixture(p, [{"hand": ["STAT", "CHCM", "PRFY", "FRWA"]}, {}], [{"card": "STRT", "owner": 1, "enchantments": ["SLRP"]}, {"card": "STRT", "owner": 1, "enchantments": ["SLRP"]}])
	if not _check(d.cast(0, 2) and d.cast(0, 2), p.id + " control order setup", d.error): return
	var control: int = d.creatures[2].enchantments[-1].id
	if not _check(d.cast(0, 2, control), p.id + " control returns", d.error): return
	_check(d.army(1).map(func(c: Dictionary): return c.id) == [3, 2], p.id + " returned creature appended")
	d = _roundtrip(d)
	if d == null: return
	_check(d.army(1).map(func(c: Dictionary): return c.id) == [3, 2], p.id + " army order survives sorted save JSON")
	d.heroes[1].mana = 1
	_check(d.cast(0) and d.army(1).size() == 1 and d.army(1)[0].id == 3, p.id + " first army member gets scarce regeneration", d.army(1))

func _control_aura_death(p: ELProfile) -> void:
	# Stealing a damaged wall removes its former army's Stone Wall bonus.
	# The control callback may therefore kill its own target before returning.
	var d := _fixture(p, [{"hand": ["CHCM"]}, {}], [{"card": "WLIF", "owner": 1, "toughness": 11, "damage": 10}, {"card": "SLWL", "owner": 1, "toughness": 7}])
	_check(d.cast(0, 2), p.id + " control survives its target's aura-loss death", d.error)
	_check(not d.creatures.has(2) and d.heroes[1].grave == ["WLIF"] and d.army(1).map(func(c: Dictionary): return c.id) == [3], p.id + " control preserves completed death and surviving army", d.creatures.keys())

func _cutter_return(p: ELProfile) -> void:
	for code: String in ["CTMN", "SWMN", "RZMN", "TIWR", "HOPR"]:
		var d := _fixture(p, [{"hand": ["CHCM"]}, {"hand": ["PRFY"]}], [{"card": code, "owner": 1}])
		if not _check(d.cast(0, 2), p.id + " steal " + code, d.error): continue
		d.creatures[2].sick = false
		d.creatures[2].resting = false
		var enchantment: int = d.creatures[2].enchantments[0].id
		d.attacker = 1
		if not _check(d.cast(0, 2, enchantment), p.id + " return " + code, d.error): continue
		var haste := p.id == "el2" and code == "HOPR"
		_check(d.creatures[2].sick == not haste and d.toggle_attack(2) == haste, p.id + " correct return sickness " + code, d.error)

func _cruel(p: ELProfile) -> void:
	for code: String in ["OUS1", "OUS2", "OUS3"]:
		var d := _fixture(p, [{}, {}], [{"card": code, "owner": 0, "resting": true}, {"card": "STRT", "owner": 0}])
		_check(not d.use_ability(2, "cruel", 3) and d.creatures.has(3), code + " cannot sacrifice while already bright")
		d.creatures[2].plane = true
		_check(d.use_ability(2, "cruel", 3) and not d.creatures.has(3) and not d.in_plane(2), code + " can manifest from Plane", d.error)

func _aspect_ward(p: ELProfile) -> void:
	for thorns: bool in [false, true]:
		for enter: bool in [false, true]:
			for copies: int in [1, 2]:
				var charms: Array = ["PRWR"] if copies == 1 else ["PRWR", "PRWR"]
				if thorns: charms.append("MNTH")
				var d := _fixture(p, [{"enchantments": charms, "mana": 30}, {}], [{"card": "OUS1", "owner": 0}, {"card": "STRT", "owner": 0}])
				if not enter: d.creatures[2].plane = true
				var used := d.use_ability(2, "dissipate") if enter else d.use_ability(2, "cruel", 3)
				_check(used and d.heroes[0].mana == 30 - copies and d.heroes[0].health == 20 - copies * (2 if thorns else 1), "Aspect Ward payments enter=%s thorns=%s copies=%d" % [enter, thorns, copies], [d.error, d.heroes[0].mana, d.heroes[0].health])

func _pale_warp(p: ELProfile) -> void:
	var d := _fixture(p, [{"hand": ["RIOT", "ZAPP", "ZAPP", "ZAPP"]}, {"enchantments": ["PLWP"]}], [{"card": "OUS2", "owner": 0}, {"card": "OUD1", "owner": 1}])
	if not _check(d.cast(0, 3) and d.cast(0, 3) and d.cast(0, 3) and d.cast(0, 3), "Pale Warp retained damage setup", d.error): return
	_check(d.end_phase() and d.in_plane(2) and not d.in_plane(3), "Pale Warp selects full toughness, not remaining health", d.error)

func _deferred_trap(p: ELProfile) -> void:
	for ward: String in ["none", "LSWR", "GSWR"]:
		var d := _fixture(p, [{"hand": ["OST3"], "enchantments": [] if ward == "none" else [ward]}, {"hand": ["ZAPP"]}], [])
		if not _check(d.cast(0), "Redeemer setup " + ward, d.error): continue
		d.attacker = 1
		if not _check(d.cast(0, 0), "Redeemer trigger " + ward, d.error): continue
		var size: int = {"none": 1, "LSWR": 3, "GSWR": 2}[ward]
		_check(d.army(0).size() == 1 and d.army(0)[0].card == "OSJ3" and d.army(0)[0].power == size and d.army(0)[0].toughness == size, "Deferred Redeemer full-cost behavior unchanged " + ward, d.army(0))

func _beacon_both_armies(p: ELProfile) -> void:
	for warded: bool in [false, true]:
		for enemy_mana: int in ([50, 1] if warded else [50]):
			var d := _fixture(p, [{"enchantments": ["PRWR"] if warded else []}, {"mana": enemy_mana, "enchantments": ["PRWR", "PRWR"] if warded else []}], [{"card": "OUS1", "owner": 0, "enchantments": ["PRGD"]}, {"card": "OUS2", "owner": 0, "enchantments": ["PRGD"]}, {"card": "OUS3", "owner": 1}, {"card": "OUS1", "owner": 1}, {"card": "OUD1", "owner": 1}, {"card": "STRT", "owner": 0}])
			for id: int in [2, 3, 4, 6]: d.creatures[id].plane = true
			var label := "Beacon both armies warded=%s enemy_mana=%d " % [warded, enemy_mana]
			if not _check(d.use_ability(2, "cruel", 7), label + "manifest", d.error): continue
			_check(not d.in_plane(2) and not d.in_plane(3) and d.in_plane(4) == (warded and enemy_mana < 2), label + "matching Plane creatures follow when wards affordable")
			_check(not d.in_plane(5) and d.in_plane(6), label + "bright and other-race creatures unchanged")
			_check(d.heroes[0].mana == (48 if warded else 50) and d.heroes[0].health == (18 if warded else 20), label + "own source and companion pay once", [d.heroes[0].mana, d.heroes[0].health])
			var enemy_paid := 2 if warded and enemy_mana >= 2 else 0
			_check(d.heroes[1].mana == enemy_mana - enemy_paid and d.heroes[1].health == 20 - enemy_paid, label + "enemy wards charged once or block entry", [d.heroes[1].mana, d.heroes[1].health])

func _beacon_control(p: ELProfile) -> void:
	var d := _fixture(p, [{}, {}], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "GBAT", "owner": 1}, {"card": "OUS1", "owner": 1}, {"card": "OUS2", "owner": 0}, {"card": "OUS3", "owner": 1}])
	for id: int in [5, 6, 7]: d.creatures[id].plane = true
	d.attacker = 1
	if not _check(d.use_ability(5, "cruel", 3), "Beacon setup manifest", d.error): return
	d.attacker = 0
	for card: String in ["PRGD", "CHCM"]:
		_hand(d, 0, [card])
		if not _check(d.cast(0, 5), "Beacon setup " + card, d.error): return
	d.creatures[5].sick = false
	d.creatures[5].resting = false
	if not _check(d.use_ability(5, "dissipate"), "Beacon setup dissipate", d.error): return
	d.attacker = 1
	_check(d.use_ability(5, "cruel", 4) and d.creatures[5].owner == 0 and not d.in_plane(6) and not d.in_plane(7), "Beacon follows both armies through control restoration", d.error)
