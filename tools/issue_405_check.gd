extends SceneTree
## Player report #405 (first game): a global spell scroll in the hero
## screen's items row, whole or a part of one, has the original's picture
## tooltip: the spell's picture, its name and its description, from the
## game's own GlobalSpells texts (in the installed game's language). It opens
## under the pointer and is held up by the right button, as an artifact's
## text is. Set ISSUE_405_OUT to a folder to save captures of both tooltips
## (run windowed).
##
##   godot --path game --script ../tools/issue_405_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1
func frames(count: int) -> void:
	for i in count: await process_frame
func _initialize() -> void:
	_run.call_deferred()

func capture(name: String) -> void:
	var out := OS.get_environment("ISSUE_405_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(4)
	root.get_texture().get_image().save_png(out + "/issue405-%s.png" % name)

func motion(screen: ELHeroScreenView, at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	screen.sheet._gui_input(event)

func right(screen: ELHeroScreenView, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.position = at
	screen.sheet._gui_input(event)

func description(profile: ELProfile, code: String) -> String:
	var key := str(ELGlobalSpells.row(profile, code).get("Description", ""))
	return profile.text(key) if not key.is_empty() and profile.text(key) != key else ""

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	await frames(5)
	var row := {}
	var campaign := ELCampaign.new()
	if campaign.load_campaign(view.profiles.el1, "Good"):
		for scenario: Dictionary in campaign.scenarios:
			if str(scenario.get("file_name", "")).to_lower() == "mission21":
				row = scenario.duplicate()
				row.campaign = "Good"
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	await frames(30)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	var state := map.state
	var profile := state.map.profile
	# Every global spell names and describes itself in the game's texts.
	var missing: Array[String] = []
	for code: String in profile.table("GlobalSpells"):
		if ELGlobalSpells.title(profile, code) == code or description(profile, code).is_empty(): missing.append(code)
	check(profile.table("GlobalSpells").size() > 20 and missing.is_empty(), "every global spell has a name and a description (missing: %s)" % ", ".join(missing))
	var hero := state.object(map.hud.slots[0].hero)
	check(not hero.is_empty() and hero.get("type") == "hero", "the first slot lists a hero")
	# The original captures: Resurrection whole and Terminal Discharge (a
	# black spell, whose own picture is its first piece) as a part. A scroll
	# resolves to the spell of its holder's colour, so the player is black here.
	var player: Dictionary = state.players[int(hero.get("owner", 0))]
	var color: Variant = player.get("color")
	player.color = "Black"
	var part := "CLPS"
	hero.artifacts = []
	hero.gs_items = [{"kind": ELMapPickups.FULL, "spells": ["RSSR"]}, {"kind": ELMapPickups.PART, "spells": [part]}]
	map.open_hero_screen(int(hero.uid))
	await frames(3)
	var screen: ELHeroScreenView = map.hero_screen
	check(screen != null and screen.scroll_tip != null, "the hero screen opens with a scroll tooltip")
	if screen == null:
		quit(1)
		return
	var tip := screen.scroll_tip
	for index in 2:
		var code: String = ["RSSR", part][index]
		var at := screen.slot_rect(0, index).get_center()
		motion(screen, at)
		await frames(1)
		var what := "whole spell" if index == 0 else "part"
		check(tip.visible and tip.title == ELGlobalSpells.title(profile, code) and tip.body == description(profile, code).strip_edges() and tip.picture != null, "the %s shows its picture, name and description (%s / %s)" % [what, tip.title, tip.body])
		check(screen.tooltip_at(at).is_empty(), "the %s has no plain text tooltip besides it" % what)
		check(tip.get_index() == screen.sheet.get_child_count() - 1 and Rect2(-ELHeroScreenView.ORIGIN, Vector2(1024, 768)).encloses(tip.get_rect()), "the %s's tooltip is drawn on top and stays on screen" % what)
		await capture(["full", "part"][index])
	check(not screen.item_tip_at(screen.slot_rect(0, 0).get_center()).contains(profile.text("T_GLOBAL_SPELL_FULL")), "the scroll's text no longer says only that it is a global spell")
	motion(screen, Vector2(5, 5))
	await frames(1)
	check(not tip.visible, "the tooltip closes away from the scroll")
	var held := screen.slot_rect(0, 1).get_center()
	right(screen, held, true)
	await frames(1)
	check(tip.visible and tip.title == ELGlobalSpells.title(profile, part), "a right click holds the part's tooltip up")
	motion(screen, Vector2(5, 5))
	await frames(1)
	check(tip.visible, "the held tooltip stays while the button is down")
	right(screen, held, false)
	await frames(1)
	check(not tip.visible, "letting the button go closes it")
	screen.cancel()
	await frames(2)
	player.color = color
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
