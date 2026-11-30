extends SceneTree
## Player reports #387-#389 (first game spell grids): a laboratory's building
## screen shades its next tier once and the tier after it twice (#387), spell
## icons carry one to three rarity dashes (#388), and empty places show the
## knotted tile (#389). Set
## ISSUES_387_389_OUT to a folder to save captures of the screens (run
## windowed, 1024x768).
##
##   godot --path game --resolution 1024x768 --script ../tools/issues_387_389_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1
func frames(count: int) -> void:
	for i in count: await process_frame
func _initialize() -> void:
	_run.call_deferred()

func capture(name: String) -> void:
	var out := OS.get_environment("ISSUES_387_389_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(4)
	root.get_texture().get_image().save_png(out + "/issues387-389-%s.png" % name)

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
	# #387: a laboratory with spells in all three tiers, at its first level.
	var lab := {}
	for item: Dictionary in state.objects.values():
		if not ELBuildingScreen.has_spells(item): continue
		item.owner = state.current_player
		var tiers := ELBuildingScreen.spell_tiers(state, item)
		if not tiers[1].is_empty() and not tiers[2].is_empty() and tiers[0].size() + tiers[1].size() + tiers[2].size() < 15:
			lab = item
			break
	check(not lab.is_empty(), "a laboratory sells spells in all three tiers")
	if lab.is_empty():
		quit(1)
		return
	lab.owner = state.current_player
	check(is_equal_approx(ELFirstSpellCells.shaded(1), 119.0 / 255.0) and ELFirstSpellCells.shaded(2) < 0.25, "one shade pass keeps 47%% of the colour, two keep 22%% (%.3f, %.3f)" % [ELFirstSpellCells.shaded(1), ELFirstSpellCells.shaded(2)])
	for level in 3:
		lab.level = level
		map.open_building_screen(int(lab.uid))
		await frames(3)
		var screen := map.building_screen
		var tiers := ELBuildingScreen.spell_tiers(state, lab)
		var expected: Array = []
		for tier in 3:
			for code: String in tiers[tier]: expected.append(clampi(tier - level, 0, 2))
		var shades: Array = screen.spell_entries().map(func(entry: Dictionary) -> int: return int(entry.shade))
		check(shades == expected, "level %d: shade passes per spell follow the tiers above the level %s" % [level + 1, str(shades)])
		await capture("building-level%d" % (level + 1))
		map._close_building_screen()
		await frames(2)
	# #388: the rarity dashes in the icon's top-left corner.
	var by_rarity := {}
	for code: String in profile.table("CombatSpells"):
		var rarity := str(profile.table("CombatSpells")[code].get("Rarity", ""))
		if not by_rarity.has(rarity): by_rarity[rarity] = code
	var sources: Array = []
	for rarity: String in ELFirstSpellCells.RARITIES:
		sources.append(ELFirstSpellCells.mark_source(ELFirstSpellCells.rarity(profile, str(by_rarity.get(rarity, "")))))
	check(sources == [Rect2(), Rect2(0, 100, 15, 7), Rect2(15, 100, 15, 7), Rect2(30, 100, 15, 7)], "Cantrip, Common, Rare and Unique show none, one, two and three dashes %s" % str(sources))
	var marks := ELFirstSpellCells.sheet(profile, "TOOLTIP")
	var lit := 0
	if marks != null:
		var image := marks.get_image()
		for step in range(1, 4):
			var source := ELFirstSpellCells.mark_source(step)
			var yellow := 0
			for y in range(int(source.position.y), int(source.end.y)):
				for x in range(int(source.position.x), int(source.end.x)):
					var pixel := image.get_pixel(x, y)
					if pixel.a > 0.5 and pixel.r > 0.7 and pixel.g > 0.6 and pixel.b < 0.4: yellow += 1
			if yellow >= 6 * step: lit += 1
	check(lit == 3, "the TOOLTIP sheet holds one, two and three yellow dashes there")
	# #389: empty places show the knotted HERO_PANEL_3 tile, not a plain one.
	var tiles := ELFirstSpellCells.sheet(profile, "HERO_PANEL_3")
	var spread := 0.0
	if tiles != null:
		var image := tiles.get_image()
		var low := 1.0
		var high := 0.0
		for y in range(60, 110):
			for x in range(206, 256):
				var value := image.get_pixel(x, y).get_luminance()
				low = minf(low, value)
				high = maxf(high, value)
		spread = high - low
	check(spread > 0.25, "the empty tile is patterned (brightness spread %.2f)" % spread)
	print("ISSUES #387-#389: %d failure(s)" % fails)
	quit(fails)
