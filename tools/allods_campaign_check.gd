extends SceneTree
## Checks every map of the Allods campaign without a window: that it builds the
## same twice, that its ground can be drawn, that every place of interest can be
## reached and every gate holds, that names, cards, looks and texts exist, and
## that the chapter's script compiles and runs. Exits 1 when anything failed.
##
##   godot --headless --path game --script ../tools/allods_campaign_check.gd -- \
##       [--only=<id or .json path>] [--seconds=60] [--verbose]
##
## Reachable: walked from the main hero over the game's own grid. Friendly
## figures stand in the way, enemies count as beaten, except at a gate: for each
## actor with "gate": true the walk is repeated with the 3x3 cells it guards
## closed, and something must stay behind it ("holds": [names] on the actor says
## what). "links": [[from, to],...] of a layout are ways a script or a teleport
## opens; [from, to, NAME] is a place where a script takes the scenery NAME
## away. No link's end may be reached without it. A teleport that no link names
## is a shortcut back: its far end must be within reach on foot, and no gate may
## be passed by it. Optional guards: with the cells of all of them closed the
## "playthrough" can still be walked, none of them stands over a point of the
## layout, and what lies beside one is Kept() for him by the script. An actor with "remote": true and hidden ones need not be reached.
const PROFILES := "user://profiles.json"
const MAPS := "res://campaigns/allods/maps/"
const FRAME := 1.0 / 15.0
const GROUPS: Array[String] = ["actors", "mines", "piles", "shops", "signs", "buildings", "corpses", "forts"]
## Capitals in the scripts that are not names of the map.
const COMMON: Array[String] = ["OK"]

var failures := 0
var warnings := 0
## How high the floor under a hero may lie, how high the litter on it, and the
## height under which a thing is in his way, in units.
const STEP := 0.12
const LITTER := 0.22
const HEAD := 2.2
## The pace of a hero on the map in units a second.
const TRAVEL := 6.0
const WOUNDED := 0x800000
const SOLE := 0.25
## Ground that carries nobody: water, lava and bog.
const LIQUID := [16, 17, 19]
const WATER := 16
const BOG := 19
## Open cells cut off from the hero: fewer are a gap between bushes, more a land of its own.
const POCKET := 4
const ISLAND := 60
## They hang in the air in Evil Islands too.
const HOVERING := ["IC02", "IC03", "IC03-Great", "IC13", "IC15", "IC20", "IC22", "IC25", "IC27"]
var tag := ""
var verbose := false

## Figures can only be measured in a running tree.
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILES)) if FileAccess.file_exists(PROFILES) else null
	var host := ELProfile.new()
	if not saved is Dictionary or not host.mount("el2", str(saved.get("el2", ""))):
		printerr("Etherlords II is required: ", PROFILES, " names its folder.")
		return quit(1)
	var only := ""
	var seconds := 60.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
		elif arg.begins_with("--seconds="): seconds = float(arg.trim_prefix("--seconds="))
		elif arg == "--verbose": verbose = true
	var paths: Array[String] = []
	if only.ends_with(".json"): paths.append(only)
	else:
		for name: String in DirAccess.get_files_at(MAPS):
			if name.ends_with(".json") and (only.is_empty() or name.get_basename() == only): paths.append(MAPS + name)
	var layouts: Array[Dictionary] = []
	for path: String in paths:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary:
			tag = path.get_file()
			_fail("not a JSON object")
		elif str(parsed.get("id", "")) != path.get_file().get_basename():
			tag = path.get_file()
			_fail("its id is " + str(parsed.get("id", "")))
		else: layouts.append(parsed)
	for layout: Dictionary in layouts: _check(host, layout, seconds)
	if only.is_empty() and ELAllodsCampaignProfile.of(host) != null:
		_check_kit(ELAllodsCampaignProfile.of(host))
		_check_figures(ELAllodsCampaignProfile.of(host))
	print("allods campaign check: %d maps, %d failures, %d warnings" % [layouts.size(), failures, warnings])
	quit(1 if failures > 0 or layouts.is_empty() else 0)

func _fail(text: String) -> void:
	failures += 1
	print("FAIL %s: %s" % [tag, text])

func _warn(text: String) -> void:
	warnings += 1
	print("warn %s: %s" % [tag, text])

func _say(text: String) -> void:
	if verbose: print("     %s: %s" % [tag, text])

func _check(host: ELProfile, layout: Dictionary, seconds: float) -> void:
	tag = str(layout.id)
	var before := failures
	var mounted := mount(host, [layout], "user://allods-check")
	if mounted.profile == null: return _fail(mounted.error)
	var profile: ELAllodsCampaignProfile = mounted.profile
	var maker: GDScript = load("res://src/allods/campaign_map.gd")
	var first: Dictionary = maker.build(layout, profile)
	var second: Dictionary = maker.build(layout, profile)
	if not str(first.error).is_empty(): return _fail(first.error)
	if first.map != second.map or first.minimap != second.minimap or first.script_header != second.script_header: _fail("two builds differ")
	if str(first.map).contains("<template>ei:bonfire<"): _warn("ei:bonfire is a flame without wood")
	_check_add_on(host, layout, profile, first, seconds)
	for note: String in first.notes: _warn(note)
	_check_words(layout, profile, first)
	var map := ELAdventureMap.new()
	if not map.load_map(profile, ELAllodsCampaignProfile.map_id({"id": tag})): return _fail("load: " + map.error)
	_check_ground(map, maker)
	_check_standing(map, profile)
	var state := ELAdventureSession.new()
	if not state.start(map, 1, 212, "", 1, false): return _fail("start: " + state.error)
	var director := ELAdventureDirector.new()
	if not director.build(state): return _fail("director: " + director.error)
	_check_ways(layout, first, state, director)
	_check_groups(layout, first, state, director)
	_check_script(state, director, seconds)
	var objects := state.objects.size()
	state.close()
	print("%s %s: %dx%d, %d objects, %d fights, md5 %s" % ["ok  " if failures == before else "BAD ", tag, map.width, map.height, objects,
		layout.get("actors", []).filter(func(actor: Dictionary) -> bool: return int(actor.get("player", 0)) != 1 and not _friendly(layout, actor)).size(), str(first.map).md5_text()])

