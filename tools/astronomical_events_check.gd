extends "res://../tools/global_spells_effects_check.gd"
## Original data, all 20 restored effects, H3 weekly probabilities, persistence,
## encounter propagation and native notices. Does not write player preferences.
## godot --headless --path game --script ../tools/astronomical_events_check.gd
## -- --visual-only --shots=<folder> checks the actual map/options instead.
const Fixtures := preload("res://../tools/duel_fixtures.gd")
var shots := ""

func _run() -> void:
	await process_frame
	var visual := "--visual-only" in OS.get_cmdline_user_args()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	profile = ELProfile.new()
	if not profile.mount("el1", str(paths.el1)):
		check(false, "original Etherlords I files must mount")
		_finish()
		return
	check(_world(), "prepare an original three-player map")
	if visual:
		await _visual()
	else:
		_data_and_costs()
		_artifacts()
		_turn_effects()
		_probability_and_duel_history()
		_calendar_and_saves()
	_finish()

func _finish() -> void:
	print("ASTRONOMICAL EVENTS: %d failure(s)" % failures.size())
	if state != null: state.close()
	quit(0 if failures.is_empty() else 1)

func _battle(code := "", restored_rules := true) -> ELDuel:
	var result := ELDuel.new()
	var options := {"players": [{"specialization": "NONE", "artifacts": [{"name": "RodOfDefence"}]}, {"specialization": "NONE", "artifacts": [{"name": "RodOfDefence"}]}]}
	if not code.is_empty():
		options.combat_event = code
		options.astronomical_events = restored_rules
	if not result.start(profile, 212, options):
		check(false, "start event " + code + ": " + result.error)
	return result

func _data_and_costs() -> void:
	var actual: Array = profile.table("CombatEvents").keys()
	actual.sort()
	var expected: Array = ELAstronomicalEvents.CODES.duplicate()
	expected.sort()
	check(actual == expected and actual.size() == 20, "restoration covers exactly the original 20 definitions")
	for code: String in actual:
		check(profile.text("Ce" + code) != "Ce" + code, code + " has its original effect description")
		var duel := _battle(code)
		var saved: Variant = JSON.parse_string(JSON.stringify({"format": "etherlords-duel", "version": 1, "state": duel.snapshot()}))
		var copy := ELDuel.new()
		check(copy.restore(profile, saved) and copy.snapshot() == duel.snapshot(), code + " battle save restores without repeating its opening effect")
	# Independent expectations from CeCSI/CSR, CeSSI/SSR and CeESI/ESR.
	for family: Array in [["C", "Creature"], ["S", "Sorcery"], ["E", "Enchantment"]]:
		for change: int in [-2, -1, 1, 2]:
			var code := str(family[0]) + ("SI" if change > 0 else "SR") + str(absi(change))
			var duel := _battle(code)
			var matches := 0
			var correct := true
			for card: String in profile.table("CombatSpells"):
				var row: Dictionary = profile.table("CombatSpells")[card]
				var price := int(row.get("Cost", 999))
				if row.get("Class") == family[1]:
					price = maxi(1, price + change) if change < 0 else price + change
					matches += 1
				correct = correct and duel.cost(card) == price
			check(matches > 0 and correct, code + " changes only the described spell class, including the minimum of one")
			check(ELCombatBrain._uncut_cost(duel, "LMWD") == duel.cost("LMWD"), code + " gives the compiled AI the same Lamia price before warlord discounts")
	var cast := Fixtures.build(profile, {"heroes": [{"health": 20, "mana": 3, "hand": ["TIWR"], "spec": "NONE"}, {"health": 20, "spec": "NONE"}]})
	cast.setup.merge({"combat_event": "CSI1", "astronomical_events": true})
	check(not cast.cast(0) and cast.heroes[0].mana == 3, "increased cost blocks an unaffordable real cast")
	cast.heroes[0].mana = 4
	check(cast.cast(0) and cast.heroes[0].mana == 0 and cast.army(0).size() == 1, "a real summon pays the event-adjusted ether cost")
	check(not ELAstronomicalEvents.valid_battle("el2", {"combat_event": "ADMN", "astronomical_events": true}), "Etherlords II rejects first-game events")
	var ordinary := _battle()
	var legacy := _battle()
	check(ordinary.snapshot() == legacy.snapshot(), "ordinary battles remain deterministic without an event")

