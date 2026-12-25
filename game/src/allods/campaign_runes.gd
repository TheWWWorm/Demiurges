class_name ELAllodsRuneBar
extends Control
## The runes on the hero's screen of the Allods campaign: a button in its empty
## bottom bar that opens ELAllodsRuneScreen, and how many of the hero's runes
## stand on cards. The choice is part of the bag: OK keeps it, Cancel drops it.
## A card shows the inscriptions of all its runes, here and in every other list.
const NONE_YET := "You have no runes yet. Shops sell them, and some people give them away."
## The button, a plate of the original game menu at a smaller size, and the note
## beside it, in the panel's own pixels.
const BUTTON := Rect2(26, 550, 200, 37)
const NOTE := Rect2(240, 552, 330, 32)
const PLATE := "EscOptions"

var view: ELSecondInventoryView
## The runes that stand on cards, as the hero record keeps them.
var formulas: Array[String] = []
var screen: ELAllodsRuneScreen
var button: ELSecondAdventureHud.EscButton
var count: Label

static func wanted(inventory: ELSecondInventoryView) -> bool:
	return inventory.profile is ELAllodsCampaignProfile and inventory.hero_id == inventory.state.main_hero

static func make(inventory: ELSecondInventoryView) -> ELAllodsRuneBar:
	var bar := ELAllodsRuneBar.new()
	bar.view = inventory
	bar.name = "RuneBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory.canvas.add_child(bar)
	bar._build()
	return bar

func _build() -> void:
	formulas.assign(view.state.object(view.hero_id).get("formulas", []))
	count = view._label("", 16, HORIZONTAL_ALIGNMENT_LEFT, view.WHITE)
	count.mouse_filter = Control.MOUSE_FILTER_STOP
	var factor := BUTTON.size.y / 57.0
	button = ELSecondAdventureHud.EscButton.make(view.hud, PLATE, BUTTON.size.x / factor)
	button.name = "EditRunes"
	button.caption = _t("Edit runes")
	button.scale = Vector2(factor, factor)
	button.size = BUTTON.size / factor
	button.pressed.connect(open)
	view.canvas.add_child(button)

func _t(value: String) -> String:
	return ELAllodsText.say(value, view.profile.russian)

func open() -> void:
	if screen != null or not view.model.carried().is_empty(): return
	view.show_specs(false)
	screen = ELAllodsRuneScreen.open(self)
	refresh()

func opened() -> bool:
	return screen != null

func layout() -> void:
	size = view.canvas.size
	button.position = BUTTON.position + view._offset
	count.position = NOTE.position + view._offset
	count.size = NOTE.size
	refresh()
	if screen != null: screen.layout()

func refresh() -> void:
	var owned: Array = view.state.object(view.hero_id).get("recipes", [])
	ELSecondAdventureHud.fit_text(count, _t("Runes on cards: %d of %d") % [ELAllodsProfile.stones(ELAllodsProfile.sockets(formulas, view.model.deck)).size(), owned.size()] if not owned.is_empty() else "", 16, NOTE.size.x)
	# A hint that was about to open would show over the rune screen.
	button.tooltip_text = _t("Choose which cards of the active deck carry your runes.") if screen == null else ""
	button.queue_redraw()
	view.surface.queue_redraw()

## The version of the active deck's card `slot`, or "".
func rune_on(slot: int) -> String:
	return ELAllodsProfile.sockets(formulas, view.model.deck)[slot] if slot >= 0 and slot < view.model.deck.size() else ""

## What a card's tooltip adds about runes, or "". `slot` is its place in the
## active deck, -1 in the reserve.
func note(card: String, slot: int) -> String:
	if not view.profile.takes_rune(card): return ""
	var code := rune_on(slot)
	if not code.is_empty(): return view.profile.rune_line(code)
	return _t("Can take a rune: press “Edit runes”.") if view.state.object(view.hero_id).get("recipes", []).any(func(rune: String) -> bool: return view.profile.fits(card, rune)) else ""

func mark(target: Control, slot: int, rect: Rect2) -> void:
	draw_runes(target, view.profile, rune_on(slot), rect)

func commit() -> void:
	view.state.object(view.hero_id).formulas = formulas.duplicate()

