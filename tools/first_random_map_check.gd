extends SceneTree
## Asset-free integration/property checks for Etherlords I random maps.
## Run with the project's Godot version:
##   godot --headless --editor --path game --quit
##   godot --headless --path game --script ../tools/first_random_map_check.gd
## Optional --stress repeats the full configuration matrix with more seeds.
## Optional --el1=/path/to/Etherlords also checks the real installed tables.
## For one installed map use --only=sample --case=archipelago:212:96.
## The synthetic fixtures contain no original game assets. Existing user
## settings, saves and Hall of Fame data are not changed.

const Fixture = preload("first_random_map_fixture.gd")
const Survey = preload("first_map_survey.gd")
const SIZES := [64, 96, 128, 160]
const LAYOUTS := ["frontier", "lakes", "crossroads"]
const AMOUNTS := ["scarce", "normal", "rich"]
const GUARDS := ["none", "normal", "strong"]
const COLORS := ["Green", "Blue", "Red", "Black"]

var failures: Array[String] = []
var checks := 0
var generated := 0
var label := ""
var completed: Array[String] = []
var part := Vector2i(0, 1)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	part = Fixture.partition()
	if part.y == 0:
		quit(2)
		return
	var began := Time.get_ticks_msec()
	var profile := Fixture.profile()
	if _wants("configuration"): _configuration()
	if _wants("missing"): _missing_content(profile)
	if _wants("matrix"): _matrix(profile)
	if _wants("reproducibility"): _reproducibility(profile)
	if _wants("shore"): _shore_decor(profile)
	if _wants("site_values"): _site_values()
	if _wants("gate_moves"): _gate_moves(profile)
	if _wants("scenery"): _scenery_levels(profile)
	if _wants("options"): _option_effects(profile)
	if _wants("persistence"): _persistence(profile)
	if _wants("strategy"): _strategy(profile)
	if _wants("installed") or _wants("installed_layouts") or _wants("installed_persistence") or _wants("installed_placement") or _wants("sample"): _installed_content()
	label = "suite completion"
	if _wants(""):
		check(completed.size() >= 7 and generated >= 47 and checks >= 100, "every required test section completed (script errors must not produce a false pass)")
	elif checks == 0:
		check(false, "the requested section or part ran no checks")
	print("FIRST RANDOM MAP: %d checks, %d generated maps, %d failure(s), %.2f s" % [checks, generated, failures.size(), (Time.get_ticks_msec() - began) / 1000.0])
	for failure: String in failures: printerr("  " + failure)
	quit(0 if failures.is_empty() else 1)

## Installed piles use numeric model IDs. Synthetic rows use resource names.
func _single_pile(profile: ELProfile, item: Dictionary) -> bool:
	var resources: Array = ELXml.child(item.node, "resources").children
	if resources.size() != 1 or int(resources[0].attrs.amount) <= 0: return false
	var kind: String = resources[0].attrs.type
	var row: Dictionary = profile.table("ResourceCut").get(item.name, {})
	var amounts := ELResourceSites._vector("el1", row.get("DefaultResources", []))
	var shown := amounts.keys().filter(func(resource: String) -> bool: return amounts[resource] > 0)
	if shown.is_empty(): return row.get("Resource", row.get("Name", "")) == kind
	return shown.size() == 1 and shown[0] == kind

## Check the finished terrain. A border can have two equally common colors.
func _local_ether(map: ELAdventureMap, item: Dictionary) -> bool:
	var color := ELXml.value(item.node, "color", "")
	if int(item.owner) != 0 or color not in ELFirstRandomMap.COLORS: return false
	var counts := {}
	for y in range(maxi(0, item.y - 4), mini(map.height, item.y + 6)):
		for x in range(maxi(0, item.x - 4), mini(map.width, item.x + 6)):
			var ground := ELAdventureArt.terrain_color(map.tile(x, y))
			if ground in ELFirstRandomMap.COLORS: counts[ground] = int(counts.get(ground, 0)) + 1
	return counts.is_empty() or counts.get(color, 0) == counts.values().max()

func _resource_sites(profile: ELProfile, map: ELAdventureMap) -> void:
	var report: Dictionary = map.get_meta("random_map_report")
	var frontier: Array = report.get("frontier", [])
	check(frontier.size() == map.players.size() and frontier.all(func(row: Array) -> bool: return row.has("ether source") and row == frontier[0]), "matching frontier sites including a neutral ether source for every home")
	var starting := {}
	for start: Dictionary in report.starts:
		for id: int in start.sites: starting[id] = start.color
	var sources := 0
	var single := true
	for item: Dictionary in map.objects:
		if item.group == "mana_nodes":
			var uid := int(item.permanent_id) - 1
			if starting.has(uid):
				check(ELXml.value(item.node, "color") == starting[uid], "starting ether source keeps its faction color")
			else:
				sources += 1
				check(_local_ether(map, item), "neutral ether source at (%d, %d) matches the surrounding terrain" % [item.x, item.y])
		if item.group == "resource_cuts" and not _single_pile(profile, item): single = false
	check(single, "each pile contains a single resource and uses its model")
	check(sources == map.players.size(), "one extra ether source per home")
	check(_ice_layout(map), "ice sheets stay on ice, floes on water and routes clear")

## Read the model's real footprint, including the two-cell slab in either
## orientation. The ice is decoration and must never reserve a road or port.
func _ice_layout(map: ELAdventureMap) -> bool:
	var taken := {}
	for port: Dictionary in map.get_meta("first_naval", {}).get("ports", []):
		for cell: Array in [port.land, port.water]:
			taken[Vector2i(cell[0], cell[1])] = true
	var props := map.profile.table("TerrObj")
	for piece: Dictionary in ELFirstShoreDecor.items(map):
		if piece.get("kind") != "ice": continue
		if not props.has(piece.name): return false
		var shape := ELAdventureGrid.footprint(props[piece.name], int(piece.turn) / 90 * 4)
		var origin := Vector2(piece.x, piece.y) - Vector2(shape.size) * 0.5
		if origin != origin.floor(): return false
		var water: bool = piece.name in ["BlueIce_5", "BlueIce_6", "BlueIce_7"]
		for cell: Vector2i in shape.cells:
			var at := Vector2i(origin) + cell
			if not Rect2i(0, 0, map.width, map.height).has_point(at): return false
			if taken.has(at) or map.roads[at.y * map.width + at.x] != 0: return false
			taken[at] = true
			for corner: Vector2i in [at, at + Vector2i.RIGHT, at + Vector2i.DOWN, at + Vector2i.ONE]:
				if map.tile(corner.x, corner.y) != (ELFirstNaval.WATER if water else 18): return false
	return true

## Inspect the resulting map independently of the generator. Replay only
## on request so a single-case check normally needs one build.
## The command-line sampler can run several such checks in parallel.
func _sample(profile: ELProfile) -> void:
	var recipe := "frontier:212:96"
	var version := ELFirstRandomMap.VERSION
	var scenery := -1
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--case="): recipe = argument.trim_prefix("--case=")
		if argument.begins_with("--version="): version = int(argument.trim_prefix("--version="))
		if argument.begins_with("--scenery="): scenery = int(argument.trim_prefix("--scenery="))
	if version < 18 or version > ELFirstRandomMap.VERSION or scenery < -1 or scenery > 2:
		check(false, "sample requires a supported generator from version 18 on and scenery 0, 1 or 2")
		return
	label = recipe
	var fields := recipe.split(":")
	if fields.size() != 3 or fields[1].is_empty() or not fields[2].is_valid_int():
		check(false, "expected --case=preset:seed:size")
		return
	var options := {}
	for preset: Dictionary in ELFirstRandomMap.presets():
		if preset.id == fields[0]: options = ELFirstRandomMap.defaults(version).merged(preset.options, true)
	if options.is_empty():
		check(false, "unknown preset")
		return
	options.seed = fields[1]
	options.size = int(fields[2])
	if scenery >= 0: options.scenery = scenery
	var generator := ELFirstRandomMap.new()
	var before := Time.get_ticks_msec()
	var map := _generate(generator, profile, options)
	if map == null: return
	var report := generator.report
	var sample := {"case": recipe, "version": version, "scenery": options.scenery,
		"ms": Time.get_ticks_msec() - before, "hash": report.fingerprint,
		"variant": report.get("layout_variant", 0), "gates": report.get("ring_gates", []).size()}
	_resource_sites(profile, map)
	_guarded_zones(map, bool(options.naval), sample)
	_object_spacing(map, sample)
	if version >= ELFirstRandomMapV2.SCENERY_BUDGET_VERSION:
		if options.roads: check(sample.has("road_pieces"), "the road survey completed")
		var survey := Survey.new()
		var measured := survey._survey(map)
		survey.free()
		if not measured.has("creatures"):
			check(false, "the finished grid can be surveyed")
			return
		sample.cover = measured.scenery_cover_pct
		_check_posts(measured, options.guards)
	check(sample.has("visits") and sample.has("free") and sample.has("adjacent") and sample.has("mine_gap"), "all map surveys completed")
	if "--repeat" in OS.get_cmdline_user_args():
		var replay := _generate(ELFirstRandomMap.new(), profile, options)
		check(replay != null and ELFirstRandomMap.content_hash(replay) == sample.hash, "repeated generation has the same fingerprint")
	print("SAMPLE ", JSON.stringify(sample))

func _check_posts(measured: Dictionary, guards: String) -> void:
	var idle := []
	var strong := []
	var cap := 4 if guards == "strong" else 3
	for guard: Dictionary in measured.creatures:
		if guard.sites == 0 and not guard.gate and not guard["pass"]: idle.append(Vector2i(guard.x, guard.y))
		if guard.controls_road and guard.level > cap: strong.append(Vector2i(guard.x, guard.y))
	check(idle.is_empty(), "every creature holds a site, a gate or a passage: %s" % [idle])
	check(strong.is_empty(), "interception on a road respects the guard limit: %s" % [strong])

func _installed_placement(profile: ELProfile) -> void:
	label = "stock-inspired placement with installed content"
	for naval: bool in [false, true]:
		var options := {"seed": "placement-41", "size": 96 if not naval else 128, "players": 4,
			"naval": naval, "layout": "archipelago" if naval else "frontier"}
		var map := _generate(ELFirstRandomMap.new(), profile, options)
		if map == null: continue
		var state := ELAdventureSession.new()
		var started := state.start(map, 2)
		check(started, "a generated placement starts in the normal session")
		if not started: continue
		var director := ELAdventureDirector.new()
		var built := director.build(state)
		check(built, "the director builds navigation and interception for the new placement")
		if built: _placement_approaches(director, map.get_meta("random_map_report"))
		_resource_sites(profile, map)
		_guarded_zones(map, naval)
		_object_spacing(map)
		state.close()
		if not naval:
			var previous := _generate(ELFirstRandomMap.new(), profile, options.merged({"version": 9}))
			var regional := _generate(ELFirstRandomMap.new(), profile, options.merged({"version": 10}))
			if previous != null and regional != null: _regional_landscape(regional, previous)
	print("CHECKED: guarded rewards, opening routes and roadside forts on land and at sea")

