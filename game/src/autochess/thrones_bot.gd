class_name ELThronesBot
extends RefCounted
## The computer's play in Four Thrones. It knows what everybody can see: what
## stands on the field and in each barracks. It acts now and then, as a person
## would, and only through the orders of ELThronesWar.

const R := preload("res://src/autochess/thrones_rules.gd")
## Seconds between two thoughts. Never quite the same: waves come as regularly as
## a clock, and whoever always thought at the same moment of one had an edge.
const THINK := [1.8, 3.2]
## How each of them leans: to recruit (1) or to build places and towers, and how
## gladly it goes for the strongest player instead of the weakest.
const MANNERS := [
	{"room": 1.0, "tower": 0.7, "leader": 1.0, "keep": 0.0, "study": 1.0},
	{"room": 1.3, "tower": 0.5, "leader": 0.8, "keep": 0.0, "study": 0.85},
	{"room": 0.8, "tower": 1.2, "leader": 0.8, "keep": 20.0, "study": 1.0},
	{"room": 1.0, "tower": 0.9, "leader": 0.5, "keep": 0.0, "study": 1.2},
]

var war: ELThronesWar
var index := 0
var manner := {}
var wait := 0.0
## For measuring: a war without heroes.
var rides := true
## The start gifts it will take; the rest falls by lot.
var wishes: Array[String] = []
var _lot := RandomNumberGenerator.new()
var _looks := 0
var _look_wave := -1

func _init(of: ELThronesWar, player: int, style := -1) -> void:
	war = of
	index = player
	manner = MANNERS[posmod(style if style >= 0 else player, MANNERS.size())]
	_lot.seed = war.rng.seed * 31 + player
	wait = _lot.randf_range(0.5, 3.0)

func advance(delta: float) -> void:
	wait -= delta
	if wait > 0.0 or war.finished or not war.players[index].alive: return
	wait += _lot.randf_range(THINK[0], THINK[1])
	_wish()
	_defend()
	_aim()
	if rides: _ride()
	_equip()
	_muster()
	for n in 4:
		if not _spend(): break

## Takes its start gift: what it was told to, or any shown by its own lot.
func _wish() -> void:
	var p := war.players[index]
	if p.boons.size() >= R.BOONS_TAKEN: return
	for key in wishes: war.take_boon(index, key)
	var lot := RandomNumberGenerator.new()
	lot.seed = war.rng.seed * 7 + index + 1
	while p.boons.size() < R.BOONS_TAKEN:
		var left := p.offered.filter(func(key: String) -> bool: return key not in p.boons)
		war.take_boon(index, left[lot.randi_range(0, left.size() - 1)])

## How pressed a barracks is: enemies near it against its own.
func _pressure(barracks: int) -> float:
	var at := R.house_point(index, barracks)
	var foes := 0.0
	var friends := 0.0
	for u: ELAutochessBattle.Fighter in war.battle.units:
		if u.dead or u.building: continue
		var dx := u.x - float(at[0])
		var dy := u.y - float(at[1])
		if dx * dx + dy * dy > 24.0 * 24.0: continue
		if u.team == index: friends += sqrt(u.hp * u.damage)
		else: foes += sqrt(u.hp * u.damage)
	return foes - friends * 0.8

func _defend() -> void:
	var p := war.players[index]
	if p.mana < 1: return
	# A storm where most enemies stand round a building that is being hit.
	var best := Vector2.ZERO
	var most := 0
	var hurt: ELAutochessBattle.Fighter = null
	for u: ELAutochessBattle.Fighter in war.battle.units:
		if u.team != index or not u.building or u.dead or not war.busy(u.id): continue
		var count := 0
		var middle := Vector2.ZERO
		for o: ELAutochessBattle.Fighter in war.battle.units:
			if o.dead or o.building or o.team == index or war.battle._far(o, u) > 14.0: continue
			count += 1
			middle += o.pos
		if count > most:
			most = count
			best = middle / count
		if u.hp < u.max_hp * 0.45 and (u.id == p.castle or u.hp > u.max_hp * 0.15) and (hurt == null or u.id == p.castle): hurt = u
	if most >= 4 or (most >= 2 and p.mana >= war.most_mana(index)): war.storm(index, best.x, best.y)
	elif hurt != null and p.mana >= (1 if hurt.id == p.castle else 2): war.mend(index, hurt.id)

func _aim() -> void:
	var p := war.players[index]
	var best := p.goal
	var value := -INF
	var average := 0.0
	for other in R.SIDES: average += war.strength(other) / R.SIDES
	# Round the table from its own place: where two are alike, no seat may always
	# be the one that is picked.
	for turn in range(1, R.SIDES):
		var other := (index + turn) % R.SIDES
		if not war.players[other].alive: continue
		# The strongest must be stopped; the weakest falls soonest.
		var ahead := (war.strength(other) - average) / maxf(1.0, average)
		var score := ahead * (float(manner.leader) - 0.5) * 2.0
		if ahead > 0.2: score += 0.5
		if other == p.goal: score += 0.25
		if score > value:
			value = score
			best = other
	if best != p.goal: war.aim_middle(index, best)

