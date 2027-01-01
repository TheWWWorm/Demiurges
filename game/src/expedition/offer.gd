class_name ELExpeditionOffer
extends Button
## One thing the Expedition offers: a tall illustrated card (a spell, a relic,
## an opponent, a school, a hero) or a low row (a service, an answer). It draws
## itself from a plain description, so every offer in the mode reads the same
## way: what it is, what it does, what it costs, and why it may be closed.
##
## The description's fields, all optional but `title`:
##   title, ink      the name and its colour
##   code            a spell, for its picture, cost, strength and traits
##   icon, sign      another picture: a texture, or a drawn sign (`room` for a room's)
##   figure, hero    a creature's code or a hero template, shown live
##   face            a portrait, where there is no live figure
##   tag             a short line over the picture's right corner
##   body            what it does
##   notes           further lines, each [text, colour]
##   gold, life      its price; `gold` -1 is no price at all
##   disabled, reason, sold
##   scale_group     figures that keep one scale (ELAutochessFigure)
##   words           an item: the words of its text that can be explained are underlined

const TITLE_SIZE := 17
const BODY_SIZE := 14
const NOTE_SIZE := 13
const TRAIT_LIMIT := 7

var profile: ELProfile
var spec := {}
var row := false
## A closed offer cannot be taken, but it can be selected to read why.
var closed := false:
	set(value):
		closed = value
		queue_redraw()
## The chosen offer keeps a gold frame.
var picked := false:
	set(value):
		picked = value
		queue_redraw()
## What dragging this offer carries to the book ("" for an offer that stays).
var cargo := ""
var _figure: ELAutochessFigure
## The price in ether and the tag lie over a live figure.
var _over: Control
var _picture := Rect2()
## The item under the pointer works on this spell.
var reached := false:
	set(value):
		if reached == value: return
		reached = value
		queue_redraw()
## The underlined words of an item: [area, id] (ELExpeditionKeywords).
var _words: Array = []

static func card(source: ELProfile, details: Dictionary) -> ELExpeditionOffer: return _make(source, details, false)
static func line(source: ELProfile, details: Dictionary) -> ELExpeditionOffer: return _make(source, details, true)

static func _make(source: ELProfile, details: Dictionary, low: bool) -> ELExpeditionOffer:
	var offer := ELExpeditionOffer.new()
	offer.profile = source
	offer.spec = details
	offer.row = low
	offer.closed = bool(details.get("disabled", false))
	offer.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		offer.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	offer.accessibility_name = str(details.get("title", ""))
	offer.accessibility_description = offer.spoken()
	return offer

## Everything the offer says, in one text.
func spoken() -> String:
	var lines: PackedStringArray = []
	for key: String in ["tag", "body"]:
		if not str(spec.get(key, "")).is_empty(): lines.append(str(spec[key]))
	for note: Array in spec.get("notes", []): lines.append(str(note[0]))
	for column: Array in spec.get("table", []): lines.append("%s %s" % [column[4], column[1]])
	if closed and not str(spec.get("reason", "")).is_empty(): lines.append(str(spec.reason))
	return "\n".join(lines)

func words_at(at: Vector2) -> Array[String]: return ELExpeditionKeywords.pick(_words, get_global_transform().affine_inverse() * at)

func _mark_words(text: String, paragraph: TextParagraph, at: Vector2) -> void:
	if bool(spec.get("words", false)): _words.append_array(ELExpeditionKeywords.mark(self, profile, text, paragraph, at))

func _ready() -> void:
	if bool(spec.get("words", false)): add_to_group(ELExpeditionKeywords.GROUP)
	for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: event.connect(queue_redraw)
	resized.connect(_settle)
	if not row:
		_add_figure()
		_over = Control.new()
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_over.draw.connect(_draw_over)
		add_child(_over)
		_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settle()

func _add_figure() -> void:
	var hero := str(spec.get("hero", ""))
	var code := str(spec.get("figure", ""))
	if hero.is_empty() and code.is_empty(): return
	_figure = ELExpeditionLook.figure(profile, code if hero.is_empty() else hero, not hero.is_empty(), spec.get("scale_group", {}))
	if _figure != null: add_child(_figure)

