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
const RESOURCE_ICON := preload("res://assets/ui/research-resource.png")
const ICON_MOST := 52.0
const ICON_LEAST := 14.0
const TITLE := 54.0
const TAIL := 18.0
const PRICE_HEIGHT := 13.0
const NUMERALS := ["I", "II", "III", "IV", "V"]
const LINK := Color("6b5836")
const BRONZE := Color("8a7347")
const GOLD := Color("e3bd6c")
const ALTERNATIVE := Color("78d9c6")
const LOCKED_TINT := Color(0.64, 0.64, 0.68)
## Horizontal guides in editor columns, counted from one. The editor needs
## whole slots. Here a chain can share a column, and a half step can leave
## room for a line passing through a tier. Forks and joins center themselves.
const TRACKS := {
	# Kinets
	"FRWN": 1.5, "WLWD": 2.5, "WLFC": 3.5, "FDBK": 4.5,
	"AVMK": 4, "AVAS": 5, "LMWA": 5.5,
	"GBBR": 1.5, "COPL": 2.5, "SHSP": 3.5, "CLSP": 4.5, "FURY": 5,
	# Chaots
	"ERQA": 0.5, "WNFL": 1.5, "RNST": 1, "ANHL": 5, "COMT": 7,
	"DRAT": 5.5, "ORSH": 4.5,
	# Vitals
	"LSHE": 4.5, "CMBN": 0.5, "SPLK": 1.5, "TRAD": 0.5, "CANV": 1.5,
	"MAHO": 3.5, "MYHO": 3.5, "FRNT": 3.5,
	"TNSA": 2, "ANTN": 2, "STWO": 7, "ASLT": 7, "VTLY": 7,
	# Synthets
	"BRMC": 5.5, "BDEX": 3.5, "RPST": 4.5, "SLRP": 5.5, "PRFY": 5.5,
	"BRAB": 6.5, "IRAB": 6.5, "STAB": 6.5,
	"BRMZ": 0.5, "IRMZ": 0.5, "STMZ": 0.5, "DPGS": 1.5, "FRGS": 2.5,
}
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
var _scroll: ScrollContainer
var _detail: VBoxContainer
var _action: VBoxContainer
var _notice: Label
var _font: Font
var _side := SIDE_WIDTH
var _sidebar: VBoxContainer
var _compact := false
## A spell on screen glows, so the banners are drawn again every frame.
var _glowing := false
## Laid out for the canvas: each banner's cloth, and each spell's cell.
var _cloths: Array[Rect2] = []
var _tiers: Array[Rect2] = []
var _cells := {}
var _icon := ICON_MOST
var _links: Array[Dictionary] = []
## What the lord knows and can buy, read once for each refresh: the banners
## are drawn every frame while something glows.
var _facts := {}
## On a touch device the small print grows and buttons are finger-high.
var _touch := ELTouchInput.wanted()
## Custom banners can supply exact columns for every spell, including forks.
var center_forks := true

func build(session: ELAdventureSession, lord: int) -> void:
	state = session
	player = lord
	var profile := state.map.profile
	_kit = ELMenuKit.for_profile(profile)
	var look: Theme = _kit.theme() if _kit != null else null
	if look != null: theme = look
	_look = ELListLook.load(profile)
	_font = look.default_font if look != null and look.default_font != null else ThemeDB.fallback_font
	position = Vector2.ZERO
	_fit_view()
	if is_inside_tree(): get_viewport().size_changed.connect(_fit_view)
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
	_sidebar = _framed(body, _t("Selected research"))
	_sidebar.custom_minimum_size.x = _side
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sidebar.add_child(_scroll)
	var contents := VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation", 8)
	_scroll.add_child(contents)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 6)
	contents.add_child(_detail)
	contents.add_child(_note(_t("Teal arrows mean any one of the linked spells is enough."), 12, ALTERNATIVE))
	contents.add_child(_note(_t("Points spent in a banner open its layers. Points spent in the other two count half."), 12, ELMenuKit.NOTE_INK))
	_notice = _note("", 13, ELMenuKit.HOVER_INK)
	_sidebar.add_child(_notice)
	# Keep the action reachable even for cards with a long description.
	_action = VBoxContainer.new()
	_sidebar.add_child(_action)
	# Before anything is bought, the gift of the start is news.
	var gift: Array = ELFirstResearch.data(state, player).found
	if ELFirstResearch.unlocked(state, player).size() == 1 and not gift.is_empty(): _notice.text = _t("Found for free: %s") % _spell_name(gift[0])
	refresh()

