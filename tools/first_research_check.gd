extends "res://../tools/global_spells_effects_check.gd"
## The optional research ruleset (ELFirstResearch) against the original data:
## the banners, the daily and battle income, what opens layers, free spells,
## further copies, the copies heroes take, the rune floor, computer lords, the
## off-by-default guard and saves, those of version 1 included.
##   godot --headless --path game --script ../tools/first_research_check.gd
## Needs the original game's files (user://profiles.json). Nothing is saved.

func _run() -> void:
	await process_frame
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	profile = ELProfile.new()
	if paths is not Dictionary or not paths.has("el1") or not profile.mount("el1", str(paths.el1)):
		print("SKIP: no first-game files configured (user://profiles.json)")
		_finish()
		return
	_tree()
	if not _world():
		check(false, "the test map %s starts with three castles" % MAP)
		_finish()
		return
	_off()
	_income_and_research()
	_finds()
	_taking()
	_trades()
	_computer()
	_floor()
	_saves()
	_paid_reserve()
	_full_books()
	_burn()
	_finish()

func _finish() -> void:
	print("FIRST RESEARCH: %d failure(s)" % failures.size())
	if state != null: state.close()
	quit(0 if failures.is_empty() else 1)

func _tree() -> void:
	var spells: Dictionary = profile.table("CombatSpells")
	var untranslated: Array[String] = []
	for color: String in ["Red", "Black", "Green", "Blue"]:
		var sets := ELFirstResearchTree.banners(color)
		var seen := {}
		var sound := sets.size() == 3
		for index in sets.size():
			var banner: Dictionary = sets[index]
			if ELRemakeText.russian(banner.name) == banner.name: untranslated.append(banner.name)
			var places := {}
			var layers := [0, 0, 0, 0, 0]
			for code: String in banner.spells:
				var at: Dictionary = banner.spells[code]
				layers[at.layer] += 1
				if seen.has(code) or places.has([at.layer, at.column]) or int(at.column) >= ELFirstResearchTree.COLUMNS or int(at.banner) != index: sound = false
				if not spells.has(code) or spells[code].get("Color") != color or not ELFirstResearch._takeable(profile, code): sound = false
				seen[code] = true
				places[[at.layer, at.column]] = true
				# A line runs up one column, behind no other spell.
				if not at.after.is_empty():
					if not banner.spells.has(at.after) or int(banner.spells[at.after].layer) >= int(at.layer) or int(banner.spells[at.after].column) != int(at.column): sound = false
					else:
						for other: Dictionary in banner.spells.values():
							if int(other.column) == int(at.column) and int(other.layer) < int(at.layer) and int(other.layer) > int(banner.spells[at.after].layer): sound = false
			# No banner can leave a lord without a way to the next layer.
			var below := 0
			for layer in 5:
				if layers[layer] < 2 or below < int(ELFirstResearchTree.NEED[layer]): sound = false
				below += int(layers[layer]) * int(ELFirstResearchTree.PRICE[layer])
		var missing: Array[String] = []
		for code: String in spells:
			if spells[code].get("Color") == color and ELFirstResearch._takeable(profile, code) and not seen.has(code): missing.append(code)
		check(sound and missing.is_empty(), "%s: three banners hold each of its %d shop spells once, every line and layer sound (%s)" % [color, seen.size(), missing])
	check(untranslated.is_empty() and ELRemakeText.russian(ELFirstResearch.HELP) != ELFirstResearch.HELP, "the banners and the help have Russian text (%s)" % [untranslated])
	var old := true
	for id: int in ELFirstResearchTree.VERSION_1:
		for code: String in ELFirstResearchTree.VERSION_1[id].split(" "):
			if not spells.has(code): old = false
	check(old and ELFirstResearchTree.VERSION_1.size() == 101, "version 1's nodes are kept for its saves")

## The cheapest open spell the lord does not know, or "".
func _open_spell(player: int, layer := -1) -> String:
	for banner: Dictionary in ELFirstResearch.banners(state, player):
		for code: String in banner.spells:
			if (layer < 0 or int(banner.spells[code].layer) == layer) and ELFirstResearch.copies(state, player, code) == 0 and ELFirstResearch.is_open(state, player, code): return code
	return ""

