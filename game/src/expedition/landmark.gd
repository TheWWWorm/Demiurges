class_name ELExpeditionLandmark
extends RefCounted
## The places of the road: Etherlords' own map objects standing on a painted
## piece of the campaign map. The models come from the player's installed game
## and are photographed once; only the empty grounds are our own paintings.

const GROUND := "res://assets/expedition/ground-%s.webp"
const SIDE := 640
const PITCH := deg_to_rad(24.0)
# Lamp-lit parchment, not the noon of the adventure map.
const LIGHT := Color(0.94, 0.89, 0.81)

const WAGON := "Model/tebuad15@TerrainObjects/TradeWagon00"
const FIRE := "icon/rest"

## picture: [ground, [[object, middle (of the width), height (of the room above
## the words)], ...]]
const PLACES := {
	"spring": ["moss", [["ResourceCut/Res.Root.3", 0.30, 0.62], ["TerrObj/Spring_02", 0.46, 1.0], ["ResourceCut/Res.Root.3", 0.61, 0.46]]],
	"mirror": ["slate", [["AdditionalBuildings/Lake", 0.5, 0.95]]],
	"totem": ["moss", [["ResourceCut/Res.Root.3", 0.38, 0.4], ["AdditionalBuildings/E2Green8", 0.5, 1.0]]],
	"reliquary": ["umber", [["AdditionalBuildings/ArtefactRecharger", 0.5, 1.0]]],
	"bridge": ["slate", [["AdditionalBuildings/E2Blue4", 0.5, 1.0]]],
	"caravan": ["ochre", [[WAGON, 0.72, 0.52], [WAGON, 0.56, 0.7], [WAGON, 0.36, 0.92]]],
	"courier": ["ochre", [["Model/tebuad14@TerrainObjects/MageWagon00", 0.5, 0.86]]],
	"forge": ["rust", [["TerrObj/RedSettlement05", 0.44, 1.0], [FIRE, 0.60, 0.55]]],
	"cartographer": ["slate", [["Model/tebuad32@TerrainObjects/Alpha/WanderersCitadel00", 0.5, 1.0]]],
	"arena": ["rust", [["Model/tebuad20@TerrainObjects/AltarofWar00", 0.5, 1.0]]],
	"vault": ["moss", [["AdditionalBuildings/Runestone1Green", 0.42, 0.9], ["AdditionalBuildings/WardingStoneGreen", 0.60, 0.8]]],
	"feast": ["rust", [["TerrObj/RedSettlement08", 0.41, 1.0], ["TerrObj/RedSettlement01", 0.63, 0.7], [FIRE, 0.53, 0.5]]],
	"broker": ["ochre", [["TerrObj/Merchant1", 0.36, 1.0], ["Model/tear1@TerrainObjects/Alpha/Amulet02", 0.54, 0.75], ["Model/tear3@TerrainObjects/Rod02", 0.66, 0.66]]],
	"bounty": ["ochre", [["AdditionalBuildings/Sign", 0.38, 0.62], ["Buildings/Fortress.0.Green", 0.52, 1.0]]],
	"archive": ["slate", [["TerrObj/BlueSettlement05", 0.42, 1.0], ["TerrObj/Magister00", 0.58, 0.78]]],
	"anvil": ["umber", [["AdditionalBuildings/E2Black1", 0.5, 1.0]]],
	"library": ["slate", [["TerrObj/BlueSettlement02", 0.42, 1.0], ["TerrObj/Merchant2", 0.60, 0.72]]],
	"shrine": ["moss", [["AdditionalBuildings/Specialization", 0.5, 1.0]]],
	"constructor": ["umber", [["AdditionalBuildings/ArtefactRecipe", 0.43, 1.0], ["TerrObj/BlackSettlement06", 0.59, 0.66]]],
	"engraver": ["umber", [["TerrObj/BlackSettlement05", 0.40, 1.0], ["AdditionalBuildings/ArtefactRecipe", 0.60, 0.72]]],
	"handler": ["rust", [["TerrObj/RedSettlement05", 0.38, 0.9], ["AdditionalBuildings/Prison", 0.60, 0.9]]],
	"cart": ["ochre", [["Model/tebuad14@TerrainObjects/MageWagon00", 0.42, 0.9], ["TerrObj/Merchant3", 0.62, 0.72]]],
	"camp": ["umber", [["TerrObj/Hwall04", 0.45, 0.95], [FIRE, 0.56, 0.6]]],
	"merchant": ["ochre", [["TerrObj/Merchant2", 0.43, 1.0], ["TerrObj/Merchant4", 0.57, 0.68]]],
	"treasure": ["umber", [["Model/tear1@TerrainObjects/Alpha/Amulet02", 0.5, 1.0]]],
	"crossroads": ["ochre", [["AdditionalBuildings/StoneSign", 0.5, 0.9]]],
	"won": ["ochre", [["Model/tebuca5@TerrainObjects/WhiteCastle00", 0.5, 1.0]]],
	"lost": ["umber", [["AdditionalBuildings/Prison", 0.5, 1.0]]],
}

