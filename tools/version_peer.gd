extends "res://../tools/strategic_check.gd"
## One side of a network duel or a strategic game (Etherlords I) by itself, to
## play two releases against each other: run this file with each one's game
## folder as --path. It runs in releases from before the emotes, so it asks for
## them by name. emote_check.gd --old starts both sides. Exit code 0: all well.
##
##   --role=host|guest  --game=el1|el2|map  --port=<port>  [--el1=<folder>] [--el2=<folder>]
##   --emotes=none (this release has none), no (the other one has none), yes

const PHASES := 12

var _sent := 0
var _heard := 0
var _next := 0

func _run() -> void:
	OS.set_environment("DEMIURGES_RELAY", "ws://127.0.0.1:9/relay")
	OS.set_environment("DEMIURGES_LADDER", "ws://127.0.0.1:9/ladder")
	_part = "%s %s" % [_arg("game", ""), _arg("role", "")]
	var id := "el1" if _arg("game", "") == "map" else _arg("game", "el1")
	var folder := _arg(id, "")
	if folder.is_empty(): folder = String(JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")).get(id, ""))
	profile = ELProfile.new()
	if not profile.mount(id, folder): check(false, "data mounted")
	elif _arg("game", "") == "map": await _map(_arg("role", "") == "host")
	else: await _duel(_arg("role", "") == "host")
	quit(1 if not failures.is_empty() else 0)

## Greets whenever that is possible, and more often than it is allowed.
func _greet(link: Object) -> void:
	if not link.has_method("send_emote") or Time.get_ticks_msec() < _next: return
	_next = Time.get_ticks_msec() + 100
	if link.call("send_emote", "wow"): _sent += 1

func _listen(link: Object) -> void:
	if link.has_signal("emote_received"): link.connect("emote_received", func(_side: int, _id: String): _heard += 1)

func _greeted(link: Object) -> void:
	var emotes := _arg("emotes", "none")
	check(link.has_method("send_emote") == (emotes != "none"), "this is the release it should be")
	if emotes == "yes": check(_sent > 0 and _heard > 0, "remarks went both ways (%d sent, %d heard)" % [_sent, _heard])
	else: check(_sent == 0 and _heard == 0, "no remarks with an earlier version")

func _loop(cond: Callable, step: Callable, seconds := 40.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		step.call()
		if cond.call(): return true
		await process_frame
		OS.delay_msec(5)
	return false

# --- Duel ---------------------------------------------------------------------
func _duel(hosting: bool) -> void:
	var reasons := []
	var link := ELNetworkDuel.new()
	_listen(link)
	link.closed.connect(func(reason: String): reasons.append(reason))
	var level := ELDuelCosts.resource_levels(profile).y - (1 if profile.id == "el2" else 0)
	var deck := ""
	var shipped := ELDuelPresets.shipped(profile)
	for preset in shipped:
		if deck.is_empty() and ELDuelMatch.side_valid(shipped, preset, level): deck = String(preset.id)
	if hosting: check(link.host(profile, int(_arg("port", "0")), deck, ELDuelMatch.arenas(profile)[0], level, 1) == OK, "hosts")
	else: check(link.join(profile, "127.0.0.1", int(_arg("port", "0"))) == OK, "joins")
	var step := func():
		link.poll(true)
		if link._awaiting_pick and not hosting and link._resource_level > 0: link.confirm_preset(deck)
	check(await _loop(func(): return link.live, step), "the duel starts %s" % [reasons])
	if not link.live: return
	await _play_to(link, PHASES, reasons)
	if hosting:
		# The guest drops and comes back.
		check(await _loop(func(): return link._rejoin_deadline > 0, func(): link.poll(true)), "the other side drops")
		check(await _loop(func(): return link._rejoin_deadline == 0, func(): link.poll(true)), "and comes back %s" % [reasons])
	else:
		await _loop(func(): return false, func(): link.poll(true), 1.0)
		link._remote = 0
		link.close()
		await _loop(func(): return false, func(): pass, 1.0)
		link = ELNetworkDuel.new()
		_listen(link)
		link.closed.connect(func(reason: String): reasons.append(reason))
		check(link.join(profile, "127.0.0.1", int(_arg("port", "0"))) == OK, "joins again")
		check(await _loop(func(): return link.live, func(): link.poll(true)), "is back in the duel %s" % [reasons])
		if not link.live: return
	_greeted(link)
	_sent = 0
	_heard = 0
	await _play_to(link, PHASES + 6, reasons)
	_greeted(link)
	if hosting: check(await _loop(func(): return not reasons.is_empty(), func(): link.poll(true)) and reasons == ["The other player left the duel."], "the other side leaves %s" % [reasons])
	else:
		await _loop(func(): return false, func(): link.poll(true), 1.0)
		check(reasons.is_empty(), "nothing ended the duel %s" % [reasons])
		link.close(true)

## Ends its own phases until both sides have `count` commands, waits for a
## remark each way where both have them, and says so.
func _play_to(link: ELNetworkDuel, count: int, reasons: Array) -> void:
	var word := "at %d" % count
	var told := [false]
	var heard := func() -> bool: return link.chat_history.any(func(line: Dictionary): return line.side != link.local_side and line.text == word)
	var step := func():
		link.poll(true)
		if not link.live: return
		_greet(link)
		if link._sequence < count and link._pending.is_empty() and link.duel.active_side() == link.local_side: link.duel.end_phase()
		if link._sequence >= count and not told[0] and (_arg("emotes", "") != "yes" or (_sent > 0 and _heard > 0)): told[0] = link.send_chat(word)
	check(await _loop(func(): return link.live and link._sequence >= count and told[0] and heard.call(), step), "both sides played %d phases in sync %s" % [link._sequence, reasons])

# --- Strategic game -----------------------------------------------------------
func _map(hosting: bool) -> void:
	var session := _session()
	_listen(session.relay)
	var port := int(_arg("port", "0"))
	var link := session.link
	if hosting: check(link.host(profile, MAP, port, _open_seats(MAP), 1, 4242) == OK, "hosts")
	else: check(link.join(profile, "127.0.0.1", port) == OK, "joins")
	if hosting: check(await _until(link.can_begin, 40.0) and link.begin(), "the match starts")
	else: check(await _until(link.in_room, 40.0) and link.agree(true), "agrees")
	check(await _until(func(): return session.director != null and session._world_open and session.can_plan(), 40.0), "the map opens %s" % closed.get(session, ""))
	if session.director == null: return
	if hosting:
		_make_enemies()
		var order := _duel_order(session, int(link.players[1]), _pairs(1)[0])
		var spawned := session.director
		spawned.interception.rebuild(spawned.state, spawned.grid)
		session._send_world = true
		await _until(func(): return false, 3.0)
		check(_order(order) and session.end_turn(), "attacks the guest")
	else: check(await _until(func(): return link.is_ready(link.host_player) and session.can_plan() and session.end_turn(), 40.0), "ends the day")
	check(await _until(func(): return session.battle_started, 40.0), "the battle starts %s" % closed.get(session, ""))
	# Time for remarks before the first command.
	_frozen.append(session)
	var until := Time.get_ticks_msec() + 3000
	await _until(func():
		_greet(session.relay)
		return Time.get_ticks_msec() > until, 5.0)
	_frozen.clear()
	check(await _until(func():
		_greet(session.relay)
		return link.current_day == 2 and session.director.state.day == 2 and session._world_open and session.director.strategy.is_empty() and session.relay.duel == null, 90.0), "the battle ends and the next day comes %s" % closed.get(session, ""))
	_greeted(session.relay)
	check(closed.is_empty() and notices.is_empty(), "nobody was dropped %s" % [closed.values()])
	if hosting:
		# The guest has the new day before the match is closed.
		await _until(func(): return not notices.is_empty() or not link.live, 20.0)
	else: await _until(func(): return false, 1.0)
