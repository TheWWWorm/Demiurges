class_name ELThronesView
extends ELAutochessBoardView
## Four Thrones as it looks: the island drawn as an adventure map, the map's
## own castles and creature shops on it, and the war's creatures walking its
## roads with the clips, sounds and effects of Autochess. The war moves in
## steps of a quarter second; the picture runs one step behind and fills in the
## way between, so that everything moves and strikes when it should.

const R := preload("res://src/autochess/thrones_rules.gd")
## Figures against the map: a little larger than in a duel, to read from above.
const CREATURE := 1.3
const HERO := 1.5
## Corpses lie this long, then sink.
const LIE := 3.5
const SINK := 1.4
## Each side wears the colour of its race.
const TINTS := {"Red": Color("ee6a4c"), "Blue": Color("58a8f2"), "Green": Color("6fd064"), "Black": Color("b184f0"), "White": Color("f1ead8")}
const CASTLE_SCALE := 1.0
const TOWER_SCALE := 1.0
## Outposts: the map's own mine, guard tower and portal. While the Pale hold a
## watchtower it is an old ruin.
const OUTPOSTS := {"mine": ["mines", "Mine.Ruby.Green", 1.2], "watch": ["forts", "Fortress", 1.0], "lair": ["additional_buildings", "WhiteLordPortalActive", 1.2]}
## Barracks are a large house of the race, and how large; towers the map's guard
## towers, which the original draws in three levels.
const HOUSES := {"Red": ["RedSettlement07", 2.2], "Blue": ["BlueSettlement06", 1.75], "Green": ["GreenSettlement06", 1.35], "Black": ["BlackSettlement05", 1.75]}
const NODES := {"Red": "PowerNodeRed", "Blue": "PowerNodeBlue", "Green": "PowerNodeGreen", "Black": "PowerNodeBlack"}
## The blow of each race's heroes: what flies, and what it does on landing.
const SPELLS := {"Red": ["Fireball", "RedDamage"], "Blue": ["", "BlueDamage"], "Green": ["HuntersArrow", "GreenDamage"], "Black": ["", "BlackDamage"]}
## Abilities that flash in a duel. Here dozens go off at once, so they only
## show where they land, in the colour of their side.
const QUIET := ["bolt", "storm"]
## The middle of the field holds a fountain; whoever crosses goes round it.
const FOUNTAIN := 2.6
const FOUNTAIN_REACH := 20.0
## Flyers pass over walkers, so they are drawn this much higher.
const ALOFT := 1.3

var war: ELThronesWar
var me := 0
var land := ELThronesLand.new()
var scene: ELAdventureScene
## Fighter id -> Rider.
var riders := {}
## How near the camera is, for what is worth showing; set by the screen.
var near := 60.0
## The fighter whose card is open (-1: none); set by the screen.
var watched := -1
var _was := {}
var _now := {}
var _seen_time := -1.0
var _queue: Array[Dictionary] = []
var _wanted: Array[int] = []
var _corpses := {}
var _born := {}
var _levels := {}
var _ruins := {}
## Every building that stands, by its number.
var _standing := {}
var _damage := {}
var _rings: MultiMeshInstance3D
var _heart_ring: MeshInstance3D
## Lies under the chosen building; its id, -1 for none.
var chosen := -1
var _choice: MeshInstance3D
var _smoke_material: StandardMaterial3D
var _art: ELAdventureArt

## ------------------------------------------------------------------ building

func build_war(data: ELProfile, source: ELThronesWar, player: int, seed_value: int, values: Dictionary) -> bool:
	profile = data
	war = source
	me = player
	settings = values
	war.keep_events = true
	battle = war.battle
	var map := land.build(profile, seed_value, war.players.map(func(p: ELThronesWar.Player) -> String: return p.color), me)
	scene = ELAdventureScene.new()
	add_child(scene)
	var built := scene.build(map)
	_calm_rocks(map)
	_art = ELAdventureArt.new(map)
	effects = ELCombatEffects.new()
	add_child(effects)
	effects.build(profile)
	effects.set_scene(scene.sun, scene.environment)
	audio = ELThronesAudio.new()
	add_child(audio)
	var color := war.players[me].color
	var ambient: Dictionary = profile.table("CombatSceneDB").get({"Red": "Red.001", "Blue": "Blue.001", "Green": "Green.001", "Black": "SynthetsCity.001"}[color], {})
	var songs: Array = ["ad_%s01" % color]
	for other: String in R.COLORS:
		if other != color: songs.append("ad_%s01" % other)
	audio.build(profile, {"Ambient": ambient.get("Ambient", ""), "Music": songs, "TerrainType": "Grass"}, settings)
	audio.set_process(true)
	_build_fire()
	fire.queue_free()
	_build_smoke()
	_build_rings()
	_furnish()
	_lay_ruins()
	apply_settings(settings)
	return built

static func tint_of(source: ELThronesWar, team: int) -> Color:
	return TINTS[source.players[team].color] if team >= 0 and team < source.players.size() else TINTS["White"]

func tint(team: int) -> Color:
	return tint_of(war, team)

func apply_settings(values: Dictionary) -> void:
	settings = values
	ELEffectLook.use(settings)
	if scene == null: return
	scene.set_blob_shadows(bool(settings.get("shadows", true)))
	scene.set_animate_objects(bool(settings.get("animated_objects", true)))
	if scene.sun != null: scene.sun.shadow_blur = 2.0 if settings.get("soft_shadows", false) else 1.0
	ELEffectLook.sync(scene.environment, effects)
	if is_instance_valid(audio): audio.apply_volumes(settings)

## The sun's shadows reach as far as the camera sees from this height. In steps,
## so that they do not swim while the camera moves.
func cast_shadows(height: float) -> void:
	if scene == null or scene.sun == null: return
	var reach := ceilf(height * 2.1 / 20.0) * 20.0
	if scene.sun.directional_shadow_max_distance == reach: return
	scene.sun.directional_shadow_max_distance = reach
	scene.sun.directional_shadow_split_1 = 0.52
	scene.sun.directional_shadow_fade_start = 1.0

func _yaw(facing: float) -> float:
	return super(facing - land.quarter * PI * 0.5)