static var _shots := {}
static var _busy := {}

static func has(picture: String) -> bool: return PLACES.has(picture)

static func ground(picture: String) -> Texture2D:
	if not PLACES.has(picture): return null
	var path: String = GROUND % PLACES[picture][0]
	return load(path) if ResourceLoader.exists(path) else null

## Draws the objects of `picture` standing on `floor_line` inside `area`.
## What is not photographed yet appears by itself: the canvas is redrawn then.
static func draw(canvas: Control, profile: ELProfile, picture: String, area: Rect2, floor_line: float) -> void:
	if profile == null or not PLACES.has(picture): return
	var room := floor_line - area.position.y - 8.0
	if room < 30.0: return
	# A low scene keeps its objects as close together as a tall one.
	var spread := minf(area.size.x, room * 5.2)
	for thing: Array in PLACES[picture][1]:
		var shot := shot_of(canvas, profile, thing[0])
		if shot == null: continue
		var high := room * float(thing[2])
		var wide := high * shot.get_width() / shot.get_height()
		var most := area.size.x * 0.46
		if wide > most:
			high *= most / wide
			wide = most
		var middle := area.get_center().x + spread * (float(thing[1]) - 0.5)
		# The nearer things stand a little lower.
		var foot := floor_line - (1.0 - float(thing[2])) * room * 0.16
		canvas.draw_texture_rect(_shade(), Rect2(middle - wide * 0.62, foot - high * 0.2, wide * 1.24, high * 0.3), false, Color(0.03, 0.02, 0.01, 0.8))
		canvas.draw_texture_rect(shot, Rect2(middle - wide * 0.5, foot - high, wide, high), false, LIGHT)

static var _soft: GradientTexture2D

static func _shade() -> Texture2D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.gradient = Gradient.new()
		_soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	return _soft

## The cut-out picture of a map object, or null while it is being taken.
static func shot_of(canvas: Control, profile: ELProfile, id: String) -> Texture2D:
	if id.begins_with("icon/"): return ELExpeditionLook.icon(id.trim_prefix("icon/"))
	if _shots.has(id): return _shots[id]
	if not _busy.has(id):
		_busy[id] = []
		_photograph(profile, id, canvas.get_tree())
	if _busy.has(id) and canvas not in _busy[id]: _busy[id].append(canvas)
	return null

static func _photograph(profile: ELProfile, id: String, tree: SceneTree) -> void:
	var taken: Texture2D = null
	# Without a screen there is nothing to photograph with.
	if DisplayServer.get_name() != "headless":
		var view := ELWikiPreview.stage_object(profile, id, Vector2i(SIDE, SIDE), true)
		if view != null:
			tree.root.add_child.call_deferred(view)
			# The idle pose settles, then the camera closes in on it.
			for wait in 4: await tree.process_frame
			ELWikiPreview.frame(view, ELWikiPreview.YAW, PITCH, 1.0)
			for wait in 2: await tree.process_frame
			await RenderingServer.frame_post_draw
			var image := view.get_texture().get_image()
			view.queue_free()
			if image != null and image.get_used_rect().has_area():
				image = image.get_region(image.get_used_rect())
				image.convert(Image.FORMAT_RGBA8)
				image.generate_mipmaps()
				taken = ImageTexture.create_from_image(image)
	_shots[id] = taken
	var waiting: Array = _busy[id]
	_busy.erase(id)
	for canvas: Variant in waiting:
		if is_instance_valid(canvas): canvas.queue_redraw()
