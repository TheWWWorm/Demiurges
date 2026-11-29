extends SceneTree
## Player reports #359 and #360 (second game, sounds).
##
## - #359: Diamanda's campaign battles ended without a victory fanfare. She
##   fights in a White shape, and the screen asked for buttons/Whitevictory.wav,
##   which neither game has: there is one fanfare per race (Red, Green, Blue,
##   Black). The original picks it by the hero's colour clamped to that list,
##   and a White hero takes the colour of the first non-White spell in her
##   book, so Diamanda's first chapter (a Synthet book) wins with the Synthets'
##   fanfare.
## - #360: a battle that gave two levels played the level-up sound once. The
##   original's LUOk always closes the level-up dialog; the next choice opens
##   a fresh dialog with adventure\victory.wav, so every choice has its sound.
##   A battle's dialogue still waits until every choice is made (#238).
##
##   godot --headless --path game --script ../tools/issues_359_360_check.gd
##
## Needs the second game's files (user://profiles.json). Saves of the second
## game are restored afterwards.

const LEVEL_SOUND := "Adventure/victory.wav"

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1440, 900)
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
	_fanfare_rule(profile)
	var hero := _diamanda_battle_hero(profile)
	view.queue_free()
	await frames(2)
	if not hero.is_empty(): await _fanfare_on_screen(hero)
	await _level_up_sounds()
	print("ISSUES 359-360: %d failure(s)" % fails)
	quit(fails)

# --- #359 ----------------------------------------------------------------------

func _fanfare_rule(profile: ELProfile) -> void:
	check(ELAudio.sound(profile, "buttons/Whitevictory.wav") == null, "#359: the game has no White fanfare")
	for colour: String in ["Red", "Green", "Blue", "Black"]:
		var path := ELBattleAudio.victory_fanfare(profile, {"faction": colour, "deck": ["AVSC"]})
		check(path == "buttons/%svictory.wav" % colour and ELAudio.sound(profile, path) != null, "#359: a %s hero wins with its own race's fanfare" % colour)
	var white_book: Array = []
	for code: String in profile.table("CombatSpells"):
		if String(profile.table("CombatSpells")[code].get("Color", "")) == "White": white_book.append(code)
		if white_book.size() == 3: break
	check(ELBattleAudio.victory_fanfare(profile, {"faction": "White", "deck": white_book + ["MCWO"]}) == "buttons/Blackvictory.wav", "#359: a White hero takes the colour of the first spell that is not White")
	check(ELBattleAudio.victory_fanfare(profile, {"faction": "White", "deck": white_book + ["AVSC", "MCWO"]}) == "buttons/Bluevictory.wav", "#359: ... in book order")
	check(ELBattleAudio.victory_fanfare(profile, {"faction": "White", "deck": white_book}) == "buttons/Blackvictory.wav", "#359: a book of White spells alone clamps to the last fanfare")

## Diamanda's side of a real battle in her first chapter (e2mission51).
func _diamanda_battle_hero(profile: ELProfile) -> Dictionary:
	var campaign := ELCampaign.new()
	if not campaign.load_campaign(profile, "White"):
		check(false, "#359: Diamanda's campaign loads")
		return {}
	var scenario := {}
	for row: Dictionary in campaign.scenarios:
		if str(row.get("script", "")).to_lower().ends_with("e2mission51"): scenario = row
	var map := ELAdventureMap.new()
	if scenario.is_empty() or not map.load_map(profile, str(scenario.file_name)):
		check(false, "#359: Diamanda's first chapter loads")
		return {}
	var state := ELAdventureSession.new()
	state.start(map, 1, 212, str(scenario.get("script", "")), int(str(scenario.get("player", "1"))), true)
	var director := ELAdventureDirector.new()
	director.build(state)
	var progress := ELSecondCampaign.for_chapter(profile, "White", scenario, 1)
	if not progress.is_empty(): ELSecondCampaign.start_chapter(state, progress)
	for frame in 400:
		director.advance(0.05)
		if not director.dialogue.is_empty(): director.acknowledge("OK")
		elif frame > 5 and director.can_move(): break
	var own := state.object(state.main_hero)
	var result := {}
	var ids: Array = state.objects.keys()
	ids.sort()
	for id: int in ids:
		var item := state.object(id)
		if item.get("type") not in ["hero", "monster"] or id == state.main_hero or not item.get("alive", false) or not state.hostile(own, item): continue
		if Array(item.get("cards", [])).is_empty(): continue
		var encounter := ELAdventureEncounter.new()
		if not encounter.prepare(state, state.main_hero, id) or encounter.battle == null:
			if state.vm != null: state.vm.error = ""
			continue
		var side := 0 if encounter.hero_id == state.main_hero else 1
		result = encounter.battle.heroes[side].duplicate(true)
		if encounter.battle.scripts != null: encounter.battle.scripts.close()
		break
	state.close()
	check(not result.is_empty(), "#359: a battle of Diamanda's first chapter is built")
	if result.is_empty(): return result
	check(String(result.get("faction", "")) == "White" and String(result.get("shape", "")).begins_with("Diamanda"), "#359: Diamanda fights in her White shape (%s, %s)" % [result.get("faction"), result.get("shape")])
	var fanfare := ELBattleAudio.victory_fanfare(profile, result)
	check(fanfare == "buttons/Bluevictory.wav" and ELAudio.sound(profile, fanfare) != null, "#359: her Synthet book wins with the Synthets' fanfare (%s)" % fanfare)
	return result

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

