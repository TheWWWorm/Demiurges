class_name ELThronesWar
extends RefCounted
## A game of Four Thrones without its picture: four castles, their barracks,
## towers, waves, gold and heroes round one endless ELAutochessBattle. Players
## act through recruit, refresh, add_place and the like, each of which returns
## "" or why it cannot be done. Every chance comes from `rng`, and time goes in
## whole steps, so the same orders give the same war on every machine.

signal changed(player: int)
## Something that took time is ready: see Work.
signal done(player: int, what: String, barracks: int)
## Gold came in beside the steady income; `who` fell for it (-1: nobody).
signal paid(player: int, amount: float, who: int)

const R := preload("res://src/autochess/thrones_rules.gd")

class Place:
	var line := -1
	var copies := 0
	var item := ""

## Something that takes time: a research or "castle" in the castle, "house" or
## "rebuild" in a barracks, "tower" in a tower.
class Work:
	var what := ""
	var left := 0.0
	var total := 1.0
	var paid := 0

class Outpost:
	var kind := ""
	var id := -1
	var owner := R.PALE
	var point := []

class House:
	## Barracks: its building and tower in the fight (-1: in ruins).
	var id := -1
	var tower := -1
	var tower_level := 0
	var places: Array = []
	var room := R.PLACES_AT_START
	## Seconds until it sends its creatures, and how often it has.
	var send_left := 0.0
	var sent := 0
	## What is being built on the barracks and on its tower.
	var work: Work
	var tower_work: Work
	## Walls and other bought defenders, by id.
	var defenders: Array[int] = []
	var lost_at := -1.0
	## Whether the gift of the firstborn has been used here.
	var eldest := false

class Hero:
	var name := ""
	var id := -1
	var level := 1
	var xp := 0.0
	var rest := 0.0
	## How often it has ridden out; the first time is free.
	var rides := 0
	var barracks := R.MIDDLE
	var goal := -1

class Player:
	var color := ""
	## The hero the player came with: the face of the side, hired like any other.
	var leader := ""
	var gold := float(R.START_GOLD)
	var castle := -1
	var houses: Array[House] = []
	var shop: Array[int] = []
	## Bought and not yet in a barracks: a Place or null for each slot.
	var reserve: Array = []
	func _init() -> void: reserve.resize(R.RESERVE)
	## The lines that serve this player in this war.
	var lines: Array[int] = []
	var gifts: Array[String] = []
	## The start gifts shown and taken (ELThronesRules.BOONS).
	var offered: Array[String] = []
	var boons: Array[String] = []
	## This person has done what they wanted before the war.
	var ready := false
	var heroes: Array[Hero] = []
	## Levels of research by name, the castle's own level, and what it works on:
	## the first of these is under way, the others wait.
	var research := {}
	var castle_level := 0
	var queue: Array[Work] = []
	var mana := 1
	var mana_left := R.MANA_SECONDS
	## The player the middle marches on.
	var goal := 0
	var alive := true
	var fell_at := -1.0
	## Brought down by the late fire, not by an enemy.
	var burnt := false
	var earned := 0.0
	var kills := 0
	var lost := 0
	var rebuilt := 0

var profile: ELProfile
var battle: ELAutochessBattle
var rng := RandomNumberGenerator.new()
## How long each Fatalist has fought without a wound, by its number.
var _unhurt := {}
var players: Array[Player] = []
var time := 0.0
var wave := 0
var wave_left := R.FIRST_WAVE
var winner := -1
var finished := false
var outposts: Array[Outpost] = []
## Who holds the Heart of Ether (-1: nobody).
var heart := -1
## The fight's events since somebody last took them, for a picture.
var fresh: Array[Dictionary] = []
var keep_events := false
## What each creature in the fight is worth to its killer.
var _bounties := {}
var _dusk := 0
var _left := 0.0

func begin(data: ELProfile, seed_value: int, colors: Array, hero_names: Array = []) -> void:
	profile = data
	rng.seed = seed_value
	battle = ELAutochessBattle.new()
	battle.bounds = R.BOUNDS
	battle.sight = R.SIGHT
	battle.span = R.SPAN
	battle.lanes = R.roads()
	battle.endless = true
	battle.route_limit = 12
	battle.open(profile, seed_value * 31 + 7)
	players.clear()
	outposts.clear()
	for index in R.SIDES:
		var p := Player.new()
		p.color = String(colors[index])
		p.goal = (index + 2) % R.SIDES
		p.lines = _muster(p.color)
		p.castle = _build(index, "castle", R.CASTLE, R.castle_point(index), true).id
		for barracks in R.BARRACKS:
			var house := House.new()
			house.id = _build(index, "barracks", R.HOUSE, R.house_point(index, barracks), false).id
			house.tower = _build(index, "tower", R.TOWER, R.tower_point(index, barracks), true).id
			house.send_left = R.FIRST_WAVE + R.SEND_LATER[barracks]
			p.houses.append(house)
		players.append(p)
		var names := R.heroes_of(profile, p.color)
		var chosen := String(hero_names[index]) if index < hero_names.size() else ""
		if not names.is_empty(): p.leader = chosen if chosen in names else names[rng.randi_range(0, names.size() - 1)]
		_fill_shop(index)
		p.offered = _offer_boons(p.color, seed_value * 13 + index)
	for row: Array in R.outposts():
		var post := Outpost.new()
		post.kind = row[0]
		post.point = row[1]
		post.id = _build(R.PALE, post.kind, R.OUTPOSTS[post.kind], post.point, post.kind == "watch").id
		outposts.append(post)
	_settle([])

## Four start gifts by a lot of their own, so that they change nothing else.
static func _offer_boons(color: String, number: int) -> Array[String]:
	var lot := RandomNumberGenerator.new()
	lot.seed = number
	var left := R.boons_of(color)
	var found: Array[String] = []
	while found.size() < R.BOONS_SHOWN and not left.is_empty(): found.append(left.pop_at(lot.randi_range(0, left.size() - 1)))
	return found

## The same number of walking lines for every race, so that copies come equally
## often: a race with more of them brings a different choice to each war. Its
## cheapest shooter always comes, and so do its walls.
func _muster(color: String) -> Array[int]:
	var all := R.lines_of(color)
	var walking := all.filter(func(line: int) -> bool: return not ELAutochessRules.is_wall(line))
	var shooter := -1
	for line: int in walking:
		if String(ELAutochessRules.family(line).role) == "Ranged" and (shooter < 0 or ELAutochessRules.tier(line) < ELAutochessRules.tier(shooter)): shooter = line
	while walking.size() > R.LINES:
		# The price with the most lines gives one up.
		var counts := {}
		for line: int in walking: counts[ELAutochessRules.tier(line)] = int(counts.get(ELAutochessRules.tier(line), 0)) + 1
		var most := 0
		for tier: int in counts: most = maxi(most, int(counts[tier]))
		var spare := walking.filter(func(line: int) -> bool: return int(counts[ELAutochessRules.tier(line)]) == most and line != shooter)
		walking.erase(spare[rng.randi_range(0, spare.size() - 1)])
	var found: Array[int] = []
	for line: int in all:
		if line in walking or ELAutochessRules.is_wall(line): found.append(line)
	return found

