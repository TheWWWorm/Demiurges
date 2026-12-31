class_name ELFirstMapPresentation
extends Node3D
## Map presentation that does not change the simulation. The first game
## uses all of it; the second game (`second`) its sounds only: building
## sounds, terrain ambience and hero footsteps, which its executable runs by
## the same rules and from the same sfx folders, and the building idle
## particles (BuildingsPFX/<model>/Idle.pfx, drawn by the map's own effects,
## which the view hands over). Its blazons, table effects and weather belong
## to its own scripts and effects.
##
## Ownership blazons. Every owned castle, hero, mine, mana node, fort, shop
## and captured shrine or citadel carries its owner's blazon: a 41 px cell of
## Interface/Blazon/color (the blazon colour, a 6 x 6 grid) under a cell of
## the owner's logo from a mounted sheet or the starter atlas, as a
## camera-facing quad 1.3 units above the figure's top. A capture changes it
## at once. Options "Show blazons" switches them all off.
##
## Building sounds. A building whose table row names a sound folder
## (ResourceMine/NewBuildings SoundDir, AdditionalBuildings SndDir; mana
## nodes <Colour>ManaNode, castles <Colour>Castle) loops
## Buildings/<folder>/cycle.wav while it exists, and plays
## Buildings/<folder>/Idle00.wav each time its idle animation (cidle) comes
## round. Both are placed (as the second game's): full
## volume within 10 units of the listener, falling linearly to silence at 25,
## and panned by their angle to the camera's view (ELAudio.stereo_pan). They
## use the effects volume.
##
## Building particles. Mana nodes, volcano rocks and several additional
## buildings keep a looping map effect (SPEC_EFFECTS); a figure with
## BuildingsPFX/<model>/Idle.pfx plays it once with each idle round. Both
## games: the second game's teleport altar (TeleportKit, tebuad132) raises
## its column of light this way (#157), as do a few posts and shrines.
##
## Terrain ambience. While ambient sounds are on, the terrain in view is
## counted by colour (red, green, blue, black, lava, water; lava and water
## cells count 40 times), as percentages. Each colour at 30 % or more loops
## Ambient/<Colour>/circle.wav at that percentage of full volume. Each 64 ms
## step has a 64 x 0.0003 chance of one random Ambient/<Colour>/<n>.wav: the
## colour is chosen in proportion to its percentage among the first four
## (no sound for the rest), the file uniformly from 1..count.
##
## Second game: map figures (heroes and roaming creatures) take the shape's
## SndAdvDir as their sound folder, placed full within 30 units and silent at
## 60. Each footfall (event frame) of the walk or run clip plays
## Creatures/<SndAdvDir>/steps/sand/<n>.wav, n a random number up to 7, lower
## again while the file is missing; the map's ground always answers "sand".
## A figure with steps/sand/walk.wav (run.wav), such as a flying dragon,
## loops it while it walks (runs). Footsteps use the effects volume. The
## original builds a hero's boat figure without a sound folder, so a ship
## sails without steps, to the water's ambience alone.
const BLAZON_CELL := ELBlazonArt.CELL
## World size of the blazon quad: the original projects it with half-size
## 0.8, centred 0.8 + 0.5 above the object's top, so it scales
## with the camera like the map itself.
const BLAZON_SIZE := 1.6
const BLAZON_LIFT := 1.3
## Battle swords. A hero of the local player stopped by a hostile guard zone
## carries crossed swords until the day ends: the original sets a figure flag
## when the hero steps into or is placed in the zone and clears it with the
## day's movement. With free movement the warning also clears when the hero
## is free to move again. The map draws a 32 px screen quad of
## Interface/Big_states above the figure, the left cell, or the glowing right
## cell with a pulsing alpha (127-255) while the HUD's blinker for that hero
## runs (CBlinker, three bounces). Castles have no guard zone, so an assault
## on a castle shows none.
const SWORDS_CELL := 32.0
## Lift: the original centres it at 1.5 x the figure height + 2.2 (the
## blazon at height + 1.3).
const SWORDS_LIFT := 2.2
## The quad's 32 px in the original 600-line view, scaled to the window.
const SWORDS_LINES := 600.0
const SWORDS_BLINK := 0.75
const SOUND_NEAR := 10.0
const SOUND_FAR := 25.0
const STEP := 0.064
const AMBIENT_RATE := 0.0003
const AMBIENT_LOOP_MIN := 30
const AMBIENT_FOLDERS := ["Red", "Green", "Blue", "Black", "Lava", "Water"]
const WEIGHTED := 40
const MAX_ONE_SHOTS := 8
## Map effects started with a building figure (file name under the pfx root).
const SPEC_EFFECTS := {"Teacher": "Teacher00", "Master": "Master00", "Magister": "Magister00",
	"SpringOfStrength": "SpringStrength", "SpringOfDexterity": "SpringDexterity", "HealersCitadel": "HealersCitadel",
	"WanderersCitadel": "ShrineCraftingRd", "ShrineMagic": "ShrineMagicRd", "WardingStone": "WardingStone",
	# Their constructors pass effect ids 0x55, 0x57-0x59.
	"AltarOfWar": "AltarOfWar", "Dungeon1": "DungeonLvl1", "Dungeon2": "DungeonLvl2", "Dungeon3": "DungeonLvl3"}
## Table SpecEffect kinds of mana nodes and terrain objects.
const SPEC_KINDS := {1: "ManaNodeRed", 2: "ManaNodeBlack", 7: "BlueManaNode",
	3: "Voulcan2x2_1", 4: "Voulcan2x2_2", 5: "Voulcan2x2_3", 6: "Voulcan2x2_4"}
