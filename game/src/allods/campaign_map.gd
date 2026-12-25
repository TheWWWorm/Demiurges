class_name ELAllodsCampaignMap
extends RefCounted
## Turns a chapter layout (campaigns/allods/maps/<id>.json) into the files an
## EL2 chapter consists of: the map document ELAdventureMap reads, the 130x130
## minimap and a Lua header with the layout's names. The same layout always
## gives the same bytes: saves keep only object ids and positions, so a
## released layout must not change without a new chapter version.
##
## The shared vocabulary (scatter `styles` and `prefabs`) is in
## campaigns/allods/kit.json; a layout may add or replace entries under its own
## "styles" and "prefabs_own". Of a style's lists "plug" closes the last cells
## of a tight mass, "curb" does so where "plug" would hide a way.
##
## Coordinates are cells: x to the east, y to the north (up on the overview and
## away from the player at the starting camera). An object's place is its
## south-west cell. "turn" counts quarter turns, 0..3; -1 picks one at random.
## Wherever a cell is asked for, a string names a point ("FOREST_POINT") or a
## spot of a placed prefab ("SMITHY.front").
##
## AREA, used by zones, water, masses, scatter: one of
##   "center":[x,y], "radius": r or [rx,ry]      blob
##   "rect":[x,y,w,h]                            rectangle
##   "path":[[x,y] or [x,y,width],...], "width"  smoothed winding band
##   "sides":["n","e","s","w"], "depth": d       strip along the map's edge
##   (none of them)                              the whole map
##   with "ragged": cells of noise on the outline (default 1.0),
##        "grain": size of that noise in cells (default 6),
##        "share" 0..1 (masses, scatter): only this part of it, in drifts of
##        "drift" cells (default 10),
##        "except":[AREA,...] left out
##
## Layout:
##   "id", "title": KEY, "size":[w,h], "seed": int
##   Ground kinds: 0 grass, 1 dry grass, 2 dark grass, 3 grey gravel, 6 cobbled
##   road; 4 smooth, 5 mottled snow, 7 icy rock, 18 bright ice; 8..11 burnt
##   ground (purple, mottled, brown, dark red); 12 golden, 13 coarse sand,
##   14 cracked, 15 brown earth; 16 water, 17 lava, 19 bog
##   "base": {"kind": k, "mix":[{"kind","share" 0..1,"grain" cells},...]}
##   "zones": [AREA + {"kind","mix"}]            other ground
##   "water": [AREA + {"kind" 16, "shore":{"kind","width","share"}}]
##   "roads": [{"path","width" 1, "kind" 6, "clear" 1.3, "wobble" 0.6,
##              "share" 1.0}]                    width may taper point by point;
##              "clear" keeps that many cells beyond the paint free of scenery.
##              "kind" -1 paints nothing: a way over open ground. Nothing that
##              grows by chance hides a road, a figure or goods (hides.json);
##              for what a layout or prefab places see the sight tool
##   "bridges": [{"from":[x,y],"to":[x,y],"pier","abutment" or "whole"}]  along
##              one axis, the ends on the shores. Three cells wide, only the
##              middle ones are walked. "whole" is one piece laid along y at
##              turn 0 ("ei:wood_bridge" spans five cells)
##   "clearings": [AREA,...]                     no mass grows here, unless tight
##   "masses": [AREA + {"style","density" 1.0,"tight" false,"group"}]
##              forests, cliffs, ruins... "tight" closes every last cell: use it
##              for walls that hold the player back, and list those first: a
##              later one leaves the gaps to pieces that may give way to a road
##   "scatter": [AREA + {"style" or "pieces","density","on" "land"|"shore"|"water",
##              "kinds":[k,...]}]                single pieces, on these grounds only
##   "groups": {NAME: {"hidden": true}}          scenery a script shows or hides
##              with AlShow(NAME) / AlHide(NAME), its lights and flames
##              included. NAME itself is a global 1, for "if NAME then"
##   "daylight": "noon"|"dusk"|"night"|"dawn"|"cellar"  the time of day stands still there
##   "globals": {NAME: number}                   other whole numbers the script reads
##   "names": {NAME: id}                         optional fixed ids, below 1000
##   "points": {NAME: [x,y]}                     NAME_X and NAME_Y in Lua, which
##              every named actor and object gets as well
##   "players": [{"id","color","name": KEY,"herbs","gems","flames",
##              "friends":[ids],"allies":[ids]}] everyone else is hostile
##   "mobs": {MOB: {"title": KEY,"shape","hero","level","hp","deck":{CODE: n},
##              "runes": "IS01+EF IC07+EF+RA", for cards of the deck,
##              "skills":{TYPE: level},"loot":{"herbs"|"gems"|"flames":[min,max]},
##              "script","easy":{...},"hard":{...}}}   overrides by difficulty
##   "actors": [{"name","mob","player" 0,"at","turn","hidden","optional"}]
##              player 0 is neutral and hostile. Figures of Lost in Astral
##              (Allods-D12..D14, IL..) need "hidden": a script shows them if
##              AlHasLia(). The map comes out the same with and without the add-on:
##              saves compare its bytes. For the check tool: "gate": true
##              the way past is closed until it falls, "holds": [names] behind
##              it, "remote": need not be reachable, "duelist": may stand among
##              friends. "links": [[from,to cell],...] of the layout are ways that
##              a teleport or a script opens; [from,to,NAME]: by taking NAME away. "playthrough": see tools/allods_campaign_play.gd
##   "mines"  [{"name","type" herbs|gems|flames,"colour","amount","at","turn"}]
##   "piles"  [{"name","type","size" 1..3,"amount","at"}]
##   "shops"  [{"name","kind" "CommonZoo"...,"spells":[CODE,...],"at","turn"}]
##   "signs"  [{"name","text": KEY,"at","turn","stone"}]
##   "buildings" [{"name","type","params","at","turn"}]   AdditionalBuildings,
##              or a prop of campaign_scenery.gd that has a title ("ei:joon_seal").
##              A chest needs a second one, NAME_OPEN of the type "..._open",
##              hidden in the same place, and Opened() in the script
##   "sheltered": [[x,y,w,h],...]                hidden on purpose: under a roof
##              or behind a gate. The sight tool passes it over
##   "corpses" [{"name","figure": Shapes row or mob,"at","turn"}]
##   "forts"  [{"name","color","level","at","turn"}]
##   "arenas": {NAME: ARENA}, "music": [{"area":[l,b,r,t],"timing":[6 numbers],
##   "themes":[...]}], "weather": [{"area","every":[pause,spread],"effects":[[name,min,max]]}]
## and everything a prefab can hold.
##
## Prefab, "size":[w,h] (coordinates inside it start at its south-west cell):
##   "ground": [AREA + {"kind","share","mottle" 3,"fill": true to cover water}]
##   "place": [[template,x,y,turn,{options}],...]   template "a|b|c" picks one;
##              options: "name" (an id for scripts), "chance" 0..1, "group",
##              "mirror" 0..3, "over": true to stand on taken cells silently
##   "lines": [{"piece","corner","path":[[x,y],...],"gaps":[[x,y],...],"broken" 0..1}]
##              fences and walls along cells
##   "clutter": [{"pieces":[...],"rect":[...],"count": n}]   loose props
##   "keep": [[x,y,w,h],...]                    left free
##   "spots": {name: [x,y]}, "lights": [{"at","height","radius","color":[r,g,b],"group"}]
##   "effects": [{"at","height","file","group"}]   height and radius in
##              units, two to a cell
##   "prefabs": [{"prefab","at","turn","name","group","without": [template,...]}]
##   "zones", "water", "masses", "clearings", "scatter" as in a layout
## Templates are TerrObj names of the second game or "ei:<name>"
## (campaign_scenery.gd).
const Scenery := preload("res://src/allods/campaign_scenery.gd")
const KIT := "res://campaigns/allods/kit.json"
## Which cells beside its own a piece hides from the player's camera, written
## by tools/allods_campaign_sight.gd.
const HIDES := "res://campaigns/allods/hides.json"
const WATER := 16
const LIQUID := [16, 17, 19]
const FIRST_ID := 101
const FIRST_SCENERY := 20000
const MINIMAP := 130
const RESOURCES := {"herbs": "Herbs", "gems": "Gems", "flames": "Flames"}
const CUTS := {"herbs": "Res.Root.", "gems": "Res.Ruby.", "flames": "Res.FF."}
const RELATION := {"enemy": 170, "friend": 239, "ally": 255}
const GROUND_COLORS := {0: "5e6d10", 1: "7d7a35", 2: "4b4a05", 3: "6d6e5c", 6: "7d6a58", 4: "d5e4ea", 5: "c2d2d8", 7: "6a7478", 18: "e2f4fa",
	8: "5a4340", 9: "432f28", 10: "4d3226", 11: "3a1f1a", 12: "bd975a", 13: "a08560", 14: "7a624e", 15: "634c2e", 16: "2a5a70", 17: "b8641e", 19: "2c3003"}
const OBJECT_COLORS := {"Plants": "2f4a20", "Rocks": "6b6a60", "Settlements": "b08a50", "Misc": "9a7f58"}
## Cell states of the scenery pass.
const FREE := 0
const LOOSE := 1
const FIXED := 2
## Cells of a place that is no mere gap in the scenery.
const WIDE := 60
const SINKING: Array[String] = ["GreenBush07", "GreenBush08"]
## Kept cells: nothing that blocks, or nothing at all.
const OPEN := 1
const BARE := 2

const HOURS := {"noon": 0.5, "dusk": 0.75, "night": 0.0, "dawn": 0.25, "cellar": 0.2441}

static var _kit := {}
static var _hides := {}

