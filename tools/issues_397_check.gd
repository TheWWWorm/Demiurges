extends SceneTree
## #397: a card's cost on the battlefield and in the graveyard is its current
## cost, as in the hand: wardings raise it, a Lamia summoner lowers it.
## godot --headless --path game --script ../tools/issues_397_check.gd
const Fixtures := preload("res://../tools/duel_fixtures.gd")
var failures := 0
var checks := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _of_class(profile: ELProfile, kind: String) -> String:
	var spells := profile.table("CombatSpells")
	for code: String in spells:
		if spells[code].get("Class") == kind and int(spells[code].get("Cost", 0)) > 0 and not ELDuelCosts.artifact(profile, code): return code
	return ""

func _lamia(profile: ELProfile) -> String:
	var creatures := profile.table("CombatCreatures")
	for code: String in creatures:
		if code != "LMWD" and creatures[code].get("Race") == "Lamia" and int(profile.table("CombatSpells").get(code, {}).get("Cost", 0)) > 2: return code
	return ""

func _line(profile: ELProfile, card: String, now: int) -> String:
	return ELCombatTooltip.cost_line(profile, int(profile.table("CombatSpells")[card].Cost), now)

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.path_tracing = false
	view.path_tracing.set_enabled(false)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	check(view.profiles.has("el2"), "el2 assets are available")
	if view.profiles.has("el2"):
		var profile: ELProfile = view.profiles.el2
		var sorcery := _of_class(profile, "Sorcery")
		var lamia := _lamia(profile)
		check(not sorcery.is_empty() and not lamia.is_empty(), "el2 has a sorcery and a Lamia")
		var printed := int(profile.table("CombatSpells").ORSH.Cost)
		var duel := Fixtures.build(profile, {"heroes": [{"health": 30, "enchantments": ["LCWR", "GCWR", "LSWR"]},
			{"health": 30, "grave": ["ORSH", sorcery]}],
			"creatures": [{"card": "ORSH", "owner": 0}]})
		view._start("el2", {}, duel, 397)
		var raised := printed + 2 + printed
		check(duel.cost("ORSH") == raised, "both creature wardings raise a creature's cost (%d -> %d)" % [printed, duel.cost("ORSH")])
		var line := _line(profile, "ORSH", raised)
		check(view.card_tooltip("ORSH").contains(line), "the hand shows the raised cost (%s)" % line)
		check(view._creature_tip_text(2).contains(line), "#397: a creature on the battlefield shows the raised cost")
		check(view._grave_tooltip("ORSH").contains(line), "#397: a creature in the graveyard shows the raised cost")
		check(view._grave_tooltip("ORSH") == view.card_tooltip("ORSH"), "a graveyard card reads as the same card in the hand")
		var spell_line := _line(profile, sorcery, duel.cost(sorcery))
		check(duel.cost(sorcery) > int(profile.table("CombatSpells")[sorcery].Cost) and view._grave_tooltip(sorcery).contains(spell_line),
			"a sorcery warding's surcharge shows on a graveyard sorcery (%s)" % spell_line)
		# Without any modifier the cost line stays the plain printed cost.
		var plain := Fixtures.build(profile, {"heroes": [{"health": 30}, {"health": 30, "grave": ["ORSH"]}],
			"creatures": [{"card": "ORSH", "owner": 0}]})
		view._start("el2", {}, plain, 398)
		var bare := ELCombatTooltip.cost_line(profile, printed)
		check(view._creature_tip_text(2).contains(bare) and view._grave_tooltip("ORSH").contains(bare), "unmodified cards show the printed cost alone (%s)" % bare)
		# A Lamia summoner lowers every Lamia's cost, its own included.
		var discount := Fixtures.build(profile, {"heroes": [{"health": 30}, {"health": 30, "grave": [lamia]}],
			"creatures": [{"card": "LMWD", "owner": 1}]})
		view._start("el2", {}, discount, 399)
		var cheap := discount.cost(lamia)
		var cheap_line := _line(profile, lamia, cheap)
		check(cheap < int(profile.table("CombatSpells")[lamia].Cost) and view._grave_tooltip(lamia).contains(cheap_line),
			"a Lamia summoner's discount shows on a graveyard Lamia (%s)" % cheap_line)
		var own_line := _line(profile, "LMWD", discount.cost("LMWD"))
		check(view._creature_tip_text(2).contains(own_line), "the summoner's figure shows its current cost (%s)" % own_line)
	print("ISSUE 397: %d checks, %d failures" % [checks, failures])
	view.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
