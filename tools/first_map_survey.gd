extends SceneTree
## Measures Etherlords I maps for docs/first_map_survey.md: object counts,
## scenery masses, corridor widths, creature levels and positions by distance
## from the castles and by ground. Needs the installed first game
## (user://profiles.json). Writes one JSON file per map, optionally a
## top-down picture (walkable ground, scenery, roads, creatures, castles).
##
## Stock maps (all of Maps/, or --only=pmission02,mmission05):
##   godot --headless --path game --script ../tools/first_map_survey.gd --
##       --maps=stock --out=<dir> [--png=<dir>]
## Generated maps (preset ids, optional older generator version):
##   godot --headless --path game --script ../tools/first_map_survey.gd --
##       --maps=generated --presets=frontier,lakes --seeds=212,audit-7
##       [--version=12] [--size=128] [--scenery=0,1,2] --out=<dir> [--png=<dir>]
## Add --progression to measure the lowest peak guard level required
## to reach each site or rival on foot, the gains from one fight and
## the cost to walk from each generated shop to its nearest portal.
## --reach-tiles also lists the reachable cell indices for the map overlay.
## To capture adventure views during either survey, run with a renderer
## and add --frames=<dir> [--views=p1,way1,mid] [--width=768].
## Add --sightlines to measure visibility of pickups and Rare or Unique
## shops. Use --views=pickup or --views=shop to see the least visible one.
## Add --all-sightlines to include sites, pickups, heroes and neutral creatures.
## Use --views=object to frame the most obscured one. A fixed view such as
## --views=cell_54_65 centres on the same map cell in every run.
## The picture marks walkable tiles with clearance 2 in yellow and 3 or more
## in orange. Sea does not count as walkable ground.
## The JSON also includes fight-free openings, scenery around castle walls,
## road access by site type, road shapes, shorelines, terrain corners and prop area by span.
const SITE_GROUPS := ["mines", "mana_nodes", "laboratories", "factories", "artefacts", "global_spells", "forts", "resource_cuts", "additional_buildings"]
const HOME := 15
const FAR := 30
const DailyCoverage := preload("res://src/content/first_daily_coverage.gd")

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

var _png_name := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var profile := ELProfile.new()
	if not saved is Dictionary or not profile.mount("el1", String(saved.get("el1", ""))):
		printerr("no el1"); quit(1); return
	var out := _arg("out", "")
	var png := _arg("png", "")
	var frames := _arg("frames", "")
	var all_sightlines := "--all-sightlines" in OS.get_cmdline_user_args()
	var sightlines := all_sightlines or "--sightlines" in OS.get_cmdline_user_args()
	if sightlines and frames.is_empty():
		printerr("Sightline checks require --frames and a renderer.")
		quit(1)
		return
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK or (not png.is_empty() and DirAccess.make_dir_recursive_absolute(png) != OK):
		printerr("Supply a writable --out directory and optionally --png.")
		quit(1)
		return
	var jobs: Array = []
	if _arg("maps", "stock") == "stock":
		var only := _arg("only", "")
		for file: String in DirAccess.get_files_at(String(saved.get("el1", "")).path_join("Maps")):
			if not file.ends_with(".map"): continue
			var id := file.get_basename()
			if not only.is_empty() and not id in only.split(","): continue
			jobs.append({"id": id})
	else:
		var levels := _arg("scenery", "").split(",")
		for level: String in levels:
			if level not in ["0", "1", "2"] and (levels.size() > 1 or not level.is_empty()):
				printerr("Scenery must be 0, 1 or 2.")
				quit(1)
				return
		for seed: String in _arg("seeds", "212").split(","):
			for p: Dictionary in ELFirstRandomMap.presets():
				if not p.id in _arg("presets", "frontier").split(","): continue
				var options: Dictionary = ELFirstRandomMap.defaults().merged(p.options, true)
				options.seed = seed
				if not _arg("version", "").is_empty(): options.version = int(_arg("version", ""))
				if not _arg("size", "").is_empty(): options.size = int(_arg("size", ""))
				for level: String in levels:
					if not level.is_empty(): options.scenery = int(level)
					var normalized := ELFirstRandomMap.normalize(options)
					if normalized.is_empty():
						printerr("Invalid map options ", options)
						quit(1)
						return
					var name := "gen_%s_%s_v%d_%d" % [p.id, seed, int(normalized.version), int(normalized.size)]
					if not level.is_empty(): name += "_s" + level
					jobs.append({"id": name, "options": normalized})
	var failed := jobs.is_empty()
	if failed: printerr("No matching maps.")
	var capture := preload("first_random_map_capture.gd").new()
	if not frames.is_empty() and not capture.prepare(self, frames, _arg("views", "").split(",", false), int(_arg("width", "768"))):
		quit(1)
		return
	for job: Dictionary in jobs:
		var map: ELAdventureMap
		var report := {}
		if job.has("options"):
			var gen := ELFirstRandomMap.new()
			map = gen.generate(profile, job.options)
			if map == null:
				printerr("FAIL ", job.id, " ", gen.error)
				failed = true
				continue
			report = gen.report
		else:
			map = ELAdventureMap.new()
			if not map.load_map(profile, job.id):
				printerr("FAIL ", job.id, " ", map.error)
				failed = true
				continue
		_png_name = str(job.id).validate_filename()
		var result := _survey(map)
		if result.has("error"):
			printerr("FAIL ", job.id, " ", result.error)
			failed = true
			continue
		result.id = job.id
		result.kind = _kind(job.id)
		if not report.is_empty():
			result.fingerprint = report.fingerprint
			result.config = job.options
			result.layout_variant = report.get("layout_variant", 0)
			result.scenery_plan = report.get("scenery_plan", {})
		if not frames.is_empty() and not await capture.save(map, _png_name, result, sightlines, all_sightlines):
			failed = true
			continue
		var f := FileAccess.open(out.path_join(_png_name + ".json"), FileAccess.WRITE)
		if f == null:
			printerr("Cannot write ", job.id, " ", FileAccess.get_open_error())
			failed = true
			continue
		f.store_string(JSON.stringify(result))
		f.close()
		print("OK ", job.id)
	if not frames.is_empty(): await capture.close()
	quit(1 if failed else 0)

