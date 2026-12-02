extends SceneTree
## Focused regressions for the source audit's accepted combat fixes.
## Needs installed game data (user://profiles.json or --el1=/--el2=).
## godot --headless --path game --script ../tools/audit_combat_check.gd

const Fixtures := preload("res://../tools/duel_fixtures.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _arg(key: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + key + "="): return arg.substr(key.length() + 3)
	return ""

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)

func _heroes(hand: Array = []) -> Array:
	return [{"health": 20, "maximum": 30, "mana": 50, "channels": 3, "turns": 1, "hand": hand,
		"skills": {}, "spec": "NONE", "luck": 0, "suppression": 0},
		{"health": 20, "maximum": 30, "mana": 50, "channels": 3, "turns": 0, "hand": [],
		"skills": {}, "spec": "NONE", "luck": 0, "suppression": 0}]

func _board(p: ELProfile, heroes: Array, creatures: Array = [], extra: Dictionary = {}) -> ELDuel:
	var spec := {"heroes": heroes, "creatures": creatures, "rng": 212}
	spec.merge(extra, true)
	var d := Fixtures.build(p, spec)
	check(d != null, p.id + " fixture")
	if d != null: d.searching = true
	return d

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else {}
	if paths is not Dictionary: paths = {}
	for edition: String in ["el1", "el2"]:
		var folder := _arg(edition)
		if folder.is_empty(): folder = str(paths.get(edition, ""))
		var p := ELProfile.new()
		if not p.mount(edition, folder):
			check(false, "Missing installed data for " + edition)
			continue
		_dead_reactions(p)
		_fatal_latch(p)
		_healed_fallen(p)
		_overkill(p)
		_blocked_regeneration(p)
		_guard_retreat(p)
		_doom_order(p)
		_fatalism(p)
		_raw_damage(p)
		_reaction_order(p)
		_resonance_layers(p)
		_retained_rules(p)
		if edition == "el2":
			_lifeguard_hits(p)
			_regeneration_order(p)
	print("AUDIT COMBAT: %d checks, %d failures" % [checks, failures.size()])
	if not _arg("output").is_empty():
		var file := FileAccess.open(_arg("output"), FileAccess.WRITE)
		if file == null: check(false, "Write test report")
		else: file.store_string(JSON.stringify({"checks": checks, "failures": failures}, "\t") + "\n")
	quit(0 if failures.is_empty() else 1)

func _dead_reactions(p: ELProfile) -> void:
	for copies in [1, 2]:
		var h := _heroes()
		h[0].health = 3
		h[0].mana = 5
		h[0].enchantments = ["MNBN", "ETCH"] if copies == 1 else ["MNBN", "MNBN", "ETCH"]
		h[1].health = 11 if p.id == "el2" else 7
		var d := _board(p, h)
		if d == null: continue
		check(d.end_phase(), p.id + " mana-burn turn ends")
		check([d.heroes[0].health, d.heroes[1].health] == [0, 5 if p.id == "el2" else 4] and d.winner == 1,
			p.id + " DUEL-003 later burn does not reflect from a dead hero (%d copies)" % copies)

