extends SceneTree
## Saves frames of the Expedition screens on the installed second game's art
## (ELMenuKit), for visual checks. Not headless: it renders. Battles are
## settled as wins without playing them. Only the "resume" shot needs a
## checkpoint: it writes one if there is none, and removes it again.
##
##   godot --path game --resolution 1280x720 --script ../tools/expedition_capture.gd -- --shots=<folder> [--el2=<folder>] [--language=en|ru]

const SHOT_SEED := 15000

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _profile() -> ELProfile:
	var folder := _arg("el2", "")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get("el2", ""))
	var profile := ELProfile.new()
	if folder.is_empty() or not profile.mount("el2", folder): return null
	return profile

var _folder := ""

func _shot(name: String) -> void:
	# Live figures are framed over their first frames.
	for i in 45: await process_frame
	await RenderingServer.frame_post_draw
	var path := _folder.path_join(name + ".png")
	root.get_texture().get_image().save_png(path)
	print("saved ", path)

func _first_enabled(run: ELExpeditionRun) -> Dictionary:
	for option: Dictionary in run.choices():
		if not bool(option.get("disabled", false)): return option
	return {}

func _path_to_kind(run: ELExpeditionRun, kind: String, event_index := -1) -> Array[String]:
	var paths := {}
	for row: Array in run.route():
		for node: Dictionary in row:
			if node.floor == 1: paths[node.id] = [node.id]
			if not paths.has(node.id): continue
			if node.kind == kind and (event_index < 0 or int(node.get("event", -1)) == event_index):
				var result: Array[String] = []
				result.assign(paths[node.id])
				return result
			for next: String in node.next:
				if not paths.has(next): paths[next] = paths[node.id] + [next]
	return []

func _win(run: ELExpeditionRun) -> bool:
	if run.phase != "battle": return false
	var duel := run.build_battle()
	if duel == null: return false
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 0
	duel.heroes[0].health = mini(run.max_health, maxi(1, run.health))
	duel.heroes[1].health = 0
	return run.resolve_battle(duel)

func _settle_room(run: ELExpeditionRun) -> bool:
	for attempt in 8:
		if run.phase == "map": return true
		if run.phase == "battle":
			if not _win(run): return false
			continue
		var selected := _first_enabled(run)
		for option: Dictionary in run.choices():
			if option.id in ["leave", "skip", "skip_relic", "heal"] and not bool(option.get("disabled", false)):
				selected = option
				break
		if selected.is_empty() or not run.choose(selected.id): return false
	return run.phase == "map"

func _enter_kind(run: ELExpeditionRun, kind: String, event_index := -1) -> bool:
	while run.phase in ["boon", "discipline", "folio"]:
		if not run.choose(_first_enabled(run).id): return false
	var path := _path_to_kind(run, kind, event_index)
	if path.is_empty(): return false
	for id: String in path:
		if not run.choose_node(id): return false
		if id == path.back(): return true
		if not _settle_room(run): return false
	return false

func _new(profile: ELProfile, preset: String, seed_value: int) -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	if not run.create(profile, preset, seed_value):
		printerr("create: ", run.error)
		return null
	return run

func _lose(run: ELExpeditionRun) -> void:
	for step in 6:
		if run.phase == "battle": break
		run.choose(_first_enabled(run).id)
	var duel := run.build_battle()
	duel.phase = ELDuel.Phase.FINISHED
	duel.winner = 1
	duel.heroes[0].health = 0
	run.resolve_battle(duel)

## A journey on which the opponent of an earlier, lost one is waiting.
func _haunted(profile: ELProfile, preset: String, kind: String) -> ELExpeditionRun:
	var before := _reach(profile, preset, kind)
	before.engravings = {before.deck[0]: ["draw_cast"] if ELExpeditionBuilds.valid("draw_cast") else []}
	_lose(before)
	var run := ELExpeditionRun.new()
	run.create(profile, preset, SHOT_SEED + 5, ELExpeditionRun.SAVE_VERSION, "standard", {"nemesis": before.grudge()})
	while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
	return run

func _enter_room(run: ELExpeditionRun, id: String) -> void:
	for room: String in _path_to(run, id):
		if not _settle_room(run): return
		run.choose_node(room)

