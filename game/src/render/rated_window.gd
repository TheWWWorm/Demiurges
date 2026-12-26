class_name ELRatedWindow
extends AcceptDialog
## The rated games of either game: the nickname, looking for an opponent,
## and the table of ratings.

signal look_for(mode: String, deck: String)
## A match against the computer, which needs no server and is not rated.
signal computer_wanted(mode: String, deck: String)
## The player does not want to wait for the arranged duel any longer.
signal leave_wanted


var profile: ELProfile
var _kind_list: Array[String] = []
var _mode_list: Array[String] = []
var ladder: ELLadder
var _account := Label.new()
var _rows := {}
var _new: Control
var _play: Control
var _found: Control
var _found_text := Label.new()
var _nickname := LineEdit.new()
var _modes := OptionButton.new()
var _decks := OptionButton.new()
var _start: Control
var _find := Button.new()
var _computer := Button.new()
var _leave: Control
var _status := Label.new()
var _kinds := OptionButton.new()
var _search := LineEdit.new()
var _list := Tree.new()
var _key_row: Control
var _key := LineEdit.new()
var _delete := Button.new()
var _deleting := false
var _said := false
## Whether a found game is being set up or played, and what it waits for.
var arranged := false:
	set(value):
		arranged = value
		if not value: _waiting = ""
var _waiting := ""

func t(text: String) -> String:
	return ELRemakeText.t(text, profile)

## Rated duels use the highest resource level the original game offers.
static func resource_level(source: ELProfile) -> int:
	return 5 if source.id == "el1" else 3

static func kind_title(source: ELProfile, kind: String) -> String:
	match kind:
		"sealed": return ELRemakeText.t("Blind duels", source)
		"table": return ELTableDraft.title(source)
	return ELRemakeText.t("Duel", source)

func _mode_title(mode: String) -> String:
	match mode:
		"same": return ELSealed.title(profile, ELSealed.SAME)
		"separate": return ELSealed.title(profile, ELSealed.SEPARATE)
		"table": return ELTableDraft.title(profile)
	return t("Duel")

