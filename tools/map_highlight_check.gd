extends SceneTree
## Hold-Alt map highlight (ELMapHighlight): opens a first- and a second-game
## map, checks which objects light (heroes, creatures, usable buildings and
## pickups; never scenery or fogged objects), saves frames without and with
## the highlight, and checks that letting go restores every overlay.
## Not headless: it renders.
##
##   godot --path game --resolution 1280x720 --script ../tools/map_highlight_check.gd -- \
##       --capture=<unused.png> --capture-after=99999 --shots=<folder>

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS: " + label)
	else:
		failures += 1
		print("FAIL: " + label)

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void: _run.call_deferred()

func _shot(name: String) -> void:
	var folder := _arg("shots", "")
	await RenderingServer.frame_post_draw
	if folder.is_empty(): return
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("frame ", folder.path_join(name + ".png"))

func _run() -> void:
	var scene: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 5: await process_frame
	if scene.profiles.has("el1"):
		await scene._begin_campaign("el1", {"file_name": "mmission05", "player": 1, "ai": {}}, 1)
		await _map(scene, "el1")
	else: print("SKIP: Etherlords I is not installed")
	if scene.profiles.has("el2"):
		var entry := {}
		for found: Dictionary in ELSingleScenario.maps(scene.profiles["el2"]):
			if str(found.id).to_lower().ends_with("e2mission11"): entry = found
		if not entry.is_empty():
			await scene._begin_campaign("el2", ELSingleScenario.scenario(entry), 1)
			await _map(scene, "el2")
	else: print("SKIP: Etherlords II is not installed")
	print("MAP HIGHLIGHT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _map(scene: Node, edition: String) -> void:
	var view: Node = scene.campaign_view
	if view == null:
		check(false, edition + ": the map opened")
		return
	for i in 30: await process_frame
	var state: ELAdventureSession = view.state
	var lit := []
	var scenery := 0
	var figures := 0
	var buildings := 0
	for id: int in state.objects:
		var item: Dictionary = state.objects[id]
		if item.get("group") == "terrain_objects":
			scenery += 1
			check(not view.highlightable(item), edition + ": scenery %d is not lit" % id) if scenery <= 3 else null
			continue
		if view.highlightable(item):
			lit.append(id)
			if item.get("type") in ["hero", "monster"]: figures += 1
			else: buildings += 1
		elif item.get("alive", false) and item.get("type") == "hero" and not view._fogged(item) and item.get("visible", false) and item.get("placed", true) and not item.get("fortified", false):
			check(false, edition + ": hero %d should be lit" % id)
	check(figures > 0 and (buildings > 0 or edition == "el2"), edition + ": figures (%d) and buildings (%d) light" % [figures, buildings])
	check(scenery > 0, edition + ": the map has scenery to leave dark (%d)" % scenery)
	await _shot(edition + "-plain")
	# The real key when the window has focus; otherwise the same hold the
	# view offers for checks.
	var focused := DisplayServer.window_is_focused()
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.physical_keycode = KEY_ALT
	alt.pressed = true
	if focused: Input.parse_input_event(alt)
	else: view.highlight_forced = true
	for i in 4: await process_frame
	if view._cursor_modal():
		check(view.highlight._shown.is_empty(), edition + ": a modal window keeps the map dark")
	else:
		check(view.highlight._shown.size() == lit.size(), edition + ": holding Alt lights %d of %d objects" % [view.highlight._shown.size(), lit.size()])
		var overlays := 0
		var copies := 0
		for id: int in lit:
			for entry: Variant in view.highlight._shown.get(id, []):
				if entry is Array: overlays += 1
				else: copies += 1
		check(overlays + copies > 0, edition + ": lit objects get overlays (%d) or glowing copies (%d)" % [overlays, copies])
		await _shot(edition + "-alt")
	alt = alt.duplicate()
	alt.pressed = false
	if focused: Input.parse_input_event(alt)
	view.highlight_forced = false
	for i in 3: await process_frame
	check(view.highlight._shown.is_empty(), edition + ": releasing Alt clears the highlight")
	var left := 0
	for model: Node in view.world.object_models.values():
		if not is_instance_valid(model): continue
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var overlay := (node as MeshInstance3D).material_overlay as ShaderMaterial
			if overlay != null and overlay.shader == ELMapHighlight.SHADER: left += 1
	check(left == 0 and _all_freed(view.highlight), edition + ": letting go restores every part (%d overlays left)" % left)

func _all_freed(node: Node) -> bool:
	for child in node.get_children():
		if not child.is_queued_for_deletion(): return false
	return true
