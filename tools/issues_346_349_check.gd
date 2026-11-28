extends SceneTree
## Regression check for #346 and #349, both games, as the originals play them:
##
## - #346 Flood (FLOD) keeps walkers and Thick Air (CNAR) keeps flyers from
##   recovering as their hero's turn begins. Each holds its own kind, so with
##   both in play, cast by either hero or one each, neither walkers nor flyers
##   recover; with one of them alone only its own kind stays down.
## - #349 Cannibalism (CNBL) may be cast by the defending hero in the defence
##   phase: the hero sacrifices one of its own creatures and gains its
##   toughness. Its card text stays as the original's, which does not say so.
##   A spell without the defence flag (Zap) is still refused there.
##
##   godot --headless --path game --script ../tools/issues_346_349_check.gd
##
## Needs the games' files (user://profiles.json); a game without them is
## skipped. Settings are never written.

const WALKER := "OGKN"
const FLYER := "GBAT"

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary: paths = {}
	for id: String in ["el1", "el2"]:
		if not paths.has(id):
			print("SKIP: no %s files configured (user://profiles.json)" % id)
			continue
		var profile := ELProfile.new()
		if not profile.mount(id, str(paths[id])):
			print("SKIP: %s files could not be mounted" % id)
			continue
		_floods(profile, id)
		_cannibalism(profile, id)
	print("ISSUES 346 349: %d failure(s)" % failures)
	quit(int(failures > 0))

## A fresh duel with no creatures, side 0 to act in its attack phase, both
## heroes at 20 health and 30 ether, without skills or specialisations (so no
## Flood mastery roll).
func _duel(profile: ELProfile) -> ELDuel:
	var duel := ELDuel.new()
	duel.start(profile, 5, {})
	for id: int in duel.creatures.keys(): duel.creatures.erase(id)
	_turn(duel, 0)
	for side in 2:
		var hero: Dictionary = duel.heroes[side]
		hero.health = 20
		hero.maximum = maxi(int(hero.get("maximum", 20)), 20)
		hero.mana = 30
		hero.channels = 5
		hero.hand = []
		hero.hand_slots = []
		hero.hand_view = []
		hero.enchantments = []
		hero.grave = []
		hero.spec = "NONE"
		hero.skills = {}
	return duel

## Ends phases until `side` acts in its attack phase.
func _turn(duel: ELDuel, side: int) -> void:
	for i in 8:
		if duel.active_side() == side and duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
	for hero: Dictionary in duel.heroes:
		hero.mana = 30
		hero.health = 20

func _summoned(duel: ELDuel, side: int, card: String) -> int:
	var known := duel.creatures.keys()
	duel._summon(side, card)
	for key: int in duel.creatures:
		if not known.has(key):
			duel.creatures[key].sick = false
			duel.creatures[key].resting = false
			return key
	return -1

## `side` casts `card` from its hand in its own turn.
func _cast(duel: ELDuel, side: int, card: String, target := -1) -> bool:
	_turn(duel, side)
	duel._give_card(side, card)
	return duel.cast(duel.heroes[side].hand.find(card), target)

# --- #346 --------------------------------------------------------------------

func _floods(profile: ELProfile, edition: String) -> void:
	var cases := [[], [["FLOD", 0]], [["CNAR", 0]], [["FLOD", 1]], [["CNAR", 1]],
		[["FLOD", 0], ["CNAR", 0]], [["FLOD", 0], ["CNAR", 1]], [["FLOD", 1], ["CNAR", 0]], [["FLOD", 1], ["CNAR", 1]],
		[["CNAR", 0], ["FLOD", 0]], [["CNAR", 1], ["FLOD", 0]]]
	for spells: Array in cases:
		var duel := _duel(profile)
		var label := "%s %s" % [edition, " + ".join(spells.map(func(s: Array) -> String: return "%s by side %d" % s)) if not spells.is_empty() else "no enchantment"]
		var cast_ok := true
		for s: Array in spells:
			if not _cast(duel, int(s[1]), String(s[0])):
				cast_ok = false
				check(false, "%s: side %d casts %s (%s)" % [label, s[1], s[0], duel.error])
		if not cast_ok: continue
		var flood := spells.any(func(s: Array) -> bool: return s[0] == "FLOD")
		var air := spells.any(func(s: Array) -> bool: return s[0] == "CNAR")
		# Side 0 is in its attack phase again (or about to be): tap everything.
		_turn(duel, 0)
		var ids := {}
		for side in 2:
			ids[side] = [_summoned(duel, side, WALKER), _summoned(duel, side, FLYER)]
			for id: int in ids[side]: duel.creatures[id].resting = true
		# Each side's creatures as that side's next turn begins.
		for side: int in [1, 0]:
			duel.end_phase()
			_turn(duel, side)
			var walker: Dictionary = duel.creatures[ids[side][0]]
			var flyer: Dictionary = duel.creatures[ids[side][1]]
			check(bool(walker.resting) == flood,
				"%s: side %d's walker %s at its turn start (%s)" % [label, side, "stays down" if flood else "rises", "down" if walker.resting else "up"])
			check(bool(flyer.resting) == air,
				"%s: side %d's flyer %s at its turn start (%s)" % [label, side, "stays down" if air else "rises", "down" if flyer.resting else "up"])

# --- #349 --------------------------------------------------------------------

## Side 0 attacks with a walker; returns the duel in side 1's defence phase.
func _defending(profile: ELProfile) -> Array:
	var duel := _duel(profile)
	var attacker := _summoned(duel, 0, WALKER)
	var own := _summoned(duel, 1, WALKER)
	var attacked := duel.toggle_attack(attacker)
	duel.end_phase()
	return [duel, own, attacked and duel.phase == ELDuel.Phase.DEFENCE and duel.active_side() == 1]

func _cannibalism(profile: ELProfile, edition: String) -> void:
	var setup := _defending(profile)
	var duel: ELDuel = setup[0]
	var own: int = setup[1]
	check(setup[2], "%s: side 1 defends against side 0's attack" % edition)
	check(duel.phase_allows("CNBL", ELDuel.Phase.DEFENCE), "%s: Cannibalism is allowed in the defence phase" % edition)
	duel._give_card(1, "CNBL")
	var index: int = duel.heroes[1].hand.find("CNBL")
	check(duel.can_cast_from_hand(index), "%s: the defender's Cannibalism is offered (%s)" % [edition, duel.error])
	var gain := int(duel.creatures[own].toughness)
	var before := int(duel.heroes[1].health)
	var ok := duel.cast(index, own)
	check(ok and not duel.creatures.has(own) and int(duel.heroes[1].health) == before + gain,
		"%s: the defender sacrifices its %s for %d health (cast %s, health %d -> %d, %s)" % [edition, WALKER, gain, ok, before, duel.heroes[1].health, duel.error])
	# A spell without the flag stays out of the defence phase.
	setup = _defending(profile)
	duel = setup[0]
	check(not duel.phase_allows("ZAPP", ELDuel.Phase.DEFENCE), "%s: Zap is still refused in the defence phase" % edition)
	# The original card text is kept as it is: it does not mention the phase.
	var text := profile.card_description("CNBL")
	check(not text.is_empty() and not text.contains("защит") and not text.to_lower().contains("defen") and not text.to_lower().contains("block"),
		"%s: Cannibalism keeps its original text (%s)" % [edition, text])