const OWNED_KINDS := ["hero", "resource_mine", "mana_node", "fort", "rune_shop", "el1_spell_shop"]
## Second game: placed range of a map figure's own sounds.
const FIGURE_NEAR := 30.0
const FIGURE_FAR := 60.0
## The terrain folder of footsteps on the second game's map.
const STEP_GROUND := "sand"
const STEP_TOP := 7
## Object groups whose rows can name a building sound folder (sound_folder).
const SOUND_GROUPS := ["mines", "laboratories", "factories", "additional_buildings", "mana_nodes", "buildings"]

var profile: ELProfile
var settings: ELSettings
var state: ELAdventureSession
var world: ELAdventureScene
var camera: Camera3D
## Ground point the map is heard from (the camera target).
var listener := Vector3.ZERO
## The camera's view direction; placed sounds pan by their angle to it.
var listener_forward := Vector3.FORWARD
var effects: ELAdventureEffects
var show_blazons := true
## The first-person walk hides the blazons: drawn for the map's view from
## above, they hang across the sky from the ground.
var walking := false:
	set(value):
		walking = value
		if _blazon_layer != null: _blazon_layer.visible = show_blazons and not walking
var ambient_on := true
var _volumes := {}
var _art: ELAdventureArt
var _blazon_layer: Node3D
## uid -> {back, fore, owner, top}
var blazons: Dictionary = {}
## uid -> {sprite, since (msec the swords appeared)}
var swords: Dictionary = {}
var _sword_heroes: Array[int] = []
var _textures: Dictionary = {}
var _dirty := true
## uid -> {folder, position, cycle (player or null)}
var sounding: Dictionary = {}
var _one_shots: Array[AudioStreamPlayer] = []
## uid -> spec effect file; started only near the camera.
var spec_effects: Dictionary = {}
## Running guard-zone ring pieces of occupied forts ("ring:<fort>:<piece>").
var fort_rings: Dictionary = {}
var _connected: Dictionary = {}
var _clock := 0.0
var _spec_clock := 0.0
var random := RandomNumberGenerator.new()
## Terrain percentages of the view (Red, Green, Blue, Black, Lava, Water).
var percentages := PackedInt32Array([0, 0, 0, 0, 0, 0])
var _ambient_counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
var ambient_loops: Dictionary = {}
## Random terrain sounds still playing.
var ambient_players: Array[AudioStreamPlayer] = []
## Started sound paths (latest 40), for checks.
var played: Array[String] = []
var _view_key := ""
## Second game: map sounds and idle effects, without blazons.
var second := false
## uid -> {model, folder, glide (player or null), glide_name, and the bound
## signal callables}: map figures with footsteps.
var walkers: Dictionary = {}
var _candidates: Array = []
var _candidates_size := -1
## uid -> [fields that choose its art, definition].
var _second_rows: Dictionary = {}

func build(data: ELProfile, preferences: ELSettings, session: ELAdventureSession, scene: ELAdventureScene, view_camera: Camera3D) -> void:
	profile = data
	settings = preferences
	state = session
	world = scene
	camera = view_camera
	second = profile.id == "el2"
	random.randomize()
	_art = ELAdventureArt.new(state.map)
	_blazon_layer = Node3D.new()
	add_child(_blazon_layer)
	if not second:
		effects = ELAdventureEffects.new()
		add_child(effects)
		effects.build(profile, settings, state)
		_textures["color"] = profile.texture("Interface/Blazon/color")
		_textures["swords"] = profile.texture("Interface/Big_states")
	for i in 4: _ambient_counts[i] = ambient_count(profile, AMBIENT_FOLDERS[i])
	if not state.event.is_connected(_state_event): state.event.connect(_state_event)
	apply(settings.values if settings != null else {})
	sync()

func apply(values: Dictionary) -> void:
	show_blazons = bool(values.get("show_blazons", true))
	ambient_on = bool(values.get("ambient_sounds", true))
	_volumes = values
	if _blazon_layer != null: _blazon_layer.visible = show_blazons and not walking
	if not ambient_on: _stop_ambience()
	ELAudio.positional_bus(bool(values.get("audio_reverse", false)))

func _state_event(data: Dictionary) -> void:
	_dirty = true
	# Pickup notices pause the map before the next sync. Stop the detached
	# sparkle immediately, even when the figure has already disappeared.
	if effects != null and data.get("kind") == "object_killed":
		var uid := int(data.id)
		effects.finish("idle:%d" % uid)
		effects.finish("spec:%d" % uid)
		spec_effects.erase(uid)

## Number of Ambient/<folder>/<n>.wav files from 1 upwards without a gap.
static func ambient_count(data: ELProfile, folder: String) -> int:
	var archive: ELArchive = data.archives.get("sfx")
	if archive == null: return 0
	var count := 0
	while archive.has("Ambient/%s/%d.wav" % [folder, count + 1]): count += 1
	return count

## Terrain colour of a map tile: 0 red, 1 green, 2 blue, 3 black, 4 lava,
## 5 water.
static func terrain_category(kind: int) -> int:
	if kind == 0x10 or kind == 0x13: return 5
	if kind == 0x11: return 4
	match ELAdventureArt.terrain_color(kind):
		"Red": return 0
		"Green": return 1
		"Blue": return 2
		"Black": return 3
	return 4

## Percentages of the counted tiles; lava and water count 40 times.
static func terrain_percentages(counts: PackedInt32Array) -> PackedInt32Array:
	var weighted := counts.duplicate()
	weighted[4] *= WEIGHTED
	weighted[5] *= WEIGHTED
	var total := 0
	for value: int in weighted: total += value
	var result := PackedInt32Array([0, 0, 0, 0, 0, 0])
	if total <= 0: return result
	for i in 6: result[i] = weighted[i] * 100 / total
	return result

## The random sound's colour for a roll of 1..100, or -1 for none.
static func ambient_colour(shares: PackedInt32Array, roll: int) -> int:
	var left := roll
	for i in 4:
		left -= shares[i]
		if left <= 0: return i
	return -1