func _path_to(run: ELExpeditionRun, id: String) -> Array[String]:
	var from := {}
	for row: Array in run.route():
		for node: Dictionary in row:
			for next: String in node.next: from[next] = node.id
	var result: Array[String] = [id]
	while from.has(result[0]): result.push_front(from[result[0]])
	return result

func _show_finale(screen: ELExpeditionScreen, profile: ELProfile, preset: String, index: int) -> void:
	ELExpeditionEncounters.forced_finale = index
	screen.show_run(_third_act(profile, preset))
	screen._show_guardian(3)
	ELExpeditionEncounters.forced_finale = -1

var _own_name: Array = []

## The scoreboards with made-up players, and a few days of one's own.
func _show_records(screen: ELExpeditionScreen, profile: ELProfile, board: String) -> void:
	ELExpeditionLegacy.path = "user://expedition-legacy-capture.json"
	DirAccess.remove_absolute(ELExpeditionLegacy.path)
	for back in 9:
		var date := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - back * 86400)
		for attempt in 1 + back % 2:
			var run := ELExpeditionDaily.create(profile, date)
			run.begun = back * 10 + attempt
			while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
			for room in 1 + (back * 3) % 7:
				run.choose_node(run.available()[0])
				if room < (back * 3) % 7 and not _settle_room(run): break
			_lose(run)
			ELExpeditionLegacy.note(run)
	var rivals := ELExpeditionRivals.new()
	rivals.profile = profile
	root.add_child(rivals)
	var books := ELExpeditionRun.books(profile)
	for day: String in [ELExpeditionDaily.today(), ELExpeditionRivals.ROADS]:
		var rows := []
		for index in 14:
			rows.append({"name": ["Konnar", "Мирабель", "Steel-100", "Eileen of Vern", "Diamanda", "Странник"][index % 6] + ("" if index < 6 else str(index)), "score": 3620 - index * 241, "act": 4 if index == 0 else clampi(4 - index / 3, 1, 3), "floor": 3 if index == 0 else 8 - index % 8, "won": index < 3, "beyond": index == 0,
				"trial": index % 7, "preset": str(books[index % books.size()].id), "you": index == 4})
		rivals.boards[day] = {"rows": rows, "total": 37, "own": {"place": 5, "score": rows[4].score}}
		rivals._boards_at[day] = Time.get_ticks_msec() + 3600000
	screen.rivals = rivals
	if ELExpeditionRivals.saved_name().is_empty(): ELLadder.keep_name("Diamanda", true)
	screen.show_run(null)
	screen._open_view("daily" if board.is_empty() else "board")
	screen._board = board
	screen._refresh()

func _show_rivals(screen: ELExpeditionScreen, nickname: String) -> void:
	var rivals := ELExpeditionRivals.new()
	rivals.profile = screen.profile
	# The player's own name is put back at the end.
	if _own_name.is_empty(): _own_name = [ELLadder.own_name(), ELLadder.name_waits()]
	ELLadder.keep_name(nickname)
	root.add_child(rivals)
	screen.show_run(null)
	screen.rivals = rivals
	if not nickname.is_empty(): screen._open_view("rivals")
	screen._refresh()

## A road whose act is held by a hero rich in everything a journey can give.
func _show_past(screen: ELExpeditionScreen, profile: ELProfile, preset: String, act: int, player: String) -> void:
	var books := ELExpeditionRun.starters(profile)
	var before := _reach(profile, str(books[2].id), "boss")
	before.act = act
	before.relics.assign(["ether_pump", "tomb_lantern", "harmony_fork", "clan_banner", "aether_prism"])
	var beast: String = before.deck.filter(func(card: String) -> bool: return ELExpeditionBuilds.is_creature(profile, card))[0]
	before.champion = {"card": beast, "power": 4, "toughness": 4, "flags": ["Fly"]}
	before.engravings = {beast: [ELExpeditionBuilds.fitting(profile, str(before.preset.faction), beast, []).filter(func(key: String) -> bool: return key.begins_with("death"))[0]]}
	before.keystones.assign(["power_energy_barrier"])
	var former := ELExpeditionPastSelf.make(before)
	former.foe.player = player
	var run := _third_act(profile, preset) if act == 3 else _reach(profile, preset, "fight")
	run.selves = {str(act): former}
	run._opponents.clear()
	screen.show_run(run)
	screen._show_guardian(act)

