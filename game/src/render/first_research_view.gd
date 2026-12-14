class_name ELFirstResearchView
extends Control
## The Research screen of the optional research ruleset (ELFirstResearch): the
## lord's branch of the original's unused tree, drawn by its own grid, and the
## spells a hero may take. A remake screen (the original never had one), built
## from the original's interface pieces through ELMenuKit: the Options frame
## and stone around both panels, titled bars in the frame's bronze, and the
## combat lists' spell tiles (ELListLook) with their own marks, the dark veil
## on what cannot be used yet and the bright border on what is held.
signal closed
## The panel is laid out for this screen and enlarged on larger ones.
const DESIGN := Vector2(1280, 720)
## The tree's grid and node at their smallest; the nodes widen (and the rows
## part) to fill the tree panel.
const CELL := Vector2(72, 64)
const ICON := 22.0
const ICON_GAP := 3.0
const TITLE_HEIGHT := 18.0
const BOX := Vector2(136, TITLE_HEIGHT + ICON + 7)
const MARGIN := Vector2(12, 12)
const SIDE_WIDTH := 320.0
const WIDEST := 1.6
## A wide branch narrows its nodes this far before it scrolls.
const NARROWEST := 0.84
const TALLEST := 1.3
## A link not yet walked, in the frame's bronze; a walked one in the title ink.
const LINK := Color("6b5836")
const BRONZE := Color("8a7347")
const NODE_FILL := Color("0d0c0aeb")
const LOCKED_TINT := Color(0.62, 0.62, 0.62)
## A researched node: its frame, name and a wash over its spells.
const DONE_INK := Color("7fd36a")
const DONE_WASH := Color(0.36, 0.78, 0.3, 0.13)
## A node the lord can research now and pay for glows, pulsing softly as the
## Autochess shop's copies that complete an evolution do.
const READY_GLOW := Color("ffd98a")
## The glow's reach in pixels beyond the node, drawn in that many steps.
const GLOW_REACH := 16
const GLOW_SPEED := 4.0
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
## The grid and node as laid out for the panel's room (see CELL and BOX).
var _cell := CELL
var _box_size := BOX
## Where the tree starts in its panel: centred when narrower than the panel.
var _origin := MARGIN
## The grid cell of the branch's leftmost and topmost nodes: the branches
## leave the tree's other columns empty.
var _first := Vector2.ZERO
var _scroll: ScrollContainer
## A node on screen glows, so the tree is drawn again every frame.
var _glowing := false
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
	var title := ELMenuKit.heading(_t("Research"), 24)
	head.add_child(title)
	_points = _label("", 15, ELMenuKit.BODY_INK)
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
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	# The tree panel takes the room the side panel leaves; the tree is fitted
	# to it once it is laid out (_fit).
	var tree_box := _framed(body, _t("Research tree"))
	tree_box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree_box.add_child(_scroll)
	_canvas = Control.new()
	_canvas.name = "Tree"
	_canvas.custom_minimum_size = _extent()
	_canvas.draw.connect(_draw_tree)
	_canvas.gui_input.connect(_tree_input)
	_scroll.add_child(_canvas)
	_scroll.resized.connect(_fit)
	var side := _framed(body, _t("Selected research"))
	side.custom_minimum_size.x = SIDE_WIDTH
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(detail_scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 6)
	detail_scroll.add_child(_detail)
	_notice = _label("", 12, ELMenuKit.NOTE_INK)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size.x = SIDE_WIDTH
	side.add_child(_notice)
	var where := _label(_t("Every spell your lord knows is in the reserve of each hero's spellbook, without runes. Put it into the book there."), 12, ELMenuKit.NOTE_INK)
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	where.custom_minimum_size.x = SIDE_WIDTH
	side.add_child(where)
	var open := ELFirstResearch.open(state, player)
	if not open.is_empty(): selected = open[0]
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

func _nodes() -> Dictionary:
	return ELFirstResearch.tree(state.map.profile).nodes