## Every piece the prefabs and styles may pick is a known one.
func _check_kit(profile: ELAllodsCampaignProfile) -> void:
	tag = "kit.json"
	var before := failures
	var seen := {}
	var known := profile.table("TerrObj")
	var waiting: Array = [JSON.parse_string(FileAccess.get_file_as_string("res://campaigns/allods/kit.json"))]
	while not waiting.is_empty():
		var part: Variant = waiting.pop_back()
		var names: Array = []
		if part is Dictionary:
			for key: String in part:
				if key in ["pieces", "plug", "low"]: names.append_array(part[key])
				elif key in ["piece", "corner"]: names.append(part[key])
				elif key == "place": names.append_array(part[key].map(func(item: Array) -> Variant: return item[0]))
				else: waiting.append(part[key])
		elif part is Array: waiting.append_array(part)
		for name: Variant in names:
			for piece: String in str(name).split("|"):
				seen[piece] = true
				if not known.has(piece): _fail("unknown scenery " + piece)
				if "_chest" in piece: _fail("a chest in a prefab cannot be opened: " + piece)
	print("%s kit.json: %d kinds of scenery" % ["ok  " if failures == before else "BAD ", seen.size()])

## The same bytes with and without Lost in Astral, or a save of one refuses to
## load in the other; and the chapter runs without it.
func _check_add_on(host: ELProfile, layout: Dictionary, profile: ELAllodsCampaignProfile, first: Dictionary, seconds: float) -> void:
	var bare := ELAllodsCampaignProfile.new()
	if not bare.open(host, ELAllodsCampaignProfile.paths(host), false) or not bare._add_campaign(host): return _fail("without the add-on: " + bare.error)
	if bare.lia: return _fail("the add-on stays on")
	if not profile.lia: _warn("Lost in Astral is not installed: the builds with and without it are not compared")
	var maker: GDScript = load("res://src/allods/campaign_map.gd")
	var other: Dictionary = maker.build(layout, bare)
	for part: String in ["map", "minimap", "script_header"]:
		if first[part] != other[part]: _fail("%s differs without Lost in Astral" % part)
	var map := ELAdventureMap.new()
	if not map.load_map(bare, ELAllodsCampaignProfile.map_id({"id": tag})): return _fail("without the add-on: " + map.error)
	var state := ELAdventureSession.new()
	if not state.start(map, 1, 212, "", 1, false): return _fail("without the add-on: " + state.error)
	var director := ELAdventureDirector.new()
	if not director.build(state): return _fail("without the add-on: " + director.error)
	if not state.vm.invoke("AlHasLia", []).filter(func(value: Variant) -> bool: return value != null).is_empty(): _fail("AlHasLia() says yes without the add-on")
	_check_script(state, director, seconds)
	for actor: Dictionary in layout.get("actors", []):
		if _lia(str(layout.mobs.get(actor.mob, {}).get("shape", ""))) and bool(state.object(int(other.ids[actor.name])).get("visible", false)): _fail("%s is shown without the add-on" % actor.name)
	state.close()

# --- Cards, looks, names, texts ---------------------------------------------

static func _lia(shape: String) -> bool:
	return shape.begins_with("Allods-IL") or shape in ["Allods-D12", "Allods-D13", "Allods-D14"]

