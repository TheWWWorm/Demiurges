class_name ELStrategicRoom
extends AcceptDialog
## The room of a strategic game before it starts: who leads which castle, the
## match settings, a chat, and everyone's agreement. The host starts the match.

signal left

const SIZE := Vector2i(860, 560)
const AGREED := "OK"

var profile: ELProfile
var link: ELNetworkStrategy
## Starts the match: ELStrategicSession.begin.
var begin: Callable
var _code := Label.new()
var _castles := GridContainer.new()
var _chat := RichTextLabel.new()
var _line := LineEdit.new()
var _agree := CheckBox.new()
var _start := Button.new()
var _leave := Button.new()
var _status := Label.new()
var _captions: Dictionary[int, String] = {}
var _notice := ""

func t(text: String) -> String:
	return ELRemakeText.t(text, profile)

func build(source: ELProfile, connection: ELNetworkStrategy, start_match: Callable) -> void:
	profile = source
	link = connection
	begin = start_match
	title = t("Strategic multiplayer")
	ELNetworkLobby.style_dialog(self, profile, "StrategicScreen")
	min_size = SIZE
	size = SIZE
	var fields := VBoxContainer.new()
	fields.add_theme_constant_override("separation", 8)
	add_child(fields)
	var map_title := ""
	if link.generated_map != null:
		map_title = ELSaveSlots.random_title(profile, ELFirstRandomMap.configuration(link.generated_map))
		for slot: Dictionary in link.generated_map.players:
			var seat := int(slot.attrs.id)
			var color := ELXml.value(slot, "color")
			for faction: Array in ELFirstRandomMapScreen.FACTIONS:
				if faction[0] == color: _captions[seat] = "%d · %s" % [seat, t(faction[1])]
	else:
		var entry := ELSingleScenario.read_header(profile, link._setup.map)
		_captions = ELStrategicLobby.seat_captions(profile, entry)
		map_title = ELSingleScenario.title(profile, entry)
	var heading := ELNetworkLobby.heading(map_title)
	heading.clip_text = true
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.tooltip_text = map_title
	fields.add_child(heading)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fields.add_child(_code)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fields.add_child(columns)
	var people := ELNetworkLobby.group(columns, profile.text("CtrlMSSPlayersCastles"))
	_castles.columns = 3
	_castles.add_theme_constant_override("h_separation", 10)
	_castles.add_theme_constant_override("v_separation", 4)
	people.add_child(_castles)
	var talk := ELNetworkLobby.group(columns, profile.text("CtrlMSSChatHeader"))
	_chat.name = "Chat"
	_chat.scroll_following = true
	_chat.selection_enabled = true
	_chat.custom_minimum_size = Vector2(300, 220)
	_chat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	talk.add_child(_chat)
	_line.name = "ChatLine"
	_line.max_length = ELNetworkStrategy.MAX_CHAT
	_line.placeholder_text = t("Write to everyone…")
	_line.text_submitted.connect(func(text: String):
		if link.say(text): _line.clear())
	talk.add_child(_line)
	fields.add_child(_settings())
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size = Vector2(SIZE.x - 60, 42)
	fields.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	fields.add_child(buttons)
	_agree.name = "Agree"
	_agree.text = profile.text("CtrlMSSAgree").trim_suffix(":")
	_agree.toggled.connect(func(on: bool): link.agree(on))
	_agree.visible = not link.is_host
	buttons.add_child(_agree)
	_start.name = "Start"
	_start.text = t("Start the match")
	_start.pressed.connect(func(): begin.call())
	_start.visible = link.is_host
	buttons.add_child(_start)
	_leave.name = "Leave"
	_leave.text = t("Leave the room")
	_leave.pressed.connect(func(): left.emit())
	buttons.add_child(_leave)
	# Closing the window must not leave the room by accident.
	get_ok_button().hide()
	dialog_hide_on_ok = false
	dialog_close_on_escape = false
	canceled.connect(func(): show.call_deferred())
	link.roster_changed.connect(refresh)
	link.chat_received.connect(_hear)
	refresh()

