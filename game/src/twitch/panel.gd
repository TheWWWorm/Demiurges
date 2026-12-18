extends VBoxContainer

const TwitchChat := preload("res://src/twitch/chat.gd")
var chat: TwitchChat
var translate: Callable
var state := Label.new()
var connect_button := Button.new()
var retry := Button.new()
var manual := HBoxContainer.new()
var login := LineEdit.new()
var names := Label.new()
var clear := Button.new()

func build(service: Node, localize: Callable) -> void:
	chat = service
	translate = localize
	var info := Label.new()
	info.text = translate.call("Type !join, !leave or !deaths in chat. Anyone can join; five at a time get a creature, one each per battle. Session only.")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(info)
	var actions := HBoxContainer.new()
	add_child(actions)
	actions.add_child(connect_button)
	connect_button.disabled = chat.client_id.is_empty() or OS.has_feature("web")
	connect_button.pressed.connect(func():
		if chat.active: chat.stop()
		else: chat.start())
	actions.add_child(retry)
	retry.text = translate.call("Open Twitch")
	retry.pressed.connect(chat.open_browser)
	state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(state)
	add_child(manual)
	login.placeholder_text = translate.call("Local name (A–Z, 0–9, _)")
	login.max_length = 25
	login.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	manual.add_child(login)
	var add := Button.new()
	add.text = translate.call("Add viewer")
	add.pressed.connect(_add)
	login.text_submitted.connect(func(_text: String): _add())
	manual.add_child(add)
	var list := HBoxContainer.new()
	add_child(list)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(names)
	clear.text = translate.call("Clear")
	clear.pressed.connect(chat.roster.clear)
	list.add_child(clear)
	chat.changed.connect(_refresh)
	chat.roster.changed.connect(_refresh)
	_refresh()

func _add() -> void:
	var value := login.text.strip_edges()
	chat.roster.command(value.to_lower(), value, "!join")
	if chat.roster.viewers.has(value.to_lower()): login.clear()

func _refresh() -> void:
	connect_button.text = translate.call("Disconnect Twitch" if chat.active else "Connect Twitch")
	retry.visible = not chat.activation.is_empty()
	manual.visible = not chat.active
	state.text = translate.call(chat.status)
	if OS.has_feature("web"): state.text = translate.call("Live chat requires desktop")
	elif chat.client_id.is_empty(): state.text = translate.call("Local only · Twitch client ID missing")
	elif chat.status == "Connected": state.text += " · @" + chat.channel
	var roster := chat.roster.viewers
	var shown: Array[String] = []
	for id: String in roster:
		var lost := int(chat.roster.deaths.get(id, 0))
		var entry: String = roster[id] if lost == 0 else translate.call("%s (deaths: %d)") % [roster[id], lost]
		shown.append(translate.call("%s (away)") % entry if chat.roster.away.has(id) else entry)
	names.text = "%d   %s" % [roster.size(), "  ·  ".join(shown)]
	clear.disabled = roster.is_empty()