func _off() -> void:
	check(not ELFirstResearch.enabled(state) and state.research.is_empty(), "the ruleset is off unless chosen")
	ELFirstResearch.new_day(state)
	ELFirstResearch.ai_daily(state, b)
	var hero := _hero(a)
	ELFirstResearch.award_win(state, hero, {"type": "monster"})
	var untouched := true
	for player: int in state.players:
		if state.players[player].has("research"): untouched = false
	check(untouched and ELFirstResearch.stocked(state, hero).is_empty() and not ELFirstResearch.research(state, a, ELFirstResearch.banners(state, a)[0].spells.keys()[0]).is_empty(), "off: no points, no research, nothing to take")
	state.tutorial = true
	ELFirstResearch.configure(state, true)
	check(not ELFirstResearch.enabled(state), "the tutorial refuses the ruleset")
	state.tutorial = false
	state.scenario.campaign = "campaign01"
	ELFirstResearch.configure(state, true)
	check(ELFirstResearch.enabled(state), "a campaign mission accepts it")
	ELFirstResearch.configure(state, false)
	state.scenario.campaign = false
	check(not ELSettings.new().values.research_rules, "the global preference is off at first")
	ELFirstResearch.configure(state, true)
	check(ELFirstResearch.enabled(state), "a single mission accepts it")

func _shops() -> Array:
	return state.objects.values().filter(func(item: Dictionary) -> bool: return item.get("type") == "el1_spell_shop" and item.get("alive", false))

func _income_and_research() -> void:
	var shops := _shops()
	for shop: Dictionary in shops: shop.owner = -1
	check(ELFirstResearch.income(state, a) == ELFirstResearch.BASE_POINTS, "a lord without shops earns the castle's points")
	if not shops.is_empty():
		shops[0].owner = a
		shops[0].level = 2
		check(ELFirstResearch.income(state, a) == ELFirstResearch.BASE_POINTS + 9, "a held shop of the third level adds 9")
		shops[0].level = 0
	ELFirstResearch.new_day(state)
	check(ELFirstResearch.points(state, a) == ELFirstResearch.income(state, a) and ELFirstResearch.points(state, b) == ELFirstResearch.BASE_POINTS, "night end pays every lord")
	var known := ELFirstResearch.unlocked(state, a)
	check(known.size() == 1 and ELFirstResearch.found(state, a, known[0]) and ELFirstResearch.spent(state, a) == [0, 0, 0], "one spell of the first layer is free from the start (%s)" % [known])
	var root := _open_spell(a)
	var price := ELFirstResearch.price(state, a, root)
	ELFirstResearch.data(state, a).points = price - 1
	check(price == 20 and ELFirstResearch.research(state, a, root) == "Not enough research points.", "a spell needs its points")
	ELFirstResearch.data(state, a).points = 1000
	var banner: Dictionary = ELFirstResearch.banners(state, a)[ELFirstResearch.place(state, a, root).banner]
	var second := ""
	for code: String in banner.spells:
		if int(banner.spells[code].layer) == 1 and banner.spells[code].after.is_empty(): second = code
	check(ELFirstResearch.research(state, a, second) == "This layer is still closed." and ELFirstResearch.missing(state, a, second) == 60, "a closed layer sells nothing")
	ELFirstResearch.data(state, a).points = price + 4
	check(ELFirstResearch.research(state, a, root).is_empty() and ELFirstResearch.points(state, a) == 4 and ELFirstResearch.copies(state, a, root) == 1, "research spends the points")
	check(ELFirstResearch.unlocked(state, a).has(root) and not ELFirstResearch.unlocked(state, b).has(root), "its spell is that lord's alone")
	var foreign := "WLAR" if state.players[a].color != "Blue" else "DRAT"
	check(ELFirstResearch.research(state, a, foreign) == "This research belongs to another people.", "another people's spells are closed")
	var hero := _hero(a)
	var before := ELFirstResearch.points(state, a)
	ELFirstResearch.award_win(state, hero, {"type": "monster"})
	ELFirstResearch.award_win(state, hero, {"type": "hero"})
	ELFirstResearch.award_win(state, {"type": "monster", "owner": 0}, hero)
	check(ELFirstResearch.points(state, a) == before + 28, "won battles pay; neutral winners earn nothing")
	for row in [["monster", 5, 18], ["monster", 20, 30], ["hero", 5, 30], ["hero", 20, 50]]:
		check(ELFirstResearch.award_win(state, hero, {"type": row[0], "level": row[1]}) == row[2], "level reward %s" % [row])
	# The winner's Looting skill pays as it does for a creature's loot.
	var skills: Dictionary = hero.get("skills", {}).duplicate()
	for row in [[0, "monster", 5, 27], [1, "monster", 5, 40], [2, "monster", 20, 90], [2, "hero", 20, 150]]:
		hero.skills = skills.duplicate()
		hero.skills.SRCH = row[0]
		var held := ELFirstResearch.points(state, a)
		check(ELFirstResearch.award_win(state, hero, {"type": row[1], "level": row[2]}) == row[3] and ELFirstResearch.points(state, a) == held + row[3], "Looting reward %s" % [row])
	hero.skills = skills

