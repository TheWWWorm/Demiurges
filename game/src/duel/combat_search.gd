class_name ELCombatSearch
extends RefCounted
## The combat opponent's decision: a budgeted lookahead over copies of the duel
## that plays the real rules. Each think returns one command, the first step of
## the best line; the opponent thinks again before its next command.
##
## Moves come in the original order: next phase (priority 1.1), the acting
## hero's hand spells and artifacts (opponent lines never cast), hero
## abilities, then the whole-army attack plan or the four block plans, then each
## creature's abilities and lone attack. Moves are tried by priority; a
## priority under 0.01 is never tried. Positions are scored with nine weights
## drawn from the battle's random sequence without advancing it.

const THRESHOLD := 0.01
const BUDGET := 1000
## The positions the original opponent reads per decision: BUDGET, or
## EASY_BUDGET for the "Easy" duel opponent (setting "duel_ai" 0), which
## then settles on its first ideas instead of weighing them out.
const EASY_BUDGET := 40
static var original_budget := BUDGET
## Remake option (ELDuel.smart_sides), for both games: the middle of each
## weight's range instead of a random draw (no misjudged position on an
## unlucky roll), more replies per position, the compiled combat lookahead
## and the fixes for plainly poor plays below (`smart_order` and after).
## Measured in computer-vs-computer duels (tools/duel_ai_bench.gd) against
## the original opponent it wins about 59 duels in 100, and of the pairings
## that play, not the cards, decides some 43 against 10. A larger budget, a
## further phase of lookahead and casting replies measured no stronger for
## their thinking time, so they are off. tools/duel_ai_audit.gd counts the
## poor plays and tools/duel_ai_check.gd replays the positions they were
## found in.
static var smart_budget := 1500
static var smart_phases := 0
static var smart_steady := true
static var smart_replies := false
## Replies tried per position (the original stops after three, two past depth
## four and one past depth nine).
static var smart_width := 6
## The opponent's coming attack counts against a line that ends the computer's
## own turn: each point of damage its ready creatures cannot stop costs this
## share of a health point, and damage that would finish the hero costs
## `smart_lethal`. 0 leaves the attack out, as the original does.
static var smart_threat := 0.0
static var smart_lethal := 0.0
const FALLBACK_THREAT := 0.5
const FALLBACK_LETHAL := 300.0
## The compiled combat lookahead (ELCombatBrain), where the library is present.
## A line that ends a turn is scored by `smart_brain_turns` further turns of
## fighting (0 = off), within `smart_brain_budget` fights; the attackers and
## blocks it finds best join the moves tried (`smart_brain_moves`), looked for
## `smart_brain_move_turns` turns ahead within `smart_brain_move_budget`
## fights for the move being chosen. Looking further than this measured no
## stronger.
static var smart_brain_turns := 2
static var smart_brain_budget := 4000
static var smart_brain_moves := true
static var smart_brain_move_turns := 3
static var smart_brain_move_budget := 200000
## The lookahead can also have its sides play cards in the turns it looks at
## (`smart_brain_cards`): the computer's own creature cards
## (`smart_brain_own`), the typical creatures expected from cards it cannot
## see (`smart_brain_typical`), and waking enfeebled creatures; a creature
## still to be played counts for `smart_brain_discount` of one in play. Off:
## over some 2500 duels in both games, with either part, both, a zero
## discount and a deeper search, it won 48 to 50 in 100 against the armies
## alone.
static var smart_brain_cards := false
static var smart_brain_discount := 0.7
static var smart_brain_own := true
static var smart_brain_typical := true
## The order moves are tried in (`smart_order`). The original tries every
## spell and ability of a position before any attack or block, and its budget
## often ends there: with a handful of spells or one ability that can be used
## many ways, attacking or blocking was never looked at (in about one think in
## seven, measured), so the computer let a won fight go or died without
## blocking. With this on, ending the phase, the lookahead's attackers or
## blocks and the whole-army plans come first, then spells and abilities, then
## lone attackers; and each further form of a spell or ability already tried
## counts for `smart_family` of its priority, so that one spell with many
## targets or amounts does not crowd out the others.
static var smart_order := true
static var smart_family := 0.8
## A plan of several attackers or blocks, once chosen, is carried out without
## thinking again between its commands (`smart_follow`): thought over anew
## after each one, the computer would at times change its mind half way, send
## one of the two attackers a win needed or pile its blockers on one attacker.
static var smart_follow := true
## The engine's line is followed past the cards it casts too
## (ELCombatBrain.choose): the whole turn as it was read, instead of a new
## think after every card. Off, each card cast is thought over afresh.
static var smart_line_casts := true
## The engine's line is followed to its end of the phase too, and past a
## whole attack (ELCombatBrain._line_rest): the hero ends its phase, or goes
## on after sending its attackers, as the turn was read, instead of thinking
## the position over again once the last planned command is taken. Off, the
## end of the phase and what follows a whole attack are thought over afresh.
static var smart_line_end := true
## A spell or ability that would change nothing (every creature raised when
## none rests, ether taken from a hero that has none) is not played, nor a
## spell that only gives ether when the plays after it need no more ether than
## the hero already holds and no creature of its army can regenerate.
static var smart_idle := true
## Hero entries a spell spends or reorders without having done anything.
const IDLE_KEYS := ["hand", "hand_slots", "hand_view", "hand_ids", "mana", "grave", "spell_uses", "drawn"]
## A win or loss the lookahead foresees is worth `smart_forced`, less
## `smart_forced_step` for every turn it is away, on top of the line's own
## worth: far below a duel really won, so winning now beats expecting to, and
## among lost lines the one that holds out and keeps the most still wins.
static var smart_forced := 300.0
static var smart_forced_step := 20.0
## A point of the other hero's health counts for `smart_foe_health` of one of
## the computer's own (1 = the same, as the original).
static var smart_foe_health := 1.0
## A gain the lookahead only foresees counts for `smart_later` of one already
## made, so that the computer does not put a good attack off turn after turn.
static var smart_later := 0.9
## Second-game spells that pay only on later turns, which a lookahead of one
## turn does not reach, count for the hero that cast them, `smart_income`
## times: 2.5 for an ether storm (a channel every turn) and 2.0 for an ether
## breeze (3 ether every turn) on a creature in play, a little more on a
## sturdy one, and for an ether vortex 0.2 for each ether of the hand's cost
## that next turn's channels alone will not pay. 0 leaves them unvalued.
static var smart_income := 1.0
## Remake option: the last use of a spell that summons nothing is spent only
## when its line is at least `smart_margin` better than the best line without
## it. Off: a hoarded spell is often never cast at all, and the worth of a
## card in hand is already counted (weight 4). At 1.0 it wins 46 duels in 100
## against casting whatever is best by a hair, in both games, and 46 again
## when it holds back every spell rather than the last use alone.
static var smart_margin := 0.0
## Remake option: while the compiled lookahead, which plays the defender's
## blocks out, names the creatures to send, no other creature is offered an
## attack of its own. Without it the search adds attackers one by one, each
## worth sending on its own reckoning, and hands the defender creatures its
## blocks kill for nothing: over 300 duels it sends 18 such attacks in the
## first game against 15 with it, while winning as many duels either way.
static var smart_set_only := true
## Remake option: the model is told the other hero's creature cards instead
## of guessing a typical creature of its colour. It needs `smart_brain_cards`
## to do anything at all. What is told is the hand as the information policy
## has it (`smart_engine_info`): under "full", the default, the hand itself;
## under "fair" the sampled cards that stand in for the ones the other hero
## drew, so that nothing no player can see is shown.
static var smart_open_hand := false
## What the smarter player knows of a duel (see `info_policy`). "full" (the
## default): both hands and the cards each hero will draw, read off a copy
## of the duel's own chance; it is the stronger of the two (against the
## original opponent it won 72.8 duels in 100 in the first game and 69.0 in
## the second, where "fair" won 62.0 and 65.5), and the one the puzzles are
## read with, where both hands lie open. "fair", kept as an option: only
## what that hero could know - its own hand, the board, the graveyards, how
## many cards the other hero holds and those of them that came into its hand
## in the open (a card returned from the board or a graveyard, never one
## drawn). The other hero's drawn cards are then sampled out of that hero's
## book, every card either hero has still to draw is
## unknown, the duel's own run of chance is never read, and no proof stands
## on a sampled card. It holds for the compiled engine and for the search
## written here alike (`fair_view`).
static var smart_engine_info := "full"
## Remake option: the compiled engine searches the commands itself, under the
## rules ported beside it, instead of this search playing the game's rules on
## copies of the duel. It is the same choice of move made some thousand times
## faster, and it can only play the cards whose effects are ported; a card it
## does not know it leaves in hand. On: read two turns of each hero ahead,
## and further where the position is small, it wins 62 duels in 100 against
## this search in the first game and 58 in the second. Where the library is
## missing (the browser version) this search plays instead.
static var smart_engine := true
## Phase changes it looks through, commands in one line, and positions it may
## play (`smart_engine_budget`). Two turns of each hero and two million
## positions is where it was measured against this search: with the further
## reading of `smart_engine_reach` it won 62 duels in 100 in the first game
## and 57 in the second, thinking about half as long again.
static var smart_engine_phases := 4
static var smart_engine_steps := 16
## Commands it plays through at a node below the first.
static var smart_engine_width := 16
## Simultaneous search workers per decision, including the caller. Zero adapts
## to the displayed battle's frame times. One reproduces the serial search.
static var smart_engine_workers := 0
## Turns of fighting played out where a line stops (0 guesses instead).
static var smart_engine_leaf := 1
## Remake option: instead of weighing positions, the engine plays every
## command out to the end of the duel over and over and keeps the one that
## won most often. Nothing is weighed but who won.
static var smart_engine_rollouts := false
## Remake option: how much of a line's worth, to the engine, is the position
## where the line stops just as it stands; the rest is what the fighting
## read on from there brings. 0 trusts the reading wholly.
static var smart_engine_blend := 0.0
## Remake option: a line the engine reads to its end has the hero then to
## move send its best attack before the position is weighed. Without it a
## line in which the engine attacked is weighed with the other hero's whole
## turn passed over, so the blow that answers the attack is never counted.
## Off: it won the engine no more duels against the search (35 and 41 in 100
## with it, 38 and 41 without), and with it the engine passes up the sound
## attack of the position `el2_attack_sawers`.
static var smart_engine_answer := false
## Remake option: the weight of the compiled engine's opinion beside the
## search's own worth of a first move (see `_second_opinion`); 0 asks nothing.
static var smart_second := 0.0
## How many of the search's leading first moves the engine is asked about,
## and how far behind the best one may be and still be asked about.
static var smart_second_moves := 3
static var smart_second_within := 1.5
## Remake option: the original's own reckoning of spells (see `_unlikely`)
## as a hint to the engine: when the engine would cast a spell that
## reckoning rules out for this target and moment, and a command it would
## allow is weighed within `smart_engine_likely_tie` of it, that command is
## played instead. The engine's choice otherwise stands: the reckoning keeps
## quirks of the original (see `_ability_prior`) that are no reason to pass
## up a better command.
static var smart_engine_likely := true
static var smart_engine_likely_tie := 0.05
## Measuring aid: classes of decision the engine leaves to the search (see
## `_decision_class`); 0 for none.
static var smart_engine_defer := 0
## Remake option: how many of the spells and abilities the compiled engine
## has no rule for are tried by the duel's own rules at each think (see
## `_beyond`). 0 leaves the engine to what it models.
static var smart_engine_beyond := 8
## How much better than the engine's own best command such a spell or ability
## must leave the position before it is played.
static var smart_engine_beyond_margin := 0.2
## How much worse it may leave the position where the engine would otherwise
## only end the phase.
static var smart_engine_beyond_idle := 1.0
## Remake option: the engine is told the cards both heroes are about to
## draw, in the order the turns deal them, so a line can count on them. Both
## heroes draw from the one run of chance, so the cards are read off a copy
## of the duel in turn order (`ELCombatBrain.foreseen`); in the first game
## every card foreseen six turns ahead is the one then dealt.
static var smart_engine_draws := true
## Remake option: how far behind the best a command may leave the board and
## still be read. A command that already costs much more than another can
## hardly be the right one, and leaving it unread buys the depth to tell the
## rest apart. 0 reads every command.
static var smart_engine_margin := 0.0
## Remake option: what an ether channel given up to bring a creature out of the
## plane (Fiendish Manifestation) costs beyond a channel's usual worth, at most
## 10.23. The reading ends long before the channel is missed, so at its usual
## worth the opponent gave one up at once, where such a creature could have
## used its ability from the plane every turn. In 288 duels with these
## creatures forced into both books 5 more won 56% against 0.
static var smart_engine_gift := 5.0
## Remake option: each of the nine weights the opponent reckons a position
## by, when it is to be something other than the middle of the original's
## range. -999 leaves the weight as it was. They are tunable so that the
## compiled engine's judgement can be fitted to games won rather than taken
## from the original, whose numbers were chosen for its own one-turn look.
static var smart_w0 := -999.0
static var smart_w1 := -999.0
static var smart_w2 := -999.0
static var smart_w3 := -999.0
static var smart_w4 := -999.0
static var smart_w5 := -999.0
static var smart_w6 := -999.0
static var smart_w7 := -999.0
static var smart_w8 := -999.0

## The weights as set, the middle of each range unless one was named.
static func chosen_weights(second: bool) -> PackedFloat64Array:
	var w := steady_weights(second)
	var named := [smart_w0, smart_w1, smart_w2, smart_w3, smart_w4, smart_w5, smart_w6, smart_w7, smart_w8]
	for i in mini(named.size(), w.size()):
		if float(named[i]) > -900.0: w[i] = float(named[i])
	return w

## Remake option: a played-out duel fights as well as the compiled lookahead
## can, sending the attack it chooses and blocking as it advises, instead of
## simply sending the strongest creature. A play-out that blocks badly makes
## a hopeless attack look sound, so what it says of a command is only worth
## as much as the fighting in it.
static var smart_engine_fights := true
## The engine remembers the positions it has read, so that commands given in
## another order, arriving at the same position, are not read twice.
static var smart_engine_table := true
## The longest the engine may think over one command, in thousandths of a
## second; 0 leaves it to the budget of positions alone. It is the time of
## the whole decision (see `request`): every reading made for it, and any
## second thought the command needs before it is sent (ELPracticeAI.send),
## stops at the one moment and gives the best command found by then.
static var smart_engine_ms := 5000
## The same on a phone, a tablet or in a browser, where a long thought warms
## the device or holds up the page: half of it, and the engine reads fewer
## positions there besides (`smart_engine_mobile`).
static var smart_engine_ms_handheld := 2500

static func available_processors() -> int:
	var cpus := clampi(OS.get_processor_count(), 1, 255)
	if ELCombatBrain.supports_workers:
		var assigned := int(ClassDB.class_call_static(&"ELNativeDuelBrain", &"affinity_processors"))
		if assigned > 0: cpus = mini(cpus, assigned)
	return cpus

## A displayed duel can lower its allowance as frames are drawn. Without a
## display, all processors assigned to the process are available for search.
static func worker_limit(frame_limit := 0) -> int:
	var cpus := available_processors()
	if smart_engine_workers > 0: return mini(cpus, smart_engine_workers)
	if frame_limit > 0: return mini(cpus, frame_limit)
	return cpus

## The longest one thought of the engine may take on this device (0: no limit).
static func engine_ms() -> int:
	if smart_engine_ms <= 0 or smart_engine_ms_handheld <= 0: return smart_engine_ms
	return mini(smart_engine_ms, smart_engine_ms_handheld) if OS.has_feature("mobile") or OS.has_feature("web") else smart_engine_ms
## The longest the search written here may take over one command, in
## thousandths of a second (0: no limit): the original opponent's few
## positions take a fraction of it, but a board crowded with dozens of
## enchantments makes each position slow, and the reading stops here with the
## best command found so far.
static var search_ms := 2500
## A command that has to be thought over (one the duel refused, or one that
## only led back to a position already stood in: ELPracticeAI.send) is
## thought over in what the decision has left of its time, and in no less
## than `AGAIN_FLOOR_MS`, so that it can still answer; all the second
## thoughts of one decision together may run `AGAIN_OVER_MS` past its time
## and no further.
const AGAIN_FLOOR_MS := 300
const AGAIN_OVER_MS := 400
## Whether a draw out of turn, or a card lost to chance, ends the engine's
## knowledge of the cards to come. Off, the cards it was told of stand in for
## the ones that will really be dealt, so that a line is not thought the
## worse merely for passing through chance. Off: knowing nothing past such a
## draw, the engine would not send a creature whose blow costs a card.
static var smart_engine_blind := false
## A turn that ends with no creature sent has no defence phase. Counted as
## one phase it lets a line that holds back be read half a turn further than
## one that attacks, and holding back then looks better than it is; counted
## as two, every line is read the same number of turns ahead.
static var smart_engine_even := true
## Below its first command the engine tries a set of attackers, or of blocks,
## in one order only instead of once for every order it can be named in, and
## reads that much deeper for the same budget.
static var smart_engine_ordered := true
## Below its first command the engine chooses an attack whole, from this many
## of the sets its lookahead ranks best, and a defence whole, from this many
## of its block plans, instead of building either a creature at a time: a
## turn then costs it two commands, not one for every creature, and a board
## full of creatures is read turns ahead. 0 for either builds them singly.
## Off: with four of each it won 55 duels in 100 where building them singly
## won 62 and 57, and thought nearly twice as long.
static var smart_engine_sets := 0
static var smart_engine_plans := 0
## How many phases ahead the engine may read a position small enough to be
## read that far within its budget; 0 keeps to `smart_engine_phases`. Reading
## every position six phases ahead instead costs three times the thinking
## and wins less (57 in 100 against 62 in the first game). Past 8 a further
## reading changes the choice only if the new command is worth more over the
## last two readings together. 12 won no more duels than 8, and 10 no fewer.
static var smart_engine_reach := 10
## Remake option: before its usual reading the engine looks for a win that
## no defence stops, within this many of its own turns (0 for never). Every
## command of both heroes is read there and nothing is weighed, so what it
## finds is certain, and it is played as found. `smart_engine_prove_share`
## is the part of the budget and of the time, in hundredths, it may take: in
## play nine such wins in ten are found within a hundredth of the budget, and
## where there is none the whole part is spent finding that out. Three parts
## in ten are what the hardest of the kept puzzles need to be won in the
## fewest turns, and cost about an eighth more reading.
static var smart_engine_prove := 4
## A proved win that opens with an attack ends the phase instead when that
## wins as soon (`_quiet_win`).
static var smart_quiet_proof := true
## Whether that is asked again before every planned attack, not only the
## attacks of a proved win's line: off, an attack the engine's line holds
## is sent without a proof of its own, which can take the whole think limit
## between two attackers and next to never finds a quieter win.
static var smart_quiet_plans := false
## What the battle's scripts will do as the coming turns begin is read ahead
## with the rest (script_turns.gd).
static var smart_turns := true
const ScriptTurns := preload("res://src/duel/script_turns.gd")
## Its lookahead runs the scripts' visual summon hook (ELBattleScripts.search_layer).
static var smart_visual := true
## A Transformation that would leave its hero all but dead is left alone
## while anything else keeps the duel open (`_ruinous`).
static var smart_ruinous := true
## A duel read as lost holds its attackers back when that loses no sooner
## (`_hold_when_lost`).
static var smart_hold_lost := true
## A spell or ability in the chosen turn that nothing after it needs and that
## leaves its own side no better off anywhere is left out of it (`_needful`).
static var smart_needful := true
## The hero defending a puzzle kills the other hero whenever it can within
## its own turn (`_puzzle_kill`). A puzzle failed is all its objective tells
## the engine, and once the turns allowed are spent every line fails it: a
## kill and an idle turn were worth the same, and the first line found was
## played - often an attack too small to finish a hero left at a few points.
static var smart_puzzle_kill := true
static var smart_engine_prove_share := 30
## No longer read: that search once gave a line up when the turns left
## could not bring the other hero down at this many hundredths of the damage
## in sight, but no such estimate covers every way of dealing damage, and one
## that misses any proves a win absent (see el_duel_brain.c).
static var smart_engine_sight := 150
## Remake option: the command the engine chooses is held against the same
## kind of reading for the other hero. One after which that hero wins
## whatever is done, within this many of its turns, is set aside and the
## choice made again among the rest, while there is a command that reading
## does not condemn (0 for never). The engine's usual reading keeps to the
## likeliest commands of a crowded board and to so many commands a line, and
## a loss can lie past either. `smart_engine_guard_share` is the part of the
## budget, in hundredths, each such reading may take.
static var smart_engine_guard := 2
static var smart_engine_guard_share := 10
## What that search has settled in the phase being played, by the duel (its
## `identity`, the same on the copies a command is thought out on), the turn,
## the phase, the hero to move, the state of chance, which no proof reads
## past, and the opponent's settings: {from (the fewest turns still worth
## reading: fewer were read whole and held no win, and a hero's own commands
## only narrow what it can do), cut (a reading ran out of budget; it is tried
## again after the next command, at a quarter of the cost)}. Only a reading
## the engine reports complete (`settled`) moves `from` on; one that was cut
## short proves nothing. Another duel in the same turn and phase, such as a
## puzzle tried again, starts afresh (see also `reset_caches`).
static var _proofs := {}
## A further reading is begun only while less than one part in this many of
## the budget is spent: it costs several times the one before it.
static var smart_engine_spare := 8
## Rounds a played-out duel may run to.
static var smart_engine_rounds := 20
## The positions one command may be thought over. Most commands need far
## fewer; what the budget buys is the further readings of a small position
## (`smart_engine_reach`) and the hard ones read to their end. Played against
## itself, the engine with this budget beat the one with a quarter of it in
## 55 duels of 100 in the first game and 52 in the second, at about three
## times the reading; `smart_engine_ms` still ends any one thought.
## On desktop systems with at least twelve available workers, a normal timed
## choice may give a second group this allowance to compare a longer reply.
## Both groups use the same deadline and report their combined work.
static var smart_engine_budget := 8000000
## A phone or a tablet reads a fraction of that, so that the computer's turn
## does not drag or warm the device: a quarter takes a recent handheld a
## third of a second a command on average.
static var smart_engine_mobile := 4

## The positions the engine may play on this device.
static func engine_budget() -> int:
	return maxi(100000, smart_engine_budget / maxi(1, smart_engine_mobile)) if OS.has_feature("mobile") else smart_engine_budget
## Remake option: while the computer is behind, it reads the reply to a move
## as `smart_risk` of the way from the worst the opponent can do to the
## average of the replies it tried, so that a line the opponent must answer
## exactly is worth entering. A hero sure of winning fears every reply; one
## about to lose has nothing to lose by hoping. The weight runs from none at
## an even chance to all of `smart_risk` at a hopeless one. 0 is the
## original's plain worst case.
static var smart_risk := 0.0

## Move flags.
const MOVE_FAILED := 1
const MOVE_NEXT := 2
const MOVE_ATTACK := 4
const MOVE_BLOCK := 8
const MOVE_CAST := 0x10
const MOVE_ABILITY := 0x20
const MOVE_ATTACK_PLAN := 0x40
const MOVE_UNLIKELY := 0x80
## The compiled lookahead's block plan (remake option).
const MOVE_BRAIN_BLOCKS := 0x2000
const MOVE_BLOCK_PLANS := 0x3e00
## Moves tried only after the plain ones of a position.
const MOVE_SECOND_PASS := 0x3e4c
## Line flags: a block plan allows only the next phase after it; one attack
## move per line.
const LINE_ONLY_NEXT := 2
const LINE_ATTACKED := 8

const BLOCK_PLANS := [[0x200, 0.999], [0x400, 0.995], [0x800, 0.997], [0x1000, 0.993]]

## Target-side requirements of hand spells: 1 own creature, 2 enemy creature,
## 4 own hero, 8 enemy hero, 0x10 the chosen enchantment must not be the
## caster's, 0x40 the second chosen enchantment must not be the caster's.
const SPELL_SIDES := {
	"el1": {"AILK": 1, "BLSS": 1, "BRRD": 10, "CLFR": 1, "CLIG": 10, "CLNP": 16, "DISM": 2, "DSIG": 2, "DWND": 2, "ENFL": 2,
		"ERBN": 2, "ETAM": 1, "ETTD": 64, "EXIL": 2, "FAIL": 2, "FLIC": 16, "IRRT": 2, "LSST": 1, "MDNS": 2, "MGHT": 1,
		"OVRL": 1, "PALN": 2, "PRFY": 16, "PSBR": 1, "RDCL": 10, "RDIS": 10, "RDLG": 10, "RIFT": 10, "SCSK": 1, "SGHT": 1, "SHCL": 1, "SHFR": 1,
		"SHSK": 1, "SLRP": 1, "SPBA": 1, "SPBR": 16, "SPRG": 2, "SPWR": 1, "STAT": 1, "STRG": 1, "TGSK": 1, "THIF": 1,
		"UPGD": 1, "WEAK": 2, "WHAS": 64, "WNBL": 1, "ZAPP": 10},
	"el2": {"AILK": 1, "ALNS": 1, "BLSS": 1, "BNSH": 2, "BRRD": 10, "CLFR": 1, "CLIG": 10, "CLNP": 16, "DISM": 2, "DSIG": 2,
		"DWND": 2, "ENBR": 5, "ENFL": 2, "ERBN": 2, "ETAM": 1, "ETTD": 64, "EXIL": 2, "FAIL": 2, "FLIC": 16, "IMMB": 2,
		"IRRT": 2, "LFGR": 5, "LSST": 1, "MDNS": 2, "MGHT": 1, "MNBR": 1, "MNST": 1, "OBLS": 2, "OCLV": 2, "OCRP": 2, "ORFT": 2, "OVRL": 1,
		"PALN": 2, "PRFY": 16, "PRGD": 1, "PRWR": 10, "PSBR": 1, "RDCL": 10, "RDIS": 10, "RDLG": 10, "RIFT": 10, "SCSK": 1, "SGHT": 1,
		"SHCL": 1, "SHFR": 1, "SHSK": 1, "SLRP": 1, "SPBA": 1, "SPBR": 16, "SPRG": 2, "SPWR": 1, "STAT": 1, "STRG": 1, "STSK": 5,
		"TGSK": 1, "THIF": 1, "UPGD": 1, "WEAK": 2, "WHAS": 64, "WNBL": 1, "ZAPP": 10},
}

## Sacrificing creatures' starting priority, before the victim's cost (both games).
const SACRIFICE_PRIOR := {"CTMN": 0.75, "RZMN": 0.85, "SWMN": 0.8}

## Hero enchantment worth: per copy (EACH), once per kind (KIND), and by copy
## count (COUNT, see `_count_value`). Creature enchantments add only COUNT.
const EACH := {
	"el1": {"BASO": 1.0, "BLKD": 1.0, "FRBL": 1.0, "DOMN": 1.0, "ENWO": 1.0, "ENLH": 0.5, "ENVM": -1.0, "IMML": 0.75, "JYHD": 1.0,
		"LSDS": 1.0, "LSHE": 1.0, "MNTX": 1.0, "QKFX": 0.5, "RNST": 1.0, "SPLK": 1.0, "SPWB": 1.0, "STWO": 1.0, "SWSN": -1.0,
		"STTX": -3.0, "WETX": -1.0, "TRLB": -2.0, "TRSN": -1.0},
	"el2": {"QKFX": 0.5, "WETX": -1.0, "STTX": -3.0, "LSDS": 1.0, "MNTX": 1.0, "LSHE": 1.0, "SPWB": 1.0, "TRLB": -2.0, "STWO": 1.0,
		"ENWO": 1.0, "DOMN": 1.0, "ENVM": -1.0, "FRBL": 1.0, "RNST": 1.0, "JYHD": 1.0, "IMML": 0.75, "BLKD": 1.0, "BASO": 1.0,
		"OEXC": 0.75, "PRWT": 0.75, "PRWR": -0.75, "PRBN": 0.75, "PRGD": 0.75, "PLSL": 0.75, "LCWR": 0.75, "GCWR": 0.75,
		"LSWR": 0.75, "GSWR": 0.75, "LEWR": 0.75, "GEWR": 0.75, "OST1": 1.0, "OST2": 1.0, "OST3": 1.0, "TRSN": -1.0,
		"SWSN": -1.1, "WTX2": -1.0},
}
const KIND := {
	"el1": {"ANFR": 2.0, "BROT": 1.0, "CMBN": 1.0, "COPL": 1.0, "CNAR": 1.0, "CRBL": 1.0, "DRFR": 1.5, "DNFR": 1.0, "ENRG": 1.0,
		"ENVM": -1.0, "ETCH": 1.0, "FTDS": 1.0, "FDBK": 1.7, "FLOD": 1.0, "HAST": 1.0, "HOAM": 1.5, "RBRT": 1.0, "SACR": 1.0,
		"SCBR": 1.0, "SPTR": 1.0, "RPST": 1.0, "TRLB": 3.5, "VTLY": 1.0},
	"el2": {"LNRD": 1.0, "ENRG": 1.0, "RBRT": 1.0, "SCBR": 1.0, "RPST": 1.0, "HOAM": 1.5, "CNAR": 1.0, "FLOD": 1.0, "COPL": 1.0,
		"SPTR": 1.0, "FDBK": 1.7, "SACR": 1.0, "TRLB": 3.5, "HAST": 1.0, "VTLY": 1.0, "FTDS": 1.0, "CMBN": 1.0, "ENVM": -1.0,
		"ANFR": 2.0, "DRFR": 1.5, "DNFR": 1.0, "CRBL": 1.0, "ETCH": 1.0, "LFGR": 3.0},
}

## Second-game cutters, sawers and razors: their resting is part of the design.
const SELF_RESTING := ["CTMN", "SWMN", "RZMN"]

class Line:
	var parent: Line
	var depth := 0
	var phases := 0
	var command := {}
	## The command actually sent: a plan's first successful attack or block;
	## and all of the plan's commands in order.
	var sent := {}
	var steps: Array = []
	var budget := -1
	var used := 0
	var prior := -1e6
	var value := 0.0
	var picked := false
	var second_pass := false
	var move := 0
	var flags := 0
	var explored := 0
	var children: Array[Line] = []
	## Remake option: spells and abilities already tried here, by kind.
	var families := {}
	## Complete block assignments already searched among this position's children.
	var block_orders: Array[Array] = []
	## Remake option: for a first move that only gains ether, the ether the
	## hero held before it (see `smart_idle`).
	var without := -1

class Context:
	## The smarter player's reading of each hero's health: what is taken off
	## it before it is weighed (see HEALTH_ANCHOR).
	var health_anchor := PackedInt32Array([0, 0])
	## Scores for identical positions within this decision. Script state is
	## external to a board snapshot, so scripted positions are evaluated individually.
	var leaf_scores := {}
	var leaf_hits := 0
	var ai := 0
	var w := PackedFloat64Array()
	var limit := 0
	var edition := "el1"
	var second := false
	var registered: Array[Line] = []
	var positions := 0
	## Remake option: the opponent's replies in the lookahead may cast too.
	var replies := false
	var width := 0
	## Auto-combat without "use spells": no artifacts and no spellbook copies
	## that spend charges (the hero's enchantment abilities stay).
	var restricted := false
	var frame_worker_limit := 0
	var live_frame_workers := false
	## Remake option: see `smart_threat` and `smart_lethal`.
	var threat := 0.0
	var lethal := 0.0
	## Remake option: the compiled lookahead (see `smart_brain_turns`), its
	## creature records and answers of this think, and the fights it played.
	var brain_turns := 0
	var brain_moves := false
	var units := {}
	var asked := {}
	var fights := 0
	var brain_cards := false
	## The engine's search for a certain win (`smart_engine_prove`): the
	## turns it need not read again (see `_proofs`), and its part of the
	## budget when that is not the usual one.
	var prove_from := 0
	var prove_share := 0
	var cards := {}
	## Remake option: see `smart_order` and `smart_foe_health`.
	var orderly := false
	var foe_health := 1.0
	var income := 0.0
	## Remake option: how far a reply is read towards the average rather than
	## the worst (see `smart_risk`).
	var hope := 0.0
	## Remake option: creature worths of this think (see `side_value`).
	var remember := false
	var worths := {}
	## For tools: the first moves tried, with their worth (see `think`).
	var tracing := false
	## How many phases ahead this reading may go on (`smart_engine_reach`);
	## -1 the usual.
	var reach := -1
	var trace: Array = []
	var offered := 0
	var untried: Array = []
	## What the decision may spend (see `request`): the remake's smarter
	## player, the engine's positions, the moment by which the whole decision
	## is to be made (Time.get_ticks_usec(), 0 none; the compiled engine is
	## handed it too), the caller's way to drop it, and the positions a
	## microsecond the engine read at this think.
	var smart := false
	var budget := 0
	var deadline_usec := 0
	var cancel: Cancel = null
	var rate := 0.0
	## The engine's positions this decision has read so far, every stage
	## counted: what a later stage may read is what the budget has left.
	var used := 0
	## Whether the engine may go back on the blocks the position holds, at
	## its first command: so for the position being decided, not for those a
	## command of the decision leads to (`_holds`, `_beyond`), where a block
	## that could be taken back at once would never be weighed for what it
	## does.
	var revise := true
	## The hero whose knowledge a reading is held to under the "fair"
	## information policy, where that is not `ai`: a reading made for the
	## other hero on this hero's behalf (`_holds`) still knows only what this
	## hero knows. -1: `ai`.
	var viewer := -1

