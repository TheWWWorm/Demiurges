extends SceneTree
## The screen of Four Thrones driven with a pointer: buying, putting creatures
## into barracks by clicks and by dragging, moving and selling them. Needs a
## window (the pointer does not exist without one).
##
##   godot --path game --script ../tools/thrones_screen_check.gd -- --el2=<folder> [--out=<folder for pictures>]

const R := preload("res://src/autochess/thrones_rules.gd")
var screen: ELThronesScreen
var war: ELThronesWar
var me := 0
var failures: Array[String] = []

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.trim_prefix("--" + name + "=")
	return fallback

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok: failures.append(what)

func _initialize() -> void:
	create_timer(90.0).timeout.connect(quit.bind(3))
	_run.call_deferred()

func _wait(frames: int) -> void:
	for n in frames: await process_frame

func _shot(name: String) -> void:
	if _arg("out", "").is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_arg("out", ""), name], 0.92)

func _middle(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)

func _move(at: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = Vector2(6, 6)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event, true)
	await _wait(2)

func _button(at: Vector2, down: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = which
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and which == MOUSE_BUTTON_LEFT else 0
	root.push_input(event, true)
	await _wait(2)

func _click(at: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	await _move(at)
	await _button(at, true, which)
	await _button(at, false, which)
	await _wait(3)

func _drag(from: Vector2, to: Vector2, picture := "") -> void:
	await _move(from)
	await _button(from, true)
	for n in 6: await _move(from.lerp(to, (n + 1) / 6.0), true)
	await _wait(4)
	if not picture.is_empty(): await _shot(picture)
	await _button(to, false)
	await _wait(4)

func _place(barracks: int, n: int) -> Vector2:
	if screen._panel.kind != "barracks" or screen._panel.which != barracks or screen._panel.side != me:
		screen._choose("barracks", me, barracks)
		await _wait(4)
	return _middle(screen._panel.places[n])

## Where on the window a building of the field is hit by a click.
func _spot(id: int) -> Vector2:
	for x in range(260, root.size.x - 20, 16):
		for y in range(230, root.size.y - 190, 16):
			if int(screen.view.pick(screen.camera, Vector2(x, y)).get("fighter", -1)) == id: return Vector2(x, y)
	return Vector2.INF

## Puts a line of the race on sale.
func _offer(slot: int, which: int) -> int:
	var p := war.players[me]
	var line: int = p.lines.filter(func(l: int) -> bool: return not ELAutochessRules.is_wall(l))[which]
	p.shop[slot] = line
	screen._dirty = true
	await _wait(4)
	return line

func _run() -> void:
	var profile := ELProfile.new()
	if not profile.mount("el2", _arg("el2", "")):
		quit(2)
		return
	screen = ELThronesScreen.new()
	screen._edge = false
	root.add_child(screen)
	screen.build(profile, ELSettings.new().values)
	var game := ELThronesGame.new()
	game.save_path = "user://thrones-screen-check.json"
	game.begin(profile, 5, "Fiona")
	screen.start(game)
	while not screen.playing: await process_frame
	await _wait(30)
	await _shot("gifts")
	war = game.war
	me = game.me
	var p := war.players[me]
	var cards: Array = screen._modal_box.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("key"))
	check(cards.size() == 6 and not screen._ready_box.visible, "six gifts are shown, and nobody is ready before two are taken")
	var wanted := [String(cards[2].get_meta("key")), String(cards[4].get_meta("key"))]
	for n: int in [1, 2, 4]: await _click(_middle(cards[n]))
	await _click(_middle(screen._modal_box.get_child(-1)))
	check(p.boons == wanted, "the two chosen last are taken")
	await _wait(60)
	await _shot("start")
	check(war.time == 0.0 and not game.begun() and screen._ready_box.visible, "the war stands still until Ready is pressed")
	p.gold = 9000.0
	var a: int = await _offer(0, 0)
	var b: int = await _offer(1, 1)
	var c: int = await _offer(2, 2)
	var d: int = await _offer(3, 3)
	await _click(_middle(screen._offers[0]))
	check(p.reserve[0] != null and p.reserve[0].line == a, "a click on an offer buys into the reserve")
	await _click(_middle(screen._offers[1]))
	check(p.reserve[1] != null and p.reserve[1].line == b, "and the next beside it")
	await _click(_middle(screen._waiting[0]))
	check(int(screen._held.get("line", -1)) == a, "a click picks a creature up")
	await _shot("picked")
	await _click(await _place(1, 0))
	check(p.houses[1].places.size() == 1 and p.houses[1].places[0].line == a and p.reserve[0] == null, "a click on a place puts it there")
	var to: Vector2 = await _place(0, 0)
	await _drag(_middle(screen._waiting[1]), to, "drag_reserve")
	check(p.houses[0].places.size() == 1 and p.houses[0].places[0].line == b and p.reserve[1] == null, "dragging does the same")
	check(not screen._carrying and screen._held.is_empty(), "and nothing stays in the hand")
	to = await _place(2, 1)
	await _drag(_middle(screen._offers[2]), to)
	check(p.houses[2].places.size() == 1 and p.houses[2].places[0].line == c, "an offer can be dragged straight into a barracks")
	await _click(await _place(1, 0))
	await _click(await _place(0, 0))
	check(p.houses[0].places[0].line == a and p.houses[1].places[0].line == b, "two clicks exchange creatures of two barracks")
	await _click(await _place(0, 0))
	await _click(await _place(1, 1))
	check(p.houses[0].places.is_empty() and p.houses[1].places.size() == 2 and p.houses[1].places[1].line == a, "or move one to another barracks")
	to = _middle(screen._waiting[4])
	await _drag(await _place(1, 1), to)
	check(p.reserve[4] != null and p.reserve[4].line == a, "a creature goes back to the reserve")
	await _click(_middle(screen._waiting[4]))
	await _click(Vector2(root.size) * Vector2(0.5, 0.5), MOUSE_BUTTON_RIGHT)
	check(screen._held.is_empty() and p.reserve[4] != null, "the right button lets go")
	var before := p.gold
	await _click(_middle(screen._waiting[4]))
	await _click(_middle(screen._sell))
	check(p.reserve[4] == null and p.gold > before, "the chosen one is sold")
	# Nothing of a building's is shown until it is clicked on the field.
	screen._unchoose()
	await _wait(4)
	check(not screen._panel.visible, "no building's panel is open by itself")
	var field := [_spot(p.houses[0].id), _spot(p.houses[1].id), _spot(p.houses[2].id), _spot(p.castle), _spot(p.houses[1].tower)]
	check(not field.has(Vector2.INF), "the castle, its barracks and the middle tower are in view")
	await _click(field[3])
	check(screen._panel.visible and screen._panel.kind == "castle" and screen._panel.is_mine(), "a click on the castle opens it")
	await _shot("castle")
	await _click(_middle(screen._panel.commands["blades"]))
	await _click(_middle(screen._panel.commands["trade"]))
	check(p.queue.size() == 2 and war.level_of(me, "blades") == 0, "two researches are ordered and take their time")
	before = p.gold
	await _click(_middle(screen._panel._work))
	check(p.queue.size() == 1 and p.queue[0].what == "trade" and p.gold > before, "a click on the work calls it off and pays it back")
	# Not by the game's own steps: the war has not begun yet.
	while not p.queue.is_empty(): war.advance(R.STEP)
	await _wait(6)
	check(war.level_of(me, "trade") == 1, "a research is ready after its time")
	await _click(field[4])
	check(screen._panel.kind == "tower", "a click on a tower opens it")
	await _click(_middle(screen._panel.commands["raise"]))
	check(p.houses[1].tower_work != null, "a tower is raised from there")
	# Whoever came out meanwhile may stand before it.
	await _click(_spot(p.houses[1].id))
	check(screen._panel.kind == "barracks" and screen._panel.which == 1, "a click on a barracks opens it")
	await _click(_middle(screen._panel.commands["house"]))
	check(p.houses[1].work != null and p.houses[1].room == R.PLACES_AT_START, "a barracks is raised from there and takes its time")
	await _shot("house")
	# Onto the barracks itself, out on the field, and from one to another.
	await _click(_middle(screen._offers[3]))
	var waits := p.reserve.find_custom(func(o: ELThronesWar.Place) -> bool: return o != null and o.line == d)
	await _drag(_middle(screen._waiting[waits]), field[0], "drag_field")
	check(p.reserve[waits] == null and p.houses[0].places.any(func(o: ELThronesWar.Place) -> bool: return o.line == d), "a barracks on the field takes whoever is dropped on it")
	to = await _place(0, 0)
	await _drag(to, field[2], "drag_between")
	check(p.houses[0].places.is_empty() and p.houses[2].places.any(func(o: ELThronesWar.Place) -> bool: return o.line == d), "and somebody out of another barracks")
	screen._unchoose()
	# The same line three times makes the next form while it waits.
	for n in p.reserve.size(): p.reserve[n] = null
	for n in 3:
		p.shop[0] = a
		screen._dirty = true
		await _wait(4)
		await _click(_middle(screen._offers[0]))
	check(p.reserve[0] != null and p.reserve[0].copies == 3 and R.rank_of(3) == 1 and p.reserve[1] == null, "three of a line join in the reserve and evolve")
	for n in 5:
		await _offer(n, n)
		await _click(_middle(screen._offers[n]))
	await _move(Vector2(root.size) * 0.5)
	await _shot("full")
	screen._show_hire()
	await _wait(30)
	await _shot("hire")
	var fits := true
	for label: Node in screen._modal.find_children("*", "Label", true, false):
		var button := label.get_parent()
		while button != null and not button is Button: button = button.get_parent()
		if button != null and not (button as Button).get_global_rect().grow(1.0).encloses((label as Label).get_global_rect()): fits = false
	check(fits, "every text stays on its card")
	screen._close_modal()
	# Numbers over buildings.
	var keep := war.battle.unit(p.castle)
	screen.view._blows[keep.id] = 120
	screen.view._blows_left = 0.0
	screen._home()
	await _wait(8)
	check(not screen.view._numbers.is_empty(), "a struck building shows its damage")
	# The war begins with the click, as soon as enough is read.
	var stood := war.time
	await _wait(30)
	check(war.time == stood and not game.begun(), "the war still stands")
	await _click(_middle(screen._ready_button))
	check(screen._said_ready and screen._ready_button.disabled, "a click on Ready says so")
	await _shot("waiting")
	while not screen._enough: await process_frame
	await _wait(40)
	check(game.begun() and war.time > stood and not screen._ready_box.visible, "and the war begins")
	await _shot("begun")
	print("thrones_screen_check: %d failures" % failures.size())
	screen.stop()
	screen.queue_free()
	await _wait(10)
	screen = null
	game = null
	profile = null
	war = null
	quit(1 if not failures.is_empty() else 0)
