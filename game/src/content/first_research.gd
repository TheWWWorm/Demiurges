class_name ELFirstResearch
extends RefCounted
## Optional remake ruleset for single-player Etherlords I missions, in the
## campaigns and outside them (not the tutorial):
## the original's unused ResearchTree table (74 nodes; the laboratory that made
## its research points was cut with the gold economy) put to work. A lord earns
## research points each day and for won battles, spends them on the nodes of
## its colour's branch. The lord knows a spell once it is researched or once a
## hero of the lord buys it in a spell shop; a known spell is in the reserve
## of every hero of the lord, without runes and without end. Shops
## teach, research masters: only a researched spell is cast once a battle
## without spending a rune, so a shop is the quick way to know a spell and
## research the way to use it cheaply (measured: one free cast for every book
## slot paid for 87% of all casts and left the rune portals without a job).
## The original has no rule for any of this: the income, the shared knowledge,
## the free cast and the Kinets' branch (the table has none) are remake rules.
const VERSION := 1
## Points a day: for the castle, and for each held spell shop by its level.
const BASE_POINTS := 5
const SHOP_POINTS := [3, 6, 9]
## Points for a won battle, against a creature and against a hero.
const WIN_MONSTER := 10
const WIN_HERO := 25
## The rune floor: every researched spell of a hero's book enters each battle
## with this many casts beyond its runes, once for the spell however many
## copies the book holds. They are spent first and never written back, so a
## researched spell without runes is still cast once a battle and runes add
## to that.
const RUNE_FLOOR := 1
## How the free cast is shown on a spell: a "+1" in this ink in the corner of
## its book cell, and this line in its tooltip.
const FREE_INK := Color("9fe08a")
const FREE_MARK := "+1"
## The reserve's mark on a spell the lord knows: it never runs out.
const ENDLESS_MARK := "∞"
const KNOWN_TIP := "Known to your lord: always in the reserve, without runes."
const FREE_TIP := "Researched: its first cast in each battle spends no rune."
## The computer takes a spell over a book slot only for this much gain.
const AI_GAIN := 0.5
const HELP := "A ruleset built from the research tree cut from the original, for single-player Etherlords I missions, in the campaigns and outside them (not the tutorial). Each lord earns research points every day (more for each spell shop held, by its level) and for won battles, and spends them in the Research screen. The lord knows every researched spell and every spell one of its heroes has bought in a spell shop, and those spells are always in the reserve of all its heroes' spellbooks, without runes. A researched spell in a hero's book can also be cast once in each battle without spending a rune; runes pay for every other cast. Computer lords research too. The Kinets' branch is the remake's own: the original table has none. Off by default; saved with the game."
## Requirements that name no node: the likely intended one (as the wiki shows).
const INFERRED := {"wings of caves": "wing of caves", "natures venm": "natures venom"}
## The original nodes' spells where the table names a spell of another
## people (a branch's lord could research it but no hero of its colour could
## ever hold it: Vital spells among the Synthets' and Synthet spells among the
## Vitals') or codes the game has no working spell for (the eagles, the cave
## dwellers, Life Synthesis' broken list, the unused gas, mushrooms and
## reset). Each such node takes the spells of its own people that no node
## held, or a family neighbour's, so every node of every branch teaches
## spells its heroes can take. By node ID: [spells].
const SPELL_FIXES := {
	4: ["WLBR"], # Mountains wings (the eagles): Wall of Burning Stone, shown as Mountain Walls
	7: ["BATT", "GBAT"], # Wing of Caves passes its Vampire Bat on
	12: ["VBAT"], # Cave Dwellers: the cave's Vampire Bat
	32: ["NOIS", "PRFY"], # Unstable Energy: Purify for the Vital Thief
	34: ["DPGS", "SFGS"], # Gas Chemistry, without the unused gas
	36: ["SLRP", "ENAL"], # Improvements, without the Vital Blessing of the Woods
	40: ["MNHP", "HOPR", "MXHP", "MDWP"], # Mind Disruption: Mind Wipe for the Vital Ether Draw
	49: ["WKHR"], # Life Synthesis: Walking Horror
	58: ["MNDW", "CHNL", "ETTD"], # Hidden Reserves: Purifying Sacrifice for the Synthet Data Impulse
	61: ["SNCR", "SNHG"], # Natures Treasures, without the unused mushrooms
	65: ["CLSN"], # Clarity: Cleansing for the Synthet Data Surge and the unused reset
	69: ["ENLH", "ASLT"], # Inner Sight: Assault for the Synthet Data Attraction
}
## Node names the table misspells, as shown (and Mountains wings, whose
## eagles the game lacks, named for the wall it teaches instead). Every name is also shown
## in capitals and with the possessive (title); the translations look the
## shown name up (ELRemakeText).
const TITLES := {"Mountains wings": "Mountain Walls", "Energy Absorbtion": "Energy Absorption", "Focussed Powers": "Focused Powers"}
static var _trees := {}

