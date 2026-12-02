class_name ELLaneRunner
extends Node
## A remake addition: a small endless lane runner for the battle panel's
## "runner" readout (ELCombatGapPanel), made only of the installed game's own
## art. A Gibberling (the first game's GBBR creature, its CombatCreatures
## model and skin) runs down a three-lane road with an Orc Guard (ORGD) at
## its heels; adventure map pieces stand in its way and mana pickups lie on
## the road.
##
## Obstacles come in rows that always leave a way through:
## - "low", a stone of the land: jumped over (Up), or passed in another lane;
## - "high", a ruined arch: ducked under (Down), or passed in another lane;
## - "block", a statue: only passed in another lane (Left, Right).
## A row never blocks all three lanes; a row of only low or only high
## obstacles across the whole road must be jumped or ducked.
##
## The road crosses the lands of the four races in turn (ZONES: the Vitals,
## Synthets, Kinets and Chaots), ZONE_LENGTH each, from a land chosen at
## random for each run. Each land has its own terrain tiles, sky and sun,
## roadside pieces, trees, settlements, forest, mountains and creatures of
## its race wandering in the fields, its own stones on the road and mana
## nodes of its colour to pick up. Lands blend into each other along a
## ragged edge (the ground shader, lane_runner_ground.gdshader) and the sky
## turns as the runner nears the next.
##
## Modes: the runner plays itself (`auto`, an autopilot that changes lanes
## towards the clearest one and jumps or ducks in time, with a rare fumble
## so that a run ends now and then) until the player presses an arrow key,
## which hands it over at once (`press`). After IDLE_RESTART seconds without
## a key the run starts over in auto mode. A run ends on the first hit: the
## orc catches the gibberling, the panel blinks GAME OVER for OVER_TIME and a
## new run starts, in auto mode unless a key was pressed meanwhile.
## Each run opens with the camera swinging from in front of the runner
## (the orc behind it) round to its place behind and above (INTRO_TIME);
## the orc then falls back out of the picture (CHASE_BACK) until it catches
## the runner.
##
## Cost: the picture is a small viewport with its own world, rendered at
## RENDER_FPS while the readout is shown and not at all otherwise; the
## figures' animations and the game stop while it is hidden (`active`).
## Scenery is one figure per kind of piece (built a little each frame,
## BUILD_BUDGET) and plain copies of its meshes for the rest. The game logic
## needs no art: without `build` (or with art missing) it runs the same,
## which the headless check uses.

## Presentation cues; only the standalone screen attaches audio.
signal action(cue: StringName)

const LANE_WIDTH := 1.0
const START_SPEED := 5.5
const MAX_SPEED := 11.0
const ACCELERATION := 0.12
const JUMP_TIME := 0.6
const JUMP_HEIGHT := 0.85
## A low obstacle is cleared while the jump is this high.
const LOW_CLEAR := 0.4
const DUCK_TIME := 0.65
## How fast the runner crosses to another lane (world units per second).
const LANE_SPEED := 9.0
## How near (world units, along the road) an obstacle is to hit.
const HIT_DEPTH := 0.35
## How far off a lane's middle the runner still meets that lane's obstacle.
const HIT_SIDE := 0.55
const IDLE_RESTART := 10.0
const OVER_TIME := 2.4
## GAME OVER blinks: shown for BLINK_ON of every BLINK seconds.
const BLINK := 0.5
const BLINK_ON := 0.32
const INTRO_TIME := 1.8
## The road ahead kept filled with obstacles, and how far behind one is
## dropped.
const AHEAD := 55.0
const BEHIND := 6.0
## How far the scenery and ground reach ahead and behind: past the end of
## the fog both ways, so the land runs on into the haze.
const VIEW := 75.0
const BACK := 50.0
const FOG_BEGIN := 14.0
const FOG_END := 60.0
## The share of obstacles the autopilot reacts to too late.
const FUMBLE := 0.03
## Pictures a second in the battle panel (`render_fps`; the full-screen
## run, ELLaneRunnerScreen, renders every frame).
const RENDER_FPS := 30.0
## The orc's distance behind the runner at a run's start and, once the
## camera is behind the runner, out of the picture (it comes back on a hit).
const CHASE_GAP := 1.7
const CHASE_BACK := 8.0
const ARROWS := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
## How long the road runs through one land.
const ZONE_LENGTH := 320.0
## Microseconds of building per frame.
const BUILD_BUDGET := 2500
const POP_TIME := 0.22
## Keep the whole rotated footprint beyond the road's ragged edge and shoulder.
const SCENERY_EDGE := 1.5 * LANE_WIDTH + 0.6
const RECOIL_TIME := 0.24
const FALL_MARGIN := 0.12

