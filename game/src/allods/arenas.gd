class_name ELAllodsArenas
extends RefCounted
## Battlefields taken from real places of Evil Islands: a round piece of one of
## its maps with the ground, the water and everything that stands there, read
## from the player's own maps/<zone>.mpr and .mob.
##
## The fight needs a level floor that is free of scenery, so the middle is
## flattened (LEVEL to SLOPE) and cleared of objects. All around, the land is
## the game's own out to EDGE, where a painted panorama closes it.
##
## An arena keeps the light, music and falling leaves of the original arena it
## stands in for (`like`). That one is shown instead when Evil Islands or its
## maps are not there, so a save or a replay always has a battlefield.
##
## PLACES: id -> {names [English, Russian], map, at [x, y] in metres, like, ...}
##   sky      [arena whose panorama is shown, its four panels; ~n is mirrored]
##   colour   how much of its colour the ground keeps
##   ground   the kind of ground the battle takes it for
##   glow     how bright its flames burn by day
##   light    [sun, all around] colours, where it is not lit like that arena
##   dark     the colour its stone is dimmed to: fighters stay bright on it
##   haze     the colour of the mist before the panorama
##   wall     [ground tile, height] of a hall's walls: steep land is faced with
##            the tile and ends at that height, with darkness on top
##   drop     names of models left out, and [x, y, metres] spots without any
##   add      things to dress it with: [a prop of the campaign map, x, z in
##            arena units, degrees, colour of a light in it]
##   strew    [a prop, how many, from, to units from the middle], anywhere
##   paint    [a tile of the ground as [sheet, number], x, z, half its length and
##            width, degrees]: a patch of another ground with a ragged edge
##   moon     the colour the open sky gives a night there
##   air      what moves in it: snow, leaves, fireflies, or [mist, colour]