func _settings() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = SIZE.x - 60
	label.add_theme_color_override("font_color", Color("b9b5a7"))
	var setup := link._setup
	var parts: Array[String] = ["%s: %d" % [t("Difficulty"), int(setup.difficulty) + 1]]
	if int(setup.day) > 1: parts.append(t("Day %d") % int(setup.day))
	for limit: Array in [["Adventure time limit", int(setup.turn_seconds)], ["Combat time limit", int(setup.combat_seconds)]]:
		parts.append("%s: %s" % [t(limit[0]), t("%d s") % limit[1] if limit[1] > 0 else t("none")])
	label.text = "  ·  ".join(parts)
	return label

func caption(seat: int) -> String:
	return _captions.get(seat, str(seat))

func seat_name(seat: int) -> String:
	var name := link.name_of(seat)
	return name if not name.is_empty() else caption(seat)

func say(text: String) -> void:
	_notice = t(text)
	_status.text = _notice

func _hear(seat: int, text: String) -> void:
	_chat.push_color(ELFrontMenu.INK_HOVER)
	_chat.add_text(seat_name(seat) + ": ")
	_chat.pop()
	_chat.add_text(text + "\n")

func refresh() -> void:
	if link == null or not link.in_room(): return
	_code.visible = link.is_host and not link.relay_room.is_empty()
	_code.text = t("Room code: %s") % link.relay_room
	# Take and Remove refresh the roster inside the button's pressed signal.
	# Release each row's names now, but let the sender finish its signal.
	for child: Node in _castles.get_children():
		_castles.remove_child(child)
		child.queue_free()
	# The map's own order, whoever sits first.
	var order := link.seats.duplicate()
	order.sort()
	for seat: int in order: _add_castle(seat)
	var own := link.seat_of(link.local_player)
	_agree.set_pressed_no_signal(own.get("agreed", false))
	_start.disabled = not link.can_begin()
	if link.is_host:
		if link.waiting_for_map(): say("A player is generating the map…")
		elif link.roster.size() < 2: say("Waiting for players. The computer leads the castles nobody takes.")
		elif link.can_begin(): say("Everyone agrees. You can start, or wait for more players.")
		else: say("Waiting until everyone agrees.")
	else: say("Waiting for the host to start the match." if own.get("agreed", false) else "Choose a castle, then tick your agreement.")

func _add_castle(seat: int) -> void:
	var row := link.seat_of(seat)
	var castle := Label.new()
	castle.text = caption(seat)
	castle.tooltip_text = castle.text
	castle.clip_text = true
	castle.custom_minimum_size.x = 110
	_castles.add_child(castle)
	var who := Label.new()
	who.clip_text = true
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.custom_minimum_size.x = 180
	# A player may be called what a button says.
	who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if row.is_empty():
		who.text = t("Computer")
		who.modulate.a = 0.5
	else:
		who.text = row.name if not String(row.name).is_empty() else t("Player")
		if row.host: who.text += " · " + t("host")
		elif row.agreed: who.text += " · " + AGREED
	if seat == link.local_player:
		for label: Label in [castle, who]: label.add_theme_color_override("font_color", ELFrontMenu.INK_HOVER)
	_castles.add_child(who)
	var act := Button.new()
	act.name = "Castle%d" % seat
	act.text = t("Take") if row.is_empty() else t("Remove")
	if row.is_empty():
		act.disabled = link.is_host and link.seat_fixed
		act.pressed.connect(func(): link.take_seat(seat))
	else:
		act.pressed.connect(func(): link.kick(seat))
		# The row keeps its height without a button of its own.
		if not link.is_host or seat == link.local_player:
			act.modulate.a = 0.0
			act.disabled = true
			act.focus_mode = Control.FOCUS_NONE
	_castles.add_child(act)
