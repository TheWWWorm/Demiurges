extends SceneTree
## Drives the ordinary Duel screen and its deck editor with the Allods decks, in
## both games: listing, picking, editing, saving, starting against every race,
## several rounds, hot seat, quick save and load, replay, and Evil Islands
## switched off. Uses the installed files from user://profiles.json and
## user://allods.json; run it with a copy of the user folder.
##
##   godot --headless --path game --script ../tools/allods_duel_screen_check.gd [-- el1|el2]

const NAME := "ZZ Allods check"
var failures: Array[String] = []
var passed := 0
var view: Node
var ui: ELDuelScreen
var menu: ELFrontMenu

func check(ok: bool, what: String) -> bool:
	if ok: passed += 1
	else:
		failures.append(what)
		print("FAIL: ", what)
	return ok

func _initialize() -> void: _run.call_deferred()

func frames(count := 3) -> void:
	for i in count: await process_frame

func until(test: Callable, seconds := 40.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if test.call(): return true
		await process_frame
	return false

func _run() -> void:
	var before := ELAllodsProfile.settings()
	ELAllodsProfile.remember({"active": null, "enabled": null})
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await frames()
	var wanted := OS.get_cmdline_user_args()
	for edition: String in ["el1", "el2"]:
		if not view.profiles.has(edition) or (not wanted.is_empty() and not wanted.has(edition)): continue
		if not ELAllodsProfile.active(view.profiles[edition]):
			print("SKIP: Evil Islands not found")
			break
		await _edition(edition)
	ELAllodsProfile.remember({"active": before.get("active"), "enabled": before.get("enabled")})
	print("ALLODS DUEL SCREEN: %d passed, %d failed" % [passed, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _open(edition: String) -> void:
	if view.front_menu == null or view.profile == null or view.profile.id != edition or not view.front_menu.is_visible_in_tree():
		view._choose_game(edition)
		view.demo = false
		view._show_front_menu()
	menu = view.front_menu
	ui = menu.duel_ui
	menu.show_screen("duel")
	await frames()

func _edition(edition: String) -> void:
	print("== ", edition)
	var host: ELProfile = view.profiles[edition]
	var saved_path := ELMatchSave.quick_save_path(edition)
	var saved := FileAccess.get_file_as_bytes(saved_path) if FileAccess.file_exists(saved_path) else PackedByteArray()
	ELDuelPresets.delete_user(host, NAME)
	await _open(edition)
	var s := ui.state()
	s.level = 5 if edition == "el1" else 4
	s.rounds = 1
	s.filter = false
	ui.update_screen()
	var overlay := ELAllodsProfile.for_duels(host)
	check(overlay != null and ui.profile() == overlay and menu.profile == host, "the Duel screen reads the Allods tables, the menu keeps the game's own")
	_list(host, overlay)
	_books(overlay)
	await _editor(host, overlay)
	_limits(overlay)
	await _starts(edition, overlay)
	view.settings.values.visual_log = true
	await _match(edition)
	if edition == "el1": await _second_balance()
	else: await _round_deck(host, overlay)
	await _hot_seat(edition)
	if edition == "el2": await _replay()
	await _lobby(host)
	await _switched_off(edition, host)
	ELDuelPresets.delete_user(host, NAME)
	if saved.is_empty(): DirAccess.remove_absolute(ProjectSettings.globalize_path(saved_path))
	else:
		var file := FileAccess.open(saved_path, FileAccess.WRITE)
		file.store_buffer(saved)
		file.close()

func allods() -> Array:
	return ui.pool.filter(func(p: Dictionary) -> bool: return p.faction == "Allods")

func of(faction: String) -> Dictionary:
	var best := {}
	for p: Dictionary in ui.pool:
		if p.faction == faction and p.get("builtin", false) and int(p.resource_level) <= int(ui.state().level) and int(p.resource_level) > int(best.get("resource_level", 0)): best = p
	return best

func _list(host: ELProfile, overlay: ELAllodsProfile) -> void:
	var own := allods()
	check(own.size() == overlay.books.size() and own.size() >= 14, "every ready-made book is listed (%d)" % own.size())
	var plain := ELDuelPresets.shipped(host)
	check(ui.pool.slice(0, plain.size()).map(func(p: Dictionary): return p.id) == plain.map(func(p: Dictionary): return p.id), "the game's own presets keep their order")
	var s := ui.state()
	s.sort = ELDuelScreen.SORT_RACE
	var order: Array = []
	for row: Dictionary in ui.rows():
		if row.has("faction") and (order.is_empty() or order[-1] != row.faction): order.append(row.faction)
	check(order == ["Red", "Green", "Blue", "Black", "Allods"], "sorted by race the Allods come last: %s" % [order])
	s.filter = true
	check(ui.rows().slice(1).all(func(p: Dictionary) -> bool: return int(p.resource_level) == int(s.level)), "the level filter holds")
	s.filter = false
	for index in ui.rows().size():
		if ui.rows()[index].get("faction") != "Allods": continue
		for side in 2:
			ui.set_target(side)
			ui.choose_row(index)
			check(ui.pick(side).faction == "Allods", "a list click picks an Allods deck for side %d" % side)
			var first := ui.template(side)
			ui.change_portrait(side, 1)
			check(ui.template(side) != first and overlay.leaders.has(ui.template(side)), "the arrows change its hero")
		break
	check(ui.can_start(), "Allods against Allods can start")

## Playing an untouched deck from the ordinary screen is the tuned book itself.
func _books(overlay: ELAllodsProfile) -> void:
	for p: Dictionary in allods():
		var key := String(p.id).get_slice(":", 1)
		var got := ELDuelPresets.choice(overlay, p)
		var want := overlay.choice(key, int(p.level))
		check(ELDuelCosts.errors(overlay, p).is_empty(), "%s is legal: %s" % [key, ELDuelCosts.errors(overlay, p)])
		check(overlay.matches(got), "%s may be played" % key)
		check(got.cards == want.cards and got.get("skills") == want.get("skills") and got.hero == want.hero, "%s: cards, skills and hero as tuned" % key)
		var a: Array = got.get("formulas", []).duplicate()
		var b: Array = want.get("formulas", []).duplicate()
		a.sort()
		b.sort()
		check(a == b, "%s: runes as tuned %s %s" % [key, a, b])
		var left := ELAllodsDuel.new()
		var right := ELAllodsDuel.new()
		var foe := ELDuelPresets.choice(overlay, of("Red"))
		if check(left.start(overlay, 7, {"players": [got, foe], "first_side": 0}) and right.start(overlay, 7, {"players": [want, foe], "first_side": 0}), "%s starts: %s %s" % [key, left.error, right.error]):
			check(left.heroes[0].maximum == right.heroes[0].maximum and left.heroes[0].hand == right.heroes[0].hand and left.heroes[0].get("spell_uses") == right.heroes[0].get("spell_uses"), "%s: same life, hand and charges" % key)

func _editor(host: ELProfile, overlay: ELAllodsProfile) -> void:
	var el1 := host.id == "el1"
	ui.set_target(0)
	ui.new_preset()
	# In a window the pictures are taken first, behind the loading screen.
	await until(func() -> bool: return menu.screen == "duel_editor")
	await frames()
	if not check(menu.screen == "duel_editor", "New opens the editor"): return
	for i in 5:
		if ui.editor_preset().faction == "Allods": break
		ui.change_race(1)
	check(ui.editor_preset().faction == "Allods", "the race arrows reach the Allods")
	var races: Array = []
	for i in 5:
		races.append(ui.editor_preset().faction)
		ui.change_race(1)
	check(races.size() == 5 and races.count("Allods") == 1, "five races in turn: %s" % [races])
	ui.edit.preset.level = 8
	ui.edit.preset.resource_level = 5 if el1 else 4
	var choices := ui.spell_choices()
	check(choices.all(func(c: String) -> bool: return overlay.table("CombatSpells")[c].get("Color") in ["Allods", "White"]), "only Allods and neutral spells are offered")
	check(ui.artifact_choices().is_empty() and ui.rune_slot() == -1, "no runes without a card")
	check(not ELDuelCosts.duel_skills(overlay, "Allods").has("ARTF"), "no Artificer")
	var rune := "IS01+EF"
	var spell := "IS01"
	check(not ui.put_rune(0, "IREF"), "a rune needs its spell first")
	check(ui.act("add_spell", spell), "a spell")
	check(ui.put_rune(0, "IREF") and ui.editor_preset().artifacts == [rune], "then its rune")
	check(ui.act("add_spell", "IC07") and ui.put_rune(1, "IRRA") and ui.editor_preset().artifacts.has("IC07+RA"), "a creature takes one too")
	ui.act("remove_slot", 1)
	check(ui.editor_preset().artifacts == [rune], "and it goes with its card")
	check(ui.put_rune(0, "IRTG") and ui.put_rune(0, "IREF") and ui.editor_preset().artifacts == ["IS01+EF+EF+TG"], "several stand on one card: %s" % [ui.editor_preset().artifacts])
	check(ui.take_rune(0, "IREF") and ui.editor_preset().artifacts == ["IS01+EF+TG"], "and come off one by one")
	check(not ui.take_rune(0, "IRFI"), "only what is on it")
	while ui.put_rune(0, "IREF"): pass
	check(ELAllodsRunes.kinds(ui.editor_preset().artifacts[0]).size() == ELAllodsRunes.MOST and not ui.rune_refusal(0, "IRTG").is_empty(), "eight at most")
	await _full(el1, spell)
	ui.act("remove_slot", 0)
	check(ui.editor_preset().artifacts.is_empty(), "without its spell the runes go back")
	ui.act("add_spell", spell)
	ui.put_rune(0, "IREF")
	await _drag(el1, spell, rune)
	# Copies: the usual limit of the game.
	var copies := 1
	while copies < 20 and ui.act("add_spell", spell): copies += 1
	check(not ui.errors().is_empty() or copies < 20, "too many copies are refused or marked")
	ui.edit.preset = ELDuelPresets.normalize(ELDuelPresets.find(ui.pool, "allods:D02"))
	ui.edit.preset.name = NAME
	ui.act("remove_slot", 0)
	if el1:
		ui.act("add_spell", "CHNL" if choices.has("CHNL") else choices[0])
	else:
		ui.act("add_spell", choices[0])
	var bearer := ui.rune_layout().find_custom(func(code: String) -> bool: return not code.is_empty())
	var more := ELAllodsRunes.KINDS.keys().filter(func(kind: String) -> bool: return ui.rune_refusal(bearer, kind).is_empty())
	check(not more.is_empty() and ui.put_rune(bearer, more[0]) and ELAllodsRunes.kinds(ui.rune_code(bearer)).size() > 1, "one more rune on a tuned deck")
	for tab in (5 if el1 else 2):
		ui.select_tab(tab)
		await frames(1)
	check(ui.errors().is_empty(), "the edited deck is legal: %s" % [ui.errors()])
	var made: Dictionary = ui.editor_preset().duplicate(true)
	ui.name_edit.text = NAME
	ui.save_editor()
	await frames()
	check(menu.screen == "duel" and ui.pick(0).get("name") == NAME, "saved and picked")
	ui.refresh_pool()
	var again := ELDuelPresets.find(ui.pool, "user:" + NAME)
	check(not again.is_empty() and again.cards == made.cards and again.artifacts == made.artifacts and again.skills == made.skills and again.faction == "Allods" and again.get("hero") == made.hero, "the saved deck reads back the same")
	check(overlay.matches(ELDuelPresets.choice(overlay, again)), "and may be played")
	ui.open_editor(again, again.id)
	await frames()
	if el1:
		ui.cancel_editor()
		await frames()
		return
	ui.random_preset()
	check(ui.errors().is_empty(), "a random deck is legal: %s" % [ui.errors()])
	var seen := {}
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for i in 60:
		var level := 1 + i % 20
		var fresh := ELRandomDeck.make(overlay, level, "r", random, ELDuelPresets.races(overlay))
		seen[fresh.faction] = int(seen.get(fresh.faction, 0)) + 1
		check(ELDuelCosts.errors(overlay, fresh).is_empty() and overlay.matches(ELDuelPresets.choice(overlay, fresh)), "random %s deck %d: %s" % [fresh.faction, i, ELDuelCosts.errors(overlay, fresh)])
	check(seen.size() == 5, "random decks draw every race: %s" % [seen])
	ui.cancel_editor()
	await frames()

## Whatever the editor's rules let through a battle must take, up to the edges.
func _limits(overlay: ELAllodsProfile) -> void:
	var el1 := overlay.id == "el1"
	var foe := ELDuelPresets.choice(overlay, of("Red"))
	var table := overlay.table("CombatSpells")
	var own: Array = table.keys().filter(func(c: String) -> bool: return ELDuelCosts.spell_allowed(overlay, c, "Allods"))
	var cases := {}
	if el1:
		cases["one card"] = [own.slice(0, 1), 5]
		cases["fourteen cards"] = [own.slice(0, 14), 5]
		var many: Array = []
		for i in 15: many.append(own[3])
		cases["fifteen of one, over budget"] = [many, 1]
	else:
		var neutral: Array = own.filter(func(c: String) -> bool: return table[c].Color == "White")
		var four: Array = []
		for i in 16: four.append(neutral[i / 4])
		cases["neutral spells only"] = [four, 5]
		var mixed: Array = []
		for colour: String in ["Red", "Green", "Blue", "Black", "Allods", "White"]:
			mixed.append_array(table.keys().filter(func(c: String) -> bool: return table[c].get("Color") == colour and ELDuelCosts.spell_allowed(overlay, c, "Allods", 6)).slice(0, 2))
		while mixed.size() < 16: mixed.append(mixed[8])
		cases["sandbox with every race's spells"] = [mixed, 6]
	for name: String in cases:
		var p := ELDuelPresets.blank("Allods", cases[name][1])
		p.cards.assign(cases[name][0])
		for card: String in p.cards: p.runes.append(1 if el1 else 0)
		p.level = 5
		if name != "fifteen of one, over budget": check(ELDuelCosts.errors(overlay, p).is_empty(), "%s: the editor allows it %s" % [name, ELDuelCosts.errors(overlay, p)])
		var kept := ELDuelPresets.readable(overlay, p) if el1 else p
		var duel := ELAllodsDuel.new()
		check(not kept.is_empty() and duel.start(overlay, 5, {"players": [ELDuelPresets.choice(overlay, kept), foe], "first_side": 0}), "%s: and it can be played (%s)" % [name, duel.error])

## A spell with a choice pressed by the player whose turn it is.
func _press_choice(side: int, what: String) -> void:
	if not check(await until(func() -> bool:
		if view.hot_pending:
			var ok: BaseButton = view.options_host.buttons.get("MBOK") if view.options_host != null and view.options_host.is_visible_in_tree() else null
			if ok != null: ok.pressed.emit()
			return false
		if view.duel.phase == ELDuel.Phase.FINISHED: return false
		if view.duel.active_side() != side or view.duel.phase != ELDuel.Phase.ATTACK:
			if view._hot_seat() and view._human_turn(): view.duel.end_phase()
			return false
		return view._human_turn() and view.presentation.events.is_empty()), "%s: the player's turn comes" % what): return
	var hero: Dictionary = view.duel.heroes[side]
	hero.mana = 9
	hero.hand[0] = "IS11"
	view._refresh()
	view._cast_card(0)
	if not check(view.allods.tray.is_visible_in_tree(), "%s: the choice opens (%s)" % [what, view.duel._hand_cast_error(side, "IS11")]): return
	var held: int = hero.hand.size()
	view.allods.tray._choose(view.duel.island_commands(0)[0])
	await frames(5)
	check(view.duel.heroes[side].hand.size() == held and int(view.duel.heroes[side].mana) == 8, "%s: is paid for and gives the card" % what)

## The first game with the second game's card balance.
func _second_balance() -> void:
	view.settings.values.second_balance = true
	view._use_second_balance()
	await _open("el1")
	var changed := ELAllodsProfile.for_duels(view.profiles.el1)
	check(ui.profile() == changed and allods().filter(func(p: Dictionary) -> bool: return p.builtin).size() == changed.books.size(), "the decks are there with the second game's balance")
	if check(await _begin("allods:D06", of("Green").id), "and start"):
		check(view.duel is ELAllodsDuel and bool(view.duel.setup.get("second_balance", false)), "on that balance")
		await _turns(2)
		view._save_duel()
		await view._load_duel("el1")
		check(view.duel is ELAllodsDuel and view.duel_match != null, "and load again")
	view.settings.values.second_balance = false
	view._drop_battle()
	view.profile = view.profiles.el1
	view._use_second_balance()
	await _open("el1")

## The second game's exchange of a spell with the reserve between two rounds.
func _round_deck(host: ELProfile, overlay: ELAllodsProfile) -> void:
	var p := ELDuelPresets.normalize(ELDuelPresets.find(ui.pool, "allods:D02"))
	var rune: String = p.artifacts[0]
	var slot: int = p.cards.find(ELAllodsProfile.base(rune))
	p.reserve = {"IC01": 1}
	check(ELDuelPresets.save_user(overlay, p, NAME + " 2").is_empty(), "a deck with a reserve is saved")
	ui.refresh_pool()
	var stored := ELDuelPresets.find(ui.pool, "user:" + NAME + " 2")
	check(stored.get("hero") == p.hero and stored.get("reserve") == p.reserve, "with its hero and reserve")
	if check(await _begin("user:" + NAME + " 2", of("Red").id, 2), "it starts"):
		check(view.duel.setup.players[0].formulas.has(rune), "with its rune")
		view._surrender_round()
		await until(func() -> bool: return menu.is_visible_in_tree() and menu.screen == "duel_round")
		check(view._local_deck_sides() == [0], "the deck may be changed between the rounds")
		var deck := ELLocalRoundDeck.new(view.profile, view.duel, view.duel_match, 0)
		check(deck.swap_round_spell(slot, "IC01"), "a reserve spell takes a slot")
		var before: ELDuel = view.duel
		view._duel_round_closed(true)
		check(view._round_deck != null, "OK on the result opens the deck change")
		view._round_deck.accept()
		await until(func() -> bool: return view.duel != before)
		check(view.duel is ELAllodsDuel and view.duel != before, "the next round starts with it")
		check(not view.duel.setup.players[0].get("formulas", []).has(rune) and view.duel.setup.players[0].hero == p.hero, "without the rune of the spell taken out")
	view._drop_battle()
	view.profile = host
	ELDuelPresets.delete_user(host, NAME + " 2")
	await _open("el2")

## Twenty-four in one deck, eight on each of three equal cards.
func _full(el1: bool, spell: String) -> void:
	var kept: Dictionary = ui.editor_preset().duplicate(true)
	ui.select_tab(3 if el1 else 1)
	await frames()
	check(ui.act("add_spell", spell) and ui.act("add_spell", spell) and ui.act("add_spell", "IC07"), "more cards")
	# The clicked one of three equal cards gets it, not the first.
	check(ui.put_rune(2, "IRTG") and ui.rune_code(2) == "IS01+TG" and ui.rune_code(1) == spell, "on the card that was clicked")
	for slot in [1, 2]:
		for i in 9:
			if not ui.put_rune(slot, "IREF"): break
	check(ELAllodsProfile.stones(ui.editor_preset().artifacts).size() == ELAllodsProfile.RUNE_PLACES, "a deck holds %d" % ELAllodsProfile.RUNE_PLACES)
	check(not ui.put_rune(3, "IRRA") and ui.edit.rune_note.contains(str(ELAllodsProfile.RUNE_PLACES)), "and no more: %s" % ui.edit.get("rune_note"))
	check(ui.errors().is_empty() or not str(ui.errors()).contains("artifact"), "the rules agree: %s" % [ui.errors()])
	await frames()
	ui.edit.preset = kept
	ui.update_editor()

## The same by drag and drop: a spell from the list onto the book, then its
## rune onto the strip or a card, and the rune back.
func _drag(el1: bool, spell: String, rune: String) -> void:
	ui.edit.preset.artifacts.clear()
	ui.act("remove_slot", 0)
	ui.select_tab(0)
	await frames()
	check(ui.drop_carried({"source": "choice", "value": _offer(spell)}, _middle("book")), "a spell is dragged onto the book")
	check(ui.editor_preset().cards.has(spell), "and is in it")
	ui.select_tab(3 if el1 else 1)
	await frames()
	check(ui.drop_carried({"source": "choice", "value": _offer("IREF")}, _middle("strip")) and ui.editor_preset().artifacts == [rune], "a rune is dragged onto its strip")
	check(ui.drop_carried({"source": "choice", "value": _offer("IREF")}, _middle("book" if el1 else "cards", 0.1 if el1 else 0.2)) and ui.editor_preset().artifacts == [rune + "+EF"], "or onto the card: %s" % [ui.editor_preset().artifacts])
	for i in 2: check(ui.drop_carried({"source": "rune", "value": "IREF"}, _middle("choice")), "and dragged back")
	check(ui.editor_preset().artifacts.is_empty(), "to the last")
	check(ui.put_rune(ui.rune_slot(), "IREF"), "and put on again")

func _offer(value: String) -> int:
	for index in ui.right_items.size():
		if String(ui.right_items[index].value) == value: return index
	return -1

func _middle(zone: String, part := 0.2) -> Vector2:
	for row: Dictionary in ui.drop_zones:
		if row.zone == zone and is_instance_valid(row.control) and row.control.is_visible_in_tree(): return ui.canvas_point(row.control, row.control.size * part)
	return Vector2(-1, -1)

func _begin(a: String, b: String, rounds := 1) -> bool:
	var s := ui.state()
	s.picks = [a, b]
	s.portraits = [-1, -1]
	s.rounds = rounds
	ui.update_screen()
	var before: Variant = view.duel
	ui.start()
	return await until(func() -> bool: return view.duel != null and view.duel != before)

func _turns(count: int) -> void:
	for i in count:
		if view.duel == null or view.duel.phase == ELDuel.Phase.FINISHED: return
		for move in 12:
			var step: Dictionary = ELCombatSearch.think(view.duel)
			if step.is_empty() or not ELCombatSearch.apply(view.duel, step): break
			if view.duel.phase == ELDuel.Phase.FINISHED: return
		if view.duel.phase != ELDuel.Phase.FINISHED: view.duel.end_phase()
		await frames(4)

func _starts(edition: String, overlay: ELAllodsProfile) -> void:
	for foe: String in ["Red", "Green", "Blue", "Black", "Allods"]:
		for seat in 2:
			var other := of(foe)
			var pair := ["user:" + NAME, String(other.id)]
			if seat == 1: pair.reverse()
			if not check(await _begin(pair[0], pair[1]), "Allods against %s starts in seat %d" % [foe, seat]): continue
			var duel: ELDuel = view.duel
			check(duel is ELAllodsDuel and view.profile == overlay and view.duel_match != null and not duel.setup.has("allods_picks"), "%s: Allods rules within a Duel mode match" % foe)
			check(duel.setup.get("allods_opening", false) == (foe == "Allods"), "%s: opening ether only between two Allods" % foe)
			await _turns(6)
			view._surrender_round()
			view._drop_battle()
			view.profile = view.profiles[edition]
			await _open(edition)
	if check(await _begin(of("Red").id, of("Green").id), "two original races start"):
		check(view.duel is not ELAllodsDuel and view.profile == view.profiles[edition], "without Allods nothing of theirs is used")
	view._drop_battle()
	view.profile = view.profiles[edition]
	await _open(edition)

func _save_and_load(edition: String) -> void:
	await _turns(3)
	view._save_duel()
	var state: Dictionary = view.duel.snapshot()
	var file: Variant = JSON.parse_string(FileAccess.get_file_as_string(ELMatchSave.quick_save_path(edition)))
	check(file is Dictionary and file.state.heroes[0].hand == state.heroes[0].hand and int(file.state.turn_serial) == state.turn_serial, "the save has the cards and the turn")
	var others: bool = not view._human_turn()
	var played: int = view.duel_match.played
	var tallies: Array = view.duel_match.wins.duplicate()
	await _turns(2)
	var before: ELDuel = view.duel
	await view._load_duel()
	await frames()
	check(view.duel != before and view.duel is ELAllodsDuel and view.duel_match != null, "F9 returns to the Allods battle of the match")
	if view.duel_match != null: check(view.duel_match.played == played and view.duel_match.wins == tallies, "with its tallies")
	# The computer goes on at once where it was its turn, and may have ended it.
	var on: int = view.duel.turn_serial - state.turn_serial
	check(view.duel.heroes[0].hand.slice(0, state.heroes[0].hand.size()) == state.heroes[0].hand and on >= 0 and on <= int(others), "and its cards and turn (%d on)" % on)
	# From the menu, or from another battle, the same save opens.
	view._drop_battle()
	view.profile = view.profiles[edition]
	await view._load_duel(edition)
	check(view.duel is ELAllodsDuel, "and from outside a battle")

func _match(edition: String) -> void:
	if not check(await _begin("allods:D03", of("Black").id, 3), "three rounds start"): return
	await _press_choice(0, "against the computer")
	await _save_and_load(edition)
	var before: ELDuel = view.duel
	view._retry_battle()
	await frames()
	check(view.duel != before and view.duel is ELAllodsDuel and view.duel_match != null and view.duel_match.played == 0, "Retry deals the round again")
	for round in 3:
		await _turns(2)
		view._surrender_round()
		if not check(await until(func() -> bool: return menu.is_visible_in_tree() and menu.screen == "duel_round" or menu.screen == "duel_result"), "round %d shows its result (%s)" % [round + 1, menu.screen]): return
		check(view.duel_match.played == round + 1, "round %d is counted" % (round + 1))
		if round < 2:
			before = view.duel
			view._duel_round_closed(true)
			await until(func() -> bool: return view.duel != before)
			check(view.duel is ELAllodsDuel and view.duel.phase != ELDuel.Phase.FINISHED, "round %d begins" % (round + 2))
	for i in 3:
		if view.duel_match == null: break
		view._duel_round_closed(true)
		await frames()
	if menu.screen != "duel": view._duel_round_closed(false)
	await frames()
	check(menu.screen == "duel" and view.profile == view.profiles[edition] and view.duel == null, "back on the Duel screen (%s)" % menu.screen)

func _hot_seat(edition: String) -> void:
	await _open(edition)
	ui.start_hot_seat()
	await frames()
	ui.close_message()
	var s := ui.state()
	s.level = 5 if edition == "el1" else 4
	s.rounds = 1
	s.picks[0] = "allods:D01"
	ui.update_screen()
	ui.start()
	await frames()
	ui.close_message()
	s.picks[0] = "allods:D04"
	ui.update_screen()
	var before: Variant = view.duel
	ui.start()
	check(await until(func() -> bool: return view.duel != null and view.duel != before), "hot seat starts")
	check(view.duel is ELAllodsDuel and view._hot_seat() and view.duel_match != null and view.duel_match.hot_seat, "hot seat with two Allods decks")
	await frames(20)
	check(not String(view._handover_text(1)).is_empty(), "the screen is handed over by name")
	await _press_choice(0, "hot seat, player 1")
	await _press_choice(1, "hot seat, player 2")
	view._drop_battle()
	view.profile = view.profiles[edition]
	await _open(edition)
	ui.leave_hot_seat()
	menu.show_screen("duel")

## A match is recorded from its first command, so this one is never loaded.
func _replay() -> void:
	await _begin("allods:D03", of("Black").id)
	await _turns(5)
	view._surrender_round()
	await until(func() -> bool: return menu.is_visible_in_tree() and menu.screen == "duel_round")
	var recording: ELDuelRecording = menu.replay_ui.recording
	var written := recording.save(NAME) if recording != null else "none"
	check(recording != null and recording.complete() and written.is_empty(), "the match can be saved as a replay: %s" % written)
	view._duel_round_closed(true)
	await _open("el2")
	var path := ""
	for row: Dictionary in ELDuelRecording.list("el2"):
		if row.name == NAME: path = row.path
	if not check(not path.is_empty(), "the replay is listed"): return
	await view._begin_replay(path)
	await frames()
	if check(view.replay_player != null and view.duel is ELAllodsDuel, "an Allods replay opens"):
		var player: ELDuelReplayPlayer = view.replay_player
		var steps := 0
		while not player.done() and player.error.is_empty() and steps < 2000:
			player.step()
			steps += 1
			await process_frame
		check(player.error.is_empty(), "and runs without a difference: %s" % player.error)
		view._rewind_replay()
		check(view.duel is ELAllodsDuel, "and rewinds")
		view._close_replay()
	view._drop_battle()
	view.profile = view.profiles.el2
	ELAllodsProfile.remember({"active": false})
	var refused := ELDuelReplayPlayer.new()
	check(not refused.load_file(view.profiles.el2, path) and not refused.error.is_empty(), "without Evil Islands it says what is missing")
	ELAllodsProfile.remember({"active": null})
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await _open("el2")

## Online both sides need the same tables: no Allods there.
func _lobby(host: ELProfile) -> void:
	check(ELDuelPresets.shipped(host).all(func(p: Dictionary) -> bool: return p.faction != "Allods"), "the network lobby lists no Allods deck")
	check(ELDuelPresets.load_user(host).all(func(p: Dictionary) -> bool: return p.faction != "Allods"), "nor a player's own")
	ui.open_editor(of("Red"), of("Red").id, func(_id := "") -> void: pass)
	await frames()
	check(ui.editor_races() == ELDuelPresets.RACES, "its editor offers the four races")
	ui.edit.on_close = Callable()
	ui.cancel_editor()
	await frames()

func _switched_off(edition: String, host: ELProfile) -> void:
	# A save made with Allods, then Evil Islands goes away.
	await _open(edition)
	await _begin("allods:D01", of("Red").id)
	view._save_duel()
	view._drop_battle()
	view.profile = host
	ELAllodsProfile.remember({"active": false})
	await _open(edition)
	check(ui.profile() == host and allods().is_empty(), "switched off, no Allods deck is listed")
	check(ELDuelPresets.races(ui.profile()) == ELDuelPresets.RACES, "four races again")
	check(ui.rejected.all(func(entry: Variant) -> bool: return not str(entry).contains(NAME)), "a saved Allods deck is not reported as broken: %s" % [ui.rejected])
	check(ui.pick(0).is_empty() and ui.can_start(), "a picked deck that is gone counts as Random")
	await view._load_duel(edition)
	check(view.duel == null, "its save is refused")
	ELAllodsProfile.remember({"active": null, "enabled": null})
	await _open(edition)
	var full := ui.profile() as ELAllodsProfile
	var expansion := ELDuelPresets.normalize(ELDuelPresets.find(ui.pool, "allods:D12"))
	if check(full.lia and not expansion.is_empty(), "Lost in Astral is there"):
		check(ELDuelPresets.save_user(full, expansion, NAME + " LiA").is_empty(), "a deck with its cards is saved")
	ELAllodsProfile.remember({"active": null, "enabled": false})
	await _open(edition)
	check(ELDuelPresets.find(ui.pool, "user:" + NAME + " LiA").is_empty() and ui.rejected.has(NAME + " LiA.json"), "without them it is among the skipped presets")
	check(not ELDuelPresets.find(ui.pool, "user:" + NAME).is_empty(), "the others stay")
	var without := allods()
	check(not without.is_empty(), "without Lost in Astral the other decks stay (%d)" % without.size())
	for p: Dictionary in without:
		check(ELDuelCosts.errors(ui.profile(), p).is_empty() and (ui.profile() as ELAllodsProfile).matches(ELDuelPresets.choice(ui.profile(), p)), "%s without Lost in Astral" % p.id)
	ELAllodsProfile.remember({"active": null, "enabled": null})
	await _open(edition)
	check(not ELDuelPresets.find(ui.pool, "user:" + NAME + " LiA").is_empty(), "with them it is back")
	ELDuelPresets.delete_user(host, NAME + " LiA")
