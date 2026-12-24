extends SceneTree

## First game's map: the direction keys use what stands in the way (#502) and
## the player may call off a battle with another player's hero that his own
## move started, not one that hero started (#503).
##
##   godot --headless --path game --script ../tools/issues_502_503_check.gd
##
## Windowed with `-- --shots=<folder>` it saves the pre-battle panel.
## Needs the original game's files (user://profiles.json).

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
	root.size = Vector2i(1440, 900)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	if paths is not Dictionary or not paths.has("el1"):
		print("SKIP: no first game configured")
		quit(0)
		return
	var profile := ELProfile.new()
	if not profile.mount("el1", str(paths.el1)):
		check(false, "el1 mounts: " + profile.error)
		quit(1)
		return
	var view := await _map(profile)
	if view != null:
		await _keys(view)
		await _hero_battles(view)
		view.queue_free()
		await frames(2)
	print("ISSUES 502, 503: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _map(profile: ELProfile) -> ELAdventureView:
	var campaign := ELCampaign.new()
	campaign.load_campaign(profile, "Good")
	var row: Dictionary = campaign.scenarios[1].duplicate()
	row.campaign = "Good"
	var settings := ELSettings.new()
	settings.use_edition("el1")
	settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(settings).persist = false
	var view := ELAdventureView.new()
	root.add_child(view)
	if not view.build(profile, row, settings, 1):
		check(false, "the mission map builds: " + view.error)
		view.queue_free()
		return null
	view.director.free_movement = true
	await frames(5)
	if view.tutorial_panel != null and view.tutorial_panel.visible: view.tutorial_panel.close()
	while not view.director.dialogue.is_empty():
		view.director.acknowledge("OK")
		await frames(1)
	return view

## Stands `hero` on a free tile next to `target`; the way to it, or zero.
func _beside(view: ELAdventureView, hero: Dictionary, target: Dictionary) -> Vector2i:
	var grid := view.director.grid
	var size: Vector2i = grid.footprints.get(int(target.uid), {}).get("size", Vector2i.ONE)
	for y in range(-1, size.y + 1):
		for x in range(-1, size.x + 1):
			var tile := Vector2i(int(target.x) + x, int(target.y) + y)
			if Rect2i(target.x, target.y, size.x, size.y).has_point(tile) or not grid.contains(tile) or grid.passability(tile) < 0: continue
			var near := tile.clamp(Vector2i(target.x, target.y), Vector2i(target.x, target.y) + size - Vector2i.ONE)
			_place(view, hero, tile)
			if view._site_at(near, int(hero.uid)) == int(target.uid): return near - tile
	return Vector2i.ZERO

func _place(view: ELAdventureView, actor: Dictionary, tile: Vector2i) -> void:
	actor.x = tile.x
	actor.y = tile.y
	actor.intercepted = false
	actor.strategy_order = {}
	view.director.grid.update_actor(actor)
	view.director.interception.rebuild(view.state, view.director.grid)
	ELFog.moved(view.state, actor)
	view.state.event.emit({"kind": "object_changed", "id": actor.uid})

## Presses the direction key that points along `way` on the map as it is seen.
func _press(view: ELAdventureView, way: Vector2i) -> void:
	for action: String in ELAdventureView.STEP_DIRECTIONS:
		if ELAdventureView.step_offset(ELAdventureView.STEP_DIRECTIONS[action], view.yaw) != way: continue
		var key := InputEventKey.new()
		key.keycode = ELSettings.HOTKEYS[action][2][0]
		key.physical_keycode = key.keycode
		key.pressed = true
		view._unhandled_input(key)
	for i in 240:
		await process_frame
		if view.director.encounter != null or (view.director.strategy.is_empty() and view.director.movement.is_empty()): break
	await _close_windows(view)

## The notice a pile or building opens.
func _close_windows(view: ELAdventureView) -> void:
	for i in 60:
		await process_frame
		if view.building_message == null and view.skills == null and not view.paused:
			if i > 5: return
			continue
		if i % 10 != 9: continue
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = true
		root.push_input(key)

func _hero(view: ELAdventureView) -> Dictionary:
	var hero := view.state.object(view._hero_id())
	hero.ap = maxi(int(hero.ap), 40)
	return hero

func _keys(view: ELAdventureView) -> void:
	var state := view.state
	var hero := _hero(view)
	for kind: String in ["pile", "mine"]:
		var site := {}
		var way := Vector2i.ZERO
		for item: Dictionary in state.objects.values():
			if not item.get("alive", false) or not item.get("visible", false) or not item.get("enabled", false): continue
			if kind == "pile" and item.group != "resource_cuts": continue
			if kind == "mine" and (not ELResourceSites.TYPES.has(item.group) or int(item.owner) == state.current_player): continue
			way = _beside(view, hero, item)
			if way != Vector2i.ZERO and view.director.interception.enemies(state, hero, Vector2i(hero.x, hero.y)).is_empty():
				site = item
				break
		check(not site.is_empty(), "the map has a %s to step at" % kind)
		if site.is_empty(): continue
		await frames(2)
		var stood := Vector2i(hero.x, hero.y)
		var before := str(state.players[state.current_player])
		await _press(view, way)
		if kind == "pile": check(not site.alive or not site.visible or not state.objects.has(int(site.uid)), "a direction key picks up the pile in the way")
		else: check(int(site.owner) == state.current_player, "a direction key takes the mine in the way (owner %s)" % site.owner)
		check(Vector2i(hero.x, hero.y) == stood, "the hero stays where it stands")
		if kind == "pile": check(str(state.players[state.current_player]) != before, "the pile is paid into the treasury")
		await frames(2)
	# Empty ground is still one plain step.
	for offset: Vector2i in ELInterception.DIRECTIONS:
		var tile := Vector2i(hero.x, hero.y) + offset
		if view._site_at(tile, int(hero.uid)) >= 0 or view.director.grid.path(Vector2i(hero.x, hero.y), tile).size() != 2: continue
		await _press(view, offset)
		check(Vector2i(hero.x, hero.y) == tile, "a direction key still steps onto free ground")
		break

func _hero_battles(view: ELAdventureView) -> void:
	var state := view.state
	var hero := _hero(view)
	var enemy := {}
	for item: Dictionary in state.objects.values():
		if item.type == "hero" and int(item.uid) != int(hero.uid): enemy = item
	check(not enemy.is_empty(), "the map has a second hero")
	if enemy.is_empty(): return
	enemy.owner = 2
	enemy.alive = true
	enemy.visible = true
	enemy.enabled = true
	enemy.placed = true
	enemy.fortified = false
	enemy.ap = 40
	var start := _open_ground(view, hero)
	check(start.x >= 0, "the map has open ground")
	if start.x < 0: return
	for own: bool in [true, false]:
		_place(view, hero, start)
		_place(view, enemy, start + Vector2i(2, 0))
		await frames(2)
		check(state.hostile(hero, enemy), "the two heroes are enemies")
		if own:
			view.director.plan_strategy_move(state.current_player, state.day, int(hero.uid), Vector2i(enemy.x, enemy.y), int(enemy.uid), true)
		else:
			enemy.strategy_order = {"destination": [hero.x, hero.y], "use": int(hero.uid)}
			ELStrategy.act(view.director, enemy, "ai")
		for i in 240:
			await process_frame
			if view.director.encounter != null: break
		check(view.director.encounter != null and view.hud.precombat.visible, "%s attack opens the pre-battle panel" % ("the player's" if own else "the enemy's"))
		if view.director.encounter == null: return
		check(view.hud.cancel_button.visible == own, "the cross is %s" % ("shown" if own else "hidden"))
		if not shots.is_empty():
			await create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots.path_join("503_%s.png" % ("own" if own else "enemy")))
		view.decline_encounter()
		await frames(3)
		if not own:
			check(view.director.encounter != null, "a battle the enemy started cannot be called off")
			return
		check(view.director.encounter == null and not view.hud.precombat.visible, "the player's own attack is called off")
		check(hero.alive and enemy.alive and not enemy.intercepted and not hero.intercepted, "both heroes live and may move")
		check(view.director.interception.enemies(state, hero, Vector2i(hero.x, hero.y)).is_empty(), "the hero stands clear of the enemy")
		for i in 60:
			await process_frame
			if view.director.strategy.is_empty(): break
		check(view.director.strategy.is_empty() and view.director.encounter == null, "the day goes on")

func _open_ground(view: ELAdventureView, hero: Dictionary) -> Vector2i:
	var grid := view.director.grid
	var best := Vector2i(-1, -1)
	var nearest := INF
	for y in range(2, view.state.map.height - 2):
		for x in range(2, view.state.map.width - 4):
			var free := true
			for dy in range(-1, 2):
				for dx in range(-1, 4):
					var tile := Vector2i(x + dx, y + dy)
					if grid.passability(tile) < 0 or view._site_at(tile, int(hero.uid)) >= 0 or not view.director.interception.enemies(view.state, hero, tile).is_empty(): free = false
			var away := Vector2(x, y).distance_to(Vector2(hero.x, hero.y))
			if free and away < nearest:
				nearest = away
				best = Vector2i(x, y)
	return best
