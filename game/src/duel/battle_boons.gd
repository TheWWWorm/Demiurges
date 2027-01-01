class_name ELBattleBoons
extends RefCounted
## What one side brings into a duel beyond its book, by the duel's setup
## ("boons": one Dictionary for each side): stronger spells, stronger
## creatures, and Cast and Death effects on chosen cards. A duel without that
## key plays exactly as before. Everything here is read by the duel and by the
## lookahead alike, so nothing of it is ever a surprise to the computer.
##
## A side holds any of
##   potency  added to the number of every spell this side casts from its hand:
##            damage, healing, and the power and health an enchantment gives or
##            takes. A spell whose number is X stays as it is.
##   venom    whether potency reaches further: every kind of Hunger hurts by
##            that much more, and each gas and toxin takes that much more
##            (its enchantment keeps it as `might`).
##   reuse    whether it reaches the enchantments used once a turn as well:
##            each use of one cast that strong deals or heals as much more.
##   armies   [{cards, race, cheap, dear (which creatures: those named, of the
##            race, costing no more or no less; none for all), power,
##            toughness, flags}]: how this side's creatures arrive, however
##            they come into play. All that fit add up.
##   answers  [{on ("cast": the card is played from the hand; "death": the
##            creature is buried), cards, hurts, whom (a side), casts
##            ([[card, at (a side, or -1)]])}]: what happens then, in order.

const HOW := preload("res://src/duel/script_turns.gd")
## Flags an army may give, all of which the lookahead can tell by itself.
const FLAGS := ["Fly", "FS", "Trample", "Elusive", "UB", "Lifetap", "NSS"]
const EFFECTS := ["damage", "wave", "heal"]
const ANSWER_LIMIT := 56
const HUNGERS := ["hunger", "hunger_all", "hunger_both"]
const GASES := ["DRGS", "DPGS", "FRGS", "SFGS", "WETX", "STTX", "ENVM"]
## Used again each turn once cast, for damage or for healing.
const REUSED := ["LSHE", "FRBL", "RNST", "RPST", "BROT"]

static func of(duel: ELDuel, side: int) -> Dictionary:
	if side not in [0, 1] or not duel.setup.has("boons"): return {}
	return duel.setup.boons[side]

static func potency(duel: ELDuel, side: int) -> int:
	return int(of(duel, side).get("potency", 0))

## The rule by which `side` casts `card` from its hand.
static func rule(duel: ELDuel, side: int, card: String) -> Dictionary:
	var printed := ELCatalog.rule(duel.profile, card)
	var more := potency(duel, side)
	return printed if more <= 0 else raised(printed, more, card if venom(duel, side) else "", reuse(duel, side))

static func venom(duel: ELDuel, side: int) -> bool: return bool(of(duel, side).get("venom", false))

static func reuse(duel: ELDuel, side: int) -> bool: return bool(of(duel, side).get("reuse", false))

## `card` names the spell where potency reaches hungers and gases too, and,
## with `reused`, what is used again each turn.
static func raised(printed: Dictionary, more: int, card := "", reused := false) -> Dictionary:
	if more <= 0 or printed.get("variable", false): return printed
	var effect := String(printed.get("effect", ""))
	if not card.is_empty():
		if effect in HUNGERS: return printed.merged({"amount": more}, true)
		if card in GASES or (reused and card in REUSED): return printed.merged({"might": more}, true)
	if effect in EFFECTS and (printed.has("amount") or printed.has("amount_el2")):
		var result := printed.duplicate()
		for key: String in ["amount", "amount_el2"]:
			if result.has(key): result[key] = int(result[key]) + more
		return result
	if effect == "enchant" and printed.get("target", "") == "creature" and (printed.has("power") or printed.has("toughness")):
		var result := printed.duplicate()
		for key: String in ["power", "toughness"]:
			var value := int(printed.get(key, 0))
			if value != 0: result[key] = value + (more if value > 0 else -more)
		return result
	return printed

static func can_raise(profile: ELProfile, card: String, with_venom := false, reused := false) -> bool:
	var printed := ELCatalog.rule(profile, card)
	return not printed.is_empty() and raised(printed, 1, card if with_venom else "", reused) != printed

## The spell's own text with every number potency has raised between asterisks:
## "Deals *3* damage". A Hunger prints no number, so what it adds is written
## after its text. `more` as cast (0: the printed text).
static func told(profile: ELProfile, card: String, more: int, with_venom := false, reused := false) -> String:
	var text := profile.card_description(card)
	if more <= 0 or not can_raise(profile, card, with_venom, reused): return text
	var printed := ELCatalog.rule(profile, card)
	if String(printed.get("effect", "")) in HUNGERS: return "%s *+%d*" % [text.strip_edges().trim_suffix("."), more]
	if card == "BROT": return "%s *+%d*" % [text.strip_edges().trim_suffix("."), more]
	var numbers := RegEx.create_from_string("\\d+").search_all(text)
	var number: RegExMatch = null if numbers.is_empty() else numbers[-1 if card in REUSED else 0]
	# Every such text tells the number that grows first; what follows (a decay,
	# the least health left) stays as printed. What is used again each turn
	# tells its price first and what it does last.
	if number == null: return "%s *+%d*" % [text, more]
	return text.substr(0, number.get_start()) + "*%d*" % (int(number.get_string()) + more) + text.substr(number.get_end())