## Set by whoever asked for a decision that is no longer wanted.
class Cancel:
	extends RefCounted
	var cancelled := false

## A request for one decision, made where the duel is played and handed to
## whoever thinks it out (`think`, possibly on a worker thread with a copy of
## the duel): {smart (the remake's smarter player plays the side to act),
## engine (the compiled engine is asked), budget (its positions), ms (the
## longest the whole decision may take, 0 no limit), deadline_usec (that
## limit as a moment of Time.get_ticks_usec(), 0 none), spent_usec (how long
## the decision has been thought over so far, every think of it counted: see
## `again`), identity (the duel's, see ELDuel.identity), restricted, follow
## (a plan may be followed),
## information (what the engine is told beyond what the hero sees: the other
## hand, the cards to come, whether draws out of turn are unknown), policy (a
## hash of all of it but the moment and the identity, telling one opponent
## from another), cancel (a Cancel)}.
## What the smarter player may know of `duel`: `smart_engine_info`, but for
## a puzzle, which is always read with everything known - there both hands
## are laid open to the player and nothing is drawn. A puzzle is a duel whose
## setup holds a puzzle's objective ("puzzle_goal", set by ELPuzzles.Run) or
## fixed hands ("puzzle_fixed_hands": true, as every packed puzzle and
## prepared study has).
static func info_policy(duel: ELDuel) -> String:
	if not str(duel.setup.get("arena_run_id", "")).is_empty(): return "full"
	if duel.setup.get("puzzle_fixed_hands", false) == true: return "full"
	var goal: Variant = duel.setup.get("puzzle_goal")
	if goal is Dictionary and not (goal as Dictionary).is_empty(): return "full"
	return "fair" if smart_engine_info == "fair" else "full"

## Whether a copy made to read `duel` ahead takes specialisations at their
## average: only in the second game's puzzles, which promise the player no
## roll. Everywhere else it makes the very rolls the duel will.
static func _averages(duel: ELDuel) -> bool:
	return duel.profile.id == "el2" and duel.setup.has("puzzle_goal")

## A lookahead copy of `duel` as the hero `viewer` could know it: the cards
## the other hero drew are replaced by cards sampled out of its book (those
## that came into its hand in the open stay), and the run of chance by one
## the duel's own draws and rolls do not follow, the same for the same turn.
## Everything the smarter player reads ahead under the "fair" policy is read
## on such a copy, so that neither the other hand nor a card either hero
## will draw can be seen by playing the duel's rules forward.
static func fair_view(duel: ELDuel, viewer: int) -> ELDuel:
	var seen := duel.search_copy()
	var other := 1 - viewer
	var hero: Dictionary = seen.heroes[other]
	seen.rng_state = hash([int(duel.turn_serial), int(duel.round_number), viewer, duel.profile.id, "fair"]) & 0xffffffff
	if duel.profile.id == "el2":
		# Reconstruct the opponent's held pages without reading its private
		# draw cycle. Each sampled card reserves a charge for the next draw.
		seen.search_viewer = viewer
		hero.drawn.clear()
		hero.hand_slots.fill(-1)
		for i in hero.hand.size():
			if int(duel.heroes[other].hand_slots[i]) < 0:
				hero.hand_slots[i] = duel.heroes[other].hand_slots[i]
				continue
			var page := ELSpellCharges.choose(hero, seen.random_index)
			if page >= 0:
				hero.hand[i] = hero.deck[page]
				hero.hand_slots[i] = page
		return seen
	var places := ELCombatBrain.sampled_places(duel, other, hero.hand.size(), 0)
	for i in hero.hand.size():
		if i < hero.hand_slots.size() and int(hero.hand_slots[i]) < 0: continue
		var place := int(places[i])
		# A book with nothing left to deal: its cards cannot be cast, and
		# any card of it stands for them.
		if place < 0 and not (hero.deck as Array).is_empty(): place = 0
		if place < 0: continue
		hero.hand[i] = String(hero.deck[place])
		if i < hero.hand_slots.size(): hero.hand_slots[i] = place
	return seen

static func request(duel: ELDuel, restricted := false) -> Dictionary:
	var smart := duel.smart_sides.has(duel.active_side())
	# Auto combat without "use spells" keeps the compiled engine, which is
	# told none of that hero's book cards and nothing it carries.
	# The compiled player knows the shipped rules. Keep both seats on the
	# rules search when a local Allods duel supplies additional effects.
	var engine := smart and smart_engine and ELCombatBrain.available and not duel is ELAllodsDuel
	var ms := engine_ms() if engine else search_ms
	var information := [smart_open_hand, smart_engine_draws, smart_engine_blind, info_policy(duel)]
	var asked := {"smart": smart, "engine": engine, "budget": engine_budget(), "ms": ms, "identity": duel.identity(), "restricted": restricted,
		"follow": smart and smart_follow, "information": information, "cancel": Cancel.new()}
	asked.policy = hash([smart, engine, asked.budget, ms, restricted, asked.follow, information, smart_engine_phases, smart_engine_steps, smart_engine_width, smart_engine_workers,
		smart_engine_prove, smart_engine_prove_share, smart_engine_guard, smart_engine_reach, smart_engine_beyond, smart_engine_likely, smart_budget, smart_phases, smart_quiet_proof, smart_hold_lost, smart_needful, smart_turns, smart_visual, smart_ruinous, smart_puzzle_kill, smart_line_end, smart_quiet_plans])
	asked.deadline_usec = Time.get_ticks_usec() + ms * 1000 if ms > 0 else 0
	asked.spent_usec = 0
	asked.turns = ScriptTurns.of(duel) if smart and smart_turns else {}
	return asked

## The request for thinking the decision `asked` over again, from `duel` as
## it now stands: the same decision, so the time already spent on it counts
## (see `AGAIN_FLOOR_MS`). With no `asked` (a caller that thought the
## command out by itself and kept no request) the first thought is taken to
## have used three fifths of the time.
static func again(duel: ELDuel, asked: Dictionary = {}, restricted := false) -> Dictionary:
	var next := request(duel, restricted)
	next.frame_worker_limit = asked.get("frame_worker_limit", 0)
	var ms := int(next.get("ms", 0))
	if ms <= 0: return next
	var spent := int(asked.get("spent_usec", ms * 600)) if not asked.is_empty() else ms * 600
	var left := ms * 1000 - spent
	var floor_usec := clampi((ms + AGAIN_OVER_MS) * 1000 - spent, 1000, AGAIN_FLOOR_MS * 1000)
	next.deadline_usec = Time.get_ticks_usec() + maxi(left, floor_usec)
	next.spent_usec = spent
	# The time is the one decision's: what this thought takes is counted
	# against the first request too.
	if not asked.is_empty(): next.first = asked.get("first", asked)
	return next

## Forgets what was remembered between thinks: the plans being followed and
## what the proofs settled. For a fresh start, such as opening a puzzle or
## trying it again.
static func reset_caches() -> void:
	_plans_lock.lock()
	_proofs.clear()
	_plans.clear()
	_plans_lock.unlock()

## Whether the decision is out of time or no longer wanted.
static func _late(ctx: Context) -> bool:
	if ctx.cancel != null and ctx.cancel.cancelled: return true
	return ctx.deadline_usec > 0 and Time.get_ticks_usec() >= ctx.deadline_usec

## Measuring aid: how long a stage of the decision took, kept in the
## think's `stats` as "stages": {name: microseconds}.
static func _stage(stats: Dictionary, name: String, began: int) -> void:
	var stages: Dictionary = stats.get("stages", {})
	stages[name] = int(stages.get(name, 0)) + Time.get_ticks_usec() - began
	stats.stages = stages

## The part of `budget` the engine can read within what the decision has
## left: of its positions (`Context.used` against `Context.budget`), and of
## its time, at the pace it read this think's first position.
static func _share(ctx: Context, budget: int) -> int:
	if ctx.budget > 0: budget = mini(budget, maxi(0, ctx.budget - ctx.used))
	if ctx.deadline_usec <= 0 or ctx.rate <= 0.0: return budget
	var left := ctx.deadline_usec - Time.get_ticks_usec()
	return clampi(int(float(left) * ctx.rate * 0.8), 0, budget)

## The opponent's next command for the acting side, as a command dictionary
## (see `apply`). `asked` is the decision's `request`, made from `duel` when
## not given. `stats`, when given, receives the number of positions and the
## way the command was found ("engine": plan, defence_plan, proof, native, survival, combat_reserve, summon_defence, beyond, search
## or original); with a "trace" entry it also receives every first move
## tried, as {command, prior, value, positions}, the number of first moves
## there were ("offered") and the commands of those the budget did not reach
## ("untried"). A "fresh" entry passes over a remembered plan, and a
## "keep_blocks" entry has the blocks already set left as they stand.
static func think(duel: ELDuel, stats: Dictionary = {}, restricted := false, asked: Dictionary = {}) -> Dictionary:
	if duel.phase == ELDuel.Phase.FINISHED:
		if duel.scripts != null and duel.scripts.search_only: duel.scripts.close()
		return {}
	var began := Time.get_ticks_usec()
	if asked.is_empty(): asked = request(duel, restricted)
	# Under the "fair" information policy the smarter player reads ahead on
	# the duel as its hero could know it; what it remembers between thinks
	# (plans, proofs) is still kept by the duel itself.
	if not duel.searching or asked.has("turns"):
		duel.expect_scripts(asked.get("turns", {}))
	var seen := duel
	if bool(asked.get("smart", false)) and info_policy(duel) == "fair": seen = fair_view(duel, duel.active_side())
	var limited := bool(asked.get("restricted", restricted))
	var command := burn_response(seen, limited, false)
	if command.is_empty():
		command = _think(duel, seen, stats, restricted, asked)
		if command.get("kind") == "end_phase":
			var spend := burn_response(seen, limited, true)
			if spend.is_empty() and not limited and seen is ELAllodsDuel:
				spend = seen.channel_opening()
				if not spend.is_empty(): forget(duel)
			if not spend.is_empty(): command = spend
	else:
		stats.engine = "burn_response"
		stats.positions = 0
		stats.fights = 0
		stats.value = 0.0
	if seen != duel and seen.scripts != null and seen.scripts.search_only: seen.scripts.close()
	# How long the decision has been thought over, for a second thought.
	var took := Time.get_ticks_usec() - began
	asked.spent_usec = int(asked.get("spent_usec", 0)) + took
	var first: Variant = asked.get("first")
	if first is Dictionary and not is_same(first, asked): first.spent_usec = int(first.get("spent_usec", 0)) + took
	stats.think_usec = took
	return command

## In a gas lock Timidity converts spare ether into avoided Ether Burn.
## Send ordinary replayable commands: each declaration strictly reduces mana,
## and the free recall preserves the blocker even after the last payment.
static func burn_response(d: ELDuel, restricted: bool, passing: bool) -> Dictionary:
	if d.phase != ELDuel.Phase.ATTACK or d.gate is ELCombatTutorial or d.setup.get("puzzle_goal", {}): return {}
	var burn := d.global_enchantment_count("MNBN")
	if burn == 0: return {}
	var side := d.attacker
	var hero: Dictionary = d.heroes[side]
	var tax := d.global_enchantment_count("LSDS")
	if not d.attacks.is_empty():
		if tax > 0 and d.attacks.size() == 1:
			var id := int(d.attacks[0])
			if d.can_attack(id) and d.creatures[id].power <= 0 and not d.has_flag(id, "Berserk"):
				return {"kind": "attack", "id": id}
		return {}
	# An empty attack skips defence. Confirm the whole transition, including
	# our own end-of-turn burn, before relying on lethal ether disturbance.
	var foe := 1 - side
	var enemy: Dictionary = d.heroes[foe]
	if not passing and ELHeroEffects.disturbance(d.second_battle(), enemy, hero, d.gift_turns(foe) + 1) >= int(enemy.health):
		var next := d.search_copy()
		var wins := next.end_phase() and next.phase == ELDuel.Phase.FINISHED and next.winner == side
		if next.scripts != null and next.scripts.search_only: next.scripts.close()
		if wins: return {"kind": "end_phase"}
	if hero.mana <= 0 or d.global_enchantment_count("MNTH") > 0 or ELSpecs.expected(d, side, "RMBD") >= 1.0: return {}
	if not passing:
		# Give normal search first choice of spells, abilities and real attacks.
		if not d.abilities(side).is_empty(): return {}
		for i in hero.hand.size():
			if hero.hand[i] != "LSDS" and d.can_cast_from_hand(i): return {}
		for unit: Dictionary in d.army(side):
			if unit.power > 0 and d.can_declare_attack(unit.id): return {}
	for unit: Dictionary in d.army(side):
		if unit.power > 0 or d.has_flag(unit.id, "Berserk") or not d.can_declare_attack(unit.id): continue
		if tax > 0: return {"kind": "attack", "id": unit.id}
		for i in hero.hand.size():
			if hero.hand[i] != "LSDS" or (restricted and int(hero.hand_slots[i]) >= 0): continue
			if d.can_cast_from_hand(i): return {"kind": "cast", "index": i, "card": "LSDS", "target": -1, "grave": -1, "power": 0}
	return {}

## `think` for the duel `real`, read ahead on `duel`: the same duel, or what
## its hero to move could know of it (`fair_view`).
static func _think(real: ELDuel, duel: ELDuel, stats: Dictionary, restricted: bool, asked: Dictionary) -> Dictionary:
	var ctx := Context.new()
	ctx.restricted = bool(asked.get("restricted", restricted))
	ctx.frame_worker_limit = int(asked.get("frame_worker_limit", 0))
	ctx.live_frame_workers = bool(asked.get("live_frame_workers", false))
	ctx.ai = duel.active_side()
	ctx.edition = duel.profile.id
	ctx.second = ctx.edition == "el2"
	var smart := bool(asked.get("smart", false))
	ctx.smart = smart
	if smart:
		for side in 2: ctx.health_anchor[side] = maxi(0, int(duel.heroes[side].health) - HEALTH_ANCHOR)
	ctx.budget = int(asked.get("budget", engine_budget()))
	ctx.deadline_usec = int(asked.get("deadline_usec", 0))
	ctx.cancel = asked.get("cancel")
	ctx.tracing = stats.has("trace")
	# A "keep_blocks" entry leaves the blocks already set as they stand.
	ctx.revise = not bool(stats.get("keep_blocks", false))
	# Before any plan: a plan made while the puzzle could still be won may
	# not be the kill there is now.
	if smart and smart_puzzle_kill and bool(asked.get("engine", false)) and ELCombatBrain.available:
		var kill := _puzzle_kill(ctx, duel, real, asked)
		if not kill.is_empty():
			stats.engine = "kill"
			stats.positions = int(kill.get("positions", 0))
			stats.fights = 0
			stats.value = float(kill.get("value", 0.0))
			stats.proven = int(kill.get("proven", 0))
			return kill.command
	if bool(asked.get("follow", false)) and not stats.get("fresh", false):
		var recalled := {}
		var planned := _recall(real, int(asked.get("policy", 0)), recalled)
		# A won line's attack at ready blockers is passed over when ending the
		# phase still wins within the proof's reach (see `_quiet_win`). The
		# proof is asked again only for the steps of a won line
		# (`smart_quiet_plans`): for any other plan it costs up to the whole
		# think limit between two attackers, and next to never finds a win.
		if smart_quiet_proof and String(planned.get("kind", "")) == "attack" and (smart_quiet_plans or bool(recalled.get("won", false))):
			ctx.w = chosen_weights(ctx.second)
			var now := ELCombatBrain.prove(ctx, duel, smart_engine_prove, _share(ctx, ctx.budget))
			if String(now.get("status", "")) == "proven" and _quiet_win(ctx, duel, int(now.get("turns", 0))):
				stats.engine = "plan_quiet"
				return {"kind": "end_phase"}
		var extra_blocker := {}
		if planned.get("kind") == "end_phase" and duel.phase == ELDuel.Phase.ATTACK and not recalled.get("won", false):
			if not ctx.restricted and bool(asked.get("engine", false)) and smart_engine_guard > 0:
				extra_blocker = _summon_before_loss(ctx, duel, planned)
		# A partial search can leave a legal block out of its cached pass.
		# Keep the blocks already set and spend a fraction of a normal decision on the rest.
		if recalled.get("keep_blocks", false):
			ctx.revise = false
		elif recalled.get("recheck_blocks", false):
			ctx.revise = false
			ctx.budget = maxi(1, ctx.budget / 8) if ctx.budget > 0 else 1000000
		elif not planned.is_empty():
			if not extra_blocker.is_empty(): planned = extra_blocker
			stats.positions = ctx.used
			stats.fights = 0
			stats.engine = "defence_plan" if recalled.get("from_defence", false) else "plan"
			if not extra_blocker.is_empty(): stats.engine = "summon_defence"
			stats.followed = extra_blocker.is_empty()
			if ctx.tracing:
				stats.trace = [{"command": planned, "plan": planned, "prior": 1.0, "value": 0.0, "positions": ctx.used}]
				stats.offered = 1
				stats.untried = []
			return planned
	# Read the attack from the actual next hand when ending defence is forced.
	if smart and asked.get("follow", false) and not ctx.tracing and not duel.setup.get("puzzle_fixed_hands", false) and not duel.setup.has("puzzle_goal"):
		if _must_end_defence(duel, ctx.ai):
			stats.engine = "forced_pass"
			stats.positions = 0
			stats.fights = 0
			return {"kind": "end_phase"}
	ctx.w = chosen_weights(ctx.second) if smart and smart_steady else weights(duel.rng_state, ctx.second)
	ctx.limit = (1 if duel.phase == ELDuel.Phase.ATTACK else 0) + (smart_phases if smart else 0)
	var root := Line.new()
	# A caller may name the original's budget for its own decision (the puzzle
	# generator's naive player) rather than share the duel opponent's setting.
	root.budget = int(asked.get("rules_budget", smart_budget)) if smart else int(asked.get("original_budget", original_budget))
	ctx.replies = smart and smart_replies
	ctx.width = smart_width if smart else 0
	if smart:
		ctx.remember = true
		ctx.orderly = smart_order
		ctx.foe_health = smart_foe_health
		ctx.income = smart_income if ctx.second else 0.0
		if smart_risk > 0.0: ctx.hope = smart_risk * clampf((0.5 - win_chance(ctx, duel, ctx.ai)) * 2.0, 0.0, 1.0)
		ctx.threat = smart_threat
		ctx.lethal = smart_lethal
		# Don't repeat the native evaluation at every node of the rules
		# search when it can't represent the acting hero's entire hand.
		if ELCombatBrain.available and not duel is ELAllodsDuel and duel.heroes[ctx.ai].hand.size() <= ELCombatBrain.HAND:
			ctx.brain_turns = smart_brain_turns
			ctx.brain_moves = smart_brain_moves
			ctx.brain_cards = smart_brain_cards
		elif smart_threat <= 0.0 and smart_lethal <= 0.0:
			# Estimate the coming attack from the armies as they stand.
			ctx.threat = FALLBACK_THREAT
			ctx.lethal = FALLBACK_LETHAL
	if smart and bool(asked.get("engine", false)) and ELCombatBrain.available:
		var engine_began := Time.get_ticks_usec()
		var chosen := _engine(ctx, duel, stats, asked, real)
		_stage(stats, "engine_all", engine_began)
		if not chosen.is_empty(): return chosen
		# A decision nobody waits for any more is not searched again, and is
		# told as such: an empty answer is no command to end the phase.
		if ctx.cancel != null and ctx.cancel.cancelled:
			stats.status = "cancelled"
			return {}
	var search_began := Time.get_ticks_usec()
	# The smarter player reads the rolls the duel will really make; the
	# original of the second game an average of them.
	var start := duel.search_copy(ctx.second and not smart)
	if start.expected_specs: start.spec_expect = ELSpecs.sample_expectation(duel)
	_search(ctx, root, start)
	_stage(stats, "search", search_began)
	if ctx.tracing:
		stats.trace = ctx.trace
		stats.offered = ctx.offered
		stats.untried = ctx.untried
	# The lookahead script layer lives for one think.
	if start.scripts != null and start.scripts.search_only: start.scripts.close()
	stats.positions = ctx.positions
	stats.leaf_hits = ctx.leaf_hits
	stats.fights = ctx.fights
	stats.engine = "search" if smart else "original"
	var best: Line = null
	var ending: Line = null
	# Root moves set aside: an ether spell whose line never uses the ether (a
	# hand over five loses the card at the end of the turn anyway), and a
	# spell that gains too little to be worth the card.
	var rejected: Array[Line] = []
	if smart and smart_ruinous: rejected = _ruinous_lines(ctx, duel)
	for attempt in 3:
		best = null
		var leaf: Line = null
		var runner := -1e9
		for line: Line in ctx.registered:
			var first := line
			while first.parent != null and first.parent.parent != null: first = first.parent
			if rejected.has(first): continue
			if leaf == null or line.value > leaf.value:
				if leaf != null and best != first: runner = maxf(runner, leaf.value)
				leaf = line
				best = first
			elif best != first: runner = maxf(runner, line.value)
		ending = leaf
		if best == null: return {"kind": "end_phase"}
		# With an oversized hand the rules search can spend its horizon
		# declaring a whole group. If the defender can cover it and take
		# a creature for free, compare the next candidate before committing.
		if attempt < 2 and smart and runner > -1e8 and not ctx.restricted and not duel.setup.get("puzzle_goal", {}) \
				and duel.heroes[ctx.ai].hand.size() > ELCombatBrain.HAND and duel.phase == ELDuel.Phase.ATTACK \
				and leaf.value < (100000.0 if ctx.second else 10000.0) and best.steps.size() > 1 \
				and best.steps[0].kind == "attack" and not _late(ctx):
			var group := best.steps.duplicate()
			group.append({"kind": "end_phase"})
			if not _check_attack_exchange(ctx, duel, group, true).is_empty():
				rejected.append(best)
				continue
		if attempt < 2 and smart and best.without >= 0 and duel.heroes[ctx.ai].hand.size() <= 5 and not _needs(duel, leaf, best):
			rejected.append(best)
			continue
		if attempt < 2 and smart and smart_margin > 0.0 and runner > -1e8 and leaf.value - runner < smart_margin and _minor(duel, ctx.ai, best):
			rejected.append(best)
			continue
		break
	if smart and smart_second > 0.0 and ELCombatBrain.available: best = _second_opinion(ctx, duel, best, rejected)
	stats.value = best.value
	if smart and smart_needful and best.steps.is_empty() and String(best.command.kind) in ["cast", "ability"]:
		var turn := _turn_of(ending, best)
		var lean := _needful(ctx, duel, turn)
		if not lean.is_empty() and lean.size() < turn.size() and lean[0] != turn[0]:
			stats.dropped = turn.size() - lean.size()
			return lean[0]
	if smart and bool(asked.get("follow", false)) and best.steps.size() > 1: _remember(real, best.steps, int(asked.get("policy", 0)))
	return best.sent if not best.sent.is_empty() else best.command

## What a proof's settled turns are kept under (see `_proofs`): the duel and
## its edition, the turn, the phase and the hero to move, the state of
## chance, the puzzle objective and the rest of the duel's setup, and the
## opponent's settings. Within one phase only the hero to move gives
## commands, and those only narrow what it can do, so the turns it had no
## forced win within stay settled while the board changes under them.
static func _proof_key(ctx: Context, duel: ELDuel, asked: Dictionary) -> int:
	return hash([duel.identity(), duel.profile.id, duel.turn_serial, duel.phase, duel.attacker, ctx.ai, duel.rng_state, duel.round_number,
		hash(duel.setup), ctx.budget, ctx.restricted, ctx.revise, smart_engine_prove, smart_engine_prove_share, int(asked.get("policy", 0))])

## A graveyard summon competes with spells in hand for the same ether.
## Compare that formation through damage before reading another turn.
static func _can_revive_in_combat(duel: ELDuel, side: int) -> bool:
	var hero: Dictionary = duel.heroes[side]
	if hero.grave.is_empty() or hero.enchantments.is_empty() or duel.army(side).size() >= 10: return false
	var mana := duel.available_mana(side)
	for ability: Dictionary in duel.abilities(side):
		var effect: String = ability.get("effect", "")
		if effect not in ["rebirth", "second_birth"] or ability.get("used", false): continue
		for index in duel.grave_ability_targets(side, ability.key, side):
			var cost := int(ability.cost)
			if effect == "second_birth": cost = int(duel.profile.table("CombatSpells")[hero.grave[index]].Cost)
			if mana >= cost: return true
	return false

## An aspect change can add or remove a fighter before damage. If both
## armies can change aspect, include the opposing response in the first pass.
static func _can_change_aspect_unopposed(duel: ELDuel, side: int) -> bool:
	if duel.profile.id != "el2": return false
	if not duel.heroes[0].enchantments.is_empty() or not duel.heroes[1].enchantments.is_empty(): return false
	var own_change := false
	for id: int in duel.creatures:
		if not duel.pale(id) or not duel.can_change_aspect(id, not duel.in_plane(id)): continue
		if duel.creatures[id].owner != side: return false
		own_change = true
	return own_change

static func _temporary_ether_unlocks_card(duel: ELDuel, side: int) -> bool:
	var hand: Array = duel.heroes[side].hand
	var extra := 0
	for i in hand.size():
		var card := String(hand[i])
		var rule := ELCatalog.rule(duel.profile, card)
		if rule.get("effect", "") == "mana" and duel.can_cast_from_hand(i):
			extra = maxi(extra, int(rule.amount) - duel.cost(card))
	if extra <= 0: return false
	var available := duel.available_mana(side)
	for card: String in hand:
		var shortfall := duel.cost(card) - available
		if shortfall > 0 and shortfall <= extra: return true
	return false

## Even without ether, firing spores trades a blocker for damage and
## can give the other hero a creature to revive. Read its reply.
static func _has_spores(duel: ELDuel, side: int) -> bool:
	for c: Dictionary in duel.army(side):
		if c.card in ["SPFG", "CAFG"] and duel.can_use_ability(c.id, "spores"): return true
	return false

## Mirror automatic recovery at the start of the other hero's turn.
## A mastery with any chance to free the attacker is a threat. Forecast
## it without consuming the duel's random rolls.
static func _can_counterattack(duel: ELDuel, foe: Dictionary) -> bool:
	var id := int(foe.id)
	if foe.power <= 0 or duel.has_flag(id, "NoAttack") or duel.in_plane(id): return false
	if foe.resting and duel.cannot_rise(id): return false
	if not (foe.resting or foe.sick) or duel.has_flag(id, "NoAffect"): return true
	if foe.resting and duel.global_enchantment_count("SMOK") > 0 and ELSpecs.expected(duel, foe.owner, "RSMP") <= 0.0:
		return false
	if duel.has_flag(id, "Fly"): return duel.global_enchantment_count("CNAR") == 0
	return duel.global_enchantment_count("FLOD") == 0 or ELSpecs.expected(duel, foe.owner, "UFLP") > 0.0

## Resolve the refresh on a copy so stasis, channel growth and vortex
## all use the same rules as the next real turn. Only count the attack
## tax while it is still active after the refresh.
static func _affordable_attackers(duel: ELDuel, side: int, count: int) -> int:
	if not duel.attacks.is_empty() or duel.global_enchantment_count("LSDS") == 0: return count
	var next := duel.search_copy()
	if next.end_phase() and next.phase == ELDuel.Phase.DEFENCE: next.end_phase()
	if next.phase == ELDuel.Phase.ATTACK and next.attacker == 1 - side:
		var tax := next.global_enchantment_count("LSDS")
		if tax > 0:
			# Check actual casts so upkeep, depleted pages and Stasis
			# cannot grant ether that the opponent cannot use.
			var hand: Array = next.heroes[next.attacker].hand
			for slot in range(hand.size() - 1, -1, -1):
				if next.phase != ELDuel.Phase.ATTACK or next.available_mana(next.attacker) >= count * tax: break
				if slot >= hand.size(): continue
				var rule := ELCatalog.rule(next.profile, hand[slot])
				if rule.get("effect") == "mana" and next.effect_amount(rule) > next.cost(hand[slot]) and next.can_cast_from_hand(slot):
					next.cast(slot, -1)
			count = mini(count, next.available_mana(next.attacker) / tax)
	if next.scripts != null and next.scripts.search_only: next.scripts.close()
	return count

## A ready bodyguard cannot join our attack, so it remains available to
## absorb a hit on the reply. Count only legal, non-trampling blocks.
static func _counterattack_lethal(duel: ELDuel, side: int) -> bool:
	var remaining := int(duel.heroes[side].health)
	var attackers: Array[int] = []
	for foe: Dictionary in duel.army(1 - side):
		if not _can_counterattack(duel, foe): continue
		attackers.append(foe.id)
		remaining -= int(foe.power)
	if remaining > 0: return false
	var limit := _affordable_attackers(duel, side, attackers.size())
	if limit < attackers.size():
		attackers.sort_custom(func(a: int, b: int) -> bool: return duel.creatures[a].power > duel.creatures[b].power)
		# With spare attackers the opponent can choose an evasive one
		# instead of the strongest. Keep the upper bound in that case.
		for i in range(limit, attackers.size()): remaining += int(duel.creatures[attackers[i]].power)
		return remaining <= 0
	# Keep reading a lone lethal threat through damage even if it can
	# currently be blocked. Removing one blocker would open the attack.
	if attackers.size() <= 1: return true
	var reply: ELDuel
	for c: Dictionary in duel.army(side):
		if not duel.ready(c.id) or not duel.has_flag(c.id, "NoAttack"): continue
		if reply == null:
			reply = duel.search_copy()
			reply.phase = ELDuel.Phase.DEFENCE
			reply.attacker = 1 - side
			reply.attacks = attackers
		var best := -1
		for id: int in attackers:
			if duel.has_flag(id, "Trample") or not reply.block_problem(c.id, id).is_empty(): continue
			if best < 0 or duel.creatures[id].power > duel.creatures[best].power: best = id
		if best < 0: continue
		remaining += int(duel.creatures[best].power)
		if remaining > 0: break
		attackers.erase(best)
	if reply != null and reply.scripts != null and reply.scripts.search_only: reply.scripts.close()
	return remaining <= 0

