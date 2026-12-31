class_name ELAdventureEffects
extends Node3D
## Second game: particle effects from adventure scripts and shrines, each one
## MultiMesh of camera-facing quads from a baked .pfx animation
## (ELParticleFile), redrawn when its 30 fps frame changes. Two kinds:
## - ambience: terrain particles (terrainpfx: rain, snow, ash, sand storms,
##   damp, dots of light) a script starts directly: the library weather and a
##   chapter's own scenery. Optional: the "weather" preference hides them.
## - story effects: every other particle file (combat domes, lightning,
##   teleports, global spells, vortices) and anything a cutscene starts through
##   the command queue. Always drawn.
## Effects are presentation only; the script state does not depend on them.
## Effects only sit where they were started; a script may turn one to an
## object's facing (OrientEffectByObject).
const CACHE_LIMIT := 6
## Combined loop buffers belong to this live map, not the global decoded-file
## cache. This bounds the added cache; the existing source-frame preparation
## cache remains intact so evicted long loops never redo per-particle script
## work. Small frames can retain a full long loop within the same byte limit.
const FRAME_CACHE_BYTES := 8 * 1024 * 1024
const FRAME_CACHE_ENTRIES := 4096
## An animated effect's glow pattern (which of its sprites shine, and how
## much) is read again at most this often; where it is follows its node
## every frame. Path tracing asks for every effect's glow each frame. An
## effect not shining yet is read at each new frame, so its light comes at once.
const GLOW_REFRESH_MS := 66
const RAIN_FILES := ["terrainpfx/rain.pfx", "terrainpfx/rainnocycle.pfx"]
## Audited native atlas cells, counted from the bottom left as in PFX.
## Blending alone is not source evidence: these sheets mix flames with
## smoke, leaves, or water. The same mask drives visible night light and
## inferred lamps, so unused flame cells cannot make a smoke effect shine.
const SOURCE_CELLS := {
	"magmaglow": 0xfbfe, "spellshop": 0xff01, "spellshop01": 0xff01,
	"whitelordportal": 0xffd8, "acidray": 0x8000, "smokevoulcan": 0x7,
	"teacher": 0xf, "lightningpostament": 0x3, "water00": 0,
	"bluecastlewater": 0, "bluecastledestr": 0,
	"manablack": 0xffff, "manared": 0xffff, "managreen": 0xffff,
	"shrinemagic": 0xffff, "lightningballrd": 0xffff, "lightningballbl": 0xffff,
	"lightning00": 0xffff, "casting6": 0xffff, "star": -1,
	"intercept": -1, "bridge1": -1, "bridge2": -1, "bridge3": -1, "bridge4": -1,
	"blackstaffwm": -1, "blacksummon": -1, "creaturesglow": -1,
	"creaturesglow02": -1, "creaturesglow03": -1, "creaturesglow04": -1, "creaturesglow05": -1,
	"diamandaglow": -1, "lightning": -1, "manablue": -1, "outplanarcast01": -1,
	"globalhurricane": 0, "icestorm": 0, "explosion": 0xff08, "explosionice": 0x8,
	"outplanarcast02": 0x063c,
}

static func particle_glow_mask(file: ELParticleFile, atlas := "") -> int:
	var stem := (atlas if not atlas.is_empty() else file.texture).get_file().get_basename().to_lower()
	if SOURCE_CELLS.has(stem): return int(SOURCE_CELLS[stem])
	return ELCombatEffects.particle_glow_mask(file)
## The shipped snow, rain, sand and ash reflect scene light. Mixed atlas
## cells are handled separately: Damp uses smoke, DotsOfLight a luminous
## star, even though both name the same MagmaGlow sheet.
const REFLECTIVE_WEATHER := ["terrainpfx/snown.pfx", "terrainpfx/snownocycle.pfx",
	"terrainpfx/ashes.pfx", "terrainpfx/ashesnocycle.pfx", "terrainpfx/convulsionofnature.pfx",
	"terrainpfx/sandstorm01.pfx", "terrainpfx/sandstorm02.pfx", "terrainpfx/sandstorm03.pfx", "terrainpfx/sandstorm04.pfx",
	"terrainpfx/bigsandstorm01.pfx", "terrainpfx/bigsandstorm02.pfx", "terrainpfx/bigsandstorm03.pfx", "terrainpfx/bigsandstorm04.pfx"]
## Second game: every additional building whose AdditionalBuildings row names
## an Effect runs it from the moment the building is made, whoever owns it
## and whether or not it was visited (sacred places, battleground altars,
## the White Lord's portals). Only the Specialization shrine lets it go once
## used.
## The four beacon constructors pass their effect directly, outside the
## table's Effect column (native EL2 IDs 92-95, Blue/Green/Red/Black).
const BEACON_EFFECTS := {"BeaconBlue": "BlueLightHouse.pfx", "BeaconGreen": "GreenLightHouse.pfx",
	"BeaconRed": "RedLightHouse.pfx", "BeaconBlack": "BlackLightHouse.pfx"}
static func building_effect(profile: ELProfile, item: Dictionary) -> String:
	if item.get("group") != "additional_buildings": return ""
	if profile.id == "el2" and BEACON_EFFECTS.has(str(item.get("name", ""))): return BEACON_EFFECTS[str(item.name)]
	return str(ELSecondBuildings.definition(profile, item).get("Effect", "")).strip_edges()
## Second game: the looping effect a terrain object's (or mana node's) table
## SpecEffect kind starts with its figure, at the figure's place and turned
## with it (pfx file names, from the game's own kind list):
## - 1, 2, 7: the red, black and blue mana nodes;
## - 3-6: the Red and Black volcanoes' smoke (Voulcan2x2_1-4, as in the first
##   game);
## - 100-106, 110: lighthouses by colour, the dock, the boat (Ship_01), the
##   teleport and the plain bridge;
## - 111-118: the magic bridges' piers and abutments, by colour;
## - 119 and 123: the springs' water (Spring_01 SpringMind, Spring_02
##   SpringStrength);
## - 120-122: the dungeon caves' glow (DungeonLvl1-3);
## - 124: the altar of war;
## - 125: the volcano ashes' drifting cloud (TerrainPFX ConvulsionOfNature).
## Only 3-6, 105 and 111-125 have TerrObj rows; the rest are kept for maps
## of one's own that might use them.
const SPEC_EFFECTS := {1: "ManaNodeRed", 2: "ManaNodeBlack", 7: "BlueManaNode",
	3: "Voulcan2x2_1", 4: "Voulcan2x2_2", 5: "Voulcan2x2_3", 6: "Voulcan2x2_4",
	100: "BlueLightHouse", 101: "GreenLightHouse", 102: "RedLightHouse", 103: "BlackLightHouse",
	104: "Dock", 105: "Boat", 106: "Teleport", 110: "Bridge",
	111: "GreenBridgePier", 112: "GreenBridgeAbutment", 113: "BlackBridgePier", 114: "BlackBridgeAbutment",
	115: "RedBridgePier", 116: "RedBridgeAbutment", 117: "BlueBridgePier", 118: "BlueBridgeAbutment",
	119: "SpringMind", 120: "DungeonLvl1", 121: "DungeonLvl2", 122: "DungeonLvl3", 123: "SpringStrength",
	124: "AltarOfWar", 125: "TerrainPFX/ConvulsionOfNature"}
