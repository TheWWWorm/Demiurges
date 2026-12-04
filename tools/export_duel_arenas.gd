extends SceneTree
## Renders Etherlords II battle arenas, empty, from the battle's own standing
## view (the first authored Default camera), for a standalone duel board (the
## Discord duel app), and records where the battle's places fall on the picture.
##
##   godot --path game --resolution 640x360 --script ../tools/export_duel_arenas.gd -- \
##       --out=<folder> [--el2=<game folder>] [--only=Green.001,...] [--list]
##
## Needs rendering, so do not pass --headless. Writes, per arena:
##   <out>/<id>.webp  the picture, WIDTH x HEIGHT;
##   <out>/<id>.json  {size: [w, h], heroes: [[x, y, ppu], ...] by side,
##     home: [[[x, y, ppu], ...] side 0, side 1], front: (the same),
##     facing: [side 0, side 1] (a home figure's turn from the camera, radians,
##     as export_duel_figures.gd's yaw)}
## where x, y are picture pixels of a point on the ground and ppu is picture
## pixels per world unit there (a figure's scale).

const WIDTH := 2048
const HEIGHT := 1034
const SLOT_COUNT := 20
## The board's panel covers more of a wide picture than of the original's 4:3
## screen: the lens shifts down by this share of the height (no change in
## perspective), so the battle stands above the panel.
const LENS_SHIFT := 0.17

func _arg(name: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
		if arg == "--" + name: return "1"
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var profile := ELProfile.new()
	var folder := _arg("el2")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get("el2", ""))
	var out := _arg("out")
	if folder.is_empty() or out.is_empty() or not profile.mount("el2", folder):
		printerr("Pass --out=<folder> and --el2=<Etherlords II folder>")
		quit(1)
		return
	if _arg("list") == "1":
		for key: String in profile.table("CombatSceneDB"): print(key)
		quit()
		return
	DirAccess.make_dir_recursive_absolute(out)
	var ids: Array = []
	var only := _arg("only")
	if not only.is_empty(): ids.assign(only.split(","))
	else: ids = ["Green.001"]
	for id: String in ids:
		await _arena(profile, id, out)
	quit()

func _arena(profile: ELProfile, id: String, out: String) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(WIDTH, HEIGHT)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.own_world_3d = true
	root.add_child(view)
	var arena := ELArena.new()
	view.add_child(arena)
	if not arena.build(profile, id):
		printerr("export_duel_arenas: ", id, ": ", "; ".join(arena.errors))
		view.queue_free()
		return
	var shot := ELAutoCamera.new(profile).standing_view()
	if shot.is_empty(): shot = {"target": Vector3(0, 0.6, -0.5), "yaw": -0.38, "pitch": 0.7, "distance": 24.0}
	var camera := Camera3D.new()
	camera.environment = arena.environment_settings
	camera.projection = Camera3D.PROJECTION_FRUSTUM
	camera.near = 0.5
	camera.far = 2000.0
	camera.size = 2.0 * camera.near * tan(deg_to_rad(ELAutoCamera.SECOND_VIEW_FOV) * 0.5)
	camera.frustum_offset = Vector2(0, -LENS_SHIFT * camera.size)
	view.add_child(camera)
	var yaw := float(shot.yaw)
	var pitch := float(shot.pitch)
	var target: Vector3 = shot.target
	camera.position = target + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * float(shot.distance)
	camera.look_at(target)
	camera.current = true
	arena.clear_camera_view(camera.position, target)
	for i in 30: await process_frame
	var image := view.get_texture().get_image()
	image.save_webp(out.path_join(id + ".webp"), false, 0.8)
	var place := func(point: Vector3) -> Array:
		point.y = arena.ground_height(point.x, point.z)
		var at := camera.unproject_position(point)
		var up := camera.unproject_position(point + Vector3.UP)
		return [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.distance_to(up), 0.01)]
	var info := {"size": [WIDTH, HEIGHT], "heroes": [], "home": [[], []], "front": [[], []], "facing": [], "camera": {"yaw": yaw, "pitch": pitch, "fov": ELAutoCamera.SECOND_VIEW_FOV, "shift": LENS_SHIFT}}
	for side in 2:
		info.heroes.append(place.call(ELMeleePlayback.hero_position(side)))
		for slot in SLOT_COUNT:
			info.home[side].append(place.call(ELMeleePlayback.slot_position(side, slot, ELMeleePlayback.Line.HOME)))
			info.front[side].append(place.call(ELMeleePlayback.slot_position(side, slot, ELMeleePlayback.Line.FRONT)))
		# A new figure turns to the arena's centre (view.gd _spawn_creature).
		var home := ELMeleePlayback.slot_position(side, 0, ELMeleePlayback.Line.HOME)
		info.facing.append(snappedf(wrapf(yaw - atan2(-home.x, -home.z), -PI, PI), 0.001))
	var file := FileAccess.open(out.path_join(id + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info))
	file.close()
	print("export_duel_arenas: ", id, " ", info.camera, " facing ", info.facing, " heroes ", info.heroes)
	view.queue_free()
