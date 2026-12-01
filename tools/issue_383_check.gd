extends SceneTree
## Regression check for #383, both games: a Water Link (WTLK) is an
## enchantment on the creature it names, as its card says, and pays its
## caster. (The originals keep it in the caster's hero's list instead, a
## shortcut with side effects the port does not copy.)
##
## Rules:
## - the link sits in the creature's enchantment list, owned by the caster;
## - a disenchanting strike on the caster's hero leaves it;
## - a disenchanting strike on the linked creature breaks it;
## - a mass dispel removes it at the creature; Purify removes it there;
## - a save that kept it with the hero loads with it on the creature.
## Screen:
## - the hero's strip leaves the link out, the creature's strip shows it;
## - with Purify held, a click on the creature (whose only enchantment is the
##   link) opens its strip, and the link's icon there removes it.
##
##   godot --headless --path game --script ../tools/issue_383_check.gd
##
## Needs the games' files (user://profiles.json); a game without them is
## skipped. Settings are never written.

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1440, 900)
	await process_frame
	for edition: String in ["el1", "el2"]:
		await _edition(edition)
	print("ISSUE 383: %d failure(s)" % failures)
	quit(int(failures > 0))

func _edition(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: no %s files configured" % edition)
		view.queue_free()
		await frames(2)
		return
	var profile: ELProfile = view.profiles[edition]
	_rules(profile, edition)
	await _strip(view, profile, edition)
	view.queue_free()
	await frames(2)

# --- rules -----------------------------------------------------------------

func _duel(profile: ELProfile) -> ELDuel:
	var duel := ELDuel.new()
	duel.start(profile, 7, {})
	for id: int in duel.creatures.keys(): duel.creatures.erase(id)
	_turn(duel, 0)
	for hero: Dictionary in duel.heroes:
		hero.hand = []
		hero.hand_slots = []
		hero.hand_view = []
		hero.enchantments = []
		hero.spec = "NONE"
		hero.skills = {}
	_refill(duel)
	return duel

func _refill(duel: ELDuel) -> void:
	for hero: Dictionary in duel.heroes:
		hero.health = 30
		hero.maximum = maxi(int(hero.get("maximum", 30)), 30)
		hero.mana = 40

func _turn(duel: ELDuel, side: int) -> void:
	for i in 8:
		if duel.active_side() == side and duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
	_refill(duel)

func _summoned(duel: ELDuel, side: int, card: String) -> int:
	var known := duel.creatures.keys()
	duel._summon(side, card)
	for key: int in duel.creatures:
		if not known.has(key):
			duel.creatures[key].sick = false
			duel.creatures[key].resting = false
			return key
	return -1

func _cast(duel: ELDuel, card: String, target := -1, enchantment := -1) -> bool:
	var side := duel.active_side()
	duel._give_card(side, card)
	return duel.cast(duel.heroes[side].hand.size() - 1, target, enchantment)

func _fight(duel: ELDuel, attacker: int, blocker := -1) -> void:
	duel.toggle_attack(attacker)
	duel.end_phase()
	if blocker >= 0: duel.assign_block(blocker, attacker)
	duel.end_phase()

func _link(duel: ELDuel, id: int) -> Dictionary:
	var links := duel.water_links(id)
	return links[0] if links.size() == 1 else {}

func _rules(profile: ELProfile, edition: String) -> void:
	# On the creature, owned by its caster.
	var duel := _duel(profile)
	var bat := _summoned(duel, 0, "GBAT")
	var cast := _cast(duel, "WTLK", bat)
	var link := _link(duel, bat)
	check(cast and not link.is_empty() and duel.find_enchantment(int(link.id)) == bat and int(link.owner) == 0 and duel.heroes[0].enchantments.is_empty(),
		"%s #383: Water Link lies on the bat, owned by its caster (%s)" % [edition, duel.error])
	# A disenchanting strike on the caster's hero leaves it.
	var elemental := _summoned(duel, 1, "WTEL")
	_turn(duel, 1)
	_fight(duel, elemental)
	check(duel.creatures.has(bat) and not _link(duel, bat).is_empty() and int(duel.heroes[0].health) < 30,
		"%s #383: a disenchanting strike on the caster's hero leaves the link" % edition)
	# The link still pays its caster and brings the bat back.
	var health := int(duel.heroes[0].health)
	duel._kill(bat)
	check(int(duel.heroes[0].health) > health and duel.army(0).any(func(c: Dictionary) -> bool: return c.card == "GBAT"),
		"%s #383: the bat's death heals its caster and returns it" % edition)
	# A disenchanting strike on the linked creature breaks it.
	duel = _duel(profile)
	var tick := _summoned(duel, 0, "TIWR")
	_cast(duel, "SGHT", tick)
	_turn(duel, 1)
	bat = _summoned(duel, 1, "GBAT")
	_cast(duel, "WTLK", bat)
	_turn(duel, 0)
	duel.creatures[tick].resting = false
	_fight(duel, tick, bat)
	check(duel.creatures.has(bat) and _link(duel, bat).is_empty(),
		"%s #383: a disenchanting strike on the linked bat breaks the link" % edition)
	# A mass dispel removes it at the creature.
	duel = _duel(profile)
	bat = _summoned(duel, 0, "GBAT")
	_cast(duel, "WTLK", bat)
	var before := duel.history.size()
	var cleansed := _cast(duel, "CLSN")
	var shown: Array = duel.history.slice(before).filter(func(e: Dictionary) -> bool: return e.get("kind") == "disenchant" and e.get("card") == "WTLK").map(func(e: Dictionary) -> int: return int(e.target))
	check(cleansed and _link(duel, bat).is_empty() and shown == [bat],
		"%s #383: Cleanse removes the link at the bat (%s, %s)" % [edition, shown, duel.error])
	# Purify takes it on the creature.
	duel = _duel(profile)
	bat = _summoned(duel, 1, "GBAT")
	_turn(duel, 1)
	_cast(duel, "WTLK", bat)
	link = _link(duel, bat)
	_turn(duel, 0)
	var purified := not link.is_empty() and _cast(duel, "PRFY", bat, int(link.id))
	check(purified and _link(duel, bat).is_empty(), "%s #383: Purify removes the link (%s)" % [edition, duel.error])
	# A save from before 0.30.9 keeps the link with the caster's hero.
	duel = _duel(profile)
	bat = _summoned(duel, 0, "GBAT")
	_cast(duel, "WTLK", bat)
	link = _link(duel, bat)
	duel.creatures[bat].enchantments.erase(link)
	link.link = bat
	duel.heroes[0].enchantments.append(link)
	var loaded := ELDuel.new()
	var restored := loaded.restore(profile, {"format": "etherlords-duel", "version": 1, "state": JSON.parse_string(JSON.stringify(duel.snapshot()))})
	check(restored and loaded.find_enchantment(int(link.id)) == bat and not loaded._enchantment_by_id(bat, int(link.id)).has("link"),
		"%s #383: an older save's link moves onto its creature (%s)" % [edition, loaded.error])

# --- the strip ---------------------------------------------------------------

func _listed(view: Node, subject: int) -> Array:
	view.selected_creature = subject
	view._fill_strip()
	return view.rail.strip.items.filter(func(item: Dictionary) -> bool: return item.meta.has("enchantment")).map(func(item: Dictionary) -> String: return str(item.meta.card))

func _strip(view: Node, profile: ELProfile, edition: String) -> void:
	var players := [{"faction": "Blue", "level": 3, "cards": ELCatalog.available_cards(profile, "Blue").slice(0, 8)},
		{"faction": "Red", "level": 3, "cards": ELCatalog.available_cards(profile, "Red").slice(0, 8)}]
	view._start(edition, {"arena": ELDuelMatch.arenas(profile)[0], "adventure": true, "players": players})
	view.demo = false
	await frames(10)
	var duel: ELDuel = view.duel
	if duel == null or not view._human_turn():
		check(false, "%s: a battle for the strip checks starts on the player's turn" % edition)
		return
	var side := duel.active_side()
	for id: int in duel.creatures.keys(): duel._remove_creature(id, "unsummon")
	for hero: Dictionary in duel.heroes: hero.enchantments = []
	var bat := _summoned(duel, 1 - side, "GBAT")
	duel._enchant("WTLK", 1 - side, bat, ELCatalog.rule(profile, "WTLK"))
	var link := _link(duel, bat)
	await frames(4)
	view._refresh()
	check(not link.is_empty() and _listed(view, 1 - side).is_empty(), "%s #383: the caster's strip does not show the link (%s)" % [edition, _listed(view, 1 - side)])
	check(_listed(view, bat) == ["WTLK"], "%s #383: the linked bat's strip shows it (%s)" % [edition, _listed(view, bat)])
	# Purify in hand: the bat is a valid pick and its link can be removed there.
	duel.heroes[side].mana = 40
	duel._give_card(side, "PRFY")
	view.selection = duel.heroes[side].hand.size() - 1
	view.selected_creature = side
	view._target(bat)
	check(view.selected_creature == bat, "%s #383: with Purify held, a click on the bat opens its strip" % edition)
	check(view._removal_allowed(link), "%s #383: the link on the bat's strip can be chosen" % edition)
	view._remove_selected_enchantment(bat, int(link.id))
	check(_link(duel, bat).is_empty() and view.selection == -1, "%s #383: choosing it there dispels the link (%s)" % [edition, duel.error])
