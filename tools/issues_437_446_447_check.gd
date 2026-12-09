extends SceneTree
## Etherlords II adventure-map interface reports (#437, #446, #447):
## - #446: a map object's tooltip comes from its drawn figure under the
##   pointer (the original's render pick), not from a wide area of ground
##   around it: the figure's body picks it, the ground a tile and a half to
##   either side or behind it does not, and of two figures the one drawn
##   under the pointer wins, whichever way the camera is turned. The cursor
##   and a click use the drawn figure too and keep the reach off it (#155);
## - #447: a script message box opened after a character's line keeps its
##   text inside its frame (the box is shared with the line, whose text
##   column must not carry over);
## - #437: each row of the Notebook's event list starts with its kind's mark
##   (the phrase or battle mark of the filter), the name after it.
##
##   godot --path game --script ../tools/issues_437_446_447_check.gd
##
## Headless runs check the picks and layouts; a windowed run (Vulkan) also
## checks the drawn marks. Set ISSUES_437_OUT to a folder to keep captures:
## the pick capture marks sampled pointer positions green where the tooltip
## now picks the creature and red where the old ground reach picked it.
## It needs the second game's files (user://profiles.json); without them it
## is skipped. Saves the map writes are put back as they were.

var failures: Array[String] = []
var out := OS.get_environment("ISSUES_437_OUT")

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func frames(count: int) -> void:
	for i in count: await process_frame

func windowed() -> bool:
	return DisplayServer.get_name() != "headless"