var w := 0
var h := 0
var seed_value := 0
var tiles := PackedByteArray()
var roads := PackedByteArray()
var taken := PackedByteArray()
var keep := PackedByteArray()
## 2 on the middle line of a road, 1 beside it.
var ways := PackedByteArray()
## Tile corners that a road painted.
var painted := {}
var objects: Array[Dictionary] = []
var problems: Array[String] = []
var notes: Array[String] = []
var ids := {}
var cells := {}
var _layout := {}
var _profile: ELProfile
var _table := {}
var _styles := {}
var _prefabs := {}
var _shapes := {}
var _spots := {}
var _items: Array[Dictionary] = []
var _lights: Array[Dictionary] = []
var _effects: Array[Dictionary] = []
var _grounds: Array[Dictionary] = []
var _clutter: Array[Dictionary] = []
var _groups := {}
var _clearings := PackedFloat32Array()
## Where the fenced prefabs stand.
var _yards: Array[Rect2i] = []
## Areas of the layout and of its prefabs, by list.
var _areas := {"zones": [], "water": [], "masses": [], "clearings": [], "scatter": []}

## {"map", "minimap", "script_header", "error"}, plus "notes" (overlaps and
## removed scenery, for the designer), "ids" (name -> Lua id), "cells"
## (name, point or prefab spot -> cell) and "groups" (name -> scenery ids).
static func build(layout: Dictionary, profile: ELProfile) -> Dictionary:
	var maker := new()
	return maker._build(layout, profile)

## The phase of ELDayNight at which a chapter's map stands, -1 when time passes.
static func fixed_phase(chapter_id: String) -> float:
	var path := "res://campaigns/allods/maps/%s.json" % chapter_id
	if not FileAccess.file_exists(path): return -1.0
	var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return float(HOURS.get(layout.get("daylight", ""), -1.0)) if layout is Dictionary else -1.0

static func kit() -> Dictionary:
	if _kit.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(KIT)) if FileAccess.file_exists(KIT) else null
		_kit = read if read is Dictionary else {"styles": {}, "prefabs": {}}
	return _kit

static func hides() -> Dictionary:
	if _hides.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(HIDES)) if FileAccess.file_exists(HIDES) else null
		_hides = read if read is Dictionary else {"": []}
	return _hides

## Lua ids of a layout's named things: its own numbers, then counting up in
## the order of the lists.
static func names_of(layout: Dictionary) -> Dictionary:
	var result := {}
	for name: String in layout.get("names", {}): result[name] = int(layout.names[name])
	var next := FIRST_ID
	var used := result.values()
	for list: String in ["actors", "mines", "piles", "shops", "signs", "buildings", "corpses", "forts"]:
		var index := 0
		for item: Dictionary in layout.get(list, []):
			var name := str(item.get("name", "%s#%d" % [list, index]))
			index += 1
			if result.has(name): continue
			while next in used: next += 1
			result[name] = next
			next += 1
	return result

## Text keys the layout itself shows.
static func text_keys(layout: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	if layout.has("title"): keys.append(str(layout.title))
	for player: Dictionary in layout.get("players", []): keys.append(str(player.get("name", "")))
	for mob: String in layout.get("mobs", {}): keys.append(str(layout.mobs[mob].get("title", "")))
	for sign: Dictionary in layout.get("signs", []): keys.append(str(sign.get("text", "")))
	return keys

func _build(layout: Dictionary, profile: ELProfile) -> Dictionary:
	_layout = layout
	_profile = profile
	var size: Array = layout.get("size", [0, 0])
	w = int(size[0])
	h = int(size[1])
	if w < 16 or h < 16 or w > 200 or h > 200: return _result("The layout's size must be 16 to 200 cells.")
	seed_value = int(layout.get("seed", 1))
	Scenery.register(profile)
	_table = profile.table("TerrObj")
	_styles = kit().get("styles", {}).merged(layout.get("styles", {}), true)
	_prefabs = kit().get("prefabs", {}).merged(layout.get("prefabs_own", {}), true)
	ids = names_of(layout)
	tiles.resize((w + 1) * (h + 1))
	roads.resize(w * h)
	taken.resize(w * h)
	keep.resize(w * h)
	ways.resize(w * h)
	_expand(layout, Transform.new(), "", "")
	_ground()
	for round_ in 4:
		if not _legalise(): return _result("The game's tileset could not be read.")
		if not _firm_shores(): break
	_reserve()
	_put_bridges()
	for item: Dictionary in _items: _put_fixed(item)
	_put_clutter()
	_look_round()
	var masses: Array = _areas.masses
	for index in masses.size(): _put_mass(masses[index], index)
	var scatter: Array = _areas.scatter
	for index in scatter.size(): _put_scatter(scatter[index], index)
	_open_ways()
	_fill_pockets()
	var templates := {}
	for index in objects.size():
		var object: Dictionary = objects[index]
		if not object.name.is_empty(): ids[object.name] = FIRST_SCENERY + index
		if Scenery.is_ei(object.template): templates[object.template] = true
	for item: Dictionary in layout.get("buildings", []):
		if Scenery.is_ei(str(item.type)): templates[str(item.type)] = true
	if profile is ELAllodsProfile and not profile.packs.get("EI", {}).is_empty():
		for name: String in Scenery.load_art(profile, templates.keys()): problems.append("No figure or skin for " + name)
	_find_cells()
	for name: String in layout.get("arenas", {}):
		if not ids.has(name): problems.append("Arena for an unknown name: " + name)
	for actor: Dictionary in layout.get("actors", []):
		if not layout.get("mobs", {}).has(actor.mob): problems.append("Unknown mob: " + str(actor.mob))
	if not problems.is_empty(): return _result("; ".join(problems))
	var result := _result("")
	result.map = _xml()
	result.minimap = _minimap()
	result.script_header = _header()
	return result

func _result(error: String) -> Dictionary:
	var members := {}
	for group: String in _groups: members[group] = _groups[group].map(func(index: int) -> int: return FIRST_SCENERY + index)
	return {"map": "", "minimap": PackedByteArray(), "script_header": "", "error": error, "notes": notes, "ids": ids, "cells": cells, "groups": members, "ways": ways, "painted": painted, "yards": _yards}

# --- Places, prefabs --------------------------------------------------------

## A prefab's place on the map: quarter turns about its own rectangle, the way
## the game turns footprints, then a shift.
class Transform:
	extends RefCounted
	var origin := Vector2i.ZERO
	var turn := 0
	var size := Vector2i.ZERO

	func rect(at: Vector2i, extent: Vector2i) -> Rect2i:
		var around := size
		for i in turn:
			at = Vector2i(at.y, around.x - at.x - extent.x)
			extent = Vector2i(extent.y, extent.x)
			around = Vector2i(around.y, around.x)
		return Rect2i(origin + at, extent)

	func spot(at: Vector2) -> Vector2:
		var around := size
		for i in turn:
			at = Vector2(at.y, around.x - 1 - at.x)
			around = Vector2i(around.y, around.x)
		return Vector2(origin) + at

	func inside(at: Vector2i, quarter: int, extent: Vector2i) -> Transform:
		var next := Transform.new()
		next.origin = rect(at, Vector2i(extent.y, extent.x) if quarter & 1 else extent).position
		next.turn = (turn + quarter) & 3
		next.size = extent
		return next

func _rng(salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/%s" % [seed_value, salt]).hash()
	return rng

func _noise(salt: String, grain: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 2
	noise.seed = ("%d/%s" % [seed_value, salt]).hash() & 0x7fffffff
	noise.frequency = 1.0 / maxf(grain, 1.0)
	return noise

## A cell given as numbers, a point's name or "PREFAB.spot".
func _cell(value: Variant) -> Vector2i:
	return Vector2i(_at(value).round())

func _at(value: Variant) -> Vector2:
	if value is Array and value.size() >= 2: return Vector2(float(value[0]), float(value[1]))
	if value is String:
		if _spots.has(value): return _spots[value]
		if _layout.get("points", {}).has(value): return _at(_layout.points[value])
	problems.append("Unknown place: " + str(value))
	return Vector2.ZERO

static func _pair(value: Variant) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1]))

## Collects the content of the layout and of every prefab in it.
func _expand(source: Dictionary, frame: Transform, name: String, group: String, without := []) -> void:
	var rng := _rng("expand/%s/%s" % [name, frame.origin])
	for spot: String in source.get("spots", {}): _spots[name + "." + spot] = frame.spot(_at(source.spots[spot]))
	for index in source.get("prefabs", []).size():
		var part: Dictionary = source.prefabs[index]
		if not _prefabs.has(part.prefab):
			problems.append("Unknown prefab: " + str(part.prefab))
			continue
		var prefab: Dictionary = _prefabs[part.prefab]
		var called := str(part.get("name", "%s%s#%d" % [name + "/" if not name.is_empty() else "", part.prefab, index]))
		var inner := frame.inside(_cell(part.at), int(part.get("turn", 0)) & 3, _pair(prefab.size))
		if prefab.has("lines"): _yards.append(Rect2i(inner.origin, Vector2i(inner.size.y, inner.size.x) if inner.turn & 1 else inner.size))
		_expand(prefab, inner, called, part.get("group", group), part.get("without", []))
	for ground: Dictionary in source.get("ground", []): _grounds.append(_moved(ground, frame, group))
	for list: String in _areas:
		for area: Dictionary in source.get(list, []): _areas[list].append(_moved(area, frame, group))
	for area: Array in source.get("keep", []):
		var free := frame.rect(Vector2i(int(area[0]), int(area[1])), Vector2i(int(area[2]), int(area[3])))
		_keep_rect(free)
	for entry: Array in source.get("place", []):
		var about: Dictionary = entry[4] if entry.size() > 4 else {}
		if entry[0] in without: continue
		var choice: PackedStringArray = str(entry[0]).split("|")
		var template := choice[rng.randi() % choice.size()]
		var turn := int(entry[3]) if entry.size() > 3 else 0
		if turn < 0: turn = rng.randi() % 4
		if rng.randf() >= float(about.get("chance", 1.0)): continue
		_item(template, Vector2i(int(entry[1]), int(entry[2])), turn, frame, about.get("group", group), about, name)
	for line: Dictionary in source.get("lines", []): _line(line, frame, group, name, rng)
	for index in source.get("clutter", []).size():
		var clutter: Dictionary = source.clutter[index]
		_clutter.append({"pieces": clutter.pieces, "count": int(clutter.count), "salt": "clutter/%s/%d/%s" % [name, index, frame.origin], "group": group,
			"rect": frame.rect(Vector2i(int(clutter.rect[0]), int(clutter.rect[1])), Vector2i(int(clutter.rect[2]), int(clutter.rect[3])))})
	for light: Dictionary in source.get("lights", []):
		var lamp := light.duplicate()
		lamp.at = frame.spot(_at(light.at))
		_lights.append(lamp)
	for effect: Dictionary in source.get("effects", []):
		var flame := effect.duplicate()
		flame.at = frame.spot(_at(effect.at))
		_effects.append(flame)

