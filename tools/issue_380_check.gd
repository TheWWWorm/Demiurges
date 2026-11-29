extends SceneTree
## #380: the computer side's pace in the battle screen. Both originals ask
## their computer driver for its next command on the first frame after every
## visual of the earlier commands has finished, and the driver answers as
## soon as its think (on a worker thread) is done. So there is no fixed pause
## between its commands, and a phase with nothing left to do is ended at once.
##
## The check watches the "Watch demo" battle (both sides played by the
## original opponent) in each game, frame by frame at the real pace, and
## times every command from the moment the screen became idle (every visual
## the last commands started has finished, held results included) to the rules taking it. With a fixed
## clock between commands most of those waits are 0.25 to 1.7 s; without it
## they are the think and a frame or two.
##
##   godot --headless --path game --script ../tools/issue_380_check.gd -- \
##       [--game=el1|el2|both] [--commands=N] [--seed=N] [--timeline]
##
## --timeline prints every command with its time, its wait and the phase.
## Needs the player's game files (user://profiles.json).

var failures: Array[String] = []
var passes := 0

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
		if arg == "--" + name: return "1"
	return fallback

func check(ok: bool, what: String) -> void:
	if ok: passes += 1
	else: failures.append(what)
	print(("PASS " if ok else "FAIL ") + what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view: Node = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	view.demo = true
	root.add_child(view)
	for i in 10: await process_frame
	for game: String in ["el2", "el1"]:
		if not _arg("game", "both") in [game, "both"]: continue
		if not view.profiles.has(game):
			print("SKIP %s: no game files" % game)
			continue
		await _watch(view, game)
	ELPracticeAI.finish()
	view.queue_free()
	for i in 5: await process_frame
	print("ISSUE 380: %d passed, %d failed" % [passes, failures.size()])
	quit(1 if not failures.is_empty() else 0)

func _phase_name(duel: ELDuel) -> String:
	if duel.phase == ELDuel.Phase.FINISHED: return "finished"
	return "%s side %d" % ["attack" if duel.phase == ELDuel.Phase.ATTACK else "defence", duel.active_side()]

func _watch(view: Node, game: String) -> void:
	view.demo = true
	view._start(game, {}, null, int(_arg("seed", "11")))
	view.settings.values["duel_ai"] = 1
	# The original presentation, whatever this PC's options are.
	view.settings.values["hide_cast"] = false
	view.settings.values["hide_motion"] = false
	for i in 5: await process_frame
	var duel: ELDuel = view.duel
	var wanted := int(_arg("commands", "60"))
	var timeline := _arg("timeline", "") == "1"
	var serial := duel.accepted_serial
	var began := Time.get_ticks_usec()
	# When the screen last turned idle (-1 while something is still shown).
	var idle_since := -1
	var waits: Array[float] = []
	var ends: Array[float] = []
	var phase_began := began
	var phase_commands := 0
	var phase_key := [duel.turn_serial, duel.phase, duel.active_side()]
	var empty_phases: Array[float] = []
	while duel.phase != ELDuel.Phase.FINISHED and view.duel == duel and waits.size() < wanted:
		if Time.get_ticks_usec() - began > 240 * 1000000:
			check(false, "%s: %d commands within four minutes (got %d)" % [game, wanted, waits.size()])
			break
		# Measured before the frame, as the view decides in it.
		# Idle as both originals count it: every visual the last action
		# started has finished, the results held for them included.
		var idle: bool = (not view._presentation_held() and not view._cast_busy() and not view._presenting() and view._effect_cast.is_empty()
			and view._hits_waiting.is_empty() and view._battle_cues.is_empty() and not view._action_clips_playing() and not view._overlay_open())
		if not idle: idle_since = -1
		elif idle_since < 0: idle_since = Time.get_ticks_usec()
		await process_frame
		var now := Time.get_ticks_usec()
		for entry: Dictionary in duel.accepted:
			if int(entry.serial) <= serial: continue
			serial = int(entry.serial)
			var wait := (now - idle_since) / 1000000.0 if idle_since >= 0 else 0.0
			waits.append(wait)
			var kind := String(entry.get("kind", "?"))
			if kind == "end_phase": ends.append(wait)
			if timeline: print("  %7.3f  wait %5.3f  %-10s %s" % [(now - began) / 1000000.0, wait, kind, _phase_name(duel)])
			if kind != "end_phase": phase_commands += 1
			idle_since = -1
		var key := [duel.turn_serial, duel.phase, duel.active_side()]
		if key != phase_key:
			if phase_commands == 0: empty_phases.append((now - phase_began) / 1000000.0)
			phase_key = key
			phase_began = now
			phase_commands = 0
	if waits.is_empty():
		check(false, "%s: the computer sent commands" % game)
		return
	var sorted := waits.duplicate()
	sorted.sort()
	var median: float = sorted[sorted.size() / 2]
	var worst: float = sorted[-1]
	var ends_sorted := ends.duplicate()
	ends_sorted.sort()
	var empty_sorted := empty_phases.duplicate()
	empty_sorted.sort()
	print("%s: %d commands, wait after the screen turned idle: median %.3f s, longest %.3f s; phase ends %d, median %.3f s; phases with nothing but their end: %d, median length %.3f s" % [
		game, waits.size(), median, worst, ends.size(), ends_sorted[ends_sorted.size() / 2] if not ends.is_empty() else 0.0,
		empty_phases.size(), empty_sorted[empty_sorted.size() / 2] if not empty_phases.is_empty() else 0.0])
	check(median < 0.1, "%s: the computer's commands follow the end of the previous action's visuals at once (median wait %.3f s)" % [game, median])
	check(worst < 0.5, "%s: no command waits on a clock (longest wait %.3f s)" % [game, worst])
	if not ends.is_empty():
		check(ends_sorted[ends_sorted.size() / 2] < 0.1, "%s: a phase with nothing left to do is ended at once (median %.3f s)" % [game, ends_sorted[ends_sorted.size() / 2]])
