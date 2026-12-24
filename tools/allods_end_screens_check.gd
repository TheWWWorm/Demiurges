extends SceneTree
## The mission-end pictures of the Allods campaign (ELWinLoseScreen,
## ELSecondLoseBattleView): the story profile gets its own two, over the
## installed game's caption (photographed first, with a window); the second game keeps its own; a missing file
## falls back to the original; sounds and timing are the second game's.
##
##   godot --headless --path game --script ../tools/allods_end_screens_check.gd
##
## With a window it also ends a real chapter as won and as lost, loses one of
## its battles, and saves the pictures at every size of SIZES:
##
##   godot --path game --script ../tools/allods_end_screens_check.gd -- \
##       --capture=x.png --capture-after=99999 --no-movies --out=<folder> [--chapter=1]
##
## Needs Etherlords II and Evil Islands (EI_REFERENCE) and, for runs with a
## window, an own APPDATA: the chapter writes the campaign autosave.
const SIZES := [Vector2i(1920, 1080), Vector2i(1024, 768), Vector2i(3440, 1440), Vector2i(3840, 2160), Vector2i(1280, 800), Vector2i(900, 1200)]
## The widened picture in the original's pixels.
const WIDE := Vector2i(1376, 774)
var checks := 0
var failures := 0

func want(label: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	printerr("FAIL ", label, " GOT ", got, " WANT ", expected)

func _arg(name: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var roots: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var host := ELProfile.new()
	if roots is not Dictionary or not host.mount("el2", str(roots.get("el2", ""))):
		printerr("Etherlords II is required.")
		return quit(2)
	var story := ELAllodsCampaignProfile.of(host)
	if story == null:
		printerr(ELAllodsCampaignProfile.problem)
		return quit(2)
	if DisplayServer.get_name() == "headless": _stand_ins(story)
	else:
		var began := Time.get_ticks_msec()
		await ELAllodsEndScene.prepare(root, story)
		print("photographed in ", Time.get_ticks_msec() - began, " ms")
	for victory: bool in [true, false]: _pictures(host, story, victory)
	_other_files(story)
	if DisplayServer.get_name() != "headless" and not _arg("out").is_empty(): await _chapter()
	print("ALLODS END SCREENS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

## Without a window nothing can be photographed: plain sheets stand in.
func _stand_ins(story: ELAllodsCampaignProfile) -> void:
	ELAllodsEndScene.folder = "user://allods-check"
	DirAccess.make_dir_recursive_absolute(ELAllodsEndScene.folder)
	for name: String in ELAllodsEndScene.SCENES:
		for wide: bool in [true, false]:
			var sheet := Image.create_empty(WIDE.x if wide else 1024, WIDE.y if wide else 768, false, Image.FORMAT_RGBA8)
			sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2)
			sheet.fill_rect(Rect2i(Vector2i(1100 if wide else 760, 80), Vector2i(1200, 1300)), Color.SEA_GREEN)
			sheet.save_webp(ELAllodsEndScene.path(story, name, wide), true)

## Changed files of Evil Islands ask for new pictures.
func _other_files(story: ELAllodsCampaignProfile) -> void:
	var before := ELAllodsEndScene.path(story, "victory", true)
	want("the same files, the same picture", ELAllodsEndScene.path(story, "victory", true), before)
	var home: String = story.packs.EI.root
	story.packs.EI.root = "user://allods-other"
	DirAccess.make_dir_recursive_absolute(story.packs.EI.root)
	FileAccess.open(str(story.packs.EI.root).path_join("figures.res"), FileAccess.WRITE).store_string("other")
	want("other files, another picture", ELAllodsEndScene.path(story, "victory", true) != before)
	story.packs.EI.root = home

func _screen(profile: ELProfile, victory: bool) -> ELWinLoseScreen:
	var screen := ELWinLoseScreen.new()
	root.add_child(screen)
	screen.set_process(false)
	want("a picture", screen.setup(profile, victory, "white"))
	return screen

## Mean difference of a part of two pictures, 0 to 255.
static func _difference(a: Image, b: Image, part: Rect2i) -> float:
	var x := a.get_region(part)
	var y := b.get_region(part)
	for image: Image in [x, y]:
		image.convert(Image.FORMAT_RGB8)
		image.resize(64, 64, Image.INTERPOLATE_BILINEAR)
	return float(x.compute_image_metrics(y, false).mean)

func _pictures(host: ELProfile, story: ELAllodsCampaignProfile, victory: bool) -> void:
	var name := "victory" if victory else "defeat"
	var plain := _screen(host, victory)
	var before := ELWinLoseScreen.compose_picture(plain.pieces)
	var began := Time.get_ticks_msec()
	ELAdventureAudio.IslandMusic.mourned = -100000
	var own := _screen(story, victory)
	print(name, " built in ", Time.get_ticks_msec() - began, " ms")
	want(name + ": the second game keeps its tiles", plain.pieces.size() > 1)
	want(name + ": the story has one picture", own.pieces.size(), 1)
	want(name + ": its sound", ELWinLoseScreen.last_sound, ELWinLoseScreen.sound_path(false, victory, "white") if victory else ELAdventureAudio.IslandMusic.GAME_OVER)
	want(name + ": it fades in", [own.stage, own.alpha], [0, 0.0])
	want(name + ": wide size", Vector2i(own._wide_picture.get_size()), WIDE)
	if own.pieces.size() == 1:
		var after: Image = (own.pieces[0].texture as Texture2D).get_image()
		want(name + ": finer than the original", after.get_width() > before.get_width())
		after.resize(before.get_width(), before.get_height(), Image.INTERPOLATE_LANCZOS)
		want(name + ": the installed caption shows", _difference(before, after, Rect2i(62, 60, 240, 90)) < 6.0)
		want(name + ": the picture is another one", _difference(before, after, Rect2i(420, 100, 500, 560)) > 20.0)
		var whole := own._wide_picture.get_image()
		whole.resize(WIDE.x, WIDE.y, Image.INTERPOLATE_LANCZOS)
		want(name + ": the installed caption shows in the wide one", _difference(before, whole.get_region(Rect2i(176, 3, 1024, 768)), Rect2i(62, 60, 240, 90)) < 6.0)
	var folder := ELAllodsEndScene.folder
	ELAllodsEndScene.folder = "user://none"
	var missing := _screen(story, victory)
	want(name + ": without the files the original is shown", missing.pieces.size(), plain.pieces.size())
	# A picture whose writing was cut short.
	ELAllodsEndScene.folder = "user://allods-half"
	DirAccess.make_dir_recursive_absolute(ELAllodsEndScene.folder)
	for wide: bool in [true, false]:
		var file := ELAllodsEndScene.path(story, name, wide)
		var whole := FileAccess.get_file_as_bytes(folder.path_join(file.get_file()))
		FileAccess.open(file, FileAccess.WRITE).store_buffer(whole.slice(0, whole.size() / 2))
	var half := _screen(story, victory)
	want(name + ": a half-written file is not used", half.pieces.size(), plain.pieces.size())
	half.finish()
	half.queue_free()
	ELAllodsEndScene.folder = folder
	for screen: ELWinLoseScreen in [plain, own, missing]:
		screen.finish()
		screen.queue_free()

func _sized(size: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = size
	for i in 4: await process_frame

func _shots(name: String) -> void:
	for size: Vector2i in SIZES:
		await _sized(size)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_arg("out").path_join("%s-%dx%d.png" % [name, size.x, size.y]))
	await _sized(SIZES[0])

func _open(scene: Node) -> ELAdventureView:
	var story := ELAllodsCampaignProfile.of(scene.profiles.el2)
	var row := int(_arg("chapter", "1"))
	var progress := ELSecondCampaign.new_story(1)
	progress.merge({"row": row, "index": row, "played": range(row)}, true)
	await scene._begin_campaign("el2", ELSecondCampaign.chapter(story, progress), 1)
	for i in 30: await process_frame
	return scene.campaign_view

func _chapter() -> void:
	DirAccess.make_dir_recursive_absolute(_arg("out"))
	var scene: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 8: await process_frame
	var view := await _open(scene)
	view._open_lose_battle()
	want("the lost battle's picture", view.lose_battle != null and view.lose_battle._pieces.size() == 1)
	if view.lose_battle != null:
		await create_timer(1.3).timeout
		await _shots("battle-lost")
		view.lose_battle.dismiss()
		await create_timer(2.5).timeout
	for outcome: String in ["win", "lose"]:
		if outcome == "lose": view = await _open(scene)
		view.state.outcome = outcome
		view.state.event.emit({"kind": "mission_finished", "outcome": outcome})
		for i in 600:
			await process_frame
			if view.win_lose != null: break
		want("the end of a chapter: " + outcome, view.win_lose != null and view.win_lose.pieces.size() == 1)
		if view.win_lose == null: continue
		await create_timer(1.3).timeout
		await _shots("chapter-" + outcome)
		view.win_lose.dismiss()
		for i in 1200:
			await process_frame
			if scene.front_menu != null and scene.front_menu.is_visible_in_tree(): break
		want("the menu after it: " + outcome, scene.front_menu != null and scene.front_menu.is_visible_in_tree())
