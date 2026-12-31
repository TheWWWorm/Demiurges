extends SceneTree
## Player reports #486, #488, #489, #493, #494 and #499: effects and clips the
## duel screen left out.
##
## #486: a Stasis whose ether runs out is dispelled from its hero (Disenchant)
##       after the turn's Stasis sign; a paid one shows nothing of its own.
## #488: a creature that no cast or script puts into play (a jumper back from
##       the graveyard, a revival, a copy) enters in its own summon effect.
## #489: the first game's global spells show as a battle opens, in the map
##       battles they are cast for as well.
## #493: a creature that dies on arrival appears in its summon effect first,
##       takes its marks, and only then falls.
## #494: breaking a paralysis plays the rise, then LoseLife at the hero, in
##       the first game too.
## #499: Irritation hurts with BlackDamage in the first game too, as Madness.
##
##   godot --headless --path game --script ../tools/issues_486_499_check.gd
##
## Needs the original games' files (user://profiles.json). Nothing is saved.

var fails := 0
var log_: Array[Dictionary] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no original game files configured (user://profiles.json)")
		quit(0)
		return
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		if not paths.has(edition) or not profile.mount(edition, str(paths[edition])):
			print("SKIP: %s files are not available" % edition)
			continue
		var view: Node = await _open(edition)
		if view == null: continue
		for part: Callable in [_stasis, _jumpers, _revival, _dead_on_arrival, _paralysis, _irritation]:
			await _clear(view)
			await part.call(view, edition)
		if edition == "el1":
			await _clear(view)
			await _early_entrance(view)
		view.queue_free()
		await process_frame
		await process_frame
	await _globals()
	print("ISSUES 486-499: %d failure(s)" % fails)
	quit(fails)

func _settled(view: Node) -> bool:
	return not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
		and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning() and view._battle_cues.is_empty()

## Runs until the screen is idle; false when it never is (a stalled battle).
func _idle(view: Node, seconds := 15.0) -> bool:
	var from: float = view.elapsed
	while view.elapsed - from < seconds:
		view.ai_clock = -1000.0
		await process_frame
		if _settled(view): return true
	return false

func _open(edition: String, options := {}, code := "") -> Node:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await process_frame
		return null
	view.demo = false
	if code.is_empty():
		view._start(edition, options, null, 5)
		_listen(view)
	return view

func _listen(view: Node) -> void:
	log_.clear()
	view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
		var ids := []
		for models: Array in bindings.values():
			for model: Variant in models: ids.append(view.models.find_key(model))
		log_.append({"at": view.elapsed, "effect": effect, "ids": ids}))
	view.battle_audio.sound_requested.connect(func(path: String) -> void: log_.append({"at": view.elapsed, "sound": path.to_lower(), "ids": []}))

func _clear(view: Node) -> void:
	await _idle(view)
	var duel: ELDuel = view.duel
	for i in 12:
		if duel.phase == ELDuel.Phase.ATTACK and duel.attacker == 0: break
		duel.end_phase()
		await _idle(view)
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 40
		duel.heroes[side].spec = "NONE"
		duel.heroes[side].enchantments.clear()
		duel.heroes[side].grave.clear()
	view._sync_shown()
	log_.clear()

## The time an effect was first asked for (at the figure `id`, any when -1), or -1.
func _when(effect: String, id := -1) -> float:
	for entry: Dictionary in log_:
		if entry.get("effect") == effect and (id < 0 or entry.ids.has(id)): return entry.at
	return -1.0

func _heard(part: String) -> bool:
	return log_.any(func(entry: Dictionary) -> bool: return String(entry.get("sound", "")).contains(part))

func _to_turn(view: Node, side: int) -> void:
	for i in 6:
		if view.duel.attacker == side and view.duel.phase == ELDuel.Phase.ATTACK: return
		view.duel.end_phase()

