extends "res://../tools/global_spells_effects_check.gd"
## The optional research ruleset (ELFirstResearch) against the original data:
## the tree it builds from ResearchTree, the daily and battle income, lord-wide
## unlocks, the free copy a hero takes, the rune floor, computer lords, the off-by-default
## guard and saves.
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
	var tree := ELFirstResearch.tree(profile)
	var nodes: Dictionary = tree.nodes
	var spells: Dictionary = profile.table("CombatSpells")
	check(tree.colors.keys().size() == 4 and tree.colors.has("Blue"), "all four peoples have a branch (%s)" % [tree.colors.keys()])
	var sound := true
	var summary := {}
	for id: int in nodes:
		var node: Dictionary = nodes[id]
		if not summary.has(node.color): summary[node.color] = {"nodes": 0, "spells": 0, "free": 0, "cost": 0, "foreign": 0}
		var line: Dictionary = summary[node.color]
		line.nodes += 1
		line.spells += node.spells.size()
		line.cost += int(node.cost)
		if node.spells.is_empty():
			line.free += 1
			if int(node.cost) != 0 or node.children.is_empty(): sound = false
		for parent: int in node.parents:
			if not nodes.has(parent) or nodes[parent].color != node.color or int(nodes[parent].depth) >= int(node.depth): sound = false
		for code: String in node.spells:
			if not spells.has(code) or spells[code].get("Rarity") == "Cantrip" or str(spells[code].get("Use", "+")) != "+": sound = false
			if spells[code].get("Color") != node.color: line.foreign += 1
	for color: String in summary: print("  %s: %s" % [color, summary[color]])
	check(sound, "every node has working spells or is a free step to one; prerequisites stay in the branch and run downwards")
	check(int(summary.Red.nodes) == 25 and int(summary.Black.nodes) == 25 and int(summary.Green.nodes) == 24, "the original branches keep all their nodes")
	var empty := 0
	var dead := 0
	var foreign := 0
	for color: String in summary:
		empty += int(summary[color].free)
		foreign += int(summary[color].foreign)
	for node: Dictionary in nodes.values(): dead += node.dead.size()
	check(empty == 0 and dead == 0 and foreign == 0, "every node teaches spells its own people's heroes can take (%d empty, %d missing codes, %d of another people)" % [empty, dead, foreign])
	var titles := {}
	var untranslated: Array[String] = []
	for node: Dictionary in nodes.values():
		var title := ELFirstResearch.title(node)
		titles[title] = true
		if ELRemakeText.russian(title) == title: untranslated.append(title)
	check(titles.size() == nodes.size() and untranslated.is_empty() and ELFirstResearch.title(nodes[0]) == "Careless Powers", "every node has its own shown name and a Russian one (%s)" % [untranslated])
	var cave := -1
	var vitality := -1
	for id: int in nodes:
		if nodes[id].name == "Cave Dwellers": cave = id
		if nodes[id].name == "Natures Vitality": vitality = id
	check(cave >= 0 and nodes[cave].parents.size() == 2 and vitality >= 0 and nodes[vitality].parents.size() == 3, "the two misspelt prerequisites resolve")
	var blue: Array = tree.colors.Blue
	var seen := {}
	var sound_blue := true
	for id: int in blue:
		if not nodes[id].remake or not nodes[id].dead.is_empty() or nodes[id].spells.is_empty(): sound_blue = false
		for code: String in nodes[id].spells:
			if seen.has(code) or spells[code].get("Color") != "Blue": sound_blue = false
			seen[code] = true
	var shop := 0
	for code: String in spells:
		if spells[code].get("Color") == "Blue" and ELFirstResearch._takeable(profile, code):
			shop += 1
			if not seen.has(code): sound_blue = false
	var rows := {}
	for id: int in blue:
		var row: Array = rows.get_or_add(int(nodes[id].y), [])
		for x: int in row:
			if absi(x - int(nodes[id].x)) < 2: sound_blue = false
		row.append(int(nodes[id].x))
		if int(nodes[id].y) != int(nodes[id].depth): sound_blue = false
	check(sound_blue and seen.size() == shop and blue.size() == ELFirstResearch.KINET_BRANCH.size(), "the remake's Kinet branch holds every Kinet shop spell exactly once, each node on its own row and place (%d spells in %d nodes, %d points)" % [seen.size(), blue.size(), int(summary.Blue.cost)])
	check(not nodes.values().any(func(node: Dictionary) -> bool: return node.remake and node.color != "Blue"), "the original branches are not marked as the remake's")

