class_name ELCampaignProbe
extends Node
## Debug: "--campaign-probe=MODE" (with "--probe-dir=DIR") drives the front
## end's campaign screens of the launched game for screenshots, then quits.
## The pointer and keys are sent as input events, so hover, clicks and sounds
## run as for a player. Voice starts and stops are printed ("[voice] ...").
## MODE:
## - "cards": the campaign choice; the pointer rests on the first card, then
##   the second card is clicked; frames are saved while the cards fade
##   (cards-fade-NN.png), then Info opens the description and its voice for 3 s.
## - "screens": one frame of each campaign screen (choice, description,
##   first game: campaign info and branch choice; second game: campaign map
##   and its briefing), at the window size, named <screen>.png.
## - "loading": the main menu and its sub-menus (menu-<screen>.png), then the
##   first campaign's first chapter started as from the menu: a frame of its
##   loading screen (loading.png) and the music heard before, during and after
##   the loading ("[probe] music ..."), then the map (loaded.png).
## - "winlose": the mission-end picture (ELWinLoseScreen) of each outcome over
##   the main menu, held at full alpha: winlose-<win|lose>-<colour>.png.
## - "legends": each campaign's description (legend-<campaign>.png); in the
##   second game also the longest chapter briefing followed by every campaign
##   description, on the same panel, at the top and scrolled to the end
##   (briefing-longest[-end].png).
## - "duel": the Duel screen (duel.png), then the preset editor on a built-in
##   preset, one frame per right-panel tab (duel-editor-<tab>.png).
## - "ai": the screens with a difficulty choice and the computer players'
##   strength beside it (ELAIChoice), movies stopped: ai-mission.png (first
##   game) or ai-map.png (second game), then ai-single.png.
## - "save-picture": the first campaign's first chapter, then the save
##   picture taken 18 times as a save takes it (in the frame's processing,
##   from a deferred call, just after a drawn frame), each beside the window
##   at the same moment: save-NN-<when>.png, reference-NN-<when>.png (the
##   map drawn for several frames from the same camera) and screen-NN-<when>.png
##   (the window), and a "[probe] save picture ... PASS|FAIL" line with the
##   save picture's difference from the reference.
## - "battle": the first campaign's first chapter, then two of its battles
##   opened as the pre-battle panel's Begin opens them: the frame times of
##   each battle's opening ("u": not yet traced, "s": traced before DLSS Ray
##   Reconstruction was trusted), any loading screen and the duel's turns.
## - "story": the Allods campaign as the menu starts it, from chapter
##   "--probe-chapter=N": its card, map and voiced briefing, the first four
##   lines with their voice files, and one frame of each (story-*.png).
## "--probe-size=WxH" sets a borderless window of that size first.

var view: Node
var mode := ""
var folder := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-dir="): folder = arg.trim_prefix("--probe-dir=")
		# "--probe-size=WxH": a borderless window of that size at the corner.
		elif arg.begins_with("--probe-size="):
			var size := arg.trim_prefix("--probe-size=").split("x")
			if size.size() == 2:
				var window := get_window()
				window.mode = Window.MODE_WINDOWED
				window.borderless = true
				window.position = Vector2i.ZERO
				window.size = Vector2i(int(size[0]), int(size[1]))
	if folder.is_empty(): folder = OS.get_user_data_dir().path_join("campaign_probe")
	DirAccess.make_dir_recursive_absolute(folder)
	ELBriefingVoice.log_events = true
	_run.call_deferred()

func log_line(text: String) -> void:
	print("[probe] %.3f %s" % [Time.get_ticks_msec() / 1000.0, text])

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(folder.path_join(name + ".png"))
	log_line("frame %s %dx%d" % [name, image.get_width(), image.get_height()])

func pointer_at(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)

func move_to(at: Vector2) -> void:
	get_viewport().warp_mouse(at)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	get_viewport().push_input(motion, true)

func click(control: Control) -> void:
	var at := pointer_at(control)
	move_to(at)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		button.position = at
		button.global_position = at
		get_viewport().push_input(button, true)
		await get_tree().process_frame

func card_state(menu: ELFrontMenu) -> String:
	var parts: Array[String] = []
	for card: ELFrontMenu.CardButton in menu.cards:
		parts.append("%s=%d%s" % [card.campaign, roundi(card.shown() * 255.0), "*" if card.chosen else ""])
	return " ".join(parts)