func _artifacts() -> void:
	var normal := _battle()
	var ready := int(normal.heroes[0].artifacts[0].ready_round)
	var gap := normal._artifact_gap(normal.heroes[0].artifacts[0])
	for code: String in ["ARUE", "ARUL", "GAPI", "GAPR"]:
		var duel := _battle(code)
		for side in 2:
			var item: Dictionary = duel.heroes[side].artifacts[0]
			if code in ["ARUE", "ARUL"]:
				var wanted := maxi(0, ready + (-1 if code == "ARUE" else 1))
				check(item.ready_round == wanted, code + " follows its earlier/later description on side " + str(side))
				duel.turn_serial = 0
				duel.phase = ELDuel.Phase.DEFENCE
				duel.attacker = 1 - side
				check(duel.artifact_error(side, 0).is_empty() == (wanted <= 1), code + " availability uses its shifted opening round on side " + str(side))
			else:
				duel._spend_artifact_use(side, item)
				check(item.ready_round == duel.artifact_round() + maxi(0, gap + (1 if code == "GAPI" else -1)), code + " real artifact use gets the described recharge delay")
	check(_battle("ARUE", false).heroes[0].artifacts[0].ready_round == ready + 1 and _battle("ARUL", false).heroes[0].artifacts[0].ready_round == maxi(0, ready - 1), "legacy prepared battles retain the original artifact signs")

func _trigger(duel: ELDuel, code: String, hit := true) -> void:
	duel.setup.merge({"combat_event": code, "astronomical_events": true}, true)
	for seed in 1000:
		duel.rng_state = seed
		if (duel.random_index(100) < 15) == hit:
			duel.rng_state = seed
			return
	check(false, "a deterministic event roll exists")

func _position(side: int) -> ELDuel:
	return Fixtures.build(profile, {"attacker": side, "heroes": [{"health": 30, "mana": 0, "channels": 3, "spec": "NONE", "grave": ["TIWR"]}, {"health": 30, "mana": 0, "channels": 3, "spec": "NONE", "grave": ["TIWR"]}],
		"creatures": [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}]})

func _turn_effects() -> void:
	for side in 2:
		for code: String in ["ADMN", "CRDS", "CRRG", "ENDS"]:
			var duel := _position(side)
			if code == "ENDS": duel._enchant("ENLH", 1 - side, 1 - side, ELCatalog.rule(profile, "ENLH"))
			_trigger(duel, code, false)
			var before := duel.snapshot()
			ELAstronomicalEvents.turn_start(duel)
			check(duel.heroes == before.heroes and duel.creatures == before.creatures, code + " does nothing on a missed chance for side " + str(side))
			_trigger(duel, code)
			# Exercise the real turn pipeline, including ether refill and draw.
			duel._begin_attack(false)
			match code:
				"ADMN": check(duel.heroes[side].channels == 4 and duel.heroes[side].mana == 4 and duel.heroes[1 - side].channels == 3, "ADMN grants and refills a channel for side " + str(side))
				"CRDS": check(duel.army(side).is_empty() and duel.army(1 - side).size() == 1 and duel.heroes[side].grave.size() == 2, "CRDS destroys an active-side creature for side " + str(side))
				"CRRG": check(duel.army(side).size() == 2 and duel.heroes[side].grave.is_empty() and duel.heroes[1 - side].grave.size() == 1, "CRRG resurrects from the active hero's graveyard for side " + str(side))
				"ENDS": check(duel.heroes[1 - side].enchantments.is_empty(), "ENDS dispels an eligible enchantment across the battlefield for side " + str(side))
	var immune := _position(0)
	immune.creatures[2].flags.append("NoAffect")
	_trigger(immune, "CRDS")
	ELAstronomicalEvents.turn_start(immune)
	check(immune.creatures.has(2), "CRDS respects creature protection")
	var regenerating := _position(0)
	regenerating.creatures[2].flags.append("Regen(1)")
	regenerating.heroes[0].mana = 1
	_trigger(regenerating, "CRDS")
	ELAstronomicalEvents.turn_start(regenerating)
	check(regenerating.creatures.has(2) and regenerating.creatures[2].regenerated and regenerating.heroes[0].mana == 0, "CRDS allows paid regeneration to save the selected creature")
	var full := _position(0)
	for i in 9: full._summon(0, "TIWR")
	_trigger(full, "CRRG")
	var rng := full.rng_state
	ELAstronomicalEvents.turn_start(full)
	check(full.army(0).size() == 10 and full.heroes[0].grave.size() == 1 and full.rng_state == rng, "CRRG keeps the grave card and random sequence when the army is full")
	var marked := _position(0)
	marked._mark(0, "ENLH", 0, 0, {"fixed": true})
	_trigger(marked, "ENDS")
	ELAstronomicalEvents.turn_start(marked)
	check(marked.heroes[0].enchantments.size() == 1, "ENDS never removes permanent ability marks")
	var protected := _position(0)
	protected._enchant("ENLH", 1, 1, ELCatalog.rule(profile, "ENLH"))
	protected.heroes[1].spec = "MSEN"
	protected.expected_specs = true
	protected.spec_expect = [100, 100]
	_trigger(protected, "ENDS")
	ELAstronomicalEvents.turn_start(protected)
	check(protected.heroes[1].enchantments.size() == 1, "ENDS respects the enchantment caster's dispel protection")
	var empty := _battle("CRRG")
	_trigger(empty, "CRRG")
	rng = empty.rng_state
	ELAstronomicalEvents.turn_start(empty)
	check(empty.rng_state == rng and empty.creatures.is_empty(), "an empty graveyard does not consume an event roll")