func _get_drag_data(_at: Vector2) -> Variant:
	if cargo.is_empty() or closed: return null
	var shown := ELExpeditionDock.Page.new()
	shown.profile = profile
	shown.card = str(spec.get("code", ""))
	shown.size = Vector2(64, 64)
	shown.position = Vector2(-32, -32)
	var holder := Control.new()
	holder.add_child(shown)
	set_drag_preview(holder)
	return {"expedition_offer": cargo}

func _font() -> Font: return get_theme_font("font", "Label")

func _paragraph(text: String, font: Font, points: int, width: float, lines := -1, centred := false) -> TextParagraph:
	var result := TextParagraph.new()
	result.width = maxf(8.0, width)
	result.alignment = HORIZONTAL_ALIGNMENT_CENTER if centred else HORIZONTAL_ALIGNMENT_LEFT
	result.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	result.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	if lines > 0: result.max_lines_visible = lines
	result.add_string(text, font, points)
	return result

## As many whole sentences of `text` as fit into `lines`: the rest is read in
## the inspector, not guessed from a cut-off word.
func _fitting(text: String, font: Font, points: int, width: float, lines: int) -> String:
	if lines <= 0: return ""
	if _paragraph(text, font, points, width).get_line_count() <= lines: return text
	var kept := ""
	var from := 0
	for index in text.length():
		if index + 1 < text.length() and not (text[index] in ".!?\n" and text[index + 1] in " \n"): continue
		# «2 ед. урона»: a small letter follows an abbreviation, not a sentence.
		if index + 2 < text.length() and text[index] == "." and text[index + 2] != text[index + 2].to_upper(): continue
		var longer := kept + text.substr(from, index + 1 - from)
		if _paragraph(longer.strip_edges(), font, points, width).get_line_count() > lines: break
		kept = longer
		from = index + 1
	return kept.strip_edges()

