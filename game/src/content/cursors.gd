class_name ELCursors
extends RefCounted
## Original mouse cursors of both games: the cursor set, its frames and
## hotspots, and which cursor a screen state asks for.
##
## Contract:
## - Each game registers a fixed table of `Cursors\<name>` textures (the first
##   game 16, the second 21). A texture is a strip of square frames (frame
##   size = texture height); black (RGB 0) is transparent and every other
##   texel is opaque. Frames advance every 125 ms; each cursor keeps its own
##   frame position while another cursor is shown.
## - Hotspots are authored in 48-pixel cursor space: the scroll cursors point
##   at the edge they name, the second game's default gauntlet at (2, 0), every
##   other cursor at its top-left corner.
## - Menus and windows use the default cursor. The adventure map picks an
##   action cursor for the object or cell under the pointer. Combat (both
##   games, the same rule) shows the spell cursor over a valid target of the
##   spell or ability being aimed, the default cursor over an invalid target
##   or empty ground, and the attack cursor where a selected creature can
##   attack the enemy hero or block an attacker.

const FRAME_TIME := 0.125
## Second game: a script that has held the map this long shows the script
## camera cursor (ScriptCursorDelay, 2000 ms by default).
const SCRIPT_DELAY := 2.0

## Cursor tables in registration order: name -> hotspot.
const FIRST := [
	["default", Vector2i(0, 0)], ["attack", Vector2i(0, 0)], ["camera", Vector2i(0, 0)], ["cancel", Vector2i(0, 0)],
	["move", Vector2i(0, 0)], ["scroll_u", Vector2i(24, 0)], ["scroll_ur", Vector2i(48, 0)], ["scroll_r", Vector2i(48, 24)],
	["scroll_dr", Vector2i(48, 48)], ["scroll_d", Vector2i(24, 48)], ["scroll_dl", Vector2i(0, 48)], ["scroll_l", Vector2i(0, 24)],
	["scroll_ul", Vector2i(0, 0)], ["spell", Vector2i(0, 0)], ["use", Vector2i(0, 0)], ["wait", Vector2i(0, 0)]]
const SECOND := [
	["default", Vector2i(2, 0)], ["attack", Vector2i(0, 0)], ["camera", Vector2i(0, 0)], ["cancel", Vector2i(0, 0)],
	["move", Vector2i(0, 0)], ["scroll_u", Vector2i(24, 0)], ["scroll_ur", Vector2i(48, 0)], ["scroll_r", Vector2i(48, 24)],
	["scroll_dr", Vector2i(48, 48)], ["scroll_d", Vector2i(24, 48)], ["scroll_dl", Vector2i(0, 48)], ["scroll_l", Vector2i(0, 24)],
	["scroll_ul", Vector2i(0, 0)], ["spell", Vector2i(0, 0)], ["use", Vector2i(0, 0)], ["wait", Vector2i(0, 0)],
	["speak", Vector2i(0, 0)], ["drag", Vector2i(0, 0)], ["grap1", Vector2i(0, 0)], ["grap2", Vector2i(0, 0)],
	["script_camera", Vector2i(0, 0)]]

static func table(edition: String) -> Array:
	return SECOND if edition == "el2" else FIRST

static func names(edition: String) -> Array[String]:
	var result: Array[String] = []
	for entry: Array in table(edition): result.append(entry[0])
	return result

static func hotspot(edition: String, name: String) -> Vector2i:
	for entry: Array in table(edition):
		if entry[0] == name: return entry[1]
	return Vector2i.ZERO

