extends SceneTree
## #356: the Etherlords II duel deck editor's active deck is 16 fixed slots,
## as in the original: a card taken out of the deck leaves its slot blank, and
## a card (a reserve copy, an available spell or another deck card) can be
## put on any blank slot, not only after the last card. The preset keeps the
## cards in slot order without the blanks, so saving, costs and the duel
## setup are unchanged.
##
## The editor is opened from the game's own main scene in a 1600x900 window
## and driven with real pointer events (window pixels, through Input):
## - deck cards 4 and 11 clicked and then the reserve: both slots go blank,
##   every other card stays where it was;
## - an available spell clicked and then slot 11, a reserve copy clicked and
##   then slot 4: each fills the slot it was put on;
## - a deck card moved onto a blank slot leaves its own slot blank;
## - a blank slot clicked with nothing carried plays Error;
## - a reserve copy dragged onto a blank slot fills that slot;
## - the saved form of the preset has no blanks and is a full deck by the rules;
## - a preset reopened with 15 cards fills the first 15 slots.
##
##   godot --headless --path game --script ../tools/issue_356_check.gd
##   godot --path game --script ../tools/issue_356_check.gd -- --capture-dir=<dir>
##
## With --capture-dir (and a window) the editor is saved as PNGs at each step.
## Needs the second game's files (user://profiles.json); without them it is
## skipped. Nothing is saved to the presets.

var failures: Array[String] = []
var capture_dir := ""
var view: Node

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture_dir = arg.get_slice("=", 1)
	_run.call_deferred()

func frames(count: int) -> void:
	for i in count: await process_frame

