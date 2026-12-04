extends SceneTree
## Every installed CombatSceneDB arena, both render paths, plus four actual
## sky-only bearings. Uses isolated APPDATA; writes no player preferences.
## --manifest-only, --only=el2-red-001, --out=<absolute folder>.
## --heroes=<fixture JSON> --pair=<id> verifies native nonemitting heroes;
## --battle-only skips the four sky-only bearings for focused comparisons.
## --raster-only skips PT; --phases=day,evening,night selects settled times.
const ALL_TIME_STAGES := [
	{"name": "day", "phase": 0.5, "preview": 1},
	{"name": "golden", "phase": 0.70, "preview": 0},
	{"name": "evening", "phase": 0.75, "preview": 2},
	{"name": "mid-evening", "phase": 0.78, "preview": 0},
	{"name": "night", "phase": 0.0, "preview": 3},
]
var view: Node
var folder := ProjectSettings.globalize_path("res://../build/night-lighting-full-arena")
var only := PackedStringArray()
var manifest_only := false
var catalog: Array[Dictionary] = []
var results: Array = []
var failures: Array[String] = []
var hero_fixture := ""
var hero_pairs: Dictionary = {}
var pair_id := ""
var battle_only := false
var battle_modes: Array[String] = ["raster", "pt"]
var sky_style := -1
var time_stages := [ALL_TIME_STAGES[0], ALL_TIME_STAGES[4]]

func _initialize() -> void: _run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		if view != null: view.ai_clock = -1000.0
		await process_frame

func _write(name: String, data: Variant) -> void:
	var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(data, "\t"))

func _catalog(profiles: Dictionary) -> void:
	var totals := {}
	var skipped := []
	for edition: String in ["el1", "el2"]:
		if not profiles.has(edition):
			failures.append("Missing installed edition " + edition)
			continue
		var definitions: Dictionary = profiles[edition].table("CombatSceneDB")
		var ids := definitions.keys()
		ids.sort()
		totals[edition] = {"definitions": ids.size(), "arenas": 0, "outdoors": 0, "exempt": 0}
		for id: String in ids:
			var definition: Dictionary = definitions[id]
			if not definition.has("SurfaceFigure"):
				skipped.append({"edition": edition, "id": id, "reason": "not an arena definition"})
				continue
			var outdoor := ELDayNight.outdoor_arena(id)
			catalog.append({"id": edition + "-" + id.to_lower().replace(".", "-"), "edition": edition, "scene": id,
				"outdoor": outdoor, "exemption": "" if outdoor else "enclosed hall or Ether plane",
				"background": definition.get("Background", ""), "clouds": definition.get("BackGroundLayer", ""),
				"overlay": definition.get("BackGroundOverlay", ""), "objects": definition.get("Objects", []),
				"textures": definition.get("Textures", [])})
			totals[edition].arenas += 1
			totals[edition]["outdoors" if outdoor else "exempt"] += 1
	_write("manifest.json", {"totals": totals, "total": catalog.size(), "arenas": catalog, "skipped": skipped,
		"lighting_settings": {"night_ambient_fraction": ELDayNight.ARENA_NIGHT_AMBIENT,
			"moon_directional_energy_fraction": ELDayNight.ARENA_MOON_ENERGY,
			"moon_azimuth_offset_degrees": rad_to_deg(ELDayNight.MOON_AZIMUTH),
			"moon_elevation_scale": ELDayNight.MOON_ELEVATION_SCALE,
			"day_preview_phase": ELDayNight.PREVIEW_PHASES[1], "night_preview_phase": ELDayNight.PREVIEW_PHASES[3],
			"sky_gain_curve": "scene_gain * pow(clamp(max(scene_gain), 0, 1), %s)" % ELArena.SKY_EXPOSURE_POWER},
		"capture_configuration": {"renderer": "Forward+ Vulkan", "battle_modes": battle_modes,
			"night_fire_count": ELArenaNightLights.COUNT,
			"sky_style_override": sky_style,
			"time_stages": time_stages,
			"sky_bearings_degrees": [] if battle_only else [0, 90, 180, 270], "sharpening": 1, "gamma": 0.0,
			"hero_fixture": hero_fixture, "hero_pair": pair_id, "native_hero_effects_enabled": true,
			"shadows": true, "enhanced_water": true, "auto_camera": false},
		"arena_source_sha256": FileAccess.get_sha256("res://src/render/arena.gd"),
		"sky_shader_sha256": FileAccess.get_sha256("res://src/render/arena_backdrop.gdshader"),
		"sky_palette_shader_sha256": FileAccess.get_sha256("res://src/render/arena_sky_palette.gdshaderinc"),
		"sky_mask_manifest_sha256": FileAccess.get_sha256("res://assets/sky_masks/mask_manifest.json"),
		"fire_source_sha256": FileAccess.get_sha256("res://src/render/arena_night_lights.gd"),
		"fire_shader_sha256": FileAccess.get_sha256("res://src/render/arena_night_fire.gdshader"),
		"day_night_source_sha256": FileAccess.get_sha256("res://src/render/day_night.gd"),
		"audit_source_sha256": FileAccess.get_sha256("res://../tools/all_arena_night_audit.gd")})
	print("MANIFEST: ", JSON.stringify(totals), " total=", catalog.size())

