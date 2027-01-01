class_name ELExpeditionDock
extends Control
## What the hero carries, always on the table: the relics and gear, every page
## of the spellbook in its own socket, and the reserve. When something must be
## done to a page (replaced, removed, exchanged, rewritten) the page is picked
## here, on the book itself.

signal page_picked(index: int, card: String)
signal reserve_picked(index: int, card: String)
signal gear_picked(kind: String, id: String)
## The pointer or the focus came to a relic or left it.
signal gear_pointed(kind: String, id: String, here: bool)
signal book_opened
## An offer was dropped on a socket: `area` is "page" or "reserve", `index` its
## page there, -1 for an empty socket.
signal dropped(cargo: String, area: String, index: int)

const SOCKET := 50.0
const GAP := 2.0

var profile: ELProfile
var russian := false
var compact := false
var _heads: Array = []

func _init() -> void: mouse_filter = Control.MOUSE_FILTER_STOP

func _text(en: String, ru: String) -> String: return ru if russian else en

## `state`: cards, capacity, reserve, reserve_slots, gear (rows of kind, id,
## title, icon, sign, badge, off), heading, caption, opening, open (a dictionary
## from socket to option; null leaves the book free to read), reserve_open,
## picked and picked_reserve (sockets), spells (whether the book can be opened).
func show_state(state: Dictionary) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_heads.clear()
	var shift := maxf(0.0, size.x - (1024.0 if compact else 1280.0))
	var cards: Array = state.get("cards", [])
	var top := 34.0
	_gear(state.get("gear", []), str(state.get("gear_heading", _text("Relics and gear", "Реликвии и снаряжение"))), Rect2(12 if compact else 16, top, 294 if compact else 314, 102))
	var left := (316.0 if compact else 344.0) + shift * 0.5
	var order := range(cards.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first := ELEncyclopaedia.cost(profile, cards[a])
		var second := ELEncyclopaedia.cost(profile, cards[b])
		if first != second: return (99 if first < 0 else first) < (99 if second < 0 else second)
		return str(cards[a]) < str(cards[b]) if cards[a] != cards[b] else a < b)
	var choosing: Variant = state.get("open")
	_heads.append([Vector2(left, 23), str(state.get("heading", "")), ELExpeditionLook.TITLE if choosing == null else Color("ffe2a0"), 17, true])
	if not str(state.get("caption", "")).is_empty(): _heads.append([Vector2(left + 622, 23), str(state.caption), ELExpeditionLook.MUTED, 14, false])
	var slots := maxi(int(state.get("capacity", 24)), cards.size())
	for slot in mini(slots, 24):
		var card := str(cards[order[slot]]) if slot < order.size() else ""
		var at := Vector2(left + (slot % 12) * (SOCKET + GAP), top + (slot / 12) * (SOCKET + GAP))
		var page := _page(card, at)
		if bool(state.get("receiving", false)) and slot <= cards.size(): page.receive = func(cargo: String): dropped.emit(cargo, "page", order[slot] if slot < order.size() else -1)
		if card.is_empty(): continue
		var index: int = order[slot]
		page.name = "Page_%d" % index
		page.chosen = int(state.get("picked", -1)) == index
		page.marked = card == str(state.get("opening", ""))
		page.marks = (state.get("marks", {}) as Dictionary).get(card, [])
		page.closed = choosing != null and not (choosing as Dictionary).has(index)
		page.inviting = choosing != null and not page.closed
		page.pressed.connect(func(): page_picked.emit(index, card))
	var reserve_slots := int(state.get("reserve_slots", 0))
	var stored: Array = state.get("reserve", [])
	var reserve_left := 950.0 + shift if compact else 990.0 + shift
	if reserve_slots > 0:
		_heads.append([Vector2(reserve_left, 23), _text("Reserve", "Запас"), ELExpeditionLook.TITLE, 15, true])
		var open_reserve: Variant = state.get("reserve_open")
		for slot in reserve_slots:
			var card := str(stored[slot]) if slot < stored.size() else ""
			var page := _page(card, Vector2(reserve_left, top + slot * (SOCKET + GAP)))
			if bool(state.get("receiving", false)): page.receive = func(cargo: String): dropped.emit(cargo, "reserve", slot if slot < stored.size() else -1)
			if card.is_empty(): continue
			page.name = "Reserve_%d" % slot
			page.chosen = int(state.get("picked_reserve", -1)) == slot
			page.closed = choosing != null and (open_reserve == null or not (open_reserve as Dictionary).has(slot))
			page.inviting = open_reserve != null and not page.closed and (open_reserve as Dictionary).has(slot)
			page.marked = card == str(state.get("opening", ""))
			page.marks = (state.get("marks", {}) as Dictionary).get(card, [])
			page.pressed.connect(func(): reserve_picked.emit(slot, card))
	if bool(state.get("spells", true)):
		var button := Opener.new()
		button.name = "OpenBook"
		button.caption = _text("Open the deck", "Открыть колоду") if not compact else _text("Deck", "Колода")
		button.accessibility_name = button.caption
		button.pressed.connect(func(): book_opened.emit())
		add_child(button)
		if compact:
			button.size = Vector2(96, 30)
			button.position = Vector2(left + 526, 1)
		else:
			button.size = Vector2(size.x - 16 - (reserve_left + 74), 102)
			button.position = Vector2(reserve_left + 74, top)
	var note := str(state.get("note", ""))
	if not note.is_empty() and not compact:
		var words := ELExpeditionLook.label(note, 14, ELExpeditionLook.MUTED)
		words.position = Vector2(reserve_left, top)
		words.size = Vector2(size.x - 16 - reserve_left, 100)
		add_child(words)
	queue_redraw()

