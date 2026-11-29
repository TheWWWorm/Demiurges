extends SceneTree
## Player report #374 (first game, Kinets and Vitals, mission 5): the battle
## panel against the AncientTomb's keeper (Keeper of the tomb) showed portrait
## 0 instead of the keeper's own (GreenWarlordGhost, Face 76). The keeper
## stays off the map, hidden, and the portrait was read from its map figure,
## which a hidden actor does not have. Portraits now come from the hero record
## whatever the figure: the battle panels, dialogue speakers, the side column,
## the hero screen and the spell target list. The right-hand side of the
## panel lists Level and Life alone, as in the original, hero or creature.
## Set ISSUE_374_OUT to a folder to save a capture of the panel (run windowed).
##
##   godot --path game --script ../tools/issue_374_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1
func frames(count: int) -> void:
	for i in count: await process_frame
func _initialize() -> void:
	_run.call_deferred()

func _same(texture: Texture2D, index: int, profile: ELProfile, cut: Rect2) -> bool:
	var expected := profile.portrait(index) as AtlasTexture
	var shown := texture as AtlasTexture
	return shown != null and shown.atlas == expected.atlas and shown.region.position == expected.region.position + cut.position

## The portrait row of an actor (none before the record lookup existed).
func _row(map: ELAdventureView, actor: Dictionary) -> Dictionary:
	return map._art.call("portrait_row", actor) if map._art.has_method("portrait_row") else {}

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	await frames(5)
	var row := {}
	var campaign := ELCampaign.new()
	if campaign.load_campaign(view.profiles.el1, "Good"):
		for scenario: Dictionary in campaign.scenarios:
			if str(scenario.get("file_name", "")).to_lower() == "mission24":
				row = scenario.duplicate()
				row.campaign = "Good"
	check(not row.is_empty(), "the Kinets and Vitals' fifth mission (mission24) is listed")
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	await frames(30)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	map.dialogue_panel.hide()
	var state := map.state
	var profile := state.map.profile
	var hud: ELAdventureHud = map.hud
	var keeper := ELGlobalSpells.tomb_guardian(state)
	check(not keeper.is_empty() and keeper.name == "GreenWarlordGhost", "the tomb's keeper is built from GreenWarlordGhost")
	check(not keeper.get("visible", true), "the keeper stays hidden off the map")
	var face := int(profile.table("HeroTemplates").GreenWarlordGhost.Face)
	check(face == 76, "the keeper's template portrait is 76")
	check(int(_row(map, keeper).get("Face", -1)) == face, "the keeper's portrait row is its template's though it is hidden")
	var hero := {}
	for item: Dictionary in state.objects.values():
		if item.get("type") == "hero" and int(item.get("owner", -1)) == 1 and item.get("alive", false):
			hero = item
			break
	hud.show_precombat(int(hero.uid), int(keeper.uid), 1, 1)
	await frames(3)
	var cut := Rect2(ELAdventureHud.PRECOMBAT_PORTRAIT_CUT, Vector2.ZERO)
	check(_same(hud.precombat_portraits[1].texture, face, profile, cut), "the battle panel shows the keeper's own portrait")
	check(_same(hud.precombat_portraits[0].texture, int(map._art.resolve(hero).row.Face), profile, cut), "the visitor keeps its portrait")
	var right: Array = hud.precombat_labels.values[1]
	var left: Array = hud.precombat_labels.values[0]
	check(right[0].visible and right[1].visible and not right[2].visible, "the right-hand side lists Level and Life alone")
	check(right[0].text == "12" and right[1].text == str(state.combat_health(keeper)), "the keeper's level and life")
	check(left[2].visible, "the visitor's side keeps its Sight line")
	var out := OS.get_environment("ISSUE_374_OUT")
	if not out.is_empty():
		await frames(5)
		root.get_texture().get_image().save_png(out + "/issue374-keeper.png")
	hud.hide_precombat()
	# A lair creature is off the map too; its picture still comes from its template.
	var creature := {}
	for item: Dictionary in state.objects.values():
		if item.get("type") == "monster" and item.get("group") == "np_heroes":
			creature = item
			break
	var lair := creature.duplicate()
	lair.visible = false
	lair.node = {}
	var icon := int(ELFirstMonsters.definition(profile, str(lair.name), int(lair.get("monster_difficulty", 0))).get("Icon", -1))
	check(icon >= 0 and int(_row(map, lair).get("Icon", -2)) == icon, "a hidden lair creature keeps its template picture")
	# A hidden speaker keeps its portrait in the dialogue box.
	var speaker := hero.duplicate()
	speaker.visible = false
	check(int(_row(map, speaker).get("Face", -1)) == int(map._art.resolve(hero).row.Face), "a hidden speaker keeps its portrait")
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