func _run() -> void:
	await wait(1.0)
	if not view.call("_show_front_menu"):
		log_line("no front end")
		get_tree().quit(1)
		return
	var menu: ELFrontMenu = view.get("front_menu")
	log_line("edition %s window %s" % [menu.edition, str(get_viewport().get_visible_rect().size)])
	match mode:
		"cards": await _cards(menu)
		"screens": await _screens(menu)
		"loading": await _loading(menu)
		"legends": await _legends(menu)
		"winlose": await _win_lose(menu)
		"duel": await _duel(menu)
		"ai": await _ai_choices(menu)
		"save-picture": await _save_pictures(menu)
		"battle": await _battle_openings(menu)
		"story": await _story(menu)
		_: log_line("unknown mode " + mode)
	ELBriefingVoice.log_events = false
	log_line("done")
	ELAudio.quiet_quit(get_tree())

func _open_campaigns(menu: ELFrontMenu) -> void:
	menu.show_screen("campaign_menu" if menu.edition == "el2" else "new")
	menu.show_screen("campaigns")
	await wait(0.6)

func _cards(menu: ELFrontMenu) -> void:
	await _open_campaigns(menu)
	if menu.cards.size() < 2:
		log_line("fewer than two cards")
		return
	move_to(Vector2(4, 4))
	await wait(0.2)
	log_line("cards " + card_state(menu))
	await shot("cards-00-open")
	move_to(pointer_at(menu.cards[0]))
	await wait(0.1)
	log_line("hover first: " + card_state(menu))
	await shot("cards-01-hover-first")
	await click(menu.cards[1])
	log_line("clicked second, sound history: " + str(ELUiSounds.history.slice(-1)))
	# The fade: every frame for 0.3 s, kept in memory and saved afterwards
	# (saving takes longer than a frame).
	var images: Array[Image] = []
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 300 and images.size() < 40:
		await RenderingServer.frame_post_draw
		images.append(get_viewport().get_texture().get_image())
		log_line("fade %02d +%d ms: %s" % [images.size() - 1, Time.get_ticks_msec() - started, card_state(menu)])
	for index in images.size():
		images[index].save_png(folder.path_join("cards-fade-%02d.png" % index))
	move_to(Vector2(4, 4))
	await wait(0.1)
	log_line("pointer away: " + card_state(menu))
	await shot("cards-02-chosen")
	var info: Control = menu.buttons.get("SCInfo")
	if info == null: return
	await click(info)
	await wait(0.5)
	log_line("description open, voice: " + menu.briefing.current())
	await shot("cards-03-description")
	await wait(2.5)
	menu.go_back()
	await wait(0.2)
	log_line("back on the choice, voice: '%s', %s" % [menu.briefing.current(), card_state(menu)])
	await shot("cards-04-back")

func _stop_movies() -> void:
	for player: Node in get_tree().root.find_children("*", "ELMoviePlayer", true, false): player.queue_free()
	await wait(0.3)

func _ai_choices(menu: ELFrontMenu) -> void:
	await _open_campaigns(menu)
	menu.select_campaign(menu.cards[0].campaign if not menu.cards.is_empty() else "", true)
	await wait(0.2)
	if menu.edition == "el2":
		menu._confirm_campaign()
		await wait(1.5)
		await _stop_movies()
		await shot("ai-map")
	else:
		menu._confirm_campaign()
		await wait(0.5)
		menu.show_screen("mission")
		await wait(1.0)
		await _stop_movies()
		await shot("ai-mission")
	menu.show_screen("select_mission" if menu.edition == "el2" else "single")
	await wait(1.0)
	await _stop_movies()
	await shot("ai-single")