func _third_act(profile: ELProfile, preset: String) -> ELExpeditionRun:
	for offset in 60:
		var run := _new(profile, preset, SHOT_SEED + offset)
		var fine := true
		for chapter in 2: fine = fine and _enter_kind(run, "boss") and _win(run) and _settle_room(run)
		if fine and run.act == 3: return run
	return null

func _beyond(profile: ELProfile, preset: String, inside: bool) -> ELExpeditionRun:
	var run := _third_act(profile, preset)
	run.shards.assign(ELExpeditionRun.SHARDS)
	_enter_kind(run, "boss")
	if run.phase == "haven": run.choose("enter_guardian")
	_win(run)
	if inside: run.choose("portal_enter")
	return run

## A route that reaches the wanted room in one of the three acts.
func _reach(profile: ELProfile, preset: String, kind: String, event_index := -1) -> ELExpeditionRun:
	for offset in 60:
		var run := _new(profile, preset, SHOT_SEED + offset)
		if run == null: return null
		for chapter in 3:
			if _enter_kind(run, kind, event_index): return run
			if chapter == 2 or not _enter_kind(run, "boss") or not _win(run) or not _settle_room(run): break
	return null

## Shows the start screen with these records, never the player's own.
func _records(rows: Dictionary) -> void:
	ELExpeditionTrials.records_path = "user://expedition-records-capture-%d.json" % OS.get_process_id()
	var file := FileAccess.open(ELExpeditionTrials.records_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(rows))

