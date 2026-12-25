extends SceneTree
## What the player sees of every map of the Allods campaign from the game's
## standing camera: how much of the roads, of the other walked ground and of
## everything he uses is covered by scenery, how wide the passages look, which
## blocked cells look open, and what hovers above the ground or stands deep in
## it. No window is needed: the figures are drawn here, cell by cell.
##
##   godot --headless --path game --script ../tools/allods_campaign_sight.gd -- \
##       [--only=<id>] [--out=<folder for pictures>] [--list=40] [--hides=<file.json>]
##
## --out writes one picture per map: ground brown, roads light, what is hidden
## of them red, walked ground that is hidden orange, closed cells that look
## open violet. --hides writes campaigns/allods/hides.json, by which the map
## maker keeps tall things from standing before a way: run it after a change to
## the props of campaign_scenery.gd or to the styles.
const Check := preload("allods_campaign_check.gd")
const MAPS := "res://campaigns/allods/maps/"
## Points of the measure on a cell's side and in a unit.
const FINE := 8
const UNIT := FINE / 2.0
## Lower things hide neither the ground nor a hero.
const LOW := 0.28
const HERO := 2.1
## A road may be hidden by this share, a way be this narrow, in cells.
const COVERED := 0.34
const NARROW := 1.25
## Room under a thing's foot that catches the eye, in units.
const GAP := 0.16

## The view from the middle of the screen is steeper than this (0.92), that of
## the road ahead, higher on the screen, flatter.
const PITCH := 0.80
var slope := 1.0 / tan(PITCH)
var failures := 0
var tag := ""
var w := 0
var h := 0
var high := PackedFloat32Array()
var who := PackedInt32Array()
var stamps := {}
var skins := {}
var models := {}
var reach := {}
var limit := 40

func _initialize() -> void: _run.call_deferred()

func _arg(name: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _fail(text: String) -> void:
	failures += 1
	print("FAIL %s: %s" % [tag, text])

func _run() -> void:
	limit = int(_arg("list", "40"))
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(Check.PROFILES))
	var host := ELProfile.new()
	if not saved is Dictionary or not host.mount("el2", str(saved.get("el2", ""))):
		printerr("Etherlords II is required.")
		return quit(1)
	for name: String in DirAccess.get_files_at(MAPS):
		if not name.ends_with(".json") or not (_arg("only").is_empty() or name.get_basename() in _arg("only").split(",")): continue
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAPS + name))
		tag = str(layout.id)
		var mounted: Dictionary = Check.mount(host, [layout], "user://allods-sight")
		if mounted.profile == null:
			_fail(mounted.error)
			continue
		_measure(layout, mounted.profile)
	if not _arg("hides").is_empty(): _write_hides(host)
	print("%d failures" % failures)
	quit(1 if failures > 0 else 0)

# --- Figures ----------------------------------------------------------------

## The triangles of a piece at rest, in units about its own middle.
func _triangles(scene: ELAdventureScene, definition: Dictionary) -> Dictionary:
	var key := scene._art_key(definition)
	if models.has(key): return models[key]
	var model := ELModel.new()
	root.add_child(model)
	var found := {"surfaces": [], "low": INF, "top": -INF}
	if model.build(scene.map.profile, definition.model, definition.texture, definition.secondary, definition.get("wave", "")):
		for part: MeshInstance3D in model.parts.values():
			if part.mesh == null or not part.visible: continue
			var place := model.global_transform.affine_inverse() * part.global_transform
			for surface in part.mesh.get_surface_count():
				var arrays: Array = part.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for i in vertices.size(): vertices[i] = place * vertices[i]
				var indices := PackedInt32Array()
				if arrays[Mesh.ARRAY_INDEX] != null: indices = arrays[Mesh.ARRAY_INDEX]
				else: indices = PackedInt32Array(range(vertices.size()))
				var uvs := PackedVector2Array()
				if arrays[Mesh.ARRAY_TEX_UV] != null: uvs = arrays[Mesh.ARRAY_TEX_UV]
				found.surfaces.append([vertices, indices, uvs, _skin(ELTreeWind.base(part.material_override if part.material_override != null else part.mesh.surface_get_material(surface)))])
				for index: int in indices:
					found.low = minf(found.low, vertices[index].y)
					found.top = maxf(found.top, vertices[index].y)
	model.free()
	models[key] = found
	return found

