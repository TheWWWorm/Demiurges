extends SceneTree
## Player report #376 (second game): in the last chapter of Diamanda's
## campaign the two heroes who come to her aid arrive at level 3,
## not at the level they were made at.
##
## The original does this too. The chapter's script creates them for the
## allied computer player 2 (ExCreateHeroForPlayer, level 12 templates) on a
## map that is almost all colourless, and makes only Diamanda and the White
## Lord tolerant, so every world day drains their experience like any other
## hero's. The fix is the opt-in option "story_allies_tolerant" (off by
## default): heroes a mission script creates for a player that is not hostile
## to the human player are not drained. Placed heroes, neutral heroes,
## enemies (also script-made ones) and the player's own heroes drain as
## before.
##
##   godot --headless --path game --script ../tools/issue_376_check.gd
##
## Needs the second game's files (user://profiles.json).

const DAYS := 80

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await frames(3)
	if not view.profiles.has("el2"):
		print("SKIP: no second-game files configured")
		view.queue_free()
		quit(0)
		return
	var profile: ELProfile = view.profiles.el2
	check(ELSettings.SHARED.get("story_allies_tolerant") == false, "the option is off by default")
	var off := _chapter(profile, false)
	var on := _chapter(profile, true)
	view.queue_free()
	await frames(2)
	if off.is_empty() or on.is_empty():
		print("ISSUE 376: %d failure(s)" % (fails + 1))
		quit(fails + 1)
		return
	for key: String in ["S_Avatar", "K_Avatar"]:
		check(off.start[key] == 12 and on.start[key] == 12, "%s is created at level 12 (%d, %d)" % [key, off.start[key], on.start[key]])
		check(off.end[key] <= 4, "option off: %s drains to level %d after %d days, as in the original" % [key, off.end[key], DAYS])
		check(on.end[key] == 12, "option on: %s keeps level %d after %d days" % [key, on.end[key], DAYS])
	for result: Dictionary in [off, on]:
		var label := "option on" if result == on else "option off"
		check(result.end.Kinet01 < result.start.Kinet01, "%s: the placed enemy Kinet01 still drains (%d -> %d)" % [label, result.start.Kinet01, result.end.Kinet01])
		check(result.end.made_enemy < result.start.made_enemy, "%s: a script-made enemy hero still drains (%d -> %d)" % [label, result.start.made_enemy, result.end.made_enemy])
		check(result.end.made_neutral < result.start.made_neutral, "%s: a script-made neutral hero still drains (%d -> %d)" % [label, result.start.made_neutral, result.end.made_neutral])
		check(result.end.own == result.start.own and result.own_tolerant, "%s: the player's own hero is unchanged (tolerant by the script, level %d)" % [label, result.end.own])
	print("ISSUE 376: %d failure(s)" % fails)
	quit(fails)

## Diamanda's last chapter (White campaign, map e2mission34_44_54, script
## e2mission54), run for DAYS world days; levels at its start and end.
func _chapter(profile: ELProfile, tolerant: bool) -> Dictionary:
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(profile, "White"):
		check(false, "Diamanda's campaign loads")
		return {}
	var scenario := {}
	var number := 0
	for index in campaign.scenarios.size():
		if str(campaign.scenarios[index].get("script", "")).to_lower().ends_with("e2mission54"):
			scenario = campaign.scenarios[index]
			number = index + 1
	var map := ELAdventureMap.new()
	if scenario.is_empty() or not map.load_map(profile, str(scenario.file_name)):
		check(false, "the last chapter loads")
		return {}
	var state := ELAdventureSession.new()
	state.start(map, 1, 212, str(scenario.get("script", "")), int(str(scenario.get("player", "1"))), true)
	state.story_allies_tolerant = tolerant
	var director := ELAdventureDirector.new()
	director.build(state)
	var progress := ELSecondCampaign.for_chapter(profile, "White", scenario, number)
	if not progress.is_empty(): ELSecondCampaign.start_chapter(state, progress)
	for frame in 600:
		director.advance(0.05)
		if not director.dialogue.is_empty(): director.acknowledge("OK")
		elif frame > 5 and director.can_move(): break
	var ids := {}
	for id: int in state.objects:
		var item: Dictionary = state.objects[id]
		for key: String in ["S_Avatar", "K_Avatar", "Kinet01"]:
			if str(item.name).ends_with(key) and item.get("type") == "hero" and item.alive: ids[key] = id
	check(ids.size() == 3, "the chapter's allies and enemy are on the map (%s)" % str(ids.keys()))
	if ids.size() != 3:
		state.close()
		return {}
	var ally: Dictionary = state.object(ids.S_Avatar)
	check(ally.owner == 2 and ally.source_index < 0 and not state.hostile(state.object(state.main_hero), ally) and not ELFog.allied(state, 1, 2), "the allies belong to player 2, were made by the script and are peaceful (no shared vision)")
	# Script-made heroes beside the allies, on the same colourless ground: one
	# for the hostile player 4, one neutral (ExCreateHero).
	var template := str(state.object(ids.Kinet01).name)
	ids.made_enemy = state.create_hero(4, template, int(ally.x), int(ally.y))
	ids.made_neutral = state.create_hero(0, template, int(ally.x), int(ally.y))
	ids.own = state.main_hero
	var result := {"start": {}, "end": {}, "own_tolerant": bool(state.object(state.main_hero).get("colorless_tolerant", false))}
	for key: String in ids: result.start[key] = int(state.object(ids[key]).level)
	for day in DAYS: ELAdventureClock.end_day(state, state.object(state.main_hero))
	for key: String in ids: result.end[key] = int(state.object(ids[key]).level)
	print("  %s: day %d, levels %s -> %s" % ["on" if tolerant else "off", state.day, result.start, result.end])
	state.close()
	return result