## Marks the cards that `test` is true of and dims the others; an empty one ends it.
func light(test: Callable) -> void:
	for child: Node in get_children():
		var page := child as Page
		if page == null or page.card.is_empty(): continue
		page.reached = int(bool(test.call(page.card))) if test.is_valid() else -1
		page.queue_redraw()

func _page(card: String, at: Vector2) -> Page:
	var page := Page.new()
	page.profile = profile
	page.card = card
	page.position = at
	page.size = Vector2(SOCKET, SOCKET)
	page.disabled = card.is_empty()
	page.focus_mode = Control.FOCUS_NONE if card.is_empty() else Control.FOCUS_ALL
	if not card.is_empty():
		page.accessibility_name = ELEncyclopaedia.name(profile, card)
		page.tooltip_text = page.accessibility_name
	add_child(page)
	return page

func _gear(rows: Array, heading: String, area: Rect2) -> void:
	_heads.append([Vector2(area.position.x, 23), heading, ELExpeditionLook.TITLE, 15, true])
	# Twelve sockets as a rule; a long expedition's relics close up instead of leaving.
	var columns := maxi(6, ceili(rows.size() / 2.0))
	var pitch := area.size.x / columns
	var side := minf(SOCKET, pitch - 2.0)
	for index in columns * 2:
		var gear := Gear.new()
		gear.position = area.position + Vector2((index % columns) * pitch, (index / columns) * (SOCKET + GAP))
		gear.size = Vector2(side, side)
		add_child(gear)
		if index >= rows.size():
			gear.disabled = true
			gear.focus_mode = Control.FOCUS_NONE
			gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		var row: Dictionary = rows[index]
		gear.row = row
		gear.name = "Gear_%s_%s" % [row.kind, row.id]
		gear.tooltip_text = str(row.title)
		gear.accessibility_name = str(row.title)
		gear.pressed.connect(func(): gear_picked.emit(str(row.kind), str(row.id)))
		for event: Signal in [gear.mouse_entered, gear.focus_entered]: event.connect(func(): gear_pointed.emit(str(row.kind), str(row.id), true))
		for event: Signal in [gear.mouse_exited, gear.focus_exited]: event.connect(func(): gear_pointed.emit(str(row.kind), str(row.id), false))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0f0d0aeb"))
	draw_line(Vector2.ZERO, Vector2(size.x, 0), Color("8a6d3f"), 2.0)
	draw_line(Vector2(0, 3), Vector2(size.x, 3), Color("3a2d1b"), 1.0)
	for head: Array in _heads:
		var font := ELExpeditionLook.serif() if head[4] else get_theme_font("font", "Label")
		var at: Vector2 = head[0]
		if not head[4]: at.x -= font.get_string_size(head[1], HORIZONTAL_ALIGNMENT_LEFT, -1, head[3]).x + (104.0 if compact else 0.0)
		draw_string(font, at, head[1], HORIZONTAL_ALIGNMENT_LEFT, -1, head[3], head[2])

## The way into the whole book.
class Opener extends Button:
	var caption := ""

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _ready() -> void:
		for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: event.connect(queue_redraw)

	func _draw() -> void:
		var lit := is_hovered() or has_focus(true)
		draw_style_box(ELExpeditionLook.plate(Color("2b2115") if not lit else Color("463419"), Color("8a6d3f") if not lit else ELExpeditionLook.GOLD, 0.0, 1 if not lit else 2, 4), Rect2(Vector2.ZERO, size))
		var points := 17 if size.y > 60.0 else 14
		var font := ELExpeditionLook.serif()
		var wide := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var ink := ELExpeditionLook.TITLE if not lit else Color("ffe9bd")
		if size.y > 60.0:
			ELExpeditionLook.draw_icon(self, "book", Vector2(size.x * 0.5, size.y * 0.37), 30.0)
			draw_string(font, Vector2((size.x - wide) * 0.5, size.y - 17), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points, ink)
		else: draw_string(font, Vector2((size.x - wide) * 0.5, size.y * 0.5 + 5), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points, ink)

