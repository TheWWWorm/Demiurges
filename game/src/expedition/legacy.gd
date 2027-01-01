class_name ELExpeditionLegacy
extends RefCounted
## What outlives a journey besides the records: the last journeys themselves,
## and the opponent who ended the latest one. That opponent waits on the next
## road with the fallen hero's book beside them. And, for each act, the hero who
## last beat its guardian (past_self.gd), and other players' heroes who were
## fetched to hold one (rivals.gd). And how far each daily road was walked.

const FORMAT := "etherlords-expedition-legacy"
const KEPT := 50
## Other players' heroes already met, so that they do not come again soon.
const SEEN := 60
## Daily roads remembered: a year and a bit.
const DAYS := 400
const MAX_BYTES := 1024 * 1024
const FOE_KEYS := ["id", "title", "faction", "hero", "shape", "kind", "cards", "skills", "specialization", "arena", "level", "health",
	"scripts", "script_variables", "script_difficulty", "strategy_id", "strategy_title", "strategy_hint", "marks", "champion"]

static var path := "user://expedition-legacy.json"

static func _file() -> Dictionary:
	var result := {"history": [], "nemesis": {}, "selves": {}, "guests": {}, "seen": [], "fallen": {}, "outbox": {}, "days": {}, "scores": {}}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES: return result
	var raw: Variant = JSON.parse_string(file.get_as_text())
	if raw is not Dictionary or raw.get("format") != FORMAT: return result
	raw = ELMatchSave._integers(raw)
	if raw.get("history") is Array: result.history = raw.history.filter(func(row: Variant) -> bool: return valid_entry(row))
	if raw.get("nemesis") is Dictionary: result.nemesis = raw.nemesis
	for key: String in ["selves", "guests", "outbox", "fallen", "scores"]:
		if raw.get(key) is Dictionary: result[key] = raw[key]
	if raw.get("days") is Dictionary:
		for date: Variant in raw.days:
			if ELExpeditionDaily.valid_date(date) and _valid_day(raw.days[date]): result.days[date] = raw.days[date]
	else:
		# Daily roads walked before they had a table of their own.
		for row: Dictionary in result.history:
			if ELExpeditionDaily.valid_date(row.daily): _note_day(result.days, row)
	if raw.get("seen") is Array: result.seen = raw.seen.filter(func(id: Variant) -> bool: return id is String)
	return result

static func _write(data: Dictionary) -> bool:
	return ELSafeFile.write_bytes(path, JSON.stringify({"format": FORMAT}.merged(data)).to_utf8_buffer())

## The last journeys, the latest first.
static func history() -> Array: return _file().history

## The opponent waiting for the next journey, or {}.
static func nemesis(profile: ELProfile) -> Dictionary:
	return checked(profile, _file().nemesis)

## The hero who last beat each act's guardian, {act as text: ELExpeditionPastSelf.make}.
static func selves(profile: ELProfile) -> Dictionary: return _at_gates(profile, _file().selves)

## Other players' heroes waiting for the next journey, in the same form.
static func guests(profile: ELProfile) -> Dictionary: return _at_gates(profile, _file().guests)

## Everybody who may wait on a new road, for ELExpeditionRun.create.
static func waiting(profile: ELProfile) -> Dictionary:
	var foe := nemesis(profile)
	if foe.is_empty(): foe = checked(profile, _file().fallen)
	return {"nemesis": foe, "selves": selves(profile), "guests": guests(profile)}

static func keep_fallen(loss: Dictionary) -> void:
	var data := _file()
	if loss.is_empty() or loss.id in data.seen or not data.fallen.is_empty(): return
	data.fallen = loss
	_write(data)

static func keep_guest(guest: Dictionary) -> void:
	var data := _file()
	data.guests[str(guest.act)] = guest
	_write(data)

static func seen() -> Array: return _file().seen

## Heroes still to be told to the server, {act as text: account}.
static func outbox() -> Dictionary: return _file().outbox

static func sent(act: String, account: Dictionary) -> void:
	var data := _file()
	# A newer hero may have come since.
	if JSON.stringify(data.outbox.get(act)) != JSON.stringify(account): return
	data.outbox.erase(act)
	_write(data)