func _kind(id: String) -> String:
	if id.begins_with("gen_"): return "generated"
	if id.begins_with("pmission"): return "single"
	if id.begins_with("mmission"): return "multi"
	return "campaign"

func _survey(map: ELAdventureMap) -> Dictionary:
	var w := map.width
	var h := map.height
	var objects := {}
	var art := ELAdventureArt.new(map)
	for index in map.objects.size():
		var item: Dictionary = map.objects[index].duplicate()
		item.uid = index
		item.visible = ELXml.child(item.node, "hidden").is_empty()
		item.type = "hero" if item.group == "heroes" else ("monster" if item.group == "np_heroes" else "object")
		if item.type != "object": item.alive = true
		objects[index] = item
	var grid := ELAdventureGrid.new()
	if not grid.build(map, objects):
		return {"error": grid.error}
	# Masks: terrain passable (no objects), static blocked by objects, scenery cells.
	var terrain_ok := PackedByteArray(); terrain_ok.resize(w * h)
	var walk := PackedByteArray(); walk.resize(w * h)
	var scenery := PackedByteArray(); scenery.resize(w * h)
	var water := 0
	for y in h:
		for x in w:
			var i := y * w + x
			var corners: Array[int] = [map.tile(x, y), map.tile(x + 1, y), map.tile(x + 1, y + 1), map.tile(x, y + 1)]
			var wet := corners.any(func(t: int) -> bool: return t in ELTileSet.WATER_KINDS)
			if wet: water += 1
			var cost := ELAdventureGrid.strategic_cost(map.profile.terrain_tiles, corners, int(map.roads[i]), false) if not grid.naval else ELFirstNaval.terrain_cost(map, Vector2i(x, y), false, false)
			terrain_ok[i] = int(cost > 0 and not (grid.naval and wet))
			walk[i] = int(cost > 0 and grid.blockers[i] == 0 and not wet)
	var props := 0
	var prop_area := 0
	var prop_span_cells := {}
	var prop_names := {}
	var ice_models := {}
	var ice_decor := 0
	# The original missions use solid terrain objects. Version 18 also
	# draws flat pieces that leave walking and sailing routes open.
	for piece: Dictionary in ELFirstShoreDecor.items(map):
		if piece.get("kind") == "ice":
			ice_models[piece.name] = int(ice_models.get(piece.name, 0)) + 1
			ice_decor += 1
	for id: int in objects:
		var item: Dictionary = objects[id]
		if item.group != "terrain_objects": continue
		if str(item.name).begins_with("BlueIce_"):
			ice_models[item.name] = int(ice_models.get(item.name, 0)) + 1
		props += 1
		var shape: Dictionary = grid.footprints.get(id, {})
		prop_area += shape.get("cells", []).size()
		var size: Vector2i = shape.get("size", Vector2i.ZERO)
		var span := str(maxi(size.x, size.y))
		prop_span_cells[span] = int(prop_span_cells.get(span, 0)) + shape.get("cells", []).size()
		var family := str(item.name).to_lower().rstrip("0123456789_ ")
		prop_names[family] = int(prop_names.get(family, 0)) + 1
		for cell: Vector2i in shape.get("cells", []):
			var p := cell + Vector2i(item.x, item.y)
			if grid.contains(p): scenery[p.y * w + p.x] = 1
	var land := 0
	var scenery_land := 0
	var scenery_cells := 0
	for i in w * h:
		land += terrain_ok[i]
		scenery_cells += scenery[i]
		if terrain_ok[i] and scenery[i]: scenery_land += 1
	# Castles and home distance (land steps through walkable cells, objects ignored for reach).
	var castles: Array[Vector2i] = []
	for id: int in objects:
		var item: Dictionary = objects[id]
		if int(item.owner) > 0 and ELFirstScenario.is_castle(item): castles.append(Vector2i(item.x, item.y) + Vector2i(grid.footprints.get(id, {"size": Vector2i.ONE}).size) / 2)
	var steps := _bfs(w, h, terrain_ok, castles)
	var clearance := _clearance(w, h, walk)
	# Terrain colour of each cell.
	var color_land := {}
	var terrain_corners := {}
	for corner: int in map.terrain:
		var key := str(corner & ~ELTileSet.GREY)
		terrain_corners[key] = int(terrain_corners.get(key, 0)) + 1
	var cell_color := []
	cell_color.resize(w * h)
	for y in h:
		for x in w:
			var c := ELAdventureArt.terrain_color(map.tile(x, y))
			cell_color[y * w + x] = c
			if terrain_ok[y * w + x]: color_land[c] = int(color_land.get(c, 0)) + 1
	# Zone accounting.
	var zones := {"home": {"land": 0, "scenery": 0, "sites": 0, "creatures": 0, "road": 0}, "mid": {"land": 0, "scenery": 0, "sites": 0, "creatures": 0, "road": 0}, "far": {"land": 0, "scenery": 0, "sites": 0, "creatures": 0, "road": 0}}
	var by_color := {}
	var clear_hist := {}
	var road := 0
	for y in h:
		for x in w:
			var i := y * w + x
			if not terrain_ok[i]: continue
			var zone := _zone(steps[i])
			zones[zone].land += 1
			zones[zone].scenery += scenery[i]
			var c: String = cell_color[i]
			var bc: Dictionary = by_color.get_or_add(c, {"land": 0, "scenery": 0, "sites": 0, "creatures": 0})
			bc.land += 1
			bc.scenery += scenery[i]
			if map.roads[i] > 4 and map.roads[i] < 9:
				road += 1
				zones[zone].road += 1
			if walk[i]:
				var k := str(mini(clearance[i], 8))
				clear_hist[k] = int(clear_hist.get(k, 0)) + 1
	# Sites and creatures.
	var counts := {}
	var road_access := {}
	var creatures: Array = []
	var report: Dictionary = map.get_meta("random_map_report", {})
	var guarded := {}
	for guard: int in report.get("reward_guards", {}).values():
		guarded[guard] = int(guarded.get(guard, 0)) + 1
	var sites: Array[Vector2i] = []
	for id: int in objects:
		var item: Dictionary = objects[id]
		counts[item.group] = int(counts.get(item.group, 0)) + 1
		var at := Vector2i(item.x, item.y)
		if not grid.contains(at): continue
		var i := at.y * w + at.x
		if item.group in SITE_GROUPS or (item.group == "buildings" and int(item.owner) == 0):
			sites.append(at)
			var body := Rect2i(at, grid.footprints.get(id, {}).get("size", Vector2i.ONE))
			var access: Dictionary = road_access.get_or_add(item.group, {"total": 0, "beside": 0})
			access.total += 1
			if _beside_road(map, body): access.beside += 1
			zones[_zone(steps[i])].sites += 1
			by_color.get_or_add(cell_color[i], {"land": 0, "scenery": 0, "sites": 0, "creatures": 0}).sites += 1
	for id: int in objects:
		var item: Dictionary = objects[id]
		if item.group != "np_heroes" or not item.visible: continue
		var at := Vector2i(item.x, item.y)
		if not grid.contains(at): continue
		var i := at.y * w + at.x
		var row := ELFirstMonsters.definition(map.profile, str(item.name), 2)
		var near_site := 99
		for s: Vector2i in sites: near_site = mini(near_site, maxi(absi(s.x - at.x), absi(s.y - at.y)))
		var near_road := 99
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var p := at + Vector2i(dx, dy)
				if grid.contains(p) and map.roads[p.y * w + p.x] > 4 and map.roads[p.y * w + p.x] < 9: near_road = mini(near_road, maxi(absi(dx), absi(dy)))
		# Local corridor width: clearance of the cell with the monster removed.
		zones[_zone(steps[i])].creatures += 1
		by_color.get_or_add(cell_color[i], {"land": 0, "scenery": 0, "sites": 0, "creatures": 0}).creatures += 1
		var uid := int(item.permanent_id) - 1
		var on_road := ELInterception.flood(grid, at, 2).any(func(cell: Vector2i) -> bool:
			return map.roads[cell.y * w + cell.x] in [5, 6, 7, 8])
		creatures.append({"name": item.name, "level": int(row.get("Level", 0)), "color": str(row.get("Color", "")), "ground": cell_color[i], "steps": steps[i],
			"sites": guarded.get(uid, 0), "controls_road": on_road, "gate": uid in report.get("zone_gates", []), "pass": report.get("passage_guards", {}).has(uid),
			"near_site": near_site, "near_road": near_road, "clearance": clearance[i], "x": at.x, "y": at.y})
	var creature_gap: Array = []
	for a: Dictionary in creatures:
		var best := 999
		for b: Dictionary in creatures:
			if a == b: continue
			best = mini(best, maxi(absi(a.x - b.x), absi(a.y - b.y)))
		if best < 999: creature_gap.append(best)
	var site_gap: Array = []
	for a: Vector2i in sites:
		var best := 999
		for b: Vector2i in sites:
			if a != b: best = mini(best, maxi(absi(a.x - b.x), absi(a.y - b.y)))
		if best < 999: site_gap.append(best)
	# Scenery clusters (8-connected components of scenery cells).
	var clusters := _components(w, h, scenery)
	# Routes between castles: min/median clearance along the land path.
	var routes: Array = []
	for a in castles.size():
		for b in range(a + 1, castles.size()):
			var path := _route(w, h, walk, castles[a], castles[b])
			if path.is_empty(): continue
			var cl: Array = []
			for p: Vector2i in path: cl.append(clearance[p.y * w + p.x])
			cl.sort()
			routes.append({"length": path.size(), "straight": maxi(absi(castles[a].x - castles[b].x), absi(castles[a].y - castles[b].y)),
				"min_clear": cl[0], "median_clear": cl[cl.size() / 2], "narrow_pct": 100.0 * cl.filter(func(v: int) -> bool: return v <= 1).size() / cl.size()})
	# Terrain tile patches: number of distinct tile ids and mean patch size on land.
	if not _arg("png", "").is_empty():
		var img := Image.create(w * 4, h * 4, false, Image.FORMAT_RGB8)
		for y in h:
			for x in w:
				var i := y * w + x
				var c := Color("2b4f6b")
				if terrain_ok[i]: c = Color("c9c19a")
				if terrain_ok[i] and map.roads[i] > 4 and map.roads[i] < 9: c = Color("8a6a44")
				if scenery[i]: c = Color("2f4a22")
				elif grid.blockers[i] > 0: c = Color("6b5b8f")
				elif walk[i] and clearance[i] >= 3: c = Color("e0602a")
				elif walk[i] and clearance[i] == 2: c = Color("e0d070")
				img.fill_rect(Rect2i(x * 4, (h - 1 - y) * 4, 4, 4), c)
		for cr: Dictionary in creatures:
			img.fill_rect(Rect2i(cr.x * 4, (h - 1 - cr.y) * 4, 4, 4), Color("e02020"))
		for c in castles:
			img.fill_rect(Rect2i(c.x * 4 - 6, (h - 1 - c.y) * 4 - 6, 12, 12), Color.WHITE)
		if img.save_png(_arg("png", "").path_join(_png_name + ".png")) != OK:
			return {"error": "Could not write survey image."}
	# Clearance describes terrain. Density uses the live movement grid, so
	# occupied cells and any naval water are unavailable to another actor.
	var max_open := 0
	var available := PackedByteArray()
	available.resize(w * h)
	for i in w * h:
		if walk[i]: max_open = maxi(max_open, clearance[i])
		available[i] = int(not grid.land.is_point_solid(Vector2i(i % w, i / w)) and (not grid.naval or grid.naval_water[i] == 0))
	var result := {"kind": _kind(map.id), "size": [w, h], "players": map.players.size(), "castles": castles.size(),
		"available_land": available.count(1),
		"narrow_lanes": _narrow_lanes(w, h, available),
		"scenery_edges": _scenery_edges(w, h, scenery, available),
		"terrain_corners": terrain_corners, "shoreline": _shoreline(map), "prop_span_cells": prop_span_cells,
		"ice_models": ice_models, "ice_decor": ice_decor,
		"road_access": road_access, "road_shape": _road_shape(map),
		"land": land, "water_pct": 100.0 * water / (w * h), "road_pct": 100.0 * road / maxi(land, 1),
		"scenery_props": props, "scenery_cover_pct": 100.0 * scenery_land / maxi(land, 1), "scenery_map_pct": 100.0 * scenery_cells / (w * h), "prop_mean_area": float(prop_area) / maxi(props, 1), "prop_families": prop_names,
		"scenery_clusters": clusters.count, "scenery_cluster_mean": clusters.mean, "scenery_cluster_max": clusters.max,
		"counts": counts, "zones": zones, "by_color": by_color, "color_land": color_land,
		"clearance_hist": clear_hist, "max_open": max_open, "creatures": creatures,
		"creature_gap": creature_gap, "site_gap": site_gap, "routes": routes, "relief": not map.relief.is_empty()}
	_openings(grid, objects, terrain_ok, scenery, walk, available, result)
	if result.has("progression") and report.has("starts"):
		result.progression.trade = _portal_walks(grid, objects, walk)
	return result

