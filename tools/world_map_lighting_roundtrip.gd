extends SceneTree
## Native initial map -> native encounter -> same map at fixed night.
## A controlled opponent defeat exercises the real result/return path.
## Use isolated APPDATA under build/. --edition=both|el1|el2 --out=<folder>
## --check-only is a headless raster preflight, without screenshots or PT.
const CASES := [
	{"edition": "el1", "campaign": "Evil", "map": "mission10"},
	{"edition": "el2", "campaign": "Green", "map": "e2mission11"},
]
const SOURCE_PATHS := ["res://src/duel/view.gd", "res://src/render/day_night.gd",
	"res://src/render/path_tracing.gd", "res://src/render/adventure_scene.gd",
	"res://src/render/adventure_view.gd", "res://src/render/adventure_effects.gd",
	"res://src/render/adventure_object_lights.gd", "res://src/render/adventure_baked_light.gd",
	"res://src/render/adventure_terrain.gdshader", "res://src/render/arena.gd",
	"res://src/render/arena_night_lights.gd", "res://../tools/world_map_lighting_roundtrip.gd"]
class ErrorLog extends Logger:
	var lock := Mutex.new()
	var errors: Array[String] = []
	var warnings: Array[String] = []
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _notify: bool, kind: int, _traces: Array) -> void:
		lock.lock()
		var message := "%s (%s:%d %s)" % [rationale if not rationale.is_empty() else code, file, line, function]
		if kind == Logger.ERROR_TYPE_WARNING: warnings.append(message)
		else: errors.append(message)
		lock.unlock()
	func _log_message(_message: String, _error: bool) -> void: pass
var error_log := ErrorLog.new()
var view: Node
var cycle: ELDayNight
var folder := ProjectSettings.globalize_path("res://../build/world-map-lighting/roundtrip")
var edition := "both"
var check_only := false
var failures: Array[String] = []
var report := {"schema_version": 1, "cases": [], "checks": [], "captures": []}
var saved_settings := {}
var saved_editions := {}
var saved_edition := ""
var settings_file_hash := ""

func _initialize() -> void: _run.call_deferred()

func _check(ok: bool, message: String) -> void:
	report.checks.append({"ok": ok, "message": message})
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures.append(message)

func _frames(count: int) -> void:
	for i in count:
		if is_instance_valid(view): view.ai_clock = -1000.0
		await process_frame

func _hashes() -> Dictionary:
	var result := {}
	for path: String in SOURCE_PATHS: result[path] = FileAccess.get_sha256(path)
	return result

