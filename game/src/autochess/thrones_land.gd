class_name ELThronesLand
extends RefCounted
## The island of Four Thrones, made as an adventure map so that the map's own
## renderer draws it: one great forest on bright grass. The roads of the armies
## and the four bases are brown clearings in it, a river winds through and is
## crossed where it meets a road, and rocks, ponds, glades and ruins lie between
## the trees. The look is decided by a seed and changes nothing in the war.

const R := preload("res://src/autochess/thrones_rules.gd")
## Cells along each side; a cell is two paces of the field.
const CELLS := 200
const CELL := ELAdventureTerrain.CELL
const WATER := ELTileSet.OPEN_WATER_KIND
## How far the coast lies from the middle, and how square the island is.
const COAST := 120.0
## Paces beside a road that stay free for the armies.
const VERGE := 5.0
## Towards the camera trees keep this much further away.
const SHADE := Vector2(0, 3.2)
## Kinds of ground: grass and lighter grass in the open, moss under the trees,
## stone under the rocks, trodden earth, and sand at the water.
const GRASS := 0
const MEADOW := 1
const MOSS := 2
const STONE := 3
const EARTH := 15
const SQUARE := 14
const SAND := 13
## Mountains, woods and small things, the largest first: the largest that fits
## is taken, so that a wood runs out in single trees beside a road.
const HIGH := ["GreenRock00", "GreenRock04", "GreenRock03", "GreenRock01", "GreenRock02", "GreenRock05", "GreenStone_9", "GreenStone_8"]
const WOODS := ["GreenForest06", "GreenForest05", "GreenForest01", "GreenForest04", "GreenForest02", "GreenTree01", "GreenTree02", "GreenForest03"]
## Here and there a wood has turned already.
const AUTUMN := ["GreenForest01_1", "GreenForest04_1", "GreenForest01_2", "GreenForest02_1", "GreenTree01_1", "GreenTree02_1", "GreenForest03_1"]
const SMALL := ["GreenBush05", "GreenBush02", "GreenBush07", "GreenBush04", "GreenBush08", "GreenBush01", "GreenBush03", "GreenBush06", "GreenStone_5", "GreenStone_7", "GreenStone_6"]
const FERNS := ["Green_Bush_Leaf01", "Green_Bush_Leaf02", "Green_Bush_Leaf03", "Green_Bush_Leaf04"]
## What somebody left in the glades.
const RUINS := ["Tower02", "Tower03", "Tower04", "Monument01", "GreenStone_1", "GreenStone_2", "Monument02"]
const HOMES := {
	"Red": ["RedSettlement02", "RedSettlement03", "RedSettlement04", "RedSettlement06", "RedSettlement08", "RedSettlement05"],
	"Blue": ["BlueSettlement01", "BlueSettlement02", "BlueSettlement03", "BlueSettlement05", "BlueSettlement08", "BlueSettlement07"],
	"Green": ["GreenSettlement01", "GreenSettlement02", "GreenSettlement04", "GreenSettlement05", "GreenSettlement08"],
	"Black": ["BlackSettlement02", "BlackSettlement03", "BlackSettlement05", "BlackSettlement06", "BlackSettlement07"]}
const SHORE := ["GreenWRock_01", "GreenWRock_02", "GreenWStone_03", "GreenWStone_04", "GreenWStone_05", "GreenWStone_01"]
const REEDS := ["GreenWStone_05", "GreenWStone_06", "GreenWStone_09", "GreenWRock_03", "GreenWRock_04"]
## The river, as places of the field from one shore to the other, and how wide.
const RIVER := [[-132.0, -78.0], [-96.0, -58.0], [-66.0, -46.0], [-46.0, -28.0], [-40.0, 0.0], [-28.0, 22.0], [-32.0, 44.0], [-46.0, 66.0], [-52.0, 92.0], [-44.0, 132.0]]
const RIVER_WIDE := 4.2

