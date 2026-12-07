extends SceneTree
## The optional research ruleset in the second game (ELSecondResearch over
## the shared ELFirstResearch core), on the installed game's campaign chapters:
## the branch each campaign researches, the points (days, battles, laboratory
## visits, a chapter's win), the campaign's rarity ladder, the bag copies a
## node gives, the extra use in a battle, the intermission carrying research
## from chapter to chapter, a new campaign and a chapter played again, the
## chapter-list allowance, saves, the White campaign and computer players.
##   godot --headless --path game --script ../tools/second_research_check.gd
## Needs the second game's files (user://profiles.json). Nothing is saved.
var profile: ELProfile
var failures: Array[String] = []
var opened: Array = []

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	profile = ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit()
		return
	_tree()
	_off_and_white()
	var first := _open("Green", 0, true)
	if first.is_empty():
		_finish()
		return
	var state: ELAdventureSession = first[0]
	_points(state)
	_research(state)
	_battle(state)
	_saves(first)
	_campaign(state)
	_allowance()
	_progress_validation()
	_finish()

func _finish() -> void:
	for item: Array in opened:
		if item[0] != null: item[0].close()
	print("SECOND RESEARCH: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

## Opens a campaign chapter as the campaign does, with the progress `data`
## (default: a fresh campaign at that row): [session, director, progress].
func _open(campaign_id: String, row: int, research: bool, data: Dictionary = {}) -> Array:
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(profile, campaign_id):
		check(false, "the %s campaign loads" % campaign_id)
		return []
	var scenario: Dictionary = campaign.scenarios[row]
	var map := ELAdventureMap.new()
	if not map.load_map(profile, str(scenario.file_name)):
		check(false, "%s/%d: the map loads (%s)" % [campaign_id, row, map.error])
		return []
	var state := ELAdventureSession.new()
	if not state.start(map, 1, 212, str(scenario.get("script", "")), 1, true):
		check(false, "%s/%d: the chapter starts (%s)" % [campaign_id, row, state.error])
		return []
	var director := ELAdventureDirector.new()
	if not director.build(state):
		check(false, "%s/%d: the director builds (%s)" % [campaign_id, row, director.error])
		state.close()
		return []
	var progress := data.duplicate(true)
	if progress.is_empty():
		progress = ELSecondCampaign.for_chapter(profile, campaign_id, scenario, 1)
		progress.research_rules = research
	var problem := ELSecondCampaign.start_chapter(state, progress)
	if not problem.is_empty():
		check(false, "%s/%d: the progress applies (%s)" % [campaign_id, row, problem])
		state.close()
		return []
	var result := [state, director, progress]
	opened.append(result)
	return result

func _close(item: Array) -> void:
	if item.is_empty(): return
	item[0].close()
	item[0] = null

func _hero(state: ELAdventureSession) -> Dictionary:
	return state.object(state.main_hero)

func _tree() -> void:
	var tree := ELFirstResearch.tree(profile)
	var sizes := {}
	for colour: String in tree.colors: sizes[colour] = tree.colors[colour].size()
	check(sizes == {"Red": 25, "Green": 24, "Black": 24, "Blue": 27}, "the second game builds the same four branches as the first, the remake's Kinet branch included (%s)" % [sizes])
	var dead: Array = []
	var sound := true
	for id: int in tree.nodes:
		var node: Dictionary = tree.nodes[id]
		dead.append_array(node.dead)
		for code: String in node.spells:
			if not ELSecondResearch.takeable(profile, code): sound = false
	dead.sort()
	check(sound and dead == ["AEAG", "CVTG", "EAGL", "EAGP", "GEAG", "MNFL", "RSET", "SMGS", "STTG"], "every node's spells are usable cards; the eagles, the troglodytes and three unusable cards drop out (%s)" % [dead])
	var free := 0
	for id: int in tree.colors.Red:
		if tree.nodes[id].spells.is_empty():
			free += 1
			if int(tree.nodes[id].cost) != 0 or tree.nodes[id].children.is_empty(): sound = false
	check(free == 2 and sound, "the Chaots' two nodes without a card left are free steps")

func _off_and_white() -> void:
	var plain := _open("Red", 0, false)
	if not plain.is_empty():
		var state: ELAdventureSession = plain[0]
		check(not ELFirstResearch.enabled(state) and ELFirstResearch.allowed(state) and not ELFirstResearch.switchable(state), "a campaign started without the rules has none, and the Options switch cannot turn them on mid-campaign")
		ELAdventureClock.end_day(state, _hero(state))
		check(not state.players[1].has("research") and ELSecondCampaign.capture(state).get("research") == null, "off: no points and nothing carried")
		_close(plain)
	var white := _open("White", 1, true)
	if not white.is_empty():
		var state: ELAdventureSession = white[0]
		check(not ELFirstResearch.allowed(state) and not ELFirstResearch.enabled(state), "the White campaign has no research, even when chosen")
		_close(white)
	for campaign_id: String in ["Red", "Black", "Blue"]:
		var item := _open(campaign_id, 0, true)
		if item.is_empty(): continue
		var state: ELAdventureSession = item[0]
		var branch := ELFirstResearch.branch(state, 1)
		check(ELFirstResearch.enabled(state) and not branch.is_empty() and branch == ELFirstResearch.tree(profile).colors[campaign_id], "the %s campaign researches its people's branch (map colour %s)" % [campaign_id, str(state.players[1].get("color", ""))])
		_close(item)

func _points(state: ELAdventureSession) -> void:
	check(ELFirstResearch.enabled(state) and ELFirstResearch.points(state, 1) == 0 and ELFirstResearch.branch(state, 1) == ELFirstResearch.tree(profile).colors.Green, "Green's first chapter starts with the Green branch and no points")
	var hero := _hero(state)
	ELAdventureClock.end_day(state, hero)
	check(ELFirstResearch.points(state, 1) == ELSecondResearch.DAY_POINTS, "a day pays %d" % ELSecondResearch.DAY_POINTS)
	ELFirstResearch.award_win(state, hero, {"type": "monster"})
	ELFirstResearch.award_win(state, hero, {"type": "monster", "battle_script": "Boss"})
	ELFirstResearch.award_win(state, hero, {"type": "hero"})
	check(ELFirstResearch.points(state, 1) == ELSecondResearch.DAY_POINTS + ELSecondResearch.WIN_CREATURE + 2 * ELSecondResearch.WIN_HERO, "won battles pay: a creature %d, a story fight or a hero %d" % [ELSecondResearch.WIN_CREATURE, ELSecondResearch.WIN_HERO])
	var before := ELFirstResearch.points(state, 1)
	ELFirstResearch.award_win(state, {"type": "hero", "owner": 2}, hero)
	ELFirstResearch.earn(state, 2, 100)
	check(ELFirstResearch.points(state, 1) == before and not state.players.get(2, {}).has("research") and ELFirstResearch.branch(state, 2).is_empty(), "computer players never research")
	var shop := {}
	for item: Dictionary in state.objects.values():
		if item.get("type") == "spell_shop" and item.get("alive", false) and item.get("visible", true): shop = item
	if shop.is_empty():
		check(false, "the chapter has a laboratory")
		return
	var trade := ELSpellShop.new()
	var opened_once := trade.open(state, state.main_hero, int(shop.uid))
	var paid := ELFirstResearch.points(state, 1) - before
	ELSpellShop.new().open(state, state.main_hero, int(shop.uid))
	check(opened_once and paid == int(ELSecondResearch.LAB_POINTS[ELSecondResearch.lab_rarity(shop)]) and ELFirstResearch.points(state, 1) == before + paid, "a laboratory's first visit pays %d (%s), a second visit nothing %s" % [paid, str(shop.get("name", "")), trade.error])

func _research(state: ELAdventureSession) -> void:
	var tree := ELFirstResearch.tree(profile)
	var common := -1
	for id: int in ELFirstResearch.open(state, 1):
		if ELSecondResearch.rarity(profile, id) == "Common" and common < 0: common = id
	ELFirstResearch.data(state, 1).points = 100000
	var hero := _hero(state)
	var bag: Dictionary = hero.spell_stock.duplicate()
	check(common >= 0 and ELFirstResearch.research(state, 1, common).is_empty(), "a common node is researched in the first chapter")
	var given := true
	for code: String in tree.nodes[common].spells:
		if int(hero.spell_stock.get(code, 0)) != int(bag.get(code, 0)) + 1: given = false
	check(given and not tree.nodes[common].spells.is_empty(), "its spells go into the hero's bag, a copy each (%s)" % [tree.nodes[common].spells])
	# The ladder: the common nodes within reach are had in the first chapter, a rare
	# node waits for the third chapter and a unique one for the fourth.
	var guard := 0
	var progressed := true
	while progressed and guard < 50:
		progressed = false
		guard += 1
		for id: int in ELFirstResearch.open(state, 1):
			if ELFirstResearch.problem(state, 1, id).is_empty() and ELFirstResearch.research(state, 1, id).is_empty(): progressed = true
	var commons := 0
	for id: int in tree.colors.Green:
		if ELSecondResearch.rarity(profile, id) == "Common" and ELFirstResearch.done(state, 1, id): commons += 1
	var locked := -1
	for id: int in ELFirstResearch.open(state, 1):
		if locked < 0: locked = id
	var problem := ELFirstResearch.problem(state, 1, locked) if locked >= 0 else ""
	check(commons > 1 and locked >= 0 and problem in [ELSecondResearch.RARE_LATER, ELSecondResearch.UNIQUE_LATER] and ELFirstResearch.open(state, 1).all(func(id: int) -> bool: return ELSecondResearch.rarity(profile, id) != "Common"), "the common nodes within reach are researched in the first chapter (%d); the open rare and unique ones are closed (%s)" % [commons, problem])
	ELFirstResearch.data(state, 1).points = 0

func _battle(state: ELAdventureSession) -> void:
	var hero := _hero(state)
	var mastered := ELFirstResearch.unlocked(state, 1)
	if mastered.is_empty() or hero.cards.size() < 3:
		check(false, "the extra use needs a researched spell and a book")
		return
	var book: Array = hero.cards.duplicate()
	var code: String = mastered[0]
	hero.cards[0] = code
	hero.cards[2] = code
	var rival := -1
	for item: Dictionary in state.objects.values():
		if item.get("type") in ["hero", "monster"] and item.get("alive", false) and int(item.uid) != state.main_hero and state.hostile(hero, item) and not Array(item.get("cards", [])).is_empty():
			rival = int(item.uid)
			break
	var encounter := ELAdventureEncounter.new()
	if rival < 0 or not encounter.prepare(state, state.main_hero, rival) or encounter.battle == null:
		check(false, "a battle against a creature of the chapter prepares (%s)" % encounter.error)
		hero.cards = book
		return
	var side := 0 if int(encounter.battle.heroes[0].get("main_hero", false)) or encounter.hero_id == state.main_hero else 1
	var uses: Array = encounter.battle.heroes[side].spell_uses
	var base := ELSpellCharges.providence(hero.skills)
	check(int(uses[0]) == base + 1 and int(uses[2]) == base and int(uses[1]) == base, "the first copy of a researched spell enters the battle with one more use (%s, Providence %d)" % [uses.slice(0, 3), base])
	var rival_uses: Array = encounter.battle.heroes[1 - side].spell_uses
	check(not rival_uses.has(ELSpellCharges.providence(encounter.battle.heroes[1 - side].get("skills", {})) + 1) or rival_uses.is_empty(), "the opponent gets none")
	state.research.enabled = false
	var plain := ELAdventureEncounter.new()
	plain.prepare(state, state.main_hero, rival)
	check(plain.battle != null and int(plain.battle.heroes[side].spell_uses[0]) == base, "off: the battle has the plain uses")
	state.research.enabled = true
	hero.cards = book

func _saves(item: Array) -> void:
	var state: ELAdventureSession = item[0]
	ELFirstResearch.data(state, 1).points = 77
	var codec := ELAdventureSave.new()
	var document := codec.encode(item[1], {})
	check(not document.is_empty(), "save: the chapter with research encodes (%s)" % codec.error)
	if document.is_empty(): return
	var text := JSON.stringify(document, "", true, true)
	var restored := codec.decode(JSON.parse_string(text), {"el2": profile})
	check(not restored.is_empty(), "save: it loads back (%s)" % codec.error)
	if not restored.is_empty():
		var next: ELAdventureSession = restored.state
		check(ELFirstResearch.enabled(next) and ELFirstResearch.data(next, 1) == ELFirstResearch.data(state, 1) and typeof(ELFirstResearch.data(next, 1).points) == TYPE_INT and typeof(ELFirstResearch.data(next, 1).done[0]) == TYPE_INT, "save: the rules, points, research and visited laboratories survive")
		next.close()
	var bad: Variant = JSON.parse_string(text)
	for player: Dictionary in bad.players:
		if int(player.id) == 1: player.research.points = "lots"
	check(codec.decode(bad, {"el2": profile}).is_empty(), "save: a broken research record is refused")
	var old: Variant = JSON.parse_string(text)
	old.world.erase("research")
	for player: Dictionary in old.players: player.erase("research")
	var older := codec.decode(old, {"el2": profile})
	check(not older.is_empty() and not ELFirstResearch.enabled(older.state), "save: a save from before the rules loads with them off (%s)" % codec.error)
	if not older.is_empty(): older.state.close()

func _campaign(state: ELAdventureSession) -> void:
	var record := ELFirstResearch.data(state, 1)
	record.points = 120
	var done: Array = record.done.duplicate()
	var hero := _hero(state)
	var block := ELSecondCampaign.capture(state)
	check(block.has("research") and int(block.research.points) == 120 + ELSecondResearch.CHAPTER_POINTS and block.research.done == done and block.research.visited.is_empty(), "a won chapter carries the research, with %d for the win" % ELSecondResearch.CHAPTER_POINTS)
	var data: Dictionary = ELSecondCampaign.progress(state).duplicate(true)
	var count := 4
	check(ELSecondCampaign.complete_chapter(data, block, count) == "chapter" and ELSecondCampaign.valid(data), "the progress moves to the next chapter and stays valid")
	var saved: Variant = JSON.parse_string(JSON.stringify(data))
	check(ELSecondCampaign.valid(saved), "the progress with its research survives JSON (the between-chapter autosave)")
	data = ELSecondCampaign.normalized(saved)
	var second := _open("Green", int(data.row), true, data)
	if second.is_empty(): return
	var next: ELAdventureSession = second[0]
	var carried := ELFirstResearch.data(next, 1)
	check(ELFirstResearch.enabled(next) and int(carried.points) == 120 + ELSecondResearch.CHAPTER_POINTS and carried.done == done and _hero(next).spell_stock.get(ELFirstResearch.unlocked(next, 1)[0], 0) > 0, "the next chapter starts with the carried points, research and bag copies")
	# Spent in the chapter, then lost: the chapter starts again from its block.
	ELFirstResearch.data(next, 1).points = 0
	_close(second)
	var again := _open("Green", int(data.row), true, data)
	if not again.is_empty():
		check(int(ELFirstResearch.data(again[0], 1).points) == 120 + ELSecondResearch.CHAPTER_POINTS, "a chapter played again starts from the research it started with")
		_close(again)
	# The campaign's last chapter opens the next campaign with nothing carried.
	data.index = count - 1
	check(ELSecondCampaign.complete_chapter(data, block, count) == "campaign" and data.current == "Black" and Dictionary(data.intermission).is_empty() and data.get("research_rules") == true, "after the last chapter the next campaign keeps the choice and carries nothing")
	var fresh := _open(str(data.current), 0, true, data)
	if not fresh.is_empty():
		check(ELFirstResearch.enabled(fresh[0]) and ELFirstResearch.points(fresh[0], 1) == 0 and ELFirstResearch.data(fresh[0], 1).done.is_empty(), "a new campaign starts at zero")
		_close(fresh)

func _allowance() -> void:
	var item := _open("Red", 2, true)
	if item.is_empty(): return
	var state: ELAdventureSession = item[0]
	check(ELFirstResearch.points(state, 1) == int(ELSecondResearch.ALLOWANCE[2]), "a third chapter started from the chapter list gets the allowance (%d)" % ELFirstResearch.points(state, 1))
	var rare := -1
	for id: int in ELFirstResearch.open(state, 1):
		if ELSecondResearch.rarity(profile, id) == "Rare": rare = id
	var unique := -1
	for id: int in ELFirstResearch.tree(profile).colors.Red:
		if ELSecondResearch.rarity(profile, id) == "Unique" and ELFirstResearch.open(state, 1).has(id): unique = id
	ELFirstResearch.data(state, 1).points = 100000
	check(rare < 0 or ELFirstResearch.problem(state, 1, rare).is_empty(), "rare nodes open in the third chapter")
	check(unique < 0 or ELFirstResearch.problem(state, 1, unique) == ELSecondResearch.UNIQUE_LATER, "unique ones still wait for the fourth")
	_close(item)

func _progress_validation() -> void:
	var data := ELSecondCampaign.new_game(1)
	ELSecondCampaign.begin(data, "Green")
	data.research_rules = "yes"
	check(not ELSecondCampaign.valid(data), "progress: a research choice that is not a switch is refused")
	data.research_rules = true
	data.intermission = {"research": "lots"}
	check(not ELSecondCampaign.valid(data), "progress: a carried research that is no record is refused")
	data.intermission = {}
	data.erase("research_rules")
	check(ELSecondCampaign.valid(data), "progress: older progress without the choice is valid")
