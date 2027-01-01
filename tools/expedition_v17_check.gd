extends SceneTree
## Rules 17: trials, inscriptions, the champion and the relics to build around.
## Nothing here reads or writes the player's checkpoint or records.
##
##   godot --headless --path game --script ../tools/expedition_v17_check.gd -- \
##     [--el2=<folder>] [--parts=books,trials,places,marks,champion,relics,themes,duel,life,armed,finals,figures,portal,nemesis,selves,guests,daily,tamper,old] \
##     [--baseline=<run.gd of 0.57.0>] [--rules=1,2,…]
##
## "old" walks the same journeys by rules 1-16 with the current code and with
## the kept file and compares every step.

const Fixture := preload("expedition_fixture.gd")
const ROOT := "user://expedition_v17_check"
var checks := 0
var failures := 0
var source: ELProfile
var hero := "ExpeditionFixtureRed"

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok and label.begins_with("  "): return
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + label.strip_edges())

func _arg(name: String, fallback := "") -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return fallback

## The game's own Expedition handlers without its battle scene, and a run that writes nothing.
class QuietView extends "res://src/duel/view.gd":
	func _ready() -> void: pass
	func _process(_delta: float) -> void: pass
	func _input(_event: InputEvent) -> void: pass
	func _unhandled_input(_event: InputEvent) -> void: pass
	func _exit_tree() -> void: pass
	func _refresh() -> void: pass
	func _notice(_message: String) -> void: pass
	func _start_expedition_battle(_fresh := false) -> void: pass

class QuietRun extends ELExpeditionRun:
	func persist() -> bool:
		error = ""
		return true

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var folder := ROOT + str(OS.get_process_id())
	if _arg("el2").is_empty(): source = Fixture.profile_at(folder)
	else:
		source = ELProfile.new()
		if source.mount("el2", _arg("el2")): hero = str(ELExpeditionRun.starters(source)[1].id)
		else: source = null
	check(source != null, "The profile mounts")
	if source != null:
		for part: String in _arg("parts", "books,trials,places,marks,champion,relics,themes,duel,life,armed,finals,figures,portal,nemesis,selves,guests,daily,tamper,old").split(","): await call("_" + part)
	if _arg("el2").is_empty(): Fixture.clean(folder)
	print("EXPEDITION VERSION 17: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _new(seed_value := 5, difficulty := "standard", act := 1) -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	check(run.create(source, hero, seed_value, 17, difficulty), "  a run begins")
	run.relics.assign([])
	run.study_path = "none"
	if act > 1: run._reset(source, run.preset, seed_value, act)
	run.phase = "map"
	return run

## From the very first choice, as a player begins.
func _fresh(seed_value: int) -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	check(run.create(source, hero, seed_value, 17, "standard"), "  a run begins")
	return run

func _json(value: Variant) -> Variant: return JSON.parse_string(JSON.stringify(value))

func _again(run: ELExpeditionRun) -> ELExpeditionRun:
	var back := ELExpeditionRun.new()
	return back if back.restore_snapshot(source, _json(run.snapshot())) else null

## A run walked by its own choices up to a room of `kind`.
func _reach(kind: String, event := -1, difficulty := "standard") -> ELExpeditionRun:
	for seed_value in 80:
		var run := ELExpeditionRun.new()
		if not run.create(source, hero, seed_value, 17, difficulty): return null
		for step in 60:
			if run.finished(): break
			if run.phase == "map":
				var open := run.available()
				var wanted := open.filter(func(id: String) -> bool: return run._nodes[id].kind == kind and (event < 0 or int(run._nodes[id].event) == event))
				run.choose_node(wanted[0] if not wanted.is_empty() else open[(seed_value + step) % open.size()])
				if not wanted.is_empty(): return run
				if run._nodes[run.current].kind == "boss": break
			elif run.phase == "battle": _win(run)
			else: run.choose(_easy(run))
	return null

func _easy(run: ELExpeditionRun) -> String:
	var open := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
	for option: Dictionary in open:
		if option.id in ["skip", "leave", "skip_relic", "heal"]: return option.id
	return str(open[0].id)

func _win(run: ELExpeditionRun) -> bool:
	var duel := run.build_battle()
	if duel == null: return false
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 0
	duel.heroes[1].health = 0
	return run.resolve_battle(duel)

func _option(run: ELExpeditionRun, prefix: String) -> Dictionary:
	for option: Dictionary in run.choices():
		if str(option.id).begins_with(prefix) and not bool(option.get("disabled", false)): return option
	return {}

func _creatures(run: ELExpeditionRun) -> Array:
	return run.deck.filter(func(card: String) -> bool: return ELExpeditionBuilds.is_creature(source, card))

# --- Parts -------------------------------------------------------------------

func _trials() -> void:
	var runs: Array[ELExpeditionRun] = []
	for key: String in ELExpeditionTrials.LEVELS: runs.append(_new(77, key))
	var routes := runs.map(func(run: ELExpeditionRun) -> Array: return run.route())
	check(routes.all(func(route: Array) -> bool: return route == routes[0]), "A trial never changes the seed's road")
	for act in range(1, 4):
		for level in range(1, runs.size()):
			var before := _new(77, ELExpeditionTrials.LEVELS[level - 1], act)
			var after := _new(77, ELExpeditionTrials.LEVELS[level], act)
			var harder := 0
			for id: String in after._nodes:
				var kind := str(after._nodes[id].kind)
				if kind not in ["fight", "elite", "boss"]: continue
				var a := before.opponent_at(id)
				var b := after.opponent_at(id)
				check(int(b.health) >= int(a.health) and int(b.level) >= int(a.level) and int(b.level) <= 20, "  no opponent gets weaker with a trial")
				harder += int(b != a)
				if level == 1: check((act <= 2) != (a == b), "  trial 1 touches the first two acts alone")
				if level == 2: check(a == b, "  trial 2 leaves opponents alone")
				if level in [3, 4]: check((kind == "boss") == (a == b) or (level == 4 and b.has("scripts")), "  trials 3 and 4 touch all but guardians")
				if level == 5: check((kind == "boss") != (a == b), "  trial 5 touches guardians only")
			if level in [3, 4, 5] or (level == 1 and act == 1): check(harder > 0, "Trial %d is felt in act %d" % [level, act])
	check(runs[1]._merchant_price(100) == runs[0]._merchant_price(100) and runs[2]._merchant_price(100) > runs[1]._merchant_price(100) and runs[6]._merchant_price(100) == runs[2]._merchant_price(100), "Trial 2 raises prices and stays")
	check(runs[2]._camp_life() < runs[1]._camp_life() and runs[6]._camp_life() == runs[2]._camp_life(), "Trial 2 shortens rests")
	var last := _new(77, "trial_6")
	var usual := _new(77, "trial_5")
	for index in ELExpeditionEncounters.FINALS.size():
		ELExpeditionEncounters.forced_finale = index
		last._reset(source, last.preset, 77, 1)
		usual._reset(source, usual.preset, 77, 1)
		var strong := last.guardian_at(3)
		var plain := usual.guardian_at(3)
		check(strong != plain and last.guardian_at(1) == usual.guardian_at(1), "Trial 6 changes the last guardian alone (%s)" % str(plain.id))
		check(int(strong.get("script_difficulty", -1)) == ELExpeditionTrials.WRATH if str(strong.id) in ELExpeditionEncounters.WRATHFUL else int(strong.level) == int(plain.level) + ELExpeditionTrials.WRATH, "  a last guardian fights at full strength")
	ELExpeditionEncounters.forced_finale = -1
	var bad := ELExpeditionRun.new()
	check(not bad.create(source, hero, 1, 17, "veteran") and not bad.create(source, hero, 1, 16, "trial_1"), "Each version knows only its own difficulties")
	check(bad.create(source, hero, 1, 16, "veteran"), "Rules 16 keep Veteran")
	ELExpeditionTrials.records_path = "user://expedition-records-check-%d.json" % OS.get_process_id()
	var won := _new(77, "trial_2")
	check(not ELExpeditionTrials.note(won) and ELExpeditionTrials.best(hero) == -1, "An unfinished run sets no record")
	won.phase = "won"
	check(ELExpeditionTrials.note(won) and ELExpeditionTrials.best(hero) == 2, "A won trial is recorded for its hero")
	won.difficulty = "standard"
	check(not ELExpeditionTrials.note(won) and ELExpeditionTrials.best(hero) == 2, "An easier win keeps the record")
	var file := FileAccess.open(ELExpeditionTrials.records_path, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	check(ELExpeditionTrials.records().is_empty(), "A damaged record file reads as none")
	DirAccess.remove_absolute(ELExpeditionTrials.records_path)

func _books() -> void:
	if _arg("el2").is_empty(): return
	var was := ELExpeditionRun.starters(source, 16)
	var now := ELExpeditionRun.starters(source)
	check(was == ELExpeditionRun.starters(source, 1) and was.size() == 4 and now.size() == 4, "Older rules keep the shipped books")
	for index in 4:
		var changed: bool = was[index].faction in ["Blue", "Green"]
		check((was[index] != now[index]) == changed, "%s: the starting book is %s" % [was[index].faction, "revised" if changed else "the shipped one"])
		check((was[index].cards != now[index].cards) == (was[index].faction == "Blue"), "  only the Kinets' pages change")
		check(int(now[index].skills.get("CONC", -1)) == 0, "  every hero knows basic Concentration")
		check(now[index].cards.size() == was[index].cards.size() and now[index].cards.all(func(card: String) -> bool: return now[index].cards.count(card) <= ELDuelCosts.EL2_COPIES), "  it is a legal book")
		for version: int in [16, 17]:
			var run := ELExpeditionRun.new()
			check(run.create(source, now[index].id, 11, version) and run.deck == (now if version == 17 else was)[index].cards and _again(run) != null, "  rules %d begin with their book and reopen" % version)
			run.choose(run.choices()[0].id)
			check(_again(run) != null, "  so they do after the first gift")

	_other_books()

## The books a hero opens on the road.
func _other_books() -> void:
	var all := ELExpeditionRun.books(source)
	var others := all.filter(func(row: Dictionary) -> bool: return row.has("opens"))
	check(all.size() == 12 and others.size() == 8 and ELExpeditionRun.books(source, 16) == ELExpeditionRun.starters(source, 16), "Every hero has two more books, older rules none")
	for book: Dictionary in others:
		var cards: Array = book.cards
		check(cards.size() >= ELExpeditionRun.MIN_DECK and cards.size() <= 16 and cards.all(func(card: String) -> bool: return cards.count(card) <= ELDuelCosts.EL2_COPIES and str(source.table("CombatSpells")[card].get("Rarity", "")) not in ["Rare", "Unique"]), "%s: a legal book of common spells" % book.id)
		for card: String in book.marks:
			var borne: Array = []
			for key: String in book.marks[card]:
				check(card in cards and ELExpeditionBuilds.fits(source, str(book.faction), card, key, borne), "  its inscription fits its page")
				borne.append(key)
		var run := ELExpeditionRun.new()
		check(not run.create(source, book.id, 11, 16), "  older rules refuse it")
		check(run.create(source, book.id, 11) and run.deck == cards and run.engraving_count() == book.marks.size() and _again(run) != null, "  it begins and reopens: " + run.error)
		var raw: Dictionary = run.snapshot()
		if book.marks.is_empty(): raw.engravings = {cards[0]: ["cast:insight"]}
		else: raw.engravings = {}
		check(not ELExpeditionRun.new().restore_snapshot(source, _json(raw)), "  other inscriptions at the start are refused")
		while run.phase in ["boon", "discipline"]: run.choose(run.choices()[0].id)
		run.choose("folio_keep")
		var later := _again(run)
		check(run.phase == "map" and later != null and later.engravings == run.engravings, "  so it does after the first gifts")
		run.choose_node(run.available()[0])
		check(run.phase != "battle" or run.build_battle() != null, "  its first room opens")
	ELExpeditionTrials.records_path = "user://expedition-books-check-%d.json" % OS.get_process_id()
	var mine := str(all[0].id)
	var books := all.filter(func(row: Dictionary) -> bool: return ELExpeditionBooks.hero_of(row.id) == mine)
	var open := func() -> Array: return books.map(func(row: Dictionary) -> bool: return ELExpeditionBooks.is_open(row))
	check(open.call() == [true, false, false], "Only the first book is open at first")
	var walker := ELExpeditionRun.new()
	walker.create(source, mine, 11)
	check(ELExpeditionTrials.note_act(walker).is_empty() and open.call() == [true, false, false], "The first act opens nothing")
	walker.act = 2
	check(ELExpeditionTrials.note_act(walker) == [books[1].id] and open.call() == [true, true, false], "The first guardian's fall opens the second book")
	check(ELExpeditionTrials.note_act(walker).is_empty(), "It is told once")
	walker.create(source, books[1].id, 11)
	walker.act = 3
	check(ELExpeditionTrials.note_act(walker) == [books[2].id] and open.call() == [true, true, true], "Any of the hero's books opens the third")
	check(not ELExpeditionBooks.is_open(all.filter(func(row: Dictionary) -> bool: return row.has("opens") and row.faction != all[0].faction)[0]), "Other heroes open their own")
	walker.phase = "won"
	check(ELExpeditionTrials.note(walker) and ELExpeditionTrials.records() == {books[1].id: 0} and ELExpeditionTrials.best_of(mine) == 0 and ELExpeditionTrials.reached(mine) == 3, "A win is kept for its book and counts for its hero")
	# The start screen: closed books can be read, not taken.
	DirAccess.remove_absolute(ELExpeditionTrials.records_path)
	walker.create(source, mine, 11)
	walker.act = 2
	ELExpeditionTrials.note_act(walker)
	var screen := ELExpeditionScreen.new()
	root.add_child(screen)
	screen.build(source)
	screen.show_run(null)
	var starts: Array[String] = []
	screen.started.connect(func(id: String, _seed: int, _level: String): starts.append(id))
	for index in 3:
		(screen.find_child("Book_" + str(books[index].id), true, false) as Button).pressed.emit()
		var begin := screen.find_child("Commit", true, false) as Button
		check(screen._preset().id == books[index].id and begin.disabled == (index == 2), "Book %d is shown and %s" % [index, "closed" if index == 2 else "open"])
		check(screen._dock.find_children("Page_*", "", true, false).filter(func(page: Node) -> bool: return not page.is_queued_for_deletion()).size() == books[index].cards.size(), "  with all its pages below")
		screen._begin()
		if screen._dialog.visible: (screen.find_child("DialogConfirm", true, false) as Button).pressed.emit()
	check(starts == [books[0].id, books[1].id], "Only open books begin a run (%s)" % [starts])
	screen._choose_book(1)
	screen._choose_starter(1)
	check(screen._book == 0 and screen._preset().id == screen._starters[1].id, "Another hero starts from their first book")
	screen.queue_free()
	DirAccess.remove_absolute(ELExpeditionTrials.records_path)
	_opening_moment(mine, books[1])

## The first guardian falls in the game itself: the book opens and the player is told.
func _opening_moment(mine: String, second: Dictionary) -> void:
	var view := QuietView.new()
	var run := QuietRun.new()
	run.create(source, mine, 11)
	view.profiles = {"el2": source}
	view.profile = source
	view.demo = false
	view.expedition_run = run
	view.menu = PanelContainer.new()
	view.add_child(view.menu)
	view.front_layer = CanvasLayer.new()
	view.add_child(view.front_layer)
	root.add_child(view)
	view._open_expedition()
	var told := func() -> String:
		var words := view._expedition_screen._notice.find_children("*", "Label", true, false).filter(func(label: Node) -> bool: return not label.is_queued_for_deletion())
		return words[-1].text if view._expedition_screen._notice.visible and not words.is_empty() else ""
	for step in 300:
		if run.act > 1 or run.finished(): break
		if run.phase == "map": view._expedition_node(run.available()[0])
		elif run.phase == "battle":
			var battle := run.build_battle()
			battle.phase = ELDuel.Phase.FINISHED
			battle.winner = 0
			battle.heroes[1].health = 0
			run.resolve_battle(battle)
			view._expedition_checkpoint()
		else: view._expedition_choice(run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))[0].id)
		if run.act == 1: check(not ELExpeditionBooks.is_open(second) and told.call().is_empty(), "  nothing opens before the guardian falls")
	check(run.act == 2 and ELExpeditionBooks.is_open(second), "Reaching the second act in the game opens the book (act %d, %s)" % [run.act, run.phase])
	check(told.call().contains(ELExpeditionBooks.title(source, second.id)), "  and says so: " + told.call())
	view.queue_free()
	DirAccess.remove_absolute(ELExpeditionTrials.records_path)

