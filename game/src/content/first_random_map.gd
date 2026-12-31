class_name ELFirstRandomMap
extends RefCounted
## Public random-map API. Each recipe selects its original generation rules.
const VERSION := ELFirstRandomMapV2.LATEST_VERSION
const PREFIX := "el1_random_v"
const COLORS := ["Green", "Blue", "Red", "Black"]
const SIZES := [64, 96, 128, 160]
const LAYOUTS := ["frontier", "lakes", "crossroads", "archipelago", "inland_sea", "river_delta", "ring", "peninsulas"]
const ECONOMIES := ["scarce", "normal", "rich"]
const GUARDS := ["none", "normal", "strong"]
const GEMS := {"Green": "Emerald", "Blue": "Sapphire", "Red": "Ruby", "Black": "Diamond"}
const SUMMONS := {"Green": "SVWR", "Blue": "SKWR", "Red": "SCWR", "Black": "SSWR"}
var error := ""
var config: Dictionary = {}
var report: Dictionary = {}

static func defaults(version: int = VERSION) -> Dictionary:
	if version == 1: return ELFirstRandomMapV1.defaults()
	return ELFirstRandomMapV2.defaults(version) if version >= 2 and version <= VERSION else {}

static func normalize(options: Dictionary) -> Dictionary:
	var value: Variant = options.get("version", VERSION)
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or float(value) != floor(float(value)): return {}
	if int(value) == 1: return ELFirstRandomMapV1.normalize(options)
	return ELFirstRandomMapV2.normalize(options, int(value)) if int(value) >= 2 and int(value) <= VERSION else {}

static func presets() -> Array[Dictionary]:
	return ELFirstRandomMapV2.presets()

static func is_random_id(id: String) -> bool:
	return id.begins_with(PREFIX)

static func id_for_config(options: Dictionary) -> String:
	var normalized := normalize(options)
	if normalized.is_empty(): return ""
	return ELFirstRandomMapV1.id_for_config(normalized) if int(normalized.version) == 1 else ELFirstRandomMapV2.id_for_config(normalized)

static func seed_for_config(options: Dictionary) -> int:
	var normalized := normalize(options)
	if normalized.is_empty(): return 1
	return ELFirstRandomMapV1.seed_for_config(normalized) if int(normalized.version) == 1 else ELFirstRandomMapV2.seed_for_config(normalized)

static func configuration(map: ELAdventureMap) -> Dictionary:
	return ELFirstRandomMapV1.configuration(map)

static func content_hash(map: ELAdventureMap) -> String:
	return ELFirstRandomMapV1.content_hash(map)

## Keep the original save fingerprint stable. The room also compares the
## generated relief and wilderness detail before a guest can take a castle.
static func network_hash(map: ELAdventureMap) -> String:
	return ELFirstRandomMapV2.content_hash(map)

func generate(profile: ELProfile, options: Dictionary = {}) -> ELAdventureMap:
	error = ""
	report = {}
	config = normalize(options)
	if config.is_empty():
		error = "Invalid random-map configuration or unsupported generator version."
		return null
	var worker: RefCounted = ELFirstRandomMapV1.new() if int(config.version) == 1 else ELFirstRandomMapV2.new()
	var map: ELAdventureMap = worker.generate(profile, config)
	error = str(worker.error)
	report = worker.report.duplicate(true)
	return map

## The maps `generate_reused` made last in this run: {key, map, report}, the
## newest first. A large map takes many seconds to generate, and starting it
## from its preview, restarting it or loading its saves asks for the same one.
static var _reused: Array[Dictionary] = []
const REUSED_MAPS := 2

## As `generate`, but a recipe generated before in this run (for the same
## installed data) comes back as a fresh copy of that map instead of being
## generated again; the generator is deterministic, so the map is the same.
## Checks of the generator itself call `generate`.
func generate_reused(profile: ELProfile, options: Dictionary = {}) -> ELAdventureMap:
	var normalized := normalize(options)
	if normalized.is_empty() or profile == null: return generate(profile, options)
	var cached := _lookup(profile, normalized)
	if cached != null: return cached
	var map := generate(profile, normalized)
	if map != null: _remember(map)
	return map

static func _key(profile: ELProfile, normalized: Dictionary) -> String:
	return "%d|%s" % [profile.generation, JSON.stringify(normalized, "", true)]

func _lookup(profile: ELProfile, normalized: Dictionary) -> ELAdventureMap:
	var key := _key(profile, normalized)
	for index in _reused.size():
		var entry: Dictionary = _reused[index]
		if entry.key != key: continue
		error = ""
		config = normalized
		report = entry.report.duplicate(true)
		_reused.push_front(_reused.pop_at(index))
		return copy_map(entry.map)
	return null

