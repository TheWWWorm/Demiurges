extends RefCounted
## Optional renderer for first_map_survey.gd. Each view uses the normal
## adventure camera and lighting, with the objects held still.

var _tree: SceneTree
var _view: SubViewport
var _folder: String
var _views: PackedStringArray
var _decor_source: ELProfile
var _checked_shore_objects := false

func prepare(tree: SceneTree, folder: String, views: PackedStringArray, width: int) -> bool:
	if width < 128 or width > 4096 or DisplayServer.get_name() == "headless":
		printerr("Captures require a renderer and a width between 128 and 4096.")
		return false
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Cannot create the capture directory ", folder)
		return false
	_folder = folder
	_views = views
	_tree = tree
	_view = SubViewport.new()
	_tree.root.add_child(_view)
	_view.own_world_3d = true
	_view.size = Vector2i(width, width * 5 / 8)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.msaa_3d = Viewport.MSAA_2X
	return true

func save(map: ELAdventureMap, job: String, result: Dictionary, sightlines: bool, all_sightlines := false) -> bool:
	var scene := ELAdventureScene.new()
	# Match the adventure view. Otherwise even a fully equipped harbor
	# always shows its built-in pier in comparison screenshots.
	if map.has_meta("first_decor") and not _checked_shore_objects:
		_checked_shore_objects = true
		var settings := ELSettings.new()
		settings.load_file()
		var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if settings.values.first_shore_objects and paths is Dictionary and paths.has("el2"):
			var second := ELProfile.new()
			if second.mount("el2", str(paths.el2)): _decor_source = second
	scene.decor_source = _decor_source
	_view.add_child(scene)
	# Original missions can leave permanent_id unset on several models.
	# Match the survey grid's local IDs so picking can distinguish them.
	var original := map.objects
	map.objects = []
	for index in original.size():
		var item: Dictionary = original[index].duplicate()
		item.uid = index
		map.objects.append(item)
	var ok := scene.build(map)
	if ok:
		ok = await _capture(scene, map, job, result, sightlines, all_sightlines)
	else:
		printerr("Cannot build ", job, " ", scene.errors.slice(0, 4))
	scene.queue_free()
	await _tree.process_frame
	map.objects = original
	return ok

func close() -> void:
	_view.queue_free()
	await _tree.process_frame

func _capture(scene: ELAdventureScene, map: ELAdventureMap, job: String, result: Dictionary, sightlines: bool, all_sightlines: bool) -> bool:
	scene.set_animate_objects(false)
	# The scene tracks units separately from animated scenery. Keep
	# their idle poses fixed through the ray tests and every frame.
	for unit: ELModel in scene.actors.values():
		unit.set_process(false)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.environment = scene.environment
	camera.near = 1.0
	camera.far = 800.0
	camera.fov = rad_to_deg(2.0 * atan(tan(ELAdventureView.FIRST_FOV_4_3 * 0.5) * 0.75))
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.make_current()
	var pitch := ELAdventureView.FIRST_PITCH
	var yaw := ELAdventureView.FIRST_YAW
	var eye := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * ELAdventureView.FIRST_ZOOM
	var center := Vector2(map.width, map.height) * 0.5
	var art := ELAdventureArt.new(map)
	var frames := {}
	# Some missions park hidden castles on the last row of the map.
	# Use the same playable castles as the movement survey.
	var starts := {}
	for opening: Dictionary in result.openings:
		starts[Vector2i(opening.x, opening.y)] = true
	for item: Dictionary in map.objects:
		if int(item.owner) <= 0 or not ELFirstScenario.is_castle(item): continue
		if not starts.has(Vector2i(item.x, item.y)): continue
		var size: Vector2i = ELAdventureGrid.footprint(art.resolve(item).get("row", {}), item.rotation).size
		var at := Vector2(item.x, item.y) + Vector2(size - Vector2i.ONE) * 0.5
		var color := ELXml.value(item.node, "color", "castle")
		frames["p%d" % item.owner] = {"at": at, "color": color}
		frames["way%d" % item.owner] = {"at": at.move_toward(center, 9.0), "color": color}
	frames.mid = {"at": center, "color": "center"}
	# A focused check only needs one frame, even on a four-player map.
	var boxes := {}
	var measured := {}
	if sightlines or "pickup" in _views or "shop" in _views or "object" in _views:
		await _tree.process_frame
		for item: Dictionary in map.objects:
			boxes[item.uid] = scene.object_bounds(item.uid)
	for key: String in ["pickup", "shop", "object"]:
		if not key in _views and not (all_sightlines if key == "object" else sightlines): continue
		var targets: Array
		match key:
			"pickup": targets = _pickups(map, frames)
			"shop": targets = _shops(map)
			"object": targets = _objects(map)
		var samples := []
		result[key + "_visibility"] = samples
		var lowest := 2.0
		for item: Dictionary in targets:
			if not measured.has(item.uid):
				measured[item.uid] = _visibility(scene, camera, eye, map, item, boxes)
			var sample: Dictionary = measured[item.uid]
			samples.append(sample)
			if not key in _views or sample.isolated == 0: continue
			var fraction := float(sample.visible) / float(sample.isolated)
			if fraction < lowest:
				lowest = fraction
				frames[key] = {"at": Vector2(item.x, item.y), "color": "%d_%d" % [item.x, item.y]}
	for key: String in _views:
		# Compare the same spot even if the guard or the most
		# obstructed subject has moved between generations.
		if key.begins_with("cell_"):
			var parts := key.split("_")
			if parts.size() == 3 and parts[1].is_valid_int() and parts[2].is_valid_int():
				var cell := Vector2i(int(parts[1]), int(parts[2]))
				if Rect2i(0, 0, map.width, map.height).has_point(cell):
					frames[key] = {"at": Vector2(cell), "color": "detail"}
		if not frames.has(key):
			printerr("Missing view ", key, " on ", job)
			return false
	for key: String in frames:
		if not _views.is_empty() and not key in _views: continue
		var point: Vector2 = frames[key].at
		var target := scene.ground_position(point.x, point.y)
		camera.position = target + eye
		camera.look_at(target)
		for frame in 4: await _tree.process_frame
		await RenderingServer.frame_post_draw
		var file := ("%s_%s_%s.png" % [job, key, frames[key].color]).validate_filename()
		var image := _view.get_texture().get_image()
		if image == null or image.is_empty() or image.save_png(_folder.path_join(file)) != OK:
			printerr("Cannot write ", file)
			return false
		print("SHOT ", file, " ", point)
	return true