## The daily roads walked, the latest first: {date, tries, score (-1 where it was
## not counted), act, floor, won, beyond, preset, difficulty, foe} of the best try.
static func days() -> Array:
	var kept: Dictionary = _file().days
	var dates := kept.keys()
	dates.sort()
	dates.reverse()
	return dates.map(func(date: String) -> Dictionary: return {"date": date}.merged(kept[date]))

static func _note_day(kept: Dictionary, row: Dictionary) -> void:
	var before: Dictionary = kept.get(row.daily, {})
	var now := {"tries": int(before.get("tries", 0)) + 1, "score": int(row.get("score", -1))}
	for key: String in ["act", "floor", "won", "beyond", "preset", "difficulty", "foe"]: now[key] = row[key]
	var rank := func(day: Dictionary) -> Array: return [int(day.score), int(day.beyond), int(day.won), int(day.act), int(day.floor)]
	if not before.is_empty() and rank.call(before) >= rank.call(now):
		before.tries = now.tries
		return
	kept[row.daily] = now
	if kept.size() > DAYS: kept.erase(kept.keys().min())

static func _valid_day(row: Variant) -> bool:
	if row is not Dictionary: return false
	for key: String in ["tries", "score", "act", "floor"]:
		if row.get(key) is not int: return false
	for key: String in ["preset", "difficulty", "foe"]:
		if row.get(key) is not String: return false
	return row.get("won") is bool and row.get("beyond") is bool and row.difficulty in ELExpeditionTrials.LEVELS

## Results still to be told to the server, {the day, or "" for an ordinary
## journey: {points, told}}: of each only the best.
static func scores() -> Dictionary: return _file().scores

static func score_sent(board: String, points: int) -> void:
	var data := _file()
	if int(data.scores.get(board, {}).get("points", -1)) != points: return
	data.scores.erase(board)
	_write(data)

## Whether anything waits to be told to the server.
static func owes() -> bool:
	var data := _file()
	return not data.outbox.is_empty() or not data.scores.is_empty()

static func _at_gates(profile: ELProfile, saved: Dictionary) -> Dictionary:
	var result := {}
	for act in range(1, ELExpeditionRun.ACTS + 1):
		var former := ELExpeditionPastSelf.checked(profile, saved.get(str(act)), act)
		if not former.is_empty(): result[str(act)] = former
	return result

## Called whenever the journey has been saved. A finished one is entered once;
## a lost one leaves its victor behind, and a settled score is struck out.
static func note(run: ELExpeditionRun) -> void:
	if run == null or not run.building() or (not run.finished() and not run.nemesis_done and run.left_behind.is_empty()): return
	var data := _file()
	var changed := false
	if run.nemesis_done and not data.fallen.is_empty() and data.fallen.get("id") == run.nemesis.get("id"):
		data.seen.push_front(run.nemesis.id)
		data.seen = data.seen.slice(0, SEEN)
		data.fallen = {}
		changed = true
	if run.nemesis_done and str(data.nemesis.get("id", "")) == str(run.nemesis.get("id", "")) and not data.nemesis.is_empty():
		data.nemesis = {}
		changed = true
	if not run.left_behind.is_empty():
		var gate := str(run.left_behind.act)
		var former: Dictionary = run.left_behind.duplicate(true)
		if not former.account.is_empty(): data.outbox[gate] = former.account
		former.erase("account")
		data.selves[gate] = former
		changed = true
	# Another player's hero comes once, whoever wins.
	var met := str(run.act)
	if run.selves.has(met) and run.current == str(run.route()[-1][0].id) and (run.finished() or not run.left_behind.is_empty()) and not str(run.selves[met].foe.player).is_empty():
		var id := str(run.selves[met].id)
		if id not in data.seen:
			data.seen.push_front(id)
			data.seen = data.seen.slice(0, SEEN)
			changed = true
		if str(data.guests.get(met, {}).get("id", "")) == id:
			data.guests.erase(met)
			changed = true
	# A former self who won has had their turn: they return as the enemy now.
	if run.phase == "lost" and not run.returns_at(run.current) and run.selves.has(str(run.act)) and ELExpeditionPastSelf.is_one(run.opponent_at(run.current)):
		var kept: Variant = data.selves.get(str(run.act))
		if kept is Dictionary and str(kept.get("id", "")) == str(run.selves[str(run.act)].id):
			data.selves.erase(str(run.act))
			changed = true
	if run.finished():
		var entry := entry_of(run)
		if not data.history.any(func(row: Dictionary) -> bool: return row.id == entry.id):
			data.history.push_front(entry)
			data.history = data.history.slice(0, KEPT)
			if not run.daily.is_empty(): _note_day(data.days, entry)
			if entry.has("score") and entry.score > int(data.scores.get(run.daily, {}).get("points", 0)):
				data.scores[run.daily] = {"points": entry.score, "told": ELExpeditionScore.told(run)}
			var grudge := run.grudge()
			if not grudge.is_empty():
				data.nemesis = grudge
				# Only ordinary encounters can be reconstructed from the route.
				if run.act <= ELExpeditionRun.ACTS and not run.returns_at(run.current) and not ELExpeditionPastSelf.is_one(run.opponent_at(run.current)):
					var account := ELExpeditionWitness.account(run)
					if not account.is_empty(): data.outbox["f" + str(run.act)] = account
			changed = true
	if changed and _write(data): run.left_behind = {}

