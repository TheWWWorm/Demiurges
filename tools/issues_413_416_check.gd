extends SceneTree
## Player reports #413-#416 (first game, the strategic map):
## - #413: in a fort battle the fort's hero stands in the gates. The gates are
##   the authored battlefield's first side; the local player keeps the left
##   seat, so the field turns when the fort's hero is the opponent, and not
##   when it is the player's.
## - #414: beating a hero that carried artifacts names them in the victory box
##   (the game's own loot caption) with their pictures under the text.
## - #415: picking a hero or a shop in the Remote Use prompt moves the map's
##   camera to it, as in the original; a castle pick does not.
## - #416: upgradable buildings (mines, forts, portals, laboratories) carry
##   one to three yellow dashes for their tier: in the panel's building list,
##   on the map tooltip's picture and in the Remote Use prompt.
## Set ISSUES_413_416_OUT to a folder to save captures (run windowed for them).
##
##   godot --path game --script ../tools/issues_413_416_check.gd
##
## Needs the first game's files (user://profiles.json). May overwrite saves.
var fails := 0
var out := OS.get_environment("ISSUES_413_416_OUT")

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
	root.get_texture().get_image().save_png(out + "/issues413-416-%s.png" % name)

func _row(view: Node, file: String) -> Dictionary:
	var campaign := ELCampaign.new()
	for side: String in ["Good", "Evil"]:
		if not campaign.load_campaign(view.profiles.el1, side): continue
		for scenario: Dictionary in campaign.scenarios:
			if str(scenario.get("file_name", "")).to_lower() == file:
				var row := scenario.duplicate()
				row.campaign = side
				return row
	return {}

func _open(file: String) -> Node:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	await frames(5)
	if not view.profiles.has("el1"): return view
	view.settings.values.show_tutorial = false
	view.settings.values.first_battle_start_still = true
	ELFirstTutorial.for_settings(view.settings).persist = false
	await view._begin_campaign("el1", _row(view, file), 1)
	await frames(30)
	var map: ELAdventureView = view.campaign_view
	if map != null and map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	return view

## Explores the tiles around `item` for the local player.
func _see(state: ELAdventureSession, item: Dictionary, radius := 0) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var index := ELFog._index(state, Vector2i(int(item.x) + dx, int(item.y) + dy))
			if index >= 0 and index < state.explored.size(): state.explored[index] |= ELFog.bit(state.current_player)

func _hero_of(state: ELAdventureSession, player: int, skip := -1) -> Dictionary:
	for item: Dictionary in state.objects.values():
		if item.get("type") == "hero" and item.get("alive", false) and int(item.get("owner", -1)) == player and int(item.uid) != skip and not item.get("fortified", false): return item
	return {}

func _run() -> void:
	var view: Node = await _open("mission21")
	if not view.profiles.has("el1"):
		print("SKIP: no first-game files configured")
		quit(0)
		return
	var map: ELAdventureView = view.campaign_view
	check(map != null and map.state != null, "the chapter opens")
	if map == null:
		quit(1)
		return
	await _remote_use(map)
	await _marks(map)
	await _loot(view, map)
	await _fort(view, map)
	print("ISSUES 413-416 CHECK: %d failure(s)" % fails)
	quit(0 if fails == 0 else 1)

# --- #415 and the prompt's dashes ---------------------------------------------

func _press(map_view: ELAdventureView, spells: ELGlobalSpellsView, list: int, id: int) -> void:
	var index: int = spells._targets[list].find(id)
	spells.prompt_scrolls[list] = clampi(index, 0, maxi(0, spells._targets[list].size() - ELGlobalSpellsView.VISIBLE))
	spells._refresh_prompt()
	spells.prompt.press_call.call(spells.prompt_cell(list, index - spells.prompt_scrolls[list]).get_center())
	await frames(3)
	# The camera glides there.
	for wait in 600:
		if not map_view.scroll_gliding: break
		await process_frame

func _near(map: ELAdventureView, item: Dictionary) -> bool:
	var goal := ELAdventureScene.world_position(item.x, item.y)
	return Vector2(map.target.x, map.target.z).distance_to(Vector2(goal.x, goal.z)) < 0.01

