class_name ELAllodsRuneBar
extends Control
## The runes on the hero's screen of the Allods campaign: a button in its empty
## bottom bar that opens ELAllodsRuneScreen, and how many of the hero's runes
## stand on cards. The choice is part of the bag: OK keeps it, Cancel drops it.
## A card with a rune carries its stone, here and in every other list.
const STONE := 0.36
const NONE_YET := "You have no runes yet. Shops sell them for the spells you own, and some people give them away."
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
	ELSecondAdventureHud.fit_text(count, _t("Runes on cards: %d of %d") % [ELAllodsProfile.fitting(formulas, view.model.deck).size(), owned.size()] if not owned.is_empty() else "", 16, NOTE.size.x)
	# A hint that was about to open would show over the rune screen.
	button.tooltip_text = _t("Choose which cards of the active deck carry your runes.") if screen == null else ""
	button.queue_redraw()
	view.surface.queue_redraw()

## The rune on the active deck's card `slot`, or "".
func rune_on(slot: int) -> String:
	return ELAllodsProfile.sockets(formulas, view.model.deck)[slot] if slot >= 0 and slot < view.model.deck.size() else ""

## What a card's tooltip adds about runes, or "". `slot` is its place in the
## active deck, -1 in the reserve.
func note(card: String, slot: int) -> String:
	if not view.profile.takes_rune(card): return ""
	var code := rune_on(slot)
	if not code.is_empty(): return view.profile.rune_line(code)
	return _t("Can take a rune: press “Edit runes”.") if view.state.object(view.hero_id).get("recipes", []).any(func(other: String) -> bool: return ELAllodsProfile.base(other) == card) else _t("Shops sell runes for this spell.")

func mark(target: Control, slot: int, rect: Rect2) -> void:
	draw_stone(target, view.profile, rune_on(slot), rect)

func commit() -> void:
	view.state.object(view.hero_id).formulas = formulas.duplicate()

## A rune's stone in the lower right corner of a card. The deck editor of the
## duels marks its cards the same way.
static func draw_stone(target: Control, profile: ELAllodsProfile, code: String, rect: Rect2) -> void:
	var stone: Texture2D = profile.rune_stone(code) if not code.is_empty() else null
	if stone == null: return
	var size := Vector2.ONE * roundf(rect.size.x * STONE)
	var at := Rect2(rect.end - size, size)
	target.draw_rect(at.grow(1), Color(0.03, 0.02, 0.02))
	target.draw_texture_rect(stone, at, false)

## The same stone on a hand card of the battle, in the upper corner: the
## charges are counted in the lower one. `slot` is the card's hand slot.
static func mark_hand(button: TextureButton, duel: ELAllodsDuel, side: int, slot: int) -> void:
	var code := duel.page_rune(side, slot)
	var stone: Texture2D = duel.catalogue().rune_stone(code) if not code.is_empty() else null
	if stone == null: return
	button.tooltip_text += "\n" + duel.catalogue().rune_line(code)
	var side_length := roundf(button.custom_minimum_size.x * STONE)
	var picture := TextureRect.new()
	picture.texture = stone
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(side_length, side_length)
	picture.position = Vector2(button.custom_minimum_size.x - side_length, 0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(picture)
