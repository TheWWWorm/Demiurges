## Modified for the EL1 Naval Worlds release, 18 November 2026.
class_name ELAdventureSession
extends RefCounted
## Mutable scenario state and explicit script-to-engine calls. The presentation
## consumes queued commands; unsupported bindings produce a visible error.
signal event(data: Dictionary)
var map: ELAdventureMap
var vm: ELLuaVM
var objects: Dictionary = {}
var players: Dictionary = {}
var commands: Array[Dictionary] = []
var messages: Array[Dictionary] = []
var error := ""
var main_hero := -1
var current_player := 1
var day := 1
var income_day := 0
var difficulty := 0
## The computer players' strength chosen for this game (ELAIChoice): the duel
## opponent (ELSettings.DUEL_AI_LEVELS) and the first game's map players
## (WORLD_AI_LEVELS); -1 until the view sets them. Saved, carried to the next
## chapter.
var duel_ai := -1
var world_ai := -1
## Saved optional EL1 weekly event; an empty dictionary means disabled.
var astronomy := {}
## The optional research ruleset (ELFirstResearch); empty when off.
var research := {}
var fight_neutral_monsters := false
## Effective solo rules set by the director after loading the game's options.
var balance_map_guards := false
var script_name := ""
var seed_value := 212
## The solo view enables fresh skill rolls in both games, independently of the
## map/script RNG. Strategic sessions and checkpoint decoding stay deterministic.
var random_skill_offers := false
var camera_zoom := 40.0
var camera_rotation := 0.0
var camera_locked := false
## The view's pitch in degrees and the cell it centres (ExCameraGetPitch /
## ExCameraGetScroll), kept current by the view.
var camera_pitch := 0.0
var camera_scroll := Vector2.ZERO
## ExSetRepeatControlFlag: kept for the script, no effect in the remake.
var repeat_control := false
## Mission music fades (in, out), read and written by scripts; second game:
## initialised from settings.ini MusicThemeFadeIn/Out.
var theme_fade := Vector2(1.0, 1.0)
## Second game: the background theme, terrain effects and looping sounds the
## script post-step started (ELSecondAmbience). Saved.
var ambience: Dictionary = ELSecondAmbience.blank()
var exclusive := false
var outcome := ""
## First-game castles, campaign mode and chapter flags (ELFirstScenario).
var scenario: Dictionary = {}
var colorless_level := 0
## Second game: artifacts ExCreateArtifact made this mission (CustomN name ->
## definition). A template outlives its copies, so a script may remove the
## new artifact and hand it out again later.
var artifact_templates: Dictionary = {}
var explored := PackedByteArray()
## Guard zones, set by the director (second-game ExCheckIntercepts).
var interception: ELInterception
## The director's map grid, for placements made outside a move. Assigning it
## also rebuilds fog visibility (ELFog), including after a load.
var grid: ELAdventureGrid:
	set(value):
		grid = value
		if value != null and ELFog.applies(self):
			if not value.actor_moved.is_connected(_fog_moved): value.actor_moved.connect(_fog_moved)
			ELFog.refresh(self)
## ELFog's rebuilt visible masks and revision; never saved.
var fog: Dictionary = {}
## EL2 script observations by id: [x, y, radius]; every player sees each disc
## until it is finished (ExStartObservation / ExFinishObservation). Saved.
var observations: Dictionary = {}
var variables: ELLuaVM.Table
## Keys of `variables` set with the persistence flag; they carry to the next
## chapter of the campaign.
var persistent: ELLuaVM.Table
var _next_effect := 1
var _next_object := 1
var _mob_ids: Array[int] = []
var _loot_message: Array[Dictionary] = []
## Second-game Notebook entries (ELSecondNotebook) and the next entry id.
var notebook: Array = []
var notebook_next := 0
## Map cell the view's camera looks at (notebook entry points); (-1, -1) headless.
var view_point := Vector2(-1, -1)
## Second game: the adventure tutorial (Single game -> Tutorial -> Adventure;
## mission). It is never saved.
var tutorial := false
## Second game: highlighted interface elements (ExBlinkElement name -> true).
var blinks: Dictionary = {}
## Second game: the scenario script replaces the library Hook_OnPostStep (its
## weather and music segments, ELSecondAmbience), as the tutorial does.
var scenario_post_step := false
## Whether a modal window (message box, inventory, shop, notebook, Esc menu) is
## open, for ExIsDesktopModalChild; the director and the view install it.
var desktop_modal: Callable
## ExBlinkElement names (dispatcher): 0-5 InventoryScreen frames,
## 6 the bag button, 7-8 the level and life digits, 9 the experience bar.
const BLINK_ELEMENTS := ["E_INV_HERO_INFO", "E_INV_SPEC", "E_INV_SKILLS", "E_INV_ARTIFACTS", "E_INV_DECK", "E_INV_BAG",
	"E_ADV_INVENTORY_BTN", "E_ADV_LEVEL", "E_ADV_LIFE", "E_ADV_EXPERIENCE"]

func combat_health(actor: Dictionary) -> int:
	var hp := int(actor.get("health", 0))
	return maxi(1, roundi(hp * (1.0 - _guard_relief(actor)))) if hp > 0 else hp

func combat_level(actor: Dictionary) -> int:
	var level := int(actor.get("level", 1))
	if level <= 1 or not balance_map_guards or actor.get("type") != "monster": return level
	if not map.income_approaches.has(Vector2i(actor.x, actor.y)): return level
	return 1 + roundi((level - 1) * (1.0 - _guard_relief(actor)))

func field_guard_radius(actor: Dictionary) -> int:
	# The flood of radius one covers the creature's own tile. It can still
	# block a one-tile passage or be attacked directly by a passing hero.
	if difficulty == 0 and _ordinary_field_guard(actor) and map.income_approaches.has(Vector2i(actor.x, actor.y)) and _castle_distance(actor) <= 24: return 1
	return 2

func _ordinary_field_guard(actor: Dictionary) -> bool:
	return balance_map_guards and actor.has("monster_version") and actor.get("type") == "monster" and int(actor.get("owner", 0)) <= 0 and int(actor.get("dungeon", -1)) < 0 and not map.mobs.has(actor.name) and actor.get("battle_script", "").is_empty()

func _castle_distance(actor: Dictionary) -> int:
	var distance := 48
	for castle: Vector2i in map.castle_tiles:
		distance = mini(distance, maxi(absi(int(actor.x) - castle.x), absi(int(actor.y) - castle.y)))
	return distance

func _guard_relief(actor: Dictionary) -> float:
	if not _ordinary_field_guard(actor): return 0.0
	# Ordinary field guards near a starting castle face fresh books. Taper
	# the reduction into the interior and as the selected difficulty rises.
	var inland := clampf(float(_castle_distance(actor) - 16) / 32.0, 0.0, 1.0)
	var income_guard := map.income_approaches.has(Vector2i(actor.x, actor.y))
	var relief := lerpf(0.70, 0.35, inland) if income_guard else lerpf(0.20, 0.10, inland)
	relief *= 1.0 - 0.2 * difficulty
	return relief

func _init() -> void:
	event.connect(_fog_event)

func _fog_event(data: Dictionary) -> void:
	ELFog.on_event(self, data)

func _fog_moved(actor: Dictionary) -> void:
	ELFog.moved(self, actor)

