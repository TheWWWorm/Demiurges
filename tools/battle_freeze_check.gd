extends SceneTree
## Battles with random books of every faction, played by the computer
## on both sides in the battle screen, to find one that stands still: an effect,
## a figure's clip or a waiting result that never ends keeps the computer from
## acting for ever, and no rules check can see it.
##
##   godot --headless --path game --script ../tools/battle_freeze_check.gd -- \
##       [--game=el1|el2|both] [--battles=N] [--from=N] [--allods|--with-lia]
##       [--focus=CARD,CARD] [--every] [--speed=N] [--smart] [--think-ms=N] [--workers=N]
##
## A battle's number is its seed: the same number is the same battle. --allods
## adds the Evil Islands books. --focus puts these cards into every book.
## --every deals the books from each faction's list in turn, two copies a card,
## so that a run of 40 battles holds every card of the game.
## --smart runs both sides with the smarter opponent. --think-ms and --workers
## set the compiled player's time per decision and worker count.
## Exits 1 when a battle stood still, broke off or logged a script error.
const STILL := 12000
const NO_COMMAND := 60000

class Catcher extends Logger:
	var lock := Mutex.new()
	var errors: Array[String] = []
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type != Logger.ERROR_TYPE_SCRIPT: return
		lock.lock()
		errors.append("%s (%s:%d %s)" % [rationale if not rationale.is_empty() else code, file.get_file(), line, function])
		lock.unlock()
	func _log_message(_message: String, _error: bool) -> void: pass
	func take() -> Array[String]:
		lock.lock()
		var result := errors.duplicate()
		errors.clear()
		lock.unlock()
		return result

var view: Node
var catcher := Catcher.new()
var failures := 0
var played := 0
var used := {}
var dealt := {}

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
		if arg == "--" + name: return "1"
	return fallback

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	OS.add_logger(catcher)
	if not _arg("think-ms", "").is_empty(): ELCombatSearch.smart_engine_ms = int(_arg("think-ms", ""))
	if not _arg("workers", "").is_empty(): ELCombatSearch.smart_engine_workers = int(_arg("workers", ""))
	view = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	root.add_child(view)
	for i in 10: await process_frame
	catcher.take()
	for game: String in ["el1", "el2"]:
		if not _arg("game", "both") in [game, "both"] or not view.profiles.has(game): continue
		var profile: ELProfile = view.profiles[game]
		if _arg("allods", "") + _arg("with-lia", "") != "":
			var islands := ELAllodsProfile.new()
			if not islands.open(profile, ELAllodsProfile.paths(profile), _arg("with-lia", "") != ""):
				print("SKIP %s: %s" % [game, islands.error])
				continue
			profile = islands
		var books := {}
		for faction: String in ["Red", "Green", "Black", "Blue", "White", "Allods"]:
			if ELCatalog.faction_known(profile, faction): books[faction] = ELCatalog.available_cards(profile, faction)
		var from := int(_arg("from", "1"))
		for number in range(from, from + int(_arg("battles", "20"))): await _battle(game, profile, books, number)
	Engine.time_scale = 1.0
	ELPracticeAI.finish()
	var names := used.keys()
	names.sort()
	print("USED %d: %s" % [names.size(), " ".join(names)])
	print("BATTLE FREEZE: %d battles, %d failure(s)" % [played, failures])
	view.queue_free()
	for i in 5: await process_frame
	quit(1 if failures > 0 or played == 0 else 0)

func _book(books: Dictionary, faction: String, rng: RandomNumberGenerator, size: int) -> Array:
	var cards: Array = books[faction].duplicate()
	if faction not in ["White", "Allods"] and books.has("White"): cards.append_array(books.White)
	var result: Array = []
	for card: String in _arg("focus", "").split(",", false):
		if card in cards: result.append_array([card, card])
	if _arg("every", "") != "":
		while result.size() < size:
			var next: String = cards[int(dealt.get(faction, 0)) % cards.size()]
			dealt[faction] = int(dealt.get(faction, 0)) + 1
			if result.count(next) < 3: result.append_array([next, next])
	while result.size() < size:
		var card: String = cards[rng.randi() % cards.size()]
		if result.count(card) < 4: result.append(card)
	return result.slice(0, size)

## A few runes for cards the book holds.
func _runes(profile: ELProfile, player: Dictionary, rng: RandomNumberGenerator) -> void:
	var keys: Array = (profile as ELAllodsProfile).versions.keys()
	player.formulas = []
	for i in 40:
		player.formulas.append(keys[rng.randi() % keys.size()])
		if not profile.matches(player): player.formulas.pop_back()

