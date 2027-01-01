class_name ELExpeditionRivals
extends Node
## Heroes of other players. Whoever enters the Expedition has a nickname (the one
## of the rated games) and leaves the heroes who beat an act's guardian on the
## server under it; one of somebody else's may hold a gate on the next road. A hero comes as
## the account of a journey, which is walked again here before anyone fights
## them (ELExpeditionWitness): what the rules could not have given is turned
## away. Without a connection the road simply has no such guests.

signal changed

const VERSION := 1
const LONGEST_NAME := 16
## The rules by which heroes are kept together on the server. Rules 18 change
## nothing on the road, only a spell or two in the duel, and rules 19 only its
## last duel, so their heroes meet those of rules 17. Rules 20 offer other
## inscriptions. A road that offers other things needs a new number here, first
## in the list; heroes of the older ones come where there are none of the new.
## {the number the server keeps: the rules such a journey is walked again by}
const HERO_RULES := {20: 20, 17: ELExpeditionWitness.UNTOLD_RULES}
## How often the start page looks for others (milliseconds), and how long a
## picture may wait while a journey is walked again (microseconds).
const PAUSE := 5 * 60 * 1000
const SLICE := 6000
const SEND_PAUSE := 16.0
const LARGEST := 512 * 1024
const ERRORS := {
	"name": ["A nickname is 3 to 16 letters and digits of one alphabet; spaces, dots, - and _ may stand inside.", "Имя — от 3 до 16 букв одного алфавита и цифр; внутри могут быть пробелы, точки, - и _."],
	"taken": ["This nickname is taken.", "Это имя уже занято."],
}

## A scoreboard is asked for again after so long (milliseconds).
const BOARD_PAUSE := 60 * 1000
## The scoreboard of ordinary journeys; the others are named by their day.
const ROADS := ""

var profile: ELProfile
## Scoreboards as last told, {day or ROADS: {rows, total, own}}. One that
## could not be had is {"error": true}.
var boards := {}
var _boards_at := {}
## Why the server turned down a name that had waited for it, or "".
var refused := ""
## The nickname the server knows this player by, or "".
var nickname: String:
	get: return "" if ELLadder.name_waits() else ELLadder.own_name()
var _asked_at := -PAUSE
var _named_at := -PAUSE
var _busy := false
var _naming := false
var _sending := false

static func address() -> String:
	return ELLadder.ladder_url().replace("wss://", "https://").replace("ws://", "http://").trim_suffix("/ladder") + "/heroes"