func _fit_view() -> void:
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else DESIGN
	if view.x <= 0 or view.y <= 0: return
	var zoom := maxf(1.0, floorf(minf(view.x / DESIGN.x, view.y / DESIGN.y) * 4.0) / 4.0)
	scale = Vector2.ONE * zoom
	size = view / zoom
	var width := SIDE_WIDTH if size.x >= 1200 else SIDE_NARROW
	var compact := size.y < 680
	if width == _side and compact == _compact: return
	_side = width
	_compact = compact
	if _sidebar == null: return
	_sidebar.custom_minimum_size.x = _side
	_read()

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
	return label

func _spell_name(code: String) -> String:
	var profile := state.map.profile
	return profile.text(str(profile.table("CombatSpells")[code].get("Name", code)))

# --- The side panel --------------------------------------------------------------

func refresh() -> void:
	var record := ELFirstResearch.data(state, player)
	_points.text = _t("Research points: %d   (+%d/day, monsters +10–30, heroes +18–50)") % [int(record.get("points", 0)), ELFirstResearch.income(state, player)]
	_points.tooltip_text = _income_tip()
	_refresh_banners()
	_read()

func _refresh_banners() -> void:
	var record := ELFirstResearch.data(state, player)
	_facts.clear()
	var sets := ELFirstResearch.banners(state, player)
	for banner in sets.size():
		for code: String in sets[banner].spells:
			var open := ELFirstResearch.is_open(state, player, code)
			_facts[code] = {"copies": ELFirstResearch.copies(state, player, code), "found": ELFirstResearch.found(state, player, code), "price": ELFirstResearch.price(state, player, code),
				"open": open, "buy": open and ELFirstResearch.price(state, player, code) <= int(record.get("points", 0))}
	_route_links()
	_canvas.queue_redraw()

## The panel reads the spell under the pointer, or else the chosen one.
func _read() -> void:
	_scroll.scroll_vertical = 0
	for child: Node in _detail.get_children(): child.queue_free()
	for child: Node in _action.get_children(): child.queue_free()
	_notice.visible = not _notice.text.is_empty()
	_action.hide()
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
	if known:
		_detail.add_child(TitleBar.make(_t("Copies for each hero: %d of %d") % [int(fact.copies), ELFirstResearch.COPIES], _font, 15, false))
		if fact.found: _detail.add_child(_inset(_label(_t("Found for free."), 13, ELMenuKit.HOVER_INK)))
		_detail.add_child(_inset(_label(_t("Each copy is cast once in every battle without a rune."), 13, ELMenuKit.NOTE_INK)))
	else:
		_detail.add_child(TitleBar.make(_t("Requirements"), _font, 15, false))
		var needs := _needs(code)
		_detail.add_child(_inset(_label("\n".join(needs) if not needs.is_empty() else _t("None."), 13, ELMenuKit.BODY_INK)))
	if int(fact.copies) < ELFirstResearch.COPIES: _offer(code, fact)
	_leads_to(ELFirstResearch.place(state, player, code))

## On short screens keep all four dragons visible in one row. The compact
## portraits still give the full name and tier on hover.
func _leads_to(at: Dictionary) -> void:
	if at.children.is_empty(): return
	var strip := HBoxContainer.new() if _compact else null
	if _compact:
		var caption := _label(_t("Leads to"), 13, GOLD)
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		strip.add_child(caption)
		_detail.add_child(_inset(strip))
	else:
		_detail.add_child(TitleBar.make(_t("Leads to"), _font, 15, false))
	var spells: Dictionary = ELFirstResearch.banners(state, player)[at.banner].spells
	for child: String in at.children:
		var icon := TextureRect.new()
		icon.texture = state.map.profile.card_icon(child)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(22, 22)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if _compact:
			icon.tooltip_text = "%s · %s" % [NUMERALS[spells[child].layer], _spell_name(child)]
			strip.add_child(icon)
			continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 7)
		line.add_child(icon)
		var tier := _label(NUMERALS[spells[child].layer], 13, GOLD)
		tier.custom_minimum_size.x = 21
		tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(tier)
		var title := _label(_spell_name(child), 13, ELMenuKit.BODY_INK)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(title)
		_detail.add_child(_inset(line))

