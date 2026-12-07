class_name ELFirstResearchView
extends Control
## The Research screen of the optional research ruleset (ELFirstResearch): the
## lord's branch of the original's unused tree, drawn by its own grid, and the
## spells a hero may take. A remake screen (the original never had one), built
## from the original's interface pieces through ELMenuKit: the Options frame
## and stone, its column box and header strips, the lobby's button plate, and
## the combat lists' spell tiles (ELListLook) with their own marks, the dark
## veil on what cannot be used yet and the bright border on what is held.
## The second game's screen is the same one in that game's menu look, with its
## own rules' words (ELSecondResearch).
signal closed
## The panel is laid out for this screen and enlarged on larger ones.
const DESIGN := Vector2(1280, 720)
const CELL := Vector2(72, 64)
const ICON := 24.0
const ICON_GAP := 2.0
const TITLE_HEIGHT := 19.0
const BOX := Vector2(136, TITLE_HEIGHT + ICON + 8)
const MARGIN := Vector2(10, 10)
const SIDE_WIDTH := 280.0
## A link not yet walked, in the frame's bronze; a walked one in the title ink.
const LINK := Color("6b5836")
const LOCKED_TINT := Color(0.62, 0.62, 0.62)
var state: ELAdventureSession
var player := -1
var selected := -1
var _kit: ELMenuKit
var _look: ELListLook
var _strip: StyleBox
var _canvas: Control
var _points: Label
var _detail: VBoxContainer
var _notice: Label
var _font: Font
## On a touch device the small print grows and buttons are finger-high. Spell
## descriptions stay tooltips: ELTouchInput shows them on a held touch.
var _touch := ELTouchInput.wanted()

func build(session: ELAdventureSession, lord: int) -> void:
	state = session
	player = lord
	var profile := state.map.profile
	_kit = ELMenuKit.for_profile(profile)
	var look: Theme = _kit.theme() if _kit != null else null
	if look != null:
		theme = look
		_strip = _kit._section_styles.get("strip")
	_look = ELListLook.load(profile)
	_font = look.default_font if look != null and look.default_font != null else ThemeDB.fallback_font
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else DESIGN
	var zoom := maxf(1.0, floorf(minf(view.x / DESIGN.x, view.y / DESIGN.y) * 4.0) / 4.0)
	scale = Vector2.ONE * zoom
	position = Vector2.ZERO
	size = view / zoom
	var room := size
	var centre := CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var frame: StyleBox = _kit.panel_style("frame", Vector4(26, 24, 26, 22)) if look != null else null
	panel.add_theme_stylebox_override("panel", frame if frame != null else ELAdventureView._style())
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	column.add_child(head)
	var title := ELMenuKit.heading(_t("Research"), 22)
	head.add_child(title)
	_points = _label("", 14, ELMenuKit.BODY_INK)
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_points.mouse_filter = Control.MOUSE_FILTER_STOP
	head.add_child(_points)
	var close := Button.new()
	close.name = "Close"
	if _kit == null or not _kit.icon_button(close, str(_kit.art.get("close", "")), _t("Close")): close.text = _t("Close")
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	column.add_child(body)
	var extent := _extent()
	var tree_box := PanelContainer.new()
	var inset: StyleBox = _kit.panel_style("box", Vector4(6, 6, 6, 6)) if look != null else null
	if inset != null: tree_box.add_theme_stylebox_override("panel", inset)
	body.add_child(tree_box)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(minf(extent.x + 12, maxf(360, room.x - SIDE_WIDTH - 96)), minf(extent.y + 12, maxf(240, room.y - 126)))
	tree_box.add_child(scroll)
	_canvas = Control.new()
	_canvas.name = "Tree"
	_canvas.custom_minimum_size = extent
	_canvas.draw.connect(_draw_tree)
	_canvas.gui_input.connect(_tree_input)
	scroll.add_child(_canvas)
	var side_box := PanelContainer.new()
	var side_style: StyleBox = _kit.panel_style("box", Vector4(10, 8, 10, 8)) if look != null else null
	if side_style != null: side_box.add_theme_stylebox_override("panel", side_style)
	body.add_child(side_box)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = SIDE_WIDTH
	side.add_theme_constant_override("separation", 6)
	side_box.add_child(side)
	var where := _label(_t(WHERE_SECOND if _second() else "Every spell your lord knows is in the reserve of each hero's spellbook, without runes. Put it into the book there."), 12, ELMenuKit.NOTE_INK)
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	where.custom_minimum_size.x = SIDE_WIDTH
	side.add_child(where)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(detail_scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 5)
	detail_scroll.add_child(_detail)
	_notice = _label("", 12, ELMenuKit.NOTE_INK)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size.x = SIDE_WIDTH
	side.add_child(_notice)
	var open := ELFirstResearch.open(state, player)
	if not open.is_empty(): selected = open[0]
	refresh()