## The picture of a skin with holes in it, null for a solid one.
func _skin(material: Material) -> Image:
	if not material is BaseMaterial3D: return null
	var texture: Texture2D = material.albedo_texture
	if texture == null or material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED: return null
	if not skins.has(texture):
		var image := texture.get_image()
		if image.is_compressed(): image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		if image.get_width() > 128: image.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		skins[texture] = image
	return skins[texture]

## Heights of a turned piece as the camera sees them: every point slides
## south by what it hides behind itself. {"at", "size", "data"} in FINE points
## about the middle of the piece.
func _stamp(piece: Dictionary, key: String, basis: Basis) -> Dictionary:
	if stamps.has(key): return stamps[key]
	var low := Vector2(INF, INF)
	var top := Vector2(-INF, -INF)
	var turned := []
	for surface: Array in piece.surfaces:
		var flat := PackedVector3Array()
		for vertex: Vector3 in surface[0]:
			var at := basis * vertex
			var spot := Vector3(at.x * UNIT, (at.z - at.y * slope) * UNIT, at.y)
			flat.append(spot)
			low = low.min(Vector2(spot.x, spot.y))
			top = top.max(Vector2(spot.x, spot.y))
		turned.append(flat)
	if low.x > top.x: return {"size": Vector2i.ZERO}
	var from := Vector2i(low.floor())
	var size := Vector2i(top.ceil()) - from + Vector2i.ONE
	var data := PackedFloat32Array()
	data.resize(size.x * size.y)
	data.fill(-1000.0)
	for index in turned.size():
		var points: PackedVector3Array = turned[index]
		var indices: PackedInt32Array = piece.surfaces[index][1]
		var uvs: PackedVector2Array = piece.surfaces[index][2]
		var skin: Image = piece.surfaces[index][3]
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			var b := points[indices[i + 1]]
			var c := points[indices[i + 2]]
			var area := (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
			if absf(area) < 0.0001: continue
			for y in range(floori(minf(a.y, minf(b.y, c.y))), ceili(maxf(a.y, maxf(b.y, c.y))) + 1):
				for x in range(floori(minf(a.x, minf(b.x, c.x))), ceili(maxf(a.x, maxf(b.x, c.x))) + 1):
					var u := ((x - a.x) * (c.y - a.y) - (c.x - a.x) * (y - a.y)) / area
					var v := ((b.x - a.x) * (y - a.y) - (x - a.x) * (b.y - a.y)) / area
					if u < -0.001 or v < -0.001 or u + v > 1.001: continue
					var height := a.z + (b.z - a.z) * u + (c.z - a.z) * v
					var spot := (y - from.y) * size.x + x - from.x
					if spot < 0 or spot >= data.size() or height <= data[spot]: continue
					if skin != null and not uvs.is_empty():
						var uv := uvs[indices[i]] + (uvs[indices[i + 1]] - uvs[indices[i]]) * u + (uvs[indices[i + 2]] - uvs[indices[i]]) * v
						if skin.get_pixel(posmod(int(floor(uv.x * skin.get_width())), skin.get_width()), posmod(int(floor(uv.y * skin.get_height())), skin.get_height())).a < 0.4: continue
					data[spot] = height
	stamps[key] = {"at": from, "size": size, "data": data}
	return stamps[key]

# --- A map ------------------------------------------------------------------

func _measure(layout: Dictionary, profile: ELAllodsCampaignProfile) -> void:
	var before := failures
	var built: Dictionary = load("res://src/allods/campaign_map.gd").build(layout, profile)
	if not str(built.error).is_empty(): return _fail(built.error)
	var map := ELAdventureMap.new()
	if not map.load_map(profile, ELAllodsCampaignProfile.map_id({"id": tag})): return _fail(map.error)
	var state := ELAdventureSession.new()
	if not state.start(map, 1, 212, "", 1, false): return _fail(state.error)
	var director := ELAdventureDirector.new()
	if not director.build(state): return _fail(director.error)
	w = map.width
	h = map.height
	high.resize(w * h * FINE * FINE)
	high.fill(0.0)
	who.resize(high.size())
	who.fill(-1)
	var scene := ELAdventureScene.new()
	scene.map = map
	var art := ELAdventureArt.new(map)
	var things: Array[Dictionary] = []
	var floating := {}
	for id: int in state.objects:
		var item: Dictionary = state.objects[id]
		if not item.get("visible", true) or item.get("type") in ["hero", "monster", "corpse"]: continue
		var definition := art.resolve(item)
		if definition.get("hidden", false) or definition.is_empty(): continue
		var piece := _triangles(scene, definition)
		if piece.surfaces.is_empty(): continue
		var basis := scene._placed_basis(int(item.rotation), float(definition.scale))
		var key := "%s/%d/%s" % [scene._art_key(definition), int(item.rotation), definition.scale]
		var stamp := _stamp(piece, key, basis)
		var at := scene._placement(item, definition.row)
		things.append({"id": id, "name": str(item.get("name", "")), "x": int(item.x), "y": int(item.y), "turn": int(item.rotation) >> 2})
		_blit(stamp, at, things.size() - 1)
		_feet(map, piece, basis, at, things[-1], floating)
		if item.group == "terrain_objects": reach[str(item.name)] = definition
	_judge(layout, built, state, director, things)
	for name: String in floating:
		var row: Array = floating[name]
		row.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[0]) > absf(b[0]))
		print("  %s %s: %d times, worst %.2f at %s" % ["hovers" if row[0][0] > 0.0 else "sunk", name, row.size(), row[0][0], ", ".join(row.slice(0, 4).map(func(one: Array) -> String: return "%d,%d" % [one[1].x, one[1].y]))])
		if row[0][0] > 0.0: _fail("%s hovers" % name)
	scene.free()
	state.close()
	print("%s %s" % ["ok  " if failures == before else "BAD ", tag])