## The lamp an object effect of these kinds carries: the red, black and blue
## nodes light the ground and the figures round them in their colour (the
## green node's object has no effect, so no lamp). Two units are a cell.
const SPEC_LIGHTS := {1: Color(0.3, 0.1, 0.0), 2: Color(0.2, 0.0, 0.5), 7: Color(0.0, 0.0, 0.5)}
const SPEC_LIGHT_RADIUS := 10.0
## The lamp's strength on figures (its colour taken as linear light, evenly
## through its reach): the original's corpses beside the White Lord's nodes
## take on the lamps' colour strongly; the ground takes the plain colour.
const SPEC_LIGHT_ENERGY := 4.0
## The figures' lamp stands this high over the node (units), so that it lights
## the bodies lying round it and not only their undersides.
const SPEC_LIGHT_HEIGHT := 2.0
## The lamp pulses on the map: its colour is scaled by a level running back
## and forth between these, FLICKER_SPEED a second, from a random start.
const FLICKER_LOW := 0.6
const FLICKER_HIGH := 1.0
const FLICKER_SPEED := 0.6667
## Most lamps in view the ground is lit by at once.
const GROUND_LIGHTS := 32
## Object effects (SpecEffect) and optional weather draw only while their
## reach is in the camera's view, checked this often (seconds); a big map has
## scores of volcanoes, springs, ash clouds and snow patches.
const CULL_STEP := 0.1
## Room (units) added round an effect's own reach before it counts as out
## of view.
const CULL_MARGIN := 6.0

## Second game: the table row and SpecEffect file ("" for none) of a map
## object.
static func spec_effect(profile: ELProfile, item: Dictionary) -> String:
	var color := _node_color(item, spec_row(profile, item))
	var kind := _spec_kind(profile, item)
	# The green node has a particle sheet, but no matching PFX in the
	# shipped data. Use the red node's sprite animation with that sheet.
	if color == "Green" and kind == 0: kind = 1
	return str(SPEC_EFFECTS[kind]) + ".pfx" if SPEC_EFFECTS.has(kind) else ""

## The colour of the lamp a map object's effect carries (SPEC_LIGHTS), or
## transparent black for none.
static func spec_light(profile: ELProfile, item: Dictionary) -> Color:
	return SPEC_LIGHTS.get(_spec_kind(profile, item), Color(0, 0, 0, 0))

static func _spec_kind(profile: ELProfile, item: Dictionary) -> int:
	var row := spec_row(profile, item)
	var color := _node_color(item, row)
	if item.get("group") == "additional_buildings" and not color.is_empty():
		# Power nodes share the ManaNodes figures and particles. Their own
		# building rows still supply the footprint used to place the effect.
		row = profile.table("ManaNodes").get("ManaNode." + color, row)
	return int(row.get("SpecEffect", 0))

static func spec_row(profile: ELProfile, item: Dictionary) -> Dictionary:
	var name := str(item.get("name", ""))
	match item.get("group", ""):
		"terrain_objects": return profile.table("TerrObj").get(name, {})
		"mana_nodes": return ELResourceSites.definition(profile, item)
		"additional_buildings":
			if ELSecondBuildings.kind(item) == "power_node": return ELSecondBuildings.definition(profile, item)
	return {}

static func _node_color(item: Dictionary, row: Dictionary) -> String:
	if item.get("group") == "mana_nodes": return str(row.get("MagicColor", ""))
	if ELSecondBuildings.kind(item) == "power_node": return ELSecondBuildings.color(item)
	return ""
## Second game: an occupied fort's guard zone is ringed by twelve looping
## pieces, Intercept5x5_NN.pfx, one on each zone cell two cells from the
## fort that is not a corner of the 5 x 5 square (only zones of a fort
## garrison mark their cells for it). Rows run north to south from the
## garrison's row + 2; -1 is no piece.
const RING_PIECES := [-1, 11, 0, 1, -1, 10, -1, -1, -1, 2, 9, -1, -1, -1, 3, 8, -1, -1, -1, 4, -1, 7, 6, 5, -1]

signal rain_changed(areas: PackedVector4Array)
## The object lamps lighting the ground in view, two entries each: (x, y
## north, radius, 0) in units and the colour now (r, g, b, 0); `falloff` is
## the lamps' ground texture, whose alpha falls off from its middle.
signal ground_lights_changed(lights: PackedVector4Array, falloff: Texture2D)

static var _files: Dictionary = {}
static var _order: Array[String] = []
## The two particle shaders (blended, additive) every sprite sheet shares.
static var _shaders: Dictionary = {}
## Brightness of glowing (additive) particles (see ELCombatEffects.glow_level)
## and the additive materials that take it.
static var glow_level := 1.0
static var _glowing: Array = []
## Files decoded ahead of use (keep_file), never evicted.
static var _kept: Dictionary = {}
static var _generations: Dictionary = {}

var profile: ELProfile
var enabled := true
## Parent of the optional ambience effects; hidden by the preference.
var weather_layer: Node3D
## Effect name -> {entry, file, node, elapsed, frame, optional}.
var effects: Dictionary = {}
## Files of script effects that a worker reads, with the effect each starts.
var _reads: Array[Dictionary] = []
## Scripted point lights by name (ExStartLight).
var lights: Dictionary = {}
var _materials: Dictionary = {}
var _weather_materials: Array[ShaderMaterial] = []
var _weather_gain := 1.0
var _scene_environment: Environment
var _frame_cache: Dictionary = {}
var _frame_order: Array = []
var _frame_bytes := 0
var _rain_on_water := false
var _shrine_session: ELAdventureSession
var _shrines: Dictionary = {}
var _shrine_fog_revision := -1
## Terrain objects with a SpecEffect (uid -> {item, row, file}).
var _spec_objects: Dictionary = {}
## uid -> the lamp of an object effect: "at" (units, y north), "color",
## "level" and "step" (the pulse), and the "node" lighting the figures.
var _spec_lights: Dictionary = {}
var _ground_lit := false
var _cull_clock := 0.0
## Effect names of the garrisons shown now; rebuilt after fort changes.
var _garrisons: Dictionary = {}
var _forts: Dictionary = {}
var _garrisons_dirty := false

