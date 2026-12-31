extends SceneTree
## Headless multiplayer check: a host and a guest in one process connect over
## ENet on 127.0.0.1 for online autochess (Etherlords II), network duels (both
## editions), sealed duels and a round table (Etherlords II) and the strategic
## game (Etherlords I), then exchange a few
## messages and confirm both sides stay in sync. Folders default to the ones
## saved in the game's settings:
##
##   godot --headless --path game --script ../tools/network_check.gd -- [--el1="C:/Games/Etherlords"] [--el2="C:/Games/Etherlords II"] [--relay=ws://127.0.0.1:8787/relay]
##
## With --relay every test runs a second time through that online relay
## (`npx wrangler dev` serves one locally from worker.js). --relay=local runs
## them through a stand-in for the relay in this process (LocalRelay below,
## the same rooms and routing as RelayRoom in worker.js), so the relay path
## is checked without the internet. Without --relay, the strategic game still
## plays once through the local stand-in, as it is the one that uses more
## than one channel; so does the round table, which needs rooms.
##
## With --ladder=ws://127.0.0.1:8787/ladder the rated games are played too:
## two accounts are made, matched and rated on that server. Never point it at
## the live site.

var failures: Array[String] = []
var _local_relay: LocalRelay
## The room code of the current test when it runs through the relay.
var _room := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.trim_prefix("--" + name + "=")
	return fallback

func _profile(id: String) -> ELProfile:
	var folder := _arg(id, "")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get(id, ""))
	var p := ELProfile.new()
	if folder.is_empty() or not p.mount(id, folder): return null
	return p

## A relay room exists once the host is connected; guests join after that.
func _hosted(host: Object) -> void:
	await _wait(func(): return host._peer != null and host._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, [func(): if host._peer != null: host._peer.poll()], 10.0)

