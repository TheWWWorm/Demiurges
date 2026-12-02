extends "res://../tools/global_spells_effects_check.gd"
## Prepared three-player map: privacy, outcomes, turn ranges, full retention,
## save/load and the shared sidebar. --shots=<folder> checks the actual map UI.
var shots := ""

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	profile = ELProfile.new()
	check(profile.mount("el1", str(paths.el1)), "mount Etherlords I")
	check(_world(), "prepare three-player map")
	_reset()
	var rail := ELGlobalSpellHistoryView.new()
	root.add_child(rail)
	rail.build(state)
	check(not rail.visible, "the sidebar stays hidden before the first eligible cast")
	_cast(b, "SHIC")
	_cast(b, "BLED", [c])
	_cast(b, "ETWB")
	rail.sync_history()
	check(_history().is_empty() and not rail.visible, "hidden self-buffs, spying and spells between other players reveal nothing")
	_cast(b, "BLED", [a])
	rail.sync_history()
	check(_history().size() == 1 and _history()[0].caster == b and rail.visible, "a hostile cast on the player's castle opens the sidebar")
	state.day = 2
	_cast(a, "SHIC")
	state.day = 7
	_cast(a, "DSLC")
	rail.sync_history()
	var markers := rail.entries.filter(func(entry: Dictionary) -> bool: return entry.kind == "round")
	check(markers.size() == 3 and markers.back().round_label == "3–7", "empty turns collapse to a single 3–7 marker")
	check(_history().back().results.size() == 1 and _history().back().results[0].code == "BLED", "successful Disenchant records exactly what it removed")
	_cast(b, "BLED", [a], 100)
	_cast(a, "DSLC")
	check(_history().back().results.size() == 1 and _history().back().results[0].kind == "dispel_resisted" and _has(b, "BLED"), "an unsuccessful dispel names the resisted spell without falsely removing it")
	_reset()
	_cast(b, "SHIC")
	_cast(a, "DSGB")
	check(_history().back().results.size() == 1 and _history().back().results[0].code == "SHIC", "Disjunction reports the spell it actually removed")
	ELGlobalSpells.data(state, b).production = {"code": "SHIC", "cost": 100000, "spent": 100000, "state": 1}
	state.seed_value = 212
	_cast(a, "SPBS", [b])
	var result: Dictionary = _history().back().results[0]
	check(not result.success and result.code == "", "failed Spell Blast does not reveal the enemy's production")
	check(ELGlobalSpellHistory.entries(state, b).back().results[0].code == "SHIC", "the affected player may see its own interrupted-production attempt")
	ELGlobalSpells.data(state, b).production.spent = 0
	_cast(a, "SPBS", [b])
	result = _history().back().results[0]
	check(result.success and result.code == "SHIC", "successful Spell Blast names the spell it cancelled")
	_cast(b, "CHLG")
	check(_history().back().results.size() == 1 and _history().back().results[0].player == a, "a hostile area spell reports only this player's damage")
	_reset()
	_ally(a, c)
	_cast(c, "ICBR")
	check(_history().back().code == "ICBR", "an ally's shield that affects the player is observed")
	_cast(b, "DSGB")
	check(_history().back().code == "DSGB" and _history().back().results[0].code == "ICBR", "removing an ally's shared shield is observed by the affected player")
	_cast(c, "ICBR")
	var shield: Dictionary = ELGlobalSpells.data(state, c).active.back()
	ELGlobalSpellHistory.ended(state, c, shield, "upkeep")
	check(_history().back().action == "ended" and ELGlobalSpellHistory.entries(state, c).back().action == "upkeep", "an expired shared spell does not reveal the ally's ether budget")
	ELGlobalSpells.dispel(state, c, int(shield.serial))
	var before := _history().duplicate(true)
	rail.free()
	rail = ELGlobalSpellHistoryView.new()
	root.add_child(rail)
	rail.build(state)
	check(_history() == before and rail.visible, "rebuilding the map UI preserves history")
	state.current_player = c
	rail.sync_history()
	check(rail.viewer_side == c and rail.entries.filter(func(entry: Dictionary) -> bool: return entry.kind != "round").size() == ELGlobalSpellHistory.entries(state, c).size(), "switching viewers displays only that player's observations")
	state.current_player = a
	rail.sync_history()
	_effects_cases(rail)
	for i in 90: _cast(a, "REPR")
	rail.sync_history()
	check(_history().size() > 80 and rail.entries.filter(func(entry: Dictionary) -> bool: return entry.kind != "round").size() == _history().size(), "map history retains more than the duel sidebar's 80-entry limit")
	var codec := ELAdventureSave.new()
	var fighter := int(_hero(a).uid)
	var opponent := int(_hero(b).uid)
	var document := codec.encode(director, {})
	check(not document.is_empty(), "history is included in a valid save: " + codec.error)
	var restored := codec.decode(JSON.parse_string(JSON.stringify(document)), {"el1": profile})
	check(not restored.is_empty(), "saved history loads: " + codec.error)
	if not restored.is_empty():
		check(ELGlobalSpellHistory.entries(restored.state, a) == _history(), "all observations and results survive a JSON save round-trip")
		var encounter := ELAdventureEncounter.new()
		var prepared := encounter.prepare(restored.state, fighter, opponent)
		check(prepared, "prepare a campaign battle with saved spell history")
		if prepared:
			if encounter.battle != null:
				encounter.battle.winner = 0
				encounter.battle.phase = ELDuel.Phase.FINISHED
			check(encounter.finish(), "resolve the campaign battle")
			check(ELGlobalSpellHistory.entries(restored.state, a) == _history(), "battle resolution preserves the map spell history")
		ELFirstScenario.end_night(restored.director)
		check(ELGlobalSpellHistory.entries(restored.state, a).slice(0, _history().size()) == _history(), "night settlement preserves earlier spell history")
		restored.state.close()
	var legacy := document.duplicate(true)
	for player: Dictionary in legacy.players:
		if player.has("global_spells"): player.global_spells.erase("history")
	restored = codec.decode(JSON.parse_string(JSON.stringify(legacy)), {"el1": profile})
	check(not restored.is_empty() and ELGlobalSpellHistory.entries(restored.state, a).is_empty(), "older saves load with empty history")
	if not restored.is_empty(): restored.state.close()
	var malformed := {"history": [{"day": "bad"}]}
	check(not ELGlobalSpellHistory.restore(profile, malformed).is_empty(), "malformed saved history is rejected")
	rail.free()
	if not shots.is_empty() and DisplayServer.get_name() != "headless": await _screen()
	_finish()

