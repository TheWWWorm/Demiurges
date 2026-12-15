extends SceneTree
## Outdoor battles at night are lit by the moon: the arena's own directional
## light, in a cool colour. Only authored scenery may add local lamps.
## The battle moon rides high on the viewer's side and overlaps the sun
## through both twilights, so dusk and dawn are never darker than the night.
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
	_path()
	_handoff()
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
	_raster_shadows(arena, "%s %s" % [edition, arena_id])
	var authored := arena.light.light_color
	var energy := arena.light.light_energy
	var cycle := ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return {"light": arena.light, "environment": arena.environment_settings,
		"night_ambient": ELDayNight.ARENA_NIGHT_AMBIENT, "moon_energy": ELDayNight.ARENA_MOON_ENERGY, "moon_colour": ELDayNight.ARENA_MOON_COLOUR,
		"moon_view": Vector3.BACK}
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	arena._process(0.0)
	var lamps := []
	_lamps(arena, lamps)
	if arena_id == "Red.001":
		check(not lamps.is_empty() and lamps.all(func(lamp): return lamp in arena._window_lamps and lamp.light_color.b > lamp.light_color.r and lamp.visible), "%s Red Sands: only blue rune lights supplement the moon" % edition)
	else:
		check(lamps.is_empty(), "%s %s: no local lamps" % [edition, arena_id])
	check(arena.light.light_color == ELDayNight.ARENA_MOON_COLOUR and arena.light.light_energy > 0.0 and arena.light.basis.z.y > 0.0,
		"%s %s: the moon is the arena's directional light, above the horizon" % [edition, arena_id])
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	arena._process(0.0)
	check(arena.light.light_color == authored and is_equal_approx(arena.light.light_energy, energy), "%s %s: day keeps the authored sun" % [edition, arena_id])
	cycle.free()
	arena.free()

func _raster_shadows(arena: ELArena, label: String) -> void:
	var light := arena.light
	var authored := light.basis
	arena.set_shadow_filter(true)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		check(is_equal_approx(tan(deg_to_rad(light.light_angular_distance)), ELPathTracing.SUN_RADIUS),
			label + ": the soft raster sun matches the traced disc")
	else:
		check(is_zero_approx(light.light_angular_distance) and is_equal_approx(light.shadow_blur, 2.0),
			label + ": soft shadows widen the filter without contact hardening")
	arena.set_shadow_filter(false)
	check(is_zero_approx(light.light_angular_distance) and is_equal_approx(light.shadow_blur, 1.0),
		label + ": switching soft shadows off restores the standard filter")
	var opacity := 0.0
	var fades := true
	for height: float in [0.05, 0.2, 0.35, 0.6]:
		var sky := Vector3(1, height, 0).normalized()
		light.basis = Basis.looking_at(-sky)
		arena._process(0.0)
		if light.shadow_opacity <= opacity or not light.basis.z.is_equal_approx(sky): fades = false
		opacity = light.shadow_opacity
		if height == 0.05: check(opacity < 0.5, label + ": very long projections stay faint")
		if height == 0.35: check(opacity > 0.9, label + ": sunset keeps the ground shadow visible")
	check(fades and is_equal_approx(opacity, 1.0), label + ": grazing shadows fade while the sun keeps its direction")
	light.basis = authored

func _lamps(node: Node, result: Array) -> void:
	if node is OmniLight3D or node is SpotLight3D: result.append(node)
	for child: Node in node.get_children(): _lamps(child, result)

## Light falling on level ground: the direct light plus a typical battle
## skylight (0.38 authored ambient), in the cycle's own terms.
func _ground(time: float, noon: Vector3, view: Vector3) -> float:
	var sky := ELDayNight.arena_light(time, noon, view)
	return float(sky.strength) * maxf((sky.direction as Vector3).y, 0.0) + ELDayNight.ambient_strength(time, ELDayNight.ARENA_NIGHT_AMBIENT) * 0.38

func _path() -> void:
	var noon := Vector3(0.4, 0.8, -0.45).normalized()
	for view: Vector3 in [Vector3.BACK, Vector3(-0.6, 0.0, 0.8), Vector3.LEFT]:
		var lowest := 1.0
		var facing := 1.0
		for i in 101:
			var time := fposmod(ELDayNight.ARENA_DUSK.x + i * (1.0 - ELDayNight.ARENA_DUSK.x + ELDayNight.ARENA_DAWN.y) / 100.0, 1.0)
			var moon := ELDayNight.arena_moon_direction(time, noon, view)
			lowest = minf(lowest, moon.y)
			facing = minf(facing, Vector2(moon.x, moon.z).normalized().dot(Vector2(view.x, view.z).normalized()))
		check(lowest > sin(deg_to_rad(45.0)), "battle moon (view %s) stays high all night" % view)
		check(facing > cos(deg_to_rad(65.0)), "battle moon (view %s) lights the side facing the camera" % view)
	var midnight := ELDayNight.arena_light(0.0, noon, Vector3.BACK)
	check(is_equal_approx(float(midnight.mix), 1.0) and is_equal_approx(float(midnight.strength), ELDayNight.ARENA_MOON_ENERGY), "midnight is pure moonlight")

func _handoff() -> void:
	var noon := Vector3(-0.5, 0.7, 0.3).normalized()
	var view := Vector3(0.3, 0.0, 0.95)
	# Twilight against the moon alone over a night sky at that same moment
	# (the moon's path is a little lower near its ends than at midnight).
	var dip := INF
	var worst := 0.0
	for start: float in [ELDayNight.ARENA_DUSK.x - 0.03, ELDayNight.ARENA_DAWN.x - 0.03]:
		for i in 201:
			var time := start + i * 0.0005
			var moon := ELDayNight.arena_moon_direction(time, noon, view)
			var night := ELDayNight.ARENA_MOON_ENERGY * moon.y + ELDayNight.ARENA_NIGHT_AMBIENT * 0.38
			var margin := _ground(time, noon, view) - night
			if margin < dip:
				dip = margin
				worst = time
	check(dip >= -0.0001, "twilight is never darker than moonlight under a night sky (worst margin %.4f at %.3f)" % [dip, worst])
	check(_ground(0.77, noon, view) >= _ground(0.0, noon, view) * 0.95 and _ground(0.255, noon, view) >= _ground(0.0, noon, view), "dusk and dawn are as bright as midnight")
	var steps_ok := true
	for start: float in [ELDayNight.ARENA_DUSK.x - 0.01, ELDayNight.ARENA_DAWN.x - 0.01]:
		var previous := ELDayNight.arena_light(start, noon, view)
		for i in 4000:
			var time := start + (i + 1) * 0.00002
			var current := ELDayNight.arena_light(time, noon, view)
			# One step is a 60 fps frame of the shortest (3 minute) cycle, ~0.0001.
			if (current.direction as Vector3).angle_to(previous.direction) > deg_to_rad(0.6) or absf(float(current.strength) - float(previous.strength)) > 0.01:
				steps_ok = false
			previous = current
	check(steps_ok, "the sun/moon handoff changes direction and energy smoothly")
	for time: float in [0.32, 0.4, 0.5, 0.6, 0.68]:
		var day := ELDayNight.arena_light(time, noon, view)
		var sun := ELDayNight.celestial_light(time, noon)
		if not (is_zero_approx(float(day.mix)) and is_equal_approx(float(day.strength), float(sun.strength)) and (day.direction as Vector3).is_equal_approx(sun.direction)):
			check(false, "daytime at %.2f keeps the authored sun exactly" % time)
			return
	check(true, "daytime keeps the authored sun exactly")