const PLACES := {
	"Allods.Village": {"names": ["Gipath village", "Деревня на Гипате"], "map": "zone1", "at": [192.0, 122.0], "like": "Green.001", "sky": ["Blue.001", [0, 1, ~1, ~0]], "colour": 0.78, "haze": "a9b6c6", "moon": "48566f", "air": ["fireflies", "leaves"],
		"paint": [[[0, 1], 13.0, -10.5, 4.5, 2.0, -35], [[0, 1], -14.5, 8.0, 3.0, 1.8, 10]],
		"strew": [["bush", 10, 16, 40], ["mushroom_brown", 5, 14, 26], ["rock_low", 3, 17, 34], ["grass_tuft", 34, 14, 44], ["fern", 8, 15, 40], ["fir", 8, 44, 55]],
		"add": [["torch_pole", -13.4, -11.2, 40], ["torch_pole", 16.6, 1.4, 200], ["torch_pole", 6.8, 16.2, 100], ["basket_yellow", 13.6, -9.6, 0], ["kettle", -4.0, -16.4, 0], ["log", -8.0, -18.0, 70],
			["gipath_hut2", 11.5, -19.5, -20], ["well", -9.5, -13.5, 0], ["crate", 15.2, -8.0, 20], ["barrel", 16.2, -6.4, 0], ["barrel", 15.0, -5.4, 70], ["sack", 16.6, -8.6, 130],
			["campfire", -15.5, -5.5, 0], ["bench", -17.4, -4.0, 80], ["training_dummy", 17.4, 5.0, 200], ["training_dummy", 18.4, 8.6, 230], ["hide_rack", 3.0, 17.0, 180], ["barrow", -5.0, 15.6, 40], ["crate", -14.6, 9.0, 0], ["barrel", -15.6, 7.4, 0], ["signpost1", 10.4, 14.2, 200]]},
	"Allods.Ruins": {"names": ["Ruins of Gipath", "Руины на Гипате"], "map": "zone1", "at": [63.0, 139.0], "like": "Green.002", "sky": ["Blue.001", [0, 1, ~1, ~0]], "colour": 0.78, "haze": "a9b6c6", "moon": "4a5a7c", "air": ["fireflies", "leaves", ["mist", Color(0.69, 0.74, 0.76, 0.2)]],
		"paint": [[[0, 1], 6.0, -14.0, 6.5, 2.4, 20], [[0, 48], 14.5, 9.5, 4.0, 2.4, 70], [[0, 48], -14.0, -8.5, 4.0, 2.4, 40]],
		"strew": [["bush", 12, 16, 40], ["rock_low", 5, 16, 36], ["rock_split", 6, 15, 36], ["mushroom_blue", 7, 14, 28], ["grass_tuft", 44, 14, 46], ["fern", 18, 14, 42], ["joon_rubble", 3, 18, 34], ["flat_stone", 5, 15, 36], ["mushroom_brown", 6, 15, 30], ["stump", 3, 17, 34], ["fir", 10, 30, 54]],
		"add": [["joon_bird_idol", 8.8, -16.6, 335, "5a9aff"], ["joon_bird_idol", -8.4, -15.8, 25, "5a9aff"], ["campfire", 15.2, -3.0, 0], ["log", 18.4, -5.4, 60], ["sack", 13.9, -0.6, 0], ["crate", 15.6, 0.4, 25], ["joon_block", -9.0, 12.8, 30],
			["joon_colonnade_broken", 1.0, -17.5, 8], ["joon_rubble", -12.5, -13.5, 40], ["joon_column_broken", 16.6, 5.0, 0], ["joon_column", -16.0, 2.5, 0], ["joon_bird", 12.5, 14.0, 222], ["joon_column_broken", -6.0, 16.5, 60], ["joon_post", 4.5, 15.2, 20], ["fern", -14.4, -4.5, 50], ["fern", -13.0, 10.5, 90]]},
	"Allods.DeadCity": {"names": ["Dead City", "Мёртвый город"], "map": "zone9", "at": [297.0, 168.0], "like": "Black.002", "sky": ["Fort.001", [0, ~0, 0, ~0]], "colour": 0.7, "haze": "8d8d84", "moon": "5a6a72", "air": [["mist", Color(0.65, 0.67, 0.65, 0.26)]],
		"strew": [["rock_split", 5, 15, 34], ["bones", 3, 14, 26], ["dead_tree1", 16, 34, 55], ["dead_tree2", 16, 34, 55], ["gravestone1", 6, 22, 46], ["grave", 4, 22, 46], ["grass_tuft", 16, 14, 40]],
		"add": [["iron_torch", 1.5, -15.8, 0], ["gravestone2", 8.6, -14.8, -15], ["grave", 3.8, -15.6, 5], ["cow_skull", 12.8, -5.6, 40],
			["gravestone1", 6.0, -14.6, 10], ["grave", -14.8, -6.5, 80], ["gravestone2", -15.2, -3.2, 95], ["gravestone1", 15.4, 6.5, 260], ["dead_tree1", 17.5, -7.5, 0], ["dead_tree2", -15.5, 9.5, 0], ["ruin_wall", 4.5, 17.5, 175], ["bones", 15.0, -3.6, 0], ["iron_torch", -10.0, -13.6, 0], ["iron_torch", 11.0, -13.4, 0], ["iron_torch", 10.5, 13.8, 0], ["iron_torch", -10.5, 13.6, 0]]},
	"Allods.Ingos": {"names": ["Ingos settlement", "Посёлок на Ингосе"], "map": "zone11", "at": [289.0, 325.0], "like": "Blue.001", "sky": ["Blue.001", [0, 1, ~1, ~0]], "haze": "c3d2e2", "moon": "3a4866", "air": ["snow"],
		"strew": [["snow_fir", 30, 40, 56], ["snow_oak", 5, 40, 54]],
		"add": [["great_fire", 2.0, -16.6, 0], ["log", -2.6, -17.2, 70], ["torch_pole", 14.0, -8.0, 220], ["torch_pole", -14.6, -8.8, 30], ["torch_pole", 13.8, 9.0, 160], ["barrel", 13.2, -11.8, 40], ["crate", -12.4, -11.6, 20], ["barrel", -11.0, -12.6, 0], ["sack", 12.0, -12.6, 0], ["log_split", -9.0, 16.0, 15], ["barrow", 14.0, -4.6, 200],
			["snow_fir", -13.5, -15.0, 0], ["snow_fir", 18.5, -6.5, 60], ["wagon", 9.0, -15.5, 25], ["barrel", 15.0, 2.0, 0], ["crate", 15.4, 3.8, 15], ["crate", 14.8, 5.4, 60], ["ingos_awning", -2.0, 23.5, 180], ["snow_fir", 14.5, 14.0, 0], ["crate", -14.8, 4.0, 0], ["sack", -14.4, 5.6, 0], ["bonfire", -16.0, -4.0, 0]]},
	"Allods.Suslanger": {"names": ["Suslanger", "Суслангер"], "map": "zone17", "at": [214.0, 112.0], "like": "Red.001", "colour": 0.66, "haze": "c9a98c", "moon": "454a62",
		"paint": [[[0, 2], 9.0, -9.5, 6.0, 2.6, -30], [[0, 2], -8.5, 8.0, 5.0, 2.4, -20], [[0, 20], 5.0, 3.0, 4.5, 3.0, 10]],
		"strew": [["dry_bush", 22, 14, 46], ["palm", 7, 34, 54], ["cactus", 8, 24, 54]],
		"drop": [[250.3, 128.3, 2.5]], "add": [["fire_pot", -10.0, -14.0, 0], ["fire_pot", 12.6, -10.6, 0], ["fire_pot", 14.4, 5.6, 0], ["fire_pot", -13.6, 5.6, 0], ["khad_chest", 10.4, -14.4, 200], ["jug1", 13.0, -7.6, 0], ["jug2", 13.8, -6.6, 0], ["basket_red", -13.0, -9.4, 0], ["basket_yellow", -13.4, -7.8, 0], ["bones", -15.6, 0.4, 60],
			["palm", -13.0, -13.5, 0], ["palm_low", -15.0, -11.0, 80], ["khad_jug", 7.0, -14.6, 0], ["khad_jug", 8.2, -15.0, 50], ["khad_well", 14.5, -12.0, 30], ["khad_warrior", 17.0, 3.5, 270], ["cactus", -17.0, 3.0, 0], ["khad_awning", 2.0, 19.0, 180], ["dry_bush", 14.6, 8.0, 0], ["khad_pillar_broken", -14.5, 9.5, 0]]},
	"Allods.Mountains": {"names": ["Mountain pass", "Горный перевал"], "map": "zone6", "at": [48.0, 305.0], "like": "Blue.002", "sky": ["Blue.001", [0, 1, ~1, ~0]], "ground": "grass", "colour": 0.85, "haze": "a9b6c6", "moon": "53617f", "air": ["fireflies"],
		"paint": [[[0, 38], 1.0, 0.5, 9.0, 5.0, 25], [[0, 38], 12.5, -7.0, 8.0, 2.4, -32], [[0, 38], -11.5, 6.5, 8.0, 2.2, -28], [[0, 4], 11.0, 7.5, 7.0, 4.6, 40], [[0, 2], 11.5, 8.0, 3.8, 2.0, 40], [[0, 4], -5.0, 10.5, 7.0, 3.8, 10], [[0, 2], -5.5, 11.5, 3.6, 1.6, 10], [[0, 4], 17.0, 2.0, 5.0, 3.4, 80], [[0, 2], -7.5, -9.5, 3.2, 1.6, -10], [[0, 10], 3.0, -14.5, 7.0, 3.0, 0]],
		"strew": [["fir", 14, 30, 54], ["fir_big", 8, 36, 54], ["grass_tuft", 44, 13.6, 34], ["fern", 10, 15, 36], ["bush", 9, 17, 36], ["stump", 4, 18, 34], ["rock_low", 7, 16, 40], ["rock_split", 9, 15, 40], ["boulder", 3, 22, 40], ["mushroom_brown", 7, 14, 26], ["mushroom_red", 4, 15, 28]],
		"add": [["great_fire", 1.0, -17.0, 0], ["log", -4.6, -17.6, 70], ["log", 6.0, -20.4, 160], ["witch_kettle", 5.2, -16.4, 0], ["war_drum", 7.8, -15.6, 200],
			["goblin_house", 13.0, -21.5, 215], ["tipi", -9.5, -20.0, 30], ["tipi", 21.0, -13.5, 250], ["ogre_chest", 11.2, -15.4, 205], ["crate", 13.4, -13.8, 15], ["barrel", 15.4, -12.4, 0], ["crate", 15.0, -15.0, 40], ["sack", 12.4, -12.6, 0],
			["goblin_totem", 15.4, -6.0, 250], ["torch_pole", 17.2, -2.2, 200], ["ogre_skull_pole", 16.0, 3.6, 260], ["bones", 13.9, 6.4, 0], ["bones", 15.2, 7.6, 120], ["cow_skull", 14.4, 5.2, 40], ["ogre_bone", 13.6, 8.8, 0],
			["wagon", -15.0, -10.0, 35], ["wheel", -13.0, -7.4, 0], ["barrel", -12.0, -9.6, 80], ["sack", -13.4, -6.2, 0], ["goblin_totem", -15.8, -2.6, 90], ["torch_pole", -16.4, 0.6, 20], ["ogre_bone", -14.6, 5.5, 0],
			["bonfire", 5.0, 17.6, 0], ["log", 9.6, 17.0, 60], ["tipi", 7.0, 22.5, 180], ["hide_rack", -1.6, 18.4, 170], ["fir", -13.0, 12.5, 0], ["fir_big", -17.0, 10.5, 40], ["rock_split", -9.6, 14.2, 30], ["rock_low", -7.8, 15.0, 80], ["rock_split", 18.6, 9.4, 0]]},
	"AllodsCave.Hall": {"names": ["Hall of the Curse", "Зал Проклятия"], "map": "zone20", "at": [82.0, 113.0], "like": "Dungeon.001", "glow": 5.0, "dark": "b4bac2", "light": [[190, 192, 204], [146, 152, 166]], "wall": [8, 4.6],
		"add": [["joon_torch", -11.5, -13.5, 0], ["joon_torch", 11.5, -13.5, 0], ["joon_torch", -11.5, 13.5, 0], ["joon_torch", 11.5, 13.5, 0], ["joon_bird_idol", 17.0, 0.0, 270, "5a9aff"], ["joon_bird_idol", -17.0, 0.0, 90, "5a9aff"]]},
}

## Things of the game the campaign's maps have no use for, as [figure, skin,
## parts, {shape, rest, flames: where it burns, in its own metres, reach: how
## far that shines}].
const THINGS_HERE := {
	"rock_low": ["nast17", "stone02", "", {}],
	"rock_split": ["nast19", "stone02", "", {}],
	"boulder": ["nast7", "stone02", "", {"shape": Vector3(0.5, 0.5, 0.0)}],
	"bush": ["naflbu6", "tree02", "", {}],
	"torch_pole": ["stto6", "torchbase00", "", {"shape": Vector3(0.5, 1.0, 1.0), "flames": [Vector3(0.8, 0.08, 2.15)], "reach": 10.0}],
	"great_fire": ["stto5", "campfire00", "", {"shape": Vector3(0.5, 0.5, 1.0), "flames": [Vector3(0.0, 0.0, 0.3), Vector3(0.28, 0.12, 0.2), Vector3(-0.24, 0.2, 0.2)], "reach": 13.0}],
	"fire_pot": ["stst127", "potfire00", "", {"flames": [Vector3(0.0, 0.0, 0.3), Vector3(0.3, 0.2, 0.25), Vector3(-0.3, 0.1, 0.25)], "reach": 12.0}],
}

