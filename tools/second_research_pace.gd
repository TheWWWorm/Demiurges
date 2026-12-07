extends SceneTree
## Pacing of the optional research ruleset in the second game's campaigns
## (ELSecondResearch): for every chapter of the Green, Red, Blue and Black
## campaigns, what a played-through chapter earns, from the map as authored
## at the chosen difficulty:
## - battles: the creatures and heroes standing on the map (shown, not hidden
##   for a later step of the story) hostile to the
##   player's hero (a hero or a creature with its own battle script pays the
##   hero's points), of which a played-through chapter is taken to fight
##   --share (default 0.75: guards on side paths and optional camps are left);
## - laboratories and menageries: each one's first visit, by its rarity;
## - days: the length of a walk from the hero's start through every battle and
##   laboratory, nearest first, times --detour (default 1.0: the straight
##   steps over every stop stand for the longer roads over the stops actually
##   taken), over the eight travel points of a day;
## - the chapter's win.
## It prints each chapter's points, each campaign's running total (the
## allowance a chapter started from the chapter list gets: what the chapters
## before it earned) and each branch's cost by rarity.
##   godot --headless --path game --script ../tools/second_research_pace.gd -- [--difficulty=1] [--share=0.75] [--detour=1.0]
## Needs the second game's files (user://profiles.json). Nothing is saved.
var profile: ELProfile

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	profile = ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit()
		return
	var difficulty := int(_arg("difficulty", "1"))
	var share := float(_arg("share", "0.75"))
	var detour := float(_arg("detour", "1.0"))
	_branches()
	var by_row := [[], [], [], []]
	for campaign_id: String in ELSecondResearch.PEOPLE:
		var campaign := ELCampaign.new()
		if not campaign.load_campaign(profile, campaign_id): continue
		var total := 0
		var line: Array[String] = []
		for row in mini(4, campaign.scenarios.size()):
			by_row[row].append(total)
			var earned := _chapter(campaign_id, row, campaign.scenarios[row], difficulty, share, detour)
			total += earned
			line.append(str(total))
		print("CAMPAIGN %s: earned by the end of each chapter %s" % [campaign_id, ", ".join(line)])
	var allowance: Array[int] = []
	for row in 4:
		var sum := 0
		for value: int in by_row[row]: sum += value
		allowance.append(roundi(float(sum) / maxf(1.0, by_row[row].size()) / 10.0) * 10)
	print("ALLOWANCE (mean earned before each chapter row, to the nearest 10): %s" % [allowance])
	quit()

func _branches() -> void:
	var tree := ELFirstResearch.tree(profile)
	for colour: String in ELSecondResearch.PEOPLE:
		var costs := {"Common": 0, "Rare": 0, "Unique": 0}
		var nodes := {"Common": 0, "Rare": 0, "Unique": 0}
		for id: int in tree.colors.get(colour, []):
			var level := ELSecondResearch.rarity(profile, id)
			costs[level] += int(tree.nodes[id].cost)
			nodes[level] += 1
		print("BRANCH %s: cost by rarity %s (nodes %s), whole %d" % [colour, costs, nodes, int(costs.Common) + int(costs.Rare) + int(costs.Unique)])

func _chapter(campaign_id: String, row: int, scenario: Dictionary, difficulty: int, share: float, detour: float) -> int:
	var map := ELAdventureMap.new()
	if not map.load_map(profile, str(scenario.file_name)):
		print("CHAPTER %s/%d: map does not load (%s)" % [campaign_id, row, map.error])
		return 0
	var state := ELAdventureSession.new()
	if not state.start(map, difficulty, 212, str(scenario.get("script", "")), 1, true):
		print("CHAPTER %s/%d: does not start (%s)" % [campaign_id, row, state.error])
		return 0
	var hero := state.object(state.main_hero)
	var creatures := 0
	var heroes := 0
	var stops: Array[Vector2] = []
	for item: Dictionary in state.objects.values():
		if item.get("type") not in ["hero", "monster"] or not item.get("alive", false) or not item.get("visible", true) or int(item.uid) == state.main_hero: continue
		if int(item.get("owner", -1)) == int(hero.get("owner", 1)) or not state.hostile(hero, item): continue
		if ELSecondResearch.win_points(item) == ELSecondResearch.WIN_HERO: heroes += 1
		else: creatures += 1
		stops.append(Vector2(int(item.x), int(item.y)))
	var labs := 0
	var lab_points := 0
	for item: Dictionary in state.objects.values():
		if item.get("type") != "spell_shop" or not item.get("alive", false) or not item.get("visible", true): continue
		labs += 1
		lab_points += int(ELSecondResearch.LAB_POINTS[ELSecondResearch.lab_rarity(item)])
		stops.append(Vector2(int(item.x), int(item.y)))
	# Nearest first, from the hero's start.
	var at := Vector2(int(hero.get("x", 0)), int(hero.get("y", 0)))
	var walk := 0.0
	var left := stops.duplicate()
	while not left.is_empty():
		var best := 0
		for index in left.size():
			if at.distance_to(left[index]) < at.distance_to(left[best]): best = index
		walk += at.distance_to(left[best])
		at = left[best]
		left.remove_at(best)
	var days := ceili(walk * detour / float(ELAdventureClock.DAILY_POINTS))
	var fights := roundi(float(creatures) * share) * ELSecondResearch.WIN_CREATURE + roundi(float(heroes) * share) * ELSecondResearch.WIN_HERO
	var earned := days * ELSecondResearch.DAY_POINTS + fights + lab_points + ELSecondResearch.CHAPTER_POINTS
	print("CHAPTER %s/%d %s: %d creatures, %d heroes/story fights, %d laboratories, ~%d days -> days %d + battles %d + laboratories %d + win %d = %d" % [campaign_id, row, str(scenario.get("script", "")),
		creatures, heroes, labs, days, days * ELSecondResearch.DAY_POINTS, fights, lab_points, ELSecondResearch.CHAPTER_POINTS, earned])
	state.close()
	return earned
