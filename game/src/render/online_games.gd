class_name ELOnlineGames
extends Node
## Rated games of both games and the second's round tables in the running client: it
## keeps the line to the server (ELLadder) and the table (ELRoundTable), opens
## the duel an opponent was found for, and tells both how it ended. The duel
## itself is the view's ordinary network duel.

## How long a player waits for the opponent of an arranged duel to appear.
const MEET_MSEC := 90000
## How long a dropped guest tries to get back into the duel.
const RETURN_MSEC := 115000
const RETRY_MSEC := 1500
## Tries after which a room that cannot be reached is taken for closed, when
## this player's own line is fine.
const GONE_TRIES := 4
## A table's next duel opens by itself if the result of the last is left open.
const NEXT_MSEC := 20000

var view: Node
## The game the rated games were opened from.
var edition := "el2"
var ladder: ELLadder
var table: ELRoundTable
var table_id := 0
var window: ELRatedWindow
var table_window: ELRoundTableWindow
var draft_view: ELTableDraftView
## The arranged duel: {"mode", "room", "role", "match" (0 at a private table),
## "name", "until", "live", "over"}; {} for none.
var meeting := {}
## A match against a computer player, of a table or chosen in the rated games'
## window (`_practice`): the match, and this player's deck of dealt cards
## (null with a hero preset).
var bot_match: ELDuelMatch
var bot_deck: ELSealedDeck
var _bot := -1
var _building := false
var _practice := false
## The computer player's cards, skills and both names.
var _bot_pool := {}
var _bot_skills := {}
var _bot_names: Array = ["", ""]
## The first press on leaving a duel that has begun only warns.
var _leaving := false
## The pair a duel was opened for, as "round:slot".
var _playing := ""
var _retry_at := 0
var _next_at := 0
var _last_choice: Variant
var _last_table := {}
## The hero preset to play a rated duel with.
var _deck := ""

func build(owner: Node) -> void:
	view = owner
	name = "OnlineGames"

func profile() -> ELProfile:
	return view.profiles.get(edition)

func t(text: String) -> String:
	return ELRemakeText.t(text, profile())

## Whether a duel of this kind is being set up or played.
func active() -> bool:
	return not meeting.is_empty() and not bool(meeting.over)

func busy() -> bool:
	return active() or bot_match != null or _building or table != null

# --- Rated games ------------------------------------------------------------------

func open_rated(from := "el2") -> void:
	if not view.profiles.has(from): return
	if busy():
		if table != null: show_table()
		elif active() and window != null: _show_rated()
		return
	if edition != from and window != null:
		window.queue_free()
		window = null
	edition = from
	if ladder == null: connect_ladder(ELLadder.new())
	ladder.connect_up()
	if window == null:
		window = ELRatedWindow.new()
		add_child(window)
		window.build(profile(), ladder)
		window.look_for.connect(func(mode: String, deck: String):
			_deck = deck
			ladder.find_opponent(mode, ELLadder.rules_of(profile())))
		window.computer_wanted.connect(play_computer)
		window.leave_wanted.connect(leave_meeting)
		window.canceled.connect(_close_rated)
		window.confirmed.connect(_close_rated)
	_show_rated()

func _show_rated() -> void:
	if window == null: return
	window.refresh()
	if not window.visible: window.popup_centered(window.min_size)

func connect_ladder(link: ELLadder) -> void:
	ladder = link
	# An offer that crossed with the end of the search.
	ladder.state_changed.connect(func():
		if ladder.state == ELLadder.State.FOUND and busy(): ladder.answer(false))
	ladder.match_ready.connect(_match_ready)
	ladder.table_ready.connect(_table_ready)
	ladder.table_closed.connect(func(id: int):
		if id == table_id and table != null and table.stage != ELRoundTable.Stage.OVER: _table_closed("The round table was closed."))
	ladder.table_moved.connect(func(info: Dictionary):
		if int(info.get("table", 0)) != table_id: return
		_last_table = info
		if table != null: table.follow(info.get("bracket"), info.get("pair")))

func _close_rated() -> void:
	if active() and table == null:
		# Closing the window does not leave a duel waiting unseen.
		leave_meeting()
		_show_rated.call_deferred()
		return
	if ladder == null or busy(): return
	ladder.stop_looking()
	ladder.close()

func _match_ready(info: Dictionary) -> void:
	if window != null: window.hide()
	_leaving = false
	meeting = info.merged({"until": Time.get_ticks_msec() + MEET_MSEC, "live": false, "over": false})
	_open_duel()

# --- Tables -----------------------------------------------------------------------