## Frames of one cursor: {"frames": Array[ImageTexture], "images": Array[Image],
## "hotspot": Vector2i}, or empty when the texture is missing. Cached per
## profile, so each edition keeps its own set.
static func cursor(profile: ELProfile, name: String) -> Dictionary:
	if profile == null: return {}
	if profile.cursor_cache.has(name): return profile.cursor_cache[name]
	var entry := {}
	if names(profile.id).has(name):
		var strip := ELTexture.decode(profile.read("textures", "cursors/cursor_" + name + ".mmp"))
		# Every frame sits at the top-left of a 48-pixel cursor surface, so
		# hotspots stay in 48-pixel units whatever the frame size.
		if strip != null: entry = {"images": frames(strip), "hotspot": hotspot(profile.id, name)}
		if not entry.is_empty():
			var textures: Array[ImageTexture] = []
			for image: Image in entry.images: textures.append(ImageTexture.create_from_image(image))
			entry.frames = textures
	profile.cursor_cache[name] = entry
	return entry

## The area a cursor's frames draw on, in pixels from its hotspot: the
## union of their opaque texels. Kept in the entry.
static func reach(entry: Dictionary) -> Rect2:
	if entry.has("reach"): return entry.reach
	var area := Rect2()
	for image: Image in entry.get("images", []):
		var used := Rect2(image.get_used_rect())
		if not used.has_area(): continue
		area = used if not area.has_area() else area.merge(used)
	area.position -= Vector2(entry.get("hotspot", Vector2i.ZERO))
	entry.reach = area
	return area

## Square frames of a strip with the colour-key transparency applied.
static func frames(strip: Image) -> Array[Image]:
	var result: Array[Image] = []
	var size := strip.get_height()
	if size <= 0: return result
	for index in strip.get_width() / size:
		var frame := strip.get_region(Rect2i(index * size, 0, size, size))
		frame.convert(Image.FORMAT_RGBA8)
		var data := frame.get_data()
		for at in range(0, data.size(), 4):
			data[at + 3] = 0 if data[at] == 0 and data[at + 1] == 0 and data[at + 2] == 0 else 255
		result.append(Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data))
	return result

# --- Adventure map -----------------------------------------------------------

## Second game. `context`: hero (selected hero id or -1), picked (object id or
## -1), tile (Vector2i), on_map (pointer over the map, not a panel), in_bounds,
## modal (a window or message box is open), right_held, busy_time (seconds a
## script has held the map, < 0 when it does not), previous (current cursor).
static func second_adventure(state: ELAdventureSession, director: ELAdventureDirector, context: Dictionary) -> String:
	var busy := float(context.get("busy_time", -1.0))
	if busy >= 0.0:
		if context.get("modal", false): return "default"
		return "script_camera" if busy > SCRIPT_DELAY else str(context.get("previous", "default"))
	if context.get("modal", false) or not context.get("on_map", false): return "default"
	if context.get("right_held", false): return "grap2"
	if not context.get("in_bounds", true): return "cancel"
	var hero := state.object(int(context.get("hero", -1)))
	if hero.is_empty() or not hero.get("alive", false): hero = {}
	var picked := state.object(int(context.get("picked", -1)))
	if not picked.is_empty(): return _second_object(state, hero, picked)
	var tile: Vector2i = context.get("tile", Vector2i(-1, -1))
	if hero.is_empty(): return "default"
	if not ELFog.targetable(state, state.current_player, tile): return "cancel"
	return second_route(state, director, hero, tile)

## A free cell: reachable around hostile guard areas -> default, reachable only
## through one -> attack, unreachable -> cancel.
static func second_route(state: ELAdventureSession, director: ELAdventureDirector, hero: Dictionary, tile: Vector2i) -> String:
	if director == null or director.grid == null: return "default"
	var from := Vector2i(hero.x, hero.y)
	var ship: bool = hero.get("ship", false)
	var avoid := director.interception.hostile_cells(state, hero)
	# Ending inside a hostile guard area always meets the guard.
	if avoid.has(tile): return "attack" if not director.grid.path(from, tile, ship).is_empty() else "cancel"
	if not avoid.is_empty():
		var safe := director.grid.path(from, tile, ship, avoid)
		# path() falls back to the unrestricted route; a safe one avoids every
		# hostile cell except the destination.
		if not safe.is_empty():
			for point: Vector2i in safe.slice(1, safe.size() - 1):
				if avoid.has(point): return "attack"
			return "default"
		return "cancel"
	return "default" if not director.grid.path(from, tile, ship).is_empty() else "cancel"