## An area of a prefab in map cells.
func _moved(area: Dictionary, frame: Transform, group: String) -> Dictionary:
	var moved := area.duplicate()
	if not group.is_empty() and not moved.has("group"): moved.group = group
	if frame.size == Vector2i.ZERO: return moved
	if area.has("rect"):
		var rect := frame.rect(Vector2i(int(area.rect[0]), int(area.rect[1])), Vector2i(int(area.rect[2]), int(area.rect[3])))
		moved.rect = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
	elif area.has("center"):
		var middle := frame.spot(_at(area.center))
		moved.center = [middle.x, middle.y]
		if area.radius is Array and frame.turn & 1: moved.radius = [area.radius[1], area.radius[0]]
	elif area.has("path"):
		moved.path = area.path.map(func(point: Array) -> Array:
			var spot := frame.spot(Vector2(point[0], point[1]))
			return [spot.x, spot.y] + point.slice(2))
	if area.has("except"): moved["except"] = area["except"].map(func(out: Dictionary) -> Dictionary: return _moved(out, frame, ""))
	return moved

func _item(template: String, at: Vector2i, turn: int, frame: Transform, group: String, about: Dictionary, source: String) -> void:
	if not _table.has(template):
		problems.append("Unknown scenery: " + template)
		return
	var mirror := int(about.get("mirror", 0))
	var area := frame.rect(at, _shape(template, turn * 4 + mirror).size)
	_items.append({"template": template, "x": area.position.x, "y": area.position.y, "mr": ((turn + frame.turn) & 3) * 4 + mirror, "group": group, "over": about.get("over", false), "source": source, "name": about.get("name", "")})

## Fence or wall pieces along a path of cells: straight ones look along x at
## turn 0, a corner joins west and north at turn 0.
func _line(line: Dictionary, frame: Transform, group: String, name: String, rng: RandomNumberGenerator) -> void:
	var path: Array = line.path.map(func(point: Variant) -> Vector2i: return _pair(point))
	var gaps: Array = line.get("gaps", []).map(func(point: Variant) -> Vector2i: return _pair(point))
	var closed: bool = path.size() > 3 and path[0] == path[-1]
	var pieces: PackedStringArray = str(line.piece).split("|")
	var length: int = _shape(pieces[0], 0).size.x
	var broken := float(line.get("broken", 0.0))
	var corner := str(line.get("corner", ""))
	for index in path.size() - 1:
		var from: Vector2i = path[index]
		var to: Vector2i = path[index + 1]
		var step := (to - from).sign()
		if step.x != 0 and step.y != 0:
			problems.append("A line of %s is not straight" % line.piece)
			return
		var first := 1 if index > 0 or closed else 0
		var last := maxi(absi(to.x - from.x), absi(to.y - from.y)) - (1 if index < path.size() - 2 or closed else 0)
		var at := first
		while at + length - 1 <= last:
			var a := from + step * at
			var b := from + step * (at + length - 1)
			var cell := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
			at += length
			var open := false
			for i in length:
				if (a + step * i) in gaps: open = true
			if open or rng.randf() < broken: continue
			_item(pieces[rng.randi() % pieces.size()], cell, (0 if step.x != 0 else 1) + (2 if rng.randf() < 0.5 and not line.has("face") else int(line.get("face", 0))), frame, group, {"over": true}, name)
		if corner.is_empty() or (index == path.size() - 2 and not closed) or to in gaps: continue
		var next: Vector2i = path[index + 2] if index < path.size() - 2 else path[1]
		var arms := [-step, (next - to).sign()]
		for turn in 4:
			var reach: Array = [Vector2i(-1, 0), Vector2i(0, 1)]
			for i in turn: reach = reach.map(func(arm: Vector2i) -> Vector2i: return Vector2i(arm.y, -arm.x))
			if arms.has(reach[0]) and arms.has(reach[1]):
				_item(corner, to, turn, frame, group, {"over": true}, name)
				break

# --- Ground -----------------------------------------------------------------

func corner(x: int, y: int) -> int:
	return tiles[y * (w + 1) + x]

## Depth of every tile corner inside an area, in cells, negative outside.
func _field(area: Dictionary, salt: String) -> PackedFloat32Array:
	var field := PackedFloat32Array()
	field.resize((w + 1) * (h + 1))
	var ragged := float(area.get("ragged", 1.0))
	if area.has("path"):
		field.fill(-1000.0)
		for point: Vector3 in _curve(area.path, float(area.get("width", 2.0)), float(area.get("wobble", 0.0)), salt):
			var reach := point.z + ragged + 3.0
			for y in range(maxi(0, ceili(point.y - reach)), mini(h, floori(point.y + reach)) + 1):
				for x in range(maxi(0, ceili(point.x - reach)), mini(w, floori(point.x + reach)) + 1):
					var depth := point.z - Vector2(x, y).distance_to(Vector2(point.x, point.y))
					if depth > field[y * (w + 1) + x]: field[y * (w + 1) + x] = depth
	else:
		var middle := Vector2.ZERO
		var radius := Vector2.ONE
		var rect := Rect2(0, 0, w, h)
		if area.has("center"):
			# Corners of the centre cell lie half a cell around its middle.
			middle = _at(area.center) + Vector2(0.5, 0.5)
			radius = Vector2(area.radius[0], area.radius[1]) if area.radius is Array else Vector2.ONE * float(area.radius)
		elif area.has("rect"): rect = Rect2(area.rect[0], area.rect[1], area.rect[2], area.rect[3])
		var sides: Array = area.get("sides", [])
		var deep := float(area.get("depth", 4.0))
		for y in h + 1:
			for x in w + 1:
				var depth := 1000.0
				if area.has("center"):
					var off := (Vector2(x, y) - middle) / radius
					depth = (1.0 - off.length()) * minf(radius.x, radius.y)
				elif area.has("rect"): depth = minf(minf(x - rect.position.x, rect.end.x - x), minf(y - rect.position.y, rect.end.y - y)) + 0.01
				elif not sides.is_empty():
					depth = -1000.0
					if "w" in sides: depth = maxf(depth, deep - x)
					if "e" in sides: depth = maxf(depth, deep - (w - x))
					if "s" in sides: depth = maxf(depth, deep - y)
					if "n" in sides: depth = maxf(depth, deep - (h - y))
				field[y * (w + 1) + x] = depth
	if ragged > 0.0 and not (area.has("rect") and not area.has("ragged")):
		var noise := _noise(salt, float(area.get("grain", 6.0)))
		for y in h + 1:
			for x in w + 1:
				var at := y * (w + 1) + x
				if field[at] > -900.0 and field[at] < 900.0: field[at] += noise.get_noise_2d(x, y) * 2.0 * ragged
	var excepted: Array = area.get("except", [])
	for index in excepted.size():
		var out := _field(excepted[index], "%s/except%d" % [salt, index])
		for at in field.size(): field[at] = minf(field[at], -out[at])
	return field

## The field of a mass: clearings taken out of it, and its share in drifts.
func _mass_field(mass: Dictionary, salt: String) -> PackedFloat32Array:
	var field := _field(mass, salt)
	if not mass.get("tight", false):
		if _clearings.is_empty():
			_clearings.resize(field.size())
			_clearings.fill(-1000.0)
			var clearings: Array = _areas.clearings
			for index in clearings.size():
				var open := _field(clearings[index], "clearing%d" % index)
				for at in field.size(): _clearings[at] = maxf(_clearings[at], open[at])
		for at in field.size(): field[at] = minf(field[at], -_clearings[at])
	var share := float(mass.get("share", 1.0))
	if share >= 1.0: return field
	var grain := float(mass.get("drift", 10.0))
	var noise := _noise(salt + "/share", grain)
	var values := PackedFloat32Array()
	for at in field.size():
		if field[at] > 0.0: values.append(noise.get_noise_2d(at % (w + 1), at / (w + 1)))
	if values.is_empty(): return field
	values.sort()
	var limit := values[clampi(int(values.size() * (1.0 - share)), 0, values.size() - 1)]
	for at in field.size(): field[at] = minf(field[at], (noise.get_noise_2d(at % (w + 1), at / (w + 1)) - limit) * grain)
	return field

## Samples of a winding path every half cell: x, y, half width.
func _curve(path: Array, width: float, wobble: float, salt: String) -> PackedVector3Array:
	var points: Array[Vector3] = []
	for point: Variant in path:
		var at := _at(point) + Vector2(0.5, 0.5)
		points.append(Vector3(at.x, at.y, (float(point[2]) if point is Array and point.size() > 2 else width) * 0.5))
	var result := PackedVector3Array()
	var noise := _noise(salt + "/wobble", 9.0)
	for i in points.size() - 1:
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 2, points.size() - 1)]
		var steps := maxi(2, ceili(Vector2(points[i].x, points[i].y).distance_to(Vector2(points[i + 1].x, points[i + 1].y)) * 2.0))
		for step in steps + (1 if i == points.size() - 2 else 0):
			var at := points[i].cubic_interpolate(points[i + 1], before, after, step / float(steps))
			# The ends stay where the designer put them.
			var ease_in := minf(1.0, minf(result.size(), (points.size() - 1 - i) * steps - step) * 0.15)
			result.append(Vector3(at.x + noise.get_noise_2d(at.x, at.y) * 2.0 * wobble * ease_in, at.y + noise.get_noise_2d(at.x + 500.0, at.y) * 2.0 * wobble * ease_in, maxf(at.z, 0.1)))
	return result