func _run() -> void:
	var phase_selection := ""
	var phases_given := false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--manifest-only": manifest_only = true
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=").split(",", false)
		if arg.begins_with("--out="): folder = arg.trim_prefix("--out=")
		if arg.begins_with("--heroes="): hero_fixture = arg.trim_prefix("--heroes=")
		if arg.begins_with("--pair="): pair_id = arg.trim_prefix("--pair=")
		if arg == "--battle-only": battle_only = true
		if arg == "--raster-only": battle_modes = ["raster"]
		if arg.begins_with("--sky-style="): sky_style = int(arg.trim_prefix("--sky-style="))
		if arg == "--time-stages": time_stages = ALL_TIME_STAGES.duplicate(true)
		if arg.begins_with("--phases="):
			phases_given = true
			phase_selection = arg.trim_prefix("--phases=")
	if phases_given:
		time_stages = []
		var selected := []
		for phase_name: String in phase_selection.split(",", true):
			var matches := ALL_TIME_STAGES.filter(func(stage: Dictionary) -> bool: return stage.name == phase_name)
			if matches.size() != 1 or phase_name in selected:
				printerr("Unknown, empty or duplicate phase: ", phase_name)
				quit(1)
				return
			selected.append(phase_name)
			time_stages.append(matches[0])
	DirAccess.make_dir_recursive_absolute(folder)
	if not hero_fixture.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(hero_fixture))
		if not parsed is Dictionary:
			printerr("Invalid hero fixture: ", hero_fixture)
			quit(1)
			return
		hero_pairs = parsed
	if manifest_only:
		var locations: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		var profiles := {}
		if locations is Dictionary:
			for edition: String in ["el1", "el2"]:
				var profile := ELProfile.new()
				if locations.has(edition) and profile.mount(edition, locations[edition]): profiles[edition] = profile
		_catalog(profiles)
		quit(0 if failures.is_empty() else 1)
		return
	if DisplayServer.get_name() == "headless":
		printerr("Image capture needs a rendering display; use --manifest-only for a headless catalog.")
		quit(1)
		return
	if "pt" in battle_modes and not ELPathTracing.available():
		printerr("Full audit needs Forward+ Vulkan and hardware path tracing.")
		quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	_catalog(view.profiles)
	var previous: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("results.json"))) if FileAccess.file_exists(folder.path_join("results.json")) else null
	if previous is Dictionary and previous.get("arenas") is Array: results = previous.arenas
	view.settings.values.sharpening = 1
	view.settings.values.gamma = 0.0
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 1
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view.settings.values.shadows = true
	view.settings.values.soft_shadows = true
	view.settings.values.enhanced_water = true
	view.settings.values.path_tracing = false
	for sample: Dictionary in catalog:
		if not only.is_empty() and sample.id not in only: continue
		print("BEGIN ARENA: ", sample.id)
		view.set_process(true)
		view.settings.values.day_night_preview = 1
		view.settings.values.day_night_cycle = true
		view.path_tracing.set_enabled(false)
		var options := {"arena": sample.scene}
		var selected_pair := {}
		if not hero_fixture.is_empty():
			for candidate: Dictionary in hero_pairs.get(sample.edition, []):
				if pair_id.is_empty() or candidate.id == pair_id:
					selected_pair = candidate
					break
			if selected_pair.is_empty() or selected_pair.get("players", []).size() != 2:
				failures.append(sample.id + ": missing hero pair " + pair_id)
				continue
			options.players = selected_pair.players
		view._start(sample.edition, options)
		if sky_style >= 0: view.arena.set_sky_style(sky_style)
		view.menu.hide()
		view._hide_front_menu()
		await _frames(45)
		view.set_process(false)
		if not hero_fixture.is_empty():
			# Use a reproducible native idle pose across phases and separate runs.
			for model: ELModel in view.models.values():
				model.play("cidle")
				model.frame = minf(12.0, model.clip_frames() - 1.0)
				model.apply_frame(model.frame)
				model.set_process(false)
		if view.arena.scene_id != sample.scene or not view.arena.errors.is_empty():
			failures.append(sample.id + ": arena build failed")
			continue
		var record := sample.duplicate(true)
		record.hero_pair = selected_pair
		record.heroes = _hero_state()
		if not hero_fixture.is_empty() and not record.heroes.no_hero_light:
			failures.append(sample.id + ": fixture contains a glowing hero")
		record.captures = []
		record.materials = _materials()
		var camera: Camera3D = view.camera
		var pose := camera.global_transform
		for mode: String in battle_modes:
			view.settings.values.path_tracing = mode == "pt"
			view.path_tracing.set_enabled(mode == "pt")
			if mode == "pt":
				for i in 600:
					if view.path_tracing._committed or not view.path_tracing.failure_report.is_empty(): break
					await _frames(1)
				if not view.path_tracing._committed:
					failures.append(sample.id + ": PT failed " + view.path_tracing.failure_report)
					continue
			for sample_time: Dictionary in time_stages:
				_set_time(sample_time)
				await _frames(64 if mode == "pt" else 16)
				await _capture(record, mode, "battle", sample_time.preview, sample_time.name)
			view.settings.values.day_night_cycle = false
			(view.get_node("DayNight") as ELDayNight).apply(false, 0, 0.0, ELDayNight.Context.HIDDEN)
			await _frames(4)
			var restored := _light_state()
			if not is_equal_approx(restored.ambient, 0.38) or not is_equal_approx(restored.sun, 0.85): failures.append(sample.id + ": authored lighting did not restore in " + mode)
			view.settings.values.day_night_cycle = true
		if not battle_only: await _sky_views(record, camera)
		camera.global_transform = pose
		results = results.filter(func(old: Dictionary) -> bool: return old.id != sample.id)
		results.append(record)
		_write("results.json", {"expected": catalog.size(), "completed": results.size(), "arenas": results, "failures": failures})
		print("COMPLETE ARENA: ", sample.id, " ", results.size(), "/", catalog.size())
	if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
	view.queue_free()
	await process_frame
	await process_frame
	print("ALL ARENA AUDIT: ", results.size(), "/", catalog.size(), " failures=", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)

