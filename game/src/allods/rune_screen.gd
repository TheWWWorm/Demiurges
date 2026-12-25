class_name ELAllodsRuneScreen
extends Control
## Puts the hero's runes on the cards of the active deck. It works like the
## spell workshop of Evil Islands: the runes at the left, the chosen card beside
## them with its runes in a ring on the picture, and what it does without them and
## with them.
## A rune that was clicked or lifted leaves the cards it fits lit; a click there,
## or letting it go there, puts one on. A double click puts it on the chosen
## card. A click on a rune of the ring takes it off again. Drawn from
## the hero screen's own art, as large as that screen and in its place. OK hands
## the runes back to the hero's screen, Cancel leaves them as they were.
const ART := "InventoryScreen"
## Plain stone of another original screen, laid over the parts not used here.
const PLAIN := "Encyclopaedia"
const PLAIN_AREA := Rect2(403, 28, 380, 506)
const LEFT_AREA := Rect2(8, 28, 306, 506)
const RIGHT_AREA := Rect2(328, 28, 464, 352)
## The list of runes, one row for each kind.
const LIST := Rect2(26, 38, 274, 35)
## The chosen card: its name, its picture, whose ring holds the runes, and what it
## does without them and with them.
const CARD := Rect2(334, 34, 452, 348)
const NAME := Rect2(350, 58, 420, 32)
const RING := Rect2(355, 101, 146, 146)
const USUAL := Rect2(515, 97, 255, 154)
const ENHANCED := Rect2(350, 259, 420, 103)
## The line at the top of each of the two, with the cost.
const HEAD := 26.0
const INFO_TITLE := Rect2(26, 290, 274, 28)
const INFO := Rect2(32, 324, 262, 206)
const LINE := Rect2(28, 552, 580, 32)
const SLOP := 6.0
## No text of the card is written smaller.
const SMALLEST := 12
const COST := 22
const WARNING := Color("ffac8b")
const HELP := "Click a rune, then a lit card, or drag it there. To take a rune off, click it in the ring on the card.\n\nA card holds up to eight runes. In battle you choose between the plain card and the card with all its runes."
const NONE_LEFT := "All your runes of this kind stand on cards. Take one off first."
## The panel's own pixels.
const PANEL := Vector2(800, 600)

var bar: ELAllodsRuneBar
var view: ELSecondInventoryView
var profile: ELAllodsProfile
## The active deck and, for each of its cards, the version its runes make.
var deck: Array[String] = []
var placed: Array[String] = []
var owned: Array = []
var kinds: Array[String] = []
var selected := -1
## The kind of rune that was clicked and waits for its card, or "".
var picked := ""
## {code, slot}: a rune on the pointer and the card it was taken from, or -1.
var carried := {}

var _board: Control

