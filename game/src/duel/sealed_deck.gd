class_name ELSealedDeck
extends RefCounted
## One player's hero in a sealed duel (ELSealed) while it is being chosen:
## the race, the specialisation and 16 cards of the pool. The deck is always
## full and legal, so it can be played whenever the time runs out.
## ELRoundEndDuelView shows it, before the first round and between rounds.

var profile: ELProfile
var pool: Dictionary = {}
var skills: Dictionary = {}
var faction := ""
## When the time to choose ends (Time.get_ticks_msec), 0 for no clock.
var deadline := 0
var _cards := {}
var _specializations := {}

func _init(source: ELProfile, dealt: Dictionary, learned: Dictionary) -> void:
	profile = source
	pool = dealt
	skills = learned
	faction = ELSealed.suggested_colour(source, dealt)
	_visit(faction)

func _visit(colour: String) -> void:
	if not _cards.has(colour): _cards[colour] = ELSealed.suggest(profile, pool, colour)
	if not _specializations.has(colour): _specializations[colour] = "NONE"

func races() -> Array[String]:
	return ELSealed.colours(profile, pool)

## Each race keeps the deck and specialisation last chosen for it.
func set_race(colour: String) -> bool:
	if colour == faction or colour not in races() or closed(): return false
	faction = colour
	_visit(colour)
	return true

func specializations() -> Array[String]:
	return (["NONE"] as Array[String]) + ELArenaRules.specializations(profile, faction)

func set_specialization(code: String) -> bool:
	if code not in specializations() or closed(): return false
	_specializations[faction] = code
	return true

func choice() -> Dictionary:
	return {"faction": faction, "specialization": _specializations[faction], "cards": _cards[faction].duplicate()}

## Takes over a choice already made, as after a rejoin.
func take(value: Variant) -> bool:
	if ELSealed.preset(profile, pool, skills, value).is_empty(): return false
	faction = value.faction
	_specializations[faction] = value.specialization
	var cards: Array[String] = []
	cards.assign(value.cards)
	_cards[faction] = cards
	return true

## The hero with the rest of the pool it could use as its reserve.
func round_preset() -> Dictionary:
	var preset := ELSealed.preset(profile, pool, skills, choice())
	for code: String in pool:
		var left := int(pool[code]) - int(preset.cards.count(code))
		if left > 0 and ELSealed._fits(profile, code, faction): preset.reserve[code] = left
	return preset

func swap_round_spell(slot: int, code: String) -> bool:
	var cards: Array[String] = _cards[faction].duplicate()
	if slot < 0 or slot >= cards.size(): return false
	cards[slot] = code
	return _stage(cards)

func reorder_round_spells(from: int, to: int) -> bool:
	var cards: Array[String] = _cards[faction].duplicate()
	return ELSpellInventory.swap_slots(cards, from, to) and _stage(cards)

func _stage(cards: Array[String]) -> bool:
	if closed(): return false
	var next := choice()
	next.cards = cards
	if ELSealed.preset(profile, pool, skills, next).is_empty(): return false
	_cards[faction] = cards
	return true

func closed() -> bool:
	return deck_time_remaining() == 0

func deck_time_remaining() -> int:
	if deadline == 0: return -1
	return maxi(0, ceili(float(deadline - Time.get_ticks_msec()) / 1000.0))
