class_name ELThronesGame
extends RefCounted
## A table of Four Thrones: the war, the people and computers who lead its four
## sides, and the orders the people gave. The same seed and orders give the same
## war on every machine, so a saved game is only those, and continuing it plays
## them again. Online the host stamps every order with the step it belongs to,
## and each guest plays the same steps (see ELThronesOnline).

signal seats_changed(seat: int)

const R := preload("res://src/autochess/thrones_rules.gd")
const SAVE_PATH := "user://autochess-thrones.json"
## A save of other rules cannot be played again.
const VERSION := 6
## The seat of a player alone with three computers.
const SEAT := 3
## What people may ask for and what each order takes: i a whole number, f a
## place on the field, s a word.
const ORDERS := {"recruit": "iii", "move": "iiiii", "sell": "iii", "refresh": "", "add_place": "i", "study": "s", "call_off": "ii", "improve_tower": "i", "rebuild": "i", "aim_middle": "i", "aim_tower": "ii",
	"storm": "ff", "mend": "i", "take_gift": "iii", "take_boon": "s", "say_ready": "", "hire": "s", "send_hero": "ii"}
## Further behind the host than this, a guest no longer walks but runs.
const FAR_BEHIND := 12
## The machines compare their wars this often, in steps.
const COMPARE := 40

var profile: ELProfile
var war: ELThronesWar
## The computers, in the order of their seats.
var bots: Array[ELThronesBot] = []
var me := SEAT
var hero := ""
var seed_value := 0
## The name of the person who leads each side, "" for a computer.
var people: Array[String] = ["", "", "", ""]
## [step, seat, order, arguments]
var orders: Array = []
var steps := 0
var save_path := SAVE_PATH
## The connection of an online war, null for a player alone.
var link: ELThronesOnline
## Begun with other people: such a war is not saved.
var shared := false
## This machine's war is no longer the host's.
var astray := false
var _left := 0.0
var _again: Array = []
var _goal := 0
var _mark := ""
var _marks := {}

## One player against three computers.
func begin(data: ELProfile, number: int, chosen: String) -> void:
	hero = ELAutochessCharacters.valid(data, chosen)
	var lot := RandomNumberGenerator.new()
	lot.seed = number
	var mine := ELAutochessCharacters.color(data, hero)
	var others: Array = R.COLORS.filter(func(color: String) -> bool: return color != mine)
	var rows := []
	for seat in R.SIDES:
		rows.append({"color": mine if seat == SEAT else others.pop_at(lot.randi_range(0, others.size() - 1)), "hero": hero if seat == SEAT else "", "person": "You" if seat == SEAT else "", "manner": 0})
	for seat in R.SIDES:
		if seat != SEAT: rows[seat].manner = lot.randi_range(0, ELThronesBot.MANNERS.size() - 1)
	begin_table(data, number, rows, SEAT)

## Any table: for each seat its color, hero ("" by lot), person ("" for a
## computer) and, for a computer, its manner.
func begin_table(data: ELProfile, number: int, rows: Array, seat: int) -> void:
	profile = data
	seed_value = number
	me = seat
	hero = String(rows[seat].hero)
	war = ELThronesWar.new()
	war.begin(profile, number, rows.map(func(row: Dictionary) -> String: return String(row.color)), rows.map(func(row: Dictionary) -> String: return String(row.hero)))
	bots.clear()
	for index in R.SIDES:
		people[index] = String(rows[index].person)
		if people[index].is_empty(): bots.append(ELThronesBot.new(war, index, int(rows[index].manner)))
	orders.clear()
	_marks.clear()
	_again = []
	_goal = 0
	_mark = ""
	steps = 0
	shared = link != null
	astray = false
	_left = 0.0

## Whether the war runs: it waits until every person has said they are ready.
func begun() -> bool:
	return steps > 0 or late().is_empty()

## The seats of the people who are not ready yet.
func late() -> Array[int]:
	var found: Array[int] = []
	for index in R.SIDES:
		if not people[index].is_empty() and not war.players[index].ready: found.append(index)
	return found