func _fatal_latch(p: ELProfile) -> void:
	for hp in [1, 2, 3]:
		var h := _heroes()
		h[0].health = hp
		h[0].enchantments = ["SPWB", "SFGS"]
		var d := _board(p, h, [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "GBAT", "owner": 1}])
		if d == null: continue
		check(d.end_phase(), p.id + " gas turn ends")
		check((d.phase == ELDuel.Phase.FINISHED) == (hp == 1) and d.winner == (1 if hp == 1 else -1),
			p.id + " DUEL-004 fatal result survives later web healing at %d health" % hp)
		if hp != 1: continue
		check(d.heroes[0].health == 1 and d.hero_fallen(0), p.id + " healed hero keeps fatal marker")
		var copied := d.search_copy()
		check(copied.hero_fallen(0) and copied.winner == 1, p.id + " search copy preserves fatal result")
		var saved := d.snapshot()
		var restored := ELDuel.new()
		check(restored.restore(p, {"format": "etherlords-duel", "version": 1, "state": saved}) and restored.hero_fallen(0) and restored.winner == 1,
			p.id + " save round-trip preserves healed but fallen hero")
		# A drawn state may likewise contain healing after both fatal hits.
		saved.heroes[1].fallen = true
		saved.winner = -1
		check(not ELMatchSave.decode(p, saved).has("error"), p.id + " healed fatal draw validates")
		saved.heroes[0].fallen = "true"
		check(ELMatchSave.decode(p, saved).has("error"), p.id + " malformed fatal marker rejected")
	var h := _heroes()
	h[0].health = 1
	h[0].spec = "RVVE"
	h[0].spec_level = 20
	h[0].luck = 3
	var d := _board(p, h)
	if d == null: return
	check(d._damage(0, 50) == 1, p.id + " lethal damage result is capped before Revival")
	d._check_winner()
	check(d.heroes[0].health == 15 and not d.hero_fallen(0) and d.phase != ELDuel.Phase.FINISHED,
		p.id + " successful Revival prevents fatal marker")

func _overkill(p: ELProfile) -> void:
	for row: Array in [["RBTD", "GBAT"], ["BFGL", "FMFI"], ["BFGL", "MLFI"], ["GTRL", "GRTN"]]:
		for hp in [1, 20]:
			var h := _heroes()
			h[0].spec = row[0]
			h[0].spec_level = 20
			h[0].luck = 3
			h[1].health = hp
			var d := _board(p, h, [{"card": row[1], "owner": 0}])
			if d == null: continue
			var power := int(d.creatures[2].power)
			check((d.attacks.has(2) or d.toggle_attack(2)) and d.end_phase() and d.end_phase(), p.id + " drain combat commands")
			check(d.heroes[0].health == 20 + mini(hp, power), p.id + " DUEL-013 " + row[0] + "/" + row[1] + " heals actual damage at %d HP" % hp)

func _healed_fallen(p: ELProfile) -> void:
	var h := _heroes()
	h[0].health = 5
	h[0].fallen = true
	h[0].spec = "RVVE"
	h[0].spec_level = 20
	h[0].luck = 3
	h[0].enchantments = ["ETCH", "LFGR"] if p.id == "el2" else ["ETCH"]
	var d := _board(p, h, [{"card": "TIWR", "owner": 0, "enchantments": ["REDR"]}])
	if d == null: return
	var restored := ELDuel.new()
	check(restored.restore(p, {"format": "etherlords-duel", "version": 1, "state": d.snapshot()}), p.id + " transient fallen state restores")
	for state: ELDuel in [d, d.search_copy(), restored]:
		check(state._damage(0, 3) == 0 and state.heroes[0].health == 2, p.id + " DUEL-003/004 fallen hero loses raw HP but returns no damage")
		check(state.heroes[1].health == 20 and state.creatures[2].damage == 0 and state.rng_state == 212,
			p.id + " healed fallen hero has no mirror, redirect or Revival reactions")
		if p.id == "el2": check(state._enchantment_count(0, "LFGR") == 1, "fallen hero does not consume Lifeguard")
		check(state._damage(0, 9) == 0 and state.heroes[0].health == 0 and state._damage(0, 1) == 0,
			p.id + " fallen damage keeps nonnegative health and no return")
		state._check_winner()
		check(state.winner == 1, p.id + " healed fallen state remains lost after copy/restore")

func _blocked_regeneration(p: ELProfile) -> void:
	for row: Array in [["RRTR", "STRT"], ["GFNR", "SPFG"]]:
		for disease in [false, true]:
			var h := _heroes(["ZAPP"])
			h[0].spec = row[0]
			h[0].spec_level = 20
			h[1].enchantments = ["FTDS"] if disease else []
			var d := _board(p, h, [{"card": row[1], "owner": 0}], {"rng": 8})
			if d == null: continue
			d.creatures[2].damage = d.creatures[2].toughness - 1
			check(d.cast(0, 2), p.id + " regeneration test Zap")
			check((d.rng_state == 8) == disease, p.id + " GREEN-FTDS-ROLL " + row[0] + " rolls only when recovery is allowed")
			check(d.creatures.has(2) != disease, p.id + " regeneration prevention still kills")