func host_table() -> void:
	edition = "el2"
	_start_table(ELRoundTable.new(), func(made: ELRoundTable) -> Error: return made.host(profile(), ELLadder.table_name()))

func join_table(code: String) -> void:
	edition = "el2"
	_start_table(ELRoundTable.new(), func(made: ELRoundTable) -> Error: return made.join(profile(), code, ELLadder.table_name()))

func _table_ready(info: Dictionary) -> void:
	if window != null: window.hide()
	table_id = int(info.get("table", 0))
	_last_table = {}
	_start_table(ELRoundTable.new(), func(made: ELRoundTable) -> Error: return made.sit(profile(), str(info.get("room", "")), clampi(int(info.get("seat", 0)), 0, info.names.size() - 1), info.names))

func _start_table(made: ELRoundTable, open: Callable) -> void:
	if table != null or profile() == null: return
	table = made
	_playing = ""
	_last_choice = null
	table.changed.connect(_table_changed)
	table.dealt.connect(_table_dealt)
	table.paired.connect(_table_paired)
	table.closed.connect(_table_closed)
	table.message.connect(func(text: String): if table_window != null: table_window.say(text))
	table_window = ELRoundTableWindow.new()
	add_child(table_window)
	table_window.build(profile(), table)
	table_window.left.connect(leave_table)
	table_window.popup_centered.call_deferred(table_window.min_size)
	var result: Error = open.call(table)
	if result != OK: _table_closed("Could not open the connection. %s" % error_string(result))
	else: table_window.refresh()

func show_table() -> void:
	if table == null or table_window == null or draft_view != null: return
	table_window.refresh()
	if not table_window.visible: table_window.popup_centered(table_window.min_size)

func _table_changed() -> void:
	if table == null: return
	if table.stage == ELRoundTable.Stage.DRAFT:
		if draft_view == null:
			table_window.hide()
			draft_view = ELTableDraftView.new()
			view.front_layer.add_child(draft_view)
			if not draft_view.open(profile(), table):
				# Without the original art the table chooses for this player.
				draft_view.queue_free()
				draft_view = null
				show_table()
			else: draft_view.surrendered.connect(leave_table)
		if draft_view != null: draft_view.refresh()
	if table_window != null: table_window.refresh()
	# The other player left before the duel began: the table has decided.
	if active() and not meeting.live and _decided(_playing):
		meeting.over = true
		var link: ELNetworkDuel = view.network_duel
		view._close_round_deck()
		view.network_duel = null
		if link != null: link.close()
		back()

func _decided(at: String) -> bool:
	var place := at.split(":")
	return place.size() == 2 and int(place[0]) < table.bracket.size() and table.bracket[int(place[0])][int(place[1])][2] != null

func _table_dealt() -> void:
	if draft_view != null: draft_view.queue_free()
	draft_view = null
	show_table()
	# The server may have moved on while the draft was still running.
	if table.rated and not _last_table.is_empty(): table.follow(_last_table.get("bracket"), _last_table.get("pair"))

func _table_paired() -> void:
	if table == null or table.stage < ELRoundTable.Stage.DUELS or table.pair.is_empty(): return
	_next_at = Time.get_ticks_msec() + (NEXT_MSEC if _on_result() else 0)

func _on_result() -> bool:
	return view.match_result_shown and view.front_menu != null and view.front_menu.is_visible_in_tree() and view.front_menu.screen in ["duel_round", "duel_result"]

## Opens this player's next match of the table.
func _next_match() -> void:
	_next_at = 0
	var pair := table.pair
	if pair.is_empty(): return
	var at := ELRoundTable.place_name(pair)
	if at == _playing or active() or bot_match != null or _building: return
	_playing = at
	if table.rated and not table.can_play(table.seat):
		ladder.report(int(pair.get("match", 0)), -1)
		return
	if table.rated and not table.can_play(int(pair.other)): return
	if view.duel != null and _on_result() and not view._show_front_menu(): return
	table_window.hide()
	if pair.role == "computer": return _build_for_bot(int(pair.other))
	meeting = {"mode": "table", "room": pair.room, "role": pair.role, "match": int(pair.get("match", 0)), "name": table.seat_name(int(pair.other)), "until": Time.get_ticks_msec() + MEET_MSEC, "live": false, "over": false,
		"table": table.duel_table(ELRoundTable.BUILD_SECONDS if int(pair.round) == 0 else ELRoundTable.BETWEEN_SECONDS, _last_choice)}
	_open_duel()

