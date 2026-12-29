class_name ELCombatTooltip
extends Control
## The battle screen's tooltips, drawn as the originals draw them: the
## Interface/black/ToolTip frame with bold italic text in the panel ink.
## The second game shows them on hover or right click; the first game shows
## them while the right button is held. Godot's own tooltip is
## kept invisible for the battle panel (`hidden_theme`) and its text is read
## from the hovered control, so every control keeps its tooltip_text.
##
## Placement (1024 panel units, pointer tip at `cursor`): below and right of
## the pointer when the frame fits, otherwise above it, pulled in from the
## right edge, and never over the cursor picture (see place).

const INK := Color("d6bb88")
const FONT_SIZE := 16
const SLANT := 0.21
## The pointer's height: a frame goes above the pointer unless it fits below
## with the whole pointer clear of the bottom edge.
const POINTER := 32.0
const LINE := 17.0
## Seconds the pointer rests still before a hover tooltip shows: the second
## game's TimeBeforeAppear (1000 ms), restarted by every move of the pointer
## until the frame is up; the first game's deck editor waits as long (#428).
const DELAY := 1.0
## Frame placement per edition: offset of the frame's top-left below the
## pointer, offset of its bottom-left when it goes above, inner margins
## (across, down) and the right and left screen limits. The second game's
## frame starts beside the pointer; the first game's starts under the
## gauntlet pointer, clear of it, at the tip's left (#428).
const PLACEMENT := {
	"el2": {"below": Vector2(45, -8), "above": Vector2(-13, -13), "margin": Vector2(10, 10), "right": 33.0, "left": 0.0},
	"el1": {"below": Vector2(-4, 49), "above": Vector2(-35, -25), "margin": FIRST_MARGIN, "right": 24.0, "left": 12.0},
}
## The first game's inner margins: the text clear of its 5-unit frame strips
## by as much as the second game's text is of its frame (#135; they were 38
## across and 28.5 down, a wide empty border round short tooltips).
const FIRST_MARGIN := Vector2(13, 11)
const PORTRAIT := Vector2(84, 59)
## The first game's battle hero card shows a whole 100 x 70 photo cell.
const FIRST_PORTRAIT := Vector2(100, 70)
const HERO_TEXT_WIDTH := 360.0
## Limit tooltip text to 20 pixels through 1440p, then grow with the viewport.
const STANDARD_PIXEL_SCALE := 1.25
const LARGE_VIEWPORT_HEIGHT := 1440.0
## The first game's frame: strips of the same texture rather than one square.
const FIRST_FRAME := {"border": 5.0, "fill": Rect2(150, 50, 50, 50),
	"top": Rect2(0, 50, 50, 5), "bottom": Rect2(200, 45, 50, 5), "left": Rect2(50, 50, 5, 50), "right": Rect2(145, 50, 5, 50),
	"top_left": Rect2(100, 0, 5, 5), "top_right": Rect2(145, 0, 5, 5), "bottom_left": Rect2(0, 45, 5, 5), "bottom_right": Rect2(95, 45, 5, 5)}

var profile: ELProfile
var panel: ELSecondMapTooltip
## The control or figure under the pointer and the seconds it has been there.
var subject: Control
var figure_subject := -1
var rest := 0.0
## Where the pointer was at the last update (a move restarts `rest`).
var _rest_point := Vector2.INF
## Builds the content for a control: returns {} to fall back to its text.
var describe: Callable
var describe_figure: Callable
var blocked: Callable
var touch: ELTouchInput
## The deck editor can show the first game's frame on hover as well.
var hover_in_first_game := false
## Picks the control under the pointer itself (first game's adventure
## screens): Godot keeps the control a button was pressed on as the hovered
## one while that button is held, so a held right button moved onto another
## control would keep the first one's tooltip. Empty: Godot's hovered control.
var pick: Callable
## The battle's status and affect icons sit outside the holder; tooltips
## of the map panels and boxes leave them to the battle's own tooltip.
var battle_icons := true
var _shown_key := ""
var _right_click_at := Vector2.INF
var _right_click_control: Control

