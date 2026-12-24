class_name ELDuelReplayPlayer
extends RefCounted
## Plays back a saved Duel mode replay (ELDuelRecording file): the battle is
## started from the recorded options and seed, and the recorded actions run
## one at a time through the rules. Nothing else may act on the battle while
## it plays. The controls follow the original replay player (TutPlayer panel):
## Play/Pause, Rewind (back to the start, paused), Pause at comment, and in
## editor mode Next command / Next phase / Next turn, which play until that
## point and pause. If the rules refuse a recorded action, playback stops and
## `error` names it; nothing is substituted. An original .rpl file (the
## original's own Duel replays) plays through the same command mapping as the
## combat tutorial, with its recorded comments shown and paused at.
## A remake replay that recorded how its battle ended is checked against it
## when playback ends; a different end is reported like a divergence.

signal changed
signal diverged(message: String)

const NONE := 0
const COMMAND := 1
const PHASE := 2
const TURN := 3

var profile: ELProfile
var data: Dictionary = {}
var path := ""
var duel: ELDuel
var index := 0
var error := ""
var playing := false
## Pause at comment: playback stops before a command that carries a comment.
var pause_at_comment := false
## The pending step of editor mode (COMMAND, PHASE or TURN), or NONE.
var step_mode := NONE
## The end check: null until playback ends (or for a replay with no recorded
## end), then true when the battle ended as recorded, false when not.
var verified: Variant = null
var _running := false
## Original .rpl playback: its decoder and command driver.
var original: ELCombatTutorial
var _turn := 0

func load_file(source: ELProfile, file: String) -> bool:
	profile = source
	path = file
	original = null
	if file.get_extension().to_lower() == "rpl":
		var driver := ELCombatTutorial.new()
		driver.label = "Replay"
		data = {}
		if source.id != "el2" or not driver.load_file(source, file):
			error = "Error loading replay"
			return false
		original = driver
		data = {"name": ELDuelRecording.original_name(driver.replay, file), "labels": ELDuelRecording.original_labels(source, driver.replay),
			"seed": driver.replay.seed_value, "options": driver.start_options()}
		error = ""
		return true
	data = ELDuelRecording.read(file, source.id)
	error = "" if not data.is_empty() else "Error loading replay"
	if not error.is_empty(): return false
	profile = ELAllodsProfile.for_players(source, data.options.get("players", []))
	if profile == null: error = ELAllodsText.say("This duel needs Evil Islands. Switch it on in the main menu.", ELRemakeText.language(source) == "ru")
	return error.is_empty()

## An empty battle of the kind this replay was recorded in.
func new_battle() -> ELDuel:
	return ELAllodsDuel.new() if profile is ELAllodsProfile else ELDuel.new()

## Starts (or restarts) the recorded battle in `target`, paused at the start.
func begin(target: ELDuel) -> bool:
	release()
	duel = target
	index = 0
	error = ""
	playing = false
	step_mode = NONE
	verified = null
	if original != null:
		original.error = ""
		if not original.begin(duel): return _fail(original.error)
		original.duel.gate = original
		_turn = duel.turn_serial
		changed.emit()
		return true
	if not duel.start(profile, int(data.seed), data.options): return _fail(duel.error)
	duel.gate = self
	_turn = duel.turn_serial
	changed.emit()
	return true

func actions() -> Array:
	if original != null: return original.replay.commands
	return data.get("actions", [])

## Original recordings already remap their local player to side 0.
func local_side() -> int:
	return int(data.get("local_side", 0))

## The comment of the next command, or "".
func comment() -> String:
	if not error.is_empty() or done(): return ""
	if original != null: return original.note_text()
	return str(actions()[index].get("note", ""))

## Whether the next command carries a comment.
func has_comment() -> bool:
	if not error.is_empty() or done(): return false
	if original != null: return original.current().get("note") != null
	return actions()[index].has("note")

## Replay editor: the next command's comment becomes `text` (:
## the recorded text is replaced, its other note values kept). An emptied
## comment is removed from remake recordings; an original keeps an empty one.
func set_comment(text: String) -> bool:
	if not error.is_empty() or done(): return false
	if original != null:
		var command: Dictionary = original.current()
		var note: Variant = command.get("note")
		if note == null:
			if text.is_empty(): return true
			command.note = {"text": text, "triples": []}
		else:
			var prefix := ""
			var old := String(note.text)
			# A "#d" preselection prefix stays with the command.
			if old.length() >= 2 and old[0] == "#" and not text.begins_with("#"): prefix = old.left(2)
			note.text = prefix + text
		return true
	var action: Dictionary = actions()[index]
	if text.is_empty(): action.erase("note")
	else: action.note = text
	return true

## The replay as it now stands (with edited comments), ready for the save
## screen: a remake recording, or an original replay written back as .rpl.
func to_recording() -> ELDuelRecording:
	var recording := ELDuelRecording.new()
	recording.edition = profile.id
	recording.local_side = local_side()
	var labels: Array = data.get("labels", ["", "", "", ""])
	for side in 4: recording.labels[side] = str(labels[side]) if side < labels.size() else ""
	var faces: Array = data.get("faces", [])
	for side in 2:
		var template: String = recording.labels[side + 2]
		recording.faces[side] = int(faces[side]) if side < faces.size() else int(profile.table("HeroTemplates").get(template, {}).get("Face", -1))
	if original != null:
		recording.original = original.replay
		recording.rounds = [{"seed": int(data.seed), "options": data.options, "actions": [], "winner": -1, "complete": true}]
		return recording
	recording.rounds = [{"seed": int(data.seed), "options": data.options, "actions": actions().duplicate(true), "winner": int(data.get("winner", -1)), "complete": true}]
	if data.get("terminal") is Dictionary:
		recording.rounds[0].terminal = data.terminal.duplicate(true)
		recording.rounds[0].rules = String(data.get("rules", ""))
	return recording

