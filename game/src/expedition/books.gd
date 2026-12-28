class_name ELExpeditionBooks
extends RefCounted
## The other books a hero can take on the road since rules 17. Each opens
## another way to play and is measured against the hero's first one: opening a
## book widens the choice and gives no lasting power. The first of a hero's
## books here opens once that hero has passed the first act's guardian, the
## second after the second act's (ELExpeditionTrials.reached).

## By the id of the hero's shipped book. pages: copies of each spell; marks:
## the inscriptions the book begins with; skills: beside the hero's own.
const BOOKS := {
	"PNameUSD": [
		{"id": "kinet_flock", "cover": "AVAS", "title": ["Flock", "Стая"], "way": ["Aviaks: many wings, few spells.", "Авиаки: много крыльев, мало колдовства."],
			"pages": {"AVMK": 4, "AVAS": 4, "AVSC": 3, "WLAR": 2, "STAT": 1, "HUNG": 2}},
		{"id": "kinet_slim", "title": ["Slim Volume", "Тонкий том"], "way": ["Ten pages that come back often.", "Десять страниц, которые часто возвращаются."],
			"pages": {"AVMK": 3, "AVSC": 2, "WLAR": 1, "LSUS": 2, "HUNG": 2}},
	],
	"PNameBSD": [
		{"id": "synthet_machines", "title": ["Great Machines", "Большие машины"], "way": ["Strong machines, and ether taken from the enemy.", "Сильные машины и эфир, отнятый у противника."],
			"pages": {"MCWY": 4, "BGVL": 2, "PTRS": 2, "MCWU": 2, "PWTP": 2, "ENFL": 4}},
		{"id": "synthet_scrap", "cover": "MCWU", "title": ["Scrapyard", "Свалка"], "way": ["Worms that sting as they die, and return.", "Черви, которые жалят при гибели и возвращаются."],
			"pages": {"MCWO": 4, "MCWU": 4, "JRRG": 3, "REPR": 2, "ENFL": 3}, "marks": {"MCWO": ["death:sting"]}},
	],
	"PNameGSD": [
		{"id": "vital_grove", "title": ["Grove", "Роща"], "way": ["Treants that heal and grow. A good home for a champion.", "Энты, которые лечатся и растут. Хороший дом для чемпиона."],
			"pages": {"TNSA": 4, "TANT": 4, "GRTN": 3, "ANTN": 1, "UPGD": 2, "MNDP": 2}},
		{"id": "vital_spores", "cover": "BEWR", "title": ["Spores", "Споры"], "way": ["Creatures given up for spells and damage.", "Создания, которых отдают ради заклинаний и урона."],
			"pages": {"SPFG": 4, "BEWR": 4, "TANT": 2, "TRAD": 2, "SACR": 1, "SHCL": 1, "MNDP": 2}, "marks": {"SPFG": ["death:insight"]}},
	],
	"PNameRSD": [
		{"id": "chaot_flame", "title": ["Flame", "Пламя"], "way": ["Burning spells behind a wall. They gain from potency.", "Жгучие заклинания за стеной. Их усиливает мощь."],
			"pages": {"ZAPP": 4, "FRWA": 3, "KBSH": 2, "WLBR": 3, "PRAT": 2, "ORSH": 2}, "marks": {"FRWA": ["cast:sting"]}},
		{"id": "chaot_rats", "cover": "DRAT", "title": ["Rat Pack", "Крысиная стая"], "way": ["Rats that grow angry together.", "Крысы, которые свирепеют вместе."],
			"pages": {"STRT": 4, "DRAT": 4, "PRAT": 2, "JYHD": 2, "LSST": 2, "ZAPP": 2}},
	],
}

## How each hero's first book plays.
const FIRST := {
	"PNameUSD": ["Marksmen, and tricks that win time.", "Стрелки и уловки, которые выигрывают время."],
	"PNameBSD": ["Small worms made strong.", "Мелкие черви, которых делают сильными."],
	"PNameGSD": ["Fingus, hornets and ticks.", "Фингусы, шершни и клещи."],
	"PNameRSD": ["Rats and small fires.", "Крысы и малый огонь."],
}

## The act a hero has to reach for the first and the second of these books.
const OPENS := [2, 3]

## A hero's other books, made from the shipped `row`. One with a page this game lacks is left out.
static func of(profile: ELProfile, row: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in BOOKS.get(str(row.id), []).size():
		var book: Dictionary = BOOKS[str(row.id)][index]
		var preset := row.duplicate(true)
		var cards: Array[String] = []
		for card: String in book.pages:
			for copy in int(book.pages[card]): cards.append(card)
		if not cards.all(func(card: String) -> bool: return ELExpeditionRun._valid_card(profile, card, str(row.faction))): continue
		preset.merge({"id": book.id, "hero": row.id, "name": "%s: %s" % [folk(profile, str(row.faction)), title(profile, book.id)], "cards": cards,
			"marks": book.get("marks", {}), "cover": book.get("cover", ""), "opens": OPENS[index]}, true)
		result.append(preset)
	return result

static func hero_of(id: String) -> String:
	for hero: String in BOOKS:
		for book: Dictionary in BOOKS[hero]:
			if book.id == id: return hero
	return id

static func _row(id: String) -> Dictionary:
	for book: Dictionary in BOOKS.get(hero_of(id), []):
		if book.id == id: return book
	return {"title": ["First Book", "Первая книга"], "way": FIRST.get(id, ["", ""])}

static func title(profile: ELProfile, id: String) -> String:
	return ELExpeditionContent.text(profile, _row(id).title[0], _row(id).title[1])

static func way(profile: ELProfile, id: String) -> String:
	return ELExpeditionContent.text(profile, _row(id).way[0], _row(id).way[1])

## "Kinets · Flock": the hero's people and the book.
static func full_name(profile: ELProfile, preset: Dictionary) -> String:
	return folk(profile, str(preset.get("faction", ""))) + " · " + title(profile, str(preset.get("id", "")))

static func folk(profile: ELProfile, faction: String) -> String:
	return ELExpeditionContent.text(profile, {"Blue": "Kinets", "Black": "Synthets", "Green": "Vitals", "Red": "Chaots"}.get(faction, faction),
		{"Blue": "Кинеты", "Black": "Синтеты", "Green": "Виталы", "Red": "Хаоты"}.get(faction, faction))

static func is_open(preset: Dictionary) -> bool:
	return ELExpeditionTrials.reached(hero_of(str(preset.id))) >= int(preset.get("opens", 1))

## What a run says when it opens books.
static func news(profile: ELProfile, ids: Array[String]) -> String:
	var names: Array[String] = []
	for id: String in ids: names.append(ELExpeditionContent.text(profile, "“%s”", "«%s»") % title(profile, id))
	return ELExpeditionContent.text(profile, "New starting book for this hero: %s", "Новая стартовая книга этого героя: %s") % ", ".join(names)

## How a closed book opens.
static func key_text(profile: ELProfile, preset: Dictionary) -> String:
	return ELExpeditionContent.text(profile, "Opens when this hero defeats the first act's guardian.", "Откроется, когда этот герой победит стража первого акта.") if int(preset.get("opens", 1)) == 2 \
		else ELExpeditionContent.text(profile, "Opens when this hero defeats the second act's guardian.", "Откроется, когда этот герой победит стража второго акта.")
