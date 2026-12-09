extends SceneTree
## Player report #452 (first game): the component portal's buy and return
## buttons are enabled only when they can act, as in the original:
## - CompBuy1/CompBuy2 (one rune, fill the selected spell) while the selected
##   spell takes runes and is below its maximum; the price does not matter;
## - CompBuy3 (fill every spell) always;
## - CompBack1/CompBack2 while the selected spell has runes bought in this
##   visit, CompBack3 while any spell has.
## A disabled button's face is drawn dimmed, as the original dims it; an
## enabled one keeps the panel's face. A Remote Use look keeps every purchase
## button disabled.
##
##   godot --path game --script ../tools/issues_452_check.gd
##
## Run windowed to also check the dimmed faces; set ISSUE_452_OUT to a
## folder to keep a capture of each state.
var fails := 0
var out := OS.get_environment("ISSUE_452_OUT")
const BUY := ["CompBuy1", "CompBuy2", "CompBuy3"]
const BACK := ["CompBack1", "CompBack2", "CompBack3"]

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func windowed() -> bool:
	return DisplayServer.get_name() != "headless"

func capture(name: String) -> void:
	if out.is_empty() or not windowed(): return
	await frames(4)
	root.get_texture().get_image().save_png(out + "/issue452-%s.png" % name)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is Dictionary and paths.has("el1"): await _portal()
	else: print("SKIP: no first-game files configured")
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)

## The enabled buttons, in control order.
func enabled(shop: ELRuneShopView) -> Array:
	return (BUY + BACK).filter(func(name: String): return not shop.buttons[name].disabled)

## Mean brightness of a button's tile on screen.
func brightness(shop: ELRuneShopView, name: String) -> float:
	await frames(3)
	if not windowed(): return 0.0
	var image := root.get_texture().get_image()
	var scale := Vector2(image.get_size()) / root.get_visible_rect().size
	var button: Control = shop.buttons[name]
	var rect := button.get_global_rect()
	var area := Rect2(button.get_viewport_transform() * rect.position * scale, rect.size * scale).grow(-4 * scale.x)
	var total := 0.0
	var count := 0
	for y in range(int(area.position.y), int(area.end.y)):
		for x in range(int(area.position.x), int(area.end.x)):
			var c := image.get_pixel(x, y)
			total += c.r + c.g + c.b
			count += 1
	return total / maxf(1, count)

