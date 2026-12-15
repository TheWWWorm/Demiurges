extends SceneTree
## Sources are restricted to verified luminous parts, with bounded lamp reuse.
var checks := 0
var failures := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	_source_materials()
	_providers()
	_particle_sources()
	_pool()
	_actor_lifecycle()
	await _installed()
	print("MAP OBJECT LIGHTING: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _source_materials() -> void:
	check(ELAdventureObjectLights.SOURCE_REGISTRY.unit_source("el2", "ad600", "Creatures/Alpha/SmWallofIllusion01") and not ELAdventureObjectLights.SOURCE_REGISTRY.unit_source("el2", "ad101", "Creatures/SmBlackDestroyerA01"), "intrinsic actor sources require an exact edition, model and skin; plain steel is not admitted")
	check(ELAdventureObjectLights.animated_source("tebuca5", "lava", "TerrainObjects/Lava_ANI"), "the White Castle's named lava part is a source")
	check(ELAdventureObjectLights.animated_source("tebumash3", "fx", "TerrainObjects/Teleport_1"), "the rune-shop portal is a source")
	check(not ELAdventureObjectLights.animated_source("tebuca5", "whitecastle", "TerrainObjects/Lava_ANI") and not ELAdventureObjectLights.animated_source("coob69", "water", "TerrainObjects/Lava_ANI"), "walls and water do not inherit a nearby source's emission")
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.8, 0.4, 0.05, 0.8))
	var source := StandardMaterial3D.new()
	source.albedo_texture = ImageTexture.create_from_image(image)
	var original := source.albedo_texture.get_image().get_data()
	var regions: Array[Rect2] = [Rect2(0.25, 0.25, 0.5, 0.5)]
	var made := ELAdventureObjectLights._emission_material(source, regions, false)
	var material: StandardMaterial3D = made.material
	var diffuse := material.albedo_texture.get_image()
	var emission := material.emission_texture.get_image()
	check(emission.get_pixel(1, 1).r == 0.0 and diffuse.get_pixel(1, 1).is_equal_approx(image.get_pixel(1, 1)), "pixels outside a verified opening retain their original texture and emit nothing")
	var before := image.get_pixel(8, 8).srgb_to_linear()
	var after := diffuse.get_pixel(8, 8).srgb_to_linear() + emission.get_pixel(8, 8).srgb_to_linear()
	check(absf(before.r - after.r) < 0.01 and diffuse.get_pixel(8, 8).a == image.get_pixel(8, 8).a, "emission is split from painted colour without doubling it or changing alpha")
	check(source.albedo_texture.get_image().get_data() == original and not source.emission_enabled, "source textures and shared source materials are unchanged")
	check(material.emission_enabled and material.emission_energy_multiplier == 1.0, "the opening retains its own light at night")
	source.albedo_color = Color(0.25, 0.6, 0.9)
	var tinted := ELAdventureObjectLights._emission_material(source, regions, false)
	check(tinted.material.emission == source.albedo_color and (tinted.colour as Color).is_equal_approx((made.colour as Color) * source.albedo_color.srgb_to_linear()), "painted source tint colours both its own emission and its nearby light")
	var separated: Array[Rect2] = [Rect2(0.0, 0.0, 0.25, 0.25), Rect2(0.75, 0.75, 0.25, 0.25)]
	var pair := ELAdventureObjectLights._emission_material(source, separated, false)
	check(pair.lobes.size() == 2 and separated[0].has_point(pair.lobes[0].uv) and separated[1].has_point(pair.lobes[1].uv), "separated openings keep independent source positions instead of an unlit average between them")

func _providers() -> void:
	var world := Node3D.new()
	var direct := ELAdventureEffects.new()
	world.add_child(direct)
	var presentation := ELFirstMapPresentation.new()
	world.add_child(presentation)
	var nested := ELAdventureEffects.new()
	presentation.add_child(nested)
	presentation.effects = nested
	var found := ELAdventureEffects.scene_providers(world)
	check(found.size() == 2 and found.has(direct) and found.has(nested), "EL1 nested native effects and direct map effects both reach lighting")
	presentation.effects = direct
	found = ELAdventureEffects.scene_providers(world)
	check(found.size() == 1 and found[0] == direct, "EL2 presentation and direct effects share one provider without duplicate light")
	world.free()

