class_name ELExpeditionScore
extends RefCounted
## A journey as one number. It is counted from the choices made on the road
## alone (ELExpeditionRun.journal), so the server counts the same from what it
## is told (countScore in heroes.js): change both together.
##
## Rooms left behind, duels won, quick ones a little more, elites, guardians
## and the road itself give points; each trial adds a fifth.

const ROOM := 10
const WIN := 40
const ELITE := 30
## Every round under this many adds SWIFT points.
const SWIFT_ROUNDS := 15
const SWIFT := 2
## Times the act.
const GUARDIAN := 150
const ROAD := 500
const TRIAL_PERCENT := 20
const LAST_FLOOR := [8, 8, 8, 3]

## {points, rooms, wins, elites, swift, guardians, won, beyond, act, floor}, or
## {} for a journey whose choices were not kept from its first room on.
static func count(told: Array, trial: int) -> Dictionary:
	var result := {"points": 0, "rooms": 0, "wins": 0, "elites": 0, "swift": 0, "guardians": 0, "won": false, "beyond": false, "act": 1, "floor": 0}
	var beaten := false
	var elite := false
	for step: Variant in told:
		if step is not String: return {}
		if step.begins_with("n:"):
			var place := (step as String).substr(2).split("-")
			if place.size() != 3: return {}
			var last: bool = result.floor == LAST_FLOOR[result.act - 1]
			if last and (not beaten or result.act == LAST_FLOOR.size()): return {}
			var act: int = result.act + int(last)
			var floor_number: int = 1 if last else result.floor + 1
			if int(place[0]) != act or int(place[1]) != floor_number: return {}
			if result.floor > 0: result.rooms += 1
			result.act = act
			result.floor = floor_number
			beaten = false
			elite = false
		elif step.begins_with("c:elite:"): elite = true
		elif step.begins_with("w:"):
			if result.floor == 0 or beaten: return {}
			beaten = true
			result.wins += 1
			result.elites += int(elite)
			result.swift += maxi(0, SWIFT_ROUNDS - int((step as String).get_slice(":", 1)))
			if result.floor == LAST_FLOOR[result.act - 1]:
				result.guardians += GUARDIAN * result.act
				if result.act == 3: result.won = true
				if result.act == 4: result.beyond = true
	var points: int = result.rooms * ROOM + result.wins * WIN + result.elites * ELITE + result.swift * SWIFT + result.guardians + (ROAD if result.won else 0)
	result.points = points * (100 + TRIAL_PERCENT * trial) / 100
	return result

static func of(run: ELExpeditionRun) -> Dictionary:
	return count(run.journal, run.trial()) if run.building() and not run.journal.is_empty() else {}

## What the server is told of a finished journey.
static func told(run: ELExpeditionRun) -> Dictionary:
	return {"preset": str(run.preset.id), "seed": run.seed_value, "difficulty": run.difficulty, "log": run.journal.duplicate()}

static func text(points: int) -> String:
	return "%d %03d" % [points / 1000, points % 1000] if points >= 1000 else str(points)

## What the points came from, for the end of a journey.
static func lines(profile: ELProfile, score: Dictionary, trial: int) -> Array:
	var rows := []
	var add := func(en: String, ru: String, points: int) -> void: if points > 0: rows.append([ELExpeditionContent.text(profile, en, ru), points])
	add.call("Rooms passed: %d" % score.rooms, "Пройдено комнат: %d" % score.rooms, score.rooms * ROOM)
	add.call("Duels won: %d" % score.wins, "Выиграно боёв: %d" % score.wins, score.wins * WIN)
	add.call("Elites defeated: %d" % score.elites, "Повержено элитных противников: %d" % score.elites, score.elites * ELITE)
	add.call("Quick victories", "Быстрые победы", score.swift * SWIFT)
	add.call("Guardians defeated", "Повержены стражи", score.guardians)
	add.call("The road won", "Поход выигран", ROAD if score.won else 0)
	var plain := 0
	for row: Array in rows: plain += row[1]
	add.call(ELExpeditionTrials.title(profile, str(ELExpeditionTrials.LEVELS[trial])) + ": +%d%%" % (TRIAL_PERCENT * trial), ELExpeditionTrials.title(profile, str(ELExpeditionTrials.LEVELS[trial])) + ": +%d%%" % (TRIAL_PERCENT * trial), score.points - plain)
	return rows
