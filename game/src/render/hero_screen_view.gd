class_name ELHeroScreenView
extends Control
## First-game HeroScreen and ExchangeScreen composed from the original
## CutParts (1024 set) and Controls coordinates. Both panels sit at the
## registry ShiftX/ShiftY. Each hero panel shows the portrait, name, Level/Life/Sight, the item bar (artifacts,
## then global-spell scrolls; five visible slots, one per scroll click),
## specialization and skills, and the spellbook. Items move by dragging between
## bars or within one bar; the HeroScreen adds level info, the hero's global
## spells with Dispell, the level-up offers and DismissHero.
signal closed
signal dismissed(id: int)
## Controls "HeroScreen"/"ExchangeScreen" ShiftX/ShiftY for 1024x768.
const ORIGIN := Vector2(70, 91)
## The exchange's right panel repeats the left one 317 px further right.
const RIGHT := Vector2(317, 0)
const SLOTS := 5
const STEP := 53.0
const ICON := Vector2(50, 50)
## The ink of the counts drawn on icons (runes, artifact charges).
const DIGIT_INK := Color("f6e7a8")
const BAR := Rect2(5, 134, 306, 56)
const TEXT := Color("f2eee4")
const CAPTION := Color("d8c89a")
## Skill boxes: an icon box (22×18) left of each skill name, two columns.
const SKILL_BOXES := [Vector2(14, 267), Vector2(14, 295), Vector2(14, 322), Vector2(158, 267), Vector2(158, 295)]
const SKILL_BOX := Vector2(22, 18)
## The specialisation plate around the name label (40, 230, 235 x 17).
const SPEC_PLATE := Rect2(20, 226, 275, 25)
## The bold and italic faces draw their capitals about two pixels below the
## middle of a label; labels over the art's boxes move up by this much.
const RAISE := Vector2(0, -2)

var director: ELAdventureDirector
var strategic_session: ELStrategicSession
var _online_message: Label
var _purchase_pending := false
var strategic_shop_visit := false
var state: ELAdventureSession
var hud: ELAdventureHud
var profile: ELProfile
var exchange := false
var heroes: Array[int] = []
var scroll: Array[int] = [0, 0]
var gs_scroll := 0
var gs_pick := 0
var offer_pick := -1
var sheet: Sheet
## The skill tooltip held up by the right button (see right_press).
var skill_tip: PanelContainer
## The original's picture tooltip: a global spell scroll (or scroll part) in
## the items row or a global spell on the hero, with its picture, name and
## description (#405, #417), or a skill with its icon, name, rank and
## description (#421). On the hero and exchange screens it also follows the
## pointer; everywhere the right button holds it up (picture_tip makes it).
var scroll_tip: ELGlobalSpellsView.SpellTip
## True on the hero and exchange screens, whose picture tooltips also open
## under the pointer; the shops only hold them up with the right button.
var hover_tips := false
var _tip_held := false
var _hover_point := Vector2(-INF, -INF)
var buttons: Dictionary = {}
var drag: Dictionary = {}
var confirm: ELFirstMessageBox
## True while the press being handled is a double click.
var double_click := false
## Pointer travel (panel pixels) that turns a left press into a drag.
const DRAG_SLOP := 6.0
## The skill area of the hero panel (icon boxes and names): a level-up offer
## dropped on it is learned.
const SKILLS_AREA := Rect2(8, 258, 300, 86)
## What a left press took hold of besides the equipment bar ({kind, index,
## icon}), where the pointer is, where the press was and whether the pointer
## has since moved far enough to drag it; released elsewhere, drop_held acts.
var held: Dictionary = {}
var held_at := Vector2.ZERO
var press_at := Vector2.ZERO
var dragging := false

# A shop keeps its purchases indexed by the original book slots until OK.
var shop_book_order: Array = []
var _pieces: Array[Dictionary] = []
var _labels: Array[Dictionary] = []

func shop_order_changed() -> bool:
	return shop_book_order != range(shop_book_order.size())

func shop_order_for_network() -> String:
	var encoded := ""
	for index: int in shop_book_order: encoded += "%x" % index
	return encoded

func build(owner: ELAdventureDirector, panel: ELAdventureHud, ids: Array[int], is_exchange: bool) -> void:
	director = owner
	state = owner.state
	hud = panel
	profile = state.map.profile
	heroes = ids
	exchange = is_exchange
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sheet = Sheet.new()
	sheet.view = self
	sheet.size = Vector2(645, 625)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sheet)
	_pieces = ordered_pieces(hud, "ExchangeScreen" if exchange else "HeroScreen")
	for side in heroes.size(): _build_side(side)
	if exchange: _button("ExchOK", Vector2.ZERO).pressed.connect(func(): closed.emit())
	else:
		_caption(Rect2(200, 0, 220, 23), "CtrlHeroScreenCaption", 18)
		_caption(Rect2(320, 110, 300, 17), "CtrlHeroText2", 15)
		_caption(Rect2(380, 197, 200, 17), "CtrlHeroText5", 15)
		for line in 3:
			_label(Rect2(430, 30 + 27 * line, 190, 18), "", 14, CAPTION, hud._bold, HORIZONTAL_ALIGNMENT_LEFT).text = profile.text("CtrlLevelInfo_%d" % (line + 1))
			_labels.append({"key": "level_info", "line": line, "label": _label(Rect2(354, 30 + 27 * line, 70, 18), "", 14, TEXT, hud._bold, HORIZONTAL_ALIGNMENT_LEFT)})
		_button("HeroScrOk", Vector2.ZERO).pressed.connect(func(): closed.emit())
		_button("DismissHero", Vector2.ZERO).pressed.connect(_ask_dismiss)
		_button("GlSpScrL", Vector2.ZERO).pressed.connect(func(): gs_scroll = maxi(0, gs_scroll - 1); refresh())
		_button("GlSpScrR", Vector2.ZERO).pressed.connect(func(): gs_scroll = clampi(gs_scroll + 1, 0, maxi(0, attached(heroes[0]).size() - 3)); refresh())
		_button("Dispell", Vector2.ZERO).pressed.connect(_dispel)
		_button("AcceptLevelUp", Vector2.ZERO).pressed.connect(_accept_skill)
		ELHeroSkills.prepare(profile, state.object(heroes[0]))
	_build_online_message()
	picture_tip()
	hover_tips = true
	resized.connect(_layout)
	_layout()
	refresh()