## Whether the ruleset may be switched on for this game at all.
## Campaign missions take it as single missions do: each mission's lords
## start their research from nothing.
static func allowed(state: ELAdventureSession) -> bool:
	return state != null and state.map != null and state.map.profile.id == "el1" and not state.tutorial

static func enabled(state: ELAdventureSession) -> bool:
	return allowed(state) and bool(state.research.get("enabled", false))

static func configure(state: ELAdventureSession, on: bool) -> void:
	if not allowed(state): return
	if on: state.research = {"version": VERSION, "enabled": true}
	else: state.research = {}

## A saved session flag: absent in saves from before the ruleset (off).
static func valid(raw: Variant, edition: String) -> bool:
	if raw is Dictionary and raw.is_empty(): return true
	return edition == "el1" and raw is Dictionary and raw.get("version") == VERSION and raw.get("enabled") is bool

# --- The tree ------------------------------------------------------------------

## {nodes: {id: node}, colors: {colour: [ids]}}. A node: id, name, color, cost,
## x, y, parents, children, spells (takeable codes), dead (codes the game has
## no working spell for), depth and remake (the Kinet branch, which the
## original table lacks).
## Nodes with no working spell stay as free steps where a later node needs
## them, and are left out where nothing follows.
static func tree(profile: ELProfile) -> Dictionary:
	var key := profile.get_instance_id()
	if _trees.has(key): return _trees[key]
	var nodes := {}
	var table: Dictionary = profile.table("ResearchTree") if profile.id == "el1" else {}
	var by_name := {}
	for name: Variant in table: by_name[str(name).to_lower()] = int(table[name].get("ID", -1))
	for name: Variant in table:
		var row: Dictionary = table[name]
		var node := {"id": int(row.get("ID", -1)), "name": str(name), "color": str(row.get("Color", "")), "cost": int(row.get("Cost", 0)),
			"x": int(row.get("X", 0)), "y": int(row.get("Y", 0)), "parents": [], "children": [], "spells": [], "dead": [], "remake": false}
		for requirement: String in _list(row.get("Requirements")):
			var wanted := requirement.to_lower()
			var parent := int(by_name.get(str(INFERRED.get(wanted, wanted)), -1))
			if parent >= 0 and parent != node.id and not node.parents.has(parent): node.parents.append(parent)
		var codes: Array = SPELL_FIXES.get(node.id, _list(row.get("Spells")))
		for code: String in codes:
			# A spell of another people is left out: no hero of the branch could hold it.
			if _takeable(profile, code) and not _foreign(profile, code, node.color):
				if not node.spells.has(code): node.spells.append(code)
			elif not node.dead.has(code): node.dead.append(code)
		if node.id >= 0: nodes[node.id] = node
	for node: Dictionary in nodes.values():
		node.parents = node.parents.filter(func(id: int) -> bool: return nodes.has(id) and nodes[id].color == node.color)
	_add_blue(profile, nodes)
	_link(nodes)
	# An empty node nothing follows is no research at all (Life Synthesis).
	var trimmed := true
	while trimmed:
		trimmed = false
		for id: int in nodes.keys():
			if nodes[id].spells.is_empty() and nodes[id].children.is_empty():
				nodes.erase(id)
				trimmed = true
		if trimmed: _link(nodes)
	var colors := {}
	for id: int in nodes:
		var node: Dictionary = nodes[id]
		if node.spells.is_empty(): node.cost = 0
		node.depth = _depth(nodes, id, {})
		if not colors.has(node.color): colors[node.color] = []
		colors[node.color].append(id)
	for color: String in colors: colors[color].sort()
	var result := {"nodes": nodes, "colors": colors}
	_trees[key] = result
	return result

