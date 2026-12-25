extends SceneTree
## Plays a chapter of the Allods campaign from its first line to its last
## through the real map screen: walks where the layout's "playthrough" says,
## closes boxes, answers questions, takes skills and fights. Reports script
## errors, missing texts, goals the hero cannot reach and a chapter that does
## not end. Exit code 1 when anything was found.
##
##   godot [--headless] --path game --rendering-method gl_compatibility \
##       --resolution 1280x720 --script ../tools/allods_campaign_play.gd -- \
##       --capture=x.png --capture-after=99999 --no-movies --chapter=1 \
##       [--to=N] [--from-save] [--difficulty=0..2] [--battles=force|fight|measure] \
##       [--games=8] [--shard=I/N] [--only=al3_answer/08,...] [--engine-ms=N] [--shots=<folder>] [--speed=6] \
##       [--limit=600]
##
## --to: goes on through chapter N, each with the hero the last one left.
## --from-save: the hero of the campaign autosave instead of a fresh one.
## --battles: force wins every battle at once; fight lets the computer play
##   both sides, and a lost battle ends the run; measure plays each battle
##   --games times from the hero's real state (book, level, skills, runes),
##   prints a BATTLE line for each game and then wins it. --shard=I/N plays
##   only every Nth of those games: tools/allods_campaign_battles.py runs and
##   adds up the shards. --only measures these battles and wins the others.
## --shots: a picture of every dialogue and battle (needs a window).
## --capture / --capture-after keep the game's own start screen closed.
## --by-hand: only opens the chapter, for a person to play.
## --steps: a JSON file {chapter id: playthrough} instead of the layouts' own.
##   tools/allods_campaign_odd.json loses, declines, refuses, reloads and comes
##   in the wrong order: --chapter=1 --to=4 --battles=force
##   --steps=../tools/allods_campaign_odd.json
## --story, --maker: another campaign folder and map builder, for tests.
## Runs write the campaign autosave: give the process an own APPDATA.
##
## Steps of "playthrough" (names are the layout's, or globals of its script):
##   {"goto": "NAME" | [x,y]}   to an object (and use it) or to a cell; NAME is
##                              an object or a point
##   {"answer": "yes"|"no"}     for the next question; unasked: yes
##   {"wait": seconds}          of game time, or "idle": until talk is over
##   {"deck": {CODE: copies}}   the 16 active spells, from those owned
##   {"runes": [CODE, CODE]}, a card and its runes: "IS01+EF+TG"
##   {"buy": [CODE,...]}        in the shop that is open (goto it first), into
##                              the reserve: use "deck" afterwards. A shop has
##                              one copy for each entry of its "spells"
##   {"skills": [CODE,...]}     preferred at the next levels, best first
##   {"lose": N}, {"decline": N}, {"win": N}  what becomes of the next N battles;
##                              the chapter must go on after them
##   {"reload": true}           saves, loads that save and goes on from it
##   {"check": "Lua expression"}  must be true
const REACH := 1

## Script errors and warnings of the whole run.
class Catcher extends Logger:
	var lock := Mutex.new()
	var found: Array[String] = []
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, _traces: Array) -> void:
		if kind != Logger.ERROR_TYPE_SCRIPT and not function in ["push_warning", "push_error"]: return
		lock.lock()
		found.append("%s (%s:%d %s)" % [rationale if not rationale.is_empty() else code, file.get_file(), line, function])
		lock.unlock()
	func _log_message(_message: String, _error: bool) -> void: pass
	func take() -> Array[String]:
		lock.lock()
		var result := found.duplicate()
		found.clear()
		lock.unlock()
		return result

var catcher := Catcher.new()
var scene: Node
var view: ELAdventureView
## The map screen is freed when its chapter ends; these stay readable.
var state: ELAdventureSession
var director: ELAdventureDirector
var story: ELAllodsCampaignProfile
var steps: Array = []
var at_step := 0
var answers: Array = []
var skills: Array = []
## "lose", "decline" or "win" for each of the next battles; empty: they are won.
var fates: Array[String] = []
var goal := {}
var problems: Array[String] = []
var chapter_id := ""
var fights := 0
var pictures := 0
var spoken := {}
var ended := ""
var _question := ""
var _told := {}

