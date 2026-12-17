extends SceneTree
## Run manually with godot --headless --path game --script ../tools/twitch_live_check.gd
## Authorize in the browser, then send !join and !leave in your own channel.
## No messages are posted by this check. Do not log chat, codes or tokens.

class LiveChat extends "res://src/twitch/chat.gd":
	var last_report := 0

	func _receive(packet: Dictionary) -> void:
		var meta: Dictionary = packet.get("metadata", {})
		if meta.get("message_type") == "notification":
			var event: Dictionary = packet.get("payload", {}).get("event", {})
			var source: Variant = event.get("source_broadcaster_user_id")
			var message: String = event.get("message", {}).get("text", "")
			print("Notification: chat=", meta.get("subscription_type") == "channel.chat.message",
				" own channel=", event.get("broadcaster_user_id") == _user,
				" broadcaster=", event.get("chatter_user_id") == _user,
				" source=", "null" if source == null else ("empty" if source == "" else ("own" if source == _user else "other")),
				" command=", message.strip_edges().to_lower() in ["!join", "!leave"],
				" duplicate=", _recent.has(meta.get("message_id", "")))
		elif meta.get("message_type") == "session_keepalive" and _now() - last_report >= 30:
			print("Receiving Twitch keepalives")
			last_report = _now()
		super._receive(packet)

var chat := LiveChat.new()
var joined := false
var passed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(chat)
	if chat.client_id.is_empty():
		printerr("Missing Twitch client ID")
		quit(2)
		return
	chat.changed.connect(_status)
	chat.roster.changed.connect(_roster_changed)
	if "--simulate" in OS.get_cmdline_user_args():
		_simulate()
		return
	chat.start()
	var deadline := Time.get_ticks_msec() + 900000
	while chat.active and not passed and Time.get_ticks_msec() < deadline:
		await process_frame
	if passed: print("PASS: live Twitch join, adoption, reassignment and leave")
	elif chat.active: printerr("Timed out waiting for Twitch commands")
	else: printerr("Stopped: ", chat.status)
	chat.changed.disconnect(_status)
	chat.roster.changed.disconnect(_roster_changed)
	chat.stop()
	quit(0 if passed else 1)

## Exercise the same notification and assertion paths without a Twitch login.
func _simulate() -> void:
	chat.active = true
	chat.status = "Connected"
	chat._user = "99"
	for command in ["!join", "!leave"]:
		chat._receive({"metadata": {"message_type": "notification", "message_id": command,
			"subscription_type": "channel.chat.message"}, "payload": {"event": {
			"broadcaster_user_id": "99", "chatter_user_id": "99", "chatter_user_login": "tester",
			"source_broadcaster_user_id": null, "message": {"text": command}}}})
	print("Simulated join, adoption, reassignment and leave: ", "PASS" if passed else "FAIL")
	quit(0 if passed else 1)

func _status() -> void:
	print(chat.status)
	if chat.status == "Connected":
		print("Send !join then !leave as the broadcaster in https://www.twitch.tv/popout/", chat.channel, "/chat")

func _roster_changed() -> void:
	if not chat.active or chat.status != "Connected": return
	var pool := chat.roster
	var id := chat._user
	if not pool.viewers.has(id):
		passed = joined and not pool.assigned.values().has(id) and not pool.waiting.has(id)
		return
	if joined: return
	pool.update(1, [1, 2, 3, 4, 5])
	var first: Variant = pool.assigned.find_key(id)
	if first == null or pool.tag(first).is_empty(): return
	var tag := pool.tag(first)
	var remaining := [1, 2, 3, 4, 5, 6]
	remaining.erase(first)
	pool.update(1, remaining)
	# No second creature in the same battle; one again in the next.
	var kept: bool = pool.assigned.find_key(id) == first
	pool.update(2, remaining)
	var replacement: Variant = pool.assigned.find_key(id)
	joined = kept and replacement in remaining and pool.tag(replacement) == tag
	if joined: print("PASS: broadcaster joined and got a new creature in the next battle only. Send !leave.")