## Layers, copies and free spells, on the other lord's record, which is put back.
func _finds() -> void:
	var record := ELFirstResearch.data(state, b)
	var kept := record.duplicate(true)
	record.points = 100000
	var hero := _hero(b)
	var free: String = record.found[0]
	check(hero.cards.count(free) + int(hero.spell_stock.get(free, 0)) == 1, "a hero has the free spell")
	# A copy of a found spell costs a second copy's price, and opens layers.
	var home := int(ELFirstResearch.place(state, b, free).banner)
	check(ELFirstResearch.price(state, b, free) == 40 and ELFirstResearch.research(state, b, free).is_empty() and ELFirstResearch.spent(state, b)[home] == 40, "a second copy costs double and counts as points spent")
	check(ELFirstResearch.reach(state, b, home) == 40 and ELFirstResearch.reach(state, b, (home + 1) % 3) == 20, "points count fully in their banner and half in the others")
	check(int(hero.spell_stock.get(free, 0)) == 2, "every hero gets the copy")
	check(ELFirstResearch.price(state, b, free) == 80 and ELFirstResearch.research(state, b, free).is_empty() and ELFirstResearch.research(state, b, free) == "All copies are researched." and int(hero.spell_stock[free]) == 3, "three copies at most, the third at four times the price")
	check(record.found.size() == 2 and int(ELFirstResearch.place(state, b, record.found[1]).layer) == 1, "opening layer II finds one of its spells (%s)" % [record.found])
	var luck := {}
	for trial in 2:
		record.learned = [free]
		record.copies = {free: 2}
		record.found = [free]
		ELFirstResearch._find(state, b)
		luck[record.found[1]] = true
	check(luck.size() == 1, "the luck is the record's: the same again after a reload")
	var recruit := _hero(b)
	ELFirstResearch.grant(state, recruit, true)
	check(recruit.cards.count(free) + int(recruit.spell_stock.get(free, 0)) == 3, "a new hero has all three copies")
	var order := true
	var total := 0
	var guard := 0
	while guard < 300:
		guard += 1
		var next := _open_spell(b)
		if next.is_empty(): break
		var at := ELFirstResearch.place(state, b, next)
		if ELFirstResearch.reach(state, b, at.banner) < int(ELFirstResearchTree.NEED[at.layer]) or (not at.after.is_empty() and ELFirstResearch.copies(state, b, at.after) == 0): order = false
		ELFirstResearch.research(state, b, next)
	for banner: Dictionary in ELFirstResearch.banners(state, b): total += banner.spells.size()
	check(order and ELFirstResearch.unlocked(state, b).size() == total and record.found.size() == ELFirstResearch.FINDS, "everything can be researched, in order (%d spells, 4 of them free)" % total)
	state.players[b].research = kept

