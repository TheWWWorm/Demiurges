extends SceneTree
## Player report #451 (first game): at night the ether sources' particles
## sometimes vanished. They played only while the node was in a hero's sight;
## in explored fog the node stays drawn, dimmed, and at night looked fully lit
## with nothing over it. A persistent map effect now runs wherever its
## object's figure is drawn: in sight and in explored fog, not in unexplored
## fog. Castles keep theirs to sight (their effect names the live damage
## stage, which the fog keeps from the player).
##
##   godot --headless --path game --script ../tools/issue_451_check.gd
##
## Needs the first game's files (user://profiles.json). Saves are restored.
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el1") or not profile.mount("el1", str(paths.el1)):
		print("SKIP: no first-game files configured (user://profiles.json)")
		quit(0)
		return
	var campaign := ELCampaign.new()
	campaign.load_campaign(profile, "Good")
	var row := {}
	for entry: Dictionary in campaign.scenarios:
		if str(entry.get("file_name", "")).to_lower() == "mission21": row = entry.duplicate()
	if row.is_empty():
		print("SKIP: no mission21 in the Good campaign")
		quit(0)
		return
	row.campaign = "Good"
	var saves := _backup(ELSaveSlots.folder("el1"))
	var settings := ELSettings.new()
	settings.use_edition("el1")
	settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(settings).persist = false
	var map := ELAdventureView.new()
	root.add_child(map)
	var built := map.build(profile, row, settings, 1)
	_restore(ELSaveSlots.folder("el1"), saves)
	check(built, "mission21 builds: " + map.error)
	if built:
		await _wait(5)
		_nodes(map)
		_castles(map)
	map.queue_free()
	await _wait(2)
	print("issue #451: %s" % ("all passed" if fails == 0 else "%d failed" % fails))
	quit(1 if fails > 0 else 0)

func _set_fog(state: ELAdventureSession, explored: bool, seen: bool) -> void:
	var mask := ELFog.bit(state.current_player)
	state.explored.fill(mask if explored else 0)
	var visible := PackedByteArray()
	visible.resize(state.map.width * state.map.height)
	if seen: visible.fill(mask)
	state.fog.visible = visible
	state.fog.revision = ELFog.revision(state) + 1

func _running(map: ELAdventureView, item: Dictionary) -> bool:
	var presentation := map.presentation
	map.world.fog_object(item, Vector2i(-1, -1), true)
	presentation.listener = presentation.spec_effects[int(item.uid)].position
	presentation._update_spec_effects()
	return presentation.effects.effects.has("spec:%d" % int(item.uid))

func _nodes(map: ELAdventureView) -> void:
	var state := map.state
	ELFog.reveal_for_console(state, state.current_player, false)
	var node := {}
	for item: Dictionary in state.objects.values():
		if item.get("group") == "mana_nodes" and map.presentation.spec_effects.has(int(item.uid)):
			node = item
			break
	check(not node.is_empty(), "mission21 has an ether source with a map effect")
	if node.is_empty(): return
	_set_fog(state, true, true)
	check(ELFog.object_state(state, state.current_player, node) == ELFog.VISIBLE and _running(map, node), "the source in sight plays its effect")
	_set_fog(state, true, false)
	check(ELFog.object_state(state, state.current_player, node) == ELFog.REMEMBERED, "the source is only remembered")
	check(_running(map, node), "#451: a remembered source keeps its effect")
	_set_fog(state, false, false)
	check(not _running(map, node), "an unexplored source plays nothing")
	_set_fog(state, true, false)
	check(_running(map, node), "#451: explored again, its effect comes back")

func _castles(map: ELAdventureView) -> void:
	var state := map.state
	var castle := {}
	for item: Dictionary in state.objects.values():
		if ELFirstScenario.is_castle(item) and map.presentation.spec_effects.has(int(item.uid)):
			castle = item
			break
	if castle.is_empty():
		print("SKIP: no castle effect on mission21")
		return
	_set_fog(state, true, true)
	check(_running(map, castle), "a castle in sight plays its effect")
	_set_fog(state, true, false)
	check(not _running(map, castle), "a remembered castle shows no live damage effect")

func _wait(count: int) -> void:
	for i in count: await process_frame

func _backup(folder: String) -> Dictionary:
	var files := {}
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder): files[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return files

func _restore(folder: String, files: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file: String in DirAccess.get_files_at(folder):
		if not files.has(file): DirAccess.remove_absolute(folder.path_join(file))
	for file: String in files:
		var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if out != null: out.store_buffer(files[file])
