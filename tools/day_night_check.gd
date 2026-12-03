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
	check(not cycle.visible and ELSettings.SHARED.day_night_cycle and ELSettings.new().values.day_night_cycle, "the cycle is enabled by default and waits for an active outdoor scene")
	cycle.apply(true, 3, 0.0, 2)
	check(cycle.visible and is_zero_approx(cycle.phase), "night preview takes effect immediately")
	cycle.apply(true, 0, ELDayNight.CYCLE_SECONDS * 0.5, 2)
	check(is_equal_approx(cycle.phase, 0.5), "half a live cycle advances night to noon")
	cycle.apply(true, 0, 60.0, 1)
	check(cycle.visible and is_equal_approx(cycle.phase, 0.5), "a menu pauses time without losing the world palette")
	cycle.apply(true, 0, 60.0, 0)
	check(not cycle.visible and is_equal_approx(cycle.phase, 0.5), "no active world hides the pass and preserves time for the next scene")
	cycle.apply(true, 0, ELDayNight.CYCLE_SECONDS, 2)
	check(is_equal_approx(cycle.phase, 0.5), "a complete cycle wraps without changing its phase")
	cycle.apply(false, 3, 60.0, 2)
	check(not cycle.visible and is_equal_approx(cycle.phase, 0.5), "disabling the option removes its pass and freezes its clock")
	check(ELDayNight.palette(0.5).tint == Vector3.ONE and ELDayNight.palette(0.5).saturation == 1.0, "noon preserves the original world colours")
	check((ELDayNight.palette(0.99999).tint as Vector3).distance_to(ELDayNight.palette(0.00001).tint) < 0.001, "midnight wraps continuously")
	for arena_id: String in ["Green.001", "Red.002", "Black.002", "Blue.001", "Fort.001", "Ship.001", "ChaotsCity.001", "VitalsCity.001", "SynthetsCity.001"]:
		check(ELDayNight.outdoor_arena(arena_id), arena_id + " is outdoors")
	for arena_id: String in ["Dungeon.001", "White.001", "Ether.001", "CustomInterior.001", ""]:
		check(not ELDayNight.outdoor_arena(arena_id), arena_id + " retains its authored lighting")
		cycle.apply(true, 3, 0.0, ELDayNight.world_context(ELDayNight.outdoor_arena(arena_id), false))
		check(not cycle.visible, arena_id + " skips night grading even with a forced preview")
	cycle.apply(true, 3, 0.0, ELDayNight.world_context(true, false))
	cycle.apply(true, 0, ELDayNight.CYCLE_SECONDS * 0.5, ELDayNight.world_context(false, false))
	check(not cycle.visible and is_equal_approx(cycle.phase, 0.5), "world time advances underground without changing its lighting")
	cycle.apply(true, 0, 60.0, ELDayNight.world_context(false, true))
	check(not cycle.visible and is_equal_approx(cycle.phase, 0.5), "an underground menu pauses the shared clock")
	cycle.apply(true, 0, 0.0, ELDayNight.world_context(true, false))
	check(cycle.visible and is_equal_approx(cycle.phase, 0.5), "returning outdoors uses the same elapsed world time")
	cycle.free()
	if "--render" in OS.get_cmdline_user_args(): await _render()
	if "--scenes" in OS.get_cmdline_user_args(): await _scenes()
	print("DAY/NIGHT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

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
			cycle._process(0.0)
			check(cycle.visible == (arena_id == "Green.001"), edition + " " + arena_id + " applies the correct scene lighting rule")
			check(is_equal_approx(cycle.phase, 0.9), "loading " + arena_id + " preserves world time")
			view.menu.show()
			cycle._process(60.0)
			check(is_equal_approx(cycle.phase, 0.9), arena_id + " menu pauses world time")
			view.menu.hide()
			await process_frame
	view._show_front_menu()
	cycle._process(60.0)
	check(not cycle.visible and is_equal_approx(cycle.phase, 0.9), "the actual main menu hides grading and pauses world time")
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
	check(night_colour.r < day_colour.r * 0.65 and night_colour.b > night_colour.r, "night visibly darkens scenery and adds a cool moonlit tint")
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
	check(_distance(corrected.get_pixel(320, 180), expected) < 0.02, "gamma still applies after the night palette and sharpening")
	var hud_colour := before.get_pixel(100, 20)
	expected = Color(pow(hud_colour.r, exponent), pow(hud_colour.g, exponent), pow(hud_colour.b, exponent))
	check(_distance(corrected.get_pixel(100, 20), expected) < 0.02, "the interface receives only its ordinary gamma correction")
