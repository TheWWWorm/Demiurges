extends SceneTree
## Actual adventure views, original campaign scripts, normal gameplay cameras.
## Use isolated APPDATA. Catalogued hidden objects remain hidden; fog is revealed.
## --only=el1:maps/mission10 --points=pilot-fire-spirit --modes=raster,pt
## --phases=day,evening,night --ambient=.035 --moon=.08 are optional comparisons.
const PHASES := {"day": 0.5, "evening": 0.75, "night": 0.0}
const INTERLUDE_STATUS := "authored_interlude_checkpoint"
const INTERLUDE_SCRIPT := "maps/e2mission50"
const INTERLUDE_DIALOGUE := "MV_M50_S02_P04_MW_WHITELORD_51"
const PREBATTLE_STATUS := "authored_prebattle_shop_checkpoint"
const PREBATTLE_MAPS := {"mission171": ["Evil", 1], "mission172": ["Evil", 2], "mission271": ["Good", 1], "mission272": ["Good", 2]}
const SOURCES := ["res://src/render/day_night.gd", "res://src/render/adventure_baked_light.gd",
	"res://src/render/adventure_object_lights.gd", "res://src/render/adventure_scene.gd",
	"res://src/render/adventure_effects.gd", "res://src/render/adventure_terrain.gd", "res://src/render/adventure_terrain.gdshader",
	"res://src/render/adventure_fog_apron.gdshader", "res://src/render/adventure_blob_shadow.gdshader",
	"res://src/render/adventure_fog.gdshaderinc", "res://src/render/fog_mist.gd", "res://src/render/fog_mist.gdshader",
	"res://src/render/water_ripples.gdshaderinc", "res://src/render/arena_atmosphere.gdshaderinc", "res://src/render/arena_edge.gdshaderinc",
	"res://src/render/model.gd", "res://src/render/model_hit_flash.gdshader", "res://src/render/figure.gd",
	"res://src/render/tree_wind.gd", "res://src/render/tree_wind.gdshaderinc", "res://src/render/particle_file.gd",
	"res://src/render/first_map_presentation.gd", "res://src/content/adventure_art.gd", "res://src/content/fog.gd",
	"res://src/render/adventure_view.gd", "res://src/duel/view.gd",
	"res://src/render/adventure_light_sources.gd", "res://src/render/path_trace_look.gd",
	"res://src/render/path_trace_reconstruction.gd", "res://src/render/glow_lights.gd",
	"res://addons/godot_pathtracer/pt_effect.gd", "res://addons/godot_pathtracer/pt_shaders.gd",
	"res://addons/godot_pathtracer/pt_scene.gd", "res://addons/godot_pathtracer/pt_ranges.gd",
	"res://addons/godot_pathtracer/pt_compositor.gd", "res://addons/godot_pathtracer/pt_mips.gd",
	"res://src/render/path_tracing.gd", "res://../tools/world_map_lighting_capture.gd"]
var view: Node
var cycle: ELDayNight
var folder := ""
var catalog: Dictionary = {}
var report: Dictionary = {}
var only := PackedStringArray()
var points := PackedStringArray()
var modes := PackedStringArray(["raster", "pt"])
var phases := PackedStringArray(["day", "evening", "night"])
var ambient := -1.0
var moon := -1.0
var frames_pt := 64
var startup_seconds := 30.0
var stopped := false
var failures: Array[String] = []

func _initialize() -> void: _run.call_deferred()

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _frames(count: int) -> void:
	for i in count:
		view.ai_clock = -1000.0
		await process_frame

func _hashes() -> Dictionary:
	var result := {}
	for path: String in SOURCES:
		if FileAccess.file_exists(path): result[path] = FileAccess.get_sha256(path)
	return result

func _resume(prior: Dictionary) -> void:
	report.maps = prior.get("maps", {})
	report.captures = prior.get("captures", [])

## Called once per captured phase without advancing another frame. Derived
## probes can attach diagnostics here and keep the normal per-point save.
func _post_capture(_record: Dictionary) -> void:
	pass