## ------------------------------------------------------------------ time

func advance(delta: float) -> bool:
	_left += delta
	while _left >= R.STEP and not finished:
		_left -= R.STEP
		_step()
	return finished

## Whether a player has a start gift, and one of its numbers.
func has_boon(index: int, key: String) -> bool:
	return index >= 0 and index < players.size() and key in players[index].boons

func _boon(index: int, key: String, number: String, without := 0.0) -> float:
	return float(R.BOONS[key][number]) if has_boon(index, key) else without

func _step() -> void:
	time += R.STEP
	battle.advance(R.STEP)
	var events := battle.events
	battle.events = []
	_settle(events)
	if finished: return
	_watch_fatalists()
	wave_left -= R.STEP
	if wave_left <= 0.0:
		wave_left += R.WAVE_SECONDS
		_begin_wave()
	# Who comes first strikes first where two meet at once, so they take turns.
	for first in R.SIDES:
		var index := (first + wave) % R.SIDES
		if not players[index].alive: continue
		for barracks in R.BARRACKS:
			var house := players[index].houses[barracks]
			house.send_left -= R.STEP
			if house.send_left > 0.0: continue
			house.send_left += R.WAVE_SECONDS
			house.sent += 1
			_send(index, barracks)
		_work(index)
	for index in R.SIDES:
		var p := players[index]
		if not p.alive: continue
		p.gold += income(index) * R.STEP
		if p.mana < most_mana(index):
			p.mana_left -= R.STEP * _boon(index, "storms", "times", 1.0)
			if p.mana_left <= 0.0:
				p.mana += 1
				p.mana_left = R.MANA_SECONDS
		for hero: Hero in p.heroes:
			if hero.id < 0 and hero.rest > 0.0: hero.rest = maxf(0.0, hero.rest - R.STEP)
	if fmod(time, 1.0) < R.STEP * 0.5:
		_hold_heart()
		_send_onward()
		_regrow()
		if time >= R.DUSK: _fall_dusk()
	if time >= R.LONGEST: _end(_strongest())

## Gold a second.
func income(index: int) -> float:
	var total := R.INCOME * (1.0 + _boon(index, "treasury", "more")) + level_of(index, "trade") * float(R.RESEARCH.trade.income)
	if heart == index: total += R.HEART_INCOME
	for post in outposts:
		if post.owner == index: total += float(R.OUTPOSTS[post.kind].get("income", 0.0))
	return total

## A Fatalist falls when it has fought creatures for a while and none of them has
## wounded it. On the road, before a building and after each fight its time
## stands at nothing: a wave walks for half a minute before it meets anybody.
func _watch_fatalists() -> void:
	for u: ELAutochessBattle.Fighter in battle.units:
		if u.dead or not u.ability.has("patience"): continue
		var enemy := battle.unit(u.target)
		if enemy == null or enemy.dead or enemy.building or enemy.team == u.team or time - u.last_hurt < R.STEP * 1.5 or battle._far(u, enemy) > battle._contact(u, enemy) + 1.0:
			_unhurt.erase(u.id)
			continue
		_unhurt[u.id] = float(_unhurt.get(u.id, 0.0)) + R.STEP
		if _unhurt[u.id] < float(u.ability.patience): continue
		_unhurt.erase(u.id)
		battle.dismiss(u)

## Goes through what happened: pays for the fallen, notes lost buildings.
func _settle(events: Array[Dictionary]) -> void:
	if keep_events: fresh.append_array(events)
	for e: Dictionary in events:
		if e.k != "death": continue
		var id := int(e.u)
		var killer := battle.unit(int(e.s))
		var fallen := battle.unit(id)
		if fallen == null: continue
		var by := killer.team if killer != null and killer.team != fallen.team else -1
		_pay(by, killer, fallen)
		if fallen.building and fallen.code in R.OUTPOSTS: _take(fallen, by)
		elif fallen.building: _lose(fallen, by)
		elif fallen.team < R.SIDES: _bury(fallen)
		_bounties.erase(id)

func _pay(by: int, killer: ELAutochessBattle.Fighter, fallen: ELAutochessBattle.Fighter) -> void:
	if by < 0 or by >= R.SIDES: return
	var worth := float(_bounties.get(fallen.id, 0.0))
	if fallen.team < R.SIDES and not fallen.building: worth *= _standing_of(fallen.team)
	worth *= 1.0 + _boon(by, "plunder", "more")
	_earn(by, worth, fallen.id)
	players[by].earned += worth
	players[by].kills += 1
	for hero: Hero in players[by].heroes:
		if hero.id < 0: continue
		# A hero learns from what falls near.
		var rider := battle.unit(hero.id)
		if rider == null or rider.dead or (rider != killer and battle._far(rider, fallen) > R.SIGHT): continue
		hero.xp += worth * (1.0 + _boon(by, "sages", "more"))
		while hero.level < R.HERO_LEVELS and hero.xp >= R.HERO_XP * hero.level:
			hero.xp -= R.HERO_XP * hero.level
			hero.level += 1
			_grow(rider, hero.level)

## How a player's strength stands against the average: what its dead pay.
func _standing_of(index: int) -> float:
	var total := 0.0
	var count := 0
	for other in R.SIDES:
		if players[other].alive:
			total += strength(other)
			count += 1
	if count == 0 or total <= 0.0: return 1.0
	var ahead := strength(index) * count / total
	# Not pow(): its last digit differs between machines.
	return clampf(ahead * ahead, R.BOUNTY_LEAST, R.BOUNTY_MOST)

## What a player has built up, in gold.
func strength(index: int) -> float:
	var p := players[index]
	if not p.alive: return 0.0
	var total := 60.0
	for house: House in p.houses:
		if house.id < 0: continue
		total += 50.0 + 60.0 * house.tower_level + 70.0 * (house.room - R.PLACES_AT_START)
		for place: Place in house.places: total += float(R.RECRUIT_PRICES[ELAutochessRules.tier(place.line)]) * place.copies
	for place: Place in p.reserve:
		if place != null: total += float(R.RECRUIT_PRICES[ELAutochessRules.tier(place.line)]) * place.copies
	for hero: Hero in p.heroes: total += 40.0 * hero.level
	for key: String in p.research: total += float(R.RESEARCH[key].price) * int(p.research[key])
	return total + 120.0 * p.castle_level

func _bury(fallen: ELAutochessBattle.Fighter) -> void:
	var p := players[fallen.team]
	if fallen.family >= 0 and not fallen.echo: _earn(fallen.team, float(R.RECRUIT_PRICES[fallen.tier]) * _boon(fallen.team, "salvage", "share"))
	for hero: Hero in p.heroes:
		if hero.id != fallen.id: continue
		hero.id = -1
		hero.rest = (R.HERO_REST + R.HERO_REST_LEVEL * hero.level) * _boon(fallen.team, "sages", "rest", 1.0)
		changed.emit(fallen.team)
	for house: House in p.houses: house.defenders.erase(fallen.id)