func _guard_retreat(p: ELProfile) -> void:
	for pair: Array in [["KBWR", "KBGD"], ["ORSH", "ORGD"]]:
		var d := _board(p, _heroes(), [{"card": pair[0], "owner": 0}, {"card": pair[1], "owner": 0}])
		if d == null: continue
		d.searching = false
		check(d.toggle_attack(2) and d.toggle_attack(3), p.id + " guard declaration")
		check(not d.toggle_attack(2) and d.attacks == [2, 3], p.id + " BLACK-GUARD-RETREAT-ORDER rejected recall is unchanged")
		check(d.toggle_attack(3) and d.toggle_attack(2) and d.attacks.is_empty(), p.id + " guard then partner can retreat")

func _doom_order(p: ELProfile) -> void:
	for reverse in [false, true]:
		var h := _heroes()
		h[0].mana = 0
		h[1].spec = "RWSW"
		h[1].spec_level = 20
		var d := _board(p, h, [{"card": "TIWR", "owner": 0}, {"card": "FMFI", "owner": 0},
			{"card": "SLWL", "owner": 1}, {"card": "SLWL", "owner": 1}])
		if d == null: continue
		for id in ([3, 2] if reverse else [2, 3]): check(d.toggle_attack(id), p.id + " doom declaration")
		check(d.end_phase() and d.assign_block(4, 2) and d.assign_block(5, 3) and d.end_phase(), p.id + " doom combat")
		check(d.heroes[0].grave == ["TIWR", "FMFI"], p.id + " BLACK-DOOM-ORDER army order survives reverse declarations")

func _fatalism(p: ELProfile) -> void:
	for card: String in ["SMVL", "BGVL"]:
		for enchantment: String in (["", "SLRP"] if p.id == "el1" else ["", "SLRP", "LFGR", "ENBR"]):
			var d := _board(p, _heroes([enchantment] if not enchantment.is_empty() else []), [{"card": card, "owner": 0}])
			if d == null: continue
			if not enchantment.is_empty(): check(d.cast(0, 2), p.id + " Fatalism protection cast")
			# The lifecycle regression separately exercises its turn-end call;
			# here compare the lethal hit's protections and bypass modes.
			d._fatalism(2)
			check(d.creatures.has(2) == (enchantment in ["SLRP", "LFGR"]), p.id + " BLACK-FATALISM-ENBR " + card + " with " + enchantment)
			if enchantment == "SLRP": check(d.creatures[2].regenerated, p.id + " Fatalism permits Self Repair")
		if p.id != "el2": continue
		var d := _board(p, _heroes(["OEXC"]), [{"card": card, "owner": 0}])
		if d == null: continue
		d._summon(0, "SMFX")
		check(d.cast(0) and d.use_ability(0, d.abilities(0)[0].key, 3, 2) and d.in_plane(2), "Velos enters Plane through Transfer Aspects")
		d._fatalism(2)
		check(not d.creatures.has(2), "BLACK-FATALISM-ENBR reaches " + card + " in Plane")

func _lifeguard_hits(p: ELProfile) -> void:
	for source: String in ["BRMC", "MAHO", "WLIF", "FREL", "LASN", "CTMN", "PTRS"]:
		var h := _heroes(["LFGR"])
		h[0].spec = "BPTD"
		h[0].spec_level = 20
		h[0].luck = 3
		var d := _board(p, h, [{"card": source, "owner": 0}, {"card": "GBAT", "owner": 1, "enchantments": ["LSST"]}])
		if d == null: continue
		check(d.cast(0, 3), "Lifeguard hit setup")
		var pending: Array[int] = []
		d._resolve_strike(2, 3, 1, pending)
		check(d.creatures.has(3) and d.creatures[3].damage == 0 and not d.creatures[3].get("hit", false), "DUEL-010 " + source + " prevented strike does not hit")
		check(pending.is_empty() and d._enchantment_count(3, "LFGR") == 0 and d._enchantment_count(3, "LSST") == 1
			and d._enchantment_count(3, "FREL") == 0 and d._enchantment_count(3, "LASN") == 0, "DUEL-010 " + source + " no secondary effects")
	# Complete combat: poison must not kill the protected bat at combat end.
	var d := _board(p, _heroes(), [{"card": "BRMC", "owner": 0}, {"card": "GBAT", "owner": 1, "enchantments": ["LFGR"]}])
	if d == null: return
	check(d.toggle_attack(2) and d.end_phase() and d.assign_block(3, 2) and d.end_phase(), "Lifeguard full combat commands")
	check(d.creatures.has(3) and not d.creatures.has(2), "DUEL-010 protected bat survives mecho combat")