## The panel art of `control` without the 800 x 600 set: the pieces shared by
## both sets first, then the 1024 set over them, the order the shops' panel
## closes its frame with. In table order the 1024 strip under the spellbook
## lay under a shared bottom piece and left a gap in the frame (#419).
static func ordered_pieces(panel: ELAdventureHud, control: String) -> Array[Dictionary]:
	var shared: Array[Dictionary] = []
	var high: Array[Dictionary] = []
	for row: Dictionary in panel.rows(control, [], ["Res1"]):
		var piece := panel.cut(row)
		if piece.is_empty(): continue
		if row.masks.has("Res2"): high.append(piece)
		else: shared.append(piece)
	shared.append_array(high)
	return shared

## The picture tooltip window (made on first use): global spells and skills.
func picture_tip() -> ELGlobalSpellsView.SpellTip:
	if scroll_tip != null: return scroll_tip
	scroll_tip = ELGlobalSpellsView.SpellTip.new()
	scroll_tip.setup(profile.texture(str(hud._paths.get("TOOLTIP", ""))), profile.texture(str(hud._paths.get("SYMBOLS", ""))), hud._italic, ELAdventureHud.TOOLTIP_SIZE)
	# Measured on the original hero screen's tips: about 22 px at the sides,
	# 31 above the picture and 29 under the description, which wraps at
	# about 366 px (Terminal Discharge keeps "ед." on its first line).
	scroll_tip.margin = Vector2(22, 31)
	scroll_tip.bottom = 29.0
	scroll_tip.wrap = 366.0
	sheet.add_child(scroll_tip)
	return scroll_tip

func _build_side(side: int) -> void:
	var at := RIGHT * side
	_labels.append({"key": "name", "side": side, "label": _label(Rect2(Vector2(15, 87) + at, Vector2(150, 15)), "", 12, TEXT, hud._italic)})
	for line in 3:
		_labels.append({"key": "stat", "side": side, "line": line, "label": _label(Rect2(Vector2(186, 27 + 27 * line) + at, Vector2(30, 18)), "", 14, TEXT, hud._bold)})
		_label(Rect2(Vector2(214, 25 + 27 * line) + at, Vector2(90, 18)), "", 13, CAPTION, hud._bold, HORIZONTAL_ALIGNMENT_LEFT).text = profile.text(["T_LEVEL", "T_LIFE", "T_SIGHT"][line])
	_caption(Rect2(Vector2(60, 110) + at, Vector2(200, 17)), "CtrlHeroText3", 15)
	_caption(Rect2(Vector2(40, 197) + at, Vector2(240, 17)), "CtrlHeroText4", 15)
	_caption(Rect2(Vector2(58, 355) + at, Vector2(202, 17)), "CtrlHeroText6", 15)
	_labels.append({"key": "spec", "side": side, "label": _label(Rect2(Vector2(40, 230) + at, Vector2(235, 17)), "", 14, TEXT, hud._bold)})
	for index in SKILL_BOXES.size():
		# The name follows its icon box, level with it.
		var place: Vector2 = SKILL_BOXES[index] + Vector2(SKILL_BOX.x + 4, -3)
		_labels.append({"key": "skill", "side": side, "index": index, "label": _label(Rect2(place + at, Vector2(120, 20)), "", 12, TEXT, hud._bold, HORIZONTAL_ALIGNMENT_LEFT)})
	var left := _button("EquipScrL", at)
	left.pressed.connect(func(): scroll[side] = maxi(0, scroll[side] - 1); refresh())
	var right := _button("EquipScrR", at)
	right.pressed.connect(func(): scroll[side] = clampi(scroll[side] + 1, 0, maxi(0, ELHeroExchange.count(state.object(heroes[side])) - SLOTS)); refresh())
	buttons["EquipScrL%d" % side] = left
	buttons["EquipScrR%d" % side] = right

func _button(control: String, offset: Vector2) -> ELAdventureHud.CutButton:
	var button := ELAdventureHud.CutButton.from_rows(hud, control, offset)
	var tip := profile.text("CtrlTt" + control)
	if tip != "CtrlTt" + control: button.tooltip_text = tip
	button.place(Vector2.ZERO)
	sheet.add_child(button)
	if not buttons.has(control): buttons[control] = button
	return button

func _caption(rect: Rect2, key: String, size: int) -> Label:
	return _label(Rect2(rect.position + RAISE, rect.size), profile.text(key), size, CAPTION, hud._italic)