func _off() -> void:
	check(not ELFirstResearch.enabled(state) and state.research.is_empty(), "the ruleset is off unless chosen")
	ELFirstResearch.new_day(state)
	ELFirstResearch.ai_daily(state, b)
	var hero := _hero(a)
	ELFirstResearch.award_win(state, hero, {"type": "monster"})
	var untouched := true
	for player: int in state.players:
		if state.players[player].has("research"): untouched = false
	check(untouched and ELFirstResearch.stocked(state, hero).is_empty() and not ELFirstResearch.research(state, a, int(ELFirstResearch.branch(state, a)[0])).is_empty(), "off: no points, no research, nothing to take")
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
	var nodes: Dictionary = ELFirstResearch.tree(profile).nodes
	var open := ELFirstResearch.open(state, a)
	check(not open.is_empty() and open.all(func(id: int) -> bool: return nodes[id].parents.is_empty()), "the roots are open at the start (%s, %s)" % [state.players[a].color, open])
	var root: int = open[0]
	for id: int in open:
		if int(nodes[id].cost) < int(nodes[root].cost): root = id
	ELFirstResearch.data(state, a).points = int(nodes[root].cost) - 1
	check(ELFirstResearch.research(state, a, root) == "Not enough research points.", "a node needs its points")
	ELFirstResearch.data(state, a).points = int(nodes[root].cost) + 4
	var child := -1
	for id: int in ELFirstResearch.branch(state, a):
		if nodes[id].parents.has(root) and not nodes[id].spells.is_empty(): child = id
	check(child >= 0 and ELFirstResearch.research(state, a, child) == "Research what leads to it first.", "a node needs its prerequisites")
	check(ELFirstResearch.research(state, a, root).is_empty() and ELFirstResearch.points(state, a) == 4 and ELFirstResearch.done(state, a, root), "research spends the points")
	check(ELFirstResearch.unlocked(state, a) == nodes[root].spells and ELFirstResearch.unlocked(state, b).is_empty(), "its spells are unlocked for that lord alone")
	check(not ELFirstResearch.research(state, a, int(ELFirstResearch.branch(state, b)[0]) if state.players[b].color != state.players[a].color else -5).is_empty(), "another people's branch is closed")
	var hero := _hero(a)
	var before := ELFirstResearch.points(state, a)
	ELFirstResearch.award_win(state, hero, {"type": "monster"})
	ELFirstResearch.award_win(state, hero, {"type": "hero"})
	ELFirstResearch.award_win(state, {"type": "monster", "owner": 0}, hero)
	check(ELFirstResearch.points(state, a) == before + 28, "won battles pay; neutral winners earn nothing")
	for row in [["monster", 5, 18], ["monster", 20, 30], ["hero", 5, 30], ["hero", 20, 50]]:
		check(ELFirstResearch.award_win(state, hero, {"type": row[0], "level": row[1]}) == row[2], "level reward %s" % [row])
	# Free steps: everything researched in a red branch passes the empty nodes.
	for player: int in state.players:
		if state.players[player].color != "Red": continue
		ELFirstResearch.data(state, player).points = 100000
		var guard := 0
		while not ELFirstResearch.open(state, player).is_empty() and guard < 200:
			ELFirstResearch.research(state, player, ELFirstResearch.open(state, player)[0])
			guard += 1
		check(ELFirstResearch.data(state, player).done.size() == ELFirstResearch.branch(state, player).size(), "the whole Chaot branch can be researched")
		ELFirstResearch.data(state, player).done = [] if player != a else [root]
		ELFirstResearch.data(state, player).points = 0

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
	check(ELFirstResearch.stocked(state, rival).is_empty(), "a rival's hero has none of it")
	# Purchases belong only to the buyer.
	var mastered := ELFirstResearch.unlocked(state, a)
	var bought := ""
	var nodes: Dictionary = ELFirstResearch.tree(profile).nodes
	for id: int in ELFirstResearch.branch(state, a):
		for code: String in nodes[id].spells:
			if bought.is_empty() and not mastered.has(code) and ELSpellInventory.allows(profile, hero, code): bought = code
	check(ELFirstResearch.free_slots(state, hero, [card, card, bought]) == ([true, false, false] as Array[bool]), "only the first copy of a researched spell carries the free cast")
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
	var hero := _hero(b)
	var book: Array = hero.cards.duplicate()
	var nodes: Dictionary = ELFirstResearch.tree(profile).nodes
	var cheapest := 1000000
	for id: int in ELFirstResearch.open(state, b): cheapest = mini(cheapest, int(nodes[id].cost))
	ELFirstResearch.data(state, b).points = cheapest + 30
	ELFirstResearch.ai_daily(state, b)
	var record := ELFirstResearch.data(state, b)
	check(not record.done.is_empty() and int(record.points) < cheapest + 30, "a computer lord researches what it can afford (%s, %d left)" % [record.done, record.points])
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
	check(hero.cards.slice(0, 3) == cards and int(uses[0]) == 4 and int(uses[1]) == 0 and int(uses[2]) == 0 and cantrips_kept and hero.rune_uses == map_runes, "floor: a researched spell enters the battle with one cast beyond its runes, once for the spell; a shop spell and a second copy get none (%s); the map's runes are unchanged" % [uses.slice(0, 3)])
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
		check(ELFirstResearch.enabled(next) and ELFirstResearch.data(next, a) == ELFirstResearch.data(state, a) and ELFirstResearch.unlocked(next, b) == ELFirstResearch.unlocked(state, b) and typeof(ELFirstResearch.data(next, a).done[0]) == TYPE_INT, "save: the ruleset, points and research survive")
		next.close()
	var legacy: Variant = JSON.parse_string(text)
	for player in legacy.players:
		if player.has("research"): player.research.known = ["TIWR"]
	var migrated := codec.decode(legacy, {"el1": profile})
	check(not migrated.is_empty(), "old virtual reserves load")
	if not migrated.is_empty():
		var next: ELAdventureSession = migrated.state
		var sound := true
		for actor: Dictionary in next.objects.values():
			if actor.get("type") != "hero" or actor.owner != a: continue
			for code in ELFirstResearch.unlocked(next, a):
				if not ELSpellInventory.allows(profile, actor, code): continue
				var previous := state.object(actor.uid)
				var count: int = previous.cards.count(code) + previous.spell_stock.get(code, 0)
				if actor.cards.count(code) + actor.spell_stock.get(code, 0) != maxi(1, count): sound = false
		check(sound and not ELFirstResearch.data(next, a).has("known"), "legacy migration retains owned copies and removes endless shop stock")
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
	check(codec.decode(bad, {"el1": profile}).is_empty(), "save: an unknown ruleset version is refused")

func _paid_reserve() -> void:
	var record := ELFirstResearch.data(state, b)
	var done: Array = record.done
	record.done = []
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
	record.done = done

func _full_books() -> void:
	for color: String in ELFirstResearch.tree(profile).colors:
		state.players[b].color = color
		ELFirstResearch.data(state, b).done = ELFirstResearch.branch(state, b).duplicate()
		var hero := _hero(b)
		ELFirstResearch.grant(state, hero, [], true)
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