func build(source: ELProfile, link: ELLadder) -> void:
	profile = source
	ladder = link
	_kind_list = ELLadder.kinds(profile)
	_mode_list = ELLadder.modes(profile)
	title = t("Rated games")
	ELNetworkLobby.style_dialog(self, profile, "TCPIPDialog")
	min_size = Vector2i(760, 560)
	size = min_size
	var fields := VBoxContainer.new()
	fields.add_theme_constant_override("separation", 8)
	add_child(fields)
	fields.add_child(ELNetworkLobby.heading(title))
	_account.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# A nickname may be a word of the menus.
	for names: Node in [_account, _list]: names.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	fields.add_child(_account)
	var ratings := GridContainer.new()
	ratings.columns = _kind_list.size()
	ratings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ratings.add_theme_constant_override("h_separation", 34)
	fields.add_child(ratings)
	for kind in _kind_list:
		_rows[kind] = Label.new()
		_rows[kind].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ratings.add_child(_rows[kind])
	# A new player.
	_new = _row(fields)
	_new.add_child(_label("Nickname"))
	_nickname.max_length = 16
	_nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nickname.text_submitted.connect(func(_text: String): _register())
	_new.add_child(_nickname)
	_new.add_child(_button("Start playing", _register))
	# Looking for an opponent.
	_play = _row(fields)
	for mode in _mode_list: _modes.add_item(_mode_title(mode))
	_modes.item_selected.connect(func(_index: int): refresh())
	_modes.fit_to_longest_item = false
	# The first game has one kind of rated game.
	_modes.visible = _mode_list.size() > 1
	_kinds.visible = _kind_list.size() > 1
	_modes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play.add_child(_modes)
	_decks.fit_to_longest_item = false
	_decks.clip_text = true
	_decks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play.add_child(_decks)
	_start = _row(fields)
	_start.alignment = BoxContainer.ALIGNMENT_CENTER
	_find.pressed.connect(_look)
	_find.custom_minimum_size.x = 230
	_start.add_child(_find)
	_computer.text = t("Play the computer")
	_computer.tooltip_text = t("A game against the computer by the same rules. Your rating does not change.")
	_computer.pressed.connect(func(): computer_wanted.emit(_mode_list[_modes.selected], _own_deck()))
	_computer.custom_minimum_size.x = 230
	_start.add_child(_computer)
	_leave = _row(fields)
	_leave.alignment = BoxContainer.ALIGNMENT_CENTER
	_leave.add_child(_button("Leave the duel", func(): leave_wanted.emit()))
	_found = _row(fields)
	_found_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_found.add_child(_found_text)
	_found.add_child(_button("Accept", func(): ladder.answer(true)))
	_found.add_child(_button("Decline", func(): ladder.answer(false)))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size = Vector2(700, 42)
	fields.add_child(_status)
	# The table of ratings.
	var filter := _row(fields)
	for kind in _kind_list: _kinds.add_item(kind_title(profile, kind))
	_kinds.item_selected.connect(func(_index: int): ask())
	_kinds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter.add_child(_kinds)
	_search.placeholder_text = t("Find a player")
	_search.max_length = 16
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_submitted.connect(func(_text: String): ask())
	filter.add_child(_search)
	filter.add_child(_button("Show", ask))
	_list.columns = 5
	_list.hide_root = true
	_list.column_titles_visible = true
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.custom_minimum_size.y = 190
	for column in 5:
		_list.set_column_title(column, t(["Place", "Player", "Level", "Rating", "Won / lost / drawn"][column]))
		_list.set_column_expand_ratio(column, [1, 4, 1, 2, 3][column])
	fields.add_child(_list)
	# The account's key.
	_key_row = _row(fields)
	_key.placeholder_text = t("Account key from another device")
	_key.secret = true
	_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_key_row.add_child(_key)
	_key_row.add_child(_button("Use key", _use_key))
	var copy := _button("Copy key", func():
		DisplayServer.clipboard_set(ladder.key())
		say(t("The key is copied. Whoever has it has your account: keep it to yourself.")))
	_key_row.add_child(copy)
	_delete.pressed.connect(_forget)
	_key_row.add_child(_delete)
	_load_presets()
	ladder.state_changed.connect(func():
		_said = false
		refresh()
		if ladder.state == ELLadder.State.IDLE and _list.get_root() == null: ask()
		if ladder.state == ELLadder.State.FOUND:
			ELUiSounds.play(profile, "Buttons/Combat02.wav")
			DisplayServer.window_request_attention())
	ladder.account_changed.connect(refresh)
	ladder.failed.connect(func(text: String): say(t(text)))
	ladder.match_void.connect(func(played: bool): say(t("The two results did not agree, so the game does not count." if played else "The duel was not played, so it does not count.")))
	ladder.rating_changed.connect(func(kind: String, before: int, after: int):
		say(t("%s: your rating went from %d to %d.") % [kind_title(profile, kind), before, after])
		ask())
	ladder.ranking_received.connect(_show_ranking)
	refresh()

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row

func _label(text: String) -> Label:
	var label := Label.new()
	label.text = t(text)
	return label

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = t(text)
	button.pressed.connect(action)
	return button

func _load_presets() -> void:
	var selected: Variant = _decks.get_selected_metadata() if _decks.item_count > 0 else null
	_decks.clear()
	var presets: Array[Dictionary] = []
	presets.assign(ELDuelPresets.load_user(profile) + ELDuelPresets.shipped(profile))
	for preset in presets:
		if not ELDuelMatch.side_valid(presets, preset, resource_level(profile)): continue
		_decks.add_item("%s [%d]" % [preset.name, preset.resource_level])
		_decks.set_item_metadata(_decks.item_count - 1, preset.id)
		if preset.id == selected: _decks.select(_decks.item_count - 1)

func _register() -> void:
	ladder.register(_nickname.text)

func _use_key() -> void:
	if ladder.use_key(_key.text): _key.clear()
	else: say(t("This is not an account key."))

## Asks once more before the nickname is given up for good.
func _forget() -> void:
	if not _deleting:
		_deleting = true
		say(t("Press again to delete the nickname and its ratings for good."))
		return refresh()
	_deleting = false
	ladder.forget()

## Whether a mode is played with a hero preset.
static func _own_hero(mode: String) -> bool:
	return mode in ["duel", "first_duel"]

func _look() -> void:
	if ladder.searching(): return ladder.stop_looking()
	look_for.emit(_mode_list[_modes.selected], _own_deck())

## The hero preset chosen for a mode played with one.
func _own_deck() -> String:
	return str(_decks.get_selected_metadata()) if _own_hero(_mode_list[_modes.selected]) and _decks.item_count > 0 else ""

func ask() -> void:
	ladder.ask_ranking(_kind_list[_kinds.selected], _search.text.strip_edges())