func _particle_sources() -> void:
	var file := ELParticleFile.new()
	file.texture = "MagmaGlow.bmp"
	file.additive = true
	file.columns = 4
	file.rows = 4
	file.frames = 1
	file.starts = PackedInt32Array([0, 1])
	file.max_count = 1
	file.positions = PackedFloat32Array([0, 0, 1])
	file.sizes = PackedFloat32Array([1])
	file.cells = PackedByteArray([11, 0])
	file.rgb = PackedByteArray([255, 255, 255])
	file.alpha = PackedByteArray([255])
	var mask := ELAdventureEffects.particle_glow_mask(file)
	check((mask & 1) == 0 and (mask & (1 << 10)) == 0 and (mask & (1 << 11)) != 0, "MagmaGlow smoke and leaves do not emit, while its star does")
	file.texture = "SmokeVoulcan.bmp"
	file.additive = false
	file.columns = 2
	file.rows = 2
	check(ELAdventureEffects.particle_glow_mask(file) == 7, "alpha-blended volcano flames emit without making their smoke cell a light")
	file.texture = "SpellShop01.bmp"
	file.columns = 4
	file.rows = 4
	check(ELAdventureEffects.particle_glow_mask(file) == 0xff01, "shop fire and its orb are selected independently of the smoke rows")
	file.texture = "MagmaGlow.bmp"
	file.additive = true
	var profile := ELProfile.new()
	profile.id = "map_source_atlas_fixture"
	for pair: Array in [["TestRed", Color.RED], ["TestGreen", Color.GREEN]]:
		var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		image.fill(pair[1])
		profile._textures["effects/" + str(pair[0]).to_lower()] = ImageTexture.create_from_image(image)
	var key := ELAdventureEffects.cache_space(profile) + ":fixture.pfx"
	ELAdventureEffects._files[key] = file
	var world := ELAdventureScene.new()
	world.environment = Environment.new()
	root.add_child(world)
	world.set_process(false)
	var provider := ELAdventureEffects.new()
	world.add_child(provider)
	provider.build(profile, null, ELAdventureSession.new())
	provider.set_process(false)
	provider.start("red", {"file": "fixture.pfx", "atlas": "TestRed", "x": 0, "y": 0, "z": 0}, 0.0, true)
	var red := provider.glow_sources()
	provider.finish("red")
	provider.start("green", {"file": "fixture.pfx", "atlas": "TestGreen", "x": 0, "y": 0, "z": 0}, 0.0, true)
	var green := provider.glow_sources()
	check(red.size() == 1 and green.size() == 1 and red[0][2].x > red[0][2].y and green[0][2].y > green[0][2].x, "shared particle frames cache each atlas separately, so a green mana substitution cannot inherit red light")
	world.object_lights.sync()
	check(world.object_lights.lamps.size() == 1 and world.object_lights.lamps[0].get_meta(ELAdventureObjectLights.INFERRED_GLOW, false), "object particle glow reuses the bounded map lamp pool and marks its existing PT owner")
	world.free()
	ELAdventureEffects._files.erase(key)
	ELAdventureEffects._order.erase(key)
	ELAdventureEffects._generations.erase(profile.id)

