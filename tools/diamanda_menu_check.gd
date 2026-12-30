extends SceneTree
## Local (non-headless) 3D menu regression. Requires both original games and
## DEMIURGES_DIAMANDA_MODEL pointing at a compatible GLB. Writes only the
## provided --shots folder and a temporary settings file under it.
## godot --path game --resolution 1920x1080 --script ../tools/diamanda_menu_check.gd -- --shots=<folder>
var failures := 0
var checks := 0
var shots := ""
var persist_out := ""
var persist_in := ""
var menu: ELFrontMenu

func fade_sample(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(shots.path_join("fade-"+name+".png"))
	image.resize(128,72,Image.INTERPOLATE_BILINEAR)
	return image

func fade_distance(a: Image, b: Image) -> float:
	var difference := 0.0
	for x in range(63,108):
		for y in range(12,54):
			var color := a.get_pixel(x,y)-b.get_pixel(x,y)
			difference += absf(color.r)+absf(color.g)+absf(color.b)
	return difference

func late_load() -> void:
	var stage: Control = menu._diamanda_stage
	stage.set_process(false)
	await frames(5)
	var background := await fade_sample("background")
	for i in 1800:
		await process_frame
		stage.call("_process",0.5)
		if stage.call("ready_to_show"): break
	var first := await fade_sample("first")
	for i in 12:
		await process_frame
		stage.call("_process",1.0/60.0)
	var middle := await fade_sample("middle")
	for i in 26:
		await process_frame
		stage.call("_process",1.0/60.0)
	var visible := await fade_sample("visible")
	var total := fade_distance(background,visible)
	var initial := fade_distance(background,first)
	var partial := fade_distance(background,middle)
	print("Fade distances ",initial," ",partial," ",total)
	check(total>25. and initial<total*.08 and partial>total*.15 and partial<total*.85,"a delayed load reveals the figure gradually over the studio")
	stage.set_process(true)

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+what)

func frames(count: int) -> void:
	for i in count: await process_frame

func check_shortcut(live: bool) -> void:
	if menu._allods_button == null: return
	var beta := menu._allods_button.get_global_rect()
	if live:
		var autochess: Control = menu._choice.get_node("Autochess")
		var cell := autochess.get_global_rect()
		var gap := cell.position.y - beta.end.y
		check(absf(beta.get_center().x-cell.get_center().x)<1.1 and gap>0 and gap<cell.size.y*0.25,"Evil Islands is centered just above Autochess")
	else:
		check(beta.end.x<menu.size.x*.5,"classic Evil Islands shortcut stays left")

func shot(name: String) -> void:
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name+".png"))

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release,true)
	await frames(2)

