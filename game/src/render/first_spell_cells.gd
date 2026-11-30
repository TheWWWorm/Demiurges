class_name ELFirstSpellCells
## First game: how its spell grids draw a cell (the hero screen's book, the
## laboratory's stock and the building screen's spell list).
##
## - A spell's rarity is marked in the icon's top-left corner by one to three
##   yellow dashes (Common, Rare, Unique; a Cantrip has none): a 15 x 7 cell
##   of TOOLTIP from (0, 100), one cell further right per rarity step.
## - A place without a spell or item (the book, the hero's item bar and
##   global spells, the stock lists) shows the knotted tile of HERO_PANEL_3
##   (206, 60, 50 x 50).
## - A spell that is not yet on sale is shaded with SYMBOLS (0, 60, 4 x 4), a
##   white square of alpha 136, tinted black. The building screen shades a
##   laboratory's next tier once and the tier after it twice, so the last
##   tier reads darker still.

const MARK := Rect2(0, 100, 15, 7)
const RARITIES := ["Cantrip", "Common", "Rare", "Unique"]
const EMPTY := Rect2(206, 60, 50, 50)
const SHADE := Rect2(0, 60, 4, 4)
## SYMBOLS' own alpha over the shade square, used when the sheet is missing.
const SHADE_ALPHA := 136.0 / 255.0

## Archive paths of the InterfaceTextures names, per profile.
static var _paths: Dictionary = {}

static func sheet(profile: ELProfile, name: String) -> Texture2D:
	if profile == null: return null
	var key := "%s/%s" % [profile.id, name]
	if not _paths.has(key):
		var path := ""
		for definition: Dictionary in profile.table("InterfaceTextures").values():
			if str(definition.get("Name", "")) == name: path = "Interface/" + str(definition.get("Path", ""))
		_paths[key] = path
	return profile.texture(_paths[key]) if not str(_paths[key]).is_empty() else null

## Rarity step of a spell: 0 for a Cantrip (no mark) to 3 for a Unique.
static func rarity(profile: ELProfile, card: String) -> int:
	return maxi(0, RARITIES.find(str(profile.table("CombatSpells").get(card, {}).get("Rarity", ""))))

## The rarity mark's source cell in TOOLTIP, or an empty rect for none.
static func mark_source(step: int) -> Rect2:
	if step <= 0: return Rect2()
	return Rect2(MARK.position + Vector2(MARK.size.x * (step - 1), 0), MARK.size)

## A spell's icon with its rarity mark; `tint` modulates both.
static func draw_spell(canvas: CanvasItem, profile: ELProfile, card: String, rect: Rect2, tint := Color.WHITE) -> void:
	var icon := profile.card_icon(card)
	if icon != null: canvas.draw_texture_rect(icon, rect, false, tint)
	draw_mark(canvas, profile, card, rect, tint)

static func draw_mark(canvas: CanvasItem, profile: ELProfile, card: String, rect: Rect2, tint := Color.WHITE) -> void:
	var source := mark_source(rarity(profile, card))
	var marks := sheet(profile, "TOOLTIP")
	if source.has_area() and marks != null: canvas.draw_texture_rect_region(marks, Rect2(rect.position, source.size), source, tint)

## The knotted tile of a place without a spell or item.
static func draw_empty(canvas: CanvasItem, profile: ELProfile, rect: Rect2) -> void:
	var tiles := sheet(profile, "HERO_PANEL_3")
	if tiles != null: canvas.draw_texture_rect_region(tiles, rect, EMPTY)

## `layers` passes of the shade over a cell.
static func draw_shade(canvas: CanvasItem, profile: ELProfile, rect: Rect2, layers: int) -> void:
	var symbols := sheet(profile, "SYMBOLS")
	for pass_index in layers:
		if symbols != null: canvas.draw_texture_rect_region(symbols, rect, SHADE, Color.BLACK)
		else: canvas.draw_rect(rect, Color(0, 0, 0, SHADE_ALPHA))

## How bright a cell is after `layers` shade passes (1 = untouched).
static func shaded(layers: int) -> float:
	return pow(1.0 - SHADE_ALPHA, layers)