var _surface: Surface
var _cursor: Control
var _cards: Control
var _marks: Control
## The texts that are too long for their card, each with its "area" on the panel
## and the "rest" that does not fit.
var _texts: Array[Label] = []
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
	owned = view.state.object(view.hero_id).get("recipes", []).map(ELAllodsRunes.modern)
	kinds.assign(ELAllodsRunes.KINDS.keys())
	for slot in deck.size():
		if selected < 0 and not placed[slot].is_empty(): selected = slot
	for slot in deck.size():
		if selected < 0 and takes(slot): selected = slot
	_look = ELListLook.load(profile)
	_board = Control.new()
	_board.name = "Board"
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	_surface = Surface.new()
	_surface.screen = self
	_surface.name = "Surface"
	_surface.tooltip_text = " "
	_surface.mouse_exited.connect(func():
		_hover = ["", -1]
		refresh())
	_board.add_child(_surface)
	var back := Control.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(back)
	_cards = Control.new()
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_cards)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_ring)
	_board.add_child(_marks)
	_faces = ELAllodsPanel.new()
	_faces.hide()
	add_child(_faces)
	_faces.dress(profile)
	_faces.panel(back, INFO_TITLE, "strip")
	var place := func(control: String) -> Rect2: return Rect2(view.design(control).position - view._offset, view.design(control).size)
	_labels.runes = _label(place.call("InvScrHdrHero"), _t("Your runes").to_upper(), 17)
	_labels.card = _label(place.call("InvScrHdrBag"), _t("Card and runes").to_upper(), 17)
	_labels.deck = _label(place.call("InvScrHdrDeck"), view.labels.InvScrHdrDeck.text, 17)
	_labels.title = _label(INFO_TITLE.grow_individual(-8, 0, -8, 0), "", 16)
	_labels.info = _label(INFO, "", 14, ELAllodsPanel.SUB, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	_labels.line = _label(LINE, "", 16, view.WHITE, HORIZONTAL_ALIGNMENT_LEFT)

	for control: String in ["InvScrOkBtn", "InvScrCancelBtn"]:
		var button := ELSecondNotebookView.ArtButton.make(view.hud, control)
		button.tooltip_text = view.hud.tooltip_of(control)
		_board.add_child(button)
		_buttons.append(button)
	_buttons[0].pressed.connect(accept)
	_buttons[1].pressed.connect(close)
	_cursor = Control.new()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_cursor)
	_cursor.draw.connect(_draw_cursor)
	tree_exiting.connect(func(): ELCursorDriver.carry(profile, null))
	layout()
	say("" if not owned.is_empty() else ELAllodsRuneBar.NONE_YET)

## A label on the panel; `area` in the panel's pixels.
func _label(area: Rect2, value: String, px: int, color := ELSecondInventoryView.TAN, align := HORIZONTAL_ALIGNMENT_CENTER, up := VERTICAL_ALIGNMENT_CENTER) -> Label:
	var label := view._label(value, px, align, color)
	label.reparent(_board, false)
	label.vertical_alignment = up
	label.set_meta("area", area)
	label.set_meta("px", px)
	return label

func layout() -> void:
	size = view.canvas.size
	var to_window := view.get_viewport().get_final_transform() * view.canvas.get_global_transform_with_canvas()
	var real := to_window.get_scale().y
	_board.size = PANEL
	# On whole pixels of the window, or the art and the letters blur.
	_board.position = to_window.affine_inverse() * (to_window * view._offset).round() if real > 0.0 else view._offset
	_sharp = maxf(0.25, real)
	_surface.size = PANEL
	_cursor.size = PANEL
	_pieces.clear()
	_plain.clear()
	for row: Dictionary in view.hud._rows.get(ART, []): _add_piece(_pieces, row)
	for row: Dictionary in view.hud.rows(PLAIN): _add_piece(_plain, row)
	for key: String in _labels:
		var area: Rect2 = _labels[key].get_meta("area")
		_labels[key].position = area.position
		_labels[key].size = area.size
	for button: BaseButton in _buttons: button.place(Vector2.ZERO)
	_shown = []
	refresh()
	queue_redraw()

## The map lies dark around the panel, which covers the hero's screen.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))

## Real pixels of the window for one of the panel, and the fonts drawn for it.
var _sharp := 1.0
var _fonts := {}
func _crisp(font: Font) -> Font:
	if font is not FontFile or font.multichannel_signed_distance_field: return font
	var key := [font.get_instance_id(), _sharp]
	if not _fonts.has(key):
		var copy: FontFile = font.duplicate()
		copy.oversampling = _sharp
		_fonts[key] = copy
	return _fonts[key]

func _sharpen(host: Node) -> void:
	for label: Node in host.find_children("*", "Label", true, false):
		if not label.has_meta("plain_font"): label.set_meta("plain_font", label.get_theme_font("font"))
		label.add_theme_font_override("font", _crisp(label.get_meta("plain_font")))

