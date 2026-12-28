class_name ELExpeditionThemes
extends RefCounted
## What pages have in common, across all four races: the study paths and the
## families of spells below. Rules 17 offer pages of the theme a book already
## follows and sell folios, three pages of one theme at once. A theme only
## chooses which printed spells are offered; it changes no card.

## id: {title [English, Russian], cards}. A spell may stand in several.
const FAMILIES := {
	"gas": {"title": ["Gases and Toxins", "Газы и токсины"], "cards": ["DRGS", "DPGS", "FRGS", "SFGS", "WETX", "STTX", "ENVM"]},
	"fire": {"title": ["Fire and Lightning", "Огонь и молнии"], "cards": ["ZAPP", "FRWA", "TREM", "FRBL", "RNST", "COMT", "FRST", "LGST", "CLIG", "ERQA", "WNFL", "SNOV", "CTST"]},
	"fallen": {"title": ["Return of the Fallen", "Возвращение павших"], "cards": ["JRRG", "REPR", "RPST", "RBRT", "SCBR", "BDEX", "QKFX", "WTLK", "BRGR"]},
	"sacrifice": {"title": ["Sacrifice", "Жертвоприношение"], "cards": ["CANV", "CMBN", "SACR", "ETTD", "SPLK", "TRAD", "BROT", "CNBL", "WHAS", "BASO", "SPWB"]},
	"growth": {"title": ["One Strong Creature", "Одно сильное создание"], "cards": ["LSST", "STRG", "MGHT", "UPGD", "SHCL", "SHSK", "SCSK", "TGSK", "STAT", "PSBR", "SHFR", "OVRL", "TWEN", "SLRP", "AILK", "CLFR", "SPWR"]},
	"host": {"title": ["The Whole Army", "Всё войско"], "cards": ["JYHD", "DOMN", "STWO", "ENWO", "CRBL", "HAST", "VTLY", "IMML", "ASLT"]},
	"siege": {"title": ["Walls and Forests", "Стены и леса"], "races": ["Wall"], "cards": ["DNFR", "DRFR", "ANFR", "HOAM", "FLOD", "SMOK", "LSDS", "FOGG"]},
	"springs": {"title": ["Ether Springs", "Источники эфира"], "cards": ["MNDP", "MNTP", "MNDW", "SNRG", "SNCR", "SNHG", "GEYS", "VOLC", "MNBR", "MNST", "MNTX", "MNVR", "BLNC", "JUST"]},
	"drought": {"title": ["Ether Drought", "Эфирная засуха"], "cards": ["PWTP", "LQRL", "INCR", "BRRL", "MNBN", "MNTH", "SPTR", "TPLF"]},
	"oblivion": {"title": ["Forgotten Spells", "Забытые заклинания"], "cards": ["NOIS", "MDWP", "CURS", "MALS", "BANN", "THIF", "MDBL"]},
	"insight": {"title": ["Many Pages", "Много страниц"], "cards": ["RECL", "LSPC", "FRWN", "BASO", "TRLB", "ENLH", "SACR"]},
	"frailty": {"title": ["Weakness and Madness", "Слабость и безумие"], "cards": ["ENFL", "IMMB", "DISM", "DWND", "FAIL", "WEAK", "IRRT", "MDNS", "HUNG", "CRHG", "PALN"]},
	"banishing": {"title": ["Unsummoning", "Развоплощение"], "cards": ["LSUS", "UNSM", "GRUN", "EXIL", "ICST", "GLDT", "FOGG"]},
	"mending": {"title": ["Healing", "Исцеление"], "cards": ["LSHE", "HEAL", "GRHE", "SYMB", "COPL", "SPWB", "AILK", "TPLF"]},
}
const COLOURS: Array[String] = ["Red", "Green", "Blue", "Black"]
## A book follows a theme from this many pages its owner has added.
const FOLLOWS_AT := 2
const FOLIO := 3
## The most a page of a folio costs in each act.
const CEILING := [4, 6, 9]

static var _cards := {}

