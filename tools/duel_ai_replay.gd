extends "res://../tools/duel_ai_bench.gd"
## Replay one edition of a Smart comparison recorded with --moves.
## --run=<directory> --game=el1 [--before=pair:swap:serial --out=<new file>]
## The optional snapshot is the position immediately before an ACCEPT line.

var games := 0
var commands := 0
var capture := {}

func _initialize() -> void:
	var edition := _arg("game", "el1")
	var root := _arg("run", "")
	var before := _arg("before", "")
	var output := _arg("out", "")
	if root.is_empty() or not DirAccess.dir_exists_absolute(root) or before.is_empty() != output.is_empty():
		printerr("Supply --run=<comparison directory> and optionally --before=pair:swap:serial --out=<new file>")
		quit(1)
		return
	profile = ELProfile.new()
	if not profile.mount(edition, _arg(edition, ELContentLibrary.linked_folders().get(edition, ""))):
		printerr("Game files required for ", edition)
		quit(1)
		return
	var books := {}
	for player: Dictionary in _books("preset"):
		books["%s(%d)" % [player.deck, player.level]] = player
	for file: String in DirAccess.get_files_at(root):
		if not file.begins_with(edition + "_") or not file.ends_with(".log"): continue
		var error := _replay_log(root.path_join(file), books, before)
		if not error.is_empty():
			printerr(file, " ", error)
			quit(1)
			return
	if games == 0 or (not before.is_empty() and capture.is_empty()):
		printerr("No matching games or snapshot in ", root)
		quit(1)
		return
	if not output.is_empty() and (FileAccess.file_exists(output) or not ELSafeFile.write_text(output, JSON.stringify(capture, "", true, true))):
		printerr("Cannot create new snapshot ", output)
		quit(1)
		return
	print("REPLAY ", edition, " games=", games, " commands=", commands)
	quit(0)

func _replay_log(path: String, books: Dictionary, before: String) -> String:
	var moves: Array[Dictionary] = []
	var totals := {"a": 0, "b": 0, "draw": 0}
	var result := ""
	for row: String in FileAccess.get_file_as_string(path).split("\n"):
		if row.begins_with("ACCEPT "):
			var command: Variant = JSON.parse_string(row.substr(7))
			if not command is Dictionary: return "invalid ACCEPT"
			moves.append(command)
		elif row.begins_with("GAME "):
			var fields := row.split(" ")
			if fields.size() < 9 or moves.is_empty() or not books.has(fields[3]) or not books.has(fields[5]): return "missing moves or unknown decks in " + row
			var duel := ELDuel.new()
			if not duel.start(profile, int(fields[6].trim_prefix("seed=")), {"players": [books[fields[3]], books[fields[5]]]}):
				return duel.error
			var swap := int(fields[2].trim_prefix("swap="))
			var key := "%s:%d:" % [fields[1].trim_prefix("pair="), swap]
			for move: Dictionary in moves:
				var step := key + str(duel.accepted_serial + 1)
				if duel.phase == ELDuel.Phase.FINISHED or move.get("side") != duel.active_side() or move.get("serial") != duel.accepted_serial + 1:
					return "side or serial mismatch at " + step
				duel.smart_sides = [duel.active_side()]
				if before == step: capture = {"format": "etherlords-duel", "version": 1, "state": duel.snapshot()}
				if not ELCombatSearch.apply(duel, move): return "refused at " + step + " " + duel.error
				var accepted := duel.accepted.back() as Dictionary
				for field: String in accepted:
					if field != "before" and accepted[field] != move.get(field): return field + " mismatch at " + step
			var winner := "draw" if duel.winner < 0 else ("a" if duel.winner == swap else "b")
			if fields[7] != "winner=" + winner or fields[8].strip_edges() != "rounds=" + str(duel.round_number):
				return "outcome mismatch in " + row
			if duel.phase != ELDuel.Phase.FINISHED and not ("ended=time" in row or duel.round_number > ROUND_CAP):
				return "incomplete game " + row
			totals[winner] += 1
			games += 1
			commands += moves.size()
			moves.clear()
		elif row.begins_with("RESULT "):
			result = row.strip_edges()
	if not moves.is_empty() or result != "RESULT a=%d b=%d draw=%d" % [totals.a, totals.b, totals.draw]:
		return "missing or inconsistent totals"
	return ""