func _regeneration_order(p: ELProfile) -> void:
	var h := _heroes(["OEXC", "ZAPP"])
	h[1].maximum = 20
	h[1].skills = {"REGN": 2}
	h[1].enchantments = ["PRWR", "SPWB"]
	var d := _board(p, h, [{"card": "TIWR", "owner": 1}, {"card": "STRT", "owner": 1}])
	if d == null: return
	d._summon(0, "SMFX")
	check(d.cast(0) and d.use_ability(0, d.abilities(0)[0].key, 4, 2) and d.cast(0, 3), "Plane-return regeneration setup")
	check(d.heroes[1].health == 20 and d.in_plane(2), "Plane-return control starts at full health")
	check(d.end_phase() and d.heroes[1].health == 20 and not d.in_plane(2), "DUEL-017 return cost precedes hero regeneration")

func _raw_damage(p: ELProfile) -> void:
	for enchantment: String in (["", "PALN", "REDR", "ETCH", "FDBK"] if p.id == "el1" else ["", "PALN", "REDR", "ETCH", "ENBR", "LFGR"]):
		var h := _heroes(["ZAPP"])
		h[0].spec = "WRBD"
		h[0].spec_level = 20
		h[0].luck = 3
		h[1].enchantments = [enchantment] if enchantment in ["ETCH", "FDBK", "ENBR", "LFGR"] else []
		var d := _board(p, h, [{"card": "TIWR", "owner": 1, "enchantments": [enchantment] if enchantment in ["PALN", "REDR"] else []}])
		if d == null: continue
		check(d.cast(0, 0), p.id + " backlash Zap")
		check([d.heroes[0].health, d.heroes[1].health] == [19, 19] and d.creatures[2].damage == 1,
			p.id + " DUEL-012 raw backlash bypasses " + enchantment)
		if enchantment == "LFGR": check(d._enchantment_count(1, "LFGR") == 1, "raw backlash keeps Lifeguard")
	for enchantment: String in (["", "REDR", "ETCH", "FDBK"] if p.id == "el1" else ["", "REDR", "ETCH", "ENBR", "LFGR"]):
		var h := _heroes()
		h[1].level = 1
		h[1].turns = 12
		h[1].enchantments = [enchantment] if enchantment in ["ETCH", "FDBK", "ENBR", "LFGR"] else []
		var d := _board(p, h, [{"card": "TIWR", "owner": 1, "enchantments": ["REDR"] if enchantment == "REDR" else []}])
		if d == null: continue
		check(d.end_phase(), p.id + " disturbance turn begins")
		check([d.heroes[0].health, d.heroes[1].health] == [20, 19] and d.creatures[2].damage == 0,
			p.id + " DUEL-012 raw disturbance bypasses " + enchantment)
		if enchantment == "LFGR": check(d._enchantment_count(1, "LFGR") == 1, "raw disturbance keeps Lifeguard")

