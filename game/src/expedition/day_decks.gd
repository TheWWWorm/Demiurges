class_name ELExpeditionDayDecks
extends RefCounted
## Starting decks that only the daily road deals, since rules 20: each with its
## own idea, many with another hero's magic in it. Nothing opens them. The date
## picks by position (ELExpeditionDaily.road): a deck added, moved or taken out
## needs new rules, or the days behind change.

## hero: whose face, skills and rooms; pages: copies of each spell, 16 in all;
## marks: inscriptions the deck begins with.
const DECKS := {
	"kobold_camp": {"hero": "PNameRSD", "cover": "KBWR", "title": ["Kobold Camp", "Лагерь кобольдов"], "way": ["Kobolds that fight for each other.", "Кобольды, которые сильны вместе."],
		"pages": {"KBWR": 4, "KBSH": 4, "KBEL": 3, "KBGD": 1, "JYHD": 2, "ZAPP": 2}},
	"orc_clan": {"hero": "PNameRSD", "cover": "ORWR", "title": ["Orc Clan", "Клан орков"], "way": ["Shamans hold the line until the warriors come.", "Шаманы держат оборону, пока не придут воины."],
		"pages": {"ORSH": 4, "ORGD": 3, "ORWR": 2, "WLBR": 3, "STRG": 2, "ZAPP": 2}},
	"night_wings": {"hero": "PNameRSD", "cover": "BATT", "title": ["Night Wings", "Ночные крылья"], "way": ["Bats above, wolves below.", "Летучие мыши в небе, волки на земле."],
		"pages": {"BATT": 4, "GBAT": 2, "NWLF": 4, "WLBR": 2, "LSST": 2, "ZAPP": 2}},
	"furnace": {"hero": "PNameRSD", "cover": "WLMG", "title": ["Furnace", "Горнило"], "way": ["Walls of magma, an ogre behind them, and fire over both.", "Стены магмы, за ними людоед, а сверху огонь."],
		"pages": {"WLBR": 4, "WLMG": 2, "GROG": 3, "FRWA": 3, "ZAPP": 4}, "marks": {"WLBR": ["death:sting"]}},
	"ogre_feast": {"hero": "PNameRSD", "cover": "GROG", "title": ["Ogre Feast", "Пир людоедов"], "way": ["Few creatures, all of them huge.", "Созданий мало, но все огромные."],
		"pages": {"GROG": 4, "OGKN": 1, "WLBR": 4, "GEYS": 3, "ZAPP": 2, "CRBL": 2}},
	"sky_raiders": {"hero": "PNameRSD", "cover": "AVAS", "title": ["Sky Raiders", "Небесные налётчики"], "way": ["Chaot fire and hired Aviaks.", "Огонь хаотов и наёмные авиаки."],
		"pages": {"AVMK": 4, "AVAS": 4, "WLBR": 2, "ZAPP": 2, "FRWA": 2, "LSST": 2}},
	"hive": {"hero": "PNameGSD", "cover": "BEWR", "title": ["Hive", "Улей"], "way": ["Bees by themselves are weak. They are never by themselves.", "Одна пчела слаба. Но одной она не бывает."],
		"pages": {"BEWR": 4, "BEWK": 2, "BEQN": 2, "MOBE": 1, "MAHO": 3, "UPGD": 2, "MNDP": 2}},
	"tick_nest": {"hero": "PNameGSD", "cover": "TIWR", "title": ["Tick Nest", "Гнездо клещей"], "way": ["Ticks that feed one another.", "Клещи, которые кормят друг друга."],
		"pages": {"TIWR": 4, "TIWK": 2, "TIQN": 2, "MOTI": 1, "BEWR": 3, "UPGD": 2, "MNDP": 2}},
	"serpents": {"hero": "PNameGSD", "cover": "LASN", "title": ["Serpents", "Змеиный клубок"], "way": ["Cheap snakes whose bite is remembered.", "Дешёвые змеи, чей укус запоминают."],
		"pages": {"GRSN": 2, "TRSN": 3, "SWSN": 3, "LASN": 4, "SHCL": 2, "BLSS": 2}},
	"fungus_garden": {"hero": "PNameGSD", "cover": "GIFG", "title": ["Fingus Garden", "Сад фингусов"], "way": ["Nothing here walks, and everything spits.", "Здесь никто не ходит, зато все плюются."],
		"pages": {"SPFG": 4, "CAFG": 2, "GIFG": 4, "GRFG": 1, "TNSA": 2, "UPGD": 2, "MNDP": 1}, "marks": {"SPFG": ["death:burst"], "GIFG": ["cast:insight"]}},
	"watching_eyes": {"hero": "PNameGSD", "cover": "BEHD", "title": ["Watching Eyes", "Недобрый глаз"], "way": ["Hold on until the Beholders look down.", "Продержитесь, пока не взглянут злобоглазы."],
		"pages": {"BEHD": 3, "TNSA": 4, "TANT": 3, "MNDP": 3, "MAHO": 2, "MNTP": 1}, "marks": {"TNSA": ["death:insight"]}},
	"grafted_steel": {"hero": "PNameGSD", "cover": "MCWU", "title": ["Grafted Steel", "Привитая сталь"], "way": ["Synthet worms raised on forest blessings.", "Черви синтетов, вскормленные благословениями леса."],
		"pages": {"MCWO": 4, "MCWU": 4, "MCWY": 2, "UPGD": 2, "SHCL": 2, "MNDP": 2}},
	"gibberlings": {"hero": "PNameUSD", "cover": "GBGN", "title": ["Gibberling Gang", "Банда гибберлинов"], "way": ["They hit hard and break easily.", "Бьют сильно, ломаются легко."],
		"pages": {"GBBR": 4, "GBIN": 4, "GBGN": 3, "WLAR": 2, "SCSK": 1, "LSUS": 2}, "marks": {"GBIN": ["death:sting"]}},
	"seance": {"hero": "PNameUSD", "cover": "WRSP", "title": ["Seance", "Спиритический сеанс"], "way": ["Spirits, each with a trade of its own.", "Призраки, и у каждого своё ремесло."],
		"pages": {"WRSP": 4, "SHSP": 3, "CLSP": 1, "WZSP": 1, "WLAR": 3, "AVSC": 2, "LSUS": 2}},
	"four_winds": {"hero": "PNameUSD", "cover": "EREL", "title": ["Elements", "Стихии"], "way": ["A wall, a little patience, then an elemental.", "Стена, немного терпения, а потом элементаль."],
		"pages": {"FREL": 3, "EREL": 3, "WLAR": 4, "WLBZ": 2, "LSUS": 2, "HUNG": 2}},
	"halos": {"hero": "PNameUSD", "cover": "SEHL", "title": ["Halos", "Нимбы"], "way": ["Ether thieves and the marksmen they cover.", "Похитители эфира и стрелки под их защитой."],
		"pages": {"RVHL": 3, "SEHL": 4, "SWHL": 1, "AVMK": 4, "LSUS": 2, "HUNG": 2}},
	"cold_grove": {"hero": "PNameUSD", "cover": "TANT", "title": ["Cold Grove", "Холодная роща"], "way": ["Treants of the Vitals under Kinet ice.", "Древни виталов под ледяной бронёй кинетов."],
		"pages": {"TNSA": 4, "TANT": 4, "GRTN": 2, "TGSK": 2, "STAT": 2, "LSUS": 2}},
	"menagerie": {"hero": "PNameUSD", "cover": "SWSN", "title": ["Menagerie", "Зверинец"], "way": ["One beast of every kind.", "Каждой твари по одной."],
		"pages": {"AVAS": 1, "GBBR": 1, "SWSN": 1, "HOPR": 1, "BGVL": 1, "PRAT": 1, "TANT": 1, "BATT": 1, "MCWU": 1, "WRSP": 1, "WLAR": 1, "AVMK": 1, "LASN": 1, "LSUS": 1, "ZAPP": 1, "HUNG": 1}},
	"hoppers": {"hero": "PNameBSD", "cover": "HOPR", "title": ["Hoppers", "Прыгуны"], "way": ["Quick machines that are hard to keep down.", "Быстрые машины, которые не лежат подолгу."],
		"pages": {"MNHP": 4, "HOPR": 4, "MXHP": 1, "JRRG": 2, "ENFL": 3, "DRGS": 2}},
	"iron_guard": {"hero": "PNameBSD", "cover": "IRAB", "title": ["Iron Guard", "Железная стража"], "way": ["Abominations, mended as fast as they are broken.", "Исчадия, которых чинят быстрее, чем ломают."],
		"pages": {"BRAB": 4, "IRAB": 3, "STAB": 1, "MCWO": 2, "REPR": 2, "ENFL": 4}},
	"fast_wheels": {"hero": "PNameBSD", "cover": "BGVL", "title": ["Fast Wheels", "Быстрые колёса"], "way": ["Attack every round, or they fall apart.", "Атакуйте каждый раунд, иначе они развалятся."],
		"pages": {"SMVL": 4, "BGVL": 4, "MCWO": 2, "PWTP": 2, "ENFL": 2, "IMMB": 2}, "marks": {"BGVL": ["death:sting"]}},
	"toxic_clouds": {"hero": "PNameBSD", "cover": "DRGS", "title": ["Toxic Clouds", "Ядовитые облака"], "way": ["Gases wear the enemy down while the worms dig in.", "Газы изматывают врага, пока черви окапываются."],
		"pages": {"DRGS": 3, "FRGS": 1, "WETX": 2, "WLIL": 2, "MCWU": 4, "MCWO": 4}},
	"pale_visit": {"hero": "PNameBSD", "cover": "SMFX", "title": ["Pale Visitors", "Бесцветные гости"], "way": ["Colourless creatures that come and go between planes.", "Бесцветные создания, которые ходят между планами."],
		"pages": {"SMFX": 4, "SMTG": 3, "OUD1": 2, "MCWO": 4, "ENFL": 3}},
	"plague_and_steel": {"hero": "PNameBSD", "cover": "PRAT", "title": ["Plague and Steel", "Чума и сталь"], "way": ["Chaot rats follow the worms.", "За червями идут крысы хаотов."],
		"pages": {"STRT": 4, "PRAT": 2, "DRAT": 2, "MCWU": 4, "JRRG": 2, "ENFL": 2}},
}

static func text(profile: ELProfile, key: String, what: String) -> String:
	return ELExpeditionContent.text(profile, DECKS[key][what][0], DECKS[key][what][1])

static func cards(key: String) -> Array[String]:
	var result: Array[String] = []
	for card: String in DECKS[key].pages:
		for copy in int(DECKS[key].pages[card]): result.append(card)
	return result

## The hero's own book `row` with the day's pages in it. Its id stays: saves
## and the scoreboard know the hero by it, `day` names the deck.
static func dress(profile: ELProfile, row: Dictionary, key: String) -> Dictionary:
	if not DECKS.has(key) or str(row.get("id", "")) != DECKS[key].hero: return {}
	var result := row.duplicate(true)
	result.merge({"day": key, "cards": cards(key), "marks": DECKS[key].get("marks", {}), "cover": DECKS[key].cover,
		"name": "%s: %s" % [ELExpeditionBooks.folk(profile, str(row.faction)), text(profile, key, "title")]}, true)
	return result