func _screens(menu: ELFrontMenu) -> void:
	await _open_campaigns(menu)
	menu.select_campaign(menu.cards[0].campaign if not menu.cards.is_empty() else "", true)
	await wait(0.2)
	await shot("campaigns")
	if menu.edition == "el2":
		var info: Control = menu.buttons.get("SCInfo")
		if info != null:
			await click(info)
			await wait(0.5)
			log_line("description voice: " + menu.briefing.current())
			await shot("legend")
			menu.go_back()
			await wait(0.3)
		var start: Control = menu.buttons.get("SCStart")
		if start != null:
			await click(start)
			await wait(1.5)
			await shot("map")
			var briefing: Control = menu.buttons.get("GMA6Briefing")
			if briefing != null:
				await click(briefing)
				await wait(0.5)
				log_line("briefing voice: " + menu.briefing.current())
				await shot("map-briefing")
				await wait(1.5)
				menu.go_back()
				await wait(0.3)
				log_line("back on the map, voice: '%s'" % menu.briefing.current())
	else:
		menu._confirm_campaign()
		await wait(0.5)
		log_line("campaign text voice: " + menu.briefing.current())
		await shot("legend")
		menu.show_screen("mission")
		await wait(1.5)
		log_line("campaign info voice: " + menu.briefing.current())
		await shot("mission")
		menu.show_screen("blazon")
		await wait(0.3)
		await shot("blazon")
		var choices: Array = []
		var data := ELCampaign.new()
		if data.load_campaign(menu.profile, "Good"):
			for row: Dictionary in data.scenarios:
				if str(row.get("file_name", "")).to_lower() in ["mission261", "mission262"]:
					var copy := row.duplicate()
					copy.campaign = "Good"
					choices.append(copy)
		if choices.size() == 2:
			menu.branch_ui.open(choices, 1)
			await wait(0.3)
			await shot("branch")
		menu.show_screen("campaigns")
		await wait(0.2)

## Every campaign's description, one frame each (legend-<campaign>.png), with
## the text box's lines and whether it scrolls.
func _legends(menu: ELFrontMenu) -> void:
	await _open_campaigns(menu)
	var ids: Array[String] = []
	for card: ELFrontMenu.CardButton in menu.cards: ids.append(card.campaign)
	for id: String in ids:
		menu.show_screen("campaigns")
		menu.select_campaign(id, true)
		await wait(0.2)
		if menu.edition == "el2": menu._open_legend("campaigns")
		else: menu._confirm_campaign()
		await wait(0.4)
		var box := menu.text_box
		if box != null:
			log_line("legend %s box %s lines %d content %d scrolls %s" % [id, str(box.get_global_rect()), box.get_line_count(), box.get_content_height(), str(box.get_content_height() > box.size.y)])
		await shot("legend-" + id)
		menu.briefing.stop_voice()
	if menu.edition != "el2": return
	# Second game: every chapter briefing of every campaign on the same panel
	# (as the campaign map's Briefing shows it); the longest is saved.
	var longest := {}
	for id: String in ELCampaign.available(menu.profile):
		var data := ELCampaign.new()
		if not data.load_campaign(menu.profile, id): continue
		for row: Dictionary in data.scenarios:
			var body := menu.text(str(row.get("briefing", "")))
			if body.length() > str(longest.get("body", "")).length(): longest = {"id": "%s-%s" % [id, row.get("file_name", "")], "body": body, "header": menu.text(str(row.get("header", "")))}
	if longest.is_empty(): return
	# A text longer than any shipped one: every campaign description as its own
	# paragraph after the briefing, to show the paragraph gaps and the scroll.
	var paragraphs := PackedStringArray([longest.body])
	for id: String in ELCampaign.available(menu.profile):
		var data := ELCampaign.new()
		if data.load_campaign(menu.profile, id): paragraphs.append(data.description)
	longest.body = "\n\n".join(paragraphs)
	menu._open_legend("campaigns")
	await wait(0.2)
	menu.briefing.stop_voice()
	menu.labels.caption.text = longest.header
	menu.text_box.text = ELFrontMenu._story_text(longest.body)
	await wait(0.2)
	var box := menu.text_box
	log_line("longest briefing %s (%d chars) lines %d content %d scrolls %s" % [longest.id, longest.body.length(), box.get_line_count(), box.get_content_height(), str(box.get_content_height() > box.size.y)])
	await shot("briefing-longest")
	menu.scroll_text(100)
	await wait(0.2)
	await shot("briefing-longest-end")

## The mission-end picture for a win and a loss of a good and an evil colour.
func _win_lose(menu: ELFrontMenu) -> void:
	var layer := CanvasLayer.new()
	# Above the start-up movies and any message box of the launch.
	layer.layer = 100
	add_child(layer)
	for colour: String in ["Green", "Red"]:
		for victory: bool in [true, false]:
			var screen := ELWinLoseScreen.new()
			layer.add_child(screen)
			screen.setup(menu.profile, victory, colour)
			screen.set_process(false)
			screen.alpha = 1.0
			screen.queue_redraw()
			await wait(0.3)
			log_line("winlose %s %s mask %s" % ["win" if victory else "lose", colour, str(screen.mask)])
			await shot("winlose-%s-%s" % ["win" if victory else "lose", colour.to_lower()])
			screen.finish()
			screen.queue_free()
	layer.queue_free()

