class_name ELExpeditionBuilds
extends RefCounted
## What makes one Expedition book play unlike another since rules 17: Cast and
## Death inscriptions, the champion, and the relics that raise a whole kind of
## card. All of it becomes the hero's boons in a duel (ELBattleBoons), so the
## computer opponent foresees it like anything printed on a card.

## An inscription is kept as "cast:<id>" or "death:<id>" and works on every
## page of its spell. least: the lowest cost of a spell that can carry it, so
## cheap pages cannot loop. on: when it may happen. Then what it does: `hurts`
## the enemy hero, or casts `card` (at the hero himself when `self`).
const MARKS := {
	"sting": {"least": 1, "on": ["cast", "death"], "hurts": 2, "text": ["Deal 2 damage to the enemy hero.", "2 ед. урона герою противника."]},
	"lash": {"least": 3, "on": ["cast", "death"], "hurts": 4, "text": ["Deal 4 damage to the enemy hero.", "4 ед. урона герою противника."]},
	"burst": {"least": 1, "on": ["cast", "death"], "card": "FRWA", "text": ["Deal 1 damage to every enemy creature.", "1 ед. урона каждому созданию противника."]},
	"quake": {"least": 3, "on": ["cast", "death"], "card": "TREM", "text": ["Deal 2 damage to every enemy creature.", "2 ед. урона каждому созданию противника."]},
	"storm": {"least": 5, "on": ["death"], "card": "LGST", "text": ["Deal 3 damage to every creature in play.", "3 ед. урона каждому созданию в игре."]},
	"insight": {"least": 1, "on": ["cast", "death"], "card": "DRCD", "self": true, "text": ["Draw a card.", "Вы берёте карту."]},
	"spark": {"least": 3, "on": ["cast", "death"], "card": "MNDP", "text": ["Gain 2 ether.", "Вы получаете 2 ед. эфира."]},
	"brood": {"least": 2, "on": ["cast", "death"], "text": ["Summon %s.", "Вызывает: %s."]},
	"growth": {"least": 3, "on": ["cast"], "card": "GEYS", "text": ["Gain 1 ether channel.", "Вы получаете 1 эфирный канал."]},
	"daze": {"least": 5, "on": ["cast"], "card": "GLDT", "text": ["Enemy creatures rest, except tireless ones.", "Создания противника отдыхают, кроме неутомимых."]},
	"return": {"least": 3, "on": ["death"], "card": "JRRG", "text": ["Return the last creature from your graveyard to your hand and deal 1 damage to the enemy hero.", "Последнее создание из вашего могильника возвращается в руку; 1 ед. урона герою противника."]},
}
## The small creature each race's brood inscription calls.
const BROOD := {"Red": "STRT", "Green": "BEWR", "Blue": "AVSC", "Black": "MCWO"}
## Inscribed effects a run may hold, and how many of one timing a spell takes.
const LIMIT := 10
const PER_TIMING := 2
## Rules 20: one Cast and one Death inscription for a spell. Four copies of a
## three-ether creature with two damaging Cast inscriptions under the Echoing
## Bell hurt the enemy hero by 12 each time one came: the last guardians fell in
## four or five rounds, with a champion or without one. The relics that repeat
## inscriptions repeat every one of them.
const FAIR_RULES := 20
const TRAITS := {"FS": ["First Strike", "Первый удар"], "Fly": ["Flying", "Летающий"], "Trample": ["Trample", "Кровожадный"],
	"Lifetap": ["Lifetap", "Вампир"], "NSS": ["Haste", "Готовность"]}
const CHAMPION_START := 1
const CHAMPION_DRILL := 1
const CHAMPION_ELITE := 1
const CHAMPION_GUARDIAN := 2
const CHAMPION_LIMIT := 60
## A champion can gain this much for each ether it costs, a free one as if it cost one:
## measured, four copies of a small creature that grew freely won every run.
const CHAMPION_PER_ETHER := 2