## The races' lands. Names are map pieces (TerrObj, AdditionalBuildings),
## "{a-b}" standing for a run of numbers; those the game lacks are left out.
## "verge", "shoulder", "road": ELTileSet kinds (two for the land, mixed).
const ZONES := [
	{"id": "vitals", "land": [0, 1], "shoulder": 2, "road": 6,
		"sky": Color("4f7aa6"), "horizon": Color("bcc9bd"), "sun": Color("ffe7c6"),
		"low": ["GreenStone_1", "GreenStone_3"], "pickup": ["ManaNode.Green", "Bottle"],
		"verge": ["GreenBush0{1-8}", "GreenStone_{2-9}", "GreenFence0{1-4}"],
		"trees": ["GreenTree0{1-2}", "GreenTree0{1-2}_1"],
		"houses": ["GreenSettlement0{1-8}", "TraderWagon", "GnomeMerchant", "GnomeAlchemist", "HealersCitadel", "Tower01", "SourceOfLife", "WardingStoneGreen", "Runestone1Green", "SpringOfStrength"],
		"forest": ["GreenForest0{1-6}", "GreenForest0{1-4}_1"],
		"mountains": ["GreenRock0{0-5}", "rock_{1-4}", "rock_{6-7}"],
		"creatures": ["TANT", "GRTN", "BEWR", "BEWK", "GRSN", "GRFG", "MNTS", "TNSA"]},
	{"id": "synthets", "land": [4, 5], "shoulder": 3, "road": 6,
		"sky": Color("5b86b8"), "horizon": Color("d6e3ea"), "sun": Color("eef4ff"),
		"low": ["BlueStone_1", "BlueStone_2"], "pickup": ["ManaNode.Blue", "Bottle"],
		"verge": ["BlueStone_{2-6}", "BlueIce_{1-3}", "BlueFence0{1-2}", "BlueWStone_0{1-6}"],
		"trees": ["BluePine1_{1-5}", "BlueEl_{1-4}"],
		"houses": ["BlueSettlement0{1-8}", "MageWagon", "GnomeTinkerer", "Tower02", "ShrineOfSynthesis", "WardingStoneBlue", "Runestone2Blue", "ShrineMagic"],
		"forest": ["BlueIce_{4-9}", "BlueIce_10", "BluePine1_{1-5}"],
		"mountains": ["Blue_rock1_{1-7}", "Blue_rock2_{1-5}", "Blue_Hill1_{1-5}", "BlueWRock_0{1-2}"],
		"creatures": ["IRMC", "STMC", "IRMZ", "MCWU", "CTMN", "SWMN", "STAB"]},
	{"id": "kinets", "land": [12, 13], "shoulder": 14, "road": 6,
		"sky": Color("7a6f8f"), "horizon": Color("e3bf96"), "sun": Color("ffcf9a"),
		"low": ["Red_Stone_1", "Red_Stone_2"], "pickup": ["ManaNode.Red", "Bottle"],
		"verge": ["Red_Bush_{1-4}", "Red_Stone_{3-6}", "RedFence0{1-2}", "RedWStone_0{1-6}"],
		"trees": ["Red_Tree_{1-9}"],
		"houses": ["RedSettlement0{1-9}", "RedSettlement10", "TrainingCamp", "AltarOfWar", "Tower03", "WardingStoneRed", "Runestone2Red", "BeaconRed"],
		"forest": ["Red_Tree_{1-9}", "Red_Voulcan_{1-3}"],
		"mountains": ["Red_rock_{1-9}", "Red_rock_10", "RedHill_{1-2}", "Red_Voulcan_{4-6}", "RedWRock_0{1-2}"],
		"creatures": ["AVSC", "AVMK", "GROG", "HOPR", "MNHP", "SMVL", "PTRS", "OGKN"]},
	{"id": "chaots", "land": [10, 11], "shoulder": 9, "road": 3,
		"sky": Color("463f55"), "horizon": Color("948b80"), "sun": Color("e2cdb0"),
		"low": ["BlackStone_1", "BlackStone_2"], "pickup": ["ManaNode.Black", "Bottle"],
		"verge": ["blackbush_{1-7}", "BlackStone_{3-7}", "BlackCrater_{1-3}", "BlackFence0{1-4}", "BlackWStone_0{1-6}"],
		"trees": ["BlackTree_{11-14}", "BlackTree_{21-23}"],
		"houses": ["BlackSettlement0{1-7}", "AncientTomb", "Prison", "Dungeon1", "Tower04", "WardingStoneBlack", "Runestone1Black", "AltarOfChaos", "GraveTomb"],
		"forest": ["BlackTree_{11-14}", "BlackCrater_{4-5}", "Black_Voulcan_Ashes"],
		"mountains": ["BlackHill_{1-2}", "Black_Voulcan_{1-6}", "BlackWRock_0{1-2}", "rock_{1-8}"],
		"creatures": ["DRAT", "STRT", "BEHD", "BHWR", "LMWK", "LMWA", "BATT", "WKHR"]},
]
## Obstacles the same in every land, and the sizes of all.
const ARCH := ["Wall01", "Hwallentr01", "Gates_left"]
const STATUE := ["Monument01", "Monument02", "BlueEl_1", "rock_5"]
const SIZES := {"low": [0.42, 0.95], "high": [1.0, 1.05], "block": [1.5, 0.9], "pickup": [0.45, 0.4]}
## Scenery bands beside the road, nearest first: the zone list they take
## pieces from, how many, how far to the side, the heights, the widest, and
## whether they cast shadows (the far ones stand past the shadows' reach).
const BANDS := [
	{"key": "verge", "count": 44, "x": [1.95, 3.8], "height": [0.25, 0.8], "width": 1.8, "shadow": true},
	{"key": "trees", "count": 40, "x": [3.6, 9.0], "height": [1.5, 3.4], "width": 4.0, "shadow": true},
	{"key": "houses", "count": 8, "x": [5.5, 8.5], "height": [1.8, 3.0], "width": 5.0, "shadow": true},
	{"key": "forest", "count": 18, "x": [8.5, 12.0], "height": [3.0, 5.0], "width": 9.0, "shadow": false},
	{"key": "mountains", "count": 34, "x": [12.0, 20.0], "height": [7.0, 15.0], "width": 26.0, "shadow": false},
]
## Creatures of the land's race in the fields, some walking.
const WANDERERS := 10
const WANDER_X := [2.8, 9.0]
## Most figures of one creature built.
const WANDERER_COPIES := 3
const TINT := Vector3(0.8, 0.8, 0.78)
## Most kinds of piece a band takes from one land (fewer figures to build).
const KINDS_PER_BAND := 6

enum Phase { INTRO, RUN, OVER }

var active := false
var auto := true
var phase := Phase.INTRO
var phase_age := 0.0
## Seconds since the player's last arrow key (counted in player mode).
var idle := 0.0
var lane := 0
var lane_x := 0.0
var jump_age := -1.0
var duck_age := -1.0
var speed := START_SPEED
var distance := 0.0
var pickups := 0
var runs := 0
## The land the run starts in (an index of ZONES).
var start_zone := 0
## A key was pressed during the game over (the next run is the player's).
var _pressed_over := false
## Road objects: {"ahead", "lane", "kind", "art", "node", "passed", "fumble"}
## (`ahead`: world units in front of the runner; `art`: its template key).
var obstacles: Array = []
var items: Array = []
## Picked up and popping: {"node", "art", "age", "x", "y"}.
var _popping: Array = []
## Scenery and wanderer places: {"band", "ahead", "x", "pick", "tall",
## "turn", "node", "art"} (`band` -1 for a wanderer, with "walk").
var _decor: Array = []
var _next_row := 0.0
var rng := RandomNumberGenerator.new()