## The compiled engine's command (see `think`), or {} when it has none and the
## search is to decide.
## `duel` is what is read (see `_think`), `real` the duel the decision is
## for, which keeps what is remembered.
static func _engine(ctx: Context, duel: ELDuel, stats: Dictionary, asked: Dictionary, real: ELDuel = null) -> Dictionary:
	if real == null: real = duel
	# A choice made on a model that left out some of the hero's own hand or
	# of what it carries is no choice among all it can do: the engine is not
	# asked, and the search below, which plays the duel's own rules, has the
	# decision's whole time.
	var left_out := ELCombatBrain.own_crowding(duel, ctx.ai)
	if not left_out.is_empty():
		stats.status = "unsupported"
		stats.unsupported = left_out
		stats.crowding = [left_out]
		return {}
	var follow := bool(asked.get("follow", false))
	var proof_key := _proof_key(ctx, real, asked)
	_plans_lock.lock()
	var settled: Dictionary = _proofs.get(proof_key, {})
	_plans_lock.unlock()
	if not settled.is_empty():
		ctx.prove_from = int(settled.from)
		if settled.cut: ctx.prove_share = maxi(1, smart_engine_prove_share / 4)
	var began := Time.get_ticks_usec()
	var phases := smart_engine_phases
	# From attack, three phases include our combat and the opponent's attack.
	# The leaf search resolves blocks and damage. Spend the first pass
	# comparing spells and formations at that horizon before extending it.
	if phases == 4 and duel.phase == ELDuel.Phase.ATTACK and not duel.setup.get("puzzle_fixed_hands", false):
		# Before the first army develops, compare summons through the
		# opponent's full combat reply, including blocks and damage.
		var developing := duel.creatures.size() <= 1 and duel.army(ctx.ai).is_empty()
		if not developing:
			phases = 3
			# Compare attacks and new blockers through the full defensive
			# reply if the opposing army can deal lethal together. Count
			# creatures that will rise when their hero's turn begins.
			if _counterattack_lethal(duel, ctx.ai): phases = 4
			# Spending a temporary ether spell now can leave a better summon
			# out of reach next turn. Compare both plays through the full reply.
			if phases == 3 and _temporary_ether_unlocks_card(duel, ctx.ai):
				phases = 4
			elif phases == 3 and ((duel.available_mana(ctx.ai) == 0 and not _has_spores(duel, ctx.ai)) or _can_change_aspect_unopposed(duel, ctx.ai) or _can_revive_in_combat(duel, ctx.ai)):
				# Resolve the remaining attacks and free abilities through damage
				# before extending to the next hero's completed combat.
				phases = 2
	# Compare spending the area damage now with developing an attacker through this combat.
	if phases == 3 and ELCombatBrain.consider_sweep_in_combat(duel, ctx.restricted): phases = 2
	if not smart_engine_rollouts: stats.requested_phases = phases
	var found := ELCombatBrain.gamble(ctx, duel, smart_engine_rounds, ctx.budget) if smart_engine_rollouts \
		else ELCombatBrain.choose(ctx, duel, phases, ctx.budget, smart_engine_steps, smart_engine_width)
	ctx.rate = float(found.get("positions", 0)) / maxf(1.0, float(Time.get_ticks_usec() - began))
	_stage(stats, "choose", began)
	ctx.used += int(found.get("positions", found.get("games", 0)))
	stats.status = String(found.get("status", "unknown" if found.is_empty() else "heuristic"))
	# Measuring aid: what the model left out of the position, by name.
	stats.crowding = found.get("crowding", [])
	# What the engine got wrong is told apart from what it chose.
	if found.has("error"):
		stats.error = String(found.error)
		found = {}
	# The same, as the packing itself tells it.
	for missing: String in found.get("crowding", []):
		if missing in ["hand%d" % ctx.ai, "artifacts%d" % ctx.ai]:
			stats.unsupported = missing
			found = {}
			break
	if found.is_empty():
		ctx.prove_from = 0
		ctx.prove_share = 0
		return {}
	if smart_engine_prove > 0 and not smart_engine_rollouts and not found.is_empty() and int(found.get("proven", 0)) == 0 and not asked.get("aside", false):
		# Only readings the engine finished are facts about the position.
		var whole := 0 if bool(found.get("unknown", false)) else int(found.get("settled", 0))
		_plans_lock.lock()
		if _proofs.size() > 256: _proofs.clear()
		_proofs[proof_key] = {"from": maxi(ctx.prove_from, whole + 1 if whole > 0 else 0), "cut": int(found.get("cut", 0)) != 0}
		_plans_lock.unlock()
	# What follows asks the engine about other positions.
	ctx.prove_from = 0
	ctx.prove_share = 0
	# Measuring aid: how far the engine read, and whether its budget ran out.
	stats.far = int(found.get("far", 0))
	stats.depth = int(found.get("depth", 0))
	stats.workers = int(found.get("workers", 1))
	stats.guarded = int(found.get("guarded", 0))
	stats.cut = bool(found.get("aborted", false))
	# Measuring aid: the engine's whole line as it gave it, for a caller
	# that asks for it.
	if stats.has("line"): stats.line = found.get("raw", PackedInt32Array())
	# A win read to its end is played as it was read.
	if int(found.get("proven", 0)) > 0:
		stats.positions = int(found.get("positions", 0))
		stats.fights = 0
		stats.value = float(found.value)
		stats.proven = int(found.proven)
		stats.engine = "proof"
		# A proof takes the first winning line it reads, and that can open
		# with an attack thrown at ready blockers. When ending the phase wins
		# as soon, the hero keeps its creatures.
		if smart_quiet_proof and String(found.command.get("kind", "")) == "attack" and _quiet_win(ctx, duel, int(found.proven)):
			stats.engine = "proof_quiet"
			_engine_trace(ctx, duel, stats, {"kind": "end_phase"}, float(found.value))
			return {"kind": "end_phase"}
		var won: Array = found.get("line", [])
		if smart_quiet_proof and duel.phase == ELDuel.Phase.DEFENCE and follow:
			var spare := _spare_proven_blockers(ctx, duel, won, int(found.proven))
			stats.positions = ctx.used
			if not spare.is_empty():
				won = spare
				found.command = won[0]
				stats.engine = "proof_quiet"
		# Nor does the first winning line it reads leave out what the win
		# has no use for: a channel given away for ether nothing spends.
		if smart_needful:
			var lean := _proven_without(ctx, duel, _needful(ctx, duel, won, _goes_on(found, won)), int(found.proven))
			stats.positions = maxi(int(stats.positions), ctx.used)
			if lean.size() < won.size():
				stats.dropped = won.size() - lean.size()
				won = lean
				found.command = won[0]
		if follow and won.size() > 1: _remember(real, won, int(asked.get("policy", 0)), true)
		_engine_trace(ctx, duel, stats, found.command, float(found.value))
		return found.command
	var stage_began := Time.get_ticks_usec()
	if smart_engine_likely and not smart_engine_rollouts and not found.is_empty() and _unlikely(ctx, duel, found.command):
		found = _likely(ctx, duel, found, stats)
		_stage(stats, "likely", stage_began)
	# A spell for one side's creatures is never laid on the other's: the
	# engine's model can value a buff on the other hero's creature or a curse
	# on its own, but the original never casts one so (SPELL_SIDES).
	stage_began = Time.get_ticks_usec()
	if smart_ruinous and not found.is_empty() and _ruinous(ctx, duel, found.command):
		var instead := _right_side(ctx, duel, found, stats)
		# Where all else loses the duel at once, it is the way out.
		if float(instead.get("value", 0.0)) > -LOST_VALUE: found = instead
	elif not found.is_empty() and _wrong_side(ctx, duel, found.command):
		found = _right_side(ctx, duel, found, stats)
		_stage(stats, "sides", stage_began)
	# With the duel read as lost whatever it does, an attack is no better
	# than holding back; the hero keeps its creatures as a player would.
	stage_began = Time.get_ticks_usec()
	if smart_hold_lost and not found.is_empty() and float(found.get("value", 0.0)) <= -LOST_VALUE:
		var held := _hold_when_lost(ctx, duel, found)
		if not held.is_empty():
			stats.held = int(stats.get("held", 0)) + 1
			found = held
		_stage(stats, "held", stage_began)
	stage_began = Time.get_ticks_usec()
	# An ether spell that nothing in the line after it needs stays in the
	# hand, and the line goes on without it.
	if smart_idle and not smart_engine_rollouts and not found.is_empty():
		var instead := _unneeded(duel, found, ctx.restricted)
		if not instead.is_empty() and _holds(ctx, duel, instead.command): found = instead
		if not instead.is_empty(): _stage(stats, "idle", stage_began)
	# Neither is anything else played that only costs its own side: where no
	# line saves the duel all are worth the same, and where the reading ran
	# out of commands an idle one hides the worst of what comes after it.
	stage_began = Time.get_ticks_usec()
	if smart_needful and not smart_engine_rollouts and not found.is_empty() and found.get("line", []).size() > 0:
		var lean := _needful(ctx, duel, found.line, _goes_on(found, found.line), float(found.get("value", 0.0)) <= -LOST_VALUE)
		if lean != found.line:
			stats.dropped = int(stats.get("dropped", 0)) + 1
			found.line = lean
			found.command = lean[0]
			_stage(stats, "needful", stage_began)
	stage_began = Time.get_ticks_usec()
	var beyond := _beyond(ctx, duel, found) if smart_engine_beyond > 0 and not smart_engine_rollouts and not _late(ctx) else {}
	if not beyond.is_empty() and (_wrong_side(ctx, duel, beyond.command) or (smart_ruinous and _ruinous(ctx, duel, beyond.command))): beyond = {}
	_stage(stats, "beyond", stage_began)
	# Measuring aid: a class of the engine's decisions is handed back to
	# the search, to see how much of the difference between them it holds.
	if smart_engine_defer != 0:
		var chosen: Dictionary = beyond.command if not beyond.is_empty() else found.get("command", {})
		if chosen.is_empty() or smart_engine_defer & _decision_class(duel, ctx.ai, chosen):
			beyond = {}
			found = {}
	if not beyond.is_empty():
		stats.positions = int(beyond.positions) + int(found.get("positions", 0))
		stats.fights = 0
		stats.value = float(beyond.value)
		stats.engine = "beyond"
		_engine_trace(ctx, duel, stats, beyond.command, float(beyond.value))
		return beyond.command
	if not found.is_empty():
		stats.positions = int(found.get("positions", found.get("games", 0)))
		stats.fights = 0
		stats.value = float(found.get("value", found.get("share", 0.0)))
		stats.engine = "native"
		var line: Array = found.get("line", [])
		if duel.phase == ELDuel.Phase.DEFENCE:
			var check_trade: bool = (stats.cut or found.get("selective_win", "") == "refuted") and not duel.setup.get("puzzle_goal", {})
			var rescue := _surviving_defence(ctx, duel, line if not line.is_empty() else [found.command], check_trade)
			if not rescue.is_empty():
				line = rescue.line
				found.command = line[0]
				stats.engine = "survival"
				stats.value = rescue.value
		elif not ctx.restricted and not found.get("terminal", false) and not duel.setup.get("puzzle_goal", {}) and not _late(ctx):
			var spend: Dictionary = found.command
			# A cached attack line can spend the spell on its second command.
			if spend.get("kind") == "attack" and line.size() > 1 and line[1].get("kind") == "cast":
				spend = line[1]
			var combat := _save_removal(ctx, duel, spend)
			if combat.is_empty() and not _late(ctx):
				combat = _withdraw_after_redraw(ctx, duel, line)
			if combat.is_empty() and not _late(ctx):
				combat = _clear_last_army(ctx, duel)
			if combat.is_empty() and not _late(ctx):
				combat = _defer_dispel(ctx, duel, line)
			if combat.is_empty() and not _late(ctx):
				combat = _pressure_walls(ctx, duel, line)
			if combat.is_empty() and stats.cut and phases == 4 and not _late(ctx):
				combat = _race_followup(ctx, duel, line)
			# Even a completed search can miss a capture when the opponent
			# has enough blockers to cover the entire group.
			var covered: bool = line.size() >= 2 and line[0].kind == "attack" \
				and duel.army(1 - ctx.ai).size() >= line.size() - 1
			if combat.is_empty() and (stats.cut or covered or spend.get("kind") in ["cast", "ability"]) and not _late(ctx):
				combat = _check_attack_exchange(ctx, duel, line, stats.cut)
				if not combat.is_empty() and combat.line.size() == 1 and combat.line[0].kind == "end_phase":
					var draw := _draw_before_passing(ctx, duel, line)
					if not draw.is_empty(): combat.line = [draw]
			if not combat.is_empty() and not _late(ctx) and _holds(ctx, duel, combat.line[0], combat.line):
				line = combat.line
				found.command = line[0]
				stats.engine = "combat_reserve"
				stats.value = combat.value
		if follow and stats.engine == "native" and found.has("next_turn_cast"):
			if not stats.cut and not ctx.restricted and not duel.setup.get("puzzle_goal", {}):
				_remember_next_cast(ctx, real, found.next_turn_cast, int(asked.get("policy", 0)), line)
		if follow and line.size() > 1:
			# A spell or ability may use the last completed search step.
			# Reconsider the group before committing its first attacker.
			var recheck_first_attack: bool = (duel.phase == ELDuel.Phase.ATTACK
				and line[0].kind in ["cast", "ability"]
				and stats.cut and (line.size() >= int(stats.depth)
					or (not ctx.restricted and not found.get("terminal", false)
						and not duel.setup.get("puzzle_goal", {}) and _outnumbered_group(duel, line))))
			var recheck_blocks: bool = (duel.phase == ELDuel.Phase.DEFENCE and stats.cut
				and ctx.revise and stats.engine != "survival" and not found.get("terminal", false))
			var recheck_pass: bool = (duel.phase == ELDuel.Phase.ATTACK and phases == 4
				and stats.engine == "native" and not found.get("terminal", false)
				and not ctx.restricted and not duel.setup.get("puzzle_goal", {}))
			_remember(real, line, int(asked.get("policy", 0)), false, recheck_first_attack, recheck_blocks, recheck_pass, not ctx.restricted)
		elif follow and duel.phase == ELDuel.Phase.DEFENCE and line.size() == 1 and line[0].get("kind") == "block":
			# The guard found an alternative on one of its three attempts,
			# or returned the escape directly (14).
			if int(found.get("guarded", 0)) in [1, 2, 3, 14]:
				_remember_guarded_block(real, line[0], int(asked.get("policy", 0)))
		_engine_trace(ctx, duel, stats, found.command, float(stats.value))
		return found.command
	return {}

## Reconsider a follow-up summon before walking into a double block.
## Keep tactical spells in the plan. Draining the opponent's ether,
## for example, can make the counterattack much weaker.
static func _outnumbered_group(duel: ELDuel, line: Array) -> bool:
	if not duel.attacks.is_empty(): return false
	var attackers := 0
	var summon := false
	for step: Dictionary in line:
		if step.kind == "attack": attackers += 1
		elif attackers > 0 and step.kind == "cast":
			if ELCatalog.rule(duel.profile, step.get("card", "")).get("effect") != "summon": return false
			summon = true
	if attackers < 2 or not summon: return false
	var ready := 0
	for c: Dictionary in duel.army(1 - duel.attacker):
		if duel.ready(c.id): ready += 1
	return ready > attackers

## A short search can spend all its steps declaring attackers. Compare
## complete blocks with passing at the same point in the next turn. Only
## abandon the attack if the defender can take a creature or open up a
## counterattack at no cost. Preserve the opening spells and abilities on
## both branches, including their random rolls.
static func _check_attack_exchange(ctx: Context, duel: ELDuel, line: Array, check_trade := false) -> Dictionary:
	if not duel.attacks.is_empty() or line.size() < 2: return {}
	if duel.army(1 - ctx.ai).is_empty(): return {}
	# The native line stops at a redraw if its next spell exists only in
	# the forecast hand. Test the attack without assuming that spell arrives.
	var redraw := ""
	if check_trade and line.size() >= 3 and line.back().kind == "cast" and line[0].kind == "attack":
		var rule := ELCatalog.rule(duel.profile, line.back().card)
		if rule.get("effect") == "redraw" and rule.get("scope") == "self":
			redraw = line.back().card
			line = line.slice(0, -1) + [{"kind": "end_phase"}]
	# Gnaw removes a grave card without adding combat power. If the
	# search stopped there, resolve the declared group against blocks
	# before committing it. Keep Gnaw on both sides of the comparison.
	if check_trade and line[0].kind == "attack" and line.back().kind == "ability" \
			and line.back().key == "gnaw":
		line = line + [{"kind": "end_phase"}]
	if line.back().kind != "end_phase": return {}
	var first := 0
	while line[first].kind in ["cast", "ability"]: first += 1
	if first == line.size() - 1: return {}
	if line[first].kind != "attack": return {}
	var mixed := false
	for i in range(first + 1, line.size() - 1):
		if line[i].kind == "attack": continue
		if not check_trade or not redraw.is_empty() or line[i].kind not in ["cast", "ability"]: return {}
		mixed = true
	var hold := duel.search_copy()
	for i in first:
		if not apply(hold, line[i]) or hold.phase != ELDuel.Phase.ATTACK:
			if hold.scripts != null and hold.scripts.search_only: hold.scripts.close()
			return {}
	var attack := hold.search_copy()
	var result := {}
	var legal := true
	for i in range(first, line.size()):
		if not apply(attack, line[i]):
			legal = false
			break
	if legal and attack.phase == ELDuel.Phase.DEFENCE and hold.end_phase():
		if hold.phase == ELDuel.Phase.DEFENCE: hold.end_phase()
		if hold.phase == ELDuel.Phase.ATTACK and hold.attacker != ctx.ai:
			if not redraw.is_empty():
				result = _develop_before_redraw(ctx, duel, attack, hold, redraw)
			else:
				result = _losing_exchange(ctx, attack, hold, check_trade, mixed)
			if not result.is_empty(): result.line = line.slice(0, first) + result.line
			elif mixed and not _late(ctx):
				# Keep the spells on both branches when comparing casualties.
				# The earlier lethal check can still veto the whole sequence.
				var retained := line.filter(func(step: Dictionary) -> bool: return step.kind != "attack")
				var alternative := duel.search_copy()
				for step: Dictionary in retained:
					if alternative.phase != ELDuel.Phase.ATTACK or alternative.attacker != ctx.ai \
							or not alternative.attacks.is_empty() or not apply(alternative, step):
						legal = false
						break
				if legal and alternative.phase == hold.phase and alternative.attacker == hold.attacker:
					result = _losing_exchange(ctx, attack, alternative, check_trade)
					if not result.is_empty():
						result.line = _protect_summon(ctx, duel, retained, alternative)
				if alternative.scripts != null and alternative.scripts.search_only: alternative.scripts.close()
	for copy: ELDuel in [attack, hold]:
		if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
	return result

## After cancelling an attack, its toughness bonus may do more for
## the new summon. Compare a single Sting after the enemy refreshes.
static func _protect_summon(ctx: Context, duel: ELDuel, retained: Array, next: ELDuel) -> Array:
	if ctx.restricted or retained.size() != 3 or retained[0].kind != "cast" or retained[1].kind != "cast" or _late(ctx): return retained
	var buff: Dictionary = retained[0].duplicate()
	var summon: Dictionary = retained[1].duplicate()
	var target := int(buff.get("target", -1))
	var id := duel.next_id
	if not duel.creatures.has(target) or duel.creatures[target].owner != ctx.ai or not next.creatures.has(id) \
			or next.creatures[id].owner != ctx.ai or next.creatures[id].card != summon.get("card") \
			or ELCatalog.rule(duel.profile, buff.get("card", "")).get("toughness", 0) <= 0: return retained
	var source := -1
	for c: Dictionary in next.army(1 - ctx.ai):
		if next.can_use_ability(c.id, "sting", next.abilities(c.id)):
			source = c.id
			break
	if source < 0: return retained
	var hit := next.search_copy()
	var vulnerable := hit.use_ability(source, "sting", id) and not hit.creatures.has(id)
	if hit.scripts != null and hit.scripts.search_only: hit.scripts.close()
	if not vulnerable or _late(ctx): return retained
	# Restore the summon slot before casting it first. Removing that
	# card shifts the enchantment slot only if the summon preceded it.
	if summon.index >= buff.index: summon.index += 1
	else: buff.index -= 1
	buff.target = id
	var trial := duel.search_copy()
	var safe := apply(trial, summon) and trial.creatures.has(id) and apply(trial, buff) \
		and trial.end_phase() and trial.phase == next.phase and trial.attacker == next.attacker
	for unit: int in [id, target]:
		if not safe: break
		var reply := trial.search_copy()
		safe = reply.use_ability(source, "sting", unit) and reply.creatures.has(unit)
		if reply.scripts != null and reply.scripts.search_only: reply.scripts.close()
	if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	return [summon, buff, retained.back()] if safe else retained

## Committing the army before redrawing can discard a useful summon and
## expose the hero. Only reconsider when the defender can take a
## creature for free, keep most of its health and increase the return attack.
static func _develop_before_redraw(ctx: Context, duel: ELDuel, attack: ELDuel, hold: ELDuel, redraw: String) -> Dictionary:
	var side := ctx.ai
	var foe := 1 - side
	var danger := incoming(hold)
	var risky := false
	for plan: Array in BLOCK_PLANS:
		if _late(ctx): return {}
		var reply := attack.search_copy()
		var blocks := Line.new()
		blocks.command = {"plan": plan[0]}
		if _block_plan(ctx, blocks, reply) and reply.end_phase() and reply.phase == hold.phase \
				and reply.attacker == foe and reply.army(side).size() < hold.army(side).size() \
				and reply.army(foe).size() >= hold.army(foe).size() \
				and reply.heroes[foe].health >= hold.heroes[foe].health - 2 and incoming(reply) > danger:
			var loss := side_value(ctx, hold, side) - side_value(ctx, reply, side)
			risky = loss > 0 and loss > 2 * (side_value(ctx, hold, foe) - side_value(ctx, reply, foe))
		if reply.scripts != null and reply.scripts.search_only: reply.scripts.close()
		if risky: break
	if not risky or _late(ctx): return {}
	var best := {}
	var pass_value := -INF
	var redraw_value := -INF
	var options := ELCombatBrain.weigh(ctx, duel, 3, 1000, smart_engine_steps, smart_engine_width)
	for option: Dictionary in options:
		var action: Dictionary = option.command
		if action.kind == "end_phase": pass_value = option.value
		elif action.get("card") == redraw: redraw_value = maxf(redraw_value, option.value)
		elif action.kind == "cast" and ELCatalog.rule(duel.profile, action.card).get("effect") == "summon":
			if best.is_empty() or option.value > best.value: best = option
	if best.is_empty() or redraw_value == -INF or best.value <= maxf(pass_value, redraw_value) + smart_engine_beyond_margin: return {}
	return {"line": [best.command], "value": best.value}

## A new hand can leave a previously declared attacker without support.
## Compare the actual redraw on both lines. Withdrawing on the copy
## respects mandatory attacks and does not pay the attack tax twice.
static func _withdraw_after_redraw(ctx: Context, duel: ELDuel, line: Array) -> Dictionary:
	if duel.attacks.size() != 1 or line.size() != 2 or line[0].kind != "cast" or line[1].kind != "end_phase": return {}
	var rule := ELCatalog.rule(duel.profile, line[0].card)
	if rule.get("effect") != "redraw" or rule.get("scope") != "self": return {}
	var withdraw := {"kind": "attack", "id": duel.attacks[0]}
	var attack := duel.search_copy()
	var result := {}
	if apply(attack, line[0]) and attack.phase == ELDuel.Phase.ATTACK and attack.attacks == duel.attacks:
		var hold := attack.search_copy()
		if apply(hold, withdraw) and hold.end_phase() and hold.phase == ELDuel.Phase.ATTACK \
				and hold.attacker != ctx.ai and attack.end_phase() and attack.phase == ELDuel.Phase.DEFENCE:
			result = _losing_exchange(ctx, attack, hold, true)
			if not result.is_empty(): result.line = [line[0], withdraw, line[1]]
		if hold.scripts != null and hold.scripts.search_only: hold.scripts.close()
	if attack.scripts != null and attack.scripts.search_only: attack.scripts.close()
	return result

static func _losing_exchange(ctx: Context, attack: ELDuel, hold: ELDuel, check_trade := false, interleaved := false) -> Dictionary:
	var side := ctx.ai
	var foe := 1 - side
	var allied := side_value(ctx, hold, side)
	var enemy := side_value(ctx, hold, foe)
	# The first command can be a safe summon while the rest of the line
	# exhausts its supporting blockers. Declining all blocks is also a legal
	# reply and can reveal a forced win the proof from defence missed.
	if smart_engine_guard > 0 and not _late(ctx) and incoming(hold) < hold.heroes[side].health:
		var unblocked := attack.search_copy()
		var losing := false
		if unblocked.end_phase() and unblocked.phase == hold.phase and unblocked.attacker == foe:
			var damage := incoming(unblocked)
			if damage >= unblocked.heroes[side].health:
				losing = _foe_win_proven(ctx, attack, 1, maxi(1000, _share(ctx, 20000)))
			elif check_trade and unblocked.heroes[side].health < hold.heroes[side].health and not _late(ctx):
				# A spell or trigger can put us within direct damage range
				# even when the opponent has no attacking power.
				losing = _foe_win_proven(ctx, unblocked, 1, 1000)
			if not losing and check_trade and smart_engine_guard >= 2 and attack.attacks.size() >= 2 \
					and damage > incoming(hold) and 2 * damage >= unblocked.heroes[side].health and not _late(ctx):
				losing = _foe_win_proven(ctx, unblocked, 2, 1000)
		if unblocked.scripts != null and unblocked.scripts.search_only: unblocked.scripts.close()
		if losing:
			return {"line": [{"kind": "end_phase"}], "value": allied - enemy}
	# Spells played between attackers also change the two armies' values.
	# Those changes aren't a cost of blocking.
	if interleaved: return {}
	if _blocked_exchange(ctx, attack, hold, check_trade, allied, enemy):
		return {"line": [{"kind": "end_phase"}], "value": allied - enemy}
	if check_trade and attack.attacks.size() >= 2 and not _late(ctx) \
			and _gaze_exchange(ctx, attack, hold, allied, enemy):
		return {"line": [{"kind": "end_phase"}], "value": allied - enemy}
	# Passing skips defence. Attacking can give the opponent time to
	# spend leftover ether on summons immediately before replenishment.
	if check_trade and not _late(ctx) and attack.available_mana(foe) > 0:
		var brood: ELDuel
		for unit: Dictionary in attack.army(foe):
			var board := attack if brood == null else brood
			if not board.ready(unit.id) or not board.can_use_ability(unit.id, "brood", board.abilities(unit.id)): continue
			if brood == null: brood = attack.search_copy()
			brood.use_ability(unit.id, "brood", -1)
		if brood != null:
			var worse := brood.army(foe).size() > attack.army(foe).size() \
				and _blocked_exchange(ctx, brood, hold, true, allied, enemy)
			if brood.scripts != null and brood.scripts.search_only: brood.scripts.close()
			if worse: return {"line": [{"kind": "end_phase"}], "value": allied - enemy}
	return {}

static func _mixed_blocks(blocks: Line, reply: ELDuel, weak_first: bool) -> void:
	_block_scored(blocks, reply, 2, false, weak_first)
	if not weak_first: _block_scored(blocks, reply, 4, true)
	_block_smallest(blocks, reply, true)

## Gaze removes an attacker before blocks are assigned. Compare with
## passing, since using the ability also costs the defender a blocker.
static func _gaze_exchange(ctx: Context, attack: ELDuel, hold: ELDuel, allied: float, enemy: float) -> bool:
	var side := ctx.ai
	var foe := 1 - side
	for unit: Dictionary in attack.army(foe):
		if not attack.ready(unit.id) or not attack.can_use_ability(unit.id, "gaze"): continue
		for target: int in attack.attacks:
			if _late(ctx): return false
			var reply := attack.search_copy()
			var worse := false
			if reply.use_ability(unit.id, "gaze", target) and reply.phase == ELDuel.Phase.DEFENCE:
				_mixed_blocks(Line.new(), reply, false)
				if reply.end_phase() and reply.phase == hold.phase and reply.attacker == foe \
						and reply.heroes[foe].health >= hold.heroes[foe].health \
						and reply.heroes[side].health <= hold.heroes[side].health:
					var lost := hold.army(side).size() - reply.army(side).size()
					var taken := hold.army(foe).size() - reply.army(foe).size()
					if lost >= 2 and lost > taken:
						var loss := allied - side_value(ctx, reply, side)
						worse = loss > 0.0 and loss > 1.5 * (enemy - side_value(ctx, reply, foe))
			if reply.scripts != null and reply.scripts.search_only: reply.scripts.close()
			if worse: return true
	return false

static func _blocked_exchange(ctx: Context, attack: ELDuel, hold: ELDuel, check_trade: bool, allied: float, enemy: float) -> bool:
	var side := ctx.ai
	var foe := 1 - side
	# The normal plans favor the cheapest blocker. With spare defenders,
	# also try the toughest one first in each fight. A regenerating unit
	# can absorb the first hits while the next blocker kills the attacker.
	var tough_first := attack.army(foe).size() > attack.attacks.size()
	var mixed := tough_first and attack.attacks.size() > 1
	var check_counter: bool = check_trade and smart_engine_guard > 0 and attack.attacks.size() > 1 \
		and incoming(hold) < hold.heroes[side].health
	for index in BLOCK_PLANS.size() + int(tough_first) + 2 * int(mixed):
		if _late(ctx): break
		var reply := attack.search_copy()
		var blocks := Line.new()
		if index > BLOCK_PLANS.size():
			# Try single blocks before grouping the remaining defenders.
			# Lead groups with a tough blocker so a small one can stop
			# another attacker instead of absorbing the first hit.
			# A strong blocker may die facing the largest attacker but
			# survive a smaller one. Try both assignment orders.
			_mixed_blocks(blocks, reply, index == BLOCK_PLANS.size() + 2)
		elif index == BLOCK_PLANS.size():
			_block_scored(blocks, reply, 4, true)
		else:
			blocks.command = {"plan": BLOCK_PLANS[index][0]}
			_block_plan(ctx, blocks, reply)
		var resolved: bool = not blocks.sent.is_empty() and reply.end_phase() and reply.phase == hold.phase \
			and reply.attacker == hold.attacker \
			and reply.heroes[side].health <= hold.heroes[side].health
		var no_damage: bool = resolved and reply.heroes[foe].health >= hold.heroes[foe].health
		var taken := hold.army(foe).size() - reply.army(foe).size() if resolved else 0
		var unanswered := no_damage and taken <= 0
		# A fallen leader can weaken both armies. Credit the benefit of
		# removing its aura from the enemy against the full cost to us.
		var worse := false
		if unanswered and reply.army(side).size() < hold.army(side).size():
			var loss := allied - side_value(ctx, reply, side)
			worse = loss > 0.0 and loss > enemy - side_value(ctx, reply, foe)
			if worse and attack.attacks.size() == 1 and _can_recover_attacker(hold, reply, attack.attacks[0]):
				worse = false
		elif check_trade and unanswered and taken < 0 and incoming(reply) > incoming(hold):
			# Expiring creatures can disappear on either line. Even at
			# equal numbers, avoid giving the defender a stronger army.
			worse = side_value(ctx, reply, side) <= allied and side_value(ctx, reply, foe) > enemy
		elif check_trade and resolved and attack.attacks.size() > 1 and taken <= 0 \
				and reply.heroes[foe].health == hold.heroes[foe].health - 1 \
				and reply.heroes[foe].health > _army_power(hold, side) \
				and reply.army(side).size() < hold.army(side).size():
			# One point of damage rarely pays for losing a formation.
			# Include the value of lost auras on both armies.
			var loss := allied - side_value(ctx, reply, side)
			worse = loss > 0.0 and loss > 1.5 * (enemy - side_value(ctx, reply, foe))
		elif check_trade and resolved and taken >= 1 and hold.army(side).size() - reply.army(side).size() > taken \
				and reply.heroes[foe].health >= hold.heroes[foe].health - 2 \
				and reply.heroes[foe].health > _army_power(hold, side):
			# A double block can kill a leader and weaken the other attackers
			# mid-fight. Count the lost bonuses on both sides before accepting
			# an outnumbered trade for chip damage outside finishing range.
			var loss := allied - side_value(ctx, reply, side)
			worse = loss > 0.0 and loss > 1.25 * (enemy - side_value(ctx, reply, foe))
		elif check_trade and no_damage and taken == attack.attacks.size() and hold.army(side).size() - reply.army(side).size() == taken \
				and attack.attacks.all(func(id: int) -> bool: return hold.creatures.has(id) and not reply.creatures.has(id)):
			# A truncated search can miss a double block that trades every
			# attacker for cheaper defenders. Leave close trades alone.
			var loss := allied - side_value(ctx, reply, side)
			worse = loss > 0.0 and loss > 1.25 * (enemy - side_value(ctx, reply, foe))
		elif unanswered and attack.attacks.size() == 1:
			# A regenerating blocker may be paid for just before the enemy
			# refreshes ether. Compare what actually remains next turn.
			var id := int(attack.attacks[0])
			worse = hold.ready(id) and reply.creatures.has(id) and not reply.ready(id) \
				and reply.heroes == hold.heroes and reply.creatures.keys() == hold.creatures.keys() \
				and side_value(ctx, reply, foe) >= enemy and side_value(ctx, reply, side) <= allied \
				and (incoming(reply) > incoming(hold) or _free_sting(attack, blocks.steps, reply))
		# A legal block order can remove the last defenders even when
		# a proof from the start of defence runs out of search budget.
		if not worse and check_counter and no_damage and not _late(ctx) \
				and incoming(reply) >= reply.heroes[side].health:
			# A wide board needs more room to verify the return attack
			# after the defender has covered every attacker.
			worse = _foe_win_proven(ctx, reply, 1, 2000 if blocks.steps.size() > attack.attacks.size() else 1000)
		if reply.scripts != null and reply.scripts.search_only: reply.scripts.close()
		if worse: return true
	return false

static func _army_power(board: ELDuel, side: int) -> int:
	var total := 0
	for c: Dictionary in board.army(side): total += maxi(0, c.power)
	return total

