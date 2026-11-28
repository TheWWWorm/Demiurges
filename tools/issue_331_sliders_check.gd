extends SceneTree
## Issue #331: every scroll area with the original up/down arrows carries the
## original scroller thumb in the column between them, in both games, through
## the one shared ELListThumb:
## - first game: the campaign mission description (CIScrollRU/RD), the single
##   scenario description (SMScrollRU/RD) and list, the save list, every tab
##   of the duel deck editor (EHScrollU1..3), the tutorial window's text;
## - second game: the chapter briefing (CTUp/CTDown), the single scenario
##   description and list, the save list and its info box (SMInfoU/D), the
##   replay list, the duel deck list, the encyclopedia list, the combat
##   tutorial and replay player's text (TP_ScrollUp/Down).
## A text thumb steps by lines: a track click moves at most five lines
## towards the pointer, a drag follows the pointer, and the thumb is centred
## while nothing scrolls.
##
##   godot --headless --path game --script ../tools/issue_331_sliders_check.gd
##
## Rendered, with --shots=<folder>, a picture of each screen is saved:
##   godot --path game --rendering-method gl_compatibility --resolution 1280x720 --script ../tools/issue_331_sliders_check.gd -- --shots=<folder>
## Needs the original games' files (user://profiles.json); without them a game
## is skipped.

var failures: Array[String] = []
var shots := ""
var host: Control

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func frames(count: int) -> void:
	for i in count: await process_frame

func shot(name: String) -> void:
	if shots.is_empty(): return
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(shots.path_join(name + ".png"))

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	root.size = Vector2i(1280, 720)
	host = Control.new()
	host.size = Vector2(root.size)
	root.add_child(host)
	_unit()
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary: paths = {}
	var mounted := {}
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		if paths.has(edition) and profile.mount(edition, str(paths[edition])): mounted[edition] = profile
		else: print("SKIP: %s files are not configured or could not be mounted" % edition)
	for edition: String in mounted:
		ELRemakeText.use(mounted[edition])
		var menu := ELFrontMenu.new()
		host.add_child(menu)
		menu.size = host.size
		if not menu.build(mounted, edition):
			print("SKIP: %s has no front-end art" % edition)
			menu.queue_free()
			continue
		await frames(2)
		if edition == "el1": await _first(menu)
		else: await _second(menu)
		menu.queue_free()
		await frames(2)
		await _tutorial_panel(mounted[edition])
	print("ISSUE 331 SLIDERS CHECK: %d failure(s)" % failures.size())
	host.queue_free()
	await frames(3)
	# The remake's translation is a scripted resource in the TranslationServer;
	# it must go while GDScript still runs, or the engine crashes on exit.
	ELRemakeText.release()
	quit(0 if failures.is_empty() else 1)

## A thumb on the menu canvas in the column between its arrows, with art.
func _between(menu: ELFrontMenu, key: String, up: String, down: String, what: String) -> ELListThumb:
	var thumb: ELListThumb = menu.labels.get(key)
	var up_button: Control = menu.buttons.get(up)
	var down_button: Control = menu.buttons.get(down)
	check(thumb != null and is_instance_valid(thumb) and thumb.texture != null, "%s: the original scroller thumb is there" % what)
	if thumb == null or up_button == null or down_button == null: return thumb
	check(thumb.visible and thumb.position.y == up_button.position.y + up_button.size.y and thumb.position.y + thumb.size.y == down_button.position.y
		and thumb.position.x == up_button.position.x, "%s: its track is the column between %s and %s" % [what, up, down])
	return thumb

## A text thumb: lines, five-line track clicks, a drag, centred when short.
func _text_steps(menu: ELFrontMenu, thumb: ELListThumb, what: String) -> void:
	if thumb == null or menu.text_box == null: return
	var box := menu.text_box
	var lines := PackedStringArray()
	for i in 80: lines.append("Line %d of a long description." % i)
	box.text = "\n".join(lines)
	await frames(3)
	var bar := box.get_v_scroll_bar()
	check(int(thumb.last.call()) > 10, "%s: a long text gives the thumb its lines (%d)" % [what, int(thumb.last.call())])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(thumb.size.x * 0.5, thumb.size.y - 1)
	thumb._gui_input(click)
	check(int(thumb.offset.call()) == 5 and is_equal_approx(bar.value, 5 * ELFrontMenu.TEXT_LINE), "%s: a click on the track's end scrolls five lines (%d)" % [what, int(thumb.offset.call())])
	check(thumb.thumb_rect().position.y > 0.0, "%s: the thumb moves down with the text" % what)
	menu.scroll_text(-100)
	await frames(1)
	check(int(thumb.offset.call()) == 0 and thumb.thumb_rect().position.y == 0.0, "%s: the arrows' scroll moves the thumb back to the top" % what)
	var grab := thumb.thumb_rect().get_center()
	click.position = grab
	thumb._gui_input(click)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(grab.x, thumb.size.y + 50)
	thumb._gui_input(motion)
	click.pressed = false
	thumb._gui_input(click)
	check(int(thumb.offset.call()) == int(thumb.last.call()), "%s: dragging the thumb to the bottom shows the text's end" % what)
	box.text = "Short."
	await frames(3)
	var rect := thumb.thumb_rect()
	check(int(thumb.last.call()) == 0 and absf(rect.get_center().y - thumb.size.y * 0.5) <= 1.0, "%s: the thumb is centred while the text does not scroll" % what)

