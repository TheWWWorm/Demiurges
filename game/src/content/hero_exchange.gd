class_name ELHeroExchange
extends RefCounted
## First-game hero item bar shared by the HeroScreen and the ExchangeScreen
## (the original CBaseHeroScreen). A hero's bar lists
## its battle artifacts, then its global-spell scrolls. Dragging one entry onto a bar moves the item
## object itself, so charges stay with it; there is no capacity limit and no
## refusal. Opening the exchange costs nothing and issues no order.

## Bar entries in display order: {kind: "artifact"|"gs", index, item}.
static func bar(hero: Dictionary) -> Array:
	var entries: Array = []
	var artifacts: Array = hero.get("artifacts", [])
	for index in artifacts.size(): entries.append({"kind": "artifact", "index": index, "item": artifacts[index]})
	var scrolls: Array = hero.get("gs_items", [])
	for index in scrolls.size(): entries.append({"kind": "gs", "index": index, "item": scrolls[index]})
	return entries

static func count(hero: Dictionary) -> int:
	return hero.get("artifacts", []).size() + hero.get("gs_items", []).size()

static func applies(state: ELAdventureSession) -> bool:
	return state != null and state.map.profile.id == "el1"

## Ctrl+click exchange: the local player's planning turn, two
## different living heroes of the same owner within three map tiles.
static func exchange_problem(director: ELAdventureDirector, selected_id: int, target_id: int, commander := -1) -> String:
	var state := director.state
	if not applies(state): return "Heroes exchange items only in the first game."
	if (commander < 0 and not director.can_move()) or not director.movement.is_empty(): return "Heroes can exchange items only during your turn."
	var selected := state.object(selected_id)
	var target := state.object(target_id)
	if selected.is_empty() or target.is_empty() or selected.get("type") != "hero" or target.get("type") != "hero": return "Select one of your heroes, then Ctrl+click another."
	if not selected.get("alive", false) or not target.get("alive", false): return "Select one of your heroes, then Ctrl+click another."
	if selected_id == target_id: return "Ctrl+click a different hero to exchange items."
	var owner := state.current_player if commander < 0 else commander
	if int(selected.get("owner", -1)) != owner or int(target.get("owner", -1)) != owner: return "Items can be exchanged only between your own heroes."
	for hero: Dictionary in [selected, target]:
		if not hero.get("visible", false) or not hero.get("placed", true) or hero.get("fortified", false): return "That hero is unavailable."
	var at := Vector2i(selected.x, selected.y)
	var gap := (at - Vector2i(target.x, target.y)).abs()
	if maxi(gap.x, gap.y) > 3: return "Move the heroes within three tiles of each other."
	if director.grid.naval and not ELFirstNaval.interaction_mode(director.grid, at, target): return "That hero is unavailable."
	return ""

## Drag between books to swap, over a cantrip to give, or onto the
## other portrait to give to reserve. Stage both inventories before committing.
static func trade_spell(director: ELAdventureDirector, source_id: int, slot: int, target_id: int, dest: int, commander := -1) -> String:
	var problem := exchange_problem(director, source_id, target_id, commander)
	if not problem.is_empty(): return problem
	var state := director.state
	var profile := state.map.profile
	var source := state.object(source_id)
	var target := state.object(target_id)
	if slot < 0 or slot >= source.cards.size() or dest < -1 or dest >= ELSpellInventory.book_size(profile): return "That spellbook slot has changed."
	var card := str(source.cards[slot])
	var other := str(target.cards[dest]) if dest >= 0 and dest < target.cards.size() else ""
	var swap := not other.is_empty() and not ELRunes.unlimited(profile, target, other)
	var mastered: Array = ELFirstResearch.unlocked(state, int(source.owner)) if ELFirstResearch.enabled(state) else []
	var transfers := [[source, target, card]]
	if swap: transfers.append([target, source, other])
	for pair in transfers:
		var giver: Dictionary = pair[0]
		var code: String = pair[2]
		if ELRunes.unlimited(profile, giver, code): return "Cantrips cannot be traded."
		if not ELSpellInventory.allows(profile, pair[1], code): return "This hero cannot use that spell's magic color."
		if card != other and mastered.has(code) and giver.cards.count(code) + int(giver.spell_stock.get(code, 0)) <= 1:
			return "Each hero keeps one copy of each researched spell."
	var a := source.duplicate(true)
	var b := target.duplicate(true)
	if not ELRunes.restore(profile, a) or not ELRunes.restore(profile, b): return "Invalid rune inventory."
	if swap:
		a.cards[slot] = other
		b.cards[dest] = card
		var uses: int = a.rune_uses[slot]
		a.rune_uses[slot] = b.rune_uses[dest]
		b.rune_uses[dest] = uses
	else:
		if not ELSpellInventory.add(profile, b, card): return "That spell cannot be moved to reserve."
		b.rune_stock[card][-1] = a.rune_uses[slot]
		problem = ELSpellInventory.unequip(profile, a, slot)
		if not problem.is_empty(): return problem
		ELSpellInventory.remove(a, card, 1, int(a.spell_stock[card]) - 1)
		if dest >= 0:
			problem = ELSpellInventory.equip(profile, b, card, int(b.spell_stock[card]) - 1, dest)
			if not problem.is_empty(): return problem
	for pair in [[source, a], [target, b]]:
		for field in ["cards", "rune_uses", "rune_under", "spell_stock", "rune_stock"]:
			if pair[1].has(field): pair[0][field] = pair[1][field]
			else: pair[0].erase(field)
	for id in [source_id, target_id]: state.event.emit({"kind": "inventory_changed", "id": id})
	return ""

