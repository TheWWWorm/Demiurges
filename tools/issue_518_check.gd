extends SceneTree
## Check the pose, count and placement of the particles carried by the
## Pale Zealot and the 3/4 Pale Scourge in a live second-game battle.
## godot --headless --fixed-fps 60 --path game --script ../tools/issue_518_check.gd
## With the original installation in user://profiles.json. Windowed with
## -- --shots=<folder> checks the uploaded particles and saves frames too.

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
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has("el2"):
		print("SKIP: no second-game installation")
		quit(0)
		return
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	view.settings.values.auto_camera = false
	view.settings.values.hide_cast = false
	view._start("el2", {"players": [{"faction": "Blue"}, {"faction": "Red"}]})
	view.ai_clock = -1000.0
	var duel: ELDuel = view.duel
	var side := duel.active_side()
	duel.heroes[side].channels = 3
	duel.heroes[side].mana = 80
	var rhino := duel.next_id
	duel._summon(side, "SMTG")
	var reaper := duel.next_id
	duel._summon(side, "OUD1")
	for frame in 600:
		await process_frame
		if view._arrivals.is_empty() and not view._shown_held() and view.models.has(rhino) and view.models.has(reaper): break
	if not view.models.has(rhino) or not view.models.has(reaper):
		check(false, "both creatures stand on the board")
		quit(1)
		return
	var zealot: ELModel = view.models[rhino]
	var scourge: ELModel = view.models[reaper]
	zealot.idle_specials = false
	scourge.idle_specials = false
	duel.creatures[rhino].sick = false
	duel.creatures[rhino].resting = false
	duel.plane_change(rhino, false)
	for frame in 5: await process_frame
	view.effects.finish_transients()
	zealot.play("cidle")
	await _watch(view, zealot, "cidle", [66, 84], true)
	zealot.speed = 1.5
	for variant in zealot.special_count():
		var clip := "cspecial%d" % (variant + 1)
		zealot._special_next = clip
		zealot._play_special()
		await _watch(view, zealot, clip, [60], false)
	zealot.speed = 1.0
	scourge.play("ctapidle")
	await _watch(view, scourge, "ctapidle", [39], true)
	check(duel.use_ability(reaper, "fiendish") and not duel.in_plane(reaper), "the 3/4 creature manifests")
	await _watch(view, scourge, "uinstant", [62, 82, 114], false)
	print("ISSUE 518: %d failure(s)" % failures)
	quit(0 if failures == 0 else 1)

func _watch(view: Node, model: ELModel, clip: String, marks: Array, wraps: bool) -> void:
	var heading := Vector3(-model.position.x, 0.0, -model.position.z).normalized()
	var eye := model.position + heading * 5.0 + heading.cross(Vector3.UP) * -6.5 + Vector3.UP * 4.5
	view.camera.look_at_from_position(eye, model.position + Vector3.UP * 1.7)
	var label := "%s %s" % [model.template, clip]
	var seen := 0
	var late := 0
	var extra := 0
	var displaced := 0
	var previous := -1
	var wrapped := false
	var uploaded := true
	for tick in 1200:
		await process_frame
		if model.clip != clip:
			if seen > 0: break
			continue
		var emitter: Dictionary = view.effects._figure_emitters.get(model.get_instance_id(), {})
		if emitter.is_empty() or not emitter.active or not is_same(emitter.follow, model): break
		var file: ELParticleFile = emitter.entry.file
		var frame := int(model.frame)
		if previous > frame: wrapped = true
		previous = frame
		seen += 1
		if frame != int(emitter.frame): late += 1
		var expected := file.starts[frame + 1] - file.starts[frame]
		var mesh: MultiMesh = emitter.mesh
		extra = maxi(extra, absi(mesh.visible_instance_count - expected))
		if not emitter.node.global_transform.is_equal_approx(model.global_transform): displaced += 1
		if not marks.is_empty() and frame >= marks.front():
			marks.pop_front()
			if DisplayServer.get_name() != "headless":
				uploaded = uploaded and _positions_match(mesh, file, frame)
				if not shots.is_empty():
					var name := "%s-%s-%03d.png" % [model.template, clip, frame]
					root.get_texture().get_image().save_png(shots.path_join(name))
		if wrapped: break
	check(marks.is_empty() and wrapped == wraps, label + " reaches the late poses and ends or wraps as authored")
	check(seen > 0 and late == 0 and displaced == 0, "%s follows the pose (%d of %d ticks out of sync, %d displaced)" % [label, late, seen, displaced])
	check(seen > 0 and extra == 0, "%s draws one glow per particle (maximum count error %d)" % [label, extra])
	if DisplayServer.get_name() != "headless": check(uploaded, label + " uploads the current pose only")

func _positions_match(mesh: MultiMesh, file: ELParticleFile, frame: int) -> bool:
	var first := file.starts[frame]
	if mesh.visible_instance_count != file.starts[frame + 1] - first: return false
	for index in mesh.visible_instance_count:
		var p := (first + index) * 3
		var at := Vector3(file.positions[p], file.positions[p + 2], -file.positions[p + 1])
		if not mesh.get_instance_transform(index).origin.is_equal_approx(at): return false
	return true