## Compare the temporary placement grid with the grid used in play.
## Solid cells and both movement costs must agree, including at a port.
func _same_layout_grid(map: ELAdventureMap, objects: Dictionary, reference: ELAdventureGrid) -> bool:
	var grid := ELFirstRandomMapV2.LayoutGrid.new()
	if not grid.build(map, objects): return false
	for y in map.height:
		for x in map.width:
			var at := Vector2i(x, y)
			if grid.land.is_point_solid(at) != reference.land.is_point_solid(at): return false
			if grid.water.is_point_solid(at) != reference.water.is_point_solid(at): return false
			if grid.land.get_point_weight_scale(at) != reference.land.get_point_weight_scale(at): return false
			if grid.water.get_point_weight_scale(at) != reference.water.get_point_weight_scale(at): return false
	return true

## Rebuild the movement grid from the finished map. Only the home gates
## may stand between a castle and the rest of its opening economy.
func _guarded_zones(map: ELAdventureMap, naval: bool, sample := {}) -> void:
	var objects := {}
	for index in map.objects.size():
		var item: Dictionary = map.objects[index].duplicate()
		item.uid = int(item.permanent_id) - 1
		item.type = "hero" if item.group == "heroes" else ("monster" if item.group == "np_heroes" else "object")
		item.alive = true
		item.visible = true
		objects[item.uid] = item
	var grid := ELAdventureGrid.new()
	if not grid.build(map, objects):
		check(false, "opening routes require a valid grid")
		return
	if sample.is_empty():
		check(_same_layout_grid(map, objects, grid), "placement and gameplay grids agree on every cell")
	var report: Dictionary = map.get_meta("random_map_report", {})
	var ring_gates := {}
	for id: Variant in report.get("ring_gates", []):
		var guard: Dictionary = objects.get(int(id), {})
		check(guard.get("type") == "monster" and int(ELFirstMonsters.definition(map.profile, guard.name, 2).get("Level", 0)) == 1,
			"the castle's woodland exits have level-one guards")
		ring_gates[int(id)] = true
	var lava := map.terrain.count(ELTileSet.LAVA_KIND)
	check(lava == 0 if naval else lava * 100 <= map.terrain.size() * 7, "lava stays on land maps within the volcanic terrain budget")
	var held_by := {}
	var past_rings := {}
	for id: int in objects:
		if objects[id].type != "monster": continue
		for cell: Vector2i in ELInterception.flood(grid, Vector2i(objects[id].x, objects[id].y), 2):
			held_by[cell] = id
			if not ring_gates.has(id): past_rings[cell] = true
	if ELFirstRandomMap.configuration(map).version >= ELFirstRandomMapV2.SCENERY_BUDGET_VERSION:
		_check_finished_posts(grid, objects, held_by)
	var castles: Array[Rect2i] = []
	for id: int in objects:
		if int(objects[id].owner) > 0 and ELFirstScenario.is_castle(objects[id]): castles.append(Rect2i(Vector2i(objects[id].x, objects[id].y), grid.footprints[id].size))
	var pockets: Array[int] = []
	var visits: Array[int] = []
	var free_prizes := 0
	var apart := castles.size() == map.players.size()
	var opening_free := true
	var one_fight := true
	var free_counts: Array[int] = []
	var starts: Array = report.get("starts", [])
	for body: Rect2i in castles:
		var seen := _walk_free(map, grid, naval, body, held_by)
		pockets.append(seen.size())
		if not sample.is_empty():
			# The home counts below can miss an unguarded route to a
			# contested shop or another player's mines. Count all sites too.
			var count := 0
			for id: int in grid.footprints:
				var item: Dictionary = objects[id]
				if item.group not in Survey.SITE_GROUPS: continue
				var site := Rect2i(Vector2i(item.x, item.y), grid.footprints[id].size)
				if not _can_reach_site(seen, site): continue
				count += 1
				if item.group == "artefacts" or str(item.name).begins_with("Rare") or str(item.name).begins_with("Unique"):
					free_prizes += 1
			visits.append(count)
		for other: Rect2i in castles:
			if other != body and seen.keys().any(func(at: Vector2i) -> bool: return other.grow(1).has_point(at)): apart = false
		var gated := _walk_free(map, grid, naval, body, past_rings) if not ring_gates.is_empty() else seen
		for start: Dictionary in starts:
			if not objects.has(int(start.castle_id)) or Vector2i(objects[int(start.castle_id)].x, objects[int(start.castle_id)].y) != body.position: continue
			var cache: Array = start.get("cache", [])
			check(cache.size() == 3 and start.sites.size() == 7 and start.rewards.size() == 2, "complete starting supplies for player %d" % int(start.player))
			var supplies := ["Root", "Lotus", ELFirstRandomMap.GEMS[start.color]]
			for id: int in cache:
				if not objects.has(id) or objects[id].group != "resource_cuts": continue
				var resources: Array = ELXml.child(objects[id].node, "resources").children
				if resources.size() == 1: supplies.erase(resources[0].attrs.type)
			check(supplies.is_empty(), "starting piles provide roots, lotus and the faction gem")
			check(start.sites.any(func(id: int) -> bool: return objects.has(id) and objects[id].group == "mana_nodes"), "each home has its starting ether source")
			check(objects.has(start.get("opening_lair", -1)) or objects.has(start.get("opening_guard", -1)), "a starter encounter remains for player %d" % int(start.player))
			var free_items: Array = cache + start.rewards.slice(0, 1)
			if ring_gates.is_empty(): free_items = cache + start.sites + start.rewards
			for id: int in free_items:
				if not objects.has(id):
					opening_free = false
					continue
				var site := Rect2i(Vector2i(objects[id].x, objects[id].y), grid.footprints[id].size)
				if not _can_reach_site(seen, site): opening_free = false
			var free := 0
			for id: int in start.sites + start.rewards:
				if not objects.has(id):
					one_fight = false
					continue
				var site := Rect2i(Vector2i(objects[id].x, objects[id].y), grid.footprints[id].size)
				if not _can_reach_site(gated, site): one_fight = false
				if _can_reach_site(seen, site): free += 1
			free_counts.append(free)
	check(apart, "no castle walks to another without a fight")
	check(free_counts.size() == map.players.size(), "each castle has a matching start")
	check(not starts.is_empty() and opening_free, "every player walks to their starting piles and first scroll without a fight" if not ring_gates.is_empty() else "every player walks to their opening economy and scrolls without a fight")
	if not ring_gates.is_empty(): check(one_fight, "every player's opening economy and scrolls lie past the gates of its castle's ring and nothing else")
	# Every player starts alike: one home walks to at most one more of its
	# starting sites and scrolls without a fight than another.
	check(not free_counts.is_empty() and free_counts.max() - free_counts.min() <= 1, "every home reaches about as many of its starting sites without a fight: %s" % [free_counts])
	if sample.is_empty():
		pockets.sort()
		check(not pockets.is_empty() and pockets[pockets.size() / 2] < 300, "the median castle clearing is small: %s" % [pockets])
	else:
		sample.free = free_counts
		sample.cells = pockets
		sample.visits = visits
		sample.free_prizes = free_prizes
		if report.has("free_visits"):
			check(report.free_visits == visits, "the opening report matches every player's reachable sites")
			check(report.free_prizes == free_prizes, "the opening report matches all free rare shops and artifacts")
		var portals := 0
		for item: Dictionary in objects.values():
			if item.group == "factories" and item.name == "RarePortal": portals += 1
		sample.rare_portals = portals
		check(portals == 0 or portals == starts.size(), "rare portals come in complete sets")
		if report.has("rare_portals"):
			check(report.rare_portals == (portals > 0), "the opening report matches the rare portals")
		_frontier_routes(map, grid, objects, starts, naval, past_rings, sample)
		if ELFirstRandomMap.configuration(map).version >= ELFirstRandomMapV2.SCENERY_BUDGET_VERSION:
			_check_trade(grid, objects, sample)

## Reconstruct approaches from the actual game grid without consulting
## the generator's guard assignments. Later scenery edits must not have
## opened a shortcut past a post.
func _check_finished_posts(grid: ELAdventureGrid, objects: Dictionary, held_by: Dictionary) -> void:
	var placement := ELFirstRandomMapV2.EncounterPlacement.new(grid, PackedByteArray(), PackedByteArray())
	var stands := {}
	var doors := {}
	for item: Dictionary in objects.values():
		if item.type == "monster": doors[Vector2i(item.x, item.y)] = true
	for item: Dictionary in objects.values():
		if item.group not in ["mines", "mana_nodes", "laboratories", "factories", "artefacts", "global_spells", "additional_buildings", "resource_cuts"]: continue
		if item.group == "additional_buildings" and (not ELAdditionalBuildings.supported(item) or ELAdditionalBuildings.DUNGEONS.has(item.name)): continue
		var body := Rect2i(Vector2i(item.x, item.y), grid.footprints[item.uid].size)
		for at: Vector2i in placement._cells(body.grow(1)):
			if not body.has_point(at) and (placement._land(at) or doors.has(at)): stands.get_or_add(at, []).append(item.uid)
	var report: Dictionary = grid.map.get_meta("random_map_report", {})
	var claims: Dictionary = report.reward_guards
	var defended := {}
	var partial := {}
	for cell: Vector2i in stands:
		for site: int in stands[cell]:
			if not claims.has(site): continue
			if held_by.get(cell, -1) != claims[site]: partial[site] = cell
			defended[claims[site]] = true
	check(partial.is_empty(), "a claimed site has no unguarded approach: %s" % [partial])
	var entries: Dictionary = report.get("approach_gates", {})
	var starters: Array = report.get("ring_gates", [])
	for early: bool in [true, false]:
		var phase := {}
		for uid: int in entries:
			if (uid in starters) == early: phase[uid] = entries[uid]
		if not phase.is_empty(): _check_approach_gates(grid.map, objects, held_by, phase, [] if early else starters)
	var bypassed := []
	for item: Dictionary in objects.values():
		if item.type != "monster" or defended.has(item.uid) or entries.has(item.uid): continue
		var at := Vector2i(item.x, item.y)
		if not placement.controls_crossing(at, ELInterception.flood(grid, at, 2), held_by, stands): bypassed.append(at)
	check(bypassed.is_empty(), "every guard still controls an entrance or a route on the final grid: %s" % [bypassed])

## Play through one fight on the real movement grid. Each approach gate
## must open access to a site that no castle could already reach at this stage.
func _check_approach_gates(map: ELAdventureMap, objects: Dictionary, held_by: Dictionary, entries: Dictionary, gates: Array) -> void:
	var survivors := objects.duplicate()
	for uid: int in gates: survivors.erase(uid)
	var grid := ELAdventureGrid.new()
	if not grid.build(map, survivors):
		check(false, "approach gates require the finished grid")
		return
	var held := held_by.duplicate()
	for cell: Vector2i in held.keys():
		if held[cell] in gates: held.erase(cell)
	var doors: Array[Vector2i] = []
	for castle: Dictionary in survivors.values():
		if not ELFirstScenario.is_castle(castle): continue
		var wall := Rect2i(Vector2i(castle.x, castle.y), grid.footprints[castle.uid].size)
		var rim := wall.grow(1)
		for y in range(rim.position.y, rim.end.y):
			for x in range(rim.position.x, rim.end.x):
				var at := Vector2i(x, y)
				if not wall.has_point(at) and grid.passability(at) > 0 and not held.has(at) and not (grid.naval and ELFirstNaval.is_water(map, at)):
					doors.append(at)
	var free := _walk_steps(map, grid, grid.naval, doors.duplicate(), held)
	for guard: int in entries:
		var site: Dictionary = objects[entries[guard]]
		var body := Rect2i(Vector2i(site.x, site.y), grid.footprints[site.uid].size)
		var after := held.duplicate()
		for cell: Vector2i in held:
			if held[cell] == guard: after.erase(cell)
		var unit: Dictionary = objects[guard]
		var fallen := unit.duplicate()
		fallen.alive = false
		fallen.visible = false
		grid.update_actor(fallen)
		var won := _walk_steps(map, grid, grid.naval, doors.duplicate(), after)
		grid.update_actor(unit)
		check(not _can_reach_site(free, body) and _can_reach_site(won, body),
			"guard %d opens a route to %s at %s" % [guard, site.name, body.position])