func _places() -> void:
	for seed_value in 60:
		for act in range(1, 4):
			var run := _new(seed_value, "standard", act)
			var events := run._nodes.values().filter(func(room: Dictionary) -> bool: return room.kind == "event").map(func(room: Dictionary) -> int: return int(room.event))
			var builders := events.filter(func(event: int) -> bool: return event in [ELExpeditionRun.ENGRAVER_EVENT, ELExpeditionRun.HANDLER_EVENT])
			var least := mini(events.size(), 2 if act == 1 else 1)
			var different := {}
			for event: int in builders: different[event] = true
			check(different.size() >= least, "  seed %d act %d holds the engraver or the handler (%s)" % [seed_value, act, events])
			check(act == 1 or events.size() < 2 or ELExpeditionRun.CART_EVENT in events, "  seed %d act %d holds the motley cart (%s)" % [seed_value, act, events])
	check(failures == 0, "Every act has a place to build the book, the first one both")

func _marks() -> void:
	for faction: String in ELDuelPresets.RACES:
		for key: String in ELExpeditionBuilds.keys():
			var spell := ELExpeditionBuilds.called(faction, key)
			if _arg("el2").is_empty(): continue
			check(spell.is_empty() or not ELCatalog.rule(source, spell).is_empty(), "  %s %s casts a spell the rules know" % [faction, key])
			for card: String in source.table("CombatSpells"):
				if not ELExpeditionRun._valid_card(source, card, faction): continue
				if ELExpeditionBuilds.fits(source, faction, card, key, []):
					var problem := ELBattleBoons.problem(source, ELExpeditionBuilds.boons(source, faction, [card] as Array[String], [] as Array[String], {}, {card: [key]}))
					if not problem.is_empty(): check(false, "%s on %s: %s" % [key, card, problem])
	var run := _reach("event", ELExpeditionRun.ENGRAVER_EVENT)
	check(run != null, "The engraver can be met")
	if run == null: return
	var offered := run.choices().filter(func(option: Dictionary) -> bool: return str(option.id).begins_with("engrave_select:"))
	check(offered.size() >= 2, "She offers several inscriptions")
	var before := run.snapshot()
	check(run.choose(offered[0].id) and run.phase == "event", "Choosing an inscription asks for a page")
	var back := _again(run)
	check(back != null and back.choices() == run.choices() and back.room_summary() == run.room_summary(), "The pending inscription survives a reload")
	check(run.choose("back") and run.snapshot() == before, "Going back costs nothing")
	run.choose(offered[0].id)
	var page := _option(run, "engrave:")
	check(run.choose(page.id) and run.phase == "map" and str(offered[0].inscription) in run.card_engravings(page.card), "The page carries the inscription")
	check(_again(run) != null and run.outcome_details().description.contains(ELExpeditionBuilds.line(source, str(run.preset.faction), offered[0].inscription, page.card)), "The road tells what was inscribed")
	var found := 0
	var kept := 0
	for seed_value in 40:
		var fight := _new(seed_value)
		fight.phase = "map"
		fight.relics.assign(["burin"])
		fight.choose_node(fight.available()[0])
		if fight.phase != "battle" or not _win(fight): continue
		for option: Dictionary in fight.choices():
			if not option.has("inscription"): continue
			found += 1
			fight.choose(option.id)
			var place := _option(fight, "add")
			if place.is_empty(): place = _option(fight, "replace:")
			fight.choose(place.id)
			kept += int(option.inscription in fight.card_engravings(option.card))
			break
	check(found >= 20 and found == kept, "With the burin rewards are inscribed, and taking it inscribes (%d of %d)" % [kept, found])
	var full := _new(3)
	var pages := full._different_pages()
	for card: String in source.table("CombatSpells"):
		if full.engraving_count() >= ELExpeditionBuilds.LIMIT: break
		if card not in pages and ELExpeditionRun._valid_card(source, card, full.preset.faction): full.engravings[card] = ["cast:sting"]
	check(full.engraving_count() == ELExpeditionBuilds.LIMIT and full._can_engrave(pages[0], "cast:sting"), "Inscriptions of lost spells make room")
	full._engrave(pages[0], "cast:sting")
	check(full.engraving_count() == 1, "They leave when the room is needed")

