extends SceneTree
## Pictures of Four Thrones as played: the start gifts, the war at chosen
## minutes with the camera at home, far out and with a hero, and the windows.
## A computer plays the player's side up to each moment.
##
##   godot --path game --script ../tools/thrones_capture.gd -- --el2=<folder> --out=<folder> [--hero=Fiona] [--seed=5] [--minutes=0,4,12]

var screen: ELThronesScreen
var failures := 0

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _wait(frames: int) -> void:
	for n in frames: await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_arg("out", "."), name], 0.92)

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)

func _run() -> void:
	var profile := ELProfile.new()
	if not profile.mount("el2", _arg("el2", "")):
		printerr("Etherlords II is required: pass --el2=<folder>")
		quit(2)
		return
	var values: Dictionary = ELSettings.new().values
	screen = ELThronesScreen.new()
	# The pointer elsewhere on the desktop must not move the camera.
	screen._edge = false
	root.add_child(screen)
	screen.build(profile, values)
	var game := ELThronesGame.new()
	game.save_path = "user://thrones-capture.json"
	game.begin(profile, int(_arg("seed", "5")), _arg("hero", "Fiona"))
	var started := Time.get_ticks_msec()
	screen.start(game)
	while not screen.playing: await process_frame
	print("loaded in ", Time.get_ticks_msec() - started, " ms ", screen.load_times)
	if _arg("load", "") == "1":
		quit()
		return
	await _wait(20)
	await _shot("gifts")
	for n in 2: screen._act("take_boon", [game.war.players[game.me].offered[n]])
	screen._close_modal()
	await _wait(60)
	await _shot("unready")
	screen._say_ready()
	await _wait(3)
	await _shot("waiting")
	while not game.begun(): await process_frame
	var mine := ELThronesBot.new(game.war, game.me, 0)
	for text: String in _arg("minutes", "0,4,12").split(","):
		var until := float(text) * 60.0
		while game.war.time < until and not game.war.finished:
			mine.advance(0.25)
			game._step()
			game.war.fresh.clear()
		screen._home()
		await _wait(90)
		await _shot("home_%s" % text)
		screen._zoom_to = ELThronesScreen.FAR
		screen._target_to = Vector2.ZERO
		await _wait(60)
		await _shot("far_%s" % text)
		for which in game.war.players[game.me].heroes.size():
			if game.war.players[game.me].heroes[which].id >= 0:
				screen._look_at_hero(which)
				break
		screen._zoom_to = 34.0
		await _wait(80)
		await _shot("near_%s" % text)
		screen._home()
		await _wait(40)
		if float(text) > 0.0 and float(text) < 8.0:
			var places: Array = game.war.players[game.me].houses[1].places
			if not places.is_empty(): screen._show_line(places[0].line, 1, "HAST", true)
			screen._arm("storm")
			await _wait(10)
			await _shot("card_%s" % text)
			screen._disarm()
		for what: Array in [["castle", "castle"], ["barracks", "house"], ["tower", "tower"]]:
			screen._choose(what[0], game.me, 1 if what[0] != "castle" else 0)
			if what[0] == "castle":
				game.war.players[game.me].gold += 900.0
				for key: String in ["blades", "trade", "armour"]: screen._act("study", [key])
				screen._dirty = true
				await _wait(6)
				screen._panel.commands["vigour"].mouse_entered.emit()
			await _wait(20)
			await _shot("%s_%s" % [what[1], text])
			screen._unchoose()
		for n in game.war.outposts.size():
			var post: ELThronesWar.Outpost = game.war.outposts[n]
			if n > 2: break
			screen._target_to = screen.view.land.turned(Vector2(post.point[0], post.point[1]))
			screen._zoom_to = 44.0
			screen._choose(post.kind, post.owner, n)
			await _wait(60)
			await _shot("post%d_%s" % [n, text])
			screen._unchoose()
		screen._home()
		await _wait(40)
		if float(text) > 0.0 and float(text) < 8.0:
			if game.war.players[game.me].heroes.size() < 2:
				screen._show_hire()
				await _wait(30)
				await _shot("hire")
				screen._close_modal()
		var frames := 200
		var last := Time.get_ticks_usec()
		var all := []
		for n in frames:
			await process_frame
			var now := Time.get_ticks_usec()
			all.append((now - last) / 1000.0)
			last = now
		all.sort()
		print("minute ", text, ": ", game.war.battle.units.size(), " units, frame median ", all[frames / 2], " ms, 95% ", all[frames * 95 / 100], " ms, worst ", all[-1], " ms")
	if _arg("end", "") == "1":
		while not game.war.finished:
			mine.advance(0.25)
			game._step()
			game.war.fresh.clear()
		await _wait(30)
		await _shot("end")
	screen.stop()
	screen.queue_free()
	await _wait(10)
	screen = null
	mine = null
	game = null
	quit(failures)