## Shipped books that rules 17 begin differently. The Kinets' had five
## creatures, nothing to stop one with, and four Timidities that tax their own
## attacks too: measured on the same roads, it won a third as often as the Chaots'.
## The Vitals keep their pages; theirs was the only other hero without
## Concentration, and with it they win about as often as the Chaots.
const STARTERS := {"PNameUSD": {"swaps": [["LSDS", "AVMK"], ["LSDS", "AVMK"], ["LSDS", "AVMK"], ["LSDS", "WLAR"], ["CURS", "HUNG"]],
	"skills": {"CONC": 0}}, "PNameGSD": {"swaps": [], "skills": {"CONC": 0}}}

const SMALL_BOOK := 12
const TINY_BOOK := 8
const TINY_LEAST := 5
const CLASP_CHARGES := 3
const HOURGLASS_CHARGES := 9
## What a tiny book adds to every creature and to spell potency.
const HOURGLASS_MIGHT := 2
const CLASP_MIGHT := 1
const CHEAP := 2
const DEAR := 6
const SPELLS_PER_POTENCY := 3

## Relics of rules 17, in the order they were added. RARE ones come from
## guardians, sometimes from an elite or a treasure, never from a merchant.
const RELICS: Array[String] = ["harmony_fork", "burning_lens", "inkwell", "clan_banner", "elder_mask", "handlers_whistle",
	"war_drum", "ogre_belt", "book_clasp", "restless_hourglass", "echoing_bell", "tomb_lantern", "burin", "motley_cover",
	"ether_pump", "spiked_gauntlet", "beast_collar"]
const RARE: Array[String] = ["inkwell", "elder_mask", "war_drum", "restless_hourglass", "echoing_bell", "tomb_lantern", "motley_cover", "ether_pump"]

static func _t(profile: ELProfile, row: Array) -> String:
	return ELExpeditionContent.text(profile, row[0], row[1])

static func timing(key: String) -> String: return key.get_slice(":", 0)
static func mark(key: String) -> String: return key.get_slice(":", 1)

static func valid(key: Variant) -> bool:
	return key is String and key.count(":") == 1 and MARKS.has(mark(key)) and timing(key) in MARKS[mark(key)].on

static func is_creature(profile: ELProfile, card: String) -> bool:
	return profile.table("CombatCreatures").has(card) and str(profile.table("CombatSpells").get(card, {}).get("Class", "")) == "Creature"

static func cost(profile: ELProfile, card: String) -> int:
	return int(profile.table("CombatSpells").get(card, {}).get("Cost", 0))

static func champion_most(profile: ELProfile, card: String) -> int:
	return clampi(CHAMPION_PER_ETHER * cost(profile, card), CHAMPION_PER_ETHER, CHAMPION_LIMIT)

static func called(faction: String, key: String) -> String:
	return str(BROOD.get(faction, "")) if mark(key) == "brood" else str(MARKS[mark(key)].get("card", ""))

## Whether `card` can take the inscription beside those it already has.
static func fits(profile: ELProfile, faction: String, card: String, key: String, borne: Array, rules := ELExpeditionRun.SAVE_VERSION) -> bool:
	if not valid(key) or key in borne: return false
	if borne.filter(func(other: String) -> bool: return timing(other) == timing(key)).size() >= (1 if rules >= FAIR_RULES else PER_TIMING): return false
	if timing(key) == "death" and not is_creature(profile, card): return false
	if cost(profile, card) < int(MARKS[mark(key)].least): return false
	var spell := called(faction, key)
	return spell != card and (int(MARKS[mark(key)].get("hurts", 0)) > 0 or not ELCatalog.rule(profile, spell).is_empty())

static func keys() -> Array[String]:
	var result: Array[String] = []
	for id: String in MARKS:
		for when: String in MARKS[id].on: result.append(when + ":" + id)
	return result

static func fitting(profile: ELProfile, faction: String, card: String, borne: Array, rules := ELExpeditionRun.SAVE_VERSION) -> Array[String]:
	var result := keys()
	result.assign(result.filter(func(key: String) -> bool: return fits(profile, faction, card, key, borne, rules)))
	return result

static func effect(profile: ELProfile, faction: String, key: String) -> String:
	var text := _t(profile, MARKS[mark(key)].text)
	return text % profile.text(str(profile.table("CombatSpells").get(called(faction, key), {}).get("Name", ""))) if mark(key) == "brood" else text

