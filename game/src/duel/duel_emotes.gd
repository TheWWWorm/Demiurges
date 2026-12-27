class_name ELDuelEmotes
extends RefCounted
## The remarks heroes and creatures exchange in a duel, shown as a speech bubble at the
## speaker's portrait (ELDuelEmoteView, option "emotes"): the six emotes and
## their words, and, against the computer's Smarter level, what the opponent
## remarks on. A creature that leads the other side has lines of its own
## (ELCreatureLines) and says each once, then the words of its faction.
##
## The opponent speaks up seldom: a greeting now and then, a word when a
## whole turn with its fight (either side's) turned the duel, now and then a
## dry one to a player it is outplaying hard, and one at the end. A turn is
## judged by the reading the battle adviser shows (ELCombatSearch.read): the
## chance to win its hero is left with, against the one it would have had
## with the turn passed. The readings are made on a worker thread, on copies:
## they draw nothing from the duel's random numbers and store nothing on it.

const IDS := ["greetings", "well_played", "thanks", "wow", "oops", "threaten"]
## What the picker calls each emote.
const CAPTIONS := {"greetings": "Greetings", "well_played": "Well played", "thanks": "Thanks", "wow": "Wow!", "oops": "Oops", "threaten": "Threaten"}

## The computer opponent's last word in a duel, won or lost; no emote to choose.
const FAREWELL := "farewell"
## Its dry word to a player it is outplaying: polite, at the worst moment.
const TAUNT := "taunt"

## The words. A hero uses the lines of all, of the faction, and of the
## faction in that game. English here, translated by ELRemakeText. Neither
## the speaker's nor the listener's gender shows in any language.
const LINES := {
	"greetings": ["Greetings.", "So we meet.", "Let us begin."],
	"well_played": ["Well played.", "A fine move.", "You know your craft."],
	"thanks": ["Thank you.", "How generous.", "I can use that."],
	"wow": ["Impressive!", "I did not see that coming!", "What power!"],
	"oops": ["That went badly.", "Not what I had in mind.", "My mistake."],
	"threaten": ["Your end is near.", "You cannot stop this.", "Give up while you can."],
	FAREWELL: ["Well played.", "A worthy duel."],
	TAUNT: ["Well played.", "Thank you.", "Oops.", "Was that the plan?", "Take your time.", "A bold idea.", "Do go on."],
}
const FACTION_LINES := {
	"Red": {
		"greetings": ["Enough talk. Fight!", "The fire is lit."],
		"well_played": ["Ha! A good blow!", "Now that is a fight!"],
		"thanks": ["More wood for the fire."],
		"wow": ["Flames of Chaos!"],
		"oops": ["Bah! I will strike again."],
		"threaten": ["You will burn!", "Chaos is coming for you!"],
		FAREWELL: ["What a fight it was!"],
		TAUNT: ["Warm enough?", "And I was only warming up."],
	},
	"Green": {
		"greetings": ["Life greets you.", "The forest sees you."],
		"well_played": ["There is strength in you."],
		"thanks": ["A gift for the forest."],
		"wow": ["What a storm!"],
		"oops": ["Even oaks fall."],
		"threaten": ["The roots already hold you.", "Nature takes back its own."],
		FAREWELL: ["Life goes on."],
		TAUNT: ["Everything grows. Well, almost.", "It will grow back."],
	},
	"Black": {
		"greetings": ["Enemy identified.", "Flesh against steel."],
		"well_played": ["Efficient.", "Your move is noted."],
		"thanks": ["Useful material."],
		"wow": ["Beyond all calculation!"],
		"oops": ["A flaw in the design."],
		"threaten": ["Steel does not tire.", "You will be taken apart."],
		FAREWELL: ["Result recorded."],
		TAUNT: ["Within tolerance.", "Error noted. Not mine."],
	},
	"Blue": {
		"greetings": ["The wind brings you here.", "Think before you begin."],
		"well_played": ["A sound idea.", "Elegant."],
		"thanks": ["Most kind of you."],
		"wow": ["Thunder from a clear sky!"],
		"oops": ["The wind has turned."],
		"threaten": ["The storm is coming.", "No one catches the wind."],
		FAREWELL: ["The wind will rise again."],
		TAUNT: ["A fascinating theory.", "A draught, perhaps?"],
	},
}
const GAME_LINES := {
	"el1": {
		"Red": {"threaten": ["No law binds Chaos."]},
		"Green": {"threaten": ["You stand against Life itself."]},
		"Black": {"threaten": ["This is the path to perfection."]},
		"Blue": {"threaten": ["Stability will be restored."]},
	},
	"el2": {
		"Red": {"wow": ["Mountain orcs devour me!"]},
		"Green": {"greetings": ["The leaves whispered of you."]},
		"Black": {"threaten": ["The Great Synthesis goes on."]},
		"Blue": {"greetings": ["First a thought, then lightning."]},
	},
}

