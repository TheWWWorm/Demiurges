extends SceneTree
## CPU regression for actual native idle lights reaching the two painted
## receivers. The rendered off/on probe separately checks visible response.
var checks := 0
var failures := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	var saved := ELEffectLook.spell_light
	var folders := ELContentLibrary.linked_folders()
	if not folders.has("el1") or not folders.has("el2"):
		folders.merge(ELContentLibrary.steam_folders())
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		check(profile.mount(edition, folders.get(edition, "")), edition + " original assets mount")
		if not profile.error.is_empty(): continue
		await _scene(profile)
	ELEffectLook.spell_light = saved
	print("MAP ACTOR GROUND LIGHT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _scene(profile: ELProfile) -> void:
	var label := profile.id + ": "
	ELEffectLook.spell_light = true
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.set_process(false)
	world.object_lights.set_process(false)
	world.environment = Environment.new()
	world.sun = DirectionalLight3D.new()
	world.add_child(world.sun)
	world.terrain = ELAdventureTerrain.new()
	world.add_child(world.terrain)
	world.terrain.material = ShaderMaterial.new()
	world.terrain.material.shader = load("res://src/render/adventure_terrain.gdshader")
	world.map = ELAdventureMap.new()
	world.map.profile = profile
	world.map.width = 16
	world.map.height = 16
	var receiver_source := StandardMaterial3D.new()
	receiver_source.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	var receiver := world.baked_light.material_for(receiver_source)
	var state := ELAdventureSession.new()
	state.map = world.map
	var presentation := ELFirstMapPresentation.new()
	world.add_child(presentation)
	presentation.set_process(false)
	presentation.profile = profile
	presentation.state = state
	presentation.world = world
	presentation.second = profile.id == "el2"
	var effects := ELAdventureEffects.new()
	(world if presentation.second else presentation).add_child(effects)
	effects.build(profile, null, state)
	effects.set_process(false)
	presentation.effects = effects
	var fixtures := [["ad417", "Creatures/SmBlueElemental01"], ["ad101", "Creatures/SmBlackDestroyerA00"], ["ad101", "Creatures/SmBlackDestroyerA01"]]
	var actors: Array[ELModel] = []
	for i in fixtures.size():
		var model := ELModel.new()
		world.add_child(model)
		var item := {"uid": i + 1, "alive": true, "placed": true, "visible": true, "x": i + 1, "y": 1,
			"type": "monster", "group": "np_heroes", "name": fixtures[i][0]}
		state.objects[i + 1] = item
		var definition := {"model": fixtures[i][0], "texture": fixtures[i][1], "secondary": "", "wave": "", "unit": true, "row": {}}
		check(world._build_model(model, definition), label + str(fixtures[i][0]) + "/" + str(fixtures[i][1]) + " builds through the production path")
		model.position = Vector3(i * 5 + 2, 0, -2)
		model.play("cidle")
		model.set_process(false)
		world.actors[i + 1] = model
		world.object_models[i + 1] = model
		world.object_lights.remember(i + 1, item, model, model.transform)
		actors.append(model)
		presentation._connect_model(i + 1)
	var effect_name := "actor_idle:1"
	check(_positive_frame(effects, effect_name), label + "actual Fire Elemental idle supplies positive source light")
	_settle(world, effects)
	var native_count := effects._glow_lights.lit()
	var native_ids := effects._glow_lights._pool.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id())
	check(native_count > 0 and _ground_count(world) == native_count + 1, label + "ground receives the native lamps and exactly one intrinsic actor source")
	check(world.object_lights.lamps.size() == 1 and actors[2].get_meta(ELAdventureObjectLights.SOURCES, []).is_empty(), label + "native fire is not duplicated as an object Omni and ordinary steel remains a nonemitter")
	check(int(receiver.get_shader_parameter("local_light_count")) == _ground_count(world), label + "painted scenery receives the same actor lights as terrain")
	var glows := effects.glow_sources(true).duplicate(true)
	var before := world.object_lights._sent.duplicate()
	var updates := world.baked_light.light_updates
	for i in 200: world.object_lights.sync()
	check(world.baked_light.light_updates == updates and world.object_lights._sent == before, label + "fixed sources neither rewrite material payloads nor corrupt the cached ground snapshot")
	check(effects.glow_sources(true) == glows and effects._glow_lights._pool.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id()) == native_ids, label + "receiver synchronization leaves PT glows and native pooled nodes unchanged")
	actors[0].position += Vector3(3, 0, 1)
	effects._advance(effect_name, 0.0)
	_settle(world, effects)
	check(world.object_lights._sent != before and _contains_native(world, effects), label + "walking forwards current settled native lamp positions")
	effects._light("probe", {"x": 3.0, "y": 3.0, "z": 2.0, "radius": 7.0, "color": "ff8833"})
	var spec := OmniLight3D.new()
	effects.add_child(spec)
	spec.position = Vector3(4, 2, -3)
	effects._spec_lights[99] = {"node": spec}
	var native_ground := PackedVector4Array([Vector4(4, 3, 6, 0), Vector4(0.2, 0.4, 0.8, 0)])
	world.terrain.material.set_shader_parameter("ground_light_count", 1)
	world.terrain.material.set_shader_parameter("ground_lights", native_ground)
	world.object_lights.sync()
	check(_ground_count(world) == native_count + 2 and int(receiver.get_shader_parameter("local_light_count")) == native_count + 3, label + "scripted Omnis reach both receivers; spec Omnis join only the mesh receiver")
	check(world.terrain.material.get_shader_parameter("ground_lights") == native_ground and world.object_lights._sent.size() == (native_count + 2) * 2, label + "native spec falloff and the unpadded ground snapshot remain untouched by the separate mesh payload")
	world.environment.set_meta(ELEffectLook.TRACED, true)
	world.sun.set_meta("traced_shadow", false)
	world.sync_time_of_day(0.012)
	_settle(world, effects)
	check(effects.raster_glow_lamps().is_empty() and _ground_count(world) == 2 and int(receiver.get_shader_parameter("local_light_count")) == 0 and bool(world.terrain.material.get_shader_parameter("traced_lighting")), label + "PT takeover immediately suppresses raster actor/receiver light without suppressing its raw source")
	check(not effects.glow_sources(true).is_empty(), label + "PT retains the single native glow source during raster suppression")
	world.environment.remove_meta(ELEffectLook.TRACED)
	world.sun.remove_meta("traced_shadow")
	world.sync_time_of_day(0.012)
	_settle(world, effects)
	check(_ground_count(world) == native_count + 2 and int(receiver.get_shader_parameter("local_light_count")) == native_count + 3, label + "returning to raster restores the current native lamps")
	ELEffectLook.spell_light = false
	world.object_lights.sync()
	check(_ground_count(world) == 2, label + "disabling spell light drops actor receiver light immediately, even before its old pool fades")
	ELEffectLook.spell_light = true
	actors[0].hide()
	effects._advance(effect_name, 0.0)
	_settle(world, effects)
	check(_ground_count(world) == 2 and effects.glow_sources(true).is_empty(), label + "a hidden actor leaves no settled native light on ground or in PT")
	actors[0].show()
	state.explored.resize(256)
	state.explored.fill(ELFog.bit(1))
	var hidden := PackedByteArray()
	hidden.resize(256)
	state.fog.visible = hidden
	world.fog_session = state
	world.fog_player = 1
	actors[0].animation_looped.emit("cidle")
	_settle(world, effects)
	check(not effects.effects.has(effect_name) and effects._glow_lights.lit() == 0, label + "remembered actors stop native particles and their settled receiver light")
	world.fog_session = null
	state.objects[1].alive = false
	actors[0].animation_looped.emit("cidle")
	_settle(world, effects)
	check(not effects.effects.has(effect_name) and effects._glow_lights.lit() == 0, label + "dead actors do not restart native ground lighting")
	for i in 20: effects._light("extra%d" % i, {"x": float(i), "y": 2.0, "z": 2.0, "radius": 7.0, "color": "ffffff"})
	world.object_lights.sync()
	check(_ground_count(world) == ELAdventureObjectLights.LIMIT and world.object_lights._receivers.size() == ELAdventureObjectLights.LIMIT, label + "both receiver payloads stay bounded with many authored lamps")
	for i in 20: effects._light("extra%d" % i, {})
	effects._light("probe", {})
	spec.queue_free()
	effects._spec_lights.clear()
	world.object_lights.sync()
	check(_ground_count(world) == 1 and int(receiver.get_shader_parameter("local_light_count")) == 1, label + "removing authored lamps clears their payload references without losing the live intrinsic lamp")
	world.hide()
	world.object_lights.sync()
	check(_ground_count(world) == 0 and int(receiver.get_shader_parameter("local_light_count")) == 0, label + "a hidden world clears both receiver payloads")
	world.free()
	await process_frame

func _positive_frame(effects: ELAdventureEffects, name: String) -> bool:
	if not effects.effects.has(name): return false
	var effect: Dictionary = effects.effects[name]
	var file: ELParticleFile = effect.file
	for frame in file.frames:
		effect.elapsed = float(frame) / ELParticleFile.FPS + 0.0001
		effects._advance(name, 0.0)
		if not effects.glow_sources(true).is_empty(): return true
	return false

func _settle(world: ELAdventureScene, effects: ELAdventureEffects) -> void:
	effects._step_glow_lights(0.0)
	world.object_lights.sync()

func _ground_count(world: ELAdventureScene) -> int:
	return int(world.terrain.material.get_shader_parameter("object_light_count"))

func _contains_native(world: ELAdventureScene, effects: ELAdventureEffects) -> bool:
	for lamp: OmniLight3D in effects.raster_glow_lamps():
		if not lamp.visible: continue
		var at := lamp.global_position
		if not world.object_lights._sent.has(Vector4(at.x, at.y, at.z, lamp.omni_range)): return false
	return true
