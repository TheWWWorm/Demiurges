extends SceneTree
## Controlled actual-light comparisons, never a post-process colour grade.
## Requires hardware PT and isolated APPDATA. --scene=Red.001 --edition=el2
var view: Node
var folder := ProjectSettings.globalize_path("res://../build/night-lighting-balance")
var arena_id := "Red.001"
var edition := "el2"
var records: Array = []
var hero_fixture := ""
var pair_id := ""
var fill_check := false
var readability_check := false
var shadow_check := false

func _initialize() -> void: _run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		view.ai_clock = -1000.0
		await process_frame

func _freeze_models(node: Node) -> void:
	if node is ELModel: node.set_process(false)
	for child: Node in node.get_children(): _freeze_models(child)

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="): arena_id = arg.trim_prefix("--scene=")
		if arg.begins_with("--edition="): edition = arg.trim_prefix("--edition=")
		if arg.begins_with("--out="): folder = arg.trim_prefix("--out=")
		if arg.begins_with("--heroes="): hero_fixture = arg.trim_prefix("--heroes=")
		if arg.begins_with("--pair="): pair_id = arg.trim_prefix("--pair=")
		if arg == "--fill-check": fill_check = true
		if arg == "--readability-check": readability_check = true
		if arg == "--shadow-check": shadow_check = true
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 800)
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.day_night_cycle = false
	view.settings.values.auto_camera = false
	view.settings.values.movies = 0
	view.settings.values.show_tutorial = false
	view.settings.values.gamma = 0.0
	view.settings.values.sharpening = 1
	view.settings.values.shadows = true
	view.settings.values.soft_shadows = true
	view.settings.values.enhanced_water = true
	var options := {"arena": arena_id}
	if not hero_fixture.is_empty():
		var pairs: Variant = JSON.parse_string(FileAccess.get_file_as_string(hero_fixture))
		if pairs is Dictionary:
			for pair: Dictionary in pairs.get(edition, []):
				if pair_id.is_empty() or pair.id == pair_id:
					options.players = pair.players
					break
		if not options.has("players"):
			printerr("Missing hero pair: ", hero_fixture, " ", pair_id)
			quit(1)
			return
	view._start(edition, options)
	view.menu.hide()
	view._hide_front_menu()
	await _frames(60)
	view.set_process(false)
	_freeze_models(view.stage)
	var cycle: ELDayNight = view.get_node("DayNight")
	cycle.apply(false, 0, 0.0, ELDayNight.Context.HIDDEN)
	cycle.set_process(false)
	var arena: ELArena = view.arena
	var noon := arena.light.basis.z.normalized()
	var base_sun := arena.light.light_energy
	var base_ambient := arena.environment_settings.ambient_light_energy
	var cases := [
		["current", 0.06, 0.08, 0.0, 1.0],
		["low_fill", 0.008, 0.05, 0.0, 1.0],
		["moon_low", 0.008, 0.045, 55.0, 0.6],
		["moon_medium", 0.012, 0.055, 55.0, 0.65],
		["local_dark", 0.006, 0.025, 55.0, 0.6],
	]
	if fill_check:
		cases = [
			["baseline", 0.012, 0.055, 55.0, 0.65],
			["fill_018", 0.018, 0.055, 55.0, 0.65],
			["fill_024", 0.024, 0.055, 55.0, 0.65],
			["day", 1.0, 1.0, 0.0, 1.0],
		]
	if readability_check:
		cases = [
			["baseline", 0.012, 0.055, 55.0, 0.65],
			["moon_080", 0.024, 0.08, 55.0, 0.65],
			["balanced_040", 0.04, 0.08, 55.0, 0.65],
			["balanced_060", 0.06, 0.10, 55.0, 0.65],
		]
	if shadow_check:
		cases = [
			["balanced_040", 0.04, 0.08, 55.0, 0.65],
			["fill_080", 0.08, 0.08, 55.0, 0.65],
			["fill_120", 0.12, 0.08, 55.0, 0.65],
		]
	for mode: String in ["pt", "raster"]:
		view.settings.values.path_tracing = mode == "pt"
		view.path_tracing.set_enabled(mode == "pt")
		if mode == "pt":
			for i in 600:
				if view.path_tracing._committed: break
				if not view.path_tracing.failure_report.is_empty(): break
				await _frames(1)
			if not view.path_tracing._committed:
				printerr("PT failed: ", view.path_tracing.failure_report)
				quit(1)
				return
		for sample: Array in cases:
			var direction := Vector3(noon.x, noon.y * float(sample[4]), noon.z).rotated(Vector3.UP, deg_to_rad(float(sample[3]))).normalized()
			arena.light.basis = Basis.looking_at(-direction, Vector3.FORWARD if absf(direction.y) > 0.99 else Vector3.UP)
			arena.light.light_energy = base_sun * float(sample[2])
			arena.environment_settings.ambient_light_energy = base_ambient * float(sample[1])
			arena.environment_settings.set_meta(ELDayNight.LIGHT_GAIN, sample[1])
			arena._sync_light()
			if mode == "pt": view.path_tracing._effect.history_reset = true
			await _frames(90 if mode == "pt" else 30)
			await RenderingServer.frame_post_draw
			var name := "%s-%s-%s-%s.png" % [edition, arena_id.to_lower().replace(".", "-"), mode, sample[0]]
			root.get_texture().get_image().save_png(folder.path_join(name))
			records.append({"path": folder.path_join(name), "mode": mode, "variant": sample[0], "ambient_factor": sample[1], "moon_factor": sample[2], "moon_direction": [direction.x, direction.y, direction.z], "base_sun": base_sun, "base_ambient": base_ambient,
				"actual_sun": arena.light.light_energy, "actual_ambient": arena.environment_settings.ambient_light_energy,
				"sky_setting": view.settings.values.sky_light, "heroes": options.get("players", [])})
			print("BALANCE: ", name)
	var file := FileAccess.open(folder.path_join("comparisons.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(records, "\t"))
	file.close()
	view.queue_free()
	await process_frame
	await process_frame
	quit()
