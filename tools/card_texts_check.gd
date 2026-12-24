extends SceneTree

## Holds the corrected card texts (#491, #498, #500) to the battle rules: whose
## turn a poison or gas strikes in, what a Pale creature can escape into the
## Colourless Plane, and what keeps working there. Every corrected text must
## also change in the player's own game.
##
##   godot --headless --path game --script ../tools/card_texts_check.gd
##
## Needs the original games' files (user://profiles.json).

const CHANGED := {
	"el1": ["WETXTt", "Ab265", "STTXTt", "Ab239", "ENVMTt", "Ab76", "Ab288", "TRSNTt", "SWSNTt", "SFGSTt", "Ab210", "CNBLTt", "PLMRTt"],
	"el2": ["WETXTt", "Ab265", "STTXTt", "Ab239", "ENVMTt", "Ab76", "ESWSTt", "ETRSTt", "Ab288", "TRSNTt", "SWSNTt", "SFGSTt", "Ab210", "CNBLTt", "PLMRTt",
		"WTLKTt", "Ab283", "ENBRTt", "Ab322", "LFGRTt", "Ab328", "GIFTTt", "Ab363", "MNBRTt", "Ab365", "MNSTTt", "Ab366", "FTDSTt", "Ab97",
		"DWNDTt", "Ab70", "PLWPTt", "Ab343", "OCRPTt", "Ab360", "EXILTt", "DSIGTt"],
}

var profile: ELProfile
var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _init() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	for edition: String in ["el1", "el2"]:
		if paths is not Dictionary or not paths.has(edition):
			print("SKIP: no %s configured" % edition)
			continue
		profile = ELProfile.new()
		if not profile.mount(edition, str(paths[edition])):
			check(false, edition + " mounts: " + profile.error)
			continue
		var kept := PackedStringArray()
		for key: String in CHANGED[edition]:
			if profile.texts.has(key) and ELTextFixes.apply(edition, key, profile.texts[key]) == profile.texts[key]: kept.append(key)
		check(kept.is_empty(), "%s: every listed text is corrected%s" % [edition, "" if kept.is_empty() else ", not " + ", ".join(kept)])
		_turns(edition)
		_defence(edition)
		if edition == "el2":
			_escapes()
			_in_plane()
	print("CARD TEXTS: %d failure(s)" % failures)
	quit(0 if failures == 0 else 1)

func _duel() -> ELDuel:
	var duel := ELDuel.new()
	duel.start(profile, 212)
	for hero: Dictionary in duel.heroes:
		hero.health = 60
		hero.mana = 30
		hero.channels = 10
	return duel

func _summon(duel: ELDuel, side: int, card: String, plane := false) -> int:
	duel._summon(side, card)
	var id := duel.next_id - 1
	duel.creatures[id].sick = false
	duel.creatures[id].resting = false
	if plane: duel.creatures[id].plane = true
	return id

func _next_turn(duel: ELDuel) -> void:
	var side := duel.attacker
	for i in 8:
		duel.end_phase()
		if duel.attacker != side and duel.phase == ELDuel.Phase.ATTACK: return

func _turns(edition: String) -> void:
	# Cast by the first hero: the damage as its own turn ends, and as the
	# enchanted hero's does.
	var expected := {"WETX": [1, 0], "STTX": [3, 0], "ENVM": [0, 2], "ESWS": [0, 1]}
	for card: String in expected:
		var duel := _duel()
		if card == "ESWS": duel._mark(1, "ESWS" if edition == "el2" else "SWSN", 0, 0, {"owner": 0})
		else: duel.cast_free(0, card, [1] if card == "ENVM" else [], false)
		var taken := []
		for i in 2:
			var before := int(duel.heroes[1].health)
			_next_turn(duel)
			taken.append(before - int(duel.heroes[1].health))
		check(taken == expected[card], "%s: %s strikes %s (%s)" % [edition, card, "as the opponent's turn ends" if expected[card][1] == 0 else "as the enchanted hero's turn ends", taken])
	var duel := _duel()
	duel.cast_free(0, "SFGS", [], false)
	var taken := []
	for i in 2:
		var before := [int(duel.heroes[0].health), int(duel.heroes[1].health)]
		_next_turn(duel)
		taken.append([before[0] - int(duel.heroes[0].health), before[1] - int(duel.heroes[1].health)])
	check(taken == [[2, 2], [0, 0]] and duel._enchantment_count(0, "SFGS") == 1, "%s: Suffocating Gas strikes only as the turn of the hero wearing it ends" % edition)