static func _second_object(state: ELAdventureSession, hero: Dictionary, item: Dictionary) -> String:
	var figure: bool = item.get("type") in ["hero", "monster"]
	if hero.is_empty():
		return "default" if figure and int(item.get("owner", -1)) == state.current_player else "cancel"
	if item.uid == hero.uid: return "default"
	if figure and int(item.get("owner", -1)) == int(hero.get("owner", -2)): return "cancel"
	# A garrisoned or Fortify hero can only act on forts.
	if (hero.get("fortified", false) or int(hero.get("spell_fort", 0)) > 0) and item.get("type") != "fort": return "cancel"
	if item.get("type") == "corpse": return "use" if item.get("enabled", false) and int(hero.uid) == state.main_hero else "cancel"
	if figure:
		if state.hostile(hero, item): return "attack"
		return "speak" if item.get("enabled", true) else "cancel"
	match str(item.get("group", "")):
		"forts":
			var guard := state.object(int(item.get("garrison", -1)))
			if guard.is_empty() or guard.uid == hero.uid: return "use"
			return "attack" if state.hostile(hero, guard) else "cancel"
		"buildings":
			# The main tower restores lost experience to the main hero.
			if item.get("name") == "MainTower":
				return "use" if int(hero.uid) == state.main_hero and float(hero.get("experience_penalty", 0.0)) > 0.0 else "cancel"
			return "cancel"
		"resource_cuts", "laboratories", "factories", "artefacts": return "use"
		"global_spells": return "cancel"
		"mines", "mana_nodes": return "use" if int(item.get("owner", -1)) != int(hero.get("owner", -2)) else "cancel"
		"additional_buildings":
			if not item.get("enabled", true): return "cancel"
			if ELSecondGates.is_gate(item): return "use" if ELSecondGates.usable(hero, item) else "cancel"
			if ELSecondGates.is_warding(item): return "use" if not item.get("used", false) else "cancel"
			if ELSecondBuildings.applies(state, item): return "use" if ELSecondBuildings.usable(state, hero, item) else "cancel"
			# Nothing to use, as the original's cancel cursor shows (#155): a
			# one-way teleport's exit, and the posts that only work on the
			# battles in their reach (CombatRange, such as the life-protecting
			# statue of the Vitals' first chapter).
			if item.get("type") == "teleportreceiver": return "cancel"
			var building_class := str(state.map.profile.table("AdditionalBuildings").get(str(item.get("name", "")), {}).get("Class", ""))
			if building_class == "CombatRange": return "cancel"
			# A "Simple" building (CCustomBuilding: journals, scrolls, the
			# White Lord's portals) can be used only while its script has
			# allowed it with ExSetUsability(id, 1); the collapsed and the
			# closed portal never are (#305).
			if building_class == "Simple": return "use" if item.get("script_usable", false) else "cancel"
			return "use"
	if item.get("type") in ["teleport", "dock"]: return "use" if item.get("enabled", true) else "cancel"
	return "cancel"

## First game. `context`: hero, picked, tile, on_map, in_bounds, modal,
## local_turn (the local player may give orders now).
static func first_adventure(state: ELAdventureSession, director: ELAdventureDirector, context: Dictionary) -> String:
	if context.get("modal", false) or not context.get("on_map", false): return "default"
	if not context.get("local_turn", true) or not context.get("in_bounds", true): return "cancel"
	var hero := state.object(int(context.get("hero", -1)))
	if hero.is_empty() or not hero.get("alive", false): hero = {}
	var picked := state.object(int(context.get("picked", -1)))
	if not picked.is_empty(): return _first_object(state, hero, picked)
	var tile: Vector2i = context.get("tile", Vector2i(-1, -1))
	var player := state.current_player
	if ELFog.active(state, player) and not ELFog.explored(state, player, tile): return "cancel"
	# A cell inside a hostile guard area: the move ends in a battle.
	if not hero.is_empty() and director != null and not director.interception.enemies(state, hero, tile).is_empty(): return "attack"
	return "default"