## The war goes on by itself: for a player alone and for the host.
func advance(delta: float) -> void:
	if not begun(): return
	_left += delta
	while _left >= R.STEP and not war.finished:
		_left -= R.STEP
		_step()
	# The picture fills in the way between two steps with this.
	war._left = clampf(_left, 0.0, R.STEP)

func _step() -> void:
	for bot in bots: bot.advance(R.STEP)
	war._left = 0.0
	war.advance(R.STEP)
	steps += 1
	if link != null and steps % COMPARE == 0:
		if link.is_host: link.tell_mark(steps, fingerprint())
		else: _compare(steps, fingerprint())

## An order of this player's; "" or why it cannot be done. A guest's order goes
## to the host and comes back with everybody else's.
func order(op: String, args: Array = []) -> String:
	var tidy: Variant = tidied(op, args)
	if tidy == null: return "Unknown action."
	if link != null and not link.is_host:
		link.ask(op, tidy)
		return ""
	return enact(me, op, tidy)

## Arguments in their own kind, or null if this is no order at all. Places are
## rounded so that they come through a text unharmed.
static func tidied(op: String, args: Array, exact := false) -> Variant:
	if not ORDERS.has(op): return null
	var kinds: String = ORDERS[op]
	if args.size() != kinds.length(): return null
	var result := []
	for n in args.size():
		var value: Variant = args[n]
		if kinds[n] == "s":
			if not value is String or (value as String).length() > 40: return null
			result.append(value)
			continue
		if not (value is int or value is float) or not is_finite(float(value)) or absf(float(value)) > 1e9: return null
		result.append(int(value) if kinds[n] == "i" else float(value) if exact else snappedf(float(value), 0.125))
	return result

func enact(seat: int, op: String, args: Array) -> String:
	var error := String(war.callv(op, [seat] + args))
	if error.is_empty(): orders.append([steps, seat, op, args])
	return error

## A computer takes a seat over, or its person is back. Both are orders like
## any other, so that it happens at the same step everywhere.
func hand_over(seat: int, manner: int) -> void:
	_seat_computer(seat, manner)
	orders.append([steps, seat, "computer", [manner]])

func take_back(seat: int, name: String) -> void:
	_seat_person(seat, name)
	orders.append([steps, seat, "person", [name]])

func _seat_computer(seat: int, manner: int) -> void:
	_drop_bot(seat)
	people[seat] = ""
	bots.append(ELThronesBot.new(war, seat, manner))
	bots.sort_custom(func(a: ELThronesBot, b: ELThronesBot) -> bool: return a.index < b.index)
	seats_changed.emit(seat)

func _seat_person(seat: int, name: String) -> void:
	_drop_bot(seat)
	people[seat] = name
	seats_changed.emit(seat)

func _drop_bot(seat: int) -> void:
	bots.assign(bots.filter(func(bot: ELThronesBot) -> bool: return bot.index != seat))

## Carries out one line of the host's or of a save. False if it cannot be done,
## and then this is another war.
func _obey(row: Array) -> bool:
	var seat := int(row[1])
	var op := String(row[2])
	var args: Array = row[3]
	if seat < 0 or seat >= R.SIDES: return false
	match op:
		"computer": hand_over(seat, int(args[0]))
		"person": take_back(seat, String(args[0]))
		_:
			var tidy: Variant = tidied(op, args, true)
			return tidy != null and enact(seat, op, tidy).is_empty()
	return true

func _obey_due() -> bool:
	while not _again.is_empty() and int(_again[0][0]) <= steps:
		if not _obey(_again.pop_front()): return false
	return true

## ------------------------------------------------------------------ a guest

## What the host has played: its step and the orders since the last word.
func heed(step: int, rows: Array) -> void:
	_goal = maxi(_goal, step)
	_again.append_array(rows)

## A guest's war follows the host's steps, and hurries when it is behind.
func follow(delta: float) -> void:
	if astray: return
	if not _obey_due():
		astray = true
		return
	var behind := _goal - steps
	if behind > FAR_BEHIND:
		if not replay(10): astray = true
		_left = 0.0
	else:
		# One step is kept in hand, so that an uneven line does not show.
		_left += delta * (0.88 if behind < 1 else 1.0 if behind < 2 else 1.1 if behind < 4 else 1.35)
		while _left >= R.STEP and steps < _goal and not war.finished:
			_left -= R.STEP
			_step()
			if not _obey_due():
				astray = true
				return
	_left = clampf(_left, 0.0, R.STEP)
	war._left = _left

