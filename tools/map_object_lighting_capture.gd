extends SceneTree
## Fixed-camera original-asset scenes, local illumination off/on at midnight.
## godot --path game --rendering-method forward_plus --rendering-driver vulkan --script ../tools/map_object_lighting_capture.gd -- --shots=<folder>
var folder := ""
var tracing := true
var expanded := false
var el2_actors_only := false
var final_el2 := false
var failures := 0

func _initialize() -> void: _run.call_deferred()

func _frames(count: int) -> void:
	for i in count: await process_frame

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
		if arg == "--raster": tracing = false
		if arg == "--expanded": expanded = true
		if arg == "--el2-actors":
			expanded = true
			el2_actors_only = true
		if arg == "--final-el2":
			expanded = true
			final_el2 = true
	if folder.is_empty(): folder = OS.get_user_data_dir().path_join("map_object_lighting")
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 800)
	AudioServer.set_bus_mute(0, true)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var paths: Dictionary = saved if saved is Dictionary else {}
	var records := []
	var samples := [{"id": "shop", "edition": "el1"}, {"id": "lava", "edition": "el2"}]
	if expanded:
		samples = [
			{"id": "el1-rune-shop", "edition": "el1", "model": "tebumash3", "skin": "commoncomponentshop02"},
			{"id": "el1-dungeon", "edition": "el1", "model": "tebuad21"},
			{"id": "el1-crystal-mine", "edition": "el1", "model": "tebumami1", "skin": "stonemines00"},
			{"id": "el1-frozen-flame", "edition": "el1", "model": "tebumami9"},
			{"id": "el2-dungeon", "edition": "el2", "model": "tebuad21", "skin": "dungeon01"},
			{"id": "el2-volcano", "edition": "el2", "model": "telarevo3"},
			{"id": "el2-recipe-crystal", "edition": "el2", "model": "tebuad150"},
			{"id": "el2-spellshop-fire", "edition": "el2", "model": "tebumash5"},
			{"id": "el1-intrinsic-actors", "edition": "el1", "actors": true},
			{"id": "el2-intrinsic-actors", "edition": "el2", "actors": true},
		]
	if el2_actors_only: samples = [{"id": "el2-intrinsic-actors", "edition": "el2", "actors": true}]
	if final_el2: samples = [{"id": "el2-recipe-crystal", "edition": "el2", "model": "tebuad150"}, {"id": "el2-intrinsic-actors", "edition": "el2", "actors": true}]
	for sample: Dictionary in samples:
		var profile := ELProfile.new()
		if not profile.mount(sample.edition, str(paths.get(sample.edition, ""))):
			printerr(profile.error)
			failures += 1
			continue
		var map := ELAdventureMap.new()
		map.profile = profile
		map.id = "object_light_capture_" + sample.id
		map.width = 16
		map.height = 16
		map.terrain.resize(17 * 17)
		map.terrain.fill(8 if sample.id in ["lava", "el2-volcano"] else 0)
		if sample.id == "lava":
			for y in range(3, 12):
				for x in range(8, 14): map.terrain[y * 17 + x] = ELTileSet.LAVA_KIND
		var world := ELAdventureScene.new()
		root.add_child(world)
		if not world.build(map):
			printerr(str(world.errors))
			world.queue_free()
			failures += 1
			continue
		var definition: Dictionary
		var at: Vector3
		if sample.get("actors", false):
			definition = {"model": "ad600", "texture": "Creatures/SmWallofIllusion00", "secondary": "", "wave": "", "unit": true, "row": {}}
			at = Vector3(7, 0, -11)
			if profile.id == "el2": at = Vector3(11, 0, -13)
		elif sample.has("model"):
			definition = _definition(profile, sample.model, sample.get("skin", ""))
			at = Vector3(16, 0, -16)
		elif sample.id == "shop":
			var row: Dictionary = profile.table("NewBuildings")["1"]
			definition = {"model": row.Model, "texture": "TerrainObjects/" + row.Texture, "secondary": "", "wave": "", "unit": false, "row": row}
			at = Vector3(15, 0, -16)
		else:
			var row: Dictionary = profile.table("TerrObj")["Red_Voulcan_1"]
			definition = {"model": row.Model, "texture": "TerrainObjects/" + row.TextureName, "secondary": "", "wave": "", "unit": false, "row": row}
			at = Vector3(14, 0, -14)
		var model := ELModel.new()
		world.add_child(model)
		if not world._build_model(model, definition): printerr(model.error)
		model.position = at
		model.apply_frame(0.0)
		model.set_process(false)
		var case_models: Array[ELModel] = [model]
		var actor_labels: Array[String] = ["Illusion Wall", "Force Wall", "Black Lord", "Destroyer · red cores", "Destroyer · plain steel", "Destroyer · green cores"]
		if sample.get("actors", false):
			world.object_models[1] = model
			var fixtures := [["ad407", "Creatures/SmBlueWall03"], ["he502", "Heroes/Alpha/BlackLord"], ["ad101", "Creatures/SmBlackDestroyerA00"], ["ad101", "Creatures/SmBlackDestroyerA01"], ["ad101", "Creatures/SmBlackDestroyerA02"]]
			if profile.id == "el2":
				fixtures[1] = ["ad600", "Creatures/SmWallofIllusion01"]
				actor_labels[2] = "Phantasmal Wall"
			for i in fixtures.size():
				var actor := ELModel.new()
				world.add_child(actor)
				world._build_model(actor, {"model": fixtures[i][0], "texture": fixtures[i][1], "secondary": "", "wave": "", "unit": true, "row": {}})
				actor.position = Vector3(7 + ((i + 1) % 3) * 9, 0, -11 - ((i + 1) / 3) * 10)
				if profile.id == "el2": actor.position = Vector3(11 + ((i + 1) % 3) * 4, 0, -13 - ((i + 1) / 3) * 5)
				actor.apply_frame(0.0)
				actor.set_process(false)
				world.object_models[i + 2] = actor
				world.object_lights.remember(i + 2, {"alive": true, "visible": true, "placed": true}, actor, actor.transform)
				case_models.append(actor)
		world.object_lights.remember(1, {"alive": true, "visible": true, "placed": true}, model, model.transform)
		var effects := ELAdventureEffects.new()
		world.add_child(effects)
		effects.build(profile, null, ELAdventureSession.new())
		effects.set_process(false)
		if expanded:
			var effect_paths: Array[String] = []
			var row: Dictionary = definition.get("row", {})
			if not str(row.get("Effect", "")).is_empty(): effect_paths.append(row.Effect)
			var spec: int = row.get("SpecEffect", 0)
			if ELAdventureEffects.SPEC_EFFECTS.has(spec): effect_paths.append(str(ELAdventureEffects.SPEC_EFFECTS[spec]) + ".pfx")
			if profile.id == "el1" and ELFirstMapPresentation.SPEC_EFFECTS.has(definition.get("key", "")): effect_paths.append(str(ELFirstMapPresentation.SPEC_EFFECTS[definition.key]) + ".pfx")
			if definition.get("table") != "Artefacts": effect_paths.append("BuildingsPFX/%s/Idle.pfx" % definition.model)
			for path: String in effect_paths:
				if not profile.archives.pfx.has(path): continue
				effects.start("source:" + path, {"file": path, "x": at.x, "y": -at.z, "z": at.y, "loops": -1}, 0.0, true)
				if effects.effects.has("source:" + path): effects._advance("source:" + path, 1.0)
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.fov = 48.0
		camera.position = Vector3(22, 8, -5) if sample.id == "shop" else Vector3(12, 12, 0)
		camera.look_at(Vector3(15, 1, -16) if sample.id == "shop" else Vector3(18, 0, -14))
		if expanded:
			var box := AABB()
			var initialized := false
			for figure: ELModel in case_models:
				for part: MeshInstance3D in figure.parts.values():
					if part.mesh == null: continue
					var part_bounds: AABB = part.global_transform * part.get_aabb()
					box = box.merge(part_bounds) if initialized else part_bounds
					initialized = true
			var center := box.get_center()
			var extent := maxf(box.size.x, maxf(box.size.y, box.size.z))
			var framing := 1.7 if sample.get("actors", false) and profile.id == "el2" else 2.2
			camera.position = center + Vector3(0.7, 0.7, 1.3).normalized() * maxf(8.0, extent * framing)
			camera.look_at(center)
		camera.environment = world.environment
		camera.make_current()
		world.object_lights.sync()
		var cycle := ELDayNight.new()
		cycle.scene_light = func() -> Dictionary: return {"light": world.sun, "environment": world.environment, "sync": world.sync_sun_direction}
		cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
		world.sync_time_of_day(ELDayNight.NIGHT_AMBIENT)
		effects.sync_weather_light()
		var tracer := ELPathTracing.new()
		var settings := ELSettings.new()
		settings.values.path_tracing = tracing
		settings.values.light_bounces = 2
		tracer.settings = settings
		root.add_child(tracer)
		tracer.register(camera, world, world.sun, world.environment)
		tracer.set_enabled(tracing)
		await _frames(180)
		if sample.get("actors", false):
			var captions := CanvasLayer.new()
			world.add_child(captions)
			for i in case_models.size():
				var label := Label.new()
				label.text = actor_labels[i]
				label.add_theme_font_size_override("font_size", 16)
				label.add_theme_color_override("font_shadow_color", Color.BLACK)
				label.position = camera.unproject_position(case_models[i].global_position) + Vector2(-60, 16)
				captions.add_child(label)
		if tracing and not tracer._committed:
			printerr("PT did not activate: " + tracer.failure_report)
			failures += 1
		var record := sample.duplicate()
		record.path_tracing = tracer._committed
		record.test_scene = true
		for lit in [false, true]:
			world.object_lights.enabled = lit
			world.object_lights.sync()
			# Keep the native source sprites visible in both views; this pair
			# isolates their added nearby illumination, including PT particle
			# sources whose raster proxies share the bounded map lamp pool.
			tracer._adventure_effects.assign(ELAdventureEffects.scene_providers(world) if lit else [])
			await _frames(120)
			await RenderingServer.frame_post_draw
			var suffix := "on" if lit else "off"
			var file := folder.path_join(sample.id + "-" + suffix + ".png")
			root.get_texture().get_image().save_png(file)
			record[suffix] = file
			print("CAPTURE: " + file)
		print("LIGHTS: %s %d sources, %d lamps" % [sample.id, world.object_lights.objects.size() + world.object_lights.lava.size(), world.object_lights.lamps.size()])
		records.append(record)
		tracer.set_enabled(false)
		tracer.queue_free()
		cycle.free()
		world.queue_free()
		await _frames(3)
	var output := FileAccess.open(folder.path_join("comparisons.json"), FileAccess.WRITE)
	output.store_string(JSON.stringify(records, "\t"))
	output.close()
	quit(0 if failures == 0 else 1)

func _definition(profile: ELProfile, model: String, skin: String) -> Dictionary:
	for table: String in ["AdditionalBuildings", "Buildings", "TerrObj", "ResourceMine", "ResourceCut", "ManaNodes", "Artefacts", "GlobalSpellCut", "NewBuildings"]:
		for key: String in profile.table(table):
			var row: Dictionary = profile.table(table)[key]
			if ELArchive.key(str(row.get("Model", ""))) != model: continue
			var texture := str(row.get("TextureName", row.get("Texture", "")))
			if not skin.is_empty() and ELArchive.key(texture).get_file().trim_suffix(".mmp") != skin: continue
			var secondary := str(row.get("SecTexture", ""))
			return {"model": row.Model, "texture": "TerrainObjects/" + texture, "secondary": "TerrainObjects/" + secondary if not secondary.is_empty() else "",
				"wave": ELAdventureArt.animated_texture_path(profile.id, row.Model, ELAdventureArt.animated_texture(row)), "unit": false, "row": row, "table": table, "key": key}
	printerr("No source definition for " + profile.id + ":" + model + ":" + skin)
	return {}
