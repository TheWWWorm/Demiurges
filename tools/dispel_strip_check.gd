extends SceneTree
## Mixed enchantment strips in both games. Run with the installed profiles:
## godot --headless --path game --script ../tools/dispel_strip_check.gd

var failures := 0

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for edition in ["el1", "el2"]:
		var view: Node = load("res://scenes/duel.tscn").instantiate()
		view.demo = true
		root.add_child(view)
		await process_frame
		if view.profiles.has(edition): await exercise(view, edition)
		else: print("SKIP: no " + edition + " profile")
		view.queue_free()
		await process_frame
	print("DISPEL STRIP: %d failure(s)" % failures)
	quit(int(failures > 0))

func exercise(view: Node, edition: String) -> void:
	view._start(edition, {"first_side": 0}, null, 212)
	view.demo = false
	var d: ELDuel = view.duel
	var side := d.active_side()
	var hero: Dictionary = d.heroes[side]
	hero.mana = 4
	hero.enchantments.clear()
	var sources := {}
	for card in ["PTRS", "RFPT"]:
		var id := d.next_id
		d._summon(side, card)
		d.creatures[id].sick = false
		d.creatures[id].resting = false
		sources[card] = id
	d._mark(side, "ENVM", 0, 0, {"owner": 1 - side, "fixed": true})
	d._mark(side, "ENVM", 0, 0, {"owner": 1 - side, "price": 5})
	d._mark(side, "ENVM", 0, 0, {"owner": 1 - side, "price": 4})
	var marks: Array = hero.enchantments.duplicate()
	if edition == "el2": d._mark(side, "OST1", 0, 0, {"price": 0})
	for i in 30: await process_frame
	view.selected_creature = side
	view.inspect_graveyard = false
	view._refresh()
	check(view._human_turn(), edition + " human turn")
	for card in ["PTRS", "RFPT"]:
		var key := "dispel" if card == "PTRS" else "disenchant"
		var id: int = sources[card]
		var label: String = edition + " " + card
		for ability: Dictionary in d.abilities(id):
			if ability.key == key: view._select_ability(id, ability)
		view._target(side)
		check(view.ability_selection.get("key") == key, label + " selected")
		check(enabled(view) == [marks[2].id], label + " only the affordable removable copy lights up")
		hero.mana = 5
		view._fill_strip()
		check(enabled(view) == [marks[1].id, marks[2].id], label + " the same buttons update when ether changes")
		hero.mana = 4
		for mark: Dictionary in hero.enchantments.duplicate():
			if mark.id == marks[2].id: continue
			check(not d.use_ability(id, key, side, mark.id) and not d.creatures[id].resting and hero.mana == 4 and d.find_enchantment(mark.id) == side, label + " rejected target leaves resources and mark intact")
		view.ability_selection.clear()
	d._give_card(side, "FLIC")
	view.selection = hero.hand.size() - 1
	hero.mana = d.cost("FLIC") + 4
	view._fill_strip()
	check(enabled(view) == [marks[2].id], edition + " Flicker reserves its casting cost")
	d._give_card(side, "PRFY")
	view.selection = hero.hand.size() - 1
	view._fill_strip()
	check(enabled(view) == [marks[1].id, marks[2].id], edition + " Purify ignores removal price but respects protection")
	view.selection = -1
	hero.mana = 4
	for ability: Dictionary in d.abilities(sources.RFPT):
		if ability.key == "disenchant": view._select_ability(sources.RFPT, ability)
	view._target(side)
	for index in view.rail.strip.buttons.size():
		if view.rail.strip.buttons[index].get_meta("enchantment", -1) == marks[2].id:
			view._strip_pressed(index)
			break
	check(view.ability_selection.is_empty() and hero.mana == 0 and d.find_enchantment(marks[2].id) == -1, edition + " Piercing Gaze removes the chosen copy and pays once")
	check(not d.can_use_ability(sources.PTRS, "dispel"), edition + " no affordable targets remain")

func enabled(view: Node) -> Array:
	var result := []
	for button: TextureButton in view.rail.strip.buttons:
		if button.has_meta("enchantment") and not button.disabled: result.append(button.get_meta("enchantment"))
	result.sort()
	return result