var viewport: SubViewport
var camera: Camera3D
var _world: Node3D
var _hero_holder: Node3D
var _hero: ELModel
var _orc: ELModel
var _orc_holder: Node3D
var _hero_factor := 1.0
var _hero_scale := 1.0
## Full animation envelopes in the holder's coordinates, including weapons.
var _hit_bounds := AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
var _fall_bounds := AABB(Vector3(-0.9, 0, -0.9), Vector3(1.8, 1, 1.8))
var _recoil_from := Vector3.ZERO
var _fall_z := 0.0
var _falling := false
var _orc_attacking := false
var _profile: ELProfile
var _ground: ShaderMaterial
## The land segment the ground's "a" tiles show (the one before its boundary).
var _ground_segment := -1
var _sky: ProceduralSkyMaterial
var _env: Environment
var _sun: DirectionalLight3D
var _sky_blend := -1.0
var _tiles: ELTileSet
var _tile_textures := {}
## Templates by key: a hidden figure, or null where the piece could not be
## built; pools of free copies by the same key; queued building jobs.
var _templates := {}
var _pools := {}
var _queue: Array = []
var _queued := {}
## Wanderer figures, free ones by creature code, and how many were built.
var _creature_pool := {}
var _creature_built := {}
## Zone lists expanded and checked against the game: "zone|key" -> names.
var _names := {}
var tree_wind := ELTreeWind.new()
var _since_render := 0.0
var render_fps := RENDER_FPS
var built := false
## How long building took (microseconds), for the check.
var build_usec := 0

func _init() -> void:
	rng.seed = 0x6bb2
	viewport = SubViewport.new()
	viewport.size = Vector2i(220, 60)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	_world = Node3D.new()
	viewport.add_child(_world)
	camera = Camera3D.new()
	camera.fov = 34.0
	camera.far = VIEW + 40.0
	_world.add_child(camera)
	camera.current = true
	restart(true)
	runs = 0

func texture() -> Texture2D:
	return viewport.get_texture()

func set_pixels(pixels: Vector2) -> void:
	var wanted := Vector2i(clampi(roundi(pixels.x), 16, 3840), clampi(roundi(pixels.y), 16, 2160))
	if viewport.size != wanted:
		viewport.size = wanted
		_since_render = INF

## Shown (true) or hidden. Showing it opens a new run in auto mode unless
## `held` (an arrow key is down as the readout opens).
func set_active(value: bool, held := false) -> void:
	if value == active: return
	active = value
	_world.process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if value:
		restart(not held)
		_since_render = INF

## An arrow key pressed while the readout is shown and may take input.
## Returns whether the runner used it.
func press(key: int) -> bool:
	if not active or key not in ARROWS: return false
	idle = 0.0
	auto = false
	if phase == Phase.OVER:
		_pressed_over = true
		return true
	match key:
		KEY_LEFT: lane = maxi(lane - 1, -1)
		KEY_RIGHT: lane = mini(lane + 1, 1)
		KEY_UP: _jump()
		KEY_DOWN: _duck()
	return true

func _jump() -> void:
	if jump_age >= 0.0: return
	duck_age = -1.0
	jump_age = 0.0
	action.emit(&"jump")

func _duck() -> void:
	# Down in the air drops the runner to the road and ducks there.
	var was_ducking := ducking()
	jump_age = -1.0
	duck_age = 0.0
	if not was_ducking: action.emit(&"duck")

func height() -> float:
	if jump_age < 0.0: return 0.0
	var t := jump_age / JUMP_TIME
	return 4.0 * JUMP_HEIGHT * t * (1.0 - t)

func ducking() -> bool:
	return duck_age >= 0.0 and duck_age < DUCK_TIME

## Whether GAME OVER is lit now (it blinks).
func over_shown() -> bool:
	return phase == Phase.OVER and fmod(phase_age, BLINK) < BLINK_ON

## The land segment (0 for the run's first land) at a run distance.
static func segment_at(at: float) -> int:
	return maxi(0, floori(at / ZONE_LENGTH))

## The land (an index of ZONES) of a segment.
func zone_of(segment: int) -> int:
	return (start_zone + segment) % ZONES.size()

## The land the runner is in.
func zone() -> int:
	return zone_of(segment_at(distance))

## A new run, in auto mode or the player's, from a land chosen at random
## (or `land`, an index of ZONES).
func restart(in_auto: bool, land := -1) -> void:
	auto = in_auto
	phase = Phase.INTRO
	phase_age = 0.0
	idle = 0.0
	lane = 0
	lane_x = 0.0
	jump_age = -1.0
	duck_age = -1.0
	speed = START_SPEED
	distance = 0.0
	pickups = 0
	_pressed_over = false
	_falling = false
	_orc_attacking = false
	_fall_z = 0.0
	runs += 1
	start_zone = land if land >= 0 else rng.randi() % ZONES.size()
	for list: Array in [obstacles, items, _popping]:
		for entry: Dictionary in list: _release(entry)
		list.clear()
	_next_row = START_SPEED * INTRO_TIME + 12.0
	_fill_road()
	if _hero != null:
		_hero.play("crun")
		_hero_holder.position = Vector3.ZERO
		_hero_holder.scale = Vector3.ONE
	if _orc != null:
		_orc.play("crun")
		_orc_holder.position = Vector3(0, 0, CHASE_GAP)
	if built:
		# The land changed: the whole roadside again.
		_queue_zone(start_zone, true)
		for slot: Dictionary in _decor:
			_undress(slot)
			_dress(slot)
		_ground_segment = -1
		_sky_blend = -1.0
	_place_camera()
	action.emit(&"restart")

## Moves the run on to `at` along the road at once (for pictures of later
## lands): the roadside is dressed for its new places.
func travel_to(at: float) -> void:
	distance = at
	if not built: return
	for slot: Dictionary in _decor:
		_undress(slot)
		_dress(slot)
	_ground_segment = -1
	_sky_blend = -1.0

func score() -> int:
	return int(distance) + pickups * 10

## Advances the game by `delta` seconds (nothing while hidden).
func step(delta: float) -> void:
	if not active: return
	# A long frame (a hitch, a slow machine) plays as a shorter one.
	delta = minf(delta, 0.1)
	tree_wind.step(delta)
	phase_age += delta
	if not auto: idle += delta
	if not auto and idle >= IDLE_RESTART and phase != Phase.OVER:
		restart(true)
		return
	match phase:
		Phase.INTRO:
			_advance(delta)
			if phase_age >= INTRO_TIME:
				phase = Phase.RUN
				phase_age = 0.0
		Phase.RUN:
			speed = minf(MAX_SPEED, speed + ACCELERATION * delta)
			if auto: _autopilot()
			_advance(delta)
			_collide()
		Phase.OVER:
			_caught(delta)
			if phase_age >= OVER_TIME:
				restart(auto or not _pressed_over)
				return
	_show(delta)

