extends SceneTree
## #361: a second-game bridge segment a chapter script takes away at its start
## and puts back when the bridge is repaired (chapter 34's broken bridge at
## 95, 95; chapters 31 and 51 share the same segment ids on their map) must be
## drawn whole again even when the map was built while it was away: after a
## loaded save, or a battle retried from its start. Such a map had no figure
## for it, so the repair showed only the segment's particle glow over the
## water, darker than its neighbours.
## #519: the deck, rider and mouse picking stay at the level of both
## abutments even though the water and banks below it were lowered.
## #520: the defeated Devourer lies at the bridge entrance where it stood.
##
##   godot --headless --path game --script ../tools/issue_361_check.gd
##
## It needs the second game's files (user://profiles.json); without them it is
## skipped. Saves the map writes are put back as they were.

const MAP := "e2mission34_44_54"
const SEGMENT := 50410
const NEIGHBOUR := 50411

var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _finish() -> void:
	print("ISSUE 361: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files")
		_finish()
		return
	var row := {}
	var campaign := ELCampaign.new()
	if campaign.load_campaign(profile, "Blue"):
		for scenario: Dictionary in campaign.scenarios:
			if row.is_empty() and str(scenario.file_name).to_lower() == MAP:
				row = scenario.duplicate()
				row.campaign = "Blue"
				var progress := ELSecondCampaign.for_chapter(profile, "Blue", row, campaign.scenarios.find(scenario) + 1)
				if not progress.is_empty(): row[ELSecondCampaign.KEY] = progress
	if row.is_empty():
		print("SKIP: no chapter map " + MAP)
		_finish()
		return
	var saves := _backup(ELSaveSlots.folder("el2"))
	var settings := ELSettings.new()
	settings.use_edition("el2")
	var view := ELAdventureView.new()
	root.add_child(view)
	check(view.build(profile, row, settings, 1), "the chapter map builds: " + view.error)
	await frames(5)
	var segment := view.state.object(SEGMENT)
	check(not segment.is_empty() and not segment.get("visible", true) and not segment.get("placed", true), "the chapter's opening takes the broken segment away")
	# Fresh map: the segment's figure was built before the opening took it.
	await _repair(view, "fresh map")
	await _defeated_guard(view)
	view.queue_free()
	await frames(2)
	# The same moment restored, as a loaded save or a retried battle builds it.
	view = ELAdventureView.new()
	root.add_child(view)
	check(view.build(profile, row, settings, 1), "the chapter map builds again")
	await frames(5)
	var codec := ELAdventureSave.new()
	var document := codec.encode(view.director, view.camera_state())
	var restored := codec.decode(JSON.parse_string(JSON.stringify(document)), {"el2": profile})
	view.queue_free()
	await frames(2)
	view = ELAdventureView.new()
	root.add_child(view)
	check(view.build(profile, row, settings, 1, restored), "the map restores with the segment away: " + view.error)
	await frames(5)
	check(_drawn(view.world, SEGMENT).is_empty(), "restored map: the absent segment draws nothing")
	await _repair(view, "restored map")
	# Taken away again, the new figure goes too.
	view.state._native([SEGMENT], "ExTakeObject")
	await frames(2)
	check(_drawn(view.world, SEGMENT).is_empty(), "restored map: a segment taken again is hidden")
	check(is_equal_approx(view.world.ground_position(96, 95).y, ELAdventureMap.WATER_LEVEL), "#519: removing a segment exposes the water")
	view.queue_free()
	await frames(2)
	_restore(ELSaveSlots.folder("el2"), saves)
	_finish()