func _arg(name: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--" + name: return "1"
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _note(text: String) -> void:
	print("PLAY ", text)

func _problem(text: String) -> void:
	if _told.has(text): return
	_told[text] = true
	problems.append("%s: %s" % [chapter_id, text])
	print("PROBLEM %s: %s" % [chapter_id, text])

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _shot(name: String) -> void:
	if _arg("shots").is_empty() or DisplayServer.get_name() == "headless": return
	pictures += 1
	DirAccess.make_dir_recursive_absolute(_arg("shots"))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_arg("shots").path_join("%s-%03d-%s.jpg" % [chapter_id, pictures, name.validate_filename()]), 0.9)

func _run() -> void:
	if _arg("capture").is_empty():
		printerr("Pass --capture=x.png --capture-after=99999 --no-movies after --")
		return quit(2)
	OS.add_logger(catcher)
	if not _arg("story").is_empty(): ELAllodsCampaignProfile.folder = _arg("story")
	if not _arg("maker").is_empty(): ELAllodsCampaignProfile.layouts = _arg("maker")
	scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 8: await process_frame
	if not scene.profiles.has("el2"):
		printerr("Etherlords II is required.")
		return quit(2)
	story = ELAllodsCampaignProfile.of(scene.profiles.el2)
	if story == null:
		printerr(ELAllodsCampaignProfile.problem)
		return quit(2)
	Engine.time_scale = float(_arg("speed", "6"))
	var first := int(_arg("chapter", "1"))
	var last := int(_arg("to", str(first)))
	var progress := ELSecondCampaign.new_story(int(_arg("difficulty", "1")))
	if not _arg("from-save").is_empty(): progress = ELSecondCampaign.read(ELAllodsCampaignProfile.AUTOSAVE)
	if progress.is_empty():
		printerr("No campaign autosave.")
		return quit(2)
	for row in range(first, last + 1):
		progress.merge({"row": row, "index": row, "played": range(row)}, true)
		await _play(progress)
		if not _arg("by-hand").is_empty(): return
		if ended != "win": break
		progress = ELSecondCampaign.read(ELAllodsCampaignProfile.AUTOSAVE) if row + 1 < ELAllodsCampaignProfile.chapters().size() else progress
	print("PLAYED chapters %d-%d: %s, %d problems" % [first, last, ended, problems.size()])
	for text: String in problems: print("  ", text)
	quit(1 if not problems.is_empty() else 0)

