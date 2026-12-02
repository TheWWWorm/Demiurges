extends SceneTree
## Installed-art regressions: every rotated scenery footprint stays off the
## road; the full caught sequence clears obstacles and the ground; standalone
## audio uses both editions' original files and respects volume/lifetime.
## godot --headless --path game --script ../tools/lane_runner_presentation_check.gd
## A windowed run with -- --shots=<folder> also saves the four lands and the fall.

var failures: Array[String] = []
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	if DisplayServer.get_name() == "headless": shots = ""
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	root.size = Vector2i(1280, 720)
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else {}
	for edition: String in ["el1", "el2"]:
		if not paths is Dictionary or not paths.has(edition):
			print("SKIP: no installed files for ", edition)
			continue
		var profile := ELProfile.new()
		check(profile.mount(edition, paths[edition]), edition + ": installed files mount")
		if profile.error.is_empty(): await _edition(profile)
	print("LANE RUNNER PRESENTATION: %d failure(s)" % failures.size())
	await create_timer(0.1).timeout
	quit(0 if failures.is_empty() else 1)

func _edition(profile: ELProfile) -> void:
	var screen := ELLaneRunnerScreen.new()
	root.add_child(screen)
	screen.open(profile, {"music": 0.6, "effects": 0.7})
	screen.set_process(false)
	var runner := screen.runner
	runner._world.process_mode = Node.PROCESS_MODE_DISABLED
	runner.set_pixels(Vector2(1280, 720))
	for i in 12:
		runner.build_some(true)
		runner._show(0.0)
	check(not runner.building(), profile.id + ": original art finishes building")
	_scenery(runner, profile.id)
	_audio(screen, profile.id)
	for z in ELLaneRunner.ZONES.size():
		runner.restart(false, z)
		runner.phase = ELLaneRunner.Phase.RUN
		runner.phase_age = 5.0
		runner.travel_to(65.0)
		for i in 8:
			runner.build_some(true)
			runner._show(1.0 / 60.0)
		await _shot(screen, "%s_land_%d" % [profile.id, z])
	await _caught(runner, screen, profile.id)
	var audio := screen.audio
	screen.close()
	var stopped := true
	for player: AudioStreamPlayer in audio.music + audio.voices.values():
		stopped = stopped and not player.playing and player.stream == null
	check(stopped, profile.id + ": closing immediately stops and releases all runner audio")
	await process_frame
	check(not is_instance_valid(audio), profile.id + ": closing frees the audio host")

func _scenery(runner: ELLaneRunner, edition: String) -> void:
	var count := 0
	var intrusions: Array[String] = []
	for key: String in runner._templates:
		if not key.begins_with("s|") or runner._templates[key] == null: continue
		var band: Dictionary = ELLaneRunner.BANDS[int(key.split("|")[1])]
		var node := runner._acquire(key)
		node.visible = true
		for turn in 8:
			for scale_factor: float in [0.5, 1.0]:
				for side: float in [-1.0, 1.0]:
					node.rotation.y = float(turn) * TAU / 8.0
					node.scale = Vector3.ONE * scale_factor
					var slot := {"node": node, "side": side, "x": side * float(band.x[0])}
					runner._keep_off_road(slot)
					node.position = Vector3(slot.x, 0, 0)
					# No character-sized fallback for very flat terrain pieces.
					var actual := _mesh_bounds(node)
					var edge := actual.position.x if side > 0 else -actual.end.x
					if edge < ELLaneRunner.SCENERY_EDGE - 0.001: intrusions.append(key)
					count += 1
		runner._release({"node": node, "art": key})
	check(count > 0 and intrusions.is_empty(), "%s: %d rotated/scaled original scenery placements clear the shoulder (%s)" % [edition, count, intrusions.slice(0, 5)])

func _mesh_bounds(node: Node3D) -> AABB:
	var box := AABB()
	var found := false
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null: continue
		var part: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		box = box.merge(part) if found else part
		found = true
	return box

