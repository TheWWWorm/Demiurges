extends SceneTree
## Second-game battle-script notes of tools/campaign_battles_check.gd.
##
## Script casts on a creature in the Colourless Plane. The original checks a
## plain ExCastSpell only for the shape of its targets (a creature id that is
## in play), so it may name a creature in the Colourless Plane: Pain Link's
## battleground enchants an arriving pale creature, Insanity's Hunger is cast
## on one (and does nothing to it, as it takes no damage there). Only
## ExCastSpellWithEffects goes the way of a hand cast, which refuses such a
## creature, and then nothing happens (no card, no ether). The port refused
## both kinds; now only the second.
##
## Chapter 23's Mother Tick counts the ticks (Adv_TickCount) the chapter made:
## the chapter's Hook_OnPreUse makes the first when the hero takes the west
## tunnel or teleport, the only ways into the Mother Tick's ground, so the
## count is always set when she is met. The campaign check now takes the hero
## through that tunnel first and the boss script no longer fails.
##
## Chapter 13's Wolf Ancient names a battle script that no scripts archive the
## game mounts (1.01 or 1.03, any patch archive) or loose file holds; the
## original then runs the battle with no script, as the port does.
##
##   godot --headless --path game --script ../tools/battle_script_notes_check.gd
##
## Needs the original second game's files (user://profiles.json). Nothing is saved.
const Fixtures := preload("res://../tools/duel_fixtures.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	_plane_casts(profile)
	_missing_script(profile)
	_mother_tick()
	print("BATTLE SCRIPT NOTES: %d failure(s)" % fails)
	quit(fails)

func _duel(profile: ELProfile) -> ELDuel:
	var heroes := [{"health": 20, "mana": 10, "maximum": 20, "hand": []}, {"health": 20, "mana": 10, "maximum": 20, "hand": []}]
	var duel := Fixtures.build(profile, {"rng": 7, "heroes": heroes, "creatures": [
		{"card": "OUD1", "owner": 0}, {"card": "GROG", "owner": 0}, {"card": "OUD1", "owner": 1}]})
	if duel != null:
		duel.creatures[2].plane = true
		duel.creatures[4].plane = true
		duel.scripts_began = true
	return duel

func _plane_casts(profile: ELProfile) -> void:
	var duel := _duel(profile)
	if duel == null:
		check(false, "the position restores")
		return
	check(duel.in_plane(2) and not duel.in_plane(3), "the pale creature is in the Colourless Plane, the other in the Ether")
	# Pain Link's battleground: ExCastSpell(exMe, "PALN", <the arrival>).
	var ok := duel.cast_free(0, "PALN", [2.0], false)
	check(ok, "a plain script cast of PALN on a creature in the Colourless Plane is accepted (%s)" % duel.error)
	check(Array(duel.creatures[2].enchantments).any(func(e: Dictionary) -> bool: return e.card == "PALN"), "the creature in the Colourless Plane wears the Pain Link (asleep there, as coloured enchantments are)")
	check(int(duel.heroes[0].mana) == 10, "a plain script cast costs nothing")
	ok = duel.cast_free(0, "PALN", [3.0], false)
	check(ok and duel._enchantment_count(3, "PALN") == 1, "a plain script cast of PALN on a creature in the Ether is accepted")
	# Insanity's Hunger on a pale creature: cast, but no damage in the plane.
	ok = duel.cast_free(1, "HUNG", [4.0], false)
	check(ok, "a plain script cast of HUNG on a creature in the Colourless Plane is accepted (%s)" % duel.error)
	check(duel.creatures.has(4) and int(duel.creatures[4].damage) == 0, "Hunger does not hurt a creature in the Colourless Plane")
	# ExCastSpellWithEffects goes the hand cast's way and is refused.
	duel = _duel(profile)
	var hand: Array = duel.heroes[1].hand.duplicate()
	ok = duel.cast_free(1, "TWEN", [4.0], true)
	check(not ok and duel.error == "This creature is in the Colourless Plane.", "a script cast with effects on a creature in the Colourless Plane is refused (%s)" % duel.error)
	check(int(duel.heroes[1].mana) == 10 and duel.heroes[1].hand == hand and duel._enchantment_count(4, "TWEN") == 0, "the refused cast leaves the ether, the hand and the creature as they were")
	duel.error = ""
	ok = duel.cast_free(0, "TWEN", [3.0], true)
	check(ok and duel._enchantment_count(3, "TWEN") == 1 and int(duel.heroes[0].mana) == 10, "a script cast with effects on a creature in the Ether is made and costs nothing in the end")
	# A hand cast still refuses the plane.
	duel = _duel(profile)
	check(not duel._target_error("PALN", 2).is_empty(), "a hand cast still may not name a creature in the Colourless Plane")

func _missing_script(profile: ELProfile) -> void:
	const NAME := "m14AncientWolfAutoEnergize"
	check(profile.script_bytes(NAME).is_empty(), "no scripts archive or loose file holds %s" % NAME)
	var similar: Array[String] = []
	var archive: ELArchive = profile.archives.get("scripts")
	if archive != null:
		for key: String in archive.entries:
			if key.contains("wolf") or key.contains("energiz") or key.get_file().begins_with("m1"): similar.append(key)
	check(archive != null and archive.entries.size() > 50, "the scripts archive is mounted (%d chunks)" % (archive.entries.size() if archive != null else 0))
	check(similar.is_empty(), "no chunk of a similar name (Wolf, Energize, m1...) exists: %s" % str(similar))

func _mother_tick() -> void:
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "../tools/campaign_battles_check.gd", "--",
		"--game=el2", "--chapter=Red/2", "--only=Mother Tick", "--set=engine_ms=50"], output, true)
	var text := "\n".join(output)
	var line := ""
	for row: String in text.split("\n"):
		if row.begins_with("BATTLE ") and row.contains("Mother Tick"): line = row
	check(not line.is_empty(), "the campaign check plays the Mother Tick (exit %d)" % code)
	check(line.contains("entry=#3834:ok"), "the hero reaches her through the west tunnel, whose pre-use the chapter answers")
	check(line.contains(" notes=0 ") and line.contains(" errors=0 "), "her battle script runs without a note: %s" % line.get_slice(" scripts=", 1).substr(0, 160))