## Bold Arial slanted, with the upright bold advances: the originals' tooltip
## lines are as wide as plain bold text of the same size.
static func face() -> FontVariation:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial", "Liberation Sans", "Arimo", "DejaVu Sans"])
	font.font_weight = 700
	var slanted := FontVariation.new()
	slanted.base_font = font
	slanted.variation_transform = Transform2D(Vector2(1.0, SLANT), Vector2(0.0, 1.0), Vector2.ZERO)
	return slanted

## A theme whose tooltip panel and text are invisible, for the controls whose
## tooltips this overlay draws instead.
static func hidden_theme() -> Theme:
	var theme := Theme.new()
	theme.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
	theme.set_color("font_color", "TooltipLabel", Color.TRANSPARENT)
	theme.set_color("font_shadow_color", "TooltipLabel", Color.TRANSPARENT)
	theme.set_color("font_outline_color", "TooltipLabel", Color.TRANSPARENT)
	return theme

func setup(source: ELProfile) -> void:
	profile = source
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if panel != null: panel.queue_free()
	panel = ELSecondMapTooltip.new()
	panel.setup(profile, face())
	panel.ink = INK
	panel.font_size = FONT_SIZE
	panel.margin = _rule().margin
	if profile != null and profile.id == "el1": panel.pieces = FIRST_FRAME
	add_child(panel)
	set_process(true)

func _rule() -> Dictionary:
	return PLACEMENT.get(profile.id if profile != null else "el2", PLACEMENT.el2)

## Content of plain text: one label per line.
static func text_content(text: String) -> Dictionary:
	var labels: Array = []
	var lines := text.split("\n")
	for i in lines.size():
		labels.append({"text": lines[i], "at": Vector2(0, i * LINE)})
	return {"labels": labels, "picture": {}, "flow": true}

static func spell_text(source: ELProfile, card: String, ether_cost := -1, card_title := "", about := "") -> String:
	var row: Dictionary = source.table("CombatSpells").get(card, {})
	var spell_class := str(row.get("Class", ""))
	var key: String = {"Creature": "T_SPELL_TYPE", "Sorcery": "T_SPELL_TYPE2", "Enchantment": "T_SPELL_TYPE3"}.get(spell_class, "")
	var title := card_title if not card_title.is_empty() else source.text(str(row.get("Name", card)))
	var creature: Dictionary = source.table("CombatCreatures").get(card, {})
	if spell_class == "Creature" and creature.has("Power"):
		title += " %s/%s" % [ELEncyclopaedia.stat_text(creature.Power), ELEncyclopaedia.stat_text(creature.get("Toughness", 0))]
	var kind := source.text(key)
	if not key.is_empty(): title = "%s: %s" % [spell_class if kind == key else kind, title]
	var lines := [title, cost_line(source, int(row.get("Cost", 0)), ether_cost)]
	var description := about if not about.is_empty() else source.card_description(card)
	if not description.is_empty() and description != str(row.get("ToolTip", card)): lines.append(description)
	return "\n".join(lines)

## The cost line of a hand card, both games: T_COST, the printed cost and
## T_MANA; a cost changed in battle (a warding's surcharge, a Lamia
## summoner's discount) shows as the printed cost, "+" or "-" and the
## difference ("Цена: 1 + 2 ед. эфира").
static func cost_line(source: ELProfile, printed: int, ether_cost := -1) -> String:
	var cost := source.text("T_COST")
	var mana := source.text("T_MANA")
	cost = "Cost:" if cost == "T_COST" else cost
	mana = "ether" if mana == "T_MANA" else mana
	if ether_cost < 0 or ether_cost == printed: return "%s %d %s" % [cost, printed, mana]
	return "%s %d %s %d %s" % [cost, printed, "+" if ether_cost > printed else "-", absi(ether_cost - printed), mana]

