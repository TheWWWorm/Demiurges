extends SceneTree
## How hard every ordinary opponent of the original campaign would be in the
## Expedition. Each one that has a face, a book the rules know and no battle
## script fights the same eight authored books, moving first and second, at the
## level and life the Expedition gives that act. The pools in
## ELExpeditionEncounters were widened from this table: a newcomer had to fall
## within the range of the opponents already there.
##
##   godot --headless --path game --script ../tools/expedition_opponent_survey.gd -- \
##     --el2=<folder> --output=<file.jsonl> [--shard=0/16] [--kinds=fight,elite] [--nodes=8000]
##     [--unplaced]      only the opponents the campaign defines but never places
##     [--list=<file>]   only the named ones: lines "act|kind|map|mob"
##     [--repeats=1]     how often to go through the sixteen duels (3 with --sweep)
##     [--tactics]       with the faction plans the Expedition works into the books
##     [--opening]       only the first duel of a run: level 1, 10 life
##     [--sweep=<file>]  guardians at trial strengths: lines "act|map|mob|level|life"
##     [--runs=16:200]   the duels real runs of a rules version hold, one from each seed
##
## Both sides are played by the computer with a small fixed budget, so the
## numbers compare opponents with each other; they are no win rates of players.

const Books := preload("expedition_combat_balance.gd")
const MAPS := ["e2mission11", "e2mission12_52", "e2mission13", "e2mission14", "e2mission21", "e2mission22_53", "e2mission23",
	"e2mission24_32", "e2mission31_41_51", "e2mission33", "e2mission34_44_54", "e2mission42", "e2mission43", "e2mission50"]
const PLAYER_LEVEL := [2, 4, 6]
const PLAYER_LIFE := [26, 30, 34]

var profile: ELProfile

func _arg(name: String, fallback := "") -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	profile = ELProfile.new()
	if not profile.mount("el2", _arg("el2")):
		printerr("Etherlords II was not found: --el2=<folder>")
		quit(1)
		return
	ELCombatSearch.smart_engine = true
	ELCombatSearch.smart_engine_info = "full"
	ELCombatSearch.smart_engine_budget = int(_arg("nodes", "8000"))
	ELCombatSearch.smart_engine_ms = 0
	ELCombatSearch.search_ms = 50
	ELCombatSearch.smart_engine_prove = 0
	ELCombatSearch.smart_engine_beyond = 0
	var shard := _arg("shard", "0/1").split("/")
	var output := FileAccess.open(_arg("output", "user://opponents.jsonl"), FileAccess.WRITE)
	var index := 0
	for job: Callable in _jobs():
		index += 1
		if index % int(shard[1]) != int(shard[0]): continue
		var row: Dictionary = job.call()
		if not row.is_empty():
			output.store_line(JSON.stringify(row))
			output.flush()
	print("OPPONENT SURVEY: done ", _arg("shard", "0/1"))
	quit()

func _jobs() -> Array[Callable]:
	var jobs: Array[Callable] = []
	if not _arg("sweep").is_empty():
		for line: String in FileAccess.get_file_as_string(_arg("sweep")).split("\n", false):
			var parts := line.strip_edges().split("|")
			jobs.append(_sweep.bind([parts[1], parts[2]], int(parts[0]) - 1, int(parts[3]), int(parts[4])))
		return jobs
	if not _arg("list").is_empty():
		for line: String in FileAccess.get_file_as_string(_arg("list")).split("\n", false):
			var parts := line.strip_edges().split("|")
			jobs.append(_survey.bind([parts[2], parts[3]], int(parts[0]) - 1, parts[1], parts[1] == "opening"))
		return jobs
	if not _arg("runs").is_empty():
		var plan := _arg("runs").split(":")
		for number in int(plan[1]):
			for act in 3:
				for kind: String in _arg("kinds", "fight,elite,boss").split(","): jobs.append(_encounter.bind(int(plan[0]), 7001 + number * 7919, act, kind))
		return jobs
	var opening := "--opening" in OS.get_cmdline_user_args()
	for source: Array in _candidates():
		for act in 1 if opening else 3:
			for kind: String in _arg("kinds", "fight").split(","): jobs.append(_survey.bind(source, act, kind, opening))
	return jobs

## Every placed opponent once: the same figure with the same book in another
## corner of the campaign is no second opponent.
func _candidates() -> Array[Array]:
	var result: Array[Array] = []
	var seen := {}
	var unplaced := "--unplaced" in OS.get_cmdline_user_args()
	for name: String in MAPS:
		var map := ELAdventureMap.new()
		if not map.load_map(profile, name): continue
		var placed := {}
		for object: Dictionary in map.objects: placed[object.name] = true
		var mobs: Array = map.mobs.keys()
		mobs.sort()
		for mob: String in mobs:
			if placed.has(mob) == unplaced: continue
			var foe := ELExpeditionEncounters._opponent(profile, [name, mob], 0)
			if foe.is_empty() or foe.has("scripts"): continue
			var book: Array = foe.cards.duplicate()
			book.sort()
			var key := str(foe.shape) + str(book)
			if seen.has(key): continue
			seen[key] = true
			result.append([name, mob])
	return result

