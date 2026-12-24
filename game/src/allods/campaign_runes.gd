class_name ELAllodsRuneBar
extends Control
## The hero's two rune slots in the second game's bag, for the Allods
## campaign: two copies of the bag's own specialisation field in its empty
## bottom bar, each with the original list. The choice is part of the bag: OK
## keeps it, Cancel drops it. A spell that can take a rune carries a stone,
## faint until its rune stands in a slot.
##
## The specialisation field in the panel art, and the two places it is drawn.
const FIELD := Rect2(28.5, 168.5, 268, 29)
const PLACES := [Vector2(20, 554), Vector2(306, 554)]
const LIST_WIDTH := 356.0
const DIM := Color8(0x7a, 0x70, 0x58)
const STONE := 0.36
const NONE_YET := "You have no runes yet. Shops sell them for the spells you own, and some people give them away."

var view: ELSecondInventoryView
var chosen: Array[String] = ["", ""]
var opened := -1
var list: ELArtDropList
var labels: Array[Label] = []
var arrows: Array[BaseButton] = []
var _rows: Array = []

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
	var active: Array = view.state.object(view.hero_id).get("formulas", [])
	for slot in 2:
		chosen[slot] = str(active[slot]) if slot < active.size() else ""
		var label := view._label("", 15, HORIZONTAL_ALIGNMENT_LEFT, view.WHITE)
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: open(slot if opened != slot else -1))
		labels.append(label)
		var arrow := ELSecondNotebookView.ArtButton.make(view.hud, "InvScrDropBtn")
		arrow.pressed.connect(func(): open(slot if opened != slot else -1))
		view.canvas.add_child(arrow)
		arrows.append(arrow)
	list = ELArtDropList.new()
	list.name = "RuneList"
	view.canvas.add_child(list)
	var pieces: Array = []
	for row: Dictionary in view.hud.rows("SpecPopupTexturesCtrl"): pieces.append(view.hud.cut(row))
	list.setup(pieces, ELArtDropList.row_font(), ELSecondNotebookView.ArtButton.make(view.hud, "SpecPopupUp"), ELSecondNotebookView.ArtButton.make(view.hud, "SpecPopupDown"))
	list.thumb_texture = ELArtDropList.thumb_art(view.profile)
	list.chosen.connect(func(index: int): choose(opened, index))
	list.hide()

func layout() -> void:
	size = view.canvas.size
	for slot in 2:
		var at: Vector2 = view._offset + PLACES[slot]
		labels[slot].position = at + Vector2(34, 2)
		labels[slot].size = Vector2(FIELD.size.x - 70, 25)
		arrows[slot].place(at - FIELD.position)
	refresh()

func refresh() -> void:
	for slot in 2:
		var code := chosen[slot]
		var ready := not code.is_empty() and prepared(ELAllodsProfile.base(code))
		ELSecondAdventureHud.fit_text(labels[slot], caption(code) if not code.is_empty() else _t("Rune slot"), 15, FIELD.size.x - 72)
		labels[slot].add_theme_color_override("font_color", view.WHITE if ready else DIM)
		labels[slot].tooltip_text = tip(code) if not code.is_empty() else _t("This rune slot is empty.") + "\n" + _t("Click and choose a rune. It gives one spell of the active deck an enhanced version, which you may cast instead of the usual one." if not _known().is_empty() else NONE_YET)
	queue_redraw()
	view.surface.queue_redraw()

func _t(value: String) -> String:
	return ELAllodsText.say(value, view.profile.russian)

## "Fire Arrow · Extra targets"
func caption(code: String) -> String:
	return "%s · %s" % [view.profile.text(str(view.profile.table("CombatSpells")[ELAllodsProfile.base(code)].Name)), view.profile.rune_caption(code)]

func tip(code: String) -> String:
	var text := caption(code) + "\n" + view.profile.card_description(code)
	return text if view.model.deck.has(ELAllodsProfile.base(code)) else text + "\n" + _t("Its spell is not in the active deck.")

## Whether a rune is chosen for `spell` and the spell is in the deck.
func prepared(spell: String) -> bool:
	return view.model.deck.has(spell) and chosen.any(func(code: String) -> bool: return not code.is_empty() and ELAllodsProfile.base(code) == spell)

func _known() -> Array:
	return view.state.object(view.hero_id).get("recipes", [])

## The rune of `spell` that stands in a slot, or one that could, or "".
func rune_of(spell: String) -> String:
	for code: String in chosen + _known():
		if not code.is_empty() and ELAllodsProfile.base(code) == spell: return code
	return ""

## What a spell's tooltip adds about runes, or "".
func note(spell: String) -> String:
	if not view.profile.takes_rune(spell): return ""
	var code := rune_of(spell)
	if code.is_empty(): return _t("Shops sell runes for this spell.")
	return _t("Rune: %s") % view.profile.rune_caption(code) if code in chosen else _t("Can take a rune: choose it in a slot below.")