## Where `count` runes stand on a card: along its top, four to a row, the smaller
## the more there are. `reserved` is the width kept free at the upper left, for a
## cost, and `least` the size below which they get no smaller while there is room.
static func rune_rects(rect: Rect2, count: int, reserved := 0.0, least := 0.0) -> Array[Rect2]:
	var result: Array[Rect2] = []
	if count <= 0: return result
	var width := rect.size.x
	var columns := mini(4, count)
	var side := width * (0.36 if count <= 2 else 0.24 if count <= 4 else 0.2)
	side = maxf(side, minf(least, width * 0.24))
	var free := width - reserved - width * 0.04
	side = minf(side, free / columns)
	var from := Vector2(rect.position.x + reserved + (free + width * 0.04 - side * columns) * 0.5, rect.position.y + rect.size.y * 0.04)
	for index in count: result.append(Rect2(from + Vector2(index % 4, index / 4) * side, Vector2.ONE * side))
	return result

## The eight places on a large picture: clockwise around it from the top centre,
## as the camp of Evil Islands shows a spell.
static func ring_rects(rect: Rect2) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var side := rect.size.x * 0.208
	for way: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1)]:
		result.append(Rect2(rect.get_center() + way * rect.size.x * 0.355 - Vector2.ONE * side * 0.5, Vector2.ONE * side))
	return result

## All runes of the version `code` on its card drawn in `rect`, each with its own
## inscription. `places` instead of the usual ones, for the ring.
static func draw_runes(target: Control, profile: ELAllodsProfile, code: String, rect: Rect2, reserved := 0.0, tint := Color.WHITE, places: Array[Rect2] = []) -> void:
	var runes := ELAllodsRunes.kinds(code)
	if runes.is_empty(): return
	var real := maxf(0.1, (target.get_viewport().get_final_transform() * target.get_global_transform_with_canvas()).get_scale().y)
	if places.is_empty(): places = rune_rects(rect, runes.size(), reserved, 11.0 / real)
	for index in mini(runes.size(), places.size()): draw_glyph(target, profile, runes[index], places[index], tint, real)

static func draw_glyph(target: Control, profile: ELAllodsProfile, kind: String, place: Rect2, tint: Color, real: float) -> void:
	# As many pixels as the window shows: small inscriptions blur otherwise.
	var px := maxi(4, roundi(place.size.x * real))
	var glyph := profile.rune_glyph(kind, px)
	if glyph != null: target.draw_texture_rect(glyph, Rect2((place.position * real).round() / real, Vector2.ONE * px / real), false, tint)

## The same as a control of its own over a picture that no code here draws.
static func add_runes(host: Control, profile: ELAllodsProfile, code: String, rect: Rect2, reserved := 0.0, ring := false) -> Control:
	var marks := Control.new()
	marks.name = "Runes"
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.position = rect.position
	marks.size = rect.size
	marks.draw.connect(func() -> void:
		var area := Rect2(Vector2.ZERO, marks.size)
		draw_runes(marks, profile, code, area, reserved, Color.WHITE, ring_rects(area) if ring else ([] as Array[Rect2])))
	host.add_child(marks)
	return marks

## How many equal stones lie in one slot of a list, for one that shows `rect`.
static func draw_count(target: Control, profile: ELProfile, rect: Rect2, count: int) -> void:
	var sheet := profile.texture("Interface/combatsymbols")
	if count < 2 or sheet == null: return
	var unit := sheet.get_width() / 256.0
	var side := rect.size.x * 0.36
	var step := side * 0.72
	var digits := ELCombatSymbols.digits(count)
	var plate := Rect2(rect.end - Vector2(step * digits.size() + side * 0.28, side), Vector2(step * digits.size() + side * 0.28, side))
	target.draw_rect(plate, Color(0.03, 0.02, 0.02, 0.85))
	for index in digits.size():
		var cell := ELCombatSymbols.cell_rect(digits[index])
		target.draw_texture_rect_region(sheet, Rect2(plate.position + Vector2(index * step, 0), Vector2(side, side)), Rect2(cell.position * unit, cell.size * unit))

## The runes on a hand card of the battle. `slot` is the hand slot of `card`.
static func mark_hand(button: TextureButton, duel: ELAllodsDuel, side: int, slot: int, card: String) -> void:
	var code := duel.page_rune(side, slot, card)
	if code.is_empty(): return
	button.tooltip_text += "\n" + duel.catalogue().rune_line(code)
	add_runes(button, duel.catalogue(), code, Rect2(Vector2.ZERO, button.custom_minimum_size))