## The first game's native map particles belong to its presentation node;
## the second game's use the direct map child. Both can coexist with the
## direct script/character effects, so no renderer may select only one.
static func scene_providers(scene: Node) -> Array[ELAdventureEffects]:
	var result: Array[ELAdventureEffects] = []
	for child: Node in scene.get_children():
		var source: ELAdventureEffects = child if child is ELAdventureEffects else null
		if child is ELFirstMapPresentation: source = child.effects
		if is_instance_valid(source) and not result.has(source): result.append(source)
	return result

func build(data: ELProfile, settings: ELSettings, state: ELAdventureSession) -> void:
	profile = data
	# Read attached particles after map actors advance their poses.
	process_priority = 1
	var scene := get_parent()
	while scene != null and not scene is ELAdventureScene: scene = scene.get_parent()
	if scene != null:
		_scene_environment = scene.environment
		if not scene.object_lights.effects.has(self): scene.object_lights.effects.append(self)
	weather_layer = Node3D.new()
	add_child(weather_layer)
	_rain_on_water = settings != null and bool(settings.values.get("enhanced_water", false))
	set_enabled(bool(settings.values.get("weather", true)) if settings != null else true)
	# A restored map recreates every running effect from its first frame.
	for name: String in state.ambience.get("effects", {}):
		start(name, state.ambience.effects[name], 0.0)
	for name: String in state.ambience.get("lights", {}):
		_light(name, state.ambience.lights[name])
	if data.id == "el2":
		_shrine_session = state
		for item: Dictionary in state.objects.values():
			if item.get("type") == "fort": _forts[int(item.uid)] = item
			if not building_effect(data, item).is_empty():
				_shrines[int(item.uid)] = item
			else:
				var file := spec_effect(data, item)
				if not file.is_empty(): _spec_objects[int(item.uid)] = {"item": item, "row": spec_row(data, item), "file": file, "light": spec_light(data, item)}
		_garrisons_dirty = true
		_sync_shrines()

func set_enabled(value: bool) -> void:
	enabled = value
	weather_layer.visible = value
	for name: String in effects: effects[name].frame = -1
	_publish_rain()

func set_water_ripples(value: bool) -> void:
	if _rain_on_water == value: return
	_rain_on_water = value
	_publish_rain()

## Ambience the weather preference may hide (see the class description).
static func optional(entry: Dictionary) -> bool:
	return ELSecondAmbience.is_terrain_effect(str(entry.get("file", ""))) and not bool(entry.get("story", false))

static func scene_lit_weather(entry: Dictionary) -> bool:
	var path := ELArchive.key(str(entry.get("file", "")))
	return optional(entry) and (path in RAIN_FILES or path in REFLECTIVE_WEATHER)

## Applies scripted particles and changes to placed shrine effects.
func script_event(data: Dictionary) -> void:
	# The shrine use changes its saved used flag before notifying the map.
	# A building a script makes (a portal swapped in) starts its effect too.
	if data.kind == "object_created" and _shrine_session != null and not _shrines.has(int(data.get("id", -1))):
		var made := _shrine_session.object(int(data.get("id", -1)))
		if not made.is_empty() and not building_effect(profile, made).is_empty(): _shrines[int(made.uid)] = made
		elif not made.is_empty() and not _spec_objects.has(int(made.uid)) and not spec_effect(profile, made).is_empty():
			_spec_objects[int(made.uid)] = {"item": made, "row": spec_row(profile, made), "file": spec_effect(profile, made), "light": spec_light(profile, made)}
	if data.kind in ["object_changed", "object_killed", "object_created"] and _shrines.has(int(data.get("id", -1))):
		_sync_shrine(_shrines[int(data.id)])
	if data.kind in ["object_changed", "object_killed", "object_created"] and _spec_objects.has(int(data.get("id", -1))):
		_sync_spec(int(data.id))
	if _shrine_session != null and data.kind in ["fort_entered", "fort_left", "fort_captured", "object_changed", "object_killed", "object_created"]:
		if data.kind in ["object_changed", "object_killed", "object_created"]:
			var id := int(data.get("id", -1))
			var item := _shrine_session.object(id)
			if item.get("type") == "fort": _forts[id] = item
			else: _forts.erase(id)
		_garrisons_dirty = true
	if data.kind == "script_effect":
		finish(str(data.name))
		if not data.entry.is_empty(): _start_when_read(str(data.name), data.entry)
	if data.kind == "script_light": _light(str(data.name), data.entry)

## Places, moves or (with an empty entry) removes a scripted light.
func _light(name: String, entry: Dictionary) -> void:
	var node: OmniLight3D = lights.get(name)
	if entry.is_empty():
		if node != null: node.queue_free()
		lights.erase(name)
		return
	if node == null:
		node = OmniLight3D.new()
		node.shadow_enabled = false
		add_child(node)
		lights[name] = node
	# Script coordinates: x east, y north, z up, two units per cell.
	node.position = Vector3(float(entry.x), float(entry.z), -float(entry.y))
	node.omni_range = float(entry.radius)
	node.light_color = Color.html(str(entry.color))

func _sync_shrines() -> void:
	_shrine_fog_revision = ELFog.revision(_shrine_session)
	for item: Dictionary in _shrines.values(): _sync_shrine(item)
	for uid: int in _spec_objects: _sync_spec(uid)
	_sync_garrisons()

