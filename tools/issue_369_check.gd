extends SceneTree
## Player report #369 (second game): the green sparks of the White Lord's
## death froze in place once he had fallen.
##
## A figure's own particles (CreaturesPFX/<model>/<clip>.pfx) are a particle
## system of their own in both originals: the clip start creates it, the
## figure only carries it (place, facing, scale), and it runs on its own clock
## until its last frame (a cyclic one until the next clip replaces it or its
## one-shot clip ends, see issue_439_check). The
## remake drew them at the figure's animation frame, so a file longer than its
## clip stood still on the clip's last frame once the clip ended: the White
## Lord's death sparks outlast his death clip and hung in the air for the rest
## of the battle.
##
##   godot --headless --path game --script ../tools/issue_369_check.gd
##   (windowed, with --capture-dir=<dir>, also saves frames after the death)
##
## Needs the original games' files (user://profiles.json). Nothing is saved.

var fails := 0
var capture_dir := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--capture-dir="): capture_dir = arg.get_slice("=", 1)
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el2"):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	await _death_screen()
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		if paths.has(edition) and profile.mount(edition, str(paths[edition])): _census(profile)
	await _idle_cycles()
	print("ISSUE 369: %d failure(s)" % fails)
	quit(fails)

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _death_screen() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has("el2"):
		print("SKIP: el2 files could not be mounted")
		view.queue_free()
		return
	view._start("el2", {"players": [{"faction": "Red"}, {"faction": "Red", "hero": "White Lord I"}]})
	await _idle(view)
	var duel: ELDuel = view.duel
	check(duel != null and duel.heroes[1].template == "White Lord I", "el2: the White Lord stands as the second side")
	if duel == null or not view.models.has(1):
		view.queue_free()
		return
	var model: ELModel = view.models[1]
	var effects: ELCombatEffects = view.effects
	var path := effects.figure_particles(model.template, "udeath")
	var file: ELParticleFile = effects._file(view.profile, path).get("file") if not path.is_empty() else null
	var clip_frames := roundi(model.clip_seconds("udeath") * 30.0) + 1
	check(file != null, "el2: the White Lord's death clip has particles (%s)" % path)
	if file == null:
		view.queue_free()
		return
	print("INFO: %s, %d particle frames (cyclic %s), death clip %d frames" % [path, file.frames, file.loop_end > 0, clip_frames])
	check(file.frames > clip_frames + 10, "el2: the death sparks outlast the death clip (%d > %d frames)" % [file.frames, clip_frames])
	# The White Lord falls (captures keep the battle camera still on him).
	var auto_camera: Variant = view.settings.values.get("auto_camera", true)
	if not capture_dir.is_empty(): view.settings.values["auto_camera"] = false
	duel.heroes[1].health = 1
	duel._damage(1, 5)
	duel._check_winner()
	var emitter: Dictionary = {}
	for i in 1200:
		view.ai_clock = -1000.0
		await process_frame
		emitter = effects._figure_emitters.get(model.get_instance_id(), {})
		if model.clip == "udeath" and not emitter.is_empty(): break
	print("INFO: clip %s, winner %d, phase %d" % [model.clip, duel.winner, duel.phase])
	check(model.clip == "udeath" and not emitter.is_empty() and emitter.active, "el2: the fallen White Lord's death clip starts its particles")
	if emitter.is_empty():
		view.queue_free()
		return
	var captures := [1.0, 2.0, 2.7, 3.0, 3.3, 4.5]
	var seconds := 0.0
	var at_clip_end := -1
	var later := -1
	var counts := {}
	var released_at := -1.0
	while true:
		await process_frame
		seconds += view.get_process_delta_time()
		if not model.playing and at_clip_end < 0: at_clip_end = int(emitter.frame)
		if emitter.active and is_same(emitter.follow, model):
			later = int(emitter.frame)
			counts[int(emitter.mesh.visible_instance_count)] = true
		elif released_at < 0.0: released_at = seconds
		if not captures.is_empty() and seconds >= float(captures[0]):
			_capture(view, "after_%.1fs" % float(captures[0]))
			captures.pop_front()
		if seconds > float(file.frames) / 30.0 + 1.5 and captures.is_empty(): break
	print("INFO: particle frame at clip end %d, last seen %d, released after %.2f s" % [at_clip_end, later, released_at])
	check(not model.playing, "el2: the death clip has ended")
	check(later > at_clip_end + 10, "el2: the sparks keep moving after the death clip ends (frame %d -> %d)" % [at_clip_end, later])
	check(counts.size() > 3, "el2: the spark count changes as they play out (%d different counts)" % counts.size())
	check(released_at > 0.0 and not (emitter.active and is_same(emitter.follow, model)), "el2: the sparks end with their last frame instead of hanging in the air")
	view.settings.values["auto_camera"] = auto_camera
	view.queue_free()
	await process_frame