func _price_wide() -> float:
	var wide := 0.0
	for part: Array in _price(): wide += _font().get_string_size(part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 30.0
	return wide

func _price() -> Array:
	var parts := []
	if int(spec.get("gold", -1)) >= 0: parts.append(["gold", str(int(spec.gold)), ELExpeditionLook.GOLD])
	if int(spec.get("life", 0)) > 0: parts.append(["life", "−%d" % int(spec.life), ELExpeditionLook.LIFE])
	return parts

## Lines under the card's rules: notes, then the reason it is closed.
func _notes() -> Array:
	var notes: Array = spec.get("notes", []).duplicate()
	if closed and not str(spec.get("reason", "")).is_empty(): notes.append([str(spec.reason), ELExpeditionLook.WARN])
	return notes

func _creature() -> Dictionary: return profile.table("CombatCreatures").get(str(spec.get("code", "")), {})

func _foot_height() -> float: return 30.0 if not _price().is_empty() or bool(spec.get("sold", false)) else 0.0

func _settle() -> void:
	if row or size.y < 1.0: return
	var top := 48.0
	var wide := size.x - 26.0
	var text := _foot_height() + 16.0
	if not str(spec.get("body", "")).is_empty(): text += _paragraph(str(spec.body), _font(), BODY_SIZE, wide).get_size().y + 8.0
	for note: Array in _notes(): text += _paragraph(str(note[0]), _font(), NOTE_SIZE, wide).get_size().y + 4.0
	var stats := 28.0 if not _creature().is_empty() else 0.0
	var least := minf(size.y * (0.42 if size.y > 230.0 else 0.36), 128.0) if _figure != null else 78.0
	_picture = Rect2(7.0, top, size.x - 14.0, clampf(size.y - top - text - stats, least, size.y * 0.58))
	if _figure != null:
		_figure.position = _picture.position + Vector2(4, 4)
		_figure.size = _picture.size - Vector2(8, 8)
	if _over != null: _over.queue_redraw()
	queue_redraw()

func _tint() -> Color: return spec.get("ink", ELExpeditionLook.TITLE)

func _draw() -> void:
	_words.clear()
	var lit := not closed and (is_hovered() or has_focus(true))
	var frame := Rect2(Vector2.ZERO, size)
	draw_style_box(ELExpeditionLook.plate(Color("1a1712f2") if not lit else Color("272119f6"), Color("000000c0"), 0.0, 1, 5), frame)
	# A wash of the offer's own colour falls from its top edge.
	var wash := _tint().darkened(0.45)
	var fall := minf(size.y, 130.0) if not row else size.y
	var from := Color(wash, 0.55 if lit or picked else 0.36)
	draw_polygon(PackedVector2Array([Vector2(3, 3), Vector2(size.x - 3, 3), Vector2(size.x - 3, fall), Vector2(3, fall)]),
		PackedColorArray([from, from, Color(wash, 0.0), Color(wash, 0.0)]))
	# The veil lies under a row's words: they say how it opens.
	if not row: _draw_card()
	if closed: draw_style_box(ELExpeditionLook.plate(Color(0.05, 0.045, 0.04, 0.42), Color.TRANSPARENT, 0.0, 0, 5), frame)
	if row: _draw_row()
	var edge := ELExpeditionLook.GOLD if picked or lit else ELExpeditionLook.LINE
	draw_style_box(ELExpeditionLook.plate(Color.TRANSPARENT, edge, 0.0, 3 if picked else (2 if lit else 1), 5), frame)
	if reached: ELExpeditionLook.draw_reached(self, frame.grow(-1))
	if has_focus(true) and not picked: draw_style_box(ELExpeditionLook.plate(Color.TRANSPARENT, Color("fff4d6"), 0.0, 2, 7), frame.grow(3))
	if picked:
		for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
			draw_colored_polygon(PackedVector2Array([corner + Vector2(0, -7), corner + Vector2(7, 0), corner + Vector2(0, 7), corner + Vector2(-7, 0)]), Color("fff0c8"))

func _draw_card() -> void:
	var ink := get_canvas_item()
	var words := str(spec.get("title", ""))
	# A long word on a narrow card is set smaller, never broken.
	var letters := TITLE_SIZE
	for word: String in words.split(" "):
		while letters > 12 and ELExpeditionLook.serif().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > size.x - 20.0: letters -= 1
	var title := _paragraph(words, ELExpeditionLook.serif(), letters, size.x - 20.0, 2, true)
	title.draw(ink, Vector2(10, 4 + (42.0 - title.get_size().y) * 0.5), _tint().lightened(0.25))
	_draw_picture(_picture)
	var y := _picture.end.y
	if not _creature().is_empty():
		_draw_strength(Vector2(_picture.position.x + 4, y + 3))
		y += 28.0
	y += 8.0
	var foot := size.y - _foot_height() - 8.0
	var wide := size.x - 26.0
	var after := 0.0
	for note: Array in _notes(): after += _paragraph(str(note[0]), _font(), NOTE_SIZE, wide).get_size().y + 4.0
	var body := str(spec.get("body", ""))
	if not body.is_empty():
		var step := _font().get_height(BODY_SIZE)
		var room := foot - y - (after if foot - y - after > 30.0 else 0.0)
		# A card too low for its rules leaves them to the inspector.
		var lines := int((room + 3.0) / step)
		if lines > 0:
			# One long sentence is better begun than left out.
			var whole := _fitting(body, _font(), BODY_SIZE, wide, lines)
			var text := _paragraph(whole if not whole.is_empty() else body, _font(), BODY_SIZE, wide, lines)
			text.draw(ink, Vector2(13, y), ELExpeditionLook.INK)
			_mark_words(whole if not whole.is_empty() else body, text, Vector2(13, y))
			y += text.get_size().y + 8.0
	for note: Array in _notes():
		var room := foot - y
		var step := _font().get_height(NOTE_SIZE)
		if room < step - 2.0: break
		var whole := _fitting(str(note[0]), _font(), NOTE_SIZE, wide, maxi(1, int((room + 3.0) / step)))
		if whole.is_empty(): continue
		var text := _paragraph(whole, _font(), NOTE_SIZE, wide)
		text.draw(ink, Vector2(13, y), note[1])
		_mark_words(whole, text, Vector2(13, y))
		y += text.get_size().y + 4.0
	if bool(spec.get("sold", false)): return
	_draw_price(Vector2(size.x - 12.0, size.y - 21.0))

func _draw_picture(area: Rect2) -> void:
	draw_rect(area, Color("0b0a08e6"))
	var icon := _icon()
	if icon != null:
		# The same picture, large and dark, fills the box behind.
		var atlas := icon as AtlasTexture
		var part := atlas.region if atlas != null else Rect2(Vector2.ZERO, icon.get_size())
		var tall := part.size.x * area.size.y / area.size.x
		var band := Rect2(part.position + Vector2(0, (part.size.y - tall) * 0.5), Vector2(part.size.x, tall)) if tall <= part.size.y else part
		if _figure == null: draw_texture_rect_region(atlas.atlas if atlas != null else icon, area, band, Color(0.36, 0.34, 0.32, 0.55))
	var glow := _tint().darkened(0.2)
	draw_polygon(PackedVector2Array([Vector2(area.position.x, area.end.y - area.size.y * 0.55), Vector2(area.end.x, area.end.y - area.size.y * 0.55), area.end, Vector2(area.position.x, area.end.y)]),
		PackedColorArray([Color(glow, 0.0), Color(glow, 0.0), Color(glow, 0.22), Color(glow, 0.22)]))
	if _figure == null:
		var face := spec.get("face") as Texture2D
		var side := minf(100.0, area.size.y - 14.0)
		if face != null:
			var shape := face.get_size() * minf(2.3, minf((area.size.x - 14.0) / face.get_width(), (area.size.y - 10.0) / face.get_height()))
			draw_texture_rect(face, Rect2(area.get_center() - shape * 0.5, shape), false)
		elif icon != null:
			var box := Rect2(area.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side)
			draw_rect(box.grow(2), Color("000000c0"))
			draw_texture_rect(icon, box, false)
			draw_rect(box.grow(1), ELExpeditionLook.LINE, false, 1.0)
		elif spec.has("sign"): _draw_sign(area.get_center(), side * 0.5)
	draw_rect(area, Color(ELExpeditionLook.LINE, 0.8), false, 1.0)

func _draw_over() -> void:
	var area := _picture
	if spec.has("code") and bool(spec.get("cost", true)): ELExpeditionLook.draw_cost(_over, profile, str(spec.code), area.position + Vector2(19, 19), 15.0)
	var tag := str(spec.get("tag", ""))
	if not tag.is_empty():
		var wide := _font().get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, NOTE_SIZE).x
		var place := Rect2(area.end.x - wide - 14, area.position.y + 4, wide + 10, 21)
		_over.draw_style_box(ELExpeditionLook.plate(Color("0b0a08d0"), Color.TRANSPARENT, 0.0, 0, 3), place)
		_over.draw_string(_font(), place.position + Vector2(5, 15), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, NOTE_SIZE, _tint().lightened(0.2))