func _check_words(layout: Dictionary, profile: ELAllodsCampaignProfile, built: Dictionary) -> void:
	var spells := profile.table("CombatSpells")
	var shapes := profile.table("Shapes")
	for name: String in layout.get("mobs", {}):
		var mob: Dictionary = layout.mobs[name]
		if not shapes.has(mob.get("shape", "")): _fail("mob %s: no look %s" % [name, mob.get("shape", "")])
		for row: Dictionary in [mob, mob.get("easy", {}), mob.get("normal", {}), mob.get("hard", {})]:
			for code: String in row.get("deck", {}):
				if not spells.has(code): _fail("mob %s: no card %s" % [name, code])
			for code: String in row.get("deck", {}):
				if code.begins_with("IL"): _fail("mob %s: %s needs Lost in Astral" % [name, code])
			var whole := mob.merged(row, true)
			var cards: Array = []
			for code: String in whole.get("deck", {}):
				for copy in int(whole.deck[code]): cards.append(code)
			var runes := str(whole.get("runes", "")).split(" ", false)
			for code in runes:
				if not profile.prepare(code): _fail("mob %s: no rune version %s" % [name, code])
				# Ether grows by one a turn: a dearer card would never be seen.
				elif int(spells[code].Cost) > maxi(7, int(spells[ELAllodsRunes.base(code)].Cost) + 3): _fail("mob %s: %s costs %d ether" % [name, code, int(spells[code].Cost)])
			if ELAllodsProfile.fitting(runes, cards).size() != runes.size(): _fail("mob %s: a rune without a card" % name)
	for body: Dictionary in layout.get("corpses", []):
		if _lia(str(body.get("figure", ""))): _fail("corpse %s needs Lost in Astral" % body.get("name", ""))
	for actor: Dictionary in layout.get("actors", []):
		if _lia(str(layout.mobs.get(actor.mob, {}).get("shape", ""))) and not actor.get("hidden", false): _fail("%s needs Lost in Astral and is not hidden" % actor.get("name", actor.mob))
		if not _friendly(layout, actor) and int(actor.get("player", 0)) != 1 and layout.mobs[actor.mob].get("deck", {}).is_empty(): _fail("%s fights without cards" % actor.get("name", actor.mob))
	for shop: Dictionary in layout.get("shops", []):
		for code: String in shop.get("spells", []):
			if not spells.has(code): _fail("shop %s: no card %s" % [shop.get("name", ""), code])
	for corpse: Dictionary in layout.get("corpses", []):
		if not shapes.has(corpse.get("figure", "")) and not layout.get("mobs", {}).has(corpse.get("figure", "")): _fail("corpse: no look %s" % corpse.get("figure", ""))
	var source := ""
	for name: String in ["common", tag]:
		var path := MAPS + name + ".scp"
		if FileAccess.file_exists(path): source += FileAccess.get_file_as_string(path) + "\n"
		elif name == tag: _warn("no script")
	# Comments and strings out of the way; the strings are looked at as keys.
	var strings: Dictionary = _json("res://campaigns/allods/strings.json", {})
	var lines := {}
	for line: Dictionary in _json("res://campaigns/allods/lines.json", []): lines[str(line.key)] = line
	source = RegEx.create_from_string("--[^\\n]*").sub(source, "", true)
	var keys: Array[String] = (load("res://src/allods/campaign_map.gd") as GDScript).text_keys(layout)
	for found: RegExMatch in RegEx.create_from_string("\"((?:AL|MV)_?[A-Z0-9]*_[A-Z0-9_]+)\"").search_all(source): keys.append(found.get_string(1))
	for key: String in keys:
		if key.is_empty(): continue
		var own: Dictionary = lines.get(key, strings.get(key, {}))
		if own.is_empty():
			if key.begins_with("AL") or key.begins_with("MV_") or profile.text(key) in ["", key]: _fail("no text " + key)
		else:
			for language: String in ["en", "ru"]:
				if str(own.get(language, "")).strip_edges().is_empty(): _fail("text %s has no %s" % [key, language])
	source = RegEx.create_from_string("\"[^\"\\n]*\"").sub(source, "\"\"", true)
	var number := tag.get_slice("_", 0).to_upper()
	for found: RegExMatch in RegEx.create_from_string("\\bPlay_S(\\d+)").search_all(source):
		var scene_key := "MV_%s_S%s_" % [number, found.get_string(1)]
		if not lines.keys().any(func(key: String) -> bool: return key.begins_with(scene_key)): _fail("no scene " + scene_key)
	var known := {}
	for text: String in [source, str(built.script_header)]:
		for found: RegExMatch in RegEx.create_from_string("\\b([A-Z][A-Z0-9_]+)\\s*=[^=]").search_all(text):
			if text != source or _set_at_top(source, found.get_start()): known[found.get_string(1)] = true
	var asked := {}
	for found: RegExMatch in RegEx.create_from_string("(?<![.\\w])([A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*)\\b(?!\\s*=[^=])").search_all(source): asked[found.get_string(1)] = true
	for name: String in asked:
		if known.has(name) or name in COMMON or name.length() < 2: continue
		# A name the script itself tests for may be missing.
		if RegEx.create_from_string("\\b(if|and|or)\\s+(not\\s+)?%s\\s+(then|and|or)" % name).search(source) != null: _say("optional name %s is missing" % name)
		else: _fail("the script uses %s, the map has no such name" % name)

## Assignments inside a function count too: scripts rename doubles that way,
## but only to names the map must have anyway.
static func _set_at_top(source: String, at: int) -> bool:
	return at == 0 or source[at - 1] == "\n"

static func _json(path: String, fallback: Variant) -> Variant:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return read if read != null else fallback

# --- Ground, ways, gates ----------------------------------------------------

func _check_ground(map: ELAdventureMap, maker: GDScript) -> void:
	var known := {}
	for y in map.height:
		for x in map.width:
			var corners: Array[int] = [map.tile(x, y) & 0x3f, map.tile(x + 1, y) & 0x3f, map.tile(x + 1, y + 1) & 0x3f, map.tile(x, y + 1) & 0x3f]
			var key := str(corners)
			if not known.has(key): known[key] = maker._blends(map.profile.terrain_tiles, corners)
			if not known[key]: _fail("ground at %d,%d cannot be drawn: %s" % [x, y, key])

