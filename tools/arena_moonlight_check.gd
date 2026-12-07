extends SceneTree
## Outdoor battles at night are lit by the moon: the arena's own directional
## light, in a cool colour, with no added local lamps or hovering sprites.
## Uses installed games from user://profiles.json when present.
var checks := 0
var failures := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	var named := ProjectSettings.get_global_class_list().map(func(entry: Dictionary) -> String: return str(entry.get("class", "")))
	check(not named.has("ELArenaNightLights"), "no hovering night-fire helper remains")
	var moon := ELDayNight.ARENA_MOON_COLOUR.srgb_to_linear()
	check(moon.b > moon.r and moon.b > moon.g, "battle moonlight is cool")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var paths: Dictionary = saved if saved is Dictionary else {}
	if paths.is_empty(): print("SKIP: actual arenas require installed games in user://profiles.json")
	for edition: String in paths:
		var profile := ELProfile.new()
		if not profile.mount(edition, paths[edition]): continue
		for arena_id: String in ["Blue.002", "Red.001"]:
			_arena(profile, edition, arena_id)
	print("ARENA MOONLIGHT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _arena(profile: ELProfile, edition: String, arena_id: String) -> void:
	var arena := ELArena.new()
	root.add_child(arena)
	if not arena.build(profile, arena_id):
		check(false, "%s %s builds" % [edition, arena_id])
		arena.free()
		return
	arena.set_process(false)
	var authored := arena.light.light_color
	var energy := arena.light.light_energy
	var cycle := ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return {"light": arena.light, "environment": arena.environment_settings,
		"night_ambient": ELDayNight.ARENA_NIGHT_AMBIENT, "moon_energy": ELDayNight.ARENA_MOON_ENERGY, "moon_colour": ELDayNight.ARENA_MOON_COLOUR}
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	arena._process(0.0)
	var lamps := []
	_lamps(arena, lamps)
	check(lamps.is_empty(), "%s %s: night adds no local lamps or glowing sprites to the arena" % [edition, arena_id])
	check(arena.light.light_color == ELDayNight.ARENA_MOON_COLOUR and arena.light.light_energy > 0.0 and arena.light.basis.z.y > 0.0,
		"%s %s: the moon is the arena's directional light, above the horizon" % [edition, arena_id])
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	arena._process(0.0)
	check(arena.light.light_color == authored and is_equal_approx(arena.light.light_energy, energy), "%s %s: day keeps the authored sun" % [edition, arena_id])
	cycle.free()
	arena.free()

func _lamps(node: Node, result: Array) -> void:
	if node is OmniLight3D or node is SpotLight3D: result.append(node)
	for child: Node in node.get_children(): _lamps(child, result)