func _taking() -> void:
	var hero := _hero(a)
	var book: Array = hero.cards.duplicate()
	var cards := ELFirstResearch.stocked(state, hero)
	check(not cards.is_empty(), "the researched spells of its colour are in a hero's reserve (%s)" % [cards])
	if cards.is_empty(): return
	var card: String = cards[0]
	check(hero.spell_stock[card] == 1, "one stored copy")
	check(not state.move_spell(int(hero.uid), card, -1, 0, b, 0) and hero.cards == book, "only its lord moves a hero's spells")
	check(state.move_spell(int(hero.uid), card, -1, 0, a, 0) and hero.cards[0] == card and int(hero.rune_uses[0]) == 0 and ELRunes.under(hero)[0] == book[0] and not hero.spell_stock.has(card) and ELRunes.restore(profile, hero), "put over a starting spell it comes without runes and keeps that spell under it; the book stays valid %s" % state.error)
	check(not state.move_spell(int(hero.uid), card, -1, 0, a, 1) and hero.cards[1] == book[1], "the grant cannot be duplicated")
	check(state.move_spell(int(hero.uid), "", 0, 0, a) and hero.rune_stock[card] == [0], "an empty copy stays in reserve")
	check(state.move_spell(int(hero.uid), card, -1, 0, a, 0), "re-equip the grant")
	hero.rune_uses[0] = 2
	check(state.move_spell(int(hero.uid), "", 0, 0, a) and hero.rune_stock.get(card, []) == [2] and hero.cards == book, "put away with runes the copy is kept with them")
	check(state.move_spell(int(hero.uid), card, -1, 0, a, 0) and int(hero.rune_uses[0]) == 2 and not hero.spell_stock.has(card), "and goes back into the book with them")
	hero.rune_uses[0] = 0
	check(not state.move_spell(int(hero.uid), "ZZZZ", -1, -1, a, 0) and not hero.spell_stock.has("ZZZZ"), "a spell the lord does not know is not in the reserve")
	var other := _hero(a)
	check(ELFirstResearch.stocked(state, other).has(card), "a later hero of the lord has it as well")
	var rival := _hero(b)
	check(not ELFirstResearch.stocked(state, rival).has(card), "a rival's hero has none of it")
	# Purchases belong only to the buyer.
	var mastered := ELFirstResearch.unlocked(state, a)
	var bought := ""
	for banner: Dictionary in ELFirstResearch.banners(state, a):
		for code: String in banner.spells:
			if bought.is_empty() and not mastered.has(code) and ELSpellInventory.allows(profile, hero, code): bought = code
	check(ELFirstResearch.free_slots(state, hero, [card, card, bought]) == ([true, false, false] as Array[bool]), "only the researched copy of a spell carries the free cast")
	ELFirstResearch.data(state, a).copies[card] = 1
	check(ELFirstResearch.free_slots(state, hero, [card, bought, card, card]) == ([true, false, true, false] as Array[bool]), "a second researched copy carries its own")
	ELFirstResearch.data(state, a).copies.erase(card)
	for shop: Dictionary in _shops():
		var trade := ELFirstSpellShop.new()
		if not trade.open(state, int(other.uid), int(shop.uid), true, a) or trade.stock.is_empty(): continue
		var sold := ""
		for code: String in trade.stock:
			if sold.is_empty() and not ELFirstResearch.unlocked(state, a).has(code) and not ELRunes.unlimited(profile, other, code): sold = code
		if sold.is_empty(): continue
		for kind: String in state.players[a].resources: state.players[a].resources[kind] = 100000
		check(trade.replace(0, sold) and trade.commit() and other.cards[0] == sold and not hero.spell_stock.has(sold) and not ELFirstResearch.unlocked(state, a).has(sold), "only buyer receives spell")
		break

func _trades() -> void:
	var giver := _hero(a)
	var receiver := _hero(a)
	var card := ELFirstResearch.stocked(state, giver)[0]
	var basic: String = giver.cards[0]
	receiver.x = giver.x + 3
	receiver.y = giver.y
	check(state.move_spell(giver.uid, card, -1, 0, a, 0), "equip the research grant")
	check(not ELHeroExchange.trade_spell(director, giver.uid, 0, receiver.uid, 0, a).is_empty(), "cannot pool free copies")
	ELSpellInventory.add(profile, giver, card)
	ELFirstResearch.data(state, a).copies[card] = 1
	check(not ELHeroExchange.trade_spell(director, giver.uid, 0, receiver.uid, 0, a).is_empty() and int(ELFirstSpellShop.other_copies(state, receiver).get(card, 0)) == 0, "a second researched copy is no more tradable, and raises no price")
	ELFirstResearch.data(state, a).copies.erase(card)
	giver.rune_uses[0] = 4
	check(ELHeroExchange.trade_spell(director, giver.uid, 0, receiver.uid, 0, a).is_empty() and giver.cards[0] == basic and receiver.cards[0] == card and receiver.rune_uses[0] == 4, "give a duplicate with runes over a cantrip at range three")
	receiver.x += 1
	check(not ELHeroExchange.trade_spell(director, receiver.uid, 0, giver.uid, -1, a).is_empty(), "cannot trade beyond range")
	receiver.x -= 1
	check(ELHeroExchange.trade_spell(director, receiver.uid, 0, giver.uid, -1, a).is_empty() and giver.rune_stock[card] == [0, 4], "give to reserve with runes intact")
	check(ELRunes.restore(profile, giver) and ELRunes.restore(profile, receiver), "both inventories remain valid")
	ELSpellInventory.add(profile, receiver, card)
	state.move_spell(receiver.uid, card, -1, 0, a, 0)
	var before := int(ELFirstSpellShop.other_copies(state, giver).get(card, 0))
	check(before == 1, "other heroes' research grants do not inflate shop prices")
	check(ELHeroExchange.trade_spell(director, receiver.uid, 0, giver.uid, -1, a).is_empty() and giver.rune_stock[card] == [0, 4, 0], "two stacks of two can trade a third copy to reserve")
	check(ELFirstSpellShop.other_copies(state, receiver).get(card, 0) == 2, "the donor still pays for both transferred extras")
	state.move_spell(receiver.uid, card, -1, 0, a, 0)
	state.move_spell(giver.uid, card, -1, 1, a, 0)
	check(ELHeroExchange.trade_spell(director, receiver.uid, 0, giver.uid, 0, a).is_empty() and receiver.rune_uses[0] == 4, "identical spells can still exchange rune charges")