func start(source: ELAdventureMap, level := 0, seed_number := 212, scenario_script := "", human := 1, campaign := false, solo := false) -> bool:
	close()
	map = source
	# The first game has five difficulties, the second three (its maps author
	# DifLvl 0-2; a higher value would fall back to the easiest variant).
	difficulty = clampi(level, 0, 4 if map.profile.id == "el1" else 2)
	duel_ai = -1
	world_ai = -1
	astronomy = {}
	research = {}
	seed_value = seed_number
	random_skill_offers = solo
	script_name = scenario_script if not scenario_script.is_empty() else ELSingleScenario.map_path(map.id)
	error = ""
	day = 0 if map.profile.id == "el2" else 1
	income_day = 0
	fight_neutral_monsters = false
	balance_map_guards = false
	current_player = 1
	main_hero = -1
	outcome = ""
	colorless_level = 0
	artifact_templates = {}
	explored.resize(map.width * map.height)
	explored.fill(0)
	fog = {}
	observations = {}
	_next_object = int(ELXml.child(map.document, "support").get("attrs", {}).get("last_permanent_id", 0))
	for player: Dictionary in map.players:
		var resources := ELResources.read_node(map.profile.id, ELXml.child(player, "start_resources"))
		var relations := {}
		for relation: Dictionary in ELXml.children(ELXml.child(player, "diplomacy"), "opponent"):
			relations[int(relation.attrs.get("id", 0))] = int(relation.attrs.get("relations", 0))
		players[int(player.attrs.id)] = {"color": ELXml.value(player, "color"), "resources": resources, "relations": relations}
	scenario = {}
	# The campaign entry chooses which authored player the human controls.
	if map.profile.id == "el1" and players.has(human): current_player = human
	for index in map.objects.size():
		var placed: Dictionary = map.objects[index]
		# XML writes runtime permanent IDs plus one; scripts use the runtime value.
		var id := int(placed.permanent_id) - 1 if placed.permanent_id > 0 else index + 1000000
		var object: Dictionary = placed.duplicate()
		object.merge({"uid": id, "source_index": index, "alive": true, "visible": ELXml.child(placed.node, "hidden").is_empty(), "enabled": true,
			"type": "object", "shape": "", "level": 1, "health": 10, "base_ap": 0, "ap": 0, "experience": 0, "cards": [], "spell_stock": {}, "stock_separate": true, "skills": {}, "inventory": [], "orders": []}, true)
		if placed.group in ["heroes", "np_heroes"]:
			object.ship = (map.profile.id == "el2" or ELFirstNaval.enabled(map)) and _water_cell(object.x, object.y)
			object.type = "hero" if ELXml.child(placed.node, "monster").is_empty() else "monster"
			if map.mobs.has(placed.name):
				var variants: Dictionary = map.mobs[placed.name]
				var mob: Dictionary = variants.get(difficulty, variants.get(0, variants.values()[0]))
				object.shape = mob.attrs.get("shape", "")
				object.type = "hero" if mob.attrs.get("IsHero", "0") == "1" else "monster"
				object.level = int(mob.attrs.get("Lvl", 1))
				object.health = int(mob.attrs.get("Hp", 10))
				object.base_ap = int(mob.attrs.get("AP", 0))
				object.ap = object.base_ap
				object.title = _hero_title(str(mob.attrs.get("ElkName", "")), placed.name)
				object.specialization = mob.attrs.get("Spec", "NONE")
				object.battle_script = mob.attrs.get("Script", "")
				var runes: Array[int] = []
				for spell: Dictionary in ELXml.children(ELXml.child(mob, "deck"), "spell"):
					var card: String = spell.attrs.get("code", "")
					object.cards.append(card)
					runes.append(int(spell.attrs.get("components", 0)))
				if map.profile.id == "el1": ELRunes.initialize(map.profile, object, runes)
				for skill: Dictionary in ELXml.children(ELXml.child(mob, "skills"), "skill"):
					object.skills[str(skill.attrs.get("type", ""))] = int(skill.attrs.get("level", 0))
				ELHeroProgression.initialize(map.profile, object)
			elif object.type == "monster" and map.profile.id == "el1":
				if not ELFirstMonsters.initialize(map.profile, object, difficulty): return _fail("Missing neutral creature: " + placed.name)
			elif object.type == "hero":
				var template: Dictionary = map.profile.table("HeroTemplates").get(placed.name, {})
				object.level = int(template.get("Level", 1))
				var growth := int(template.get("HealthIncrease", 3))
				object.health = int(template.get("BaseHealth", 7)) + object.level * growth
				object.title = _hero_title(str(template.get("ELKName", "")), placed.name)
				object.specialization = template.get("Specialization", "NONE")
				# Random maps place generic templates, which carry no name or
				# speciality; give them a lord's name and a speciality of their
				# colour, as a recruited hero gets, fixed by the map and hero.
				if map.profile.id == "el1" and map.id.begins_with(ELFirstRandomMap.PREFIX) and str(template.get("ELKName", "")).strip_edges().is_empty():
					_name_generic_hero(object, template)
				object.cards = ELCatalog.deck(map.profile, str(template.get("StartDeck", "")))
				object.skills = ELHeroSkills.from_template(map.profile, template)
				ELHeroProgression.initialize(map.profile, object, growth)
				if map.profile.id == "el1": ELRunes.initialize(map.profile, object)
			if map.profile.id == "el1" and not object.has("rune_uses"): ELRunes.initialize(map.profile, object)
			# Every hero's book lies over its colour's basic spells.
			if map.profile.id == "el1": ELRunes.give_basic_under(map.profile, object)
			if map.profile.id == "el1": ELStrategy.initialize(map.profile, object)
			if map.profile.id == "el2": ELAdventureClock.initialize(object)
			if placed.owner == current_player and main_hero < 0: main_hero = id
			_mob_ids.append(id)
		elif placed.group == "additional_buildings":
			object.type = String(placed.name).to_lower()
			if map.profile.id == "el1": ELAdditionalBuildings.initialize(map.profile, object)
			else: ELSecondGates.initialize(object)
		elif placed.group == "laboratories" and map.profile.id == "el2":
			object.type = "spell_shop"
			object.shop_stock = ELSpellShop.authored_stock(map.profile, placed.node)
		elif placed.group in ["factories", "laboratories"] and map.profile.id == "el1":
			ELBuildings.initialize(map.profile, object)
		elif ELResourceSites.TYPES.has(placed.group):
			ELResourceSites.initialize(map.profile, object)
		elif placed.group == "forts":
			ELForts.initialize(map.profile, object)
		objects[id] = object
		_next_object = maxi(_next_object, id + 1)
	if map.profile.id == "el1":
		# Heroes authored on a fort's origin start as its garrison.
		ELForts.occupy_placed(self)
		ELFirstScenario.initialize(self, current_player, campaign)
		# The first day-start runs at mission start and counts as a weekly reset.
		ELAdditionalBuildings.new_day(self, 0)
	if map.profile.id == "el2":
		# Heroes and creatures authored on a fort's tile garrison it.
		ELForts.occupy_placed(self)
		theme_fade = ELSecondAmbience.theme_fades(map.profile)
		vm = ELLuaVM.new()
		ELSecondBuildings.initialize_tunnel_guards(self, true)
		variables = vm.table()
		vm.globals["__engine_variables"] = variables
		persistent = vm.table()
		vm.globals["__engine_persistent"] = persistent
		for name: String in _bindings(): vm.bind(name, _native.bind(name))
		if ELAllodsCampaignRules.applies(self):
			for name: String in ELAllodsCampaignRules.NATIVES: vm.bind(name, _native.bind(name))
		var library_post_step: Variant = null
		for name: String in ["Maps/adventure_lib.scp", script_name + ".scp"]:
			# Shipped maps' compiled chunks; a custom map's own text script.
			var bytes := map.profile.script_bytes(name)
			if bytes.is_empty(): return _fail("Missing script: " + name)
			if not vm.load_script(bytes, name): return _fail(vm.error)
			if library_post_step == null: library_post_step = vm.globals.get("Hook_OnPostStep")
		scenario_post_step = vm.has_function("Hook_OnPostStep") and vm.globals.get("Hook_OnPostStep") != library_post_step
		if not hook("Hook_Init"): return false
		if not hook("Hook_GameStarted"): return false
	return true

func close() -> void:
	if vm != null: vm.clear()
	vm = null
	# The director's modal check, the grid's fog connection and the guard zones
	# refer back to this session or its director; drop them so both are freed.
	desktop_modal = Callable()
	if grid != null and grid.actor_moved.is_connected(_fog_moved): grid.actor_moved.disconnect(_fog_moved)
	grid = null
	interception = null
	variables = null
	persistent = null
	objects.clear()
	_mob_ids.clear()
	players.clear()
	commands.clear()
	messages.clear()
	_loot_message.clear()
	blinks.clear()

func hook(name: String, arguments: Array = []) -> bool:
	if vm == null or not vm.has_function(name): return true
	if name == "Hook_OnStep" and map.id == "e2mission13": _check_kinet_sighting()
	vm.invoke(name, arguments)
	return _fail(vm.error) if not vm.error.is_empty() else true

## The third Vital chapter's first sighting checks the distance to the Kinet
## even after he has been killed. Close that branch if it is still pending.
func _check_kinet_sighting() -> void:
	var kinet := object(vm.globals.get("ID_KINET_HERO"))
	if kinet.is_empty() or kinet.alive: return
	var heroes: Variant = vm.globals.get("Heroes")
	if not heroes is ELLuaVM.Table: return
	var avatar: Variant = heroes.values.get("Avatar")
	if avatar is ELLuaVM.Table and avatar.values.get("KinetHero") == "Start": avatar.values.KinetHero = "Dead"

## One script tick. Second game: Hook_Wake(current player) only while that
## player's heroes are idle (`wake`).
func step(wake := true) -> bool:
	if map.profile.id == "el2":
		# Wake first: chapter set-up (e.g. chapter 13's hero ids) runs in the
		# first wake before any step check reads it.
		if wake and not hook("Hook_Wake", [float(current_player)]): return false
		if not hook("Hook_OnStep"): return false
		# Mission update runs Hook_OnPostStep right after Hook_OnStep:
		# the library's weather and music segments, or the scenario's own hook.
		ELSecondAmbience.step(self)
		return hook("Hook_OnPostStep")
	if not hook("Hook_Wake", [50.0]): return false
	return hook("Hook_OnStep")