## A hero card: the portrait and lines beside it (second game), or a centred
## title over the portrait and lines (first game).
static func hero_content(edition: String, picture: Texture2D, title: String, lines: Array) -> Dictionary:
	var labels: Array = []
	if edition == "el1":
		labels.append({"text": title, "at": Vector2(FIRST_PORTRAIT.x * 0.5 + 20, 0), "centre": true})
		for i in lines.size(): labels.append({"text": str(lines[i]), "at": Vector2(FIRST_PORTRAIT.x + 16, 20 + i * LINE)})
		# The portrait sits closer to its frame than text lines do.
		return {"labels": labels, "picture": {"texture": picture, "at": Vector2(0, 20), "size": FIRST_PORTRAIT},
			"margin": Vector2(20, 9), "flow": true, "max_label_width": HERO_TEXT_WIDTH}
	labels.append({"text": title, "at": Vector2(PORTRAIT.x + 16, 9)})
	for i in lines.size(): labels.append({"text": str(lines[i]), "at": Vector2(PORTRAIT.x + 16, 9 + (i + 1) * LINE)})
	return {"labels": labels, "picture": {"texture": picture, "at": Vector2.ZERO, "size": PORTRAIT},
		"flow": true, "max_label_width": HERO_TEXT_WIDTH}

## Top-left of a frame of `frame` size for the pointer at `cursor` on a panel
## of `screen` size. `pointer` is the area the cursor picture covers, from
## its tip, in panel units (empty: a POINTER square below and right of the
## tip). The frame never covers the pointer (#428): where the edition's place
## would (a frame pulled in from the screen edge over the pointer, or a
## pointer larger in panel units than the offsets allow for), it moves
## clear: the first game's under the pointer first, then above or beside;
## the second game's just right of the pointer first, then on its left,
## under or above it.
static func place(edition: String, frame: Vector2, cursor: Vector2, screen: Vector2, pointer := Rect2()) -> Vector2:
	var rule: Dictionary = PLACEMENT.get(edition, PLACEMENT.el2)
	if not pointer.has_area(): pointer = Rect2(0, 0, POINTER, POINTER)
	var at: Vector2 = cursor + rule.below
	if cursor.y + maxf(POINTER, rule.below.y) + frame.y > screen.y:
		at = cursor + Vector2(rule.above.x, rule.above.y - frame.y)
	at = _inside(rule, at, frame, screen)
	var mark := Rect2(cursor + pointer.position, pointer.size).grow(POINTER_GAP)
	if not Rect2(at, frame).intersects(mark): return at
	var under := Vector2(at.x, mark.end.y)
	var left := Vector2(mark.position.x - frame.x, at.y)
	var above := Vector2(at.x, mark.position.y - frame.y)
	var right := Vector2(mark.end.x, at.y)
	var tries: Array = [under, above, left, right] if edition == "el1" else [right, left, under, above]
	for wanted: Vector2 in tries:
		var tried := _inside(rule, wanted, frame, screen)
		if not Rect2(tried, frame).intersects(mark): return tried
	return at

## Clear of the pointer by this many panel units.
const POINTER_GAP := 2.0

## `at` pulled in from the screen's edges (the edition's side limits).
static func _inside(rule: Dictionary, at: Vector2, frame: Vector2, screen: Vector2) -> Vector2:
	at.x = minf(at.x, screen.x - float(rule.right) - frame.x)
	at.x = maxf(at.x, float(rule.left))
	at.x = clampf(at.x, 0.0, maxf(0.0, screen.x - frame.x))
	at.y = clampf(at.y, 0.0, maxf(0.0, screen.y - frame.y))
	return at

func hide_tip() -> void:
	subject = null
	figure_subject = -1
	rest = 0.0
	_shown_key = ""
	if panel != null: panel.hide()

## A control that takes the mouse during inspection still owns its tooltip.
func inspect_control(control: Control, at: Vector2) -> void:
	_right_click_control = control
	_right_click_at = at

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not event.shift_pressed:
		_right_click_at = event.position