func capture(name: String) -> void:
	if out.is_empty() or not windowed(): return
	await frames(4)
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out.path_join("%s-%dx%d.png" % [name, root.size.x, root.size.y]))

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el2"):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	var profile := ELProfile.new()
	if not profile.mount("el2", str(paths.el2)):
		print("SKIP: the second game's files could not be mounted")
		quit(0)
		return
	var saves := _backup(ELSaveSlots.folder("el2"))
	var settings := ELSettings.new()
	settings.use_edition("el2")
	var view := ELAdventureView.new()
	root.add_child(view)
	var built := view.build(profile, {"file_name": "e2mission11"}, settings, 1)
	check(built, "the Vitals map builds: %s" % view.error)
	if built:
		# The chapter's own script stays idle: only the boxes the check opens show.
		for hook: String in ["Hook_Wake", "Hook_OnStep"]: view.state.vm.bind(hook, func(_args: Array) -> Array: return [])
		if view._mission_fade != null: await view._mission_fade.tree_exited
		await frames(3)
		await _answer_all(view)
		ELFog.reveal_for_console(view.state, 1, true)
		ELFog.refresh(view.state)
		await frames(3)
		await _picking(view)
		await _sweep(view)
		await _message_box(view)
		await _notebook(view)
	view.queue_free()
	await frames(2)
	# More chapters for the object sweep (ISSUES_446_MAPS=e2mission23,...).
	for map: String in OS.get_environment("ISSUES_446_MAPS").split(",", false):
		var other := ELAdventureView.new()
		root.add_child(other)
		if other.build(profile, {"file_name": map}, settings, 1):
			for hook: String in ["Hook_Wake", "Hook_OnStep"]: other.state.vm.bind(hook, func(_args: Array) -> Array: return [])
			if other._mission_fade != null: await other._mission_fade.tree_exited
			await frames(3)
			await _answer_all(other)
			ELFog.reveal_for_console(other.state, 1, true)
			ELFog.refresh(other.state)
			await frames(3)
			await _sweep(other)
		else: check(false, "%s builds: %s" % [map, other.error])
		other.queue_free()
		await frames(2)
	_restore(ELSaveSlots.folder("el2"), saves)
	print("ISSUES 437 446 447 CHECK: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _answer_all(view: ELAdventureView) -> void:
	for attempt in 20:
		if view.director.dialogue.is_empty(): return
		view.director.acknowledge()
		await frames(2)

# --- #446: picking -----------------------------------------------------------

## The nearest living creature to the hero that has a figure on the map.
static func _creature(view: ELAdventureView, hero: Dictionary) -> Dictionary:
	var best := {}
	var best_distance := INF
	for item: Dictionary in view.state.objects.values():
		if item.get("type") != "monster" or not ELSecondMapTooltips.pickable(view.state, item) or not view.world.actors.has(int(item.uid)): continue
		var distance := Vector2(float(item.x), float(item.y)).distance_to(Vector2(float(hero.x), float(hero.y)))
		if distance > 0.5 and distance < best_distance:
			best = item
			best_distance = distance
	return best

## A map point (cells) on the ground, on the screen.
static func ground_point(view: ELAdventureView, point: Vector2) -> Vector2:
	var at := view.world.ground_position(point.x - 0.5, point.y - 0.5)
	return view.camera.unproject_position(view.world.to_global(at))

## The tooltip's pick at a screen point.
static func tip_pick(view: ELAdventureView, at: Vector2) -> int:
	view._tip_point = at
	view._tip_on_map = true
	view._drawn_last = {}
	return view._map_tip_pick()

## The old pick: the reach of a figure on the ground under the point.
static func reach_pick(view: ELAdventureView, at: Vector2) -> int:
	var hit: Variant = view._ground_hit(at)
	if hit == null: return -1
	return ELSecondMapTooltips.object_at(view.state, Vector2(hit.x, -hit.z) / ELAdventureTerrain.CELL)

## A figure's drawn bounds on the screen.
static func screen_bounds(view: ELAdventureView, id: int) -> Rect2:
	var box: AABB = view.world.object_bounds(id)
	var rect := Rect2(view.camera.unproject_position(view.world.to_global(box.position)), Vector2.ZERO)
	for corner in 8: rect = rect.expand(view.camera.unproject_position(view.world.to_global(box.get_endpoint(corner))))
	return rect

## The object drawn first under a screen point among those `accept` takes.
static func drawn_at(view: ELAdventureView, at: Vector2, accept: Callable) -> int:
	return view.world.drawn_object_at(view.camera.project_ray_origin(at), view.camera.project_ray_normal(at), view.state.objects.keys(), accept)

## A point of a figure's drawn body on the screen (nothing pickable in front
## of it), or its bounds' middle.
static func body_point(view: ELAdventureView, id: int) -> Vector2:
	var screen := screen_bounds(view, id)
	for sy in 9:
		for sx in 7:
			var at := screen.position + screen.size * Vector2((sx + 0.5) / 7.0, (sy + 0.5) / 9.0)
			view._drawn_last = {}
			if view._drawn_pick(at) == id: return at
	return screen.get_center()

func _picking(view: ELAdventureView) -> void:
	var state := view.state
	var hero := state.object(state.main_hero)
	var creature := _creature(view, hero)
	check(not creature.is_empty(), "#446: the chapter has a creature with a figure")
	if creature.is_empty(): return
	var id := int(creature.uid)
	var model: Node3D = view.world.actors[id]
	view.following = -1
	view.target = model.position
	view.zoom = 22.0
	var start_yaw := view.yaw
	for turn: float in [0.0, 0.9, 2.2, -1.4]:
		view.yaw = start_yaw + turn
		view.target = model.position
		view._update_camera()
		await frames(3)
		# Points on the creature's triangles where nothing pickable is drawn in
		# front of it show its tooltip.
		var screen := screen_bounds(view, id)
		var on_body := 0
		var shown := 0
		for sy in 9:
			for sx in 7:
				var at := screen.position + screen.size * Vector2((sx + 0.5) / 7.0, (sy + 0.5) / 9.0)
				if drawn_at(view, at, func(uid: int) -> bool: return uid == id) != id: continue
				if view._drawn_pick(at) != id: continue
				on_body += 1
				if tip_pick(view, at) == id: shown += 1
		check(on_body > 3 and shown == on_body, "#446: the creature's drawn body shows its tooltip (yaw%+.1f; %d of %d points)" % [turn, shown, on_body])
		# The ground a tile and a half away, off the figure's drawn bounds,
		# shows none of it: the old reach took up to 2.2 tiles behind it.
		var centre := Vector2(float(creature.x) + 0.5, float(creature.y) + 0.5)
		var wide: Array[String] = []
		var tested := 0
		for offset: Vector2 in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5), Vector2(0.8, 1.6), Vector2(-0.8, 1.6), Vector2(0, 2.0)]:
			var at := ground_point(view, centre + offset)
			if screen.has_point(at): continue
			tested += 1
			if tip_pick(view, at) == id: wide.append(str(offset))
		check(tested >= 3 and wide.is_empty(), "#446: the ground around the creature shows no tooltip of it (yaw%+.1f; %d points; picked at %s)" % [turn, tested, wide])
	view.yaw = start_yaw
	view._update_camera()
	await frames(3)
	# Two figures side by side: each one's body picks itself, not the other.
	var neighbour := {}
	# The hero (a mounted figure) by preference.
	if view.world.actors.has(state.main_hero) and ELSecondMapTooltips.pickable(state, hero): neighbour = hero
	for item: Dictionary in state.objects.values():
		if not neighbour.is_empty(): break
		if item.get("type") in ["hero", "monster"] and int(item.uid) != id and view.world.actors.has(int(item.uid)) and ELSecondMapTooltips.pickable(state, item): neighbour = item
	if neighbour.is_empty(): print("SKIP: #446: no second figure to stand beside the creature")
	else:
		var other := int(neighbour.uid)
		var was := Vector2i(neighbour.x, neighbour.y)
		var beside := Vector2i(creature.x + 1, creature.y)
		neighbour.x = beside.x
		neighbour.y = beside.y
		view.world.move_actor(other, Vector2(beside), false)
		view._pick_boxes.clear()
		await frames(3)
		var mine := 0
		var theirs := 0
		var samples := 0
		var crossed := 0
		var box: AABB = view.world.object_bounds(id)
		for sy in 7:
			for sx in 5:
				var local := box.position + box.size * Vector3((sx + 0.5) / 5.0, (sy + 0.5) / 7.0, 0.5)
				var at := view.camera.unproject_position(view.world.to_global(local))
				var picked := tip_pick(view, at)
				var drawn := drawn_at(view, at, func(uid: int) -> bool: return uid == id)
				if drawn != id: continue
				samples += 1
				var front := drawn_at(view, at, func(uid: int) -> bool: return uid in [id, other])
				if picked == id: mine += 1
				if picked == other: theirs += 1
				if front != picked: crossed += 1
		check(samples > 0 and crossed == 0, "#446: beside another figure, the tooltip shows the figure drawn nearest under the pointer (%d of %d points on the creature's body; %d its, %d the neighbour's)" % [samples - crossed, samples, mine, theirs])
		if windowed() and not out.is_empty(): await _pick_capture(view, id, other)
		neighbour.x = was.x
		neighbour.y = was.y
		view.world.move_actor(other, Vector2(was), false)
		await frames(3)
	# The cursor and a click take the figure under the pointer, and keep its
	# reach off the body (#155).
	var body := body_point(view, id)
	var hit: Variant = view._ground_hit(body)
	var point := Vector2(hit.x, -hit.z) / ELAdventureTerrain.CELL if hit != null else Vector2(-1, -1)
	check(view.second_click_figure(point, body) == id, "#446: a click on the creature's body acts on it")
	view._pointer = body
	view._pointer_on_map = true
	view.update_cursor()
	check(int(view.cursor_context.get("picked", -1)) == id, "#446: the cursor over the creature's body picks it")
	var reach := Vector2(float(creature.x) + 0.5, float(creature.y) + 0.5) + Vector2(0.55, 1.4)
	check(view.second_click_figure(reach) == id, "#155: off any body, the creature's reach still takes the click")
	# Cost of a pick over the creature (the tooltip and cursor re-pick at most
	# ten times a second each).
	var started := Time.get_ticks_usec()
	for i in 100: tip_pick(view, body)
	var each := float(Time.get_ticks_usec() - started) / 100000.0
	started = Time.get_ticks_usec()
	for i in 100: view._corpse_under_pointer(body)
	var corpse := float(Time.get_ticks_usec() - started) / 100000.0
	print("INFO: #446: one tooltip pick takes %.2f ms (%.2f ms of it the corpse pick)" % [each, corpse])
	check(each < 8.0, "#446: a pick costs under 8 ms (%.2f ms)" % each)
	var undrawn := []
	for item: Dictionary in state.objects.values():
		if ELSecondMapTooltips.pickable(state, item) and item.get("type") != "corpse" and not view.world.drawn(int(item.uid)) and not ELSecondMapTooltips.describe(state, item, {}).is_empty(): undrawn.append("%s/%s" % [item.get("group", ""), item.get("name", "")])
	print("INFO: #446: objects with a tooltip and no figure (footprint pick): %s" % [undrawn])