func _play(progress: Dictionary) -> void:
	var chapter: Dictionary = ELAllodsCampaignProfile.chapters()[int(progress.row)]
	chapter_id = str(chapter.id)
	ended = "stopped"
	steps = _layout(chapter).get("playthrough", [])
	if not _arg("steps").is_empty():
		var other: Variant = JSON.parse_string(FileAccess.get_file_as_string(_arg("steps")))
		if other is Dictionary and other.has(chapter.id): steps = other[chapter.id]
	at_step = 0
	answers = steps.filter(func(step: Dictionary) -> bool: return step.has("answer")).map(func(step: Dictionary) -> bool: return str(step.answer) != "no")
	skills.clear()
	fates.clear()
	goal.clear()
	fights = 0
	spoken.clear()
	pictures = 0
	if steps.is_empty() and _arg("by-hand").is_empty() and not bool(chapter.get("interlude", false)): _problem("no playthrough in its layout")
	var old: Object = view if is_instance_valid(view) else null
	await scene._begin_campaign("el2", ELSecondCampaign.chapter(story, progress), int(progress.difficulty))
	view = scene.campaign_view
	if view == null or view == old:
		_problem("the map did not open: %s" % story.error)
		return
	state = view.state
	director = view.director
	_note("%s difficulty %d" % [chapter_id, int(progress.difficulty)])
	if not _arg("by-hand").is_empty():
		Engine.time_scale = 1.0
		return
	_hero_line()
	var began := Time.get_ticks_msec()
	var idle_since := 0.0
	while true:
		await process_frame
		if float(Time.get_ticks_msec() - began) > float(_arg("limit", "600")) * 1000.0:
			_problem("time limit at step %d %s, script waits for %s" % [at_step, str(steps[at_step]) if at_step < steps.size() else "(end)", str(state.commands.slice(0, 2))])
			break
		_errors()
		if not state.outcome.is_empty() or not is_instance_valid(view): break
		if await _boxes(): idle_since = 0.0
		elif director.encounter != null:
			idle_since = 0.0
			if not await _battle(): break
		elif at_step < steps.size():
			idle_since = 0.0
			await _step(steps[at_step])
		elif director.can_move() and director.movement.is_empty():
			idle_since += root.get_process_delta_time()
			if idle_since > 30.0:
				_problem("the playthrough is over and the chapter is not")
				break
	ended = state.outcome if not state.outcome.is_empty() else ended
	_note("%s ended: %s, day %d, %d battles, %d lines spoken" % [chapter_id, ended, state.day, fights, spoken.size()])
	_hero_line()
	if ended != "win":
		if ended == "lose": _problem("the chapter was lost")
		return
	# The chapter's end writes the autosave for the next one.
	for i in 1200:
		await process_frame
		if is_instance_valid(view) and view.win_lose != null: view.win_lose.closed.emit()
		if scene.front_menu != null and scene.front_menu.is_visible_in_tree(): break
	_errors()

func _layout(chapter: Dictionary) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ELAllodsCampaignProfile.folder.path_join("maps/%s.json" % chapter.id)))
	return data if data is Dictionary else {}

func _hero_line() -> void:
	var hero := state.object(state.main_hero)
	_note("hero %s level %d experience %d life %d deck %s stock %s runes %s known %s skills %s wallet %s" % [hero.get("shape"), int(hero.get("level", 0)), int(hero.get("experience", 0)), int(hero.get("health", 0)),
		_counted(hero.get("cards", [])), hero.get("spell_stock"), hero.get("formulas", []), hero.get("recipes", []), hero.get("skills"), state.players.get(1, {}).get("resources")])

static func _counted(cards: Array) -> Dictionary:
	var result := {}
	for card: String in cards: result[card] = int(result.get(card, 0)) + 1
	return result

func _errors() -> void:
	for source: Object in [state, state.vm, director]:
		if source != null and not str(source.error).is_empty(): _problem("error: " + str(source.error))
	for text: String in catcher.take(): _problem("log: " + text)

## Closes one open box. Whether there was one.
func _boxes() -> bool:
	if view.building_message != null:
		_note("box: " + str(view.building_message.data.get("text", "")).left(110).replace("\n", " "))
		await _wait(0.4)
		if view.building_message != null: view._close_building_message()
		return true
	if view.skills != null:
		await _wait(0.4)
		if view.skills is ELSecondLevelUpView:
			var offers: Array = state.object(state.main_hero).get("skill_offers", [])
			var pick := 0
			for code: String in skills:
				if offers.has(code):
					pick = offers.find(code)
					break
			if not offers.is_empty(): _note("skill %s of %s" % [offers[pick], offers])
			view.skills.select_offer(pick)
			view.skills.press_ok()
		return true
	if not director.dialogue.is_empty():
		var talk := director.dialogue
		var key := str(talk.get("text_id", ""))
		var question := bool(talk.get("question", false))
		# The box follows its camera move.
		for i in 40:
			await _wait(0.15)
			if director.dialogue.is_empty() or not is_instance_valid(view) or view.dialogue_panel != null and view.dialogue_panel.is_visible_in_tree(): break
		await _wait(0.3)
		if director.dialogue.is_empty() or not is_instance_valid(view): return true
		var label := key if not key.is_empty() else str(talk.get("text", "")).left(24)
		if not spoken.has(label):
			spoken[label] = true
			if not key.is_empty() and story.text(key) == key: _problem("no text for " + key)
			if not key.is_empty() and state.object(int(talk.actor)).is_empty(): _problem("nobody speaks " + label)
			elif not key.is_empty() and not state.object(int(talk.actor)).get("visible", true): _problem("%s is said by %s, who is not to be seen" % [label, talk.get("title", "")])
			_note("%s%s %s: %s" % ["? " if question else "", key, talk.get("title", ""), (story.text(key) if not key.is_empty() else str(talk.get("text", ""))).left(90).replace("\n", " ")])
			if not _arg("shots").is_empty() and view.building_message != null:
				view._close_building_message()
				await _wait(0.4)
			await _shot(label)
		var yes: bool = answers.pop_front() if question and not answers.is_empty() else true
		if question: _note("answer " + ("yes" if yes else "no"))
		director.acknowledge("OK" if yes else "Cancel")
		return true
	# The shop opens before the step that led to it is over.
	if director.shop != null and not steps.slice(at_step, at_step + 2).any(func(step: Dictionary) -> bool: return step.has("buy")):
		if view.shop != null: view.shop.cancel_trade()
		await _wait(0.3)
		return true
	return false