func _add(view: Node, card: String, side: int) -> int:
	var duel: ELDuel = view.duel
	duel.console_action({"op": "creature", "side": side, "card": card})
	var id := duel.next_id - 1
	await _idle(view)
	if duel.creatures.has(id):
		duel.creatures[id].sick = false
	return id

func _stasis(view: Node, edition: String) -> void:
	var duel: ELDuel = view.duel
	duel._enchant("STSI", 0, 0, {"effect": "enchant"})
	await _idle(view)
	_to_turn(view, 1)
	await _idle(view)
	log_.clear()
	duel.heroes[0].mana = 20
	_to_turn(view, 0)
	check(await _idle(view), "%s #486: a paid Stasis turn settles" % edition)
	check(_when("BlueStasis", 0) >= 0.0 and _when("Draw", 0) < 0.0 and _when("Disenchant") < 0.0, "%s #486: a paid Stasis shows only the turn's sign" % edition)
	check(duel._enchantment_count(0, "STSI") == 1, "%s #486: it stays" % edition)
	_to_turn(view, 1)
	await _idle(view)
	log_.clear()
	duel.heroes[0].mana = 0
	_to_turn(view, 0)
	var listed_late := false
	var from: float = view.elapsed
	while _when("Disenchant") < 0.0 and view.elapsed - from < 8.0:
		listed_late = view.shown_hero(0).enchantments.size() == 1
		await process_frame
	check(await _idle(view), "%s #486: an unpaid Stasis turn settles" % edition)
	check(duel._enchantment_count(0, "STSI") == 0, "%s #486: an unpaid Stasis ends" % edition)
	check(_when("Disenchant", 0) > _when("BlueStasis", 0) + 0.5 and _when("BlueStasis", 0) >= 0.0 and _heard("disenchant"),
		"%s #486: with Disenchant at its hero after the Stasis sign (%.2f, %.2f)" % [edition, _when("BlueStasis", 0), _when("Disenchant", 0)])
	check(listed_late, "%s #486: the enchantment stays listed until then" % edition)

func _jumpers(view: Node, edition: String) -> void:
	var duel: ELDuel = view.duel
	var cards: Array = ["HOPR", "MNHP"] if edition == "el1" else ["MNHP", "MNHP"]
	duel.heroes[0].grave.assign(cards + ["TRSN", "TRSN", "TRSN"])
	var first := duel.next_id
	_to_turn(view, 1)
	var ids := [first, first + 1]
	check(ids.all(func(id: int) -> bool: return duel.creatures.has(id) and duel.creatures[id].owner == 0), "%s #488: both jumpers return" % edition)
	check(ids.all(func(id: int) -> bool: return view.models.has(id) and not view.models[id].visible), "%s #488: hidden until their summon effect shows them" % edition)
	var shown := {}
	var from: float = view.elapsed
	while shown.size() < 2 and view.elapsed - from < 8.0:
		await process_frame
		for id: int in ids:
			if not shown.has(id) and view.models.has(id) and view.models[id].visible: shown[id] = view.elapsed
	check(await _idle(view), "%s #488: the return settles" % edition)
	for i in 2:
		var effect: String = ELCombatEffects.Table.card_effects(view.profile, cards[i])[0]
		var at := _when(effect, ids[i])
		check(at >= 0.0 and shown.get(ids[i], -1.0) >= at, "%s #488: %s rises in %s (%.2f, shown %.2f)" % [edition, cards[i], effect, at, shown.get(ids[i], -1.0)])
	check(absf(float(shown.get(ids[0], 0.0)) - float(shown.get(ids[1], 9.0))) < 0.1, "%s #488: together, as in the original" % edition)

