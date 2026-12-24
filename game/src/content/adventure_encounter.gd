class_name ELAdventureEncounter
extends RefCounted
var state: ELAdventureSession
var hero_id := -1
var opponent_id := -1
## The duel; a second-game battle reads and writes the session's mission
## variables and difficulty through its scripts, also after a load.
var battle: ELDuel:
	set(value):
		battle = value
		if value != null and state != null: value.attach_session(state)
var error := ""
var resolved := false
var scripted_winner := -1
## Second game: a battle with no side of the local player (player 1) is never
## played; it resolves without a duel, possibly with no winner (then both
## sides die unless Hook_OnBattleFinishing vetoes).
var auto := false
var winner := -1
## Side whose duel health can end the chapter mid-battle, or -1.
var watch_side := -1
## Victory report for the local winner: experience shown and resources looted.
var report: Dictionary = {}
## The defender of an ethereal (Warrior of the Realm) battle, or -1.
var ethereal_defender := -1
## The EL2 fort use that started this battle, or -1 for an ordinary encounter.
var assault_fort := -1
## Map artifacts carried into battle that the duel cannot use yet (first game:
## unknown rows; second game: generated artifacts whose spell has no rule).
var unsupported_artifacts: Array[String] = []
## Second game: the battle was declined on the pre-battle panel.
var declined := false
## Second game: a played battle whose result is not a win of a player-one
## hero shows the LoseBattle screen afterwards.
var lose_screen := false
## First-game automatic arenas, indexed by the original terrain classification.
const FIRST_ARENAS := ["Black.002", "Green.002", "Blue.002", "Red.002", "Ether.001", "White.001", "Dungeon.001", "Fort.001"]
const SECOND_TERRAIN_ARENAS := ["Black", "Green", "Blue", "Red", "Ether"]

## Second game: the local hero defends, so it takes battle side 0 (the left
## panel and spell buttons are always the player's) while hooks, events, the
## arena and the first move keep the attacker first.
var swapped := false
## First game: the local player's own move led to this battle, so it may still
## be called off (set by the director).
var own_attack := false
## A duel between a computer hero and a neutral monster on the map.
var map_ai_duel := false
## Second game: a remote attack (a script's ExRemoteUseObjectCmd aimed at a
## hero, as the portal to the White Lord in chapter 54). The original's remote
## attack action marks the battle ethereal and passes no script arena, so it
## is fought on the Ether arena whatever the tiles, ships or forts, and
## Hook_OnGetArena is not asked.
var remote := false

## The attacking actor (the first of the queued battle pair).
func attacker() -> int:
	return opponent_id if swapped else hero_id

## The actor attacked.
func target() -> int:
	return hero_id if swapped else opponent_id

## The leader who fights in place of map hero `id`, as its battle side
## (title, level, health, shape), or {} when the hero fights itself.
func stand_in(id: int) -> Dictionary:
	var side := 0 if id == hero_id else 1
	return battle.setup.players[side] if battle != null and not ELAllodsCampaignRules.champion_of(battle, side).is_empty() else {}

## The battle side of the local player. Older saves of a defending battle
## kept the attacker on side 0.
func player_side() -> int:
	if state == null or state.map.profile.id != "el2": return 0
	return 1 if int(state.object(hero_id).get("owner", -1)) != 1 and int(state.object(opponent_id).get("owner", -1)) == 1 else 0

## Whether the battle view turns the authored battlefield around, so each
## hero stands where the original places it. Second game: the local defender
## took the left seat (`swapped`). First game, on the fort arena: the fort's
## hero (a garrison or a Fortification holder) stands in the gates, which are
## the authored first side's place. The original seats the fort's guard first
## when it stops a passing hero; the remake keeps the local player in the
## left seat, so the field turns when the fort's hero is the second (#413).
func arena_reversed() -> bool:
	if swapped: return true
	if state == null or state.map.profile.id != "el1" or battle == null or str(battle.setup.get("arena", "")) != FIRST_ARENAS[7] or bool(battle.setup.get("ship_battle", false)): return false
	return fort_holder(state, state.object(opponent_id)) and not fort_holder(state, state.object(hero_id))

## A first-game hero fighting from inside a fort.
static func fort_holder(session: ELAdventureSession, actor: Dictionary) -> bool:
	return not ELForts.garrison_of(session, actor).is_empty() or ELGlobalSpells.held_in_fort(actor)

