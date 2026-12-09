extends SceneTree
## Player report #450 (first game): the mission end cut straight from the map
## to the victory picture. The original dissolves the last frame of the map
## into the picture over 0.5 s, linearly, while the picture's own 15 s clock
## already runs; the second game keeps its own 1 s fade-in over the map.
## - the screen: the outgoing frame starts opaque over the picture, is at
##   half 0.25 s after the first frame drawn and is gone at 0.5 s; the hold clock is not delayed; a
##   click during the dissolve still closes the picture at once; without a
##   frame (or in the second game) there is no dissolve;
## - windowed only: a real first-game mission end. The first frame after the
##   result matches the map, the middle one the even mix of map and picture,
##   and after 0.5 s only the picture is left.
## Needs the first game in user://profiles.json. The mission-start autosave
## the map writes is put back; the result screen is never closed, so no
## campaign progress is written.
##
##   godot --path game --script ../tools/issues_450_check.gd
##   (I450_OUT=<folder> saves the windowed frames as PNG)
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if not (paths is Dictionary and paths.has("el1") and profile.mount("el1", str(paths.el1))):
		check(false, "Configure the first game in user://profiles.json")
		quit(1)
		return
	await _screen(profile)
	var second := ELProfile.new()
	if paths.has("el2") and second.mount("el2", str(paths.el2)): await _second(second)
	else: print("SKIP: no second game configured")
	if DisplayServer.get_name() == "headless": print("SKIP: the mission-end frames need a window")
	else: await _mission(profile)
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)

func _frame() -> Image:
	var image := Image.create_empty(64, 48, false, Image.FORMAT_RGB8)
	image.fill(Color(0.8, 0.1, 0.1))
	return image

func _screen(profile: ELProfile) -> void:
	var screen := ELWinLoseScreen.new()
	root.add_child(screen)
	screen.set_process(false)
	screen.setup(profile, true, "Green")
	screen.cross_fade_from(_frame())
	check(screen.outgoing != null and is_equal_approx(screen.outgoing.modulate.a, 1.0) and screen.get_child(screen.get_child_count() - 1) == screen.outgoing,
		"the outgoing frame starts opaque, in front of the picture")
	check(screen.outgoing != null and screen.outgoing.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the outgoing frame lets clicks through")
	# The first frame drawn (after the slow one that built the picture) starts it.
	screen._process(0.2)
	check(screen.outgoing != null and is_equal_approx(screen.outgoing.modulate.a, 1.0), "the dissolve starts from the first frame drawn")
	screen._process(0.25)
	check(screen.outgoing != null and absf(screen.outgoing.modulate.a - 0.5) < 0.01, "half dissolved at 0.25 s")
	check(screen.stage == 1 and is_equal_approx(screen.clock, 0.45) and is_equal_approx(screen.alpha, 1.0), "the picture's hold clock runs during the dissolve")
	screen._process(0.26)
	check(screen.outgoing == null, "the outgoing frame is gone after 0.5 s")
	screen.finish()
	screen.queue_free()

	var early := ELWinLoseScreen.new()
	root.add_child(early)
	early.set_process(false)
	early.setup(profile, false, "Red")
	early.cross_fade_from(_frame())
	var closed := [0]
	early.closed.connect(func() -> void: closed[0] += 1)
	early._process(0.1)
	early.dismiss()
	check(closed[0] == 1 and early.stage == 3, "a click during the dissolve closes the defeat picture at once")
	early.queue_free()

	var plain := ELWinLoseScreen.new()
	root.add_child(plain)
	plain.set_process(false)
	plain.setup(profile, true, "Red")
	plain.cross_fade_from(null)
	check(plain.outgoing == null, "without a frame the picture cuts in")
	plain.finish()
	plain.queue_free()
	await frames(2)

func _second(profile: ELProfile) -> void:
	var screen := ELWinLoseScreen.new()
	root.add_child(screen)
	screen.set_process(false)
	screen.setup(profile, true, "Green")
	screen.cross_fade_from(_frame())
	check(screen.outgoing == null and screen.stage == 0 and is_zero_approx(screen.alpha), "the second game keeps its own fade-in, with no dissolve")
	screen.finish()
	screen.queue_free()
	await frames(2)

## Mean absolute difference of two frames, compared small.
func _difference(a: Image, b: Image) -> float:
	var x := a.duplicate() as Image
	var y := b.duplicate() as Image
	for image: Image in [x, y]:
		image.convert(Image.FORMAT_RGB8)
		image.resize(96, 54, Image.INTERPOLATE_BILINEAR)
	var total := 0.0
	for j in 54:
		for i in 96:
			var p := x.get_pixel(i, j)
			var q := y.get_pixel(i, j)
			total += (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)) / 3.0
	return total / (96.0 * 54.0)