func _portal() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	current_scene = view
	await frames(5)
	var row := {}
	var campaign := ELCampaign.new()
	if campaign.load_campaign(view.profiles.el1, "Good"):
		for scenario: Dictionary in campaign.scenarios:
			if str(scenario.get("file_name", "")).to_lower() == "mission21":
				row = scenario.duplicate()
				row.campaign = "Good"
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	await frames(30)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	var state := map.state
	var profile := state.map.profile
	var hero := state.object(map.hud.slots[0].hero)
	check(not hero.is_empty(), "the mission has a hero")
	if hero.is_empty():
		view.queue_free()
		return
	# A cantrip, a spell at its maximum and two spells that take runes.
	var cantrip := ""
	var spells: Array[String] = []
	for code: String in profile.table("CombatSpells"):
		if not ELSpellInventory.is_spell(profile, code) or profile.card_icon(code) == null: continue
		if profile.table("CombatSpells")[code].get("Rarity") == "Cantrip":
			if cantrip.is_empty(): cantrip = code
		elif spells.size() < 3: spells.append(code)
	check(not cantrip.is_empty() and spells.size() == 3, "the profile has a cantrip and three spells")
	var capacity := ELRunes.capacity(hero)
	hero.cards = [cantrip] + spells
	hero.rune_uses = [-1, capacity, 2, 2]
	hero.erase("rune_under")
	hero.spell_stock = {}
	hero.rune_stock = {}
	var shop_id := -1
	for item: Dictionary in state.objects.values():
		if item.get("type") == "rune_shop":
			shop_id = int(item.uid)
			break
	check(shop_id >= 0, "the mission has a component portal")
	var trade := ELRuneShop.new()
	if shop_id < 0 or not trade.open(state, int(hero.uid), shop_id, true):
		check(false, "the component portal opens: " + trade.error)
		view.queue_free()
		return
	map._open_rune_shop(trade)
	await frames(3)
	var shop: ELRuneShopView = map.rune_shop
	check(shop != null, "the component portal screen opens")
	if shop == null:
		view.queue_free()
		return

	# Nothing bought yet: a cantrip selected.
	shop.slot = 0
	shop.refresh()
	check(enabled(shop) == ["CompBuy3"], "a cantrip with nothing bought: only buy all for all (%s)" % [enabled(shop)])
	await capture("1-cantrip-nothing-bought")
	var dim := await brightness(shop, "CompBuy1")
	var lit := await brightness(shop, "CompBuy3")
	# A spell that takes runes, nothing bought for it.
	shop.slot = 2
	shop.refresh()
	check(enabled(shop) == ["CompBuy1", "CompBuy2", "CompBuy3"], "a spell that takes runes, nothing bought: buy one, buy all for it, buy all for all (%s)" % [enabled(shop)])
	var enabled_face := await brightness(shop, "CompBuy1")
	if windowed():
		check(dim < enabled_face * 0.8, "a disabled button's face is dimmed (%.3f against %.3f)" % [dim, enabled_face])
		check(dim < lit * 0.8, "beside an enabled one (%.3f against %.3f)" % [dim, lit])
	# A rune bought for another spell (slot 3).
	trade.change(3, 1)
	shop.slot = 0
	shop.refresh()
	check(enabled(shop) == ["CompBuy3", "CompBack3"], "case 1, a cantrip: buy all for all and return all for all (%s)" % [enabled(shop)])
	await capture("2-cantrip-rune-bought")
	shop.slot = 1
	shop.refresh()
	check(enabled(shop) == ["CompBuy3", "CompBack3"], "case 2, a spell at its maximum: buy all for all and return all for all (%s)" % [enabled(shop)])
	await capture("3-full-spell")
	shop.slot = 2
	shop.refresh()
	check(enabled(shop) == ["CompBuy1", "CompBuy2", "CompBuy3", "CompBack3"], "case 3, a spell that takes runes with none bought for it: four buttons (%s)" % [enabled(shop)])
	await capture("4-spell-none-bought")
	shop.slot = 3
	shop.refresh()
	check(enabled(shop) == BUY + BACK, "case 4, a spell with a rune bought for it: all six (%s)" % [enabled(shop)])
	await capture("5-spell-rune-bought")
	if windowed():
		var back := await brightness(shop, "CompBack1")
		check(back > dim / 0.8, "an enabled return button keeps the panel's face (%.3f against %.3f)" % [back, dim])
	# Filled to its maximum in this visit: buying stops, returning stays.
	trade.fill(3)
	shop.refresh()
	check(enabled(shop) == ["CompBuy3"] + BACK, "a spell filled in this visit: buy all for all and the three returns (%s)" % [enabled(shop)])
	# Every spell full: buy all for all stays enabled, as in the original.
	trade.fill_all()
	trade.clear()
	hero.rune_uses = [-1, capacity, capacity, capacity]
	trade.open(state, int(hero.uid), shop_id, true)
	shop.slot = 2
	shop.refresh()
	check(enabled(shop) == ["CompBuy3"], "every spell full: buy all for all stays enabled (%s)" % [enabled(shop)])
	check(trade.fill_all() and not trade.pending.any(func(amount: int): return amount > 0), "and buys nothing")
	# The price does not gate buying; only OK checks the bill.
	hero.rune_uses = [-1, capacity, 2, 2]
	trade.open(state, int(hero.uid), shop_id, true)
	var wallet: Dictionary = state.players[hero.owner].resources
	var saved := wallet.duplicate()
	for kind: String in wallet: wallet[kind] = 0
	var priced := trade.quote(2).values().any(func(value: Variant): return int(value) > 0)
	shop.slot = 2
	shop.refresh()
	check(not shop.buttons.CompBuy1.disabled and not shop.buttons.CompBuy2.disabled, "with no resources the buy buttons stay enabled")
	trade.change(2, 1)
	shop.refresh()
	if priced: check(shop.buttons.CompOK.disabled, "and OK is disabled for a bill above the stock")
	wallet.merge(saved, true)
	trade.clear()
	# A look from Remote Use buys nothing.
	trade.preview = true
	shop.refresh()
	check(enabled(shop).is_empty() and shop.buttons.CompOK.disabled, "a Remote Use look keeps every purchase button disabled (%s)" % [enabled(shop)])
	trade.preview = false
	map._close_rune_shop()
	await frames(2)
	view.queue_free()
	await frames(3)