## ExKillHero. Second game: the engine's kill runs the library's
## Hook_OnHeroKill first (its default leaves a separate corpse object unless
## the script asked for none, as RemoveHero does, or the chapter's own hook
## answers), then takes the unit's figure off the map; the dead unit itself
## is never the corpse. A kill from inside a running script calls the hook
## on the same script stack. Returns false when the hook fails.
func kill_hero(id: Variant, run_hook := true) -> bool:
	var item := object(id)
	if item.is_empty() or not item.get("alive", true): return true
	if run_hook and map.profile.id == "el2" and vm != null and vm.has_function("Hook_OnHeroKill"):
		var arguments := [float(item.uid)]
		if vm._depth > 0:
			vm._invoke(vm.globals["Hook_OnHeroKill"], arguments)
			if not vm.error.is_empty(): return false
		elif not hook("Hook_OnHeroKill", arguments): return false
	# The hook may have killed it already (a nested kill of the same unit).
	if not item.get("alive", true): return true
	item.alive = false
	_mob_ids.erase(int(item.uid))
	item.orders.clear()
	if map.profile.id == "el2": item.visible = false
	event.emit({"kind": "object_killed", "id": item.uid})
	return true

func object(id: Variant) -> Dictionary:
	if typeof(id) not in [TYPE_INT, TYPE_FLOAT]: return {}
	return objects.get(int(id), {})

func _mobs() -> Array[int]:
	return _mob_ids

func _name_generic_hero(object: Dictionary, template: Dictionary) -> void:
	var colour := str(template.get("Color", ""))
	var roll := absi(hash(map.id + ":" + str(object.uid)))
	var names: Array[String] = []
	for entry: Dictionary in map.profile.table("HeroNames").values():
		if str(entry.get("Race", "")) == colour and str(entry.get("Gender", "")) == str(template.get("Gender", "")): names.append(str(entry.Name))
	names.sort()
	if not names.is_empty(): object.title = map.profile.text(names[roll % names.size()])
	if str(object.specialization) in ["", "NONE"]:
		var specs: Array[String] = []
		var spec_rows: Dictionary = map.profile.table("HeroesSpecs")
		for code: String in spec_rows:
			var colours: Variant = spec_rows[code].get("MagicColor", [])
			if (colours is Array and colours.has(colour)) or str(colours) == colour: specs.append(code)
		specs.sort()
		if not specs.is_empty(): object.specialization = specs[(roll / 7) % specs.size()]

## A hero's shown name: its name text, or (custom maps leave ElkName empty)
## the map creature's own name.
func _hero_title(text_key: String, name: String) -> String:
	return map.profile.text(text_key) if not text_key.strip_edges().is_empty() else map.profile.text(name)

func create_hero(owner: int, template: String, x: int, y: int, visible := true) -> int:
	if not map.mobs.has(template):
		vm._fail("Missing adventure hero template: " + template)
		return -1
	var variants: Dictionary = map.mobs[template]
	var mob: Dictionary = variants.get(difficulty, variants.get(0, variants.values()[0]))
	var id := _next_object
	_next_object += 1
	var item := {"uid": id, "permanent_id": id, "source_index": -1, "id": id, "name": template, "owner": owner, "group": "heroes" if owner else "np_heroes", "x": x, "y": y, "rotation": 0,
		"type": "hero" if mob.attrs.get("IsHero", "0") == "1" else "monster", "alive": true, "visible": visible, "enabled": true, "shape": mob.attrs.get("shape", ""),
		"level": int(mob.attrs.get("Lvl", 1)), "health": int(mob.attrs.get("Hp", 10)), "base_ap": int(mob.attrs.get("AP", 0)), "ap": int(mob.attrs.get("AP", 0)), "experience": 0,
		"cards": [], "spell_stock": {}, "stock_separate": true, "skills": {}, "inventory": [], "orders": [], "node": {}, "title": _hero_title(str(mob.attrs.get("ElkName", "")), template), "specialization": mob.attrs.get("Spec", "NONE"), "battle_script": mob.attrs.get("Script", "")}
	item.ship = _water_cell(x, y)
	var runes: Array[int] = []
	for spell: Dictionary in ELXml.children(ELXml.child(mob, "deck"), "spell"):
		var card: String = spell.attrs.get("code", "")
		item.cards.append(card)
		runes.append(int(spell.attrs.get("components", 0)))
	if map.profile.id == "el1":
		ELRunes.initialize(map.profile, item, runes)
		ELRunes.give_basic_under(map.profile, item)
	for skill: Dictionary in ELXml.children(ELXml.child(mob, "skills"), "skill"):
		item.skills[str(skill.attrs.get("type", ""))] = int(skill.attrs.get("level", 0))
	ELHeroProgression.initialize(map.profile, item)
	if map.profile.id == "el2": ELAdventureClock.initialize(item)
	ELFirstResearch.grant(self, item)
	objects[id] = item
	_mob_ids.append(id)
	event.emit({"kind": "object_created", "id": id})
	return id

func _water_cell(x: int, y: int) -> bool:
	if ELFirstNaval.enabled(map): return ELFirstNaval.is_water(map, Vector2i(x, y))
	# Who is set down on a bridge by a script stands on it and is no ship.
	if map.profile.id == "el2" and grid != null and grid.contains(Vector2i(x, y)) and grid.bridges[y * map.width + x] != 0: return false
	return [map.tile(x, y), map.tile(x + 1, y), map.tile(x + 1, y + 1), map.tile(x, y + 1)].count(16) > 2

func hostile(first: Dictionary, second: Dictionary) -> bool:
	if first.is_empty() or second.is_empty() or first.owner == second.owner: return false
	if map.profile.id == "el1":
		var a := maxi(0, int(first.owner))
		var b := maxi(0, int(second.owner))
		if a == b: return false
		var lower: Dictionary = players.get(mini(a, b), {}).get("relations", {})
		var upper: Dictionary = players.get(maxi(a, b), {}).get("relations", {})
		return (int(lower.get(maxi(a, b), upper.get(mini(a, b), 0))) & 4) == 0
	var relations: Dictionary = players.get(first.owner, {}).get("relations", {})
	# Interception filter: hostile while relation bit value 4 is clear.
	# Authored 170/239/255 agree with bit 1; the tutorial's 174 is peaceful.
	return (int(relations.get(second.owner, 0)) & 4) == 0

func change_resources(player_id: int, amounts: Dictionary) -> bool:
	error = ""
	if not players.has(player_id) or not ELResources.change(map.profile.id, players[player_id].resources, amounts): return _fail("Invalid resource reward.")
	event.emit({"kind": "resources_changed", "player": player_id})
	return true

func add_experience(hero_id: int, amount: int) -> int:
	error = ""
	var hero := object(hero_id)
	if hero.is_empty() or amount < 0:
		_fail("Invalid experience reward.")
		return -1
	var previous := int(hero.level)
	var look := ELHeroLooks.worn(map.profile, hero)
	var granted := ELHeroProgression.award(map.profile, hero, amount, random_skill_offers and int(hero.get("owner", -1)) == current_player)
	var changed_look := ELHeroLooks.worn(map.profile, hero) != look
	if granted > 0:
		event.emit({"kind": "experience_gained", "id": hero_id, "amount": granted, "levels": int(hero.level) - previous, "changed_look": changed_look})
	# A campaign lord reaching a new level step changes its look on the map.
	if changed_look: event.emit({"kind": "shape_changed", "id": hero_id})
	return granted

## A loaded solo save: the map's and (second game) the scripts' generators
## start from a fresh random state, as the original's save keeps neither the
## C library's generator nor the players' own. Offers already shown are kept.
func fresh_random_state() -> void:
	seed_value = randi() & 0x7fffffff
	if vm != null: vm.rng_state = randi() & 0xffffffff

## Loading a solo Etherlords save can reroll any choice still pending.
func reroll_pending_skill_offers() -> void:
	if map.profile.id != "el1": return
	for hero: Dictionary in objects.values():
		if hero.get("type") != "hero" or int(hero.get("owner", -1)) != current_player or int(hero.get("skill_points", 0)) <= 0: continue
		hero.skill_offers = []
		ELHeroSkills.prepare(map.profile, hero, true)

## `index` >= 0 stores that book slot; otherwise reserve copy `reserve_index`
## of `card` joins the book, at its end or over book slot `slot`.
func move_spell(hero_id: int, card: String, index := -1, reserve_index := 0, commander := -1, slot := -1) -> bool:
	error = ""
	var hero := object(hero_id)
	var owner := current_player if commander < 0 else commander
	if hero.is_empty() or not hero.alive or hero.owner != owner or hero.type != "hero": return _fail("This hero's spellbook is unavailable.")
	var problem := ""
	if index >= 0: problem = ELSpellInventory.unequip(map.profile, hero, index)
	else: problem = ELSpellInventory.equip(map.profile, hero, card, reserve_index, slot)
	if not problem.is_empty(): return _fail(problem)
	if not hook("Hook_OnInventorySpellMoved"): return false
	event.emit({"kind": "inventory_changed", "id": hero_id})
	return true

