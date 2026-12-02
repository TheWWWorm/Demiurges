extends "res://../tools/duel_rules_check.gd"
## Replay authored references and refutation prefixes without writing user progress.
## godot --headless --path game --script ../tools/audit_puzzle_check.gd -- --puzzles --game=el1
func _puzzles() -> void:
	ELPuzzles.remember = false
	var folder := _arg("puzzle-folder", "")
	if not folder.is_empty(): ELPuzzles.folder = folder
	var results: Array = []
	var solved := 0
	var references := 0
	var refused := 0
	var begin_failures := 0
	var stat_failures := 0
	var solved_refutations := 0
	for entry: Dictionary in ELPuzzles.list(profile.id):
		var lines: Array = [["solution", entry.get("solution", [])]]
		for refutation: Dictionary in entry.get("refutations", []): lines.append([String(refutation.get("label", "")), refutation.get("commands", [])])
		for line: Array in lines:
			if line[0] == "solution": references += 1
			var run := ELPuzzles.Run.new()
			var record := {"id":entry.id,"line":line[0],"begin":run.begin_entry(profile,entry,false),"played":0,"refused":"","outcome":"","initial_stats":[],"ice_storm_targets":[]}
			if not record.begin:
				begin_failures += 1
				record.refused=run.error
				results.append(record)
				continue
			var duel: ELDuel=run.duel
			for c: Dictionary in duel.creatures.values():
				var calculated := duel.creature_stats(c)
				if Vector2i(int(c.power),int(c.toughness))!=calculated: record.initial_stats.append({"id":c.id,"card":c.card,"saved":[c.power,c.toughness],"calculated":[calculated.x,calculated.y]})
			stat_failures += record.initial_stats.size()
			for raw: Dictionary in line[1]:
				if duel.phase==ELDuel.Phase.FINISHED: break
				var command := _reference_command(duel,raw)
				if command.get("card")=="ICST":
					for c: Dictionary in duel.army(1-duel.active_side()): record.ice_storm_targets.append({"card":c.card,"resting":c.resting,"plane":duel.in_plane(c.id)})
				if not ELCombatSearch.apply(duel,command):
					record.refused=duel.error
					refused+=1
					break
				record.played+=1
				run.watch()
			record.outcome=run.outcome
			record.reason=run.reason
			if line[0]=="solution":
				if run.outcome=="solved": solved+=1
			elif run.outcome == "solved": solved_refutations += 1
			results.append(record)
	var directory := ProjectSettings.globalize_path("res://../build/audit-fixes/results")
	DirAccess.make_dir_recursive_absolute(directory)
	var file := FileAccess.open(_arg("output", directory.path_join("puzzle-live-" + profile.id + ".json")), FileAccess.WRITE)
	var report := {"edition":profile.id,"references":references,"solved":solved,"refused":refused,"begin_failures":begin_failures,"stat_failures":stat_failures,"solved_refutations":solved_refutations,"refutation_prefixes":results.size()-references}
	file.store_string(JSON.stringify(report.merged({"results":results}), "\t") + "\n")
	print(JSON.stringify(report))
	cases = results.size()
	fights = results.size()
	differed = references - solved + refused + begin_failures + stat_failures + solved_refutations