## `defender` is the second actor of the queued battle pair; its tile picks the arena.
func prepare(session: ELAdventureSession, first: int, second: int, defender := -1) -> bool:
	state = session
	swapped = session.map.profile.id == "el2" and int(session.object(first).get("owner", -1)) != 1 and int(session.object(second).get("owner", -1)) == 1
	hero_id = second if swapped else first
	opponent_id = first if swapped else second
	if state.map.profile.id == "el2":
		if int(state.object(hero_id).get("owner", -1)) == 1 or int(state.object(opponent_id).get("owner", -1)) == 1: return _prepare_duel(state, defender)
		auto = true
		scripted_winner = second_result(state, hero_id, opponent_id)
		return true
	if state.vm != null:
		var outcome := state.vm.invoke("Hook_OnBattleResult", [float(hero_id), float(opponent_id)])
		if not state.vm.error.is_empty(): return _fail(state.vm.error)
		if not outcome.is_empty() and typeof(outcome[0]) in [TYPE_INT, TYPE_FLOAT] and int(outcome[0]) in [hero_id, opponent_id]:
			scripted_winner = int(outcome[0])
			return true
	return _prepare_duel(state, defender)

## Hook_OnBattleResult for a non-local pair: a participant's id wins; −2 (no
## chapter handler) or a script error falls back to the higher level (equal:
## none); any other value means no winner, and a battle with no winner kills
## both sides (see finish).
static func second_result(state: ELAdventureSession, first: int, second: int) -> int:
	var verdict := -2
	if state.vm != null and state.vm.has_function("Hook_OnBattleResult"):
		var outcome := state.vm.invoke("Hook_OnBattleResult", [float(first), float(second)])
		if not state.vm.error.is_empty(): state.vm.error = ""
		elif not outcome.is_empty() and typeof(outcome[0]) in [TYPE_INT, TYPE_FLOAT]: verdict = int(outcome[0])
		else: verdict = -1
	if verdict == first or verdict == second: return verdict
	if verdict != -2: return -1
	var a := int(state.object(first).get("level", 0))
	var b := int(state.object(second).get("level", 0))
	return first if a > b else (second if b > a else -1)

func prepare_map_ai_duel(session: ELAdventureSession, first: int, second: int, seed_value: int, forecast_at := Vector2i(-1, -1), forecast_hero := {}) -> bool:
	state = session
	hero_id = first
	opponent_id = second
	map_ai_duel = true
	return _prepare_duel(session, second, seed_value, forecast_at, forecast_hero)