func reorder_spell(hero_id: int, from: int, to: int, commander := -1) -> bool:
	error = ""
	var hero := object(hero_id)
	var owner := current_player if commander < 0 else commander
	if hero.is_empty() or not hero.alive or hero.owner != owner or hero.type != "hero": return _fail("This hero's spellbook is unavailable.")
	if not ELSpellInventory.reorder_book(map.profile, hero, from, to): return _fail("That spellbook slot is unavailable.")
	event.emit({"kind": "inventory_changed", "id": hero_id})
	return true

func choose_skill(hero_id: int, code: String, commander := -1) -> bool:
	error = ""
	var hero := object(hero_id)
	var owner := current_player if commander < 0 else commander
	if hero.is_empty() or not hero.alive or hero.owner != owner or hero.type != "hero": return _fail("This hero's skills are unavailable.")
	var problem := ELHeroSkills.choose(map.profile, hero, code)
	if not problem.is_empty(): return _fail(problem)
	event.emit({"kind": "skill_learned", "id": hero_id, "code": code, "rank": hero.skills[code]})
	return true

func collect_resources(hero_id: int, resource_id: int) -> bool:
	error = ""
	var actor := object(hero_id)
	var item := object(resource_id)
	if actor.is_empty() or actor.type not in ["hero", "monster"] or not actor.alive or not players.has(actor.owner): return _fail("The collecting hero is unavailable.")
	if item.is_empty() or item.group != "resource_cuts" or not item.alive or not item.visible or not item.enabled: return _fail("These resources are no longer available.")
	var amounts := ELResources.read_node(map.profile.id, ELXml.child(item.node, "resources"))
	if not change_resources(actor.owner, amounts): return false
	item.alive = false
	item.visible = false
	item.enabled = false
	event.emit({"kind": "object_killed", "id": resource_id, "pickup": true})
	event.emit({"kind": "resources_collected", "id": resource_id, "hero": hero_id, "player": actor.owner, "amounts": amounts})
	return true

## ExGetObjectPoint: the original returns the object's figure position (its
## scene node's x, y, z), not its anchor tile. A building's figure stands at
## the middle of its footprint, so the second game's 2 x 2 portals and
## teleports centre their scripted effects there (#305); a figure stands on
## its tile. Two units per cell; shipped second-game maps are flat.
func _object_point(item: Dictionary) -> Array:
	var at := Vector2(float(item.get("x", -1)) + 0.5, float(item.get("y", -1)) + 0.5)
	if map != null and map.profile != null and map.profile.id == "el2" and not item.is_empty() and item.get("type") not in ["hero", "monster", "corpse"]:
		at = ELAdventureGrid.center(item, ELAdventureArt.new(map).resolve(item).get("row", {}))
	return [at.x * 2.0, at.y * 2.0, 0.0]

func _bindings() -> Array[String]:
	return ["date", "ExGetRandomSeed", "ExSetVariable", "ExGetVariable", "ExClearVariables", "ExGetMainHeroID", "ExGetCurrentPlayer", "ExGetDay", "ExSetDay", "ExGetPos", "ExGetTilePoint", "ExGetObjectPoint", "ExGetMapSize", "ExGetObjectType", "ExIsAlive", "ExIsHostile", "ExGetMobCount", "ExGetMobByIndex", "ExGetResources", "ExAddResources",
		"ExCreateHero", "ExCreateHeroForPlayer", "ExKillHero", "ExHideHero", "ExCreateCorpse", "ExGetCorpseHero", "ExSetHeroShape", "ExSetHeroName", "ExSetHostility", "ExWinLoseMission",
		"ExIsShip", "ExHideExploration", "ExSetHeroColorlessnessTolerance", "ExGetClrlessLevel", "ExSetClrlessLevel", "ExIsSpecializationAvailable", "ExHaveSpecialization", "ExGiveNewSpecialization",
		"ExClearHand", "ExAddSpellToHand", "ExAllowCardColor", "ExIsCardColorAllowed", "ExTakeObject", "ExPlaceObject", "ExGetUsability",
		"ExAddSpell", "ExRemoveSpell", "ExHasSpell", "ExIsHeroFortified", "ExStartLootMessage", "ExAddLootMessageSpell", "ExSendLootMessage", "ExSendNoLootMessage",
		"ExRunToPosCmd", "ExRunAndUseObjectCmd", "ExExecuteCmd",
		"ExGetHeroLevel", "ExGetHeroBaseAP", "ExSetHeroBaseAP", "ExGetHeroProperAP", "ExSetHeroProperAP", "ExUseHeroProperAP", "ExEndOfTurn", "ExGetExp", "ExAddExp", "ExGetBattleExp", "ExGetCommandQueueSize", "ExHasCmd", "ExSoftAbortCmd", "ExAbortAllCommand", "ExCheckIntercepts", "ExSetExclusiveFlag", "ExGetTextByID", "ExSetUsability", "ExGetRotateMirror", "ExSetRotateMirror", "ExJumpToPos",
		"ExCameraGetZoom", "ExCameraGetRotate", "ExCameraLock", "ExCameraUnlock", "ExCameraRotate", "ExCameraScrollToObject", "ExCameraScrollToPos", "ExGetThemeFadeIn", "ExGetThemeFadeOut", "ExStartBackgroundTheme", "ExStopBackgroundTheme", "ExStartEmphasisTheme", "ExStopEmphasisTheme", "ExStartEffect", "ExFinishEffect", "ExSoundBeginFX", "ExSoundCancelFX", "ExOrientEffect", "ExOrientEffectByObject",
		"ExAddCommandWait", "ExAddCommandText", "ExAddCommandQuestion", "ExAddCommandMoving", "ExAddCommandMoveAndUseObject", "ExAddCommandCameraToObject", "ExAddCommandCameraToPos", "ExAddCommandCameraRotate", "ExAddCommandCameraRotateToObject", "ExAddCommandCameraRotateToPos", "ExAddCommandCameraAttach", "ExAddCommandJumpToPos", "ExAddCommandStartEffect", "ExAddCommandStartSound", "ExAddCommandFinishEffect", "ExAddCommandFinishSound", "ExAddCommandKillHero", "ExAddCommandLose", "ExAddCommandWin", "ExAddCommandMobOrient", "ExAddCommandMobOrientToObject", "ExAddCommandMobOrientToPoint", "ExAddCommandStartObservation", "ExAddCommandFinishObservation", "ExAddCommandExecuteScriptFunction", "ExAddCommandOrientEffectByObject", "ExAddCommandTakeObject", "ExAddCommandStartAffect", "ExAddCommandEndOfTurn", "ExStartObservation", "ExFinishObservation"] + CUSTOM_MAP_NATIVES + ["ExTrace", "ExError", "ExGetTickCount", "ExGetTickCountDelta", "ExGetHeroName", "ExGetExclusiveFlag",
		"ExCameraInstantScrollToObject", "ExCameraInstantScrollToPos", "ExCameraZoom", "ExCameraPitch", "ExCanRunToPos", "ExCanRunToObject", "ExIsAccesibleGoalPos", "ExIsAccesibleGoalObject", "ExIsNear", "ExOrientMobToPoint",
		"ExAddCommandPlaceObject", "ExAddCommandFinishAffect", "ExAddCommandAddSpell", "ExAddCommandAddArtefact",
		"ExHasArtefact", "ExAddArtefact", "ExRemoveArtefact", "ExGetArtefactBlankCount", "ExSetArtefactBlankCount", "ExAddLootMessageArtefact",
		"ExCreateArtifact", "ExMessageBoxArtefactCreated", "ExRechargeArtefacts", "ExShowInventory",
		"ExGiveKey", "ExOpenGate", "ExCloseGate",
		"ExMessageToScreen", "ExMessageBoxStandard", "ExMessageBoxStandardAction", "ExMessageBoxDialog", "ExMessageBoxDialogHero", "ExMessageBoxOkCancel", "ExMessageBoxHeroOkCancel",
		"ExBlinkElement", "ExIsDesktopModalChild",
		"ExPassability", "ExRemoteUseObjectCmd", "ExRunToObjectCmd", "ExWaitCmd", "ExCanRunAndUseObject", "ExGetBuildingMob", "ExSetThemeFadeIn", "ExSetThemeFadeOut",
		"ExGetAffectCount", "ExGetAffectByIndex", "ExStartAffect", "ExFinishAffect"]

## Original adventure natives no shipped map calls. Custom maps may; their
## arguments are inferred from the names and the related natives.
const CUSTOM_MAP_NATIVES := ["ExPlayHeroAnimation", "ExSetRepeatControlFlag",
	"ExStartLight", "ExFinishLight",
	"ExCameraGetPitch", "ExCameraGetScroll", "ExCameraScroll", "ExCommandGroup",
	"ExGetCommandAtQueue", "ExIsCommandExist", "ExGetCommandInfo", "ExAbortCommand", "ExAddCommandStartLight",
	"ExAddCommandFinishLight"]