## A terrain object's SpecEffect runs wherever the figure is drawn for the
## local player, in sight or in explored fog (a destroyed bridge, hidden by
## its script, has none). Building effects follow the same rule. It is part
## of the object, not weather: the weather preference keeps it (the ash
## cloud's file sits among the terrain effects).
func _sync_spec(uid: int) -> void:
	var entry: Dictionary = _spec_objects[uid]
	var item: Dictionary = entry.item
	var name := "spec:%d" % uid
	_sync_spec_light(uid)
	if not item.get("alive", true) or not item.get("visible", true) or not item.get("placed", true) or not ELFog.shown(_shrine_session, 1, item):
		finish(name)
		return
	if effects.has(name): return
	var center := ELAdventureGrid.center(item, entry.row) * ELAdventureTerrain.CELL
	keep_file(profile, entry.file)
	var atlas := "ManaGreen" if _node_color(item, entry.row) == "Green" and entry.file == "ManaNodeRed.pfx" else ""
	start(name, {"file": entry.file, "x": center.x, "y": center.y, "z": 0.0, "story": true, "atlas": atlas}, 0.0)
	if not effects.has(name): return
	orient(name, -float((int(item.get("rotation", 0)) >> 2) & 3) * PI / 2.0)
	var effect: Dictionary = effects[name]
	var reach := _reach(effect.file)
	var middle := reach.get_center()
	effect.cull = Vector4(middle.x, middle.y, middle.z, reach.size.length() * 0.5 + CULL_MARGIN)
	_cull(effect, _camera_frustum())

## An object's lamp stands while the object does, in fog too: the mist is
## drawn over the ground it lights, and figures in unexplored fog are not
## drawn.
func _sync_spec_light(uid: int) -> void:
	var entry: Dictionary = _spec_objects[uid]
	var item: Dictionary = entry.item
	var color: Color = entry.get("light", Color(0, 0, 0, 0))
	var lamp: Dictionary = _spec_lights.get(uid, {})
	if color.a == 0.0 or not item.get("alive", true) or not item.get("visible", true) or not item.get("placed", true):
		if not lamp.is_empty(): lamp.node.queue_free()
		_spec_lights.erase(uid)
		return
	if lamp.is_empty():
		var node := OmniLight3D.new()
		node.shadow_enabled = false
		node.omni_range = SPEC_LIGHT_RADIUS
		node.light_energy = SPEC_LIGHT_ENERGY
		# Even through its reach, fading only at the edge.
		node.omni_attenuation = 0.0
		add_child(node)
		lamp = {"node": node, "level": randf_range(FLICKER_LOW, FLICKER_HIGH), "step": FLICKER_SPEED}
		_spec_lights[uid] = lamp
	var center := ELAdventureGrid.center(item, entry.row) * ELAdventureTerrain.CELL
	lamp.at = center
	lamp.color = color
	lamp.node.position = Vector3(center.x, SPEC_LIGHT_HEIGHT, -center.y)
	lamp.node.light_color = (color * lamp.level).linear_to_srgb()

## Pulses the object lamps and hands those in view to the ground.
func _step_spec_lights(delta: float) -> void:
	if _spec_lights.is_empty() and not _ground_lit: return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var frustum: Array[Plane] = []
	if camera != null: frustum = camera.get_frustum()
	var lights := PackedVector4Array()
	for lamp: Dictionary in _spec_lights.values():
		var level: float = lamp.level + lamp.step * delta
		while level < FLICKER_LOW or level > FLICKER_HIGH:
			level = 2.0 * (FLICKER_LOW if level < FLICKER_LOW else FLICKER_HIGH) - level
			lamp.step = -lamp.step
		lamp.level = level
		var color: Color = lamp.color * level
		lamp.node.light_color = color.linear_to_srgb()
		if lights.size() >= GROUND_LIGHTS * 2: continue
		var at: Vector2 = lamp.at
		var inside := true
		for plane: Plane in frustum:
			if plane.distance_to(Vector3(at.x, 0.0, -at.y)) > SPEC_LIGHT_RADIUS:
				inside = false
				break
		if not inside: continue
		lights.append(Vector4(at.x, at.y, SPEC_LIGHT_RADIUS, 0.0))
		lights.append(Vector4(color.r, color.g, color.b, 0.0))
	if lights.is_empty() and not _ground_lit: return
	_ground_lit = not lights.is_empty()
	ground_lights_changed.emit(lights, profile.texture("Interface/LightMap") if _ground_lit else null)

## The box (effect space: x east, y up, z south) the particles of a file
## ever reach, including the sprite corners. Centre-only bounds let broad
## smoke and magic halos disappear while their edges were still on screen.
static func _reach(file: ELParticleFile) -> AABB:
	return file.sprite_bounds()

## Native effects, object lamps and their receivers use the same sphere
## test. Keep touching lights and scenes with no camera.
static func outside_frustum(frustum: Array[Plane], center: Vector3, radius: float) -> bool:
	for plane: Plane in frustum:
		if plane.distance_to(center) > radius: return true
	return false

## Hides an object effect whose reach (its "cull" sphere: centre in effect
## space, radius) is out of the camera's view, and shows it again when it
## comes in; a hidden one keeps its clock but is not redrawn.
func _cull(effect: Dictionary, frustum: Array[Plane]) -> void:
	var sphere: Vector4 = effect.cull
	var node: MultiMeshInstance3D = effect.node
	var inside := true
	if not frustum.is_empty():
		var center := (node.global_transform if node.is_inside_tree() else node.transform) * Vector3(sphere.x, sphere.y, sphere.z)
		var reach := sphere.w + (CULL_MARGIN if node.visible else 0.0)
		inside = not outside_frustum(frustum, center, reach)
	if inside == node.visible: return
	node.visible = inside
	if inside: effect.frame = -1

func _camera_frustum() -> Array[Plane]:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null: return camera.get_frustum()
	return []

func _cull_all() -> void:
	var frustum := _camera_frustum()
	for effect: Dictionary in effects.values():
		if effect.has("cull"): _cull(effect, frustum)

## The guard-zone ring of every occupied fort in sight (RING_PIECES), each
## piece at its cell's centre on the ground.
func _sync_garrisons() -> void:
	_garrisons_dirty = false
	var wanted := {}
	var map := _shrine_session.map
	for fort: Dictionary in _forts.values():
		if fort.get("type") != "fort" or not fort.get("alive", true) or not fort.get("placed", true): continue
		var garrison := _shrine_session.object(int(fort.get("garrison", -1)))
		if garrison.is_empty() or not garrison.get("alive", false) or not garrison.get("fortified", false): continue
		if ELFog.object_state(_shrine_session, 1, fort) != ELFog.VISIBLE: continue
		var origin := Vector2i(int(fort.x), int(fort.y))
		for index in RING_PIECES.size():
			var piece: int = RING_PIECES[index]
			if piece < 0: continue
			var cell := origin + Vector2i(index % 5 - 2, 2 - index / 5)
			if cell.x < 0 or cell.y < 0 or cell.x >= map.width or cell.y >= map.height: continue
			var name := "ring:%d:%d" % [int(fort.uid), piece]
			wanted[name] = true
			if effects.has(name): continue
			var at := ELAdventureScene.world_position(float(cell.x), float(cell.y))
			keep_file(profile, "Intercept5x5_%02d.pfx" % piece)
			start(name, {"file": "Intercept5x5_%02d.pfx" % piece, "x": at.x, "y": -at.z, "z": 0.0, "story": true}, 0.0)
	for name: String in _garrisons:
		if not wanted.has(name): finish(name)
	_garrisons = wanted