func _battle(game: String, profile: ELProfile, books: Dictionary, number: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 7919 + (1 if game == "el1" else 2)
	var factions: Array = books.keys().filter(func(f: String) -> bool: return not books[f].is_empty())
	var players: Array = []
	for side in 2:
		var faction: String = factions[rng.randi() % factions.size()]
		if side == number % 2 and "Allods" in factions: faction = "Allods"
		elif _arg("every", "") != "": faction = factions[(number + side * 2) % factions.size()]
		var player := {"faction": faction, "level": 12, "health": 30}
		if faction == "Allods": player = profile.choice(profile.books.keys()[rng.randi() % profile.books.size()], 12)
		player.cards = _book(books, faction, rng, 15 if game == "el1" else 16)
		if faction == "Allods": _runes(profile, player, rng)
		players.append(player)
	var name := "%s %d %s-%s" % [game, number, players[0].faction, players[1].faction]
	var duel: ELDuel = ELAllodsDuel.new() if profile is ELAllodsProfile else ELDuel.new()
	if not duel.start(profile, number, {"players": players, "adventure": true}):
		print("FAIL: %s: %s" % [name, duel.error])
		failures += 1
		return
	played += 1
	# Demo always plays the original opponent. For smarter play use the same
	# opponent and local auto-combat paths as a duel started from the menu.
	var smart := not _arg("smart", "").is_empty()
	view.demo = not smart
	view.settings.values.duel_ai = 2 if smart else 1
	view._start(game, {}, duel, number)
	if smart:
		view.mode_select.select(0)
		view.settings.values.use_spells = true
		view._set_auto(true)
	Engine.time_scale = float(_arg("speed", "10"))
	var serial := duel.accepted_serial
	var last := {}
	var since := Time.get_ticks_msec()
	var last_command := since
	var engines := {}
	var state := "played"
	while true:
		await process_frame
		if view.duel != duel:
			state = "replaced"
			break
		var now := Time.get_ticks_msec()
		if duel.accepted_serial != serial:
			for entry: Dictionary in duel.accepted:
				if int(entry.serial) <= serial: continue
				last = entry
				used[str(entry.get("card", "")) if entry.kind == "cast" else str(entry.get("key", entry.kind))] = true
			serial = duel.accepted_serial
			last_command = now
			since = now
			var engine := String(ELPracticeAI.last_decision.get("engine", ""))
			engines[engine] = int(engines.get(engine, 0)) + 1
			if duel.smart_sides.has(int(last.side)) != smart or (smart and engine == "original"):
				state = "wrong AI on side %d" % int(last.side)
				break
		# Give the presentation its own time once a think finishes. A stuck
		# worker or a series of discarded thinks cannot extend the hard limit.
		if ELPracticeAI.thinking(duel): since = now
		if duel.phase == ELDuel.Phase.FINISHED and view.ending_over() and not view._presentation_held() and not view._cast_busy(): break
		if duel.round_number > 60:
			state = "long"
			break
		if now - last_command > NO_COMMAND:
			state = "NO COMMAND"
			break
		if now - since > STILL:
			state = "STILL"
			break
	Engine.time_scale = 1.0
	var errors := catcher.take()
	var ok := state in ["played", "long"] and errors.is_empty()
	print("%s: %s %s, round %d, %d commands, engines %s" % ["ok" if ok else "FAIL", name, state, duel.round_number, serial, engines])
	if ok: return
	failures += 1
	for text: String in errors.slice(0, 4): print("    script error: " + text)
	if state not in ["STILL", "NO COMMAND"]: return
	print("    thinking: ", ELPracticeAI.thinking(duel), ", last command: ", last)
	print("    phase %d held %s cast %s presenting %s effect %s hits %s cues %s clips %s overlay %s melee %s clock %.1f events %s" % [duel.phase, view._presentation_held(), view._cast_busy(), view._presenting(),
		str(view._effect_cast.get("card", "")), str(view._hits_waiting), str(view._battle_cues).left(200), view._action_clips_playing(), view._overlay_open(), view._melee_busy(), view.ai_clock, str(view.presentation.events).left(300)])
	for id: int in view.models:
		var model = view.models[id]
		if is_instance_valid(model) and not model.playing: print("    figure %d %s %s: %s stopped at %.0f" % [id, model.template, str(duel.creatures.get(id, {}).get("card", "")), model.clip, model.frame])