func _set_time(sample_time: Dictionary) -> void:
	var cycle: ELDayNight = view.get_node("DayNight")
	cycle.set_process(false)
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 0
	cycle.phase = sample_time.phase
	cycle.apply(true, 0, 0.0, view._day_night_context())
	view.arena._process(0.0)
	# These are settled stills. Step the real fade deterministically; the
	# separate rendered fire probe checks its actual elapsed-time appearance.
	var fires: ELArenaNightLights = view.arena.night_lights
	for i in ceili(ELArenaNightLights.FADE_SECONDS / ELArenaNightLights.UPDATE_STEP) + 2:
		if is_equal_approx(fires.strength, fires.target_strength): break
		fires._process(ELArenaNightLights.UPDATE_STEP)

## Native weapon effects remain enabled. The fixture must supply real
## nonemitting appearances, rather than silently switching their lights off.
func _hero_state() -> Dictionary:
	var rows := []
	var no_light := true
	for side in 2:
		var model: ELModel = view.models[side]
		var low := Vector2.INF
		var high := -Vector2.INF
		var emissive := []
		for name: String in model.parts:
			var part: MeshInstance3D = model.parts[name]
			if part.mesh == null or not part.is_visible_in_tree(): continue
			var material := ELTreeWind.base(part.material_override)
			if material is StandardMaterial3D and (material.emission_enabled or material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED): emissive.append(name)
			var box := part.get_aabb()
			for corner in 8:
				var point := part.global_transform * box.get_endpoint(corner)
				if view.camera.is_position_behind(point): continue
				var pixel: Vector2 = view.camera.unproject_position(point)
				low = low.min(pixel)
				high = high.max(pixel)
		var emitter: Dictionary = view.effects._figure_emitters.get(model.get_instance_id(), {})
		var patches := 0
		if not emitter.is_empty() and emitter.active: patches = emitter.glow.size()
		no_light = no_light and emissive.is_empty() and patches == 0
		rows.append({"side": side, "hero": view.duel.heroes[side].template, "model": model.template,
			"clip": model.clip, "frame": model.frame, "emissive_parts": emissive, "native_glow_patches": patches,
			"screen_rect": [low.x, low.y, high.x - low.x, high.y - low.y] if low.is_finite() and high.is_finite() else null})
	var viewport_size: Vector2 = view.camera.get_viewport().get_visible_rect().size
	return {"no_hero_light": no_light, "figures": rows,
		"viewport_size": [viewport_size.x, viewport_size.y]}