func _prepare_duel(state: ELAdventureSession, defender: int, seed_value := -1, forecast_at := Vector2i(-1, -1), forecast_hero := {}) -> bool:
	var options := {"adventure": true, "arena": "Green.001", "players": []}
	ELAstronomicalEvents.battle_options(state, options)
	var profile := state.map.profile
	for id: int in [hero_id, opponent_id]:
		var actor := forecast_hero if int(forecast_hero.get("uid", -1)) == id else state.object(id)
		if actor.is_empty() or not actor.alive: return _fail("The encounter character is unavailable.")
		# A campaign lord fights in the look of its level step (ELHeroLooks).
		var shape := ELHeroLooks.worn(profile, actor)
		var row := combat_definition(state, actor, shape)
		if row.is_empty(): return _fail("The encounter appearance is missing: " + actor.name)
		var color := String(row.get("Color", ""))
		options.players.append({"faction": color, "shape": shape, "kind": actor.type, "title": actor.get("title", actor.name), "level": actor.level, "health": state.combat_health(actor), "cards": actor.cards.duplicate(), "skills": actor.get("skills", {}).duplicate()})
		options.players[-1].main_hero = id == state.main_hero
		# The battle shows the map hero's own template (figure, face): without
		# it every hero fought as its faction's default hero, and heroes drawn
		# as creatures on the map (Fire Elemental X, Walking Horror X) turned
		# into ordinary heroes.
		if actor.type == "hero" and actor.shape.is_empty() and profile.table("HeroTemplates").has(actor.name): options.players[-1].hero = actor.name
		# Dragon skin is remapped by difficulty for heroes; whether first-game
		# neutral monster rows take the same path is unknown, so they keep theirs.
		var spec := String(actor.get("specialization", "NONE"))
		if not (profile.id == "el1" and actor.type == "monster"): spec = ELSpecs.remap(spec, state.difficulty)
		options.players[-1].specialization = spec if ELSpecs.valid(profile, spec) else "NONE"
		if profile.id == "el1" and actor.type == "monster":
			options.players[-1].monster_name = actor.name
			options.players[-1].monster_difficulty = int(actor.get("monster_difficulty", state.difficulty))
		if profile.id == "el1":
			# Tier one and two forts lend the garrison a fully charged Defence rod for this battle.
			if int(ELForts.garrison_of(state, actor).get("fort_level", 0)) > 0: options.players[-1].artifacts = [{"name": "RodOfDefence"}]
			# Carried map artifacts start every battle fully charged.
			for item: Dictionary in actor.get("artifacts", []):
				var entry := {"name": str(item.name)}
				if ELDuel.artifact_entry(profile, entry).is_empty():
					if not unsupported_artifacts.has(entry.name): unsupported_artifacts.append(entry.name)
					continue
				if not options.players[-1].has("artifacts"): options.players[-1].artifacts = []
				options.players[-1].artifacts.append(entry)
			ELGlobalSpells.battle_choice(state, actor, options.players[-1])
			# Restore normalizes the book in place. Forecasts only read the map.
			if forecast_at.x >= 0: actor = actor.duplicate(true)
			if not ELRunes.restore(profile, actor): return _fail("Invalid encounter rune inventory.")
			options.players[-1].rune_uses = ELFirstResearch.battle_runes(state, actor, actor.rune_uses)
			# The slots whose first cast is free, for the battle's spellbook list.
			if ELFirstResearch.enabled(state): options.players[-1].free_casts = Array(ELFirstResearch.free_slots(state, actor, actor.cards))
			# The cantrips waiting under bought spells (ELRunes.under).
			if actor.has("rune_under"): options.players[-1].rune_under = ELRunes.under(actor)
		elif actor.type == "hero":
			# Second game: artifacts enter with their current charges (generated
			# ones with their definition); a fort garrison of level one or more
			# adds a full Defence rod after them, never written back.
			var carried: Array = []
			for item: Dictionary in actor.get("artifacts", []):
				var entry := ELSecondArtifacts.battle_entry(item)
				if ELDuel.artifact_entry(profile, entry).is_empty():
					if not unsupported_artifacts.has(entry.name): unsupported_artifacts.append(entry.name)
					continue
				carried.append(entry)
			if _second_garrison_rod(state, actor): carried.append({"name": "RodOfDefence"})
			if not carried.is_empty(): options.players[-1].artifacts = carried
		if profile is ELAllodsCampaignProfile: ELAllodsCampaignRules.dress(state, actor, opponent_id if id == hero_id else hero_id, row, options.players[-1])
	if profile.id == "el1":
		# Player battle spells (Lightning Wrath, Channel Warp, Gifts of the
		# Forest, Hypnotism) act in every battle of the caster's heroes, against
		# neutral monsters and heroes too: the original clears them only for a
		# side with no owner at all, and neutrals belong to the neutral player,
		# which never casts any (issue #399).
		for side in 2:
			var owner := int(state.object(hero_id if side == 0 else opponent_id).owner)
			if owner >= 1 and state.players.has(owner): options.players[side].global_effects = ELGlobalSpells.battle_effects(state, owner)
		options.arena = FIRST_ARENAS[4] if ethereal_defender >= 0 else first_arena(state, hero_id, opponent_id, defender if defender >= 0 else opponent_id)
		# A fight aboard a ship: the view shows the second game's ship arena
		# when it is installed (the first game has none).
		if ethereal_defender < 0 and (state.object(hero_id).get("ship", false) or state.object(opponent_id).get("ship", false)): options.ship_battle = true
		var levels := first_levels(state, hero_id, opponent_id, not map_ai_duel)
		for side in 2:
			# The battle tooltip names the hero's own level, not the one the
			# difficulty and a fort give it for this battle (player report #110).
			options.players[side].map_level = state.combat_level(state.object(hero_id if side == 0 else opponent_id))
			options.players[side].level = levels[side]
	else:
		# Second-game difficulty moves the battle level, as in the first game:
		# it sets the ether income column, the disturbance delay, the
		# specialisation chance and the scripts' player level. The hero keeps
		# its own level on the map and in the battle tooltip.
		var levels: Array[int] = [int(options.players[0].level), int(options.players[1].level)]
		# A tier-two garrison adds one before the final level clamp.
		for side in 2:
			if int(ELForts.garrison_of(state, state.object(hero_id if side == 0 else opponent_id)).get("fort_level", 0)) == ELForts.MAX_LEVEL: levels[side] += 1
		var local_side := 0 if int(state.object(hero_id).owner) == 1 else 1
		levels = ELSpecs.second_levels(levels, state.difficulty, local_side)
		for side in 2:
			options.players[side].map_level = int(options.players[side].level)
			options.players[side].level = levels[side]
			options.players[side].spec_level = levels[side]
		# Mob `Script=` chunks and battleground buildings (ELBattleScripts.select).
		var scripts := ELBattleScripts.select(state, [hero_id, opponent_id])
		if not scripts.is_empty(): options.scripts = scripts
	var scripted_arena := ""
	var remote_attack := remote and profile.id == "el2"
	if state.vm != null and not map_ai_duel and not remote_attack:
		var chosen := state.vm.invoke("Hook_OnGetArena", [float(attacker()), float(target())])
		if not state.vm.error.is_empty(): return _fail(state.vm.error)
		if not chosen.is_empty() and chosen[0] is String: scripted_arena = chosen[0]
	# Mission 3-3 registers its four city defenders with AddHeroArena
	# using the mountain scene. Only replace that explicit script choice,
	# never a Blue.002 rolled for ordinary terrain or requested by other maps.
	if scripted_arena == "Blue.002" and ELArchive.key(state.script_name) == "maps/e2mission33" and profile.table("CombatSceneDB").has("KinetsCity.001"):
		scripted_arena = "KinetsCity.001"
	if not scripted_arena.is_empty(): options.arena = scripted_arena
	elif profile.id == "el2":
		# The automatic selector draws its variant roll for every battle.
		var roll := randi()
		options.arena = "Ether.001" if remote_attack else second_arena(state, attacker(), target(), roll)
	if ELAllodsCampaignRules.applies(state):
		var foe := state.object(target())
		options.arena = ELAllodsArenas.on_map(profile, str(ELAllodsCampaignProfile.chapter_of(ELArchive.key(state.map.id).get_file()).get("id", "")), Vector2i(int(foe.get("x", -1)), int(foe.get("y", -1))), str(options.get("arena", "Green.001")))
	# Both original battle constructors take a fresh rand() value. Reloading
	# a map before combat creates a new battle, while an active battle restores its state.
	var battle_seed := (randi() & 0x7fff) if seed_value < 0 else seed_value
	var colours: Array[String] = [String(options.players[0].faction), String(options.players[1].faction)]
	if swapped: colours.reverse()
	options.first_side = first_side(state, attacker(), target(), colours, battle_seed, forecast_at) ^ (1 if swapped else 0)
	battle = new_battle(profile)
	if not battle.start(profile, battle_seed, options): return _fail(battle.error)
	watch_side = ELFirstScenario.duel_watch(state, hero_id, opponent_id)
	return true