var map: ELAdventureMap
## Quarter turns of the field in the picture, so that every player has their own
## castle at the near end. Here and in the camera all places are the picture's;
## the war knows nothing of it.
var quarter := 0
var _colors: Array = []
## The game's table of scenery.
var _rows := {}
var _noise := FastNoiseLite.new()
var _lines: Array = []
var _sites: Array = []
var _river: Array = []
var _next_id := 1
## Ponds in the woods: [centre, radius].
var _ponds: Array = []
## How far each corner of a cell is from the nearest road and place, once counted.
var _road_far := PackedFloat32Array()
var _site_far := PackedFloat32Array()
var _verge_far := PackedFloat32Array()
## What stands where, in squares of eight paces.
var _taken := {}

## A place of the field in the picture, and back.
static func spun(p: Vector2, quarters: int) -> Vector2:
	match posmod(quarters, 4):
		1: return Vector2(-p.y, p.x)
		2: return -p
		3: return Vector2(p.y, -p.x)
	return p

func turned(p: Vector2) -> Vector2: return spun(p, quarter)
func back(p: Vector2) -> Vector2: return spun(p, -quarter)

## Picture to world. The island's own map starts at the world's corner.
static func to_world(x: float, y: float) -> Vector2:
	return Vector2(x + CELLS * CELL * 0.5, y - CELLS * CELL * 0.5)

static func to_field(world: Vector3) -> Vector2:
	return Vector2(world.x - CELLS * CELL * 0.5, world.z + CELLS * CELL * 0.5)

static func _cell(x: float, y: float) -> Vector2:
	return Vector2(x + CELLS * CELL * 0.5, CELLS * CELL * 0.5 - y) / CELL

func height(x: float, y: float) -> float:
	return map.surface_height(_cell(x, y))

var _planner: Thread

## Starts the plan on a thread of its own; `build` then waits for it.
func begin(profile: ELProfile, seed_value: int, colors: Array, me := 3) -> void:
	# The profile keeps what it has read, which only the main thread may do.
	_rows = profile.table("TerrObj")
	_planner = Thread.new()
	_planner.start(_draw_up.bind(profile, seed_value, colors, me))

func planning() -> bool:
	return _planner != null and _planner.is_alive()

func finish() -> void:
	if _planner == null: return
	_planner.wait_to_finish()
	_planner = null

func build(profile: ELProfile, seed_value: int, colors: Array, me := 3) -> ELAdventureMap:
	if _planner != null: finish()
	else:
		_rows = profile.table("TerrObj")
		_draw_up(profile, seed_value, colors, me)
	return map