const WHERE_SECOND := "A researched node puts a copy of each of its spells in your hero's bag. Put them into the deck there."
const RULE_SECOND_DONE := "Researched: the first copy of each in the deck has one more use in every battle."
const RULE_SECOND := "Once researched, a copy of each goes into your hero's bag, and the first copy in the deck has one more use in every battle."

func _second() -> bool:
	return state.map.profile.id == "el2"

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

func _nodes() -> Dictionary:
	return ELFirstResearch.tree(state.map.profile).nodes

func _extent() -> Vector2:
	var far := Vector2.ZERO
	for id: int in ELFirstResearch.branch(state, player):
		var corner := _box(_nodes()[id]).end
		far = Vector2(maxf(far.x, corner.x), maxf(far.y, corner.y))
	return far + MARGIN

func _box(node: Dictionary) -> Rect2:
	return Rect2(MARGIN + Vector2(int(node.x), int(node.y)) * CELL, BOX)

## A titled strip of the Options screen with `text` on it.
func _caption(text: String, featured := false) -> Control:
	var strip := PanelContainer.new()
	if _strip != null: strip.add_theme_stylebox_override("panel", _strip)
	var caption := _label(text, 15, ELMenuKit.HOVER_INK if featured else ELMenuKit.TITLE_INK)
	caption.clip_text = true
	strip.add_child(caption)
	return strip

func refresh() -> void:
	var record := ELFirstResearch.data(state, player)
	var wins := [ELSecondResearch.WIN_CREATURE, ELSecondResearch.WIN_HERO] if _second() else [ELFirstResearch.WIN_MONSTER, ELFirstResearch.WIN_HERO]
	_points.text = _t("Research points: %d   (+%d a day; battles won: +%d, against a hero +%d)") % [int(record.get("points", 0)), ELFirstResearch.income(state, player), wins[0], wins[1]]
	_points.tooltip_text = _income_tip()
	_canvas.queue_redraw()
	for child: Node in _detail.get_children(): child.queue_free()
	var node: Dictionary = _nodes().get(selected, {})
	if node.is_empty(): return
	var profile := state.map.profile
	var done := ELFirstResearch.done(state, player, selected)
	_detail.add_child(_caption(str(node.name), done))
	if node.remake:
		var note := _label(_t("A remake branch: the original tree has none for the Kinets."), 11, ELMenuKit.NOTE_INK)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = SIDE_WIDTH - 12
		_detail.add_child(note)
	var problem := ELFirstResearch.problem(state, player, selected)
	_detail.add_child(_label(_t("Researched") if done else _t("Cost: %d points") % int(node.cost), 14, ELMenuKit.HOVER_INK if done else ELMenuKit.BODY_INK))
	if not done:
		var button := Button.new()
		button.name = "ResearchNode"
		button.text = _t("Research this")
		_finger(button)
		button.disabled = not problem.is_empty()
		button.tooltip_text = _t(problem)
		button.pressed.connect(_research)
		_detail.add_child(button)
		if not problem.is_empty(): _detail.add_child(_label(_t(problem), 12, ELMenuKit.NOTE_INK))
	var known := ELFirstResearch.known(state, player)
	if not node.spells.is_empty():
		var rule := _label(_t("Researched: each of these is cast once in every battle without a rune.") if done else _t("Once researched, each of these is cast once in every battle without a rune."), 11, ELMenuKit.NOTE_INK)
		if _second(): rule.text = _t(RULE_SECOND_DONE if done else RULE_SECOND)
		rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(rule)
	for code: String in node.spells:
		var row: Dictionary = profile.table("CombatSpells")[code]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var tile := SpellTile.new()
		tile.look = _look
		tile.picture = profile.card_icon(code)
		var learnt := known.has(code)
		tile.locked = not learnt
		tile.held = done
		tile.custom_minimum_size = Vector2(40, 40)
		tile.tooltip_text = profile.text(str(row.get("ToolTip", "")))
		line.add_child(tile)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		var name := _label(profile.text(str(row.get("Name", code))), 14, ELMenuKit.BODY_INK)
		name.clip_text = true
		name.tooltip_text = tile.tooltip_text
		name.mouse_filter = Control.MOUSE_FILTER_STOP
		words.add_child(name)
		var facts := _t("Ether: %d") % int(row.get("Cost", 0))
		if learnt and not done: facts += "   " + _t("Known from a shop")
		words.add_child(_label(facts, 11, ELMenuKit.NOTE_INK))
		line.add_child(words)
		_detail.add_child(line)
	for code: String in node.dead:
		_detail.add_child(_label(_t("%s: no such spell in the game") % code, 11, ELMenuKit.DISABLED_INK))