## The battle screen plays the fanfare when a hero of Diamanda's colour and
## book wins.
func _fanfare_on_screen(diamanda: Dictionary) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	view._start("el2")
	await _idle(view)
	var duel: ELDuel = view.duel
	var caster := duel.active_side()
	duel.heroes[caster].faction = "White"
	duel.heroes[caster].deck = (diamanda.deck as Array).duplicate()
	duel.heroes[1 - caster].health = 1
	duel.heroes[caster].mana = 20
	await _idle(view)
	view.battle_audio.requested.clear()
	if not duel.cast_free(caster, "ZAPP", [1 - caster], true):
		check(false, "#359: the deciding cast is legal (%s)" % duel.error)
	else:
		for i in 4000:
			view.ai_clock = -1000.0
			await process_frame
			if not view.ending.is_empty() and String(view.ending.stage) in ["victory", "over"]: break
		check(view.battle_audio.requested.has("buttons/Bluevictory.wav"), "#359: the battle screen plays the Synthets' fanfare for her win (%s)" % str(view.battle_audio.requested.filter(func(p: String) -> bool: return p.contains("victory"))))
		check(float(view.ending.get("fanfare", 0.0)) > 0.0, "#359: the fanfare is heard (%.2f s)" % float(view.ending.get("fanfare", 0.0)))
	view.queue_free()
	await frames(2)

# --- #360 ----------------------------------------------------------------------

func _sounds(map: ELAdventureView) -> int:
	return map.audio.played.count(LEVEL_SOUND) if map.audio != null else -1

func _choose(map: ELAdventureView) -> bool:
	var dialog := map.skills as ELSecondLevelUpView
	if dialog == null or dialog.offers.item_count == 0: return false
	dialog.select_offer(0)
	dialog.press_ok()
	return true

func _level_up_sounds() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await frames(3)
	var entry := {}
	for found: Dictionary in ELSingleScenario.maps(view.profiles.el2):
		if str(found.id).to_lower().ends_with("e2mission23"): entry = found
	var saves := _backup(ELSaveSlots.folder("el2"))
	await view._begin_campaign("el2", ELSingleScenario.scenario(entry), 1)
	var map: ELAdventureView = view.campaign_view
	if map == null:
		_restore(ELSaveSlots.folder("el2"), saves)
		check(false, "#360: chapter 23 opens on the map")
		view.queue_free()
		return
	var director := map.director
	for i in 40:
		if director.dialogue.is_empty(): break
		director.acknowledge("OK")
		await frames(3)
	for i in 600:
		if map._mission_fade == null: break
		await process_frame
	await frames(30)
	var state := map.state
	var hero := state.object(state.main_hero)
	# A battle that gave two levels, with the battle's dialogue waiting.
	hero.skill_points = 2
	hero.skill_offers = []
	var skills_before: Dictionary = hero.skills.duplicate()
	map._battle_level_hero = state.main_hero
	var speech := {"actor": -1, "title": "", "text_id": "", "text": "After the battle", "question": false, "arguments": [], "box": "text", "speaker_box": false}
	director.dialogue = speech
	map._present({"kind": "dialogue", "dialogue": speech})
	var heard := _sounds(map)
	for i in 120:
		if map.skills != null: break
		await process_frame
	check(map.skills is ELSecondLevelUpView, "#360: the level-up dialog opens for the first choice")
	check(_sounds(map) == heard + 1, "#360: ... with the level-up sound")
	check(_choose(map), "#360: the first skill is chosen")
	check(map.skills == null, "#360: LUOk closes the dialog, as in the original")
	check(not map.second_dialogue.visible, "#360: the battle's dialogue still waits for the second choice")
	for i in 120:
		if map.skills != null: break
		await process_frame
	check(map.skills is ELSecondLevelUpView, "#360: a fresh dialog opens for the second choice")
	check(_sounds(map) == heard + 2, "#360: ... and plays the level-up sound again (%d in all)" % (_sounds(map) - heard))
	check(not map.second_dialogue.visible, "#360: the dialogue stays closed under the second dialog")
	check(_choose(map), "#360: the second skill is chosen")
	await frames(60)
	check(map.skills == null and int(state.object(state.main_hero).get("skill_points", 0)) == 0, "#360: no choice is left and no dialog reopens")
	check(_sounds(map) == heard + 2, "#360: one level-up sound per choice")
	var learned := 0
	for code: String in state.object(state.main_hero).skills:
		learned += int(state.object(state.main_hero).skills[code]) - int(skills_before.get(code, -1))
	check(learned == 2, "#360: both choices are learned (%d ranks)" % learned)
	check(map.second_dialogue.visible, "#360: the battle's dialogue opens once every choice is made")
	director.acknowledge("OK")
	await frames(3)
	_restore(ELSaveSlots.folder("el2"), saves)
	view.queue_free()
	await frames(2)

func _backup(folder: String) -> Dictionary:
	var files := {}
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder): files[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return files

func _restore(folder: String, files: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file: String in DirAccess.get_files_at(folder):
		if not files.has(file): DirAccess.remove_absolute(folder.path_join(file))
	for file: String in files:
		var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if out != null: out.store_buffer(files[file])