func _step(step: Dictionary) -> void:
	if step.has("answer"):
		# Consumed by its question; the list only tells their order.
		at_step += 1
	elif step.has("wait"):
		if str(step.wait) == "idle":
			if director.can_move(): at_step += 1
		else:
			await _wait(float(step.wait))
			at_step += 1
	elif step.has("skills"):
		skills = step.skills
		at_step += 1
	elif step.has("buy"):
		if director.shop == null: _problem("no shop is open for " + str(step))
		else: _buy(step.buy)
		at_step += 1
	elif step.has("goto") and director.shop != null: at_step += 1
	elif not director.can_move(): return
	elif step.has("deck"):
		_deck(step.deck)
		at_step += 1
	elif step.has("runes"):
		var hero := state.object(state.main_hero)
		var wanted := ELAllodsProfile.stones(step.runes)
		for rune in wanted:
			if wanted.count(rune) > hero.get("recipes", []).count(rune): _problem("not enough runes %s" % rune)
		hero.formulas = step.runes.duplicate()
		at_step += 1
	elif step.has("check"):
		if not _lua(str(step.check)): _problem("check failed: " + str(step.check))
		at_step += 1
	elif step.has("lose") or step.has("decline") or step.has("win"):
		var fate: String = step.keys()[0]
		for time in int(step[fate]): fates.append(fate)
		at_step += 1
	elif step.has("reload"):
		at_step += 1
		await _reload()
	elif step.has("goto"):
		if _arg("battles", "force") != "force": _arrange()
		await _goto(step.goto)
	else:
		_problem("unknown step " + str(step))
		at_step += 1

## The quick save and the quick load of the map screen.
func _reload() -> void:
	var before := [_table(state), state.day, _place("ZAK")]
	await view.quick_save()
	var old: Object = view
	await scene._resume_campaign(false, ELSaveSlots.quick_load_path(state), "el2")
	for i in 600:
		if scene.campaign_view != null and scene.campaign_view != old: break
		await process_frame
	view = scene.campaign_view
	if view == null or view == old:
		view = old
		return _problem("the save of day %d does not load" % state.day)
	state = view.state
	director = view.director
	goal.clear()
	_note("loaded day %d" % state.day)
	var after := [_table(state), state.day, _place("ZAK")]
	if str(after) != str(before): _problem("a load changes %s to %s" % [before, after])

static func _table(from: ELAdventureSession) -> Dictionary:
	var notes: Variant = from.vm.globals.get("S")
	return notes.values.duplicate() if notes is Object and "values" in notes else {}

func _global(name: String) -> Variant:
	return state.vm.globals.get(name) if state.vm != null else null

