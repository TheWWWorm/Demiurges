extends "network_check.gd"
## Headless check of the heroes' emotes in network duels (ELNetworkDuel), with
## a host and a guest in this process, directly and through the stand-in relay
## of network_check.gd. Emotes in the battles of a strategic game are the part
## "emotes" of strategic_check.gd.
##
##   godot --headless --path game --script ../tools/emote_check.gd -- [--el1=<folder>] [--el2=<folder>] [--old=<game folder of an earlier release>]
##
## With --old, whose project must have been imported once and have that
## release's tools folder beside it, this version also
## plays that release in two processes: duels of both games and a strategic
## battle, either one hosting (tools/version_peer.gd).

const PORT := 27460

## A game from before the emotes: it says nothing about them, and ends the duel
## over a message it does not know.
class OldDuel extends ELNetworkDuel:
	var odd := []

	func _enable_chat() -> void:
		_chat_enabled = true
		chat_opened.emit()

	func _receive(packet: Array) -> void:
		if packet[0] == "emote":
			odd.append(packet)
			return _invalid()
		if packet[0] == "chat" and packet.size() != 2: return
		super(packet)

var _heard := {}
var _log := []

func _run() -> void:
	_local_relay = LocalRelay.new()
	var port := PORT + 20
	while _local_relay.start(port) != OK and port < PORT + 40: port += 1
	OS.set_environment("DEMIURGES_RELAY", "ws://127.0.0.1:%d/relay" % port)
	OS.set_environment("DEMIURGES_LADDER", "ws://127.0.0.1:9/ladder")
	_budget()
	for id: String in ["el1", "el2"]:
		var profile := _profile(id)
		check(profile != null, "%s data mounted" % id.to_upper())
		if profile == null: continue
		for relay: bool in [false, true]:
			await _duel_emotes(profile, relay)
			for old_host: bool in [false, true]: await _old_stub(profile, relay, old_host)
	_local_relay.stop()
	var old := _arg("old", "")
	if not old.is_empty(): _versions(old)
	print("emote check: %d failures" % failures.size())
	quit(1 if not failures.is_empty() else 0)

func _budget() -> void:
	var budget := ELNetworkDuel.EmoteBudget.new(2, 2500)
	var first := [budget.take(), budget.take(), budget.take()]
	budget.at -= 2600
	check(first == [true, true, false] and budget.take() and not budget.take(), "two remarks at once, then one after a wait")
	budget.at -= 60000
	check([budget.take(), budget.take(), budget.take()] == [true, true, false], "a long silence saves up no more than that")
	check(ELDuelEmotes.IDS.all(ELDuelEmotes.valid) and not ELDuelEmotes.valid("hello") and not ELDuelEmotes.valid(3) and not ELDuelEmotes.valid(null), "only the known remarks are valid")

func _deck(profile: ELProfile, level: int) -> String:
	var shipped := ELDuelPresets.shipped(profile)
	for preset in shipped:
		if ELDuelMatch.side_valid(shipped, preset, level): return String(preset.id)
	return ""

func _follow(duel: ELNetworkDuel, who: String) -> void:
	_heard[duel] = []
	duel.emote_received.connect(func(side: int, id: String): _heard[duel].append([side, id]))
	duel.closed.connect(func(reason: String): _log.append("%s closed: %s" % [who, reason]))

## Both sides of a running duel of `rounds` rounds, or [] when it did not start.
func _connect_pair(profile: ELProfile, host: ELNetworkDuel, guest: ELNetworkDuel, port: int, rounds: int) -> bool:
	_heard.clear()
	_log.clear()
	var level := ELDuelCosts.resource_levels(profile).y - (1 if profile.id == "el2" else 0)
	var deck := _deck(profile, level)
	_follow(host, "host")
	_follow(guest, "guest")
	host.relay_room = _room
	guest.relay_room = _room
	if host.host(profile, port, deck, ELDuelMatch.arenas(profile)[0], level, rounds, false, 600) != OK: return false
	await _hosted(host)
	if guest.join(profile, "127.0.0.1", port) != OK: return false
	var polls := _both(host, guest)
	if not await _wait(func(): return guest._awaiting_pick and host._awaiting_pick, polls): return false
	check(not host.can_emote() and not guest.can_emote() and not host.send_emote("wow"), "%s nobody to greet before the duel starts" % _tag(profile))
	guest.confirm_preset(deck)
	if not await _wait(func(): return host.live and guest.live, polls): return false
	await _wait(func(): return host.can_emote() and guest.can_emote(), polls, 1.0)
	return true

func _both(host: ELNetworkDuel, guest: ELNetworkDuel) -> Array[Callable]:
	return [func(): host.poll(true), func(): guest.poll(true)]

func _tag(profile: ELProfile) -> String:
	return "%s %s:" % [profile.id.to_upper(), "direct" if _room.is_empty() else "relay"]

## Everything of a duel that an emote must leave alone.
func _state(duel: ELNetworkDuel) -> Array:
	return [duel._digest(), duel._sequence, duel._clock_deadline, duel._deck_deadline, duel._pending.size(), duel.chat_history.size(),
		var_to_str(duel.recording.rounds).sha256_text() if duel.recording != null else "", var_to_str(duel.match_state.snapshot()).sha256_text()]