func click(button: BaseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.pressed = true
	root.push_input(event,true)
	await frames(1)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	release.button_mask = 0
	root.push_input(release,true)
	await frames(2)

## The figure's file is read on another thread; its menu is up at once.
func figure() -> bool:
	for i in 1800:
		if not is_instance_valid(menu._diamanda_stage): return false
		if menu._diamanda_stage.ready_to_show(): return true
		await process_frame
	return false

## A point of the window, from fractions of the screen.
func at(x: float, y: float) -> Vector2:
	return root.get_visible_rect().size*Vector2(x,y)

func wheel(up: bool, where: Vector2) -> void:
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = where
		event.global_position = where
		event.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		event.pressed = down
		event.factor = 1.0
		root.push_input(event,true)
	await frames(1)

func mouse(index: MouseButton, pressed: bool, where: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = where
	event.global_position = where
	event.button_index = index
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and index == MOUSE_BUTTON_LEFT else 0
	event.pressed = pressed
	root.push_input(event,true)
	await frames(1)

func move(from: Vector2, to: Vector2, mask := MOUSE_BUTTON_MASK_LEFT) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to-from
	event.button_mask = mask
	root.push_input(event,true)
	await frames(1)

func finger(index: int, pressed: bool, where: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = where
	root.push_input(event,true)
	await frames(1)

func slide(index: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = to
	event.relative = to-from
	root.push_input(event,true)
	await frames(1)

## Zooming, moving and the figure's own motion.
func view_checks() -> void:
	var stage: Control = menu._diamanda_stage
	var players := stage.find_children("*","AnimationPlayer",true,false)
	check(not players.is_empty() and players[0].is_playing(),"her idle clip plays")
	if not players.is_empty():
		var bones := stage.find_children("*","Skeleton3D",true,false)
		var head: int = bones[0].find_bone("head")
		var before: Transform3D = bones[0].get_bone_global_pose(head)
		await frames(40)
		check(not before.is_equal_approx(bones[0].get_bone_global_pose(head)),"her head moves by itself")
	var empty := at(0.62,0.42)
	stage.reset_view()
	var yaw: float = stage._hero.rotation.y
	var initial_place: Vector2 = stage._place
	await mouse(MOUSE_BUTTON_RIGHT,true,empty)
	await move(empty,empty+Vector2(120,0),MOUSE_BUTTON_MASK_RIGHT)
	await mouse(MOUSE_BUTTON_RIGHT,false,empty+Vector2(120,0))
	check(absf(stage._hero.rotation.y-yaw) > 0.2 and stage._place == initial_place,"right drag rotates without panning")
	await shot("right-turn")
	await mouse(MOUSE_BUTTON_MIDDLE,true,empty)
	await mouse(MOUSE_BUTTON_MIDDLE,false,empty)
	check(is_equal_approx(stage._hero.rotation.y,yaw),"middle click resets rotation")
	var span: float = stage._span
	await wheel(true,empty)
	await wheel(true,empty)
	check(stage._span < span*0.85,"wheel up comes closer")
	await frames(50)
	await shot("zoomed-by-wheel")
	await wheel(false,empty)
	await wheel(false,empty)
	check(is_equal_approx(stage._span,span),"wheel down goes back the same way")
	for i in 40: await wheel(true,empty)
	check(is_equal_approx(stage._span,stage.NEAREST),"the zoom stops at its nearest")
	for i in 60: await wheel(false,empty)
	check(is_equal_approx(stage._span,stage.FARTHEST),"the zoom stops at its farthest")
	await mouse(MOUSE_BUTTON_MIDDLE,true,empty)
	await mouse(MOUSE_BUTTON_MIDDLE,false,empty)
	check(stage._span == stage.HOME_SPAN and stage._place == stage.HOME_PLACE,"a middle click puts her back")
	var place: Vector2 = stage._place
	await mouse(MOUSE_BUTTON_LEFT,true,empty)
	await move(empty,empty+Vector2(-60,20))
	await move(empty+Vector2(-60,20),empty+Vector2(-160,60))
	await mouse(MOUSE_BUTTON_LEFT,false,empty+Vector2(-160,60))
	check(stage._place.x < place.x-0.05 and stage._place.y > place.y+0.02,"dragging the background moves her")
	place = stage._place
	await move(empty,empty+Vector2(90,0))
	check(stage._place == place,"she stays once the button is up")
	await frames(50)
	await shot("moved-by-drag")
	for i in 30:
		await mouse(MOUSE_BUTTON_LEFT,true,at(0.9,0.5))
		await move(at(0.9,0.5),at(0.1,0.5))
		await mouse(MOUSE_BUTTON_LEFT,false,at(0.1,0.5))
	check(stage._place.x > -0.5,"she cannot be dragged out of sight")
	check(menu.runner_screen == null,"many quick drags do not open the hidden run")
	stage.reset_view()
	span = stage._span
	await finger(0,true,at(0.55,0.42))
	await finger(1,true,at(0.65,0.42))
	await slide(1,at(0.65,0.42),at(0.75,0.42))
	check(stage._span < span*0.7,"spreading two fingers comes closer")
	await slide(1,at(0.75,0.42),at(0.65,0.42))
	check(absf(stage._span-span) < 0.02,"pinching goes back")
	await finger(1,false,at(0.65,0.42))
	await finger(0,false,at(0.55,0.42))
	check(stage._touches.is_empty(),"lifted fingers are forgotten")
	# A press that starts on a button stays the button's.
	stage.reset_view()
	place = stage._place
	var button: Vector2 = menu.buttons.MM_CreditsBtn.get_global_rect().get_center() if menu.buttons.has("MM_CreditsBtn") else menu.buttons.MM_SingleBtn.get_global_rect().get_center()
	await mouse(MOUSE_BUTTON_LEFT,true,button)
	await move(button,button+Vector2(120,-250))
	await mouse(MOUSE_BUTTON_LEFT,false,button+Vector2(120,-250))
	check(stage._place == place and menu.screen == "main","a drag that begins on a button moves nothing")
	stage.reset_view()
	await frames(50)

func left_layout() -> bool:
	if not is_instance_valid(menu._diamanda_stage): return false
	for b: BaseButton in menu.buttons.values():
		if b.position.x+b.size.x*0.5 >= ELFrontMenu.DESIGN.x*0.48: return false
	return true

func centered_layout() -> bool:
	for b: BaseButton in menu.buttons.values():
		if absf(b.position.x+b.size.x*0.5-ELFrontMenu.DESIGN.x*0.5)>1.0: return false
	return true

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots=arg.trim_prefix("--shots=")
		if arg.begins_with("--persist-output="): persist_out=arg.trim_prefix("--persist-output=")
		if arg.begins_with("--persist-input="): persist_in=arg.trim_prefix("--persist-input=")
	if shots.is_empty() or DisplayServer.get_name()=="headless":
		printerr("Needs rendered --shots folder")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(shots)
	if not persist_in.is_empty():
		var prior := ELSettings.new()
		prior.load_file(persist_in)
		check(prior.values.menu_3d,"enabled setting loaded in a fresh Godot process")
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	if not paths is Dictionary:
		printerr("Original games not configured")
		quit(1)
		return
	var profiles := {}
	for edition: String in ["el1","el2"]:
		var profile := ELProfile.new()
		if paths.has(edition) and profile.mount(edition,str(paths[edition])): profiles[edition]=profile
	if profiles.size()!=2:
		printerr("Needs both original games")
		quit(1)
		return
	var path := OS.get_environment("DEMIURGES_DIAMANDA_MODEL")
	if path.is_empty(): path = ELFrontMenu.DIAMANDA_STAGE.model_path()
	if path.is_empty() or not FileAccess.file_exists(path):
		printerr("Compatible local GLB unavailable")
		quit(1)
		return
	menu=ELFrontMenu.new()
	menu.settings=ELSettings.new()
	menu.settings_path=shots.path_join("temporary-settings.json")
	root.add_child(menu)
	check(menu.build(profiles,"el2"),"build EL2 menu")
	await frames(8)
	check(menu.settings.values.menu_3d and is_instance_valid(menu._diamanda_stage) and left_layout(),"desktop starts with Diamanda enabled")
	check_shortcut(true)
	var old_path := shots.path_join("previous-settings.json")
	var old := FileAccess.open(old_path,FileAccess.WRITE)
	old.store_string('{"shared":{"shadows":false}}')
	old.close()
	var previous := ELSettings.new()
	previous.load_file(old_path)
	check(previous.values.menu_3d and not previous.values.shadows,"existing settings without a menu preference get Diamanda")
	# Check the actual native Interface settings builder, without running a
	# second game host or altering the real preferences on this PC.
	var host: Node = load("res://src/duel/view.gd").new()
	host.profile=profiles.el2
	host.settings=menu.settings
	var column := VBoxContainer.new()
	root.add_child(column)
	host.build_remake_page(menu,"interface",column,null)
	var toggle := column.find_child("Menu3D",true,false) as CheckButton
	check(toggle!=null and toggle.button_pressed,"native Interface settings shows 3D menu toggle, initially ON")
	if toggle!=null:
		toggle.button_pressed=false
		check(not menu.settings.values.menu_3d,"native toggle disables the figure")
		toggle.button_pressed=true
	check(menu.settings.values.menu_3d,"native toggle writes shared preference")
	if not persist_out.is_empty(): check(menu.settings.save_file(persist_out),"write setting for next-process test")
	column.queue_free()
	host.free()
	await frames(2)
	check(menu.settings.save_file(menu.settings_path),"save enabled setting to private test path")
	var loaded := ELSettings.new()
	loaded.load_file(menu.settings_path)
	check(loaded.values.menu_3d,"setting persists across new ELSettings instance")
	menu.settings=loaded
	menu.show_screen("main")
	await frames(10)
	check(left_layout(),"enabled EL2 menu builds live 3D stage and moves native stack left")
	if not is_instance_valid(menu._diamanda_stage):
		quit(1)
		return
	check(await figure(),"the figure joins the menu")
	var v: SubViewport = menu._diamanda_stage.get_node("LiveHeroViewport/HeroRender")
	check(v!=null and v.get_node("LiveStudio/Diamanda").get_child_count()>0,"actual imported mesh in own SubViewport")
	menu._diamanda_stage.hide()
	await frames(2)
	check(not v.can_process() and v.render_target_update_mode==SubViewport.UPDATE_DISABLED,"hidden figure pauses animation and rendering")
	menu._diamanda_stage.show()
	await frames(2)
	check(v.can_process() and v.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"showing the figure resumes the viewport")
	check_shortcut(true)
	await shot("live-enabled")
	await view_checks()
	root.gui_release_focus()
	var perf_at := Time.get_ticks_msec()
	await frames(60)
	print("MENU_PERF approximate 60-frame elapsed ms=",Time.get_ticks_msec()-perf_at," measured engine FPS=",Engine.get_frames_per_second())
	await key(KEY_DOWN)
	check(root.gui_get_focus_owner()==menu.buttons.MM_SingleBtn,"keyboard Down focuses first native menu item")
	await key(KEY_DOWN)
	check(root.gui_get_focus_owner()==menu.buttons.MM_MultiplayerBtn,"keyboard Down advances native menu item")
	await key(KEY_UP)
	await key(KEY_ENTER)
	check(menu.screen=="single" and not is_instance_valid(menu._diamanda_stage),"keyboard Enter opens Single game and removes live background")
	await key(KEY_ESCAPE)
	check(menu.screen=="main" and left_layout(),"Escape returns to live main menu")
	var figure_mesh: WeakRef = weakref(menu._diamanda_stage._hero.find_children("*","MeshInstance3D",true,false)[0].mesh)
	await click(menu.buttons.MM_SingleBtn)
	check(menu.screen=="single" and not is_instance_valid(menu._diamanda_stage),"native mouse click opens Single game from relocated button")
	await create_timer(2.0,true,false,true).timeout
	check(figure_mesh.get_ref()==null,"menu releases the figure after leaving")
	menu.show_screen("main")
	var pending_result := ELFrontMenu.DIAMANDA_STAGE._loaded
	await late_load()
	check(await figure(),"figure reloads after eviction")
	check(pending_result.is_empty(),"worker result relinquishes the scene after handoff")
	menu.use_edition("el1")
	check(left_layout() and menu._diamanda_stage.ready_to_show(),"EL1 immediately reuses the loaded figure")
	var el1 := load("res://src/duel/view.gd").new() as Node
	el1.profile=profiles.el1
	el1.settings=menu.settings
	var interface_box := VBoxContainer.new()
	root.add_child(interface_box)
	el1.build_remake_page(menu,"interface",interface_box,null)
	check(interface_box.find_child("Menu3D",true,false)!=null,"EL1 offers the same interface option")
	interface_box.free()
	el1.free()
	await frames(24)
	check_shortcut(true)
	await shot("el1-live")
	# The lettering should float over the scene without an opaque atlas panel.
	var logo: TextureRect = menu._diamanda_stage._logo
	var bounds := Rect2i(logo.get_global_rect()).intersection(Rect2i(Vector2i.ZERO,root.get_texture().get_size()))
	var titled := root.get_texture().get_image().get_region(bounds)
	logo.hide()
	await frames(3)
	await RenderingServer.frame_post_draw
	var plain := root.get_texture().get_image().get_region(bounds)
	var changed := 0
	for y in range(0,bounds.size.y,2):
		for x in range(0,bounds.size.x,2):
			if absf(titled.get_pixel(x,y).r-plain.get_pixel(x,y).r)>0.17: changed+=1
	var coverage := changed*4.0/bounds.get_area()
	check(coverage>0.015 and coverage<0.16,"EL1 has visible lettering with a transparent surround (%0.2f)" % coverage)
	OS.set_environment("DEMIURGES_DIAMANDA_MODEL",path+".missing")
	menu.use_edition("el2")
	check(not is_instance_valid(menu._diamanda_stage) and centered_layout(),"missing private model safely falls back to original EL2 menu")
	# A file that is not a model: the picture returns by itself.
	var broken := shots.path_join("broken.glb")
	var junk := FileAccess.open(broken,FileAccess.WRITE)
	junk.store_string("not a model")
	junk.close()
	OS.set_environment("DEMIURGES_DIAMANDA_MODEL",broken)
	menu.show_screen("main")
	for i in 600:
		if not is_instance_valid(menu._diamanda_stage): break
		await process_frame
	check(not is_instance_valid(menu._diamanda_stage) and menu.screen=="main" and centered_layout(),"an unreadable model falls back to the original menu")
	DirAccess.remove_absolute(broken)
	OS.set_environment("DEMIURGES_DIAMANDA_MODEL",path)
	# The Graphics page begins with the renderer.
	var second: Node = load("res://src/duel/view.gd").new()
	second.profile=profiles.el2
	second.settings=menu.settings
	var graphics := VBoxContainer.new()
	root.add_child(graphics)
	second.build_remake_page(menu,"graphics",graphics,null)
	var options := graphics.find_children("*","BaseButton",true,false)
	var named := options.filter(func(button: Node) -> bool: return not str(button.name).begins_with("Help"))
	check(not named.is_empty() and named[0].name=="Renderer","Renderer is the first option of Graphics")
	var tracing := VBoxContainer.new()
	root.add_child(tracing)
	second.build_remake_page(menu,"path_tracing",tracing,null)
	check(tracing.find_child("PathTracing",true,false)!=null and tracing.find_child("Renderer",true,false)==null,"Path tracing keeps its switch and no longer holds the renderer")
	graphics.queue_free()
	tracing.queue_free()
	second.free()
	menu.settings.values.menu_3d=false
	menu.show_screen("main")
	await frames(3)
	check(not is_instance_valid(menu._diamanda_stage) and centered_layout(),"toggle OFF restores original EL2 menu")
	check(menu.settings.save_file(menu.settings_path),"save OFF setting")
	loaded=ELSettings.new()
	loaded.load_file(menu.settings_path)
	check(not loaded.values.menu_3d,"OFF setting persists after reload")
	check_shortcut(false)
	await shot("classic-restored")
	DirAccess.remove_absolute(menu.settings_path)
	menu.free()
	await frames(2)
	print("DIAMANDA MENU: ",checks," checks, ",failures," failure(s)")
	quit(0 if failures==0 else 1)
