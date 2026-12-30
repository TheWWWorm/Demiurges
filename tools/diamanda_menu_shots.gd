extends SceneTree
## Pictures of the live 3D menu at chosen moments and views.
## godot --path game --resolution 1920x1080 --script ../tools/diamanda_menu_shots.gd -- --shots=<folder> [--views=span:x:y:seconds,...]
## Needs both original games and DEMIURGES_DIAMANDA_MODEL (or the local manifest).
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var shots := ""
	var views := "0:0:0:1.0"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
		if arg.begins_with("--views="): views = arg.trim_prefix("--views=")
	DirAccess.make_dir_recursive_absolute(shots)
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var profiles := {}
	for edition: String in ["el1","el2"]:
		var profile := ELProfile.new()
		if paths.has(edition) and profile.mount(edition,str(paths[edition])): profiles[edition] = profile
	var menu := ELFrontMenu.new()
	menu.settings = ELSettings.new()
	menu.settings.values.menu_3d = true
	root.add_child(menu)
	var began := Time.get_ticks_msec()
	menu.build(profiles,"el2")
	print("MENU build ms ",Time.get_ticks_msec()-began)
	var stage: Control = menu._diamanda_stage
	var worst := 0
	var last := Time.get_ticks_msec()
	while is_instance_valid(stage) and not stage.ready_to_show():
		await process_frame
		worst = maxi(worst,Time.get_ticks_msec()-last)
		last = Time.get_ticks_msec()
	print("MENU figure ready ms ",Time.get_ticks_msec()-began," longest frame ms ",worst," on ",RenderingServer.get_current_rendering_method())
	if not is_instance_valid(stage):
		quit(1)
		return
	for i in 90: await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 10: await process_frame
	var from := Time.get_ticks_usec()
	for i in 120: await process_frame
	print("MENU 120 frames ms ",(Time.get_ticks_usec()-from)/1000," view ",stage._view.size," video MB ",roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0))
	var players := stage.find_children("*","AnimationPlayer",true,false)
	var number := 0
	for row: String in views.split(","):
		var at := row.split_floats(":")
		if at[0] > 0.0:
			stage._span = at[0]
			stage._place = Vector2(at[1],at[2])
			stage._shown_span = at[0]
			stage._shown_place = stage._place
		if not players.is_empty():
			players[0].seek(at[3],true)
			players[0].pause()
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join("view-%02d.png" % number))
		number += 1
	menu.free()
	await process_frame
	quit()