## Second-game heroes keep every specialisation they own; one is active.
func specializations(hero: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for code: Variant in hero.get("specializations", []): result.append(str(code))
	var active := str(hero.get("specialization", "NONE"))
	if active != "NONE" and not result.has(active): result.push_front(active)
	return result

## What the hero may switch to: its learned specialisations and, once it
## knows one, none at all ("NONE", the table's own row), as the original's
## drop-down offers. Empty while it knows none.
func specialization_choices(hero: Dictionary) -> Array[String]:
	var result := specializations(hero)
	if not result.is_empty(): result.push_front("NONE")
	return result

## A specialisation is available to heroes of a colour its row lists.
func specialization_available(hero: Dictionary, code: String) -> bool:
	if hero.is_empty() or not map.profile.table("HeroesSpecs").has(code): return false
	var colors: Variant = map.profile.table("HeroesSpecs")[code].get("MagicColor", [])
	var color := hero_color(hero)
	return colors.has(color) if colors is Array else str(colors) == color

func hero_color(hero: Dictionary) -> String:
	return template_color(map.profile, hero)

static func template_color(profile: ELProfile, hero: Dictionary) -> String:
	var row: Dictionary = profile.table("Shapes").get(hero.get("shape", ""), {}) if not str(hero.get("shape", "")).is_empty() else profile.table("HeroTemplates").get(hero.get("name", ""), {})
	return str(row.get("Color", ""))

func learn_specialization(id: int, code: String) -> bool:
	var hero := object(id)
	if hero.is_empty() or not ELSpecs.valid(map.profile, code) or code == "NONE": return false
	var owned := specializations(hero)
	if owned.has(code): return false
	var text := map.profile.text("T_MB_RECEIVE_NEW_SPEC").replace("%s", map.profile.text(str(map.profile.table("HeroesSpecs")[code].get("Name", code))))
	if map.profile.id == "el2" and ELSecondCampaign.first_specialization_hint(self, hero): text += "\n\n" + map.profile.text("T_MB_RECEIVE_NEW_SPEC_FIRST")
	owned.append(code)
	hero.specializations = owned
	if str(hero.get("specialization", "NONE")) == "NONE": hero.specialization = code
	event.emit({"kind": "specialization_learned", "id": id, "code": code, "text": text})
	return true

func choose_specialization(id: int, code: String) -> bool:
	var hero := object(id)
	if hero.is_empty() or not specialization_choices(hero).has(code): return _fail("This hero does not know that specialization.")
	hero.specialization = code
	event.emit({"kind": "object_changed", "id": id})
	return true

## Script variables; a nil value removes the entry as in the original.
## Numbers are truncated toward zero (ftol) and `keep` marks the entry for
## the next chapter.
func set_variable(key: Variant, value: Variant, keep := false) -> void:
	if variables == null: return
	if value is float: value = float(int(value))
	if vm != null: vm._table_set(variables, key, value)
	elif value == null: variables.values.erase(key)
	else: variables.values[key] = value
	if persistent == null: return
	if keep and value != null: persistent.values[key] = 1.0
	else: persistent.values.erase(key)

## A numeric flag counts when non-zero; any other non-nil value counts.
static func _truthy_flag(value: Variant) -> bool:
	if value is float or value is int: return value != 0
	if value is bool: return value
	return value != null

## The variables that carry to the next chapter.
func persistent_variables() -> Dictionary:
	var result := {}
	if persistent == null or variables == null: return result
	for key: Variant in persistent.values:
		if variables.values.has(key): result[key] = variables.values[key]
	return result

func _native(args: Array, name: String) -> Array:
	if name.begins_with("ExAddCommand"):
		commands.append({"kind": name.trim_prefix("ExAddCommand"), "arguments": args.duplicate()})
		return []
	if name.begins_with("Al"): return ELAllodsCampaignRules.native(self, name, args)
	var first: Variant = args[0] if not args.is_empty() else null
	var item := object(first)
	match name:
		"date": return [str(seed_value)]
		# The Steam release's library seeds its random numbers from the engine
		# instead of formatting the date.
		"ExGetRandomSeed": return [float(seed_value)]
		"ExSetVariable":
			if args.size() >= 2: set_variable(first, args[1], args.size() >= 3 and _truthy_flag(args[2]))
		"ExGetVariable": return [variables.values.get(first)]
		"ExClearVariables":
			variables.values.clear()
			if persistent != null: persistent.values.clear()
		"ExGetMainHeroID": return [float(main_hero)]
		"ExGetCurrentPlayer": return [float(current_player)]
		"ExGetDay": return [float(day)]
		"ExSetDay":
			day = maxi(0, int(first))
			if map.profile.id == "el2" and not object(main_hero).is_empty(): object(main_hero).travel_day = day
		# A unit not on the map gives -1, -1, as the original's "Object not
		# found" path does. Second game: a killed hero or creature counts as
		# gone (its corpse is a separate object and keeps its place); scripts
		# that measure distance to a unit, as chapter 32's ambushing Chaots,
		# otherwise trigger again on the dead one every step.
		"ExGetPos":
			if map.profile.id == "el2" and item.get("type") in ["hero", "monster"] and not item.get("alive", true): return [-1.0, -1.0]
			return [float(item.get("x", -1)), float(item.get("y", -1))]
		"ExGetTilePoint": return [(float(args[0]) + 0.5) * 2.0, (float(args[1]) + 0.5) * 2.0, 0.0] if args.size() > 1 else []
		"ExGetObjectPoint": return _object_point(item)
		"ExGetMapSize": return [float(map.width), float(map.height)]
		"ExGetObjectType":
			if ELSecondBuildings.is_tunnel(item): return ["mob_building"]
			return ["other" if ELResourceSites.TYPES.has(item.get("group", "")) else item.get("type", "")]
		"ExIsShip": return [1.0 if item.get("ship", false) else null]
		"ExIsHeroFortified": return [1.0 if ELGlobalSpells.held_in_fort(item) else null]
		"ExHideExploration":
			# Clears explored and visible for every player; no refresh follows.
			ELFog.hide_exploration(self)
			event.emit({"kind": "exploration_changed", "clear": true})
		"ExStartObservation":
			if args.size() < 4: return []
			var key := str(first) if first != null else ""
			if key.is_empty():
				vm._fail("Empty string.")
				return []
			for value: Variant in args.slice(1, 4):
				if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
					vm._fail("Invalid observation position.")
					return []
			# A repeated id finishes the earlier observation first.
			observations[key] = [int(args[1]), int(args[2]), maxi(0, int(args[3]))]
			ELFog.refresh(self)
			event.emit({"kind": "exploration_changed"})
		"ExFinishObservation":
			if observations.erase(str(first) if first != null else ""):
				# The heroes see again from where they stand, also where a
				# script had hidden the map round them (#460).
				ELFog.restore_sight(self)
				ELFog.refresh(self)
				event.emit({"kind": "exploration_changed"})
		"ExSetHeroColorlessnessTolerance":
			if not item.is_empty() and args.size() > 1: item.colorless_tolerant = args[1] != null and args[1] != 0
		"ExGetClrlessLevel": return [float(colorless_level)]
		"ExIsSpecializationAvailable": return [1.0 if args.size() > 1 and specialization_available(item, str(args[1])) else null]
		"ExHaveSpecialization": return [1.0 if args.size() > 1 and specializations(item).has(str(args[1])) else null]
		"ExGiveNewSpecialization":
			if args.size() > 1: learn_specialization(int(first), str(args[1]))
		"ExSetClrlessLevel":
			colorless_level = int(first)
			event.emit({"kind": "colorless_changed", "level": colorless_level})
		"ExIsAlive": return [1.0 if item.get("alive", false) else null]
		"ExIsHostile": return [1.0 if args.size() > 1 and hostile(item, object(args[1])) else null]
		"ExGetMobCount": return [float(_mobs().size())]
		"ExGetMobByIndex":
			var mobs := _mobs()
			return [float(mobs[int(first)])] if int(first) >= 0 and int(first) < mobs.size() else [-1.0]
		"ExCreateHeroForPlayer": return [float(create_hero(int(first), str(args[1]), int(args[2]), int(args[3])))] if args.size() >= 4 else []
		"ExCreateHero": return [float(create_hero(0, str(first), int(args[1]), int(args[2])))] if args.size() >= 3 else []
		"ExKillHero": kill_hero(first)
		"ExHideHero":
			if not item.is_empty():
				if map.profile.id == "el2" and item.get("type") in ["hero", "monster"] and item.visible: item.hidden_by_script = true
				item.visible = false
				event.emit({"kind": "object_changed", "id": item.uid})
		"ExCreateCorpse":
			if not item.is_empty():
				var id := _next_object
				_next_object += 1
				var corpse: Dictionary = item.duplicate(true)
				corpse.merge({"uid": id, "source_index": -1, "type": "corpse", "appearance_type": item.type, "hero": item.uid, "alive": false, "enabled": false}, true)
				item.visible = false
				event.emit({"kind": "object_changed", "id": item.uid})
				objects[id] = corpse
				event.emit({"kind": "object_created", "id": id})
				return [float(id)]
			return [-1.0]
		"ExGetCorpseHero":
			if item.is_empty() or item.type != "corpse": return [-1.0]
			if not item.has("hero"):
				var id := _next_object
				_next_object += 1
				var hero: Dictionary = item.duplicate(true)
				hero.merge({"uid": id, "name": ELXml.value(item.node, "params"), "type": "monster", "alive": false, "visible": false}, true)
				if map.profile.id == "el2": ELAdventureClock.initialize(hero)
				objects[id] = hero
				item.hero = id
			return [float(item.hero)]
		"ExSetHeroShape":
			if not item.is_empty() and args.size() > 1:
				item.shape = str(args[1])
				event.emit({"kind": "shape_changed", "id": item.uid})
		"ExSetHeroName":
			if not item.is_empty() and args.size() > 1: item.title = map.profile.text(str(args[1]))
		"ExSetHostility":
			if args.size() >= 3:
				for pair: Array in [[int(first), int(args[1])], [int(args[1]), int(first)]]:
					if players.has(pair[0]): players[pair[0]].relations[pair[1]] = 170 if args[2] != null and args[2] != 0 else 239
		"ExWinLoseMission":
			outcome = "win" if first != null and first != 0 else "lose"
			event.emit({"kind": "mission_finished", "outcome": outcome})
		"ExGetHeroLevel": return [float(item.get("level", 1))]
		"ExGetHeroBaseAP": return [float(item.get("base_ap", 0))]
		"ExSetHeroBaseAP":
			if not item.is_empty() and args.size() > 1 and int(args[1]) >= 0: item.base_ap = int(args[1])
		"ExGetHeroProperAP": return [float(item.get("ap", 0))]
		"ExSetHeroProperAP":
			if not item.is_empty() and args.size() > 1 and int(args[1]) >= 0: item.ap = int(args[1])
		"ExUseHeroProperAP":
			if not item.is_empty() and args.size() > 1: ELAdventureClock.use_points(self, item, int(args[1]))
		"ExEndOfTurn": commands.append({"kind": "EndOfTurn", "arguments": [current_player if first == null or int(first) == -1 else int(first)]})
		"ExGetExp": return [float(ELHeroProgression.effective(item)) if item.get("type") == "hero" else 0.0]
		"ExGetBattleExp": return [float(ELHeroProgression.battle_reward(map.profile, int(item.get("level", 1)))) if not item.is_empty() else 0.0]
		"ExGetResources":
			var wallet: Dictionary = players.get(int(first), {}).get("resources", {})
			return [float(wallet.get("Herbs", 0)), float(wallet.get("Gems", 0)), float(wallet.get("Flames", 0))]
		"ExAddResources":
			if args.size() >= 4: change_resources(int(first), {"Herbs": int(args[1]), "Gems": int(args[2]), "Flames": int(args[3])})
		"ExAddExp":
			if not item.is_empty() and args.size() > 1: add_experience(int(first), int(args[1]))
		"ExGetCommandQueueSize": return [float(commands.size())]
		"ExHasCmd": return [1.0 if not item.get("orders", []).is_empty() else null]
		"ExRunToPosCmd", "ExRunAndUseObjectCmd", "ExRunToObjectCmd":
			# Orders replace the hero's plan; nothing moves until ExExecuteCmd.
			if not item.is_empty():
				var kind: String = {"ExRunToPosCmd": "Moving", "ExRunToObjectCmd": "MoveToObject"}.get(name, "MoveAndUseObject")
				item.orders.assign([{"kind": kind, "arguments": args.duplicate()}])
		"ExRemoteUseObjectCmd":
			var target := object(args[1]) if args.size() > 1 else {}
			if item.get("type") in ["hero", "monster"] and target.get("type") in ["hero", "monster"] and item.uid != target.uid:
				item.orders.assign([{"kind": "RemoteUseHero", "arguments": [int(item.uid), int(target.uid)]}])
		"ExCanRunAndUseObject":
			var goal := object(args[1]) if args.size() > 1 else {}
			if item.is_empty() or goal.is_empty() or goal.get("uid") == item.get("uid") or grid == null: return [null]
			return [1.0 if not grid.approach(Vector2i(item.x, item.y), goal, item.get("ship", false)).is_empty() else null]
		# Static passability for the hero's travel mode: 1 or -1, actors ignored.
		"ExPassability":
			if item.is_empty() or grid == null or args.size() < 3: return [-1.0]
			var cell := Vector2i(int(args[1]), int(args[2]))
			return [1.0 if grid.contains(cell) and grid.passability(cell, item.get("ship", false), false) > 0.0 else -1.0]
		"ExGetBuildingMob":
			if item.is_empty():
				vm._fail("Object not found")
				return []
			return [float(item.get("monster", item.get("guard", -1)))]
		# Message boxes are modal but the script runs on; the answer reaches
		# Hook_OnCloseMessageBox, except for the action box and screen lines.
		"ExMessageToScreen":
			# (text[, r, g, b]): a line in the screen message list, white
			# unless all three colour bytes are given.
			if first == null:
				vm._fail("Empty string.")
				return []
			var notice := {"kind": "script_notice", "text": str(first)}
			if args.size() >= 4: notice.colour = Color8(int(args[1]) & 0xff, int(args[2]) & 0xff, int(args[3]) & 0xff)
			event.emit(notice)
		"ExMessageBoxStandard", "ExMessageBoxStandardAction", "ExMessageBoxDialog", "ExMessageBoxOkCancel":
			# Notebook: a standard box with a
			# hero is journaled with that speaker; OkCancel when its
			# third argument is set; Dialog never (drops its flag).
			if name == "ExMessageBoxStandard" and args.size() > 1 and not ELSecondNotebook.speaker(self, args[1]).is_empty(): ELSecondNotebook.add_phrase(self, first, args[1], true)
			elif name == "ExMessageBoxOkCancel" and args.size() > 2 and ELSecondNotebook.lua_flag(args[2]): ELSecondNotebook.add_phrase(self, first, null, false)
			# Standard boxes use the MessageBox panel; Dialog and OkCancel
			# the TextDialog without a speaker.
			var box := {"kind": "message_box", "speaker": -1, "text": map.profile.text(str(first)), "question": name == "ExMessageBoxOkCancel", "hook": name != "ExMessageBoxStandardAction",
				"box": "message" if name in ["ExMessageBoxStandard", "ExMessageBoxStandardAction"] else "text", "speaker_box": false}
			# ExMessageBoxStandard(text, hero, dx, dy): centred on the topmost
			# modal window, moved by (dx, dy) design pixels.
			if name == "ExMessageBoxStandard" and args.size() > 3: box.offset = [float(args[2]) if args[2] != null else 0.0, float(args[3]) if args[3] != null else 0.0]
			event.emit(box)
		"ExBlinkElement":
			# an empty name is only logged and an unknown one ignored.
			var element := str(first) if first != null else ""
			if element.is_empty(): push_warning("ExBlinkElement: Empty element")
			elif BLINK_ELEMENTS.has(element):
				var on := args.size() > 1 and _truthy_flag(args[1])
				if on: blinks[element] = true
				else: blinks.erase(element)
				event.emit({"kind": "blink", "element": element, "on": on})
		"ExIsDesktopModalChild": return [1.0 if desktop_modal.is_valid() and bool(desktop_modal.call()) else null]
		"ExMessageBoxDialogHero", "ExMessageBoxHeroOkCancel":
			if args.size() > 3 and ELSecondNotebook.lua_flag(args[3]): ELSecondNotebook.add_phrase(self, args[1] if args.size() > 1 else null, first, true)
			# A speaker TextDialog; an id that is not a hero shows the unknown speaker.
			event.emit({"kind": "message_box", "speaker": int(first) if first is float or first is int else -1, "text": map.profile.text(str(args[1]) if args.size() > 1 else ""), "question": name == "ExMessageBoxHeroOkCancel", "hook": true,
				"box": "text", "speaker_box": true})
		"ExWaitCmd": event.emit({"kind": "script_wait", "ticks": maxf(0.0, float(first) if first != null else 0.0)})
		# Script affects: hero status entries {name, id} from the AffectsList.
		"ExStartAffect", "ExFinishAffect", "ExGetAffectCount", "ExGetAffectByIndex":
			if not item.get("type") in ["hero", "monster"]:
				vm._fail("Hero not found: %d" % int(first if first is float or first is int else -1))
				return []
			if not item.has("affects"): item.affects = []
			match name:
				"ExStartAffect":
					item.affects.append({"name": str(args[2]) if args.size() > 2 and args[2] != null else "", "id": str(args[1]) if args.size() > 1 and args[1] != null else ""})
					event.emit({"kind": "affects_changed", "id": item.uid})
				"ExFinishAffect":
					var wanted := str(args[1]) if args.size() > 1 and args[1] != null else ""
					item.affects = item.affects.filter(func(entry: Dictionary) -> bool: return str(entry.id) != wanted)
					event.emit({"kind": "affects_changed", "id": item.uid})
				"ExGetAffectCount": return [float(item.affects.size())]
				_:
					var index := int(args[1]) if args.size() > 1 and args[1] != null else -1
					if index < 0 or index >= item.affects.size(): return [null, null]
					return [item.affects[index].name, item.affects[index].id]
		"ExSetThemeFadeIn": theme_fade.x = float(first)
		"ExSetThemeFadeOut": theme_fade.y = float(first)
		"ExExecuteCmd":
			if not item.is_empty() and not item.orders.is_empty() and item.orders[0] is Dictionary:
				commands.append(item.orders[0].duplicate(true))
		"ExSoftAbortCmd":
			if not item.is_empty(): item.orders.clear()
		"ExAbortAllCommand": commands.clear()
		# The queue as the script sees it: index 0 is the running command; a
		# kind is the ExAddCommand name without its prefix ("Wait", "Text").
		"ExGetCommandAtQueue":
			var index := int(first) if first is float else -1
			return [str(commands[index].kind) if index >= 0 and index < commands.size() else null]
		"ExGetCommandInfo":
			var index := int(first) if first is float else -1
			if index < 0 or index >= commands.size(): return [null]
			return [str(commands[index].kind)] + commands[index].arguments
		"ExIsCommandExist":
			var wanted := str(first).trim_prefix("ExAddCommand") if first != null else ""
			for command: Dictionary in commands:
				if str(command.kind) == wanted: return [1.0]
			return [null]
		"ExAbortCommand":
			# By index, or every queued command of a kind; a running move or
			# wait finishes on its own.
			if first is float:
				if int(first) >= 0 and int(first) < commands.size(): commands.remove_at(int(first))
			elif first != null:
				var wanted := str(first).trim_prefix("ExAddCommand")
				commands.assign(commands.filter(func(command: Dictionary) -> bool: return str(command.kind) != wanted))
		# Grouping is not known; queued commands keep running one after another.
		"ExCommandGroup": pass
		"ExSetRepeatControlFlag": repeat_control = first != null and not (first is float and int(first) == 0)
		"ExCheckIntercepts":
			# Second game: the hero's cell in the guard zones, with the veto hook.
			if map.profile.id == "el2" and interception != null:
				return [float(interception.intercept(self, item, Vector2i(item.x, item.y))) if not item.is_empty() else -1.0]
			if not item.is_empty():
				for other_id: int in _mob_ids:
					var other: Dictionary = objects[other_id]
					if other.alive and other.enabled and other.type == "monster" and hostile(item, other) and maxi(absi(item.x - other.x), absi(item.y - other.y)) <= 1: return [float(other.uid)]
			return [-1.0]
		"ExSetExclusiveFlag": exclusive = first != null and first != 0
		"ExGetTextByID": return [map.profile.text(str(first))]
		"ExSetUsability":
			if not item.is_empty() and args.size() > 1:
				item.enabled = args[1] != null and args[1] != 0
				# The original keeps three states: 0 forbids use, 1 allows it
				# and anything else returns to the object's own rule. A
				# "Simple" map building (CCustomBuilding) has no rule of its own
				# and can be used only while a script allows it (ELCursors).
				if typeof(args[1]) in [TYPE_INT, TYPE_FLOAT] and float(args[1]) == 1.0: item.script_usable = true
				else: item.erase("script_usable")
		"ExGetUsability": return [1.0 if item.get("enabled", false) else null]
		"ExClearHand":
			if not item.is_empty():
				item.cards.clear()
				if item.has("rune_uses"): item.rune_uses.clear()
				item.erase("rune_under")
		"ExAddSpellToHand":
			if not item.is_empty() and args.size() > 1 and item.cards.size() < ELSpellInventory.book_size(map.profile) and ELSpellInventory.is_spell(map.profile, str(args[1])):
				if map.profile.id == "el1":
					if not ELRunes.restore(map.profile, item):
						_fail("Invalid rune inventory.")
						return []
					item.rune_uses.append(-1 if ELRunes.unlimited(map.profile, item, str(args[1])) else 0)
					if item.has("rune_under"): item.rune_under.append("")
				item.cards.append(str(args[1]))
		"ExAddSpell", "ExRemoveSpell":
			if not item.is_empty() and args.size() > 1:
				var card := str(args[1])
				if name == "ExAddSpell" and ELAllodsRunes.is_rune(card): ELAllodsCampaignRules.take_runes(self, item, [card])
				elif name == "ExAddSpell": ELSpellInventory.add(map.profile, item, card)
				else: ELSpellInventory.remove(item, card)
		"ExHasSpell": return [1.0 if not item.is_empty() and args.size() > 1 and int(item.spell_stock.get(str(args[1]), 0)) > 0 else null]
		"ExStartLootMessage": _loot_message.clear()
		"ExAddLootMessageSpell": _loot_message.append({"kind": "spell", "card": str(first)})
		# Second-game artifacts: case-sensitive Artefacts names, a new copy at full
		# charges per add, no message (the library's AddArtefact adds the loot line).
		"ExAddLootMessageArtefact":
			if _artefact_valid(str(first)): _loot_message.append({"kind": "artifact", "name": str(first)})
		"ExAddArtefact", "ExRemoveArtefact", "ExHasArtefact":
			if not item.get("type") in ["hero", "monster"]:
				vm._fail("Hero not found: %d" % int(first if first is float or first is int else -1))
				return []
			var artefact := str(args[1]) if args.size() > 1 and args[1] != null else ""
			if not _artefact_valid(artefact): return []
			if not item.has("artifacts"): item.artifacts = []
			var index := -1
			for i in item.artifacts.size():
				if str(item.artifacts[i].get("name", "")) == artefact:
					index = i
					break
			if name == "ExHasArtefact": return [1.0 if index >= 0 else null]
			if name == "ExAddArtefact": item.artifacts.append(ELSecondArtifacts.entry(self, artefact))
			elif index >= 0: item.artifacts.remove_at(index)
		# The artifact constructor: a new
		# CustomN template and a full-charge copy for the main hero.
		"ExCreateArtifact":
			var code := str(args[1]) if args.size() > 1 and args[1] != null else ""
			if not map.profile.table("CombatSpells").has(code):
				vm._fail("Spell not found: " + code)
				return []
			var hero := object(main_hero)
			if not hero.get("type") in ["hero", "monster"]:
				vm._fail("Main hero not found")
				return []
			var values: Array[int] = []
			for index in [2, 3, 4, 5]:
				var value: Variant = args[index] if args.size() > index else null
				values.append(int(value) if typeof(value) in [TYPE_INT, TYPE_FLOAT] else (-1 if index == 5 else 0))
			return [ELSecondArtifacts.create(self, hero, str(first), code, values[0], values[1], values[2], values[3])]
		# The created-artifact box follows the battle's processing; it raises no close hook.
		"ExMessageBoxArtefactCreated":
			var definition := ELSecondArtifacts.template(self, str(first))
			if definition.is_empty(): return []
			var made := {"name": str(first), "custom": definition}
			# The Messages panel: the title, then the artifact's picture and name.
			event.emit({"kind": "message_box", "speaker": -1, "text": map.profile.text("T_MB_ARTEFACT_CREATED"),
				"question": false, "hook": false, "artifact": str(first), "box": "loot", "created": true, "speaker_box": false,
				"items": [{"name": ELSecondArtifacts.title(map.profile, made), "card": str(definition.spell), "icon_index": int(definition.get("icon", -1)),
					"artifact": made.merged({"charges": int(definition.get("max", 0))})}]})
		"ExRechargeArtefacts":
			if not item.get("type") in ["hero", "monster"]:
				vm._fail("Hero not found: %d" % int(first if first is float or first is int else -1))
				return []
			ELSecondArtifacts.recharge(map.profile, item)
			event.emit({"kind": "inventory_changed", "id": int(item.uid)})
		# Opens the main hero's inventory; the view shows it until the player closes it.
		"ExShowInventory":
			if object(main_hero).get("type") == "hero": event.emit({"kind": "show_inventory", "id": main_hero})
		# Second-game barriers: scripts open and close them silently, without keys.
		"ExOpenGate", "ExCloseGate":
			if not ELSecondGates.is_gate(item):
				vm._fail("Gate not found: %d" % int(first if first is float or first is int else -1))
				return []
			ELSecondGates.set_open(self, item, name == "ExOpenGate")
		"ExGiveKey":
			if not item.get("type") in ["hero", "monster"]:
				vm._fail("Hero not found: %d" % int(first if first is float or first is int else -1))
				return []
			ELSecondGates.give_key(item, str(args[1]) if args.size() > 1 and args[1] != null else "")
		"ExGetArtefactBlankCount", "ExSetArtefactBlankCount":
			if not item.get("type") in ["hero", "monster"]:
				vm._fail("Hero not found: %d" % int(first if first is float or first is int else -1))
				return []
			if not item.has("artifacts"): item.artifacts = []
			var blanks: Array[int] = []
			for i in item.artifacts.size():
				if _artefact_blank(str(item.artifacts[i].get("name", ""))): blanks.append(i)
			if name == "ExGetArtefactBlankCount": return [float(blanks.size())]
			var wanted := maxi(0, int(args[1]) if args.size() > 1 and args[1] != null else 0)
			for i in range(blanks.size() - 1, wanted - 1, -1): item.artifacts.remove_at(blanks[i])
			for i in range(blanks.size(), wanted): item.artifacts.append(_artefact_entry("Blank"))
		"ExSendLootMessage", "ExSendNoLootMessage":
			# Runes and trophies come in boxes of their own, so "nothing useful" would be wrong.
			if name == "ExSendNoLootMessage" and ELAllodsCampaignRules.applies(self): return []
			var message := {"kind": "loot", "items": _loot_message.duplicate(true) if name == "ExSendLootMessage" else [], "none": name == "ExSendNoLootMessage"}
			messages.append(message)
			event.emit(message)
			_loot_message.clear()
		"ExAllowCardColor":
			if not item.is_empty() and args.size() > 2 and str(args[1]) in ELSpellInventory.MAGIC_COLORS:
				if not item.has("allowed_colors"): item.allowed_colors = {}
				item.allowed_colors[str(args[1])] = args[2] != null and args[2] != 0
				if item.allowed_colors[str(args[1])]: ELFirstResearch.grant(self, item, true)
		"ExIsCardColorAllowed":
			if not item.is_empty() and args.size() > 1: return [1.0 if ELSpellInventory.color_enabled(item, str(args[1])) else null]
			return [null]
		"ExTakeObject":
			if not item.is_empty():
				item.visible = false
				item.placed = false
				event.emit({"kind": "object_changed", "id": item.uid})
		"ExPlaceObject":
			if not item.is_empty() and args.size() > 2:
				item.visible = true
				item.placed = true
				item.x = int(args[1])
				item.y = int(args[2])
				# EL2 actors travel by ship wherever they are set down on water.
				if (map.profile.id == "el2" or ELFirstNaval.enabled(map)) and item.get("type") in ["hero", "monster"]: item.ship = _water_cell(item.x, item.y)
				event.emit({"kind": "object_changed", "id": item.uid})
		"ExGetRotateMirror": return [float(item.get("rotation", 0))]
		"ExSetRotateMirror":
			if not item.is_empty() and args.size() > 1:
				item.rotation = int(args[1])
				event.emit({"kind": "object_changed", "id": item.uid, "apply_facing": true})
		"ExJumpToPos":
			if not item.is_empty() and args.size() > 2:
				item.x = int(args[1])
				item.y = int(args[2])
				if (map.profile.id == "el2" or ELFirstNaval.enabled(map)) and item.get("type") in ["hero", "monster"]:
					var ship := _water_cell(item.x, item.y)
					if ship != bool(item.get("ship", false)):
						item.ship = ship
						ELSecondBuildings.refresh_travel(item)
					# ExHideHero only drops the native model below the map. A
					# scripted jump resets the model, including on the same tile.
					if item.alive and item.erase("hidden_by_script"): item.visible = true
				event.emit({"kind": "object_changed", "id": item.uid})
		"ExCameraGetZoom": return [camera_zoom]
		"ExCameraGetRotate": return [camera_rotation]
		"ExCameraGetPitch": return [camera_pitch]
		"ExCameraGetScroll": return [camera_scroll.x, camera_scroll.y]
		# By cells from the current centre.
		"ExCameraScroll":
			if args.size() > 1 and not camera_locked:
				event.emit({"kind": "ExCameraScrollToPos", "arguments": [camera_scroll.x + float(first), camera_scroll.y + float(args[1])]})
		# "Instant", "Death" and the like: the figure's u-clip of that name.
		"ExPlayHeroAnimation":
			if not item.is_empty() and args.size() > 1 and args[1] != null:
				event.emit({"kind": "hero_animation", "id": int(item.uid), "clip": "u" + str(args[1]).to_lower()})
		"ExStartLight": ELSecondAmbience.start_light(self, args)
		"ExFinishLight": ELSecondAmbience.finish_light(self, first)
		"ExCameraLock":
			camera_locked = true
			event.emit({"kind": "camera_lock", "locked": true})
		"ExCameraUnlock":
			camera_locked = false
			event.emit({"kind": "camera_lock", "locked": false})
		"ExCameraRotate":
			camera_rotation = float(first)
			event.emit({"kind": name, "arguments": args.duplicate()})
		# The optional second argument selects easing (-1) or an instant change.
		"ExCameraZoom":
			if not camera_locked:
				camera_zoom = float(first)
				event.emit({"kind": name, "arguments": args.duplicate()})
		"ExCameraPitch":
			if not camera_locked:
				camera_pitch = float(first)
				event.emit({"kind": name, "arguments": args.duplicate()})
		"ExCameraInstantScrollToObject", "ExCameraInstantScrollToPos":
			event.emit({"kind": name.replace("Instant", ""), "arguments": args.duplicate(), "instant": true})
		"ExTrace": pass
		"ExError": vm._fail("Scenario error: " + str(first))
		"ExGetTickCount": return [float(Time.get_ticks_msec())]
		"ExGetTickCountDelta": return [float(Time.get_ticks_msec()) - float(first if first != null else 0.0)]
		"ExGetHeroName": return [str(item.get("title", item.get("name", "")))]
		"ExGetExclusiveFlag": return [1.0 if exclusive else null]
		"ExCanRunToPos", "ExIsAccesibleGoalPos":
			if item.is_empty() or grid == null or args.size() < 3: return [null]
			return [1.0 if not grid.path(Vector2i(item.x, item.y), Vector2i(int(args[1]), int(args[2])), item.get("ship", false)).is_empty() else null]
		"ExCanRunToObject", "ExIsAccesibleGoalObject":
			var goal := object(args[1]) if args.size() > 1 else {}
			if item.is_empty() or goal.is_empty() or grid == null: return [null]
			return [1.0 if not grid.approach(Vector2i(item.x, item.y), goal, item.get("ship", false)).is_empty() else null]
		"ExIsNear":
			var other := object(args[1]) if args.size() > 1 else {}
			if item.is_empty() or other.is_empty(): return [null]
			return [1.0 if maxi(absi(int(item.x) - int(other.x)), absi(int(item.y) - int(other.y))) <= 1 else null]
		"ExOrientMobToPoint":
			if not item.is_empty() and args.size() > 2: event.emit({"kind": "orient_to_point", "id": item.uid, "x": float(args[1]), "y": float(args[2])})
		"ExStartEmphasisTheme":
			event.emit({"kind": name, "arguments": args.duplicate(), "theme_fade": theme_fade})
		"ExCameraScrollToObject", "ExCameraScrollToPos", "ExStopEmphasisTheme":
			event.emit({"kind": name, "arguments": args.duplicate()})
		"ExStartBackgroundTheme": ELSecondAmbience.start_theme(self, args)
		"ExStopBackgroundTheme": ELSecondAmbience.stop_theme(self)
		"ExFinishEffect": ELSecondAmbience.finish_effect(self, first)
		"ExSoundCancelFX": ELSecondAmbience.cancel_sound(self, first)
		"ExGetThemeFadeIn": return [theme_fade.x]
		"ExGetThemeFadeOut": return [theme_fade.y]
		# Both return nothing.
		"ExStartEffect": ELSecondAmbience.start_effect(self, args)
		"ExSoundBeginFX": ELSecondAmbience.start_sound(self, args)
		"ExOrientEffectByObject": ELSecondAmbience.orient_effect(self, first, args[1] if args.size() > 1 else null)
		# The shipped ExOrientEffect(name) finishes the named effect (
		# calls the ExFinishEffect routine); no script uses it.
		"ExOrientEffect": ELSecondAmbience.finish_effect(self, first)
		_:
			vm._fail("Adventure binding is not implemented: " + name)
	return []

func _artefact_valid(artefact: String) -> bool:
	if artefact.is_empty():
		vm._fail("Empty string.")
		return false
	# Generated (CustomN) templates count once any hero carries one.
	if not ELSecondArtifacts.known(self, artefact):
		vm._fail("Artefact not found: " + artefact)
		return false
	return true

func _artefact_entry(artefact: String) -> Dictionary:
	return {"name": artefact, "charges": int(map.profile.table("Artefacts").get(artefact, {}).get("MaxCharges", 0))}

## Blank artifacts are those whose spell type is BLNK ("Blank" in shipped data).
func _artefact_blank(artefact: String) -> bool:
	return str(map.profile.table("Artefacts").get(artefact, {}).get("SpellType", "")) == "BLNK"

func _fail(message: String) -> bool:
	error = message
	return false