func _icon() -> Texture2D:
	var icon := spec.get("icon") as Texture2D
	if not spec.has("icon") and not str(spec.get("code", "")).is_empty(): icon = profile.card_icon(str(spec.code))
	return null if icon is AtlasTexture and (icon as AtlasTexture).atlas == null else icon

func _draw_sign(at: Vector2, radius: float) -> void:
	ELExpeditionLook.draw_icon(self, str(spec.sign), at, radius, Color(0.6, 0.57, 0.53) if closed else Color.WHITE)

## Attack and health in the battle's own numerals, then the creature's traits.
func _draw_strength(at: Vector2) -> void:
	var creature := _creature()
	var sheet := profile.texture("Interface/combatsymbols")
	var x := at.x
	var power := int(creature.get("Power", -1))
	var toughness := int(creature.get("Toughness", -1))
	if sheet == null or mini(power, toughness) < 0:
		draw_string(_font(), at + Vector2(2, 18), ELEncyclopaedia.strength(profile, str(spec.code)), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ELExpeditionLook.INK)
		x += 48.0
	else:
		for glyph: Array in ELCombatSymbols.number_row(power, toughness, false, false):
			draw_texture_rect_region(sheet, Rect2(x, at.y, 20, 20), ELCombatSymbols.cell_rect(int(glyph[0])))
			x += 17.0
	if sheet == null: return
	var traits := ELEncyclopaedia.ability_icons(profile, str(spec.code))
	var place := size.x - 14.0 - mini(traits.size(), TRAIT_LIMIT) * 20.0
	for index in mini(traits.size(), TRAIT_LIMIT):
		draw_texture_rect_region(sheet, Rect2(maxf(x + 4.0, place) + index * 20.0, at.y + 1, 18, 18), ELCombatSymbols.cell_rect(ELCombatSymbols.ICON_CODES[traits[index]]))

