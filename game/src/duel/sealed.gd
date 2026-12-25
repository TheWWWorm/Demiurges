class_name ELSealed
extends RefCounted
## The two sealed duels of the second game's master server, where nobody
## brings a hero: each player is dealt a pool of 72 cards and builds a deck
## from it. Both heroes share the level and the skills.
##
## SAME ("Вслепую"): one pool dealt to both players. SEPARATE ("Втемную",
## added by patch 1.03): a pool of their own for each. TABLE: a match of a
## round table (ELRoundTable), played with what the two players drafted there.
##
## Both machines of a network duel deal the cards themselves from one seed,
## so every draw here uses whole numbers and lists in a fixed order.

const OFF := 0
const SAME := 1
const SEPARATE := 2
const TABLE := 3

## Cards of each rarity in a pool. White cards exist only among the uniques.
const RARITIES := [["Cantrip", 10], ["Common", 21], ["Rare", 21], ["Unique", 20]]
const COLOURS: Array[String] = ["Red", "Green", "Blue", "Black"]
const LEVEL := 10
const SKILLS := 5
## Always among the skills: it sets how often each card can be used.
const RESOURCES := "PRVD"
## Artifacts are not dealt, so their skill would do nothing.
const LEFT_OUT: Array[String] = ["ARTF"]
## A pool is dealt again until every colour fills a deck, counting this many
## copies of a card at most. The original asked it of one colour only, and
## about one pool in ten left somebody's race unplayable.
const COUNTED_COPIES := 3
## The match: the first to win two of at most three rounds.
const ROUNDS := 3
const WINS := 2
const BUILD_SECONDS := 300
const DECK_SECONDS := 120
const TURN_SECONDS := 120
const CHOICE_FIELDS: Array[String] = ["faction", "specialization", "cards"]

static func valid_mode(mode: Variant) -> bool:
	return ELLuaSave._integer(mode, OFF, SEPARATE)

static func title(profile: ELProfile, mode: int) -> String:
	if mode == TABLE: return ELTableDraft.title(profile)
	var key := "CtrlMM_MultSealed" if mode == SAME else "CtrlMM_MultSealedNew"
	var text := profile.text(key).strip_edges()
	# Before patch 1.03 the second mode has no text.
	return text.capitalize() if not text.is_empty() and text != key else ELRemakeText.t("Same pool" if mode == SAME else "Separate pools", profile)

static func description(profile: ELProfile, mode: int) -> String:
	if mode == TABLE: return ELRemakeText.t("Four or eight players draft cards from shared packs, then play a knockout.", profile)
	return ELRemakeText.t("Both players get the same 72 cards and build a deck of 16. First to win two rounds." if mode == SAME else "Each player gets 72 cards of their own and builds a deck of 16. First to win two rounds.", profile)

## Draw number `count` of the run `seed`, below `limit`.
static func _draw(seed: int, count: int, limit: int) -> int:
	return ELDuelMatch._mix(ELDuelMatch._mix(seed) ^ ELDuelMatch._mix(count + 1)) % limit

## The cards that can be dealt, by rarity, each list in code order.
static func _dealt(profile: ELProfile) -> Dictionary:
	var spells := profile.table("CombatSpells")
	var codes: Array = spells.keys()
	codes.sort()
	var result := {}
	for entry: Array in RARITIES: result[entry[0]] = [] as Array[String]
	for code: String in codes:
		var row: Dictionary = spells[code]
		var rarity := String(row.get("Rarity", ""))
		if not result.has(rarity) or String(row.get("Use", "+")) != "+" or code.contains(ELAllodsRunes.MARK): continue
		if String(row.get("Color", "")) not in COLOURS + [ELDuelCosts.EL2_NEUTRAL]: continue
		if str(row.get("Support", "False")).to_lower() == "true" or ELDuelCosts.artifact(profile, code): continue
		if ELCatalog.rule(profile, code).is_empty(): continue
		result[rarity].append(code)
	return result

