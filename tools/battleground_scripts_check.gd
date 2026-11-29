extends SceneTree
## Headless check of which battleground scripts a second-game battle against a
## monster loads (ELBattleScripts.select), on chapter 32's map: the Ether Stir
## building (E2Blue1, a range battleground) and the Sea Halo next to it.
## - A hero within the building's range that attacks the monster carries the
##   range affect; it is loaded for the hero's side and once more for the
##   monster's side. The monster, a hero made for the battle, has no affects
##   of its own, so the script runs exactly once per side.
## - In a duel with those scripts, the monster's own creature is sent back to
##   its hand at its turn start by one Unsummon, with no script cast dropped.
## - A hero (not a monster) in range keeps its own range affect.
## - Mother Tick's script (chapter 23) casts one Tick Warrior per tick the
##   chapter counted (Adv_TickCount). An unset mission variable reads as nil,
##   as in the original, so before the chapter counts any ticks the script's
##   count arithmetic fails and it casts nothing.
## - Wolf Ancient's script (chapter 13) does not ship: the battle runs without
##   it.
##
##   godot --headless --path game --script ../tools/battleground_scripts_check.gd
##
## Needs the second game's files (user://profiles.json); without them it is
## skipped.

const Fixtures := preload("res://../tools/duel_fixtures.gd")

var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	_run(profile)
	_mother_tick(profile)
	print("BATTLEGROUND SCRIPTS: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _count(scripts: Array, name: String, side: int) -> int:
	return scripts.filter(func(item: Dictionary) -> bool: return str(item.name) == name and int(item.side) == side).size()

func _run(profile: ELProfile) -> void:
	var level := ELAdventureMap.new()
	var state := ELAdventureSession.new()
	if not level.load_map(profile, "e2mission24_32") or not state.start(level, 1, 212, "Maps/e2mission24"):
		check(false, "chapter 32's map opens")
		return
	var hero := state.object(state.main_hero)
	var site := {}
	for found: Dictionary in state.objects.values():
		if found.get("name") == "E2Blue1": site = found
	var monster := {}
	var best := 1 << 30
	for found: Dictionary in state.objects.values():
		if found.get("type") != "monster" or site.is_empty(): continue
		var dx := int(found.x) - int(site.x)
		var dy := int(found.y) - int(site.y)
		if dx * dx + dy * dy <= 100 and dx * dx + dy * dy < best:
			best = dx * dx + dy * dy
			monster = found
	if hero.is_empty() or site.is_empty() or monster.is_empty():
		check(false, "the hero, Ether Stir and a monster in its range exist")
		state.close()
		return
	# The hero stands on the monster's tile, as when it attacks.
	hero.x = monster.x
	hero.y = monster.y
	var scripts := ELBattleScripts.select(state, [hero.uid, monster.uid])
	check(_count(scripts, "EtherStir", 0) == 1 and _count(scripts, "EtherStir", 1) == 1,
		"against %s Ether Stir runs once for each side: %s" % [monster.get("name", "?"), str(scripts)])

	# The duel: the monster's creature goes back to its hand by one Unsummon.
	var duel: ELDuel = Fixtures.build(profile, {"heroes": [{"hand": []}, {"hand": []}]})
	if duel == null:
		check(false, "a duel fixture builds")
		state.close()
		return
	var entries := scripts.filter(func(item: Dictionary) -> bool: return str(item.name) == "EtherStir")
	duel.scripts = ELBattleScripts.new(duel)
	duel.scripts.load_all(entries)
	duel.scripts.in_combat = true
	duel._summon(1, "OGRE" if profile.table("CombatCreatures").has("OGRE") else profile.table("CombatCreatures").keys()[0])
	var id: int = duel.creatures.keys().back()
	var card: String = duel.creatures[id].card
	var hand_before: int = duel.heroes[1].hand.size()
	duel.scripts.turn_start(1, 2)
	duel.scripts.drain()
	check(not duel.creatures.has(id) and duel.heroes[1].hand.size() == hand_before + 1 and duel.heroes[1].hand.back() == card,
		"the monster's %s is back in its hand" % card)
	check(duel.scripts.notes.is_empty(), "no script cast is dropped: %s" % str(duel.scripts.notes))
	duel.scripts.close()

	# A hero in range keeps its own affect (and the monster gets its copy).
	var rival := {}
	for found: Dictionary in state.objects.values():
		if found.get("type") == "hero" and int(found.uid) != int(hero.uid): rival = found
	if not rival.is_empty():
		rival.x = site.x
		rival.y = site.y
		var against := ELBattleScripts.select(state, [hero.uid, rival.uid])
		check(_count(against, "EtherStir", 0) == 1 and _count(against, "EtherStir", 1) == 1,
			"between two heroes in range each carries its own Ether Stir: %s" % str(against))
	state.close()

func _mother_tick(profile: ELProfile) -> void:
	for count: Variant in [2.0, null]:
		var duel: ELDuel = Fixtures.build(profile, {"heroes": [{"hand": []}, {"hand": []}]})
		if duel == null:
			check(false, "a duel fixture builds")
			return
		duel.scripts = ELBattleScripts.new(duel)
		if count != null: duel.scripts.local_variables = {"Adv_TickCount": count}
		duel.scripts.load_all([{"name": "Maps\\e2mission23cMotherTick.scp", "side": 1}, {"name": "m14AncientWolfAutoEnergize", "side": 1}])
		check(duel.scripts.states.size() == 1 and duel.scripts.notes == ["Battle script m14AncientWolfAutoEnergize is not in the scripts archive; skipped."],
			"Mother Tick's script loads, Wolf Ancient's is not in the archive: %s" % str(duel.scripts.notes))
		duel.scripts.notes.clear()
		duel.scripts.turn_start(1, 1)
		duel.scripts.drain()
		var ticks := duel.army(1).filter(func(c: Dictionary) -> bool: return c.card == "TIWR").size()
		if count != null:
			check(ticks == 2 and duel.scripts.notes.is_empty(), "with two ticks counted Mother Tick casts two Tick Warriors (%d): %s" % [ticks, str(duel.scripts.notes)])
		else:
			check(ticks == 0 and duel.scripts.notes.size() == 1 and "nil" in duel.scripts.notes[0],
				"with no tick counted the script's count is nil and it casts nothing (%d): %s" % [ticks, str(duel.scripts.notes)])
		duel.scripts.close()