func _write() -> void:
	report.failures = failures
	var file := FileAccess.open(folder.path_join("report.json"), FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(report, "\t"))

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--edition="): edition = arg.trim_prefix("--edition=")
		elif arg.begins_with("--out="): folder = arg.trim_prefix("--out=")
		elif arg == "--check-only": check_only = true
	var build_root := ProjectSettings.globalize_path("res://../build").replace("\\", "/").simplify_path().to_lower() + "/"
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if not appdata.to_lower().begins_with(build_root):
		printerr("Use isolated APPDATA under this workspace's build/; player data must not be used.")
		quit(1)
		return
	if edition not in ["both", "el1", "el2"]:
		printerr("Unknown edition: ", edition)
		quit(1)
		return
	if not check_only and (DisplayServer.get_name() == "headless" or not ELPathTracing.available()):
		printerr("Rendered roundtrip needs Forward+ Vulkan and hardware PT; --check-only is the headless preflight.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	OS.add_logger(error_log)
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	Engine.max_fps = 60
	settings_file_hash = FileAccess.get_sha256("user://settings.json") if FileAccess.file_exists("user://settings.json") else "missing"
	report.merge({"appdata": appdata, "check_only": check_only, "source_sha256": _hashes(),
		"method": "Native initial maps and native use_object/precombat/return paths. Fixed night preview; gameplay, actors and particle frames held. No fog reveal, fabricated objects, lights, decks or lighting overrides. A controlled opponent defeat invokes normal mission result hooks. Identical map camera for paired stills. Shader TIME may animate. Preferences restored in memory, never saved."})
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	cycle = view.get_node("DayNight")
	saved_settings = view.settings.values.duplicate(true)
	saved_editions = view.settings._editions.duplicate(true)
	saved_edition = view.settings.edition
	report.settings_before = saved_settings
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 3
	view.settings.values.path_tracing = false
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view.path_tracing.set_enabled(false)
	for sample: Dictionary in CASES:
		if edition != "both" and sample.edition != edition: continue
		await _case(sample)
		_write()
	var expected_cases := 2 if edition == "both" else 1
	_check(report.cases.size() == expected_cases and report.captures.size() == expected_cases * (3 if check_only else 8), "Every requested world/renderer checkpoint completed")
	view.path_tracing.set_enabled(false)
	view.settings.values = saved_settings.duplicate(true)
	view.settings._editions = saved_editions.duplicate(true)
	view.settings.edition = saved_edition
	if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
	_check(view.settings.values == saved_settings and view.settings._editions == saved_editions, "Original in-memory preferences restored")
	view.queue_free()
	await process_frame
	await process_frame
	var final_settings_hash := FileAccess.get_sha256("user://settings.json") if FileAccess.file_exists("user://settings.json") else "missing"
	_check(final_settings_hash == settings_file_hash, "Persistent settings file unchanged")
	_check(report.source_sha256 == _hashes(), "Sources unchanged during roundtrip")
	_check(error_log.errors.is_empty(), "No engine or script errors")
	report.runtime_errors = error_log.errors
	report.runtime_warnings = error_log.warnings
	report.settings_file_sha256 = final_settings_hash
	_write()
	print("WORLD_MAP_ROUNDTRIP_COMPLETE " + JSON.stringify({"cases": report.cases.size(), "captures": report.captures.size(), "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func _case(sample: Dictionary) -> void:
	var tag: String = sample.edition
	print("ROUNDTRIP_BEGIN ", tag)
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(view.profiles[tag], sample.campaign):
		_check(false, tag + ": authored campaign metadata could not be loaded")
		return
	var scenario := {}
	for row: Dictionary in campaign.scenarios:
		if row.file_name == sample.map:
			scenario = row.duplicate(true)
			scenario.campaign = campaign.id
			break
	_check(not scenario.is_empty(), tag + ": exact chapter row includes its campaign identity")
	if scenario.is_empty(): return
	view.path_tracing.set_enabled(false)
	view.settings.values.path_tracing = false
	view.settings.values.day_night_preview = 3
	await view._begin_campaign(tag, scenario.duplicate(true), 1)
	var map_view: ELAdventureView = view.campaign_view
	_check(map_view != null, tag + ": native chapter opened")
	if map_view == null: return
	view.set_process(false)
	view.menu.hide()
	view._hide_front_menu()
	var startup := await _settle_startup(map_view)
	_check(startup.status == "ready", tag + ": native OnStep/startup reaches a playable camera without a branch question")
	if startup.status != "ready": return
	map_view.paused = true
	map_view.set_process(false)
	if tag == "el2": _check(not ELSecondCampaign.progress(map_view.state).is_empty() and ELSecondCampaign.progress(map_view.state).current == sample.campaign, tag + ": native chapter progress initialized")
	var hero := _hero(map_view.state)
	_check(hero >= 0, tag + ": original player hero exists")
	if hero < 0: return
	var opponents := _opponents(map_view, hero)
	_check(not opponents.is_empty(), tag + ": original hostile nonemitting opponent exists")
	if opponents.is_empty(): return
	if map_view.world.actors.has(hero): map_view.target = map_view.world.actors[hero].position
	if map_view.view_goal.x > 0:
		map_view.zoom = map_view.view_goal.x
		map_view.pitch = map_view.view_goal.y
	map_view.following = -1
	map_view.script_camera_attached = false
	map_view.view_goal = Vector2(-1, -1)
	map_view.yaw_goal = INF
	map_view._clamp_target()
	map_view._update_camera()
	await _frames(90)
	var process_states := {}
	_freeze(map_view.world, process_states)
	map_view.ui.hide()
	var camera_state := map_view.camera_state().duplicate(true)
	var camera_pose := map_view.camera.global_transform
	var record := {"edition": tag, "scenario": scenario, "startup": startup, "map_id": map_view.state.map.id,
		"hero": _actor(map_view.state.object(hero)), "candidate_opponents": opponents,
		"camera": _transform(camera_pose), "settings": view.settings.values.duplicate(true)}
	report.cases.append(record)
	var before := await _shot(tag + "-map-raster-before", map_view, false)
	record.before_raster = before
	var authored := {"ambient": cycle._authored_ambient, "sun": cycle._authored_energy}
	if not check_only:
		await _mode(true, map_view.camera, tag + ": map enters PT")
		var traced_before := await _shot(tag + "-map-pt-before", map_view, true)
		record.before_pt = traced_before
		_same_illumination(before, traced_before, tag + ": map raster/PT share the same night light")
		await _mode(false, map_view.camera, tag + ": map returns to raster")
		var restored := await _shot(tag + "-map-raster-after-toggle", map_view, false)
		_same_illumination(before, restored, tag + ": map raster toggle restores illumination")
		_same_pool(before, restored, tag + ": map raster toggle restores local-source pool")
		await _mode(true, map_view.camera, tag + ": PT stays enabled for the encounter handoff")
	var opponent := -1
	# Let the production map animation callbacks handle precombat and return.
	# Freezing them through combat would strand the hero's summon pose/glow.
	_thaw(process_states)
	for candidate: int in opponents:
		map_view.director.use_object(hero, candidate)
		if map_view.director.encounter != null:
			opponent = candidate
			break
		if not map_view.director.error.is_empty(): break
	_check(opponent >= 0 and map_view.director.encounter != null and map_view.director.encounter.battle != null, tag + ": native use_object prepared a playable encounter")
	if opponent < 0 or map_view.director.encounter == null or map_view.director.encounter.battle == null: return
	record.opponent = _actor(map_view.state.object(opponent))
	map_view.begin_encounter()
	var deadline := Time.get_ticks_msec() + 20000
	while not view.director_battle_open() and Time.get_ticks_msec() < deadline: await _frames(1)
	_check(view.director_battle_open() and view.duel == map_view.director.encounter.battle, tag + ": native precombat opens the actual map duel")
	if not view.director_battle_open(): return
	view.set_process(false)
	view.menu.hide()
	view.ui.hide()
	view.settings.values.auto_camera = false
	await _frames(120)
	for model: ELModel in view.models.values(): model.set_process(false)
	_check(not map_view.visible and not map_view.camera.current, tag + ": map is suspended behind the duel")
	_check(is_equal_approx(map_view.world.environment.ambient_light_energy, authored.ambient) and is_equal_approx(map_view.world.sun.light_energy, authored.sun) and not map_view.world.environment.has_meta(ELDayNight.LIGHT_GAIN), tag + ": hidden map restores its authored light")
	record.arena = view.arena.scene_id
	var duel_before := await _shot(tag + "-duel-" + ("raster" if check_only else "pt") + "-before", null, not check_only)
	if not check_only:
		await _mode(false, view.camera, tag + ": duel returns to raster")
		var duel_raster := await _shot(tag + "-duel-raster", null, false)
		_same_illumination(duel_before, duel_raster, tag + ": duel raster/PT share the same night light")
		await _mode(true, view.camera, tag + ": duel returns to PT")
		var duel_restored := await _shot(tag + "-duel-pt-after-toggle", null, true)
		_same_illumination(duel_before, duel_restored, tag + ": duel PT toggle restores illumination")
	var own_side: int = map_view.director.encounter.player_side()
	view.duel.heroes[1 - own_side].health = 0
	view.duel._check_winner()
	_check(view.duel.phase == ELDuel.Phase.FINISHED and view.duel.winner == own_side, tag + ": controlled opponent defeat uses the real duel result")
	view._return_from_encounter()
	_check(map_view.director.encounter == null and map_view.visible and map_view.camera.current and not view.stage.visible, tag + ": normal result path resumes the original map")
	map_view.paused = true
	map_view.set_process(false)
	map_view.ui.hide()
	_restore_camera(map_view, camera_state)
	await _frames(90)
	_freeze(map_view.world)
	_check(map_view.camera.global_transform.is_equal_approx(camera_pose), tag + ": paired map camera is identical after combat")
	_check(not view.arena.environment_settings.has_meta(ELDayNight.LIGHT_GAIN) and is_equal_approx(view.arena.environment_settings.ambient_light_energy, 0.38) and is_equal_approx(view.arena.light.light_energy, 0.85), tag + ": hidden arena restores its authored light")
	if not check_only:
		var traced_after := await _shot(tag + "-map-pt-after-duel", map_view, true)
		_same_illumination(record.before_pt, traced_after, tag + ": PT map light restored after combat")
		await _mode(false, map_view.camera, tag + ": final map returns to raster")
	var after := await _shot(tag + "-map-raster-after-duel", map_view, false)
	_same_illumination(before, after, tag + ": raster map light restored after combat")
	_same_pool(before, after, tag + ": combat return does not grow the map local-source pool", false)
	_check(map_view.world == cycle._sun.get_parent(), tag + ": night cycle owns the current map sun")
	record.after_raster = after
	record.state_outcome = map_view.state.outcome
	_check(map_view.state.outcome.is_empty() and map_view.director.error.is_empty(), tag + ": return leaves the campaign playable")

func _settle_startup(map_view: ELAdventureView) -> Dictionary:
	var started := Time.get_ticks_msec()
	var steady_since := started
	var previous := map_view.camera.global_transform
	var result := {"status": "timeout", "acknowledged_intro_lines": []}
	map_view.paused = false
	map_view.set_process(true)
	while Time.get_ticks_msec() - started < 30000:
		await _frames(1)
		var director := map_view.director
		if not director.error.is_empty() or not map_view.error.is_empty():
			result.status = "error"
			result.error = director.error + " " + map_view.error
			break
		if director.encounter != null or not map_view.state.outcome.is_empty():
			result.status = "encounter_or_outcome"
			break
		if not director.dialogue.is_empty():
			if director.dialogue.get("question", false):
				result.status = "question"
				break
			if result.acknowledged_intro_lines.size() >= 16:
				result.status = "intro_limit"
				break
			result.acknowledged_intro_lines.append(director.dialogue.duplicate(true))
			director.acknowledge()
		var now := Time.get_ticks_msec()
		if not map_view.camera.global_transform.is_equal_approx(previous): steady_since = now
		previous = map_view.camera.global_transform
		var initialized := map_view.state.map.profile.id == "el1" or int(map_view.state.ambience.get("tick", 0)) >= 2
		var ready := initialized and director.can_move() and director.movement.is_empty() and not director.actions_running() and map_view.state.commands.is_empty() and not map_view.state.camera_locked and map_view._mission_fade == null
		if ready and now - steady_since >= 250 and now - started >= 300:
			result.status = "ready"
			break
	result.elapsed_ms = Time.get_ticks_msec() - started
	result.ambience_tick = map_view.state.ambience.get("tick", 0)
	result.readiness = {"can_move": map_view.director.can_move(), "movement": not map_view.director.movement.is_empty(),
		"actions": map_view.director.actions_running(), "commands": map_view.state.commands.size(),
		"camera_locked": map_view.state.camera_locked, "mission_fade": map_view._mission_fade != null,
		"paused": map_view.paused, "exclusive": map_view.state.exclusive,
		"camera_steady_ms": Time.get_ticks_msec() - steady_since}
	result.campaign_progress = ELSecondCampaign.progress(map_view.state).duplicate(true) if map_view.state.map.profile.id == "el2" else {}
	print("ROUNDTRIP_STARTUP " + JSON.stringify(result))
	return result

func _hero(state: ELAdventureSession) -> int:
	var ids: Array = state.objects.keys()
	ids.sort()
	if state.main_hero >= 0: ids.push_front(state.main_hero)
	for uid: int in ids:
		var actor := state.object(uid)
		if actor.get("type") == "hero" and actor.get("alive", false) and actor.get("placed", true) and int(actor.get("owner", -1)) == state.current_player: return uid
	return -1

func _opponents(map_view: ELAdventureView, hero: int) -> Array[int]:
	var result: Array[int] = []
	var own := map_view.state.object(hero)
	for item: Dictionary in map_view.state.objects.values():
		if item.get("type") not in ["hero", "monster"] or not item.get("alive", false) or not item.get("placed", true) or not item.get("visible", true) or not item.get("enabled", true): continue
		if int(item.get("x", -1)) < 0 or int(item.get("y", -1)) < 0 or not map_view.state.hostile(own, item): continue
		if item.has("dungeon") or item.has("tunnel_source"): continue
		if map_view.world.object_lights.objects.has(int(item.uid)): continue
		var model: ELModel = map_view.world.actors.get(int(item.uid))
		var has_effects := false
		for provider: ELAdventureEffects in ELAdventureEffects.scene_providers(map_view.world):
			for effect: Dictionary in provider.effects.values():
				if model != null and effect.get("anchor") == model: has_effects = true
		if not has_effects: result.append(int(item.uid))
	result.sort_custom(func(a: int, b: int) -> bool:
		var first := map_view.state.object(a)
		var second := map_view.state.object(b)
		return Vector2(first.x - own.x, first.y - own.y).length_squared() < Vector2(second.x - own.x, second.y - own.y).length_squared())
	return result

func _actor(item: Dictionary) -> Dictionary:
	var result := {}
	for key: String in ["uid", "name", "type", "owner", "level", "health", "x", "y", "shape", "cards"]: result[key] = item.get(key)
	return result

func _freeze(node: Node, kept: Dictionary = {}) -> void:
	if not kept.has(node): kept[node] = [node.is_processing(), node.is_physics_processing()]
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children(): _freeze(child, kept)

func _thaw(kept: Dictionary) -> void:
	# Transient children can finish and free themselves while a map is held.
	# Check the key before a typed assignment, which rejects a freed instance.
	for candidate in kept:
		if not is_instance_valid(candidate): continue
		var node := candidate as Node
		node.set_process(kept[node][0])
		node.set_physics_process(kept[node][1])

func _restore_camera(map_view: ELAdventureView, saved: Dictionary) -> void:
	map_view.following = -1
	map_view.script_camera_attached = false
	map_view.view_goal = Vector2(-1, -1)
	map_view.yaw_goal = INF
	map_view.target = Vector3(saved.target[0], saved.target[1], saved.target[2])
	map_view.zoom = saved.zoom
	map_view.yaw = saved.yaw
	map_view.pitch = saved.pitch
	map_view._update_camera()

func _mode(traced: bool, camera: Camera3D, message: String) -> void:
	view.settings.values.path_tracing = traced
	view.path_tracing.set_enabled(traced)
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await _frames(1)
		if view.path_tracing._committed == traced and view.path_tracing._camera == camera: break
		if not view.path_tracing.failure_report.is_empty(): break
	_check(view.path_tracing._committed == traced and view.path_tracing._camera == camera, message)
	await _frames(90 if traced else 15)

func _shot(label: String, map_view: ELAdventureView, traced: bool) -> Dictionary:
	var camera: Camera3D = map_view.camera if map_view != null else view.camera
	var world: Node3D = map_view.world if map_view != null else view.stage
	var environment: Environment = map_view.world.environment if map_view != null else view.arena.environment_settings
	var sun: DirectionalLight3D = map_view.world.sun if map_view != null else view.arena.light
	if map_view != null:
		for provider: ELAdventureEffects in ELAdventureEffects.scene_providers(world):
			provider._cull_all()
			provider._process(0.0)
		map_view.world.object_lights.sync()
	await _frames(90 if traced else 12)
	var lamps := []
	_lamps(world, lamps)
	var active := lamps.filter(func(lamp: Dictionary) -> bool: return lamp.visible and lamp.energy > 0.0)
	var tracked := []
	var duplicate_tracked := false
	var other_world_lamps := []
	for lamp: OmniLight3D in view.path_tracing._raster_lamps:
		if not is_instance_valid(lamp): continue
		var uid := lamp.get_instance_id()
		duplicate_tracked = duplicate_tracked or uid in tracked
		tracked.append(uid)
		if not world.is_ancestor_of(lamp): other_world_lamps.append(str(lamp.get_path()))
	var packed := PackedFloat32Array()
	if traced: packed = view.path_tracing._effect_lights(0.0)
	var source_keys := {}
	var duplicate_sources := 0
	for i in packed.size() / 8:
		var key := packed.slice(i * 8, i * 8 + 8).to_byte_array().hex_encode()
		if source_keys.has(key): duplicate_sources += 1
		source_keys[key] = true
	var value := {"label": label, "phase": cycle.phase, "context": view._day_night_context(),
		"ambient": environment.ambient_light_energy, "sun": sun.light_energy,
		"gain": environment.get_meta(ELDayNight.LIGHT_GAIN, 1.0), "camera": _transform(camera.global_transform),
		"sun_shadow": sun.shadow_enabled, "sun_cull_mask": sun.light_cull_mask,
		"pt": view.path_tracing._committed, "light_nodes": lamps, "light_nodes_total": lamps.size(),
		"active_light_count": active.size(), "tracked_raster_lamps": tracked,
		"other_world_tracked_lamps": other_world_lamps,
		"traced_light_count": packed.size() / 8, "duplicate_traced_lights": duplicate_sources}
	_check(is_equal_approx(cycle.phase, 0.0), label + ": clock is fixed at night")
	_check(view.path_tracing._committed == traced and (not traced or view.path_tracing._camera == camera), label + ": renderer owns the visible camera")
	_check(not duplicate_tracked and duplicate_sources == 0, label + ": no repeated local-light ownership or duplicate traced source")
	_check(other_world_lamps.is_empty(), label + ": no parked-world lamps leak into the active renderer")
	if not traced: _check(tracked.is_empty() and lamps.all(func(lamp: Dictionary) -> bool: return not lamp.suppressed), label + ": raster light masks restored")
	if map_view != null:
		var helper := map_view.world.object_lights
		value.object_pool_ids = helper.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id())
		value.map_glow_sources = _map_glow_sources(map_view.world, camera)
		value.ring_candidate_owners = []
		for source: Dictionary in value.map_glow_sources:
			if ":ring:" in source.owner and source.owner not in value.ring_candidate_owners: value.ring_candidate_owners.append(source.owner)
		var local_count: Variant = map_view.world.terrain.material.get_shader_parameter("object_light_count")
		value.terrain_local_count = int(local_count) if local_count != null else 0
		value.baked_local_count = map_view.world.baked_light._lights.size() / 2
		value.baked_traced = map_view.world.baked_light._traced
		value.baked_receiver_counts = []
		for material: ShaderMaterial in map_view.world.baked_light._shown:
			var receiver_count := int(material.get_shader_parameter("local_light_count"))
			if receiver_count not in value.baked_receiver_counts: value.baked_receiver_counts.append(receiver_count)
		value.baked_receiver_counts.sort()
		value.terrain_traced = map_view.world.terrain.material.get_shader_parameter("traced_lighting")
		_check(helper.lamps.size() <= ELAdventureObjectLights.LIMIT and value.terrain_local_count <= ELAdventureObjectLights.LIMIT and value.baked_local_count <= ELAdventureBakedLight.LIGHT_LIMIT, label + ": bounded native map source and receiver pools")
		_check(bool(value.terrain_traced) == traced, label + ": terrain owns the requested lighting path")
		var expected_receiver_count := 0 if traced else int(value.baked_local_count)
		_check(value.baked_traced == traced and value.baked_receiver_counts.all(func(count: int) -> bool: return count == expected_receiver_count), label + ": baked scenery uses exactly one local-light path")
		_check(not traced or view.path_tracing._root == world, label + ": PT uses the original map world")
	if not check_only:
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		var path := folder.path_join(label + ".png")
		_check(picture != null and picture.save_png(path) == OK, label + ": screenshot saved")
		value.path = path
		value.sha256 = FileAccess.get_sha256(path)
	report.captures.append(value)
	_write()
	return value

func _lamps(node: Node, result: Array) -> void:
	if node is OmniLight3D:
		result.append({"id": node.get_instance_id(), "path": str(node.get_path()),
			"position": [node.global_position.x, node.global_position.y, node.global_position.z],
			"visible": node.is_visible_in_tree(), "energy": node.light_energy, "range": node.omni_range,
			"cull_mask": node.light_cull_mask, "suppressed": node.has_meta("cull_mask"),
			"owner": str(node.get_meta(ELAdventureObjectLights.LIGHT_OWNER, "")),
			"primary": node.get_meta(ELAdventureObjectLights.LIGHT_PRIMARY, true),
			"inferred": node.get_meta(ELAdventureObjectLights.INFERRED_GLOW, false)})
	for child: Node in node.get_children(): _lamps(child, result)

func _map_glow_sources(world: Node3D, camera: Camera3D) -> Array:
	# Record native positive-energy candidates before the bounded selector.
	# This proves whether a later owner-grouping fix can affect these views.
	var result := []
	for provider: ELAdventureEffects in ELAdventureEffects.scene_providers(world):
		var seen := {}
		for glow: Array in provider.glow_sources(false, true, camera.get_frustum(), true):
			var colour: Vector3 = glow[2]
			if maxf(colour.x, maxf(colour.y, colour.z)) <= 0.0001: continue
			var name: String = glow[7]
			if seen.has(name): continue
			seen[name] = true
			var effect: Dictionary = provider.effects[name]
			result.append({"provider": str(provider.get_path()), "name": name,
				"file": effect.entry.file, "owner": glow[6], "piece": glow[8], "frame": effect.frame})
	return result

func _same_illumination(a: Dictionary, b: Dictionary, label: String) -> void:
	_check(is_equal_approx(a.ambient, b.ambient) and is_equal_approx(a.sun, b.sun) and is_equal_approx(a.gain, b.gain), label)

func _same_pool(a: Dictionary, b: Dictionary, label: String, identical_frame := true) -> void:
	# A live return has advanced native idle particles. Compare allocation/
	# ownership; retain active counts in the report without pretending that
	# every particle frame has the same number of luminous patches.
	_check(a.object_pool_ids == b.object_pool_ids and a.light_nodes_total == b.light_nodes_total and (not identical_frame or a.active_light_count == b.active_light_count), label)

func _transform(value: Transform3D) -> Array:
	return [value.basis.x.x, value.basis.x.y, value.basis.x.z, value.basis.y.x, value.basis.y.y, value.basis.y.z,
		value.basis.z.x, value.basis.z.y, value.basis.z.z, value.origin.x, value.origin.y, value.origin.z]