func _wait(cond: Callable, polls: Array[Callable], seconds := 20.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < deadline:
		if _local_relay != null: _local_relay.poll()
		for p in polls: p.call()
		if cond.call(): return true
		await process_frame
		OS.delay_msec(5)
	return false

## --only=rules, table, leaves, rated, rated_first, rated_table, verdict, direct or relay runs that
## part alone; only the two rated ones must not run at the same time as others
## of their kind on one server.
func _run() -> void:
	var el1 := _profile("el1")
	var el2 := _profile("el2")
	check(el1 != null, "EL1 data mounted (pass --el1=<folder>)")
	check(el2 != null, "EL2 data mounted (pass --el2=<folder>)")
	var modes := [""]
	var relay := _arg("relay", "")
	var strategic_only := relay.is_empty()
	if relay.is_empty() or relay == "local":
		_local_relay = LocalRelay.new()
		var port := 27380
		while _local_relay.start(port) != OK and port < 27400: port += 1
		relay = "ws://127.0.0.1:%d/relay" % port
	OS.set_environment("DEMIURGES_RELAY", relay)
	if el2 != null:
		var only := _arg("only", "")
		var rated := _arg("ladder", "")
		OS.set_environment("DEMIURGES_LADDER", rated)
		if only in ["", "rules"]:
			_sealed_rules(el2)
			_table_rules(el2)
		if only in ["", "table"]: await _table(el2)
		if only in ["", "leaves"]: await _table_leaves(el2)
		if only == "verdict" or (only in ["", "relay"] and not strategic_only): await _verdicts(el2)
		if not rated.is_empty() and only in ["", "rated"]: await _rated(el2, "separate")
		if not rated.is_empty() and only in ["", "rated_first"] and el1 != null: await _rated(el1, "first_duel")
		if not rated.is_empty() and only in ["", "rated_table"]: await _rated_table(el2)
	match _arg("only", ""):
		"": modes.append(relay)
		"direct": pass
		"relay": modes = [relay]
		_: modes.clear()
	for mode: String in modes:
		print("#### %s" % ("relay " + mode if not mode.is_empty() else "direct (ENet)"))
		var all := mode.is_empty() or not strategic_only
		if el2 != null and all:
			_room = ELRelayPeer.new_code() if not mode.is_empty() else ""
			await _autochess(el2)
		if el1 != null and all:
			_room = ELRelayPeer.new_code() if not mode.is_empty() else ""
			await _duel(el1, 27284)
		if el2 != null and all:
			_room = ELRelayPeer.new_code() if not mode.is_empty() else ""
			await _duel(el2, 27285)
			if not mode.is_empty():
				for first in 2:
					_room = ELRelayPeer.new_code()
					await _return_between_rounds(el2, first)
				if _local_relay != null:
					_room = ELRelayPeer.new_code()
					await _return_between_rounds(el2, 0, true)
					_room = ELRelayPeer.new_code()
					await _return_between_rounds(el2, 1, false, true)
			for sealed: int in [ELSealed.SAME, ELSealed.SEPARATE]:
				_room = ELRelayPeer.new_code() if not mode.is_empty() else ""
				await _sealed_duel(el2, 27286 + sealed, sealed)
				await _sealed_score(el2, 27281, [0, 1, -1], 0)
				await _sealed_score(el2, 27282, [-1, -1, 1], -1)
				await _sealed_score(el2, 27283, [-1, -1, -1], 0)
		if el1 != null:
			_room = ELRelayPeer.new_code() if not mode.is_empty() else ""
			await _strategic(el1)
		if not mode.is_empty():
			# A room nobody hosts fails quickly with a reason.
			var lost := ELNetworkDuel.new()
			lost.relay_room = ELRelayPeer.new_code()
			var reason := [""]
			lost.closed.connect(func(r): reason[0] = r)
			lost.join(el1 if el1 != null else el2, "", ELNetworkDuel.PORT)
			await _wait(func(): return not reason[0].is_empty(), [func(): lost.poll(true)], 10.0)
			check(not reason[0].is_empty(), "relay: joining an empty room fails (%s)" % reason[0])
			lost.close()
	if _local_relay != null: _local_relay.stop()
	print("network check: %d failures" % failures.size())
	quit(1 if not failures.is_empty() else 0)

# --- Autochess (EL2) -------------------------------------------------------
func _autochess(profile: ELProfile) -> void:
	print("== Autochess (EL2) ==")
	var host := ELAutochessOnline.new()
	host.relay_room = _room
	var guest := ELAutochessOnline.new()
	guest.relay_room = _room
	var log := []
	host.closed.connect(func(r): log.append("host closed: " + r))
	guest.closed.connect(func(r): log.append("guest closed: " + r))
	var guest_started := [false]
	guest.started.connect(func(_g, s): guest_started[0] = true; print("  guest seat ", s))
	check(host.host(profile, 27290, "Host", "") == OK, "autochess host opens port")
	await _hosted(host)
	check(guest.join(profile, "127.0.0.1", 27290, "Guest", "") == OK, "autochess guest starts connecting")
	var polls: Array[Callable] = [func(): host.poll(0.016), func(): guest.poll(0.016)]
	check(await _wait(func(): return host.lobby.size() == 2 and guest.lobby.size() == 2, polls), "autochess guest joins lobby (host sees %d, guest sees %d)" % [host.lobby.size(), guest.lobby.size()])
	var game := host.start_match(12345)
	check(game != null, "autochess host starts match")
	check(await _wait(func(): return guest_started[0], polls), "autochess guest receives start")
	if guest_started[0]:
		check(guest.game.stage == host.game.stage, "autochess stages match (%s / %s)" % [guest.game.stage, host.game.stage])
		# A guest command reaches the host.
		guest.send_command("ready", [])
		await _wait(func(): return host.game.ready[1], polls, 3.0)
		check(host.game.ready[1], "autochess guest 'ready' command reaches host")
		# During a battle (no states are sent then) a guest's refresh still
		# comes back to it, and the battle speed is shared by the table.
		host.game.companies[1].ether = 50
		host.game.start_fight()
		check(await _wait(func(): return guest.game.stage == "fight", polls), "autochess guest enters the battle")
		var shop_before: Array = guest.game.companies[1].shop.duplicate(true)
		guest.send_command("refresh", [])
		var refreshed := func() -> bool: return guest.game.companies[1].shop != shop_before and guest.game.companies[1].shop == host.game.companies[1].shop
		check(await _wait(refreshed, polls, 5.0), "autochess guest refresh during a battle reaches the guest")
		check(guest.game.stage == "fight", "autochess guest stays in its battle after shopping")
		guest.send_command("speed", [2.0])
		check(await _wait(func(): return host.game.speed == 2.0 and guest.game.speed == 2.0, polls, 5.0), "autochess guest's ×2 reaches the whole table")
		# The host settles the battle, so the rejoin below seats at once.
		# Both machines play the round's battles themselves; the guest
		# compares its results with the host's settled ones.
		var guard := 0
		while (host.game.stage == "fight" or guest.game.stage == "fight") and guard < 2000:
			if host.game.stage == "fight": host.game.process(0.5)
			if guest.game.stage == "fight": guest.process_guest(0.5)
			guard += 1
		var heard := []
		guest.message.connect(func(t): heard.append(t))
		await _wait(func(): return guest._checked_round == guest.game.round_number, polls, 5.0)
		check(guest._checked_round == host.game.round_number and guest.divergences == 0, "autochess guest's own battles match the host's results (%s)" % str(heard))
	for l in log: print("  ", l)
	check(log.is_empty(), "autochess no disconnects")
	if guest_started[0]:
		# The guest drops; the computer takes the hero until the guest rejoins.
		guest.close()
		await _wait(func(): return host.game.controllers[1] == "computer", [func(): host.poll(0.016)], 10.0)
		check(host.game.controllers[1] == "computer", "autochess computer takes a dropped guest's hero")
		# A stranger cannot take the seat.
		var own_token := ELAutochessOnline.token()
		ELAutochessOnline._token = "stranger"
		var stranger := ELAutochessOnline.new()
		stranger.relay_room = _room
		var refused := [""]
		stranger.closed.connect(func(r): refused[0] = r)
		stranger.join(profile, "127.0.0.1", 27290, "Stranger", "")
		await _wait(func(): return not refused[0].is_empty(), [func(): host.poll(0.016), func(): stranger.poll(0.016)], 10.0)
		check(refused[0] == "The game has already started.", "autochess stranger refused after start (%s)" % refused[0])
		stranger.close()
		ELAutochessOnline._token = own_token
		var back := ELAutochessOnline.new()
		back.relay_room = _room
		var back_seat := [-1]
		back.started.connect(func(_g, s): back_seat[0] = s)
		back.join(profile, "127.0.0.1", 27290, "Guest", "")
		await _wait(func(): return back_seat[0] >= 0, [func(): host.poll(0.016), func(): back.poll(0.016)], 10.0)
		check(back_seat[0] == 1 and host.game.controllers[1] == "remote" and not host.game.names[1].ends_with(" (AI)"), "autochess guest rejoins its own seat (seat %d)" % back_seat[0])
		back.close()
	guest.close(); host.close()
	# Join-box addresses.
	check(ELAutochessOnline.parse_address("example.org") == ["example.org", ELAutochessOnline.PORT], "address without port")
	check(ELAutochessOnline.parse_address("10.0.0.2:4000") == ["10.0.0.2", 4000], "IPv4 address with port")
	check(ELAutochessOnline.parse_address("fe80::1") == ["fe80::1", ELAutochessOnline.PORT], "bare IPv6 address")
	check(ELAutochessOnline.parse_address("[2001:db8::5]:4000") == ["2001:db8::5", 4000], "bracketed IPv6 address with port")
	check(ELAutochessOnline.parse_address("[::1]") == ["::1", ELAutochessOnline.PORT], "bracketed IPv6 address without port")

# --- Duel (EL1 / EL2) ------------------------------------------------------
func _duel(profile: ELProfile, port: int) -> void:
	var tag := profile.id.to_upper()
	print("== Network duel (%s) ==" % tag)
	var shipped := ELDuelPresets.shipped(profile)
	var arenas := ELDuelMatch.arenas(profile)
	var level := ELDuelCosts.resource_levels(profile).y
	if profile.id == "el2": level -= 1  # stay off the sandbox level
	var deck := ""
	for p in shipped:
		if ELDuelMatch.side_valid(shipped, p, level):
			deck = String(p.id); break
	check(not deck.is_empty() and not arenas.is_empty(), "%s duel has a preset (%s) and arena (%s)" % [tag, deck, arenas[0] if not arenas.is_empty() else "-"])
	var host := ELNetworkDuel.new()
	host.relay_room = _room
	var guest := ELNetworkDuel.new()
	guest.relay_room = _room
	var log := []
	host.closed.connect(func(r): log.append("host closed: " + r))
	guest.closed.connect(func(r): log.append("guest closed: " + r))
	host.message.connect(func(t): print("  host: ", t))
	guest.message.connect(func(t): print("  guest: ", t))
	var offered := [false]
	guest.offer_received.connect(func(_a, _b, _c, _d, _e): offered[0] = true)
	check(host.host(profile, port, deck, arenas[0], level, 1) == OK, "%s duel host opens port" % tag)
	await _hosted(host)
	check(guest.join(profile, "127.0.0.1", port) == OK, "%s duel guest starts connecting" % tag)
	var polls: Array[Callable] = [func(): host.poll(true), func(): guest.poll(true)]
	check(await _wait(func(): return offered[0], polls), "%s duel guest receives offer" % tag)
	if offered[0]:
		check(guest.confirm_preset(deck) == OK, "%s duel guest picks preset" % tag)
		check(await _wait(func(): return host.live and guest.live, polls), "%s duel both sides live" % tag)
	if host.live and guest.live:
		check(host._digest() == guest._digest(), "%s duel initial states identical" % tag)
		check(guest.send_chat("hello"), "%s duel chat send" % tag)
		await _wait(func(): return host.chat_history.size() > 0, polls, 3.0)
		check(host.chat_history.size() > 0, "%s duel chat received" % tag)
		var steps: int = await _phases(host, guest, polls, 6)
		check(steps >= 3, "%s duel %d phase changes applied on both sides" % [tag, steps])
		if host.duel != null and guest.duel != null:
			check(host._digest() == guest._digest(), "%s duel states identical after play" % tag)
		await _clock_authority(host, guest, polls, tag)
	for l in log: print("  ", l)
	check(log.is_empty(), "%s duel no disconnects/desync" % tag)
	if host.live and guest.live and not _room.is_empty(): await _broken_lines(host, guest, polls, tag, log)
	if host.live and guest.live:
		await _duel_rejoin(profile, port, tag, host, guest, log)
	guest.close(); host.close()
	if profile.id == "el2" and _room.is_empty():
		await _lost_lan_result(profile, port, deck, arenas[0], level)
		await _lost_lan_result(profile, port, deck, arenas[0], level, true)

## A guest can see a winning spell finish before the host accepts it. The
## clock may have ended the phase at the same sequence number instead.
func _verdicts(profile: ELProfile) -> void:
	var shipped := ELDuelPresets.shipped(profile)
	var level := ELDuelCosts.resource_levels(profile).y - 1
	var deck := ""
	for preset: Dictionary in shipped:
		if ELDuelMatch.side_valid(shipped, preset, level):
			deck = String(preset.id)
			break
	for mode: String in ["delayed", "legacy", "clock", "silent", "expire", "quit", "menu"]:
		if mode == "silent" and _local_relay == null: continue
		_room = ELRelayPeer.new_code()
		var host := ELNetworkDuel.new()
		var guest := ELNetworkDuel.new()
		host.relay_room = _room
		guest.relay_room = _room
		guest.offer_received.connect(func(_a, _b, _c, _d, _e): guest.confirm_preset(deck), CONNECT_ONE_SHOT)
		var polls: Array[Callable] = [host.poll.bind(true), guest.poll.bind(true)]
		host.host(profile, ELNetworkDuel.PORT, deck, ELDuelMatch.arenas(profile)[0], level, 1, false, 10)
		await _hosted(host)
		guest.join(profile, "", ELNetworkDuel.PORT)
		if await _wait(func(): return host.live and guest.live, polls):
			await _verdict(host, guest, polls, mode)
		else: check(false, "%s verdict: could not start" % mode)
		guest.close()
		host.close()

func _verdict(host: ELNetworkDuel, guest: ELNetworkDuel, polls: Array[Callable], mode: String) -> void:
	var tag := "%s verdict: " % mode
	for i in 6:
		if guest.duel.active_side() == 1 and guest.duel.phase == ELDuel.Phase.ATTACK: break
		await _phases(host, guest, polls, 1)
	for link: ELNetworkDuel in [host, guest]:
		link.duel.heroes[0].health = 1
		link.duel.heroes[1].mana = 10
		link.duel._give_card(1, "ZAPP")
		if mode == "legacy": link._receive(["chat", "", [ELNetworkDuel.EMOTES]])
	if mode == "silent": _local_relay.cut(_room, false, true)
	if not guest.duel.cast(guest.duel.heroes[1].hand.size() - 1, 0) or not guest.match_state.finished() or guest.match_state.result(1) != 1:
		return check(false, tag + "the guest could not make the deciding move")
	if mode == "legacy":
		check(not guest.waiting_for_result() and await _wait(func(): return host.match_state.finished(), polls, 3.0), tag + "no receipt needed from an older host")
		return
	check(guest.waiting_for_result() and guest.rejoin_time_remaining() > 0, tag + "the guest awaits the host")
	match mode:
		"clock", "silent":
			host._force_phase_end()
			check(host._sequence == guest._sequence and host._digest() != guest._digest(), tag + "the host ended the same phase first")
			if mode == "silent": _cut(guest, false, true)
			var restored := func() -> bool:
				return host.live and guest.live and host._rejoin_deadline == 0 and not guest.waiting_for_result() and not guest.match_state.finished() and host._digest() == guest._digest()
			var back := await _wait(restored, polls, 6.0)
			check(back, tag + "the disputed win is discarded and the host's position restored")
			if back: check(await _phases(host, guest, polls, 1) == 1 and host._digest() == guest._digest(), tag + "play continues in sync")
		"delayed":
			# The host returns to the menu before the guest polls again.
			check(await _wait(func(): return host.match_state.finished(), [host.poll.bind(true)], 3.0), tag + "host received the final move")
			host.leave()
			check(host.live and not host.waiting_for_result(), tag + "host leaves without blocking or closing the guest's room")
			var watching: Array[Callable] = [guest.poll.bind(true)]
			var delivered := await _wait(func(): return not guest.waiting_for_result() and not host.live, watching, 3.0)
			check(delivered and guest.match_state != null and guest.match_state.result(1) == 1, tag + "the guest gets confirmation before the room closes")
		_: await _end_verdict(host, guest, mode, tag)

## Only the reporting and exit paths of the actual online client are needed.
class VerdictView extends Node:
	var network_duel: ELNetworkDuel
	var front_menu: ELFrontMenu
	var game_console := self
	func refresh_chat() -> void: pass
	func _close_round_deck() -> void: pass

class VerdictReports extends ELLadder:
	var sent := []
	func report(_id: int, result: int) -> void: sent.append(result)

func _end_verdict(host: ELNetworkDuel, guest: ELNetworkDuel, mode: String, tag: String) -> void:
	var client := VerdictView.new()
	var reports := VerdictReports.new()
	var online := ELOnlineGames.new()
	client.network_duel = guest
	online.build(client)
	online.ladder = reports
	online.meeting = {"match": 1, "over": false, "live": true, "role": "guest"}
	guest.closed.connect(online._link_closed)
	client.add_child(online)
	root.add_child(client)
	if mode == "expire":
		guest._verdict_deadline = Time.get_ticks_msec() - 1
		guest.poll(true)
		check(guest.ending == "unconfirmed" and guest.match_state == null and not online.active(), tag + "no endless wait or speculative replay")
	if mode == "menu":
		online.give_up()
		check(guest.live and guest._finish_deadline > 0, tag + "returning to the menu keeps delivery running")
	client.free()
	if mode == "menu": ELNetworkDuel.close_deliveries()
	check(reports.sent == [2] and not guest.live and guest._finish_deadline == 0, tag + "no win reported and no orphaned delivery")
	if mode == "quit" and _local_relay == null:
		# A separate local Worker can keep serving messages during shutdown.
		var sent := await _wait(func(): return host.match_state != null and host.match_state.finished(), [host.poll.bind(true)], 3.0)
		check(sent, tag + "the final move was flushed to the host")

## A LAN guest comes back by address. The host can win or lose on their
## own turn while the guest is offline, then immediately press OK.
func _lost_lan_result(profile: ELProfile, port: int, deck: String, arena: String, level: int, replace := false) -> void:
	var host := ELNetworkDuel.new()
	var guest := ELNetworkDuel.new()
	var polls: Array[Callable] = [host.poll.bind(true), guest.poll.bind(true)]
	guest.offer_received.connect(func(_a, _b, _c, _d, _e): guest.confirm_preset(deck), CONNECT_ONE_SHOT)
	host.host(profile, port, deck, arena, level, 1)
	guest.join(profile, "127.0.0.1", port)
	if await _wait(func(): return host.live and guest.live, polls):
		for i in 6:
			if host.duel.active_side() == 0: break
			await _phases(host, guest, polls, 1)
		guest._remote = 0
		guest.close()
		check(await _wait(func(): return host._rejoin_deadline > 0, [host.poll.bind(true)], 10.0), "LAN host waits for a guest before the verdict")
		check(host.surrender(), "LAN host finishes with the guest offline")
		var verdict := host._digest()
		host.leave()
		check(host.live and host._finish_deadline == host._rejoin_deadline, "LAN result remains available until the original rejoin deadline")
		if replace:
			var next := ELNetworkDuel.new()
			check(next.host(profile, port, deck, arena, level, 1) == OK and not host.live, "A new LAN duel can immediately reuse the same UDP port")
			next.close()
		elif host.live:
			var back := ELNetworkDuel.new()
			back.join(profile, "127.0.0.1", port)
			var watching: Array[Callable] = [back.poll.bind(true)]
			var delivered := await _wait(func(): return back.live and back.match_state.finished(), watching, 8.0)
			check(delivered and back._digest() == verdict, "LAN guest rejoins by address and sees the verdict")
			check(await _wait(func(): return not host.live, watching, 3.0), "LAN host stops serving the confirmed result")
			back.close()
	else: check(false, "LAN result test could not start a match")
	guest.close()
	host.close()

## Breaks a player's line to the relay, which then knows of it or does not.
func _cut(link: ELNetworkDuel, is_host: bool, silently: bool) -> void:
	var peer := link._peer as ELRelayPeer
	if _local_relay == null:
		# A real server: the connection is left open and forgotten, or let go.
		if silently: _forgotten.append(peer._socket)
		peer._socket = WebSocketPeer.new()
		peer._drop_all()
		return
	_local_relay.cut(_room, is_host, silently)
	if not silently: return
	# As if the silence had already lasted.
	peer._answers = true
	peer._heard_at = Time.get_ticks_msec() - ELRelayPeer.SILENCE_MSEC

var _forgotten: Array[WebSocketPeer] = []

## A line that breaks under a running duel is mended by the game itself,
## whichever side it was and also when nobody was told that it broke.
func _broken_lines(host: ELNetworkDuel, guest: ELNetworkDuel, polls: Array[Callable], tag: String, log: Array) -> void:
	var mended := func() -> bool: return not host.returning() and not guest.returning() and host._rejoin_deadline == 0 and host._remote != 0 and guest._remote != 0 and host._digest() == guest._digest() and host._sequence == guest._sequence
	for what: String in ["guest", "host", "guest silently", "host silently"]:
		var is_host := what.begins_with("host")
		var broken := host if is_host else guest
		var board := guest.duel
		_cut(broken, is_host, what.ends_with("silently"))
		var noticed: bool = await _wait(func(): return broken.returning(), polls, 10.0)
		var back: bool = await _wait(mended, polls, 20.0)
		check(noticed and back and host.live and guest.live and guest.duel == board, "%s duel goes on after the %s was cut off (%s)" % [tag, what, [noticed, back, guest.duel == board, log]])
		if not back: return
		var steps: int = await _phases(host, guest, polls, 2)
		check(steps >= 1 and host._digest() == guest._digest(), "%s duel plays on in sync after that (%d phases)" % [tag, steps])
	# Something the guest did that never arrived: the host's state counts.
	var guard := 0
	while host.duel.phase != ELDuel.Phase.FINISHED and host.duel.active_side() == 0 and guard < 6:
		guard += 1
		host.duel.end_phase()
		var target := host._sequence
		await _wait(func(): return guest._sequence == target and guest._pending.is_empty(), polls, 5.0)
	if host.duel.active_side() == 1 and _local_relay != null:
		_local_relay.cut(_room, false, true)
		guest.duel.end_phase()
		await _wait(func(): return false, polls, 0.3)
		(guest._peer as ELRelayPeer)._answers = true
		(guest._peer as ELRelayPeer)._heard_at = Time.get_ticks_msec() - ELRelayPeer.SILENCE_MSEC
		await _wait(func(): return guest.returning(), polls, 10.0)
		var back: bool = await _wait(mended, polls, 20.0)
		check(back and host._digest() == guest._digest(), "%s duel takes the host's state when an action was lost" % tag)
		var steps: int = await _phases(host, guest, polls, 2)
		check(steps >= 1 and host._digest() == guest._digest(), "%s duel plays on after a lost action (%d phases)" % [tag, steps])
	check(log.is_empty(), "%s duel nobody was thrown out by a broken line %s" % [tag, log])

## A player is already ready for round two. The other player confirms a
## changed deck while the guest is still showing the end of round one and
## a fresh copy of the match is on its way from the host (#511).
func _return_between_rounds(profile: ELProfile, first: int, lost_choice := false, received_first_move := false) -> void:
	var tag := "between rounds, %s ready first" % ("host" if first == 0 else "guest")
	if lost_choice: tag += ", guest choice lost"
	if received_first_move: tag += ", host got the first move"
	var host := ELNetworkDuel.new()
	var guest := ELNetworkDuel.new()
	host.relay_room = _room
	guest.relay_room = _room
	var closed := []
	var starts := [0, 0]
	host.closed.connect(func(reason: String): closed.append(reason))
	guest.closed.connect(func(reason: String): closed.append(reason))
	host.started.connect(func(_battle: ELDuel): starts[0] += 1)
	guest.started.connect(func(_battle: ELDuel): starts[1] += 1)
	var polls: Array[Callable] = [host.poll.bind(true), guest.poll.bind(true)]
	var port := ELNetworkDuel.PORT
	host.host(profile, port, "", ELDuelMatch.arenas(profile)[0], 1, 3, false, 0, 0, ELSealed.SAME)
	await _hosted(host)
	guest.join(profile, "127.0.0.1", port)
	await _wait(func(): return host.building_sealed() and guest.building_sealed(), polls)
	host.confirm_sealed()
	guest.confirm_sealed()
	if not await _wait(func(): return host.live and guest.live, polls):
		check(false, "%s: could not start %s" % [tag, closed])
		guest.close()
		host.close()
		return
	await _lose_round(host, guest, polls, first)
	host.begin_round_selection()
	guest.begin_round_selection()
	var ready := host if first == 0 else guest
	var waiting := guest if first == 0 else host
	check(ready.continue_round() and ready.waiting_for_round(), "%s: first player confirms" % tag)
	if first == 1: check(await _wait(func(): return host._remote_ready, polls, 5.0), "%s: host has the guest choice" % tag)
	for race in waiting.sealed_deck.races():
		if race != waiting.sealed_deck.faction and waiting.sealed_deck.set_race(race): break
	var chosen := waiting.sealed_deck.choice()
	if lost_choice:
		# Neither player knows the line is broken when the guest confirms.
		await _wait(func(): return guest._remote_ready, polls, 0.2)
		_local_relay.cut(_room, false, true)
		guest.continue_round()
		await _wait(func(): return guest._round_index == 1, polls, 0.2)
		check(guest.waiting_for_round() and not host._remote_ready, "%s: the guest waits for confirmation" % tag)
		_cut(guest, false, true)
	else: _cut(guest, false, false)
	var slow: Array[Callable] = [host.poll.bind(true), guest.poll.bind(false)]
	check(await _wait(func(): return guest.returning() and not host._resume_digest.is_empty() and not guest._resuming, slow, 10.0), "%s: guest reconnects during the result" % tag)
	if waiting == host:
		# The host's deck clock runs out just after sending the old round.
		host._deck_deadline = Time.get_ticks_msec() - 1
		check(await _wait(func(): return guest._pending.any(func(command: Array): return command[0] == "next"), slow, 5.0), "%s: next round follows the snapshot" % tag)
	elif not lost_choice:
		check(guest.continue_round(), "%s: guest confirms during the return" % tag)
	var together := func() -> bool:
		return host._round_index == 1 and guest._round_index == 1 and host._rejoin_deadline == 0 and not guest.returning()
	var resumed := await _wait(together, polls, 8.0)
	check(resumed and starts == [2, 2] and closed.is_empty() and host._digest() == guest._digest(), "%s: both start round two once and agree (%s, %s)" % [tag, starts, closed])
	if resumed:
		check(ELSealed.choice_of(ready.match_state.presets[waiting.local_side]) == chosen, "%s: the changed deck survives" % tag)
		check(await _phases(host, guest, polls, 2) == 2 and host._digest() == guest._digest(), "%s: play continues" % tag)
		if host.live and guest.live:
			var lost_result := _local_relay != null and not lost_choice
			if lost_result: await _lose_result(host, guest, polls, ready, tag, received_first_move)
			else:
				# A version 13 game without receipts can still play. It may
				# disappear without acknowledging the result or saying goodbye.
				if lost_choice: waiting._receive(["chat", "", [ELNetworkDuel.EMOTES]])
				await _lose_round(host, guest, polls, first)
				if lost_choice:
					_local_relay.cut(_room, false, true)
					ready.leave()
					check(ready.live and ready._finish_deadline > 0, "%s: an older peer needs no new packets" % tag)
					ready._finish_deadline = Time.get_ticks_msec() - 1
					check(await _wait(func(): return not ready.live, [], 1.0), "%s: an absent peer cannot keep the room alive" % tag)
				else:
					check(await _wait(func(): return ready._result_packet.is_empty(), polls, 3.0), "%s: receipt for the deciding move" % tag)
			for player: ELNetworkDuel in [host, guest]:
				# A guest that needed a replacement battle has no complete replay.
				if lost_result and first == 0 and player == guest:
					check(player.recording == null, "%s: the missing action isn't saved as a replay" % tag)
					continue
				var saved := player.recording
				var complete := saved != null and saved.rounds.size() == 2 and saved.complete()
				check(complete, "%s: side %d recorded both rounds once" % [tag, player.local_side])
				if complete: _replays(profile, saved, "return_%d_%d" % [first, player.local_side])
	guest.close()
	host.close()

## OK on a final result can come before the heartbeat reveals the lost
## command. From that point the view no longer polls the side that left.
func _lose_result(host: ELNetworkDuel, guest: ELNetworkDuel, polls: Array[Callable], actor: ELNetworkDuel, tag: String, received_first_move: bool) -> void:
	# A silent guest connection can lose more than just the last move.
	var extra := {}
	for i in 24:
		if host.duel.active_side() == actor.local_side:
			if actor == host: break
			for move: Dictionary in ELPuzzleProof.legal_moves(actor.duel):
				if move.kind not in ["cast", "ability"]: continue
				var trial := actor.duel.search_copy()
				if ELCombatSearch.apply(trial, move) and trial.phase != ELDuel.Phase.FINISHED and trial.active_side() == actor.local_side:
					extra = move
					break
			if not extra.is_empty(): break
		await _phases(host, guest, polls, 1)
	if not received_first_move: _local_relay.cut(_room, false, true)
	if actor == guest:
		check(not extra.is_empty() and ELCombatSearch.apply(actor.duel, extra), "%s: guest plays before the deciding move" % tag)
		if received_first_move:
			check(await _wait(func(): return host._sequence == guest._sequence, polls, 3.0), "%s: first move arrived" % tag)
			_local_relay.cut(_room, false, true)
	check(actor.surrender(), "%s: deciding move allowed" % tag)
	await _wait(func(): return false, polls, 0.1)
	var other := guest if actor == host else host
	var missing := 2 if actor == guest and not received_first_move else 1
	check(actor.match_state.finished() and actor._sequence == other._sequence + missing, "%s: missing moves before OK = %d" % [tag, missing])
	if actor == guest:
		var snapshot := {"sequence": host._sequence, "round_index": host._round_index, "digest": host._digest()}
		check(guest._lost_result_start(snapshot) == guest._guest_moves.size() - missing, "%s: only missing commands can be replayed" % tag)
		snapshot.digest = "0".repeat(64)
		check(guest._lost_result_start(snapshot) == -1, "%s: divergent host state forbids replay" % tag)
		snapshot.digest = host._digest()
		snapshot.round_index -= 1
		check(guest._lost_result_start(snapshot) == -1, "%s: no replay into an earlier round" % tag)
		snapshot.round_index = host._round_index
		snapshot.sequence = guest._sequence + 1
		check(guest._lost_result_start(snapshot) == -1, "%s: no replay past an advanced host" % tag)
	var watching: Array[Callable] = [other.poll.bind(true)]
	var verdict := actor._digest()
	var notices := []
	actor.connection_notice.connect(func(line: String): notices.append(line))
	actor._receive([ELNetworkDuel.RESULT_ACK, [], verdict])
	actor._receive([ELNetworkDuel.RESULT_ACK, actor._sequence, null])
	actor._receive([ELNetworkDuel.RESULT_ACK, actor._sequence - 1, verdict])
	actor._receive([ELNetworkDuel.RESULT_ACK, actor._sequence, "0".repeat(64)])
	check(not actor._result_packet.is_empty(), "%s: a receipt must match both move and outcome" % tag)
	actor.leave()
	check(actor.live and actor._finish_deadline > 0, "%s: OK keeps the missing move available" % tag)
	if not actor.live: return
	_cut(guest, false, true)
	var delivered := func() -> bool: return other.live and other.match_state.finished()
	check(await _wait(delivered, watching, 8.0) and other._digest() == verdict, "%s: the same verdict reaches the other player after OK" % tag)
	check(await _wait(func(): return not actor.live, watching, 3.0) and notices.is_empty(), "%s: confirmation closes the old room quietly" % tag)

## The host owns the turn clock: a guest that never ends its timed-out
## phase (here it keeps no clock at all) has it ended by the host.
func _clock_authority(host: ELNetworkDuel, guest: ELNetworkDuel, polls: Array[Callable], tag: String) -> void:
	var guard := 0
	while host.duel != null and host.duel.phase != ELDuel.Phase.FINISHED and host.duel.active_side() == 0 and guard < 6:
		guard += 1
		host.duel.end_phase()
		var target := host._sequence
		await _wait(func(): return guest._sequence == target and guest._pending.is_empty(), polls, 5.0)
	if host.duel == null or host.duel.phase == ELDuel.Phase.FINISHED or host.duel.active_side() != 1:
		check(false, "%s duel reaches a guest phase for the clock check" % tag)
		return
	var before := Vector2i(host.duel.turn_serial, host.duel.phase)
	host._turn_seconds = 10
	host.poll(true)
	host._clock_deadline = Time.get_ticks_msec() - 4000
	var moved := func() -> bool: return Vector2i(guest.duel.turn_serial, guest.duel.phase) != before and guest._sequence == host._sequence and guest._pending.is_empty()
	var ok: bool = await _wait(moved, polls, 5.0)
	host._turn_seconds = 0
	check(ok and host._digest() == guest._digest(), "%s duel host ends a guest's expired phase (%s -> %s)" % [tag, before, Vector2i(guest.duel.turn_serial, guest.duel.phase)])
	# The guest's own end of the phase crosses the host's forced end.
	guard = 0
	while host.duel.phase != ELDuel.Phase.FINISHED and host.duel.active_side() == 0 and guard < 6:
		guard += 1
		host.duel.end_phase()
		var target := host._sequence
		await _wait(func(): return guest._sequence == target and guest._pending.is_empty(), polls, 5.0)
	if host.duel.phase == ELDuel.Phase.FINISHED or host.duel.active_side() != 1: return
	before = Vector2i(host.duel.turn_serial, host.duel.phase)
	guest.duel.end_phase()
	host._force_phase_end()
	var settled := func() -> bool: return guest._sequence == host._sequence and guest._pending.is_empty() and host._pending.is_empty()
	await _wait(settled, polls, 3.0)
	await _wait(func(): return false, polls, 0.3)
	check(host.live and guest.live and host._digest() == guest._digest() and guest._sequence == host._sequence, "%s duel a guest's own phase end crossing the host's forced end stays in sync" % tag)

## Ends phases from whichever side is active; returns how many reached both sides.
func _phases(host: ELNetworkDuel, guest: ELNetworkDuel, polls: Array[Callable], count: int) -> int:
	var steps := 0
	for i in count:
		if host.duel == null or guest.duel == null or host.duel.phase == ELDuel.Phase.FINISHED: break
		var actor := host if host.duel.active_side() == 0 else guest
		var other := guest if actor == host else host
		actor.duel.end_phase()
		var target := actor._sequence
		await _wait(func(): return other._sequence == target and other._pending.is_empty(), polls, 5.0)
		if other._sequence != target: break
		steps += 1
	return steps

func _duel_rejoin(profile: ELProfile, port: int, tag: String, host: ELNetworkDuel, guest: ELNetworkDuel, log: Array) -> void:
	var notices := []
	host.connection_notice.connect(func(t): notices.append(t))
	# Drop the guest's connection without a goodbye.
	guest._remote = 0
	guest.close()
	await _wait(func(): return host._rejoin_deadline > 0, [func(): host.poll(true)], 10.0)
	check(host._rejoin_deadline > 0 and host.live, "%s duel host waits for a dropped guest" % tag)
	# The host keeps playing its own turn meanwhile.
	if host.duel.active_side() == 0: host.duel.end_phase()
	# The clock of the guest's phase (Etherlords II duels have one) stands
	# still while the guest is away: here
	# 1.5 s are left when it drops, and it stays away for 5 s.
	var held := host.duel.phase != ELDuel.Phase.FINISHED and host.duel.active_side() == 1 and ELNetworkDuel.valid_time_limit(profile, 10)
	if held:
		host._turn_seconds = 10
		host.poll(true)
		host._clock_deadline = Time.get_ticks_msec() + 1500
		await _wait(func(): return false, [func(): host.poll(true)], 5.0)
		var left := host._clock_deadline - Time.get_ticks_msec()
		check(left > 1000, "%s duel a guest's phase clock stands still while it is away (%d ms left)" % [tag, left])
	elif ELNetworkDuel.valid_time_limit(profile, 10): check(false, "%s duel reaches a guest phase for the away clock check" % tag)
	# Somebody else is turned away and the host keeps waiting.
	var own_token := ELNetworkDuel.player_token()
	ELNetworkDuel._token = "0".repeat(32)
	var stranger := ELNetworkDuel.new()
	stranger.relay_room = _room
	stranger.join(profile, "127.0.0.1", port)
	var stranger_closed := [""]
	stranger.closed.connect(func(r): stranger_closed[0] = r)
	await _wait(func(): return not stranger_closed[0].is_empty(), [func(): host.poll(true), func(): stranger.poll(true)], 10.0)
	check(stranger_closed[0] == "This duel is waiting for its own player to return." and host._rejoin_deadline > 0 and host.live, "%s duel stranger cannot take the seat (%s)" % [tag, stranger_closed[0]])
	stranger.close()
	ELNetworkDuel._token = own_token
	var back := ELNetworkDuel.new()
	back.relay_room = _room
	back.closed.connect(func(r): log.append("rejoined guest closed: " + r))
	back.join(profile, "127.0.0.1", port)
	var polls: Array[Callable] = [func(): host.poll(true), func(): back.poll(true)]
	check(await _wait(func(): return back.live and host._rejoin_deadline == 0, polls, 20.0), "%s duel guest rejoins" % tag)
	if back.live and held:
		var phase := Vector2i(host.duel.turn_serial, host.duel.phase)
		var remaining := back.clock_remaining()
		await _wait(func(): return false, polls, 0.3)
		check(remaining >= 1 and remaining <= 2 and Vector2i(host.duel.turn_serial, host.duel.phase) == phase and host.duel.active_side() == 1,
			"%s duel the returning guest gets the time it had left (%d s) and keeps its phase" % [tag, remaining])
		host._turn_seconds = 0
		back._turn_seconds = 0
	if back.live:
		check(back._digest() == host._digest() and back._sequence == host._sequence, "%s duel rejoined state identical" % tag)
		var steps: int = await _phases(host, back, polls, 4)
		check(steps >= 2 and back._digest() == host._digest(), "%s duel play continues in sync after rejoin (%d phases)" % [tag, steps])
	check(notices.size() == 2, "%s duel host told of drop and return (%s)" % [tag, notices])
	check(log.is_empty(), "%s duel no failures around rejoin %s" % [tag, log])
	# A player who leaves on purpose says so; the host does not wait for a return.
	if back._peer is ELRelayPeer:
		# The local stand-in cannot read a closed connection any more, as the
		# real server does: let it have the goodbye before the end.
		back._send(["leave"])
		back._flush()
		back._remote = 0
		await _wait(func(): return false, [], 0.2)
	back.close()
	await _wait(func(): return not log.is_empty(), [func(): host.poll(true)], 5.0)
	check(log == ["host closed: The other player left the duel."], "%s duel host told at once that the player left %s" % [tag, log])

# --- Sealed duels (EL2) ----------------------------------------------------
## The deal and the deck rules, over many seeds.
func _table_rules(profile: ELProfile) -> void:
	print("== Round table rules (EL2) ==")
	var draft := ELTableDraft.new()
	check(not draft.begin(profile, 6, 1) and draft.begin(profile, 4, 1), "a table seats four or eight")
	var spells := profile.table("CombatSpells")
	var counts := {}
	for entry in draft.pack(0):
		var kind := "skill" if ELTableDraft.is_skill(entry) else String(spells[entry].Rarity)
		counts[kind] = int(counts.get(kind, 0)) + 1
	check(counts == {"Cantrip": 10, "Common": 21, "Rare": 21, "Unique": 20, "skill": 5}, "a pack has 72 cards and 5 skills")
	var second := draft.pack(1)
	check(draft.choose(0, 3) and draft.choose(0, 4) and not draft.ready() and not draft.choose(0, 77), "a choice can be changed until all have chosen")
	var wanted := draft.pack(0)[4]
	draft.advance()
	check(draft.picks[0] == [wanted] and draft.pack(0).size() == 76 and draft.pack(0).all(func(entry: String) -> bool: return entry in second), "packs move on by a seat")
	while not draft.finished(): draft.advance()
	check(draft.picks.all(func(taken: Array) -> bool: return taken.size() == 77), "all packs are drafted to the end")
	check(range(4).all(func(seat: int) -> bool: return not ELSealed.colours(profile, ELTableDraft.pool(draft.picks[seat])).is_empty()), "computer players draft a deck")
	check(ELTableDraft.seconds(0) == 20 and ELTableDraft.seconds(76) == 8, "the time to choose shrinks from 20 to 8 seconds")
	check(ELTableDraft.skills(["#HEAL0", "#HEAL2", "#PRVD0", "#MSTR1", "#REGN1", "#SUPR1", "#CONC0", "#CNLG2"]) == {"PRVD": 0, "CNLG": 2, "HEAL": 2, "MSTR": 1, "REGN": 1}, "a hero has the five best skills drafted")
	var bracket := ELTableDraft.new_bracket([2, 0, 3, 1])
	ELTableDraft.settle(bracket, 0, 0, 0)
	ELTableDraft.settle(bracket, 0, 1, -1)
	check(bracket == [[[2, 0, 0], [3, 1, -1]], [[0, -1, null]]] and ELTableDraft.pairing_of(bracket, 0) == [1, 0] and ELTableDraft.pairing_of(bracket, 2).is_empty(), "the knockout seats its winners")
	check(ELTableDraft.checked_bracket(JSON.parse_string(JSON.stringify(bracket)), 4) == bracket and ELTableDraft.checked_bracket([[[0, 9, null]]], 2).is_empty(), "a bracket is checked when it arrives")

## Drives a table to the end of its draft with quick choices.
func _draft_through(tables: Array, polls: Array[Callable]) -> bool:
	return await _wait(func() -> bool:
		for one: ELRoundTable in tables:
			if one.stage == ELRoundTable.Stage.DRAFT and one.choice < 0: one.pick(one.step % one.pack.size())
		return tables.all(func(one: ELRoundTable) -> bool: return one.stage >= ELRoundTable.Stage.DUELS), polls, 60.0)

## Plays the match two tables' players have against each other; side 0 loses
## every round. Returns whether it went through.
func _table_match(profile: ELProfile, one: ELRoundTable, two: ELRoundTable, polls: Array[Callable]) -> bool:
	var first := one if one.pair.role == "host" else two
	var second := two if first == one else one
	var duels: Array[ELNetworkDuel] = []
	for who: ELRoundTable in [first, second]:
		var duel := ELNetworkDuel.new()
		duel.relay_room = who.pair.room
		duel.table = who.duel_table(300, null)
		duel.closed.connect(func(reason: String): print("  closed: ", reason))
		duels.append(duel)
	if duels[0].host(profile, ELNetworkDuel.PORT, "", ELDuelMatch.arenas(profile)[0], 1, 1, false, 0, 0, ELSealed.TABLE) != OK: return false
	await _hosted(duels[0])
	duels[1].join(profile, "", ELNetworkDuel.PORT)
	var all: Array[Callable] = polls.duplicate()
	for duel in duels: all.append(func(): duel.poll(true))
	if not await _wait(func(): return duels[0].building_sealed() and duels[1].building_sealed(), all, 6.0):
		return false
	check(duels[0].sealed_deck.pool == first.pools[first.seat] and duels[1].sealed_deck.pool == second.pools[second.seat] and duels[1].sealed_deck.skills == second.skills[second.seat], "both build from what they drafted")
	for duel in duels: duel.confirm_sealed()
	if not await _wait(func(): return duels[0].live and duels[1].live, all): return false
	check(duels[0]._digest() == duels[1]._digest() and duels[0]._turn_seconds == 40 and duels[1]._turn_seconds == 40, "the duel starts in sync with 40-second turns")
	var remarks := []
	for duel in duels: duel.emote_received.connect(func(side: int, id: String): remarks.append([side, id]))
	await _wait(func(): return duels[0].can_emote() and duels[1].can_emote(), all, 2.0)
	check(duels[0].send_emote("greetings") and duels[1].send_emote("thanks"), "its players greet each other")
	await _wait(func(): return remarks.size() == 2, all, 3.0)
	check(remarks.has([0, "greetings"]) and remarks.has([1, "thanks"]), "and see it (%s)" % str(remarks))
	for i in 2:
		await _lose_round(duels[0], duels[1], all, 0)
		if i == 0:
			for duel in duels: duel.continue_round()
			await _wait(func(): return duels[0]._round_index == 1 and duels[1]._round_index == 1, all)
	var done := duels.all(func(duel: ELNetworkDuel) -> bool: return duel.match_state != null and duel.match_state.finished())
	first.report(duels[0].match_state.result(0))
	second.report(duels[1].match_state.result(1))
	for duel in duels: duel.close()
	return done

func _table(profile: ELProfile) -> void:
	print("== Round table (EL2) ==")
	var host := ELRoundTable.new()
	var guest := ELRoundTable.new()
	var log := []
	host.closed.connect(func(r): log.append("host closed: " + r))
	guest.closed.connect(func(r): log.append("guest closed: " + r))
	check(host.host(profile, "Demiurge") == OK, "a table opens")
	await _hosted(host)
	check(ELRoundTable.code_of("t-" + host.room.to_lower()) == host.room and ELRoundTable.code_of(host.room).is_empty(), "a table's code is told from a duel's")
	# Both players of this process have one token; the guest needs its own.
	check(guest.join(profile, host.room, "Demiurge") == OK, "a guest joins")
	guest._token = "0123456789abcdef0123456789abcdef"
	var polls: Array[Callable] = [host.poll, guest.poll]
	check(await _wait(func(): return host.seats.size() == 2 and guest.seats.size() == 2, polls), "both see each other")
	check(guest.seat == 1 and guest.seat_name(1) == "Demiurge 2", "the same name gets a number")
	guest.rename("Vital")
	host.set_size(4)
	check(await _wait(func(): return host.seat_name(1) == "Vital" and guest.size == 4, polls), "names and seats can be changed before the start")
	check(host.start(), "the draft starts")
	check(await _wait(func(): return guest.stage == ELRoundTable.Stage.DRAFT, polls), "the guest gets a pack")
	check(guest.pack == host._draft.pack(1) and guest.pack != host.pack and guest.seats.size() == 4 and not guest.human(3), "it is its own, and computers have the other seats")
	host.pick(0)
	check(await _wait(func(): return guest.decided == [true, false, true, true], polls), "everybody sees who has chosen")
	guest.pick(5)
	var wanted := guest.pack[5]
	check(await _wait(func(): return guest.step == 1, polls) and guest.taken == [wanted] and guest.pack.size() == 76, "the packs move on when all have chosen")
	# A guest drops and comes back to the pack in hand.
	guest._peer.close()
	check(await _wait(func(): return host.seats[1].peer == 0, polls), "the host sees a guest drop")
	host.pick(0)
	await _wait(func(): return host.step == 2, polls)
	check(host._draft.picks[1].size() == 2, "the table chooses for an absent player")
	guest._retry_at = 0
	check(await _wait(func(): return guest.step == 2 and guest.taken.size() == 2 and guest._peer != null, polls), "the guest returns to the draft")
	check(await _draft_through([host, guest], polls), "the draft runs to its end")
	check(await _wait(func(): return not host.bracket.is_empty() and guest.bracket == host.bracket, polls), "both see the knockout")
	check(host.pools == guest.pools and host.skills == guest.skills and host.pools.size() == 4, "everybody knows all pools")
	var met := false
	for turn in 4:
		await _wait(func(): return host.stage == ELRoundTable.Stage.OVER or not host.pair.is_empty() or not guest.pair.is_empty(), polls)
		if host.stage == ELRoundTable.Stage.OVER: break
		if not host.pair.is_empty() and host.pair.role != "computer":
			await _wait(func(): return not guest.pair.is_empty(), polls)
			check(host.pair.room == guest.pair.room and host.pair.other == 1 and guest.pair.other == 0 and host.pair.role != guest.pair.role, "the two are sent to one room")
			check(await _table_match(profile, host, guest, polls), "their match is played")
			met = true
		else:
			for one: ELRoundTable in [host, guest]:
				if not one.pair.is_empty() and one.pair.role == "computer": one.report(1)
		await _wait(func(): return false, polls, 0.3)
	check(met, "the two people met in the knockout")
	check(await _wait(func(): return guest.stage == ELRoundTable.Stage.OVER and host.stage == ELRoundTable.Stage.OVER, polls) and ELTableDraft.champion(host.bracket) in [0, 1], "the table has a winner")
	check(log.is_empty(), "the table ran without failures %s" % [log])
	host.close()
	guest.close()

func _table_leaves(profile: ELProfile) -> void:
	print("== Round table: leaving (EL2) ==")
	var host := ELRoundTable.new()
	var guest := ELRoundTable.new()
	var reasons := []
	guest.closed.connect(func(r): reasons.append(r))
	host.host(profile, "Host")
	await _hosted(host)
	host.set_size(4)
	guest.join(profile, host.room, "Guest")
	var polls: Array[Callable] = [host.poll, guest.poll]
	await _wait(func(): return host._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and guest._closed, polls, 5.0)
	check(reasons == ["This player has already joined the tournament."], "one player cannot sit down twice")
	guest = ELRoundTable.new()
	guest.join(profile, host.room, "Guest")
	guest._token = "0123456789abcdef0123456789abcdef"
	polls = [host.poll, guest.poll]
	await _wait(func(): return host.seats.size() == 2, polls)
	host.start()
	check(await _draft_through([host, guest], polls), "a second table drafts")
	await _wait(func(): return not guest.bracket.is_empty(), polls)
	# The stand-in relay loses a goodbye that arrives together with the end of
	# the connection; the real one delivers it.
	if _local_relay != null:
		guest._send(1, ["leave"])
		await _wait(func(): return ELTableDraft.pairing_of(host.bracket, 1).is_empty(), polls, 5.0)
	guest.close()
	host.report(-1, "9:9")
	check(await _wait(func(): return ELTableDraft.pairing_of(host.bracket, 1).is_empty(), [host.poll], 5.0), "who leaves the knockout is out")
	for turn in 3:
		if not host.pair.is_empty(): host.report(1)
		await _wait(func(): return host.stage == ELRoundTable.Stage.OVER, [host.poll], 1.0)
	check(ELTableDraft.champion(host.bracket) == 0, "the table goes on without them")
	host.close()

func _account(name: String) -> ELLadder:
	var ladder := ELLadder.new(Crypto.new().generate_random_bytes(32).hex_encode())
	ladder.connect_up()
	await _wait(func(): return ladder.state == ELLadder.State.NEW, [ladder.poll])
	ladder.register(name + str(randi() % 1000000))
	await _wait(func(): return ladder.state == ELLadder.State.IDLE, [ladder.poll])
	return ladder

func _rated(profile: ELProfile, mode: String) -> void:
	print("== Rated duel (%s) ==" % profile.id.to_upper())
	var kind: String = ELLadder.MODES[mode]
	var one: ELLadder = await _account("One")
	var two: ELLadder = await _account("Two")
	check(one.account.ratings.duel.rating == 100 and two.account.level == 1, "two accounts are made")
	var polls: Array[Callable] = [one.poll, two.poll]
	var ready := {}
	one.match_ready.connect(func(info): ready[one] = info, CONNECT_ONE_SHOT)
	two.match_ready.connect(func(info): ready[two] = info, CONNECT_ONE_SHOT)
	for ladder: ELLadder in [one, two]: ladder.find_opponent(mode, ELLadder.rules_of(profile))
	check(await _wait(func(): return one.state == ELLadder.State.FOUND and two.state == ELLadder.State.FOUND, polls), "they find each other")
	check(one.offer.name == two.account.name, "each sees who it is")
	for ladder: ELLadder in [one, two]: ladder.answer(true)
	check(await _wait(func(): return ready.size() == 2, polls) and ready[one].room == ready[two].room and ready[one].role != ready[two].role, "and are sent to one room")
	one.report(ready[one]["match"], 1)
	# The line is down when the game ends: the report is sent later.
	two._socket.close(-1)
	await _wait(func(): return two.state == ELLadder.State.OFFLINE, polls)
	# This one's report is swallowed first, as if sent on a dead line.
	two._unconfirmed[int(ready[two]["match"])] = -1
	check(await _wait(func(): return one.account.ratings[kind].rating == 125, polls), "the winner's rating rises")
	check(await _wait(func(): return two.state == ELLadder.State.IDLE and two.account.ratings[kind].losses == 1.0, polls), "the loser's is counted after a reconnection")
	# A result lost on a dead line is sent again by the next connection.
	check(one._unconfirmed.is_empty(), "a counted result is not sent again")
	var ranking := []
	one.ranking_received.connect(func(_kind, rows): ranking.assign(rows))
	one.ask_ranking(kind, one.account.name)
	check(await _wait(func(): return ranking.size() == 1, polls) and ranking[0][1] == one.account.name, "a player is found in the ranking")
	for ladder: ELLadder in [one, two]:
		ladder.forget()
		check(await _wait(func(): return ladder.state == ELLadder.State.NEW, polls), "the account is deleted")
		ladder.close()

func _rated_table(profile: ELProfile) -> void:
	print("== Rated round table (EL2) ==")
	var ladders: Array[ELLadder] = []
	for i in 4: ladders.append(await _account("Seat%d" % i))
	var polls: Array[Callable] = []
	for ladder in ladders: polls.append(ladder.poll)
	var tables := {}
	for ladder in ladders:
		ladder.table_ready.connect(func(info: Dictionary):
			var table := ELRoundTable.new()
			tables[ladder] = table
			table.sit(profile, info.room, int(info.seat), info.names)
			table._token = "%032x" % (int(info.seat) + 1)
			polls.append(table.poll))
		ladder.table_moved.connect(func(info: Dictionary): tables[ladder].follow(info.bracket, info.pair))
		ladder.find_opponent("table", ELLadder.rules_of(profile))
	check(await _wait(func(): return tables.size() == 4, polls, 45.0), "four players get a table after half a minute")
	if tables.size() < 4: return
	var sat: Array = tables.values()
	# A guest that came before the host's room was open tries again.
	check(await _wait(func(): return sat.all(func(table: ELRoundTable) -> bool: return table.stage == ELRoundTable.Stage.DRAFT), polls, 45.0), "all four sit down and draft")
	check(await _draft_through(sat, polls), "the rated draft runs to its end")
	for turn in 2:
		await _wait(func(): return sat.filter(func(table: ELRoundTable) -> bool: return not table.pair.is_empty()).size() == (4 if turn == 0 else 2), polls)
		for ladder: ELLadder in tables:
			var table: ELRoundTable = tables[ladder]
			if table.pair.is_empty(): continue
			ladder.report(table.pair["match"], 1 if table.seat < int(table.pair.other) else -1)
			table.report(0)
	check(await _wait(func(): return sat.all(func(table: ELRoundTable) -> bool: return table.stage == ELRoundTable.Stage.OVER), polls), "the server's knockout ends")
	check(sat.all(func(table: ELRoundTable) -> bool: return ELTableDraft.champion(table.bracket) == 0), "all four see the same winner")
	check(ladders.map(func(ladder: ELLadder) -> int: return int(ladder.account.ratings.table.rating)).max() == 175, "the winner takes three shares of the pot")
	for table: ELRoundTable in sat: table.close()
	for ladder in ladders:
		ladder.forget()
		await _wait(func(): return ladder.state == ELLadder.State.NEW, polls)
		ladder.close()

func _sealed_rules(profile: ELProfile) -> void:
	print("== Sealed rules (EL2) ==")
	var spells := profile.table("CombatSpells")
	var expected := {"Cantrip": 10, "Common": 21, "Rare": 21, "Unique": 20}
	var bad := {"size": 0, "rarity": 0, "same": 0, "separate": 0, "skills": 0, "deck": 0, "race": 0}
	var races := {}
	var ranks := {}
	for seed in 60:
		var one := ELSealed.pools(profile, seed * 7919 + 1, ELSealed.SAME)
		var two := ELSealed.pools(profile, seed * 7919 + 1, ELSealed.SEPARATE)
		if one.size() != 2 or two.size() != 2:
			bad.size += 1
			continue
		if one[0] != one[1]: bad.same += 1
		if two[0] == two[1]: bad.separate += 1
		var skills := ELSealed.skills(profile, seed * 7919 + 1)
		if skills.size() != 5 or not skills.has("PRVD") or skills.has("ARTF"): bad.skills += 1
		ranks[skills.get("PRVD")] = true
		for pool: Dictionary in [one[0], two[0], two[1]]:
			var counts := {}
			for code: String in pool: counts[spells[code].Rarity] = int(counts.get(spells[code].Rarity, 0)) + int(pool[code])
			if counts != expected: bad.rarity += 1
			var open := ELSealed.colours(profile, pool)
			if open.size() != 4: bad.race += 1
			for colour in open:
				races[colour] = true
				var hero := ELSealed.preset(profile, pool, skills, {"faction": colour, "specialization": "NONE", "cards": ELSealed.suggest(profile, pool, colour)})
				if hero.is_empty() or hero.level != 10 or ELDuelPresets.health(profile, hero) != [37, 41, 44, 48][int(skills.get("HEAL", -1)) + 1]: bad.deck += 1
	check(bad.values().all(func(n: int) -> bool: return n == 0), "sealed deals follow the rules %s" % bad)
	check(races.size() == 4 and ranks.size() == 3, "sealed deals reach every race and every rank of Resources")
	var pool: Dictionary = ELSealed.pools(profile, 5, ELSealed.SAME)[0]
	var skills := ELSealed.skills(profile, 5)
	var colour := ELSealed.suggested_colour(profile, pool)
	var good := {"faction": colour, "specialization": ELArenaRules.specializations(profile, colour)[0], "cards": Array(ELSealed.suggest(profile, pool, colour))}
	var refused := func(change: Dictionary) -> bool: return ELSealed.preset(profile, pool, skills, good.merged(change, true)).is_empty()
	check(not refused.call({}), "sealed accepts a legal hero")
	var with := func(code: String) -> Array: return [code] + good.cards.slice(1)
	var foreign := ""
	var absent := ""
	for code: String in ELArenaRules.pool(profile, colour, ELArenaRules.FACTION_RULES):
		if not pool.has(code): absent = code
	for code: String in pool:
		if spells[code].Color not in [colour, "White"]: foreign = code
	var single: Array = pool.keys().filter(func(code: String) -> bool: return pool[code] == 1 and spells[code].Color == colour)
	check(refused.call({"cards": with.call(absent)}), "sealed refuses a card outside the pool (%s)" % absent)
	check(refused.call({"cards": with.call(foreign)}), "sealed refuses another race's card (%s)" % foreign)
	check(refused.call({"cards": [single[0], single[0]] + good.cards.filter(func(code: String) -> bool: return code != single[0]).slice(0, 14)}), "sealed refuses more copies than were dealt")
	var five := pool.duplicate()
	five[single[0]] = 9
	var many: Array = good.cards.filter(func(code: String) -> bool: return code != single[0])
	var stack := func(count: int) -> Dictionary:
		var cards: Array = []
		for i in count: cards.append(single[0])
		return ELSealed.preset(profile, five, skills, good.merged({"cards": cards + many.slice(0, 16 - count)}, true))
	check(not stack.call(4).is_empty() and stack.call(5).is_empty(), "sealed allows four copies and refuses five")
	check(refused.call({"cards": good.cards.slice(1)}) and refused.call({"specialization": "NOPE"}) and refused.call({"faction": "White"}) and refused.call({"level": 13}), "sealed refuses a short deck, an unknown specialisation or race, and a level of one's own")
	var wrong := "Red" if colour != "Red" else "Blue"
	var other: Array = ELArenaRules.specializations(profile, wrong).filter(func(code: String) -> bool: return not ELArenaRules.specializations(profile, colour).has(code))
	check(refused.call({"specialization": other[0]}), "sealed refuses another race's specialisation (%s)" % other[0])
	var host := ELNetworkDuel.new()
	var first := _profile("el1")
	if first != null: check(host.host(first, 27289, "", ELDuelMatch.arenas(first)[0], 1, 1, false, 0, 0, ELSealed.SAME) != OK, "sealed is not offered in Etherlords")

## A whole match: both build, a race change and a lost connection between
## rounds, and the end after two wins.
func _sealed_duel(profile: ELProfile, port: int, mode: int) -> void:
	var tag := "sealed %d" % mode
	print("== Sealed duel (EL2), %s ==" % ("one pool" if mode == ELSealed.SAME else "separate pools"))
	var host := ELNetworkDuel.new()
	host.relay_room = _room
	var guest := ELNetworkDuel.new()
	guest.relay_room = _room
	var log := []
	host.closed.connect(func(r): log.append("host closed: " + r))
	guest.closed.connect(func(r): log.append("guest closed: " + r))
	var confirmed := [0]
	host.sealed_confirmed.connect(func(): confirmed[0] += 1)
	check(host.host(profile, port, "", ELDuelMatch.arenas(profile)[0], 1, 9, false, 0, 0, mode) == OK, "%s host opens port" % tag)
	await _hosted(host)
	check(guest.join(profile, "127.0.0.1", port) == OK, "%s guest starts connecting" % tag)
	var polls: Array[Callable] = [func(): host.poll(true), func(): guest.poll(true)]
	check(await _wait(func(): return host.building_sealed() and guest.building_sealed(), polls), "%s both players get their cards" % tag)
	if not guest.building_sealed():
		for l in log: print("  ", l)
		return
	check((host.sealed_deck.pool == guest.sealed_deck.pool) == (mode == ELSealed.SAME) and host.sealed_deck.skills == guest.sealed_deck.skills, "%s pools are %s and the skills shared" % [tag, "the same" if mode == ELSealed.SAME else "different"])
	check(guest.sealed_deck.deck_time_remaining() > 290, "%s five minutes to build" % tag)
	var races := guest.sealed_deck.races()
	if races.size() > 1: check(guest.sealed_deck.set_race(races[0] if races[0] != guest.sealed_deck.faction else races[1]), "%s guest changes the race" % tag)
	var spec: String = guest.sealed_deck.specializations()[1]
	check(guest.sealed_deck.set_specialization(spec), "%s guest chooses a specialisation" % tag)
	var reserve: Dictionary = guest.sealed_deck.round_preset().reserve
	var swapped := false
	for code: String in reserve: swapped = swapped or guest.sealed_deck.swap_round_spell(0, code)
	check(swapped or reserve.is_empty(), "%s guest changes a card" % tag)
	var chosen := guest.sealed_deck.choice()
	# The guest is ready first; the host's time runs out.
	check(guest.confirm_sealed() and not guest.confirm_sealed(), "%s guest confirms once" % tag)
	await _wait(func(): return host._guest_choice != null, polls, 5.0)
	check(host.duel == null and host.building_sealed(), "%s host keeps building" % tag)
	host.sealed_deck.deadline = Time.get_ticks_msec() - 1
	check(await _wait(func(): return host.live and guest.live, polls), "%s both sides live after the host's time ran out" % tag)
	if not host.live or not guest.live:
		for l in log: print("  ", l)
		return
	check(confirmed[0] == 1 and host._digest() == guest._digest(), "%s initial states identical" % tag)
	check(ELSealed.choice_of(host.match_state.presets[1]) == chosen and host.duel.heroes[1].spec == spec if host.duel.heroes[1].has("spec") else ELSealed.choice_of(host.match_state.presets[1]) == chosen, "%s host plays against the guest's own hero" % tag)
	check(host.duel.heroes[0].level == 10 and host.duel.heroes[1].level == 10 and host._turn_seconds == 120 and guest._deck_seconds == 120, "%s level 10, two-minute turns and deck changes" % tag)
	check(await _phases(host, guest, polls, 4) >= 3 and host._digest() == guest._digest(), "%s play stays in sync" % tag)
	await _lose_round(host, guest, polls, 1)
	check(host.match_state.wins == [1, 0] and guest.match_state.wins == [1, 0] and not host.match_state.finished(), "%s the first win does not end the match" % tag)
	host.begin_round_selection()
	guest.begin_round_selection()
	check(guest.sealed_deck.deck_time_remaining() > 110, "%s two minutes between rounds" % tag)
	var before := guest.sealed_deck.faction
	for race in races:
		if race != before and guest.sealed_deck.set_race(race): break
	chosen = guest.sealed_deck.choice()
	check(guest.continue_round() and not guest.sealed_deck.set_specialization("nope"), "%s guest ready for the next round" % tag)
	await _wait(func(): return host._remote_ready, polls, 5.0)
	# The guest drops while the host still changes its deck.
	guest._remote = 0
	guest.close()
	await _wait(func(): return host._rejoin_deadline > 0, [func(): host.poll(true)], 10.0)
	var back := ELNetworkDuel.new()
	back.relay_room = _room
	back.closed.connect(func(r): log.append("rejoined guest closed: " + r))
	back.join(profile, "127.0.0.1", port)
	polls = [func(): host.poll(true), func(): back.poll(true)]
	check(await _wait(func(): return back.live and host._rejoin_deadline == 0, polls), "%s guest rejoins between rounds" % tag)
	if back.live:
		check(back.sealed == mode and back.sealed_deck.pool == host._pools[1] and back.sealed_deck.choice() == chosen, "%s returning guest has its pool and choice" % tag)
		check(host.continue_round(), "%s host ready for the next round" % tag)
		check(await _wait(func(): return host._round_index == 1 and back._round_index == 1, polls), "%s second round starts" % tag)
		check(host._digest() == back._digest() and ELSealed.choice_of(host.match_state.presets[1]) == chosen and (races.size() < 2 or host.duel.heroes[1].faction != before), "%s second round is played with the new race (%s, before %s)" % [tag, host.duel.heroes[1].faction, before])
		await _lose_round(host, back, polls, 1)
		check(host.match_state.finished() and back.match_state.finished() and host.match_state.played == 2 and host.match_state.result(0) == 1, "%s two wins end the match" % tag)
		check(host.recording.complete() and host.recording.rounds.size() == 2, "%s the match can be saved as a replay" % tag)
		_replays(profile, host.recording, tag)
	for l in log: print("  ", l)
	check(log.is_empty(), "%s no failures" % tag)
	back.close()
	host.close()

## The saved rounds load again and end as they were played.
func _replays(profile: ELProfile, recording: ELDuelRecording, tag: String) -> void:
	var name := "network_check_%d_%s" % [OS.get_process_id(), tag.replace(" ", "_")]
	recording.save(name)
	for file: String in recording.file_names(name):
		var path := ELDuelRecording.directory(profile.id).path_join(file + ELDuelRecording.EXTENSION)
		var player := ELDuelReplayPlayer.new()
		var ok := player.load_file(profile, path) and player.begin(player.new_battle())
		while ok and not player.done(): ok = player.step()
		check(ok and player.verified == true, "%s replay %s plays to the same end %s" % [tag, file, player.error])
		player.release()
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

## Matches that are not decided by two straight wins. `rounds` has each
## round's winner, -1 for a draw; the last one must end the match.
func _sealed_score(profile: ELProfile, port: int, rounds: Array, outcome: int) -> void:
	var tag := "sealed score %s" % str(rounds)
	var host := ELNetworkDuel.new()
	host.relay_room = _room
	var guest := ELNetworkDuel.new()
	guest.relay_room = _room
	var log := []
	host.closed.connect(func(r): log.append("host closed: " + r))
	guest.closed.connect(func(r): log.append("guest closed: " + r))
	check(host.host(profile, port, "", ELDuelMatch.arenas(profile)[0], 1, 9, false, 0, 0, ELSealed.SAME) == OK, "%s host opens port" % tag)
	await _hosted(host)
	guest.join(profile, "127.0.0.1", port)
	var polls: Array[Callable] = [func(): host.poll(true), func(): guest.poll(true)]
	await _wait(func(): return host.building_sealed() and guest.building_sealed(), polls)
	host.confirm_sealed()
	guest.confirm_sealed()
	for index in rounds.size():
		if not await _wait(func(): return host.live and guest.live and host._round_index == index and guest._round_index == index, polls):
			check(false, "%s round %d starts" % [tag, index + 1])
			break
		if rounds[index] == -1:
			for side: ELNetworkDuel in [host, guest]:
				for hero: Dictionary in side.duel.heroes: hero.health = 0
				side.duel._check_winner()
				side._record_round()
		else: await _lose_round(host, guest, polls, 1 - int(rounds[index]))
		await _wait(func(): return host.match_state.played == index + 1 and guest.match_state.played == index + 1, polls, 5.0)
		var last := index == rounds.size() - 1
		check(host.duel.winner == rounds[index] and host.match_state.finished() == last and guest.match_state.finished() == last, "%s after round %d the match %s" % [tag, index + 1, "is over" if last else "goes on"])
		if last: break
		for side: ELNetworkDuel in [host, guest]:
			side.begin_round_selection()
			side.continue_round()
	check(host.match_state.result(0) == outcome and guest.match_state.result(1) == -outcome and host.match_state.wins == guest.match_state.wins and host.match_state.draws == guest.match_state.draws, "%s both sides see the result: %s, %d drawn" % [tag, host.match_state.wins, host.match_state.draws])
	for l in log: print("  ", l)
	check(log.is_empty(), "%s no failures" % tag)
	guest.close()
	host.close()

## `loser` gives the round up as soon as it is its action.
func _lose_round(host: ELNetworkDuel, guest: ELNetworkDuel, polls: Array[Callable], loser: int) -> void:
	for i in 6:
		if host.duel.active_side() == loser: break
		await _phases(host, guest, polls, 1)
	(guest if loser == 1 else host).surrender()
	await _wait(func(): return host.duel.phase == ELDuel.Phase.FINISHED and guest.duel.phase == ELDuel.Phase.FINISHED, polls, 5.0)

# --- Strategic (EL1) -------------------------------------------------------
func _strategic(profile: ELProfile) -> void:
	print("== Strategic (EL1) ==")
	var maps := ELStrategicLobby.catalogue(profile)
	check(not maps.is_empty(), "EL1 strategic has %d eligible maps" % maps.size())
	if maps.is_empty(): return
	var entry: Dictionary = maps[0]
	print("  map ", entry.id, " seats ", entry.seats)
	var host := ELNetworkStrategy.new()
	host.relay_room = _room
	var guest := ELNetworkStrategy.new()
	guest.relay_room = _room
	var log := []
	host.closed.connect(func(r): log.append("host closed: " + r))
	guest.closed.connect(func(r): log.append("guest closed: " + r))
	var seats: Array[int] = [entry.seats[0].id, entry.seats[1].id]
	check(host.host(profile, entry.id, 27296, seats, 1, 4242) == OK, "strategic host opens port")
	await _hosted(host)
	guest.player_name = "Guest"
	check(guest.join(profile, "127.0.0.1", 27296) == OK, "strategic guest starts connecting")
	var polls: Array[Callable] = [func(): host.poll(), func(): guest.poll()]
	check(await _wait(func(): return guest.in_room() and host.name_of(seats[1]) == "Guest", polls, 30.0), "strategic guest is in the room")
	check(not host.begin(), "strategic host cannot start before the guest agrees")
	guest.agree(true)
	check(await _wait(host.can_begin, polls, 5.0) and host.begin(), "strategic host starts the match")
	check(await _wait(func(): return host.live and guest.live, polls, 30.0), "strategic both sides live")
	if host.live and guest.live:
		check(guest.local_player == seats[1] and host.local_player == seats[0] and guest.players == seats, "strategic seats assigned")
		var got := [null]
		guest.snapshot_received.connect(func(_d, doc): got[0] = doc)
		var own: Dictionary[int, Dictionary] = {seats[1]: {"probe": 1}}
		check(host.publish_snapshot(host.current_day, {"world": {"shared": 2}}, own), "strategic host publishes snapshot")
		await _wait(func(): return got[0] != null, polls, 5.0)
		check(got[0] != null and int(got[0].probe) == 1 and int(got[0].world.world.shared) == 2, "strategic guest receives snapshot")
		var plans := []
		host.plan_received.connect(func(p, _d, plan): plans.append(p))
		check(guest.submit_plan(guest.current_day, [[0, -1, -1, -1]]), "strategic guest submits plan")
		await _wait(func(): return not plans.is_empty(), polls, 5.0)
		check(plans == [seats[1]], "strategic host receives guest plan")
		# Battle frames travel on their own channel.
		var battles := []
		guest.battle_received.connect(func(from, id, payload): battles.append([from, id, payload]))
		check(host.send_battle(3, ["probe", "seven"]), "strategic host sends a battle frame")
		await _wait(func(): return not battles.is_empty(), polls, 5.0)
		check(battles == [[seats[0], 3, ["probe", "seven"]]], "strategic guest receives the battle frame (%s)" % str(battles))
	for l in log: print("  ", l)
	check(log.is_empty(), "strategic no disconnects")
	guest.close(); host.close()

# --- Local relay ------------------------------------------------------------
## A stand-in for the online relay (RelayRoom in worker.js) on 127.0.0.1:
## the same rooms, ids and routing, without the rate limits. The host is
## peer 1; each binary frame's leading u32 is the target when sent and the
## sender when delivered; guests reach only the host, the host one guest or
## all of them with 0. Text frames are welcome/join/leave from the relay
## and refuse/kick from the host.
class LocalRelay:
	var _server := TCPServer.new()
	## Connections: {"ws", "room", "id", "open"}; id 0 until admitted.
	var _sockets: Array[Dictionary] = []
	## Rooms by code: {"max", "refuse", "next"}.
	var _rooms := {}

	func start(port: int) -> Error:
		return _server.listen(port, "127.0.0.1")

	func stop() -> void:
		for s: Dictionary in _sockets: s.ws.close()
		_sockets.clear()
		_server.stop()

	func poll() -> void:
		while _server.is_connection_available():
			var ws := WebSocketPeer.new()
			ws.inbound_buffer_size = ELRelayPeer.BUFFER
			ws.outbound_buffer_size = ELRelayPeer.BUFFER
			ws.max_queued_packets = 8192
			if ws.accept_stream(_server.take_connection()) == OK: _sockets.append({"ws": ws, "room": "", "id": 0, "open": false})
		for s: Dictionary in _sockets.duplicate():
			var ws: WebSocketPeer = s.ws
			ws.poll()
			var state := ws.get_ready_state()
			if state == WebSocketPeer.STATE_OPEN and not s.open:
				s.open = true
				_admit(s)
			while int(s.id) > 0 and ws.get_available_packet_count() > 0:
				var bytes := ws.get_packet()
				if ws.was_string_packet(): _control(s, bytes.get_string_from_utf8())
				else: _route(s, bytes)
			if state == WebSocketPeer.STATE_CLOSED:
				_sockets.erase(s)
				_left(s)

	func _query(url: String) -> Dictionary:
		var values := {}
		var at := url.find("?")
		if at < 0: return values
		for pair: String in url.substr(at + 1).split("&"):
			values[pair.get_slice("=", 0)] = pair.get_slice("=", 1).uri_decode()
		return values

	func _in_room(room: String) -> Array[Dictionary]:
		var found: Array[Dictionary] = []
		for s: Dictionary in _sockets:
			if s.room == room and int(s.id) > 0: found.append(s)
		return found

	func _peer(room: String, id: int) -> Dictionary:
		for s: Dictionary in _in_room(room):
			if int(s.id) == id: return s
		return {}

	func _admit(s: Dictionary) -> void:
		var ws: WebSocketPeer = s.ws
		var query := _query(ws.get_requested_url())
		var room := String(query.get("room", "")).to_upper()
		var role := String(query.get("role", ""))
		if ELRelayPeer.clean_code(room) != room or role not in ["host", "guest"] or String(query.get("v", "")) != str(ELRelayPeer.VERSION):
			ws.close(4400, "Invalid room.")
			return
		var host := _peer(room, 1)
		var id := 1
		var seat := String(query.get("seat", ""))
		if role == "host":
			if not host.is_empty():
				if not _sits(host, seat):
					ws.close(4409, "This room is already hosted.")
					return
				_replace(host)
			_rooms[room] = {"max": clampi(int(query.get("max", "1")), 1, 8), "refuse": false, "next": 2}
		else:
			if host.is_empty():
				ws.close(4404, "No game is hosted in this room.")
				return
			var settings: Dictionary = _rooms[room]
			for other: Dictionary in _in_room(room):
				if int(other.id) > 1 and _sits(other, seat): _replace(other)
			if settings.refuse or _in_room(room).size() - 1 >= int(settings.max):
				ws.close(4403, "This room is full.")
				return
			id = int(settings.next)
			settings.next = id + 1
		s.room = room
		s.id = id
		s.seat = seat
		ws.send_text(JSON.stringify({"t": "welcome", "id": id}))
		if id != 1: host.ws.send_text(JSON.stringify({"t": "join", "id": id}))

	func _sits(s: Dictionary, seat: String) -> bool:
		return not seat.is_empty() and s.get("seat", "") == seat

	func _replace(s: Dictionary) -> void:
		_left(s)
		s.ws.close(4002, "Replaced by a new connection.")

	## Breaks a player's line: at once, or so that nobody is told of it.
	func cut(room: String, host: bool, silently := false) -> void:
		for s: Dictionary in _in_room(room):
			if (int(s.id) == 1) != host: continue
			if silently: s.deaf = true
			else: s.ws.close(4999, "Cut by the check.")

	func _control(s: Dictionary, text: String) -> void:
		if text == ELRelayPeer.PING:
			if not s.get("deaf", false): s.ws.send_text(ELRelayPeer.PONG)
			return
		if int(s.id) != 1: return
		var control: Variant = JSON.parse_string(text)
		if not control is Dictionary: return
		if control.get("t") == "refuse": _rooms[s.room].refuse = bool(control.get("on", false))
		elif control.get("t") == "kick":
			var guest := _peer(s.room, int(control.get("id", 0)))
			if not guest.is_empty() and int(guest.id) > 1: guest.ws.close(4000, "Removed by the host.")

	func _route(s: Dictionary, bytes: PackedByteArray) -> void:
		if bytes.size() < ELRelayPeer.HEADER or s.get("deaf", false): return
		var target := bytes.decode_u32(0)
		var from := int(s.id)
		bytes.encode_u32(0, from)
		for other: Dictionary in _in_room(s.room):
			if other == s: continue
			var to := int(other.id)
			if other.get("deaf", false): continue
			if (from != 1 and to == 1 and target == 1) or (from == 1 and (target == 0 or target == to)):
				other.ws.put_packet(bytes)

	func _left(s: Dictionary) -> void:
		var id := int(s.id)
		if id == 0: return
		s.id = 0
		for other: Dictionary in _in_room(s.room):
			if id == 1: other.ws.close(4001, "The host left.")
			elif int(other.id) == 1: other.ws.send_text(JSON.stringify({"t": "leave", "id": id}))
