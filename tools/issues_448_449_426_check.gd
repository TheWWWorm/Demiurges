extends SceneTree
## Regression checks for #448, #449 and #426: three first-game duel rules now
## work as in the second game.
##
## - #448: a rest spell (Enfeeblement, Immobilize, Paralyzation) cast on a
##   declared attacker withdraws it from the attack.
## - #449: Hostile Ambience leaves creatures that cannot be affected (the
##   Mechozaurs) ready when they arrive.
## - #426: Greater Healing raises health to the starting health and never
##   lowers health above it.
##
## tools/duel_rules_check.gd holds the computer opponent's compiled rules to
## these.
##
##   godot --headless --path game --script ../tools/issues_448_449_426_check.gd
##
## Needs the games' files (user://profiles.json); a missing game is skipped.

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	for game: String in ["el1", "el2"]:
		if paths is not Dictionary or not paths.has(game):
			print("SKIP: no %s files configured" % game)
			continue
		var profile := ELProfile.new()
		if not profile.mount(game, str(paths[game])):
			print("SKIP: %s files could not be mounted" % game)
			continue
		_rest_checks(profile)
		_ambience_checks(profile)
		_healing_checks(profile)
	print("ISSUES 448/449/426: %d failure(s)" % failures)
	quit(int(failures > 0))

func _duel(profile: ELProfile) -> ELDuel:
	var d := ELDuel.new()
	d.start(profile, 212)
	for hero: Dictionary in d.heroes:
		hero.spec = "NONE"
		hero.enchantments = []
	return d

func _ready_creature(d: ELDuel, side: int, card: String) -> int:
	d._summon(side, card)
	var id := d.next_id - 1
	if d.creatures.has(id):
		d.creatures[id].sick = false
		d.creatures[id].resting = false
	return id

## Ends phases until `side` is in its attack phase.
func _to_attack(d: ELDuel, side: int) -> void:
	for i in 8:
		if d.attacker == side and d.phase == ELDuel.Phase.ATTACK: return
		d.end_phase()

func _rest_checks(profile: ELProfile) -> void:
	var game := profile.id
	for card: String in ["ENFL", "IMMB", "WNPZ"]:
		if not profile.table("CombatSpells").has(card): continue
		var d := _duel(profile)
		var side := d.attacker
		_to_attack(d, side)
		var id := _ready_creature(d, side, _plain(profile))
		check(d.toggle_attack(id) and d.attacks.has(id), "%s %s: a creature is declared as an attacker" % [game, card])
		d.cast_free(side, card, [id], false)
		check(d.creatures[id].resting, "%s %s rests the attacker" % [game, card])
		check(not d.attacks.has(id), "%s %s withdraws the declared attacker (#448)" % [game, card])

func _ambience_checks(profile: ELProfile) -> void:
	var game := profile.id
	var d := _duel(profile)
	d.cast_free(1, "HOAM", [], false)
	for card: String in ["BRMZ", "IRMZ", "STMZ"]:
		if not profile.table("CombatCreatures").has(card): continue
		d._summon(0, card)
		var c: Dictionary = d.creatures[d.next_id - 1]
		check(c.flags.has("NoAffect") and not c.resting, "%s Hostile Ambience leaves the unaffected %s ready (#449)" % [game, card])
	d._summon(0, _plain(profile))
	check(d.creatures[d.next_id - 1].resting, "%s Hostile Ambience still rests an ordinary arrival" % game)

func _healing_checks(profile: ELProfile) -> void:
	var game := profile.id
	var d := _duel(profile)
	var side := d.attacker
	var top := int(d.heroes[side].maximum)
	d.heroes[side].health = top + 7
	d.cast_free(side, "GRHE", [], false)
	check(int(d.heroes[side].health) == top + 7, "%s Greater Healing keeps health above the starting health (#426: %d of %d)" % [game, int(d.heroes[side].health), top])
	d.heroes[side].health = 3
	d.cast_free(side, "GRHE", [], false)
	check(int(d.heroes[side].health) == top, "%s Greater Healing restores the starting health" % game)

func _plain(profile: ELProfile) -> String:
	var rows: Dictionary = profile.table("CombatCreatures")
	for card: String in ["ORWR", "GOBL", "STRT", "TRSN"]:
		if rows.has(card) and int(rows[card].get("Power", 0)) > 0 and not ELCatalog.flags(rows[card]).has("NoAffect"): return card
	return ""
