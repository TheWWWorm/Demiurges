extends SceneTree
## Player report #357, both games: the enchantment strip ("Show
## enchantments") showed icons the originals never show.
##
## In both games the strip lists the entries an enchantment registers on its
## hero or creature when it comes into play. Fury (Kinetic Fury), the Pouch
## of Dust scroll, Mana Flash, the first game's Ash Storm and the second
## game's Pale Ripple register none: they take effect and stay in play, but
## no icon shows for them, and the strip's counter does not count them. Fog,
## Feedback and the second game's Ash Storm do show. The rules are unchanged:
## a second-game Cleansing still pays for every removable enchantment in
## play, Fury included.
##
##   godot --headless --path game --script ../tools/issue_357_check.gd [-- --shots=<folder>]
##
## With --shots (and a window, not --headless) the hero's strip is saved as
## a PNG. Needs the games' files (user://profiles.json); a game without them
## is skipped. Settings are never written.

var failures := 0
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	root.size = Vector2i(1440, 900)
	await process_frame
	for edition: String in ["el1", "el2"]:
		await _edition(edition)
	print("ISSUE 357: %d failure(s)" % failures)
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
	await _strip(view, view.profiles[edition], edition)
	view.queue_free()
	await frames(2)

func _cast(duel: ELDuel, card: String) -> bool:
	var side := duel.active_side()
	duel.heroes[side].mana = 40
	duel._give_card(side, card)
	return duel.cast(duel.heroes[side].hand.size() - 1)

func _listed(view: Node, subject: int) -> Array:
	view.selected_creature = subject
	view._fill_strip()
	return view.rail.strip.items.filter(func(item: Dictionary) -> bool: return item.meta.has("enchantment")).map(func(item: Dictionary) -> String: return str(item.meta.card))

func _held(duel: ELDuel, side: int) -> Array:
	return duel.heroes[side].enchantments.map(func(e: Dictionary) -> String: return String(e.card))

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
	duel.heroes[side].enchantments = []
	duel.heroes[1 - side].enchantments = []
	# Cast as a player casts them: Fury, Fog, Feedback and Ash Storm, and in
	# the second game Pale Ripple; the Pouch of Dust is a scroll's effect.
	var cast := ["FURY", "FOGG", "FDBK", "ASST"] + (["ORPL"] if edition == "el2" else [])
	for card: String in cast:
		check(_cast(duel, card), "%s: %s is cast (%s)" % [edition, card, duel.error])
	duel._enchant("PCDU", side, side, ELCatalog.rule(profile, "PCDU"))
	var held := _held(duel, side)
	check(held.has("FURY") and held.has("PCDU") and (edition == "el1" or held.has("ORPL")),
		"%s: the hero holds every enchantment cast (%s)" % [edition, held])
	# The casts' effects are not waited for: the screen shows the outcome.
	view._skip_battle_presentation()
	await frames(4)
	var listed := _listed(view, side)
	var expected := ["FOGG", "FDBK"] + (["ASST"] if edition == "el2" else [])
	var shown_all := expected.all(func(card: String) -> bool: return listed.has(card))
	check(shown_all and listed.size() == expected.size(),
		"%s #357: the hero's strip shows %s only (%s)" % [edition, expected, listed])
	for card: String in ["FURY", "PCDU", "ORPL"] + (["ASST"] if edition == "el1" else []):
		check(not listed.has(card), "%s #357: %s shows no strip icon" % [edition, card])
	view._refresh()
	await frames(2)
	var own: int = view._hud_left_side()
	var counts: Array = view.rail.counts[0] if own == side else view.rail.counts[1]
	check(int(counts[1]) == expected.size(), "%s #357: the Enchantments counter reads %d (%s)" % [edition, expected.size(), counts])
	# The rules still see every enchantment: Fury keeps the enemy aggressive,
	# and a second-game Cleansing pays for each removable one in play.
	var enemy := -1
	var known := duel.creatures.keys()
	duel._summon(1 - side, "TIWR")
	for id: int in duel.creatures:
		if not known.has(id): enemy = id
	check(enemy >= 0 and duel.has_flag(enemy, "Berserk"), "%s: Fury still makes the enemy's creatures aggressive" % edition)
	if edition == "el2":
		var removable := 0
		var fury_counted := false
		for e: Dictionary in duel.heroes[side].enchantments:
			if e.get("fixed", false): continue
			removable += 1
			if e.card == "FURY": fury_counted = true
		var surcharge := duel.second_surcharge("CLSN")
		check(surcharge == removable and fury_counted,
			"%s: Cleansing still pays for each removable enchantment in play, Fury included (%d, %d removable)" % [edition, surcharge, removable])
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		view.selected_creature = side
		view._refresh()
		view._fill_strip()
		await frames(6)
		var path := shots.path_join("%s_hero_strip.png" % edition)
		root.get_texture().get_image().save_png(path)
		print("SHOT: " + path)
	view.selected_creature = -1