func _fresh(duels: Array) -> void:
	for duel: ELNetworkDuel in duels:
		duel._emotes_sent = ELNetworkDuel.EmoteBudget.sending()
		duel._emotes_heard = ELNetworkDuel.EmoteBudget.hearing()
		_heard[duel].clear()

## One remark each way.
func _exchange(host: ELNetworkDuel, guest: ELNetworkDuel, what: String) -> void:
	_fresh([host, guest])
	var before := [_state(host), _state(guest)]
	var sent := host.can_emote() and guest.can_emote() and host.send_emote("greetings") and guest.send_emote("threaten")
	await _wait(func(): return not _heard[host].is_empty() and not _heard[guest].is_empty(), _both(host, guest), 5.0)
	check(sent and _heard[guest] == [[0, "greetings"]] and _heard[host] == [[1, "threaten"]], "%s, both ways (%s, %s)" % [what, _heard[host], _heard[guest]])
	var after := [_state(host), _state(guest)]
	check(after == before, "%s: the duel, its clock and its recording are untouched" % what)
	if after != before: print("  before %s\n  after  %s" % [before, after])

func _duel_emotes(profile: ELProfile, relay: bool) -> void:
	_room = ELRelayPeer.new_code() if relay else ""
	var tag := _tag(profile)
	print("== Emotes, %s ==" % tag)
	var port := PORT + (0 if profile.id == "el1" else 1)
	var host := ELNetworkDuel.new()
	var guest := ELNetworkDuel.new()
	if not await _connect_pair(profile, host, guest, port, 3):
		check(false, "%s the duel starts %s" % [tag, _log])
		return
	var polls := _both(host, guest)
	# The clock runs from here on.
	await _wait(func(): return host._clock_deadline > 0 and guest._clock_deadline > 0, polls, 1.0)
	await _exchange(host, guest, tag + " remarks arrive")
	for id: String in ELDuelEmotes.IDS:
		_fresh([host, guest])
		host.send_emote(id)
		await _wait(func(): return not _heard[guest].is_empty(), polls, 3.0)
		if _heard[guest] != [[0, id]]: check(false, "%s '%s' arrives (%s)" % [tag, id, _heard[guest]])
	# The sender's own limit.
	_fresh([host, guest])
	var tries := range(5).map(func(_i: int): return guest.send_emote("wow"))
	check(tries == [true, true, false, false, false] and guest.can_emote(), "%s a third remark at once is refused" % tag)
	guest._emotes_sent.at -= 2600
	check(guest.send_emote("oops") and not guest.send_emote("oops"), "%s and goes through after the wait" % tag)
	check(not host.send_emote("hello") and not host.send_emote("") and not host.send_emote("WOW"), "%s unknown remarks are not sent" % tag)
	await _wait(func(): return _heard[host].size() == 3, polls, 3.0)
	check(_heard[host].size() == 3, "%s an honest player is heard in full (%d)" % [tag, _heard[host].size()])
	# A modified game without that limit, from either side.
	var before := [_state(host), _state(guest)]
	for pair: Array in [[host, guest], [guest, host]]:
		_fresh([host, guest])
		for i in 200: pair[0]._send(["emote", "wow"])
		pair[0].send_chat("after the flood")
		await _wait(func(): return not pair[1].chat_history.is_empty(), polls, 5.0)
		check(_heard[pair[1]].size() in [4, 5] and pair[1].chat_history.size() == 1, "%s of 200 remarks at once %d are shown, and the rest of the messages arrive" % [tag, _heard[pair[1]].size()])
		for duel: ELNetworkDuel in pair: duel.chat_history.clear()
		# Nonsense.
		_fresh([host, guest])
		for bad: Array in [["emote"], ["emote", 5], ["emote", null], ["emote", {"id": "wow"}], ["emote", ["wow"]], ["emote", "wow", 1], ["emote", "x".repeat(3000)],
			["emote", ""], ["emote", "a_later_version"], ["chat", "", "emotes"], ["chat", "", ["emotes", 5, {"a": []}]], ["chat", 1, null], ["chat"]]: pair[0]._send(bad)
		pair[0].send_chat("after the nonsense")
		await _wait(func(): return not pair[1].chat_history.is_empty(), polls, 5.0)
		check(_heard[pair[1]].is_empty() and pair[1].chat_history.size() == 1 and pair[1].can_emote(), "%s malformed and unknown remarks are left out" % tag)
		for duel: ELNetworkDuel in pair: duel.chat_history.clear()
	check([_state(host), _state(guest)] == before and host.live and guest.live and _log.is_empty(), "%s neither ends or changes the duel %s" % [tag, _log])
	# A remark between commands, in both directions, while the duel is played.
	_fresh([host, guest])
	host.send_emote("wow")
	guest.send_emote("wow")
	var steps: int = await _phases(host, guest, polls, 6)
	check(steps == 6 and host._digest() == guest._digest() and _heard[host].size() == 1 and _heard[guest].size() == 1, "%s play goes on in sync around them (%d phases)" % [tag, steps])
	# While the other screen is busy with an animation commands wait; remarks don't.
	_fresh([host, guest])
	host.send_emote("well_played")
	await _wait(func(): return not _heard[guest].is_empty(), [func(): host.poll(true), func(): guest.poll(false)], 3.0)
	check(_heard[guest] == [[0, "well_played"]], "%s a remark does not wait for an animation" % tag)
	# The end of a round, and the next one.
	await _lose_round(host, guest, polls, 0)
	await _exchange(host, guest, tag + " after a round")
	for duel: ELNetworkDuel in [host, guest]: duel.continue_round()
	await _wait(func(): return host._round_index == 1 and guest._round_index == 1, polls)
	check(host._round_index == 1 and guest._round_index == 1, "%s the second round starts" % tag)
	await _wait(func(): return host._clock_deadline > 0 and guest._clock_deadline > 0, polls, 1.0)
	await _exchange(host, guest, tag + " in the second round")
	# The guest drops without a goodbye and comes back.
	guest._remote = 0
	guest.close()
	check(not guest.can_emote() and not guest.send_emote("wow"), "%s a closed duel has nobody to greet" % tag)
	await _wait(func(): return host._rejoin_deadline > 0, [func(): host.poll(true)], 10.0)
	var alone := _state(host)
	_fresh([host])
	check(host._rejoin_deadline > 0 and not host.can_emote() and not host.send_emote("wow") and host._emotes_sent.left == 2.0 and _state(host) == alone, "%s nobody to greet while the other player is away" % tag)
	var back := ELNetworkDuel.new()
	back.relay_room = _room
	_follow(back, "rejoined guest")
	back.join(profile, "127.0.0.1", port)
	polls = _both(host, back)
	await _wait(func(): return back.can_emote() and host.can_emote(), polls, 20.0)
	check(back.can_emote() and host.can_emote() and back._digest() == host._digest(), "%s the player comes back" % tag)
	await _exchange(host, back, tag + " after a reconnection")
	steps = await _phases(host, back, polls, 3)
	check(steps == 3 and back._digest() == host._digest() and _log.is_empty(), "%s play goes on after it %s" % [tag, _log])
	# The other player leaves.
	back.close()
	await _wait(func(): return not _log.is_empty(), [func(): host.poll(true)], 5.0)
	check(not host.can_emote() and not host.send_emote("wow"), "%s nobody to greet when the other player has left" % tag)
	host.close()