## Owner whose blazon an object shows, or -1.
static func blazon_owner(session: ELAdventureSession, item: Dictionary) -> int:
	if item.is_empty() or not item.get("alive", true) or not item.get("visible", true) or not item.get("placed", true): return -1
	var owner := int(item.get("owner", -1))
	if owner <= 0 or not session.players.has(owner): return -1
	if item.get("type") == "hero": return -1 if item.get("fortified", false) else owner
	# A player whose castle is destroyed loses every building blazon: the
	# original's elimination calls SetBlazon(-1) on the castle's figure and on
	# each building the player owns, and the map draws no blazon below 0.
	# Owners stay as they are.
	if not session.scenario.is_empty() and not bool(session.scenario.get("castles", {}).get(owner, {}).get("alive", true)): return -1
	if item.get("type") in OWNED_KINDS or ELFirstScenario.is_castle(item): return owner
	if item.get("group") == "additional_buildings" and str(item.get("name", "")) in ELAdditionalBuildings.OWNED: return owner
	return -1

## A player's blazon (x) and blazon colour (y) from the map, -1 when unset.
static func player_blazon(session: ELAdventureSession, owner: int) -> Vector2i:
	return ELPlayerProfile.player_blazon(session, owner)

## Sound folder of a building, "" for none.
static func sound_folder(data: ELProfile, item: Dictionary, row: Dictionary) -> String:
	# Second-game bodies take their row from the creature shapes, whose SndDir
	# is a creature's folder, not a building's.
	if item.get("type") == "corpse": return ""
	match str(item.get("group", "")):
		"mines", "laboratories", "factories": return str(row.get("SoundDir", ""))
		"additional_buildings": return str(row.get("SndDir", ""))
		"mana_nodes": return str(row.get("MagicColor", "")) + "ManaNode" if not str(row.get("MagicColor", "")).is_empty() else ""
	if ELFirstScenario.is_castle(item) and not str(row.get("MagicColor", "")).is_empty(): return str(row.MagicColor) + "Castle"
	return ""

## Persistent map effect file of an object, "" for none.
static func spec_effect(item: Dictionary, row: Dictionary) -> String:
	if item.get("group") == "additional_buildings": return str(SPEC_EFFECTS.get(str(item.get("name", "")), ""))
	if item.get("group") in ["mana_nodes", "terrain_objects"]: return str(SPEC_KINDS.get(int(row.get("SpecEffect", 0)), ""))
	# First-game castles: <Colour>Castle, then D1-D3 as the castle is damaged.
	if item.has("castle_stage") and ELFirstScenario.is_castle(item) and not str(row.get("MagicColor", "")).is_empty():
		return str(row.MagicColor) + "Castle" + ["", "D1", "D2", "D3"][clampi(int(item.castle_stage), 0, 3)]
	return ""

## Linear gain of a positional building sound at a ground distance.
static func distance_gain(distance: float) -> float:
	if distance <= SOUND_NEAR: return 1.0
	if distance >= SOUND_FAR: return 0.0
	return 1.0 - (distance - SOUND_NEAR) / (SOUND_FAR - SOUND_NEAR)

## A free panned bus for a placed building sound.
func _placed_bus() -> StringName:
	var used: Array = []
	for player: AudioStreamPlayer in _one_shots: used.append(player.bus)
	for uid: int in sounding:
		if sounding[uid].cycle is AudioStreamPlayer: used.append(sounding[uid].cycle.bus)
	for uid: int in walkers:
		if walkers[uid].glide is AudioStreamPlayer: used.append(walkers[uid].glide.bus)
	var slot := 0
	while used.has(StringName("Positional Map %d" % slot)): slot += 1
	return ELAudio.pan_bus("Map %d" % slot, bool(settings.values.get("audio_reverse", false)) if settings != null else false)

func _place(player: AudioStreamPlayer, at: Vector3) -> void:
	var pan := ELAudio.stereo_pan(listener, listener_forward, at)
	player.set_meta("pan", pan)
	ELAudio.set_pan(player.bus, pan, profile.id)

func _object_position(item: Dictionary, row: Dictionary) -> Vector3:
	var uid := int(item.uid)
	if world.actors.has(uid): return world.actors[uid].position
	var center := ELAdventureGrid.center(item, row)
	return Vector3(center.x * ELAdventureTerrain.CELL, 0, -center.y * ELAdventureTerrain.CELL)

## Rebuilds blazons, sounds and effects from the objects.
func sync() -> void:
	_dirty = false
	var seen := {}
	_sword_heroes.clear()
	for item: Dictionary in (_second_objects() if second else state.objects.values()):
		var uid := int(item.get("uid", -1))
		if not second and item.get("type") == "hero": _sword_heroes.append(uid)
		var definition := _definition(item)
		if definition.is_empty() or definition.get("hidden", false): continue
		var row: Dictionary = definition.get("row", {})
		seen[uid] = true
		if second:
			_sync_walker(uid, row)
		else: _sync_blazon(item, row)
		var alive: bool = item.get("alive", true) and item.get("visible", true) and not item.get("opened", false)
		var folder := sound_folder(profile, item, row) if alive else ""
		if folder.is_empty(): _drop_sound(uid)
		elif not sounding.has(uid): sounding[uid] = {"folder": folder, "position": _object_position(item, row), "cycle": null}
		else: sounding[uid].folder = folder
		var file := spec_effect(item, row) if alive and not second else ""
		if file.is_empty():
			if spec_effects.has(uid):
				effects.finish("spec:%d" % uid)
				spec_effects.erase(uid)
		elif spec_effects.get(uid, {}).get("file", "") != file:
			effects.finish("spec:%d" % uid)
			spec_effects[uid] = {"file": file, "position": _object_position(item, row), "yaw": world.object_yaw(item), "running": false}
		_connect_model(uid)
	for uid: int in blazons.keys():
		if not seen.has(uid): _drop_blazon(uid)
	for uid: int in sounding.keys():
		if not seen.has(uid): _drop_sound(uid)
	for uid: int in walkers.keys():
		if not seen.has(uid): _drop_walker(uid)
	for uid: int in spec_effects.keys():
		if not seen.has(uid):
			effects.finish("spec:%d" % uid)
			spec_effects.erase(uid)

