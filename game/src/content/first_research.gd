class_name ELFirstResearch
extends RefCounted
## Optional remake ruleset for single-player Etherlords I missions, in the
## campaigns and outside them (not the tutorial). A lord earns research points
## each day and for won battles and spends them on single spells of its people,
## set in three banners of five layers (ELFirstResearchTree). Layers open by
## points spent: those spent in a banner, and half of those spent in the other
## two. Each eligible hero gets a real copy of every researched spell; a lord
## can buy a second and a third copy for all its heroes, each at double the
## price of the last. One free spell is found at the start and one more when
## layers II, III and IV first open in any banner.
## Version 3 records actual spending. Restore converts the old research
## nodes (version 1) and the original five-layer banners (version 2).
const VERSION := 3
## Points a day: for the castle, and for each held spell shop by its level.
const BASE_POINTS := 5
const SHOP_POINTS := [3, 6, 9]
## The most copies of a spell research gives each hero.
const COPIES := 3
## Free spells: one for each of this many layers, from the first.
const FINDS := 4
## The rune floor: every researched copy in a hero's book enters each battle
## with this many casts beyond its runes. They are spent first and never
## written back, so a researched copy without runes is still cast once a
## battle and runes add to that. Copies from shops get none.
const RUNE_FLOOR := 1
## How the free cast is shown on a spell: a "+1" in this ink in the corner of
## its book cell, and this line in its tooltip.
const FREE_INK := Color("9fe08a")
const FREE_MARK := "+1"
const FREE_TIP := "Researched: its first cast in each battle spends no rune."
## The computer takes a spell over a book slot only for this much gain.
const AI_GAIN := 0.5
## What a further copy is worth to the computer beside the first.
const AI_COPY := 0.6
## How much a computer lord prefers the banner it has chosen as its own.
const AI_FOCUS := 1.5
const HELP := "A remake ruleset for single-player Etherlords I missions, in the campaigns and outside them (not the tutorial). Each lord earns research points every day (more for each spell shop held, by its level) and for won battles (more with the winning hero's Looting skill), and spends them on spells in the Research screen. Each people has three banners of five layers, which open as points are spent. Each eligible hero gets a copy of each researched spell, and you can research a second and a third copy for all heroes. You get a free spell at the start and another when you first qualify for a spell in each of layers II, III and IV. Each researched copy in a hero's book can be cast once in each battle without spending a rune; runes pay for every other cast. Shops still sell single copies. Computer lords research too. Off by default; saved with the game."

## Whether the ruleset may be switched on for this game at all.
## Campaign missions take it as single missions do: each mission's lords
## start their research from nothing.
static func allowed(state: ELAdventureSession) -> bool:
	return state != null and state.map != null and state.map.profile.id == "el1" and not state.tutorial

static func enabled(state: ELAdventureSession) -> bool:
	return allowed(state) and bool(state.research.get("enabled", false))

static func configure(state: ELAdventureSession, on: bool) -> void:
	if not allowed(state): return
	state.research = {"version": VERSION, "enabled": true} if on else {}
	if not on: return
	# The first free spell is there from the start.
	for player: int in state.players: _find(state, player)

## A saved session flag: absent in saves from before the ruleset (off).
static func valid(raw: Variant, edition: String) -> bool:
	if raw is Dictionary and raw.is_empty(): return true
	return edition == "el1" and raw is Dictionary and ELLuaSave._integer(raw.get("version"), 1, VERSION) and raw.get("enabled") is bool

## A spell a hero can hold in the reserve: a working card that is no cantrip.
static func _takeable(profile: ELProfile, code: String) -> bool:
	return ELSpellInventory.is_spell(profile, code) and ELFirstSpellShop.on_sale(profile, code) and profile.table("CombatSpells")[code].get("Rarity") != "Cantrip"

# --- A lord's research ---------------------------------------------------------

static func _color(state: ELAdventureSession, player: int) -> String:
	return str(state.players.get(player, {}).get("color", ""))

