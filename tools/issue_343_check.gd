extends SceneTree
## Regression check for #343, both games, as the originals play them: the
## Storm mastery specialisation (RLSS) turns Lightning Storm's blow on the
## caster's own creatures into a +3/+3 blessing until the next turn not
## theirs. That blessing is an enchantment of the Lightning Storm card itself:
##
## - it shows Lightning Storm's icon and name, not the specialisation's;
## - removing it costs nothing in the first game and Lightning Storm's price
##   (2) in the second: a Pteros pays that and takes it off;
## - a second-game creature in the Colourless Plane gets neither the blessing
##   nor the blow, and no mastery roll is made for it;
## - the second game's Spellweaver copies it as a real Lightning Storm card,
##   the Spellshifter takes it off into a Lightning Storm card, and the
##   Spelleater takes it off for Lightning Storm's price in ether;
## - a saved game that still names the blessing after the specialisation
##   loads it as the Lightning Storm enchantment.
##
##   godot --headless --path game --script ../tools/issue_343_check.gd
##
## Needs the games' files (user://profiles.json); a game without them is
## skipped. Settings are never written.

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1440, 900)
	await process_frame
	for edition: String in ["el1", "el2"]:
		await _edition(edition)
	print("ISSUE 343: %d failure(s)" % failures)
	quit(int(failures > 0))