func _save() -> void:
	report.failures = failures
	report.updated_utc = Time.get_datetime_string_from_system(true) + "Z"
	# Live audits can read the previous checkpoint throughout serialization.
	# Keep intermediate writes compact and the final manifest readable.
	var path := folder.path_join("captures.json")
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file != null:
		var saved := file.store_string(JSON.stringify(report, "" if report.run_status == "running" else "\t"))
		file.close()
		if saved and DirAccess.rename_absolute(temporary, path) == OK: return
	var message := "Cannot publish capture report " + path
	if message not in failures: failures.append(message)
	printerr(message)

func _run() -> void:
	folder = _arg("out", ProjectSettings.globalize_path("res://../build/world-map-lighting/captures"))
	var catalog_path := _arg("catalog", ProjectSettings.globalize_path("res://../build/world-map-lighting/catalog.json"))
	var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(catalog_path))
	if not loaded is Dictionary or not loaded.get("maps") is Array:
		printerr("Invalid catalog: " + catalog_path)
		quit(1)
		return
	catalog = loaded
	only = _arg("only", "").split(",", false)
	points = _arg("points", "").split(",", false)
	modes = _arg("modes", "raster,pt").split(",", false)
	phases = _arg("phases", "day,evening,night").split(",", false)
	ambient = float(_arg("ambient", "-1"))
	moon = float(_arg("moon", "-1"))
	frames_pt = int(_arg("pt-frames", "64"))
	startup_seconds = maxf(1.0, float(_arg("startup-seconds", "30")))
	if modes.is_empty() or phases.is_empty() or Array(modes).any(func(m: String) -> bool: return m not in ["raster", "pt"]) or Array(phases).any(func(p: String) -> bool: return not PHASES.has(p)):
		printerr("Invalid modes or phases")
		quit(1)
		return
	var selected: Array = catalog.maps.filter(func(m: Dictionary) -> bool: return only.is_empty() or m.key in only)
	if selected.is_empty():
		printerr("No selected maps")
		quit(1)
		return
	if "--list" in OS.get_cmdline_user_args():
		for sample: Dictionary in selected:
			print(JSON.stringify({"key": sample.key, "scenario": sample.load_scenario, "points": sample.points.filter(func(p: Dictionary) -> bool: return points.is_empty() or p.id in points)}))
		quit(0)
		return
	if "pt" in modes and not ELPathTracing.available():
		printerr("PT requires Forward+ Vulkan and supported GPU")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	report = {"schema_version": 1, "catalog_path": catalog_path, "catalog_sha256": FileAccess.get_sha256(catalog_path),
		"catalog_totals": catalog.totals, "source_sha256": _hashes(), "maps": {}, "captures": [],
		"settings": {"modes": modes, "phases": phases, "night_ambient_override": ambient, "moon_override": moon},
		"startup_limit_seconds": startup_seconds, "run_status": "running",
		"method": "Original scenario and chapter metadata loaded through the game view. Normal startup runs until playable and camera steady within the recorded limit; non-question intro lines are acknowledged and logged, never branch questions. White row0/maps/e2mission50 is held at its actual unacknowledged S02_P04 interlude dialogue. EL1 mission171/172/271/272 are held at their actual unmodified free spell lab, with both White Lord battles still queued. These authored checkpoints never count as playable openings. Then simulation is paused, interface hidden, fog revealed, script-hidden objects preserved. Catalog views use production perspective defaults. Models/native particle frames frozen; effect culling and lamps refreshed without advancing time. Procedural shader TIME can animate. Separate runs can have different scenario RNG/particle poses. New PT limits are explicitly sampled after frame_post_draw; older records without a sample marker retain periodic cached semantics.", "failures": []}
	var prior_path := folder.path_join("captures.json")
	if FileAccess.file_exists(prior_path):
		var prior: Variant = JSON.parse_string(FileAccess.get_file_as_string(prior_path))
		if prior is Dictionary: _resume(prior)
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	cycle = view.get_node("DayNight")
	cycle.set_process(false)
	cycle.scene_light = _scene_light
	view.set_process(false)
	view.settings.values.path_tracing = false
	view.path_tracing.set_enabled(false)
	view.settings.values.sharpening = 1
	view.settings.values.gamma = 0.0
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 0
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view.settings.values.shadows = true
	view.settings.values.soft_shadows = true
	view.settings.values.enhanced_water = true
	for sample: Dictionary in selected:
		if FileAccess.file_exists(folder.path_join("STOP")):
			stopped = true
			break
		if not await _map(sample):
			failures.append(sample.key + ": capture failed; see log")
		_save()
		if FileAccess.file_exists(folder.path_join("STOP")):
			stopped = true
			break
	if report.source_sha256 != _hashes(): failures.append("Source changed during capture run")
	report.run_status = "stopped" if stopped else "complete"
	_save()
	print("WORLD_MAP_CAPTURE_COMPLETE " + JSON.stringify({"maps": report.maps.size(), "captures": report.captures.size(), "failures": failures}))
	if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
	view.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)