## With two control spells, consider taking a defender now and saving
## the dispel. The next enemy summon can become our source of reinforcements.
static func _defer_dispel(ctx: Context, duel: ELDuel, line: Array) -> Dictionary:
	var side := ctx.ai
	var foe := 1 - side
	if line.size() != 3 or line[0].get("card") != "CLNP" or line[0].get("target") != foe \
			or line[1].get("card") not in ELCatalog.CONTROL or line[2].kind != "end_phase" \
			or not duel.creatures.has(line[1].get("target", -1)) or not duel.attacks.is_empty() \
			or duel.heroes[side].hand.count(line[1].card) < 2: return {}
	if not duel.heroes[foe].enchantments.any(func(e: Dictionary) -> bool: return e.id == line[0].get("grave") and e.card == "MNTX"): return {}
	var control: Dictionary = line[1].duplicate()
	control.index = duel.heroes[side].hand.find(control.card)
	# Compare different creature types. Replaying a whole enemy turn
	# for every identical token can exhaust the remaining search budget.
	var seen := {}
	seen[duel.creatures[line[1].target].card] = true
	for unit: Dictionary in duel.army(foe):
		if _late(ctx) or _share(ctx, 40000) < 40000: break
		if unit.card in seen: continue
		seen[unit.card] = true
		control.target = unit.id
		var trial := duel.search_copy()
		var plan := [control, {"kind": "end_phase"}]
		var better := apply(trial, control) and trial.end_phase() and _can_capture_brood(ctx, trial, control.card)
		if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
		if not better: continue
		var original := duel.search_copy()
		for step: Dictionary in line:
			if not apply(original, step):
				better = false
				break
		if better: better = not _can_capture_brood(ctx, original, control.card)
		if original.scripts != null and original.scripts.search_only: original.scripts.close()
		if better and not _late(ctx):
			return {"line": plan, "value": side_value(ctx, duel, side) - side_value(ctx, duel, foe)}
		break
	return {}

## Only evaluate on a private copy. The reply is a prediction, so the
## proposed opening still goes through the normal forced-loss check.
static func _can_capture_brood(ctx: Context, board: ELDuel, card: String) -> bool:
	var foe := 1 - ctx.ai
	if board.phase != ELDuel.Phase.ATTACK or board.attacker != foe or _late(ctx): return false
	if not board.heroes[foe].hand.any(func(c: String) -> bool: return ELCatalog.first_ability(board.profile, c).get("key") == "brood"): return false
	var first := board.next_id
	var reply := ELCombatBrain.choose(_foe_context(ctx), board, 3, 20000, smart_engine_steps, smart_engine_width)
	ctx.used += int(reply.get("positions", 0))
	for step: Dictionary in reply.get("line", []):
		if not apply(board, step): return false
	if board.phase == ELDuel.Phase.DEFENCE and board.active_side() == ctx.ai:
		if not board.end_phase(): return false
	if board.phase != ELDuel.Phase.ATTACK or board.attacker != ctx.ai or _late(ctx): return false
	var index: int = board.heroes[ctx.ai].hand.find(card)
	if index < 0: return false
	for unit: Dictionary in board.army(foe):
		if unit.id >= first and ELCatalog.first_ability(board.profile, unit.card).get("key") == "brood":
			return board.cast(index, unit.id) and board.creatures.has(unit.id) and board.creatures[unit.id].owner == ctx.ai
	return false

## When a short search ends with a summon behind an unblocked attacker,
## also test strengthening that attacker. A proof after a predicted
## reply just ranks the alternatives. It is not a proof from the root.
static func _race_followup(ctx: Context, duel: ELDuel, line: Array) -> Dictionary:
	var side := ctx.ai
	if line.size() < 3 or line.back().kind != "end_phase" or line[-2].kind != "cast" \
			or not duel.attacks.is_empty() or not duel.heroes[side].hand.has("MGHT") \
			or not duel.profile.table("CombatCreatures").has(line[-2].card): return {}
	var prefix := line.slice(0, -2)
	if not prefix.any(func(c: Dictionary) -> bool: return c.kind == "attack"): return {}
	var base := duel.search_copy()
	var legal := true
	for move: Dictionary in prefix:
		if not apply(base, move) or base.phase != ELDuel.Phase.ATTACK:
			legal = false
			break
	var index: int = base.heroes[side].hand.find("MGHT")
	var best := {}
	if legal and index >= 0 and base.can_cast_from_hand(index) and base.attacks.size() == 1:
		var buff := {"kind": "cast", "index": index, "card": "MGHT", "target": base.attacks[0], "grave": -1, "power": 0}
		if _winning_reply(ctx, base, buff) and not _late(ctx) and not _winning_reply(ctx, base, line[-2]):
			best = {"line": prefix + [buff, line.back()], "value": side_value(ctx, base, side) - side_value(ctx, base, 1 - side)}
	if base.scripts != null and base.scripts.search_only: base.scripts.close()
	return best

static func _winning_reply(ctx: Context, base: ELDuel, cast: Dictionary) -> bool:
	var board := base.search_copy()
	var win := false
	if apply(board, cast) and board.end_phase() and _must_end_defence(board, 1 - ctx.ai) \
			and board.end_phase() and board.phase == ELDuel.Phase.ATTACK and board.attacker == 1 - ctx.ai and not _late(ctx):
		var foe := _foe_context(ctx)
		var reply := ELCombatBrain.choose(foe, board, 3, 3000, smart_engine_steps, smart_engine_width)
		ctx.used += int(reply.get("positions", 0))
		var complete := true
		for step: Dictionary in reply.get("line", []):
			if not apply(board, step):
				complete = false
				break
		if complete and board.phase == ELDuel.Phase.DEFENCE and board.active_side() == ctx.ai and not _late(ctx):
			var proof := ELCombatBrain.prove(ctx, board, 2, 5000)
			ctx.used += int(proof.get("positions", 0))
			win = proof.get("status", "") == "proven"
	if board.scripts != null and board.scripts.search_only: board.scripts.close()
	return win

## A cancelled attack can free a fighter to draw. Reconsider the hand
## after the draw, but first verify we can still survive by passing.
static func _draw_before_passing(ctx: Context, duel: ELDuel, line: Array) -> Dictionary:
	var side := ctx.ai
	if duel.available_mana(side) > 0 or duel.heroes[side].hand.size() >= ELCombatBrain.HAND or _late(ctx): return {}
	for step: Dictionary in line:
		if step.kind != "attack" or not duel.can_use_ability(step.id, "draw"): continue
		var draw := {"kind": "ability", "id": step.id, "key": "draw", "target": -1, "choice": -1, "amount": -1}
		var hold := duel.search_copy()
		var trial := duel.search_copy()
		var safe: bool = hold.end_phase() and hold.phase == ELDuel.Phase.ATTACK and apply(trial, draw) \
			and trial.heroes[side].hand.size() > duel.heroes[side].hand.size() and trial.end_phase() \
			and trial.phase == hold.phase and trial.attacker == hold.attacker \
			and trial.heroes[side].health >= hold.heroes[side].health and incoming(trial) <= incoming(hold)
		for copy: ELDuel in [hold, trial]:
			if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
		if safe and _holds(ctx, duel, draw, [draw, {"kind": "end_phase"}]): return draw
	return {}

## When the opposing spellbook is exhausted, returning every fighter
## to hand and discarding them can remove the last threat permanently.
## Verify the discard and a playable replacement on the actual rules.
static func _clear_last_army(ctx: Context, duel: ELDuel) -> Dictionary:
	var side := ctx.ai
	var foe := 1 - side
	var hand: Array = duel.heroes[side].hand
	if not ctx.second or not hand.has("GRUN") or not hand.has("CURS") or not duel.attacks.is_empty(): return {}
	if duel.army(foe).is_empty() or ELSpellCharges.available(duel.heroes[foe]).any(func(n: int) -> bool: return n > 0): return {}
	var trial := duel.search_copy()
	var plan := []
	for card: String in ["GRUN", "CURS"]:
		var command := {"kind": "cast", "index": trial.heroes[side].hand.find(card), "card": card,
			"target": -1 if card == "GRUN" else foe, "grave": -1, "power": 0}
		if command.index < 0 or not apply(trial, command) or trial.phase != ELDuel.Phase.ATTACK: break
		plan.append(command)
	var best := {}
	if plan.size() == 2 and trial.army(foe).is_empty() and not trial.heroes[foe].hand.any(func(card: String) -> bool: return duel.profile.table("CombatCreatures").has(card)):
		for i in trial.heroes[side].hand.size():
			var card: String = trial.heroes[side].hand[i]
			if not duel.profile.table("CombatCreatures").has(card) or _late(ctx): continue
			var copy := trial.search_copy()
			var summon := {"kind": "cast", "index": i, "card": card, "target": -1, "grave": -1, "power": 0}
			if apply(copy, summon) and copy.army(side).any(func(c: Dictionary) -> bool: return c.power > 0 and not copy.has_flag(c.id, "NoAttack")):
				var value := side_value(ctx, copy, side) - side_value(ctx, copy, foe)
				if best.is_empty() or value > best.value:
					best = {"line": plan + [summon, {"kind": "end_phase"}], "value": value}
			if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
	if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	return best

## A lone attack can leave a wall free to stop the next wave. Spread
## Overload so blocking either small attacker instead of a large one
## would let lethal damage through. Do not divert a planned spell.
static func _pressure_walls(ctx: Context, duel: ELDuel, line: Array) -> Dictionary:
	var side := ctx.ai
	var foe := 1 - side
	var index: int = duel.heroes[side].hand.find("OVRL")
	if index < 0 or not duel.attacks.is_empty() or line.is_empty() or line.back().kind != "end_phase" \
			or not line.all(func(c: Dictionary) -> bool: return c.kind in ["attack", "end_phase"]): return {}
	var walls := duel.army(foe)
	if walls.is_empty() or line.size() - 1 > walls.size() or duel.army(side).size() <= walls.size(): return {}
	var strongest := 0
	for wall: Dictionary in walls:
		if not duel.ready(wall.id) or not duel.has_flag(wall.id, "NoAttack"): return {}
		strongest = maxi(strongest, wall.power)
	var threshold := _damage_threshold(duel, foe)
	if threshold <= 1 or threshold > _army_power(duel, side): return {}
	var wave := duel.search_copy()
	var steps := []
	for c: Dictionary in wave.army(side):
		if c.power > 0 and wave.can_declare_attack(c.id) and wave.toggle_attack(c.id):
			steps.append({"kind": "attack", "id": c.id})
	var best := {}
	if steps.size() > walls.size() and wave.available_mana(side) >= wave.cost("OVRL"):
		for id: int in wave.attacks:
			if _late(ctx): break
			if _damage_threshold(wave, id) > strongest: continue
			var trial := wave.search_copy()
			var cast := {"kind": "cast", "index": index, "card": "OVRL", "target": id, "grave": -1, "power": 0}
			if apply(trial, cast) and trial.end_phase() and trial.phase == ELDuel.Phase.DEFENCE \
					and trial.heroes[side].health >= duel.heroes[side].health and trial.attacks.size() == steps.size():
				var order := trial.attacks.duplicate()
				order.sort_custom(func(a: int, b: int) -> bool: return trial.creatures[a].power > trial.creatures[b].power)
				var damage := 0
				var safe := true
				for i in order.size():
					if i < walls.size():
						if _damage_threshold(trial, order[i]) <= strongest: safe = false
					else: damage += int(trial.creatures[order[i]].power)
				var gap := int(trial.creatures[order[walls.size() - 1]].power) - int(trial.creatures[order[walls.size()]].power)
				# Even the cheapest change of target must let lethal
				# through. Otherwise a wall can pick off a weak unit.
				var lethal := _damage_threshold(trial, foe)
				if safe and damage > 0 and damage < lethal and damage + gap >= lethal:
					best = {"line": steps + [cast, {"kind": "end_phase"}], "value": side_value(ctx, trial, side) - side_value(ctx, trial, foe)}
			if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
			if not best.is_empty(): break
	if wave.scripts != null and wave.scripts.search_only: wave.scripts.close()
	return best

## A death can unlock a return spell that also damages the opposing hero.
## Leave that choice to the search only if a quiet reply lets us recover
## and replay the creature. The normal guard still checks for a forced win.
static func _can_recover_attacker(hold: ELDuel, reply: ELDuel, id: int) -> bool:
	var side := 1 - reply.attacker
	if not hold.creatures.has(id) or reply.creatures.has(id) or not hold.heroes[side].grave.is_empty(): return false
	var card: String = hold.creatures[id].card
	if reply.heroes[side].grave != [card] or reply.army(side).size() + 1 != hold.army(side).size(): return false
	if not reply.heroes[side].hand.has("JRRG") or incoming(reply) >= reply.heroes[side].health: return false
	var trial := reply.search_copy()
	var ok := trial.end_phase() and trial.phase == ELDuel.Phase.ATTACK and trial.attacker == side
	var index: int = trial.heroes[side].hand.find("JRRG")
	if ok and index >= 0 and trial.heroes[side].grave == [card]:
		var before: int = trial.heroes[1 - side].health
		ok = trial.cast(index, -1) and trial.heroes[1 - side].health < before
		if ok and trial.winner != side:
			var returned: int = trial.heroes[side].hand.size() - 1
			ok = returned >= 0 and trial.heroes[side].hand[returned] == card \
				and trial.cast(returned, -1) and trial.army(side).size() >= hold.army(side).size()
	else:
		ok = false
	if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	return ok

## Passing without attackers skips defence. An attack stopped by a wall
## can give a spare creature time to deal damage and ready again for free.
static func _free_sting(attack: ELDuel, blocks: Array, reply: ELDuel) -> bool:
	var side := attack.attacker
	for c: Dictionary in attack.army(1 - side):
		if not attack.ready(c.id) or not reply.ready(c.id): continue
		var abilities := attack.abilities(c.id)
		if not attack.can_use_ability(c.id, "sting", abilities): continue
		var trial := attack.search_copy()
		var ok := trial.use_ability(c.id, "sting", side)
		for step: Dictionary in blocks:
			if not ok or not apply(trial, step):
				ok = false
				break
		ok = ok and trial.end_phase() and trial.phase == reply.phase and trial.ready(c.id) \
			and trial.heroes[side].health < reply.heroes[side].health \
			and trial.heroes[1 - side] == reply.heroes[1 - side] and trial.creatures == reply.creatures
		if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
		if ok: return true
	return false

## Before spending a removal spell on the lone enemy, play out the attack
## without it. Its blocker may lose the exchange on either hero's turn.
static func _save_removal(ctx: Context, duel: ELDuel, command: Dictionary) -> Dictionary:
	if command.get("kind") != "cast": return {}
	var target := int(command.get("target", -1))
	var foe := 1 - duel.attacker
	if not duel.ready(target) or duel.creatures[target].owner != foe or duel.army(foe).size() != 1: return {}
	var fighter := -1
	for creature: Dictionary in duel.army(duel.attacker):
		var id := int(creature.id)
		if not duel.attacks.has(id) and (creature.power <= 0 or not duel.can_declare_attack(id)): continue
		if fighter >= 0: return {}
		fighter = id
	if fighter < 0: return {}

	var cast := duel.search_copy()
	var removed := apply(cast, command) and not cast.creatures.has(target) and cast.phase == duel.phase
	removed = removed and cast.heroes[foe].health == duel.heroes[foe].health and cast.creatures.has(fighter)
	if cast.scripts != null and cast.scripts.search_only: cast.scripts.close()
	if not removed: return {}
	var trial := duel.search_copy()
	var combat := _removal_exchange(ctx, trial, fighter, target)
	if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	return combat

static func _removal_exchange(ctx: Context, trial: ELDuel, fighter: int, target: int) -> Dictionary:
	var side := trial.attacker
	var foe := 1 - side
	var health := int(trial.heroes[side].health)
	var foe_health := int(trial.heroes[foe].health)
	var line: Array = []
	if not trial.attacks.has(fighter):
		if not trial.toggle_attack(fighter): return {}
		line.append({"kind": "attack", "id": fighter})
	if not trial.end_phase() or trial.phase != ELDuel.Phase.DEFENCE or not trial.block_problem(target, fighter).is_empty(): return {}
	line.append({"kind": "end_phase"})
	# A spell, artifact or ability may change the fight before damage.
	for i in trial.heroes[foe].hand.size():
		if trial.can_cast_from_hand(i): return {}
	for id: int in [foe, target]:
		var abilities := trial.abilities(id)
		for ability: Dictionary in abilities:
			if trial.can_use_ability(id, ability.key, abilities): return {}

	var blocked := trial.search_copy()
	var wins_block := blocked.assign_block(target, fighter) and blocked.end_phase() and blocked.phase != ELDuel.Phase.FINISHED
	wins_block = wins_block and blocked.creatures.has(fighter) and not blocked.creatures.has(target) and blocked.heroes[side].health >= health
	var value := side_value(ctx, blocked, side) - side_value(ctx, blocked, foe) if wins_block else 0.0
	if blocked.scripts != null and blocked.scripts.search_only: blocked.scripts.close()
	if not wins_block: return {}
	# Declining the block must cost the defender health. Keep a line that
	# clears the blocker for lethal damage, even if the attacker would live.
	if not trial.end_phase() or trial.phase != ELDuel.Phase.ATTACK or trial.attacker != foe: return {}
	if trial.heroes[side].health < health or trial.heroes[foe].health >= foe_health or not trial.ready(fighter): return {}
	value = minf(value, side_value(ctx, trial, side) - side_value(ctx, trial, foe))
	# With the defender still alive, the same fighter must be ready to
	# meet its counterattack and survive under the duel's combat rules.
	if not trial.toggle_attack(target) or not trial.end_phase() or trial.phase != ELDuel.Phase.DEFENCE: return {}
	if not trial.assign_block(fighter, target) or not trial.end_phase(): return {}
	if trial.winner == foe or trial.heroes[side].health < health or trial.creatures.has(target) or not trial.creatures.has(fighter): return {}
	return {"line": line, "value": value}

## A budgeted line can stop assigning blockers too early. If its completed
## defence loses this fight under the duel rules, try the whole-army plans.
static func _surviving_defence(ctx: Context, duel: ELDuel, line: Array, check_trade := false) -> Dictionary:
	# A grouped defence following a block toggle may not translate into
	# individual commands. Replanning after that lone toggle can alternate
	# forever between removing and restoring the block that prevents lethal.
	var undo: bool = line.size() == 1 and line[0].get("kind") == "block" and duel.blocks.get(line[0].id) == line[0].target
	# A cut line may contain only the last available blocker. Complete
	# that assignment on the copy, leaving any later actions uncached.
	if check_trade and line.size() == 1 and line[0].kind == "block" and duel.blocks.is_empty() \
			and duel.has_flag(line[0].id, "Lifetap") and duel.army(ctx.ai).all(func(c: Dictionary) -> bool: return c.id == line[0].id or not duel.ready(c.id)):
		line = line + [{"kind": "end_phase"}]
	if not undo and line.back().get("kind") != "end_phase": return {}
	if duel.army(ctx.ai).is_empty(): return {}
	var trial := duel.search_copy()
	for step: Dictionary in line:
		if trial.phase != ELDuel.Phase.DEFENCE or not apply(trial, step): break
	if undo and trial.phase == ELDuel.Phase.DEFENCE: trial.end_phase()
	var lost := trial.phase == ELDuel.Phase.FINISHED and trial.winner == 1 - ctx.ai
	# A cut search or a disproved win can leave a dominated assignment.
	# Resolve the whole fight before caching those blocks.
	var compare := check_trade and not undo and trial.phase == ELDuel.Phase.ATTACK and line.all(func(m: Dictionary) -> bool: return m.kind in ["block", "end_phase"])
	var health := int(trial.heroes[ctx.ai].health)
	var survivors := trial.creatures if compare else {}
	var own := side_value(ctx, trial, ctx.ai) if compare else 0.0
	var foe := side_value(ctx, trial, 1 - ctx.ai) if compare else 0.0
	var deferred := {}
	if not lost and not ctx.restricted and not duel.setup.get("puzzle_goal", {}) \
			and trial.phase == ELDuel.Phase.ATTACK and duel.blocks.is_empty() and not _late(ctx):
		deferred = _omit_redundant_block(ctx, duel, trial, line)
	if deferred.is_empty() and compare and line.size() == 3 and duel.blocks.is_empty() and not _late(ctx):
		deferred = _reverse_double_block(ctx, duel, trial, line)
	if deferred.is_empty() and not lost and not compare and not ctx.restricted and not duel.setup.get("puzzle_goal", {}) \
			and trial.phase == ELDuel.Phase.ATTACK and duel.blocks.is_empty() and not _late(ctx):
		deferred = _defer_wall_sacrifice(ctx, duel, trial, line)
	if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	if not lost and not compare: return deferred
	var best := deferred
	if compare and not _late(ctx) and duel.army(ctx.ai).any(func(c: Dictionary) -> bool: return not survivors.has(c.id)):
		var reinforced := _reinforce_blocks(ctx, duel, line, survivors, health, own, foe)
		if not reinforced.is_empty() and (best.is_empty() or reinforced.value > best.value): best = reinforced
		if best.is_empty() and line.size() == 2 and line[0].kind == "block" and duel.blocks.is_empty() and not _late(ctx):
			best = _keep_lifetap(ctx, duel, line[0], survivors, health)
	if undo:
		trial = duel.search_copy()
		if trial.end_phase() and trial.winner != 1 - ctx.ai:
			best = {"line": [{"kind": "end_phase"}], "value": side_value(ctx, trial, ctx.ai) - side_value(ctx, trial, 1 - ctx.ai)}
		if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
		if not best.is_empty(): return best
	for plan: Array in BLOCK_PLANS:
		if not lost and _late(ctx): break
		trial = duel.search_copy()
		var blocks := Line.new()
		blocks.command = {"plan": plan[0], "replan": ctx.revise and not duel.blocks.is_empty()}
		var saved := _block_plan(ctx, blocks, trial) and trial.end_phase() and trial.winner != 1 - ctx.ai
		if saved:
			var allied := side_value(ctx, trial, ctx.ai)
			var enemy := side_value(ctx, trial, 1 - ctx.ai)
			var value := allied - enemy
			var remaining := int(trial.heroes[ctx.ai].health)
			var safer := compare and remaining >= health and allied >= own and value > own - foe \
				and _better_defence(survivors, trial, ctx.ai, remaining - health)
			if lost or (safer and (best.is_empty() or value > float(best.value))):
				blocks.steps.append({"kind": "end_phase"})
				best = {"line": blocks.steps, "value": value}
		if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
		if lost and not best.is_empty(): break
	return best

## A regenerating attacker can survive a group at the same ether cost
## as a single block. Only omit the last casualty if every other unit
## and both heroes reach the same next turn, apart from our graveyard.
static func _omit_redundant_block(ctx: Context, duel: ELDuel, now: ELDuel, line: Array) -> Dictionary:
	if line.size() < 3 or line.back().kind != "end_phase": return {}
	var last: Dictionary = line[-2]
	if last.kind != "block" or now.creatures.has(last.id) or not now.creatures.has(last.target): return {}
	var steps := line.slice(0, -2)
	if not steps.all(func(m: Dictionary) -> bool: return m.kind == "block" and m.id != last.id) \
			or not steps.any(func(m: Dictionary) -> bool: return m.target == last.target): return {}
	steps.append(line.back())
	var trial := duel.search_copy()
	var result := {}
	var side := ctx.ai
	if steps.all(func(m: Dictionary) -> bool: return apply(trial, m)) \
			and trial.phase == ELDuel.Phase.ATTACK and trial.attacker == side and trial.ready(last.id) \
			and trial.rng_state == now.rng_state and trial.heroes[1 - side] == now.heroes[1 - side] \
			and now.heroes[side].keys().all(func(k): return k == "grave" or trial.heroes[side].get(k) == now.heroes[side][k]) \
			and trial.creatures.size() == now.creatures.size() + 1 \
			and now.creatures.keys().all(func(id): return trial.creatures.get(id) == now.creatures[id]):
		result = {"line": steps, "value": side_value(ctx, trial, side) - side_value(ctx, trial, 1 - side)}
	if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	return result

## The first blocker may take the entire hit. If two similar fighters
## cover the same attacker, try keeping the stronger one for our turn.
static func _reverse_double_block(ctx: Context, duel: ELDuel, now: ELDuel, line: Array) -> Dictionary:
	if line[0].kind != "block" or line[1].kind != "block" or line[0].target != line[1].target: return {}
	var front := int(line[0].id)
	var back := int(line[1].id)
	if now.creatures.has(front) or not now.creatures.has(back) or duel.race(front) != duel.race(back): return {}
	var saved: Dictionary = now.creatures[back]
	if not now.abilities(back).is_empty() or not ELCatalog.creature_aura(now.profile, saved.card).is_empty(): return {}
	var trial := duel.search_copy()
	var result := {}
	if trial.assign_block(back, line[0].target) and trial.assign_block(front, line[0].target) and trial.end_phase() \
			and trial.phase == ELDuel.Phase.ATTACK and trial.attacker == ctx.ai and trial.ready(front) \
			and not trial.creatures.has(back) and trial.creatures.size() == now.creatures.size() \
			and trial.heroes[1 - ctx.ai] == now.heroes[1 - ctx.ai] \
			and now.heroes[ctx.ai].keys().all(func(key): return key == "grave" or trial.heroes[ctx.ai].get(key) == now.heroes[ctx.ai][key]) \
			and now.creatures.keys().all(func(id): return id == back or trial.creatures.get(id) == now.creatures[id]):
		var kept: Dictionary = trial.creatures[front]
		if kept.power > saved.power and kept.toughness >= saved.toughness and kept.flags == saved.flags \
				and trial.can_attack(front) and creature_value(ctx, trial, kept) > creature_value(ctx, now, saved):
			result = {"line": [line[1], line[0], line[2]], "value": side_value(ctx, trial, ctx.ai) - side_value(ctx, trial, 1 - ctx.ai)}
	if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	return result

## A wall can absorb the largest attack before we boost its toughness
## with replenished ether. Check the delayed heal on a copy, then let
## the next turn choose how to spend the ether with the new hand.
static func _defer_wall_sacrifice(ctx: Context, duel: ELDuel, now: ELDuel, line: Array) -> Dictionary:
	var side := ctx.ai
	var wall := -1
	for move: Dictionary in line:
		match move.kind:
			"cast":
				if move.card != "CNBL" or wall >= 0: return {}
				wall = move.target
			"ability":
				if move.key != "hellfire_health": return {}
			"block", "end_phase": pass
			_: return {}
	if wall < 2 or now.creatures.has(wall) or not duel.ready(wall) or duel.creatures[wall].card != "WLIF": return {}
	var best := {}
	for target: int in duel.attacks:
		if _late(ctx): break
		if not _can_block(duel, target, wall): continue
		var later := duel.search_copy()
		var blocks := Line.new()
		if _block_now(blocks, later, wall, target):
			_block_scored(blocks, later, 2, false, true)
			_block_smallest(blocks, later, true)
			if later.end_phase() and later.phase == ELDuel.Phase.ATTACK and later.attacker == side \
					and later.ready(wall) and now.army(side).all(func(c: Dictionary) -> bool: return later.creatures.has(c.id)):
				var index: int = later.heroes[side].hand.find("CNBL")
				var boost := later.available_mana(side) - later.cost("CNBL")
				if index >= 0 and boost > 0 and later.use_ability(wall, "hellfire_health", -1, -1, boost) \
						and later.cast(index, wall) and later.phase == ELDuel.Phase.ATTACK \
						and later.heroes[side].health > now.heroes[side].health \
						and later.heroes[1 - side].health <= now.heroes[1 - side].health \
						and later.army(1 - side).all(func(c: Dictionary) -> bool: return now.creatures.has(c.id)):
					var value := side_value(ctx, later, side) - side_value(ctx, later, 1 - side)
					if value > side_value(ctx, now, side) - side_value(ctx, now, 1 - side) and (best.is_empty() or value > best.value):
						blocks.steps.append({"kind": "end_phase"})
						best = {"line": blocks.steps, "value": value}
		if later.scripts != null and later.scripts.search_only: later.scripts.close()
	return best

## Before sacrificing a Lifetap fighter, check whether its allies can
## recover the damage while leaving it ready for the next defence.
static func _keep_lifetap(ctx: Context, duel: ELDuel, block: Dictionary, survivors: Dictionary, health: int) -> Dictionary:
	var side := ctx.ai
	var id := int(block.id)
	if survivors.has(id) or not survivors.has(block.target) or not duel.has_flag(id, "Lifetap"): return {}
	var reserve := duel.search_copy()
	var result := {}
	if reserve.end_phase() and reserve.phase == ELDuel.Phase.ATTACK and reserve.attacker == side and reserve.ready(id) \
			and reserve.creatures.size() == survivors.size() + 1 and survivors.keys().all(func(k): return reserve.creatures.has(k)):
		var remaining := int(reserve.heroes[side].health)
		var cost := health - remaining
		if cost > 0 and remaining >= _army_power(reserve, 1 - side) and remaining > 2 * cost:
			var value := side_value(ctx, reserve, side) - side_value(ctx, reserve, 1 - side)
			var powers: Array[int] = []
			for unit: Dictionary in reserve.army(side):
				if unit.id != id and unit.power > 0 and reserve.has_flag(unit.id, "Lifetap") \
						and reserve.can_attack(unit.id) and reserve.toggle_attack(unit.id):
					powers.append(unit.power)
			# Allow each ready defender to stop the largest remaining hit.
			# This estimates healing against visible blockers only.
			if not powers.is_empty() and reserve.end_phase() and reserve.phase == ELDuel.Phase.DEFENCE:
				powers.sort()
				for unit: Dictionary in reserve.army(1 - side):
					if powers.is_empty(): break
					if reserve.ready(unit.id): powers.pop_back()
				for power: int in powers: cost -= power
				if cost <= 0: result = {"line": [{"kind": "end_phase"}], "value": value}
	if reserve.scripts != null and reserve.scripts.search_only: reserve.scripts.close()
	return result

## Keep the front blocker when it absorbs the first strike. Rebuilding
## the whole defence can put the supporting creature in front instead.
static func _reinforce_blocks(ctx: Context, duel: ELDuel, line: Array, survivors: Dictionary, health: int, own: float, foe: float) -> Dictionary:
	var side := ctx.ai
	var pending := duel.search_copy()
	for step: Dictionary in line:
		if step.kind == "end_phase": break
		if not apply(pending, step):
			if pending.scripts != null and pending.scripts.search_only: pending.scripts.close()
			return {}
	var best := {}
	var targets := {}
	for id: int in pending.blocks:
		var target := int(pending.blocks[id])
		if not survivors.has(id) and survivors.has(target): targets[target] = true
	var defenders := pending.army(side)
	for target: int in targets:
		for unit: Dictionary in defenders:
			if _late(ctx): break
			var spare := int(unit.id)
			if not _free(pending, unit) or not _can_block(pending, target, spare): continue
			var trial := pending.search_copy()
			if trial.assign_block(spare, target) and trial.end_phase() and trial.phase == ELDuel.Phase.ATTACK \
					and trial.attacker == side and trial.ready(spare):
				var gain := int(trial.heroes[side].health) - health
				if gain >= 0 and _better_defence(survivors, trial, side, gain):
					var allied := side_value(ctx, trial, side)
					var value := allied - side_value(ctx, trial, 1 - side)
					if allied >= own and value > own - foe and (best.is_empty() or value > best.value):
						var steps := line.slice(0, -1)
						steps.append({"kind": "block", "id": spare, "target": target})
						steps.append({"kind": "end_phase"})
						best = {"line": steps, "value": value}
			if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	if pending.scripts != null and pending.scripts.search_only: pending.scripts.close()
	return best

## Keep every surviving ally. To spare an enemy it must rest through
## our counterattack, and we must save more health now than its next
## unblocked attack would cost. At equal health require a strict gain
## in survivors without sparing any additional enemy.
static func _better_defence(survivors: Dictionary, trial: ELDuel, side: int, gain: int) -> bool:
	var better := false
	for c: Dictionary in survivors.values():
		if trial.creatures.has(c.id): continue
		if c.owner == side: return false
		better = true
	for c: Dictionary in trial.creatures.values():
		if survivors.has(c.id): continue
		if c.owner == side:
			better = true
		else:
			if trial.ready(c.id): return false
			gain -= maxi(0, c.power)
			if gain <= 0: return false
	return better or gain > 0

## Measuring aid: for a caller that asks for a trace, the commands the engine
## weighs at the root with their worth, the chosen one first. The engine
## gives only its choice, so they are weighed again once it is made.
static func _engine_trace(ctx: Context, duel: ELDuel, stats: Dictionary, command: Dictionary, value: float) -> void:
	if not ctx.tracing: return
	var chosen := {"command": command, "plan": command, "prior": 1.0, "value": value, "positions": 0}
	var trace: Array = [chosen]
	for item: Dictionary in ELCombatBrain.weigh(ctx, duel, smart_engine_phases, ctx.budget, smart_engine_steps):
		if item.command.is_empty(): continue
		if item.command == command:
			# The single declaration and a whole attack can start with the
			# same creature. Show the best continuation for that first step.
			if not chosen.has("line") or float(item.value) > float(chosen.value):
				chosen.value = float(item.value)
				chosen.line = item.line
			continue
		trace.append({"command": item.command, "plan": item.command, "line": item.line, "prior": 1.0, "value": float(item.value), "positions": 0})
	stats.trace = trace
	stats.offered = trace.size()
	stats.untried = []