func _advance(delta: float) -> void:
	var move := speed * delta
	distance += move
	lane_x = move_toward(lane_x, lane * LANE_WIDTH, LANE_SPEED * delta)
	if jump_age >= 0.0:
		jump_age += delta
		if jump_age >= JUMP_TIME: jump_age = -1.0
	if duck_age >= 0.0:
		duck_age += delta
		if duck_age >= DUCK_TIME: duck_age = -1.0
	for list: Array in [obstacles, items]:
		for i in range(list.size() - 1, -1, -1):
			var entry: Dictionary = list[i]
			entry.was = entry.ahead
			entry.ahead -= move
			if entry.ahead < -BEHIND:
				_release(entry)
				list.remove_at(i)
	for slot: Dictionary in _decor:
		slot.ahead -= move + float(slot.get("walk", 0.0)) * delta
		if slot.ahead < -BACK:
			slot.ahead += VIEW + BACK
			_undress(slot)
			_reroll(slot)
			_dress(slot)
		elif slot.ahead > VIEW:
			slot.ahead -= VIEW + BACK
	_next_row -= move
	_fill_road()

func _collide() -> void:
	for entry: Dictionary in obstacles:
		if entry.passed: continue
		if entry.get("was", entry.ahead) < -HIT_DEPTH:
			entry.passed = true
			continue
		# Swept: an obstacle that went by within one frame still meets the runner.
		if entry.ahead > HIT_DEPTH or absf(lane_x - entry.lane * LANE_WIDTH) > HIT_SIDE * LANE_WIDTH: continue
		var clear: bool = (entry.kind == "low" and height() > LOW_CLEAR) or (entry.kind == "high" and ducking())
		if not clear:
			_lose()
			return
	for i in range(items.size() - 1, -1, -1):
		var item: Dictionary = items[i]
		if item.ahead <= HIT_DEPTH and item.get("was", item.ahead) >= -HIT_DEPTH and absf(lane_x - item.lane * LANE_WIDTH) <= HIT_SIDE * LANE_WIDTH:
			pickups += 1
			action.emit(&"pickup")
			items.remove_at(i)
			if item.get("node") != null:
				item.age = 0.0
				_popping.append(item)

func _lose() -> void:
	var lift := height()
	phase = Phase.OVER
	phase_age = 0.0
	_pressed_over = false
	jump_age = -1.0
	duck_age = -1.0
	if _hero != null:
		_hero_holder.scale = Vector3.ONE
		# The swept hit may finish beyond contact, especially on a long frame.
		# First separate the hit pose, then recoil into room for the entire fall.
		_recoil_from = Vector3(lane_x, lift, _clear_body_z(_hit_bounds, 0.0))
		_fall_z = _clear_body_z(_hit_bounds.merge(_fall_bounds), _recoil_from.z + 0.35)
		_hero_holder.position = _recoil_from
		if not _hero.play("uhit"): _hero.play("cidle")
		# Advance the caught pose with the simulation, then ground that same pose.
		_hero.set_process(false)
		_ground_hero()

## The nearest clear stopping point behind the collision. Include neighbouring
## lanes: the Gibberling's arms spread wider during the fall than while running.
func _clear_body_z(body: AABB, from: float) -> float:
	var at := from
	for attempt in obstacles.size() + 1:
		var moved := false
		for entry: Dictionary in obstacles:
			var box := _obstacle_bounds(entry)
			if lane_x + body.end.x < box.position.x or lane_x + body.position.x > box.end.x: continue
			if at + body.end.z < box.position.z - FALL_MARGIN or at + body.position.z >= box.end.z + FALL_MARGIN: continue
			at = box.end.z + FALL_MARGIN - body.position.z
			moved = true
		if not moved: break
	return at

func _obstacle_bounds(entry: Dictionary) -> AABB:
	var size: Array = SIZES.get(entry.kind, SIZES.block)
	var box := AABB(Vector3(-size[1] * 0.5, 0, -size[1] * 0.5), Vector3(size[1], size[0], size[1]))
	var template: Node3D = _templates.get(String(entry.get("art", "")))
	if template != null: box = template.get_meta("bounds", box)
	box.position += Vector3(entry.lane * LANE_WIDTH, 0, -entry.ahead)
	return box

func _caught(delta: float) -> void:
	if _hero != null:
		var t := smoothstep(0.0, 1.0, minf(phase_age / RECOIL_TIME, 1.0))
		_hero_holder.position = _recoil_from.lerp(Vector3(lane_x, 0, _fall_z), t)
		if phase_age >= RECOIL_TIME and not _falling:
			_falling = true
			if not _hero.play("udeath"): _hero.play("cidle")
		_hero._process(delta)
		_hero.set_process(false)
		_ground_hero()
	if _orc_holder != null:
		# Stay behind the fallen body; start the swing only upon reaching it.
		var stop := _fall_z + _fall_bounds.end.z + 0.95
		_orc_holder.position.z = move_toward(_orc_holder.position.z, stop, 10.0 * delta)
		_orc_holder.position.x = move_toward(_orc_holder.position.x, lane_x, LANE_SPEED * delta)
		if not _orc_attacking and phase_age >= RECOIL_TIME and absf(_orc_holder.position.z - stop) < 0.05:
			_orc_attacking = true
			if _orc != null and not _orc.play("uattack"): _orc.play("cidle")

func _ground_hero() -> void:
	var bottom := ELCombatWatch.bounds(_hero).position.y
	if bottom < 0.0: _hero_holder.position.y -= bottom

## Sample the original poses once at build time, not just the standing mesh.
func _clip_bounds(model: ELModel, clip: String) -> AABB:
	if not model.play(clip): return ELCombatWatch.bounds(model)
	var box := ELCombatWatch.bounds(model)
	for f in model.clip_frames():
		model.apply_frame(float(f))
		box = box.merge(ELCombatWatch.bounds(model))
	return model.get_parent().global_transform.affine_inverse() * box

## Keeps rows of obstacles coming up to AHEAD.
func _fill_road() -> void:
	while _next_row < AHEAD:
		_spawn_row(_next_row)
		# Room for two lane changes or a jump between rows at any speed.
		_next_row += maxf(8.0, speed * 0.9 + 4.0) + rng.randf_range(0.0, 4.0)

func _spawn_row(at: float) -> void:
	var lanes := [-1, 0, 1]
	var pattern := rng.randf()
	if pattern < 0.12:
		# The whole road: one kind to jump or duck.
		var kind: String = "low" if rng.randf() < 0.5 else "high"
		for l: int in lanes: _add_obstacle(at, l, kind)
	else:
		lanes.shuffle()
		var count := 1 if pattern < 0.55 else 2
		for i in count:
			var roll := rng.randf()
			_add_obstacle(at, lanes[i], "block" if roll < 0.4 else ("low" if roll < 0.7 else "high"))
	if rng.randf() < 0.6:
		var free := rng.randi_range(-1, 1)
		var from := at + 2.5
		for i in rng.randi_range(3, 6): _add_item(from + i * 1.3, free)