func _champion() -> void:
	var run := _reach("event", ELExpeditionRun.HANDLER_EVENT)
	check(run != null, "The handler can be met")
	if run == null: return
	check(not _option(run, "champion_select").is_empty(), "He offers a champion")
	run.choose("champion_select")
	var back := _again(run)
	check(back != null and back.choices() == run.choices(), "Choosing one survives a reload")
	var page := _option(run, "champion:")
	check(run.choose(page.id) and run.champion.card == page.card and int(run.champion.power) == ELExpeditionBuilds.CHAMPION_START, "The creature becomes the champion")
	check(_again(run) != null, "A run with a champion opens again")
	var most := ELExpeditionBuilds.champion_most(source, run.champion.card)
	for step in 30: run._grow_champion(2)
	check(int(run.champion.power) == most and int(run.champion.toughness) == most, "Its cost bounds its growth (+%d)" % most)
	var camp := _reach("rest")
	if camp != null:
		check(not _option(camp, "champion_select").is_empty(), "A camp can name the first champion")
		camp.choose("champion_select")
		check(_again(camp) != null, "That choice survives a reload")
		camp.choose(_option(camp, "champion:").id)
		check(camp.phase == "map" and not camp.champion.is_empty(), "It takes the camp's one service")
	var lesson := _reach("rest")
	if lesson != null:
		var offered := _option(lesson, "engrave_select:")
		check(not offered.is_empty() and lesson.choose(offered.id) and _again(lesson) != null, "A camp can inscribe a page, also after a reload")
		var place := _option(lesson, "engrave:")
		check(lesson.choose(place.id) and lesson.phase == "map" and lesson.engraving_count() == 1 and _again(lesson) != null, "That takes the visit too")
	var elite := _reach("elite")
	if elite != null:
		if elite.phase == "elite_gate": elite.choose("elite:standard")
		elite.champion = {"card": _creatures(elite)[0], "power": 0, "toughness": 0, "flags": [] as Array[String]}
		elite.relics.append("beast_collar")
		_win(elite)
		check(int(elite.champion.power) == 2 * ELExpeditionBuilds.CHAMPION_ELITE and _again(elite) != null, "An elite makes it grow, twice as much with the collar")

func _relics() -> void:
	var seen := {}
	for seed_value in 120:
		var run := _new(seed_value, "standard", 1 + seed_value % 3)
		run.champion = {"card": _creatures(run)[0], "power": 1, "toughness": 1, "flags": [] as Array[String]}
		run.engravings = {_creatures(run)[0]: ["cast:sting", "death:sting"]}
		for id: String in run._nodes:
			run.current = id
			for phase: String in ["shop", "treasure", "relic_reward"]:
				run.phase = phase
				for relic: String in run._relic_offers(3):
					if relic not in ELExpeditionBuilds.RELICS: continue
					seen[relic] = true
					if phase == "shop" and relic in ELExpeditionBuilds.RARE: check(false, "A merchant sells the rare " + relic)
			for relic: String in run._rare_relics(1): seen[relic] = true
	check(seen.size() == ELExpeditionBuilds.RELICS.size(), "Every new relic can be found (missing: %s)" % [ELExpeditionBuilds.RELICS.filter(func(id: String) -> bool: return not seen.has(id))])
	var old := ELExpeditionRun.new()
	var leaked := false
	for seed_value in 30:
		old.create(source, hero, seed_value, 16)
		for id: String in old._nodes:
			old.current = id
			for relic: String in old._relic_offers(3): leaked = leaked or relic in ELExpeditionBuilds.RELICS
	check(not leaked, "Rules 16 never offer them")
	var run := _new(4)
	check(run._least_pages() == ELExpeditionRun.MIN_DECK, "A book usually keeps eight pages")
	run.relics.assign(["restless_hourglass"])
	run.deck.resize(6)
	check(run._least_pages() == ELExpeditionBuilds.TINY_LEAST and _again(run) != null, "The hourglass allows a tiny book, also after a reload")
	check(int(run.hero_details().skills.get("CONC", 0)) >= 2, "A tiny book draws faster")
	for id: String in ELExpeditionBuilds.RELICS:
		run.relics.assign([id])
		run.relic_status(id)
		check(_again(run) != null, "  %s survives a reload" % id)
		run.choose_node(run.available()[0])
		var duel := run.build_battle() if run.phase == "battle" else null
		check(run.phase != "battle" or (duel != null and ELBattleBoons.problem(source, duel.setup.boons).is_empty()), "  %s starts a duel" % id)
		run.phase = "map"
		run.current = ""
		run.visited.clear()
	var win := _new(6)
	win.relics.assign(["book_clasp"])
	win.choose_node(win.available()[0])
	if win.phase == "battle" and _win(win):
		var size := win.deck.size()
		var cut := _option(win, "cut_page:")
		check(not cut.is_empty() and win.choose(cut.id) and win.deck.size() == size - int(cut.get("copies", 1)) and win.phase == "map", "The clasp cuts a page instead of a spell reward")

## Folios, pages of other heroes' magic and offers that follow the book.
func _themes() -> void:
	if _arg("el2").is_empty(): return
	for id: String in ELExpeditionThemes.FAMILIES:
		for card: String in ELExpeditionThemes.FAMILIES[id].cards: check(ELExpeditionThemes.usable(source, card), "  %s holds a spell a hero can use: %s" % [id, card])
	check(ELExpeditionThemes.of(source, "DRGS") == "gas" and ELExpeditionThemes.of(source, "SFGS") == "gas", "A gas page leads to the gases")
	var gas := 0
	for seed_value in 40:
		var run := ELExpeditionRun.new()
		run.create(source, str(ELExpeditionRun.starters(source)[seed_value % 4].id), seed_value, 17)
		run.choose(run.choices()[0].id)
		run.choose(run.choices()[0].id)
		var folios := run.choices().filter(func(option: Dictionary) -> bool: return str(option.id).begins_with("folio:"))
		var kinds := {}
		for folio: Dictionary in folios: kinds[folio.id] = true
		gas += int(kinds.has("folio:gas"))
		check(run.phase == "folio" and folios.size() == 3 and kinds.size() == 3, "  three folios of three kinds")
		check(folios.any(func(folio: Dictionary) -> bool: return folio.pages.all(func(card: String) -> bool: return ELExpeditionThemes.foreign(source, card, str(run.preset.faction)))), "  one is another hero's magic")
		var back := _again(run)
		check(back != null and back.choices() == run.choices(), "  they are the same after a reload")
		var raw: Dictionary = run.snapshot()
		raw.deck = raw.deck.duplicate()
		raw.deck[0] = "ZAPP" if raw.deck[0] != "ZAPP" else "DRGS"
		check(not ELExpeditionRun.new().restore_snapshot(source, _json(raw)), "  another book is refused there")
		var size := run.deck.size()
		var taken: Dictionary = folios[seed_value % 3]
		check(run.choose(taken.id) and run.phase == "map" and run.deck.size() == size and run.book_theme() == str(taken.id).trim_prefix("folio:"), "  its pages take the place of others, and the book follows it")
		for card: String in run.deck: check(run.deck.count(card) <= ELDuelCosts.EL2_COPIES, "  never more than four copies")
		back = _again(run)
		check(back != null and back.snapshot() == run.snapshot(), "  the new book reopens")
		run.choose_node(run.available()[0])
		var duel := run.build_battle() if run.phase == "battle" else null
		if duel == null: continue
		run._battle_checkpoint = duel.snapshot()
		back = _again(run)
		check(back != null and back.build_battle().snapshot() == duel.snapshot(), "  a duel with these pages reopens")
	check(gas > 0, "Some journeys start with a gas folio (%d of 40)" % gas)
	var kindred := 0
	var foreign := 0
	for seed_value in 30:
		var run := _new(seed_value, "standard", 1 + seed_value % 3)
		run.deck[0] = "DRGS"
		run.sought = "gas"
		for id: String in run._nodes:
			var kind := str(run._nodes[id].kind)
			run.current = id
			run._reward_roll = 0
			if kind in ["fight", "elite"] or (kind == "boss" and run.act < 3):
				var cards := run._offered_cards()
				check(cards.any(func(card: String) -> bool: return card in ELExpeditionThemes.all(source).gas), "  every reward follows the page that is looked for (%s)" % [cards])
				var seen := {}
				for card: String in cards: seen[card] = true
				check(seen.size() == cards.size(), "  no page is offered twice")
				var again := run._offered_cards(1)
				check(again.all(func(card: String) -> bool: return card not in cards) or again.size() != cards.size(), "  looking again brings other pages")
			elif kind == "shop":
				run.phase = "shop"
				run._prepare_shop()
				check(run._shop_stock.size() == 5, "  a merchant has five spells")
				run.phase = "map"
		run.deck[0] = run.preset.cards[0]
		run.sought = ""
		for id: String in run._nodes:
			if run._nodes[id].kind != "elite": continue
			run.current = id
			var cards := run._offered_cards()
			check(cards.any(func(card: String) -> bool: return ELExpeditionThemes.foreign(source, card, str(run.preset.faction))), "  an elite brings another hero's page")
	var cart := _reach("event", ELExpeditionRun.CART_EVENT)
	cart.gold = 60
	var sold := _option(cart, "folio:")
	check(not sold.is_empty() and cart.choose(sold.id) and cart.gold < 60 and cart.phase == "map" and _again(cart) != null, "The motley cart sells folios, and the journey reopens after it: " + cart.error)
	var shop := _reach("shop")
	shop.gold = 500
	check(shop._shop_stock.size() == 5 and _again(shop) != null, "A journey reopens at a merchant with five spells")
	for code: String in shop._shop_stock.duplicate():
		if shop.owned_copies(code) >= ELDuelCosts.EL2_COPIES or not shop.choose("buy_card:" + code): continue
		check(_again(shop) != null and shop.choose("add") and _again(shop) != null, "  and before and after each of them is bought")
	for service: String in ["buy_relic:", "shop_heal", "shop_prepare", "shop_remove:"]:
		var offer := _option(shop, service)
		if not offer.is_empty(): shop.choose(offer.id)
	check(_again(shop) != null, "  with everything else bought too (%s)" % [shop._shop_bought])
	var camp := _reach("rest")
	var more := _option(camp, "seek:")
	check(not more.is_empty() and camp.choose(more.id) and camp.phase == "rest" and camp.book_theme() == ELExpeditionThemes.of(source, str(more.card)), "A camp lets the hero look for similar pages for free")
	check(_again(camp) != null and _again(camp).book_theme() == camp.book_theme(), "  and it is remembered")
	var raw: Dictionary = camp.snapshot()
	raw.sought = "nothing"
	check(not ELExpeditionRun.new().restore_snapshot(source, _json(raw)), "  an unknown theme is refused")
	var old := ELExpeditionRun.new()
	old.create(source, hero, 5, 16)
	raw = old.snapshot()
	raw.deck = raw.deck.duplicate()
	raw.deck[0] = "ZAPP"
	check(not ELExpeditionRun.new().restore_snapshot(source, _json(raw)), "Older journeys still refuse another hero's magic")
	_told()

