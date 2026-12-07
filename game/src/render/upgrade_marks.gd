class_name ELUpgradeMarks
## First game: the tier of an upgradable building (mine, fort, portal,
## laboratory) marked on its picture by yellow dashes in the top-left corner,
## as a spell's rarity is marked on its icon (ELFirstSpellCells): one dash
## for a building not yet upgraded, two after the first upgrade, three when
## fully upgraded (player request #416). Shown in the adventure panel's
## building list, on the map tooltip's picture and in the Remote Use prompt.

## Dashes for `item`, or 0 for a building without upgrades.
static func count(profile: ELProfile, item: Dictionary) -> int:
	if profile == null or profile.id != "el1" or item.is_empty(): return 0
	match ELBuildingScreen.category(item):
		0:
			if item.get("group") != "mines" or not _mine_levels(profile, str(item.get("name", ""))): return 0
		1:
			if item.get("type") != "fort": return 0
		2, 3: pass
		_: return 0
	return clampi(ELBuildingScreen.level(item) + 1, 1, ELFirstSpellCells.RARITIES.size() - 1)

## Whether the mine's table has a row above the first level.
static func _mine_levels(profile: ELProfile, name: String) -> bool:
	for row: Dictionary in profile.table("ResourceMine").values():
		if row.get("Name") == name and int(row.get("Level", 0)) > 0: return true
	return false

## Draws `dashes` at the top-left corner of `rect` (TOOLTIP mark cells).
static func draw(canvas: CanvasItem, profile: ELProfile, dashes: int, rect: Rect2) -> void:
	var source := ELFirstSpellCells.mark_source(dashes)
	var marks := ELFirstSpellCells.sheet(profile, "TOOLTIP")
	if source.has_area() and marks != null: canvas.draw_texture_rect_region(marks, Rect2(rect.position, source.size), source)

## A control laid over a picture that draws its dashes; the tooltip panel's
## picture carries one.
class Overlay extends Control:
	var profile: ELProfile
	var dashes := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func show_marks(source: ELProfile, value: int) -> void:
		if source == profile and value == dashes: return
		profile = source
		dashes = value
		queue_redraw()

	func _draw() -> void:
		if dashes <= 0 or profile == null: return
		# The picture is centred in its rect at its own aspect.
		var picture := get_parent() as TextureRect
		var area := Rect2(Vector2.ZERO, size)
		if picture != null and picture.texture != null:
			var natural := picture.texture.get_size()
			var fit := minf(size.x / natural.x, size.y / natural.y) if natural.x > 0 and natural.y > 0 else 1.0
			var shown := natural * fit
			area = Rect2(((size - shown) * 0.5).floor(), shown)
		ELUpgradeMarks.draw(self, profile, dashes, area)