func music_state(menu: ELFrontMenu) -> String:
	var audio: Node = view.get("battle_audio")
	var battle := "none"
	if is_instance_valid(audio):
		battle = "paused" if audio.paused else "running"
		for player: Node in audio.get_children():
			if player is AudioStreamPlayer and player.playing and not player.stream_paused: battle += " (playing %s)" % player.name
	return "menu '%s' battle %s" % [menu.music_path().get_file(), battle]

func _loading(menu: ELFrontMenu) -> void:
	await wait(0.5)
	await shot("menu-main")
	for target: String in (["single", "campaign_menu"] if menu.edition == "el2" else ["new", "load"]):
		menu.show_screen(target)
		await wait(0.3)
		await shot("menu-" + target)
	await _open_campaigns(menu)
	menu.select_campaign(menu.cards[0].campaign if not menu.cards.is_empty() else "", true)
	await wait(0.3)
	menu._confirm_campaign()
	if menu.edition == "el1": menu.show_screen("mission")
	await wait(1.0)
	if menu._first_scenario().is_empty():
		log_line("no first chapter")
		return
	log_line("music before: " + music_state(menu))
	menu.start_campaign()
	var shown := false
	for frame in 600:
		await get_tree().process_frame
		var cover: Node = view.get_node_or_null("ChapterLoading")
		if cover != null and not shown:
			shown = true
			log_line("music during the loading: " + music_state(menu))
			await shot("loading")
		elif cover == null and view.get("campaign_view") != null:
			break
	await wait(2.0)
	var map_audio: Variant = view.get("campaign_view").get("audio")
	log_line("music after: " + music_state(menu) + ", map theme '%s' playing %s" % [map_audio.theme if map_audio != null else "", str(map_audio != null and map_audio.background != null and map_audio.background.playing)])
	await shot("loaded")

## The first chapter's map, then two of its battles opened as the pre-battle
## panel's Begin opens them (view._begin_map_encounter), back on the map
## between them: when each battle's first frames came, how long any loading
## screen stood over it and when the duel's turns began ("[probe] battle ...").
func _battle_openings(menu: ELFrontMenu) -> void:
	await _open_campaigns(menu)
	menu.select_campaign(menu.cards[0].campaign if not menu.cards.is_empty() else "", true)
	await wait(0.3)
	menu._confirm_campaign()
	if menu.edition == "el1": menu.show_screen("mission")
	await wait(1.0)
	if menu._first_scenario().is_empty():
		log_line("no first chapter")
		return
	var began := Time.get_ticks_msec()
	menu.start_campaign()
	for frame in 1200:
		await get_tree().process_frame
		if view.get_node_or_null("ChapterLoading") == null and view.get("campaign_view") != null: break
	log_line("battle: map up after %d ms" % (Time.get_ticks_msec() - began))
	var map: ELAdventureView = view.get("campaign_view")
	if map == null: return
	await wait(3.0)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	var state := map.state
	# The first two of the map's creatures or guards a battle can be set up with.
	var opponents := []
	for id: int in state.objects:
		var item: Dictionary = state.objects[id]
		if id == state.main_hero or not item.get("alive", false) or item.get("type") == "hero" and int(item.get("owner", -1)) == state.current_player: continue
		if item.get("type") not in ["monster", "hero"]: continue
		if ELAdventureEncounter.new().prepare(state, state.main_hero, id): opponents.append(id)
		if opponents.size() == 2: break
	log_line("battle: %d opponents" % opponents.size())
	for round in opponents.size():
		var encounter := ELAdventureEncounter.new()
		if not encounter.prepare(state, state.main_hero, opponents[round]):
			log_line("battle %d: not set up (%s)" % [round + 1, encounter.error])
			continue
		map.director.encounter = encounter
		var start := Time.get_ticks_usec()
		var at := func() -> int: return (Time.get_ticks_usec() - start) / 1000
		var covered := [-1, -1]
		var watch := func(node: Node) -> void:
			if node.name != "ChapterLoading": return
			covered[0] = at.call()
			node.tree_exited.connect(func() -> void: covered[1] = at.call())
		view.child_entered_tree.connect(watch)
		view.call("_begin_map_encounter", state.main_hero, opponents[round])
		var frames: Array[String] = []
		var turns: Array[String] = []
		var last := Time.get_ticks_usec()
		var turn := ""
		while at.call() < 12000 and (frames.size() < 60 or (covered[0] >= 0 and covered[1] < 0)):
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			# A frame not yet drawn traced is marked "u", one drawn before DLSS
			# Ray Reconstruction was trusted (where it was asked for) "s".
			var tracer: Node = view.get("path_tracing")
			var mark := ""
			if tracer != null and tracer.get("enabled"):
				if not tracer.call("traced"): mark = "u"
				elif tracer.get("_reconstruction") != null and tracer.call("_ray_reconstruction") and not tracer.get("_rr_trusted"): mark = "s"
			frames.append(str((now - last) / 1000) + mark)
			last = now
			var duel: ELDuel = view.get("duel")
			if duel != null and "%d/%d" % [duel.active_side(), duel.phase] != turn:
				turn = "%d/%d" % [duel.active_side(), duel.phase]
				turns.append("%s@%d" % [turn, at.call()])
		view.child_entered_tree.disconnect(watch)
		var tracing: Node = view.get("path_tracing")
		log_line("battle %d: loading screen %s, traced %s" % [round + 1, ("%d..%d ms" % covered) if covered[0] >= 0 else "none", str(tracing != null and tracing.call("traced"))])
		log_line("battle %d: frames %s" % [round + 1, ", ".join(frames.slice(0, 40))])
		log_line("battle %d: duel turns %s" % [round + 1, ", ".join(turns.slice(0, 10))])
		if round == 0:
			view.call("_drop_battle")
			await wait(1.0)
			map = view.get("campaign_view")
			if map == null: return
			map.director.encounter = null
			map.paused = false
			await wait(2.0)