## The banners a lord researches: its people's. Empty for neutral players.
static func banners(state: ELAdventureSession, player: int) -> Array:
	return ELFirstResearchTree.banners(_color(state, player))

## A spell's place in the lord's banners; empty for another people's.
static func place(state: ELAdventureSession, player: int, code: String) -> Dictionary:
	return ELFirstResearchTree.place(_color(state, player), code)

## Track the balance, lifetime income and actual spending in each banner.
## Spells stay in discovery order. Copies count extras beyond the first.
## Each free find has a slot, and the saved seed keeps future finds stable.
static func data(state: ELAdventureSession, player: int) -> Dictionary:
	var owner: Dictionary = state.players.get(player, {})
	if owner.is_empty(): return {}
	if not owner.has("research"): owner.research = _blank()
	return owner.research

static func _blank() -> Dictionary:
	return {"version": VERSION, "points": 0, "earned": 0, "spent": [0, 0, 0], "learned": [], "copies": {}, "found": [], "seed": randi() & 0x7fffffff}

static func _record(state: ELAdventureSession, player: int) -> Dictionary:
	return state.players.get(player, {}).get("research", {})

static func points(state: ELAdventureSession, player: int) -> int:
	return int(_record(state, player).get("points", 0))

## How many copies of a spell the lord's research gives each hero.
static func copies(state: ELAdventureSession, player: int, code: String) -> int:
	var record := _record(state, player)
	return 1 + int(record.copies.get(code, 0)) if record.get("learned", []).has(code) else 0

static func found(state: ELAdventureSession, player: int, code: String) -> bool:
	return _record(state, player).get("found", []).has(code)

## The price of the next copy of a spell (the first, when it is not known).
static func price(state: ELAdventureSession, player: int, code: String) -> int:
	var at := place(state, player, code)
	return 0 if at.is_empty() else int(ELFirstResearchTree.PRICE[at.layer]) << copies(state, player, code)

## A later change of price or banner must not revalue earlier purchases.
static func spent(state: ELAdventureSession, player: int) -> Array[int]:
	var result: Array[int] = []
	result.assign(_record(state, player).get("spent", [0, 0, 0]))
	return result

## Points that count towards a banner's layers: its own and half the others'.
static func reach(state: ELAdventureSession, player: int, banner: int) -> int:
	var sums := spent(state, player)
	return (sums[banner] + sums[0] + sums[1] + sums[2]) / 2

## Points still missing before a spell's layer opens.
static func missing(state: ELAdventureSession, player: int, code: String) -> int:
	var at := place(state, player, code)
	return 0 if at.is_empty() else maxi(0, int(ELFirstResearchTree.NEED[at.layer]) - reach(state, player, at.banner))

## Incoming lines are alternatives. Tier progress is checked separately.
static func prerequisite_met(state: ELAdventureSession, player: int, at: Dictionary) -> bool:
	if at.parents.is_empty(): return true
	for parent: String in at.parents:
		if copies(state, player, parent) > 0: return true
	return false

## Whether only points can keep the lord from researching the next copy.
static func is_open(state: ELAdventureSession, player: int, code: String) -> bool:
	var at := place(state, player, code)
	if at.is_empty(): return false
	var owned := copies(state, player, code)
	if owned > 0: return owned < COPIES
	return prerequisite_met(state, player, at) and missing(state, player, code) == 0

static func problem(state: ELAdventureSession, player: int, code: String) -> String:
	if not enabled(state) or not state.players.has(player): return "Research is not part of this game."
	var at := place(state, player, code)
	if at.is_empty(): return "This research belongs to another people."
	if copies(state, player, code) >= COPIES: return "All copies are researched."
	if not is_open(state, player, code):
		if missing(state, player, code) > 0: return "This layer is still closed."
		return "Research any one of the linked spells first." if at.parents.size() > 1 else "Research the spell before it first."
	if points(state, player) < price(state, player, code): return "Not enough research points."
	return ""