## A battle by the rules its books need: island spells have their own.
static func new_battle(data: ELProfile) -> ELDuel:
	return ELAllodsDuel.new() if data is ELAllodsProfile else ELDuel.new()

static func combat_definition(state: ELAdventureSession, actor: Dictionary, shape: String) -> Dictionary:
	var profile := state.map.profile
	if profile.id == "el1" and actor.type == "monster":
		return ELFirstMonsters.definition(profile, actor.name, int(actor.get("monster_difficulty", state.difficulty)))
	return profile.table("HeroTemplates").get(actor.name, {}) if shape.is_empty() else profile.table("Shapes").get(shape, {})

static func _second_garrison_rod(state: ELAdventureSession, actor: Dictionary) -> bool:
	return int(ELForts.garrison_of(state, actor).get("fort_level", 0)) >= 1

static func terrain_arena(kind: int) -> int:
	if kind <= 3 or kind == 6: return 1
	if (kind >= 4 and kind <= 7) or kind == 18: return 2
	if kind >= 8 and kind <= 11: return 0
	if kind >= 12 and kind <= 15: return 3
	return 4

## The defender's tile corners choose a terrain arena: three matching corners
## win, otherwise the first corner with a terrain arena. A garrison in either
## side uses the fort arena; two late missions use the White Lord's arena.
static func first_arena(state: ELAdventureSession, first: int, second: int, defender: int) -> String:
	var map := state.map
	if map.id.contains("mission17") or map.id.contains("mission27"): return FIRST_ARENAS[5]
	# The dungeon arena comes before the fort arena (original selector order).
	if state.object(first).has("dungeon") or state.object(second).has("dungeon"): return FIRST_ARENAS[6]
	# A fortification spell also fights on the fort arena (no fort level bonus).
	if ELGlobalSpells.held_in_fort(state.object(first)) or ELGlobalSpells.held_in_fort(state.object(second)): return FIRST_ARENAS[7]
	var actor := state.object(defender)
	var at := Vector2i(int(actor.get("x", -1)), int(actor.get("y", -1)))
	if at == Vector2i(-1, -1):
		var other := state.object(first if defender == second else second)
		at = Vector2i(int(other.get("x", 0)), int(other.get("y", 0)))
	return FIRST_ARENAS[terrain_class(map, at)]

