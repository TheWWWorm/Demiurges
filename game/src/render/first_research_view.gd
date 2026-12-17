class_name ELFirstResearchView
extends Control
## The Research screen of the optional research ruleset (ELFirstResearch): the
## three banners of the lord's people hang side by side, the first layer at
## the bottom, and the panel beside them reads and buys the chosen spell. A
## remake screen (the original never had one), built from the original's
## interface pieces through ELMenuKit: the Options frame and stone, titled
## bars in the frame's bronze, and the combat lists' spell tiles (ELListLook).
signal closed
## The panel is laid out for this screen and enlarged on larger ones.
const DESIGN := Vector2(1280, 720)
const SIDE_WIDTH := 300.0
## The side panel on a screen narrower than the design (4:3).
const SIDE_NARROW := 236.0
const GAP := 12.0
const ICON_MOST := 52.0
const ICON_LEAST := 20.0
const TITLE := 38.0
const TAIL := 22.0
const DIVIDER := 24.0
const NUMERALS := ["I", "II", "III", "IV", "V"]
const LINK := Color("6b5836")
const BRONZE := Color("8a7347")
const GOLD := Color("e3bd6c")
const LOCKED_TINT := Color(0.5, 0.5, 0.52)
## A spell the lord can research now and pay for glows, pulsing softly as the
## Autochess shop's copies that complete an evolution do.
const READY_GLOW := Color("ffd98a")
const GLOW_REACH := 8
const GLOW_SPEED := 4.0
const RARE := Color("6db4ff")
const UNIQUE := Color("ffc93d")
## The cloth of each people's banners.
const CLOTH := {
	"Red": [Color("7d1416"), Color("7a3a10"), Color("56203a")],
	"Black": [Color("3a3550"), Color("2f4a4a"), Color("53305f")],
	"Green": [Color("4b5a14"), Color("14532c"), Color("1d4a4e")],
	"Blue": [Color("1d5a80"), Color("15457a"), Color("47418a")],
}
var state: ELAdventureSession
var player := -1
var selected := ""
## The spell under the pointer, read in the panel while it stays there.
var hovered := ""
var _kit: ELMenuKit
var _look: ELListLook
var _canvas: Control
var _points: Label
var _detail: VBoxContainer
var _notice: Label
var _font: Font
var _side := SIDE_WIDTH
## Behind a divider's words, where a line may pass.
var _plate := StyleBoxFlat.new()
## A spell on screen glows, so the banners are drawn again every frame.
var _glowing := false
## Laid out for the canvas: each banner's cloth, and each spell's cell.
var _cloths: Array[Rect2] = []
var _cells := {}
var _icon := ICON_MOST
var _row := 0.0
## What the lord knows and can buy, read once for each refresh: the banners
## are drawn every frame while something glows.
var _facts := {}
## On a touch device the small print grows and buttons are finger-high.
var _touch := ELTouchInput.wanted()

func build(session: ELAdventureSession, lord: int) -> void:
	state = session
	player = lord
	var profile := state.map.profile
	_kit = ELMenuKit.for_profile(profile)
	var look: Theme = _kit.theme() if _kit != null else null
	if look != null: theme = look
	_look = ELListLook.load(profile)
	_plate.bg_color = Color(0.04, 0.03, 0.03, 0.82)
	_plate.set_corner_radius_all(9)
	_font = look.default_font if look != null and look.default_font != null else ThemeDB.fallback_font
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else DESIGN
	var zoom := maxf(1.0, floorf(minf(view.x / DESIGN.x, view.y / DESIGN.y) * 4.0) / 4.0)
	scale = Vector2.ONE * zoom
	position = Vector2.ZERO
	size = view / zoom
	_side = SIDE_WIDTH if size.x >= 1200 else SIDE_NARROW
	var panel := PanelContainer.new()
	var frame: StyleBox = _kit.panel_style("frame", Vector4(26, 22, 26, 22)) if look != null else null
	panel.add_theme_stylebox_override("panel", frame if frame != null else ELAdventureView._style())
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	column.add_child(head)
	head.add_child(ELMenuKit.heading(_t("Research"), 24))
	_points = _label("", 15, ELMenuKit.BODY_INK)
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_points.mouse_filter = Control.MOUSE_FILTER_STOP
	_points.clip_text = true
	head.add_child(_points)
	var close := Button.new()
	close.name = "Close"
	if _kit == null or not _kit.icon_button(close, str(_kit.art.get("close", "")), _t("Close")): close.text = _t("Close")
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_canvas = Control.new()
	_canvas.name = "Banners"
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	_canvas.draw.connect(_draw_banners)
	_canvas.gui_input.connect(_banner_input)
	_canvas.mouse_exited.connect(_hover.bind(""))
	_canvas.resized.connect(_lay_out)
	body.add_child(_canvas)
	var side := _framed(body, _t("Selected research"))
	side.custom_minimum_size.x = _side
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(detail_scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 6)
	detail_scroll.add_child(_detail)
	_notice = _note("", 13, ELMenuKit.HOVER_INK)
	side.add_child(_notice)
	# Before anything is bought, the gift of the start is news.
	var gift: Array = ELFirstResearch.data(state, player).found
	if ELFirstResearch.unlocked(state, player).size() == 1 and not gift.is_empty(): _notice.text = _t("Found for free: %s") % _spell_name(gift[0])
	side.add_child(_note(_t("Points spent in a banner open its layers. Points spent in the other two count half."), 12, ELMenuKit.NOTE_INK))
	refresh()