## Marks the share of an area where slow noise is highest.
func _drift(field: PackedFloat32Array, share: float, grain: float, salt: String) -> PackedByteArray:
	var chosen := PackedByteArray()
	chosen.resize(field.size())
	if share <= 0.0: return chosen
	var noise := _noise(salt, grain)
	var values := PackedFloat32Array()
	var all := PackedFloat32Array()
	all.resize(field.size())
	for at in field.size():
		if field[at] <= 0.0: continue
		all[at] = noise.get_noise_2d(at % (w + 1), at / (w + 1))
		values.append(all[at])
	if values.is_empty(): return chosen
	values.sort()
	var limit := values[clampi(int(values.size() * (1.0 - share)), 0, values.size() - 1)]
	for at in field.size(): chosen[at] = 1 if field[at] > 0.0 and all[at] >= limit else 0
	return chosen

func _paint(area: Dictionary, field: PackedFloat32Array, salt: String) -> void:
	for at in field.size():
		if field[at] > 0.0: tiles[at] = int(area.kind)
	var mix: Array = area.get("mix", [])
	for index in mix.size():
		var chosen := _drift(field, float(mix[index].share), float(mix[index].get("grain", 10.0)), "%s/mix%d" % [salt, index])
		for at in field.size():
			if chosen[at]: tiles[at] = int(mix[index].kind)

func _ground() -> void:
	_paint(_layout.get("base", {"kind": 2}), _field({}, "base"), "base")
	var zones: Array = _areas.zones
	for index in zones.size(): _paint(zones[index], _field(zones[index], "zone%d" % index), "zone%d" % index)
	var masses: Array = _areas.masses
	for index in masses.size():
		var under: Array = _styles.get(masses[index].get("style", ""), {}).get("ground", [])
		if under.is_empty(): continue
		var chosen := _drift(_mass_field(masses[index], "mass%d" % index), float(under[1]), 5.0, "under%d" % index)
		for at in chosen.size():
			if chosen[at]: tiles[at] = int(under[0])
	var water: Array = _areas.water
	var fields: Array[PackedFloat32Array] = []
	for index in water.size(): fields.append(_field(water[index], "water%d" % index))
	for index in water.size():
		var shore: Dictionary = water[index].get("shore", {})
		if shore.is_empty(): continue
		var near := fields[index].duplicate()
		for at in near.size(): near[at] += float(shore.get("width", 1.0))
		var chosen := _drift(near, float(shore.get("share", 0.7)), 5.0, "shore%d" % index)
		for at in near.size():
			if chosen[at] and near[at] > 0.0: tiles[at] = int(shore.kind)
	for index in water.size():
		for at in fields[index].size():
			if fields[index][at] > 0.0: tiles[at] = int(water[index].get("kind", WATER))
	for index in _grounds.size():
		var patch: Dictionary = _grounds[index]
		var field := _field(patch, "ground%d" % index)
		var chosen := _drift(field, float(patch.get("share", 1.0)), float(patch.get("mottle", 3.0)), "ground%d/share" % index)
		for at in field.size():
			if chosen[at] and (tiles[at] not in LIQUID or patch.get("fill", false)): tiles[at] = int(patch.kind)
	var paths: Array = _layout.get("roads", [])
	for index in paths.size(): _road(paths[index], index)

## A road is a chain of painted corners about its middle line; a width of one
## is a single line of corners, as on the original maps.
func _road(road: Dictionary, index: int) -> void:
	var curve := _curve(road.path, float(road.get("width", 1.0)), float(road.get("wobble", 0.6)), "road%d" % index)
	var noise := _noise("road%d/share" % index, 4.0)
	var share := float(road.get("share", 1.0))
	var clear := float(road.get("clear", 1.3))
	var before := Vector2i(-1, -1)
	for point: Vector3 in curve:
		var middle := Vector2(point.x, point.y)
		var reach := point.z + clear
		for y in range(maxi(0, floori(point.y - reach - 1)), mini(h - 1, ceili(point.y + reach)) + 1):
			for x in range(maxi(0, floori(point.x - reach - 1)), mini(w - 1, ceili(point.x + reach)) + 1):
				var off := Vector2(x + 0.5, y + 0.5).distance_to(middle)
				if off <= reach: keep[y * w + x] = maxi(keep[y * w + x], BARE if off <= maxf(point.z, 1.0) else OPEN)
				if off <= maxf(point.z, 1.0): ways[y * w + x] = maxi(ways[y * w + x], 2 if off <= 0.72 else 1)
		var kind := int(road.get("kind", 6))
		if kind < 0 or (share < 1.0 and noise.get_noise_2d(point.x, point.y) * 0.5 + 0.5 > share): continue
		var nearest := Vector2i(middle.round())
		# Corners joined side by side, so that the road never breaks up.
		_road_corner(nearest, kind)
		if before.x >= 0 and before.x != nearest.x and before.y != nearest.y: _road_corner(Vector2i(before.x, nearest.y), kind)
		before = nearest
		var half := point.z - 0.5
		if half <= 0.0: continue
		for y in range(ceili(point.y - half), floori(point.y + half) + 1):
			for x in range(ceili(point.x - half), floori(point.x + half) + 1):
				if Vector2(x, y).distance_to(middle) <= half: _road_corner(Vector2i(x, y), kind)

func _road_corner(at: Vector2i, kind: int) -> void:
	if at.x < 0 or at.y < 0 or at.x > w or at.y > h: return
	if tiles[at.y * (w + 1) + at.x] in LIQUID: return
	tiles[at.y * (w + 1) + at.x] = kind
	painted[at.y * (w + 1) + at.x] = true

## Dry ground a corner wide between water shows as a path a cell wide that
## nobody can walk. It goes under, or becomes a whole cell where a road is
## painted on it. Tells whether anything changed.
func _firm_shores() -> bool:
	var changed := false
	for round_ in 6:
		var again := false
		for y in h + 1:
			for x in w + 1:
				if corner(x, y) in LIQUID: continue
				for side: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
					var other := Vector2i(x, y) + side
					if other.x > w or other.y > h or corner(other.x, other.y) in LIQUID: continue
					var across := Vector2i(side.y, side.x)
					if _dry_cell(x, y) or _dry_cell(x - across.x, y - across.y): continue
					again = true
					var here := y * (w + 1) + x
					var there := other.y * (w + 1) + other.x
					if painted.has(here) or painted.has(there):
						var beside := across if x + across.x <= w and y + across.y <= h else -across
						for at: int in [here, there]: tiles[at + beside.y * (w + 1) + beside.x] = tiles[here] if painted.has(here) else tiles[there]
						continue
					var lost := here if _dry_cells_at(x, y) <= _dry_cells_at(other.x, other.y) else there
					tiles[lost] = _liquid_near(lost % (w + 1), lost / (w + 1))
					if lost == here: break
				if corner(x, y) in LIQUID or painted.has(y * (w + 1) + x) or _dry_cells_at(x, y) > 0: continue
				again = true
				tiles[y * (w + 1) + x] = _liquid_near(x, y)
		if not again: break
		changed = true
	return changed

func _dry_cell(x: int, y: int) -> bool:
	return _inside(x, y) and not _wet(x, y)

func _dry_cells_at(x: int, y: int) -> int:
	return int(_dry_cell(x, y)) + int(_dry_cell(x - 1, y)) + int(_dry_cell(x, y - 1)) + int(_dry_cell(x - 1, y - 1))

func _liquid_near(x: int, y: int) -> int:
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var at := Vector2i(x, y) + step
		if at.x >= 0 and at.y >= 0 and at.x <= w and at.y <= h and corner(at.x, at.y) in LIQUID: return corner(at.x, at.y)
	return WATER

## Every cell's four kinds must be one the tileset can blend. A corner that
## breaks a cell takes a neighbour's kind.
func _legalise() -> bool:
	var tileset := _profile.terrain_tiles
	if tileset == null:
		tileset = ELTileSet.new()
		if not tileset.load_file(_profile.file("Resources/tileset.tsr")): return false
		_profile.terrain_tiles = tileset
	var known := {}
	for round_ in 8:
		var changed := false
		for y in h:
			for x in w:
				var at := y * (w + 1) + x
				var places := [at, at + 1, at + w + 2, at + w + 1]
				var corners: Array[int] = []
				for place: int in places: corners.append(tiles[place])
				var key := corners[0] | corners[1] << 8 | corners[2] << 16 | corners[3] << 24
				if not known.has(key): known[key] = _blends(tileset, corners)
				if known[key]: continue
				changed = true
				var odd := 0
				for i in 4:
					if corners.count(corners[i]) < corners.count(corners[odd]): odd = i
				tiles[places[odd]] = corners[(odd + 1) % 4]
		if not changed: return true
	return true

static func _blends(tileset: ELTileSet, corners: Array[int]) -> bool:
	for turn in 4:
		var turned: Array[int] = []
		for i in 4: turned.append(corners[(i + turn) % 4])
		if tileset.plan(turned, 0).is_empty(): return false
	return true

# --- Scenery ----------------------------------------------------------------

func _shape(template: String, mr: int) -> Dictionary:
	var key := "%s/%d" % [template, mr]
	if not _shapes.has(key): _shapes[key] = ELAdventureGrid.footprint(_table.get(template, {}), mr)
	return _shapes[key]

func _inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h

func _wet(x: int, y: int) -> bool:
	return corner(x, y) in LIQUID or corner(x + 1, y) in LIQUID or corner(x, y + 1) in LIQUID or corner(x + 1, y + 1) in LIQUID

