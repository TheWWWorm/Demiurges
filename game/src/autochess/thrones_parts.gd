class_name ELThronesParts
extends RefCounted
## The pieces of the Four Thrones interface, made of those of Autochess: the
## same plates, stars, rings and colours round a war on the map.

const H := preload("res://src/autochess/hud.gd")
const R := preload("res://src/autochess/thrones_rules.gd")
## Pictures of the start gifts: cards of the original game that fit them.
const BOON_ICONS := {"levies": "PRGD", "vanguard": "MDNS", "firstborn": "UNSM", "companion": "PLSL", "treasury": "MNDW", "masons": "DOMN",
	"traders": "OEXC", "halls": "GSWR", "plunder": "LSST", "horde": "FRGS", "fury": "IMML", "wings": "AVSC", "storms": "CLIG", "tailwind": "TWST",
	"roots": "LSHE", "regrowth": "CANV", "sages": "ENLH", "plating": "STSK", "rams": "SGHT", "salvage": "JRRG"}
const STORM_ICON := "LGST"
const MEND_ICON := "REPR"
const INK := Color(0.045, 0.06, 0.065, 0.88)
const GOOD := Color("62c46e")
const FAIR := Color("dfb445")
const POOR := Color("d8574b")

static func health_color(share: float) -> Color:
	return GOOD if share > 0.6 else FAIR if share > 0.3 else POOR

static func bar(canvas: CanvasItem, rect: Rect2, share: float, color: Color) -> void:
	canvas.draw_rect(rect.grow(1), Color(0.03, 0.035, 0.035, 0.85))
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(share, 0.0, 1.0), rect.size.y)), color)
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(share, 0.0, 1.0), minf(1.0, rect.size.y))), color.lightened(0.35))

## A card's square picture cut to a disc, without the dark frame printed round it.
static func round_picture(canvas: CanvasItem, picture: Texture2D, at: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	var places := PackedVector2Array()
	for n in 48:
		var out := Vector2.from_angle(TAU * n / 48.0)
		points.append(at + out * radius)
		places.append(Vector2(0.5, 0.5) + out * 0.46)
	canvas.draw_colored_polygon(points, tint, places, picture)

static func panel(canvas: CanvasItem, size: Vector2, edge: Color, accented := false, surface := INK) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, size), surface)
	canvas.draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), edge, false, 2.0 if accented else 1.0)
	canvas.draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), Color(edge, 0.35), false, 1.0)