## A place of the field in the world.
func world(point: Vector2) -> Vector3:
	var p := land.turned(point)
	var far := p.length()
	if far < FOUNTAIN_REACH: p = (p / far if far > 0.01 else Vector2.RIGHT) * lerpf(FOUNTAIN, FOUNTAIN_REACH, far / FOUNTAIN_REACH)
	var at := ELThronesLand.to_world(p.x, p.y)
	return Vector3(at.x, land.height(p.x, p.y), at.y)

## What lies under a point of the screen, as a place of the picture.
func ground_point(camera: Camera3D, at: Vector2) -> Vector2:
	var origin := camera.project_ray_origin(at)
	var direction := camera.project_ray_normal(at)
	if direction.y > -0.001: return Vector2.INF
	var t := -origin.y / direction.y
	for step in 5:
		var p := ELThronesLand.to_field(origin + direction * t)
		t = (land.height(p.x, p.y) - origin.y) / direction.y
	return ELThronesLand.to_field(origin + direction * t)

static func _soft(size: int, hole := 0.0) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var far := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
			var alpha := pow(clampf(1.0 - far, 0.0, 1.0), 1.5) if hole <= 0.0 else clampf(smoothstep(hole - 0.16, hole, far) * (1.0 - smoothstep(0.9, 1.0, far)) + 0.22 * (1.0 - smoothstep(0.8, 1.0, far)), 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _flat(texture: Texture2D, add := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.disable_fog = true
	if add: material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return material

func _build_smoke() -> void:
	_smoke_material = _flat(_soft(64))
	_smoke_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_smoke_material.billboard_keep_scale = true

func _build_rings() -> void:
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2.ONE * 2.0
	quad.material = _flat(_soft(128, 0.78))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = quad
	many.instance_count = 480
	many.visible_instance_count = 0
	_rings = MultiMeshInstance3D.new()
	_rings.multimesh = many
	_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The whole island: its instances move without telling the renderer.
	_rings.custom_aabb = AABB(Vector3(0, -5, -ELThronesLand.CELLS * ELThronesLand.CELL), Vector3(1, 0, 1) * ELThronesLand.CELLS * ELThronesLand.CELL + Vector3(0, 30, 0))
	add_child(_rings)
	_heart_ring = MeshInstance3D.new()
	var wide := QuadMesh.new()
	wide.orientation = PlaneMesh.FACE_Y
	wide.size = Vector2.ONE * R.HEART_RADIUS * 2.1
	wide.material = _flat(_soft(256, 0.94), true)
	_heart_ring.mesh = wide
	_heart_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var middle := ELThronesLand.to_world(0, 0)
	_heart_ring.position = Vector3(middle.x, land.height(0, 0) + 0.1, middle.y)
	add_child(_heart_ring)
	_choice = MeshInstance3D.new()
	var ring := QuadMesh.new()
	ring.orientation = PlaneMesh.FACE_Y
	ring.size = Vector2.ONE * 2.0
	ring.material = _flat(_soft(256, 0.95), true)
	_choice.mesh = ring
	_choice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_choice.hide()
	add_child(_choice)

## Things that stand on the field but are no part of the war: the fountain in
## the middle and a source of the race's power on each side of its castle.
## The mountains of the map carry a lemon green turf made for its open meadows.
## Under a dark forest it glares, so here it is the green of the woods' floor.
func _calm_rocks(map: ELAdventureMap) -> void:
	var calm := {}
	for object: Dictionary in map.objects:
		var name := String(object.get("name", ""))
		if name not in ELThronesLand.HIGH and name not in ELThronesLand.SHORE and name not in ELThronesLand.REEDS: continue
		for entry: Dictionary in scene._instances.get(int(object.permanent_id) - 1, []):
			# Scenery stands in the wind's own material, which belongs to this scene.
			var material := (entry.node as MultiMeshInstance3D).material_override as ShaderMaterial
			if material == null or calm.has(material): continue
			calm[material] = true
			var texture := material.get_shader_parameter("albedo_texture") as Texture2D
			if texture == null: continue
			if not calm.has(texture):
				var image := texture.get_image()
				if image.is_compressed(): image.decompress()
				image.adjust_bcs(0.86, 1.0, 0.68)
				calm[texture] = ImageTexture.create_from_image(image)
			material.set_shader_parameter("albedo_texture", calm[texture])

func _furnish() -> void:
	var fountain := _piece("additional_buildings", "SourceOfLife", "", 1.25)
	var middle := ELThronesLand.to_world(0, 0)
	fountain.position = Vector3(middle.x, land.height(0, 0), middle.y)
	for player in R.SIDES:
		var color := war.players[player].color
		for side: float in [-1.0, 1.0]:
			var node := _piece("additional_buildings", NODES[color], color, 1.0)
			var out: Array = R._at(player, 88.0, (player + 1) % R.SIDES, 10.5 * side)
			node.position = world(Vector2(out[0], out[1]))

## A building of the adventure map as a figure of its own.
func _piece(group: String, name: String, color: String, size: float, level := 0) -> ELModel:
	var children := [{"tag": "color", "text": color, "attrs": {}, "children": []}, {"tag": "level", "text": str(level), "attrs": {}, "children": []}]
	var definition := _art.resolve({"group": group, "owner": 0, "x": 0, "y": 0, "rotation": 0, "permanent_id": 1, "id": -1, "name": name,
		"node": {"tag": "object", "attrs": {}, "text": "", "children": children}})
	var model := ELModel.new()
	add_child(model)
	if definition.is_empty() or not scene._build_model(model, definition): push_warning("Four Thrones: no " + name)
	model.scale = Vector3.ONE * size
	model.idle_specials = false
	if model.has_clip("cidle"): model.play("cidle")
	model.watch_screen()
	model.skip_hidden_pose = true
	return model

func _make_model(code: String) -> ELModel:
	var model := super(code)
	model.scale *= CREATURE
	model.idle_specials = false
	model.skip_hidden_pose = true
	model.watch_screen()
	return model

func _ensure(u: ELAutochessBattle.Fighter) -> ELModel:
	if models.has(u.id): return models[u.id]
	if u.building: return _ensure_building(u)
	if R.HEROES.has(u.code):
		var rider := Rider.new()
		riders[u.id] = rider
		rider.build(self, u)
		models[u.id] = rider.foot
		return rider.foot
	var model := _make_model(u.code)
	models[u.id] = model
	model.set_meta("fighter", u.id)
	model.position = world(u.pos)
	model.rotation.y = _yaw(u.facing)
	model.set_meta("size", model.scale.x)
	_born[u.id] = 0.0
	if model.has_clip("cidle"): model.play("cidle")
	return model

## ------------------------------------------------------------------ buildings

func _place_of(u: ELAutochessBattle.Fighter) -> Vector2i:
	return Vector2i(roundi(u.x), roundi(u.y))

func _building(code: String, team: int, barracks: int) -> ELModel:
	if OUTPOSTS.has(code):
		if code == "watch" and team >= R.SIDES: return _piece("terrain_objects", "Tower01", "", 0.62)
		var side := war.players[team].color if team < R.SIDES else "Green"
		return _piece(OUTPOSTS[code][0], OUTPOSTS[code][1], side, OUTPOSTS[code][2])
	var color := war.players[team].color
	match code:
		"castle": return _piece("buildings", "MainTower", color, CASTLE_SCALE)
		"tower":
			var level := war.players[team].houses[barracks].tower_level if barracks < war.players[team].houses.size() else 0
			return _piece("forts", "Fortress", color, TOWER_SCALE, level)
	return _piece("terrain_objects", String(HOUSES[color][0]), color, float(HOUSES[color][1]))

## Castles and barracks look down their roads, to the middle of the island.
func _front(at: Vector2) -> float:
	var to := land.turned(-at)
	return atan2(to.x, to.y)

## What had fallen before this picture began, in a war that goes on.
func _lay_ruins() -> void:
	for index in R.SIDES:
		var player := war.players[index]
		if not player.alive: _lay_ruin("castle", index, 0, R.castle_point(index))
		for barracks in player.houses.size():
			if player.houses[barracks].id < 0: _lay_ruin("barracks", index, barracks, R.house_point(index, barracks))
			if player.houses[barracks].tower < 0: _lay_ruin("tower", index, barracks, R.tower_point(index, barracks))

func _lay_ruin(code: String, index: int, barracks: int, point: Array) -> void:
	var at := Vector2(float(point[0]), float(point[1]))
	var model := _building(code, index, barracks)
	model.position = world(at)
	model.position.y -= _tall(model) * (0.68 if code == "castle" else 0.72)
	if code != "tower": model.rotation.y = _front(at)
	model.rotation.z = deg_to_rad(5.0 if barracks % 2 == 0 else -5.0)
	_ruins[Vector2i(roundi(at.x), roundi(at.y))] = model

func _ensure_building(u: ELAutochessBattle.Fighter) -> ELModel:
	var which := 0
	var outpost := OUTPOSTS.has(u.code)
	for barracks in R.BARRACKS:
		if outpost: break
		if war.players[u.team].houses.size() > barracks and u.id in [war.players[u.team].houses[barracks].id, war.players[u.team].houses[barracks].tower]: which = barracks
	var model := _building(u.code, u.team, which)
	_standing[u.id] = u
	models[u.id] = model
	model.set_meta("fighter", u.id)
	model.set_meta("code", u.code)
	model.position = world(u.pos)
	if u.code not in ["tower", "watch"]: model.rotation.y = _front(u.pos)
	elif outpost: pass
	elif which < war.players[u.team].houses.size(): _levels[u.id] = war.players[u.team].houses[which].tower_level
	var place := _place_of(u)
	if _ruins.has(place):
		# It rises where the old one lies.
		var old: ELModel = _ruins[place]
		_ruins.erase(place)
		if is_instance_valid(old): old.queue_free()
		var goal := model.position
		model.position.y -= _tall(model)
		create_tween().tween_property(model, "position:y", goal.y, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		puff(goal, Color(0.72, 0.66, 0.56, 0.75), 40, 3.4, 1.8)
		if is_instance_valid(effects): effects.play("PosSorcery", {"Target": [model]})
	return model

static func _tall(model: ELModel) -> float:
	# Asked in every frame for each health bar, and a building keeps its height.
	if not model.has_meta("tall"): model.set_meta("tall", box(model).end.y)
	return model.get_meta("tall")

func _step_buildings(u: ELAutochessBattle.Fighter, model: ELModel) -> void:
	if u.code == "tower":
		for house: ELThronesWar.House in war.players[u.team].houses:
			if house.tower != u.id or int(_levels.get(u.id, 0)) == house.tower_level: continue
			_levels[u.id] = house.tower_level
			# The next level is another building; the old one goes.
			var old := model
			model = _building("tower", u.team, war.players[u.team].houses.find(house))
			model.set_meta("fighter", u.id)
			model.set_meta("code", u.code)
			model.position = old.position
			models[u.id] = model
			old.queue_free()
			model.scale = Vector3.ONE * TOWER_SCALE * 0.8
			create_tween().tween_property(model, "scale", Vector3.ONE * TOWER_SCALE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if is_instance_valid(effects): effects.play("PosSorcery", {"Target": [model]})
			if is_instance_valid(audio) and u.team == me: audio.effect("PosSorcery", model)
	var share := u.hp / maxf(1.0, u.max_hp)
	var stage := 2 if share < 0.35 else 1 if share < 0.7 else 0
	var shown: Dictionary = _damage.get(u.id, {"stage": 0, "nodes": []})
	if int(shown.stage) == stage: return
	for node: Node in shown.nodes: node.queue_free()
	shown = {"stage": stage, "nodes": []}
	if stage > 0:
		var wide := u.radius
		for n in stage + (1 if u.code == "castle" else 0):
			var turn := n * 2.4 + u.id
			var at := Vector3(cos(turn) * wide * 0.55, _tall(model) * (0.45 + 0.2 * (n % 2)), sin(turn) * wide * 0.55)
			shown.nodes.append(_column(model.position + at, wide * 0.5, false))
			if stage > 1: shown.nodes.append(_column(model.position + at * Vector3(1, 0.85, 1), wide * 0.5, true))
	_damage[u.id] = shown

## Smoke or flames that rise from a damaged building.
func _column(at: Vector3, wide: float, burning: bool) -> CPUParticles3D:
	var cloud := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (1.1 if burning else 1.5) * maxf(0.8, wide * 0.7)
	if burning: quad.size.y *= 1.5
	cloud.mesh = quad
	cloud.material_override = _flame_material if burning else _smoke_material
	cloud.amount = 14 if burning else 18
	cloud.lifetime = 0.8 if burning else 2.6
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = wide * 0.45
	cloud.direction = Vector3.UP
	cloud.spread = 12.0
	cloud.gravity = Vector3(0.25, 0.5, 0)
	cloud.initial_velocity_min = 0.5
	cloud.initial_velocity_max = 1.4
	cloud.scale_amount_min = 0.7
	cloud.scale_amount_max = 1.5
	if burning:
		cloud.color_ramp = _flame_ramp
		cloud.anim_speed_min = 1.0
		cloud.anim_speed_max = 1.0
	else:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
		ramp.colors = PackedColorArray([Color(0.16, 0.15, 0.14, 0), Color(0.2, 0.19, 0.18, 0.55), Color(0.35, 0.34, 0.33, 0)])
		cloud.color_ramp = ramp
	add_child(cloud)
	cloud.position = at
	return cloud

## One burst of dust or light.
func puff(at: Vector3, color: Color, amount: int, wide: float, seconds: float, up := 1.0) -> void:
	var cloud := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide * 0.5
	cloud.mesh = quad
	cloud.material_override = _smoke_material
	cloud.amount = amount
	cloud.lifetime = seconds
	cloud.one_shot = true
	cloud.explosiveness = 0.9
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	cloud.emission_ring_axis = Vector3.UP
	cloud.emission_ring_height = 0.1
	cloud.emission_ring_radius = wide * 0.35
	cloud.emission_ring_inner_radius = wide * 0.1
	cloud.direction = Vector3.UP
	cloud.spread = 80.0
	cloud.gravity = Vector3(0, -0.6, 0)
	cloud.initial_velocity_min = wide * 0.25 * up
	cloud.initial_velocity_max = wide * 0.7 * up
	cloud.damping_min = 1.0
	cloud.damping_max = 2.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	ramp.colors = PackedColorArray([Color(color, 0), color, Color(color, 0)])
	cloud.color_ramp = ramp
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.4))
	cloud.scale_amount_curve = grow
	add_child(cloud)
	cloud.position = at + Vector3(0, 0.15, 0)
	cloud.emitting = true
	cloud.finished.connect(cloud.queue_free)

func _collapse(u: ELAutochessBattle.Fighter, model: ELModel) -> void:
	for node: Node in _damage.get(u.id, {"nodes": []}).nodes:
		(node as CPUParticles3D).emitting = false
		get_tree().create_timer(3.0).timeout.connect(node.queue_free)
	_damage.erase(u.id)
	_standing.erase(u.id)
	models.erase(u.id)
	_ruins[_place_of(u)] = model
	var tall := _tall(model)
	var castle := u.code == "castle"
	var seconds := 2.6 if castle else 1.3
	var fall := create_tween().set_parallel()
	fall.tween_property(model, "position:y", model.position.y - tall * (0.68 if castle else 0.72), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(model, "rotation:z", deg_to_rad(5.0 if u.id % 2 == 0 else -5.0), seconds)
	var at := model.position
	for n in (4 if castle else 2):
		get_tree().create_timer(seconds * n / 4.0).timeout.connect(func() -> void: puff(at, Color(0.55, 0.5, 0.44, 0.8), 46, u.radius * 2.6, 2.4))
	if is_instance_valid(effects): effects.play("FireballExpl", {"Finish": [model], "Target": [model]})
	if is_instance_valid(audio): audio.effect("FireballExpl", model)

## ------------------------------------------------------------------ the step

func _take_step() -> void:
	if battle.time == _seen_time: return
	_seen_time = battle.time
	_was = _now
	_now = {}
	for u: ELAutochessBattle.Fighter in battle.units:
		_now[u.id] = Vector2(u.x, u.y)
		if not u.dead and not models.has(u.id) and not _wanted.has(u.id): _wanted.append(u.id)
	_queue.append_array(war.fresh)
	war.fresh.clear()

## The moment the picture shows, a step behind the war.
func shown_time() -> float:
	return battle.time - R.STEP + war._left

func _process(delta: float) -> void:
	_step_numbers(delta)
	_step_golds(delta)
	_step_blows(delta)
	if war == null: return
	_take_step()
	var built := 0
	while not _wanted.is_empty() and built < 4:
		var next := battle.unit(_wanted.pop_front())
		if next != null and not next.dead:
			_ensure(next)
			built += 1
	var clock := shown_time()
	while not _queue.is_empty() and float(_queue[0].get("time", 0.0)) <= clock: _event(_queue.pop_front())
	if _queue.is_empty():
		# A building whose fall nobody reported falls all the same.
		for id: int in _standing.keys():
			var gone: ELAutochessBattle.Fighter = _standing[id]
			if (gone.dead or battle.unit(id) == null) and models.has(id): _collapse(gone, models[id])
	var share := clampf(war._left / R.STEP, 0.0, 1.0)
	for u: ELAutochessBattle.Fighter in battle.units:
		var model: ELModel = models.get(u.id)
		if model == null: continue
		if u.building:
			if not u.dead: _step_buildings(u, model)
			continue
		if _corpses.has(u.id): continue
		var to: Vector2 = _now.get(u.id, u.pos)
		var at := world((_was.get(u.id, to) as Vector2).lerp(to, share))
		if riders.has(u.id):
			riders[u.id].step(delta, u, at)
			continue
		if u.flies: at.y += ALOFT
		model.position = at
		model.rotation.y = lerp_angle(model.rotation.y, _yaw(u.facing), minf(1.0, delta * 10.0))
		if _born.has(u.id):
			_born[u.id] += delta * 2.5
			var size := float(model.get_meta("size"))
			model.scale = Vector3.ONE * size * (1.0 if _born[u.id] >= 1.0 else ease(_born[u.id], 0.4))
			if _born[u.id] >= 1.0: _born.erase(u.id)
		if model.clip in ONE_OFF_CLIPS and model.playing: continue
		if u.moving and not war.finished:
			_set_clip(model, _move_clip(model))
			model.speed = clampf(u.speed / maxf(0.5, _natural_speed(model)), 0.6, 1.8)
		else:
			model.speed = 1.0
			_set_clip(model, "cidle")
	_step_corpses(delta)
	_step_rings(delta)

func _step_corpses(delta: float) -> void:
	for id: int in _corpses.keys():
		_corpses[id] += delta
		var model: ELModel = models.get(id)
		if model == null or not is_instance_valid(model):
			_corpses.erase(id)
			continue
		var fallen := battle.unit(id)
		if fallen != null and fallen.flies and _corpses[id] < 0.5: model.position.y -= delta * ALOFT * 2.0
		if _corpses[id] > LIE: model.position.y -= delta * 0.9
		if _corpses[id] < LIE + SINK: continue
		if riders.has(id):
			riders[id].free_all()
			riders.erase(id)
		else: model.queue_free()
		models.erase(id)
		_corpses.erase(id)

func _step_rings(delta: float) -> void:
	var many := _rings.multimesh
	var count := 0
	for u: ELAutochessBattle.Fighter in battle.units:
		if u.dead or u.building or count >= many.instance_count: continue
		var model: ELModel = models.get(u.id)
		if model == null or not (model.on_screen or riders.has(u.id)): continue
		var at: Vector3 = riders[u.id].ground() if riders.has(u.id) else model.position - Vector3(0, ALOFT if u.flies else 0.0, 0)
		var wide := u.radius * 1.05
		# Laid on the slope it stands on.
		var p := ELThronesLand.to_field(at)
		var east := (land.height(p.x + wide, p.y) - land.height(p.x - wide, p.y)) * 0.5
		var south := (land.height(p.x, p.y + wide) - land.height(p.x, p.y - wide)) * 0.5
		many.set_instance_transform(count, Transform3D(Basis(Vector3(wide, east, 0), Vector3.UP, Vector3(0, south, wide)), at + Vector3(0, 0.08, 0)))
		many.set_instance_color(count, Color(tint(u.team), 0.95 if u.team == me else 0.75))
		count += 1
	many.visible_instance_count = count
	var building := battle.unit(chosen) if chosen >= 0 else null
	_choice.visible = building != null and not building.dead
	if _choice.visible:
		_choice.position = world(building.pos) + Vector3(0, 0.16, 0)
		_choice.scale = Vector3.ONE * (building.radius * 1.55 + 0.9)
		((_choice.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color(0.45, 1.0, 0.4, 0.95) if building.team == me else Color(tint(building.team).lightened(0.2), 0.95)
	var wanted := Color(tint(war.heart), 0.55) if war.heart >= 0 else Color(1, 1, 0.9, 0.16)
	var material := (_heart_ring.mesh as QuadMesh).material as StandardMaterial3D
	material.albedo_color = material.albedo_color.lerp(wanted, minf(1.0, delta * 3.0))

## ------------------------------------------------------------------ events

## Whether something at this creature is worth a sound or an effect.
func _shown(id: int) -> bool:
	if riders.has(id): return true
	var model: ELModel = models.get(id)
	return model != null and is_instance_valid(model) and model.on_screen

func _event(e: Dictionary) -> void:
	var kind := String(e.k)
	if kind == "end": return
	if kind == "castle_storm":
		_show_storm(Vector2(e.x, e.y))
		return
	var id := int(e.u)
	if not models.has(id): return
	var model: ELModel = models[id]
	var u := battle.unit(id)
	match kind:
		"death":
			if u != null and u.building:
				_collapse(u, model)
				return
			_corpses[id] = 0.0
			_born.erase(id)
			if riders.has(id):
				riders[id].fall()
				return
			model.speed = 1.0
			if not model.play("udeath"): _corpses[id] = LIE
			if is_instance_valid(audio): audio.unit(model, "death")
			return
		"revive":
			_corpses.erase(id)
		"attack", "cast":
			if u != null and u.building:
				_shoot(u, model, int(e.get("t", -1)))
				return
			if riders.has(id):
				riders[id].cast(e)
				return
		"hit":
			if u != null and u.building:
				_blows[id] = int(_blows.get(id, 0)) + int(e.get("v", 0))
				if _shown(id) and near < 50.0 and e.get("v", 0) > 0 and randf() < 0.3: puff(model.position + Vector3(randf_range(-1, 1) * u.radius * 0.7, 1.0, u.radius * 0.8), Color(0.6, 0.55, 0.48, 0.5), 7, 1.2, 0.7)
				return
			if riders.has(id): riders[id].hurt(e)
	if _corpses.has(id): return
	if _shown(id): super(e)
	elif is_instance_valid(audio): _hear(e, model)

## A fight out of sight is still heard, from afar: only its blows.
func _hear(e: Dictionary, model: ELModel) -> void:
	if String(e.k) == "attack": audio.unit(model, "attack")

func _ability_effect(kind: String, source: ELModel, targets: Array, source_id: int) -> void:
	var u := battle.unit(source_id)
	if kind not in QUIET or u == null:
		super(kind, source, targets, source_id)
		return
	var color := war.players[u.team].color if u.team < R.SIDES else "Blue"
	var code := String(source.get_meta("code", "")) if source != null else ""
	for target: ELModel in targets:
		if _creature_effect(code, source, target): continue
		if source != null: _ball(source.position + Vector3(0, 1.2, 0), target, tint(u.team), 0.8)
		effects.play(color + "Damage", {"Target": [target]})

func _number(model: ELModel, text: String, color: Color) -> void:
	# Only for who is looked at, and for heroes near by: numbers over every
	# creature hide the fight.
	if int(model.get_meta("fighter", -1)) == watched or (near < 44.0 and riders.has(int(model.get_meta("fighter", -1)))): super(model, text, color)

## Gold for somebody who fell, over the body.
const GOLD_SECONDS := 1.7
## [place, text, age]
var golds: Array[Array] = []

func gold(id: int, amount: float) -> void:
	if roundi(amount) < 1 or not models.has(id) or not _shown(id): return
	var at := head(models[id]) + Vector3(0, 0.5, 0)
	# Two who fall on one spot do not hide each other's.
	for other in golds:
		if other[2] < 0.6 and (other[0] as Vector3).distance_to(at) < 1.6: at.y += 1.1
	golds.append([at, "+%d" % roundi(amount), 0.0])

func _step_golds(delta: float) -> void:
	for number in golds: number[2] = float(number[2]) + delta
	golds = golds.filter(func(n: Array) -> bool: return float(n[2]) < GOLD_SECONDS)

## Damage to buildings, summed up: dozens may strike one at a time.
var _blows := {}
var _blows_left := 0.0

func _step_blows(delta: float) -> void:
	_blows_left -= delta
	if _blows_left > 0.0: return
	_blows_left = 0.8
	for id: int in _blows:
		var u := battle.unit(id)
		if int(_blows[id]) > 0 and u != null and models.has(id) and _shown(id): super._number(models[id], str(_blows[id]), Color(1.0, 0.35, 0.25) if u.team == me else Color(1.0, 0.9, 0.55))
	_blows.clear()

## A tower or a castle shoots a ball of its race's colour.
func _shoot(u: ELAutochessBattle.Fighter, model: ELModel, target_id: int) -> void:
	var target: ELModel = models.get(target_id)
	if target == null: return
	if is_instance_valid(audio): audio.effect("HuntersArrow", model)
	if not (_shown(u.id) or _shown(target_id)): return
	_ball(model.position + Vector3(0, _tall(model) * (0.8 if u.code == "castle" else 0.95), 0), target, tint_of(war, u.team), 1.1 if u.code == "castle" else 0.75)

## A glowing ball that flies to somebody and bursts there.
func _ball(from: Vector3, target: ELModel, tint: Color, wide: float) -> void:
	var ball := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide
	ball.mesh = quad
	ball.material_override = _glow()
	ball.amount = 20
	ball.lifetime = 0.32
	ball.local_coords = false
	ball.gravity = Vector3.ZERO
	ball.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ball.emission_sphere_radius = 0.06
	ball.initial_velocity_max = 0.2
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([tint.lightened(0.55), Color(tint, 0.0)])
	ball.color_ramp = ramp
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0.2))
	ball.scale_amount_curve = shrink
	add_child(ball)
	ball.position = from
	var held: WeakRef = weakref(target)
	var last := [target.position + Vector3(0, 1, 0)]
	var flight := create_tween()
	flight.tween_method(func(at: float) -> void:
		var goal: ELModel = held.get_ref()
		if goal != null: last[0] = goal.position + Vector3(0, 1, 0)
		ball.position = from.lerp(last[0], at) + Vector3(0, sin(at * PI) * 1.4, 0), 0.0, 1.0, 0.38)
	flight.tween_callback(func() -> void:
		ball.emitting = false
		puff(last[0], Color(tint.lightened(0.3), 0.8), 12, 1.5, 0.45))
	flight.tween_interval(0.5)
	flight.tween_callback(ball.queue_free)

## The storm of anybody's castle.
func _show_storm(point: Vector2) -> void:
	for n in 6:
		var out := Vector2.from_angle(n * 2.4) * sqrt(n / 6.0) * float(R.STORM.radius)
		get_tree().create_timer(n * 0.08).timeout.connect(func() -> void:
			if is_inside_tree() and war != null: bolt(world(point + out)))
	puff(world(point), Color(0.75, 0.85, 1.0, 0.7), 40, float(R.STORM.radius) * 1.4, 0.9)
	(audio as ELThronesAudio).effect_at("LightningStorm", world(point))

## A stroke of lightning of the castle's storm.
func bolt(at: Vector3) -> void:
	var stroke := MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	stroke.mesh = mesh
	stroke.material_override = _glow_flat()
	stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := [Vector3(randf_range(-2.5, 2.5), 17, randf_range(-4, -1))]
	for n in 15: path.append(path[-1].lerp(Vector3.ZERO, 1.0 / (15 - n)) + (Vector3(randf_range(-0.42, 0.42), randf_range(-0.2, 0.2), randf_range(-0.25, 0.25)) if n < 14 else Vector3.ZERO))
	_stroke(mesh, path, 1.0)
	for fork in 3:
		var at_step := randi_range(4, 11)
		var aside := [path[at_step]]
		var lean := Vector3(randf_range(0.35, 0.8) * (1 if randf() < 0.5 else -1), -0.55, 0.1)
		for n in randi_range(3, 5): aside.append(aside[-1] + lean + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.2), 0))
		_stroke(mesh, aside, 0.45)
	mesh.surface_end()
	add_child(stroke)
	stroke.position = at
	puff(at, Color(0.7, 0.82, 1.0, 0.9), 10, 1.8, 0.4)
	# It flickers once before it goes.
	var fade := stroke.create_tween()
	fade.tween_property(stroke, "transparency", 0.65, 0.05)
	fade.tween_property(stroke, "transparency", 0.0, 0.04)
	fade.tween_property(stroke, "transparency", 1.0, 0.16)
	fade.tween_callback(stroke.queue_free)

## A band along the points, bright in the middle and gone at its edges.
func _stroke(mesh: ImmediateMesh, path: Array, strength: float) -> void:
	for layer: Array in [[0.55, Color(0.35, 0.5, 1.0, 0.5)], [0.13, Color(0.95, 0.97, 1.0, 1.0)]]:
		var ink := Color(layer[1], layer[1].a * strength)
		var edge := Color(layer[1], 0.0)
		for n in path.size() - 1:
			var wide := float(layer[0]) * (1.0 if strength >= 1.0 else 0.6)
			var along: Vector3 = path[n + 1] - path[n]
			var side := Vector3(along.y, -along.x, 0).normalized() * wide
			var a: Vector3 = path[n]
			var b: Vector3 = path[n + 1]
			for sign: float in [-1.0, 1.0]:
				for corner: Array in [[a, ink], [a + side * sign, edge], [b + side * sign, edge], [a, ink], [b + side * sign, edge], [b, ink]]:
					mesh.surface_set_color(corner[1])
					mesh.surface_add_vertex(corner[0])

var _bolt_material: StandardMaterial3D
func _glow_flat() -> StandardMaterial3D:
	if _bolt_material == null:
		_bolt_material = _flat(null, true)
		_bolt_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _bolt_material

var _glow_material: StandardMaterial3D
func _glow() -> StandardMaterial3D:
	if _glow_material == null:
		_glow_material = _flat(_soft(64), true)
		_glow_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_glow_material.billboard_keep_scale = true
	return _glow_material

## ------------------------------------------------------------------ overlay

func health_rows() -> Array:
	var rows := []
	for u: ELAutochessBattle.Fighter in battle.units:
		var model: ELModel = models.get(u.id)
		if u.dead or model == null or _corpses.has(u.id): continue
		var hero := riders.has(u.id)
		if not hero and not model.on_screen: continue
		var at: Vector3 = riders[u.id].head() if hero else head(model)
		if u.building: at = model.position + Vector3(0, _tall(model) + (3.5 if u.code == "castle" else 0.9), 0)
		rows.append({"at": at, "id": u.id, "hp": u.hp, "max": u.max_hp, "shield": u.shield, "rank": u.rank, "tier": u.tier, "team": u.team, "hero": hero, "building": u.building, "code": u.code})
	return rows

func pick(camera: Camera3D, at: Vector2) -> Dictionary:
	var best := {}
	var best_far := INF
	for id: int in models:
		var model: ELModel = models[id]
		if not is_instance_valid(model) or _corpses.has(id): continue
		var outline: Rect2 = riders[id].outline(camera) if riders.has(id) else screen_rect(camera, model)
		if outline.size.x < 22.0: outline = outline.grow_individual((22.0 - outline.size.x) * 0.5, 0, (22.0 - outline.size.x) * 0.5, 0)
		if not outline.has_point(at): continue
		# The smallest thing under the pointer, so a creature before a castle counts.
		var far := outline.get_area()
		if far < best_far:
			best_far = far
			best = {"fighter": id, "code": String(model.get_meta("code", "")), "model": model}
	return best

func clear() -> void:
	war = null
	battle = null


## ------------------------------------------------------------------ heroes

## A hero in two bodies: the rider on the map's mount, and the figure of the
## duels, which can cast but not walk. To fight, the hero leaps from the saddle
## beside the mount, which waits; to go on, leaps up again. Both bodies have
## the same clothes and size, so the change hides in the leap.
class Rider:
	const DOWN := 0.52
	const UP := 0.46
	var view: ELThronesView
	var mount: ELModel
	var foot: ELModel
	var id := 0
	var team := 0
	var color := ""
	var state := "ride"
	var _clock := 0.0
	var _from := Vector3.ZERO
	var _side := Vector3.ZERO
	var _rider_parts: Array[MeshInstance3D] = []
	var _seat := 1.4
	var _calm := 0.0
	var _walked := 0.0
	var _waiting: Array[Dictionary] = []
	var _target := -1

	func build(owner: ELThronesView, u: ELAutochessBattle.Fighter) -> void:
		view = owner
		id = u.id
		team = u.team
		var row := ELAutochessCharacters.row(view.profile, u.code)
		color = String(row.get("Color", "Red"))
		mount = ELModel.new()
		view.add_child(mount)
		if not mount.build(view.profile, String(row.get("AdvMod", "")), _skin(row, "AdvTex1"), _skin(row, "AdvTex2")): push_warning("Four Thrones: no mount for " + u.code)
		mount.scale = Vector3.ONE * HERO * float(row.get("AdvScale", 1.0))
		mount.idle_specials = false
		mount.play("cidle")
		for name: String in mount.parts:
			if int(mount.figures.get(name, {}).get("texture_slot", 1)) != 2: 
				_rider_parts.append(mount.parts[name])
				mount.parts[name].set_meta("layers", mount.parts[name].layers)
		var low := INF
		for name: String in mount.parts:
			if mount.parts[name] not in _rider_parts: continue
			var bounds: AABB = mount.parts[name].transform * mount.parts[name].get_aabb()
			if bounds.size.y > 0.5: low = minf(low, bounds.position.y)
		_seat = clampf(low, 0.3, 2.4) * mount.scale.x if low < INF else 1.4
		foot = ELModel.new()
		view.add_child(foot)
		if not foot.build(view.profile, String(row.get("Model", "")), _skin(row, "Texture"), _skin(row, "Texture2" if row.has("Texture2") else "SecTexture")): push_warning("Four Thrones: no figure for " + u.code)
		foot.scale = mount.scale
		foot.idle_specials = false
		foot.visible = false
		foot.set_meta("fighter", id)
		foot.set_meta("code", u.code)
		for field: Array in [["sound_directory", "SndDir"], ["attack_sound", "AttackSndType"], ["skin_sound", "SkinSndType"], ["blood", "Blood"]]: foot.set_meta(field[0], row.get(field[1], ""))
		foot.play("cidle")
		if is_instance_valid(view.effects): view.effects.attach(foot)
		mount.position = view.world(u.pos)
		mount.rotation.y = view._yaw(u.facing)
		view.puff(mount.position, Color(view.tint(team).lightened(0.3), 0.8), 30, 3.0, 0.9)

	static func _skin(row: Dictionary, field: String) -> String:
		var name := String(row.get(field, "")).replace("\\", "/")
		return "Heroes/" + name if not name.is_empty() else ""

	func ground() -> Vector3:
		return mount.position if state in ["ride", "up"] else foot.position * Vector3(1, 0, 1) + Vector3(0, mount.position.y, 0)

	func head() -> Vector3:
		return foot.position + Vector3(0, ELAutochessBoardView.box(foot).end.y + 0.3, 0) if state != "ride" else mount.position + Vector3(0, ELAutochessBoardView.box(mount).end.y + 0.3, 0)

	func outline(camera: Camera3D) -> Rect2:
		var rect := view.screen_rect(camera, mount)
		return rect.merge(view.screen_rect(camera, foot)) if state == "foot" else rect

	func _ride_parts(on: bool) -> void:
		# Not by visibility, which the clips set themselves.
		for part in _rider_parts: part.layers = int(part.get_meta("layers", 1)) if on else 0

	func _enemy(u: ELAutochessBattle.Fighter) -> ELAutochessBattle.Fighter:
		var found := view.battle.unit(u.action_target if u.action != "" else u.target)
		return found if found != null and not found.dead else null

	func step(delta: float, u: ELAutochessBattle.Fighter, at: Vector3) -> void:
		if state == "dead": return
		_clock += delta
		mount.position = at
		var enemy := _enemy(u)
		var far := INF
		if enemy != null:
			_target = enemy.id
			far = Vector2(enemy.x - u.x, enemy.y - u.y).length() - enemy.radius - u.radius
		_calm = 0.0 if enemy != null and far < u.reach + 1.2 or u.action != "" else _calm + delta
		_walked = _walked + delta if u.moving else 0.0
		var yaw := view._yaw(u.facing)
		mount.rotation.y = lerp_angle(mount.rotation.y, yaw, minf(1.0, delta * 7.0))
		if u.moving:
			view._set_clip(mount, "cwalk")
			mount.speed = clampf(u.speed / maxf(0.5, view._natural_speed(mount)), 0.7, 2.0)
		else:
			mount.speed = 1.0
			view._set_clip(mount, "cidle")
		match state:
			"ride":
				# Down in time: the leap ends as the hero comes into reach.
				if not _waiting.is_empty() or (enemy != null and far < u.reach + u.speed * DOWN * 0.8): _leap_down(enemy)
			"down":
				var share := minf(1.0, _clock / DOWN)
				var land := _landing()
				foot.position = (mount.position + Vector3(0, _seat, 0)).lerp(land, ease(share, 0.85)) + Vector3(0, sin(share * PI) * 1.5, 0)
				foot.rotation.y = lerp_angle(foot.rotation.y, _facing(enemy, yaw), minf(1.0, delta * 9.0))
				foot.rotation.x = sin(share * PI) * 0.3
				if share >= 1.0: _land()
			"foot":
				foot.position = foot.position.lerp(_landing(), minf(1.0, delta * 8.0))
				foot.rotation.x = 0.0
				foot.rotation.y = lerp_angle(foot.rotation.y, _facing(enemy, yaw), minf(1.0, delta * 9.0))
				if not foot.playing: foot.play("cidle")
				if _calm > 1.1 and _walked > 0.25 and (not foot.playing or foot.clip == "cidle"): _leap_up()
			"up":
				var share := minf(1.0, _clock / UP)
				foot.position = _from.lerp(mount.position + Vector3(0, _seat, 0), ease(share, 1.15)) + Vector3(0, sin(share * PI) * 1.3, 0)
				foot.rotation.y = lerp_angle(foot.rotation.y, mount.rotation.y, minf(1.0, delta * 9.0))
				foot.rotation.x = -sin(share * PI) * 0.22
				if share >= 1.0:
					state = "ride"
					foot.visible = false
					foot.rotation.x = 0.0
					_ride_parts(true)
					_shine()

	func _landing() -> Vector3:
		var spot := mount.position + _side
		var p := ELThronesLand.to_field(spot)
		return Vector3(spot.x, view.land.height(p.x, p.y), spot.z)

	func _facing(enemy: ELAutochessBattle.Fighter, otherwise: float) -> float:
		if enemy == null: return otherwise
		var to := view.world(enemy.pos) - foot.position
		return atan2(to.x, to.z)

	func _leap_down(enemy: ELAutochessBattle.Fighter) -> void:
		var ahead := view.world(enemy.pos) - mount.position if enemy != null else Vector3(sin(mount.rotation.y), 0, cos(mount.rotation.y))
		ahead.y = 0
		ahead = ahead.normalized()
		# Forward and to the side nearer the viewer, where the mount hides nothing.
		var across := Vector3(ahead.z, 0, -ahead.x)
		if across.z < 0.0: across = -across
		_side = ahead * 2.1 + across * 2.3
		state = "down"
		_clock = 0.0
		foot.visible = true
		foot.position = mount.position + Vector3(0, _seat, 0)
		foot.rotation.y = mount.rotation.y
		foot.speed = 1.5
		foot.play("cidle")
		_ride_parts(false)
		_shine()
		view.puff(mount.position, Color(0.66, 0.6, 0.5, 0.5), 12, 1.8, 0.7)

	func _land() -> void:
		state = "foot"
		_calm = 0.0
		foot.speed = 1.0
		foot.rotation.x = 0.0
		view.puff(foot.position, Color(0.7, 0.64, 0.54, 0.75), 22, 2.0, 0.8)
		foot.play("cidle")
		for e: Dictionary in _waiting: _spell(e)
		_waiting.clear()

	func _leap_up() -> void:
		state = "up"
		_clock = 0.0
		_from = foot.position
		foot.speed = 1.0
		view.puff(foot.position, Color(0.66, 0.6, 0.5, 0.55), 14, 1.6, 0.7)

	## Both bodies glow for a moment as one takes the other's place.
	func _shine() -> void:
		var light := view.tint(team).lightened(0.35)
		foot.flash(light, 0.3)
		mount.flash(light, 0.3)

	func cast(e: Dictionary) -> void:
		if state == "dead": return
		if state == "foot": _spell(e)
		elif _waiting.size() < 2: _waiting.append(e)

	func _spell(e: Dictionary) -> void:
		var big := String(e.k) == "cast"
		var target: ELModel = view.models.get(int(e.get("t", -1)), null)
		if not foot.play("uenchantment" if big and foot.has_clip("uenchantment") else "uinstant"): foot.play("cidle")
		foot.speed = 1.25
		if is_instance_valid(view.audio): view.audio.unit(foot, "instant")
		if big or target == null: return
		var held: WeakRef = weakref(target)
		var spell: Array = SPELLS[color]
		view.get_tree().create_timer(0.28).timeout.connect(func() -> void:
			var goal: ELModel = held.get_ref()
			if goal == null or state != "foot" or not is_instance_valid(view.effects): return
			if String(spell[0]).is_empty(): view._ball(foot.position + Vector3(0, 1.6, 0), goal, view.tint(team), 1.0)
			else: view.effects.play(spell[0], {"Start": [foot], "Finish": [goal], "Target": [goal]})
			view.effects.play(spell[1], {"Target": [goal]})
			if is_instance_valid(view.audio) and not String(spell[0]).is_empty(): view.audio.effect(spell[0], goal))

	func hurt(_e: Dictionary) -> void:
		if state == "ride" and mount.has_clip("uhit") and mount.clip == "cidle": mount.play("uhit")

	func fall() -> void:
		if state != "foot":
			foot.position = _landing() if state == "down" else mount.position
			foot.rotation.y = mount.rotation.y
			foot.visible = true
			_ride_parts(false)
		state = "dead"
		foot.rotation.x = 0.0
		foot.speed = 1.0
		foot.play("udeath")
		if is_instance_valid(view.audio): view.audio.unit(foot, "death")
		# The mount goes back to where it came from.
		view.puff(mount.position, Color(view.tint(team).lightened(0.4), 0.8), 30, 3.0, 1.0)
		var going := mount
		view.create_tween().tween_method(going.set_opacity, 1.0, 0.0, 0.8).finished.connect(func() -> void:
			if is_instance_valid(going): going.visible = false)

	func free_all() -> void:
		for model: ELModel in [mount, foot]:
			if is_instance_valid(model): model.queue_free()