func _keep_rect(area: Rect2i, state := OPEN) -> void:
	for y in range(maxi(area.position.y, 0), mini(area.end.y, h)):
		for x in range(maxi(area.position.x, 0), mini(area.end.x, w)): keep[y * w + x] = maxi(keep[y * w + x], state)

## The rows of the building tables, for footprints.
func _building_row(group: String, name: String) -> Dictionary:
	if group == "buildings" or group == "signs" or group == "corpses": return _profile.table("AdditionalBuildings").get(name, {})
	var table := _profile.table({"mines": "ResourceMine", "piles": "ResourceCut", "shops": "NewBuildings"}.get(group, ""))
	for key: Variant in table:
		if str(table[key].get("Name", "")) == name or str(key) == name: return table[key]
	return {}

func _type_of(group: String, item: Dictionary) -> String:
	match group:
		"mines": return "Mine.FF" if item.type == "flames" else "Mine.%s.%s" % ["Root" if item.type == "herbs" else "Ruby", item.get("colour", "Green")]
		"piles": return str(CUTS[item.type]) + str(int(item.get("size", 1)))
		"shops": return str(item.get("kind", "CommonZoo"))
		"signs": return "StoneSign" if item.get("stone", false) else "Sign"
		"corpses": return "Corpse"
	return str(item.get("type", ""))

func _size_of(group: String, item: Dictionary) -> Vector2i:
	if group == "actors": return Vector2i.ONE
	if group == "forts": return Vector2i(5, 5)
	var definition := _definition(group, item)
	return ELAdventureGrid.footprint(definition, int(item.get("turn", 0)) * 4).size

func _definition(group: String, item: Dictionary) -> Dictionary:
	var row := _building_row(group, _type_of(group, item))
	if row.is_empty(): problems.append("Unknown building: " + _type_of(group, item))
	return row

## Room round everything a hero talks to, fights or uses.
func _reserve() -> void:
	for group: String in ["actors", "mines", "piles", "shops", "signs", "buildings", "corpses", "forts"]:
		for item: Dictionary in _layout.get(group, []):
			var at := _cell(item.at)
			var size := _size_of(group, item)
			var ring := int(item.get("room", 1))
			_keep_rect(Rect2i(at - Vector2i.ONE * ring, size + Vector2i.ONE * ring * 2), BARE)
			_keep_rect(Rect2i(at, size), BARE)
			# No tree between a figure and the standing camera south of it.
			if group == "actors": _keep_rect(Rect2i(at.x - 1, at.y - 3, 3, 3))
			if group != "actors":
				for y in size.y:
					for x in size.x:
						if _inside(at.x + x, at.y + y): taken[(at.y + y) * w + at.x + x] = FIXED
	for name: String in _layout.get("points", {}): _keep_rect(Rect2i(_cell(_layout.points[name]), Vector2i.ONE))

## A low bush on the bank of a river sinks into the slope, and its cell would
## be closed for no reason anyone can see. Reeds stand out of it.
func _on_bank(template: String, x: int, y: int) -> String:
	if not template in SINKING: return template
	for v in range(-1, 2):
		for u in range(-1, 2):
			if _inside(x + u, y + v) and _wet(x + u, y + v): return "ei:reeds" if (x + y) % 2 == 0 else "ei:rushes"
	return template

func _add(template: String, x: int, y: int, mr: int, state: int, group := "", mass := "", name := "") -> void:
	if state == LOOSE: template = _on_bank(template, x, y)
	var shape := _shape(template, mr)
	for cell: Vector2i in shape.cells:
		if _inside(x + cell.x, y + cell.y): taken[(y + cell.y) * w + x + cell.x] = maxi(taken[(y + cell.y) * w + x + cell.x], state)
	objects.append({"template": template, "x": x, "y": y, "mr": mr, "state": state, "group": group, "mass": mass, "name": name})
	if not group.is_empty():
		if not _groups.has(group): _groups[group] = []
		_groups[group].append(objects.size() - 1)

func _put_bridges() -> void:
	for bridge: Dictionary in _layout.get("bridges", []):
		var from := _cell(bridge.from)
		var to := _cell(bridge.to)
		var step := (to - from).sign()
		if step.x != 0 and step.y != 0:
			problems.append("A bridge must follow one axis")
			continue
		var length := maxi(absi(to.x - from.x), absi(to.y - from.y))
		var across := Vector2i(1, 0) if step.x == 0 else Vector2i(0, 1)
		if bridge.has("whole"):
			var turn := 0 if step.x == 0 else 1
			var size: Vector2i = _shape(str(bridge.whole), turn * 4).size
			_add(str(bridge.whole), floori((from.x + to.x + 1 - size.x) * 0.5), floori((from.y + to.y + 1 - size.y) * 0.5), turn * 4, FIXED)
			for i in length + 1:
				var lane := from + step * i
				roads[lane.y * w + lane.x] = 6
				keep[lane.y * w + lane.x] = BARE
			continue
		for i in length + 1:
			var at := from + step * i
			var end := i == 0 or i == length
			# The abutment slopes down towards north at turn 0.
			var turn := 0 if step.x == 0 else 1
			if end: turn = {Vector2i(0, 1): 0, Vector2i(1, 0): 1, Vector2i(0, -1): 2, Vector2i(-1, 0): 3}[step if i == length else -step]
			_add(str(bridge.get("abutment", "Bridge_02")) if end else str(bridge.get("pier", "Bridge_01")), at.x - across.x, at.y - across.y, turn * 4, FIXED)
			keep[at.y * w + at.x] = BARE

func _put_fixed(item: Dictionary) -> void:
	var shape := _shape(item.template, item.mr)
	if item.x < 0 or item.y < 0 or item.x + shape.size.x > w or item.y + shape.size.y > h:
		notes.append("%s of %s lies outside the map" % [item.template, item.source])
		return
	if not item.over:
		for cell: Vector2i in shape.cells:
			var at: int = (item.y + cell.y) * w + item.x + cell.x
			if taken[at] == FIXED:
				notes.append("%s at %d,%d (%s) stands in something" % [item.template, item.x, item.y, item.source])
				break
			if _wet(item.x + cell.x, item.y + cell.y):
				notes.append("%s at %d,%d (%s) stands in water" % [item.template, item.x, item.y, item.source])
				break
	_add(item.template, item.x, item.y, item.mr, FIXED, item.group, "", item.name)

## Figures and things of use that a placed piece covers.
func _look_round() -> void:
	for item: Dictionary in _layout.get("actors", []):
		if item.get("hidden", false): continue
		var at := _cell(item.at)
		if _inside(at.x, at.y) and taken[at.y * w + at.x] == FIXED: notes.append("%s stands in scenery" % item.name)

func _put_clutter() -> void:
	for clutter: Dictionary in _clutter:
		var rng := _rng(clutter.salt)
		var area: Rect2i = clutter.rect
		var left: int = clutter.count
		for attempt in clutter.count * 12:
			if left <= 0: break
			var template := str(clutter.pieces[rng.randi() % clutter.pieces.size()])
			if not _table.has(template):
				problems.append("Unknown scenery: " + template)
				break
			var mr := (rng.randi() % 4) * 4
			var at := Vector2i(rng.randi_range(area.position.x, area.end.x - 1), rng.randi_range(area.position.y, area.end.y - 1))
			if not _fits(template, at, mr, 0.0, "land"): continue
			_add(template, at.x, at.y, mr, FIXED, clutter.group)
			left -= 1

## Whether a piece may stand somewhere: its blocking cells off the kept ways
## and off fixed things, and at most `overlap` of them on other scenery.
func _fits(template: String, at: Vector2i, mr: int, overlap: float, ground: String) -> bool:
	var shape := _shape(template, mr)
	var size: Vector2i = shape.size
	if at.x < 0 or at.y < 0 or at.x + size.x > w or at.y + size.y > h: return false
	var over := 0
	var cells: Array[Vector2i] = shape.cells
	if cells.is_empty(): cells = [Vector2i.ZERO]
	var dry := 0
	for cell: Vector2i in cells:
		var x := at.x + cell.x
		var y := at.y + cell.y
		if keep[y * w + x] == BARE or (keep[y * w + x] == OPEN and not shape.cells.is_empty()): return false
		if taken[y * w + x] == FIXED: return false
		if taken[y * w + x] == LOOSE: over += 1
		if not _wet(x, y): dry += 1
	if _covers(template, at, mr): return false
	if ground == "land" and dry < cells.size(): return false
	if ground == "water" and dry > 0: return false
	if ground == "shore" and (dry == cells.size() or dry == 0): return false
	return over <= cells.size() * overlap

## Whether a piece would stand between the camera and a way, a figure or goods.
func _covers(template: String, at: Vector2i, mr: int) -> bool:
	var turns: Array = hides().get(template, [])
	if turns.is_empty(): return false
	var hidden: Array = turns[mr >> 2]
	for i in range(0, hidden.size(), 2):
		var x := at.x + int(hidden[i])
		var y := at.y + int(hidden[i + 1])
		if _inside(x, y) and keep[y * w + x] == BARE: return true
	return false

static func _pick(pieces: Array, rng: RandomNumberGenerator) -> String:
	return str(pieces[rng.randi() % pieces.size()])