## The creature and the figure beside it with sampled pointer positions:
## green (the creature) and blue (its neighbour) where the tooltip now picks
## them; red and orange where only the old ground reach picked them.
func _pick_capture(view: ELAdventureView, id: int, other: int) -> void:
	var marks: Array = []
	var size := root.get_visible_rect().size
	var zoom := view.zoom
	view.zoom = 10.0
	view._update_camera()
	await frames(3)
	var centre := body_point(view, id)
	var step := 12.0
	for y in range(-30, 31):
		for x in range(-36, 37):
			var at := centre + Vector2(x, y) * step
			if not Rect2(Vector2.ZERO, size).has_point(at): continue
			var now := tip_pick(view, at)
			var before := reach_pick(view, at)
			if now == id: marks.append([at, Color(0.1, 1, 0.2)])
			elif now == other: marks.append([at, Color(0.2, 0.5, 1)])
			elif before == id: marks.append([at, Color(1, 0.15, 0.1)])
			elif before == other: marks.append([at, Color(1, 0.6, 0.1)])
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(func():
		for mark: Array in marks: overlay.draw_circle(mark[0], 2.5, mark[1]))
	view.ui.add_child(overlay)
	await capture("446-pick")
	overlay.queue_free()
	view.zoom = zoom
	view._update_camera()
	await frames(2)

