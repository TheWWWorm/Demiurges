extends SceneTree
## Water Link: a replacement's summon effect starts with its own previous
## figure's death clip (not before a held impact, not after the fall), across
## identical creatures, missing clips and Space skip (#393, #403). A hero's
## spell that kills the linked creature still plays at that creature, not at
## the returning figure (#403).
## godot --headless --path game --script ../tools/issue_393_check.gd
## With a window and -- --shots=<folder> (best with --fixed-fps 30) the live
## sequences are saved a frame every tenth (bare death) or fifth (the spell)
## of a second.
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
		check(not view.models[4].visible and not view.models[5].visible and not view.labels[4].visible, edition + " replacement models and numbers wait for their summon effect")
		check(aura_targets.is_empty(), edition + " the new owner's aura cues wait for the arrival too")
		await _shot(edition + "-dying")
		duel._summon(0, "TIWR")
		# It enters in its own summon effect too (#488), but waits for no death.
		check(not summons.back().has("after_death") and view._arrivals.back().ids == [6] and int(view._arrivals.back().after_death) < 0,
			edition + " an unrelated summon of the same card waits for no death")
		# Both originals start the summon effect at the owner's side as the old
		# figure's death clip starts, and show the new figure at the effect's
		# summon cue while the old one is still falling (#403).
		view._step_arrivals()
		check(view._arrivals.size() == 3 and view._arrivals.all(func(a: Dictionary) -> bool: return float(a.shown_at) >= 0.0),
			edition + " both summon effects start with the death clips")
		var started_cues := aura_targets.duplicate()
		check(aura_targets.has(5), edition + " the replacements' aura cues start with their summon effects")
		view.elapsed += ELCombatEffects.summon_delay(view.profile, "TIWR") + 0.01
		view._step_arrivals()
		check(view.models[4].visible and view.models[5].visible and view._arrivals.is_empty(), edition + " the replacements appear at the summon cue")
		check(aura_targets == started_cues, edition + " no aura cue is left for the moment they appear")
		check(view.models.has(2) and view.models.has(3) and view.models[2].get_meta("dying", false) and view.models[2].visible,
			edition + " the old figures are still playing their deaths when the replacements appear")
		var second: ELModel = view.models[3]
		second._process(second.clip_seconds("udeath") + 1.0)
		check(not view.models.has(3) and view.models.has(2) and view.models[5].visible, edition + " a finished death removes only its own figure")
		var first: ELModel = view.models[2]
		first._process(first.clip_seconds("udeath") + 1.0)
		check(not view.models.has(2) and view.models[4].visible, edition + " the other old figure goes once its own death completes")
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
		view.elapsed += 10.0
		view._step_arrivals()
		check(not view.models[2].get_meta("dying", false) and not view.models[4].visible and float(view._arrivals[0].shown_at) < 0.0,
			edition + " revival waits while the fatal impact is still held")
		view._hits_waiting.erase(2)
		view._finish_battle_cues()
		check(view.models[2].get_meta("dying", false) and not view.models[4].visible, edition + " the impact starts the old death before the replacement shows")
		view._step_arrivals()
		check(float(view._arrivals[0].shown_at) >= 0.0, edition + " the summon effect starts with that death")
		view._skip_battle_presentation(true)
		# The old figure finishes its fall as any death does after a skip.
		check((not view.models.has(2) or view.models[2].get_meta("dying", false)) and view.models[4].visible and view._arrivals.is_empty(),
			edition + " skipping a delayed impact cannot leave duplicate figures")
		# Leave an earlier hole open so first-free cannot pass by accident (#467).
		var linked := Fixtures.build(view.profiles[edition], {"heroes": [{"health": 20}, {"health": 20}],
			"creatures": [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 0, "enchantments": ["WTLK"], "caster": 0}]})
		view._start(edition, {}, linked, 467)
		var home: Vector3 = view.homes[3]
		linked._kill(2)
		linked._kill(3)
		check(view.homes.has(4) and view.homes[4] == home, edition + " Water Link keeps the fallen creature's slot")
		await _sequence(view, edition)
		await _cast_sequence(view, edition)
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

