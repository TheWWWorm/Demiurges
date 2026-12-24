class_name ELAllodsRuneScreen
extends Control
## Puts the hero's runes on the cards of the active deck. It works like the
## spell workshop of Evil Islands: the runes at the left, the chosen card in
## the middle with its socket, and beside it what the card becomes. A click on
## a rune puts it on the chosen card, or on the next free card of its spell; a
## click on the socket takes it off again; both ways also by dragging. Drawn
## from the hero screen's own art, whose place it takes. OK hands the runes
## back to the hero's screen, Cancel leaves them as they were.
const ART := "InventoryScreen"
## Plain stone of another original screen, laid over the parts not used here.
const PLAIN := "Encyclopaedia"
const PLAIN_AREA := Rect2(403, 28, 380, 506)
const LEFT_AREA := Rect2(8, 28, 306, 506)
const RIGHT_AREA := Rect2(328, 28, 464, 352)
## The two rows of artifact cells, used twice for the runes.
const CELLS := Rect2(28, 407, 270, 108)
const RUNES := Vector2(31, 46)
const RUNE_COLUMNS := 5
const RUNE_ROWS := 4
const USUAL := Rect2(344, 40, 186, 338)
const ENHANCED := Rect2(588, 40, 186, 338)
## One cell of the deck and where it serves as the socket.
const CELL := Rect2(346, 408, 54, 53)
const SOCKET := Rect2(532, 150, 54, 53)
const INFO_TITLE := Rect2(30, 270, 268, 46)
const INFO := Rect2(30, 320, 268, 212)
const LINE := Rect2(28, 552, 580, 32)
## The side of the picture on both large cards.
const PICTURE := 100.0
const SLOP := 6.0
const WARNING := Color("ffac8b")
const HELP := "Click a rune to put it on a card, or drag it there. Click the socket to take it off.\n\nEach rune enhances one card. In battle you choose between the usual and the enhanced version of that card."

var bar: ELAllodsRuneBar
var view: ELSecondInventoryView
var profile: ELAllodsProfile
## The active deck and the rune on each of its cards.
var deck: Array[String] = []
var placed: Array[String] = []
var owned: Array = []
## The kinds of runes the hero has, those with a card in the deck first.
var kinds: Array[String] = []
var selected := -1
## {code, slot}: a rune on the pointer and the card it was taken from, or -1.
var carried := {}

var _surface: Surface
var _cursor: Control
var _cards: Control
var _faces: ELAllodsPanel
var _look: ELListLook
var _labels := {}
var _buttons: Array = []
var _pieces: Array[Dictionary] = []
var _plain: Array[Dictionary] = []
var _hover: Array = ["", -1]
var _mouse := Vector2.ZERO
var _press: Array = []
var _press_at := Vector2.ZERO
var _double := false
var _shown := []

static func open(owner_bar: ELAllodsRuneBar) -> ELAllodsRuneScreen:
	var screen := ELAllodsRuneScreen.new()
	screen.bar = owner_bar
	screen.view = owner_bar.view
	screen.profile = owner_bar.view.profile
	screen.name = "RuneScreen"
	owner_bar.view.canvas.add_child(screen)
	screen._build()
	return screen