## Cheapest travel between interaction cells after encounters have been
## cleared. Use the movement allowance of the slowest starting hero.
func _portal_walks(grid: ELAdventureGrid, objects: Dictionary, walk: PackedByteArray) -> Dictionary:
	var portals := {}
	var day := 0
	for item: Dictionary in objects.values():
		if item.group == "heroes":
			var sight := int(grid.map.profile.table("HeroTemplates")[item.name].Sight)
			day = sight if day == 0 else mini(day, sight)
		if item.group == "factories": portals[item.uid] = item
		if item.type != "object": grid.update_actor(item.merged({"placed": false}, true))
	var coverage := DailyCoverage.new()
	coverage.build(grid.map, grid, portals, walk, day * 4)
	var shops := []
	for item: Dictionary in objects.values():
		if item.group != "laboratories": continue
		var body := Rect2i(Vector2i(item.x, item.y), grid.footprints[item.uid].size)
		var cost := _lowest_approach(body, coverage.distance, grid.map.width, grid.map.height)
		shops.append({"name": item.name, "x": item.x, "y": item.y, "cost": cost})
	return {"day": day, "shops": shops}

## A road touches the footprint or passes one step from it, including diagonals.
func _beside_road(map: ELAdventureMap, body: Rect2i) -> bool:
	var area := body.grow(1).intersection(Rect2i(0, 0, map.width, map.height))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var road := int(map.roads[y * map.width + x])
			if road > 4 and road < 9: return true
	return false