func _research() -> void:
	var problem := ELFirstResearch.research(state, player, selected)
	_notice.text = _t(problem)
	refresh()

## Where the day's points come from: the castle and each held spell shop.
func _income_tip() -> String:
	if _second():
		var lines: Array[String] = [_t("Each day: +%d") % ELSecondResearch.DAY_POINTS,
			_t("A won battle: +%d, against a hero +%d.") % [ELSecondResearch.WIN_CREATURE, ELSecondResearch.WIN_HERO],
			_t("The first visit to a laboratory or menagerie: +%d, +%d or +%d by its rarity.") % [ELSecondResearch.LAB_POINTS.Common, ELSecondResearch.LAB_POINTS.Rare, ELSecondResearch.LAB_POINTS.Unique],
			_t("A chapter won: +%d, carried into the next chapter.") % ELSecondResearch.CHAPTER_POINTS]
		return "\n".join(lines)
	var lines: Array[String] = [_t("Each day: +%d") % ELFirstResearch.income(state, player), _t("Castle: +%d") % ELFirstResearch.BASE_POINTS]
	for item: Dictionary in state.objects.values():
		if item.get("type") == "el1_spell_shop" and item.get("alive", false) and int(item.get("owner", -1)) == player:
			lines.append("%s (%s %d): +%d" % [ELBuildingScreen.title(state.map.profile, item), state.map.profile.text("T_LEVEL"), int(item.get("level", 0)) + 1, ELFirstResearch.shop_income(item)])
	lines.append(_t("A spell shop gives +%d, +%d or +%d a day by its level.") % ELFirstResearch.SHOP_POINTS)
	lines.append(_t("A won battle: +%d, against a hero +%d.") % [ELFirstResearch.WIN_MONSTER, ELFirstResearch.WIN_HERO])
	return "\n".join(lines)

func _tree_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	for id: int in ELFirstResearch.branch(state, player):
		if _box(_nodes()[id]).has_point(event.position):
			selected = id
			_notice.text = ""
			refresh()
			if event.double_click and ELFirstResearch.problem(state, player, id).is_empty(): _research()
			return

## Links run square, as the frame's own lines do: down from the prerequisite,
## across just above the node, and down into it.
func _draw_link(from: Rect2, to: Rect2, lit: bool, chosen := false) -> void:
	var start := Vector2(from.get_center().x, from.end.y)
	var end := Vector2(to.get_center().x, to.position.y)
	var turn := end.y - 8.0
	var points := PackedVector2Array([start, Vector2(start.x, turn), Vector2(end.x, turn), end])
	if lit or chosen: _canvas.draw_polyline(points, Color(0, 0, 0, 0.7), 4.0)
	_canvas.draw_polyline(points, ELMenuKit.HOVER_INK if chosen else (ELMenuKit.TITLE_INK if lit else LINK), 2.0 if lit or chosen else 1.0)