func _connect_model(uid: int) -> void:
	var model: ELModel = world.object_models.get(uid)
	if model == null or _connected.get(uid) == model: return
	_connected[uid] = model
	if world.actors.has(uid):
		if effects == null: return
		if ["cidle", "cspecial1", "cwalk"].all(func(clip: String) -> bool: return actor_clip_file(profile, model.template, clip).is_empty()): return
		var clip_effect := _actor_idle_effect.bind(uid, model)
		model.animation_started.connect(clip_effect)
		model.animation_looped.connect(clip_effect)
		_actor_idle_effect(model.clip, uid, model)
		return
	model.animation_looped.connect(_idle_round.bind(uid))

## The clips a map figure's state names its particles by (the second game's
## mobile figure: Idle, Special<n> for an idle variant, Walk, Run, TapIdle,
## Instant, Attack); a death or hit on the map has none.
const ACTOR_CLIP_EFFECTS := ["idle", "walk", "run", "tapidle", "instant", "attack"]

## CreaturesPFX/<model>/<clip>.pfx for a map figure's clip ("cspecial2" ->
## Special2.pfx), or "" when the clip has none.
static func actor_clip_file(data: ELProfile, template: String, clip: String) -> String:
	var archive: ELArchive = data.archives.get("pfx") if data != null else null
	if archive == null or clip.length() < 2 or not clip[0] in ["c", "u"]: return ""
	var stem := clip.substr(1)
	if not stem in ACTOR_CLIP_EFFECTS and not (stem.begins_with("special") and stem.substr(7).is_valid_int()): return ""
	var file := "CreaturesPFX/%s/%s.pfx" % [template, stem[0].to_upper() + stem.substr(1)]
	return file if archive.has(file) else ""

## Both games' map actors carry their clip's particles. EL1 CHero creates a
## mobile figure whose idle callback loads CreaturesPFX/<model>/Idle.pfx, as
## EL2 does for its Wall of Lava. In EL2 each new state loads its own file in
## place of the last: an idle variant Special<n>.pfx, a walk Walk.pfx (EL1's
## executable names the same files; read from its strings only). A hero's
## weapon glow is in all of them, so it stays on through the gestures (#438).
## Keep the effect on the live figure for each round.
func _actor_idle_effect(clip: String, uid: int, model: ELModel) -> void:
	if world.actors.get(uid) != model: return
	var name := "actor_idle:%d" % uid
	var item := state.object(uid)
	# A move names its file by the state, not by the clip the model keeps
	# under its code (many second-game models store their run clip as walk);
	# a model with the one file has it for both.
	var file := actor_clip_file(profile, model.template, clip)
	if _moving_clip(model, clip):
		var run := _run_clip(model, clip) and clip != ELAdventureScene.walk_clip(model)
		file = actor_clip_file(profile, model.template, "crun" if run else "cwalk")
		if file.is_empty(): file = actor_clip_file(profile, model.template, "cwalk" if run else "crun")
	if file.is_empty() or item.get("type") == "corpse" or not item.get("alive", false) or not _near_view(model.position) or not _in_sight(uid):
		effects.finish(name)
		return
	# The actor restarts its track on every animation wrap. A second
	# particle cycle would overlay an earlier pose on the actor (#518).
	effects.start(name, {"file": file, "x": 0.0, "y": 0.0, "z": 0.0, "loops": 0, "story": true}, 0.0, false, null, model)

func _sync_blazon(item: Dictionary, row: Dictionary) -> void:
	var uid := int(item.uid)
	var owner := blazon_owner(state, item)
	var picture := player_blazon(state, owner) if owner > 0 else Vector2i(-1, -1)
	if owner <= 0 or picture.x < 0 or picture.y < 0:
		_drop_blazon(uid)
		return
	var entry: Dictionary = blazons.get(uid, {})
	if entry.get("picture", Vector2i(-2, -2)) != picture:
		_drop_blazon(uid)
		entry = {"back": _sprite(_textures.get("color"), ELBlazonArt.cell_rect(picture.y), 0),
			"fore": _sprite(ELBlazonArt.logo_texture(profile, picture.x), ELBlazonArt.logo_region(picture.x), 1),
			"picture": picture, "owner": owner}
		blazons[uid] = entry
	entry.top = maxf(world.object_top(uid), 0.0)
	entry.row = row
	_place_blazon(uid, item)

func _sprite(sheet: Texture2D, region: Rect2, layer: int) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = sheet
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.pixel_size = BLAZON_SIZE / BLAZON_CELL
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.no_depth_test = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.render_priority = 20 + layer
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blazon_layer.add_child(sprite)
	return sprite

func _place_blazon(uid: int, item: Dictionary) -> void:
	var entry: Dictionary = blazons[uid]
	var at := _object_position(item, entry.row) + Vector3(0, float(entry.top) + BLAZON_LIFT, 0)
	var shown: bool
	if world.actors.has(uid): shown = world.actors[uid].visible
	else:
		# Remembered scenery can stay drawn, but its current owner is hidden.
		# A remembered fort or castle shows no owner, even the viewer's own:
		# it may have changed hands out of sight (#390).
		var viewer := state.current_player
		shown = ELFog.seen(state, viewer, item) \
			or (int(item.get("owner", -1)) == viewer and not ELFog.garrisoned(item))
	for key: String in ["back", "fore"]:
		entry[key].position = at
		entry[key].visible = shown

