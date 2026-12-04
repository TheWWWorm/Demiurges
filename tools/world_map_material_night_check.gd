extends SceneTree
## Installed-asset regression for passive shore/castle water and mounted Red Lords.
## godot --headless --path game --script ../tools/world_map_material_night_check.gd
## Optional: -- --el2=INSTALLATION --el1=INSTALLATION
var failures: Array[String] = []
var checks := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures.append(label)

func _run() -> void:
	var folder := "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"
	var first_folder := "C:/Program Files (x86)/Steam/steamapps/common/Etherlords"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--el2="): folder = arg.trim_prefix("--el2=")
		elif arg.begins_with("--el1="): first_folder = arg.trim_prefix("--el1=")
	var profile := ELProfile.new()
	if not profile.mount("el2", folder):
		check(false, profile.error); quit(1); return
	_heroes(profile)
	_shores(profile)
	_ships(profile)
	var first := ELProfile.new()
	if first.mount("el1", first_folder):
		_castle_water(first)
	else:
		check(false, first.error)
	if first.metal_masks != null: first.metal_masks.stop()
	if profile.metal_masks != null: profile.metal_masks.stop()
	print("World map material night: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

## The live castle-stage hook uses these four native PFX files, separately
## from wave14 mesh foam. Their white water and damaged-castle smoke must
## receive scene RGB gain without editing the shared atlas or alpha track.
func _castle_water(profile: ELProfile) -> void:
	var world := ELAdventureScene.new()
	world.environment = Environment.new()
	world.environment.set_meta(ELDayNight.LIGHT_GAIN, 1.0)
	root.add_child(world)
	world.set_process(false)
	var provider := ELAdventureEffects.new()
	world.add_child(provider)
	provider.build(profile, null, ELAdventureSession.new())
	provider.set_process(false)
	var snapshots := []
	for index in 4:
		var path := "BlueCastle.pfx" if index == 0 else "BlueCastleD%d.pfx" % index
		var file := ELAdventureEffects.particle_file(profile, path)
		check(file != null and file.error.is_empty(), path + " decodes from the installed archive")
		if file == null or not file.error.is_empty(): continue
		var used := 0
		for cell in file.cells.size() / 2: used |= 1 << file.cells.decode_u16(cell * 2)
		check(not file.additive and file.columns == 2 and file.rows == 2 and used == (5 if index == 0 else 13),
			path + " retains native alpha blending and the reviewed water/smoke cells")
		provider.start(path, {"file": path, "x": 0, "y": 0, "z": 0, "story": true}, 2.0, true)
		var effect: Dictionary = provider.effects.get(path, {})
		check(not effect.is_empty() and effect.node.multimesh.visible_instance_count > 0, path + " runs through the actual map effect path")
		if effect.is_empty(): continue
		var material := effect.node.material_override as ShaderMaterial
		var atlas := profile.texture("Effects/" + file.texture.get_basename())
		check(material.get_shader_parameter("scene_lit") == true and material.get_shader_parameter("glow_cells") == 0
			and material.get_shader_parameter("scene_light_gain") == Vector3.ONE and material.get_shader_parameter("glow") == 1.0,
			path + " uses passive daylight rather than emission")
		check(material.get_shader_parameter("atlas") == atlas and material.shader == ELAdventureEffects._shader(false)
			and material.get_shader_parameter("grid") == Vector2(2, 2), path + " preserves its native atlas, grid and blend shader")
		snapshots.append({"file": file, "alpha": file.alpha.duplicate(), "rgb": file.rgb.duplicate(),
			"atlas": atlas, "pixels": atlas.get_image().get_data(), "material": material})
	check(provider.glow_sources().is_empty(), "castle water and damaged-castle smoke create no raster or PT light")
	provider.set_enabled(false)
	check(provider.effects.values().all(func(effect: Dictionary) -> bool: return not effect.optional and effect.node.visible),
		"castle water remains an object effect when optional weather is disabled")
	var other := ELAdventureEffects.new()
	var day_material := other._material(snapshots[0].file, profile) if not snapshots.is_empty() else null
	world.environment.set_meta(ELDayNight.LIGHT_GAIN, 0.06)
	provider.sync_weather_light()
	check(not snapshots.is_empty() and snapshots.all(func(saved: Dictionary) -> bool:
		return (saved.material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(Vector3.ONE * 0.06)),
		"all live castle stages darken through the same scene-local night gain")
	check(day_material != null and day_material != snapshots[0].material and day_material.get_shader_parameter("scene_light_gain") == Vector3.ONE,
		"another map sharing the native castle atlas keeps its independent daylight")
	for frame in 180:
		world.environment.set_meta(ELDayNight.LIGHT_GAIN, 0.06 + float(frame) / 180.0)
		provider.sync_weather_light()
	check(provider._materials.size() == 2 and provider._weather_materials.size() == 2,
		"castle stages reuse two atlas materials throughout a running day/night cycle")
	check(snapshots.all(func(saved: Dictionary) -> bool:
		return saved.file.alpha == saved.alpha and saved.file.rgb == saved.rgb and saved.atlas.get_image().get_data() == saved.pixels),
		"night updates preserve native particle opacity, tint and shared atlas pixels")
	world.environment.remove_meta(ELDayNight.LIGHT_GAIN)
	provider.sync_weather_light()
	check(snapshots.all(func(saved: Dictionary) -> bool: return saved.material.get_shader_parameter("scene_light_gain") == Vector3.ONE),
		"disabling day/night restores authored castle-water daylight")
	provider.start("fire-control", {"file": "Voulcan2x2_1.pfx", "x": 0, "y": 0, "z": 0, "story": true}, 2.0, true)
	var fire: Dictionary = provider.effects.get("fire-control", {})
	check(not fire.is_empty() and fire.node.material_override.get_shader_parameter("glow_cells") == 7 and not provider.glow_sources().is_empty(),
		"native volcano fire still emits while the castle-water atlases remain passive")
	other.free()
	world.free()

func _heroes(profile: ELProfile) -> void:
	# Native third tier is already shaded and serves as a sibling control.
	for template: String in ["he708", "he709", "he710"]:
		var model := ELModel.new()
		model.idle_specials = false
		var skin := "Heroes/Alpha/smRedLord_3" if template == "he710" else "Heroes/Alpha/smRedLord_1_2"
		var built := model.build(profile, template, skin, "Heroes/RedTransport00")
		check(built, template + " builds with its installed rider and mount skins")
		if not built: model.free(); continue
		var rider := 0
		var mount := 0
		var unlit := 0
		var missing := 0
		for name: String in model.parts:
			var part: MeshInstance3D = model.parts[name]
			if part.mesh == null: continue
			var material := part.material_override as StandardMaterial3D
			if material == null or material.albedo_texture == null: missing += 1; continue
			if int(model.figures[name].texture_slot) == 2: mount += 1
			else: rider += 1
			if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or material.emission_enabled: unlit += 1
		check(rider > 0 and mount > 0 and missing == 0, template + " keeps both rider and mount geometry textured")
		check(unlit == 0 and not model.colourless, template + " ordinary rider and mount both respond to scene light")
		check(model.has_clip("cidle"), template + " keeps its native idle clip for the separate weapon effect callback")
		model.free()

func _shores(profile: ELProfile) -> void:
	var scene := ELAdventureScene.new()
	scene.map = ELAdventureMap.new()
	scene.map.profile = profile
	var tracer := ELPathTracing.new()
	for row_key: String in ["BeaconGreen", "BeaconBlue", "Dock", "GreenWStone_01"]:
		var table := "TerrObj" if row_key == "GreenWStone_01" else "AdditionalBuildings"
		var row: Dictionary = profile.table(table).get(row_key, {})
		check(not row.is_empty(), row_key + " has its installed object definition")
		if row.is_empty(): continue
		var definition := {"model": str(row.Model), "texture": "TerrainObjects/" + str(row.get("TextureName", row.get("Texture", ""))),
			"secondary": "", "wave": "TerrainObjects/" + ELAdventureArt.animated_texture(row), "unit": false, "row": row}
		var model := ELModel.new()
		model.idle_specials = false
		var built := scene._build_model(model, definition)
		check(built, row_key + " builds through the production map-material path")
		if not built: model.free(); continue
		var waves := 0
		for name: String in model.parts:
			var part: MeshInstance3D = model.parts[name]
			if part.mesh == null or int(model.figures[name].texture_slot) != 14: continue
			waves += 1
			var material := part.material_override as ShaderMaterial
			var source := ELAdventureBakedLight.base(part.material_override) as StandardMaterial3D
			check(material != null and source != null and source.has_meta("water_surface"), row_key + " reflective foam enters the map illumination path")
			if material == null or source == null: continue
			var pixels := source.albedo_texture.get_image().get_data()
			check(not source.emission_enabled and source.blend_mode == BaseMaterial3D.BLEND_MODE_MIX, row_key + " foam remains passive water, without additive emission")
			scene.sync_time_of_day(0.012)
			check(is_equal_approx(material.get_shader_parameter("time_of_day_gain"), 0.012), row_key + " foam receives midnight light")
			var fogged := scene._look_material(material, 0.3, false) as ShaderMaterial
			check(fogged != null and is_equal_approx(fogged.get_shader_parameter("time_of_day_gain"), 0.012), row_key + " remembered foam retains current illumination")
			for appearance: Material in [material, fogged]:
				part.material_override = appearance
				scene._shade(part, true)
				check(part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and (part.layers & ELAdventureTerrain.REFLECTION_LAYER) == 0,
					row_key + " foam casts no silhouette and stays out of planar reflections")
			part.material_override = material
			var surface := tracer._surface(part)
			check(not surface.is_empty() and (int(surface.flags) & ELPathTracing.SURFACE_UNLIT_SHADOWED) != 0 and (int(surface.flags) & ELPathTracing.SURFACE_EMISSION) == 0,
				row_key + " traced foam receives scene light without becoming an emitter")
			scene.sync_time_of_day(1.0)
			check(is_equal_approx(material.get_shader_parameter("time_of_day_gain"), 1.0) and source.albedo_texture.get_image().get_data() == pixels,
				row_key + " daylight restores the original foam and leaves shared pixels intact")
		check(waves > 0, row_key + " exercises actual authored wave geometry")
		model.free()
	tracer.free()
	scene.free()

func _ships(profile: ELProfile) -> void:
	var first := ELProfile.new()
	first.id = "el1"
	var second_map := ELAdventureMap.new()
	check(second_map.load_map(profile, "e2mission31_41_51"), "ship test loads a native second-game map")
	var actor := {}
	for item: Dictionary in second_map.objects:
		if item.group == "heroes": actor = item.duplicate(true); break
	check(not actor.is_empty(), "ship test uses an authored hero's runtime appearance")
	if actor.is_empty(): return
	actor.ship = true
	actor.visible = true
	actor.alive = true
	var art := ELAdventureArt.new(second_map)
	var living := art.resolve(actor)
	actor.type = "corpse"
	actor.alive = false
	var wreck := art.resolve(actor)
	check(living.model == "he551" and wreck.model == "tebuad552", "runtime ship and wreck resolve their distinct native models")
	for entry: Array in [["el2 ship",living,false,false], ["el2 wreck",wreck,false,false], ["el1 borrowed ship",living,true,false], ["el1 fallback ship",living,true,true]]:
		var scene := ELAdventureScene.new()
		scene.map = ELAdventureMap.new()
		scene.map.profile = first if entry[2] else profile
		scene._ship_profile = profile if entry[2] and not entry[3] else null
		var definition: Dictionary = entry[1].duplicate(true)
		definition.first_ship = entry[2]
		var model := ELModel.new()
		model.idle_specials = false
		check(scene._build_model(model,definition), entry[0] + " builds through its production ship path")
		var wrapped := 0
		var shaded := 0
		var preserved := true
		var traced := ELPathTracing.new()
		scene.sync_time_of_day(0.012)
		scene.baked_light.set_lights(PackedVector4Array([Vector4(0,4,0,10),Vector4(1,0.5,0.2,0)]))
		for part: MeshInstance3D in model.parts.values():
			if part.mesh == null: continue
			var material := part.material_override
			if material is ShaderMaterial and material.has_meta(ELAdventureBakedLight.BASE):
				wrapped += 1
				var source := ELAdventureBakedLight.base(material) as StandardMaterial3D
				var surface := traced._surface(part)
				preserved = preserved and source != null and not source.emission_enabled and source.albedo_color == Color.WHITE
				preserved = preserved and is_equal_approx(material.get_shader_parameter("time_of_day_gain"),0.012) and int(material.get_shader_parameter("local_light_count")) == 1
				preserved = preserved and not surface.is_empty() and surface.texture == source.albedo_texture and (int(surface.flags) & ELPathTracing.SURFACE_UNLIT_SHADOWED) != 0
			elif material is StandardMaterial3D and material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED: shaded += 1
		check(shaded > 0 if entry[3] else wrapped > 0, entry[0] + " has passive scene-lit surfaces")
		check(preserved, entry[0] + " retains authored pixels while receiving midnight, raster lamps and traced lighting")
		scene.sync_time_of_day(1.0)
		var day_restored := true
		for material: ShaderMaterial in scene.baked_light._shown: day_restored = day_restored and is_equal_approx(material.get_shader_parameter("time_of_day_gain"),1.0)
		check(day_restored, entry[0] + " restores original daytime gain")
		traced.free(); model.free(); scene.free()
