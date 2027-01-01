extends SceneTree
## Checks Four Thrones without its picture: orders and their prices, waves,
## ruins, heroes, gifts, spells, a castle's fall, and that the same war comes
## out of the C fight and the GDScript one.
##
##   godot --headless --path game --script ../tools/thrones_check.gd -- --el2="C:/Games/Etherlords II"

const R := preload("res://src/autochess/thrones_rules.gd")
var failures := 0
var profile := ELProfile.new()

func check(good: bool, what: String) -> void:
	if good: return
	failures += 1
	print("FAIL ", what)

func _initialize() -> void:
	var folder := ""
	var part := 0
	var parts := 1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--el2="): folder = arg.trim_prefix("--el2=")
		# --part=2/5 runs every fifth check, so that five can run at once.
		if arg.begins_with("--part="):
			part = int(arg.trim_prefix("--part=").get_slice("/", 0))
			parts = int(arg.get_slice("/", 1))
	if not profile.mount("el2", folder):
		printerr("Etherlords II is required: pass --el2=<folder>")
		quit(2)
		return
	var checks: Array[Callable] = [_check_start, _check_field, _check_orders, _check_reserve, _check_works, _check_outposts, _check_fatalist, _check_gifts, _check_fall, _check_same, _check_saved]
	for n in checks.size():
		if n % parts != part: continue
		var from := Time.get_ticks_msec()
		checks[n].call()
		print("%s: %.1f s" % [checks[n].get_method(), (Time.get_ticks_msec() - from) / 1000.0])
	print("thrones_check: %d failures" % failures)
	quit(1 if failures > 0 else 0)

func _war(seed_value: int) -> ELThronesWar:
	var war := ELThronesWar.new()
	war.begin(profile, seed_value, R.COLORS)
	# Wars start empty; most checks want two creatures in each barracks and a hero.
	for index in R.SIDES:
		var p := war.players[index]
		p.gold = 90.0
		war._hire(index, p.leader)
		var cheap := p.lines.filter(func(line: int) -> bool: return ELAutochessRules.tier(line) == 1 and not ELAutochessRules.is_wall(line))
		for barracks in R.BARRACKS:
			for n in 2:
				var place := ELThronesWar.Place.new()
				place.line = cheap[(n + barracks) % cheap.size()]
				place.copies = 1
				p.houses[barracks].places.append(place)
	return war

## Nobody owns anything at first, and the first gold fills the barracks.
func _check_start() -> void:
	for seed_value in range(1, 13):
		var war := ELThronesWar.new()
		war.begin(profile, seed_value, R.COLORS)
		for index in R.SIDES:
			var p := war.players[index]
			check(p.heroes.is_empty() and p.houses.all(func(h: ELThronesWar.House) -> bool: return h.places.is_empty()), "a war starts empty")
			check(p.leader in R.heroes_of(profile, p.color), "every side has a face")
			check(p.shop.all(func(line: int) -> bool: return not ELAutochessRules.is_wall(line) and ELAutochessRules.tier(line) <= 3), "the first look is no wall and nothing dear")
			var bought := 0
			for barracks in R.BARRACKS:
				if war.recruit(index, barracks, barracks).is_empty(): bought += 1
			check(bought == R.BARRACKS, "the first gold pays a creature for each barracks")
			check(war.hire_price(index) == R.HERO_PRICES[0], "the first hero has its price")
		check(not war.send_hero(0, 0, 1).is_empty(), "without a hero nobody rides out")
		if seed_value > 2: continue
		# Computers fill every barracks before the first wave.
		war = ELThronesWar.new()
		war.begin(profile, seed_value, R.COLORS)
		var bots := range(R.SIDES).map(func(index: int) -> ELThronesBot: return ELThronesBot.new(war, index))
		while war.wave == 0:
			for bot: ELThronesBot in bots: bot.advance(R.STEP)
			war.advance(R.STEP)
		for p: ELThronesWar.Player in war.players: check(p.houses.all(func(h: ELThronesWar.House) -> bool: return not h.places.is_empty()), "a computer leaves no barracks empty")

func _check_field() -> void:
	var roads := R.roads()
	check(roads.size() == R.SIDES * R.ROADS_EACH + R.SIDES * (R.SIDES - 1), "every road exists")
	var war := _war(1)
	for player in R.SIDES:
		for barracks in R.BARRACKS:
			var goal := R.neighbour(player, barracks) if barracks != R.MIDDLE else (player + 2) % R.SIDES
			var road := R.road(player, barracks, goal)
			check(war._goal_of(road) == goal, "road %d leads to player %d" % [road, goal])
			check(_apart(roads[road].back(), R.castle_point(goal)) < 9.1, "road %d ends at the castle" % road)
		for turn in range(1, R.SIDES):
			var other := (player + turn) % R.SIDES
			check(war._goal_of(R.onward(player, other)) == other, "the road from %d on to %d" % [player, other])
		check(R.heroes_of(profile, R.COLORS[player]).size() == 4, "four heroes of " + String(R.COLORS[player]))
		var walking := war.players[player].lines.filter(func(line: int) -> bool: return not ELAutochessRules.is_wall(line))
		check(walking.size() == R.LINES, "%s has %d walking lines" % [R.COLORS[player], walking.size()])
		check(walking.any(func(line: int) -> bool: return String(ELAutochessRules.family(line).role) == "Ranged" and ELAutochessRules.tier(line) <= 3), "%s has a cheaper shooter" % R.COLORS[player])