func _blit(stamp: Dictionary, at: Vector3, index: int) -> void:
	if stamp.size.x == 0: return
	# A point's row counts to the south, as the camera sees it.
	var left: int = roundi(at.x * UNIT) + stamp.at.x
	var above: int = roundi((at.z - at.y * slope) * UNIT) + stamp.at.y + h * FINE
	var data: PackedFloat32Array = stamp.data
	for y in range(maxi(0, -above), mini(stamp.size.y, h * FINE - above)):
		for x in range(maxi(0, -left), mini(stamp.size.x, w * FINE - left)):
			var height := data[y * stamp.size.x + x] + at.y
			var spot: int = (above + y) * w * FINE + left + x
			if height > high[spot]:
				high[spot] = height
				who[spot] = index

## Whether the foot of a thing touches the ground all round. The foot is what
## lies within a hand of its lowest point; trees and rocks reach far down.
func _feet(map: ELAdventureMap, piece: Dictionary, basis: Basis, at: Vector3, thing: Dictionary, floating: Dictionary) -> void:
	var worst := -INF
	var deep := INF
	for surface: Array in piece.surfaces:
		for index: int in surface[1]:
			var vertex: Vector3 = surface[0][index]
			if vertex.y > piece.low + 0.12: continue
			var spot := basis * vertex + at
			var gap: float = spot.y - (vertex.y - piece.low) * basis.y.length() - map.surface_height(Vector2(spot.x, -spot.z) / ELAdventureTerrain.CELL)
			worst = maxf(worst, gap)
			deep = minf(deep, gap)
	# Bridges stand on piers in the water.
	if thing.name.begins_with("Bridge"): return
	if worst > GAP and worst < INF: floating.get_or_add(thing.name, []).append([worst, thing])

## The share of a cell's ground that something hides, and what hides most.
func _covered(x: int, y: int) -> Array:
	var count := 0
	var by := {}
	for v in FINE:
		for u in FINE:
			var spot := ((h - 1 - y) * FINE + v) * w * FINE + x * FINE + u
			if high[spot] < LOW: continue
			count += 1
			by[who[spot]] = int(by.get(who[spot], 0)) + 1
	return [count / float(FINE * FINE), by]

## The share of an upright figure in the middle of a cell that something hides.
func _hero_hidden(x: int, y: int, tall := HERO, wide := 0.4) -> Array:
	var count := 0
	var all := 0
	var by := {}
	for level in 7:
		var height := 0.15 + tall * level / 6.0
		for side in 5:
			var u := roundi(((x + 0.5) * 2.0 + (side - 2) * 0.5 * wide) * UNIT)
			var v := roundi(((h - y - 0.5) * 2.0 - height * slope) * UNIT)
			if u < 0 or v < 0 or u >= w * FINE or v >= h * FINE: continue
			all += 1
			var spot := v * w * FINE + u
			if high[spot] <= height + 0.35: continue
			count += 1
			by[who[spot]] = int(by.get(who[spot], 0)) + 1
	return [count / float(maxi(all, 1)), by]