func _computer() -> void:
	var hero_color: String = state.players[b].color
	var hero := _hero(b)
	var book: Array = hero.cards.duplicate()
	ELFirstResearch.data(state, b).points = 400
	ELFirstResearch.ai_daily(state, b)
	var record := ELFirstResearch.data(state, b)
	check(record.learned.size() > 4 and int(record.points) < 400, "a computer lord researches what it can afford (%s, %d left)" % [record.learned, record.points])
	var gained: Array = hero.cards.filter(func(code: String) -> bool: return not book.has(code))
	check(not gained.is_empty() and gained.all(func(code: String) -> bool: return ELFirstResearch.unlocked(state, b).has(code)) and hero.cards.size() == book.size() and ELRunes.restore(profile, hero), "its hero takes researched spells into the book (%s)" % [gained])
	var loaded := true
	for index in hero.cards.size():
		if gained.has(hero.cards[index]) and int(hero.rune_uses[index]) != 0: loaded = false
	check(loaded, "they arrive without runes")
	check(ELFirstAIEconomy.empty_copies(hero, state) == 0, "free research casts do not trigger an emergency rune trip")
	var again: Array = hero.cards.duplicate()
	ELFirstResearch.ai_daily(state, b)
	check(hero.cards == again, "a second day takes nothing twice")
	# With the points of a long game it never stops under a closed layer, and
	# two lords of one people with other luck do not follow one plan.
	var kept := record.duplicate(true)
	var plans := {}
	var deep := true
	for color: String in ELFirstResearchTree.BANNERS:
		state.players[b].color = color
		for luck in 6:
			state.players[b].erase("research")
			var fresh := ELFirstResearch.data(state, b)
			fresh.seed = luck
			var day := 0
			while day < 60:
				day += 1
				fresh.points += 29 if day <= 15 else 16
				while true:
					var next := ELFirstResearch.ai_next(state, b)
					if next.is_empty() or not ELFirstResearch.research(state, b, next).is_empty(): break
				if fresh.points > 400: deep = false
			var top := 0
			for code: String in fresh.learned: top += int(int(ELFirstResearch.place(state, b, code).layer) == 4)
			if top == 0: deep = false
			plans[[color, ELFirstResearch.ai_focus(state, b)]] = true
			if luck < 2: print("  computer %s: %d spells, %d copies, %d of the top layer, banners %s" % [color, fresh.learned.size(), fresh.copies.size(), top, ELFirstResearch.spent(state, b)])
	check(deep, "computer lords reach the top layer within 60 days and do not hoard")
	check(plans.size() > 5, "lords of one people choose different banners (%d of 12 seen)" % plans.size())
	state.players[b].color = hero_color
	state.players[b].research = kept

