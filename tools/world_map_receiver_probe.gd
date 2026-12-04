extends SceneTree
## Controlled native-asset layout, not a shipped campaign placement. The real
## map terrain, scenery builder, bounded lamp pool and actor-idle providers are
## used unchanged. A midnight off/on pair isolates nearby source illumination.
## --edition=el1|el2 --case=receivers|actor --mode=raster|pt|both --shots=<folder>
## --check-only builds/validates without a renderer; --require-response is for
## the fixed raster receiver path, not for documenting the initial failure.
var edition := "el1"
var case_name := "receivers"
var mode := "both"
var folder := ""
var report_path := ""
var check_only := false
var require_response := false
var failures := 0
var settings := ELSettings.new()
var world: ELAdventureScene
var camera: Camera3D
var cycle: ELDayNight
var tracer: ELPathTracing
var effects: ELAdventureEffects
var presentation: ELFirstMapPresentation
var models: Array[ELModel] = []
var labels: Array[String] = []
var ground_points: Array[Vector3] = []
var report := {"scope": "Controlled native map terrain/model layout; actual production source paths. Not a campaign screenshot or a performance benchmark.", "checks": [], "captures": [], "metrics": []}

func _initialize() -> void: _run.call_deferred()

func _check(ok: bool, message: String) -> void:
	report.checks.append({"ok": ok, "message": message})
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _frames(count: int) -> void:
	for i in count: await process_frame

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--edition="): edition = arg.trim_prefix("--edition=")
		elif arg.begins_with("--case="): case_name = arg.trim_prefix("--case=")
		elif arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		elif arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
		elif arg.begins_with("--report="): report_path = arg.trim_prefix("--report=")
		elif arg == "--check-only": check_only = true
		elif arg == "--require-response": require_response = true
	if folder.is_empty(): folder = ProjectSettings.globalize_path("res://../build/world-map-lighting/receiver-probe/" + edition + "-" + case_name)
	DirAccess.make_dir_recursive_absolute(folder)
	if report_path.is_empty(): report_path = folder.path_join("report.json")
	root.size = Vector2i(1280, 800)
	AudioServer.set_bus_mute(0, true)
	settings.values.path_tracing = false
	settings.values.spell_light = true
	settings.values.bloom = false
	settings.values.light_bounces = 2
	ELEffectLook.use(settings.values)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var paths: Dictionary = saved if saved is Dictionary else {}
	var profile := ELProfile.new()
	_check(profile.mount(edition, str(paths.get(edition, ""))), "Mounted " + edition + " assets: " + profile.error)
	if failures > 0:
		_finish()
		return
	var map := ELAdventureMap.new()
	map.profile = profile
	map.id = "controlled_receiver_probe"
	map.width = 40
	map.height = 32
	map.terrain.resize((map.width + 1) * (map.height + 1))
	map.terrain.fill(0)
	world = ELAdventureScene.new()
	root.add_child(world)
	_check(world.build(map), "Built actual ELAdventureTerrain: " + str(world.errors))
	world.set_process(false)
	world.tree_wind.set_enabled(false)
	world.object_lights.set_process(false)
	if case_name == "actor": _actors(profile)
	else: _receivers(profile)
	camera = Camera3D.new()
	world.add_child(camera)
	camera.fov = 43.0
	camera.position = Vector3(43, 26, 17) if case_name == "receivers" else Vector3(41, 20, 10)
	camera.look_at(Vector3(30, 2.8, -27) if case_name == "receivers" else Vector3(38, 1, -24))
	camera.environment = world.environment
	camera.make_current()
	cycle = ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return {"light": world.sun, "environment": world.environment,
		"sync": world.sync_sun_direction, "time_of_day": world.sync_time_of_day}
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	if effects != null: effects.sync_weather_light()
	_set_sources(true)
	report.merge({"edition": edition, "case": case_name, "resolution": [root.size.x, root.size.y], "phase": cycle.phase,
		"gain": world._time_of_day_gain, "ambient": world.environment.ambient_light_energy, "sun": world.sun.light_energy,
		"camera": _transform(camera.global_transform), "native_models": labels, "material_state": _material_state(),
		"source_hashes": _hashes(), "ground_points": ground_points.map(func(v: Vector3) -> Array: return [v.x, v.y, v.z]),
		"wind": "frozen at original pose", "source_state": _source_state(), "check_only": check_only})
	print("PERF_START " + JSON.stringify({"pid": OS.get_process_id(), "scope": "receiver correctness probe, not performance"}))
	if check_only:
		_finish()
		return
	tracer = ELPathTracing.new()
	tracer.settings = settings
	root.add_child(tracer)
	tracer.register(camera, world, world.sun, world.environment)
	var images := {}
	for traced: bool in ([false, true] if mode == "both" else [mode == "pt"]):
		var renderer := "pt" if traced else "raster"
		tracer.set_enabled(traced)
		await _frames(180 if traced else 15)
		_check(tracer.traced() == traced, renderer + " uses requested renderer")
		if tracer.traced() != traced: continue
		for lit: bool in [false, true]:
			_set_sources(lit)
			# Frozen native sprites remain visible in both images. Only their
			# actual source contributions are toggled. PT owns its own glow list.
			tracer._adventure_effects.assign(ELAdventureEffects.scene_providers(world) if lit else [])
			if traced: tracer._effect.history_reset = true
			await _frames(120 if traced else 12)
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			var key := renderer + ("-on" if lit else "-off")
			images[key] = shot
			var file := folder.path_join(key + ".png")
			shot.save_png(file)
			report.captures.append({"mode": renderer, "sources": lit, "file": file, "source_state": _source_state(),
				"traced": tracer.traced(), "terrain_gain": world.terrain.material.get_shader_parameter("time_of_day_gain"),
				"traced_lighting": world.terrain.material.get_shader_parameter("traced_lighting"), "material_state": _material_state()})
			print("CAPTURE: " + file)
		if images.has(renderer + "-off") and images.has(renderer + "-on"):
			for i in ground_points.size():
				var image: Image = images[renderer + "-off"]
				var logical := camera.unproject_position(ground_points[i])
				var logical_size := camera.get_viewport().get_visible_rect().size
				var point := Vector2i(logical * Vector2(image.get_size()) / logical_size)
				var metric := _difference(image, images[renderer + "-on"], "ground-" + str(i), renderer, null, point)
				metric.logical_point = [logical.x, logical.y]
				metric.logical_size = [logical_size.x, logical_size.y]
				metric.image_point = [point.x, point.y]
				report.metrics.append(metric)
	# Raster-only silhouette masks identify receiver pixels without adding a
	# measurement material to the off/on pictures. Three-pixel erosion avoids
	# AA and cutout boundaries. Their hashes/paths make this mask reviewable.
	if case_name == "receivers":
		tracer.set_enabled(false)
		for i in models.size():
			var mask := await _receiver_mask(i)
			mask.save_png(folder.path_join("mask-" + str(i) + ".png"))
			for renderer: String in ["raster", "pt"]:
				if not images.has(renderer + "-off") or not images.has(renderer + "-on"): continue
				var measured := _difference(images[renderer + "-off"], images[renderer + "-on"], labels[i], renderer, mask)
				report.metrics.append(measured)
				_check(int(measured.pixels) > 100, renderer + " " + labels[i] + " has a useful receiver silhouette")
				if require_response: _check(float(measured.mean_delta) > 0.005, renderer + " " + labels[i] + " receives local light")
	_finish()

