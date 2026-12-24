## Modified for the EL1 Naval Worlds release, 18 November 2026.
class_name ELAdventureSave
extends RefCounted
## A campaign checkpoint includes the script graph, mutable world, and the
## in-flight command. Restoration creates a fresh session before it is committed.
const FORMAT := "etherlords-adventure"
## The one size limit of adventure saves, strategic slots and the second
## game's between-chapter autosave, for writing and reading alike. A larger
## document is refused before anything is written, so the previous file stays.
const MAX_BYTES := 32 * 1024 * 1024
const STATE_FIELDS := ["main_hero", "current_player", "day", "difficulty", "seed_value", "camera_zoom", "camera_rotation", "camera_locked", "exclusive", "outcome", "colorless_level", "_next_effect", "_next_object"]
var error := ""

func encode(director: ELAdventureDirector, camera: Dictionary = {}) -> Dictionary:
	error = ""
	var state := director.state
	var generated := ELFirstRandomMap.is_random_id(state.map.id)
	var generation: Dictionary = {}
	if generated:
		generation = _random_map_payload(state.map.get_meta("random_map", null))
		if generation.is_empty(): return {}
		if state.map.profile.id != "el1" or state.map.id != ELFirstRandomMap.id_for_config(generation.config):
			error = "The random-map recipe does not match its identity."
			return {}
	elif state.map.has_meta("random_map"):
		error = "The random map has an invalid identity."
		return {}
	# A shown battle with no local side is not saved half-way: it ends first.
	director.resolve_auto_fight()
	if director._shopping():
		error = "Close the shop or resource site before saving the campaign."
		return {}
	if not director.error.is_empty() or not state.error.is_empty():
		error = "The campaign cannot be saved after a scenario error."
		return {}
	var world := {}
	for key: String in STATE_FIELDS: world[key] = state.get(key)
	world.income_day = state.income_day
	if not state.astronomy.is_empty(): world.astronomy = state.astronomy.duplicate(true)
	if not state.research.is_empty(): world.research = state.research.duplicate(true)
	# The game's own computer players' strength (ELAIChoice).
	var levels := ELAIChoice.of(state)
	if not levels.is_empty(): world.ai = levels
	var objects: Array[Dictionary] = []
	for item: Dictionary in state.objects.values():
		var copy := item.duplicate(true)
		copy.erase("node")
		objects.append(copy)
	var players: Array[Dictionary] = []
	for id: int in state.players:
		var player: Dictionary = state.players[id].duplicate(true)
		player.id = id
		players.append(player)
	var script := {}
	if state.vm != null:
		var codec := ELLuaSave.new()
		script = codec.encode(state.vm)
		if script.is_empty():
			error = codec.error
			return {}
	var movement := director.movement.duplicate(true)
	if not movement.is_empty():
		var points: Array = []
		for point: Vector2i in movement.path: points.append([point.x, point.y])
		movement.path = points
	var encounter := {}
	if director.encounter != null:
		encounter = {"hero": director.encounter.hero_id, "opponent": director.encounter.opponent_id, "ethereal": director.encounter.ethereal_defender, "swapped": director.encounter.swapped, "battle": {"format": "etherlords-duel", "version": 1, "state": director.encounter.battle.snapshot()}}
		if director.encounter.assault_fort >= 0: encounter.fort = director.encounter.assault_fort
	var document := {"format": FORMAT, "version": 1, "under_version": UNDER_VERSION, "edition": state.map.profile.id, "map": state.map.id, "map_hash": _map_hash(state.map), "script_name": state.script_name, "encounter": encounter,
		"world": world, "scenario": state.scenario.duplicate(true), "objects": objects, "players": players, "explored": Marshalls.raw_to_base64(state.explored), "notebook": ELSecondNotebook.encode(state), "observations": state.observations.duplicate(true), "ambience": ELSecondAmbience.encode(state), "script": script, "artifact_templates": state.artifact_templates.duplicate(true),
		"commands": state.commands.duplicate(true), "director": {"movement": movement, "travel": director.travel.duplicate(), "strategy": director.strategy.duplicate(true), "free_queue": director.free_queue.duplicate(true), "guard_zones": director.interception.snapshot(), "dialogue": director.dialogue.duplicate(true), "boxes": director.boxes.duplicate(true), "action_wait": director.action_wait, "actions": director.actions.duplicate(true), "player_round": director.player_round, "woken": director._woken, "waiting": director._waiting, "wait_remaining": director.wait_remaining, "clock": director._clock, "commands_pending": director._commands_pending, "running": director.running_command()}, "camera": camera.duplicate(true)}
	# Store only the immutable recipe. Mutable map state is already above;
	# the terrain and authored objects regenerate before their hash is checked.
	if generated: document.random_map = generation
	return document

func write(path: String, director: ELAdventureDirector, camera: Dictionary = {}) -> bool:
	# The remake keeps fixed campaign/mission slots; the tutorial is not saved
	# into them, as the original tutorial cannot be saved.
	if director != null and director.state != null and director.state.tutorial: return _fail("The tutorial cannot be saved.")
	var document := encode(director, camera)
	if document.is_empty(): return false
	return write_document(path, document)

## Shared by adventure files and strategic slot envelopes.
func write_document(path: String, document: Dictionary) -> bool:
	error = ""
	# Full precision: script numbers (e.g. EL2 battle-script weights) must
	# survive the round trip exactly.
	var data := JSON.stringify(document, "", true, true).to_utf8_buffer()
	if data.size() > MAX_BYTES: return _fail("The save exceeds its size limit.")
	# A failed write keeps the previous save.
	if not ELSafeFile.write_bytes(path, data): return _fail("Could not write the save.")
	return true

func read(path: String, profiles: Dictionary) -> Dictionary:
	var document: Variant = read_document(path)
	if not error.is_empty(): return {}
	return decode(document, profiles)

func read_document(path: String) -> Variant:
	error = ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		_fail("No readable save was found.")
		return null
	return JSON.parse_string(file.get_as_text())