## Units per metre: a hut stands to a hero as it does in Evil Islands.
const SCALE := 1.36
## Quads of the map read, along each side.
const SIDE := 88
const EDGE := 58.0
const LEVEL := 13.0
const SLOPE := 21.0
## Nothing taller than KNEE stands nearer than TALL, so that the usual camera,
## which stands about there, has the houses behind it, not before it.
const LOW := 13.4
const TALL := 14.5
const KNEE := 1.7
## Beyond this no camera of a battle comes: things there are drawn in bulk.
const FAR := 41.0
const SECTOR := 32
const VERTS := 33
const TILES := 16
const DRY := 0xFFFF
const HEADER := 0xCE4AF672
const PIECE := 0xCF4BF774


## Everything of a map within a square of quads: heights, ground tiles, water.
class Land:
	var error := ""
	var prefix := ""
	var altitude := 0.0
	var sectors := Vector2i.ZERO
	var sheets := 0
	var sheet_size := 512
	var tile := 64
	var liquids: Array[Dictionary] = []
	## First quad and the number of quads a side.
	var from := Vector2i.ZERO
	var side := 0
	var heights := PackedFloat32Array()
	var shift := PackedVector2Array()
	var levels := PackedFloat32Array()
	## A tile covers two by two quads.
	var tiles := PackedInt32Array()
	var wet := PackedInt32Array()
	var wet_tiles := PackedInt32Array()

	func at(x: int, y: int) -> int: return y * (side + 1) + x

	func height(x: float, y: float) -> float:
		var column := clampf(x - from.x, 0.0, side - 0.001)
		var row := clampf(y - from.y, 0.0, side - 0.001)
		var i := at(int(column), int(row))
		return lerpf(lerpf(heights[i], heights[i + 1], fposmod(column, 1.0)),
			lerpf(heights[i + side + 1], heights[i + side + 2], fposmod(column, 1.0)), fposmod(row, 1.0))


static func read_land(archive: ELArchive, middle: Vector2, side: int) -> Land:
	var land := Land.new()
	var headers := archive.entries.keys().filter(func(name: String) -> bool: return name.ends_with(".mp"))
	if headers.is_empty():
		land.error = "No map header"
		return land
	land.prefix = str(headers[0]).get_basename()
	var head := archive.read(headers[0])
	if head.size() < 38 or head.decode_u32(0) != HEADER:
		land.error = "Unknown map header"
		return land
	land.altitude = head.decode_float(4)
	land.sectors = Vector2i(head.decode_u32(8), head.decode_u32(12))
	land.sheets = head.decode_u32(16)
	land.sheet_size = head.decode_u32(20)
	land.tile = head.decode_u32(28)
	for i in head.decode_u16(32):
		var at := 38 + i * 44
		if at + 44 > head.size(): break
		land.liquids.append({"color": Color(head.decode_float(at + 4), head.decode_float(at + 8), head.decode_float(at + 12), head.decode_float(at + 16)),
			"glow": head.decode_float(at + 20)})
	land.side = side
	var most := land.sectors * SECTOR - Vector2i.ONE * side
	land.from = Vector2i((middle * 0.5 - Vector2.ONE * side * 0.25).round()) * 2
	land.from = land.from.clamp(Vector2i.ZERO, most.max(Vector2i.ZERO))
	var points := (side + 1) * (side + 1)
	land.heights.resize(points)
	land.shift.resize(points)
	land.levels.resize(points)
	land.levels.fill(-INF)
	var rows := side / 2
	for list: PackedInt32Array in [land.tiles, land.wet, land.wet_tiles]: list.resize(rows * rows)
	land.wet.fill(DRY)
	var low := land.from / SECTOR
	var high := (land.from + Vector2i.ONE * side) / SECTOR
	for sy in range(low.y, mini(high.y, land.sectors.y - 1) + 1):
		for sx in range(low.x, mini(high.x, land.sectors.x - 1) + 1):
			var bytes := archive.read("%s%03d%03d.sec" % [land.prefix, sx, sy])
			if bytes.size() < 5 + VERTS * VERTS * 8 + 512 or bytes.decode_u32(0) != PIECE:
				land.error = "Missing map sector"
				return land
			_sector(land, bytes, Vector2i(sx, sy))
	return land


static func _sector(land: Land, bytes: PackedByteArray, sector: Vector2i) -> void:
	var liquid := bytes[4] != 0
	var block := VERTS * VERTS * 8
	var scale := land.altitude / 65535.0
	for row in VERTS:
		var y := sector.y * SECTOR + row - land.from.y
		if y < 0 or y > land.side: continue
		for column in VERTS:
			var x := sector.x * SECTOR + column - land.from.x
			if x < 0 or x > land.side: continue
			var at := 5 + (row * VERTS + column) * 8
			var i := land.at(x, y)
			land.shift[i] = Vector2(bytes.decode_s8(at), bytes.decode_s8(at + 1)) / 252.0
			land.heights[i] = bytes.decode_u16(at + 2) * scale
			if liquid: land.levels[i] = bytes.decode_u16(at + block + 2) * scale
	var pictures := 5 + block * (2 if liquid else 1)
	for row in TILES:
		var y := sector.y * TILES + row - land.from.y / 2
		if y < 0 or y >= land.side / 2: continue
		for column in TILES:
			var x := sector.x * TILES + column - land.from.x / 2
			if x < 0 or x >= land.side / 2: continue
			var at := pictures + (row * TILES + column) * 2
			var i := y * (land.side / 2) + x
			land.tiles[i] = bytes.decode_u16(at)
			if not liquid: continue
			land.wet_tiles[i] = bytes.decode_u16(at + 512)
			land.wet[i] = bytes.decode_u16(at + 1024)


## The placed things of a .mob file: a tree of (kind, length, body) records.
const GROUPS := [0xA000, 0xB000, 0xAA01]
const THINGS := {0xB001: "thing", 0xBBAC0000: "lever", 0xBBBF0000: "torch"}

static func read_things(bytes: PackedByteArray) -> Array[Dictionary]:
	var things: Array[Dictionary] = []
	_walk(bytes, 0, bytes.size(), things, {})
	return things


static func _walk(bytes: PackedByteArray, start: int, end: int, things: Array[Dictionary], into: Dictionary) -> void:
	var at := start
	while at + 8 <= end:
		var kind := bytes.decode_u32(at)
		var size := bytes.decode_u32(at + 4)
		if size < 8 or at + size > end: return
		var body := at + 8
		if kind in GROUPS: _walk(bytes, body, at + size, things, into)
		elif THINGS.has(kind):
			var thing := {"kind": THINGS[kind], "model": "", "skin": "", "at": Vector3.ZERO, "turn": Quaternion.IDENTITY, "shape": Vector3.ZERO, "parts": PackedStringArray()}
			_walk(bytes, body, at + size, things, thing)
			things.append(thing)
		elif not into.is_empty():
			match kind:
				0xB006: into.model = _word(bytes, body, size - 8)
				0xB007: into.skin = _word(bytes, body, size - 8)
				0xB009: into.at = _point(bytes, body)
				0xB00A: into.turn = ELFigure.quaternion(bytes, body)
				0xB00C: into.shape = _point(bytes, body)
				0xB00D:
					var next := body + 4
					for i in bytes.decode_u32(body):
						var length := bytes.decode_u32(next + 4)
						into.parts.append(_word(bytes, next + 8, length - 8))
						next += length
				0xBBBF0001: into.fire = bytes.decode_float(body)
				0xBBBF0002: into.flame = _point(bytes, body)
		at += size