func _lua(expression: String) -> bool:
	var found := RegEx.create_from_string("^\\s*(\\w+)(?:\\.(\\w+))?\\s*(?:(==|~=|>=|<=|>|<)\\s*\"?([^\"]*)\"?)?\\s*$").search(expression)
	if found == null:
		_problem("cannot read the check " + expression)
		return true
	var value: Variant = _global(found.get_string(1))
	if not found.get_string(2).is_empty(): value = value.values.get(found.get_string(2)) if value is Object and "values" in value else null
	var other := found.get_string(4).strip_edges()
	match found.get_string(3):
		"==": return value == null if other == "nil" else str(value) == other or other.is_valid_float() and value is float and is_equal_approx(value, float(other))
		"~=": return value != null if other == "nil" else str(value) != other and not (other.is_valid_float() and value is float and is_equal_approx(value, float(other)))
		">=": return value is float and value >= float(other)
		"<=": return value is float and value <= float(other)
		">": return value is float and value > float(other)
		"<": return value is float and value < float(other)
	return value != null

## {"cell", "id"} of a goal, {} when nothing has that name.
func _place(target: Variant) -> Dictionary:
	if target is Array: return {"cell": Vector2i(int(target[0]), int(target[1])), "id": -1}
	var id: Variant = float(target) if target is float or target is int else _global(str(target))
	if id is float:
		var item := state.object(int(id))
		if not item.is_empty(): return {"cell": Vector2i(int(item.x), int(item.y)), "id": int(id)}
	var x: Variant = _global(str(target) + "_X")
	return {"cell": Vector2i(int(x), int(_global(str(target) + "_Y"))), "id": -1} if x is float else {}

## One order towards the goal. Script stops, boxes, battles and nightfall
## interrupt a walk; the next call goes on from there.
func _goto(target: Variant) -> void:
	if not director.movement.is_empty(): return
	var hero := state.object(state.main_hero)
	var place := _place(target)
	if goal.get("step") != at_step:
		goal = {"step": at_step, "stuck": 0, "days": 0, "from": Vector2i(-1, -1), "used": false, "fights": fights}
		_note("goto %s %s" % [str(target), str(place)])
	if place.is_empty():
		_problem("nothing is called " + str(target))
		at_step += 1
		return
	var item := state.object(place.id)
	var gone: bool = place.id >= 0 and (not item.get("alive", true) or not item.get("visible", true) or place.cell.x < 0)
	var here := Vector2i(int(hero.x), int(hero.y))
	var size: Vector2i = state.grid.footprints.get(place.id, {}).get("size", Vector2i.ONE) if place.id >= 0 else Vector2i.ONE
	var far := maxi(maxi(place.cell.x - here.x, here.x - place.cell.x - size.x + 1), maxi(place.cell.y - here.y, here.y - place.cell.y - size.y + 1))
	# A teleport has taken the hero to where no way leads back to it.
	# Or down at its other end, when it is a shortcut.
	var end := ELXml.value(item.node, "params").split(" ") if item.get("type") == "teleport" and item.has("node") else PackedStringArray()
	var down: bool = end.size() == 2 and here == Vector2i(int(end[0]), int(end[1]))
	var away: bool = item.get("type") == "teleport" and goal.used and far > REACH + 1 and (down or director.grid.approach(here, item).is_empty())
	if away or gone or far <= REACH and (place.id < 0 or goal.used):
		at_step += 1
		return
	if here == goal.from:
		goal.stuck += 1
		if goal.stuck > 3:
			_problem("cannot reach %s at %s: the hero stays at %s (%s)" % [str(target), str(place.cell), str(here), director.notice])
			at_step += 1
			return
		# Out of movement: sleep.
		if goal.stuck > 1:
			goal.days += 1
			director.end_day()
			await _wait(0.5)
			return
	else: goal.stuck = 0
	goal.from = here
	director.notice = ""
	if director.request_move(state.main_hero, place.cell, place.id):
		goal.used = true
		await _wait(0.3)
	elif director.notice.is_empty() and director.can_move(): director.notice = "no way there"