func _send(event: InputEventMouse, at: Vector2) -> void:
	event.position = root.get_final_transform() * at
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _move(at: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	_send(event, at)

func _button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_send(event, at)

func _click(at: Vector2) -> void:
	_move(at)
	await frames(1)
	_button(at, true)
	await frames(1)
	_button(at, false)
	await frames(1)
	# Past the double-click interval, so the next press is a single click.
	await create_timer(0.6).timeout

func _drag(from: Vector2, to: Vector2) -> void:
	_move(from)
	await frames(2)
	_button(from, true)
	await frames(1)
	for step in 6:
		_move(from.lerp(to, (step + 1) / 6.0), true)
		await frames(1)
	_button(to, false)
	await frames(2)
	await create_timer(0.6).timeout

func pt(c: Control, local: Vector2) -> Vector2:
	return c.get_global_transform_with_canvas() * local

func _capture(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := capture_dir.path_join("issue_356_%s.png" % name)
	image.save_png(path)
	print("captured ", path)

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el2"):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	view = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	for i in 100:
		await create_timer(0.1).timeout
		if view.front_menu != null and view.front_menu.is_visible_in_tree(): break
	if view.front_menu == null: view._show_front_menu()
	await create_timer(0.5).timeout
	var menu: ELFrontMenu = view.front_menu
	if menu != null and menu.edition != "el2":
		menu._choice.selected.emit("el2")
		await create_timer(1.0).timeout
		menu = view.front_menu
	check(menu != null and menu.edition == "el2", "the second game's main menu is shown")
	if menu != null and menu.edition == "el2": await _editor(menu)
	view.queue_free()
	await frames(5)
	print("ISSUE 356 CHECK: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _cards(book: ELDuelScreen.BookView) -> Array:
	return book.entries().map(func(entry: Dictionary): return String(entry.card))

func _editor(menu: ELFrontMenu) -> void:
	var duel := menu.duel_ui
	duel.refresh_pool()
	var shipped := ELDuelPresets.shipped(menu.profile)
	check(not shipped.is_empty(), "the game ships deck presets")
	if shipped.is_empty(): return
	var preset: Dictionary = shipped[min(2, shipped.size() - 1)]
	duel.open_editor(preset, String(preset.id))
	await frames(3)
	duel.select_tab(0)
	await frames(3)
	var sounds := func(from: int) -> Array: return ELUiSounds.history.slice(from)
	var reserve: ELDuelScreen.BookView = menu.labels.reserve
	var book: ELDuelScreen.BookView = duel.book_view
	var list: ItemList = duel.right_list
	var start := _cards(book)
	check(start.size() == 16 and not start.has("") and duel.editor_preset().cards.size() == 16, "the shipped preset fills all 16 deck slots")
	await _capture("0_full")
	# Two cards taken out to the reserve leave their slots blank.
	await _click(pt(book, book.slot_rect(3).get_center()))
	await _click(pt(reserve, reserve.size * 0.5))
	await _click(pt(book, book.slot_rect(10).get_center()))
	await _click(pt(reserve, reserve.size * 0.5))
	var slots := _cards(book)
	var expected := start.duplicate()
	expected[3] = ""
	expected[10] = ""
	check(slots == expected and duel.editor_preset().cards.size() == 14, "deck cards taken out leave slots 4 and 11 blank, the others stay in place (%s)" % [slots])
	await _capture("1_two_blanks")
	# An available spell onto the second blank slot.
	var spell: String = duel.right_items[2].value
	await _click(pt(list, list.get_item_rect(2).get_center()))
	await _click(pt(book, book.slot_rect(10).get_center()))
	slots = _cards(book)
	expected[10] = spell
	check(slots == expected, "click-click: an available spell placed on blank slot 11 fills slot 11 (%s)" % [slots])
	# A reserve copy onto the first blank slot.
	var copy: String = reserve.entries()[0].card
	await _click(pt(reserve, reserve.slot_rect(0).get_center()))
	await _click(pt(book, book.slot_rect(3).get_center()))
	slots = _cards(book)
	expected[3] = copy
	check(slots == expected and duel.editor_preset().cards.size() == 16, "click-click: a reserve copy placed on blank slot 4 fills slot 4 (%s)" % [slots])
	check(Array(duel.editor_preset().cards) == expected, "the preset keeps the cards in slot order")
	var price := ELDuelCosts.cost(menu.profile, duel.editor_preset())
	var shown := true
	for kind: String in price:
		if menu.labels.has("cost_" + kind): shown = shown and menu.labels["cost_" + kind].text == str(price[kind])
	check(shown, "the deck price shows the refilled deck's cost (%s, %s costs %s)" % [price, spell, menu.profile.table("CombatSpells").get(spell, {}).get("Cost")])
	await _capture("2_refilled")
	# A deck card moved onto a blank slot leaves its own slot blank.
	await _click(pt(book, book.slot_rect(12).get_center()))
	await _click(pt(reserve, reserve.size * 0.5))
	expected[12] = ""
	var moved: String = expected[0]
	await _click(pt(book, book.slot_rect(0).get_center()))
	await _click(pt(book, book.slot_rect(12).get_center()))
	slots = _cards(book)
	expected[12] = moved
	expected[0] = ""
	check(slots == expected and duel.held.is_empty(), "click-click: a deck card put on blank slot 13 moves there, slot 1 goes blank (%s)" % [slots])
	# Nothing carried: a blank slot is an empty place.
	var mark := ELUiSounds.history.size()
	await _click(pt(book, book.slot_rect(0).get_center()))
	check(duel.held.is_empty() and sounds.call(mark) == [ELDuelScreen.ERROR_SOUND], "a blank deck slot clicked with nothing carried plays Error")
	# A reserve copy dragged onto the blank slot.
	copy = reserve.entries()[0].card
	await _drag(pt(reserve, reserve.slot_rect(0).get_center()), pt(book, book.slot_rect(0).get_center()))
	slots = _cards(book)
	expected[0] = copy
	check(slots == expected, "a reserve copy dragged onto blank slot 1 fills it (%s)" % [slots])
	# Saved form: no blanks, no layout, the rules pass.
	var saved := ELDuelPresets.normalize(duel.editor_preset())
	check(not saved.has("slots") and Array(saved.cards) == expected and not ELDuelCosts.errors(menu.profile, saved).has("book_size"),
		"the saved preset holds the 16 cards in slot order, a full deck by the rules")
	await _capture("3_done")
	# Leave a blank and reopen: the deck starts with its cards in the first slots.
	await _click(pt(book, book.slot_rect(5).get_center()))
	await _click(pt(reserve, reserve.size * 0.5))
	var packed := ELDuelPresets.normalize(duel.editor_preset())
	duel.cancel_editor()
	await frames(3)
	duel.open_editor(packed, "")
	await frames(3)
	duel.select_tab(0)
	await frames(3)
	book = duel.book_view
	slots = _cards(book)
	check(slots.slice(0, 15) == Array(packed.cards) and slots[15] == "", "a reopened 15-card deck fills the first 15 slots")
	duel.cancel_editor()
	await frames(2)