func _pool() -> void:
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.set_process(false)
	world.terrain = ELAdventureTerrain.new()
	world.add_child(world.terrain)
	world.terrain.material = ShaderMaterial.new()
	world.terrain.material.shader = load("res://src/render/adventure_terrain.gdshader")
	var model := ELModel.new()
	model.set_meta(ELAdventureObjectLights.SOURCES, [{"at": Vector3(0, 2, 0), "colour": Color(0.8, 0.25, 0.05), "range": 6.0, "energy": 1.0}])
	for i in 50:
		world.object_lights.remember(i, {"alive": true, "visible": true, "placed": true}, model, Transform3D(Basis.IDENTITY, Vector3(i * 3, 0, 0)))
	world.object_lights.sync()
	check(world.object_lights.lamps.size() == ELAdventureObjectLights.LIMIT, "a map with many sources creates only the bounded lamp pool")
	var ids := world.object_lights.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id())
	for i in 300:
		world.object_lights.enabled = i % 2 == 0
		world.object_lights.sync()
	check(ids == world.object_lights.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id()), "repeated lighting updates reuse the same nodes")
	check(world.object_lights.lamps.all(func(lamp: OmniLight3D) -> bool: return not lamp.visible), "disabled sources also stop their nearby illumination")
	world.object_lights.enabled = true
	for entry: Dictionary in world.object_lights.objects.values(): entry.item.visible = false
	world.object_lights.sync()
	check(world.object_lights.lamps.all(func(lamp: OmniLight3D) -> bool: return not lamp.visible), "script-hidden objects produce no light")
	for entry: Dictionary in world.object_lights.objects.values():
		entry.item.visible = true
		entry.item.alive = false
	world.object_lights.sync()
	check(world.object_lights.lamps.all(func(lamp: OmniLight3D) -> bool: return not lamp.visible), "dead map actors cannot retain a local lamp")
	model.free()
	world.free()

func _installed() -> void:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var paths: Dictionary = saved if saved is Dictionary else {}
	if paths.is_empty(): print("SKIP: original-asset checks require installed games in user://profiles.json")
	for edition: String in paths:
		var profile := ELProfile.new()
		if not profile.mount(edition, paths[edition]):
			print("SKIP: installed " + edition + " source-art checks")
			continue
		_windows(profile)
		var lighting := ELAdventureObjectLights.new()
		for sample: Array in [["1", "tebumash2"], ["10" if edition == "el1" else "7", "tebumash5"]]:
			var row: Dictionary = profile.table("NewBuildings")[sample[0]]
			var model := ELModel.new()
			var built := model.build(profile, row.Model, "TerrainObjects/" + row.Texture)
			lighting.dress(model, {"wave": ""})
			var sources: Array = model.get_meta(ELAdventureObjectLights.SOURCES, [])
			check(built and not sources.is_empty(), edition + ": the actual " + sample[1] + " opening maps to a source on its mesh")
			check(sources.all(func(source: Dictionary) -> bool: return (source.at as Vector3).is_finite() and (source.colour as Color).r > 0.0), edition + ": source positions and colours come from valid original geometry and pixels")
			var tracer := ELPathTracing.new()
			var part: MeshInstance3D = model.parts.base
			var look := tracer._surface(part)
			check((int(look.flags) & ELPathTracing.SURFACE_EMISSION) != 0 and (int(look.flags) & ELPathTracing.SURFACE_FULLBRIGHT) == 0 and look.emission_texture == part.material_override.emission_texture, edition + ": PT receives the per-pixel opening mask while the shop walls remain ordinary light receivers")
			tracer.free()
			model.free()
		if edition == "el1":
			var plain := ELModel.new()
			plain.build(profile, "ad101", "Creatures/SmBlackDestroyerA01")
			lighting.dress(plain, {"texture": "Creatures/SmBlackDestroyerA01", "unit": true})
			check((plain.get_meta(ELAdventureObjectLights.SOURCES, []) as Array).is_empty() and plain.parts.values().all(func(part: MeshInstance3D) -> bool: return not part.material_override is StandardMaterial3D or not part.material_override.emission_enabled), "the same-model plain steel Destroyer variant has no invented emission or lamp")
			plain.free()
			for row: Dictionary in profile.table("NewBuildings").values():
				if ELArchive.key(str(row.get("Model", ""))) not in ["tebumash3", "tebumash6", "tebumash9"]: continue
				var wave := ELAdventureArt.animated_texture_path(edition, row.Model, ELAdventureArt.animated_texture(row))
				var model := ELModel.new()
				var built := model.build(profile, row.Model, "TerrainObjects/" + row.Texture, "", wave)
				var original: StandardMaterial3D = model.parts.fx.material_override
				check(built and profile.texture(wave) != null and original.albedo_texture == profile.texture(wave), "EL1 " + str(row.Model) + " uses its actual Effects portal sheet instead of ordinary fallback art")
				lighting.dress(model, {"wave": wave})
				check(not (model.get_meta(ELAdventureObjectLights.SOURCES, []) as Array).is_empty() and model.parts.fx.material_override.emission_enabled, "EL1 " + str(row.Model) + " portal retains emission and a geometry-anchored local source")
				model.free()
		_registry(profile, lighting)
		var map := ELAdventureMap.new()
		map.profile = profile
		map.id = "lighting_test_" + edition
		map.width = 8
		map.height = 8
		map.terrain.resize(81)
		map.terrain.fill(8)
		for y in range(2, 6):
			for x in range(2, 6): map.terrain[y * 9 + x] = ELTileSet.LAVA_KIND
		var terrain := ELAdventureTerrain.new()
		root.add_child(terrain)
		check(terrain.build(map) and terrain.lava_emission != null and not terrain.lava_sources.is_empty(), edition + ": original lava tiles provide a shared emission mask and local sources")
		var mask := terrain.lava_emission.get_image()
		check(mask.get_pixel(0, 0).a == 0.0 and mask.get_pixel(3 * 8, 3 * 8).a > 0.9, edition + ": ordinary red ground emits nothing while the lava interior remains luminous")
		terrain.queue_free()
		lighting.free()
		await process_frame

