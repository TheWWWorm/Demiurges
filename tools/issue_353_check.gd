extends SceneTree
## Player report #353 (both games): several Change of Command enchantments
## cast by both heroes on one creature swapped places on the enchantment
## strip as the creature changed hands, because the strip's sort (harmful
## first, see #297) judged them against the creature's current master. Now
## each enchantment keeps its slot through casts, control changes both ways,
## attacks, turn ends and a dispel; a new control enchantment joins after
## the older ones; and the strip's other enchantments keep their order.
##
## The viewer is the player's side. Its own creature is sorted (#297) and
## carries the player's enchantment, the rival's and control enchantments of
## both; the rival's creature, stolen back and forth, keeps cast order.
##
##   godot --headless --path game --script ../tools/issue_353_check.gd
##
## Needs the games' files (user://profiles.json); a game without them is
## skipped. Settings are never written.

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1440, 900)
	await process_frame
	for edition: String in ["el1", "el2"]:
		await _edition(edition)
	print("ISSUE 353: %d failure(s)" % failures)
	quit(int(failures > 0))

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning() and not view._melee_busy(): return

func _summoned(duel: ELDuel, side: int, card: String) -> int:
	var known := duel.creatures.keys()
	duel._summon(side, card)
	for key: int in duel.creatures:
		if not known.has(key):
			var c: Dictionary = duel.creatures[key]
			c.base = [1, 30]
			c.sick = false
			c.resting = false
			duel._refresh_stats(c)
			return key
	return -1

## The enchantment ids in the order the drawn strip shows them.
func _drawn(view: Node, subject: int) -> Array:
	view.selected_creature = subject
	view._fill_strip()
	var ids: Array = []
	for button: Control in view.rail.strip.buttons:
		if button.has_meta("enchantment"): ids.append(int(button.get_meta("enchantment")))
	return ids

func _first_card(profile: ELProfile, cards: Array) -> String:
	for card: String in cards:
		if profile.table("CombatSpells").has(card) and not ELCatalog.rule(profile, card).is_empty(): return card
	return ""

func _control_ids(duel: ELDuel, id: int) -> Array:
	var ids: Array = []
	if duel.creatures.has(id):
		for e: Dictionary in duel.creatures[id].enchantments:
			if e.card in ELCatalog.CONTROL: ids.append(int(e.id))
	return ids

func _end_turn(duel: ELDuel) -> bool:
	var a := duel.attacker
	for i in 10:
		if duel.attacker != a: return true
		if not duel.end_phase(): return false
	return duel.attacker != a