## The other side is a game from before the emotes.
func _old_stub(profile: ELProfile, relay: bool, old_host: bool) -> void:
	_room = ELRelayPeer.new_code() if relay else ""
	var tag := _tag(profile)
	var old := OldDuel.new()
	var fresh := ELNetworkDuel.new()
	var host: ELNetworkDuel = old if old_host else fresh
	var guest: ELNetworkDuel = fresh if old_host else old
	if not await _connect_pair(profile, host, guest, PORT + 2, 1):
		check(false, "%s a duel with an earlier version starts %s" % [tag, _log])
		return
	check(not fresh.can_emote() and not fresh.send_emote("wow"), "%s an earlier version as %s is sent no remark" % [tag, "host" if old_host else "guest"])
	fresh.send_chat("hello")
	var steps: int = await _phases(host, guest, _both(host, guest), 4)
	check(steps == 4 and host._digest() == guest._digest() and old.odd.is_empty() and old.chat_history.size() == 1 and _log.is_empty(), "%s and the duel goes on (%d phases) %s" % [tag, steps, _log])
	guest.close()
	host.close()

# --- An earlier release ------------------------------------------------------
func _versions(old: String) -> void:
	var here := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var port := PORT + 4
	for game: String in ["el1", "el2", "map"]:
		for folders: Array in [[here, old], [old, here], [here, here]]:
			port += 1
			var both: bool = folders[0] == folders[1]
			var pids := []
			for index in 2:
				var emotes := "none" if folders[index] == old else ("yes" if both else "no")
				var args := ["--headless", "--path", folders[index], "--script", here.path_join("../tools/version_peer.gd").simplify_path(), "--",
					"--role=" + ["host", "guest"][index], "--game=" + game, "--port=%d" % port, "--emotes=" + emotes]
				for edition: String in ["el1", "el2"]:
					if not _arg(edition, "").is_empty(): args.append("--%s=%s" % [edition, _arg(edition, "")])
				pids.append(OS.create_process(OS.get_executable_path(), args))
				if index == 0: OS.delay_msec(3000)
			var until := Time.get_ticks_msec() + 180000
			while pids.any(func(pid: int): return OS.is_process_running(pid)) and Time.get_ticks_msec() < until: OS.delay_msec(100)
			var codes := []
			for pid: int in pids:
				if OS.is_process_running(pid):
					OS.kill(pid)
					codes.append("too slow")
				else: codes.append(OS.get_process_exit_code(pid))
			check(codes == [0, 0], "%s: %s hosts, %s joins (%s)" % [game, "the earlier release" if folders[0] == old else "this version", "the earlier release" if folders[1] == old else "this version", codes])