func _ride() -> void:
	var p := war.players[index]
	for which in p.heroes.size():
		var hero := p.heroes[which]
		if hero.id < 0 and (hero.rest > 0.0 or p.gold < war.hero_price(index, hero)): continue
		if hero.id >= 0: continue
		var worst := R.MIDDLE
		var need := 60.0
		for barracks in R.BARRACKS:
			var pressure := _pressure(barracks)
			if p.houses[barracks].id >= 0 and pressure > need:
				need = pressure
				worst = barracks
		if need <= 60.0: worst = (which * 2 + war.wave / 3) % R.BARRACKS
		war.send_hero(index, which, worst)

func _equip() -> void:
	var p := war.players[index]
	if p.gifts.is_empty(): return
	var best := [0, -1, -1]
	var value := -INF
	for gift in p.gifts.size():
		var tier := ELAutochessArtifacts.tier(p.gifts[gift])
		for barracks in R.BARRACKS:
			var house := p.houses[barracks]
			if house.id < 0: continue
			for n in house.places.size():
				var place: ELThronesWar.Place = house.places[n]
				var score := sqrt(_power(place.line, place.copies)) * (1.0 + 0.2 * tier) * (1.0 if place.item.is_empty() else 0.12 * maxf(0.0, tier - ELAutochessArtifacts.tier(place.item)))
				if score > value:
					value = score
					best = [gift, barracks, n]
	if best[1] >= 0 and value > 0.0: war.take_gift(index, best[0], best[1], best[2])

## Brings the reserve into the barracks: what a person left there, or a line that
## gave way. Who is of no use is sold.
func _muster() -> void:
	var p := war.players[index]
	for n in p.reserve.size():
		var who: ELThronesWar.Place = p.reserve[n]
		if who == null: continue
		var best := [-1, -1]
		var value := 0.0
		for barracks in R.BARRACKS:
			var house := p.houses[barracks]
			if ELAutochessRules.is_wall(who.line):
				if house.id >= 0 and house.defenders.size() < R.DEFENDERS and _pressure(barracks) + 1000.0 > value:
					value = _pressure(barracks) + 1000.0
					best = [barracks, -1]
				continue
			if house.id < 0: continue
			var held := house.places.any(func(place: ELThronesWar.Place) -> bool: return place.line == who.line)
			if held or house.places.size() < house.room:
				var gain := _power(who.line, who.copies) * (1.3 if held else 1.0)
				if gain > value:
					value = gain
					best = [barracks, -1]
		if best[0] < 0 or not war.move(index, R.IN_RESERVE, n, best[0], best[1], who.line).is_empty(): war.sell(index, R.IN_RESERVE, n, who.line)

func _power(line: int, copies: int) -> float:
	return ELAutochessBot.power(war.profile, line, R.rank_of(copies)) * R.strength_of(copies)