## Bar position for a drop: the slot under the cursor (absolute, scroll
## included), otherwise the front for the left half of the bar and the end
## for the right half.
static func drop_position(hero: Dictionary, slot: int, left_half: bool) -> int:
	if slot >= 0: return slot
	return 0 if left_half else count(hero)

## Moves bar entry `index` of `source` before bar position `position` of
## `target`: artifacts stay ahead of scrolls, so an artifact's
## position is clamped to the target's artifact count and a scroll's is taken
## relative to the scrolls. The source copy is erased after the insert.
static func move(source: Dictionary, index: int, target: Dictionary, position: int) -> bool:
	var entries := bar(source)
	if index < 0 or index >= entries.size() or source.is_empty() or target.is_empty(): return false
	var entry: Dictionary = entries[index]
	var key := "artifacts" if entry.kind == "artifact" else "gs_items"
	if not target.has(key): target[key] = []
	var into: Array = target[key]
	var from: Array = source[key]
	var at := mini(maxi(0, position), target.get("artifacts", []).size()) if entry.kind == "artifact" else maxi(0, position - target.get("artifacts", []).size())
	at = mini(at, into.size())
	var erase: int = entry.index
	into.insert(at, entry.item)
	if is_same(source, target) and at <= erase: erase += 1
	from.remove_at(erase)
	return true

## Bar index of an item after a move, for presentation; -1 when absent.
static func find(hero: Dictionary, item: Dictionary) -> int:
	var entries := bar(hero)
	for index in entries.size():
		if is_same(entries[index].item, item): return index
	return -1

## Applies a drag on the adventure map and announces the changed inventories.
static func transfer(state: ELAdventureSession, source_id: int, index: int, target_id: int, position: int, commander := -1) -> bool:
	var source := state.object(source_id)
	var target := state.object(target_id)
	var owner := state.current_player if commander < 0 else commander
	if not applies(state) or int(source.get("owner", -1)) != owner or int(target.get("owner", -2)) != owner: return false
	if not move(source, index, target, position): return false
	state.event.emit({"kind": "inventory_changed", "id": source_id})
	if target_id != source_id: state.event.emit({"kind": "inventory_changed", "id": target_id})
	return true

## DismissHero (0x631, CDismissHero): after confirmation the hero
## is lost through the same routine as a death; its items go with it.
static func dismiss_problem(director: ELAdventureDirector, hero_id: int, commander := -1) -> String:
	var hero := director.state.object(hero_id)
	var owner := director.state.current_player if commander < 0 else commander
	if not applies(director.state) or hero.get("type") != "hero" or not hero.get("alive", false) or int(hero.get("owner", -1)) != owner: return "This hero cannot be dismissed."
	if (commander < 0 and not director.can_move()) or not director.movement.is_empty(): return "Heroes can be dismissed only during your turn."
	return ""

static func dismiss(director: ELAdventureDirector, hero_id: int, commander := -1) -> bool:
	if not dismiss_problem(director, hero_id, commander).is_empty(): return false
	# Removed from the world rather than left as a corpse figure.
	director.state.object(hero_id).visible = false
	for actor: Dictionary in director.state.objects.values():
		var order: Dictionary = actor.get("strategy_order", {})
		if not order.is_empty() and (actor.uid == hero_id or order.get("use") == hero_id):
			actor.strategy_order = {}
			director.presentation.emit({"kind": "route", "id": actor.uid, "path": []})
	director.state._native([float(hero_id)], "ExKillHero")
	return not director.state.object(hero_id).get("alive", true)
