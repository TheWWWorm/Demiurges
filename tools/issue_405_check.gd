extends SceneTree
## Player report #405 (first game): a global spell scroll in the hero
## screen's items row, whole or a part of one, has the original's picture
## tooltip: the spell's picture, its name and its description, from the
## game's own GlobalSpells texts (in the installed game's language). The
## right button holds it up, as an artifact's text, in the map's one
## tooltip (#432; no tooltip on a rest of the pointer). Set ISSUE_405_OUT to a folder to save captures of both tooltips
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

var tips: ELCombatTooltip

## A real pointer move to a point of the screen's sheet, the button as it is.
func motion(screen: ELHeroScreenView, at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * (screen.sheet.get_global_transform_with_canvas() * at)
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 0
	Input.parse_input_event(event)
	await frames(3)

func right(screen: ELHeroScreenView, at: Vector2, pressed: bool) -> void:
	await motion(screen, at)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
	event.position = root.get_final_transform() * (screen.sheet.get_global_transform_with_canvas() * at)
	event.global_position = event.position
	Input.parse_input_event(event)
	await frames(3)

## The shown tooltip's title and text (its first two labels).
func tip_title() -> String:
	return tips.panel._labels[0].text if tips.panel.visible and tips.panel._labels.size() > 0 else ""

func tip_body() -> String:
	return tips.panel._labels[1].text if tips.panel.visible and tips.panel._labels.size() > 1 else ""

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
	tips = map.first_tips
	check(screen != null, "the hero screen opens")
	if screen == null:
		quit(1)
		return
	for index in 2:
		var code: String = ["RSSR", part][index]
		var at := screen.slot_rect(0, index).get_center()
		await motion(screen, at)
		var what := "whole spell" if index == 0 else "part"
		check(not tips.panel.visible, "the %s shows nothing on a rest of the pointer" % what)
		await right(screen, at, true)
		check(tip_title() == ELGlobalSpells.title(profile, code) and tip_body() == description(profile, code).strip_edges() and tips.panel._picture.visible and tips.panel._picture.texture != null, "the %s shows its picture, name and description (%s / %s)" % [what, tip_title(), tip_body()])
		check(screen.tooltip_at(at) == screen.item_tip_at(at), "the %s's plain text is its name and description" % what)
		await capture(["full", "part"][index])
		await right(screen, at, false)
		check(not tips.panel.visible, "letting the button go closes the %s's tooltip" % what)
	check(not screen.item_tip_at(screen.slot_rect(0, 0).get_center()).contains(profile.text("T_GLOBAL_SPELL_FULL")), "the scroll's text no longer says only that it is a global spell")
	var held := screen.slot_rect(0, 1).get_center()
	await right(screen, held, true)
	check(tip_title() == ELGlobalSpells.title(profile, part), "a right press holds the part's tooltip up")
	await motion(screen, screen.slot_rect(0, 0).get_center())
	check(tip_title() == ELGlobalSpells.title(profile, "RSSR"), "moved with the button down, it shows the whole spell's")
	await right(screen, held, false)
	check(not tips.panel.visible, "letting the button go closes it")
	screen.cancel()
	await frames(2)
	player.color = color
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