## The first chapter's map, then its save picture as each kind of save takes
## it, compared with the map drawn without hurry (player report #430).
func _save_pictures(menu: ELFrontMenu) -> void:
	await _open_campaigns(menu)
	menu.select_campaign(menu.cards[0].campaign if not menu.cards.is_empty() else "", true)
	await wait(0.3)
	menu._confirm_campaign()
	if menu.edition == "el1": menu.show_screen("mission")
	await wait(1.0)
	if menu._first_scenario().is_empty():
		log_line("no first chapter")
		return
	menu.start_campaign()
	for frame in 1200:
		await get_tree().process_frame
		if view.get_node_or_null("ChapterLoading") == null and view.get("campaign_view") != null: break
	var map: ELAdventureView = view.get("campaign_view")
	if map == null:
		log_line("save picture FAIL: no map")
		return
	await wait(2.0)
	await _stop_movies()
	await wait(2.0)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	await wait(0.5)
	var failed := 0
	var attempt := 0
	for round in 6:
		for context: String in ["process", "deferred", "post-draw"]:
			for frame in 1 + round % 3: await get_tree().process_frame
			var picture := await save_picture(map, context)
			var name := "%02d-%s" % [attempt, context]
			attempt += 1
			if picture == null:
				failed += 1
				log_line("save picture %s FAIL: none taken" % name)
				continue
			var reference := await reference_picture(map)
			var screen := await screen_picture(get_viewport())
			var difference := picture_difference(picture, reference)
			var ok := difference < SAVE_PICTURE_LIMIT
			if not ok: failed += 1
			log_line("save picture %s %s: difference %.3f" % [name, "PASS" if ok else "FAIL", difference])
			picture.save_png(folder.path_join("save-%s.png" % name))
			reference.save_png(folder.path_join("reference-%s.png" % name))
			screen.save_png(folder.path_join("screen-%s.png" % name))
	log_line("save pictures: %d of %d differ from the map" % [failed, attempt])

## Mean difference (0..1) above which a save picture is not the map: a
## correct one differs by about 0.02 (the map moves), a stale buffer by 0.15+.
const SAVE_PICTURE_LIMIT := 0.08

## The map's save picture, asked for in the frame's processing ("process"),
## from a deferred call ("deferred") or just after a frame was drawn
## ("post-draw"), the places a save starts from.
static func save_picture(map: ELAdventureView, context: String) -> Image:
	var result := {}
	var take := func() -> void:
		result.image = await map._capture_save_preview()
		result.done = true
	match context:
		"deferred": take.call_deferred()
		"post-draw": RenderingServer.frame_post_draw.connect(take, CONNECT_ONE_SHOT)
		_: take.call()
	while not result.has("done"): await map.get_tree().process_frame
	return result.image