func _finish() -> void:
	print("GLOBAL SPELL HISTORY: %d failure(s)" % failures.size())
	if state != null: state.close()
	quit(0 if failures.is_empty() else 1)

func _history() -> Array:
	return ELGlobalSpellHistory.entries(state, a)

func _effects_cases(rail: ELGlobalSpellHistoryView) -> void:
	# Fund recurring effects in this fixture; Countdown's real upkeep exceeds
	# the starting map income. Keep the saved game valid by using castle data.
	for player: int in [a, b, c]:
		ELFirstScenario.castle_object(state, player).node.attrs.mana_income = 300
		state.players[player].free_ether = 54
		ELGlobalSpells.data(state, player).spent_today = 0
	_reset()
	_cast(a, "SHIC")
	_cast(b, "FRGT", [a])
	var health := int(state.scenario.castles[a].health)
	_cast(b, "CRMB", [a])
	var result: Dictionary = _history().back().results[0]
	check(result.amount == 1 and result.incoming == 4 and result.amplified == 2 and result.absorbed == 5, "damage reports the original hit, Erosion and shield absorption")
	check(int(state.scenario.castles[a].health) == health and _pending(a) == 1, "history describes night damage without applying it a second time")
	rail.sync_history()
	check(rail.entries.back().targets.size() == 1 and rail.entries.back().targets[0].delta == -1 and rail.entries.back().targets[0].icon != null, "damage gets a castle outcome card with the actual loss")
	_reset()
	_cast(a, "SHIC")
	_cast(b, "CRMB", [a])
	result = _history().back().results[0]
	check(result.amount == 0 and result.absorbed == 4, "a fully absorbed spell explicitly reports zero damage")
	_cast(a, "REPR")
	rail.sync_history()
	check(rail.entries.back().targets[0].delta == 4, "repair gets a positive castle outcome card")
	_reset()
	_cast(b, "CNTD")
	state.day += 1
	ELGlobalSpells.settle(state, b)
	check(_history().back().action == "effect" and _history().back().code == "CNTD" and _history().back().results.size() == 1 and _history().back().results[0].player == a and _history().back().results[0].amount == 1, "Countdown records its later tick and shows a victim only its own damage")
	check(ELGlobalSpellHistory.entries(state, b).back().results.size() >= 3, "Countdown's caster sees every castle its own spell hit")
	rail.sync_history()
	check(rail.entries.back().kind == "ability" and not rail.entries.back().source_died, "a recurring effect is marked as an effect rather than an ended spell")
	state.day += 1
	ELGlobalSpells.settle(state, b)
	check(_history().back().results[0].amount == 2, "the next Countdown tick retains its increased damage")
	_reset()
	_cast(a, "ERBR")
	ELFirstScenario.damage(state, a, 7)
	check(_history().back().action == "effect" and _history().back().results[0].detail == "absorbed" and _history().back().results[0].amount == 3, "a shield reacting to a normal assault reports its absorption")
	_reset()
	_cast(b, "RSNC", [c])
	var before := _history().size()
	ELFirstScenario.damage(state, c, 4)
	check(_history().size() == before + 1 and _history().back().code == "RSNC" and _history().back().castle == -1 and _history().back().results.size() == 1 and _history().back().results[0].amount == 4, "a remote resonance echo explains the local damage without exposing other castles")
	_reset()
	_cast(a, "BLRT")
	check(_history().back().results[0].kind == "spell_resources" and _history().back().results[0].detail == "Ruby" and _history().back().results[0].amount == 5, "a ritual names the resource and amount it actually grants")
	ELGlobalSpells.settle(state, a)
	check(_history().back().action == "effect" and _history().back().results[0].amount == 5, "a ritual's later daily income is recorded")
	_reset()
	_cast(a, "AURP")
	state.players[a].free_ether = 54
	ELGlobalSpells.data(state, a).spent_today = 0
	var base := ELFirstScenario.regeneration(ELGlobalSpells.free_ether(state, a))
	state.scenario.castles[a].health = int(state.scenario.castles[a].max) - base - 1
	ELFirstScenario.regenerate(state)
	check(base > 0 and _history().back().action == "effect" and _history().back().results[0].kind == "castle_regeneration" and _history().back().results[0].amount == 1, "regeneration credits only extra energy that fits below the castle maximum")
	before = _history().size()
	ELFirstScenario.regenerate(state)
	check(_history().size() == before, "a full castle does not spam imaginary regeneration")
	_reset()
	_cast(b, "BLED", [a])
	state.players[a].free_ether = 54
	state.scenario.castles[a].health = int(state.scenario.castles[a].max) - 10
	ELFirstScenario.regenerate(state)
	check(_history().back().results[0].detail == "blocked" and _history().back().results[0].amount > 0, "Decay explains how much regeneration it blocked")
	_reset()
	var raider := _hero(b, 5)
	_cast(b, "WRRL", [int(raider.uid), a])
	ELGlobalSpells.plan_ethereal(director)
	check(_history().back().action == "effect" and _history().back().code == "WRRL" and _history().back().results[0].amount == ELFirstScenario.hero_value(raider), "an undefended ethereal attack records its later damage")
	_reset()
	_cast(b, "WRRL", [int(raider.uid), a])
	_cast(c, "ETSL")
	ELGlobalSpells.plan_ethereal(director)
	check(_history().back().code == "WRRL" and _history().back().results[0].detail == "calm", "a cancelled ethereal attack explains Ether Calm")
	_reset()
	var attacker := _hero(a, 4)
	var guard := _hero(b, 3)
	_cast(a, "NTLK", [int(attacker.uid)])
	_cast(a, "QSTR", [int(attacker.uid)])
	ELGlobalSpells.ethereal_result(state, int(guard.uid), int(attacker.uid), int(attacker.uid), {"round": 3, "health": 25, "grave": 4, "army": 2})
	check(_history().back().results.filter(func(item: Dictionary) -> bool: return item.kind == "castle_modifier" and item.amount == 7).size() == 1, "an ethereal victory identifies bonus spell damage")
	check(_history().back().results.filter(func(item: Dictionary) -> bool: return item.kind == "spell_resources").size() == 4, "Enchanted Herbs records both resource gains and losses")
	check(ELGlobalSpellHistory.entries(state, b).back().results.all(func(item: Dictionary) -> bool: return item.player == b), "the defeated player sees only its own ethereal losses")
	ELGlobalSpells.ethereal_result(state, int(guard.uid), int(guard.uid), int(attacker.uid))
	check(_history().back().code == "DFRL" and _history().back().results.any(func(item: Dictionary) -> bool: return item.kind == "spell_status" and item.detail == "defended"), "an ethereal attack that loses without damage still reports that it was repelled")
	_cast(b, "RNBR", [int(guard.uid)])
	_cast(b, "RTRB", [int(guard.uid)])
	ELGlobalSpells.ethereal_result(state, int(guard.uid), int(guard.uid), int(attacker.uid))
	check(_history().back().results.any(func(item: Dictionary) -> bool: return item.kind == "spell_hero" and item.detail == "runes") and _history().back().results.any(func(item: Dictionary) -> bool: return item.kind == "spell_hero" and item.detail == "killed"), "defender rewards report rune loss and the killed hero")
	_reset()
	_cast(a, "RSSR")
	check(_history().back().results[0].detail == "resurrected" and not _history().back().results[0].hero.is_empty(), "resurrection names the hero returned to play")
	ELGlobalSpells.data(state, a).dead = []
	_cast(a, "RSSR")
	check(_history().back().results[0].detail == "failed", "resurrection with no fallen hero explicitly reports no result")
	_cast(a, "SCWR")
	check(_history().back().results[0].detail == "summoned" and not _history().back().results[0].hero.is_empty(), "summoning records the summoned hero")
	_reset()
	before = _history().size()
	_cast(b, "BLRT")
	ELGlobalSpells.settle(state, b)
	check(_history().size() == before, "another player's unrelated daily income remains private")
	_cast(b, "SPWD", [a], 20)
	# A real production order, so only the leak surcharge (not the spell being
	# made) can be learned by the Leak's caster.
	var available := ELMapPickups.available_codes(state, a)
	check(not available.is_empty() and ELGlobalSpells.produce(state, a, str(available[0])), "order a spell under Ether Leak")
	check(_history().back().results[0].detail == "leak" and _history().back().results[0].amount == 10 and ELGlobalSpellHistory.entries(state, b).back().results[0].code == "SPWD", "Ether Leak explains the surcharge without revealing the production code")
	_reset()