func _check_trade(grid: ELAdventureGrid, objects: Dictionary, sample: Dictionary) -> void:
	var land := PackedByteArray()
	land.resize(grid.map.width * grid.map.height)
	land.fill(1)
	var survey := Survey.new()
	var trade := survey._portal_walks(grid, objects, land)
	survey.free()
	var longest := 0
	for shop: Dictionary in trade.shops:
		if str(shop.name).begins_with("Unique"): continue
		longest = maxi(longest, int(shop.cost))
		check(shop.cost * 2 <= trade.day * 3, "%s at %s has a portal within a day and a half (%d AP)" % [
			shop.name, Vector2i(shop.x, shop.y), shop.cost])
	sample.portal_ap = longest

func _can_reach_site(seen: Dictionary, site: Rect2i) -> bool:
	var rim := site.grow(1)
	for y in range(rim.position.y, rim.end.y):
		for x in range(rim.position.x, rim.end.x):
			var cell := Vector2i(x, y)
			if seen.has(cell) and not site.has_point(cell): return true
	return false

## Measure the final walk from the hero to each mine. Guards can be defeated,
## but trees, buildings and water still constrain the route.
func _frontier_routes(map: ELAdventureMap, grid: ELAdventureGrid, objects: Dictionary, starts: Array, naval: bool, past_rings: Dictionary, sample: Dictionary) -> void:
	# Dry maps always count actors, even with passability's actors flag off.
	# Clear them from this test grid after all the fight-free checks.
	for uid: int in grid.occupied.keys():
		grid.update_actor({"uid": uid, "alive": false})
	var list: Array = map.get_meta("random_map_report").frontier[0]
	var mines := list.filter(func(entry: String) -> bool: return entry.begins_with("mine "))
	var distances: Array = []
	for index in mines.size(): distances.append([])
	var ports: Array = map.get_meta("first_naval", {}).get("ports", [])
	sample.harbors = []
	for start: Dictionary in starts:
		var origin := Vector2i(start.x, start.y)
		if naval:
			# Start at the hero. An isolated strip beside another castle
			# wall must not make a landing count. Only the gates are gone.
			var hero: Dictionary = objects[int(start.hero_id)]
			var from_hero: Array[Vector2i] = [Vector2i(hero.x, hero.y)]
			var land := _walk_steps(map, grid, true, from_hero, past_rings, true)
			var count := 0
			for port: Dictionary in ports:
				if land.has(Vector2i(port.land[0], port.land[1])): count += 1
			sample.harbors.append(count)
			check(count >= 2, "player %d can walk to two harbors after the woodland gates" % int(start.player))
		var queue: Array[Vector2i] = [origin]
		var steps := _walk_steps(map, grid, naval, queue, {})
		var index := 0
		var sources := 0
		for id: int in start.get("frontier_sites", []):
			var site: Dictionary = objects[id]
			var body := Rect2i(Vector2i(site.x, site.y), grid.footprints[id].size)
			var shortest := map.width * map.height
			for y in range(body.position.y - 1, body.end.y + 1):
				for x in range(body.position.x - 1, body.end.x + 1):
					var cell := Vector2i(x, y)
					if not body.has_point(cell) and steps.has(cell): shortest = mini(shortest, steps[cell])
			check(shortest < map.width * map.height, "player %d can walk to frontier site %d" % [start.player, id])
			if site.group == "mana_nodes": sources += 1
			if site.group != "mines": continue
			if index < distances.size(): distances[index].append(shortest)
			index += 1
		check(index == mines.size() and sources == 1, "frontier locations match the list for player %d" % start.player)
	sample.mine_steps = distances
	sample.mine_gap = 0
	for row: Array in distances:
		if not row.is_empty(): sample.mine_gap = maxi(sample.mine_gap, row.max() - row.min())
	check(sample.mine_gap * 2 <= map.width, "frontier mine walks differ by at most half the map width (gap %d)" % sample.mine_gap)

## The cells a castle's doors reach without entering a held cell.
func _walk_free(map: ELAdventureMap, grid: ELAdventureGrid, naval: bool, body: Rect2i, held: Dictionary) -> Dictionary:
	var queue: Array[Vector2i] = []
	for y in range(body.position.y - 1, body.end.y + 1):
		for x in range(body.position.x - 1, body.end.x + 1):
			var at := Vector2i(x, y)
			if not body.has_point(at) and grid.passability(at) > 0 and not held.has(at) and not (naval and ELFirstNaval.is_water(map, at)):
				queue.append(at)
	return _walk_steps(map, grid, naval, queue, held)

func _walk_steps(map: ELAdventureMap, grid: ELAdventureGrid, naval: bool, queue: Array[Vector2i], held: Dictionary, cardinal_only := false) -> Dictionary:
	var seen := {}
	for at: Vector2i in queue: seen[at] = 0
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for delta: Vector2i in ELInterception.DIRECTIONS:
			# A naval diagonal requires both sides to be open. For harbor
			# reachability a cardinal walk also respects held side cells.
			if cardinal_only and delta.x != 0 and delta.y != 0: continue
			var next := at + delta
			if seen.has(next) or not grid.contains(next) or grid.passability(next) <= 0 or held.has(next) or (naval and ELFirstNaval.is_water(map, next)): continue
			# A diagonal cannot cut a coastal or building corner.
			if naval and not ELFirstNaval.connected(grid, at, next, true, true): continue
			seen[next] = int(seen[at]) + 1
			queue.append(next)
	return seen

## Road tiles join across edges, not corners. Ignore movable heroes and
## guards but check the actual solid footprints on the finished map.
func _castle_roads(map: ELAdventureMap, grid: ELAdventureGrid, objects: Dictionary, sample := {}) -> void:
	var recipe := ELFirstRandomMap.configuration(map)
	if recipe.version < ELFirstRandomMapV2.SCENERY_BUDGET_VERSION or not recipe.roads: return
	var w := map.width
	var group := PackedInt32Array()
	group.resize(map.roads.size())
	var pieces := 0
	var blocked: Array[Vector2i] = []
	for cell in group.size():
		if map.roads[cell] not in [5, 6, 7, 8] or group[cell] != 0: continue
		pieces += 1
		var queue: Array[int] = [cell]
		group[cell] = pieces
		var head := 0
		while head < queue.size():
			var i := queue[head]
			head += 1
			var at := Vector2i(i % w, i / w)
			# A road itself overrides movement costs. Check the ground underneath.
			var corners: Array[int] = [map.tile(at.x, at.y), map.tile(at.x + 1, at.y), map.tile(at.x + 1, at.y + 1), map.tile(at.x, at.y + 1)]
			var wet := corners.any(func(kind: int) -> bool: return kind in ELTileSet.WATER_KINDS)
			if wet or grid.blockers[i] != 0 or ELAdventureGrid.strategic_cost(map.profile.terrain_tiles, corners, 0, false) <= 0:
				blocked.append(at)
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
				var next := at + step
				var j := next.y * w + next.x
				if not grid.contains(next) or group[j] != 0 or map.roads[j] not in [5, 6, 7, 8]: continue
				group[j] = pieces
				queue.append(j)
	check(blocked.is_empty(), "roads stay on dry ground clear of solid footprints: %s" % [blocked])
	var islands := {}
	var starts: Array = map.get_meta("random_map_report").starts
	for start: Dictionary in starts:
		var road := group[start.y * w + start.x]
		var island: int = start.get("island", -1)
		var castle: Dictionary = objects[start.castle_id]
		var walls := Rect2i(Vector2i(castle.x, castle.y), grid.footprints[start.castle_id].size)
		var touches := false
		for x in range(walls.position.x, walls.end.x):
			if group[(walls.position.y - 1) * w + x] == road or group[walls.end.y * w + x] == road: touches = true
		for y in range(walls.position.y, walls.end.y):
			if group[y * w + walls.position.x - 1] == road or group[y * w + walls.end.x] == road: touches = true
		check(road > 0 and touches, "the road reaches player %d's castle through the starting tile" % start.player)
		check(islands.get_or_add(island, road) == road, "all castles on the same land share a continuous road")
	for port: Dictionary in map.get_meta("first_naval", {}).get("ports", []):
		if int(port.owner) <= 0: continue
		var road := group[port.land[1] * w + port.land[0]]
		check(road > 0 and islands.get(int(port.island), -1) == road, "the home road reaches harbor %d" % port.id)
	if not sample.is_empty(): sample.road_pieces = pieces

## In the original missions, 0.2% of creatures stand within two cells
## of another creature. Check the major sites separately from resource piles.
func _object_spacing(map: ELAdventureMap, sample := {}) -> void:
	var objects := {}
	for index in map.objects.size():
		var item: Dictionary = map.objects[index].duplicate()
		item.uid = int(item.permanent_id) - 1
		item.type = "hero" if item.group == "heroes" else ("monster" if item.group == "np_heroes" else "object")
		item.alive = true
		item.visible = true
		objects[item.uid] = item
	var grid := ELAdventureGrid.new()
	if not grid.build(map, objects):
		check(false, "spacing requires a valid grid")
		return
	_castle_roads(map, grid, objects, sample)
	var creatures: Array[Vector2i] = []
	var sites: Array[Rect2i] = []
	for id: int in objects:
		var item: Dictionary = objects[id]
		if item.type == "monster": creatures.append(Vector2i(item.x, item.y))
		elif item.group in ["mines", "mana_nodes", "laboratories", "factories", "artefacts", "global_spells", "forts"]:
			sites.append(Rect2i(Vector2i(item.x, item.y), grid.footprints.get(id, {}).get("size", Vector2i.ONE)))
	var crowded := 0
	for i in creatures.size():
		for j in range(i + 1, creatures.size()):
			if maxi(absi(creatures[i].x - creatures[j].x), absi(creatures[i].y - creatures[j].y)) <= 2: crowded += 1
	check(not creatures.is_empty() and crowded == 0, "no creature stands within two cells of another: %d pairs" % crowded)
	# Count each affected creature once, even in a cluster.
	var close := 0
	for i in creatures.size():
		for j in creatures.size():
			if i != j and maxi(absi(creatures[i].x - creatures[j].x), absi(creatures[i].y - creatures[j].y)) <= 3:
				close += 1
				break
	check(close * 10 <= creatures.size() * 3, "at most three in ten creatures stand within three cells of another: %d of %d" % [close, creatures.size()])
	if not sample.is_empty():
		sample.creatures = creatures.size()
		sample.close = close
	var touching := 0
	for i in sites.size():
		for j in sites.size():
			if i == j: continue
			var a := sites[i]
			var b := sites[j]
			if maxi(maxi(0, maxi(a.position.x - b.end.x, b.position.x - a.end.x)), maxi(0, maxi(a.position.y - b.end.y, b.position.y - a.end.y))) <= 1:
				touching += 1
				break
	check(sites.size() > 10 and touching * 4 <= sites.size(), "at most a quarter of the sites stand beside another: %d of %d" % [touching, sites.size()])
	if not sample.is_empty():
		sample.sites = sites.size()
		sample.adjacent = touching