static func _word(bytes: PackedByteArray, at: int, size: int) -> String:
	return bytes.slice(at, at + size).get_string_from_ascii().to_lower()


static func _point(bytes: PackedByteArray, at: int) -> Vector3:
	return Vector3(bytes.decode_float(at), bytes.decode_float(at + 4), bytes.decode_float(at + 8))


## The ground as one picture: every tile at its own size, turned as the map
## says, without the rim the sheets keep around each. One picture has no seams
## between tiles in its smaller copies.
static func paint(land: Land, sheets: Array[Image], tiles: PackedInt32Array, only := PackedInt32Array()) -> Image:
	var rows := land.side / 2
	var rim := land.tile / 8
	var inner := land.tile - rim * 2
	var picture := Image.create_empty(rows * inner, rows * inner, false, Image.FORMAT_RGBA8)
	var turned := {}
	var across := land.sheet_size / land.tile
	for row in rows:
		for column in rows:
			var i := row * rows + column
			if not only.is_empty() and only[i] == DRY: continue
			var code := tiles[i]
			var sheet := (code >> 6) & 255
			if sheet >= sheets.size() or sheets[sheet] == null: continue
			var key := code & 0xFFFF
			if not turned.has(key):
				var number := code & 63
				# Sheets count their rows from the bottom, and so do maps.
				var corner := Vector2i(number % across, across - 1 - number / across) * land.tile + Vector2i.ONE * rim
				var piece := sheets[sheet].get_region(Rect2i(corner, Vector2i.ONE * inner))
				for turn in (code >> 14) & 3: piece.rotate_90(CLOCKWISE)
				turned[key] = piece
			picture.blit_rect(turned[key], Rect2i(0, 0, inner, inner), Vector2i(column, rows - 1 - row) * inner)
	return picture


static func sheets_of(land: Land, textures: ELArchive) -> Array[Image]:
	var sheets: Array[Image] = []
	for i in land.sheets:
		var bytes := textures.read("%s%03d.mmp" % [land.prefix, i])
		var image := ELAllodsModels.picture(bytes) if not bytes.is_empty() else null
		if image != null:
			image = ELTexture.readable(image)
			image.clear_mipmaps()
			if image.get_width() != land.sheet_size: image.resize(land.sheet_size, land.sheet_size, Image.INTERPOLATE_LANCZOS)
		sheets.append(image)
	return sheets


# -- The arena ----------------------------------------------------------------

## The definition of a place in the manner of the original table.
static func definition(profile: ELProfile, id: String) -> Dictionary:
	var place: Dictionary = PLACES[id]
	var row: Dictionary = profile.table("CombatSceneDB").get(place.like, {})
	if row.is_empty(): return {}
	row = row.duplicate()
	for key: String in ["Objects", "Textures", "PosRot", "ObjectTypes", "Particles", "ParticlesCP", "ParticlesObjectLinks", "ParticlesRandomPlayTime", "ParticlesSnd"]: row[key] = []
	row.Radius = EDGE
	row.LampGain = place.get("glow", 0.0)
	row.TerrainType = place.get("ground", row.TerrainType)
	row.Sky = place.like
	row.Haze = place.get("haze", "")
	if place.has("light"):
		row.SunColor = place.light[0]
		row.AmbColor = place.light[1]
	if place.has("sky"):
		var sky: Dictionary = profile.table("CombatSceneDB").get(place.sky[0], {})
		if not sky.is_empty():
			for key: String in ["Background", "BackGroundLayer", "BackGroundOverlay", "RotSpeed1", "RotSpeed2"]: row[key] = sky.get(key, "")
			row.Sky = place.sky[0]
			row.Panels = place.sky[1]
	for one: Variant in place.get("air", []):
		if one is String and WEATHER.has(one):
			for i in WEATHER[one].size():
				row.Particles.append("CombatArenas/%s.pfx" % WEATHER[one][i])
				row.ParticlesCP.append_array([0.0, 0.0, 0.0])
				row.ParticlesObjectLinks.append(-1)
				row.ParticlesRandomPlayTime.append([20.0, 50.0, 90.0][i] if one == "leaves" else 0.0)
				row.ParticlesSnd.append(["ambient/wind/300f.wav", "ambient/wind/200f.wav", "ambient/wind/140f.wav"][i] if one == "leaves" else "")
	return row


## The original arenas' own weather, which a place may share.
const WEATHER := {"snow": ["BlueSnow"], "leaves": ["GreenFall00", "GreenFall01", "GreenFall02"]}


static func stand_in(id: String) -> String:
	return PLACES[id].like if PLACES.has(id) else id


## Whether a battle may be fought in `id`. A place counts without its game too:
## a save or a replay then shows the arena it stands in for.
static func known(profile: ELProfile, id: Variant) -> bool:
	return profile.table("CombatSceneDB").has(id) or PLACES.has(id)


## The places this player can fight in: those whose maps are there.
static func offered(profile: ELProfile) -> Array[String]:
	var result: Array[String] = []
	if not profile is ELAllodsProfile and not ELAllodsProfile.active(profile): return result
	var key := [profile.get_instance_id(), ELAllodsProfile.settings()]
	if _offer.get("key") == key and Time.get_ticks_msec() - int(_offer.at) < 5000: return _offer.places.duplicate()
	var maps := _folder(profile)
	for id: String in PLACES:
		if maps.has(PLACES[id].map + ".mpr"): result.append(id)
	_offer = {"key": key, "at": Time.get_ticks_msec(), "places": result.duplicate()}
	return result

static var _offer := {}


## Whether an import of the game keeps this file for the arenas.
static func reads(name: String) -> bool:
	return name.get_base_dir() == "maps" and name.get_extension() in ["mpr", "mob"] and PLACES.values().any(func(place: Dictionary) -> bool: return place.map == name.get_file().get_basename())


static var _maps := {}

## The game's maps by file name. A copy imported before the arenas has none;
## another copy on this computer may.
static func _folder(profile: ELProfile) -> Dictionary:
	var home := str((profile as ELAllodsProfile).packs.EI.root) if profile is ELAllodsProfile else ELAllodsProfile.folder_for(ELAllodsProfile.paths(profile).EI)
	if not _maps.has(home) or (_maps[home].is_empty() and Time.get_ticks_msec() - _looked > 5000):
		_looked = Time.get_ticks_msec()
		var found := _files(home)
		if found.is_empty():
			for path in ELAllodsGameFiles._candidates(profile, "EI"):
				if ELAllodsGameFiles.kind(path) == "EI": found = _files(ELAllodsProfile.folder_for(path))
				if not found.is_empty(): break
		_maps[home] = found
	return _maps[home]

static var _looked := 0

static func _files(folder: String) -> Dictionary:
	var result := {}
	if folder.is_empty(): return result
	for place: String in [folder.get_base_dir(), folder]:
		var name := ELContentLibrary._child(place, "maps")
		if name.is_empty(): continue
		for file in DirAccess.get_files_at(place.path_join(name)):
			if reads("maps/" + file.to_lower()): result[file.to_lower()] = place.path_join(name).path_join(file)
	return result