## The shared thumb's own rules without game files.
func _unit() -> void:
	var box := RichTextLabel.new()
	box.size = Vector2(200, 100)
	box.scroll_active = true
	host.add_child(box)
	var up := Control.new()
	up.position = Vector2(210, 0)
	up.size = Vector2(15, 12)
	var down := Control.new()
	down.position = Vector2(210, 140)
	down.size = Vector2(15, 12)
	host.add_child(up)
	host.add_child(down)
	var thumb := ELListThumb.for_text(host, box, up, down, PlaceholderTexture2D.new(), 10.0)
	check(thumb != null and thumb.position == Vector2(210, 12) and thumb.size == Vector2(15, 128), "a text thumb's track is the column between its arrows")
	check(ELListThumb.for_text(host, box, up, null, null) == null and ELListThumb.for_list(host, box, Callable(), null, down, null) == null, "without both arrows there is no thumb")
	down.position.y = 200
	up.hide()
	thumb._process(0.0)
	check(thumb.size.y == 188.0 and not thumb.visible, "the thumb follows its arrows' place and visibility")
	for node: Node in [thumb, box, up, down]: node.free()

# --- First game --------------------------------------------------------------

func _first(menu: ELFrontMenu) -> void:
	# Campaign mission description.
	menu.show_screen("new")
	menu.show_screen("campaigns")
	await frames(3)
	if not menu.cards.is_empty():
		menu.select_campaign(menu.cards[0].campaign, true)
		menu._confirm_campaign()
		await frames(2)
		if menu.briefing != null: menu.briefing.stop_voice()
		menu.show_screen("mission")
		await frames(3)
		if menu.briefing != null: menu.briefing.stop_voice()
		await shot("el1-mission-description")
		var thumb := _between(menu, "text_thumb", "CIScrollRU", "CIScrollRD", "first game mission description")
		await _text_steps(menu, thumb, "first game mission description")
	else: check(false, "first game: a campaign to open")
	# Single scenario: list and description.
	menu.show_screen(menu.single_ui.screen_name())
	await frames(3)
	await shot("el1-single")
	_between(menu, "list_thumb", "SMScrollLU", "SMScrollLD", "first game scenario list")
	var description := _between(menu, "text_thumb", "SMScrollRU", "SMScrollRD", "first game scenario description")
	await _text_steps(menu, description, "first game scenario description")
	# The save list.
	menu.show_screen("load_mission")
	await frames(3)
	await shot("el1-load")
	_between(menu, "list_thumb", "SMScrollU", "SMScrollD", "first game save list")
	check(not menu.labels.has("text_thumb"), "first game save screen: no info arrows, no info thumb")
	# Every tab of the duel deck editor.
	var duel := menu.duel_ui
	duel.refresh_pool()
	var preset := ELDuelPresets.blank("Green", 1)
	preset.level = 10
	preset.resource_level = 5
	duel.open_editor(preset, "")
	await frames(2)
	for tab in ELDuelScreen.EL1_TABS.size():
		duel.select_tab(tab)
		await frames(3)
		var arrows := "3"
		if duel.choice_view.grid: arrows = "2" if tab == 0 else "1"
		var thumb := _between(menu, "choice_thumb", "EHScrollU" + arrows, "EHScrollD" + arrows, "first game deck editor tab %d" % (tab + 1))
		await shot("el1-deck-editor-tab%d" % (tab + 1))
		if thumb == null: continue
		var span := maxi(0, duel.choice_view.total_rows() - duel.choice_view.visible_rows())
		check(int(thumb.last.call()) == span, "first game deck editor tab %d: the thumb spans the tab's rows (%d)" % [tab + 1, span])
		if span > 0:
			duel.choice_view.scroll(span)
			await frames(2)
			check(thumb.thumb_rect().end.y == thumb.size.y, "first game deck editor tab %d: the last rows put the thumb at the bottom" % (tab + 1))
			if tab == 0: await shot("el1-deck-editor-tab1-end")
	duel.edit = {}
	menu.show_screen("main")