func _draw_tree() -> void:
	var nodes := _nodes()
	var branch := ELFirstResearch.branch(state, player)
	var open := ELFirstResearch.open(state, player)
	var points := ELFirstResearch.points(state, player)
	# Unwalked links first, so the walked ones lie over them.
	for lit: bool in [false, true]:
		for id: int in branch:
			for parent: int in nodes[id].parents:
				if ELFirstResearch.done(state, player, parent) == lit: _draw_link(_box(nodes[parent]), _box(nodes[id]), lit)
	# Links share their runs between rows, so the selected node's own
	# prerequisites are picked out over the rest.
	if nodes.has(selected):
		for parent: int in nodes[selected].parents: _draw_link(_box(nodes[parent]), _box(nodes[selected]), true, true)
	for id: int in branch:
		var node: Dictionary = nodes[id]
		var box := _box(node)
		var done := ELFirstResearch.done(state, player, id)
		# Second game: a node above the chapter's rarity is drawn as closed.
		var ready := open.has(id) and (not _second() or ELSecondResearch.capped(state, id).is_empty())
		var affordable := ready and points >= int(node.cost)
		var body := Rect2(box.position + Vector2(0, TITLE_HEIGHT - 1), Vector2(box.size.x, box.size.y - TITLE_HEIGHT + 1))
		_canvas.draw_rect(body, Color("0a0a0ae8"))
		_canvas.draw_rect(body, ELMenuKit.TITLE_INK if done else LINK, false, 1.0)
		var bar := Rect2(box.position, Vector2(box.size.x, TITLE_HEIGHT))
		if _strip != null:
			_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_canvas.draw_style_box(_strip, bar)
			if not done and not ready: _canvas.draw_rect(bar, Color(0, 0, 0, 0.45))
		else: _canvas.draw_rect(bar, Color("2a2418"))
		var ink := ELMenuKit.HOVER_INK if done else (ELMenuKit.TITLE_INK if ready else ELMenuKit.DISABLED_INK)
		var price := "" if done else (_t("free") if int(node.cost) == 0 else str(int(node.cost)))
		var price_width := _font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x if not price.is_empty() else 0.0
		_canvas.draw_string(_font, bar.position + Vector2(5, 14), str(node.name), HORIZONTAL_ALIGNMENT_LEFT, bar.size.x - 14 - price_width, 11, ink)
		if not price.is_empty():
			_canvas.draw_string(_font, bar.position + Vector2(bar.size.x - 5 - price_width, 14), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ELMenuKit.HOVER_INK if affordable else (ELMenuKit.BODY_INK if ready else ELMenuKit.DISABLED_INK))
		var count: int = node.spells.size()
		var row_width := count * ICON + maxi(0, count - 1) * ICON_GAP
		var at := Vector2(roundf(body.position.x + (body.size.x - row_width) * 0.5), body.position.y + 5)
		for code: String in node.spells:
			var slot := Rect2(at, Vector2(ICON, ICON))
			if _look.frame != null: _canvas.draw_texture_rect(_look.frame, slot, false)
			var picture: Texture2D = state.map.profile.card_icon(code)
			if picture != null: _canvas.draw_texture_rect(picture, slot, false, Color.WHITE if done or ready else LOCKED_TINT)
			if not done and not ready and _look.veil != null: _canvas.draw_texture_rect(_look.veil, slot, false, Color(ELListLook.VEIL_TINT, 0.8))
			if done and _look.hover != null: _canvas.draw_texture_rect(_look.hover, slot, false)
			at.x += ICON + ICON_GAP
		if count == 0: _canvas.draw_string(_font, body.position + Vector2(0, 20), _t("no spells"), HORIZONTAL_ALIGNMENT_CENTER, body.size.x, 11, ELMenuKit.DISABLED_INK)
		if id == selected:
			_canvas.draw_rect(box.grow(2), Color(0, 0, 0, 0.8), false, 1.0)
			_canvas.draw_rect(box.grow(1), ELMenuKit.HOVER_INK, false, 2.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and event is InputEventKey and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()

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
