extends SceneTree
## Captures of a second-game map for looking at its composition: the whole map
## from above with the fog off, and close views at the game's standing camera.
## Works on a chapter layout of the Allods campaign and on a shipped map, so
## both can be put side by side. Not headless: it renders.
##
##   godot --path game --rendering-method gl_compatibility --resolution 1280x720 \
##       --script ../tools/allods_campaign_shots.gd -- --capture=x.png --capture-after=99999 \
##       (--layout=<id or .json path> | --map=<shipped map id>) --out=<folder> \
##       [--cells=x,y;x,y;NAME] [--zoom=22] [--yaw=<degrees>] [--overview=0] \
##       [--region=x,y,w,h] [--hud=1] [--light=noon|dusk|night|dawn] [--wait=<s>]
##
## --cells: map cells, or names and prefab spots of the layout. --region: overview of a part.
## --capture / --capture-after keep the game's own front end closed.
const Check := preload("allods_campaign_check.gd")
const Maker := preload("res://src/allods/campaign_map.gd")
const MAPS := "res://campaigns/allods/maps/"
const LIGHTS := ["noon", "dusk", "night", "dawn"]

var layout := {}
var places := {}

func _arg(name: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _fail(text: String) -> void:
	printerr(text)
	quit(1)

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("shot ", path)

func _hide_controls(node: Node) -> void:
	for child: Node in node.get_children():
		if child is CanvasLayer or child is Control: child.visible = false
		else: _hide_controls(child)

func _run() -> void:
	if _arg("capture").is_empty(): return _fail("Pass --capture=x.png --capture-after=99999 after --")
	var scene: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 5: await process_frame
	if not scene.profiles.has("el2"): return _fail("Etherlords II is required.")
	var row := {}
	var tag := ""
	if not _arg("layout").is_empty():
		var path := _arg("layout")
		if not path.ends_with(".json"): path = MAPS + path + ".json"
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary: return _fail("Not a layout: " + path)
		layout = parsed
		var mounted: Dictionary = Check.mount(scene.profiles["el2"], [layout], "user://allods-shots-" + str(layout.id))
		if not str(mounted.error).is_empty(): return _fail(mounted.error)
		scene.profiles["el2"] = mounted.profile
		if "--cells=" in " ".join(OS.get_cmdline_user_args()): places = Maker.build(layout, mounted.profile).cells
		tag = str(layout.id)
		row = {"file_name": ELAllodsCampaignProfile.map_id({"id": tag}), "player": "1", "header": tag, "single": true}
	else:
		tag = _arg("map").to_lower()
		for found: Dictionary in ELSingleScenario.maps(scene.profiles["el2"]):
			if str(found.id).to_lower() == tag: row = ELSingleScenario.scenario(found)
		if row.is_empty(): row = {"file_name": tag, "player": "1", "header": tag, "single": true}
	# The same daylight for every picture, except a layout with its own hour.
	scene.settings.values.day_night_cycle = true
	var hour := LIGHTS.find(_arg("light", "noon"))
	if hour < 0: return _fail("--light is one of " + ", ".join(LIGHTS))
	scene.settings.values.day_night_preview = hour + 1
	await scene._begin_campaign("el2", row, 1)
	var view: Node = scene.campaign_view
	if view == null: return _fail("The map did not open.")
	var state: ELAdventureSession = view.state
	ELFog.reveal_for_console(state, state.current_player, true)
	var out := _arg("out", OS.get_user_data_dir().path_join("campaign_shots"))
	DirAccess.make_dir_recursive_absolute(out)
	view.following = -1
	view.script_camera_attached = false
	var settle := float(_arg("wait", "1.2"))
	await create_timer(settle).timeout
	if _arg("hud", "0") != "1": _hide_controls(scene)
	print("%s: %dx%d, %d objects, terrain %d combinations, scene errors %s" % [tag, state.map.width, state.map.height, state.objects.size(), view.world.terrain.combinations, view.world.errors])
	for cell: String in _arg("cells").split(";", false):
		var at := Vector2(-1, -1)
		if "," in cell: at = Vector2(float(cell.get_slice(",", 0)), float(cell.get_slice(",", 1)))
		elif places.has(cell): at = Vector2(places[cell])
		if at.x < 0:
			printerr("No cell or name: ", cell)
			continue
		view.following = -1
		view.zoom = float(_arg("zoom", "22"))
		view.yaw = deg_to_rad(float(_arg("yaw", "0")))
		view.pitch = ELAdventureView.SECOND_PITCH
		view.target = ELAdventureScene.world_position(at.x, at.y)
		view._update_camera()
		for i in 6: await process_frame
		view.following = -1
		view.target = ELAdventureScene.world_position(at.x, at.y)
		view._update_camera()
		if _arg("hud", "0") != "1": _hide_controls(scene)
		await _save(out.path_join("%s-%s.png" % [tag, cell.replace(",", "_")]))
	if _arg("overview", "1") != "0":
		view.world.enable_fog(null)
		var region := Rect2(0, 0, state.map.width, state.map.height)
		if not _arg("region").is_empty():
			var p := _arg("region").split(",")
			region = Rect2(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
		var camera := Camera3D.new()
		camera.environment = view.world.environment
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		root.add_child(camera)
		var aspect := float(root.size.x) / root.size.y
		# Tilted a little so that walls, trees and houses can be told apart.
		var tilt := deg_to_rad(62.0)
		camera.size = maxf(region.size.y * 2.0 * sin(tilt) + 8.0, (region.size.x * 2.0 + 4.0) / aspect)
		var middle := ELAdventureScene.world_position(region.get_center().x - 0.5, region.get_center().y - 0.5)
		camera.position = middle + Vector3(0, sin(tilt), cos(tilt)) * 200.0
		camera.look_at(middle)
		camera.far = 600.0
		camera.current = true
		view.paused = true
		view.set_process(false)
		camera.current = true
		for i in 6: await process_frame
		_hide_controls(scene)
		await _save(out.path_join(tag + ("-overview.png" if _arg("region").is_empty() else "-region.png")))
	quit()