## Buys a spell, or the next copy of a known one, for every hero of the lord.
static func research(state: ELAdventureSession, player: int, code: String) -> String:
	var failure := problem(state, player, code)
	if not failure.is_empty(): return failure
	var record := data(state, player)
	var cost := price(state, player, code)
	record.points = int(record.points) - cost
	record.spent[place(state, player, code).banner] += cost
	if record.learned.has(code): record.copies[code] = int(record.copies.get(code, 0)) + 1
	else: record.learned.append(code)
	_give(state, player, code)
	_find(state, player)
	state.event.emit({"kind": "research_changed", "player": player, "spell": code})
	return ""

static func _give(state: ELAdventureSession, player: int, code: String) -> void:
	for hero: Dictionary in state.objects.values():
		if hero.get("owner") == player and hero.get("type") == "hero" and ELSpellInventory.allows(state.map.profile, hero, code):
			ELSpellInventory.add(state.map.profile, hero, code)

## Find one new spell when each layer first opens. A find waives the price,
## but respects the same banner and line requirements as a purchase.
static func _find(state: ELAdventureSession, player: int) -> void:
	var sets := banners(state, player)
	if sets.is_empty(): return
	var record := data(state, player)
	while record.found.size() < FINDS:
		var layer: int = record.found.size()
		var most := 0
		for banner in sets.size(): most = maxi(most, reach(state, player, banner))
		if most < int(ELFirstResearchTree.NEED[layer]): return
		var pool: Array[String] = []
		var waiting := false
		for banner: Dictionary in sets:
			for code: String in banner.spells:
				if int(banner.spells[code].layer) != layer or record.learned.has(code): continue
				if is_open(state, player, code): pool.append(code)
				else: waiting = true
		if pool.is_empty():
			# Repeated copies may reach a tier before any of its lines
			# are open. Keep the find until a prerequisite is learned.
			if waiting: return
			record.found.append("")
			continue
		# A private generator: no script, strategy or battle roll is spent.
		var random := RandomNumberGenerator.new()
		random.seed = hash([int(record.seed), layer])
		var code := pool[random.randi_range(0, pool.size() - 1)]
		record.found.append(code)
		record.learned.append(code)
		_give(state, player, code)

## Points a lord earns each day.
static func income(state: ELAdventureSession, player: int) -> int:
	if banners(state, player).is_empty(): return 0
	var total := BASE_POINTS
	for item: Dictionary in state.objects.values():
		if item.get("type") == "el1_spell_shop" and item.get("alive", false) and int(item.get("owner", -1)) == player:
			total += int(SHOP_POINTS[clampi(int(item.get("level", 0)), 0, SHOP_POINTS.size() - 1)])
	return total

## Points a day a held spell shop adds, by its level.
static func shop_income(shop: Dictionary) -> int:
	return int(SHOP_POINTS[clampi(int(shop.get("level", 0)), 0, SHOP_POINTS.size() - 1)])

static func earn(state: ELAdventureSession, player: int, amount: int) -> void:
	if amount <= 0 or not enabled(state) or not state.players.has(player) or banners(state, player).is_empty(): return
	_find(state, player)
	var record := data(state, player)
	record.points = int(record.points) + amount
	record.earned = int(record.earned) + amount
	state.event.emit({"kind": "research_changed", "player": player, "spell": ""})

## Night end, after the day's other income.
static func new_day(state: ELAdventureSession) -> void:
	if not enabled(state): return
	for player: int in state.players: earn(state, player, income(state, player))

## A lord's hero won a battle that killed its opponent: the points earned
## (0 where the ruleset is off or the winner is no lord's hero), which the
## after-battle box shows beside the loot. The winner's Looting skill
## multiplies them as it does a creature's loot, over the level caps too.
static func award_win(state: ELAdventureSession, victor: Dictionary, loser: Dictionary) -> int:
	var owner := int(victor.get("owner", -1))
	if owner < 1 or victor.get("type") != "hero" or not enabled(state) or banners(state, owner).is_empty(): return 0
	var level := maxi(1, int(loser.get("level", 1)))
	var amount := mini(30, 8 + 2 * level) if loser.get("type") == "monster" else mini(50, 15 + 3 * level)
	amount = int(float(amount) * ELFirstMonsters.loot_multiplier(victor))
	earn(state, owner, amount)
	return amount