## A building effect that does not loop (the White Lord's portals: the closed
## one's WhiteLordPortalOff.pfx, the collapsing one's WhiteLordPortalIn.pfx)
## plays once when the building is set down; it is not started again by later
## fog refreshes, which come with every step (#305). Taking the building away
## and placing it again plays it anew. uid -> the cell it played on.
var _shrine_once: Dictionary = {}

func _sync_shrine(item: Dictionary) -> void:
	var name := "shrine:%d" % int(item.uid)
	if (item.get("used", false) and item.get("name") == ELSecondBuildings.SHRINE) or not item.get("alive", true) or not item.get("visible", true) or not item.get("placed", true):
		finish(name)
		_shrine_once.erase(int(item.uid))
		return
	if not ELFog.shown(_shrine_session, 1, item):
		finish(name)
		return
	var row := ELSecondBuildings.definition(profile, item)
	var file := building_effect(profile, item)
	if file.is_empty(): return
	var center := ELAdventureGrid.center(item, row) * ELAdventureTerrain.CELL
	if effects.has(name):
		effects[name].node.position = Vector3(center.x, 0.0, -center.y)
	else:
		var cell := Vector2i(int(item.x), int(item.y))
		var particles := particle_file(profile, file)
		var once := particles != null and particles.error.is_empty() and particles.loop_end <= 0
		if once and _shrine_once.get(int(item.uid)) == cell: return
		start(name, {"file": file, "x": center.x, "y": center.y, "z": 0.0, "story": true}, 0.0)
		if once: _shrine_once[int(item.uid)] = cell
	orient(name, -float((int(item.rotation) >> 2) & 3) * PI / 2.0)

## Starts a script's effect. Decoding a big one (rain, a circle of light) takes
## up to 150 ms and would hold up the picture, so a worker reads a file that is
## not in memory and the effect shows a moment later.
func _start_when_read(name: String, entry: Dictionary) -> void:
	var key := cache_space(profile) + ":" + ELArchive.key(str(entry.file))
	var archive: ELArchive = profile.archives.get("pfx")
	var place: Array = archive.locate(str(entry.file)) if archive != null else []
	if _kept.has(key) or _files.has(key) or place.is_empty() or DisplayServer.get_name() == "headless" or (OS.has_feature("web") and not OS.has_feature("threads")):
		start(name, entry, 0.0)
		return
	# Only the worker writes here until it is done; `read` stays ours.
	var made := {}
	var read := {"name": name, "entry": entry, "key": key, "made": made}
	var rain := ELArchive.key(str(entry.file)) in RAIN_FILES
	read.task = WorkerThreadPool.add_task(func() -> void:
		var stored := FileAccess.open(place[0], FileAccess.READ)
		if stored == null: return
		stored.seek(int(place[1]))
		var file := ELParticleFile.decode(stored.get_buffer(int(place[2])))
		if file.error.is_empty() and file.frames > 0:
			_reach(file)
			file.visible_capacity()
			if rain: _rain_bounds(file)
		made.file = file, true, "Map effect")
	_reads.append(read)

func _finish_reads() -> void:
	for read: Dictionary in _reads.duplicate():
		if not WorkerThreadPool.is_task_completed(read.task): continue
		WorkerThreadPool.wait_for_task_completion(read.task)
		_reads.erase(read)
		if read.name.is_empty(): continue
		if read.made.has("file") and not _files.has(read.key) and read.key.begins_with(cache_space(profile) + ":"): _remember(read.key, read.made.file)
		start(read.name, read.entry, 0.0)
		if read.has("yaw"): orient(read.name, read.yaw)

func _exit_tree() -> void:
	for read: Dictionary in _reads: WorkerThreadPool.wait_for_task_completion(read.task)
	_reads.clear()

## Turns a running effect about the vertical axis (the object's facing).
func orient(name: String, yaw: float) -> void:
	for read: Dictionary in _reads:
		if read.name == name: read.yaw = yaw
	if effects.has(name): effects[name].node.rotation.y = yaw

## `source`: the edition whose files hold the effect, when it is not this map's
## own (the first game's battle dome borrows the second game's).
## An `anchor` makes clip particles follow their actor's transform and fog.
func start(name: String, entry: Dictionary, elapsed: float, draw_current := false, source: ELProfile = null, anchor: Node3D = null) -> void:
	finish(name)
	var data := source if source != null else profile
	var file := particle_file(data, str(entry.file))
	if file == null or not file.error.is_empty() or file.frames < 1: return
	var material := _material(file, data, str(entry.get("atlas", "")), scene_lit_weather(entry))
	if material == null: return
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	# A unit quad of half-extent 1, scaled in the shader by
	# ELParticleFile.SPRITE_SIZE_FUNCTION (size / cos(pi / 7) on the map's
	# orthographic camera).
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh.mesh = quad
	# Allocate once using the largest authored overlap, not the loose
	# largest-frame times number-of-cycles estimate. Keep capacity stable so
	# changing particle counts never reallocate the GPU buffer mid-animation.
	mesh.instance_count = maxi(1, file.visible_capacity())
	mesh.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mesh
	node.material_override = material
	# The original drew effects without shadows. A shadow-only twin below
	# gives some blended effects a soft one.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bounds follow the decoded effect rather than a fixed arena-sized box:
	# large spells stay visible and small distant effects can be culled.
	node.custom_aabb = _reach(file)
	# Script coordinates: x east, y north, z up, two units per cell.
	node.position = Vector3(float(entry.x), float(entry.z), -float(entry.y))
	var hidden := optional(entry)
	# Keep the sequel's large smoke plumes out of the shadow map. Their
	# overlapping quads cast dark, streaked patches (#233).
	var smoke := data.id == "el2" and file.texture.to_lower().contains("smoke")
	var strength := 0.0 if hidden or smoke else ELParticleFile.shadow_strength(file)
	if strength > 0.0:
		var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
		ELParticleFile.shade_twin(ELParticleFile.shadow_twin(node, false), material.get_shader_parameter("atlas"), Vector2(file.columns, file.rows), strength, ELParticleFile.camera_extent(camera))
	(weather_layer if hidden else self).add_child(node)
	var rain := hidden and ELArchive.key(str(entry.file)) in RAIN_FILES
	# Both map presentations construct one guard ring from twelve native
	# Intercept pieces. Keep their sprite/merge identities separate, but let
	# that fort receive one primary allocation before any extra piece does.
	var light_owner := name
	var light_piece := 0
	var ring := name.split(":")
	if ring.size() == 3 and ring[0] == "ring" and ring[1].is_valid_int() and ring[2].is_valid_int():
		var piece := int(ring[2])
		if piece >= 0 and piece < 12 and ELArchive.key(str(entry.file)).get_file() == "intercept5x5_%02d.pfx" % piece:
			light_owner = "ring:%d" % int(ring[1])
			light_piece = piece
	effects[name] = {"entry": entry.duplicate(), "file": file, "node": node, "elapsed": elapsed, "frame": -1, "optional": hidden, "rain": rain,
		"light_owner": "effect:%d:%s" % [get_instance_id(), light_owner], "light_piece": light_piece}
	if anchor != null:
		effects[name].anchor = anchor
		node.global_transform = anchor.global_transform
	elif hidden:
		# Weather may be spread over the whole map. Renderer culling alone
		# still rebuilt/uploaded every distant patch at 30 Hz; use the same
		# bounds and clock-preserving visibility check as object effects.
		var reach := node.custom_aabb
		var middle := reach.get_center()
		effects[name].cull = Vector4(middle.x, middle.y, middle.z, reach.size.length() * 0.5 + CULL_MARGIN)
		_cull(effects[name], _camera_frustum())
	if rain and _rain_on_water and enabled: _publish_rain()
	if draw_current: _advance(name, 0.0)