func _night_lights_state() -> Dictionary:
	var helper: ELArenaNightLights = view.arena.night_lights
	var sources := []
	for lamp: OmniLight3D in helper.lamps:
		var pixel: Vector2 = view.camera.unproject_position(lamp.global_position)
		sources.append({"visible": lamp.is_visible_in_tree(), "energy": lamp.light_energy,
			"position": [lamp.global_position.x, lamp.global_position.y, lamp.global_position.z],
			"screen": [pixel.x, pixel.y], "behind_camera": view.camera.is_position_behind(lamp.global_position),
			"range": lamp.omni_range, "raster_mask": lamp.light_cull_mask, "shadows": lamp.shadow_enabled})
	return {"strength": helper.strength, "target_strength": helper.target_strength,
		"expected_strength": ELArenaNightLights.strength_at((view.get_node("DayNight") as ELDayNight).phase) if helper.outdoors and view.arena.environment_settings.has_meta(ELDayNight.LIGHT_PHASE) else 0.0,
		"native_flame": helper.native_flame, "sources": sources,
		"active": sources.filter(func(source: Dictionary) -> bool: return source.visible and source.energy > 0.0).size()}

func _materials() -> Array:
	var rows := []
	for child: Node in view.arena.get_children():
		if not child is ELModel: continue
		for name: String in child.parts:
			var part: MeshInstance3D = child.parts[name]
			var material := ELTreeWind.base(part.material_override)
			var route := "none"
			if material is ShaderMaterial:
				route = "lit" if material.shader == ELArena.LIT_SHADER else ("blend" if material.shader == ELArena.LIT_BLEND_SHADER else ("backdrop" if material.shader == ELArena.BACKDROP_SHADER else "other_shader"))
			elif material is StandardMaterial3D: route = "authored_fullbright" if material.has_meta(ELFigure.AUTHORED_FULLBRIGHT) else "standard"
			rows.append({"model": child.template, "part": name, "route": route})
	return rows