## The rune stone in the corner of a spell that can take a rune.
func mark(target: Control, spell: String, rect: Rect2, in_deck: bool) -> void:
	if not view.profile.takes_rune(spell): return
	var code := rune_of(spell)
	draw_stone(target, view.profile, code, rect, in_deck and code in chosen and not code.is_empty())

## A rune's stone, or the plain one, in the lower right corner of a card. The
## deck editor of the duels marks its spells the same way.
static func draw_stone(target: Control, profile: ELAllodsProfile, code: String, rect: Rect2, active: bool) -> void:
	var stone: Texture2D = profile.rune_stone(code)
	if stone == null: return
	var size := Vector2.ONE * roundf(rect.size.x * STONE)
	var at := Rect2(rect.end - size, size)
	target.draw_rect(at.grow(1), Color(0.03, 0.02, 0.02, 1.0 if active else 0.6))
	target.draw_texture_rect(stone, at, false, Color.WHITE if active else Color(1, 1, 1, 0.5))

## The same stone on a hand card of the battle that has an enhanced version,
## in the upper corner: the charges are counted in the lower one.
static func mark_hand(button: TextureButton, duel: ELAllodsDuel, side: int, card: String) -> void:
	var code := duel.prepared(side, card)
	var stone: Texture2D = duel.catalogue().rune_stone(code) if not code.is_empty() else null
	if stone == null: return
	button.tooltip_text += "\n" + ELAllodsText.say("Rune: %s", duel.catalogue().russian) % duel.catalogue().rune_caption(code)
	var side_length := roundf(button.custom_minimum_size.x * STONE)
	var picture := TextureRect.new()
	picture.texture = stone
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(side_length, side_length)
	picture.position = Vector2(button.custom_minimum_size.x - side_length, 0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(picture)

func open(slot: int) -> void:
	if slot >= 0 and _known().is_empty():
		view.show_message(_t(NONE_YET))
		return
	opened = slot
	list.visible = slot >= 0
	if slot < 0: return
	view.spec_popup.hide()
	# Recipes for spells in the deck first.
	var known := _known().duplicate()
	var usable := known.filter(func(code: String) -> bool: return view.model.deck.has(ELAllodsProfile.base(code)))
	_rows = [""] + usable + known.filter(func(code: String) -> bool: return not usable.has(code))
	var names: Array = [_t("No rune")]
	var tips: Array = [""]
	for code: String in _rows.slice(1):
		names.append(caption(code))
		tips.append(tip(code))
	list.fill(names, tips, _rows.find(chosen[slot]))
	for index in range(usable.size() + 1, _rows.size()):
		for ink: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: list.row_button(index).add_theme_color_override(ink, DIM)
	list.place(Rect2(Vector2.ZERO, Vector2(LIST_WIDTH, 0)))
	# Upwards, over the panel.
	list.position = view._offset + PLACES[slot] - Vector2(0, list.size.y)
	list.move_to_front()

## One recipe for a spell: taking another one for it frees the other slot.
func choose(slot: int, index: int) -> void:
	open(-1)
	if slot < 0 or index < 0 or index >= _rows.size(): return
	var code: String = _rows[index]
	for other in 2:
		if not code.is_empty() and not chosen[other].is_empty() and ELAllodsProfile.base(chosen[other]) == ELAllodsProfile.base(code): chosen[other] = ""
	chosen[slot] = code
	view._play(ELSecondInventory.SELECT)
	refresh()

func commit() -> void:
	view.state.object(view.hero_id).formulas = chosen.filter(func(code: String) -> bool: return not code.is_empty())

func _draw() -> void:
	for slot in 2:
		var at: Vector2 = view._offset + PLACES[slot]
		var field := Rect2(view._offset + FIELD.position, FIELD.size)
		for piece: Dictionary in view._pieces:
			var part: Rect2 = piece.rect.intersection(field)
			if part.has_area(): draw_texture_rect_region(piece.texture, Rect2(part.position - field.position + at, part.size), Rect2(piece.source.position + part.position - piece.rect.position, part.size))
		var icon: Texture2D = view.profile.rune_icon(chosen[slot]) if not chosen[slot].is_empty() else null
		var stone: Texture2D = view.profile.rune_stone() if icon == null else null
		if stone != null: draw_texture_rect(stone, Rect2(at + Vector2(6, 4), Vector2(21, 21)), false, Color(1, 1, 1, 0.55))
		if icon != null: draw_texture_rect(icon, Rect2(at + Vector2(5, 3), Vector2(23, 23)), false, Color.WHITE if prepared(ELAllodsProfile.base(chosen[slot])) else Color(1, 1, 1, 0.45))