## With --shots and a window: a real-time strip of one Water Link death, a
## frame every tenth of a second from the death's start (run with
## --fixed-fps 30 for repeatable timing).
func _sequence(view: Node, edition: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless": return
	var duel := _position(view.profiles[edition])
	view._start(edition, {}, duel, 393)
	# The demo's own players stay idle: only the death is shown.
	view.ai_clock = -1.0e9
	view.process_mode = Node.PROCESS_MODE_INHERIT
	for _i in 30: await process_frame
	var start: float = view.elapsed
	duel._kill(2)
	var shown_at := -1.0
	var gone_at := -1.0
	for step in 26:
		while view.elapsed < start + step * 0.1: await process_frame
		var old_there: bool = view.models.has(2)
		var new_visible: bool = view.models.has(4) and view.models[4].visible
		if shown_at < 0.0 and new_visible: shown_at = view.elapsed - start
		if gone_at < 0.0 and not old_there: gone_at = view.elapsed - start
		print("%s t=%.1f old=%s new_visible=%s" % [edition, step * 0.1, "dying" if old_there else "gone", new_visible])
		await _shot("%s-seq-%02d" % [edition, step])
	check(shown_at > 0.0 and (gone_at < 0.0 or shown_at < gone_at), edition + " live: the replacement appears while the old figure is still falling")
	view.process_mode = Node.PROCESS_MODE_DISABLED

## The reported case (#403): the hero's own spell kills the linked creature.
## The spell's effect plays at its target, the old figure dies at its
## impact, and only then does the summon effect start at the caster's side,
## with the creature appearing inside it while the old one still falls.
func _cast_sequence(view: Node, edition: String) -> void:
	var profile: ELProfile = view.profiles[edition]
	if not profile.table("CombatSpells").has("RDLG"): return
	var duel := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 20, "spec": "NONE", "hand": ["RDLG"]}, {"health": 20, "spec": "NONE"}],
		"creatures": [{"card": "TIWR", "owner": 1, "enchantments": ["WTLK"], "caster": 0}]})
	view._start(edition, {}, duel, 403)
	view.ai_clock = -1.0e9
	view.process_mode = Node.PROCESS_MODE_INHERIT
	for _i in 30: await process_frame
	var spell_effects: Array = ELCombatEffects.Table.card_effects(profile, "RDLG")
	var played: Array[String] = []
	var spell_at := []
	var start: float = view.elapsed
	var log_effect := func(effect: String, bindings: Dictionary) -> void:
		var at: Array = []
		for figure: Variant in bindings.get("Target", []):
			for id: int in view.models:
				if figure == view.models[id]: at.append(id)
		played.append("%.2f %s %s" % [view.elapsed - start, effect, at])
		if spell_effects.has(effect): spell_at.append_array(at)
	view.effects.effect_requested.connect(log_effect)
	check(duel.cast(duel.heroes[0].hand.find("RDLG"), 2), edition + " the hero's Lightning resolves at the linked creature")
	check(duel.creatures.has(3) and int(duel.creatures[3].owner) == 0, edition + " Water Link brings it back on the caster's side")
	var died_at := -1.0
	var shown_at := -1.0
	var gone_at := -1.0
	for step in 70:
		while view.elapsed < start + step * 0.1: await process_frame
		var t: float = view.elapsed - start
		var old_there: bool = view.models.has(2)
		if died_at < 0.0 and old_there and view.models[2].get_meta("dying", false): died_at = t
		if gone_at < 0.0 and not old_there: gone_at = t
		if shown_at < 0.0 and view.models.has(3) and view.models[3].visible: shown_at = t
		if step % 2 == 0: await _shot("%s-cast-%02d" % [edition, step])
	view.effects.effect_requested.disconnect(log_effect)
	print("%s cast: died %.2f, new shown %.2f, old gone %.2f; effects %s" % [edition, died_at, shown_at, gone_at, played])
	check(spell_at.has(2) and not spell_at.has(3), edition + " the Lightning plays at the linked creature, not at its returning figure")
	check(died_at > 0.0 and shown_at > died_at and (gone_at < 0.0 or shown_at < gone_at),
		edition + " the returning figure appears after the death starts, while the old figure still falls")
	view.process_mode = Node.PROCESS_MODE_DISABLED
