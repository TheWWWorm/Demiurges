extends SceneTree
## Headless check of online Four Thrones: two, three and four people at one
## table on this machine, each with a war of their own, who give orders at
## random. Every war must stay the host's, also for a guest who loses the
## connection and comes back. Direct connections on 127.0.0.1, or the relay at
## DEMIURGES_RELAY (a local one, never the live site) with --relay=1:
##
##   godot --headless --path game --script ../tools/thrones_online_check.gd -- --el2=<folder> [--people=2,3,4] [--minutes=12] [--relay=1]

var failures: Array[String] = []
var profile := ELProfile.new()

class Person:
	var link := ELThronesOnline.new()
	var token := ""
	var table: ELThronesGame
	var closed := ""
	var said: Array[String] = []
	var rng := RandomNumberGenerator.new()
	var wait := 0.0
	var given := 0
	var refused := 0
	var lost := 0
	func _init(number: int) -> void:
		token = "%032x" % (number + 1)
		rng.seed = number * 77 + 5
		watch()
	func watch() -> void:
		# Minutes of war pass in seconds here, and the orders with them.
		link.orders_a_second = 100000
		link.war_started.connect(func(t: ELThronesGame) -> void: table = t)
		link.closed.connect(func(reason: String) -> void: closed = reason)
		link.message.connect(func(text: String) -> void:
			said.append(text)
			if table != null: refused += 1)
	func poll(delta: float) -> void:
		ELAutochessOnline._token = token
		link.poll(delta)
	## Anything a player could press, sensible or not.
	func give(op: String, args: Array = []) -> void:
		given += 1
		table.order(op, args)
	func play(delta: float) -> void:
		wait -= delta
		if wait > 0.0 or table == null or not table.war.players[table.me].alive: return
		wait = rng.randf_range(0.3, 2.0)
		var p := table.war.players[table.me]
		var barracks := rng.randi_range(0, 2)
		var castle: Array = ELThronesRules.castle_point(table.me)
		match rng.randi_range(0, 22):
			0, 1, 2, 3, 4: give("recruit", [rng.randi_range(0, 4), rng.randi_range(-1, 2), rng.randi_range(-1, 4)])
			15, 16, 17:
				var from := rng.randi_range(-1, 2)
				for n in 8:
					var who := table.war.stands_at(table.me, from, n)
					if who == null: continue
					give("move", [from, n, rng.randi_range(-1, 2), rng.randi_range(-1, 4), who.line])
					break
			18:
				var who := table.war.stands_at(table.me, -1, 0)
				if who != null: give("sell", [-1, 0, who.line])
			19, 20, 21:
				var all := ELThronesRules.RESEARCH.keys() + ["castle", "castle", "nothing"]
				give("study", [all[rng.randi_range(0, all.size() - 1)]])
			22: give("call_off", [rng.randi_range(-1, 6), rng.randi_range(0, 3)])
			5: give("refresh")
			6: give("add_place", [barracks])
			7: give("improve_tower", [barracks])
			8: give("rebuild", [barracks])
			9: give("aim_middle", [rng.randi_range(0, 3)])
			10: give("storm", [float(castle[0]) + rng.randf_range(-9, 9), float(castle[1]) + rng.randf_range(-9, 9)])
			11: give("mend", [p.castle])
			12: give("send_hero", [0, barracks])
			13:
				if not p.gifts.is_empty(): give("take_gift", [0, barracks, 0])
				elif p.heroes.size() < 2: give("hire", [p.leader if p.heroes.is_empty() else "nobody"])
			14:
				if p.heroes.size() < 2: give("hire", [ELThronesRules.heroes_of(table.profile, p.color)[rng.randi_range(0, 2)]])

func check(ok: bool, what: String) -> void:
	if not ok: failures.append(what)
	print("PASS " if ok else "FAIL ", what)

func _carried(host: Person, person: Person) -> int:
	return host.table.orders.filter(func(row: Array) -> bool: return int(row[1]) == person.table.me and String(row[2]) in ELThronesGame.ORDERS and String(row[2]) not in ["take_boon", "say_ready"]).size()

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void: _run.call_deferred()

