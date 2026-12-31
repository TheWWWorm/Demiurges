class_name ELStrategicLobby
extends AcceptDialog
## LAN, direct-address and room-code setup for the first game. Players
## choose castles on the selected or generated map in ELStrategicRoom.
signal requested(hosting: bool, address: String, port: int, map_id: String, difficulty: int)
signal load_requested

const DEFAULT_DIFFICULTY := 2
const MINIMUM_SIZE := Vector2i(740, 370)
## AcceptDialog measures wrapping labels before the first container pass.
## Reserve space for the frame on both sides when estimating their height.
const TEXT_WIDTH := MINIMUM_SIZE.x - 96
const INSTRUCTIONS := "Host a map for your friends, or enter the host’s address to join."
const ROOM_INSTRUCTIONS := "Host a map for your friends, or enter the host’s room code to join."
const LAN_INSTRUCTIONS := "Host a map, select a waiting LAN game, or enter the host’s address."

var _maps := OptionButton.new()
var _map_details := Label.new()
var _random: Button
var _random_index := -1
var _name := LineEdit.new()
var _difficulty := OptionButton.new()
var _turn_seconds := SpinBox.new()
var _combat_seconds := SpinBox.new()
var _address := LineEdit.new()
var _port := LineEdit.new()
var _status := Label.new()
var _host: Button
var _join: Button
var _load: Button
var _sessions: OptionButton
var _discovery: ELNetworkDiscovery
var _map_titles := {}
var _waiting := false
var _profile: ELProfile
var save_path := ""
## Through the online relay with a room code instead of an address and port.
var relay_mode := false
var _way := OptionButton.new()
var _address_row: Control
var _port_row: Control
var pending_save := {}

func _exit_tree() -> void:
	if _discovery != null: _discovery.close()
	if not pending_save.is_empty(): pending_save.state.close()

