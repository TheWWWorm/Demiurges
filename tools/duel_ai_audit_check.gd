extends "res://../tools/duel_ai_audit.gd"
## Reproduce the three disappearing attackers found in seed 37. The same
## rules must distinguish a real loss, turn-end expiry and a new instance.
## godot --headless --path game --script ../tools/duel_ai_audit_check.gd -- --el2=<folder>

const Fixtures := preload("res://../tools/duel_fixtures.gd")

func _initialize() -> void:
	profile = ELProfile.new()
	var folder := _arg("el2", ELContentLibrary.linked_folders().get("el2", ""))
	if folder.is_empty() or not profile.mount("el2", folder):
		printerr("Etherlords II files required: pass --el2=<folder>")
		quit(1)
		return
	quiet = true
	var ok := _resolve({"card": "SMVL", "owner": 0}, {"card": "RKWL", "owner": 1})
	ok = ok and replay.expired == 1 and totals.futile == 0
	ok = ok and _resolve({"card": "WTEL", "owner": 0, "enchantments": ["WTLK"]}, {"card": "OGKN", "owner": 1})
	ok = ok and replay.replaced == 1 and totals.futile == 0 and totals.trade == 0
	ok = ok and _resolve({"card": "GROG", "owner": 0}, {"card": "OGKN", "owner": 1})
	ok = ok and totals.futile == 1 and totals.trade == 1
	ok = ok and _resolve({"card": "OGKN", "owner": 0}, {"card": "GROG", "owner": 1})
	ok = ok and totals.chump == 1 and replay.raw_futile == 3 and replay.raw_trade == 2 and replay.unverified == 0
	print("AUDIT CHECK ", "PASS" if ok else "FAIL", " ", replay, " ", totals)
	quit(0 if ok else 1)

func _resolve(attacker: Dictionary, defender: Dictionary) -> bool:
	var duel := Fixtures.build(profile, {"heroes": [{"health": 35}, {"health": 35}], "creatures": [attacker, defender]})
	var bench := CompareAudit.new()
	if duel == null or not _send(bench, duel, {"kind": "attack", "id": 2}): return false
	var declared := {"state": duel.snapshot(), "board": _board(duel)}
	if not _send(bench, duel, {"kind": "end_phase"}): return false
	if not _send(bench, duel, {"kind": "block", "id": 3, "target": 2}): return false
	var before := {"state": duel.snapshot()}
	var fight := exchange.fight_state(duel)
	if not _send(bench, duel, {"kind": "end_phase"}): return false
	var resolved := duel.snapshot()
	var previous := totals.duplicate()
	_after_fight(attacker.card, duel, fight, before, {2: [3]}, false, {}, declared, declared)
	var sides := bench.summary()
	if totals.chump > previous.chump and not String(bench.last_notes.get("chump", "")).contains("#3 GROG (own HP +"):
		return false
	for side in 2:
		for kind: String in ["futile", "trade", "chump"]:
			var expected: int = totals[kind] - previous[kind] if side == (1 if kind == "chump" else 0) else 0
			if sides[side][kind] != expected: return false
	return resolved == duel.snapshot()

func _send(bench: CompareAudit, duel: ELDuel, command: Dictionary) -> bool:
	bench.begin(duel, command)
	var ok := ELPracticeAI.send(duel, command)
	var resolved := duel.snapshot()
	bench.end(duel)
	return ok and resolved == duel.snapshot()
