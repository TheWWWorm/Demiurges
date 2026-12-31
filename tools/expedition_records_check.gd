extends SceneTree
## Scores, the table of daily roads and the scoreboards of the Expedition.
## With a local server (npx wrangler dev) named in DEMIURGES_LADDER, results
## are sent to it and counted there as well; never name the live one:
##
##   godot --headless --path game --script ../tools/expedition_records_check.gd -- --el2=<folder>
##
## It writes keys and journeys, so give it a user folder of its own (APPDATA).

var checks := 0
var failures := 0
var source := ELProfile.new()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + what)

func _initialize() -> void: _run.call_deferred()

func _arg(name: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return ""

func _run() -> void:
	if not source.mount("el2", _arg("el2")):
		printerr("Etherlords II was not found: --el2=<folder>")
		quit(1)
		return
	ELExpeditionLegacy.path = "user://expedition-legacy-records.json"
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	DirAccess.remove_absolute(ELExpeditionRun.SAVE_PATH)
	_counting()
	_days()
	_saves()
	var server := OS.get_environment("DEMIURGES_LADDER")
	if server.begins_with("ws://127.0.0.1") or server.begins_with("ws://localhost"): await _server()
	else: print("SKIP: no local server in DEMIURGES_LADDER")
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	DirAccess.remove_absolute(ELExpeditionRun.SAVE_PATH)
	print("EXPEDITION RECORDS: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _new(seed_value: int, trial := "standard") -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	run.create(source, str(ELExpeditionRun.starters(source)[0].id), seed_value, ELExpeditionRun.SAVE_VERSION, trial)
	return run

func _settle(run: ELExpeditionRun, wins: bool) -> void:
	var duel := run.build_battle()
	duel.heroes[1 if wins else 0].health = 0
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 0 if wins else 1
	run.resolve_battle(duel)

## Walks on, winning, until `stop` says so or the road ends.
func _walk(run: ELExpeditionRun, stop := Callable()) -> void:
	for step in 600:
		if run.finished() or (stop.is_valid() and stop.call()): return
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle": _settle(run, true)
		else:
			var open := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
			var easy := open.filter(func(option: Dictionary) -> bool: return str(option.id).get_slice(":", 0) in ["relic", "skip_relic", "study", "folio_keep", "skip", "leave", "heal", "forage", "elite", "enter_guardian", "portal_leave", "skip_keystone", "fallen_leave"])
			if easy.is_empty(): easy = open
			if not run.choose(str((easy[-1] if run.phase in ["event", "shop", "reward"] else easy[0]).id)): return

func _counting() -> void:
	var run := _new(77)
	check(ELExpeditionScore.of(run).is_empty() or ELExpeditionScore.of(run).points == 0, "A road not begun has no points")
	_walk(run, func() -> bool: return run.phase == "battle")
	_settle(run, false)
	var first := ELExpeditionScore.of(run)
	check(run.phase == "lost" and first.points == 0 and first.act == 1 and first.floor == 1, "Falling in the first room gives nothing: %s" % first)
	var before := 0
	run = _new(77)
	for act in [2, 3]:
		_walk(run, func() -> bool: return run.act == act)
		var now: int = ELExpeditionScore.of(run).points
		check(now > before + 150 * (act - 1), "Act %d is reached with more points (%d)" % [act, now])
		before = now
	_walk(run)
	var whole := ELExpeditionScore.of(run)
	check(run.phase == "won" and whole.won and whole.act == 3 and whole.floor == 8 and whole.rooms == 23, "A whole road is counted: %s" % whole)
	var sum := 0
	for row: Array in ELExpeditionScore.lines(source, whole, 0): sum += row[1]
	check(sum == whole.points, "The parts shown add up (%d)" % sum)
	check(ELExpeditionScore.count(run.journal, 3).points == whole.points * 160 / 100, "Each trial adds a fifth")
	sum = 0
	for row: Array in ELExpeditionScore.lines(source, ELExpeditionScore.count(run.journal, 3), 3): sum += row[1]
	check(sum == ELExpeditionScore.count(run.journal, 3).points, "  and the parts still add up")
	check(ELExpeditionScore.count(run.journal.slice(run.journal.size() / 2), 0).is_empty(), "Half an account is no score")
	var again := ELExpeditionRun.new()
	check(again.restore_snapshot(source, JSON.parse_string(JSON.stringify(run.snapshot()))) and ELExpeditionScore.of(again) == whole, "It survives saving")
	check(ELExpeditionScore.text(2640) == "2 640" and ELExpeditionScore.text(1005) == "1 005" and ELExpeditionScore.text(90) == "90", "Points are easy to read")

func _daily(date: String, rooms: int) -> ELExpeditionRun:
	var run := ELExpeditionDaily.create(source, date)
	run.begun = rooms + 1
	_walk(run, func() -> bool: return run.phase == "battle" and int(run._nodes[run.current].floor) + 8 * (run.act - 1) >= rooms)
	if not run.finished(): _settle(run, false)
	return run

func _days() -> void:
	var short := _daily("2026-12-01", 1)
	var long := _daily("2026-12-01", 5)
	ELExpeditionLegacy.note(long)
	ELExpeditionLegacy.note(short)
	var days := ELExpeditionLegacy.days()
	check(days.size() == 1 and days[0].tries == 2 and days[0].score == ELExpeditionScore.of(long).points and days[0].floor == int(long._nodes[long.current].floor), "A day keeps its best try: %s" % [days])
	check(long.journal.size() > 5 and ELExpeditionWitness.account(long).is_empty() and long.left_behind.is_empty(), "A daily road is told for its score, but leaves no hero behind")
	ELExpeditionLegacy.note(_daily("2026-12-02", 2))
	check(ELExpeditionLegacy.days().map(func(day: Dictionary) -> String: return day.date) == ["2026-12-02", "2026-12-01"], "The latest day comes first")
	check(ELExpeditionLegacy.scores().keys().size() == 2 and ELExpeditionLegacy.scores()["2026-12-01"].points == days[0].score and ELExpeditionLegacy.owes(), "The best result of each day waits to be sent")
	# A file from before the table: it is filled from the last journeys.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ELExpeditionLegacy.path))
	raw.erase("days")
	raw.erase("scores")
	for row: Dictionary in raw.history: row.erase("score")
	FileAccess.open(ELExpeditionLegacy.path, FileAccess.WRITE).store_string(JSON.stringify(raw))
	var old := ELExpeditionLegacy.days()
	check(old.size() == 2 and old[1].tries == 2 and old[1].score == -1 and old[1].floor == days[0].floor and ELExpeditionLegacy.history().size() == 3, "Days played before are found in the last journeys: %s" % [old])

func _saves() -> void:
	check(not ELExpeditionRun.has_open_save(), "Nothing is saved")
	var run := _new(9)
	run.persist()
	check(ELExpeditionRun.has_open_save(), "A journey under way is worth a question")
	_walk(run, func() -> bool: return run.phase == "battle")
	run.persist()
	check(ELExpeditionRun.has_open_save(), "  also in a duel")
	_settle(run, false)
	run.persist()
	check(ELExpeditionRun.has_save() and not ELExpeditionRun.has_open_save(), "A lost one is not")
	run.phase = "won"
	run.persist()
	check(not ELExpeditionRun.has_open_save(), "  nor a won one")
	FileAccess.open(ELExpeditionRun.SAVE_PATH, FileAccess.WRITE).store_string("{broken")
	check(ELExpeditionRun.has_open_save(), "A file that cannot be read is not thrown away unasked")

func _until(done: Callable) -> void:
	for frame in 1500:
		if done.call(): return
		await create_timer(0.02).timeout

func _server() -> void:
	# The checks before were one long frame, which would time the first request out.
	for frame in 3: await process_frame
	var today := ELExpeditionDaily.today()
	var results := {}
	for name: String in ["Anna", "Boris"]:
		DirAccess.remove_absolute(ELLadder.PATH)
		DirAccess.remove_absolute(ELExpeditionLegacy.path)
		var rivals := ELExpeditionRivals.new()
		rivals.profile = source
		root.add_child(rivals)
		var called := name + " " + str(randi() % 1000000)
		var refused: String = await rivals.take_name(called)
		check(refused.is_empty() and rivals.nickname == called, "%s has a name (%s, %s)" % [name, refused, rivals.nickname])
		var run := _daily(today, 3 if name == "Anna" else 7)
		var road := _new(5)
		_walk(road, func() -> bool: return road.act == 2 and road.phase == "battle")
		_settle(road, false)
		for ended: ELExpeditionRun in [run, road]:
			ended.begun = randi() % 100000
			ELExpeditionLegacy.note(ended)
		rivals.refresh(0)
		await _until(func() -> bool: return ELExpeditionLegacy.scores().is_empty())
		check(ELExpeditionLegacy.scores().is_empty(), "  the results go out")
		rivals.board(today)
		rivals.board(ELExpeditionRivals.ROADS)
		await _until(func() -> bool: return rivals.boards.size() == 2)
		var board: Dictionary = rivals.boards.get(today, {})
		var own: Array = board.get("rows", []).filter(func(row: Dictionary) -> bool: return row.name == called)
		var score := ELExpeditionScore.of(run)
		check(own.size() == 1 and own[0].you and own[0].score == score.points and own[0].act == score.act and own[0].floor == score.floor and own[0].preset == run.preset.id, "  the server counts the day as the game does: %s, %s" % [own, score.points])
		var ordinary: Dictionary = rivals.boards.get("", {})
		check(int(ordinary.get("own", {}).get("score", -1)) == ELExpeditionScore.of(road).points, "  and the ordinary road: %s" % [ordinary.get("own")])
		results[name] = board.own.place
		rivals.queue_free()
	check(results.Boris <= results.Anna, "Who came further stands higher: %s" % results)
