extends RefCounted
## Local presentation only. The queue survives battles, creature IDs do not.
signal changed
## A viewer asked for their deaths with !deaths.
signal deaths_asked(login: String, count: int)

const LIMIT := 5
var viewers := {} # Twitch user ID -> login
var waiting: Array[String] = []
var assigned := {} # creature ID -> user ID, kept to the battle's end
var deaths := {} # user ID -> adopted creatures lost this session; outlives the roster
var _served := {} # user IDs that have had their creature this battle
var _dead := {} # creature IDs already counted this battle
var _scene := 0
var _round := -1
var _login := RegEx.create_from_string("^[A-Za-z0-9_]{1,25}$")

func command(id: String, login: String, message: String) -> void:
	if id.is_empty(): return
	match message.strip_edges().to_lower():
		"!join":
			if viewers.has(id) or viewers.size() >= LIMIT or not _login.search(login): return
			viewers[id] = login
			waiting.append(id)
		"!leave":
			if not viewers.erase(id): return
			waiting.erase(id)
			assigned.erase(assigned.find_key(id))
		"!deaths":
			if _login.search(login): deaths_asked.emit(login, int(deaths.get(id, 0)))
			return
		_: return
	changed.emit()

func clear() -> void:
	viewers.clear()
	assigned.clear()
	waiting.clear()
	_served.clear()
	changed.emit()

## Hands waiting viewers creatures, once a battle each: whoever had one waits
## for the next battle when it dies or leaves. A battle is one `scene` and, in
## Autochess, one round. While an Autochess round is prepared (`fighting` off)
## a viewer whose creature leaves the board may still get another.
func update(scene: int, creatures: Array, round_number := 0, fighting := true) -> void:
	var fresh := scene != _scene or round_number != _round
	# If someone missed out, give them first pick next round. Otherwise
	# Autochess keeps the same names on surviving UIDs across rounds.
	if scene != _scene or (fresh and not waiting.is_empty()): _release(assigned.keys())
	_scene = scene
	_round = round_number
	if fresh or not fighting:
		_served.clear()
		_dead.clear()
	if not fighting: _release(assigned.keys().filter(func(uid: int) -> bool: return uid not in creatures))
	for uid: int in creatures:
		if assigned.has(uid): continue
		var next := waiting.filter(func(id: String) -> bool: return not _served.has(id))
		if next.is_empty(): break
		waiting.erase(next[0])
		assigned[uid] = next[0]
	if fighting:
		for id: String in assigned.values(): _served[id] = true

func _release(uids: Array) -> void:
	for uid: int in uids:
		waiting.append(assigned[uid])
		assigned.erase(uid)

## An adopted creature died in this battle: its viewer's count grows by one.
func died(uid: int) -> void:
	if not assigned.has(uid) or _dead.has(uid): return
	_dead[uid] = true
	var id: String = assigned[uid]
	deaths[id] = int(deaths.get(id, 0)) + 1
	changed.emit()

func tag(uid: int) -> String:
	if not assigned.has(uid): return ""
	var login: String = viewers[assigned[uid]]
	return "@" + (login if login.length() <= 14 else login.left(10) + "…" + login.right(3))