## Fills an area with a style's pieces: big ones first and in the middle,
## smaller ones towards the edge, undergrowth over the rim.
func _put_mass(mass: Dictionary, index: int) -> void:
	var style: Dictionary = _styles.get(mass.get("style", ""), {})
	if style.is_empty():
		problems.append("Unknown style: " + str(mass.get("style", "")))
		return
	var salt := "mass%d" % index
	var rng := _rng(salt)
	var field := _mass_field(mass, salt)
	var density := float(mass.get("density", 1.0))
	var ground := str(style.get("on", "land"))
	var group := str(mass.get("group", ""))
	var order: Array[Vector3] = []
	for y in h:
		for x in w:
			var at := y * (w + 1) + x
			var depth := (field[at] + field[at + 1] + field[at + w + 1] + field[at + w + 2]) * 0.25
			if depth > -2.0: order.append(Vector3(x, y, depth))
	var inside := {}
	for cell: Vector3 in order:
		if cell.z > 0.0: inside[Vector2i(int(cell.x), int(cell.y))] = true
	var keyed: Array = order.map(func(cell: Vector3) -> Array: return [-minf(cell.z, 3.0) + rng.randf() * 2.5, cell])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for tier: Dictionary in style.get("tiers", []):
		var overlap := float(tier.get("overlap", 0.0))
		var spill := float(tier.get("spill", 0.12))
		var chance := float(tier.get("density", 1.0)) * density
		for entry: Array in keyed:
			var cell: Vector3 = entry[1]
			if cell.z <= 0.0 or rng.randf() > chance: continue
			var template := _pick(tier.pieces, rng)
			if not _table.has(template):
				problems.append("Unknown scenery: " + template)
				return
			var mr := (rng.randi() % 4) * 4 if tier.get("turns", true) else 0
			var shape := _shape(template, mr)
			var at: Vector2i = Vector2i(int(cell.x), int(cell.y)) - shape.size / 2
			var out := 0
			for part: Vector2i in shape.cells:
				if not inside.has(at + part): out += 1
			if out > shape.cells.size() * spill or not _fits(template, at, mr, overlap, ground): continue
			_add(template, at.x, at.y, mr, LOOSE, group, salt)
	if mass.get("tight", false):
		# No cell of the wall may stay open: heroes slip between corners.
		for cell: Vector2i in inside:
			var at := cell.y * w + cell.x
			if taken[at] == FREE and keep[at] == 0 and not _wet(cell.x, cell.y):
				var template := _pick(style.plug, rng)
				var mr := (rng.randi() % 4) * 4
				# Low stones where a tall one would hide the way north of it.
				for other: String in [template] + style.get("curb", []):
					var turn := 0
					while turn < 16 and _covers(other, cell, (mr + turn) & 15): turn += 4
					if turn == 16: continue
					template = other
					mr = (mr + turn) & 15
					break
				_add(template, cell.x, cell.y, mr, FIXED, group, salt)
	var fringe: Dictionary = style.get("fringe", {})
	if fringe.is_empty(): return
	for entry: Array in keyed:
		var cell: Vector3 = entry[1]
		if cell.z > 0.6 or cell.z < -float(fringe.get("reach", 1.2)) or rng.randf() > float(fringe.get("density", 0.4)) * minf(density, 1.0): continue
		var template := _pick(fringe.pieces, rng)
		var mr := (rng.randi() % 4) * 4
		var at := Vector2i(int(cell.x), int(cell.y))
		if _fits(template, at, mr, float(fringe.get("overlap", 0.5)), ground): _add(template, at.x, at.y, mr, LOOSE, group, salt)

func _put_scatter(scatter: Dictionary, index: int) -> void:
	var salt := "scatter%d" % index
	var rng := _rng(salt)
	var pieces: Array = scatter.get("pieces", _styles.get(scatter.get("style", ""), {}).get("low", []))
	if pieces.is_empty():
		problems.append("Scatter without pieces")
		return
	for template: String in pieces:
		if not _table.has(template):
			problems.append("Unknown scenery: " + template)
			return
	var field := _field(scatter, salt)
	var chosen := _drift(field, float(scatter.get("share", 1.0)), float(scatter.get("drift", 7.0)), salt + "/drift")
	var density := float(scatter.get("density", 0.1))
	var ground := str(scatter.get("on", "land"))
	var kinds: Array = scatter.get("kinds", []).map(func(kind: Variant) -> int: return int(kind))
	for y in h:
		for x in w:
			if not chosen[y * (w + 1) + x] or rng.randf() >= density: continue
			if not kinds.is_empty() and corner(x, y) not in kinds: continue
			var template := _pick(pieces, rng)
			var mr := (rng.randi() % 4) * 4
			if _fits(template, Vector2i(x, y), mr, float(scatter.get("overlap", 0.0)), ground): _add(template, x, y, mr, LOOSE, str(scatter.get("group", "")), salt)

# --- Ways --------------------------------------------------------------------

func _closed(at: int) -> bool:
	return taken[at] != FREE or (_wet(at % w, at / w) and roads[at] < 5)

## Everything that is used must be reachable: scattered scenery (never walls
## or what the designer placed) gives way where it closes a spot.
func _open_ways() -> void:
	var starts := _starts()
	if starts.is_empty(): return
	var tight := _tight_masses()
	var cost := _costs(tight)
	var from := _flood(starts, cost)
	var cleared := {}
	for group: String in ["actors", "mines", "piles", "shops", "signs", "buildings", "corpses", "forts"]:
		for item: Dictionary in _layout.get(group, []):
			if item.get("remote", false) or item.get("hidden", false): continue
			var area := Rect2i(_cell(item.at), _size_of(group, item)).grow(1)
			var best := -1
			for y in range(area.position.y, area.end.y):
				for x in range(area.position.x, area.end.x):
					if _inside(x, y) and from.spent[y * w + x] >= 0 and (best < 0 or from.spent[y * w + x] < from.spent[best]): best = y * w + x
			if best < 0:
				notes.append("%s at %s cannot be reached" % [item.get("name", item.get("mob", group)), item.at])
				continue
			while best >= 0:
				if cost[best] == 1: cleared[best] = true
				best = from.back[best]
	if cleared.is_empty(): return
	var kept: Array[Dictionary] = []
	for object: Dictionary in objects:
		var stays := true
		if object.state == LOOSE and not tight.has(object.mass):
			for cell: Vector2i in _shape(object.template, object.mr).cells:
				if cleared.has((object.y + cell.y) * w + object.x + cell.x): stays = false
		if stays: kept.append(object)
	notes.append("%d pieces of scenery gave way to paths" % (objects.size() - kept.size()))
	objects = kept
	_groups.clear()
	for index in objects.size():
		if objects[index].group.is_empty(): continue
		if not _groups.has(objects[index].group): _groups[objects[index].group] = []
		_groups[objects[index].group].append(index)

## Where the player's hero sets out and where the links lead.
func _starts() -> Array[Vector2i]:
	var starts: Array[Vector2i] = []
	for actor: Dictionary in _layout.get("actors", []):
		if int(actor.get("player", 0)) == 1:
			starts.append(_cell(actor.at))
			break
	if starts.is_empty(): return starts
	for link: Array in _layout.get("links", []): starts.append(_cell(link[1]))
	return starts

func _tight_masses() -> Dictionary:
	var tight := {}
	var masses: Array = _areas.masses
	for index in masses.size():
		if masses[index].get("tight", false): tight["mass%d" % index] = true
	return tight

## Cost of a cell: 0 free, 1 scenery that may go, 2 never.
func _costs(tight: Dictionary) -> PackedByteArray:
	var cost := PackedByteArray()
	cost.resize(w * h)
	for at in w * h: cost[at] = 2 if _wet(at % w, at / w) or taken[at] == FIXED else 0
	for object: Dictionary in objects:
		for cell: Vector2i in _shape(object.template, object.mr).cells:
			if not _inside(object.x + cell.x, object.y + cell.y): continue
			var at: int = (object.y + cell.y) * w + object.x + cell.x
			cost[at] = maxi(cost[at], 2 if object.state == FIXED or tight.has(object.mass) else 1)
	for bridge: Dictionary in _layout.get("bridges", []):
		var from := _cell(bridge.from)
		var to := _cell(bridge.to)
		for i in maxi(absi(to.x - from.x), absi(to.y - from.y)) + 1:
			var lane := from + (to - from).sign() * i
			cost[lane.y * w + lane.x] = 0
	return cost

## Open ground behind a hedge or among rocks that no way leads to looks like
## a place to go. It is overgrown with what stands around it.
func _fill_pockets() -> void:
	var starts := _starts()
	if starts.is_empty(): return
	var cost := _costs({})
	for at in w * h:
		if cost[at] == 1: cost[at] = 2
	var seen: PackedInt32Array = _flood(starts, cost).spent
	var masses: Array = _areas.masses
	var rng := _rng("pockets")
	var filled := 0
	var pockets := _pockets(cost, seen)
	for y in h:
		for x in w:
			var at := y * w + x
			if pockets[at] == 0 or keep[at] != 0 or taken[at] != FREE: continue
			var style := _style_near(x, y, masses)
			if style.is_empty(): continue
			var pieces: Array = []
			for tier: Dictionary in style.get("tiers", []): pieces.append(tier.pieces)
			var small: Array = style.get("plug", []) + style.get("curb", [])
			for i in small.size(): pieces.append(small.slice(i, i + 1))
			for choice: Array in pieces:
				if taken[at] != FREE or choice.is_empty(): continue
				var template := _pick(choice, rng)
				var mr := (rng.randi() % 4) * 4
				for turn in 4:
					var shape := _shape(template, mr)
					var place: Vector2i = Vector2i(x, y) - shape.size / 2
					var here: bool = shape.cells.has(Vector2i(x, y) - place)
					for cell: Vector2i in shape.cells:
						var spot := place + cell
						# Never onto ground that is walked.
						if not _inside(spot.x, spot.y) or seen[spot.y * w + spot.x] >= 0: here = false
					if here and _fits(template, place, mr, 0.5, "land"):
						_add(template, place.x, place.y, mr, LOOSE, "", "pockets")
						filled += 1
						break
					mr = (mr + 4) & 15
	if filled > 0: notes.append("%d pieces fill ground that no way leads to" % filled)