static func _first_object(state: ELAdventureSession, hero: Dictionary, item: Dictionary) -> String:
	var player := state.current_player
	var figure: bool = item.get("type") in ["hero", "monster"]
	var own := int(item.get("owner", -1)) == player
	if hero.is_empty():
		return "default" if own and (figure or _first_building(item)) else "cancel"
	if figure:
		if int(item.get("owner", -1)) <= 0: return "attack"
		return "default" if not state.hostile(hero, item) else "attack"
	if ELFirstScenario.is_castle(item):
		if not state.hostile(hero, item): return "default"
		return "attack" if ELFirstScenario.alive(state, int(item.owner)) else "cancel"
	var group := str(item.get("group", ""))
	if group in ["mines", "mana_nodes"] and int(item.get("owner", -1)) != int(hero.owner): return "use"
	if group in ["laboratories", "factories", "forts", "resource_cuts"] or item.get("type") == "fort" or ELMapPickups.is_pickup(item): return "use"
	if group == "additional_buildings" and ELAdditionalBuildings.supported(item) and item.get("enabled", true): return "use"
	return "default" if own and _first_building(item) else "cancel"

## Owned objects of the first game that count as the player's buildings.
static func _first_building(item: Dictionary) -> bool:
	return str(item.get("group", "")) in ["buildings", "mines", "mana_nodes", "laboratories", "factories", "forts", "additional_buildings"]

# --- Combat (both games) -----------------------------------------------------

## The combat cursor over `hovered` (-1 for none). `pending` is the targeting
## in progress: {} or {"card": code} for a hand spell, {"ability": definition,
## "source": id} for an ability or artifact. Both games pick it again on every
## pointer move and click over the battlefield.
static func combat(duel: ELDuel, hovered: int, pending: Dictionary, selected: int) -> String:
	if duel == null or hovered < 0 or duel.entity(hovered).is_empty(): return "default"
	if not pending.is_empty():
		return "spell" if _valid_target(duel, hovered, pending) else "default"
	if selected < 2 or not duel.creatures.has(selected): return "default"
	if duel.phase == ELDuel.Phase.ATTACK and hovered == 1 - duel.attacker:
		if duel.creatures[selected].owner == duel.attacker and not duel.attacks.has(selected) and duel.can_attack(selected): return "attack"
	elif duel.phase == ELDuel.Phase.DEFENCE and duel.attacks.has(hovered):
		if duel.creatures[selected].owner == 1 - duel.attacker and duel.block_problem(selected, hovered).is_empty(): return "attack"
	return "default"

## The targeting in progress for `combat`: the hand card at `selection` (-1
## for none) or the ability chosen on the rail ({"source", "key", "target"}).
## `first` is the hand spell's target already chosen (-1 before it): a
## two-target spell then aims at its second target.
static func combat_pending(duel: ELDuel, selection: int, ability_selection: Dictionary, first := -1) -> Dictionary:
	if duel == null: return {}
	var hand: Array = duel.heroes[duel.active_side()].hand
	if selection >= 0 and selection < hand.size(): return {"card": hand[selection], "first": first} if first >= 2 else {"card": hand[selection]}
	if ability_selection.is_empty(): return {}
	var definition: Dictionary = {"target": ability_selection.get("target", "")}
	for item: Dictionary in duel.abilities(int(ability_selection.get("source", 0))):
		if item.get("key") == ability_selection.get("key"): definition = item
	return {"ability": definition, "source": int(ability_selection.get("source", 0)), "first": int(ability_selection.get("first", -1))}

