class_name ELCombatAdvisor
extends RefCounted
## The battle adviser (a remake addition, shown in the battle panel's gap on
## wide screens): each hero's chance to win, and a verdict on the player's
## last move, in the manner of a chess site's game review.
##
## Both are the Smarter computer opponent's (ELCombatSearch.read): every
## position is thought over on a worker thread as that player would play it
## for the side to act, and what it makes of its own choice is put on a curve
## fitted to who went on to win (READING_ODDS). It knows what that player
## knows: both hands, the cards to come and the rolls. The heroes' remarks
## (ELDuelEmotes) are drawn from the same reading.
##
## A move is judged against the one the reading would play: both are played on
## copies of the position they were made from and read on to the same moment
## (ELCombatSearch.worth_after), and the difference between the two chances in
## points names the move (GRADES). The move is the command the rules took,
## whole (ELDuel.accepted: every argument, and the position it was made from).
## A move made before its position was read is judged when the reading arrives.
##
## Choosing attackers and blockers is one decision with the end of the phase:
## while the player sends or recalls creatures or assigns blockers, the
## reading of the position before the first choice is kept, and when the phase
## is ended the whole assignment is judged from there. When a spell or an
## ability is used while an assignment is half made, that cast (with the
## choices before it) is the move judged; the position the spell leaves starts
## a new decision, with the creatures already chosen as its starting point.
##
## Nothing here changes the duel or what the computer opponent plays: readings
## use copies, keep no plans and do not advance the battle's random sequence.

## Verdicts, best first, and the most points of the chance to win a move of
## that name gives away. In computer-vs-computer duels of both games the first
## game's own player gives away under 0.3 points with two moves in three;
## ending the attack phase when something better was to be done gives away 6 to
## 8 points in the middle case, 12 to 15 at the third quartile and about 20 in
## the worst tenth.
enum Grade { BEST, EXCELLENT, GOOD, INACCURACY, MISTAKE, BLUNDER }
const LOSS := [0.3, 1.0, 2.5, 6.0, 14.0]
## The share of the difference between two readings that is really lost: of 518
## pairs of moves played on to the end from the same position, the lesser one
## won that much less often. The rest is what the readings do not see.
const REAL_LOSS := 0.45
## Readings running at once; a position that comes while this many run is
## not read (its move goes unjudged).
const MAX_RUNNING := 3
const TABLES := ["CombatSpells", "CombatCreatures", "HeroTemplates", "Artefacts", "HeroesSpecs", "HeroesStats", "CombatManaIncome", "CombatDecks", "GlobalSpells"]

class Study:
	var task := -1
	var side := 0
	## The position and the request it is read by (ELCombatSearch.reading_of).
	var reading := {}
	## ELCombatSearch._position of the position read.
	var key := 0
	var result := {}
	## The player's move from this position, once made ({"path": the commands
	## the rules took, choices of attackers or blockers first}), and its number.
	var move := {}
	var serial := 0
	## The worth of the reading's own move and of the player's, once compared.
	var compared := false
	var worths := PackedFloat64Array()
	## Whether the player's move loses the duel at once where the reading's
	## own did not: a blunder, though the other loses later all the same.
	var thrown := false
	var dropped := false

## The estimate (0..1) for `side` of the last observed position.
var chance := 0.5
## Whether any position of the battle has been read yet (until then `chance`
## says nothing).
var known := false
## The last judged move: {"grade", "loss" (points of the estimate), "move" and
## "best" (what was played and what the reading liked best, see `_describe`)};
## empty before the first.
var last := {}
## A move is being judged.
var pending := false

var _studies: Array[Study] = []
## The decision under way that the player makes by hand, and the last position
## begun to be read, whoever acts in it.
var _current: Study
var _latest: Study
var _viewer := 0
var _key := 0
var _mark: Array = []
var _duel := 0
var _serial := 0
var _judged := 0
## The decision under way: the side to act and the last command the duel had
## taken (ELDuel.accepted_serial) when it began.
var _side := -1
var _from := 0

## Forgets the battle. Readings still running finish unseen.
func reset() -> void:
	for study: Study in _studies: _drop(study)
	_current = null
	_latest = null
	known = false
	_key = 0
	_mark = []
	_duel = 0
	_side = -1
	_from = 0
	chance = 0.5
	last = {}
	pending = false

## Waits for every reading (before the game exits: see ELPracticeAI.finish).
func finish() -> void:
	for study: Study in _studies:
		if study.task < 0: continue
		study.reading.asked.cancel.cancelled = true
		WorkerThreadPool.wait_for_task_completion(study.task)
		study.task = -1
	_studies.clear()
	_current = null
	_latest = null