func _floor() -> void:
	var hero := _hero(a)
	var rival := _hero(b)
	var mastered := ELFirstResearch.unlocked(state, a)
	var learnt: Array = profile.table("CombatSpells").keys().filter(func(code: String) -> bool: return not mastered.has(code) and ELFirstResearch._takeable(profile, code) and ELSpellInventory.allows(profile, hero, code))
	if mastered.is_empty() or learnt.is_empty() or not ELFirstResearch.stocked(state, hero).has(mastered[0]):
		check(false, "the rune floor case needs a researched spell and one learnt in a shop")
		return
	# Slot 0: a researched spell with three runes; slot 1: a spell only known
	# from a shop; slot 2: a second copy of the researched one.
	var cards := [mastered[0], learnt[0], mastered[0]]
	ELSpellInventory.add(profile, hero, learnt[0])
	ELSpellInventory.add(profile, hero, mastered[0])
	for slot in 3:
		state.move_spell(int(hero.uid), cards[slot], -1, 0, a, slot)
	hero.rune_uses[0] = 3
	var map_runes: Array = hero.rune_uses.duplicate()
	var encounter := ELAdventureEncounter.new()
	check(encounter.prepare(state, int(hero.uid), int(rival.uid)) and encounter.battle != null, "floor: a battle between two lords' heroes prepares (%s)" % encounter.error)
	if encounter.battle == null: return
	var uses: Array = encounter.battle.heroes[0].spell_uses
	var cantrips_kept := true
	for index in range(1, uses.size()):
		if int(uses[index]) != int(map_runes[index]): cantrips_kept = false
	check(hero.cards.slice(0, 3) == cards and int(uses[0]) == 4 and int(uses[1]) == 0 and int(uses[2]) == 0 and cantrips_kept and hero.rune_uses == map_runes, "floor: a researched spell enters the battle with one cast beyond its runes, once for its one copy; a shop spell and a bought copy get none (%s); the map's runes are unchanged" % [uses.slice(0, 3)])
	var marks: Array = encounter.battle.heroes[0].get("free_casts", [])
	check(marks.size() == uses.size() and marks[0] == true and marks.count(true) == 1 and ELFirstResearch.free_slots(state, hero, hero.cards)[0], "floor: the battle and the book know which slot carries the free cast, to mark it")
	_draw_priority(encounter.battle.heroes[0])
	var kept_battle := ELDuel.new()
	var saved: Variant = JSON.parse_string(JSON.stringify({"format": "etherlords-duel", "version": 1, "state": encounter.battle.snapshot(), "session": {}}, "", true, true))
	check(kept_battle.restore(profile, saved) and kept_battle.heroes[0].get("free_casts", []).count(true) == 1, "floor: a saved battle loads with the mark (%s)" % kept_battle.error)
	# Slot 0 is cast twice (the free cast, then a rune).
	uses[0] = int(uses[0]) - 2
	encounter.write_back_runes()
	check(int(hero.rune_uses[0]) == 2 and int(hero.rune_uses[1]) == 0 and ELRunes.restore(profile, hero), "floor: the first cast is free, the second spends a rune, and no free cast is kept (%s)" % [hero.rune_uses.slice(0, 3)])
	var unused := ELAdventureEncounter.new()
	unused.prepare(state, int(hero.uid), int(rival.uid))
	var kept: Array = hero.rune_uses.duplicate()
	unused.write_back_runes()
	check(hero.rune_uses == kept, "floor: a battle with nothing cast leaves the runes as they were")
	state.research.enabled = false
	var plain := ELAdventureEncounter.new()
	plain.prepare(state, int(hero.uid), int(rival.uid))
	check(plain.battle != null and plain.battle.heroes[0].spell_uses == hero.rune_uses, "floor: off with the ruleset, a battle has the map's runes exactly")
	plain.battle.heroes[0].spell_uses[0] = 0
	plain.write_back_runes()
	check(int(hero.rune_uses[0]) == 0, "floor: off, the battle's count is written back as before")
	state.research.enabled = true

func _draw_priority(actor: Dictionary) -> void:
	var hero := actor.duplicate(true)
	var spells := profile.table("CombatSpells")
	var pick_paid := func(_size: int) -> int: return 2
	hero.hand_slots.clear()
	hero.drawn.clear()
	hero.spell_uses[2] = 2
	var first := ELSpellCharges.choose_el1(hero, spells, pick_paid)
	check(first.slot == 0 and hero.drawn == [0] and hero.spell_uses[2] == 2, "drawing the paid duplicate gives the free copy first")
	hero.hand_slots.append(first.slot)
	var second := ELSpellCharges.choose_el1(hero, spells, func(_size: int) -> int: return 1)
	check(second.slot == 2 and hero.drawn == [0, 2], "the paid copy remains available in the same cycle")
	hero.drawn.clear()
	check(ELSpellCharges.choose_el1(hero, spells, pick_paid).slot == 2, "a held free copy cannot be claimed again next cycle")
	hero.hand_slots.clear()
	hero.drawn.clear()
	hero.spell_uses[2] = 0
	check(ELSpellCharges.choose_el1(hero, spells, pick_paid).slot == -1 and hero.drawn == [2], "a spent slot still draws its own cantrip")
	hero.drawn.clear()
	hero.spell_uses[2] = 2
	hero.free_casts[0] = false
	check(ELSpellCharges.choose_el1(hero, spells, pick_paid).slot == 2, "normal random order resumes after the free cast")