func _process(delta: float) -> void:
	var click_at := _right_click_at
	_right_click_at = Vector2.INF
	var right_clicked := click_at != Vector2.INF
	if panel == null or not is_visible_in_tree(): return
	if blocked.is_valid() and blocked.call():
		hide_tip()
		return
	var first := profile != null and profile.id == "el1"
	var touch_hold := touch != null and touch.holding()
	var inspecting := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or touch_hold
	if first and not hover_in_first_game and not inspecting:
		hide_tip()
		return
	var point := get_viewport().get_mouse_position()
	if touch_hold: point = touch.hold_position()
	elif right_clicked: point = click_at
	var hovered: Control = pick.call(point) if pick.is_valid() else get_viewport().gui_get_hovered_control()
	if not inspecting and not right_clicked: _right_click_control = null
	if is_instance_valid(_right_click_control) and _right_click_control.is_visible_in_tree():
		var local := _right_click_control.get_global_transform_with_canvas().affine_inverse() * point
		if not _right_click_control.get_tooltip(local).is_empty(): hovered = _right_click_control
	if hovered != null and not _owns(hovered):
		hide_tip()
		return
	var figure := hovered == null
	var content: Dictionary = describe_figure.call(point) if figure and describe_figure.is_valid() else {}
	var id := int(content.get("figure_id", -1))
	if figure and id < 0:
		hide_tip()
		return
	if hovered != subject or id != figure_subject:
		hide_tip()
		subject = hovered
		figure_subject = id
	# Until the frame shows, every move of the pointer starts the wait again.
	if not panel.visible and point != _rest_point: rest = 0.0
	_rest_point = point
	rest += delta
	if inspecting or right_clicked: rest = maxf(rest, DELAY)
	if rest < DELAY: return
	var cursor := get_global_transform_with_canvas().affine_inverse() * point
	var at := Vector2.ZERO
	if not figure: at = hovered.get_global_transform_with_canvas().affine_inverse() * point
	if not figure and describe.is_valid():
		content = describe.call(hovered, at)
	if content.is_empty():
		var text := hovered.atr(hovered.get_tooltip(at)).strip_edges()
		if not ELTooltipWidth.blank(text): content = text_content(text)
	# Nothing to read (no text or only spaces, and no picture): no frame.
	if ELSecondMapTooltip.blank(content):
		if panel.visible: panel.hide()
		_shown_key = ""
		return
	var key := str(content.hash())
	if key != _shown_key:
		_shown_key = key
		panel.set_content(-1 - id if figure else hovered.get_instance_id(), content)
		_centre_titles(content)
	_layout_tip(cursor)
	if not panel.visible:
		panel.show()
	move_to_front()

func _layout_tip(cursor: Vector2) -> void:
	var canvas := get_global_transform_with_canvas()
	var screen := canvas.affine_inverse() * get_viewport_rect()
	var pixels_per_unit := (get_viewport().get_final_transform() * canvas).y.length()
	var pixel_scale := maxf(STANDARD_PIXEL_SCALE, screen.size.y * pixels_per_unit / LARGE_VIEWPORT_HEIGHT)
	var fit := minf(1.0, pixel_scale / maxf(0.01, pixels_per_unit))
	fit = minf(fit, minf(screen.size.x / maxf(1.0, panel.size.x), screen.size.y / maxf(1.0, panel.size.y)))
	panel.scale = Vector2.ONE * fit
	var frame := panel.size * fit
	var position_on_screen := place(profile.id if profile != null else "el2", frame, cursor - screen.position, screen.size, pointer_area(pixels_per_unit))
	panel.position = screen.position + position_on_screen.clamp(Vector2.ZERO, (screen.size - frame).max(Vector2.ZERO))

## The shown cursor's picture in panel units from its tip, for
## `pixels_per_unit` window pixels per panel unit; empty for the system cursor.
static func pointer_area(pixels_per_unit: float) -> Rect2:
	var reach := ELCursorDriver.reach()
	if not reach.has_area() or pixels_per_unit <= 0.0: return Rect2()
	return Rect2(reach.position / pixels_per_unit, reach.size / pixels_per_unit)