func leave_table() -> void:
	if table == null: return
	if active(): give_up()
	bot_match = null
	bot_deck = null
	if table.rated and ladder != null: ladder.leave_table(table_id, table.stage >= ELRoundTable.Stage.DUELS)
	table.close()
	_drop_table()

func _drop_table() -> void:
	if _building:
		# The deck for a computer player that is not met any more.
		_building = false
		bot_deck = null
		view._close_round_deck()
	table = null
	table_id = 0
	for part: Node in [table_window, draft_view]:
		if part != null: part.queue_free()
	table_window = null
	draft_view = null

func _table_closed(reason: String) -> void:
	if table == null: return
	var rated := table.rated
	if rated and ladder != null: ladder.leave_table(table_id, false)
	# A match being played is played to its end.
	_drop_table()
	if active() or bot_match != null: view._notice(t(reason))
	else: _tell(reason)

func _tell(reason: String) -> void:
	if view.front_menu == null or not view.front_menu.is_visible_in_tree(): return view._notice(t(reason))
	view.front_menu.show_screen("mp_start")
	view.front_menu.duel_ui.show_message(t(reason))

# --- The duel ---------------------------------------------------------------------

func _open_duel() -> void:
	_retry_at = 0
	var link := ELNetworkDuel.new()
	link.relay_room = meeting.room
	var hosting: bool = meeting.role == "host"
	var mode: int = {"duel": ELSealed.OFF, "first_duel": ELSealed.OFF, "same": ELSealed.SAME, "separate": ELSealed.SEPARATE, "table": ELSealed.TABLE}[meeting.mode]
	if mode == ELSealed.TABLE: link.table = meeting.table
	if mode == ELSealed.OFF: link.first_to = ELSealed.WINS
	var own: String = ladder.account.get("name", "") if table == null and ladder != null else (table.seat_name(table.seat) if table != null else "")
	link.names.assign([own, meeting.name] if hosting else [meeting.name, own])
	link.offer_received.connect(func(_level: int, _arena: String, _rounds: int, _turn: int, _deck_time: int):
		if link.confirm_preset(_deck) != OK: _link_closed("This hero preset is no longer available for this match."))
	link.sealed_dealt.connect(view._open_sealed_build)
	link.sealed_confirmed.connect(func():
		view._close_round_deck()
		_waiting("Waiting for the other player to build a deck."))
	link.chat_posted.connect(view._network_chat_posted)
	link.started.connect(func(battle: ELDuel):
		meeting.live = true
		meeting.erase("returning")
		if link.sealed_deck != null: _last_choice = link.sealed_deck.choice()
		hide_windows()
		view._begin_network_duel(battle))
	link.round_ready.connect(view._wait_for_network_round)
	link.closed.connect(_link_closed)
	link.connection_notice.connect(view._network_connection_notice)
	view.network_duel = link
	var arenas := ELDuelMatch.arenas(profile())
	var result := link.host(profile(), ELNetworkDuel.PORT, _deck, arenas[randi() % arenas.size()], ELRatedWindow.resource_level(profile()), ELSealed.ROUNDS, false, ELSealed.TURN_SECONDS, ELSealed.DECK_SECONDS, mode) if hosting else link.join(profile(), "", ELNetworkDuel.PORT)
	if result != OK:
		view.network_duel = null
		return _finish(2, "Could not open the connection. %s" % error_string(result))
	_waiting("Waiting for %s…", meeting.name)

## Whether the two players of the arranged duel have reached each other.
func _met() -> bool:
	if meeting.live or meeting.has("returning"): return true
	var link: ELNetworkDuel = view.network_duel
	return link != null and link._remote != 0 and not link._joining

## From the rated games' window: this player waits no longer. Until the two
## have met nothing was played and nothing counts. After that leaving is a
## defeat, so it is asked twice.
func leave_meeting() -> void:
	if not active() or table != null: return
	if _met():
		if not _leaving:
			_leaving = true
			window.say(t("The duel has begun: leaving it is a defeat. Press again to leave."))
			return
		give_up()
		back()
		window.say(t("You left the duel."))
		return
	var link: ELNetworkDuel = view.network_duel
	view.network_duel = null
	if link != null: link.close()
	_finish(2, "You left before the duel began. It does not count.")

func _waiting(text: String, value := "") -> void:
	var line := t(text) if value.is_empty() else t(text) % value
	if table != null:
		show_table()
		if table_window != null: table_window.say(line)
	elif window != null:
		window.arranged = true
		if not _leaving: window.say(line)
		window.refresh()
		if not window.visible: window.popup_centered(window.min_size)