func _edition(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: no %s files configured" % edition)
		view.queue_free()
		await process_frame
		return
	var profile: ELProfile = view.profiles[edition]
	var players := [{"faction": "Red", "level": 3, "cards": ELCatalog.available_cards(profile, "Red").slice(0, 8)},
		{"faction": "Green", "level": 3, "cards": ELCatalog.available_cards(profile, "Green").slice(0, 8)}]
	view._start(edition, {"arena": ELDuelMatch.arenas(profile)[0], "adventure": true, "players": players})
	view.demo = false
	await _idle(view)
	var duel: ELDuel = view.duel
	if duel == null or not view._human_turn():
		check(false, "%s: a battle starts on the player's turn" % edition)
		view.queue_free()
		await process_frame
		return
	var own_card := _first_card(profile, ["CLFR", "AILK", "SGHT"])
	var foe_card := _first_card(profile, ["IRRT", "MDNS", "PALN"])
	if own_card.is_empty() or foe_card.is_empty() or not profile.table("CombatCreatures").has("GROG"):
		print("SKIP: %s lacks the cards of this check" % edition)
		view.queue_free()
		await process_frame
		return
	var me := duel.active_side()
	var foe := 1 - me
	check(view._displayed_side() == me, "%s: the screen is the player's side" % edition)
	for id: int in duel.creatures.keys():
		duel._remove_creature(id, "unsummon")
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 99
		duel.heroes[side].mana = 99
	var mine := _summoned(duel, me, "GROG")
	var theirs := _summoned(duel, foe, "GROG")
	var striker := _summoned(duel, me, "GROG")
	await _idle(view)
	var cast := func(side: int, card: String, target: int) -> bool:
		duel.heroes[side].mana = 99
		var done := duel.cast_free(side, card, [target], false)
		if not done: print("  (%s %s on %d: %s)" % [side, card, target, duel.error])
		return done
	var attack := func() -> bool:
		for i in 10:
			if duel.phase == ELDuel.Phase.ATTACK and duel.attacker == me: break
			duel.end_phase()
		if not duel.creatures.has(striker): return false
		duel.creatures[striker].sick = false
		duel.creatures[striker].resting = false
		if not duel.toggle_attack(striker): return false
		duel.end_phase()
		duel.end_phase()
		return true
	var dispel_latest := func(id: int) -> bool:
		var ids := _control_ids(duel, id)
		if ids.is_empty(): return false
		duel._remove_enchantment(id, int(ids[-1]))
		return true
	# [what, the action, "same" (no enchantment comes or goes), "arrive" or "leave"]
	var steps := [
		["the player's own enchantment on its creature", cast.bind(me, own_card, mine), "arrive"],
		["the rival's enchantment on it", cast.bind(foe, foe_card, mine), "arrive"],
		["the rival takes it with Change of Command", cast.bind(foe, "CHCM", mine), "arrive"],
		["the player takes it back", cast.bind(me, "CHCM", mine), "arrive"],
		["the player takes the rival's creature", cast.bind(me, "CHCM", theirs), "arrive"],
		["a turn ends", _end_turn.bind(duel), "same"],
		["the rival takes the player's creature again", cast.bind(foe, "CHCM", mine), "arrive"],
		["the rival takes its own creature back", cast.bind(foe, "CHCM", theirs), "arrive"],
		["a turn ends", _end_turn.bind(duel), "same"],
		["the player attacks", attack, "same"],
		["the player takes its creature back once more", cast.bind(me, "CHCM", mine), "arrive"],
		["the player takes the rival's creature again", cast.bind(me, "CHCM", theirs), "arrive"],
		["the player summons a creature", func() -> bool: return duel.cast_free(me, "GROG", [], false), "same"],
		["a turn ends", _end_turn.bind(duel), "same"],
		["the latest control on the player's creature is dispelled", dispel_latest.bind(mine), "leave"],
		["the latest control on the rival's creature is dispelled", dispel_latest.bind(theirs), "leave"],
		["a turn ends", _end_turn.bind(duel), "same"],
		["a turn ends", _end_turn.bind(duel), "same"],
	]
	var before := {mine: _drawn(view, mine), theirs: _drawn(view, theirs)}
	var owners := {mine: [], theirs: []}
	for step: Array in steps:
		var done: bool = step[1].call()
		await _idle(view)
		check(done, "%s: %s" % [edition, step[0]])
		for id: int in [mine, theirs]:
			if not duel.creatures.has(id):
				check(false, "%s: creature %d is still in play after %s" % [edition, id, step[0]])
				continue
			owners[id].append(int(duel.creatures[id].owner))
			var now := _drawn(view, id)
			var was: Array = before[id]
			var label := "%s: after %s, the %s creature's strip %s -> %s" % [edition, step[0], "player's" if id == mine else "rival's", was, now]
			var kept := now.filter(func(e: int) -> bool: return was.has(e))
			var old := was.filter(func(e: int) -> bool: return now.has(e))
			var ok := kept == old
			if step[2] == "same": ok = ok and now == was
			if step[2] == "arrive":
				# Every control enchantment keeps its slot; a new one joins after the older ones.
				var controls := _control_ids(duel, id)
				for e: int in was:
					if controls.has(e): ok = ok and now.find(e) == was.find(e)
				var shown_controls := now.filter(func(e: int) -> bool: return controls.has(e))
				ok = ok and shown_controls == controls
			check(ok, label)
			before[id] = now
	check(owners[mine].has(me) and owners[mine].has(foe) and owners[theirs].has(me) and owners[theirs].has(foe),
		"%s: both creatures changed hands both ways (%s, %s)" % [edition, owners[mine], owners[theirs]])
	view.queue_free()
	await process_frame
	await process_frame
