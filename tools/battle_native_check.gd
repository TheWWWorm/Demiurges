extends SceneTree
## The real-time fight in C (native/el_battle.c) and in GDScript
## (src/autochess/battle.gd) must be the same fight to the last bit: a browser
## has only the second and plays with machines that have the first. Random
## armies with every creature and every item fight in both, in Autochess and in
## a larger field with more sides, lanes, towers and reinforcements.
##
##   godot --headless --path game --script ../tools/battle_native_check.gd -- --el2="C:/Games/Etherlords II" [--fights=200] [--shard=0/1]

var failures := 0
var profile: ELProfile

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void:
	profile = ELProfile.new()
	if not profile.mount("el2", _arg("el2", "")):
		printerr("Etherlords II is required: pass --el2=<folder>")
		quit(2)
		return
	if not ELAutochessBattle.has_library():
		printerr("FAIL: the battle library is not loaded")
		quit(1)
		return
	var fights := int(_arg("fights", "200"))
	var shard := _arg("shard", "0/1").split("/")
	var slow := 0
	var fast := 0
	var seconds := 0.0
	var seen := {}
	for n in fights:
		if n % int(shard[1]) != int(shard[0]): continue
		var pair: Array[ELAutochessBattle] = []
		for native: bool in [false, true]:
			var battle := ELAutochessBattle.new()
			battle.native = native
			var begun := Time.get_ticks_usec()
			if n % 4 == 3: _field(battle, n)
			else: _arena(battle, n)
			if native: fast += Time.get_ticks_usec() - begun
			else: slow += Time.get_ticks_usec() - begun
			pair.append(battle)
		if pair[1]._handle == 0: _fail("fight %d did not run in the library" % n)
		_compare(n, pair[0], pair[1])
		seconds += pair[0].time
		for e: Dictionary in pair[0].events: seen[String(e.k) + ":" + String(e.get("a", e.get("kind", "")))] = true
	print("battle native check: %d failures; %.0f s of fighting, GDScript %.2f s, C %.2f s; %d kinds of event" % [failures, seconds, slow / 1e6, fast / 1e6, seen.size()])
	quit(1 if failures > 0 else 0)

func _fail(what: String) -> void:
	failures += 1
	if failures < 20: printerr("FAIL: ", what)

func _army(rng: RandomNumberGenerator, count: int, side: float, lane := -1) -> Array:
	var rows := []
	var items: Array = ELAutochessArtifacts.RULES.keys()
	for i in count:
		var line := rng.randi_range(0, ELAutochessRules.FAMILIES.size() - 1)
		var rank := rng.randi_range(0, 2)
		rows.append({"code": ELAutochessRules.form(line, rank), "family": line, "rank": rank, "tier": ELAutochessRules.tier(line), "uid": i + 1, "lane": lane,
			"point": [(3.0 + 2.1 * (i / 8) + rng.randf()) * side, -8.0 + 2.2 * (i % 8) + rng.randf()], "item": items[rng.randi_range(0, items.size() - 1)] if rng.randf() < 0.5 else ""})
	return rows

func _arena(battle: ELAutochessBattle, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + n
	var count := rng.randi_range(1, 24)
	battle.setup(profile, _army(rng, count, -1.0), _army(rng, count, 1.0), n * 7919)
	# As the game runs it: a frame's worth at a time.
	while not battle.advance(0.13): pass

func _field(battle: ELAutochessBattle, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5000 + n
	battle.bounds = Rect2(-40, -40, 80, 80)
	battle.sight = 9.0
	battle.span = 11.0
	battle.endless = true
	battle.route_limit = 8
	battle.lanes = [[[-30.0, 0.0], [0.0, 2.0], [30.0, 0.0]], [[30.0, 0.0], [0.0, -2.0], [-30.0, 0.0]], [[0.0, -30.0], [1.0, 0.0], [0.0, 30.0]], [[0.0, 30.0], [-1.0, 0.0], [0.0, -30.0]]]
	battle.open(profile, n)
	for team in 4:
		var point := Vector2(-25, 0).rotated(team * PI * 0.5)
		var tower := battle._add({"code": "WLBR", "family": -1, "tier": 3, "point": [snappedf(point.x, 0.01), snappedf(point.y, 0.01)]}, team)
		tower.building = true
		tower.ranged = team % 2 == 0
		tower.reach = 9.0
		tower.radius = 2.0
		tower.siege = 0.5
		tower.damage = 12.0
		tower.max_hp = 900.0
		tower.hp = 900.0
		tower.flags.assign(["NoTarget", "NoAffect"])
	battle._widest = 2.0
	for wave in 4:
		for team in 4:
			var rows := _army(rng, 6, 1.0, team)
			var start: Array = battle.lanes[team][0]
			for row: Dictionary in rows: row.point = [float(start[0]) + rng.randf() * 6.0 - 3.0, float(start[1]) + rng.randf() * 6.0 - 3.0]
			battle.arrive(rows, team)
		for i in 40: battle.advance(0.25)
		battle.blast(wave, -1, 0.0, 0.0, 6.0, 30.0, 0.5)
		var changed: ELAutochessBattle.Fighter = battle.units[wave]
		changed.hp = maxf(1.0, changed.hp * 0.5)
		changed.damage += 3.0
		changed.focus = battle.units.back().id
		battle.change(changed)
	for i in 80: battle.advance(0.25)

func _compare(n: int, a: ELAutochessBattle, b: ELAutochessBattle) -> void:
	for i in mini(a.events.size(), b.events.size()):
		if var_to_str(_plain(a.events[i])) != var_to_str(_plain(b.events[i])):
			_fail("fight %d parts at event %d: %s / %s" % [n, i, a.events[i], b.events[i]])
			return
	if a.events.size() != b.events.size():
		_fail("fight %d: %d and %d events" % [n, a.events.size(), b.events.size()])
		return
	for key: String in ["time", "quiet", "finished", "winner", "deaths", "_ticks", "_next_id", "casts", "commanded"]:
		if str(a.get(key)) != str(b.get(key)): _fail("fight %d: %s %s / %s" % [n, key, a.get(key), b.get(key)])
	if a.rng.state != b.rng.state: _fail("fight %d: the random numbers part" % n)
	if a.units.size() != b.units.size():
		_fail("fight %d: %d and %d creatures" % [n, a.units.size(), b.units.size()])
		return
	for i in a.units.size():
		var u := a.units[i]
		var o := b.units[i]
		for key: String in ["id", "team", "code", "rank", "x", "y", "hp", "max_hp", "shield", "action", "moving", "dead", "dealt", "target", "action_target", "cooldown", "stunned",
				"death_time", "revived", "life", "haste", "lane", "step", "echo", "uid", "item"]:
			if typeof(u.get(key)) != typeof(o.get(key)) or u.get(key) != o.get(key):
				_fail("fight %d: creature %d (%s) %s %s / %s" % [n, u.id, u.code, key, u.get(key), o.get(key)])
				return
		if absf(angle_difference(u.facing, o.facing)) > 1e-6: _fail("fight %d: creature %d faces %f / %f" % [n, u.id, u.facing, o.facing])

func _plain(e: Dictionary) -> Dictionary:
	var result := {}
	var keys := e.keys()
	keys.sort()
	for key: Variant in keys: result[key] = Array(e[key], TYPE_NIL, "", null) if e[key] is Array else e[key]
	return result