## The engine's command when it is a spell the original's reckoning would not
## cast (`smart_engine_likely`): a command that reckoning allows, if the engine
## weighs it within `smart_engine_likely_tie` of its own; otherwise its own.
## The original's reckoning only orders the commands, it vetoes none: a
## decided or proven choice stands, every worth compared is read whole the
## way the choice reads it, and the command put in its place must pass the
## guard the engine holds its own choice to (`_holds`).
static func _likely(ctx: Context, duel: ELDuel, found: Dictionary, stats: Dictionary) -> Dictionary:
	stats.unlikely = int(stats.get("unlikely", 0)) + 1
	# _right_side must replace this spell anyway. Spending the remaining
	# search here leaves it no budget to find a productive alternative.
	if _wrong_side(ctx, duel, found.command): return found
	if bool(found.get("terminal", false)) or String(found.get("status", "")) == "proven": return found
	var budget := _share(ctx, ctx.budget)
	if _late(ctx) or budget < 2000: return found
	var own := -1e18
	var better := {}
	for item: Dictionary in ELCombatBrain.weigh(ctx, duel, smart_engine_phases, budget, smart_engine_steps, smart_engine_width):
		if item.command.is_empty() or not bool(item.get("complete", true)): continue
		if item.command == found.command:
			own = maxf(own, float(item.value))
			continue
		if _unlikely(ctx, duel, item.command): continue
		if better.is_empty() or float(item.value) > float(better.value): better = item
	ctx.used += budget if ctx.budget > 0 else 0
	if better.is_empty() or own <= -1e17 or float(better.value) < own - smart_engine_likely_tie: return found
	if not _holds(ctx, duel, better.command, better.line):
		stats.likely_refused = int(stats.get("likely_refused", 0)) + 1
		return found
	stats.likely = int(stats.get("likely", 0)) + 1
	return {"command": better.command, "line": better.line, "value": better.value, "positions": found.get("positions", 0), "status": "heuristic"}

## A winning line can feed a whole group to one attacker. Try just
## the weakest ready blocker and prove the counterattack again from
## the actual next turn, including its draw and replenished ether.
static func _spare_proven_blockers(ctx: Context, duel: ELDuel, line: Array, turns: int) -> Array:
	if ctx.restricted or not duel.blocks.is_empty() or duel.setup.get("puzzle_goal", {}) \
			or line.size() < 3 or line.back().kind != "end_phase" or _late(ctx): return []
	var single := {}
	var target := -1
	var count := 0
	for move: Dictionary in line.slice(0, -1):
		if move.kind == "ability" and move.key == "wake": continue
		if move.kind != "block" or (target >= 0 and move.target != target): return []
		target = move.target
		count += 1
		if _can_block(duel, target, move.id) and (single.is_empty() or duel.creatures[move.id].power < duel.creatures[single.id].power):
			single = move
	if single.is_empty() or count < 2: return []
	var original := duel.search_copy()
	var trial := duel.search_copy()
	var result := []
	if line.all(func(step: Dictionary) -> bool: return apply(original, step)) \
			and original.phase == ELDuel.Phase.ATTACK and original.creatures.has(target) \
			and apply(trial, single) and trial.end_phase() and trial.phase == ELDuel.Phase.ATTACK \
			and trial.attacker == ctx.ai and trial.heroes[ctx.ai].health >= original.heroes[ctx.ai].health \
			and trial.heroes[1 - ctx.ai].health <= original.heroes[1 - ctx.ai].health \
			and _better_defence(original.creatures, trial, ctx.ai, 0) \
			and trial.army(ctx.ai).size() > original.army(ctx.ai).size():
		var budget := _share(ctx, mini(ctx.budget, 100000))
		if budget > 0 and not _late(ctx):
			var reply := ELCombatBrain.choose(ctx, trial, smart_engine_phases, budget, smart_engine_steps, smart_engine_width)
			ctx.used += int(reply.get("positions", 0))
			var win := int(reply.get("proven", 0))
			if win > 0 and win <= turns and not reply.has("error") and not _late(ctx):
				result = [single, {"kind": "end_phase"}]
	for copy: ELDuel in [original, trial]:
		if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
	return result

## Whether ending the attack phase now still wins within `turns` of the
## hero's own turns (the proof after it counts from the other hero's move).
static func _quiet_win(ctx: Context, duel: ELDuel, turns: int) -> bool:
	if turns < 2 or duel.phase != ELDuel.Phase.ATTACK: return false
	var copy := duel.search_copy(_averages(duel))
	if not copy.end_phase() or copy.phase == ELDuel.Phase.FINISHED: return copy.phase == ELDuel.Phase.FINISHED and copy.winner == ctx.ai
	var quiet := ELCombatBrain.prove(ctx, copy, turns - 1, _share(ctx, ctx.budget))
	if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
	return String(quiet.get("status", "")) == "proven" and int(quiet.get("turns", 0)) <= turns - 1

## The kill a puzzle's defender has within its own turn (`smart_puzzle_kill`):
## the engine's choice on the duel with the objective left out, where only
## the other hero's death wins. Empty when the hero to move defends no puzzle,
## it is not that hero's own attack phase, or no kill within the turn is
## proved. A phase found to hold none is not read again: the commands of the
## hero to move only narrow what it can do.
static func _puzzle_kill(ctx: Context, duel: ELDuel, real: ELDuel, asked: Dictionary) -> Dictionary:
	var goal: Variant = duel.setup.get("puzzle_goal")
	if goal is not Dictionary or (goal as Dictionary).is_empty(): return {}
	if int((goal as Dictionary).get("side", 0)) == ctx.ai or duel.attacker != ctx.ai or duel.phase != ELDuel.Phase.ATTACK: return {}
	var key := hash([_proof_key(ctx, real, asked), "kill"])
	_plans_lock.lock()
	var settled := _proofs.has(key)
	_plans_lock.unlock()
	if settled: return {}
	var plain := duel.search_copy(ctx.second)
	plain.setup = plain.setup.duplicate(true)
	plain.setup.erase("puzzle_goal")
	if ctx.w.is_empty(): ctx.w = chosen_weights(ctx.second)
	var budget := _share(ctx, maxi(2000, ctx.budget * smart_engine_prove_share / 100))
	var proof := ELCombatBrain.prove(ctx, plain, 1, budget)
	ctx.used += int(proof.get("positions", 0))
	var found := {}
	if String(proof.get("status", "")) == "proven" and int(proof.get("turns", 0)) == 1:
		found = ELCombatBrain.choose(ctx, plain, smart_engine_phases, budget, smart_engine_steps, smart_engine_width)
		ctx.used += int(found.get("positions", 0))
		if found.has("error") or int(found.get("proven", 0)) != 1 or found.get("command", {}).is_empty(): found = {}
	if plain.scripts != null and plain.scripts.search_only: plain.scripts.close()
	if found.is_empty():
		_plans_lock.lock()
		if _proofs.size() > 256: _proofs.clear()
		_proofs[key] = {"from": 0, "cut": false}
		_plans_lock.unlock()
	return found

## The worth below which the engine reads its hero as beaten.
const LOST_VALUE := 99000.0

## Whether the hero `side` is the one defending a puzzle (the computer
## player of a puzzle's other side).
static func defends_puzzle(duel: ELDuel, side: int) -> bool:
	var goal: Variant = duel.setup.get("puzzle_goal")
	return goal is Dictionary and not (goal as Dictionary).is_empty() and int((goal as Dictionary).get("side", 0)) != side

## Ending the phase in place of the engine's attack, when the engine weighs
## it as lost no sooner; empty when it does not.
## Not for the hero defending a puzzle: its creatures are worth nothing once
## the puzzle is decided, and a puzzle it reads as lost is lost only to the
## solver's best answer, which its attack is there to make the player find.
static func _hold_when_lost(ctx: Context, duel: ELDuel, found: Dictionary) -> Dictionary:
	if duel.phase != ELDuel.Phase.ATTACK: return {}
	if defends_puzzle(duel, ctx.ai): return {}
	# A terminal loss may leave no budget for weighing alternatives.
	# Keep a lone attacker if a free capture is the only result and
	# passing survives the guard. If the guard found no escape, distinguish
	# losing immediately from a position the short proof cannot settle.
	var line: Array = found.get("line", [])
	# The engine can also queue a losing attack behind a summon. Keep
	# the opening actions when the lone attacker would be taken for free
	# and the resulting board passes the opponent's win check.
	if found.command.kind != "attack":
		if found.get("guarded", 0) != 15 or ctx.restricted or _late(ctx) or duel.setup.get("puzzle_goal", {}): return {}
		if line.size() < 3 or line[-2].kind != "attack" or line.back().kind != "end_phase" \
				or not line.slice(0, -2).all(func(m: Dictionary) -> bool: return m.kind in ["cast", "ability"]): return {}
		var reserve := _check_attack_exchange(ctx, duel, line)
		if reserve.is_empty() or _late(ctx) or not _holds(ctx, duel, found.command, reserve.line): return {}
		var retained := found.duplicate()
		retained.line = reserve.line
		return retained
	if line.size() == 2 and not _late(ctx) and not ctx.restricted and not duel.setup.get("puzzle_goal", {}) \
			and not _check_attack_exchange(ctx, duel, line).is_empty():
		var pass_step := {"kind": "end_phase"}
		var doomed: bool = found.get("guarded", 0) == 15
		var keep := _foe_win_proven(ctx, duel, 1, 1000) if doomed else _holds(ctx, duel, pass_step)
		if doomed and not keep and not _late(ctx):
			# The attack can give the defender a free capture and a forced
			# win before we act again. Compare both lines at equal depth.
			var attack := duel.search_copy()
			var lethal := apply(attack, line[0]) and attack.end_phase() and _foe_win_proven(ctx, attack, 1, 10000)
			if attack.scripts != null and attack.scripts.search_only: attack.scripts.close()
			if lethal and not _late(ctx):
				var hold := duel.search_copy()
				keep = hold.end_phase() and hold.phase == ELDuel.Phase.ATTACK and hold.attacker != ctx.ai \
					and not _foe_win_proven(ctx, hold, 1, 10000) and not _late(ctx)
				if hold.scripts != null and hold.scripts.search_only: hold.scripts.close()
		if keep:
			return {"command": pass_step, "value": found.value, "positions": found.positions, "status": "heuristic"}
	for item: Dictionary in ELCombatBrain.weigh(ctx, duel, smart_engine_phases, _share(ctx, ctx.budget), smart_engine_steps, smart_engine_width):
		if String(item.command.get("kind", "")) != "end_phase" or not bool(item.get("complete", true)): continue
		if float(item.value) >= float(found.value): return {"command": item.command, "value": item.value, "positions": found.get("positions", 0), "status": "heuristic"}
	return {}

## Enchantments that pay their caster whichever creature carries them.
const ANY_SIDE_HOSTS := ["MNBR", "MNST"]

## Whether `command` casts a spell meant for one side's creatures on a
## creature of the other side (SPELL_SIDES); heroes are judged by the
## spells' own priorities.
static func _wrong_side(ctx: Context, duel: ELDuel, command: Dictionary) -> bool:
	if String(command.get("kind", "")) != "cast": return false
	var card := String(command.get("card", ""))
	var target := int(command.get("target", -1))
	if target < 2 or card in ANY_SIDE_HOSTS or not duel.creatures.has(target): return false
	var flags := int(SPELL_SIDES[ctx.edition].get(card, 0)) & 3
	return flags != 0 and not _sides_ok(duel, ctx.ai, flags, target, -1, ctx.second)

## Whether a command is a Transformation that trades most of its hero's health
## for one creature. The caster's health becomes that creature's, and the
## engine's reading, a few turns deep, does not see what a hero of five
## health has coming: played out to the end, such casts lost more duels than
## they won, while those that left eleven won more.
static func _ruinous(ctx: Context, duel: ELDuel, command: Dictionary) -> bool:
	if String(command.get("kind", "")) != "cast" or String(command.get("card", "")) != "PLMR": return false
	var target := int(command.get("target", -1))
	if not duel.creatures.has(target): return false
	var left := int(duel.creatures[target].toughness) + (maxi(0, int(duel.creatures[target].power)) if duel.second_rules("PLMR") else 0)
	var health := int(duel.heroes[ctx.ai].health)
	return left <= RUINED_HEALTH and health - left > RUINED_HEALTH

const RUINED_HEALTH := 7

## The first moves of the search that are such a trade (`_ruinous`), unless
## one wins the duel or every other loses it.
static func _ruinous_lines(ctx: Context, duel: ELDuel) -> Array[Line]:
	var out: Array[Line] = []
	var settled := 50000.0 if ctx.second else 5000.0
	var open := false
	for line: Line in ctx.registered:
		var first := line
		while first.parent != null and first.parent.parent != null: first = first.parent
		if not _ruinous(ctx, duel, first.command) and not first.steps.any(func(step: Dictionary) -> bool: return _ruinous(ctx, duel, step)):
			if line.value > -settled: open = true
			continue
		if line.value >= settled: return []
		if not out.has(first): out.append(first)
	if not open: out.clear()
	return out

## The best command the engine weighs that keeps to the spells' sides and
## the original's reckoning; with none, the phase ends.
static func _right_side(ctx: Context, duel: ELDuel, found: Dictionary, stats: Dictionary) -> Dictionary:
	stats.wrong_side = int(stats.get("wrong_side", 0)) + 1
	var better := {}
	for item: Dictionary in ELCombatBrain.weigh(ctx, duel, smart_engine_phases, _share(ctx, ctx.budget), smart_engine_steps, smart_engine_width):
		if item.command.is_empty() or not bool(item.get("complete", true)): continue
		if _wrong_side(ctx, duel, item.command) or _unlikely(ctx, duel, item.command) or (smart_ruinous and _ruinous(ctx, duel, item.command)): continue
		if better.is_empty() or float(item.value) > float(better.value): better = item
	ctx.used += _share(ctx, ctx.budget) if ctx.budget > 0 else 0
	var command: Dictionary = better.command if not better.is_empty() else {"kind": "end_phase"}
	return {"command": command, "line": better.get("line", []), "value": better.get("value", found.get("value", 0.0)), "positions": found.get("positions", 0), "status": "heuristic"}

## A cached pass can expose a forced loss on the opponent's next turn. Keep
## the pass unless the opponent's proof succeeds against it and no longer
## succeeds when a creature joins the defence.
static func _summon_before_loss(ctx: Context, duel: ELDuel, pass_step: Dictionary) -> Dictionary:
	var hand: Array = duel.heroes[ctx.ai].hand
	var summons := {}
	for slot in hand.size():
		var card := String(hand[slot])
		if not summons.has(card) and ELCatalog.rule(duel.profile, card).get("effect") == "summon" and duel.can_cast_from_hand(slot):
			summons[card] = {"kind": "cast", "index": slot, "card": card, "target": -1, "grave": -1, "power": 0}
	if summons.is_empty() or _late(ctx): return {}
	ctx.w = chosen_weights(ctx.second)
	ctx.budget = maxi(1, ctx.budget / 8) if ctx.budget > 0 else 1000000
	if ctx.budget < 1000: return {}
	if _holds(ctx, duel, pass_step, [], 1, true): return {}
	for cast: Dictionary in summons.values():
		if _late(ctx) or ctx.budget - ctx.used < 1000: break
		if _holds(ctx, duel, cast, [cast, pass_step], 1, true): return cast
	return {}

## Whether `command` passes the engine's guard, as the engine's own choice
## must: once it is played, the other hero is not proved to win within
## `smart_engine_guard` of its turns whatever this one does (a proof reads
## every command of both).
static func _holds(ctx: Context, duel: ELDuel, command: Dictionary, line: Array = [], turns := -1, accept_draw := false) -> bool:
	var copy := duel.search_copy(_averages(duel))
	var ok := apply(copy, command)
	for i in range(1, line.size()):
		if not ok: break
		ok = apply(copy, line[i])
	if ok and copy.phase == ELDuel.Phase.FINISHED: ok = copy.winner == ctx.ai or (accept_draw and copy.winner < 0)
	elif ok and smart_engine_guard > 0:
		var budget := _share(ctx, maxi(2000, ctx.budget * maxi(1, smart_engine_guard_share) / 100))
		var reach := smart_engine_guard if turns < 0 else mini(turns, smart_engine_guard)
		ok = not _foe_win_proven(ctx, copy, reach, maxi(1000, budget))
	if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
	return ok

static func _foe_context(ctx: Context) -> Context:
	var foe := Context.new()
	foe.ai = 1 - ctx.ai
	foe.edition = ctx.edition
	foe.second = ctx.second
	foe.w = ctx.w
	foe.remember = ctx.remember
	foe.foe_health = ctx.foe_health
	foe.income = ctx.income
	foe.restricted = false
	foe.revise = false
	# The other hero's reply is read with what this hero knows.
	foe.viewer = ctx.viewer if ctx.viewer >= 0 else ctx.ai
	foe.deadline_usec = ctx.deadline_usec
	foe.cancel = ctx.cancel
	return foe

static func _foe_win_proven(ctx: Context, board: ELDuel, reach: int, budget: int) -> bool:
	var foe := _foe_context(ctx)
	var proof := ELCombatBrain.prove(foe, board, reach, budget)
	ctx.used += int(proof.get("positions", 0))
	return proof.get("status", "") == "proven"

## Remake option (`smart_second`): the compiled engine's opinion of the first
## moves the search likes best. The search reads few positions with the
## duel's own rules and the original's judgement of what is worth trying; the
## engine reads tens of thousands, knowing both hands and the cards both
## heroes will draw. Each of the search's leading moves is played on a copy
## and the engine reads on from there; its worth, weighted, is added to the
## search's own, and the move that leads on both counts is the one played.
static func _second_opinion(ctx: Context, duel: ELDuel, best: Line, rejected: Array[Line]) -> Line:
	var leading := {}
	for line: Line in ctx.registered:
		var first := line
		while first.parent != null and first.parent.parent != null: first = first.parent
		if rejected.has(first): continue
		if not leading.has(first) or line.value > float(leading[first]): leading[first] = line.value
	if leading.size() < 2 or not leading.has(best): return best
	var top := float(leading[best])
	var firsts: Array = leading.keys().filter(func(first: Line) -> bool: return top - float(leading[first]) <= smart_second_within)
	if firsts.size() < 2: return best
	firsts.sort_custom(func(a: Line, b: Line) -> bool: return float(leading[a]) > float(leading[b]))
	firsts = firsts.slice(0, smart_second_moves)
	var chosen := best
	var chosen_score := -1e18
	var share := maxi(2000, ctx.budget / firsts.size())
	for first: Line in firsts:
		if _late(ctx): return best
		var copy := duel.search_copy(_averages(duel))
		var steps: Array = first.steps if not first.steps.is_empty() else [first.sent if not first.sent.is_empty() else first.command]
		var played := true
		for step: Dictionary in steps:
			if not apply(copy, step):
				played = false
				break
		var opinion := 0.0
		var known := false
		if played:
			if copy.phase == ELDuel.Phase.FINISHED:
				opinion = 1e4 if copy.winner == ctx.ai else -1e4
				known = true
			else:
				var revise := ctx.revise
				ctx.revise = false
				var after := ELCombatBrain.choose(ctx, copy, smart_engine_phases, maxi(2000, _share(ctx, share)), smart_engine_steps, smart_engine_width)
				ctx.revise = revise
				ctx.used += int(after.get("positions", 0))
				if not after.is_empty():
					opinion = float(after.value)
					known = true
		if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
		# Without the engine's word on every one of them the search stands.
		if not known: return best
		var score := float(leading[first]) + smart_second * opinion
		if score > chosen_score:
			chosen_score = score
			chosen = first
	return chosen

## Remake option (`smart_margin`): a first move that spends the last use of a
## spell that summons no creature.
static func _minor(duel: ELDuel, side: int, line: Line) -> bool:
	if String(line.command.get("kind", "")) != "cast": return false
	if duel.profile.table("CombatCreatures").has(String(line.command.card)): return false
	var hero: Dictionary = duel.heroes[side]
	var index := int(line.command.get("index", -1))
	if index < 0 or index >= hero.hand_slots.size(): return false
	var slot := int(hero.hand_slots[index])
	# An unlimited slot (-1 uses, first-game runes) is never the last.
	return slot >= 0 and slot < hero.spell_uses.size() and int(hero.spell_uses[slot]) == 1

## Whether a spell is one the original's own reckoning of spells and their
## targets rules out here. Only spells are judged: its reckoning of attacks
## and blocks belongs to its one-turn look, which the engine replaces.
static func _unlikely(ctx: Context, duel: ELDuel, command: Dictionary) -> bool:
	if String(command.get("kind", "")) != "cast": return false
	var card := String(command.get("card", ""))
	if card.is_empty(): return false
	return _spell_prior(ctx, duel, ctx.ai, card, int(command.get("target", -1)), int(command.get("grave", -1)), int(command.get("power", 0))) < THRESHOLD

## Remake option (`smart_idle`): the command the engine's line goes on to
## when the ether spell at its head pays for nothing in it - every card and
## attack that follows in the turn was within the ether the hero held before
## the spell. Read to different depths, a line with the spell and one without
## come out a hair apart either way, and the engine then burns the card for
## nothing. Empty when the spell is needed, when the line is not known to the
## end of the phase, or when ether left over has a use: an army that can
## regenerate spends it through the other hero's turn, and the price of an
## ability is not known here.
static func _unneeded(duel: ELDuel, found: Dictionary, restricted: bool) -> Dictionary:
	var command: Dictionary = found.get("command", {})
	if String(command.get("kind", "")) != "cast": return {}
	var mana_card := String(command.get("card", ""))
	var mana_rule := ELCatalog.rule(duel.profile, mana_card)
	if mana_rule.get("effect", "") != "mana": return {}
	var side := duel.active_side()
	for c: Dictionary in duel.army(side):
		if duel.regeneration_cost(c.id) > 0: return {}
	var raw: PackedInt32Array = found.get("raw", PackedInt32Array())
	var count := int(raw[8]) if raw.size() > 8 else 0
	var hand: Array = duel.heroes[side].hand
	var left := duel.available_mana(side)
	var tax := duel.global_enchantment_count("LSDS")
	var ids: Array = duel.creatures.keys()
	var next := {}
	var spent := {}
	for i in range(1, count):
		var at := 9 + i * 4
		if at + 3 >= raw.size(): return {}
		var kind := int(raw[at])
		var price := 0
		if kind == 0:
			# Ether also pays for defence before the hero's next refresh.
			# Keep the engine's play when it makes a held response affordable.
			if duel.phase == ELDuel.Phase.ATTACK:
				var funded := left + int(mana_rule.amount) - duel.cost(mana_card)
				for slot in hand.size():
					if spent.has(slot) or not duel.phase_allows(hand[slot], ELDuel.Phase.DEFENCE): continue
					if restricted and int(duel.heroes[side].hand_slots[slot]) >= 0: continue
					var cost := duel.cost(hand[slot])
					if left < cost and cost <= funded: return {}
			if next.is_empty(): next = {"kind": "end_phase"}
			return {"command": next, "line": [next], "value": found.get("value", 0.0), "positions": found.get("positions", 0), "raw": raw}
		elif kind == 1: price = tax
		elif kind == 5:
			var mask := (int(raw[at + 1]) & 0xffff) | (int(raw[at + 2]) << 16)
			for k in ids.size():
				if mask & (1 << k) and not duel.attacks.has(int(ids[k])): price += tax
		elif kind == 3:
			var slot := int(raw[at + 1])
			if slot < 0 or slot >= mini(hand.size(), ELCombatBrain.HAND): return {}
			spent[slot] = true
			var rule := ELCatalog.rule(duel.profile, String(hand[slot]))
			# A second ether spell changes what the rest can cost.
			if String(rule.get("effect", "")) == "mana": return {}
			price = duel.cost(String(hand[slot])) + (int(raw[at + 3]) if rule.get("x_source", "") != "health" else 0)
		else: return {}
		if price > left: return {}
		left -= price
		if next.is_empty():
			# Only a command that can be handed over as it stands.
			if kind == 5: return {}
			next = ELCombatBrain._command_of(duel, ids, kind, int(raw[at + 1]), int(raw[at + 2]), int(raw[at + 3]))
			if String(next.get("kind", "end_phase")) == "end_phase": return {}
	return {}

## The commands of `line`, the turn of the hero to move, without the spells
## and abilities it is no worse off without. Each is left out in turn and the
## rest played by the duel's own rules: when all of it is still legal and the
## hero stands at least as well in everything (`_no_worse`), the command only
## cost it something. Nothing is judged here of what a card is worth, so a
## command that gave up one thing for another stays. A line that breaks off
## before the end of the phase keeps its only command, unless the duel is
## `lost` whatever is done; one that `goes_on` in the reading past what the
## game can follow keeps the last it was told. Chance is not looked into: a
## command that rolls or draws stays.
static func _needful(ctx: Context, duel: ELDuel, line: Array, goes_on := false, lost := false) -> Array:
	if line.is_empty() or duel is ELAllodsDuel or duel.setup.get("puzzle_goal", {}): return line
	if not line.any(func(step: Dictionary) -> bool: return String(step.get("kind", "")) in ["cast", "ability"]): return line
	var closed: bool = line.back().kind == "end_phase"
	var steps: Array = line.slice(0, -1) if closed else line.duplicate()
	var used: Array[Vector3i] = []
	var whole := _play_out(duel, steps, used)
	if whole == null: return line
	var i := steps.size() - 1
	while i >= 0:
		var kind := String(steps[i].kind)
		# What the last command is for may lie in the part not told here.
		if kind in ["cast", "ability"] and used[i].z == 0 and not (goes_on and i == steps.size() - 1):
			var rest := _left_out(steps, i)
			if closed or lost or not rest.is_empty():
				var spent: Array[Vector3i] = []
				var trial := _play_out(duel, rest, spent, i, used[i])
				# The last command the reading had room for is judged as if the
				# phase ended with it: if ether it gave has a use after all, the
				# hero thinks again from there.
				if trial != null and _no_worse(trial, whole, ctx.ai, closed or (not goes_on and i == steps.size() - 1)):
					steps = rest
					used = spent
					var kept := whole
					whole = trial
					trial = kept
				_let_go(trial)
		i -= 1
	_let_go(whole)
	if closed or steps.is_empty(): steps.append({"kind": "end_phase"})
	return steps if steps.size() < line.size() or steps[0] != line[0] else line

## `line`, the turn that opens a win proved within `turns` of the hero's own,
## without the spells and abilities that leave it worse off than it would be
## (a creature of its own called back to the hand, health paid), when the win
## is proved without them as soon.
static func _proven_without(ctx: Context, duel: ELDuel, line: Array, turns: int) -> Array:
	var attacking := duel.phase == ELDuel.Phase.ATTACK
	if line.size() < 2 or line.back().kind != "end_phase" or (attacking and turns < 2) or duel is ELAllodsDuel or duel.setup.get("puzzle_goal", {}): return line
	var steps: Array = line.slice(0, -1)
	var used: Array[Vector3i] = []
	var whole := _play_out(duel, steps, used)
	if whole == null: return line
	var i := steps.size() - 1
	while i >= 0:
		if String(steps[i].kind) in ["cast", "ability"] and used[i].z == 0:
			var rest := _left_out(steps, i)
			var spent: Array[Vector3i] = []
			var trial := _play_out(duel, rest, spent, i, used[i])
			if trial != null and _standing(ctx, trial) > _standing(ctx, whole) + 0.1:
				steps = rest
				used = spent
				var kept := whole
				whole = trial
				trial = kept
			_let_go(trial)
		i -= 1
	var holds := false
	if steps.size() < line.size() - 1 and not _late(ctx):
		var goal := turns - 1 if attacking else turns
		var next := whole.search_copy(_averages(duel))
		if next.end_phase():
			if next.phase == ELDuel.Phase.FINISHED: holds = next.winner == ctx.ai
			else:
				var proof := ELCombatBrain.prove(ctx, next, goal, _share(ctx, maxi(2000, ctx.budget / 10)))
				ctx.used += int(proof.get("positions", 0))
				holds = String(proof.get("status", "")) == "proven" and int(proof.get("turns", 0)) <= goal
		_let_go(next)
	_let_go(whole)
	if not holds: return line
	steps.append({"kind": "end_phase"})
	return steps

## How much better the hero deciding stands than the other.
static func _standing(ctx: Context, duel: ELDuel) -> float:
	return side_value(ctx, duel, ctx.ai) - side_value(ctx, duel, 1 - ctx.ai)

## `steps` without the one at `i`. A card not played stays in the hand, below
## those that came after it.
static func _left_out(steps: Array, i: int) -> Array:
	var rest: Array = steps.duplicate(true)
	rest.remove_at(i)
	if String(steps[i].kind) == "cast":
		for k in range(i, rest.size()):
			if String(rest[k].kind) == "cast" and int(rest[k].index) >= int(steps[i].index): rest[k].index = int(rest[k].index) + 1
	return rest

## Whether the reading's own line holds more than `line`, which stops short of
## the end of the phase.
static func _goes_on(found: Dictionary, line: Array) -> bool:
	var raw: PackedInt32Array = found.get("raw", PackedInt32Array())
	return line.back().kind != "end_phase" and (raw.size() < 9 or int(raw[8]) > line.size())

## `steps` played from `duel` by its own rules, or null when one is refused or
## ends the duel. `used` is filled with what each took: creature numbers,
## enchantment numbers, and whether it drew on chance (1). The numbers `gap`
## are passed over before step `at`, so that what comes after a command left
## out is numbered as it was with it.
static func _play_out(duel: ELDuel, steps: Array, used: Array[Vector3i], at := -1, gap := Vector3i.ZERO) -> ELDuel:
	var copy := duel.search_copy()
	for i in steps.size() + 1:
		if i == at:
			copy.next_id += gap.x
			copy.next_enchantment += gap.y
		if i == steps.size(): break
		var ids := copy.next_id
		var enchantments := copy.next_enchantment
		var chance := copy.rng_state
		if not apply(copy, steps[i]) or copy.phase != duel.phase:
			_let_go(copy)
			return null
		used.append(Vector3i(copy.next_id - ids, copy.next_enchantment - enchantments, 0 if copy.rng_state == chance else 1))
	return copy

## Ends the script layer of a copy no longer read.
static func _let_go(copy: ELDuel) -> void:
	if copy != null and copy.scripts != null and copy.scripts.search_only: copy.scripts.close()

## Whether `side` stands at least as well in `a` as in `b`, two ends of the
## same phase of its own: nothing it has is less, nothing the other hero has
## is more, and all that has no plain better or worse is the same.
## `closed`: the phase ends here.
static func _no_worse(a: ELDuel, b: ELDuel, side: int, closed: bool) -> bool:
	if a.attacks != b.attacks or a.blocks != b.blocks or a.creatures.size() < b.creatures.size(): return false
	for who in 2:
		# `more` the one that should have more of everything.
		var more: Dictionary = (a if who == side else b).heroes[who]
		var less: Dictionary = (b if who == side else a).heroes[who]
		for key: String in more:
			if key in ["hand", "hand_slots", "hand_view", "hand_ids", "mana", "grave", "spell_uses", "health", "channels"]: continue
			if hash(more[key]) != hash(less.get(key)): return false
		if int(more.health) < int(less.health) or int(more.channels) < int(less.channels): return false
		if who != side and int(more.mana) < int(less.mana): return false
		var spare: Array = more.hand.duplicate()
		for card: String in less.hand:
			if not spare.has(card): return false
			spare.erase(card)
		# A hand over the limit loses a card at the end of the turn anyway.
		if who == side and not spare.is_empty() and more.hand.size() > 5 and not less.hand.is_empty(): return false
		if who != side and not spare.is_empty(): return false
		for slot in more.spell_uses.size():
			if int(more.spell_uses[slot]) < int(less.spell_uses[slot]): return false
		if hash(more.grave) != hash(less.grave):
			if who != side: return false
			var buried: Array = less.grave.duplicate()
			for card: String in more.grave: buried.erase(card)
			var creature: bool = buried.any(func(card: String) -> bool: return a.profile.table("CombatCreatures").has(card))
			if _wants_graves(a, side, creature) or _wants_graves(a, 1 - side, creature): return false
	for id: int in a.creatures:
		var c: Dictionary = a.creatures[id]
		if not b.creatures.has(id):
			if c.owner != side or _burden(a, c): return false
			continue
		var e: Dictionary = b.creatures[id]
		var good: Dictionary = c if c.owner == side else e
		var bad: Dictionary = e if c.owner == side else c
		for key: String in good:
			if key in ["damage", "resting", "ability_used", "power", "toughness"]: continue
			if hash(good[key]) != hash(bad.get(key)): return false
		if int(good.power) < int(bad.power) or int(good.toughness) - int(good.damage) < int(bad.toughness) - int(bad.damage) or int(good.toughness) < int(bad.toughness): return false
		if good.resting and not bad.resting: return false
		if c.owner == side:
			var had: Dictionary = good.get("ability_used", {})
			for key: String in had:
				if had[key] and not bad.get("ability_used", {}).get(key, false): return false
	for id: int in b.creatures:
		if not a.creatures.has(id): return false
	var left := int(a.heroes[side].mana)
	var other := int(b.heroes[side].mana)
	if left > other: return not _ether_hurts(a, side)
	return left == other or not _ether_serves(a, side, left, closed)

