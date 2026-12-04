extends SceneTree
## Player report #404 (first game): on the GlobalSpells screen, holding the
## right button on a castle of the castle column shows that castle's info, as
## the original does: the map's castle tooltip (T_CASTLE_TT_1 title with the
## race, the castle's picture, T_CASTLE_TT_2 with the owner, energy, maximum
## energy and ether income). It hides when the button is released, when the
## pointer leaves the castle and when the target prompt opens.
## Set ISSUE_404_OUT to a folder to save captures (run windowed for them).
##
##   godot --path game --script ../tools/issue_404_check.gd
var fails := 0
var out := OS.get_environment("ISSUE_404_OUT")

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

## A real right press (or release) at a point of the sheet; without a window
## the GUI gets no pointer events, so the sheet's handlers get the point.
func right(spells: ELGlobalSpellsView, local: Vector2, pressed: bool) -> void:
	if DisplayServer.get_name() == "headless":
		if pressed: spells.sheet.right_call.call(local)
		else: spells.sheet.right_release_call.call(local)
		await frames(2)
		return
	var at: Vector2 = spells.sheet.get_global_transform_with_canvas() * local
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
	event.position = at
	event.global_position = at
	root.push_input(event, true)
	await frames(2)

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
	check(spells.castle_tip.visible, "a right press on another player's castle shows its info")
	var title: Label = spells.castle_tip.get_child(0).get_child(0)
	var picture: TextureRect = spells.castle_tip.get_child(0).get_child(1).get_child(0)
	var body: Label = spells.castle_tip.get_child(0).get_child(1).get_child(1)
	var color := str(state.players.get(id, {}).get("color", ""))
	var race := profile.text("T_RACE_NAME_%d" % int(ELAdventureHud.RACES.get(color, 1)))
	check(title.text == profile.text("T_CASTLE_TT_1").replace("%s", race), "the title is the castle's race name: " + title.text)
	var expected := profile.text("T_CASTLE_TT_2") % [ELFirstScenario.player_name(state, id), int(record.get("health", 0)), int(record.get("max", 0)), int(castle.node.get("attrs", {}).get("mana_income", 6))]
	check(body.text == expected, "owner, energy, maximum energy and ether income: " + body.text.replace("\n", " | "))
	check(picture.texture != null and picture.custom_minimum_size == Vector2(70, 50), "the castle's picture is beside them")
	check(spells._tooltip(cell.get_center()).is_empty(), "the hover tooltip stays away while it shows")
	var tip := Rect2(spells.castle_tip.position, spells.castle_tip.size)
	# Down and right of the pointer, as the map's tooltip, unless the screen
	# ends there (a narrow headless viewport).
	var bounds := spells._bounds(ELGlobalSpellsView.ORIGIN)
	if bounds.encloses(Rect2(cell.get_center() + Vector2(18, 18), tip.size)):
		check(tip.position == cell.get_center() + Vector2(18, 18), "it opens down and right of the pointer")
	else:
		check(tip.position.x + tip.size.x <= cell.get_center().x - 12 or tip.position.x >= cell.get_center().x, "it opens beside the pointer at the screen's edge")
	check(spells._bounds(ELGlobalSpellsView.ORIGIN).encloses(tip), "it stays on the screen")
	await shot("castle-info")
	await right(spells, cell.get_center(), false)
	check(not spells.castle_tip.visible, "releasing the button hides it")
	# The local player's own castle has the same info.
	var own := Rect2(rows[0].at, ELGlobalSpellsView.CELL)
	await right(spells, own.get_center(), true)
	check(spells.castle_tip.visible and body.text.begins_with(profile.text("T_CASTLE_TT_2").split("%s")[0]), "the own castle shows its info too")
	spells._hover(own.get_center() + Vector2(0, 60))
	check(not spells.castle_tip.visible, "leaving the castle hides it")
	await right(spells, own.get_center(), false)
	# Fog does not hide what the column shows.
	var fogged := state.explored.duplicate()
	state.explored.fill(0)
	check(spells.castle_info(enemy).text == expected, "the info is whole for a castle out of sight")
	state.explored = fogged
	# Elsewhere on the sheet nothing opens.
	await right(spells, Vector2(5, 5), true)
	check(not spells.castle_tip.visible, "a right press off the castles shows nothing")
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
	check(spells.prompt.visible and not spells.castle_tip.visible, "the target prompt hides it")
	await right(spells, cell.get_center(), false)
	print("issue 404 check: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