func decode(raw: Variant, profiles: Dictionary) -> Dictionary:
	error = ""
	if not raw is Dictionary or raw.get("format") != FORMAT or raw.get("version") != 1 or not profiles.has(raw.get("edition")):
		_fail("This is not a campaign save for an installed edition.")
		return {}
	if not raw.get("map") is String or not (String(raw.map).is_valid_identifier() or ELCustomMaps.valid_id(raw.map)) or not raw.get("script_name") is String or not raw.get("world") is Dictionary or not raw.get("objects") is Array or not raw.get("players") is Array or not raw.get("commands") is Array or not raw.get("director") is Dictionary or not raw.get("camera") is Dictionary:
		_fail("Campaign save data is incomplete.")
		return {}
	if raw.objects.size() > 100000 or not _plain(raw, 0):
		_fail("Campaign save data exceeds its limits.")
		return {}
	var generated := ELFirstRandomMap.is_random_id(String(raw.map))
	if generated != raw.has("random_map") or (generated and raw.edition != "el1"):
		_fail("The random-map save is missing its recipe or has an invalid identity.")
		return {}
	var map := ELAdventureMap.new()
	var custom := ELCustomMaps.is_custom(String(raw.map))
	if generated:
		var generation := _random_map_payload(raw.random_map)
		if generation.is_empty(): return {}
		if raw.map != ELFirstRandomMap.id_for_config(generation.config):
			_fail("The saved random-map recipe does not match its identity.")
			return {}
		var generator := ELFirstRandomMap.new()
		map = generator.generate_reused(profiles[raw.edition], generation.config)
		if map == null:
			_fail("Could not regenerate the saved random map: " + generator.error)
			return {}
		if map.id != raw.map:
			_fail("The saved random-map recipe does not match its identity.")
			return {}
	elif not map.load_map(profiles[raw.edition], raw.map):
		_fail("The custom map %s is missing: put it back in Maps/Custom or the maps folder." % String(raw.map).trim_prefix(ELCustomMaps.FOLDER) if custom else map.error)
		return {}
	if raw.get("map_hash") != _map_hash(map):
		_fail("The random map no longer reproduces its saved terrain and objects. Restore the same generator version and game data." if generated else ("The custom map has changed since this game was saved." if custom else "The original map has changed since this campaign was saved."))
		return {}
	var world: Dictionary = raw.world
	for key: String in STATE_FIELDS:
		if not world.has(key):
			_fail("Saved campaign world is incomplete.")
			return {}
	for key: String in ["main_hero", "current_player", "day", "difficulty", "seed_value", "colorless_level", "_next_effect", "_next_object"]:
		if not ELLuaSave._integer(world[key], -1 if key == "main_hero" else 0, 0xffffffff):
			_fail("Invalid campaign world value: " + key)
			return {}
	if world.difficulty > 4 or not world.camera_locked is bool or not world.exclusive is bool or world.outcome not in ["", "win", "lose"] or not _number(world.camera_zoom, 1, 1000) or not _number(world.camera_rotation, -INF, INF):
		_fail("Invalid campaign options.")
		return {}
	var next := ELAdventureSession.new()
	if not ELAstronomicalEvents.valid(world.get("astronomy", {}), map.profile.id, int(world.day)):
		_fail("Invalid saved astronomical event.")
		return {}
	if not next.start(map, int(world.difficulty), int(world.seed_value), raw.script_name): return _reject(next, next.error)
	next.astronomy = world.get("astronomy", {}).duplicate(true)
	if not ELFirstResearch.valid(world.get("research", {}), map.profile.id): return _reject(next, "Invalid saved research rules.")
	next.research = {} if world.get("research", {}).is_empty() else {"version": ELFirstResearch.VERSION, "enabled": bool(world.research.enabled)}
	if not next.astronomy.is_empty():
		for key: String in ["seed", "week", "announced"]: next.astronomy[key] = int(next.astronomy[key])
	if not ELLuaSave._integer(world.get("income_day", 0), 0, 0xffffffff): return _reject(next, "Invalid saved income day.")
	next.income_day = int(world.get("income_day", 0))
	# Saves from before games kept their own computer players' strength carry
	# none: the view gives them their difficulty's (ELAIChoice.adopt).
	if world.has("ai"):
		if not ELAIChoice.valid(world.ai): return _reject(next, "Invalid campaign options.")
		ELAIChoice.store(next, world.ai)
	# Saves from before the Notebook carry no entries.
	var notes: Variant = ELSecondNotebook.decode(raw.get("notebook", []))
	if notes == null: return _reject(next, "Invalid saved notebook.")
	next.notebook = notes
	# Saves from before created-artifact templates carry none.
	var templates: Variant = raw.get("artifact_templates", {})
	if not templates is Dictionary or templates.size() > 1024: return _reject(next, "Invalid saved artifact templates.")
	for template_name: Variant in templates:
		var definition := ELSecondArtifacts.custom_definition(map.profile, templates[template_name]) if templates[template_name] is Dictionary else {}
		if not template_name is String or String(template_name).length() > 64 or definition.is_empty(): return _reject(next, "Invalid saved artifact templates.")
		next.artifact_templates[template_name] = definition
	next.notebook_next = ELSecondNotebook.next_id(notes)
	var objects := {}
	for record: Variant in raw.objects:
		if not record is Dictionary or not ELLuaSave._integer(record.get("uid"), 0, 0x7fffffff) or objects.has(int(record.uid)) or not ELLuaSave._integer(record.get("source_index"), -1, map.objects.size() - 1): return _reject(next, "Invalid saved object identity.")
		for key: String in ["name", "group", "type", "shape"]:
			if not record.get(key) is String: return _reject(next, "Invalid saved object description.")
		for key: String in ["alive", "visible", "enabled"]:
			if not record.get(key) is bool: return _reject(next, "Invalid saved object flag.")
		# Hidden authored objects use signed 32-bit off-map sentinels.
		for key: String in ["x", "y"]:
			if not ELLuaSave._integer(record.get(key), -0x80000000, 0x7fffffff): return _reject(next, "Invalid saved object position.")
		for key: String in ["rotation", "owner", "level", "health", "base_ap", "ap", "experience"]:
			if not ELLuaSave._integer(record.get(key), -100000, 10000000): return _reject(next, "Invalid saved object statistic: %s / %s = %s" % [record.uid, key, record.get(key)])
		if not record.get("cards") is Array or not record.get("orders") is Array or not record.get("inventory") is Array or not record.get("spell_stock") is Dictionary: return _reject(next, "Invalid saved inventory.")
		if record.has("stock_separate") and not record.stock_separate is bool: return _reject(next, "Invalid saved inventory version.")
		if record.has("allowed_colors"):
			if not record.allowed_colors is Dictionary: return _reject(next, "Invalid saved spell colors.")
			for color: Variant in record.allowed_colors:
				if not color is String or not record.allowed_colors[color] is bool: return _reject(next, "Invalid saved spell colors.")
		# Authored enemies can have larger books than the player's 15/16 slots.
		if record.cards.size() > 128: return _reject(next, "Saved spellbook exceeds its limit.")
		for card: Variant in record.cards:
			if not card is String or card.length() != 4: return _reject(next, "Invalid saved spellbook entry.")
		for card: Variant in record.spell_stock:
			if not card is String or card.length() != 4 or not ELLuaSave._integer(record.spell_stock[card], 0, ELSpellInventory.MAX_COPIES): return _reject(next, "Invalid saved reserve spell.")
		var item: Dictionary = record.duplicate(true)
		item.uid = int(item.uid)
		for key: String in ["source_index", "x", "y", "rotation", "owner", "level", "health", "base_ap", "ap", "experience"]: item[key] = int(item[key])
		item.node = map.objects[item.source_index].node if item.source_index >= 0 else {}
		# Checkpoints from the old Russian localization keep the name in the hero record.
		if map.profile.id == "el2" and item.type == "hero" and item.get("title") == ELTextFixes.EL2_ALPHA_TITLE_TYPO:
			var variants: Dictionary = map.mobs.get(item.name, {})
			var mob: Dictionary = variants.get(next.difficulty, variants.get(0, {}))
			if mob.get("attrs", {}).get("ElkName") == ELTextFixes.EL2_ALPHA_TITLE_KEY:
				item.title = ELTextFixes.apply("el2", ELTextFixes.EL2_ALPHA_TITLE_KEY, item.title)
		for card: String in item.spell_stock: item.spell_stock[card] = int(item.spell_stock[card])
		if not item.get("stock_separate", false):
			# Older checkpoints counted the equipped book a second time in reserve.
			for card: String in item.cards: ELSpellInventory.remove(item, card)
		if map.profile is ELAllodsCampaignProfile and item.type == "hero": ELAllodsCampaignRules.free_runes(map.profile, item)
		for card: String in item.spell_stock:
			if not ELSpellInventory.is_spell(map.profile, card): return _reject(next, "Unknown saved reserve spell.")
		item.stock_separate = true
		if item.group in ["factories", "laboratories"] and map.profile.id == "el1":
			if not ELBuildings.restore(map.profile, item): return _reject(next, "Invalid saved shop building.")
		if ELResourceSites.TYPES.has(item.group):
			if not ELResourceSites.restore(map.profile, item): return _reject(next, "Invalid saved resource site.")
		if item.group == "forts":
			if not ELForts.restore(map.profile, item): return _reject(next, "Invalid saved fort.")
		if item.group == "additional_buildings" and map.profile.id == "el1":
			if not ELAdditionalBuildings.restore(map.profile, item): return _reject(next, "Invalid saved map building.")
		if item.group == "laboratories" and map.profile.id == "el2":
			item.type = "spell_shop"
			if not item.has("shop_stock"): item.shop_stock = ELSpellShop.authored_stock(map.profile, item.node)
			if not item.shop_stock is Array or item.shop_stock.size() > 100000: return _reject(next, "Invalid saved shop stock.")
			for card: Variant in item.shop_stock:
				if not card is String or not ELSpellInventory.is_spell(map.profile, card): return _reject(next, "Unknown saved shop spell.")
		if map.profile.id == "el1" and item.type == "monster" and not item.has("strategy_version") and next.object(item.uid).get("type") == "hero":
			# Early saves classified every neutral actor as a monster and left
			# these authored heroes with an empty book and generic stats.
			var authored := next.object(item.uid).duplicate(true)
			for field: String in ["type", "level", "health", "experience", "experience_penalty", "level_history", "skill_points", "skill_offers", "health_growth", "health_base", "cards", "skills", "rune_uses", "rune_stock", "title", "specialization"]: item[field] = authored[field]
		if map.profile.id == "el1" and item.type == "monster":
			if not item.has("monster_version"):
				if not ELFirstMonsters.initialize(map.profile, item, int(world.difficulty)): return _reject(next, "Missing neutral creature definition.")
			if not ELLuaSave._integer(item.monster_version, 1, 1) or not ELLuaSave._integer(item.get("monster_difficulty"), 0, 4) or ELFirstMonsters.definition(map.profile, item.name, int(item.monster_difficulty)).is_empty(): return _reject(next, "Invalid neutral creature definition.")
			item.monster_difficulty = int(item.monster_difficulty)
		if item.type in ["hero", "monster"] and not _restore_progression(map.profile, item): return _reject(next, "Invalid saved hero progression.")
		if item.has("specialization") and not ELSpecs.valid(map.profile, item.specialization): return _reject(next, "Invalid saved specialization.")
		if item.has("specializations"):
			if item.specializations is not Array or item.specializations.size() > 64: return _reject(next, "Invalid saved specializations.")
			for code: Variant in item.specializations:
				if not ELSpecs.valid(map.profile, code) or code == "NONE": return _reject(next, "Invalid saved specializations.")
		if item.has("ship") and not item.ship is bool: return _reject(next, "Invalid saved ship state.")
		if ELFirstNaval.enabled(map) and item.type in ["hero", "monster"]:
			if not item.get("ship") is bool: return _reject(next, "Missing saved ship state.")
			if item.alive and item.get("placed", true):
				var cell := Vector2i(item.x, item.y)
				if not Rect2i(0, 0, map.width, map.height).has_point(cell) or ELFirstNaval.terrain_cost(map, cell, false) < 0 or item.ship != ELFirstNaval.is_water(map, cell):
					return _reject(next, "The saved hero's ship state does not match its terrain.")
		elif map.profile.id == "el1" and item.get("ship", false):
			return _reject(next, "Ships are not enabled on this first-game map.")
		if map.profile.id == "el2" and item.type in ["hero", "monster"] and not ELAdventureClock.restore(item, int(world.day)): return _reject(next, "Invalid saved travel clock.")
		if map.profile.id == "el1" and item.type in ["hero", "monster"] and not ELRunes.restore(map.profile, item): return _reject(next, "Invalid saved rune inventory.")
		if map.profile.id == "el1" and item.type == "hero" and raw.get("under_version") != UNDER_VERSION: ELRunes.adopt_lost_cantrips(map.profile, item, _start_book(next, item))
		# A hero saved before every hero was given them gets its basic spells under its book once (#167).
		if map.profile.id == "el1" and item.type == "hero" and not item.has("basic_under"): ELRunes.give_basic_under(map.profile, item)
		if map.profile.id == "el1" and item.type in ["hero", "monster"] and not ELStrategy.restore(map.profile, item, map): return _reject(next, "Invalid saved strategic movement.")
		if map.profile.id == "el1" and item.type == "hero" and not ELAdditionalBuildings.restore_hero(item): return _reject(next, "Invalid saved building bonus.")
		if map.profile.id == "el1" and item.type == "hero" and not ELMapPickups.restore_hero(map.profile, item): return _reject(next, "Invalid saved hero items.")
		if map.profile.id == "el2" and item.type in ["hero", "monster"] and not ELSecondArtifacts.restore_hero(map.profile, item): return _reject(next, "Invalid saved hero artifacts.")
		if map.profile is ELAllodsCampaignProfile and item.type == "hero" and not ELAllodsCampaignRules.valid_hero(map.profile, item): return _reject(next, "Invalid saved spellbook entry.")
		objects[item.uid] = item
	for id: int in next.objects:
		# Creatures created at start (lair stock) are replaced by the saved ones.
		if not objects.has(id) and int(next.objects[id].get("source_index", -1)) >= 0: return _reject(next, "A placed map object is missing from the save.")
	if not ELForts.valid_links(objects, map): return _reject(next, "Invalid saved fort garrison.")
	if map.profile.id == "el2" and not ELSecondGates.valid_links(objects): return _reject(next, "Invalid saved warding stone holder.")
	if map.profile.id == "el1" and not ELAdditionalBuildings.valid_links(objects): return _reject(next, "Invalid saved lair creature.")
	for item: Dictionary in objects.values():
		var order: Dictionary = item.get("strategy_order", {})
		if not order.is_empty() and order.use >= 0 and not objects.has(order.use): return _reject(next, "Missing strategic order target.")
	if world.main_hero >= 0 and not objects.has(int(world.main_hero)): return _reject(next, "The saved hero is missing.")
	var players := {}
	for record: Variant in raw.players:
		if not record is Dictionary or not ELLuaSave._integer(record.get("id"), 0, 32) or not record.get("resources") is Dictionary or not record.get("relations") is Dictionary: return _reject(next, "Invalid player state.")
		if not ELResources.valid(map.profile.id, record.resources): return _reject(next, "Invalid saved resource balance.")
		if not ELPlayerProfile.valid_saved(record): return _reject(next, "Invalid saved player name or blazon.")
		var player: Dictionary = record.duplicate(true)
		for kind: String in player.resources: player.resources[kind] = int(player.resources[kind])
		player.relations = {}
		for key: Variant in record.relations:
			if not str(key).is_valid_int(): return _reject(next, "Invalid player relation.")
			player.relations[int(key)] = record.relations[key]
		players[int(player.id)] = player
	for item: Dictionary in objects.values():
		# Owner 0 is the neutral side: a neutral creature authored on a fort's
		# tile garrisons it at start (second game, chapters 24 and 32).
		if (item.get("building_version") == 1 or item.get("site_version") == 1 or item.get("fort_version") == 1 or item.get("addition_version") == 1) and item.owner > 0 and not players.has(item.owner): return _reject(next, "Missing owner of a saved building.")
	if not raw.get("explored") is String: return _reject(next, "Missing exploration state.")
	var explored := Marshalls.base64_to_raw(raw.explored)
	if explored.size() != map.width * map.height: return _reject(next, "Invalid exploration dimensions.")
	# EL2 script observations; saves from before them carry none.
	var watched: Variant = raw.get("observations", {})
	if not watched is Dictionary or watched.size() > 1000 or (map.profile.id != "el2" and not watched.is_empty()): return _reject(next, "Invalid saved observations.")
	var observations := {}
	for key: Variant in watched:
		var entry: Variant = watched[key]
		if not key is String or key.is_empty() or not entry is Array or entry.size() != 3: return _reject(next, "Invalid saved observations.")
		if not ELLuaSave._integer(entry[0], -0x80000000, 0x7fffffff) or not ELLuaSave._integer(entry[1], -0x80000000, 0x7fffffff) or not ELLuaSave._integer(entry[2], 0, 0x7fffffff): return _reject(next, "Invalid saved observations.")
		observations[key] = [int(entry[0]), int(entry[1]), int(entry[2])]
	if map.profile.id == "el2":
		for actor: Dictionary in objects.values():
			for plan: Variant in actor.orders:
				if plan is Dictionary and plan.get("kind") == "RemoteUseHero" and (not _valid_remote_order(plan, objects) or int(plan.arguments[0]) != actor.uid):
					return _reject(next, "Invalid saved remote encounter plan.")
	for command: Variant in raw.commands:
		if not command is Dictionary or not command.get("kind") is String or not command.get("arguments") is Array:
			return _reject(next, "Invalid queued campaign command.")
		if command.kind == "RemoteUseHero" and map.profile.id == "el2":
			if not _valid_remote_order(command, objects): return _reject(next, "Invalid saved remote encounter order.")
		elif not next._bindings().has("ExAddCommand" + command.kind):
			return _reject(next, "Invalid queued campaign command.")
	if next.vm != null:
		var codec := ELLuaSave.new()
		if not codec.decode(next.vm, raw.get("script")): return _reject(next, codec.error)
		if not next.vm.globals.get("__engine_variables") is ELLuaVM.Table: return _reject(next, "Missing engine quest variables.")
		next.variables = next.vm.globals["__engine_variables"]
		# Saves from before the persistence flag carry no persistent keys.
		if not next.vm.globals.get("__engine_persistent") is ELLuaVM.Table: next.vm.globals["__engine_persistent"] = next.vm.table()
		next.persistent = next.vm.globals["__engine_persistent"]
	next.objects = objects
	if map.profile.id == "el1": ELAdditionalBuildings.sync_heroes(next)
	next.players = players
	next.explored = explored
	next.observations = observations
	next.commands.assign(raw.commands)
	for key: String in STATE_FIELDS: next.set(key, world[key])
	# Older builds let the angle grow with every turn of the camera.
	next.camera_rotation = normal_degrees(float(world.camera_rotation))
	# Earlier builds saved the sole shipped remote order as a walking plan.
	if next.vm != null and next.script_name.replace("\\", "/").get_file().to_lower() == "e2mission54" and next.variables.values.get("ScriptSpecialState") == "WhiteLord54":
		var hero := next.object(next.main_hero)
		if not hero.is_empty() and not hero.visible:
			hero.hidden_by_script = true
			var plans: Array = hero.orders
			var target_id := int(next.vm.globals.get("ID_WHITELORD", -1))
			if plans.size() == 1 and plans[0] is Dictionary and plans[0].get("kind") == "MoveAndUseObject" and _valid_remote_order(plans[0], objects) and int(plans[0].arguments[0]) == hero.uid and int(plans[0].arguments[1]) == target_id:
				plans[0].kind = "RemoteUseHero"
	if map.profile.id == "el1":
		if not next.players.has(next.current_player): return _reject(next, "The saved human player is missing.")
		# Earlier checkpoints predate castles; campaign maps are recognised by their chapter row.
		if raw.get("scenario") == null: next.scenario.campaign = ELCampaign.find_scenario(map.profile, map.id).has("number")
		var problem := ELFirstScenario.restore(next, raw.get("scenario"))
		if not problem.is_empty(): return _reject(next, problem)
		problem = ELGlobalSpells.restore(next)
		if not problem.is_empty(): return _reject(next, problem)
		problem = ELFirstResearch.restore(next)
		if not problem.is_empty(): return _reject(next, problem)
		problem = ELFirstAI.restore(next)
		if not problem.is_empty(): return _reject(next, problem)
		problem = ELDiplomacy.restore(next)
		if not problem.is_empty(): return _reject(next, problem)
		problem = ELAdditionalBuildings.restore_scry(next)
		if not problem.is_empty(): return _reject(next, problem)
	elif not ELSecondCampaign.restore(next, raw.get("scenario")):
		return _reject(next, "Invalid saved campaign progress.")
	elif not ELSecondAmbience.restore(next, raw.get("ambience")):
		return _reject(next, "Invalid saved weather and music.")
	else:
		# Saves from before the barrier model carry no barrier state.
		for item: Dictionary in next.objects.values(): ELSecondGates.initialize(item)
		var problem := ELFog.restore_eyes(next)
		if not problem.is_empty(): return _reject(next, problem)
	next._mob_ids.clear()
	for item: Dictionary in objects.values():
		if item.alive and item.type in ["hero", "monster"]: next._mob_ids.append(int(item.uid))
	if map.profile.id == "el2":
		ELSecondBuildings.initialize_tunnel_guards(next, false)
		ELSecondBuildings.restore_tunnel_loot(next)
	var director := ELAdventureDirector.new()
	if not director.build(next): return _reject(next, director.error)
	var playback: Dictionary = raw.director
	if playback.has("guard_zones") and not director.interception.restore(playback.guard_zones, next, director.grid): return _reject(next, "Invalid saved guard areas.")
	director.strategy = ELStrategy.restore_turn(playback.get("strategy", {}), next)
	if director.strategy.has("error"): return _reject(next, director.strategy.error)
	if director.strategy.has("free"):
		director.free_queue = ELStrategy.restore_queue(playback.get("free_queue", []), next)
		# A computer player's move always has the night after it.
		if director.strategy.free == "ai" and director.free_queue.is_empty(): director.free_queue = [{"kind": "night"}]
	if not playback.get("movement") is Dictionary or not playback.get("dialogue") is Dictionary or not playback.get("waiting") is bool or not _number(playback.get("wait_remaining"), -1, 86400) or not _number(playback.get("clock"), 0, 1): return _reject(next, "Invalid campaign playback state.")
	var movement: Dictionary = playback.movement.duplicate(true)
	if not movement.is_empty():
		if not ELLuaSave._integer(movement.get("id"), 0, 0x7fffffff) or not objects.has(int(movement.id)) or not movement.get("path") is Array or movement.path.size() < 2 or movement.path.size() > map.width * map.height or not ELLuaSave._integer(movement.get("index"), 0, movement.path.size() - 2) or not _number(movement.get("progress"), 0, 1) or not movement.get("queued") is bool or not ELLuaSave._integer(movement.get("use"), -1, 0x7fffffff): return _reject(next, "Invalid active movement.")
		var points: Array[Vector2i] = []
		for point: Variant in movement.path:
			if not point is Array or point.size() != 2 or not ELLuaSave._integer(point[0], 0, map.width - 1) or not ELLuaSave._integer(point[1], 0, map.height - 1): return _reject(next, "Invalid movement point.")
			points.append(Vector2i(int(point[0]), int(point[1])))
		movement.path = points
		movement.id = int(movement.id)
		movement.index = int(movement.index)
		movement.use = int(movement.use)
		if ELFirstNaval.enabled(map):
			var sailing_actor: Dictionary = objects[movement.id]
			if sailing_actor.type not in ["hero", "monster"] or not sailing_actor.alive or Vector2i(sailing_actor.x, sailing_actor.y) != points[movement.index]:
				return _reject(next, "The saved voyage does not match its travelling hero.")
			for index in range(1, points.size()):
				if not ELFirstNaval.connected(director.grid, points[index - 1], points[index], false) or ELFirstNaval.terrain_cost(map, points[index], false) < 0:
					return _reject(next, "The saved voyage contains an invalid coastal transition.")
		# The object the move heads for (second game, for a new route).
		if movement.has("target"):
			if not ELLuaSave._integer(movement.target, -1, 0x7fffffff): return _reject(next, "Invalid active movement.")
			movement.target = int(movement.target)
		if movement.has("strategic"):
			if not movement.strategic is bool: return _reject(next, "Invalid movement mode.")
			if movement.strategic and (director.strategy.get("phase") != "movement" or director.strategy.index < 1 or director.strategy.actors[director.strategy.index - 1] != movement.id or movement.queued or movement.use != -1): return _reject(next, "Missing strategic movement phase.")
	if map.profile.id == "el1" and not movement.is_empty() and not movement.get("strategic", false):
		# Legacy EL1 saves animated orders immediately. Keep the committed tile,
		# and resume their remaining destination as a pending strategic order.
		var actor := next.object(movement.id)
		var goal: Vector2i = movement.path[-1]
		actor.strategy_order = {"destination": [goal.x, goal.y], "use": movement.use}
		actor.orders.clear()
		movement = {}
	director.movement = movement
	var travel: Variant = playback.get("travel", {})
	if not travel is Dictionary: return _reject(next, "Invalid saved travel.")
	if not travel.is_empty():
		if map.profile.id != "el2" or not movement.is_empty() or travel.get("kind") not in ["teleport", "dock"] or not travel.get("arrived") is bool: return _reject(next, "Invalid saved travel.")
		var duration := ELAdventureDirector.PORTAL_SECONDS if travel.kind == "teleport" else (ELAdventureDirector.DOCK_MESSAGE_SECONDS if travel.arrived else ELAdventureDirector.DOCK_FADE_SECONDS)
		if not _number(travel.get("remaining"), 0.0, duration): return _reject(next, "Invalid saved travel time.")
		if not ELLuaSave._integer(travel.get("x"), 0, map.width - 1) or not ELLuaSave._integer(travel.get("y"), 0, map.height - 1): return _reject(next, "Invalid saved travel destination.")
		for key: String in ["hero", "source"]:
			if not ELLuaSave._integer(travel.get(key), 0, 0x7fffffff) or not objects.has(int(travel[key])): return _reject(next, "Missing travel participant.")
		if objects[int(travel.hero)].type not in ["hero", "monster"] or objects[int(travel.source)].type != travel.kind: return _reject(next, "Invalid saved travel participant.")
		if not ELLuaSave._integer(travel.get("target"), -1, 0x7fffffff): return _reject(next, "Missing travel participant.")
		var target_id := int(travel.target)
		if travel.kind == "dock" and target_id != int(travel.source): return _reject(next, "Invalid saved dock.")
		if travel.kind == "teleport":
			if target_id == -1:
				var preferred := ELAdventureDirector.teleport_coordinates(objects[int(travel.source)])
				if not director.grid.contains(preferred) or not Rect2i(preferred, Vector2i.ONE).grow(1).has_point(Vector2i(int(travel.x), int(travel.y))): return _reject(next, "Invalid saved portal coordinates.")
			elif objects.get(target_id, {}).get("type") not in ["teleport", "teleportreceiver"]:
				return _reject(next, "Invalid saved portal.")
		director.travel = travel.duplicate()
	director.dialogue = playback.dialogue.duplicate(true)
	if not director.dialogue.is_empty() and (not director.dialogue.get("question") is bool or not director.dialogue.get("text_id") is String or not ELLuaSave._integer(director.dialogue.get("actor"), -1, 0x7fffffff) or not director.dialogue.get("direct", false) is bool or not director.dialogue.get("hook", true) is bool): return _reject(next, "Invalid saved conversation.")
	if not director.dialogue.is_empty(): director.dialogue.actor = int(director.dialogue.actor)
	# Older saves have no pending script boxes or action waits.
	for box: Variant in playback.get("boxes", []):
		var kept: Variant = _saved_box(box)
		if kept == null: return _reject(next, "Invalid saved message box.")
		director.boxes.append(kept)
	if not _number(playback.get("action_wait", 0.0), 0, 86400): return _reject(next, "Invalid saved script wait.")
	director.action_wait = float(playback.get("action_wait", 0.0))
	# The mission's action list (older saves have none).
	if not playback.get("actions", []) is Array: return _reject(next, "Invalid saved action list.")
	for action: Variant in playback.get("actions", []):
		if not action is Dictionary: return _reject(next, "Invalid saved action list.")
		match action.get("kind"):
			"wait":
				if not _number(action.get("ticks"), 0, 86400 * 15): return _reject(next, "Invalid saved action list.")
				director.actions.append({"kind": "wait", "ticks": float(action.ticks)})
			"action_effect", "action_effect_finished":
				if action.get("name") != ELAdventureDirector.LOOT_ACTION or action.kind == "action_effect" and not _number(action.get("hero"), -1, 0x7fffffff): return _reject(next, "Invalid saved action list.")
				var effect := {"kind": action.kind, "name": action.name}
				if action.kind == "action_effect": effect.hero = int(action.hero)
				director.actions.append(effect)
			"box":
				var kept: Variant = _saved_box(action.get("box"))
				if kept == null: return _reject(next, "Invalid saved action list.")
				director.actions.append({"kind": "box", "box": kept})
			_: return _reject(next, "Invalid saved action list.")
	if not ELLuaSave._integer(playback.get("player_round", 0), 0, 0x7fffffff) or not ELLuaSave._integer(playback.get("woken", -1), -1, 0x7fffffff): return _reject(next, "Invalid saved player round.")
	director.player_round = int(playback.get("player_round", 0))
	director._woken = int(playback.get("woken", -1))
	director._waiting = playback.waiting
	director.wait_remaining = float(playback.wait_remaining)
	director._clock = float(playback.clock)
	if not playback.get("commands_pending", false) is bool: return _reject(next, "Invalid saved command queue flag.")
	director._commands_pending = playback.get("commands_pending", false)
	# A direct script box is no command, so it may be open with an empty
	# queue; a wait, queued message or scripted move names the command it
	# runs (older saves do not: their queue's head is the one in flight).
	if not director.restore_running(playback.get("running")): return _reject(next, "The active command is missing.")
	var combat: Variant = raw.get("encounter", {})
	if not combat is Dictionary: return _reject(next, "Invalid saved encounter.")
	if not combat.is_empty():
		for key: String in ["hero", "opponent"]:
			if not ELLuaSave._integer(combat.get(key), 0, 0x7fffffff) or not objects.has(int(combat[key])) or not objects[int(combat[key])].alive: return _reject(next, "Missing encounter participant.")
		if combat.hero == combat.opponent or not combat.get("battle") is Dictionary: return _reject(next, "Invalid encounter participants.")
		var battle := ELAdventureEncounter.new_battle(map.profile)
		if not battle.restore(map.profile, combat.battle): return _reject(next, battle.error)
		if not battle.setup.get("adventure", false): return _reject(next, "This duel is not a campaign encounter.")
		for side in 2:
			var actor: Dictionary = objects[int(combat.hero if side == 0 else combat.opponent)]
			if map.profile.id == "el1" and actor.cards != battle.heroes[side].deck: return _reject(next, "Encounter spellbook differs from its owner.")
			if not combat.battle.state.heroes[side].has("skills"):
				battle.heroes[side].skills = actor.skills.duplicate()
				if not combat.battle.state.heroes[side].has("spell_uses"):
					ELSpellCharges.migrate(map.profile, battle.heroes[side], battle.setup, side)
			if map.profile.id == "el1" and not combat.battle.state.has("charge_version"):
				battle.heroes[side].spell_uses = actor.rune_uses.duplicate()
		director.encounter = ELAdventureEncounter.new()
		director.encounter.state = next
		director.encounter.hero_id = int(combat.hero)
		director.encounter.opponent_id = int(combat.opponent)
		var ethereal: Variant = combat.get("ethereal", -1)
		if not ELLuaSave._integer(ethereal, -1, 0x7fffffff) or (int(ethereal) >= 0 and int(ethereal) not in [int(combat.hero), int(combat.opponent)]): return _reject(next, "Invalid ethereal encounter.")
		director.encounter.ethereal_defender = int(ethereal)
		var swapped: Variant = combat.get("swapped", false)
		if not swapped is bool: return _reject(next, "Invalid encounter sides.")
		director.encounter.swapped = swapped
		var assault_fort: Variant = combat.get("fort", -1)
		if not ELLuaSave._integer(assault_fort, -1, 0x7fffffff): return _reject(next, "Invalid encounter fort.")
		if int(assault_fort) >= 0:
			var fort: Dictionary = objects.get(int(assault_fort), {})
			var attacker: Dictionary = objects[int(combat.opponent if swapped else combat.hero)]
			if map.profile.id != "el2" or int(ethereal) >= 0 or fort.get("type") != "fort" or not fort.alive or int(fort.garrison) != int(combat.hero if swapped else combat.opponent) or attacker.get("fortified", false):
				return _reject(next, "Invalid encounter fort.")
			director.encounter.assault_fort = int(assault_fort)
		director.encounter.battle = battle
		# Not saved: worked out from the participants as when the duel began
		# (the capture chapter's watch on Diamanda's health).
		director.encounter.watch_side = ELFirstScenario.duel_watch(next, int(combat.hero), int(combat.opponent))
	return {"state": next, "director": director, "camera": raw.camera.duplicate(true)}