func _add_obstacle(at: float, in_lane: int, kind: String) -> void:
	var art := _road_art(kind, at)
	obstacles.append({"ahead": at, "lane": in_lane, "kind": kind, "passed": false, "fumble": rng.randf() < FUMBLE, "art": art, "node": _acquire(art)})

func _add_item(at: float, in_lane: int) -> void:
	# Not inside an obstacle.
	for entry: Dictionary in obstacles:
		if entry.lane == in_lane and absf(entry.ahead - at) < 1.0: return
	var art := _road_art("pickup", at)
	items.append({"ahead": at, "lane": in_lane, "kind": "pickup", "art": art, "node": _acquire(art)})

## The autopilot: heads for the lane with the fewest hard obstacles and the
## most pickups ahead, one lane at a time when the way across is clear, and
## jumps or ducks in time for what stands in its own lane.
func _autopilot() -> void:
	var horizon := speed * 1.2 + 3.0
	var best_lane := lane
	var best_value := -INF
	for l in [-1, 0, 1]:
		var value := _lane_value(l, horizon) + (0.5 if l == lane else 0.0) - absf(l - lane) * 0.2
		if value > best_value:
			best_value = value
			best_lane = l
	if best_lane != lane:
		var next := lane + signi(best_lane - lane)
		if _lane_clear(next, -HIT_DEPTH - 0.3, speed * 0.3 + 1.0): lane = next
	var nearest: Dictionary = {}
	for entry: Dictionary in obstacles:
		if entry.passed or entry.ahead < -HIT_DEPTH or entry.lane != lane: continue
		if nearest.is_empty() or entry.ahead < nearest.ahead: nearest = entry
	if nearest.is_empty() or nearest.fumble: return
	match String(nearest.kind):
		"low":
			if nearest.ahead <= speed * JUMP_TIME * 0.5 and jump_age < 0.0: _jump()
		"high":
			if nearest.ahead <= speed * 0.3 + 0.2 and not ducking(): _duck()

func _lane_value(l: int, horizon: float) -> float:
	var value := 0.0
	for entry: Dictionary in obstacles:
		if entry.lane != l or entry.passed or entry.ahead < -HIT_DEPTH or entry.ahead > horizon: continue
		value -= (100.0 - entry.ahead) if entry.kind == "block" else 3.0
	for item: Dictionary in items:
		if item.lane == l and item.ahead > 0.0 and item.ahead < horizon: value += 1.0
	return value

func _lane_clear(l: int, from: float, to: float) -> bool:
	for entry: Dictionary in obstacles:
		if entry.lane == l and entry.ahead > from and entry.ahead < to: return false
	return true

## Art ---------------------------------------------------------------------

## Builds the picture from `profile`'s art. The game runs without it. The
## world is set up at once; the pieces are built over the next frames.
func build(profile: ELProfile) -> bool:
	if built or profile == null: return built
	var started := Time.get_ticks_usec()
	built = true
	_profile = profile
	var environment := WorldEnvironment.new()
	_env = Environment.new()
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_curve = 0.12
	_sky.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	# Light from the sky (bluer from above) and a low sun from the side, so
	# that figures and pieces have a lit and a shaded side; ambient occlusion
	# darkens where they meet the ground.
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 1.0
	_env.ambient_light_energy = 0.42
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.ssao_enabled = true
	_env.ssao_radius = 0.8
	_env.ssao_intensity = 2.2
	_env.ssao_light_affect = 0.25
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.05
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.85
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_sky_affect = 0.0
	_env.fog_depth_begin = FOG_BEGIN
	_env.fog_depth_end = FOG_END
	_env.fog_depth_curve = 1.4
	environment.environment = _env
	_world.add_child(environment)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-34, -100, 0)
	_sun.light_energy = 1.75
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 22.0
	_sun.shadow_blur = 1.5
	_world.add_child(_sun)
	_tiles = profile.terrain_tiles
	if _tiles == null:
		_tiles = ELTileSet.new()
		if _tiles.load_file(profile.file("Resources/tileset.tsr")): profile.terrain_tiles = _tiles
		else: _tiles = null
	_make_ground()
	var creatures: Dictionary = profile.table("CombatCreatures")
	_hero_holder = Node3D.new()
	_world.add_child(_hero_holder)
	_hero = _creature(creatures.get("GBBR", {}), _hero_holder)
	_orc_holder = Node3D.new()
	_world.add_child(_orc_holder)
	_orc = _creature(creatures.get("ORGD", {}), _orc_holder)
	# Both at the runner's size: the gibberling shown 0.9 high.
	if _hero != null:
		_hero_factor = 0.9 / maxf(ELCombatWatch.bounds(_hero).size.y, 0.1)
		_hero_scale = float(creatures.GBBR.get("Scale", 1.0))
		_hero.scale = Vector3.ONE * _hero_factor
		if _orc != null: _orc.scale = Vector3.ONE * _hero_factor * float(creatures.ORGD.get("Scale", 1.0)) / _hero_scale
		_hit_bounds = _clip_bounds(_hero, "uhit")
		_fall_bounds = _clip_bounds(_hero, "udeath")
	# Places for the scenery and the wanderers, spread along the road.
	for b in BANDS.size():
		var band: Dictionary = BANDS[b]
		for i in int(band.count):
			var slot := {"band": b, "ahead": (float(i) + rng.randf()) * (VIEW + BACK) / float(band.count) - BACK, "side": -1.0 if i % 2 == 0 else 1.0, "node": null, "art": ""}
			_reroll(slot)
			_decor.append(slot)
	for i in WANDERERS:
		var slot := {"band": -1, "ahead": (float(i) + rng.randf()) * (VIEW + BACK) / WANDERERS - BACK, "side": -1.0 if i % 2 == 0 else 1.0, "node": null, "art": ""}
		_reroll(slot)
		_decor.append(slot)
	# The run's land first, then the others, so that later lands are ready.
	_queue_zone(start_zone, true)
	for z in ZONES.size(): _queue_zone((start_zone + z) % ZONES.size(), false)
	for slot: Dictionary in _decor: _dress(slot)
	for list: Array in [obstacles, items]:
		for entry: Dictionary in list:
			entry.art = _road_art(entry.kind, entry.ahead)
			entry.node = _acquire(entry.art)
	build_usec += Time.get_ticks_usec() - started
	restart(auto)
	return true

