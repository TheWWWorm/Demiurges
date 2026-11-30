extends SceneTree
## Player report #385 (both games): a creature that took a lethal blow in
## combat and regenerated walked back to its line. Both originals choose the
## walk home from the damage the figure still has, and a regeneration clears
## it, so the figure runs home; the playback counted the blow's damage only.
## A figure still wounded keeps walking home (first game: a third of its
## toughness lost; second game: an attacker with any wound).
##
##   godot --headless --path game --script ../tools/issue_385_check.gd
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
		if not paths.has(edition):
			print("SKIP: %s files are not available" % edition)
			continue
		# The attacker takes a lethal counter-blow and regenerates: it runs home.
		await _home_move(edition, ["Regen(1)"], 2, true, "a regenerated attacker runs home")
		# Still wounded (four of five toughness lost): it walks home.
		await _home_move(edition, [], 5, false, "a wounded attacker walks home")
		# Lightly wounded (four of thirteen): the first game runs it home after
		# its last blow (under a third of its toughness lost); the second game
		# walks an attacker home with any wound.
		await _home_move(edition, [], 13, edition == "el1", "a lightly wounded attacker %s home" % ("runs" if edition == "el1" else "walks"))
		if edition == "el1":
			# First game: a blocker that regenerated runs home as well.
			await _home_move(edition, ["Regen(1)"], 2, true, "a regenerated blocker runs home", true)
	print("ISSUE 385: %d failure(s)" % fails)
	quit(fails)

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _creature(view: Node, side: int, card: String, power: int, toughness: int, flags: Array) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 40)
	duel.cast_free(side, card, [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [power, toughness]
		c.flags = flags.duplicate()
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

## A goblin with `flags` and `toughness` is struck for 4 (lethal for 2) by a
## 4/9 goblin, as the attacker or (`blocking`) as the blocker; records whether
## its move back home is a run.
func _home_move(edition: String, flags: Array, toughness: int, run: bool, what: String, blocking := false) -> void:
	var label := "%s: %s" % [edition, what]
	var view: Node = await _open(edition)
	if view == null: return
	var duel: ELDuel = view.duel
	if not view.profile.table("CombatCreatures").has("GROG"):
		print("SKIP: %s lacks the goblin" % edition)
		await _close(view)
		return
	var a := duel.attacker
	var subject := await _creature(view, 1 - a if blocking else a, "GROG", 1, toughness, flags)
	var other := await _creature(view, a if blocking else 1 - a, "GROG", 4, 9, [])
	var attacking := other if blocking else subject
	var blocker := subject if blocking else other
	if subject < 2 or other < 2 or not duel.toggle_attack(attacking):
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
	var regenerated := [false]
	duel.event.connect(func(data: Dictionary) -> void:
		if data.kind == "regenerate" and int(data.target) == subject: regenerated[0] = true)
	var model: Node3D = view.models[subject]
	var run_clip: String = model.clip_for_code(ELMeleePlayback.RUN_CODE)
	duel.end_phase()
	var homeward: Array = []
	for frame in 2400:
		view.ai_clock = -1000.0
		await process_frame
		var move: Dictionary = view.melee._moves.get(subject, {})
		if not move.is_empty() and not move.points.is_empty() and ELMeleePlayback.flat_distance(move.points[-1], view.homes[subject]) <= 0.05:
			if homeward.is_empty() or homeward[-1] != move.clip: homeward.append(move.clip)
		if frame > 240 and not view.melee.busy() and not view._cast_busy(): break
	check(duel.creatures.has(subject) and regenerated[0] == flags.has("Regen(1)"), "%s: the goblin %s" % [label, "regenerates" if regenerated[0] else "survives wounded"])
	check(not run_clip.is_empty(), "%s: the goblin has a run clip" % label)
	var expected := run_clip if run else String(model.clip_for_code(ELMeleePlayback.WALK_CODE))
	check(not homeward.is_empty() and homeward.all(func(clip: String) -> bool: return clip == expected), "%s (%s, expected %s)" % [label, str(homeward), expected])
	await _close(view)
