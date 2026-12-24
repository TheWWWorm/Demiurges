extends SceneTree
## Plays the Allods campaign the way people do, not the way it was planned:
## without a window, on the game's own rules, at random and always from a seed.
## A player wanders, talks to everybody in any order and twice, takes optional
## things or none, says no, loses and declines battles, sells his cards, sleeps
## for weeks, clicks elsewhere in the middle of a walk, saves and loads at any
## moment, at any hour. Then he plays on sensibly, and the chapter has to end.
## Reports script errors, chapters that cannot be finished, speakers nobody
## sees, figures inside each other or inside walls, saves that change the world
## and lines that are not true when they are said (TRUTHS). Exit code 1 when
## anything was found.
##
##   godot --headless --path game --script ../tools/allods_campaign_odd.gd -- \
##       [--chapter=N] [--runs=24] [--seed=1] [--shard=I/N] [--acts=60] [--verbose] \
##       [--story=<folder>]
##
## --chapter: only this one; otherwise all. A problem names chapter and seed:
##   --chapter=2 --seed=17 --runs=1 --verbose plays that run again.
## --story: another campaign folder, such as a copy while the real one is edited.
## --shard=I/N: only every Nth seed, for several processes.
## With and without Lost in Astral by turns when it is installed.
const Rules := preload("res://src/allods/campaign_rules.gd")
const Campaign := preload("res://src/allods/campaign_profile.gd")
const FRAME := 0.26

## What must hold when a line is said, by its key: a field of the script's S,
## an operator and a value, joined by "and".
const TRUTHS := {
	"MV_AL1_S12_P03": "Babur == nil",
	"MV_AL2_S02_P07": "Eye == Lost",
	"MV_AL2_S04_P03": "Eye == Lost",
	"MV_AL2_S04_P06": "Konnar == nil",
	"MV_AL2_S05_P08": "Eye == Lost",
	"MV_AL2_S06_P06": "Naya != nil",
	"MV_AL2_S09_P03": "Naya != nil",
	"MV_AL2_S10_P01": "Eileen != nil and Konnar != nil",
	"MV_AL2_S11_P02": "Eye == Back",
	"MV_AL2_S11_P06": "Eileen != nil and Mirabell != nil and Naya != nil",
	"MV_AL2_S12_P03": "Eye == Lost",
	"MV_AL2_S12_P04": "Eye == Lost and Naya != nil",
	"MV_AL2_S12_P06": "Offers == 1",
	"MV_AL2_S12_P07": "Eileen == nil and Mirabell == nil",
	"MV_AL2_S12_P08": "Eileen == nil and Mirabell != nil",
	"MV_AL2_S12_P09": "Eileen != nil and Mirabell == nil",
	"MV_AL2_S12_P10": "Eila != nil and Konnar == nil",
	"MV_AL2_S12_P11": "Gate == nil and Offers == 2",
	"MV_AL3_S03_P01": "Kharad != nil",
	"MV_AL3_S07_P03": "Kharad != nil",
	"MV_AL3_S10_P01": "Answer == nil",
	"MV_AL3_S10_P03": "Answer == nil",
	"MV_AL4_S04_P01": "Siege == Over",
	"MV_AL4_S09_P01": "Konnar != nil and Eileen != nil and Appendix != nil",
	"MV_AL4_S12_P04": "Door == nil",
}

## Kinds of players: chance of winning, of declining the panel, of a save in a
## frame, of a yes, of another order in the middle of a walk, days slept, and
## whether optional places tempt him.
const PLAYERS: Array[Dictionary] = [
	{"name": "curious", "win": 0.9, "decline": 0.1, "save": 0.002, "yes": 0.5, "turn": 0.05, "sleep": 0.05, "seek": "all"},
	{"name": "hasty", "win": 1.0, "decline": 0.0, "save": 0.0, "yes": 1.0, "turn": 0.0, "sleep": 0.0, "seek": "needed"},
	{"name": "unlucky", "win": 0.35, "decline": 0.2, "save": 0.004, "yes": 0.3, "turn": 0.02, "sleep": 0.05, "seek": "all"},
	{"name": "restless", "win": 0.8, "decline": 0.3, "save": 0.02, "yes": 0.5, "turn": 0.4, "sleep": 0.02, "seek": "all"},
	{"name": "sleeper", "win": 0.7, "decline": 0.1, "save": 0.002, "yes": 0.0, "turn": 0.05, "sleep": 0.4, "seek": "people"},
	{"name": "merchant", "win": 0.9, "decline": 0.0, "save": 0.005, "yes": 0.7, "turn": 0.05, "sleep": 0.1, "seek": "goods"},
]

