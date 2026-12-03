extends SceneTree
## A broader review of actual installed scenes, with fixed camera/poses and
## day/night pairs. Use an isolated APPDATA containing only profiles.json.
## godot --path game --rendering-method forward_plus --rendering-driver vulkan --script ../tools/day_night_gallery_capture.gd -- --shots=<folder>
## --list checks availability without rendering; --only=el1-blue-001 selects
## one case. Repeating a selected case updates its entry in gallery.json.
## --no-maps skips the two adventure views. No player preferences are saved.

const ARENAS := [
	{"id": "el1-green-001", "edition": "el1", "scene": "Green.001", "title": "Vital forest"},
	{"id": "el1-red-001", "edition": "el1", "scene": "Red.001", "title": "Chaot desert"},
	{"id": "el1-blue-001", "edition": "el1", "scene": "Blue.001", "title": "Snowy waterfall"},
	{"id": "el1-black-001", "edition": "el1", "scene": "Black.001", "title": "Synthet wasteland"},
	{"id": "el2-blue-001", "edition": "el2", "scene": "Blue.001", "title": "Kinet mountains"},
	{"id": "el2-blue-002", "edition": "el2", "scene": "Blue.002", "title": "Snowy water channels"},
	{"id": "el2-ship-001", "edition": "el2", "scene": "Ship.001", "title": "Ship at sea"},
	{"id": "el2-chaotscity-001", "edition": "el2", "scene": "ChaotsCity.001", "title": "Chaot city"},
	{"id": "el2-synthetscity-001", "edition": "el2", "scene": "SynthetsCity.001", "title": "Synthet city"},
	{"id": "el2-dungeon-001", "edition": "el2", "scene": "Dungeon.001", "title": "Enclosed hall (control)"},
]
var view: Node
var cycle: ELDayNight
var folder := ""
var only := PackedStringArray()
var include_maps := true
var listing := false
var records: Array = []

func _initialize() -> void: _run.call_deferred()

func _selected(id: String) -> bool:
	return only.is_empty() or id in only

func _frames(count: int) -> void:
	for i in count:
		view.ai_clock = -1000.0
		await process_frame

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=").split(",", false)
		if arg == "--no-maps": include_maps = false
		if arg == "--list": listing = true
	if folder.is_empty(): folder = OS.get_user_data_dir().path_join("night_lighting_review")
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0, true)
	if not listing and not ELPathTracing.available():
		printerr("This gallery requires Forward+ Vulkan and hardware path tracing.")
		quit(1)
		return
	root.size = Vector2i(1280, 800)
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	cycle = view.get_node("DayNight")
	cycle.set_process(false)
	var available := true
	for sample: Dictionary in ARENAS:
		if not _selected(sample.id): continue
		var found: bool = view.profiles.has(sample.edition) and view.profiles[sample.edition].table("CombatSceneDB").has(sample.scene)
		print("AVAILABLE: %s %s" % [sample.id, found])
		available = available and found
	for edition: String in ["el1", "el2"]:
		if include_maps and _selected(edition + "-map"):
			var found := not _scenario(edition).is_empty()
			print("AVAILABLE: %s-map %s" % [edition, found])
			available = available and found
	if listing or not available:
		await _finish(0 if available else 1)
		return
	var previous: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("gallery.json"))) if FileAccess.file_exists(folder.path_join("gallery.json")) else null
	if previous is Dictionary and previous.get("cases") is Array: records = previous.cases
	view.settings.values.path_tracing = true
	view.path_tracing.set_enabled(true)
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
	for sample: Dictionary in ARENAS:
		if not _selected(sample.id): continue
		view.set_process(true)
		cycle.apply(false, 0, 0.0, ELDayNight.Context.HIDDEN)
		view._start(sample.edition, {"arena": sample.scene})
		view.menu.hide()
		view._hide_front_menu()
		await _frames(90)
		view.set_process(false)
		_freeze_scripts(view.stage)
		if not await _pair(sample, view.camera, view.arena.environment_settings, view.arena.light):
			await _finish(1)
			return
	for edition: String in ["el1", "el2"]:
		if include_maps and _selected(edition + "-map"):
			if not await _map(edition):
				await _finish(1)
				return
	await _finish(0)

