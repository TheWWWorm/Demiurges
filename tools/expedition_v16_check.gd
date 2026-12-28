extends SceneTree
## Rules 16: wide opponent rosters. The synthetic part needs no game files; the
## roster part reads an installed Etherlords II. Neither touches a checkpoint.
##
##   godot --headless --path game --script ../tools/expedition_v16_check.gd -- \
##     [--el2=<folder>] [--runs=12] [--baseline=<encounters.gd of 0.52.1>]
##
## The synthetic profile holds the same rosters under stand-in books, so who meets
## whom is counted there. --baseline compares every opponent of rules 1-15 with a kept older file, card
## by card; without it their names, levels and life are held to a stored digest.

const Fixture := preload("expedition_fixture.gd")
const ROOT := "user://expedition_v16_check"
const V16 := 16
## Who the rooms of rules 1-15 held in 0.52.1: twelve seeds, every act and room.
const FROZEN := "29abccd73275127bf36e88e58f843ef1"
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	if not ok or not label.begins_with("  "): print(("PASS: " if ok else "FAIL: ") + label.strip_edges())

func _arg(name: String, fallback := "") -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var synthetic := Fixture.profile_at(ROOT)
	check(synthetic != null, "The synthetic profile mounts")
	if synthetic != null:
		_frozen(synthetic, "ExpeditionFixtureRed", "synthetic", 12)
		_casting(synthetic, "ExpeditionFixtureRed", 100)
		_variety(synthetic, "ExpeditionFixtureRed")
		_saves(synthetic, "ExpeditionFixtureRed")
	Fixture.clean(ROOT)
	if not _arg("el2").is_empty():
		var profile := ELProfile.new()
		check(profile.mount("el2", _arg("el2")), "Etherlords II mounts")
		var preset := str(ELExpeditionRun.starters(profile)[0].id)
		_rosters(profile)
		_frozen(profile, preset, "installed", 1)
		_casting(profile, preset, int(_arg("runs", "6")))
		_saves(profile, preset)
	else: print("SKIP: the rosters need --el2=<folder>")
	print("EXPEDITION VERSION 16: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _run_at(profile: ELProfile, preset: String, seed_value: int, version: int, act := 1) -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	if not run.create(profile, preset, seed_value, version): return null
	run.phase = "map"
	run._reset(profile, run.preset, seed_value, act)
	return run

func _duels(run: ELExpeditionRun) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Array in run._route:
		for room: Dictionary in row:
			if run._combat_kind(room) in ELExpeditionRun.COMBAT_ROOMS: result.append(room)
	return result

## Walks the first open lane, so rules 4-15 see the duels already met.
func _walk(run: ELExpeditionRun, floor_number: int) -> void:
	while run.visited.size() < floor_number:
		var open := run.upcoming()
		if open.is_empty(): return
		run.current = open[run.seed_value % open.size()]
		run.visited.append(run.current)
		run.phase = "map"

func _frozen(profile: ELProfile, preset: String, label: String, seeds: int) -> void:
	var old: GDScript = null
	if not _arg("baseline").is_empty():
		old = GDScript.new()
		old.source_code = FileAccess.get_file_as_string(_arg("baseline")).replace("class_name ELExpeditionEncounters\n", "")
		check(old.reload() == OK, label + ": the older encounter file loads")
	var log := PackedStringArray()
	var compared := 0
	var equal := true
	for version in range(1, 16):
		for seed_value in range(1, seeds + 1):
			for act in range(1, 4):
				var run := _run_at(profile, preset, seed_value * 7919, version, act)
				for floor_number in run._route.size():
					for room: Dictionary in run._route[floor_number]:
						if run._combat_kind(room) not in ELExpeditionRun.COMBAT_ROOMS: continue
						if room.kind == "event": run.visited.append(room.id)
						var foe := run._base_opponent_at(room.id)
						log.append("%d %d %s %s %s %s" % [version, seed_value, room.id, foe.get("id", ""), foe.get("level", 0), foe.get("health", 0)])
						if old != null:
							var kind := run._combat_kind(room)
							var met: Array[String] = []
							if version >= 4 and kind != "boss":
								for earlier: String in run.visited:
									var previous: Dictionary = run._nodes[earlier]
									if previous.floor >= room.floor: break
									if run._combat_kind(previous) == kind: met.append(run.opponent_at(earlier).id)
							equal = equal and _untitled(foe) == _untitled(old.build(profile, kind, (act - 1) * run.floors_per_act() + int(room.floor), room.seed, version >= 2, met, run.expanded(), run.floors_per_act()))
							compared += 1
						if room.kind == "event": run.visited.erase(room.id)
					_walk(run, floor_number + 1)
	var digest := "\n".join(log).md5_text()
	if seeds == 12: check(digest == FROZEN, "%s: rules 1-15 hold the opponents of 0.52.1 (%d rooms)" % [label, log.size()])
	if old != null: check(equal and compared >= 400, "%s: rules 1-15 equal the older file card by card (%d duels, equal: %s)" % [label, compared, equal])

## The shown name of a plan is wording, not a rule.
func _untitled(foe: Dictionary) -> Dictionary:
	var result := foe.duplicate()
	result.erase("strategy_title")
	result.erase("strategy_hint")
	return result

## How many different opponents the player meets: 300 runs along random lanes,
## counting the duels of the lane taken, and every duel offered on the way.
func _variety(profile: ELProfile, preset: String) -> void:
	for version: int in [15, V16]:
		var random := RandomNumberGenerator.new()
		random.seed = 16
		var fought_sum := 0
		var duels := 0
		var offered_sum := 0
		var same_floor := 0
		var openings := 0
		var ten_fought: Array[int] = []
		var ten_offered: Array[int] = []
		var all := {}
		var block := {}
		var block_offered := {}
		for number in 300:
			var fought := {}
			var offered := {}
			for act in range(1, 4):
				var run := _run_at(profile, preset, random.randi(), version, act) if act == 1 else _run_at(profile, preset, int(fought.seed), version, act)
				fought.seed = run.seed_value
				while true:
					var open := run.upcoming()
					if open.is_empty(): break
					var beside := {}
					var here := 0
					for id: String in open:
						if run._nodes[id].kind not in ELExpeditionRun.COMBAT_ROOMS: continue
						var name := str(run.opponent_at(id).id)
						offered[name] = true
						beside[name] = true
						here += 1
					if act == 1 and run.visited.is_empty():
						openings += 1
						same_floor += int(beside.size() < here)
					var next := open[random.randi_range(0, open.size() - 1)]
					if run._nodes[next].kind in ELExpeditionRun.COMBAT_ROOMS:
						fought[str(run.opponent_at(next).id)] = true
						duels += 1
					run.current = next
					run.visited.append(next)
					run.phase = "map"
					for cached: String in run._opponents.keys():
						if run._nodes[cached].kind != "boss" and run._nodes[cached].floor > run._nodes[next].floor: run._opponents.erase(cached)
			fought.erase("seed")
			fought_sum += fought.size()
			offered_sum += offered.size()
			all.merge(fought)
			block.merge(fought)
			block_offered.merge(offered)
			if number % 10 == 9:
				ten_fought.append(block.size())
				ten_offered.append(block_offered.size())
				block = {}
				block_offered = {}
		var mean := func(list: Array[int]) -> float: return float(list.reduce(func(a: int, b: int) -> int: return a + b, 0)) / list.size()
		print("VARIETY rules %d: %.1f duels a run, %.1f different opponents fought, %.1f offered; ten runs %.1f fought, %.1f offered; 300 runs %d fought; first floors with a double %d of %d" % [version, duels / 300.0, fought_sum / 300.0, offered_sum / 300.0, mean.call(ten_fought), mean.call(ten_offered), all.size(), same_floor, openings])
		if version == V16: check(same_floor == 0, "300 first floors of rules 16 show three different opponents each")

func _casting(profile: ELProfile, preset: String, runs: int) -> void:
	var figures := {}
	for list: Array in [ELExpeditionEncounters.ROSTER_FIGHTS, ELExpeditionEncounters.ROSTER_ELITES, ELExpeditionEncounters.GUARDIANS]:
		for pool: Array in list:
			for entry: Array in pool: figures[entry[0][1]] = [entry[3], entry[1]]
	var repeats := 0
	var crowded := 0
	var twins := 0
	var unsteady := 0
	var foreign := 0
	var missing := 0
	var strength := 0
	var openers := 0
	for number in runs:
		var seen := {}
		for act in range(1, 4):
			var run := _run_at(profile, preset, 31 + number * 104729, V16, act)
			var rooms := _duels(run)
			for room: Dictionary in rooms:
				if room.kind == "event": run.visited.append(room.id)
			var first := {}
			for room: Dictionary in rooms: first[room.id] = run._base_opponent_at(room.id)
			# Another order, another path and another moment give the same people.
			var again := _run_at(profile, preset, 31 + number * 104729, V16, act)
			_walk(again, 1 + number % 7)
			for room: Dictionary in rooms:
				if room.kind == "event" and room.id not in again.visited: again.visited.append(room.id)
			rooms.reverse()
			for room: Dictionary in rooms: unsteady += int(again._base_opponent_at(room.id) != first[room.id])
			var beside := {}
			var figures_here := {}
			for room: Dictionary in rooms:
				var foe: Dictionary = first[room.id]
				if foe.is_empty() or not figures.has(foe.id):
					missing += 1
					continue
				var known: Array = figures[foe.id]
				repeats += int(seen.has(known[0]))
				seen[known[0]] = true
				if room.kind != "event":
					var place := "%d %s" % [room.floor, known[1]]
					crowded += int(beside.has(place))
					beside[place] = true
					var figure := "%d %s" % [room.floor, known[0]]
					twins += int(figures_here.has(figure))
					figures_here[figure] = true
				var pool: Array = ELExpeditionEncounters.ROSTER_FIGHTS[act - 1]
				match run._combat_kind(room):
					"elite": pool = ELExpeditionEncounters.ROSTER_ELITES[act - 1]
					"boss": pool = ELExpeditionEncounters.GUARDIANS[act - 1]
				foreign += int(not pool.any(func(entry: Array) -> bool: return entry[0][1] == foe.id))
				if act == 1 and int(room.floor) == 1: openers += int(foe.id not in ELExpeditionEncounters.GENTLE or foe.level != 1 or foe.health != 10 or foe.has("strategy_id"))
				if room.kind != "boss":
					var before := ELExpeditionEncounters.build(profile, run._combat_kind(room), (act - 1) * 8 + int(room.floor), room.seed, true, [], true, 8)
					strength += int(before.level != foe.level or before.health != foe.health)
	var label := "%s, %d runs: " % ["synthetic" if _is_synthetic(profile) else "installed", runs]
	check(missing == 0, label + "every duel room has an opponent of the rosters (%d without)" % missing)
	check(repeats == 0, label + "no figure stands in two rooms of one run (%d)" % repeats)
	check(twins == 0, label + "duels of one floor show different figures (%d)" % twins)
	check(crowded == 0, label + "duels of one floor belong to different factions (%d)" % crowded)
	check(unsteady == 0, label + "path and order of inspection change nobody (%d)" % unsteady)
	check(foreign == 0, label + "each opponent comes from the roster of its act and kind (%d)" % foreign)
	check(openers == 0, label + "the first duel is a gentle one at level 1 with 10 life (%d)" % openers)
	check(strength == 0, label + "level and life follow the curve of rules 15 (%d)" % strength)

func _is_synthetic(profile: ELProfile) -> bool:
	return profile.table("Shapes").has("FixtureRed")

func _saves(profile: ELProfile, preset: String) -> void:
	var label := "synthetic: " if _is_synthetic(profile) else "installed: "
	var run := ELExpeditionRun.new()
	check(run.create(profile, preset, 90210, V16) and run.wide_rosters() and int(run.snapshot().version) == V16, label + "a run of rules 16 keeps them")
	var relic := str(run.choices()[0].id)
	check(run.choose(relic), "  " + label + "the first relic is taken")
	if run.phase == "discipline": run.choose("study:none")
	var ahead := {}
	for room: Dictionary in run._route[0]: ahead[room.id] = run.opponent_at(room.id)
	var guardians: Array[Dictionary] = [run.guardian_at(1), run.guardian_at(2), run.guardian_at(3)]
	var back := ELExpeditionRun.new()
	check(back.restore_snapshot(profile, JSON.parse_string(JSON.stringify(run.snapshot()))), label + "a saved run opens")
	check([back.guardian_at(1), back.guardian_at(2), back.guardian_at(3)] == guardians, label + "a saved run keeps its guardians")
	var open: Array[String] = back.available()
	check(not open.is_empty() and open.all(func(id: String) -> bool: return back.opponent_at(id) == ahead[id]), label + "a saved run keeps the duels ahead")
	check(back.choose_node(open[0]) and back.phase == "battle", "  " + label + "the first duel opens")
	var duel := back.build_battle()
	check(duel != null and duel.heroes[1].health == int(ahead[open[0]].health), label + "the duel starts against the opponent shown")
	var again := ELExpeditionRun.new()
	check(again.restore_snapshot(profile, JSON.parse_string(JSON.stringify(back.snapshot()))) and again.opponent_at(open[0]) == ahead[open[0]], label + "a duel room reopens with the same opponent")
	var old := ELExpeditionRun.new()
	old.create(profile, preset, 90210, 15)
	old.choose(relic)
	old.choose("study:none")
	var aged := ELExpeditionRun.new()
	check(aged.restore_snapshot(profile, JSON.parse_string(JSON.stringify(old.snapshot()))) and not aged.wide_rosters() and int(aged.snapshot().version) == 15, label + "a rules 15 save stays at rules 15")

func _rosters(profile: ELProfile) -> void:
	var lists := {"fights": ELExpeditionEncounters.ROSTER_FIGHTS, "elites": ELExpeditionEncounters.ROSTER_ELITES, "guardians": ELExpeditionEncounters.GUARDIANS}
	var hints: Dictionary = ELExpeditionPresenter.GUARDIAN_HINTS
	for name: String in lists:
		for act in 3:
			var figures := {}
			var ids := {}
			var factions := {}
			for entry: Array in lists[name][act]:
				var label := "%s %d %s: " % [name, act + 1, entry[0][1]]
				var foe := ELExpeditionEncounters._opponent(profile, entry[0], 0)
				check(not foe.is_empty(), "  " + label + "the campaign has this opponent with a usable book")
				if foe.is_empty(): continue
				check(foe.faction == entry[1] and foe.shape == entry[3], "  " + label + "faction and figure are recorded truly")
				check(name == "guardians" or not foe.has("scripts"), "  " + label + "an ordinary duel needs no battle script")
				check(not str(foe.title).is_empty() and foe.title != entry[0][1], "  " + label + "it has a name")
				check(ELExpeditionLook.foe_face(profile, foe) != null, "  " + label + "it has a portrait")
				check(name == "guardians" or not ids.has(entry[0][1]), "  " + label + "it is listed once")
				if name == "guardians":
					check(hints.has(entry[0][1]), "  " + label + "the guardian has a hint")
					for script: Dictionary in foe.get("scripts", []): check(not profile.script_bytes(script.name).is_empty(), "  " + label + "its battle script is installed")
				var room := foe.duplicate(true)
				room.level = 3
				room.health = 20
				var duel := ELDuel.new()
				check(duel.start(profile, 1, {"adventure": true, "players": [room.duplicate(true), room], "arena": foe.arena, "first_side": 0}), "  " + label + "its book starts a duel")
				figures[entry[3]] = true
				ids[entry[0][1]] = true
				factions[entry[1]] = int(factions.get(entry[1], 0)) + 1
			print("ROSTER: %s, act %d: %d opponents, %d figures, %s" % [name, act + 1, lists[name][act].size(), figures.size(), factions])
	for act in 3:
		check(ELExpeditionEncounters.ROSTER_FIGHTS[act].size() >= 20, "Act %d has twenty or more ordinary opponents" % (act + 1))
		check(ELExpeditionEncounters.ROSTER_ELITES[act].size() >= 10, "Act %d has ten or more elites" % (act + 1))
	check(failures == 0, "Every roster entry is legal, named and pictured")