func build(profile: ELProfile, saved_path := "", saved_details := "", lan := false) -> void:
	_profile = profile
	save_path = saved_path
	title = ELRemakeText.t("Strategic multiplayer", profile)
	ELNetworkLobby.style_dialog(self, profile, "StrategicScreen")
	min_size = MINIMUM_SIZE
	size = min_size
	var fields := VBoxContainer.new()
	fields.add_theme_constant_override("separation", 8)
	add_child(fields)
	fields.add_child(ELNetworkLobby.heading(title))
	var new_match := HBoxContainer.new()
	new_match.add_theme_constant_override("separation", 8)
	fields.add_child(new_match)
	new_match.visible = save_path.is_empty()
	var mission := ELNetworkLobby.group(new_match, profile.text("CtrlMSSSelectMission"))
	var connection := ELNetworkLobby.group(new_match, profile.text("CtrlMuJoin" if lan else "CtrlTCPJoin"))
	if not save_path.is_empty():
		var details := Label.new()
		details.size.x = TEXT_WIDTH
		details.text = saved_details
		details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fields.add_child(details)

	_maps.name = "StrategicMap"
	_maps.fit_to_longest_item = false
	_maps.clip_text = true
	if save_path.is_empty():
		for entry: Dictionary in catalogue(profile):
			var index := _maps.item_count
			_maps.add_item(entry.title)
			_maps.set_item_metadata(index, entry)
			_maps.set_item_tooltip(index, entry.title)
			_map_titles[entry.id] = entry.title
	_maps.item_selected.connect(_select_map)
	_field(mission, "Host map", _maps)
	_map_details.add_theme_color_override("font_color", Color("b9b5a7"))
	_map_details.clip_text = true
	_map_details.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mission.add_child(_map_details)
	if save_path.is_empty():
		_random = Button.new()
		_random.name = "StrategicRandomMap"
		_random.text = ELRemakeText.t("Random map…", profile)
		_random.pressed.connect(_open_random_map)
		mission.add_child(_random)

	for difficulty in 5: _difficulty.add_item(str(difficulty + 1), difficulty)
	_difficulty.select(DEFAULT_DIFFICULTY)
	_field(mission, "Difficulty", _difficulty)
	_turn_seconds.name = "AdventureTimeLimit"
	_turn_seconds.max_value = ELNetworkStrategy.MAX_TURN_SECONDS
	_turn_seconds.suffix = "s"
	_turn_seconds.tooltip_text = ELRemakeText.t("Adventure time limit in seconds. Zero is unlimited.", profile)
	_field(mission, "Adventure time limit", _turn_seconds)
	_combat_seconds.name = "CombatTimeLimit"
	_combat_seconds.max_value = ELNetworkStrategy.MAX_TURN_SECONDS
	_combat_seconds.suffix = "s"
	_combat_seconds.tooltip_text = ELRemakeText.t("Seconds per attack or defence phase. Zero is unlimited.", profile)
	_field(mission, "Combat time limit", _combat_seconds)
	if lan and save_path.is_empty():
		_discovery = ELNetworkDiscovery.new(ELNetworkStrategy.DISCOVERY_PORT, ELNetworkStrategy.PROTOCOL)
		_sessions = OptionButton.new()
		_sessions.name = "StrategicLanSessions"
		_sessions.fit_to_longest_item = false
		_sessions.clip_text = true
		_sessions.item_selected.connect(_select_session)
		_field(connection, "LAN games", _sessions)

	_name.name = "PlayerName"
	_name.max_length = ELRoundTable.MAX_NAME
	_name.text = ELLadder.table_name()
	_address.name = "JoinAddress"
	_address.placeholder_text = "IP / DNS"
	_address.max_length = 253
	_address.text_submitted.connect(func(_value: String): _request(&"join"))
	_port.name = "StrategicPort"
	_port.text = str(ELNetworkStrategy.PORT)
	_port.max_length = 5
	_port.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	var link_fields: VBoxContainer = fields if not save_path.is_empty() else connection
	_field(link_fields, "Your name", _name)
	if not lan:
		_way.add_item(ELRemakeText.t("Direct address", profile))
		_way.add_item(ELRemakeText.t("Online room", profile))
		_way.tooltip_text = ELRemakeText.t("An online room meets through the Demiurges server with a room code: no ports to open.", profile)
		# Browsers can only use the relay.
		relay_mode = OS.has_feature("web")
		_way.select(1 if relay_mode else 0)
		_way.item_selected.connect(func(index: int):
			relay_mode = index == 1
			_show_way()
			if save_path.is_empty(): set_status(ROOM_INSTRUCTIONS if relay_mode else INSTRUCTIONS))
		_field(link_fields, "Connection", _way)
	_field(connection, profile.text("CtrlTCPStatic2"), _address)
	_address_row = _address.get_parent()
	_field(link_fields, "UDP port", _port)
	_port_row = _port.get_parent()
	_show_way()

	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 40
	_status.size.x = TEXT_WIDTH
	fields.add_child(_status)
	_host = add_button(profile.text("CtrlMuCreateHost" if lan else "CtrlTCPCreate"), false, "host")
	ELNetworkLobby.style_button(_host, profile, "MuCreateHost" if lan else "TCPCreate")
	if save_path.is_empty():
		_join = add_button(profile.text("CtrlMuJoin" if lan else "CtrlTCPJoin"), false, "join")
		ELNetworkLobby.style_button(_join, profile, "MuJoin" if lan else "TCPJoin")
		_load = add_button(ELRemakeText.t("Load", profile), false, "load")
	get_ok_button().get_parent().move_child(get_ok_button(), 0)
	if _join != null: _host.get_parent().move_child(_host, _join.get_index())
	custom_action.connect(_request)

	if not save_path.is_empty():
		set_status("Host the saved match, then have the others join again.")
	elif _maps.item_count > 0:
		_select_map(0)
		set_status(LAN_INSTRUCTIONS if lan else (ROOM_INSTRUCTIONS if relay_mode else INSTRUCTIONS))
	else:
		set_status("Generate a random map to host a match, or join another player.")
	set_waiting(false)

## A cold save may need minutes to regenerate. Bind the wait window to
## the save list, current game or retrying lobby. Leaving any of them (or
## pressing Back) must discard the result before a session is constructed.
static func read_save(parent: Node, path: String, profile: ELProfile) -> Dictionary:
	var prepared := ELSaveSlots.prepare_strategy(path, profile)
	if prepared.has("error") or not ELFirstRandomMap.is_random_id(prepared.header.map):
		return ELSaveSlots.restore_strategy(prepared, profile)
	var wait := AcceptDialog.new()
	wait.name = "StrategicMapLoad"
	wait.title = ELRemakeText.t("Random map", profile)
	ELNetworkLobby.style_dialog(wait, profile, "StrategicScreen")
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	rows.add_child(ELNetworkLobby.heading(ELRemakeText.t("Generating and checking routes…", profile)))
	var progress := ProgressBar.new()
	progress.custom_minimum_size.y = 12
	progress.indeterminate = true
	progress.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("110f0c")
	track.border_color = Color("625340")
	track.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("b89557")
	progress.add_theme_stylebox_override("background", track)
	progress.add_theme_stylebox_override("fill", fill)
	rows.add_child(progress)
	wait.add_child(rows)
	parent.add_child(wait)
	wait.visibility_changed.connect(func():
		if not wait.visible: wait.queue_free())
	wait.popup_centered(Vector2i(500, 0))
	var generator := ELFirstRandomMap.new()
	# Back can free the window before a queued build gets its turn.
	var dialog_id := wait.get_instance_id()
	var current := func() -> bool:
		var dialog := instance_from_id(dialog_id) as AcceptDialog
		return (dialog != null and dialog.is_inside_tree() and dialog.visible
			and not dialog.is_queued_for_deletion() and not dialog.get_parent().is_queued_for_deletion())
	var map := await generator.generate_async(profile, prepared.world.random_map.config, current)
	if not current.call(): return {}
	wait.hide()
	if map == null: return {"error": generator.error}
	# The normal decoder gets its own copy from the cache and still checks
	# the save fingerprint, player bindings and planning state.
	return ELSaveSlots.restore_strategy(prepared, profile)