## Whether `id` is one of the six emotes (for anything that arrives from the
## network).
static func valid(id: Variant) -> bool:
	return id is String and id in IDS

## Every line a hero of `faction` has for `id` (an emote, FAREWELL or TAUNT) in the
## game `edition`.
static func lines(id: String, faction := "", edition := "") -> Array[String]:
	var out: Array[String] = []
	for table: Dictionary in [LINES, FACTION_LINES.get(faction, {}), GAME_LINES.get(edition, {}).get(faction, {})]:
		out.append_array(table.get(id, []))
	return out

## One of those lines in English (ELRemakeText translates it), the `pick`th
## of them counted round; "" for an unknown emote.
static func line(id: String, faction := "", edition := "", pick := 0) -> String:
	var known := lines(id, faction, edition)
	return "" if known.is_empty() else known[posmod(pick, known.size())]

# --- What a turn did -----------------------------------------------------------

## The least share of the chance to win a turn must bring its hero, over the
## turn passed, to be remarked on and to be marvelled at, and what one that
## went wrong throws away. In 163 duels between computer players one turn in
## 24 was that strong, one in 48 that great and one in 40 failed so.
const STRONG := 0.40
const GREAT := 0.55
const FAILED := -0.15
## The chance to win of a hero that is outplaying the other.
const CRUSHING := 0.85
## An army of this many creatures gone at once is a rout.
const ROUT := 2

## A turn's start, kept for judging it when the next one begins: what is read
## then (ELCombatSearch.reading_of), whose turn it is and the armies. Made on
## the main thread, as the rules begin the turn.
static func note(duel: ELDuel) -> Dictionary:
	for table: String in ELCombatAdvisor.TABLES: duel.profile.table(table)
	ELCombatBrain.prepare(duel)
	return {"turn": duel.turn_serial, "mover": duel.attacker, "creatures": [duel.army(0).size(), duel.army(1).size()], "reading": ELCombatSearch.reading_of(duel)}

## What the turn that began with `before` and ended with `now` was worth to
## its hero: {"mover", "chance" (to win, after it), "gain" (over the turn
## passed), "rout" (the other army gone)}; {} when it cannot be told. Slow:
## for a worker thread.
static func weigh(before: Dictionary, now: Dictionary) -> Dictionary:
	var mover := int(before.mover)
	var after := ELCombatSearch.read(now.reading)
	if after.is_empty(): return {}
	var chance := float(after.chance) if int(after.side) == mover else 1.0 - float(after.chance)
	var idle := _passed(before.reading, mover, now.reading.asked.cancel)
	if idle < 0.0: return {}
	return {"mover": mover, "chance": chance, "gain": chance - idle, "rout": [_routed(before, now, 0), _routed(before, now, 1)]}

static func _routed(before: Dictionary, now: Dictionary, side: int) -> bool:
	return int(before.creatures[side]) >= ROUT and int(now.creatures[side]) == 0