static func entry_of(run: ELExpeditionRun) -> Dictionary:
	var foe := run.opponent_at(run.current)
	var room: Dictionary = run._nodes.get(run.current, {})
	var score := ELExpeditionScore.of(run)
	var result := {"id": "%d-%d" % [run.begun, run.seed_value], "when": int(Time.get_unix_time_from_system()), "preset": str(run.preset.id), "difficulty": run.difficulty,
		"won": run.phase == "won" or run.act > ELExpeditionRun.ACTS, "beyond": run.act > ELExpeditionRun.ACTS and run.phase == "won", "act": run.act, "floor": int(room.get("floor", 0)), "seed": run.seed_value,
		"foe": str(foe.get("title", "")), "relics": run.relics.duplicate(), "champion": run._champion_text(), "deck": run.deck.duplicate(),
		"marks": run.engravings.duplicate(true), "daily": run.daily, "shards": run.shards.size()}
	if not score.is_empty(): result.score = int(score.points)
	if run.preset.has("day"): result.day_deck = str(run.preset.day)
	return result

static func valid_entry(row: Variant) -> bool:
	if row is not Dictionary: return false
	for key: String in ["id", "preset", "difficulty", "foe", "champion", "daily"]:
		if row.get(key) is not String: return false
	for key: String in ["won", "beyond"]:
		if row.get(key) is not bool: return false
	for key: String in ["when", "act", "floor", "seed", "shards"]:
		if row.get(key) is not int: return false
	if row.get("score", 0) is not int or row.get("day_deck", "") is not String: return false
	for key: String in ["relics", "deck"]:
		if row.get(key) is not Array or not row[key].all(func(id: Variant) -> bool: return id is String): return false
	return row.difficulty in ELExpeditionTrials.LEVELS and row.get("marks") is Dictionary and row.deck.size() <= ELExpeditionRun.MAX_DECK

## A returning opponent from a file, checked and with whole numbers whole; {}
## when it cannot be fought in this installation.
static func checked(profile: ELProfile, saved: Variant) -> Dictionary:
	if saved is not Dictionary or saved.is_empty(): return {}
	var raw: Dictionary = ELMatchSave._integers(saved)
	if raw.has("player") and (raw.player is not String or ELExpeditionRivals.clean_name(raw.player).is_empty()): return {}
	var foe: Variant = raw.get("foe")
	var hero: Variant = raw.get("hero")
	if raw.get("id") is not String or raw.get("kind") not in ["fight", "elite", "boss"] or foe is not Dictionary or hero is not Dictionary: return {}
	if not ELLuaSave._integer(raw.get("losses", 0), 0, 99): return {}
	if not ELLuaSave._integer(raw.get("act"), 1, ELExpeditionRun.ACTS) or not ELLuaSave._integer(raw.get("floor"), 1, 20): return {}
	if not _valid_foe(profile, foe) or not _valid_hero(profile, hero): return {}
	# Who holds the last gate is a matter of today's guardians.
	if raw.kind == "boss" and raw.act == ELExpeditionRun.ACTS and not ELExpeditionPastSelf.is_one(foe) and not ELExpeditionEncounters.last_guardian(foe.id): return {}
	# A battle script counts in fractions.
	for key: String in foe.get("script_variables", {}): foe.script_variables[key] = float(foe.script_variables[key])
	return raw