## Decodes a particle file and builds its material/bounds while the map
## loads, so its first appearance does not hitch (see keep_file).
func prepare(path: String, source: ELProfile = null) -> void:
	var data := source if source != null else profile
	keep_file(data, path)
	var file := particle_file(data, path)
	if file != null and file.error.is_empty() and file.frames > 0:
		_reach(file)
		file.visible_capacity()
		_material(file, data)

func finish(name: String) -> void:
	for read: Dictionary in _reads:
		if read.name == name: read.name = ""
	var effect: Variant = effects.get(name)
	if effect == null: return
	effect.node.queue_free()
	effects.erase(name)
	if effect.rain and _rain_on_water and enabled: _publish_rain()

func _publish_rain() -> void:
	var areas := PackedVector4Array()
	if enabled and _rain_on_water:
		for effect: Dictionary in effects.values():
			if not effect.rain: continue
			var area := _rain_bounds(effect.file)
			if not area.has_area(): continue
			var origin: Vector3 = effect.node.position
			var center := area.get_center() + Vector2(origin.x, -origin.z)
			areas.append(Vector4(center.x, center.y, area.size.x * 0.5, area.size.y * 0.5))
	rain_changed.emit(areas)

static func _rain_bounds(file: ELParticleFile) -> Rect2:
	if file.has_meta(&"water_rain_bounds"): return file.get_meta(&"water_rain_bounds")
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for i in file.alpha.size():
		if file.alpha[i] == 0: continue
		var point := Vector2(file.positions[i * 3], file.positions[i * 3 + 1])
		low = low.min(point)
		high = high.max(point)
	var bounds := Rect2(low, high - low) if low.is_finite() and high.is_finite() else Rect2()
	file.set_meta(&"water_rain_bounds", bounds)
	return bounds

func _process(delta: float) -> void:
	if not _reads.is_empty(): _finish_reads()
	if not _weather_materials.is_empty(): sync_weather_light()
	if _shrine_session != null and _shrine_fog_revision != ELFog.revision(_shrine_session): _sync_shrines()
	elif _garrisons_dirty: _sync_garrisons()
	_cull_clock += delta
	if _cull_clock >= CULL_STEP:
		_cull_clock = 0.0
		_cull_all()
	for name: String in effects.keys():
		_advance(name, delta)
	_step_spec_lights(delta)
	_step_glow_lights(delta)

func _advance(name: String, delta: float) -> void:
	var effect: Dictionary = effects[name]
	var actor: ELModel
	if effect.has("anchor"):
		# A figure replaced under its effect (a hero boarding a ship) is
		# already freed: test it before typing it.
		if not is_instance_valid(effect.anchor) or (effect.anchor as Node3D).is_queued_for_deletion():
			finish(name)
			return
		var anchor: Node3D = effect.anchor
		effect.node.global_transform = anchor.global_transform
		effect.node.visible = anchor.is_visible_in_tree()
		actor = anchor as ELModel
	var file: ELParticleFile = effect.file
	var frame: int
	if actor != null and actor.playing and actor.is_processing():
		frame = file.pose_frame(actor.frame)
		effect.elapsed = actor.frame / ELParticleFile.FPS
	else:
		effect.elapsed += delta
		frame = int(effect.elapsed * ELParticleFile.FPS)
	var loops := int(effect.entry.get("loops", -1))
	if file.finished(frame, loops):
		finish(name)
		return
	# Hidden ambience and object effects out of view keep their clock but are
	# not redrawn.
	if frame == effect.frame or (effect.optional and not enabled) or not effect.node.is_visible_in_tree(): return
	effect.frame = frame
	_draw(effect, file.visible_frames(frame, loops))

## Instance layout: ELParticleFile.instances.
func _draw(effect: Dictionary, frames: PackedInt32Array) -> void:
	var file: ELParticleFile = effect.file
	var mesh: MultiMesh = effect.node.multimesh
	var data := _frame_data(file, frames)
	var buffer: PackedFloat32Array = data.buffer
	var capacity := buffer.size() / 16
	if mesh.instance_count != capacity: mesh.instance_count = capacity
	mesh.buffer = buffer
	mesh.visible_instance_count = data.count

## Source instance identity and the exact visible frame set distinguish
## profiles, finite-loop tails and overlapping cycles. IDs avoid retaining
## decoded files beyond their own LRU lifetime. Oversized buffers are drawn
## but not retained; buffer bytes and entry count are both strictly bounded.
func _frame_data(file: ELParticleFile, frames: PackedInt32Array) -> Dictionary:
	var key := [file.get_instance_id(), frames]
	if _frame_cache.has(key): return _frame_cache[key]
	var buffer := PackedFloat32Array()
	for frame: int in frames: buffer.append_array(file.instances(frame))
	var count := buffer.size() / 16
	var capacity := maxi(count, maxi(1, file.visible_capacity()))
	buffer.resize(capacity * 16)
	var data := {"buffer": buffer, "count": count}
	var bytes := buffer.size() * 4
	if bytes <= FRAME_CACHE_BYTES:
		while not _frame_order.is_empty() and (_frame_bytes + bytes > FRAME_CACHE_BYTES or _frame_order.size() >= FRAME_CACHE_ENTRIES):
			var oldest: Array = _frame_order.pop_front()
			_frame_bytes -= (_frame_cache[oldest].buffer as PackedFloat32Array).size() * 4
			_frame_cache.erase(oldest)
		_frame_cache[key] = data
		_frame_order.append(key)
		_frame_bytes += bytes
	return data

