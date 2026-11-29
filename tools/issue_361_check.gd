extends SceneTree
## #361: a second-game bridge segment a chapter script takes away at its start
## and puts back when the bridge is repaired (chapter 34's broken bridge at
## 95, 95; chapters 31 and 51 share the same segment ids on their map) must be
## drawn whole again even when the map was built while it was away: after a
## loaded save, or a battle retried from its start. Such a map had no figure
## for it, so the repair showed only the segment's particle glow over the
## water, darker than its neighbours.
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
	view.queue_free()
	await frames(2)
	_restore(ELSaveSlots.folder("el2"), saves)
	_finish()

## Puts the segment back as the chapter's RepairBridge does and compares its
## drawn pieces with an intact neighbour of the same model.
func _repair(view: ELAdventureView, label: String) -> void:
	ELFog.reveal_for_console(view.state, 1, true)
	view.state._native([SEGMENT, 95, 95], "ExPlaceObject")
	await frames(3)
	var world := view.world
	var pieces := _drawn(world, SEGMENT)
	var intact := _drawn(world, NEIGHBOUR)
	check(not intact.is_empty(), "%s: the intact neighbour is drawn" % label)
	check(pieces.size() == intact.size(), "%s: the repaired segment draws all its pieces (%d of %d)" % [label, pieces.size(), intact.size()])
	var bounds := world.object_bounds(SEGMENT)
	var other := world.object_bounds(NEIGHBOUR)
	check(bounds.has_volume() and bounds.size.is_equal_approx(other.size) and bounds.position.is_equal_approx(other.position + Vector3(0, 0, 2.0)),
		"%s: the repaired segment stands in its cell, the neighbour's size (%s vs %s)" % [label, bounds, other])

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