func done() -> bool:
	return duel == null or index >= actions().size() or duel.phase == ELDuel.Phase.FINISHED

func title() -> String:
	return String(data.get("name", ""))

## TP_Play: play from here, or pause. Playing clears a pending step.
func set_playing(on: bool) -> void:
	playing = on and error.is_empty() and not done()
	if on: step_mode = NONE
	changed.emit()

## Editor-mode step buttons: play until the next command, phase or turn.
func play_step(mode: int) -> void:
	if not error.is_empty() or done(): return
	step_mode = mode
	_turn = duel.turn_serial
	playing = true
	changed.emit()

## Runs the next recorded action. Returns false at the end or on divergence.
func step() -> bool:
	if done() or not error.is_empty():
		playing = false
		changed.emit()
		return false
	var action: Dictionary = actions()[index]
	if original != null:
		if not original.run_current():
			playing = false
			_fail(original.error if not original.error.is_empty() else "Replay diverged at command %d (%s)" % [index, String(action.kind)])
			diverged.emit(error)
			changed.emit()
			return false
		index = original.index
		match step_mode:
			COMMAND: _pause()
			PHASE: if String(action.kind) == "next_phase": _pause()
			TURN: if duel.turn_serial != _turn: _pause()
		if pause_at_comment and not comment().is_empty(): _pause()
		if done(): playing = false
		changed.emit()
		return true
	var ok := _apply(action)
	if not ok:
		playing = false
		_fail("Replay diverged at action %d (%s): %s" % [index, String(action.kind), duel.error if not duel.error.is_empty() else "it no longer applies"])
		diverged.emit(error)
		changed.emit()
		return false
	index += 1
	match step_mode:
		COMMAND: _pause()
		PHASE: if String(action.kind) == "end_phase": _pause()
		TURN: if duel.turn_serial != _turn: _pause()
	# Pause at comment: stop where the next command carries one (it is shown
	# while that command waits).
	if pause_at_comment and not comment().is_empty(): _pause()
	if done():
		playing = false
		if not _verify_end():
			diverged.emit(error)
			changed.emit()
			return false
	changed.emit()
	return true

## Compares the battle's end with the recorded one; false on a difference.
func _verify_end() -> bool:
	var recorded: Variant = data.get("terminal")
	if original != null or recorded is not Dictionary or verified != null: return true
	var now := ELDuelRecording.terminal_state(duel)
	verified = String(recorded.get("digest", "")) == String(now.digest) and int(recorded.get("winner", -2)) == int(now.winner) \
		and [int(recorded.health[0]), int(recorded.health[1])] == now.health
	if verified: return true
	var message := "This replay ended differently from when it was recorded: winner %d, health %d/%d (recorded: winner %d, health %d/%d)." % [
		int(now.winner), int(now.health[0]), int(now.health[1]), int(recorded.get("winner", -1)), int(recorded.health[0]), int(recorded.health[1])]
	var rules := String(data.get("rules", ""))
	if not rules.is_empty() and rules != ELDuelRecording.rules_identity(profile):
		message += " It was recorded with Demiurges %s; this is %s." % [rules, ELDuelRecording.rules_identity(profile)]
	_fail(message)
	return false

func _pause() -> void:
	playing = false
	step_mode = NONE

func _apply(action: Dictionary) -> bool:
	_running = true
	var ok := apply_command(duel, action)
	_running = false
	return ok

## Playback and network play both enter through the ordinary duel commands.
static func apply_command(duel: ELDuel, action: Dictionary) -> bool:
	var ok := false
	var side := int(action.side)
	match String(action.kind):
		"end_phase": ok = duel.active_side() == side and duel.end_phase()
		"cast":
			var hand: Array = duel.heroes[side].hand
			var at := int(action.get("hand_index", -1))
			ok = duel.active_side() == side and at >= 0 and at < hand.size() and hand[at] == String(action.get("card", "")) \
				and duel.cast(at, int(action.get("target", -1)), int(action.get("grave", -1)), int(action.get("power", 0)))
		"artifact": ok = duel.use_artifact(side, int(action.index), int(action.get("target", -1)), int(action.get("choice", -1)))
		"attack", "retreat":
			var id := int(action.id)
			ok = duel.attacks.has(id) == (action.kind == "retreat") and duel.toggle_attack(id)
		"block": ok = duel.assign_block(int(action.id), int(action.target))
		"ability": ok = duel.use_ability(int(action.id), String(action.ability), int(action.get("target", -1)), int(action.get("enchantment", -1)), int(action.get("amount", -1)))
		"console": ok = duel.console_action(action)
		"surrender":
			if duel.phase != ELDuel.Phase.FINISHED:
				duel.heroes[side].health = 0
				duel._check_winner()
				duel.changed.emit()
				ok = true
	return ok

## ELDuel gate: only the player's own recorded actions may run.
func gate_check(target: ELDuel, _action: Dictionary) -> bool:
	return target == duel and _running

func gate_done(_target: ELDuel, _action: Dictionary, _ok: bool) -> void:
	pass

func release() -> void:
	if duel != null and (duel.gate == self or (original != null and duel.gate == original)): duel.gate = null
	playing = false

func _fail(message: String) -> bool:
	if error.is_empty(): error = message
	return false