func _add_piece(list: Array[Dictionary], row: Dictionary) -> void:
	var piece := view.hud.cut(row)
	if not piece.is_empty(): list.append(piece)

# --- The runes ------------------------------------------------------------------

## Whether the deck's card `slot` can take a rune.
func takes(slot: int) -> bool:
	return slot >= 0 and slot < deck.size() and not deck[slot].is_empty() and profile.takes_rune(deck[slot])

## The runes of a kind that stand on no card.
func left(rune: String) -> int:
	return owned.count(rune) - ELAllodsProfile.stones(placed).count(rune) - (1 if carried.get("code", "") == rune else 0)

## The card `slot` with the runes it has.
func version(slot: int) -> String:
	return deck[slot] if placed[slot].is_empty() else placed[slot]

func _dress(slot: int, code: String) -> void:
	placed[slot] = code if ELAllodsRunes.is_version(code) else ""

## The runes on the card `slot`, one by one.
func runes_on(slot: int) -> Array[String]:
	return ELAllodsRunes.kinds(placed[slot]) if slot >= 0 else ([] as Array[String])

func card_name(card: String) -> String:
	return profile.text(str(profile.table("CombatSpells")[card].Name))

## Why one more `rune` cannot stand on the card `slot`, or "".
func refusal(slot: int, rune: String) -> String:
	if slot < 0 or slot >= deck.size() or deck[slot].is_empty(): return "This card takes no rune."
	return ELAllodsRunes.refusal(profile, version(slot), rune)

## The rune waiting for a card: on the pointer, or clicked.
func waiting() -> String:
	return carried.get("code", picked)

func select(slot: int) -> void:
	if slot < 0 or slot >= deck.size() or deck[slot].is_empty(): return
	if not takes(slot):
		refuse(_t("%s takes no rune.") % card_name(deck[slot]))
		return
	selected = slot
	view._play(ELSecondInventory.SELECT)
	say("")

## Puts one more rune on the card `slot`. A clicked one stays ready for the next
## card while the hero has another.
func put(slot: int, rune: String) -> bool:
	var why := refusal(slot, rune)
	if not why.is_empty():
		refuse(_t(why))
		return false
	if left(rune) <= 0:
		refuse(_t(NONE_LEFT))
		return false
	_dress(slot, ELAllodsRunes.with(version(slot), rune))
	selected = slot
	if left(rune) <= 0: picked = ""
	view._play(ELSecondInventory.SELECT)
	say("" if picked.is_empty() else "Click a lit card.")
	return true

## Takes a rune off the card `slot`: the one at `index` of its ring, or the last.
func take_off(slot: int, index := -1) -> void:
	var there := runes_on(slot)
	if there.is_empty() or index >= there.size(): return
	_dress(slot, ELAllodsRunes.without(placed[slot], there[index]))
	selected = slot
	view._play(ELSecondInventory.SELECT)
	say("")

## A click on a rune: it waits for a card, or no longer.
func pick(rune: String) -> void:
	if picked == rune: picked = ""
	elif owned.count(rune) == 0:
		refuse(_t("You have no such rune yet. Shops sell them."))
		return
	elif left(rune) <= 0:
		refuse(_t(NONE_LEFT))
		return
	else: picked = rune
	view._play(ELSecondInventory.SELECT)
	say("" if picked.is_empty() else "Click a lit card.")

func accept() -> void:
	# A rune whose card is not in the deck goes on waiting for it, unless it
	# has found another one.
	var result: Array[String] = []
	var free := owned.duplicate()
	for code: String in placed + Array(bar.formulas.filter(func(code: String) -> bool: return not deck.has(ELAllodsProfile.base(code)))):
		var there: Array = []
		for rune in ELAllodsRunes.kinds(code):
			if not free.has(rune): continue
			free.erase(rune)
			there.append(rune)
		if not there.is_empty(): result.append(ELAllodsRunes.make(code, there))
	bar.formulas = result
	close()