func _remote_use(map: ELAdventureView) -> void:
	var state := map.state
	var player := state.current_player
	var shops: Array[int] = []
	var known: Array[int] = []
	for id: int in state.objects:
		var item := state.object(id)
		if item.get("alive", false) and item.get("type") in ["el1_spell_shop", "rune_shop"]:
			shops.append(id)
			if ELFog.seen(state, player, item) or ELFog.explored(state, player, Vector2i(item.x, item.y)): known.append(id)
	# Shops the player has explored come first (the map around them is drawn).
	shops.sort_custom(func(a: int, b: int) -> bool: return known.has(a) and not known.has(b))
	print("#415: %d of %d shops explored at the start" % [known.size(), shops.size()])
	for id: int in shops: _see(state, state.object(id), 8)
	check(shops.size() >= 2, "#415: the map has shops (%d)" % shops.size())
	if shops.size() < 2: return
	# Tiers for the dashes: the first shop fully upgraded, the second as built.
	state.object(shops[0]).level = 2
	state.object(shops[1]).level = 0
	var heroes: Array[int] = []
	for item: Dictionary in state.objects.values():
		if item.get("type") == "hero" and item.get("alive", false) and int(item.owner) == player and not ELGlobalSpells.held(item): heroes.append(int(item.uid))
	if heroes.size() < 2: heroes.append(ELGlobalSpells.summon(state, player, 1))
	ELGlobalSpells.data(state, player).production = {"code": ELGlobalSpells.REMOTE_USE, "cost": 30, "spent": 30, "state": 2}
	var before := map.target
	map.open_global_spells(true)
	await frames(3)
	var spells: ELGlobalSpellsView = map.global_spells
	check(spells != null and spells.prompt.visible, "#415: Remote Use asks for its targets")
	if spells == null: return
	check(map.target == before, "#415: opening the prompt leaves the camera where it was")
	var hero_list: int = spells._params.find("Hero")
	var shop_list: int = spells._params.find("Shop")
	var far_hero := -1
	for id: int in spells._targets[hero_list]:
		if not _near(map, state.object(id)): far_hero = id
	if far_hero >= 0:
		await _press(map, spells, hero_list, far_hero)
		check(_near(map, state.object(far_hero)), "#415: picking a hero moves the camera to that hero")
		await shot("415-hero")
	for id: int in [shops[0], shops[1]]:
		if not spells._targets[shop_list].has(id): continue
		await _press(map, spells, shop_list, id)
		check(_near(map, state.object(id)), "#415: picking a shop moves the camera to that shop")
		await shot("415-416-shop-%d" % id)
	check(ELUpgradeMarks.count(state.map.profile, state.object(shops[0])) == 3 and ELUpgradeMarks.count(state.map.profile, state.object(shops[1])) == 1, "#416: a shop's dashes follow its tier (3 when fully upgraded, 1 as built)")
	spells.prompt.hide()
	map._close_global_spells()
	await frames(3)

# --- #416 on the list and the tooltip ----------------------------------------