## The chance of `mover` to win had it passed its turn; -1 unknown.
static func _passed(reading: Dictionary, mover: int, cancel: Variant) -> float:
	# On a copy: a reading nobody waits for any more may still be at this one.
	var position: ELDuel = reading.position.search_copy()
	var both: Array[int] = [0, 1]
	position.smart_sides = both
	position.search_identity = position.get_instance_id()
	if reading.asked.has("turns"): position.expect_scripts(reading.asked.turns)
	for phase in 3:
		if position.phase == ELDuel.Phase.FINISHED or position.attacker != mover: break
		position.end_phase()
	if position.phase == ELDuel.Phase.FINISHED: return 1.0 if position.winner == mover else 0.0
	var asked := ELCombatSearch.aside(position)
	asked.cancel = cancel
	var got := ELCombatSearch.read({"position": position, "asked": asked})
	if got.is_empty(): return -1.0
	return float(got.chance) if int(got.side) == mover else 1.0 - float(got.chance)

## The emote `speaker` has for the turn `told` (see `weigh`), or "".
static func remark(told: Dictionary, speaker: int) -> String:
	var gain := float(told.gain)
	if int(told.mover) == speaker:
		if gain >= STRONG: return "threaten"
		return "oops" if gain <= FAILED else ""
	if gain >= GREAT: return "wow"
	if gain >= STRONG: return "well_played"
	return "thanks" if gain <= FAILED else ""

## Whether `speaker` is all but winning after that turn and the turn itself was
## a blow to the other side: its own that failed, or one by `speaker` that
## turned the duel, or an army lost. A lead alone is no reason, and a strong
## turn by the other side never is.
static func outplayed(told: Dictionary, speaker: int) -> bool:
	var own := int(told.mover) == speaker
	if (float(told.chance) if own else 1.0 - float(told.chance)) < CRUSHING: return false
	var gain := float(told.gain)
	var rout: bool = told.rout[1 - speaker]
	if own: return gain >= STRONG or rout
	return gain <= FAILED or (rout and gain <= 0.0)

# --- The computer opponent's remarks -------------------------------------------

## Turns (both sides' counted) between two remarks, and remarks a duel.
const TURN_GAP := 4
const DUEL_CAP := 4
const GREETING_CHANCE := 0.4
const GIFT_CHANCE := 0.5
const TAUNT_CHANCE := 0.55
const TAUNT_CAP := 2
const DEFEAT_CHANCE := 0.75
const VICTORY_CHANCE := 0.35
## Answers to the player's own emotes in one duel.
const ANSWER_CAP := 3
const ANSWERS := {"greetings": "greetings", "well_played": "thanks", "threaten": "threaten"}

## The side that speaks, or -1: nobody does.
var speaker := -1
var edition := ""
## The speaker's own dice: never the duel's, nor the engine's shared ones.
var dice := RandomNumberGenerator.new()
var _last: Dictionary = {}
## The turn being weighed on a worker thread: its number, the task and what
## it found.
var _weighing := {}
## Tasks nobody waits for any more, until they stop.
var _stale: Array[int] = []
var _spoken := 0
var _spoken_turn := -1000
var _answered := 0
var _taunts := 0
## The last emote and line said, kept from duel to duel.
var _last_id := ""
var _last_line := ""
## The lines of its own a creature has said in this duel.
var _own_said := {}

func _init() -> void:
	dice.randomize()

## Whether the opponent may speak in this kind of battle: `context` holds
## "option" (the setting), "level" (the duel AI's, 2 is Smarter), and true
## for anything that keeps the opponent silent.
static func allowed(context: Dictionary) -> bool:
	if not context.get("option", false) or int(context.get("level", 0)) < 2: return false
	for reason: String in context:
		if reason not in ["option", "level"] and context[reason]: return false
	return true

