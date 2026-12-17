extends "res://../tools/feedback_duel_timing_check.gd"
## Adopted creatures in real battles: a viewer gets one creature per duel or
## Autochess round, and each death is counted once, when it is shown.
##   godot --headless --path game --script ../tools/twitch_battle_check.gd
## Needs the original games' files (user://profiles.json). Nothing is saved.

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el1") or not paths.has("el2"):
		print("SKIP: both games' files are needed (user://profiles.json)")
		quit()
		return
	await _duel(str(paths.el1))
	await _autochess(str(paths.el2))
	print("TWITCH BATTLES: %d failure(s)" % failures)
	quit(int(failures > 0))

func _duel(path: String) -> void:
	var profile := ELProfile.new()
	if not profile.mount("el1", path): return
	var rat := {"card": "STRT", "owner": 0}
	var view: Node = await _view("el1", Fixtures.build(profile, {"attacker": 0, "phase": "attack", "fixed": true,
		"heroes": [{"health": 20, "mana": 20, "hand": []}, {"health": 20, "mana": 20, "hand": []}],
		"creatures": [rat, rat, {"card": "STRT", "owner": 1}]}))
	if view == null: return
	var roster = view.twitch.roster
	roster.command("1", "Greg", "!join")
	await _idle(view)
	await process_frame
	check(roster.assigned == {2: "1"}, "the viewer has the first friendly creature")
	for target: int in [4, 2, 3]:
		view.duel.heroes[0].mana = 20
		if not view.duel.cast_free(0, "CLIG", [target], true): check(false, "the cast is legal: " + view.duel.error)
		if target == 2: check(roster.deaths.is_empty(), "nothing is counted before the hit is seen")
		await _idle(view)
		for i in 30: await process_frame
		check(not view.duel.creatures.has(target), "creature %d dies" % target)
		check(roster.deaths == ({} if target == 4 else {"1": 1}), "deaths after creature %d: %s" % [target, roster.deaths])
		check(roster.tag(3).is_empty(), "no second creature in this duel")
	await _close(view)

func _autochess(path: String) -> void:
	var profile := ELProfile.new()
	if not profile.mount("el2", path): return
	var settings := ELSettings.new()
	settings.use_edition("el2")
	var screen := ELAutochessScreen.new()
	root.add_child(screen)
	screen.build(profile, settings.values)
	screen.set_process(false)
	var roster = preload("res://src/twitch/adoptions.gd").new()
	screen.adoptions = roster
	var game := ELAutochessMatch.new()
	game.auto_save = false
	var seats: Array[String] = []
	for player in ELAutochessRules.PLAYER_COUNT: seats.append("computer")
	game.begin(profile, 4242, ELAutochessCharacters.choices(profile)[0], seats)
	screen.game = game
	for i in 2: roster.command(str(i), "viewer%d" % i, "!join")
	var expected := {}
	var kept := true
	var once := true
	var rounds := 0
	for step in 20000:
		if game.stage == "over" or game.round_number > 12: break
		if game.stage == "prepare":
			game.finish_bots()
			screen._update_adoptions()
			game.start_fight()
			screen._update_adoptions()
			var started: Dictionary = roster.assigned.duplicate()
			while game.stage == "fight":
				game.process(0.25)
				# Another board being watched changes nothing.
				screen.watched = rounds % 3
				screen._update_adoptions()
				for uid: int in started: kept = kept and roster.assigned.get(uid) == started[uid]
				once = once and roster.assigned.size() <= 2
			var info := game.board_of(0)
			if info.is_empty(): break
			for u: ELAutochessBattle.Fighter in game.boards[int(info.index)].battle.units:
				if u.team == int(info.team) and u.dead and not u.echo and not u.creep and roster.assigned.has(u.uid):
					expected[roster.assigned[u.uid]] = int(expected.get(roster.assigned[u.uid], 0)) + 1
			rounds += 1
		game.process(1.0)
	check(rounds > 5 and kept and once, "%d rounds: every viewer keeps one creature to the round's end" % rounds)
	check(not expected.is_empty() and roster.deaths == expected, "deaths counted %s, fallen %s" % [roster.deaths, expected])
	screen.game = null
	screen.queue_free()
	await process_frame