func _label(rect: Rect2, text: String, size: int, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(label)
	ELMenuKit.place_text(label, rect)
	return label

func _layout() -> void:
	var factor := hud.scale_factor
	sheet.scale = Vector2(factor, factor)
	sheet.position = (ORIGIN + Vector2(hud.right_shift * 0.5, 0)) * factor

## Labels and equipment scrolling of the hero panels.
func _refresh_sides() -> void:
	for side in heroes.size():
		var hero := state.object(heroes[side])
		scroll[side] = clampi(scroll[side], 0, maxi(0, ELHeroExchange.count(hero) - SLOTS))
	for entry: Dictionary in _labels:
		var hero := state.object(heroes[int(entry.get("side", 0))])
		var label: Label = entry.label
		match entry.key:
			"name": label.text = str(hero.get("title", hero.get("name", "")))
			"stat": label.text = str([int(hero.get("level", 1)), int(hero.get("health", 0)), ELStrategy.sight(hero)][entry.line])
			"spec":
				var code := str(hero.get("specialization", "NONE"))
				label.text = profile.text(str(profile.table("HeroesSpecs").get(code, {}).get("Name", ""))) if code != "NONE" and profile.table("HeroesSpecs").has(code) else ""
			"skill":
				var codes: Array = hero.get("skills", {}).keys()
				label.text = _skill_name(str(codes[entry.index]), int(hero.skills[codes[entry.index]])) if entry.index < codes.size() else ""
			"level_info":
				var level := int(hero.get("level", 1))
				label.text = str([ELStrategy.upkeep(profile, hero), ELHeroProgression.effective(hero), ELHeroProgression.threshold(profile, level + 1) if level < ELHeroProgression.MAX_LEVEL else 0][entry.line])
				if entry.line == 2 and level >= ELHeroProgression.MAX_LEVEL: label.text = "-"
	for side in heroes.size():
		var count := ELHeroExchange.count(state.object(heroes[side]))
		buttons["EquipScrL%d" % side].disabled = scroll[side] <= 0
		buttons["EquipScrR%d" % side].disabled = scroll[side] >= count - SLOTS

func refresh() -> void:
	_refresh_sides()
	var acting := strategic_session.can_plan() if strategic_session != null else director.can_move() and director.movement.is_empty()
	if not exchange:
		var hero := state.object(heroes[0])
		var spells := attached(heroes[0])
		gs_scroll = clampi(gs_scroll, 0, maxi(0, spells.size() - 3))
		gs_pick = clampi(gs_pick, 0, maxi(0, spells.size() - 1))
		buttons.GlSpScrL.disabled = gs_scroll <= 0
		buttons.GlSpScrR.disabled = gs_scroll >= spells.size() - 3
		buttons.Dispell.disabled = not acting or spells.is_empty() or int(spells[gs_pick].player) != state.current_player
		var offers: Array = hero.get("skill_offers", [])
		if offer_pick >= offers.size(): offer_pick = -1
		buttons.AcceptLevelUp.disabled = not acting or offer_pick < 0 or int(hero.get("skill_points", 0)) <= 0
		buttons.DismissHero.disabled = not acting or not ELHeroExchange.dismiss_problem(director, heroes[0]).is_empty()
	# Scrolling or moving items changes what is under the pointer.
	if scroll_tip != null and scroll_tip.visible and not _tip_held: hover(_hover_point)
	sheet.queue_redraw()

func _skill_name(code: String, rank: int) -> String:
	return profile.text(str(ELHeroSkills.definition(profile, code, rank).get("Name", code)))

## Global spells attached to a hero, in cast order, with their caster.
func attached(hero_id: int) -> Array:
	var result: Array = []
	if not ELGlobalSpells.applies(state): return result
	for player: int in state.players:
		for spell: Dictionary in state.players[player].get("global_spells", {}).get("active", []):
			if int(spell.get("hero", -1)) == hero_id: result.append({"code": str(spell.code), "serial": int(spell.serial), "player": player})
	return result

## Equipment slot rectangles of one side, in panel coordinates.
func slot_rect(side: int, slot: int) -> Rect2:
	return Rect2(Vector2(28 + STEP * slot, 138) + RIGHT * side, ICON)

func bar_rect(side: int) -> Rect2:
	return Rect2(BAR.position + RIGHT * side, BAR.size)

## (side, absolute bar index) of an occupied slot at a point, or [-1, -1].
func slot_at(point: Vector2) -> Array:
	for side in heroes.size():
		if not bar_rect(side).has_point(point): continue
		for slot in SLOTS:
			var index := scroll[side] + slot
			if slot_rect(side, slot).has_point(point) and index < ELHeroExchange.count(state.object(heroes[side])): return [side, index]
	return [-1, -1]

## Drops the dragged entry at a point; outside every bar cancels.
func drop(point: Vector2) -> bool:
	if drag.is_empty(): return false
	var source: int = drag.hero
	var index: int = drag.index
	drag = {}
	for side in heroes.size():
		var rect := bar_rect(side)
		if not rect.has_point(point): continue
		var hit := slot_at(point)
		var target := state.object(heroes[side])
		var position := ELHeroExchange.drop_position(target, int(hit[1]) if int(hit[0]) == side else -1, point.x < rect.get_center().x)
		if strategic_session != null: return _manage_online(["transfer", source, index, heroes[side], position])
		var moved := ELHeroExchange.transfer(state, source, index, heroes[side], position)
		refresh()
		return moved
	refresh()
	return false

func icon_for(entry: Dictionary) -> Texture2D:
	if entry.kind == "artifact":
		var type := str(profile.table("Artefacts").get(str(entry.item.name), {}).get("SpellType", ""))
		return profile.card_icon(type) if not type.is_empty() else null
	var owner := state.object(heroes[0])
	return gs_icon(ELMapPickups.resolve(profile, entry.item.spells, str(state.players.get(int(owner.get("owner", 0)), {}).get("color", ""))))

## Global-spell pictures: 3 x 5 cells of 70 x 50 per sheet, row-major (the
## building-icon layout). The 50 px slot shows the cell's central square.
func gs_icon(code: String) -> Texture2D:
	var row: Dictionary = profile.table("GlobalSpells").get(code, {})
	if row.is_empty(): return null
	var index := int(row.get("Icon", 0))
	var sheet_texture := profile.texture("Interface/GlobalSpells/icon%02d" % (index / 15 + 1))
	if sheet_texture == null: return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet_texture
	atlas.region = Rect2((index % 15 % 3) * 70 + 10, (index % 15 / 3) * 50, 50, 50)
	atlas.filter_clip = true
	return atlas

func tooltip_at(point: Vector2) -> String:
	# A global spell scroll, or a global spell on the hero, has its own
	# picture tooltip (scroll_tip_at).
	if hover_tips and not scroll_tip_at(point).is_empty(): return ""
	var item := item_tip_at(point)
	if not item.is_empty(): return item
	var book := book_at_point(point)
	if int(book[0]) >= 0:
		var card := str(book_cards(book[0])[book[1]])
		return profile.text(str(profile.table("CombatSpells").get(card, {}).get("Name", card))) + _under_line(book[0], book[1])
	if not exchange:
		var offer := offer_tip_at(point)
		if not offer.is_empty(): return offer
	return ""

## (side, slot) of the spellbook card under `point`, or [-1, -1].
func book_at_point(point: Vector2) -> Array:
	for side in heroes.size():
		var cards := book_cards(side)
		for index in mini(15, cards.size()):
			if not str(cards[index]).is_empty() and Rect2(Vector2(29 + 53 * (index % 5), 389 + 52 * (index / 5)) + RIGHT * side, ICON).has_point(point): return [side, index]
	return [-1, -1]

## The lines naming the cantrip under a book slot and, under the Research
## rules, its free cast (each with its line break), or "" when it has neither.
func _under_line(side: int, index: int) -> String:
	var line := ""
	var under := book_under(side)
	if index < under.size() and not under[index].is_empty():
		line = "\n" + ELRemakeText.t("Under it: %s (drawn in its place in battle once its runes are spent; returns to the slot when it is stored).", profile) % profile.text(str(profile.table("CombatSpells").get(under[index], {}).get("Name", under[index])))
	var free := book_free(side)
	if index < free.size() and free[index]: line += "\n" + ELRemakeText.t(ELFirstResearch.FREE_TIP, profile)
	return line

## The full description of the spellbook card under `point`, as the original
## shows it on a right click (type, name, ether cost and text), then the
## cantrip under it (#418); "" elsewhere.
func book_tip_at(point: Vector2) -> String:
	var book := book_at_point(point)
	if int(book[0]) < 0: return ""
	var under := _under_line(book[0], book[1])
	return ELCombatTooltip.spell_text(profile, str(book_cards(book[0])[book[1]])) + ("\n" + under if not under.is_empty() else "")

## Resource names in the original shop's vertical price table.
func resource_tip(point: Vector2, first: Vector2, step: float) -> String:
	for index in ELResources.types(profile.id).size():
		if Rect2(first + Vector2(0, step * index), Vector2(30, 26)).has_point(point):
			return profile.text("T_RESOURCE_NAME_%d" % (index + 1)).strip_edges()
	return ""

## Ink of one price-table entry in the shops: white for "-" and for a zero
## (nothing of that resource is spent), red when it cannot be paid, green
## otherwise.
static func price_ink(values: Dictionary, kind: String, red: bool) -> Color:
	if values.is_empty() or int(values.get(kind, 0)) == 0: return Color(1, 1, 1)
	return Color(1, 0, 0) if red else Color(0, 1, 0)

## The tooltip text of the artifact or global spell piece in the items row
## under `point`, or "".
func item_tip_at(point: Vector2) -> String:
	var hit := slot_at(point)
	if int(hit[0]) >= 0:
		var entry: Dictionary = ELHeroExchange.bar(state.object(heroes[hit[0]]))[hit[1]]
		if entry.kind == "artifact":
			var row: Dictionary = profile.table("Artefacts").get(str(entry.item.name), {})
			var body := profile.text("T_ARTIFACT_TT")
			var details := body % [int(entry.item.charges), int(row.get("FirstUsage", 0)), int(row.get("UsageGap", 0)), int(row.get("RechargeDuration", 0))] if body.count("%d") == 4 else "%d" % int(entry.item.charges)
			return ELMapPickups.artifact_title(profile, str(entry.item.name)) + "\n" + details
		var content := scroll_tip_at(point)
		return (str(content.get("title", "")) + "\n" + str(content.get("text", ""))).strip_edges()
	return ""

## The global spell scroll (or scroll part) in the items row under `point`:
## its cell, picture, name and description, as the original's picture tooltip
## shows them for a whole spell and for a part alike (#405); {} elsewhere.
## A global spell cast on the hero (the hero screen's "Global spells" row)
## has the same tooltip, as in the original (#417).
func scroll_tip_at(point: Vector2) -> Dictionary:
	var hit := slot_at(point)
	if int(hit[0]) < 0:
		if exchange or heroes.is_empty(): return {}
		var spells := attached(heroes[0])
		for slot in 3:
			var cell := gs_rect(slot)
			if cell.has_point(point) and gs_scroll + slot < spells.size(): return spell_tip(str(spells[gs_scroll + slot].code), cell)
		return {}
	var entry: Dictionary = ELHeroExchange.bar(state.object(heroes[hit[0]]))[hit[1]]
	if entry.kind == "artifact": return {}
	var code := ELMapPickups.resolve(profile, entry.item.spells, str(state.players.get(int(state.object(heroes[hit[0]]).get("owner", 0)), {}).get("color", "")))
	if code.is_empty(): return {}
	return spell_tip(code, slot_rect(int(hit[0]), int(hit[1]) - scroll[hit[0]]))

## The picture tooltip of global spell `code` beside `cell`: its picture,
## name and description.
func spell_tip(code: String, cell: Rect2) -> Dictionary:
	var row := ELGlobalSpells.row(profile, code)
	var key := str(row.get("Description", ""))
	var text := profile.text(key).strip_edges() if not key.is_empty() else ""
	if text == key: text = ""
	return {"cell": cell, "picture": ELGlobalSpellsView.icon(profile, int(row.get("Icon", -1))), "title": ELGlobalSpells.title(profile, code).strip_edges(), "text": text}

## The hero screen's cell `slot` (0-2) of the global spells on the hero.
func gs_rect(slot: int) -> Rect2:
	return Rect2(362 + STEP * slot, 138, 50, 50)

## The pointer moves over the sheet (a point off it when it leaves): the
## scroll picture tooltip opens over a scroll and closes elsewhere.
func hover(point: Vector2) -> void:
	_hover_point = point
	if not hover_tips or scroll_tip == null or _tip_held: return
	var content := scroll_tip_at(point) if drag.is_empty() and not dragging else {}
	if content.is_empty(): scroll_tip.hide()
	elif not scroll_tip.visible or scroll_tip.title != content.title or not scroll_tip.get_meta("cell", Rect2()).is_equal_approx(content.cell):
		_open_scroll_tip(content)

func _open_scroll_tip(content: Dictionary) -> void:
	picture_tip()
	scroll_tip.set_meta("cell", content.cell)
	scroll_tip.picture_size = content.get("picture_size", ELGlobalSpellsView.SpellTip.PICTURE)
	scroll_tip.open(content.cell, Rect2(-(ORIGIN + Vector2(hud.right_shift * 0.5, 0)), Vector2(1024 + hud.right_shift, 768)), content.picture, content.title, content.text)
	sheet.move_child(scroll_tip, -1)

## The name and description of the level-up offer under `point`, or "".
func offer_tip_at(point: Vector2) -> String:
	if exchange or heroes.is_empty(): return ""
	var offers: Array = state.object(heroes[0]).get("skill_offers", []) if int(state.object(heroes[0]).get("skill_points", 0)) > 0 else []
	for slot in mini(3, offers.size()):
		if Rect2(362 + STEP * slot, 233, 50, 50).has_point(point):
			var hero := state.object(heroes[0])
			var rank := int(hero.get("skills", {}).get(offers[slot], -1)) + 1
			return _skill_name(str(offers[slot]), rank) + "\n" + profile.text(str(ELHeroSkills.definition(profile, str(offers[slot]), rank).get("Description", "")))
	return ""

func press(point: Vector2) -> void:
	if scroll_tip != null: scroll_tip.hide()
	var hit := slot_at(point)
	if int(hit[0]) >= 0:
		drag = {"hero": heroes[hit[0]], "index": int(hit[1]), "at": point}
		sheet.queue_redraw()
		return
	if exchange: return
	var spells := attached(heroes[0])
	for slot in 3:
		if Rect2(362 + STEP * slot, 138, 50, 50).has_point(point) and gs_scroll + slot < spells.size():
			gs_pick = gs_scroll + slot
			refresh()
			return
	var hero := state.object(heroes[0])
	var offers: Array = hero.get("skill_offers", [])
	for slot in mini(3, offers.size()):
		if Rect2(362 + STEP * slot, 233, 50, 50).has_point(point):
			offer_pick = slot
			if int(hero.get("skill_points", 0)) > 0:
				held = {"kind": "offer", "index": slot, "icon": ELBuildingMessageView.skill_icon(profile, str(offers[slot]), int(hero.get("skills", {}).get(offers[slot], -1)) + 1)}
			refresh()
			return

## Left release: the equipment bar's drag ends in drop(); anything else held
## since the press goes to drop_held once the pointer has dragged it.
func release(point: Vector2) -> void:
	if not drag.is_empty(): drop(point)
	var item := held
	var moved := dragging
	held = {}
	dragging = false
	if item.is_empty(): return
	if moved: drop_held(item, point)
	sheet.queue_redraw()

## A held item dropped at a point: a level-up offer on the skills is learned,
## as with AcceptLevelUp; anywhere else nothing happens.
func drop_held(item: Dictionary, point: Vector2) -> void:
	if item.kind != "offer" or exchange or not SKILLS_AREA.has_point(point): return
	offer_pick = int(item.index)
	refresh()
	if not buttons.AcceptLevelUp.disabled: _accept_skill()

## The held item's icon under the pointer while it is dragged.
func _draw_held() -> void:
	if not dragging or held.get("icon") == null: return
	var rect := Rect2(held_at - ICON * 0.5, ICON)
	sheet.draw_texture_rect(held.icon, rect, false)
	sheet.draw_rect(rect, Color("e8e0cc"), false, 1.5)

func _dispel() -> void:
	var spells := attached(heroes[0])
	if spells.is_empty() or gs_pick >= spells.size(): return
	var spell: Dictionary = spells[gs_pick]
	if int(spell.player) != state.current_player: return
	if strategic_session != null:
		_manage_online(["global_dispel", int(spell.serial)])
		return
	ELGlobalSpells.dispel(state, int(spell.player), int(spell.serial))
	refresh()

func _accept_skill() -> void:
	var hero := state.object(heroes[0])
	var offers: Array = hero.get("skill_offers", [])
	if offer_pick < 0 or offer_pick >= offers.size(): return
	if strategic_session != null:
		_manage_online(["learn_skill", heroes[0], str(offers[offer_pick])])
		return
	if state.choose_skill(heroes[0], str(offers[offer_pick])): offer_pick = -1
	refresh()

func _build_online_message() -> void:
	if strategic_session != null:
		_online_message = _label(Rect2(12, 603, 613, 20), "", 13, TEXT, hud._bold)

func _manage_online(order: Array, purchase := false) -> bool:
	var queued := strategic_session.manage_hero(order, _online_result.bind(order[0]))
	_purchase_pending = queued and purchase
	_online_message.text = "Confirming hero order…" if queued else ""
	refresh()
	return queued

func _online_result(reason: String, kind: String) -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	var purchased := _purchase_pending and reason.is_empty()
	_purchase_pending = false
	if purchased:
		closed.emit()
		return
	if kind == "dismiss_hero" and reason.is_empty():
		dismissed.emit(heroes[0])
		return
	if reason.is_empty(): offer_pick = -1
	_online_message.text = reason
	refresh()

## The original MessageBox asks T_MB_DISMISS_HERO with OK and Cancel.
func _ask_dismiss() -> void:
	if confirm != null or not ELHeroExchange.dismiss_problem(director, heroes[0]).is_empty(): return
	if strategic_session != null and not strategic_session.can_plan(): return
	confirm = ELFirstMessageBox.new()
	add_child(confirm)
	confirm.setup(hud, profile.text("T_MB_DISMISS_HERO").strip_edges(), ELFirstMessageBox.OK_CANCEL)
	confirm.answered.connect(_answer_dismiss)

func _answer_dismiss(accepted: bool) -> void:
	if confirm == null: return
	confirm.queue_free()
	confirm = null
	if not accepted: return
	if strategic_session != null:
		_manage_online(["dismiss_hero", heroes[0]])
	elif ELHeroExchange.dismiss(director, heroes[0]):
		dismissed.emit(heroes[0])

## Escape closes the confirmation first, then the screen.
func cancel() -> void:
	if confirm != null: _answer_dismiss(false)
	elif not drag.is_empty():
		drag = {}
		sheet.queue_redraw()
	else: closed.emit()

func _draw_sheet() -> void:
	for piece: Dictionary in _pieces: sheet.draw_texture_rect_region(piece.texture, piece.rect, piece.source)
	var font: Font = hud._bold
	for side in heroes.size():
		var at := RIGHT * side
		var hero := state.object(heroes[side])
		var portrait := _portrait(hero)
		if portrait is AtlasTexture:
			var region: Rect2 = (portrait as AtlasTexture).region
			sheet.draw_texture_rect_region((portrait as AtlasTexture).atlas, Rect2(Vector2(51, 28) + at, Vector2(73, 52)), Rect2(region.position + Vector2(14, 8), Vector2(73, 52)))
		var entries := ELHeroExchange.bar(hero)
		for slot in SLOTS:
			var index := scroll[side] + slot
			var rect := slot_rect(side, slot)
			if index >= entries.size():
				ELFirstSpellCells.draw_empty(sheet, profile, rect)
				continue
			var dragged := not drag.is_empty() and int(drag.hero) == heroes[side] and int(drag.index) == index
			var icon := icon_for(entries[index])
			if icon != null: sheet.draw_texture_rect(icon, rect, false, Color(1, 1, 1, 0.35) if dragged else Color.WHITE)
			if entries[index].kind == "artifact": _digits(rect, str(int(entries[index].item.charges)), font)
		var cards := book_cards(side)
		var uses := book_uses(side)
		var free := book_free(side)
		for index in 15:
			var rect := Rect2(Vector2(29 + 53 * (index % 5), 389 + 52 * (index / 5)) + at, ICON)
			if index >= cards.size() or str(cards[index]).is_empty():
				ELFirstSpellCells.draw_empty(sheet, profile, rect)
				continue
			ELFirstSpellCells.draw_spell(sheet, profile, str(cards[index]), rect)
			if index < uses.size() and ELRunes.shown(int(uses[index])): _digits(rect, str(int(uses[index])), font, rune_ink(int(uses[index]), index < free.size() and free[index]))
			if index < free.size() and free[index]: _free_mark(rect, font)
		# Skills: the icon in the box left of each name (the middle of the
		# 50 px icon, cut to the box's shape), the rank as one to three stars.
		var codes: Array = hero.get("skills", {}).keys()
		for index in mini(SKILL_BOXES.size(), codes.size()):
			var box := Rect2(SKILL_BOXES[index] + at, SKILL_BOX)
			var rank := int(hero.skills[codes[index]])
			var icon := ELBuildingMessageView.skill_icon(profile, str(codes[index]), rank)
			if icon is AtlasTexture:
				var region: Rect2 = (icon as AtlasTexture).region
				var tall := region.size.x * SKILL_BOX.y / SKILL_BOX.x
				sheet.draw_texture_rect_region((icon as AtlasTexture).atlas, box, Rect2(region.position + Vector2(0, (region.size.y - tall) * 0.5), Vector2(region.size.x, tall)))
			for star in rank + 1: _star(box.position + Vector2(4.5 + star * 6.5, SKILL_BOX.y - 3.5))
	if not exchange:
		var spells := attached(heroes[0])
		for slot in 3:
			var rect := Rect2(362 + STEP * slot, 138, 50, 50)
			if gs_scroll + slot >= spells.size():
				ELFirstSpellCells.draw_empty(sheet, profile, rect)
				continue
			var icon := gs_icon(spells[gs_scroll + slot].code)
			if icon != null: sheet.draw_texture_rect(icon, rect, false)
			if gs_scroll + slot == gs_pick: sheet.draw_rect(rect.grow(1), Color("e8e0cc"), false, 2.0)
		var hero := state.object(heroes[0])
		var offers: Array = hero.get("skill_offers", []) if int(hero.get("skill_points", 0)) > 0 else []
		for slot in 3:
			var rect := Rect2(362 + STEP * slot, 233, 50, 50)
			# A cell without an offer shows the patterned empty cell, as the
			# items and global spells do (#420).
			if slot >= offers.size():
				ELFirstSpellCells.draw_empty(sheet, profile, rect)
				continue
			var icon := ELBuildingMessageView.skill_icon(profile, str(offers[slot]), int(hero.get("skills", {}).get(offers[slot], -1)) + 1)
			if icon != null: sheet.draw_texture_rect(icon, rect, false)
			if slot == offer_pick: sheet.draw_rect(rect.grow(1), Color("e8e0cc"), false, 2.0)
	if not drag.is_empty():
		var entries := ELHeroExchange.bar(state.object(int(drag.hero)))
		if int(drag.index) < entries.size():
			var icon := icon_for(entries[drag.index])
			var rect := Rect2(drag.at - ICON * 0.5, ICON)
			if icon != null: sheet.draw_texture_rect(icon, rect, false)
			sheet.draw_rect(rect, Color("e8e0cc"), false, 1.5)

## A right click on the sheet; true when consumed. It holds a tooltip up
## until the button is let go: on a learned skill (icon or name) or a
## level-up offer the original's skill tooltip with the skill's icon, name,
## rank and description (on the shops' hero panel too, #421).
func right_press(point: Vector2) -> bool:
	# A learned skill or level-up offer, a global spell scroll or a global
	# spell on the hero (#405, #417): the picture tooltip.
	var content := skill_picture_at(point)
	if content.is_empty(): content = scroll_tip_at(point)
	if not content.is_empty():
		right_release()
		_open_scroll_tip(content)
		_tip_held = true
		return true
	# A spellbook card: its full description (#418).
	var text := book_tip_at(point)
	# An artifact in the items row: its tooltip, held like a skill's (#172).
	if text.is_empty(): text = item_tip_at(point)
	# The specialisation plate: its name and description, held the same way (#351).
	if text.is_empty(): text = spec_tip_at(point)
	return hold_tip(text, point)

## True while a right press holds a tooltip up.
func held_tip_shown() -> bool:
	return (skill_tip != null and is_instance_valid(skill_tip)) or _tip_held

## The picture tooltip of the learned skill or level-up offer under `point`:
## its icon, its name with the rank's title under it (T_BASIC, T_ADVANCED,
## T_EXPERT) and its description; {} elsewhere.
func skill_picture_at(point: Vector2) -> Dictionary:
	for side in heroes.size():
		var hero := state.object(heroes[side])
		var codes: Array = hero.get("skills", {}).keys()
		for index in mini(SKILL_BOXES.size(), codes.size()):
			var area := Rect2(SKILL_BOXES[index] + RIGHT * side + Vector2(0, -3), Vector2(SKILL_BOX.x + 4 + 120, 20))
			if area.has_point(point): return _skill_picture(str(codes[index]), int(hero.skills[codes[index]]), area)
	if exchange or heroes.is_empty(): return {}
	var owner := state.object(heroes[0])
	var offers: Array = owner.get("skill_offers", []) if int(owner.get("skill_points", 0)) > 0 else []
	for slot in mini(3, offers.size()):
		var cell := Rect2(362 + STEP * slot, 233, 50, 50)
		if cell.has_point(point): return _skill_picture(str(offers[slot]), int(owner.get("skills", {}).get(offers[slot], -1)) + 1, cell)
	return {}

func _skill_picture(code: String, rank: int, cell: Rect2) -> Dictionary:
	var row := ELHeroSkills.definition(profile, code, rank)
	var title := _skill_name(code, rank).strip_edges()
	var key: String = ["T_BASIC", "T_ADVANCED", "T_EXPERT"][clampi(rank, 0, 2)]
	if profile.text(key) != key: title += "\n" + profile.text(key).strip_edges()
	var description := str(row.get("Description", row.get("Desc", "")))
	return {"cell": cell, "picture": ELBuildingMessageView.skill_icon(profile, code, rank), "picture_size": ICON, "title": title, "text": profile.text(description).strip_edges() if not description.is_empty() else ""}

## Holds `text` up next to `point` until the right button is let go; false
## (nothing shown) for an empty text.
func hold_tip(text: String, point: Vector2) -> bool:
	if text.is_empty(): return false
	right_release()
	skill_tip = PanelContainer.new()
	skill_tip.theme_type_variation = &"TooltipPanel"
	skill_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.theme_type_variation = &"TooltipLabel"
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 260
	skill_tip.add_child(label)
	sheet.add_child(skill_tip)
	skill_tip.reset_size()
	skill_tip.position = (point + Vector2(12, 12)).clamp(Vector2.ZERO, (sheet.size - skill_tip.size).max(Vector2.ZERO))
	return true

## The right button is let go: the held skill tooltip closes.
func right_release() -> void:
	if skill_tip != null and is_instance_valid(skill_tip): skill_tip.queue_free()
	skill_tip = null
	if _tip_held:
		_tip_held = false
		scroll_tip.hide()

## The name and description of the learned skill, or of the level-up offer
## (player report #132), under `point`, or "".
func skill_tip_at(point: Vector2) -> String:
	var offer := offer_tip_at(point)
	if not offer.is_empty(): return offer
	for side in heroes.size():
		var hero := state.object(heroes[side])
		var codes: Array = hero.get("skills", {}).keys()
		for index in mini(SKILL_BOXES.size(), codes.size()):
			if not Rect2(SKILL_BOXES[index] + RIGHT * side + Vector2(0, -3), Vector2(SKILL_BOX.x + 4 + 120, 20)).has_point(point): continue
			var code := str(codes[index])
			var rank := int(hero.skills[codes[index]])
			return _skill_name(code, rank) + "\n" + profile.text(str(ELHeroSkills.definition(profile, code, rank).get("Description", "")))
	return ""

## The specialisation plate of a hero panel (the bar under "Specialisation
## and skills" that carries its name), in panel coordinates.
func spec_rect(side: int) -> Rect2:
	return Rect2(SPEC_PLATE.position + RIGHT * side, SPEC_PLATE.size)

## The name and description of the specialisation whose plate is under
## `point`, or "" (none there, or the hero has none).
func spec_tip_at(point: Vector2) -> String:
	for side in heroes.size():
		if not spec_rect(side).has_point(point): continue
		var code := str(state.object(heroes[side]).get("specialization", "NONE"))
		var row: Dictionary = profile.table("HeroesSpecs").get(code, {}) if code != "NONE" else {}
		if row.is_empty(): return ""
		return (profile.text(str(row.get("Name", code))).strip_edges() + "\n" + profile.text(str(row.get("Desc", ""))).strip_edges()).strip_edges()
	return ""

## Cursor moves over the sheet: a dragged entry follows it.
func pointer(point: Vector2) -> void:
	if drag.is_empty(): return
	drag.at = point
	sheet.queue_redraw()

## Mouse wheel over the sheet; true when consumed.
func wheel(_point: Vector2, _direction: int) -> bool:
	return false

## The spellbook a side shows; the laboratory shows its draft instead.
func book_cards(side: int) -> Array:
	return state.object(heroes[side]).get("cards", [])

## The cantrip under each book slot ("" for none; ELRunes.under).
func book_under(side: int) -> Array[String]:
	return ELRunes.under(state.object(heroes[side])) if side < heroes.size() else ELRunes.under({})

## Research rules: the slots that carry their spell's free cast.
func book_free(side: int) -> Array[bool]:
	return ELFirstResearch.free_slots(state, state.object(heroes[side]), book_cards(side)) if side < heroes.size() else ([] as Array[bool])

func _free_mark(rect: Rect2, font: Font) -> void:
	# A dark plate in the cell's top left corner, the mark on it in the rune
	# digits' size, and the cell ringed in the same ink.
	var width := font.get_string_size(ELFirstResearch.FREE_MARK, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var plate := Rect2(rect.position, Vector2(width + 6, 17))
	sheet.draw_rect(plate, Color(0.02, 0.07, 0.02, 0.92))
	sheet.draw_rect(rect.grow(-0.5), ELFirstResearch.FREE_INK, false, 1.0)
	sheet.draw_string(font, plate.position + Vector2(3, 14), ELFirstResearch.FREE_MARK, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ELFirstResearch.FREE_INK)

func book_uses(side: int) -> Array:
	return state.object(heroes[side]).get("rune_uses", [])

func _portrait(hero: Dictionary) -> Texture2D:
	return profile.portrait(int(hud._art.portrait_row(hero).get("Face", 0)))

## The ink of a spell's rune count: red once its runes are spent (#433),
## unless a free cast (research rules) is still on it.
func rune_ink(count: int, free: bool) -> Color:
	return ELRunes.SPENT_INK if count == 0 and not free else DIGIT_INK

func _digits(rect: Rect2, text: String, font: Font, ink := DIGIT_INK) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var at := rect.end - Vector2(width + 3, 4)
	sheet.draw_string(font, at + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, 0.9))
	sheet.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)