## Both players' pools, {code: copies} each; empty when the game data cannot
## fill one.
static func pools(profile: ELProfile, seed: int, mode: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if profile == null or profile.id != "el2" or mode not in [SAME, SEPARATE]: return result
	var dealt := _dealt(profile)
	for entry: Array in RARITIES:
		if dealt[entry[0]].is_empty(): return result
	result.append(_pool(profile, dealt, seed, 0))
	result.append(result[0].duplicate() if mode == SAME else _pool(profile, dealt, seed, 1))
	if result.any(func(pool: Dictionary) -> bool: return pool.is_empty()): result.clear()
	return result

static func _pool(profile: ELProfile, dealt: Dictionary, seed: int, side: int) -> Dictionary:
	for attempt in 1000:
		var run := ELDuelMatch._mix(seed ^ ELDuelMatch._mix(attempt * 2 + side + 1))
		var codes: Array[String] = []
		for entry: Array in RARITIES:
			var list: Array = dealt[entry[0]]
			for i in int(entry[1]): codes.append(list[_draw(run, codes.size(), list.size())])
		codes.sort()
		var pool := {}
		for code in codes: pool[code] = int(pool.get(code, 0)) + 1
		if COLOURS.all(func(colour: String) -> bool: return playable(profile, pool, colour, COUNTED_COPIES) >= ELDuelCosts.EL2_DECK): return pool
	return {}

## The skills both heroes have, {code: rank 0..2}.
static func skills(profile: ELProfile, seed: int) -> Dictionary:
	var offered := ELDuelCosts.duel_skills(profile)
	for code: String in LEFT_OUT + [RESOURCES]: offered.erase(code)
	var run := ELDuelMatch._mix(seed ^ 0x51a7d3c5)
	var result := {RESOURCES: _draw(run, 0, ELHeroSkills.MAX_RANK + 1)}
	while result.size() < SKILLS and not offered.is_empty():
		var code: String = offered[_draw(run, result.size() * 2, offered.size())]
		offered.erase(code)
		result[code] = _draw(run, result.size() * 2 + 1, ELHeroSkills.MAX_RANK + 1)
	return result

## What was dealt, for two machines to compare.
static func digest(profile: ELProfile, seed: int, mode: int) -> String:
	return JSON.stringify([pools(profile, seed, mode), skills(profile, seed)]).sha256_text()

static func _fits(profile: ELProfile, code: String, colour: String) -> bool:
	return String(profile.table("CombatSpells").get(code, {}).get("Color", "")) in [colour, ELDuelCosts.EL2_NEUTRAL]

## Cards of a pool a hero of `colour` can use, at most `copies` of each.
static func playable(profile: ELProfile, pool: Dictionary, colour: String, copies := ELDuelCosts.EL2_COPIES) -> int:
	var count := 0
	for code: String in pool:
		if _fits(profile, code, colour): count += mini(int(pool[code]), copies)
	return count

## The colours a full deck can be built in.
static func colours(profile: ELProfile, pool: Dictionary) -> Array[String]:
	return COLOURS.filter(func(colour: String) -> bool: return playable(profile, pool, colour) >= ELDuelCosts.EL2_DECK)

## The hero of a player's choice (CHOICE_FIELDS) from their pool, or {} when it
## breaks a rule. The level and skills are never the player's to say.
static func preset(profile: ELProfile, pool: Dictionary, learned: Dictionary, choice: Variant) -> Dictionary:
	if choice is not Dictionary or choice.size() != CHOICE_FIELDS.size() or not choice.has_all(CHOICE_FIELDS): return {}
	if choice.faction is not String or choice.faction not in COLOURS or choice.specialization is not String or choice.cards is not Array: return {}
	var counts := {}
	var cards: Array[String] = []
	for card: Variant in choice.cards:
		if card is not String or not _fits(profile, card, choice.faction): return {}
		counts[card] = int(counts.get(card, 0)) + 1
		if int(counts[card]) > int(pool.get(card, 0)): return {}
		cards.append(card)
	var result := ELDuelPresets.blank(choice.faction, ELDuelCosts.EL2_UNLIMITED_LEVEL)
	result.name = ELRemakeText.t(ELCatalog.faction_name(choice.faction), profile)
	result.level = LEVEL
	result.specialization = choice.specialization
	result.skills = learned.duplicate()
	result.cards = cards
	return result if ELDuelCosts.errors(profile, result).is_empty() else {}

static func choice_of(hero: Dictionary) -> Dictionary:
	return {"faction": hero.faction, "specialization": hero.specialization, "cards": Array(hero.cards).duplicate()}

## A sensible deck of one colour out of the pool: what a player starts from,
## and what is played when the time runs out.
static func suggest(profile: ELProfile, pool: Dictionary, colour: String) -> Array[String]:
	var draft := ELArenaDraft.new()
	draft.profile = profile
	draft.faction = colour
	var left := {}
	for code: String in pool:
		if _fits(profile, code, colour): left[code] = mini(int(pool[code]), ELDuelCosts.EL2_COPIES)
	while draft.cards.size() < ELDuelCosts.EL2_DECK and not left.is_empty():
		var stats := ELArenaRules.summary(profile, draft.cards)
		var best := ""
		var highest := -INF
		for code: String in left:
			var score := ELArenaDraftBot._score(draft, code, stats, "balanced")
			if ELArenaRules.EXCLUDED.has(code): score -= 4.0
			if score > highest:
				highest = score
				best = code
		draft.cards.append(best)
		left[best] -= 1
		if left[best] == 0: left.erase(best)
	return sorted(profile, draft.cards)

## The colour with the strongest cards for a deck.
static func suggested_colour(profile: ELProfile, pool: Dictionary) -> String:
	var best := ""
	var highest := -INF
	for colour in colours(profile, pool):
		var total := 0.0
		for code in suggest(profile, pool, colour): total += float(ELArenaRules.features(profile, code).score)
		if total > highest:
			highest = total
			best = colour
	return best

## Cards in reading order: the race's own before the white ones, then by price.
static func sorted(profile: ELProfile, cards: Array) -> Array[String]:
	var spells := profile.table("CombatSpells")
	var result: Array[String] = []
	result.assign(cards)
	var key := func(code: String) -> Array:
		var row: Dictionary = spells.get(code, {})
		return [int(row.get("Color") == ELDuelCosts.EL2_NEUTRAL), int(row.get("Class") != "Creature"), int(row.get("Cost", 0)), code]
	result.sort_custom(func(a: String, b: String) -> bool: return key.call(a) < key.call(b))
	return result