func _draw_up(profile: ELProfile, seed_value: int, colors: Array, me: int) -> void:
	quarter = 3 - me
	_colors = colors
	_noise.seed = seed_value
	_noise.frequency = 0.035
	_noise.fractal_octaves = 3
	_plan()
	map = ELAdventureMap.new()
	map.profile = profile
	map.id = "four_thrones_%d_%s_%d" % [seed_value, "".join(colors), quarter]
	map.width = CELLS
	map.height = CELLS
	map.terrain.resize((CELLS + 1) * (CELLS + 1))
	map.relief.resize((CELLS + 1) * (CELLS + 1))
	map.roads.resize(CELLS * CELLS)
	map.creeks.resize(CELLS * CELLS)
	map.colorless.resize(CELLS * CELLS)
	_road_far.resize(map.terrain.size())
	_site_far.resize(map.terrain.size())
	_verge_far.resize(map.terrain.size())
	# Each row by itself, so on every processor core.
	var kinds := PackedByteArray()
	var rises := PackedByteArray()
	kinds.resize(map.terrain.size())
	rises.resize(map.terrain.size())
	var rows := []
	rows.resize(CELLS + 1)
	var job := WorkerThreadPool.add_group_task(func(row: int) -> void: rows[row] = _row(row), CELLS + 1, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	for row in CELLS + 1:
		for column in CELLS + 1:
			var at := row * (CELLS + 1) + column
			map.terrain[at] = int(rows[row][0][column])
			map.relief[at] = int(rows[row][1][column])
			_road_far[at] = rows[row][2][column]
			_site_far[at] = rows[row][3][column]
			_verge_far[at] = rows[row][4][column]
	_furnish(seed_value)

func _row(row: int) -> Array:
	var kinds := PackedInt32Array()
	var rises := PackedInt32Array()
	var roads := PackedFloat32Array()
	var sites := PackedFloat32Array()
	var verges := PackedFloat32Array()
	for column in CELLS + 1:
		var at := Vector2(column * CELL - CELLS * CELL * 0.5, CELLS * CELL * 0.5 - row * CELL)
		var road := _measure_road(at)
		var site := _measure_site(at)
		roads.append(road)
		sites.append(site)
		# What grows on the near side of a road would hide who walks there.
		var verge := minf(road, _measure_road(at - SHADE))
		verges.append(verge)
		kinds.append(_kind(at, road, site, verge))
		rises.append(clampi(roundi(_rise(at, road, site) / ELAdventureMap.RELIEF_UNIT), 0, 255))
	return [kinds, rises, roads, sites, verges]

## The roads as lines, the places kept clear, the river and the ponds.
func _plan() -> void:
	for player in R.SIDES:
		var castle := _v(R.castle_point(player))
		_sites.append([castle, 14.0])
		for barracks in R.BARRACKS:
			var house := _v(R.house_point(player, barracks))
			_sites.append([house, 7.5])
			_sites.append([_v(R.tower_point(player, barracks)), 4.0])
			_lines.append([castle, house])
			_lines.append([house, _v(R.muster_point(player, barracks))])
		_lines.append([_v(R.muster_point(player, R.MIDDLE)), Vector2.ZERO])
		var next := (player + 1) % R.SIDES
		var corner := _v(R._at(player, R.CORNER, next, R.CORNER))
		_lines.append([_v(R.muster_point(player, 0)), corner])
		_lines.append([corner, _v(R.muster_point(next, 2))])
	for post: Array in R.outposts():
		_sites.append([_v(post[1]), 5.0])
		_sites.append([_v(post[1]) + SHADE, 5.0])
	_sites.append([Vector2.ZERO, 10.5])
	for n in RIVER.size() - 1: _river.append([_v(RIVER[n]), _v(RIVER[n + 1])])
	for pond: Array in [[40.0, -37.0, 8.0], [38.0, 40.0, 6.5], [-66.0, 8.0, 0.0], [92.0, -58.0, 5.0], [20.0, 98.0, 0.0]]:
		if pond[2] > 0.0: _ponds.append([_v(pond), pond[2]])

func _v(point: Array) -> Vector2:
	return turned(Vector2(float(point[0]), float(point[1])))

static func _off(at: Vector2, lines: Array) -> float:
	var best := INF
	for line: Array in lines: best = minf(best, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, line[0], line[1])))
	return sqrt(best)

func _measure_road(at: Vector2) -> float: return _off(at, _lines)

func _measure_site(at: Vector2) -> float:
	var best := INF
	for site: Array in _sites: best = minf(best, at.distance_to(site[0]) - float(site[1]))
	return best

func _counted(at: Vector2, field: PackedFloat32Array) -> float:
	var cell := _cell(at.x, at.y).round()
	return field[clampi(int(cell.y), 0, CELLS) * (CELLS + 1) + clampi(int(cell.x), 0, CELLS)]

func _road(at: Vector2) -> float: return _counted(at, _road_far)
func _site(at: Vector2) -> float: return _counted(at, _site_far)
func _verge(at: Vector2) -> float: return _counted(at, _verge_far)

## Below nought on the island, above it in the sea.
func _sea(at: Vector2) -> float:
	var x := absf(at.x)
	var y := absf(at.y)
	return pow(x * x * x + y * y * y, 1.0 / 3.0) - COAST - _noise.get_noise_2d(at.x * 1.4 + 300.0, at.y * 1.4) * 11.0

## How far the bank of the river or of a pond is; below nought in the water.
func _water(at: Vector2) -> float:
	var bend := Vector2(_noise.get_noise_2d(at.x * 1.6, at.y * 1.6 + 60.0), _noise.get_noise_2d(at.x * 1.6 + 210.0, at.y * 1.6)) * 9.0
	var best := _off(at + bend, _river) - RIVER_WIDE - _noise.get_noise_2d(at.x * 2.0 + 40.0, at.y * 2.0) * 1.6
	for pond: Array in _ponds: best = minf(best, at.distance_to(pond[0]) - float(pond[1]) - _noise.get_noise_2d(at.x * 3.0, at.y * 3.0 + 90.0) * 4.0)
	return best