## Additive story sprites can light the traced map. Terrain effects use the
## same blend for weather such as rain, so it does not make them light sources.
## A figure's own glow (an effect anchored to it: a Chaot hero's glowing
## sword) lights as a figure's glow does in battle (ELCombatEffects'
## _figure_lights: a weapon light and an aura light, kinds 1 and 2). Taken
## patch by patch, its light jumped about the mount as the sprites regrouped
## from frame to frame. `figures_only` leaves out the rest.
func glow_sources(figures_only := false, objects_only := false, frustum: Array[Plane] = [], with_sources := false) -> Array:
	var result := []
	for name: String in effects:
		var effect: Dictionary = effects[name]
		# Tracing reads carried lights every frame. Most map effects are
		# stationary, so filter them before fetching particle and node objects.
		var figure := effect.has("anchor")
		if figures_only and not figure: continue
		if objects_only and figure: continue
		# What kind of light an effect gives never changes while it runs:
		# work it out once (path tracing asks for every effect each frame).
		var kind: Variant = effect.get("glow_class")
		if kind == null:
			var path := ELArchive.key(str(effect.entry.file))
			var mask := 0 if ELSecondAmbience.is_terrain_effect(path) and path != "terrainpfx/dotsoflight.pfx" \
				else particle_glow_mask(effect.file, str(effect.entry.get("atlas", "")))
			kind = [mask, name.trim_prefix("spec:").to_int() if name.begins_with("spec:") else -1]
			effect.glow_class = kind
		var glow_mask: int = kind[0]
		if glow_mask == 0 or effect.frame < 0: continue
		# Native mana-node lamps already own this energy in both renderers.
		if kind[1] >= 0 and _spec_lights.has(kind[1]): continue
		var node: MultiMeshInstance3D = effect.node
		if not node.is_visible_in_tree(): continue
		if not frustum.is_empty():
			var bounds: AABB = node.global_transform * node.custom_aabb
			if outside_frustum(frustum, bounds.get_center(), bounds.size.length() * 0.5 + CULL_MARGIN): continue
		var now := Time.get_ticks_msec()
		if effect.get("glow_frame", -1) != effect.frame and (effect.get("glows", []).is_empty() or now - int(effect.get("glow_at", 0)) >= GLOW_REFRESH_MS):
			effect.glow_frame = effect.frame
			effect.glow_at = now
			var file: ELParticleFile = effect.file
			var data := _frame_data(file, file.visible_frames(effect.frame, int(effect.entry.get("loops", -1))))
			var atlas := (node.material_override as ShaderMaterial).get_shader_parameter("atlas") as Texture2D
			var glow_key := [atlas, glow_mask]
			if not data.has("glow_variants"): data.glow_variants = {}
			if not data.glow_variants.has(glow_key):
				var tints := ELCombatEffects.mask_glow_tints(ELCombatEffects._atlas_cell_tints(atlas, Vector2i(file.columns, file.rows)), glow_mask)
				var glows := ELCombatEffects._glow({"glow_tints": tints}, "", data.buffer, data.count)
				var total := 0.0
				for glow: Array in glows:
					var colour := ELCombatEffects._saturate(glow[2])
					glow[2] = colour
					total += maxf(colour.x, maxf(colour.y, colour.z))
				var share := minf(1.0, ELCombatEffects.EMITTER_GLOW / maxf(total, 0.0001))
				for glow: Array in glows: glow[2] *= share
				data.glow_variants[glow_key] = glows
			# Local patches are immutable after normalization. World placement,
			# figure grouping and source annotations below use fresh arrays.
			effect.glows = data.glow_variants[glow_key]
		var patches: Array = effect.get("glows", [])
		if patches.is_empty(): continue
		var placement := node.global_transform
		# Ordinary traced patches need neither grouping nor source labels.
		var lit := [] if figure or with_sources else result
		for glow: Array in patches:
			lit.append([placement * glow[0], glow[1], glow[2], false, 0])
		if not figure and not with_sources: continue
		if figure: lit = ELCombatEffects._figure_lights(lit)
		# Only the map's bounded raster pool needs logical source ownership.
		# Annotate world-space copies, never the shared per-frame glow cache.
		# Index 5 is reserved for the combat fire flag; PT's default arrays and
		# native actor selection keep their existing shape and energy.
		# Allocation owner, original effect name and piece order are separate:
		# grouping a fort must not merge its ring into a new centre light.
		if with_sources:
			for glow: Array in lit:
				glow.append(false)
				glow.append(effect.light_owner)
				glow.append(name)
				glow.append(effect.light_piece)
		result.append_array(lit)
	return result

## Lamps for figures' glows in the ordinary picture (the "spell_light"
## preference, as in battle): a Chaot hero's sword glowed on the map and lit
## nothing round it. Story effects keep to their painted look; path tracing
## lights them all itself.
var _glow_lights: ELGlowLights
func _step_glow_lights(delta: float) -> void:
	var environment := _environment()
	var on := ELEffectLook.lights(environment) and is_visible_in_tree()
	if _glow_lights == null:
		if not on: return
		_glow_lights = ELGlowLights.new()
		add_child(_glow_lights)
	if on or _glow_lights.lit() > 0: _glow_lights.show_sources(glow_sources(true) if on else [], delta)

## The ground and painted map art do not use Godot's omni-light pass. Share
## these already selected, smoothed lamps with their bounded receiver payload
## instead of scanning the particles again or making a second set of lamps.
## PT owns the native glows itself; fading raster lamps must not be forwarded
## during that handover, or when their scene/preference is disabled.
func raster_glow_lamps() -> Array[OmniLight3D]:
	if not is_instance_valid(_glow_lights) or not is_visible_in_tree() or not ELEffectLook.lights(_environment()): return []
	return _glow_lights._pool

