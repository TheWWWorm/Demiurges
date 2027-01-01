class_name ELExpeditionDaily
extends RefCounted
## The daily road: the date alone (UTC) decides the hero, the deck, the level,
## the route and the rules of the day, so everyone walks the same journey. Since
## rules 20 two days of three deal a deck of their own (ELExpeditionDayDecks) and
## a day has three rules: an omen over both heroes, a favour and a hardship. In
## rules 17-19 it had two, one of GIFTS and one of BURDENS. The date's digest
## picks from the lists below by position: append to them only together with a
## new rules version, or the past days change.

const TWISTS := {
	"might": ["Day of Might", "День мощи", "Every creature of both heroes arrives with +1/+1.", "Все создания обоих героев приходят с +1/+1."],
	"haste": ["Day of Haste", "День натиска", "Every creature of both heroes can act at once.", "Все создания обоих героев могут действовать сразу."],
	"surge": ["Day of Storms", "День бурь", "Spell potency +2 for both heroes.", "Сила заклинаний +2 у обоих героев."],
	"ink": ["Day of Ink", "День чернил", "Every spell found after a battle carries an inscription.", "На каждом заклинании в награде за бой есть надпись."],
	"strangers": ["Day of Strangers", "День странников", "Every battle offers a spell of another hero's magic.", "После каждого боя предлагают заклинание чужой магии."],
	"heirloom": ["Day of Heirlooms", "День наследства", "The gift for the road is a rare relic.", "Дар в дорогу — редкая реликвия."],
	"embers": ["Cold Camps", "Холодные костры", "Resting at camp gives half as much life.", "Отдых на привале даёт вдвое меньше здоровья."],
	"dear": ["Lean Markets", "Скудные рынки", "Merchants charge 50% more.", "Цены у торговцев выше на 50%."],
	"sturdy": ["Hardy Opponents", "Крепкие соперники", "Opponents have 20% more life.", "У соперников на 20% больше здоровья."],
	"armed": ["Schooled Opponents", "Учёные соперники", "Every opponent has one more inscription.", "У каждого соперника на одну надпись больше."],
	"wings": ["Day of Wings", "День крыльев", "Every creature of both heroes flies.", "Все создания обоих героев летают."],
	"thirst": ["Day of Blood", "День крови", "Every creature of both heroes is a Vampire.", "Все создания обоих героев — вампиры."],
	"blades": ["Day of Blades", "День клинков", "Every creature of both heroes arrives with 2 more power and 1 less health (at least 1).", "Атака всех созданий обоих героев больше на 2, а здоровье меньше на 1 (не ниже 1)."],
	"springs": ["Day of Springs", "День источников", "Both heroes begin every duel with one more ether channel.", "Оба героя начинают каждый бой с ещё одним эфирным каналом."],
	"plenty": ["Full Purse", "Полный кошель", "You set out with 100 more gold.", "В начале пути у вас на 100 золотых больше."],
	"leader": ["Born Leader", "Прирождённый вожак", "The creature your deck has most of is a champion with +2/+2 from the start.", "Создание, которого в вашей колоде больше всего, с самого начала — чемпион с +2/+2."],
	"scholar": ["Seasoned Hero", "Бывалый герой", "Your hero fights two levels higher.", "Уровень вашего героя в бою выше на два."],
	"ambush": ["Ambushes", "Засады", "Opponents always act first.", "Соперники всегда ходят первыми."],
	"crowned": ["Champions Abroad", "Чемпионы на дорогах", "Elites and guardians of every act bring a champion 2 points stronger than usual.", "Элита и стражи всех актов приводят чемпиона на 2 сильнее обычного."],
	"poor": ["Poor Spoils", "Скудная добыча", "Victories bring half as much gold.", "Победы приносят вдвое меньше золота."],
	"gates": ["Strong Gates", "Крепкие врата", "Guardians have 30% more life.", "У стражей на 30% больше здоровья."],
	"masters": ["Skilled Opponents", "Умелые соперники", "Opponents are one level higher.", "Соперники на уровень выше."],
}
const OMENS: Array[String] = ["might", "haste", "surge", "wings", "thirst", "blades", "springs"]
const FAVOURS: Array[String] = ["ink", "strangers", "heirloom", "plenty", "leader", "scholar"]
const HARDSHIPS: Array[String] = ["embers", "dear", "sturdy", "armed", "ambush", "crowned", "poor", "gates", "masters"]
const PLENTY := 100
const LEADER := 2
const SCHOLAR := 2
const CROWN := 2
const GATES := 1.3
const GIFTS: Array[String] = ["might", "haste", "surge", "ink", "strangers", "heirloom"]
const BURDENS: Array[String] = ["embers", "dear", "sturdy", "armed"]
## The day's level is one of the first four.
const LEVELS := 4