## Every figure whose one-shot particles outlast their clip (the cases the
## old clip-frame drawing froze): reported, so the shared path is known.
func _census(profile: ELProfile) -> void:
	var effects := ELCombatEffects.new()
	effects.profile = profile
	var models := {}
	for table: String in ["CombatCreatures", "HeroTemplates"]:
		for row: Dictionary in profile.table(table).values():
			if row.has("Model"): models[String(row.Model)] = true
	var longer: Array[String] = []
	for template: String in models:
		var timing := ELModel.animation_table(profile.read("animdb", template + ".adb"))
		for clip: String in ["udeath", "uvictory"]:
			if not timing.has(clip): continue
			var path := effects.figure_particles(template, clip)
			if path.is_empty(): continue
			var file: ELParticleFile = ELCombatEffects._file(profile, path).get("file")
			if file != null and file.loop_end == 0 and file.frames > int(timing[clip].frames) + 1:
				longer.append("%s/%s %d>%d" % [template, clip, file.frames, int(timing[clip].frames) + 1])
	effects.free()
	print("INFO: %s: %d death/victory particle files outlast their clip: %s" % [profile.id, longer.size(), ", ".join(longer)])
	if profile.id == "el2": check(longer.any(func(s: String) -> bool: return s.begins_with("he500/udeath")), "el2 census: the White Lord's death sparks are among them")

## Both originals restart a figure's particles with each idle cycle (the
## idle cycle callback starts the idle clip again): a one-shot idle file
## plays again with every cycle instead of once.
func _idle_cycles() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has("el2"):
		view.queue_free()
		return
	view._start("el2", {"players": [{"faction": "Red"}, {"faction": "Red", "hero": "White Lord I"}]})
	await _idle(view)
	var effects: ELCombatEffects = view.effects
	for side in 2:
		var model: ELModel = view.models[side]
		model.idle_specials = false
		if model.clip != "cidle": model.play("cidle")
		var path := effects.figure_particles(model.template, "cidle")
		if path.is_empty(): continue
		var restarts := [0]
		var last: Variant = effects._figure_emitters.get(model.get_instance_id())
		model.animation_looped.connect(func(_clip: String) -> void: restarts[0] += 1)
		var starts := []
		model.animation_started.connect(func(clip: String) -> void: starts.append(clip))
		var deadline := Time.get_ticks_msec() + 20000
		var renewed := false
		while Time.get_ticks_msec() < deadline and not renewed:
			await process_frame
			var now: Variant = effects._figure_emitters.get(model.get_instance_id())
			if restarts[0] > 0 and now != null and now.active and float(now.elapsed) < 0.5: renewed = true
		print("INFO: side %d %s idle particles %s, %d idle cycles (clip %s, playing %s, frame %.1f of %d, clips started %s)" % [side, model.template, path, restarts[0], model.clip, model.playing, model.frame, model.clip_frames(), str(starts)])
		check(restarts[0] > 0 and renewed, "el2: %s's idle particles start again with the idle cycle" % model.template)
		break
	view.queue_free()
	await process_frame

func _capture(view: Node, label: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	var image := view.get_viewport().get_texture().get_image()
	var file := capture_dir.path_join("issue369_%s.png" % label)
	image.save_png(file)
	print("INFO: saved " + file)