## Count land reachable from any door before fighting. A guard blocks its
## whole interception zone. A site counts once if any approach stays free.
## Off-map placeholders in the original scenarios have no playable start.
func _openings(grid: ELAdventureGrid, objects: Dictionary, land: PackedByteArray, scenery: PackedByteArray, walk: PackedByteArray, available: PackedByteArray, result: Dictionary) -> void:
	var w := grid.map.width
	var h := grid.map.height
	# Interception zones limit free movement, but they do not narrow
	# the physical passages measured on the same grid.
	var usable := available.duplicate()
	var progression := "--progression" in OS.get_cmdline_user_args() or "--reach-tiles" in OS.get_cmdline_user_args()
	var levels := PackedInt32Array()
	var single := PackedInt32Array()
	if progression:
		levels.resize(w * h)
		single.resize(w * h)
	var castles: Array[Dictionary] = []
	var sites: Array[Rect2i] = []
	var approaches := []
	for id: int in objects:
		var item: Dictionary = objects[id]
		if not item.visible: continue
		var at := Vector2i(item.x, item.y)
		if item.type == "monster" and grid.contains(at):
			var level := 0
			if progression:
				var row := ELFirstMonsters.definition(grid.map.profile, str(item.name), 2)
				level = maxi(1, int(row.get("Level", 0)))
			for cell: Vector2i in ELInterception.flood(grid, at, 2):
				var i := cell.y * w + cell.x
				usable[i] = 0
				if progression:
					# One victory cannot clear an overlapping interception zone.
					single[i] = id + 1 if levels[i] == 0 else 0
					levels[i] = maxi(levels[i], level)
		if not grid.footprints.has(id): continue
		var body := Rect2i(at, grid.footprints[id].size)
		if int(item.owner) > 0 and ELFirstScenario.is_castle(item) and grid.contains(body.get_center()):
			castles.append({"body": body, "rotation": item.rotation, "owner": item.owner,
				"color": ELXml.value(item.node, "color")})
		elif item.group in SITE_GROUPS:
			sites.append(body)
			if progression:
				approaches.append({"group": item.group, "name": item.name, "x": at.x, "y": at.y, "peaks": []})
	var results := []
	for castle: Dictionary in castles:
		var body: Rect2i = castle.body
		var doors: Array[Vector2i] = []
		var rim := body.grow(1)
		var band := body.grow(2).intersection(Rect2i(0, 0, w, h))
		var near_land := 0
		var near_scenery := 0
		var near_walk := 0
		for y in range(band.position.y, band.end.y):
			for x in range(band.position.x, band.end.x):
				var cell := Vector2i(x, y)
				if body.has_point(cell): continue
				if rim.has_point(cell): doors.append(cell)
				var i := y * w + x
				if land[i] == 0: continue
				near_land += 1
				near_scenery += scenery[i]
				near_walk += walk[i]
		var dist := _bfs(w, h, usable, doors, 0, grid)
		var free_sites := 0
		for site: Rect2i in sites:
			if _can_visit(site, dist, w, h): free_sites += 1
		var edge := mini(mini(body.position.x, body.position.y), mini(w - body.end.x, h - body.end.y))
		results.append({"owner": castle.owner, "rotation": castle.rotation, "x": body.position.x, "y": body.position.y,
			"edge": maxi(0, edge), "free_cells": dist.size() - dist.count(-1), "free_sites": free_sites,
			"color": castle.color, "wall_ground": _wall_ground(grid.map, body),
			"wall_cover": _wall_cover(grid.map, body, land, scenery),
			"wall_land": near_land, "wall_scenery": near_scenery, "wall_walk": near_walk})
		if progression: castle.doors = doors
	result.openings = results
	if progression:
		result.progression = _progression(grid, objects, levels, single, castles, sites, approaches)