# --- Second game -------------------------------------------------------------

func _second(menu: ELFrontMenu) -> void:
	# Chapter briefing / campaign text.
	menu.show_screen("campaign_menu")
	menu.show_screen("campaigns")
	await frames(3)
	if not menu.cards.is_empty():
		menu.select_campaign(menu.cards[0].campaign, true)
		menu._open_legend("campaigns")
		await frames(3)
		if menu.briefing != null: menu.briefing.stop_voice()
		await shot("el2-legend")
		var thumb := _between(menu, "text_thumb", "CTUp", "CTDown", "second game campaign text")
		await _text_steps(menu, thumb, "second game campaign text")
	else: check(false, "second game: a campaign to open")
	menu.show_screen(menu.single_ui.screen_name())
	await frames(3)
	await shot("el2-single")
	_between(menu, "list_thumb", "SMScrollLU", "SMScrollLD", "second game scenario list")
	var description := _between(menu, "text_thumb", "SMScrollRU", "SMScrollRD", "second game scenario description")
	await _text_steps(menu, description, "second game scenario description")
	menu.show_screen("load_mission")
	await frames(3)
	await shot("el2-load")
	_between(menu, "list_thumb", "SMScrollU", "SMScrollD", "second game save list")
	var info := _between(menu, "text_thumb", "SMInfoU", "SMInfoD", "second game save info")
	await _text_steps(menu, info, "second game save info")
	menu.show_screen("replay_load")
	await frames(3)
	_between(menu, "list_thumb", "ReplayScrScrollU", "ReplayScrScrollD", "second game replay list")
	menu.show_screen("duel")
	await frames(3)
	await shot("el2-duel")
	_between(menu, "list_thumb", "DuPresetsScrollU", "DuPresetsScrollD", "second game duel deck list")
	menu.show_screen("encyclopaedia")
	await frames(3)
	await shot("el2-encyclopaedia")
	var scroller: Variant = menu.labels.get("scroller")
	check(scroller is ELListThumb and scroller.texture != null and scroller.align == 0.0, "second game encyclopedia: the shared thumb at its scroll column's left edge")
	menu.show_screen("main")

# --- Tutorial texts ----------------------------------------------------------

func _tutorial_panel(profile: ELProfile) -> void:
	var long := ""
	for i in 60: long += "A long tutorial text, line %d of many. " % i
	if profile.id == "el1":
		var panel := ELFirstTutorialPanel.new()
		host.add_child(panel)
		panel.build(profile, ELFirstTutorial.new(), ELFirstTutorial.ADVENTURE)
		panel.show()
		panel.body.text = long
		panel._layout()
		await frames(3)
		await shot("el1-tutorial")
		var thumb := panel.thumb
		check(thumb != null and thumb.visible and thumb.texture != null, "first game tutorial: the text's scroller thumb shows with its arrows")
		if thumb != null:
			var up: Control = panel.buttons.TuScrollU
			check(thumb.position.x == up.position.x and thumb.position.y == up.position.y + up.size.y and thumb.size.y > 300, "first game tutorial: the thumb's track is the column between TuScrollU and TuScrollD")
			check(int(thumb.last.call()) > 0, "first game tutorial: the long text scrolls in lines (%d)" % int(thumb.last.call()))
			panel.body.text = "Short."
			panel._layout()
			await frames(2)
			check(not thumb.visible, "first game tutorial: a text that fits hides the arrows and the thumb")
		panel.queue_free()
	else:
		for player: bool in [false, true]:
			var panel := ELCombatTutorialPanel.new()
			host.add_child(panel)
			panel.size = host.size
			panel.build(profile, player)
			panel.set_text(long)
			await frames(3)
			var what := "second game %s" % ("replay player" if player else "combat tutorial")
			await shot("el2-" + ("tutorial-player" if player else "combat-tutorial"))
			var thumb := panel.thumb
			check(thumb != null and thumb.visible and thumb.texture != null, "%s: the text's scroller thumb shows with its arrows" % what)
			if thumb != null:
				var up: Control = panel.buttons.TP_ScrollUp
				check(thumb.position.y == up.position.y + up.size.y and thumb.size.y > 100, "%s: the thumb's track is the column between TP_ScrollUp and TP_ScrollDown" % what)
				check(int(thumb.last.call()) > 0, "%s: the long text scrolls in lines (%d)" % [what, int(thumb.last.call())])
			panel.queue_free()
	await frames(2)
