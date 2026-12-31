class_name ELExpeditionTrials
extends RefCounted
## The Expedition's difficulty since rules 17: a road without trials, then six
## levels. Each adds one rule and keeps those before it: first the easier start
## goes, then the purse and the camps, then the opponents grow, last the
## guardians. The
## highest level won with each starting book is kept in a small file, beside the
## furthest act of each hero, which opens the hero's other books.

const LEVELS := ["standard", "trial_1", "trial_2", "trial_3", "trial_4", "trial_5", "trial_6"]
const FULL_START := 1
const LEAN_PURSE := 2
const SHORT_RESTS := 2
const HARDY_FOES := 3
const SEASONED_FOES := 4
const MIGHTY_GUARDIANS := 5
const LORDS_WRATH := 6

## The opponents of the first acts on the road without trials.
const GENTLE_LIFE := 0.8
const GENTLE_ACTS := 2
const DEARER := 1.2
## Every duel finds the hero at full life, so later opponents are hardier than
## in the older rules, where wounds were carried on. The last guardian and
## those beyond have their own numbers.
const FRESH_LIFE := [1.0, 1.1, 1.25, 1.0]
## Ordinary and elite opponents' life in each act: books grow stronger along
## the road, so what stands against them does as well.
const FOE_LIFE := [1.15, 1.2, 1.25]
const GUARDIAN_LIFE := 1.25
const WRATH := 2
## What every trial adds to the Lady of Dragons beyond the Portal: whoever gets
## to her on a high trial brings a far stronger book.
const LADY_LEVEL := 1
const LADY_LIFE := 8
const LADY_CHAMPION := 2

const NAMES := [["Traveller", "Путник"], ["Trial I", "Испытание I"], ["Trial II", "Испытание II"], ["Trial III", "Испытание III"],
	["Trial IV", "Испытание IV"], ["Trial V", "Испытание V"], ["Trial VI", "Испытание VI"]]
const RULES := [
	["Opponents in the first two acts have 20% less life.", "У соперников первых двух актов на 20% меньше здоровья."],
	["Opponents in the first two acts have their full life.", "У соперников первых двух актов полное здоровье."],
	["Merchants charge 20% more, and resting at camp gives 1 less maximum life.", "Цены у торговцев выше на 20%, а отдых на привале даёт на 1 меньше к максимуму здоровья."],
	["Ordinary and elite opponents have 15% more life, 20% in the second act and 25% in the third.", "У обычных противников и элиты на 15% больше здоровья, во втором акте на 20%, в третьем на 25%."],
	["Ordinary and elite opponents are one level higher.", "Обычные противники и элита на уровень выше."],
	["Guardians have 25% more life.", "У стражей на 25% больше здоровья."],
	["The last guardians fight at their full strength.", "Последние стражи сражаются в полную силу."],
]

static var records_path := "user://expedition-records.json"

static func level(difficulty: String) -> int:
	return maxi(0, LEVELS.find(difficulty))

static func title(profile: ELProfile, difficulty: String) -> String:
	var row: Array = NAMES[level(difficulty)]
	return ELExpeditionContent.text(profile, row[0], row[1])

static func rule(profile: ELProfile, index: int) -> String:
	return ELExpeditionContent.text(profile, RULES[index][0], RULES[index][1])

## All the rules a level lays on the run.
static func rules(profile: ELProfile, difficulty: String) -> Array[String]:
	var result: Array[String] = []
	for index in range(1, level(difficulty) + 1): result.append(rule(profile, index))
	if result.is_empty(): result.append(rule(profile, 0))
	return result