func _receivers(profile: ELProfile) -> void:
	var fixtures := [["rock_1", Vector3(19, 0, -29), Vector3(19, 5, -19)],
		["GreenForest01", Vector3(42, 0, -29), Vector3(42, 4, -23)]]
	for i in fixtures.size():
		var row: Dictionary = profile.table("TerrObj").get(fixtures[i][0], {})
		_check(not row.is_empty(), "Native receiver definition " + str(fixtures[i][0]) + " exists")
		if row.is_empty(): continue
		var definition := {"model": row.Model, "texture": "TerrainObjects/" + str(row.get("TextureName", row.get("Texture", ""))),
			"secondary": "", "wave": "", "unit": false, "row": row}
		var model := _model(profile, definition, fixtures[i][1], i + 1)
		var wrapped := 0
		for part: MeshInstance3D in model.parts.values():
			if ELTreeWind.base(part.material_override).has_meta(ELAdventureBakedLight.BASE): wrapped += 1
		_check(wrapped > 0, str(row.Model) + " uses its native painted Magic receiver")
		world.object_lights.objects[100 + i] = {"item": {"alive": true, "visible": true, "placed": true}, "unit": false,
			"placement": Transform3D.IDENTITY, "sources": [{"at": fixtures[i][2], "colour": Color.WHITE, "energy": 2.0, "range": 20.0}]}
		ground_points.append((fixtures[i][2] as Vector3) * Vector3(1, 0, 1) + Vector3(2, 0, 2))