## Any other creature put into play by an effect takes the same path: here
## Body Exchange returns one, whose summon effect starts with the spell's.
func _revival(view: Node, edition: String) -> void:
	var duel: ELDuel = view.duel
	var given := await _add(view, "SPFG", 0)
	duel.heroes[0].grave.assign(["SPFG"])
	log_.clear()
	var id := duel.next_id
	var cast := duel.cast_free(0, "BDEX", [given, 0], true)
	check(cast and duel.creatures.has(id) and view.models.has(id) and not view.models[id].visible, "%s: a creature Body Exchange brings back is hidden at first (%s)" % [edition, duel.error])
	if not cast: return
	check(await _idle(view), "%s: Body Exchange settles" % edition)
	check(_when("GreenSummon", id) >= _when("PosSorcery", 0) - 0.05 and _when("PosSorcery", 0) >= 0.0 and view.models[id].visible,
		"%s: it rises in its summon effect with the spell's own effects (%.2f, %.2f)" % [edition, _when("PosSorcery", 0), _when("GreenSummon", id)])

## A Huntress can finish her entrance just before Fury of Nature lands.
## A console command in a replay can add her while the spell is in flight.
func _early_entrance(view: Node) -> void:
	var duel: ELDuel = view.duel
	await _add(view, "SPFG", 1)
	var id := duel.next_id
	if not duel.cast_free(0, "FRNT", [], true) or not duel.console_action({"op": "creature", "side": 0, "card": "WNHR"}) \
			or not duel.end_phase() or not view.models.has(id):
		check(false, "el1: a Huntress arrives during Fury of Nature (%s)" % duel.error)
		return
	# Finish the entrance before the spell timer regardless of frame rate.
	view._step_arrivals(true)
	var model: ELModel = view.models[id]
	check(model.clip == "usummon" and view.shown_creature(id).is_empty(), "el1: the earlier hit still holds the Huntress's stats")
	model._process(model.clip_seconds("usummon") + 0.1)
	var from: float = view.elapsed
	while view.elapsed - from < 10.0 and not view._ai_may_act():
		view.ai_clock = -1000.0
		await process_frame
	check(is_instance_valid(model) and model.clip != "usummon" and view._ai_may_act() and duel.active_side() == 1,
		"el1: the Huntress settles and the opponent can act once the earlier hit lands")

func _dead_on_arrival(view: Node, edition: String) -> void:
	var duel: ELDuel = view.duel
	duel._enchant("IMML", 0, 0, ELCatalog.rule(view.profile, "IMML"))
	await _idle(view)
	for skip: bool in [false, true]:
		log_.clear()
		var id := duel.next_id
		duel._give_card(0, "SPFG")
		duel.heroes[0].mana = 40
		var hand: int = duel.heroes[0].hand.rfind("SPFG")
		var cast := duel.cast(hand) if hand >= 0 else false
		check(cast and not duel.creatures.has(id) and duel.heroes[0].grave.has("SPFG"), "%s #493: Rage kills the summoned fingus in the rules (%s)" % [edition, duel.error])
		if not cast: return
		if skip:
			await process_frame
			view._skip_battle_presentation(true)
			check(await _idle(view, 5.0) and view._arrival_results.is_empty(), "%s #493: skipping it leaves nothing waiting" % edition)
			for i in 240:
				if not view.models.has(id): break
				await process_frame
			check(not view.models.has(id), "%s #493: and no figure behind" % edition)
			continue
		var seen := -1.0
		var dying := -1.0
		var from: float = view.elapsed
		while dying < 0.0 and view.elapsed - from < 14.0:
			view.ai_clock = -1000.0
			await process_frame
			if not view.models.has(id): break
			if seen < 0.0 and view.models[id].visible: seen = view.elapsed
			if view.models[id].get_meta("dying", false): dying = view.elapsed
		var summoned := _when("GreenSummon", id)
		check(summoned >= 0.0 and seen >= summoned, "%s #493: it appears in its summon effect (%.2f, %.2f)" % [edition, summoned, seen])
		check(_when("NegDefence", id) >= summoned and _when("PosAttack", id) >= summoned, "%s #493: takes the marks of Rage" % edition)
		check(dying > seen + 0.5 and seen >= 0.0, "%s #493: and falls only then (%.2f)" % [edition, dying])
		check(view.models.has(id) and view.models[id].clip == "udeath", "%s #493: with its death clip" % edition)
		check(await _idle(view), "%s #493: the battle goes on" % edition)