func _calendar_and_saves() -> void:
	for week in [1, 2, 4, 5, 6, 9]:
		var count := 0
		for roll in 100:
			if not ELAstronomicalEvents.choose(week, roll, 0).is_empty(): count += 1
		check(count == (0 if week == 1 else (50 if week in [5, 9] else 25)), "exact Heroes III event frequency for week " + str(week))
	check(ELSettings.new().values.astronomical_events and not ELAstronomicalEvents.enabled(state), "option defaults on; an unconfigured adventure has no events")
	# A settings file from before the default changed turns the events on once;
	# a later file keeps the player's choice.
	var path := "user://astronomy_settings_check.json"
	for case: Array in [[{"astronomical_events": false}, true, "an older settings file turns events on"],
			[{"astronomical_events": false, "astronomical_events_on": true}, false, "a newer settings file keeps events off"]]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify({"version": ELSettings.SETTINGS_VERSION, "shared": case[0]}))
		file.close()
		var loaded_settings := ELSettings.new()
		loaded_settings.load_file(path)
		check(loaded_settings.values.astronomical_events == case[1], case[2])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	ELAstronomicalEvents.configure(state, true)
	check(state.astronomy.code == "" and not ELAstronomicalEvents.pending(state), "the opening week stays quiet")
	var seen := {}
	var script_seed := state.seed_value
	for week in range(2, 402):
		state.day = (week - 1) * 7 + 1
		ELAstronomicalEvents.new_day(state)
		seen[state.astronomy.code] = true
	check(seen.size() == 21 and state.seed_value == script_seed, "all 20 events and quiet weeks are reachable without consuming map randomness")
	for player: int in state.players:
		if player >= 1: ELGlobalSpells.data(state, player).history = []
	# Force a known event as a fixture; actual day advancement is exercised below.
	state.day = 8
	state.astronomy.merge({"week": 2, "code": "CSI2", "announced": 1}, true)
	ELGlobalSpellHistory.astronomical(state, 2, "CSI2")
	ELGlobalSpellHistory.astronomical(state, 2, "CSI2")
	check(ELGlobalSpellHistory.entries(state, a).size() == 1 and ELGlobalSpellHistory.entries(state, b).size() == 1, "public weekly conditions appear once in every player's history")
	var rail := ELGlobalSpellHistoryView.new()
	root.add_child(rail)
	rail.build(state)
	check(rail.visible and rail.entries.back().kind == "astronomical" and rail.entries.back().text.contains("8–14"), "the map sidebar opens for a weekly event with its original dates")
	check(ELAstronomicalEvents.current_text(state) == ELAstronomicalEvents.announcement(state) and ELAstronomicalEvents.current_text(state).contains("2"), "the date tooltip repeats this week's announcement")
	state.astronomy.enabled = false
	check(ELAstronomicalEvents.current_text(state).is_empty(), "the date tooltip has no event with the option off")
	state.astronomy.enabled = true
	_reset()
	_cast(a, "SHIC")
	rail.sync_history()
	check(ELGlobalSpellHistory.entries(state, a).size() == 2 and ELGlobalSpellHistory.entries(state, b).size() == 1, "weekly history coexists with private global-spell observations")
	rail.free()
	var code: String = state.astronomy.code
	for day in range(8, 15):
		state.day = day
		ELAstronomicalEvents.new_day(state)
		check(state.astronomy.code == code and state.astronomy.week == 2, "event remains fixed through day " + str(day))
	ELAstronomicalEvents.configure(state, false)
	var options := {}
	ELAstronomicalEvents.battle_options(state, options)
	check(options.is_empty(), "disabled events do not change battle options or RNG")
	ELAstronomicalEvents.configure(state, true)
	check(state.astronomy.code == code, "toggling the option cannot reroll the current week")
	var encounter := ELAdventureEncounter.new()
	check(encounter.prepare(state, int(_hero(a).uid), int(_hero(b).uid)), "prepare a real adventure encounter")
	check(encounter.battle != null and encounter.battle.setup.get("combat_event") == "CSI2" and encounter.battle.setup.get("astronomical_events", false), "all adventure encounters inherit the week's event")
	var codec := ELAdventureSave.new()
	var document := codec.encode(director)
	var loaded := codec.decode(JSON.parse_string(JSON.stringify(document)), {"el1": profile})
	check(not loaded.is_empty(), "event checkpoint loads: " + codec.error)
	if not loaded.is_empty():
		check(loaded.state.astronomy == state.astronomy and ELAstronomicalEvents.pending(loaded.state), "save keeps the event and an unacknowledged announcement")
		check(ELGlobalSpellHistory.entries(loaded.state, a) == ELGlobalSpellHistory.entries(state, a), "mixed weekly and spell history survives a JSON save round trip")
		ELAstronomicalEvents.acknowledge(loaded.state, 2)
		var again := codec.decode(JSON.parse_string(JSON.stringify(codec.encode(loaded.director))), {"el1": profile})
		check(not again.is_empty() and not ELAstronomicalEvents.pending(again.state), "acknowledging the week remains remembered after reloading")
		if not again.is_empty(): again.state.close()
		loaded.state.close()
	var legacy := document.duplicate(true)
	legacy.world.erase("astronomy")
	loaded = codec.decode(JSON.parse_string(JSON.stringify(legacy)), {"el1": profile})
	check(not loaded.is_empty() and not ELAstronomicalEvents.enabled(loaded.state), "older saves remain compatible and default off")
	if not loaded.is_empty(): loaded.state.close()
	var malformed := document.duplicate(true)
	malformed.world.astronomy.code = "UNKNOWN"
	check(codec.decode(malformed, {"el1": profile}).is_empty(), "invalid saved event codes are rejected")
	# Day increments before night battles, but the event changes only at dawn.
	director.strategy = {"phase": "use", "actors": [], "index": 0, "combats": [], "legacy_orders": false}
	state.day = 15
	check(state.astronomy.week == 2, "night battles keep the outgoing week's event")
	ELStrategy.advance(director)
	check(state.astronomy.week == 3 and ELAstronomicalEvents.pending(state), "real night completion advances the event and queues its announcement")
	check(ELGlobalSpellHistory.entries(state, a).back().week == 3, "dawn records the new week in the global sidebar")