## Whether a creature may cost its own hero more than it is worth: one that
## drains it, that must attack, that wears an enchantment of the other hero's
## which does more than change its strength, or any at all while creatures
## are paid for.
static func _burden(duel: ELDuel, c: Dictionary) -> bool:
	return ELCatalog.PARASITES.has(c.card) or duel.has_flag(c.id, "Berserk") or duel.global_enchantment_count("SPTR") > 0 \
		or c.enchantments.any(func(e: Dictionary) -> bool: return int(e.get("owner", c.owner)) != int(c.owner) and not ELCatalog.rule(duel.profile, e.card).has("power"))

## Whether ether kept to the end of its turn can be turned on the hero or
## taken from it.
static func _ether_hurts(duel: ELDuel, side: int) -> bool:
	if duel.global_enchantment_count("MNBN") > 0: return true
	for c: Dictionary in duel.army(1 - side):
		if duel.abilities(c.id).any(func(ability: Dictionary) -> bool: return ability.key in ["siphon", "ether_plea"]): return true
	return false

## Whether more ether than `left` could still buy `side` something before its
## channels fill it again. Ether left from its own turn pays for all it does
## in the other hero's; what is left as it ends its defence pays for its
## blockers' regeneration alone.
static func _ether_serves(duel: ELDuel, side: int, left: int, closed: bool) -> bool:
	if duel.global_enchantment_count("STSI") > 0: return true
	# The fight that ends the defence hurts the creatures in it.
	var ending := closed and duel.phase == ELDuel.Phase.DEFENCE
	for c: Dictionary in duel.army(side):
		if duel.regeneration_cost(c.id) > 0 and (not ending or duel.blocks.has(c.id)): return true
	if ending: return false
	var wanted := 0
	var holders: Array = duel.army(side).map(func(c: Dictionary) -> int: return int(c.id))
	holders.append(side)
	for id: int in holders:
		for ability: Dictionary in duel.abilities(id):
			var price := int(ability.get("cost", 0))
			# A price known only once it is used.
			if price < 0 or ability.has("maximum") or ability.has("variable") or ability.get("key", "") in ["weave", "transpose"]: return true
			wanted += price
	for card: String in duel.heroes[side].hand:
		if not duel.phase_allows(card, ELDuel.Phase.DEFENCE) and (closed or not duel.phase_allows(card)): continue
		var rule := ELCatalog.rule(duel.profile, card)
		if rule.has("variable") or rule.has("maximum"): return true
		wanted += duel.cost(card)
	return wanted > left

## What works on a graveyard whatever card lies there; the rest wants a
## creature's.
const GRAVE_ANY := ["gnaw", "sinister", "grave_fire", "revive", "illusion"]

## Whether anything `side` has in play or in hand has a use for one more card
## in a graveyard, a `creature`'s or any other.
static func _wants_graves(duel: ELDuel, side: int, creature: bool) -> bool:
	var rules: Array[Dictionary] = duel.abilities(side)
	for c: Dictionary in duel.army(side): rules.append_array(duel.abilities(c.id))
	for card: String in duel.heroes[side].hand:
		rules.append(ELCatalog.rule(duel.profile, card))
		rules.append(ELCatalog.first_ability(duel.profile, card))
		rules.append(ELCatalog.HERO_ABILITIES.get(card, {}))
		if card == "WLIL" or String(duel.profile.table("CombatCreatures").get(card, {}).get("Race", "")) == "OutSamurai": return true
	return rules.any(func(rule: Dictionary) -> bool:
		if rule.get("key", "") in GRAVE_ANY or rule.get("effect", "") in GRAVE_ANY: return true
		return creature and rule.get("target", "") == "grave")

## The class of a decision, as a bit: 1 summoning, 2 enchanting, 4 any other
## spell, 8 sending an attacker, 16 ending the attack, 32 anything in defence,
## 64 an ability.
static func _decision_class(duel: ELDuel, side: int, command: Dictionary) -> int:
	if duel.phase != ELDuel.Phase.ATTACK: return 32
	match String(command.get("kind", "")):
		"cast":
			var hand: Array = duel.heroes[side].hand
			var index := int(command.get("index", -1))
			if index < 0 or index >= hand.size(): return 4
			var effect := String(ELCatalog.rule(duel.profile, String(hand[index])).get("effect", ""))
			return 1 if effect == "summon" else (2 if effect == "enchant" else 4)
		"attack": return 8
		"ability": return 64
	return 16

## A defence with no command to choose can finish immediately. Leave any
## available spell or ability to the normal search, including scripted uses.
static func _must_end_defence(duel: ELDuel, side: int) -> bool:
	if duel.phase != ELDuel.Phase.DEFENCE or not duel.blocks.is_empty() or duel.scripts != null: return false
	for card: String in duel.heroes[side].hand:
		if duel.phase_allows(card): return false
	if not duel.abilities(side).is_empty(): return false
	for creature: Dictionary in duel.army(side):
		for ability: Dictionary in duel.abilities(creature.id):
			if ability.get("pale", false): return false
			if ability.get("used", false) or ability.get("phase") == "attack": continue
			if ability.get("ready", true) and not duel.ready(creature.id): continue
			if ability.get("tapped", false) and (not creature.resting or creature.sick): continue
			if ability.get("target") == "enchantment":
				var holders: Array = [0, 1] + duel.creatures.keys()
				if not holders.any(func(id: int) -> bool: return not duel.entity(id).get("enchantments", []).is_empty()): continue
			return false
		for target: int in duel.attacks:
			if duel.block_problem(creature.id, target).is_empty(): return false
	return true


## Compare the best remaining plays through this combat, with the same
## allowance for each hand. A partial reading cannot veto a longer line.
static func _immediate_combat_value(ctx: Context, duel: ELDuel, budget: int, passing := false) -> float:
	if _late(ctx): return NAN
	var choices := ELCombatBrain.weigh(ctx, duel, 2, budget, 8, smart_engine_width)
	ctx.used += budget
	# The native move list stops at forty. A full buffer might omit a play.
	if choices.is_empty() or choices.size() >= 40 or _late(ctx): return NAN
	var best := -INF
	for choice: Dictionary in choices:
		if not choice.complete: return NAN
		if passing and choice.command.kind != "end_phase": continue
		best = maxf(best, float(choice.value))
	return best

## A shared redraw can strengthen the enemy. Even a personal redraw
## can strand an attacker by discarding the spell it was counting on.
static func _redraw_loses_combat(ctx: Context, duel: ELDuel, redrawn: ELDuel, move: Dictionary, planned: Dictionary, passing := false) -> bool:
	if move.get("kind") != "cast" or planned.get("kind") != "cast" or move == planned: return false
	var rule := ELCatalog.rule(duel.profile, move.card)
	if rule.get("effect") != "redraw": return false
	if rule.get("scope") != "both" and not (rule.get("scope") == "self" \
			and duel.phase == ELDuel.Phase.ATTACK and not duel.attacks.is_empty()): return false
	if redrawn.phase == ELDuel.Phase.FINISHED or redrawn.active_side() != ctx.ai: return false
	if rule.get("scope") == "self" and passing:
		# A mass return saves our attacker but gives the opponent the
		# first chance to replay a larger army. The combat-only score
		# stops before that opportunity, so keep the longer evaluation.
		if ELCatalog.rule(duel.profile, planned.card).get("effect") == "bounce_all" \
				and duel.army(1 - ctx.ai).size() > duel.army(ctx.ai).size(): return false
		var fight := redrawn.search_copy()
		var unopposed := fight.end_phase() and _must_end_defence(fight, 1 - ctx.ai)
		if fight.scripts != null and fight.scripts.search_only: fight.scripts.close()
		if unopposed: return false
	var budget := _share(ctx, ctx.budget / 10) / 2
	if budget < 2000 or _late(ctx): return false
	var kept := duel.search_copy(_averages(duel))
	var loses := false
	if apply(kept, planned) and kept.phase == redrawn.phase and kept.active_side() == ctx.ai:
		var retained_value := _immediate_combat_value(ctx, kept, budget)
		if is_finite(retained_value) and _share(ctx, budget) >= budget:
			# A replacement hand may still contain the rescue spell, but
			# give it no credit if the proposed continuation would pass.
			var redrawn_value := _immediate_combat_value(ctx, redrawn, budget, passing and not duel.attacks.is_empty())
			loses = is_finite(redrawn_value) and redrawn_value < retained_value
	if kept.scripts != null and kept.scripts.search_only: kept.scripts.close()
	return loses

## Remake option (`smart_engine_beyond`): the spells and abilities the
## compiled engine cannot fully resolve - redrawing a hand, reviving, enchanting a hero
## or an army, a creature's own ability - tried here by the duel's own rules.
## The engine then reads the position each one leaves, and the best of them is
## played when that beats the best command the engine found by itself. Without
## this the engine ends its turn holding the very cards the search would play.
static func _beyond(ctx: Context, duel: ELDuel, found: Dictionary) -> Dictionary:
	var root := Line.new()
	var asked := ctx.brain_moves
	ctx.brain_moves = false
	_generate(ctx, root, duel)
	ctx.brain_moves = asked
	# The moves are kept in a list of their own; the root lets go of them, so
	# that no move and its root hold each other once this returns.
	var children := root.children.duplicate()
	root.children.clear()
	var hand: Array = duel.heroes[ctx.ai].hand
	var extra: Array[Line] = []
	for child: Line in children:
		# What the original would not think of doing here is tried last, if
		# at all: its reckoning knows when a spell has nothing to work on,
		# though not always (see `_ability_prior`). Only the smarter player
		# reaches this, but the original's own exclusions stay with it.
		if child.move & MOVE_UNLIKELY and not ctx.smart: continue
		var kind := String(child.command.get("kind", ""))
		if kind == "cast":
			var index := int(child.command.get("index", -1))
			if index < 0 or index >= hand.size(): continue
			var card := String(hand[index])
			var record := ELCombatBrain.held_card(ctx, duel, ctx.ai, card)
			# For a redraw the native search may know only the replacement card count.
			# Resolve the new hand on the same information view and search its replies.
			if not record.is_empty() and int(record[7]) != int(ELCombatBrain.EFFECTS.redraw): continue
		elif kind == "ability":
			# What the engine plays itself it has already weighed.
			if ELCombatBrain.plays_ability(duel, child.command, ctx): continue
		else: continue
		extra.append(child)
	if extra.is_empty(): return {}
	extra.sort_custom(func(a: Line, b: Line) -> bool: return a.prior > b.prior)
	var best := {}
	var strict := float(found.get("value", -1e9)) + smart_engine_beyond_margin
	var best_value := strict
	# Where the engine would only end the phase, such a card need not look
	# better, only no worse than the card it costs: what a standing
	# enchantment is worth is just what the engine cannot see, and ether left
	# unspent is lost.
	if not found.is_empty() and String(found.command.get("kind", "")) == "end_phase":
		best_value = float(found.value) - smart_engine_beyond_idle
	var here := _position(duel)
	var positions := 0
	var share := maxi(2000, ctx.budget / 4)
	for i in mini(extra.size(), smart_engine_beyond):
		# Each reading is fitted into the time the decision has left.
		var budget := _share(ctx, share)
		if _late(ctx) or budget < 2000: break
		var copy := duel.search_copy(_averages(duel))
		var value := -1e9
		var passing := false
		# A spell that did nothing but spend its card is never worth it, and
		# one that only gained ether must earn its place like any command.
		var spent := 1
		if apply(copy, extra[i].command) and _position(copy) != here: spent = _spent(duel, copy, extra[i])
		if spent != 1:
			if copy.phase == ELDuel.Phase.FINISHED: value = 1e6 if copy.winner == ctx.ai else -1e6
			else:
				var revise := ctx.revise
				ctx.revise = false
				var after := ELCombatBrain.choose(ctx, copy, smart_engine_phases, budget, maxi(2, smart_engine_steps - 1), smart_engine_width)
				ctx.revise = revise
				ctx.used += int(after.get("positions", 0))
				if not after.is_empty():
					var continuation: Array = after.get("line", [])
					passing = not continuation.is_empty() and continuation[0].kind == "end_phase"
					value = float(after.value)
					positions += int(after.get("positions", 0))
		var worse: bool = value > best_value and not found.get("terminal", false) and _redraw_loses_combat(ctx, duel, copy, extra[i].command, found.get("command", {}), passing)
		if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()
		if worse or (spent == 2 and value <= strict): continue
		# The pass allowance accounts for effects the engine cannot value.
		# Once it has read the replacement hand, the redraw must at least tie passing.
		if value < float(found.get("value", -1e9)) and extra[i].command.kind == "cast":
			if ELCatalog.rule(duel.profile, extra[i].command.card).get("effect") == "redraw": continue
		if value > best_value:
			best_value = value
			best = {"command": extra[i].command, "value": value}
	if best.is_empty(): return {}
	# What is put in place of the engine's choice passes the guard it does.
	if not _holds(ctx, duel, best.command): return {}
	best.positions = positions
	best.status = "heuristic"
	return best

## Remake option (`smart_follow`): the commands that follow a chosen plan, by
## the position each is to be sent from: {hash: {at (the whole position, see
## `_place`), command}}. A plan belongs to one duel and its state of chance.
static var _plans := {}
static var _plans_lock := Mutex.new()

static func _position(d: ELDuel) -> int:
	return hash(_place(d))

## What a remembered plan step is matched on, in full: a hash alone may name
## two positions.
## The whole duel as the rules play it on: its edition, the state of chance,
## the turn and the phase, the board, both heroes, the numbers the next
## creature, enchantment and card are given, the setup (a puzzle's objective
## and fixed supplies among it), and whether battle scripts are in play.
static func _place(d: ELDuel) -> Array:
	return [d.identity(), d.profile.id, d.rng_state, d.turn_serial, d.phase, d.attacker, d.round_number, d.attacks, d.blocks, d.creatures, d.heroes,
		d.next_id, d.next_enchantment, d.next_card, d.winner, hash(d.setup), d.scripts_in_combat()]

## Remembers the steps of a chosen plan after its first, for the opponent
## with the settings `policy` (the request's): another opponent's plan is not
## followed. `won`: the plan is a proved win's line.
static func _remember(duel: ELDuel, steps: Array, policy := 0, won := false, recheck_first_attack := false, recheck_blocks := false, recheck_pass := false, full_info := false) -> void:
	var copy := duel.search_copy()
	_plans_lock.lock()
	if _plans.size() > 256: _plans.clear()
	# A step is kept only once the rules have taken it from the position it
	# is to be sent from: a line read ahead can name a command the duel will
	# refuse by then, such as sending a creature that had to attack anyway.
	# Ending defence starts the same hero's attack turn.
	# Only remember commands from the phase where this plan was chosen.
	for i in steps.size():
		if copy.phase != duel.phase or copy.turn_serial != duel.turn_serial: break
		var step: Dictionary = steps[i]
		# A summon can cover the counterattack that kept a ready attacker
		# home. Give the decision a full search from the developed board.
		if recheck_pass and i > 0 and step.kind == "end_phase" and copy.attacks.is_empty():
			var allies := copy.army(copy.attacker)
			# Keep the planned defence if attacking would leave every
			# available fighter unable to rise on the next turn.
			if allies.size() > duel.army(duel.attacker).size() and allies.any(func(c: Dictionary) -> bool: return c.power > 0 and copy.can_attack(c.id) and not copy.cannot_rise(c.id)):
				var key := hash(_place(copy))
				if not _plans.get(key, {}).get("won", false): _plans.erase(key)
				break
		# The spell and our own moves used the search's entire completed
		# depth. Read the opposing blocks afresh before sending the first attacker.
		if recheck_first_attack and step.get("kind") == "attack" and copy.attacks.is_empty():
			if copy.army(1 - copy.attacker).any(func(c: Dictionary) -> bool: return copy.ready(c.id)):
				var key := hash(_place(copy))
				if not _plans.get(key, {}).get("won", false): _plans.erase(key)
				break
		var from := _place(copy).duplicate(true)
		# A card is kept only where the hand still holds it at its place.
		if String(step.get("kind", "")) == "cast" and step.has("card"):
			var hand: Array = copy.heroes[copy.active_side()].hand
			var index := int(step.get("index", -1))
			if index < 0 or index >= hand.size() or String(hand[index]) != String(step.card): break
		var look_again: bool = i > 0 and recheck_blocks and step.get("kind") == "end_phase" and _spare_block(copy)
		if not apply(copy, step): break
		if i > 0:
			var entry := {"at": from, "command": steps[i], "policy": policy, "won": won, "recheck_blocks": look_again}
			if full_info and i == steps.size() - 2 and step.kind == "cast" and steps.back().kind == "end_phase":
				entry.final_cast = true
			_plans[hash(from)] = entry
		# The native line models a representative discard. Even a legal
		# follow-up can be wrong once the actual cards lost are known.
		if step.kind == "cast" and ELCatalog.rule(copy.profile, step.get("card", "")).get("effect") in ["discard_creatures", "random_discard"]:
			# When every eligible card was discarded, the order cannot
			# change which threats remain. Only keep the final pass of
			# an attack that is already committed.
			if full_info and step.card in ["CURS", "MALS"] and step.target == 1 - copy.attacker \
					and copy.phase == ELDuel.Phase.ATTACK and not copy.attacks.is_empty() \
					and i == steps.size() - 2 and steps.back().kind == "end_phase":
				var spells := copy.profile.table("CombatSpells")
				var creatures: bool = step.card == "CURS"
				if not copy.heroes[step.target].hand.any(func(card: String) -> bool:
						return (spells.get(card, {}).get("Class") == "Creature") == creatures):
					continue
			var key := hash(_place(copy))
			if not _plans.get(key, {}).get("won", false): _plans.erase(key)
			break
	_plans_lock.unlock()
	if copy.scripts != null and copy.scripts.search_only: copy.scripts.close()

## A completed defence search may already have chosen the opening spell of
## the same hero's attack. Keep only that cast, keyed to the resulting duel.
static func _remember_next_cast(ctx: Context, duel: ELDuel, cast: Dictionary, policy: int, defence: Array = []) -> void:
	var after := duel.search_copy()
	var legal := true
	for step: Dictionary in defence:
		if step.kind == "end_phase": break
		if step.kind != "block" or not apply(after, step):
			legal = false
			break
	if legal and after.end_phase() and after.phase == ELDuel.Phase.ATTACK and after.active_side() == ctx.ai:
		var reserve := _ether_for_draw(duel, after, ctx.ai, cast.card)
		if reserve >= 0 and not _wrong_side(ctx, after, cast):
			var place := _place(after).duplicate(true)
			# A blocker may be worth more over several turns than an immediate
			# sacrifice. Reconsider that cost with the next turn's full horizon.
			var allies := after.army(ctx.ai).size()
			if apply(after, cast) and after.winner != 1 - ctx.ai and (after.winner == ctx.ai
					or (after.available_mana(ctx.ai) >= reserve and after.army(ctx.ai).size() >= allies)):
				var key := hash(place)
				_plans_lock.lock()
				if _plans.size() > 256: _plans.clear()
				if not _plans.has(key):
					_plans[key] = {"at": place, "command": cast, "policy": policy, "won": false, "from_defence": true}
				_plans_lock.unlock()
	if after.scripts != null and after.scripts.search_only: after.scripts.close()

## A changed page or an immediately payable extra copy calls for a fresh
## search (-1). Otherwise reserve the payment for an ether spell plus any
## shortfall its gain leaves. Compare that with the actual result of the cast.
static func _ether_for_draw(before: ELDuel, after: ELDuel, side: int, planned_card: String) -> int:
	var held: Dictionary = before.heroes[side]
	var now: Dictionary = after.heroes[side]
	var count: int = held.hand.size()
	if now.hand.slice(0, count) != held.hand or now.hand_slots.slice(0, count) != held.hand_slots: return -1
	var ether := after.available_mana(side)
	var reserve := 0
	for i in range(count, now.hand.size()):
		var card: String = now.hand[i]
		var needed: int = (held.hand.count(card) + 1) * after.cost(card)
		if needed <= ether: return -1
		if card == planned_card: continue
		var cheapest := -1
		var funded := ether
		var drainable := after.available_mana(1 - side)
		for slot in now.hand.size():
			var source: String = now.hand[slot]
			var rule := ELCatalog.rule(after.profile, source)
			if rule.get("effect") not in ["mana", "drain_mana"] or source == card: continue
			if not after.can_cast_from_hand(slot): continue
			var gain := after.effect_amount(rule)
			if rule.effect == "drain_mana": gain = mini(gain, drainable)
			var price := after.cost(source)
			if gain <= price: continue
			if rule.effect == "drain_mana": drainable -= gain
			funded += gain - price
			var required := price + maxi(0, needed - gain)
			if required <= ether and (cheapest < 0 or required < cheapest): cheapest = required
		# If the draw depends on chaining sources, reconsider any spend
		# before the chain starts. A planned Ether Drop can still proceed.
		if cheapest < 0 and funded >= needed: cheapest = ether
		reserve = maxi(reserve, cheapest)
	return reserve

## The guard verifies its escape with the resulting blocks fixed. When its
## continuation is missing, search the rest of that defence on the same terms.
static func _remember_guarded_block(duel: ELDuel, block: Dictionary, policy: int) -> void:
	var after := duel.search_copy()
	if apply(after, block) and after.blocks.has(block.id):
		var place := _place(after).duplicate(true)
		var key := hash(place)
		_plans_lock.lock()
		if _plans.size() > 256: _plans.clear()
		if not _plans.get(key, {}).get("won", false):
			_plans[key] = {"at": place, "policy": policy, "keep_blocks": true}
		_plans_lock.unlock()
	if after.scripts != null and after.scripts.search_only: after.scripts.close()

static func _spare_block(d: ELDuel) -> bool:
	if d.blocks.is_empty(): return false
	var covered := d.blocks.values()
	var defenders := d.army(1 - d.attacker)
	for attacker: int in d.attacks:
		if attacker in covered or not d.creatures.has(attacker) or int(d.creatures[attacker].power) <= 0: continue
		for unit: Dictionary in defenders:
			if not d.blocks.has(unit.id) and d.block_problem(unit.id, attacker).is_empty(): return true
	return false

## Dropping a misplaced enchantment need not cancel the attack it follows.
## Resolve both ordinary replies when only one enemy can block Lifetap.
## Leave combinations of blockers and other attacks to the full search.
static func _keep_drain_attack(duel: ELDuel) -> bool:
	if duel.phase != ELDuel.Phase.ATTACK or duel.attacks.size() != 1 or duel.setup.get("puzzle_goal", {}): return false
	var id := int(duel.attacks[0])
	if not duel.has_flag(id, "Lifetap"): return false
	var side := duel.attacker
	var foe := 1 - side
	var defence := duel.search_copy()
	var good := defence.end_phase() and defence.phase == ELDuel.Phase.DEFENCE
	var blocker := -1
	if good:
		for unit: Dictionary in defence.army(foe):
			if not _can_block(defence, id, unit.id): continue
			if blocker >= 0:
				good = false
				break
			blocker = unit.id
	if good and blocker >= 0:
		var blocked := defence.search_copy()
		good = blocked.assign_block(blocker, id) and blocked.end_phase() \
			and blocked.creatures.has(id) and not blocked.creatures.has(blocker) \
			and blocked.heroes[side].health >= duel.heroes[side].health and blocked.winner != foe
		if blocked.scripts != null and blocked.scripts.search_only: blocked.scripts.close()
	if good:
		good = defence.end_phase() and defence.creatures.has(id) \
			and defence.heroes[side].health > duel.heroes[side].health \
			and defence.heroes[foe].health < duel.heroes[foe].health
	if defence.scripts != null and defence.scripts.search_only: defence.scripts.close()
	return good

## The remembered step for the duel's position, once the rules take it there
## and only for the opponent that chose it (null: any). `kept` receives
## whether the line is a proved win, a cached pass needs a final block check,
## or a guarded block needs a fresh search with the current assignments fixed.
static func _recall(duel: ELDuel, policy: Variant = null, kept: Dictionary = {}) -> Dictionary:
	var place := _place(duel)
	var key := hash(place)
	_plans_lock.lock()
	var planned: Dictionary = _plans.get(key, {})
	_plans_lock.unlock()
	if planned.is_empty() or planned.at != place: return {}
	# Another opponent's plan for this position is no longer anyone's.
	if policy != null and planned.has("policy") and int(planned.policy) != int(policy):
		forget(duel)
		return {}
	if planned.get("from_defence", false): kept.from_defence = true
	if planned.get("keep_blocks", false):
		kept.keep_blocks = true
		return {}
	# Follow-up casts need the same target check as the first command.
	if not planned.get("won", false) and planned.command.get("kind") == "cast" and planned.command.get("target", -1) >= 2 \
			and (_wrong_side(plain_context(duel, duel.active_side()), duel, planned.command) or (smart_ruinous and _ruinous(plain_context(duel, duel.active_side()), duel, planned.command))):
		forget(duel)
		if planned.get("final_cast", false) and _keep_drain_attack(duel):
			return {"kind": "end_phase"}
		return {}
	var trial := duel.search_copy()
	var taken := apply(trial, planned.command)
	if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	if not taken:
		forget(duel)
		return {}
	kept.won = bool(planned.get("won", false))
	kept.recheck_blocks = bool(planned.get("recheck_blocks", false))
	return planned.command

## Drops the remembered step for the duel's position (one the duel refused).
static func forget(duel: ELDuel) -> void:
	_plans_lock.lock()
	_plans.erase(_position(duel))
	_plans_lock.unlock()

## Sends a command to the duel; false when the rules refuse it.
static func apply(d: ELDuel, command: Dictionary) -> bool:
	match String(command.get("kind", "")):
		"end_phase": return d.end_phase()
		"cast": return d.cast(int(command.index), int(command.target), int(command.grave), int(command.power))
		"ability": return d.use_ability(int(command.id), String(command.key), int(command.target), int(command.choice), int(command.amount))
		"attack": return d.toggle_attack(int(command.id))
		"block": return d.assign_block(int(command.id), int(command.target))
	return false

## Commands the rules take from this position, tried on a copy: the moves the
## search would consider worth trying, best first, then each block, and the
## end of the phase last. For an opponent whose own choice was refused
## (ELPracticeAI.send).
static func legal(duel: ELDuel, restricted := false) -> Array:
	if duel.phase == ELDuel.Phase.FINISHED: return []
	var ctx := plain_context(duel, duel.active_side())
	ctx.restricted = restricted
	var root := Line.new()
	# The smarter player ranks them by what its hero could know (the rules
	# are still asked of the duel itself, below).
	var seen := duel
	if duel.smart_sides.has(duel.active_side()) and info_policy(duel) == "fair": seen = fair_view(duel, duel.active_side())
	_generate(ctx, root, seen)
	if seen != duel and seen.scripts != null and seen.scripts.search_only: seen.scripts.close()
	var children := root.children.duplicate()
	root.children.clear()
	children = children.filter(func(c: Line) -> bool: return c.prior >= THRESHOLD and String(c.command.kind) in ["cast", "ability", "attack"])
	children.sort_custom(func(a: Line, b: Line) -> bool: return a.prior > b.prior)
	var commands: Array = children.map(func(c: Line) -> Dictionary: return c.command)
	if duel.phase != ELDuel.Phase.ATTACK:
		for c: Dictionary in duel.army(duel.active_side()):
			for attacker: int in duel.attacks: commands.append({"kind": "block", "id": int(c.id), "target": attacker})
	var result: Array = []
	for command: Dictionary in commands:
		var trial := duel.search_copy()
		if apply(trial, command): result.append(command)
		if trial.scripts != null and trial.scripts.search_only: trial.scripts.close()
	result.append({"kind": "end_phase"})
	return result

## The nine evaluation weights for one think, drawn from a copy of the battle's
## random state (the battle itself does not advance).
static func weights(state: int, second: bool) -> PackedFloat64Array:
	var ranges := _ranges(second)
	var result := PackedFloat64Array()
	var x := state & 0xffffffff
	for r: Array in ranges:
		x = (x * 0x343fd + 0x269ec3) & 0xffffffff
		var t := float(((x >> 16) & 0x7fff) % 1000) * 0.001
		result.append(float(r[0]) + t * (float(r[1]) - float(r[0])) + float(r[2]))
	return result

static func _ranges(second: bool) -> Array:
	var ranges := [[-0.1, 0.5, 0.3], [-0.05, 0.0, -0.01], [-0.1, 0.3, 1.5], [0.0, 1.0, 1.5], [-0.1, 0.1, 0.8],
		[-0.1, 0.1, 0.6], [-0.1, 0.1, 1.2], [0.0, 0.2, 0.3], [-0.1, 0.1, 0.8]]
	if not second:
		ranges[3] = [0.0, 1.5, 1.5]
		ranges[7] = [0.0, 0.5, 0.1]
	return ranges

## The middle of each weight's range (remake option).
static func steady_weights(second: bool) -> PackedFloat64Array:
	var result := PackedFloat64Array()
	for r: Array in _ranges(second): result.append(float(r[0]) + 0.5 * (float(r[1]) - float(r[0])) + float(r[2]))
	return result

static func _search(ctx: Context, line: Line, before: ELDuel) -> bool:
	var s := before
	if line.parent != null:
		s = before.search_copy()
		if not _execute(ctx, line, s): return false
		if ctx.smart and line.move & MOVE_BLOCK_PLANS:
			# Block assignments change only this ordered map. Different plans
			# can choose the same blockers in the same combat order.
			var order := [s.blocks.keys(), s.blocks.values()]
			if line.parent.block_orders.has(order): return false
			line.parent.block_orders.append(order)
		if ctx.orderly and smart_idle and line.depth == 1 and line.move & (MOVE_CAST | MOVE_ABILITY):
			var spent := _spent(before, s, line)
			if spent == 1: return _fail(line)
			if spent == 2: line.without = int(before.heroes[before.active_side()].mana)
	ctx.positions += 1
	var finished := s.phase == ELDuel.Phase.FINISHED
	var maximise := s.active_side() == ctx.ai
	line.value = -1e6 if maximise else 1e6
	var total := 0.0
	var tried := 0
	if line.parent != null and line.parent.phases == 0 and (line.move & MOVE_NEXT or finished): ctx.registered.append(line)
	if line.phases > ctx.limit or finished:
		line.value = _leaf(ctx, line, s)
		return true
	_generate(ctx, line, s)
	while true:
		# Out of time, a position keeps what it has read (see `request`). One
		# with nothing read yet is weighed as it stands, but while no line at
		# all has reached the end of its first phase, the first one is still
		# read down to it: there must be a command to give.
		if _late(ctx):
			if line.explored > 0: break
			if line.parent != null and not ctx.registered.is_empty():
				line.value = _leaf(ctx, line, s)
				break
		var child := _pick_orderly(line) if ctx.orderly else _pick(line)
		if child == null: break
		if not _allot(line, child, ctx.width): break
		var ok := _search(ctx, child, s)
		line.used += child.used
		if ctx.tracing and line.parent == null and ok:
			ctx.trace.append({"command": child.sent if not child.sent.is_empty() else child.command, "plan": child.command, "prior": child.prior, "value": child.value, "positions": child.used})
		if ok:
			line.explored += 1
			line.value = maxf(line.value, child.value) if maximise else minf(line.value, child.value)
			total += child.value
			tried += 1
	# A reply the computer has little left to lose by chancing (`smart_risk`).
	if not maximise and tried > 1 and ctx.hope > 0.0:
		line.value += (total / float(tried) - line.value) * ctx.hope
	if ctx.tracing and line.parent == null:
		ctx.offered = line.children.size()
		for c: Line in line.children:
			if not c.picked and c.prior >= THRESHOLD: ctx.untried.append(c.command)
	# Lines keep only their parent link once searched (no reference cycles).
	line.children.clear()
	return true

static func _execute(ctx: Context, line: Line, s: ELDuel) -> bool:
	if line.move & (MOVE_ATTACK | MOVE_ATTACK_PLAN):
		if line.flags & LINE_ATTACKED: return _fail(line)
		line.flags |= LINE_ATTACKED
		if line.move & MOVE_ATTACK_PLAN:
			if line.command.kind == "attack_set": return _send_attackers(line, s, line.command.ids, ctx.smart) or _fail(line)
			return _attack_plan(ctx, line, s) or _fail(line)
	elif line.move & MOVE_BLOCK_PLANS:
		if line.flags & LINE_ONLY_NEXT: return _fail(line)
		line.flags |= LINE_ONLY_NEXT
		if line.move & MOVE_BRAIN_BLOCKS: return _block_set(line, s) or _fail(line)
		return _block_plan(ctx, line, s) or _fail(line)
	if line.move & MOVE_NEXT:
		if s.phase == ELDuel.Phase.ATTACK and s.attacks.is_empty(): line.phases += 1
		# The next phase has its own attack or block decisions. Carrying a
		# block plan forward makes the next attacker pass every move.
		if ctx.smart: line.flags &= ~(LINE_ATTACKED | LINE_ONLY_NEXT)
	line.used += 1
	return apply(s, line.command) or _fail(line)