static func when(profile: ELProfile, creature: bool, on: String) -> String:
	if on == "death": return ELExpeditionContent.text(profile, "Death", "При гибели")
	return ELExpeditionContent.text(profile, "Cast", "При призыве" if creature else "При применении")

## "Cast: Draw a card."; without a card it stands for any page.
static func line(profile: ELProfile, faction: String, key: String, card := "") -> String:
	return "%s: %s" % [when(profile, card.is_empty() or is_creature(profile, card), timing(key)), effect(profile, faction, key)]

static func trait_names(profile: ELProfile, flags: Array) -> String:
	var names: Array[String] = []
	for flag: String in flags: names.append(_t(profile, TRAITS[flag]))
	return ", ".join(names)

static func race_title(profile: ELProfile, race: String) -> String:
	return ELExpeditionContent.text(profile, race, str(ELWikiCatalog.RU_CREATURE_RACES.get(race, race)))

## The race most creature pages belong to; the first by name among equals.
static func leading_race(profile: ELProfile, deck: Array[String]) -> String:
	var counts := {}
	for card: String in deck:
		if not is_creature(profile, card): continue
		var race := str(profile.table("CombatCreatures")[card].get("Race", ""))
		if not race.is_empty(): counts[race] = int(counts.get(race, 0)) + 1
	var races := counts.keys()
	races.sort()
	var best := ""
	for race: String in races:
		if best.is_empty() or int(counts[race]) > int(counts[best]): best = race
	return best

static func different_spells(profile: ELProfile, deck: Array[String]) -> int:
	var seen := {}
	for card: String in deck:
		if not is_creature(profile, card): seen[card] = true
	return seen.size()

static func all_different(deck: Array[String]) -> bool:
	for card: String in deck:
		if deck.count(card) > 1: return false
	return not deck.is_empty()

static func potency(profile: ELProfile, deck: Array[String], relics: Array[String]) -> int:
	var result := 2 * int("harmony_fork" in relics) + 3 * int("burning_lens" in relics)
	if "inkwell" in relics: result += different_spells(profile, deck) / SPELLS_PER_POTENCY
	if "motley_cover" in relics and all_different(deck): result += 1
	if clasped(deck, relics): result += CLASP_MIGHT
	if tiny(deck, relics): result += HOURGLASS_MIGHT
	return result

static func clasped(deck: Array[String], relics: Array[String]) -> bool:
	return "book_clasp" in relics and deck.size() <= SMALL_BOOK

## The book is as thin as the hourglass wants it.
static func tiny(deck: Array[String], relics: Array[String]) -> bool:
	return "restless_hourglass" in relics and deck.size() <= TINY_BOOK

## Charges every page has beyond the usual ones. Since rules 20 a thin book has
## none: more charges were more copies of its few best pages.
static func extra_charges(deck: Array[String], relics: Array[String], rules := ELExpeditionRun.SAVE_VERSION) -> int:
	var result := 0
	if rules >= FAIR_RULES: return result
	if clasped(deck, relics): result += CLASP_CHARGES
	if tiny(deck, relics): result += HOURGLASS_CHARGES
	return result

static func least_pages(relics: Array[String]) -> int:
	return TINY_LEAST if "restless_hourglass" in relics else ELExpeditionRun.MIN_DECK

static func armies(profile: ELProfile, deck: Array[String], relics: Array[String], champion: Dictionary) -> Array:
	var result: Array = []
	var race := leading_race(profile, deck)
	if not race.is_empty():
		if "clan_banner" in relics: result.append({"race": race, "power": 1, "toughness": 1})
		if "elder_mask" in relics: result.append({"race": race, "power": 2, "toughness": 1, "flags": ["FS"]})
	if "handlers_whistle" in relics: result.append({"cheap": CHEAP, "power": 1, "toughness": 1})
	if "war_drum" in relics: result.append({"cheap": CHEAP, "power": 0, "toughness": 0, "flags": ["NSS"]})
	if "ogre_belt" in relics: result.append({"dear": DEAR, "power": 2, "toughness": 2, "flags": ["Trample"]})
	if "motley_cover" in relics and all_different(deck): result.append({"power": 1, "toughness": 1})
	if "burning_lens" in relics: result.append({"power": -1, "toughness": 0})
	if clasped(deck, relics): result.append({"power": CLASP_MIGHT, "toughness": CLASP_MIGHT})
	if tiny(deck, relics): result.append({"power": HOURGLASS_MIGHT, "toughness": HOURGLASS_MIGHT})
	if "spiked_gauntlet" in relics: result.append({"power": 2, "toughness": -1})
	if not champion.is_empty():
		result.append({"cards": [champion.card], "power": int(champion.power), "toughness": int(champion.toughness), "flags": champion.flags.duplicate()})
	return result