func _lose(fallen: ELAutochessBattle.Fighter, by: int) -> void:
	var p := players[fallen.team]
	if fallen.id == p.castle:
		_fall(fallen.team, by)
		return
	for house: House in p.houses:
		# What was being built on it is paid back.
		if house.tower == fallen.id:
			house.tower = -1
			house.tower_level = 0
			house.tower_work = _paid_back(p, house.tower_work)
		if house.id == fallen.id:
			house.id = -1
			house.work = _paid_back(p, house.work)
			house.lost_at = time
			_earn(fallen.team, R.LOSS_GOLD)
			p.lost += 1
	changed.emit(fallen.team)

func _paid_back(p: Player, work: Work) -> Work:
	if work != null: _earn(players.find(p), work.paid)
	return null

func _earn(index: int, amount: float, who := -1) -> void:
	players[index].gold += amount
	if amount > 0.0: paid.emit(index, amount, who)

## An outpost is down: it rises again for whoever brought it down.
func _take(fallen: ELAutochessBattle.Fighter, by: int) -> void:
	for post in outposts:
		if post.id == fallen.id: _raise_outpost(post, by if by >= 0 and by < R.SIDES and players[by].alive else R.PALE)

func _raise_outpost(post: Outpost, owner: int) -> void:
	post.owner = owner
	var f := _build(owner, post.kind, R.OUTPOSTS[post.kind], post.point, post.kind == "watch")
	f.hp = f.max_hp * R.OUTPOST_TAKEN
	battle.change(f)
	post.id = f.id
	for index in R.SIDES: changed.emit(index)

## A castle is down: its player is out, and everything of that side falls.
func _fall(index: int, _by: int) -> void:
	var p := players[index]
	if not p.alive: return
	p.alive = false
	p.castle = -1
	p.fell_at = time
	for u: ELAutochessBattle.Fighter in battle.units.duplicate():
		if u.team != index or u.dead: continue
		_bounties.erase(u.id)
		battle.dismiss(u)
	for house: House in p.houses:
		house.id = -1
		house.tower = -1
		house.defenders.clear()
	for hero: Hero in p.heroes: hero.id = -1
	for post in outposts:
		if post.owner == index: _raise_outpost(post, R.PALE)
	for other: Player in players:
		if other.goal == index: other.goal = _next_goal(players.find(other))
	changed.emit(index)
	var left := players.filter(func(o: Player) -> bool: return o.alive)
	if left.size() == 1: _end(players.find(left[0]))

func _next_goal(index: int) -> int:
	for turn: int in [2, 1, 3]:
		var other := (index + turn) % R.SIDES
		if players[other].alive: return other
	return (index + 2) % R.SIDES

func _strongest() -> int:
	var best := -1
	for index in R.SIDES:
		if players[index].alive and (best < 0 or strength(index) > strength(best)): best = index
	return best

func _end(index: int) -> void:
	winner = index
	finished = true

## ------------------------------------------------------------------ waves

## A new wave: the shops change, castles grow, gifts come. The barracks send
## their part of it each by its own clock.
func _begin_wave() -> void:
	wave += 1
	for index in R.SIDES:
		var p := players[index]
		if not p.alive: continue
		while wave == 1 and p.boons.size() < R.BOONS_TAKEN:
			var left := p.offered.filter(func(key: String) -> bool: return key not in p.boons)
			if left.is_empty(): break
			take_boon(index, left[rng.randi_range(0, left.size() - 1)])
		var castle := battle.unit(p.castle)
		if castle != null and time < R.DUSK:
			_toughen(castle, R.CASTLE_HEALTH_WAVE)
			castle.damage += R.CASTLE_DAMAGE_WAVE
			battle.change(castle)
		_fill_shop(index)
		if wave % R.GIFT_WAVES == 0: _offer_gifts(index)
		changed.emit(index)
	if wave % R.PALE_WAVES == 0: _send_pale()

func _send(index: int, barracks: int) -> void:
	var p := players[index]
	var house := p.houses[barracks]
	var times := 2 if has_boon(index, "horde") and house.sent % int(R.BOONS.horde.waves) == 0 else 1
	var road := R.road(index, barracks, p.goal)
	if barracks != R.MIDDLE and not players[R.neighbour(index, barracks)].alive: road = R.road(index, R.MIDDLE, p.goal)
	var rows := []
	var start := R.muster_point(index, barracks)
	var sent: Array[Place] = []
	for turn in house.places.size() * times:
		var n := turn % house.places.size()
		var place: Place = house.places[n]
		# Ruins still send a part of the wave.
		if house.id < 0 and n >= ceili(house.places.size() * R.RUIN_SHARE): continue
		sent.append(place)
		var behind := 5.2 * (turn / house.places.size())
		var rank := R.rank_of(place.copies)
		rows.append({"code": ELAutochessRules.form(place.line, rank), "family": place.line, "rank": rank, "tier": ELAutochessRules.tier(place.line),
			"uid": index * 1000 + barracks * 100 + n + 1, "item": place.item, "lane": road, "siege": 1.0 + _boon(index, "rams", "more"), "wide": R.ROOM, "patient": true,
			"point": _in_row(index, start, n, behind)})
	if not rows.is_empty():
		var group := battle.arrive(rows, index)
		for n in group.size():
			var u := group[n]
			_bounties[u.id] = R.bounty(u.tier, u.rank)
			_outfit(u, index, barracks, R.strength_of(sent[n].copies) * float(R.MIGHT[p.color]))
	# Each lair the player holds sends one of the Pale along with the middle.
	if barracks != R.MIDDLE: return
	rows = []
	for post in outposts:
		if post.owner == index and post.kind == "lair":
			rows.append(_pale_row((wave + rows.size()) % R.PALE_LINES.size(), road, _in_row(index, start, rows.size(), 5.2 * times)))
	if rows.is_empty(): return
	for u: ELAutochessBattle.Fighter in battle.arrive(rows, index):
		_bounties[u.id] = R.bounty(u.tier, u.rank)
		_outfit(u, index, -1, 1.0)

func _in_row(index: int, start: Array, n: int, behind: float) -> Array:
	return [float(start[0]) + [0.0, 2.6, -2.6, 2.6, -2.6][n % 5] + R.DIRECTIONS[index][0] * behind, float(start[1]) + [0.0, 2.6, -2.6, -2.6, 2.6][n % 5] + R.DIRECTIONS[index][1] * behind]

func _pale_row(line: int, road: int, point: Array) -> Dictionary:
	var rank := clampi(wave / 14, 0, 2)
	return {"code": String(R.PALE_LINES[line][rank]), "family": -1, "rank": rank, "tier": 3, "uid": 0, "creep": true, "wide": R.ROOM, "lane": road, "point": point}