func _drop(study: Study) -> void:
	study.dropped = true
	study.reading.asked.cancel.cancelled = true

## The duel after any change. `human` is whether a local player is to act
## here by hand (their move from this position will be judged); `side` is the
## side whose estimate is wanted.
func observe(duel: ELDuel, human: bool, side: int) -> void:
	if duel.get_instance_id() != _duel:
		reset()
		_duel = duel.get_instance_id()
		_from = duel.accepted_serial
		_side = duel.active_side()
		_viewer = side
	if side != _viewer:
		_viewer = side
		chance = 1.0 - chance
	var key := ELCombatSearch._position(duel)
	var mark := [duel.phase, duel.attacker, duel.turn_serial, duel.round_number]
	var own := _commands(duel)
	var decisive := -1
	for i in own.size():
		if String(own[i].kind) in ["cast", "ability", "end_phase"]:
			decisive = i
			break
	# Attackers or blockers being chosen: the decision is still the one begun
	# before the first choice.
	var choosing := decisive < 0 and not own.is_empty() and mark == _mark
	if key == _key or choosing:
		_key = key
		# The same decision, now played by hand or no longer (auto combat). A
		# decision first seen with its choices half made is not judged: the
		# position before them was not read.
		if _current == null and human and own.is_empty():
			if _latest == null or _latest.key != key: _begin(duel)
			_current = _latest
		elif _current != null and not human: _current = null
		return
	if _current != null:
		var path: Array = []
		if decisive >= 0: path = own.slice(0, decisive + 1)
		elif mark != _mark:
			# The turn moved on without an end of the phase from the player.
			path = own.duplicate()
			path.append({"kind": "end_phase"})
		if not path.is_empty():
			_serial += 1
			_current.move = {"path": path}
			_current.serial = _serial
			pending = true
		_current = null
	_key = key
	_mark = mark
	_from = duel.accepted_serial
	_side = duel.active_side()
	# A position left behind unread is of use only if a move is judged by it.
	if _latest != null and _latest.move.is_empty(): _drop(_latest)
	_begin(duel)
	if human: _current = _latest

## The commands the side of the decision under way has had taken since it
## began.
func _commands(duel: ELDuel) -> Array:
	var result: Array = []
	for command: Dictionary in duel.accepted:
		if int(command.serial) > _from and int(command.side) == _side: result.append(command)
	return result

## Collects finished readings and judges the moves they were waited for.
## True when anything shown changed.
func tick() -> bool:
	var before := [last.hash(), pending, chance, known]
	for study: Study in _studies.duplicate():
		if not _done(study): continue
		if study.dropped or study.result.is_empty():
			_studies.erase(study)
			continue
		if study == _latest and not study.compared:
			chance = float(study.result.chance) if study.side == _viewer else 1.0 - float(study.result.chance)
			known = true
		if study.move.is_empty(): continue
		if not study.compared: _compare(study)
		if _done(study):
			_judge(study)
			_studies.erase(study)
	pending = _studies.any(func(study: Study) -> bool: return not study.dropped and not study.move.is_empty())
	return before != [last.hash(), pending, chance, known]

func _done(study: Study) -> bool:
	if study.task < 0: return true
	if not WorkerThreadPool.is_task_completed(study.task): return false
	WorkerThreadPool.wait_for_task_completion(study.task)
	study.task = -1
	return true

## Begins to read the duel's position (`_latest`; null when nothing is to be
## read or too much is).
func _begin(duel: ELDuel) -> void:
	_latest = null
	if duel.phase == ELDuel.Phase.FINISHED:
		if duel.winner >= 0:
			chance = 1.0 if duel.winner == _viewer else 0.0
			known = true
		return
	var running := 0
	for study: Study in _studies:
		if study.task >= 0 and not study.dropped: running += 1
	if running >= MAX_RUNNING:
		_key = 0
		return
	# Rule tables load on first use; load them here so the worker only reads.
	for table: String in TABLES: duel.profile.table(table)
	ELCombatBrain.prepare(duel)
	var study := Study.new()
	study.side = duel.active_side()
	study.reading = ELCombatSearch.reading_of(duel)
	study.key = ELCombatSearch._position(duel)
	# Not among the pool's few low-priority places, where the computer
	# opponent thinks: on a small machine it would wait for this.
	study.task = WorkerThreadPool.add_task(func() -> void: study.result = ELCombatSearch.read(study.reading), true, "Battle adviser")
	_studies.append(study)
	_latest = study

