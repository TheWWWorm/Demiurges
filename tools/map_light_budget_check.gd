extends SceneTree
## A real 25-sample original mine must not consume the whole raster budget
## while distinct nearby native effects are visible. No renderer is needed.
var checks := 0
var failures := 0
var folders := {}

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	folders = ELContentLibrary.linked_folders()
	if not folders.has("el1") or not folders.has("el2"):
		folders.merge(ELContentLibrary.steam_folders())
	var profile := ELProfile.new()
	check(profile.mount("el1", folders.get("el1", "")), "Original EL1 mine and native effect assets mount")
	if not profile.error.is_empty():
		quit(1)
		return
	var old_spell_light := ELEffectLook.spell_light
	ELEffectLook.spell_light = true
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.set_process(false)
	world.object_lights.set_process(false)
	world.environment = Environment.new()
	world.map = ELAdventureMap.new()
	world.map.profile = profile
	world.terrain = ELAdventureTerrain.new()
	world.add_child(world.terrain)
	world.terrain.material = ShaderMaterial.new()
	world.terrain.material.shader = load("res://src/render/adventure_terrain.gdshader")
	var material := StandardMaterial3D.new()
	material.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	var receiver := world.baked_light.material_for(material)
	var mine := ELModel.new()
	world.add_child(mine)
	check(world._build_model(mine, {"model": "tebumami1", "texture": "TerrainObjects/StoneMines151", "secondary": "", "wave": "", "unit": false, "row": {}}), "Actual StoneMines151 model builds with production source masks")
	var samples: Array = mine.get_meta(ELAdventureObjectLights.LAMP_SOURCES, []).duplicate(true)
	check(samples.size() == 25, "The original mine really exposes 25 repeated positive source samples")
	# Emission-only parts also have source metadata; they must never become
	# the representative nearby lamp merely because their point is central.
	samples.append({"at": Vector3.ZERO, "colour": Color.WHITE, "range": 6.0, "energy": 0.0})
	mine.set_meta(ELAdventureObjectLights.LAMP_SOURCES, samples)
	var item := {"alive": true, "visible": true, "placed": true}
	world.object_lights.remember(1, item, mine, mine.transform)
	var primary_index := int(world.object_lights.objects[1].primary)
	var primary: Dictionary = samples[primary_index]
	check(primary_index < 25 and primary.energy > 0.0, "The stable representative is an actual positive-energy mesh sample")
	var state := ELAdventureSession.new()
	var providers: Array[ELAdventureEffects] = []
	for i in 2:
		var effects := ELAdventureEffects.new()
		world.add_child(effects)
		effects.build(profile, null, state)
		effects.set_process(false)
		providers.append(effects)
	for i in 3: check(_effect(providers[0], "shrine:%d" % (101 + i), Vector3(12 + i * 10, 0, 0)), "Native shrine %d has a luminous authored frame" % i)
	check(_effect(providers[1], "shrine:101", Vector3(42, 0, 0)), "A second provider can expose the same effect name as a distinct source")
	var original_glows := providers[0].glow_sources(false, true).duplicate(true)
	var annotated := providers[0].glow_sources(false, true, [], true)
	var owners := {}
	for glow: Array in annotated: owners[glow[6]] = true
	check(owners.size() == 3 and annotated.all(func(glow: Array) -> bool: return glow.size() == 9 and glow[5] == false), "Distinct instances of one native PFX retain separate logical owners")
	check(providers[0].glow_sources(false, true) == original_glows and original_glows.all(func(glow: Array) -> bool: return glow.size() == 5), "Source annotations never change PT/default glow arrays or their cached energy")
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 140.0
	camera.position = Vector3(4, 30, 30)
	camera.look_at(Vector3(25, 0, 0))
	camera.make_current()
	world.object_lights.sync()
	check(world.object_lights.lamps.size() == ELAdventureObjectLights.LIMIT, "Fair allocation stays inside the existing eight-lamp pool")
	var selected := _primaries(world)
	check(selected.size() == 5 and selected.has("object:1"), "The 25-sample mine and all four distinct native effects receive a primary lamp")
	check(_mine_primary(world).position.is_equal_approx(primary.at) and is_equal_approx(_mine_primary(world).light_energy, primary.energy), "The mine representative retains its authored sampled position and original energy")
	var inferred := 0
	for lamp: OmniLight3D in world.object_lights.lamps:
		if lamp.visible and lamp.get_meta(ELAdventureObjectLights.INFERRED_GLOW, false): inferred += 1
	check(inferred >= 4, "Each native effect lamp retains its existing PT-owner suppression marker")
	_bench_sync(world, "mine and four shrines")
	var ids := world.object_lights.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id())
	var stable := true
	for i in 80:
		camera.position = Vector3(4 + sin(float(i) * 0.2) * 8.0, 30, 30)
		camera.look_at(Vector3(25, 0, 0))
		world.object_lights.sync()
		stable = stable and _primaries(world).size() == 5 and _mine_primary(world).position.is_equal_approx(primary.at)
	check(stable and ids == world.object_lights.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id()), "Moving the camera preserves the representative source point and reuses all eight nodes")
	_fading(world, item)
	_ring_budget(world, providers, camera)
	# Native figure/script/spec lamps share a separate receiver budget. Even a
	# far primary must precede the mine's nearer duplicate samples there.
	providers[0]._glow_lights = ELGlowLights.new()
	providers[0].add_child(providers[0]._glow_lights)
	providers[0]._glow_lights.show_sources([[Vector3(48, 2, 0), 0.5, Vector3.ONE, false, 1]], 0.0)
	providers[0]._light("script", {"x": 54.0, "y": 0.0, "z": 2.0, "radius": 8.0, "color": "ff8833"})
	var spec := OmniLight3D.new()
	providers[0].add_child(spec)
	spec.position = Vector3(60, 2, 0)
	providers[0]._spec_lights[1] = {"node": spec}
	world.object_lights.sync()
	var ground := world.object_lights._sent
	var mesh: PackedVector4Array = receiver.get_shader_parameter("local_lights")
	var first_lamps := _primaries(world).values()
	var all_ground := first_lamps.all(func(lamp: OmniLight3D) -> bool: return _has(ground, lamp))
	var all_mesh := first_lamps.all(func(lamp: OmniLight3D) -> bool: return _has(mesh, lamp))
	var actor := providers[0]._glow_lights._pool[0]
	var scripted: OmniLight3D = providers[0].lights.script
	check(all_ground and _has(ground, actor) and _has(ground, scripted), "Terrain preserves every primary while also admitting native actor and script lamps")
	check(all_mesh and _has(mesh, actor) and _has(mesh, scripted) and _has(mesh, spec), "Painted receivers preserve every primary before any repeated mine sample")
	check(not _has(ground, spec) and ground.size() <= 16 and int(receiver.get_shader_parameter("local_light_count")) == 8, "The second-stage budget stays eight and does not duplicate native spec ground falloff")
	check(providers[0].glow_sources(false, true) == original_glows, "Fair raster allocation leaves the native PT source list unchanged")
	var no_planes: Array[Plane] = []
	var plane: Array[Plane] = [Plane(Vector3.RIGHT, 0.0)]
	check(not ELAdventureEffects.outside_frustum(no_planes, Vector3.RIGHT, 0.0)
		and not ELAdventureEffects.outside_frustum(plane, Vector3.RIGHT, 1.0)
		and ELAdventureEffects.outside_frustum(plane, Vector3.RIGHT, 0.99),
		"Empty frusta and tangent lights stay visible while strictly separated lights are culled")
	var previous := camera.transform
	camera.position.x += 1000.0
	world.object_lights.sync()
	check(_primaries(world).is_empty() and world.object_lights._sent.is_empty() and int(receiver.get_shader_parameter("local_light_count")) == 0,
		"A distant camera excludes mesh lamps, particle sources and native receivers")
	camera.transform = previous
	world.object_lights.sync()
	check(world.object_lights._sent == ground and receiver.get_shader_parameter("local_lights") == mesh,
		"Returning to the same frustum restores both receiver payloads in the same order")
	item.visible = false
	world.object_lights.sync()
	check(not _primaries(world).has("object:1") and _primaries(world).size() == 4, "Hiding the mine removes its samples without displacing other source identities")
	world.free()
	ELEffectLook.spell_light = old_spell_light
	await process_frame
	print("MAP LIGHT BUDGET: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _bench_sync(world: ELAdventureScene, label: String) -> void:
	if not OS.get_cmdline_user_args().has("--bench-lights"): return
	var samples := []
	for batch in 35:
		var start := Time.get_ticks_usec()
		for i in 12: world.object_lights.sync()
		if batch >= 4: samples.append((Time.get_ticks_usec() - start) / 12.0)
	samples.sort()
	print("Map lights %s, median sync %.2f us" % [label, samples[15]])

## Panning or a source leaving the view fades its light instead of
## switching it, within the same eight lamps.
func _fading(world: ELAdventureScene, item: Dictionary) -> void:
	var lights := world.object_lights
	var full := _owner_energy(lights, "object:1")
	item.visible = false
	var largest_step := 0.0
	var previous := full
	var bounded := true
	var steps := 0
	while _owner_energy(lights, "object:1") > 0.0 and steps < 40:
		lights._process(0.05)
		var now := _owner_energy(lights, "object:1")
		largest_step = maxf(largest_step, previous - now)
		previous = now
		bounded = bounded and lights.lamps.size() <= ELAdventureObjectLights.LIMIT
		steps += 1
	check(full > 0.0 and steps >= 4 and steps <= 12 and largest_step < full * 0.5, "A hidden source fades out over several frames (%d steps, largest drop %.0f%%)" % [steps, largest_step / maxf(full, 0.001) * 100.0])
	item.visible = true
	steps = 0
	previous = 0.0
	var largest_rise := 0.0
	while _owner_energy(lights, "object:1") < full - 0.001 and steps < 40:
		lights._process(0.05)
		var now := _owner_energy(lights, "object:1")
		largest_rise = maxf(largest_rise, now - previous)
		previous = now
		bounded = bounded and lights.lamps.size() <= ELAdventureObjectLights.LIMIT
		steps += 1
	check(steps >= 4 and steps <= 16 and largest_rise < full * 0.5, "A returning source fades back in (%d steps)" % steps)
	check(bounded, "Fading never grows the pool past eight lamps")
	lights.sync()

func _owner_energy(lights: ELAdventureObjectLights, owner: String) -> float:
	var total := 0.0
	for lamp: OmniLight3D in lights.lamps:
		if lamp.visible and lamp.get_meta(ELAdventureObjectLights.LIGHT_OWNER, "") == owner: total += lamp.light_energy
	return total

func _ring_budget(world: ELAdventureScene, providers: Array[ELAdventureEffects], camera: Camera3D) -> void:
	var sequel := ELProfile.new()
	check(sequel.mount("el2", folders.get("el2", "")), "Original EL2 ring assets mount beside EL1")
	if not sequel.error.is_empty(): return
	var other := ELAdventureEffects.new()
	world.add_child(other)
	other.build(sequel, null, ELAdventureSession.new())
	other.set_process(false)
	providers.append(other)
	# These are the exact names/files emitted by EL1 _update_fort_rings and
	# EL2 _sync_garrisons. Repeated UIDs across providers must stay distinct.
	var rings := [
		{"provider": providers[0], "uid": 501, "at": Vector3(4, 0, 12)},
		{"provider": providers[0], "uid": 502, "at": Vector3(12, 0, 12)},
		{"provider": other, "uid": 501, "at": Vector3(20, 0, 12)}]
	var native_pieces := 0
	var expected := {}
	for ring: Dictionary in rings:
		var provider: ELAdventureEffects = ring.provider
		for index in ELAdventureEffects.RING_PIECES.size():
			var piece: int = ELAdventureEffects.RING_PIECES[index]
			if piece < 0: continue
			var at: Vector3 = ring.at + Vector3((index % 5 - 2) * 2, 0, (index / 5 - 2) * 2)
			if _effect(provider, "ring:%d:%d" % [ring.uid, piece], at, "Intercept5x5_%02d.pfx" % piece): native_pieces += 1
		var owner := "effect:%d:ring:%d" % [provider.get_instance_id(), ring.uid]
		expected[owner] = _piece(provider, "ring:%d:0" % ring.uid)
	check(native_pieces == 36 and expected.values().all(func(value: Array) -> bool: return not value.is_empty()), "All 36 original ring pieces in both editions expose native luminous frames")
	var originals := {}
	var allocation_owners := {}
	var merge_parts := {}
	for provider: ELAdventureEffects in [providers[0], other]:
		originals[provider.get_instance_id()] = provider.glow_sources(false, true).duplicate(true)
		for glow: Array in provider.glow_sources(false, true, [], true):
			if not str(glow[7]).begins_with("ring:"): continue
			allocation_owners[glow[6]] = true
			merge_parts["%d:%s" % [provider.get_instance_id(), glow[7]]] = true
	check(allocation_owners.size() == 3 and merge_parts.size() == 36, "Three forts share one allocation owner each while all 36 merge identities remain separate")
	world.object_lights.sync()
	var selected := _primaries(world)
	check(selected.size() == 8 and expected.keys().all(func(owner: String) -> bool: return selected.has(owner)), "Three native rings cannot evict the mine or any of the four nearby shrines")
	var matches := true
	for owner: String in expected:
		matches = matches and _matches_piece(selected.get(owner), expected[owner])
	check(matches, "A ring primary keeps piece zero's original merged position, range, colour and energy without combining other pieces")
	_bench_sync(world, "mine, four shrines and 36 fort pieces")
	var ids := world.object_lights.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id())
	var transform := camera.transform
	var stable := true
	for i in 80:
		camera.position = Vector3(4 + sin(float(i) * 0.2) * 8.0, 30, 30)
		camera.look_at(Vector3(25, 0, 0))
		world.object_lights.sync()
		selected = _primaries(world)
		for owner: String in expected: stable = stable and _matches_piece(selected.get(owner), expected[owner])
	check(stable and ids == world.object_lights.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id()), "Camera motion keeps each fort's actual source point stable and reuses the same eight lamps")
	camera.transform = transform
	var first: ELAdventureEffects = rings[0].provider
	var first_owner := "effect:%d:ring:501" % first.get_instance_id()
	first.effects["ring:501:0"].node.hide()
	world.object_lights.sync()
	check(_matches_piece(_primaries(world).get(first_owner), _piece(first, "ring:501:1")), "A hidden primary piece falls back to the next visible authored piece, not an invented centre")
	first.effects["ring:501:0"].node.show()
	world.object_lights.sync()
	var unchanged := true
	for provider: ELAdventureEffects in [providers[0], other]:
		unchanged = unchanged and provider.glow_sources(false, true) == originals[provider.get_instance_id()]
	check(unchanged, "Ring allocation and hide/show do not alter default PT glow arrays or their energy")
	for ring: Dictionary in rings:
		for piece in 12: ring.provider.finish("ring:%d:%d" % [ring.uid, piece])
	# An authored script can choose arbitrary names. The native filename is
	# part of the grouping contract; a similar label must not collapse it.
	_effect(first, "ring:700:0", Vector3.ZERO)
	_effect(first, "ring:700:1", Vector3.ONE)
	check(first.effects["ring:700:0"].light_owner != first.effects["ring:700:1"].light_owner, "Unrelated script effects with ring-like names retain independent ownership")
	first.finish("ring:700:0")
	first.finish("ring:700:1")
	world.object_lights.sync()
	check(_primaries(world).size() == 5 and world.object_lights.lamps.size() == 8, "Removing rings leaves the original five sources and the bounded reusable pool")