func _saves() -> void:
	var codec := ELAdventureSave.new()
	var document := codec.encode(director, {})
	check(not document.is_empty(), "save: the game with research encodes (%s)" % codec.error)
	if document.is_empty(): return
	var text := JSON.stringify(document, "", true, true)
	var restored := codec.decode(JSON.parse_string(text), {"el1": profile})
	check(not restored.is_empty(), "save: it loads back (%s)" % codec.error)
	if not restored.is_empty():
		var next: ELAdventureSession = restored.state
		check(ELFirstResearch.enabled(next) and ELFirstResearch.data(next, a) == ELFirstResearch.data(state, a) and ELFirstResearch.unlocked(next, b) == ELFirstResearch.unlocked(state, b) and typeof(ELFirstResearch.data(next, a).seed) == TYPE_INT, "save: the ruleset, points and research survive")
		next.close()
	# Version 1: the nodes done become known spells; the copies heroes hold stay.
	var node := -1
	for id: int in ELFirstResearchTree.VERSION_1:
		if node < 0 and not ELFirstResearch.place(state, a, ELFirstResearchTree.VERSION_1[id].left(4)).is_empty(): node = id
	var taught: PackedStringArray = ELFirstResearchTree.VERSION_1[node].split(" ")
	for virtual: bool in [false, true]:
		var legacy: Variant = JSON.parse_string(text)
		legacy.world.research.version = 1
		for player: Dictionary in legacy.players:
			if not player.has("research"): continue
			player.research = {"version": 1, "points": 7, "earned": 90, "done": [node, 9999]}
			# The oldest saves used virtual copies and endless shop stock.
			if virtual: player.research.known = ["TIWR"]
		var migrated := codec.decode(JSON.parse_string(JSON.stringify(legacy)), {"el1": profile})
		check(not migrated.is_empty(), "a version 1 save loads (%s)" % codec.error)
		if migrated.is_empty(): continue
		var next: ELAdventureSession = migrated.state
		var record := ELFirstResearch.data(next, a)
		check(int(record.version) == 2 and record.points == 7 and Array(taught).all(func(code: String) -> bool: return ELFirstResearch.copies(next, a, code) == 1) and record.found.size() > 0 and not record.has("done") and ELFirstResearch.enabled(next), "its points and spells are kept, and the first layer's free spell is dealt (%s)" % [record.learned])
		var sound := true
		for actor: Dictionary in next.objects.values():
			if actor.get("type") != "hero" or actor.owner != a: continue
			var previous := state.object(actor.uid)
			for code: String in record.learned:
				if not ELSpellInventory.allows(profile, actor, code): continue
				var count: int = previous.cards.count(code) + previous.spell_stock.get(code, 0)
				if virtual and not record.found.has(code): count = maxi(1, count)
				if actor.cards.count(code) + actor.spell_stock.get(code, 0) != count + int(record.found.has(code)): sound = false
		check(sound, "heroes keep their copies and gain only the free spell" + (", and the virtual ones become real" if virtual else ""))
		next.close()
	var old: Variant = JSON.parse_string(text)
	old.world.erase("research")
	for player: Dictionary in old.players: player.erase("research")
	var older := codec.decode(old, {"el1": profile})
	check(not older.is_empty(), "save: a save from before the ruleset loads (%s)" % codec.error)
	if not older.is_empty():
		check(not ELFirstResearch.enabled(older.state), "save: there the ruleset is off")
		older.state.close()
	var bad: Variant = JSON.parse_string(text)
	bad.world.research = {"version": 99, "enabled": true}
	check(codec.decode(JSON.parse_string(JSON.stringify(bad)), {"el1": profile}).is_empty(), "save: an unknown ruleset version is refused")
	for field: Array in [["learned", "DRAT"], ["copies", {"DRAT": 9}], ["found", [1]], ["seed", -4]]:
		bad = JSON.parse_string(text)
		for player: Dictionary in bad.players:
			if player.has("research"): player.research[field[0]] = field[1]
		check(codec.decode(JSON.parse_string(JSON.stringify(bad)), {"el1": profile}).is_empty(), "save: a broken %s is refused" % field[0])

