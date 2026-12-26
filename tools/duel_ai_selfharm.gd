extends SceneTree
## Finds moves of the computer opponent that hurt only itself. It plays
## computer-vs-computer duels, and at the start of every hero's next turn goes
## back over each spell and ability that hero played in the turn before: the
## same commands of both heroes are played again from the turn's beginning
## with that one left out. Where they are all still legal without it, the two
## ends are compared.
##
##   harmful   without the command its own side is better off (channels,
##             health, cards in hand, creatures) and nothing is worse for it
##             or better for the other hero
##   idle      nothing but ether and graveyards differs, and the command
##             cost no card
##
## A command whose ether something later in those turns needed, that changed a
## fight, or that left an enchantment in play is never counted. The other
## hero's replies are kept as they were played, so a deterrent that was never
## tested counts as harmful; read the positions before judging a card.
##
##   godot --headless --path game --script ../tools/duel_ai_selfharm.gd -- \
##       [--el2=<folder>] [--pool=pale|campaign|random] [--games=N] \
##       [--shard=I/N] [--seed=N] [--budget=N] [--ai=smart|search|orig] \
##       [--save=<folder>] [--output=<file.jsonl>]
##
## --pool=pale plays the campaign's Pale opponents and campaign every
## unscripted one, at the Expedition's levels, against its reference books;
## random deals both heroes books of any cards the rules know. --budget is
## the engine's positions a command (0: as the game is set, without the time
## limit). Each harmful play is printed, and with --save kept as a duel save.

const Books := preload("expedition_combat_balance.gd")
const MAPS := ["e2mission11", "e2mission12_52", "e2mission13", "e2mission14", "e2mission21", "e2mission22_53", "e2mission23",
	"e2mission24_32", "e2mission31_41_51", "e2mission33", "e2mission34_44_54", "e2mission42", "e2mission43", "e2mission50"]
const ROUND_CAP := 30

var profile: ELProfile
var smart := true
var save := ""
var output: FileAccess
var ctx: ELCombatSearch.Context
var tally := {}
var turns := 0

func _arg(name: String, fallback := "") -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	profile = ELProfile.new()
	var folder := _arg("el2")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if stored is Dictionary: folder = String(stored.get("el2", ""))
	if folder.is_empty() or not profile.mount("el2", folder):
		printerr("Etherlords II was not found: --el2=<folder>")
		quit(1)
		return
	var ai := _arg("ai", "smart")
	smart = ai != "orig"
	ELCombatSearch.smart_engine = ai == "smart"
	ELCombatSearch.smart_engine_workers = 1
	ELCombatSearch.smart_engine_ms = 0
	ELCombatSearch.search_ms = 0
	var budget := int(_arg("budget", "300000"))
	if budget > 0: ELCombatSearch.smart_engine_budget = budget
	save = _arg("save")
	if not _arg("output").is_empty(): output = FileAccess.open(_arg("output"), FileAccess.WRITE)
	ctx = ELCombatSearch.Context.new()
	ctx.edition = "el2"
	ctx.second = true
	ctx.w = ELCombatSearch.steady_weights(true)
	ctx.income = 1.0
	var pool := _arg("pool", "pale")
	var foes: Array[Dictionary] = []
	if pool != "random": foes = _opponents(pool == "pale")
	var shard := _arg("shard", "0/1").split("/")
	for game in int(_arg("games", "8")):
		if game % int(shard[1]) != int(shard[0]): continue
		var random := RandomNumberGenerator.new()
		random.seed = hash([int(_arg("seed", "1")), game])
		var players := _random_players(random) if pool == "random" else _players(foes, game, random)
		_play(game, players, int(random.randi() & 0x7fffffff), random.randi() & 1)
	var rows := tally.keys()
	rows.sort_custom(func(a: String, b: String) -> bool: return tally[a].harmful > tally[b].harmful or (tally[a].harmful == tally[b].harmful and a < b))
	for key: String in rows:
		var row: Dictionary = tally[key]
		print("TALLY %s used=%d judged=%d harmful=%d idle=%d gain=%.2f" % [key, row.used, row.judged, row.harmful, row.idle, row.gain / maxf(1.0, row.judged)])
	print("TOTAL turns=%d" % turns)
	quit()