func _regional_landscape(current: ELAdventureMap, previous: ELAdventureMap) -> void:
	var counts: Array[Dictionary] = []
	for map: ELAdventureMap in [previous, current]:
		var census := {"cliffs": 0, "dry_plants": 0, "woodland": 0, "creatures": 0}
		var props := map.profile.table("TerrObj")
		for item: Dictionary in map.objects:
			if item.group == "np_heroes": census.creatures += 1
			if item.group != "terrain_objects": continue
			var shape := ELAdventureGrid.footprint(props.get(item.name, {}), int(item.rotation))
			var name := str(item.name).to_lower()
			if maxi(shape.size.x, shape.size.y) >= 5: census.cliffs += 1
			if name.begins_with("red_tree") or name.begins_with("red_bush") or name.begins_with("blacktree") or name.begins_with("blackbush"):
				census.dry_plants += 1
			if shape.size != Vector2i.ONE and (name.begins_with("greenforest") or name.begins_with("bluepine")):
				census.woodland += 1
		counts.append(census)
	var before := counts[0]
	var after := counts[1]
	check(after.cliffs > before.cliffs and after.woodland > 0, "the installed Frontier seed has larger rock formations and multi-tree groves")
	check(after.dry_plants > 0 and after.dry_plants < before.dry_plants / 2.0, "dry vegetation is present without blanketing the Frontier seed")
	check(after.creatures > before.creatures, "the Frontier seed has more actual neutral creatures than version 9")

func _placement_approaches(director: ELAdventureDirector, report: Dictionary) -> void:
	var state := director.state
	var grid := director.grid
	var pairs: Dictionary = report.reward_guards
	var prize_count := 0
	for id: int in pairs:
		var site := state.object(id)
		var guard: Dictionary = director.interception.zones.get(pairs[id], {})
		var footprint := Rect2i(Vector2i(site.x, site.y), grid.footprints[id].size)
		var covered: bool = guard.get("cells", []).any(func(point: Vector2i) -> bool:
			return footprint.grow(1).has_point(point) and not footprint.has_point(point) and grid.passability(point) > 0
		)
		check(covered, "each placed reward guard threatens a real interaction tile")
		if site.group in ["artefacts", "global_spells"]: prize_count += 1
	check(prize_count >= 4, "optional scrolls and artifacts form guarded discoveries across the home regions")

	var safe := true
	# Version 18 puts the economy past the start pocket's gates, as the stock
	# missions do: the walk to it is by land, through a guard.
	var zoned: bool = report.has("zones")
	var avoid: Array[Vector2i] = []
	if not zoned: avoid.assign(director.interception.cells.keys())
	for start: Dictionary in report.starts:
		var hero := state.object(start.hero_id)
		var origin := Vector2i(hero.x, hero.y)
		for id: int in start.sites + start.rewards:
			var route := grid.approach(origin, state.object(id), false, avoid)
			safe = safe and not route.is_empty() and route.all(func(point: Vector2i) -> bool:
				return (zoned or not director.interception.cells.has(point)) and not (grid.naval and ELFirstNaval.is_water(state.map, point))
			)
	check(safe, "every player can reach their economy and recruitment scrolls by land" + ("" if zoned else " without entering any guard zone"))

	var forts: int = report.counts.get("forts", 0)
	var first := Vector2i(report.starts[0].x, report.starts[0].y)
	var gates: Dictionary = report.get("gated_prizes", {})
	check(gates.size() >= 2, "multiple optional prizes have a real guarded entrance")
	for id: int in gates:
		var site := state.object(id)
		var zone: Array = director.interception.zones.get(gates[id], {}).get("cells", [])
		var body := Rect2i(Vector2i(site.x, site.y), grid.footprints[id].size)
		var ring := body.grow(1)
		var stands := 0
		var guarded := 0
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				var at := Vector2i(x, y)
				if body.has_point(at) or grid.passability(at) < 1 or (grid.naval and not ELFirstNaval.interaction_mode(grid, at, site)): continue
				stands += 1
				if at in zone: guarded += 1
		var path := grid.approach(first, site)
		check(stands > 0 and stands == guarded and not path.is_empty() and path[-1] in zone,
			"every legal approach to the prize enters its guard's zone")
	check(forts > 0, "the travel network has at least one fort")
	var supplies: Dictionary = report.get("guarded_supplies", {})
	var supply_counts := {}
	for id: int in supplies:
		var cache := state.object(id)
		var guard := state.object(supplies[id])
		if cache.is_empty() or guard.is_empty():
			check(false, "frontier cache %d and its reported guard %d must both exist" % [id, supplies[id]])
			continue
		var gap := Vector2i(cache.x, cache.y) - Vector2i(guard.x, guard.y)
		var count := int(supply_counts.get(guard.uid, 0)) + 1
		supply_counts[guard.uid] = count
		check(cache.group == "resource_cuts" and guard.type == "monster" and maxi(absi(gap.x), absi(gap.y)) <= 4
			and count == 1 and not grid.approach(first, cache).is_empty(), "a reward guard has at most one reachable frontier cache")
	for item: Dictionary in state.objects.values():
		if item.group != "forts": continue
		var area := Rect2i(Vector2i(item.x, item.y), grid.footprints[item.uid].size).grow(4)
		var nearby_road := false
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				if grid.contains(Vector2i(x, y)) and state.map.roads[y * state.map.width + x] in [5, 6]: nearby_road = true
		check(nearby_road and item.type == "fort" and item.owner == -1 and item.garrison == -1
			and not ELForts.definition(state.map.profile, item).is_empty() and not grid.approach(first, item).is_empty(),
			"frontier fort is functional, empty, and accessible beside a main route")

## Whether to run a section: all of them unless --only=a,b names some, so a
## runner can spread the suite over several processes. The completion check
## ("") runs only with the whole suite.
func _wants(section: String) -> bool:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--only="): return section in argument.trim_prefix("--only=").split(",")
	return true

## With --part=k/n, whether this run leaves a matrix case to another part.
func _skips(index: int) -> bool:
	return index % part.y != part.x

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok: return
	var full := (label + ": " if not label.is_empty() else "") + what
	failures.append(full)
	printerr("FAIL: " + full)

func _configuration() -> void:
	label = "configuration"
	var defaults := ELFirstRandomMap.defaults()
	check(not defaults.is_empty(), "defaults exist")
	check(ELFirstRandomMap.normalize(defaults) == defaults, "defaults are canonical")
	check(ELFirstRandomMap.normalize(JSON.parse_string(JSON.stringify(defaults))) == defaults, "canonical settings survive JSON numeric conversion")
	check(ELFirstRandomMap.normalize({}) == defaults, "omitted options use defaults")
	for options: Dictionary in [
		{"size": 65}, {"size": 96.5}, {"size": true}, {"size": "96"},
		{"players": 1}, {"players": 5}, {"players": 2.5}, {"players": true},
		{"layout": "unknown"}, {"layout": []}, {"biome": "unknown"},
		{"guards": "unknown"}, {"resources": "unknown"}, {"starting_resources": "unknown"},
		{"faction": "White"}, {"roads": 1}, {"roads": "false"},
		{"scenery": -1}, {"scenery": 3}, {"scenery": true},
		{"castle_health": 0}, {"castle_health": 31},
		{"version": 999}, {"version": 1.5}, {"version": true},
		{"seed": []}, {"seed": "a".repeat(65)}, {"seed": "   "}]:
		check(ELFirstRandomMap.normalize(options).is_empty(), "malformed options rejected: " + JSON.stringify(options))
	var seed := defaults.duplicate(true)
	seed.seed = "A seed with spaces / 123"
	var normalized := ELFirstRandomMap.normalize(seed)
	check(not normalized.is_empty(), "text seeds are supported")
	if normalized.is_empty(): return
	var id := ELFirstRandomMap.id_for_config(normalized)
	check(id.is_valid_identifier() and ELFirstRandomMap.is_random_id(id), "generated IDs satisfy the existing save ID validation")
	check(id == ELFirstRandomMap.id_for_config(JSON.parse_string(JSON.stringify(normalized))), "IDs are stable across JSON")
	check(not ELFirstRandomMap.is_random_id("mission11") and not ELFirstRandomMap.is_random_id("Maps/../random"), "authored IDs and traversal strings are not random maps")
	print("PASS: strict configuration validation and stable map identities")
	completed.append("configuration")

func _missing_content(profile: ELProfile) -> void:
	label = "missing content"
	var generator := ELFirstRandomMap.new()
	check(generator.generate(null) == null and not generator.error.is_empty(), "a missing profile fails explicitly")
	var sequel := ELProfile.new()
	sequel.id = "el2"
	check(generator.generate(sequel) == null and not generator.error.is_empty(), "Etherlords II content cannot be used")
	var missing := Fixture.profile()
	missing.tables.HeroTemplates.clear()
	check(generator.generate(missing) == null and not generator.error.is_empty(), "missing starting heroes fail explicitly")
	missing = Fixture.profile()
	missing.tables.Buildings.clear()
	check(generator.generate(missing) == null and not generator.error.is_empty(), "missing castles fail explicitly")
	check(generator.generate(profile, {"players": 1000000}) == null and not generator.error.is_empty(), "invalid generation settings fail explicitly")
	print("PASS: incomplete installations and wrong editions fail cleanly")
	completed.append("missing content")

func _matrix(profile: ELProfile) -> void:
	var rounds := 4 if "--stress" in OS.get_cmdline_user_args() else 1
	for round_index in rounds:
		for layout_index in LAYOUTS.size():
			for players in range(2, 5):
				for size_index in SIZES.size():
					var variation := round_index * 36 + layout_index * 12 + (players - 2) * 4 + size_index
					if _skips(variation): continue
					var config := {"seed": "property-%d" % variation, "size": SIZES[size_index], "players": players,
						"layout": LAYOUTS[layout_index], "resources": AMOUNTS[(variation + 1) % 3],
						"starting_resources": AMOUNTS[variation % 3], "guards": GUARDS[variation % 3],
						"biome": "mixed" if variation % 5 == 0 else COLORS[variation % 4],
						"faction": COLORS[(variation + 1) % 4], "roads": variation % 2 == 0,
						"scenery": variation % 3, "castle_health": [20, 30, 60][variation % 3]}
					label = "%s/%d/%d/%s" % [config.layout, config.size, players, config.seed]
					var generator := ELFirstRandomMap.new()
					var map := _generate(generator, profile, config)
					if map == null: continue
					_geometry(map, config)
			print("PASS: generation/navigation matrix %s (round %d)" % [LAYOUTS[layout_index], round_index + 1])
	completed.append("matrix")

func _generate(generator: ELFirstRandomMap, profile: ELProfile, options: Dictionary) -> ELAdventureMap:
	var map := generator.generate(profile, options)
	generated += 1
	check(map != null, "generation succeeds: " + generator.error)
	return map