## Free ground round a place: to the nearest road, building and shore.
func _room(at: Vector2, verge: float, site: float) -> float:
	return minf(minf(verge - VERGE, site - 0.5), minf(_water(at) - 2.0, -_sea(at) - 2.5))

enum Land { OPEN, WOOD, ROCK }

## What covers a place: trees nearly everywhere, rocks in ridges between them,
## and glades.
func _cover(at: Vector2, room: float) -> Land:
	if room < 0.0: return Land.OPEN
	if _noise.get_noise_2d(at.x * 0.9 + 900.0, at.y * 0.9) > 0.37 and _water(at) > 6.0: return Land.ROCK
	# Woods stand close along every road; the glades lie behind them.
	if room > 5.0 and _noise.get_noise_2d(at.x * 1.3 + 1500.0, at.y * 1.3) < -0.24: return Land.OPEN
	return Land.WOOD

func _kind(at: Vector2, road: float, site: float, verge: float) -> int:
	var sea := _sea(at)
	if sea > 0.0: return WATER
	var wander := _noise.get_noise_2d(at.x * 4.0, at.y * 4.0) * 1.1
	# Where a road meets the water an earthen dam carries it over.
	if road < 3.3 + wander: return EARTH
	var water := _water(at)
	if water < 0.0 and site > -1.0: return WATER
	if site < -1.5 + wander: return SQUARE if _noise.get_noise_2d(at.x * 2.4 + 800.0, at.y * 2.4) > 0.08 else EARTH
	if sea > -3.5 or water < 1.6: return SAND
	match _cover(at, _room(at, verge, site)):
		Land.ROCK: return STONE
		Land.WOOD: return MOSS if _noise.get_noise_2d(at.x * 2.2 + 400.0, at.y * 2.2) > -0.05 else GRASS
	return MEADOW if _noise.get_noise_2d(at.x * 1.7 + 500.0, at.y * 1.7) > 0.16 else GRASS

func _rise(at: Vector2, road: float, site: float) -> float:
	var calm := smoothstep(0.0, 9.0, minf(road - 6.5, site - 2.5)) * smoothstep(0.0, 10.0, -_sea(at)) * smoothstep(0.0, 7.0, _water(at))
	return calm * maxf(0.0, 1.4 + _noise.get_noise_2d(at.x * 1.3, at.y * 1.3 + 40.0) * 5.0)

## ------------------------------------------------------------------ scenery