## In the second game, a tunnel or dungeon guard uses the Dungeon arena
## («Подземелья смерти»): the guard actions set the battle's arena to the
## Dungeon one (index 6; the next one down is the Ether arena).
## Ordinary battles use the second actor's tile unless that actor is unplaced.
static func second_arena(state: ELAdventureSession, first: int, second: int, roll: int) -> String:
	var a := state.object(first)
	var b := state.object(second)
	if a.has("tunnel_source") or b.has("tunnel_source"): return "Dungeon.001"
	if state.map.id.contains("mission17") or state.map.id.contains("mission27"): return "White.001"
	if not ELForts.garrison_of(state, a).is_empty() or not ELForts.garrison_of(state, b).is_empty(): return "Fort.001"
	if a.get("ship", false) or b.get("ship", false): return "Ship.001"
	var at := Vector2i(int(b.get("x", -1)), int(b.get("y", -1)))
	if at == Vector2i(-1, -1): at = Vector2i(int(a.get("x", -1)), int(a.get("y", -1)))
	if at == Vector2i(-1, -1): at = Vector2i.ZERO
	return second_terrain_arena(state.map, at, roll)

static func second_terrain_arena(map: ELAdventureMap, at: Vector2i, roll: int) -> String:
	var terrain := terrain_class(map, at)
	return "%s.%03d" % [SECOND_TERRAIN_ARENAS[terrain], 1 if terrain == 4 else 1 + (roll & 1)]

## The tile's terrain class (0 Black-arena, 1 Green, 2 Blue, 3 Red-arena land,
## 4 other): three equal raw corners win, otherwise the first corner with a
## class other than 4. EL2 masks the terrain flag only during classification.
static func terrain_class(map: ELAdventureMap, at: Vector2i) -> int:
	var c: Array[int] = [map.tile(at.x, at.y), map.tile(at.x + 1, at.y), map.tile(at.x + 1, at.y + 1), map.tile(at.x, at.y + 1)]
	var mask := 0xbf if map.profile.id == "el2" else -1
	if c[0] == c[1] and c[0] == c[2]: return terrain_arena(c[0] & mask)
	if c[1] == c[2] and c[1] == c[3]: return terrain_arena(c[1] & mask)
	if c[2] == c[3] and c[2] == c[0]: return terrain_arena(c[2] & mask)
	if c[3] == c[0] and c[3] == c[1]: return terrain_arena(c[3] & mask)
	for kind: int in c:
		var family := terrain_arena(kind & mask)
		if family != 4: return family
	return 4

## The original colour enum (EL1, EL2): Red 0, Green 1,
## Blue 2, Black 3; the second game adds White 4. Unknown −1.
static func colour_index(edition: String, colour: String) -> int:
	var index := ["Red", "Green", "Blue", "Black", "White"].find(colour)
	return -1 if index == 4 and edition != "el2" else index