func close() -> void:
	bar.screen = null
	bar.refresh()
	queue_free()

func _idle() -> String:
	return _t("Runes on cards: %d of %d") % [ELAllodsProfile.stones(placed).size(), owned.size()] if not owned.is_empty() else ""

func say(text: String) -> void:
	_line(_idle() if text.is_empty() else _t(text), false)
	refresh()

func _line(text: String, warning: bool) -> void:
	ELSecondAdventureHud.fit_text(_labels.line, text, 16, LINE.size.x)
	_labels.line.add_theme_color_override("font_color", WARNING if warning else view.WHITE)

func refuse(text: String) -> void:
	view._play(ELSecondInventory.ERROR)
	_line(text, true)
	refresh()

# --- Showing --------------------------------------------------------------------

## The rune whose fitting cards are lit: the one waiting for a card, else the
## one pointed at.
func lit_rune() -> String:
	if not waiting().is_empty(): return waiting()
	return kinds[_hover[1]] if _hover[0] == "rune" else ""

## The card on the right: with a rune waiting, the one pointed at.
func shown_slot() -> int:
	return _hover[1] if _hover[0] == "deck" and not waiting().is_empty() and not deck[_hover[1]].is_empty() else selected

func refresh() -> void:
	_surface.queue_redraw()
	_cursor.queue_redraw()
	var rune := lit_rune()
	var shown := shown_slot()
	if rune.is_empty() and _hover[0] == "socket" and _hover[1] < runes_on(shown).size(): rune = runes_on(shown)[_hover[1]]
	var about := _t(HELP)
	var title := _t("How to place runes")
	if not rune.is_empty():
		title = profile.rune_caption(rune)
		about = ELAllodsRunes.about(rune, profile.russian) + "\n\n" + _t("Free: %d of %d") % [left(rune), owned.count(rune)]
		var fitting := range(deck.size()).filter(func(slot: int) -> bool: return refusal(slot, rune).is_empty()).size()
		about += "\n" + _t("Fits %d cards of the active deck.") % fitting
		var why := refusal(shown, rune) if shown >= 0 and _hover[0] != "socket" else ""
		if not why.is_empty(): about += "\n\n%s: %s" % [card_name(deck[shown]), _t(why)]
	elif not runes_on(shown).is_empty():
		# What stands on the card, each kind once.
		title = card_name(deck[shown])
		var words := PackedStringArray()
		for kind in kinds:
			var many := runes_on(shown).count(kind)
			if many > 0: words.append("%s%s. %s" % [profile.rune_caption(kind), " ×%d" % many if many > 1 else "", ELAllodsRunes.about(kind, profile.russian)])
		about = "\n".join(words)
	ELSecondAdventureHud.fit_text(_labels.title, title, 16, INFO_TITLE.size.x - 16)
	_wrap(_labels.info, about, INFO.size)
	_show_cards(lit_rune())
	_marks.queue_redraw()
	_sharpen(_board)

func _wrap(label: Label, value: String, area: Vector2) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var px: int = label.get_meta("px")
	var font: Font = view.hud.face_bold
	var gap := label.get_theme_constant("line_spacing")
	while px > 11:
		var tall := font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, area.x - 2, px).y
		if tall + gap * roundf(tall / font.get_height(px)) <= area.y - 4: break
		px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.text = value