func _show_ranking(kind: String, rows: Array) -> void:
	if kind != _kind_list[_kinds.selected]: return
	_list.clear()
	var root := _list.create_item()
	for row: Variant in rows:
		if row is not Array or row.size() != 7: continue
		var item := _list.create_item(root)
		var texts := [str(int(row[0])), str(row[1]), str(int(row[3])), str(int(row[2])), "%d / %d / %d" % [int(row[4]), int(row[5]), int(row[6])]]
		for column in 5:
			item.set_text(column, texts[column])
			item.set_text_alignment(column, HORIZONTAL_ALIGNMENT_LEFT if column == 1 else HORIZONTAL_ALIGNMENT_CENTER)
			if str(row[1]) == str(ladder.account.get("name", "")): item.set_custom_color(column, ELFrontMenu.INK_HOVER)

func say(text: String) -> void:
	_said = true
	if arranged: _waiting = text
	_status.text = text

func refresh() -> void:
	var state := ladder.state
	var known := not ladder.account.is_empty()
	_account.text = str(ladder.account.get("name", ""))
	_account.visible = known
	for kind in _kind_list:
		var row: Dictionary = ladder.account.get("ratings", {}).get(kind, {})
		_rows[kind].visible = known
		if row.is_empty(): continue
		_rows[kind].text = "%s\n%s" % [kind_title(profile, kind), t("%d, level %d") % [int(row.rating), int(row.level)]]
		if int(row.place) > 0: _rows[kind].text += "\n" + t("Place %d") % int(row.place)
	_new.visible = state == ELLadder.State.NEW
	var free := not arranged and state not in [ELLadder.State.FOUND, ELLadder.State.ACCEPTED]
	var searching := ladder.searching()
	_play.visible = free
	_start.visible = free
	_leave.visible = arranged
	_found.visible = state in [ELLadder.State.FOUND, ELLadder.State.ACCEPTED]
	_find.text = t("Stop looking" if searching else "Find an opponent")
	_modes.disabled = searching
	_decks.visible = _own_hero(_mode_list[_modes.selected])
	_decks.disabled = searching
	var heroless := _decks.visible and _decks.item_count == 0
	_find.disabled = not searching and (heroless or state != ELLadder.State.IDLE)
	_computer.disabled = heroless
	_key_row.visible = state in [ELLadder.State.IDLE, ELLadder.State.NEW] and not arranged and not searching
	_delete.visible = known
	_delete.text = t("Delete for good" if _deleting else "Delete account")
	tick()

func tick() -> void:
	# What the line to the server does is of no interest while a duel waits.
	if arranged:
		_status.text = _waiting
		return
	match ladder.state:
		ELLadder.State.OFFLINE, ELLadder.State.CONNECTING:
			if _said: return
			if ladder.searching(): _status.text = t("The connection was lost. The search goes on when it is back.")
			elif ladder.failures > 1: _status.text = t("The server of rated games does not answer. Trying again…")
			else: _status.text = t("Connecting to the server of rated games…")
		ELLadder.State.NEW:
			if not _said: _status.text = t("Choose the nickname other players will see. No e-mail or password is needed.")
		ELLadder.State.IDLE:
			if not _said: _status.text = _describe(_mode_list[_modes.selected])
		ELLadder.State.QUEUED:
			var waited := (Time.get_ticks_msec() - ladder.queued_at) / 1000
			_status.text = t("Looking for an opponent: %d:%02d") % [waited / 60, waited % 60]
		ELLadder.State.FOUND, ELLadder.State.ACCEPTED:
			var left := maxi(0, ceili((int(ladder.offer.get("until", 0)) - Time.get_ticks_msec()) / 1000.0))
			_found_text.text = t("Your opponent: %s, level %d") % [ladder.offer.get("name", ""), int(ladder.offer.get("level", 1))]
			for button: Node in _found.get_children():
				if button is Button: button.disabled = ladder.state == ELLadder.State.ACCEPTED
			_status.text = t("Waiting for the other player: %d") % left if ladder.state == ELLadder.State.ACCEPTED else t("Accept within %d seconds.") % left

func _describe(mode: String) -> String:
	match mode:
		"same": return ELSealed.description(profile, ELSealed.SAME)
		"separate": return ELSealed.description(profile, ELSealed.SEPARATE)
		"table": return ELSealed.description(profile, ELSealed.TABLE) + " " + t("A table starts with eight players, or with four after half a minute.")
	return t("Bring a hero of your own, up to resource level %d. First to win two rounds.") % resource_level(profile)