static func _valid_foe(profile: ELProfile, foe: Dictionary) -> bool:
	for key: Variant in foe:
		if key not in FOE_KEYS and not (ELExpeditionPastSelf.is_one(foe) and key in ELExpeditionPastSelf.KEYS): return false
	for key: String in ["id", "title", "faction", "hero", "shape", "kind", "specialization", "arena"]:
		if foe.get(key) is not String: return false
	if not ELLuaSave._integer(foe.get("level"), 1, 20) or not ELLuaSave._integer(foe.get("health"), 1, 999): return false
	if foe.kind not in ["hero", "monster"] or not ELCatalog.faction_known(profile, foe.faction) or not profile.table("CombatSceneDB").has(foe.arena): return false
	if not profile.table("HeroTemplates").has(foe.hero) or not (profile.table("Shapes").has(foe.shape) or (ELExpeditionPastSelf.is_one(foe) and foe.shape.is_empty())) or not ELSpecs.valid(profile, foe.specialization): return false
	if foe.get("skills") is not Dictionary or not ELHeroSkills.valid_ranks(profile, foe.skills): return false
	if foe.get("cards") is not Array or foe.cards.is_empty() or foe.cards.size() > 60: return false
	for card: Variant in foe.cards:
		if card is not String or ELCatalog.rule(profile, card).is_empty(): return false
	if foe.get("script_variables", {}) is not Dictionary or foe.get("script_difficulty", 0) not in [0, 1, 2]: return false
	for key: String in ["strategy_id", "strategy_title", "strategy_hint"]:
		if foe.get(key, "") is not String: return false
	if not _valid_arms(profile, foe) or (ELExpeditionPastSelf.is_one(foe) and not ELExpeditionPastSelf.valid(profile, foe)): return false
	if not foe.has("scripts"): return true
	if foe.scripts is not Array or foe.scripts.size() != 1 or foe.scripts[0] is not Dictionary: return false
	return foe.scripts[0].get("side") == 1 and foe.scripts[0].get("name") is String and ELExpeditionEncounters.known_script(profile, foe.scripts[0].name)

## The inscriptions and the champion an opponent brings by themselves.
static func _valid_arms(profile: ELProfile, foe: Dictionary) -> bool:
	if foe.get("marks", {}) is not Dictionary or foe.get("champion", {}) is not Dictionary: return false
	for card: Variant in foe.get("marks", {}):
		var marks: Variant = foe.marks[card]
		if card not in foe.cards or marks is not Array or marks.size() > 4: return false
		if not marks.all(func(key: Variant) -> bool: return ELExpeditionBuilds.valid(key)): return false
	if not foe.has("champion"): return true
	var champion: Dictionary = foe.champion
	var most := ELExpeditionBuilds.CHAMPION_LIMIT if ELExpeditionPastSelf.is_one(foe) else 9
	if champion.size() != 4 or not champion.has_all(["card", "power", "toughness", "flags"]): return false
	return champion.card in foe.cards and ELExpeditionBuilds.is_creature(profile, champion.card) \
		and ELLuaSave._integer(champion.power, 0, most) and ELLuaSave._integer(champion.toughness, 0, most) \
		and champion.flags is Array and champion.flags.all(func(flag: Variant) -> bool: return flag in ELExpeditionBuilds.TRAITS)

static func _valid_hero(profile: ELProfile, hero: Dictionary) -> bool:
	if hero.get("preset") is not String or ELDuelPresets.find(ELExpeditionRun.books(profile), hero.preset).is_empty(): return false
	if hero.get("deck") is not Array or hero.deck.is_empty() or hero.deck.size() > ELExpeditionRun.MAX_DECK or hero.get("marks") is not Dictionary: return false
	for card: Variant in hero.deck:
		if card is not String or not ELExpeditionThemes.usable(profile, card): return false
	for card: Variant in hero.marks:
		if card is not String or hero.marks[card] is not Array or not hero.marks[card].all(func(key: Variant) -> bool: return ELExpeditionBuilds.valid(key)): return false
	return true
