extends SceneTree
## No installed assets or saved settings required. -- --render verifies the
## composited pixels with sharpening and UI present, using a real renderer.
## --scenes also checks actual duel scenes using registered game installs.
const Sharpen := preload("res://src/render/sharpen_layer.gd")
var failures := 0
var checks := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	var cycle := ELDayNight.new()
	check(not cycle.active and ELSettings.SHARED.day_night_cycle and ELSettings.new().values.day_night_cycle, "the cycle is enabled by default and waits for an active outdoor scene")
	cycle.apply(true, 3, 0.0, 2)
	check(cycle.active and is_zero_approx(cycle.phase), "night preview takes effect immediately")
	cycle.apply(true, 0, ELDayNight.CYCLE_SECONDS * 0.5, 2)
	check(is_equal_approx(cycle.phase, 0.5), "half a live cycle advances night to noon")
	cycle.apply(true, 0, 60.0, 1)
	check(cycle.active and is_equal_approx(cycle.phase, 0.5), "a menu pauses time without losing the world lighting")
	cycle.apply(true, 0, 60.0, 0)
	check(not cycle.active and is_equal_approx(cycle.phase, 0.5), "no active world restores lighting and preserves time for the next scene")
	cycle.apply(true, 0, ELDayNight.CYCLE_SECONDS, 2)
	check(is_equal_approx(cycle.phase, 0.5), "a complete cycle wraps without changing its phase")
	cycle.apply(false, 3, 60.0, 2)
	check(not cycle.active and is_equal_approx(cycle.phase, 0.5), "disabling the option restores lighting and freezes its clock")
	check(is_equal_approx(ELDayNight.ambient_strength(0.5), 1.0), "noon preserves authored ambient illumination")
	check(is_equal_approx(ELDayNight.ambient_strength(0.99999), ELDayNight.ambient_strength(0.00001)), "midnight illumination wraps continuously")
	check(cycle.get_child_count() == 0, "time of day installs no full-screen colour filter")
	for arena_id: String in ["Green.001", "Red.002", "Black.002", "Blue.001", "Fort.001", "Ship.001", "ChaotsCity.001", "VitalsCity.001", "SynthetsCity.001", "KinetsCity.001"]:
		check(ELDayNight.outdoor_arena(arena_id), arena_id + " is outdoors")
	for arena_id: String in ["Dungeon.001", "White.001", "Ether.001", "CustomInterior.001", ""]:
		check(not ELDayNight.outdoor_arena(arena_id), arena_id + " retains its authored lighting")
		cycle.apply(true, 3, 0.0, ELDayNight.world_context(ELDayNight.outdoor_arena(arena_id), false))
		check(not cycle.active, arena_id + " skips night lighting even with a forced preview")
	cycle.apply(true, 3, 0.0, ELDayNight.world_context(true, false))
	cycle.apply(true, 0, ELDayNight.CYCLE_SECONDS * 0.5, ELDayNight.world_context(false, false))
	check(not cycle.active and is_equal_approx(cycle.phase, 0.5), "world time advances underground without changing its lighting")
	cycle.apply(true, 0, 60.0, ELDayNight.world_context(false, true))
	check(not cycle.active and is_equal_approx(cycle.phase, 0.5), "an underground menu pauses the shared clock")
	cycle.apply(true, 0, 0.0, ELDayNight.world_context(true, false))
	check(cycle.active and is_equal_approx(cycle.phase, 0.5), "returning outdoors uses the same elapsed world time")
	cycle.free()
	_lighting()
	_arena_calibration()
	_fixed_hour()
	_moon_colour()
	_idle_lighting()
	if "--render" in OS.get_cmdline_user_args():
		await _render()
		await _render_shadows()
	if "--scenes" in OS.get_cmdline_user_args(): await _scenes()
	print("DAY/NIGHT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

## A map with an hour of its own ("fixed_phase") between ordinary scenes.
func _fixed_hour() -> void:
	var cellar := DirectionalLight3D.new()
	var field := DirectionalLight3D.new()
	root.add_child(cellar)
	root.add_child(field)
	var dark := Environment.new()
	var open := Environment.new()
	dark.ambient_light_energy = 0.7
	open.ambient_light_energy = 0.6
	var source := {"light": cellar, "environment": dark, "fixed_phase": 0.0}
	var context := [ELDayNight.Context.OUTDOOR_PLAYING]
	var cycle := ELDayNight.new()
	cycle.settings = ELSettings.new()
	cycle.scene_light = func() -> Dictionary: return source
	cycle.scene_context = func() -> int: return context[0]
	for enabled: bool in [true, false]:
		cycle.settings.values.day_night_cycle = enabled
		cycle.settings.values.day_night_preview = 0
		cycle.phase = 0.5
		source.merge({"light": cellar, "environment": dark, "fixed_phase": 0.0}, true)
		cycle._process(0.1)
		var name := "with the cycle " + ("on" if enabled else "off")
		check(cycle.active and is_equal_approx(dark.ambient_light_energy, 0.7 * ELDayNight.NIGHT_AMBIENT) and is_zero_approx(float(dark.get_meta(ELDayNight.LIGHT_PHASE, -1.0))), "a map at midnight is dark at noon " + name)
		check(cycle.phase > 0.5 if enabled else is_equal_approx(cycle.phase, 0.5), "the clock is its own " + name)
		cycle.settings.values.day_night_preview = 1
		cycle._process(0.0)
		check(is_zero_approx(float(dark.get_meta(ELDayNight.LIGHT_PHASE, -1.0))), "a previewed time does not move it " + name)
		cycle.settings.values.day_night_preview = 0
		cycle.phase = 0.5
		source.merge({"light": field, "environment": open, "fixed_phase": -1.0}, true)
		cycle._process(0.0)
		check(is_equal_approx(dark.ambient_light_energy, 0.7) and is_equal_approx(cellar.light_energy, 1.0) and not dark.has_meta(ELDayNight.LIGHT_PHASE), "leaving it gives its light back " + name)
		check(cycle.active == enabled and is_equal_approx(open.ambient_light_energy, 0.6) and is_equal_approx(field.light_energy, 1.0), "the next map keeps the ordinary time " + name)
		source.merge({"light": cellar, "environment": dark, "fixed_phase": 0.0}, true)
		cycle._process(0.0)
		context[0] = ELDayNight.Context.ENCLOSED_PLAYING
		cycle._process(0.0)
		check(not cycle.active and is_equal_approx(dark.ambient_light_energy, 0.7), "an enclosed battle ends it " + name)
		context[0] = ELDayNight.Context.OUTDOOR_PLAYING
	cycle.free()
	cellar.free()
	field.free()

func _arena_calibration() -> void:
	var map_sun := DirectionalLight3D.new()
	var arena_sun := DirectionalLight3D.new()
	root.add_child(map_sun)
	root.add_child(arena_sun)
	var map_env := Environment.new()
	var arena_env := Environment.new()
	map_env.ambient_light_energy = 0.7
	arena_env.ambient_light_energy = 0.38
	var source := {"light": map_sun, "environment": map_env}
	var cycle := ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return source
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(is_equal_approx(map_env.ambient_light_energy, 0.7 * ELDayNight.NIGHT_AMBIENT), "the map retains its existing night calibration")
	source.light = arena_sun
	source.environment = arena_env
	source.night_ambient = ELDayNight.ARENA_NIGHT_AMBIENT
	source.moon_energy = ELDayNight.ARENA_MOON_ENERGY
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(is_equal_approx(arena_env.ambient_light_energy, 0.38 * ELDayNight.ARENA_NIGHT_AMBIENT) and is_equal_approx(arena_sun.light_energy, ELDayNight.ARENA_MOON_ENERGY), "battle calibration illuminates actual ambient and moon light without a hero lamp")
	check(is_equal_approx(map_env.ambient_light_energy, 0.7) and is_equal_approx(map_sun.light_energy, 1.0), "entering a battle restores the parked map's authored light")
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(is_equal_approx(arena_env.ambient_light_energy, 0.38) and is_equal_approx(arena_sun.light_energy, 1.0), "battle night calibration leaves authored daylight exact")
	source.clear()
	source.light = map_sun
	source.environment = map_env
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(is_equal_approx(map_env.ambient_light_energy, 0.7 * ELDayNight.NIGHT_AMBIENT) and is_equal_approx(map_sun.light_energy, ELDayNight.MOON_ENERGY), "returning to the map does not carry the battle's night calibration")
	cycle.free()
	map_sun.free()
	arena_sun.free()

func _lighting() -> void:
	var noon := Vector3(0.0, 0.8, -0.6)
	var morning := ELDayNight.celestial_light(0.3, noon)
	var midday := ELDayNight.celestial_light(0.5, noon)
	var evening := ELDayNight.celestial_light(0.7, noon)
	var midnight := ELDayNight.celestial_light(0.0, noon)
	check((midday.direction as Vector3).is_equal_approx(noon), "noon keeps the scene's authored light direction")
	check(morning.direction.x * evening.direction.x < 0.0, "morning and evening throw shadows to opposite sides")
	check(morning.direction.y < midday.direction.y and evening.direction.y < midday.direction.y, "sun rises toward noon and falls toward sunset")
	var shadow_length := func(direction: Vector3) -> float: return Vector2(direction.x, direction.z).length() / direction.y
	check(shadow_length.call(morning.direction) > shadow_length.call(midday.direction) * 2.0, "low morning sun throws longer character shadows than noon")
	check(not midday.moon and midnight.moon and midnight.strength < midday.strength and midnight.strength > 0.0, "night uses a weaker moon on its own sky arc")
	check((midnight.direction as Vector3).y < noon.y and (midnight.direction as Vector3).angle_to(noon) > 0.4, "moonlight has a lower elevation and distinct bearing instead of copying noon shadows")
	# Installed-map captures need more fill to read ordinary small heroes.
	# Keep it below the moon while allowing that independently tuned floor.
	check(ELDayNight.NIGHT_AMBIENT < ELDayNight.MOON_ENERGY, "night reduces ambient fill more than directional light so local sources and shadows retain contrast")
	var overhead_moon := ELDayNight.celestial_light(0.0, Vector3.UP)
	check((overhead_moon.direction as Vector3).is_finite() and (overhead_moon.direction as Vector3).is_normalized() and overhead_moon.direction.y < 0.9, "an overhead authored sun still gives a finite lower lunar path")
	for edge: float in [0.25, 0.75]:
		check(ELDayNight.solar_direction(edge - 0.00001, noon).distance_to(ELDayNight.solar_direction(edge + 0.00001, noon)) < 0.001, "the sky's solar direction stays continuous across the lamp handoff at %.2f" % edge)
		var before := ELDayNight.celestial_light(edge - 0.00001, noon)
		var after := ELDayNight.celestial_light(edge + 0.00001, noon)
		check(float(before.strength) < 0.0001 and float(after.strength) < 0.0001, "sun/moon handoff at %.2f fades direct shadows before changing sides" % edge)
		check(absf(before.direction.y) < 0.001 and absf(after.direction.y) < 0.001, "both independent light paths meet the horizon before the handoff at %.2f" % edge)
	var wrapped_before := ELDayNight.celestial_light(0.99999, noon)
	var wrapped_after := ELDayNight.celestial_light(0.00001, noon)
	check((wrapped_before.direction as Vector3).distance_to(wrapped_after.direction) < 0.001, "the moon crosses midnight without a direction jump")
	for i in 100:
		var phase := fposmod(0.77 + float(i) * 0.0045, 1.0)
		var a := ELDayNight.celestial_light(phase, noon)
		var b := ELDayNight.celestial_light(phase + 1.0 / (60.0 * ELDayNight.CYCLE_SECONDS), noon)
		if (a.direction as Vector3).angle_to(b.direction) >= 0.001:
			check(false, "moon direction changes smoothly at normal frame cadence")
			break
		if i == 99: check(true, "moon direction changes smoothly at normal frame cadence")
	for i in 100:
		var phase := 0.27 + float(i) * 0.0045
		var a := ELDayNight.celestial_light(phase, noon)
		var b := ELDayNight.celestial_light(phase + 1.0 / (60.0 * ELDayNight.CYCLE_SECONDS), noon)
		if (a.direction as Vector3).angle_to(b.direction) >= 0.001:
			check(false, "sun direction changes smoothly at normal frame cadence")
			break
		if i == 99: check(true, "sun direction changes smoothly at normal frame cadence")
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.basis = Basis.looking_at(-noon, Vector3.UP)
	sun.light_energy = 0.85
	sun.light_color = Color(0.9, 0.8, 0.7)
	var original := sun.basis
	var environment := Environment.new()
	environment.ambient_light_energy = 0.7
	environment.ambient_light_color = Color(0.8, 0.9, 1.0)
	var cycle := ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return {"light": sun, "environment": environment}
	cycle.phase = 0.3
	cycle.apply(true, 0, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(not sun.basis.is_equal_approx(original) and sun.basis.z.is_equal_approx(morning.direction), "the cycle rotates the actual light used by raster and path tracing")
	check(sun.light_color == Color(0.9, 0.8, 0.7), "the cycle leaves authored and spell-driven light colours intact")
	var held := sun.basis
	cycle.apply(true, 0, 30.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.basis.is_equal_approx(held), "pausing the world freezes its shadow angle")
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(is_equal_approx(sun.light_energy, 0.85 * ELDayNight.MOON_ENERGY), "night preview updates the actual light while paused")
	check(is_equal_approx(environment.ambient_light_energy, 0.7 * ELDayNight.NIGHT_AMBIENT), "night reduces the ambient illumination consumed by raster and path tracing")
	check(is_equal_approx(float(environment.get_meta(ELDayNight.LIGHT_GAIN)), ELDayNight.NIGHT_AMBIENT), "painted scenery receives the same night illumination")
	check(is_equal_approx(float(environment.get_meta(ELDayNight.LIGHT_PHASE)), 0.0), "skies and dusk fixtures receive the explicit night clock phase")
	check((environment.get_meta(ELDayNight.SUN_DIRECTION) as Vector3).is_equal_approx(ELDayNight.solar_direction(0.0, noon)), "night skies keep the below-horizon sun direction independently from moonlight")
	check(environment.ambient_light_color == Color(0.8, 0.9, 1.0), "the cycle preserves authored ambient colour")
	for i in 12: cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(is_equal_approx(environment.ambient_light_energy, 0.7 * ELDayNight.NIGHT_AMBIENT), "repeated night updates do not compound ambient darkening")
	environment.ambient_light_color = Color(0.4, 0.2, 0.1)
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(environment.ambient_light_color == Color(0.4, 0.2, 0.1), "spell-driven ambient colour composes with the night energy")
	cycle.apply(true, 0, 0.0, ELDayNight.Context.ENCLOSED_PLAYING)
	check(sun.basis.is_equal_approx(original) and is_equal_approx(sun.light_energy, 0.85), "entering an enclosed scene restores the outdoor world's authored light")
	check(is_equal_approx(environment.ambient_light_energy, 0.7) and not environment.has_meta(ELDayNight.LIGHT_GAIN) and not environment.has_meta(ELDayNight.LIGHT_PHASE) and not environment.has_meta(ELDayNight.SUN_DIRECTION), "entering an enclosed scene restores ambient light and clears night and sky state")
	cycle.apply(true, 2, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	cycle.apply(false, 0, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(sun.basis.is_equal_approx(original) and is_equal_approx(sun.light_energy, 0.85), "disabling the cycle restores direction and energy exactly")
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	sun.light_energy = 0.6
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	cycle.apply(false, 0, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(is_equal_approx(sun.light_energy, 0.6), "a changed graphics preference remains the new base energy after restoration")
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	environment.ambient_light_energy = 0.5
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	cycle.apply(false, 0, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(is_equal_approx(environment.ambient_light_energy, 0.5), "a changed ambient setting is preserved when the cycle stops")
	sun.set_meta("traced_shadow", true)
	sun.shadow_enabled = false
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(not sun.shadow_enabled and bool(sun.get_meta("traced_shadow")) and sun.basis.z.is_equal_approx(midnight.direction), "tracing receives the moon direction without losing ownership of raster shadows")
	cycle.apply(false, 0, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(not sun.shadow_enabled and bool(sun.get_meta("traced_shadow")), "restoring the authored light preserves tracing's shadow ownership")
	cycle.free()
	sun.free()
	var world := ELAdventureScene.new()
	world.map = ELAdventureMap.new()
	world.map.profile = ELProfile.new()
	world.map.profile.id = "el1"
	world.terrain = ELAdventureTerrain.new()
	world.add_child(world.terrain)
	world.terrain.material = ShaderMaterial.new()
	world.terrain.material.shader = load("res://src/render/adventure_terrain.gdshader")
	world.sun = DirectionalLight3D.new()
	world.add_child(world.sun)
	world.sun.basis = Basis.looking_at(-morning.direction, Vector3.UP)
	world.set_blob_shadows(true)
	world.sync_sun_direction(0.4)
	check((world.terrain.material.get_shader_parameter("detail_sun") as Vector3).is_equal_approx(morning.direction), "map relief and water receive the moving directional light")
	check(is_equal_approx(float(world.terrain.material.get_shader_parameter("shadow_strength")), ELAdventureScene.SILHOUETTE_STRENGTH * 0.4), "map silhouettes fade with the moon and horizon strength")
	world.set_blob_shadows(false)
	world.sync_sun_direction(1.0)
	check(is_zero_approx(float(world.terrain.material.get_shader_parameter("shadow_strength"))), "the cycle never re-enables shadows disabled in graphics settings")
	world.free()

## Battles are lit by a cool moon. Its colour changes only at the horizon
## handoff and never overrides a scene-light spell that owns the colour.
func _moon_colour() -> void:
	var authored := Color(0.9, 0.8, 0.7)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.light_energy = 0.85
	sun.light_color = authored
	var environment := Environment.new()
	environment.ambient_light_energy = 0.38
	var map_sun := DirectionalLight3D.new()
	root.add_child(map_sun)
	var map_env := Environment.new()
	var source := {"light": sun, "environment": environment, "night_ambient": ELDayNight.ARENA_NIGHT_AMBIENT,
		"moon_energy": ELDayNight.ARENA_MOON_ENERGY, "moon_colour": ELDayNight.ARENA_MOON_COLOUR}
	var cycle := ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return source
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == authored, "a battle's daylight keeps its authored sun colour")
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == ELDayNight.ARENA_MOON_COLOUR and is_equal_approx(sun.light_energy, 0.85 * ELDayNight.ARENA_MOON_ENERGY), "battle nights are lit by the cool moon")
	var moon_luminance := ELDayNight.ARENA_MOON_COLOUR.srgb_to_linear().get_luminance() * ELDayNight.ARENA_MOON_ENERGY
	check(moon_luminance > ELDayNight.MOON_ENERGY and moon_luminance > ELDayNight.ARENA_NIGHT_AMBIENT * 1.5, "battle moonlight is the key light, well above the night skylight")
	var spell := {"active": false}
	source.colour_busy = func() -> bool: return spell.active
	var tint := Color(0.3, 0.1, 0.1)
	spell.active = true
	sun.light_color = tint
	for i in 6: cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == tint, "a scene-light spell keeps its tint while the moon is up")
	# The original completion squares the colour it saved; the moon returns.
	var moon := ELDayNight.ARENA_MOON_COLOUR
	spell.active = false
	sun.light_color = Color(moon.r * moon.r, moon.g * moon.g, moon.b * moon.b)
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == moon, "a finished spell cannot leave the moon darker for the rest of the night")
	spell.active = true
	sun.light_color = tint
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == tint, "dawn waits for a playing scene-light spell")
	spell.active = false
	sun.light_color = moon
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == authored, "dawn returns the exact authored sun colour")
	var squared := Color(authored.r * authored.r, authored.g * authored.g, authored.b * authored.b)
	sun.light_color = squared
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == squared, "a daytime colour change survives a night")
	sun.light_color = authored
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	cycle.apply(false, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == authored and is_equal_approx(sun.light_energy, 0.85), "disabling the cycle at night restores the authored sun")
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	cycle.apply(true, 3, 0.0, ELDayNight.Context.HIDDEN)
	check(sun.light_color == authored, "hiding the battle at night restores its authored colour")
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	source.clear()
	source.light = map_sun
	source.environment = map_env
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.light_color == authored and map_sun.light_color == Color.WHITE, "leaving for the map restores the battle colour and keeps the map moon's own colour")
	cycle.free()
	sun.free()
	map_sun.free()

