extends SceneTree
## Other players' heroes over a real server: two players with nicknames of
## their own, one sends the heroes of a journey and the other meets them. Run a
## local server first (npx wrangler dev) and name it, never the live one:
##
##   DEMIURGES_LADDER=ws://127.0.0.1:8787/ladder godot --headless --path game
##       --script ../tools/expedition_rivals_check.gd -- --el2=<folder>
##
## It writes keys and journeys, so give it a user folder of its own (APPDATA).

var checks := 0
var failures := 0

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
	var server := OS.get_environment("DEMIURGES_LADDER")
	if not (server.begins_with("ws://127.0.0.1") or server.begins_with("ws://localhost")):
		printerr("Set DEMIURGES_LADDER to a local server.")
		quit(1)
		return
	var source := ELProfile.new()
	if not source.mount("el2", _arg("el2")):
		printerr("Etherlords II was not found: --el2=<folder>")
		quit(1)
		return
	var tag := str(randi() % 100000)
	ELExpeditionLegacy.path = "user://expedition-legacy-rivals-%s.json" % tag
	_player("a")
	var anna := _rivals(source)
	var run := ELExpeditionRun.new()
	run.create(source, str(ELExpeditionRun.starters(source)[0].id), 21, int(_arg("version")) if not _arg("version").is_empty() else ELExpeditionRun.SAVE_VERSION)
	_walk(run)
	ELExpeditionLegacy.note(run)
	var truth: Dictionary = ELExpeditionLegacy.selves(source)["1"].foe
	check(ELExpeditionLegacy.outbox().size() == 1, "A hero waits to be sent")
	# Entering the Expedition without a name: it is asked for before all else.
	var screen := ELExpeditionScreen.new()
	root.add_child(screen)
	screen.build(source)
	screen.rivals = anna
	screen.show_run(null)
	check(anna.needs_name() and screen.find_child("NameField", true, false) != null and screen.find_child("Open_daily", true, false) == null, "A new player is asked for a name first")
	anna.refresh(0)
	await _until(func() -> bool: return not anna._busy and not anna._sending)
	check(anna.nickname.is_empty() and ELExpeditionLegacy.outbox().size() == 1, "Without a nickname nothing is sent")
	check(not (await anna.take_name("x")).is_empty(), "A bad nickname is refused with a reason")
	# Without a connection the name is kept and registered later.
	OS.set_environment("DEMIURGES_LADDER", "ws://127.0.0.1:9/ladder")
	check((await anna.take_name(" Anna   " + tag)).is_empty() and ELExpeditionRivals.saved_name() == "Anna " + tag and anna.nickname.is_empty() and not anna.needs_name(), "Offline the name is kept, and one can play")
	await process_frame
	check(screen.find_child("NameField", true, false) == null and screen.find_child("Open_daily", true, false) != null, "The start page opens after it")
	screen.free()
	OS.set_environment("DEMIURGES_LADDER", server)
	anna._named_at = -ELExpeditionRivals.PAUSE
	anna.refresh(0)
	await _until(func() -> bool: return not anna.nickname.is_empty())
	var her := "Anna " + tag
	check(anna.nickname == her, "Once online, the server learns it")
	await _until(func() -> bool: return ELExpeditionLegacy.outbox().is_empty())
	check(ELExpeditionLegacy.outbox().is_empty(), "and the hero goes out")
	anna._asked_at = -ELExpeditionRivals.PAUSE
	anna.refresh(0)
	await _until(func() -> bool: return not anna._busy)
	check(not ELExpeditionLegacy.guests(source).values().any(func(guest: Dictionary) -> bool: return guest.foe.player == her), "Nobody gets their own hero")
	# The other player, on another device.
	_player("b")
	ELExpeditionLegacy.path = "user://expedition-legacy-rivals-%s-b.json" % tag
	var boris := _rivals(source)
	check(not (await boris.take_name("ANNA " + tag)).is_empty(), "Her nickname is hers alone")
	# A name chosen offline may be somebody else's by then: it is asked for again.
	ELLadder.keep_name(her, true)
	boris.refresh(0)
	await _until(func() -> bool: return not boris._sending)
	check(boris.needs_name() and not boris.refused.is_empty(), "One that turns out to be taken is asked for again")
	boris._asked_at = -ELExpeditionRivals.PAUSE
	boris.refresh(0)
	await _until(func() -> bool: return not boris._busy)
	var guests := ELExpeditionLegacy.guests(source)
	check(guests.has("1"), "Another player meets a hero")
	if guests.has("1") and guests["1"].foe.player == her:
		truth.player = her
		check(JSON.stringify(guests["1"].foe, "", true) == JSON.stringify(truth, "", true), "It is hers, exactly as it was, under her name")
	check(FileAccess.get_file_as_string(ELExpeditionLegacy.path).find(ELLadder.own_key()) < 0, "No key is kept with it")
	for path: String in ["user://expedition-legacy-rivals-%s.json" % tag, ELExpeditionLegacy.path]: DirAccess.remove_absolute(path)
	print("EXPEDITION RIVALS: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _player(_name: String) -> void: DirAccess.remove_absolute(ELLadder.PATH)

func _rivals(source: ELProfile) -> ELExpeditionRivals:
	var result := ELExpeditionRivals.new()
	result.profile = source
	root.add_child(result)
	return result

func _until(done: Callable) -> void:
	for frame in 3000:
		if done.call(): return
		await create_timer(0.02).timeout

## To the fall of the first guardian.
func _walk(run: ELExpeditionRun) -> void:
	for step in 200:
		if not run.left_behind.is_empty(): return
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle":
			var duel := run.build_battle()
			duel.heroes[1].health = 0
			duel.phase = ELDuel.Phase.FINISHED
			duel.winner = 0
			run.resolve_battle(duel)
		else:
			var open := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)) and str(option.id).get_slice(":", 0) in ["relic", "skip_relic", "study", "folio_keep", "skip", "leave", "heal", "forage", "elite"])
			run.choose(str((open[-1] if run.phase in ["event", "shop", "reward"] else open[0]).id))