func _opponents(pale: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for name: String in MAPS:
		var map := ELAdventureMap.new()
		if not map.load_map(profile, name): continue
		var mobs: Array = map.mobs.keys()
		mobs.sort()
		for mob: String in mobs:
			var foe := ELExpeditionEncounters._opponent(profile, [name, mob], 0)
			if foe.is_empty() or foe.has("scripts"): continue
			if pale and foe.faction != "White": continue
			var book: Array = foe.cards.duplicate()
			book.sort()
			if seen.has(str(book)): continue
			seen[str(book)] = true
			foe.source = mob
			result.append(foe)
	return result

func _players(foes: Array[Dictionary], game: int, random: RandomNumberGenerator) -> Array:
	var foe: Dictionary = foes[game % foes.size()].duplicate(true)
	var act := random.randi() % 3
	foe.level = 2 + 2 * act
	foe.health = 13 + 6 * act
	var faction: String = Books.FACTIONS[random.randi() % 4]
	var style: String = ["pressure", "engine"][random.randi() % 2]
	return [{"faction": faction, "cards": Books.BOOKS[faction][style].duplicate(), "health": 26 + 4 * act, "level": 2 + 2 * act,
		"skills": {"PRVD": 0}, "specialization": "NONE", "artifacts": [], "source": faction + " " + style}, foe]

func _random_players(random: RandomNumberGenerator) -> Array:
	var spells := profile.table("CombatSpells")
	var cards: Array[String] = []
	for code: String in spells:
		if ELCatalog.rule(profile, code).is_empty() or spells[code].get("Use", "+") != "+": continue
		if spells[code].get("Color", "") not in ["Red", "Green", "Black", "Blue", "White"]: continue
		cards.append(code)
	cards.sort()
	var result := []
	for side in 2:
		# Two colours a book, half creatures, so that what the cards ask for
		# (Pale creatures, enchantments, graves) turns up.
		var colours := ["Red", "Green", "Black", "Blue", "White"]
		var first: String = colours[random.randi() % 5]
		var second: String = colours[random.randi() % 5]
		var fits := cards.filter(func(code: String) -> bool: return spells[code].Color in [first, second])
		var book: Array[String] = []
		while book.size() < 16:
			var code: String = fits[random.randi() % fits.size()]
			if profile.table("CombatCreatures").has(code) == (book.size() < 8): book.append(code)
		result.append({"faction": first if first != "White" else "Black", "cards": book, "health": 25, "level": 5 + random.randi() % 5,
			"skills": {"PRVD": 0}, "specialization": "NONE", "artifacts": [], "source": first + "/" + second})
	return result

class Step:
	var command := {}
	var side := 0
	var engine := ""
	var label := ""
	## The numbers the command used up, so that those after it keep theirs
	## when it is left out.
	var ids := 0
	var enchantments := 0
	var before := {}

func _play(game: int, players: Array, seed_value: int, first: int) -> void:
	ELCombatSearch.reset_caches()
	var duel := ELDuel.new()
	if not duel.start(profile, seed_value, {"adventure": true, "players": players, "first_side": first}):
		printerr("Cannot start: " + duel.error)
		return
	duel.smart_sides.assign([0, 1] if smart else [])
	var starts := {}
	var logs := {0: [], 1: []}
	var guard := 0
	var turn := -1
	while duel.phase != ELDuel.Phase.FINISHED and duel.round_number <= ROUND_CAP and guard < 900:
		guard += 1
		var side := duel.active_side()
		if duel.phase == ELDuel.Phase.ATTACK and duel.turn_serial != turn:
			turn = duel.turn_serial
			turns += 1
			if starts.has(side): _judge(game, players, starts[side], logs[side], side)
			starts[side] = duel.search_copy()
			logs[side] = []
		var step := Step.new()
		step.side = side
		step.before = {"hand": duel.heroes[side].hand.duplicate()}
		var state := duel.snapshot() if not save.is_empty() else {}
		var stats := {}
		step.command = ELCombatSearch.think(duel, stats).duplicate()
		step.engine = String(stats.get("engine", ""))
		step.label = _label(duel, step.command)
		step.before.state = state
		var ids := duel.next_id
		var enchantments := duel.next_enchantment
		if step.command.get("kind") == "cast": step.command.card = duel.heroes[side].hand[int(step.command.index)]
		if not ELCombatSearch.apply(duel, step.command):
			print("REFUSED %d %s %s" % [game, str(step.command), duel.error])
			ELCombatSearch.forget(duel)
			if not duel.end_phase(): break
			step.command = {"kind": "end_phase"}
		step.ids = duel.next_id - ids
		step.enchantments = duel.next_enchantment - enchantments
		for who in 2: logs[who].append(step)
	for side in 2:
		if starts.has(side) and duel.phase == ELDuel.Phase.FINISHED and duel.winner == 1 - side: _judge(game, players, starts[side], logs[side], side)

func _label(duel: ELDuel, command: Dictionary) -> String:
	match String(command.get("kind", "")):
		"cast":
			var target := int(command.target)
			var where := ""
			if target in [0, 1]: where = "@own hero" if target == duel.active_side() else "@foe hero"
			elif duel.creatures.has(target): where = "@own" if duel.creatures[target].owner == duel.active_side() else "@foe"
			return "cast %s%s" % [duel.heroes[duel.active_side()].hand[int(command.index)], where]
		"ability":
			var id := int(command.id)
			var holder := "hero" if id < 2 else String(duel.creatures[id].card)
			return "use %s %s" % [holder, String(command.key).get_slice(":", 0)]
	return String(command.get("kind", ""))

## The turn `steps` played again from `start`, without step `omit` (-1: all),
## or null when a command is no longer legal.
func _replay(start: ELDuel, steps: Array, omit: int) -> ELDuel:
	var d := start.search_copy()
	for i in steps.size():
		var step: Step = steps[i]
		if i == omit:
			d.next_id += step.ids
			d.next_enchantment += step.enchantments
			continue
		if d.phase == ELDuel.Phase.FINISHED: return d
		if d.active_side() != step.side: return null
		var command := step.command
		if command.kind == "cast":
			var hand: Array = d.heroes[step.side].hand
			var index := int(command.index)
			if index >= hand.size() or hand[index] != command.card: index = hand.find(command.card)
			if index < 0: return null
			command = command.duplicate()
			command.index = index
		if not ELCombatSearch.apply(d, command): return null
	return d

func _worn(holder: Dictionary) -> Array:
	var result := []
	for e: Dictionary in holder.enchantments: result.append("%s/%d" % [e.card, e.owner])
	result.sort()
	return result

## Where `side` stands in `a` against `b`: 1 better, -1 worse, 0 the same, 9
## each in something, or not to be compared.
func _compare(a: ELDuel, b: ELDuel, side: int) -> int:
	var signs := {}
	var x: Dictionary = a.heroes[side]
	var y: Dictionary = b.heroes[side]
	signs[signi(int(x.health) - int(y.health))] = true
	signs[signi(int(x.channels) - int(y.channels))] = true
	signs[signi(x.hand.size() - y.hand.size())] = true
	if _worn(x) != _worn(y): return 9
	for c: Dictionary in a.army(side):
		if not b.creatures.has(c.id) or b.creatures[c.id].owner != side:
			signs[1] = true
			continue
		var e: Dictionary = b.creatures[c.id]
		if e.card != c.card or _worn(e) != _worn(c) or a.in_plane(c.id) != b.in_plane(c.id): return 9
		signs[signi(int(c.power) - int(e.power))] = true
		signs[signi((int(c.toughness) - int(c.damage)) - (int(e.toughness) - int(e.damage)))] = true
		signs[signi(int(e.resting) - int(c.resting))] = true
	for c: Dictionary in b.army(side):
		if not a.creatures.has(c.id) or a.creatures[c.id].owner != side: signs[-1] = true
	if signs.has(1) and signs.has(-1): return 9
	return 1 if signs.has(1) else (-1 if signs.has(-1) else 0)

func _judge(game: int, players: Array, start: ELDuel, steps: Array, side: int) -> void:
	var played: ELDuel = null
	for i in steps.size():
		var step: Step = steps[i]
		if step.side != side or step.command.kind not in ["cast", "ability"]: continue
		var row: Dictionary = tally.get_or_add(step.label, {"used": 0, "judged": 0, "harmful": 0, "idle": 0, "gain": 0.0})
		row.used += 1
		if played == null: played = _replay(start, steps, -1)
		if played == null: return
		var without := _replay(start, steps, i)
		if without == null: continue
		row.judged += 1
		var gain := 0.0
		var verdict := ""
		if played.phase == ELDuel.Phase.FINISHED:
			# Lost either way, nothing done in the last turn mattered.
			if without.phase == ELDuel.Phase.FINISHED: continue
			verdict = "harmful"
		elif without.phase == ELDuel.Phase.FINISHED:
			continue
		else:
			gain = _worth(played, side) - _worth(without, side)
			row.gain += gain
			var own := _compare(without, played, side)
			var foe := _compare(without, played, 1 - side)
			if (own == 1 and foe in [0, -1]) or (own == 0 and foe == -1): verdict = "harmful"
			elif own == 0 and foe == 0: verdict = "idle"
		if verdict.is_empty(): continue
		row[verdict] += 1
		var place := "%s_%d_%d_%d" % [step.label.replace(" ", "_").replace("@", "_"), game, start.turn_serial, i]
		var record := {"verdict": verdict, "label": step.label, "game": game, "turn": start.turn_serial, "engine": step.engine, "gain": snappedf(gain, 0.01),
			"command": step.command, "books": [players[0].source, players[1].source], "side": side, "turn_log": steps.map(func(s: Step) -> String: return "%d:%s%s" % [s.side, s.label, "" if s.command.kind != "attack" and s.command.kind != "block" else " %d" % int(s.command.id)]),
			"mana_left": int(played.heroes[side].mana), "channels": [int(start.heroes[0].channels), int(start.heroes[1].channels)], "health": [int(start.heroes[0].health), int(start.heroes[1].health)]}
		print("%s %s" % [verdict.to_upper(), JSON.stringify(record)])
		if output != null:
			output.store_line(JSON.stringify(record))
			output.flush()
		if verdict == "harmful" and not save.is_empty():
			var file := FileAccess.open(save.path_join(place + ".json"), FileAccess.WRITE)
			if file != null: file.store_string(JSON.stringify({"format": "etherlords-duel", "version": 1, "state": step.before.state}, "", true, true))

func _worth(d: ELDuel, side: int) -> float:
	ctx.ai = side
	return ELCombatSearch.side_value(ctx, d, side) - ELCombatSearch.side_value(ctx, d, 1 - side)