func _paralysis(view: Node, edition: String) -> void:
	var duel: ELDuel = view.duel
	for card: String in ["IMMB", "WNPZ"]:
		var id := await _add(view, "BEWK", 0)
		duel._enchant(card, 1, id, {"effect": "enchant"})
		duel.creatures[id].resting = true
		await _idle(view)
		duel.heroes[0].mana = 20
		log_.clear()
		var rose := {"clip": false}
		var used := duel.use_ability(id, "awaken" if card == "IMMB" else "unparalyze")
		var from: float = view.elapsed
		while view.elapsed - from < 1.0:
			await process_frame
			if view.models[id].clip == "uuntap": rose.clip = true
		check(used and await _idle(view), "%s #494: %s is thrown off (%s)" % [edition, card, duel.error])
		check(rose.clip and _heard("untap"), "%s #494: %s: the creature rises with its clip and sound" % [edition, card])
		check(_when("LoseLife", 0) >= 0.0 and _heard("loselife"), "%s #494: %s: LoseLife at the hero who pays" % [edition, card])

func _irritation(view: Node, edition: String) -> void:
	var duel: ELDuel = view.duel
	for card: String in ["IRRT", "MDNS"]:
		await _clear(view)
		var id := await _add(view, "BEWK", 0)
		duel._enchant(card, 1, id, {"effect": "enchant"})
		await _idle(view)
		log_.clear()
		_to_turn(view, 1)
		check(await _idle(view), "%s #499: the end of a turn with %s settles" % [edition, card])
		check(_when("BlackDamage", 0) >= 0.0 and _heard("blackdamage"), "%s #499: %s strikes its creature's hero with BlackDamage" % [edition, card])

## #489, in a map battle (the only ones global spells reach).
func _globals() -> void:
	var view: Node = await _open("el1", {}, "map")
	if view == null: return
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	var campaign := ELCampaign.new()
	campaign.load_campaign(view.profiles.el1, "Good")
	var row: Dictionary = campaign.scenarios[0].duplicate()
	row.campaign = "Good"
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	if map == null:
		check(false, "#489: a campaign map loads")
		return
	var opponent := -1
	for id: int in map.state.objects:
		var item: Dictionary = map.state.objects[id]
		if item.get("type") == "monster" and item.alive:
			opponent = id
			break
	var encounter := ELAdventureEncounter.new()
	if not encounter.prepare(map.state, map.state.main_hero, opponent):
		check(false, "#489: a battle is prepared (%s)" % encounter.error)
		return
	var side := encounter.player_side()
	var options: Dictionary = encounter.battle.setup.duplicate(true)
	options.players[side].global_effects = ["LGWR", "RLWP", "FRGF", "HSTL"]
	var battle := ELDuel.new()
	check(battle.start(encounter.battle.profile, 7, options), "#489: a battle with global spells starts (%s)" % battle.error)
	encounter.battle = battle
	map.director.encounter = encounter
	view._begin_encounter(map.state.main_hero, opponent)
	_listen(view)
	var snake := -1
	for id: int in battle.creatures:
		if battle.creatures[id].card == "TRSN": snake = id
	check(snake >= 2 and not view.models[snake].visible, "#489: the snake is not there yet")
	var health := int(battle.heroes[1 - side].health)
	var before: int = view.shown_health(1 - side)
	check(await _idle(view), "#489: the opening settles")
	check(_when("RedLightning", 1 - side) >= 0.0 and _heard("lightning"), "#489: Lightning Wrath strikes the opposing hero")
	check(before == health + 3 and view.shown_health(1 - side) == health, "#489: whose life drops with it (%d, %d)" % [before, health])
	check(_when("GreenSummon", snake) > _when("RedLightning"), "#489: then the snake rises in its summon effect")
	check(view.models[snake].visible, "#489: and stands there")
	check(_when("PosEnchantment", side) > _when("GreenSummon"), "#489: then Hostile Environment settles on its caster")
