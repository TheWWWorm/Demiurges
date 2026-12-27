class_name ELDuelEmotes
extends RefCounted
## The remarks heroes exchange in a duel, shown as a speech bubble at the
## speaker's portrait (ELDuelEmoteView, option "emotes"): the six emotes and
## their words, and, against the computer's Smarter level, what the opponent
## remarks on.
##
## The opponent speaks up seldom: a greeting now and then, a word when a
## whole turn with its fight (either side's) turned the duel, now and then a
## dry one to a player it is outplaying hard, and one at the end. A turn is judged by comparing the board before and after it, from
## what both players can see: health, creatures in play, the number of cards
## in hand, channels. It reads no hand, asks the computer player nothing,
## draws nothing from the duel's random numbers and stores nothing on it.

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

## Health is worth more the less of it is left.
const HEALTH_WEIGHT := 12.0
const HEALTH_SCALE := 8.0
const CARD_WEIGHT := 1.2
const CHANNEL_WEIGHT := 1.5
## An ordinary turn turns its ether into about this much on the board.
const ETHER_YIELD := 0.75
## How far beyond an ordinary turn one must go to be remarked on, and to be
## marvelled at; and how far below nothing a turn that went wrong. In about
## the ether a card costs. In duels between computer players about one turn in
## twenty is strong and one in fifty great; they hardly ever fail one.
const STRONG := 4.0
const GREAT := 8.0
const FAILED := -2.5

## What both players can see of the duel: each side's standing, its channels
## and the ether it has for its turn. Whoever cast an enchantment has half
## its price in it, wherever it lies.
static func measure(duel: ELDuel) -> Dictionary:
	var standing: Array[float] = [0.0, 0.0]
	var channels: Array[int] = [0, 0]
	var ether: Array[int] = [0, 0]
	var creatures: Array[int] = [0, 0]
	var prices: Dictionary = duel.profile.table("CombatSpells")
	for side in 2:
		var hero: Dictionary = duel.heroes[side]
		standing[side] += HEALTH_WEIGHT * log(1.0 + maxf(0.0, float(hero.health)) / HEALTH_SCALE) / log(2.0) + CARD_WEIGHT * hero.hand.size()
		channels[side] = int(hero.channels)
		ether[side] = int(hero.mana)
		_add_enchantments(standing, hero, prices)
	for c: Dictionary in duel.creatures.values():
		var body := maxf(0.0, float(c.power)) + maxf(0.0, float(c.toughness))
		var worth := 0.5 * _price(prices, String(c.card), body * 0.5) + 0.25 * body
		# One that cannot attack does half of a creature's work.
		if c.flags.has("NoAttack") or c.get("granted", []).has("NoAttack"): worth *= 0.5
		standing[int(c.owner)] += worth
		creatures[int(c.owner)] += 1
		_add_enchantments(standing, c, prices)
	return {"turn": duel.turn_serial, "mover": duel.attacker, "standing": standing, "channels": channels, "ether": ether, "creatures": creatures}

static func _price(prices: Dictionary, card: String, fallback: float) -> float:
	return clampf(float(prices.get(card, {}).get("Cost", fallback)), 0.0, 15.0)

static func _add_enchantments(standing: Array[float], holder: Dictionary, prices: Dictionary) -> void:
	for e: Dictionary in holder.get("enchantments", []):
		if int(e.get("owner", -1)) in [0, 1]: standing[int(e.owner)] += 0.5 * _price(prices, String(e.card), 0.0)

## What the turn of `before`'s mover brought it beyond an ordinary one, from
## the measures at its start and after it; a loss is below zero.
static func swing(before: Dictionary, after: Dictionary) -> float:
	var side := int(before.mover)
	var gain: float = (after.standing[side] - after.standing[1 - side]) - (before.standing[side] - before.standing[1 - side])
	# By then the next player has drawn a card and may have gained channels;
	# only channels taken from it count.
	gain += CARD_WEIGHT
	gain += CHANNEL_WEIGHT * (after.channels[side] - before.channels[side] - minf(0.0, float(after.channels[1 - side] - before.channels[1 - side])))
	# Ether left unspent makes a dull turn, not a failed one.
	return maxf(0.0, gain - ETHER_YIELD * float(before.ether[side])) if gain > 0.0 else gain

## The emote `speaker` has for that turn, or "".
static func remark(before: Dictionary, after: Dictionary, speaker: int) -> String:
	var value := swing(before, after)
	if int(before.mover) == speaker:
		if value >= STRONG: return "threaten"
		return "oops" if value <= FAILED else ""
	if value >= GREAT: return "wow"
	if value >= STRONG: return "well_played"
	return "thanks" if value <= FAILED else ""

## How far ahead (as STRONG) one stands who is outplaying the other.
const CRUSHING := 14.0
## An army of this many creatures gone at once is a rout.
const ROUT := 2

## Whether `speaker` stands far ahead after that turn and the turn itself was a
## blow to the other side: its own that failed, or one by `speaker` that
## turned the duel, or an army lost. A lead alone is no reason, and a strong
## turn by the other side never is.
static func outplayed(before: Dictionary, after: Dictionary, speaker: int) -> bool:
	var other := 1 - speaker
	if after.standing[speaker] - after.standing[other] < CRUSHING: return false
	var value := swing(before, after)
	var rout: bool = before.creatures[other] >= ROUT and after.creatures[other] == 0
	if int(before.mover) == speaker: return value >= STRONG or rout
	return value <= FAILED or (rout and value <= 0.0)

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
var _spoken := 0
var _spoken_turn := -1000
var _answered := 0
var _taunts := 0
## The last emote and line said, kept from duel to duel.
var _last_id := ""
var _last_line := ""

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
	# A turn half played cannot be judged.
	_last = measure(duel) if fresh else {}
	if side < 0 or not fresh or dice.randf() >= GREETING_CHANCE: return ""
	return "greetings"

## A new turn begins with `now` (measure): what the speaker says of the one
## before it, or "". `quiet`: that turn is not to be judged.
func turned(now: Dictionary, quiet := false) -> String:
	var before := _last
	_last = now
	if speaker < 0 or quiet or before.is_empty() or int(now.turn) != int(before.turn) + 1: return ""
	if _spoken >= DUEL_CAP or int(now.turn) - _spoken_turn < TURN_GAP: return ""
	var id := ""
	if _taunts < TAUNT_CAP and _last_id != TAUNT and outplayed(before, now, speaker) and dice.randf() < TAUNT_CHANCE: id = TAUNT
	else:
		id = remark(before, now, speaker)
		if id == "thanks" and dice.randf() >= GIFT_CHANCE: return ""
	if id.is_empty() or id == _last_id: return ""
	if id == TAUNT: _taunts += 1
	_spoken += 1
	_spoken_turn = int(now.turn)
	return id

## The duel is over: the loser's or winner's last word, or "".
func finished(winner: int) -> String:
	if speaker < 0 or winner < 0: return ""
	return FAREWELL if dice.randf() < (VICTORY_CHANCE if winner == speaker else DEFEAT_CHANCE) else ""

## The answer to the player's own emote, or "".
func answer(id: String) -> String:
	if speaker < 0 or _answered >= ANSWER_CAP or not ANSWERS.has(id): return ""
	_answered += 1
	return ANSWERS[id]

## The words for `id` from a hero of `faction`, never the same twice running.
func words(id: String, faction: String) -> String:
	var known := lines(id, faction, edition)
	known.erase(_last_line)
	if known.is_empty(): return ""
	if not id.is_empty(): _last_id = id
	_last_line = known[dice.randi() % known.size()]
	return _last_line
