extends RefCounted
## Local presentation only. The queue survives battles, creature IDs do not.
signal changed

const LIMIT := 5
var viewers := {} # Twitch user ID -> login
var waiting: Array[String] = []
var assigned := {} # creature ID -> user ID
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
		_: return
	changed.emit()

func clear() -> void:
	viewers.clear()
	assigned.clear()
	waiting.clear()
	changed.emit()

func update(scene: int, creatures: Array, round_number := 0) -> void:
	# If someone missed out, give them first pick next round. Otherwise
	# Autochess keeps the same names on surviving UIDs across rounds.
	var rotate := scene != _scene or (round_number != _round and not waiting.is_empty())
	_scene = scene
	_round = round_number
	for uid: int in assigned.keys():
		if rotate or uid not in creatures:
			waiting.append(assigned[uid])
			assigned.erase(uid)
	for uid: int in creatures:
		if waiting.is_empty(): break
		if not assigned.has(uid): assigned[uid] = waiting.pop_front()

func tag(uid: int) -> String:
	if not assigned.has(uid): return ""
	var login: String = viewers[assigned[uid]]
	return "@" + (login if login.length() <= 14 else login.left(10) + "…" + login.right(3))