## What an inscription shows in a duel: the card's text, the mark of a Death
## effect, and whose figure the effect comes from.
func _told() -> void:
	var run := _new(5)
	run.deck[0] = "STRT"
	run.engravings = {"STRT": ["cast:insight", "death:sting"] as Array[String]}
	run.relics.assign(["tomb_lantern"])
	run.choose_node(run.available()[0])
	var duel := run.build_battle()
	var lines := ELExpeditionBuilds.rules_lines(duel, 0, "STRT")
	check(lines.size() == 2 and lines[0].contains(": ") and lines[1].ends_with("×2"), "The card's text tells of both effects, a doubled one counted (%s)" % [lines])
	check(ELExpeditionBuilds.rules_lines(duel, 0, "STRT", "death").size() == 1 and ELExpeditionBuilds.rules_lines(duel, 1, "STRT").is_empty(), "  the enemy's card has none")
	check(ELExpeditionBuilds.falls_loud(duel, 0, "STRT") and not ELExpeditionBuilds.falls_loud(duel, 1, "STRT") and not ELExpeditionBuilds.falls_loud(duel, 0, "AVMK"), "  only its creature bears the mark")
	for key: String in ELExpeditionBuilds.keys():
		for answer: Dictionary in ELExpeditionBuilds.answers("Blue", ["LMWA"] as Array[String], [] as Array[String], {"LMWA": [key]}): check(ELExpeditionBuilds.answer_text(source, answer, "LMWA").size() == 2, "  %s can be told" % key)
	while duel.active_side() != 0 or duel.phase != ELDuel.Phase.ATTACK: ELPracticeAI.step(duel)
	duel.heroes[0].hand[0] = "STRT"
	duel.heroes[0].mana = 9
	check(duel.cast(0), "  it is cast: " + duel.error)
	var arrived: Dictionary = duel.army(0).filter(func(creature: Dictionary) -> bool: return creature.card == "STRT").back()
	var told := duel.history.filter(func(event: Dictionary) -> bool: return event.kind == "boon")
	check(told.size() == 1 and int(told[0].source) == int(arrived.id), "The Cast effect comes from the creature that arrived")
	duel._destroy(int(arrived.id))
	told = duel.history.filter(func(event: Dictionary) -> bool: return event.kind == "boon" and event.on == "death")
	check(told.size() == 2 and int(told[0].source) == int(arrived.id), "The Death effect comes from the creature that fell")

## A duel with everything at once: saved in the middle, it goes on the same way.
func _duel() -> void:
	ELCombatSearch.smart_engine_budget = 1500
	ELCombatSearch.smart_engine_ms = 0
	for seed_value in 4:
		var run := _new(seed_value * 31)
		var beast: String = _creatures(run)[0]
		run.champion = {"card": beast, "power": 3, "toughness": 3, "flags": ["FS"] as Array[String]}
		for card: String in run._different_pages().slice(0, 4):
			for key: String in ELExpeditionBuilds.fitting(source, str(run.preset.faction), card, []).slice(0, 2): run._engrave(card, key)
		run.relics.assign(["harmony_fork", "clan_banner", "echoing_bell", "tomb_lantern", "ether_pump", "book_clasp"])
		run.choose_node(run.available()[0])
		if run.phase != "battle": continue
		var duel := run.build_battle()
		check(duel != null and duel.setup.has("boons"), "  the duel has the build")
		if duel == null: continue
		var plain := _new(seed_value * 31)
		plain.choose_node(plain.available()[0])
		check(duel.heroes[0].channels == plain.build_battle().heroes[0].channels + 1, "  the pump gives a channel")
		duel.smart_sides.assign([0, 1])
		for step in 60:
			if duel.phase != ELDuel.Phase.FINISHED: ELPracticeAI.step(duel)
		if duel.phase == ELDuel.Phase.FINISHED: continue
		for id: int in duel.creatures:
			var creature: Dictionary = duel.creatures[id]
			if creature.owner == 0 and creature.card == beast: check(duel.creature_stats(creature).y >= 3, "  the champion fights stronger")
		run._battle_checkpoint = duel.snapshot()
		var back := _again(run)
		check(back != null, "A run in the middle of such a duel opens (%s)" % ("" if back != null else "refused"))
		if back == null: continue
		var twin := back.build_battle()
		check(twin != null and twin.snapshot() == duel.snapshot(), "The duel is the one that was left")
		if twin == null: continue
		twin.smart_sides.assign([0, 1])
		for step in 40:
			for one: ELDuel in [duel, twin]:
				ELCombatSearch.reset_caches()
				if one.phase != ELDuel.Phase.FINISHED: ELPracticeAI.step(one)
		check(twin.heroes == duel.heroes and twin.creatures == duel.creatures, "Both go on alike")
		var lines := ELExpeditionBuilds.duel_lines(duel, 0, beast)
		check(not lines.is_empty() and lines[0].contains("+"), "  the card's tooltip tells of the champion")

## Every duel starts at full life, whatever the one before it left; the road
## gives and takes the maximum.
func _life() -> void:
	var left := {}
	for life: int in [1, 9, 24]:
		var run := _reach("fight")
		var full := run.max_health
		var duel := run.build_battle()
		check(int(duel.heroes[0].health) == full and int(duel.heroes[0].maximum) == full, "The duel begins at full life")
		check(not duel.heroes[0].has("lowest"), "  and keeps no second count of it")
		duel.heroes[0].health = life
		duel.phase = ELDuel.Phase.FINISHED
		duel.winner = 0
		duel.heroes[1].health = 0
		check(run.resolve_battle(duel) and run.health == full and run.max_health == full, "A hero who ends with %d life goes on with all of it" % life)
		var state := run.snapshot()
		state.erase("begun")
		left[life] = JSON.stringify(state)
	check(left[1] == left[9] and left[9] == left[24], "Healing before the last blow changes nothing on the road")
	var camp := _reach("rest")
	camp.relics.assign([])
	var before := camp.max_health - camp.life_bonus
	camp._change_life(-camp.life_bonus)
	var rest := 4
	check(camp.choose("heal") and camp.max_health == before + rest and camp.health == camp.max_health and camp.life_bonus == rest, "A rest gives %d maximum life" % rest)
	check(int(camp.outcome_details().is_empty()) == 0 and _again(camp) != null and _again(camp).max_health == before + rest, "  and it survives a restart")
	var shop := _reach("shop")
	shop.gold = 100
	before = shop.max_health
	check(shop.choose("shop_heal") and shop.max_health == before + 3 and shop.health == shop.max_health, "A merchant sells 3 maximum life")
	for index in [0, 2, 3, 8, 10, 11]:
		var event := _reach("event", index)
		if event == null: continue
		event.gold = 100
		for option: Dictionary in event.choices():
			if bool(option.get("disabled", false)): continue
			var twin := _again(event)
			if twin == null: continue
			twin.gold = 100
			before = twin.max_health
			if not twin.choose(str(option.id)): continue
			check(twin.health == twin.max_health, "  event %d, %s: life stays full" % [index, option.id])
			if option.has("life_cost"): check(twin.max_health == before - int(option.life_cost), "  and the price is what was told")
			check(_again(twin) != null, "  and the journey can be reopened")
	var poor := _reach("rest")
	poor._change_life(ELExpeditionRun.LEAST_LIFE - poor.max_health)
	check(not poor._can_pay_life(1) and _again(poor) != null and _again(poor).max_health == ELExpeditionRun.LEAST_LIFE, "The road never takes the last %d life" % ELExpeditionRun.LEAST_LIFE)
	poor._change_life(ELExpeditionRun.ROAD_LIFE_LIMIT - poor.life_bonus)
	check(not poor._can_mend() and poor._camp_life() == 0 and _again(poor) != null, "Life grows by %d at most" % ELExpeditionRun.ROAD_LIFE_LIMIT)

