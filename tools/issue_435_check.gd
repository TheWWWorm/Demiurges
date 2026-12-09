extends SceneTree
## Player report #435 (second game): using the Artifact Reconstructor
## (ArtefactRecharger) showed no recharge stars. The original's use
## recharges the hero's artifacts, then plays the hero's change effect (Bereserk.pfx and
## Adventure\stars1.wav on the hero) and queues the building's message after
## it, as the specialization shrine and the beacons do.
##
## The first chapter in campaign order with a Reconstructor (e2mission12_52):
## the main hero, with one spent artifact, is put next to it and uses it.
##
##   godot --path game --script ../tools/issue_435_check.gd
##
## Needs the second game's files (user://profiles.json); skipped without them.
## Run windowed to also check the effect's pixels; set ISSUE_435_OUT to a
## folder to keep captures. Use an isolated APPDATA: saves are restored, but
## settings may be written.
const CHAPTERS := ["e2mission12_52", "e2mission13", "e2mission14"]
var failures := 0
var out := OS.get_environment("ISSUE_435_OUT")

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func windowed() -> bool:
	return DisplayServer.get_name() != "headless"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has("el2"):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	var saves := _backup(ELSaveSlots.folder("el2"))
	view.settings.values.show_tutorial = false
	var row := {}
	var number := 0
	for name: String in ["Green", "Red", "Blue", "Black", "White"]:
		var campaign := ELCampaign.new()
		if not campaign.load_campaign(view.profiles.el2, name): continue
		for index in campaign.scenarios.size():
			if str(campaign.scenarios[index].get("file_name", "")).to_lower() in CHAPTERS and row.is_empty():
				row = campaign.scenarios[index].duplicate()
				row.campaign = name
				number = index + 1
	check(not row.is_empty(), "a campaign chapter has an Artifact Reconstructor")
	if row.is_empty(): return _finish(view, saves)
	var progress := ELSecondCampaign.for_chapter(view.profiles.el2, str(row.campaign), row, number)
	if not progress.is_empty(): row[ELSecondCampaign.KEY] = progress
	await view._begin_campaign("el2", row, number)
	var map: ELAdventureView = view.campaign_view
	check(map != null, "chapter %s opens" % row.file_name)
	if map == null: return _finish(view, saves)
	await settle(view, map)
	var state := map.state
	var director := map.director
	var profile := state.map.profile
	var hero := state.object(state.main_hero)
	var building := {}
	for item: Dictionary in state.objects.values():
		if item.get("group") == "additional_buildings" and str(item.get("name", "")) == ELSecondArtifacts.RECHARGER: building = item
	check(not hero.is_empty() and not building.is_empty(), "the chapter has a main hero and a Reconstructor")
	if hero.is_empty() or building.is_empty(): return _finish(view, saves)
	# One artifact with charges, all spent.
	var artifact := ""
	for code: String in profile.table("Artefacts"):
		if ELSecondArtifacts.max_charges(profile, {"name": code}) > 0:
			artifact = code
			break
	hero.artifacts = [{"name": artifact, "charges": 0}]
	# Next to the building, on a free cell.
	var size: Vector2i = director.grid.footprints.get(int(building.uid), {}).get("size", Vector2i.ONE)
	var placed := false
	for y in range(int(building.y) - 1, int(building.y) + size.y + 1):
		for x in range(int(building.x) - 1, int(building.x) + size.x + 1):
			if placed or Rect2i(int(building.x), int(building.y), size.x, size.y).has_point(Vector2i(x, y)): continue
			if director.grid.passability(Vector2i(x, y), false) >= 0:
				hero.x = x
				hero.y = y
				director.grid.update_actor(hero)
				placed = true
	check(placed and ELStrategy.adjacent(director, hero, building), "the hero stands next to the Reconstructor")
	# As if it had walked there: its sight clears the fog round it.
	ELFog.moved(state, hero)
	state.event.emit({"kind": "object_changed", "id": hero.uid})
	# The real pointer must not scroll the view away.
	map.edge_enabled = false
	# The opening's scripted camera flights end first.
	await settle(view, map)
	map._scroll_to(map._hero_effect_position(hero), true)
	for i in 30: await process_frame
	var name := "hero_change:%d" % int(hero.uid)
	director.use_object(int(hero.uid), int(building.uid))
	check(int(hero.artifacts[0].charges) == ELSecondArtifacts.max_charges(profile, hero.artifacts[0]), "the hero's artifact is recharged")
	var effect: Dictionary = map.effects.effects.get(name, {})
	check(not effect.is_empty(), "the use starts the change effect on the hero")
	if effect.is_empty(): return _finish(view, saves)
	check(ELArchive.key(str(effect.entry.file)) == ELArchive.key(map.LEVEL_EFFECT), "the effect is Bereserk.pfx (%s)" % effect.entry.file)
	var at := map._hero_effect_position(hero)
	var node: MultiMeshInstance3D = effect.node
	check(node.position.distance_to(at) < 0.01, "it stands where the hero is drawn")
	check(map.building_message == null, "the building's message waits for the effect")
	var drawn := 0
	var shown_at := -1.0
	var started := Time.get_ticks_msec()
	var captured := false
	var before := Image.new()
	if windowed():
		map.effects.visible = false
		await process_frame
		await process_frame
		before = root.get_texture().get_image()
		map.effects.visible = true
	while Time.get_ticks_msec() - started < 6000:
		view.ai_clock = -1000.0
		await process_frame
		if is_instance_valid(node) and node.is_visible_in_tree(): drawn = maxi(drawn, node.multimesh.visible_instance_count)
		if map.building_message != null and shown_at < 0.0: shown_at = (Time.get_ticks_msec() - started) / 1000.0
		if not captured and windowed() and (Time.get_ticks_msec() - started) > 700 and is_instance_valid(node):
			captured = true
			var image := root.get_texture().get_image()
			check(_changed(before, image, map.camera.unproject_position(map.world.to_global(at))) > 200, "the stars show on screen")
			if not out.is_empty(): image.save_png(out.path_join("issue-435-recharge.png"))
		if shown_at >= 0.0 and not map.effects.effects.has(name): break
	check(drawn > 0, "the effect draws its particles (%d at most)" % drawn)
	check(shown_at >= map.CHANGE_EFFECT_SECONDS - 0.2, "the message opens once the effect has played (%.2f s)" % shown_at)
	check(map.building_message != null and str(map.building_message.data.get("key", "")) == str(profile.table("AdditionalBuildings")[ELSecondArtifacts.RECHARGER].get("Message1", "")), "the Reconstructor's message follows")
	_finish(view, saves)