func _reaction_order(p: ELProfile) -> void:
	var feedback := "FDBK" if p.id == "el1" else "LNRD"
	for reaction: String in ["REDR", "feedback", "ETCH", "combined"]:
		for protects in [false, true]:
			var h := _heroes(["ZAPP"])
			h[0].spec = "ATMF"
			h[0].spec_level = 20 if protects else 1
			h[0].luck = 3 if protects else 0
			h[0].enchantments = [feedback] if reaction == "feedback" else (["ETCH"] if reaction == "ETCH" else ([feedback, "ETCH"] if reaction == "combined" else []))
			var seed_value := 212 if protects else 10000
			var d := _board(p, h, [{"card": "TIWR", "owner": 0, "enchantments": ["REDR"] if reaction == "REDR" else []}], {"rng": seed_value})
			if d == null: continue
			var reference := d.search_copy()
			check((ELSpecs.roll(reference, 0, "ATMF") > 0) == protects, p.id + " reaction protection control")
			check(d.cast(0, 0), p.id + " reaction-order Zap")
			var expected := [20, 20]
			if reaction in ["feedback", "combined"]: expected[1] = 19
			elif not protects and reaction == "ETCH":
				expected[0] = 19
				expected[1] = 20 - (2 if p.id == "el2" else 1)
			check([d.heroes[0].health, d.heroes[1].health] == expected, p.id + " DUEL-011 approved reaction order: " + reaction + "/" + str(protects))
			check(d.creatures[2].damage == (1 if reaction == "REDR" else 0), p.id + " redirected recipient takes hit")
			check(d.rng_state == (seed_value if reaction in ["REDR", "feedback", "combined"] else reference.rng_state),
				p.id + " DUEL-011 redirected hit skips local rolls even with Resonance")
	var h := _heroes(["ZAPP"])
	h[0].spec = "WRBD"
	h[0].spec_level = 20
	h[0].luck = 3
	h[0].enchantments = [feedback]
	h[1].spec = "ATMF"
	h[1].spec_level = 20
	h[1].luck = 3
	var d := _board(p, h)
	if d == null: return
	var reference := d.search_copy()
	check(ELSpecs.roll(reference, 1, "ATMF") == 1, p.id + " feedback recipient protection control")
	check(d.cast(0, 0) and [d.heroes[0].health, d.heroes[1].health] == [20, 20] and d.rng_state == reference.rng_state,
		p.id + " DUEL-011 only final feedback recipient rolls protection, no local backlash")