static func _list(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item: Variant in value: result.append(str(item))
	elif value != null and not str(value).is_empty(): result.append(str(value))
	return result

## The name a node is shown by, in English (the translations key on it).
static func title(node: Dictionary) -> String:
	var name := str(node.get("name", ""))
	name = str(TITLES.get(name, name)).replace("Natures ", "Nature's ")
	var words := name.split(" ")
	for i in words.size():
		if i > 0 and words[i] in ["of", "the"]: continue
		words[i] = words[i].left(1).to_upper() + words[i].substr(1)
	return " ".join(words)

## A spell of another people than `color`'s.
static func _foreign(profile: ELProfile, code: String, color: String) -> bool:
	return str(profile.table("CombatSpells")[code].get("Color", "")) != color

## A spell a hero can hold in the reserve: a working card that is no cantrip.
static func _takeable(profile: ELProfile, code: String) -> bool:
	return ELSpellInventory.is_spell(profile, code) and ELFirstSpellShop.on_sale(profile, code) and profile.table("CombatSpells")[code].get("Rarity") != "Cantrip"

static func _link(nodes: Dictionary) -> void:
	for node: Dictionary in nodes.values():
		node.children = []
		node.parents = node.parents.filter(func(id: int) -> bool: return nodes.has(id))
	for node: Dictionary in nodes.values():
		for parent: int in node.parents: nodes[parent].children.append(node.id)

static func _depth(nodes: Dictionary, id: int, seen: Dictionary) -> int:
	if seen.has(id): return 0
	seen[id] = true
	var deepest := -1
	for parent: int in nodes[id].parents: deepest = maxi(deepest, _depth(nodes, parent, seen))
	seen.erase(id)
	return deepest + 1

## The table has no Kinet branch, so this one is the remake's: every Kinet
## shop spell once, its families kept together as the original branches keep
## theirs (walls, aviaks, lamias, gibberlings, spirits, halos, elementals and
## dragons; hand disruption, balance, hunger, unsummoning), on the original's
## price ladder of 20 to 400. [id, name, cost, x, y, prerequisites, spells].
const KINET_BRANCH := [
	[74, "Breath of Order", 20, 2, 0, [], ["WLAR", "FOGG"]],
	[75, "Sky Watch", 30, 5, 0, [], ["AVAS", "AVMK"]],
	[76, "Simple Wards", 20, 8, 0, [], ["SCSK", "CLNP"]],
	[77, "Forgetfulness", 30, 0, 1, ["Breath of Order"], ["BANN", "CURS", "MALS"]],
	[78, "Walls of Wind", 50, 3, 1, ["Breath of Order", "Sky Watch"], ["WLBZ", "WLWD"]],
	[79, "Scales of Balance", 40, 6, 1, ["Breath of Order", "Simple Wards"], ["BLNC", "HUNG"]],
	[80, "Aviak Council", 40, 9, 1, ["Sky Watch", "Simple Wards"], ["AVEL", "SGHT"]],
	[81, "Mischief", 50, 0, 2, ["Forgetfulness"], ["GBBR", "GBIN", "GBGN"]],
	[82, "Still Waters", 75, 3, 2, ["Walls of Wind", "Scales of Balance"], ["FLOD", "CNAR", "HOAM"]],
	[83, "Lamia Brotherhood", 60, 7, 2, ["Scales of Balance", "Aviak Council"], ["LMMN", "LMWA"]],
	[84, "Hardening", 55, 10, 2, ["Aviak Council"], ["SHSK", "MGHT"]],
	[85, "Oblivion", 75, 0, 3, ["Forgetfulness", "Mischief"], ["AMNS", "AWAK", "ENFR"]],
	[86, "Banishment", 90, 3, 3, ["Scales of Balance", "Still Waters"], ["UNSM", "FURY", "ERBN"]],
	[87, "Lamia Warfare", 100, 7, 3, ["Lamia Brotherhood", "Hardening"], ["LMWD", "LMWK", "SPWR"]],
	[88, "Force Barrier", 80, 10, 3, ["Walls of Wind", "Hardening"], ["WLFC", "SHFR"]],
	[89, "Mind Storm", 125, 0, 4, ["Oblivion", "Banishment"], ["MDBL", "FRWN", "FDBK"]],
	[90, "Ancestor Spirits", 120, 4, 4, ["Oblivion", "Lamia Warfare"], ["SHSP", "WRSP", "COPL"]],
	[91, "Frozen Calm", 100, 7, 4, ["Banishment", "Force Barrier"], ["ICST", "SPTR"]],
	[92, "Ether Thieves", 150, 10, 4, ["Banishment", "Force Barrier"], ["RVHL", "SEHL"]],
	[93, "Great Hunger", 175, 1, 5, ["Mind Storm", "Frozen Calm"], ["RVHG", "CRHG"]],
	[94, "Spirit Council", 200, 4, 5, ["Ancestor Spirits"], ["CLSP", "WZSP", "AILK"]],
	[95, "Living Links", 150, 7, 5, ["Frozen Calm", "Ether Thieves"], ["WTLK", "PSBR"]],
	[96, "Higher Balance", 200, 10, 5, ["Mind Storm", "Ether Thieves"], ["JUST", "STSI", "SWHL"]],
	[97, "Elemental Planes", 300, 2, 6, ["Great Hunger", "Spirit Council"], ["AREL", "EREL", "FREL", "WTEL"]],
	[98, "Great Unmaking", 250, 5, 6, ["Great Hunger", "Higher Balance"], ["GRUN", "DECN"]],
	[99, "Dominion", 300, 8, 6, ["Living Links", "Higher Balance"], ["CHCM"]],
	[100, "Dragon Lore", 400, 5, 7, ["Elemental Planes", "Great Unmaking", "Dominion"], ["BLDG", "BUDG", "GRDG", "RDDG"]],
]

static func _add_blue(profile: ELProfile, nodes: Dictionary) -> void:
	for node: Dictionary in nodes.values():
		if node.color == "Blue": return
	var ids := {}
	for entry: Array in KINET_BRANCH: ids[str(entry[1])] = int(entry[0])
	for entry: Array in KINET_BRANCH:
		var node := {"id": int(entry[0]), "name": str(entry[1]), "color": "Blue", "cost": int(entry[2]), "x": int(entry[3]), "y": int(entry[4]),
			"parents": [], "children": [], "spells": [], "dead": [], "remake": true}
		for parent: String in entry[5]: node.parents.append(int(ids[parent]))
		for code: String in entry[6]:
			if _takeable(profile, code): node.spells.append(code)
			else: node.dead.append(code)
		nodes[node.id] = node

static func node(profile: ELProfile, id: int) -> Dictionary:
	return tree(profile).nodes.get(id, {})

# --- A lord's research ---------------------------------------------------------

## The branch a lord researches: its colour's.
static func branch(state: ELAdventureSession, player: int) -> Array:
	return tree(state.map.profile).colors.get(str(state.players.get(player, {}).get("color", "")), [])

## Per-player record, created on first use.
static func data(state: ELAdventureSession, player: int) -> Dictionary:
	var owner: Dictionary = state.players.get(player, {})
	if owner.is_empty(): return {}
	if not owner.has("research"): owner.research = {"version": VERSION, "points": 0, "earned": 0, "done": [], "known": []}
	return owner.research

static func points(state: ELAdventureSession, player: int) -> int:
	return int(state.players.get(player, {}).get("research", {}).get("points", 0))

static func done(state: ELAdventureSession, player: int, id: int) -> bool:
	return state.players.get(player, {}).get("research", {}).get("done", []).has(id)

## Nodes the lord can research now: of its branch, with every parent done.
static func open(state: ELAdventureSession, player: int) -> Array[int]:
	var result: Array[int] = []
	var nodes: Dictionary = tree(state.map.profile).nodes
	for id: int in branch(state, player):
		if done(state, player, id): continue
		if nodes[id].parents.all(func(parent: int) -> bool: return done(state, player, parent)): result.append(id)
	return result

static func problem(state: ELAdventureSession, player: int, id: int) -> String:
	if not enabled(state) or not state.players.has(player): return "Research is not part of this game."
	if not branch(state, player).has(id): return "This research belongs to another people."
	if done(state, player, id): return "Already researched."
	if not open(state, player).has(id): return "Research what leads to it first."
	if points(state, player) < int(node(state.map.profile, id).cost): return "Not enough research points."
	return ""

static func research(state: ELAdventureSession, player: int, id: int) -> String:
	var failure := problem(state, player, id)
	if not failure.is_empty(): return failure
	var record := data(state, player)
	record.points = int(record.points) - int(node(state.map.profile, id).cost)
	record.done.append(id)
	_pass_free(state, player)
	state.event.emit({"kind": "research_changed", "player": player, "node": id})
	return ""

## Steps with no working spell cost nothing and are passed at once.
static func _pass_free(state: ELAdventureSession, player: int) -> void:
	var record := data(state, player)
	var nodes: Dictionary = tree(state.map.profile).nodes
	var passed := true
	while passed:
		passed = false
		for id: int in open(state, player):
			if nodes[id].spells.is_empty():
				record.done.append(id)
				passed = true

## Points a lord earns each day.
static func income(state: ELAdventureSession, player: int) -> int:
	if branch(state, player).is_empty(): return 0
	var total := BASE_POINTS
	for item: Dictionary in state.objects.values():
		if item.get("type") == "el1_spell_shop" and item.get("alive", false) and int(item.get("owner", -1)) == player:
			total += int(SHOP_POINTS[clampi(int(item.get("level", 0)), 0, SHOP_POINTS.size() - 1)])
	return total

## Points a day a held spell shop adds, by its level.
static func shop_income(shop: Dictionary) -> int:
	return int(SHOP_POINTS[clampi(int(shop.get("level", 0)), 0, SHOP_POINTS.size() - 1)])

static func earn(state: ELAdventureSession, player: int, amount: int) -> void:
	if amount <= 0 or not enabled(state) or not state.players.has(player) or branch(state, player).is_empty(): return
	var record := data(state, player)
	record.points = int(record.points) + amount
	record.earned = int(record.earned) + amount
	_pass_free(state, player)
	state.event.emit({"kind": "research_changed", "player": player, "node": -1})

## Night end, after the day's other income.
static func new_day(state: ELAdventureSession) -> void:
	if not enabled(state): return
	for player: int in state.players: earn(state, player, income(state, player))

## A lord's hero won a battle that killed its opponent: the points earned
## (0 where the ruleset is off or the winner is no lord's hero), which the
## after-battle box shows beside the loot.
static func award_win(state: ELAdventureSession, victor: Dictionary, loser: Dictionary) -> int:
	var owner := int(victor.get("owner", -1))
	if owner < 1 or victor.get("type") != "hero" or not enabled(state) or branch(state, owner).is_empty(): return 0
	var amount := WIN_MONSTER if loser.get("type") == "monster" else WIN_HERO
	earn(state, owner, amount)
	return amount

## Whether the lord can research a node now: one open to it that its points pay for.
static func affordable(state: ELAdventureSession, player: int) -> bool:
	if not enabled(state): return false
	var nodes: Dictionary = tree(state.map.profile).nodes
	var have := points(state, player)
	for id: int in open(state, player):
		if int(nodes[id].cost) <= have: return true
	return false

# --- Taking spells ---------------------------------------------------------------

## Every spell the lord's research has unlocked, in research order: the
## spells it has mastered.
static func unlocked(state: ELAdventureSession, player: int) -> Array[String]:
	var result: Array[String] = []
	var nodes: Dictionary = tree(state.map.profile).nodes
	for id: Variant in state.players.get(player, {}).get("research", {}).get("done", []):
		for code: String in nodes.get(int(id), {}).get("spells", []):
			if not result.has(code): result.append(code)
	return result

## Every spell the lord knows: the researched ones, then those its heroes
## bought in spell shops.
static func known(state: ELAdventureSession, player: int) -> Array[String]:
	var result := unlocked(state, player)
	for code: Variant in state.players.get(player, {}).get("research", {}).get("known", []):
		if not result.has(str(code)): result.append(str(code))
	return result

## A hero of the lord bought these spells in a shop: the lord knows them.
static func learn(state: ELAdventureSession, player: int, cards: Array) -> void:
	if not enabled(state) or not state.players.has(player): return
	var record := data(state, player)
	if not record.has("known"): record.known = []
	var added := false
	for card: Variant in cards:
		if not _takeable(state.map.profile, str(card)) or record.known.has(str(card)): continue
		record.known.append(str(card))
		added = true
	if added: state.event.emit({"kind": "research_changed", "player": player, "node": -1})

## Known spells this hero casts: each is in its reserve at all times, without
## runes and without end, so no hero has to fetch a spell its lord knows.
static func stocked(state: ELAdventureSession, hero: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if not enabled(state) or hero.get("type") != "hero" or not hero.get("alive", false): return result
	for code: String in known(state, int(hero.get("owner", -1))):
		if ELSpellInventory.allows(state.map.profile, hero, code): result.append(code)
	return result

## A known spell goes from the reserve's endless stock into the book, onto
## the end or over `slot`, without runes.
static func equip(state: ELAdventureSession, hero: Dictionary, card: String, slot := -1) -> String:
	if not stocked(state, hero).has(card): return "There is no copy of that spell in reserve."
	var profile := state.map.profile
	if not ELSpellInventory.add(profile, hero, card): return "That spell cannot be added to the reserve."
	var last := int(hero.spell_stock[card]) - 1
	var problem := ELSpellInventory.equip(profile, hero, card, last, slot)
	if not problem.is_empty(): ELSpellInventory.remove(hero, card, 1, last)
	return problem

## A copy of a known spell put away without runes is not kept: the reserve
## has that spell anyway. Copies with runes stay.
static func tidy(state: ELAdventureSession, hero: Dictionary) -> void:
	for card: String in stocked(state, hero):
		var counts: Array = hero.get("rune_stock", {}).get(card, [])
		for index in range(counts.size() - 1, -1, -1):
			if int(counts[index]) == 0: ELSpellInventory.remove(hero, card, 1, index)

# --- The rune floor ---------------------------------------------------------------

## For each slot of `cards`, whether it carries its spell's free cast: the
## first slot of every researched spell.
static func free_slots(state: ELAdventureSession, actor: Dictionary, cards: Array) -> Array[bool]:
	var result: Array[bool] = []
	result.resize(cards.size())
	result.fill(false)
	if not enabled(state) or actor.get("type") != "hero": return result
	var mastered := unlocked(state, int(actor.get("owner", -1)))
	var seen := {}
	for index in cards.size():
		var card := str(cards[index])
		if seen.has(card) or not mastered.has(card): continue
		seen[card] = true
		result[index] = true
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

## Once a day: the cheapest open research while the points last, then every
## hero takes what improves its book: researched spells not in it
## (a spell only known from a shop comes without runes or a free cast).
static func ai_daily(state: ELAdventureSession, player: int) -> void:
	if not enabled(state) or not state.players.has(player): return
	while true:
		var next := ai_next(state, player)
		if next < 0 or not research(state, player, next).is_empty(): break
	for hero: Dictionary in ELFirstAI.heroes_of(state, player): ai_take(state, hero)

## The node a computer lord researches next, or -1 to save its points. It
## aims at the node whose spells, with the steps still before it, bring the
## most worth (ELFirstAIEconomy.spell_value: only spells worth taking count,
## and none the lord knows already) for the points they cost, and takes the
## cheapest open step on the way there. Cheapest-first research filled the
## Synthets' early rows with spells their heroes then left in the reserve
## (the gases, the small velos, repair, all rated below the starting spells)
## while the mechos and pteros waited. With nothing worth aiming at, the
## cheapest open node, as before.
static func ai_next(state: ELAdventureSession, player: int) -> int:
	var profile := state.map.profile
	var nodes: Dictionary = tree(profile).nodes
	var available := open(state, player)
	if available.is_empty(): return -1
	var knows := known(state, player)
	var gain := {}
	for id: int in branch(state, player):
		var worth := 0.0
		for code: String in nodes[id].spells:
			if not knows.has(code): worth += maxf(0.0, ELFirstAIEconomy.spell_value(profile, code))
		gain[id] = worth
	var best_score := 0.0
	var best_step := -1
	for id: int in branch(state, player):
		if done(state, player, id) or float(gain[id]) <= 0.0: continue
		# The node and every step before it not yet researched.
		var path := {}
		var stack: Array[int] = [id]
		while not stack.is_empty():
			var at: int = stack.pop_back()
			if path.has(at) or done(state, player, at): continue
			path[at] = true
			for parent: int in nodes[at].parents: stack.append(parent)
		var cost := 0
		var worth := 0.0
		var step := -1
		for at: int in path:
			cost += int(nodes[at].cost)
			worth += float(gain[at])
			if available.has(at) and (step < 0 or int(nodes[at].cost) < int(nodes[step].cost)): step = at
		if step < 0: continue
		var score := worth / float(maxi(1, cost))
		if score > best_score:
			best_score = score
			best_step = step
	if best_step >= 0:
		# Too dear today: the points are saved for it.
		return best_step if points(state, player) >= int(nodes[best_step].cost) else -1
	var cheapest := -1
	for id: int in available:
		if cheapest < 0 or int(nodes[id].cost) < int(nodes[cheapest].cost): cheapest = id
	return cheapest

## A taken spell goes over the book's weakest slot (a spell out of runes
## first, then the least of the starting spells) when it is worth more, or
## onto the end of a book with room. Returns the number taken.
static func ai_take(state: ELAdventureSession, hero: Dictionary) -> int:
	var profile := state.map.profile
	var mastered := unlocked(state, int(hero.get("owner", -1)))
	var cards := stocked(state, hero).filter(func(code: String) -> bool: return mastered.has(code) and not hero.cards.has(code))
	cards.sort_custom(func(a: String, b: String) -> bool: return ELFirstAIEconomy.spell_value(profile, a) > ELFirstAIEconomy.spell_value(profile, b))
	var taken := 0
	for card: String in cards:
		if not ELRunes.restore(profile, hero): break
		var slot := -1
		if hero.cards.size() >= ELSpellInventory.book_size(profile):
			var least := INF
			var free := free_slots(state, hero, hero.cards)
			for index in hero.cards.size():
				var held := str(hero.cards[index])
				var worth := ELFirstAIEconomy.spell_value(profile, held)
				# Out of runes a researched spell is still cast once a battle
				# (the rune floor); any other is dead weight.
				if not ELRunes.unlimited(profile, hero, held): worth = worth + 1.0 if int(hero.rune_uses[index]) > 0 else (worth - 1.0 if free[index] else -1000.0)
				if worth < least:
					least = worth
					slot = index
			if slot < 0 or ELFirstAIEconomy.spell_value(profile, card) < least + AI_GAIN: continue
		if equip(state, hero, card, slot).is_empty(): taken += 1
	tidy(state, hero)
	if taken > 0: state.event.emit({"kind": "inventory_changed", "id": int(hero.uid)})
	return taken

# --- Saves -----------------------------------------------------------------------

static func restore(state: ELAdventureSession) -> String:
	var nodes: Dictionary = tree(state.map.profile).nodes
	for player: int in state.players:
		var raw: Variant = state.players[player].get("research")
		if raw == null: continue
		if not raw is Dictionary or raw.get("version") != VERSION or not raw.get("done") is Array or raw.done.size() > 10000: return "Invalid saved research."
		for field: String in ["points", "earned"]:
			if not ELLuaSave._integer(raw.get(field), 0, 100000000): return "Invalid saved research."
			raw[field] = int(raw[field])
		var finished: Array = []
		for id: Variant in raw.done:
			if not ELLuaSave._integer(id, 0, 1000000): return "Invalid saved research."
			# A node a later version of the tree no longer has is dropped.
			if nodes.has(int(id)) and not finished.has(int(id)): finished.append(int(id))
		raw.done = finished
		var learnt: Array = []
		if raw.has("known"):
			if not raw.known is Array or raw.known.size() > 10000: return "Invalid saved research."
			for code: Variant in raw.known:
				if not code is String: return "Invalid saved research."
				if _takeable(state.map.profile, code) and not learnt.has(code): learnt.append(code)
		raw.known = learnt
		raw.version = VERSION
	return ""