## Home-terrain first turn (EL1, EL2 tail): the battle tile
## is the second actor's, else the first actor's when the second is unplaced,
## else (0,0), which counts as unknown. A placed side whose colour index equals
## the tile's terrain class matches; exactly one match moves first, otherwise a
## coin flip from the battle seed. Attacker/defender roles are not consulted.
## As coded, colour 0 (Red) meets class 0 (Black-arena land) and colour 3
## (Black) class 3 (Red-arena land): an original quirk kept on purpose.
static func first_side(state: ELAdventureSession, first: int, second: int, colours: Array[String], battle_seed: int, forecast_at := Vector2i(-1, -1)) -> int:
	var actors := [state.object(first), state.object(second)]
	var placed: Array[bool] = []
	for actor: Dictionary in actors: placed.append(Vector2i(int(actor.get("x", -1)), int(actor.get("y", -1))) != Vector2i(-1, -1))
	var tile := Vector2i.ZERO
	if placed[1]: tile = Vector2i(int(actors[1].x), int(actors[1].y))
	elif placed[0]: tile = Vector2i(int(actors[0].x), int(actors[0].y))
	if forecast_at.x >= 0: tile = forecast_at
	var terrain := terrain_class(state.map, tile) if tile != Vector2i.ZERO else -1
	var favoured := terrain_first_side(state.map.profile.id, terrain, colours, placed)
	return coin_flip(battle_seed) if favoured < 0 else favoured

## The battle side moving first when this encounter's battle (its `setup`) is
## dealt again from `battle_seed`, decided as `_prepare_duel` decides it: the
## home-terrain rule, else the new seed's coin flip. Try again uses it so a
## coin-flip battle does not keep the abandoned attempt's first player.
func first_side_for(setup: Dictionary, battle_seed: int) -> int:
	var players: Variant = setup.get("players", [])
	if state == null or players is not Array or players.size() != 2 or state.object(hero_id).is_empty() or state.object(opponent_id).is_empty():
		return int(setup.get("first_side", 0))
	var colours: Array[String] = [String(players[0].get("faction", "")), String(players[1].get("faction", ""))]
	if swapped: colours.reverse()
	return first_side(state, attacker(), target(), colours, battle_seed) ^ (1 if swapped else 0)

static func terrain_first_side(edition: String, terrain: int, colours: Array[String], placed: Array[bool]) -> int:
	if terrain < 0: return -1
	var a := placed[0] and colour_index(edition, colours[0]) == terrain
	var b := placed[1] and colour_index(edition, colours[1]) == terrain
	return -1 if a == b else int(b)

## The original uses the battle seed's parity when terrain cannot decide.
static func coin_flip(battle_seed: int) -> int:
	return battle_seed & 1

## Campaign difficulty adjusts temporary battle levels: the local side gains two
## (Easy) or one (Normal); the opponent loses one on Easy and gains one or two on
## Expert/Master. A garrison in a tier-two fort gains one. Results stay 1-20.
## The levels come back in side order. The local side is the one the local
## player owns, whichever side it fights on; with neither (a guest's battle
## prepared by the host), the first side, where the battle seats the human.
static func first_levels(state: ELAdventureSession, first: int, second: int, adjust_difficulty := true) -> Array[int]:
	var ids: Array[int] = [first, second]
	var levels: Array[int] = [state.combat_level(state.object(first)), state.combat_level(state.object(second))]
	var local := 1 if int(state.object(second).get("owner", -1)) == state.current_player and int(state.object(first).get("owner", -1)) != state.current_player else 0
	var change: Array = [[2, -1], [1, 0], [0, 0], [0, 1], [0, 2]][clampi(state.difficulty, 0, 4)]
	for side in 2:
		if adjust_difficulty: levels[side] += int(change[0 if side == local else 1])
		if int(ELForts.garrison_of(state, state.object(ids[side])).get("fort_level", 0)) == ELForts.MAX_LEVEL: levels[side] += 1
		levels[side] = clampi(levels[side], 1, 20)
	return levels