func _scenario(edition: String) -> Dictionary:
	if not view.profiles.has(edition): return {}
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(view.profiles[edition], "Good" if edition == "el1" else "Blue") or campaign.scenarios.is_empty(): return {}
	if edition == "el1":
		for sample: Dictionary in campaign.scenarios:
			if str(sample.get("file_name", "")).to_lower() == "mission21": return sample
	return campaign.scenarios[0]

func _map(edition: String) -> bool:
	view.set_process(true)
	cycle.apply(false, 0, 0.0, ELDayNight.Context.HIDDEN)
	await view._begin_campaign(edition, _scenario(edition), 1)
	if view.campaign_view == null:
		printerr("Cannot open " + edition + " adventure map")
		return false
	await _frames(240)
	for message in 12:
		if view.campaign_view.director.dialogue.is_empty(): break
		view.campaign_view.director.acknowledge()
		await _frames(45)
	await _frames(60)
	view.set_process(false)
	_freeze_scripts(view.campaign_view)
	var adventure: ELAdventureView = view.campaign_view
	adventure.world.object_lights.sync()
	var sample := {"id": edition + "-map", "edition": edition, "scene": adventure.state.map.id,
		"title": "Adventure map — " + adventure.state.map.id, "kind": "map"}
	return await _pair(sample, adventure.camera, adventure.world.environment, adventure.world.sun)

## Freeze simulation, hero pose, effect frames, wind phase and cloud offsets.
## Renderer shader TIME (procedural water/mist) still advances naturally.
func _freeze_scripts(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children(): _freeze_scripts(child)

func _pair(sample: Dictionary, camera: Camera3D, environment: Environment, light: DirectionalLight3D) -> bool:
	if camera != root.get_camera_3d() or camera.environment != environment:
		printerr("Wrong active camera/environment for " + sample.id)
		return false
	for frame in 600:
		if view.path_tracing._committed and view.path_tracing._camera == camera: break
		if not view.path_tracing.failure_report.is_empty(): break
		await _frames(1)
	if not view.path_tracing._committed or view.path_tracing._camera != camera:
		printerr("PT did not activate for %s: %s" % [sample.id, view.path_tracing.failure_report])
		return false
	var transform := camera.global_transform
	var record := sample.duplicate()
	record.kind = sample.get("kind", "arena")
	record.outdoors = record.kind == "map" or ELDayNight.outdoor_arena(sample.scene)
	record.measurements = []
	for mode in [1, 3]:
		cycle.apply(true, mode, 0.0, int(view._day_night_context()))
		if record.kind == "arena":
			view.arena._sync_light()
			view.effects.sync_scene_light()
		elif view.campaign_view.effects != null:
			view.campaign_view.effects.sync_weather_light()
		await _frames(90)
		await RenderingServer.frame_post_draw
		if not camera.global_transform.is_equal_approx(transform):
			printerr("Camera moved during " + sample.id)
			return false
		var name := "day" if mode == 1 else "night"
		var path := folder.path_join(sample.id + "-" + name + ".png")
		var image := root.get_texture().get_image()
		if image == null or image.save_png(path) != OK:
			printerr("Could not capture " + path)
			return false
		record[name] = path
		record.measurements.append({"time": name, "phase": cycle.phase, "ambient_energy": environment.ambient_light_energy,
			"directional_energy": light.light_energy, "gain": environment.get_meta(ELDayNight.LIGHT_GAIN, 1.0),
			"pt_active": view.path_tracing._committed, "camera_position": [camera.position.x, camera.position.y, camera.position.z]})
		print("CAPTURE: " + path)
	record.camera_fixed = true
	records = records.filter(func(old: Dictionary) -> bool: return old.id != sample.id)
	records.append(record)
	var report := FileAccess.open(folder.path_join("gallery.json"), FileAccess.WRITE)
	if report == null: return false
	report.store_string(JSON.stringify({"renderer": RenderingServer.get_current_rendering_method(), "path_tracing": true,
		"resolution": [root.size.x, root.size.y], "note": "Fixed camera, model pose, effect frames, wind and cloud offsets. Procedural shader-time water and mist may still animate.", "cases": records}, "\t"))
	report.close()
	print("PAIR: %s %s" % [sample.id, JSON.stringify(record.measurements)])
	return true

func _finish(code: int) -> void:
	if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
	view.queue_free()
	await process_frame
	await process_frame
	quit(code)