func _extent() -> Vector2:
	var far := Vector2.ZERO
	for id: int in ELFirstResearch.branch(state, player):
		var corner := _box(_nodes()[id]).end
		far = Vector2(maxf(far.x, corner.x), maxf(far.y, corner.y))
	return far + MARGIN

func _box(node: Dictionary) -> Rect2:
	return Rect2(_origin + (Vector2(int(node.x), int(node.y)) - _first) * _cell, _box_size)

## Fits the tree to its panel: the nodes widen (or narrow a little) and the
## rows part (or close up a little) until it fills the panel, within WIDEST and TALLEST, and what
## stays narrower than the panel is centred in it.
func _fit() -> void:
	if _scroll == null or _scroll.size.x < 10: return
	_first = Vector2(INF, INF)
	for id: int in ELFirstResearch.branch(state, player):
		_first = _first.min(Vector2(int(_nodes()[id].x), int(_nodes()[id].y)))
	if _first.x == INF: _first = Vector2.ZERO
	_cell = CELL
	_box_size = BOX
	_origin = MARGIN
	var smallest := _extent() - MARGIN * 2
	var room := _scroll.size - MARGIN * 2 - Vector2(6, 6)
	var widen := clampf(room.x / maxf(1.0, smallest.x), NARROWEST, WIDEST)
	var rows := maxf(1.0, (smallest.y - BOX.y) / CELL.y)
	# Rows close up to a gap of 12 under each node (room for the links to
	# turn in) before the tree scrolls.
	var step := clampf((room.y - BOX.y) / rows, BOX.y + 12.0, CELL.y * TALLEST)
	_cell = Vector2(roundf(CELL.x * widen), roundf(step))
	_box_size = Vector2(roundf(BOX.x * widen), BOX.y)
	var extent := _extent() - MARGIN
	_origin = MARGIN + (((_scroll.size - Vector2(6, 6)) - extent - MARGIN) * 0.5).max(Vector2.ZERO).floor()
	_canvas.custom_minimum_size = _extent()
	_canvas.queue_redraw()

