class_name ELFirstSpellCells
## First game: how its spell grids draw a cell (the building screen's spell
## list).
##
## - A spell that is not yet on sale is shaded with SYMBOLS (0, 60, 4 x 4), a
##   white square of alpha 136, tinted black. The building screen shades a
##   laboratory's next tier once and the tier after it twice, so the last
##   tier reads darker still.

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

## `layers` passes of the shade over a cell.
static func draw_shade(canvas: CanvasItem, profile: ELProfile, rect: Rect2, layers: int) -> void:
	var symbols := sheet(profile, "SYMBOLS")
	for pass_index in layers:
		if symbols != null: canvas.draw_texture_rect_region(symbols, rect, SHADE, Color.BLACK)
		else: canvas.draw_rect(rect, Color(0, 0, 0, SHADE_ALPHA))

## How bright a cell is after `layers` shade passes (1 = untouched).
static func shaded(layers: int) -> float:
	return pow(1.0 - SHADE_ALPHA, layers)
