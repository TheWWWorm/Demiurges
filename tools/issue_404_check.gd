extends SceneTree
## Player report #404 (first game): on the GlobalSpells screen, holding the
## right button on a castle of the castle column shows that castle's info, as
## the original does: the map's castle tooltip (T_CASTLE_TT_1 title with the
## race, the castle's picture, T_CASTLE_TT_2 with the owner, energy, maximum
## energy and ether income), in the map's one tooltip (#432). It hides when
## the button is released, when the pointer leaves the castle and when the
## target prompt opens.
## Set ISSUE_404_OUT to a folder to save captures (run windowed for them).
##
##   godot --path game --script ../tools/issue_404_check.gd
var fails := 0
var out := OS.get_environment("ISSUE_404_OUT")
var tips: ELCombatTooltip

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func shot(name: String) -> void:
	await frames(4)
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	root.get_texture().get_image().save_png(out + "/issue404-%s.png" % name)

## A real pointer move and right press (or release) at a point of the sheet.
func right(spells: ELGlobalSpellsView, local: Vector2, pressed: bool) -> void:
	await motion(spells, local)
	var at: Vector2 = root.get_final_transform() * (spells.sheet.get_global_transform_with_canvas() * local)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	await frames(3)

## The pointer moves to a point of the sheet, the button as it is.
func motion(spells: ELGlobalSpellsView, local: Vector2) -> void:
	var at: Vector2 = root.get_final_transform() * (spells.sheet.get_global_transform_with_canvas() * local)
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 0
	Input.parse_input_event(event)
	await frames(3)

func label_text(index: int) -> String:
	return tips.panel._labels[index].text if index < tips.panel._labels.size() else ""

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	await frames(5)
	if not view.profiles.has("el1"):
		print("SKIP: no first-game files configured")
		quit(0)
		return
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
	map.open_global_spells()
	await frames(3)
	var spells: ELGlobalSpellsView = map.global_spells
	tips = map.first_tips
	check(spells != null, "the GlobalSpells screen opens")
	if spells == null:
		quit(1)
		return
	var rows := spells.castles()
	check(rows.size() >= 2, "the column lists another castle")
	if rows.size() < 2:
		quit(1)
		return
	var enemy: Dictionary = rows[1]
	var id := int(enemy.player)
	var castle := ELFirstScenario.castle_object(state, id)
	var record: Dictionary = state.scenario.castles.get(id, {})
	# The capture shows the original's four lines: no spells on this castle.
	for owner: int in state.players: state.players[owner].get("global_spells", {})["active"] = []
	await shot("screen")
	var cell := Rect2(enemy.at, ELGlobalSpellsView.CELL)
	await right(spells, cell.get_center(), true)
	check(tips.panel.visible, "a right press on another player's castle shows its info")
	var color := str(state.players.get(id, {}).get("color", ""))
	var race := profile.text("T_RACE_NAME_%d" % int(ELAdventureHud.RACES.get(color, 1)))
	check(label_text(0) == profile.text("T_CASTLE_TT_1").replace("%s", race), "the title is the castle's race name: " + label_text(0))
	var expected := profile.text("T_CASTLE_TT_2") % [ELFirstScenario.player_name(state, id), int(record.get("health", 0)), int(record.get("max", 0)), int(castle.node.get("attrs", {}).get("mana_income", 6))]
	check(label_text(1) == expected, "owner, energy, maximum energy and ether income: " + label_text(1).replace("\n", " | "))
	check(tips.panel._picture.visible and tips.panel._picture.texture != null and tips.panel._picture.size == Vector2(70, 50), "the castle's picture is beside them")
	check(Rect2(Vector2.ZERO, tips.get_viewport_rect().size).encloses(Rect2(tips.panel.position, tips.panel.size * tips.panel.scale)), "it stays on the screen")
	await shot("castle-info")
	await right(spells, cell.get_center(), false)
	check(not tips.panel.visible, "releasing the button hides it")
	# The local player's own castle has the same info.
	var own := Rect2(rows[0].at, ELGlobalSpellsView.CELL)
	await right(spells, own.get_center(), true)
	check(tips.panel.visible and label_text(1).begins_with(profile.text("T_CASTLE_TT_2").split("%s")[0]), "the own castle shows its info too")
	await motion(spells, Vector2(5, 5))
	check(not tips.panel.visible, "leaving the castle hides it")
	await right(spells, own.get_center(), false)
	# Fog does not hide what the column shows.
	var fogged := state.explored.duplicate()
	state.explored.fill(0)
	check(spells.castle_info(enemy).text == expected, "the info is whole for a castle out of sight")
	state.explored = fogged
	# Elsewhere on the sheet nothing opens.
	await right(spells, Vector2(5, 5), true)
	check(not tips.panel.visible, "a right press off the castles shows nothing")
	await right(spells, Vector2(5, 5), false)
	# The Ancient Tomb row (when open) has its own building tooltip.
	for item: Dictionary in state.objects.values():
		if item.get("name") == "AncientTomb":
			var tomb_entry := {"player": ELGlobalSpells.TOMB_TARGET, "tomb": item, "at": Vector2.ZERO}
			check(not str(spells.castle_info(tomb_entry).get("title", "")).is_empty(), "the Ancient Tomb row has its own info")
			break
	# The target prompt hides it.
	await right(spells, cell.get_center(), true)
	var data := ELGlobalSpells.data(state, state.current_player)
	data.production = {"code": ELGlobalSpells.REMOTE_USE, "cost": 30, "spent": 30, "state": 2}
	spells.open_prompt()
	await frames(3)
	check(spells.prompt.visible and not tips.panel.visible, "the target prompt hides it")
	await right(spells, cell.get_center(), false)
	print("issue 404 check: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