var host: ELProfile
var profiles: Array[ELAllodsCampaignProfile] = []
var profile: ELAllodsCampaignProfile
var rng := RandomNumberGenerator.new()
var player := {}
var state: ELAdventureSession
var director: ELAdventureDirector
var layout := {}
var tag := ""
var verbose := false
var problems := {}
var heard := {}
var stats := {"runs": 0, "battles": 0, "lost": 0, "declined": 0, "saves": 0, "lines": 0, "days": 0}
var clock: ELDayNight
## In the second half everything is won and answered with yes, at the second
## try at the latest.
var sensible := false
var tried := {}

func _arg(name: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--" + name: return "1"
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	var roots: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	host = ELProfile.new()
	if not roots is Dictionary or not host.mount("el2", str(roots.get("el2", ""))):
		print("SKIP: Etherlords II is not configured")
		return quit(0)
	if not _arg("story").is_empty(): Campaign.folder = _arg("story")
	var full := Campaign.of(host)
	if full == null:
		print("SKIP: " + Campaign.problem)
		return quit(0)
	profiles.append(full)
	if full.lia:
		var bare := Campaign.new()
		if bare.open(host, Campaign.paths(host), false) and bare._add_campaign(host): profiles.append(bare)
	verbose = not _arg("verbose").is_empty()
	# The map screen's clock, for the scripts that ask for the hour.
	clock = ELDayNight.new()
	clock.name = "DayNight"
	clock.settings = ELSettings.new()
	root.add_child(clock)
	var share := _arg("shard", "0/1").split("/")
	var first := int(_arg("seed", "1"))
	for row in Campaign.chapters().size():
		if not _arg("chapter").is_empty() and int(_arg("chapter")) != row: continue
		var runs := 2 if bool(Campaign.chapters()[row].get("interlude", false)) else int(_arg("runs", "24"))
		for number in range(first, first + runs):
			if number % int(share[1]) == int(share[0]): _play(row, number)
	var unheard := []
	for line: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(Campaign.folder.path_join("lines.json"))):
		if not heard.has(line.key) and str(line.speaker) != "NARRATOR" and (_arg("chapter").is_empty() or str(line.key).begins_with("MV_AL%s_" % _arg("chapter"))): unheard.append(line.key)
	print("never said: ", " ".join(unheard) if not unheard.is_empty() else "-")
	for text: String in problems: print("PROBLEM x%d %s" % [problems[text].size(), text], "  seeds ", problems[text].slice(0, 8))
	print("ALLODS CAMPAIGN ODD: %s, %d problem(s)" % [stats, problems.size()])
	quit(1 if not problems.is_empty() else 0)

func _problem(text: String) -> void:
	var known: Array = problems.get_or_add(tag.get_slice(" ", 0) + ": " + text, [])
	var number := tag.get_slice(" ", 1)
	if not known.has(number): known.append(number)
	if verbose: print("PROBLEM %s: %s" % [tag, text])

func _note(text: String) -> void:
	if verbose: print("  %s day %d %s" % [_here(), state.day, text])

func _here() -> Vector2i:
	var hero := state.object(state.main_hero)
	return Vector2i(int(hero.x), int(hero.y))

# --- One run --------------------------------------------------------------------