func _drop_blazon(uid: int) -> void:
	var entry: Dictionary = blazons.get(uid, {})
	for key: String in ["back", "fore"]:
		if entry.has(key) and is_instance_valid(entry[key]): entry[key].queue_free()
	blazons.erase(uid)

func _update_swords() -> void:
	for uid: int in _sword_heroes:
		var item := state.object(uid)
		var model: Node3D = world.actors.get(uid)
		var wanted: bool = item.get("danger_pulse", false) and item.get("alive", false) and item.get("visible", true) and item.get("placed", true) \
			and not item.get("fortified", false) and model != null and _textures.get("swords") != null
		if not wanted:
			_drop_swords(uid)
			continue
		var entry: Dictionary = swords.get(uid, {})
		if entry.is_empty():
			var sprite := Sprite3D.new()
			sprite.texture = _textures.swords
			sprite.region_enabled = true
			sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sprite.shaded = false
			sprite.no_depth_test = true
			sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			sprite.render_priority = 22
			sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Not a blazon: "Show blazons" does not hide it.
			add_child(sprite)
			entry = {"sprite": sprite, "since": Time.get_ticks_msec()}
			swords[uid] = entry
		var sprite: Sprite3D = entry.sprite
		var age := (Time.get_ticks_msec() - int(entry.since)) / 1000.0
		var glowing := age < SWORDS_BLINK
		sprite.region_rect = Rect2(SWORDS_CELL if glowing else 0.0, 0, SWORDS_CELL, SWORDS_CELL)
		# Three bounces of the alpha between 255 and 127.
		var phase := fmod(age / (SWORDS_BLINK / 3.0), 2.0)
		sprite.modulate.a = (1.0 - 0.5 * (phase if phase < 1.0 else 2.0 - phase)) if glowing else 1.0
		var top := maxf(world.object_top(uid), 0.0)
		var at := model.position + Vector3(0, top * 1.5 + SWORDS_LIFT, 0)
		sprite.position = at
		sprite.visible = model.visible
		sprite.pixel_size = _screen_units(at) / SWORDS_LINES
	for uid: int in swords.keys():
		if not _sword_heroes.has(uid): _drop_swords(uid)

## World height that covers a full window height at `at` (map coordinates).
func _screen_units(at: Vector3) -> float:
	if camera == null: return BLAZON_SIZE * 10.0
	var size := camera.get_viewport().get_visible_rect().size if camera.get_viewport() != null else Vector2(4, 3)
	var aspect := size.y / maxf(1.0, size.x) if camera.keep_aspect == Camera3D.KEEP_WIDTH else 1.0
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL: return camera.size * aspect
	var distance := maxf(0.1, -(camera.global_transform.affine_inverse() * (global_transform * at)).z)
	return 2.0 * distance * tan(deg_to_rad(camera.fov) * 0.5) * aspect

func _drop_swords(uid: int) -> void:
	var entry: Dictionary = swords.get(uid, {})
	if entry.has("sprite") and is_instance_valid(entry.sprite): entry.sprite.queue_free()
	swords.erase(uid)

func _drop_sound(uid: int) -> void:
	var entry: Dictionary = sounding.get(uid, {})
	if entry.get("cycle") != null and is_instance_valid(entry.cycle):
		entry.cycle.stop()
		entry.cycle.queue_free()
	sounding.erase(uid)

## Second game: only buildings that can sound and map figures matter; its
## maps carry a thousand or more scenery objects, and sync runs on every map
## event. The list is rebuilt when objects come or go.
func _second_objects() -> Array:
	if state.objects.size() != _candidates_size:
		_candidates_size = state.objects.size()
		_candidates = state.objects.keys().filter(func(id: int) -> bool:
			var item: Dictionary = state.objects[id]
			return str(item.get("group", "")) in SOUND_GROUPS or str(item.get("group", "")) in ["heroes", "np_heroes"])
	var result := []
	for id: int in _candidates:
		var item: Dictionary = state.objects.get(id, {})
		if not item.is_empty(): result.append(item)
	return result

## The object's art; the second game keeps it per object while the fields
## that choose it stay the same, boarding or leaving a ship included (#340).
func _definition(item: Dictionary) -> Dictionary:
	if not second: return _art.resolve(item)
	var signature := [item.get("owner"), item.get("shape"), item.get("level"), item.get("type"), item.get("visible", true), item.get("name"), item.get("ship", false), item.get("alive", true)]
	var cached: Array = _second_rows.get(item.get("uid"), [])
	if not cached.is_empty() and cached[0] == signature: return cached[1]
	var definition := _art.resolve(item)
	_second_rows[item.get("uid")] = [signature, definition]
	return definition

## Second game: a map figure with a SndAdvDir hears its footfalls.
func _sync_walker(uid: int, row: Dictionary) -> void:
	var model: ELModel = world.actors.get(uid)
	var folder := str(row.get("SndAdvDir", ""))
	if model == null or folder.is_empty():
		_drop_walker(uid)
		return
	var steps := "Creatures/%s/steps/%s/" % [folder, STEP_GROUND]
	var entry: Dictionary = walkers.get(uid, {})
	if entry.get("model") == model and entry.get("folder") == steps: return
	_drop_walker(uid)
	entry = {"model": model, "folder": steps, "glide": null, "glide_name": "",
		"footfall": _footfall.bind(uid), "started": _walk_started.bind(uid)}
	walkers[uid] = entry
	model.frame_event.connect(entry.footfall)
	model.animation_started.connect(entry.started)
	# Decoded now, so a figure's first steps do not stall the map.
	for n in range(1, STEP_TOP + 1): ELAudio.sound(profile, steps + "%d.wav" % n)
	if _moving_clip(model, model.base_clip()): _walk_started(model.base_clip(), uid)