## Open cells without a way to them, but no yards (a fence says enough) and no
## wide land of its own beyond water or lava.
func _pockets(cost: PackedByteArray, seen: PackedInt32Array) -> PackedByteArray:
	var found := PackedByteArray()
	found.resize(w * h)
	var known := {}
	for at in w * h:
		if cost[at] != 0 or seen[at] >= 0 or known.has(at): continue
		var group: Array[int] = [at]
		known[at] = true
		var index := 0
		while index < group.size():
			var x := group[index] % w
			var y := group[index] / w
			index += 1
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not _inside(x + step.x, y + step.y): continue
				var next := (y + step.y) * w + x + step.x
				if cost[next] != 0 or known.has(next): continue
				known[next] = true
				group.append(next)
		if group.size() > WIDE: continue
		for cell: int in group:
			var spot := Vector2i(cell % w, cell / w)
			if not _yards.any(func(yard: Rect2i) -> bool: return yard.has_point(spot)): found[cell] = 1
	return found

## The style of the scenery that stands closest.
func _style_near(x: int, y: int, masses: Array) -> Dictionary:
	var best := 5.0
	var found := {}
	for object: Dictionary in objects:
		if absi(object.x - x) > 7 or absi(object.y - y) > 7 or not str(object.mass).begins_with("mass"): continue
		for cell: Vector2i in _shape(object.template, object.mr).cells:
			var far := Vector2(object.x + cell.x - x, object.y + cell.y - y).length()
			if far >= best: continue
			best = far
			found = _styles.get(masses[int(str(object.mass).trim_prefix("mass"))].get("style", ""), {})
	return found

## Cheapest ways from the start and from where links lead, counting only scenery that must go.
func _flood(starts: Array[Vector2i], cost: PackedByteArray) -> Dictionary:
	var spent := PackedInt32Array()
	spent.resize(w * h)
	spent.fill(-1)
	var back := PackedInt32Array()
	back.resize(w * h)
	back.fill(-1)
	var now: Array[int] = []
	for start: Vector2i in starts:
		now.append(start.y * w + start.x)
		spent[now.back()] = 0
	var later: Array[int] = []
	var level := 0
	while not now.is_empty() or not later.is_empty():
		if now.is_empty():
			now = later
			later = []
			level += 1
		var at: int = now.pop_back()
		if spent[at] < level: continue
		var x := at % w
		var y := at / w
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			if not _inside(x + step.x, y + step.y): continue
			var next := (y + step.y) * w + x + step.x
			if cost[next] > 1: continue
			var total: int = spent[at] + cost[next]
			if spent[next] >= 0 and spent[next] <= total: continue
			spent[next] = total
			back[next] = at
			if cost[next] == 0: now.append(next)
			else: later.append(next)
	return {"spent": spent, "back": back}

# --- Output -------------------------------------------------------------------

static func _esc(text: Variant) -> String:
	return str(text).xml_escape(true)

func _hex(grid: PackedByteArray, columns: int, rows: int) -> String:
	var lines := PackedStringArray()
	for x in columns:
		var line := PackedByteArray()
		line.resize(rows)
		for y in rows: line[y] = grid[y * columns + x]
		lines.append("<row>" + line.hex_encode() + "</row>")
	return "".join(lines)

func _place(item: Dictionary) -> String:
	var at := _cell(item.at)
	return "<place x=\"%d\" y=\"%d\" mr=\"%d\"/>" % [at.x, at.y, (int(item.get("turn", 0)) & 3) * 4]

## The permanent id is one above the id scripts use.
func _pid(group: String, index: int, item: Dictionary) -> int:
	return int(ids[str(item.get("name", "%s#%d" % [group, index]))]) + 1

func _entries(group: String, writer: Callable) -> String:
	var parts := PackedStringArray()
	var list: Array = _layout.get(group, [])
	for index in list.size(): parts.append(writer.call(list[index], _pid(group, index, list[index]), "<hidden/>" if list[index].get("hidden", false) else ""))
	return "\n".join(parts)

func _heroes(player: int) -> String:
	var parts := PackedStringArray()
	var actors: Array = _layout.get("actors", [])
	for index in actors.size():
		var actor: Dictionary = actors[index]
		if int(actor.get("player", 0)) != player: continue
		var monster: bool = not _layout.mobs.get(actor.mob, {}).get("hero", false)
		parts.append("<hero id=\"0\" permanent_id=\"%d\"><name>%s</name>%s%s%s</hero>" % [_pid("actors", index, actor), _esc(_mob_name(actor.mob)), _place(actor), "<monster/>" if monster else "", "<hidden/>" if actor.get("hidden", false) else ""])
	return "\n".join(parts)

## Templates keep the chapter's name in front, like the original ones.
func _mob_name(mob: String) -> String:
	return "%s %s" % [_layout.get("id", "al"), mob]

func _mobs() -> String:
	var parts := PackedStringArray()
	for name: String in _layout.get("mobs", {}):
		var mob: Dictionary = _layout.mobs[name]
		for difficulty in 3:
			var row: Dictionary = mob.merged(mob.get(["easy", "normal", "hard"][difficulty], {}), true)
			var skills := ""
			for type: String in row.get("skills", {}): skills += "<skill type=\"%s\" level=\"%d\"/>" % [type, int(row.skills[type])]
			var deck := ""
			for code: String in row.get("deck", {}): deck += ("<spell code=\"%s\" components=\"1\"/>" % code).repeat(int(row.deck[code]))
			var loot := ""
			for resource: String in row.get("loot", {}): loot += "<s_loot res=\"%d\" rmin=\"%d\" rmax=\"%d\"/>" % [RESOURCES.keys().find(resource), int(row.loot[resource][0]), int(row.loot[resource][1])]
			parts.append("<mdm_mob Name=\"%s\" ElkName=\"%s\" DifLvl=\"%d\" Lvl=\"%d\" IsHero=\"%d\" AP=\"8\" Hp=\"%d\" Spec=\"NONE\" Script=\"%s\" shape=\"%s\" Runes=\"%s\"><skills>%s</skills><deck>%s</deck><loot>%s</loot></mdm_mob>" % [
				_esc(_mob_name(name)), _esc(row.get("title", "")), difficulty, int(row.get("level", 1)), int(bool(row.get("hero", false))), int(row.get("hp", 10)), _esc(row.get("script", "")), _esc(row.get("shape", "")), _esc(row.get("runes", "")), skills, deck, loot])
	return "\n".join(parts)

static func _relation(player: Dictionary, other: Dictionary) -> int:
	if player.id == other.id: return RELATION.ally
	for pair: Array in [[player, other], [other, player]]:
		if pair[0].get("allies", []).any(func(id: Variant) -> bool: return int(id) == int(pair[1].id)): return RELATION.ally
		if pair[0].get("friends", []).any(func(id: Variant) -> bool: return int(id) == int(pair[1].id)): return RELATION.friend
	return RELATION.enemy

func _xml() -> String:
	var s := PackedStringArray()
	var digest := (str(_layout.get("id", "")) + "/allods").md5_text()
	s.append("<?xml version=\"1.0\"?>\n<scenario>\n<id>{%s}</id><title>%s</title><campaign/>\n<players>" % [digest, _esc(_layout.get("title", ""))])
	var players: Array = _layout.get("players", [])
	for player: Dictionary in players:
		s.append("<player id=\"%d\" health=\"30\" blazon=\"0\" blazon_color=\"0\"><color>%s</color><name>%s</name><start_resources Herbs=\"%d\" Gems=\"%d\" Flames=\"%d\"/><global_spells/><buildings/><heroes>%s</heroes><diplomacy>" % [
			int(player.id), _esc(player.get("color", "Green")), _esc(player.get("name", "")), int(player.get("herbs", 0)), int(player.get("gems", 0)), int(player.get("flames", 0)), _heroes(int(player.id))])
		for other: Dictionary in players: s.append("<opponent id=\"%d\" relations=\"%d\"/>" % [int(other.id), _relation(player, other)])
		s.append("</diplomacy></player>")
	s.append("</players>\n<support last_permanent_id=\"60000\"/><mana_nodes/>\n<mines>")
	s.append(_entries("mines", func(item: Dictionary, pid: int, hidden: String) -> String: return "<mine id=\"0\" permanent_id=\"%d\">%s%s<name>%s</name><level>0</level><resources><resource type=\"%s\" amount=\"%d\"/></resources></mine>" % [pid, _place(item), hidden, _type_of("mines", item), RESOURCES[item.type], int(item.get("amount", 50))]))
	s.append("</mines>\n<resource_cuts>")
	s.append(_entries("piles", func(item: Dictionary, pid: int, hidden: String) -> String: return "<cut id=\"0\" permanent_id=\"%d\">%s%s<name>%s</name><resources><resource type=\"%s\" amount=\"%d\"/></resources></cut>" % [pid, _place(item), hidden, _type_of("piles", item), RESOURCES[item.type], int(item.get("amount", 8))]))
	s.append("</resource_cuts>\n<laboratories>")
	s.append(_entries("shops", func(item: Dictionary, pid: int, hidden: String) -> String: return "<laboratory id=\"0\" permanent_id=\"%d\">%s%s<name>%s</name><level>0</level><spells>%s</spells></laboratory>" % [pid, _place(item), hidden, _type_of("shops", item), "".join(item.get("spells", []).map(func(code: Variant) -> String: return "<spell>%s</spell>" % code))]))
	s.append("</laboratories>\n<factories/><artefacts/><global_spells/><forts>")
	s.append(_entries("forts", func(item: Dictionary, pid: int, hidden: String) -> String: return "<fort id=\"0\" permanent_id=\"%d\">%s%s<color>%s</color><upgrade level=\"%d\"/></fort>" % [pid, _place(item), hidden, item.get("color", "Green"), int(item.get("level", 0))]))
	s.append("</forts>\n<terrain_objects>")
	for index in objects.size():
		var object: Dictionary = objects[index]
		s.append("<object permanent_id=\"%d\"><place x=\"%d\" y=\"%d\" mr=\"%d\"/>%s<template>%s</template></object>" % [FIRST_SCENERY + index + 1, object.x, object.y, object.mr, "<hidden/>" if _layout.get("groups", {}).get(object.group, {}).get("hidden", false) else "", object.template])
	s.append("</terrain_objects>\n<mdm_mobs>\n" + _mobs() + "\n</mdm_mobs>\n<np_heroes>" + _heroes(0) + "</np_heroes>\n<additional_buildings>")
	var building := func(type: String, params: String, item: Dictionary, pid: int, hidden: String) -> String: return "<building id=\"0\" permanent_id=\"%d\"><type>%s</type><params>%s</params>%s%s</building>" % [pid, type, _esc(params), _place(item), hidden]
	s.append(_entries("signs", func(item: Dictionary, pid: int, hidden: String) -> String: return building.call(_type_of("signs", item), str(item.get("text", "")), item, pid, hidden)))
	s.append(_entries("buildings", func(item: Dictionary, pid: int, hidden: String) -> String: return building.call(str(item.type), str(item.get("params", "")), item, pid, hidden)))
	s.append(_entries("corpses", func(item: Dictionary, pid: int, hidden: String) -> String: return building.call("Corpse", str(item.get("figure", "")), item, pid, hidden)))
	var blank := PackedByteArray()
	blank.resize(w * h)
	s.append("</additional_buildings>\n<map><size x=\"%d\" y=\"%d\"/><tiles>%s</tiles><roads>%s</roads><creeks>%s</creeks><clrless>%s</clrless></map>\n</scenario>\n" % [w, h, _hex(tiles, w + 1, h + 1), _hex(roads, w, h), _hex(blank, w, h), _hex(_grey(), w, h)])
	return "\n".join(s)