func _survey(source: Array, act: int, kind: String, opening := false) -> Dictionary:
	var foe := ELExpeditionEncounters._opponent(profile, source, 0)
	var elite := kind == "elite"
	# The middle of the act: offset 3 of ELExpeditionEncounters.build.
	foe.level = 1 if opening else 2 + 2 * act + int(elite)
	foe.health = 10 if opening else (14 + 8 * act if elite else 10 + 6 * act) + 3
	var result := {"source": source, "act": act + 1, "kind": "opening" if opening else kind,
		"used": source in ELExpeditionEncounters.FIGHTS[act] or source in ELExpeditionEncounters.ELITES[act]}
	result.merge(_duels(foe, act, 1 if opening else PLAYER_LEVEL[act], 24 if opening else PLAYER_LIFE[act], int(_arg("repeats", "1")), 0, 0, kind if "--tactics" in OS.get_cmdline_user_args() else ""))
	return result

func _sweep(source: Array, act: int, level: int, life: int) -> Dictionary:
	var foe := ELExpeditionEncounters._opponent(profile, source, 0)
	foe.level = level
	foe.health = life
	var boss := ELExpeditionEncounters.BOSSES.find(source)
	if boss >= 0: foe.script_variables = ELExpeditionEncounters.BOSS_VARIABLES[boss].duplicate()
	var result := {"source": source, "act": act + 1, "kind": "boss", "level": level, "life": life}
	result.merge(_duels(foe, act, PLAYER_LEVEL[act], PLAYER_LIFE[act], int(_arg("repeats", "3"))))
	return result

## One duel room of a real run against one of the eight books, the player at the
## strength this survey gives the act.
func _encounter(version: int, run_seed: int, act: int, kind: String) -> Dictionary:
	var run := ELExpeditionRun.new()
	if not run.create(profile, ELExpeditionRun.starters(profile)[0].id, run_seed, version): return {"error": run.error}
	run._reset(profile, run.preset, run_seed, act + 1)
	var rooms: Array = run._nodes.values().filter(func(room: Dictionary) -> bool: return room.kind == kind)
	var room: Dictionary = rooms[run_seed % rooms.size()]
	var foe := run.opponent_at(room.id)
	var result := {"id": foe.id, "version": version, "seed": run_seed, "act": act + 1, "kind": kind, "floor": room.floor, "level": foe.level, "life": foe.health, "strategy": foe.get("strategy_id", "")}
	result.merge(_duels(foe, act, PLAYER_LEVEL[act], PLAYER_LIFE[act], 1, 4, run_seed))
	return result

func _duels(foe: Dictionary, act: int, level: int, life: int, rounds_of := 1, limit := 0, salt := 0, tactics := "") -> Dictionary:
	var wins := 0
	var games := 0
	var margin := 0.0
	var rounds := 0
	var unfinished := 0
	var plans: Array[Array] = []
	for repeat in rounds_of:
		for faction: String in Books.FACTIONS:
			for style: String in ["pressure", "engine"]:
				for first in 2: plans.append([faction, style, first])
	if limit > 0:
		# Spread a short sample over factions, styles and who opens.
		var picked: Array[Array] = []
		for step in limit: picked.append(plans[(salt + step * 5) % plans.size()])
		plans = picked
	for plan: Array in plans:
		var hero := {"faction": plan[0], "cards": Books.BOOKS[plan[0]][plan[1]].duplicate(), "health": life, "level": level,
			"skills": {"PRVD": 0}, "specialization": "NONE", "artifacts": []}
		ELCombatSearch.reset_caches()
		var enemy := foe.duplicate(true)
		if not tactics.is_empty(): enemy = ELExpeditionEncounters.apply_tactics(profile, enemy, tactics, act + 1, 3, 7919 + games * 7001)
		var options := {"adventure": true, "players": [hero, enemy], "first_side": plan[2], "arena": foe.arena}
		for key: String in ["scripts", "script_variables", "script_difficulty"]:
			if foe.has(key): options[key] = foe[key]
		var duel := ELDuel.new()
		if not duel.start(profile, 7919 + (salt + games) * 104729, options): return {"error": duel.error}
		duel.smart_sides.assign([0, 1])
		var steps := 0
		while duel.phase != ELDuel.Phase.FINISHED and duel.round_number <= 40 and steps < 900:
			ELPracticeAI.step(duel)
			steps += 1
		games += 1
		rounds += duel.round_number
		if duel.phase != ELDuel.Phase.FINISHED:
			unfinished += 1
			continue
		if duel.winner == 0:
			wins += 1
			margin += float(duel.heroes[0].health) / life
	return {"title": foe.title, "faction": foe.faction, "hero": foe.kind == "hero", "shape": foe.shape, "cards": foe.cards,
		"games": games, "wins": wins, "margin": margin / games, "rounds": float(rounds) / games, "unfinished": unfinished}