func hide_windows() -> void:
	if window != null: window.hide()
	if table_window != null: table_window.hide()

func _link_closed(reason: String) -> void:
	var link: ELNetworkDuel = view.network_duel
	view.game_console.refresh_chat()
	if link == null or link.match_state != null and link.match_state.finished(): return
	var ending := link.ending
	view._close_round_deck()
	view.network_duel = null
	if not active(): return
	var now := Time.get_ticks_msec()
	if ending == "unconfirmed": return _finish(2, reason)
	if ending == "left" or (link.gave_up and not meeting.has("returning")): return _finish(1, reason)
	if meeting.live and ending == "lost" and meeting.role == "guest" and not meeting.has("returning"):
		meeting.returning = 0
		meeting.until = now + RETURN_MSEC
	elif meeting.has("returning"):
		meeting.returning += 1
		# The host's goodbye can be lost with the connection.
		if meeting.returning >= GONE_TRIES and _line_up(): return _finish(1, "The other player left the duel.")
	if (not meeting.live or meeting.has("returning")) and ending == "lost" and now < int(meeting.until):
		# The other player's room is not open yet, or this line dropped.
		_retry_at = now + RETRY_MSEC
		if meeting.live and view.duel != null and view._show_front_menu():
			view.front_menu.show_screen("mp_start")
			_waiting("The connection was lost. Trying to return to the duel…")
		return
	_finish(1 if meeting.live and ending == "lost" else 2, reason)

## Whether another connection to the server works right now.
func _line_up() -> bool:
	if table != null and table._peer != null and table._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED: return true
	return ladder != null and ladder.state not in [ELLadder.State.OFFLINE, ELLadder.State.CONNECTING]

## The match is over for the server and the table: 1 won, 0 drawn, -1 lost,
## 2 not played.
func _finish(result: int, reason := "") -> void:
	if not active(): return
	meeting.over = true
	if window != null: window.arranged = false
	_retry_at = 0
	if int(meeting["match"]) > 0 and ladder != null: ladder.report(int(meeting["match"]), result)
	if table != null: table.report(result, _playing)
	if reason.is_empty(): return
	# Between rounds the menu is already visible, but its result panel
	# would strand the player when the rated or table window closes.
	if view.front_menu != null and (not view.front_menu.is_visible_in_tree() or view.front_menu.screen == "duel_round"):
		if view._show_front_menu(): view.front_menu.show_screen("mp_start")
	back()
	if table_window != null: table_window.say(reason)
	elif window != null: window.say(t(reason))

## From the view: the last round is played.
func duel_finished(result: int) -> void:
	_finish(result)

## From the view: this player leaves the duel for good.
func give_up(at_exit := false) -> void:
	if not active(): return
	var link: ELNetworkDuel = view.network_duel
	var played: ELDuelMatch = link.match_state if link != null else null
	if link != null and link.waiting_for_result(): _finish(2)
	else: _finish(played.result(link.local_side) if played != null and played.finished() else -1)
	view._close_round_deck()
	view.network_duel = null
	if link != null:
		if at_exit: link.close(true)
		else: link.leave()

## From the view: the result was read; back to where the match came from.
func back() -> void:
	if view.front_menu == null: return
	if table != null:
		show_table()
		if not table.pair.is_empty(): _next_at = Time.get_ticks_msec() + 1000
	elif window != null and ladder != null and (not meeting.is_empty() or _practice): _show_rated()
	_practice = false
	if not active(): meeting = {}

# --- Computer players ---------------------------------------------------------------

## From the rated games' window: the chosen mode against the computer. It is
## played here alone, so it works without the server and changes no rating.
func play_computer(mode: String, deck: String) -> void:
	if busy(): return
	if ladder != null: ladder.stop_looking()
	# Computer players take the empty seats of a private table.
	if mode == "table":
		window.hide()
		return host_table()
	var data := profile()
	var seed_value := randi() & 0x7fffffff
	var own := str(ladder.account.get("name", "")) if ladder != null else ""
	_bot_names = [own if not own.is_empty() else t("Player"), t("Computer")]
	_practice = true
	bot_deck = null
	if ELRatedWindow._own_hero(mode):
		var shipped := ELDuelPresets.shipped(data)
		var hero := ELDuelPresets.find(ELDuelPresets.load_user(data) + shipped, deck)
		if hero.is_empty():
			_practice = false
			return window.say(t("This hero preset is no longer available for this match."))
		# The computer brings a hero as rich as the player's.
		var level := int(hero.resource_level)
		if ELDuelMatch.random_pool(shipped, level, data.id).is_empty(): level = ELRatedWindow.resource_level(data)
		return _play_bot([hero, {}], shipped, level, seed_value)
	var sealed: int = {"same": ELSealed.SAME, "separate": ELSealed.SEPARATE}[mode]
	var pools := ELSealed.pools(data, seed_value, sealed)
	if pools.size() != 2:
		_practice = false
		return window.say(t("The game data cannot deal these cards."))
	var skills := ELSealed.skills(data, seed_value)
	_bot_pool = pools[1]
	_bot_skills = skills
	window.hide()
	_build_deck(pools[0], skills, 0, _leave_practice)