func _apart(a: Array, b: Array) -> float:
	return Vector2(a[0], a[1]).distance_to(Vector2(b[0], b[1]))

func _check_orders() -> void:
	var war := _war(2)
	var p := war.players[0]
	p.gold = 0.0
	check(not war.recruit(0, 0, 0).is_empty(), "nothing is bought without gold")
	check(not war.refresh(0).is_empty() and not war.add_place(0, 0).is_empty(), "nor another look or a place")
	p.gold = 5000.0
	var line: int = p.houses[0].places[0].line
	for copy in 8:
		p.shop[0] = line
		var before := p.gold
		check(war.recruit(0, 0, 0).is_empty(), "a copy is recruited")
		check(is_equal_approx(before - p.gold, war.recruit_price(0, line)), "for its price")
		check(p.shop[0] == -1 and not war.recruit(0, 0, 0).is_empty(), "an offer is bought once")
	check(p.houses[0].places[0].copies == 9 and p.houses[0].places.size() == 2, "copies share a place")
	check([1, 2, 3, 8, 9].map(R.rank_of) == [0, 0, 1, 1, 2], "three of a form make the next, as in Autochess")
	var other: int = p.lines.filter(func(l: int) -> bool: return not ELAutochessRules.is_wall(l) and p.houses[0].places.all(func(o: ELThronesWar.Place) -> bool: return o.line != l))[0]
	p.shop[1] = other
	check(war.recruit(0, 1, 0).is_empty() and p.houses[0].places.size() == 3, "another line takes a free place")
	var third: int = p.lines.filter(func(l: int) -> bool: return not ELAutochessRules.is_wall(l) and p.houses[0].places.all(func(o: ELThronesWar.Place) -> bool: return o.line != l))[0]
	p.shop[2] = third
	check(not war.recruit(0, 2, 0).is_empty(), "a full barracks takes nobody new")
	check(war.recruit(0, 2, 0, 2).is_empty() and p.houses[0].places[2].line == third, "but one can give way")
	check(war.add_place(0, 0).is_empty() and not war.add_place(0, 0).is_empty() and p.houses[0].room == R.PLACES_AT_START, "a place takes its time")
	_finish(war, 0)
	check(war.add_place(0, 0).is_empty(), "and then there is room for another")
	_finish(war, 0)
	check(p.houses[0].room == R.MAX_PLACES and not war.add_place(0, 0).is_empty(), "places up to the limit")
	p.gifts.assign(["%s" % ELAutochessArtifacts.RULES.keys()[0]])
	check(war.take_gift(0, 0, 0, 0).is_empty() and not p.houses[0].places[0].item.is_empty() and p.gifts.is_empty(), "a gift goes to a place")
	# The wave brings what the barracks holds: the third form, with its gift.
	while p.houses[0].sent < 1: war.advance(R.STEP)
	check(war.players[0].houses.map(func(h: ELThronesWar.House) -> int: return h.sent) == [1, 1, 0], "each barracks sends by its own clock")
	var sent := war.battle.units.filter(func(u: ELAutochessBattle.Fighter) -> bool: return u.team == 0 and not u.building and u.lane == R.road(0, 0, p.goal))
	check(sent.size() == 3, "three places send three creatures, not %d" % sent.size())
	check(sent.any(func(u: ELAutochessBattle.Fighter) -> bool: return u.code == ELAutochessRules.form(line, 2)), "nine copies send the third form")
	# Heroes.
	p.gold = 1000.0
	check(war.send_hero(0, 0, 1).is_empty() and p.heroes[0].id >= 0, "a hero rides out")
	check(p.gold == 1000.0, "the first ride is free")
	var hero := war.battle.unit(p.heroes[0].id)
	check(hero.siege == float(R.HERO.siege) and not hero.ability.is_empty(), "a hero has an ability and spares buildings")
	check(war.send_hero(0, 0, 0).is_empty() and hero.lane == R.road(0, 0, p.goal), "a hero changes its road")
	var start := hero.pos
	for n in 20: war.advance(R.STEP)
	hero = war.battle.unit(p.heroes[0].id)
	check(hero != null and hero.pos.distance_to(start) > 5.0, "and rides along it")
	hero.hp = 0.5
	war.battle.change(hero)
	war.battle.blast(1, war.players[1].castle, hero.x, hero.y, 3.0, 500.0, 0.0)
	war.advance(R.STEP)
	check(p.heroes[0].id == -1 and p.heroes[0].rest > 0.0 and not war.send_hero(0, 0, 0).is_empty(), "a fallen hero rests")
	check(war.hire(0, p.heroes[0].name) != "" and war.hire(0, R.heroes_of(profile, "Red").filter(func(n: String) -> bool: return n != p.heroes[0].name)[0]).is_empty(), "a second hero is another one")
	# The castle's spells.
	p.mana = 2
	check(not war.storm(0, 60.0, 0.0).is_empty(), "no storm far from home")
	var tower := war.battle.unit(p.houses[1].tower)
	tower.hp = tower.max_hp * 0.3
	war.battle.change(tower)
	check(war.mend(0, tower.id).is_empty() and tower.hp > tower.max_hp * 0.5 and p.mana == 1, "mending a tower")
	check(war.storm(0, -50.0, 0.0).is_empty() and p.mana == 0 and not war.storm(0, -50.0, 0.0).is_empty(), "a storm takes mana")
	for level in 2:
		check(war.improve_tower(0, 1).is_empty() and not war.improve_tower(0, 1).is_empty(), "a tower is raised once at a time")
		_finish(war, 0)
	check(p.houses[1].tower_level == 2 and not war.improve_tower(0, 1).is_empty(), "a tower has three levels")
	check(not war.aim_middle(0, 0).is_empty() and war.aim_middle(0, 3).is_empty() and p.goal == 3, "the middle marches where it is sent")