const EXPERIENCE_LIMIT := 1000000000
## Saves with this mark keep every cantrip under a bought spell (ELRunes.under);
## older ones get back the cantrips their heroes lost (adopt_lost_cantrips).
const UNDER_VERSION := 1

## The book a saved first-game hero began the mission with: the map's own
## hero, or the mob or hero template a script or building made it from.
static func _start_book(next: ELAdventureSession, item: Dictionary) -> Array:
	var fresh := next.object(int(item.uid))
	if fresh.get("type") == "hero" and fresh.get("name") == item.get("name"): return fresh.get("cards", []).duplicate()
	var map := next.map
	if map.mobs.has(item.get("name")):
		var variants: Dictionary = map.mobs[item.name]
		var mob: Dictionary = variants.get(next.difficulty, variants.get(0, variants.values()[0]))
		var cards: Array = []
		for spell: Dictionary in ELXml.children(ELXml.child(mob, "deck"), "spell"): cards.append(str(spell.attrs.get("code", "")))
		return cards
	return ELCatalog.deck(map.profile, str(map.profile.table("HeroTemplates").get(str(item.get("name", "")), {}).get("StartDeck", "")))

func _restore_progression(profile: ELProfile, hero: Dictionary) -> bool:
	# Authored bosses can exceed the last threshold (EL2 chapter 13's dragon has 2,000,000).
	if not ELLuaSave._integer(hero.level, 1, ELHeroProgression.MAX_LEVEL) or not ELLuaSave._integer(hero.experience, 0, EXPERIENCE_LIMIT): return false
	if not hero.has("skills"): hero.skills = {}
	if not ELHeroSkills.valid_ranks(profile, hero.skills): return false
	for skill: Variant in hero.skills:
		hero.skills[skill] = int(hero.skills[skill])
	if not hero.has("level_history"):
		var total := int(hero.experience)
		ELHeroProgression.initialize(profile, hero)
		hero.experience = maxi(total, hero.experience)
		hero.level = ELHeroProgression.level_for(profile, hero.experience)
		hero.skill_points = maxi(0, hero.level - hero.level_history)
		hero.level_history = hero.level
		ELHeroProgression.recalculate_health(hero)
		ELHeroSkills.prepare(profile, hero)
		return ELHeroSkills.restore(profile, hero)
	for key: String in ["level_history", "skill_points", "health_base", "health_growth"]:
		var low := -100000 if key == "health_base" else 0
		var high := 100000 if key in ["health_base", "health_growth"] else ELHeroProgression.MAX_LEVEL
		if not ELLuaSave._integer(hero.get(key), low, high): return false
		hero[key] = int(hero[key])
	if hero.level_history < hero.level or hero.skill_points >= ELHeroProgression.MAX_LEVEL or not _number(hero.get("experience_penalty"), 0, EXPERIENCE_LIMIT): return false
	hero.experience_penalty = float(hero.experience_penalty)
	return ELHeroSkills.restore(profile, hero)

