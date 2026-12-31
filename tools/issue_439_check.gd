extends SceneTree
## Player report #439 (second game): after an enemy hero or creature died in
## a duel, the glow of its death replayed over and over while the figure
## itself lay still on the ground.
##
## Most heroes' death particles (CreaturesPFX/he201/death.pfx and others) are
## cyclic files whose loop ends at the death clip's last frame. The second
## game sets a figure's particle frame from its clip frame each tick, so they
## stop with the clip; the remake ran them on their own clock and cycled them
## until a next clip that never comes for a fallen figure. A one-shot clip's
## end now starts no further cycle: the running ones play out and the
## particles are released. Looping clips (idle) still cycle (issue_369_check).
##
##   godot --headless --path game --script ../tools/issue_439_check.gd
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
	if paths is not Dictionary or not paths.has("el2"):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	await _fallen_hero()
	print("ISSUE 439: %d failure(s)" % fails)
	quit(fails)

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

## A hero template whose death particles are a cyclic file.
static func _cyclic_death_hero(profile: ELProfile, effects: ELCombatEffects) -> String:
	var names: Array = profile.table("HeroTemplates").keys()
	names.sort()
	for preferred: String in ["he201", "he205", ""]:
		for name: String in names:
			var model := String(profile.table("HeroTemplates")[name].get("Model", ""))
			if model.is_empty() or (not preferred.is_empty() and model != preferred): continue
			var path := effects.figure_particles(model, "udeath")
			if path.is_empty(): continue
			var file: ELParticleFile = ELCombatEffects._file(profile, path).get("file")
			if file != null and file.loop_end > 0: return name
	return ""

func _fallen_hero() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has("el2"):
		print("SKIP: el2 files could not be mounted")
		view.queue_free()
		return
	var probe := ELCombatEffects.new()
	probe.profile = view.profiles.el2
	var hero := _cyclic_death_hero(view.profiles.el2, probe)
	var faction := String(view.profiles.el2.table("HeroTemplates").get(hero, {}).get("Race", "Red"))
	probe.free()
	check(not hero.is_empty(), "el2: a hero with cyclic death particles (%s)" % hero)
	if hero.is_empty():
		view.queue_free()
		return
	var options := {"players": [{"faction": "Red"}, {"faction": "Red", "hero": hero}]}
	if ELCatalog.faction_known(view.profiles.el2, faction): options.players[1] = {"faction": faction, "hero": hero}
	view._start("el2", options)
	await _idle(view)
	var duel: ELDuel = view.duel
	check(duel != null and duel.heroes[1].template == hero and view.models.has(1), "el2: %s stands as the second side" % hero)
	if duel == null or not view.models.has(1):
		view.queue_free()
		return
	var model: ELModel = view.models[1]
	var effects: ELCombatEffects = view.effects
	var path := effects.figure_particles(model.template, "udeath")
	var file: ELParticleFile = effects._file(view.profile, path).get("file")
	print("INFO: %s (%s): %s, %d particle frames, loop end %d, death clip %d frames" % [hero, model.template, path, file.frames, file.loop_end, model.clip_frames() if model.clip == "udeath" else roundi(model.clip_seconds("udeath") * 30.0) + 1])
	# A hit clip ending hands over to the next clip at once: that clip's
	# particles are new and are not cut short.
	model.play("uhit")
	for i in 600:
		view.ai_clock = -1000.0
		await process_frame
		if model.clip != "uhit": break
	var next: Variant = effects._figure_emitters.get(model.get_instance_id())
	var next_path := effects.figure_particles(model.template, model.clip)
	print("INFO: after the hit: clip %s, particles %s" % [model.clip, next_path])
	check(model.clip != "uhit" and model.playing, "el2: the hit clip hands over to the next clip")
	check(next == null or not next.active or (is_same(next.follow, model) and next.loop == (next.entry.file.loop_end > 0)),
		"el2: the next clip's particles follow the hero with their own loop setting")
	duel.heroes[1].health = 1
	duel._damage(1, 5)
	duel._check_winner()
	var emitter: Dictionary = {}
	for i in 1200:
		view.ai_clock = -1000.0
		await process_frame
		emitter = effects._figure_emitters.get(model.get_instance_id(), {})
		if model.clip == "udeath" and not emitter.is_empty(): break
	check(model.clip == "udeath" and not emitter.is_empty() and emitter.active and emitter.loop, "el2: the fallen hero's death clip starts its cyclic particles")
	if emitter.is_empty():
		view.queue_free()
		return
	var shown_during := 0
	while model.playing and model.clip == "udeath":
		await process_frame
		if emitter.active and is_same(emitter.follow, model): shown_during = maxi(shown_during, int(emitter.mesh.visible_instance_count))
	check(shown_during > 0, "el2: the death particles show while the death clip plays (up to %d)" % shown_during)
	# After the clip: the running cycle plays out, then nothing for seconds.
	var seconds := 0.0
	var released_at := -1.0
	var shown_after_release := 0
	var frame_seen := -1
	while seconds < float(file.frames) / 30.0 + 4.0:
		await process_frame
		seconds += view.get_process_delta_time()
		var live: bool = emitter.active and is_same(emitter.follow, model)
		if live: frame_seen = int(emitter.frame)
		elif released_at < 0.0: released_at = seconds
		var current: Variant = effects._figure_emitters.get(model.get_instance_id())
		if released_at >= 0.0 and current != null and current.active and is_same(current.follow, model):
			shown_after_release = maxi(shown_after_release, int(current.mesh.visible_instance_count))
	print("INFO: clip %s playing %s, last particle frame %d, released %.2f s after the clip" % [model.clip, model.playing, frame_seen, released_at])
	check(model.clip == "udeath" and not model.playing, "el2: the fallen hero holds the death clip's last frame")
	check(released_at >= 0.0 and released_at <= float(file.frames) / 30.0 + 0.5, "el2: the death particles end once their running cycle has played out (%.2f s)" % released_at)
	check(frame_seen < file.frames + file.loop_end, "el2: no second death cycle starts after the clip (last frame %d)" % frame_seen)
	check(shown_after_release == 0, "el2: no death glow replays over the fallen hero")
	view.queue_free()
	await process_frame