## Ends at once whatever a player is having made, one thing after another.
func _finish(war: ELThronesWar, index: int) -> void:
	var p := war.players[index]
	for turn in 12:
		if not p.queue.is_empty(): p.queue[0].left = R.STEP
		for house: ELThronesWar.House in p.houses:
			if house.work != null: house.work.left = R.STEP
			if house.tower_work != null: house.tower_work.left = R.STEP
		war._work(index)

## Research and building cost gold and time, wait their turn, and can be called
## off; every research does what its text says, for those in the field too.
func _check_works() -> void:
	var war := _war(2)
	var p := war.players[0]
	p.gold = 0.0
	check(not war.study(0, "blades").is_empty(), "nothing is learnt without gold")
	p.gold = 9000.0
	check(not war.study(0, "gales").is_empty() and not war.study(0, "nonsense").is_empty(), "nor what another race knows")
	var ready := []
	war.done.connect(func(index: int, what: String, _barracks: int) -> void: ready.append([index, what]))
	check(war.study(0, "blades").is_empty() and p.gold == 9000.0 - R.RESEARCH.blades.price, "a research has its price")
	check(war.study(0, "blades").is_empty() and not war.study(0, "blades").is_empty(), "the third level needs a greater castle")
	check(war.study(0, "castle").is_empty() and war.study(0, "blades").is_empty() and p.queue.size() == 4, "which may be ordered before it")
	check(war.study(0, "lore").is_empty() and not war.study(0, "trade").is_empty(), "the list has an end")
	check(war.call_off(0, -1, 2).is_empty() and p.queue.map(func(w: ELThronesWar.Work) -> String: return w.what) == ["blades", "blades", "lore"], "with the castle goes what needs it")
	check(war.call_off(0, -1, 0).is_empty() and war.call_off(0, -1, 0).is_empty() and p.queue.is_empty() and p.gold == 9000.0, "what is called off is paid back")
	check(not war.call_off(0, -1, 0).is_empty() and not war.call_off(0, 1, 0).is_empty() and not war.call_off(0, 9, 0).is_empty(), "nothing can be called off where nothing is made")
	war.study(0, "blades")
	for n in roundi(float(R.RESEARCH.blades.seconds) / R.STEP) - 1: war._work(0)
	check(war.level_of(0, "blades") == 0, "it takes its seconds")
	war._work(0)
	check(war.level_of(0, "blades") == 1 and ready == [[0, "blades"]], "and then it is ready, and says so")
	for key: String in R.RESEARCH:
		var rule: Dictionary = R.RESEARCH[key]
		var index := R.COLORS.find(String(rule.get("color", "Red")))
		war = _war(2)
		p = war.players[index]
		p.boons.assign(["none"])
		war.send_hero(index, 0, 1)
		while p.houses[0].sent < 1: war.advance(R.STEP)
		var mine := func(u: ELAutochessBattle.Fighter) -> bool: return u.team == index and not u.building and not R.HEROES.has(u.code)
		var out: ELAutochessBattle.Fighter = war.battle.units.filter(func(u: ELAutochessBattle.Fighter) -> bool: return mine.call(u) and u.uid % 1000 < 100)[0]
		var hero := war.battle.unit(p.heroes[0].id)
		var castle := war.battle.unit(p.castle)
		var was := {"hp": out.max_hp, "damage": out.damage, "defense": out.defense, "interval": out.interval, "speed": out.speed, "regen": out.regen, "hero": hero.max_hp, "blow": hero.damage, "castle": castle.max_hp, "guns": castle.damage, "income": war.income(index)}
		p.gold = 9000.0
		check(war.study(index, key).is_empty(), key + " is ordered")
		_finish(war, index)
		var more := 1.0 + float(rule.get("more", 0.0))
		check(is_equal_approx(out.damage / was.damage, more if key == "blades" else 1.0), key + ": attack")
		check(absf(out.max_hp / was.hp - (more if key == "vigour" else 1.0)) < 0.001, key + ": health")
		check(is_equal_approx(out.defense - was.defense, float(rule.defense) if key == "armour" else 0.0), key + ": defense")
		check(is_equal_approx(was.interval / out.interval, more if key in ["frenzy", "gales"] else 1.0), key + ": pace of attack")
		check(is_equal_approx(out.speed / was.speed, more if key == "gales" else 1.0), key + ": walk")
		check(is_equal_approx(out.regen - was.regen, float(rule.regen) if key == "sap" else 0.0), key + ": healing")
		check(absf(hero.max_hp / was.hero - (more if key == "lore" else 1.0)) < 0.002 and absf(hero.damage / was.blow - (more if key == "lore" else 1.0)) < 0.002, key + ": heroes")
		check(absf(castle.max_hp / was.castle - (more if key == "masonry" else 1.0)) < 0.001 and is_equal_approx(castle.damage / was.guns, more if key == "masonry" else 1.0), key + ": the castle")
		check(is_equal_approx(war.income(index) - was.income, float(rule.income) if key == "trade" else 0.0), key + ": income")
		# Those who set out afterwards have as much as those who were out.
		var known := war.battle.units.size()
		war._send(index, 0)
		var after: ELAutochessBattle.Fighter = war.battle.units.slice(known).filter(func(u: ELAutochessBattle.Fighter) -> bool: return mine.call(u) and u.code == out.code)[0]
		check(absf(after.max_hp - out.max_hp) <= 2.0 and absf(after.damage - out.damage) < 0.02 and is_equal_approx(after.defense, out.defense) and absf(after.interval - out.interval) < 0.001 and absf(after.speed - out.speed) < 0.001 and is_equal_approx(after.regen, out.regen), key + ": the next wave has it too")
		check(is_equal_approx(after.shield - (0.0 if key != "aegis" else after.max_hp * float(rule.shield)), 0.0) or key != "aegis", key + ": shields")
		# Every level, in order, with the castle grown for it.
		p.gold = 99999.0
		for level in 2:
			war.study(index, "castle")
			_finish(war, index)
		for level in range(1, int(rule.levels)):
			check(war.study(index, key).is_empty(), "%s: level %d" % [key, level + 1])
			_finish(war, index)
		check(war.level_of(index, key) == int(rule.levels) and war.study_price(index, key) == -1 and not war.study(index, key).is_empty(), key + ": its last level")