func _t(value: String) -> String:
	return ELAllodsText.say(value, profile.russian)

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	deck.assign(view.model.deck)
	placed = ELAllodsProfile.sockets(bar.formulas, deck)
	owned = view.state.object(view.hero_id).get("recipes", []).duplicate()
	for waiting in [false, true]:
		for code: String in ELAllodsData.RUNES:
			if owned.has(code) and deck.has(ELAllodsProfile.base(code)) != waiting: kinds.append(code)
	for slot in deck.size():
		if selected < 0 and not placed[slot].is_empty(): selected = slot
	for slot in deck.size():
		if selected < 0 and takes(slot): selected = slot
	_look = ELListLook.load(profile)
	_surface = Surface.new()
	_surface.screen = self
	_surface.name = "Surface"
	_surface.tooltip_text = " "
	add_child(_surface)
	_cards = Control.new()
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cards)
	_faces = ELAllodsPanel.new()
	_faces.hide()
	add_child(_faces)
	_faces.dress(profile)
	var place := func(control: String) -> Rect2: return Rect2(view.design(control).position - view._offset, view.design(control).size)
	_labels.runes = _label(place.call("InvScrHdrHero"), _t("Your runes").to_upper(), 17)
	_labels.card = _label(place.call("InvScrHdrBag"), _t("Card and rune").to_upper(), 17)
	_labels.deck = _label(place.call("InvScrHdrDeck"), view.labels.InvScrHdrDeck.text, 17)
	_labels.title = _label(INFO_TITLE, "", 16)
	_labels.info = _label(INFO, "", 15, view.WHITE, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	_labels.line = _label(LINE, "", 16, view.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_labels.empty = _label(ENHANCED, "", 16)
	for control: String in ["InvScrOkBtn", "InvScrCancelBtn"]:
		var button := ELSecondNotebookView.ArtButton.make(view.hud, control)
		button.tooltip_text = view.hud.tooltip_of(control)
		add_child(button)
		_buttons.append(button)
	_buttons[0].pressed.connect(accept)
	_buttons[1].pressed.connect(close)
	_cursor = Control.new()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cursor)
	_cursor.draw.connect(_draw_cursor)
	tree_exiting.connect(func(): ELCursorDriver.carry(profile, null))
	layout()
	say("" if not owned.is_empty() else ELAllodsRuneBar.NONE_YET, false)

## A label on the panel; `area` in the panel's pixels.
func _label(area: Rect2, value: String, px: int, color := ELSecondInventoryView.TAN, align := HORIZONTAL_ALIGNMENT_CENTER, up := VERTICAL_ALIGNMENT_CENTER) -> Label:
	var label := view._label(value, px, align, color)
	label.reparent(self, false)
	label.vertical_alignment = up
	label.set_meta("area", area)
	label.set_meta("px", px)
	return label

func layout() -> void:
	size = view.canvas.size
	_surface.size = size
	_cursor.size = size
	_cards.position = view._offset
	_pieces.clear()
	_plain.clear()
	for row: Dictionary in view.hud._rows.get(ART, []): _add_piece(_pieces, row)
	for row: Dictionary in view.hud.rows(PLAIN): _add_piece(_plain, row)
	for key: String in _labels:
		var area: Rect2 = _labels[key].get_meta("area")
		_labels[key].position = area.position + view._offset
		_labels[key].size = area.size
	for button: BaseButton in _buttons: button.place(view._offset)
	refresh()

func _add_piece(list: Array[Dictionary], row: Dictionary) -> void:
	var piece := view.hud.cut(row)
	if not piece.is_empty(): list.append(piece)

# --- The runes ------------------------------------------------------------------

## Whether the deck's card `slot` can take a rune.
func takes(slot: int) -> bool:
	return slot >= 0 and slot < deck.size() and not deck[slot].is_empty() and profile.takes_rune(deck[slot])

## The runes of a kind that stand on no card.
func left(code: String) -> int:
	return owned.count(code) - placed.count(code) - (1 if carried.get("code", "") == code else 0)

func title(code: String) -> String:
	return "%s · %s" % [card_name(ELAllodsProfile.base(code)), profile.rune_caption(code)]

func card_name(card: String) -> String:
	return profile.text(str(profile.table("CombatSpells")[card].Name))

func select(slot: int) -> void:
	if not takes(slot):
		if slot >= 0 and slot < deck.size() and not deck[slot].is_empty(): refuse(_t("%s takes no rune.") % card_name(deck[slot]))
		return
	selected = slot
	view._play(ELSecondInventory.SELECT)
	say("")

## Puts a rune on the card `slot`; one that stood there is free again.
func put(slot: int, code: String) -> bool:
	if not takes(slot) or ELAllodsProfile.base(code) != deck[slot]:
		refuse(_t("This rune is for %s.") % card_name(ELAllodsProfile.base(code)))
		return false
	if left(code) <= 0 and placed[slot] != code:
		refuse(_t("All your runes of this kind stand on cards. Take one off first."))
		return false
	placed[slot] = code
	selected = slot
	view._play(ELSecondInventory.SELECT)
	say("")
	return true

func take_off(slot: int) -> void:
	if slot < 0 or placed[slot].is_empty(): return
	placed[slot] = ""
	selected = slot
	view._play(ELSecondInventory.SELECT)
	say("")

## A click on a rune: on the chosen card, else on the next free one.
func use(code: String) -> void:
	var spell := ELAllodsProfile.base(code)
	if not deck.has(spell):
		refuse(_t("%s is not in the active deck. Put the card there first.") % card_name(spell))
		return
	if left(code) <= 0:
		refuse(_t("All your runes of this kind stand on cards. Take one off first."))
		return
	var slot := selected if selected >= 0 and deck[selected] == spell and placed[selected] != code else -1
	for other in deck.size():
		if slot < 0 and deck[other] == spell and placed[other].is_empty(): slot = other
	if slot < 0: refuse(_t("Every card of this spell has a rune. Choose the card whose rune you want to replace."))
	else: put(slot, code)

func accept() -> void:
	# A rune whose card is not in the deck goes on waiting for it.
	var result: Array[String] = []
	for code: String in placed:
		if not code.is_empty(): result.append(code)
	for code: String in bar.formulas:
		if not deck.has(ELAllodsProfile.base(code)) and result.count(code) < owned.count(code): result.append(code)
	bar.formulas = result
	close()

func close() -> void:
	bar.screen = null
	bar.refresh()
	queue_free()

func say(text: String, warning := false) -> void:
	if text.is_empty() and not owned.is_empty(): text = _t("Runes on cards: %d of %d") % [placed.size() - placed.count(""), owned.size()]
	elif not warning: text = _t(text)
	ELSecondAdventureHud.fit_text(_labels.line, text, 16, LINE.size.x)
	_labels.line.add_theme_color_override("font_color", WARNING if warning else view.WHITE)
	refresh()

func refuse(text: String) -> void:
	view._play(ELSecondInventory.ERROR)
	say(text, true)

# --- Showing --------------------------------------------------------------------

func refresh() -> void:
	_surface.queue_redraw()
	_cursor.queue_redraw()
	var pointed: String = kinds[_hover[1]] if _hover[0] == "rune" else (placed[selected] if _hover[0] == "socket" and selected >= 0 else "")
	var heading := title(pointed) if not pointed.is_empty() else ""
	var about := _t(HELP)
	if not pointed.is_empty():
		about = profile.card_description(pointed) + "\n\n" + _t("Ether: %d") % int(profile.table("CombatSpells")[pointed].Cost)
		about += "\n" + _t("Free: %d of %d") % [left(pointed), owned.count(pointed)]
		if not deck.has(ELAllodsProfile.base(pointed)): about += "\n\n" + _t("Its spell is not in the active deck.")
	_wrap(_labels.title, heading, INFO_TITLE.size)
	_labels.info.set_meta("area", INFO if not heading.is_empty() else Rect2(INFO_TITLE.position, INFO.end - INFO_TITLE.position))
	var area: Rect2 = _labels.info.get_meta("area")
	_labels.info.position = area.position + view._offset
	_labels.info.size = area.size
	_wrap(_labels.info, about, area.size)
	_show_cards(pointed)

func _wrap(label: Label, value: String, area: Vector2) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var px: int = label.get_meta("px")
	while px > 11 and view.hud.face_bold.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, area.x - 2, px).y > area.y - 4: px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.text = value

