extends "res://../tools/duel_rules_check.gd"
## Every exercised effect state must survive copying and JSON save restoration.
## Uses the all-card fixtures, then compares one phase of continuation.
## godot --headless --path game --script ../tools/audit_save_state_check.gd
var rows: Array = []
var checked := 0
var failures: Array = []

func _cover_board(variant: int, hand: Array, own: Array, change: Callable, other: Array = ["STWO"]) -> ELDuel:
	var d: ELDuel = super._cover_board(variant, hand, own, change, other)
	if d != null and variant == 2:
		for hero: Dictionary in d.heroes:
			hero.spell_uses = ELSpellCharges.initial(profile, hero, false, {"cards": hero.deck})
			hero.drawn = []
	return d

func _initialize() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	for edition: String in ["el1", "el2"]:
		profile = ELProfile.new()
		assert(profile.mount(edition, str(paths[edition])))
		cover.clear()
		for card: String in profile.table("CombatSpells"):
			var rule := ELCatalog.rule(profile, card)
			if rule.is_empty(): continue
			_cover_card(card)
			if rule.effect == "summon" and profile.table("CombatCreatures").has(card): _cover_creature(card)
			if rule.effect == "enchant":
				if rule.target in ["creature", "any"]: _cover_worn(card)
				if rule.target in ["none", "hero", "any"]: _cover_laid(card)
		var seen := {}
		for name: String in profile.table("Artefacts"):
			var entry := ELDuel.artifact_entry(profile, {"name": name})
			if entry.is_empty() or seen.has(entry.spell): continue
			seen[entry.spell] = true
			_cover_carried(entry.spell, entry)
		for row: Dictionary in cover.values(): rows.append(row.merged({"edition": edition}))
		print("SAVED ", edition, " ", checked, " states; ", failures.size(), " failures")
	var directory := ProjectSettings.globalize_path("res://../build/audit-fixes/results")
	DirAccess.make_dir_recursive_absolute(directory)
	var file := FileAccess.open(directory.path_join("save-state.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checked_states": checked, "failures": failures, "rows": rows}, "\t") + "\n")
	print(JSON.stringify({"checked_states": checked, "failures": failures.size()}))
	quit(0 if checked > 0 and failures.is_empty() else 1)

func _cover_line(tally: Dictionary, build: Callable, commands: Array, label: String) -> void:
	var d: ELDuel = build.call()
	if d == null: return
	var ids: Array = d.creatures.keys()
	var played: Array = []
	for move: Array in commands:
		if d.phase == ELDuel.Phase.FINISHED: break
		var ok := d.end_phase() if int(move[0]) == 0 else ELCombatSearch.apply(d, ELCombatBrain._command_of(d, ids, int(move[0]), int(move[1]), int(move[2]), int(move[3])))
		if not ok: break
		played.append(move)
	if played.is_empty(): return
	checked += 1
	tally.lines += 1
	var problems: Array = []
	var snap := d.snapshot()
	var encoded := JSON.stringify(snap, "", true)
	var copy := d.search_copy()
	if JSON.stringify(copy.snapshot(), "", true) != encoded: problems.append("search copy changed snapshot")
	var restored := ELDuel.new()
	if not restored.restore(profile, {"format": "etherlords-duel", "version": 1, "state": JSON.parse_string(encoded)}):
		problems.append("restore rejected: " + restored.error)
	else:
		if JSON.stringify(restored.snapshot(), "", true) != encoded:
			problems.append("restore changed snapshot")
			for key: String in snap:
				if JSON.stringify(snap[key], "", true) != JSON.stringify(restored.snapshot().get(key), "", true): problems.append("changed field: " + key)
		if d.phase != ELDuel.Phase.FINISHED:
			d.searching = true
			restored.searching = true
			d.end_phase()
			restored.end_phase()
			copy.end_phase()
			if JSON.stringify(d.snapshot(), "", true) != JSON.stringify(restored.snapshot(), "", true): problems.append("restored continuation differed")
			if JSON.stringify(d.snapshot(), "", true) != JSON.stringify(copy.snapshot(), "", true): problems.append("copied continuation differed")
	if problems.is_empty(): tally.agree += 1
	else:
		tally.differ += 1
		var row := {"edition": profile.id, "kind": tally.kind, "code": tally.code, "label": label, "moves": played, "problems": problems}
		failures.append(row)
		if failures.size() <= 15: print("SAVE DIFFERENCE ", JSON.stringify(row))