## Puts the segment back as the chapter's RepairBridge does and compares its
## drawn pieces with an intact neighbour of the same model.
func _repair(view: ELAdventureView, label: String) -> void:
	ELFog.reveal_for_console(view.state, 1, true)
	var world := view.world
	check(is_equal_approx(world.ground_position(96, 95).y, ELAdventureMap.WATER_LEVEL), "#519 %s: the missing segment leaves a gap" % label)
	view.state._native([SEGMENT, 95, 95], "ExPlaceObject")
	await frames(3)
	var pieces := _drawn(world, SEGMENT)
	var intact := _drawn(world, NEIGHBOUR)
	check(not intact.is_empty(), "%s: the intact neighbour is drawn" % label)
	check(pieces.size() == intact.size(), "%s: the repaired segment draws all its pieces (%d of %d)" % [label, pieces.size(), intact.size()])
	var bounds := world.object_bounds(SEGMENT)
	var other := world.object_bounds(NEIGHBOUR)
	check(bounds.has_volume() and bounds.size.is_equal_approx(other.size) and bounds.position.is_equal_approx(other.position + Vector3(0, 0, 2.0)),
		"%s: the repaired segment stands in its cell, the neighbour's size (%s vs %s)" % [label, bounds, other])
	for id in range(50410, 50415):
		var placed: Vector3 = world.object_models[id].position if world.object_models.has(id) else world._batched_at[id].origin
		check(is_zero_approx(placed.y), "#519 %s: bridge piece %d meets the deck (%s)" % [label, id, placed])
	var deck := ELAdventureScene.world_position(96, 95)
	var hit: Variant = world.ground_intersection(deck + Vector3.UP * 5, Vector3.DOWN)
	check(hit is Vector3 and hit.is_equal_approx(deck), "#519 %s: the cursor hits the deck" % label)
	var hero := view.state.main_hero
	world.move_actor(hero, Vector2(96, 95.75), true)
	check(is_zero_approx(world.actors[hero].position.y), "#519 %s: the rider crosses the sloping bank on the level deck" % label)
	world.update_object(view.state.object(hero), true)
	check(world.ground_position(94, 95).y < 0 and view.state.map.surface_height(Vector2(96.5, 95.5)) < 0,
		"#519 %s: water stays down beside and below the deck" % label)

func _defeated_guard(view: ELAdventureView) -> void:
	var guard := view.state.object(50364)
	var tile := view.world.ground_position(guard.x, guard.y)
	check(view.state.kill_hero(guard.uid), "#520: the bridge guard is defeated")
	await frames(3)
	var corpse := {}
	for item: Dictionary in view.state.objects.values():
		if item.get("type") == "corpse" and item.get("hero") == guard.uid: corpse = item
	if corpse.is_empty() or not view.world.actors.has(corpse.uid):
		check(false, "#520: the campaign places a corpse")
		return
	var model: ELModel = view.world.actors[corpse.uid]
	check(corpse.x == guard.x and corpse.y == guard.y and model.clip == "udeath" and not model.playing,
		"#520: the body holds its last death pose on the guard's tile")
	for turn in [corpse.rotation, 0, 4, 13]:
		if turn != corpse.rotation: view.state._native([corpse.uid, turn], "ExSetRotateMirror")
		var bounds := AABB()
		for name: String in model.parts:
			var part: MeshInstance3D = model.parts[name]
			if part.mesh == null or not part.visible: continue
			var placed := part.global_transform * model.posed_part_bounds(name)
			bounds = placed if bounds.size == Vector3.ZERO else bounds.merge(placed)
		var drift := bounds.get_center() - tile
		check(Vector2(drift.x, drift.z).length() < 0.02, "#520: the visible body stays on its tile at facing %d (%s)" % [turn, drift])
	check(view.world.corpse_at(tile + Vector3.UP * 5, Vector3.DOWN) == corpse.uid,
		"#520: clicking the body at the entrance selects the corpse")

## Meshes drawn for an object: its own figure's visible parts, or its batched
## instances that are not collapsed away.
func _drawn(world: ELAdventureScene, uid: int) -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	if world.object_models.has(uid):
		var model: ELModel = world.object_models[uid]
		if model.visible:
			for part: MeshInstance3D in model.parts.values():
				if part.mesh != null and part.visible: meshes.append(part.mesh)
		return meshes
	for entry: Dictionary in world._instances.get(uid, []):
		var multimesh: MultiMesh = entry.node.multimesh
		if not is_zero_approx(multimesh.get_instance_transform(entry.index).basis.determinant()): meshes.append(multimesh.mesh)
	return meshes

func _backup(folder: String) -> Dictionary:
	var kept := {}
	if not DirAccess.dir_exists_absolute(folder): return kept
	for file in DirAccess.get_files_at(folder): kept[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return kept

func _restore(folder: String, kept: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file in DirAccess.get_files_at(folder):
		if kept.has(file):
			if FileAccess.get_file_as_bytes(folder.path_join(file)) != kept[file]:
				var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
				out.store_buffer(kept[file])
		else: DirAccess.remove_absolute(folder.path_join(file))
