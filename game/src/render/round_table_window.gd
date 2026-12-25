class_name ELRoundTableWindow
extends AcceptDialog
## A round table before its draft (who is here, how many seats) and after it
## (the knockout). The draft itself is ELTableDraftView.

signal left

var profile: ELProfile
var table: ELRoundTable
var _code := Label.new()
var _lobby: VBoxContainer
var _name := LineEdit.new()
var _sizes := OptionButton.new()
var _start := Button.new()
var _people := VBoxContainer.new()
var _tree := HBoxContainer.new()
var _status := Label.new()
var _leave := Button.new()
var _leaving := false

func t(text: String) -> String:
	return ELRemakeText.t(text, profile)

func build(source: ELProfile, link: ELRoundTable) -> void:
	profile = source
	table = link
	title = ELTableDraft.title(profile)
	ELNetworkLobby.style_dialog(self, profile, "TCPIPDialog")
	min_size = Vector2i(780, 520)
	size = min_size
	var fields := VBoxContainer.new()
	fields.add_theme_constant_override("separation", 10)
	add_child(fields)
	fields.add_child(ELNetworkLobby.heading(title))
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fields.add_child(_code)
	_lobby = VBoxContainer.new()
	_lobby.add_theme_constant_override("separation", 8)
	fields.add_child(_lobby)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_lobby.add_child(row)
	row.add_child(_label("Your name"))
	_name.max_length = ELRoundTable.MAX_NAME
	_name.text = ELLadder.table_name()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_submitted.connect(func(_text: String): _rename())
	_name.focus_exited.connect(_rename)
	row.add_child(_name)
	row.add_child(_label("Seats"))
	for seats in ELTableDraft.SEATS: _sizes.add_item(str(seats), seats)
	_sizes.item_selected.connect(func(index: int): table.set_size(_sizes.get_item_id(index)))
	row.add_child(_sizes)
	_start.text = t("Start the draft")
	_start.pressed.connect(func():
		_rename()
		table.start())
	row.add_child(_start)
	_people.add_theme_constant_override("separation", 4)
	fields.add_child(_people)
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.add_theme_constant_override("separation", 26)
	fields.add_child(_tree)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size = Vector2(700, 42)
	fields.add_child(_status)
	_leave.text = t("Leave the table")
	_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_leave.pressed.connect(_ask_leave)
	fields.add_child(_leave)
	# Closing the window must not leave the table by accident.
	get_ok_button().hide()
	dialog_hide_on_ok = false
	dialog_close_on_escape = false
	canceled.connect(func(): show.call_deferred())
	refresh()

func _label(text: String) -> Label:
	var label := Label.new()
	label.text = t(text)
	return label

func _rename() -> void:
	var name := ELRoundTable.clean_name(_name.text)
	ELLadder.keep_table_name(name)
	table.rename(name)

func _ask_leave() -> void:
	# Leaving in the middle costs the match, and the host's table closes.
	if _leaving or table.stage in [ELRoundTable.Stage.LOBBY, ELRoundTable.Stage.OVER]:
		left.emit()
		return
	_leaving = true
	_leave.text = t("Press again to leave")
	if table.is_host and not table.rated: say("You host this table: it closes for everybody when you leave.")

func say(text: String) -> void:
	_status.text = t(text)

func refresh() -> void:
	var lobby := table.stage == ELRoundTable.Stage.LOBBY
	_code.visible = not table.rated and not table.room.is_empty()
	_code.text = t("Table code: %s") % (ELRoundTable.CODE_MARK + table.room)
	_lobby.visible = lobby and not table.rated
	_sizes.disabled = not table.is_host
	_sizes.select(_sizes.get_item_index(table.size))
	_sizes.set_item_disabled(0, table.seats.size() > ELTableDraft.SEATS[0])
	_start.visible = table.is_host
	_people.visible = lobby
	_tree.visible = not lobby
	if lobby:
		_fill_people()
		if table.rated: say("Waiting for everybody to sit down.")
		elif table.is_host: say("Give the code to the other players. Computer players take the empty seats.")
		else: say("Waiting for the host to start.")
		return
	_fill_tree()
	if table.stage == ELRoundTable.Stage.OVER:
		var winner: Variant = ELTableDraft.champion(table.bracket)
		_status.text = t("%s wins the round table!") % table.seat_name(winner) if winner is int and winner >= 0 else t("Nobody won the round table.")
	elif table.stage == ELRoundTable.Stage.DUELS and not table.bracket.is_empty():
		if ELTableDraft.pairing_of(table.bracket, table.seat).is_empty(): say("You are out. The table plays on.")
		elif table.pair.is_empty(): say("Waiting for your next opponent.")

func _fill_people() -> void:
	for child: Node in _people.get_children(): child.free()
	for seat in table.size:
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var taken := seat < table.seats.size()
		label.text = "%d. %s" % [seat + 1, table.seat_name(seat) if taken else t("empty seat")]
		if not taken: label.modulate.a = 0.5
		if seat == table.seat: label.add_theme_color_override("font_color", ELFrontMenu.INK_HOVER)
		_people.add_child(label)

## One column a round; a pairing's loser is dimmed.
func _fill_tree() -> void:
	for child: Node in _tree.get_children(): child.free()
	for round_index in table.bracket.size():
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 14)
		_tree.add_child(column)
		var last: bool = round_index == table.bracket.size() - 1
		column.add_child(ELNetworkLobby.heading(t("Final") if last else t("Round %d") % (round_index + 1)))
		for pairing: Array in table.bracket[round_index]:
			var pair := VBoxContainer.new()
			pair.add_theme_constant_override("separation", 0)
			column.add_child(pair)
			for side in 2:
				var seat: Variant = pairing[side]
				var label := Label.new()
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				label.clip_text = true
				label.text = "…" if seat == null else ("—" if seat < 0 else table.seat_name(seat))
				if seat != null and seat == table.seat: label.add_theme_color_override("font_color", ELFrontMenu.INK_HOVER)
				if pairing[2] != null and pairing[2] != seat: label.modulate.a = 0.4
				pair.add_child(label)