## Runs the map until no script line, message, fade or queued command has
## been up for a second.
func settle(view: Node, map: ELAdventureView) -> void:
	var quiet := 0
	for i in 3000:
		view.ai_clock = -1000.0
		await process_frame
		if not map.director.dialogue.is_empty(): map.director.acknowledge("OK")
		if map.building_message != null: map.building_message.closed.emit()
		var idle: bool = map._mission_fade == null and map.director.dialogue.is_empty() and map.state.commands.is_empty() and map.director.can_move()
		quiet = quiet + 1 if idle else 0
		if quiet > 60 and i > 200: return

## Pixels near `point` that differ between the frames with and without effects.
func _changed(a: Image, b: Image, point: Vector2) -> int:
	if a.is_empty() or a.get_size() != b.get_size(): return 0
	var scale := Vector2(b.get_size()) / root.get_visible_rect().size
	var middle := Vector2i(point * scale)
	var count := 0
	for y in range(middle.y - 120, middle.y + 60):
		for x in range(middle.x - 80, middle.x + 80):
			if x < 0 or y < 0 or x >= b.get_width() or y >= b.get_height(): continue
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.15: count += 1
	return count

func _finish(view: Node, saves: Dictionary) -> void:
	if view.campaign_view != null: view._leave_campaign()
	view.queue_free()
	_restore(ELSaveSlots.folder("el2"), saves)
	print("ISSUE 435: %d failure(s)" % failures)
	quit(int(failures > 0))

func _backup(folder: String) -> Dictionary:
	var kept := {}
	if not DirAccess.dir_exists_absolute(folder): return kept
	for file in DirAccess.get_files_at(folder): kept[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return kept

func _restore(folder: String, kept: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file in DirAccess.get_files_at(folder):
		if not kept.has(file): DirAccess.remove_absolute(folder.path_join(file))
	for file: String in kept:
		var out_file := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if out_file != null: out_file.store_buffer(kept[file])