## Where a battle of the campaign is fought: the place its map shows there, in
## tiles [left, bottom, right, top], else the one of the land's kind. The
## arenas of the story's own places stay.
const LANDS := {"Green": "Allods.Ruins", "Black": "Allods.DeadCity", "Blue": "Allods.Ingos", "Red": "Allods.Suslanger"}
const SPOTS := {
	"al1_uninvited": [[56, 3, 63, 11, "Allods.DeadCity"], [48, 14, 80, 80, "Allods.Village"], [26, 3, 45, 14, "Allods.Mountains"], [17, 42, 27, 52, "Allods.Mountains"]],
	"al2_flags": [[31, 39, 65, 61, "Allods.Village"], [9, 2, 29, 18, "Allods.DeadCity"], [30, 2, 64, 22, "Allods.Mountains"]],
	"al3_answer": [[17, 3, 47, 38, "AllodsCave.Hall"]],
	"al4_lock": [[26, 2, 36, 11, "Allods.Mountains"]],
}

static func on_map(profile: ELProfile, map: String, at: Vector2i, arena: String) -> String:
	var land := arena.get_slice(".", 0)
	if not LANDS.has(land) and land != "Dungeon": return arena
	var place := str(LANDS.get(land, arena))
	for spot: Array in SPOTS.get(map, []):
		if Rect2i(spot[0], spot[1], spot[2] - spot[0], spot[3] - spot[1]).has_point(at):
			place = spot[4]
			break
	return place if place in offered(profile) else arena


static func title(id: String) -> String:
	return PLACES[id].names[1 if TranslationServer.get_locale().begins_with("ru") else 0]


## Meta of a thing that may stand before the camera: its middle and its
## half width on the ground, and its height.
const STANDS := &"stands"
## Statues without a back, made to lean on a rock: they show from the front
## only, for the walls here end lower than the rock did.
const SHELL := &"shell"
const SHELLS := ["stst123"]
## The part of the field a view must keep free.
const FIELD := 10.5

## Whether a thing stands within the view from a camera to the field, higher
## than the line of sight there. `eye` is in arena space.
static func obscures(model: ELModel, eye: Vector3) -> bool:
	if model.has_meta(SHELL) and (model.transform.affine_inverse() * eye).normalized().z > -0.05: return true
	var stands: Vector4 = model.get_meta(STANDS)
	var view := Vector2(eye.x, eye.z)
	var far := view.length()
	var ahead := view / maxf(far, 0.001)
	var at := Vector2(stands.x, stands.y)
	var out := at.dot(ahead)
	if out + stands.z < FIELD * 0.5 or out - stands.z > far or far <= FIELD: return false
	# The view narrows from the field's width to a point at the camera.
	var nearest := clampf(out - stands.z, FIELD, far)
	var share := (nearest - FIELD) / (far - FIELD)
	if absf(at.dot(ahead.orthogonal())) - stands.z > FIELD * (1.0 - share) + 0.5: return false
	return stands.w > lerpf(0.0, eye.y, share) - 0.3


var _stage: ELArena
var _place: Dictionary
## What stands in the arena: {thing, where, figure, node} each, for checks.
var standing: Array[Dictionary] = []
var _land: Land
var _middle := Vector2.ZERO
var _turn := Basis.IDENTITY
var _base := 0.0
var _heights := PackedFloat32Array()
var _skins := {}
var _figures := {}


## Fills an arena made for a place. False (with nothing added) when the
## player's files lack it.
func build(stage: ELArena, id: String) -> bool:
	_stage = stage
	_place = PLACES[id]
	var profile := ELAllodsProfile.for_duels(stage._profile)
	var row := definition(stage._profile, id)
	if profile == null or row.is_empty(): return false
	var pack: Dictionary = profile.packs.EI
	var maps := _folder(profile)
	var archive := ELArchive.open(maps.get(_place.map + ".mpr", ""))
	if archive == null or not archive.error.is_empty(): return false
	_middle = Vector2(_place.at[0], _place.at[1])
	_land = read_land(archive, _middle, SIDE)
	if not _land.error.is_empty(): return false
	stage.definition = row
	stage.edge_fade = Vector2(EDGE * 0.6, EDGE)
	var things := read_things(FileAccess.get_file_as_bytes(maps.get(_place.map + ".mob", "")))
	_turn = Basis(Vector3.UP, deg_to_rad(float(_place.get("turn", 0.0))))
	_level()
	var sheets := sheets_of(_land, pack.textures)
	for sheet: Image in sheets:
		if sheet != null and _place.has("colour"): sheet.adjust_bcs(1.0, 1.0, _place.colour)
	_ground(sheets)
	_water(sheets)
	_scenery(things, pack)
	_air()
	return true


## What is in the air: the original arenas' fireflies and low mist, and the
## light a night sky gives an open place, so that its ground is never mud.
func _air() -> void:
	for one: Variant in _place.get("air", []):
		if one is Array:
			_stage._ground_fog = ELArena.GroundFog.new()
			_stage._ground_fog.name = "GroundFog"
			_stage._ground_fog.build(one[1], 0.0)
			_stage.add_child(_stage._ground_fog)
		elif one == "fireflies":
			_stage._fireflies = ELArena.Night.fireflies(_stage)
			_stage.add_child(_stage._fireflies)
	if _place.has("moon"):
		var sky := _lamp(Vector3(0, 26, 0), Color(_place.moon), 90.0)
		sky.name = "NightSky"
		sky.omni_attenuation = 0.0
		sky.light_specular = 0.0


## The props a place is dressed with, as things of its map. They stand in arena
## units and have the names and the looks of the campaign map's props.
func _added() -> Array[Dictionary]:
	var things: Array[Dictionary] = []
	var entries: Array = _place.get("add", []).duplicate()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(_place.map) + int(_place.at[0])
	for some: Array in _place.get("strew", []):
		for i in some[1]:
			var spot := Vector2.from_angle(dice.randf() * TAU) * sqrt(lerpf(some[2] * some[2], some[3] * some[3], dice.randf()))
			entries.append([some[0], spot.x, spot.y, dice.randi() % 360, "", true])
	for entry: Array in entries:
		var here: bool = THINGS_HERE.has(entry[0])
		var prop: Array = THINGS_HERE[entry[0]] if here else ELAllodsCampaignScenery.PROPS[entry[0]]
		var at := _turn.inverse() * Vector3(entry[1], 0, entry[2]) / SCALE
		var thing := {"kind": "prop", "model": prop[0], "skin": prop[1], "parts": PackedStringArray(str(prop[2]).split(" ", false)), "shape": Vector3.ONE * 0.5,
			"at": Vector3(_middle.x + at.x, _middle.y - at.z, 0.0), "turn": Quaternion(_turn.inverse() * Basis(Vector3.UP, deg_to_rad(entry[3])))}
		var about: Dictionary = prop[3] if here else prop[5]
		thing.shape = about.get("shape", thing.shape)
		if entry.size() > 4 and not str(entry[4]).is_empty(): thing.shine = Color(entry[4])
		thing.strewn = entry.size() > 5
		thing.rest = about.get("rest", false)
		thing.lay = about.get("lay", false)
		if about.has("fire"): thing.flame = Vector3(0, 0, float(about.fire[1]) / float(about.get("scale", 1.0)))
		if about.has("flames"):
			thing.flame = about.flames[0]
			thing.flames = about.flames
			thing.reach = about.reach
		things.append(thing)
	return things