## Without a host: computers take over from the others, and this player goes on.
func go_alone() -> bool:
	while replaying():
		if not replay(50): return false
	link = null
	for index in R.SIDES:
		if index != me and not people[index].is_empty(): hand_over(index, index)
	return true

## Steps that the host has played and this machine has not.
func behind() -> int:
	return maxi(0, _goal - steps)

## All that the war depends on, in short.
func fingerprint() -> String:
	var numbers := PackedFloat64Array([war.time, war.battle.units.size()])
	for p: ELThronesWar.Player in war.players: numbers.append_array([p.gold, p.kills, p.earned, p.mana, p.heroes.size()])
	for p: ELThronesWar.Player in war.players:
		for house: ELThronesWar.House in p.houses:
			for place: ELThronesWar.Place in house.places: numbers.append_array([place.line, place.copies])
		for place: ELThronesWar.Place in p.reserve: numbers.append(place.line * 100 + place.copies if place != null else -1)
		numbers.append_array([p.castle_level, p.queue.size()])
		for key: String in p.research: numbers.append(int(p.research[key]))
	for post in war.outposts: numbers.append(post.owner)
	for u: ELAutochessBattle.Fighter in war.battle.units: numbers.append_array([u.id, u.x, u.y, u.hp])
	return "%d|%d" % [hash(numbers.to_byte_array()), war.rng.state]

func heed_mark(step: int, mark: String) -> void:
	_compare(step, mark)

## Both marks of a step come here, the host's and this machine's own.
func _compare(step: int, mark: String) -> void:
	if not _marks.has(step):
		_marks[step] = mark
		return
	if _marks[step] != mark:
		push_warning("Four Thrones: this war left the host's before step %d" % step)
		astray = true
	_marks.erase(step)

## ------------------------------------------------------------------ saving

func _digest() -> String:
	var parts := PackedStringArray()
	for p: ELThronesWar.Player in war.players: parts.append("%d:%d:%d" % [roundi(p.gold), p.kills, p.heroes.size()])
	return "%d|%s" % [war.battle.units.size(), "|".join(parts)]

## Only the war of a player alone is saved.
func save() -> bool:
	if shared: return false
	if war == null or war.finished or not war.players[me].alive:
		forget()
		return false
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null: return false
	var own := orders.map(func(row: Array) -> Array: return [row[0], row[2], row[3]])
	file.store_string(JSON.stringify({"version": VERSION, "seed": seed_value, "hero": hero, "steps": steps, "orders": own, "mark": _digest(), "wave": war.wave}, "", false, true))
	return true

static func saved(path := SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary and int(parsed.get("version", 0)) == VERSION else {}

static func delete_save(path := SAVE_PATH) -> void:
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

## This war will not be continued. An online one leaves the save alone.
func forget() -> void:
	if not shared: delete_save(save_path)

## Starts a saved war over; `replay` then brings it to where it was left.
func load_saved(data: ELProfile) -> bool:
	var row := saved(save_path)
	if row.is_empty(): return false
	begin(data, int(row.get("seed", 0)), String(row.get("hero", "")))
	_goal = int(row.get("steps", 0))
	_mark = String(row.get("mark", ""))
	_again = (row.get("orders", []) as Array).map(func(line: Array) -> Array: return [line[0], me, line[1], line[2]])
	return true

func replaying() -> bool:
	return steps < _goal or not _again.is_empty()

func replay_share() -> float:
	return steps / maxf(1.0, _goal)

## Plays what was ordered for so many milliseconds. False once the war is not
## the one it should be.
func replay(milliseconds: int) -> bool:
	var until := Time.get_ticks_msec() + milliseconds
	while replaying() and Time.get_ticks_msec() < until:
		if not _obey_due(): return false
		if steps >= _goal: break
		_step()
	return not astray and (replaying() or _mark.is_empty() or _digest() == _mark)