## An outpost changes hands when it falls, and works for whoever holds it.
func _check_outposts() -> void:
	var war := _war(2)
	check(war.outposts.size() == 8 and war.outposts.all(func(o: ELThronesWar.Outpost) -> bool: return o.owner == R.PALE and o.id >= 0), "the Pale hold every outpost at first")
	for n in war.outposts.size():
		var post := war.outposts[n]
		var near := R.roads().any(func(road: Array) -> bool:
			for at in road.size() - 1:
				var spot := Geometry2D.get_closest_point_to_segment(Vector2(post.point[0], post.point[1]), Vector2(road[at][0], road[at][1]), Vector2(road[at + 1][0], road[at + 1][1]))
				if spot.distance_to(Vector2(post.point[0], post.point[1])) < 9.5: return true
			return false)
		check(near, "outpost %d lies on a road" % n)
	var mine: ELThronesWar.Outpost = war.outposts.filter(func(o: ELThronesWar.Outpost) -> bool: return o.kind == "mine")[0]
	var before := war.income(1)
	_raze(war, mine.id, 1)
	check(mine.owner == 1 and war.battle.unit(mine.id).team == 1 and is_equal_approx(war.income(1) - before, R.OUTPOSTS.mine.income), "a mine pays whoever brought it down")
	_raze(war, mine.id, 2)
	check(mine.owner == 2 and is_equal_approx(war.income(1), before), "and the next one who does")
	war._take(war.battle.unit(mine.id), R.PALE)
	check(mine.owner == R.PALE, "the Pale may take one back")
	_raze(war, mine.id, 2)
	var lair: ELThronesWar.Outpost = war.outposts.filter(func(o: ELThronesWar.Outpost) -> bool: return o.kind == "lair")[0]
	_raze(war, lair.id, 2)
	var known := war.battle.units.size()
	war._send(2, R.MIDDLE)
	check(war.battle.units.slice(known).filter(func(u: ELAutochessBattle.Fighter) -> bool: return u.team == 2 and u.creep).size() == 1, "a portal sends one of the Pale along")
	_raze(war, war.players[2].castle, 1)
	check(mine.owner == R.PALE and lair.owner == R.PALE, "the outposts of a fallen player go back to the Pale")

