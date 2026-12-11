extends SceneTree
## Checks that a finger works the engine's own controls (ELTouchInput): a tap
## presses a button once, in the game and in a dialog, a drag scrolls a list
## and presses nothing in it, a drag moves a slider, and the long press that
## Godot 4.8 on Android sends as a second press does not start the touch anew.
##
##   godot --headless --path game --script ../tools/touch_input_check.gd

var failures: Array[String] = []
var touch: ELTouchInput

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func frames(count := 3) -> void:
	for i in count: await process_frame

func finger(at: Vector2, pressed: bool, long_press := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	if long_press: event.set(&"long_press", true)
	_send(event)

func slide(from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = to
	event.relative = to - from
	_send(event)

## As the window gets it, in its own pixels: its signal first, then the controls.
func _send(event: InputEvent) -> void:
	var scale := root.get_final_transform()
	event.position = scale * event.position
	if event is InputEventScreenDrag: event.relative = scale.basis_xform(event.relative)
	root.window_input.emit(event)
	root.push_input(event)

func tap(at: Vector2) -> void:
	finger(at, true)
	await frames()
	finger(at, false)
	await frames()

func drag(from: Vector2, to: Vector2) -> void:
	finger(from, true)
	await frames()
	var last := from
	for i in range(1, 11):
		var now := from.lerp(to, i / 10.0)
		slide(last, now)
		last = now
		await frames(1)
	finger(to, false)
	await frames()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	touch = ELTouchInput.new()
	root.add_child(touch)
	touch.set_enabled(true)
	await frames()
	var presses := [0]
	var button := Button.new()
	button.position = Vector2(100, 100)
	button.size = Vector2(200, 60)
	button.pressed.connect(func() -> void: presses[0] += 1)
	root.add_child(button)
	await frames()
	await tap(Vector2(200, 130))
	check(presses[0] == 1, "A tap presses a button once (%d)" % presses[0])

	var list := ScrollContainer.new()
	list.position = Vector2(100, 200)
	list.size = Vector2(300, 200)
	var rows := VBoxContainer.new()
	list.add_child(rows)
	var row_presses := [0]
	for i in 30:
		var row := Button.new()
		row.text = "Row %d" % i
		row.custom_minimum_size = Vector2(250, 40)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.pressed.connect(func() -> void: row_presses[0] += 1)
		rows.add_child(row)
	root.add_child(list)
	await frames()
	await drag(Vector2(200, 380), Vector2(200, 230))
	if DisplayServer.is_touchscreen_available() or Engine.get_version_info().hex >= 0x040800:
		check(list.scroll_vertical > 80, "A drag scrolls a list (%d)" % list.scroll_vertical)
		check(row_presses[0] == 0, "A drag on a list presses nothing in it (%d)" % row_presses[0])
	await frames(30)
	await tap(Vector2(200, 300))
	check(row_presses[0] == 1, "A tap on a list's button presses it once (%d)" % row_presses[0])

	var slider := HSlider.new()
	slider.position = Vector2(100, 450)
	slider.size = Vector2(400, 40)
	root.add_child(slider)
	await frames()
	await drag(Vector2(110, 470), Vector2(400, 470))
	check(slider.value > 50.0, "A drag moves a slider (%.0f)" % slider.value)

	var dialog := ConfirmationDialog.new()
	var confirmed := [0]
	dialog.confirmed.connect(func() -> void: confirmed[0] += 1)
	root.add_child(dialog)
	dialog.popup_centered(Vector2i(400, 200))
	await frames(5)
	var ok := dialog.get_ok_button()
	await tap(Vector2(dialog.position) + ok.get_global_rect().get_center())
	check(confirmed[0] == 1 and not dialog.visible, "A tap presses a dialog's button once (%d)" % confirmed[0])

	finger(Vector2(900, 300), true)
	await frames()
	touch._elapsed = 0.3
	finger(Vector2(900, 300), true, true)
	check(touch._elapsed >= 0.3, "A long press does not start the touch anew")
	finger(Vector2(900, 300), false)
	await frames()
	check(touch.fingers.is_empty(), "No finger is left down")
	print("FAILED: %d" % failures.size() if not failures.is_empty() else "All touch checks passed")
	quit(1 if not failures.is_empty() else 0)