## A panel in the dialog's frame and stone under a titled bar; returns the
## column for its contents.
func _framed(parent: Control, caption: String) -> VBoxContainer:
	var box := PanelContainer.new()
	var style: StyleBox = _kit.panel_style("frame", Vector4(22, 18, 22, 18)) if _kit != null and _kit.theme() != null else null
	if style != null: box.add_theme_stylebox_override("panel", style)
	parent.add_child(box)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 8)
	box.add_child(inside)
	inside.add_child(TitleBar.make(caption, _font, 17, true))
	return inside

func _t(text: String) -> String:
	return ELRemakeText.t(text, state.map.profile)

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size + 2 if _touch and font_size < 14 else font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label

func _finger(button: BaseButton) -> void:
	if not _touch: return
	button.custom_minimum_size.y = 40
	button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, 64)
	button.add_theme_font_size_override("font_size", 15)

## A label that wraps in the side panel.
func _note(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = _side
	return label

func _spell_name(code: String) -> String:
	var profile := state.map.profile
	return profile.text(str(profile.table("CombatSpells")[code].get("Name", code)))

# --- The side panel --------------------------------------------------------------

func refresh() -> void:
	var record := ELFirstResearch.data(state, player)
	_points.text = _t("Research points: %d   (+%d/day, monsters +10–30, heroes +18–50)") % [int(record.get("points", 0)), ELFirstResearch.income(state, player)]
	_points.tooltip_text = _income_tip()
	_facts.clear()
	var sets := ELFirstResearch.banners(state, player)
	for banner in sets.size():
		for code: String in sets[banner].spells:
			var open := ELFirstResearch.is_open(state, player, code)
			_facts[code] = {"copies": ELFirstResearch.copies(state, player, code), "found": ELFirstResearch.found(state, player, code), "price": ELFirstResearch.price(state, player, code),
				"open": open, "buy": open and ELFirstResearch.price(state, player, code) <= int(record.get("points", 0))}
	_canvas.queue_redraw()
	_read()

## The panel reads the spell under the pointer, or else the chosen one.
func _read() -> void:
	for child: Node in _detail.get_children(): child.queue_free()
	var code := hovered if not hovered.is_empty() else selected
	if not _facts.has(code):
		_detail.add_child(_inset(_label(_t("Choose a spell to read and research it."), 14, ELMenuKit.BODY_INK)))
		return
	var profile := state.map.profile
	var row: Dictionary = profile.table("CombatSpells")[code]
	var fact: Dictionary = _facts[code]
	var known := int(fact.copies) > 0
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	_detail.add_child(top)
	var tile := SpellTile.new()
	tile.look = _look
	tile.picture = profile.card_icon(code)
	tile.held = known
	tile.custom_minimum_size = Vector2(52, 52)
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(tile)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	top.add_child(words)
	var name := _label(_spell_name(code), 18, GOLD if known else ELMenuKit.TITLE_INK)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(name)
	var unit: Dictionary = profile.table("CombatCreatures").get(code, {})
	var facts := _t("Ether: %d") % int(row.get("Cost", 0))
	if row.get("Class") == "Creature": facts += "   %d/%d" % [int(unit.get("Power", 0)), int(unit.get("Toughness", 0))]
	words.add_child(_label(facts, 13, ELMenuKit.BODY_INK))
	var rarity := str(row.get("Rarity", ""))
	words.add_child(_label(_t({"Common": "Common", "Rare": "Rare", "Unique": "Unique"}.get(rarity, "Common")), 13, {"Rare": RARE, "Unique": UNIQUE}.get(rarity, ELMenuKit.NOTE_INK)))
	_detail.add_child(_inset(_label(profile.text(str(row.get("ToolTip", ""))), 14, ELMenuKit.BODY_INK)))
	var problem := ELFirstResearch.problem(state, player, code)
	if known:
		_detail.add_child(TitleBar.make(_t("Copies for each hero: %d of %d") % [int(fact.copies), ELFirstResearch.COPIES], _font, 15, false))
		if fact.found: _detail.add_child(_inset(_label(_t("Found for free."), 13, ELMenuKit.HOVER_INK)))
		_detail.add_child(_inset(_label(_t("Each copy is cast once in every battle without a rune."), 13, ELMenuKit.NOTE_INK)))
	else:
		_detail.add_child(TitleBar.make(_t("Requirements"), _font, 15, false))
		var needs := _needs(code)
		_detail.add_child(_inset(_label("\n".join(needs) if not needs.is_empty() else _t("None."), 13, ELMenuKit.BODY_INK)))
	if int(fact.copies) >= ELFirstResearch.COPIES: return
	var offer := _t(["Research: %d points", "Second copy: %d points", "Third copy: %d points"][int(fact.copies)]) % int(fact.price)
	if code != selected:
		# The button buys the chosen spell; one only under the pointer is read.
		_detail.add_child(_inset(_label(offer, 15, ELMenuKit.BODY_INK)))
		return
	var button := Button.new()
	button.name = "ResearchSpell"
	button.text = offer
	_finger(button)
	button.disabled = not problem.is_empty()
	button.tooltip_text = _t(problem)
	button.pressed.connect(_research)
	_detail.add_child(button)
	if not problem.is_empty(): _detail.add_child(_inset(_label(_t(problem), 13, ELMenuKit.NOTE_INK)))

## What an unknown spell still needs besides its price.
func _needs(code: String) -> Array[String]:
	var result: Array[String] = []
	var at := ELFirstResearch.place(state, player, code)
	if not at.after.is_empty() and ELFirstResearch.copies(state, player, at.after) == 0: result.append(_t("%s first") % _spell_name(at.after))
	var short := ELFirstResearch.missing(state, player, code)
	if short > 0: result.append(_t("Layer %s: %d more points in this banner") % [NUMERALS[at.layer], short])
	return result

## A section's line, set in from the bar above it.
func _inset(control: Control) -> Control:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 4)
	if control is Label:
		(control as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		control.custom_minimum_size.x = _side - 20
	margin.add_child(control)
	return margin

func _research() -> void:
	var before: int = ELFirstResearch.data(state, player).found.size()
	var problem := ELFirstResearch.research(state, player, selected)
	_notice.text = _t(problem)
	var gifts: Array[String] = []
	for code: String in ELFirstResearch.data(state, player).found.slice(before):
		if not code.is_empty(): gifts.append(_spell_name(code))
	if not gifts.is_empty(): _notice.text = _t("Found for free: %s") % ", ".join(gifts)
	hovered = ""
	refresh()

## Where the day's points come from: the castle and each held spell shop.
func _income_tip() -> String:
	var lines: Array[String] = [_t("Each day: +%d") % ELFirstResearch.income(state, player), _t("Castle: +%d") % ELFirstResearch.BASE_POINTS]
	for item: Dictionary in state.objects.values():
		if item.get("type") == "el1_spell_shop" and item.get("alive", false) and int(item.get("owner", -1)) == player:
			lines.append("%s (%s %d): +%d" % [ELBuildingScreen.title(state.map.profile, item), state.map.profile.text("T_LEVEL"), int(item.get("level", 0)) + 1, ELFirstResearch.shop_income(item)])
	lines.append(_t("A spell shop gives +%d, +%d or +%d a day by its level.") % ELFirstResearch.SHOP_POINTS)
	lines.append(_t("Per enemy level: monsters 8 + 2 × level (max 30), heroes 15 + 3 × level (max 50)."))
	lines.append(_t("The winning hero's Looting skill multiplies this by 1.5, 2.25 or 3."))
	return "\n".join(lines)

func _at(point: Vector2) -> String:
	for code: String in _cells:
		if _cells[code].has_point(point): return code
	return ""

func _hover(code: String) -> void:
	if hovered == code: return
	hovered = code
	_canvas.queue_redraw()
	_read()

## A press chooses a spell; the panel's button buys it, and so does a double
## click, the mouse's shortcut.
func _banner_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not _touch: _hover(_at(event.position))
	if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	var code := _at(event.position)
	if code.is_empty(): return
	selected = code
	_notice.text = ""
	if event.double_click and not _touch and ELFirstResearch.problem(state, player, code).is_empty(): _research()
	else:
		_canvas.queue_redraw()
		_read()

# --- The banners -----------------------------------------------------------------

## The three banners share the width; the five layers share what the titles
## and dividers leave of the height.
func _lay_out() -> void:
	_cloths.clear()
	_cells.clear()
	var sets := ELFirstResearch.banners(state, player)
	var room := _canvas.size
	if sets.is_empty() or room.x < 10: return
	var width := floorf((room.x - GAP * (sets.size() - 1)) / sets.size())
	var layers := NUMERALS.size()
	_row = floorf((room.y - TITLE - TAIL - 8 - DIVIDER * (layers - 1)) / layers)
	var step := floorf((width - 16) / ELFirstResearchTree.COLUMNS)
	_icon = floorf(clampf(minf(step - 6, _row - 20), ICON_LEAST, ICON_MOST))
	step = minf(step, _icon + 22)
	for banner in sets.size():
		var cloth := Rect2(banner * (width + GAP), 0, width, room.y)
		_cloths.append(cloth)
		var left := cloth.position.x + floorf((width - step * ELFirstResearchTree.COLUMNS) * 0.5)
		for code: String in sets[banner].spells:
			var at: Dictionary = sets[banner].spells[code]
			_cells[code] = Rect2(left + step * int(at.column), _top(int(at.layer)), step, _row)
	_canvas.queue_redraw()

func _top(layer: int) -> float:
	return TITLE + 4 + (NUMERALS.size() - 1 - layer) * (_row + DIVIDER)

## The picture of a spell in its cell, centred over its price.
func _picture(cell: Rect2) -> Rect2:
	return Rect2(roundf(cell.get_center().x - _icon * 0.5), roundf(cell.position.y + (cell.size.y - _icon - 16) * 0.5), _icon, _icon)

func _process(_delta: float) -> void:
	if _canvas != null and _glowing: _canvas.queue_redraw()

func _text(text: String, at: Vector2, width: float, font_size: int, ink: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	_canvas.draw_string(_font, at + Vector2(1, 1), text, align, width, font_size, Color(0, 0, 0, 0.85))
	_canvas.draw_string(_font, at, text, align, width, font_size, ink)

func _draw_banners() -> void:
	var sets := ELFirstResearch.banners(state, player)
	if _cloths.size() != sets.size(): return
	_glowing = false
	for banner in sets.size(): _draw_banner(banner, sets[banner])

## A hanging cloth, darker at its sides and foot, with a cut hem.
func _draw_cloth(box: Rect2, dye: Color) -> void:
	var x := [box.position.x, box.position.x + box.size.x * 0.16, box.end.x - box.size.x * 0.16, box.end.x]
	var shade := [0.5, 1.0, 1.0, 0.5]
	var foot := box.end.y - TAIL * 0.6
	for i in 3:
		var a := dye.darkened(1.0 - float(shade[i]))
		var b := dye.darkened(1.0 - float(shade[i + 1]))
		_canvas.draw_polygon(PackedVector2Array([Vector2(x[i], box.position.y), Vector2(x[i + 1], box.position.y), Vector2(x[i + 1], foot), Vector2(x[i], foot)]),
			PackedColorArray([a.lightened(0.07), b.lightened(0.07), b.darkened(0.25), a.darkened(0.25)]))
	var teeth := 6
	for i in teeth:
		var left := box.position.x + box.size.x * i / teeth
		var right := box.position.x + box.size.x * (i + 1) / teeth
		var dark := dye.darkened(0.62 if i in [0, teeth - 1] else 0.3)
		_canvas.draw_colored_polygon(PackedVector2Array([Vector2(left, foot), Vector2(right, foot), Vector2((left + right) * 0.5, box.end.y)]), dark)
	_canvas.draw_rect(Rect2(box.position, Vector2(box.size.x, 4)), BRONZE)
	_canvas.draw_line(box.position + Vector2(0, 5), box.position + Vector2(box.size.x, 5), Color(0, 0, 0, 0.6))

func _draw_banner(index: int, banner: Dictionary) -> void:
	var box := _cloths[index]
	var dyes: Array = CLOTH.get(str(state.players[player].get("color", "")), CLOTH.Red)
	_draw_cloth(box, dyes[index])
	var name := _t(str(banner.name))
	var title_size := 20
	while title_size > 12 and _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > box.size.x - 16: title_size -= 1
	_text(name, Vector2(box.position.x, 28), box.size.x, title_size, GOLD)
	# Lines from each spell to the one it leads to, behind every picture and
	# the dividers' words.
	for code: String in banner.spells:
		var after := str(banner.spells[code].after)
		if after.is_empty(): continue
		var top := _picture(_cells[code]).end.y + 16
		var low := _picture(_cells[after]).position.y - 2
		var lit: bool = int(_facts[code].copies) > 0 and int(_facts[after].copies) > 0
		var x := roundf(_cells[code].get_center().x)
		_canvas.draw_line(Vector2(x, top), Vector2(x, low), Color(0, 0, 0, 0.55), 5.0)
		_canvas.draw_line(Vector2(x, top), Vector2(x, low), GOLD if lit else LINK, 3.0 if lit else 2.0)
	var reach := ELFirstResearch.reach(state, player, index)
	for layer in range(1, NUMERALS.size()):
		var need: int = ELFirstResearchTree.NEED[layer]
		var open := reach >= need
		var y := _top(layer) + _row + DIVIDER * 0.5
		var label := str(NUMERALS[layer])
		var status := _t("open") if open else "%d/%d" % [reach, need]
		var wide := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 8 + _font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var left := box.get_center().x - wide * 0.5
		var ink := GOLD if open else Color(GOLD, 0.75)
		for side: Array in [[box.position.x + 14, left - 8], [left + wide + 8, box.end.x - 14]]:
			if side[1] > side[0]: _canvas.draw_line(Vector2(side[0], y), Vector2(side[1], y), Color(GOLD, 0.6 if open else 0.3))
		_canvas.draw_style_box(_plate, Rect2(left - 8, y - 10, wide + 16, 20))
		_text(label, Vector2(left, y + 6), -1, 16, ink, HORIZONTAL_ALIGNMENT_LEFT)
		_text(status, Vector2(left + wide - _font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, y + 5), -1, 12, ink, HORIZONTAL_ALIGNMENT_LEFT)
	var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * GLOW_SPEED)
	for code: String in banner.spells: _draw_spell(code, pulse)

func _draw_spell(code: String, pulse: float) -> void:
	var fact: Dictionary = _facts[code]
	var cell: Rect2 = _cells[code]
	var slot := _picture(cell)
	var known := int(fact.copies) > 0
	var ready: bool = not known and fact.buy
	if ready: _glowing = true
	if ready or fact.found:
		for reach in range(GLOW_REACH, 0, -1):
			var fade := 1.0 - float(reach) / float(GLOW_REACH + 1)
			_canvas.draw_rect(slot.grow(reach), Color(READY_GLOW if ready else Color.WHITE, 0.16 * fade * (pulse if ready else 0.8)))
	if _look.frame != null: _canvas.draw_texture_rect(_look.frame, slot, false)
	var picture := state.map.profile.card_icon(code)
	if picture != null: _canvas.draw_texture_rect(picture, slot, false, Color.WHITE if known or fact.open else LOCKED_TINT)
	var border := Color.WHITE if fact.found else (GOLD if known else (Color(READY_GLOW, 0.55 + 0.45 * pulse) if ready else (BRONZE if fact.open else Color(0, 0, 0, 0.7))))
	_canvas.draw_rect(slot.grow(0.5), border, false, 2.0 if known or ready else 1.0)
	var rarity := str(state.map.profile.table("CombatSpells")[code].get("Rarity", ""))
	if rarity in ["Rare", "Unique"]:
		var gem := Vector2(slot.end.x - 5, slot.position.y + 5)
		_canvas.draw_circle(gem, 4.0, Color(0, 0, 0, 0.9))
		_canvas.draw_circle(gem, 3.0, RARE if rarity == "Rare" else UNIQUE)
	if known:
		var count := "×%d" % int(fact.copies)
		var count_size := 13 if _icon >= 34 else 11
		var wide := _font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x + 4
		var plate := Rect2(slot.end.x - wide - 1, slot.end.y - count_size - 2, wide, count_size + 1)
		_canvas.draw_rect(plate, Color(0, 0, 0, 0.8))
		_canvas.draw_string(_font, Vector2(plate.position.x + 2, plate.end.y - 2), count, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size, Color.WHITE)
	var words := str(fact.price)
	if known: words = "+" + words if int(fact.copies) < ELFirstResearch.COPIES else ""
	if not words.is_empty():
		var ink := ELMenuKit.HOVER_INK if fact.buy else (ELMenuKit.BODY_INK if fact.open else ELMenuKit.DISABLED_INK)
		_text(words, Vector2(cell.position.x, slot.end.y + 13), cell.size.x, 13 if _icon >= 34 else 12, ink)
	if code == selected or code == hovered:
		_canvas.draw_rect(slot.grow(3), Color(0, 0, 0, 0.8), false, 1.0)
		_canvas.draw_rect(slot.grow(2), ELMenuKit.HOVER_INK if code == selected else Color(ELMenuKit.HOVER_INK, 0.6), false, 2.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and event is InputEventKey and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()

## A titled bar in the frame's bronze: a dark rounded plate with a diamond at
## each end. A panel's bar centres its caption; a section's sets it left.
class TitleBar extends Control:
	var caption := ""
	var font: Font
	var font_size := 16
	var centred := true

	static func make(text: String, with_font: Font, at_size: int, centre: bool) -> TitleBar:
		var bar := TitleBar.new()
		bar.caption = text
		bar.font = with_font
		bar.font_size = at_size
		bar.centred = centre
		bar.custom_minimum_size = Vector2(0, at_size + 14)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return bar

	func _draw() -> void:
		var h := size.y
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("16130e")
		plate.border_color = ELFirstResearchView.LINK
		plate.set_border_width_all(1)
		plate.set_corner_radius_all(int(h * 0.5))
		plate.corner_detail = 6
		plate.anti_aliasing = true
		var inset := h * 0.3
		var body := Rect2(Vector2(inset, 1), Vector2(size.x - inset * 2, h - 2))
		draw_style_box(plate, body)
		# A faint sheen along the top and a shadow along the bottom.
		draw_line(Vector2(body.position.x + h * 0.5, 3), Vector2(body.end.x - h * 0.5, 3), Color(1, 0.92, 0.75, 0.07), 1.0)
		draw_line(Vector2(body.position.x + h * 0.5, h - 3), Vector2(body.end.x - h * 0.5, h - 3), Color(0, 0, 0, 0.4), 1.0)
		for x: float in [inset, size.x - inset]:
			var c := Vector2(x, h * 0.5)
			var r := h * 0.3
			var diamond := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
			draw_colored_polygon(diamond, Color("2a2418"))
			diamond.append(diamond[0])
			draw_polyline(diamond, ELFirstResearchView.BRONZE, 1.5, true)
			draw_circle(c, r * 0.3, ELFirstResearchView.BRONZE)
		if font == null: return
		var baseline := floorf((h + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
		var left := inset + h * 0.6 + 4
		var width := size.x - left * 2
		var align := HORIZONTAL_ALIGNMENT_CENTER if centred else HORIZONTAL_ALIGNMENT_LEFT
		draw_string(font, Vector2(left + 1, baseline + 1), caption, align, width, font_size, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(left, baseline), caption, align, width, font_size, ELMenuKit.TITLE_INK)

## A spell picture on the combat lists' tile, at any size.
class SpellTile extends Control:
	var look: ELListLook
	var picture: Texture2D
	var locked := false
	var held := false

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		if look != null and look.frame != null: draw_texture_rect(look.frame, rect, false)
		if picture != null: draw_texture_rect(picture, rect, false)
		if look == null: return
		if locked and look.veil != null: draw_texture_rect(look.veil, rect, false, Color(ELListLook.VEIL_TINT, 0.8))
		elif held and look.hover != null: draw_texture_rect(look.hover, rect, false)