func _remember(map: ELAdventureMap) -> void:
	var key := _key(map.profile, config)
	_reused.push_front({"key": key, "map": copy_map(map), "report": report.duplicate(true)})
	if _reused.size() > REUSED_MAPS: _reused.resize(REUSED_MAPS)

## Large maps can take longer than a network timeout. Keep the menu and
## connections running, including when a player closes a pending preview.
## Only the main thread touches the mounted profile and the cache.
class Build extends Node:
	signal finished
	static var active := {}
	var generation := 0
	var task := -1

	func _process(_delta: float) -> void:
		if task < 0 or not WorkerThreadPool.is_task_completed(task): return
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		active.erase(generation)
		queue_free()
		finished.emit()

	func _exit_tree() -> void:
		if task < 0: return
		WorkerThreadPool.wait_for_task_completion(task)
		active.erase(generation)

## The generator reads registry rows and terrain transition rules. Give it
## its own copies, including separate lazy indices such as the monster table.
static func _generator_profile(profile: ELProfile) -> ELProfile:
	if profile.terrain_tiles == null:
		var tiles := ELTileSet.new()
		if not tiles.load_file(profile.file("Resources/tileset.tsr")): return null
		profile.terrain_tiles = tiles
	var source := ELProfile.new()
	source.id = profile.id
	source.terrain_tiles = ELTileSet.new()
	source.terrain_tiles.types = profile.terrain_tiles.types.duplicate(true)
	for table: String in ["HeroTemplates", "CombatDecks", "CombatSpells", "CombatCreatures",
			"Buildings", "ManaNodes", "ResourceMine", "NewBuildings", "ResourceCut", "Monsters",
			"TerrObj", "Artefacts", "GlobalSpells", "GlobalSpellCut", "AdditionalBuildings", "Shapes"]:
		source.tables[table] = profile.table(table).duplicate(true)
	return source

static func _build(worker: ELFirstRandomMap, source: ELProfile, options: Dictionary, result: Array) -> void:
	result[0] = worker.generate(source, options)

func generate_async(profile: ELProfile, options: Dictionary, still_wanted := Callable()) -> ELAdventureMap:
	var normalized := normalize(options)
	if (profile == null or profile.id != "el1" or normalized.is_empty() or normalized.has("scenario")
		or (OS.has_feature("web") and not OS.has_feature("threads"))):
		return generate_reused(profile, options)
	# A cancelled preview can still be building. Cached worlds can load
	# straight away, and only a cache miss needs to wait for the worker.
	var generation := profile.generation
	while true:
		# A request can spend several builds in this queue. Drop obsolete
		# waiters before they occupy the worker or evict a verified map.
		if not still_wanted.is_null() and (not still_wanted.is_valid() or not still_wanted.call()): return null
		if profile.generation != generation:
			error = "The installed game changed during generation."
			return null
		var cached := _lookup(profile, normalized)
		if cached != null: return cached
		if not Build.active.has(generation): break
		var pending: Build = Build.active[generation]
		await pending.finished
	var source := _generator_profile(profile)
	if source == null: return generate_reused(profile, options)
	var worker := ELFirstRandomMap.new()
	var result := [null]
	# The job outlives the dialog or guest, so even a cancelled request is
	# collected. There is no need to wait on the main thread until shutdown.
	var job := Build.new()
	job.generation = generation
	Build.active[generation] = job
	job.process_mode = Node.PROCESS_MODE_ALWAYS
	(Engine.get_main_loop() as SceneTree).root.add_child(job)
	job.task = WorkerThreadPool.add_task(_build.bind(worker, source, normalized, result), false, "Random map")
	await job.finished
	error = worker.error
	config = worker.config
	report = worker.report
	var map: ELAdventureMap = result[0]
	if map == null: return null
	if profile.generation != generation:
		error = "The installed game changed during generation."
		return null
	map.profile = profile
	_remember(map)
	return map

## A deep copy of a map: its fields and metadata, sharing only the profile.
static func copy_map(map: ELAdventureMap) -> ELAdventureMap:
	var copy := ELAdventureMap.new()
	for property: Dictionary in map.get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: continue
		copy.set(property.name, _copy_field(map.get(property.name)))
	for name: StringName in map.get_meta_list():
		copy.set_meta(name, _copy_field(map.get_meta(name)))
	return copy

static func _copy_field(value: Variant) -> Variant:
	# Terrain layers, relief and wilderness_detail are packed byte buffers.
	# They are shared by assignment and do not satisfy "value is Array".
	if value is PackedByteArray: return value.duplicate()
	if value is Array or value is Dictionary: return value.duplicate(true)
	return value