func _resonance_layers(p: ELProfile) -> void:
	var multiplier := 2 if p.id == "el2" else 1
	var feedback := "LNRD" if p.id == "el2" else "FDBK"
	# Both the holder's overkill and the recipient's last health are bounded.
	for copies in [1, 2]:
		for foe_hp in [1, 20]:
			var h := _heroes()
			h[0].health = 3
			h[0].enchantments = ["ETCH"] if copies == 1 else ["ETCH", "ETCH"]
			h[1].health = foe_hp
			var d := _board(p, h)
			if d == null: continue
			check(d._damage(0, 8) == 3, p.id + " Resonance returns actual lethal health loss")
			var reflected: int = 3 * multiplier * (copies if p.id == "el1" else 1)
			check([d.heroes[0].health, d.heroes[1].health] == [0, maxi(0, foe_hp - reflected)], p.id + " Resonance caps overkill and preserves copy rule")
			d._check_winner()
			check(d.winner == (-1 if foe_hp == 1 else 1), p.id + " lethal Resonance settles draw/winner")
	for mastery: String in ["ATMF", "IRSK", "DRSK", "DRSL"]:
		var h := _heroes()
		h[0].enchantments = ["ETCH"]
		h[0].spec = mastery
		h[0].spec_level = 20
		h[0].luck = 3
		var d := _board(p, h)
		if d == null: continue
		var reference := d.search_copy()
		check(ELSpecs.roll(reference, 0, mastery) == 1, p.id + " Resonance immunity control " + mastery)
		check(d._damage(0, 4, mastery == "IRSK") == 0 and [d.heroes[0].health, d.heroes[1].health] == [20, 20], p.id + " prevented damage cannot resonate: " + mastery)
		check(d.rng_state == reference.rng_state, p.id + " prevented Resonance adds no RNG trials")
	var h := _heroes()
	h[0].enchantments = ["ETCH", feedback]
	h[0].spec = "WRBD"
	h[0].spec_level = 20
	h[0].luck = 3
	var d := _board(p, h, [{"card": "TIWR", "owner": 0, "enchantments": ["REDR"]}])
	if d != null:
		check(d._damage(0, 1) == 0 and [d.heroes[0].health, d.heroes[1].health] == [20, 20] and d.creatures[2].damage == 1,
			p.id + " Redirect takes precedence over Feedback, Resonance and local backlash")
		check(d.rng_state == 212, p.id + " completely redirected hit uses no local mastery RNG")
	h = _heroes()
	h[0].enchantments = [feedback, feedback, "ETCH"]
	h[1].enchantments = [feedback, "ETCH"]
	d = _board(p, h)
	if d != null:
		check(d._damage(0, 3) == 0 and [d.heroes[0].health, d.heroes[1].health] == [20, 14], p.id + " two Feedback copies deal two hits without either hero's Resonance looping")
		check(d.rng_state == 212, p.id + " redirected chain has no extra RNG")
	h = _heroes()
	h[0].enchantments = ["ETCH"]
	h[1].enchantments = ["ETCH"]
	d = _board(p, h)
	if d != null:
		check(d._damage(0, 0) == 0 and d.rng_state == 212, p.id + " zero damage produces no Resonance")
		check(d._damage(0, 1) == 1 and [d.heroes[0].health, d.heroes[1].health] == [19, 20 - multiplier], p.id + " opposing Resonance cannot recurse")
	# Both Feedback forms share the same order, including a mixed stack.
	for reactions: Array in [["FDBK", "ETCH"], ["LNRD", "ETCH"], ["FDBK", "LNRD", "ETCH"]]:
		for protects in [false, true]:
			h = _heroes()
			h[0].enchantments = reactions
			h[0].spec = "WRBD"
			h[0].spec_level = 20
			h[0].luck = 3
			h[1].spec = "ATMF"
			h[1].spec_level = 20 if protects else 1
			h[1].luck = 3 if protects else 0
			d = _board(p, h, [], {"rng": 212 if protects else 10000})
			if d == null: continue
			var reference := d.search_copy()
			var hits := reactions.size() - 1
			var suffered := 0
			for hit in hits:
				if ELSpecs.roll(reference, 1, "ATMF") == 0: suffered += 2
			check(d._damage(0, 2) == 0 and [d.heroes[0].health, d.heroes[1].health] == [20, 20 - suffered], p.id + " Feedback/Lunar Rod mixed stack only damages final recipient")
			check(d.rng_state == reference.rng_state, p.id + " Feedback/Lunar Rod rolls only recipient protection per copy")
	# Fallen heroes may have positive displayed health after a later heal.
	# Sending a secondary hit still lowers that health, but triggers nothing.
	for reaction: String in ["ETCH", "FDBK", "LNRD"]:
		h = _heroes()
		h[0].enchantments = [reaction]
		h[1].enchantments = ["ETCH", "FDBK", "LNRD"]
		h[1].health = 5
		h[1].spec = "RVVE"
		h[1].spec_level = 20
		h[1].luck = 3
		d = _board(p, h)
		if d == null: continue
		d.heroes[1].fallen = true
		var taken := d._damage(0, 2)
		var reflected := 2 * multiplier if reaction == "ETCH" else 2
		check(taken == (2 if reaction == "ETCH" else 0) and d.heroes[1].health == 5 - reflected and d.hero_fallen(1), p.id + " secondary " + reaction + " hit silently reduces healed fallen health")
		check(d.rng_state == 212, p.id + " fallen secondary recipient has no protection, mirror or Revival roll")
	# Reflection retains its old relative position before Revival. A reflected
	# backlash cannot take health from a holder already reduced to zero.
	for recipient_mastery: String in ["WRBD", "ATMF"]:
		h = _heroes()
		h[0].health = 1
		h[0].enchantments = ["ETCH"]
		h[0].spec = "RVVE"
		h[0].spec_level = 20
		h[0].luck = 3
		h[1].spec = recipient_mastery
		h[1].spec_level = 20
		h[1].luck = 3
		d = _board(p, h)
		if d == null: continue
		var reference := d.search_copy()
		check(ELSpecs.roll(reference, 1, recipient_mastery) == 1 and ELSpecs.roll(reference, 0, "RVVE") == 1, p.id + " reflection-before-Revival RNG control")
		d.searching = false
		check(d._damage(0, 8) == 1 and d.heroes[0].health == 15 and not d.hero_fallen(0), p.id + " lethal loss reflects only one before successful Revival")
		check(d.heroes[1].health == (20 if recipient_mastery == "ATMF" else 20 - multiplier) and d.rng_state == reference.rng_state,
			p.id + " reflected " + recipient_mastery + " resolves before Revival with unchanged trial order")
		var rolled: Array = d.history.filter(func(e: Dictionary) -> bool: return e.kind == "spec").map(func(e: Dictionary) -> String: return e.spec)
		check(rolled == [recipient_mastery, "RVVE"], p.id + " reflection/Revival mastery event order")
	if p.id != "el2": return
	for barriers in [1, 2]:
		for guard in [false, true]:
			h = _heroes()
			h[0].enchantments = ["ETCH", "ENBR"] if barriers == 1 else ["ETCH", "ENBR", "ENBR"]
			if guard: h[0].enchantments.append("LFGR")
			d = _board(p, h)
			if d == null: continue
			var taken := 2 if barriers == 1 and not guard else 0
			check(d._damage(0, 5) == taken and [d.heroes[0].health, d.heroes[1].health] == [20 - taken, 20 - 2 * taken], "Resonance uses only damage through layered Barrier/Lifeguard")
			check(d._enchantment_count(0, "LFGR") == (1 if guard and barriers == 2 else 0), "fully absorbed hero hit leaves unused Lifeguard")
	h = _heroes()
	h[0].enchantments = ["ETCH"]
	h[1].enchantments = ["LFGR", "ETCH", feedback]
	d = _board(p, h)
	if d != null:
		check(d._damage(0, 2) == 2 and [d.heroes[0].health, d.heroes[1].health] == [18, 20] and d._enchantment_count(1, "LFGR") == 0,
			"Lifeguard can prevent a reflected hit without recursive Feedback/Resonance")
	h = _heroes()
	h[0].enchantments = ["ETCH", feedback]
	h[1].enchantments = ["ENBR", "ETCH", feedback]
	d = _board(p, h)
	if d != null:
		check(d._damage(0, 5) == 0 and [d.heroes[0].health, d.heroes[1].health] == [20, 18], "Feedback recipient takes only post-barrier damage, without either Resonance triggering")

