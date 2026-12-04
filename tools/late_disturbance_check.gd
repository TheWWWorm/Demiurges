extends SceneTree
## A battle that runs for hundreds of turns. The second game's ether
## disturbance grows by half each turn; in the original its 32-bit value
## overflowed past about the eightieth turn (random damage, then, from about
## the hundred and tenth, none at all). Here it stops at the largest 32-bit
## value and keeps striking. The first game's grows by a point a turn.
## Checks the rule's numbers, a real turn start with a hero whose health is
## beyond any reach, and the computer's search (both engines) that late.
##
##   godot --headless --path game --script ../tools/late_disturbance_check.gd

const Fixtures := preload("res://../tools/duel_fixtures.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no game files configured (user://profiles.json)")
		quit(0)
		return
	# The rule alone.
	var hero := {"turns": 0, "level": 10, "skills": {}}
	var foe := {"skills": {}}
	var previous := 0
	var growing := true
	for turns in range(1, 1001):
		hero.turns = turns
		var amount := ELHeroEffects.disturbance(true, hero, foe)
		if amount < previous or amount < 0: growing = false
		previous = amount
	check(growing, "the second game's disturbance never falls or turns negative over a thousand turns")
	hero.turns = 1000
	check(ELHeroEffects.disturbance(true, hero, foe) == 2147483647, "it stops at the largest 32-bit value")
	check(ELHeroEffects.disturbance(false, hero, foe) == 1000 - 1 - 10 - 10, "the first game's still grows a point a turn")
	for edition: String in ["el2", "el1"]:
		if not paths.has(edition): continue
		var profile := ELProfile.new()
		if not profile.mount(edition, str(paths[edition])): continue
		for turns: int in [80, 110, 500]:
			_late(profile, edition, turns)
	print("LATE DISTURBANCE: %d failure(s)" % fails)
	quit(fails)

## A duel at the given turn: the next turn's disturbance strikes, and the
## computer still chooses a command.
func _late(profile: ELProfile, edition: String, turns: int) -> void:
	var duel: ELDuel = Fixtures.build(profile, {"heroes": [{"hand": [], "mana": 0}, {"hand": [], "mana": 0}]})
	for side in 2:
		duel.heroes[side].turns = turns
		duel.heroes[side].health = 4000000000 if edition == "el2" else 100000
		duel.heroes[side].maximum = duel.heroes[side].health
	var struck := []
	duel.event.connect(func(data: Dictionary) -> void:
		if data.get("kind") == "disturbance": struck.append(int(data.amount)))
	var side := duel.attacker
	var before := int(duel.heroes[1 - side].health)
	duel.end_phase()
	duel.end_phase()
	var hit: int = struck[0] if not struck.is_empty() else 0
	var expected := ELHeroEffects.disturbance(edition == "el2", duel.heroes[1 - side], duel.heroes[side])
	check(hit > 0 and hit == expected, "%s turn %d: the disturbance strikes for %d" % [edition, turns, hit])
	check(int(duel.heroes[1 - side].health) == before - hit or duel.phase == ELDuel.Phase.FINISHED, "%s turn %d: the hero loses exactly that" % [edition, turns])
	if duel.phase == ELDuel.Phase.FINISHED: return
	# The game's own path to a command (the compiled engine where it is
	# built, the script search otherwise), and the script search alone.
	for engine: bool in [true, false]:
		if engine and not ELCombatBrain.available: continue
		var was := ELCombatBrain.available
		ELCombatBrain.available = engine
		var copy := duel.search_copy()
		var command: Dictionary = ELCombatSearch.think(copy, {}, false, ELCombatSearch.request(copy))
		ELCombatBrain.available = was
		ELCombatSearch.forget(copy)
		check(not command.is_empty() and ELCombatSearch.apply(copy, command), "%s turn %d: the %s search still answers (%s)" % [edition, turns, "compiled" if engine else "script", str(command.get("kind", "none"))])