## Sample the ground visible around each castle in successive bands.
## Include shore corners and clip each band at the edge of the map.
func _wall_ground(map: ELAdventureMap, body: Rect2i) -> Array:
	var corners := Rect2i(body.position, body.size + Vector2i.ONE)
	var bounds := Rect2i(0, 0, map.width + 1, map.height + 1)
	var outer := corners.grow(17).intersection(bounds)
	var bands := [{}, {}, {}]
	for y in range(outer.position.y, outer.end.y):
		var dy := maxi(corners.position.y - y, y - body.end.y)
		for x in range(outer.position.x, outer.end.x):
			var distance := maxi(dy, maxi(corners.position.x - x, x - body.end.x))
			if distance <= 0: continue
			var counts: Dictionary = bands[0 if distance <= 3 else (1 if distance <= 9 else 2)]
			var kind := map.tile(x, y) & ~ELTileSet.GREY
			counts[kind] = int(counts.get(kind, 0)) + 1
	return bands

## Measure scenery on land in the same three bands. Use tiles here, not
## corners. A tile takes its climate from the northwest corner, as in
## by_color. This distinguishes a patch of open earth from a rocky ridge.
func _wall_cover(map: ELAdventureMap, body: Rect2i, land: PackedByteArray, scenery: PackedByteArray) -> Array:
	var bands := []
	for i in 3:
		bands.append({"land": 0, "scenery": 0, "road": 0, "dry_land": 0, "dry_scenery": 0})
	var outer := body.grow(17).intersection(Rect2i(0, 0, map.width, map.height))
	for y in range(outer.position.y, outer.end.y):
		var dy := maxi(body.position.y - y, y - body.end.y + 1)
		for x in range(outer.position.x, outer.end.x):
			var i := y * map.width + x
			if not land[i]: continue
			var distance := maxi(dy, maxi(body.position.x - x, x - body.end.x + 1))
			if distance <= 0: continue
			var band: Dictionary = bands[0 if distance <= 3 else (1 if distance <= 9 else 2)]
			band.land += 1
			band.scenery += scenery[i]
			if map.roads[i] > 4 and map.roads[i] < 9: band.road += 1
			if ELAdventureArt.terrain_color(map.tile(x, y) & ~ELTileSet.GREY) in ["Red", "Black"]:
				band.dry_land += 1
				band.dry_scenery += scenery[i]
	return bands

