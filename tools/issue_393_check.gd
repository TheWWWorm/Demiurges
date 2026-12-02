extends SceneTree
## Water Link: a replacement waits for its own previous figure's death,
## including delayed hits, identical creatures, missing clips and Space skip.
## godot --headless --path game --script ../tools/issue_393_check.gd
const Fixtures := preload("res://../tools/duel_fixtures.gd")
var failures := 0
var shots := ""

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _position(profile: ELProfile) -> ELDuel:
	return Fixtures.build(profile, {"heroes": [{"health": 20, "spec": "NONE", "enchantments": ["JYHD"]}, {"health": 20, "spec": "NONE"}],
		"creatures": [{"card": "TIWR", "owner": 1, "enchantments": ["WTLK"], "caster": 0},
			{"card": "TIWR", "owner": 1, "enchantments": ["WTLK"], "caster": 0}]})

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 720)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.path_tracing = false
	view.path_tracing.set_enabled(false)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	for edition: String in ["el1", "el2"]:
		check(view.profiles.has(edition), edition + " assets are available")
		if not view.profiles.has(edition): continue
		var duel := _position(view.profiles[edition])
		view._start(edition, {}, duel, 393)
		var aura_targets := []
		view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
			if effect != "PosAttack": return
			for figure: Variant in bindings.get("Target", []):
				for id: int in [4, 5]:
					if figure == view.models.get(id): aura_targets.append(id))
		var summons: Array[Dictionary] = []
		duel.event.connect(func(event: Dictionary) -> void:
			if event.kind == "summon": summons.append(event))
		duel._kill(2)
		duel._kill(3)
		check(duel.creatures.has(4) and duel.creatures.has(5) and duel.creatures[4].owner == 0 and duel.creatures[5].owner == 0,
			edition + " Water Link revives immediately in the rules on the caster's side")
		check(summons.size() == 2 and int(summons[0].get("after_death", -1)) == 2 and int(summons[1].get("after_death", -1)) == 3,
			edition + " identical creatures retain their own death-to-revival relation")
		check(view.models[2].get_meta("dying", false) and view.models[3].get_meta("dying", false), edition + " both original death clips start")
		check(not view.models[4].visible and not view.models[5].visible and not view.labels[4].visible, edition + " replacement models and numbers stay hidden during death")
		check(aura_targets.is_empty(), edition + " the new owner's aura cues also wait for death")
		await _shot(edition + "-dying")
		duel._summon(0, "TIWR")
		check(not summons.back().has("after_death") and view.models[6].visible, edition + " an unrelated summon of the same card is unaffected")
		# A long/paused death must not be released by the caster's eight-second timeout.
		view.elapsed += 20.0
		view._step_arrivals()
		check(not view.models[4].visible and not view.models[5].visible, edition + " elapsed time alone never finishes a death")
		var second: ELModel = view.models[3]
		second._process(second.clip_seconds("udeath") + 1.0)
		check(not view.models.has(3) and view.models.has(2), edition + " the second original can finish first")
		view._step_arrivals()
		view.elapsed += 10.0
		view._step_arrivals()
		check(view.models[5].visible and not view.models[4].visible, edition + " only the finished death releases its replacement")
		check(aura_targets == [5], edition + " only the released replacement plays its arrival aura")
		var first: ELModel = view.models[2]
		first._process(first.clip_seconds("udeath") + 1.0)
		view._step_arrivals()
		view.elapsed += 10.0
		view._step_arrivals()
		check(view.models[4].visible and view._arrivals.is_empty(), edition + " the first replacement appears after its own death completes")
		await _shot(edition + "-revived")
		# A missing animation removes the figure immediately, so no wait remains.
		duel = _position(view.profiles[edition])
		view._start(edition, {}, duel, 393)
		view.models[2]._animations = null
		duel._kill(2)
		view._step_arrivals()
		view.elapsed += 10.0
		view._step_arrivals()
		check(not view.models.has(2) and view.models[4].visible and view._arrivals.is_empty(), edition + " a missing death clip cannot strand the revival")
		duel._kill(3)
		view._skip_battle_presentation(true)
		check(not view.models.has(3) and view.models[5].visible and view._arrivals.is_empty(), edition + " Space skip finishes death and releases the replacement")
		# A spell's impact may still be pending when the summon event is received.
		duel = _position(view.profiles[edition])
		view._start(edition, {}, duel, 393)
		view._figure_due[2] = view.elapsed + 2.0
		view._hits_waiting[2] = 1
		duel._kill(2)
		view._step_arrivals()
		check(not view.models[2].get_meta("dying", false) and not view.models[4].visible, edition + " revival also waits when the death clip has not started yet")
		view._hits_waiting.erase(2)
		view._finish_battle_cues()
		check(view.models[2].get_meta("dying", false) and not view.models[4].visible, edition + " the impact starts the old death without revealing the replacement")
		view._skip_battle_presentation(true)
		check(not view.models.has(2) and view.models[4].visible and view._arrivals.is_empty(), edition + " skipping a delayed impact cannot leave duplicate figures")
	view.queue_free()
	await process_frame
	await process_frame
	print("ISSUE 393: %d failures" % failures)
	quit(0 if failures == 0 else 1)

func _shot(name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(shots)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))