func _scene_light() -> Dictionary:
	var result: Dictionary = view._day_night_light()
	if view.campaign_view != null:
		if ambient >= 0.0: result.night_ambient = ambient
		if moon >= 0.0: result.moon_energy = moon
	return result

func _map(sample: Dictionary) -> bool:
	var selected: Array = sample.points.filter(func(p: Dictionary) -> bool: return points.is_empty() or p.id in points)
	var opening := "--include-opening" in OS.get_cmdline_user_args() or "runtime-opening" in points
	if selected.is_empty() and not opening: return true
	print("WORLD_MAP_BEGIN " + sample.key)
	cycle.apply(false, 0, 0.0, ELDayNight.Context.HIDDEN)
	view.path_tracing.set_enabled(false)
	view.settings.values.path_tracing = false
	await _frames(3)
	await view._begin_campaign(sample.edition, sample.load_scenario.duplicate(true), 1)
	if view.campaign_view == null:
		printerr("Failed to open " + sample.key)
		return false
	var adventure: ELAdventureView = view.campaign_view
	var actual_id := str(adventure.state.map.id).replace("\\", "/").to_lower()
	if not actual_id.contains("/"): actual_id = "maps/" + actual_id
	if actual_id != sample.id:
		printerr("Wrong map: expected %s, got %s" % [sample.id, actual_id])
		return false
	view.menu.hide()
	view._hide_front_menu()
	view.set_process(false)
	var startup := await _settle_startup(adventure)
	if startup.status not in ["ready", INTERLUDE_STATUS, PREBATTLE_STATUS]: failures.append(sample.key + ": startup stopped: " + startup.status)
	if view.campaign_view != adventure or root.get_camera_3d() != adventure.camera:
		printerr("Startup switched away from the map: " + sample.key)
		return false
	adventure.paused = true
	adventure.set_process(false)
	adventure.ui.hide()
	adventure.following = -1
	adventure.script_camera_attached = false
	adventure.view_moved = true
	adventure.yaw_goal = INF
	adventure.view_goal = Vector2(-1, -1)
	ELFog.reveal_for_console(adventure.state, adventure.state.current_player, true)
	adventure.world.snap_fog = true
	adventure.world.sync_fog()
	for item: Dictionary in adventure.state.objects.values():
		adventure.world.fog_object(item, Vector2i(-1, -1), true)
	await _frames(90)
	_freeze(adventure)
	if opening:
		var interlude: bool = startup.status == INTERLUDE_STATUS
		var prebattle: bool = startup.status == PREBATTLE_STATUS
		selected.push_front({"id": "runtime-opening", "role": INTERLUDE_STATUS if interlude else (PREBATTLE_STATUS if prebattle else "runtime_opening"), "world_target": _v3(adventure.target),
			"camera": {"zoom": adventure.zoom, "yaw": adventure.yaw, "pitch": adventure.pitch},
			"reasons": ["Authored White50 interlude at unacknowledged native S02_P04 dialogue; a cutscene checkpoint, not a playable opening." if interlude else ("Authored EL1 final-step spell lab held open with no purchases and both White Lord battles queued; a prebattle checkpoint, not a playable opening." if prebattle else "Actual initial camera after scenario startup; covers script-selected starting hero/location.")]})
	var prior_points: Dictionary = report.maps.get(sample.key, {}).get("points", {})
	var startup_json := JSON.stringify(startup)
	var entry := {"key": sample.key, "edition": sample.edition, "id": sample.id, "title": sample.title,
		"load_scenario": sample.load_scenario, "scenario_warning": sample.scenario_warning,
		"startup": startup, "startup_json": startup_json, "startup_sha256": startup_json.sha256_text(),
		"seed": adventure.state.seed_value, "script_name": adventure.state.script_name,
		"runtime_objects": adventure.state.objects.size(), "world_errors": adventure.world.errors.duplicate(),
		"fog_revealed": true, "ui_hidden": true, "points": prior_points}
	report.maps[sample.key] = entry
	if not adventure.world.errors.is_empty(): failures.append(sample.key + ": world errors " + str(adventure.world.errors))
	for mode: String in modes:
		view.settings.values.path_tracing = mode == "pt"
		view.path_tracing.set_enabled(mode == "pt")
		for i in 600:
			await _frames(1)
			if view.path_tracing._committed == (mode == "pt") and (mode != "pt" or view.path_tracing._camera == adventure.camera): break
			if not view.path_tracing.failure_report.is_empty(): break
		if view.path_tracing._committed != (mode == "pt") or (mode == "pt" and view.path_tracing._camera != adventure.camera):
			printerr("Renderer did not settle: " + mode + " " + view.path_tracing.failure_report)
			return false
		for point: Dictionary in selected:
			_focus(adventure, point)
			_refresh(adventure, 0.0)
			var state := _point_state(adventure, point)
			entry.points[point.id] = state
			var fixed := adventure.camera.global_transform
			for phase: String in phases:
				cycle.phase = PHASES[phase]
				cycle.apply(true, 0, 0.0, view._day_night_context())
				_refresh(adventure, 0.0)
				await _frames(frames_pt if mode == "pt" else 12)
				await RenderingServer.frame_post_draw
				if mode == "pt": view.path_tracing._update_limits()
				if not adventure.camera.global_transform.is_equal_approx(fixed):
					printerr("Camera changed during paired capture")
					return false
				var reflection := _reflection_state(adventure)
				if not reflection.errors.is_empty():
					printerr("Water reflection did not follow focused camera: " + str(reflection.errors))
					return false
				var id: String = sample.key.replace(":", "-").replace("/", "-") + "-" + point.id + "-" + mode + "-" + phase
				var path := folder.path_join(id + ".png")
				var picture := root.get_texture().get_image()
				if picture == null or picture.save_png(path) != OK: return false
				var environment := adventure.world.environment
				var camera_state := {}
				for key: String in ["actual_target", "camera_position", "fov", "zoom", "yaw", "pitch", "viewport_size"]: camera_state[key] = state[key]
				var record := {"id": id, "map_key": sample.key, "point_id": point.id, "mode": mode, "phase": phase,
					"startup_status": startup.status, "startup_sha256": startup_json.sha256_text(),
					"startup_checkpoint": startup.get("checkpoint_identity", {}), "catalog_sha256": report.catalog_sha256,
					"path": path, "image_size": [picture.get_width(), picture.get_height()], "sha256": FileAccess.get_sha256(path),
					"clock_phase": cycle.phase, "ambient_energy": environment.ambient_light_energy,
					"directional_energy": adventure.world.sun.light_energy, "gain": environment.get_meta(ELDayNight.LIGHT_GAIN, 1.0),
					"pt_active": view.path_tracing._committed, "pt_limits": view.path_tracing.limits_report,
					"pt_limits_sample": "forced_after_frame_post_draw" if mode == "pt" else "pt_inactive", "point_state": camera_state,
					"water_reflection": reflection, "lights": _lamps(adventure.world), "source_sha256": report.source_sha256}
				report.captures = report.captures.filter(func(old: Dictionary) -> bool: return old.id != id)
				report.captures.append(record)
				_post_capture(record)
				print("WORLD_MAP_CAPTURE " + id)
			_save()
	return true