func _play(row: int, number: int) -> void:
	var chapter: Dictionary = Campaign.chapters()[row]
	tag = "%s %d" % [chapter.id, number]
	rng.seed = hash([row, number])
	seed(hash([number, row]))
	player = PLAYERS[number % PLAYERS.size()]
	profile = profiles[(number / PLAYERS.size()) % profiles.size()]
	sensible = false
	tried.clear()
	clock.phase = rng.randf()
	stats.runs += 1
	layout = JSON.parse_string(FileAccess.get_file_as_string(Campaign.folder.path_join("maps/%s.json" % chapter.id)))
	var progress := ELSecondCampaign.new_story(number % 3)
	progress.merge({"row": row, "index": row, "played": range(row)}, true)
	progress.intermission = {"wallet": {}, "hero": {}, "variables": {"AL_FLAG_gate": float(number % 3), "AL_FLAG_kir": float(number / 2 % 2)}}
	if verbose: print("--- %s: a %s player, difficulty %d%s" % [tag, player.name, int(progress.difficulty), ", LiA" if profile.lia else ""])
	var scenario := ELSecondCampaign.chapter(profile, progress)
	var map := ELAdventureMap.new()
	if not map.load_map(profile, str(scenario.get("file_name", ""))): return _problem("does not open: " + map.error)
	state = ELAdventureSession.new()
	if not state.start(map, int(progress.difficulty), number, str(scenario.script), 1, true): return _problem("does not start: " + state.error)
	state.scenario = scenario.duplicate(true)
	var refused := ELSecondCampaign.start_chapter(state, progress)
	if not refused.is_empty(): return _problem(refused)
	_burden(number)
	director = ELAdventureDirector.new()
	if not director.build(state): return _problem("director: " + director.error)
	_listen()
	if bool(chapter.get("interlude", false)):
		_settle(3000)
		if state.outcome != "win": _problem("the scene does not end")
		return state.close()
	_settle()
	for act in int(_arg("acts", "60")):
		if not _alive(): break
		_act()
	if _alive(): _go_on()
	if state.outcome != "win" and director.error.is_empty(): _problem("cannot be finished: S = %s, hero at %s" % [_script_table("S"), _here()])
	stats.days += state.day
	if verbose: print("--- %s: %s on day %d, S = %s" % [tag, state.outcome, state.day, _script_table("S")])
	state.close()

## The bag at both ends: nothing but the book, or everything four times over;
## an empty purse or a fat one.
func _burden(number: int) -> void:
	var hero := state.object(state.main_hero)
	match number % 4:
		1:
			for code: String in ELAllodsData.CARDS:
				if profile.table("CombatSpells").has(code): ELSpellInventory.add(profile, hero, code, 4)
			state.add_experience(state.main_hero, 100000)
			state.players[1].resources.merge({"Herbs": 99999, "Gems": 99999, "Flames": 99999}, true)
		2: state.players[1].resources.merge({"Herbs": 0, "Gems": 0, "Flames": 0}, true)

func _alive() -> bool:
	return state.outcome.is_empty() and director.error.is_empty() and state.error.is_empty()

func _listen() -> void:
	director.fast_mode = true
	director.presentation.connect(func(data: Dictionary) -> void:
		if data.kind == "dialogue": _hear(data.dialogue)
		elif data.kind == "error": _problem("error: " + str(data.text))
		elif data.kind == "notice" and data.text == ELAdventureDirector.BATTLE_REFUSED: _problem("a battle is refused: " + director.battle_refusal))

func _script_table(name: String) -> Dictionary:
	var value: Variant = state.vm.globals.get(name)
	return value.values if value is Object and "values" in value else {}

# --- What is said ---------------------------------------------------------------

func _hear(talk: Dictionary) -> void:
	var key := str(talk.get("text_id", ""))
	if key.is_empty(): return
	stats.lines += 1
	heard[key] = int(heard.get(key, 0)) + 1
	_note("%s %s: %s" % [key, talk.title, profile.text(key).left(80).replace("\n", " ")])
	if profile.text(key) == key: _problem("no text " + key)
	var speaker := state.object(int(talk.actor))
	if speaker.is_empty() or not speaker.get("alive", true) or not speaker.get("visible", true): return _problem("%s is said by nobody to be seen" % key)
	var far := (Vector2i(int(speaker.x), int(speaker.y)) - _here()).abs()
	if maxi(far.x, far.y) > 12 and not layout.id in ["al0_fragment", "al5_epilogue"]: _problem("%s is said %d cells away" % [key, maxi(far.x, far.y)])
	if TRUTHS.has(key) and not _holds(TRUTHS[key]): _problem("%s is not true: %s with S = %s" % [key, TRUTHS[key], _script_table("S")])
	_look_round()

func _holds(rule: String) -> bool:
	var notes := _script_table("S")
	for part: String in rule.split(" and "):
		var words := part.split(" ", false)
		var value: Variant = notes.get(words[0])
		var other := words[2]
		var same := value == null if other == "nil" else str(value) == other or value is float and other.is_valid_float() and is_equal_approx(value, float(other))
		if same != (words[1] == "=="): return false
	return true

## Nobody stands in anybody, or in a wall.
func _look_round() -> void:
	var cells := {}
	for id: int in state._mobs():
		var item := state.object(id)
		if not item.get("alive", false) or not item.get("visible", true) or int(item.x) < 0: continue
		var at := Vector2i(int(item.x), int(item.y))
		if director.movement.get("id") == id: continue
		if cells.has(at): _problem("%s and %s share a cell" % [_name(cells[at]), _name(id)])
		cells[at] = id
		if director.grid.passability(at, false, false) < 0: _problem("%s stands in something at %s" % [_name(id), at])

