extends SceneTree
## Player reports #396 (both games) and #398 (the first game).
##
## #396: worker bees and queen bees that sting the enemy hero died at the
## impact of the combat's last blow, still standing at the hero. Both
## originals settle the melee's destroy flags only once every figure is home:
## the bees walk back to their slots and die there.
##
## #398: the enchantment strip of the first game read the rules' list rather
## than the shown board, so every mark the combat's blows leave on the hero (a
## snake's venom) appeared with the first blow. It now fills blow by blow, as
## the second game's always did.
##
## The rules are unchanged: the same damage, marks and deaths result.
##
##   godot --headless --path game --script ../tools/issues_396_398_check.gd
##
## Needs the original games' files (user://profiles.json). Nothing is saved.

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
		await _bees(edition)
		await _venom(edition)
	print("ISSUES 396/398: %d failure(s)" % fails)
	quit(fails)

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _creature(view: Node, side: int, card: String, power: int, toughness: int) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 40)
	duel.cast_free(side, card, [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [power, toughness]
		c.sick = false
		c.resting = false
		duel._refresh_stats(c)
		await _idle(view)
		return id
	return -1

## A duel view in its attack phase with an empty field.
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
		duel.heroes[side].enchantments.clear()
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

## Declares `ids` as attackers and passes the defence without blocks.
func _attack(view: Node, ids: Array[int]) -> bool:
	var duel: ELDuel = view.duel
	for id: int in ids:
		if not duel.toggle_attack(id): return false
	duel.end_phase()
	await _idle(view)
	duel.end_phase()
	return true

## #396: two worker bees sting the hero. Each dies only once it is home.
func _bees(edition: String) -> void:
	var label := "%s screen: stinging bees" % edition
	var view: Node = await _open(edition)
	if view == null: return
	if not view.profile.table("CombatCreatures").has("BEWK"):
		print("SKIP: %s lacks the worker bee" % edition)
		await _close(view)
		return
	var duel: ELDuel = view.duel
	var a := duel.attacker
	var bees: Array[int] = []
	for i in 2: bees.append(await _creature(view, a, "BEWK", 1, 1))
	if bees.has(-1) or not await _attack(view, bees):
		check(false, "%s: the attack is declared (%s)" % [label, duel.error])
		await _close(view)
		return
	check(bees.all(func(id: int) -> bool: return not duel.creatures.has(id)), label + ": the rules destroy both bees")
	var left_home := {}
	var dying_away := {}
	var died := {}
	for frame in 3000:
		view.ai_clock = -1000.0
		await process_frame
		for id: int in bees:
			if died.has(id): continue
			var model: Variant = view.models.get(id)
			var gone: bool = model == null or not is_instance_valid(model)
			if not gone and view.melee.away(id): left_home[id] = true
			if gone or bool(model.get_meta("dying", false)):
				died[id] = frame
				dying_away[id] = not gone and view.melee.away(id)
		if died.size() == bees.size() and not view.melee.busy(): break
	for id: int in bees:
		check(left_home.has(id), "%s: bee %d flies out" % [label, id])
		check(died.has(id), "%s: bee %d dies on screen" % [label, id])
		check(not bool(dying_away.get(id, true)), "%s: bee %d is home when it dies" % [label, id])
	await _close(view)

## #398: three snakes envenom the hero; its strip gains one mark a blow.
func _venom(edition: String) -> void:
	var label := "%s screen: venom marks on the hero" % edition
	var view: Node = await _open(edition)
	if view == null: return
	if not view.profile.table("CombatCreatures").has("TRSN"):
		print("SKIP: %s lacks the tree snake" % edition)
		await _close(view)
		return
	var duel: ELDuel = view.duel
	var a := duel.attacker
	var snakes: Array[int] = []
	for i in 3: snakes.append(await _creature(view, a, "TRSN", 1, 5))
	if snakes.has(-1) or not await _attack(view, snakes):
		check(false, "%s: the attack is declared (%s)" % [label, duel.error])
		await _close(view)
		return
	var defender := 1 - a
	var marks: int = view._listed(duel.heroes[defender].enchantments).size()
	check(marks == 3, "%s: the rules leave three listed marks (%d)" % [label, marks])
	# [blows shown, marks on the strip] each time the strip changes.
	var seen: Array = []
	var last := -1
	for frame in 3000:
		view.ai_clock = -1000.0
		await process_frame
		var shown: int = view._strip_enchantments(defender).size()
		if shown != last:
			seen.append([int(view.melee._next_blow), shown])
			last = shown
		if frame > 30 and not view.melee.busy() and not view._shown_held(): break
	print("%s: strip changes [blows shown, marks] %s" % [label, str(seen)])
	var stepwise := seen.size() >= 4
	for i in range(1, seen.size()):
		if int(seen[i][1]) != int(seen[i - 1][1]) + 1 or int(seen[i][0]) != int(seen[i][1]): stepwise = false
	check(stepwise, label + ": one mark joins with each blow")
	check(last == marks, "%s: all %d marks are shown at the end (%d)" % [label, marks, last])
	await _close(view)