func _light_state() -> Dictionary:
	var arena: ELArena = view.arena
	var sky := []
	for material: ShaderMaterial in arena._backdrop_materials:
		var gain: Vector3 = material.get_shader_parameter("scene_light_gain")
		sky.append([gain.x, gain.y, gain.z])
	var gain: Vector3 = arena._atmosphere_seen
	var reflected: Color = arena.backdrop_colour
	var expected := ELArena.sky_gain(gain)
	var coherent := true
	for material: ShaderMaterial in arena._backdrop_materials + arena._unlit.values():
		coherent = coherent and (material.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(expected)
	var expected_reflection := arena._backdrop_reference * Color(expected.x, expected.y, expected.z)
	var palette := arena._sky_palette_flat if arena._sky_palette_style == 1 else arena._sky_palette_horizon.lerp(arena._sky_palette_zenith, 0.7)
	expected_reflection = expected_reflection.lerp(ELArena.sky_tone_linear(expected_reflection, palette, arena._sky_palette_strength), arena._sky_mask_coverage)
	coherent = coherent and reflected.is_equal_approx(expected_reflection)
	var expected_background := ELArena.atmosphere_colour(arena._background_reference, expected)
	if arena._sky_palette_strength > 0.0:
		var above := arena._sky_palette_flat if arena._sky_palette_style == 1 else arena._sky_palette_zenith
		expected_background = ELArena.sky_tone_linear(expected_background.srgb_to_linear(), above, arena._sky_palette_strength).linear_to_srgb()
	coherent = coherent and arena.environment_settings.background_color.is_equal_approx(expected_background)
	for material: ShaderMaterial in arena._backdrop_materials + arena._unlit.values():
		coherent = coherent and material.get_shader_parameter("sky_palette_style") == arena._sky_palette_style
		coherent = coherent and is_equal_approx(float(material.get_shader_parameter("sky_palette_strength")), arena._sky_palette_strength)
		coherent = coherent and bool(material.get_shader_parameter("sky_mask_enabled")) == (arena._sky_mask != null)
		coherent = coherent and material.get_shader_parameter("sky_mask") == arena._sky_mask
	var palette_materials := arena._backdrop_materials + arena._unlit.values()
	if arena._sea != null: palette_materials.append(arena._sea.material_override)
	for material: ShaderMaterial in palette_materials:
		coherent = coherent and material.get_shader_parameter("sky_palette_style") == arena._sky_palette_style
		coherent = coherent and is_equal_approx(float(material.get_shader_parameter("sky_palette_strength")), arena._sky_palette_strength)
		for uniform in ["flat", "horizon", "zenith"]:
			coherent = coherent and (material.get_shader_parameter("sky_palette_" + uniform) as Vector3).is_equal_approx(arena.get("_sky_palette_" + uniform))
		coherent = coherent and (material.get_shader_parameter("sky_sun_direction") as Vector3).is_equal_approx(arena._sky_sun_direction)
		coherent = coherent and (material.get_shader_parameter("sky_origin") as Vector3).is_equal_approx(arena._sky_origin)
	var surfaces := true
	if arena._sea != null:
		surfaces = surfaces and (arena._sea.material_override.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(gain)
		coherent = coherent and (arena._sea.material_override.get_shader_parameter("scene_sky_gain") as Vector3).is_equal_approx(expected)
	if arena._ground_fog != null:
		surfaces = surfaces and (arena._ground_fog.material_override.get_shader_parameter("scene_light_gain") as Vector3).is_equal_approx(gain)
	var edge_consistent := arena.edge_world_to_local.is_equal_approx(arena.global_transform.affine_inverse())
	var receivers := arena._lit_materials.duplicate()
	if arena._sea != null: receivers.append(arena._sea.material_override)
	if arena._ground_fog != null: receivers.append(arena._ground_fog.material_override)
	for material: ShaderMaterial in receivers:
		edge_consistent = edge_consistent and material.get_shader_parameter("arena_edge") == arena.edge_parameters
		edge_consistent = edge_consistent and (material.get_shader_parameter("arena_world_to_local") as Transform3D).is_equal_approx(arena.edge_world_to_local)
	for side in 2:
		for slot in 20:
			for line in [ELMeleePlayback.Line.HOME, ELMeleePlayback.Line.FRONT]:
				edge_consistent = edge_consistent and arena.edge_factor(arena.to_global(ELMeleePlayback.slot_position(side, slot, line))) == 1.0
	if ELDayNight.outdoor_arena(arena.scene_id):
		edge_consistent = edge_consistent and (gain * arena.edge_parameters.z).is_equal_approx(expected)
		edge_consistent = edge_consistent and is_equal_approx(arena.edge_factor(arena.to_global(Vector3(27.5, 0, 0))), arena.edge_parameters.z)
	else:
		edge_consistent = edge_consistent and arena.edge_factor(arena.to_global(Vector3(30, 0, 0))) == 1.0
	var phase := float(arena.environment_settings.get_meta(ELDayNight.LIGHT_PHASE, -1.0))
	var weights := ELArena.sky_phase_weights(phase)
	return {"ambient": arena.environment_settings.ambient_light_energy, "sun": arena.light.light_energy,
		"gain": arena.environment_settings.get_meta(ELDayNight.LIGHT_GAIN, 1.0), "atmosphere": [gain.x, gain.y, gain.z],
		"sky_material_gains": sky, "far_materials": arena._unlit.size(), "reflected_backdrop": [reflected.r, reflected.g, reflected.b],
		"sky_consistent": coherent, "water_mist_consistent": surfaces,
		"sky_style": arena._sky_palette_style, "sky_requested_style": arena.sky_style,
		"sky_phase": phase, "sky_phase_weights": [weights.x, weights.y, weights.z], "sky_palette_strength": arena._sky_palette_strength,
		"sky_mask_loaded": arena._sky_mask != null, "sky_mask_coverage": arena._sky_mask_coverage,
		"sky_mask_path": arena._sky_mask.resource_path if arena._sky_mask != null else "",
		"sky_mask_sha256": FileAccess.get_sha256(arena._sky_mask.resource_path) if arena._sky_mask != null else "",
		"sky_solar_direction_loaded": arena.environment_settings.has_meta(ELDayNight.SUN_DIRECTION),
		"edge_consistent": edge_consistent, "edge_parameters": [arena.edge_parameters.x, arena.edge_parameters.y, arena.edge_parameters.z, arena.edge_parameters.w],
		"secondary_traced": arena._secondary_traced, "secondary_overlays": arena._secondary_overlays.size(), "pt_active": view.path_tracing._committed}

func _capture(record: Dictionary, mode: String, bearing: String, preview: int, time_name := "") -> void:
	await RenderingServer.frame_post_draw
	var phase := time_name if not time_name.is_empty() else ("day" if preview == 1 else "night")
	var path := folder.path_join("%s-%s-%s-%s.png" % [record.id, mode, bearing, phase])
	var image := root.get_texture().get_image()
	if image == null or image.save_png(path) != OK:
		failures.append("Cannot capture " + path)
		return
	var shown := _light_state()
	shown.path = path
	shown.mode = mode
	shown.bearing = bearing
	shown.phase = phase
	shown.clock_phase = (view.get_node("DayNight") as ELDayNight).phase
	shown.camera_position = [view.camera.position.x, view.camera.position.y, view.camera.position.z]
	shown.camera_rotation = [view.camera.rotation.x, view.camera.rotation.y, view.camera.rotation.z]
	shown.camera_fov = view.camera.fov
	shown.image_size = [image.get_width(), image.get_height()]
	shown.heroes = _hero_state()
	shown.fire_lights = _night_lights_state()
	var expected_fires := ELArenaNightLights.COUNT if shown.fire_lights.expected_strength > 0.0001 else 0
	if shown.fire_lights.active != expected_fires: failures.append(record.id + ": fire sources do not match the time of day")
	if (not record.outdoor or phase in ["day", "golden"]) and shown.fire_lights.active != 0: failures.append(record.id + ": fire lights enabled before mid evening")
	if not is_equal_approx(shown.fire_lights.strength, shown.fire_lights.target_strength): failures.append(record.id + ": fire still did not finish fading")
	if not hero_fixture.is_empty() and not shown.heroes.no_hero_light: failures.append(record.id + ": hero light appeared during capture")
	record.captures.append(shown)
	if not shown.sky_consistent or not shown.water_mist_consistent: failures.append(record.id + ": a sky, reflection, water or mist gain is inconsistent")
	if not shown.edge_consistent: failures.append(record.id + ": receiver edge fade, transform or playable-area gain is inconsistent")
	if record.outdoor and shown.sky_requested_style > 0 and not shown.sky_mask_loaded: failures.append(record.id + ": temporal sky mask is missing")
	if record.outdoor and preview == 3 and not is_equal_approx(shown.gain, ELDayNight.ARENA_NIGHT_AMBIENT): failures.append(record.id + ": night gain missing")
	if not record.outdoor and (not is_equal_approx(shown.ambient, 0.38) or not is_equal_approx(shown.sun, 0.85)): failures.append(record.id + ": enclosed lighting changed")
	print("CAPTURE: ", path)

func _sky_nodes(node: Node, result: Array) -> void:
	if node is MeshInstance3D:
		var material := ELTreeWind.base(node.material_override)
		if material is ShaderMaterial and (material in view.arena._backdrop_materials or material.shader == ELArena.BACKDROP_SHADER): result.append([node, node.layers])
	for child: Node in node.get_children(): _sky_nodes(child, result)

func _sky_views(record: Dictionary, camera: Camera3D) -> void:
	view.path_tracing.set_enabled(false)
	var nodes := []
	_sky_nodes(view.arena, nodes)
	for item: Array in nodes: item[0].layers = 1 << 19
	var mask := camera.cull_mask
	var fov := camera.fov
	camera.cull_mask = 1 << 19
	camera.fov = 80.0
	var at := Vector3(0, view.arena.ground_height(0.0, 0.0) + 10.0, 0)
	for sample_time: Dictionary in time_stages:
		_set_time(sample_time)
		await _frames(8)
		for bearing in 4:
			var angle := bearing * PI * 0.5
			camera.look_at_from_position(at, at + Vector3(cos(angle), 0, sin(angle)), Vector3.UP)
			await _frames(3)
			await _capture(record, "sky", str(bearing * 90), sample_time.preview, sample_time.name)
	for item: Array in nodes: item[0].layers = item[1]
	camera.cull_mask = mask
	camera.fov = fov