func _probability_and_duel_history() -> void:
	var seeds := {}
	var probe := _position(0)
	for seed in 10000:
		probe.rng_state = seed
		seeds[probe.random_index(100)] = seed
		if seeds.size() == 100: break
	check(seeds.size() == 100, "prepare each possible combat probability roll")
	var hits := 0
	for seed: int in seeds.values():
		var duel := _position(0)
		duel.setup.merge({"combat_event": "ADMN", "astronomical_events": true})
		duel.rng_state = seed
		ELAstronomicalEvents.turn_start(duel)
		if duel.heroes[0].channels == 4: hits += 1
	check(hits == 15, "exactly 15 of 100 combat roll values trigger an event")
	var presenter: Node = load("res://src/duel/view.gd").new()
	presenter.profile = profile
	presenter.settings = ELSettings.new()
	presenter.mode_select = OptionButton.new()
	presenter.mode_select.add_item("Practice AI")
	presenter.add_child(presenter.mode_select)
	var rail := ELBattleHistory.new()
	root.add_child(rail)
	presenter.battle_history = rail
	for code: String in ["ADMN", "CRDS", "CRRG", "ENDS"]:
		for success: bool in [true, false]:
			var duel := _position(0)
			if code == "ENDS":
				duel._enchant("ENLH", 1, 1, ELCatalog.rule(profile, "ENLH"))
				if not success:
					duel.heroes[1].spec = "MSEN"
					duel.expected_specs = true
					duel.spec_expect = [100, 100]
			if code == "CRDS" and not success: duel.creatures[2].flags.append("NoAffect")
			presenter.duel = duel
			presenter._history_round = 0
			rail.clear()
			duel.event.connect(func(event: Dictionary):
				presenter._history_remember(event)
				presenter._note_history(event))
			_trigger(duel, code)
			ELAstronomicalEvents.turn_start(duel)
			var entries := rail.entries.filter(func(entry: Dictionary) -> bool: return entry.kind == "astronomical")
			check(entries.size() == 1 and not entries[0].targets.is_empty() and not str(entries[0].targets.back().get("detail", "")).is_empty(), code + " trigger has an explanatory outcome in the duel sidebar (" + str(success) + ")")
			check(not rail.has_current(), code + " trigger closes before unrelated turn-start effects")
			if code == "ENDS": check(entries[0].targets.back().detail.contains(duel.card_name("ENLH")), "the dispel history names the exact enchantment")
			if code == "CRDS": check(entries[0].targets.back().died == success, "the casualty history distinguishes destruction from survival")
	rail.free()
	presenter.free()