## Whether pieces are still waiting to be built.
func building() -> bool:
	return not _queue.is_empty()

## Builds queued pieces for up to BUILD_BUDGET microseconds (all of them
## with `all`). Returns whether any are left.
func build_some(all := false) -> bool:
	var started := Time.get_ticks_usec()
	while not _queue.is_empty() and (all or Time.get_ticks_usec() - started < BUILD_BUDGET):
		var job: Dictionary = _queue.pop_front()
		if job.has("code"):
			var holder := Node3D.new()
			_world.add_child(holder)
			var model := _creature(_profile.table("CombatCreatures").get(job.code, {}), holder)
			_creature_built[job.code] = int(_creature_built.get(job.code, 0)) + 1
			if model == null:
				holder.queue_free()
				continue
			model.scale = Vector3.ONE * _hero_factor * float(_profile.table("CombatCreatures")[job.code].get("Scale", 1.0)) / _hero_scale
			var box := _clip_bounds(model, "cwalk")
			box = box.merge(_clip_bounds(model, "cidle"))
			holder.set_meta("bounds", box)
			holder.visible = false
			_creature_pool.get_or_add(job.code, []).append(holder)
		else:
			_templates[job.key] = _prop(job.name, job.height, job.width)
			if _templates[job.key] != null and not job.get("shadow", true): _shadows_off(_templates[job.key])
	build_usec += Time.get_ticks_usec() - started
	return not _queue.is_empty()

func _queue_prop(key: String, name: String, tall: float, wide: float, shadow := true, first := false) -> void:
	if _queued.has(key):
		# Already waiting: to the front when it is wanted first.
		if first and not _templates.has(key):
			for i in _queue.size():
				if _queue[i].get("key", "") == key:
					_queue.push_front(_queue.pop_at(i))
					break
		return
	_queued[key] = true
	var job := {"key": key, "name": name, "height": tall, "width": wide, "shadow": shadow}
	if first: _queue.push_front(job)
	else: _queue.append(job)

## Queues every piece of a land: its road pieces first, then its scenery.
func _queue_zone(z: int, first: bool) -> void:
	var jobs: Array = []
	for kind: String in ["low", "high", "block", "pickup"]:
		for name: String in _zone_names(z, kind):
			jobs.append(["o|" + kind + "|" + name, name, SIZES[kind][0], SIZES[kind][1], true])
	for b in BANDS.size():
		var band: Dictionary = BANDS[b]
		for name: String in _zone_names(z, band.key):
			jobs.append(["s|%d|%s" % [b, name], name, band.height[1], band.width, band.shadow])
	if first: jobs.reverse()
	for job: Array in jobs: _queue_prop(job[0], job[1], job[2], job[3], job[4], first)

## A land's pieces of one kind that the game has.
func _zone_names(z: int, key: String) -> Array:
	var cache_key := "%d|%s" % [z, key]
	if _names.has(cache_key): return _names[cache_key]
	var wanted: Array
	match key:
		"high": wanted = ARCH
		"block": wanted = STATUE
		_: wanted = expand(ZONES[z].get(key, []))
	var found: Array = []
	for name: String in wanted:
		if key == "creatures":
			if _profile != null and _profile.table("CombatCreatures").has(name): found.append(name)
		elif _profile != null and not _row(_profile, name).is_empty():
			found.append(name)
			# One arch and one statue for every land.
			if key in ["high", "block"]: break
	if key in ["verge", "trees", "houses", "forest", "mountains"] and found.size() > KINDS_PER_BAND:
		# An even spread of the list, so that each sort of piece keeps a place.
		var spread: Array = []
		for i in KINDS_PER_BAND: spread.append(found[i * found.size() / KINDS_PER_BAND])
		found = spread
	_names[cache_key] = found
	return found

## Expands "{a-b}" runs of numbers in piece names.
static func expand(names: Array) -> Array:
	var out: Array = []
	for name: String in names:
		var open := name.find("{")
		if open < 0:
			out.append(name)
			continue
		var close := name.find("}", open)
		var span := name.substr(open + 1, close - open - 1).split("-")
		for n in range(int(span[0]), int(span[1]) + 1):
			out.append(name.substr(0, open) + str(n) + name.substr(close + 1))
	return out

## The template key for a road object of `kind` `at` ahead ("" without art).
func _road_art(kind: String, at: float) -> String:
	if not built: return ""
	var names := _zone_names(zone_of(segment_at(distance + at)), kind)
	if names.is_empty(): return ""
	return "o|" + kind + "|" + String(names[rng.randi() % names.size()])

func _shadows_off(node: Node) -> void:
	for child in node.find_children("*", "GeometryInstance3D", true, false):
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _make_ground() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	var noise_texture := NoiseTexture2D.new()
	noise_texture.width = 256
	noise_texture.height = 256
	noise_texture.seamless = true
	noise_texture.generate_mipmaps = true
	noise_texture.noise = noise
	_ground = ShaderMaterial.new()
	_ground.shader = preload("res://src/render/lane_runner_ground.gdshader")
	_ground.set_shader_parameter("noise", noise_texture)
	_ground.set_shader_parameter("road_half", 1.5 * LANE_WIDTH)
	_ground.set_shader_parameter("tint", TINT)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(160.0, VIEW + BACK + 60.0)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _ground
	instance.position = Vector3(0, 0, -(VIEW - BACK) * 0.5)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(instance)

## A terrain tile kind as a texture (its inner square, see ELTileSet.BORDER).
func _tile_texture(kind: int) -> Texture2D:
	if _tile_textures.has(kind): return _tile_textures[kind]
	var texture: Texture2D = null
	if _tiles != null:
		var plan := _tiles.plan([kind, kind, kind, kind])
		var image: Image = _tiles.compose(plan) if not plan.is_empty() else null
		if image != null:
			var inner := image.get_width() - 2 * ELTileSet.BORDER
			image = image.get_region(Rect2i(ELTileSet.BORDER, ELTileSet.BORDER, inner, inner))
			image.generate_mipmaps()
			texture = ImageTexture.create_from_image(image)
	if texture == null:
		var image := Image.create(4, 4, true, Image.FORMAT_RGB8)
		image.fill(Color("6a6050"))
		texture = ImageTexture.create_from_image(image)
	_tile_textures[kind] = texture
	return texture