## Whether the scene draws the object now: its figure is shown, or one of
## its instanced pieces is not collapsed (an object the map leaves undrawn).
static func shown_now(view: ELAdventureView, id: int) -> bool:
	var model: Node3D = view.world.object_models.get(id)
	if model != null: return model.is_visible_in_tree()
	for entry: Dictionary in view.world._instances.get(id, []):
		if not is_zero_approx(entry.node.multimesh.get_instance_transform(entry.index).basis.determinant()): return true
	return false

## Every object with a tooltip on the chapter, the camera over it: some point
## of its drawn figure shows its tooltip, or the figure is wholly covered by
## nearer pickable ones; then the cost of picks over a grid of the screen.
func _sweep(view: ELAdventureView) -> void:
	var state := view.state
	view.following = -1
	view.zoom = 16.0
	view._update_camera()
	var total := 0
	var missed: Array[String] = []
	var covered := 0
	var slowest := 0.0
	var sum := 0.0
	var picks := 0
	for item: Dictionary in state.objects.values():
		if item.get("type") == "corpse" or not ELSecondMapTooltips.pickable(state, item) or not view.world.drawn(int(item.uid)): continue
		if ELSecondMapTooltips.describe(state, item, ELSecondMapTooltips.row_for(view._art, item)).is_empty(): continue
		var id := int(item.uid)
		if not shown_now(view, id): continue
		var box: AABB = view.world.object_bounds(id)
		if not box.has_volume() and not box.has_surface(): continue
		total += 1
		view.target = box.get_center() * Vector3(1, 0, 1)
		view._update_camera()
		await frames(1)
		var screen := screen_bounds(view, id)
		var found := false
		var other := false
		for sy in 9:
			for sx in 9:
				var at := screen.position + screen.size * Vector2((sx + 0.5) / 9.0, (sy + 0.5) / 9.0)
				var picked := tip_pick(view, at)
				if picked == id: found = true
				elif picked >= 0: other = true
				if found: break
			if found: break
		if not found:
			if other: covered += 1
			else: missed.append("%s %s/%s at %d,%d" % [id, item.get("group", ""), item.get("name", ""), item.x, item.y])
	check(total > 0 and missed.is_empty(), "#446: %s: each of %d objects with a tooltip shows it somewhere on its figure (%d covered by nearer ones; none found on: %s)" % [state.map.id, total, covered, missed])
	# Picks across the screen over the hero's surroundings.
	var hero: Node3D = view.world.actors.get(state.main_hero)
	if hero != null: view.target = hero.position
	view._update_camera()
	await frames(2)
	var size := root.get_visible_rect().size
	for sy in 9:
		for sx in 15:
			var at := size * Vector2((sx + 0.5) / 15.0, (sy + 0.5) / 9.0)
			var started := Time.get_ticks_usec()
			tip_pick(view, at)
			var spent := float(Time.get_ticks_usec() - started) / 1000.0
			slowest = maxf(slowest, spent)
			sum += spent
			picks += 1
	print("INFO: #446: %s: picks over the screen take %.2f ms on average, %.2f ms at most" % [state.map.id, sum / picks, slowest])
	check(slowest < 16.0, "#446: %s: no pick over the screen takes a frame (%.2f ms at most)" % [state.map.id, slowest])