func _geometry(map: ELAdventureMap, options: Dictionary) -> void:
	var config := ELFirstRandomMap.normalize(options)
	check(map.width == config.size and map.height == config.size, "configured dimensions are used")
	check(map.terrain.size() == (map.width + 1) * (map.height + 1), "terrain uses corner dimensions")
	check(map.roads.size() == map.width * map.height and map.creeks.size() == map.width * map.height and map.colorless.size() == map.width * map.height, "cell grids use the correct dimensions")
	check(map.players.size() == config.players, "configured player count is used")
	check(ELFirstRandomMap.configuration(map) == config, "the complete recipe is attached to the map")
	var identifiers := {}
	var positions := true
	for item: Dictionary in map.objects:
		positions = positions and int(item.x) >= 0 and int(item.x) < map.width and int(item.y) >= 0 and int(item.y) < map.height
		if identifiers.has(int(item.permanent_id)): positions = false
		identifiers[int(item.permanent_id)] = true
	check(positions, "objects have unique IDs and valid origins")
	var state := ELAdventureSession.new()
	if not state.start(map, 1, ELFirstRandomMap.seed_for_config(config), "", 1, false):
		check(false, "the real adventure session starts: " + state.error)
		state.close()
		return
	check(not state.scenario.campaign and state.current_player == 1 and state.main_hero >= 0, "the map starts as a playable single mission")
	var director := ELAdventureDirector.new()
	if not director.build(state):
		check(false, "the real navigation director builds: " + director.error)
		state.close()
		return
	var grid := director.grid
	var collision_free := true
	# Version 18 scenery overlaps as the stock missions' does (about three in
	# ten of their scenery cells lie under two props or more); nothing may
	# overlap a building or site.
	var props_overlap := int(config.version) >= 18
	var solid := PackedInt32Array()
	solid.resize(grid.blockers.size())
	for uid: int in grid.footprints:
		var item := state.object(uid)
		if props_overlap and str(item.get("group", "")) == "terrain_objects": continue
		if str(item.get("group", "")) in ["heroes", "np_heroes"]: continue
		for cell: Vector2i in grid.footprints[uid].cells:
			var at := Vector2i(item.x, item.y) + cell
			if grid.contains(at): solid[at.y * map.width + at.x] += 1
	for index in grid.blockers.size():
		var count: int = grid.blockers[index]
		if count > 1 and not props_overlap: collision_free = false
		if props_overlap and solid[index] > 0 and count > 1: collision_free = false
	for count in grid.actor_blockers:
		if count > 1: collision_free = false
	for uid: int in grid.footprints:
		var item := state.object(uid)
		for cell: Vector2i in grid.footprints[uid].cells:
			if not grid.contains(Vector2i(item.x, item.y) + cell): collision_free = false
	check(collision_free, "real building and scenery footprints fit without overlaps")
	var hero_positions: Array[Vector2i] = []
	var initial_resources := {}
	var enough_heroes := true
	var enough_castles := true
	var fair_wallets := true
	for player in range(1, int(config.players) + 1):
		var heroes: Array[Dictionary] = []
		var castles := 0
		for item: Dictionary in state.objects.values():
			if int(item.owner) != player: continue
			if item.type == "hero": heroes.append(item)
			if ELFirstScenario.is_castle(item): castles += 1
		enough_heroes = enough_heroes and heroes.size() == 1
		enough_castles = enough_castles and castles == 1 and int(state.scenario.castles[player].health) == config.castle_health
		if initial_resources.is_empty(): initial_resources = state.players[player].resources.duplicate()
		fair_wallets = fair_wallets and initial_resources == state.players[player].resources
		for hero: Dictionary in heroes:
			var at := Vector2i(hero.x, hero.y)
			hero_positions.append(at)
			check(grid.blockers[at.y * map.width + at.x] == 0 and _terrain_cost(map, at) >= 0, "hero %d starts on legal, unblocked land" % player)
			check(int(hero.ap) > 0 and hero.cards.size() >= 8 and hero.cards.size() <= 15, "hero %d can move and has an EL1 spellbook" % player)
			check(hero.cards.all(func(card: String) -> bool: return ELSpellInventory.is_spell(map.profile, card)), "hero %d has registered spells" % player)
	check(enough_heroes and enough_castles, "every player owns exactly one hero and castle of the configured health")
	check(fair_wallets, "all players receive identical starting resources")
	check(state.players[1].color == config.faction, "the selected faction controls the human starting army")
	_opening_economy(map, state)
	var neutral_count := 0
	for item: Dictionary in state.objects.values():
		if item.type == "monster": neutral_count += 1
	check(neutral_count == 0 if config.guards == "none" else neutral_count > 0, "guard settings affect actual runtime encounters")
	if not hero_positions.is_empty():
		var reachable := _reachable(map, grid, hero_positions[0])
		var disconnected: Array[String] = []
		for item: Dictionary in state.objects.values():
			if item.group == "terrain_objects" or not item.get("visible", true): continue
			if item.type in ["hero", "monster"]:
				if not reachable[int(item.y) * map.width + int(item.x)]: disconnected.append(str(item.name))
			elif not _approachable(grid, item, reachable): disconnected.append(str(item.name))
		check(disconnected.is_empty(), "all heroes, guards and strategic sites have reachable approaches: " + ", ".join(disconnected.slice(0, 5)))
		var target := ELFirstScenario.castle_object(state, int(config.players))
		check(not grid.approach(hero_positions[0], target).is_empty(), "the actual AStar grid can route to the rival castle")
	state.close()

func _opening_economy(map: ELAdventureMap, state: ELAdventureSession) -> void:
	var details: Dictionary = map.get_meta("random_map_report", {})
	var starts: Array = details.get("starts", [])
	check(starts.size() == map.players.size(), "all starts have an auditable opening economy")
	for start: Dictionary in starts:
		var production := ELResources.empty("el1")
		var stock := {"IngredientShop": 0, "CreatureShop": 0, "SpellShop": 0, "ManaNode": 0}
		var improvement := false
		for id: int in start.get("sites", []):
			var site := state.object(id)
			if site.get("group") == "mines":
				var amounts := ELResourceSites.production(map.profile, site)
				for kind: String in amounts: production[kind] += int(amounts[kind])
			elif site.get("group") in ["factories", "laboratories"]:
				var type := str(ELBuildings.definition(map.profile, site).get("Type", ""))
				if stock.has(type): stock[type] += 1
				if type == "CreatureShop":
					for card: String in ELFirstSpellShop.authored_stock(map.profile, site, str(start.color)):
						if map.profile.table("CombatSpells")[card].get("Rarity") != "Cantrip": improvement = true
			elif site.get("group") == "mana_nodes" and ELXml.value(site.node, "color") == start.color:
				stock.ManaNode += 1
		var gem: String = {"Green": "Emerald", "Blue": "Sapphire", "Red": "Ruby", "Black": "Diamond"}[start.color]
		check(production.Root > 0 and production.Lotus > 0 and int(production[gem]) > 0, "player %d has roots, lotus and the matching faction gem" % int(start.player))
		check(stock == {"IngredientShop": 1, "CreatureShop": 1, "SpellShop": 1, "ManaNode": 1}, "player %d has a complete opening shop/mana set" % int(start.player))
		check(improvement, "player %d can purchase a non-cantrip creature at the starting shop" % int(start.player))
		var prefix: String = {"Green": "SV", "Blue": "SK", "Red": "SC", "Black": "SS"}[start.color]
		var known := ELMapPickups.available_codes(state, int(start.player))
		check(prefix + "WR" in known and not prefix + "CH" in known and not prefix + "HR" in known, "player %d starts with warrior recruitment and can discover higher summons" % int(start.player))
		var scrolls := {}
		for item: Dictionary in state.objects.values():
			if item.group != "global_spells": continue
			for code: String in ELMapPickups.scroll_spells(map.profile, item): scrolls[code] = true
		check(scrolls.has(prefix + "CH") and scrolls.has(prefix + "HR"), "player %d has both advanced recruitment scrolls to discover" % int(start.player))

func _terrain_cost(map: ELAdventureMap, at: Vector2i) -> int:
	var corners: Array[int] = [map.tile(at.x, at.y), map.tile(at.x + 1, at.y), map.tile(at.x + 1, at.y + 1), map.tile(at.x, at.y + 1)]
	return ELAdventureGrid.strategic_cost(map.profile.terrain_tiles, corners, map.roads[at.y * map.width + at.x], false)

func _reachable(map: ELAdventureMap, grid: ELAdventureGrid, start: Vector2i) -> PackedByteArray:
	# Independent flood fill: use the real terrain cost and real static
	# footprints, ignoring actors because defeating a guard clears its cell.
	var passable := PackedByteArray()
	passable.resize(map.width * map.height)
	for y in map.height:
		for x in map.width:
			var index := y * map.width + x
			passable[index] = 1 if grid.blockers[index] == 0 and _terrain_cost(map, Vector2i(x, y)) >= 0 else 0
	var seen := PackedByteArray()
	seen.resize(passable.size())
	var queue := PackedInt32Array([start.y * map.width + start.x])
	seen[queue[0]] = 1
	var cursor := 0
	while cursor < queue.size():
		var index := queue[cursor]
		cursor += 1
		var at := Vector2i(index % map.width, index / map.width)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var point := at + Vector2i(dx, dy)
				if not grid.contains(point): continue
				var next := point.y * map.width + point.x
				if not passable[next] or seen[next]: continue
				seen[next] = 1
				queue.append(next)
	return seen

func _approachable(grid: ELAdventureGrid, item: Dictionary, reachable: PackedByteArray) -> bool:
	var shape: Dictionary = grid.footprints.get(int(item.uid), {"size": Vector2i.ONE})
	var size: Vector2i = shape.size
	for y in range(-1, size.y + 1):
		for x in range(-1, size.x + 1):
			if x >= 0 and y >= 0 and x < size.x and y < size.y: continue
			var point := Vector2i(item.x + x, item.y + y)
			if grid.contains(point) and reachable[point.y * grid.map.width + point.x]: return true
	return false

func _fingerprint(map: ELAdventureMap) -> String:
	return JSON.stringify({"id": map.id, "terrain": map.terrain.hex_encode(), "roads": map.roads.hex_encode(),
		"creeks": map.creeks.hex_encode(), "colorless": map.colorless.hex_encode(), "players": map.players,
		"objects": map.objects, "mobs": map.mobs, "document": map.document}, "", true, true).sha256_text()

func _reproducibility(profile: ELProfile) -> void:
	label = "reproducibility"
	var generator := ELFirstRandomMap.new()
	var config := ELFirstRandomMap.normalize({"seed": "Repeat / seed 420", "size": 96, "players": 4, "layout": "lakes", "scenery": 2})
	var first := _generate(generator, profile, config)
	var second := _generate(generator, profile, JSON.parse_string(JSON.stringify(config)))
	if first == null or second == null: return
	check(_fingerprint(first) == _fingerprint(second), "same seed/config reproduces every grid, object and XML record")
	check(ELFirstRandomMap.content_hash(first) == ELFirstRandomMap.content_hash(second), "content hashes are repeatable")
	var other := config.duplicate()
	other.seed = "Different seed"
	var different := _generate(generator, profile, other)
	if different != null:
		check(first.id != different.id and _fingerprint(first) != _fingerprint(different), "a different seed creates a different map")
	seed(7123)
	var expected := randf()
	seed(7123)
	_generate(generator, profile, config)
	check(randf() == expected, "generation does not consume the game's global RNG")
	print("PASS: deterministic recipes, varied seeds, isolated RNG")
	completed.append("reproducibility")

