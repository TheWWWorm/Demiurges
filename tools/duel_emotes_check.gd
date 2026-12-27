extends SceneTree
## Headless check of the heroes' remarks in duels (ELDuelEmotes,
## ELDuelEmoteView, option "emotes"): which turns are remarked on and by
## whom, how seldom, that a turn is judged by the Smarter computer player's own
## reading (the one the battle adviser shows), that nothing of the duel or of
## the shared random numbers is touched, the texts in three languages,
## and in the real battle view the opponent's bubble, the choice of six,
## another player's emotes, silencing, the option and the Original computer.
##
##   godot --headless --path game --script ../tools/duel_emotes_check.gd [-- --edition=el2]
##
## Needs the original games' files (user://profiles.json); a game without
## them is skipped. Settings are never written.

var failures := 0
var checked := 0

func check(ok: bool, what: String) -> void:
	checked += 1
	if ok: return
	failures += 1
	print("FAIL: " + what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var editions := ["el1", "el2"]
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--edition="): editions = [argument.substr(10)]
	_texts()
	_creature_texts()
	_gate()
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	for edition: String in editions:
		var profile := ELProfile.new()
		if paths is not Dictionary or not paths.has(edition) or not profile.mount(edition, str(paths[edition])):
			print("SKIP: no %s files configured (user://profiles.json)" % edition)
			continue
		_swings(profile)
		_pace(profile)
		_creatures(profile)
		_taunts(profile)
		_untouched(profile)
		if edition == "el2": _battlegrounds(profile)
		await _battle(edition)
		await _map_battles(edition)
	print("DUEL EMOTES: %d checks, %d failure(s)" % [checked, failures])
	quit(0 if failures == 0 else 1)

# --- Texts ----------------------------------------------------------------------

func _texts() -> void:
	check(ELDuelEmotes.IDS == ["greetings", "well_played", "thanks", "wow", "oops", "threaten"], "the six emotes other players' games know")
	for wrong: Variant in ["", "Wow", "hello", 3, null, ["wow"], &"nothing"]: check(not ELDuelEmotes.valid(wrong), "%s is no emote" % str(wrong))
	var latin := RegEx.create_from_string("[A-Za-z]")
	var said := {}
	for id: String in ELDuelEmotes.IDS:
		check(ELDuelEmotes.valid(id), id + " is an emote")
		said[ELDuelEmotes.CAPTIONS[id]] = true
		check(ELDuelEmotes.lines(id).size() >= 3, id + " has several lines for anyone")
		for edition: String in ["el1", "el2"]:
			for faction: String in ELCatalog.FACTIONS.keys():
				var known := ELDuelEmotes.lines(id, faction, edition)
				check(known.size() > ELDuelEmotes.lines(id).size(), "%s: %s has its own line for %s" % [edition, faction, id])
				for pick in [-3, 0, 1, 7, 999]: check(ELDuelEmotes.line(id, faction, edition, pick) in known, "any pick is a line")
				for text: String in known: said[text] = true
	for faction: String in ELCatalog.FACTIONS.keys():
		for id: String in [ELDuelEmotes.FAREWELL, ELDuelEmotes.TAUNT]:
			check(ELDuelEmotes.lines(id, faction).size() > ELDuelEmotes.lines(id).size(), "%s has a line of its own for %s" % [faction, id])
			for text: String in ELDuelEmotes.lines(id, faction): said[text] = true
	for id: String in [ELDuelEmotes.FAREWELL, ELDuelEmotes.TAUNT]: check(not ELDuelEmotes.valid(id), "no player can send a " + id)
	check(ELDuelEmotes.line("nothing").is_empty(), "no words for an unknown emote")
	for text: String in ["Emotes", "Mute", "Unmute", "Speak to the opponent", "Speak to the opponent (%s)", load("res://src/duel/view.gd").EMOTES_HELP]: said[text] = true
	for text: String in said:
		var russian := ELRemakeText.say(text, "ru")
		check(russian != text and latin.search(russian.replace("%s", "")) == null, "Russian for \"%s\": %s" % [text.left(60), russian.left(60)])
		check(ELRemakeFrench.TEXTS.has(text) and ELRemakeText.say(text, "fr") != text, "French for \"%s\"" % text.left(60))
		if text.length() < 60:
			for spoken: String in ELRemakeText.LANGUAGES: check(ELRemakeText.say(text, spoken).length() <= 40, "short enough in %s: %s" % [spoken, ELRemakeText.say(text, spoken)])

## Four lines for each creature, in three languages, none of them used twice.
func _creature_texts() -> void:
	var latin := RegEx.create_from_string("[A-Za-z]")
	var used := {"en": {}, "ru": {}, "fr": {}}
	for code: String in ELCreatureLines.LINES:
		var rows: Array = ELCreatureLines.LINES[code]
		check(rows.size() == 4 and rows.all(func(row: Array) -> bool: return row.size() == 3), code + " has four lines in three languages")
		for row: Array in rows:
			check(latin.search(row[1]) == null, "%s: Russian: %s" % [code, row[1]])
			for i in 3:
				var spoken: String = ["en", "ru", "fr"][i]
				check(not str(row[i]).is_empty() and str(row[i]).length() <= 40, "%s: fits its bubble: %s" % [code, row[i]])
				check(not used[spoken].has(row[i]), "%s: nobody else says \"%s\"" % [code, row[i]])
				used[spoken][row[i]] = true
				check(ELRemakeText.say(row[0], spoken) == row[i], "%s: \"%s\" is shown in %s" % [code, row[0], spoken])
	# The Allods campaign's own creatures lead battles on its maps.
	var island: Dictionary = load("res://src/allods/data.gd").CARDS
	for code: String in island:
		if island[code].type == "Creature": check(ELCreatureLines.LINES.has(code), code + " of the Allods campaign has lines of its own")
	for id: String in ELDuelEmotes.IDS + [ELDuelEmotes.FAREWELL, ELDuelEmotes.TAUNT]:
		check(not ELCreatureLines.line("BATT", id).is_empty(), "a creature has a line for " + id)
	check(ELCreatureLines.line("", "wow").is_empty() and ELCreatureLines.line("BATT", "nothing").is_empty(), "nobody else has one")

## Every creature of the game that can lead a side is known by its code, says
## its own lines once a duel, and then what its faction says.
func _creatures(profile: ELProfile) -> void:
	var name := profile.id
	for code: String in profile.table("CombatCreatures"): check(ELCreatureLines.LINES.has(code), "%s: %s has lines of its own" % [name, code])
	var leaders := 0
	if name == "el1":
		for row: Dictionary in profile.table("Monsters").values():
			var code := ELCreatureLines.leader(profile, {"kind": "monster", "monster_name": row.Name, "monster_difficulty": int(row.get("DifficultyLevel", 0))})
			check(ELCreatureLines.LINES.has(code), "%s: %s speaks as itself (%s)" % [name, row.Name, code])
			leaders += 1
	else:
		for shape: String in profile.table("Shapes"):
			# People (he* figures) speak like heroes.
			if not String(profile.table("Shapes")[shape].get("Model", "")).begins_with("cr"): continue
			var code := ELCreatureLines.leader(profile, {"kind": "monster", "shape": shape})
			check(ELCreatureLines.LINES.has(code), "%s: %s speaks as itself (%s)" % [name, shape, code])
			leaders += 1
	check(leaders > 100, "%s: %d leaders looked at" % [name, leaders])
	check(ELCreatureLines.leader(profile, {"kind": "hero", "shape": "DragonRed"}).is_empty(), name + ": a hero speaks as a hero")
	var duel := _duel(profile)
	var talk := ELDuelEmotes.new()
	for i in 2:
		talk.begin(duel, 1, false)
		check(talk.words("threaten", "Red", "BATT") == ELCreatureLines.line("BATT", "threaten"), name + ": its own words first, in every duel")
		check(talk.words("taunt", "Red", "BATT") in ELDuelEmotes.lines("taunt", "Red", name), name + ": then its faction's")
		check(talk.words("wow", "Red", "BATT") == ELCreatureLines.line("BATT", "wow"), name + ": and its own again for something else")

## A duel led by the creature met on a map: its turns can be weighed, and
## nothing of the duel changes by that.
func _weighs(duel: ELDuel, what: String) -> void:
	var played := duel.search_copy()
	played.searching = false
	var state := var_to_str(played.snapshot())
	var before := ELDuelEmotes.note(played)
	check(var_to_str(played.snapshot()) == state, what + ": noting a turn changes nothing")
	var turn := played.turn_serial
	for i in 6:
		if played.turn_serial != turn or played.phase == ELDuel.Phase.FINISHED: break
		played.end_phase()
	var now := ELDuelEmotes.note(played)
	state = var_to_str(played.snapshot())
	var told := ELDuelEmotes.weigh(before, now)
	check(not told.is_empty() and absf(told.gain) < 0.05, what + ": a turn passed is weighed as one (%s)" % told)
	check(var_to_str(played.snapshot()) == state, what + ": and weighing changes nothing")

func _gate() -> void:
	var open := {"option": true, "level": 2, "watched": false, "auto": false, "replay": false, "tutorial": false, "puzzle": false, "network": false, "hot_seat": false}
	check(ELDuelEmotes.allowed(open), "the Smarter computer speaks")
	for level in [0, 1]: check(not ELDuelEmotes.allowed(open.merged({"level": level}, true)), "duel AI level %d is silent" % level)
	check(not ELDuelEmotes.allowed(open.merged({"option": false}, true)), "the option off silences it")
	for reason: String in open:
		if reason not in ["option", "level"]: check(not ELDuelEmotes.allowed(open.merged({reason: true}, true)), "silent when " + reason)
	var settings := ELSettings.new()
	check(settings.values.get("emotes") == true, "the option is on by default")
	for junk: Variant in ["yes", 3, null, [], {}]:
		check(ELSettings._clean("emotes", junk, true) == true, "a saved %s is no value for it" % str(junk))
	check(ELSettings._clean("emotes", false, true) == false, "a saved choice is kept")

# --- Which turns ------------------------------------------------------------------

func _duel(profile: ELProfile, seed_value := 5) -> ELDuel:
	var duel := ELDuel.new()
	var players := []
	for faction: String in ["Green", "Red"]: players.append({"faction": faction, "deck": ELCatalog.STARTERS[faction], "level": 6})
	check(duel.start(profile, seed_value, {"players": players}), "a duel starts: " + duel.error)
	return duel

func _strongest(profile: ELProfile) -> String:
	var best := ""
	for card: String in profile.table("CombatCreatures"):
		var price := int(profile.table("CombatSpells").get(card, {}).get("Cost", 0))
		if price == 5 and ELCatalog.flags(profile.table("CombatCreatures")[card]).is_empty() and (best.is_empty() or card < best): best = card
	return best

## A turn's worth: the chance to win after it against the turn passed.
func _swings(profile: ELProfile) -> void:
	var name := profile.id
	var duel := _duel(profile)
	var card := _strongest(profile)
	var mover := duel.attacker
	for side in 2:
		for i in 3: duel._summon(side, card)
	var foes: Array = duel.army(1 - mover).map(func(c: Dictionary) -> int: return int(c.id))
	var own: Array = duel.army(mover).map(func(c: Dictionary) -> int: return int(c.id))
	# The turn passed, but for the creatures that go in it.
	var told := func(gone: Array) -> Dictionary:
		var played := duel.search_copy()
		played.searching = false
		var before := ELDuelEmotes.note(played)
		for id: int in gone: played.creatures.erase(id)
		while played.attacker == mover and played.phase != ELDuel.Phase.FINISHED: played.end_phase()
		return ELDuelEmotes.weigh(before, ELDuelEmotes.note(played))
	var quiet: Dictionary = told.call([])
	check(not quiet.is_empty() and absf(quiet.gain) < 0.0001, name + ": a turn passed is worth what a turn passed is (%s)" % quiet)
	check(ELDuelEmotes.remark(quiet, 0).is_empty() and ELDuelEmotes.remark(quiet, 1).is_empty(), name + ": and goes without a word")
	var all: Dictionary = told.call(foes)
	check(ELDuelEmotes.remark(all, 1 - mover) in ["well_played", "wow"], name + ": a cleared field is praised (%.2f)" % all.gain)
	check(ELDuelEmotes.remark(all, mover) == "threaten", name + ": and boasted of by the one who did it")
	check(all.rout[1 - mover] and not all.rout[mover], name + ": it is a rout")
	var lost: Dictionary = told.call(own)
	check(ELDuelEmotes.remark(lost, mover) == "oops" and ELDuelEmotes.remark(lost, 1 - mover) == "thanks", name + ": the own army thrown away (%.2f)" % lost.gain)
	# A turn weighed twice from the same notes, at once, comes out the same.
	var passing := duel.search_copy()
	passing.searching = false
	var first := ELDuelEmotes.note(passing)
	while passing.attacker == mover: passing.end_phase()
	var second := ELDuelEmotes.note(passing)
	var twice := [{}, {}]
	var tasks := []
	for i in 2: tasks.append(WorkerThreadPool.add_task(func() -> void: twice[i] = ELDuelEmotes.weigh(first, second), true))
	for task: int in tasks: WorkerThreadPool.wait_for_task_completion(task)
	check(not twice[0].is_empty() and is_equal_approx(twice[0].gain, twice[1].gain) and is_equal_approx(twice[0].chance, quiet.chance), name + ": two readings of the same turn do not disturb each other")
	# The one source: the chance is the reading's, as the adviser shows it.
	var after := duel.search_copy()
	after.searching = false
	while after.attacker == mover: after.end_phase()
	var read := ELCombatSearch.read(ELCombatSearch.reading_of(after))
	var advisor := ELCombatAdvisor.new()
	advisor.observe(after, false, mover)
	var began := Time.get_ticks_msec()
	while not advisor.known and Time.get_ticks_msec() - began < 60000:
		advisor.tick()
		OS.delay_msec(5)
	advisor.finish()
	check(advisor.known and absf(advisor.chance - (1.0 - float(read.chance))) < 0.0001 and absf(advisor.chance - float(quiet.chance)) < 0.0001,
		name + ": the adviser shows the chance the remark goes by (%.3f, %.3f, %.3f)" % [advisor.chance, 1.0 - float(read.chance), quiet.chance])

func _pace(profile: ELProfile) -> void:
	var name := profile.id
	var duel := _duel(profile)
	var talk := ELDuelEmotes.new()
	talk.dice.seed = 9
	var greetings := 0
	for i in 400: greetings += 1 if not talk.begin(duel, 1, true).is_empty() else 0
	check(greetings > 100 and greetings < 220, name + ": a greeting now and then (%d of 400)" % greetings)
	for i in 50: check(talk.begin(duel, 1, false).is_empty(), name + ": none in a battle that goes on from a save")
	for i in 50: check(talk.begin(duel, -1, true).is_empty() and talk.finished(1).is_empty() and talk.answer("greetings").is_empty(), name + ": nobody speaks without a speaker")
	# A duel in which every turn is a triumph for whoever has it.
	talk.begin(duel, 1, true)
	var turns: Array[int] = []
	var previous := ""
	for turn in range(2, 80):
		var id := talk.judged({"mover": turn % 2, "chance": 0.6, "gain": 0.45, "rout": [false, false]}, turn)
		if not id.is_empty():
			turns.append(turn)
			var text := talk.words(id, "Red")
			check(text != previous, name + ": the same words twice running: " + text)
			previous = text
	check(turns.size() == ELDuelEmotes.DUEL_CAP, name + ": no more than %d remarks a duel (%d)" % [ELDuelEmotes.DUEL_CAP, turns.size()])
	for i in range(1, turns.size()): check(turns[i] - turns[i - 1] >= ELDuelEmotes.TURN_GAP, name + ": turns between two remarks")
	var note := ELDuelEmotes.note(duel)
	var later: Dictionary = note.duplicate()
	later.turn += 1
	talk.begin(duel, 1, false)
	talk.turned(later)
	check(talk._weighing.is_empty(), name + ": the half turn after loading is not judged")
	later = later.duplicate()
	later.turn += 3
	talk.turned(later)
	check(talk._weighing.is_empty(), name + ": nor several turns at once")
	later = later.duplicate()
	later.turn += 1
	talk.turned(later, true)
	check(talk._weighing.is_empty(), name + ": nor a turn nobody is to speak of")
	var heard := 0
	for i in 20: heard += 1 if not talk.answer("greetings").is_empty() else 0
	check(heard == ELDuelEmotes.ANSWER_CAP, name + ": %d answers a duel" % ELDuelEmotes.ANSWER_CAP)
	var words := {}
	for i in 200:
		var text := talk.words("threaten", "Blue")
		check(text != previous, name + ": never the same line twice running")
		previous = text
		words[text] = true
	check(words.size() == ELDuelEmotes.lines("threaten", "Blue", name).size(), name + ": every line has its turn")

## The dry word to a player who is being outplayed.
func _taunts(profile: ELProfile) -> void:
	var name := profile.id
	var duel := _duel(profile)
	var told := func(mover: int, mine: float, gain: float, army := false) -> Dictionary:
		return {"mover": mover, "chance": mine if mover == 1 else 1.0 - mine, "gain": gain, "rout": [army, false]}
	# The computer is side 1. Only a blow while all but winning counts.
	var cases := [
		["its own crushing turn", told.call(1, 0.92, 0.5), true],
		["the player's failed turn", told.call(0, 0.92, -0.2), true],
		["the player's army wiped out", told.call(1, 0.9, 0.1, true), true],
		["a great lead and nothing new", told.call(1, 0.97, 0.02), false],
		["a crushing turn that only brings a small lead", told.call(1, 0.6, 0.5), false],
		["a failed turn while slightly ahead", told.call(0, 0.6, -0.2), false],
		["the player's own strong turn", told.call(0, 0.88, 0.45), false],
		["the player's strong turn that cost an army", told.call(0, 0.88, 0.45, true), false]]
	var talk := ELDuelEmotes.new()
	talk.dice.seed = 4
	for row: Array in cases:
		check(ELDuelEmotes.outplayed(row[1], 1) == row[2], "%s: %s %s" % [name, row[0], "earns a taunt" if row[2] else "does not"])
		var taunts := 0
		for i in 300:
			talk.begin(duel, 1, false)
			talk._last_id = ""
			taunts += 1 if talk.judged(row[1], 9) == ELDuelEmotes.TAUNT else 0
		if row[2]: check(taunts > 60 and taunts < 200, "%s: %s: now and then, not always (%d of 300)" % [name, row[0], taunts])
		else: check(taunts == 0, "%s: %s: never (%d)" % [name, row[0], taunts])
	check(ELDuelEmotes.remark(cases[6][1], 1) in ["", "well_played", "wow"], name + ": a strong turn gets an honest word at most")
	# A rout that lasts the whole duel.
	var most := 0
	for i in 60:
		talk.begin(duel, 1, false)
		talk._last_id = ""
		var count := 0
		for turn in range(6, 90):
			var id := talk.judged(cases[turn % 2][1], turn)
			if id == ELDuelEmotes.TAUNT: count += 1
			if not id.is_empty(): talk.words(id, "Red")
		most = maxi(most, count)
	check(most >= 1 and most <= ELDuelEmotes.TAUNT_CAP, "%s: at most %d taunts a duel (%d)" % [name, ELDuelEmotes.TAUNT_CAP, most])

## On a battleground that acts as turns begin, a turn passed is worth what a
## turn passed is: what the ground did is nobody's doing. The notes are made
## as in the battle view, while the rules begin the turn.
func _battlegrounds(profile: ELProfile) -> void:
	for script: String in ["VolcanicEruption", "ToxinDump", "DataFlow", "RatHoles", "PainLink"]:
		var duel := _duel(profile, 12)
		duel.scripts = ELBattleScripts.new(duel)
		duel.scripts.load_all([{"name": script, "side": 0}, {"name": script, "side": 1}])
		duel.scripts.in_combat = true
		var notes := []
		duel.event.connect(func(data: Dictionary) -> void:
			if data.get("kind") == "phase" and data.get("phase") == "attack": notes.append(ELDuelEmotes.note(duel)))
		for side in 2: duel._summon(side, _strongest(profile))
		duel.scripts.drain()
		while notes.size() < 5 and duel.phase != ELDuel.Phase.FINISHED: duel.end_phase()
		var off := 0.0
		for i in range(1, notes.size()):
			var told := ELDuelEmotes.weigh(notes[i - 1], notes[i])
			off = maxf(off, absf(told.gain) if not told.is_empty() else 1.0)
		check(notes.size() > 2 and off < 0.001, "%s: turns passed on it are judged as passed (off by %.3f in %d turns)" % [script, off, notes.size()])
		duel.scripts.close()

## The same duel with and without somebody remarking on it.
func _untouched(profile: ELProfile) -> void:
	var results := []
	for talking in [false, true]:
		seed(77)
		var duel := _duel(profile, 31)
		var talk := ELDuelEmotes.new()
		if talking: talk.begin(duel, 1, true)
		var turn := duel.turn_serial
		for i in 400:
			if duel.phase == ELDuel.Phase.FINISHED or duel.round_number > 8: break
			ELPracticeAI.heuristic_step(duel)
			if talking and duel.turn_serial != turn:
				turn = duel.turn_serial
				talk.words("wow", "Red")
				talk.turned(ELDuelEmotes.note(duel))
				talk.heard()
		if talking:
			talk.finished(0)
			talk.finish()
		# "before" names the position within one battle object, alike or not.
		var commands: Array = duel.accepted.map(func(row: Dictionary) -> Dictionary:
			var plain := row.duplicate()
			plain.erase("before")
			return plain)
		check(not commands.is_empty(), profile.id + ": the duel is played")
		results.append([duel.rng_state, var_to_str(duel.snapshot()), var_to_str(commands), randi()])
	check(results[0][0] == results[1][0], profile.id + ": the duel's random numbers go on as before")
	check(results[0][1] == results[1][1] and results[0][2] == results[1][2], profile.id + ": and the duel itself")
	check(results[0][3] == results[1][3], profile.id + ": the engine's shared random numbers too")

# --- In the battle ------------------------------------------------------------------

## Another player's end of a network duel.
class OtherPlayer extends ELNetworkDuel:
	var sent: Array[String] = []
	var willing := true
	var early := false
	func poll(_ready := true, _expire := Callable()) -> void: pass
	func can_emote() -> bool: return willing
	func can_chat() -> bool: return false
	func clock_remaining() -> int: return -1
	func building_sealed() -> bool: return false
	func send_emote(id: String) -> bool:
		if early: return false
		sent.append(id)
		return true

func _wait(view: Node, seconds: float, until := Callable()) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if until.is_valid() and until.call(): return
		await process_frame

func _start(view: Node, edition: String, level := 2) -> ELDuel:
	view.settings.values.duel_ai = level
	view.demo = false
	view.mode_select.select(0)
	view._start(edition, {"players": [{"faction": "Green", "deck": ELCatalog.STARTERS.Green, "level": 6}, {"faction": "Red", "deck": ELCatalog.STARTERS.Red, "level": 6}], "first_side": 0}, null, 11)
	view._emote_due = {}
	await _wait(view, 4.0, func() -> bool: return view._human_turn())
	return view.duel

## The player's turn wipes out the opponent's army; the words that follow.
func _triumph(view: Node, edition: String) -> String:
	var duel: ELDuel = view.duel
	for i in 4: duel._summon(1, _strongest(view.profile))
	view._emote_due = {}
	view.duel_emotes.begin(duel, view.duel_emotes.speaker, true)
	for c: Dictionary in duel.army(1): duel.creatures.erase(int(c.id))
	var turn := duel.turn_serial
	view.emote_view.hush()
	var last := [""]
	duel.end_phase()
	if duel.turn_serial == turn: duel.end_phase()
	await _wait(view, 8.0, func() -> bool:
		last[0] = view.emote_view.saying(1)
		return not last[0].is_empty())
	return last[0]

func _known(view: Node, ids: Array, faction := "Red") -> Array:
	var out := []
	for id: String in ids:
		for text: String in ELDuelEmotes.lines(id, faction, view.profile.id): out.append(view._t(text))
	return out

func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)