## Creatures of the Pale come out of the Heart of Ether and march on whoever
## holds it, or else on the strongest.
func _send_pale() -> void:
	var goal := heart if heart >= 0 and players[heart].alive else _strongest()
	if goal < 0: return
	var rows := []
	for n in 3 + mini(3, wave / 15):
		rows.append(_pale_row((wave / R.PALE_WAVES) % R.PALE_LINES.size(), R.road((goal + 2) % R.SIDES, R.MIDDLE, goal), [[0.0, 2.0, -2.0, 2.0, -2.0, 0.0][n], [0.0, 2.0, -2.0, -2.0, 2.0, 3.0][n]]))
	for u: ELAutochessBattle.Fighter in battle.arrive(rows, R.PALE):
		_bounties[u.id] = float(R.PALE_BOUNTY)
		u.max_hp *= R.HEALTH
		u.hp = u.max_hp
		battle.change(u)

func _hold_heart() -> void:
	var near := -1
	for u: ELAutochessBattle.Fighter in battle.units:
		if u.dead or u.building or u.x * u.x + u.y * u.y > R.HEART_RADIUS * R.HEART_RADIUS: continue
		if near >= 0 and near != u.team: return
		near = u.team
	if near >= 0: heart = near if near < R.SIDES else -1

## Creatures at the end of their road, over the ruins of a castle, march on.
func _send_onward() -> void:
	for u: ELAutochessBattle.Fighter in battle.units:
		if u.dead or u.lane < 0 or u.step < (battle.lanes[u.lane] as Array).size(): continue
		var at := _goal_of(u.lane)
		if players[at].alive and at != u.team: continue
		var goal := -1
		var team := u.team
		for turn: int in [1, 3, 2]:
			var other := (at + turn) % R.SIDES
			if other != team and players[other].alive:
				goal = other
				break
		if goal < 0: continue
		u.lane = R.onward(at, goal)
		u.step = 0
		battle.change(u)

## The player a road leads to.
func _goal_of(road: int) -> int:
	if road >= R.SIDES * R.ROADS_EACH:
		road -= R.SIDES * R.ROADS_EACH
		return (road / (R.SIDES - 1) + 1 + road % (R.SIDES - 1)) % R.SIDES
	var index := road / R.ROADS_EACH
	match road % R.ROADS_EACH:
		0: return (index + 1) % R.SIDES
		1: return (index + R.SIDES - 1) % R.SIDES
	return (index + road % R.ROADS_EACH - 1) % R.SIDES

## A long war ends: castles lose armour and guns, then burn down. Of several that
## would fall at once the weakest player's goes first, and one always stands.
func _fall_dusk() -> void:
	_dusk += 1
	var burnt: Array[int] = []
	for index in R.SIDES:
		if not players[index].alive: continue
		var castle := battle.unit(players[index].castle)
		if castle == null or castle.dead: continue
		if _dusk % int(R.DUSK_STEP) == 0:
			castle.defense = maxf(0.0, castle.defense - 1.0)
			castle.damage *= R.DUSK_GUNS
		if time >= R.BLAZE:
			castle.hp -= castle.max_hp * R.BLAZE_BURN
			if castle.hp <= 0.0:
				castle.hp = 1.0
				burnt.append(index)
		battle.change(castle)
	while not burnt.is_empty() and not finished:
		var weakest := burnt[0]
		for index in burnt:
			if strength(index) < strength(weakest): weakest = index
		burnt.erase(weakest)
		players[weakest].burnt = true
		_fall(weakest, -1)

## ------------------------------------------------------------------ buildings

func _build(team: int, code: String, rule: Dictionary, point: Array, shoots: bool) -> ELAutochessBattle.Fighter:
	var f := battle.raise(team, code)
	f.x = float(point[0])
	f.y = float(point[1])
	f.building = true
	f.wall = true
	f.ranged = shoots
	f.reach = float(rule.reach)
	f.radius = float(rule.radius)
	f.max_hp = float(rule.health)
	f.damage = float(rule.damage)
	if code not in R.OUTPOSTS:
		f.max_hp *= 1.0 + _boon(team, "masons", "more") + masonry(team)
		f.damage *= 1.0 + masonry(team)
	f.hp = f.max_hp
	f.defense = float(rule.defense)
	f.interval = float(rule.interval)
	f.rest_regen = R.BUILDING_MENDING
	f.flags.assign(["NoTarget", "NoAffect"])
	battle.enlist(f)
	_bounties[f.id] = float(rule.bounty)
	return f

func level_of(index: int, key: String) -> int:
	return int(players[index].research.get(key, 0)) if index >= 0 and index < players.size() else 0

func masonry(index: int) -> float:
	return level_of(index, "masonry") * float(R.RESEARCH.masonry.more)

## Adds to a building's health, by as much more as its player's are tougher.
func _toughen(u: ELAutochessBattle.Fighter, health: float) -> void:
	var grown := health * (1.0 + _boon(u.team, "masons", "more") + masonry(u.team))
	u.max_hp += grown
	u.hp += grown
	battle.change(u)

func busy(id: int) -> bool:
	var u := battle.unit(id)
	return u != null and not u.dead and time - u.last_hurt < 5.0

func enemies_near(index: int, x: float, y: float, radius: float) -> int:
	var count := 0
	for u: ELAutochessBattle.Fighter in battle.units:
		if u.dead or u.team == index or u.building: continue
		if (u.x - x) * (u.x - x) + (u.y - y) * (u.y - y) <= radius * radius: count += 1
	return count

## ------------------------------------------------------------------ orders

func _spend(index: int, price: float) -> bool:
	if players[index].gold < price: return false
	players[index].gold -= price
	return true

func _check(index: int, barracks: int) -> String:
	if finished or index < 0 or index >= R.SIDES or not players[index].alive: return "The war is over."
	if barracks < 0 or barracks >= R.BARRACKS: return "No such barracks."
	return ""

## A person is ready for the war to begin. They may still buy and place until the
## others are.
func say_ready(index: int) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	if players[index].boons.size() < R.BOONS_TAKEN: return "Choose your gifts first."
	players[index].ready = true
	return ""

## Takes one of the start gifts shown; it works from that moment on.
func take_boon(index: int, key: String) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	var p := players[index]
	if p.boons.size() >= R.BOONS_TAKEN: return "You have taken your gifts."
	if key not in p.offered or key in p.boons: return "Choose another gift."
	p.boons.append(key)
	match key:
		"firstborn":
			for house: House in p.houses:
				if house.places.is_empty(): continue
				house.eldest = true
				var first: Place = house.places[0]
				first.copies = maxi(first.copies, int(R.FORM_COPIES[1]))
		"masons":
			for u: ELAutochessBattle.Fighter in battle.units:
				if u.team != index or not u.building or u.dead or u.code in R.OUTPOSTS: continue
				var more := u.max_hp * float(R.BOONS.masons.more) / (1.0 + masonry(index))
				u.max_hp += more
				u.hp += more
				battle.change(u)
		"traders": _fill_shop(index)
	changed.emit(index)
	return ""

func most_mana(index: int) -> int:
	return int(_boon(index, "storms", "most", R.MAX_MANA))