func _furnish(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# A village of its race on each side behind every castle.
	for player in R.SIDES:
		var homes: Array = HOMES[String(_colors[player])]
		var turn := rng.randi_range(0, 5)
		for side: float in [-1.0, 1.0]:
			for n in 7:
				var at := _v(R._at(player, 93.0 + 6.5 * (n / 4) + rng.randf_range(-0.8, 0.8), (player + 1) % R.SIDES, side * (13.0 + 6.5 * (n % 4) + rng.randf_range(-0.8, 0.8))))
				if _road(at) > 5.5 and _sea(at) < -4.0 and _water(at) > 3.0: _put(at, String(homes[(turn + n) % homes.size()]), 3.2, 0)
	var half := COAST + 6.0
	# Ruins in the glades, then mountains, lower rocks between them, and the woods,
	# each on a loose grid of its own; small things last.
	for layer: Array in [[Land.OPEN, 17.0, RUINS, 0.9], [Land.ROCK, 4.6, HIGH, 0.58], [Land.ROCK, 3.2, HIGH.slice(3), 0.55], [Land.WOOD, 3.0, WOODS, 0.56]]:
		var step := float(layer[1])
		var count := int(half * 2.0 / step)
		for row in count:
			for column in count:
				var at := Vector2(-half + (column + rng.randf()) * step, -half + (row + rng.randf()) * step)
				var choice := rng.randf()
				var turn := rng.randi_range(0, 3) * 4
				var room := _room(at, _verge(at), _site(at))
				if room < 0.3 or _cover(at, room) != int(layer[0]): continue
				if layer[2] == RUINS:
					if choice < 0.5 and room > 5.0: _try(at, String(RUINS[rng.randi_range(0, RUINS.size() - 1)]), turn)
					continue
				var list: Array = layer[2]
				if list == WOODS:
					if _noise.get_noise_2d(at.x * 1.1 + 2500.0, at.y * 1.1) > 0.34: list = AUTUMN
					# The woods are not all of one kind of tree.
					else: list = list.slice(rng.randi_range(0, 3))
				_fit(at, list, room, float(layer[3]), choice, turn)
	var count := int(half * 2.0 / 3.1)
	for row in count:
		for column in count:
			var at := Vector2(-half + (column + rng.randf()) * 3.1, -half + (row + rng.randf()) * 3.1)
			var odds := rng.randf()
			var pick := rng.randi()
			var turn := rng.randi_range(0, 3) * 4
			var sea := _sea(at)
			var road := _road(at)
			var water := _water(at)
			if sea > 3.0 and sea < 14.0 and odds < 0.16: _try(at, String(SHORE[pick % SHORE.size()]), 0, 1.0)
			elif sea < 0.0 and water < -0.6 and water > -3.0 and road > 6.0 and odds < 0.3: _try(at, String(REEDS[pick % REEDS.size()]), 0, 1.0)
			elif sea < -3.0 and road > 4.4 and _site(at) > 0.3 and water > 1.5:
				var room := _room(at, _verge(at), _site(at))
				# More of them along the edge of the woods than in the open.
				if odds < (0.62 if room > -2.0 and room < 2.5 else 0.3 if _cover(at, room) == Land.OPEN else 0.1): _try(at, String((FERNS if pick % 5 == 0 else SMALL)[(pick / 5) % (FERNS.size() if pick % 5 == 0 else SMALL.size())]), turn, 0.72)

func _half(name: String) -> float:
	var size: Variant = _rows.get(name, {}).get("TileSize", [1, 1])
	return maxf(float(size[0]), float(size[1])) if size is Array and size.size() > 1 else 1.0

## Whether something already stands nearer than `close` of both halves together.
func _crowded(at: Vector2, half: float, close: float) -> bool:
	var square := Vector2i((at / 8.0).floor())
	for y in range(square.y - 2, square.y + 3):
		for x in range(square.x - 2, square.x + 3):
			for other: Array in _taken.get(Vector2i(x, y), []):
				if at.distance_to(other[0]) < (half + float(other[1])) * close: return true
	return false

## The largest thing of a list that fits into the room here, or one of the next
## two, so that no ridge is all of one rock.
func _fit(at: Vector2, list: Array, room: float, close: float, choice: float, turn: int) -> void:
	var fitting: Array[String] = []
	for name: String in list:
		var half := _half(name)
		if half * 0.8 > room + 1.5 or _crowded(at, half, close): continue
		fitting.append(name)
		if fitting.size() == 3: break
	if fitting.is_empty(): return
	var name := fitting[int(choice * fitting.size())]
	_put(at, name, _half(name), turn)

func _try(at: Vector2, name: String, turn: int, close := 0.8) -> void:
	var half := _half(name)
	if not _crowded(at, half, close): _put(at, name, half, turn)

func _put(at: Vector2, name: String, half: float, turn: int) -> void:
	var square := Vector2i((at / 8.0).floor())
	if not _taken.has(square): _taken[square] = []
	_taken[square].append([at, half])
	var size: Variant = _rows.get(name, {}).get("TileSize", [1, 1])
	var span := Vector2(float(size[0]), float(size[1])) if size is Array and size.size() > 1 else Vector2.ONE
	if (turn >> 2) & 1: span = Vector2(span.y, span.x)
	var cell := Vector2i((_cell(at.x, at.y) - span * 0.5).round())
	map.objects.append({"group": "terrain_objects", "owner": 0, "x": cell.x, "y": cell.y, "rotation": turn, "permanent_id": _next_id + 1, "id": -1, "name": name,
		"node": {"tag": "terrain_object", "attrs": {}, "text": "", "children": []}})
	_next_id += 1