func _offer(code: String, fact: Dictionary) -> void:
	var offer := _t(["Research: %d points", "Second copy: %d points", "Third copy: %d points"][int(fact.copies)]) % int(fact.price)
	if code != selected:
		# The button buys the chosen spell; one only under the pointer is read.
		_detail.add_child(_inset(_label(offer, 15, ELMenuKit.BODY_INK)))
		return
	_action.show()
	var button := Button.new()
	var problem := ELFirstResearch.problem(state, player, code)
	button.name = "ResearchSpell"
	button.text = offer
	_finger(button)
	button.disabled = not problem.is_empty()
	button.tooltip_text = _t(problem)
	button.pressed.connect(_research)
	_action.add_child(button)
	# Missing progress or parents are already named under Requirements.
	if not problem.is_empty() and fact.open: _action.add_child(_inset(_label(_t(problem), 13, ELMenuKit.NOTE_INK)))

## What an unknown spell still needs besides its price.
func _needs(code: String) -> Array[String]:
	var result: Array[String] = []
	var at := ELFirstResearch.place(state, player, code)
	if not ELFirstResearch.prerequisite_met(state, player, at):
		var names: Array[String] = []
		for parent: String in at.parents: names.append(_spell_name(parent))
		result.append(_t("%s first") % names[0] if names.size() == 1 else _t("Any one of %s") % _t(" or ").join(names))
	var short := ELFirstResearch.missing(state, player, code)
	if short > 0: result.append(_t("Layer %s: %d more points in this banner") % [NUMERALS[at.layer], short])
	if result.is_empty() and not at.parents.is_empty():
		var learned: Array[String] = []
		for parent: String in at.parents:
			if _facts[parent].copies > 0: learned.append(_spell_name(parent))
		result.append(_t("Unlocked by %s") % ", ".join(learned))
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

## A two or three step chain inside a tier takes two or three rows.
## A card without a same-tier link stays at the tier's vertical center.
static func _stack(code: String, spells: Dictionary, ranks: Dictionary) -> int:
	if ranks.has(code): return ranks[code]
	var rank := 0
	for parent: String in spells[code].parents:
		if spells[parent].layer == spells[code].layer:
			rank = maxi(rank, _stack(parent, spells, ranks) + 1)
	ranks[code] = rank
	return rank

static func _span(codes: Array, tracks: Dictionary) -> Vector2:
	var span := Vector2(INF, -INF)
	for code: String in codes:
		span.x = minf(span.x, tracks[code])
		span.y = maxf(span.y, tracks[code])
	return span