func _screen() -> void:
	# Show a useful mix at the top after the retention stress case.
	_reset()
	state.day = 12
	_cast(b, "BLED", [a])
	_cast(b, "FRGT", [a])
	_cast(b, "SPWD", [a])
	_cast(c, "BLED", [a])
	_cast(a, "DSLC")
	var view := ELAdventureView.new()
	root.add_child(view)
	var settings := ELSettings.new()
	settings.values.show_tutorial = false
	settings.values.path_tracing = false
	ELFirstTutorial.for_settings(settings).persist = false
	check(view.build(profile, {"file_name": MAP}, settings, 1, {"state": state, "director": director, "camera": {}}), "the actual map builds with its restored history")
	# Freeze the simulation, but leave the controls processing real input.
	view.set_process(false)
	view.set_physics_process(false)
	DirAccess.make_dir_recursive_absolute(shots)
	for resolution: Vector2i in [Vector2i(1024, 768), Vector2i(1920, 1080)]:
		while view.building_message != null: view._close_building_message()
		root.size = resolution
		for i in 8: await process_frame
		var sidebar := view.global_history
		for entry: Dictionary in sidebar.entries: entry.age = 10.0
		sidebar._entered = 10.0
		sidebar._open = -1
		sidebar.queue_redraw()
		await process_frame
		var point: Vector2 = sidebar._slots()[0][1].get_center()
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		root.push_input(motion, true)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join("history-%dx%d.png" % [resolution.x, resolution.y]))
		check(sidebar.visible and sidebar._open == sidebar.entries.size() - 1, "mouse hover opens the latest map entry at %dx%d" % [resolution.x, resolution.y])
		check(sidebar.entries.back().targets.size() == 4, "all four dispelled spells have outcome cards across two rows")
		var wheel := InputEventMouseButton.new()
		wheel.position = point
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		root.push_input(wheel, true)
		check(sidebar._scroll == 1, "the mouse wheel scrolls back to older casts")
		wheel.pressed = false
		root.push_input(wheel, true)
		sidebar._scroll_by(-1)
		for shown: String in ["damage", "repair", "countdown", "resources"]:
			_reset()
			match shown:
				"damage":
					_cast(a, "SHIC")
					_cast(b, "FRGT", [a])
					_cast(b, "CRMB", [a])
				"repair": _cast(a, "REPR")
				"countdown":
					_cast(a, "CNTD")
					ELGlobalSpells.settle(state, a)
				"resources": _cast(a, "BLRT")
			while view.building_message != null: view._close_building_message()
			sidebar.sync_history()
			for entry: Dictionary in sidebar.entries: entry.age = 10.0
			sidebar._open = sidebar.entries.size() - 1
			sidebar.queue_redraw()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots.path_join("history-%s-%dx%d.png" % [shown, resolution.x, resolution.y]))
			check(not sidebar.entries.back().targets.is_empty() and sidebar.entries.back().targets.all(func(target: Dictionary) -> bool: return target.icon != null and not str(target.get("detail", "")).is_empty()), "%s outcome cards have art and explanations at %dx%d" % [shown, resolution.x, resolution.y])
		# Restore the four-spell dispel for the next resolution's hover check.
		_reset()
		for code: String in ["BLED", "FRGT", "SPWD"]: _cast(b, code, [a])
		_cast(c, "BLED", [a])
		_cast(a, "DSLC")
	view.free()
	settings.remove_meta("first_tutorial")