## By how much an enchantment in play is stronger than printed.
static func grown(duel: ELDuel, enchantment: Dictionary) -> int:
	if not duel.setup.has("boons"): return 0
	if enchantment.has("might"): return int(enchantment.might)
	var card := String(enchantment.get("card", ""))
	if not can_raise(duel.profile, card): return 0
	var printed := ELCatalog.rule(duel.profile, card)
	return maxi(absi(int(enchantment.get("power", 0))) - absi(int(printed.get("power", 0))),
		absi(int(enchantment.get("toughness", 0))) - absi(int(printed.get("toughness", 0))))

## What the side's armies give a creature: {power, toughness, flags}, or {}.
static func shape(duel: ELDuel, side: int, card: String) -> Dictionary:
	var armies: Array = of(duel, side).get("armies", [])
	return {} if armies.is_empty() else shape_of(duel.profile, armies, card)

static func shape_of(profile: ELProfile, armies: Array, card: String) -> Dictionary:
	var row: Dictionary = profile.table("CombatCreatures").get(card, {})
	if row.is_empty(): return {}
	var cost := int(profile.table("CombatSpells").get(card, {}).get("Cost", 0))
	var result := {"power": 0, "toughness": 0, "flags": []}
	var found := false
	for army: Dictionary in armies:
		if army.has("cards") and card not in army.cards: continue
		if army.has("race") and str(row.get("Race", "")) != str(army.race): continue
		if army.has("cheap") and cost > int(army.cheap): continue
		if army.has("dear") and cost < int(army.dear): continue
		found = true
		result.power += int(army.get("power", 0))
		result.toughness += int(army.get("toughness", 0))
		for flag: String in army.get("flags", []):
			if flag not in result.flags: result.flags.append(flag)
	return result if found else {}

## Gives a creature that has just arrived what its side's armies give. It
## becomes the creature's own power and health, so nothing dispels it.
static func arrive(duel: ELDuel, creature: Dictionary) -> void:
	var given := shape(duel, int(creature.owner), str(creature.card))
	if given.is_empty(): return
	var row: Dictionary = duel.profile.table("CombatCreatures")[creature.card]
	creature.base = [maxi(0, int(row.Power) + int(given.power)), maxi(1, int(row.Toughness) + int(given.toughness))]
	creature.script_base = true
	for flag: String in given.flags:
		if flag not in creature.flags: creature.flags.append(flag)
	creature.flying = creature.flags.has("Fly")
	creature.sick = not creature.flags.has("NSS")

## Both sides' answers as the lookahead takes them (ScriptTurns, `answers`).
static func answers(duel: ELDuel) -> Array:
	if not duel.setup.has("boons"): return []
	var result: Array = []
	for side in 2:
		for row: Dictionary in of(duel, side).get("answers", []):
			var casts: Array = []
			for called: Array in row.get("casts", []):
				casts.append([str(called[0]), side, int(called[1]) if int(called[1]) >= 0 else HOW.NOBODY])
			result.append({"on": str(row.on), "me": side, "own": true, "cards": row.cards,
				"how": HOW.PLAYED if row.on == "cast" else 0, "casts": casts, "mark": -1,
				"hurts": int(row.get("hurts", 0)), "whom": int(row.get("whom", 1 - side)), "boon": true})
	return result

## Why the boons cannot be fought with, or "".
static func problem(profile: ELProfile, boons: Variant) -> String:
	if profile.id != "el2": return "Boons belong to the second game."
	if boons is not Array or boons.size() != 2: return "Invalid duel boons."
	var rows := 0
	for side: Variant in boons:
		if side is not Dictionary: return "Invalid duel boons."
		if not ELLuaSave._integer(side.get("potency", 0), 0, 99): return "Invalid spell potency."
		if side.get("venom", false) is not bool or side.get("reuse", false) is not bool: return "Invalid spell potency."
		if side.get("armies", []) is not Array or side.get("answers", []) is not Array: return "Invalid duel boons."
		for army: Variant in side.get("armies", []):
			if army is not Dictionary or army.get("cards", []) is not Array or army.get("race", "") is not String or army.get("flags", []) is not Array: return "Invalid army boon."
			for key: String in ["power", "toughness"]:
				if not ELLuaSave._integer(army.get(key, 0), -99, 999): return "Invalid army boon."
			for key: String in ["cheap", "dear"]:
				if army.has(key) and not ELLuaSave._integer(army[key], 0, 99): return "Invalid army boon."
			for flag: Variant in army.get("flags", []):
				if flag not in FLAGS: return "Invalid army boon."
		for row: Variant in side.get("answers", []):
			if row is not Dictionary or row.get("on") not in ["cast", "death"] or row.get("cards") is not Array or row.cards.is_empty() or row.cards.size() > 4: return "Invalid card effect."
			if not ELLuaSave._integer(row.get("hurts", 0), 0, 99) or not ELLuaSave._integer(row.get("whom", 0), 0, 1): return "Invalid card effect."
			if row.get("casts", []) is not Array or row.get("casts", []).size() > 2: return "Invalid card effect."
			for called: Variant in row.get("casts", []):
				if called is not Array or called.size() != 2 or called[0] is not String or not ELLuaSave._integer(called[1], -1, 1) or ELCatalog.rule(profile, called[0]).is_empty(): return "Invalid card effect."
			rows += 1
	return "" if rows <= ANSWER_LIMIT else "Too many card effects."