static func harden(opponent: Dictionary, kind: String, trial: int, act: int) -> void:
	# A hero who once won here comes exactly as they were.
	if ELExpeditionPastSelf.is_one(opponent): return
	if not (kind == "boss" and act >= ELExpeditionRun.ACTS): opponent.health = ceili(int(opponent.health) * float(FRESH_LIFE[clampi(act, 1, 4) - 1]))
	if trial < FULL_START and act <= GENTLE_ACTS: opponent.health = ceili(int(opponent.health) * GENTLE_LIFE)
	if kind == "boss":
		if str(opponent.id) == ELExpeditionEncounters.LADY_ID:
			opponent.level = mini(20, int(opponent.level) + LADY_LEVEL * trial)
			opponent.health = int(opponent.health) + LADY_LIFE * trial
			for key: String in ["power", "toughness"]: opponent.champion[key] += trial / LADY_CHAMPION
		if trial >= MIGHTY_GUARDIANS: opponent.health = ceili(int(opponent.health) * GUARDIAN_LIFE)
		if trial >= LORDS_WRATH and act >= ELExpeditionRun.ACTS:
			if str(opponent.id) in ELExpeditionEncounters.WRATHFUL: opponent.script_difficulty = WRATH
			else: opponent.level = mini(20, int(opponent.level) + WRATH)
		return
	if trial >= HARDY_FOES: opponent.health = ceili(int(opponent.health) * float(FOE_LIFE[clampi(act, 1, 3) - 1]))
	if trial >= SEASONED_FOES and not opponent.has("scripts"): opponent.level = mini(20, int(opponent.level) + 1)

const REACHED := "act:"

## {book id: highest level won}.
static func records() -> Dictionary:
	var result := _file()
	for id: String in result.keys():
		if id.begins_with(REACHED): result.erase(id)
	return result

## The records and, as "act:<hero>", the furthest act of each hero.
static func _file() -> Dictionary:
	var result := {}
	if not FileAccess.file_exists(records_path): return result
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(records_path))
	if raw is not Dictionary: return result
	for id: Variant in raw:
		if id is String and ELLuaSave._integer(raw[id], 0, LEVELS.size() - 1): result[id] = int(raw[id])
	return result

static func best(preset: String) -> int:
	return int(records().get(preset, -1))

## The highest level won with any of the hero's books.
static func best_of(hero: String) -> int:
	var result := -1
	var all := records()
	for id: String in all:
		if ELExpeditionBooks.hero_of(id) == hero: result = maxi(result, int(all[id]))
	return result

static func reached(hero: String) -> int:
	return maxi(int(_file().get(REACHED + hero, 1)), 3 if best_of(hero) >= 0 else 1)

## Notes how far the run's hero has come; the ids of the books this opens.
## Runs under older rules count too: their guardians fell all the same.
static func note_act(run: ELExpeditionRun) -> Array[String]:
	var result: Array[String] = []
	if run == null or run.preset.is_empty() or not run.daily.is_empty(): return result
	var hero := ELExpeditionBooks.hero_of(str(run.preset.id))
	var before := reached(hero)
	if run.act <= before: return result
	var all := _file()
	all[REACHED + hero] = run.act
	if not ELSafeFile.write_bytes(records_path, JSON.stringify(all).to_utf8_buffer()): return result
	for index in ELExpeditionBooks.OPENS.size():
		if ELExpeditionBooks.OPENS[index] > before and ELExpeditionBooks.OPENS[index] <= run.act and index < ELExpeditionBooks.BOOKS.get(hero, []).size(): result.append(str(ELExpeditionBooks.BOOKS[hero][index].id))
	return result

## Notes a won run; true when it is a new best for its book. The road is won
## once the last gate falls, whatever happens beyond it.
static func note(run: ELExpeditionRun) -> bool:
	if run == null or not run.building() or not run.daily.is_empty() or not (run.phase in ["won", "portal"] or run.act > ELExpeditionRun.ACTS): return false
	var all := _file()
	var id := str(run.preset.id)
	if run.trial() <= int(all.get(id, -1)): return false
	all[id] = run.trial()
	return ELSafeFile.write_bytes(records_path, JSON.stringify(all).to_utf8_buffer())