## Colourless land ("colourless": [AREA]) of the last chapters.
func _grey() -> PackedByteArray:
	var grid := PackedByteArray()
	grid.resize(w * h)
	var areas: Array = _layout.get("colourless", [])
	for index in areas.size():
		var field := _field(areas[index], "grey%d" % index)
		for y in h:
			for x in w:
				if field[y * (w + 1) + x] > 0.0: grid[y * w + x] = 1
	return grid

## 24-bit bottom-up BMP: ground, scenery and water seen from above.
func _minimap() -> PackedByteArray:
	var shades := PackedColorArray()
	shades.resize(w * h)
	for y in h:
		for x in w: shades[y * w + x] = Color(GROUND_COLORS.get(corner(x, y) & 0x3f, "808080"))
	for object: Dictionary in objects:
		if _layout.get("groups", {}).get(object.group, {}).get("hidden", false): continue
		var shade := Color(OBJECT_COLORS.get(str(_table[object.template].get("MEGroup", "Misc")), "9a7f58"))
		for cell: Vector2i in _shape(object.template, object.mr).cells:
			if _inside(object.x + cell.x, object.y + cell.y): shades[(object.y + cell.y) * w + object.x + cell.x] = shade
	var row := (MINIMAP * 3 + 3) & ~3
	var bytes := PackedByteArray()
	bytes.resize(54 + row * MINIMAP)
	bytes[0] = 0x42
	bytes[1] = 0x4d
	bytes.encode_u32(2, bytes.size())
	bytes.encode_u32(10, 54)
	bytes.encode_u32(14, 40)
	bytes.encode_s32(18, MINIMAP)
	bytes.encode_s32(22, MINIMAP)
	bytes.encode_u16(26, 1)
	bytes.encode_u16(28, 24)
	for y in MINIMAP:
		for x in MINIMAP:
			var color := shades[(y * h / MINIMAP) * w + x * w / MINIMAP]
			var at := 54 + y * row + x * 3
			bytes[at] = color.b8
			bytes[at + 1] = color.g8
			bytes[at + 2] = color.r8
	return bytes

## Cells of everything that has a name; a point keeps its cell against a thing
## of the same name.
func _find_cells() -> void:
	for object: Dictionary in objects:
		if not object.name.is_empty(): cells[object.name] = Vector2i(object.x, object.y)
	for list: String in ["actors", "mines", "piles", "shops", "signs", "buildings", "corpses", "forts"]:
		for item: Dictionary in _layout.get(list, []):
			if item.has("name"): cells[item.name] = _cell(item.at)
	for spot: String in _spots: cells[spot] = _cell(spot)
	for name: String in _layout.get("points", {}): cells[name] = _cell(_layout.points[name])

## Adds the lights and flames of the props to those written in the layout.
func _lamps() -> void:
	for object: Dictionary in objects:
		if not Scenery.is_ei(object.template): continue
		var about := Scenery.options(object.template)
		var middle := Vector2(object.x, object.y) + (Vector2(_shape(object.template, object.mr).size) - Vector2.ONE) * 0.5
		if about.has("light"): _lights.append({"at": middle, "height": about.light[0], "radius": about.light[1], "color": about.light.slice(2), "group": object.group})
		if about.has("fire"): _effects.append({"at": middle, "height": about.fire[1], "file": about.fire[0], "group": object.group})
	for item: Dictionary in _layout.get("buildings", []):
		var about := Scenery.options(str(item.type))
		var at := Vector2(_cell(item.at)) + (Vector2(_size_of("buildings", item)) - Vector2.ONE) * 0.5
		if about.has("light"): _lights.append({"at": at, "height": about.light[0], "radius": about.light[1], "color": about.light.slice(2)})
	if maxi(_lights.size(), _effects.size()) > ELSecondAmbience.MAX_ENTRIES: notes.append("%d lights and %d flames, the game keeps %d of each" % [_lights.size(), _effects.size(), ELSecondAmbience.MAX_ENTRIES])

## Script lines that light or put out a group's lights and flames. Scripts
## count two units to a cell.
func _burning(group: String, on: bool) -> PackedStringArray:
	var s := PackedStringArray()
	for index in _lights.size():
		var light := _lights[index]
		if str(light.get("group", "")) != group: continue
		s.append("  ExStartLight( \"allight%d\", %.2f, %.2f, %.2f, %.1f, %d, %d, %d );" % [index + 1, (light.at.x + 0.5) * 2.0, (light.at.y + 0.5) * 2.0, float(light.get("height", 1.5)), float(light.get("radius", 5.0)), int(light.color[0]), int(light.color[1]), int(light.color[2])] if on else "  ExFinishLight( \"allight%d\" );" % (index + 1))
	for index in _effects.size():
		var effect := _effects[index]
		if str(effect.get("group", "")) != group: continue
		s.append("  ExStartEffect( \"alflame%d\", \"%s\", %.2f, %.2f, %.2f, -1 );" % [index + 1, str(effect.file).replace("\\", "/"), (effect.at.x + 0.5) * 2.0, (effect.at.y + 0.5) * 2.0, float(effect.get("height", 0.0))] if on else "  ExFinishEffect( \"alflame%d\" );" % (index + 1))
	return s

## Names, scenery groups and the map's lights, flames, weather, music and
## arenas. AlMapSetup runs once with the library's own Hook_GameStarted, so a
## chapter script does not have to call it; the engine saves what it started.
func _header() -> String:
	var s := PackedStringArray()
	for name: String in ids:
		if not "#" in name: s.append("%s = %d;" % [name, ids[name]])
	for name: String in _layout.get("globals", {}): s.append("%s = %d;" % [name, int(_layout.globals[name])])
	for name: String in cells:
		if not "." in name and not "/" in name: s.append("%s_X = %d; %s_Y = %d;" % [name, cells[name].x, name, cells[name].y])
	_lamps()
	for group: String in _groups:
		if not group.is_empty() and not ids.has(group) and not _layout.get("globals", {}).has(group): s.append("%s = 1;" % group)
	# The groups are written out as calls: a global table would go into every save.
	for verb: String in ["AlShow", "AlHide"]:
		s.append("function %s( group )" % verb)
		for group: String in _groups:
			s.append("  if group == \"%s\" then" % group)
			for index: int in _groups[group]:
				var object: Dictionary = objects[index]
				s.append("    ExPlaceObject( %d, %d, %d );" % [FIRST_SCENERY + index, object.x, object.y] if verb == "AlShow" else "    ExTakeObject( %d );" % (FIRST_SCENERY + index))
			s.append_array(_burning(group, verb == "AlShow"))
			s.append("  end;")
		s.append("end;")
	s.append("function AlMapSetup()")
	var lit: Array = _groups.keys()
	if not "" in lit: lit.push_front("")
	for group: String in lit:
		if not _layout.get("groups", {}).get(group, {}).get("hidden", false): s.append_array(_burning(group, true))
	for weather: Dictionary in _layout.get("weather", []):
		s.append("  AddWeather( %s );" % ", ".join(weather.every.map(func(value: Variant) -> String: return str(int(value)))))
		s.append("  AddWeatherArea( %s );" % ", ".join(weather.get("area", [0, 0, w - 1, h - 1]).map(func(value: Variant) -> String: return str(int(value)))))
		for effect: Array in weather.effects: s.append("  AddWeatherEffect( \"%s\", %d, %d );" % [effect[0], int(effect[1]), int(effect[2])])
	for music: Dictionary in _layout.get("music", []):
		s.append("  AddMusic( %s );" % ", ".join(music.get("timing", [200, 600, 30, 60, 0, 0]).map(func(value: Variant) -> String: return str(int(value)))))
		s.append("  AddMusicArea( %s );" % ", ".join(music.get("area", [0, 0, w - 1, h - 1]).map(func(value: Variant) -> String: return str(int(value)))))
		for theme: String in music.themes: s.append("  AddMusicTheme( \"%s\" );" % theme)
	for name: String in _layout.get("arenas", {}): s.append("  AddHeroArena( %d, \"%s\" );" % [ids[name], _layout.arenas[name]])
	s.append("end;")
	s.append("AL_LIB_GameStarted = Hook_GameStarted;\nfunction Hook_GameStarted()\n  AlMapSetup();\n  if AL_LIB_GameStarted then return AL_LIB_GameStarted(); end;\nend;")
	return "\n".join(s) + "\n"
