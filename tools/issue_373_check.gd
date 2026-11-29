extends SceneTree
## Player request #373 (first game, Remote Use): a look at a shop's spells
## from the Remote Use target prompt. The original's prompt has no right
## click (its handler only takes the list selections, OK, Cancel and
## Escape), so this is the opt-in "remote_shop_preview" option:
## - off (default): a right click on a shop in the prompt opens nothing;
## - on: it opens that laboratory's screen (or a portal's) for the hero
##   picked in the hero list, built by the same Remote Use trade (no capture,
##   wherever the hero is), with the shop's stock and prices, and nothing
##   can be bought there; Escape goes back to the prompt with its picks;
## - the cast itself still opens the shop to buy in, and Escape on that
##   shop closes the shop, not the GlobalSpells screen under it.
## Set ISSUE_373_OUT to a folder to save captures (run windowed for them).
##
##   godot --path game --script ../tools/issue_373_check.gd
var fails := 0
var out := OS.get_environment("ISSUE_373_OUT")

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func shot(name: String) -> void:
	await frames(4)
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	root.get_texture().get_image().save_png(out + "/issue373-%s.png" % name)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	await frames(2)

## A real right click on target `id` of prompt list `list`, scrolled into view.
func right_click(spells: ELGlobalSpellsView, list: int, id: int) -> void:
	var index: int = spells._targets[list].find(id)
	spells.prompt_scrolls[list] = clampi(index, 0, maxi(0, spells._targets[list].size() - ELGlobalSpellsView.VISIBLE))
	spells._refresh_prompt()
	await frames(2)
	var local := spells.prompt_cell(list, index - spells.prompt_scrolls[list]).get_center()
	# Without a window the GUI gets no pointer events: call the prompt's
	# right-click handler with the same point.
	if DisplayServer.get_name() == "headless":
		spells.prompt.right_call.call(local)
		await frames(2)
		return
	var at: Vector2 = spells.prompt.get_global_transform_with_canvas() * local
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)
		await frames(2)

