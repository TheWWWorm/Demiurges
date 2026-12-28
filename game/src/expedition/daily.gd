class_name ELExpeditionDaily
extends RefCounted
## The daily road: the date alone (UTC) decides the hero, the book, the level,
## the route and two rules of the day, so everyone walks the same journey. One
## rule helps or changes both sides, the other makes the road harder. The date's
## digest picks from the lists below by position: append to them only together
## with a new rules version, or the past days change.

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
}
const GIFTS: Array[String] = ["might", "haste", "surge", "ink", "strangers", "heirloom"]
const BURDENS: Array[String] = ["embers", "dear", "sturdy", "armed"]
## The day's level is one of the first four.
const LEVELS := 4

static func today() -> String: return Time.get_date_string_from_system(true)

static func valid_date(date: Variant) -> bool:
	if date is not String or date.length() != 10: return false
	var at := Time.get_unix_time_from_datetime_string(date + "T00:00:00")
	return at > 0 and Time.get_date_string_from_unix_time(at) == date

## {date, seed, preset, difficulty, twists}, or {} without the game's books.
static func road(profile: ELProfile, date: String) -> Dictionary:
	var books := ELExpeditionRun.books(profile)
	if books.is_empty() or not valid_date(date): return {}
	var digest := ("demiurges-daily-road-" + date).sha256_buffer()
	return {"date": date, "seed": digest.decode_u32(0), "preset": str(books[digest.decode_u16(4) % books.size()].id),
		"difficulty": str(ELExpeditionTrials.LEVELS[digest[6] % LEVELS]),
		"twists": [GIFTS[digest.decode_u16(8) % GIFTS.size()], BURDENS[digest.decode_u16(10) % BURDENS.size()]] as Array[String]}

static func create(profile: ELProfile, date: String) -> ELExpeditionRun:
	var day := road(profile, date)
	var run := ELExpeditionRun.new()
	if day.is_empty() or not run.create(profile, day.preset, day.seed, ELExpeditionRun.SAVE_VERSION, day.difficulty, {"daily": date, "twists": day.twists}): return null
	return run

static func title(profile: ELProfile, twist: String) -> String:
	return ELExpeditionContent.text(profile, TWISTS[twist][0], TWISTS[twist][1])

static func rule(profile: ELProfile, twist: String) -> String:
	return ELExpeditionContent.text(profile, TWISTS[twist][2], TWISTS[twist][3])