func _buy(codes: Array) -> void:
	var trade := director.shop
	for code: String in codes:
		var found := -1
		for index in trade.zones.shop.size():
			if trade.zones.shop[index].card == code: found = index
		if found < 0 or not trade.move("shop", found, "reserve"): _problem("the shop does not sell " + code)
	var price := trade.bill()
	if trade.commit(): _note("bought %s for %s" % [codes, price])
	else:
		_problem("could not buy %s for %s: %s" % [codes, price, trade.error])
		trade.cancel()
	view.shop.closed.emit()

func _deck(wanted: Dictionary) -> void:
	var hero := state.object(state.main_hero)
	var owned: Dictionary = hero.spell_stock.duplicate()
	for card: String in hero.cards: owned[card] = int(owned.get(card, 0)) + 1
	var next: Array[String] = []
	for code: String in wanted:
		var copies := mini(int(wanted[code]), int(owned.get(code, 0)))
		if copies < int(wanted[code]): _problem("the deck wants %d %s, the hero has %d" % [int(wanted[code]), code, copies])
		for i in copies: next.append(code)
		owned[code] = int(owned.get(code, 0)) - copies
	if next.size() != ELSecondInventory.DECK_SLOTS: return _problem("a deck of %d spells is not taken" % next.size())
	for code: String in owned.keys():
		if int(owned[code]) <= 0: owned.erase(code)
	hero.cards.assign(next)
	hero.spell_stock = owned
	_arrange()
	_note("deck " + str(_counted(hero.cards)))

## The runes on the deck as a player with some sense has them: one on each card
## that takes one, the rest where a version stays payable.
func _arrange() -> void:
	var hero := state.object(state.main_hero)
	var book: ELAllodsProfile = state.map.profile
	var stones: Array = hero.get("recipes", [])
	hero.recipes = []
	hero.formulas = []
	for rune: String in stones: ELAllodsCampaignRules.learn(book, hero, rune)
	var left: Array = stones.duplicate()
	for rune in ELAllodsProfile.stones(hero.formulas): left.erase(rune)
	var most := clampi(int(hero.level) + 2, 4, 7)
	for rune: String in left:
		var places := ELAllodsProfile.sockets(hero.formulas, hero.cards)
		var best := -1
		var least := most + 1
		for slot in places.size():
			var code: String = places[slot] if not places[slot].is_empty() else hero.cards[slot]
			if not book.fits(code, rune): continue
			var price := ELAllodsRunes.full_cost(book, hero.cards[slot], ELAllodsRunes.set_of(ELAllodsRunes.with(code, rune)))
			if price < least:
				best = slot
				least = price
		if best >= 0: hero.formulas = Array(ELAllodsProfile.changed(hero.formulas, hero.cards, best, rune))

# --- Battles --------------------------------------------------------------------

