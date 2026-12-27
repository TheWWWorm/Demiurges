extends SceneTree
## Headless check of the heroes' remarks in duels (ELDuelEmotes,
## ELDuelEmoteView, option "emotes"): which turns are remarked on and by
## whom, how seldom, that nothing hidden is read and nothing of the duel or
## of the shared random numbers is touched, the texts in three languages,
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
	_gate()
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	for edition: String in editions:
		var profile := ELProfile.new()
		if paths is not Dictionary or not paths.has(edition) or not profile.mount(edition, str(paths[edition])):
			print("SKIP: no %s files configured (user://profiles.json)" % edition)
			continue
		_swings(profile)
		_pace(profile)
		_taunts(profile)
		_untouched(profile)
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

func _gate() -> void:
	var open := {"option": true, "level": 2, "watched": false, "auto": false, "replay": false, "tutorial": false, "puzzle": false, "network": false, "hot_seat": false, "beast": false}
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

func _swings(profile: ELProfile) -> void:
	var name := profile.id
	var duel := _duel(profile)
	var card := _strongest(profile)
	var mover := duel.attacker
	for side in 2:
		for i in 3: duel._summon(side, card)
	duel.heroes[mover].mana = 4
	var before := ELDuelEmotes.measure(duel)
	# What lies in either hand, book or beyond is not known to the measure.
	var hidden: Array = duel.heroes[1 - mover].hand.duplicate()
	for i in hidden.size(): duel.heroes[1 - mover].hand[i] = card
	duel.heroes[1 - mover].deck.reverse()
	check(ELDuelEmotes.measure(duel) == before, name + ": the cards in a hand are not looked at")
	duel.heroes[1 - mover].hand.assign(hidden)
	var foes: Array = duel.army(1 - mover).map(func(c: Dictionary) -> int: return int(c.id))
	var own: Array = duel.army(mover).map(func(c: Dictionary) -> int: return int(c.id))
	var after := func(gone: Array, spent := 4) -> Dictionary:
		var kept := duel.creatures.duplicate()
		for id: int in gone: duel.creatures.erase(id)
		duel.heroes[mover].mana -= spent
		var now := ELDuelEmotes.measure(duel)
		now.turn += 1
		duel.creatures = kept
		duel.heroes[mover].mana += spent
		return now
	var quiet: Dictionary = after.call([])
	check(ELDuelEmotes.remark(before, quiet, 0).is_empty() and ELDuelEmotes.remark(before, quiet, 1).is_empty(), name + ": a turn that changed little goes without a word")
	var traded: Dictionary = after.call([foes[0], own[0]])
	check(ELDuelEmotes.remark(before, traded, 0).is_empty() and ELDuelEmotes.remark(before, traded, 1).is_empty(), name + ": one creature for another as well")
	var two: Dictionary = after.call(foes.slice(0, 2))
	check(ELDuelEmotes.remark(before, two, 1 - mover) in ["well_played", "wow"], name + ": two creatures for nothing are praised (%.1f)" % ELDuelEmotes.swing(before, two))
	check(ELDuelEmotes.remark(before, two, mover) == "threaten", name + ": and boasted of by the one who did it")
	var all: Dictionary = after.call(foes)
	check(ELDuelEmotes.remark(before, all, 1 - mover) == "wow", name + ": a cleared field is marvelled at (%.1f)" % ELDuelEmotes.swing(before, all))
	var lost: Dictionary = after.call(own.slice(0, 2))
	check(ELDuelEmotes.remark(before, lost, mover) == "oops" and ELDuelEmotes.remark(before, lost, 1 - mover) == "thanks", name + ": two own creatures thrown away (%.1f)" % ELDuelEmotes.swing(before, lost))
	duel.heroes[1 - mover].health = maxi(1, int(duel.heroes[1 - mover].health) / 4)
	check(ELDuelEmotes.remark(before, after.call([]), 1 - mover) in ["well_played", "wow"], name + ": most of a hero's health in one turn")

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
	var measured := {"turn": 1, "mover": 0, "standing": [30.0, 30.0], "channels": [5, 5], "ether": [0, 0]}
	talk._last = measured
	var previous := ""
	for turn in range(2, 80):
		var next: Dictionary = measured.duplicate(true)
		next.turn = turn
		next.mover = 1 - int(measured.mover)
		next.standing[int(measured.mover)] += 6.0
		var id := talk.turned(next)
		if not id.is_empty():
			turns.append(turn)
			var text := talk.words(id, "Red")
			check(text != previous, name + ": the same words twice running: " + text)
			previous = text
		measured = next
	check(turns.size() == ELDuelEmotes.DUEL_CAP, name + ": no more than %d remarks a duel (%d)" % [ELDuelEmotes.DUEL_CAP, turns.size()])
	for i in range(1, turns.size()): check(turns[i] - turns[i - 1] >= ELDuelEmotes.TURN_GAP, name + ": turns between two remarks")
	talk.begin(duel, 1, false)
	var jumped: Dictionary = measured.duplicate(true)
	check(talk.turned(jumped).is_empty(), name + ": the half turn after loading is not judged")
	jumped = measured.duplicate(true)
	jumped.turn += 3
	jumped.standing[0] += 50.0
	check(talk.turned(jumped).is_empty(), name + ": nor several turns at once")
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
	var now := func(turn: int, mover: int, mine: float, theirs: float, army := 3) -> Dictionary:
		return {"turn": turn, "mover": mover, "standing": [theirs, mine], "channels": [5, 5], "ether": [4, 4], "creatures": [army, 3]}
	# The computer is side 1. Only a blow while far ahead counts.
	var cases := [
		["its own crushing turn", now.call(5, 1, 45.0, 32.0), now.call(6, 0, 52.0, 30.0), true],
		["the player's failed turn", now.call(6, 0, 50.0, 35.0), now.call(7, 1, 50.0, 30.0), true],
		["the player's army wiped out", now.call(5, 1, 48.0, 36.0), now.call(6, 0, 49.0, 34.0, 0), true],
		["a great lead and nothing new", now.call(5, 1, 60.0, 30.0), now.call(6, 0, 61.0, 31.2), false],
		["a crushing turn that only brings a small lead", now.call(5, 1, 38.0, 40.0), now.call(6, 0, 45.0, 38.0), false],
		["a failed turn while slightly ahead", now.call(6, 0, 40.0, 40.0), now.call(7, 1, 40.0, 35.0), false],
		["the player's own strong turn", now.call(6, 0, 60.0, 30.0), now.call(7, 1, 54.0, 36.0), false],
		["the player's strong turn that cost an army", now.call(6, 0, 60.0, 30.0), now.call(7, 1, 50.0, 34.0, 0), false]]
	var talk := ELDuelEmotes.new()
	talk.dice.seed = 4
	for row: Array in cases:
		check(ELDuelEmotes.outplayed(row[1], row[2], 1) == row[3], "%s: %s %s" % [name, row[0], "earns a taunt" if row[3] else "does not"])
		var taunts := 0
		for i in 300:
			talk.begin(duel, 1, true)
			talk._last_id = ""
			talk._last = row[1]
			taunts += 1 if talk.turned(row[2]) == ELDuelEmotes.TAUNT else 0
		if row[3]: check(taunts > 60 and taunts < 200, "%s: %s: now and then, not always (%d of 300)" % [name, row[0], taunts])
		else: check(taunts == 0, "%s: %s: never (%d)" % [name, row[0], taunts])
	check(ELDuelEmotes.remark(cases[6][1], cases[6][2], 1) in ["", "well_played", "wow"], name + ": a strong turn gets an honest word at most")
	# A rout that lasts the whole duel.
	var most := 0
	for i in 60:
		talk.begin(duel, 1, true)
		talk._last_id = ""
		talk._last = cases[0][1]
		var count := 0
		for turn in range(6, 90):
			var before: Dictionary = talk._last
			var next: Dictionary = before.duplicate(true)
			next.turn = turn
			next.mover = 1 - int(before.mover)
			next.standing[int(before.mover)] += 9.0 if int(before.mover) == 1 else -6.0
			var id := talk.turned(next)
			if id == ELDuelEmotes.TAUNT: count += 1
			if not id.is_empty(): talk.words(id, "Red")
		most = maxi(most, count)
	check(most >= 1 and most <= ELDuelEmotes.TAUNT_CAP, "%s: at most %d taunts a duel (%d)" % [name, ELDuelEmotes.TAUNT_CAP, most])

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
				talk.turned(ELDuelEmotes.measure(duel))
		if talking: talk.finished(0)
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
	await _wait(view, 3.0, func() -> bool:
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
	var ahead := {"turn": 5, "mover": 1, "standing": [32.0, 45.0], "channels": [5, 5], "ether": [4, 4], "creatures": [3, 3]}
	var further := {"turn": 6, "mover": 0, "standing": [30.0, 53.0], "channels": [5, 5], "ether": [4, 4], "creatures": [0, 3]}
	var dry := func() -> int:
		var heard := 0
		for i in 60:
			bubbles.hush()
			view.duel_emotes.begin(view.duel, 1, true)
			view.duel_emotes._last_id = ""
			view.duel_emotes._last = ahead
			view._emote_turn(further)
			if view.duel_emotes._taunts > 0 and bubbles.saying(1) in _known(view, [ELDuelEmotes.TAUNT]): heard += 1
			elif view.duel_emotes._taunts == 0 and bubbles.saying(1) not in _known(view, ["threaten"]): heard += 1000
		return heard
	var heard: int = dry.call()
	check(heard > 5 and heard < 55, edition + ": the opponent taunts a player it is crushing, now and then (%d of 60)" % heard)
	view.settings.values.emotes = false
	view._emote_turn(further)
	var silent := func() -> bool:
		for i in 40:
			bubbles.hush()
			view.duel_emotes.begin(view.duel, 1, true)
			view.duel_emotes._last = ahead
			view._emote_turn(further)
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

## Battles met on a campaign map: the opponent's hero speaks, from the side
## it stands on, and a beast does not.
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
				check(view._computer_speaks() == (foe.type == "hero"), what + (": speaks" if foe.type == "hero" else ": silent") + " %s" % str(view._emote_context()))
				view.emote_view.hush()
				view._computer_says("threaten")
				check(view.emote_view.saying(1 - own).is_empty() == (foe.type != "hero") and view.emote_view.saying(own).is_empty(), what + ": the words are at the opponent's portrait")
				if foe.type == "hero":
					var spot: Dictionary = view.emote_view.speech_place(1 - own)
					var portrait: Rect2 = view.portraits[1 - own].get_global_transform_with_canvas() * Rect2(Vector2.ZERO, view.portraits[1 - own].size)
					var tip: Vector2 = view.emote_view.get_global_transform_with_canvas() * spot.tip
					check(tip.x > portrait.position.x and tip.x < portrait.end.x, what + ": with the tail at its portrait")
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