static func bare(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for event in [button.mouse_entered, button.mouse_exited, button.button_down, button.button_up]: event.connect(button.queue_redraw)

static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

## A gold coin.
static func coin(canvas: CanvasItem, at: Vector2, radius: float, able := true, clear := 1.0) -> void:
	var gold := Color(ELAutochessHud.COIN if able else Color("8d8158"), clear)
	canvas.draw_circle(at, radius + 1.2, Color(0.08, 0.06, 0.02, 0.9 * clear))
	canvas.draw_circle(at, radius, gold.darkened(0.3))
	canvas.draw_circle(at - Vector2(0, radius * 0.08), radius * 0.86, gold)
	canvas.draw_arc(at, radius * 0.56, 0, TAU, 24, gold.darkened(0.38), maxf(1.0, radius * 0.16), true)
	canvas.draw_arc(at, radius * 0.74, PI * 1.05, PI * 1.5, 12, gold.lightened(0.65), maxf(1.0, radius * 0.15), true)

## The coin before a price.
class Coin extends Control:
	var able := true:
		set(value):
			able = value
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(15, 15)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void: ELThronesParts.coin(self, size * 0.5, 6.4, able)


## What the player owns. Gold that comes in shows as a number that drops into the
## coin; the sum counts up and jumps. What comes close together is added up, and
## the steady income shows smaller.
class Purse extends Control:
	const SHOWS := 0.95
	## The least time between two numbers.
	const APART := 0.45
	var _owned := 0.0
	var _seen := 0.0
	var _started := false
	var _jump := 0.0
	var _due := 0.0
	var _due_small := 0.0
	var _wait := 0.0
	## Numbers on their way: [text, age, small, amount].
	var coming: Array[Array] = []
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(92, 47)
	func clear() -> void:
		_started = false
		_due = 0.0
		_due_small = 0.0
		_jump = 0.0
		coming.clear()
	func own(value: float) -> void:
		_owned = value
		if not _started or value < _seen: _seen = value
		_started = true
	func gain(amount: float, small := false) -> void:
		if small: _due_small += amount
		else: _due += amount
	func _process(delta: float) -> void:
		_wait -= delta
		if _wait <= 0.0 and (_due >= 1.0 or _due_small >= 1.0):
			var small := _due < 1.0
			var whole := floori(_due_small if small else _due)
			coming.append(["+%d" % whole, 0.0, small, whole])
			if small: _due_small -= whole
			else: _due -= whole
			_wait = APART
		for number in coming:
			var before := float(number[1])
			number[1] = before + delta
			if before < SHOWS * 0.8 and float(number[1]) >= SHOWS * 0.8: _jump = maxf(_jump, 0.45 if number[2] else 1.0)
		coming = coming.filter(func(n: Array) -> bool: return float(n[1]) < SHOWS)
		_jump = maxf(0.0, _jump - delta * 3.2)
		# What has not reached the coin is not counted yet.
		var counted := _owned - _due
		for number in coming:
			if not number[2] and float(number[1]) < SHOWS * 0.8: counted -= float(number[3])
		if counted > _seen: _seen = minf(counted, _seen + maxf(delta * 12.0, (counted - _seen) * minf(1.0, delta * 9.0)))
		queue_redraw()
	func _draw() -> void:
		var font := ELAutochessHud.serif()
		var text := str(floori(_seen + 0.001))
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
		var grow := 1.0 + 0.2 * sin(_jump * PI * 0.5) * _jump
		draw_set_transform(Vector2(size.x * 0.5, 17), 0.0, Vector2.ONE * grow)
		var left := -(wide + 24.0) * 0.5
		ELThronesParts.coin(self, Vector2(left + 9, 0), 9.0)
		if _jump > 0.0: draw_arc(Vector2(left + 9, 0), 10.0 + 9.0 * (1.0 - _jump), 0, TAU, 32, Color(1.0, 0.92, 0.55, _jump * 0.8), 2.0, true)
		ELAutochessHud.centered(self, font, text, Vector2(left + 24 + wide * 0.5, 8), 25, ELAutochessHud.COIN.lerp(Color("fff6cf"), _jump), 5)
		var plain := get_theme_default_font()
		for number in coming:
			# It springs up below, rests, and drops into the coin.
			var age := float(number[1]) / SHOWS
			var tall := 13 if number[2] else 17
			var spring := 1.0 + 0.5 * maxf(0.0, 1.0 - age * 6.0) if not number[2] else 1.0
			var going := clampf((age - 0.5) / 0.5, 0.0, 1.0)
			going *= going
			draw_set_transform(Vector2(size.x * 0.5, 40).lerp(Vector2(size.x * 0.5 + left + 9, 20), going), 0.0, Vector2.ONE * spring * (1.0 - 0.45 * going))
			var ink := Color("e9cf7c") if number[2] else Color("ffe56b")
			ink.a = minf(1.0, age * 10.0) * (1.0 - going * going)
			var spread := plain.get_string_size(String(number[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
			draw_string_outline(plain, Vector2(-spread * 0.5, 5), String(number[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 5, Color(0.1, 0.07, 0.0, ink.a))
			draw_string(plain, Vector2(-spread * 0.5, 5), String(number[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, tall, ink)
		draw_set_transform(Vector2.ZERO)


## A heart of ether: a small drop in a ring.
static func draw_heart(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	canvas.draw_circle(at, radius, Color(0.03, 0.04, 0.05, 0.9))
	canvas.draw_arc(at, radius, 0, TAU, 24, color, 1.5, true)
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius * 0.66), at + Vector2(radius * 0.5, 0.1 * radius), at + Vector2(0, radius * 0.66), at + Vector2(-radius * 0.5, 0.1 * radius)]), color.lightened(0.25))


## One of the four players: whose it is, how the castle stands, how strong its
## army is. Clicking looks there; the round mark aims the middle army.
class Standing extends Button:
	signal aimed
	var war: ELThronesWar
	var index := 0
	var me := 0
	var title := ""
	var picture: Texture2D
	var aim: Button
	func _init() -> void:
		custom_minimum_size = Vector2(246, 46)
		ELThronesParts.bare(self)
		aim = Button.new()
		ELThronesParts.bare(aim)
		aim.position = Vector2(212, 8)
		aim.size = Vector2(30, 30)
		aim.draw.connect(_draw_aim)
		aim.pressed.connect(func() -> void: aimed.emit())
		add_child(aim)
	func _draw_aim() -> void:
		var chosen := war != null and war.players[me].goal == index
		var ink := ELAutochessHud.GOLD if chosen else ELAutochessHud.PAPER if aim.is_hovered() else Color(ELAutochessHud.MUTED, 0.6)
		var at := Vector2(15, 15)
		if chosen: aim.draw_circle(at, 13, Color(0.35, 0.26, 0.08, 0.9))
		aim.draw_arc(at, 9, 0, TAU, 32, ink, 2.0, true)
		for turn in 4:
			var out := Vector2.from_angle(turn * PI * 0.5)
			aim.draw_line(at + out * 5, at + out * 13, ink, 2.0, true)
		if chosen: aim.draw_circle(at, 2.5, ink)
	func _draw() -> void:
		if war == null: return
		var p := war.players[index]
		var tint := ELThronesView.tint_of(war, index)
		var font := get_theme_default_font()
		var ink := 1.0 if p.alive else 0.45
		ELThronesParts.panel(self, size, tint if p.alive else Color("4a4d4a"), index == me, Color(0.075, 0.095, 0.1, 0.9) if is_hovered() else ELThronesParts.INK)
		draw_rect(Rect2(3, 3, 4, size.y - 6), Color(tint, ink))
		if picture != null:
			var shape := picture.get_size()
			var cut := Rect2(shape.x * 0.14, 0, shape.x * 0.72, shape.y)
			draw_texture_rect_region(picture, Rect2(10, 5, 38, 36), cut, Color(ink, ink, ink))
			draw_rect(Rect2(10, 5, 38, 36), Color(tint, 0.6 * ink), false, 1.0)
		var wide := 156.0
		draw_string_outline(font, Vector2(56, 19), title, HORIZONTAL_ALIGNMENT_LEFT, wide - 40, 15, 4, Color("161616"))
		draw_string(font, Vector2(56, 19), title, HORIZONTAL_ALIGNMENT_LEFT, wide - 40, 15, Color(ELAutochessHud.PAPER, ink))
		if not p.alive: return
		var castle := war.battle.unit(p.castle)
		var share := castle.hp / maxf(1.0, castle.max_hp) if castle != null else 0.0
		ELThronesParts.bar(self, Rect2(56, 27, 150, 7), share, ELThronesParts.health_color(share))
		var standing := "%d" % roundi(war.strength(index))
		var x := 206.0 - font.get_string_size(standing, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string_outline(font, Vector2(x, 19), standing, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color("161616"))
		draw_string(font, Vector2(x, 19), standing, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ELAutochessHud.GOLD)
		for barracks in R.BARRACKS:
			var stands := p.houses[barracks].id >= 0
			draw_rect(Rect2(56 + barracks * 11, 38, 9, 4), tint if stands else Color("55504a"), stands, -1.0 if stands else 1.0)
		if war.heart == index: ELThronesParts.draw_heart(self, Vector2(198, 43), 7, tint)


## One place of a barracks: the creature every wave brings from it.
class Place extends Button:
	var portrait: Texture2D
	var item: Texture2D
	var item_accent := Color.WHITE
	var line := -1
	var rank := 0
	var copies := 0
	## "" a creature or nothing, "price" a place to buy.
	var price := -1
	var glow := Color(0, 0, 0, 0)
	func _init() -> void:
		size = Vector2(45, 54)
		ELThronesParts.bare(self)
	func _process(_delta: float) -> void:
		if glow.a > 0.0: queue_redraw()
	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(0, 0, 45, 45)
		var accent := ELAutochessHud.line_accent(line) if line >= 0 else Color("5b6058")
		draw_rect(box, Color(0.03, 0.04, 0.045, 0.9))
		if line >= 0:
			if portrait != null: draw_texture_rect(portrait, box.grow(-1), false)
			draw_rect(box.grow(-0.5), accent, false, 2.0 if is_hovered() else 1.0)
			for n in rank + 1: ELAutochessHud.draw_star(self, Vector2(22.5 + (n - rank * 0.5) * 11.0, 47), 5.5, accent)
			var forms: Array = R.FORM_COPIES
			var text := "%d/%d" % [copies, int(forms[rank + 1])] if rank < 2 else "+%d%%" % roundi((R.strength_of(copies) - 1.0) * 100.0) if copies > int(forms[2]) + 1 else ""
			draw_string_outline(font, Vector2(3, 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color("161616"))
			draw_string(font, Vector2(3, 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ELAutochessHud.PAPER)
			if item != null:
				draw_circle(Vector2(37, 36), 9, Color(0.03, 0.04, 0.05))
				draw_texture_rect(item, Rect2(29, 28, 16, 16), false)
				draw_arc(Vector2(37, 36), 8.5, 0, TAU, 24, item_accent, 1.5, true)
		else:
			draw_rect(box.grow(-0.5), Color(accent, 0.9 if is_hovered() else 0.5), false, 1.0)
			if price >= 0:
				var ink := ELAutochessHud.GOLD if not disabled else ELAutochessHud.MUTED
				draw_line(Vector2(22.5, 9), Vector2(22.5, 23), ink, 2.0)
				draw_line(Vector2(15.5, 16), Vector2(29.5, 16), ink, 2.0)
				ELAutochessHud.centered(self, font, str(price), Vector2(22.5, 39), 12, ink, 3)
		if glow.a > 0.0: draw_rect(box.grow(1.5), Color(glow, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.007)), false, 3.0)


## A hero: portrait, level, health or rest, and the three roads to ride.
class HeroPlate extends Control:
	signal sent(barracks: int)
	signal looked
	var war: ELThronesWar
	var me := 0
	var which := 0
	var picture: Texture2D
	var title := ""
	var state := ""
	var roads: Array[Button] = []
	var ability := ""
	func _init() -> void:
		custom_minimum_size = Vector2(246, 78)
		mouse_filter = Control.MOUSE_FILTER_STOP
		for n in R.BARRACKS:
			var road := Button.new()
			ELThronesParts.bare(road)
			road.position = Vector2(137 + n * 35, 40)
			road.size = Vector2(32, 31)
			road.draw.connect(_draw_road.bind(road, n))
			road.pressed.connect(func() -> void: sent.emit(n))
			add_child(road)
			roads.append(road)
	func hero() -> ELThronesWar.Hero:
		return war.players[me].heroes[which]
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			looked.emit()
			accept_event()
	func _draw_road(road: Button, n: int) -> void:
		var h := hero()
		var on := h.id >= 0 and h.barracks == n
		var ink := Color("19211e") if on else ELAutochessHud.PAPER if not road.disabled else Color(ELAutochessHud.MUTED, 0.45)
		road.draw_rect(Rect2(0, 0, 32, 31), ELAutochessHud.GOLD if on else Color("344248") if road.is_hovered() and not road.disabled else Color("182321"))
		road.draw_rect(Rect2(0.5, 0.5, 31, 30), ELAutochessHud.GOLD if on or road.is_hovered() and not road.disabled else Color("5d655c"), false, 1.0)
		var along: Vector2 = [Vector2(-0.94, -0.34), Vector2(0, -1), Vector2(0.94, -0.34)][n]
		var at := Vector2(16, 15.5)
		road.draw_line(at - along * 9, at + along * 3, ink, 3.0, true)
		var side := along.orthogonal()
		road.draw_colored_polygon(PackedVector2Array([at + along * 11, at + along * 2 + side * 6, at + along * 2 - side * 6]), ink)
	func _draw() -> void:
		if war == null: return
		var h := hero()
		var tint := ELThronesView.tint_of(war, me)
		ELThronesParts.panel(self, size, Color(tint, 0.8))
		var out := h.id >= 0
		var dim := 1.0 if out or h.rest <= 0.0 else 0.5
		if picture != null:
			var shape := picture.get_size()
			draw_texture_rect_region(picture, Rect2(8, 8, 62, 62), Rect2(shape.x * 0.14, 0, shape.x * 0.72, shape.y), Color(dim, dim, dim))
		draw_rect(Rect2(8, 8, 62, 62), Color(tint, 0.8), false, 1.0)
		var font := get_theme_default_font()
		if h.rest > 0.0 and not out: ELAutochessHud.centered(self, ELAutochessHud.serif(), "%d" % ceili(h.rest), Vector2(39, 48), 26, ELAutochessHud.PAPER, 6)
		draw_circle(Vector2(66, 66), 11, Color("15191a"))
		draw_arc(Vector2(66, 66), 11, 0, TAU, 32, Color("50585a"), 2.0, true)
		var learned := 1.0 if h.level >= R.HERO_LEVELS else h.xp / maxf(1.0, R.HERO_XP * h.level)
		if learned > 0.0: draw_arc(Vector2(66, 66), 11, -PI / 2, -PI / 2 + TAU * learned, 32, ELAutochessHud.GOLD, 2.0, true)
		ELAutochessHud.centered(self, font, str(h.level), Vector2(66, 71), 14, ELAutochessHud.PAPER)
		draw_string_outline(font, Vector2(82, 20), title, HORIZONTAL_ALIGNMENT_LEFT, 158, 15, 4, Color("161616"))
		draw_string(font, Vector2(82, 20), title, HORIZONTAL_ALIGNMENT_LEFT, 158, 15, tint.lightened(0.25))
		var u := war.battle.unit(h.id) if out else null
		if u != null: ELThronesParts.bar(self, Rect2(82, 28, 156, 6), u.hp / maxf(1.0, u.max_hp), ELThronesParts.health_color(u.hp / maxf(1.0, u.max_hp)))
		draw_string_outline(font, Vector2(82, 59), state, HORIZONTAL_ALIGNMENT_LEFT, 54, 12, 4, Color("161616"))
		draw_string(font, Vector2(82, 59), state, HORIZONTAL_ALIGNMENT_LEFT, 54, 12, ELAutochessHud.MUTED)


## A spell of the castle in a ring, with the castle's mana round it.
class Spell extends Button:
	var picture: Texture2D
	var key := ""
	var armed := false
	var mana := 0
	var most := 2
	var coming := 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(62, 62)
		ELThronesParts.bare(self)
	func _process(_delta: float) -> void:
		if armed: queue_redraw()
	func _draw() -> void:
		var at := Vector2(31, 31)
		var able := mana > 0
		draw_circle(at + Vector2(0, 2), 27, Color(0, 0, 0, 0.4))
		draw_circle(at, 27, Color("10161a"))
		if picture != null: ELThronesParts.round_picture(self, picture, at, 24.0, Color.WHITE if able else Color(0.45, 0.45, 0.5))
		var ring := ELAutochessHud.GOLD if armed else ELAutochessHud.ETHER if able else Color("57605f")
		if armed: ring.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.008)
		draw_arc(at, 25, 0, TAU, 48, Color("15110b"), 5.0, true)
		draw_arc(at, 25, 0, TAU, 48, ring.lightened(0.25) if is_hovered() and able else ring, 3.0 if armed else 2.0, true)
		if mana < most: draw_arc(at, 29, -PI / 2, -PI / 2 + TAU * clampf(coming, 0.0, 1.0), 48, Color(ELAutochessHud.ETHER, 0.8), 2.0, true)
		for n in most:
			var spot := Vector2(31 + (n - (most - 1) * 0.5) * 12.0, 57)
			draw_circle(spot, 5, Color("12181b"))
			draw_circle(spot, 3.6, ELAutochessHud.ETHER if n < mana else Color("3b4649"))
		ELAutochessHud.centered(self, get_theme_default_font(), key, Vector2(52, 16), 13, ELAutochessHud.PAPER, 4)


## The island from above with everyone on it; a click or a drag looks there.
class SmallMap extends Control:
	signal pointed(at: Vector2)
	const REACH := 112.0
	var war: ELThronesWar
	var me := 0
	var picture: Texture2D
	## The corners of what the camera sees, as places of the picture.
	var view := PackedVector2Array()
	## Own buildings under attack: place -> seconds left.
	var alarms := {}
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
	## Quarter turns of the field in the picture (ELThronesLand).
	var quarter := 0
	func spot(x: float, y: float) -> Vector2:
		return seen(ELThronesLand.spun(Vector2(x, y), quarter))
	func seen(at: Vector2) -> Vector2:
		return (at / REACH * 0.5 + Vector2(0.5, 0.5)) * size
	func _gui_input(event: InputEvent) -> void:
		var held: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		if held or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pointed.emit((event.position / size - Vector2(0.5, 0.5)) * 2.0 * REACH)
			accept_event()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0b1215"))
		if picture != null: draw_texture_rect(picture, Rect2(Vector2.ZERO, size), false, Color(0.86, 0.86, 0.86))
		if war == null: return
		var middle := spot(0, 0)
		var heart := ELThronesView.tint_of(war, war.heart) if war.heart >= 0 else Color(1, 1, 1, 0.6)
		draw_arc(middle, 7, 0, TAU, 32, Color(0, 0, 0, 0.7), 4.0, true)
		draw_arc(middle, 7, 0, TAU, 32, heart, 2.0, true)
		for u: ELAutochessBattle.Fighter in war.battle.units:
			if u.dead: continue
			var at := spot(u.x, u.y)
			var tint := ELThronesView.tint_of(war, u.team)
			if u.building:
				var half := 5.0 if u.code == "castle" else 3.4 if u.code == "barracks" else 2.2
				draw_rect(Rect2(at - Vector2.ONE * (half + 1), Vector2.ONE * (half + 1) * 2), Color(0, 0, 0, 0.75))
				draw_rect(Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2), tint)
			elif R.HEROES.has(u.code):
				draw_circle(at, 4.6, Color(0, 0, 0, 0.85))
				draw_circle(at, 3.4, tint.lightened(0.35))
				draw_arc(at, 4.6, 0, TAU, 16, Color.WHITE, 1.0, true)
			else:
				draw_rect(Rect2(at - Vector2(1.7, 1.7), Vector2(3.4, 3.4)), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(at - Vector2(1.1, 1.1), Vector2(2.2, 2.2)), tint)
		for place: Vector2 in alarms:
			var beat := fmod(float(alarms[place]), 0.8) / 0.8
			draw_arc(spot(place.x, place.y), 6 + 12 * (1.0 - beat), 0, TAU, 24, Color(1.0, 0.35, 0.25, beat), 2.0, true)
		if view.size() == 4:
			var outline := PackedVector2Array()
			for corner in view: outline.append(seen(corner))
			outline.append(outline[0])
			draw_polyline(outline, Color(1, 1, 1, 0.85), 1.5, true)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("716348"), false, 2.0)


## A place of the reserve, as in Autochess: who was bought and waits for a barracks.
class WarReserve extends ELAutochessHud.Reserve:
	var copies: Label
	var line := -1
	var key := ""
	func _init() -> void:
		super()
		custom_minimum_size = Vector2(98, 118)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		copies = ELAutochessHud.label(self, "", 13, ELAutochessHud.PAPER)
		copies.position = Vector2(5, 14)
		ELAutochessHud.outline(copies, 4)
	## The waiting are drawn on every third frame, in turn: eight live figures
	## beside a whole war cost too much.
	func _process(_delta: float) -> void:
		if figure.code.is_empty() or not is_instance_valid(figure.view) or figure._framed < 24 or not is_visible_in_tree(): return
		figure.view.render_target_update_mode = SubViewport.UPDATE_ONCE if (Engine.get_process_frames() + get_index()) % 3 == 0 else SubViewport.UPDATE_DISABLED
	func show_place(data: ELProfile, place: ELThronesWar.Place, rank: int, chosen: bool, asking: bool) -> void:
		line = place.line if place != null else -1
		var fresh := "%d|%d|%d|%s|%s|%s" % [line, rank, place.copies if place != null else 0, place.item if place != null else "", chosen, asking]
		if fresh == key: return
		key = fresh
		var entry := {} if place == null else {"code": ELAutochessRules.form(line, rank), "rank": rank, "family": line, "item": place.item}
		show_entry(data, entry, chosen, asking)
		copies.text = "" if place == null or ELAutochessRules.is_wall(line) else "%d/%d" % [place.copies, int(R.FORM_COPIES[rank + 1])] if rank < 2 else "×%d" % place.copies if place.copies > int(R.FORM_COPIES[2]) else ""


## An offer of the shop: the form its purchase would make for the chosen
## barracks.
class WarOffer extends ELAutochessHud.Offer:
	var key := ""
	var coin := Coin.new()
	func _init() -> void:
		super()
		price.get_parent().add_child(coin)
		price.get_parent().move_child(coin, 0)
		lock.hide()
		title.hide()
		custom_minimum_size = Vector2(96, 150)
		owned.add_theme_font_size_override("font_size", 13)
		owned.clip_text = true
		owned.custom_minimum_size.y = 19
	func show_line(data: ELProfile, war: ELThronesWar, me: int, slot: int, barracks: int, texts: Callable) -> void:
		profile = data
		var p := war.players[me]
		var wanted := p.shop[slot] if slot < p.shop.size() else -1
		visible = wanted >= 0
		if wanted < 0:
			line = -1
			return
		var wall := ELAutochessRules.is_wall(wanted)
		var copies_now := 0
		# Whoever of this line waits is joined at once; else the furthest of those
		# in the barracks, to whom the new one can be given.
		for place: ELThronesWar.Place in p.reserve:
			if place != null and place.line == wanted: copies_now = maxi(copies_now, place.copies)
		if copies_now == 0:
			for other: ELThronesWar.House in p.houses:
				for place: ELThronesWar.Place in other.places:
					if place.line == wanted: copies_now = maxi(copies_now, place.copies)
		var was := R.rank_of(copies_now) if copies_now > 0 else -1
		rank = clampi(int(war.time / 300.0), 0, 2) if wall else R.rank_of(war.copies_after(me, barracks, copies_now))
		line = wanted
		var evolves := not wall and was >= 0 and rank > was
		var price_now := war.recruit_price(me, line)
		disabled = p.gold < price_now or not p.alive
		var fresh := "%d|%d|%d|%s|%d|%d" % [line, rank, copies_now, disabled, price_now, roundi(size.x)]
		if fresh == key: return
		key = fresh
		var code := ELAutochessRules.form(line, rank)
		figure.show_code(profile, code)
		var accent := ELAutochessHud.line_accent(line)
		price.text = str(price_now)
		price.add_theme_color_override("font_color", ELAutochessHud.SHORT if disabled else ELAutochessHud.COIN)
		coin.able = not disabled
		plate.accent = accent.lerp(ELAutochessHud.MUTED, 0.55) if disabled else accent
		copies.visible = not wall and copies_now > 0
		copies.text = "%d→%d" % [copies_now, copies_now + 1] + ("/%d" % int(R.FORM_COPIES[was + 1]) if was < 2 else "")
		copies.add_theme_color_override("font_color", ELAutochessHud.ACCENT if evolves else ELAutochessHud.PAPER)
		for child: Node in traits.get_children(): child.queue_free()
		for alliance: String in ELAutochessAlliances.traits(profile, line):
			var mark := TextureRect.new()
			mark.texture = ELAutochessAlliances.icon(profile, alliance)
			mark.custom_minimum_size = Vector2(17, 17)
			mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			traits.add_child(mark)
		owned.text = ELAutochessRules.title(profile, code)
		ELAutochessHud.fit(owned, owned.text, size.x - 2, 13, 10)
		owned.add_theme_color_override("font_color", ELAutochessHud.MUTED if disabled else ELAutochessHud.PAPER)
		marker.visible = evolves
		stars.count = rank + 1
		stars.color = accent
		stars.queue_redraw()
		figure.dull = disabled
		if evolves: figure.set_glow(ELAutochessHud.ACCENT, 0.95, true)
		else: figure.set_glow(accent, 0.25, false)
