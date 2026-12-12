extends RefCounted
## Per-duel trade audit. Call begin/end around ELPracticeAI.send, then
## read summary()[side]. The stand-alone audit uses the same resolution
## checks to report examples with full saved positions.

var replay := {"raw_futile": 0, "raw_trade": 0, "raw_chump": 0, "expired": 0, "replaced": 0, "unverified": 0}
var _counts: Array[Dictionary] = [{"futile": 0, "trade": 0, "chump": 0}, {"futile": 0, "trade": 0, "chump": 0}]
var _turn := -1
var _sent := {}
var _played_since := false
var _declared := {}
var _before := {}
var _fight := {}
var _serial := 0
var _ready := []
var last_notes := {}

## send may retry a refused command. Read the actual command in end()
## and keep the pre-send position only while a fight is pending.
func begin(d: ELDuel, _command: Dictionary) -> void:
	last_notes = {}
	if _turn != d.turn_serial:
		_turn = d.turn_serial
		_sent = {}
		_played_since = false
		_declared = {}
	_serial = d.accepted_serial
	_before = {}
	_fight = {}
	if d.phase == ELDuel.Phase.ATTACK:
		_ready = []
		for c: Dictionary in d.army(1 - d.attacker):
			if d.ready(c.id): _ready.append(int(c.id))
		if not d.attacks.is_empty(): _before = {"state": d.snapshot()}
	elif d.phase == ELDuel.Phase.DEFENCE and not d.attacks.is_empty():
		# A block that repeats an earlier position can be retried as a
		# pass. Capture the old assignment before send can resolve it.
		_fight = fight_state(d)
		if not d.blocks.is_empty(): _before = {"state": d.snapshot()}

func end(d: ELDuel) -> void:
	if d.accepted_serial == _serial or d.phase == ELDuel.Phase.FINISHED: return
	var accepted: Dictionary = d.accepted.back()
	match accepted.kind:
		"attack":
			_sent[int(accepted.id)] = _ready
		"cast", "ability":
			if not _sent.is_empty(): _played_since = true
		"end_phase":
			if d.phase == ELDuel.Phase.DEFENCE:
				_declared = _before
			elif not _fight.is_empty():
				last_notes = analyse(d, _fight, _before, _sent, _played_since, _declared)

func summary() -> Array[Dictionary]:
	return _counts.duplicate(true)

## The fight about to be resolved: who attacks, who blocks whom, and the
## defending hero's health.
func fight_state(d: ELDuel) -> Dictionary:
	var power := 0
	for id: int in d.attacks:
		if d.creatures.has(id): power += int(d.creatures[id].power)
	var foes := d.army(1 - d.attacker).size()
	var cards := {}
	for c: Dictionary in d.creatures.values(): cards[int(c.id)] = String(c.card)
	return {"cards": cards, "attacks": d.attacks.duplicate(), "blocks": d.blocks.duplicate(), "defender": 1 - d.attacker, "health": int(d.heroes[1 - d.attacker].health), "power": power, "foes": foes}

## Replay only flagged fights. Withdraw in reverse order so a guard can
## leave before its partner. A defender declines only the suspect block.
## Resolve cleanup, resurrection and the following turn's start on both
## branches before comparing material. Never change the live duel.
func _alternative(d: ELDuel, position: Dictionary, blocker := -1) -> ELDuel:
	var other := ELDuel.new()
	if not other.restore(d.profile, {"format": "etherlords-duel", "version": 1, "state": position.state}): return null
	if blocker >= 0:
		if not other.assign_block(blocker, other.blocks[blocker]): return null
	else:
		var attacks := other.attacks.duplicate()
		attacks.reverse()
		for id: int in attacks:
			if not other.toggle_attack(id): return null
	if not other.end_phase() or other.phase != d.phase or other.turn_serial != d.turn_serial: return null
	return other

func _army_worth(d: ELDuel, side: int) -> int:
	var worth := 0
	for c: Dictionary in d.army(side): worth += ELCombatSearch._worth(d, c.card)
	return worth

