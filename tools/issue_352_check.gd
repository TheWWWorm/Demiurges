extends SceneTree
## Player report #352 (both games): once the first target of Weird Exchange
## (TRAD) was chosen, the creatures it could destroy got no spell cursor and
## the phase box kept «Укажите свое создание» instead of the original's
## «Укажите создание». Every two-target spell or ability now aims its second
## step like the first: the spell cursor over that step's valid targets only,
## and the original prompt (T_SPELL_PARAM kind) of that step:
## - Weird Exchange (swap): own creature, then any creature (kind 1);
## - Ether Trade and its kin (trade): own creature, then an enchantment (10);
## - Body Exchange (exchange): own creature, then the own graveyard (8);
## - Pale Revival (pale_revival): a pale creature, then a graveyard (7);
## - the hero abilities Combine (a creature, 1), Burnout (a creature or
##   hero, 4) and Transfer Aspects (a creature, 1).
## Driven through a real duel.tscn view, as a click on the battlefield is.
##
##   godot --headless --path game --script ../tools/issue_352_check.gd
##
## Needs the original games' files (user://profiles.json). Nothing is saved.

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	for edition: String in ["el1", "el2"]:
		var view: Node = load("res://scenes/duel.tscn").instantiate()
		view.demo = true
		root.add_child(view)
		await process_frame
		if not view.profiles.has(edition):
			print("SKIP: %s files could not be mounted" % edition)
			view.queue_free()
			await process_frame
			continue
		await _edition(view, view.profiles[edition], edition)
		view.queue_free()
		await frames(3)
	print("ISSUE 352: %d failure(s)" % fails)
	quit(fails)

func _summoned(duel: ELDuel, side: int, card: String) -> int:
	var known := duel.creatures.keys()
	duel._summon(side, card)
	for key: int in duel.creatures:
		if not known.has(key):
			duel.creatures[key].sick = false
			duel.creatures[key].resting = false
			return key
	return -1

## The cursor the view itself picks over `id`.
func _cursor(view: Node, id: int) -> String:
	view.combat_hover = id
	view._update_cursor()
	return String(view.cursor_name)

func _reset(view: Node) -> void:
	view.selection = -1
	view.exchange_target = -1
	view.ability_selection.clear()
	view.selected_creature = -1
	view.inspect_graveyard = false
	view.combat_hover = -1