## Who is bought waits in the reserve, goes into a barracks, moves and is sold.
func _check_reserve() -> void:
	var war := ELThronesWar.new()
	war.begin(profile, 4, R.COLORS)
	var p := war.players[0]
	p.gold = 9000.0
	var walking := p.lines.filter(func(l: int) -> bool: return not ELAutochessRules.is_wall(l))
	var walls := p.lines.filter(func(l: int) -> bool: return ELAutochessRules.is_wall(l))
	var buy := func(line: int, where: int, at: int) -> String:
		p.shop[0] = line
		return war.recruit(0, 0, where, at)
	check(buy.call(walking[0], R.IN_RESERVE, -1).is_empty() and p.reserve[0].line == walking[0], "a bought creature waits in the reserve")
	check(p.houses.all(func(h: ELThronesWar.House) -> bool: return h.places.is_empty()), "and in no barracks")
	check(buy.call(walking[0], R.IN_RESERVE, 3).is_empty() and p.reserve[3] == null and p.reserve[0].copies == 2, "the next of its line joins it there by itself")
	check(war.move(0, -1, 0, 1, -1, walking[0]).is_empty() and p.reserve[0] == null and p.houses[1].places[0].copies == 2, "it goes into a barracks with its copies")
	p.houses[1].places[0].item = "HAST"
	check(war.move(0, 1, 0, 2, -1, walking[0]).is_empty() and p.houses[1].places.is_empty() and p.houses[2].places[0].copies == 2 and p.houses[2].places[0].item == "HAST", "and on to another barracks with its artifact")
	buy.call(walking[1], 1, -1)
	check(war.move(0, 2, 0, 1, 0, walking[0]).is_empty() and p.houses[1].places[0].line == walking[0] and p.houses[2].places[0].line == walking[1], "two barracks exchange creatures")
	buy.call(walking[2], 1, -1)
	check(war.move(0, 1, 0, 1, 1, walking[0]).is_empty() and p.houses[1].places[1].line == walking[0], "places of one barracks change")
	buy.call(walking[2], 2, -1)
	check(not war.move(0, 2, 0, 1, 0, walking[1]).is_empty(), "no barracks gets one line twice")
	check(war.move(0, 2, 1, 1, -1, walking[2]).is_empty() and p.houses[1].places.size() == 2 and p.houses[1].places[0].copies == 2, "a line joins its own")
	check(not war.move(0, 1, 0, 2, -1, walking[0]).is_empty(), "an order for somebody who has left is refused")
	var before := p.gold
	var price := war.sale_price(0, p.houses[1].places[0])
	check(price == floori(war.recruit_price(0, walking[2]) * 2 * R.SALE_SHARE) and war.sell(0, 1, 0, walking[2]).is_empty() and is_equal_approx(p.gold - before, price), "half the price comes back")
	check(p.houses[1].places.size() == 1, "and the place is free")
	for n in R.RESERVE: p.reserve[n] = null
	for n in R.RESERVE: buy.call(walking[n % walking.size()], -1, -1)
	before = p.gold
	p.reserve[0].line = walls[0]
	check(not buy.call(walking[0], -1, -1).is_empty() and p.gold == before and p.shop[0] == walking[0], "a full reserve takes nobody, nor the gold")
	check(buy.call(walking[1], -1, -1).is_empty() and p.reserve[1].copies == 2, "but for another of a line that waits there")
	check(not war.move(0, 1, 0, 2, 9, p.houses[1].places[0].line).is_empty() or p.houses[2].places.size() <= p.houses[2].room, "a barracks holds no more than it may")
	for n in R.RESERVE: p.reserve[n] = null
	if not walls.is_empty():
		check(buy.call(walls[0], -1, -1).is_empty() and war.move(0, -1, 0, 0, -1, walls[0]).is_empty() and p.houses[0].defenders.size() == 1 and p.houses[0].places.is_empty(), "a wall leaves the reserve to guard a barracks")
	for where: int in [-5, 3, 9]: check(not war.move(0, where, 0, 0, 0, 0).is_empty() and not war.sell(0, where, 0, 0).is_empty(), "no such barracks: %d" % where)
	check(not war.move(0, -1, 99, 0, 0, 0).is_empty() and not war.move(0, 1, -7, 0, 0, 0).is_empty(), "no such place")
	# The reserve sends nobody, and a computer clears what it finds there.
	p.reserve[0] = ELThronesWar.Place.new()
	p.reserve[0].line = walking[3]
	p.reserve[0].copies = 1
	var bot := ELThronesBot.new(war, 0)
	for n in 40: bot.advance(0.25)
	check(p.reserve.all(func(o: ELThronesWar.Place) -> bool: return o == null), "a computer leaves nobody waiting")

## The wheeler must arrive: its time runs in a fight, not on the road.
func _check_fatalist() -> void:
	var line := -1
	for l in ELAutochessRules.FAMILIES.size():
		if String((ELAutochessRules.stats(profile, ELAutochessRules.form(l, 0), ELAutochessRules.tier(l), 0, l).ability as Dictionary).get("kind", "")) == "fatalist": line = l
	check(line >= 0, "the wheeler is a Fatalist")
	var war := ELThronesWar.new()
	war.begin(profile, 9, R.COLORS)
	var p := war.players[0]
	p.gold = 9000.0
	p.shop[0] = line
	check(war.recruit(0, 0, 1).is_empty(), "the wheeler is recruited")
	# Nothing to strike at on its way.
	var posts := war.outposts.duplicate()
	war.outposts.clear()
	for post: ELThronesWar.Outpost in posts: war.battle.dismiss(war.battle.unit(post.id))
	while war.wave < 1: war.advance(R.STEP)
	var wheeler: ELAutochessBattle.Fighter = war.battle.units.filter(func(u: ELAutochessBattle.Fighter) -> bool: return u.team == 0 and u.family == line)[0]
	var from := Vector2(wheeler.x, wheeler.y)
	var patience := float(wheeler.ability.patience)
	for n in roundi(9.0 / R.STEP): war.advance(R.STEP)
	check(not wheeler.dead and from.distance_to(Vector2(wheeler.x, wheeler.y)) > 20.0, "it walks longer than its time and lives")
	# An enemy that never wounds it, beside it.
	var dummy := war.battle.raise(2, "castle")
	dummy.x = wheeler.x + wheeler.radius + 1.0
	dummy.y = wheeler.y
	dummy.radius = 0.6
	dummy.max_hp = 1e7
	dummy.hp = 1e7
	dummy.damage = 0.0
	dummy.interval = 1e6
	dummy.speed = 0.0
	war.battle.enlist(dummy)
	var lived := 0.0
	check(wheeler.pos.distance_to(Vector2.ZERO) < 40.0, "far from any tower")
	while not wheeler.dead and lived < 40.0:
		war.advance(R.STEP)
		lived += R.STEP
	check(wheeler.dead and lived >= patience and lived < patience + 4.0, "unhurt in a fight it falls after %.1f s, not %.1f" % [patience, lived])