func _actor_lifecycle() -> void:
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.set_process(false)
	var state := ELAdventureSession.new()
	state.map = ELAdventureMap.new()
	state.map.profile = ELProfile.new()
	state.map.profile.id = "el1"
	state.map.width = 4
	state.map.height = 4
	state.explored.resize(16)
	state.explored.fill(ELFog.bit(1))
	var visible := PackedByteArray()
	visible.resize(16)
	visible.fill(ELFog.bit(1))
	state.fog.visible = visible
	world.fog_session = state
	world.fog_player = 1
	var model := ELModel.new()
	world.add_child(model)
	model.set_meta(ELAdventureObjectLights.UNIT_SOURCE, true)
	model.set_meta(ELAdventureObjectLights.SOURCES, [{"at": Vector3(0, 1, 0), "colour": Color.GREEN, "range": 6.0, "energy": 0.9}])
	world.object_models[17] = model
	var item := {"uid": 17, "x": 1, "y": 1, "type": "hero", "alive": true, "visible": true, "placed": true}
	world.object_lights.remember(17, item, model, model.transform)
	world.object_lights.sync()
	var lamp: OmniLight3D = world.object_lights.lamps[0]
	check(lamp.visible, "an intrinsic actor source illuminates only while the real fog system shows its owner")
	model.position = Vector3(3, 0, -2)
	world.object_lights.sync()
	check(lamp.position.is_equal_approx(Vector3(3, 1, -2)), "walking moves an intrinsic source with the current actor transform")
	visible.fill(0)
	state.fog.visible = visible
	world.object_lights.sync()
	check(not lamp.visible and ELFog.object_state(state, 1, item) == ELFog.REMEMBERED, "remembered dynamic actors do not reveal themselves through retained light")
	visible.fill(ELFog.bit(1))
	state.fog.visible = visible
	world.fog_session = null
	model.hide()
	world.object_lights.sync()
	check(not lamp.visible and item.visible, "a hidden actor model emits no light even while its state remains visible and fog is disabled")
	model.show()
	world.object_lights.sync()
	check(lamp.visible, "showing the live actor restores its existing pooled source")
	model.free()
	world.object_lights.sync()
	check(not lamp.visible, "freeing an actor leaves no stale node reference or light at its last position")
	world.object_models.erase(17)
	world.free()