func _ground_zone(prefix: String, z: int) -> void:
	var land: Dictionary = ZONES[z]
	_ground.set_shader_parameter("road_" + prefix, _tile_texture(int(land.road)))
	_ground.set_shader_parameter("shoulder_" + prefix, _tile_texture(int(land.shoulder)))
	_ground.set_shader_parameter("land_%s1" % prefix, _tile_texture(int(land.land[0])))
	_ground.set_shader_parameter("land_%s2" % prefix, _tile_texture(int(land.land[1])))

## The ground's two lands and their boundary, and the sky turning towards
## the next land as the runner nears it.
func _show_land() -> void:
	# The "a" land stays until its boundary is past the haze behind.
	var segment := segment_at(maxf(0.0, distance - BACK - 15.0))
	if segment != _ground_segment:
		_ground_segment = segment
		_ground_zone("a", zone_of(segment))
		_ground_zone("b", zone_of(segment + 1))
		_ground.set_shader_parameter("boundary", -(segment + 1) * ZONE_LENGTH)
	_ground.set_shader_parameter("travel", distance)
	var here := segment_at(distance)
	var next_at := (here + 1) * ZONE_LENGTH
	var t := clampf((distance - (next_at - 45.0)) / 45.0, 0.0, 1.0)
	var blend := float(here) + snappedf(t, 0.02)
	if blend == _sky_blend: return
	_sky_blend = blend
	var from: Dictionary = ZONES[zone_of(here)]
	var to: Dictionary = ZONES[zone_of(here + 1)]
	var horizon: Color = from.horizon.lerp(to.horizon, t)
	_sky.sky_top_color = from.sky.lerp(to.sky, t)
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = horizon
	_env.fog_light_color = horizon
	_sun.light_color = from.sun.lerp(to.sun, t)

func _creature(original: Dictionary, holder: Node3D) -> ELModel:
	if original.is_empty(): return null
	var model := ELModel.new()
	holder.add_child(model)
	var second := "Creatures/" + str(original.SecTexture) if original.has("SecTexture") else ""
	if not model.build(_profile, str(original.Model), "Creatures/" + str(original.Texture), second):
		model.queue_free()
		return null
	model.idle_specials = false
	# The models face +Z; the road runs to -Z.
	model.rotation.y = PI
	return model

static func _row(profile: ELProfile, name: String) -> Dictionary:
	for table: String in ["TerrObj", "AdditionalBuildings", "ManaNodes"]:
		var row: Dictionary = profile.table(table).get(name, {})
		if not row.is_empty(): return row
	return {}

## A map piece shown `tall` high and no wider than `wide`, standing on the
## holder's origin, its animation stopped; hidden (a template).
func _prop(name: String, tall: float, wide: float) -> Node3D:
	var row := _row(_profile, name)
	if row.is_empty(): return null
	var holder := Node3D.new()
	_world.add_child(holder)
	var model := ELModel.new()
	holder.add_child(model)
	var anim := ELAdventureArt.animated_texture(row)
	var skin := "TerrainObjects/" + str(row.get("TextureName", row.get("Texture", "")))
	if not model.build(_profile, str(row.get("Model", "")), skin, "", "TerrainObjects/" + anim if not anim.is_empty() else ""):
		holder.queue_free()
		return null
	model.set_process(false)
	model.playing = false
	if ELTreeWind.accepts(row): tree_wind.dress(model)
	# Copies below contain plain meshes. Use their full mesh extents, including
	# morph bounds (some first-game ice pieces exceed their current posed bounds).
	var box := ELCombatWatch.bounds(holder)
	var factor := minf(tall / maxf(box.size.y, 0.01), wide / maxf(maxf(box.size.x, box.size.z), 0.01))
	model.scale = Vector3.ONE * factor
	var centre := box.get_center()
	model.position = Vector3(-centre.x, -box.position.y, -centre.z) * factor
	holder.set_meta("bounds", model.transform * box)
	holder.visible = false
	return holder

## A still copy of a template: its visible meshes, sharing their data.
func _copy(template: Node3D) -> Node3D:
	var copy := Node3D.new()
	copy.set_meta("bounds", template.get_meta("bounds"))
	_world.add_child(copy)
	var pending: Array = template.get_children()
	var inverse := template.global_transform.affine_inverse()
	while not pending.is_empty():
		var part: Node = pending.pop_back()
		if part is Node3D and not part.visible: continue
		pending.append_array(part.get_children())
		if part is not MeshInstance3D or part.mesh == null: continue
		var mesh := MeshInstance3D.new()
		mesh.mesh = part.mesh
		mesh.material_override = part.material_override
		for surface in part.get_surface_override_material_count():
			mesh.set_surface_override_material(surface, part.get_surface_override_material(surface))
		mesh.cast_shadow = part.cast_shadow
		mesh.extra_cull_margin = part.extra_cull_margin
		mesh.transform = inverse * part.global_transform
		copy.add_child(mesh)
	copy.visible = false
	return copy

## A copy for a template key: from its pool, or new; null while the
## template is not built yet.
func _acquire(art: String) -> Node3D:
	if art.is_empty() or not _templates.has(art) or _templates[art] == null: return null
	var pool: Array = _pools.get(art, [])
	if not pool.is_empty(): return pool.pop_back()
	return _copy(_templates[art])

func _release(entry: Dictionary) -> void:
	var node: Node3D = entry.get("node")
	entry.node = null
	if node == null or not is_instance_valid(node): return
	node.visible = false
	node.scale = Vector3.ONE
	_pools.get_or_add(String(entry.get("art", "")), []).append(node)

## A new look for a scenery or wanderer place.
func _reroll(slot: Dictionary) -> void:
	slot.pick = rng.randi()
	slot.turn = rng.randf() * TAU
	if int(slot.band) < 0:
		slot.x = float(slot.side) * rng.randf_range(WANDER_X[0], WANDER_X[1])
		slot.base_x = slot.x
		slot.walk = 0.0 if rng.randf() < 0.5 else rng.randf_range(0.5, 1.1) * (1.0 if rng.randf() < 0.5 else -1.0)
		return
	var band: Dictionary = BANDS[slot.band]
	slot.x = float(slot.side) * rng.randf_range(band.x[0], band.x[1])
	slot.base_x = slot.x
	slot.tall = rng.randf_range(band.height[0], band.height[1]) / float(band.height[1])

