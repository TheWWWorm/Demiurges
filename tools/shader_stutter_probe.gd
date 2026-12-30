extends SceneTree
## Counts what the renderer compiles while the game is played, frame by frame:
## a map of the second game with its camera moving, then a battle in which both
## heroes cast every spell in turn. For shader stutters: with every look
## prepared at the start, no frame after "START" compiles while drawing.
## --diamanda opens both games' main menus instead, with a cache eviction
## between visits. Use a fresh profile and the bundled desktop scene.
## Not headless: it renders. Point APPDATA at a folder with a copy of
## profiles.json and settings.json for a run with empty shader caches.
##
##   godot --rendering-method forward_plus --path game --script ../tools/shader_stutter_probe.gd -- \
##       --capture=unused.png --capture-after=99999 [--map=e2mission11] [--seconds=20] [--casts=60] [--skip-map] [--skip-battle] [--only=OUS1,SNHG] [--looks]

const SOURCES := {"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, "mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, "draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"special": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION}
var last := {}
var last_usec := 0
var draw_from := 0
var draw_to := 0
var phase := ""
var frames: Array = []
var note := ""
var totals := {}
## Every look drawn (--looks): look -> [phase, node].
var looks := {}
var scanned := 0
## Shaders drawn that are not the prepared objects themselves.
var twins := {}

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--" + name: return "1"
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void: _run.call_deferred()

func _counts() -> Dictionary:
	var result := {}
	for key: String in SOURCES: result[key] = RenderingServer.get_rendering_info(SOURCES[key])
	return result

func _frame() -> void:
	var now := Time.get_ticks_usec()
	var counts := _counts()
	if not phase.is_empty():
		var parts := PackedStringArray()
		for key: String in counts:
			var added := int(counts[key]) - int(last.get(key, 0))
			if added > 0:
				parts.append("%s+%d" % [key, added])
				totals[key] = int(totals.get(key, 0)) + added
		# Where a long frame went: the scripts (up to the draw) or the drawing.
		if now - last_usec > 25000: parts.append("scripts %.0f, drawing %.0f" % [(draw_from - last_usec) / 1000.0, (draw_to - draw_from) / 1000.0])
		frames.append([(now - last_usec) / 1000.0, " ".join(parts), note])
	var before := last
	last = counts
	last_usec = now
	if _arg("looks", "") == "1" and not phase.is_empty():
		scanned += 1
		if scanned % 5 == 0 or counts != before:
			for node: Node in root.find_children("*", "GeometryInstance3D", true, false): _look(node)
			last_usec = Time.get_ticks_usec()

func _look(node: GeometryInstance3D) -> void:
	if not node.is_visible_in_tree(): return
	var mesh: Mesh = null
	var kind := "mesh"
	# A mirrored figure draws with its own pipeline.
	if node.global_transform.basis.determinant() < 0.0: kind = "mirrored"
	if node is MeshInstance3D: mesh = node.mesh
	elif node is MultiMeshInstance3D and node.multimesh != null:
		mesh = node.multimesh.mesh
		kind = "multi%d%s%s" % [node.multimesh.transform_format, "c" if node.multimesh.use_colors else "", "d" if node.multimesh.use_custom_data else ""]
	else:
		looks[node.get_class()] = ["", phase]
		return
	if mesh == null: return
	for surface in mesh.get_surface_count():
		var materials: Array = [node.material_overlay]
		materials.append(node.material_override if node.material_override != null else (node.get_active_material(surface) if node is MeshInstance3D else mesh.surface_get_material(surface)))
		var format := 0
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES: kind += " primitive%d" % mesh.surface_get_primitive_type(surface)
		if mesh is ArrayMesh: format = mesh.surface_get_format(surface) & 0x3bffffff
		elif mesh is PrimitiveMesh: format = 0x1017
		for material: Material in materials:
			if material == null: continue
			var full := "%s | %s format %x%s" % [_describe(material), kind, format, " morph" if mesh is ArrayMesh and mesh.get_blend_shape_count() > 0 else ""]
			if not looks.has(full): looks[full] = [phase, node.get_path().get_concatenated_names().right(60)]

func _describe(material: Material) -> String:
	if material is ShaderMaterial:
		var shader: Shader = material.shader
		if shader == null: return "none"
		# A second Shader object of the same code compiles its pipelines again.
		if not looks.is_empty() and not ELShaderPreparation.knows(shader): twins[shader.code.left(160).replace("\n", " ")] = phase
		return "S " + (shader.resource_path.get_file() if not shader.resource_path.is_empty() else "code %x %s" % [shader.code.hash(), shader.code.left(90).replace("\n", " ")])
	var parts := PackedStringArray()
	var plain := StandardMaterial3D.new()
	for property: Dictionary in material.get_property_list():
		if not int(property.usage) & PROPERTY_USAGE_STORAGE or not property.type in [TYPE_BOOL, TYPE_INT] or property.name.begins_with("metadata/") or property.name in ["render_priority", "resource_local_to_scene"]: continue
		if material.get(property.name) != plain.get(property.name): parts.append("%s=%s" % [property.name, material.get(property.name)])
	return "M " + ",".join(parts)

func _begin(name: String) -> void:
	frames = []
	totals = {}
	phase = name
	last = _counts()
	last_usec = Time.get_ticks_usec()

func _end() -> void:
	var name := phase
	phase = ""
	var sorted := frames.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var over := [0, 0, 0]
	for frame: Array in frames:
		for i in 3: over[i] += 1 if frame[0] > [25.0, 50.0, 100.0][i] else 0
	print("PHASE %s: %d frames, over 25/50/100 ms: %s, compiled %s" % [name, frames.size(), over, totals])
	for frame: Array in sorted.slice(0, 12): print("   %.1f ms %s [%s]" % frame)

func _run() -> void:
	var opened := Time.get_ticks_msec()
	var scene: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 10: await process_frame
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	process_frame.connect(_frame)
	RenderingServer.frame_pre_draw.connect(func() -> void: draw_from = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: draw_to = Time.get_ticks_usec())
	# What the launched game prepares before its menu can be left.
	var preparing := Time.get_ticks_msec()
	await scene._prepare_shaders()
	print("PREPARED in %d ms" % (Time.get_ticks_msec() - preparing))
	print("START after %d ms on %s, compiled so far %s" % [Time.get_ticks_msec() - opened, RenderingServer.get_video_adapter_name(), _counts()])
	if not _arg("diamanda", "").is_empty():
		var failed := false
		var prepared := ELFrontMenu.DIAMANDA_STAGE._programs.values()
		for edition in ["el2", "el1"]:
			_begin("Diamanda " + edition)
			if not scene._show_front_menu():
				quit(1)
				return
			var menu: ELFrontMenu = scene.front_menu
			if menu.edition != edition: menu.use_edition(edition)
			menu.show_screen("main")
			for i in 1800:
				await process_frame
				if is_instance_valid(menu._diamanda_stage) and menu._diamanda_stage.ready_to_show(): break
			if not is_instance_valid(menu._diamanda_stage) or not menu._diamanda_stage.ready_to_show():
				printerr("Live figure did not appear")
				quit(1)
				return
			for i in 65: await process_frame
			_end()
			var display := menu._diamanda_stage.get_node("LiveHeroViewport") as TextureRect
			if (display.material as ShaderMaterial).shader not in prepared:
				printerr("Live menu display shader was not prepared at startup")
				failed = true
			if int(totals.get("draw", 0)) > 0: failed = true
			menu.show_screen("single")
			await create_timer(2.0).timeout
			if ELFrontMenu.DIAMANDA_STAGE._cached_scene != null:
				printerr("The menu kept the figure after leaving")
				failed = true
		quit(1 if failed else 0)
		return
	var seconds := float(_arg("seconds", "15"))
	var profile: ELProfile = scene.profiles["el2"]
	if _arg("skip-map", "").is_empty():
		var wanted := _arg("map", "e2mission11")
		var entry := {}
		for found: Dictionary in ELSingleScenario.maps(profile):
			if str(found.id).to_lower().ends_with(wanted): entry = found
		_begin("map opening")
		await scene._begin_campaign("el2", ELSingleScenario.scenario(entry), 1)
		for i in 5: await process_frame
		_end()
		var view: Node = scene.campaign_view
		_begin("map")
		var began := Time.get_ticks_msec()
		view.following = -1
		var from: Vector3 = view.target
		while Time.get_ticks_msec() - began < seconds * 1000.0:
			var t := (Time.get_ticks_msec() - began) / 1000.0
			view.target = from + Vector3(sin(t * 0.7) * 25.0, 0, (1.0 - cos(t * 0.5)) * 25.0)
			await process_frame
		_end()
		scene.queue_free()
		await process_frame
		scene = load("res://scenes/duel.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
		for i in 10: await process_frame
		Engine.max_fps = 0
	if _arg("skip-battle", "").is_empty(): await _battle(scene, int(_arg("casts", "60")))
	if not looks.is_empty():
		var drawn := looks
		looks = {}
		for node in ELShaderPreparation.looks(scene.settings):
			root.add_child(node)
			_look(node)
			node.queue_free()
		for code: String in twins: print("NOT THE PREPARED OBJECT: ", twins[code], " | ", code)
		var missing := 0
		for key: String in drawn:
			if looks.has(key): continue
			missing += 1
			print("NOT PREPARED: %s | %s" % [key, drawn[key]])
		print("LOOKS: %d drawn, %d of them not prepared" % [drawn.size(), missing])
	quit()

func _battle(view: Node, casts: int) -> void:
	_begin("battle opening")
	view._start("el2", {}, null, int(_arg("seed", "7")))
	for i in 5: await process_frame
	_end()
	var duel: ELDuel = view.duel
	var spells: Array = view.profile.table("CombatSpells").keys()
	spells.sort()
	if not _arg("only", "").is_empty(): spells = Array(_arg("only", "").split(","))
	var step := maxi(1, spells.size() / maxi(1, casts))
	# The battle's warm-up decodes only what the decks hold: give it the
	# spells cast here, or their decoding would read as stutters.
	var deck: Array = duel.heroes[0].deck.duplicate()
	for i in range(0, spells.size(), step): duel.heroes[0].deck.append(spells[i])
	var warmup: ELBattleWarmup = ELBattleWarmup.new()
	view.stage.add_child(warmup)
	warmup.blood = view.blood
	warmup.arena = view.arena
	_begin("battle warm-up")
	warmup.begin(view.profile, duel, view.models, view.effects, view.battle_audio)
	duel.heroes[0].deck = deck
	var began := Time.get_ticks_msec()
	while warmup.finished_at < 0 and Time.get_ticks_msec() - began < 40000: await process_frame
	_end()
	print("warm-up took %d ms" % (Time.get_ticks_msec() - began))
	_begin("battle")
	for i in range(0, spells.size(), step):
		var side := (i / step) % 2
		for each in 2:
			duel.heroes[each].health = 500
			duel.heroes[each].maximum = 500
			duel.heroes[each].mana = 60
		if duel.phase == ELDuel.Phase.FINISHED: break
		note = str(spells[i])
		var cast_at := Time.get_ticks_usec()
		if duel.is_summon(spells[i]):
			if duel.creatures.size() < 10: duel.cast_free(side, spells[i], [], false)
		else:
			var targets: Array = [1 - side]
			if not duel.cast_free(side, spells[i], targets, false) and not duel.creatures.is_empty():
				if not duel.cast_free(side, spells[i], [duel.creatures.keys()[0]], false): duel.cast_free(side, spells[i], [], false)
		# The rules' own share of the frame, which is no fault of the drawing.
		note += " rules %.0f ms" % ((Time.get_ticks_usec() - cast_at) / 1000.0)
		var now := Time.get_ticks_msec()
		while Time.get_ticks_msec() - now < int(_arg("each", "700")): await process_frame
	_end()
