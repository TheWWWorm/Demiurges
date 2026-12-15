class_name ELAdventureMap
extends RefCounted
## Reads the XML scenario's terrain, placed objects, players and encounter data.
## The separate EBM file is not required by this reader.
var profile: ELProfile
var id := ""
var width := 0
var height := 0
var title := ""
var objective := ""
var terrain := PackedByteArray()
var roads := PackedByteArray()
var creeks := PackedByteArray()
var colorless := PackedByteArray()
## Optional corner heights in sixteenths of a world unit. Travel still uses
## the scenario's terrain and road bytes.
const RELIEF_UNIT := 1.0 / 16.0
var relief := PackedByteArray()
# Open water sits below the original shoreline. Bog and lava retain their
# authored grades. No changes to the saved terrain, relief or travel grid.
const WATER_LEVEL := -0.55

# The terrain descends to this depth before clipping at the waterline.
const WATER_BED := -1.04
var players: Array[Dictionary] = []
var objects: Array[Dictionary] = []
var castle_tiles: Array[Vector2i] = []
var income_approaches := {}
var mobs: Dictionary = {}
var document: Dictionary = {}
var error := ""

func _corner_height(index: int) -> float:
	if index < terrain.size() and (terrain[index] & ~ELTileSet.GREY) == ELTileSet.OPEN_WATER_KIND:
		return WATER_BED
	return 0.0 if relief.is_empty() else float(relief[index]) * RELIEF_UNIT

static func is_trail_cache(item: Dictionary) -> bool:
	return item.get("group") == "resource_cuts" and item.get("node", {}).get("attrs", {}).get("trail_cache", "") == "1"

## Fractional corner coordinates. The mesh splits cells from (+0,+0) to
## (+1,+1), so figures, ground clicks and the mesh sample the same plane.
func surface_height(at: Vector2) -> float:
	if (relief.is_empty() and terrain.is_empty()) or at.x < 0.0 or at.y < 0.0 or at.x > width or at.y > height: return 0.0
	var x := mini(floori(at.x), width - 1)
	var y := mini(floori(at.y), height - 1)
	var u := at.x - x
	var v := at.y - y
	var cell := y * (width + 1) + x
	var a := _corner_height(cell)
	if u == 0.0 and v == 0.0: return maxf(a, WATER_LEVEL)
	var c := _corner_height(cell + width + 2)
	if u >= v:
		var b := _corner_height(cell + 1)
		return maxf(WATER_LEVEL, a + (b - a) * u + (c - b) * v)
	var d := _corner_height(cell + width + 1)
	return maxf(WATER_LEVEL, a + (c - d) * u + (d - a) * v)

func surface_normal(at: Vector2, cell_size: float, radius := 0.75) -> Vector3:
	if relief.is_empty() and terrain.is_empty(): return Vector3.UP
	var dx := surface_height(at + Vector2(radius, 0)) - surface_height(at - Vector2(radius, 0))
	var dy := surface_height(at + Vector2(0, radius)) - surface_height(at - Vector2(0, radius))
	return Vector3(-dx, 2.0 * cell_size * radius, dy).normalized()