func refresh() -> void:
	var record := ELFirstResearch.data(state, player)
	_points.text = _t("Research points: %d   (+%d a day; battles won: +%d, against a hero +%d)") % [int(record.get("points", 0)), ELFirstResearch.income(state, player), ELFirstResearch.WIN_MONSTER, ELFirstResearch.WIN_HERO]
	_points.tooltip_text = _income_tip()
	_canvas.queue_redraw()
	for child: Node in _detail.get_children(): child.queue_free()
	var node: Dictionary = _nodes().get(selected, {})
	if node.is_empty(): return
	var profile := state.map.profile
	var done := ELFirstResearch.done(state, player, selected)
	var known := ELFirstResearch.known(state, player)
	# The node as the tree shows it: its spells side by side, then its name.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	_detail.add_child(top)
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", _node_style(DONE_INK if done else BRONZE, 2))
	top.add_child(strip)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 2)
	strip.add_child(tiles)
	for code: String in node.spells:
		var tile := SpellTile.new()
		tile.look = _look
		tile.picture = profile.card_icon(code)
		tile.held = done
		tile.custom_minimum_size = Vector2(30, 30)
		tiles.add_child(tile)
	var name := _label(_t(ELFirstResearch.title(node)), 18, DONE_INK if done else ELMenuKit.TITLE_INK)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(name)
	var rule := _label(_t("Researched: each of these is cast once in every battle without a rune.") if done else _t("Once researched, each of these is cast once in every battle without a rune."), 12, ELMenuKit.BODY_INK)
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.custom_minimum_size.x = SIDE_WIDTH - 12
	if not node.spells.is_empty(): _detail.add_child(rule)
	if node.remake:
		var note := _label(_t("A remake branch: the original tree has none for the Kinets."), 11, ELMenuKit.NOTE_INK)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = SIDE_WIDTH - 12
		_detail.add_child(note)
	# What it needs: the nodes above it.
	_detail.add_child(TitleBar.make(_t("Requirements"), _font, 15, false))
	var needs: Array[String] = []
	for parent: int in node.parents: needs.append(_t(ELFirstResearch.title(_nodes()[parent])))
	_detail.add_child(_inset(_label(", ".join(needs) if not needs.is_empty() else _t("None."), 13, ELMenuKit.BODY_INK)))
	_detail.add_child(TitleBar.make(_t("Research cost"), _font, 15, false))
	var problem := ELFirstResearch.problem(state, player, selected)
	_detail.add_child(_inset(_label(_t("Researched") if done else _t("Cost: %d points") % int(node.cost), 14, DONE_INK if done else ELMenuKit.BODY_INK)))
	if not done:
		var button := Button.new()
		button.name = "ResearchNode"
		button.text = _t("Research this")
		_finger(button)
		button.disabled = not problem.is_empty()
		button.tooltip_text = _t(problem)
		button.pressed.connect(_research)
		_detail.add_child(button)
		if not problem.is_empty(): _detail.add_child(_inset(_label(_t(problem), 12, ELMenuKit.NOTE_INK)))
	_detail.add_child(TitleBar.make(_t("Unlocks spells"), _font, 15, false))
	for code: String in node.spells:
		var row: Dictionary = profile.table("CombatSpells")[code]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var tile := SpellTile.new()
		tile.look = _look
		tile.picture = profile.card_icon(code)
		var learnt := known.has(code)
		tile.locked = not learnt
		tile.held = done
		tile.custom_minimum_size = Vector2(44, 44)
		tile.tooltip_text = profile.text(str(row.get("ToolTip", "")))
		line.add_child(tile)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		var spell := _label(profile.text(str(row.get("Name", code))), 16, ELMenuKit.BODY_INK)
		spell.clip_text = true
		spell.tooltip_text = tile.tooltip_text
		spell.mouse_filter = Control.MOUSE_FILTER_STOP
		words.add_child(spell)
		var facts := _t("Ether: %d") % int(row.get("Cost", 0))
		if learnt and not done: facts += "   " + _t("Known from a shop")
		words.add_child(_label(facts, 12, ELMenuKit.NOTE_INK))
		line.add_child(words)
		_detail.add_child(_inset(line))
	for code: String in node.dead:
		_detail.add_child(_inset(_label(_t("%s: no such spell in the game") % code, 11, ELMenuKit.DISABLED_INK)))

