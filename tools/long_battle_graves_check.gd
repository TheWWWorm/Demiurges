extends SceneTree
## A long battle's graveyards (a bee loop: creatures summoned and sacrificed
## again and again, hundreds of copies of a few cards) must not slow every
## refresh of the battle screen. Each screen refresh used to make a tooltip
## for every buried card, so one refresh took 22 ms with 350 dead and 74 ms
## with 1500 (several refreshes a summon or a sacrifice): about ten frames a
## second in a streamed White Lord battle. Each card's cell is now made once
## per refresh.
##
##   godot --headless --path game --script ../tools/long_battle_graves_check.gd
##
## Needs the first game's files (user://profiles.json).

const DEAD := 1500
const LIMIT_MS := 15.0

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	for i in 5: await process_frame
	if not view.profiles.has("el1"):
		print("SKIP: Etherlords I is not installed")
		quit(0)
		return
	view._start("el1", {"players": [{"faction": "Green"}, {"faction": "Red"}]})
	for i in 30: await process_frame
	var duel: ELDuel = view.duel
	check(duel != null, "the battle started")
	if duel == null:
		quit(1)
		return
	for side in 2:
		for i in DEAD / 2:
			duel.heroes[side].grave.append("BEWR" if i % 3 else "MOBE")
	view._refresh()
	var began := Time.get_ticks_usec()
	for i in 5: view._refresh()
	var each := (Time.get_ticks_usec() - began) / 5000.0
	check(each < LIMIT_MS, "a refresh with %d dead takes %.1f ms (under %.0f)" % [DEAD, each, LIMIT_MS])
	var panel: ELCombatGapPanel = view.gap_panels[0] if not view.gap_panels.is_empty() else null
	check(panel != null, "the readout panel is there")
	if panel != null:
		var rows: Array = panel.content.get("graves", [])
		var cells := 0
		var right := true
		for row: Dictionary in rows:
			cells += (row.cells as Array).size()
			for cell: Dictionary in row.cells:
				if not String(cell.tooltip).contains(duel.card_name("BEWR")) and not String(cell.tooltip).contains(duel.card_name("MOBE")): right = false
		check(cells == DEAD, "every buried card has its cell (%d of %d)" % [cells, DEAD])
		check(right, "each cell's tooltip names its card")
	print("LONG BATTLE GRAVES: %d failure(s)" % fails)
	quit(fails)
