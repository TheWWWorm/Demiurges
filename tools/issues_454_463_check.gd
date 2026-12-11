extends SceneTree
## Etherlords II reports #454, #455, #456, #458-#462 (#457 and #464 have
## their own checks):
## - #454: a figure going through a dock while the fog still fades it in
##   ends opaque;
## - #455: the cursor and its ring take the object drawn under the pointer;
## - #456: the battle history names the enchantments a dispel removed;
## - #458: a runic barrier's message names its key, not the text's id;
## - #459: a line spoken as a map message opens waits for its answer;
## - #460: a finished observation gives the heroes their sight back;
## - #461: the minimap has the camera's arrow;
## - #462: a lost battle's defeat picture fades in over the battle;
## - #463: the specialisation list keeps its tooltips.
##
##   godot --path game --script ../tools/issues_454_463_check.gd
##
## ISSUES_454_OUT: a folder for captures of a windowed run. It needs the
## second game's files (user://profiles.json); without them it is skipped.

var failures: Array[String] = []
var out := OS.get_environment("ISSUES_454_OUT")

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func frames(count: int) -> void:
	for i in count: await process_frame

func capture(name: String) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(4)
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	var saves := _backup(ELSaveSlots.folder("el2"))
	var settings := ELSettings.new()
	settings.use_edition("el2")
	_inventory(profile)
	await _history(profile)
	var view := ELAdventureView.new()
	root.add_child(view)
	if view.build(profile, {"file_name": "e2mission33"}, settings, 1):
		for hook: String in ["Hook_Wake", "Hook_OnStep"]: view.state.vm.bind(hook, func(_args: Array) -> Array: return [])
		if view._mission_fade != null: await view._mission_fade.tree_exited
		await frames(3)
		for attempt in 20:
			if view.director.dialogue.is_empty(): break
			view.director.acknowledge()
			await frames(2)
		view.state._native([], "ExAbortAllCommand")
		_dock(view)
		_sight(view)
		ELFog.reveal_for_console(view.state, 1, true)
		ELFog.refresh(view.state)
		await frames(3)
		await _ring(view)
		await _minimap(view)
		await _messages(view)
		await _specs(view)
		await _lost(view)
	else: check(false, "e2mission33 builds: %s" % view.error)
	view.queue_free()
	await frames(2)
	_restore(ELSaveSlots.folder("el2"), saves)
	print("ISSUES 454-463 CHECK: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _inventory(profile: ELProfile) -> void:
	var name := profile.text("RsNmE2M51STrap2")
	check(not name.is_empty() and name != "RsNmE2M51STrap2", "#458: the toggle key's own text exists (%s)" % name)

func _dock(view: ELAdventureView) -> void:
	var id: int = view.state.main_hero
	var world := view.world
	var model: ELModel = world.actors[id]
	world._show_fogged(id, true, 1.0, 0.0)
	for alpha: float in [0.8, 0.4, 0.0]: world.set_travel_opacity(model, alpha)
	world._show_fogged(id, true, 1.0, 0.5)
	for alpha: float in [0.4, 1.0]: world.set_travel_opacity(model, alpha)
	world._show_fogged(id, true, 1.0, 1.0)
	var clear := true
	for node: MeshInstance3D in model.parts.values():
		var material := node.get_active_material(0) as BaseMaterial3D if node.mesh != null and node.mesh.get_surface_count() > 0 else null
		if node.has_meta("look_base") or (material != null and material.albedo_color.a < 0.99): clear = false
	check(clear, "#454: a figure that docked while the fog faded it in ends opaque")

func _sight(view: ELAdventureView) -> void:
	var state := view.state
	var hero := state.object(state.main_hero)
	var at := Vector2i(hero.x, hero.y)
	state._native(["1", 1.0, 1.0, 2.0], "ExStartObservation")
	state._native([], "ExHideExploration")
	ELFog.refresh(state)
	check(not ELFog.visible(state, 1, at), "#191: hidden exploration keeps the hero's surroundings dark while an observation runs")
	state._native(["1"], "ExFinishObservation")
	check(ELFog.visible(state, 1, at) and ELFog.visible(state, 1, at + Vector2i(1, 0)), "#460: the finished observation shows the hero's surroundings again")

func _ring(view: ELAdventureView) -> void:
	var tried := 0
	var wrong := 0
	var clicks := 0
	for item: Dictionary in view.state.objects.values():
		if tried >= 25: break
		if item.get("type") in ["hero", "monster", "corpse"] or not ELSecondMapTooltips.pickable(view.state, item) or not view.world.drawn(int(item.uid)): continue
		var box: AABB = view.world.object_bounds(int(item.uid))
		if not box.has_volume(): continue
		view.following = -1
		view.target = box.get_center()
		view._update_camera()
		await frames(1)
		var at := view.camera.unproject_position(view.world.to_global(box.get_center()))
		var drawn := view._drawn_pick(at)
		if drawn < 0 or view._corpse_under_pointer(at) >= 0: continue
		tried += 1
		view._pointer = at
		view._pointer_on_map = true
		view.update_cursor()
		if int(view.cursor_context.picked) != drawn: wrong += 1
		var figure: bool = view.state.object(drawn).get("type") in ["hero", "monster"]
		var hit: Variant = view._ground_hit(at)
		if not figure and hit != null and view.second_click_figure(Vector2(hit.x, -hit.z) / ELAdventureTerrain.CELL, at) >= 0: clicks += 1
	check(tried > 5 and wrong == 0, "#455: the ringed object is the one drawn under the pointer (%d of %d)" % [tried - wrong, tried])
	check(clicks == 0, "#455: a click on a building does not go to a creature near it")

func _minimap(view: ELAdventureView) -> void:
	view.following = -1
	view.target = view.world.actors[view.state.main_hero].position
	view._update_camera()
	await frames(2)
	var eye: Vector2 = view.second_hud._view_eye
	check(eye.distance_to(Vector2(view.camera.position.x, -view.camera.position.z) / ELAdventureTerrain.CELL) < 0.01, "#461: the minimap's arrow is at the camera")
	var sheet := view.second_hud.profile.texture("Interface/black/tooltip1").get_image()
	if sheet.is_compressed(): sheet.decompress()
	var fine := true
	for width: int in [80, 120, 160]:
		for kind in 3:
			for owner in 9:
				if kind == 0 and owner == 0: continue
				var source := Rect2i(ELSecondAdventureHud.marker_cell(kind, owner, width))
				# A whole marker: its bottom row's middle is the outline, nothing is under it.
				var bottom := sheet.get_pixel(source.get_center().x, source.end.y - 1)
				var under := sheet.get_pixel(source.get_center().x, source.end.y)
				if bottom.a < 0.5 or bottom.get_luminance() > 0.1 or under.a > 0.5: fine = false
	check(fine, "#461: every marker's cell holds a whole black-outlined marker")
	check(view.second_hud.profile.texture("Interface/black/Adv_screen_2") != null, "#461: the arrow's art is in the game's files")
	await capture("461-minimap")

func _messages(view: ELAdventureView) -> void:
	view._queue_building_message({"kind": "building_message", "hero": view.state.main_hero, "building": -1, "title": "T", "text": "Box", "resources": [], "skill": "", "key": ""})
	var speech := {"title": "A", "text": "Line", "actor": -1, "question": false, "text_id": "X", "box": "text"}
	view.director.dialogue = speech
	view._present({"kind": "dialogue", "dialogue": speech})
	await frames(5)
	check(view.building_message != null and not view.second_dialogue.visible and not view._pending_speech.is_empty(), "#459: the line waits while the message is open")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	await frames(2)
	check(view.building_message == null and not view._pending_speech.is_empty() or view.second_dialogue.visible, "#459: Enter answers the message although a line waits behind it")
	for i in 240:
		await process_frame
		if view.second_dialogue.visible: break
	check(view.second_dialogue.visible and view._pending_speech.is_empty(), "#459: the line opens once the message is answered")
	view.director.acknowledge()
	await frames(3)

## The list of specialisations: a right press on a row shows its tooltip
## over the list, which stays open.
func _specs(view: ELAdventureView) -> void:
	var state := view.state
	var hero := state.object(state.main_hero)
	var code := ""
	for candidate: String in state.map.profile.table("HeroesSpecs"):
		if candidate != "NONE" and state.specialization_available(hero, candidate):
			code = candidate
			break
	if code.is_empty() or not state.learn_specialization(int(hero.uid), code):
		print("SKIP: #463: the hero can learn no specialisation")
		return
	var screen := ELSecondInventoryView.make(view.second_hud)
	root.add_child(screen)
	screen.build(state, int(hero.uid))
	await frames(3)
	screen.show_specs(true)
	await frames(3)
	var tips: ELCombatTooltip = null
	for child: Node in screen.root_control.get_children():
		if child is ELCombatTooltip: tips = child
	var row := -1
	for index in 8:
		var option := screen.spec_popup.row_button(index)
		if option != null and not option.tooltip_text.is_empty(): row = index
	check(row >= 0, "#463: the list has entries with descriptions")
	if row >= 0:
		var button := screen.spec_popup.row_button(row)
		var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		root.push_input(move)
		await frames(2)
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_RIGHT
		press.pressed = true
		press.position = at
		press.global_position = at
		root.push_input(press)
		tips.pick = func(point: Vector2) -> Control: return ELCombatTooltip.pick_control(screen.root_control, point)
		tips._right_click_at = at
		tips._process(0.016)
		check(tips.panel.visible and screen.spec_popup.visible and tips.subject == button, "#463: a right press on a row of the list shows its tooltip and leaves the list open")
		check(tips.get_index() > screen.canvas.get_index() or not screen.canvas.is_ancestor_of(screen.spec_popup), "#463: the tooltip is drawn over the list")
		await capture("463-specs")
	screen.queue_free()
	await frames(2)

func _lost(view: ELAdventureView) -> void:
	var frame := Image.create(64, 48, false, Image.FORMAT_RGB8)
	frame.fill(Color.DARK_RED)
	view.battle_frame = frame
	view._open_lose_battle()
	view.battle_frame = null
	var lose := view.lose_battle
	check(lose != null and lose.battle != null and lose.battle.texture != null, "#462: the defeat picture opens over the battle's last picture")
	lose._process(0.5)
	await capture("462-defeat")
	check(lose.canvas.modulate.a > 0.3 and lose.battle != null, "#462: it fades in over it")
	lose._process(1.0)
	check(lose.battle == null and lose.stage == 1, "#462: the battle is gone once the picture is up, so it fades out to black")
	lose.dismiss()
	lose._process(1.1)
	lose._process(1.1)
	await frames(2)

func _history(profile: ELProfile) -> void:
	var battle_view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(battle_view)
	await frames(3)
	var history: ELBattleHistory = battle_view.battle_history
	if history == null or battle_view.duel == null: print("SKIP: #456: no duel on the screen")
	else:
		var events: Array = []
		battle_view.duel.event.connect(func(data: Dictionary): events.append(data))
		battle_view.duel.heroes[0].enchantments.append({"id": 900001, "card": "BLSS", "owner": 0, "born": 0})
		battle_view.duel._remove_enchantment(0, 900001)
		check(events.any(func(data: Dictionary) -> bool: return data.kind == "disenchant" and data.get("dispelled", false)), "#456: a removed enchantment is told as dispelled")
		history.begin(0, "cast", -1, null, "Dispel", "")
		for card: String in ["BLSS", "FURY"]: battle_view._note_history({"kind": "disenchant", "target": 0, "card": card, "dispelled": true})
		battle_view._note_history({"kind": "disenchant", "target": 0, "card": "LFGR", "dispelled": false})
		var detail := history.target_detail(0)
		var names: Array = ["BLSS", "FURY"].map(func(card: String) -> String: return battle_view.duel.card_name(card))
		check(detail.split("\n").size() == 2 and detail.contains(names[0]) and detail.contains(names[1]), "#456: the play lists both removed enchantments (%s)" % detail.replace("\n", " / "))
	battle_view.queue_free()
	await frames(2)

func _backup(folder: String) -> Dictionary:
	var kept := {}
	if not DirAccess.dir_exists_absolute(folder): return kept
	for file in DirAccess.get_files_at(folder): kept[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return kept


func _restore(folder: String, kept: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file in DirAccess.get_files_at(folder):
		if not kept.has(file):
			DirAccess.remove_absolute(folder.path_join(file))
		elif FileAccess.get_file_as_bytes(folder.path_join(file)) != kept[file]:
			var out_file := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
			out_file.store_buffer(kept[file])