func _audio(screen: ELLaneRunnerScreen, edition: String) -> void:
	var audio := screen.audio
	var runner := screen.runner
	check(audio != null and audio.tracks.size() == 4 and audio.tracks.all(func(track): return track != null and track.get_length() > 0.0), edition + ": all four original combat themes load")
	var missing: Array[String] = []
	for key: String in ["GBBR/hit", "GBBR/death", "GBBR/tap", "GBBR/untap", "ORGD/attack", "pickup"]:
		if audio.sounds.get(key) == null: missing.append(key)
	for key: String in audio.steps:
		if audio.steps[key].is_empty(): missing.append(key)
	check(missing.is_empty() and audio.steps.size() == 6, edition + ": original creature cues, mana and terrain footfalls load " + str(missing))
	runner.restart(false, 0)
	var random_state := runner.rng.state
	audio._footfall("crun", "GBBR")
	check(audio.voices.hero_steps.playing, edition + ": an original run event plays a footfall")
	runner.press(KEY_UP)
	check(audio.voices.move.playing and not audio.voices.hero_steps.playing, edition + ": jumping plays its cue and stops grounded footsteps")
	audio._footfall("crun", "GBBR")
	check(not audio.voices.hero_steps.playing, edition + ": no footsteps while airborne")
	runner.press(KEY_DOWN)
	check(audio.voices.move.stream == audio.sounds["GBBR/tap"], edition + ": duck uses the Gibberling's original tap cue")
	runner.action.emit(&"pickup")
	check(audio.voices.pickup.playing and runner.rng.state == random_state, edition + ": pickup audio leaves gameplay randomness untouched")
	audio.apply_volumes({"music": 0.0, "effects": 0.0})
	var muted := true
	for player: AudioStreamPlayer in audio.music + audio.voices.values(): muted = muted and player.volume_db <= -80.0
	check(muted, edition + ": saved music and effects mute every audio channel")
	audio.apply_volumes({"music": 0.6, "effects": 0.7})
	audio._process(1.0)
	var old_player := audio.music[audio._current]
	var old_stream := old_player.stream
	runner.restart(false, 0)
	check(audio.music[audio._current].stream == old_stream and audio.music[audio._current] == old_player, edition + ": restarting in the same land keeps the playing music")
	runner.travel_to(ELLaneRunner.ZONE_LENGTH + 1.0)
	audio._process(0.2)
	check(audio._track == "co_Blue01" and audio.music[audio._current].playing and old_player.playing, edition + ": crossing lands crossfades original themes")
	audio._process(1.0)
	check(not old_player.playing, edition + ": the old theme stops after its fade")
	runner.set_active(false)
	audio._process(0.1)
	check(audio.music[audio._current].stream_paused, edition + ": inactive runners pause their audio")
	runner.set_active(true)

func _caught(runner: ELLaneRunner, screen: ELLaneRunnerScreen, edition: String) -> void:
	var collisions: Array[String] = []
	var grounded := true
	var camera_clear := true
	var frames := 0
	for kind: String in ["low", "high", "block"]:
		for lane in [-1, 0, 1]:
			runner.restart(false, 0)
			runner.phase = ELLaneRunner.Phase.RUN
			runner.phase_age = 5.0
			runner.lane = lane
			runner.lane_x = lane * ELLaneRunner.LANE_WIDTH + (0.25 if lane == 0 else 0.0)
			runner.speed = ELLaneRunner.MAX_SPEED
			for entry: Dictionary in runner.obstacles: runner._release(entry)
			runner.obstacles.clear()
			runner._add_obstacle(0.5, lane, kind)
			# The spread arms must clear an adjacent obstacle too.
			runner._add_obstacle(0.5, lane + (1 if lane < 1 else -1), "block")
			runner._orc_holder.position = Vector3(lane, 0, ELLaneRunner.CHASE_BACK)
			runner.step(0.1)
			check(runner.phase == ELLaneRunner.Phase.OVER and runner._hero.clip == "uhit" and not runner._orc_attacking, "%s: %s lane %d starts a recoil before the fall and catch" % [edition, kind, lane])
			for f in 138:
				var hero := ELCombatWatch.bounds(runner._hero)
				grounded = grounded and hero.position.y >= -0.001
				camera_clear = camera_clear and absf(runner.camera.position.x) < ELLaneRunner.SCENERY_EDGE - 0.1
				for entry: Dictionary in runner.obstacles:
					if hero.intersects(runner._obstacle_bounds(entry)): collisions.append("%s/%d frame %d" % [kind, lane, f])
				if kind == "block" and lane == 0 and f in [0, 16, 48, 84, 132]: await _shot(screen, "%s_caught_%03d" % [edition, f])
				frames += 1
				runner.step(1.0 / 60.0)
				runner._orc._process(1.0 / 60.0)
			check(runner._falling and runner._orc_attacking and not runner._hero.playing, "%s: %s lane %d finishes the fall and orc catch" % [edition, kind, lane])
	check(collisions.is_empty(), "%s: %d caught frames clear obstacles, including adjacent lanes (%s)" % [edition, frames, collisions.slice(0, 5)])
	check(grounded, edition + ": the complete hit and death poses stay above the road")
	check(camera_clear, edition + ": the caught camera stays clear of roadside scenery in every lane")
	runner.restart(false, 0)
	check(runner._hero.clip == "crun" and runner._hero.is_processing() and runner._hero_holder.position == Vector3.ZERO, edition + ": restart restores running and removes the recoil offset")

func _shot(screen: ELLaneRunnerScreen, name: String) -> void:
	if shots.is_empty(): return
	screen.picture.queue_redraw()
	screen.runner.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))