# --- #447: the message box after a character's line ---------------------------

func _message_box(view: ELAdventureView) -> void:
	var state := view.state
	var box := view.second_dialogue
	state._native([-1, "Hello"], "ExMessageBoxDialogHero")
	await frames(3)
	check(box.visible and box.style == "text", "#447: a character's line is shown first")
	await _answer_all(view)
	await frames(2)
	state._native([state.map.profile.text("T_MB_RECEIVE_NO_LOOT")], "ExMessageBoxStandard")
	await frames(3)
	check(box.visible and box.style == "message", "#447: the corpse's \"nothing found\" box is shown")
	var frame := Rect2(Vector2.ZERO, box.box.size).grow(-ELSecondDialogueBox.FRAME_BORDER)
	var text := Rect2(box.body.position, box.body.size)
	var font: Font = box.body.get_theme_font("normal_font")
	var width := font.get_string_size(box.body.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ELSecondDialogueBox.MESSAGE_SIZE).x
	var left := text.position.x + (text.size.x - width) * 0.5
	check(frame.encloses(text), "#447: the text's area lies inside the frame (text %s, frame %s)" % [text, frame])
	check(left >= frame.position.x and left + width <= frame.end.x, "#447: the centred line lies inside the frame (%.0f..%.0f in %.0f..%.0f)" % [left, left + width, frame.position.x, frame.end.x])
	await capture("447-message")
	await _answer_all(view)
	await frames(2)

# --- #437: the Notebook's row marks ---------------------------------------------

func _notebook(view: ELAdventureView) -> void:
	var state := view.state
	var hero := state.object(state.main_hero)
	var other := {}
	for item: Dictionary in state.objects.values():
		if item.get("type") == "monster": other = item
		if not other.is_empty(): break
	ELSecondNotebook.add_phrase(state, "Hello", state.main_hero, true)
	if not other.is_empty(): ELSecondNotebook.add_battle(state, hero, other, {}, 10)
	ELSecondNotebook.add_phrase(state, "Again", state.main_hero, true)
	view.open_notebook()
	await frames(3)
	var book := view.notebook as ELSecondNotebookView
	check(book != null, "#437: the Notebook opens")
	if book == null: return
	check(ELSecondNotebookView.row_icon(ELSecondNotebook.PHRASE) == ELSecondNotebookView.FILTER_ICONS[ELSecondNotebook.FILTER_PHRASE]
		and ELSecondNotebookView.row_icon(ELSecondNotebook.BATTLE) == ELSecondNotebookView.FILTER_ICONS[ELSecondNotebook.FILTER_BATTLE], "#437: a row's mark is its kind's filter mark")
	if windowed():
		await frames(3)
		var image := root.get_texture().get_image()
		var xf := book.list.get_global_transform_with_canvas()
		var scale := Vector2(image.get_size()) / root.get_visible_rect().size
		var marked := 0
		var rows := mini(book.entries.size(), ELSecondNotebookView.ROWS)
		# The mark's place on each listed row against the same place on the
		# last, empty row.
		var empty := ELSecondNotebookView.ROWS - 1
		for row in rows:
			var source := ELSecondNotebookView.row_icon(str(book.entries[book.top + row].kind))
			var difference := 0.0
			var count := 0
			for y in int(source.size.y):
				for x in int(source.size.x):
					var local := ELSecondNotebookView.ROW_ICON + Vector2(x + 0.5, y + 0.5)
					var at := Vector2i(xf * (local + Vector2(0, row * ELSecondNotebookView.ROW_HEIGHT)) * scale)
					var blank := Vector2i(xf * (local + Vector2(0, empty * ELSecondNotebookView.ROW_HEIGHT)) * scale)
					var a := image.get_pixelv(at)
					var b := image.get_pixelv(blank)
					difference += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
					count += 1
			if rows < ELSecondNotebookView.ROWS and difference / count > 0.1: marked += 1
		check(rows > 0 and marked == rows, "#437: every listed row draws its mark (%d of %d)" % [marked, rows])
	await capture("437-notebook")
	book.close()
	await frames(2)

# --- Saves --------------------------------------------------------------------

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