## What a hero walks over lies level with the ground: figures always stand at
## its height, so a higher slab swallows their feet. Measured on the triangles
## of every piece with cells that let a hero through. Things over his head and
## low litter are no floor. A gate's hoop, its light and the slab under it
## share one middle, and the hoop is whole above the ground.
func _check_standing(map: ELAdventureMap, profile: ELAllodsCampaignProfile) -> void:
	var table := profile.table("TerrObj")
	var names := {}
	var placed: Array[Dictionary] = []
	for item: Dictionary in map.objects:
		var name := str(item.get("name", ""))
		if not name.begins_with(ELAllodsCampaignScenery.PREFIX) or not table.has(name): continue
		names[name] = true
		placed.append(item)
	var failed: Array = ELAllodsCampaignScenery.load_art(profile, names.keys())
	if not failed.is_empty(): _fail("no figure for " + ", ".join(PackedStringArray(failed)))
	var measured := {}
	var middles := {"ring": [], "disc": [], "slab": []}
	for item: Dictionary in placed:
		var name := str(item.get("name", ""))
		var prop: Array = ELAllodsCampaignScenery.PROPS[name.trim_prefix(ELAllodsCampaignScenery.PREFIX)]
		var form := str(prop[5].get("form", ""))
		if form in ["ring", "disc"]: middles[form].append(ELAdventureGrid.center(item, table[name]))
		elif prop[5].get("open") is String and prop[5].has("floor"): middles.slab.append(ELAdventureGrid.center(item, table[name]))
		if measured.has(name): continue
		measured[name] = true
		if not prop[5].get("plant", false): _measure(profile, name, table[name], form, STEP if prop[5].has("floor") else LITTER)
	for light: Vector2 in middles.disc:
		if not middles.ring.any(func(ring: Vector2) -> bool: return ring.distance_to(light) < 0.01): _fail("the light at %s is not in the middle of a hoop" % light)
	for ring: Vector2 in middles.ring:
		if not middles.slab.any(func(slab: Vector2) -> bool: return absf(slab.x - ring.x) < 0.01 and absf(slab.y - ring.y) <= 1.5): _fail("the hoop at %s does not stand on the middle of a slab" % ring)

func _measure(profile: ELAllodsCampaignProfile, name: String, row: Dictionary, form: String, step: float) -> void:
	var model: Dictionary = profile.model_resources.get(ELArchive.key(str(row.Model)), {})
	if model.is_empty(): return _fail("no figure for " + name)
	var arrays: Array = model.figures.body.arrays
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if form == "ring" or form == "disc":
		# The four blocks of the plinth come last and may reach into the ground.
		var low := INF
		for i in vertices.size() - (96 if form == "ring" else 0): low = minf(low, vertices[i].y)
		if low < 0.0: _fail("%s reaches %.2f under the ground" % [name, -low])
		return
	var size := Vector2i(int(row.TileSize[0]), int(row.TileSize[1]))
	# A slab is a floor all over; of a gate only the way through counts.
	var spots: Array[Vector2] = [Vector2.ZERO]
	if step == STEP and ELAllodsCampaignScenery.PROPS[name.trim_prefix(ELAllodsCampaignScenery.PREFIX)][5].open is String: spots.append_array([Vector2(0.5, 0.0), Vector2(-0.5, 0.0), Vector2(0.0, 0.5), Vector2(0.0, -0.5)])
	for y in size.y:
		for x in size.x:
			if int(row["Substrate" + str(y + 1)][x]) == 0: continue
			var cell := Vector2(x + 0.5 - size.x * 0.5, -(y + 0.5 - size.y * 0.5)) * ELAllodsCampaignScenery.CELL
			for off: Vector2 in spots:
				var from := Vector3(cell.x + off.x, HEAD, cell.y + off.y)
				var top := -INF
				for i in range(0, indices.size(), 3):
					var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, vertices[indices[i]], vertices[indices[i + 1]], vertices[indices[i + 2]])
					if hit != null: top = maxf(top, hit.y)
				if verbose and top > -INF: _say("%s cell %d,%d: %.2f" % [name + str(off), x, y, top])
				if top > step:
					_fail("%s is %.2f high on its open cell %d,%d: feet sink into it" % [name, top, x, y])
					break

## Every figure of the story on the map: a healthy walk and rest, legs that
## keep up with the way they make, and soles on the ground.
func _check_figures(profile: ELAllodsCampaignProfile) -> void:
	tag = "figures"
	var before := failures
	var count := 0
	var shapes := profile.table("Shapes")
	for name: String in shapes:
		if not name.begins_with("Allods-"): continue
		var row: Dictionary = shapes[name]
		var model := ELModel.new()
		root.add_child(model)
		if not model.build(profile, row.Model, str(row.Texture), str(row.get("SecTexture", ""))):
			_fail(name + " has no figure")
			model.free()
			continue
		count += 1
		model.scale = Vector3.ONE * float(row.get("AdvScale", 1.25))
		var figure: ELAllodsModels = model._animations
		# Evil Islands marks the clips of a wounded figure with this bit.
		var stored := ELModel.animation_table(ELAllodsModels.read_files(profile, figure.actor).timing)
		for clip: String in figure.entries:
			var source: Dictionary = stored.get(figure.entries[clip], {})
			if clip.left(5) in ["cwalk", "crun", "cidle", "cspec", "ctapi"] and int(source.get("code", 0)) & WOUNDED: _fail("%s plays %s as %s, a clip of a wounded figure" % [name, figure.entries[clip], clip])
		var gait: Array = ELAllodsModels.map_gait(model, TRAVEL)
		var stride: float = figure.strides.get(gait[0], 0.0) * model.scale.x * model.fps / maxf(1.0, model.timing[gait[0]].frames) * gait[1]
		# The slowest giants reach the limit of `map_gait`; the story never moves them.
		if stride > 0.0 and gait[1] < 2.0 and absf(stride / TRAVEL - 1.0) > 0.15: _fail("%s slides: its feet make %.1f units a second on a way of %.1f" % [name, stride, TRAVEL])
		elif stride <= 0.0: _say(name + " hovers or glides")
		if gait[1] > 1.5 or gait[1] < 0.6: _warn("%s has to play %s %.2f times as fast" % [name, gait[0], gait[1]])
		var low := INF
		model.play("cidle")
		model.set_process(false)
		for step in 6:
			model._process(model.timing.cidle.frames / model.fps / 6.0)
			for part: String in model.parts:
				var node: MeshInstance3D = model.parts[part]
				if node.mesh == null or not node.visible or not model.figures.has(part): continue
				for vertex: Vector3 in model.figures[part].arrays[Mesh.ARRAY_VERTEX]: low = minf(low, (node.global_transform * vertex).y)
		_say("%s: %s x%.2f, soles at %.2f" % [name, gait[0], gait[1], low])
		if low < -SOLE or (low > SOLE and not name.trim_prefix("Allods-") in HOVERING): _fail("%s stands with its soles at %.2f" % [name, low])
		model.free()
	print("%s figures: %d on the map" % ["ok  " if failures == before else "BAD ", count])

