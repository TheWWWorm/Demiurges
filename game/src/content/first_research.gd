class_name ELFirstResearch
extends RefCounted
## Optional remake ruleset for single-player Etherlords I missions, in the
## campaigns and outside them (not the tutorial):
## the original's unused ResearchTree table (74 nodes; the laboratory that made
## its research points was cut with the gold economy) put to work. A lord earns
## research points each day and for won battles, spends them on the nodes of
## its colour's branch. Each eligible hero gets one real copy per spell.
## A free cast per slot once covered 87% of casts. Keep one per spell.
const VERSION := 1
## Points a day: for the castle, and for each held spell shop by its level.
const BASE_POINTS := 5
const SHOP_POINTS := [3, 6, 9]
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
const FREE_TIP := "Researched: its first cast in each battle spends no rune."
## The computer takes a spell over a book slot only for this much gain.
const AI_GAIN := 0.5
const HELP := "A ruleset built from the research tree cut from the original, for single-player Etherlords I missions, in the campaigns and outside them (not the tutorial). Each lord earns research points every day (more for each spell shop held, by its level) and for won battles, and spends them in the Research screen. Each eligible hero gets one copy of each researched spell. Shops sell individual copies. A researched spell in a hero's book can also be cast once in each battle without spending a rune; runes pay for every other cast. Computer lords research too. The Kinets' branch is the remake's own: the original table has none. Off by default; saved with the game."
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
	if not owner.has("research"): owner.research = {"version": VERSION, "points": 0, "earned": 0, "done": []}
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
	var old := unlocked(state, player)
	record.done.append(id)
	for hero: Dictionary in state.objects.values():
		if hero.get("owner") == player and hero.get("type") == "hero":
			grant(state, hero, old)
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
	var level := maxi(1, int(loser.get("level", 1)))
	var amount := mini(30, 8 + 2 * level) if loser.get("type") == "monster" else mini(50, 15 + 3 * level)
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

## Called on recruitment and on a new unlock. Existing paid copies stay separate.
static func grant(state: ELAdventureSession, hero: Dictionary, previous: Array = [], missing_only := false) -> void:
	if not enabled(state) or hero.get("type") != "hero": return
	for code: String in unlocked(state, int(hero.owner)):
		if previous.has(code) or not ELSpellInventory.allows(state.map.profile, hero, code): continue
		if missing_only and (hero.cards.has(code) or hero.spell_stock.has(code)): continue
		ELSpellInventory.add(state.map.profile, hero, code)

static func stocked(state: ELAdventureSession, hero: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if not enabled(state): return result
	for code: String in unlocked(state, int(hero.owner)):
		if hero.spell_stock.has(code) and ELSpellInventory.allows(state.map.profile, hero, code): result.append(code)
	return result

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

## Each day, research towards useful spells and equip upgrades from reserve.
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
	var knows := unlocked(state, player)
	var gain := {}
	for id: int in branch(state, player):
		var worth := 0.0
		for code: String in nodes[id].spells:
			if knows.has(code): continue
			worth += maxf(0.0, ELFirstAIEconomy.spell_value(profile, code))
			# Brood and army bonuses work together even when their
			# standalone duel ratings would leave the route unexplored.
			if code in ["STWO", "MOBE"]: worth += 8.0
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

## Compress the duel ratings so that a high-rated finisher cannot buy its
## way out of the need for an opening hand. Cache card data across trials.
static func _option(profile: ELProfile, code: String, known: Array) -> Dictionary:
	var row: Dictionary = profile.table("CombatSpells")[code]
	var unit: Dictionary = profile.table("CombatCreatures").get(code, {})
	var rating := ELFirstAIEconomy.spell_value(profile, code)
	var flags := ELCatalog.flags(unit)
	return {"code": code, "mastered": known.has(code), "fly": "Fly" in flags,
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
		if int(uses[i]) == 0 and (copies > 0 or not card.mastered):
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
	var known := unlocked(state, int(hero.owner))
	var color := ELFirstSpellShop.hero_color(profile, hero)
	# Put a depleted copy first so research covers it and a paid copy
	# keeps all its own casts. Slot movement also carries the cantrip below.
	var taken := 0
	for i in hero.cards.size():
		if int(hero.rune_uses[i]) != 0 or not known.has(hero.cards[i]): continue
		var first: int = hero.cards.find(hero.cards[i])
		if first < i and int(hero.rune_uses[first]) > 0 and ELSpellInventory.reorder_book(profile, hero, first, i): taken += 1
	var options := {}
	var playable := {}
	var book: Array[Dictionary] = []
	for slot in hero.cards.size():
		var code: String = hero.cards[slot]
		options[code] = _option(profile, code, known)
		book.append(options[code])
		if int(hero.rune_uses[slot]) != 0 or options[code].mastered: playable[code] = true
	for code: String in hero.spell_stock:
		if not ELSpellInventory.allows(profile, hero, code): continue
		options[code] = _option(profile, code, known)
		if options[code].mastered or int(hero.rune_stock[code].max()) != 0: playable[code] = true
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
			if load_count == 0 and (not options[code].mastered or hero.cards.has(code)): continue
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
		# Older saves used virtual copies and shared shop knowledge.
		if raw.has("known"):
			raw.erase("known")
			for hero: Dictionary in state.objects.values():
				if hero.get("owner") == player: grant(state, hero, [], true)
		raw.version = VERSION
	return ""