## Whether the lord's points pay for a spell it does not know yet. Further
## copies do not count: nearly always one could be had.
static func affordable(state: ELAdventureSession, player: int) -> bool:
	if not enabled(state): return false
	var have := points(state, player)
	for banner: Dictionary in banners(state, player):
		for code: String in banner.spells:
			if copies(state, player, code) == 0 and price(state, player, code) <= have and is_open(state, player, code): return true
	return false

# --- Taking spells ---------------------------------------------------------------

## Every spell the lord knows from research, in order.
static func unlocked(state: ELAdventureSession, player: int) -> Array[String]:
	var result: Array[String] = []
	result.assign(_record(state, player).get("learned", []))
	return result

## The researched copies for a hero that joins the lord, or (`missing_only`)
## those a hero lacks. Copies from shops stay separate.
static func grant(state: ELAdventureSession, hero: Dictionary, missing_only := false) -> void:
	if not enabled(state) or hero.get("type") != "hero": return
	var player := int(hero.owner)
	for code: String in unlocked(state, player):
		if not ELSpellInventory.allows(state.map.profile, hero, code): continue
		var count := copies(state, player, code)
		if missing_only: count -= hero.cards.count(code) + int(hero.spell_stock.get(code, 0))
		ELSpellInventory.add(state.map.profile, hero, code, count)