## The second target of a two-target hand spell once `first` is chosen, by
## the rules the cast checks: Weird Exchange (swap) a creature it may
## destroy, Ether Trade (trade) another character holding an enchantment it
## may remove, Pale Revival a hero whose graveyard holds a creature it may
## return, Body Exchange (exchange) the own hero while its graveyard does.
static func second_target_valid(duel: ELDuel, card: String, first: int, hovered: int) -> bool:
	match String(ELCatalog.rule(duel.profile, card).get("effect", "")):
		"swap": return duel.swap_targets(card, first).has(hovered)
		"trade":
			if hovered == first or duel.entity(hovered).is_empty(): return false
			return (duel.entity(hovered).enchantments as Array).any(func(e: Dictionary) -> bool: return duel.dispellable(hovered, e))
		"pale_revival": return hovered < 2 and not duel.valid_grave_targets(card, hovered).is_empty()
		"exchange": return hovered == duel.active_side() and not duel.valid_grave_targets(card).is_empty()
	return duel._target_error(card, hovered).is_empty()

static func burnout_sacrifice(duel: ELDuel, id: int) -> bool:
	return duel.creatures.has(id) and duel.creatures[id].owner == duel.active_side()

static func _valid_target(duel: ELDuel, hovered: int, pending: Dictionary) -> bool:
	if pending.has("card"):
		var card := str(pending.card)
		if int(pending.get("first", -1)) >= 2: return second_target_valid(duel, card, int(pending.first), hovered)
		if not duel._target_error(card, hovered).is_empty(): return false
		# Disintegration also pays its target's printed cost: a creature the
		# hero cannot afford is no target (player report #109).
		if ELCatalog.rule(duel.profile, card).get("priced_target", false) and duel.creatures.has(hovered):
			return duel.available_mana(duel.active_side()) >= duel.cost(card) + duel.second_surcharge(card) + int(duel.profile.table("CombatSpells").get(duel.creatures[hovered].card, {}).get("Cost", 0))
		return true
	var ability: Dictionary = pending.get("ability", {})
	if ability.get("effect") == "artifact":
		return duel.artifact_choice_error(int(pending.get("source", 0)), int(ability.get("artifact", -1)), hovered).is_empty()
	# Transfer Aspects: first a creature in the Colourless Plane, then one in
	# the Ether; others are no target, as in the original.
	if ability.get("effect") == "recycle":
		var first := int(pending.get("first", -1))
		var side := int(pending.get("source", 0))
		var cost := int(ability.get("cost", 1))
		return duel.recycle_error(side, hovered, -1, cost).is_empty() if first < 0 else duel.recycle_error(side, first, hovered, cost).is_empty()
	# The sacrifice chosen, Combine aims at the creature that takes its
	# strength and Burnout at the other creature or hero it burns.
	var sacrifice := int(pending.get("first", -1))
	if sacrifice < 2 and ability.get("effect") == "burnout":
		return burnout_sacrifice(duel, hovered)
	if sacrifice >= 2 and ability.get("effect") == "combine":
		return duel.creatures.has(hovered) and duel.targetable(hovered)
	if sacrifice >= 2 and ability.get("effect") == "burnout":
		return hovered != sacrifice and not duel.entity(hovered).is_empty() and duel.targetable(hovered)
	match str(ability.get("target", "")):
		"creature":
			if not duel.creatures.has(hovered): return false
			# A creature's own ability names only the creatures its use accepts
			# (the Aviak Marksman's shot an attacking enemy, player report
			# #443), by the rules that light it up (_creature_ability_available).
			var source := int(pending.get("source", 0))
			if source < 2 or not duel.creatures.has(source): return true
			if ability.get("pale", false): return duel._pale_creature_target_error(source, ability, hovered).is_empty()
			if ELCatalog.first_ability(duel.profile, duel.creatures[source].card).get("key", "") != ability.get("key"): return true
			if not duel._first_creature_target_error(source, ability, hovered).is_empty(): return false
			return ability.get("key") != "tap_race" or duel._tap_race_price(1 - int(duel.creatures[source].owner), hovered) <= duel.available_mana(int(duel.creatures[source].owner))
		"hero": return hovered < 2
		"any", "enchantment": return true
		"grave": return hovered < 2
	return false