## {theme: its usable spells}, the narrowest themes first.
static func all(profile: ELProfile) -> Dictionary:
	if profile == null or profile.id != "el2": return {}
	var key := profile.get_instance_id()
	if _cards.get("of") == key: return _cards.themes
	var found := {}
	var spells := profile.table("CombatSpells")
	for id: String in FAMILIES:
		var cards: Array[String] = []
		for code: String in spells:
			var race := str(profile.table("CombatCreatures").get(code, {}).get("Race", ""))
			if (code in FAMILIES[id].cards or (not race.is_empty() and race in FAMILIES[id].get("races", []))) and usable(profile, code): cards.append(code)
		cards.sort()
		if not cards.is_empty(): found[id] = cards
	for definition: Dictionary in ELExpeditionPaths.DEFINITIONS: found[definition.id] = ELExpeditionPaths.find(profile, definition.id).cards
	var order := found.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return found[a].size() < found[b].size() or (found[a].size() == found[b].size() and a < b))
	var themes := {}
	for id: String in order: themes[id] = found[id]
	_cards = {"of": key, "themes": themes}
	return themes

## The narrowest theme `card` belongs to, or "".
static func of(profile: ELProfile, card: String) -> String:
	var themes := all(profile)
	for id: String in themes:
		if card in themes[id]: return id
	return ""

static func title(profile: ELProfile, id: String) -> String:
	var russian := int(ELRemakeText.language(profile) == "ru")
	if FAMILIES.has(id): return FAMILIES[id].title[russian]
	return str(ELExpeditionPaths.find(profile, id).get("title", ""))

static func colour(profile: ELProfile, card: String) -> String:
	return str(profile.table("CombatSpells").get(card, {}).get("Color", ""))

static func foreign(profile: ELProfile, card: String, faction: String) -> bool:
	return colour(profile, card) in COLOURS and colour(profile, card) != faction

## A spell some hero could write in a book, whichever hero that is.
static func usable(profile: ELProfile, card: String) -> bool:
	var own := colour(profile, card)
	return ELDuelCosts.spell_allowed(profile, card, own if own in COLOURS else COLOURS[0]) and not ELCatalog.rule(profile, card).is_empty()

## The pages of `deck` that were not in the book the journey began with.
static func added(deck: Array[String], first: Array) -> Array[String]:
	var result := deck.duplicate()
	for card: String in first: result.erase(card)
	return result

## The theme most of the added pages share; the narrowest among equals.
static func followed(profile: ELProfile, deck: Array[String], first: Array) -> String:
	var pages := added(deck, first)
	var best := ""
	var most := FOLLOWS_AT - 1
	var themes := all(profile)
	for id: String in themes:
		var count := pages.filter(func(card: String) -> bool: return card in themes[id]).size()
		if count > most:
			best = id
			most = count
	return best

## Three pages of theme `id` out of `pool`, or [] if it holds too few. One
## page may come twice, and at most one is as scarce as `scarce`.
static func folio(profile: ELProfile, id: String, pool: Array[String], act: int, random: RandomNumberGenerator) -> Array[String]:
	var spells := profile.table("CombatSpells")
	var options := pool.filter(func(card: String) -> bool:
		return card in all(profile)[id] and ELEncyclopaedia.cost(profile, card) <= int(CEILING[mini(act, 3) - 1]) and (act > 1 or str(spells[card].get("Rarity", "")) != "Unique"))
	var result: Array[String] = []
	var scarce := "Rare" if act == 1 else "Unique"
	while result.size() < FOLIO and not options.is_empty():
		var card: String = options.pop_at(random.randi_range(0, options.size() - 1))
		var rarity := str(spells[card].get("Rarity", ""))
		if rarity == scarce: options.assign(options.filter(func(other: String) -> bool: return str(spells[other].get("Rarity", "")) != scarce))
		result.append(card)
		if rarity in ["Common", "Cantrip"] and result.size() == 1 and random.randi_range(0, 1) == 0: result.append(card)
	return result if result.size() == FOLIO else ([] as Array[String])

## The pages a folio takes the place of: of the same kind and about the same
## cost, first those the journey began with. `kept` are never given up.
static func replaced(profile: ELProfile, deck: Array[String], first: Array, pages: Array[String], kept: Array[String]) -> Array[String]:
	var result: Array[String] = []
	var left := deck.duplicate()
	var fresh := added(deck, first)
	for page: String in pages:
		var best := ""
		var least := INF
		for card: String in left:
			if card in kept or card in pages: continue
			var worth := absf(ELEncyclopaedia.cost(profile, card) - ELEncyclopaedia.cost(profile, page))
			if ELExpeditionBuilds.is_creature(profile, card) != ELExpeditionBuilds.is_creature(profile, page): worth += 20.0
			if card in fresh: worth += 100.0
			worth -= 0.1 * left.count(card)
			if worth < least or (worth == least and card < best):
				best = card
				least = worth
		if best.is_empty(): break
		left.erase(best)
		result.append(best)
	return result
