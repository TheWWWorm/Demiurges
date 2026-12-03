extends SceneTree
## Headless check of player report #399 (first game): the castle battle spells
## (Lightning Wrath, Channel Warp, Gifts of the Forest, Hypnotism) act in the
## caster's battles against neutral monsters too, as in the original, not only
## against another player's hero. The neutral side never gets any.
##
##   godot --headless --path game --script ../tools/issue_399_check.gd
##
## Needs Etherlords (user://profiles.json); skipped without it. Nothing is saved.

const MAP := "mmission01"
const SPELLS := ["LGWR", "RLWP", "FRGF", "HSTL"]

var failures := 0
var profile: ELProfile
var state: ELAdventureSession

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el1"):
		print("SKIP: no first-game files configured (user://profiles.json)")
		quit(0)
		return
	profile = ELProfile.new()
	if not profile.mount("el1", str(paths.el1)):
		print("SKIP: the first game's files could not be mounted")
		quit(0)
		return
	var map := ELAdventureMap.new()
	check(map.load_map(profile, MAP), "the test map %s loads" % MAP)
	state = ELAdventureSession.new()
	check(state.start(map, 1, 212, "", 1, false), "the test map starts")
	var me := state.current_player
	var rival := -1
	for player: int in state.players:
		if player >= 1 and player != me and not ELFirstScenario.castle_object(state, player).is_empty():
			rival = player
			break
	var hero := _hero(me)
	var enemy := _hero(rival) if rival >= 1 else {}
	var monster := {}
	for id: int in state.objects:
		var item: Dictionary = state.objects[id]
		if item.get("type") == "monster" and item.get("alive", false) and int(item.get("owner", 0)) <= 0 and not item.has("dungeon"):
			monster = item
			break
	check(not hero.is_empty() and not enemy.is_empty() and not monster.is_empty(), "a hero, a rival hero and a neutral monster are on the map")
	if hero.is_empty() or enemy.is_empty() or monster.is_empty(): return _finish()
	var record := ELGlobalSpells.data(state, me)
	record.active = []
	for code: String in SPELLS:
		# Cast as if its production had just finished.
		var cost := int(ELGlobalSpells.row(profile, code).get("CostMana", 0))
		record.production = {"code": code, "cost": cost, "spent": cost, "state": 2}
		check(ELGlobalSpells.cast(state, me, []), "%s is cast (%s)" % [code, state.error])
	check(ELGlobalSpells.battle_effects(state, me) == Array(SPELLS, TYPE_STRING, "", null), "all four battle spells are active for the caster")
	_battle(int(hero.uid), int(enemy.uid), 0, "against another player's hero")
	_battle(int(hero.uid), int(monster.uid), 0, "against a neutral monster the hero attacks")
	_battle(int(monster.uid), int(hero.uid), 1, "when a neutral monster is the first participant")
	_finish()

## Starts the battle and checks the caster's side `side` got every spell and
## the other side none: the Tree Snake, the 3 lightning damage and Hostile
## Environment.
func _battle(first: int, second: int, side: int, what: String) -> void:
	var encounter := ELAdventureEncounter.new()
	var ok := encounter.prepare(state, first, second)
	check(ok and encounter.battle != null, "the battle %s starts (%s)" % [what, encounter.error])
	if not ok or encounter.battle == null: return
	var duel: ELDuel = encounter.battle
	var players: Array = duel.setup.get("players", [])
	check(players[side].get("global_effects", []) == SPELLS, "%s: the caster's side carries the battle spells" % what)
	check(players[1 - side].get("global_effects", []).is_empty(), "%s: the other side carries none" % what)
	var snakes := [0, 0]
	for id: Variant in duel.creatures:
		if duel.creatures[id].card == "TRSN": snakes[int(duel.creatures[id].owner)] += 1
	check(snakes[side] == 1 and snakes[1 - side] == 0, "%s: Gifts of the Forest gives the caster a Tree Snake (%s)" % [what, snakes])
	var health := [int(players[0].health), int(players[1].health)]
	check(int(duel.heroes[1 - side].health) == health[1 - side] - 3 and int(duel.heroes[side].health) == health[side],
		"%s: Lightning Wrath takes 3 health from the other hero only (%d of %d)" % [what, int(duel.heroes[1 - side].health), health[1 - side]])
	check(duel._enchantment_count(side, "HOAM") > 0 and duel._enchantment_count(1 - side, "HOAM") == 0, "%s: Hypnotism enchants the caster's side" % what)

func _hero(player: int) -> Dictionary:
	var rows: Dictionary = profile.table("HeroTemplates")
	var colour := str(state.players[player].color)
	var template := ""
	for key: String in rows:
		if str(rows[key].get("Quest", "")) != "Yes" and int(rows[key].get("Level", 1)) == 1 and str(rows[key].get("Color", "")) == colour:
			template = key
			break
	if template.is_empty(): return {}
	var spot := ELGlobalSpells.near_castle(state, player)
	return state.object(ELAdditionalBuildings.spawn_hero(state, template, player, spot.x, spot.y))

func _finish() -> void:
	print("ISSUE 399: %d failure(s)" % failures)
	if state != null: state.close()
	quit(1 if failures > 0 else 0)