## The chosen card as it is, and as its rune (or the rune pointed at) makes it.
func _show_cards(pointed: String) -> void:
	var card := deck[selected] if selected >= 0 else ""
	var rune := placed[selected] if selected >= 0 else ""
	if not pointed.is_empty() and ELAllodsProfile.base(pointed) == card: rune = pointed
	var fixed := selected >= 0 and rune == placed[selected]
	var wanted := [card, rune, fixed]
	if wanted == _shown: return
	_shown = wanted
	ELAllodsPanel.clear(_cards)
	var hint := ""
	if card.is_empty(): hint = _t("No card of the active deck takes a rune.")
	elif rune.is_empty(): hint = _t("Put a rune into the socket.") if kinds.any(func(code: String) -> bool: return ELAllodsProfile.base(code) == card) else _t("Shops sell runes for this spell.")
	_wrap(_labels.empty, hint, ENHANCED.size - Vector2(40, 40))
	_labels.empty.size = ENHANCED.size - Vector2(40, 40)
	_labels.empty.position = ENHANCED.position + Vector2(20, 20) + view._offset
	if card.is_empty(): return
	var usual := _faces.read_card(profile, card)
	usual.tag = _t("Without the rune")
	usual.picture = PICTURE
	_faces.face(_cards, USUAL, usual)
	if rune.is_empty():
		_faces.panel(_cards, ENHANCED, "frame")
		return
	var better := _faces.read_card(profile, rune)
	better.title = usual.title
	better.picture = PICTURE
	better.tag = profile.rune_caption(rune)
	var shown := _faces.face(_cards, ENHANCED, better)
	if not fixed: shown.modulate = Color(0.72, 0.72, 0.72)

func rune_rect(index: int) -> Rect2:
	return Rect2(RUNES + Vector2(index % RUNE_COLUMNS, index / RUNE_COLUMNS) * ELSecondInventoryView.CELL, ELSecondInventoryView.ICON)