## Whether the chapter goes on.
func _battle() -> bool:
	await _wait(0.8)
	if director.encounter == null: return true
	var encounter := director.encounter
	if encounter.battle == null:
		_problem("a battle without a duel: " + encounter.error)
		return false
	fights += 1
	var side := encounter.player_side()
	var fate: String = fates.pop_front() if not fates.is_empty() else ""
	var players: Array = encounter.battle.setup.players
	var label := "%s/%02d %s" % [chapter_id, fights, str(players[1 - side].title).replace(" ", "_")]
	_note("battle %s level %d life %d against %s level %d life %d%s" % [label, int(players[side].level), int(players[side].health), players[1 - side].get("shape", ""), int(players[1 - side].level), int(players[1 - side].health),
		", fought by " + players[side].champion if players[side].has("champion") else ""])
	_hero_line()
	await _shot("battle-panel")
	if fate == "decline":
		_note("declined")
		view.decline_encounter()
		await _wait(1.0)
		if director.encounter != null: _problem("the battle %s cannot be declined" % label)
		return director.encounter == null
	if _arg("battles") == "measure" and (_arg("only").is_empty() or label.get_slice(" ", 0) in _arg("only").split(",")): _measure(encounter.battle, side, label)
	view.begin_encounter()
	for i in 600:
		await process_frame
		if scene.duel != null and scene._campaign_battle() == scene.duel: break
	if scene._campaign_battle() == null:
		_problem("the battle %s did not open" % label)
		return false
	await _wait(3.0)
	await _shot("battle")
	var duel: ELDuel = scene.duel
	var mine: int = scene._battle_player_side(duel)
	if _arg("battles") == "fight":
		var result := _fight(duel, [0, 1])
		print("BATTLE %s difficulty=%d winner=%s rounds=%d life=%d/%d ended=%s" % [label, state.difficulty, "player" if duel.winner == mine else "enemy", duel.round_number, duel.heroes[mine].health, duel.heroes[1 - mine].health, result])
	else:
		duel.heroes[mine if fate == "lose" else 1 - mine].health = 0
		duel._check_winner()
	scene._refresh()
	var won: bool = duel.winner == mine
	for i in 6000:
		await process_frame
		if scene._campaign_battle() == null: break
		if not won and scene.get("ending") != null: break
	if scene._campaign_battle() != null and won:
		_problem("the battle %s did not close" % label)
		return false
	if fate == "lose":
		_note("lost, as asked")
		for i in 600:
			await process_frame
			if view.lose_battle != null: break
		await _wait(1.0)
		await _shot("lost")
		if view.lose_battle != null: view.lose_battle.dismiss()
		await _wait(1.0)
		if scene._campaign_battle() != null or director.encounter != null: _problem("the lost battle %s did not close" % label)
		if not state.object(state.main_hero).get("alive", false): _problem("the hero is dead after " + label)
		return director.encounter == null
	if not won:
		_problem("lost the battle " + label)
		ended = "lose"
		return false
	await _wait(1.0)
	return true

## Plays this battle again and again from its start with other shuffles.
func _measure(battle: ELDuel, side: int, label: String) -> void:
	var share := _arg("shard", "0/1").split("/")
	for game in int(_arg("games", "8")):
		if game % int(share[1]) != int(share[0]): continue
		var copy := ELAdventureEncounter.new_battle(battle.profile)
		if not copy.start(battle.profile, [label, game].hash() & 0x7fffffff, battle.setup.duplicate(true)):
			_problem("%s cannot be dealt again: %s" % [label, copy.error])
			return
		var full := [int(copy.heroes[side].health), int(copy.heroes[1 - side].health)]
		var result := _fight(copy, [0, 1])
		print("BATTLE %s difficulty=%d game=%d first=%s winner=%s turns=%d life=%d/%d foe=%d/%d ended=%s" % [label, state.difficulty, game,
			"player" if int(copy.setup.get("first_side", 0)) == side else "enemy", "player" if copy.winner == side else ("enemy" if copy.winner >= 0 else "none"), copy.round_number, copy.heroes[side].health, full[0], copy.heroes[1 - side].health, full[1], result])
		if copy.scripts != null: copy.scripts.close()

## Both sides by the game's stronger opponent, at once.
func _fight(duel: ELDuel, smart: Array) -> String:
	duel.smart_sides.assign(smart)
	ELCombatSearch.reset_caches()
	if not _arg("engine-ms").is_empty(): ELCombatSearch.smart_engine_ms = int(_arg("engine-ms"))
	var mark := []
	var orders := 0
	while duel.phase != ELDuel.Phase.FINISHED:
		if duel.round_number > 60: return "rounds"
		var here := [duel.turn_serial, duel.phase, duel.active_side()]
		if here != mark:
			mark = here
			orders = 0
		orders += 1
		if orders > 80:
			duel.end_phase()
			continue
		ELCombatBrain.prepare(duel)
		var asked := ELCombatSearch.request(duel)
		var stats := {}
		var copy := duel.search_copy()
		var command := ELCombatSearch.think(copy, stats, false, asked)
		if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
		ELPracticeAI.send(duel, command, false, asked)
	return "won"