func _defence(edition: String) -> void:
	for card: String in ["CNBL", "PLMR"]: check(card in ELDuel.DEFENCE_SPELLS[edition], "%s: %s may be cast in defence" % [edition, card])

## A sturdy Pale creature.
func _pale() -> String:
	for card: String in profile.table("CombatCreatures"):
		var row: Dictionary = profile.table("CombatCreatures")[card]
		if ELCatalog.flags(row).has("Outerplanar") and int(row.Toughness) == 6: return card
	return ""

func _escapes() -> void:
	for card: String in ["EXIL", "DSIG", "PLMR"]:
		var duel := _duel()
		var id := _summon(duel, 1, _pale())
		duel.creatures[id].plane = false
		check(duel.cast_free(0, card, [id], false) and not duel.creatures.has(id), "el2: a Pale creature does not dissipate from " + card)
	var duel := _duel()
	var id := _summon(duel, 1, _pale())
	duel.creatures[id].plane = false
	duel._enchant("DWND", 0, id, {"power": 0, "toughness": -4, "lethal": true})
	check(duel.creatures.has(id) and int(duel.creatures[id].toughness) == 2, "el2: one Dwindle leaves it 2 health")
	duel.cast_free(0, "DWND", [id], false)
	check(not duel.creatures.has(id), "el2: a Pale creature dwindled to nothing dies")

func _in_plane() -> void:
	var pale := _pale()
	for card: String in ["ENBR", "LFGR"]:
		var duel := _duel()
		var id := _summon(duel, 0, pale)
		duel.creatures[id].plane = false
		duel.cast_free(0, card, [id], false)
		duel.creatures[id].plane = true
		duel._damage(id, 3, false, false, true, true)
		check(duel.creatures.has(id) and int(duel.creatures[id].damage) == 0, "el2: %s protects in the Colourless Plane" % card)
	var duel := _duel()
	var id := _summon(duel, 1, pale)
	duel.creatures[id].plane = false
	duel.cast_free(0, "WTLK", [id], false)
	duel.creatures[id].plane = true
	duel._kill(id)
	check(duel.army(0).size() == 1 and int(duel.heroes[0].health) == 66, "el2: Water Link returns a creature that dies in the Colourless Plane")
	for card: String in ["MNBR", "MNST"]:
		var gains := []
		for plane: bool in [false, true]:
			duel = _duel()
			id = _summon(duel, 1, pale)
			duel.creatures[id].plane = false
			duel.cast_free(0, card, [id], false)
			duel.creatures[id].plane = plane
			_next_turn(duel)
			_next_turn(duel)
			gains.append([int(duel.heroes[0].channels), int(duel.heroes[0].mana)])
		duel = _duel()
		_next_turn(duel)
		_next_turn(duel)
		var plain := [int(duel.heroes[0].channels), int(duel.heroes[0].mana)]
		check(gains[0] == gains[1] and gains[0] != plain, "el2: %s pays its caster while the creature is in the Colourless Plane (%s, without it %s)" % [card, gains, plain])
	duel = _duel()
	id = _summon(duel, 0, pale)
	duel.creatures[id].plane = false
	duel.cast_free(0, "GIFT", [id], false)
	duel.creatures[id].plane = true
	check(duel.gift_turns(1) == 2, "el2: Gift counts in the Colourless Plane")
	duel = _duel()
	id = _summon(duel, 1, pale, true)
	duel.creatures[id].damage = 2
	duel.cast_free(0, "FTDS", [], false)
	_next_turn(duel)
	_next_turn(duel)
	check(int(duel.creatures[id].damage) == 2, "el2: Fatal Disease keeps wounds open in the Colourless Plane")
	duel = _duel()
	id = _summon(duel, 1, pale, true)
	duel.cast_free(0, "PLWP", [], false)
	_next_turn(duel)
	var stood := duel.creatures.has(id)
	_next_turn(duel)
	check(stood and not duel.creatures.has(id), "el2: Pale Warp strikes as the turn of the hero wearing it begins")
	duel = _duel()
	id = _summon(duel, 1, pale, true)
	duel.cast_free(0, "OCRP", [id], false)
	var hands := [duel.heroes[0].hand.size(), duel.heroes[1].hand.size()]
	_next_turn(duel)
	var after_own := int(duel.heroes[0].hand.size())
	_next_turn(duel)
	check(after_own == hands[0] and duel.heroes[0].hand.size() == hands[0] + 2, "el2: Cripple's caster draws one spell more as its turn begins")
