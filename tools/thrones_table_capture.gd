extends SceneTree
## Pictures of an online war of Four Thrones, one process for each person: the
## room in the lobby, the wait for the others, the war from each castle, a
## pause, and what guests see when the host leaves. Start one with --role=host
## and up to three with --role=guest1, guest2, guest3, each with its own
## APPDATA, or they are taken for one person:
##
##   godot --path game --script ../tools/thrones_table_capture.gd -- --el2=<folder> --out=<folder> --role=host --people=3 [--hero=Fiona] [--minutes=5]

var screen: ELThronesScreen
var lobby: ELAutochessLobby
var role := ""
var rng := RandomNumberGenerator.new()
var wait := 0.0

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
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [_arg("out", "."), role, name], 0.92)

## Buys and sends now and then, as a person would, through the screen.
func _play(delta: float) -> void:
	wait -= delta
	if wait > 0.0 or not screen.playing or screen.game == null: return
	wait = rng.randf_range(0.8, 2.0)
	var p := screen.war.players[screen.me]
	screen._choose_road(rng.randi_range(0, 2))
	for slot in p.shop.size():
		if p.shop[slot] >= 0 and p.gold >= screen.war.recruit_price(screen.me, p.shop[slot]):
			screen._buy(slot)
			for n in p.reserve.size():
				if p.reserve[n] != null: screen._act("move", [-1, n, rng.randi_range(0, 2), -1, p.reserve[n].line])
			break
	if p.heroes.is_empty(): screen._act("hire", [p.leader])
	elif p.heroes[0].id < 0 and p.heroes[0].rest <= 0.0: screen._send_hero(rng.randi_range(0, 2), 0)
	if not p.gifts.is_empty(): screen._act("take_gift", [0, rng.randi_range(0, 2), 0])

func _run() -> void:
	role = _arg("role", "host")
	rng.seed = hash(role)
	var host := role == "host"
	var people := int(_arg("people", "3"))
	var profile := ELProfile.new()
	if not profile.mount("el2", _arg("el2", "")):
		printerr("Etherlords II is required: pass --el2=<folder>")
		quit(2)
		return
	screen = ELThronesScreen.new()
	screen._edge = false
	root.add_child(screen)
	screen.build(profile, ELSettings.new().values)
	screen.hide()
	lobby = ELAutochessLobby.new()
	root.add_child(lobby)
	lobby.build(profile)
	lobby.thrones.connect(func(game: ELThronesGame) -> void:
		lobby.hide()
		screen.start(game))
	lobby.hero = _arg("hero", "Fiona")
	lobby._name.text = {"host": "Arkady", "guest1": "Mira", "guest2": "Tolan", "guest3": "Wren"}[role]
	lobby._relay = false
	lobby._port.text = _arg("port", "27355")
	lobby._address.text = "127.0.0.1:" + _arg("port", "27355")
	lobby._thrones_page = true
	lobby.open()
	await _wait(30)
	if host: await _shot("page")
	lobby._online_page = true
	lobby._join_mode = not host
	lobby._rebuild()
	if host: lobby._host()
	else:
		# The guests come one after the other, once the room is open.
		await create_timer(4.0 + 2.0 * int(role.right(1))).timeout
		lobby._join()
	var end := Time.get_ticks_msec() + 60000
	while lobby.online == null or lobby.online.lobby.size() < people:
		await process_frame
		if Time.get_ticks_msec() > end:
			print("no room: ", lobby._status.text)
			quit(1)
			return
	await _wait(40)
	await _shot("room")
	if host:
		await create_timer(1.5).timeout
		lobby._start_hosted()
	while not screen.playing: await process_frame
	await _wait(25)
	await _shot("gifts")
	# The last guest takes its time.
	if role == "guest%d" % (people - 1): await create_timer(5.0).timeout
	for n in 2: screen._act("take_boon", [screen.war.players[screen.me].offered[n]])
	screen._close_modal()
	screen._say_ready()
	await _wait(25)
	await _shot("waiting")
	while screen.link != null and screen.link.holding: await process_frame
	if host: screen.link.ask_pace(false, 3.0)
	var minutes := float(_arg("minutes", "5"))
	while screen.war.time < minutes * 60.0 and screen.link != null:
		var before := Time.get_ticks_msec()
		await process_frame
		_play((Time.get_ticks_msec() - before) / 1000.0)
	# The host's storm, as everybody sees it.
	var tower: Array = ELThronesRules.tower_point(ELThronesOnline.SEATS[0], 1)
	if host: screen._act("storm", [tower[0], tower[1]])
	else:
		screen._target_to = screen.view.land.turned(Vector2(tower[0], tower[1]))
		screen._zoom_to = 50.0
	await create_timer(0.55).timeout
	await _shot("storm")
	screen._home()
	if role == "guest1": screen.link.ask_pace(true, 1.0)
	await create_timer(1.0).timeout
	await _shot("home")
	screen._zoom_to = 112.0
	screen._target_to = Vector2.ZERO
	await create_timer(1.2).timeout
	await _shot("far")
	screen._home()
	print(role, " seat ", screen.me, " steps ", screen.game.steps, " mark ", screen.game.fingerprint(), " astray ", screen.game.astray, " orders ", screen.game.orders.size())
	if role == "guest1": screen.link.ask_pace(false, 1.0)
	await create_timer(2.5).timeout
	if host:
		await _shot("menu_before")
		screen._toggle_menu()
		await _wait(10)
		await _shot("menu")
		screen._leave()
		await create_timer(1.0).timeout
	else:
		while screen.link != null: await process_frame
		await _wait(20)
		await _shot("closed")
		screen.go_on()
		await create_timer(2.0).timeout
		await _shot("alone")
		print(role, " alone: ", screen.game.bots.size(), " computers, steps ", screen.game.steps)
	quit()