## Fires nearer to each other than this have one lamp.
const SHARED := 9.0

## Looping flames and their light, both the battle's own. They go out of sight
## with the thing they burn on.
func _fire(where: Transform3D, thing: Dictionary, on: ELModel) -> void:
	var link := -1 if on == null else _stage._scenery.size()
	if on != null: _stage._scenery[link] = on
	# A map gives the place of a flame along its own axes, not the thing's.
	if thing.kind == "torch": where = Transform3D(_turn, where.origin)
	var middle := where * (ELFigure.vector(thing.flame) * SCALE)
	for flame: Vector3 in thing.get("flames", [thing.flame]):
		var at := where * (ELFigure.vector(flame) * SCALE)
		_stage.definition.ParticlesObjectLinks.append(link)
		_stage.definition.Particles.append("CombatArenas/DungeonFire%d.pfx" % (1 + _stage.definition.Particles.size() % 3))
		_stage.definition.ParticlesCP.append_array([at.x, -at.z, at.y])
	if _place.has("glow"):
		_lamp(middle + Vector3.UP * 1.6, Color("ffa050"), 15.0)
		return
	middle += Vector3.UP * 0.6
	# Neighbouring fires share a lamp, so that lamps are left for the spells.
	for lamp in _stage._window_lamps:
		var apart := lamp.position.distance_to(middle)
		if apart > SHARED: continue
		lamp.position = (lamp.position + middle) * 0.5
		lamp.omni_range = minf(lamp.omni_range + apart * 0.25, 13.0)
		return
	# Brighter than white light: a fire is what a night is seen by.
	_lamp(middle, Color("ffa050") * 1.35, thing.get("reach", 10.0))


## A light of the night (of the whole day in a place with a glow).
func _lamp(at: Vector3, colour: Color, reach := 0.0) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = colour
	lamp.light_energy = 0.0
	lamp.omni_range = reach if reach > 0.0 else 15.0 if _place.has("glow") else 9.0
	lamp.omni_attenuation = 1.25
	lamp.visible = false
	lamp.position = at
	_stage.add_child(lamp)
	_stage._window_lamps.append(lamp)
	return lamp


func _spot(x: float, y: float) -> Vector2:
	var at := _turn * Vector3(x - _middle.x, 0, _middle.y - y) * SCALE
	return Vector2(at.x, at.z)


## The land's heights in arena units: level where the fight is, its own around
## it, but never so high on the way out that it stands before the camera.
func _level() -> void:
	var sum := 0.0
	var count := 0
	for y in SIDE + 1:
		for x in SIDE + 1:
			if _spot(x + _land.from.x, y + _land.from.y).length() > LEVEL: continue
			sum += _land.heights[_land.at(x, y)]
			count += 1
	_base = float(_place.get("floor", sum / maxf(count, 1)))
	_heights.resize(_land.heights.size())
	var walls := float(_place.get("wall", [0, 0.0])[1])
	for y in SIDE + 1:
		for x in SIDE + 1:
			var i := _land.at(x, y)
			var out := _spot(x + _land.from.x, y + _land.from.y).length()
			var high := (_land.heights[i] - _base) * SCALE
			var most := maxf(out - LEVEL, 0.0) * 0.27 + maxf(out - 44.0, 0.0) * 1.5
			if walls > 0.0:
				_heights[i] = minf(high, walls) * smoothstep(LEVEL, LEVEL + 1.5, out)
				continue
			if high > most * 0.6: high = most * 0.6 + (high - most * 0.6) / (1.0 + (high - most * 0.6) / maxf(most * 0.4, 0.001))
			_heights[i] = high * smoothstep(LEVEL, SLOPE, out)


## What the things of the map stand on. The walls of a hall are cut off, but
## what leans on them keeps its height.
func _floor(x: float, y: float) -> float:
	return (_between(_land.heights, x, y) - _base) * SCALE if _place.has("wall") else _between(_heights, x, y)


func _height(x: float, y: float) -> float:
	return _between(_heights, x, y)


func _between(heights: PackedFloat32Array, x: float, y: float) -> float:
	var column := clampf(x - _land.from.x, 0.0, SIDE - 0.001)
	var row := clampf(y - _land.from.y, 0.0, SIDE - 0.001)
	var i := _land.at(int(column), int(row))
	return lerpf(lerpf(heights[i], heights[i + 1], fposmod(column, 1.0)),
		lerpf(heights[i + SIDE + 1], heights[i + SIDE + 2], fposmod(column, 1.0)), fposmod(row, 1.0))


func _material(texture: Texture2D, shader: Shader = ELArena.LIT_SHADER, tint := Color.WHITE) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("albedo_texture", texture)
	material.set_shader_parameter("albedo_tint", tint * Color(_place.get("dark", "ffffff")))
	if shader != ELArena.LIT_BLEND_SHADER: material.set_shader_parameter("alpha_cutoff", 0.5)
	_stage._lit_materials.append(material)
	return material