func _main(by: Dictionary, things: Array[Dictionary]) -> String:
	var best := -1
	for index: int in by:
		if index >= 0 and (best < 0 or by[index] > by[best]): best = index
	return "%s@%d,%d" % [things[best].name, things[best].x, things[best].y] if best >= 0 else "-"

func _judge(layout: Dictionary, built: Dictionary, state: ELAdventureSession, director: ELAdventureDirector, things: Array[Dictionary]) -> void:
	var grid := director.grid
	var start := Vector2i(-1, -1)
	var friends := {}
	for actor: Dictionary in layout.get("actors", []):
		if int(actor.get("player", 0)) == 1 and start.x < 0: start = Check._cell(built, actor)
	var links := []
	for link: Array in layout.get("links", []): links.append([Check._place(built, link[0]), Check._place(built, link[1])])
	for link: Array in layout.get("links", []):
		if link.size() > 2: state.vm.invoke("ExTakeObject", [int(built.ids[link[2]])])
	grid.rebuild(state.objects)
	var steps := Check._flood(state, grid, start, friends, links)
	var roads: PackedByteArray = built.get("ways", PackedByteArray())
	var excused := {}
	for area: Array in layout.get("sheltered", []):
		for y in range(int(area[1]), int(area[1]) + int(area[3])):
			for x in range(int(area[0]), int(area[0]) + int(area[2])): excused[Vector2i(x, y)] = true
	var cover := PackedFloat32Array()
	cover.resize(w * h)
	var totals := {"road": [0, 0, 0], "ground": [0, 0, 0]}
	var bad: Array = []
	var clear := PackedByteArray()
	clear.resize(w * h * FINE * FINE)
	for y in h:
		for x in w:
			var at := y * w + x
			var found := _covered(x, y)
			cover[at] = found[0]
			for v in FINE:
				for u in FINE:
					var spot := ((h - 1 - y) * FINE + v) * w * FINE + x * FINE + u
					clear[spot] = 1 if steps[at] >= 0 and high[spot] < LOW else 0
			if steps[at] < 0: continue
			var road := roads.size() == w * h and roads[at] > 0
			var hero := _hero_hidden(x, y)
			var row: Array = totals["road" if road else "ground"]
			row[0] += 1
			if found[0] > COVERED: row[1] += 1
			if hero[0] > COVERED: row[2] += 1
			if road and (found[0] > 0.6 or hero[0] > COVERED or (found[0] > COVERED and hero[0] > 0.15)) and not excused.has(Vector2i(x, y)):
				bad.append([maxf(found[0], hero[0]), Vector2i(x, y), found[0], hero[0], _main(found[1] if found[0] > hero[0] else hero[1], things)])
	bad.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("%s: roads %d cells, ground hidden on %d, hero hidden on %d; other ground %d cells, hidden %d, hero %d" % [tag, totals.road[0], totals.road[1], totals.road[2], totals.ground[0], totals.ground[1], totals.ground[2]])
	for row: Array in bad.slice(0, limit): print("  road %s: ground %d%%, hero %d%%, by %s" % [row[1], row[2] * 100, row[3] * 100, row[4]])
	if bad.size() > 0: _fail("%d road cells are hidden" % bad.size())
	# Bridges have one lane, and there is nothing beside them but water.
	for bridge: Dictionary in layout.get("bridges", []):
		for y in range(mini(int(bridge.from[1]), int(bridge.to[1])) - 1, maxi(int(bridge.from[1]), int(bridge.to[1])) + 2):
			for x in range(mini(int(bridge.from[0]), int(bridge.to[0])) - 1, maxi(int(bridge.from[0]), int(bridge.to[0])) + 2): excused[Vector2i(x, y)] = true
	# Narrow passages, seen across in eight directions.
	var narrow: Array = []
	for y in h:
		for x in w:
			if roads.size() != w * h or roads[y * w + x] < 2 or steps[y * w + x] < 0 or excused.has(Vector2i(x, y)): continue
			var width := _width(clear, x, y)
			if width < NARROW: narrow.append([width, Vector2i(x, y)])
	narrow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	print("  %d road cells look narrower than %.1f cells: %s" % [narrow.size(), NARROW, ", ".join(narrow.slice(0, limit).map(func(row: Array) -> String: return "%d,%d (%.1f)" % [row[1].x, row[1].y, row[0]]))])
	if narrow.size() > 0: _fail("%d road cells look narrow" % narrow.size())
	# Figures, goods and doors.
	for list: String in Check.GROUPS:
		for item: Dictionary in layout.get(list, []):
			if item.get("hidden", false): continue
			var id := int(built.ids[str(item.get("name", "%s#%d" % [list, layout[list].find(item)]))])
			var cell := Check._cell(built, item)
			var size: Vector2i = grid.footprints.get(int(state.object(id).uid), {}).get("size", Vector2i.ONE) if list != "actors" and list != "corpses" else Vector2i.ONE
			var hidden := 0.0
			var by := {}
			var own := {}
			for index in things.size():
				if things[index].id == id: own[index] = true
			for x in size.x:
				var found := _hero_hidden(cell.x + x, cell.y, HERO if list == "actors" else 1.0)
				var others := 0
				var all := 0
				for index: int in found[1]:
					all += found[1][index]
					if not own.has(index):
						others += found[1][index]
						by[index] = int(by.get(index, 0)) + found[1][index]
				hidden += found[0] * others / float(maxi(all, 1)) / size.x
			if hidden > 0.3 and not excused.has(cell): _fail("%s at %s is %d%% hidden by %s" % [item.get("name", list), cell, hidden * 100, _main(by, things)])
	# Closed cells with nothing on them.
	var odd: Array[Vector2i] = []
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			if grid.passability(Vector2i(x, y), false, false) >= 0 or cover[y * w + x] > 0.12 or grid.blockers[y * w + x] == 0: continue
			if state._water_cell(x, y) or excused.has(Vector2i(x, y)): continue
			var beside := false
			for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: beside = beside or steps[(y + off.y) * w + x + off.x] >= 0
			if beside and _bare(x, y): odd.append(Vector2i(x, y))
	print("  %d closed cells look open: %s" % [odd.size(), ", ".join(odd.slice(0, limit).map(func(cell: Vector2i) -> String: return "%d,%d" % [cell.x, cell.y]))])
	# A trunk or a gable leaves corners of its cells bare, but a small thing on
	# one cell has to show why that cell is closed.
	for thing: Dictionary in things:
		var cell := Vector2i(int(thing.x), int(thing.y))
		if cell in odd and grid.footprints.get(int(thing.get("id", -1)), {}).get("size", Vector2i.ZERO) == Vector2i.ONE: _fail("%s at %s closes its cell and is hardly seen" % [thing.name, cell])
	if not _arg("out").is_empty(): _picture(steps, roads, cover, odd)