func _click(at: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = which
		event.pressed = pressed
		root.push_input(event, true)

func _battle(edition: String) -> void:
	root.size = Vector2i(1280, 720)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	view.settings.values.emotes = true
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	var bubbles: ELDuelEmoteView = view.emote_view
	await _start(view, edition)
	check(view.duel_emotes.speaker == 1, edition + ": the opponent is the one who speaks")
	var said := await _triumph(view, edition)
	check(said in _known(view, ["well_played", "wow"]), edition + ": the opponent's portrait praises a great turn (\"%s\")" % said)
	# The bubble stands over its portrait, on the screen and out of the way.
	bubbles.say(1, "Well played.")
	var spot := bubbles.speech_place(1)
	var window: Rect2 = bubbles.portraits[1]
	check(spot.box.end.y < window.position.y and spot.box.end.x <= bubbles.size.x and spot.box.position.y >= 0.0, edition + ": the bubble is above the portrait")
	check(window.position.x <= spot.tip.x and spot.tip.x <= window.end.x and absf(spot.tip.y - window.position.y) < 12.0, edition + ": its tail is at the portrait")
	check(not bubbles._has_point(spot.box.get_center()), edition + ": the bubble does not take the mouse")
	var portrait_window: Rect2 = view.portraits[1].get_global_transform_with_canvas() * Rect2(Vector2.ZERO, view.portraits[1].size)
	check(portrait_window.is_equal_approx(bubbles.get_global_transform_with_canvas() * window), edition + ": the portrait is where the bubbles think")
	# The dry word comes the same way, and the option silences it too.
	bubbles.hush()
	var crushing := {"mover": 1, "chance": 0.95, "gain": 0.5, "rout": [true, false]}
	var dry := func() -> int:
		var heard := 0
		for i in 60:
			bubbles.hush()
			view.duel_emotes.begin(view.duel, 1, false)
			view.duel_emotes._last_id = ""
			view._computer_says(view.duel_emotes.judged(crushing, 9))
			if view.duel_emotes._taunts > 0 and bubbles.saying(1) in _known(view, [ELDuelEmotes.TAUNT]): heard += 1
			elif view.duel_emotes._taunts == 0 and bubbles.saying(1) not in _known(view, ["threaten"]): heard += 1000
		return heard
	var heard: int = dry.call()
	check(heard > 5 and heard < 55, edition + ": the opponent taunts a player it is crushing, now and then (%d of 60)" % heard)
	view.settings.values.emotes = false
	view._emote_turn(ELDuelEmotes.note(view.duel))
	check(view.duel_emotes._weighing.is_empty(), edition + ": and no turn is weighed with the option off")
	var silent := func() -> bool:
		for i in 40:
			bubbles.hush()
			view.duel_emotes.begin(view.duel, 1, false)
			view._computer_says(view.duel_emotes.judged(crushing, 9))
			if not bubbles.saying(1).is_empty(): return false
		return true
	check(silent.call(), edition + ": no taunt with the option off")
	view.settings.values.emotes = true
	view.settings.values.duel_ai = 1
	check(silent.call(), edition + ": nor from the Original computer")
	# At every size the bubble has room for its tail; without room none is drawn.
	var sound := ELDuelEmoteView.new()
	root.add_child(sound)
	sound.profile = view.profile
	for screen: Vector2 in [Vector2(64, 64), Vector2(320, 240), Vector2(1024, 768), Vector2(1280, 720), Vector2(3440, 1440)]:
		for scale: float in [1.0, 1.5, 2.0]:
			sound.size = screen
			sound.place(Rect2(3, screen.y - 113.0 * scale, 76.0 * scale, 57.0 * scale), Rect2(screen.x - 79.0 * scale, screen.y - 113.0 * scale, 76.0 * scale, 57.0 * scale), scale)
			sound.say(1, "Everything grows. Well, almost.")
			var at := sound.speech_place(1)
			var fits: bool = at.tip.y > at.box.end.y
			check(fits or screen.y < 300, "%s: room for a bubble at %s x%.1f" % [edition, screen, scale])
			if fits: check(not Geometry2D.triangulate_polygon(ELDuelEmoteView.bubble_shape(at.box, at.tip, ELDuelEmoteView.CORNER * scale, ELDuelEmoteView.TAIL * scale)).is_empty(), "%s: a sound outline at %s x%.1f" % [edition, screen, scale])
	sound.queue_free()
	# Who stays silent.
	await _start(view, edition, 1)
	check((await _triumph(view, edition)).is_empty(), edition + ": the Original computer says nothing")
	await _start(view, edition)
	view.settings.values.emotes = false
	check((await _triumph(view, edition)).is_empty(), edition + ": nothing with the option off")
	await process_frame
	bubbles.open_choice()
	check(not bubbles.choice_open(), edition + ": and no choice of emotes")
	view.settings.values.emotes = true
	# The player's own emotes to the computer.
	await _start(view, edition)
	await process_frame
	_key(KEY_T)
	check(bubbles.choice_open(), edition + ": T opens the choice")
	var hits := {}
	for i in 6: hits[bubbles.hit(bubbles.choice_rect(i).get_center())] = true
	check(hits.size() == 6 and not hits.has(-1), edition + ": six bubbles to choose from")
	for i in 6: check(Rect2(Vector2.ZERO, bubbles.size).encloses(bubbles.choice_rect(i)) and bubbles.choice_rect(i).end.y < bubbles.portraits[0].position.y, edition + ": they stand above the panel, on the screen")
	_key(KEY_ESCAPE)
	check(not bubbles.choice_open() and not (view.esc_menu != null and view.esc_menu.visible), edition + ": Esc closes it and nothing else")
	_key(KEY_T)
	_key(KEY_1)
	check(not bubbles.choice_open() and bubbles.saying(0) in _known(view, ["greetings"], "Green"), edition + ": 1 greets (\"%s\")" % bubbles.saying(0))
	await _wait(view, 4.0, func() -> bool: return not bubbles.saying(1).is_empty())
	check(bubbles.saying(1) in _known(view, ["greetings"]), edition + ": the computer greets back (\"%s\")" % bubbles.saying(1))
	# The hero panel still targets the hero.
	var pressed := [0]
	view.hero_buttons[0].pressed.connect(func() -> void: pressed[0] += 1)
	_click(_portrait(view, 0))
	check(pressed[0] == 1 and view.selected_creature == 0 and not bubbles.choice_open(), edition + ": a click on the portrait reaches the hero and opens nothing")
	view.selected_creature = -1
	await _hold(view, _portrait(view, 0))
	check(bubbles.choice_open() and view.selected_creature == -1, edition + ": a long press opens the choice and does not click")
	_click(_portrait(view, 0))
	check(not bubbles.choice_open() and view.selected_creature == 0, edition + ": a click after it closes it and is a click again")
	# A duel is not held up: the bubble is no part of what the computer waits for.
	bubbles.say(1, "Well played.")
	check(view._human_turn() and not view._overlay_open(), edition + ": a bubble stops nobody")
	# Another player, whose emotes come over the network.
	var other := OtherPlayer.new()
	other.profile = view.profile
	other.duel = view.duel
	other.local_side = 0
	other.live = true
	view.network_duel = other
	bubbles.clear()
	await process_frame
	await process_frame
	check(bubbles.open_to_talk and bubbles.own == 0, edition + ": the portraits answer against another player")
	other.emote_received.emit(1, "threaten")
	check(bubbles.saying(1) in _known(view, ["threaten"]), edition + ": another player's emote shows at the opponent's portrait")
	bubbles.hush()
	other.emote_received.emit(1, "nonsense")
	check(bubbles.saying(1).is_empty(), edition + ": an unknown one does not")
	await _hold(view, _portrait(view, 0))
	check(bubbles.choice_open(), edition + ": a long press on one's own portrait opens the choice")
	_click(bubbles.get_global_transform_with_canvas() * bubbles.choice_rect(3).get_center())
	check(other.sent == ["wow"] and bubbles.saying(0) in _known(view, ["wow"], "Green"), edition + ": the chosen one is sent and shown at one's own portrait")
	bubbles.hush()
	_click(_portrait(view, 1))
	check(bubbles._open < 0, edition + ": a click on the opponent's portrait opens nothing")
	await _hold(view, _portrait(view, 1))
	check(not bubbles.muted and bubbles.captions().size() == 1, edition + ": a long press there offers to mute them")
	other.emote_received.emit(1, "threaten")
	_click(bubbles.get_global_transform_with_canvas() * bubbles.choice_rect(0).get_center())
	await process_frame
	check(bubbles.muted and bubbles.saying(1).is_empty(), edition + ": muting puts away what they say")
	other.emote_received.emit(1, "wow")
	check(bubbles.saying(1).is_empty(), edition + ": a muted opponent is not heard")
	await _hold(view, _portrait(view, 1))
	_click(bubbles.get_global_transform_with_canvas() * bubbles.choice_rect(0).get_center())
	other.emote_received.emit(1, "wow")
	check(not bubbles.saying(1).is_empty(), edition + ": until unmuted")
	# A finger held on a portrait shows the hero's card; the choice opens as it lifts.
	view.touch_input.set_enabled(true)
	view.selected_creature = -1
	for side in 2:
		_finger(_portrait(view, side), true)
		await create_timer(ELTouchInput.HOLD_SECONDS + 0.25).timeout
		check(view.touch_input.holding() and bubbles._open < 0, edition + ": a finger held on a portrait shows its card first")
		_finger(_portrait(view, side), false)
		await process_frame
		await process_frame
		check(bubbles._open == side and view.selected_creature == -1, edition + ": and opens the choice as it lifts, without a click")
		bubbles.close_choice()
	view.touch_input.set_enabled(false)
	view.settings.values.emotes = false
	bubbles.hush()
	other.emote_received.emit(1, "wow")
	await process_frame
	check(bubbles.saying(1).is_empty() and not bubbles.open_to_talk, edition + ": the option off hides another player's too, and the choice")
	view.settings.values.emotes = true
	bubbles.clear()
	await process_frame
	other.early = true
	bubbles.open_choice()
	bubbles.press(4)
	check(bubbles.choice_open() and bubbles.saying(0).is_empty() and other.sent == ["wow"], edition + ": one chosen too soon is not sent, and the choice stays")
	bubbles.close_choice()
	other.early = false
	# Letters and digits typed into the chat are the chat's.
	view._build_network_chat()
	view._set_network_chat_open(true)
	_key(KEY_T)
	check(not bubbles.choice_open(), edition + ": T typed into the chat opens nothing")
	view._drop_network_chat()
	var typed := LineEdit.new()
	view.ui.add_child(typed)
	typed.grab_focus()
	bubbles.open_choice()
	_key(KEY_2)
	check(other.sent == ["wow"] and bubbles.choice_open(), edition + ": a digit typed into the chat chooses nothing")
	typed.queue_free()
	bubbles.close_choice()
	await process_frame
	other.willing = false
	await process_frame
	check(not bubbles.open_to_talk, edition + ": no choice when the other game knows no emotes")
	view.network_duel = null
	# A demonstration: two computers, nobody to talk to.

	view.demo = true
	bubbles.hush()
	view._computer_says("wow")
	check(bubbles.saying(1).is_empty(), edition + ": two computers do not talk")
	view.demo = false
	# The end.
	await _start(view, edition)
	view.duel_emotes.dice.seed = 1
	while view.duel_emotes.finished(0).is_empty(): pass
	var lasting := [""]
	for attempt in 40:
		view._emote_ending(0)
		lasting[0] = bubbles.saying(1)
		if not lasting[0].is_empty(): break
	check(lasting[0] in _known(view, [ELDuelEmotes.FAREWELL]), edition + ": a beaten opponent has a good word (\"%s\")" % lasting[0])
	view.queue_free()
	await process_frame
	await process_frame

## Battles met on a campaign map: the opponent speaks from the side it
## stands on, a hero as a hero and a creature as itself, and can be spoken to.
func _map_battles(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	for i in 5: await process_frame
	view.settings.values.emotes = true
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	var met := {}
	var campaign := ELCampaign.new()
	var name := "Good" if edition == "el1" else "Green"
	check(campaign.load_campaign(view.profiles[edition], name), "%s: the campaign %s loads" % [edition, name])
	for scenario: Dictionary in campaign.scenarios:
		if met.size() == 3 or campaign.scenarios.find(scenario) > 6: break
		var row := scenario.duplicate()
		row.campaign = name
		await view._begin_campaign(edition, row, 1)
		var map: ELAdventureView = view.campaign_view
		if map == null: continue
		for i in 20: await process_frame
		if map.state.tutorial: continue
		map.state.duel_ai = 2
		var hero: int = map.state.main_hero
		for foe: Dictionary in map.state.objects.values():
			if foe.get("type", "") not in ["hero", "monster"] or int(foe.uid) == hero or not foe.get("alive", false) or foe.get("cards", []).is_empty() or not map.state.hostile(map.state.object(hero), foe): continue
			for attacked: bool in [false, true]:
				var key: String = String(foe.type) + (" attacks" if attacked else "")
				if met.has(key) or key == "monster attacks": continue
				var encounter := ELAdventureEncounter.new()
				if not (encounter.prepare(map.state, int(foe.uid), hero) if attacked else encounter.prepare(map.state, hero, int(foe.uid))): continue
				map.director.encounter = encounter
				view._begin_encounter(hero, int(foe.uid))
				for i in 10: await process_frame
				var own := encounter.player_side()
				var what := "%s map, %s (player is side %d)" % [edition, key, own]
				met[key] = own
				check(view._duel_ai_level() == 2 and view.duel_emotes.speaker == 1 - own, what + ": the opponent's side is the speaker")
				check(view._computer_speaks(), what + ": speaks %s" % str(view._emote_context()))
				view.emote_view.hush()
				view._computer_says("threaten")
				var words: String = view.emote_view.saying(1 - own)
				check(not words.is_empty() and view.emote_view.saying(own).is_empty(), what + ": the words are at the opponent's portrait")
				var spot: Dictionary = view.emote_view.speech_place(1 - own)
				var portrait: Rect2 = view.portraits[1 - own].get_global_transform_with_canvas() * Rect2(Vector2.ZERO, view.portraits[1 - own].size)
				var tip: Vector2 = view.emote_view.get_global_transform_with_canvas() * spot.tip
				check(tip.x > portrait.position.x and tip.x < portrait.end.x, what + ": with the tail at its portrait")
				_weighs(encounter.battle, what)
				if foe.type == "monster":
					var code := ELCreatureLines.leader(view.profile, view.duel.heroes[1 - own])
					check(words == view._t(ELCreatureLines.line(code, "threaten")), "%s: %s says its own line (\"%s\")" % [what, code, words])
					view.emote_view.hush()
					view.duel_emotes.begin(view.duel, 1 - own, false)
					await process_frame
					check(view.emote_view.open_to_talk and view.emote_view.own == own, what + ": the player can speak to it")
					view._emote_chosen("greetings")
					check(not view.emote_view.saying(own).is_empty(), what + ": and does")
					await _wait(view, 4.0, func() -> bool: return not view.emote_view.saying(1 - own).is_empty())
					check(view.emote_view.saying(1 - own) == view._t(ELCreatureLines.line(code, "greetings")), what + ": and it answers (\"%s\")" % view.emote_view.saying(1 - own))
		if met.size() == 3: break
	check(met.has("hero") and met.has("hero attacks") and met.has("monster"), "%s: a hero, a beast and an attacking hero were met: %s" % [edition, met])
	view.queue_free()
	await process_frame
	await process_frame

## The middle of a hero's portrait on the screen.
func _portrait(view: Node, side: int) -> Vector2:
	return (view.portraits[side].get_global_transform_with_canvas() * Rect2(Vector2.ZERO, view.portraits[side].size)).get_center()

## The left button held on one spot for longer than a click.
func _hold(view: Node, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		if down: await create_timer(view.PORTRAIT_HOLD_MSEC / 1000.0 + 0.25).timeout
	await process_frame

## A finger put on the screen or lifted, as the window gets it.
func _finger(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = down
	root.window_input.emit(event)