## A battle opens (`fresh`) or goes on from a save; `side` speaks, -1 nobody.
func begin(duel: ELDuel, side: int, fresh: bool) -> String:
	speaker = side
	edition = duel.profile.id
	_spoken = 0
	_spoken_turn = -1000
	_answered = 0
	_taunts = 0
	_own_said = {}
	# A turn half played cannot be judged.
	drop()
	_last = note(duel) if fresh and side >= 0 else {}
	if side < 0 or not fresh or dice.randf() >= GREETING_CHANCE: return ""
	return "greetings"

## A new turn begins with `now` (`note`; {} when nobody is to speak of the one
## it ends): the one before it is weighed, if it may be spoken of. What there is
## to say comes from `heard`.
func turned(now: Dictionary, quiet := false) -> void:
	var before := _last
	_last = now
	drop()
	if speaker < 0 or quiet or before.is_empty() or now.is_empty() or int(now.turn) != int(before.turn) + 1: return
	if _spoken >= DUEL_CAP or int(now.turn) - _spoken_turn < TURN_GAP: return
	var job := {"turn": int(now.turn), "told": {}, "cancel": now.reading.asked.cancel}
	# Not among the few low-priority places, where the opponent thinks.
	job.task = WorkerThreadPool.add_task(func() -> void: job.told = weigh(before, now), true, "Remarks")
	_weighing = job

## What the speaker says of the turn just weighed, or "": asked every frame.
func heard() -> String:
	for task: int in _stale.duplicate():
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_stale.erase(task)
	if _weighing.is_empty() or not WorkerThreadPool.is_task_completed(_weighing.task): return ""
	WorkerThreadPool.wait_for_task_completion(_weighing.task)
	var told: Dictionary = _weighing.told
	var turn := int(_weighing.turn)
	_weighing = {}
	return "" if told.is_empty() else judged(told, turn)

## The remark on the turn `told`, the one before number `turn`, or "".
func judged(told: Dictionary, turn: int) -> String:
	if speaker < 0 or _spoken >= DUEL_CAP or turn - _spoken_turn < TURN_GAP: return ""
	var id := ""
	if _taunts < TAUNT_CAP and _last_id != TAUNT and outplayed(told, speaker) and dice.randf() < TAUNT_CHANCE: id = TAUNT
	else:
		id = remark(told, speaker)
		if id == "thanks" and dice.randf() >= GIFT_CHANCE: return ""
	if id.is_empty() or id == _last_id: return ""
	if id == TAUNT: _taunts += 1
	_spoken += 1
	_spoken_turn = turn
	return id

## Leaves the turn being weighed unspoken of.
func drop() -> void:
	if _weighing.is_empty(): return
	_weighing.cancel.cancelled = true
	_stale.append(int(_weighing.task))
	_weighing = {}

## Waits for every reading (before the game exits: see ELPracticeAI.finish).
func finish() -> void:
	drop()
	for task: int in _stale: WorkerThreadPool.wait_for_task_completion(task)
	_stale.clear()

## The duel is over: the loser's or winner's last word, or "".
func finished(winner: int) -> String:
	if speaker < 0 or winner < 0: return ""
	return FAREWELL if dice.randf() < (VICTORY_CHANCE if winner == speaker else DEFEAT_CHANCE) else ""

## The answer to the player's own emote, or "".
func answer(id: String) -> String:
	if speaker < 0 or _answered >= ANSWER_CAP or not ANSWERS.has(id): return ""
	_answered += 1
	return ANSWERS[id]

## The words for `id` from a hero of `faction`, never the same twice running;
## `creature` (ELCreatureLines.leader) first says what only it would.
func words(id: String, faction: String, creature := "") -> String:
	var own := ELCreatureLines.line(creature, id)
	if not own.is_empty() and not _own_said.has(own):
		_own_said[own] = true
		_last_id = id
		_last_line = own
		return own
	var known := lines(id, faction, edition)
	known.erase(_last_line)
	if known.is_empty(): return ""
	if not id.is_empty(): _last_id = id
	_last_line = known[dice.randi() % known.size()]
	return _last_line
