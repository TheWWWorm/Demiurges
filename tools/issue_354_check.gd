extends SceneTree
## Player report #354 (second game; the presentation is shared by both).
##
## Pale Revival no longer kills a creature with its own regeneration in the
## Colourless Plane (#298), but the regeneration that saves it showed the
## effect of a creature surviving a lethal combat blow. Both originals show a
## regeneration by the damage that brought it on: a combat blow's with
## RegenEffect, any other damage's (spells, abilities, destruction, Pale
## Revival) with the Regeneration effect. The rules' "regenerate" event now
## names the effect and the screen plays it; the outcome, the ether paid and
## the random sequence are unchanged.
##
##   godot --headless --path game --script ../tools/issue_354_check.gd
##
## Needs the original games' files (user://profiles.json). Nothing is saved.
const Fixtures := preload("res://../tools/duel_fixtures.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no original game files configured (user://profiles.json)")
		quit(0)
		return
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		if not paths.has(edition) or not profile.mount(edition, str(paths[edition])):
			print("SKIP: %s files are not available" % edition)
			continue
		_rules(profile)
		await _blow_screen(edition)
		if edition == "el2": await _revival_screen()
	print("ISSUE 354: %d failure(s)" % fails)
	quit(fails)

func _regenerations(events: Array[Dictionary], id: int) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.kind == "regenerate" and int(e.target) == id)

# --- The rules name the effect ---------------------------------------------------

func _rules(profile: ELProfile) -> void:
	var game := profile.id
	var heroes := [{"health": 20, "mana": 5, "maximum": 20}, {"health": 20, "mana": 5, "maximum": 20}]
	# A lethal combat blow on a blocker with Regen(1).
	var duel := Fixtures.build(profile, {"rng": 7, "heroes": heroes, "creatures": [
		{"card": "GROG", "owner": 0, "power": 9, "toughness": 9, "flags": []},
		{"card": "GROG", "owner": 1, "power": 0, "toughness": 2, "flags": ["Regen(1)"]}]})
	if duel == null:
		check(false, game + " rules: the position restores")
		return
	var events: Array[Dictionary] = []
	duel.event.connect(func(data: Dictionary) -> void: events.append(data))
	var ok := duel.toggle_attack(2) and duel.end_phase() and duel.assign_block(3, 2) and duel.end_phase()
	check(ok, "%s rules: the blocked attack is played (%s)" % [game, duel.error])
	var saved := _regenerations(events, 3)
	check(duel.creatures.has(3) and saved.size() == 1, "%s rules: the blocker regenerates from the blow" % game)
	if saved.size() == 1: check(String(saved[0].get("effect", "")) == "RegenEffect", "%s rules: a combat blow's regeneration is RegenEffect (%s)" % [game, str(saved[0].get("effect"))])
	# Lethal non-combat damage on the same creature.
	duel = Fixtures.build(profile, {"rng": 7, "heroes": heroes, "creatures": [
		{"card": "GROG", "owner": 1, "power": 0, "toughness": 2, "flags": ["Regen(1)"]}]})
	events.clear()
	duel.event.connect(func(data: Dictionary) -> void: events.append(data))
	duel._damage(2, 5)
	saved = _regenerations(events, 2)
	check(duel.creatures.has(2) and saved.size() == 1 and int(duel.heroes[1].mana) == 4, "%s rules: lethal spell damage is regenerated for 1 ether" % game)
	if saved.size() == 1: check(String(saved[0].get("effect", "")) == "Regeneration", "%s rules: spell damage's regeneration is the Regeneration effect (%s)" % [game, str(saved[0].get("effect"))])

# --- On screen -----------------------------------------------------------------

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _creature(view: Node, side: int, card: String, power: int, toughness: int, flags: Variant = null) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 40)
	duel.cast_free(side, card, [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [power, toughness]
		if flags is Array: c.flags = (flags as Array).duplicate()
		c.sick = false
		c.resting = false
		duel._refresh_stats(c)
		await _idle(view)
		return id
	return -1

func _open(edition: String) -> Node:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await process_frame
		return null
	view._start(edition)
	await _idle(view)
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 40
		duel.heroes[side].spec = "NONE"
	await _idle(view)
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
		await _idle(view)
	return view

func _close(view: Node) -> void:
	view.queue_free()
	await process_frame
	await process_frame

## Records the regeneration effects requested at `id`'s figure.
func _watch(view: Node, id: int) -> Array:
	var seen := []
	var model: Node3D = view.models[id]
	view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
		if effect in ["RegenEffect", "Regeneration"] and (bindings.get("Target", []) as Array).has(model): seen.append(effect))
	return seen

func _play(view: Node, seen: Array) -> void:
	for frame in 2400:
		view.ai_clock = -1000.0
		await process_frame
		if not seen.is_empty() and frame > 240 and not view.melee.busy() and not view._cast_busy(): break

## A lethal blow on a regenerating blocker still shows RegenEffect.
func _blow_screen(edition: String) -> void:
	var label := "%s screen: a regenerating blocker survives a lethal blow" % edition
	var view: Node = await _open(edition)
	if view == null: return
	var duel: ELDuel = view.duel
	var a := duel.attacker
	if not view.profile.table("CombatCreatures").has("GROG"):
		print("SKIP: %s lacks the goblin" % edition)
		await _close(view)
		return
	var attacking := await _creature(view, a, "GROG", 9, 9, [])
	var blocker := await _creature(view, 1 - a, "GROG", 0, 2, ["Regen(1)"])
	if attacking < 2 or blocker < 2 or not duel.toggle_attack(attacking):
		check(false, "%s: the attack is declared (%s)" % [label, duel.error])
		await _close(view)
		return
	duel.end_phase()
	await _idle(view)
	if not duel.assign_block(blocker, attacking):
		check(false, "%s: the block is declared (%s)" % [label, duel.error])
		await _close(view)
		return
	await _idle(view)
	var seen := _watch(view, blocker)
	duel.end_phase()
	await _play(view, seen)
	check(duel.creatures.has(blocker), label + ": the blocker regenerates")
	check(seen == ["RegenEffect"], label + ": RegenEffect is shown (%s)" % str(seen))
	await _close(view)

## #354: Pale Revival on a treant in the Colourless Plane: its own
## regeneration saves it, shown with the Regeneration effect.
func _revival_screen() -> void:
	var label := "el2 screen: Pale Revival on a treant in the Colourless Plane"
	var view: Node = await _open("el2")
	if view == null: return
	var duel: ELDuel = view.duel
	var a := duel.attacker
	var treant := await _creature(view, 1 - a, "TANT", 4, 4)
	if treant < 2 or not duel.plane_change(treant, true):
		check(false, label + ": the treant enters the plane")
		await _close(view)
		return
	await _idle(view)
	duel.heroes[1 - a].grave = ["GBAT"]
	duel.heroes[1 - a].mana = 10
	duel._give_card(a, "ORFT")
	var seen := _watch(view, treant)
	var ok := duel.cast(duel.heroes[a].hand.find("ORFT"), treant, ELDuel.GRAVE_SIDE * (1 - a))
	check(ok, "%s: the revival is cast (%s)" % [label, duel.error])
	await _play(view, seen)
	check(duel.creatures.has(treant), label + ": the treant regenerates")
	check(seen == ["Regeneration"], label + ": the Regeneration effect is shown, not RegenEffect (%s)" % str(seen))
	await _close(view)