static func _valid_remote_order(order: Dictionary, objects: Dictionary) -> bool:
	var arguments: Variant = order.get("arguments")
	if not arguments is Array or arguments.size() != 2 or arguments[0] == arguments[1]: return false
	for id: Variant in arguments:
		if not ELLuaSave._integer(id, 0, 0x7fffffff) or objects.get(int(id), {}).get("type") not in ["hero", "monster"]: return false
	return not order.has("resume_round") or ELLuaSave._integer(order.resume_round, 0, 0xffffffff)

func _reject(state: ELAdventureSession, message: String) -> Dictionary:
	state.close()
	_fail(message)
	return {}

func _map_hash(map: ELAdventureMap) -> String:
	if ELFirstRandomMap.is_random_id(map.id): return ELFirstRandomMap.content_hash(map)
	# A custom map's saves check its scenario, map file and scripts.
	if ELCustomMaps.is_custom(map.id): return ELCustomMaps.content_hash(map.profile, map.id)
	return FileAccess.get_sha256(map.profile.file(ELSingleScenario.map_path(map.id) + ".map"))

## Random-map saves require a complete, canonical recipe. The public generator
## accepts partial setup options; a saved recipe must not acquire new defaults
## or silently discard an unknown field when reopened in another build.
func _random_map_payload(raw: Variant) -> Dictionary:
	if raw is not Dictionary or raw.size() != 2 or not raw.has("version") or not raw.has("config"):
		_fail("Invalid saved random-map recipe.")
		return {}
	if not ELLuaSave._integer(raw.version, 1, ELFirstRandomMap.VERSION):
		_fail("This save requires a different random-map generator version.")
		return {}
	if raw.config is not Dictionary or raw.config.size() > 32 or JSON.stringify(raw.config).length() > 8192:
		_fail("Invalid saved random-map configuration.")
		return {}
	var config := ELFirstRandomMap.normalize(raw.config)
	if config.is_empty() or config.size() != raw.config.size() or int(config.version) != int(raw.version):
		_fail("Invalid or incomplete saved random-map configuration.")
		return {}
	for key: String in config:
		var value: Variant = raw.config.get(key)
		# JSON reads every number as float; Dictionary equality distinguishes
		# that from the generator's canonical ints. Accept exact integer values
		# only, while keeping booleans and strings strictly typed.
		var matches: bool = ELLuaSave._integer(value, int(config[key]), int(config[key])) if config[key] is int else (typeof(value) == typeof(config[key]) and value == config[key])
		if not matches:
			_fail("Invalid or incomplete saved random-map configuration.")
			return {}
	return {"version": int(config.version), "config": config.duplicate(true)}