func _bare(x: int, y: int) -> bool:
	for v in FINE:
		for u in FINE:
			if high[((h - 1 - y) * FINE + v) * w * FINE + x * FINE + u] > 0.1: return false
	return true

## The open ground across the middle of a cell, in cells, in the tightest of
## eight directions.
func _width(clear: PackedByteArray, x: int, y: int) -> float:
	var best := INF
	var wide := w * FINE
	var middle := Vector2((x + 0.5) * FINE, (h - y - 0.5) * FINE)
	for turn in 8:
		var way := Vector2.from_angle(PI * turn / 8.0)
		var length := 0.0
		for side: float in [1.0, -1.0]:
			var gone := 0.0
			var misses := 0
			while gone < FINE * 5:
				var at := Vector2i(middle + way * gone * side)
				if at.x < 0 or at.y < 0 or at.x >= wide or at.y >= h * FINE: break
				# Single leaves and a grass blade do not close a way.
				misses = 0 if clear[at.y * wide + at.x] else misses + 1
				if misses > 2: break
				gone += 1.0
			length += maxf(0.0, gone - misses)
		best = minf(best, length)
	return best / FINE

func _picture(steps: PackedInt32Array, roads: PackedByteArray, cover: PackedFloat32Array, odd: Array[Vector2i]) -> void:
	var image := Image.create_empty(w * FINE, h * FINE, false, Image.FORMAT_RGB8)
	for y in h * FINE:
		for x in w * FINE:
			var cell := (h - 1 - y / FINE) * w + x / FINE
			var spot := y * w * FINE + x
			var hidden := high[spot] >= LOW
			var color := Color(0.10, 0.16, 0.12)
			if steps[cell] >= 0:
				var road := roads.size() == w * h and roads[cell] > 0
				if road: color = Color(0.9, 0.1, 0.1) if hidden else Color(0.85, 0.8, 0.65)
				else: color = Color(0.75, 0.42, 0.1) if hidden else Color(0.42, 0.36, 0.25)
			elif hidden: color = Color(0.12, 0.12, 0.12).lerp(Color(0.45, 0.6, 0.45), clampf(high[spot] / 7.0, 0.0, 1.0))
			image.set_pixel(x, y, color)
	for cell: Vector2i in odd: image.fill_rect(Rect2i(cell.x * FINE + 1, (h - 1 - cell.y) * FINE + 1, FINE - 2, FINE - 2), Color(0.8, 0.2, 0.9))
	DirAccess.make_dir_recursive_absolute(_arg("out"))
	image.save_png(_arg("out").path_join(tag + "-sight.png"))