static func _friendly(layout: Dictionary, actor: Dictionary) -> bool:
	var player := int(actor.get("player", 0))
	if player == 0: return false
	if player == 1: return true
	for row: Dictionary in layout.get("players", []):
		for list: String in ["allies", "friends"]:
			for other: Variant in row.get(list, []):
				if [int(row.id), int(other)] in [[1, player], [player, 1]]: return true
	return false

## Steps from a cell to every other one, -1 where none leads.
static func _flood(state: ELAdventureSession, grid: ELAdventureGrid, start: Vector2i, closed: Dictionary, links: Array) -> PackedInt32Array:
	var width := state.map.width
	var steps := PackedInt32Array()
	steps.resize(width * state.map.height)
	steps.fill(-1)
	steps[start.y * width + start.x] = 0
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		var next: Array[Vector2i] = []
		for y in range(-1, 2):
			for x in range(-1, 2): next.append(at + Vector2i(x, y))
		for link: Array in links:
			if maxi(absi(at.x - link[0].x), absi(at.y - link[0].y)) <= 1: next.append(link[1])
		for to: Vector2i in next:
			if not grid.contains(to) or steps[to.y * width + to.x] >= 0 or closed.has(to) or grid.passability(to, false, false) < 0: continue
			steps[to.y * width + to.x] = steps[at.y * width + at.x] + 1
			queue.append(to)
	return steps

## Steps to the nearest cell beside a thing.
static func _steps_to(state: ELAdventureSession, grid: ELAdventureGrid, steps: PackedInt32Array, id: int) -> int:
	var object := state.object(id)
	var size: Vector2i = grid.footprints.get(int(object.uid), {}).get("size", Vector2i.ONE)
	var best := -1
	for y in range(-1, size.y + 1):
		for x in range(-1, size.x + 1):
			var cell := Vector2i(int(object.x) + x, int(object.y) + y)
			if not grid.contains(cell): continue
			var count := steps[cell.y * state.map.width + cell.x]
			if count >= 0 and (best < 0 or count < best): best = count
	return best

## The last cells of the way to a thing, for the designer to close.
static func _way(state: ELAdventureSession, steps: PackedInt32Array, to: Vector2i, links: Array) -> String:
	var width := state.map.width
	var at := to
	var cells: Array[String] = []
	var left := 1 << 30
	while cells.size() < 24 and left > 0:
		var best := at
		var near: Array[Vector2i] = []
		for y in range(-1, 2):
			for x in range(-1, 2): near.append(at + Vector2i(x, y))
		for link: Array in links:
			if maxi(absi(at.x - link[1].x), absi(at.y - link[1].y)) <= 1: near.append(link[0])
		for cell: Vector2i in near:
			if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= state.map.height: continue
			var count := steps[cell.y * width + cell.x]
			if count >= 0 and count < left:
				left = count
				best = cell
		if best == at: break
		at = best
		cells.append("%d,%d" % [at.x, at.y])
	return " ".join(cells)

