extends SceneTree
## #375: the White Lord's portal on the second game's chapter 34/44/54 map.
## The map keeps the three portal buildings (WhiteLordPortalActive, -Collapse
## and -Closed) in a row at its southern edge; the chapter scripts bring one in
## with ExPlaceObject and, when the portal closes, take the collapsing one away
## and set the closed one down on its cell. The batched figures were baked at
## the storage row, so a portal set down elsewhere drew only its particle glow.
## A batched object a script moves (or turns) now gets a figure of its own.
## The map serves three chapters: 34 (Kinets, Blue) and 44 (Synthets, Black)
## swap the collapsing portal for the closed one when the portal closes; 54
## (White) swaps the active portal for the collapsing one.
##
##   godot --headless --path game --script ../tools/issue_375_check.gd
##
## It needs the second game's files (user://profiles.json); without them it is
## skipped. Saves the map writes are put back as they were.

const MAP := "e2mission34_44_54"
const ACTIVE := 50846
const CLOSED := 50847
const COLLAPSE := 50848
const BUILDING := 50737

var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _finish() -> void:
	print("ISSUE 375: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files")
		_finish()
		return
	var saves := _backup(ELSaveSlots.folder("el2"))
	# Campaign, the portal its opening brings in, the one that replaces it.
	for chapter: Array in [["Blue", COLLAPSE, CLOSED], ["Black", COLLAPSE, CLOSED], ["White", ACTIVE, COLLAPSE]]:
		await _chapter(profile, chapter[0], chapter[1], chapter[2])
	_restore(ELSaveSlots.folder("el2"), saves)
	_finish()

func _chapter(profile: ELProfile, id: String, shown_id: int, next_id: int) -> void:
	var row := {}
	var campaign := ELCampaign.new()
	if campaign.load_campaign(profile, id):
		for scenario: Dictionary in campaign.scenarios:
			if row.is_empty() and str(scenario.file_name).to_lower() == MAP:
				row = scenario.duplicate()
				row.campaign = id
				var progress := ELSecondCampaign.for_chapter(profile, id, row, campaign.scenarios.find(scenario) + 1)
				if not progress.is_empty(): row[ELSecondCampaign.KEY] = progress
	if row.is_empty():
		print("SKIP: no chapter map %s in %s" % [MAP, id])
		return
	var settings := ELSettings.new()
	settings.use_edition("el2")
	var view := ELAdventureView.new()
	root.add_child(view)
	check(view.build(profile, row, settings, 1), "%s: the chapter map builds: %s" % [id, view.error])
	await frames(5)
	ELFog.reveal_for_console(view.state, 1, true)
	await frames(2)
	var world := view.world
	var shown := view.state.object(shown_id)
	var next := view.state.object(next_id)
	var stored := view.state.object(CLOSED if next_id != CLOSED else ACTIVE)
	check(int(next.y) == int(stored.y) and int(shown.y) != int(next.y), "%s: the opening brought %s in from the storage row" % [id, shown.name])
	check(_stands(world, shown), "%s: %s is drawn on the cell the opening set it down on" % [id, shown.name])
	check(not world.object_models.has(int(stored.uid)), "%s: a portal left in the storage row stays in its batch" % id)
	# The portal changes state: the chapter swaps the two buildings' cells.
	var at := Vector2i(int(shown.x), int(shown.y))
	var away := Vector2i(int(next.x), int(next.y))
	view.state._native([shown_id], "ExTakeObject")
	view.state._native([next_id], "ExTakeObject")
	view.state._native([shown_id, away.x, away.y], "ExPlaceObject")
	view.state._native([next_id, at.x, at.y], "ExPlaceObject")
	await frames(3)
	check(_stands(world, next), "%s: %s is drawn where %s stood" % [id, next.name, shown.name])
	check(_stands(world, shown), "%s: %s goes back to the storage row" % [id, shown.name])
	# Turning a batched building in place also needs its own figure.
	var building := view.state.object(BUILDING)
	view.state._native([BUILDING, (int(building.rotation) + 4) & 15], "ExSetRotateMirror")
	await frames(2)
	var model: ELModel = world.object_models.get(BUILDING)
	var definition := world._art.resolve(building)
	check(model != null and model.basis.is_equal_approx(ELAdventureScene._placed_basis(int(building.rotation), float(definition.scale))), "%s: a batched building a script turns is drawn turned" % id)
	view.queue_free()
	await frames(2)

## The object has a visible figure of its own at its current cell.
func _stands(world: ELAdventureScene, item: Dictionary) -> bool:
	var model: ELModel = world.object_models.get(int(item.uid))
	if model == null or not model.visible: return false
	var definition := world._art.resolve(item)
	return model.position.is_equal_approx(world._placement(item, definition.row))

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