## Gives a place the piece of the land where it stands, when built.
func _dress(slot: Dictionary) -> void:
	if not built or slot.node != null: return
	# A ragged edge between lands.
	var z := zone_of(segment_at(distance + float(slot.ahead) + float(slot.pick % 23) - 11.0))
	if int(slot.band) < 0:
		var codes := _zone_names(z, "creatures")
		if codes.is_empty(): return
		var code: String = codes[slot.pick % codes.size()]
		var pool: Array = _creature_pool.get(code, [])
		if pool.is_empty():
			if int(_creature_built.get(code, 0)) + _queued_creatures(code) < WANDERER_COPIES: _queue.append({"code": code})
			return
		var holder: Node3D = pool.pop_back()
		slot.node = holder
		slot.art = "c|" + code
		var model: ELModel = holder.get_child(0)
		var walking := float(slot.walk) != 0.0 and model.play("cwalk")
		if not walking:
			model.play("cidle")
			slot.walk = 0.0
		# Walking along the road (the figure inside faces -Z; +Z is towards
		# the runner) or standing turned.
		holder.rotation.y = (PI if float(slot.walk) > 0.0 else 0.0) if walking else float(slot.turn)
		_keep_off_road(slot)
		holder.visible = true
		return
	var band: Dictionary = BANDS[slot.band]
	var names := _zone_names(z, band.key)
	if names.is_empty(): return
	var art := "s|%d|%s" % [slot.band, names[slot.pick % names.size()]]
	if not _templates.has(art):
		_queue_prop(art, names[slot.pick % names.size()], band.height[1], band.width, band.shadow)
		return
	var node := _acquire(art)
	if node == null: return
	slot.node = node
	slot.art = art
	node.scale = Vector3.ONE * float(slot.tall)
	node.rotation.y = float(slot.turn)
	_keep_off_road(slot)
	node.visible = true

func _keep_off_road(slot: Dictionary) -> void:
	var node: Node3D = slot.node
	var box: AABB = Transform3D(node.basis, Vector3.ZERO) * AABB(node.get_meta("bounds"))
	var inward := -box.position.x if float(slot.side) > 0.0 else box.end.x
	slot.x = float(slot.side) * maxf(absf(float(slot.get("base_x", slot.x))), SCENERY_EDGE + inward)

func _queued_creatures(code: String) -> int:
	var count := 0
	for job: Dictionary in _queue:
		if job.get("code", "") == code: count += 1
	return count

func _undress(slot: Dictionary) -> void:
	var node: Node3D = slot.get("node")
	slot.node = null
	if node == null: return
	node.visible = false
	var art := String(slot.art)
	if art.begins_with("c|"):
		_creature_pool.get_or_add(art.substr(2), []).append(node)
	else:
		node.scale = Vector3.ONE
		_pools.get_or_add(art, []).append(node)

func _show(delta: float) -> void:
	_place_camera()
	if not built: return
	if not _queue.is_empty(): build_some()
	var lift := height()
	if _hero_holder != null and phase != Phase.OVER:
		_hero_holder.position = Vector3(lane_x, lift, 0)
		_hero_holder.scale = Vector3(1.0, 0.55, 1.0) if ducking() else Vector3.ONE
	if _orc_holder != null and phase != Phase.OVER:
		_orc_holder.position.x = lerpf(_orc_holder.position.x, lane_x, 1.0 - exp(-3.0 * delta))
		var back := CHASE_GAP if phase == Phase.INTRO else lerpf(CHASE_GAP, CHASE_BACK, clampf(phase_age / 1.0, 0.0, 1.0))
		_orc_holder.position.z = back + sin(distance * 0.35) * 0.15
	for entry: Dictionary in obstacles: _place(entry, 0.0)
	var spin := fmod(distance * 0.4, TAU)
	for item: Dictionary in items:
		_place(item, 0.25 + sin(distance * 0.8 + item.ahead) * 0.06)
		if item.node != null: item.node.rotation.y = spin
	for i in range(_popping.size() - 1, -1, -1):
		var pop: Dictionary = _popping[i]
		pop.age += delta
		var t: float = pop.age / POP_TIME
		if t >= 1.0:
			_release(pop)
			_popping.remove_at(i)
			continue
		pop.node.position = Vector3(lane_x, 0.35 + t * 0.9, 0.0)
		pop.node.scale = Vector3.ONE * (1.0 + t * 1.4)
		pop.node.rotation.y += delta * 18.0
	var dressing := 0
	for slot: Dictionary in _decor:
		if slot.node == null:
			# Waiting for its piece: a few tries a frame.
			if dressing < 6:
				dressing += 1
				_dress(slot)
			if slot.node == null: continue
		slot.node.position = Vector3(slot.x, 0, -float(slot.ahead))
	_show_land()
	_since_render += delta
	if _since_render >= 1.0 / render_fps - 0.0005:
		_since_render = 0.0
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _place(entry: Dictionary, lift: float) -> void:
	if entry.get("node") == null:
		entry.node = _acquire(String(entry.get("art", "")))
	var node: Node3D = entry.node
	if node == null: return
	node.position = Vector3(entry.lane * LANE_WIDTH, lift, -entry.ahead)
	node.visible = entry.ahead < AHEAD

## The camera behind and above the runner; at a run's start it swings round
## from in front of it.
func _place_camera() -> void:
	var rest := Vector3(lane_x * 0.6, 1.45, 2.4)
	var rest_aim := Vector3(lane_x * 0.8, 0.4, -3.5)
	var from := rest
	var aim := rest_aim
	if phase == Phase.INTRO:
		var t := smoothstep(0.0, 1.0, clampf(phase_age / INTRO_TIME, 0.0, 1.0))
		var angle := lerpf(0.0, PI, t)
		# Round the runner at a steady distance, clear of its head.
		var front := Vector3(sin(angle) * 2.0, lerpf(0.75, 1.45, t), -cos(angle) * 2.4)
		from = front
		aim = Vector3(0, 0.55, CHASE_GAP * 0.45).lerp(rest_aim, t)
	elif phase == Phase.OVER:
		var t := smoothstep(0.0, 1.0, clampf(phase_age / 0.6, 0.0, 1.0))
		# Look across the runner from inside the cleared road corridor. An orbit
		# outside the right lane could put the camera inside a roadside mountain.
		var side := -1.0 if lane_x > 0.0 else 1.0
		from = rest.lerp(Vector3(side * (SCENERY_EDGE - 0.4), 1.6, _fall_z + 3.4), t)
		aim = rest_aim.lerp(Vector3(lane_x, 0.5, _fall_z + 0.4), t)
	camera.transform = Transform3D(Basis.looking_at(aim - from, Vector3.UP), from)