static func _is_authored_interlude(state: ELAdventureSession) -> bool:
	if state.map.profile.id != "el2" or ELArchive.key(state.map.id).trim_prefix("maps/") != "e2mission50": return false
	if ELArchive.key(state.script_name) != INTERLUDE_SCRIPT: return false
	var progress: Dictionary = state.scenario.get(ELSecondCampaign.KEY, {})
	return progress.get("current") == "White" and int(progress.get("row", -1)) == 0

## The four first-game finales never expose ordinary map control. Read the
## actual, untouched spell-lab visit and queued opponents; never close the shop
## or manufacture a playable state just to satisfy the capture runner.
static func _prebattle_checkpoint(director: ELAdventureDirector) -> Dictionary:
	var state := director.state
	var id := ELArchive.key(state.map.id).trim_prefix("maps/")
	if state.map.profile.id != "el1" or not PREBATTLE_MAPS.has(id) or ELArchive.key(state.script_name) != "maps/" + id: return {}
	var expected: Array = PREBATTLE_MAPS[id]
	var progress: Dictionary = state.scenario.get("progress", {})
	if state.scenario.get("campaign") != true or state.scenario.get("opening") != true: return {}
	if progress.get("campaign") != expected[0] or int(progress.get("number", -1)) != 8 or int(progress.get("subnumber", -1)) != expected[1]: return {}
	if not director.dialogue.is_empty() or not state.commands.is_empty() or not director.movement.is_empty() or director.actions_running() or director.encounter != null or not state.outcome.is_empty(): return {}
	var shop := director.first_shop
	if shop == null or shop.state != state or shop.finished or shop.preview or not shop.error.is_empty() or not shop.free_exchange(): return {}
	var hero := state.object(shop.hero_id)
	var building := state.object(shop.shop_id)
	if shop.hero_id != state.main_hero or hero.get("type") != "hero" or hero.get("alive") != true or hero.get("owner") != state.current_player: return {}
	if building.get("type") != "el1_spell_shop" or building.get("group") != "laboratories" or building.get("alive") != true or building.get("visible") != true or building.get("enabled") != true: return {}
	if shop.pending.any(func(card: String) -> bool: return not card.is_empty()) or shop.cards != hero.get("cards", []) or shop.uses != hero.get("rune_uses", []): return {}
	var strategy: Dictionary = director.strategy
	var combats: Array = strategy.get("combats", [])
	if strategy.get("phase") != "combat" or int(strategy.get("index", -1)) != 0 or combats.size() != 2 or not strategy.get("actors", []).is_empty(): return {}
	var opponents := []
	var opponent_ids := []
	for i in 2:
		var pair: Variant = combats[i]
		if not pair is Array or pair.size() != 2 or int(pair[0]) != shop.hero_id: return {}
		var opponent := state.object(int(pair[1]))
		if opponent.get("type") != "hero" or opponent.get("alive") != true or opponent.get("name") != ["White Lord I", "White Lord II"][i]: return {}
		opponents.append({"uid": opponent.uid, "name": opponent.name, "type": opponent.type, "alive": opponent.alive})
		opponent_ids.append(opponent.uid)
	return {"identity": {"edition": "el1", "map_id": "maps/" + id, "script_name": "maps/" + id,
		"campaign": expected[0], "campaign_number": 8, "campaign_subnumber": expected[1],
		"checkpoint_kind": "unmodified_free_spell_lab", "hero_uid": shop.hero_id, "shop_uid": shop.shop_id, "opponent_uids": opponent_ids},
		"campaign_progress": progress.duplicate(true), "scenario_opening": state.scenario.opening,
		"shop": {"hero_uid": shop.hero_id, "shop_uid": shop.shop_id, "name": building.name, "type": building.type, "group": building.group,
			"alive": building.alive, "visible": building.visible, "enabled": building.enabled,
			"free_exchange": shop.free_exchange(), "preview": shop.preview, "finished": shop.finished,
			"pending": shop.pending.duplicate(), "cards_unchanged": shop.cards == hero.cards, "uses_unchanged": shop.uses == hero.rune_uses},
		"hero": {"uid": hero.uid, "name": hero.name, "type": hero.type, "alive": hero.alive, "owner": hero.owner},
		"opponents": opponents, "strategy": strategy.duplicate(true), "command_queue": state.commands.duplicate(true),
		"dialogue": director.dialogue.duplicate(true), "movement_empty": director.movement.is_empty(), "actions_running": director.actions_running()}

