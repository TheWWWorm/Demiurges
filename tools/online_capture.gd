extends SceneTree
## Plays the rated games and the round table through the running client, with
## the other players driven here, and saves a picture of every screen:
##   godot --path game --script ../tools/online_capture.gd -- --part=table --shots=DIR
## Parts: rated (account, search, a rated duel), rated_first (the same in
## Etherlords I), table (a private table of
## four with one guest and computers), rated_table (the server's table),
## return (a dropped connection), round_return (a guest who rejoins between
## rounds), join (a table's code typed into the lobby),
## computer (the modes of the rated games against the computer, without a
## server; computer_first in Etherlords I), cancel (every way out of a search
## and of a duel that waits),
## looks (a table of eight with computers; for pictures in each language).
##
## It needs a local server (`npx wrangler dev`), named by DEMIURGES_RELAY and
## DEMIURGES_LADDER; it refuses to run against the live site.

var view: Node
var shots := ""
var part := ""
var edition := "el2"
var failures := 0
var polls: Array[Callable] = []

func want(ok: bool, what: String) -> bool:
	print("PASS: " if ok else "FAIL: ", what)
	if not ok: failures += 1
	return ok

func frames(count: int) -> void:
	for i in count:
		for poll in polls: poll.call()
		await process_frame

func until(done: Callable, seconds := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if done.call(): return true
		await frames(1)
	return bool(done.call())

func shot(name: String) -> void:
	# The offer to prepare sharper art is not what these pictures are of.
	for part in view.get_children():
		if part is ELSharperArtScreen: part.visible = false
	await frames(8)
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(shots.path_join(name + ".png"))

func _account(name: String) -> ELLadder:
	var ladder := ELLadder.new(Crypto.new().generate_random_bytes(32).hex_encode())
	polls.append(ladder.poll)
	ladder.connect_up()
	await until(func() -> bool: return ladder.state == ELLadder.State.NEW)
	ladder.register(name + str(randi() % 100000))
	await until(func() -> bool: return ladder.state == ELLadder.State.IDLE)
	return ladder

## Clicks a button of the menu where it is on the screen.
func _press(control: String) -> void:
	var middle: Vector2 = Vector2.INF
	for button: Control in view.front_menu.find_children("*", "BaseButton", true, false):
		if button.is_visible_in_tree() and button.name == control: middle = button.get_global_transform_with_canvas() * (button.size / 2.0)
	if not want(middle != Vector2.INF, "%s is on the screen" % control): return
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = middle
		click.global_position = middle
		root.push_input(click, true)
		await frames(2)

## Registers the client's own player.
func _own_account() -> void:
	# An account of its own, not the one saved on this computer.
	view.online.connect_ladder(ELLadder.new(Crypto.new().generate_random_bytes(32).hex_encode()))
	await _press("MSGameSpy")
	want(view.online.window != null and view.online.window.visible, "the menu's button opens the rated games")
	var ladder: ELLadder = view.online.ladder
	await until(func() -> bool: return ladder.state in [ELLadder.State.NEW, ELLadder.State.IDLE])
	if ladder.state == ELLadder.State.IDLE:
		ladder.forget()
		await until(func() -> bool: return ladder.state == ELLadder.State.NEW)
	await shot("1-new-player")
	view.online.window._nickname.text = "Demiurge%d" % (randi() % 100000)
	view.online.window._register()
	want(await until(func() -> bool: return ladder.state == ELLadder.State.IDLE), "the client registers a player")
	await until(func() -> bool: return view.online.window._list.get_root() != null)

## Plays creatures and attacks on both sides while the turn clock runs out in
## every phase: an attack, and a defence with a blocker chosen.
func _expire_phases(link: ELNetworkDuel) -> void:
	var own: ELNetworkDuel = view.network_duel
	var seen := {}
	for step in 24:
		if own.duel.phase == ELDuel.Phase.FINISHED or (seen.has("attack") and seen.has("defence")): break
		var before := Vector2i(own.duel.turn_serial, own.duel.phase)
		var mine: bool = own.duel.active_side() == own.local_side
		var active := own if mine else link
		if not await until(func() -> bool: return active._clock_phase == before and active.clock_remaining() > 0, 15.0): break
		print("  %.1f s: turn %d phase %d, %s" % [Time.get_ticks_msec() / 1000.0, before.x, before.y, "own" if mine else "other"])
		_play_phase(active.duel)
		var attacked: bool = not active.duel.attacks.is_empty()
		# The client applies the other's moves once its own fights are shown.
		var since := Time.get_ticks_msec()
		await until(func() -> bool: return own._sequence == link._sequence, 45.0)
		if Time.get_ticks_msec() - since > 4000: print("    the client took %.1f s to follow, fight shown: %s" % [(Time.get_ticks_msec() - since) / 1000.0, view._melee_busy()])
		if mine and before.y == ELDuel.Phase.DEFENCE and attacked: await shot("clock")
		active._clock_deadline = Time.get_ticks_msec()
		if not await until(func() -> bool: return Vector2i(own.duel.turn_serial, own.duel.phase) != before and own._sequence == link._sequence, 45.0): break
		if mine and before.y == ELDuel.Phase.ATTACK: seen["attack"] = true
		if mine and before.y == ELDuel.Phase.DEFENCE and attacked: seen["defence"] = true
	want(seen.has("attack") and seen.has("defence"), "the clock ends this player's attack and defence (%s)" % str(seen.keys()))
	want(own.live and link.live and own._digest() == link._digest(), "and both games still agree (%s, %s, moves %d and %d)" % [own.live, link.live, own._sequence, link._sequence])

func _play_phase(duel: ELDuel) -> void:
	var side := duel.active_side()
	if duel.phase == ELDuel.Phase.ATTACK:
		for index in range(duel.heroes[side].hand.size() - 1, -1, -1):
			if duel.can_cast_from_hand(index): duel.cast(index)
		for id: int in duel.creatures.keys():
			if duel.can_declare_attack(id): duel.toggle_attack(id)
	else:
		for id: int in duel.creatures.keys():
			for foe: int in duel.attacks:
				if duel.block_problem(id, foe).is_empty(): duel.assign_block(id, foe)

func _finish_link(link: ELNetworkDuel, rounds: int) -> void:
	# The other player loses `rounds` rounds.
	for i in rounds:
		if not want(await until(func() -> bool: return link.live and link.duel != null and link.duel.phase != ELDuel.Phase.FINISHED and view.network_duel != null and view.network_duel.live, 40.0), "round %d starts" % (i + 1)): return
		await frames(30)
		if i == 0:
			await shot("battle")
			if part.begins_with("rated") and part != "rated_table": await _expire_phases(link)
		for turn in 8:
			if link.duel.active_side() == link.local_side: break
			view.network_duel.duel.end_phase()
			await until(func() -> bool: return view.network_duel._sequence == link._sequence, 5.0)
		link.surrender()
		if not want(await until(func() -> bool: return view.match_result_shown, 40.0), "round %d ends" % (i + 1)): return
		await shot("round-%d" % (i + 1))
		if i + 1 == rounds: return
		view.front_menu.duel_round_closed.emit(true)
		await frames(5)
		if view._round_deck != null: view._round_deck.accept()
		link.begin_round_selection()
		link.continue_round()

func _rated() -> void:
	await _own_account()
	var online: ELOnlineGames = view.online
	await shot("2-account")
	var other := await _account("Rival")
	var link := ELNetworkDuel.new()
	other.match_ready.connect(func(info: Dictionary):
		link.relay_room = info.room
		link.first_to = ELSealed.WINS
		var data: ELProfile = view.profiles[edition]
		var preset: String = ELDuelPresets.shipped(data)[0].id
		link.offer_received.connect(func(_a, _b, _c, _d, _e): link.confirm_preset(preset))
		if info.role == "host": link.host(data, ELNetworkDuel.PORT, preset, ELDuelMatch.arenas(data)[0], ELRatedWindow.resource_level(view.profiles[edition]), ELSealed.ROUNDS, false, ELSealed.TURN_SECONDS, ELSealed.DECK_SECONDS)
		else:
			# The room opens when the host's client has got there.
			await create_timer(2.0).timeout
			link.join(data, "", ELNetworkDuel.PORT)
		polls.append(link.poll.bind(true)))
	online.window._look()
	await frames(20)
	await shot("3-looking")
	var kind := ELLadder.modes(view.profiles[edition])[0]
	other.find_opponent(kind, ELLadder.rules_of(view.profiles[edition]))
	if not want(await until(func() -> bool: return online.ladder.state == ELLadder.State.FOUND), "an opponent is found"):
		print("  states ", online.ladder.state, " and ", other.state, ", queued for ", [online.ladder.mode, online.ladder._queue_again], " and ", [other.mode, other._queue_again])
		return
	await shot("4-found")
	online.ladder.answer(true)
	other.answer(true)
	await until(func() -> bool: return online.active())
	await shot("5-meeting")
	want(link._turn_seconds == ELSealed.TURN_SECONDS or not link.live, "the duel has a time limit")
	await _finish_link(link, 2)
	want(view.network_duel == null or view.network_duel._turn_seconds == ELSealed.TURN_SECONDS, "which both games keep")
	other.report(other_match(online), -1)
	want(await until(func() -> bool: return int(online.ladder.account.ratings[kind].rating) == 125), "the client reports the win and its rating rises")
	view.front_menu.duel_round_closed.emit(false)
	await shot("6-after")
	want(online.window.visible and not online.active(), "the rated window returns")
	online.ladder.forget()
	other.forget()
	await frames(30)

func other_match(online: ELOnlineGames) -> int:
	return int(online.meeting.get("match", 0))

## Lets the client's draft and the guests' run to the end.
func _draft(tables: Array) -> void:
	var online: ELOnlineGames = view.online
	want(await until(func() -> bool: return online.draft_view != null), "the draft screen opens")
	await shot("draft-1")
	# The skills of the pack lie below its cards.
	online.draft_view.scroll("pack", 99)
	await shot("draft-1-skills")
	online.draft_view.scroll("pack", -99)
	if not want(online.table != null, "the table stays open"): return
	var screen := online.draft_view
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen.entry_rect("pack", 8).get_center()
	screen._draft_input(click)
	want(screen.marked == 8 and online.table.choice < 0, "a click marks a card")
	await shot("draft-2-marked")
	screen.accept()
	await shot("draft-3-taken")
	var pictured := false
	want(await until(func() -> bool:
		for one: ELRoundTable in tables + [online.table]:
			if one != null and one.stage == ELRoundTable.Stage.DRAFT and one.choice < 0: one.pick(one.step % one.pack.size())
		if online.table.step >= 40 and not pictured:
			pictured = true
			root.get_viewport().get_texture().get_image().save_png(shots.path_join("draft-4-middle.png"))
		return online.table.stage >= ELRoundTable.Stage.DUELS, 90.0), "the draft runs to its end")

func _computer_match() -> void:
	var online: ELOnlineGames = view.online
	if not want(await until(func() -> bool: return view._round_deck != null), "the deck screen opens against a computer"): return
	await shot("bot-1-build")
	view._round_deck.accept()
	for i in 2:
		if not want(await until(func() -> bool: return view.duel_match != null and view.duel_match == online.bot_match and view.duel.phase != ELDuel.Phase.FINISHED), "round %d against the computer starts" % (i + 1)): return
		await frames(30)
		if i == 0: await shot("bot-2-battle")
		view.duel.heroes[1].health = 0
		view.duel._check_winner()
		if not want(await until(func() -> bool: return view.match_result_shown, 40.0), "round %d against the computer ends" % (i + 1)): return
		await shot("bot-3-round-%d" % (i + 1))
		view.front_menu.duel_round_closed.emit(true)
		await frames(5)
		if i == 0:
			want(view._round_deck != null and view._round_deck._sealed == online.bot_deck, "the drafted deck can be changed between rounds")
			if view._round_deck != null: view._round_deck.accept()
	if view.front_menu.screen == "duel_result": view.front_menu.duel_round_closed.emit(true)
	want(await until(func() -> bool: return online.bot_match == null), "the match with the computer is reported")

func _table() -> void:
	var online: ELOnlineGames = view.online
	view._open_network_lobby()
	var lobby: ELNetworkLobby = view._network_lobby
	lobby._modes.select(lobby._modes.get_item_index(ELSealed.TABLE))
	lobby._modes.item_selected.emit(lobby._modes.selected)
	await shot("1-lobby")
	lobby._host.pressed.emit()
	await frames(3)
	want(online.table != null and view._network_lobby == null, "the lobby opens a table")
	await until(func() -> bool: return online.table._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	online.table.set_size(4)
	var guest := ELRoundTable.new()
	guest.join(view.profiles.el2, online.table.room, "Виталий")
	guest._token = "0123456789abcdef0123456789abcdef"
	polls.append(guest.poll)
	want(await until(func() -> bool: return online.table.seats.size() == 2), "a guest sits down")
	await shot("2-table")
	online.table_window._start.pressed.emit()
	await _draft([guest])
	var links: Array[ELNetworkDuel] = []
	guest.paired.connect(func():
		if guest.pair.is_empty(): return
		if guest.pair.role == "computer":
			guest.report.call_deferred(1)
			return
		if not links.is_empty(): return
		var link := ELNetworkDuel.new()
		links.append(link)
		link.relay_room = guest.pair.room
		link.table = guest.duel_table(ELRoundTable.BUILD_SECONDS, null)
		link.sealed_dealt.connect(func(): link.confirm_sealed.call_deferred())
		if guest.pair.role == "host": link.host(view.profiles.el2, ELNetworkDuel.PORT, "", ELDuelMatch.arenas(view.profiles.el2)[0], 1, 1, false, 0, 0, ELSealed.TABLE)
		else:
			await create_timer(2.0).timeout
			link.join(view.profiles.el2, "", ELNetworkDuel.PORT)
		polls.append(link.poll.bind(true)))
	for turn in 2:
		if not await until(func() -> bool: return online.active() or online._building or online.table.stage == ELRoundTable.Stage.OVER, 40.0): break
		if online.table.stage == ELRoundTable.Stage.OVER: break
		if online._building: await _computer_match()
		else:
			want(await until(func() -> bool: return view._round_deck != null, 40.0), "the deck screen opens against the guest")
			await shot("duel-1-build")
			if view._round_deck != null: view._round_deck.accept()
			await _finish_link(links[0], 2)
			guest.report(-1)
			view.front_menu.duel_round_closed.emit(false)
		await shot("3-bracket-%d" % (turn + 1))
	want(await until(func() -> bool: return online.table != null and online.table.stage == ELRoundTable.Stage.OVER), "the table is over")
	want(ELTableDraft.champion(online.table.bracket) == 0, "the client's player won it")
	await shot("4-winner")
	want(online.table_window.visible, "the table's window shows the winner")
	online.table_window._leave.pressed.emit()
	await frames(5)
	want(online.table == null and online.table_window == null and not online.busy(), "and the table is left")

func _rated_table() -> void:
	await _own_account()
	var online: ELOnlineGames = view.online
	var ladders: Array[ELLadder] = []
	var tables := {}
	for i in 3: ladders.append(await _account("Seat%d" % i))
	for ladder in ladders:
		ladder.table_ready.connect(func(info: Dictionary):
			var table := ELRoundTable.new()
			tables[ladder] = table
			table.sit(view.profiles.el2, info.room, int(info.seat), info.names)
			table._token = "%032x" % (int(info.seat) + 1)
			# The host has noted its own already; in one process all are the same.
			if table.is_host: table.seats[0].token = table._token
			polls.append(table.poll))
		ladder.table_moved.connect(func(info: Dictionary): tables[ladder].follow(info.bracket, info.pair))
		ladder.find_opponent("table", ELLadder.rules_of(view.profiles.el2))
	online.window._modes.select(3)
	online.window._modes.item_selected.emit(3)
	online.window._look()
	if not want(await until(func() -> bool: return online.table != null, 45.0), "the server seats the client"): return
	await shot("2-waiting")
	want(await until(func() -> bool: return online.table != null and tables.values().all(func(table: ELRoundTable) -> bool: return table.stage == ELRoundTable.Stage.DRAFT) and online.table.stage == ELRoundTable.Stage.DRAFT, 45.0), "everybody sits down")
	await _draft(tables.values())
	if online.table == null: return
	want(await until(func() -> bool: return online.active() or online.table.pair.is_empty() and not online.table.bracket.is_empty(), 30.0), "the client goes to its first duel")
	await shot("3-first-duel")
	# Everybody else plays: against the client they lose, else the lower seat wins.
	var played := {}
	var links := {}
	polls.append(func():
		for ladder: ELLadder in tables:
			var table: ELRoundTable = tables[ladder]
			if table.stage != ELRoundTable.Stage.DUELS or table.pair.is_empty() or online.table == null: continue
			var pair := table.pair
			var id := int(pair.get("match", 0))
			if played.has(id * 10 + table.seat): continue
			played[id * 10 + table.seat] = true
			if int(pair.other) != online.table.seat:
				ladder.report(id, 1 if table.seat < int(pair.other) else -1)
				continue
			var link := ELNetworkDuel.new()
			links[id] = [link, ladder]
			link.relay_room = pair.room
			link.table = table.duel_table(ELRoundTable.BUILD_SECONDS, null)
			link.sealed_dealt.connect(func(): link.confirm_sealed.call_deferred())
			if pair.role == "host": link.host(view.profiles.el2, ELNetworkDuel.PORT, "", ELDuelMatch.arenas(view.profiles.el2)[0], ELRatedWindow.resource_level(view.profiles[edition]), ELSealed.ROUNDS, false, ELSealed.TURN_SECONDS, ELSealed.DECK_SECONDS, ELSealed.TABLE)
			else:
				await create_timer(2.0).timeout
				link.join(view.profiles.el2, "", ELNetworkDuel.PORT)
			polls.append(link.poll.bind(true)))
	for turn in 2:
		if not want(await until(func() -> bool: return links.size() > turn and view._round_deck != null, 40.0), "duel %d of the table opens" % (turn + 1)): return
		view._round_deck.accept()
		var id: int = links.keys()[turn]
		await _finish_link(links[id][0], 2)
		links[id][1].report(id, -1)
		view.front_menu.duel_round_closed.emit(false)
		await shot("4-after-%d" % (turn + 1))
	want(await until(func() -> bool: return online.table != null and online.table.stage == ELRoundTable.Stage.OVER), "the rated table is over")
	want(ELTableDraft.champion(online.table.bracket) == online.table.seat, "the client's player won it")
	want(await until(func() -> bool: return int(online.ladder.account.ratings.table.rating) > 100), "and is paid from the pot: %s" % online.ladder.account.ratings.table.rating)
	await shot("5-winner")
	online.leave_table()
	want(online.table == null and not online.busy(), "the table is left")
	want(await until(func() -> bool: return online.ladder.state == ELLadder.State.IDLE), "and the account is free again")
	online.ladder.forget()
	for ladder in ladders: ladder.forget()
	await frames(30)

## The client's line drops in an arranged duel and it comes back; then the
## other player leaves for good.
func _return() -> void:
	await _own_account()
	var online: ELOnlineGames = view.online
	var link := ELNetworkDuel.new()
	link.relay_room = ELRelayPeer.new_code()
	# The client is there first, before the room is open.
	online._match_ready({"match": 0, "mode": "same", "room": link.relay_room, "role": "guest", "name": "Rival"})
	await create_timer(3.0).timeout
	want(online.active() and (view.network_duel == null or not view.network_duel.live), "the client waits for the room")
	link.sealed_dealt.connect(func(): link.confirm_sealed.call_deferred(), CONNECT_ONE_SHOT)
	link.host(view.profiles.el2, ELNetworkDuel.PORT, "", ELDuelMatch.arenas(view.profiles.el2)[0], ELRatedWindow.resource_level(view.profiles[edition]), ELSealed.ROUNDS, false, ELSealed.TURN_SECONDS, ELSealed.DECK_SECONDS, ELSealed.SAME)
	polls.append(link.poll.bind(true))
	want(await until(func() -> bool: return view._round_deck != null, 30.0), "and gets in when it opens")
	if view._round_deck != null: view._round_deck.accept()
	if not want(await until(func() -> bool: return link.live and view.network_duel != null and view.network_duel.live), "the duel starts"): return
	await frames(60)
	# The game keeps the duel while the connection itself is replaced.
	var own: ELNetworkDuel = view.network_duel
	own._peer.close()
	if not want(await until(own.returning, 10.0), "the client's line drops"): return
	await shot("return-1-lost")
	var back := func() -> bool: return view.network_duel == own and own.live and not own.returning() and link._rejoin_deadline == 0
	if not want(await until(back, 40.0), "the client returns to the duel by itself"): return
	await frames(60)
	want(view.duel != null and view.duel == view.network_duel.duel and view.network_duel._digest() == link._digest(), "in the same state as the other player")
	want(not view.front_menu.is_visible_in_tree() and not online.window.visible, "with nothing over the battlefield")
	await shot("return-2-back")
	# Lose the room while the guest is waiting at the round result.
	(own if own.duel.active_side() == own.local_side else link).surrender()
	if not want(await until(func() -> bool: return view.match_result_shown and own.can_continue_round() and link.can_continue_round()), "the first round ends"): return
	view.front_menu.duel_round_closed.emit(true)
	if not want(await until(func() -> bool: return view._round_deck != null), "the guest can change decks"): return
	view._round_deck.accept()
	if not want(await until(func() -> bool: return link._remote_ready and own.waiting_for_round()), "the guest waits for round two"): return
	# Without the goodbye, which can be lost with the connection.
	link._peer.close()
	link.close()
	if not want(await until(own.returning), "the guest tries to recover the lost room"): return
	own._return_deadline = Time.get_ticks_msec() - 1
	want(await until(func() -> bool: return not online.active(), 5.0), "an absent host ends the duel after the return time")
	await shot("return-3-left")
	want(online.window.visible and view.network_duel == null, "and the rated window says so")
	online.window.hide()
	want(view.front_menu.screen == "mp_start" and not view.is_in_group(&"live_network_duel"), "closing the window leaves the multiplayer menu, with no stranded round result")
	online.ladder.forget()
	await frames(30)

## A guest who already sent a choice returns to the round result (#511).
func _round_return() -> void:
	var profile: ELProfile = view.profiles.el2
	var host := ELNetworkDuel.new()
	var guest := ELNetworkDuel.new()
	host.relay_room = ELRelayPeer.new_code()
	guest.relay_room = host.relay_room
	host.host(profile, ELNetworkDuel.PORT, "", ELDuelMatch.arenas(profile)[0], 1, 3, false, 0, 0, ELSealed.SAME)
	var host_poll := host.poll.bind(true)
	polls.append(host_poll)
	var hosted := func() -> bool:
		return host._peer != null and host._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	if not want(await until(hosted), "the local room opens"): return
	guest.join(profile, "", ELNetworkDuel.PORT)
	polls.append(guest.poll.bind(true))
	if not want(await until(func() -> bool: return host.building_sealed() and guest.building_sealed()), "both decks are dealt"): return
	host.confirm_sealed()
	guest.confirm_sealed()
	if not want(await until(func() -> bool: return host.live and guest.live), "the first round starts"): return
	(host if host.duel.active_side() == 0 else guest).surrender()
	if not want(await until(func() -> bool: return host.can_continue_round() and guest.can_continue_round()), "the first round ends"): return
	guest.continue_round()
	if not want(await until(func() -> bool: return host._remote_ready), "the host has the guest's deck"): return
	guest._peer.close()
	guest.close()
	if not want(await until(func() -> bool: return host._rejoin_deadline > 0), "the host waits for a new connection"): return
	view._open_network_lobby()
	var lobby: ELNetworkLobby = view._network_lobby
	lobby._way.select(1)
	lobby._way.item_selected.emit(1)
	lobby._address.text = host.relay_room
	lobby._join.pressed.emit()
	if not want(await until(func() -> bool: return view.match_result_shown and view.front_menu.screen == "duel_round", 45.0), "the returning guest sees the round result"): return
	await shot("return-round-1")
	var menu: ELFrontMenu = view.front_menu
	want(menu.duel_ui.round_info.get("waiting", false) and menu.buttons.RROK.disabled and not menu.buttons.RRCancel.disabled,
		"a ready guest can leave but cannot change the confirmed deck")
	await _press("RROK")
	want(view._round_deck == null and menu.is_visible_in_tree(), "pressing OK cannot hide the waiting panel")
	var back: ELNetworkDuel = view.network_duel
	polls.erase(host_poll)
	back._peer.close()
	if not want(await until(back.returning), "the connection drops again"): return
	await shot("return-round-reconnecting")
	var caption: Label = menu.labels.RRCaption
	want(caption.text.begins_with(menu.tr("Reconnecting…")) and caption.text.contains(":"), "the waiting panel counts down the return time")
	polls.append(host_poll)
	if not want(await until(func() -> bool: return back.live and not back.returning() and host._rejoin_deadline == 0), "the guest returns automatically"): return
	want(caption.text == menu.tr("Waiting for the other player…"), "the waiting caption returns with the connection")
	host.continue_round()
	if not want(await until(func() -> bool: return host._round_index == 1 and back._round_index == 1), "the second round starts without another guest action"): return
	await shot("return-round-2")
	want(not menu.is_visible_in_tree() and view._round_deck == null and host._digest() == back._digest(), "both players have the same second round and the battlefield is clear")
	# Close the client here. Opening the main menu would start loading
	# its 3D figure just as this test exits.
	view.queue_free()
	host.close()
	await frames(5)

## A button of the rated games' window by its text; null when it is not shown.
func _shown(text: String) -> Button:
	for button: Button in view.online.window.find_children("*", "Button", true, false):
		if button.text == view.online.t(text) and button.is_visible_in_tree(): return button
	return null

func _status() -> String:
	return view.online.window._status.text

## The rated games' modes against the computer while no server answers.
func _computer() -> void:
	var online: ELOnlineGames = view.online
	OS.set_environment("DEMIURGES_LADDER", "ws://127.0.0.1:9/ladder")
	online.connect_ladder(ELLadder.new(Crypto.new().generate_random_bytes(32).hex_encode()))
	await _press("MSGameSpy")
	want(await until(func() -> bool: return online.ladder.failures > 1, 40.0), "no server answers")
	await frames(3)
	want(_status() == online.t("The server of rated games does not answer. Trying again…"), "and the window says so")
	await shot("1-offline")
	for mode in ELLadder.modes(view.profiles[edition]):
		if mode == "table": continue
		online.window._modes.select(ELLadder.modes(view.profiles[edition]).find(mode))
		online.window._modes.item_selected.emit(online.window._modes.selected)
		await shot("2-%s" % mode)
		var button := _shown("Play the computer")
		if not want(button != null and not button.disabled, "%s: the computer can be played" % mode): return
		button.pressed.emit()
		await frames(5)
		if mode in ["same", "separate"]:
			if not want(view._round_deck != null and not online.window.visible, "%s: the deck screen opens" % mode): return
			# Left before it began, then begun again.
			view._round_deck.surrendered.emit()
			view._round_deck.surrendered.emit()
			await frames(5)
			want(online.window.visible and not online.busy(), "%s: the deck screen can be left" % mode)
			_shown("Play the computer").pressed.emit()
			await _computer_match()
		else: await _own_hero_match()
		# The summary of the match, then the rated games.
		if view.front_menu.screen in ["duel_round", "duel_result"]: view.front_menu.duel_round_closed.emit(true)
		if not want(await until(func() -> bool: return online.window.visible and not online.busy() and view.duel_match == null, 10.0), "%s: the rated window returns" % mode): return
	# A match with an own hero after dealt cards has nothing of theirs left,
	# and is left in the middle.
	online.window._modes.select(0)
	online.window._modes.item_selected.emit(0)
	_shown("Play the computer").pressed.emit()
	await frames(5)
	want(online.bot_match != null and online.bot_deck == null and view._round_deck == null, "a match with an own hero follows without the dealt deck")
	want(await until(func() -> bool: return view.duel_match != null and view.duel.phase != ELDuel.Phase.FINISHED and not view.front_menu.is_visible_in_tree()), "another match starts")
	view._show_front_menu()
	want(await until(func() -> bool: return online.window.visible and not online.busy(), 10.0), "and is left for the rated window")
	await shot("3-left")

func _own_hero_match() -> void:
	var online: ELOnlineGames = view.online
	for i in 2:
		if not want(await until(func() -> bool: return online.bot_match != null and view.duel_match == online.bot_match and view.duel.phase != ELDuel.Phase.FINISHED), "round %d with an own hero starts" % (i + 1)): return
		await frames(30)
		if i == 0: await shot("hero-battle")
		view.duel.heroes[1].health = 0
		view.duel._check_winner()
		if not want(await until(func() -> bool: return view.match_result_shown, 40.0), "round %d with an own hero ends" % (i + 1)): return
		await shot("hero-round-%d" % (i + 1))
		view.front_menu.duel_round_closed.emit(true)
		await frames(5)
		if i == 0 and view._round_deck != null: view._round_deck.accept()
	want(await until(func() -> bool:
		if view.front_menu.screen == "duel_result" and online.bot_match != null: view.front_menu.duel_round_closed.emit(true)
		return online.bot_match == null), "the match with an own hero is over")

## Every way out of a search and of a duel that waits.
func _cancel() -> void:
	await _own_account()
	var online: ELOnlineGames = view.online
	var ladder := online.ladder
	var live := OS.get_environment("DEMIURGES_LADDER")
	online.window._look()
	want(await until(func() -> bool: return ladder.state == ELLadder.State.QUEUED), "the search begins")
	# The line drops while an opponent is looked for.
	OS.set_environment("DEMIURGES_LADDER", "ws://127.0.0.1:9/ladder")
	ladder._socket.close()
	want(await until(func() -> bool: return ladder.state == ELLadder.State.OFFLINE), "the line drops during the search")
	await frames(3)
	want(_status() == online.t("The connection was lost. The search goes on when it is back."), "the window tells that the search goes on")
	await shot("cancel-1-dropped")
	var stop := _shown("Stop looking")
	if not want(stop != null and not stop.disabled, "the search can be stopped without a connection"): return
	stop.pressed.emit()
	OS.set_environment("DEMIURGES_LADDER", live)
	want(await until(func() -> bool: return ladder.state == ELLadder.State.IDLE), "the line is back")
	await frames(60)
	want(ladder.state == ELLadder.State.IDLE and not ladder.searching(), "and the stopped search does not begin again")
	# Stopped before the server has answered.
	online.window._look()
	online.window._look()
	await frames(60)
	want(ladder.state == ELLadder.State.IDLE, "a search stopped at once stays stopped")
	# An arranged duel the other player has not reached yet.
	var kind := ELLadder.modes(view.profiles[edition])[0]
	var rules := ELLadder.rules_of(view.profiles[edition])
	var other := await _account("Rival")
	online.window._look()
	other.find_opponent(kind, rules)
	if not want(await until(func() -> bool: return ladder.state == ELLadder.State.FOUND and other.state == ELLadder.State.FOUND), "an opponent is found"): return
	ladder.answer(true)
	other.answer(true)
	want(await until(func() -> bool: return online.active() and online.window.visible), "the duel is arranged")
	var id := other_match(online)
	# The line of the ladder has nothing to say about it.
	ladder._socket.close()
	await until(func() -> bool: return ladder.state == ELLadder.State.OFFLINE)
	await frames(3)
	want(_status().contains(str(online.meeting.get("name", "?"))), "the window goes on waiting for the opponent (%s)" % _status())
	await shot("cancel-2-meeting")
	want(await until(func() -> bool: return ladder.state == ELLadder.State.IDLE), "the ladder is back")
	var leave := _shown("Leave the duel")
	if not want(leave != null, "the waiting duel can be left"): return
	leave.pressed.emit()
	await frames(5)
	want(not online.active() and view.network_duel == null and online.window.visible and _shown("Find an opponent") != null, "at once, as nothing was played")
	await shot("cancel-3-left")
	# This player is free again before the other one has given up.
	online.window._look()
	want(await until(func() -> bool: return ladder.state == ELLadder.State.QUEUED, 5.0), "and another opponent can be looked for")
	online.window._look()
	other.report(id, 2)
	await frames(60)
	want(int(ladder.account.ratings[kind].rating) == 100 and int(ladder.account.ratings[kind].losses) == 0, "no rating changes")
	want(_status() == online.t("The duel was not played, so it does not count."), "the server agrees (%s)" % _status())
	# The same with the window's own button.
	online._match_ready({"match": 0, "mode": "same", "room": ELRelayPeer.new_code(), "role": "host", "name": "Rival"})
	await frames(20)
	online.window.get_ok_button().pressed.emit()
	await frames(10)
	want(not online.active() and online.window.visible, "closing the window leaves a waiting duel")
	# Once both are there, leaving is a defeat and is asked twice.
	var link := ELNetworkDuel.new()
	link.relay_room = ELRelayPeer.new_code()
	link.sealed_dealt.connect(func(): pass)
	link.host(view.profiles.el2, ELNetworkDuel.PORT, "", ELDuelMatch.arenas(view.profiles.el2)[0], ELRatedWindow.resource_level(view.profiles.el2), ELSealed.ROUNDS, false, ELSealed.TURN_SECONDS, ELSealed.DECK_SECONDS, ELSealed.SAME)
	polls.append(link.poll.bind(true))
	await create_timer(1.5).timeout
	online._match_ready({"match": 0, "mode": "same", "room": link.relay_room, "role": "guest", "name": "Rival"})
	want(await until(func() -> bool: return view._round_deck != null, 30.0), "both players meet")
	view._round_deck.accept()
	await frames(10)
	leave = _shown("Leave the duel")
	if not want(leave != null, "the player waits for the other one's deck"): return
	online.window.get_ok_button().pressed.emit()
	await frames(10)
	want(online.active() and online.window.visible and _status() == online.t("The duel has begun: leaving it is a defeat. Press again to leave."), "the first press warns")
	await shot("cancel-4-warned")
	leave.pressed.emit()
	await frames(10)
	want(not online.active() and online.window.visible and _status() == online.t("You left the duel."), "the second leaves")
	want(await until(func() -> bool: return link._peer == null, 10.0) and link.ending == "left", "and the other player is told at once")
	ladder.forget()
	other.forget()
	await frames(30)

## The client types a table's code into the lobby.
func _join() -> void:
	var online: ELOnlineGames = view.online
	var host := ELRoundTable.new()
	host.host(view.profiles.el2, "Виталий")
	# In one process both have the same.
	host.seats[0].token = "0123456789abcdef0123456789abcdef"
	polls.append(host.poll)
	await until(func() -> bool: return host._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	await _press("MSTCPIP")
	var lobby: ELNetworkLobby = view._network_lobby
	if not want(lobby != null, "the menu's button opens the lobby"): return
	lobby._address.text = "t-" + host.room.to_lower()
	await shot("join-1-code")
	lobby._join.pressed.emit()
	want(await until(func() -> bool: return host.seats.size() == 2 and online.table != null and online.table.seats.size() == 2), "the code leads to the table")
	await shot("join-2-table")
	host.close()
	want(await until(func() -> bool: return online.table == null or online.table.stage == ELRoundTable.Stage.OVER or not online.busy(), 15.0), "the host's leaving closes the table")
	want(view.front_menu.screen == "mp_start" and view.front_menu.duel_ui.message != null, "and says so over the menu")
	await shot("join-3-closed")
	view.front_menu.duel_ui.close_message()
	await _press("MSTCPIP")
	want(view._network_lobby != null, "the lobby opens again")

func _looks() -> void:
	await _own_account()
	var online: ELOnlineGames = view.online
	await shot("looks-1-account")
	online.window.hide()
	view._open_network_lobby()
	var lobby: ELNetworkLobby = view._network_lobby
	lobby._modes.select(lobby._modes.get_item_index(ELSealed.TABLE))
	lobby._modes.item_selected.emit(lobby._modes.selected)
	await shot("looks-2-lobby")
	lobby._host.pressed.emit()
	await until(func() -> bool: return online.table != null and online.table._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	online.table.set_size(8)
	await shot("looks-3-table")
	online.table_window._start.pressed.emit()
	await until(func() -> bool: return online.draft_view != null)
	await until(func() -> bool:
		if online.table.choice < 0 and online.table.step < 26: online.table.pick(online.table.step % online.table.pack.size())
		return online.table.step >= 26, 60.0)
	await shot("looks-4-draft")
	await until(func() -> bool:
		if online.table.stage == ELRoundTable.Stage.DRAFT and online.table.choice < 0: online.table.pick(0)
		return online.table.stage >= ELRoundTable.Stage.DUELS, 90.0)
	await _computer_match()
	if online.table.stage != ELRoundTable.Stage.OVER:
		want(await until(func() -> bool: return online._building and view._round_deck != null), "the deck screen opens for the next one")
		view._round_deck.hide()
		online.show_table()
		await shot("looks-5-bracket")
		online.leave_table()
		await frames(5)
		want(view._round_deck == null, "leaving closes it")
	want(online.table == null and not online.busy(), "and other games can be opened")
	online.ladder.forget()
	await frames(30)

func _run() -> void:
	part = "table"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
		if arg.begins_with("--part="): part = arg.trim_prefix("--part=")
	if not (OS.get_environment("DEMIURGES_RELAY").begins_with("ws://127.0.0.1") and OS.get_environment("DEMIURGES_LADDER").begins_with("ws://127.0.0.1")):
		print("FAIL: set DEMIURGES_RELAY and DEMIURGES_LADDER to a local server")
		return quit(1)
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	view = load("res://scenes/duel.tscn").instantiate()
	view.launch_as_game = true
	root.add_child(view)
	await until(func() -> bool: return view.front_menu != null and view.front_menu.is_visible_in_tree(), 20.0)
	if part.ends_with("_first"): edition = "el1"
	if view.front_menu == null or not view.profiles.has(edition):
		print("FAIL: the menu did not open with the game mounted")
		return quit(1)
	view.front_menu._choice._chosen(edition)
	await frames(5)
	view.front_menu.show_screen("mp_start")
	await shot("0-menu")
	match part:
		"rated", "rated_first": await _rated()
		"rated_table": await _rated_table()
		"return": await _return()
		"round_return": await _round_return()
		"join": await _join()
		"computer", "computer_first": await _computer()
		"cancel": await _cancel()
		"looks": await _looks()
		_: await _table()
	print("online capture: %d failures" % failures)
	quit(1 if failures > 0 else 0)

func _init() -> void:
	_run.call_deferred()