func _check_ways(layout: Dictionary, built: Dictionary, state: ELAdventureSession, director: ELAdventureDirector) -> void:
	var hero := {}
	var friends := {}
	var gates: Array[Dictionary] = []
	for actor: Dictionary in layout.get("actors", []):
		if int(actor.get("player", 0)) == 1 and hero.is_empty(): hero = actor
		elif _friendly(layout, actor) and not actor.get("hidden", false): friends[_cell(built, actor)] = true
		if actor.get("gate", false): gates.append(actor)
	if hero.is_empty(): return _fail("no hero of player 1")
	var start := _cell(built, hero)
	var grid := director.grid
	var links := []
	var barred := _flood(state, grid, start, friends, [])
	var barriers: Array[int] = []
	for link: Array in layout.get("links", []):
		var ends := [_place(built, link[0]), _place(built, link[1])]
		if barred[ends[1].y * state.map.width + ends[1].x] >= 0: _fail("%s can be reached without its link: %s" % [link[1], _way(state, barred, ends[1], [])])
		if link.size() < 3: links.append(ends)
		else: barriers.append(int(built.ids[link[2]]))
	for building: Dictionary in layout.get("buildings", []):
		var to := str(building.get("params", "")).split(" ")
		if building.type != "Teleport" or to.size() != 2 or layout.get("links", []).any(func(link: Array) -> bool: return link[0] == building.name): continue
		var end := Vector2i(int(to[0]), int(to[1]))
		if barred[end.y * state.map.width + end.x] < 0: _fail("%s leads to %s, which nobody reaches on foot: it needs a link" % [building.name, end])
		links.append([_cell(built, building), end])
	for id: int in barriers: state.vm.invoke("ExTakeObject", [id])
	grid.rebuild(state.objects)
	var open := _flood(state, grid, start, friends, links)
	for list: String in GROUPS:
		for item: Dictionary in layout.get(list, []):
			if item == hero or item.get("remote", false) or item.get("hidden", false) or not item.has("name"): continue
			var steps := _steps_to(state, grid, open, int(built.ids[item.name]))
			if steps < 0: _fail("%s cannot be reached" % item.name)
			else: _say("%s is %d steps away" % [item.name, steps])
			if list != "actors" or _friendly(layout, item): continue
			var at := _cell(built, item)
			if maxi(absi(at.x - start.x), absi(at.y - start.y)) <= 1: _fail("%s stands beside the hero's start" % item.name)
			# Losing or declining sets the hero down just outside the guarded cells.
			# On a bridge the game then takes him for a ship, and he never moves again.
			for y in range(-3, 4):
				for x in range(-3, 4):
					var cell := at + Vector2i(x, y)
					if x * x + y * y > 8 or not grid.contains(cell): continue
					if state._water_cell(cell.x, cell.y) and grid.passability(cell, false, false) >= 0: _fail("%s guards the bridge at %s: whoever loses there is stuck" % [item.name, cell])
			for friend: Vector2i in friends:
				if maxi(absi(at.x - friend.x), absi(at.y - friend.y)) <= 1 and not item.get("duelist", false): _warn("%s guards the cell of a friend at %s" % [item.name, friend])
	_check_open(layout, built, state, grid, open, friends)
	for gate: Dictionary in gates:
		var at := _cell(built, gate)
		var closed := friends.duplicate()
		for y in range(-1, 2):
			for x in range(-1, 2): closed[at + Vector2i(x, y)] = true
		var shut := _flood(state, grid, start, closed, links)
		var behind: Array[String] = []
		for list: String in GROUPS:
			for item: Dictionary in layout.get(list, []):
				if not item.has("name") or item == gate or item == hero or item.get("hidden", false) or item.get("remote", false): continue
				if _steps_to(state, grid, shut, int(built.ids[item.name])) < 0: behind.append(str(item.name))
		if behind.is_empty(): _fail("gate %s can be walked around" % gate.name)
		for name: String in gate.get("holds", []):
			if not name in behind: _fail("%s can be reached past the gate %s by %s" % [name, gate.name, _way(state, shut, _place(built, name), links)])
		_say("behind %s: %s" % [gate.name, ", ".join(behind)])
	_check_optional(layout, built, state, grid, start, friends, links)
	for id: int in barriers:
		var object := state.object(id)
		state.vm.invoke("ExPlaceObject", [id, int(object.x), int(object.y)])
	grid.rebuild(state.objects)

