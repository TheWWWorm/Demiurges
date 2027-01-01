extends SceneTree
## Expedition rules 20: a little stronger Diamanda, one Cast and one Death
## inscription for a spell. Journeys of rules 19 go on as they set out, and heroes of
## both are proved by the rules they walked under. Small decks no longer give
## more casts, and a daily road has three rules and often a deck of its own.
## Spell potency reaches what is used again each turn, and an enemy who keeps
## beating the same player comes to help instead.
##
##   godot --headless --path game --script ../tools/expedition_v20_check.gd -- --el2=<folder>

var source: ELProfile
var failures := 0
var checks := 0

func check(condition: bool, what: String) -> void:
	checks += 1
	if condition: return
	failures += 1
	printerr("FAIL: ", what)

func _arg(name: String, fallback := "") -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	source = ELProfile.new()
	if not source.mount("el2", _arg("el2")):
		print("SKIP: Etherlords II was not found: --el2=<folder>")
		quit(0)
		return
	_lady()
	_trials()
	_saved()
	_inscriptions()
	_echoes()
	_told()
	_small()
	_days()
	_rules_of_the_day()
	_words()
	_used_again()
	_helper()
	print("EXPEDITION VERSION 20: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

## A journey standing before the keeper.
func _before_her(version: int, difficulty := "standard") -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	check(run.create(source, str(ELExpeditionRun.starters(source)[1].id), 77, version, difficulty), "  a journey begins")
	run.shards.assign(ELExpeditionRun.SHARDS)
	run._reset(source, run.preset, 77, 4)
	run.current = str(run.route().back()[0].id)
	run.phase = "battle"
	return run

func _lady() -> void:
	var before := ELExpeditionEncounters.keeper(source, 1, 19)
	var now := ELExpeditionEncounters.keeper(source, 1)
	check(now.id == ELExpeditionEncounters.LADY_ID and now.id == before.id, "She is the Lady of Dragons still")
	check(int(now.level) > int(before.level) and int(now.health) > int(before.health), "She is stronger than before: level %d, %d life" % [now.level, now.health])
	var same := now.duplicate(true)
	same.level = before.level
	same.health = before.health
	check(same == before, "Her book, inscriptions and champion are as before")
	check(_before_her(20).guardian() == now, "A new journey meets her so")
	check(_before_her(19).guardian() == before, "A journey of rules 19 meets her as she was")
	check(not _before_her(18).guardian().get("scripts", []).is_empty(), "A journey of rules 18 meets her campaign self")

func _trials() -> void:
	for level: String in ELExpeditionTrials.LEVELS:
		var before := _before_her(19, level).guardian()
		var now := _before_her(20, level).guardian()
		check(int(now.health) > int(before.health) and int(now.level) >= int(before.level) and int(now.level) <= 20 and now.champion == before.champion, "On %s she is stronger than before" % level)

## The whole road to her, walked and won, so that every part of it can be saved.
func _walked(version: int) -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	check(run.create(source, str(ELExpeditionRun.starters(source)[1].id), 5, version), "  a journey begins")
	run.shards.assign(ELExpeditionRun.SHARDS)
	for step in 260:
		if run.finished(): break
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle":
			if run.act == 4 and run._nodes[run.current].kind == "boss": break
			var duel := run.build_battle()
			duel.phase = ELDuel.Phase.FINISHED
			duel.winner = 0
			duel.heroes[1].health = 0
			run.resolve_battle(duel)
		else:
			var open := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
			var easy := open.filter(func(option: Dictionary) -> bool: return option.id in ["skip", "leave", "skip_relic", "heal", "enter_guardian", "portal_enter"])
			run.choose(str((easy if not easy.is_empty() else open)[0].id))
	return run

## A saved journey keeps its rules, and its duel is the one it set out for.
func _saved() -> void:
	for version in [19, 20]:
		var run := _walked(version)
		check(run.phase == "battle" and run.opponent_at(run.current).id == ELExpeditionEncounters.LADY_ID, "The road of rules %d ends with her" % version)
		var again := ELExpeditionRun.new()
		check(again.restore_snapshot(source, JSON.parse_string(JSON.stringify(run.snapshot()))), "  rules %d are read back: %s" % [version, again.error])
		var duel := again.build_battle()
		check(duel != null and int(duel.heroes[1].health) == int(ELExpeditionEncounters.keeper(source, 1, version).health), "A saved journey of rules %d keeps its keeper" % version)

func _inscriptions() -> void:
	var card := "AVAS"
	for version in [19, 20]:
		var run := ELExpeditionRun.new()
		run.create(source, str(ELExpeditionRun.starters(source)[0].id), 9, version)
		run.deck.append(card)
		run._engrave(card, "cast:lash")
		check(run._can_engrave(card, "cast:quake") == (version < 20), "Rules %d: a second Cast inscription" % version)
		check(run._can_engrave(card, "death:sting"), "Rules %d: a Death inscription beside a Cast one" % version)
		run._engrave(card, "death:sting")
		check(ELExpeditionBuilds.fitting(source, "Blue", card, run.card_engravings(card), version).is_empty() == (version >= 20), "Rules %d: what two inscriptions leave room for" % version)

## The Echoing Bell and the Tomb Lantern repeat every inscription, whatever it does.
func _echoes() -> void:
	var card := "AVAS"
	for case: Array in [["echoing_bell", "cast"], ["tomb_lantern", "death"]]:
		for id: String in ELExpeditionBuilds.MARKS:
			var key := "%s:%s" % [case[1], id]
			if not ELExpeditionBuilds.valid(key): continue
			check(ELExpeditionBuilds.answers("Blue", [card] as Array[String], [case[0]] as Array[String], {card: [key]}).size() == 2, "%s repeats %s" % [case[0], key])
			check(ELExpeditionBuilds.useful(source, case[0], [card] as Array[String], {}, {card: [key]}), "%s is offered for %s" % [case[0], key])
		check(ELExpeditionContent.relic(source, case[0], true, true, true, true).description == ELExpeditionContent.relic(source, case[0], true, true, true).description, "%s reads as it always did" % case[0])

## A hero's account is walked again by its own rules; one that names none, as
## the server gives it back, by the rules it was asked for.
func _told() -> void:
	for version in [19, 20]:
		var run := ELExpeditionRun.new()
		run.create(source, str(ELExpeditionRun.starters(source)[1].id), 41, version)
		var hero := {}
		for step in 200:
			if run.act > 2 or run.phase == "lost": break
			if run.phase == "map": run.choose_node(run.available()[0])
			elif run.phase == "battle":
				run.take_win(6, 0)
				if not run.left_behind.is_empty() and hero.is_empty(): hero = run.left_behind.duplicate(true)
			else:
				var open := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
				# Whatever is inscribed comes first: the offers differ there.
				var marked := open.filter(func(option: Dictionary) -> bool: return option.has("inscription") or str(option.id).begins_with("engrave"))
				if not run.choose(str((marked if not marked.is_empty() else open)[0].id)): break
		check(not hero.is_empty(), "Rules %d: a hero stands at a gate" % version)
		if hero.is_empty(): continue
		var account: Dictionary = JSON.parse_string(JSON.stringify(hero.account))
		check(ELExpeditionRivals.group_of(account) == (20 if version >= 20 else 17), "Rules %d: the server keeps them apart" % version)
		var same := JSON.stringify(ELExpeditionWitness.walk(source, account, int(hero.act)), "", true) == JSON.stringify(hero.foe, "", true)
		check(same, "Rules %d: the account leads to the same hero" % version)
		account.erase("rules")
		var witness := ELExpeditionWitness.open(source, account, version)
		while not witness.done(): witness.step()
		check(JSON.stringify(witness.hero(int(hero.act)), "", true) == JSON.stringify(hero.foe, "", true), "Rules %d: so does what the server gives back" % version)

func _small() -> void:
	var deck: Array[String] = ["AVAS", "AVSC", "AVMK", "WLAR", "ZAPP", "HUNG"]
	for id: String in ["book_clasp", "restless_hourglass"]:
		for version in [19, 20]:
			check((ELExpeditionBuilds.extra_charges(deck, [id] as Array[String], version) > 0) == (version < 20), "Rules %d: %s and extra casts" % [version, id])
		var text := str(ELExpeditionContent.relic(source, id, true, true, true, true).description)
		check(not text.contains("charge") and not text.contains("заряд"), "%s promises none" % id)

func _day(twists: Array[String], deck := "", preset := "") -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	check(run.create(source, preset if not preset.is_empty() else str(ELExpeditionRun.starters(source)[0].id), 61, 20, "standard", {"daily": "2027-01-01", "twists": twists, "deck": deck}), "  a day %s %s begins: %s" % [twists, deck, run.error])
	return run

func _again(run: ELExpeditionRun) -> ELExpeditionRun:
	var again := ELExpeditionRun.new()
	return again if again.restore_snapshot(source, JSON.parse_string(JSON.stringify(run.snapshot()))) else null

func _days() -> void:
	var seen := {}
	var dealt := 0
	for day in 600:
		var date := Time.get_date_string_from_unix_time(1767225600 + day * 86400)
		var road := ELExpeditionDaily.road(source, date)
		check(road == ELExpeditionDaily.road(source, date) and road.twists.size() == 3, "  %s has one road" % date)
		check(road.twists[0] in ELExpeditionDaily.OMENS and road.twists[1] in ELExpeditionDaily.FAVOURS and road.twists[2] in ELExpeditionDaily.HARDSHIPS, "  an omen, a favour and a hardship")
		var before := ELExpeditionDaily.road(source, date, 19)
		check(before.seed == road.seed and before.difficulty == road.difficulty and before.deck.is_empty(), "  the server knows its seed and level")
		dealt += int(not road.deck.is_empty())
		for what: String in [road.deck if not road.deck.is_empty() else road.preset] + road.twists: seen[what] = true
	check(seen.size() == 12 + ELExpeditionDayDecks.DECKS.size() + ELExpeditionDaily.TWISTS.size(), "Every deck and rule has its day: %d" % seen.size())
	check(dealt > 340 and dealt < 460, "Two days of three deal a deck of their own: %d of 600" % dealt)
	for key: String in ELExpeditionDayDecks.DECKS:
		var row: Dictionary = ELExpeditionDayDecks.DECKS[key]
		var cards := ELExpeditionDayDecks.cards(key)
		check(cards.size() == 16 and row.pages.values().max() <= 4 and row.cover in cards, "%s is a deck of 16" % key)
		check(cards.all(func(card: String) -> bool: return source.table("CombatSpells").has(card)), "  of cards the game has")
		for card: String in row.get("marks", {}):
			var faction := str(ELDuelPresets.find(ELExpeditionRun.books(source), row.hero).faction)
			for mark: String in row.marks[card]: check(card in cards and mark in ELExpeditionBuilds.fitting(source, faction, card, [], 20), "  %s can carry %s" % [card, mark])
		var run := _day(["might", "ink", "dear"], key, row.hero)
		var again := _again(run)
		check(run.deck == cards and again != null and again.deck == cards and again.preset.day == key and again.engravings == run.engravings, "  and it is saved")
	var broken: Dictionary = JSON.parse_string(JSON.stringify(_day(["might", "ink", "dear"], "halos", "PNameUSD").snapshot()))
	broken.day_deck = "iron_guard"
	check(not ELExpeditionRun.new().restore_snapshot(source, broken), "Another hero's deck is not read back")

func _walk(run: ELExpeditionRun, kind: String) -> void:
	for step in 80:
		if run.finished() or (run.phase == "battle" and run._nodes[run.current].kind == kind): return
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle":
			var duel := run.build_battle()
			duel.phase = ELDuel.Phase.FINISHED
			duel.winner = 0
			duel.heroes[1].health = 0
			run.resolve_battle(duel)
		else:
			var open := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
			var easy := open.filter(func(option: Dictionary) -> bool: return option.id in ["skip", "leave", "skip_relic", "heal", "enter_guardian"])
			run.choose(str((easy if not easy.is_empty() else open)[0].id))

func _rules_of_the_day() -> void:
	var plain := _day([])
	_walk(plain, "boss")
	var usual := plain.build_battle()
	var foe := plain.opponent_at(plain.current)
	for twist: String in ELExpeditionDaily.TWISTS:
		var run := _day([twist] as Array[String])
		_walk(run, "boss")
		check(run.phase == "battle" and _again(run) != null, "The first act is walked and saved under %s" % twist)
		var duel := run.build_battle()
		var other := run.opponent_at(run.current)
		if duel == null: continue
		match twist:
			"ambush": check(duel.attacker == 1, "  opponents act first")
			"springs": check(range(2).all(func(side: int) -> bool: return int(duel.heroes[side].channels) == int(usual.heroes[side].channels) + 1), "  both have one more channel")
			"gates": check(int(other.health) == ceili(int(foe.health) * ELExpeditionDaily.GATES), "  the guardian has %d life, not %d" % [other.health, foe.health])
			"masters": check(int(other.level) == int(foe.level) + 1, "  the guardian is a level higher")
			"scholar": check(int(duel.heroes[0].level) == int(usual.heroes[0].level) + 2, "  the hero is two levels higher")
			"leader": check(int(run.champion.power) >= 2 and run.champion.card in run.deck, "  a champion from the start")
			"crowned": check(not (other.get("champion", {}) as Dictionary).is_empty(), "  the guardian brings a champion")
			"plenty": check(_day(["plenty"]).gold == _day([]).gold + ELExpeditionDaily.PLENTY, "  100 more gold")
			"poor": check(run.gold < plain.gold, "  less gold: %d, not %d" % [run.gold, plain.gold])
			"wings", "thirst", "blades":
				for side in 2: check(ELBattleBoons.shape(duel, side, "AVAS") != ELBattleBoons.shape(usual, side, "AVAS"), "  creatures of both change")

## The words an item explains, and the cards it works on.
func _words() -> void:
	for id: String in ELExpeditionContent.RELICS:
		var text := str(ELExpeditionContent.relic(source, id, true, true, true, true).description)
		var free := 0
		for word: Array in ELExpeditionKeywords.find(source, text):
			check(word[0] >= free and word[1] > 2 and not ELExpeditionKeywords.meaning(source, word[2]).is_empty() and not ELExpeditionKeywords.title(source, word[2]).is_empty(), "%s: the word %s" % [id, word])
			free = word[0] + word[1]
		if text.to_lower().contains("spell potency") or text.to_lower().contains("сила заклинаний"): check(id in ELExpeditionBuilds.REACHING, "%s shows its spells" % id)
	var run := _day([])
	for card: String in source.table("CombatSpells"):
		check(ELExpeditionBuilds.reaches(source, "harmony_fork", card, run) == ELBattleBoons.can_raise(source, card, true, true), "The fork marks %s rightly" % card)
	check(ELExpeditionBuilds.reaches(source, "war_drum", "STRT", run) and not ELExpeditionBuilds.reaches(source, "war_drum", "ZAPP", run), "The drum marks cheap creatures")

## Each use of what is cast once and used every turn is as strong as it was cast.
func _used_again() -> void:
	for version in [19, 20]:
		var more := 3 if version == 20 else 0
		var run := ELExpeditionRun.new()
		run.create(source, str(ELExpeditionRun.starters(source)[1].id), 9, version)
		for card: String in ELBattleBoons.REUSED:
			check(ELBattleBoons.can_raise(source, card, run.venomous(), run.fair()) == (version == 20), "Rules %d: potency and %s" % [version, card])
			var side := {"potency": 3, "venom": true}
			if run.fair(): side.reuse = true
			var duel := ELDuel.new()
			var books: Array = ELExpeditionRun.starters(source).slice(0, 2).map(func(row: Dictionary) -> Dictionary:
				return {"faction": str(row.faction), "deck": ELCatalog.STARTERS[str(row.faction)], "level": 8, "health": 60})
			check(duel.start(source, 7, {"players": books, "first_side": 0, "boons": [side, {}]}), "  a duel begins: " + duel.error)
			for hero: Dictionary in duel.heroes:
				hero.mana = 60
				hero.spec = "NONE"
			var foes: Array[int] = []
			for owner: int in [1, 1, 0]:
				foes.append(duel.next_id)
				duel._summon(owner, "FMFI")
				duel.creatures[foes[-1]].toughness = 40
			duel.heroes[0].grave.append("FMFI")
			duel.heroes[0].hand.append(card)
			duel.heroes[0].hand_slots.append(-1)
			check(duel.cast(duel.heroes[0].hand.size() - 1), "  %s is cast: %s" % [card, duel.error])
			var ability: Dictionary = duel.abilities(0).filter(func(row: Dictionary) -> bool: return row.get("enchantment_card", "") == card)[0]
			var life := [int(duel.heroes[0].health), int(duel.heroes[1].health)]
			var power := int(duel.creatures[foes[2]].power)
			var aim: Array = {"FRBL": [foes[0]], "RPST": [0, duel.heroes[0].grave.size() - 1], "BROT": [foes[2], foes[0]]}.get(card, [])
			var used := duel.use_ability(0, ability.key) if aim.is_empty() else duel.use_ability(0, ability.key, aim[0]) if aim.size() == 1 else duel.use_ability(0, ability.key, aim[0], aim[1])
			check(used, "  and used: " + duel.error)
			var told := [int(duel.heroes[0].health) - life[0], life[1] - int(duel.heroes[1].health), int(duel.creatures[foes[0]].damage), int(duel.creatures[foes[1]].damage)]
			var wanted: Array = {"LSHE": [2 + more, 0, 0, 0], "FRBL": [0, 0, 2 + more, 0], "RNST": [0, 0, 2 + more, 2 + more], "RPST": [0, 1 + more, 0, 0], "BROT": [0, 0, power + more, 0]}[card]
			check(told == wanted, "Rules %d: %s does %s, and should do %s" % [version, card, told, wanted])
			var text := ELBattleBoons.told(source, card, 3, true, run.fair())
			check(text.count("*") == (2 if more > 0 else 0), "  its text tells it: " + text)
			var back := ELDuel.new()
			check(back.restore(source, JSON.parse_string(JSON.stringify({"format": "etherlords-duel", "version": 1, "state": duel.snapshot()}))) and back.heroes == duel.heroes, "  and a saved duel keeps it: " + back.error)
		run.choose(run.choices()[0].id)
		while run.phase in ["discipline", "folio"]: run.choose(run.choices()[0].id)
		for step in 30:
			if run.phase == "battle": break
			if run.phase == "map": run.choose_node(run.available()[0])
			else: run.choose(str(run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))[-1].id))
		var fight := run.build_battle()
		check(fight != null and fight.setup.boons.all(func(row: Dictionary) -> bool: return row.has("reuse") == (version == 20)), "Duels of rules %d are set up so" % version)

