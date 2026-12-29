extends SceneTree
## Expedition rules 18: spell potency reaches Hunger, the gases and the toxins.
##
##   godot --headless --path game --script ../tools/expedition_v18_check.gd -- --el2=<folder> \
##       [--parts=cards,hunger,gases,toxins,saves,journeys,texts] [--hero=0..3]
##
## Everything else on the road is held to rules 17, choice by choice.

const POTENCY := 2
var source: ELProfile
var checks := 0
var failures := 0

func _arg(name: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return ""

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", label)

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	source = ELProfile.new()
	if not source.mount("el2", _arg("el2")):
		printerr("Etherlords II was not found: --el2=<folder>")
		quit(1)
		return
	var parts := _arg("parts")
	for part: String in (parts if not parts.is_empty() else "cards,hunger,gases,toxins,saves,journeys,texts").split(","): call("_" + part)
	print("EXPEDITION VERSION 18: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

## A duel with nothing but what is put into it. `venom`: rules 18.
func _duel(venom := true, potency := POTENCY) -> ELDuel:
	var duel := ELDuel.new()
	var books: Array = ELExpeditionRun.starters(source).slice(0, 2).map(func(row: Dictionary) -> Dictionary:
		return {"faction": str(row.faction), "deck": ELCatalog.STARTERS[str(row.faction)], "level": 8, "health": 60})
	var side := {"potency": potency}
	if venom: side.venom = true
	check(duel.start(source, 7, {"players": books, "first_side": 0, "boons": [side, {}]}), "  a duel begins: " + duel.error)
	for hero: Dictionary in duel.heroes:
		hero.mana = 60
		hero.spec = "NONE"
	return duel

func _put(duel: ELDuel, side: int, card: String) -> int:
	var id := duel.next_id
	duel._summon(side, card)
	return id

func _cast(duel: ELDuel, card: String, target := -1) -> void:
	duel.heroes[0].hand.append(card)
	duel.heroes[0].hand_slots.append(-1)
	check(duel.cast(duel.heroes[0].hand.size() - 1, target), "  %s is cast: %s" % [card, duel.error])

func _cards() -> void:
	var reached: Array = []
	for card: String in source.table("CombatSpells"):
		var before := ELBattleBoons.can_raise(source, card)
		var after := ELBattleBoons.can_raise(source, card, true)
		check(after or not before, "Nothing loses its potency: " + card)
		if after != before: reached.append(card)
	reached.sort()
	var wanted: Array = ELBattleBoons.GASES + ["HUNG", "RVHG", "CRHG"]
	wanted.sort()
	check(reached == wanted, "Potency reaches exactly these cards more: " + str(reached))

func _hunger() -> void:
	for venom: bool in [false, true]:
		var more := POTENCY if venom else 0
		for card: String in ["HUNG", "CRHG", "RVHG"]:
			var duel := _duel(venom)
			var foe := _put(duel, 1, "FMFI")
			var own := _put(duel, 0, "FMFI")
			var harmless := _put(duel, 1, "WLIF")
			var power := int(duel.creatures[foe].power)
			duel.creatures[harmless].power = 0
			for id: int in [foe, own]: duel.creatures[id].toughness = 40
			_cast(duel, card, foe if card == "HUNG" else -1)
			check(int(duel.creatures[foe].damage) == power + more, "%s hurts by the power and %d more: %d" % [card, more, duel.creatures[foe].damage])
			check(int(duel.creatures[own].damage) == (power if card == "RVHG" else 0) + (more if card == "RVHG" else 0), "  its own side only where the card says so")
			check(int(duel.creatures[harmless].damage) == 0, "  and never a creature without power")

func _gases() -> void:
	for row: Array in [["DRGS", 1, 0], ["DPGS", 2, 0], ["FRGS", 0, 2]]:
		for venom: bool in [false, true]:
			var duel := _duel(venom)
			var more := POTENCY if venom else 0
			var here := _put(duel, 1, "FMFI")
			var was := duel.creature_stats(duel.creatures[here])
			var less := Vector2i(int(row[1]) + (more if row[1] > 0 else 0), int(row[2]) + (more if row[2] > 0 else 0))
			_cast(duel, row[0])
			check(was - duel.creature_stats(duel.creatures[here]) == less, "%s takes %s" % [row[0], less])
			var later := _put(duel, 0, "FMFI")
			check(duel.creature_stats(duel.creatures[later]) == duel.creature_stats(duel.creatures[here]), "  from later arrivals as well")
			_cast(duel, row[0])
			check(was.x - duel.creature_stats(duel.creatures[here]).x == mini(was.x, 2 * less.x) or was.x - duel.creature_stats(duel.creatures[here]).x == 2 * less.x, "  twice over for two")
			for e: Dictionary in duel.heroes[0].enchantments.duplicate(): duel._remove_enchantment(0, int(e.id), false)
			check(duel.creature_stats(duel.creatures[here]) == was, "  and gives it back once dispelled")

## What a hero or a creature has lost by the time both turns are over.
func _toxins() -> void:
	for row: Array in [["WETX", 1], ["STTX", 3], ["ENVM", 2], ["SFGS", 2]]:
		for venom: bool in [false, true]:
			var duel := _duel(venom)
			var strength := int(row[1]) + (POTENCY if venom else 0)
			_cast(duel, row[0], 1 if row[0] == "ENVM" else -1)
			var seen := duel.history.size()
			var life: Array = [int(duel.heroes[0].health), int(duel.heroes[1].health)]
			for phase in 4: duel.end_phase()
			var told: Array = duel.history.slice(seen).filter(func(event: Dictionary) -> bool: return event.get("kind") == "trigger" and event.get("card") == row[0])
			check(not told.is_empty() and told.all(func(event: Dictionary) -> bool: return int(event.amount) == strength), "%s takes %d a turn: %s" % [row[0], strength, told.map(func(event: Dictionary) -> int: return int(event.amount))])
			check(life[1] - int(duel.heroes[1].health) >= strength, "  from the opposing hero")

func _saves() -> void:
	var duel := _duel()
	_put(duel, 1, "FMFI")
	for card: String in ["DRGS", "WETX", "FRGS"]: _cast(duel, card)
	var told: Variant = JSON.parse_string(JSON.stringify({"format": "etherlords-duel", "version": 1, "state": duel.snapshot()}))
	var back := ELDuel.new()
	check(back.restore(source, told), "A saved duel opens: " + back.error)
	check(back.heroes == duel.heroes and back.creatures == duel.creatures, "A duel under stronger gases is saved and reopened")
	for bad: Variant in [0, -3, 1000, "9"]:
		var broken: Dictionary = told.duplicate(true)
		broken.state.heroes[0].enchantments[0].might = bad
		check(not ELDuel.new().restore(source, broken), "  but not with a strength of %s" % str(bad))
	var misplaced: Dictionary = told.duplicate(true)
	misplaced.state.heroes[0].enchantments[0].card = "STWO"
	check(not ELDuel.new().restore(source, misplaced), "  nor on another enchantment")
	var plain := _duel(false)
	_cast(plain, "WETX")
	check(not JSON.stringify(plain.snapshot()).contains("might") and not JSON.stringify(plain.snapshot()).contains("venom"), "Rules 17 keep their duels as they were")

func _easy(run: ELExpeditionRun, random: RandomNumberGenerator) -> String:
	var open := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
	return "" if open.is_empty() else str(open[random.randi_range(0, open.size() - 1)].id)

## The same choices on both rules lead to the same places, offers and foes.
func _journeys() -> void:
	var heroes := ELExpeditionRun.starters(source)
	for hero: Dictionary in heroes if _arg("hero").is_empty() else [heroes[int(_arg("hero"))]]:
		for seed_value in 3:
			var random := RandomNumberGenerator.new()
			random.seed = seed_value
			var old := ELExpeditionRun.new()
			var new := ELExpeditionRun.new()
			var level: String = ELExpeditionTrials.LEVELS[seed_value * 3]
			check(old.create(source, hero.id, seed_value * 61, 17, level) and new.create(source, hero.id, seed_value * 61, 18, level), "  both begin")
			var steps := 0
			for step in 260:
				if old.finished(): break
				steps += 1
				var a := old.snapshot()
				var b := new.snapshot()
				for state: Dictionary in [a, b]:
					state.erase("version")
					state.erase("begun")
				if a != b or old.choices().map(func(o: Dictionary) -> String: return str(o.id)) != new.choices().map(func(o: Dictionary) -> String: return str(o.id)):
					check(false, "Rules 17 and 18 part at step %d (%s, %s)" % [step, hero.id, old.phase])
					break
				if old.phase == "map":
					var open := old.available()
					var id: String = open[random.randi_range(0, open.size() - 1)]
					old.choose_node(id)
					new.choose_node(id)
				elif old.phase == "battle":
					var first := old.build_battle()
					var second := new.build_battle()
					check(second.setup.boons.all(func(side: Dictionary) -> bool: return side.get("venom", false)) and not first.setup.boons.any(func(side: Dictionary) -> bool: return side.has("venom")), "  only the new duel lets potency reach further")
					for duel: ELDuel in [first, second]:
						duel.phase = ELDuel.Phase.FINISHED
						duel.winner = 0
						duel.heroes[1].health = 0
					old.resolve_battle(first)
					new.resolve_battle(second)
				else:
					var id := _easy(old, random)
					if id.is_empty(): break
					old.choose(id)
					new.choose(id)
			check(steps > 30, "Rules 17 and 18 walked the same road for %d steps" % steps)
			var again := ELExpeditionRun.new()
			check(again.restore_snapshot(source, JSON.parse_string(JSON.stringify(new.snapshot()))) and again._version == 18, "  and it can be reopened")

func _texts() -> void:
	var duel := _duel()
	var mild := _duel(false)
	for card: String in ELBattleBoons.GASES + ["HUNG", "RVHG", "CRHG"]:
		var told := ELBattleBoons.told(source, card, ELBattleBoons.potency(duel, 0), ELBattleBoons.venom(duel, 0))
		check(told.count("*") == 2 and ELBattleBoons.told(source, card, ELBattleBoons.potency(mild, 0), ELBattleBoons.venom(mild, 0)) == source.card_description(card), "The card tells of it: " + card)
	_numbers()
	check(ELExpeditionContent.relic(source, "harmony_fork", true, true, true).description != ELExpeditionContent.relic(source, "harmony_fork", true, true).description, "So does the relic")

## The number a spell's text prints first is the one potency raises, in this
## installation's language and in both languages of the wiki; only that number
## is written anew.
func _numbers() -> void:
	var catalogs := {}
	for language: String in ["en", "ru"]:
		var pages: Array = JSON.parse_string(FileAccess.get_file_as_string("res://../wiki/catalog/%s.json" % language)).pages
		for page: Dictionary in pages: catalogs[language + ":" + str(page.get("card", ""))] = str(page.get("search", ""))
	var number := RegEx.create_from_string("\\d+")
	var gases := {"DRGS": 1, "DPGS": 2, "FRGS": 2, "SFGS": 2, "WETX": 1, "STTX": 3, "ENVM": 2}
	var seen := 0
	for card: String in source.table("CombatSpells"):
		if not ELBattleBoons.can_raise(source, card, true): continue
		# Artifact spells and a creature's mark are never cast from the hand.
		if card.begins_with("RD") or card == "ELKS": continue
		seen += 1
		var printed := ELCatalog.rule(source, card)
		var text := source.card_description(card)
		var told := ELBattleBoons.told(source, card, 2, true)
		check(told.count("*") == 2, "%s has one number between asterisks: %s" % [card, told])
		if printed.effect in ELBattleBoons.HUNGERS:
			check(told.ends_with(" *+2*") and told.begins_with(text.trim_suffix(".")), "  a Hunger tells what it adds")
			continue
		var base: int = gases.get(card, maxi(int(printed.get("amount", 0)), maxi(absi(int(printed.get("power", 0))), absi(int(printed.get("toughness", 0))))))
		check(told == text.substr(0, told.find("*")) + "*%d*" % (base + 2) + text.substr(told.find("*") + str(base).length()), "  it is %d, raised by 2" % base)
		for language: String in ["en", "ru"]:
			var found := number.search(catalogs.get(language + ":" + card, ""))
			check(found != null and int(found.get_string()) == base, "  the %s text prints it first" % language)
	check(seen > 25, "%d spells were read" % seen)
	# In play an enchantment keeps the strength it was cast with.
	var duel := _duel()
	for card: String in ["STRG", "WEAK", "TWEN", "SFGS"]:
		var rule := ELBattleBoons.rule(duel, 0, card)
		var worn := {"card": card, "power": int(rule.get("power", 0)), "toughness": int(rule.get("toughness", 0))}
		if rule.has("might"): worn.might = rule.might
		check(ELBattleBoons.grown(duel, worn) == ELBattleBoons.potency(duel, 0), "%s in play is told as it was cast" % card)