func _marks(map: ELAdventureView) -> void:
	var state := map.state
	var profile := state.map.profile
	var player := state.current_player
	var lab := {}
	var mine := {}
	var node := {}
	var fort := {}
	for item: Dictionary in state.objects.values():
		if not item.get("alive", false): continue
		if item.get("type") == "el1_spell_shop" and lab.is_empty(): lab = item
		if item.get("group") == "mines" and mine.is_empty() and ELUpgradeMarks._mine_levels(profile, str(item.name)): mine = item
		if item.get("group") == "mana_nodes" and node.is_empty(): node = item
		if item.get("type") == "fort" and fort.is_empty(): fort = item
	check(not lab.is_empty(), "#416: the map has a laboratory")
	if lab.is_empty(): return
	if not mine.is_empty():
		mine.level = 1
		check(ELUpgradeMarks.count(profile, mine) == 2, "#416: a mine upgraded once has two dashes")
	if not node.is_empty(): check(ELUpgradeMarks.count(profile, node) == 0, "#416: a mana node has none")
	var flat: Array[String] = []
	for row: Dictionary in profile.table("ResourceMine").values():
		if int(row.get("Level", 0)) == 0 and not ELUpgradeMarks._mine_levels(profile, str(row.get("Name", ""))): flat.append(profile.text(str(row.get("ELKName", row.get("Name", "")))))
	print("#416: mines without upgrades (no dashes): %s" % [flat])
	if not fort.is_empty():
		fort.fort_level = 2
		check(ELUpgradeMarks.count(profile, fort) == 3, "#416: a fully upgraded fort has three dashes")
	check(ELUpgradeMarks.count(profile, _hero_of(state, player)) == 0, "#416: a hero has none")
	# The panel's laboratory list.
	lab.owner = player
	lab.level = 1
	_see(state, lab)
	map.hud.set_mode("buildings")
	map.hud.building_kind = 3
	map._refresh_hero_info()
	await frames(3)
	var slot: ELAdventureHud.PortraitSlot = null
	for each: ELAdventureHud.PortraitSlot in map.hud.slots:
		if each.hero == int(lab.uid): slot = each
	check(slot != null and slot.marks == 2, "#416: the building list shows the laboratory's two dashes")
	lab.level = 2
	map._refresh_hero_info()
	await frames(2)
	check(slot != null and slot.marks == 3, "#416: the list follows an upgrade")
	map._focus_object(int(lab.uid), true)
	var content := map.hud.describe(lab, map._art.resolve(lab).get("row", {}))
	check(int(content.get("marks", 0)) == 3, "#416: the laboratory's tooltip carries its dashes")
	# The map's one tooltip (#432) draws the content it is given.
	var panel := map.first_tips.panel
	panel.set_content(-1, ELCombatTooltip.map_content(content))
	panel.show()
	await shot("416-list-tooltip")
	var overlay: ELUpgradeMarks.Overlay = panel._marks
	check(overlay.dashes == 3, "#416: the tooltip picture draws them")
	var hero := _hero_of(state, player)
	panel.set_content(-1, ELCombatTooltip.map_content(map.hud.describe(hero, map._art.resolve(hero).get("row", {}))))
	check(overlay.dashes == 0, "#416: a hero's tooltip after it shows none")
	panel.hide()
	map.hud.set_mode("heroes")
	map._refresh_hero_info()
	await frames(2)

# --- #414 --------------------------------------------------------------------

func _loot(view: Node, map: ELAdventureView) -> void:
	var state := map.state
	var director := map.director
	var player := state.current_player
	var hero := _hero_of(state, player)
	var enemy := {}
	for other: int in state.players:
		if other != player and other >= 1:
			var found := _hero_of(state, other)
			if found.is_empty(): found = state.object(ELGlobalSpells.summon(state, other, 1))
			if not found.is_empty():
				enemy = found
				break
	check(not hero.is_empty() and not enemy.is_empty(), "#414: a hero and an enemy hero")
	if hero.is_empty() or enemy.is_empty(): return
	var names: Array[String] = []
	for name: String in state.map.profile.table("Artefacts").keys():
		if ELDuel.artifact_entry(state.map.profile, {"name": name}).is_empty(): continue
		names.append(name)
		if names.size() == 3: break
	enemy.artifacts = []
	for name: String in names: enemy.artifacts.append({"name": name})
	var shown: Array = []
	director.presentation.connect(func(data: Dictionary): if data.get("kind") == "building_message": shown.append(data))
	var encounter := ELAdventureEncounter.new()
	check(encounter.prepare(state, int(hero.uid), int(enemy.uid)), "#414: the battle prepares " + encounter.error)
	encounter.battle = null
	encounter.auto = true
	encounter.scripted_winner = int(hero.uid)
	director.encounter = encounter
	check(director.finish_encounter(), "#414: the battle finishes " + director.error)
	var message: Dictionary = shown[-1] if not shown.is_empty() else {}
	var titles: Array = names.map(func(name: String) -> String: return ELMapPickups.artifact_title(state.map.profile, name))
	check(titles.all(func(title: String) -> bool: return str(message.get("text", "")).contains(title)), "#414: the victory box names every artifact taken (%s)" % str(message.get("text", "")).replace("\n", " | "))
	check(str(message.get("text", "")).contains(state.map.profile.text("T_MB_LOOT_HERO_2").strip_edges()), "#414: under the game's loot caption")
	check(message.get("artifacts", []) == names, "#414: the box carries their pictures")
	check(hero.get("artifacts", []).size() >= names.size(), "#414: the winner holds them")
	var extras := ELBuildingMessageView.first_extras(state, map.hud, message)
	check(extras.get("items", []).size() == names.size(), "#414: one picture per artifact")
	await frames(10)
	await shot("414-loot")
	# A hero without artifacts: the experience line alone.
	var bare := state.object(ELGlobalSpells.summon(state, int(enemy.owner), 1))
	if not bare.is_empty():
		shown.clear()
		var again := ELAdventureEncounter.new()
		again.prepare(state, int(hero.uid), int(bare.uid))
		again.battle = null
		again.auto = true
		again.scripted_winner = int(hero.uid)
		director.encounter = again
		director.finish_encounter()
		check(not shown.is_empty() and not shown[-1].has("artifacts"), "#414: no artifact lines after a hero without any")