func refresh_price(index: int) -> int:
	return roundi(R.REFRESH_PRICE * (1.0 - _boon(index, "traders", "off")))

func recruit_price(index: int, line: int) -> int:
	var tier := ELAutochessRules.tier(line)
	return roundi(float(R.RECRUIT_PRICES[tier]) * (1.0 - (_boon(index, "levies", "off") if tier <= 2 else 0.0)))

## The copies a place has after the next one is bought for it.
func copies_after(index: int, barracks: int, copies: int) -> int:
	return int(R.FORM_COPIES[1]) if copies == 0 and has_boon(index, "firstborn") and not p_house(index, barracks).eldest else copies + 1

## Buys offer `slot`: into the reserve (R.IN_RESERVE, at `at` or wherever there
## is room) or straight into a barracks, where `at` names the place it takes from
## another line (-1: a free place, or the line's own). Who gives way goes to the
## reserve.
func recruit(index: int, slot: int, barracks: int, at := -1) -> String:
	var error := _check(index, maxi(0, barracks))
	if not error.is_empty(): return error
	if barracks < R.IN_RESERVE: return "No such barracks."
	var p := players[index]
	if slot < 0 or slot >= p.shop.size() or p.shop[slot] < 0: return "This offer is gone."
	var line := p.shop[slot]
	if p.gold < recruit_price(index, line): return "Not enough gold."
	var bought := Place.new()
	bought.line = line
	bought.copies = 1
	error = _put(index, bought, barracks, at, null, -1)
	if not error.is_empty(): return error
	_spend(index, recruit_price(index, line))
	p.shop[slot] = -1
	changed.emit(index)
	return ""

## Who stands at a place of a barracks or of the reserve; null if nobody.
func stands_at(index: int, where: int, n: int) -> Place:
	var row: Array = players[index].reserve if where == R.IN_RESERVE else p_house(index, where).places
	return row[n] if n >= 0 and n < row.size() else null

## Moves creatures between the reserve and the barracks, or from one barracks to
## another. On another line the two change places, on their own line they join.
## `line` is who the player meant, in case somebody else stands there by now.
func move(index: int, from: int, n: int, to: int, at: int, line: int) -> String:
	for where: int in [from, to]:
		var error := _check(index, maxi(0, where))
		if not error.is_empty(): return error
		if where < R.IN_RESERVE: return "No such barracks."
	var who := stands_at(index, from, n)
	if who == null or who.line != line: return "Choose a creature."
	if from == to and (n == at or at < 0): return ""
	var error := _put(index, who, to, at, p_house(index, from) if from != R.IN_RESERVE else null, n)
	if error.is_empty(): changed.emit(index)
	return error

## Puts a creature somewhere. It comes from place `n` of the barracks `home`, from
## place `n` of the reserve (no `home`), or is new (`n` < 0).
func _put(index: int, who: Place, to: int, at: int, home: House, n: int) -> String:
	var p := players[index]
	var wall := ELAutochessRules.is_wall(who.line)
	if to == R.IN_RESERVE:
		# One line never takes two places here: three of it make the next form.
		if not wall:
			for slot in R.RESERVE:
				if p.reserve[slot] == null or p.reserve[slot] == who or p.reserve[slot].line != who.line: continue
				_join(p.reserve[slot], who)
				_leave(index, home, n, null)
				return ""
		if at < 0 or at >= R.RESERVE or (n < 0 and p.reserve[at] != null and p.reserve[at].line != who.line): at = p.reserve.find(null)
		if at < 0: return "The reserve is full."
		var other: Place = p.reserve[at]
		if other != null and home != null:
			if ELAutochessRules.is_wall(other.line): return "A wall guards a barracks and takes no place in it."
			if home.places.any(func(o: Place) -> bool: return o != who and o.line == other.line): return "This line already stands in that barracks."
		p.reserve[at] = who
		_leave(index, home, n, other)
		return ""
	var house := p_house(index, to)
	if wall:
		if house.id < 0: return "The barracks is in ruins."
		if house.defenders.size() >= R.DEFENDERS: return "No room for another defender."
		_defend(index, to, who.line)
		_leave(index, home, n, null)
		return ""
	if house == home:
		if at >= house.places.size(): return ""
		house.places[n] = house.places[at]
		house.places[at] = who
		return ""
	for other: Place in house.places:
		if other.line != who.line: continue
		_join(other, who)
		_leave(index, home, n, null)
		return ""
	var back: Place = null
	if at >= 0 and at < house.places.size():
		back = house.places[at]
		if home != null and home.places.any(func(o: Place) -> bool: return o != who and o.line == back.line): return "This line already stands in that barracks."
		if n < 0:
			# Bought onto somebody's place: that one goes to the reserve.
			var error := _put(index, back, R.IN_RESERVE, -1, null, -1)
			if not error.is_empty(): return error
		house.places[at] = who
	else:
		if house.places.size() >= house.room: return "No free place."
		house.places.append(who)
	if has_boon(index, "firstborn") and not house.eldest: who.copies = maxi(who.copies, int(R.FORM_COPIES[1]))
	house.eldest = true
	if n >= 0: _leave(index, home, n, back)
	return ""

## Empties the place somebody came from, or gives it to `instead`.
func _leave(index: int, home: House, n: int, instead: Place) -> void:
	if n < 0: return
	if home == null: players[index].reserve[n] = instead
	elif instead != null: home.places[n] = instead
	else: home.places.remove_at(n)

## Two of one line become one; of two artifacts the dearer stays.
func _join(into: Place, who: Place) -> void:
	into.copies += who.copies
	if into.item.is_empty() or (not who.item.is_empty() and ELAutochessArtifacts.tier(who.item) > ELAutochessArtifacts.tier(into.item)): into.item = who.item

func sale_price(index: int, who: Place) -> int:
	return floori(recruit_price(index, who.line) * who.copies * R.SALE_SHARE)

## Sells everyone at a place of a barracks or of the reserve.
func sell(index: int, from: int, n: int, line: int) -> String:
	var error := _check(index, maxi(0, from))
	if not error.is_empty(): return error
	if from < R.IN_RESERVE: return "No such barracks."
	var who := stands_at(index, from, n)
	if who == null or who.line != line: return "Choose a creature."
	_earn(index, sale_price(index, who))
	_leave(index, p_house(index, from) if from != R.IN_RESERVE else null, n, null)
	changed.emit(index)
	return ""

## Gives a new creature its strength and what the start gifts of its player say.
func _outfit(u: ELAutochessBattle.Fighter, index: int, barracks: int, more: float) -> void:
	if barracks == R.MIDDLE: more *= 1.0 + _boon(index, "vanguard", "more")
	if u.flies: more *= 1.0 + _boon(index, "wings", "more")
	u.max_hp = ceilf(u.max_hp * more * R.HEALTH * (1.0 + _learned(index, "vigour", "more")))
	u.hp = u.max_hp
	u.damage *= more * (1.0 + _learned(index, "blades", "more"))
	u.interval /= _haste(index)
	u.speed *= (1.0 + _boon(index, "tailwind", "walk")) * (1.0 + _learned(index, "gales", "more"))
	u.regen += _boon(index, "roots", "regen") + _learned(index, "sap", "regen")
	u.defense += _boon(index, "plating", "defense") + _learned(index, "armour", "defense")
	u.shield += u.max_hp * _learned(index, "aegis", "shield")
	battle.change(u)