func _piece(provider: ELAdventureEffects, name: String) -> Array:
	var glows := provider.glow_sources(false, true, [], true).filter(func(glow: Array) -> bool: return glow[7] == name)
	glows = ELGlowLights.merged(glows)
	return glows[0] if not glows.is_empty() else []

func _matches_piece(lamp: OmniLight3D, glow: Array) -> bool:
	if not is_instance_valid(lamp) or glow.is_empty(): return false
	var colour: Vector3 = glow[2]
	var peak := maxf(colour.x, maxf(colour.y, colour.z))
	var energy := ELGlowLights.ENERGY_LIMIT * (1.0 - exp(-peak * ELGlowLights.ENERGY_RISE))
	var reach := ELGlowLights.REACH + clampf(float(glow[1]), 0.1, 3.0) * 3.0
	var tint := Color(colour.x / peak, colour.y / peak, colour.z / peak).linear_to_srgb()
	return lamp.position.is_equal_approx(glow[0]) and is_equal_approx(lamp.light_energy, energy) and is_equal_approx(lamp.omni_range, reach) and lamp.light_color.is_equal_approx(tint) and lamp.get_meta(ELAdventureObjectLights.INFERRED_GLOW, false)

func _effect(provider: ELAdventureEffects, name: String, at: Vector3, source_file := "ShrineMagicRd.pfx") -> bool:
	provider.start(name, {"file": source_file, "x": at.x, "y": -at.z, "z": at.y, "loops": -1}, 0.0)
	if not provider.effects.has(name): return false
	var effect: Dictionary = provider.effects[name]
	var file: ELParticleFile = effect.file
	for frame in file.frames:
		effect.elapsed = float(frame) / ELParticleFile.FPS + 0.0001
		provider._advance(name, 0.0)
		if not effect.get("glows", []).is_empty(): return true
		provider.glow_sources(false, true)
		if not effect.get("glows", []).is_empty(): return true
	return false

func _primaries(world: ELAdventureScene) -> Dictionary:
	var result := {}
	for lamp: OmniLight3D in world.object_lights.lamps:
		if lamp.visible and lamp.get_meta(ELAdventureObjectLights.LIGHT_PRIMARY, false): result[lamp.get_meta(ELAdventureObjectLights.LIGHT_OWNER)] = lamp
	return result

func _mine_primary(world: ELAdventureScene) -> OmniLight3D:
	return _primaries(world).get("object:1")

func _has(payload: PackedVector4Array, lamp: OmniLight3D) -> bool:
	var at := lamp.global_position
	for i in range(0, payload.size(), 2):
		if payload[i].is_equal_approx(Vector4(at.x, at.y, at.z, lamp.omni_range)): return true
	return false