## The tiers align across the three banners. Give extra height only to
## tiers with stacks, and divide the width in proportion to the branches.
func _lay_out() -> void:
	_cloths.clear()
	_cells.clear()
	_tiers.clear()
	_links.clear()
	var sets := ELFirstResearch.banners(state, player)
	var room := _canvas.size
	if sets.is_empty() or room.x < 10 or room.y < TITLE + TAIL: return
	var tracks := {}
	var ranks := {}
	var rows := [1, 1, 1, 1, 1]
	var spans: Array[Vector2] = []
	var columns := 0.0
	for banner: Dictionary in sets:
		var spells: Dictionary = banner.spells
		for code: String in spells:
			tracks[code] = float(TRACKS.get(code, spells[code].column + 1))
		for at: Dictionary in spells.values():
			for parent: String in at.parents:
				if at.layer == spells[parent].layer:
					rows[at.layer] = maxi(rows[at.layer], _stack(at.code, spells, ranks) + 1)
			var peers: Array = at.parents if at.parents.size() > 1 else at.children
			if center_forks and peers.size() > 1:
				var ends := _span(peers, tracks)
				tracks[at.code] = (ends.x + ends.y) * 0.5
		var span := _span(spells.keys(), tracks)
		spans.append(span)
		columns += span.y - span.x + 1.0

	var axis := clampf(roundf(room.x / 16), 42, 66)
	var gap := clampf(roundf(room.x / 110), 5, 12)
	var dx := (room.x - axis - (gap * 2) * sets.size()) / columns
	var available := room.y - TITLE - TAIL
	var lines := 0
	for count: int in rows: lines += count
	var extra := lines - rows.size()
	var max_height := (available - extra * 26 - rows.size() * 32) / lines
	_icon = floorf(clampf(minf(dx - clampf(dx * 0.16, 3, 9), max_height), ICON_LEAST, ICON_MOST))
	var pitch := _icon + clampf((available - _icon * lines) / lines - 3, 26, 40)
	var single := (available - extra * pitch) / rows.size()
	var bottom := room.y - TAIL
	for count: int in rows:
		var height := single + (count - 1) * pitch
		bottom -= height
		_tiers.append(Rect2(0, bottom, axis, height))
	var left := axis + gap
	for index in sets.size():
		var span := spans[index]
		var width := (span.y - span.x + 1.0) * dx + gap
		_cloths.append(Rect2(roundf(left), 0, roundf(left + width) - roundf(left), room.y))
		for at: Dictionary in sets[index].spells.values():
			var x := left + gap * 0.5 + (float(tracks[at.code]) - span.x + 0.5) * dx
			var y := _tiers[at.layer].get_center().y
			if ranks.has(at.code):
				y += ((rows[at.layer] - 1) * 0.5 - ranks[at.code]) * pitch
			var hit := Vector2(floorf(dx), minf(pitch, single) - 2)
			_cells[at.code] = Rect2(Vector2(x, y) - hit * 0.5, hit)
		left += width + gap
	_route_links()
	_canvas.queue_redraw()

func _picture(cell: Rect2) -> Rect2:
	return Rect2((cell.get_center() - Vector2.ONE * (_icon * 0.5)).round(), Vector2.ONE * _icon)

## Route a fork from one common stem, even if it unlocks cards in two
## different tiers. Joins have one arrowhead. Long runs turn close to
## their source so the horizontal part never crosses an intervening row.
func _route_links() -> void:
	_links.clear()
	if _cells.is_empty() or _facts.is_empty(): return
	var radius := 3.0 if _icon < 24 else 4.0
	for parent: String in _cells:
		var targets: Array = ELFirstResearch.place(state, player, parent).children
		if targets.is_empty(): continue
		var a := _picture(_cells[parent])
		var start := Vector2(a.get_center().x, a.position.y - 3)
		var ends := {}
		var nearest := 0.0
		for child: String in targets:
			var b := _picture(_cells[child])
			var copies: int = _facts[child].copies
			var price := PRICE_HEIGHT if copies > 0 and copies < ELFirstResearch.COPIES else 0.0
			var end := Vector2(b.get_center().x, b.end.y + price + 3)
			ends[child] = end
			nearest = maxf(nearest, end.y)
		var joint := roundf(start.y - minf(22, (start.y - nearest) * 0.4))
		for child: String in targets:
			var end: Vector2 = ends[child]
			var path := PackedVector2Array([start])
			if start.x != end.x:
				path.append(Vector2(start.x, joint))
				path.append(Vector2(end.x, joint))
			path.append(end)
			var join: bool = ELFirstResearch.place(state, player, child).parents.size() > 1
			var tip := PackedVector2Array([end + Vector2(-radius, radius), end, end + Vector2(radius, radius)])
			var ink := ALTERNATIVE if join else Color("dab577")
			_links.append({"source": parent, "target": child, "path": path, "tip": tip, "ink": ink,
				"stroke": ink if _facts[parent].copies > 0 else ink.darkened(0.20),
				"highlight": ALTERNATIVE.lightened(0.54) if join else READY_GLOW})

func _process(_delta: float) -> void:
	if _canvas != null and _glowing: _canvas.queue_redraw()

static func _fit_size(font: Font, words: String, width: float, preferred: int, least: int) -> int:
	while preferred > least and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, preferred).x > width:
		preferred -= 1
	return preferred