## The clock must not keep invalidating a frozen light, while scene switches
## and other systems changing it still take effect immediately.
func _idle_lighting() -> void:
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-40, 120, 0)
	var env := Environment.new()
	var calls := [0, 0]
	var source := {"light": sun, "environment": env,
		"sync": func(_strength: float) -> void: calls[0] += 1,
		"time_of_day": func(_gain: float) -> void: calls[1] += 1}
	var cycle := ELDayNight.new()
	cycle.scene_light = func() -> Dictionary: return source
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(calls == [1, 1], "a newly active night synchronizes the map immediately")
	for i in 1000: cycle.apply(true, 3, 1.0 / 60.0, ELDayNight.Context.OUTDOOR_PLAYING)
	check(calls == [1, 1], "a fixed night avoids repeated map uniform updates for 1,000 frames")
	var night_basis := sun.basis
	sun.basis = Basis.IDENTITY
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(sun.basis == night_basis and calls == [2, 1], "an externally changed sun is corrected and resynchronized even while paused")
	cycle.apply(true, 0, 0.5, ELDayNight.Context.OUTDOOR_PLAYING)
	check(calls[0] == 3 and sun.basis != night_basis, "live moon movement still synchronizes on the very next frame")
	var held := calls.duplicate()
	for i in 1000: cycle.apply(true, 0, 1.0 / 60.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(calls == held, "a paused live cycle also leaves unchanged map uniforms idle")
	var next_sun := DirectionalLight3D.new()
	root.add_child(next_sun)
	var next_env := Environment.new()
	var next_calls := [0, 0]
	source.light = next_sun
	source.environment = next_env
	source.sync = func(_strength: float) -> void: next_calls[0] += 1
	source.time_of_day = func(_gain: float) -> void: next_calls[1] += 1
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	check(next_calls == [1, 1] and is_equal_approx(next_env.ambient_light_energy, ELDayNight.NIGHT_AMBIENT), "switching to another scene synchronizes its light even at the same time of day")
	cycle.free()
	sun.free()
	next_sun.free()

func _scenes() -> void:
	AudioServer.set_bus_mute(0, true)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.path_tracing = false
	view.path_tracing.set_enabled(false)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	view.settings.values.day_night_cycle = true
	view.settings.values.day_night_preview = 0
	var cycle: ELDayNight = view.get_node("DayNight")
	cycle.set_process(false)
	cycle.phase = 0.9
	for edition: String in ["el1", "el2"]:
		check(view.profiles.has(edition), edition + " assets are available for scene checks")
		if not view.profiles.has(edition): continue
		var arenas := ["Green.001", "Dungeon.001"]
		if edition == "el2": arenas.append_array(["White.001", "Ether.001"])
		for arena_id: String in arenas:
			view._start(edition, {"arena": arena_id})
			view.menu.hide()
			view._hide_front_menu()
			check(view.arena.scene_id == arena_id and view.arena.errors.is_empty(), edition + " loads " + arena_id)
			check(view.camera.environment == view.arena.environment_settings, "the active battle camera uses its own scene illumination")
			cycle._process(0.0)
			check(cycle.active == (arena_id == "Green.001"), edition + " " + arena_id + " applies the correct scene lighting rule")
			check(is_equal_approx(cycle.phase, 0.9), "loading " + arena_id + " preserves world time")
			view.menu.show()
			cycle._process(60.0)
			check(is_equal_approx(cycle.phase, 0.9), arena_id + " menu pauses world time")
			view.menu.hide()
			await process_frame
	view._show_front_menu()
	cycle._process(60.0)
	check(not cycle.active and is_equal_approx(cycle.phase, 0.9), "the actual main menu restores lighting and pauses world time")
	if view.settings.has_meta("first_tutorial"): view.settings.remove_meta("first_tutorial")
	view.queue_free()
	await process_frame
	await process_frame

func _capture() -> Image:
	for frame in 4: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _distance(a: Color, b: Color) -> float:
	return Vector3(a.r, a.g, a.b).distance_to(Vector3(b.r, b.g, b.b))

func _render() -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "pixel checks require a real renderer")
		return
	root.size = Vector2i(640, 360)
	root.content_scale_size = root.size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var world := CanvasLayer.new()
	world.layer = -20
	root.add_child(world)
	var field := ColorRect.new()
	field.size = Vector2(root.size)
	field.color = Color(0.6, 0.55, 0.4)
	world.add_child(field)
	var sharpen := Sharpen.new()
	root.add_child(sharpen)
	sharpen.apply(2)
	var cycle := ELDayNight.new()
	root.add_child(cycle)
	cycle.set_process(false)
	var interface := CanvasLayer.new()
	root.add_child(interface)
	var hud := ColorRect.new()
	hud.size = Vector2(640, 40)
	hud.color = Color(0.7, 0.2, 0.1)
	interface.add_child(hud)
	var before := await _capture()
	cycle.apply(true, 1, 0.0, 2)
	var day := await _capture()
	cycle.apply(true, 3, 0.0, 2)
	var night := await _capture()
	var day_colour := day.get_pixel(320, 180)
	var night_colour := night.get_pixel(320, 180)
	check(_distance(before.get_pixel(320, 180), day_colour) < 0.01, "day preview preserves rendered scenery with sharpening enabled")
	check(_distance(night_colour, day_colour) < 0.005, "night does not recolour or dim the finished screen")
	check(_distance(before.get_pixel(100, 20), night.get_pixel(100, 20)) < 0.005, "night leaves interface pixels unchanged")
	cycle.apply(false, 0, 0.0, 2)
	var restored := await _capture()
	check(_distance(before.get_pixel(320, 180), restored.get_pixel(320, 180)) < 0.005, "turning the cycle off restores the exact original scene")
	cycle.apply(true, 3, 0.0, ELDayNight.world_context(false, false))
	var enclosed := await _capture()
	check(_distance(before.get_pixel(320, 180), enclosed.get_pixel(320, 180)) < 0.005, "enclosed scenes preserve their rendered colours even during night preview")
	var gamma := ELGammaLayer.new()
	root.add_child(gamma)
	gamma.apply(0.3)
	cycle.apply(true, 3, 0.0, 2)
	var corrected := await _capture()
	var exponent := ELGammaLayer.exponent(0.3)
	var expected := Color(pow(night_colour.r, exponent), pow(night_colour.g, exponent), pow(night_colour.b, exponent))
	check(_distance(corrected.get_pixel(320, 180), expected) < 0.02, "ordinary gamma and sharpening still work during night")
	var hud_colour := before.get_pixel(100, 20)
	expected = Color(pow(hud_colour.r, exponent), pow(hud_colour.g, exponent), pow(hud_colour.b, exponent))
	check(_distance(corrected.get_pixel(100, 20), expected) < 0.02, "the interface receives only its ordinary gamma correction")
	for node: Node in [gamma, interface, cycle, sharpen, world]: node.queue_free()
	await process_frame

