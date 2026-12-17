extends SceneTree
## Pacing of the optional research ruleset (ELFirstResearch): computer lords
## play a single mission for N days with the ruleset on, the human idle, and
## each lord's research is printed at the marked days.
##   godot --headless --path game --script ../tools/first_research_pace.gd -- --map=<id end> [--days=60] [--marks=20,40,60] [--research=false] [--list] [--books]
## Needs the original game's files (user://profiles.json). Nothing is saved.
var state: ELAdventureSession
var director: ELAdventureDirector

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el1") or not profile.mount("el1", str(paths.el1)):
		print("SKIP: no first-game files configured (user://profiles.json)")
		quit()
		return
	var wanted := _arg("map", "mmission01").to_lower()
	var entry := {}
	for found: Dictionary in ELSingleScenario.maps(profile):
		if "--list" in OS.get_cmdline_user_args(): print(found.id)
		if str(found.id).to_lower().ends_with(wanted): entry = found
	if entry.is_empty():
		print("No map " + wanted)
		quit(1)
		return
	var map := ELAdventureMap.new()
	state = ELAdventureSession.new()
	director = ELAdventureDirector.new()
	if not map.load_map(profile, str(entry.id)) or not state.start(map, 1, 212, str(entry.get("script", "")), int(entry.get("player", 1)), false) or not director.build(state):
		print("FAIL %s: %s %s %s" % [entry.id, map.error, state.error, director.error])
		quit(1)
		return
	director.smart_ai = true
	director.free_movement = true
	director.fast_mode = true
	ELFirstResearch.configure(state, _arg("research", "true") == "true")
	var marks: Array = Array(_arg("marks", "20,40,60").split(",")).map(func(text: String) -> int: return int(text))
	# The first day each lord knows a spell of the last layer.
	var tops := {}
	for day in int(_arg("days", "60")):
		if not _settle() or not director.end_day() or not _settle():
			print("ENDED %s day %d: outcome '%s' %s %s" % [entry.id, int(state.day), state.outcome, director.notice, director.error])
			break
		for player: int in state.players:
			if player < 1 or tops.has(player): continue
			for code: String in ELFirstResearch.unlocked(state, player):
				if int(ELFirstResearch.place(state, player, code).get("layer", 0)) == 4: tops[player] = int(state.day) - 1
			if tops.has(player): print("TOP %s day %d P%d %s: earned %d, spells %d, spent %s" % [entry.id, tops[player], player, state.players[player].color, int(ELFirstResearch.data(state, player).earned), ELFirstResearch.unlocked(state, player).size(), ELFirstResearch.spent(state, player)])
		if not marks.has(int(state.day) - 1): continue
		for player: int in state.players:
			if player < 1 or not ELFirstScenario.alive(state, player): continue
			var record := ELFirstResearch.data(state, player)
			var depth := 0
			var copies := 0
			for code: String in record.learned:
				depth = maxi(depth, int(ELFirstResearch.place(state, player, code).layer) + 1)
				copies += int(record.copies.get(code, 0))
			var heroes := ELFirstAI.heroes_of(state, player)
			var runed := 0
			var slots := 0
			for hero: Dictionary in heroes:
				for index in hero.cards.size():
					slots += 1
					if not ELRunes.unlimited(profile, hero, str(hero.cards[index])) and int(hero.rune_uses[index]) > 0: runed += 1
			print("PACE %s day %d P%d %s%s: earned %d (%d a day now), %d left, spells %d, further copies %d, deepest layer %d, spent %s, heroes %d, book slots with a loaded spell %d/%d" % [
				entry.id, int(state.day) - 1, player, state.players[player].color, " (human, idle)" if player == state.current_player else "",
				int(record.earned), ELFirstResearch.income(state, player), int(record.points), record.learned.size(), copies, depth, ELFirstResearch.spent(state, player), heroes.size(), runed, slots])
			# --books: each hero's book, "*" a researched spell, with its value.
			if "--books" in OS.get_cmdline_user_args():
				var mastered := ELFirstResearch.unlocked(state, player)
				print("  researched: " + ", ".join(record.learned.map(func(code: String) -> String: return "%s %s%s" % [["I", "II", "III", "IV", "V"][ELFirstResearch.place(state, player, code).layer], profile.text(profile.table("CombatSpells")[code].Name), " x%d" % (1 + int(record.copies[code])) if record.copies.has(code) else ""])))
				for hero: Dictionary in heroes:
					var line: Array[String] = []
					for index in hero.cards.size():
						var code := str(hero.cards[index])
						line.append("%s%s %.1f r%d" % ["*" if mastered.has(code) else "", profile.text(profile.table("CombatSpells")[code].Name) if profile.table("CombatSpells").has(code) else code, ELFirstAIEconomy.spell_value(profile, code), int(hero.rune_uses[index])])
					print("  hero %d L%d: %s" % [int(hero.uid), int(hero.get("level", 0)), " | ".join(line)])
					var left: Array[String] = []
					var stock := ELFirstResearch.stocked(state, hero)
					for code: String in mastered:
						if hero.cards.has(code): continue
						left.append("%s %.1f%s" % [profile.text(profile.table("CombatSpells")[code].Name), ELFirstAIEconomy.spell_value(profile, code), "" if stock.has(code) else " (not allowed)"])
					print("    not taken: " + ", ".join(left))
	if not director.error.is_empty(): print("ERROR ", director.error)
	state.close()
	quit()

## As tools/first_ai_sim.gd: dialogues are acknowledged, battles resolved by
## the computer's rule (the idle human's heroes lose none: the attacker wins).
func _settle() -> bool:
	for step in 200000:
		if not director.error.is_empty() or not state.outcome.is_empty(): return director.error.is_empty() and state.outcome.is_empty()
		if not director.dialogue.is_empty():
			director.acknowledge("OK")
			continue
		if director.encounter != null:
			var first := state.object(director.encounter.attacker())
			var second := state.object(director.encounter.target())
			director.encounter = null
			var mine := first if int(first.owner) == state.current_player else second
			var other := second if mine == first else first
			ELFirstAI.resolve(director, first, second, int(other.uid) if int(mine.owner) == state.current_player else -1)
			continue
		if director._shopping():
			if director.first_shop != null: director.first_shop.cancel()
			if director.rune_shop != null: director.rune_shop.cancel()
			director.first_shop = null
			director.rune_shop = null
			continue
		if director.strategy.is_empty() and director.movement.is_empty() and director.travel.is_empty() and director.free_queue.is_empty() and state.commands.is_empty() and director.can_move(): return true
		director.advance(0.1)
	print("day %d: the turn did not settle" % state.day)
	return false