static func stocked(state: ELAdventureSession, hero: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if not enabled(state): return result
	for code: String in unlocked(state, int(hero.owner)):
		if hero.spell_stock.has(code) and ELSpellInventory.allows(state.map.profile, hero, code): result.append(code)
	return result

# --- The rune floor ---------------------------------------------------------------

## For each slot of `cards`, whether it carries a free cast: as many slots of
## a spell, from the first, as research gave copies of it.
static func free_slots(state: ELAdventureSession, actor: Dictionary, cards: Array) -> Array[bool]:
	var result: Array[bool] = []
	result.resize(cards.size())
	result.fill(false)
	if not enabled(state) or actor.get("type") != "hero": return result
	var player := int(actor.get("owner", -1))
	var seen := {}
	for index in cards.size():
		var card := str(cards[index])
		seen[card] = int(seen.get(card, 0)) + 1
		result[index] = int(seen[card]) <= copies(state, player, card)
	return result

## The casts a hero's book enters a battle with: its runes and the floor.
static func battle_runes(state: ELAdventureSession, actor: Dictionary, uses: Array) -> Array:
	var result := uses.duplicate()
	var free := free_slots(state, actor, actor.get("cards", []))
	for index in mini(result.size(), free.size()):
		if free[index] and int(result[index]) >= 0 and int(result[index]) < ELRunes.FREE_EXCHANGE: result[index] = int(result[index]) + RUNE_FLOOR
	return result

## The runes left after a battle that began with `before` on the map and
## ended with `after` casts: the floor's casts go first and are not kept.
static func runes_after(state: ELAdventureSession, actor: Dictionary, before: Array, after: Array) -> Array:
	var result := after.duplicate()
	if not enabled(state) or actor.get("type") != "hero" or before.size() != after.size(): return result
	for index in result.size():
		if int(before[index]) >= 0: result[index] = clampi(int(after[index]), 0, int(before[index]))
	return result

# --- Computer lords -------------------------------------------------------------

## Each day, research towards useful spells and equip upgrades from reserve.
static func ai_daily(state: ELAdventureSession, player: int) -> void:
	if not enabled(state) or not state.players.has(player): return
	_find(state, player)
	while true:
		var next := ai_next(state, player)
		if next.is_empty() or not research(state, player, next).is_empty(): break
	for hero: Dictionary in ELFirstAI.heroes_of(state, player): ai_take(state, hero)

## What a spell is worth to a computer lord's heroes; 0 for one they would
## leave in the reserve.
static func _worth(profile: ELProfile, code: String) -> float:
	# Brood and army bonuses work together even when their standalone duel
	# ratings would leave the route unexplored.
	return maxf(0.0, ELFirstAIEconomy.spell_value(profile, code)) + (8.0 if code in ["STWO", "MOBE"] else 0.0)

## The banner a computer lord makes its own: the one worth most to it, under
## a leaning of the lord's own, so that lords of one people differ between
## games. It follows from the saved luck and never changes within a game.
static func ai_focus(state: ELAdventureSession, player: int) -> int:
	var random := RandomNumberGenerator.new()
	random.seed = hash([int(data(state, player).seed), "banner"])
	var best := -1
	var most := -1.0
	var sets := banners(state, player)
	for banner in sets.size():
		var total := 0.0
		for code: String in sets[banner].spells: total += _worth(state.map.profile, code)
		total *= random.randf_range(0.6, 1.4)
		if total > most:
			most = total
			best = banner
	return best

## The spell a computer lord researches next (the next copy of it, when it is
## known), or "" to save its points. It aims at the spell that brings the most
## worth for the points it and the steps before it still cost, its own banner
## first. Where the spell's layer is closed, the points that open it go to the
## best buy in that banner: a new spell, or another copy of a good one, since
## a people's early layers hold spells its heroes would leave in the reserve.
static func ai_next(state: ELAdventureSession, player: int) -> String:
	var profile := state.map.profile
	var sets := banners(state, player)
	var focus := ai_focus(state, player)
	var aim := {}
	var best := 0.0
	for banner in sets.size():
		for code: String in sets[banner].spells:
			if copies(state, player, code) > 0 or _worth(profile, code) <= 0.0: continue
			# Walk back from the target. At a join, score each possible
			# path separately. Owning either parent ends the search.
			var routes := [[code, 0, 0.0]]
			while not routes.is_empty():
				var path: Array = routes.pop_back()
				var step: String = path[0]
				var at: Dictionary = sets[banner].spells[step]
				var cost := int(path[1]) + price(state, player, step)
				var worth := float(path[2]) + _worth(profile, step)
				if not prerequisite_met(state, player, at):
					for parent: String in at.parents:
						routes.append([parent, cost, worth])
					continue
				# Points spent to open the layer buy something too.
				var short := maxi(0, missing(state, player, code) - (cost - price(state, player, code)))
				var score := worth * (AI_FOCUS if banner == focus else 1.0) / float(cost + short * 0.5)
				if score > best:
					best = score
					aim = {"step": step, "banner": banner}
	var buy := str(aim.get("step", ""))
	if buy.is_empty() or not is_open(state, player, buy): buy = _ai_buy(state, player, int(aim.get("banner", -1)))
	if buy.is_empty(): buy = _ai_buy(state, player, -1)
	# Too dear today: the points are saved for it.
	return buy if not buy.is_empty() and price(state, player, buy) <= points(state, player) else ""

## The best buy for its price among the open spells and further copies of a
## banner (-1: of all). A spell not worth a book slot counts a little: it
## still opens layers.
static func _ai_buy(state: ELAdventureSession, player: int, only: int) -> String:
	var profile := state.map.profile
	var best := ""
	var most := 0.0
	var sets := banners(state, player)
	for banner in sets.size():
		if only >= 0 and banner != only: continue
		for code: String in sets[banner].spells:
			if not is_open(state, player, code): continue
			var worth := _worth(profile, code)
			var owned := copies(state, player, code)
			# The book planner holds no third copy (ELFirstAIEconomy.MAX_COPIES).
			if owned >= ELFirstAIEconomy.MAX_COPIES: continue
			worth = worth * pow(AI_COPY, owned) if owned > 0 else maxf(worth, 0.5)
			var score := worth / float(price(state, player, code))
			if score > most:
				most = score
				best = code
	return best

## `mastered`: the researched copies, each with a free cast.
## Compress the duel ratings so that a high-rated finisher cannot buy its
## way out of the need for an opening hand. Cache card data across trials.
static func _option(profile: ELProfile, code: String, mastered: int) -> Dictionary:
	var row: Dictionary = profile.table("CombatSpells")[code]
	var unit: Dictionary = profile.table("CombatCreatures").get(code, {})
	var rating := ELFirstAIEconomy.spell_value(profile, code)
	var flags := ELCatalog.flags(unit)
	return {"code": code, "mastered": mastered, "fly": "Fly" in flags,
		"power": int(unit.get("Power", 0)), "first_strike": "FS" in flags, "cost": int(row.get("Cost", 0)),
		"body": row.get("Class") == "Creature",
		"attacker": int(unit.get("Power", 0)) > 0 and "NoAttack" not in flags,
		"rating": signf(rating) * sqrt(absf(rating)) * 2.0}

## Evaluate the resulting book in slot order. Replacing the first of two
## researched copies transfers the free cast to the next surviving copy.
static func _book_score(book: Array[Dictionary], uses: Array, color: String) -> float:
	var seen := {}
	var value := 0.0
	var early := 0
	var bodies := 0
	var spells := 0
	var attackers := 0
	var heavy := 0
	var gas := 0
	var toxins := 0
	var support := 0
	var lamias := 0
	var summoner := false
	var flyers := 0
	var quick := 0
	var first_strike := 0
	var brood := 0
	var has_stinger := false
	var removal := 0
	var symbiosis := false
	var bees := false
	var buffs := 0
	var flood := false
	var control := 0
	var rising := 0
	for i in book.size():
		var card := book[i]
		var code: String = card.code
		var copies := int(seen.get(code, 0))
		seen[code] = copies + 1
		if int(uses[i]) == 0 and copies >= int(card.mastered):
			value -= 20.0
			continue
		value += float(card.rating) + (0.75 if int(uses[i]) > 0 else 0.0)
		if copies > 0: value -= 1.5 if copies < ELFirstAIEconomy.MAX_COPIES else 6.0
		if card.cost <= 2: early += 1
		if card.cost >= ELFirstAIEconomy.HEAVY_COST: heavy += 1
		if card.body: bodies += 1
		else: spells += 1
		if card.attacker:
			attackers += 1
			if card.fly: flyers += 1
			if card.first_strike:
				first_strike += 1
				if color == "Green" and card.cost <= 2: value += float(card.power)
			if card.cost <= 3: quick += 1
			if code in ELCatalog.FIRST_RISING: rising += 1
		match code:
			"DRGS", "DPGS": gas += 1
			"WETX", "STTX", "SFGS": toxins += 1
			"MGHT", "WTLK", "AILK": support += 1
			"LMMN", "LMWA", "LMWK": lamias += 1
			"LMWD": summoner = true
			"MOBE", "MOTI":
				brood += 1
				if code == "MOBE": bees = true
			"GIFG", "GRFG": has_stinger = true
			"TWST", "HRCN": removal += 1
			"SYMB": symbiosis = true
			"STWO", "DOMN": buffs += 1
			"FLOD": flood = true
			"CHCM", "CURS", "AMNS": control += 1
	value -= 12.0 * maxi(0, heavy - ELFirstAIEconomy.MAX_HEAVY)
	var early_target := 4 if color in ["Green", "Blue", "Red"] else 5
	value += 8.0 * mini(early_target, early) + 6.0 * mini(7, bodies) + 5.0 * mini(5, attackers)
	match color:
		"Green":
			# Swarm producers turn team buffs into repeatable pressure.
			# First strike and flying let smaller attackers use that power.
			value += 3.0 * mini(3, quick) + 2.0 * mini(4, first_strike) + 2.5 * mini(4, flyers)
			# Bees cost less ether to produce. A second defensive Fingus
			# adds less to the swarm than another attacker.
			if brood > 0: value += 2.0 + (2.0 if bees else 0.0)
			value += mini(2, buffs) * minf(6.0, 0.45 * attackers + 1.5 * brood)
			# A swarm needs answers to large blockers and enemy flyers.
			# Symbiosis scales with the whole board, including spawned bees.
			if has_stinger: value += 2.0
			value += 7.0 * mini(2, removal)
			if symbiosis: value += minf(8.0, 0.6 * bodies + 2.0 * brood)
			value -= 3.0 * maxi(0, bodies - attackers - mini(1, brood) - 2)
		"Red":
			# Cheap attackers and bats backed by direct damage.
			value += 4.0 * mini(4, quick) + 3.0 * mini(3, flyers) + 4.0 * mini(3, spells)
			value += 3.0 * mini(5, early)
		"Black":
			# Creatures that return from the grave buy time for toxins.
			value += 4.0 * mini(4, spells)
			value += 1.5 * mini(2, rising) + 1.5 * mini(rising, toxins)
		"Blue":
			# Flood favours flyers. Disruption buys time to cast finishers.
			value += 3.0 * mini(4, flyers) + 2.5 * mini(3, control)
			value += 4.0 * mini(5, spells) + (mini(4, flyers) if flood else 0)
		_: value += 4.0 * mini(4, spells)
	value += 4.0 * mini(gas, toxins) + 1.5 * mini(lamias, 3 if summoner else 0)
	value -= 5.0 * maxi(0, support * 2 - bodies)
	return value

## Take the best improvement across the whole reserve, then reassess every
## exchange against the new curve. Only actual inventory moves spend copies.
static func ai_take(state: ELAdventureSession, hero: Dictionary) -> int:
	if not enabled(state): return 0
	var profile := state.map.profile
	if not ELRunes.restore(profile, hero): return 0
	var player := int(hero.owner)
	var color := ELFirstSpellShop.hero_color(profile, hero)
	# Research covers a spell's first copies: put the depleted ones there, so
	# a paid copy keeps all its own casts. Slot movement also carries the
	# cantrip below.
	var taken := 0
	var free := free_slots(state, hero, hero.cards)
	for i in hero.cards.size():
		if int(hero.rune_uses[i]) != 0 or free[i]: continue
		for first in i:
			if hero.cards[first] == hero.cards[i] and free[first] and int(hero.rune_uses[first]) > 0:
				if ELSpellInventory.reorder_book(profile, hero, first, i): taken += 1
				break
	var options := {}
	var playable := {}
	var book: Array[Dictionary] = []
	for slot in hero.cards.size():
		var code: String = hero.cards[slot]
		options[code] = _option(profile, code, copies(state, player, code))
		book.append(options[code])
		if int(hero.rune_uses[slot]) != 0 or options[code].mastered > 0: playable[code] = true
	for code: String in hero.spell_stock:
		if not ELSpellInventory.allows(profile, hero, code): continue
		options[code] = _option(profile, code, copies(state, player, code))
		if options[code].mastered > 0 or int(hero.rune_stock[code].max()) != 0: playable[code] = true
	# Keep a balanced opening until the arsenal can support a specialist
	# plan. Early Kinets in particular still need their defensive walls.
	if color == "Green" and not playable.has("STWO") and not playable.has("DOMN"): color = ""
	if color == "Blue" and not playable.has("FLOD") and not playable.has("CHCM"): color = ""
	var limit := ELSpellInventory.book_size(profile)
	while taken < limit * 2:
		var uses: Array = hero.rune_uses.duplicate()
		var best := _book_score(book, uses, color) + AI_GAIN
		var choice := ""
		var target := -1
		var reserve := -1
		var room := book.size() < limit
		if room: uses.append(0)
		for code: String in hero.spell_stock:
			if not options.has(code): continue
			var loads: Array = hero.rune_stock[code]
			var load_count := int(loads.max())
			if load_count == 0 and hero.cards.count(code) >= int(options[code].mastered): continue
			for i in range(book.size() if room else 0, uses.size()):
				if room:
					book.append(options[code])
				else:
					if load_count < 0 and (int(uses[i]) < 0 or not str(ELRunes.under(hero)[i]).is_empty()): continue
					book[i] = options[code]
				uses[i] = load_count
				var score := _book_score(book, uses, color)
				if score > best:
					best = score
					choice = code
					target = i
					reserve = loads.find(load_count)
				if room: book.pop_back()
				else:
					book[i] = options[hero.cards[i]]
					uses[i] = hero.rune_uses[i]
		if choice.is_empty() or not ELSpellInventory.equip(profile, hero, choice, reserve, target).is_empty(): break
		if room: book.append(options[choice])
		else: book[target] = options[choice]
		taken += 1
	if taken > 0: state.event.emit({"kind": "inventory_changed", "id": int(hero.uid)})
	return taken

# --- Saves -----------------------------------------------------------------------

static func restore(state: ELAdventureSession) -> String:
	const BAD := "Invalid saved research."
	for player: int in state.players:
		var raw: Variant = state.players[player].get("research")
		if raw == null: continue
		if not raw is Dictionary or not ELLuaSave._integer(raw.get("version"), 1, VERSION): return BAD
		for field: String in ["points", "earned"]:
			if not ELLuaSave._integer(raw.get(field), 0, 100000000): return BAD
		if int(raw.version) == 1:
			var old := _from_version_1(state, player, raw)
			if old.is_empty(): return BAD
			state.players[player].research = old
			# The oldest saves used virtual copies and shared shop knowledge.
			if raw.has("known"):
				for hero: Dictionary in state.objects.values():
					if hero.get("owner") == player: grant(state, hero, true)
			if enabled(state): _find(state, player)
			continue
		if not raw.get("learned") is Array or not raw.get("found") is Array or not raw.get("copies") is Dictionary or not ELLuaSave._integer(raw.get("seed"), 0, 0x7fffffff): return BAD
		if raw.learned.size() > 10000 or raw.found.size() > FINDS: return BAD
		var kept := {"version": VERSION, "points": int(raw.points), "earned": int(raw.earned), "learned": [], "copies": {}, "found": [], "seed": int(raw.seed)}
		for code: Variant in raw.learned:
			if not code is String: return BAD
			# A spell a later version of the banners no longer has is dropped.
			if not place(state, player, code).is_empty() and not kept.learned.has(code): kept.learned.append(code)
		for code: Variant in raw.copies:
			if not ELLuaSave._integer(raw.copies[code], 0, COPIES - 1): return BAD
			if kept.learned.has(code) and int(raw.copies[code]) > 0: kept.copies[code] = int(raw.copies[code])
		for code: Variant in raw.found:
			if not code is String: return BAD
			kept.found.append(code)
		if int(raw.version) == 2:
			kept.spent = _legacy_spent(kept)
		else:
			if not raw.get("spent") is Array or raw.spent.size() != 3: return BAD
			kept.spent = []
			for amount: Variant in raw.spent:
				if not ELLuaSave._integer(amount, 0, 100000000): return BAD
				kept.spent.append(int(amount))
		state.players[player].research = kept
	return ""

## Version 2 counted copies at 1x, 2x and 4x, less the first if found.
static func _legacy_spent(record: Dictionary) -> Array[int]:
	var result: Array[int] = [0, 0, 0]
	for banner in ELFirstResearchTree.VERSION_2.size():
		var prices: Dictionary = ELFirstResearchTree.VERSION_2[banner]
		for price_paid: int in prices:
			for code: String in prices[price_paid].split(" "):
				if not record.learned.has(code): continue
				var count := 1 + int(record.copies.get(code, 0))
				result[banner] += price_paid * ((1 << count) - 1 - int(record.found.has(code)))
	return result

## Version 1 kept the IDs of the nodes done. Their spells stay known, as if
## bought one by one; the heroes hold their copies already.
static func _from_version_1(state: ELAdventureSession, player: int, raw: Dictionary) -> Dictionary:
	if not raw.get("done") is Array or raw.done.size() > 10000: return {}
	var result := _blank()
	result.points = int(raw.points)
	result.earned = int(raw.earned)
	for id: Variant in raw.done:
		if not ELLuaSave._integer(id, 0, 1000000): return {}
		for code: String in str(ELFirstResearchTree.VERSION_1.get(int(id), "")).split(" ", false):
			if not place(state, player, code).is_empty() and not result.learned.has(code): result.learned.append(code)
	result.spent = _legacy_spent(result)
	return result
