extends SceneTree
## Renders one still scene (--scene=battle or map) while only the camera
## slides or the sun turns a hair each frame, and saves every frame under
## --out. A stable shadow changes smoothly from one picture to the next; a
## shimmering one flickers (tools/shadow_stability.py measures it). One run
## compares many settings (game first, as the others change its setup): --tries="now;soft:quality=4,blur=1.2;none:shadows=0"
## with shadows, quality (0..5), blur, atlas, depth32, splits (2 or 4),
## split1..3, reach, steady (ELShadowGrid); each also prints the renderer's GPU time. Further:
## --arena= --map= --zoom= --frames= --moves=camera,sun --yaw=

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--" + name: return "1"
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 10: await process_frame
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var profile: ELProfile = scene.profiles["el2"]
	var camera: Camera3D
	var sun: DirectionalLight3D
	if _arg("scene", "battle") == "battle":
		scene._start("el2", {"arena": _arg("arena", "Red.001")}, null, int(_arg("seed", "7")))
		for i in 5: await process_frame
		for card: String in ["GBIN", "WKHR", "BHMO", "SLWL"]:
			for side in 2: scene.duel.cast_free(side, card, [], false)
		await create_timer(12.0).timeout
		camera = scene.camera
		sun = scene.arena.light
	else:
		var entry := {}
		for found: Dictionary in ELSingleScenario.maps(profile):
			if str(found.id).to_lower().ends_with(_arg("map", "e2mission11")): entry = found
		await scene._begin_campaign("el2", ELSingleScenario.scenario(entry), 1)
		var view: Node = scene.campaign_view
		view.following = -1
		if not _arg("zoom", "").is_empty(): view.zoom = float(_arg("zoom", ""))
		await create_timer(5.0).timeout
		camera = view.camera
		sun = view.world.sun
	# Whether the running game holds the grid: how far the place it is held at
	# strays from the texels, in texels, over a second of turning sun.
	var strays := 0.0
	for i in 60:
		await process_frame
		var step := ELShadowGrid.fit(sun, camera) * 0.5
		var along := sun.global_basis.x.dot(ELShadowGrid.focus(camera)) / (step * 2.0)
		strays = maxf(strays, absf(along - roundf(along)) * 2.0)
	print("LIVE: the grid strays %.3f texels" % strays)
	# Everything stands still: only what this probe moves changes the picture.
	paused = true
	for node: Node in root.find_children("*", "", true, false): node.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in root.find_children("*", "CanvasLayer", true, false): node.visible = false
	for node: Node in root.find_children("*", "Control", true, false): node.visible = false
	print("SUN height %.2f energy %.2f reach %.0f splits %s blur %.2f, camera at %s fov %.0f" % [sun.basis.z.y, sun.light_energy, sun.directional_shadow_max_distance, sun.directional_shadow_mode, sun.shadow_blur, camera.global_position, camera.fov])
	# The clock may stand at any hour: a fixed, slanting one for all runs.
	sun.global_basis = Basis(Vector3.UP, deg_to_rad(float(_arg("yaw", "0")))) * Basis.looking_at(Vector3(0.55, -0.75, -0.35).normalized())
	sun.visible = true
	sun.light_energy = maxf(sun.light_energy, 0.85)
	sun.shadow_opacity = 1.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var from := camera.global_position
	var turned := sun.global_basis
	var usual := {"shadow_enabled": true, "shadow_blur": sun.shadow_blur, "directional_shadow_mode": sun.directional_shadow_mode, "directional_shadow_split_1": sun.directional_shadow_split_1,
		"directional_shadow_split_2": sun.directional_shadow_split_2, "directional_shadow_split_3": sun.directional_shadow_split_3, "directional_shadow_max_distance": float(_arg("reach", "0")) if _arg("reach", "0") != "0" else sun.directional_shadow_max_distance}
	for each: String in _arg("tries", "now").split(";"):
		var name := each.get_slice(":", 0)
		var wanted := {}
		if each.contains(":"):
			for pair: String in each.get_slice(":", 1).split(","): wanted[pair.get_slice("=", 0)] = float(pair.get_slice("=", 1))
		for key: String in usual: sun.set(key, usual[key])
		sun.shadow_enabled = wanted.get("shadows", 1.0) > 0.0
		sun.shadow_blur = wanted.get("blur", sun.shadow_blur)
		sun.directional_shadow_max_distance = wanted.get("reach", sun.directional_shadow_max_distance)
		if wanted.has("splits"): sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if wanted.splits == 4.0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		for split in [1, 2, 3]:
			if wanted.has("split%d" % split): sun.set("directional_shadow_split_%d" % split, wanted["split%d" % split])
		# "game": as the game itself set it up.
		if name != "game":
			RenderingServer.directional_soft_shadow_filter_set_quality(int(wanted.get("quality", 2.0)))
			RenderingServer.directional_shadow_atlas_set_size(int(wanted.get("atlas", 4096.0)), wanted.get("depth32", 0.0) == 0.0)
		if name != "game": ELShadowGrid.atlas = int(wanted.get("atlas", 4096.0))
		if wanted.get("steady", 0.0) > 0.0:
			sun.global_basis = ELShadowGrid.steady(sun, turned, camera)
			print("  held at %s, splits %.3f %.3f %.3f, reach %.1f, lean %.4f degrees" % [ELShadowGrid.focus(camera), sun.directional_shadow_split_1, sun.directional_shadow_split_2, sun.directional_shadow_split_3, sun.directional_shadow_max_distance, rad_to_deg(sun.global_basis.z.angle_to(turned.z))])
		for i in 20: await process_frame
		var gpu := 0.0
		for i in 60:
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()) / 60.0
		print("TRY %s: GPU %.2f ms" % [name, gpu])
		for move: String in _arg("moves", "camera,sun").split(","):
			var folder := _arg("out", "").path_join(name + "-" + move)
			DirAccess.make_dir_recursive_absolute(folder)
			for i in int(_arg("frames", "10")):
				# About a third of a pixel, or a frame of the fastest sun, at a time.
				if move == "camera": camera.global_position = from + camera.global_basis.x * 0.006 * i + camera.global_basis.y * 0.0023 * i
				else: sun.global_basis = Basis(Vector3.UP, deg_to_rad(0.03) * i) * turned
				if wanted.get("steady", 0.0) > 0.0: sun.global_basis = ELShadowGrid.steady(sun, sun.global_basis, camera)
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(folder.path_join("%02d.png" % i))
			camera.global_position = from
			sun.global_basis = turned
	quit()