func _drop_walker(uid: int) -> void:
	var entry: Dictionary = walkers.get(uid, {})
	if entry.is_empty(): return
	_stop_glide(entry)
	if is_instance_valid(entry.model):
		if entry.model.frame_event.is_connected(entry.footfall): entry.model.frame_event.disconnect(entry.footfall)
		if entry.model.animation_started.is_connected(entry.started): entry.model.animation_started.disconnect(entry.started)
	walkers.erase(uid)

## The clips a map figure moves with (ELAdventureScene.move_actor).
static func _moving_clip(model: ELModel, clip: String) -> bool:
	if clip.is_empty() or clip == "cidle": return false
	return clip in ["cwalk", "crun"] or clip == ELAdventureScene.walk_clip(model) or clip == model.clip_for_code(ELAdventureScene.RUN_CODE)

static func _run_clip(model: ELModel, clip: String) -> bool:
	return clip == "crun" or (clip == model.clip_for_code(ELAdventureScene.RUN_CODE) and clip != ELAdventureScene.walk_clip(model))

## A footfall of the walk or run clip: one numbered step at the figure.
func _footfall(clip: String, uid: int) -> void:
	var entry: Dictionary = walkers.get(uid, {})
	if entry.is_empty() or not is_instance_valid(entry.model): return
	var model: ELModel = entry.model
	if not _moving_clip(model, clip) or not model.is_visible_in_tree(): return
	var at := model.position
	if _ground_distance(at) >= FIGURE_FAR: return
	var top := STEP_TOP
	while top >= 1:
		var n := random.randi_range(1, top)
		var path: String = entry.folder + "%d.wav" % n
		if ELAudio.sound(profile, path) != null:
			_play_one_shot(path, at, FIGURE_NEAR, FIGURE_FAR)
			return
		top = n - 1

## A figure starting its walk (run) clip loops steps/<ground>/walk.wav
## (run.wav) when it has one; any other clip stops it.
func _walk_started(clip: String, uid: int) -> void:
	var entry: Dictionary = walkers.get(uid, {})
	if entry.is_empty() or not is_instance_valid(entry.model): return
	var model: ELModel = entry.model
	var name := ""
	if _moving_clip(model, clip): name = "run.wav" if _run_clip(model, clip) else "walk.wav"
	if name == entry.glide_name and (name.is_empty() or entry.glide is AudioStreamPlayer): return
	_stop_glide(entry)
	if name.is_empty(): return
	var source := ELAudio.sound(profile, entry.folder + name)
	if source == null: return
	var loop: AudioStreamWAV = source.duplicate()
	ELAudio.loop_whole(loop)
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.bus = _placed_bus()
	player.stream = loop
	entry.glide = player
	entry.glide_name = name
	_update_glide(entry)
	player.play()
	_note(entry.folder + name)

func _stop_glide(entry: Dictionary) -> void:
	if entry.get("glide") is AudioStreamPlayer and is_instance_valid(entry.glide):
		entry.glide.stop()
		entry.glide.queue_free()
	entry.glide = null
	entry.glide_name = ""

func _update_glide(entry: Dictionary) -> void:
	var at: Vector3 = entry.model.position
	entry.glide.volume_db = _placed_db(_ground_distance(at), FIGURE_NEAR, FIGURE_FAR) if entry.model.is_visible_in_tree() else -80.0
	_place(entry.glide, at)

func _update_glides() -> void:
	for uid: int in walkers:
		var entry: Dictionary = walkers[uid]
		if not is_instance_valid(entry.model):
			_dirty = true
		elif entry.glide is AudioStreamPlayer: _update_glide(entry)

func _effects_db() -> float:
	return linear_to_db(maxf(0.0001, ELAudio.option_gain(float(_volumes.get("effects", 0.8)), profile.id)))

## Effects volume of a placed sound at a ground distance (first game: the
## building fall-off; second game: its mixer's law on the same fade).
func _placed_db(distance: float, near := SOUND_NEAR, far := SOUND_FAR) -> float:
	var fade := 1.0 if distance <= near else clampf(1.0 - (distance - near) / (far - near), 0.0, 1.0)
	return _effects_db() + linear_to_db(maxf(0.0001, ELAudio.placed_gain(fade, profile.id)))

func _ambience_db() -> float:
	return linear_to_db(maxf(0.0001, float(_volumes.get("ambience", 0.55))))

func _ground_distance(at: Vector3) -> float:
	return Vector2(at.x - listener.x, at.z - listener.z).length()

## A building's figure started a use clip (the runestone barrier's "uinstant"):
## its Buildings/<folder>/<sound>.wav at the building, within hearing range.
func building_used(uid: int, sound: String) -> void:
	var entry: Dictionary = sounding.get(uid, {})
	if not entry.is_empty() and _ground_distance(entry.position) < SOUND_FAR:
		_play_one_shot("Buildings/%s/%s.wav" % [entry.folder, sound], entry.position)

## A building's idle animation came round: its Idle00 sound and Idle effect.
func _idle_round(clip: String, uid: int) -> void:
	if clip != "cidle": return
	var item := state.object(uid)
	if item.is_empty() or not item.get("alive", true): return
	var definition := _art.resolve(item)
	var entry: Dictionary = sounding.get(uid, {})
	if not entry.is_empty() and _ground_distance(entry.position) < SOUND_FAR:
		_play_one_shot("Buildings/%s/Idle00.wav" % entry.folder, entry.position)
	var model := str(definition.get("model", ""))
	var file := "BuildingsPFX/%s/Idle.pfx" % model
	var archive: ELArchive = profile.archives.get("pfx")
	if effects != null and not model.is_empty() and archive != null and archive.has(file) and _near_view(_object_position(item, definition.get("row", {}))) and _in_sight(uid):
		var at := _object_position(item, definition.get("row", {}))
		effects.start("idle:%d" % uid, {"file": file, "x": at.x, "y": -at.z, "z": at.y, "loops": 1}, 0.0)
		effects.orient("idle:%d" % uid, world.object_yaw(item))