## The original Strategy picker shares the non-campaign catalogue with Single Mission.
static func catalogue(profile: ELProfile) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if profile == null or profile.id != ELNetworkStrategy.EDITION: return result
	for entry: Dictionary in ELSingleScenario.catalog(profile):
		if entry.players.size() < 2 or not ELNetworkStrategy._valid_map_id(entry.id): continue
		var map := ELAdventureMap.new()
		if not map.load_map(profile, entry.id): continue
		var eligible := ELNetworkStrategy.authored_seats(map)
		var captions := seat_captions(profile, entry)
		var seats: Array[Dictionary] = []
		for player: Dictionary in entry.players:
			if not eligible.has(player.id): continue
			eligible.erase(player.id)
			seats.append({"id": player.id, "caption": captions[player.id]})
		if seats.size() >= 2:
			result.append({"id": entry.id, "title": ELSingleScenario.title(profile, entry), "seats": seats, "size": Vector2i(map.width, map.height), "seat_count": map.players.size()})
	return result

## What the map calls each of its commanders.
static func seat_captions(profile: ELProfile, entry: Dictionary) -> Dictionary[int, String]:
	var captions: Dictionary[int, String] = {}
	for player: Dictionary in entry.get("players", []):
		var caption := profile.text(player.name).strip_edges() if not String(player.name).is_empty() else String(player.color)
		captions[int(player.id)] = "%d · %s" % [player.id, caption]
	return captions

## Every castle of the chosen map is open; the host takes the first of them
## and may move in the room.
func open_seats() -> Array[int]:
	var open: Array[int] = []
	open.assign((_maps.get_selected_metadata() as Dictionary).seats.map(func(seat: Dictionary): return seat.id))
	return open

func generated_map() -> ELAdventureMap:
	if _maps.selected < 0 or _maps.selected != _random_index: return null
	return _maps.get_selected_metadata().random_map

func _open_random_map() -> void:
	if _waiting or not save_path.is_empty(): return
	var dialog := ELFirstRandomMapScreen.new()
	dialog.name = "StrategicRandomSetup"
	add_child(dialog)
	dialog.build(_profile, _difficulty.selected, {}, false, false, true)
	if _random_index >= 0:
		dialog.restore_preview(_maps.get_item_metadata(_random_index).random_map)
	dialog.requested.connect(_choose_random_map.bind(dialog))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
			_random.grab_focus())
	dialog.popup_centered_clamped(Vector2i(920, 680), 0.94)

func _choose_random_map(config: Dictionary, difficulty: int, _ai: Dictionary, dialog: ELFirstRandomMapScreen) -> void:
	var map := dialog.preview_map
	if map == null or _waiting: return
	var seats: Array[Dictionary] = []
	for seat: int in ELNetworkStrategy.authored_seats(map): seats.append({"id": seat})
	if seats.size() < 2:
		set_status("The strategic map could not be started.")
		return
	var caption := ELSaveSlots.random_title(_profile, config)
	if _random_index < 0:
		_random_index = _maps.item_count
		_maps.add_item(ELRemakeText.t("Random map", _profile))
	_maps.set_item_metadata(_random_index, {"id": map.id, "title": caption, "seats": seats, "seat_count": seats.size(),
		"size": Vector2i(map.width, map.height), "random_map": map})
	_maps.set_item_tooltip(_random_index, caption)
	_maps.select(_random_index)
	_select_map(_random_index)
	_difficulty.select(difficulty)
	if _host.disabled: set_waiting(false)
	set_status(LAN_INSTRUCTIONS if _discovery != null else (ROOM_INSTRUCTIONS if relay_mode else INSTRUCTIONS))
	_host.grab_focus()

func player_name() -> String:
	return ELRoundTable.clean_name(_name.text)

## The address field doubles as the room code field.
func _show_way() -> void:
	if _address_row == null: return
	(_address_row.get_child(0) as Label).text = ELRemakeText.t("Room code", _profile) if relay_mode else _profile.text("CtrlTCPStatic2")
	_address.placeholder_text = "ABC234" if relay_mode else "IP / DNS"
	_port_row.visible = not relay_mode