## From the third act on opponents bring inscriptions and champions.
func _armed() -> void:
	if _arg("el2").is_empty(): return
	var counts := {}
	for seed_value in 12:
		for act in [1, 2, 3]:
			var run := _new(300 + seed_value, "standard", act)
			for id: String in run._nodes:
				var kind := str(run._nodes[id].kind)
				if kind not in ["fight", "elite", "boss"]: continue
				var foe := run.opponent_at(id)
				var marks := 0
				for card: String in foe.get("marks", {}):
					check(card in foe.cards, "  an inscription sits on a page of their book")
					marks += foe.marks[card].size()
				# A rival at the last gate has a book of their own (_finals).
				if kind == "boss" and act == 3: continue
				check(marks <= int(ELExpeditionBuilds.FOE_MARKS[kind][act - 1]), "  no more inscriptions than the act allows")
				counts["%s %d" % [kind, act]] = maxi(marks, int(counts.get("%s %d" % [kind, act], 0)))
				check(foe.has("champion") == false or kind == "elite" and act == 3, "  champions lead the third act's elites")
				check(run.opponent_at(id) == _new(300 + seed_value, "standard", act).opponent_at(id), "  the seed alone arms them")
	check(int(counts["fight 1"]) + int(counts["elite 1"]) + int(counts["fight 2"]) + int(counts["elite 2"]) == 0 and int(counts["fight 3"]) == 1 and int(counts["elite 3"]) == 2, "Opponents are armed from the third act on: %s" % str(counts))
	# The same effects seen from the other side.
	var foe := {"faction": "Red", "cards": ["RATT"], "marks": {}, "champion": {"card": "RATT", "power": 2, "toughness": 2, "flags": []}}
	for code: String in source.table("CombatCreatures"):
		if source.table("CombatSpells").get(code, {}).get("Color") == "Red" and ELExpeditionBuilds.cost(source, code) == 3:
			foe.cards = [code]
			foe.champion.card = code
			break
	var page: String = foe.cards[0]
	for key: String in ELExpeditionBuilds.fitting(source, "Red", page, []):
		foe.marks = {page: [key]}
		var side: Dictionary = ELExpeditionBuilds._foe_boons(foe)
		var row: Dictionary = side.answers[0]
		check(int(row.whom) == 0 and row.casts.all(func(called: Array) -> bool: return int(called[1]) != 0), "  %s works for the opponent" % key)
		check(ELBattleBoons.problem(source, [{}, side]).is_empty(), "  %s is a lawful effect" % key)
		check(ELExpeditionBuilds.foe_lines(source, foe, page).size() == 2, "  the scout tells of %s and the champion" % key)

func _finals() -> void:
	if _arg("el2").is_empty(): return
	var seen := {}
	for seed_value in 60:
		var run := _new(seed_value)
		var foe := run.guardian_at(3)
		seen[str(foe.id)] = int(seen.get(str(foe.id), 0)) + 1
		var there := _new(seed_value, "standard", 3)
		check(there.guardian().id == foe.id, "  the last guardian is known from the first act")
	check(seen.size() == 4 and seen.values().min() > 4, "White Lord or one of three rivals holds the last gate: %s" % str(seen))
	for preset: Dictionary in ELExpeditionRun.starters(source):
		for seed_value in 40:
			var entry: Dictionary = ELExpeditionEncounters.FINALS[ELExpeditionEncounters.finale_of(seed_value * 7919, str(preset.faction))]
			check(str(entry.get("faction", "")) != str(preset.faction), "  nobody meets the hero of their own race")
	for entry: Dictionary in ELExpeditionEncounters.FINALS.slice(1):
		var foe := ELExpeditionEncounters._named(source, entry, 1)
		check(not foe.is_empty() and foe.kind == "hero" and foe.cards.size() == 16 and foe.arena == "White.001", "%s stands in the citadel with a whole book" % str(foe.get("title")))
		check(foe.cards.all(func(card: String) -> bool: return foe.cards.count(card) <= ELDuelCosts.EL2_COPIES), "  of at most four copies")
		check(foe.champion.card in foe.cards and foe.marks.keys().all(func(card: String) -> bool: return card in foe.cards and foe.marks[card].all(func(key: String) -> bool: return ELExpeditionBuilds.fits(source, str(foe.faction), card, key, []))), "  and a champion and inscriptions that fit it")
		check(not preload("res://src/expedition/presenter.gd").GUARDIAN_HINTS.get(foe.id, []).is_empty(), "  and the scout has advice")
	for seed_value in 12:
		var early := _new(seed_value * 31 + 5)
		for id: String in early._nodes:
			if early._nodes[id].kind == "elite": check(not ELExpeditionEncounters.rival(str(early.opponent_at(id).id)), "  a rival is met only at the last gate")
	var old := ELExpeditionRun.new()
	check(old.create(source, hero, 3, 16, "standard") and str(old.guardian_at(3).id) == ELExpeditionEncounters.WHITE_LORD, "Rules 16 keep the White Lord")
	for index in 6:
		ELExpeditionEncounters.forced_finale = mini(index, 4)
		var run := _new(4, "trial_6", 4 if index == 5 else 3)
		run.current = str(run.route().back()[0].id)
		run.phase = "battle"
		check(run.build_battle() != null, "The duel against %s begins" % str(run.opponent_at(run.current).title))
	ELExpeditionEncounters.forced_finale = -1

## The opponent the scout shows is the one who stands in the duel.
func _figures() -> void:
	if _arg("el2").is_empty(): return
	var foes := {}
	for index in 6:
		var foe := ELExpeditionEncounters.keeper(source, 1) if index == 5 else ELExpeditionEncounters._named(source, ELExpeditionEncounters.FINALS[index], 1)
		foes[foe.id] = foe
	for seed_value in 5:
		for act in [1, 2, 3]:
			var run := _new(700 + seed_value, "standard", act)
			for id: String in run._nodes:
				if run._nodes[id].kind in ["fight", "elite", "boss"]: foes[run.opponent_at(id).id] = run.opponent_at(id)
	var screen := ELExpeditionScreen.new()
	screen.profile = source
	var heroes := 0
	for foe: Dictionary in foes.values():
		var shape: Dictionary = source.table("Shapes")[foe.shape]
		var picture := screen._foe_picture(foe)
		if picture.has("figure"):
			var beast: Dictionary = source.table("CombatCreatures")[picture.figure]
			check([str(beast.Model).to_lower(), str(beast.Texture).to_lower()] == [str(shape.Model).to_lower(), str(shape.Texture).to_lower()], "%s is shown as the creature that fights" % foe.title)
			continue
		heroes += 1
		check(str(picture.get("hero", "")) == "Shapes/" + str(foe.shape), "%s is shown in their own person" % foe.title)
		var stage := ELWikiPreview.stage_hero(source, str(picture.get("hero", "")), Vector2i(64, 64), true)
		check(stage != null, "%s can be drawn" % foe.title)
		if stage != null: stage.free()
	check(heroes >= 12, "Enough campaign heroes were met: %d" % heroes)
	screen.free()

func _portal() -> void:
	var camp := _reach("rest")
	check(not _option(camp, "shard:camp").is_empty() and camp.choose("shard:camp") and camp.shards == ["camp"] and camp.phase == "map", "A camp gives a shard instead of its service")
	var vault := _reach("treasure")
	check(vault.choose("shard:vault") and vault.shards == ["vault"] and vault.phase == "map", "A treasury gives a shard instead of its relic")
	check(not vault.gate_open() and vault.guardian_at(4).is_empty(), "One shard opens nothing")
	var elite := _reach("elite")
	var bearer := elite.elite_preview(elite.current, "shard")
	var usual := elite.elite_preview(elite.current, "standard")
	check(int(bearer.level) == int(usual.level) + 1 and int(bearer.health) == ceili(int(usual.health) * 1.25), "The Shard Bearer is stronger")
	check(elite.choose("elite:shard") and _again(elite) != null and _win(elite) and elite.shards == ["elite"], "Beating the Shard Bearer gives the shard")
	check(_again(elite) != null and _again(elite).shards == ["elite"], "Shards survive a restart")
	var plain := _at_the_end([])
	check(_win(plain) and plain.phase == "won", "Without the shards the road ends at the last guardian")
	var run := _at_the_end(ELExpeditionRun.SHARDS)
	check(_win(run) and run.phase == "portal" and _again(run) != null, "With all three a Portal opens")
	ELExpeditionTrials.records_path = "user://expedition-records-check-%d.json" % OS.get_process_id()
	check(ELExpeditionTrials.note(run) and ELExpeditionTrials.best(hero) == 0, "The win counts before the Portal is entered")
	DirAccess.remove_absolute(ELExpeditionTrials.records_path)
	var home := _again(run)
	check(home.choose("portal_leave") and home.phase == "won" and _again(home) != null, "The hero may end the journey there")
	check(run.choose("portal_enter") and run.act == 4 and run.phase == "map" and run.route().size() == 3 and _again(run) != null, "Beyond it lie three stops")
	for step in 20:
		if run.finished(): break
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle": check(_win(run), "  a duel beyond the Portal is won")
		else: run.choose(_easy(run))
		check(_again(run) != null, "  every step beyond is saved")
	check(run.phase == "won" and run.act == 4 and run.journey().size() == 4, "The keeper falls and the journey ends")
	var raw := _at_the_end([]).snapshot()
	raw.act = 4
	check(not ELExpeditionRun.new().restore_snapshot(source, _json(raw)), "Nobody gets there without the shards")

