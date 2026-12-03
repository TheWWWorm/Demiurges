extends SceneTree
## Installed-asset regressions: robbery reaches visual/audio presentation,
## and leaving a duel silences even phase banners queued behind its effects.
## godot --headless --path game --script ../tools/issues_394_395_check.gd
const Fixtures := preload("res://../tools/duel_fixtures.gd")
var failures := 0
var checks := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _card(profile: ELProfile, race: String) -> String:
	for code: String in profile.table("CombatCreatures"):
		var row: Dictionary = profile.table("CombatCreatures")[code]
		if not race.is_empty() and row.get("Race") == race: return code
		if race.is_empty():
			for flag: String in ELCatalog.flags(row):
				if flag.begins_with("Discard("): return code
	return ""

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	view.settings.values.path_tracing = false
	view.path_tracing.set_enabled(false)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	for edition: String in ["el1", "el2"]:
		check(view.profiles.has(edition), edition + " assets are available")
		if not view.profiles.has(edition): continue
		var profile: ELProfile = view.profiles[edition]
		for cause: Array in [["", "NONE"], ["Lamia", "UMTD"], ["Orc", "RORT"]]:
			var code := _card(profile, cause[0])
			check(not code.is_empty(), edition + " has a " + ("Robber" if cause[0].is_empty() else cause[0]))
			if code.is_empty(): continue
			var spec: String = cause[1]
			# Isolate mastery robbery from any printed ability on its creature.
			var flags: Array = ELCatalog.flags(profile.table("CombatCreatures")[code]) if spec == "NONE" else []
			var duel := Fixtures.build(profile, {"heroes": [{"health": 30, "spec": spec},
				{"health": 30, "spec": "NONE", "hand": ["MGHT", "MGHT", "MGHT", "MGHT"]}],
				"creatures": [{"card": code, "owner": 0, "flags": flags}]})
			duel.expected_specs = true
			duel.spec_expect = [100, 100]
			view._start(edition, {}, duel, 394)
			view.battle_audio.silenced = false
			var targets: Array = []
			var sounds: Array[String] = []
			view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary):
				if effect == "Discard": targets.append_array(bindings.get("Target", [])))
			view.battle_audio.sound_requested.connect(func(path: String): sounds.append(path))
			var poisoned: Array[int] = []
			duel._strike(2, 1, 1, poisoned)
			view.melee.finish()
			view._finish_battle_cues()
			var label := "%s %s" % [edition, code if spec == "NONE" else spec]
			check(duel.heroes[1].hand.size() < 4, label + " removes spells from the victim")
			check(targets.size() == 1 and targets[0] == view.models[1], label + " shows one Discard effect at the victim hero")
			var sound: String = view.battle_audio.effect_sound("Discard")
			check(not sound.is_empty() and sounds.count(sound) == 1, label + " plays the authored Discard sound once")
			targets.clear()
			sounds.clear()
			duel._strike(2, 1, 0, poisoned)
			view.melee.finish()
			view._finish_battle_cues()
			check(targets.is_empty() and not sounds.has(sound), label + " plays no theft for a zero-damage strike")
			# Let deferred hurt audio finish before replacing its battle nodes.
			await process_frame
	if view.profiles.has("el2"):
		view._start("el2", {}, Fixtures.build(view.profiles.el2, {"heroes": [{"health": 20}, {"health": 20}]}), 395)
		view.settings.values.combat_phases = true
		view._phase_notice(0, true, 2)
		view.notices._process(0.1)
		# This represents the phase still queued behind melee, venom or a cast.
		view.presentation.events.append({"kind": "phase", "side": 0, "phase": "attack", "round": 3})
		view._esc_exit_to_menu()
		check(view.front_menu != null and view.front_menu.is_visible_in_tree(), "#395 exits through the actual duel menu path")
		ELUiSounds.history.clear()
		view.presentation.cast_until = 0.0
		view._step_cast_queue()
		view.notices._process(ELCombatNotices.GROW + 0.1)
		check(not ELUiSounds.history.has(ELCombatNotices.BANNER_SOUND), "#395 queued phase stays silent after leaving the duel")
		view._hide_front_menu()
		view._phase_notice(0, true, 4)
		view.notices._process(ELCombatNotices.GROW + 0.1)
		check(ELUiSounds.history.count(ELCombatNotices.BANNER_SOUND) == 1, "visible battle banners regain their sound")
		view._show_front_menu()
		var player := ELUiSounds.player_of("phase")
		check(player == null or not player.playing, "#395 returning to the menu also stops an already sounding phase")
		view._hide_front_menu()
		view.notices.hide()
		ELUiSounds.history.clear()
		view._phase_notice(0, true, 5)
		view.notices._process(ELCombatNotices.GROW + 0.1)
		check(not ELUiSounds.history.has(ELCombatNotices.BANNER_SOUND), "hidden notices cannot sound through the separate UI channel")
	print("ISSUES 394/395: %d checks, %d failures" % [checks, failures])
	view.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