## The best thing to buy now; false if nothing is worth it or it is saving.
func _spend() -> bool:
	var p := war.players[index]
	# A lambda only changes what it holds by reference.
	var pick := {"value": 0.0, "price": 0.0, "order": Callable()}
	var consider := func(score: float, cost: float, order: Callable) -> void:
		# Before the first wave it fills the barracks with what it can pay.
		if war.wave == 0 and cost > p.gold: return
		if score / maxf(1.0, cost) > float(pick.value): pick.merge({"value": score / maxf(1.0, cost), "price": cost, "order": order}, true)
	var weakest := 0
	for barracks in R.BARRACKS:
		if _strength(barracks) < _strength(weakest): weakest = barracks
	for slot in p.shop.size():
		var line := p.shop[slot]
		if line < 0: continue
		var cost := float(war.recruit_price(index, line))
		if ELAutochessRules.is_wall(line):
			for barracks in R.BARRACKS:
				if p.houses[barracks].id >= 0 and p.houses[barracks].defenders.size() < R.DEFENDERS and _pressure(barracks) > 40.0:
					consider.call(ELAutochessBot.power(war.profile, line, clampi(int(war.time / 300.0), 0, 2)) * 0.5 * float(manner.tower), cost, war.recruit.bind(index, slot, barracks))
			continue
		for barracks in R.BARRACKS:
			var house := p.houses[barracks]
			if house.id < 0: continue
			var lean := 3.0 if house.places.is_empty() else 1.15 if barracks == weakest else 1.0
			var own: ELThronesWar.Place = null
			var poorest := -1
			for n in house.places.size():
				var place: ELThronesWar.Place = house.places[n]
				if place.line == line: own = place
				if poorest < 0 or _power(place.line, place.copies) < _power(house.places[poorest].line, house.places[poorest].copies): poorest = n
			var fresh := _power(line, 1) * _company(house, line)
			if own != null:
				# Each copy is a step towards the next form, and worth more the
				# nearer that is.
				var gain := _step_up(line, own.copies)
				consider.call(gain * lean, cost, war.recruit.bind(index, slot, barracks))
			elif house.places.size() < house.room: consider.call(fresh * lean * 1.1, cost, war.recruit.bind(index, slot, barracks))
			elif poorest >= 0:
				# In place of the poorest, if the line will go further.
				var old: ELThronesWar.Place = house.places[poorest]
				if old.copies <= 3 and ELAutochessRules.tier(line) >= ELAutochessRules.tier(old.line) + 2:
					consider.call((fresh * 1.5 - _power(old.line, old.copies)) * lean, cost, war.recruit.bind(index, slot, barracks, poorest))
	for barracks in R.BARRACKS:
		var house := p.houses[barracks]
		if house.id < 0:
			if house.work == null: consider.call(140.0, float(R.REBUILD_PRICE), war.rebuild.bind(index, barracks))
			continue
		var room := war.place_price(index, barracks)
		if room > 0 and house.work == null and house.places.size() == house.room: consider.call(_strength(barracks) / maxf(1.0, house.places.size()) * 0.75 * float(manner.room), float(room), war.add_place.bind(index, barracks))
		var tower := war.tower_price(index, barracks)
		if tower > 0 and house.tower_work == null and (war.time > 150.0 or house.tower < 0): consider.call((70.0 + 25.0 * house.tower_level) * float(manner.tower) * (1.6 if _pressure(barracks) > 40.0 else 1.0), float(tower), war.improve_tower.bind(index, barracks))
	if rides and p.heroes.size() < R.HEROES_MOST and war.time > [100.0, 360.0][p.heroes.size()]:
		var name := p.leader
		if not p.heroes.is_empty():
			var names := R.heroes_of(war.profile, p.color).filter(func(n: String) -> bool: return n != p.heroes[0].name)
			name = names[war.wave % names.size()]
		consider.call(900.0, float(war.hire_price(index)), war.hire.bind(index, name))
	if p.queue.is_empty() and war.wave > 0: _study(consider)
	if _look_wave != war.wave:
		_look_wave = war.wave
		_looks = 0
	if float(pick.value) >= 0.25:
		if p.gold - float(manner.keep) < float(pick.price): return false
		return String((pick.order as Callable).call()).is_empty()
	if _looks < 3 and p.gold > 60.0 + war.refresh_price(index):
		_looks += 1
		return war.refresh(index).is_empty()
	return false

## What one more copy brings towards the next form.
func _step_up(line: int, copies: int) -> float:
	var goal := copies + 1
	for form: int in R.FORM_COPIES:
		if form > copies:
			goal = form
			break
	if copies >= int(R.FORM_COPIES[-1]): goal = copies + R.EXTRA_COPIES
	var left := goal - copies
	return (_power(line, goal) - _power(line, copies)) / left * (1.0 if left == 1 else 0.8 if left == 2 else 0.62)

## What the castle might learn. All of it grows with the army it serves.
func _study(consider: Callable) -> void:
	var p := war.players[index]
	var army := 0.0
	for barracks in R.BARRACKS: army += _strength(barracks)
	for what: String in R.research_of(p.color) + ["castle"]:
		var price := war.study_price(index, what)
		if price < 0: continue
		if what != "castle" and R.castle_needed(war.planned(index, what) + 1) > p.castle_level: continue
		var worth := 0.0
		match what:
			"blades", "vigour": worth = army * 0.08
			"armour": worth = army * 0.075
			"frenzy": worth = army * 0.06
			"gales": worth = army * 0.07
			"sap", "aegis": worth = army * 0.055
			"lore": worth = 14.0 * p.heroes.size()
			"trade": worth = 30.0 * clampf(1.0 - war.time / 900.0, 0.0, 1.0)
			"masonry": worth = 16.0 * float(manner.tower)
			"castle": worth = army * 0.09 + 12.0
		consider.call(worth * STUDIOUS * float(manner.study), float(price), war.study.bind(index, what))
## Its research against its recruits, set by wars between computers.
const STUDIOUS := 2.0

## A line is worth more where it completes an alliance.
func _company(house: ELThronesWar.House, line: int) -> float:
	var worth := 1.0
	for key: String in ELAutochessAlliances.traits(war.profile, line):
		var count := 0
		for place: ELThronesWar.Place in house.places:
			if key in ELAutochessAlliances.traits(war.profile, place.line): count += 1
		if ELAutochessAlliances.rank(key, count + 1) > ELAutochessAlliances.rank(key, count): worth *= 1.15
	return worth

func _strength(barracks: int) -> float:
	var total := 0.0
	for place: ELThronesWar.Place in war.players[index].houses[barracks].places: total += _power(place.line, place.copies)
	return total