func _actors(profile: ELProfile) -> void:
	var state := ELAdventureSession.new()
	presentation = ELFirstMapPresentation.new()
	world.add_child(presentation)
	presentation.set_process(false)
	presentation.profile = profile
	presentation.state = state
	presentation.world = world
	presentation.second = profile.id == "el2"
	effects = ELAdventureEffects.new()
	(world if presentation.second else presentation).add_child(effects)
	effects.build(profile, settings, state)
	effects.set_process(false)
	presentation.effects = effects
	var fixtures := [["ad417", "Creatures/SmBlueElemental01"], ["ad101", "Creatures/SmBlackDestroyerA00"], ["ad101", "Creatures/SmBlackDestroyerA01"]]
	for i in fixtures.size():
		var uid := i + 1
		var at := Vector3(18 + i * 20, 0, -25)
		var item := {"uid": uid, "alive": true, "placed": true, "visible": true, "type": "monster", "group": "np_heroes", "name": fixtures[i][0]}
		state.objects[uid] = item
		var model := _model(profile, {"model": fixtures[i][0], "texture": fixtures[i][1], "secondary": "", "wave": "", "unit": true, "row": {}}, at, uid)
		model.play("cidle")
		model.set_process(false)
		world.actors[uid] = model
		if i == 0:
			presentation._connect_model(uid)
			var name := "actor_idle:%d" % uid
			var effect: Dictionary = effects.effects.get(name, {})
			_check(not effect.is_empty(), "Fire Elemental starts native anchored Idle particles")
			if not effect.is_empty():
				var file: ELParticleFile = effect.file
				var best_frame := 0
				var biggest := -1
				for frame in file.frames:
					var count: int = file.starts[frame + 1] - file.starts[frame]
					if count > biggest:
						biggest = count
						best_frame = frame
				var positive := false
				var candidates: Array[int] = [best_frame]
				for frame in file.frames:
					if frame != best_frame: candidates.append(frame)
				for frame in candidates:
					effect.elapsed = float(frame) / ELParticleFile.FPS + 0.0001
					effects._advance(name, 0.0)
					for glow: Array in effects.glow_sources(true):
						if (glow[2] as Vector3).length_squared() > 0.000001: positive = true
					if positive:
						report.native_idle_frame = frame
						break
				_check(positive, "Native actor frame supplies positive glow")
		ground_points.append(at + Vector3(0, 0, 3))
	_check(models[1].get_meta(ELAdventureObjectLights.SOURCES, []).size() > 0, "Red Destroyer has verified intrinsic source")
	_check(models[2].get_meta(ELAdventureObjectLights.SOURCES, []).is_empty(), "Plain-steel Destroyer remains an ordinary nonemitter")

func _model(profile: ELProfile, definition: Dictionary, at: Vector3, uid: int) -> ELModel:
	var model := ELModel.new()
	world.add_child(model)
	_check(world._build_model(model, definition), str(definition.model) + " builds: " + model.error)
	model.position = at
	model.apply_frame(0.0)
	model.set_process(false)
	models.append(model)
	labels.append(profile.id + ":" + str(definition.model) + ":" + str(definition.texture))
	world.object_models[uid] = model
	world.object_lights.remember(uid, {"alive": true, "placed": true, "visible": true}, model, model.transform)
	return model

func _set_sources(on: bool) -> void:
	world.object_lights.enabled = on
	ELEffectLook.spell_light = on
	if effects != null:
		for i in 12: effects._step_glow_lights(0.2)
	world.object_lights.sync()

func _receiver_mask(index: int) -> Image:
	world.terrain.hide()
	world.environment.glow_enabled = false
	for model: ELModel in models: model.hide()
	var model := models[index]
	model.show()
	var saved := {}
	for part: MeshInstance3D in model.parts.values():
		if part.mesh == null: continue
		var base := ELAdventureBakedLight.base(ELTreeWind.base(part.material_override)) as StandardMaterial3D
		if base == null: continue
		saved[part] = part.material_override
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = base.cull_mode
		material.transparency = base.transparency
		material.alpha_scissor_threshold = base.alpha_scissor_threshold
		material.uv1_scale = base.uv1_scale
		material.uv1_offset = base.uv1_offset
		material.texture_repeat = base.texture_repeat
		if base.albedo_texture != null:
			var alpha := base.albedo_texture.get_image().duplicate() as Image
			if alpha.is_compressed(): alpha.decompress()
			alpha.convert(Image.FORMAT_RGBA8)
			for y in alpha.get_height():
				for x in alpha.get_width(): alpha.set_pixel(x, y, Color(1, 1, 1, alpha.get_pixel(x, y).a))
			alpha.generate_mipmaps()
			material.albedo_texture = ImageTexture.create_from_image(alpha)
		part.material_override = material
	await _frames(5)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	for part: MeshInstance3D in saved: part.material_override = saved[part]
	model.hide()
	return image