func _registry(profile: ELProfile, lighting: ELAdventureObjectLights) -> void:
	var models := {}
	var baked := ELAdventureBakedLight.new()
	var tracer := ELPathTracing.new()
	var total := 0
	var errors: Array[String] = []
	for key: String in ELAdventureObjectLights.SOURCE_REGISTRY.PATCHES:
		var bits := key.split("/")
		if bits[0] != profile.id: continue
		total += 1
		var shape := bits[1]
		var part_name := bits[2]
		var patch: Dictionary = ELAdventureObjectLights.SOURCE_REGISTRY.PATCHES[key]
		var skin := str(patch.get("category", "TerrainObjects/")) + bits[3]
		var identity := shape + "/" + skin
		if not models.has(identity):
			var model := ELModel.new()
			if not model.build(profile, shape, skin): errors.append(key + ": model failed")
			lighting.dress(model, {"texture": skin, "wave": "", "unit": bool(patch.get("unit", false))})
			baked.dress(model)
			models[identity] = model
		var model: ELModel = models[identity]
		var part: MeshInstance3D = model.parts.get(part_name)
		if part == null:
			errors.append(key + ": part missing")
			continue
		var base := ELAdventureBakedLight.base(part.material_override) as StandardMaterial3D
		if base == null or not base.emission_enabled: errors.append(key + ": source material missing")
		var sources: Array = model.get_meta(ELAdventureObjectLights.SOURCES, [])
		if not sources.any(func(source: Dictionary) -> bool: return source.get("part") == part_name): errors.append(key + ": no source on luminous geometry")
		var look := tracer._surface(part)
		if (int(look.get("flags", 0)) & ELPathTracing.SURFACE_EMISSION) == 0: errors.append(key + ": PT emission absent")
		if base != null and base.has_meta(ELFigure.AUTHORED_FULLBRIGHT) and ((int(look.get("flags", 0)) & ELPathTracing.SURFACE_UNLIT_SHADOWED) == 0 or not part.material_override is ShaderMaterial): errors.append(key + ": ordinary painted pixels are not scene-lit")
	check(errors.is_empty(), "%s: all %d verified source parts have masked emission and actual geometry-anchored light in both render paths" % [profile.id, total])
	for error: String in errors: print("SOURCE DETAIL: " + error)
	for model: ELModel in models.values(): model.free()
	tracer.free()

func _windows(profile: ELProfile) -> void:
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.set_process(false)
	var lights := world.object_lights
	var tracer := ELPathTracing.new()
	var cases := [["tebuca1", "greencastle00", "greencastle"], ["tebuca2", "redcastle00", "redcastle"],
		["tebuca3", "alpha/blackcastle00", "blackcastle"], ["tebuca4", "alpha/bluecastle00", "castle"]]
	var forts := ["alpha/guardtower00", "alpha/guardtower01"] if profile.id == "el1" else ["guardtowerred", "guardtowerblue", "guardtowergreen", "guardtowerblack"]
	for skin: String in forts:
		for level in range(1, 4): cases.append(["tebumagu%d" % level, skin, "level%d_fort" % level])
	for sample: Array in cases:
		var model := ELModel.new()
		var skin := "TerrainObjects/" + str(sample[1])
		var label := profile.id + " " + str(sample)
		if not model.build(profile, sample[0], skin):
			check(false, label + " builds")
			model.free()
			continue
		lights.dress(model, {"texture": skin})
		world.baked_light.dress(model)
		var part: MeshInstance3D = model.parts[sample[2]]
		var base := ELAdventureBakedLight.base(part.material_override) as StandardMaterial3D
		lights.remember(1, {}, model, Transform3D.IDENTITY)
		world.sync_time_of_day(0.1)
		lights.sync()
		var lit := lights.lamps.any(func(lamp: OmniLight3D) -> bool: return lamp.visible and lamp.light_energy > 0 and lamp.light_color.r > lamp.light_color.b)
		check(lit and base.emission_energy_multiplier == 1 and (tracer._surface(part).flags & ELPathTracing.SURFACE_NIGHT_WINDOWS) != 0, label + " warm mesh windows and lamp at night")
		world.sync_time_of_day(1.0)
		lights.sync()
		check(base.emission_energy_multiplier == 0 and lights.lamps.all(func(lamp: OmniLight3D) -> bool: return not lamp.visible), label + " windows off by day")
		model.free()
	tracer.free()
	world.free()