func _field(fields: VBoxContainer, caption: String, input: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = ELRemakeText.t(caption, _profile)
	label.custom_minimum_size.x = 136
	row.add_child(label)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(input)
	fields.add_child(row)

func _select_map(index: int) -> void:
	var entry: Dictionary = _maps.get_item_metadata(index)
	var dimensions: Vector2i = entry.size
	_maps.tooltip_text = entry.title
	_map_details.text = ELRemakeText.t("%d × %d · %d seats", _profile) % [dimensions.x, dimensions.y, entry.seat_count]
	if index == _random_index:
		_map_details.text += " · " + str(ELFirstRandomMap.configuration(entry.random_map).seed)
	_map_details.tooltip_text = entry.title
	if _random != null:
		_random.text = ELRemakeText.t("Edit random map…" if index == _random_index else "Random map…", _profile)

func _request(action: StringName) -> void:
	if _waiting: return
	if action == &"load" and save_path.is_empty():
		load_requested.emit()
		return
	if action not in [&"host", &"join"] or (action == &"join" and not save_path.is_empty()): return
	var hosting := action == &"host"
	var address := _address.text.strip_edges()
	if relay_mode and not hosting:
		address = ELRelayPeer.clean_code(address)
		if address.is_empty():
			set_status("Enter the 6-letter room code.")
			_address.grab_focus()
			return
	if not hosting and address.is_empty():
		set_status("Enter the host’s address.")
		_address.grab_focus()
		return
	var port := int(_port.text) if not relay_mode else ELNetworkStrategy.PORT
	if not relay_mode and (not _port.text.is_valid_int() or port < 1024 or port > 65535):
		set_status("Enter a UDP port from 1024 to 65535.")
		_port.grab_focus()
		return
	if hosting:
		if not save_path.is_empty():
			requested.emit(true, "", port, "", DEFAULT_DIFFICULTY)
			return
		if _maps.selected < 0: return
		var entry: Dictionary = _maps.get_selected_metadata()
		requested.emit(true, "", port, entry.id, _difficulty.get_selected_id())
	else:
		requested.emit(false, address, port, "", DEFAULT_DIFFICULTY)

func set_status(message: String) -> void:
	_status.text = ELRemakeText.t(message, _profile)

func set_waiting(waiting: bool) -> void:
	_waiting = waiting
	var no_maps := _maps.item_count == 0
	_host.disabled = waiting or (no_maps and save_path.is_empty())
	if _join != null: _join.disabled = waiting
	if _load != null: _load.disabled = waiting
	if _random != null: _random.disabled = waiting
	for control: OptionButton in [_maps, _difficulty]:
		control.disabled = waiting or no_maps
	_address.editable = not waiting
	_port.editable = not waiting
	_name.editable = not waiting
	_way.disabled = waiting or OS.has_feature("web")
	_turn_seconds.editable = not waiting and not no_maps
	_combat_seconds.editable = not waiting and not no_maps
	if _discovery == null: return
	_discovery.close()
	_sessions.disabled = waiting
	_refresh_sessions()
	var listening := not waiting and _discovery.browse(ELNetworkStrategy.VERSION, ELNetworkStrategy.EDITION, ELNetworkStrategy.MAX_DAY) == OK
	set_process(listening)
	if not waiting and not listening: set_status("LAN discovery unavailable. You can join by address.")

func _process(_delta: float) -> void:
	if _discovery != null and _discovery.poll(): _refresh_sessions()

func _refresh_sessions() -> void:
	var selected: Variant = _sessions.get_selected_metadata()
	_sessions.clear()
	_sessions.add_item(ELRemakeText.t("No waiting LAN games", _profile))
	for id: String in _discovery.sessions:
		var session: Dictionary = _discovery.sessions[id]
		var title_text: String = _map_titles.get(session.location, "")
		if ELFirstRandomMap.is_random_id(session.location): title_text = ELRemakeText.t("Random map", _profile)
		if title_text.is_empty(): continue
		var caption := tr("%s · Day %d · %s:%d") % [title_text, session.detail, session.address, session.port]
		_sessions.add_item(caption)
		var index := _sessions.item_count - 1
		_sessions.set_item_metadata(index, id)
		_sessions.set_item_tooltip(index, caption)
		if id == selected: _sessions.select(index)
	if _sessions.item_count > 1: _sessions.set_item_text(0, ELRemakeText.t("Choose a LAN game…", _profile))

func _select_session(index: int) -> void:
	var session: Dictionary = _discovery.sessions.get(_sessions.get_item_metadata(index), {})
	if session.is_empty(): return
	_address.text = session.address
	_port.text = str(session.port)

func turn_limit() -> int:
	_turn_seconds.apply()
	return int(_turn_seconds.value)

func combat_limit() -> int:
	_combat_seconds.apply()
	return int(_combat_seconds.value)