func _mix(a: Image, b: Image, weight: float) -> Image:
	var x := a.duplicate() as Image
	var y := b.duplicate() as Image
	for image: Image in [x, y]:
		image.convert(Image.FORMAT_RGB8)
		image.resize(96, 54, Image.INTERPOLATE_BILINEAR)
	for j in 54:
		for i in 96:
			x.set_pixel(i, j, x.get_pixel(i, j).lerp(y.get_pixel(i, j), weight))
	return x

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _mission(profile: ELProfile) -> void:
	var campaign := ELCampaign.new()
	campaign.load_campaign(profile, "Good")
	var row: Dictionary = campaign.scenarios[0].duplicate()
	row.campaign = "Good"
	var saves := _backup(ELSaveSlots.folder("el1"))
	var settings := ELSettings.new()
	settings.use_edition("el1")
	settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(settings).persist = false
	var view := ELAdventureView.new()
	root.add_child(view)
	var built := view.build(profile, row, settings, 1)
	_restore(ELSaveSlots.folder("el1"), saves)
	check(built, "a first-game mission map builds: " + view.error)
	if not built: return
	if view._mission_fade != null: await view._mission_fade.tree_exited
	await frames(30)
	if view.tutorial_panel != null and view.tutorial_panel.visible: view.tutorial_panel.close()
	await frames(10)
	var before := await _grab()
	view.state.outcome = "win"
	view._show_result()
	var screen := view.win_lose
	check(screen != null and screen.outgoing != null, "the mission end starts the dissolve")
	if screen == null or screen.outgoing == null: return
	var start := await _grab()
	var at_start := screen.outgoing.modulate.a if screen.outgoing != null else 0.0
	var middle: Image = null
	var middle_alpha := 0.0
	while screen.outgoing != null:
		var shot := await _grab()
		if screen.outgoing != null and absf(screen.outgoing.modulate.a - 0.5) < absf(middle_alpha - 0.5):
			middle = shot
			middle_alpha = screen.outgoing.modulate.a
	await frames(3)
	var after := await _grab()
	var start_gap := _difference(start, before)
	check(at_start > 0.9 and start_gap < 0.03, "the first frame after the result is the map (alpha %.2f, difference %.3f)" % [at_start, start_gap])
	var picture_gap := _difference(after, before)
	check(picture_gap > 0.08, "after 0.5 s the picture has replaced the map (difference %.3f)" % picture_gap)
	if middle != null:
		var mix_gap := _difference(middle, _mix(after, before, middle_alpha))
		check(mix_gap < 0.03, "the middle frame (map at %.2f) is the even mix of map and picture (difference %.3f)" % [middle_alpha, mix_gap])
	else: check(false, "a frame was drawn during the dissolve")
	var out := OS.get_environment("I450_OUT")
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		before.save_png(out.path_join("0-map.png"))
		start.save_png(out.path_join("1-start.png"))
		if middle != null: middle.save_png(out.path_join("2-middle.png"))
		after.save_png(out.path_join("3-picture.png"))
	# The result is left open: closing it would advance the campaign.
	screen.closed.disconnect(view._close_result)
	screen.finish()
	view.queue_free()
	await frames(3)

func _backup(folder: String) -> Dictionary:
	var kept := {}
	if not DirAccess.dir_exists_absolute(folder): return kept
	for file in DirAccess.get_files_at(folder):
		if file.begins_with("auto-t_autosave_start_mission"): kept[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return kept

func _restore(folder: String, kept: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file in DirAccess.get_files_at(folder):
		if not file.begins_with("auto-t_autosave_start_mission"): continue
		if kept.has(file):
			var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
			out.store_buffer(kept[file])
		else: DirAccess.remove_absolute(folder.path_join(file))