# --- What pieces hide ------------------------------------------------------------------

## For every piece the styles may pick or the maps have, at each quarter turn:
## the cells beside its own of which it hides a good part, as x, y, x, y...
## counted from its south-west cell. The map maker keeps such cells off the
## ways. "{}" for a piece that hides none is left out.
func _write_hides(host: ELProfile) -> void:
	var names := {}
	for name: String in reach: names[name] = true
	var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://campaigns/allods/kit.json"))
	for style: Dictionary in kit.styles.values():
		for list: Array in [style.get("plug", []), style.get("low", []), style.get("fringe", {}).get("pieces", [])]:
			for name: String in list: names[name] = true
		for tier: Dictionary in style.get("tiers", []):
			for name: String in tier.pieces: names[name] = true
	for name: String in _arg("more").split(",", false): names[name] = true
	var profile := ELAllodsCampaignProfile.of(host)
	var table := profile.table("TerrObj")
	ELAllodsCampaignScenery.load_art(profile, names.keys().filter(func(name: String) -> bool: return name.begins_with("ei:")))
	var scene := ELAdventureScene.new()
	scene.map = ELAdventureMap.new()
	scene.map.profile = profile
	scene.map.terrain = PackedByteArray([0])
	var art := ELAdventureArt.new(scene.map)
	var result := {}
	var sorted := names.keys()
	sorted.sort()
	for name: String in sorted:
		var definition: Dictionary = reach.get(name, {})
		if definition.is_empty(): definition = art.resolve({"group": "terrain_objects", "name": name, "node": {"tag": "object", "children": [], "attrs": {}}, "x": 0, "y": 0, "owner": 0, "visible": true, "rotation": 0})
		if definition.get("row", {}).is_empty():
			print("no art for ", name)
			continue
		var piece := _triangles(scene, definition)
		if piece.surfaces.is_empty(): continue
		var row := []
		for turn in 4:
			var basis := ELAdventureScene._placed_basis(turn * 4, float(definition.scale))
			var stamp := _stamp(piece, "%s/%d/%s" % [scene._art_key(definition), turn * 4, definition.scale], basis)
			var shape: Dictionary = ELAdventureGrid.footprint(definition.row, turn * 4)
			var counts := {}
			for y in stamp.size.y:
				for x in stamp.size.x:
					if stamp.data[y * stamp.size.x + x] < LOW: continue
					var cell := Vector2i(floori((stamp.at.x + x + 0.5) / FINE + shape.size.x * 0.5), floori(shape.size.y * 0.5 - (stamp.at.y + y + 0.5) / FINE))
					counts[cell] = int(counts.get(cell, 0)) + 1
			var hidden: Array[int] = []
			for cell: Vector2i in counts:
				if counts[cell] >= FINE * FINE * 0.2 and not cell in shape.cells: hidden.append_array([cell.x, cell.y])
			row.append(hidden)
		if row.any(func(hidden: Array) -> bool: return not hidden.is_empty()): result[name] = row
	var file := FileAccess.open(_arg("hides"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "", false))
	file.close()
	scene.free()
