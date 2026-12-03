extends "campaign_battles_check.gd"
## Paired real-AI fights, using campaign encounter construction and installed
## tables/scripts. Only the boss script differs within each pair. The two
## preset player builds are explicit proxies, not recorded campaign saves.
## --boss=diamanda|white-lord --difficulties=0,1,2 --builds=chapter,PRB5,PRB6
## --samples=4 --nodes=12000 --limit=144 --output=<jsonl> --seconds=90
## --builds=pale adds an authored Pale fighter/caster stress-test book.
## Baseline chunks use a test alias so the production correction is bypassed.
const BOSSES := [
	{"id": "diamanda", "campaign": "Black", "chapter": 3, "uid": 1661, "script": "Maps/e2mission44cDiamanda.scp"},
	{"id": "white-lord", "campaign": "White", "chapter": 4, "uid": 50186, "script": "Maps/e2mission54cWhiteLord.scp"},
]
const PALE_BOOK := ["SMFX", "SMFX", "SMTG", "SMTG", "SMTG", "SMTG", "SMWB", "SMWB",
	"OUE1", "OUE1", "OUE2", "OUE2", "PRFY", "PRFY", "CLNP", "CLNP"]
var comparison_difficulty := 1
var output: FileAccess
var results: Array[Dictionary] = []
var failures := 0

func _arg(name: String, fallback: String) -> String:
	if name == "difficulty": return str(comparison_difficulty)
	return super._arg(name, fallback)

func _write(row: Dictionary) -> void:
	output.store_line(JSON.stringify(row))
	output.flush()

func _run() -> void:
	game = "el2"
	var folder := _arg("el2", "")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if paths is Dictionary: folder = str(paths.get("el2", ""))
	profile = ELProfile.new()
	if not profile.mount("el2", folder) or not ELCombatBrain.available:
		printerr("Installed EL2 files and the native combat engine are required: " + profile.error)
		quit(1)
		return
	output = FileAccess.open(_arg("output", "user://boss-balance.jsonl"), FileAccess.WRITE)
	if output == null:
		printerr("Cannot open comparison output")
		quit(1)
		return
	OS.add_logger(catcher)
	ELCombatSearch.smart_engine = true
	ELCombatSearch.smart_engine_info = "full"
	ELCombatSearch.smart_engine_ms = 0
	ELCombatSearch.smart_engine_budget = int(_arg("nodes", "12000"))
	ELCombatSearch.smart_engine_prove = 0
	ELCombatSearch.smart_engine_beyond = 0
	ELCombatSearch.search_ms = 50
	_write({"type": "settings", "nodes": ELCombatSearch.smart_engine_budget, "think_ms": 0,
		"arguments": OS.get_cmdline_user_args(), "native": ELCombatBrain.available,
		"limitations": ["Short fixed-node full-information AI, not human win odds or the production five-second search.",
			"Chapter build is the isolated map hero, without carried campaign progress.",
			"PRB5/PRB6 are original Black presets on authored level-13, 46-life builds with 12 skill points and no artifacts.",
			"The optional pale build uses an authored mixed Pale fighter/caster book with the same level, life and skills.",
			"Seeds alternate starting sides; same seed, build and difficulty within a pair.",
			"Visual boss hooks run in real play but not AI lookahead, matching the game's current AI."]})
	var limit := int(_arg("limit", "144"))
	for boss: Dictionary in BOSSES:
		if not _arg("boss", "").is_empty() and boss.id != _arg("boss", ""): continue
		var alias := "verification/" + str(boss.script).get_file()
		ELBattleScripts.fixtures[ELBattleScripts.chunk_path(alias)] = profile.script_bytes(boss.script)
		var campaign := ELCampaign.new()
		if not campaign.load_campaign(profile, boss.campaign):
			failures += 1
			continue
		for difficulty_text: String in _arg("difficulties", "0,1,2").split(",", false):
			comparison_difficulty = int(difficulty_text)
			if results.size() >= limit: break
			var opened := _open(boss.campaign, boss.chapter, campaign.scenarios[boss.chapter])
			if opened.is_empty():
				failures += 1
				continue
			var state: ELAdventureSession = opened[0]
			var options := _options(state, int(opened[2]), int(boss.uid), boss.id == "white-lord")
			if options.is_empty():
				failures += 1
				state.close()
				continue
			for build: String in _arg("builds", "chapter,PRB5,PRB6").split(",", false):
				var setup := options.duplicate(true)
				if build != "chapter":
					var own: Dictionary = setup.players[0]
					own.cards = PALE_BOOK.duplicate() if build == "pale" else Array(ELCatalog.deck(profile, build))
					own.faction = "White" if build == "pale" else "Black"
					own.map_level = 13
					own.level = ELSpecs.second_levels([13, 13], comparison_difficulty)[0]
					own.spec_level = own.level
					own.health = 46
					own.skills = {"PRVD": 2, "CNLG": 2, "CONC": 1, "MSTR": 1, "SUPR": 1}
					own.specialization = "ETTI"
					own.erase("artifacts")
					if own.cards.size() != 16:
						printerr("Expected 16-card preset " + build)
						failures += 1
						continue
				for sample in int(_arg("samples", "4")):
					if results.size() >= limit: break
					for corrected: bool in [false, true]:
						var spec := {"type": "battle", "boss": boss.id, "difficulty": comparison_difficulty,
							"build": build, "sample": sample, "seed": 41001 + sample * 1009,
							"first_side": sample % 2, "corrected": corrected}
						var paired := setup.duplicate(true)
						paired.first_side = spec.first_side
						for entry: Dictionary in paired.get("scripts", []):
							if ELBattleScripts.chunk_path(entry.name) == ELBattleScripts.chunk_path(boss.script) and not corrected: entry.name = alias
						var result := _play(spec, paired)
						results.append(result)
						_write(result)
						print("BOSS %d %s d=%d %s sample=%d %s: %s winner=%d round=%d life=%d/%d ms=%d notes=%d" % [
							results.size(), boss.id, comparison_difficulty, build, sample, "fixed" if corrected else "original",
							result.status, result.winner, result.rounds, result.player_life, result.boss_life, result.elapsed_ms, result.notes.size()])
				state.commands.clear()
			state.close()
			opened.clear()
	ELPracticeAI.finish()
	ELBattleScripts.fixtures.clear()
	_write({"type": "summary", "games": results.size(), "failures": failures})
	output.close()
	print("BOSS BALANCE: %d fights, %d execution failures" % [results.size(), failures])
	quit(0 if failures == 0 else 1)

