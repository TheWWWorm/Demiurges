class_name ELTableDraft
extends RefCounted
## The draft of a round table ("Круглый стол" of the second game's master
## server) and the knockout after it, as plain rules.
##
## Every seat opens a pack of 77 entries: cards by rarity and five skills.
## Everybody takes one entry at the same time, then the packs move on by a
## seat, until all of them are empty. The time for a choice shrinks from 20
## seconds to 8. What a player took is their pool for all duels of the table.
##
## A pack is a list of card codes; a skill is "#CODE" and its rank from 0.

const SEATS: Array[int] = [4, 8]
## Skills in a pack, next to ELSealed.RARITIES of cards.
const PACK_SKILLS := 5
const STEPS := 77
const FIRST_SECONDS := 20
const LAST_SECONDS := 8
const TURN_SECONDS := 40
const SKILL_MARK := "#"
## A computer player settles on a race after this many choices.
const BOT_OPEN := 12

var profile: ELProfile
var packs: Array = []
var picks: Array = []
## The index each seat has chosen in its present pack, -1 for none yet.
var chosen: Array[int] = []
var step := 0

static func title(source: ELProfile) -> String:
	var text := source.text("CtrlMM_MultDraft").strip_edges()
	return text.left(1) + text.substr(1).to_lower() if not text.is_empty() and text != "CtrlMM_MultDraft" else ELRemakeText.t("Round table", source)

func begin(source: ELProfile, seats: int, seed: int) -> bool:
	profile = source
	if source.id != "el2" or seats not in SEATS: return false
	var dealt := ELSealed._dealt(source)
	var skills := ELDuelCosts.duel_skills(source)
	for code: String in ELSealed.LEFT_OUT: skills.erase(code)
	var random := RandomNumberGenerator.new()
	random.seed = seed
	packs = []
	picks = []
	chosen = []
	step = 0
	for seat in seats:
		var pack: Array[String] = []
		for entry: Array in ELSealed.RARITIES:
			var list: Array = dealt[entry[0]]
			if list.is_empty(): return false
			for i in int(entry[1]): pack.append(list[random.randi_range(0, list.size() - 1)])
		pack = ELSealed.sorted(source, pack)
		for i in PACK_SKILLS: pack.append("%s%s%d" % [SKILL_MARK, skills[random.randi_range(0, skills.size() - 1)], random.randi_range(0, ELHeroSkills.MAX_RANK)])
		packs.append(pack)
		picks.append([] as Array[String])
		chosen.append(-1)
	return true

func finished() -> bool:
	return step >= STEPS

func pack(seat: int) -> Array[String]:
	var result: Array[String] = []
	result.assign(packs[(step + seat) % packs.size()])
	return result

static func seconds(at: int) -> int:
	return roundi(lerpf(FIRST_SECONDS, LAST_SECONDS, float(at) / (STEPS - 1)))

## A choice can be changed until everybody has made one.
func choose(seat: int, index: int) -> bool:
	if finished() or seat < 0 or seat >= packs.size() or index < 0 or index >= pack(seat).size(): return false
	chosen[seat] = index
	return true

func ready() -> bool:
	return not finished() and not chosen.has(-1)

## Everybody takes what they chose, and the packs move on. A seat without a
## choice takes what a computer player would.
func advance() -> void:
	if finished(): return
	for seat in packs.size():
		if chosen[seat] < 0: chosen[seat] = suggestion(seat)
	for seat in packs.size():
		var from: Array = packs[(step + seat) % packs.size()]
		picks[seat].append(from.pop_at(chosen[seat]))
		chosen[seat] = -1
	step += 1

static func is_skill(entry: String) -> bool:
	return entry.begins_with(SKILL_MARK)

static func skill_code(entry: String) -> String:
	return entry.substr(1, entry.length() - 2)

static func skill_rank(entry: String) -> int:
	return int(entry.right(1))

## What was taken as a pool of cards, {code: copies}.
static func pool(taken: Array) -> Dictionary:
	var result := {}
	var codes := taken.filter(func(entry: String) -> bool: return not is_skill(entry))
	codes.sort()
	for code: String in codes: result[code] = int(result.get(code, 0)) + 1
	return result

## The skills of the hero, {code: rank}: the best of each kind that was
## taken, and of more than five the highest ones, Resources first.
static func skills(taken: Array) -> Dictionary:
	var best := {}
	for entry: String in taken:
		if is_skill(entry): best[skill_code(entry)] = maxi(int(best.get(skill_code(entry), 0)), skill_rank(entry))
	var codes := best.keys()
	codes.sort_custom(func(a: String, b: String) -> bool:
		var one := [int(a != ELSealed.RESOURCES), -int(best[a]), a]
		var two := [int(b != ELSealed.RESOURCES), -int(best[b]), b]
		return one < two)
	var result := {}
	for code: String in codes.slice(0, ELSealed.SKILLS): result[code] = best[code]
	return result