static func _prebattle_notice_matches(checkpoint: Dictionary, notice: Dictionary, deferred: Dictionary) -> bool:
	if checkpoint.is_empty(): return false
	var identity: Dictionary = checkpoint.identity
	return notice.get("kind") == "building_message" and notice.get("box") == "first" \
		and notice.get("key") == "T_MB_TAKE_SHOP" and notice.get("site_notice") == true and not notice.get("question", false) \
		and notice.get("picture") == ["object", identity.shop_uid] and notice.get("resources", []).is_empty() \
		and deferred.get("kind") == "el1_spell_shop" and deferred.get("hero") == identity.hero_uid and deferred.get("shop") == identity.shop_uid

func _camera_snapshot(adventure: ELAdventureView) -> Dictionary:
	var camera := adventure.camera
	var viewport := camera.get_viewport().get_visible_rect().size
	return {"actual_target": _v3(adventure.target), "camera_position": _v3(camera.global_position),
		"fov": camera.fov, "zoom": adventure.zoom, "yaw": adventure.yaw, "pitch": adventure.pitch,
		"viewport_size": [viewport.x, viewport.y]}

func _settle_startup(adventure: ELAdventureView) -> Dictionary:
	var started := Time.get_ticks_msec()
	var steady_since := started
	var previous := adventure.camera.global_transform
	var result := {"status": "timeout", "frames": 0, "acknowledged_intro_lines": [], "acknowledged_notices": [], "elapsed_ms": 0}
	# Native final-map labs start paused behind their capture announcement.
	# Preserve that modal pause; ordinary scripted introductions keep ticking.
	if _prebattle_checkpoint(adventure.director).is_empty(): adventure.paused = false
	adventure.set_process(true)
	while true:
		await _frames(1)
		result.frames += 1
		var director := adventure.director
		if not director.error.is_empty() or not adventure.error.is_empty():
			result.status = "error"
			result.error = director.error + " " + adventure.error
			break
		if director.encounter != null:
			result.status = "encounter"
			break
		if not adventure.state.outcome.is_empty():
			result.status = "outcome"
			break
		var now := Time.get_ticks_msec()
		if not adventure.camera.global_transform.is_equal_approx(previous): steady_since = now
		previous = adventure.camera.global_transform
		if not director.dialogue.is_empty():
			if director.dialogue.get("question", false):
				result.status = "question"
				break
			if _is_authored_interlude(adventure.state) and director.dialogue.get("text_id") == INTERLUDE_DIALOGUE:
				# The original interlude never yields player control. Keep its
				# real dialogue/command queue intact while the authored lens
				# finishes easing, then freeze this one explicit checkpoint.
				if adventure._mission_fade == null and now - steady_since >= 250:
					result.status = INTERLUDE_STATUS
					result.checkpoint_identity = {"edition": "el2", "map_id": INTERLUDE_SCRIPT, "script_name": INTERLUDE_SCRIPT,
						"campaign": "White", "campaign_row": 0, "dialogue_id": INTERLUDE_DIALOGUE,
						"dialogue_unacknowledged": true, "pending_command_count": adventure.state.commands.size()}
					result.checkpoint = {"dialogue": director.dialogue.duplicate(true), "command_queue": adventure.state.commands.duplicate(true),
						"camera": _camera_snapshot(adventure), "exclusive": adventure.state.exclusive,
						"campaign_progress": adventure.state.scenario.get(ELSecondCampaign.KEY, {}).duplicate(true)}
					break
				if now - started >= int(startup_seconds * 1000.0): break
				continue
			if result.acknowledged_intro_lines.size() >= 16:
				result.status = "intro_limit"
				break
			result.acknowledged_intro_lines.append(director.dialogue.duplicate(true))
			director.acknowledge()
		var prebattle := _prebattle_checkpoint(director)
		if not prebattle.is_empty() and adventure.building_message != null and result.acknowledged_notices.is_empty() \
			and _prebattle_notice_matches(prebattle, adventure.building_message.data, adventure.deferred_shop):
			var notice := adventure.building_message.data.duplicate(true)
			notice.acknowledged_via = "native_OK"
			result.acknowledged_notices.append(notice)
			# The normal OK path opens the already queued shop. It does not
			# accept a purchase, close the lab, or advance either battle.
			adventure._close_building_message()
		if not prebattle.is_empty() and adventure.first_shop != null and adventure.first_shop.trade == director.first_shop and now - steady_since >= 250 and now - started >= 300:
			result.status = PREBATTLE_STATUS
			result.checkpoint_identity = prebattle.identity
			prebattle.erase("identity")
			prebattle.camera = _camera_snapshot(adventure)
			prebattle.shop_ui_open = true
			result.checkpoint = prebattle
			break
		var initialized := adventure.state.map.profile.id == "el1" or int(adventure.state.ambience.get("tick", 0)) >= 2
		var ready := initialized and director.can_move() and director.movement.is_empty() and not director.actions_running() and adventure.state.commands.is_empty() and not adventure.state.camera_locked and adventure._mission_fade == null
		if ready and now - steady_since >= 250 and now - started >= 300:
			result.status = "ready"
			break
		if now - started >= int(startup_seconds * 1000.0): break
	result.elapsed_ms = Time.get_ticks_msec() - started
	result.ambience_tick = adventure.state.ambience.get("tick", 0)
	result.current_player = adventure.state.current_player
	result.pending_commands = adventure.state.commands.size()
	result.camera_locked = adventure.state.camera_locked
	result.visible_player_heroes = []
	for item: Dictionary in adventure.state.objects.values():
		if item.get("type", "") == "hero" and item.get("alive", true) and item.get("visible", true) and item.get("owner", -1) == adventure.state.current_player:
			result.visible_player_heroes.append({"uid": item.uid, "name": item.name, "tile": [item.x, item.y], "figure": item.get("figure", "")})
	print("WORLD_MAP_STARTUP " + JSON.stringify(result))
	return result