## Freeze the initial interception zones, then allow passage through
## the cells a defeated guard would vacate. Ships and moving armies
## are outside this comparison. An unreachable site has level -1.
func _progression(grid: ELAdventureGrid, objects: Dictionary, levels: PackedInt32Array, single: PackedInt32Array, castles: Array[Dictionary], sites: Array[Rect2i], approaches: Array) -> Dictionary:
	for id: int in objects:
		var item: Dictionary = objects[id]
		if item.visible and item.type in ["monster", "hero"]:
			var actor := item.duplicate()
			actor.placed = false
			grid.update_actor(actor)
	var homes := []
	var w := grid.map.width
	var h := grid.map.height
	for castle: Dictionary in castles:
		var peaks := _guard_levels(grid, levels, castle.doors)
		var rivals := {}
		for rival: Dictionary in castles:
			if rival.owner != castle.owner:
				rivals[rival.owner] = _lowest_approach(rival.body, peaks, w, h)
		var free := 0
		var guarded: Array[Rect2i] = []
		var prizes := PackedByteArray()
		for j in sites.size():
			var level := _lowest_approach(sites[j], peaks, w, h)
			approaches[j].peaks.append(level)
			if level == 0: free += 1
			if level <= 0: continue
			guarded.append(sites[j])
			var site: Dictionary = approaches[j]
			prizes.append(int(site.group == "artefacts" or site.name.begins_with("Rare") or site.name.begins_with("Unique")))
		var extra := _first_victory(grid, castle.doors, levels, single, peaks, guarded, prizes)
		var home := {"owner": castle.owner, "rivals": rivals,
			"one_fight_level_1": free + extra.easy, "one_fight_sites": free + extra.any,
			"new_prizes_level_1": extra.easy_prizes, "new_prizes_one_fight": extra.any_prizes}
		if "--reach-tiles" in OS.get_cmdline_user_args():
			# Row-major map coordinates. Each win list contains only the
			# newly opened cells. Movable actors vacate their starting tiles.
			var initial := PackedInt32Array()
			for i in peaks.size():
				if peaks[i] == 0: initial.append(i)
			var center: Vector2i = castle.body.get_center()
			home.reach_tiles = {"castle": [center.x, center.y], "free": initial,
				"level_1": extra.easy_tiles, "any": extra.any_tiles}
		homes.append(home)
	return {"homes": homes, "sites": approaches}

## Most new sites a single victory can open, both against level one
## and against any guard. Only zones touching the initial clearing or
## a castle door can lead to a first fight. Try each one separately.
## Maximize new prizes independently. For the overlay keep the new
## ground from the win with the most sites, breaking ties by area.
func _first_victory(grid: ELAdventureGrid, doors: Array[Vector2i], levels: PackedInt32Array, single: PackedInt32Array, peaks: PackedInt32Array, sites: Array[Rect2i], prizes: PackedByteArray) -> Dictionary:
	var best := {"easy": 0, "any": 0, "easy_prizes": 0, "any_prizes": 0,
		"easy_tiles": PackedInt32Array(), "any_tiles": PackedInt32Array()}
	var overlay := "--reach-tiles" in OS.get_cmdline_user_args()
	if sites.is_empty() and not overlay: return best
	var w := grid.map.width
	var h := grid.map.height
	var open := PackedByteArray()
	open.resize(levels.size())
	var zones := {}
	var adjacent := {}
	for door: Vector2i in doors:
		adjacent[single[door.y * w + door.x]] = true
	for i in peaks.size():
		if peaks[i] < 0: continue
		if levels[i] == 0: open[i] = 1
		elif single[i] != 0:
			zones.get_or_add(single[i], []).append(i)
			if adjacent.has(single[i]): continue
			var at := Vector2i(i % w, i / w)
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if grid.contains(next) and peaks[next.y * w + next.x] == 0:
					adjacent[single[i]] = true
					break
	for guard: int in adjacent:
		if not zones.has(guard): continue
		var cells: Array = zones[guard]
		for i: int in cells: open[i] = 1
		var dist := _bfs(w, h, open, doors, 0, grid)
		for i: int in cells: open[i] = 0
		# Touching a zone across a harbor diagonal or an overlapping
		# patrol does not mean this particular guard can be reached.
		var actor: Dictionary = grid.map.objects[guard - 1]
		if dist[int(actor.y) * w + int(actor.x)] < 0: continue
		var count := 0
		var found := 0
		for i in sites.size():
			if not _can_visit(sites[i], dist, w, h): continue
			count += 1
			found += prizes[i]
		var easy := levels[cells[0]] == 1
		var gained := PackedInt32Array()
		if overlay and (count >= best.any or (easy and count >= best.easy)):
			for i in dist.size():
				if dist[i] >= 0 and peaks[i] > 0: gained.append(i)
		if count > best.any or (count == best.any and gained.size() > best.any_tiles.size()):
			best.any = count
			best.any_tiles = gained
		best.any_prizes = maxi(best.any_prizes, found)
		if easy:
			if count > best.easy or (count == best.easy and gained.size() > best.easy_tiles.size()):
				best.easy = count
				best.easy_tiles = gained
			best.easy_prizes = maxi(best.easy_prizes, found)
		if not overlay and best.easy == sites.size(): break
	return best