## A pool from another machine with its counts as whole numbers, or {}.
static func checked_pool(source: ELProfile, value: Variant) -> Dictionary:
	if value is not Dictionary: return {}
	var spells := source.table("CombatSpells")
	var result := {}
	var codes: Array = value.keys()
	codes.sort()
	for code: Variant in codes:
		if code is not String or not spells.has(code) or not ELLuaSave._integer(value[code], 1, STEPS): return {}
		result[code] = int(value[code])
	return result

static func checked_skills(source: ELProfile, value: Variant) -> Variant:
	if value is not Dictionary or value.size() > ELSealed.SKILLS: return null
	var offered := ELDuelCosts.duel_skills(source)
	var result := {}
	for code: Variant in value:
		if code not in offered or not ELLuaSave._integer(value[code], 0, ELHeroSkills.MAX_RANK): return null
		result[code] = int(value[code])
	return result

## What a computer player would take: the strongest entry at first, then
## mostly cards of the race its best cards belong to.
func suggestion(seat: int) -> int:
	var worth := {}
	for colour in ELSealed.COLOURS: worth[colour] = 0.0
	var copies := {}
	var spells := profile.table("CombatSpells")
	for entry: String in picks[seat]:
		copies[entry] = int(copies.get(entry, 0)) + 1
		var colour := String(spells.get(entry, {}).get("Color", ""))
		if worth.has(colour): worth[colour] += maxf(0.5, float(ELArenaRules.features(profile, entry).score))
	var own := ""
	for colour in ELSealed.COLOURS:
		if own.is_empty() or worth[colour] > worth[own]: own = colour
	var loyalty: float = 6.0 * minf(1.0, float(picks[seat].size()) / BOT_OPEN)
	var best := 0
	var highest := -INF
	var offered := pack(seat)
	for index in offered.size():
		var entry := offered[index]
		var score := 0.0
		if is_skill(entry):
			var known := _known_rank(seat, skill_code(entry))
			score = 4.5 + 1.5 * (skill_rank(entry) - known) + (3.0 if skill_code(entry) == ELSealed.RESOURCES else 0.0)
			if known >= skill_rank(entry): score = -5.0
		else:
			var colour := String(spells[entry].get("Color", ""))
			score = float(ELArenaRules.features(profile, entry).score)
			if colour == own: score += loyalty
			elif colour == ELDuelCosts.EL2_NEUTRAL: score += loyalty * 0.7
			if int(copies.get(entry, 0)) >= ELDuelCosts.EL2_COPIES: score -= 8.0
		if score > highest:
			highest = score
			best = index
	return best

func _known_rank(seat: int, code: String) -> int:
	var known := -1
	for entry: String in picks[seat]:
		if is_skill(entry) and skill_code(entry) == code: known = maxi(known, skill_rank(entry))
	return known

# --- The knockout ----------------------------------------------------------------
# Rounds of pairings [a, b, winner]: seats, -1 for nobody, null for not known
# yet. The server of rated tables keeps the same lists (ladder.js).

static func new_bracket(order: Array) -> Array:
	var rounds: Array = []
	var size := order.size() / 2
	while size >= 1:
		var pairings: Array = []
		for i in size: pairings.append([null, null, null])
		rounds.append(pairings)
		size /= 2
	for i in order.size(): rounds[0][i / 2][i % 2] = int(order[i])
	return rounds

## Records who won a pairing (-1 for nobody) and seats them in the next round.
static func settle(bracket: Array, round_index: int, slot: int, winner: int) -> void:
	bracket[round_index][slot][2] = winner
	if round_index + 1 < bracket.size(): bracket[round_index + 1][slot / 2][slot % 2] = winner

## A bracket from another machine with whole numbers, or [] for a wrong one.
static func checked_bracket(value: Variant, seats: int) -> Array:
	if value is not Array: return []
	var size := seats / 2
	var result: Array = []
	for pairings: Variant in value:
		if pairings is not Array or pairings.size() != size or size < 1: return []
		var row: Array = []
		for pairing: Variant in pairings:
			if pairing is not Array or pairing.size() != 3: return []
			for seat: Variant in pairing:
				if seat != null and not ELLuaSave._integer(seat, -1, seats - 1): return []
			row.append(pairing.map(func(seat: Variant) -> Variant: return null if seat == null else int(seat)))
		result.append(row)
		size /= 2
	return result if size == 0 else []

## The winner's seat, -1 for nobody, null while the table is still played.
static func champion(bracket: Array) -> Variant:
	return bracket[-1][0][2]

## The seat's pairing still to be played, as [round, slot], or [].
static func pairing_of(bracket: Array, seat: int) -> Array:
	for round_index in bracket.size():
		for slot in bracket[round_index].size():
			var pairing: Array = bracket[round_index][slot]
			if pairing[2] == null and seat in pairing.slice(0, 2): return [round_index, slot]
	return []