func _run() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	await frames(5)
	if not view.profiles.has("el1"):
		print("SKIP: no first-game files configured")
		quit(0)
		return
	var row := {}
	var campaign := ELCampaign.new()
	if campaign.load_campaign(view.profiles.el1, "Good"):
		for scenario: Dictionary in campaign.scenarios:
			if str(scenario.get("file_name", "")).to_lower() == "mission21":
				row = scenario.duplicate()
				row.campaign = "Good"
	view.settings.values.show_tutorial = false
	view.settings.values.remote_shop_preview = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	await frames(30)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	var state := map.state
	var player := state.current_player
	var shop_id := -1
	var portal_id := -1
	for id: int in state.objects:
		var item := state.object(id)
		if not item.get("alive", false) or not item.get("visible", true): continue
		if item.type == "el1_spell_shop" and shop_id < 0: shop_id = id
		if item.type == "rune_shop" and portal_id < 0: portal_id = id
	check(shop_id >= 0, "the map has a laboratory")
	if shop_id < 0:
		quit(1)
		return
	# The caster has seen both shops (Remote Use lists explored shops only).
	for id: int in [shop_id, portal_id]:
		if id < 0: continue
		var index := ELFog._index(state, Vector2i(state.object(id).x, state.object(id).y))
		if index >= 0 and index < state.explored.size(): state.explored[index] |= ELFog.bit(player)
	var record := ELGlobalSpells.data(state, player)
	record.production = {"code": ELGlobalSpells.REMOTE_USE, "cost": 30, "spent": 30, "state": 2}
	map.open_global_spells(true)
	await frames(3)
	var spells: ELGlobalSpellsView = map.global_spells
	check(spells != null and spells.prompt.visible, "Remote Use asks for its targets")
	check(spells.has_signal("shop_requested"), "the prompt reports a right click on a shop")
	var hero_id := spells.prompt_hero()
	check(hero_id >= 0 and state.object(hero_id).owner == player, "a hero of the caster is picked")
	var shop := state.object(shop_id)
	var owner_before: int = int(shop.get("owner", -1))
	var resources_before: Dictionary = state.players[player].resources.duplicate()
	var cards_before: Array = state.object(hero_id).cards.duplicate()
	await shot("prompt")
	# Default: the original prompt; a right click on a shop does nothing.
	await right_click(spells, 1, shop_id)
	check(map.first_shop == null and spells.prompt.visible, "option off: a right click on a shop opens nothing")
	view.settings.values.remote_shop_preview = true
	await right_click(spells, 1, shop_id)
	check(map.first_shop != null, "option on: the right click opens the laboratory's screen")
	if map.first_shop != null:
		var trade := map.first_shop.trade
		check(trade.preview and trade.hero_id == hero_id and trade.shop_id == shop_id, "the screen is a preview for the picked hero")
		check(trade.stock == ELFirstSpellShop.authored_stock(state.map.profile, shop, ELFirstSpellShop.hero_color(state.map.profile, state.object(hero_id))), "it lists the shop's spells for that hero")
		check(director_shop_clear(map), "the preview is not the director's open purchase")
		check(map.first_shop.buttons.BuySpell.disabled and map.first_shop.buttons.AcceptBuy.disabled, "BuySpell and AcceptBuy are disabled")
		if not trade.stock.is_empty():
			map.first_shop.pick = 0
			map.first_shop.slot = 0
			map.first_shop.refresh()
			check(not map.first_shop.spell_price().is_empty() or trade.cards[0] == trade.stock[0], "the selected spell's price for the slot is shown")
			map.first_shop.buy()
			check(trade.pending.all(func(card: String): return card.is_empty()), "buying stages nothing")
			check(not trade.replace(0, trade.stock[0]) and not trade.commit(), "the preview trade refuses purchases")
		await shot("preview-shop")
		await key(KEY_ESCAPE)
		check(map.first_shop == null and map.global_spells != null and map.global_spells.prompt.visible, "Escape goes back to the prompt")
		check(map.global_spells.prompt_hero() == hero_id, "the prompt keeps the picked hero")
	check(int(shop.get("owner", -1)) == owner_before, "the shop's owner is unchanged")
	check(state.players[player].resources == resources_before and state.object(hero_id).cards == cards_before, "nothing was paid or changed")
	check(record.production.get("state") == 2, "the spell is still ready")
	spells = map.global_spells
	if portal_id >= 0 and spells != null:
		await right_click(spells, 1, portal_id)
		check(map.rune_shop != null and map.rune_shop.trade.preview, "a portal opens as a rune preview")
		if map.rune_shop != null:
			check(map.rune_shop.buttons.CompBuy1.disabled and map.rune_shop.buttons.CompOK.disabled, "its purchase buttons are disabled")
			var plain := ELRuneShop.new()
			check(plain.open(state, hero_id, portal_id, true) and plain._quotes == map.rune_shop.trade._quotes, "it shows the portal's own rune prices")
			map.rune_shop.buy()
			check(map.rune_shop.trade.pending.all(func(amount: int): return amount == 0), "buying a rune stages nothing")
			await shot("preview-portal")
			await key(KEY_ESCAPE)
			check(map.rune_shop == null and map.global_spells != null and map.global_spells.prompt.visible, "Escape on the portal goes back to the prompt")
	# The cast: the shop opens to buy in, as before.
	spells = map.global_spells
	if spells != null:
		var at: int = spells._targets[1].find(shop_id)
		spells.prompt_picks[1] = at
		spells._apply()
		await frames(4)
		check(map.first_shop != null and not map.first_shop.trade.preview, "casting Remote Use opens the laboratory to buy in")
		await shot("cast-shop")
		await key(KEY_ESCAPE)
		check(map.first_shop == null, "Escape closes the shop opened by the cast")
	check(int(shop.get("owner", -1)) == owner_before, "the cast does not capture the shop")
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)

func director_shop_clear(map: ELAdventureView) -> bool:
	return map.director.first_shop == null