## The topmost visible control under `point` (viewport pixels) that takes
## the mouse, in `node` and its children, as Godot's own picking finds it:
## later children first, a control's children before itself, controls that
## ignore the mouse passed through. Null over none.
static func pick_control(node: Node, point: Vector2) -> Control:
	if node is CanvasItem and not (node as CanvasItem).visible: return null
	if node is Window or node is CanvasLayer: return null
	for index in range(node.get_child_count() - 1, -1, -1):
		var found := pick_control(node.get_child(index), point)
		if found != null: return found
	if not node is Control: return null
	var control := node as Control
	if control.mouse_filter == Control.MOUSE_FILTER_IGNORE: return null
	var local := control.get_global_transform_with_canvas().affine_inverse() * point
	if control.get_script() != null and control.has_method("_has_point"): return control if control._has_point(local) else null
	return control if Rect2(Vector2.ZERO, control.size).has_point(local) else null

## Content in the first game's picture tooltip layout: the picture, the
## title beside it and the description under both (global spells, skills).
static func picture_content(picture: Texture2D, picture_size: Vector2, title: String, body: String, wrap := 366.0) -> Dictionary:
	var labels: Array = []
	var left := picture_size.x + 10.0 if picture != null else 0.0
	if not ELTooltipWidth.blank(title): labels.append({"text": title.strip_edges(), "at": Vector2(left, 0)})
	var top := picture_size.y + 10.0 if picture != null else (LINE * title.strip_edges().split("\n").size() + 6.0 if not ELTooltipWidth.blank(title) else 0.0)
	if not ELTooltipWidth.blank(body): labels.append({"text": body.strip_edges(), "at": Vector2(0, top)})
	return {"labels": labels, "picture": {"texture": picture, "at": Vector2.ZERO, "size": picture_size, "framed": true} if picture != null else {},
		"max_label_width": wrap}

## Content in the first game's map tooltip layout from an ELAdventureHud
## description ({title, text, picture, picture_size, marks}): the title
## centred over the picture and the text beside it.
static func map_content(description: Dictionary) -> Dictionary:
	if description.is_empty(): return {}
	var labels: Array = []
	var title := str(description.get("title", "")).strip_edges()
	var text := str(description.get("text", ""))
	var picture: Texture2D = description.get("picture")
	var picture_size: Vector2 = description.get("picture_size", Vector2.ZERO)
	var top := 0.0
	if not ELTooltipWidth.blank(title):
		labels.append({"text": title, "at": Vector2.ZERO, "centre": true})
		top = LINE + 6.0
	var shown := {}
	var left := 0.0
	if picture != null and picture_size.x > 0.0 and picture_size.y > 0.0:
		shown = {"texture": picture, "at": Vector2(0, top), "size": picture_size, "marks": int(description.get("marks", 0))}
		left = picture_size.x + 12.0
	if not ELTooltipWidth.blank(text): labels.append({"text": text.strip_edges(false, true), "at": Vector2(left, top)})
	return {"labels": labels, "picture": shown, "flow": true}

func _owns(control: Control) -> bool:
	var owner_node := get_parent()
	if owner_node == null or control == self or is_ancestor_of(control): return false
	# The holder itself can carry the tooltip (a dialogue box's item rows).
	if owner_node == control or owner_node.is_ancestor_of(control): return true
	if not battle_icons: return false
	# Status and cast icons are drawn over the battle, outside the HUD.
	if control is ELCombatNotices: return true
	if control is ELAffectStrip: return control.battle_tooltips
	return false

## First-game hero titles are centred over the whole frame.
func _centre_titles(content: Dictionary) -> void:
	var labels: Array = content.get("labels", [])
	for i in mini(labels.size(), panel._labels.size()):
		if not labels[i].get("centre", false): continue
		var label: Label = panel._labels[i]
		label.position.x = (panel.size.x - label.size.x) * 0.5