func _difference(off: Image, on: Image, label: String, renderer: String, mask: Image = null, center := Vector2i.ZERO) -> Dictionary:
	var count := 0
	var before := 0.0
	var after := 0.0
	var changed := 0
	var low := Vector2i(3, 3) if mask != null else Vector2i(maxi(3, center.x - 8), maxi(3, center.y - 8))
	var high := off.get_size() - Vector2i(3, 3) if mask != null else Vector2i(mini(off.get_width() - 3, center.x + 9), mini(off.get_height() - 3, center.y + 9))
	for y in range(low.y, high.y):
		for x in range(low.x, high.x):
			if mask == null:
				if Vector2i(x, y).distance_squared_to(center) > 64: continue
			else:
				if mask.get_pixel(x, y).r < 0.95: continue
				var inside := true
				for dy in [-3, 0, 3]:
					for dx in [-3, 0, 3]:
						if mask.get_pixel(x + dx, y + dy).r < 0.95: inside = false
				if not inside: continue
			var a := off.get_pixel(x, y)
			var b := on.get_pixel(x, y)
			var la := a.r * 0.2126 + a.g * 0.7152 + a.b * 0.0722
			var lb := b.r * 0.2126 + b.g * 0.7152 + b.b * 0.0722
			before += la
			after += lb
			if lb - la > 0.005: changed += 1
			count += 1
	return {"label": label, "mode": renderer, "pixels": count, "mean_off": before / maxi(count, 1), "mean_on": after / maxi(count, 1),
		"mean_delta": (after - before) / maxi(count, 1), "brightened_pixels": changed, "metric_space": "display RGB Rec.709 luminance", "mask": "eroded native receiver silhouette" if mask != null else "8-pixel circle at declared ground position"}

func _material_state() -> Array:
	var result := []
	for i in models.size():
		for name: String in models[i].parts:
			var part: MeshInstance3D = models[i].parts[name]
			var shown := part.material_override
			var wind := ELTreeWind.moving(shown)
			var unwrapped := ELTreeWind.base(shown)
			var baked := unwrapped != null and unwrapped.has_meta(ELAdventureBakedLight.BASE)
			var source := ELAdventureBakedLight.base(unwrapped) as StandardMaterial3D
			result.append({"model": labels[i], "part": name, "baked": baked, "wind": wind,
				"gain": (shown as ShaderMaterial).get_shader_parameter("time_of_day_gain") if baked else null,
				"local_light_count": (shown as ShaderMaterial).get_shader_parameter("local_light_count") if baked else null,
				"emission": source.emission_enabled if source != null else false,
				"fullbright": source.has_meta(ELFigure.AUTHORED_FULLBRIGHT) if source != null else false})
	return result

func _source_state() -> Dictionary:
	var lit := 0
	for lamp: OmniLight3D in world.object_lights.lamps:
		if lamp.visible: lit += 1
	return {"pooled_lamps": world.object_lights.lamps.size(), "visible_pool_lamps": lit,
		"registered_receivers": world.baked_light._shown.size(), "receiver_material_updates": world.baked_light.light_updates,
		"terrain_object_lights": world.terrain.material.get_shader_parameter("object_light_count"),
		"native_actor_glows": effects.glow_sources(true).size() if effects != null else 0,
		"native_raster_actor_lamps": effects._glow_lights.lit() if effects != null and effects._glow_lights != null else 0}

func _hashes() -> Dictionary:
	var result := {}
	for path: String in ["adventure_baked_light", "adventure_scene", "adventure_object_lights", "adventure_effects", "first_map_presentation", "day_night", "path_tracing", "path_trace_shaders", "tree_wind"]:
		var script := load("res://src/render/" + path + ".gd") as Script
		result[path] = script.source_code.sha256_text()
	result.terrain_shader = (load("res://src/render/adventure_terrain.gdshader") as Shader).code.sha256_text()
	return result

func _transform(value: Transform3D) -> Array:
	var result := []
	for v: Vector3 in [value.basis.x, value.basis.y, value.basis.z, value.origin]: result.append([v.x, v.y, v.z])
	return result

func _finish() -> void:
	report.failures = failures
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
	if tracer != null:
		tracer.set_enabled(false)
		tracer.free()
	if cycle != null: cycle.free()
	if world != null: world.free()
	print("RECEIVER_PROBE " + JSON.stringify({"failures": failures, "report": report_path}))
	quit(0 if failures == 0 else 1)