## A section's line, set in from the bar above it.
func _inset(control: Control) -> Control:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 4)
	if control is Label:
		(control as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		control.custom_minimum_size.x = SIDE_WIDTH - 20
	margin.add_child(control)
	return margin

## A node's dark plate with rounded corners in `border`.
static func _node_style(border: Color, width := 1, fill := NODE_FILL) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(4)
	style.corner_detail = 4
	style.anti_aliasing = true
	style.set_content_margin_all(4)
	return style

func _research() -> void:
	var problem := ELFirstResearch.research(state, player, selected)
	_notice.text = _t(problem)
	refresh()

## Where the day's points come from: the castle and each held spell shop.
func _income_tip() -> String:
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

## The link from a prerequisite to the node it opens: down from the first,
## across, and down into the second. It turns just above the node it opens,
## or (when that would run behind another node) just under the
## prerequisite, or else between the rows in a free lane beside the nodes in
## its way. Walked links are the researched green; the selected node's own
## prerequisites are picked out in the bright ink.
func _draw_link(from: Rect2, to: Rect2, lit: bool, chosen := false) -> void:
	var points := _route(from, to)
	if lit or chosen: _canvas.draw_polyline(points, Color(0, 0, 0, 0.7), 4.0)
	var ink := ELMenuKit.HOVER_INK if chosen else (Color(DONE_INK, 0.85) if lit else LINK)
	_canvas.draw_polyline(points, ink, 2.0 if lit or chosen else 1.0)

func _route(from: Rect2, to: Rect2) -> PackedVector2Array:
	var start := Vector2(from.get_center().x, from.end.y)
	var end := Vector2(to.get_center().x, to.position.y)
	var gap := maxf(4.0, _cell.y - _box_size.y)
	var late := end.y - minf(8.0, gap * 0.5)
	var early := start.y + minf(8.0, gap * 0.5)
	var best := PackedVector2Array()
	var fewest := INF
	for turn: float in [late, early]:
		var points := PackedVector2Array([start, Vector2(start.x, turn), Vector2(end.x, turn), end])
		var crossed := _crossings(points, from, to)
		if crossed == 0: return points
		if crossed < fewest:
			fewest = crossed
			best = points
	# Both ways run behind a node: drop under the prerequisite, go across to
	# a lane between columns, down it to the row above the node, and over.
	var lane_x := _free_lane(start.y, late, end.x, from, to)
	if not is_nan(lane_x):
		var points := PackedVector2Array([start, Vector2(start.x, early), Vector2(lane_x, early), Vector2(lane_x, late), Vector2(end.x, late), end])
		if _crossings(points, from, to) < fewest: return points
	return best

## How many nodes (other than the link's own two) the path runs behind.
func _crossings(points: PackedVector2Array, from: Rect2, to: Rect2) -> int:
	var count := 0
	for id: int in ELFirstResearch.branch(state, player):
		var box := _box(_nodes()[id]).grow(-1)
		if box.is_equal_approx(from.grow(-1)) or box.is_equal_approx(to.grow(-1)): continue
		for i in points.size() - 1:
			var a := points[i]
			var b := points[i + 1]
			var span := Rect2(a.min(b), (b - a).abs()).grow(0.5)
			if span.intersects(box):
				count += 1
				break
	return count

## The x of a vertical lane from `top` to `bottom` that runs behind no node,
## nearest to `near`: the middles of the gaps between grid columns.
func _free_lane(top: float, bottom: float, near: float, from: Rect2, to: Rect2) -> float:
	var best := NAN
	var nearest := INF
	var left := INF
	var right := -INF
	for id: int in ELFirstResearch.branch(state, player):
		var box := _box(_nodes()[id])
		left = minf(left, box.position.x)
		right = maxf(right, box.end.x)
	var x := left - _cell.x * 0.5
	while x <= right + _cell.x * 0.5:
		for lane: float in [x, x + _box_size.x + (_cell.x - fmod(_box_size.x, _cell.x)) * 0.5]:
			var path := PackedVector2Array([Vector2(lane, top), Vector2(lane, bottom)])
			if _crossings(path, from, to) == 0 and absf(lane - near) < nearest:
				nearest = absf(lane - near)
				best = lane
		x += _cell.x
	return best

## Keeps the glow of nodes that can be researched now pulsing.
func _process(_delta: float) -> void:
	if _canvas != null and _glowing: _canvas.queue_redraw()

func _draw_tree() -> void:
	var nodes := _nodes()
	var branch := ELFirstResearch.branch(state, player)
	var open := ELFirstResearch.open(state, player)
	var points := ELFirstResearch.points(state, player)
	var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * GLOW_SPEED)
	_glowing = false
	# Every glow before any link or node, so no node covers another's.
	for id: int in branch:
		var node: Dictionary = nodes[id]
		if ELFirstResearch.done(state, player, id) or not open.has(id) or points < int(node.cost): continue
		_glowing = true
		var box := _box(node)
		for reach in range(GLOW_REACH, 0, -1):
			var fade := 1.0 - float(reach) / float(GLOW_REACH + 1)
			_canvas.draw_rect(box.grow(reach), Color(READY_GLOW, 0.13 * pulse * fade))
	# Unwalked links first, so the walked ones lie over them.
	for lit: bool in [false, true]:
		for id: int in branch:
			for parent: int in nodes[id].parents:
				if ELFirstResearch.done(state, player, parent) == lit: _draw_link(_box(nodes[parent]), _box(nodes[id]), lit)
	# Links share their runs between rows, so the selected node's own
	# prerequisites are picked out over the rest.
	if nodes.has(selected):
		for parent: int in nodes[selected].parents: _draw_link(_box(nodes[parent]), _box(nodes[selected]), true, true)
	var title_size := 13 if _box_size.x >= 170 else 12
	for id: int in branch:
		var node: Dictionary = nodes[id]
		var box := _box(node)
		var done := ELFirstResearch.done(state, player, id)
		var ready := open.has(id)
		var affordable := ready and points >= int(node.cost)
		var border := DONE_INK if done else (Color(READY_GLOW, 0.55 + 0.45 * pulse) if affordable else (BRONZE if ready else LINK))
		_canvas.draw_style_box(_node_style(border, 2 if done or affordable else 1), box)
		if done: _canvas.draw_rect(box.grow(-2), DONE_WASH)
		# The name bar inside the frame, a line under it.
		var bar := Rect2(box.position + Vector2(3, 3), Vector2(box.size.x - 6, TITLE_HEIGHT))
		if _strip != null: _canvas.draw_style_box(_strip, bar)
		else: _canvas.draw_rect(bar, Color("2a2418"))
		if not done and not ready: _canvas.draw_rect(bar, Color(0, 0, 0, 0.45))
		if done: _canvas.draw_rect(bar, Color(DONE_WASH, 0.3))
		_canvas.draw_line(Vector2(box.position.x + 3, bar.end.y + 1), Vector2(box.end.x - 3, bar.end.y + 1), Color(border, 0.5), 1.0)
		var ink := DONE_INK if done else (ELMenuKit.HOVER_INK if affordable else (ELMenuKit.TITLE_INK if ready else ELMenuKit.DISABLED_INK))
		var price := "" if done else (_t("free") if int(node.cost) == 0 else str(int(node.cost)))
		var price_width := _font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x if not price.is_empty() else 0.0
		# A long name (most are longer in Russian) gives up a point or two of
		# size before it is cut.
		var name := _t(ELFirstResearch.title(node))
		var room := bar.size.x - 16 - price_width
		var font_size := title_size
		while font_size > 9 and _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room: font_size -= 1
		var baseline := bar.position.y + floorf((bar.size.y + _font.get_ascent(title_size) - _font.get_descent(title_size)) * 0.5)
		_canvas.draw_string(_font, Vector2(bar.position.x + 6, baseline), name, HORIZONTAL_ALIGNMENT_LEFT, room, font_size, ink)
		if not price.is_empty():
			_canvas.draw_string(_font, Vector2(bar.end.x - 6 - price_width, baseline), price, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, ELMenuKit.HOVER_INK if affordable else (ELMenuKit.BODY_INK if ready else ELMenuKit.DISABLED_INK))
		var count: int = node.spells.size()
		var row_width := count * ICON + maxi(0, count - 1) * ICON_GAP
		var below := Rect2(Vector2(box.position.x, bar.end.y + 2), Vector2(box.size.x, box.end.y - bar.end.y - 2))
		var at := Vector2(roundf(below.position.x + (below.size.x - row_width) * 0.5), roundf(below.position.y + (below.size.y - ICON) * 0.5))
		for code: String in node.spells:
			var slot := Rect2(at, Vector2(ICON, ICON))
			if _look.frame != null: _canvas.draw_texture_rect(_look.frame, slot, false)
			var picture: Texture2D = state.map.profile.card_icon(code)
			if picture != null: _canvas.draw_texture_rect(picture, slot, false, Color.WHITE if done or ready else LOCKED_TINT)
			if not done and not ready and _look.veil != null: _canvas.draw_texture_rect(_look.veil, slot, false, Color(ELListLook.VEIL_TINT, 0.8))
			if done and _look.hover != null: _canvas.draw_texture_rect(_look.hover, slot, false)
			at.x += ICON + ICON_GAP
		if count == 0: _canvas.draw_string(_font, Vector2(below.position.x, below.get_center().y + 4), _t("no spells"), HORIZONTAL_ALIGNMENT_CENTER, below.size.x, 11, ELMenuKit.DISABLED_INK)
		if id == selected:
			var mark := _node_style(ELMenuKit.HOVER_INK, 2, Color.TRANSPARENT)
			mark.set_corner_radius_all(5)
			_canvas.draw_style_box(_node_style(Color(0, 0, 0, 0.8), 1, Color.TRANSPARENT), box.grow(3))
			_canvas.draw_style_box(mark, box.grow(2))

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