## Visit in increasing order of the strongest guard crossed. Entering
## a cell has the same threshold from every direction, so the first
## visit already gives its lowest possible peak.
func _guard_levels(grid: ELAdventureGrid, levels: PackedInt32Array, doors: Array[Vector2i]) -> PackedInt32Array:
	var w := grid.map.width
	var peaks := PackedInt32Array()
	peaks.resize(levels.size())
	peaks.fill(-1)
	var buckets := []
	var highest := 0
	for level in levels: highest = maxi(highest, level)
	for i in highest + 1: buckets.append([])
	for at: Vector2i in doors:
		var i := at.y * w + at.x
		if grid.land.is_point_solid(at) or (grid.naval and grid.naval_water[i]): continue
		peaks[i] = levels[i]
		buckets[peaks[i]].append(at)
	for level in buckets.size():
		var pending: Array = buckets[level]
		var head := 0
		while head < pending.size():
			var at: Vector2i = pending[head]
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if not grid.contains(next): continue
				var i := next.y * w + next.x
				if peaks[i] >= 0 or grid.land.is_point_solid(next): continue
				if grid.naval and (grid.naval_water[i] or not ELFirstNaval.connected(grid, at, next, true, true)): continue
				peaks[i] = maxi(level, levels[i])
				buckets[peaks[i]].append(next)
	return peaks

func _lowest_approach(body: Rect2i, peaks: PackedInt32Array, w: int, h: int) -> int:
	var rim := body.grow(1).intersection(Rect2i(0, 0, w, h))
	var best := -1
	for y in range(rim.position.y, rim.end.y):
		for x in range(rim.position.x, rim.end.x):
			var level := peaks[y * w + x]
			if level < 0 or body.has_point(Vector2i(x, y)): continue
			if best < 0 or level < best: best = level
	return best

func _can_visit(site: Rect2i, dist: PackedInt32Array, w: int, h: int) -> bool:
	var rim := site.grow(1).intersection(Rect2i(0, 0, w, h))
	for y in range(rim.position.y, rim.end.y):
		for x in range(rim.position.x, rim.end.x):
			if dist[y * w + x] >= 0 and not site.has_point(Vector2i(x, y)): return true
	return false

func _zone(step: int) -> String:
	if step < 0: return "far"
	return "home" if step <= HOME else ("mid" if step <= FAR else "far")

func _bfs(w: int, h: int, ok: PackedByteArray, sources: Array[Vector2i], radius := 3, grid: ELAdventureGrid = null) -> PackedInt32Array:
	var d := PackedInt32Array(); d.resize(w * h); d.fill(-1)
	var q: Array[Vector2i] = []
	for s in sources:
		# Castles occupy their own cells; start from the nearest passable neighbour ring.
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var p := s + Vector2i(dx, dy)
				if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or not ok[p.y * w + p.x] or d[p.y * w + p.x] >= 0: continue
				d[p.y * w + p.x] = 0
				q.append(p)
	var head := 0
	while head < q.size():
		var c := q[head]; head += 1
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var n := c + Vector2i(dx, dy)
				if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h: continue
				var i := n.y * w + n.x
				if not ok[i] or d[i] >= 0: continue
				if grid != null and grid.naval and not ELFirstNaval.connected(grid, c, n, true, true): continue
				d[i] = d[c.y * w + c.x] + 1
				q.append(n)
	return d

## Chebyshev distance from each walkable cell to the nearest blocked cell or map edge.
func _clearance(w: int, h: int, walk: PackedByteArray) -> PackedInt32Array:
	var d := PackedInt32Array(); d.resize(w * h); d.fill(-1)
	var q: Array[Vector2i] = []
	for y in h:
		for x in w:
			if not walk[y * w + x] or x == 0 or y == 0 or x == w - 1 or y == h - 1:
				d[y * w + x] = 0
				q.append(Vector2i(x, y))
	var head := 0
	while head < q.size():
		var c := q[head]; head += 1
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var n := c + Vector2i(dx, dy)
				if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h: continue
				var i := n.y * w + n.x
				if d[i] >= 0: continue
				d[i] = d[c.y * w + c.x] + 1
				q.append(n)
	return d

## A straight edge has a row of scenery beside a parallel row of open
## cells. For diagonal edges also require an open orthogonal neighbor
## on that side. Count both faces of a wall if both have a clear path.
func _scenery_edges(w: int, h: int, scenery: PackedByteArray, available: PackedByteArray) -> Dictionary:
	var longest := [0, 0]
	var extended := [0, 0]
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1)]:
		var along := dir.y * w + dir.x
		var diagonal := int(dir.x != 0 and dir.y != 0)
		for side: int in [-1, 1]:
			var dx := -dir.y * side
			var dy := dir.x * side
			var length := PackedInt32Array()
			length.resize(w * h)
			for y in range(maxi(0, -dy), h - maxi(0, dy)):
				for x in range(maxi(0, -dx), w - maxi(0, dx)):
					var i := y * w + x
					if not scenery[i] or not available[i + dy * w + dx]: continue
					if diagonal and not available[i + dx] and not available[i + dy * w]: continue
					length[i] = 1
					if y >= dir.y and x >= dir.x and x - dir.x < w:
						length[i] += length[i - along]
					longest[diagonal] = maxi(longest[diagonal], length[i])
					if length[i] >= 6: extended[diagonal] += 6 if length[i] == 6 else 1
	return {"straight": longest[0], "diagonal": longest[1], "straight6": extended[0], "diagonal6": extended[1]}