func _visual() -> void:
	var view := ELAdventureView.new()
	root.add_child(view)
	var settings := ELSettings.new()
	settings.values.show_tutorial = false
	settings.values.path_tracing = false
	ELFirstTutorial.for_settings(settings).persist = false
	state.day = 8
	ELAstronomicalEvents.configure(state, true)
	state.astronomy.code = "CRRG"
	for player: int in state.players:
		if player >= 1: ELGlobalSpells.data(state, player).history = []
	ELGlobalSpellHistory.astronomical(state, 2, "CRRG")
	check(view.build(profile, {"file_name": MAP}, settings, 1, {"state": state, "director": director, "camera": {}}), "actual adventure view builds with the saved event")
	view.set_process(false)
	view.set_physics_process(false)
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	for resolution: Vector2i in [Vector2i(1024, 768), Vector2i(1920, 1080)]:
		root.size = resolution
		for i in 8: await process_frame
		view._show_astronomical_event()
		for i in 4: await process_frame
		check(view.building_message != null and view.building_message.first_box != null, "weekly announcement uses the native Etherlords message box at " + str(resolution))
		if view.building_message == null: continue
		check(view.paused and ELAstronomicalEvents.pending(state), "the notice pauses play until it is acknowledged")
		if not shots.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots.path_join("event-%dx%d.png" % [resolution.x, resolution.y]))
		view.building_message.accept.pressed.emit()
		check(not ELAstronomicalEvents.pending(state) and view.building_message == null, "OK acknowledges the event and closes its box")
		view._show_astronomical_event()
		check(view.building_message == null, "acknowledged notices are not repeated")
		var rail := view.global_history
		rail.sync_history()
		for entry: Dictionary in rail.entries: entry.age = 10.0
		rail._entered = 10.0
		rail._open = rail.entries.size() - 1
		rail.queue_redraw()
		check(rail.visible and rail.entries.back().kind == "astronomical" and rail.entries.back().text.contains("15%"), "the map sidebar retains the week's event and current trigger chance")
		if not shots.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots.path_join("week-history-%dx%d.png" % [resolution.x, resolution.y]))
		state.astronomy.announced = 1
	# Render the actual duel presenter into the same framed rail, including a
	# resisted dispel: its specialization entry must not steal the outcome.
	var presenter: Node = load("res://src/duel/view.gd").new()
	presenter.profile = profile
	presenter.settings = settings
	presenter.mode_select = OptionButton.new()
	presenter.mode_select.add_item("Practice AI")
	presenter.add_child(presenter.mode_select)
	presenter.battle_history = view.global_history
	for success: bool in [true, false]:
		var duel := _position(0)
		duel._enchant("ENLH", 1, 1, ELCatalog.rule(profile, "ENLH"))
		if not success:
			duel.heroes[1].spec = "MSEN"
			duel.expected_specs = true
			duel.spec_expect = [100, 100]
		presenter.duel = duel
		presenter._history_round = 0
		var rail := view.global_history
		rail.clear()
		duel.event.connect(func(event: Dictionary):
			presenter._history_remember(event)
			presenter._note_history(event))
		_trigger(duel, "ENDS")
		ELAstronomicalEvents.turn_start(duel)
		for i in rail.entries.size():
			rail.entries[i].age = 10.0
			if rail.entries[i].kind == "astronomical": rail._open = i
		rail._entered = 10.0
		rail.queue_redraw()
		check(rail._open >= 0 and not rail.entries[rail._open].targets.back().detail.is_empty(), "the rendered duel card explains a successful or resisted dispel")
		if not shots.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots.path_join("duel-dispel-%s.png" % str(success)))
	presenter.free()
	view.queue_free()
	await process_frame
	settings.remove_meta("first_tutorial")