## Count new copies once, even when several attackers share a card.
func _losses(d: ELDuel, other: ELDuel, side: int, candidates: Array) -> Array:
	var replacements := []
	for c: Dictionary in d.army(side):
		if other.creatures.get(c.id, {}).get("card") != c.card: replacements.append(c.card)
	var losses := []
	for id: int in candidates:
		if not other.creatures.has(id):
			replay.expired += 1
		elif replacements.has(other.creatures[id].card):
			replacements.erase(other.creatures[id].card)
			replay.replaced += 1
		else:
			losses.append(id)
	return losses

func analyse(d: ELDuel, fight: Dictionary, before: Dictionary, sent: Dictionary, played_since: bool, declared: Dictionary) -> Dictionary:
	var notes := {}
	var defender := int(fight.defender)
	var hurt := int(fight.health) - int(d.heroes[defender].health)
	var foes := d.army(defender).size()
	var lost: Array = []
	for id: int in fight.attacks:
		if d.creatures.has(id): continue
		var foreseen := false
		for blocker: int in fight.blocks:
			if int(fight.blocks[blocker]) == id and sent.get(id, []).has(blocker) and d.creatures.has(blocker): foreseen = true
		if foreseen: lost.append(id)
	var futile := not lost.is_empty() and hurt <= 0 and foes >= int(fight.foes) and not played_since
	# Original screen by disappearing IDs, then net changes against holding.
	var given := 0
	var taken := 0
	var gone := []
	for id: int in fight.cards:
		if d.creatures.has(id): continue
		if fight.attacks.has(id):
			given += ELCombatSearch._worth(d, fight.cards[id])
			gone.append(id)
		elif fight.blocks.has(id): taken += ELCombatSearch._worth(d, fight.cards[id])
	var trade := given - taken >= 3 and hurt <= 2 and not declared.is_empty()
	if futile: replay.raw_futile += 1
	if trade: replay.raw_trade += 1
	if futile or trade:
		var hold := _alternative(d, declared) if not declared.is_empty() else null
		if hold == null:
			replay.unverified += 1
		else:
			var attacker := 1 - defender
			var losses := _losses(d, hold, attacker, gone)
			given = _army_worth(hold, attacker) - _army_worth(d, attacker)
			taken = _army_worth(hold, defender) - _army_worth(d, defender)
			hurt = int(hold.heroes[defender].health) - int(d.heroes[defender].health)
			var avoidable := lost.filter(func(id: int) -> bool: return losses.has(id))
			var no_gain: bool = hurt <= 0 and taken <= 0 and d.heroes[attacker].health <= hold.heroes[attacker].health
			if futile and not avoidable.is_empty() and no_gain and d.army(attacker).size() < hold.army(attacker).size():
				notes.futile = "lost %s for nothing to blocks %s" % [str(avoidable), str(fight.blocks)]
			if trade and not losses.is_empty() and given - taken >= 3 and hurt <= 2:
				notes.trade = "attack %s vs holding (own army %+d, enemy army %+d, enemy HP %+d), blocks %s" % [
					str(fight.attacks), -given, -taken, -hurt, str(fight.blocks)]
	var thrown: Array = []
	for blocker: int in fight.blocks:
		if not d.creatures.has(blocker) and d.creatures.has(int(fight.blocks[blocker])): thrown.append(blocker)
	if not thrown.is_empty() and int(fight.power) * 2 < int(fight.health):
		replay.raw_chump += 1
		var details: Array[String] = []
		for blocker: int in thrown:
			var decline := _alternative(d, before, blocker)
			if decline == null: replay.unverified += 1
			elif not _losses(d, decline, defender, [blocker]).is_empty():
				details.append("#%d %s (own HP %+d, enemy HP %+d vs skipping this block)" % [
					blocker, fight.cards[blocker], d.heroes[defender].health - decline.heroes[defender].health,
					d.heroes[1 - defender].health - decline.heroes[1 - defender].health])
		if not details.is_empty():
			notes.chump = "sacrificed %s under an attack of %d at health %d" % [", ".join(details), fight.power, fight.health]

	for kind: String in notes:
		var side := defender if kind == "chump" else 1 - defender
		_counts[side][kind] += 1
	return notes