static func answers(faction: String, deck: Array[String], relics: Array[String], engravings: Dictionary) -> Array:
	var result: Array = []
	var cards := engravings.keys()
	cards.sort()
	for card: String in cards:
		if card not in deck: continue
		for key: String in engravings[card]:
			var row := {"on": timing(key), "cards": [card], "hurts": int(MARKS[mark(key)].get("hurts", 0)), "whom": 1, "casts": []}
			var spell := called(faction, key)
			if not spell.is_empty(): row.casts.append([spell, 0 if MARKS[mark(key)].get("self", false) else -1])
			result.append(row)
			if ("echoing_bell" if timing(key) == "cast" else "tomb_lantern") in relics: result.append(row.duplicate(true))
	return result.slice(0, ANSWERS)

static func boons(profile: ELProfile, faction: String, deck: Array[String], relics: Array[String], champion: Dictionary, engravings: Dictionary, foe := {}, twists: Array[String] = []) -> Array:
	var result := [{"potency": potency(profile, deck, relics), "armies": armies(profile, deck, relics, champion),
		"answers": answers(faction, deck, relics, engravings)}, _foe_boons(foe, profile)]
	for side: Dictionary in result:
		if "surge" in twists: side.potency = int(side.get("potency", 0)) + DAY_POTENCY
		for omen: String in twists:
			if not OMENS.has(omen): continue
			if not side.has("armies"): side.armies = []
			side.armies.append(OMENS[omen].duplicate(true))
	return result

const DAY_POTENCY := 2
## What a day's omen gives to the creatures of both heroes (ELExpeditionDaily).
const OMENS := {"might": {"power": 1, "toughness": 1, "flags": []}, "haste": {"power": 0, "toughness": 0, "flags": ["NSS"]},
	"wings": {"power": 0, "toughness": 0, "flags": ["Fly"]}, "thirst": {"power": 0, "toughness": 0, "flags": ["Lifetap"]},
	"blades": {"power": 2, "toughness": -1, "flags": []}}
## The most Cast and Death effects one side brings.
const ANSWERS := 28
## Rules 17: opponents build books too. How many inscriptions and how large a
## champion they bring, by act; the fourth lies beyond the last gate.
const FOE_MARKS := {"fight": [0, 0, 1, 2], "elite": [0, 0, 2, 3], "boss": [0, 0, 0, 3]}
const FOE_CHAMPION := {"fight": [0, 0, 0, 0], "elite": [0, 0, 2, 3], "boss": [0, 0, 0, 4]}

## Gives an opponent the inscriptions and the champion of their act, as
## `marks` and `champion`; the seed alone decides which.
static func arm(profile: ELProfile, opponent: Dictionary, kind: String, act: int, seed: int, more := 0, rules := ELExpeditionRun.SAVE_VERSION, crown := 0) -> void:
	var at := clampi(act, 1, 4) - 1
	var random := RandomNumberGenerator.new()
	random.seed = seed ^ 0x17a53d
	var cards: Array[String] = []
	for card: String in opponent.cards:
		if card not in cards: cards.append(card)
	cards.sort()
	var faction := str(opponent.faction)
	var marks: Dictionary = opponent.get("marks", {})
	# Who brings a champion of their own has inscribed the book as well.
	var armed := opponent.has("champion")
	for number in (0 if armed else int(FOE_MARKS[kind][at])) + more:
		# The more copies of a page, the likelier it is the one.
		var pool: Array[String] = []
		for card: String in cards:
			if not fitting(profile, faction, card, marks.get(card, []), rules).is_empty():
				for copy in opponent.cards.count(card): pool.append(card)
		if pool.is_empty(): break
		var card := pool[random.randi_range(0, pool.size() - 1)]
		var keys_now := fitting(profile, faction, card, marks.get(card, []), rules)
		if not marks.has(card): marks[card] = []
		marks[card].append(keys_now[random.randi_range(0, keys_now.size() - 1)])
	if not marks.is_empty(): opponent.marks = marks
	var size := int(FOE_CHAMPION[kind][at]) + (crown if kind != "fight" else 0)
	if armed:
		for key: String in ["power", "toughness"]: opponent.champion[key] += crown
	if size == 0 or armed: return
	var best := ""
	for card: String in cards:
		if not is_creature(profile, card) or "NoAttack" in ELCatalog.flags(profile.table("CombatCreatures")[card]): continue
		if best.is_empty() or opponent.cards.count(card) > opponent.cards.count(best): best = card
	if not best.is_empty(): opponent.champion = {"card": best, "power": size, "toughness": size, "flags": []}