func _name(id: int) -> String:
	for name: Variant in state.vm.globals:
		if name is String and name == name.to_upper() and state.vm.globals[name] is float and int(state.vm.globals[name]) == id and not name.ends_with("_X") and not name.ends_with("_Y"): return name
	return str(state.object(id).get("title", id))

# --- Time -----------------------------------------------------------------------

## Runs the game until the hero may be ordered about.
func _settle(limit := 6000) -> void:
	for frame in limit:
		if not _alive(): return
		if _frame() and frame > 2: return
	_problem("the game stays busy: %s, S = %s" % [state.commands.slice(0, 2), _script_table("S")])

## One frame with the player's answer to whatever is on the screen. Whether the
## hero is free now.
func _frame() -> bool:
	if not sensible and rng.randf() < float(player.save): _save_and_load()
	if not director.dialogue.is_empty():
		var answer := "OK"
		if bool(director.dialogue.get("question", false)):
			answer = "OK" if rng.randf() < float(player.yes) or sensible and not _first_try(str(director.dialogue.get("text_id", ""))) else "Cancel"
			_note("answers " + answer)
		director.acknowledge(answer)
	elif director.encounter != null: _battle()
	elif director.shop != null: _trade()
	else:
		director.advance(FRAME)
		_level_up()
	if not state.error.is_empty(): _problem("error: " + state.error)
	if not director.can_move() or not director.movement.is_empty(): return false
	_look_round()
	return true

func _first_try(name: String) -> bool:
	if tried.has(name): return false
	tried[name] = true
	return true

func _level_up() -> void:
	var hero := state.object(state.main_hero)
	while int(hero.get("skill_points", 0)) > 0 and not hero.get("skill_offers", []).is_empty():
		if not state.choose_skill(state.main_hero, str(hero.skill_offers[rng.randi() % hero.skill_offers.size()])): return

func _battle() -> void:
	var encounter := director.encounter
	var foe := encounter.opponent_id if encounter.hero_id == state.main_hero else encounter.hero_id
	stats.battles += 1
	if not sensible and rng.randf() < float(player.decline):
		stats.declined += 1
		_note("declines " + _name(foe))
		if not director.decline_encounter(): _problem("the battle against %s cannot be declined: %s" % [_name(foe), director.error])
		return
	var won := rng.randf() < float(player.win) or sensible and not _first_try(_name(foe))
	var side := encounter.player_side()
	var champion := Rules.champion_of(encounter.battle, side)
	_note("%s %s%s" % ["beats" if won else "loses to", _name(foe), " as " + champion if not champion.is_empty() else ""])
	if not won: stats.lost += 1
	encounter.battle.heroes[1 - side if won else side].health = 0
	encounter.battle._check_winner()
	if not director.finish_encounter(): _problem("the battle against %s does not end: %s" % [_name(foe), director.error])
	if not state.object(state.main_hero).get("alive", false): _problem("the hero is dead after " + _name(foe))

# --- Saves ----------------------------------------------------------------------

func _world() -> Dictionary:
	var result := {"S": _script_table("S").duplicate(), "D": _script_table("D").duplicate(), "commands": state.commands.size(), "day": state.day}
	for id: int in state.objects:
		var item := state.object(id)
		result[id] = [item.get("visible"), item.get("alive"), item.get("enabled"), int(item.get("x", -1)), int(item.get("y", -1))]
	return result

func _save_and_load() -> void:
	# The game itself does not save with a shop open.
	if director.shop != null or not _alive(): return
	stats.saves += 1
	_note("saves and loads")
	var before := _world()
	var codec := ELAdventureSave.new()
	var document := codec.encode(director, {})
	if document.is_empty(): return _problem("does not save: " + codec.error)
	var read := codec.decode(JSON.parse_string(JSON.stringify(document, "", true, true)), {"el2": profile})
	if read.is_empty(): return _problem("does not load: " + codec.error)
	state.close()
	state = read.state
	director = read.director
	_listen()
	var after := _world()
	for key: Variant in before:
		if str(before[key]) != str(after.get(key)): _problem("a load changes %s from %s to %s" % [_name(key) if key is int else key, before[key], after.get(key)])

# --- What a player does ---------------------------------------------------------