func _edition(view: Node, profile: ELProfile, edition: String) -> void:
	var players := [{"faction": "Green", "level": 3, "cards": ELCatalog.available_cards(profile, "Green").slice(0, 8)},
		{"faction": "Red", "level": 3, "cards": ELCatalog.available_cards(profile, "Red").slice(0, 8)}]
	view._start(edition, {"arena": ELDuelMatch.arenas(profile)[0], "adventure": true, "players": players})
	view.demo = false
	await frames(10)
	var duel: ELDuel = view.duel
	if duel == null or not view._human_turn():
		check(false, "%s: a battle starts on the player's turn" % edition)
		return
	var side := duel.active_side()
	var creature := "GROG" if profile.table("CombatCreatures").has("GROG") else String(profile.table("CombatCreatures").keys()[0])
	for id: int in duel.creatures.keys(): duel._remove_creature(id, "unsummon")
	var own := _summoned(duel, side, creature)
	var enemy := _summoned(duel, 1 - side, creature)
	duel.heroes[side].mana = 60
	await frames(30)
	var spells: Dictionary = profile.table("CombatSpells")
	var kind_text := func(kind: int) -> String: return view.param_prompt(kind, "\n")
	check(not kind_text.call(1).is_empty() and kind_text.call(1) != kind_text.call(2), "%s: the creature and own-creature prompts are original texts (%s / %s)" % [edition, kind_text.call(1).replace("\n", " "), kind_text.call(2).replace("\n", " ")])

	# Weird Exchange: own creature, then any creature.
	if spells.has("TRAD"):
		_reset(view)
		duel._give_card(side, "TRAD")
		view._cast_card(duel.heroes[side].hand.size() - 1)
		await frames(2)
		check(view.phase_caption() == kind_text.call(2), "%s TRAD: the first step asks for an own creature (%s)" % [edition, view.phase_caption().replace("\n", " ")])
		check(_cursor(view, own) == "spell" and _cursor(view, enemy) == "default", "%s TRAD: the first step aims at own creatures only" % edition)
		view._target(own)
		await frames(2)
		check(view.exchange_target == own, "%s TRAD: the sacrifice is chosen" % edition)
		check(view.phase_caption() == kind_text.call(1), "%s TRAD: the second step reads the original creature prompt (%s)" % [edition, view.phase_caption().replace("\n", " ")])
		check(view.phase_label.text == kind_text.call(1), "%s TRAD: the phase box shows it" % edition)
		check(_cursor(view, enemy) == "spell", "%s TRAD: an enemy creature is a lit second target" % edition)
		check(_cursor(view, own) == "spell", "%s TRAD: the sacrifice itself is accepted again, as the cast rule does" % edition)
		check(_cursor(view, 1 - side) == "default" and _cursor(view, side) == "default", "%s TRAD: heroes are no second target" % edition)
		var hand_size: int = duel.heroes[side].hand.size()
		view._target(enemy)
		await frames(2)
		check(duel.heroes[side].hand.size() == hand_size - 1 and view.selection < 0 and view.exchange_target < 0, "%s TRAD: the second click casts it (%s)" % [edition, duel.error])
		await frames(60)
		check(view.phase_caption() != kind_text.call(1), "%s TRAD: the prompt goes once cast" % edition)
		for id: int in duel.creatures.keys(): duel._remove_creature(id, "unsummon")
		own = _summoned(duel, side, creature)
		enemy = _summoned(duel, 1 - side, creature)
		duel.heroes[side].mana = 60
		await frames(30)

	# The enchantment trade spells: own creature, then an enchantment.
	for card: String in ["ETTD", "WHAS"]:
		if not spells.has(card) or ELCatalog.rule(profile, card).get("effect") != "trade": continue
		var mark := "HAST" if spells.has("HAST") else "BLSS"
		duel._mark(enemy, mark, 0, 0, {"owner": side})
		_reset(view)
		duel._give_card(side, card)
		view._cast_card(duel.heroes[side].hand.size() - 1)
		view._target(own)
		await frames(2)
		check(view.exchange_target == own and view.phase_caption() == kind_text.call(10), "%s %s: the second step asks for an enchantment (%s)" % [edition, card, view.phase_caption().replace("\n", " ")])
		check(_cursor(view, enemy) == "spell" and _cursor(view, own) == "default", "%s %s: the enchanted character is lit, the sacrifice is not" % [edition, card])
		_reset(view)

	# Body Exchange: own creature, then the own graveyard.
	if spells.has("BDEX") and ELCatalog.rule(profile, "BDEX").get("effect") == "exchange":
		duel.heroes[side].grave.append(creature)
		_reset(view)
		duel._give_card(side, "BDEX")
		view._cast_card(duel.heroes[side].hand.size() - 1)
		view._target(own)
		await frames(2)
		check(view.exchange_target == own and view.phase_caption() == kind_text.call(8), "%s BDEX: the second step asks for the own graveyard (%s)" % [edition, view.phase_caption().replace("\n", " ")])
		check(_cursor(view, side) == "spell" and _cursor(view, enemy) == "default", "%s BDEX: the own hero's graveyard is the lit second target" % edition)
		_reset(view)

	# Pale Revival (second game): a pale creature, then a graveyard.
	if spells.has("ORFT") and ELCatalog.rule(profile, "ORFT").get("effect") == "pale_revival":
		duel.creatures[own].plane = true
		duel.heroes[1 - side].grave.append(creature)
		_reset(view)
		duel._give_card(side, "ORFT")
		view._cast_card(duel.heroes[side].hand.size() - 1)
		view._target(own)
		await frames(2)
		check(view.exchange_target == own and view.phase_caption() == kind_text.call(7), "%s ORFT: the second step asks for a graveyard (%s)" % [edition, view.phase_caption().replace("\n", " ")])
		check(_cursor(view, 1 - side) == "spell", "%s ORFT: a graveyard holding a creature is the lit second target" % edition)
		_reset(view)
		duel.creatures[own].plane = false

	# Hero abilities with a second target.
	for row: Array in [["CMBN", 1, false], ["BROT", 4, true]]:
		var card: String = row[0]
		if not spells.has(card): continue
		duel._mark(side, card, 0, 0, {"owner": side})
		var ability := {}
		for item: Dictionary in duel.abilities(side):
			if item.get("enchantment_card") == card: ability = item
		if ability.is_empty() or not duel.can_use_ability(side, ability.key):
			print("SKIP: %s %s is not usable here" % [edition, card])
			continue
		_reset(view)
		view._select_ability(side, ability)
		view._target(own)
		await frames(2)
		check(int(view.ability_selection.get("first", -1)) == own, "%s %s: the sacrifice is chosen" % [edition, card])
		check(view.phase_caption() == kind_text.call(int(row[1])), "%s %s: the second step reads its own prompt (%s)" % [edition, card, view.phase_caption().replace("\n", " ")])
		check(_cursor(view, enemy) == "spell", "%s %s: an enemy creature is a lit second target" % [edition, card])
		check((_cursor(view, 1 - side) == "spell") == bool(row[2]), "%s %s: the enemy hero is %s" % [edition, card, "a lit target" if row[2] else "no target"])
		_reset(view)