## The potency an opponent brings into a duel.
static func foe_potency(profile: ELProfile, foe: Dictionary, twists: Array[String] = []) -> int:
	return int(_foe_boons(foe, profile).get("potency", 0)) + (DAY_POTENCY if "surge" in twists else 0)

static func _foe_boons(foe: Dictionary, profile: ELProfile = null) -> Dictionary:
	var result := {}
	if ELExpeditionPastSelf.is_one(foe): result = ELExpeditionPastSelf.boons(profile, foe)
	elif foe.has("champion"): result.armies = [{"cards": [foe.champion.card], "power": int(foe.champion.power), "toughness": int(foe.champion.toughness), "flags": foe.champion.flags.duplicate()}]
	if foe.has("marks") and not result.has("answers"):
		var deck: Array[String] = []
		deck.assign(foe.cards)
		result.answers = answers(str(foe.faction), deck, [], foe.marks)
	# The same effects seen from the other side of the field.
	for row: Dictionary in result.get("answers", []):
		row.whom = 0
		for called: Array in row.casts:
			if int(called[1]) == 0: called[1] = 1
	return result

## What an opponent's champion and inscriptions do, for the scout: of one page,
## or of the whole book with the pages named.
static func foe_lines(profile: ELProfile, foe: Dictionary, card := "") -> Array[String]:
	var result: Array[String] = []
	var leader: Dictionary = foe.get("champion", {})
	if not leader.is_empty() and card in ["", leader.card]:
		result.append(ELExpeditionContent.text(profile, "Champion", "Чемпион") + ("" if not card.is_empty() else ": " + ELEncyclopaedia.name(profile, leader.card)) + " %+d/%+d" % [int(leader.power), int(leader.toughness)] + ("" if leader.flags.is_empty() else ", " + trait_names(profile, leader.flags)))
	if card.is_empty() and ELExpeditionPastSelf.is_one(foe): result.append_array(ELExpeditionPastSelf.lines(profile, foe))
	for page: String in foe.get("marks", {}):
		if not card.is_empty() and page != card: continue
		for key: String in foe.marks[page]: result.append(("" if not card.is_empty() else ELEncyclopaedia.name(profile, page) + " · ") + line(profile, str(foe.faction), key, page))
	return result

## Whether relic `id` does something for `card`: what its description is about,
## shown on the cards themselves while the pointer rests on it.
static func reaches(profile: ELProfile, id: String, card: String, run: ELExpeditionRun) -> bool:
	var creature := is_creature(profile, card)
	match id:
		"harmony_fork", "burning_lens", "inkwell": return ELBattleBoons.can_raise(profile, card, run.venomous(), run.fair())
		"motley_cover", "book_clasp", "restless_hourglass": return creature or ELBattleBoons.can_raise(profile, card, run.venomous(), run.fair())
		"clan_banner", "elder_mask": return creature and str(profile.table("CombatCreatures")[card].get("Race", "")) == leading_race(profile, run.deck)
		"handlers_whistle", "war_drum": return creature and cost(profile, card) <= CHEAP
		"ogre_belt": return creature and cost(profile, card) >= DEAR
		"spiked_gauntlet": return creature
		"beast_collar": return card == str(run.champion.get("card", ""))
		"echoing_bell", "tomb_lantern":
			return run.card_engravings(card).any(func(key: String) -> bool: return timing(key) == ("cast" if id == "echoing_bell" else "death"))
	return false