func _act() -> void:
	var dice := rng.randf()
	if dice < float(player.sleep):
		for day in rng.randi_range(1, 12):
			director.end_day()
			_settle()
			if not _alive(): return
		return
	if dice > 0.96: return _sort_book()
	if dice > 0.88: return _walk(Vector2i(rng.randi() % state.map.width, rng.randi() % state.map.height), -1)
	var target := _temptation()
	if target >= 0: _walk(Vector2i(int(state.object(target).x), int(state.object(target).y)), target)

## Something on the map the player may click, near things more often.
func _temptation() -> int:
	var found := []
	for id: int in state.objects:
		var item := state.object(id)
		if id == state.main_hero or not item.get("visible", true) or not item.get("placed", true) or int(item.get("x", -1)) < 0: continue
		var living: bool = item.type in ["hero", "monster"]
		if living and not item.alive: continue
		var place: bool = item.type in ["spell_shop", "teleport", "corpse", "specialization", "prison", "lake", "reflectingeye"] or item.group in ["resource_cuts", "buildings"] or ELResourceSites.TYPES.has(item.group) or item.get("script_usable", false)
		if not living and not place: continue
		match str(player.seek):
			"needed": if not living: continue
			"people": if not living or state.hostile(state.object(state.main_hero), item) and rng.randf() < 0.7: continue
			"goods": if living and rng.randf() < 0.6: continue
		found.append(id)
	if found.is_empty(): return -1
	var best := -1
	for time in 3:
		var id: int = found[rng.randi() % found.size()]
		if best < 0 or _distance(id) < _distance(best): best = id
	return best

func _distance(id: int) -> int:
	return (Vector2i(int(state.object(id).x), int(state.object(id).y)) - _here()).length_squared()

## One order and what comes of it; sometimes another one before it is done.
func _walk(to: Vector2i, target: int) -> void:
	_note("goes to %s %s" % [_name(target) if target >= 0 else "", to])
	if not director.request_move(state.main_hero, to, target): return _note("cannot: %s free %s passable %s" % [director.notice, director.can_move(), director.grid.passability(_here())])
	for frame in 4000:
		if not _alive(): return
		if _frame(): return
		if not sensible and not director.movement.is_empty() and director.movement.id == state.main_hero and rng.randf() < float(player.turn) * 0.1:
			var other := _temptation()
			if other >= 0:
				_note("changes his mind for " + _name(other))
				director.request_move(state.main_hero, Vector2i(int(state.object(other).x), int(state.object(other).y)), other)
			if rng.randf() < 0.3: director.end_day()
	_problem("a walk does not end: %s" % [state.commands.slice(0, 2)])

## Buys and sells without sense; what is left must still be a book.
func _trade() -> void:
	var trade := director.shop
	for time in rng.randi_range(0, 30):
		var from: String = ["reserve", "shop", "book"][rng.randi() % 3]
		var into: String = ["shop", "reserve", "book"][rng.randi() % 3]
		if not trade.zones[from].is_empty(): trade.move(from, rng.randi() % trade.zones[from].size(), into)
	if not trade.commit(): trade.cancel()
	director.shop = null

func _sort_book() -> void:
	var bag := ELSecondInventory.new()
	if not bag.open(state, state.main_hero): return
	for time in rng.randi_range(0, 24):
		bag.click_bag(rng.randi() % maxi(1, bag.bag.size()))
		bag.click_deck(rng.randi() % ELSecondInventory.DECK_SLOTS)
	if bag.problem().is_empty(): bag.accept()

# --- The sensible end -----------------------------------------------------------

## The layout's own way through, everything won: whatever the first half did,
## this has to end the chapter.
func _go_on() -> void:
	sensible = true
	_note("=== plays on sensibly")
	var steps: Array = layout.playthrough.duplicate()
	# Then whatever else may be clicked: a door once refused is opened there.
	for item: Dictionary in layout.get("buildings", []): steps.append({"goto": item.get("name", "")})
	for round in 3:
		for step: Dictionary in steps:
			if not step.has("goto"): continue
			for time in 6:
				if not _alive(): return
				var id: Variant = state.vm.globals.get(str(step.goto))
				if not id is float: break
				var item := state.object(int(id))
				if not item.get("alive", true) or not item.get("visible", true) or int(item.get("x", -1)) < 0: break
				var from := _here()
				_walk(Vector2i(int(item.x), int(item.y)), int(id))
				if _distance(int(id)) <= 2 or _here() == from: break
			if not _alive(): return