## Reads what the made move leaves, and what the reading's own would have.
func _compare(study: Study) -> void:
	study.compared = true
	var path: Array = study.move.path
	var first: Dictionary = path[0]
	if first.has("before") and int(first.before) != study.key: return
	var position: ELDuel = study.reading.position
	if path.size() == 1 and _canonical(position, study.side, first) == _canonical(position, study.side, study.result.command):
		study.worths = PackedFloat64Array([study.result.value, study.result.value])
		return
	study.task = WorkerThreadPool.add_task(func() -> void:
		var asked: Dictionary = study.reading.asked
		var far := int(study.result.far)
		study.thrown = _loses(position, path, study.side) and not _loses(position, [study.result.command], study.side)
		study.worths = PackedFloat64Array([ELCombatSearch.worth_after(position, [study.result.command], study.side, far, asked), ELCombatSearch.worth_after(position, path, study.side, far, asked)]), true, "Battle adviser")

static func _loses(position: ELDuel, commands: Array, side: int) -> bool:
	var left := position.search_copy()
	for command: Dictionary in commands:
		if left.phase != ELDuel.Phase.FINISHED and not ELCombatSearch.apply(left, command): break
	var lost := left.phase == ELDuel.Phase.FINISHED and left.winner == 1 - side
	if left.scripts != null and left.scripts.search_only: left.scripts.close()
	return lost

## The command as the rules take it, in full: a spell's hand place, card,
## target (as the spell picks it itself, when it does), graveyard or
## enchantment choice and power; an ability's user, key, target, choice and
## amount.
static func _canonical(position: ELDuel, side: int, command: Dictionary) -> Array:
	var kind := String(command.get("kind", ""))
	match kind:
		"cast":
			var index := int(command.get("index", -1))
			var hand: Array = position.heroes[side].hand
			var card := String(hand[index]) if index >= 0 and index < hand.size() else String(command.get("card", ""))
			var target := int(command.get("target", -1))
			var rule := ELCatalog.rule(position.profile, card)
			if rule.get("self", false): target = side
			elif rule.get("opponent", false): target = 1 - side
			return [kind, index, card, target, int(command.get("grave", -1)), int(command.get("power", 0))]
		"ability":
			return [kind, int(command.get("id", -1)), String(command.get("key", "")), int(command.get("target", -1)), int(command.get("choice", -1)), int(command.get("amount", -1))]
		"attack": return [kind, int(command.get("id", -1))]
		"block": return [kind, int(command.get("id", -1)), int(command.get("target", -1))]
	return [kind]

func _judge(study: Study) -> void:
	# A command the copy refuses, or one not made from the position it is
	# looked up in, goes unjudged.
	if study.serial <= _judged or study.worths.size() < 2 or is_nan(study.worths[0]) or is_nan(study.worths[1]): return
	_judged = study.serial
	var position: ELDuel = study.reading.position
	var edition: String = position.profile.id
	var loss := maxf(0.0, ELCombatSearch.reading_chance(edition, position.phase, study.worths[0]) - ELCombatSearch.reading_chance(edition, position.phase, study.worths[1])) * (100.0 if study.thrown else 100.0 * REAL_LOSS)
	var path: Array = study.move.path
	var grade := Grade.BLUNDER
	if path.size() == 1 and _canonical(position, study.side, path[0]) == _canonical(position, study.side, study.result.command): grade = Grade.BEST
	elif not study.thrown:
		for i in LOSS.size():
			if loss <= LOSS[i]:
				grade = i as Grade
				break
	# A phase ended after choosing attackers or blockers is named by the last
	# choice.
	var shown: Dictionary = path.back()
	if String(shown.kind) == "end_phase" and path.size() > 1: shown = path[path.size() - 2]
	last = {"grade": grade, "loss": loss, "move": _describe(study, shown), "best": _describe(study, study.result.command)}

## A command in words' worth of data: {"kind"} with the "card" cast (and
## "power"), or the "creature" (its card) or "hero" (its side) that uses the
## "ability", attacks or blocks.
func _describe(study: Study, command: Dictionary) -> Dictionary:
	var position: ELDuel = study.reading.position
	var about := {"kind": String(command.get("kind", ""))}
	match about.kind:
		"cast":
			if command.has("card"): about.card = command.card
			else:
				var hand: Array = position.heroes[study.side].hand
				var index := int(command.get("index", -1))
				about.card = hand[index] if index >= 0 and index < hand.size() else ""
		"ability", "attack", "block":
			var id := int(command.get("id", -1))
			if position.creatures.has(id): about.creature = String(position.creatures[id].card)
			elif id in [0, 1]: about.hero = id
			if about.kind == "ability": about.ability = String(command.get("key", ""))
	return about