## Tools and checks never reach the live server.
static func online() -> bool:
	return not OS.get_environment("DEMIURGES_LADDER").is_empty() or not ("--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args() or DisplayServer.get_name() == "headless")

## As the server keeps names; "" for what cannot be one.
static func clean_name(value: String) -> String:
	var form := RegEx.create_from_string("^[\\p{L}\\p{N}][\\p{L}\\p{N} _.\\-]{1,14}[\\p{L}\\p{N}]$")
	return value if form.search(value) != null else ""

func _ask(packet: Dictionary) -> Dictionary:
	if not online(): return {"error": "offline"}
	var request := HTTPRequest.new()
	request.timeout = 15.0
	request.body_size_limit = LARGEST
	add_child(request)
	packet.v = VERSION
	if request.request(address(), ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(packet)) != OK:
		request.queue_free()
		return {"error": "offline"}
	var answer: Array = await request.request_completed
	request.queue_free()
	var told: Variant = JSON.parse_string((answer[3] as PackedByteArray).get_string_from_utf8()) if answer[0] == HTTPRequest.RESULT_SUCCESS else null
	return told if told is Dictionary else {"error": "offline"}

func _key() -> Dictionary:
	var key := ELLadder.own_key()
	return {} if key.is_empty() else {"key": key}

static func saved_name() -> String: return ELLadder.own_name()

## Whether the player has yet to choose a nickname. One with an account of the
## rated games is asked for on the server first.
func needs_name() -> bool:
	return saved_name().is_empty() and (_key().is_empty() or _named_at > -PAUSE and not _naming or not online())

func _why(code: String) -> String: return ELExpeditionContent.text(profile, ERRORS[code][0], ERRORS[code][1])

## Takes a nickname. Returns "" or why not, in the player's language. When the
## server cannot answer, the name is kept here and registered later: nobody is
## kept from playing by that.
func take_name(wanted: String) -> String:
	var name := " ".join(wanted.strip_edges().split(" ", false))
	if clean_name(name).is_empty(): return _why("name")
	var answer: Dictionary = await _ask({"t": "name", "key": ELLadder.own_key(true), "name": name})
	if ERRORS.has(answer.get("error")): return _why(answer.error)
	var known := answer.get("name") is String and not str(answer.name).is_empty()
	ELLadder.keep_name(str(answer.name) if known else name, not known)
	refused = ""
	changed.emit()
	if known: _send_all()
	return ""

func _register() -> void:
	var name := saved_name()
	var answer: Dictionary = await _ask({"t": "name", "key": ELLadder.own_key(true), "name": name})
	if ERRORS.has(answer.get("error")):
		refused = _why(answer.error)
		ELLadder.keep_name("")
	elif answer.get("name") is String and not str(answer.name).is_empty(): ELLadder.keep_name(answer.name)
	else: return
	changed.emit()

## Called on the start page and after each guardian: sends the heroes still
## untold and looks for others who won near `trial`.
func refresh(trial: int) -> void:
	if profile == null or not online(): return
	_send_all()
	if _busy or Time.get_ticks_msec() - _asked_at < PAUSE: return
	_busy = true
	_asked_at = Time.get_ticks_msec()
	var found := {}
	var fallen := false
	for group: int in HERO_RULES:
		if fallen and found.size() == ELExpeditionRun.ACTS: break
		var answer: Dictionary = await _ask({"t": "meet", "fallen": not fallen, "rules": group, "trial": trial, "seen": ELExpeditionLegacy.seen()}.merged(_key()))
		if answer.get("heroes") is Array:
			for told: Variant in answer.heroes:
				if told is not Dictionary or found.has(int(told.get("act", 0))): continue
				var guest: Dictionary = await receive(told, false, HERO_RULES[group])
				if guest.is_empty(): continue
				found[guest.act] = true
				ELExpeditionLegacy.keep_guest(guest)
		if answer.get("losses") is Array:
			for told: Variant in answer.losses:
				if told is not Dictionary: continue
				var loss := await receive(told, true, HERO_RULES[group])
				if loss.is_empty(): continue
				ELExpeditionLegacy.keep_fallen(loss)
				fallen = true
				break
	_busy = false

## The number the server keeps the heroes of this account under.
static func group_of(account: Variant) -> int:
	var rules := int(account.get("rules", ELExpeditionWitness.UNTOLD_RULES)) if account is Dictionary else ELExpeditionWitness.UNTOLD_RULES
	for group: int in HERO_RULES:
		if rules >= group: return group
	return HERO_RULES.keys().back()

## The hero an offer of the server leads to, or {}.
func receive(told: Dictionary, fallen := false, rules := ELExpeditionWitness.UNTOLD_RULES) -> Dictionary:
	var act: Variant = told.get("act")
	if told.get("id") is not String or told.id.is_empty() or told.id.length() > 32 or told.get("name") is not String or clean_name(told.name).is_empty() or not ELLuaSave._integer(act, 1, ELExpeditionRun.ACTS): return {}
	var witness := ELExpeditionWitness.open(profile, told.get("told"), rules)
	if witness == null: return {}
	var since := Time.get_ticks_usec()
	while not witness.done():
		witness.step()
		if is_inside_tree() and Time.get_ticks_usec() - since > SLICE:
			await get_tree().process_frame
			since = Time.get_ticks_usec()
	if fallen:
		var loss := witness.loss(int(act))
		if loss.is_empty(): return {}
		loss.id = "f" + str(told.id)
		loss.player = str(told.name)
		return loss
	var foe := witness.hero(int(act))
	if foe.is_empty(): return {}
	foe = foe.duplicate(true)
	foe.player = str(told.name)
	return ELExpeditionPastSelf.checked(profile, {"id": "p" + str(told.id), "act": int(act), "foe": foe}, int(act))

## The scoreboard of a day or of ordinary journeys, {} while it is on its way.
## `changed` tells when it has come.
func board(day: String) -> Dictionary:
	if Time.get_ticks_msec() - int(_boards_at.get(day, -BOARD_PAUSE)) >= BOARD_PAUSE:
		_boards_at[day] = Time.get_ticks_msec()
		_fetch_board.call_deferred(day)
	return boards.get(day, {})

func _fetch_board(day: String) -> void:
	var answer: Dictionary = await _ask({"t": "board", "board": day}.merged(_key()))
	var told := clean_board(answer)
	if not told.is_empty(): boards[day] = told
	elif boards.get(day, {}).get("rows") == null: boards[day] = {"error": true}
	changed.emit()

## A board as the screen can show it, or {}. It comes from outside.
static func clean_board(answer: Dictionary) -> Dictionary:
	if answer.get("rows") is not Array: return {}
	var raw: Dictionary = ELMatchSave._integers(answer)
	var rows := []
	for row: Variant in raw.rows.slice(0, 100):
		if row is not Dictionary or row.get("name") is not String or clean_name(row.name).is_empty() or row.get("preset") is not String or row.get("won") is not bool or row.get("beyond") is not bool: continue
		if not ELLuaSave._integer(row.get("score"), 0, 1000000) or not ELLuaSave._integer(row.get("act"), 1, 4) or not ELLuaSave._integer(row.get("floor"), 0, 8) or not ELLuaSave._integer(row.get("trial"), 0, ELExpeditionTrials.LEVELS.size() - 1): continue
		rows.append({"name": row.name, "score": row.score, "act": row.act, "floor": row.floor, "won": row.won, "beyond": row.beyond, "trial": row.trial, "preset": row.preset, "you": row.get("you") == true})
	var own: Variant = raw.get("own")
	return {"rows": rows, "total": maxi(rows.size(), int(raw.total) if raw.get("total") is int else 0),
		"own": {"place": own.place, "score": own.score} if own is Dictionary and own.get("place") is int and own.get("score") is int else {}}

func _send_all() -> void:
	if _sending or not online() or _key().is_empty(): return
	_sending = true
	if nickname.is_empty() and Time.get_ticks_msec() - _named_at >= PAUSE:
		_named_at = Time.get_ticks_msec()
		_naming = true
		if ELLadder.name_waits(): await _register()
		else:
			var answer: Dictionary = await _ask({"t": "who"}.merged(_key()))
			if answer.get("name") is String and not str(answer.name).is_empty(): ELLadder.keep_name(answer.name)
		_naming = false
		changed.emit()
	while not nickname.is_empty():
		var waiting := ELExpeditionLegacy.outbox()
		if waiting.is_empty(): break
		var act := str(waiting.keys()[0])
		var answer: Dictionary = await _ask({"t": "fall" if act.begins_with("f") else "send", "act": int(act.trim_prefix("f")), "rules": group_of(waiting[act]), "told": waiting[act]}.merged(_key()))
		var error := str(answer.get("error", ""))
		if answer.get("ok") == true or error == "hero": ELExpeditionLegacy.sent(act, waiting[act])
		elif error == "account":
			ELLadder.keep_name("")
			changed.emit()
		elif error != "wait": break
		if not ELExpeditionLegacy.outbox().is_empty(): await get_tree().create_timer(SEND_PAUSE).timeout
	while not nickname.is_empty():
		var results := ELExpeditionLegacy.scores()
		if results.is_empty(): break
		var day := str(results.keys()[0])
		var result: Variant = results[day]
		var points := int(result.get("points", -1)) if result is Dictionary else -1
		var answer: Dictionary = await _ask({"t": "score", "board": day, "rules": ELExpeditionRun.SAVE_VERSION, "told": result.get("told") if result is Dictionary else null}.merged(_key()))
		var error := str(answer.get("error", ""))
		# A day long past takes no more results, and a wrong one never will be right.
		if answer.get("ok") == true or error in ["late", "score"]:
			ELExpeditionLegacy.score_sent(day, points)
			_boards_at.erase(day)
			changed.emit()
			continue
		if error == "account":
			ELLadder.keep_name("")
			changed.emit()
		break
	_sending = false