## What a research gives at the player's level of it.
func _learned(index: int, key: String, number: String) -> float:
	return level_of(index, key) * float(R.RESEARCH[key][number])

func _haste(index: int) -> float:
	return 1.0 + _boon(index, "fury", "more") + _boon(index, "tailwind", "more") + _learned(index, "frenzy", "more") + _learned(index, "gales", "more")

## ------------------------------------------------------------------ what takes time

func _begin_work(what: String, seconds: float, paid: int) -> Work:
	var work := Work.new()
	work.what = what
	work.left = seconds
	work.total = seconds
	work.paid = paid
	return work

## One step of everything a player is having made.
func _work(index: int) -> void:
	var p := players[index]
	if not p.queue.is_empty():
		var first := p.queue[0]
		first.left -= R.STEP
		if first.left <= 0.0:
			p.queue.pop_front()
			_learn(index, first.what)
	for barracks in R.BARRACKS:
		var house := p.houses[barracks]
		if house.work != null:
			house.work.left = maxf(0.0, house.work.left - R.STEP)
			if house.work.left <= 0.0:
				var point := R.house_point(index, barracks)
				if house.work.what == "house":
					house.work = null
					house.room += 1
					_toughen(battle.unit(house.id), R.HOUSE_HEALTH_LEVEL)
					_ready(index, "house", barracks)
				elif enemies_near(index, float(point[0]), float(point[1]), R.BUILD_CLEAR) == 0:
					house.work = null
					_raise_again(index, barracks)
					_ready(index, "rebuild", barracks)
		if house.tower_work != null:
			house.tower_work.left = maxf(0.0, house.tower_work.left - R.STEP)
			if house.tower_work.left <= 0.0: _raise_tower(index, barracks)

func _ready(index: int, what: String, barracks: int) -> void:
	done.emit(index, what, barracks)
	changed.emit(index)

func _raise_tower(index: int, barracks: int) -> void:
	var house := p_house(index, barracks)
	if house.tower < 0:
		var point := R.tower_point(index, barracks)
		if enemies_near(index, float(point[0]), float(point[1]), R.BUILD_CLEAR) > 0: return
		house.tower = _build(index, "tower", R.TOWER, point, true).id
	else:
		house.tower_level += 1
		var tower := battle.unit(house.tower)
		tower.damage += float(R.TOWER.damage) * 0.7 * (1.0 + masonry(index))
		tower.defense += 4.0
		_toughen(tower, float(R.TOWER.health) * 0.6)
	house.tower_work = null
	_ready(index, "tower", barracks)

## How far a research, or the castle itself, will be when all that is paid for is
## done.
func planned(index: int, what: String) -> int:
	var p := players[index]
	var level := p.castle_level if what == "castle" else level_of(index, what)
	for work in p.queue:
		if work.what == what: level += 1
	return level

func study_price(index: int, what: String) -> int:
	var next := planned(index, what)
	if what == "castle": return int(R.CASTLE_PRICES[next]) if next < R.CASTLE_PRICES.size() else -1
	var rule: Dictionary = R.RESEARCH[what]
	return int(rule.price) + int(rule.step) * next if next < int(rule.levels) else -1

func study_seconds(index: int, what: String) -> float:
	var next := planned(index, what)
	return float(R.CASTLE_TIMES[mini(next, 1)]) if what == "castle" else float(R.RESEARCH[what].seconds) + float(R.RESEARCH[what].later) * next

## Lets the castle learn something, or ("castle") grow a level itself.
func study(index: int, what: String) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	var p := players[index]
	if what != "castle" and what not in R.research_of(p.color): return "Unknown action."
	var price := study_price(index, what)
	if price < 0: return "There is nothing more to learn here." if what != "castle" else "The castle is as strong as it gets."
	if what != "castle" and R.castle_needed(planned(index, what) + 1) > planned(index, "castle"): return "The castle must grow first."
	if p.queue.size() > R.QUEUE: return "The castle has enough to do."
	if not _spend(index, price): return "Not enough gold."
	p.queue.append(_begin_work(what, study_seconds(index, what), price))
	changed.emit(index)
	return ""

## Calls off what is under way or waits, for the whole price: number `n` of the
## castle's list (`where` -1), or what a barracks (0 to 2) or its tower (3 to 5)
## is being given.
func call_off(index: int, where: int, n: int) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	var p := players[index]
	if where < 0:
		if n < 0 or n >= p.queue.size(): return "Nothing is being made here."
		# What leans on it goes too: later levels of the same, and research that
		# needs a castle of this level.
		var what := p.queue[n].what
		var kept: Array[Work] = []
		var castle := p.castle_level
		for at in p.queue.size():
			var work := p.queue[at]
			var level := level_of(index, work.what)
			for other in kept:
				if other.what == work.what: level += 1
			if at == n or at > n and (work.what == what or work.what != "castle" and R.castle_needed(level + 1) > castle): _earn(index, work.paid)
			else:
				kept.append(work)
				if work.what == "castle": castle += 1
		p.queue = kept
	elif where < R.BARRACKS * 2:
		var house := p.houses[where % R.BARRACKS]
		if (house.work if where < R.BARRACKS else house.tower_work) == null: return "Nothing is being made here."
		if where < R.BARRACKS: house.work = _paid_back(p, house.work)
		else: house.tower_work = _paid_back(p, house.tower_work)
	else: return "No such barracks."
	changed.emit(index)
	return ""

func _learn(index: int, what: String) -> void:
	var p := players[index]
	if what == "castle":
		p.castle_level += 1
		var castle := battle.unit(p.castle)
		castle.damage += R.CASTLE_DAMAGE_LEVEL * (1.0 + masonry(index))
		_toughen(castle, R.CASTLE_HEALTH_LEVEL)
		_ready(index, what, -1)
		return
	var was := level_of(index, what)
	var haste := _haste(index)
	var built := 1.0 + _boon(index, "masons", "more") + masonry(index)
	p.research[what] = was + 1
	var rule: Dictionary = R.RESEARCH[what]
	# Whoever is out already has it too.
	var grown := (1.0 + float(rule.get("more", 0.0)) * (was + 1)) / (1.0 + float(rule.get("more", 0.0)) * was)
	for u: ELAutochessBattle.Fighter in battle.units:
		if u.dead or u.team != index: continue
		var hero := R.HEROES.has(u.code)
		if what == "masonry":
			if not u.building or u.code in R.OUTPOSTS: continue
			var more := (1.0 + _boon(index, "masons", "more") + masonry(index)) / built
			u.hp *= more
			u.max_hp *= more
			u.damage *= grown
		elif what == "lore":
			if not hero: continue
			_grow(u, _level_of_rider(u))
		elif u.building or hero: continue
		else:
			match what:
				"blades": u.damage *= grown
				"vigour":
					u.hp *= grown
					u.max_hp *= grown
				"armour": u.defense += float(rule.defense)
				"frenzy": u.interval *= haste / _haste(index)
				"gales":
					u.interval *= haste / _haste(index)
					u.speed *= grown
				"sap": u.regen += float(rule.regen)
		battle.change(u)
	_ready(index, what, -1)

