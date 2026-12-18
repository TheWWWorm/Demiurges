extends SceneTree
## godot --headless --path game --script ../tools/twitch_check.gd
## No Twitch account or network traffic.
var failures := 0

class SimulatedChat extends "res://src/twitch/chat.gd":
	var operation := ""
	var params := {}

	func _request(kind: String, data := {}) -> void:
		operation = kind
		params = data
		_http = HTTPRequest.new()
		add_child(_http)

	func reply(code: int, data: Dictionary) -> void:
		_completed(HTTPRequest.RESULT_SUCCESS, code, [], JSON.stringify(data).to_utf8_buffer(), operation, _http)

	func open_browser() -> void:
		pass

	var polled: Variant = null

	func _poll_chatters(after := "") -> void:
		polled = after
		_poller = HTTPRequest.new()
		add_child(_poller)

	func chatters(code: int, data: Dictionary) -> void:
		_chatters_page(HTTPRequest.RESULT_SUCCESS, code, [], JSON.stringify(data).to_utf8_buffer(), _poller)

	func _open() -> void:
		_receive({"metadata": {"message_type": "session_welcome"},
			"payload": {"session": {"id": "session", "keepalive_timeout_seconds": 10}}})


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var chat := SimulatedChat.new()
	root.add_child(chat)
	check(not chat.is_processing(), "idle until connected")
	var panel := preload("res://src/twitch/panel.gd").new()
	panel.build(chat, func(text: String): return text)
	root.add_child(panel)
	var pool := chat.roster
	panel.login.text = "Greg"
	panel._add()
	pool.update(1, [9, 10, 11])
	check(pool.tag(9) == "@Greg" and pool.tag(10).is_empty(), "one viewer, one tag")
	pool.update(1, [10, 11])
	check(pool.tag(10).is_empty() and pool.tag(11).is_empty(), "one creature a battle")
	pool.died(9)
	pool.died(9)
	pool.died(10)
	check(pool.deaths == {"greg": 1} and panel.names.text.contains("Greg (deaths: 1)"), "one death, counted once")
	pool.command("greg", "Greg", "!leave")
	pool.command("greg", "Greg", "!join")
	pool.update(1, [10, 11])
	check(pool.assigned.is_empty(), "leaving and joining gives no second creature")
	pool.update(1, [10, 11], 1, false)
	check(pool.tag(10) == "@Greg", "the next battle does")
	pool.update(1, [11], 1, false)
	check(pool.tag(11) == "@Greg", "a benched creature's viewer moves on during preparation")
	pool.update(1, [10, 11], 1)
	pool.update(1, [10], 1)
	check(pool.tag(11) == "@Greg" and pool.tag(10).is_empty(), "a creature away for a moment keeps its viewer")
	panel.clear.pressed.emit()
	check(pool.viewers.is_empty() and pool.assigned.is_empty(), "clear")
	chat.client_id = "test"
	chat.start()
	check(chat.operation == "device" and chat.params.scopes == "user:read:chat moderator:read:chatters", "read-only scopes")
	chat.reply(200, {"device_code": "code", "verification_uri": "https://www.twitch.tv/activate?device-code=test", "expires_in": 600})
	chat._next = 0
	chat._process(0)
	check(chat.operation == "token" and chat.params.device_code == "code", "device poll")
	chat.reply(400, {"message": "authorization_pending"})
	check(chat.active and chat._next > chat._now(), "respect polling interval")
	chat._next = 0
	chat._process(0)
	chat.reply(200, {"access_token": "temporary", "refresh_token": "renew"})
	check(chat.operation == "validate", "validate before subscribing")
	chat.reply(200, {"client_id": "test", "user_id": "99", "login": "host", "scopes": ["user:read:chat", "moderator:read:chatters"]})
	check(chat.operation == "subscribe" and chat.params.condition.broadcaster_user_id == "99" and chat.params.transport.session_id == "session", "subscribe to own chat")
	chat.reply(202, {})
	check(chat.status == "Connected" and chat.channel == "host", "connected")
	var event := {"broadcaster_user_id": "99", "chatter_user_id": "1", "chatter_user_login": "Greg", "message": {"text": " !JOIN "}}
	var packet := {"metadata": {"message_id": "a", "message_type": "notification", "subscription_type": "channel.chat.message"}, "payload": {"event": event}}
	chat._receive(packet)
	check(pool.viewers.size() == 1, "EventSub joins")
	event.message.text = "!leave"
	chat._receive(packet)
	check(pool.viewers.size() == 1, "duplicate delivery")
	packet.metadata.message_id = "b"
	event.source_broadcaster_user_id = "100"
	chat._receive(packet)
	check(pool.viewers.size() == 1, "shared chat excluded")
	pool.command("1", "Greg", "!join")
	pool.command("2", "[bad]", "!join")
	pool.command("2", "Jane", "!join extra")
	check(pool.waiting == ["1"], "invalid input and repeated joins")
	for i in range(2, 7): pool.command(str(i), "viewer%d" % i, "!join")
	check(pool.viewers.size() == 6, "no limit on who joins")
	pool.command("6", "viewer6", "!leave")
	pool.update(2, [7, 8])
	pool.update(2, [8, 9])
	check(pool.assigned == {7: "1", 8: "2", 9: "3"}, "new creatures go to those still waiting")
	pool.died(7)
	pool.died(8)
	pool.died(9)
	var answers := []
	pool.deaths_asked.connect(func(login: String, count: int) -> void: answers.append([login, count]))
	pool.command("1", "Greg", " !Deaths ")
	pool.command("77", "Stranger", "!deaths")
	pool.command("78", "[bad]", "!deaths")
	check(answers == [["Greg", 1], ["Stranger", 0]], "!deaths answers with the count")
	check(chat.note != null and chat.note.visible and chat.note.text == "@Stranger · Deaths: 0", "and shows it on the screen")
	pool.update(3, [8, 9], 1)
	check(pool.assigned == {8: "4", 9: "5"}, "IDs reused in next game")
	pool.update(3, [8, 9], 2)
	check(pool.assigned == {8: "1", 9: "2"}, "rotate after short round")
	pool.update(3, [8, 9, 10, 11, 12], 2)
	var previous := pool.assigned.duplicate()
	pool.update(3, [12, 11, 9, 10, 8], 3)
	check(previous == pool.assigned, "full board keeps owners")
	event.erase("source_broadcaster_user_id")
	chat._receive(packet)
	check(pool.tag(8).is_empty() and pool.viewers.size() == 4, "leave")
	pool.command("6", "Viewer6", "!join")
	pool.command("6", "Viewer6", "!leave")
	check(pool.waiting.is_empty(), "leave while queued")
	# Names show only while the viewer is in the channel's chat.
	pool.update(9, [30])
	var watcher: String = pool.assigned[30]
	var name := pool.tag(30)
	pool._heard[watcher] = chat._now() # as when they typed !join
	chat._next = chat._now() + 999
	chat._poll_at = 0
	chat._process(0)
	check(chat.polled == "" and chat._poller != null, "poll the chatter list")
	chat._process(0)
	chat.chatters(200, {"data": [], "pagination": {}})
	check(pool.tag(30) == name, "someone who just joined is not hidden by a lagging list")
	pool._heard.clear()
	chat._poll_chatters()
	chat.chatters(500, {})
	check(pool.tag(30) == name, "a failed poll hides nobody")
	chat._poll_chatters()
	chat.chatters(200, {"data": [{"user_id": "99"}], "pagination": {}})
	check(pool.tag(30).is_empty(), "away: no name")
	check(panel.names.text.contains("(away)"), "Options marks the viewer away")
	chat._poll_chatters()
	chat.chatters(200, {"data": [{"user_id": "99"}], "pagination": {"cursor": "next"}})
	check(chat.polled == "next" and pool.tag(30).is_empty(), "page on while a viewer is missing")
	chat.chatters(200, {"data": [{"user_id": watcher}], "pagination": {}})
	check(pool.tag(30) == name and chat._poll_at > chat._now(), "back on a later page")
	pool._heard.clear()
	chat._poll_chatters()
	chat.chatters(200, {"data": [], "pagination": {}})
	packet.metadata.message_id = "c"
	event.chatter_user_id = watcher
	event.message.text = "hello"
	chat._receive(packet)
	check(pool.tag(30) == name, "chatting shows the name again")
	# Five names at a time; someone away gives their creature to one watching.
	var crowd := preload("res://src/twitch/adoptions.gd").new()
	var watching := {}
	for i in 7:
		crowd.command("v%d" % i, "v%d" % i, "!join")
		watching["v%d" % i] = true
	crowd.update(1, range(10, 20))
	check(crowd.assigned.size() == 5 and crowd.assigned.get(10) == "v0", "five names at a time")
	watching.erase("v0")
	crowd.present(watching, 1000)
	crowd.update(1, range(10, 20))
	check(crowd.assigned.size() == 5 and crowd.assigned.get(10) == "v5" and not crowd.assigned.values().has("v0"), "an away viewer's creature goes to one watching")
	crowd.present(watching.merged({"v0": true}), 1060)
	crowd.update(1, range(10, 20))
	check(not crowd.assigned.values().has("v0"), "back in the same battle: waits for the next")
	crowd.update(2, range(10, 20))
	check(crowd.assigned.size() == 5 and crowd.assigned.values().has("v6") and crowd.assigned.values().has("v0"), "those who missed out go first next battle")
	chat._refresh_at = 0
	chat._process(0)
	check(chat.params.get("refresh_token") == "renew", "refresh session")
	chat.stop()
	check(pool.viewers.is_empty() and not chat.is_processing(), "session reset")
	check(pool.deaths.get("1") == 1, "deaths outlive the roster")
	panel.free()
	chat.free()
	print("TWITCH: %d failure(s)" % failures)
	quit(1 if failures else 0)