## Version 16's shore pieces: a list beside an otherwise unchanged version 15
## map, repeatable, on water, clear of the harbor cells, and drawn by nothing
## without the second game.
func _shore_decor(profile: ELProfile) -> void:
	label = "shore pieces"
	for naval: bool in [true, false]:
		var options := {"seed": "shore-pieces", "size": 96, "players": 4, "layout": "archipelago" if naval else "frontier", "naval": naval}
		var previous := _generate(ELFirstRandomMap.new(), profile, options.merged({"version": 15}))
		var current := _generate(ELFirstRandomMap.new(), profile, options.merged({"version": 16}))
		var again := _generate(ELFirstRandomMap.new(), profile, options.merged({"version": 16}))
		if previous == null or current == null or again == null: continue
		check(not previous.has_meta("first_decor") and ELFirstShoreDecor.items(previous).is_empty(), "version 15 maps list no shore pieces")
		var items := ELFirstShoreDecor.items(current)
		check(JSON.stringify(items) == JSON.stringify(ELFirstShoreDecor.items(again)), "the shore pieces repeat for the same recipe")
		check(previous.terrain == current.terrain and previous.relief == current.relief and JSON.stringify(previous.objects) == JSON.stringify(current.objects)
			and JSON.stringify(previous.get_meta("first_naval", {})) == JSON.stringify(current.get_meta("first_naval", {})), "version 16 keeps version 15's terrain, objects and harbors")
		var harbor_cells := {}
		for port: Dictionary in current.get_meta("first_naval", {}).get("ports", []):
			harbor_cells[Vector2i(int(port.land[0]), int(port.land[1]))] = true
			harbor_cells[Vector2i(int(port.water[0]), int(port.water[1]))] = true
		var kinds := {}
		var placed := true
		for item: Dictionary in items:
			kinds[item.kind] = int(kinds.get(item.kind, 0)) + 1
			var cell := Vector2i(floori(float(item.x)), floori(float(item.y)))
			if not ELFirstShoreDecor.ROWS.has(item.name) or harbor_cells.has(cell): placed = false
			if item.kind != "dock" and not ELFirstNaval.is_water(current, cell): placed = false
		check(placed, "every piece is a known second-game row, on water and off the harbor cells")
		check(int(kinds.get("wreck", 0)) > 0, "wrecks lie in the water of %s maps" % ("naval" if naval else "overland"))
		check(int(kinds.get("dock", 0)) == current.get_meta("first_naval", {}).get("ports", []).size() and (naval or not kinds.has("ship")),
			"every harbor has a quay and moored ships only appear on naval maps")
		var decor := ELFirstShoreDecor.new()
		check(ELFirstShoreDecor.source(null) == null and ELFirstShoreDecor.source(profile) == null and decor.build(current, null) == 0 and decor.docked.is_empty(),
			"without the second game no shore piece is drawn and every harbor keeps its pier")
		decor.free()
	print("PASS: version 16 shore pieces are an independent, repeatable list")
	completed.append("shore pieces")

## Version 18: sites placed and guarded by their worth (issue #470).
func _site_values() -> void:
	label = "site values"
	var profile := Fixture.profile()
	_check_cluster_values(profile)
	for rarity: String in ["Rare", "Unique"]:
		for type: String in ["IngredientShop", "SpellShop", "CreatureShop"]:
			for level in 3:
				profile.tables.NewBuildings["%s%s%d" % [rarity, type, level]] = {"Name": rarity + type, "Type": type, "Level": level,
					"Rarity": rarity, "Model": "fixture_shop", "TextureName": "fixture", "TileSize": [3, 2]}
	for naval: bool in [false, true]:
		var options := {"seed": "site-values", "size": 96, "players": 4, "layout": "peninsulas" if naval else "frontier", "naval": naval}
		var previous := _generate(ELFirstRandomMap.new(), profile, options.merged({"version": 17}))
		var map := _generate(ELFirstRandomMap.new(), profile, options)
		if previous == null or map == null: continue
		check(not previous.objects.any(func(item: Dictionary) -> bool: return str(item.name).begins_with("Rare") or str(item.name).begins_with("Unique")), "version 17 maps have no Rare or Unique shops")
		var objects := {}
		var portals := 0
		var shops := 0
		var springs := 0
		var upgraded := 0
		var flames := 0
		for index in map.objects.size():
			var item: Dictionary = map.objects[index].duplicate()
			item.uid = int(item.permanent_id) - 1
			item.type = "hero" if item.group == "heroes" else ("monster" if item.group == "np_heroes" else "object")
			item.alive = true
			item.visible = true
			objects[item.uid] = item
			if item.name == "RareIngredientShop": portals += 1
			if item.group == "laboratories" and str(item.name).begins_with("Rare"): shops += 1
			if item.group == "mana_nodes": springs += 1
			if item.group == "mines":
				if int(ELXml.value(item.node, "level", "0")) > 0: upgraded += 1
				if item.name == "FixtureStoneMine": flames += 1
		_resource_sites(profile, map)
		check(portals == 4 and shops == 4, "each player has a Rare portal and a Rare shop to find")
		check(springs == 8, "each player has a second, neutral ether source to find")
		check(upgraded >= 4 and flames >= 4, "each player has an upgraded mine and a frozen fire mine to find")
		var grid := ELAdventureGrid.new()
		check(grid.build(map, objects), "the movement grid builds")
		_castle_roads(map, grid, objects)
		var held_by := {}
		# Zone gates hold lanes, not sites; a site beside one keeps its own guard.
		var gates: Array = map.get_meta("random_map_report", {}).get("zone_gates", [])
		for id: int in objects:
			if objects[id].type != "monster" or id in gates: continue
			for cell: Vector2i in ELInterception.flood(grid, Vector2i(objects[id].x, objects[id].y), 2): held_by.get_or_add(cell, {})[id] = true
		var crowded: Array[String] = []
		for id: int in objects:
			if not objects[id].group in ELFirstRandomMapV2.SITE_GUARDS or ELAdditionalBuildings.DUNGEONS.has(objects[id].name): continue
			var body := Rect2i(Vector2i(objects[id].x, objects[id].y), grid.footprints[id].size)
			var guards := {}
			for y in range(body.position.y - 1, body.end.y + 1):
				for x in range(body.position.x - 1, body.end.x + 1):
					if not body.has_point(Vector2i(x, y)): guards.merge(held_by.get(Vector2i(x, y), {}))
			if guards.size() > 1: crowded.append(str(objects[id].name))
		check(crowded.size() <= 1, "a site has one guard: " + ", ".join(crowded))
	print("PASS: piles, contested sites and single guards")
	completed.append("site values")

func _check_cluster_values(profile: ELProfile) -> void:
	var builder := ELFirstRandomMapV2.new()
	builder._profile = profile
	builder.config = ELFirstRandomMap.defaults()
	var items := {
		1: {"group": "resource_cuts"}, 2: {"group": "resource_cuts"}, 3: {"group": "resource_cuts"},
		4: {"group": "mines", "name": "FixtureRootMine", "node": {}},
		5: {"group": "mines", "name": "FixtureStoneMine", "node": {}}}
	var single := builder._post_level([1], items, 10)
	check(builder._post_level([1, 2], items, 10) == single + 1, "two equal prizes increase a guard by one tier")
	check(builder._post_level([1, 2, 3], items, 10) > single + 1, "a group of three is worth more than a pair")
	check(builder._post_level([1, 2, 4], items, 10) == builder._post_level([4], items, 10), "a mine includes its supplies")
	check(builder._post_level([1, 2, 5], items, 10) > builder._post_level([5], items, 10), "frozen fire and extra piles count separately")
	builder.config.version = 18
	check(builder._post_level([1, 2, 3], items, 10) == single, "old maps keep the single highest level")

## Count blocked cells rather than models. A cliff can occupy the same
## area as dozens of bushes and neighboring props can share cells.
func _climate_regions() -> void:
	label = "climate regions"
	var gen := ELFirstRandomMapV2.new()
	var map := ELAdventureMap.new()
	map.width = 10
	map.height = 6
	var stride := map.width + 1
	map.terrain.resize(stride * (map.height + 1))
	gen.config = {"biome": "mixed", "version": 19}
	gen._map = map
	gen._anchors.assign([Vector2i(1, 1), Vector2i(8, 1)])
	gen._colors.assign(["Green", "Red"])
	gen._reward_centers.append({"point": Vector2(1, 5)})
	gen._palette = {"Green": [0], "Red": [8]}
	gen._landscape.resize(map.terrain.size())
	for y in range(map.height + 1):
		for x in range(stride):
			var sea := x >= 7 and y in [2, 3, 4]
			map.terrain[y * stride + x] = 16 if sea else (0 if x < 5 else 8)
	# A tongue of the neighboring climate, a detached speck, a distinct
	# treasure region and an outlying two-corner islet split by the border.
	map.terrain[stride + 3] = 8
	map.terrain[stride + 4] = 8
	map.terrain[3 * stride + 1] = 8
	map.terrain[5 * stride + 1] = 8
	map.terrain[3 * stride + 8] = 0
	map.terrain[3 * stride + 9] = 8
	gen._connect_climates()
	check(map.tile(3, 1) == 8 and map.tile(1, 3) == 0, "irregular borders stay connected and detached patches join the surrounding climate")
	check(map.tile(1, 5) == 8, "a treasure region keeps its own climate")
	check(map.tile(8, 3) == map.tile(9, 3) and map.tile(8, 2) == 16, "a small island has one climate and keeps its coastline")
	check(gen._ground(Vector2i(1, 3)) == 0, "later ground edits reuse the region map")

func _guard_detours() -> void:
	label = "guard detours"
	var grid := ELAdventureGrid.new()
	grid.map = ELAdventureMap.new()
	grid.map.width = 15
	grid.map.height = 15
	grid.land.region = Rect2i(0, 0, 15, 15)
	grid.land.update()
	var placement := ELFirstRandomMapV2.EncounterPlacement.new(grid, PackedByteArray(), PackedByteArray())
	var at := Vector2i(7, 7)
	var zone: Array[Vector2i] = [at]
	var closed := {at: 6}
	for delta: Vector2i in ELInterception.DIRECTIONS:
		zone.append(at + delta)
		closed[at + delta] = 6
	grid.land.set_point_solid(at, true)
	check(not placement.controls_crossing(at, zone, closed, {}), "a creature in an open field has no post")
	var approaches := {at: [11], at + Vector2i.UP: [11, 12]}
	var guards := ELFirstRandomMapV2.EncounterPlacement.guarded_sites(approaches, closed)
	check(guards == {11: 6, 12: 6}, "a creature in a doorway holds both rewards when all entrances are covered")
	var side := at + Vector2i.UP * 2
	approaches[side] = [11]
	guards = ELFirstRandomMapV2.EncounterPlacement.guarded_sites(approaches, closed)
	check(guards == {12: 6}, "one open side removes only the bypassable site from a cluster")
	closed[side] = 7
	guards = ELFirstRandomMapV2.EncounterPlacement.guarded_sites(approaches, closed)
	check(guards == {12: 6}, "two separate posts covering different doors are not a sole reward guard")
	closed.erase(side)
	grid.naval = true
	grid.naval_water.resize(15 * 15)
	var coast: Array[Vector2i] = [at, at + Vector2i(-1, -1), at + Vector2i.DOWN]
	var free := PackedByteArray()
	free.resize(15 * 15)
	free[5 * 15 + 6] = 1
	grid.naval_water[7 * 15 + 6] = 1
	grid.land.set_point_solid(at + Vector2i.UP, true)
	check(not placement.opens_approach(at, coast, coast[2], free), "a diagonal across water and a wall intercepts but does not open a route")
	grid.land.set_point_solid(at + Vector2i.UP, false)
	coast.append(at + Vector2i.UP)
	check(placement.opens_approach(at, coast, coast[2], free), "one open side lets a hero reach the site through the post")
	grid.naval = false
	for x in 15:
		if x not in [6, 7, 8, 11]: grid.land.set_point_solid(Vector2i(x, 7), true)
	check(not placement.controls_crossing(at, zone, closed, {}), "an open parallel crossing lets heroes around the creature")
	closed[Vector2i(11, 7)] = true
	check(placement.controls_crossing(at, zone, closed, {}), "a second post seals the other crossing")
	var generator := ELFirstRandomMapV2.new()
	generator._map = grid.map
	generator.config = {"version": 19}
	grid.actor_blockers.resize(15 * 15)
	grid.actor_blockers[at.y * 15 + at.x] = 1
	var close := at + Vector2i.RIGHT * 3
	var far := at + Vector2i.RIGHT * 4
	var other := at + Vector2i.LEFT * 4
	check(generator._spaced_posts(grid, [close, far, other]) == [far, other, close],
		"prefer room between encounters while keeping equally spaced choices in score order")
	check(generator._spaced_posts(grid, [close]) == [close], "a narrow gate keeps its only legal defender")
	generator.config.version = 18
	check(generator._spaced_posts(grid, [close, far]) == [close, far], "a legacy map keeps its original gate order")