## Count consecutive walkable cells flanked by obstacles on both sides.
## Ignore the map boundary as a flank. The same cell can face several
## directions, so count it only once in the area of long passages.
func _narrow_lanes(w: int, h: int, available: PackedByteArray) -> Dictionary:
	var longest := [0, 0]
	var extended := PackedByteArray()
	extended.resize(w * h)
	var runs := 0
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1)]:
		var along := dir.y * w + dir.x
		var across := dir.x * w - dir.y
		var diagonal := int(dir.x != 0 and dir.y != 0)
		var length := PackedInt32Array()
		length.resize(w * h)
		for y in range(absi(dir.x), h - absi(dir.x)):
			for x in range(dir.y, w - dir.y):
				var i := y * w + x
				if not available[i] or available[i - across] or available[i + across]: continue
				var previous := i - along
				length[i] = 1
				if previous >= 0 and x - dir.x < w and x - dir.x >= 0:
					length[i] += length[previous]
				longest[diagonal] = maxi(longest[diagonal], length[i])
				if length[i] == 4:
					runs += 1
					for j in 4: extended[i - j * along] = 1
				elif length[i] > 4:
					extended[i] = 1
	return {"straight": longest[0], "diagonal": longest[1], "runs4": runs, "cells4": extended.count(1)}

## An edge joins a dry terrain corner to a liquid one. Counting each
## edge once measures the internal shoreline without the outer map edge.
## A tile with one or three liquid corners turns that line through a bend.
func _shoreline(map: ELAdventureMap) -> Dictionary:
	var stride := map.width + 1
	var liquid := PackedByteArray()
	liquid.resize(stride * (map.height + 1))
	var edges := 0
	var turns := 0
	for y in map.height + 1:
		for x in stride:
			var i := y * stride + x
			var kind := map.tile(x, y) & ~ELTileSet.GREY
			liquid[i] = int(kind in ELTileSet.WATER_KINDS or kind == ELTileSet.LAVA_KIND)
			if x and liquid[i] != liquid[i - 1]: edges += 1
			if y and liquid[i] != liquid[i - stride]: edges += 1
			if x and y:
				var count := liquid[i] + liquid[i - 1] + liquid[i - stride] + liquid[i - stride - 1]
				if count == 1 or count == 3: turns += 1
	return {"edges": edges, "turns": turns, "corners": liquid.size()}

## Count orthogonal runs separately from isolated tiles. In the original
## missions many one-tile markings would otherwise count as whole roads.
func _road_shape(map: ELAdventureMap) -> Dictionary:
	var w := map.width
	var h := map.height
	var mask := PackedByteArray()
	mask.resize(w * h)
	for i in mask.size(): mask[i] = int(map.roads[i] > 4 and map.roads[i] < 9)
	var pieces := _components(w, h, mask, false)
	var stats := {"cells": mask.count(1), "pieces": pieces.count, "largest": pieces.max,
		"isolated": 0, "ends": 0, "turns": 0, "branches": 0, "straight": 0}
	var vertical := PackedInt32Array()
	vertical.resize(w)
	for y in h:
		var horizontal := 0
		for x in w:
			var i := y * w + x
			if not mask[i]:
				horizontal = 0
				vertical[x] = 0
				continue
			horizontal += 1
			vertical[x] += 1
			stats.straight = maxi(stats.straight, maxi(horizontal, vertical[x]))
			var across := int(x > 0 and mask[i - 1]) + int(x + 1 < w and mask[i + 1])
			var along := int(y > 0 and mask[i - w]) + int(y + 1 < h and mask[i + w])
			match across + along:
				0: stats.isolated += 1
				1: stats.ends += 1
				2: stats.turns += int(across == 1)
				_: stats.branches += 1
	return stats

func _components(w: int, h: int, mask: PackedByteArray, diagonals := true) -> Dictionary:
	var seen := PackedByteArray(); seen.resize(w * h)
	var sizes: Array[int] = []
	for start in w * h:
		if not mask[start] or seen[start]: continue
		var q: Array[int] = [start]
		seen[start] = 1
		var head := 0
		while head < q.size():
			var c := q[head]; head += 1
			var cx := c % w
			var cy := c / w
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if not diagonals and dx != 0 and dy != 0: continue
					var nx: int = cx + dx
					var ny: int = cy + dy
					if nx < 0 or ny < 0 or nx >= w or ny >= h: continue
					var i := ny * w + nx
					if mask[i] and not seen[i]:
						seen[i] = 1
						q.append(i)
		sizes.append(q.size())
	if sizes.is_empty(): return {"count": 0, "mean": 0, "max": 0}
	var total := 0
	for s in sizes: total += s
	return {"count": sizes.size(), "mean": float(total) / sizes.size(), "max": sizes.max()}

func _route(w: int, h: int, walk: PackedByteArray, a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, w, h)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	grid.update()
	for y in h:
		for x in w:
			if not walk[y * w + x]: grid.set_point_solid(Vector2i(x, y), true)
	var from := _nearest_open(w, h, walk, a)
	var to := _nearest_open(w, h, walk, b)
	if from.x < 0 or to.x < 0: return []
	return grid.get_id_path(from, to)

func _nearest_open(w: int, h: int, walk: PackedByteArray, at: Vector2i) -> Vector2i:
	for r in 6:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := at + Vector2i(dx, dy)
				if p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and walk[p.y * w + p.x]: return p
	return Vector2i(-1, -1)