## Every start gift does what its text says.
func _check_gifts() -> void:
	for key: String in R.BOONS:
		var color := String(R.BOONS[key].get("color", "Green"))
		# The text names the same numbers as the rule.
		for number: String in ["more", "off", "walk", "regen", "share"]:
			if R.BOONS[key].has(number): check(String(R.BOONS[key].help).contains(("%s%%" % snappedf(float(R.BOONS[key][number]) * 100.0, 0.1)).replace(".0%", "%")), key + ": its text and its " + number)
		var index := R.COLORS.find(color)
		var plain := _war(5)
		var war := _war(5)
		war.battle.native = false
		plain.battle.native = false
		for w: ELThronesWar in [plain, war]:
			# Every line once, so that a flying one is always there, and a wall.
			w.players[index].boons.assign(["none", "nothing"])
		war.players[index].boons.clear()
		war.players[index].offered.assign([key])
		check(war.take_boon(index, key).is_empty() and not war.take_boon(index, key).is_empty(), key + " is taken once")
		# Nothing else comes by lot.
		war.players[index].boons.append("none")
		var p := war.players[index]
		var o := plain.players[index]
		var line: int = p.lines.filter(func(l: int) -> bool: return ELAutochessRules.tier(l) == 2)[0]
		match key:
			"levies": check(war.recruit_price(index, line) == roundi(plain.recruit_price(index, line) * (1.0 - R.BOONS.levies.off)), key)
			"firstborn":
				check(p.houses.all(func(h: ELThronesWar.House) -> bool: return h.places[0].copies == 3 and h.places[1].copies == 1), key)
				# Taken before anything was bought, it waits for the first one.
				var fresh := ELThronesWar.new()
				fresh.begin(profile, 5, R.COLORS)
				fresh.players[index].offered.assign([key])
				fresh.take_boon(index, key)
				fresh.players[index].gold = 500.0
				for slot in 2:
					fresh.players[index].shop[slot] = fresh.players[index].lines.filter(func(l: int) -> bool: return not ELAutochessRules.is_wall(l))[slot]
					fresh.recruit(index, slot, 1)
				check(fresh.players[index].houses[1].places[0].copies == 3 and fresh.players[index].houses[1].places[1].copies == 1, key + " later")
			"companion":
				var ridden := ELThronesWar.Hero.new()
				ridden.rides = 3
				ridden.level = 4
				check(war.hero_price(index, ridden) == R.HERO_PRICE * 4 / 2 and plain.hero_price(index, ridden) == R.HERO_PRICE * 4, key)
				check(war.hire_price(index) == R.HERO_PRICES[1], key + ": the second hero costs the same")
				p.heroes.clear()
				p.gold = 0.0
				check(war.hire(index, p.leader).is_empty() and p.gold == 0.0 and p.heroes.size() == 1, key + ": the first is free")
			"traders":
				p.gold = 100.0
				check(p.shop.size() == R.BOONS.traders.slots and o.shop.size() == R.SHOP_SLOTS and war.refresh(index).is_empty() and p.shop.size() == R.BOONS.traders.slots and p.gold == 100.0 - war.refresh_price(index) and war.refresh_price(index) == roundi(R.REFRESH_PRICE * (1.0 - R.BOONS.traders.off)), key)
			"halls": check(war.place_price(index, 0) == roundi(plain.place_price(index, 0) * (1.0 - R.BOONS.halls.off)), key)
			"masons": check(war.battle.unit(p.castle).max_hp == plain.battle.unit(o.castle).max_hp * (1.0 + R.BOONS.masons.more) and war.battle.unit(p.houses[0].tower).hp == R.TOWER.health * (1.0 + R.BOONS.masons.more), key)
			"storms": check(war.most_mana(index) == 3, key)
			"regrowth":
				p.houses[1].id = -1
				p.houses[1].lost_at = -50.0
				war._regrow()
				check(p.houses[1].id >= 0, key)
		for w: ELThronesWar in [plain, war]:
			if key == "horde": for house: ELThronesWar.House in w.players[index].houses: house.sent = int(R.BOONS.horde.waves) - 1
			if key == "wings": w.players[index].houses[0].places[0].line = w.players[index].lines.filter(func(l: int) -> bool: return "flyers" in ELAutochessAlliances.traits(profile, l))[0]
			w.wave_left = R.STEP
			for side: ELThronesWar.Player in w.players:
				for house: ELThronesWar.House in side.houses: house.send_left = R.STEP
			w.players[index].gold = 0.0
			w._step()
		var mine := war.battle.units.filter(func(u: ELAutochessBattle.Fighter) -> bool: return u.team == index and not u.building)
		var theirs := plain.battle.units.filter(func(u: ELAutochessBattle.Fighter) -> bool: return u.team == index and not u.building)
		if key == "horde":
			check(mine.size() == theirs.size() * 2, key)
			continue
		check(mine.size() == theirs.size() and not mine.is_empty(), key + ": as many creatures as before")
		for n in mini(mine.size(), theirs.size()):
			var u: ELAutochessBattle.Fighter = mine[n]
			var v: ELAutochessBattle.Fighter = theirs[n]
			var more := 1.0 + float(R.BOONS[key].more) if (key == "wings" and u.flies) or (key == "vanguard" and u.lane == R.road(index, R.MIDDLE, p.goal)) else 1.0
			if key != "firstborn": check(absf(u.max_hp - v.max_hp * more) <= 1.2 and absf(u.damage - v.damage * more) < 0.01, key + ": health and attack")
			if key == "firstborn": continue
			check(is_equal_approx(v.interval / u.interval, 1.0 + R.BOONS.fury.more if key == "fury" else 1.0 + R.BOONS.tailwind.more if key == "tailwind" else 1.0), key + ": pace of attack")
			check(is_equal_approx(u.speed / v.speed, 1.0 + R.BOONS.tailwind.walk if key == "tailwind" else 1.0), key + ": walk")
			check(is_equal_approx(u.siege, 1.0 + R.BOONS.rams.more if key == "rams" else 1.0), key + ": damage to buildings")
			check(is_equal_approx(u.defense - v.defense, R.BOONS.plating.defense if key == "plating" else 0.0), key + ": defense")
			check(is_equal_approx(u.regen - v.regen, R.BOONS.roots.regen if key == "roots" else 0.0), key + ": healing")
		if key in ["treasury", "plunder", "salvage", "sages"]:
			for w: ELThronesWar in [plain, war]:
				w.players[index].gold = 0.0
				var victim: ELAutochessBattle.Fighter = w.battle.units.filter(func(u: ELAutochessBattle.Fighter) -> bool: return not u.building and u.family >= 0 and (u.team == index) == (key == "salvage"))[0]
				w._pay(index if key != "salvage" else -1, w.battle.unit(w.players[index].castle), victim)
				if key == "salvage": w._bury(victim)
				if key == "sages":
					w.send_hero(index, 0, 0)
					w.battle.unit(w.players[index].heroes[0].id).x = victim.x
					w.battle.unit(w.players[index].heroes[0].id).y = victim.y
					w._pay(index, w.battle.unit(w.players[index].castle), victim)
				if key == "treasury": for turn in 40: w._step()
			match key:
				"plunder": check(is_equal_approx(p.gold, o.gold * (1.0 + R.BOONS.plunder.more)) and o.gold > 0.0, key)
				"salvage": check(p.gold > 0.0 and o.gold == 0.0, key)
				"sages": check(is_equal_approx(p.heroes[0].xp, o.heroes[0].xp * (1.0 + R.BOONS.sages.more)) and o.heroes[0].xp > 0.0, key)
				"treasury": check(p.gold > o.gold and absf(p.gold - o.gold - 40.0 * R.STEP * R.INCOME * R.BOONS.treasury.more) < 0.2, key)