static func _fail(line: Line) -> bool:
	line.move |= MOVE_FAILED
	return false

## Highest priority first among the untried moves (the first wins a tie); plans
## and attacks come after the plain moves of the same position.
static func _pick(line: Line) -> Line:
	for pass_index in [0, 1]:
		if pass_index == 0 and line.second_pass: continue
		var best: Line = null
		for c: Line in line.children:
			if c.picked or c.move & MOVE_FAILED or c.prior < THRESHOLD: continue
			if line.flags & LINE_ONLY_NEXT and not c.move & MOVE_NEXT: continue
			if line.flags & LINE_ATTACKED and c.move & (MOVE_ATTACK | MOVE_ATTACK_PLAN): continue
			if bool(c.move & MOVE_SECOND_PASS) != (pass_index == 1): continue
			if best == null or c.prior > best.prior: best = c
		if best != null:
			best.picked = true
			return best
		line.second_pass = true
	return null

## Remake option (`smart_order`): the highest rank first among the untried
## moves. Ending the phase, then the plans, then spells and abilities, then
## lone attackers; within a group the higher priority, a spell or ability
## already tried in other forms giving way.
static func _pick_orderly(line: Line) -> Line:
	var best: Line = null
	var top := -1.0
	var kind := ""
	for c: Line in line.children:
		if c.picked or c.move & MOVE_FAILED or c.prior < THRESHOLD: continue
		if line.flags & LINE_ONLY_NEXT and not c.move & MOVE_NEXT: continue
		if line.flags & LINE_ATTACKED and c.move & (MOVE_ATTACK | MOVE_ATTACK_PLAN): continue
		var rank := c.prior
		var family := ""
		if c.move & MOVE_NEXT: rank += 6.0
		elif c.move & (MOVE_ATTACK_PLAN | MOVE_BLOCK_PLANS): rank += 4.0
		elif c.move & MOVE_ATTACK: rank = minf(rank, 0.99)
		else:
			family = "%s %s %s" % [c.command.kind, c.command.get("card", c.command.get("key", "")), c.command.get("id", "")]
			rank = 2.0 + rank * pow(smart_family, float(line.families.get(family, 0)))
		if rank > top:
			best = c
			top = rank
			kind = family
	if best == null: return null
	best.picked = true
	if not kind.is_empty(): line.families[kind] = int(line.families.get(kind, 0)) + 1
	return best

## Remake option (`smart_idle`): what the spell or ability of `line` did from
## `before` to `after` beyond spending the caster's card and ether: 0
## something, 1 nothing, 2 nothing but ether gained.
static func _spent(before: ELDuel, after: ELDuel, line: Line) -> int:
	if after.phase != before.phase or after.creatures.hash() != before.creatures.hash() or after.attacks != before.attacks or after.blocks.hash() != before.blocks.hash(): return 0
	var side := before.active_side()
	if after.heroes[1 - side].hash() != before.heroes[1 - side].hash(): return 0
	var was: Dictionary = before.heroes[side]
	var now: Dictionary = after.heroes[side]
	var card := String(line.command.get("card", "")) if line.command.kind == "cast" else ""
	for key: String in ["hand", "grave"]:
		var held: Array = now[key].duplicate()
		var had: Array = was[key].duplicate()
		if not card.is_empty():
			if key == "hand": held.append(card)
			elif held.size() > had.size(): had.append(card)
		held.sort()
		had.sort()
		if held != had: return 0
	for key: String in was:
		if key in IDLE_KEYS: continue
		if not now.has(key) or hash(now[key]) != hash(was[key]): return 0
	return 2 if int(now.mana) > int(was.mana) else 1

## The commands of the hero to move from the root move `top` to the end of its
## phase, on the way to `leaf`; empty when the search did not read that far or
## `leaf` does not come from `top`.
static func _turn_of(leaf: Line, top: Line) -> Array:
	var lines: Array[Line] = []
	var at := leaf
	while at != null and at != top:
		lines.push_front(at)
		at = at.parent
	if at == null: return []
	lines.push_front(top)
	var turn := []
	for line: Line in lines:
		if line.steps.is_empty(): turn.append(line.sent if not line.sent.is_empty() else line.command)
		else: turn.append_array(line.steps)
		if turn.back().get("kind") == "end_phase": return turn
	return []

## Remake option (`smart_idle`): whether the line ending in `leaf` goes on,
## after the ether spell `top`, to a play that the ether there was before the
## spell would not have paid for. Refunds are left out, and an ability, whose
## price is not known here, counts as needing it. So does an army that can
## regenerate: ether left over pays for that through the other hero's turn.
static func _needs(duel: ELDuel, leaf: Line, top: Line) -> bool:
	for c: Dictionary in duel.army(duel.active_side()):
		if duel.regeneration_cost(c.id) > 0: return true
	var plays: Array[Line] = []
	var at := leaf
	while at != null and at != top:
		plays.push_front(at)
		at = at.parent
	var left := top.without
	var tax := duel.global_enchantment_count("LSDS")
	for play: Line in plays:
		var price := 0
		match String(play.command.get("kind", "")):
			"cast":
				var card := String(play.command.card)
				if duel is ELAllodsDuel and int(play.command.power) >= ELAllodsDuel.RUNE_STEP: price = duel.cost((duel as ELAllodsDuel).version_of(play.command))
				else: price = duel.cost(card) + (int(play.command.power) if ELCatalog.rule(duel.profile, card).get("x_source", "") != "health" else 0)
			"attack": price = tax
			"attack_set", "attack_plan": price = tax * play.steps.size()
			"ability": return true
		if price > left: return true
		left -= price
	return false

## Shares the position budget: up to a fifth per root move, then half for the
## first reply and a third for later ones; deeper positions try fewer replies.
static func _allot(line: Line, child: Line, width := 0) -> bool:
	var d := line.depth
	var e := line.explored
	if width > 0:
		# Passing is normally tried first. A long attack can look lethal
		# if depth pruning never lets the opponent assign blockers.
		# Leave room for one block plan and its phase-ending command.
		var defence := e == 1 and d < 19 and (child.move & MOVE_BLOCK_PLANS) != 0
		if (d > 0 and e >= width) or (d > 4 and e >= maxi(2, width / 2)) or (d > 9 and e > 0 and not defence): return false
	elif (d > 0 and e > 2) or (d > 4 and e > 1) or (d > 9 and e > 0): return false
	var share := line.budget / 5 if d == 0 else (line.budget / 3 if e != 0 else line.budget / 2)
	child.budget = maxi(0, mini(share, line.budget - line.used))
	return child.budget > 0 or (e < 2 and d < 20)

static func _add(line: Line, command: Dictionary, prior: float, move: int) -> Line:
	var c := Line.new()
	c.parent = line
	c.depth = line.depth + 1
	c.phases = line.phases + (1 if move & MOVE_NEXT else 0)
	c.flags = line.flags
	c.command = command
	c.prior = prior
	c.move = move | (MOVE_UNLIKELY if prior < THRESHOLD else 0)
	line.children.append(c)
	return c

static func _generate(ctx: Context, line: Line, s: ELDuel) -> void:
	var side := s.active_side()
	_add(line, {"kind": "end_phase"}, 1.1, MOVE_NEXT)
	if line.flags & LINE_ONLY_NEXT: return
	var restricted := ctx.restricted and side == ctx.ai
	if side == ctx.ai or ctx.replies:
		_casts(ctx, line, s, side)
		if not restricted: _artifacts(ctx, line, s, side)
	# Restricted (auto-combat without runes) skips only the artifacts above; the
	# hero's enchantment abilities are still used (original EL1/EL2 thinks).
	# Copies of one enchantment give the same ability: the first that can be
	# used stands for them all (dozens of copies would otherwise each be read
	# as a move of its own, and the reading slow to a crawl).
	var offered := {}
	for ability: Dictionary in s.abilities(side):
		if ability.effect == "artifact": continue
		var alike := "%s|%s" % [String(ability.effect), String(ability.get("name", ""))]
		if offered.has(alike) or not s.can_use_ability(side, ability.key): continue
		offered[alike] = true
		_ability_moves(ctx, line, s, side, side, ability)
	var army := s.army(side)
	if s.phase == ELDuel.Phase.ATTACK:
		for c: Dictionary in army:
			if _free(s, c) and not s.has_flag(c.id, "NoAttack"):
				_add(line, {"kind": "attack_plan"}, 1.0, MOVE_ATTACK_PLAN)
				break
	elif not s.attacks.is_empty() and not army.is_empty():
		for plan: Array in BLOCK_PLANS: _add(line, {"kind": "block_plan", "plan": plan[0]}, plan[1], plan[0])
		# Blocks already set are no fixture: each plan is also made afresh,
		# with every blocker free again, and set by moving or lifting the
		# blocks that differ (the rules let a blocker be set again).
		if not s.blocks.is_empty() and ctx.revise:
			for plan: Array in BLOCK_PLANS: _add(line, {"kind": "block_plan", "plan": plan[0], "replan": true}, float(plan[1]) - 0.0005, plan[0])
	# The attackers the lookahead chose, when it is asked and `smart_set_only`.
	var only := {}
	if ctx.brain_moves and not army.is_empty() and not (line.flags & (LINE_ATTACKED | LINE_ONLY_NEXT)): only = _brain_moves(ctx, line, s)
	for c: Dictionary in army:
		if not s.creatures.has(c.id): continue
		for ability: Dictionary in s.abilities(c.id):
			if s.can_use_ability(c.id, ability.key): _ability_moves(ctx, line, s, side, c.id, ability)
		if s.phase == ELDuel.Phase.ATTACK and _free(s, c) and int(c.power) > 0:
			if only.has("set") and not only.set.has(int(c.id)): continue
			_add(line, {"kind": "attack", "id": c.id}, _attack_prior(s, c), MOVE_ATTACK)

## Remake option: the attackers or the blocks the compiled lookahead finds best
## join the moves; the move being chosen is looked for deeper than the replies.
## Returns `{"set": [ids]}` with the attack it chose (`smart_set_only`).
static func _brain_moves(ctx: Context, line: Line, s: ELDuel) -> Dictionary:
	var attacking := s.phase == ELDuel.Phase.ATTACK
	if not attacking and s.attacks.is_empty(): return {}
	var root := line.depth == 0
	var answer := ELCombatBrain.ask(ctx, s, smart_brain_move_turns if root else maxi(1, ctx.brain_turns), smart_brain_move_budget if root else smart_brain_budget, root)
	if answer.is_empty(): return {}
	if not attacking:
		if not answer.ids.is_empty(): _add(line, {"kind": "block_set", "pairs": answer.ids}, 0.9995, MOVE_BRAIN_BLOCKS)
		return {}
	var ids: Array[int] = []
	for id: int in answer.ids:
		if not s.attacks.has(id): ids.append(id)
	if not ids.is_empty(): _add(line, {"kind": "attack_set", "ids": ids}, 1.05, MOVE_ATTACK_PLAN)
	# A win or loss it already sees is no advice on what to send.
	if not smart_set_only or not root or int(answer.status) != 0: return {}
	var chosen: Array[int] = []
	chosen.assign(answer.ids)
	for id: int in s.attacks:
		if not chosen.has(id): chosen.append(id)
	return {"set": chosen}

## Send the chosen creatures in legal order. A guard may precede its escort
## in the army or in the engine's set. The all-out plan may also use an
## otherwise idle creature as an escort. A selected set stays within its ids.
static func _send_attackers(line: Line, s: ELDuel, order: Array, smart: bool, idle: Array = []) -> bool:
	for id: int in order:
		line.used += 1
		if not s.creatures.has(id) or s.attacks.has(id): continue
		if smart and s.has_flag(id, "TeamAttack") and not s.can_declare_attack(id):
			if not s.can_attack(id) or 2 * s.attack_cost(id) > s.available_mana(s.attacker): continue
			var partner := _guard_escort(s, id, order)
			if partner < 0:
				partner = _guard_escort(s, id, idle)
				if partner < 0: continue
				line.used += 1
			_send_attacker(line, s, partner)
		_send_attacker(line, s, id)
	return not line.sent.is_empty()

static func _guard_escort(s: ELDuel, guard: int, candidates: Array) -> int:
	var race := s.race(guard)
	for id: int in candidates:
		if s.race(id) == race and not s.has_flag(id, "TeamAttack") and s.can_declare_attack(id): return id
	return -1

static func _send_attacker(line: Line, s: ELDuel, id: int) -> void:
	if s.toggle_attack(id):
		line.steps.append({"kind": "attack", "id": id})
		if line.sent.is_empty(): line.sent = line.steps[0]

static func _block_set(line: Line, s: ELDuel) -> bool:
	var pairs: Array = line.command.pairs
	line.used += 2
	for i in range(0, pairs.size() - 1, 2):
		if s.blocks.get(int(pairs[i]), -1) == int(pairs[i + 1]): continue
		_block_now(line, s, int(pairs[i]), int(pairs[i + 1]))
	return not line.sent.is_empty()

## Ready, rested and not yet in combat.
static func _free(s: ELDuel, c: Dictionary) -> bool:
	return s.ready(c.id) and not s.attacks.has(c.id) and not s.blocks.has(c.id)

# --- Hand spells and artifacts ------------------------------------------------

static func _casts(ctx: Context, line: Line, s: ELDuel, side: int) -> void:
	var hero: Dictionary = s.heroes[side]
	var seen := {}
	# Both originals keep the hand newest card first (the add-card path inserts
	# at the list head), so equal priors are tried, and ties kept, from the
	# newest card; a repeated card is generated from its newest copy.
	for i in range(hero.hand.size() - 1, -1, -1):
		var card: String = hero.hand[i]
		if ctx.restricted and i < hero.hand_slots.size() and int(hero.hand_slots[i]) >= 0: continue
		# A copy with a rune on it is a choice of its own.
		var rune: String = (s as ELAllodsDuel).rune_at(side, i) if s is ELAllodsDuel else ""
		if seen.has(card + rune): continue
		seen[card + rune] = true
		if s is ELAllodsDuel and s.island(card):
			# The ordinary spell is cast from a copy without a rune, if there is one.
			var spare: bool = not rune.is_empty() and range(hero.hand.size()).any(func(other: int) -> bool:
				return hero.hand[other] == card and (s as ELAllodsDuel).rune_at(side, other).is_empty() and not (ctx.restricted and int(hero.hand_slots[other]) >= 0) and s.hand_uses(side, other) != 0)
			for move: Dictionary in s.island_commands(i):
				if spare and int(move.power) == 0: continue
				var priority := (s as ELAllodsDuel).cast_priority(move)
				move.card = card
				_add(line, move, priority, MOVE_CAST)
			continue
		if not rune.is_empty():
			for move: Dictionary in s.island_commands(i):
				if int(move.power) == 0: continue
				move.card = card
				_add(line, move, _spell_prior(ctx, s, side, card, int(move.target), int(move.grave), 0), MOVE_CAST)
		if s.cost(card) > s.available_mana(side): continue
		if not s.phase_allows(card): continue
		if card == "STSI":
			var prior := _stasis_prior(s, side, card)
			_add(line, {"kind": "cast", "index": i, "card": card, "target": -1, "grave": -1, "power": 0}, prior, MOVE_CAST)
			continue
		var rule := ELCatalog.rule(s.profile, card)
		if rule.is_empty(): continue
		var effect := String(rule.get("effect", ""))
		var powers: Array[int] = [0]
		if s.variable_power(card):
			powers = []
			if rule.get("x_source") == "health":
				for x in s.maximum_power(card) + 1: powers.append(x)
			else:
				for x in range(s.maximum_power(card), -1, -1): powers.append(x)
		var targets: Array[int] = [-1]
		if s.target_kind(card) != "none": targets = _ordered(s, s.valid_targets(card))
		var wave_powers := _wave_powers(s, card, side) if ctx.smart and effect == "wave" and powers.size() > 1 else {}
		for power: int in powers:
			for target: int in targets:
				for grave: int in _spell_choices(s, card, effect, target):
					var prior := _spell_prior(ctx, s, side, card, target, grave, power)
					if wave_powers.has(power): prior = maxf(prior, 0.75)
					_add(line, {"kind": "cast", "index": i, "card": card, "target": target, "grave": grave, "power": power}, prior, MOVE_CAST)

static func _spell_choices(s: ELDuel, card: String, effect: String, target: int) -> Array:
	match effect:
		"exchange", "pale_revival": return s.valid_grave_targets(card)
		"reanimate", "repair": return s.valid_grave_targets(card, target)
		"dispel", "trade": return s.valid_enchantment_targets(card, target)
		"swap": return s.swap_targets(card, target)
	return [-1]

## Heroes first, then creatures in play order.
static func _ordered(s: ELDuel, ids: Array) -> Array[int]:
	var result: Array[int] = []
	for id: int in [0, 1]:
		if ids.has(id): result.append(id)
	for id: int in s.creatures:
		if ids.has(id): result.append(id)
	return result

static func _artifacts(ctx: Context, line: Line, s: ELDuel, side: int) -> void:
	var items: Array = s.heroes[side].get("artifacts", [])
	for index in items.size():
		if not s.artifact_error(side, index).is_empty(): continue
		var item: Dictionary = items[index]
		var rule := s.artifact_rule(item)
		var ability := {"key": "artifact:%d" % index, "target": rule.get("target", "none"), "card": item.spell}
		for args: Array in _arguments(s, side, ability):
			if rule.get("target", "none") != "none" and ELCatalog.ARTIFACT_EFFECTS.has(item.spell) and not s.artifact_target_error(side, item.spell, args[0], args[1]).is_empty(): continue
			var prior := _spell_prior(ctx, s, side, String(item.spell), int(args[0]), int(args[1]), 0)
			_add(line, {"kind": "ability", "id": side, "key": ability.key, "target": args[0], "choice": args[1], "amount": -1}, prior, MOVE_CAST)

# --- Abilities -----------------------------------------------------------------

static func _ability_moves(ctx: Context, line: Line, s: ELDuel, side: int, id: int, ability: Dictionary) -> void:
	if s is ELAllodsDuel and ability.key in ["island_bow","island_bolt"]:
		for enemy: Dictionary in s.army(1-side):
			if not s._first_creature_target_error(id,ability,enemy.id).is_empty(): continue
			_add(line, {"kind":"ability","id":id,"key":ability.key,"target":enemy.id,"choice":-1,"amount":-1},
				0.96 if enemy.toughness-enemy.damage<=2 else 0.3, MOVE_ABILITY)
		return
	if ctx.smart and ability.key == "tap_race":
		var races := {}
		for enemy: Dictionary in s.army(1 - side):
			var race := s.race(enemy.id)
			if races.has(race) or not s._first_creature_target_error(id, ability, enemy.id).is_empty(): continue
			var price := s._tap_race_price(1 - side, enemy.id)
			if price <= 0 or price > s.available_mana(side): continue
			races[race] = true
			_add(line, {"kind": "ability", "id": id, "key": ability.key, "target": enemy.id, "choice": -1, "amount": -1}, 0.75, MOVE_ABILITY)
		return
	var card := String(ability.get("card", s.creatures[id].card if s.creatures.has(id) else ""))
	if id < 2:
		for e: Dictionary in s.heroes[id].enchantments:
			if e.id == ability.get("enchantment", -1): card = e.card
	for args: Array in _arguments(s, id, ability):
		var prior := _ability_prior(ctx, s, side, id, card, ability, args)
		_add(line, {"kind": "ability", "id": id, "key": ability.key, "target": args[0], "choice": args[1], "amount": args[2]}, prior, MOVE_ABILITY)

## [target, choice, amount] candidates for an ability or artifact.
static func _arguments(s: ELDuel, id: int, ability: Dictionary) -> Array:
	var key := String(ability.key)
	var effect := String(ability.get("effect", key))
	var side := int(s.entity(id).get("owner", id)) if id >= 2 else id
	var targets: Array = []
	match String(ability.get("target", "none")):
		"hero": targets = [[0, -1], [1, -1]]
		"creature":
			for c: int in s.creatures: targets.append([c, -1])
		"any":
			targets = [[0, -1], [1, -1]]
			for c: int in s.creatures: targets.append([c, -1])
		"enchantment":
			for holder: int in [0, 1] + s.creatures.keys():
				for e: Dictionary in s.entity(holder).get("enchantments", []): targets.append([holder, int(e.id)])
		"grave":
			for owner in [0, 1]:
				var indexes: Array = s.grave_ability_targets(id, key, owner)
				if key.begins_with("artifact:") and owner == side and indexes.is_empty():
					for index in s.heroes[side].grave.size():
						if s.profile.table("CombatCreatures").has(s.heroes[side].grave[index]): indexes.append(index)
				for index: int in indexes: targets.append([owner, index])
		_: targets = [[-1, -1]]
	var second := String(ability.get("second", "creature" if effect == "combine" else ""))
	if not second.is_empty():
		var paired: Array = []
		for t: Array in targets:
			var others: Array = ([0, 1] if second == "any" else []) + s.creatures.keys()
			for other: int in others:
				if other != t[0]: paired.append([t[0], other])
		targets = paired
	var amounts: Array = [-1]
	if ability.get("variable", false):
		amounts = []
		for x in range(s.available_mana(side), int(ability.get("minimum", 0)) - 1, -1): amounts.append(x)
	var result: Array = []
	for amount: int in amounts:
		for t: Array in targets: result.append([t[0], t[1], amount])
	return result

## Ability priorities: 0.75 unless the ability names its own rule.
static func _ability_prior(ctx: Context, s: ELDuel, side: int, id: int, card: String, ability: Dictionary, args: Array) -> float:
	var key := String(ability.key).get_slice(":", 0)
	var target := int(args[0])
	match key:
		"spores":
			# The second game's carnivorous fingus needs power and caps its priority.
			if ctx.second and card == "CAFG":
				if int(s.creatures[id].power) <= 0: return 0.0
				return minf(0.35, _side_check(s, side, 0xa, target, -1))
			return _side_check(s, side, 0xa, target, -1)
		"fireball", "sting", "gaze", "hunt":
			return _side_check(s, side, 0xa, target, -1)
		"tap_target", "tap_race":
			if s.creatures.has(target) and (s.creatures[target].resting or s.creatures[target].sick): return 0.0
			return _side_check(s, side, 0xa, target, -1)
		"energize":
			return _side_check(s, side, 5, target, -1)
		"dispel", "disenchant":
			return _side_check(s, side, 0x10, target, int(args[1]))
		"orc_rite":
			# Update 1.03's rite costs a channel: kept for a hero with channels to spare.
			if int(s.heroes[side].channels) < 3: return 0.0
			return _side_check(s, side, 0x10, target, int(args[1])) * 0.5
		"siphon":
			var c: Dictionary = s.creatures[id]
			return 0.5 if not c.resting and not c.sick and not s.attacks.has(id) and int(s.heroes[1 - side].mana) > 0 else 0.0
		"sacrifice":
			# Cutter, razor and sawer men: both games price the battle's first
			# creature (object 2) rather than the chosen victim, so every victim ties
			# and nothing is offered once that creature is gone. The original
			# opponent keeps that; the smarter player prices the victim it
			# chose. The hero's Sacrifice keeps the default.
			if id >= 2 and SACRIFICE_PRIOR.has(card):
				var priced := target if ctx.smart else 2
				if not s.creatures.has(priced): return 0.0
				var victim: Dictionary = s.creatures[priced]
				var value := float(SACRIFICE_PRIOR[card]) - 0.1 * float(s.cost(victim.card))
				if not victim.resting and not victim.sick: value -= 0.1
				return maxf(value, 0.0) if ctx.second else value
		"rebirth", "second_birth", "repair":
			# Dearer creatures first; a second birth needs the printed cost in ether.
			var grave: Array = s.heroes[target].grave
			var index := int(args[1])
			if index < 0 or index >= grave.size(): return 0.0
			var mana := int(s.heroes[side].mana)
			if key == "second_birth" and mana < _printed_cost(s, grave[index]): return 0.0
			var price := s.cost(grave[index])
			return minf(0.9, (0.71 if key == "repair" and mana < price else 0.75) + 0.1 * float(price))
		"plague":
			# Usable on an empty graveyard too, but that only wastes the ether.
			if target in [0, 1] and s.heroes[target].grave.is_empty(): return 0.0
	if not ctx.second: return 0.75
	match key:
		"slay", "breath", "wall_break": return 0.5
		"dissipate", "cruel": return 0.0
		"illusion": return 0.5 if s.heroes[side].hand.size() >= 3 else 0.0
		"spirit_lock": return 0.45 if int(s.heroes[side].mana) < 7 else 0.0
		"lava_power":
			var mana := int(s.heroes[side].mana)
			if int(args[2]) == mana: return 0.45
			return 0.75 if mana >= 4 and int(args[2]) == mana - 1 else 0.0
		"hellfire_health":
			var mana := int(s.heroes[side].mana)
			if int(args[2]) == mana: return 0.5
			return 0.75 if mana >= 6 and int(args[2]) == mana - 3 else 0.0
		"burnout": return 0.7 if int(args[1]) < 2 else 0.5
		"channel_ether": return 0.45
		"pale_devour": return _side_check(s, side, 0xa, target, -1)
		"mystic": return 0.75 if card == "OUE1" else 0.0
		"stone_rain":
			for c: Dictionary in s.army(1 - side):
				if not s.in_plane(c.id) and not s.has_flag(c.id, "NoAffect"): return 0.75
			return 0.0
	return 0.75

## The shared side test of spells and abilities: 0.75 when the target suits
## the flags (see SPELL_SIDES), else 0.
static func _side_check(s: ELDuel, side: int, flags: int, target: int, choice: int) -> float:
	return 0.75 if _sides_ok(s, side, flags, target, choice, true) else 0.0

static func _sides_ok(s: ELDuel, side: int, flags: int, target: int, choice: int, second: bool) -> bool:
	if flags & 0xf and target >= 0:
		if target < 2:
			# The first game's test reads only the creature requirements, which
			# a hero target never meets.
			if not second: return not bool(flags & 3)
			if target == side and flags & 8: return false
			if target != side and flags & 4: return false
		elif s.creatures.has(target):
			var owner := int(s.creatures[target].owner)
			if owner != side and flags & 1: return false
			if owner == side and flags & 2: return false
		else: return false
	if flags & 0x50 and choice >= 0:
		var holder := s.find_enchantment(choice)
		if holder >= 0:
			var e := s._enchantment_by_id(holder, choice)
			if int(e.get("owner", s.entity(holder).get("owner", holder))) == side: return false
	return true

# --- Spell priorities -------------------------------------------------------------

static func _spell_prior(ctx: Context, s: ELDuel, side: int, card: String, target: int, choice: int, x: int) -> float:
	var flags := int(SPELL_SIDES[ctx.edition].get(card, 0))
	match card:
		"COMT": return _comet_prior(ctx, s, side, target, x)
		"CHNL", "CTST", "ERQA", "FRST", "SNOV", "TPLF", "WNFL":
			return 0.0 if x == 0 else 0.5
		"HEAL":
			if not ctx.second: return 0.0 if x == 0 else 0.5
		"ZAPP", "DSIG":
			var amount := 1000000 if card == "DSIG" else s.effect_amount(ELBattleBoons.rule(s, side, card))
			if target < 2:
				if target == side or target < 0: return 0.0
				return 1.0 if amount >= int(s.heroes[target].health) else 0.5
			if not s.creatures.has(target) or int(s.creatures[target].owner) == side: return 0.0
			var c: Dictionary = s.creatures[target]
			return (0.74 if amount >= int(c.toughness) - int(c.damage) else 0.24) + float(_worth(s, c.card)) * 0.01
		"BLSS", "WNBL":
			if s.creatures.has(target):
				var c: Dictionary = s.creatures[target]
				if c.resting or c.sick or s.has_flag(target, "NoAttack"): return 0.0
		"PSBR", "SHFR":
			if not s.creatures.has(target) or int(s.creatures[target].owner) != side: return 0.0
			return 0.5 if x > (3 if card == "PSBR" else 4) else 0.0
		"FRWN": return 0.5 if x >= 2 else 0.0
		"ENBR", "LFGR", "STSK":
			if ctx.second: return 0.5 if target >= 0 and target < 2 and _sides_ok(s, side, flags, target, choice, true) else 0.0
		"ASLT": return _assault_prior(s, side)
		"RDRS":
			if choice < 0 or choice >= s.heroes[side].grave.size(): return 0.0
			return minf(0.9, 0.1 * float(_printed_cost(s, s.heroes[side].grave[choice])) + 0.75)
		"OFLX": return _outer_flux_prior(s, side)
	return 0.5 if _sides_ok(s, side, flags, target, choice, ctx.second) else 0.0

static func _printed_cost(s: ELDuel, card: String) -> int:
	return int(s.profile.table("CombatSpells").get(card, {}).get("Cost", 0))

## Damage needed to reach the target's remaining health, or consume one
## Lifeguard. Other effects such as regeneration still resolve in the duel.
static func _damage_threshold(s: ELDuel, target: int) -> int:
	var barrier := s.barrier_reduction(target)
	if s._enchantment_count(target, "LFGR") > 0:
		return 1 if target >= 2 and s.second_battle() else barrier + 1
	if target < 2: return barrier + int(s.heroes[target].health)
	var unit: Dictionary = s.creatures[target]
	return barrier + int(unit.toughness) - int(unit.damage)

## Prioritise exact hits on enemies that also preserve every ally the wave reaches.
static func _wave_powers(s: ELDuel, card: String, side: int) -> Dictionary:
	var powers := {}
	var ally_limit := 0x7fffffff
	for target in s.damage_targets(card, side):
		if target >= 2 and (s.has_flag(target, "NoAffect") or s.in_plane(target)): continue
		var needed := _damage_threshold(s, target)
		var owner := target if target < 2 else int(s.creatures[target].owner)
		if owner == side: ally_limit = mini(ally_limit, needed)
		else: powers[needed] = true
	for power: int in powers.keys():
		if power >= ally_limit: powers.erase(power)
	return powers

## Value exact damage to creatures, including the ether needed to strip a ward.
static func _comet_prior(ctx: Context, s: ELDuel, side: int, target: int, x: int) -> float:
	if target < 0: return 0.0
	if target < 2:
		if target == side: return 0.0
		if ctx.smart and s._enchantment_count(target, "LFGR") > 0:
			return 0.75 if x == _damage_threshold(s, target) else 0.0
		if ctx.smart: x -= s.barrier_reduction(target)
		var health := int(s.heroes[target].health)
		if health == x: return 1.0
		if ctx.second:
			if health < x: return 0.95
			return minf(0.9, float(x) * 0.025 + 0.4) if x > 4 else 0.0
		# The first game ranks a wounding blast above overkill.
		if health > x: return 0.95
		return minf(0.9, float(x) * 0.025 + (0.3 if x < 5 else 0.4))
	if not s.creatures.has(target) or int(s.creatures[target].owner) == side: return 0.0
	var c: Dictionary = s.creatures[target]
	var needed := _damage_threshold(s, target) if ctx.smart else int(c.toughness) - int(c.damage)
	if x != needed: return 0.0
	return minf(0.95, float(_worth(s, c.card)) * 0.05 + 0.4)

## Printed cost, plus one for a rare card and two for a unique one.
static func _worth(s: ELDuel, card: String) -> int:
	var worth := _printed_cost(s, card)
	match String(s.profile.table("CombatSpells").get(card, {}).get("Rarity", "")):
		"Rare": worth += 1
		"Unique": worth += 2
	return worth

## A whole-army boost: enough ready attackers against those still resting.
static func _assault_prior(s: ELDuel, side: int) -> float:
	var ready := 0
	var waiting := 0
	var resting := 0
	for c: Dictionary in s.army(side):
		if s.has_flag(c.id, "NoAttack"): continue
		if not c.resting and not c.sick: ready += 1
		elif c.sick or not s.has_flag(c.id, "NoUntap"):
			waiting += 1
			if c.resting: resting += 1
	return 0.5 if ready != 0 and (ready > 2 or waiting * 3 - resting <= ready * 3) else 0.0

## Worth casting when a pale enemy is no tougher than the caster's army is large.
static func _outer_flux_prior(s: ELDuel, side: int) -> float:
	var count := s.army(side).size()
	if count == 0: return 0.0
	for c: Dictionary in s.army(1 - side):
		if s.in_plane(c.id) and int(c.toughness) <= count: return 0.5
	return 0.0