func _paid_reserve() -> void:
	var record := ELFirstResearch.data(state, b)
	var learned: Array = record.learned
	record.learned = []
	var hero := _hero(b)
	var code := ""
	for candidate: String in profile.table("CombatSpells"):
		if ELSpellInventory.allows(profile, hero, candidate) and ELFirstAIEconomy.spell_value(profile, candidate) > 10:
			code = candidate
			break
	ELSpellInventory.add(profile, hero, code, 2)
	hero.rune_stock[code] = [0, 3]
	ELFirstResearch.ai_take(state, hero)
	var index: int = hero.cards.find(code)
	check(index >= 0 and hero.rune_uses[index] == 3 and hero.rune_stock[code] == [0], "the planner takes the loaded shop copy and leaves the empty one")
	record.learned = learned

func _full_books() -> void:
	for color: String in ELFirstResearchTree.BANNERS:
		state.players[b].color = color
		state.players[b].erase("research")
		for banner: Dictionary in ELFirstResearch.banners(state, b): ELFirstResearch.data(state, b).learned.append_array(banner.spells.keys())
		var hero := _hero(b)
		ELFirstResearch.grant(state, hero, true)
		ELFirstResearch.ai_take(state, hero)
		var early := 0
		var heavy := 0
		var bodies := 0
		var free := ELFirstResearch.free_slots(state, hero, hero.cards)
		var playable := true
		for i in hero.cards.size():
			var row: Dictionary = profile.table("CombatSpells")[hero.cards[i]]
			if row.Cost <= 2: early += 1
			if row.Cost >= 5: heavy += 1
			if row.Class == "Creature": bodies += 1
			if hero.rune_uses[i] == 0 and not free[i]: playable = false
		check(playable and early >= 4 and bodies >= 6 and heavy <= 5 and hero.cards.size() == 15 and ELRunes.restore(profile, hero), "%s full arsenal: %d early, %d creatures, %d heavy (%s)" % [color, early, bodies, heavy, hero.cards])
		var cards: Array = hero.cards
		match color:
			"Green":
				check((cards.has("STWO") or cards.has("DOMN")) and (cards.has("MOTI") or cards.has("MOBE")), "Vitals support their brood with an army bonus")
				check(cards.has("SYMB") and (cards.has("TWST") or cards.has("HRCN")), "Vitals can heal off a crowded board and remove a blocker")
			"Red":
				check(cards.has("BATT") and (cards.has("GBAT") or cards.has("VBAT")) and cards.has("COMT"), "Chaots pair flying attackers with direct damage")
			"Black":
				check(cards.has("MNHP") and (cards.has("STTX") or cards.has("WETX")), "Synthets combine recurring creatures and toxins")
			"Blue":
				check(cards.has("FLOD") and cards.has("CHCM") and cards.has("BUDG"), "Kinets use disruption alongside flying finishers")
		check(ELFirstResearch.ai_take(state, hero) == 0, color + " book is stable on reconsideration")

func _burn() -> void:
	var fixtures := preload("res://../tools/duel_fixtures.gd")
	var spec := {"heroes": [{"health": 2, "mana": 4, "hand": ["LSDS"], "spec": "NONE"},
		{"health": 1, "level": 1, "turns": 12, "skills": {}, "enchantments": ["MNBN", "DRGS", "DRGS"]}],
		"creatures": [{"card": "TIWR", "owner": 0, "power": 0}]}
	var duel := fixtures.build(profile, spec)
	check(duel.creature_stats(duel.creatures[2]).x == 0, "gas shuts down the attacker")
	for i in 10:
		if duel.phase == ELDuel.Phase.FINISHED or duel.attacker != 0: break
		ELPracticeAI.step(duel)
	check(duel.winner == 0 and duel.heroes[0].health > 0 and duel.attacks.is_empty(), "Timidity spends excess ether and wins on disturbance")
	spec.heroes[0].hand = []
	spec.heroes[0].enchantments = ["LSDS", "LSDS"]
	spec.heroes[0].mana = 5
	spec.heroes[1].turns = 1
	duel = fixtures.build(profile, spec)
	for i in 4: ELPracticeAI.step(duel)
	check(duel.heroes[0].mana == 1 and duel.attacks.is_empty() and ELCombatSearch.burn_response(duel, false, true).is_empty(), "two taxes per declaration, free recall, no loop at one ether")
	spec.heroes[0].enchantments.append("MNTH")
	duel = fixtures.build(profile, spec)
	check(ELCombatSearch.burn_response(duel, false, true).is_empty(), "no lethal thorn payments")
	spec.heroes[0].enchantments = ["LSDS"]
	spec.creatures[0].flags = ["Berserk"]
	duel = fixtures.build(profile, spec)
	check(ELCombatSearch.burn_response(duel, false, true).is_empty(), "a forced attacker cannot be recycled")