func _level_of_rider(u: ELAutochessBattle.Fighter) -> int:
	for hero: Hero in players[u.team].heroes:
		if hero.id == u.id: return hero.level
	return 1

func _defend(index: int, barracks: int, line: int) -> void:
	var at := R.muster_point(index, barracks)
	var house := p_house(index, barracks)
	var rank := clampi(int(time / 300.0), 0, 2)
	var aside := 3.5 if house.defenders.is_empty() else -3.5
	var across := [1.0, 1.0] if barracks != R.MIDDLE else [absf(float(R.DIRECTIONS[index][1])), absf(float(R.DIRECTIONS[index][0]))]
	var row := {"code": ELAutochessRules.form(line, rank), "family": line, "rank": rank, "tier": ELAutochessRules.tier(line), "uid": 0, "item": "", "siege": 1.0 + _boon(index, "rams", "more"), "wide": R.ROOM,
		"point": [float(at[0]) + across[0] * aside, float(at[1]) + across[1] * aside]}
	for u: ELAutochessBattle.Fighter in battle.arrive([row], index):
		house.defenders.append(u.id)
		_outfit(u, index, barracks, 1.0)
		_bounties[u.id] = R.bounty(u.tier, u.rank)

func p_house(index: int, barracks: int) -> House:
	return players[index].houses[barracks]

func refresh(index: int) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	if not _spend(index, refresh_price(index)): return "Not enough gold."
	_fill_shop(index)
	changed.emit(index)
	return ""

func _fill_shop(index: int) -> void:
	var p := players[index]
	var late := clampf(time / R.SHOP_LATE_SECONDS, 0.0, 1.0)
	var lines := p.lines
	var odds: Array[float] = []
	var total := 0.0
	for line: int in lines:
		var tier := ELAutochessRules.tier(line)
		var wall := ELAutochessRules.is_wall(line)
		var peers := lines.filter(func(o: int) -> bool: return ELAutochessRules.is_wall(o) == wall and (wall or ELAutochessRules.tier(o) == tier)).size()
		# The first look is there to fill the barracks: nothing dear, and no walls.
		if wave == 0 and (wall or tier > 3):
			odds.append(0.0)
			continue
		var odd := (R.WALL_ODDS if wall else lerpf(float(R.SHOP_EARLY[tier]), float(R.SHOP_LATE[tier]), late)) / peers
		if String(ELAutochessRules.family(line).color) == "White": odd *= R.STRANGER_ODDS
		odds.append(odd)
		total += odd
	p.shop.clear()
	for slot in int(_boon(index, "traders", "slots", R.SHOP_SLOTS)):
		var roll := rng.randf() * total
		var chosen := lines.size() - 1
		for n in lines.size():
			roll -= odds[n]
			if roll < 0.0:
				chosen = n
				break
		p.shop.append(lines[chosen])

func place_price(index: int, barracks: int) -> int:
	var more := p_house(index, barracks).room - R.PLACES_AT_START
	return roundi(float(R.PLACE_PRICES[more]) * (1.0 - _boon(index, "halls", "off"))) if more < R.PLACE_PRICES.size() else -1

func add_place(index: int, barracks: int) -> String:
	var error := _check(index, barracks)
	if not error.is_empty(): return error
	var price := place_price(index, barracks)
	var house := p_house(index, barracks)
	if price < 0: return "This barracks is as large as it gets."
	if house.id < 0: return "The barracks is in ruins."
	if house.work != null: return "It is being built on already."
	if not _spend(index, price): return "Not enough gold."
	house.work = _begin_work("house", R.PLACE_TIMES[house.room - R.PLACES_AT_START], price)
	changed.emit(index)
	return ""

func tower_price(index: int, barracks: int) -> int:
	var house := p_house(index, barracks)
	if house.tower < 0: return int(R.TOWER_PRICES[0])
	return int(R.TOWER_PRICES[house.tower_level]) if house.tower_level < R.TOWER_PRICES.size() else -1

## Raises a tower a level, or builds a fallen one anew.
func improve_tower(index: int, barracks: int) -> String:
	var error := _check(index, barracks)
	if not error.is_empty(): return error
	var house := p_house(index, barracks)
	var price := tower_price(index, barracks)
	if price < 0: return "This tower is as strong as it gets."
	if house.tower_work != null: return "It is being built on already."
	var point := R.tower_point(index, barracks)
	if house.tower < 0 and enemies_near(index, float(point[0]), float(point[1]), R.BUILD_CLEAR) > 0: return "Enemies are too near."
	if not _spend(index, price): return "Not enough gold."
	house.tower_work = _begin_work("tower", float(R.TOWER_TIMES[house.tower_level if house.tower >= 0 else 0]), price)
	changed.emit(index)
	return ""

func rebuild(index: int, barracks: int) -> String:
	var error := _check(index, barracks)
	if not error.is_empty(): return error
	var house := p_house(index, barracks)
	if house.id >= 0: return "The barracks stands."
	if house.work != null: return "It is being built on already."
	var point := R.house_point(index, barracks)
	if enemies_near(index, float(point[0]), float(point[1]), R.BUILD_CLEAR) > 0: return "Enemies are too near."
	if not _spend(index, R.REBUILD_PRICE): return "Not enough gold."
	house.work = _begin_work("rebuild", R.REBUILD_TIME, R.REBUILD_PRICE)
	changed.emit(index)
	return ""

func _raise_again(index: int, barracks: int) -> void:
	var house := p_house(index, barracks)
	var f := _build(index, "barracks", R.HOUSE, R.house_point(index, barracks), false)
	_toughen(f, R.HOUSE_HEALTH_LEVEL * (p_house(index, barracks).room - R.PLACES_AT_START))
	f.hp = f.max_hp * R.REBUILD_SHARE
	battle.change(f)
	house.id = f.id
	players[index].rebuilt += 1
	changed.emit(index)

## Ruins of whoever has Regrowth rise by themselves.
func _regrow() -> void:
	for index in R.SIDES:
		if not players[index].alive or not has_boon(index, "regrowth"): continue
		for barracks in R.BARRACKS:
			var house := p_house(index, barracks)
			if house.id >= 0 or time - house.lost_at < float(R.BOONS.regrowth.seconds): continue
			var point := R.house_point(index, barracks)
			if enemies_near(index, float(point[0]), float(point[1]), R.BUILD_CLEAR) > 0: continue
			house.work = _paid_back(players[index], house.work)
			_raise_again(index, barracks)

func aim_middle(index: int, goal: int) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	if goal == index or goal < 0 or goal >= R.SIDES or not players[goal].alive: return "Choose another player."
	players[index].goal = goal
	changed.emit(index)
	return ""