func load_map(data: ELProfile, map_id: String) -> bool:
	profile = data
	id = map_id
	error = ""
	relief.clear()
	players.clear()
	objects.clear()
	mobs.clear()
	# Ids with a folder (the second game's "Tutorial/Adventure/e2tutorial")
	# are relative to the installation; plain ids live in Maps/.
	var path := profile.file((id if id.contains("/") else "Maps/" + id) + ".map")
	if path.is_empty(): return _fail("Missing scenario: " + id)
	var bytes := FileAccess.get_file_as_bytes(path)
	# The map editor saves a custom scenario (.smp) under <new_scenario>, in
	# UTF-8 or the Windows-1251 of the originals.
	if ELCustomMaps.is_custom(id) and not ELLuaCompiler.valid_utf8(bytes): bytes = ELLuaCompiler.decode(bytes).to_utf8_buffer()
	document = ELXml.parse(bytes)
	if not document.get("tag") in ["scenario", "new_scenario"]: return _fail(String(document.get("error", "Invalid scenario document.")))
	title = profile.text(ELXml.value(document, "title", id))
	objective = profile.text(ELXml.value(document, "objective"))
	var map := ELXml.child(document, "map")
	var size: Dictionary = ELXml.child(map, "size").get("attrs", {})
	width = int(size.get("x", 0))
	height = int(size.get("y", 0))
	if width < 1 or height < 1 or width > 512 or height > 512: return _fail("Invalid map dimensions.")
	terrain = _grid(map, "tiles", width + 1, height + 1)
	roads = _grid(map, "roads", width, height)
	creeks = _grid(map, "creeks", width, height)
	colorless = _grid(map, "clrless", width, height, true)
	if not error.is_empty(): return false
	for player: Dictionary in ELXml.children(ELXml.child(document, "players"), "player"):
		players.append(player)
		for group: String in ["heroes", "buildings"]:
			for node: Dictionary in ELXml.child(player, group).get("children", []):
				_add_object(node, group, int(player.attrs.get("id", 0)))
	for group: String in ["mana_nodes", "mines", "resource_cuts", "laboratories", "factories", "artefacts", "global_spells", "forts", "terrain_objects", "np_heroes", "additional_buildings"]:
		for node: Dictionary in ELXml.child(document, group).get("children", []): _add_object(node, group)
	for node: Dictionary in ELXml.children(ELXml.child(document, "mdm_mobs"), "mdm_mob"):
		var key: String = node.attrs.get("Name", "")
		if not mobs.has(key): mobs[key] = {}
		mobs[key][int(node.attrs.get("DifLvl", 0))] = node
	return true

func _grid(map: Dictionary, name: String, columns: int, rows: int, optional := false) -> PackedByteArray:
	var result := PackedByteArray()
	var lines := ELXml.children(ELXml.child(map, name), "row")
	if optional and lines.is_empty():
		result.resize(columns * rows)
		return result
	# The originals call these XML elements rows, but serialize one X column
	# per element and Y values within it. Keep our runtime grids row-major.
	if lines.size() != columns:
		_fail("Wrong number of rows in " + name)
		return result
	result.resize(columns * rows)
	for x in columns:
		var line: Dictionary = lines[x]
		var text := String(line.text).strip_edges()
		if text.length() != rows * 2 or not text.is_valid_hex_number(false):
			_fail("Invalid hex tile row in " + name)
			return PackedByteArray()
		var values := text.hex_decode()
		for y in rows: result[y * columns + x] = values[y]
	return result

func _add_object(node: Dictionary, group: String, owner := 0) -> void:
	var place: Dictionary = ELXml.child(node, "place").get("attrs", {})
	if place.is_empty(): return
	objects.append({"group": group, "owner": owner, "node": node,
		"x": int(place.get("x", 0)), "y": int(place.get("y", 0)), "rotation": int(place.get("mr", 0)),
		"permanent_id": int(node.attrs.get("permanent_id", -1)),
		"id": int(node.attrs.get("id", -1)), "name": ELXml.value(node, "template", ELXml.value(node, "name", ELXml.value(node, "type", node.tag)))})

func index_first_guard_sites() -> void:
	castle_tiles.clear()
	income_approaches.clear()
	for item: Dictionary in objects:
		if not ELXml.child(item.node, "hidden").is_empty(): continue
		var at := Vector2i(item.x, item.y)
		if int(item.owner) > 0 and ELFirstScenario.is_castle(item):
			castle_tiles.append(at)
		if item.group in ["mines", "mana_nodes"]:
			for y in range(-5, 6):
				for x in range(-5, 6): income_approaches[at + Vector2i(x, y)] = true

func tile(x: int, y: int) -> int:
	return int(terrain[y * (width + 1) + x]) if x >= 0 and y >= 0 and x <= width and y <= height else -1

func _fail(message: String) -> bool:
	error = message
	return false