func _run() -> void:
	_folder = _arg("shots", "user://expedition_shots")
	DirAccess.make_dir_recursive_absolute(_folder)
	var language := _arg("language", "en")
	OS.set_environment("DEMIURGES_LANGUAGE", language)
	var profile := _profile()
	if profile == null:
		printerr("Etherlords II is required: pass --el2=<folder>")
		quit(2)
		return
	ELRemakeText.use(profile)
	var only := _arg("only", "")
	var screen := ELExpeditionScreen.new()
	root.add_child(screen)
	screen.build(profile)
	var preset: String = ELExpeditionRun.starters(profile)[0].id
	var ready := func() -> ELExpeditionRun:
		var run := _new(profile, preset, SHOT_SEED)
		while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
		return run
	var pick := func(id: String):
		for option: Dictionary in screen.run.choices():
			if str(option.id).begins_with(id):
				screen._select({"kind": "choice", "id": str(option.id), "index": int(str(option.id).get_slice(":", 1)) if id == "replace:" else -1})
				return
	# A run some way into a build: a champion, inscriptions and the relics for them.
	var built := func(run: ELExpeditionRun):
		run.relics.append_array(["clan_banner", "harmony_fork", "echoing_bell"])
		var beasts := run.deck.filter(func(card: String) -> bool: return ELExpeditionBuilds.is_creature(profile, card))
		run.champion = {"card": beasts[0], "power": 4, "toughness": 4, "flags": ["Fly"] as Array[String]}
		for card: String in [beasts[0], beasts[-1]]:
			var fitting := ELExpeditionBuilds.fitting(profile, str(run.preset.faction), card, run.card_engravings(card))
			run._engrave(card, fitting[fitting.size() / 2])
	var shots := {
		"start": func(): screen.show_run(null),
		# Books: the last hero with one still closed, picked; then the third with all open.
		"start-closed": func():
			_records({"act:PNameUSD": 2})
			screen.show_run(null)
			screen._choose_starter(0)
			screen._choose_book(2),
		"start-book": func():
			_records({"act:PNameGSD": 3, "PNameGSD": 1})
			screen.show_run(null)
			screen._choose_starter(2)
			screen._choose_book(2)
			screen._select({"kind": "page", "id": "SPFG", "index": 0}),
		"boon": func(): screen.show_run(_new(profile, preset, SHOT_SEED)),
		"school": func():
			var run := _new(profile, preset, SHOT_SEED)
			run.choose(_first_enabled(run).id)
			screen.show_run(run),
		"map": func(): screen.show_run(ready.call()),
		"map-later": func():
			var run := _new(profile, preset, SHOT_SEED)
			_enter_kind(run, "boss")
			_win(run)
			_settle_room(run)
			for step in 3:
				run.choose_node(run.available()[0])
				_settle_room(run)
			screen.show_run(run),
		"book": func():
			var run: ELExpeditionRun = ready.call()
			run.field_artifact = "mndp"
			run.field_charges = 1
			run.artifact_project = "unsm"
			# An artifact of the game itself beside them.
			run.keepsake_artifact = "RingOfHealing"
			run.relics.append_array(["aether_prism", "duelists_crest", "twin_seal", "silver_scale"])
			run.keystones.append("power_burnout")
			run.reserve.append("FRBL")
			screen.show_run(run)
			screen._show_book(true),
		"gear": func(): screen._show_book(true, "gear"),
		"scout": func():
			screen.show_run(ready.call())
			screen._show_guardian(1),
		"reward": func():
			var run := _reach(profile, preset, "fight")
			_win(run)
			screen.show_run(run)
			pick.call("card:"),
		"place": func():
			var run := _reach(profile, preset, "fight")
			_win(run)
			for option: Dictionary in run.choices():
				if str(option.id).begins_with("card:"):
					run.choose(option.id)
					break
			screen.show_run(run)
			pick.call("replace:"),
		"shop": func():
			var run := _reach(profile, preset, "shop")
			run.gold = 90
			screen.show_run(run),
		"remove": func():
			var run := _reach(profile, preset, "shop")
			run.gold = 90
			screen.show_run(run)
			screen._open_group("shop_remove"),
		"folio": func():
			var run := _new(profile, preset, SHOT_SEED)
			while run.phase in ["boon", "discipline"]: run.choose(_first_enabled(run).id)
			screen.show_run(run)
			pick.call("folio:"),
		"cart": func():
			var run := _reach(profile, preset, "event", ELExpeditionRun.CART_EVENT)
			run.gold = 90
			screen.show_run(run),
		"seek": func():
			var run := _reach(profile, preset, "rest")
			screen.show_run(run)
			screen._open_group("seek")
			pick.call("seek:"),
		"rest-free": func(): screen.show_run(_reach(profile, preset, "rest")),
		"passing": func():
			var run := _reach(profile, preset, "elite")
			run.phase = "reward"
			screen.show_run(run)
			for option: Dictionary in run.choices():
				if option.has("card") and not run.page_notes(str(option.card)).is_empty(): screen._select({"kind": "choice", "id": str(option.id)}),
		"theme": func():
			var run: ELExpeditionRun = ready.call()
			run.sought = "gas"
			run.deck[0] = "DRGS"
			run.deck[1] = "FRGS"
			screen.show_run(run)
			screen._select({"kind": "gear", "id": "gas", "gear": "theme"}),
		"engraver": func(): screen.show_run(_reach(profile, preset, "event", ELExpeditionRun.ENGRAVER_EVENT)),
		"engrave": func():
			var run := _reach(profile, preset, "event", ELExpeditionRun.ENGRAVER_EVENT)
			for option: Dictionary in run.choices():
				if str(option.id).begins_with("engrave_select:"):
					run.choose(option.id)
					break
			screen.show_run(run)
			pick.call("engrave:"),
		"handler": func():
			var run := _reach(profile, preset, "event", ELExpeditionRun.HANDLER_EVENT)
			built.call(run)
			screen.show_run(run),
		"champion": func():
			var run := _reach(profile, preset, "event", ELExpeditionRun.HANDLER_EVENT)
			run.choose("champion_select")
			screen.show_run(run)
			pick.call("champion:"),
		"build-book": func():
			var run: ELExpeditionRun = ready.call()
			built.call(run)
			screen.show_run(run)
			screen._show_book(true),
		"build-champion": func():
			var run: ELExpeditionRun = ready.call()
			built.call(run)
			screen.show_run(run)
			screen._select({"kind": "gear", "id": run.champion.card, "gear": "champion"}),
		"build-reward": func():
			var run := _reach(profile, preset, "elite")
			built.call(run)
			run.relics.append("burin")
			if run.phase == "elite_gate": run.choose(_first_enabled(run).id)
			_win(run)
			while run.phase != "reward": run.choose(_first_enabled(run).id)
			screen.show_run(run)
			pick.call("card:"),
		"build-shop": func():
			var run := _reach(profile, preset, "shop")
			run.gold = 200
			screen.show_run(run)
			pick.call("engrave_select:"),
		"camp": func():
			var run := _reach(profile, preset, "rest")
			run.reserve.append("FRBL")
			run.keystones.append("power_burnout")
			screen.show_run(run),
		"haven": func():
			var run := _reach(profile, preset, "boss")
			for chapter in 2:
				_win(run)
				_settle_room(run)
				_enter_kind(run, "boss")
			run.gold = 120
			screen.show_run(run),
		"relic": func():
			var run := _reach(profile, preset, "elite")
			run.choose(_first_enabled(run).id)
			_win(run)
			screen.show_run(run),
		"reach": func():
			# A relic under the pointer: the cards it works on, and its words explained.
			var run: ELExpeditionRun = null
			for number in 60:
				run = _new(profile, preset, SHOT_SEED + number)
				run.relics.append_array(["inkwell", "elder_mask"])
				if not _enter_kind(run, "elite"): continue
				run.choose(_first_enabled(run).id)
				if _win(run) and run.choices().any(func(option: Dictionary) -> bool: return str(option.id) == "relic:burning_lens"): break
			screen.show_run(run)
			for id: String in screen._offers:
				if id.contains("burning_lens"): screen._draw_info({"kind": "choice", "id": id})
			var words := screen.find_child("Keywords", true, false) as ELExpeditionKeywords
			for i in 6: await process_frame
			for id: String in screen._offers:
				if id.contains("burning_lens"): words.forced = screen._offers[id].get_global_transform() * (screen._offers[id]._words[0][0] as Rect2).get_center(),
		"reach-gear": func():
			(screen.find_child("Keywords", true, false) as ELExpeditionKeywords).forced = Vector2.INF
			screen._select({"kind": "gear", "gear": "relic", "id": "elder_mask"}),
		"elite": func(): screen.show_run(_reach(profile, preset, "elite")),
		"legacy": func():
			var run := _reach(profile, preset, "boss")
			_win(run)
			screen.show_run(run),
		"mirror": func(): screen.show_run(_reach(profile, preset, "event", 1)),
		"spring": func(): screen.show_run(_reach(profile, preset, "event", 0)),
		"reliquary": func(): screen.show_run(_reach(profile, preset, "event", 3)),
		"archive": func(): screen.show_run(_reach(profile, preset, "event", 14)),
		"constructor": func():
			var run := _reach(profile, preset, "event", 18)
			run.field_artifact = "mndp"
			run.field_charges = 1
			screen.show_run(run),
		"journey": func():
			screen.show_run(_reach(profile, preset, "shop"))
			screen._show_journey(true),
		"lost": func():
			var run := _reach(profile, preset, "elite")
			run.choose(_first_enabled(run).id)
			var duel := run.build_battle()
			duel.phase = ELDuel.Phase.FINISHED
			duel.winner = 1
			duel.heroes[0].health = 0
			run.resolve_battle(duel)
			screen.show_run(run),
		"resume": func():
			# Only for this picture, and never over a real checkpoint.
			var lent := not ELExpeditionRun.has_save()
			if lent: (ready.call() as ELExpeditionRun).persist()
			screen.show_run(null)
			screen._begin()
			if lent: DirAccess.remove_absolute(ELExpeditionRun.SAVE_PATH),
		"rehearse": func():
			var run := _reach(profile, preset, "rest")
			run.choose("opening_select")
			screen.show_run(run)
			pick.call("opening_spell:"),
		"craft": func():
			var run := _reach(profile, preset, "event", 1)
			for option: Dictionary in run.choices():
				if str(option.id).begins_with("craft_select:"):
					run.choose(option.id)
					break
			screen.show_run(run)
			pick.call("craft:"),
		"foe": func():
			var run: ELExpeditionRun = ready.call()
			screen.show_run(run)
			screen._show_opponent(run.available()[0]),
		"won": func():
			var run := _reach(profile, preset, "boss")
			for chapter in 3:
				_win(run)
				_settle_room(run)
				if run.phase == "haven": run.choose("enter_guardian")
				elif not run.finished(): _enter_kind(run, "boss")
			if run.phase == "haven": run.choose("enter_guardian")
			if not run.finished(): _win(run)
			screen.show_run(run),
		"save": func(): screen.show_run(ready.call(), "Could not save the expedition."),
		"daily": func():
			screen.show_run(null)
			screen._open_view("daily")
			screen._refresh(),
		"history": func():
			ELExpeditionLegacy.path = "user://expedition-legacy-capture.json"
			for entry: Array in [["elite", 0], ["boss", 0], ["fight", 1]]:
				var run := _reach(profile, preset, entry[0])
				run.begun = entry[1] + hash(entry[0]) % 1000
				_lose(run)
				ELExpeditionLegacy.note(run)
			screen.show_run(null)
			screen._open_view("history")
			screen._refresh(),
		"records-today": func(): _show_records(screen, profile, "today"),
		"records-roads": func(): _show_records(screen, profile, "roads"),
		"records-days": func(): _show_records(screen, profile, "days"),
		"daily-board": func(): _show_records(screen, profile, ""),
		"returning": func(): screen.show_run(_haunted(profile, preset, "fight")),
		"returning-room": func():
			var run := _haunted(profile, preset, "fight")
			screen.show_run(run)
			screen._pick_room(run._returning_room()),
		"adviser": func():
			var before := _haunted(profile, preset, "fight")
			before.nemesis.losses = ELExpeditionRun.ADVICE_AFTER
			var run := ELExpeditionRun.new()
			run.create(profile, preset, SHOT_SEED + 5, ELExpeditionRun.SAVE_VERSION, "standard", {"nemesis": before.nemesis})
			while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
			screen.show_run(run)
			if _arg("idle", "").is_empty(): screen._pick_offer(str(run.choices()[0].id)),
		"fallen": func():
			var run := _haunted(profile, preset, "fight")
			_enter_room(run, run._returning_room())
			_win(run)
			screen.show_run(run)
			screen._pick_offer("fallen:" + run.fallen_pages()[0]),
		"shard-camp": func():
			screen.show_run(_reach(profile, preset, "rest"))
			pick.call("shard"),
		"shard-elite": func():
			screen.show_run(_reach(profile, preset, "elite"))
			pick.call("elite:shard"),
		"foe-armed": func():
			var run := _third_act(profile, preset)
			screen.show_run(run)
			for room: Dictionary in run._nodes.values():
				if room.kind == "elite":
					screen._show_opponent(room.id)
					break,
		"finale": func():
			screen.show_run(_third_act(profile, preset))
			screen._show_guardian(3),
		"finale-konnar": func(): _show_finale(screen, profile, preset, 1),
		"finale-mirabell": func(): _show_finale(screen, profile, preset, 2),
		"finale-alpha": func(): _show_finale(screen, profile, preset, 3),
		"finale-eileen": func(): _show_finale(screen, profile, preset, 4),
		"name": func(): _show_rivals(screen, ""),
		"rivals": func(): _show_rivals(screen, "Анна"),
		"former": func(): _show_past(screen, profile, preset, 1, ""),
		"guest": func(): _show_past(screen, profile, preset, 1, "Анна"),
		"guest-gate": func():
			_show_past(screen, profile, preset, 3, "Анна")
			var run := screen.run
			screen._close_view()
			_enter_kind(run, "boss")
			screen.show_run(run),
		"portal": func(): screen.show_run(_beyond(profile, preset, false)),
		"portal-road": func(): screen.show_run(_beyond(profile, preset, true)),
		"portal-keeper": func():
			screen.show_run(_beyond(profile, preset, true))
			screen._show_guardian(4),
		"portal-lost": func():
			var run := _beyond(profile, preset, true)
			_enter_kind(run, "boss")
			_lose(run)
			screen.show_run(run),
	}
	for name: String in shots:
		if not only.is_empty() and not name in only.split(","): continue
		if name == "gear" and not only.is_empty() and not "book" in only.split(","): shots.book.call()
		shots[name].call()
		await _shot("expedition-" + name + "-" + language)
	if not _own_name.is_empty(): ELLadder.keep_name(_own_name[0], _own_name[1])
	if ELExpeditionLegacy.path.contains("capture"): DirAccess.remove_absolute(ELExpeditionLegacy.path)
	if ELExpeditionTrials.records_path.contains("capture"): DirAccess.remove_absolute(ELExpeditionTrials.records_path)
	ELRemakeText.release()
	quit(0)