func _options(state: ELAdventureSession, hero: int, opponent: int, remote_attack: bool) -> Dictionary:
	var own := state.object(hero)
	var other := state.object(opponent)
	if other.is_empty(): return {}
	_enter(state, hero, opponent, "placed")
	own.x = other.x
	own.y = other.y
	if state.vm != null and state.vm.has_function("Hook_OnPreUse"):
		state.vm.invoke("Hook_OnPreUse", [float(opponent), float(hero)])
		state.commands.clear()
	var encounter := ELAdventureEncounter.new()
	encounter.remote = remote_attack
	if not encounter.prepare(state, hero, opponent) or encounter.battle == null:
		printerr("Could not prepare boss encounter: " + encounter.error)
		return {}
	var options := encounter.battle.setup.duplicate(true)
	options.script_difficulty = comparison_difficulty
	options.script_variables = state.variables.values.duplicate()
	_write({"type": "encounter", "difficulty": comparison_difficulty, "opponent": other.name,
		"setup": options, "loaded": encounter.battle.scripts.states.size() if encounter.battle.scripts != null else 0})
	if encounter.battle.scripts != null: encounter.battle.scripts.close()
	return options

func _play(spec: Dictionary, setup: Dictionary) -> Dictionary:
	var result := spec.duplicate(true)
	result.merge({"status": "invalid", "winner": -1, "rounds": 0, "player_life": 0, "boss_life": 0,
		"elapsed_ms": 0, "notes": [], "setup": setup})
	var duel := ELDuel.new()
	catcher.take()
	ELCombatSearch.reset_caches()
	if not duel.start(profile, int(spec.seed), setup):
		result.error = duel.error
		failures += 1
		return result
	duel.smart_sides.assign([0, 1])
	result.opening_hands = [duel.heroes[0].hand.duplicate(), duel.heroes[1].hand.duplicate()]
	result.boss_corrected = duel.scripts.states.any(func(s: Dictionary) -> bool: return bool(s.get("boss_corrected", false)))
	var began := Time.get_ticks_msec()
	var refused := ELPracticeAI.refused
	var empty := ELPracticeAI.empty
	var commands := 0
	var phase_commands := 0
	var mark: Array = []
	result.status = "running"
	while duel.phase != ELDuel.Phase.FINISHED:
		if Time.get_ticks_msec() - began > int(_arg("seconds", "90")) * 1000:
			result.status = "timeout"
			break
		if duel.round_number > 60 or commands >= 1200:
			result.status = "limit"
			break
		var here := [duel.turn_serial, duel.phase]
		if here != mark:
			mark = here
			phase_commands = 0
		phase_commands += 1
		if phase_commands > 80:
			result.status = "stalled"
			break
		ELPracticeAI.step(duel)
		commands += 1
	if duel.phase == ELDuel.Phase.FINISHED:
		result.status = "finished"
		result.winner = duel.winner
	result.rounds = duel.round_number
	result.player_life = int(duel.heroes[0].health)
	result.boss_life = int(duel.heroes[1].health)
	result.boss_turns = int(duel.heroes[1].turns)
	result.elapsed_ms = Time.get_ticks_msec() - began
	result.commands = commands
	result.refused = ELPracticeAI.refused - refused
	result.empty = ELPracticeAI.empty - empty
	result.notes = duel.scripts.notes.duplicate()
	result.script_cards = {}
	result.script_casts = {}
	result.boss_casts = {}
	for event: Dictionary in duel.history:
		if int(event.get("side", -1)) != 1: continue
		var card := str(event.get("card", ""))
		if event.get("kind") == "script_card": result.script_cards[card] = int(result.script_cards.get(card, 0)) + 1
		if event.get("kind") == "script_cast" or event.get("script", false) and event.get("kind") == "cast": result.script_casts[card] = int(result.script_casts.get(card, 0)) + 1
		if event.get("kind") == "cast" and not event.get("script", false): result.boss_casts[card] = int(result.boss_casts.get(card, 0)) + 1
	result.errors = catcher.take()
	if result.status != "finished" or result.refused > 0 or result.empty > 0 or not result.errors[0].is_empty() or result.boss_corrected != spec.corrected:
		failures += 1
	duel.scripts.close()
	return result