func _play_one_shot(path: String, at: Vector3, near := SOUND_NEAR, far := SOUND_FAR) -> void:
	var stream := ELAudio.sound(profile, path)
	if stream == null: return
	var player: AudioStreamPlayer = null
	for candidate: AudioStreamPlayer in _one_shots:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		if _one_shots.size() >= MAX_ONE_SHOTS: return
		player = AudioStreamPlayer.new()
		add_child(player)
		player.bus = _placed_bus()
		_one_shots.append(player)
	player.stream = stream
	player.set_meta("at", at)
	player.set_meta("range", Vector2(near, far))
	player.volume_db = _placed_db(_ground_distance(at), near, far)
	_place(player, at)
	player.play()
	_note(path)

func _note(path: String) -> void:
	played.append(path)
	if played.size() > 40: played.pop_front()

func _near_view(at: Vector3) -> bool:
	var radius := (camera.size if camera != null else 42.0) * 1.2 + 16.0
	return _ground_distance(at) <= radius

func _process(delta: float) -> void:
	if state == null: return
	if _dirty: sync()
	for uid: int in blazons:
		_place_blazon(uid, state.object(uid))
	if not second: _update_swords()
	_update_cycles()
	_spec_clock += delta
	if _spec_clock >= 0.5:
		_spec_clock = 0.0
		_update_spec_effects()
		if not second: _update_fort_rings()
	for player: AudioStreamPlayer in _one_shots:
		if player.playing:
			var reach: Vector2 = player.get_meta("range", Vector2(SOUND_NEAR, SOUND_FAR))
			player.volume_db = _placed_db(_ground_distance(player.get_meta("at", listener)), reach.x, reach.y)
			_place(player, player.get_meta("at", listener))
	_update_glides()
	_clock += delta
	while _clock >= STEP:
		_clock -= STEP
		_ambient_step()

func _update_cycles() -> void:
	for uid: int in sounding:
		var entry: Dictionary = sounding[uid]
		var distance := _ground_distance(entry.position)
		if entry.cycle == null and distance < SOUND_FAR:
			var source := ELAudio.sound(profile, "Buildings/%s/cycle.wav" % entry.folder)
			if source == null:
				entry.cycle = false
				continue
			var loop: AudioStreamWAV = source.duplicate()
			ELAudio.loop_whole(loop)
			var player := AudioStreamPlayer.new()
			add_child(player)
			player.bus = _placed_bus()
			player.stream = loop
			player.volume_db = _placed_db(distance)
			_place(player, entry.position)
			player.play()
			entry.cycle = player
			_note("Buildings/%s/cycle.wav" % entry.folder)
		elif entry.cycle is AudioStreamPlayer:
			if distance > SOUND_FAR + 5.0:
				entry.cycle.stop()
				entry.cycle.queue_free()
				entry.cycle = null
			else:
				entry.cycle.volume_db = _placed_db(distance)
				_place(entry.cycle, entry.position)

## An object the local player sees now: one-shot idle effects never play
## under the fog.
func _in_sight(uid: int) -> bool:
	var model: ELModel = world.object_models.get(uid)
	if model != null and not model.visible: return false
	if world.fog_session == null: return true
	var item := state.object(uid)
	return not item.is_empty() and ELFog.object_state(world.fog_session, world.fog_player, item) == ELFog.VISIBLE

## An object whose figure is drawn for the local player: in sight, or a
## static object in explored fog (dimmed there). A persistent map effect
## belongs to its object, as in the second game, so a mana node or a volcano
## out of sight keeps its particles instead of losing them the moment the
## hero walks off (#451; at night the dimmed node looked fully lit without
## them). A castle's effect names its live damage stage, which fog keeps
## from the player, so castles keep theirs to sight.
func _drawn(uid: int) -> bool:
	var model: ELModel = world.object_models.get(uid)
	if model != null and not model.visible: return false
	if world.fog_session == null: return true
	var item := state.object(uid)
	if item.is_empty() or ELFog.garrisoned(item): return _in_sight(uid)
	return ELFog.shown(world.fog_session, world.fog_player, item)

func _update_spec_effects() -> void:
	for uid: int in spec_effects:
		var entry: Dictionary = spec_effects[uid]
		var near := _near_view(entry.position) and _drawn(uid)
		if near and not entry.running:
			effects.start("spec:%d" % uid, {"file": entry.file + ".pfx", "x": entry.position.x, "y": -entry.position.z, "z": entry.position.y, "loops": -1}, 0.0)
			effects.orient("spec:%d" % uid, float(entry.yaw))
			entry.running = effects.effects.has("spec:%d" % uid)
		elif not near and entry.running:
			effects.finish("spec:%d" % uid)
			entry.running = false

## The guard zone of an occupied fort is ringed by twelve looping pieces,
## Intercept5x5_NN.pfx, as in the second game: the original walks the map
## cells its fort zones mark and gives each cell of the 5 x 5 square around
## the garrison (on the fort's origin) the piece ELAdventureEffects.RING_PIECES
## names for it, rows read north to south from the garrison's row + 2 (map y
## grows northwards here too, and each piece's flames trace the side of its
## cell that faces away from the fort, so read the other way round the pieces
## fell inside the square in loose bits, #333). Only cells the zone covers get
## one, and only for a fort the local player sees.
func ring_cells(fort: Dictionary) -> Dictionary:
	var result := {}
	var garrison := state.object(int(fort.get("garrison", -1)))
	if fort.get("type") != "fort" or not fort.get("alive", true) or not fort.get("placed", true) or garrison.is_empty() or not garrison.get("alive", false) or not garrison.get("fortified", false): return result
	var zone: Dictionary = state.interception.zones.get(int(garrison.uid), {}) if state.interception != null else {}
	var covered := {}
	for cell: Vector2i in zone.get("cells", []): covered[cell] = true
	var origin := Vector2i(int(fort.x), int(fort.y))
	for index in ELAdventureEffects.RING_PIECES.size():
		var piece: int = ELAdventureEffects.RING_PIECES[index]
		var cell := origin + Vector2i(index % 5 - 2, 2 - index / 5)
		if piece >= 0 and covered.has(cell): result[cell] = piece
	return result

