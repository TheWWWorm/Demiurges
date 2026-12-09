extends SceneTree
## Player report #443 (second game): with the Aviak Marksman's ability
## chosen, the spell cursor showed over the player's own creatures too,
## though the ability cannot be used on them.
##
## ELCursors.combat shows the spell cursor over a creature only where the
## creature's ability accepts it: its use's own target rules
## (ELDuel._first_creature_target_error, the pale abilities' rule, the swarm's
## price), the same ones that light the ability up. The shot names an
## attacking enemy only. Abilities of heroes and enchantments keep their
## own rule.
##
##   godot --headless --path game --script ../tools/issue_443_check.gd
##
## Needs the original games' files (user://profiles.json). Nothing is saved.

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no original game files configured (user://profiles.json)")
		quit(0)
		return
	for edition: String in ["el2", "el1"]:
		if not paths.has(edition): continue
		var profile := ELProfile.new()
		if not profile.mount(edition, str(paths[edition])):
			print("SKIP: %s files could not be mounted" % edition)
			continue
		_marksman(profile)
		_other_creature_abilities(profile)
	print("ISSUE 443: %d failure(s)" % fails)
	quit(fails)

func _summoned(duel: ELDuel, side: int, card: String) -> int:
	var before: Array = duel.creatures.keys()
	duel._summon(side, card)
	for id: int in duel.creatures:
		if id not in before: return id
	return -1

## A creature of `side` that is no Aviak Marksman (plain summons only).
func _plain(duel: ELDuel, side: int) -> int:
	var codes: Array = duel.profile.table("CombatCreatures").keys()
	codes.sort()
	for code: String in codes:
		if code == "AVMK" or ELCatalog.rule(duel.profile, code).get("effect") != "summon" or not ELCatalog.first_ability(duel.profile, code).is_empty(): continue
		if duel.profile.table("CombatCreatures")[code].get("Race", "") == "Wall": continue
		var id := _summoned(duel, side, code)
		if id >= 2 and duel.targetable(id): return id
	return -1

func _marksman(profile: ELProfile) -> void:
	var tag := profile.id + ": "
	var duel := ELDuel.new()
	check(duel.start(profile, 443), tag + "a battle starts")
	if duel.phase == ELDuel.Phase.FINISHED: return
	# The defender (the active side in the defence phase) holds the marksman.
	var enemy := duel.attacker
	var side := 1 - enemy
	var marksman := _summoned(duel, side, "AVMK")
	var own := _plain(duel, side)
	var attacker := _plain(duel, enemy)
	var idle := _plain(duel, enemy)
	check(marksman >= 2 and own >= 2 and attacker >= 2 and idle >= 2, tag + "the Aviak Marksman, an own creature and two enemy creatures are on the field")
	if marksman < 2 or own < 2 or attacker < 2 or idle < 2: return
	duel.phase = ELDuel.Phase.DEFENCE
	duel.attacks.append(attacker)
	check(duel.active_side() == side, tag + "the marksman's side acts in the defence phase")
	var key := String(ELCatalog.first_ability(profile, "AVMK").get("key", ""))
	print("INFO: %sability %s (%s)" % [tag, key, duel.ability_name("AVMK")])
	check(key == "shoot", tag + "the Aviak Marksman's ability is the shot")
	var pending := ELCursors.combat_pending(duel, -1, {"source": marksman, "key": key, "target": "creature"})
	check(pending.get("ability", {}).get("key") == key, tag + "the rail ability is the aiming")
	check(ELCursors.combat(duel, attacker, pending, -1) == "spell", tag + "the spell cursor over an attacking enemy creature")
	check(ELCursors.combat(duel, own, pending, -1) == "default", tag + "the default cursor over an own creature (#443)")
	check(ELCursors.combat(duel, marksman, pending, -1) == "default", tag + "the default cursor over the marksman itself")
	check(ELCursors.combat(duel, idle, pending, -1) == "default", tag + "the default cursor over an enemy creature that is not attacking")
	check(ELCursors.combat(duel, enemy, pending, -1) == "default" and ELCursors.combat(duel, side, pending, -1) == "default", tag + "the default cursor over either hero")
	# The cursor follows the rule the shot itself applies.
	for target: int in [attacker, own, marksman, idle]:
		var valid := ELCursors.combat(duel, target, pending, -1) == "spell"
		check(valid == duel._first_creature_target_error(marksman, pending.ability, target).is_empty(), tag + "cursor and shot agree on creature %d" % target)

## Every creature ability aimed at a creature: the spell cursor exactly over
## the creatures its use accepts.
func _other_creature_abilities(profile: ELProfile) -> void:
	var tag := profile.id + ": "
	var codes: Array = profile.table("CombatCreatures").keys()
	codes.sort()
	var compared := 0
	var mismatched: Array[String] = []
	for code: String in codes:
		var first := ELCatalog.first_ability(profile, code)
		if first.is_empty() or String(first.get("target", "")) != "creature": continue
		var duel := ELDuel.new()
		if not duel.start(profile, 443): continue
		var side := duel.active_side()
		var source := _summoned(duel, side, code)
		if source < 2: continue
		var own := _plain(duel, side)
		var enemy := _plain(duel, 1 - side)
		var pending := ELCursors.combat_pending(duel, -1, {"source": source, "key": first.key, "target": "creature"})
		for target: int in [source, own, enemy]:
			if target < 2: continue
			var valid := ELCursors.combat(duel, target, pending, -1) == "spell"
			var accepted: bool = duel._first_creature_target_error(source, pending.ability, target).is_empty() if not pending.ability.get("pale", false) else duel._pale_creature_target_error(source, pending.ability, target).is_empty()
			if first.key == "tap_race" and accepted: accepted = duel._tap_race_price(1 - side, target) <= duel.available_mana(side)
			compared += 1
			if valid != accepted: mismatched.append("%s/%s on %d" % [code, first.key, target])
	check(compared > 0 and mismatched.is_empty(), tag + "the cursor follows each creature ability's target rule (%d cases%s)" % [compared, "" if mismatched.is_empty() else ": " + ", ".join(mismatched)])