func _at_the_end(shards: Array) -> ELExpeditionRun:
	var run := _new(5, "standard", 1)
	run.shards.assign(shards)
	run.health = 24
	for step in 200:
		if run.act == 3 and run.phase == "battle" and run._nodes[run.current].kind == "boss": return run
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle": _win(run)
		elif run.phase == "haven": run.choose("enter_guardian")
		else: run.choose(_easy(run))
	return run

func _nemesis() -> void:
	ELExpeditionLegacy.path = "user://expedition-legacy-check-%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	for kind: String in ["fight", "elite", "boss"]:
		var fallen := _reach(kind)
		if fallen.phase == "elite_gate": fallen.choose("elite:standard")
		var foe := fallen.opponent_at(fallen.current)
		fallen.begun = 100 + kind.hash() % 1000
		check(ELExpeditionLegacy.history().size() == ["fight", "elite", "boss"].find(kind), "  a journey under way is not history")
		ELExpeditionLegacy.note(fallen)
		check(_lose(fallen), "  the hero falls")
		ELExpeditionLegacy.note(fallen)
		ELExpeditionLegacy.note(fallen)
		var left := ELExpeditionLegacy.nemesis(source)
		check(not left.is_empty() and str(left.foe.id) == str(foe.id) and left.kind == kind, "Whoever ends a journey is remembered (%s)" % kind)
		var run := ELExpeditionRun.new()
		check(run.create(source, hero, 901, 17, "trial_3", {"nemesis": left}), "  the next journey begins")
		while run.phase in ["boon", "discipline", "folio"]: run.choose(_easy(run))
		var room := run._returning_room()
		check(not room.is_empty() and run._nodes[room].kind == kind and str(run.opponent_at(room).id) == str(foe.id), "They wait in the next one (%s)" % kind)
		check(run.route() == _new(901).route(), "  the road is the seed's own")
		check(_again(run) != null and _again(run).nemesis == run.nemesis, "  and are still there after a restart")
		run.current = room
		run.visited.assign(_way_to(run, room))
		run.phase = "battle"
		if kind == "elite": run.elite_variant = "standard"
		check(_win(run) and run.phase == "fallen" and _again(run) != null, "Beating them leads to the fallen hero (%s)" % kind)
		var pages := run.fallen_pages()
		check(pages.size() > 3 and pages.all(func(card: String) -> bool: return card in fallen.deck), "  whose book lies open")
		var wanted := pages.filter(func(card: String) -> bool: return run.owned_copies(card) < 4)
		var before := run.owned_copies(wanted[0])
		check(run.choose("fallen:" + wanted[0]) and run.pending_card == wanted[0] and _again(run) != null and run.choose("back") and run.pending_card.is_empty(), "  a page can be weighed first")
		check(run.choose("fallen:" + wanted[0]) and run.choose("add") and run.owned_copies(wanted[0]) == before + 1, "  and taken")
		check(run.nemesis_done and run.phase == {"fight": "reward", "elite": "relic_reward", "boss": "keystone_reward"}[kind] and _again(run) != null, "The usual spoils follow (%s)" % kind)
		ELExpeditionLegacy.note(run)
		check(ELExpeditionLegacy.nemesis(source).is_empty(), "  the score is settled")
	check(ELExpeditionLegacy.history().size() == 3 and not ELExpeditionLegacy.history()[0].won, "Every journey is entered once")
	# The inscriptions of the page come with it.
	if not _arg("el2").is_empty():
		var fallen := _reach("fight")
		var card: String = fallen.deck.filter(func(code: String) -> bool: return not ELExpeditionBuilds.fitting(source, str(fallen.preset.faction), code, []).is_empty())[0]
		var key: String = ELExpeditionBuilds.fitting(source, str(fallen.preset.faction), card, [])[0]
		fallen.engravings = {card: [key]}
		_lose(fallen)
		var run := ELExpeditionRun.new()
		run.create(source, hero, 902, 17, "standard", {"nemesis": fallen.grudge()})
		run.current = run._returning_room()
		run.visited.assign(_way_to(run, run.current))
		run.phase = "battle"
		_win(run)
		run.deck.remove_at(run.deck.find(card))
		check(run.choose("fallen:" + card) and run.choose("add") and run.card_engravings(card) == [key], "A page brings its inscriptions along")
	# Beaten at the last gate, they wait there again; the body lies at the Haven.
	var last := _at_the_end([])
	_lose(last)
	var next := ELExpeditionRun.new()
	next.create(source, hero, 903, 17, "standard", {"nemesis": last.grudge()})
	next._reset(source, next.preset, 903, 3)
	next.phase = "map"
	next.current = _way_to(next, next._returning_room())[-2]
	next.visited.assign(_way_to(next, next.current))
	check(next.choose_node(next._returning_room()) and next.phase == "fallen" and next.choose("fallen_leave") and next.phase == "haven", "At the last gate the body is found before the duel")
	# Every guardian of today can be the one who waits; those of older rules cannot.
	for index in ELExpeditionEncounters.FINALS.size():
		ELExpeditionEncounters.forced_finale = index
		var road := ELExpeditionRun.new()
		road.create(source, hero, 904, 17, "standard")
		road._reset(source, road.preset, 904, 3)
		road.phase = "map"
		road.visited.assign(_way_to(road, str(road.route()[-1][0].id)))
		road.current = str(road.route()[-1][0].id)
		road.phase = "battle"
		_lose(road)
		var kept: Dictionary = ELExpeditionLegacy.checked(source, _json(road.grudge()))
		check(not kept.is_empty() and kept.foe.get("champion", {}) == road.grudge().foe.get("champion", {}) and kept.foe.get("marks", {}) == road.grudge().foe.get("marks", {}), "  guardian %d can come back with their own champion" % index)
		if kept.is_empty(): continue
		var again := ELExpeditionRun.new()
		check(again.create(source, hero, 905, 17, "standard", {"nemesis": kept}) and _again(again) != null, "  and is there after a restart")
		var old: Dictionary = road.grudge()
		old.foe.id = "m31 - Pteros"
		check(ELExpeditionLegacy.checked(source, _json(old)).is_empty(), "  a guardian of older rules no longer holds the last gate")
	ELExpeditionEncounters.forced_finale = -1
	for damage: Array in [["foe", {}], ["hero", {"preset": "nobody"}], ["act", 7], ["kind", "shop"]]:
		var broken: Dictionary = last.grudge()
		broken[damage[0]] = damage[1]
		check(ELExpeditionLegacy.checked(source, _json(broken)).is_empty(), "  a damaged %s is not fought" % damage[0])
	var file := FileAccess.open(ELExpeditionLegacy.path, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	check(ELExpeditionLegacy.history().is_empty() and ELExpeditionLegacy.nemesis(source).is_empty(), "A damaged file reads as none")
	DirAccess.remove_absolute(ELExpeditionLegacy.path)

## The easiest way to the guardian of `act`, up to the duel.
func _walk_to_gate(run: ELExpeditionRun, act: int) -> void:
	for step in 300:
		if run.phase == "battle" and run.act == act and run._nodes[run.current].kind == "boss": return
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle": _win(run)
		elif run.phase == "haven": run.choose("enter_guardian")
		else: run.choose(_easy(run))

## Another player's hero: told by a server, walked again, met once.
func _guests() -> void:
	if _arg("el2").is_empty(): return
	ELExpeditionLegacy.path = "user://expedition-legacy-guest-%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	# Browsing leaves no trace, and a record that grows too long is given up.
	var shop := _reach("shop")
	var length := shop.journal.size()
	for look in 300:
		var offer := shop.choices().filter(func(option: Dictionary) -> bool: return str(option.id).begins_with("buy_card:") and not bool(option.get("disabled", false)))
		if offer.is_empty(): break
		shop.choose(offer[0].id)
		shop.choose("back")
	check(shop.journal.size() == length and _again(shop) != null, "Looking at offers is no part of the journey")
	for step in ELExpeditionWitness.LONGEST: shop._note_step("c:x")
	check(_again(shop) != null and ELExpeditionWitness.account(shop).is_empty(), "A journey too long to tell can still be continued")
	var rivals := ELExpeditionRivals.new()
	rivals.profile = source
	var casualty := _fresh(12)
	_walk_to_gate(casualty, 1)
	check(_lose(casualty), "A player falls at a gate")
	ELExpeditionLegacy.note(casualty)
	var packet := {"id": "77", "name": "Anna", "act": 1, "told": ELExpeditionLegacy.outbox().get("f1", {})}
	var loss := await rivals.receive(_json(packet), true)
	check(not loss.is_empty() and loss.foe.id == casualty.grudge().foe.id and loss.hero.deck == casualty.deck, "Replay reconstructs the killer and deck")
	packet.act = 2
	check((await rivals.receive(_json(packet), true)).is_empty(), "Reject a false act")
	ELExpeditionLegacy.keep_fallen(loss)
	check(not ELExpeditionLegacy.waiting(source).nemesis.has("player"), "Personal revenge first")
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	if not loss.is_empty():
		ELExpeditionLegacy.keep_fallen(loss)
		var rescue := ELExpeditionRun.new()
		rescue.create(source, hero, 901, 17, "standard", ELExpeditionLegacy.waiting(source))
		_walk_to_gate(rescue, 1)
		check(rescue.opponent_at(rescue.current).id == loss.foe.id and rescue.fallen_name() == "Anna", "Fight Anna’s killer")
		_win(rescue)
		check(rescue.phase == "fallen", "Find the body")
		var wanted := rescue.fallen_pages().filter(func(c: String): return rescue.owned_copies(c) < 4)
		var before := rescue.owned_copies(wanted[0])
		check(rescue.choose("fallen:" + wanted[0]) and rescue.choose("add") and rescue.owned_copies(wanted[0]) == before + 1, "Take one card")
		ELExpeditionLegacy.note(rescue)
		check("f77" in ELExpeditionLegacy.seen() and ELExpeditionLegacy.waiting(source).nemesis.is_empty(), "Meet each fallen player once")
		DirAccess.remove_absolute(ELExpeditionLegacy.path)
	check(not ELExpeditionRivals.online(), "Checks never reach the live server")
	var run := _fresh(12)
	run.begun = 9
	_walk_to_gate(run, 1)
	_win(run)
	var truth: Dictionary = run.left_behind.foe.duplicate(true)
	ELExpeditionLegacy.note(run)
	var told: Dictionary = ELExpeditionLegacy.outbox().get("1", {})
	check(not told.is_empty() and JSON.stringify(told).length() < ELExpeditionWitness.MAX_BYTES, "The hero waits to be sent: %d bytes" % JSON.stringify(told).length())
	var offer := {"id": "31", "act": 1, "name": "Анна", "told": told}
	var guest: Dictionary = await rivals.receive(_json(offer))
	truth.player = "Анна"
	check(not guest.is_empty() and JSON.stringify(guest.foe, "", true) == JSON.stringify(truth, "", true), "Told again, the journey leads to the same hero")
	for damage: Array in [["a choice never offered", func(o: Dictionary): o.told.log.insert(3, "c:relic:crown_of_cheats")], ["a room out of reach", func(o: Dictionary): o.told.log[o.told.log.find(o.told.log.filter(func(s: String) -> bool: return s.begins_with("n:1-2"))[0])] = "n:1-5-1"],
			["another seed", func(o: Dictionary): o.told.seed = 13], ["a left-out duel", func(o: Dictionary): o.told.log.remove_at(o.told.log.find(o.told.log.filter(func(s: String) -> bool: return s.begins_with("w:"))[0]))],
			["extra charges", func(o: Dictionary): o.told.log[-1] = "w:5:9"], ["another act", func(o: Dictionary): o.act = 2], ["a name with markup", func(o: Dictionary): o.name = "<b>x</b>"], ["no name", func(o: Dictionary): o.name = ""],
			["an unknown book", func(o: Dictionary): o.told.preset = "nobody"], ["an extra field", func(o: Dictionary): o.told.relics = ["ether_pump"]], ["nothing at all", func(o: Dictionary): o.told = null]]:
		var broken: Dictionary = _json(offer)
		damage[1].call(broken)
		check((await rivals.receive(broken)).is_empty(), "  %s is turned away" % damage[0])
	ELExpeditionLegacy.keep_guest(guest)
	var seed_value := 0
	while ELExpeditionPastSelf.comers(seed_value, 1).find("guests") != 0: seed_value += 1
	for wins: bool in [true, false]:
		ELExpeditionLegacy.keep_guest(guest)
		var road := ELExpeditionRun.new()
		road.create(source, hero, seed_value, 17, "standard", ELExpeditionLegacy.waiting(source))
		road.begun = 40 + int(wins)
		check(road.guardian_at(1).title == "Анна", "The guest is scouted by name")
		_walk_to_gate(road, 1)
		check(road.build_battle() != null and road.build_battle().heroes[1].title == "Анна" and _again(road) != null, "  fights under it, and the road can be reopened")
		var again := _again(road)
		check(again != null and again.opponent_at(again.current).title == "Анна" and again.build_battle().heroes[1].title == "Анна", "  a reopened road still knows the name")
		var map := ELExpeditionRoad.new()
		map.profile = source
		map.size = Vector2(900, 500)
		root.add_child(map)
		map.show_run(source, road, true, road.upcoming(), "", Vector2(700, 120))
		var gate: Node = map.find_child("Room_" + str(road.current), true, false)
		check(gate != null and gate.caption() == "Анна", "  the map names them")
		map.free()
		if wins: _win(road)
		else: _lose(road)
		ELExpeditionLegacy.note(road)
		check(ELExpeditionLegacy.guests(source).is_empty() and ELExpeditionLegacy.seen()[0] == "p31", "  and comes once")
		check(ELExpeditionLegacy.nemesis(source).is_empty() == wins, "  unless they won: then they return as the enemy")
	rivals.free()
	DirAccess.remove_absolute(ELExpeditionLegacy.path)

## A hero who beats an act's guardian may hold that gate on a later road.
func _selves() -> void:
	if _arg("el2").is_empty(): return
	ELExpeditionLegacy.path = "user://expedition-legacy-self-%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	# A road walked to its end leaves one hero for each act, as they were then.
	var run := _fresh(5)
	run.begun = 77
	var kept := {}
	for step in 200:
		if run.finished(): break
		var act := run.act
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle":
			var boss: bool = run._nodes[run.current].kind == "boss"
			if boss and act == 1:
				# Everything a book can hold, so that each part is carried over.
				run.relics.assign(["ether_pump", "echoing_bell", "tomb_lantern", "harmony_fork", "book_clasp", "clan_banner"])
				var beast: String = run.deck.filter(func(card: String) -> bool: return ELExpeditionBuilds.is_creature(source, card))[0]
				run.champion = {"card": beast, "power": 12, "toughness": 11, "flags": ["Fly"]}
				var deathly := ELExpeditionBuilds.fitting(source, str(run.preset.faction), beast, []).filter(func(key: String) -> bool: return key.begins_with("death"))
				run.engravings = {beast: [deathly[0]]}
				run.opening_spell = beast
				run.keepsake_artifact = ELExpeditionRun.EXPEDITION_ARTIFACTS[0]
				run.keystones.assign(["power_energy_barrier"])
			var book := run.deck.duplicate()
			check(_win(run), "  a duel is won")
			if boss:
				check(not run.left_behind.is_empty() and int(run.left_behind.act) == act and run.left_behind.foe.cards == book, "Beating act %d's guardian leaves the hero behind" % act)
				kept[str(act)] = run.left_behind.duplicate(true)
				# Told again, the road leads to what it really gave: the hero of
				# the first gate had been handed more than that.
				var told: Dictionary = kept[str(act)].account
				kept[str(act)].erase("account")
				if act == 1:
					var walked := ELExpeditionWitness.walk(source, _json(told), act)
					check(not walked.is_empty() and "echoing_bell" not in walked.relics and int(walked.get("champion", {}).get("power", 0)) < 12, "  what was slipped to them does not survive the retelling")
			ELExpeditionLegacy.note(run)
			check(run.left_behind.is_empty(), "  and they are on file")
			if boss and act == 1:
				run.relics.assign(["amber_seed"])
				run.champion = {}
				run.engravings = {}
				run.opening_spell = ""
				run.keepsake_artifact = ""
				run.keystones.clear()
		elif run.phase == "haven": run.choose("enter_guardian")
		else: run.choose(_easy(run))
	check(run.phase == "won" and kept.size() == 3, "Three gates, three heroes")
	var selves := ELExpeditionLegacy.selves(source)
	check(selves.size() == 3 and JSON.stringify(selves, "", true) == JSON.stringify(ELMatchSave._integers(kept), "", true), "They come back from the file as they were")
	# They hold every second gate together, the seed deciding.
	for who: String in ["selves", "guests"]:
		var share := ELExpeditionPastSelf.SELVES if who == "selves" else ELExpeditionPastSelf.GUESTS
		for act in [1, 2, 3]:
			var held := 0
			for seed_value in 400: held += int(ELExpeditionPastSelf.comers(seed_value, act).find(who) == 0)
			check(absi(held - 400 * share / ELExpeditionPastSelf.ONE_IN) < 30, "  %s, act %d: %d gates of 400" % [who, act, held])
	for act in [1, 2, 3]:
		var seed_value := 0
		while ELExpeditionPastSelf.comers(seed_value, act).find("selves") != 0: seed_value += 1
		var road := ELExpeditionRun.new()
		check(road.create(source, hero, seed_value, 17, "trial_1", {"selves": selves}), "  a road with a former self begins")
		check(ELExpeditionPastSelf.is_one(road.guardian_at(act)) and road.guardian_at(act).cards == kept[str(act)].foe.cards, "Act %d: the former self is scouted" % act)
		check(int(road.guardian_at(act).health) == int(kept[str(act)].foe.health) and int(road.guardian_at(act).level) == int(kept[str(act)].foe.level), "  with the life and level they had")
		_walk_to_gate(road, act)
		var duel := road.build_battle()
		check(duel != null, "  and can be fought: " + road.error)
		if duel == null: continue
		check(duel.heroes[1].deck == kept[str(act)].foe.cards and str(duel.heroes[1].template) == str(kept[str(act)].foe.hero), "  as the same hero with the same book")
		if act == 1:
			var foe: Dictionary = duel.setup.boons[1]
			check(int(foe.potency) >= 2 and foe.armies.any(func(row: Dictionary) -> bool: return int(row.power) == 12), "Their relics and champion fight for them")
			check(foe.answers.size() == 2 and int(foe.answers[0].whom) == 0, "  a doubled Death effect turns against the hero")
			check(duel.heroes[1].spell_uses.min() >= ELExpeditionBuilds.CLASP_CHARGES or kept["1"].foe.cards.size() > ELExpeditionBuilds.SMALL_BOOK, "  and so do charges")
			check(duel.heroes[1].enchantments.any(func(e: Dictionary) -> bool: return e.card == "ENBR"), "  their power is in play")
			check(duel.heroes[1].artifacts.size() == 1, "  they carry their artifact")
			check(duel.heroes[1].hand.has(kept["1"].foe.opening), "  and open with the spell they rehearsed")
		check(_again(road) != null, "  the road can be reopened")
		var steps := 0
		duel.smart_sides.assign([0, 1])
		while duel.phase != ELDuel.Phase.FINISHED and steps < 60:
			ELPracticeAI.step(duel)
			steps += 1
		check(duel.phase == ELDuel.Phase.FINISHED or duel.round_number > 1, "  the duel is played")
		# Losing to them makes them the returning enemy, once.
		var fallen := _again(road)
		if fallen == null: continue
		fallen.begun = 500 + act
		check(_lose(fallen), "  the hero falls to them")
		ELExpeditionLegacy.note(fallen)
		check(not ELExpeditionLegacy.selves(source).has(str(act)), "Having won, they no longer wait")
		var enemy := ELExpeditionLegacy.nemesis(source)
		check(not enemy.is_empty() and ELExpeditionPastSelf.is_one(enemy.foe), "  they return as the enemy")
		var next := ELExpeditionRun.new()
		check(next.create(source, hero, 41, 17, "standard", {"nemesis": enemy}) and _again(next) != null and ELExpeditionPastSelf.is_one(next.guardian_at(act)), "  at the same gate")
	var good: Dictionary = kept["1"]
	for damage: Array in [["cards", []], ["level", 40], ["relics", ["crown_of_cheats"]], ["powers", ["power_none"]], ["keepsake", "Nothing"], ["opening", "NONE"], ["book", "nobody"], ["charges", 9], ["shape", "nobody"], ["extra", 1]]:
		var broken := good.duplicate(true)
		broken.foe[damage[0]] = damage[1]
		check(ELExpeditionPastSelf.checked(source, _json(broken), 1).is_empty(), "  a damaged %s is not fought" % damage[0])
	var day := ELExpeditionRun.new()
	day.create(source, hero, 61, 17, "standard", {"daily": "2027-01-01", "twists": ["surge", "dear"], "selves": selves})
	check(day.selves.is_empty(), "The daily road is the same for everyone")
	DirAccess.remove_absolute(ELExpeditionLegacy.path)

func _lose(run: ELExpeditionRun) -> bool:
	var duel := run.build_battle()
	if duel == null: return false
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 1
	duel.heroes[0].health = 0
	return run.resolve_battle(duel) and run.phase == "lost"

func _way_to(run: ELExpeditionRun, id: String) -> Array[String]:
	var result: Array[String] = [id]
	var from := {}
	for row: Array in run.route():
		for room: Dictionary in row:
			for next: String in room.next: from[next] = room.id
	while from.has(result[0]): result.push_front(from[result[0]])
	return result

func _daily() -> void:
	if _arg("el2").is_empty(): return
	var seen := {}
	for day in 120:
		var date := Time.get_date_string_from_unix_time(1767225600 + day * 86400)
		var road := ELExpeditionDaily.road(source, date, 17)
		check(road == ELExpeditionDaily.road(source, date, 17) and road.twists.size() == 2, "  %s has one road" % date)
		for what: String in [road.preset, road.difficulty] + road.twists: seen[what] = true
	check(seen.size() == 12 + ELExpeditionDaily.LEVELS + ELExpeditionDaily.GIFTS.size() + ELExpeditionDaily.BURDENS.size(), "Every book, level and rule has its day (%d)" % seen.size())
	check(ELExpeditionDaily.road(source, "2026-13-40").is_empty() and not ELExpeditionDaily.valid_date(7), "A false date has none")
	for gift: String in ELExpeditionDaily.GIFTS:
		for burden: String in ELExpeditionDaily.BURDENS:
			var run := ELExpeditionRun.new()
			check(run.create(source, hero, 61, 17, "standard", {"daily": "2027-01-01", "twists": [gift, burden]}) and _again(run) != null and _again(run).twists == run.twists, "  %s and %s are saved" % [gift, burden])
			for step in 60:
				if run.finished() or run.act > 1: break
				if run.phase == "map": run.choose_node(run.available()[0])
				elif run.phase == "battle": check(_win(run), "  a duel under %s and %s" % [gift, burden])
				else: run.choose(_easy(run))
				if _again(run) == null: check(false, "A step under %s and %s is not saved" % [gift, burden])
			check(run.act == 2, "The first act can be walked under %s and %s" % [gift, burden])
			check(run.grudge().is_empty() and ELExpeditionTrials.note_act(run).is_empty(), "  a daily road opens nothing")
	var plain := _new(61)
	var rich := ELExpeditionRun.new()
	rich.create(source, hero, 61, 17, "standard", {"daily": "2027-01-01", "twists": ["surge", "dear"]})
	check(rich._merchant_price(100) == 150 and plain._merchant_price(100) == 100, "Lean Markets raise prices by half")

func _tamper() -> void:
	var run := _new(9)
	var beast: String = _creatures(run)[0]
	run.champion = {"card": beast, "power": 2, "toughness": 2, "flags": ["Fly"] as Array[String]}
	run.engravings = {beast: ["cast:sting"]}
	check(_again(run) != null, "The untouched save opens")
	var wrong := {
		"champion": ["", 5, "NOPE|1|1|", beast + "|-1|1|", beast + "|1|999|", beast + "|1|1|Wings", beast + "|1|1|Fly,Fly", beast + "|1|1"],
		"engravings": [[], {"NOPE": ["cast:sting"]}, {beast: []}, {beast: ["cast:nothing"]}, {beast: ["cast:sting", "cast:sting"]}, {beast: ["cast:storm"]}, {beast: "cast:sting"}],
		"pending_engraving": [1, "cast:sting", "x"], "champion_selecting": [true, 0]}
	for key: String in wrong:
		for value: Variant in wrong[key]:
			if key == "champion" and value is String and value == "": continue
			var data: Dictionary = _json(run.snapshot())
			data[key] = value
			var back := ELExpeditionRun.new()
			check(not back.restore_snapshot(source, data) and not back.error.is_empty(), "  a wrong %s is refused: %s" % [key, value])
	var old := ELExpeditionRun.new()
	old.create(source, hero, 9, 16)
	var data: Dictionary = _json(old.snapshot())
	check(not data.has("champion") and not data.has("engravings"), "Older saves hold nothing new")
	old.relics.append("harmony_fork")
	check(_again(old) == null, "An older save cannot hold a new relic")
	check(failures == 0, "Altered saves are refused")

func _old() -> void:
	var path := _arg("baseline")
	if path.is_empty():
		print("SKIP: the comparison with older rules needs --baseline=<run.gd of 0.57.0>")
		return
	var frozen := GDScript.new()
	frozen.source_code = FileAccess.get_file_as_string(path).replace("class_name ELExpeditionRun\n", "").replace("class_name ELExpeditionRun\r\n", "")
	# The kept rules read today's list of relics, so they are told which came later.
	var drawn := "	for id: String in ELExpeditionContent.RELICS:\n"
	check(frozen.source_code.count(drawn) == 1, "The kept file draws relics in one place")
	frozen.source_code = frozen.source_code.replace(drawn, drawn + "		if id in ELExpeditionBuilds.RELICS: continue\n")
	check(frozen.reload() == OK, "The kept file loads")
	var steps := 0
	var rules := Array(_arg("rules", ",".join(range(1, 17).map(func(version: int) -> String: return str(version)))).split(","))
	for version: int in rules.map(func(version: String) -> int: return int(version)):
		for seed_value in 4:
			var random := RandomNumberGenerator.new()
			random.seed = version * 1000 + seed_value
			var left := ELExpeditionRun.new()
			var right: Variant = frozen.new()
			var challenge := "veteran" if version >= 9 and seed_value % 2 == 1 else "standard"
			check(left.create(source, hero, seed_value * 97, version, challenge) and right.create(source, hero, seed_value * 97, version, challenge), "  rules %d begin" % version)
			for step in 90:
				if left.finished(): break
				var same: bool = left.snapshot() == right.snapshot()
				if left.phase == "map":
					var open := left.available()
					same = same and open == right.available() and open.all(func(id: String) -> bool: return left.opponent_at(id) == right.opponent_at(id))
					var id: String = open[random.randi_range(0, open.size() - 1)]
					same = left.choose_node(id) and right.choose_node(id) and same
				elif left.phase == "battle":
					var a := left.build_battle()
					var b: ELDuel = right.build_battle()
					# The hands are dealt anew each time; what the duel is made of is not.
					same = same and a.setup == b.setup and range(2).all(func(side: int) -> bool: return ["health", "maximum", "level", "deck", "skills", "spell_uses", "channels", "artifacts"].all(func(key: String) -> bool: return a.heroes[side].get(key) == b.heroes[side].get(key)))
					if not same: _apart(a.setup, b.setup)
					for duel: ELDuel in [a, b]:
						duel.phase = ELDuel.Phase.FINISHED
						duel.winner = 0
						duel.heroes[1].health = 0
						duel.heroes[0].health = maxi(1, int(duel.heroes[0].health) - step % 4)
					same = left.resolve_battle(a) and right.resolve_battle(b) and same
				else:
					same = same and left.choices() == right.choices() and left.room_summary() == right.room_summary()
					var open := left.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
					var id := str(open[random.randi_range(0, open.size() - 1)].id)
					same = left.choose(id) and right.choose(id) and same
				steps += 1
				if not same:
					_apart(left.snapshot(), right.snapshot())
					check(false, "Rules %d seed %d differ at step %d (%s)" % [version, seed_value, step, left.phase])
					break
	check(steps > 90 * rules.size() and failures == 0, "Rules 1-16 go exactly as before (%d steps compared)" % steps)

## Names what differs, for whoever has to find out why.
func _apart(a: Dictionary, b: Dictionary, path := "") -> void:
	for key: Variant in a.keys() + b.keys().filter(func(other: Variant) -> bool: return not a.has(other)):
		if a.get(key) == b.get(key): continue
		if a.get(key) is Dictionary and b.get(key) is Dictionary: _apart(a[key], b[key], path + str(key) + "/")
		else: print("   ", path, key, ": ", str(a.get(key)).left(240), " | ", str(b.get(key)).left(240))