func _focus(adventure: ELAdventureView, point: Dictionary) -> void:
	var target: Array = point.world_target
	adventure.target = Vector3(float(target[0]), float(target[1]), float(target[2]))
	adventure.zoom = float(point.camera.zoom)
	adventure.yaw = float(point.camera.yaw)
	adventure.pitch = float(point.camera.pitch)
	adventure._clamp_target()
	adventure._update_camera()

func _freeze(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children(): _freeze(child)

func _refresh(adventure: ELAdventureView, delta: float) -> void:
	_refresh_effects(adventure, delta)
	adventure.world.object_lights.sync()
	var terrain := adventure.world.terrain
	if DisplayServer.get_name() != "headless" and terrain.material != null and terrain.material.get_shader_parameter("water_enabled") == true:
		terrain._update_water_reflection()

func _refresh_effects(node: Node, delta: float) -> void:
	if node is ELAdventureEffects:
		node._cull_all()
		node._process(delta)
	for child: Node in node.get_children(): _refresh_effects(child, delta)

func _v3(at: Vector3) -> Array: return [at.x, at.y, at.z]

func _point_state(adventure: ELAdventureView, point: Dictionary) -> Dictionary:
	var camera := adventure.camera
	var viewport := camera.get_viewport().get_visible_rect().size
	var objects := []
	var art := ELAdventureArt.new(adventure.state.map)
	for item: Dictionary in adventure.state.objects.values():
		if not item.get("alive", true) or not item.get("placed", true) or not item.get("visible", true): continue
		var definition := art.resolve(item)
		if definition.is_empty(): continue
		var center := ELAdventureGrid.center(item, definition.get("row", {})) - Vector2.ONE * 0.5
		var at := adventure.world.ground_position(center.x, center.y)
		if camera.is_position_behind(at): continue
		var screen := camera.unproject_position(at)
		if not Rect2(Vector2.ZERO, viewport).grow(30.0).has_point(screen): continue
		objects.append({"uid": item.uid, "name": item.name, "type": item.type, "model": definition.get("model", ""),
			"texture": definition.get("texture", ""), "unit": definition.get("unit", false), "world": _v3(at),
			"screen_anchor": [screen.x, screen.y], "visibility_note": "Projected placement anchor; occlusion is checked visually."})
	return {"id": point.id, "catalog_point": point, "actual_target": _v3(adventure.target),
		"camera_position": _v3(camera.global_position), "fov": camera.fov, "zoom": adventure.zoom,
		"yaw": adventure.yaw, "pitch": adventure.pitch, "viewport_size": [viewport.x, viewport.y], "objects": objects}

func _lamps(node: Node) -> Array:
	var result := []
	if node is OmniLight3D and node.is_visible_in_tree() and node.light_energy > 0:
		result.append({"path": str(node.get_path()), "position": _v3(node.global_position), "energy": node.light_energy,
			"colour": [node.light_color.r, node.light_color.g, node.light_color.b], "range": node.omni_range,
			"owner": str(node.get_meta("map_light_owner", "")), "primary": node.get_meta("map_light_primary", true)})
	for child: Node in node.get_children(): result.append_array(_lamps(child))
	return result


## The simulation is frozen, so record the native mirror once per saved view.
## The pose equation below is an assertion only: _refresh calls the actual
## ELAdventureTerrain method to update the mirror before the settled frames.
func _reflection_state(adventure: ELAdventureView) -> Dictionary:
	var terrain := adventure.world.terrain
	var camera := adventure.camera
	var enabled: bool = terrain.material != null and terrain.material.get_shader_parameter("water_enabled") == true
	var visible := terrain.is_visible_in_tree() and terrain._water_in_view(camera)
	var active := terrain._mirror_active
	var result := {"sample": "after_frame_post_draw", "refresh_method": "ELAdventureTerrain._update_water_reflection",
		"water_enabled": enabled, "water_in_view": visible, "active": active,
		"material_active": terrain.material != null and terrain.material.get_shader_parameter("water_reflection_enabled") == true,
		"source_camera_is_current": terrain.get_viewport().get_camera_3d() == camera,
		"source": _reflection_camera_state(camera, camera.get_camera_transform()), "mirror": {},
		"viewport_size": [], "source_render_size": [], "continuous_updates": false,
		"world_matches": false, "environment_matches": false, "errors": []}
	var dimensions := terrain.get_viewport().get_texture().get_size()
	result.source_render_size = [dimensions.x, dimensions.y]
	if result.source_camera_is_current != true: result.errors.append("Reflection source is not the active main camera")
	if active != (enabled and visible): result.errors.append("Native reflection activation does not match visible enabled water")
	if result.material_active != active: result.errors.append("Terrain sampler activation differs from the native mirror")
	if is_instance_valid(terrain._reflection):
		result.viewport_size = [terrain._reflection.size.x, terrain._reflection.size.y]
		result.continuous_updates = terrain._reflection.render_target_update_mode == SubViewport.UPDATE_ALWAYS
		result.world_matches = terrain._reflection.world_3d == camera.get_world_3d()
	if is_instance_valid(terrain._mirror_camera):
		var mirror := terrain._mirror_camera
		result.mirror = _reflection_camera_state(mirror, mirror.global_transform)
		result.environment_matches = mirror.environment == camera.environment
		if active:
			var pose := camera.get_camera_transform()
			var flip := Vector3(1.0, -1.0, 1.0)
			var expected := Transform3D(Basis(-pose.basis.x * flip, pose.basis.y * flip, pose.basis.z * flip), pose.origin * flip)
			if not mirror.global_transform.is_equal_approx(expected): result.errors.append("Native mirror pose does not follow the focused camera")
			for property: String in ["projection", "keep_aspect", "fov", "size", "near", "far"]:
				if not is_equal_approx(float(mirror.get(property)), float(camera.get(property))): result.errors.append("Native mirror lens differs: " + property)
			if not mirror.frustum_offset.is_equal_approx(Vector2(-camera.frustum_offset.x, camera.frustum_offset.y)):
				result.errors.append("Native mirror frustum offset differs")
	elif active:
		result.errors.append("Active native mirror camera is missing")
	if active:
		if not result.continuous_updates: result.errors.append("Active native mirror viewport is not rendering")
		if not result.world_matches or not result.environment_matches: result.errors.append("Native mirror world/environment is stale")
		var scale_factor := minf(0.75, 1024.0 / maxf(dimensions.x, dimensions.y))
		var expected_size := Vector2i((dimensions * scale_factor).round()).max(Vector2i(2, 2))
		if not is_instance_valid(terrain._reflection) or terrain._reflection.size != expected_size:
			result.errors.append("Native mirror viewport dimensions are stale")
	return result

func _reflection_camera_state(camera: Camera3D, pose: Transform3D) -> Dictionary:
	return {"transform": {"origin": _v3(pose.origin), "x": _v3(pose.basis.x), "y": _v3(pose.basis.y), "z": _v3(pose.basis.z)},
		"lens": {"projection": camera.projection, "keep_aspect": camera.keep_aspect,
			"fov": camera.fov, "size": camera.size, "near": camera.near, "far": camera.far,
			"frustum_offset": [camera.frustum_offset.x, camera.frustum_offset.y]}}