## One gain per map; only a changed light value touches its cached weather
## materials. Paused captures can call this without advancing particles.
func sync_weather_light() -> void:
	var environment := _environment()
	var gain := clampf(float(environment.get_meta(ELDayNight.LIGHT_GAIN, 1.0)), 0.0, 2.0) if environment != null else 1.0
	if is_equal_approx(gain, _weather_gain): return
	_weather_gain = gain
	for material: ShaderMaterial in _weather_materials:
		material.set_shader_parameter("scene_light_gain", Vector3.ONE * gain)

func _environment() -> Environment:
	if _scene_environment != null: return _scene_environment
	var parent := get_parent()
	if parent is ELFirstMapPresentation and is_instance_valid(parent.world): return parent.world.environment
	return parent.get("environment") if parent != null else null

func _material(file: ELParticleFile, data: ELProfile = null, atlas := "", scene_lit := false) -> ShaderMaterial:
	if data == null: data = profile
	var name := file.texture.get_basename() if file.texture.to_lower().ends_with(".bmp") else file.texture
	if not atlas.is_empty(): name = atlas
	var key := "%d|%d|%s|%d|%d|%s|%s" % [data.get_instance_id(), data.generation, name, file.columns, file.rows, file.additive, scene_lit]
	if _materials.has(key): return _materials[key]
	var texture := data.texture("Effects/" + name)
	if texture == null:
		_materials[key] = null
		return null
	var material := ShaderMaterial.new()
	material.shader = _shader(file.additive)
	ELParticleFile.set_atlas(material, texture, Vector2(file.columns, file.rows))
	material.render_priority = 10
	var mask := 0 if scene_lit else particle_glow_mask(file, atlas)
	var reviewed := SOURCE_CELLS.has(name.get_file().get_basename().to_lower())
	material.set_shader_parameter("glow_cells", mask)
	if scene_lit or reviewed:
		sync_weather_light()
		material.set_shader_parameter("scene_lit", true)
		material.set_shader_parameter("scene_light_gain", Vector3.ONE * _weather_gain)
		material.set_shader_parameter("glow", 1.0)
		_weather_materials.append(material)
	if mask != 0:
		material.set_shader_parameter("glow", glow_level)
		_glowing.append(weakref(material))
	_materials[key] = material
	return material

static func _shader(additive: bool) -> Shader:
	if not _shaders.has(additive):
		_shaders[additive] = ELParticleFile.make_sprite_shader(SHADER.replace("BLEND", "blend_add" if additive else "blend_mix").replace("SPRITE_ADD", "sprite_add" if additive else ""))
	return _shaders[additive]

## Sets how bright glowing particles draw, running ones too.
static func set_glow_level(value: float) -> void:
	if glow_level == value: return
	glow_level = value
	var live := []
	for reference: WeakRef in _glowing:
		var material := reference.get_ref() as ShaderMaterial
		if material == null: continue
		material.set_shader_parameter("glow", value)
		live.append(reference)
	_glowing = live

## Decodes a particle file ahead of its first use and keeps it out of the
## cache's eviction (a large effect such as the battle dome would otherwise
## be decoded on the frame it appears).
static func keep_file(data: ELProfile, path: String) -> void:
	var key := cache_space(data) + ":" + ELArchive.key(path)
	if _kept.has(key): return
	var file := particle_file(data, path)
	if file != null and file.error.is_empty() and data.generation >= int(_generations.get(data.id, -1)): _kept[key] = file

## Match the combat cache's content-generation boundary. Reimporting an
## edition drops old pinned decodes instead of rendering stale particles
## forever; an old view finishing work cannot repopulate the new cache.
static func cache_space(data: ELProfile) -> String:
	var latest := int(_generations.get(data.id, -1))
	if data.generation > latest:
		_generations[data.id] = data.generation
		if latest >= 0:
			var prefix := data.id + "#"
			for key: String in _kept.keys():
				if key.begins_with(prefix): _kept.erase(key)
			for key: String in _files.keys():
				if key.begins_with(prefix):
					_files.erase(key)
					_order.erase(key)
	return "%s#%d" % [data.id, data.generation]

## Decoded particle files, shared by every view of the same edition.
static func particle_file(data: ELProfile, path: String) -> ELParticleFile:
	var key := cache_space(data) + ":" + ELArchive.key(path)
	if _kept.has(key): return _kept[key]
	if _files.has(key):
		_order.erase(key)
		_order.append(key)
		return _files[key]
	var file := ELParticleFile.decode(data.read("pfx", ELArchive.key(path)))
	if data.generation < int(_generations.get(data.id, -1)): return file
	_remember(key, file)
	return file

static func _remember(key: String, file: ELParticleFile) -> void:
	_files[key] = file
	_order.append(key)
	while _order.size() > CACHE_LIMIT: _files.erase(_order.pop_front())

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, BLEND;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 grid = vec2(1.0);
uniform float glow = 1.0;
uniform bool scene_lit = false;
uniform int glow_cells = -1;
#include "res://src/render/arena_atmosphere.gdshaderinc"
varying vec4 tint;
varying float sprite_extent;
varying flat vec2 atlas_slot;
varying flat float source_cell;
SPRITE_SIZE_FUNCTION
SOFT_FUNCTION
ADD_FUNCTION
ATLAS_FUNCTION
void vertex() {
	float size = sprite_half_extent(length(MODEL_MATRIX[0].xyz), PROJECTION_MATRIX);
	sprite_extent = size;
	float cell = floor(length(MODEL_MATRIX[1].xyz) - 0.5);
	source_cell = cell;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	vec2 slot = vec2(mod(cell, grid.x), floor(cell / grid.x));
	atlas_slot = vec2(slot.x, grid.y - 1.0 - slot.y);
	// Cells count up from the bottom row of the stored image; the sprite's top
	// edge shows the lower edge of its cell.
	UV = (UV + slot) / grid;
	UV.y = 1.0 - UV.y;
	tint = INSTANCE_CUSTOM;
}
void fragment() {
	vec4 texel = sprite_atlas(atlas, UV, atlas_slot, grid);
	bool emitting = glow_cells < 0 || (glow_cells > 0 && source_cell >= 0.0 && source_cell < 16.0 && (glow_cells & (1 << int(source_cell))) != 0);
	vec3 colour = texel.rgb * tint.rgb * (emitting ? glow : 1.0);
	ALBEDO = scene_lit && !emitting ? arena_atmosphere_light(colour) : colour;
	ALPHA = SPRITE_ADD(texel.a * tint.a * sprite_soft(SCREEN_UV, VERTEX.z, INV_PROJECTION_MATRIX, sprite_extent));
}
"""
