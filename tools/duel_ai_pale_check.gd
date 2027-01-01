extends SceneTree
## Headless check that the Smarter AI brings creatures of the Pale into play.
## Summoning now and summoning next turn can look equally good to the
## lookahead, and passing won that tie, so the card waited in hand for ever.
## Each creature is tried on an empty field and against one enemy, with ether
## to spare and nothing better to do. Scourge, Reaper and Slayer are then asked
## whether they give up an ether channel at once where they need not.
##
##   godot --headless --path game --script ../tools/duel_ai_pale_check.gd [-- --el2=<folder>]

## Each of these stayed in hand in most positions before the tie was settled.
const CARDS := ["SMFX", "SMTG", "SMWB", "OUS1", "OUE1", "OUE2", "OUE3"]
const DECK := "STRT"

var failures: Array[String] = []
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok: return
	failures.append(what)
	printerr("FAILED: ", what)

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var folder := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--el2="): folder = argument.trim_prefix("--el2=")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = str(saved.get("el2", ""))
	var profile := ELProfile.new()
	if folder.is_empty() or not profile.mount("el2", folder):
		print("Etherlords II was not found; nothing checked.")
		quit()
		return
	ELCombatSearch.smart_engine_budget = 250000
	for card: String in CARDS:
		for foe: String in ["", "TIWR"]:
			var duel := _position(profile, card, foe)
			if duel == null: continue
			var said: PackedStringArray = []
			var played := false
			for step in 8:
				if duel.phase != ELDuel.Phase.ATTACK or duel.active_side() != 0: break
				var command: Dictionary = ELCombatSearch.think(duel, {})
				said.append(str(command.get("kind", "nothing")))
				if command.is_empty() or command.kind == "end_phase" or not ELCombatSearch.apply(duel, command): break
				if card not in duel.heroes[0].hand: played = true
			check(played, "%s is summoned %s (%s)" % [card, "on an empty field" if foe.is_empty() else "against " + foe, ", ".join(said)])
	for card: String in ["OUD1", "OUD2", "OUD3"]:
		var fresh := _said(_position(profile, card, ""))
		check("fiendish" not in fresh, "%s keeps the channel when it is summoned (%s)" % [card, ", ".join(fresh)])
		var fed := _said(_position(profile, "", "OUS2", card))
		check(not fed.is_empty() and fed[0] == "pale_devour", "%s devours from the plane first (%s)" % [card, ", ".join(fed)])
	print("Pale creatures: %d checks, %d failures." % [checks, failures.size()])
	quit(int(not failures.is_empty()))

## What the turn consists of: the abilities used, by name.
func _said(duel: ELDuel) -> PackedStringArray:
	var result: PackedStringArray = []
	for step in 8:
		if duel == null or duel.phase != ELDuel.Phase.ATTACK or duel.active_side() != 0: break
		var command: Dictionary = ELCombatSearch.think(duel, {})
		if command.is_empty() or command.kind == "end_phase" or not ELCombatSearch.apply(duel, command): break
		result.append(str(command.get("key", command.kind)))
	return result

func _position(profile: ELProfile, card: String, foe: String, pale := "") -> ELDuel:
	var units: Array = [] if foe.is_empty() else [ELPuzzleRecipes._unit(profile, foe, 9, 1, {})]
	if not pale.is_empty(): units.append(ELPuzzleRecipes._unit(profile, pale, 2, 0, {"plane": true}))
	var state := ELPuzzleRecipes._state(profile, units, [] if card.is_empty() else [card], 6 if pale.is_empty() else 3, 20)
	state.setup.erase("puzzle_fixed_hands")
	state.setup.erase("puzzle_fixed_channels")
	for side in 2:
		var hero: Dictionary = state.heroes[side]
		hero.channels = 6
		hero.deck = []
		hero.spell_uses = []
		for page in 8:
			hero.deck.append(DECK)
			hero.spell_uses.append(1)
	state.heroes[0].health = 20
	var duel := ELDuel.new()
	if not duel.restore(profile, {"format": "etherlords-duel", "version": 1, "state": JSON.parse_string(JSON.stringify(state))}):
		check(false, "%s: %s" % [card, duel.error])
		return null
	duel.smart_sides.assign([0])
	return duel
