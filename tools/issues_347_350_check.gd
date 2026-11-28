extends SceneTree
## Player reports #347 (both games) and #350 (the second game's Stone Skin;
## the rules and the combat playback are shared).
##
## #347: an aggressive creature (the orc warrior) that blocked in the combat
## just shown is declared by the rules as the next turn's attacker at once
## (the turn ends with the combat), but its figure stayed home: the combat
## playback kept it among the figures that had already fought. Now it steps
## out to the front line like any declared attacker.
##
## #350: Stone Skin's reaction showed before the blow it softens (with the
## figures still closing in). The rules now announce it right after that
## blow's strike, so the combat shows it at the blow's impact, for a blow it
## only softens and for one it absorbs completely, on a creature and on a hero.
## Damage and the random sequence are unchanged.
##
##   godot --headless --path game --script ../tools/issues_347_350_check.gd
##
## Needs the original games' files (user://profiles.json). Nothing is saved.
const Fixtures := preload("res://../tools/duel_fixtures.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no original game files configured (user://profiles.json)")
		quit(0)
		return
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		if not paths.has(edition) or not profile.mount(edition, str(paths[edition])):
			print("SKIP: %s files are not available" % edition)
			continue
		await _aggressive_screen(edition)
		# Stone Skin is a card of the second game only; the rules that handle
		# it are shared.
		if ELCatalog.rule(profile, "STSK").is_empty():
			print("SKIP: %s has no Stone Skin" % edition)
			continue
		_stone_skin_rules(profile)
		for power: int in [5, 1]:
			await _stone_skin_screen(edition, power)
	print("ISSUES 347/350: %d failure(s)" % fails)
	quit(fails)

func _cr(card: String, owner: int, power: int, toughness: int, enchantments: Array = []) -> Dictionary:
	return {"card": card, "owner": owner, "power": power, "toughness": toughness, "flags": [], "enchantments": enchantments}

# --- #350 in the rules: the reaction follows the strike it softens -----------

func _stone_skin_rules(profile: ELProfile) -> void:
	if not profile.table("CombatCreatures").has("GROG"):
		print("SKIP: %s lacks the goblin" % profile.id)
		return
	# [what, heroes' enchantments, creatures, blocked, skinned target, expected damage on it]
	var cases := [
		["a blocker softening a blow", [[], []], [_cr("GROG", 0, 5, 9), _cr("GROG", 1, 1, 9, ["STSK"])], true, 3, 3],
		["a blocker absorbing a blow", [[], []], [_cr("GROG", 0, 1, 9), _cr("GROG", 1, 1, 9, ["STSK"])], true, 3, 0],
		["an attacker softening the counter-blow", [[], []], [_cr("GROG", 0, 1, 9, ["STSK"]), _cr("GROG", 1, 4, 9)], true, 2, 2],
		["a hero softening an unblocked blow", [[], ["STSK"]], [_cr("GROG", 0, 5, 9)], false, 1, 3],
	]
	for row: Array in cases:
		var label := "%s rules: %s" % [profile.id, row[0]]
		var heroes := [{"health": 20, "mana": 0, "maximum": 20, "enchantments": row[1][0]}, {"health": 20, "mana": 0, "maximum": 20, "enchantments": row[1][1]}]
		var duel := Fixtures.build(profile, {"rng": 7, "heroes": heroes, "creatures": row[2]})
		if duel == null:
			check(false, label + ": the position restores")
			continue
		var events: Array[Dictionary] = []
		duel.event.connect(func(data: Dictionary) -> void: events.append(data))
		var target := int(row[4])
		var health_before := int(duel.heroes[1].health)
		var ok := duel.toggle_attack(2) and duel.end_phase()
		if bool(row[3]): ok = ok and duel.assign_block(3, 2)
		ok = ok and duel.end_phase()
		if not ok:
			check(false, label + ": the attack is played (%s)" % duel.error)
			continue
		var skins: Array[int] = []
		for i in events.size():
			if events[i].kind == "stoneskin": skins.append(i)
		check(skins.size() == 1, "%s: one Stone Skin reaction (%d)" % [label, skins.size()])
		if skins.is_empty(): continue
		var at := skins[0]
		check(int(events[at].target) == target, "%s: on the skinned one" % label)
		var last_strike := -1
		for i in at:
			if events[i].kind == "strike": last_strike = i
		check(last_strike >= 0 and int(events[last_strike].to) == target,
			"%s: right after the strike it softens (event %d, strike %d)" % [label, at, last_strike])
		var dealt: int
		if target < 2:
			dealt = health_before - int(duel.heroes[target].health)
		else:
			dealt = events.filter(func(e: Dictionary) -> bool: return e.kind == "damage" and int(e.target) == target) \
				.reduce(func(sum: int, e: Dictionary) -> int: return sum + int(e.amount), 0)
		check(dealt == int(row[5]), "%s: the damage is unchanged (%d)" % [label, dealt])

