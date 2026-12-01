extends SceneTree
## Player report #379 (first game): learning Mobility widens the hero's sight,
## and every place that shows Sight follows it. The original's hero screen,
## like its tooltips and the pre-battle panel, shows the recalculated maximum
## movement (Mobility, Wanderers' Citadels, Spring of Dexterity applied), the
## same value the sight disc is built from. Set ISSUE_379_OUT to a folder to
## save hero screen captures before and after learning the skill (run windowed).
##
##   godot --path game --script ../tools/issue_379_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1
func frames(count: int) -> void:
	for i in count: await process_frame
func _initialize() -> void:
	_run.call_deferred()

func capture(name: String) -> void:
	var out := OS.get_environment("ISSUE_379_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(4)
	root.get_texture().get_image().save_png(out + "/issue379-%s.png" % name)

func sight_label(screen: ELHeroScreenView) -> String:
	for entry: Dictionary in screen._labels:
		if entry.key == "stat" and int(entry.get("side", 0)) == 0 and int(entry.line) == 2: return (entry.label as Label).text
	return ""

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
	var profile := state.map.profile
	var hero := state.object(hud.slots[0].hero)
	check(not hero.is_empty() and hero.get("type") == "hero", "the first slot lists a hero")
	map.first_level_ups.clear()
	hero.skills.erase("MOBL")
	ELStrategy.recalculate(hero)
	var base := int(hero.base_ap)
	check(ELStrategy.sight(hero) == base, "without Mobility the hero's Sight is its base %d" % base)
	map.open_hero_screen(int(hero.uid))
	await frames(3)
	var screen: ELHeroScreenView = map.hero_screen
	check(screen != null and sight_label(screen) == str(base), "the hero screen shows Sight %d before Mobility" % base)
	# Learn Mobility through the hero screen's level-up offer, as a player does.
	hero.skill_points = 1
	hero.skill_offers = ["MOBL", "HEAL", "BARG"]
	screen.offer_pick = 0
	screen.refresh()
	await capture("before")
	screen._accept_skill()
	await frames(2)
	var widened := ELStrategy.capacity(base, 0)
	check(int(hero.skills.get("MOBL", -1)) == 0 and int(hero.strategy_capacity) == widened, "Mobility raises the maximum movement to %d" % widened)
	check(ELFog.sight_radius(hero) == widened + 1, "the sight disc is the raised value plus one")
	check(sight_label(screen) == str(widened), "the hero screen shows Sight %d after Mobility (shows %s)" % [widened, sight_label(screen)])
	await capture("after")
	screen.cancel()
	await frames(2)
	var line := "%s: %d" % [profile.text("T_SIGHT"), widened]
	check(str(hud.describe(hero, {}).get("text", "")).contains(line), "the map tooltip shows the same Sight")
	var fort := {}
	for item: Dictionary in state.objects.values():
		if item.get("group") == "forts": fort = item
	if not fort.is_empty():
		var held: Variant = fort.get("garrison", -1)
		fort.garrison = int(hero.uid)
		# A fort only remembered keeps its garrison unknown (#390): look at it in sight.
		ELFog.reveal_for_console(state, state.current_player, true)
		check(str(hud.describe_site(fort, {}).get("text", "")).contains(line), "a garrisoned fort's tooltip shows the same Sight")
		fort.garrison = held
	var foe := {}
	for item: Dictionary in state.objects.values():
		if item.get("type") == "monster" and item.get("alive", false): foe = item
	if not foe.is_empty():
		hud.show_precombat(int(hero.uid), int(foe.uid), 1, 1)
		check((hud.precombat_labels.values[0][2] as Label).text == str(widened), "the pre-battle panel shows the same Sight")
		hud.hide_precombat()
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