func _fall(run: ELExpeditionRun) -> void:
	var duel := run.build_battle()
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 1
	duel.heroes[0].health = 0
	run.resolve_battle(duel)
	run.begun = 1000 + randi() % 100000
	ELExpeditionLegacy.note(run)

func _set_out(seed_value: int, version := 20) -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	check(run.create(source, str(ELExpeditionRun.starters(source)[1].id), seed_value, version, "standard", ELExpeditionLegacy.waiting(source)), "  a journey begins")
	run.selves.clear()
	while run.phase in ["boon", "discipline", "folio"]: run.choose(run.choices()[0].id)
	return run

func _stand_before(run: ELExpeditionRun, room: String) -> void:
	var from := {}
	for row: Array in run.route():
		for node: Dictionary in row:
			for next: String in node.next: from[next] = node.id
	var way: Array[String] = [room]
	while from.has(way[0]): way.push_front(from[way[0]])
	run.visited.assign(way)
	run.current = room
	run.phase = "battle"

## Three defeats by the same enemy on their return, and they come to help.
func _helper() -> void:
	ELExpeditionLegacy.path = "user://expedition-legacy-helper-%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	var first := _set_out(51)
	_stand_before(first, str(first.route()[2].filter(func(room: Dictionary) -> bool: return room.kind == "fight")[0].id) if first.route()[2].any(func(room: Dictionary) -> bool: return room.kind == "fight") else str(first.route()[0][0].id))
	var foe := str(first.opponent_at(first.current).id)
	_fall(first)
	for time in ELExpeditionRun.ADVICE_AFTER:
		var kept := ELExpeditionLegacy.nemesis(source)
		check(int(kept.get("losses", 0)) == time and str(kept.foe.id) == foe, "Defeat %d on their return is counted: %s" % [time, kept.get("losses", 0)])
		var run := _set_out(60 + time)
		check(run.phase == "map" and not run.advising() and not run._returning_room().is_empty(), "  they still wait on the road")
		_stand_before(run, run._returning_room())
		check(str(run.opponent_at(run.current).id) == foe, "  as the same enemy")
		_fall(run)
	check(int(ELExpeditionLegacy.nemesis(source).losses) == ELExpeditionRun.ADVICE_AFTER, "Three times they won again")
	check(_set_out(70, 19).phase == "map", "Rules 19 know no helper")
	var run := _set_out(71)
	check(run.phase == "adviser" and run.available().is_empty() and str(run.adviser().id) == foe, "They wait at the start of the next journey")
	check(not run.route().any(func(row: Array) -> bool: return row.any(func(room: Dictionary) -> bool: return run.returns_at(room.id))), "  and nowhere on the road")
	var offers := run.advice_cards()
	check(offers.size() in range(1, 4) and offers.all(func(card: String) -> bool: return card in run.nemesis.foe.cards), "  with cards of their own: %s" % str(offers))
	check(not run.advice().is_empty() and str(run.room_summary().description).contains(run.advice()), "  and advice")
	var again := ELExpeditionRun.new()
	check(again.restore_snapshot(source, JSON.parse_string(JSON.stringify(run.snapshot()))) and again.phase == "adviser" and again.advice_cards() == offers, "  after a restart too: " + again.error)
	ELExpeditionLegacy.note(run)
	check(not ELExpeditionLegacy.nemesis(source).is_empty(), "A journey given up before the meeting changes nothing")
	var life := run.max_health
	var copies := run.owned_copies(offers[0])
	check(run.choose("advice:" + offers[0]) and run.choose("back") and run.choose("advice:" + offers[0]), "  a card can be weighed first")
	check(again.restore_snapshot(source, JSON.parse_string(JSON.stringify(run.snapshot()))) and again.pending_card == offers[0], "  and the choice of its place is saved: " + again.error)
	check(run.choose("add") and run.phase == "map" and run.owned_copies(offers[0]) == copies + 1 and run.max_health == life + ELExpeditionRun.ADVICE_LIFE and run.health == run.max_health, "One card and the life are the hero's")
	check(again.restore_snapshot(source, JSON.parse_string(JSON.stringify(run.snapshot()))) and again.phase == "map" and not again.available().is_empty(), "  and the journey goes on: " + again.error)
	ELExpeditionLegacy.note(run)
	check(ELExpeditionLegacy.nemesis(source).is_empty(), "They are an enemy no longer")
	# Told to another player, the same journey leads to the same hero.
	var witness := ELExpeditionWitness.open(source, JSON.parse_string(JSON.stringify(ELExpeditionWitness.account(run))), 20)
	check(witness != null, "The journey can be told")
	while witness != null and not witness.done(): witness.step()
	check(witness != null and witness.run.deck == run.deck and witness.run.max_health == run.max_health, "  and is believed")
	# Beaten by them anew, somewhere else, they return as before.
	_stand_before(run, str(run.route()[0][0].id))
	_fall(run)
	check(int(ELExpeditionLegacy.nemesis(source).get("losses", 0)) == 0 and _set_out(72).phase == "map", "The next who wins starts from nothing")
	var lone := ELExpeditionRun.new()
	var wordless := run.nemesis.duplicate(true)
	wordless.losses = ELExpeditionRun.ADVICE_AFTER
	lone.create(source, str(ELExpeditionRun.starters(source)[1].id), 73, 20, "standard", {"nemesis": wordless})
	while lone.phase in ["boon", "discipline", "folio"]: lone.choose(lone.choices()[0].id)
	life = lone.max_health
	check(lone.choose("advice_leave") and lone.phase == "map" and lone.max_health == life + ELExpeditionRun.ADVICE_LIFE, "The life comes without a card as well")
	wordless.losses = -1
	check(ELExpeditionLegacy.checked(source, wordless).is_empty(), "A damaged count is not believed")
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
