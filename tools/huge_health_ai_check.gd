extends SceneTree
## The smarter computer player against a hero of enormous health (a long
## battle's bee loop stacked one to 86,000 on a stream). Each side's worth in
## the search stopped at a top (about 1,250 health in the first game), and
## the compiled engine's weighed a hero of some 60,000 and more like a lost
## battle: past those, every line looked alike and the computer just ended
## its turn, as the originals' computer does. The smarter player now weighs
## health from where it stands when it thinks, so the same position is
## played the same at 80 health and at two billion.
##
## The position: the computer holds two Fireballs and has two 3/3 creatures
## against one 1/1; it must harm the hero (attack and burn) at every health.
## The original computer player keeps the originals' top (it ends its turn).
##
##   godot --headless --path game --script ../tools/huge_health_ai_check.gd -- [--game=el1|el2] [--health=N]
##
## Run several copies with --game / --health to spread the cases over cores.

const Fixtures := preload("res://../tools/duel_fixtures.gd")
const HEALTH := [80, 1500, 86088, 3000000, 2000000000]

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.get_slice("=", 1)
	return fallback

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no game files configured (user://profiles.json)")
		quit(0)
		return
	var only := _arg("health", "")
	for edition: String in ["el1", "el2"]:
		if _arg("game", edition) != edition or not paths.has(edition): continue
		var profile := ELProfile.new()
		if not profile.mount(edition, str(paths[edition])): continue
		for health: int in HEALTH:
			if only != "" and int(only) != health: continue
			if ELCombatBrain.available: _case(profile, edition, health, true, true)
			_case(profile, edition, health, true, false)
		if only == "" or int(only) == 86088: _case(profile, edition, 86088, false, false)
	print("HUGE HEALTH AI: %d failure(s)" % fails)
	quit(fails)

func _case(profile: ELProfile, edition: String, health: int, smart: bool, engine: bool) -> void:
	var duel: ELDuel = Fixtures.build(profile, {"attacker": 1, "phase": "attack",
		"heroes": [{"health": health, "hand": [], "mana": 0},
			{"health": 60, "mana": 8, "channels": 8, "hand": ["FRBL", "FRBL", "BEWR"]}],
		"creatures": [{"owner": 1, "card": "BEWR", "power": 3, "toughness": 3, "flags": []},
			{"owner": 1, "card": "BEWR", "power": 3, "toughness": 3, "flags": []},
			{"owner": 0, "card": "BEWR", "power": 1, "toughness": 1, "flags": []}]})
	duel.heroes[0].maximum = health
	if smart: duel.smart_sides = [1]
	var was := ELCombatBrain.available
	ELCombatBrain.available = engine and was
	var copy := duel.search_copy()
	var played := []
	for step in 8:
		if copy.phase == ELDuel.Phase.FINISHED or copy.active_side() != 1: break
		var command: Dictionary = ELCombatSearch.think(copy, {}, false, ELCombatSearch.request(copy))
		ELCombatSearch.forget(copy)
		if command.is_empty() or not ELCombatSearch.apply(copy, command): break
		played.append(str(command.get("kind")))
		if command.get("kind") == "end_phase": break
	ELCombatBrain.available = was
	var harmed := health - int(copy.heroes[0].health)
	var who := "smarter (%s)" % ("compiled engine" if engine else "search") if smart else "original"
	if smart:
		check(played.count("attack") == 2 and harmed > 0, "%s, %s, hero of %d health: attacks with both and harms the hero (%s; %d taken)" % [edition, who, health, ", ".join(played), harmed])
	else:
		check(played.count("attack") == 0, "%s, %s, hero of %d health: keeps the originals' top and does not attack (%s)" % [edition, who, health, ", ".join(played)])
