extends SceneTree
## Checks of player reports against battles in both games:
## #487 the hand stays playable while the X choice of a creature's ability is
##      open; picking a card leaves the choice.
## #495 a battle that Channel Warp opened below zero channels saves and loads.
## #504 an artifact made from a spell that removes an enchantment lets the
##      player pick the enchantment, and puzzle 32 is solved through the screen.
##
##   godot --headless --path game --script ../tools/issues_487_504_check.gd
##
## Needs the original games' files (user://profiles.json); a game without them
## is skipped. With --shot=folder it saves pictures (needs a window).

var failures := 0
var view: Node
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="): shots = arg.trim_prefix("--shot=")
	_run.call_deferred()

func _run() -> void:
	ELPuzzles.remember = false
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1440, 900)
	view.settings.values.hide_cast = true
	for edition: String in ["el1", "el2"]:
		if not view.profiles.has(edition):
			print("SKIP: no %s files" % edition)
			continue
		await _open_choice(edition)
		_warp(edition)
	if view.profiles.has("el2"): await _puzzle()
	print("ISSUES 487, 495, 504: %d failure(s)" % failures)
	quit(int(failures > 0))

func _wait(frames: int) -> void:
	for i in frames: await process_frame

func _picture(name: String) -> void:
	if shots.is_empty(): return
	await _wait(40)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))

func _click(control: Control) -> void:
	var at: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	await _wait(2)

func _hand_button(card: String) -> TextureButton:
	for child in view.hand.get_children():
		if child.get_meta("card", "") == card and not child.is_queued_for_deletion(): return child
	return null

func _open_choice(edition: String) -> void:
	var profile: ELProfile = view.profiles[edition]
	var players := []
	for level in [3, 5]: players.append({"faction": "Red", "level": level, "map_level": level, "cards": ELCatalog.available_cards(profile, "Red").slice(0, 8)})
	view.demo = true
	view._start(edition, {"arena": ELDuelMatch.arenas(profile)[0], "adventure": true, "first_side": 0, "players": players})
	view.demo = false
	await _wait(10)
	var duel: ELDuel = view.duel
	if duel == null or not view._human_turn():
		check(false, edition + ": the player's turn starts")
		return
	var side := duel.active_side()
	var hero: Dictionary = duel.heroes[side]
	var known := duel.creatures.keys()
	duel._summon(side, "WLLV")
	var wall: int = duel.creatures.keys().filter(func(id: int) -> bool: return not known.has(id))[0]
	duel.creatures[wall].sick = false
	# A targeted and an untargeted card.
	var aimed := ""
	var plain := ""
	for card: String in ELCatalog.available_cards(profile, "Red"):
		if duel.variable_power(card) or duel.cost(card) > 6: continue
		if aimed.is_empty() and str(ELCatalog.rule(profile, card).get("effect")) == "damage" and duel.target_kind(card) in ["any", "creature"]: aimed = card
		if plain.is_empty() and duel.is_summon(card): plain = card
	hero.mana = 9
	for card: String in [aimed, plain]: duel._give_card(side, card, -1, false)
	view._refresh()
	await _wait(30)
	for card: String in [aimed, plain]:
		hero.mana = 9
		view.selected_creature = wall
		view._refresh()
		await _wait(3)
		var ability: Dictionary = duel.abilities(wall)[0]
		view._select_ability(wall, ability)
		await _wait(5)
		var button := _hand_button(card)
		check(view.power_dialog.visible and button != null and not button.disabled, "%s #487: %s can be picked while the wall's X choice is open" % [edition, card])
		if card == aimed: await _picture(edition + "-487")
		if button == null: continue
		var held: int = hero.hand.count(card)
		view.card_scroll.ensure_control_visible(button)
		await _wait(2)
		await _click(button)
		check(not view.power_dialog.visible and view.pending_power.is_empty(), "%s #487: picking %s closes the choice" % [edition, card])
		if card == aimed: check(view.selection >= 0 and hero.hand[view.selection] == card, "%s #487: the picked spell waits for its target" % edition)
		else: check(hero.hand.count(card) == held - 1, "%s #487: the summon is cast" % edition)
		if view.selection >= 0:
			view.selection = -1
			view._refresh()

func _warp(edition: String) -> void:
	var profile: ELProfile = view.profiles[edition]
	var duel := ELDuel.new()
	duel.start(profile, 5, {})
	duel.heroes[1 - duel.attacker].channels = -1
	var again := ELDuel.new()
	var document := {"format": "etherlords-duel", "version": 1, "state": duel.snapshot()}
	var ok := again.restore(profile, JSON.parse_string(JSON.stringify(document)))
	check(ok and int(again.heroes[1 - duel.attacker].channels) == -1, "%s #495: a hero one channel below zero is saved and loaded %s" % [edition, again.error])

func _puzzle() -> void:
	view._puzzle_mode_ready()
	var entries := ELPuzzles.list("el2")
	var index := -1
	for i in entries.size():
		if entries[i].id == "el2_tactical_v2_unwritten_unpaid_toll": index = i
	view.puzzle_mode.profile = view.profiles.el2
	view._begin_puzzle(index)
	await _wait(20)
	var duel: ELDuel = view.duel
	var seal: Dictionary = duel.abilities(0).filter(func(a: Dictionary) -> bool: return a.key == "artifact:0")[0]
	var thorns: Dictionary = duel.heroes[0].enchantments[0]
	var barrier: Dictionary = duel.heroes[1].enchantments[0]
	check(duel.can_use_ability(0, "artifact:0"), "el2 #504: the seal lights up")
	view._select_ability(0, seal)
	view._target(0)
	check(ELCursors._valid_target(duel, 0, ELCursors.combat_pending(duel, view.selection, view.ability_selection, view.exchange_target)), "el2 #504: the cursor accepts the hero under the toll")
	check(duel.ability_accepts_enchantment(0, "artifact:0", 0, int(thorns.id)), "el2 #504: the seal takes Ether Thorns")
	check(view._removal_allowed(thorns), "el2 #504: Ether Thorns lights up on the strip")
	await _picture("el2-504")
	view._remove_selected_enchantment(0, int(thorns.id))
	check(duel.heroes[0].enchantments.is_empty() and int(duel.heroes[0].artifacts[0].charges) == 0, "el2 #504: the seal removes Ether Thorns")
	view._cast_card(duel.heroes[0].hand.find("CLNP"))
	view._target(1)
	view._remove_selected_enchantment(1, int(barrier.id))
	check(duel.heroes[1].enchantments.is_empty(), "el2 #504: the paid dispel removes the barrier")
	view._cast_card(duel.heroes[0].hand.find("ZAPP"))
	view._target(1)
	check(view.puzzle_mode.run.outcome == "solved", "el2 #504: puzzle 32 is solved (%s)" % view.puzzle_mode.run.outcome)