## Force the only legal relocation onto the shoulder of a road or the
## approach to an already guarded site. The old gate starts clear of both.
func _gate_moves(profile: ELProfile) -> void:
	_prize_sightlines()
	label = "moving a gate"
	var origin := Vector2i(6, 7)
	var spot := Vector2i(9, 7)
	var edge := spot + Vector2i(1, 1)
	var map := ELAdventureMap.new()
	map.profile = profile
	map.width = 15
	map.height = 15
	map.terrain.resize(16 * 16)
	map.roads.resize(15 * 15)
	map.roads[edge.y * 15 + edge.x] = 5
	var grid := ELAdventureGrid.new()
	check(grid.build(map, {}), "the gate test has walkable terrain")
	var builder := ELFirstRandomMapV2.new()
	builder._map = map
	builder._profile = profile
	builder.config = ELFirstRandomMap.defaults()
	builder._guard_safe.resize(map.roads.size())
	builder._reserved.resize(map.roads.size())
	builder._gate_apron.resize(map.roads.size())
	builder._gate_apron.fill(1)
	builder._gate_apron[builder._index(spot)] = 0
	var placement := ELFirstRandomMapV2.EncounterPlacement.new(grid, builder._guard_safe, PackedByteArray())
	var guard := {"permanent_id": 1, "name": "FixtureGuard6", "x": origin.x, "y": origin.y,
		"node": {"children": [{"attrs": {"x": str(origin.x), "y": str(origin.y)}}]}}
	map.objects.append(guard)
	grid.update_actor({"uid": 0, "x": origin.x, "y": origin.y, "type": "monster", "alive": true, "visible": true})
	var positions := {0: origin}
	var count := PackedInt32Array()
	count.resize(map.roads.size())
	var held := PackedByteArray()
	held.resize(map.roads.size())
	var fights := builder._fights_from_castles(placement, held)
	var beside := held.duplicate()
	var move := func(stands: Dictionary) -> Vector2i:
		return builder._move_gate(placement, guard, stands, positions, count, held, fights, beside, [], {})
	check(move.call({}) == ELFirstRandomMapV2.NO_SPOT, "a high-level gate cannot move within interception range of a road")
	guard.name = "FixtureGuard3"
	builder._reward_guards[11] = 2
	check(move.call({edge: [11]}) == ELFirstRandomMapV2.NO_SPOT, "a gate cannot become a second guard at the same site")
	check(grid.occupied[0] == origin and positions[0] == origin and held.count(1) == 0, "a rejected move leaves the original gate in place")
	check(move.call({}) == spot and grid.occupied[0] == spot and positions[0] == spot, "a legal roadside move updates the gate and the movement grid")
	check(Vector2i(guard.x, guard.y) == spot and guard.node.children[0].attrs == {"x": str(spot.x), "y": str(spot.y)}, "the serialized gate follows its grid position")
	builder.config.guards = "strong"
	check(builder._road_guard_cap(ELInterception.flood(grid, spot, 2)) == 4, "strong guards use a four-level road limit")
	builder.config.version = 18
	check(builder._road_guard_cap(ELInterception.flood(grid, spot, 2)) == 0, "older recipes have no roadside limit")

## With all four sides available, a spell pedestal need not hide its guard.
## A narrow bank can leave just the far side available for a defender.
func _prize_sightlines() -> void:
	label = "guard sightlines"
	var builder := ELFirstRandomMapV2.new()
	var map := ELAdventureMap.new()
	map.width = 15
	map.height = 15
	map.terrain.resize(16 * 16)
	map.roads.resize(15 * 15)
	builder._map = map
	builder.config = ELFirstRandomMap.defaults()
	builder._walk_tiles = PackedByteArray([1])
	builder._prize_scenery = {"Green": [{"name": "bush"}]}
	for mask: PackedByteArray in [builder._occupied, builder._reserved, builder._corridor,
			builder._gate_apron, builder._guard_safe, builder._scenery_paths]:
		mask.resize(map.roads.size())
	builder._exploration_access.resize(map.roads.size())
	builder._exploration_access.fill(-1)
	var site := Rect2i(7, 7, 1, 1)
	var rear := site.position + Vector2i.LEFT
	var preferred := rear + Vector2i.LEFT
	var grid := ELAdventureGrid.new()
	grid.footprints[0] = {"size": Vector2i.ONE}
	var objects := {0: {"x": 7, "y": 7, "name": "Lake", "group": "additional_buildings"}}
	var hidden := builder._behind_tall_buildings(grid, objects)
	check(hidden[builder._index(rear)] == 1 and hidden.count(1) == 1, "the rear of an altar is reserved when placing later guards")
	var post := builder._prize_gate(site, preferred)
	check(not post.is_empty() and post.guard != rear, "a reward guard stands in view when several sides work")
	builder.config.version = 18
	check(builder._behind_tall_buildings(grid, objects).count(1) == 0, "legacy altars keep their post choices")
	check(builder._prize_gate(site, preferred).get("guard") == rear, "the legacy gate faces the nearest approach")
	builder.config.version = 19
	builder._gate_apron.fill(1)
	builder._gate_apron[builder._index(rear)] = 0
	check(builder._prize_gate(site, preferred).get("guard") == rear, "the only available post still holds the prize")

	# A creature shop has a taller tower than a spell shop.
	objects[0].group = "laboratories"
	objects[0].name = "UniqueZoo"
	grid.footprints[0].size = Vector2i(3, 3)
	hidden = builder._behind_tall_buildings(grid, objects)
	check(hidden[builder._index(Vector2i(5, 8))] == 1 and hidden.count(1) == 6, "a tower can hide guards two rows back")
	objects[0].name = "UniqueLab"
	grid.footprints[0].size = Vector2i(2, 2)
	hidden = builder._behind_tall_buildings(grid, objects)
	check(hidden[builder._index(Vector2i(5, 8))] == 0 and hidden.count(1) == 2, "shorter shops leave the far approach free")

	# The top of a tall cliff projects farther than the nearby shrubs.
	map.objects.append({"x": 7, "y": 7, "group": "np_heroes", "permanent_id": 1})
	var lines: Array[Rect2i] = []
	var figures: Array[Rect2i] = []
	builder._low_foreground_cells(lines, figures)
	var cliff := Rect2i(11, 5, 4, 5)
	check(builder._covers_figure("rock_5", cliff, figures), "a high cliff four cells in front can still hide a guard")
	cliff.position.y += 2
	check(not builder._covers_figure("rock_5", cliff, figures), "the low edge of the cliff can remain beside the guard")

func _snow_and_trade() -> void:
	label = "snow and portal routes"
	var profile := Fixture.woodland_profile()
	var generator := ELFirstRandomMapV2.new()
	var map := generator.generate(profile, {"seed": "winter", "size": 64, "players": 2,
		"version": 19, "layout": "frontier", "biome": "Blue", "faction": "Blue"})
	check(map != null, "a snow map generates: " + generator.error)
	if map == null: return
	var changed := 0
	for tile: int in map.terrain:
		if ELAdventureArt.terrain_color(tile & ~ELTileSet.GREY) in ["Black", "Red", "Green"]: changed += 1
	check(changed == 0, "pine and rock ground preserves the snow climate (%d foreign corners)" % changed)
	# Check the chosen layout even if generation tried a different start.
	generator._map = map
	check(generator._check_shop_walks(), "shops have a portal within the starting heroes' movement allowance")
	for hero: Dictionary in profile.table("HeroTemplates").values(): hero.Sight = 1
	check(not generator._check_shop_walks(), "the finished board rejects an over-budget walk")

func _scenery_levels(sparse: ELProfile) -> void:
	_climate_regions()
	_guard_detours()
	_snow_and_trade()
	var profile := Fixture.woodland_profile()
	var survey := Survey.new()
	var previous := [
		"1aed3cee7c1e66c689ce843949a825d23eaf1743f0448fde9ef42ed5c7e7b51c",
		"c579f4feac91790cf43dc6f43acb0fba2afe5f47766bf219faf8f89ced78d05f",
		"c8ee0f8f2029a387bef28e61fc824e16ed86e53adde91517942f42b4aaad6952"]
	var base := {"seed": "groves", "size": 64, "players": 2, "layout": "frontier", "naval": false}
	for level in 3:
		label = "v18 scenery %d" % level
		var legacy := ELFirstRandomMap.new()
		var old := _generate(legacy, sparse, base.merged({"version": 18, "scenery": level}))
		if old == null: continue
		check(legacy.report.fingerprint == previous[level], "an old recipe still produces the exact saved map")
		check((_group_count(old, "terrain_objects") == 0) == (level == 0), "only legacy Minimal removes all scenery")
	for naval: bool in [false, true]:
		var options := base.merged({"layout": "archipelago", "naval": true, "size": 96, "players": 4}, true) if naval else base
		var cover := 0.0
		var plan := -1
		var castles := []
		for level in 3:
			label = "%s scenery %d" % [options.layout, level]
			var generator := ELFirstRandomMap.new()
			var map := _generate(generator, profile, options.merged({"scenery": level}))
			if map == null: continue
			var measured := survey._survey(map)
			check(not measured.has("error"), "the finished grid can be surveyed")
			if measured.has("error"): continue
			_check_posts(measured, generator.config.guards)
			var share := float(measured.scenery_cover_pct)
			check(ELFirstRandomMapScreen._overview(map).cover == roundi(share), "preview cover matches the navigation grid")
			check(share >= 14.0 and share < 52.0, "scenery leaves both trees and usable space (%.1f%% cover)" % share)
			check(share > cover + 4.0, "each setting adds visible cover on the same recipe")
			cover = share
			var report := generator.report
			var before := int(report.scenery_plan.before)
			var homes: Array = report.starts.map(func(home: Dictionary) -> Vector2i: return Vector2i(home.x, home.y))
			if level > 0:
				check(plan == before and castles == homes, "the levels share the original landscape and homes")
			castles = homes
			plan = before
			check(not report.get("ring_gates", []).is_empty(), "even Minimal keeps the starting gates")
			check(int(report.free_prizes) == 0, "advanced shops and artifacts require a fight")
			for home: Dictionary in measured.openings:
				check(home.free_sites >= 4 and home.free_sites <= 8, "home supplies stay free without exposing the whole map")
	survey.free()
	completed.append("scenery")