func deck_rect(slot: int) -> Rect2:
	var rect := view.cell_rect("deck", slot)
	return Rect2(rect.position - view._offset, rect.size)

## What lies under a canvas point: ["rune", kind], ["deck", slot],
## ["socket", 0], ["cards", 0], ["runes", 0] (their side) or ["", -1].
func hit(at: Vector2) -> Array:
	at -= view._offset
	for index in kinds.size():
		if rune_rect(index).grow(1).has_point(at): return ["rune", index]
	for slot in deck.size():
		if deck_rect(slot).grow(1).has_point(at): return ["deck", slot]
	if SOCKET.has_point(at): return ["socket", 0]
	if USUAL.merge(ENHANCED).has_point(at): return ["cards", 0]
	return ["runes", 0] if LEFT_AREA.has_point(at) else ["", -1]

func draw_surface(target: Control) -> void:
	target.draw_rect(Rect2(Vector2.ZERO, target.size), Color(0, 0, 0, 0.35))
	target.draw_set_transform(view._offset)
	for piece: Dictionary in _pieces: target.draw_texture_rect_region(piece.texture, piece.rect, piece.source)
	_copy(target, _plain, Rect2(PLAIN_AREA.position, LEFT_AREA.size), LEFT_AREA.position)
	_copy(target, _plain, Rect2(PLAIN_AREA.position, Vector2(PLAIN_AREA.size.x, RIGHT_AREA.size.y)), RIGHT_AREA.position)
	var rest := RIGHT_AREA.size.x - PLAIN_AREA.size.x
	_copy(target, _plain, Rect2(PLAIN_AREA.end.x - rest, PLAIN_AREA.position.y, rest, RIGHT_AREA.size.y), Vector2(RIGHT_AREA.end.x - rest, RIGHT_AREA.position.y))
	for half in RUNE_ROWS / 2: _copy(target, _pieces, CELLS, RUNES - Vector2(3, 2) + Vector2(0, half * 2 * ELSecondInventoryView.CELL.y))
	_copy(target, _pieces, CELL, SOCKET.position)
	for index in kinds.size(): _draw_kind(target, kinds[index], rune_rect(index), _hover == ["rune", index])
	for slot in deck.size():
		if deck[slot].is_empty(): continue
		var rect := deck_rect(slot)
		var icon := profile.card_icon(deck[slot])
		if icon != null: target.draw_texture_rect(icon, rect, false, Color.WHITE if takes(slot) else Color(0.36, 0.36, 0.36))
		if not takes(slot): continue
		if placed[slot].is_empty(): _draw_free(target, rect)
		else: ELAllodsRuneBar.draw_stone(target, profile, placed[slot], rect)
		if slot == selected or _hover == ["deck", slot]: _ring(target, rect)
	var middle := Rect2(SOCKET.position + Vector2(2, 1.5), ELSecondInventoryView.ICON)
	if selected >= 0:
		var stone: Texture2D = profile.rune_stone(placed[selected])
		if placed[selected].is_empty(): target.draw_texture_rect(profile.rune_stone(), middle.grow(-9), false, Color(1, 1, 1, 0.4))
		elif stone != null: target.draw_texture_rect(stone, middle.grow(-3), false)
		if _hover[0] == "socket" or not carried.is_empty(): _ring(target, middle)
	target.draw_set_transform(Vector2.ZERO)

## Part of an original panel, drawn at another place of this one.
func _copy(target: Control, pieces: Array[Dictionary], area: Rect2, to: Vector2) -> void:
	for piece: Dictionary in pieces:
		var part: Rect2 = piece.rect.intersection(area)
		if part.has_area(): target.draw_texture_rect_region(piece.texture, Rect2(part.position - area.position + to, part.size), Rect2(piece.source.position + part.position - piece.rect.position, part.size))

## A kind of rune: its stone, the spell it belongs to and how many are free.
func _draw_kind(target: Control, code: String, rect: Rect2, lit: bool) -> void:
	var free := left(code)
	var tint := Color.WHITE if free > 0 and deck.has(ELAllodsProfile.base(code)) else Color(0.4, 0.4, 0.4)
	target.draw_rect(rect, Color(0.03, 0.02, 0.02))
	var stone: Texture2D = profile.rune_stone(code)
	if stone != null: target.draw_texture_rect(stone, rect.grow(-2), false, tint)
	var icon := profile.card_icon(ELAllodsProfile.base(code))
	var corner := Rect2(rect.position, Vector2(22, 22))
	target.draw_rect(corner.grow(1), Color(0.03, 0.02, 0.02))
	if icon != null: target.draw_texture_rect(icon, corner, false, tint)
	if free > 0:
		var at := rect.end - Vector2(12 if free < 10 else 20, 5)
		target.draw_string_outline(view.hud.face_bold, at, str(free), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color.BLACK)
		target.draw_string(view.hud.face_bold, at, str(free), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, view.WHITE)
	if lit: _ring(target, rect)