## The window's frame (with the HUD and any message over the map), cut and
## scaled as the save picture is.
static func screen_picture(viewport: Viewport) -> Image:
	await RenderingServer.frame_post_draw
	for frame in 2: await viewport.get_tree().process_frame
	return _save_sized(viewport.get_texture().get_image())

## The map from its camera without the HUD, drawn for several frames by a
## viewport of the window's size before it is read: what the save picture
## should show.
static func reference_picture(map: ELAdventureView) -> Image:
	var tree := map.get_tree()
	var camera := map.get_viewport().get_camera_3d()
	var stage := SubViewport.new()
	stage.size = Vector2i(map.get_viewport().get_texture().get_size())
	stage.world_3d = camera.get_world_3d()
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var look := camera.duplicate(0) as Camera3D
	look.compositor = null
	look.transform = camera.get_camera_transform()
	stage.add_child(look)
	map.add_child(stage)
	look.make_current()
	for frame in 8: await tree.process_frame
	var image := stage.get_texture().get_image()
	stage.queue_free()
	return _save_sized(image)

static func _save_sized(image: Image) -> Image:
	var shape := float(ELSaveSlots.PREVIEW_SIZE.x) / ELSaveSlots.PREVIEW_SIZE.y
	var full := image.get_size()
	var cut := Vector2i(mini(full.x, roundi(full.y * shape)), mini(full.y, roundi(full.x / shape)))
	image = image.get_region(Rect2i((full - cut) / 2, cut))
	image.resize(ELSaveSlots.PREVIEW_SIZE.x, ELSaveSlots.PREVIEW_SIZE.y, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	return image

## Mean difference of two save-sized pictures over their middle half.
static func picture_difference(a: Image, b: Image) -> float:
	var total := 0.0
	var count := 0
	for y in range(48, 144, 2):
		for x in range(64, 192, 2):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			total += (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)) / 3.0
			count += 1
	return total / count

## The Duel screen and the preset editor on each of its tabs.
func _duel(menu: ELFrontMenu) -> void:
	menu.show_screen("duel")
	await wait(0.5)
	await shot("duel")
	var duel := menu.duel_ui
	var presets := duel.pool
	if presets.is_empty():
		log_line("no presets")
		return
	duel.open_editor(presets[0], String(presets[0].get("id", "")))
	var tabs := 5 if menu.edition == "el1" else 2
	for tab in tabs:
		duel.select_tab(tab)
		await wait(0.4)
		await shot("duel-editor-%d" % tab)

## The Allods campaign's own files, read the way an exported build reads them.
func _story(menu: ELFrontMenu) -> void:
	var row := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-chapter="): row = int(arg.trim_prefix("--probe-chapter="))
	menu.use_edition("el2")
	await _open_campaigns(menu)
	await wait(1.5)
	await shot("story-cards")
	menu.select_campaign(ELAllodsCampaignProfile.CAMPAIGN, true)
	menu._confirm_campaign()
	if menu.second.get("current") != ELAllodsCampaignProfile.CAMPAIGN:
		log_line("the story is not offered: " + ELAllodsCampaignProfile.problem)
		return
	menu.second.merge({"row": row, "index": row, "played": range(row)}, true)
	menu.show_screen("map")
	await wait(1.0)
	menu._open_briefing()
	await wait(1.0)
	log_line("briefing voice '%s'" % menu.briefing.current())
	await shot("story-briefing")
	menu.show_screen("map")
	menu.start_campaign()
	var began := Time.get_ticks_msec()
	while view.get("campaign_view") == null and Time.get_ticks_msec() - began < 60000: await get_tree().process_frame
	var map: ELAdventureView = view.get("campaign_view")
	if map == null:
		log_line("the chapter did not open")
		return
	var heard := []
	began = Time.get_ticks_msec()
	while heard.size() < 4 and Time.get_ticks_msec() - began < 60000 and is_instance_valid(map):
		await wait(0.2)
		if not heard.is_empty() and map.director.can_move(): break
		if map.director.dialogue.is_empty() or map.dialogue_panel == null or not map.dialogue_panel.is_visible_in_tree(): continue
		var key := str(map.director.dialogue.get("text_id", ""))
		heard.append(key)
		await wait(0.5)
		var spoken := map.state.map.profile.text(key)
		var stream: AudioStream = map.audio.voice.stream
		log_line("line %s '%s' voice %.1f s" % [key, spoken.left(50), stream.get_length() if stream != null else 0.0])
		await shot("story-" + key)
		map.director.acknowledge("OK")