func _plain(value: Variant, depth: int) -> bool:
	if depth > 32: return false
	if value == null or value is bool: return true
	if value is String: return value.length() <= 1024 * 1024
	if value is int or value is float: return is_finite(float(value))
	if value is Array or value is Dictionary:
		if value.size() > 100000: return false
		for child: Variant in (value.values() if value is Dictionary else value):
			if not _plain(child, depth + 1): return false
		return true
	return false

## A camera angle in degrees within [0, 360).
static func normal_degrees(angle: float) -> float:
	return fposmod(angle, 360.0) if is_finite(angle) else 0.0

func _number(value: Variant, low: float, high: float) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and value >= low and value <= high

## A saved direct script box as the director keeps it; null when invalid.
func _saved_box(box: Variant) -> Variant:
	if not box is Dictionary or not box.get("text") is String or not box.get("question") is bool or not box.get("hook") is bool or not _number(box.get("speaker"), -1, 0x7fffffff): return null
	var kept := {"speaker": int(box.speaker), "text": box.text, "question": box.question, "hook": box.hook}
	# Box style (older saves have none: a TextDialog).
	if box.get("box") in ["text", "message", "loot"]: kept.box = box.box
	if box.get("created") is bool: kept.created = box.created
	if box.get("script_loot") is bool: kept.script_loot = box.script_loot
	# A box on the mission's action list.
	if box.get("action") is bool: kept.action = box.action
	if box.get("items") is Array:
		kept.items = []
		for row: Variant in box.items:
			if not row is Dictionary or not row.get("name") is String or not row.get("card") is String or not _number(row.get("icon_index", -1), -1, 0xffff): return null
			kept.items.append({"name": row.name, "card": row.card, "icon_index": int(row.get("icon_index", -1))})
	if box.get("speaker_box") is bool: kept.speaker_box = box.speaker_box
	if box.get("offset") is Array and box.offset.size() == 2 and box.offset.all(func(v: Variant) -> bool: return v is float or v is int): kept.offset = box.offset
	return kept

func _fail(message: String) -> bool:
	error = message
	return false