## What looks like a way is one. A painted road can be walked, or walked round
## within a few steps, and leads to something. No dry strip is too thin to
## stand on, no open ground is cut off without a fence, and a bog shows water,
## reeds or stones all over, so that nobody takes it for grass.
func _check_open(layout: Dictionary, built: Dictionary, state: ELAdventureSession, grid: ELAdventureGrid, open: PackedInt32Array, friends: Dictionary) -> void:
	var map := state.map
	var w := map.width
	var h := map.height
	var used := {}
	for list: String in GROUPS:
		for item: Dictionary in layout.get(list, []):
			var at := _cell(built, item)
			var size: Vector2i = Vector2i.ONE
			if item.has("name") and built.ids.has(item.name): size = grid.footprints.get(int(state.object(int(built.ids[item.name])).uid), {}).get("size", Vector2i.ONE)
			for y in size.y:
				for x in size.x: used[at + Vector2i(x, y)] = true
	var bridges: Array[Rect2i] = []
	for bridge: Dictionary in layout.get("bridges", []):
		var from := Vector2i(int(bridge.from[0]), int(bridge.from[1]))
		var to := Vector2i(int(bridge.to[0]), int(bridge.to[1]))
		bridges.append(Rect2i(from.min(to), (from - to).abs() + Vector2i.ONE).grow(1))
	var beside := func(cell: Vector2i, rects: Array[Rect2i], far: int) -> bool: return rects.any(func(rect: Rect2i) -> bool: return rect.grow(far).has_point(cell))
	# Roads.
	var shut := {}
	for y in h:
		for x in w:
			var cell := Vector2i(x, y)
			var road: bool = built.ways[y * w + x] == 2 or [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)].all(func(off: Vector2i) -> bool: return built.painted.has((y + off.y) * (w + 1) + x + off.x))
			if road and open[y * w + x] < 0 and not friends.has(cell) and not beside.call(cell, bridges, 0): shut[cell] = true
	while not shut.is_empty():
		var run := _gather(shut, shut.keys()[0], 1)
		var ring := {}
		var goal := false
		for cell: Vector2i in run:
			shut.erase(cell)
			goal = goal or used.has(cell)
		var box := Rect2i(run[0], Vector2i.ONE)
		for cell: Vector2i in run:
			box = box.expand(cell).expand(cell + Vector2i.ONE)
			for y in range(-1, 2):
				for x in range(-1, 2):
					var near := cell + Vector2i(x, y)
					if grid.contains(near) and open[near.y * w + near.x] >= 0: ring[near] = true
		if ring.is_empty():
			if not goal: _fail("nobody reaches the road at %s" % run[0])
			continue
		# The way round, on the ground beside it.
		var near := {}
		for y in range(maxi(0, box.position.y - 3), mini(h, box.end.y + 3)):
			for x in range(maxi(0, box.position.x - 3), mini(w, box.end.x + 3)):
				if open[y * w + x] >= 0 or friends.has(Vector2i(x, y)): near[Vector2i(x, y)] = true
		var round_ := _gather(near, ring.keys()[0], 1)
		for cell: Vector2i in ring:
			if cell in round_: continue
			_fail("the road is closed at %s: no way from %s round to %s" % [run[0], ring.keys()[0], cell])
			break
	# Where roads end.
	var roads: Array = layout.get("roads", [])
	for index in roads.size():
		var road: Dictionary = roads[index]
		if int(road.get("kind", 0)) < 0: continue
		for end: Array in [road.path[0], road.path[-1]]:
			var at := Vector2(float(end[0]), float(end[1]))
			var cell := Vector2i(int(at.x), int(at.y))
			if cell.x < 4 or cell.y < 4 or cell.x >= w - 4 or cell.y >= h - 4: continue
			var leads: bool = beside.call(cell, built.yards, 2) or beside.call(cell, bridges, 3)
			for other: Vector2i in used: leads = leads or Vector2(other - cell).length() <= 4.0
			for piece: Array in layout.get("place", []): leads = leads or Vector2(int(piece[1]), int(piece[2])).distance_to(at) <= 4.0
			for prefab: Dictionary in layout.get("prefabs", []): leads = leads or beside.call(Vector2i(int(prefab.at[0]) + 3, int(prefab.at[1]) + 3), [Rect2i(cell, Vector2i.ONE)] as Array[Rect2i], 6)
			for other in roads.size():
				if other == index: continue
				var path: Array = roads[other].path
				for i in path.size() - 1:
					var a := Vector2(float(path[i][0]), float(path[i][1]))
					var b := Vector2(float(path[i + 1][0]), float(path[i + 1][1]))
					leads = leads or Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) <= 3.0
			if not leads: _fail("the road %d ends at %s before nothing" % [index, cell])
	# The script sets people down on the points. One that borrows the spot of a
	# prefab marks a thing.
	for name: String in layout.get("points", {}):
		if not layout.points[name] is Array: continue
		var spot := Vector2i(int(layout.points[name][0]), int(layout.points[name][1]))
		if grid.passability(spot, false, false) < 0: _fail("something stands on the point %s at %s" % [name, spot])
	# Dry strips thinner than a cell.
	var dry := func(x: int, y: int) -> bool: return not (map.tile(x, y) & 0x3f) in LIQUID
	var firm := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < w and y < h and dry.call(x, y) and dry.call(x + 1, y) and dry.call(x, y + 1) and dry.call(x + 1, y + 1)
	for y in range(1, h):
		for x in range(1, w):
			if not dry.call(x, y) or beside.call(Vector2i(x, y), bridges, 1): continue
			if dry.call(x + 1, y) and not firm.call(x, y) and not firm.call(x, y - 1) or dry.call(x, y + 1) and not firm.call(x, y) and not firm.call(x - 1, y): _fail("a strip of dry ground at %d,%d is too thin to walk on" % [x, y])
	# Open ground without a way to it.
	var lost := {}
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			var cell := Vector2i(x, y)
			if open[y * w + x] < 0 and grid.passability(cell, false, false) >= 0 and not friends.has(cell) and not beside.call(cell, built.yards, 0): lost[cell] = true
	while not lost.is_empty():
		var pocket := _gather(lost, lost.keys()[0], 0)
		for cell: Vector2i in pocket: lost.erase(cell)
		if pocket.size() >= POCKET and pocket.size() <= ISLAND: _fail("%d open cells at %s are cut off" % [pocket.size(), pocket[0]])
	# Bog.
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if not [map.tile(x, y) & 0x3f, map.tile(x + 1, y) & 0x3f, map.tile(x + 1, y + 1) & 0x3f, map.tile(x, y + 1) & 0x3f].all(func(kind: int) -> bool: return kind == BOG): continue
			var plain := true
			for v in range(maxi(0, y - 2), mini(h, y + 3)):
				for u in range(maxi(0, x - 2), mini(w, x + 3)): plain = plain and grid.blockers[v * w + u] == 0 and map.tile(u, v) & 0x3f != WATER
			if plain: _fail("the bog at %d,%d looks like a meadow" % [x, y])