func finish() -> bool:
	if not resolved and not state.outcome.is_empty():
		# A chapter outcome reached mid-duel replaces the battle's resolution.
		resolved = true
		return true
	if resolved or (not auto and scripted_winner < 0 and (battle == null or battle.phase != ELDuel.Phase.FINISHED)): return _fail("The encounter has not ended.")
	if ELAllodsCampaignRules.applies(state): ELAllodsCampaignRules.release_champion(state, battle)
	# Second game, a battle with no local side and no winner: the original
	# still runs Hook_OnBattleFinishing with winner -1 and,
	# unless it vetoes, kills both sides; nobody gains experience.
	var winner_id := scripted_winner
	if scripted_winner < 0 and battle != null and battle.winner >= 0: winner_id = hero_id if battle.winner == 0 else opponent_id
	var defeated: Array[int] = [hero_id, opponent_id]
	if winner_id >= 0: defeated.erase(winner_id)
	# Nobody dies in an ethereal battle and nobody gains experience.
	var kill_loser := ethereal_defender < 0
	if state.map.profile.id == "el2" and battle != null:
		# An opposing specialisation that worked may be learned by a winning main hero.
		var main_side := 0 if hero_id == state.main_hero else (1 if opponent_id == state.main_hero else -1)
		if main_side >= 0:
			for entry: Dictionary in battle.history:
				if entry.get("kind") == "spec" and int(entry.side) == 1 - main_side:
					state.set_variable("IsNewSpecialization", 1.0)
					state.set_variable("NewSpecializationType", str(entry.spec))
	if state.vm != null and not map_ai_duel:
		var finishing := state.vm.invoke("Hook_OnBattleFinishing", [float(attacker()), float(target()), float(winner_id)])
		if not state.vm.error.is_empty(): return _fail(state.vm.error)
		# The EL2 original reads a numeric zero as a veto, as in chapter 54's retry.
		if state.map.profile.id == "el2": kill_loser = finishing.is_empty() or ELAdventureSession._truthy_flag(finishing[0])
		else: kill_loser = finishing.is_empty() or finishing[0] != null
	if state.map.profile.id == "el2" and scripted_winner < 0 and battle != null and kill_loser:
		# Second game: an accepted battle writes the used charges back;
		# a cancelled finish (nil hook result, e.g. the main hero's loss) keeps them.
		for side in 2:
			var actor := state.object(hero_id if side == 0 else opponent_id)
			if actor.get("type") != "hero" or not ELAllodsCampaignRules.champion_of(battle, side).is_empty(): continue
			var entries: Array = battle.heroes[side].get("artifacts", [])
			ELSecondArtifacts.write_back(actor, entries, entries.size() - (1 if _second_garrison_rod(state, actor) else 0))
	if state.map.profile.id == "el1" and scripted_winner < 0:
		write_back_runes()
	# After the runes are written back: Retaliation takes runes from the book
	# the battle left, and the attacker rewards read the finished duel.
	if ethereal_defender >= 0: ELGlobalSpells.ethereal_result(state, ethereal_defender, winner_id, opponent_id if ethereal_defender == hero_id else hero_id, ELGlobalSpells.battle_report(battle) if scripted_winner < 0 else {})
	if kill_loser:
		if winner_id >= 0:
			var reward := ELHeroProgression.battle_reward(state.map.profile, int(state.object(defeated[0]).get("level", 1)))
			if state.variables != null and not map_ai_duel:
				var additional: Variant = state.variables.values.get("AdditionalExperience")
				if typeof(additional) in [TYPE_INT, TYPE_FLOAT]: reward += int(additional)
				state.variables.values.erase("AdditionalExperience")
			var loser := state.object(defeated[0])
			var victor := state.object(winner_id)
			var before := {"health": int(victor.get("health", 0)), "level": int(victor.get("level", 1))}
			# First-game neutral heroes never gain experience.
			var granted := 0 if state.map.profile.id == "el1" and int(victor.get("owner", 0)) <= 0 else state.add_experience(winner_id, maxi(0, reward))
			var research_won := ELFirstResearch.award_win(state, victor, loser)
			if state.map.profile.id == "el2":
				# Second game: a player-owned winner takes the loser's
				# template trophies; the local winner's battle is journaled with
				# the awarded experience and, after a creature, the trophies, and
				# the after-battle box reports both.
				var trophies := ELSecondLoot.take(state, victor, loser)
				if int(victor.get("owner", -1)) == state.current_player and state.players.has(state.current_player):
					var monster: bool = loser.get("type") == "monster"
					ELSecondNotebook.add_battle(state, victor, loser, before, maxi(0, granted), trophies if monster else [])
					report = {"hero": winner_id, "opponent": defeated[0], "experience": maxi(0, granted), "resources": trophies if monster else [], "monster": monster, "artifacts": []}
			# The last step's White Lord battles show no after-battle box: the
			# experience is granted, and the next battle (or the result) follows.
			if state.map.profile.id == "el1" and victor.get("type") == "hero" and state.players.has(int(victor.get("owner", -1))) and not ELFirstScenario.white_lord_battle(state, hero_id, opponent_id):
				report = {"hero": winner_id, "opponent": defeated[0], "experience": maxi(0, granted), "resources": [], "monster": loser.get("type") == "monster", "artifacts": ELFirstAI.take_artifacts(victor, loser), "research": research_won}
				if loser.get("type") == "monster": report.resources = loot(state, victor, loser)
		# The kill runs Hook_OnHeroKill before the figure leaves the map.
		for id: int in defeated:
			if not state.kill_hero(id): return _fail(state.error)
	# Keep encounter life separate from the map's authored starting health.
	# Scenario hooks decide whether a defeated hero dies or returns for a retry.
	if state.map.profile.id == "el2" and not auto and battle != null:
		# A refused finish leaves the battle without a winner, which the
		# player sees as a loss even when the main hero won the duel.
		var counted := winner_id >= 0 and kill_loser
		lose_screen = not (counted and int(state.object(winner_id).get("owner", -1)) == 1)
	resolved = true
	winner = winner_id
	state.event.emit({"kind": "battle_finished", "hero": attacker(), "opponent": target(), "winner": winner_id})
	return true