## The price, ending at `right`.
func _draw_price(right: Vector2) -> float:
	var x := right.x
	var parts := _price()
	parts.reverse()
	for part: Array in parts:
		var wide := _font().get_string_size(part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		x -= wide
		draw_string(_font(), Vector2(x, right.y + 6), part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, part[2])
		x -= 13.0
		ELExpeditionLook.draw_icon(self, part[0], Vector2(x, right.y), 10.5)
		x -= 17.0
	return right.x - x

## Large numbers to compare between rows: a sign, the value, how far it is
## from the usual one, and what it counts. Returns the width they take.
func _draw_table() -> float:
	var columns: Array = spec.get("table", [])
	if columns.is_empty(): return 0.0
	var each := 84.0 if size.x > 540.0 else 70.0
	var left := size.x - each * columns.size() - 6.0
	var middle := size.y * 0.5
	for index in columns.size():
		var column: Array = columns[index]
		var x := left + index * each
		draw_line(Vector2(x, middle - 28), Vector2(x, middle + 28), Color(ELExpeditionLook.LINE, 0.5), 1.0)
		var serif := ELExpeditionLook.serif()
		var value := str(column[1])
		var wide := serif.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var start := x + (each - wide - 20.0) * 0.5
		ELExpeditionLook.draw_icon(self, column[0], Vector2(start + 5, middle - 9), 11.0)
		draw_string(serif, Vector2(start + 20, middle), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, column[3])
		var change := int(column[2])
		var under := str(column[4]) if change == 0 else "%s %s%d" % [column[4], "+" if change > 0 else "−", absi(change)]
		var long := _font().get_string_size(under, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		# A stronger opponent reads as a warning, a weaker one as relief.
		draw_string(_font(), Vector2(x + (each - long) * 0.5, middle + 21), under, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ELExpeditionLook.MUTED if change == 0 else (ELExpeditionLook.WARN if change > 0 else ELExpeditionLook.GOOD))
	return each * columns.size() + 8.0

func _draw_row() -> void:
	var ink := get_canvas_item()
	var side := minf(40.0, size.y - 10.0)
	var box := Rect2(8, (size.y - side) * 0.5, side, side)
	var icon := _icon()
	if icon != null:
		draw_rect(box.grow(1), Color.BLACK)
		draw_texture_rect(icon, box, false, Color(0.5, 0.48, 0.45) if closed else Color.WHITE)
		draw_rect(box.grow(1), ELExpeditionLook.LINE, false, 1.0)
	else:
		draw_circle(box.get_center(), side * 0.5, Color("0b0a08d8"), true, -1.0, true)
		draw_arc(box.get_center(), side * 0.5, 0, TAU, 32, Color(_tint(), 0.55), 1.0, true)
		if spec.has("sign"): _draw_sign(box.get_center(), side * 0.44)
	var left := box.end.x + 11.0
	var table := _draw_table()
	var wide := size.x - left - 12.0 - table - (_price_wide() if not bool(spec.get("sold", false)) else 0.0)
	var under := str(spec.get("body", ""))
	var shade := ELExpeditionLook.MUTED
	if closed and not str(spec.get("reason", "")).is_empty():
		under = str(spec.reason)
		shade = ELExpeditionLook.WARN
	var step := _font().get_height(NOTE_SIZE)
	var room := size.y - 10.0
	# The name is never cut for the sake of the text under it.
	var name_line := str(spec.get("title", ""))
	var long := ELExpeditionLook.serif().get_string_size(name_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > wide
	var title := _paragraph(name_line, ELExpeditionLook.serif(), 14 if long else 16, wide)
	if title.get_line_count() > 2: title = _paragraph(name_line, ELExpeditionLook.serif(), 13, wide, 3)
	var text: TextParagraph = null
	var said := ""
	var tall := title.get_size().y
	if not under.is_empty() and room - tall + 3.0 >= step:
		var whole := _fitting(under, _font(), NOTE_SIZE, wide, maxi(1, int((room - tall + 3.0) / step)))
		if not whole.is_empty():
			text = _paragraph(whole, _font(), NOTE_SIZE, wide)
			said = whole
			tall += text.get_size().y
	var y := (size.y - tall) * 0.5
	title.draw(ink, Vector2(left, y), _tint().darkened(0.2) if closed else _tint().lightened(0.2))
	if text != null:
		text.draw(ink, Vector2(left, y + title.get_size().y), shade)
		_mark_words(said, text, Vector2(left, y + title.get_size().y))
	if not bool(spec.get("sold", false)): _draw_price(Vector2(size.x - 10.0, size.y * 0.5))