func _option_effects(profile: ELProfile) -> void:
	label = "configuration effects"
	var generator := ELFirstRandomMap.new()
	var low := _generate(generator, profile, {"seed": "options", "size": 64, "players": 2, "roads": false, "scenery": 0, "guards": "none", "resources": "scarce", "starting_resources": "scarce"})
	var high := _generate(generator, profile, {"seed": "options", "size": 64, "players": 2, "roads": true, "scenery": 2, "guards": "strong", "resources": "rich", "starting_resources": "rich"})
	if low == null or high == null: return
	check(low.roads.count(0) == low.roads.size() and high.roads.count(0) < high.roads.size(), "the roads switch changes road tiles")
	check(_group_count(low, "terrain_objects") > 0 and _group_count(high, "terrain_objects") > 0, "both settings provide cover with a sparse catalog")
	check(high.objects.size() > low.objects.size(), "richer, guarded maps contain additional content")
	var low_resources := ELResources.read_node("el1", ELXml.child(low.players[0], "start_resources"))
	var high_resources := ELResources.read_node("el1", ELXml.child(high.players[0], "start_resources"))
	var richer := true
	for kind: String in ELResources.ORIGINAL: richer = richer and int(high_resources[kind]) > int(low_resources[kind])
	check(richer, "starting economy settings change every resource allowance")
	var hashes := {}
	for layout: String in LAYOUTS:
		var map := _generate(generator, profile, {"seed": "same-layout-seed", "layout": layout, "size": 64, "scenery": 0})
		if map != null: hashes[map.terrain.hex_encode().sha256_text()] = true
	check(hashes.size() == LAYOUTS.size(), "the three layouts create different terrain")
	print("PASS: options change terrain, roads, economy, scenery and guards")
	completed.append("options")

func _group_count(map: ELAdventureMap, group: String) -> int:
	var result := 0
	for item: Dictionary in map.objects:
		if item.group == group: result += 1
	return result

func _persistence(profile: ELProfile) -> void:
	label = "save/load"
	var generator := ELFirstRandomMap.new()
	var map := _generate(generator, profile, {"seed": "checkpoint", "size": 64, "players": 3, "guards": "normal"})
	if map == null: return
	var state := ELAdventureSession.new()
	if not state.start(map, 2, ELFirstRandomMap.seed_for_config(generator.config)):
		check(false, "session starts for persistence: " + state.error)
		state.close()
		return
	var director := ELAdventureDirector.new()
	if not director.build(state):
		check(false, "director starts for persistence: " + director.error)
		state.close()
		return
	state.players[1].resources.Root += 17
	var prefix: String = {"Green": "SV", "Blue": "SK", "Red": "SC", "Black": "SS"}[state.players[1].color]
	var learned := ""
	var hero := state.object(state.main_hero)
	for item: Dictionary in state.objects.values():
		if item.group != "global_spells" or not prefix + "CH" in ELMapPickups.scroll_spells(profile, item): continue
		var route := director.grid.approach(Vector2i(hero.x, hero.y), item)
		if route.is_empty(): continue
		hero.x = route[-1].x
		hero.y = route[-1].y
		director.grid.update_actor(hero)
		if not ELMapPickups.take(director, hero, item).is_empty(): learned = prefix + "CH"
		break
	check(not learned.is_empty() and learned in ELMapPickups.available_codes(state, 1), "collecting an actual generated scroll unlocks advanced recruitment")
	check(ELSaveSlots.current_row(state).get("title", "") == map.title, "save-slot rows display the generated map title")
	check(ELHallOfFame.title(profile, "scenario", map.id) == ELRemakeText.t("Random map", profile), "Hall of Fame recognizes generated map identities in the game's language")
	var codec := ELAdventureSave.new()
	var encoded := codec.encode(director)
	check(not encoded.is_empty(), "checkpoint encodes: " + codec.error)
	if encoded.is_empty():
		state.close()
		return
	check(encoded.has("random_map"), "save embeds the canonical recipe")
	var json: Dictionary = JSON.parse_string(JSON.stringify(encoded, "", true, true))
	var restored := codec.decode(json, {"el1": profile})
	check(not restored.is_empty(), "saved JSON regenerates and restores: " + codec.error)
	if not restored.is_empty():
		var loaded: ELAdventureSession = restored.state
		check(_fingerprint(loaded.map) == _fingerprint(map), "restored terrain, placement and identities match exactly")
		check(loaded.players[1].resources == state.players[1].resources and loaded.difficulty == state.difficulty, "mutable resources and difficulty survive save/load")
		check(loaded.objects.size() == state.objects.size() and loaded.main_hero == state.main_hero, "object and hero identities survive save/load")
		check(not learned.is_empty() and learned in ELMapPickups.available_codes(loaded, 1), "collected progression scrolls survive save/load")
		loaded.close()
	var damaged: Array[Dictionary] = []
	var copy := json.duplicate(true)
	copy.erase("random_map")
	damaged.append(copy)
	copy = json.duplicate(true)
	copy.random_map.config.seed = "changed seed"
	damaged.append(copy)
	copy = json.duplicate(true)
	copy.random_map.config.erase("size")
	damaged.append(copy)
	copy = json.duplicate(true)
	copy.random_map.config.unexpected = 1
	damaged.append(copy)
	copy = json.duplicate(true)
	copy.random_map.version = 1.5
	damaged.append(copy)
	copy = json.duplicate(true)
	copy.map_hash = "wrong hash"
	damaged.append(copy)
	copy = json.duplicate(true)
	copy.map = "mission11"
	damaged.append(copy)
	for index in damaged.size():
		var rejected := codec.decode(damaged[index], {"el1": profile})
		check(rejected.is_empty() and not codec.error.is_empty(), "corrupt checkpoint %d is rejected safely" % index)
		if not rejected.is_empty(): rejected.state.close()
	if profile.root.is_empty():
		var changed := Fixture.profile()
		changed.tables.ResourceMine.Root0.Production = ["Root(3)"]
		var rejected := codec.decode(json, {"el1": changed})
		check(rejected.is_empty() and not codec.error.is_empty(), "changed source content cannot silently alter a saved map")
		if not rejected.is_empty(): rejected.state.close()
	state.close()
	print("PASS: checkpoint round trip and corrupt-recipe rejection")
	completed.append("persistence")

func _strategy(profile: ELProfile) -> void:
	label = "strategic rules"
	var generator := ELFirstRandomMap.new()
	var map := _generate(generator, profile, {"seed": "strategy", "size": 64, "players": 2, "guards": "none"})
	if map == null: return
	var state := ELAdventureSession.new()
	if not state.start(map):
		check(false, "strategic session starts")
		state.close()
		return
	var director := ELAdventureDirector.new()
	if not director.build(state):
		check(false, "strategic director builds")
		state.close()
		return
	check(ELFirstScenario.evaluate(director).is_empty(), "a new map has neither immediate victory nor defeat")
	# The legacy planner reserves its first hero for fighting and gives
	# economic orders to the free recruit supplied by the daily pass. The
	# next pass includes that recruit, exactly as an ordinary turn does.
	ELFirstAI.plan_player(director, 2, true)
	ELFirstAI.plan_player(director, 2, false)
	check(state.error.is_empty() and director.error.is_empty() and state.players[2].get("ai", {}).get("built", false), "the existing world AI can plan on generated maps")
	var orders := 0
	for hero: Dictionary in ELFirstAI.heroes_of(state, 2):
		if not hero.get("strategy_order", {}).is_empty(): orders += 1
	check(ELFirstAI.heroes_of(state, 2).size() >= 2 and orders > 0, "the legacy AI recruits a worker and gives actionable orders")
	director.smart_ai = true
	ELFirstAI.plan_player(director, 2, false)
	orders = 0
	for hero: Dictionary in ELFirstAI.heroes_of(state, 2):
		if not hero.get("strategy_order", {}).is_empty(): orders += 1
	check(orders > 0 and state.error.is_empty() and director.error.is_empty(), "the smarter world AI plans on the same generated economy")
	var recruit := state.object(generator.report.starts[1].hero_id)
	state.add_experience(recruit.uid, ELHeroProgression.threshold(profile, 5) - int(recruit.experience))
	var enemy := ELFirstScenario.castle_object(state, 1)
	var assault := {"kind": "tower", "target": enemy.uid}
	check(recruit.level == 5 and ELFirstAIPlanner.siege_ready(recruit, 0, map), "a recruited level-five hero leads sieges on current maps")
	check(not ELFirstAIPlanner.siege_ready(recruit, 0) and not ELFirstAIPlanner.siege_ready(recruit, 1, map), "earlier siege rules and support roles retain their limits")
	check(ELFirstAIPlanner.siege_nights(director, recruit, enemy) > 0 and ELFirstAI.cost(director, recruit, 0, assault) < ELFirstAI.NONE, "the AI makes a viable siege plan with the recruited hero")
	# A simulated strategic seat suppresses the Hall of Fame write while
	# using the same castle defeat and last-rival victory code.
	director._strategic_players = [1]
	ELFirstScenario.damage(state, 2, 100000)
	ELFirstScenario.end_night(director)
	check(ELFirstScenario.evaluate(director) == "win" and state.outcome == "win", "destroying the rival castle wins")
	state.close()
	state = ELAdventureSession.new()
	if state.start(map):
		director = ELAdventureDirector.new()
		if director.build(state):
			ELFirstScenario.damage(state, 1, 100000)
			ELFirstScenario.end_night(director)
			check(ELFirstScenario.evaluate(director) == "lose" and state.outcome == "lose", "losing the human castle loses")
	state.close()
	print("PASS: world AI planning and existing castle victory/defeat rules")
	completed.append("strategy")

func _installed_content() -> void:
	var folder := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--el1="): folder = argument.trim_prefix("--el1=")
	var sample := not _wants("") and _wants("sample")
	if folder.is_empty() and sample:
		if FileAccess.file_exists("user://profiles.json"):
			var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
			if saved is Dictionary: folder = str(saved.get("el1", ""))
		if folder.is_empty():
			check(false, "sample requires --el1=/path/to/Etherlords or an installed game profile")
			return
	if folder.is_empty():
		print("SKIP: original-content integration (pass --el1=/path/to/Etherlords)")
		return
	label = "installed content"
	var profile := ELProfile.new()
	if not profile.mount("el1", folder):
		check(false, "mount first-game content: " + profile.error)
		return
	if sample: _sample(profile)
	# --only=installed_layouts, installed_persistence or installed_placement
	# runs one part of this section.
	var whole := _wants("installed")
	for layout_index in ELFirstRandomMap.LAYOUTS.size():
		if not (whole or _wants("installed_layouts")) or _skips(layout_index): continue
		var layout: String = ELFirstRandomMap.LAYOUTS[layout_index]
		var generator := ELFirstRandomMap.new()
		var options := {"seed": "installed-content-check", "layout": layout, "size": 96, "players": 4}
		var map := _generate(generator, profile, options)
		if map != null: _geometry(map, options)
	for version: int in ([1, 2] if whole or _wants("installed_layouts") else []):
		var options := {"version": version, "seed": "steam-compatibility", "size": 64, "players": 2}
		if version == 2: options.merge({"layout": "archipelago", "naval": true})
		var map := _generate(ELFirstRandomMap.new(), profile, options)
		if map != null:
			check(ELFirstNaval.enabled(map) == (version == 2), "installed catalog supports legacy maps and new harbor layouts")
	if whole or _wants("installed_persistence"): _persistence(profile)
	if whole or _wants("installed_placement"): _installed_placement(profile)