## The cells of a set that hang together with one of them, over corners or not.
static func _gather(cells: Dictionary, first: Vector2i, corners: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = [first]
	var known := {first: true}
	var index := 0
	while index < found.size():
		for y in range(-1, 2):
			for x in range(-1, 2):
				var next := found[index] + Vector2i(x, y)
				if known.has(next) or not cells.has(next) or corners == 0 and x != 0 and y != 0: continue
				known[next] = true
				found.append(next)
		index += 1
	return found

## Optional guards leave the story's way alone, and nobody robs them unseen.
func _check_optional(layout: Dictionary, built: Dictionary, state: ELAdventureSession, grid: ELAdventureGrid, start: Vector2i, friends: Dictionary, links: Array) -> void:
	var script := FileAccess.get_file_as_string(MAPS + tag + ".scp")
	var points: Array = layout.get("points", {}).keys()
	# Whatever looks like a chest can be opened, and stays open afterwards.
	for piece: Array in layout.get("place", []):
		if "_chest" in str(piece[0]): _fail("the chest at %d,%d is only scenery" % [piece[1], piece[2]])
	for item: Dictionary in layout.get("buildings", []):
		if not str(item.type).ends_with("_chest"): continue
		if not layout.buildings.any(func(other: Dictionary) -> bool: return other.name == item.name + "_OPEN" and other.type == item.type + "_open" and other.at == item.at and other.get("hidden", false)): _fail("%s has no open double in its place" % item.name)
		if not "Opened( target, %s, %s_OPEN, " % [item.name, item.name] in script or not "ExSetUsability( %s, 1 )" % item.name in script: _fail("%s cannot be opened" % item.name)
	var needed: Array = layout.get("playthrough", []).filter(func(step: Dictionary) -> bool: return step.get("goto") is String).map(func(step: Dictionary) -> String: return step.goto)
	var closed := friends.duplicate()
	var optional: Array[String] = []
	for actor: Dictionary in layout.get("actors", []):
		if not actor.get("optional", false) or actor.get("hidden", false) or _friendly(layout, actor): continue
		optional.append(str(actor.name))
		var at := _cell(built, actor)
		for y in range(-1, 2):
			for x in range(-1, 2): closed[at + Vector2i(x, y)] = true
		for name: String in points:
			if (_place(built, name) - at).length_squared() <= 2: _fail("%s guards the point %s" % [actor.name, name])
		for list: String in ["mines", "piles", "buildings"]:
			for item: Dictionary in layout.get(list, []):
				if not item.has("name") or item.get("hidden", false) or (_cell(built, item) - at).length_squared() > 9: continue
				if not RegEx.create_from_string("Kept\\( target, %s, \\w+ \\)" % item.name).search(script): _fail("%s lies beside %s and is not Kept()" % [item.name, actor.name])
		for body: Dictionary in layout.get("corpses", []):
			if (_cell(built, body) - at).length_squared() > 9 or not RegEx.create_from_string("AddLootSpellCorpse\\( \"\\w+\", %s \\)" % body.name).search(script): continue
			if not RegEx.create_from_string("Kept\\( target, %s, \\w+ \\)" % body.name).search(script): _fail("%s lies beside %s and is not Kept()" % [body.name, actor.name])
	for actor: Dictionary in layout.get("actors", []):
		if actor.get("hidden", false): optional.append(str(actor.name))
	var free := _flood(state, grid, start, closed, links)
	for name: String in needed:
		if not name in optional and built.ids.has(name) and _steps_to(state, grid, free, int(built.ids[name])) < 0: _fail("%s cannot be reached past the optional guards" % name)

static func _cell(built: Dictionary, item: Dictionary) -> Vector2i:
	return _place(built, item.at)

static func _place(built: Dictionary, at: Variant) -> Vector2i:
	return built.cells.get(at, Vector2i(-1, -1)) if at is String else Vector2i(roundi(float(at[0])), roundi(float(at[1])))

# --- Script -----------------------------------------------------------------

## Hidden scenery comes with AlShow, stands in the way, and goes again.
func _check_groups(layout: Dictionary, built: Dictionary, state: ELAdventureSession, director: ELAdventureDirector) -> void:
	for group: String in layout.get("groups", {}):
		if not built.groups.has(group):
			_fail("group %s has no scenery" % group)
			continue
		var hidden: bool = layout.groups[group].get("hidden", false)
		for show: bool in ([true, false] if hidden else [false, true]):
			state.vm.invoke("AlShow" if show else "AlHide", [group])
			if not state.vm.error.is_empty(): return _fail("AlShow/AlHide: " + state.vm.error)
			director.grid.rebuild(state.objects)
			for id: int in built.groups[group]:
				if bool(state.object(id).get("visible", false)) != show: return _fail("group %s: %d stays %s" % [group, id, "hidden" if show else "in view"])

func _check_script(state: ELAdventureSession, director: ELAdventureDirector, seconds: float) -> void:
	var boxes := 0
	var frames := int(seconds / FRAME)
	for frame in frames:
		director.advance(FRAME)
		if not director.error.is_empty() or not state.error.is_empty(): return _fail("script: " + director.error + state.error)
		if not director.dialogue.is_empty():
			boxes += 1
			director.acknowledge("OK")
		if director.encounter != null: director.decline_encounter()
		if frame in [frames / 3, frames * 2 / 3] and director.can_move() and state.outcome.is_empty(): director.end_day()
	_say("%d s played, %d boxes, day %d, outcome '%s'" % [int(seconds), boxes, state.day, state.outcome])

# --- Opening layouts (also used by allods_campaign_shots.gd) ----------------

## A copy of the campaign folder that holds only the given layouts, opened as
## the overlay. Chapters without a script get an empty one.
static func mount(host: ELProfile, layouts: Array, folder: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(folder.path_join("maps"))
	var chapters := []
	var source := "res://campaigns/allods"
	for layout: Dictionary in layouts:
		chapters.append({"id": layout.id, "header": str(layout.get("title", layout.id)), "briefing": ""})
		_write(folder.path_join("maps/%s.json" % layout.id), JSON.stringify(layout))
		var script := source.path_join("maps/%s.scp" % layout.id)
		_write(folder.path_join("maps/%s.scp" % layout.id), FileAccess.get_file_as_string(script) if FileAccess.file_exists(script) else "")
	for name: String in ["strings.json", "lines.json", "voices.json", "maps/common.scp"]:
		if FileAccess.file_exists(source.path_join(name)): _write(folder.path_join(name), FileAccess.get_file_as_string(source.path_join(name)))
	_write(folder.path_join("campaign.json"), JSON.stringify({"name": "", "description": "", "chapters": chapters}))
	ELAllodsCampaignProfile.folder = folder
	ELAllodsCampaignProfile._plan_folder = ""
	var overlay := ELAllodsCampaignProfile.of(host)
	if overlay == null: return {"profile": null, "error": ELAllodsCampaignProfile.problem}
	for layout: Dictionary in layouts:
		if overlay.file("Maps/%s.map" % ELAllodsCampaignProfile.map_id({"id": layout.id})).is_empty(): return {"profile": null, "error": overlay.error}
	return {"profile": overlay, "error": ""}

static func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
