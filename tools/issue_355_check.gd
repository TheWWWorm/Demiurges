extends SceneTree
## Player report #355 (first game map side column): a hero with skills to
## learn shows the blinking skills mark on its portrait, at the lower right
## (52,30) as in the original, or at the upper right while the free-movement
## steps readout takes the lower right corner. The mark goes once the picks
## are spent. Set ISSUE_355_OUT to a folder to save the portrait captures.
##
##   godot --path game --script ../tools/issue_355_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1
func frames(count: int) -> void:
	for i in count: await process_frame
func _initialize() -> void:
	_run.call_deferred()

func capture(slot: Control, name: String) -> Image:
	await frames(3)
	# The window may be scaled: cut the slot out at its screen size, then bring
	# it back to the slot's own 74x49 pixels.
	var image := root.get_texture().get_image()
	var scale := Vector2(image.get_size()) / root.get_visible_rect().size
	var rect := slot.get_global_transform_with_canvas()
	var shot := image.get_region(Rect2i(Vector2i((rect.origin * scale).round()), Vector2i((slot.size * rect.get_scale() * scale).round())))
	shot.resize(int(slot.size.x), int(slot.size.y), Image.INTERPOLATE_NEAREST)
	var out := OS.get_environment("ISSUE_355_OUT")
	if not out.is_empty():
		var big := shot.duplicate() as Image
		big.resize(shot.get_width() * 4, shot.get_height() * 4, Image.INTERPOLATE_NEAREST)
		big.save_png(out + "/issue355-%s.png" % name)
	return shot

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
	var hud: ELAdventureHud = map.hud
	var state := map.state
	var slot: ELAdventureHud.PortraitSlot = hud.slots[0]
	var hero := state.object(slot.hero)
	check(not hero.is_empty() and hero.get("type") == "hero", "the first slot lists a hero")
	hero.skill_points = 0
	view.settings.values.free_movement = false
	await frames(2)
	map._refresh_hero_info()
	await frames(2)
	check(not slot.skill_mark, "no mark without skill picks")
	var plain := await capture(slot, "none")
	# Picks to spend; keep the map from opening the HeroScreen on its own.
	map.first_level_ups.clear()
	hero.skill_points = 1
	map._refresh_hero_info()
	await frames(2)
	check(slot.skill_mark, "a hero with skill picks shows the skills mark")
	check(slot.is_processing(), "the mark redraws for its blink")
	var marked := await capture(slot, "mark")
	var corner := Rect2i(Vector2i(ELAdventureHud.SKILL_MARK_AT), Vector2i(20, 19))
	check(marked.get_region(corner).get_data() != plain.get_region(corner).get_data(), "the mark is drawn at the lower right (52,30)")
	view.settings.values.free_movement = true
	await frames(2)
	map._refresh_hero_info()
	await frames(2)
	check(not slot.steps.is_empty(), "free movement shows the steps readout")
	var stepped := await capture(slot, "steps")
	var top := Rect2i(Vector2i(int(ELAdventureHud.SKILL_MARK_AT.x), 0), Vector2i(20, 20))
	check(stepped.get_region(top).get_data() != plain.get_region(top).get_data(), "with the steps readout the mark moves to the upper right")
	hero.skill_points = 0
	map._refresh_hero_info()
	await frames(2)
	check(not slot.skill_mark and not slot.is_processing(), "the mark goes once the picks are spent")
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