func _draw_free(target: Control, rect: Rect2) -> void:
	var side := Vector2.ONE * roundf(rect.size.x * ELAllodsRuneBar.STONE)
	var at := Rect2(rect.end - side, side)
	target.draw_rect(at.grow(1), Color(0.03, 0.02, 0.02, 0.8))
	target.draw_texture_rect(profile.rune_stone(), at, false, Color(1, 1, 1, 0.35))

func _ring(target: Control, rect: Rect2) -> void:
	if _look != null and _look.hover != null: target.draw_texture_rect(_look.hover, rect, false)

func _draw_cursor() -> void:
	var icon: Texture2D = profile.rune_stone(carried.code) if not carried.is_empty() else null
	if ELCursorDriver.carry(profile, icon) or icon == null: return
	_cursor.draw_texture_rect(icon, Rect2(_mouse - Vector2(20, 20), Vector2(40, 40)), false)

func tooltip_at(at: Vector2) -> String:
	if not carried.is_empty(): return ""
	var target := hit(at)
	if target[0] != "deck" or deck[target[1]].is_empty(): return ""
	var text := ELCombatTooltip.spell_text(profile, deck[target[1]])
	if not placed[target[1]].is_empty(): return text + "\n" + profile.rune_line(placed[target[1]])
	return text if not takes(target[1]) else text + "\n" + _t("Can take a rune.")

# --- Input ----------------------------------------------------------------------

func surface_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		if not _press.is_empty() and carried.is_empty() and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _mouse.distance_to(_press_at) > SLOP: _lift()
		var under := hit(_mouse)
		if under != _hover:
			_hover = under
			refresh()
		if not carried.is_empty(): _cursor.queue_redraw()
		return
	if not event is InputEventMouseButton: return
	_mouse = event.position
	var target := hit(_mouse)
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_press = []
		if not carried.is_empty(): _back()
		elif target[0] == "deck": take_off(target[1])
		elif target[0] == "socket": take_off(selected)
	elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_press = target
		_press_at = _mouse
		_double = event.double_click
	elif event.button_index == MOUSE_BUTTON_LEFT:
		var source := _press
		_press = []
		if not carried.is_empty(): _drop(target)
		elif source == target: _click(target)

func _click(target: Array) -> void:
	match target[0]:
		"rune": use(kinds[target[1]])
		"socket": take_off(selected)
		"deck":
			if _double and target[1] == selected: take_off(selected)
			else: select(target[1])

## Takes the pressed rune up: one from the list, or the one of a card.
func _lift() -> void:
	var slot: int = _press[1] if _press[0] == "deck" else (selected if _press[0] == "socket" else -1)
	var code := ""
	if _press[0] == "rune":
		code = kinds[_press[1]]
		if left(code) <= 0:
			_press = []
			refuse(_t("All your runes of this kind stand on cards. Take one off first."))
			return
	elif slot >= 0: code = placed[slot]
	_press = []
	if code.is_empty(): return
	if slot >= 0: placed[slot] = ""
	carried = {"code": code, "slot": slot}
	view._play(ELSecondInventory.SELECT)
	refresh()

func _back() -> void:
	if carried.slot >= 0: placed[carried.slot] = carried.code
	carried = {}
	refresh()

func _drop(target: Array) -> void:
	var held := carried
	match target[0]:
		"rune", "runes":
			carried = {}
			view._play(ELSecondInventory.SELECT)
			say("")
		"deck", "socket", "cards":
			carried = {}
			if not put(target[1] if target[0] == "deck" else selected, held.code) and held.slot >= 0:
				placed[held.slot] = held.code
				refresh()
		_: _back()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_ESCAPE:
		if carried.is_empty(): close()
		else: _back()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]: accept()
	else: return
	get_viewport().set_input_as_handled()

class Surface extends Control:
	var screen: ELAllodsRuneScreen

	func _draw() -> void:
		screen.draw_surface(self)

	func _gui_input(event: InputEvent) -> void:
		screen.surface_input(event)

	func _get_tooltip(at: Vector2) -> String:
		return screen.tooltip_at(at)