## The deck screen was left before the match began.
func _leave_practice() -> void:
	_building = false
	bot_deck = null
	back()

func _build_for_bot(index: int) -> void:
	_bot = index
	_bot_pool = table.pools[index]
	_bot_skills = table.skills[index]
	_bot_names = [table.seat_name(table.seat), table.seat_name(index)]
	_build_deck(table.pools[table.seat], table.skills[table.seat], ELRoundTable.BUILD_SECONDS if _last_choice == null else ELRoundTable.BETWEEN_SECONDS, leave_table)

func _build_deck(pool: Dictionary, skills: Dictionary, seconds: int, leave: Callable) -> void:
	_building = true
	bot_deck = ELSealedDeck.new(profile(), pool, skills)
	if table != null and _last_choice != null: bot_deck.take(_last_choice)
	bot_deck.deadline = Time.get_ticks_msec() + seconds * 1000 if seconds > 0 else 0
	if not view._open_sealed_screen(bot_deck, _begin_bot, leave): _begin_bot()

func _begin_bot() -> void:
	if not _building or (table == null and not _practice): return
	_building = false
	view._close_round_deck()
	_last_choice = bot_deck.choice()
	bot_deck.deadline = 0
	var rival := ELSealedDeck.new(profile(), _bot_pool, _bot_skills)
	var specs := rival.specializations()
	rival.set_specialization(specs[randi() % specs.size()])
	_play_bot([bot_preset(), ELSealed.preset(profile(), rival.pool, rival.skills, rival.choice())], [], ELDuelCosts.EL2_UNLIMITED_LEVEL, randi() & 0x7fffffff)

func _play_bot(heroes: Array, pool: Array, level: int, seed_value: int) -> void:
	var game := ELDuelMatch.new()
	var error := game.begin(profile(), pool, heroes, level, ELSealed.ROUNDS, ELDuelMatch.RANDOM, seed_value)
	if not error.is_empty():
		bot_deck = null
		if table != null: table.report(-1)
		back()
		if table == null and window != null: window.say(t(error))
		return
	game.wins_needed = ELSealed.WINS
	game.names = _bot_names.duplicate()
	bot_match = game
	hide_windows()
	view._begin_duel_match(game)

func bot_preset() -> Dictionary:
	return ELSealed.preset(profile(), bot_deck.pool, bot_deck.skills, bot_deck.choice())

## From the view: a deck was changed between two rounds with a computer.
func bot_round() -> void:
	if bot_deck == null: return
	_last_choice = bot_deck.choice()
	bot_match.presets[0] = bot_preset()

## From the view: the match with the computer is over, or was left (a loss).
func bot_finished(left := false) -> void:
	if bot_match == null: return
	var result := bot_match.result(0) if bot_match.finished() and not left else -1
	bot_match = null
	bot_deck = null
	if table != null: table.report(result, _playing)

# --- Every frame --------------------------------------------------------------------

func _process(_delta: float) -> void:
	if ladder != null: ladder.poll()
	if table != null: table.poll()
	if window != null and window.visible: window.tick()
	if draft_view != null: draft_view.tick()
	var now := Time.get_ticks_msec()
	if _building and view._round_deck != null:
		view._round_deck.show_time(bot_deck.deck_time_remaining())
		if bot_deck.closed(): _begin_bot()
	if table != null and _next_at > 0 and now >= _next_at and not active() and bot_match == null and not _building: _next_match()
	if active() and _retry_at > 0 and now >= _retry_at and view.network_duel == null: _open_duel()
	# Nobody came.
	if active() and not meeting.live and now > int(meeting.until) and view.network_duel != null and not view.network_duel.building_sealed() and view.network_duel._remote == 0:
		var link: ELNetworkDuel = view.network_duel
		view.network_duel = null
		link.close()
		_finish(2, "The other player did not come.")

func _exit_tree() -> void:
	if active(): give_up(true)
	if table != null: leave_table()
	if ladder != null:
		ladder.poll()
		ladder.close()