func _retained_rules(p: ELProfile) -> void:
	# The audit found these original behaviors, but they contradict the
	# descriptions. The user approved keeping forced rest, continuous forest
	# restrictions and coloured enchantment dormancy.
	if p.id == "el1":
		var d := _board(p, _heroes(["ENFL"]), [{"card": "TIWR", "owner": 0}])
		if d != null:
			check(d.toggle_attack(2) and d.cast(0, 2), "Enfeeblement retreat setup")
			check(not d.toggle_attack(2) and d.creatures[2].resting, "approved BLACK-ENFL-RETREAT gives no free wake")
	var h := _heroes(["FAIL", "FAIL"])
	h[1].enchantments = ["DNFR"]
	var forest := _board(p, h, [{"card": "GBAT", "owner": 0}])
	if forest != null:
		check(forest.toggle_attack(2) and forest.cast(0, 2) and forest.cast(0, 2), p.id + " forest power-loss setup")
		check(not forest.attacks.has(2), p.id + " approved BLACK-FOREST-WITHDRAW preserves forest prohibition")
	if p.id != "el2": return
	var plane := _board(p, _heroes(["LFGR"]), [{"card": "SMFX", "owner": 0}])
	if plane == null: return
	check(plane.cast(0, 2) and plane.plane_change(2, true), "Plane Lifeguard setup")
	check(plane._damage(2, 1) == 0 and plane._enchantment_count(2, "LFGR") == 1,
		"approved GREEN-PLANE-GUARD keeps dormant protection during ignored damage")