func aim_tower(index: int, barracks: int, target: int) -> String:
	var error := _check(index, barracks)
	if not error.is_empty(): return error
	var tower := battle.unit(p_house(index, barracks).tower)
	if tower == null: return "There is no tower."
	tower.focus = target
	battle.change(tower)
	return ""

## The castle's storm: hurts and stuns enemies round a point near one of its
## buildings.
func storm(index: int, x: float, y: float) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	var p := players[index]
	if p.mana < 1: return "The castle has no mana."
	if not _mine_near(index, x, y): return "Too far from your buildings."
	p.mana -= 1
	battle.blast(index, p.castle, x, y, float(R.STORM.radius), float(R.STORM.damage) + float(R.STORM.per_minute) * time / 60.0, float(R.STORM.stun))
	if keep_events: fresh.append({"k": "castle_storm", "u": p.castle, "x": x, "y": y})
	changed.emit(index)
	return ""

## The castle's mending: a building gets back a part of its health.
func mend(index: int, id: int) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	var p := players[index]
	var u := battle.unit(id)
	if u == null or u.dead or u.team != index or not u.building: return "Choose a building of yours."
	if p.mana < 1: return "The castle has no mana."
	p.mana -= 1
	u.hp = minf(u.max_hp, u.hp + u.max_hp * float(R.MEND.share))
	battle.change(u)
	changed.emit(index)
	return ""

func _mine_near(index: int, x: float, y: float) -> bool:
	for u: ELAutochessBattle.Fighter in battle.units:
		if u.team == index and u.building and not u.dead and (u.x - x) * (u.x - x) + (u.y - y) * (u.y - y) <= 18.0 * 18.0: return true
	return false

## ------------------------------------------------------------------ artifacts

func _offer_gifts(index: int) -> void:
	var p := players[index]
	var most := clampi(1 + wave / 8, 1, 5)
	var least := maxi(1, most - 1)
	var kinds := ELAutochessArtifacts.RULES.keys().filter(func(kind: String) -> bool: return ELAutochessArtifacts.tier(kind) >= least and ELAutochessArtifacts.tier(kind) <= most)
	p.gifts.clear()
	for n in 3: p.gifts.append(String(kinds.pop_at(rng.randi_range(0, kinds.size() - 1))))

## Takes one of the three gifts for a place: all its creatures carry it. What
## the place had before is lost.
func take_gift(index: int, gift: int, barracks: int, place: int) -> String:
	var error := _check(index, barracks)
	if not error.is_empty(): return error
	var p := players[index]
	var house := p.houses[barracks]
	if gift < 0 or gift >= p.gifts.size(): return "This gift is gone."
	if place < 0 or place >= house.places.size(): return "Choose a creature."
	(house.places[place] as Place).item = p.gifts[gift]
	p.gifts.clear()
	changed.emit(index)
	return ""

## ------------------------------------------------------------------ heroes

func _hire(index: int, name: String) -> void:
	var hero := Hero.new()
	hero.name = name
	hero.goal = players[index].goal
	players[index].heroes.append(hero)

func hire(index: int, name: String) -> String:
	var error := _check(index, 0)
	if not error.is_empty(): return error
	var p := players[index]
	if p.heroes.size() >= R.HEROES_MOST: return "Two heroes serve you already."
	if name not in R.heroes_of(profile, p.color) or p.heroes.any(func(h: Hero) -> bool: return h.name == name): return "Choose another hero."
	if not _spend(index, hire_price(index)): return "Not enough gold."
	_hire(index, name)
	changed.emit(index)
	return ""

## What the next hero costs.
func hire_price(index: int) -> int:
	var have := players[index].heroes.size()
	return 0 if have == 0 and has_boon(index, "companion") else int(R.HERO_PRICES[mini(have, R.HERO_PRICES.size() - 1)])

func hero_price(index: int, hero: Hero) -> int:
	return 0 if hero.rides == 0 else roundi(R.HERO_PRICE * hero.level * (1.0 - _boon(index, "companion", "off")))

## Sends a hero down a road: out of the castle, or from where it is.
func send_hero(index: int, which: int, barracks: int) -> String:
	var error := _check(index, barracks)
	if not error.is_empty(): return error
	var p := players[index]
	if which < 0 or which >= p.heroes.size(): return "No such hero."
	var hero := p.heroes[which]
	var road := R.road(index, barracks, p.goal)
	if barracks != R.MIDDLE and not players[R.neighbour(index, barracks)].alive: road = R.road(index, R.MIDDLE, p.goal)
	if hero.id >= 0:
		var rider := battle.unit(hero.id)
		if rider == null: return "No such hero."
		if rider.lane == road: return ""
		rider.lane = road
		rider.step = 0
		battle.change(rider)
	else:
		if hero.rest > 0.0: return "The hero is resting."
		if not _spend(index, hero_price(index, hero)): return "Not enough gold."
		hero.id = _ride(index, hero, barracks, road).id
		hero.rides += 1
	hero.barracks = barracks
	hero.goal = p.goal
	changed.emit(index)
	return ""

func _ride(index: int, hero: Hero, barracks: int, road: int) -> ELAutochessBattle.Fighter:
	var rule: Dictionary = R.HEROES[hero.name]
	var f := battle.raise(index, hero.name)
	var at := R.muster_point(index, barracks)
	f.x = float(at[0])
	f.y = float(at[1])
	f.lane = road
	f.tier = 5
	f.ranged = true
	f.reach = float(R.HERO.close_reach) if rule.close else float(R.HERO.reach)
	f.radius = float(R.HERO.radius)
	f.speed = float(R.HERO.speed)
	f.interval = float(R.HERO.interval)
	f.siege = float(R.HERO.siege)
	f.ability = rule.ability
	f.cooldown = float(f.ability.get("start", 2.0))
	f.rest_regen = 0.02
	_shape(f, hero.level, bool(rule.close))
	f.hp = f.max_hp
	battle.enlist(f)
	_bounties[f.id] = float(R.HERO_BOUNTY[0]) + float(R.HERO_BOUNTY[1]) * hero.level
	return f

func _shape(f: ELAutochessBattle.Fighter, level: int, close: bool) -> void:
	var grown := (1.0 + float(R.HERO.growth) * (level - 1)) * (1.0 + _learned(f.team, "lore", "more"))
	f.max_hp = ceilf(float(R.HERO.health) * grown * (float(R.HERO.close_health) if close else 1.0))
	f.damage = snappedf(float(R.HERO.damage) * grown, 0.1)
	f.defense = float(R.HERO.defense) + 1.5 * (level - 1)
	f.ability_power = float(R.HERO.power) * grown

func _grow(rider: ELAutochessBattle.Fighter, level: int) -> void:
	var before := rider.max_hp
	_shape(rider, level, bool(R.HEROES[rider.code].close))
	rider.hp += rider.max_hp - before
	_bounties[rider.id] = float(R.HERO_BOUNTY[0]) + float(R.HERO_BOUNTY[1]) * level
	battle.change(rider)