# --- On screen -----------------------------------------------------------------

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _creature(view: Node, side: int, card: String, power: int, toughness: int, flags: Array = []) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 40)
	duel.cast_free(side, card, [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [power, toughness]
		c.flags = flags.duplicate()
		c.sick = false
		c.resting = false
		duel._refresh_stats(c)
		await _idle(view)
		return id
	return -1

## A duel view in its attack phase with an empty field.
func _open(edition: String) -> Node:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await process_frame
		return null
	view._start(edition)
	await _idle(view)
	var duel: ELDuel = view.duel
	if not view.profile.table("CombatCreatures").has("GROG"):
		print("SKIP: %s lacks the goblin" % edition)
		view.queue_free()
		await process_frame
		return null
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 40
		duel.heroes[side].spec = "NONE"
	await _idle(view)
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
		await _idle(view)
	return view

func _close(view: Node) -> void:
	view.queue_free()
	await process_frame
	await process_frame

## #347: the orc warrior blocks; its own turn begins with the combat's end and
## the rules declare it at once; its figure must step out.
func _aggressive_screen(edition: String) -> void:
	var label := "%s screen: an aggressive blocker's next turn" % edition
	var view: Node = await _open(edition)
	if view == null: return
	var duel: ELDuel = view.duel
	var a := duel.attacker
	var card := "ORWR" if view.profile.table("CombatCreatures").has("ORWR") else "GROG"
	var attacking := await _creature(view, a, "GROG", 1, 9)
	var orc := await _creature(view, 1 - a, card, 1, 9, ["Berserk"])
	if attacking < 2 or orc < 2 or not duel.toggle_attack(attacking):
		check(false, "%s: the attack is declared (%s)" % [label, duel.error])
		await _close(view)
		return
	duel.end_phase()
	await _idle(view)
	if not duel.assign_block(orc, attacking):
		check(false, "%s: the block is declared (%s)" % [label, duel.error])
		await _close(view)
		return
	await _idle(view)
	duel.end_phase()
	check(duel.attacker == 1 - a and duel.phase == ELDuel.Phase.ATTACK and duel.attacks.has(orc),
		label + ": the rules declare the orc as the next turn's attacker")
	var fought := false
	var out_frame := -1
	for frame in 2400:
		view.ai_clock = -1000.0
		await process_frame
		if view.melee.busy(): fought = true
		if fought and not view.melee.busy() and view.front_line.has(orc) and view.melee.away(orc) and not view.melee.moving(orc):
			out_frame = frame
			break
	check(fought, label + ": the combat is shown")
	check(out_frame >= 0, label + ": the orc's figure steps out to the front line (frame %d, front line %s)" % [out_frame, str(view.front_line)])
	await _close(view)

## #350: Stone Skin on a blocker; `power` 5 softens the blow to 3, 1 is
## absorbed completely. The reaction must show at the blow's impact.
func _stone_skin_screen(edition: String, power: int) -> void:
	var label := "%s screen: Stone Skin %s a blow" % [edition, "softening" if power > 2 else "absorbing"]
	var view: Node = await _open(edition)
	if view == null: return
	var duel: ELDuel = view.duel
	var a := duel.attacker
	var attacking := await _creature(view, a, "GROG", power, 9)
	var blocker := await _creature(view, 1 - a, "GROG", 0, 9)
	if attacking < 2 or blocker < 2:
		check(false, label + ": the creatures are summoned")
		await _close(view)
		return
	duel.creatures[blocker].enchantments.append({"born": duel.turn_serial, "card": "STSK", "id": duel.next_enchantment, "owner": 1 - a, "power": 0, "toughness": 0})
	duel.next_enchantment += 1
	if not duel.toggle_attack(attacking):
		check(false, "%s: the attack is declared (%s)" % [label, duel.error])
		await _close(view)
		return
	duel.end_phase()
	await _idle(view)
	if not duel.assign_block(blocker, attacking):
		check(false, "%s: the block is declared (%s)" % [label, duel.error])
		await _close(view)
		return
	await _idle(view)
	var effect_frame := [-1]
	var frame_now := [0]
	var walking := [false]
	var model: Node3D = view.models[blocker]
	view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
		if effect == "StoneSkinAbility" and effect_frame[0] < 0 and (bindings.get("Target", []) as Array).has(model):
			effect_frame[0] = frame_now[0]
			walking[0] = view.melee.moving(attacking) or view.melee.moving(blocker))
	duel.end_phase()
	var swing_frame := -1
	var hit_frame := -1
	var most := 0
	for frame in 2400:
		frame_now[0] = frame
		view.ai_clock = -1000.0
		await process_frame
		if swing_frame < 0 and view.models.has(attacking) and view.models[attacking].clip == "uattack": swing_frame = frame
		if hit_frame < 0 and view.shown_damage(blocker) > 0: hit_frame = frame
		most = maxi(most, view.shown_damage(blocker))
		if effect_frame[0] >= 0 and swing_frame >= 0 and not view.melee.busy(): break
	check(effect_frame[0] >= 0, label + ": the reaction is shown (frame %d)" % effect_frame[0])
	check(swing_frame >= 0 and effect_frame[0] > swing_frame, label + ": it shows after the attacker's swing begins (effect frame %d, swing frame %d)" % [effect_frame[0], swing_frame])
	check(not walking[0], label + ": nobody is still walking in when it shows")
	if power > 2:
		check(hit_frame >= 0 and effect_frame[0] == hit_frame, label + ": it shows with the softened blow's damage (effect frame %d, damage frame %d)" % [effect_frame[0], hit_frame])
		check(most == power - 2, label + ": the blow deals %d (%d)" % [power - 2, most])
	else:
		check(hit_frame < 0, label + ": the absorbed blow deals nothing")
	await _close(view)
