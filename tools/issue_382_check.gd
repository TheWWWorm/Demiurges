extends SceneTree
## #382: second-game units a chapter script takes off the map stayed on it.
## The library's RemoveHero(id) puts the unit on its no-corpse list and calls
## ExKillHero; the engine's kill runs Hook_OnHeroKill (whose default makes a
## separate corpse object unless the unit is on that list or the chapter's
## own hook answers for it) and then takes the unit's figure off the map. The
## remake's ExKillHero ran no hook and left the dead unit's own figure on the
## map in its death pose (or standing, for figures without one): the Synthet
## chapter's Mirabel and Konung, the creatures of the other side in the White
## chapters (each opens with a side-dependent ClearOther), and Diamanda.
##
##   godot --headless --path game --script ../tools/issue_382_check.gd
##   godot --path game --script ../tools/issue_382_check.gd -- --shots=<folder>
##     (windowed: a capture where each removed unit stood)
##
## It needs the second game's files (user://profiles.json); without them it is
## skipped. Saves the maps write are put back as they were.

var failures: Array[String] = []
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files")
		_finish()
		return
	var saves := _backup(ELSaveSlots.folder("el2"))
	# Synthet chapter 4: the chapter's own Hook_OnHeroKill answers for Mirabel
	# (the Blue Avatar) and Konung, so they leave no corpse.
	await _chapter(profile, "Blue", "e2mission34_44_54", "", {50178: false, 50217: false, 50186: false}, "the Synthet chapter 4")
	# The Kinet chapter on the same map takes Konung and the White Lord away.
	await _chapter(profile, "Black", "e2mission34_44_54", "", {50217: false, 50186: false}, "the Kinet chapter 4")
	# Diamanda's chapters 2-4 clear the creatures of the side she did not come
	# from with RemoveHero; chapter 2 also kills a Synthet outright with
	# ExKillHero, which leaves the library's corpse.
	await _chapter(profile, "White", "e2mission12_52", "synthets", {60634: false, 25027: false, 25028: false, 25029: false, 60632: true}, "Diamanda's chapter 2 (from the Synthets)")
	await _chapter(profile, "White", "e2mission12_52", "kinets", {60634: false, 24990: false, 25025: false, 25026: false, 25027: false, 60632: true}, "Diamanda's chapter 2 (from the Kinets)", [25028, 25029])
	await _chapter(profile, "White", "e2mission22_53", "synthets", {2917: false, 25061: false, 25064: false}, "Diamanda's chapter 3 (from the Synthets)", [25072, 25073, 25108])
	await _chapter(profile, "White", "e2mission22_53", "kinets", {25072: false, 25073: false, 25108: false}, "Diamanda's chapter 3 (from the Kinets)", [2917, 25061, 25064])
	await _chapter(profile, "White", "e2mission34_44_54", "synthets", {1661: false, 1678: false, 50179: false, 50180: false}, "Diamanda's chapter 4")
	_restore(ELSaveSlots.folder("el2"), saves)
	_finish()

func _finish() -> void:
	print("ISSUE 382: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

## Opens the chapter as the campaign does (the side Diamanda came from carried
## in the persistent variables), lets its first steps run, then checks each
## unit: dead, its own figure gone, and a library corpse only where `removed`
## maps it to true. `kept` units belong to this side and stay.
func _chapter(profile: ELProfile, campaign_id: String, map_id: String, side: String, removed: Dictionary, label: String, kept: Array = []) -> void:
	var campaign := ELCampaign.new()
	var row := {}
	if campaign.load_campaign(profile, campaign_id):
		for scenario: Dictionary in campaign.scenarios:
			if row.is_empty() and str(scenario.file_name).to_lower() == map_id:
				row = scenario.duplicate()
				row.campaign = campaign_id
				var progress := ELSecondCampaign.for_chapter(profile, campaign_id, row, 1)
				if not side.is_empty():
					progress.prev = "Blue" if side == "synthets" else "Black"
					progress.intermission = {"variables": {"FromSynthets": 1} if side == "synthets" else {"FromKinets": 1}}
				row[ELSecondCampaign.KEY] = progress
	if row.is_empty():
		check(false, label + ": chapter row found")
		return
	var settings := ELSettings.new()
	settings.use_edition("el2")
	var view := ELAdventureView.new()
	root.add_child(view)
	check(view.build(profile, row, settings, 1), label + " builds: " + view.error)
	await frames(30)
	var state := view.state
	for id: int in removed:
		var unit := state.object(id)
		var corpses := state.objects.values().filter(func(item: Dictionary) -> bool: return item.get("type") == "corpse" and int(item.get("hero", -1)) == id)
		var model: Node3D = view.world.object_models.get(id)
		check(not unit.is_empty() and not unit.alive and not unit.visible, "%s: %s (%d) is taken off the map" % [label, unit.get("title", "?"), id])
		check(model == null or not model.visible, "%s: %s has no figure left on the map" % [label, unit.get("title", "?")])
		check(corpses.size() == (1 if removed[id] else 0), "%s: %s leaves %s" % [label, unit.get("title", "?"), "the library's corpse" if removed[id] else "no corpse"])
		if removed[id] and corpses.size() == 1: check(bool(corpses[0].visible), "%s: the corpse is on the map" % label)
	for id: int in kept:
		check(state.object(id).get("alive", false), "%s: %s (%d) of this side stays" % [label, state.object(id).get("title", "?"), id])
	# A battle's kill (from the engine, outside a script) goes the same way:
	# the hook's corpse is set down where the unit stood, the unit leaves.
	if not kept.is_empty():
		var loser := state.object(kept[0])
		check(state.kill_hero(kept[0]), label + ": an engine kill runs: " + state.error)
		await frames(2)
		var bodies := state.objects.values().filter(func(item: Dictionary) -> bool: return item.get("type") == "corpse" and int(item.get("hero", -1)) == int(kept[0]))
		var figure: Node3D = view.world.object_models.get(int(kept[0]))
		check(not loser.alive and not loser.visible and (figure == null or not figure.visible), label + ": the killed unit's figure leaves the map")
		check(bodies.size() == 1 and bool(bodies[0].visible) and int(bodies[0].x) == int(loser.x) and int(bodies[0].y) == int(loser.y), label + ": its corpse lies where it stood")
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		ELFog.reveal_for_console(state, 1, true)
		for id: int in removed:
			view._focus_object(id, true)
			await frames(20)
			await RenderingServer.frame_post_draw
			var image := view.get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(shots)
			image.save_png(shots.path_join("%s_%s_%d.png" % [map_id, side if not side.is_empty() else campaign_id, id]))
	view.queue_free()
	await frames(3)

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