func _update_fort_rings() -> void:
	var wanted := {}
	for fort: Dictionary in state.objects.values():
		if fort.get("type") != "fort" or int(fort.get("garrison", -1)) < 0 or not _in_sight(int(fort.uid)): continue
		var cells := ring_cells(fort)
		for cell: Vector2i in cells:
			var name := "ring:%d:%d" % [int(fort.uid), cells[cell]]
			wanted[name] = true
			if fort_rings.has(name) and effects.effects.has(name): continue
			var at := world.ground_position(float(cell.x), float(cell.y))
			effects.keep_file(profile, "Intercept5x5_%02d.pfx" % cells[cell])
			effects.start(name, {"file": "Intercept5x5_%02d.pfx" % cells[cell], "x": at.x, "y": -at.z, "z": at.y, "story": true}, 0.0)
	for name: String in fort_rings:
		if not wanted.has(name): effects.finish(name)
	fort_rings = wanted

## Ground cells under the view: the corners of the viewport on the ground.
func view_cells() -> Rect2i:
	if camera == null or not camera.is_inside_tree(): return Rect2i()
	var size := camera.get_viewport().get_visible_rect().size
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
		var hit: Variant = Plane(Vector3.UP, 0).intersects_ray(camera.project_ray_origin(corner), camera.project_ray_normal(corner))
		if hit == null: continue
		var cell := Vector2(hit.x, -hit.z) / ELAdventureTerrain.CELL
		low = low.min(cell)
		high = high.max(cell)
	if low.x == INF: return Rect2i()
	var first := Vector2i(maxi(0, floori(low.x)), maxi(0, floori(low.y)))
	var last := Vector2i(mini(state.map.width - 1, floori(high.x)), mini(state.map.height - 1, floori(high.y)))
	return Rect2i(first, (last - first + Vector2i.ONE).max(Vector2i.ZERO))

## Recounts the terrain colours of the view.
func count_view() -> void:
	var cells := view_cells()
	var key := str(cells)
	if key == _view_key: return
	_view_key = key
	var counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var kind := state.map.tile(x, y)
			if kind >= 0: counts[terrain_category(kind)] += 1
	percentages = terrain_percentages(counts)

func _ambient_step() -> void:
	if not ambient_on:
		return
	count_view()
	if random.randf() < STEP * 1000.0 * AMBIENT_RATE:
		var colour := ambient_colour(percentages, random.randi_range(1, 100))
		if colour >= 0 and _ambient_counts[colour] > 0:
			var path := "Ambient/%s/%d.wav" % [AMBIENT_FOLDERS[colour], random.randi_range(1, _ambient_counts[colour])]
			var stream := ELAudio.sound(profile, path)
			# Earlier random sounds keep playing; a new one starts beside them.
			if stream != null and ambient_players.size() < MAX_ONE_SHOTS:
				var player := AudioStreamPlayer.new()
				add_child(player)
				# Full volume at a random pan of -100..100.
				var used: Array = ambient_players.map(func(other: AudioStreamPlayer) -> StringName: return other.bus)
				var slot := 0
				while used.has(StringName("Positional Ambience %d" % slot)): slot += 1
				player.bus = ELAudio.pan_bus("Ambience %d" % slot, bool(_volumes.get("audio_reverse", false)))
				var pan := (random.randi_range(0, 200) - 100) / 100.0
				player.set_meta("pan", pan)
				ELAudio.set_pan(player.bus, pan, profile.id)
				player.stream = stream
				player.volume_db = _ambience_db()
				player.finished.connect(_ambient_finished.bind(player))
				player.play()
				ambient_players.append(player)
				_note(path)
	for i in 6:
		var folder: String = AMBIENT_FOLDERS[i]
		var player: AudioStreamPlayer = ambient_loops.get(folder)
		if percentages[i] < AMBIENT_LOOP_MIN:
			if player != null:
				player.stop()
				player.queue_free()
				ambient_loops.erase(folder)
			continue
		if player == null:
			var source := ELAudio.sound(profile, "Ambient/%s/circle.wav" % folder)
			if source == null: continue
			var loop: AudioStreamWAV = source.duplicate()
			ELAudio.loop_whole(loop)
			player = AudioStreamPlayer.new()
			add_child(player)
			player.stream = loop
			player.play()
			ambient_loops[folder] = player
			_note("Ambient/%s/circle.wav" % folder)
		player.volume_db = _ambience_db() + linear_to_db(maxf(0.0001, ELAudio.placed_gain(percentages[i] / 100.0, profile.id)))

func _ambient_finished(player: AudioStreamPlayer) -> void:
	ambient_players.erase(player)
	player.queue_free()

func _stop_ambience() -> void:
	for folder: String in ambient_loops:
		ambient_loops[folder].stop()
		ambient_loops[folder].queue_free()
	ambient_loops.clear()
	for player: AudioStreamPlayer in ambient_players: player.queue_free()
	ambient_players.clear()
	_view_key = ""

## The map behind a battle or window: its sounds pause with it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_ENABLED:
		var paused := what == NOTIFICATION_DISABLED
		for child: Node in get_children():
			if child is AudioStreamPlayer: child.stream_paused = paused
		for uid: int in sounding:
			if sounding[uid].cycle is AudioStreamPlayer: sounding[uid].cycle.stream_paused = paused

func _exit_tree() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