## A guarded pile across a ridge can be closer than a starting pile.
## Generated maps identify the intended pickups by permanent ID, while
## the renderer uses the local object index for hit tests.
func _pickups(map: ELAdventureMap, frames: Dictionary) -> Array:
	var targets := {}
	var report: Dictionary = map.get_meta("random_map_report", {})
	var assigned := {}
	for start: Dictionary in report.get("starts", []):
		for id: int in start.get("cache", []): assigned[id] = true
		var rewards: Array = start.get("rewards", [])
		if not rewards.is_empty(): assigned[int(rewards[0])] = true
	if not assigned.is_empty():
		for item: Dictionary in map.objects:
			if assigned.has(int(item.permanent_id) - 1): targets[item.uid] = item
		return targets.values()
	# Original missions have no generator report. A pickup near two
	# castles counts only once.
	for key: String in frames:
		if not key.begins_with("p"): continue
		var home: Vector2 = frames[key].at
		var nearby := []
		for item: Dictionary in map.objects:
			if item.group not in ["resource_cuts", "global_spells"]: continue
			var distance := home.distance_to(Vector2(item.x, item.y))
			if distance <= 16.0: nearby.append([distance, item])
		nearby.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var remaining := {"resource_cuts": 3, "global_spells": 1}
		for row: Array in nearby:
			var item: Dictionary = row[1]
			if remaining[item.group] == 0: continue
			remaining[item.group] -= 1
			targets[item.uid] = item
	return targets.values()

func _shops(map: ELAdventureMap) -> Array:
	var targets := []
	for item: Dictionary in map.objects:
		if item.group not in ["laboratories", "factories"]: continue
		if not ELXml.child(item.node, "hidden").is_empty(): continue
		if str(item.name).begins_with("Rare") or str(item.name).begins_with("Unique"):
			targets.append(item)
	return targets

func _objects(map: ELAdventureMap) -> Array:
	var targets := []
	for item: Dictionary in map.objects:
		if item.group == "terrain_objects": continue
		if item.x < 0 or item.x >= map.width or item.y < 0 or item.y >= map.height: continue
		if not ELXml.child(item.node, "hidden").is_empty(): continue
		targets.append(item)
	return targets

## Only test neighboring figures whose projected bounds touch the target.
## Their screen positions change as the camera moves between objects.
func _projection(scene: ELAdventureScene, camera: Camera3D, box: AABB) -> Rect2:
	var rect := Rect2(camera.unproject_position(scene.to_global(box.get_endpoint(0))), Vector2.ZERO)
	for i in range(1, 8):
		rect = rect.expand(camera.unproject_position(scene.to_global(box.get_endpoint(i))))
	return rect

## Center the default camera on the item. For each ray that hits its
## model alone, test whether the same ray reaches it among the nearby
## models. This uses the game's picking geometry, without fog or terrain.
func _visibility(scene: ELAdventureScene, camera: Camera3D, eye: Vector3, map: ELAdventureMap, item: Dictionary, boxes: Dictionary) -> Dictionary:
	var uid := int(item.uid)
	var sample := {"uid": uid, "group": item.group, "x": item.x, "y": item.y,
		"isolated": 0, "visible": 0, "blockers": {}}
	var bounds: AABB = boxes[uid]
	if not bounds.has_volume(): return sample
	var target := scene.ground_position(item.x, item.y)
	camera.position = target + eye
	camera.look_at(target)
	var rect := _projection(scene, camera, bounds)
	var nearby := {}
	for other: Dictionary in map.objects:
		if absi(other.x - item.x) > 15 or absi(other.y - item.y) > 15: continue
		var box: AABB = boxes[other.uid]
		if not box.has_volume() or not rect.intersects(_projection(scene, camera, box), true): continue
		nearby[int(other.uid)] = other.name
	var candidates := nearby.keys()
	var accept := func(_id: int) -> bool: return true
	for y in 12:
		for x in 12:
			var pixel := rect.position + rect.size * Vector2(x + 0.5, y + 0.5) / 12.0
			var ray := camera.project_ray_normal(pixel)
			if scene.drawn_object_at(camera.global_position, ray, [uid], accept) != uid: continue
			sample.isolated += 1
			var hit := scene.drawn_object_at(camera.global_position, ray, candidates, accept)
			if hit == uid:
				sample.visible += 1
			else:
				var blocker: String = nearby.get(hit, "unknown")
				sample.blockers[blocker] = int(sample.blockers.get(blocker, 0)) + 1
	return sample