func _shadow_centre(lit: Image, shadowed: Image) -> Vector2:
	var sum := Vector2.ZERO
	var pixels := 0
	for y in range(80, 330):
		for x in range(60, 580):
			var clear := lit.get_pixel(x, y)
			var dark := shadowed.get_pixel(x, y)
			# Only the grey ground; exclude the coloured upright figure itself.
			if absf(clear.r - clear.g) > 0.015 or absf(clear.r - clear.b) > 0.015: continue
			if clear.r - dark.r < 0.12: continue
			sum += Vector2(x, y)
			pixels += 1
	return sum / pixels if pixels > 50 else Vector2(-1, -1)

func _render_shadows() -> void:
	if DisplayServer.get_name() == "headless": return
	var world := Node3D.new()
	root.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.1, 0.1, 0.1)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.15
	world.add_child(environment)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	ground.mesh = plane
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.75, 0.75, 0.75)
	ground_material.roughness = 1.0
	ground.material_override = ground_material
	world.add_child(ground)
	var figure := MeshInstance3D.new()
	var pillar := CapsuleMesh.new()
	pillar.height = 3.0
	pillar.radius = 0.45
	figure.mesh = pillar
	figure.position.y = 1.5
	var figure_material := StandardMaterial3D.new()
	figure_material.albedo_color = Color(0.9, 0.1, 0.5)
	figure.material_override = figure_material
	world.add_child(figure)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.0
	world.add_child(camera)
	camera.position = Vector3(0, 14, 10)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.0
	world.add_child(sun)
	sun.basis = Basis.looking_at(-Vector3(0, 0.8, -0.6), Vector3.UP)
	var cycle := ELDayNight.new()
	root.add_child(cycle)
	cycle.set_process(false)
	cycle.scene_light = func() -> Dictionary: return {"light": sun, "environment": environment.environment}
	var centres: Array[Vector2] = []
	var folder := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
	if not folder.is_empty(): DirAccess.make_dir_recursive_absolute(folder)
	for phase: float in [0.39, 0.61]:
		cycle.phase = phase
		cycle.apply(true, 0, 0.0, ELDayNight.Context.OUTDOOR_PLAYING)
		sun.shadow_enabled = false
		var lit := await _capture()
		sun.shadow_enabled = true
		var shadowed := await _capture()
		var centre := _shadow_centre(lit, shadowed)
		centres.append(centre)
		check(centre.x >= 0, "a real character shadow renders at phase %.2f" % phase)
		if not folder.is_empty(): shadowed.save_png(folder.path_join("shadow-%s.png" % ("morning" if phase < 0.5 else "evening")))
	check(centres[0].x >= 0 and centres[1].x >= 0 and absf(centres[0].x - centres[1].x) > 35.0, "rendered character shadows move across the ground as the sun crosses the sky")
	print("SHADOW CENTRES: morning=%s, evening=%s" % [centres[0], centres[1]])
	var emitter := MeshInstance3D.new()
	emitter.mesh = BoxMesh.new()
	emitter.position = Vector3(-3.0, 1.0, 0.0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color.BLACK
	glow.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	glow.emission_enabled = true
	glow.emission = Color(0.8, 0.25, 0.05)
	emitter.material_override = glow
	world.add_child(emitter)
	var ground_pixel := Vector2i(camera.unproject_position(Vector3(3.0, 0.0, 1.0)))
	var glow_pixel := Vector2i(camera.unproject_position(emitter.position))
	cycle.apply(true, 1, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	var day := await _capture()
	cycle.apply(true, 3, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	var night := await _capture()
	check(night.get_pixelv(ground_pixel).r < day.get_pixelv(ground_pixel).r * 0.5, "night darkens a real lit surface through reduced illumination")
	check(_distance(day.get_pixelv(glow_pixel), night.get_pixelv(glow_pixel)) < 0.02, "emission retains its brightness and colour at night")
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(3.0, 1.0, 1.0)
	lamp.light_color = Color(1.0, 0.5, 0.15)
	lamp.light_energy = 2.0
	lamp.omni_range = 5.0
	world.add_child(lamp)
	var firelit := await _capture()
	check(firelit.get_pixelv(ground_pixel).r > night.get_pixelv(ground_pixel).r + 0.12, "local light illuminates the darkened scene without a screen filter dimming it")
	if not folder.is_empty():
		day.save_png(folder.path_join("lighting-day.png"))
		night.save_png(folder.path_join("lighting-night.png"))
		firelit.save_png(folder.path_join("lighting-night-lamp.png"))
	lamp.queue_free()
	cycle.apply(false, 0, 0.0, ELDayNight.Context.OUTDOOR_PAUSED)
	var restored := await _capture()
	check(_distance(day.get_pixelv(ground_pixel), restored.get_pixelv(ground_pixel)) < 0.01, "disabling the cycle restores rendered daytime illumination")
	cycle.queue_free()
	world.queue_free()
	await process_frame