func _text(text: String, at: Vector2, width: float, font_size: int, ink: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	_canvas.draw_string(_font, at + Vector2(1, 1), text, align, width, font_size, Color(0, 0, 0, 0.85))
	_canvas.draw_string(_font, at, text, align, width, font_size, ink)

func _draw_banners() -> void:
	var sets := ELFirstResearch.banners(state, player)
	if sets.is_empty() or _cloths.size() != sets.size(): return
	_glowing = false
	_draw_tiers()
	for index in sets.size(): _draw_banner(index, sets[index])
	_draw_links()
	var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * GLOW_SPEED)
	for code: String in _cells: _draw_spell(code, pulse)

## The first copy costs the same across a whole tier. Show that price and
## the progress threshold once, outside the paths through the banners.
func _draw_tiers() -> void:
	var width := _tiers[0].size.x
	var title := _t("Tier")
	_text(title, Vector2(0, 29), width, _fit_size(_font, title, width, 15, 9), GOLD)
	for layer in _tiers.size():
		var box := _tiers[layer]
		var y := roundf(box.get_center().y)
		var compact := box.size.y < 76 or width < 50
		_canvas.draw_line(box.position, box.position + Vector2(width, 0), Color(BRONZE, 0.48))
		_text(NUMERALS[layer], Vector2(0, y - (12 if compact else 15)), width, 17 if compact else 21, GOLD)
		var price := str(ELFirstResearchTree.PRICE[layer])
		var price_size := 13 if compact else 15
		var text_width := _font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size).x
		var x := roundf((width - text_width - price_size - 3) * 0.5)
		_canvas.draw_texture_rect(RESOURCE_ICON, Rect2(x, y - price_size * 0.5 + 2, price_size, price_size), false)
		_text(price, Vector2(x + price_size + 3, y + 7), -1, price_size, ELMenuKit.BODY_INK, HORIZONTAL_ALIGNMENT_LEFT)
		if layer == 0: continue
		var need := str(ELFirstResearchTree.NEED[layer])
		var ink := Color("bdaf96")
		var small := 10 if compact else 12
		x = roundf((width - _font.get_string_size(need, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x - 12) * 0.5)
		var lock := Vector2(x, y + (16 if compact else 20))
		_canvas.draw_arc(lock + Vector2(4, 0), 2.5, PI, TAU, 8, ink, 1.2, true)
		_canvas.draw_rect(Rect2(lock, Vector2(8, 6)), ink, false)
		_text(need, lock + Vector2(12, 7), -1, small, ink, HORIZONTAL_ALIGNMENT_LEFT)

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
	_draw_cloth(box, dyes[index].darkened(0.26))
	var reach := ELFirstResearch.reach(state, player, index)
	var current := 0
	for layer in _tiers.size():
		var open := reach >= int(ELFirstResearchTree.NEED[layer])
		var band := Rect2(box.position.x, roundf(_tiers[layer].position.y), box.size.x, 0)
		band.end.y = roundf(_tiers[layer].end.y)
		if open: current = layer
		else: _canvas.draw_rect(band, Color(0.02, 0.02, 0.04, 0.37))
		if layer % 2 == 0: _canvas.draw_rect(band, Color(0, 0, 0, 0.09))
		_canvas.draw_line(band.position, band.position + Vector2(band.size.x, 0), Color(GOLD, 0.38 if open else 0.23))
		_canvas.draw_line(band.position, band.position + Vector2(0, band.size.y), Color(GOLD, 0.75 if open else 0.19), 2)
	# Keep progress visible without placing labels over the middle branches.
	var x := box.position.x
	var width := box.size.x
	_canvas.draw_rect(Rect2(x, 4, width, TITLE - 4), Color(0, 0, 0, 0.28))
	var name := _t(str(banner.name))
	var title_size := _fit_size(_font, name, width - 10, 20, 10)
	_text(name, Vector2(x, 26), width, title_size, GOLD)
	var next := mini(current + 1, _tiers.size() - 1)
	var need: int = ELFirstResearchTree.NEED[next]
	var value := str(reach) if current == next else "%d / %d" % [reach, need]
	var size_px := 12 if width >= 165 else 10
	var right := x + width - 10 - _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_text(NUMERALS[current], Vector2(x + 5, 46), 24, 14, GOLD)
	_text(value, Vector2(right, 46), -1, size_px, ELMenuKit.BODY_INK, HORIZONTAL_ALIGNMENT_LEFT)
	var meter := Rect2(x + 32, 39, right - x - 40, 4)
	_canvas.draw_rect(meter.grow(1), Color(0, 0, 0, 0.75))
	_canvas.draw_rect(meter, Color(BRONZE, 0.38))
	meter.size.x *= minf(1.0, float(reach) / need)
	_canvas.draw_rect(meter, GOLD)

## Draw shared strokes in passes so a second branch never paints a shadow
## over the first. A highlighted path stays visible through the junction.
func _draw_links() -> void:
	var focus := hovered if not hovered.is_empty() else selected
	var heads := {}
	for link in _links:
		_canvas.draw_polyline(link.path, Color(0, 0, 0, 0.72), 3.5, true)
	for link in _links:
		_canvas.draw_polyline(link.path, link.stroke, 1.5, true)
		heads[link.target] = link
	for link in _links:
		if focus != link.source and focus != link.target: continue
		_canvas.draw_polyline(link.path, link.highlight, 2.5, true)
		heads[link.target] = link
	for link: Dictionary in heads.values():
		var lit: bool = focus == link.source or focus == link.target
		_canvas.draw_polyline(link.tip, Color(0, 0, 0, 0.9), 3.5, true)
		_canvas.draw_polyline(link.tip, link.highlight if lit else link.ink, 1.8, true)

func _spell_icon(code: String) -> Texture2D:
	return state.map.profile.card_icon(code)

func _spell_rarity(code: String) -> String:
	return str(state.map.profile.table("CombatSpells")[code].get("Rarity", ""))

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
	var picture := _spell_icon(code)
	if picture != null: _canvas.draw_texture_rect(picture, slot, false, Color.WHITE if known or fact.open else LOCKED_TINT)
	var border := Color.WHITE if fact.found else (GOLD if known else (Color(READY_GLOW, 0.55 + 0.45 * pulse) if ready else (BRONZE if fact.open else Color(0, 0, 0, 0.7))))
	_canvas.draw_rect(slot.grow(0.5), border, false, 2.0 if known or ready else 1.0)
	var rarity := _spell_rarity(code)
	if rarity in ["Rare", "Unique"]:
		var radius := 3.0 if _icon >= 25 else 2.0
		var gem := Vector2(slot.end.x - radius - 1, slot.position.y + radius + 1)
		_canvas.draw_circle(gem, radius + 1, Color(0, 0, 0, 0.9))
		_canvas.draw_circle(gem, radius, RARE if rarity == "Rare" else UNIQUE)
	if known:
		var count := str(fact.copies) if _icon < 19 else "×%d" % int(fact.copies)
		var count_size := 13 if _icon >= 34 else (9 if _icon < 19 else 11)
		var wide := _font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x + 4
		var plate := Rect2(slot.end.x - wide - 1, slot.end.y - count_size - 2, wide, count_size + 1)
		_canvas.draw_rect(plate, Color(0, 0, 0, 0.8))
		_canvas.draw_string(_font, Vector2(plate.position.x + 2, plate.end.y - 2), count, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size, Color.WHITE)
	if known and int(fact.copies) < ELFirstResearch.COPIES:
		var words := str(fact.price)
		var room := cell.size.x - 2
		var price_size := _fit_size(_font, words, room, 12, 8)
		if _font.get_string_size("+" + words, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size).x <= room: words = "+" + words
		var ink := ELMenuKit.HOVER_INK if fact.buy else ELMenuKit.BODY_INK
		_text(words, Vector2(cell.position.x, slot.end.y + PRICE_HEIGHT - 1), cell.size.x, price_size, ink)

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
		var left := inset + h * 0.6 + 4
		var width := size.x - left * 2
		var fitted := ELFirstResearchView._fit_size(font, caption, width, font_size, 10)
		var baseline := floorf((h + font.get_ascent(fitted) - font.get_descent(fitted)) * 0.5)
		var align := HORIZONTAL_ALIGNMENT_CENTER if centred else HORIZONTAL_ALIGNMENT_LEFT
		draw_string(font, Vector2(left + 1, baseline + 1), caption, align, width, fitted, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(left, baseline), caption, align, width, fitted, ELMenuKit.TITLE_INK)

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