# --- #413 --------------------------------------------------------------------

func _fort(view: Node, map: ELAdventureView) -> void:
	var state := map.state
	var player := state.current_player
	var fort := {}
	var hero := _hero_of(state, player)
	var enemy := {}
	# A hostile garrison already in a fort first, then an empty fort.
	for item: Dictionary in state.objects.values():
		if item.get("type") != "fort" or not item.get("alive", false): continue
		var garrison := state.object(int(item.get("garrison", -1)))
		if not garrison.is_empty() and garrison.get("alive", false) and state.hostile(hero, garrison): enemy = garrison
		elif int(item.get("garrison", -1)) < 0 and fort.is_empty(): fort = item
	if enemy.is_empty():
		for other: int in state.players:
			if other != player and other >= 1:
				enemy = state.object(ELGlobalSpells.summon(state, other, 1))
				if not enemy.is_empty(): break
	if hero.is_empty() or enemy.is_empty():
		check(false, "#413: a hero and an enemy hero")
		return
	# A garrison where the map has an empty fort; otherwise the enemy holds a
	# fortification spell, which fights on the same fort arena.
	var source := "a fort it holds (%s)" % enemy.get("name", "")
	if ELForts.garrison_of(state, enemy).is_empty():
		if not fort.is_empty():
			ELForts.occupy(state, enemy, fort)
			source = "an empty fort it entered"
		else:
			enemy.spell_fort = 1
			source = "a fortification spell"
	print("#413: the enemy fights from %s" % source)
	var encounter := ELAdventureEncounter.new()
	check(encounter.prepare(state, int(hero.uid), int(enemy.uid)), "#413: the assault prepares " + encounter.error)
	check(str(encounter.battle.setup.get("arena", "")) == "Fort.001", "#413: it is fought on the fort arena")
	check(encounter.player_side() == 0 and encounter.arena_reversed(), "#413: the player keeps the left seat and the field turns (the garrison in the gates)")
	var spare := ELAdventureEncounter.new()
	spare.prepare(state, int(enemy.uid), int(hero.uid))
	check(not spare.arena_reversed(), "#413: with the garrison seated first the field stays as authored")
	# Fortification spell holder.
	var other_hero := _hero_of(state, player, int(hero.uid))
	var plain := ELAdventureEncounter.new()
	if not other_hero.is_empty():
		var outside := state.object(ELGlobalSpells.summon(state, int(enemy.owner), 1))
		if not outside.is_empty():
			plain.prepare(state, int(other_hero.uid), int(outside.uid))
			check(not plain.arena_reversed(), "#413: an open-field battle is not turned")
	# The battle on screen: the garrison in the gates.
	map.director.encounter = encounter
	view._begin_encounter(int(hero.uid), int(enemy.uid))
	await frames(90)
	check(view.arena != null and not view.arena.basis.is_equal_approx(Basis.IDENTITY), "#413: the battle view turned the fort arena")
	await shot("413-fort-battle")
