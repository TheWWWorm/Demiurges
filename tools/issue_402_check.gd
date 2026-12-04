extends SceneTree
## Regression check for player report #402 (both games): a spell or ability
## that may take a creature from either hero's graveyard first asks for the
## hero, and only a click on a hero portrait opens that hero's graveyard, as in
## both originals: Corpse Eater (DRAT), the Grey and Black Necromancers
## (FMFI, MLFI), the Pale samurai's Sinister Manifestation (SMFX, SMTG, SMWB),
## Quick Fix (QKFX) and Pale Revival (ORFT, after its creature). The spells
## and abilities that use the own graveyard only still open it at once
## (player report #123): Repair, the Dire Rat's recall.
##
##   godot --headless --path game --script ../tools/issue_402_check.gd
##
## Needs the original games' files (user://profiles.json); a game without them
## is skipped. The battle screen may write settings, as other checks do.

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	for edition: String in ["el1", "el2"]:
		if paths is not Dictionary or not paths.has(edition):
			print("SKIP: no %s files configured (user://profiles.json)" % edition)
			continue
		await _screen(edition)
	print("ISSUE 402: %d failure(s)" % failures)
	quit(int(failures > 0))

func _summoned(duel: ELDuel, side: int, card: String) -> int:
	var known := duel.creatures.keys()
	duel._summon(side, card)
	for key: int in duel.creatures:
		if not known.has(key):
			duel.creatures[key].sick = false
			duel.creatures[key].resting = false
			return key
	return -1

## Nothing chosen, no graveyard shown, both graveyards holding a cheap
## creature, no creatures in play.
func _reset(view: Node, duel: ELDuel) -> void:
	view.selection = -1
	view.selection_power = 0
	view.exchange_target = -1
	view.ability_selection.clear()
	view.inspect_graveyard = false
	view.selected_creature = -1
	for id: int in duel.creatures.keys(): duel.creatures.erase(id)
	for side in 2:
		duel.heroes[side].mana = 30
		duel.heroes[side].grave = ["STRT"]
		duel.heroes[side].hand = []
		duel.heroes[side].hand_slots = []
		duel.heroes[side].hand_view = []

func _ability(duel: ELDuel, id: int, key: String) -> Dictionary:
	for item: Dictionary in duel.abilities(id):
		if item.key == key: return item
	return {}

## The second hero's graveyard opens on its portrait and its creature is taken.
func _pick_enemy_entry(view: Node, duel: ELDuel, what: String) -> void:
	view._target(1)
	check(view.inspect_graveyard and view.selected_creature == 1, "%s: a click on the enemy portrait opens that graveyard" % what)
	var choice: Dictionary = view._grave_choice(0)
	check(not choice.is_empty() and choice.enabled, "%s: the enemy graveyard's creature can be chosen" % what)
	if not choice.is_empty() and choice.enabled: choice.action.call()
	check(duel.heroes[1].grave.is_empty(), "%s: the creature leaves the enemy graveyard (%s)" % [what, duel.error])

func _screen(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	for i in 3: await process_frame
	if not view.profiles.has(edition):
		view.queue_free()
		return
	view._hide_front_menu()
	view._start(edition, {"first_side": 0}, null, 402)
	view._skip_battle_presentation()
	var duel: ELDuel = view.duel
	var profile := duel.profile
	var spells := profile.table("CombatSpells")
	check(view._human_turn() and duel.active_side() == 0, "%s: the battle starts on the player's turn" % edition)

	# Creature abilities on either graveyard.
	for row: Array in [["DRAT", "gnaw"], ["FMFI", "necromancy"], ["MLFI", "necromancy"], ["SMFX", "sinister"], ["SMTG", "sinister"], ["SMWB", "sinister"]]:
		var card: String = row[0]
		if not spells.has(card): continue
		var what := "%s %s" % [edition, card]
		_reset(view, duel)
		var id := _summoned(duel, 0, card)
		var ability := _ability(duel, id, row[1])
		if ability.is_empty() or not duel.can_use_ability(id, ability.key):
			check(false, "%s: its graveyard ability is usable here (%s)" % [what, str(duel.abilities(id))])
			continue
		view.selected_creature = id
		view._select_ability(id, ability)
		check(view.ability_selection.get("target") == "grave" and not view.inspect_graveyard and view.selected_creature == id,
			"%s: the ability asks for a hero first, no graveyard opens (shown %d, graveyard %s)" % [what, view.selected_creature, view.inspect_graveyard])
		_pick_enemy_entry(view, duel, what)
		check(view.ability_selection.is_empty(), "%s: the ability is done" % what)

	# Quick Fix on either graveyard.
	if spells.has("QKFX"):
		var what := "%s QKFX" % edition
		_reset(view, duel)
		duel._give_card(0, "QKFX")
		view._cast_card(0)
		check(view.selection == 0 and not view.inspect_graveyard and view.selected_creature == -1, "%s: the spell asks for a hero first, no graveyard opens" % what)
		_pick_enemy_entry(view, duel, what)
		check(view.selection == -1 and duel.army(0).size() == 1, "%s: the creature returns under the caster (%s)" % [what, str(duel.army(0))])

	# Pale Revival: a pale creature, then either graveyard.
	if spells.has("ORFT") and ELCatalog.rule(profile, "ORFT").get("effect") == "pale_revival":
		var what := "%s ORFT" % edition
		_reset(view, duel)
		var own := _summoned(duel, 0, "STRT")
		duel.creatures[own].plane = true
		duel._give_card(0, "ORFT")
		view._cast_card(0)
		view._target(own)
		check(view.exchange_target == own and not view.inspect_graveyard, "%s: after the creature it asks for a hero, no graveyard opens" % what)
		_pick_enemy_entry(view, duel, what)

	# Own graveyard only: it still opens at once (#123).
	_reset(view, duel)
	view.selected_creature = 1
	duel._give_card(0, "REPR")
	view._cast_card(0)
	check(view.inspect_graveyard and view.selected_creature == 0, "%s REPR: Repair still opens the own graveyard at once (#123)" % edition)
	if spells.has("DMRT"):
		_reset(view, duel)
		var rat := _summoned(duel, 0, "DMRT")
		var ability := _ability(duel, rat, "recall_rat")
		if not ability.is_empty() and duel.can_use_ability(rat, ability.key):
			view.selected_creature = rat
			view._select_ability(rat, ability)
			check(view.inspect_graveyard and view.selected_creature == 0, "%s DMRT: the own-graveyard recall still opens it at once (#123)" % edition)
		else: print("SKIP: %s DMRT recall is not usable here" % edition)
	view.queue_free()
	for i in 2: await process_frame