## One page in its socket.
class Page extends Button:
	var profile: ELProfile
	var card := ""
	var chosen := false
	var closed := false
	var inviting := false
	var marked := false
	## Gems along the foot: what the run has added to this spell.
	var marks: Array = []
	## How many copies one picture stands for.
	var count := 1
	## Whether the item under the pointer works on this card: 1, 0, or -1 for no item.
	var reached := -1
	## Takes an offer dropped here, where the book may take one.
	var receive := Callable()

	func _can_drop_data(_at: Vector2, data: Variant) -> bool: return receive.is_valid() and data is Dictionary and data.has("expedition_offer")

	func _drop_data(_at: Vector2, data: Variant) -> void: receive.call_deferred(str(data.expedition_offer))

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _ready() -> void:
		for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: event.connect(queue_redraw)

	func _draw() -> void:
		var frame := Rect2(Vector2.ZERO, size)
		draw_rect(frame, Color("000000b0"))
		if card.is_empty():
			draw_rect(frame.grow(-1), Color("3a3022"), false, 1.0)
			draw_rect(frame.grow(-4), Color("221c14"), false, 1.0)
			return
		var icon := profile.card_icon(card) as AtlasTexture
		var shade := Color(0.32, 0.30, 0.28) if closed else Color.WHITE
		if icon != null and icon.atlas != null: draw_texture_rect(icon, frame.grow(-2), false, shade)
		else: draw_rect(frame.grow(-2), ELExpeditionLook.FACTION.get(str(profile.table("CombatSpells").get(card, {}).get("Color", "White")), Color.GRAY).darkened(0.5))
		draw_rect(frame.grow(-1), Color("5c4c36") if not inviting else Color("e0b667"), false, 1.0 if not inviting else 2.0)
		if not closed: ELExpeditionLook.draw_cost(self, profile, card, Vector2(11, 11), 8.5)
		if count > 1:
			var text := "×%d" % count
			var wide := get_theme_font("font", "Label").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_rect(Rect2(size.x - wide - 8, size.y - 20, wide + 6, 18), Color("000000d8"))
			draw_string(get_theme_font("font", "Label"), Vector2(size.x - wide - 5, size.y - 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fff0c8"))
		if marked: draw_colored_polygon(PackedVector2Array([Vector2(size.x - 10, 3), Vector2(size.x - 3, 10), Vector2(size.x - 10, 17), Vector2(size.x - 17, 10)]), ELExpeditionLook.GOOD)
		for index in marks.size():
			var gem := Vector2(9 + index * 11, size.y - 9)
			for part: Array in [[6.5, Color.BLACK], [4.5, marks[index]]]:
				draw_colored_polygon(PackedVector2Array([gem - Vector2(0, part[0]), gem + Vector2(part[0], 0), gem + Vector2(0, part[0]), gem - Vector2(part[0], 0)]), part[1])
		if reached == 0: draw_rect(frame.grow(-1), Color(0.03, 0.025, 0.02, 0.6))
		elif reached == 1: ELExpeditionLook.draw_reached(self, frame)
		if (is_hovered() or has_focus(true)) and not closed: draw_rect(frame.grow(1), Color("fff4d6"), false, 2.0)
		if chosen: draw_rect(frame.grow(1), Color("ffcf6b"), false, 3.0)

## A relic, a legacy, an artifact, the school or a guardian's power.
class Gear extends Button:
	var row := {}

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _ready() -> void:
		for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: event.connect(queue_redraw)

	func _draw() -> void:
		var frame := Rect2(Vector2.ZERO, size)
		draw_rect(frame, Color("000000a8"))
		if row.is_empty():
			draw_rect(frame.grow(-1), Color("2c251b"), false, 1.0)
			return
		var icon := row.get("icon") as Texture2D
		var off := bool(row.get("off", false))
		if icon != null: draw_texture_rect(icon, frame.grow(-2), false, Color(0.42, 0.4, 0.38) if off else Color.WHITE)
		else: ELExpeditionLook.draw_icon(self, str(row.get("sign", "book")), size * 0.5, size.x * 0.42)
		var ink: Color = row.get("ink", ELExpeditionLook.LINE)
		draw_rect(frame.grow(-1), Color(ink, 0.8), false, 1.5)
		var badge := str(row.get("badge", ""))
		if not badge.is_empty():
			var font := get_theme_font("font", "Label")
			var wide := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_rect(Rect2(size.x - wide - 6, size.y - 16, wide + 5, 15), Color("000000d0"))
			draw_string(font, Vector2(size.x - wide - 3, size.y - 4), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("9de2d8"))
		if is_hovered() or has_focus(true): draw_rect(frame.grow(1), Color("fff4d6"), false, 2.0)