## Brings a building down by the storm of somebody else.
func _raze(war: ELThronesWar, id: int, by: int) -> void:
	var u := war.battle.unit(id)
	u.hp = 0.5
	u.defense = 0.0
	war.battle.change(u)
	var foe := war.battle.raise(by, "tower")
	foe.x = u.x
	foe.y = u.y
	foe.building = true
	foe.ranged = true
	foe.wall = true
	foe.reach = 4.0
	foe.max_hp = 1e6
	foe.hp = 1e6
	foe.damage = 50.0
	foe.interval = 0.3
	foe.focus = id
	war.battle.enlist(foe)
	for n in 40:
		war.advance(R.STEP)
		if war.battle.unit(id) == null or war.battle.unit(id).dead: break
	war.battle.dismiss(foe)

func _check_fall() -> void:
	var war := _war(3)
	var p := war.players[2]
	p.gold = 0.0
	_raze(war, p.houses[0].id, 1)
	check(p.houses[0].id == -1 and p.gold >= R.LOSS_GOLD, "a lost barracks is a ruin, and pays")
	p.gold = 0.0
	check(not war.rebuild(2, 0).is_empty(), "rebuilding costs")
	p.gold = 1000.0
	check(war.rebuild(2, 0).is_empty() and p.houses[0].id < 0, "rebuilding takes its time")
	_finish(war, 2)
	check(p.houses[0].id >= 0, "ruins are rebuilt")
	_raze(war, p.castle, 1)
	check(not p.alive and not war.finished, "a player without a castle is out")
	check(war.battle.units.all(func(u: ELAutochessBattle.Fighter) -> bool: return u.team != 2 or u.dead), "with all its creatures")
	check(war.players[0].goal != 2, "nobody marches on the fallen")
	check(not war.recruit(2, 0, 0).is_empty(), "and gives no more orders")
	_raze(war, war.players[1].castle, 0)
	_raze(war, war.players[3].castle, 0)
	check(war.finished and war.winner == 0, "the last castle standing wins")
	# Nobody attacks, yet the late fire ends the war, the weakest first.
	war = _war(6)
	for player in R.SIDES: war.players[player].houses.map(func(h: ELThronesWar.House) -> void: h.places.resize(2 if player == 3 else 1))
	war.time = R.BLAZE
	for u: ELAutochessBattle.Fighter in war.battle.units:
		if u.building and u.id in war.players.map(func(o: ELThronesWar.Player) -> int: return o.castle):
			u.defense = 0.0
			u.hp = 10.0
			war.battle.change(u)
	var strongest := war._strongest()
	war._fall_dusk()
	check(war.finished and war.winner >= 0 and war.players.filter(func(o: ELThronesWar.Player) -> bool: return o.alive).size() == 1, "castles burn down until one stands")
	check(war.winner == strongest, "and it is the strongest")

