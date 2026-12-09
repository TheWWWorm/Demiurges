extends SceneTree
## Player report #390 (first game): the original hides forts and castles in
## remembered fog. The remake draws them dimmed like the other buildings but
## tells nothing of who holds them: no blazon (even over the viewer's own
## fort) and a tooltip without owner or garrison. Other own objects that stay
## drawn in remembered fog keep their blazon.
## Requires the first game configured in user://profiles.json.
##
##   godot --headless --path game --script ../tools/issue_390_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var profile := ELProfile.new()
	if not (paths is Dictionary and paths.has("el1") and profile.mount("el1", paths.el1)):
		check(false, "Configure the first game in user://profiles.json")
		quit(1)
		return
	var campaign := ELCampaign.new()
	campaign.load_campaign(profile, "Good")
	var row := {}
	for scenario: Dictionary in campaign.scenarios:
		if str(scenario.get("file_name", "")).to_lower() == "mission21": row = scenario
	var settings := ELSettings.new()
	settings.use_edition("el1")
	settings.values.show_tutorial = false
	var view := ELAdventureView.new()
	root.add_child(view)
	var built := view.build(profile, row, settings, 1)
	check(built, "Build the Good campaign's mission21")
	if built:
		view.set_process(false)
		var state := view.state
		var player := state.current_player
		var fort := {}
		var mine := {}
		for item: Dictionary in state.objects.values():
			if fort.is_empty() and ELFog.garrisoned(item) and (item.get("group") == "forts" or item.get("type") == "fort"): fort = item
			if mine.is_empty() and item.get("type") == "resource_mine": mine = item
		check(not fort.is_empty() and not mine.is_empty(), "The map has a fort and a mine")
		if not fort.is_empty() and not mine.is_empty():
			fort.owner = player
			mine.owner = player
			var mask := ELFog.bit(player)
			var seen := PackedByteArray()
			seen.resize(state.map.width * state.map.height)
			state.explored.fill(mask)
			state.fog.visible = seen
			view.presentation.sync()
			view.presentation._process(0.0)
			var fort_blazon: Dictionary = view.presentation.blazons.get(fort.uid, {})
			var mine_blazon: Dictionary = view.presentation.blazons.get(mine.uid, {})
			check(ELFog.shown(state, player, fort), "the remembered fort itself stays drawn")
			var hero := {}
			for item: Dictionary in state.objects.values():
				if hero.is_empty() and item.get("type") == "hero" and item.get("alive", false) and int(item.owner) == player: hero = item
			fort.garrison = int(hero.get("uid", -1))
			var tip: Dictionary = view.hud.describe_site(fort, {})
			check(str(tip.get("text", "x")).is_empty(), "#390: a remembered fort's tooltip names no owner or garrison (%s)" % tip.get("text", ""))
			var castle := ELFirstScenario.castle_object(state, player)
			if not castle.is_empty():
				check(ELFog.shown(state, player, castle), "a remembered castle stays drawn")
				check(str(view.hud.describe(castle, {}).get("text", "x")).is_empty(), "#390: a remembered castle's tooltip tells nothing of it")
			check(not fort_blazon.is_empty() and not fort_blazon.back.visible and not fort_blazon.fore.visible,
				"#390: the own fort's blazon is hidden with the fort in remembered fog")
			check(not mine_blazon.is_empty() and mine_blazon.fore.visible, "an own mine in remembered fog keeps its blazon")
			for y in range(state.map.height):
				for x in range(state.map.width): seen[y * state.map.width + x] = mask
			state.fog.visible = seen
			view.presentation._process(0.0)
			check(fort_blazon.fore.visible and fort_blazon.back.visible, "#390: the fort's blazon returns in line of sight")
			check(not str(view.hud.describe_site(fort, {}).get("text", "")).is_empty(), "#390: a fort in sight names its owner and garrison again")
			fort.garrison = -1
			# Remembered looks: an upgrade or a siege out of sight shows nothing.
			var castle_item := ELFirstScenario.castle_object(state, player)
			var level := int(fort.fort_level)
			var stage := int(castle_item.get("castle_stage", 0))
			castle_item.castle_stage = stage
			ELFog._remember_looks(state, [player])
			seen.fill(0)
			state.fog.visible = seen
			fort.fort_level = level + 1
			castle_item.castle_stage = stage + 1
			check(int(ELFog.look(state, player, fort).fort_level) == level and int(ELFog.look(state, player, castle_item).castle_stage) == stage,
				"#390: out of sight, the fort and castle keep the look last seen")
			ELFog._remember_looks(state, [player])
			check(int(ELFog.look(state, player, fort).fort_level) == level, "#390: nothing is learnt while they stay out of sight")
			var scene: ELAdventureScene = view.world
			check(scene != null and int(scene._known_look(fort).fort_level) == level, "#390: the map draws the remembered fort")
			seen.fill(mask)
			state.fog.visible = seen
			check(int(ELFog.look(state, player, fort).fort_level) == level + 1 and int(ELFog.look(state, player, castle_item).castle_stage) == stage + 1,
				"#390: back in sight, they show as they are")
			fort.fort_level = level
			castle_item.castle_stage = stage
	view.queue_free()
	await process_frame
	settings.remove_meta("first_tutorial")
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