## Spells cast during a duel use their map charges even if both sides retreat.
## A spell whose last rune is spent stays in the book with none.
func write_back_runes() -> void:
	for side in 2:
		var actor := state.object(hero_id if side == 0 else opponent_id)
		if actor.type != "hero": continue
		actor.rune_uses = ELFirstResearch.runes_after(state, actor, actor.get("rune_uses", []), battle.heroes[side].spell_uses)

## Whether this prepared battle may be declined: in the second game every
## local battle (PreCombatCancel); in the first game, a remake addition, a
## local hero's battle with a neutral creature, and with another player's hero
## when the local player attacked.
func declinable() -> bool:
	if resolved or auto or battle == null: return false
	if state.map.profile.id == "el2": return true
	if state.map.profile.id != "el1": return false
	if own_attack: return true
	var first := state.object(hero_id)
	var second := state.object(opponent_id)
	for pair: Array in [[first, second], [second, first]]:
		if pair[0].get("type") == "hero" and int(pair[0].get("owner", -1)) == state.current_player and pair[1].get("type") == "monster" and int(pair[1].get("owner", 0)) <= 0: return true
	return false

## Second game: PreCombatCancel declines a prepared local battle.
## Both sides are marked as ended without a duel; Hook_OnBattleFinishing runs
## with the local side's opponent as the winner and its result is ignored.
## Nobody dies, no experience is given and no charges are written back. The
## shipped default hook returns the main hero to its last legal position.
## First game (remake addition): the hero leaves its opponent alone and stays
## where it stands; nothing is written and no script hook runs.
func decline() -> bool:
	if not declinable(): return _fail("This battle cannot be declined.")
	var local := hero_id if int(state.object(hero_id).get("owner", -1)) == 1 else opponent_id
	var other := opponent_id if local == hero_id else hero_id
	if state.map.profile.id == "el2" and state.vm != null:
		state.vm.invoke("Hook_OnBattleFinishing", [float(attacker()), float(target()), float(other)])
		if not state.vm.error.is_empty(): return _fail(state.vm.error)
	resolved = true
	declined = true
	winner = -1
	state.event.emit({"kind": "battle_finished", "hero": attacker(), "opponent": target(), "winner": -1, "declined": true})
	return true

## A neutral creature's loot goes to the winning hero's player.
static func loot(state: ELAdventureSession, hero: Dictionary, monster: Dictionary) -> Array:
	var row := ELFirstMonsters.definition(state.map.profile, str(monster.get("name", "")), int(monster.get("monster_difficulty", state.difficulty)))
	# A creature without a template (scripted or synthetic) carries no loot.
	if row.is_empty(): return []
	var draws := ELFirstMonsters.scale_loot(ELFirstMonsters.roll_loot(row, func() -> int: return ELAdditionalBuildings._random(state)), hero)
	var reward := ELResources.empty(state.map.profile.id)
	for entry: Array in draws: reward[entry[0]] += int(entry[1])
	if not draws.is_empty(): state.change_resources(int(hero.owner), reward)
	state.event.emit({"kind": "monster_loot", "hero": hero.uid, "monster": monster.uid, "resources": draws})
	return draws

func _fail(message: String) -> bool:
	error = message
	return false
