extends SceneTree
## Windowed captures of the Giant Bat's draw (#371): the bat hits the enemy
## hero and its owner draws a spell with the Draw effect at that hero.
## Saves the frames the Draw effect starts on, and 0.3 s and 0.7 s later.
##
##   godot --path game --script ../tools/issue_371_bat_capture.gd -- --game=el2 --out=<folder>
##
## Needs the original games' files (user://profiles.json). Nothing is saved
## to the player's games.

func _initialize() -> void:
	_run.call_deferred()

func arg(name: String, fallback := "") -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return fallback

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _run() -> void:
	var game := arg("game", "el2")
	var out := arg("out", OS.get_user_data_dir())
	root.size = Vector2i(1280, 800)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(game):
		print("SKIP: %s files are not available" % game)
		quit(0)
		return
	view._start(game)
	view.settings.values.hide_cast = false
	view.settings.values.hide_motion = false
	await _idle(view)
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 60
		duel.heroes[side].spec = "NONE"
		duel.heroes[side].enchantments.clear()
	await _idle(view)
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK and duel.active_side() == 0: break
		duel.end_phase()
		await _idle(view)
	if game == "el1": view.profile.second_cards["GBAT"] = true
	var me := duel.active_side()
	duel.cast_free(me, "GBAT", [], false)
	await _idle(view)
	var bat := -1
	for id: int in duel.creatures:
		bat = id
		duel.creatures[id].sick = false
		duel.creatures[id].resting = false
	await _idle(view)
	var started := [-1]
	view.effects.effect_requested.connect(func(effect: String, _bindings: Dictionary) -> void:
		if effect == "Draw" and started[0] < 0: started[0] = Time.get_ticks_msec())
	if not arg("cast").is_empty():
		# For comparison: a spell's own draw (--cast=RECL).
		duel.cast_free(me, arg("cast"), [], true)
	else:
		duel.toggle_attack(bat)
		duel.end_phase()
		await _idle(view)
		duel.end_phase()
	var shots := {0: false, 300: false, 700: false}
	for frame in 1200:
		view.ai_clock = -1000.0
		await process_frame
		if started[0] < 0: continue
		for at: int in shots:
			if not shots[at] and Time.get_ticks_msec() - started[0] >= at:
				shots[at] = true
				await RenderingServer.frame_post_draw
				var path := "%s/issue371-%s-%s-%dms.png" % [out, arg("cast", "bat"), game, at]
				root.get_texture().get_image().save_png(path)
				print("saved %s" % path)
		if not shots.values().has(false): break
	if started[0] < 0: print("FAIL: no Draw effect started")
	if game == "el1": view.profile.second_cards.erase("GBAT")
	quit(0 if started[0] >= 0 else 1)
