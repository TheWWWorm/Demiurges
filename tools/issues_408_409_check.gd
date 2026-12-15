extends SceneTree
## Player reports #408 and #409 (first game): the White Lord in his last
## battle (White Lord II, figure he501) wears six shells (he506 to he511) that
## drop off as his health falls below 90, 75, 60, 45 and 30 percent of the
## health he starts with (two at 30), and come back should he heal over the
## mark. While 60 percent holds he shows the still copies of his body and head;
## below it his moving body, head and hands. A battle that has just begun opens
## with his descent from the column ("uincoming"); a loaded one does not.
## Set ISSUES_408_409_OUT to a folder to save captures (run windowed).
##
##   godot --path game --script ../tools/issues_408_409_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1
func frames(view: Node, count: int) -> void:
	for i in count:
		view.ai_clock = -1000.0
		await process_frame
func _initialize() -> void:
	_run.call_deferred()

func capture(view: Node, name: String) -> void:
	var out := OS.get_environment("ISSUES_408_409_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	var lord: ELModel = view.white_lord.lord
	var camera: Camera3D = view.camera
	var toward: Vector3 = (lord.global_position - view.models[1 - view.white_lord.side].global_position).normalized()
	camera.look_at_from_position(lord.global_position - toward * 6.0 + Vector3.UP * 2.5, lord.global_position + Vector3.UP * 1.6)
	await frames(view, 6)
	root.get_texture().get_image().save_png(out + "/issues408-409-%s.png" % name)

func options() -> Dictionary:
	return {"arena": "White.001", "adventure": true, "players": [
		{"faction": "Green"}, {"faction": "Red", "hero": "White Lord II", "deck": "WLD2"}]}

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	await frames(view, 5)
	if not view.profiles.has("el1"):
		print("SKIP: the first game's files could not be mounted")
		quit(0)
		return
	view.settings.values.auto_camera = false
	view.settings.values.creature_numbers = true
	view._start("el1", options())
	check(view.duel != null and view.duel.error.is_empty(), "the White Lord II battle starts (%s)" % (view.duel.error if view.duel != null else ""))
	var armour: ELWhiteLordArmour = view.white_lord
	check(armour != null and armour.side == 1, "the White Lord's figure gets his shells")
	if armour == null:
		quit(1)
		return
	var lord := armour.lord
	check(int(view.duel.heroes[1].health) == 99, "White Lord II starts on 99 health")
	check(lord.clip == "uincoming", "a new battle opens with his descent from the column (%s)" % lord.clip)
	var tube_start: float = lord.parts["tube"].position.y
	await frames(view, 2)
	check(armour.worn().size() == 6, "at full health he wears all six shells")
	check(view.symbols.figures.any(func(f: Dictionary) -> bool: return f.id == 0) and not view.symbols.figures.any(func(f: Dictionary) -> bool: return f.id == 1), "only the White Lord's numbers are hidden behind the column")
	await capture(view, "descent")
	await frames(view, 60)
	check(lord.clip == "uincoming" and lord.parts["tube"].position.y < tube_start, "the column slides down as he descends")
	for shell: Node in view.stage.get_children():
		if shell is ELModel and shell.template == "he508":
			check(shell.clip == "uincoming" and is_equal_approx(shell.frame, lord.frame), "the shells play his clip in step")
	# Health -> shells still on, for 99 starting health.
	var steps := [[99, 6], [90, 6], [89, 5], [75, 5], [74, 4], [60, 4], [59, 3], [45, 3], [44, 2], [30, 2], [29, 0], [0, 0], [99, 6]]
	for step: Array in steps:
		view.duel.heroes[1].health = step[0]
		await frames(view, 2)
		var worn := armour.worn()
		check(worn.size() == step[1], "at %d health he wears %d shells (%s)" % [step[0], step[1], ", ".join(worn)])
		var free: bool = step[0] * 100 / 99 < 60
		check(lord.parts["body_static"].visible == not free and lord.parts["head_static"].visible == not free and lord.parts["hands"].visible == free and lord.parts["body"].visible == free and lord.parts["head"].visible == free,
			"at %d health his %s parts show" % [step[0], "moving" if free else "still"])
	check(", ".join(armour.worn()) == "he507, he506, he508, he509, he510, he511", "healed back over every mark, every shell is put on again")
	await frames(view, 360)
	await capture(view, "full")
	view.duel.heroes[1].health = 50
	await frames(view, 90)
	await capture(view, "health50")
	# A loaded battle: no descent, the shells its health allows.
	view.duel.heroes[1].health = 70
	var loaded := ELDuel.new()
	var document := {"format": "etherlords-duel", "version": 1, "state": view.duel.snapshot()}
	check(loaded.restore(view.duel.profile, document), "the battle loads (%s)" % loaded.error)
	view._start("el1", loaded.setup, loaded)
	await frames(view, 3)
	armour = view.white_lord
	check(armour != null and armour.lord.clip != "uincoming", "a loaded battle does not repeat the descent")
	if armour != null: check(armour.worn().size() == 4, "a loaded battle on 70 health dresses him in four shells")
	check(view.symbols.figures.any(func(f: Dictionary) -> bool: return f.id == 1), "the lord shows his numbers outside the descent")
	await capture(view, "loaded70")
	print("DONE: %d failures" % fails)
	quit(0 if fails == 0 else 1)
