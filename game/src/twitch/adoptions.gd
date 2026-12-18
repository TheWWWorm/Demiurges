extends RefCounted
## Local presentation only. The queue survives battles, creature IDs do not.
signal changed
## A viewer asked for their deaths with !deaths.
signal deaths_asked(login: String, count: int)

## Anyone may join; this many of them show on creatures at once.
const LIMIT := 5
var viewers := {} # Twitch user ID -> login
var waiting: Array[String] = []
var assigned := {} # creature ID -> user ID, kept to the battle's end
var deaths := {} # user ID -> adopted creatures lost this session; outlives the roster
## Viewers a successful chatter poll did not list. Their creatures keep them but
## show no name until they are back. Empty until Twitch has answered once.
var away := {}
## The chatter list lags, so someone who just chatted counts as present.
const HEARD_SECONDS := 300
var _heard := {} # user ID -> when they last chatted (seconds)
var _served := {} # user IDs that have had their creature this battle
var _dead := {} # creature IDs already counted this battle
var _scene := 0
var _round := -1
var _login := RegEx.create_from_string("^[A-Za-z0-9_]{1,25}$")

func command(id: String, login: String, message: String, now := -1) -> void:
	if id.is_empty(): return
	# Only roster members are remembered, so a busy chat adds nothing.
	if now >= 0 and (viewers.has(id) or message.strip_edges().to_lower() == "!join"):
		_heard[id] = now
		if away.erase(id): changed.emit()
	match message.strip_edges().to_lower():
		"!join":
			if viewers.has(id) or not _login.search(login): return
			viewers[id] = login
			waiting.append(id)
		"!leave":
			if not viewers.erase(id): return
			_heard.erase(id)
			waiting.erase(id)
			away.erase(id)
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
	away.clear()
	_heard.clear()
	changed.emit()

## A full chatter list arrived: viewers not in it, and quiet for a while, are away.
func present(chatters: Dictionary, now: int) -> void:
	var gone := {}
	for id: String in viewers:
		if not chatters.has(id) and now - int(_heard.get(id, -HEARD_SECONDS - 1)) > HEARD_SECONDS: gone[id] = true
	if gone == away: return
	away = gone
	changed.emit()

## Hands waiting viewers creatures, once a battle each and at most LIMIT at a
## time: whoever had one waits for the next battle when it dies or leaves. A
## battle is one `scene` and, in Autochess, one round. While an Autochess round
## is prepared (`fighting` off) a viewer whose creature leaves the board may
## still get another. Viewers away from the stream get none, and give theirs up
## to someone who is watching.
func update(scene: int, creatures: Array, round_number := 0, fighting := true) -> void:
	var fresh := scene != _scene or round_number != _round
	# If someone watching missed out, give them first pick next round. Otherwise
	# Autochess keeps the same names on surviving UIDs across rounds.
	var queued := waiting.filter(func(id: String) -> bool: return not away.has(id))
	if scene != _scene or (fresh and not queued.is_empty()): _release(assigned.keys())
	_scene = scene
	_round = round_number
	if fresh or not fighting:
		_served.clear()
		_dead.clear()
	if not fighting: _release(assigned.keys().filter(func(uid: int) -> bool: return uid not in creatures))
	_release(assigned.keys().filter(func(uid: int) -> bool: return away.has(assigned[uid])))
	for uid: int in creatures:
		if assigned.size() >= LIMIT: break
		if assigned.has(uid): continue
		var next := waiting.filter(func(id: String) -> bool: return not _served.has(id) and not away.has(id))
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

## Empty while the creature has no viewer or its viewer has left the stream.
func tag(uid: int) -> String:
	if not assigned.has(uid) or away.has(assigned[uid]): return ""
	var login: String = viewers[assigned[uid]]
	return "@" + (login if login.length() <= 14 else login.left(10) + "…" + login.right(3))