static func _arrays(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


static func _mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("source_arrays", arrays)
	return mesh


func _model(label: String) -> ELModel:
	var model := ELModel.new()
	model.name = label
	_stage.add_child(model, true)
	_stage.objects_loaded += 1
	return model


func _part(model: ELModel, name: String, mesh: Mesh, material: Material, albedo: Texture2D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = name
	part.mesh = mesh
	part.material_override = material
	part.set_meta("albedo", albedo)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(part)
	model.parts[name] = part
	return part


## Meshes of the land.
const PIECES := 44

func _ground(sheets: Array[Image]) -> void:
	var picture := paint(_land, sheets, _land.tiles)
	_patches(picture, sheets)
	picture.generate_mipmaps()
	var texture := ImageTexture.create_from_image(picture)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for y in SIDE + 1:
		for x in SIDE + 1:
			var i := _land.at(x, y)
			var at := _spot(x + _land.from.x + _land.shift[i].x, y + _land.from.y + _land.shift[i].y)
			vertices.append(Vector3(at.x, _heights[i], at.y))
			var slope := Vector3(_heights[_land.at(maxi(x - 1, 0), y)] - _heights[_land.at(mini(x + 1, SIDE), y)], 2.0 * SCALE,
				_heights[_land.at(x, mini(y + 1, SIDE))] - _heights[_land.at(x, maxi(y - 1, 0))])
			normals.append(_turn * slope.normalized())
			uvs.append(Vector2(x, SIDE - y) / SIDE)
	# The Compatibility renderer lights a mesh with eight lamps and leaves the
	# others out, which shows as a straight edge in the light. Spells need up to
	# five of them, so the land is in many pieces: squares of nine units, and a
	# ring of eight pieces around them.
	var pieces: Array[PackedInt32Array] = []
	pieces.resize(PIECES + 1)
	var wall: Array = _place.get("wall", [])
	var faces: Array[PackedInt32Array] = []
	faces.resize(PIECES)
	for y in SIDE:
		for x in SIDE:
			var a := _land.at(x, y)
			var middle := (vertices[a] + vertices[a + SIDE + 2]) * 0.5
			var out := Vector2(middle.x, middle.z).length()
			if out > EDGE + 2.0: continue
			var piece := int((middle.x + 27.0) / 9.0) + int((middle.z + 27.0) / 9.0) * 6 if maxf(absf(middle.x), absf(middle.z)) < 27.0 else 36 + int(fposmod(atan2(middle.z, middle.x) / TAU, 1.0) * 8.0) % 8
			if wall.is_empty():
				pieces[piece].append_array([a, a + SIDE + 1, a + 1, a + 1, a + SIDE + 1, a + SIDE + 2])
				continue
			for corners: Array in [[a, a + SIDE + 1, a + 1], [a + 1, a + SIDE + 1, a + SIDE + 2]]:
				var normal := _normal(vertices, corners)
				var high := (vertices[corners[0]].y + vertices[corners[1]].y + vertices[corners[2]].y) / 3.0
				if normal.y < 0.62: faces[piece].append_array(corners)
				else: pieces[piece if high < wall[1] * 0.7 else PIECES].append_array(corners)
	var model := _model("Land")
	var material := _material(texture)
	var rim := INF
	for i in pieces.size():
		if pieces[i].is_empty(): continue
		var arrays := _compact(_arrays(vertices, normals, uvs, pieces[i]))
		_part(model, "land%d" % i, _mesh(arrays), material if i < PIECES else _material(texture, ELArena.LIT_SHADER, Color("34363a")), texture)
		model.figures["land%d" % i] = {"arrays": arrays}
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			if Vector2(vertex.x, vertex.z).length() > EDGE - 5.0: rim = minf(rim, vertex.y)
	if not wall.is_empty(): _walls(model, vertices, faces, sheets, wall[0])
	_stage._ground = model
	_stage.definition.Foot = rim - 0.3


## Patches of other ground, and the ash about the fires. Their edges are as
## ragged as those between the map's own tiles.
func _patches(picture: Image, sheets: Array[Image]) -> void:
	var rows: Array = _place.get("paint", []).duplicate()
	for entry: Array in _place.get("add", []):
		if entry[0] in ["campfire", "bonfire", "kettle", "great_fire"]: rows.append(["ash", entry[1], entry[2], 3.4 if entry[0] == "great_fire" else 2.2, 2.0, entry[3]])
	var inner := _land.tile - _land.tile / 8 * 2
	var scale := inner * 0.5 / SCALE
	var noise := FastNoiseLite.new()
	noise.frequency = 0.07
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.8
	for i in rows.size():
		var row: Array = rows[i]
		# Shapes are found at half the picture's size: there are many pixels.
		var half := Vector2(row[3], row[4]) * scale * 0.5
		var size := int(maxf(half.x, half.y) * 1.25) * 2
		noise.seed = i * 7 + int(_place.at[0])
		var wild := noise.get_image(size, size, false, false, false).get_data()
		var along := Vector2.from_angle(deg_to_rad(row[5]))
		var shape := PackedByteArray()
		shape.resize(size * size * 2)
		for y in size:
			for x in size:
				var from := Vector2(x - size * 0.5, y - size * 0.5)
				var out := Vector2(from.dot(along) / half.x, from.cross(along) / half.y).length_squared()
				if out + (wild[y * size + x] - 128) * 0.012 < 0.55: shape[(y * size + x) * 2 + 1] = 255
		var mask := Image.create_from_data(size, size, false, Image.FORMAT_LA8, shape)
		mask.convert(Image.FORMAT_RGBA8)
		mask.resize(size * 2, size * 2, Image.INTERPOLATE_NEAREST)
		var ground := Image.create_empty(size * 2, size * 2, false, Image.FORMAT_RGBA8)
		if row[0] is String: ground.fill(Color(0.05, 0.045, 0.04, 0.5))
		else:
			var one := Land.new()
			one.side = 2
			one.tile = _land.tile
			one.sheet_size = _land.sheet_size
			var tile := paint(one, sheets, PackedInt32Array([int(row[0][0]) << 6 | int(row[0][1])]))
			for y in range(0, size * 2, inner):
				for x in range(0, size * 2, inner): ground.blit_rect(tile, Rect2i(0, 0, inner, inner), Vector2i(x, y))
			ground.adjust_bcs(1.0, 1.0, 0.9)
		var at := _turn.inverse() * Vector3(row[1], 0, row[2]) / SCALE
		var middle := Vector2(_middle.x + at.x - _land.from.x, SIDE - (_middle.y - at.z - _land.from.y)) * inner * 0.5
		picture.blend_rect_mask(ground, mask, Rect2i(0, 0, size * 2, size * 2), Vector2i(middle) - Vector2i.ONE * size)


static func _normal(vertices: PackedVector3Array, corners: Array) -> Vector3:
	return (vertices[corners[2]] - vertices[corners[0]]).cross(vertices[corners[1]] - vertices[corners[0]]).normalized()


## Steep land seen from above draws its picture out into long streaks. A hall's
## walls are faced from the side instead, one tile after the other.
func _walls(model: ELModel, points: PackedVector3Array, faces: Array[PackedInt32Array], sheets: Array[Image], tile: int) -> void:
	var one := Land.new()
	one.side = 2
	one.tile = _land.tile
	one.sheet_size = _land.sheet_size
	var picture := paint(one, sheets, PackedInt32Array([tile]))
	picture.generate_mipmaps()
	var texture := ImageTexture.create_from_image(picture)
	var material := _material(texture)
	for piece in faces.size():
		if faces[piece].is_empty(): continue
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		for i in range(0, faces[piece].size(), 3):
			var corners: Array = [faces[piece][i], faces[piece][i + 1], faces[piece][i + 2]]
			var normal := _normal(points, corners)
			for corner: int in corners:
				var at := points[corner]
				vertices.append(at)
				normals.append(normal)
				uvs.append(Vector2(at.z if absf(normal.x) > absf(normal.z) else at.x, -at.y) / (2.0 * SCALE))
		var arrays := _arrays(vertices, normals, uvs, PackedInt32Array(range(vertices.size())))
		_part(model, "wall%d" % piece, _mesh(arrays), material, texture)
		model.figures["wall%d" % piece] = {"arrays": arrays}


## Leaves out the vertices no triangle uses.
static func _compact(arrays: Array) -> Array:
	var used := {}
	var indices := PackedInt32Array()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		if not used.has(index):
			used[index] = vertices.size()
			vertices.append(arrays[Mesh.ARRAY_VERTEX][index])
			normals.append(arrays[Mesh.ARRAY_NORMAL][index])
			uvs.append(arrays[Mesh.ARRAY_TEX_UV][index])
		indices.append(used[index])
	return _arrays(vertices, normals, uvs, indices)


func _water(sheets: Array[Image]) -> void:
	var rows := SIDE / 2
	var kinds := {}
	for i in _land.wet.size():
		if _land.wet[i] == DRY: continue
		var at := _spot(_land.from.x + (i % rows) * 2 + 1, _land.from.y + (i / rows) * 2 + 1)
		if at.length() > EDGE + 3.0: continue
		var kind := Vector2i(_land.wet_tiles[i] & 0x3FFF, _land.wet[i])
		if not kinds.has(kind): kinds[kind] = PackedInt32Array()
		kinds[kind].append(i)
	if kinds.is_empty(): return
	var model := _model("Water")
	var one := Land.new()
	one.side = 2
	one.tile = _land.tile
	one.sheet_size = _land.sheet_size
	for kind: Vector2i in kinds:
		var picture := paint(one, sheets, PackedInt32Array([kind.x]))
		picture.generate_mipmaps()
		var texture := ImageTexture.create_from_image(picture)
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		for i: int in kinds[kind]:
			var first := vertices.size()
			for y in 3:
				for x in 3:
					var column := (i % rows) * 2 + x
					var row := (i / rows) * 2 + y
					var at := _spot(column + _land.from.x, row + _land.from.y)
					vertices.append(Vector3(at.x, (_land.levels[_land.at(column, row)] - _base) * SCALE, at.y))
					normals.append(Vector3.UP)
					uvs.append(Vector2(column, -row) * 0.5)
			for a: int in [0, 1, 3, 4]: indices.append_array([first + a, first + a + 3, first + a + 1, first + a + 1, first + a + 3, first + a + 4])
		var about: Dictionary = _land.liquids[kind.y] if kind.y < _land.liquids.size() else {"color": Color(1, 1, 1, 0.7)}
		var material := _material(texture, ELArena.LIT_BLEND_SHADER, Color(1, 1, 1, about.color.a))
		material.render_priority = -1
		_stage._streams.append(material)
		_part(model, "water%d" % model.parts.size(), _mesh(_arrays(vertices, normals, uvs, indices)), material, texture)


## A figure of the game as one mesh in arena units, its origin at its foot.
func _figure(figures: ELArchive, thing: Dictionary) -> Dictionary:
	var key := [thing.model, thing.shape, thing.parts]
	if _figures.has(key): return _figures[key]
	var raw := ELAllodsCampaignScenery.parts_of(figures, thing.model)
	var offsets := {}
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var pieces: Array[Vector2i] = []
	for link: Array in raw.links:
		var part: String = link[0]
		var stored: PackedFloat32Array = raw.bones.get(part, PackedFloat32Array())
		var at := Vector3.ZERO
		if stored.size() >= 24:
			for axis in 3: at[axis] = ELAllodsModels._mix8(stored, axis, 3, thing.shape)
		offsets[part] = offsets.get(link[1], Vector3.ZERO) + ELFigure.vector(at)
		if not raw.parts.has(part) or (not thing.parts.is_empty() and not part in thing.parts): continue
		var figure := ELAllodsModels.figure(raw.parts[part], thing.shape)
		if figure.is_empty() or int(figure.triangles) == 0: continue
		var first := vertices.size()
		vertices.append_array(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SCALE), offsets[part] * SCALE) * (figure.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		pieces.append(Vector2i(first, vertices.size() - first))
		normals.append_array(figure.arrays[Mesh.ARRAY_NORMAL])
		uvs.append_array(figure.arrays[Mesh.ARRAY_TEX_UV])
		for index: int in figure.arrays[Mesh.ARRAY_INDEX]: indices.append(first + index)
	var made := {}
	if not vertices.is_empty(): made = {"arrays": _arrays(vertices, normals, uvs, indices), "mesh": null, "pieces": pieces}
	_figures[key] = made
	return made


func _skin(textures: ELArchive, name: String) -> Dictionary:
	if not _skins.has(name):
		var texture := ELAllodsCampaignScenery._picture(textures, name)
		var made := {}
		if texture != null:
			made = {"texture": texture, "material": _material(texture, _two_sided())}
		_skins[name] = made
	return _skins[name]


static var _leaves: Shader

## Evil Islands draws every object from both sides: leaves, nets and carpets
## are single sheets, and some statues and gates are shells without a back.
static func _two_sided() -> Shader:
	if _leaves == null:
		_leaves = Shader.new()
		_leaves.code = ELArena.LIT_SHADER.code.replace("cull_back", "cull_disabled")
	return _leaves


func _scenery(things: Array[Dictionary], pack: Dictionary) -> void:
	var bulk := {}
	var taken: Array[Vector3] = []
	var drop: Array = _place.get("drop", [])
	for thing: Dictionary in things + _added():
		if thing.model.is_empty() or thing.model == "stst151" or thing.model in drop: continue
		var at := _spot(thing.at.x, thing.at.y)
		if at.length() > EDGE - 1.0: continue
		if drop.any(func(spot: Variant) -> bool: return spot is Array and Vector2(spot[0], spot[1]).distance_to(Vector2(thing.at.x, thing.at.y)) < spot[2]): continue
		var figure := _figure(pack.figures, thing)
		if figure.is_empty(): continue
		var basis := _turn * Basis(thing.turn)
		if thing.get("lay", false): basis = basis * Basis(Vector3.RIGHT, -PI / 2.0)
		var where := Transform3D(basis, Vector3(at.x, _floor(thing.at.x, thing.at.y) + thing.at.z * SCALE, at.y))
		if thing.get("rest", false):
			var foot := INF
			for point: Vector3 in Transform3D(basis, Vector3.ZERO) * (figure.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array): foot = minf(foot, point.y)
			where.origin.y -= foot
		var placed: PackedVector3Array = where * (figure.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var near := INF
		var wide := 0.0
		var top := -INF
		for point: Vector3 in placed:
			near = minf(near, Vector2(point.x, point.z).length())
			wide = maxf(wide, Vector2(point.x, point.z).distance_to(at))
			top = maxf(top, point.y)
		var tall := top - where.origin.y > KNEE
		if near < (TALL if tall else LOW): continue
		if thing.get("strewn", false):
			if absf(_height(thing.at.x + 1.0, thing.at.y) - _height(thing.at.x - 1.0, thing.at.y)) + absf(_height(thing.at.x, thing.at.y + 1.0) - _height(thing.at.x, thing.at.y - 1.0)) > (2.4 if wide < 2.0 or thing.model.begins_with("naf") else 0.7): continue
			if taken.any(func(spot: Vector3) -> bool: return Vector2(spot.x, spot.y).distance_to(at) < spot.z + minf(wide, 1.0 if thing.model.begins_with("naf") else 4.0)): continue
		taken.append(Vector3(at.x, at.y, wide))
		var skin := _skin(pack.textures, thing.skin)
		if skin.is_empty(): continue
		if thing.has("shine"): _lamp(Vector3(at.x, where.origin.y + 2.2, at.y) - Vector3(at.x, 0, at.y).normalized() * 1.2, thing.shine)
		standing.append({"thing": thing, "where": where, "figure": figure, "node": null})
		var shell: bool = thing.model in SHELLS
		if (near > FAR or not tall) and not shell:
			var key := [thing.skin, int(fposmod(at.angle() / TAU, 1.0) * 8.0) % 8, near > FAR]
			if thing.has("flame"): _fire(where, thing, null)
			if not bulk.has(key): bulk[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
			var heap: Array = bulk[key]
			var first: int = heap[0].size()
			heap[0].append_array(placed)
			heap[1].append_array(Transform3D(where.basis, Vector3.ZERO) * (figure.arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			heap[2].append_array(figure.arrays[Mesh.ARRAY_TEX_UV])
			for index: int in figure.arrays[Mesh.ARRAY_INDEX]: heap[3].append(first + index)
			continue
		if figure.mesh == null: figure.mesh = _mesh(figure.arrays)
		var plant: bool = thing.model.begins_with("nafl")
		var model := _model(thing.model)
		model.transform = where
		standing.back().node = model
		model.set_meta(STANDS, Vector4(at.x, at.y, wide, top))
		if shell: model.set_meta(SHELL, true)
		_part(model, "body", figure.mesh, _stage.tree_wind.material_for(skin.material, Vector3.ZERO) if plant else skin.material, skin.texture)
		model.parts.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if plant and not model.parts.body.material_override in _stage._lit_materials: _stage._lit_materials.append(model.parts.body.material_override)
		_stage._camera_obstacles.append(model)
		if thing.has("flame"): _fire(where, thing, model)
	for key: Array in bulk:
		var heap: Array = bulk[key]
		var model := _model("%s_%d" % [key[0], key[1]])
		var skin: Dictionary = _skins[key[0]]
		var part := _part(model, "body", _mesh(_arrays(heap[0], heap[1], heap[2], heap[3])), skin.material, skin.texture)
		if not key[2]:
			_stage._solid_models.append(model)
			_stage._closeup_parts.append(part)