## The chosen card as it is, and below as its runes make it, with the one that is
## lit. A plain card that the rune cannot change says why.
func _show_cards(rune: String) -> void:
	var slot := shown_slot()
	var card := deck[slot] if slot >= 0 else ""
	var made := placed[slot] if slot >= 0 else ""
	var why := ""
	if not rune.is_empty() and slot >= 0:
		why = refusal(slot, rune)
		if why.is_empty(): made = ELAllodsRunes.with(version(slot), rune)
	var fixed := slot >= 0 and made == placed[slot]
	var wanted := [card, made, fixed, why]
	if wanted == _shown: return
	_shown = wanted
	_texts.clear()
	ELAllodsPanel.clear(_cards)
	var node := _faces.panel(_cards, CARD, "frame")
	if card.is_empty():
		_faces.label(node, Rect2(Vector2(40, 40), CARD.size - Vector2(80, 80)), _t("No card of the active deck takes a rune."), 17, ELAllodsPanel.SUB, false, ELAllodsPanel.CENTER, true)
		return
	var usual := _faces.read_card(profile, card)
	_faces.strip(_cards, NAME, str(usual.title), 20, ELAllodsPanel.LIT, "plaque")
	_faces.panel(_cards, RING.grow(4), "slot")
	if usual.get("art") != null: ELAllodsPanel.art(_cards, RING, usual.art, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	_version(USUAL, "Without runes", usual, str(usual.text), ELAllodsPanel.SUB)
	if not made.is_empty() and profile.prepare(made):
		var better := _faces.read_card(profile, made)
		# What it would become looks paler than what stands.
		_version(ENHANCED, "With runes", better, str(better.text), ELAllodsPanel.SUB, 1.0 if fixed else 0.8)
	elif not why.is_empty(): _version(ENHANCED, "With runes", {}, "%s: %s" % [profile.rune_caption(rune), _t(why)], WARNING)
	else: _version(ENHANCED, "With runes", {}, _t("Put runes into the ring.") if not owned.is_empty() else _t(ELAllodsRuneBar.NONE_YET), ELAllodsPanel.DIM)

## One version of the card: a line with its strength and cost, and its text.
func _version(area: Rect2, title: String, data: Dictionary, text: String, ink: Color, shine := 1.0) -> void:
	var node := Control.new()
	ELAllodsPanel.place(_cards, node, area)
	node.modulate = Color(shine, shine, shine)
	_faces.panel(node, Rect2(0, 0, area.size.x, HEAD), "strip")
	_faces.label(node, Rect2(10, 0, area.size.x - 130, HEAD), title, 15, ELAllodsPanel.GOLD)
	var right := area.size.x - 7 - COST
	if data.has("price"): _faces.pip(node, right, (HEAD - COST) * 0.5, int(data.price), COST)
	if data.has("stats"): _faces.stats(node, Vector2(right - 40, HEAD * 0.5), data.stats, 16)
	var words := _faces.label(node, Rect2(10, HEAD + 5, area.size.x - 20, area.size.y - HEAD - 5), text, 15, ink, false, HORIZONTAL_ALIGNMENT_LEFT, true)
	words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_fit(node, words, area.position)

## The longest texts of the original cards are neither cut nor written tiny:
## they scroll.
func _fit(card: Control, words: Label, origin: Vector2) -> void:
	if words == null: return
	var room := Rect2(words.position, words.size)
	var px := maxi(SMALLEST, words.get_theme_font_size("font_size"))
	var tall := _faces._text_height(_faces.body, words.text, room.size.x, px)
	if tall <= room.size.y: return
	tall = _faces._text_height(_faces.body, words.text, room.size.x, SMALLEST)
	words.add_theme_font_size_override("font_size", SMALLEST)
	words.max_lines_visible = -1
	words.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if tall <= room.size.y: return
	# Whole lines only.
	var line := _faces.body.get_height(SMALLEST) + 1.0
	room.size.y = floorf(room.size.y / line) * line
	var window := Control.new()
	window.clip_contents = true
	ELAllodsPanel.place(card, window, room)
	words.reparent(window, false)
	words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	words.position = Vector2.ZERO
	words.size.y = tall
	words.set_meta("area", Rect2(origin + room.position, room.size))
	words.set_meta("rest", tall - room.size.y)
	_texts.append(words)

## Moves the long text of the card under `at`, by the wheel or a drag.
func scroll_text(by: float, at: Vector2) -> void:
	for words in _texts:
		var area: Rect2 = words.get_meta("area")
		if not area.grow(8).has_point(at): continue
		words.position.y = clampf(words.position.y + by, -float(words.get_meta("rest")), 0.0)
	_marks.queue_redraw()

## The places of the ring, the first at the top centre, as large as a finger or
## a pointer finds them.
func socket_rect(index: int) -> Rect2:
	return ELAllodsRuneBar.ring_rects(RING)[index].grow(4)

func rune_rect(index: int) -> Rect2:
	return Rect2(LIST.position + Vector2(0, index * LIST.size.y), LIST.size - Vector2(0, 3))

func deck_rect(slot: int) -> Rect2:
	var rect := view.cell_rect("deck", slot)
	return Rect2(rect.position - view._offset, rect.size)

## What lies under a point of the panel: ["rune", kind], ["deck", slot],
## ["socket", place of the ring], ["cards", 0], ["runes", 0] (their side) or
## ["", -1].
func hit(at: Vector2) -> Array:
	for index in kinds.size():
		if rune_rect(index).has_point(at): return ["rune", index]
	for slot in deck.size():
		if deck_rect(slot).grow(1).has_point(at): return ["deck", slot]
	for index in ELAllodsRunes.MOST:
		if socket_rect(index).has_point(at): return ["socket", index]
	if CARD.has_point(at): return ["cards", 0]
	return ["runes", 0] if LEFT_AREA.has_point(at) else ["", -1]

func draw_surface(target: Control) -> void:
	for piece: Dictionary in _pieces: target.draw_texture_rect_region(piece.texture, piece.rect, piece.source)
	_copy(target, _plain, Rect2(PLAIN_AREA.position, LEFT_AREA.size), LEFT_AREA.position)
	_copy(target, _plain, Rect2(PLAIN_AREA.position, Vector2(PLAIN_AREA.size.x, RIGHT_AREA.size.y)), RIGHT_AREA.position)
	var rest := RIGHT_AREA.size.x - PLAIN_AREA.size.x
	_copy(target, _plain, Rect2(PLAIN_AREA.end.x - rest, PLAIN_AREA.position.y, rest, RIGHT_AREA.size.y), Vector2(RIGHT_AREA.end.x - rest, RIGHT_AREA.position.y))
	for index in kinds.size(): _draw_kind(target, kinds[index], rune_rect(index), _hover == ["rune", index])
	var rune := lit_rune()
	for slot in deck.size():
		if deck[slot].is_empty(): continue
		var rect := deck_rect(slot)
		var icon := profile.card_icon(deck[slot])
		var fits := takes(slot) if rune.is_empty() else refusal(slot, rune).is_empty()
		if icon != null: target.draw_texture_rect(icon, rect, false, Color.WHITE if fits else Color(0.3, 0.3, 0.3))
		ELAllodsRuneBar.draw_runes(target, profile, placed[slot], rect, 0.0, Color.WHITE if fits else Color(0.6, 0.6, 0.6))
		if slot == shown_slot() or _hover == ["deck", slot]: _ring(target, rect)
## The runes of the chosen card around its picture, the empty places faint, and
## on the next of them the rune that is lit.
func _draw_ring() -> void:
	var chosen := shown_slot()
	if chosen < 0: return
	for words in _texts:
		# Where the text goes on.
		var area: Rect2 = words.get_meta("area")
		var middle := area.get_center().x
		for way: Array in [[words.position.y < -0.5, area.position.y - 2, -5.0], [words.position.y > 0.5 - float(words.get_meta("rest")), area.end.y + 2, 5.0]]:
			if way[0]: _marks.draw_colored_polygon(PackedVector2Array([Vector2(middle - 7, way[1]), Vector2(middle + 7, way[1]), Vector2(middle, way[1] + way[2])]), ELSecondInventoryView.TAN)
	var rune := lit_rune()
	var there := runes_on(chosen)
	var coming := not rune.is_empty() and refusal(chosen, rune).is_empty()
	var places := ELAllodsRuneBar.ring_rects(RING)
	for index in places.size():
		var place := places[index]
		if index < there.size():
			ELAllodsRuneBar.draw_glyph(_marks, profile, there[index], place.grow(2) if _hover == ["socket", index] else place, Color(1.25, 1.25, 1.25) if _hover == ["socket", index] else Color.WHITE, _sharp)
			continue
		var next := index == there.size() and coming
		_marks.draw_circle(place.get_center(), place.size.x * 0.44, Color(0.02, 0.02, 0.02, 0.5 if next else 0.28))
		_marks.draw_arc(place.get_center(), place.size.x * 0.44, 0.0, TAU, 32, Color(0.84, 0.73, 0.53, 0.9 if next and not waiting().is_empty() else 0.4), 1.0, true)
		if next: ELAllodsRuneBar.draw_glyph(_marks, profile, rune, place, Color(1, 1, 1, 0.6), _sharp)

## Part of an original panel, drawn at another place of this one.
func _copy(target: Control, pieces: Array[Dictionary], area: Rect2, to: Vector2) -> void:
	for piece: Dictionary in pieces:
		var part: Rect2 = piece.rect.intersection(area)
		if part.has_area(): target.draw_texture_rect_region(piece.texture, Rect2(part.position - area.position + to, part.size), Rect2(piece.source.position + part.position - piece.rect.position, part.size))

## A kind of rune: its stone, its name and how many of the hero's are free.
func _draw_kind(target: Control, rune: String, rect: Rect2, pointed: bool) -> void:
	var free := left(rune)
	var many := owned.count(rune)
	var tint := Color.WHITE if free > 0 else (Color(0.62, 0.62, 0.62) if many > 0 else Color(0.36, 0.36, 0.36))
	target.draw_rect(rect, Color(0.62, 0.42, 0.12, 0.45) if waiting() == rune else (Color(0.5, 0.4, 0.25, 0.3) if pointed else Color(0, 0, 0, 0.4)))
	if waiting() == rune: target.draw_rect(rect.grow(-0.5), ELSecondInventoryView.TAN, false, 1.0)
	var stone: Texture2D = profile.rune_stone(rune)
	if stone != null: target.draw_texture_rect(stone, Rect2(rect.position + Vector2(3, 2), Vector2(28, 28)), false, tint)
	var font := _crisp(view.hud.face_bold)
	# How many are free, and of how many.
	var rest := " / %d" % many if many > 0 else ""
	var count := str(free) if many > 0 else "–"
	var rest_wide := font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var wide := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + rest_wide
	var room := rect.size.x - wide - 54
	var px := 16
	var title := profile.rune_caption(rune)
	while px > 11 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room: px -= 1
	var line := rect.position.y + 21
	for part: Array in [[title, rect.position.x + 40, px, view.TAN], [count, rect.end.x - wide - 8, 16, view.WHITE], [rest, rect.end.x - rest_wide - 8, 13, view.TAN]]:
		target.draw_string(font, Vector2(part[1] + 1, line + 1), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[2], Color(0, 0, 0, 0.9))
		target.draw_string(font, Vector2(part[1], line), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[2], part[3] * tint)

func _ring(target: Control, rect: Rect2) -> void:
	if _look != null and _look.hover != null: target.draw_texture_rect(_look.hover, rect, false)

func _draw_cursor() -> void:
	var icon: Texture2D = profile.rune_stone(carried.code) if not carried.is_empty() else null
	if ELCursorDriver.carry(profile, icon) or icon == null: return
	_cursor.draw_texture_rect(icon, Rect2(_mouse - Vector2(20, 20), Vector2(40, 40)), false)

func tooltip_at(at: Vector2) -> String:
	if not carried.is_empty(): return ""
	var target := hit(at)
	if target[0] == "socket" and target[1] < runes_on(selected).size():
		return profile.rune_caption(runes_on(selected)[target[1]]) + "\n" + _t("Click to take it off.")
	if target[0] != "deck" or deck[target[1]].is_empty(): return ""
	var slot: int = target[1]
	var text := ELCombatTooltip.spell_text(profile, deck[slot])
	if not picked.is_empty():
		var why := refusal(slot, picked)
		return text + "\n" + (profile.rune_line(ELAllodsRunes.with(version(slot), picked)) if why.is_empty() else "%s: %s" % [profile.rune_caption(picked), _t(why)])
	if not placed[slot].is_empty(): return text + "\n" + profile.rune_line(placed[slot])
	return text if not takes(slot) else text + "\n" + _t("Can take a rune.")

# --- Input ----------------------------------------------------------------------

## `event` in the pixels of the panel: a click beside it stays without effect.
func surface_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		if not _press.is_empty() and _press[0] == "cards": scroll_text(event.relative.y, _press_at)
		if not _press.is_empty() and carried.is_empty() and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _mouse.distance_to(_press_at) > SLOP: _lift()
		var under := hit(_mouse)
		if under != _hover:
			_hover = under
			var why := refusal(under[1], waiting()) if under[0] == "deck" and not waiting().is_empty() and not deck[under[1]].is_empty() else ""
			if not why.is_empty(): _line("%s: %s" % [card_name(deck[under[1]]), _t(why)], true)
			elif not waiting().is_empty(): _line(_t("Click a lit card.") if carried.is_empty() else _idle(), false)
			refresh()
		if not carried.is_empty(): _cursor.queue_redraw()
		return
	if not event is InputEventMouseButton: return
	_mouse = event.position
	var target := hit(_mouse)
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if target[0] in ["cards", "socket"]: scroll_text(30.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -30.0, _mouse)
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_press = []
		if not carried.is_empty(): _back()
		elif not picked.is_empty(): pick(picked)
		elif target[0] == "deck": take_off(target[1])
		elif target[0] == "socket": take_off(selected, target[1])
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
		"rune":
			var rune := kinds[target[1]]
			if _double and selected >= 0 and left(rune) > 0:
				picked = ""
				put(selected, rune)
			else: pick(rune)
		"socket", "cards":
			if not picked.is_empty(): put(selected, picked)
			elif target[0] == "socket": take_off(selected, target[1])
		"deck":
			if not picked.is_empty() and not deck[target[1]].is_empty(): put(target[1], picked)
			else: select(target[1])

## Takes the pressed rune up: one from the list, one of the ring, or the last one
## of a card in the deck.
func _lift() -> void:
	var slot: int = _press[1] if _press[0] == "deck" else (selected if _press[0] == "socket" else -1)
	var code := ""
	if _press[0] == "rune":
		code = kinds[_press[1]]
		if left(code) <= 0:
			_press = []
			refuse(_t(NONE_LEFT))
			return
	elif slot >= 0 and not runes_on(slot).is_empty():
		if _press[0] == "deck": code = runes_on(slot).back()
		elif _press[1] < runes_on(slot).size(): code = runes_on(slot)[_press[1]]
	_press = []
	if code.is_empty(): return
	if slot >= 0: _dress(slot, ELAllodsRunes.without(placed[slot], code))
	picked = ""
	carried = {"code": code, "slot": slot}
	view._play(ELSecondInventory.SELECT)
	refresh()

func _back() -> void:
	if carried.slot >= 0: _dress(carried.slot, ELAllodsRunes.with(version(carried.slot), carried.code))
	carried = {}
	say("")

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
				_dress(held.slot, ELAllodsRunes.with(version(held.slot), held.code))
				refresh()
		_: _back()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_ESCAPE:
		if not carried.is_empty(): _back()
		elif not picked.is_empty(): pick(picked)
		else: close()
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
