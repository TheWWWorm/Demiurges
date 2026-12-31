extends SceneTree
## Damage and healing rise from the same animated mark as the figure's HP.
## Exercise a throne, a dragon's wings and a Lamia's banner in a real duel.
## godot --headless --path game --script ../tools/issue_516_check.gd
## With the original installations in user://profiles.json. Windowed with
## -- --shots=<folder> also captures the launch of the two numbers.

var failures := 0
var shots := ""

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1600, 900)
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	for edition: String in ["el1", "el2"]:
		if not view.profiles.has(edition):
			print("SKIP: no %s installation" % edition)
			continue
		await _battle(view, edition)
	print("ISSUE 516: %d failure(s)" % failures)
	quit(0 if failures == 0 else 1)

func _battle(view: Node, edition: String) -> void:
	view.settings.values.auto_camera = false
	view.settings.values.creature_numbers = true
	view._start(edition, {"players": [{"faction": "Blue"}, {"faction": "Red", "hero": "White Lord I"}]})
	var duel: ELDuel = view.duel
	if duel == null or not view.models.has(1) or duel.heroes[1].template != "White Lord I":
		check(false, edition + " opens the White Lord battle")
		return
	view.ai_clock = -1000.0
	var ids: Array[int] = [1]
	for card: String in ["BUDG", "LMWD"]:
		ids.append(duel.next_id)
		duel._summon(0, card)
	for frame in 600:
		await process_frame
		if view._arrivals.is_empty() and not view._shown_held() and ids.all(func(id: int): return view.models.has(id) and view.models[id].visible):
			break
	view.effects.finish_transients()
	var symbols: ELCombatSymbols = view.symbols
	# Keep the birth frame while sampling each camera. The digits and the
	# health row still come through the normal battle events and scene.
	symbols.process_mode = Node.PROCESS_MODE_DISABLED
	symbols.floating.clear()
	for id in ids:
		if not view.models.has(id):
			check(false, "%s figure %d appears" % [edition, id])
			return
		var model: ELModel = view.models[id]
		model.speed = 0.0
		duel._damage(id, 2, true)
		if id == 1: duel.heroes[id].health += 1
		else: duel.creatures[id].damage -= 1
		duel._emit({"kind": "heal", "target": id, "amount": 1})
	for frame in 120:
		await process_frame
		if symbols.floating.size() == ids.size() * 2 and not view._shown_held(): break
	for frame in 2: await process_frame
	for id in ids:
		var entries := symbols.floating.filter(func(entry: Dictionary): return entry.key == id)
		var figures := symbols.figures.filter(func(figure: Dictionary): return figure.id == id)
		var label := "%s %s" % [edition, view.models[id].template]
		if entries.size() != 2 or figures.size() != 1:
			check(false, label + " shows the HP row, damage and heal")
			continue
		check(entries[0].colour == ELCombatSymbols.RED and entries[1].colour == ELCombatSymbols.GREEN
			and entries[0].stack == 0 and entries[1].stack == 1, label + " stacks both numbers")
		var error := 0.0
		for index in 4:
			view.auto_camera.view_index = index
			view._default_view()
			error = maxf(error, _error(symbols, figures[0], entries))
		var point: Vector3 = view.models[id].position
		var toward := Vector3.RIGHT if id == 1 else Vector3.LEFT
		view.camera.look_at_from_position(point - toward * 12.0 + Vector3(0, 5, 6), point + Vector3.UP * (3.8 if id == 1 else 2.4))
		error = maxf(error, _error(symbols, figures[0], entries))
		check(error < 0.1, "%s launches at its HP mark in four presets and close-up (%.3f px error)" % [label, error])
		if not shots.is_empty() and DisplayServer.get_name() != "headless":
			symbols.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots.path_join("%s-%s.png" % [edition, view.models[id].template]))
	view.settings.values.creature_numbers = false
	for frame in 2: await process_frame
	symbols.floating.clear()
	view._float_number(1, -3)
	var expected: Vector3 = view._numbers_point(view.models[1]) + Vector3.UP * ELCombatSymbols.FLOAT_START
	check(symbols.figures.is_empty() and symbols.floating.size() == 1 and symbols.floating[0].point.is_equal_approx(expected),
		edition + " still launches at the mark when HP is hidden")
	symbols.process_mode = Node.PROCESS_MODE_INHERIT

func _error(symbols: ELCombatSymbols, figure: Dictionary, entries: Array) -> float:
	var mark: Vector2 = symbols.figure_rows(figure).anchor
	var error := 0.0
	for entry: Dictionary in entries:
		var origin: Vector3 = entry.point - Vector3.UP * (ELCombatSymbols.FLOAT_START + entry.age * ELCombatSymbols.FLOAT_SPEED)
		error = maxf(error, mark.distance_to(symbols.camera.unproject_position(origin)))
	return error