func _edition(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: no %s files configured" % edition)
		view.queue_free()
		await frames(2)
		return
	var profile: ELProfile = view.profiles[edition]
	_storm(profile, edition)
	_pteros(profile, edition)
	if edition == "el2": _copiers(profile)
	_saved(profile, edition)
	await _strip(view, profile, edition)
	view.queue_free()
	await frames(2)

# --- rules -----------------------------------------------------------------

## A duel with no creatures, side 0 in its attack phase, heroes at 30 health
## and 40 ether; hero 0 has Storm mastery at level 20 with luck enough that
## every roll succeeds.
func _duel(profile: ELProfile) -> ELDuel:
	var duel := ELDuel.new()
	duel.start(profile, 7, {})
	for id: int in duel.creatures.keys(): duel.creatures.erase(id)
	_turn(duel, 0)
	for hero: Dictionary in duel.heroes:
		hero.hand = []
		hero.hand_slots = []
		hero.hand_view = []
		hero.enchantments = []
		hero.spec = "NONE"
		hero.skills = {}
	duel.heroes[0].spec = "RLSS"
	duel.heroes[0].spec_level = 20
	duel.heroes[0].luck = 30
	_refill(duel)
	return duel

func _refill(duel: ELDuel) -> void:
	for hero: Dictionary in duel.heroes:
		hero.health = 30
		hero.maximum = maxi(int(hero.get("maximum", 30)), 30)
		hero.mana = 40

## Ends phases until `side` acts in its attack phase.
func _turn(duel: ELDuel, side: int) -> void:
	for i in 8:
		if duel.active_side() == side and duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
	_refill(duel)

func _summoned(duel: ELDuel, side: int, card: String) -> int:
	var known := duel.creatures.keys()
	duel._summon(side, card)
	for key: int in duel.creatures:
		if not known.has(key):
			duel.creatures[key].sick = false
			duel.creatures[key].resting = false
			return key
	return -1

func _cast(duel: ELDuel, card: String, target := -1, enchantment := -1) -> bool:
	var side := duel.active_side()
	duel._give_card(side, card)
	return duel.cast(duel.heroes[side].hand.size() - 1, target, enchantment)

func _stats(duel: ELDuel, id: int) -> String:
	if not duel.creatures.has(id): return "dead"
	var c: Dictionary = duel.creatures[id]
	return "%d/%d%s" % [c.power, c.toughness, (" -%d" % int(c.damage)) if int(c.damage) > 0 else ""]

func _cards(duel: ELDuel, id: int) -> Array:
	return duel.creatures[id].enchantments.map(func(e: Dictionary) -> String: return String(e.card)) if duel.creatures.has(id) else []

func _mark(duel: ELDuel, id: int) -> Dictionary:
	if not duel.creatures.has(id): return {}
	for e: Dictionary in duel.creatures[id].enchantments:
		if e.card == "LGST": return e
	return {}

func _price(edition: String) -> int:
	return 0 if edition == "el1" else 2

## Side 0 (Storm mastery) with two Ticks, and in the second game a
## Spelleater still in the Colourless Plane, against `foes`; side 0 casts
## Lightning Storm. Returns [duel, own ids, foe ids].
func _stormed(profile: ELProfile, edition: String, foes: Array) -> Array:
	var duel := _duel(profile)
	var own: Array[int] = [_summoned(duel, 0, "TIWR"), _summoned(duel, 0, "TIWR")]
	if edition == "el2":
		var pale := _summoned(duel, 0, "OUE1")
		if not duel.in_plane(pale): duel.plane_change(pale, true)
		own.append(pale)
	var theirs: Array[int] = []
	for card: String in foes: theirs.append(_summoned(duel, 1, card))
	if edition == "el2":
		for id: int in theirs:
			if duel.pale(id) and not duel.in_plane(id): duel.plane_change(id, true)
	_refill(duel)
	var ok := _cast(duel, "LGST")
	check(ok, "%s: Lightning Storm is cast (%s)" % [edition, duel.error])
	return [duel, own, theirs]

func _storm(profile: ELProfile, edition: String) -> void:
	var made := _stormed(profile, edition, ["PTRS"])
	var duel: ELDuel = made[0]
	var own: Array = made[1]
	var foe: int = made[2][0]
	for id: int in own.slice(0, 2):
		var mark := _mark(duel, id)
		check(not mark.is_empty() and _cards(duel, id) == ["LGST"] and _stats(duel, id) == "5/5",
			"%s #343: a blessed Tick holds a Lightning Storm enchantment and is 5/5 (%s, %s)" % [edition, _cards(duel, id), _stats(duel, id)])
		check(not mark.is_empty() and duel.enchantment_price(mark) == _price(edition) and duel.dispellable(id, mark),
			"%s #343: the blessing can be removed for %d ether (%s)" % [edition, _price(edition), duel.enchantment_price(mark) if not mark.is_empty() else "none"])
		check(not profile.specialisation_mark("LGST") and duel.card_name("LGST") == duel.card_name(String(mark.get("card", ""))),
			"%s #343: the blessing goes by Lightning Storm's name and icon (%s)" % [edition, duel.card_name(String(mark.get("card", "")))])
	check(_stats(duel, foe) == "2/4 -3", "%s #343: the storm strikes the foe's Pteros (%s)" % [edition, _stats(duel, foe)])
	if edition == "el2":
		var pale: int = own[2]
		check(_cards(duel, pale).is_empty() and _stats(duel, pale) == "3/3",
			"el2 #343: a Spelleater in the Colourless Plane gets no blessing and no blow (%s, %s)" % [_cards(duel, pale), _stats(duel, pale)])
	# The blessing ends with the opponent's turn.
	_turn(duel, 1)
	check(_stats(duel, own[0]) == "5/5", "%s #343: the blessing lasts through the caster's turn end (%s)" % [edition, _stats(duel, own[0])])
	_turn(duel, 0)
	check(_stats(duel, own[0]) == "2/2" and _cards(duel, own[0]).is_empty(),
		"%s #343: and ends with the opponent's turn (%s, %s)" % [edition, _stats(duel, own[0]), _cards(duel, own[0])])

## The opponent's Pteros takes the blessing off for its price.
func _pteros(profile: ELProfile, edition: String) -> void:
	var made := _stormed(profile, edition, ["PTRS"])
	var duel: ELDuel = made[0]
	var tick: int = made[1][0]
	var pteros: int = made[2][0]
	_turn(duel, 1)
	duel.creatures[pteros].sick = false
	duel.creatures[pteros].resting = false
	var mark := _mark(duel, tick)
	var ok := not mark.is_empty() and duel.use_ability(pteros, "dispel", tick, int(mark.id))
	check(ok and _mark(duel, tick).is_empty() and _stats(duel, tick) == "2/2" and int(duel.heroes[1].mana) == 40 - _price(edition),
		"%s #343: a Pteros removes the blessing for %d ether (%s, %s, ether %d)" % [edition, _price(edition), duel.error, _stats(duel, tick), duel.heroes[1].mana])

## Second game: the Spelleater, Spellweaver and Spellshifter on the blessing.
func _copiers(profile: ELProfile) -> void:
	for pair: Array in [["OUE1", "absorb"], ["OUE2", "weave"], ["OUE3", "transpose"]]:
		var made := _stormed(profile, "el2", ["PTRS", pair[0]])
		var duel: ELDuel = made[0]
		var tick: int = made[1][0]
		var copier: int = made[2][1]
		_turn(duel, 1)
		duel.creatures[copier].sick = false
		duel.creatures[copier].resting = false
		var mark := _mark(duel, tick)
		var printed := int(profile.table("CombatSpells")["LGST"].Cost)
		var cost := int(ELCatalog.PALE_ABILITIES[pair[0]].cost)
		var ok := not mark.is_empty() and duel.use_ability(copier, pair[1], tick, int(mark.id))
		var hand: Array = duel.heroes[1].hand
		match pair[1]:
			"absorb":
				check(ok and _mark(duel, tick).is_empty() and int(duel.heroes[1].mana) == 40 - cost + printed and printed == 2,
					"el2 #343: the Spelleater removes the blessing and gains Lightning Storm's 2 ether (%s, ether %d)" % [duel.error, duel.heroes[1].mana])
			"weave":
				check(ok and not _mark(duel, tick).is_empty() and hand.back() == "LGST" and int(duel.heroes[1].mana) == 40 - cost - printed,
					"el2 #343: the Spellweaver copies the blessing as a Lightning Storm card (%s, hand %s, ether %d)" % [duel.error, hand, duel.heroes[1].mana])
				# The copy is a real Lightning Storm the copier's hero can cast.
				var struck := _summoned(duel, 0, "TIWR")
				var cast := duel.cast(hand.size() - 1)
				check(cast and _stats(duel, struck) == "dead" and _stats(duel, tick) == "5/5 -3",
					"el2 #343: and the copied Lightning Storm can be cast (%s, Ticks %s, %s)" % [duel.error, _stats(duel, struck), _stats(duel, tick)])
			"transpose":
				check(ok and _mark(duel, tick).is_empty() and hand.back() == "LGST" and int(duel.heroes[1].mana) == 40 - cost - printed,
					"el2 #343: the Spellshifter takes the blessing off into a Lightning Storm card (%s, hand %s, ether %d)" % [duel.error, hand, duel.heroes[1].mana])

## A save made before the fix names the blessing RLSS.
func _saved(profile: ELProfile, edition: String) -> void:
	var made := _stormed(profile, edition, ["TIWR"])
	var duel: ELDuel = made[0]
	var tick: int = made[1][0]
	# Saves keep luck within the games' range; the rolls are already made.
	duel.heroes[0].luck = 3
	var state: Dictionary = duel.snapshot()
	for c: Variant in state.creatures if state.creatures is Array else state.creatures.values():
		for e: Dictionary in c.enchantments:
			if e.card == "LGST":
				e.card = "RLSS"
				e.erase("price")
	var restored := ELDuel.new()
	var loaded := restored.restore(profile, {"format": "etherlords-duel", "version": 1, "state": state})
	var mark := _mark(restored, tick) if loaded else {}
	check(loaded and not mark.is_empty() and restored.enchantment_price(mark) == _price(edition) and _stats(restored, tick) == "5/5",
		"%s #343: an older save's storm blessing loads as Lightning Storm (%s, %s)" % [edition, restored.error, _cards(restored, tick) if loaded else []])

# --- the strip ---------------------------------------------------------------

func _strip(view: Node, profile: ELProfile, edition: String) -> void:
	var players := [{"faction": "Red", "level": 3, "cards": ELCatalog.available_cards(profile, "Red").slice(0, 8)},
		{"faction": "Green", "level": 3, "cards": ELCatalog.available_cards(profile, "Green").slice(0, 8)}]
	view._start(edition, {"arena": ELDuelMatch.arenas(profile)[0], "adventure": true, "players": players})
	view.demo = false
	await frames(10)
	var duel: ELDuel = view.duel
	if duel == null or not view._human_turn():
		check(false, "%s: a battle for the strip check starts on the player's turn" % edition)
		return
	var side := duel.active_side()
	for id: int in duel.creatures.keys(): duel._remove_creature(id, "unsummon")
	var tick := _summoned(duel, side, "TIWR")
	duel._mark(tick, ELDuel.STORM_MARK, 3, 3, duel.storm_mark_extra())
	await frames(4)
	view.selected_creature = tick
	view._fill_strip()
	var items: Array = view.rail.strip.items.filter(func(item: Dictionary) -> bool: return item.meta.has("enchantment"))
	var listed: Array = items.map(func(item: Dictionary) -> String: return str(item.meta.card))
	var icon: Variant = items[0].get("icon") if not items.is_empty() else null
	check(listed == ["LGST"] and (icon == null or icon == profile.card_icon("LGST")),
		"%s #343: the strip shows the blessing as Lightning Storm (%s)" % [edition, listed])