## Stasis pays off with a larger army and spare ether.
static func _stasis_prior(s: ELDuel, side: int, card: String) -> float:
	var mana := int(s.heroes[side].mana)
	var price := s.cost(card)
	if mana < price + 6: return 0.0
	var lead := float(s.army(side).size() - s.army(1 - side).size()) - float(s.heroes[1 - side].mana) * 0.5
	return clampf(lead * float((mana - price) >> 1) * 0.033, 0.0, 0.95)

## A lone attacker's priority from its cost, evasion and the enemy's ready blockers.
static func _attack_prior(s: ELDuel, c: Dictionary) -> float:
	var power := int(c.power)
	if power == 0: return 0.0
	var worth := float(_printed_cost(s, c.card)) * 0.01
	if s.has_flag(c.id, "UB"): return minf(0.95, worth + 0.84)
	var total := 0
	var largest := 0
	var any_ready := false
	var flier := false
	var wall := false
	for e: Dictionary in s.army(1 - int(c.owner)):
		if e.resting or e.sick: continue
		var left := int(e.toughness) - int(e.damage)
		total += left
		largest = maxi(largest, left)
		any_ready = true
		if s.has_flag(e.id, "Fly"): flier = true
		if s.race(e.id) == "Wall": wall = true
	if not any_ready: return minf(0.95, worth + 0.79)
	if s.has_flag(c.id, "Fly") and not flier: return minf(0.95, worth + 0.79)
	if _elusive(s, c) and not wall: return minf(0.95, worth + 0.79)
	if total < power: return minf(0.95, worth + 0.69)
	if largest < power: return minf(0.95, worth + 0.59)
	return minf(0.95, float(power) * 0.025 + 0.3 - worth)

static func _elusive(s: ELDuel, c: Dictionary) -> bool:
	return c.card in ELCatalog.WALL_BLOCKED or s.has_flag(c.id, "Elusive")

# --- Attack and block plans --------------------------------------------------------

## Every free creature with power attacks. The second game moves each new best
## lone-attack priority to the front; the first game keeps army order
## (EL1 walks the army list without scoring).
static func _attack_plan(ctx: Context, line: Line, s: ELDuel) -> bool:
	var order: Array[int] = []
	var idle: Array[int] = []
	var top := 0.0
	for c: Dictionary in s.army(s.active_side()):
		if not _free(s, c): continue
		if int(c.power) <= 0:
			if ctx.smart: idle.append(int(c.id))
			continue
		if not ctx.second:
			order.append(int(c.id))
			continue
		var score := _attack_prior(s, c)
		if score > top:
			top = score
			order.push_front(int(c.id))
		else: order.append(int(c.id))
	return _send_attackers(line, s, order, ctx.smart, idle)

static func _block_plan(ctx: Context, line: Line, s: ELDuel) -> bool:
	if s.attacks.is_empty(): return false
	if line.command.get("replan", false): return _block_replan(ctx, line, s)
	line.used += 2
	match int(line.command.plan):
		0x200:
			_block_smallest(line, s)
			if ctx.smart: _absorb_trample(line, s)
		0x400: _block_scored(line, s, 2)
		0x800: _block_scored(line, s, 3)
		0x1000: _block_scored(line, s, 4)
	return not line.sent.is_empty()

## Cover the other attackers first. A single block can still let
## lethal damage through, even with several unused defenders.
static func _absorb_trample(line: Line, s: ELDuel) -> void:
	for id: int in s.attacks:
		if not s.has_flag(id, "Trample") or not s.blocks.values().has(id): continue
		var remaining := int(s.creatures[id].power)
		for blocker: int in s.blocks:
			if s.blocks[blocker] == id:
				var unit: Dictionary = s.creatures[blocker]
				remaining -= maxi(0, unit.toughness - unit.damage) + 2 * s._enchantment_count(blocker, "STSK")
		while remaining > 0:
			var best := -1
			var absorbed := 0
			for unit: Dictionary in s.army(s.active_side()):
				if not _free(s, unit) or not _can_block(s, id, unit.id): continue
				var capacity := maxi(0, unit.toughness - unit.damage) + 2 * s._enchantment_count(unit.id, "STSK")
				if (capacity > absorbed and absorbed < remaining) or (capacity >= remaining and capacity < absorbed):
					best = unit.id
					absorbed = capacity
			if best < 0 or not _block_now(line, s, best, id): break
			remaining -= absorbed

## A block plan made with every blocker free (`replan`): the plan is drawn
## up on a copy with the blocks lifted, then set here by lifting, moving or
## adding only the blocks that differ from it. False when nothing changes.
static func _block_replan(ctx: Context, line: Line, s: ELDuel) -> bool:
	var scratch := s.search_copy()
	for blocker: int in s.blocks.keys():
		scratch.assign_block(blocker, int(s.blocks[blocker]))
	var drawn := Line.new()
	drawn.command = {"kind": "block_plan", "plan": line.command.plan}
	_block_plan(ctx, drawn, scratch)
	var wanted: Dictionary = scratch.blocks.duplicate()
	if scratch.scripts != null and scratch.scripts.search_only: scratch.scripts.close()
	line.used += drawn.used
	for blocker: int in s.blocks.keys():
		if not wanted.has(blocker): _block_now(line, s, blocker, int(s.blocks[blocker]))
		elif int(wanted[blocker]) != int(s.blocks[blocker]): _block_now(line, s, blocker, int(wanted[blocker]))
	for blocker: int in wanted:
		if int(s.blocks.get(blocker, -1)) != int(wanted[blocker]): _block_now(line, s, blocker, int(wanted[blocker]))
	return not line.sent.is_empty()

static func _block_now(line: Line, s: ELDuel, blocker: int, attacker: int) -> bool:
	line.used += 1
	var ok := s.assign_block(blocker, attacker)
	if ok:
		line.steps.append({"kind": "block", "id": blocker, "target": attacker})
		if line.sent.is_empty(): line.sent = line.steps[0]
	return ok

static func _can_block(s: ELDuel, attacker: int, blocker: int) -> bool:
	return s.block_problem(blocker, attacker).is_empty()

## Strongest attackers first: the least tough blocker that can stop each, or
## the toughest one against trample. Unblockable attackers are left alone.
static func _block_smallest(line: Line, s: ELDuel, uncovered_only := false) -> void:
	var blockers: Array[Dictionary] = []
	for c: Dictionary in s.army(s.active_side()):
		if _free(s, c): blockers.append(c)
	blockers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.toughness) < int(b.toughness))
	var attackers: Array[Dictionary] = []
	for id: int in s.attacks:
		if s.creatures.has(id): attackers.append(s.creatures[id])
	# Descending power; equal powers keep the later attacker first.
	attackers.reverse()
	attackers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.power) > int(b.power))
	for a: Dictionary in attackers:
		if blockers.is_empty(): break
		if uncovered_only and s.blocks.values().has(a.id): continue
		if s.has_flag(a.id, "UB"): continue
		var order := blockers.duplicate()
		if s.has_flag(a.id, "Trample"): order.reverse()
		for b: Dictionary in order:
			if not _can_block(s, a.id, b.id): continue
			if _block_now(line, s, b.id, a.id):
				blockers.erase(b)
				break

## An attacker's fight so far: power still to absorb, toughness left, blockers
## and whether it is stopped.
static func _fight(s: ELDuel, a: Dictionary) -> Dictionary:
	return {"id": int(a.id), "power": int(a.power), "toughness": int(a.toughness), "count": 0, "stopped": false}

static func _with_blocker(s: ELDuel, f: Dictionary, b: Dictionary) -> void:
	if not s.has_flag(f.id, "FS") and s.has_flag(b.id, "FS") and f.toughness <= int(b.power):
		f.power = -1
		f.toughness = 0
		f.stopped = true
	else:
		f.power -= int(b.toughness)
		if f.power < 0:
			f.power = -1
			f.toughness -= int(b.power)
			f.stopped = true
		elif not (s.has_flag(f.id, "Trample") and f.power > 0):
			f.stopped = true
	f.count += 1

## Scored block plans: 2 stops each attacker with one blocker that survives or
## kills it; 3 gangs up while the blockers can still kill; 4 gangs up only
## when the attacker dies.
static func _block_scored(line: Line, s: ELDuel, plan: int, tough_first := false, weak_first := false) -> void:
	var side := s.active_side()
	var fights: Array[Dictionary] = []
	for id: int in s.attacks:
		if not s.creatures.has(id): continue
		var f := _fight(s, s.creatures[id])
		for blocker: int in s.blocks:
			if int(s.blocks[blocker]) == id and s.creatures.has(blocker): _with_blocker(s, f, s.creatures[blocker])
		if f.toughness > 0 and (plan != 2 or f.power > 0): fights.append(f)
	var free: Array[Dictionary] = []
	for c: Dictionary in s.army(side):
		if _free(s, c): free.append(c)
	while not fights.is_empty() and not free.is_empty():
		var at := 0
		for i in fights.size():
			if weak_first:
				if int(fights[i].power) < int(fights[at].power): at = i
			elif int(fights[i].power) > int(fights[at].power): at = i
		var f: Dictionary = fights[at]
		fights.remove_at(at)
		if plan == 2 and f.stopped: continue
		var candidates: Array[Dictionary] = []
		for b: Dictionary in free:
			if _can_block(s, f.id, b.id): candidates.append(b)
		if candidates.is_empty(): continue
		var chosen: Array[Dictionary] = []
		while not candidates.is_empty() and (f.count == 0 if plan == 2 else f.toughness > 0):
			var best := -1e6
			var pick: Dictionary = {}
			for b: Dictionary in candidates:
				var trial := f.duplicate()
				var score := -1e6
				if plan == 2:
					_with_blocker(s, trial, b)
					if trial.toughness < 1: score = 3000.0 - float(b.power) * 1.5 - float(b.toughness)
					elif trial.power < 0 and weak_first:
						# Swarm bonuses can disappear with the first casualty.
						# Prefer a blocker with health to spare.
						score = 2000.0 + float(b.toughness) - float(b.damage)
					elif trial.power < 0: score = 2000.0 - float(b.power) * 1.5 - float(b.toughness) - (2.5 if s.has_flag(b.id, "FS") else 0.0)
				else:
					if not (f.power > 0 or int(b.power) > 0): continue
					_with_blocker(s, trial, b)
					if plan == 3 and not (trial.count < 2 or trial.power < 0): continue
					if trial.toughness < 1: score = 3000.0 - float(b.power) * 1.5 - float(b.toughness)
					else:
						if trial.power < 0: score = 2000.0 + float(b.power) * 1.5 - float(b.toughness)
						elif trial.power == 0: score = 1000.0 - float(b.power) * 1.5 - float(b.toughness)
						else: score = float(b.toughness) - float(b.power) * 1.5
						if s.has_flag(b.id, "FS"): score -= 2.5
				if tough_first and f.count == 0:
					score = float(b.toughness) - float(b.damage)
				if score > best:
					best = score
					pick = b
			if pick.is_empty(): break
			_with_blocker(s, f, pick)
			chosen.append(pick)
			candidates.erase(pick)
		if plan == 4 and f.toughness > 0: continue
		for b: Dictionary in chosen:
			if not _block_now(line, s, b.id, f.id): return
			free.erase(b)

# --- Evaluation ----------------------------------------------------------------

## A finished line counts its length against it; otherwise the position is
## blended with the one after the side to act passes its phase.
static func _leaf(ctx: Context, line: Line, s: ELDuel) -> float:
	var key := PackedByteArray()
	if ctx.smart and s.phase != ELDuel.Phase.FINISHED and s.scripts == null and not s.scripts_in_combat():
		# Preserve move and creature order, rune origins, the RNG and any
		# fractional specialisation credit that can affect the next phase.
		key = var_to_bytes([_place(s), line.depth, s.expected_specs, s.fair_specs, s.spec_expect, s.spec_credit])
		if ctx.leaf_scores.has(key):
			ctx.leaf_hits += 1
			return float(ctx.leaf_scores[key])
	var now := side_value(ctx, s, ctx.ai) - side_value(ctx, s, 1 - ctx.ai) + float(line.depth) * ctx.w[1]
	if s.phase == ELDuel.Phase.FINISHED: return now - float(line.depth)
	var after := s.search_copy()
	after.end_phase()
	ctx.positions += 1
	var later := side_value(ctx, after, ctx.ai) - side_value(ctx, after, 1 - ctx.ai)
	var blend := 0.001 if after.phase == ELDuel.Phase.FINISHED else ctx.w[0]
	var value := blend * later + (1.0 - blend) * now - _threat(ctx, s)
	if ctx.brain_turns > 0 and s.phase == ELDuel.Phase.ATTACK:
		# What the fighting of the coming turns adds to or takes from the line.
		var answer := ELCombatBrain.ask(ctx, s, ctx.brain_turns, smart_brain_budget, false)
		if not answer.is_empty():
			if answer.status != 0: value += float(answer.status) * maxf(smart_forced - smart_forced_step * float(int(answer.turns) - 1), smart_forced * 0.5)
			elif answer.value > 0.0: value += float(answer.value) * smart_later
			else: value += float(answer.value)
	if not key.is_empty() and not _late(ctx): ctx.leaf_scores[key] = value
	return value

## Remake option: what the opponent's attack would cost when the computer has
## just ended its own turn. Every creature that can attack does; the
## computer's ready creatures each stop one attacker, the strongest first.
static func _threat(ctx: Context, s: ELDuel) -> float:
	if ctx.threat <= 0.0 and ctx.lethal <= 0.0: return 0.0
	if s.phase != ELDuel.Phase.ATTACK or s.attacker == ctx.ai: return 0.0
	var through := incoming(s)
	if through <= 0: return 0.0
	if through >= int(s.heroes[ctx.ai].health): return ctx.lethal + float(through) * ctx.threat * ctx.w[2]
	return float(through) * ctx.threat * ctx.w[2]

## Damage the defending hero would take from an attack by every creature of
## the side to move, after the defender's ready creatures block to spare it.
static func incoming(s: ELDuel) -> int:
	var foe := s.attacker
	var attackers: Array[Dictionary] = []
	for c: Dictionary in s.army(foe):
		if int(c.power) > 0 and s.can_attack(c.id): attackers.append(c)
	if attackers.is_empty(): return 0
	attackers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.power) > int(b.power))
	# An attack tax leaves only the attackers the hero's ether pays for.
	var tax := s.attack_cost(int(attackers[0].id))
	if tax > 0: attackers.resize(mini(attackers.size(), s.available_mana(foe) / tax))
	# Ground creatures block first, keeping flyers and walls for what only they stop.
	var ground: Array[Dictionary] = []
	var flying: Array[Dictionary] = []
	var walls: Array[Dictionary] = []
	for c: Dictionary in s.army(1 - foe):
		if c.resting or c.sick or s.in_plane(c.id): continue
		if s.race(c.id) == "Wall": walls.append(c)
		elif s.has_flag(c.id, "Fly"): flying.append(c)
		else: ground.append(c)
	var through := 0
	for a: Dictionary in attackers:
		var power := int(a.power)
		if s.has_flag(a.id, "UB"):
			through += power
			continue
		var pools: Array = [walls] if _elusive(s, a) else ([flying] if s.has_flag(a.id, "Fly") else [ground, walls, flying])
		var blocker := {}
		for pool: Array in pools:
			if pool.is_empty(): continue
			if not s.has_flag(a.id, "Trample"):
				blocker = pool.pop_back()
				break
			# The toughest blocker soaks up the most of a trampler.
			var at := 0
			for i in pool.size():
				if int(pool[i].toughness) > int(pool[at].toughness): at = i
			if blocker.is_empty() or int(pool[at].toughness) > int(blocker.toughness):
				blocker = pool[at]
		if blocker.is_empty():
			through += power
		elif s.has_flag(a.id, "Trample"):
			for pool: Array in pools: pool.erase(blocker)
			through += maxi(0, power - int(blocker.toughness))
	return through

## One side's position worth: army, health, hand, channels and enchantments.
## The chance `side` goes on to win, from the worth the search reads in the
## position. Fitted to the turns of some 3800 computer-vs-computer duels: a
## hero 26 ahead in the first game won nine in ten, one 36 behind one in five,
## and over a whole duel the curve names the winner about three turns in four.
const ODDS := {"el1": [0.0368, -2.25], "el2": [0.0404, -1.83]}

static func win_chance(ctx: Context, s: ELDuel, side: int) -> float:
	return worth_chance(ctx.edition, side_value(ctx, s, side) - side_value(ctx, s, 1 - side))

## The chance to win of a side that stands `worth` ahead. The fitted curve
## is read from both sides and averaged, so that the two heroes' chances in
## one position come to one between them (an even position is an even
## chance): the curve alone, shifted by its fitted offset, gave each of two
## level heroes more than half.
static func worth_chance(edition: String, worth: float) -> float:
	return 0.5 * (_fitted_chance(edition, worth) + 1.0 - _fitted_chance(edition, -worth))

static func _fitted_chance(edition: String, worth: float) -> float:
	var odds: Array = ODDS.get(edition, ODDS.el1)
	return 1.0 / (1.0 + exp(clampf(-float(odds[0]) * (worth - float(odds[1])), -30.0, 30.0)))

# --- One reading for the adviser, the estimate and the heroes' remarks ------------

## The chance to win of the side to act, from the worth the smarter player
## gives its own decision there: 1 / (1 + e^-(k * d + b)) with d the worth
## drawn in (`_drawn_in`), {edition: [k, b] of the attack phase, then of the
## defence}. Fitted to the phases of duels it played against itself
## (tools/duel_ai_odds.gd).
const READING_ODDS := {"el1": [[0.88, -0.04], [0.85, -0.16]], "el2": [[1.50, -0.09], [1.54, -0.24]]}
## A worth of this much is where the first points of a lead stop counting
## most: past it each further one tells less of who wins.
const READING_SCALE := 15.0
## What part of a decision's positions a reading made on the side takes.
const READING_SHARE := 16
## The positions of a reading made without the compiled engine where there is
## one thread for everything (the browser): the page stands still meanwhile.
static var reading_rules_budget := 375

static func _drawn_in(worth: float) -> float:
	return signf(worth) * log(1.0 + absf(worth) / READING_SCALE)

## The chance of the side to act in `phase` that gives its decision `worth`.
static func reading_chance(edition: String, phase: int, worth: float) -> float:
	var odds: Array = READING_ODDS.get(edition, READING_ODDS.el1)[1 if phase == ELDuel.Phase.DEFENCE else 0]
	return 1.0 / (1.0 + exp(-clampf(float(odds[0]) * _drawn_in(worth) + float(odds[1]), -30.0, 30.0)))

## A copy of `duel` and the request for reading it as the smarter player
## would play it for the side to act, whoever that is: {"position", "asked"}
## for `read`. Made on the main thread. The reading is made on the side: on
## one core, following and leaving no plan, and nothing of it is kept for the
## computer opponent, which plays as if it had not been made.
static func reading_of(duel: ELDuel) -> Dictionary:
	var position := duel.search_copy()
	var both: Array[int] = [0, 1]
	position.smart_sides = both
	position.search_identity = position.get_instance_id()
	return {"position": position, "asked": aside(position, ScriptTurns.of(duel) if smart_turns and not duel.searching else null)}

## The request for a reading made on the side, of a copy; `turns` what its
## battle scripts will do (ScriptTurns), null when the copy has been told.
static func aside(position: ELDuel, turns: Variant = null) -> Dictionary:
	var asked := request(position)
	asked.budget = maxi(1, engine_budget() / READING_SHARE)
	asked.follow = false
	asked.aside = true
	if not OS.has_feature("threads"): asked.rules_budget = reading_rules_budget
	asked.frame_worker_limit = 1
	if turns == null: asked.erase("turns")
	else: asked.turns = turns
	return asked

## What the smarter player would do in the position and what it makes of it:
## {"side", "command", "value" (its worth to that side), "far" (the phases
## read, 0 where the compiled engine did not), "chance" (that the side goes on
## to win)}; {} when the reading was dropped.
static func read(reading: Dictionary) -> Dictionary:
	var position: ELDuel = reading.position
	if position.phase == ELDuel.Phase.FINISHED: return {}
	var side := position.active_side()
	var stats := {"fresh": true}
	# Its time begins when it is read, however long ago it was asked for.
	var ms := int(reading.asked.ms)
	reading.asked.deadline_usec = Time.get_ticks_usec() + ms * 1000 if ms > 0 else 0
	var command := think(position, stats, false, reading.asked)
	if command.is_empty() or stats.get("status", "") == "cancelled": return {}
	if not stats.has("value") or stats.get("engine", "") in ["forced_pass", "burn_response"]:
		# Nothing was weighed: the worth is that of what the command leaves.
		var after := worth_after(position, [command], side, smart_engine_phases, reading.asked)
		if is_nan(after): return {}
		stats.value = after
	return {"side": side, "command": command, "value": float(stats.value), "far": int(stats.get("far", 0)), "chance": reading_chance(position.profile.id, position.phase, float(stats.value))}

## What the smarter player makes of the position for `side` after `commands`,
## read on to `far` phases from where they are given, so that two moves of one
## position are held against each other at the same moment. NAN when the rules
## refuse one of them.
static func worth_after(position: ELDuel, commands: Array, side: int, far: int, asked: Dictionary) -> float:
	var x := position.search_copy()
	var left := maxi(far, smart_engine_phases)
	for command: Dictionary in commands:
		var before := [x.phase, x.attacker]
		if not apply(x, command): return NAN
		if x.phase == ELDuel.Phase.FINISHED: break
		if before == [x.phase, x.attacker]: left -= 1 if command.kind == "end_phase" else 0
		else: left -= 2 if smart_engine_even and before[0] == ELDuel.Phase.ATTACK and x.phase == ELDuel.Phase.ATTACK else 1
	if x.phase == ELDuel.Phase.FINISHED:
		return 0.0 if x.winner < 0 else (1.0 if x.winner == side else -1.0) * (100000.0 if position.profile.id == "el2" else 10000.0)
	var value := NAN
	if bool(asked.engine) and ELCombatBrain.own_crowding(x, side).is_empty():
		var ctx := Context.new()
		ctx.ai = side
		ctx.edition = x.profile.id
		ctx.second = ctx.edition == "el2"
		ctx.smart = true
		for who in 2: ctx.health_anchor[who] = maxi(0, int(position.heroes[who].health) - HEALTH_ANCHOR)
		ctx.budget = int(asked.budget)
		ctx.w = chosen_weights(ctx.second)
		ctx.remember = true
		ctx.foe_health = smart_foe_health
		ctx.income = smart_income if ctx.second else 0.0
		ctx.brain_cards = smart_brain_cards
		ctx.frame_worker_limit = 1
		ctx.cancel = asked.get("cancel")
		ctx.revise = false
		ctx.reach = 0
		var found := ELCombatBrain.choose(ctx, x, maxi(1, left), ctx.budget, maxi(smart_engine_steps, smart_engine_steps * left / smart_engine_phases), smart_engine_width)
		if found.has("value"): value = float(found.value)
	if is_nan(value):
		# Without the engine the reading goes on from here as a decision.
		var stats := {"fresh": true}
		var mover := x.active_side()
		think(x, stats, false, aside(x))
		value = float(stats.get("value", 0.0)) * (1.0 if mover == side else -1.0)
	if x.scripts != null and x.scripts.search_only: x.scripts.close()
	return value

## A context that reads positions for `side` with the steady weights and
## nothing else of the remake's options.
static func plain_context(duel: ELDuel, side: int) -> Context:
	var ctx := Context.new()
	ctx.ai = side
	ctx.edition = duel.profile.id
	ctx.second = ctx.edition == "el2"
	ctx.w = steady_weights(ctx.second)
	ctx.budget = engine_budget()
	return ctx

## The smarter player weighs a hero of more health than this as if it had
## this much at the start of its think (and what the think's lines take from
## it, point for point): a hero of tens of thousands of health is harmed as
## readily as any, where the plain worth would sit at its top and every line
## would look alike (the originals' computer then just ends its turn).
const HEALTH_ANCHOR := 300

static func side_value(ctx: Context, s: ELDuel, side: int) -> float:
	if s.phase == ELDuel.Phase.FINISHED:
		var lost := s.winner != side
		if lost: return 0.0 if s.winner < 0 else -10.0 * float(s.turn_serial)
		return 100000.0 if ctx.second else 10000.0
	var w := ctx.w
	var hero: Dictionary = s.heroes[side]
	var value := 0.0
	if ctx.remember:
		# A creature's worth does not change while it stands as it is under the
		# same hero enchantments; the remake option keeps it for the think.
		var cards: Array = []
		for e: Dictionary in hero.enchantments: cards.append(e.card)
		var auras := cards.hash()
		for c: Dictionary in s.creatures.values():
			if int(c.owner) != side: continue
			var key := [c.hash(), auras].hash()
			var worth: Variant = ctx.worths.get(key)
			if worth == null:
				worth = creature_value(ctx, s, c)
				ctx.worths[key] = worth
			value += float(worth)
	else:
		for c: Dictionary in s.army(side): value += creature_value(ctx, s, c)
	var health := float(int(hero.health) - ctx.health_anchor[side])
	var channels := float(hero.channels)
	value += health * w[2] * (1.0 if side == ctx.ai else ctx.foe_health) + float(hero.hand.size()) * w[4]
	if ctx.second:
		var term := channels * w[3]
		if channels > 9.0: term = (channels - 9.0) * 0.5 + 5.0 * w[3] + 3.0
		elif channels > 5.0: term = (channels - 5.0) * 0.75 + 5.0 * w[3]
		var whole := int(term)
		if whole > 20: whole = int(float(whole - 20) * 0.2 + 20.0)
		value += float(whole) + minf(health, 5.0) * 0.3 + minf(health, 8.0) * 0.2 + minf(health, 12.0) * 0.1
	else:
		value += channels * w[3]
	value += _hero_enchantments(ctx, hero)
	if ctx.smart: value -= smart_engine_gift * float(s.channels_given[side])
	if s is ELAllodsDuel: value += s.delayed_worth(side)
	if ctx.income > 0.0: value += ctx.income * _income(s, side, hero)
	var top := 20000.0 if ctx.second else 2000.0
	# The original player's worth stops at the top: past it (a hero of some
	# 1,250 health in the first game) harming that hero is worth nothing, and
	# it plays as if every line ends alike. The smarter player's keeps rising,
	# ever more slowly, and stays below a won battle's even at the largest
	# health, so a hero of tens of thousands is still worth harming.
	if ctx.smart and value > top: return top + top * 0.2 * log(1.0 + (value - top) / (top * 0.2))
	return clampf(value, 0.0, top)

## Remake option (`smart_income`): what the hero's ether storms, breezes and
## vortex will bring on later turns.
static func _income(s: ELDuel, side: int, hero: Dictionary) -> float:
	var total := 0.0
	for c: Dictionary in s.creatures.values():
		for e: Dictionary in c.enchantments:
			if int(e.owner) != side: continue
			if e.card == "MNST": total += 2.5 + 0.05 * minf(float(c.toughness), 10.0)
			elif e.card == "MNBR": total += 2.0 + 0.05 * minf(float(c.toughness), 10.0)
	for e: Dictionary in hero.enchantments:
		if e.card != "MNVR" or int(e.owner) != side: continue
		var channels := int(hero.channels)
		var wanted := -channels
		for card: String in hero.hand: wanted += s.cost(card)
		total += 0.2 * float(clampi(wanted, 0, channels))
		break
	return total

## What a hero's own enchantments are worth (for the compiled engine).
## What each poison takes, and each use of what is used every turn does, as printed; one cast stronger is worth as much more.
const POISONS := {"WETX": 1, "STTX": 3, "ENVM": 2, "LSHE": 2, "FRBL": 2, "RNST": 2}

static func hero_enchantment_worth(ctx: Context, hero: Dictionary) -> float:
	return _hero_enchantments(ctx, hero)

static func _hero_enchantments(ctx: Context, hero: Dictionary) -> float:
	var each: Dictionary = EACH[ctx.edition]
	var kind: Dictionary = KIND[ctx.edition]
	var counts := {}
	var total := 0.0
	for e: Dictionary in hero.enchantments:
		total += float(each.get(e.card, 0.0)) * (1.0 + float(e.get("might", 0)) / float(POISONS.get(e.card, 1)))
		counts[e.card] = int(counts.get(e.card, 0)) + 1
	# Forests do not stack: the ancient forest replaces the others, the dark the dense.
	if counts.has("ANFR"):
		counts.erase("DRFR")
		counts.erase("DNFR")
	elif counts.has("DRFR"): counts.erase("DNFR")
	for card: String in counts:
		total += float(kind.get(card, 0.0))
		if ctx.second: total += _count_value(card, int(counts[card]), true)
	return total

static func _count_value(card: String, count: int, on_hero: bool) -> float:
	match card:
		"SPLK": return 1.5 if count == 1 else 2.5
		"BROT": return 1.5
		"OCRP": return -1.5
		"STSK", "ENBR": return float(count - 1) * 2.0 + 3.0 if on_hero else 0.0
	return 0.0

static func _flag_amount(s: ELDuel, c: Dictionary, name: String) -> int:
	var best := 0
	for flag: String in c.flags + c.get("granted", []):
		if flag == name: best = maxi(best, 1)
		elif flag.begins_with(name + "("): best = maxi(best, int(flag.trim_prefix(name + "(").trim_suffix(")")))
	return best

## A creature's worth from its current stats, keywords and readiness (damage
## does not count).
static func creature_value(ctx: Context, s: ELDuel, c: Dictionary) -> float:
	var w := ctx.w
	var id := int(c.id)
	var second := ctx.second
	var base := w[5] + float(c.toughness) * w[8]
	var bonus := 0.0
	var factor := 0.0
	var regeneration := s.regeneration_cost(id)
	if regeneration > 0 and not s.has_flag(id, "NoRegen"):
		if regeneration == 1: bonus += 0.5
		elif regeneration == 2: bonus += 0.1
	match String(s.profile.table("CombatSpells").get(c.card, {}).get("Rarity", "")):
		"Rare": bonus += 0.1
		"Unique": bonus += 0.2
	if s.has_flag(id, "Fly"):
		if second:
			factor = 0.1
			bonus += 0.6
		else: bonus += 0.1
	if s.has_flag(id, "FS"): bonus += 0.1
	if s.has_flag(id, "NoTarget"): bonus += 0.1
	if s.has_flag(id, "NoAffect"): bonus += 1.5
	if s.has_flag(id, "Destroy"): bonus += 0.1
	if second:
		if s.in_plane(id): bonus -= 0.3
		var skins := s._enchantment_count(id, "STSK")
		if skins > 0: bonus += minf(1.5, float(skins) * w[8] * 1.1)
		var barriers := s._enchantment_count(id, "ENBR")
		if barriers > 0: bonus += minf(2.5, float(barriers) * w[8])
		if s._enchantment_count(id, "LFGR") > 0: bonus += 1.5
		if c.card == "OSP1": bonus += 1.0
		elif c.card in ["OSP2", "OSP3"]: bonus += 2.0
	var resting: bool = c.resting
	if not s.has_flag(id, "NoAttack"):
		factor += w[6]
		if s.has_flag(id, "Trample"): factor += 0.05
		if s.has_flag(id, "Lifetap"):
			factor += 0.1
			bonus += 0.1
		if s.has_flag(id, "UB"):
			factor += 0.05
			bonus += 0.1
		bonus += float(_flag_amount(s, c, "Discard")) * 0.05
		if s.has_flag(id, "NSS"): bonus += 0.05
		if s.has_flag(id, "TeamAttack"): factor -= 0.3
		if s.has_flag(id, "Berserk"): bonus -= 0.1
		if resting: bonus -= 0.5
		elif c.sick: bonus -= 0.3
	else:
		factor += w[7]
		if resting: bonus -= 0.5
	var restless := s.has_flag(id, "Restless")
	if restless: bonus += 0.1
	if s.has_flag(id, "NoUntap"):
		if second and c.card in SELF_RESTING:
			base *= 0.8
			factor *= 0.8
			if bonus > 0.0: bonus *= 0.8
		elif not resting:
			if not restless: bonus -= 0.2
		else:
			base *= 0.5
			factor *= 0.5
			if bonus > 0.0: bonus *= 0.5
	var blocked := s._enchantment_count(id, "IRRT") + s._enchantment_count(id, "MDNS") + s._enchantment_count(id, "RDIS") > 0
	if not blocked:
		if second and c.card == "WNHR": bonus += 5.0
		elif second and s._enchantment_count(id, "OCRP") > 0: bonus -= 0.5
		elif second and String(s.profile.table("CombatSpells").get(c.card, {}).get("Color", "")) == "White":
			bonus += 0.1 * float(s.abilities(id).size())
	var power := float(c.power)
	var spores := power * 0.5 if second and c.card == "CAFG" else 0.0
	var value := maxf(power * factor + spores + bonus + base, 0.01)
	if second:
		var counts := {}
		for e: Dictionary in c.enchantments: counts[e.card] = int(counts.get(e.card, 0)) + 1
		for card: String in counts: value += _count_value(card, int(counts[card]), false)
	return value