func _until(done: Callable, people: Array, seconds := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		for person: Person in people: person.poll(0.016)
		if done.call(): return true
		await process_frame
	return false

func _run() -> void:
	if not profile.mount("el2", _arg("el2", "")):
		printerr("Etherlords II is required: pass --el2=<folder>")
		quit(2)
		return
	_orders()
	for count: String in _arg("people", "2,3,4").split(","): await _war(int(count))
	print("thrones_online_check: %d failures" % failures.size())
	quit(1 if not failures.is_empty() else 0)

## What is no order is not carried out.
func _orders() -> void:
	check(ELThronesGame.tidied("_end", [1]) == null and ELThronesGame.tidied("begin", []) == null, "only orders are orders")
	check(ELThronesGame.tidied("recruit", ["a", 1, 1]) == null and ELThronesGame.tidied("recruit", [1, 1]) == null and ELThronesGame.tidied("storm", [INF, 0.0]) == null, "orders with wrong arguments are refused")
	check(ELThronesGame.tidied("recruit", [1.0, 2.0, -1.0]) == [1, 2, -1] and ELThronesGame.tidied("storm", [1.03, -2.49]) == [1.0, -2.5], "arguments come back in their own kind")

func _war(count: int) -> void:
	var name := "%d people: " % count
	var people: Array = []
	for n in count: people.append(Person.new(n + count * 10))
	var host: Person = people[0]
	var port := 27300 + count + int(_arg("port", "0"))
	var heroes := ELAutochessCharacters.choices(profile)
	if _arg("relay", "") == "1":
		if "demiurges.wwworm.com" in ELRelayPeer.relay_url():
			check(false, "a local relay: set DEMIURGES_RELAY")
			return
		var code := ELRelayPeer.new_code()
		for person: Person in people: person.link.relay_room = code
	check(host.link.host(profile, port, "Host", heroes[0]) == OK, name + "the host opens a room")
	if _arg("relay", "") == "1": await _until(func() -> bool: return host.link._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, people)
	for n in range(1, count):
		# All of them want the host's race.
		people[n].link.join(profile, "127.0.0.1", port, "Guest %d" % n, heroes[0])
		await _until(func() -> bool: return people[n].link.lobby.size() == n + 1, people)
	check(people.all(func(p: Person) -> bool: return p.link.lobby.size() == count), name + "everybody sees everybody in the lobby")
	var colors := host.link.lobby.map(func(row: Dictionary) -> String: return ELAutochessCharacters.color(profile, String(row.character)))
	check(range(count).all(func(n: int) -> bool: return colors.count(colors[n]) == 1), name + "each leads another race " + str(colors))
	var last: Person = people[-1]
	last.link.choose_hero(heroes[0])
	var turned_away := func() -> bool: return last.said.any(func(text: String) -> bool: return text == ELAutochessText.t(profile, "Another player leads this race. Choose a hero of another."))
	await _until(turned_away, people, 5.0)
	check(turned_away.call(), name + "a race that is taken stays taken")
	if count == 4:
		var fifth := Person.new(99)
		fifth.link.relay_room = host.link.relay_room
		fifth.link.join(profile, "127.0.0.1", port, "Fifth", "")
		await _until(func() -> bool: return not fifth.closed.is_empty(), people + [fifth])
		check(not fifth.closed.is_empty(), name + "a fifth finds no place (%s)" % fifth.closed)
	if count == 2:
		# A room of the other kind says so.
		var stray := ELAutochessOnline.new()
		stray.relay_room = host.link.relay_room
		var told := [""]
		stray.closed.connect(func(reason: String) -> void: told[0] = reason)
		ELAutochessOnline._token = "f".repeat(32)
		stray.join(profile, "127.0.0.1", port, "Stray", "")
		await _until(func() -> bool:
			ELAutochessOnline._token = "f".repeat(32)
			stray.poll(0.016)
			return not told[0].is_empty(), people)
		check(told[0].contains("Four Thrones"), name + "a player of the tournament is told what this room plays (%s)" % told[0])
	host.link.start_war(1000 + count)
	check(await _until(func() -> bool: return people.all(func(p: Person) -> bool: return p.table != null), people), name + "the war begins for everybody")
	var seats := people.map(func(p: Person) -> int: return p.table.me)
	check(host.table.bots.size() == 4 - count and people.all(func(p: Person) -> bool: return p.table.people == host.table.people and p.table.bots.size() == 4 - count), name + "the other %d castles have computers; seats %s" % [4 - count, seats])
	check(host.link.holding, name + "the war waits for everybody to load")
	for person: Person in people: person.link.loaded()
	await _until(func() -> bool: return people.all(func(p: Person) -> bool: return p.link.loading.is_empty() and p.link.waiting.size() == count), people)
	check(people.all(func(p: Person) -> bool: return p.link.holding and p.link.loading.is_empty() and p.link.waiting.size() == count), name + "then it waits until they are ready")
	check(host.table.war.players.all(func(p: ELThronesWar.Player) -> bool: return p.offered.size() == 6), name + "six gifts are shown to each")
	for n: int in [2, 4]: for person: Person in people: person.table.order("take_boon", [person.table.war.players[person.table.me].offered[n]])
	# A guest sees what it buys while the war still waits.
	last.table.order("recruit", [0, ELThronesRules.IN_RESERVE, -1])
	var bought := func() -> bool: return last.table.war.players[last.table.me].reserve.any(func(p: Variant) -> bool: return p != null)
	await _until(func() -> bool:
		for person: Person in people.slice(1): person.table.follow(0.0)
		return bought.call(), people, 5.0)
	check(bought.call() and last.table.steps == 0, name + "a guest may buy before the war")
	for person: Person in people.slice(0, count - 1): person.table.order("say_ready")
	await _until(func() -> bool:
		for person: Person in people.slice(1): person.table.follow(0.0)
		return people.all(func(p: Person) -> bool: return p.link.waiting.size() == 1), people, 5.0)
	host.table.advance(2.0)
	check(people.all(func(p: Person) -> bool: return p.link.holding and p.link.waiting == [last.table.me]) and host.table.steps == 0, name + "one who is not ready holds up the war")
	last.table.order("say_ready")
	await _until(func() -> bool:
		for person: Person in people.slice(1): person.table.follow(0.0)
		return people.all(func(p: Person) -> bool: return not p.link.holding), people)
	check(people.all(func(p: Person) -> bool: return not p.link.holding), name + "and begins when all are ready")
	# Pause and pace belong to the table.
	last.link.ask_pace(true, 2.0)
	await _until(func() -> bool: return people.all(func(p: Person) -> bool: return p.link.paused and p.link.speed == 2.0), people, 5.0)
	check(people.all(func(p: Person) -> bool: return p.link.paused and p.link.speed == 2.0), name + "a guest's pause and pace reach all")
	host.link.ask_pace(false, 1.0)
	# The war, with one guest who drops out on the way and comes back.
	var until := float(_arg("minutes", "12")) * 60.0
	var left_at := until * 0.35
	var back_at := until * 0.55
	var away: Person = null
	var returned := false
	var wrong := 0
	while host.table.war.time < until and not host.table.war.finished:
		host.table.advance(0.25)
		for person: Person in people:
			if person == away: continue
			person.play(0.25)
			if person != host: person.table.follow(0.25)
			if person.table.astray: wrong += 1
		for person: Person in people:
			if person != away: person.poll(0.016)
		if away == null and not returned and host.table.war.time >= left_at:
			away = last
			away.link.close()
		elif away != null and host.table.bots.size() == 5 - count and host.table.war.time >= back_at:
			check(host.table.people[away.table.me].is_empty(), name + "the computer leads the side of the one who left")
			var room: String = away.link.relay_room
			var seat := away.table.me
			away.link = ELThronesOnline.new()
			away.link.relay_room = room
			away.table = null
			away.watch()
			away.link.join(profile, "127.0.0.1", port, "Again", "")
			check(await _until(func() -> bool: return away.table != null, people), name + "who left may come back")
			if away.table == null: break
			var began := Time.get_ticks_msec()
			while away.table.replaying(): if not away.table.replay(50): break
			print("  %d steps and %d orders played again in %d ms" % [away.table.steps, away.table.orders.size(), Time.get_ticks_msec() - began])
			away.link.loaded()
			await _until(func() -> bool: return not host.table.people[seat].is_empty(), people)
			check(away.table.me == seat and host.table.people[seat] == "Guest %d" % (count - 1) and host.table.bots.size() == 4 - count, name + "and has the same side again")
			# What was on its way then got no answer; from here on everything must.
			away.lost = away.given - away.refused - _carried(host, away)
			away = null
			returned = true
		# Packets need a moment of real time now and then.
		if host.table.steps % 8 == 0: await process_frame
	check(returned, name + "the guest came back in time")
	await _until(func() -> bool:
		for person: Person in people.slice(1): person.table.follow(0.25)
		return people.slice(1).all(func(p: Person) -> bool: return p.table.steps == host.table.steps and p.table._again.is_empty()), people)
	check(wrong == 0 and people.all(func(p: Person) -> bool: return not p.table.astray and p.closed.is_empty()), name + "no war left the host's in %s" % ELThronesParts.clock(host.table.war.time))
	check(people.all(func(p: Person) -> bool: return p.table.fingerprint() == host.table.fingerprint()), name + "all wars are the same at the end, to the last bit")
	for person: Person in people.slice(1):
		var carried := _carried(host, person)
		check(carried > 20 and carried + person.refused + person.lost == person.given, name + "a guest's orders are all answered (%d given, %d carried out, %d refused, %d on their way when the line broke)" % [person.given, carried, person.refused, person.lost])
	check(not host.table.save() and not FileAccess.file_exists(ELThronesGame.SAVE_PATH), name + "an online war leaves no save")
	host.link.close()
	await _until(func() -> bool: return people.slice(1).all(func(p: Person) -> bool: return not p.closed.is_empty()), people.slice(1))
	var alone: ELThronesGame = people[1].table
	check(alone.go_alone() and alone.bots.size() == 3 and alone.people.count("") == 3, name + "a guest may go on against computers")
	var at := alone.steps
	for n in 400: alone.advance(0.25)
	# A guest may hold one step in hand.
	check(alone.steps - at in [400, 401] or alone.war.finished, name + "and that war goes on (%d steps)" % (alone.steps - at))
	check(people.slice(1).all(func(p: Person) -> bool: return not p.closed.is_empty()), name + "when the host leaves, the guests are told (%s)" % people[1].closed)