static func today() -> String: return Time.get_date_string_from_system(true)

static func valid_date(date: Variant) -> bool:
	if date is not String or date.length() != 10: return false
	var at := Time.get_unix_time_from_datetime_string(date + "T00:00:00")
	return at > 0 and Time.get_date_string_from_unix_time(at) == date

## {date, seed, preset, deck, difficulty, twists}, or {} without the game's books.
## The seed and the level are also worked out by the server (dayRoad in heroes.js).
static func road(profile: ELProfile, date: String, rules := ELExpeditionRun.SAVE_VERSION) -> Dictionary:
	var books := ELExpeditionRun.books(profile)
	if books.is_empty() or not valid_date(date): return {}
	var digest := ("demiurges-daily-road-" + date).sha256_buffer()
	var result := {"date": date, "seed": digest.decode_u32(0), "preset": str(books[digest.decode_u16(4) % books.size()].id), "deck": "",
		"difficulty": str(ELExpeditionTrials.LEVELS[digest[6] % LEVELS]),
		"twists": [GIFTS[digest.decode_u16(8) % GIFTS.size()], BURDENS[digest.decode_u16(10) % BURDENS.size()]] as Array[String]}
	if rules < ELExpeditionBuilds.FAIR_RULES: return result
	result.twists = [OMENS[digest.decode_u16(8) % OMENS.size()], FAVOURS[digest.decode_u16(10) % FAVOURS.size()], HARDSHIPS[digest.decode_u16(12) % HARDSHIPS.size()]] as Array[String]
	var decks := ELExpeditionDayDecks.DECKS.keys().filter(func(key: String) -> bool: return not ELDuelPresets.find(books, ELExpeditionDayDecks.DECKS[key].hero).is_empty())
	var pick := digest.decode_u16(14) % (books.size() + decks.size())
	if pick < books.size(): result.preset = str(books[pick].id)
	else:
		result.deck = str(decks[pick - books.size()])
		result.preset = str(ELExpeditionDayDecks.DECKS[result.deck].hero)
	return result

## The book the day's hero sets out with.
static func preset(profile: ELProfile, day: Dictionary) -> Dictionary:
	var row := ELDuelPresets.find(ELExpeditionRun.books(profile), str(day.get("preset", "")))
	return row if row.is_empty() or str(day.get("deck", "")).is_empty() else ELExpeditionDayDecks.dress(profile, row, day.deck)

static func deck_title(profile: ELProfile, row: Dictionary) -> String:
	return ELExpeditionBooks.folk(profile, str(row.get("faction", ""))) + " · " + ELExpeditionDayDecks.text(profile, row.day, "title") if row.has("day") else ELExpeditionBooks.full_name(profile, row)

static func deck_way(profile: ELProfile, row: Dictionary) -> String:
	return ELExpeditionDayDecks.text(profile, row.day, "way") if row.has("day") else ELExpeditionBooks.way(profile, str(row.get("id", "")))

static func create(profile: ELProfile, date: String) -> ELExpeditionRun:
	var day := road(profile, date)
	var run := ELExpeditionRun.new()
	if day.is_empty() or not run.create(profile, day.preset, day.seed, ELExpeditionRun.SAVE_VERSION, day.difficulty, {"daily": date, "twists": day.twists, "deck": day.deck}): return null
	return run

static func title(profile: ELProfile, twist: String) -> String:
	return ELExpeditionContent.text(profile, TWISTS[twist][0], TWISTS[twist][1])

static func rule(profile: ELProfile, twist: String) -> String:
	return ELExpeditionContent.text(profile, TWISTS[twist][2], TWISTS[twist][3])