func _star(center: Vector2) -> void:
	for pass_index in 2:
		# A dark rim keeps the star readable over the skill icon.
		var grow := 1.0 if pass_index == 0 else 0.0
		var points := PackedVector2Array()
		for index in 10:
			var radius := (3.4 if index % 2 == 0 else 1.4) + grow
			var angle := -PI / 2 + index * PI / 5
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		sheet.draw_colored_polygon(points, Color(0, 0, 0, 0.85) if pass_index == 0 else Color("e8c860"))

## Drawing, drag input and tooltips of the composed panel.
class Sheet extends Control:
	var view: ELHeroScreenView

	func _draw() -> void:
		view._draw_sheet()
		view._draw_held()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if view.wheel(event.position, -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1): accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			view.double_click = event.double_click
			if event.pressed:
				view.held = {}
				view.dragging = false
				view.press_at = event.position
				view.held_at = event.position
				view.press(event.position)
			else: view.release(event.position)
			accept_event()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			if view.right_press(event.position): accept_event()
		elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			view.right_release()
		elif event is InputEventMouseMotion:
			if not view.held.is_empty() and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				view.held_at = event.position
				if event.position.distance_to(view.press_at) > DRAG_SLOP: view.dragging = true
				if view.dragging: queue_redraw()
			view.pointer(event.position)
			view.hover(event.position)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT_SELF: view.hover(Vector2(-INF, -INF))

	func _get_tooltip(at_position: Vector2) -> String:
		return view.tooltip_at(at_position).strip_edges()

	## Godot's tooltip label never wraps, and some first-game card
	## descriptions are one line several screens wide (the laboratory's stock
	## tooltips): longer lines wrap at the battle tooltip's width.
	func _make_custom_tooltip(for_text: String) -> Object:
		return ELHeroScreenView.wrapped_tooltip(for_text)

## A tooltip label styled as TooltipLabel whose lines wrap past `width`.
static func wrapped_tooltip(text: String, width := ELSecondMapTooltip.MAX_LABEL_WIDTH) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"TooltipLabel"
	label.text = text
	if label.get_minimum_size().x > width:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = width
	return label