## Relics that act on some cards and not on others.
const REACHING: Array[String] = ["harmony_fork", "burning_lens", "inkwell", "motley_cover", "book_clasp", "restless_hourglass", "clan_banner", "elder_mask",
	"handlers_whistle", "war_drum", "ogre_belt", "spiked_gauntlet", "beast_collar", "echoing_bell", "tomb_lantern"]

## Whether a relic could do anything for this book, now or a few pages later.
static func useful(profile: ELProfile, id: String, deck: Array[String], champion: Dictionary, engravings: Dictionary) -> bool:
	var creatures := deck.filter(func(card: String) -> bool: return is_creature(profile, card))
	match id:
		"clan_banner", "elder_mask", "spiked_gauntlet": return not creatures.is_empty()
		"handlers_whistle", "war_drum": return creatures.any(func(card: String) -> bool: return cost(profile, card) <= CHEAP)
		"beast_collar": return not champion.is_empty()
		"echoing_bell", "tomb_lantern":
			var wanted := "cast" if id == "echoing_bell" else "death"
			return engravings.values().any(func(borne: Array) -> bool: return borne.any(func(key: String) -> bool: return timing(key) == wanted))
	return true

## What the duel's boons add to a card of `side`, for its tooltip. What potency
## adds is in the spell's own text (ELBattleBoons.told).
static func duel_lines(duel: ELDuel, side: int, card: String) -> Array[String]:
	var result: Array[String] = []
	var held := ELBattleBoons.of(duel, side)
	if held.is_empty(): return result
	var profile := duel.profile
	var shape := ELBattleBoons.shape(duel, side, card)
	if not shape.is_empty() and (int(shape.power) != 0 or int(shape.toughness) != 0 or not shape.flags.is_empty()):
		var given: Array = shape.flags.filter(func(flag: String) -> bool: return TRAITS.has(flag))
		result.append(ELExpeditionContent.text(profile, "Arrives with %+d/%+d", "Приходит с %+d/%+d") % [int(shape.power), int(shape.toughness)] + ("" if given.is_empty() else ", " + trait_names(profile, given)))
	return result

## What the hero's inscriptions add to the rules of a card of `side`, as its
## text says it: "Cast: Draw a card." A relic that doubles one is counted.
static func rules_lines(duel: ELDuel, side: int, card: String, on := "") -> Array[String]:
	var result: Array[String] = []
	var times := {}
	for when_it_is: String in ["cast", "death"]:
		if not on.is_empty() and when_it_is != on: continue
		for answer: Dictionary in ELBattleBoons.of(duel, side).get("answers", []):
			if answer.on != when_it_is or card not in answer.cards: continue
			var told := ": ".join(answer_text(duel.profile, answer, card))
			if not told.is_empty(): times[told] = int(times.get(told, 0)) + 1
	for told: String in times: result.append(told + (" ×%d" % times[told] if times[told] > 1 else ""))
	return result

## Whether a creature of `side` has a Death effect. Asked for every figure on
## every frame.
static func falls_loud(duel: ELDuel, side: int, card: String) -> bool:
	if not duel.setup.has("boons") or side < 0: return false
	for answer: Dictionary in ELBattleBoons.of(duel, side).get("answers", []):
		if answer.on == "death" and card in answer.cards: return true
	return false

## When and what an inscription does, from a duel's answer or the event that
## tells of it: ["Cast", "Draw a card."], or [] for one of no inscription.
static func answer_text(profile: ELProfile, answer: Dictionary, card: String) -> PackedStringArray:
	var spell := "" if answer.casts.is_empty() else str(answer.casts[0][0])
	for key: String in keys():
		var row: Dictionary = MARKS[mark(key)]
		if timing(key) != answer.on or int(row.get("hurts", 0)) != int(answer.hurts): continue
		if mark(key) == "brood":
			if spell not in BROOD.values(): continue
		elif spell != str(row.get("card", "")): continue
		return PackedStringArray([when(profile, is_creature(profile, card), timing(key)), effect(profile, str(BROOD.find_key(spell)) if mark(key) == "brood" else "", key)])
	return PackedStringArray()