func _check_same() -> void:
	if not ELAutochessBattle.has_library():
		print("no C library here: nothing to compare")
		return
	var wars: Array[ELThronesWar] = [_war(4), _war(4)]
	wars[1].battle.native = false
	var bots := wars.map(func(war: ELThronesWar) -> Array: return range(R.SIDES).map(func(index: int) -> ELThronesBot: return ELThronesBot.new(war, index)))
	for step in 4 * 150:
		for n in 2:
			for bot: ELThronesBot in bots[n]: bot.advance(R.STEP)
			wars[n].advance(R.STEP)
		if step == 400:
			for war in wars: war._fall(3, 0)
		if _digest(wars[0]) != _digest(wars[1]):
			check(false, "both versions play the same war (apart after %.2f s)" % wars[0].time)
			return

func _digest(war: ELThronesWar) -> int:
	var all := []
	for u: ELAutochessBattle.Fighter in war.battle.units: all.append_array([u.id, u.team, u.x, u.y, u.hp, u.lane, u.step, u.dead])
	for p: ELThronesWar.Player in war.players: all.append_array([p.gold, p.kills, p.earned])
	return hash(all)

## A war left and continued is the same war, also afterwards.
func _check_saved() -> void:
	var path := "user://thrones-check.json"
	var game := ELThronesGame.new()
	game.save_path = path
	game.begin(profile, 77, "Fiona")
	check(game.war.players[game.me].color == "Green", "the hero decides the race")
	var colors := {}
	for p: ELThronesWar.Player in game.war.players: colors[p.color] = true
	check(colors.size() == R.SIDES, "every race is in the war once")
	var shown := game.war.players[game.me].offered
	var others := R.boons_of("Green").filter(func(key: String) -> bool: return key not in shown)
	check(shown.size() == R.BOONS_SHOWN and others.size() == 5 and shown.all(func(key: String) -> bool: return shown.count(key) == 1), "six different gifts are shown")
	check(not game.order("take_boon", [others[0]]).is_empty(), "a gift that is not shown is refused")
	check(not game.order("say_ready").is_empty(), "nobody is ready without gifts")
	check(game.order("take_boon", [shown[3]]).is_empty(), "a gift is taken")
	check(not game.order("take_boon", [shown[3]]).is_empty() and not game.order("say_ready").is_empty(), "the same one is not taken twice, and one is not enough")
	check(game.order("take_boon", [shown[5]]).is_empty(), "a second gift is taken")
	check(not game.order("take_boon", [shown[2]]).is_empty(), "a third gift is refused")
	check(game.order("hire", ["Fiona"]).is_empty(), "a hero is hired")
	game.advance(60.0)
	check(game.steps == 0 and not game.begun(), "the war waits for its player")
	# Left before it began, it is as it was, and still waits.
	check(game.save(), "a war that has not begun is saved")
	var early := ELThronesGame.new()
	early.save_path = path
	check(early.load_saved(profile), "and read")
	while early.replaying(): if not early.replay(50): break
	check(not early.begun() and early.war.players[early.me].boons == game.war.players[game.me].boons and _digest(early.war) == _digest(game.war), "and waits again with the same gifts and hero")
	check(game.order("say_ready").is_empty() and game.begun(), "ready, and it begins: computers are not waited for")
	var bought := 0
	for second in 300:
		game.advance(0.5)
		game.advance(0.5)
		for slot in R.SHOP_SLOTS:
			if second % 3 == 0 and game.order("recruit", [slot, slot % 3, -1]).is_empty(): bought += 1
		if second == 40: check(game.order("send_hero", [0, 1]).is_empty(), "the hero rides out")
		if second % 50 == 49: game.order("storm", [0.0, 30.0])
	check(bought >= 5, "creatures are bought: %d" % bought)
	check(game.save(), "the war is saved")
	check(int(ELThronesGame.saved(path).get("wave", 0)) == game.war.wave, "the save tells its wave")
	var again := ELThronesGame.new()
	again.save_path = path
	check(again.load_saved(profile), "the save is read")
	var same := true
	while again.replaying() and same: same = again.replay(50)
	check(same and _digest(again.war) == _digest(game.war), "the continued war is the war that was left")
	for n in 120:
		game.advance(0.25)
		again.advance(0.25)
	check(_digest(again.war) == _digest(game.war), "and goes on the same way")
	var row := ELThronesGame.saved(path)
	row.mark = "another"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(row, "", false, true))
	file.close()
	var wrong := ELThronesGame.new()
	wrong.save_path = path
	wrong.load_saved(profile)
	same = true
	while wrong.replaying() and same: same = wrong.replay(50)
	check(not same, "a war that comes out differently is noticed")
	ELThronesGame.delete_save(path)
	check(ELThronesGame.saved(path).is_empty(), "the save is gone")
