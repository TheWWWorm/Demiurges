extends SceneTree
## Headless checks of the rules of the Allods campaign on its own maps: the
## stand-in leader (AlChampion) through a declined, lost and won battle, runes,
## every island creature as an opponent, the difficulties, a save in the middle
## of a chapter, the hero carried into the following chapters, and the messages
## of saves whose game files are gone, the autosave "Continue" takes, the
## campaign map's refusals and the words of the maps' objects. Needs Etherlords
## II and Evil Islands.
##
##   godot --headless --path game --script ../tools/allods_campaign_state_check.gd \
##       [-- --chapter=N]    otherwise the first one with a layout and a battle
##
## Writes user://allods.json and both autosaves for a moment: give the process an own APPDATA.
const Looks := preload("res://src/allods/looks.gd")
const Rules := preload("res://src/allods/campaign_rules.gd")
const Campaign := preload("res://src/allods/campaign_profile.gd")

var checks := 0
var failures := 0
var host: ELProfile
var profile: ELAllodsCampaignProfile

func _want(label: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	printerr("FAIL %s: got %s, expected %s" % [label, got, expected])

func _initialize() -> void:
	var roots: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	host = ELProfile.new()
	if not roots is Dictionary or not host.mount("el2", str(roots.get("el2", ""))):
		print("SKIP: Etherlords II is not configured")
		return quit(0)
	profile = Campaign.of(host)
	if profile == null:
		print("SKIP: " + Campaign.problem)
		return quit(0)
	_the_runes()
	_the_armour()
	_the_original_campaigns()
	var row := _playable()
	if row < 0: print("SKIP: no chapter has a layout yet")
	else:
		_the_difficulties(row)
		var opened := _open(row, _story(row, 1))
		if not opened.is_empty():
			_the_rune_shop(opened[0])
			await _the_rune_screen(opened[0])
			_the_creatures(opened[0])
			_the_champion(opened[0], opened[1])
			_the_scripted_champion(row)
			_the_save(opened[1])
			_the_carry_over(opened[0], row)
	_the_refusals()
	_the_object_words()
	print("ALLODS CAMPAIGN STATE: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _playable() -> int:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--chapter="): return int(arg.get_slice("=", 1))
	for row in Campaign.chapters().size():
		var chapter: Dictionary = Campaign.chapters()[row]
		if not chapter.get("interlude", false) and FileAccess.file_exists(Campaign.folder.path_join("maps/%s.json" % chapter.id)): return row
	return -1

func _story(row: int, difficulty: int) -> Dictionary:
	var progress := ELSecondCampaign.new_story(difficulty)
	progress.merge({"row": row, "index": row, "played": range(row)}, true)
	return progress

## Chapter `row` begun with `progress`, once its opening is over.
func _open(row: int, progress: Dictionary) -> Array:
	_want("a story progress is valid", ELSecondCampaign.valid(progress))
	var scenario := ELSecondCampaign.chapter(profile, _story(row, 1))
	var map := ELAdventureMap.new()
	if not map.load_map(profile, str(scenario.get("file_name", ""))):
		_want("chapter %d opens" % row, map.error, "")
		return []
	var state := ELAdventureSession.new()
	var started := state.start(map, int(progress.difficulty), 212, str(scenario.script), 1, true)
	_want("chapter %d starts" % row, state.error, "")
	if not started: return []
	_want("its progress is taken", ELSecondCampaign.start_chapter(state, progress), "")
	var director := ELAdventureDirector.new()
	if not director.build(state): return []
	_settle(director)
	return [state, director]

func _settle(director: ELAdventureDirector) -> void:
	for frame in 4000:
		director.advance(0.05)
		if not director.dialogue.is_empty(): director.acknowledge("OK")
		elif director.encounter != null: break
		elif frame > 40 and director.can_move() and director.movement.is_empty(): break
	_want("no script error", str(director.state.error) + str(director.error), "")

# --- Runes --------------------------------------------------------------------

func _the_runes() -> void:
	var hero := {"cards": ["IS01", "IS01", "IC07"], "recipes": [], "formulas": []}
	for i in 3: _want("take rune %d" % i, Rules.learn(profile, hero, "IREF"))
	_want("each is a stone of its own", hero.recipes, ["IREF", "IREF", "IREF"])
	_want("one on each card, a creature too", ELAllodsProfile.sockets(hero.formulas, hero.cards).map(ELAllodsRunes.kind), ["IREF", "IREF", "IREF"])
	Rules.learn(profile, hero, "IRFI")
	_want("one that fits none waits", [hero.recipes.count("IRFI"), hero.formulas.size()], [1, 3])
	_want("an unknown rune", Rules.learn(profile, hero, "IR99"), false)
	_want("the hero is valid", Rules.valid_hero(profile, hero))
	_want("a rune waits for its spell", ELAllodsProfile.fitting(["IS01+EF", "IC07+EF"], ["IC07"]), ["IC07+EF"])
	hero.formulas = ["IC07+RA"]
	_want("a rune on a card must be owned", Rules.valid_hero(profile, hero), false)
	hero.formulas = ["IS01+EF", "IS01+EF", "IC07+EF", "IC07+EF"]
	_want("and as often as it stands", Rules.valid_hero(profile, hero), false)
	_want("two runes on two copies", ELAllodsProfile.sockets(["IS01+EF", "IS01+TG"], ["IS01", "IS01"]), ["IS01+EF", "IS01+TG"])
	_want("only one on one", ELAllodsProfile.fitting(["IS01+EF", "IS01+TG"], ["IS01"]), ["IS01+EF"])
	# A save from before the runes became general.
	hero = {"cards": ["IS01", "IS02", "IC07"], "recipes": ["IR01", "IR03", "IR03"], "formulas": ["IR01", "IR03"]}
	hero.spell_stock = {}
	Rules.free_runes(profile, hero)
	_want("a former hero is valid", Rules.valid_hero(profile, hero))
	_want("his runes stand where they stood", ELAllodsProfile.sockets(ELAllodsProfile.fitting(hero.formulas, hero.cards), hero.cards), ["IS01+EF", "IS02+AR", ""])
	Rules.learn(profile, hero, "IRRA")
	_want("he learns on", [hero.recipes.map(ELAllodsRunes.kind_of), hero.formulas.size()], [["IREF", "IRAR", "IRAR", "IRRA"], 3])

## Zak's four looks by level: each a figure, skin and portrait of its own.
func _the_armour() -> void:
	var first: String = Campaign.shape_of("D00")
	var seen := {}
	for level: int in [1, 4, 8, 12]:
		var hero := {"shape": first, "level": level}
		var worn := ELHeroLooks.worn(profile, hero)
		var row: Dictionary = profile.table("Shapes").get(worn, {})
		_want("the look of level %d" % level, worn, first if level == 1 else "%s-%d" % [first, level / 4 + 1])
		_want("its figure", profile.models.has(str(row.get("Model", "")).to_lower()))
		var plain: Dictionary = profile.table("Shapes")[first]
		for field: String in ["SndDir", "SndAdvDir", "Blood", "AttackSndType", "FigureScale"]: _want("%s of %s" % [field, worn], row.get(field), plain.get(field))
		seen["%s/%s" % [row.get("Model"), row.get("Face")]] = true
	_want("four different looks", seen.size(), 4)
	# An armour without gloves has no hands of its own.
	var bodies := ELArchive.from_bytes(profile.packs.EI.figures.read("unhuma.mod"))
	for outfit: String in Looks.ACTORS:
		if not outfit.begins_with("D00"): continue
		for pair: String in Looks.ACTORS[outfit].parts.split(" "):
			var part := pair.get_slice("=", 1) if "=" in pair else pair
			_want("%s wears %s" % [outfit, part], bodies.has(part))

## A shop forges the runes of the spells it sells or the hero owns, until he
## has them; they never enter its saved stock.
func _the_rune_shop(state: ELAdventureSession) -> void:
	var hero := state.object(state.main_hero)
	var shops := state.objects.keys().filter(func(id: int) -> bool: return state.object(id).type == "spell_shop")
	if shops.is_empty(): return
	var before := [hero.get("recipes", []).duplicate(), hero.get("formulas", []).duplicate(), state.players[hero.owner].resources.duplicate()]
	for kind: String in state.players[hero.owner].resources: state.players[hero.owner].resources[kind] = 500
	var shop := state.object(shops[0])
	var stock: Array = shop.shop_stock.duplicate()
	var place := [shop.get("alive"), shop.get("enabled"), hero.x, hero.y]
	shop.merge({"alive": true, "enabled": true}, true)
	var trade := ELSpellShop.new()
	if not trade.open(state, state.main_hero, shops[0]):
		print("NOTE: the shop did not open: ", trade.error)
		return
	_want("the shop has runes", trade.runes.is_empty(), false)
	var screen := ELSecondSpellShop.new()
	screen.open(trade)
	var code: String = trade.runes[0]
	screen.click_shop(screen.shop.find_custom(func(entry: Dictionary) -> bool: return entry.card == code))
	screen.click_deck(3)
	_want("a rune goes to the bag, not into the deck", [screen.bag.back().card, screen.deck[3].card], [code, hero.cards[3]])
	# Runes of a kind share one cell, and a click moves one of them.
	var cells := func(list: Array) -> Array:
		return list.filter(func(entry: Dictionary) -> bool: return ELAllodsRunes.is_kind(entry.card)).map(func(entry: Dictionary) -> Array: return [entry.card, entry.count])
	var on_sale := {}
	for rune: String in trade.runes: on_sale[rune] = trade.runes.count(rune)
	var place_of := func(list: Array) -> int: return list.find_custom(func(entry: Dictionary) -> bool: return entry.card == code)
	_want("one cell for a kind", [cells.call(screen.bag), cells.call(screen.shop).size(), place_of.call(screen.shop) >= 0],
		[[[code, 1]], on_sale.size() - int(on_sale[code] == 1), on_sale[code] > 1])
	var price := screen.bill()
	if on_sale[code] > 1:
		screen.click_shop(place_of.call(screen.shop))
		screen.click_bag(-1)
		_want("a second one lies with the first", [cells.call(screen.bag), screen.bill()], [[[code, 2]], _times(price, 2)])
		screen.click_bag(place_of.call(screen.bag))
		screen.click_shop(-1)
		_want("and one goes back", [cells.call(screen.bag), screen.bill()], [[[code, 1]], price])
	var had: int = hero.recipes.count(code)
	_want("the trade closes", screen.accept(), "")
	_want("the rune is learned", hero.recipes.count(code), had + 1)
	_want("the shop's stock is what it was", [shop.shop_stock, hero.spell_stock.has(code)], [stock, false])
	hero.recipes.resize(16)
	hero.recipes.fill(code)
	_want("several of each kind he has found, however many he has", Rules.runes_for_sale(state, hero, shop), [code, code, code, code])
	_the_rune_in_the_book(state, hero, shops[0])
	shop.merge({"alive": place[0], "enabled": place[1]}, true)
	hero.merge({"recipes": before[0], "formulas": before[1]}, true)
	state.players[hero.owner].resources = before[2]

func _times(price: Dictionary, n: int) -> Dictionary:
	var result := {}
	for kind: String in price: result[kind] = int(price[kind]) * n
	return result

## "Edit runes" on the hero's screen: by click, by drag, kept or dropped.
func _the_rune_screen(state: ELAdventureSession) -> void:
	var hero := state.object(state.main_hero)
	var before := [hero.cards.duplicate(), hero.recipes.duplicate(), hero.formulas.duplicate(), hero.spell_stock.duplicate()]
	hero.cards.assign(["IS01", "IC01", "IS02", "IS02", "IS02", "IS02", "IC01", "IC01", "IC01", "IC02", "IC02", "IC02", "IC02", "IC07", "IC07", "IC07"])
	hero.recipes = ["IREF", "IRTG", "IRAR", "IRAR", "IRFI"]
	hero.formulas = ["IS01+EF", "IS02+AR"]
	var own: Array = hero.recipes.duplicate()
	var hud := ELSecondAdventureHud.new()
	hud.size = Vector2(1024, 768)
	root.add_child(hud)
	if not hud.build(state):
		_want("the map's panels", false)
		return
	var view := ELSecondInventoryView.make(hud)
	root.add_child(view)
	view.build(state, state.main_hero)
	await process_frame
	view._layout()
	_want("the button and the count", [view.runes.button.is_visible_in_tree(), view.runes.count.text.count("2"), view.runes.count.text.count("5")], [true, 1, 1])
	_want("the stones on the hero's screen", range(4).map(func(slot: int) -> String: return view.runes.rune_on(slot)), ["IS01+EF", "", "IS02+AR", ""])
	view.runes.button.pressed.emit()
	var screen: ELAllodsRuneScreen = view.runes.screen
	_want("it opens", screen != null)
	if screen == null: return
	var key := func(on: ELAllodsRuneScreen, code: Key) -> void:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = true
		on._unhandled_key_input(event)
	var stand := func() -> Array: return screen.placed.slice(0, 6)
	var stone := func(code: String) -> Vector2: return screen.rune_rect(screen.kinds.find(code)).get_center()
	var card := func(slot: int) -> Vector2: return screen.deck_rect(slot).get_center()
	_want("nothing beside the panel reaches the hero's screen", [screen.mouse_filter, screen.size, screen.get_index() > view.runes.button.get_index()], [Control.MOUSE_FILTER_STOP, view.canvas.size, true])
	var window := root.size
	root.size = Vector2i(1920, 1080)
	view._layout()
	screen.layout()
	var pixels := screen._sharp / screen._board.scale.x
	_want("a small panel in the middle", [(screen._board.position + screen._board.size * screen._board.scale * 0.5).distance_to(view.canvas.size * 0.5) < 2.0, screen._board.scale.x < 1.0, is_equal_approx(screen._sharp, maxf(1.0, pixels / 2.0))], [true, true, true])
	var fingers := ELTouchInput.enabled
	ELTouchInput.enabled = true
	screen.layout()
	_want("the whole panel for a finger", [screen._board.scale, screen._board.position.distance_to(view._offset) < 1.0], [Vector2.ONE, true])
	ELTouchInput.enabled = fingers
	root.size = window
	view._layout()
	screen.layout()
	_want("the runes as they stand", stand.call(), ["IS01+EF", "", "IS02+AR", "", "", ""])
	_want("how many are free", screen.kinds.map(func(code: String) -> int: return screen.left(code)), [0, 1, 1, 0, 1, 0, 0])
	_press(screen, stone.call("IRAR"))
	_want("a click on a rune lights its cards", [screen.lit_rune(), screen.refusal(3, "IRAR"), screen.refusal(1, "IRAR").is_empty()], ["IRAR", "", false])
	_press(screen, card.call(1))
	_want("it stays off a card it cannot change", [stand.call()[1], screen.picked, screen._labels.line.text.is_empty()], ["", "IRAR", false])
	_press(screen, card.call(3))
	_want("a click on a card puts it there, and the last one is no longer ready", [stand.call(), screen.picked], [["IS01+EF", "", "IS02+AR", "IS02+AR", "", ""], ""])
	_press(screen, stone.call("IRAR"))
	_want("none is left", [screen.picked, screen.left("IRAR"), screen._labels.line.text.is_empty()], ["", 0, false])
	_press(screen, stone.call("IRDU"))
	_want("one he does not have", [screen.picked, screen._labels.line.text.is_empty()], ["", false])
	_press(screen, stone.call("IRTG"))
	_press(screen, card.call(0))
	_want("another rune joins the first", [stand.call()[0], screen.left("IREF"), screen.left("IRTG")], ["IS01+EF+TG", 0, 0])
	_press(screen, screen.socket_rect(5).get_center())
	_want("an empty place of the ring does nothing", stand.call()[0], "IS01+EF+TG")
	_press(screen, screen.socket_rect(1).get_center())
	_want("the ring gives back the one that was clicked", [stand.call()[0], screen.left("IRTG")], ["IS01+EF", 1])
	_press(screen, screen.socket_rect(0).get_center())
	_want("and the last one", [stand.call()[0], screen.left("IREF")], ["", 1])
	_press(screen, card.call(3), card.call(5))
	_want("dragged to another copy", stand.call(), ["", "", "IS02+AR", "", "", "IS02+AR"])
	_press(screen, stone.call("IREF"), card.call(1))
	_want("and onto a creature", [stand.call()[1], screen.left("IREF")], ["IC01+EF", 0])
	_press(screen, card.call(1), card.call(0))
	_want("from one spell to another", stand.call(), ["IS01+EF", "", "IS02+AR", "", "", "IS02+AR"])
	_press(screen, card.call(5), card.call(1))
	_want("not where it cannot be used", stand.call(), ["IS01+EF", "", "IS02+AR", "", "", "IS02+AR"])
	_press(screen, card.call(2), stone.call("IRFI"))
	_want("and back to the list", stand.call(), ["IS01+EF", "", "", "", "", "IS02+AR"])
	_press(screen, card.call(0), Vector2(5, 590))
	_want("let go outside it returns", stand.call()[0], "IS01+EF")
	_press(screen, stone.call("IRTG"))
	key.call(screen, KEY_ESCAPE)
	_want("Esc puts a waiting rune back first", [view.runes.opened(), screen.picked], [true, ""])
	key.call(screen, KEY_ESCAPE)
	_want("Esc closes only this and keeps nothing", [view.runes.opened(), view.runes.formulas], [false, ["IS01+EF", "IS02+AR"]])
	view.runes.open()
	screen = view.runes.screen
	screen.take_off(0)
	screen.put(3, "IRAR")
	key.call(screen, KEY_ENTER)
	_want("OK hands them to the hero's screen", [view.runes.opened(), view.runes.formulas, hero.formulas], [false, ["IS02+AR", "IS02+AR"], ["IS01+EF", "IS02+AR"]])
	view.accept()
	_want("whose OK keeps them", hero.formulas, ["IS02+AR", "IS02+AR"])
	_want("the hero is valid", Rules.valid_hero(profile, hero))
	_want("taking off loses nothing", hero.recipes, own)
	# Many on one card.
	hero.recipes = ["IREF", "IREF", "IREF", "IREF", "IREF", "IRTG", "IRTG", "IRTG", "IREN", "IRDU"]
	hero.formulas = ["IC30+EF"]
	view.runes.formulas.assign(hero.formulas)
	view.runes.open()
	screen = view.runes.screen
	stand = func() -> Array: return screen.placed.slice(0, 6)
	_want("a rune whose card is not in the deck is free", screen.left("IREF"), 5)
	_press(screen, card.call(0))
	_press(screen, stone.call("IREF"))
	for n in 3: _press(screen, card.call(0))
	_want("a clicked rune stays ready while there are more", [stand.call()[0], screen.picked], ["IS01+EF+EF+EF", "IREF"])
	screen.pick("IREF")
	for code: String in ["IREF", "IRTG", "IRTG", "IRTG", "IREN"]: _press(screen, stone.call(code), screen.socket_rect(7).get_center())
	_want("eight stand on it", [stand.call()[0], screen.left("IREF")], ["IS01+EF+EF+EF+EF+TG+TG+TG+EN", 1])
	_press(screen, stone.call("IREF"), card.call(0))
	_want("and no ninth", [ELAllodsRunes.kinds(stand.call()[0]).size(), screen.left("IREF")], [8, 1])
	_press(screen, screen.socket_rect(4).get_center(), Vector2(5, 590))
	_want("one let go outside returns", stand.call()[0], "IS01+EF+EF+EF+EF+TG+TG+TG+EN")
	_press(screen, screen.socket_rect(4).get_center(), card.call(1))
	_want("nor does it go where it cannot be used", [stand.call()[0], stand.call()[1]], ["IS01+EF+EF+EF+EF+TG+TG+TG+EN", ""])
	_press(screen, screen.socket_rect(0).get_center(), card.call(1))
	_want("one dragged to another card", [stand.call()[0], stand.call()[1]], ["IS01+EF+EF+EF+TG+TG+TG+EN", "IC01+EF"])
	key.call(screen, KEY_ENTER)
	view.accept()
	_want("all are kept", hero.formulas, ["IS01+EF+EF+EF+TG+TG+TG+EN", "IC01+EF", "IC30+EF"])
	_want("the count is of stones", ELAllodsProfile.stones(ELAllodsProfile.sockets(view.runes.formulas, hero.cards)).size(), 8)
	_want("and the hero is valid", Rules.valid_hero(profile, hero))
	view.queue_free()
	hud.queue_free()
	hero.cards.assign(before[0])
	hero.merge({"recipes": before[1], "formulas": before[2], "spell_stock": before[3]}, true)

## A click at a point of the panel, or a drag from there `to` another one.
func _press(screen: ELAllodsRuneScreen, at: Vector2, to := Vector2.INF) -> void:
	for step: Array in [[true, at], [false, at if to == Vector2.INF else to]]:
		if not step[0] and to != Vector2.INF:
			for part in [0.5, 1.0]:
				var move := InputEventMouseMotion.new()
				move.button_mask = MOUSE_BUTTON_MASK_LEFT
				move.position = at.lerp(to, part)
				screen.surface_input(move)
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = step[0]
		event.position = step[1]
		screen.surface_input(event)

## Whatever way a rune takes towards the book, it is learnt and the book stays
## one for battle.
func _the_rune_in_the_book(state: ELAdventureSession, hero: Dictionary, shop: int) -> void:
	var profile: Campaign = state.map.profile
	var at := func(trade: ELSpellShop, zone: String, card: String) -> int:
		return trade.zones[zone].find_custom(func(entry: Dictionary) -> bool: return entry.card == card)
	var fit := func() -> bool: return profile.matches({"faction": "Allods", "cards": hero.cards, "formulas": hero.formulas})
	var found: Array = ["IREF", "IRRA"]
	hero.merge({"recipes": found.duplicate(), "formulas": []}, true)
	var book: Array = hero.cards.duplicate()
	var stock: Dictionary = hero.spell_stock.duplicate()
	var money: Dictionary = state.players[hero.owner].resources
	for kind: String in money: money[kind] = 5000
	var trade := ELSpellShop.new()
	trade.open(state, state.main_hero, shop)
	var codes: Array = []
	for code: String in trade.runes:
		if not codes.has(code) and codes.size() < 2: codes.append(code)
	for code: String in codes: _want("a rune for the book is taken", trade.move("shop", at.call(trade, "shop", code), "book"))
	_want("it takes no place there", [trade.zones.book.size(), at.call(trade, "book", codes[0])], [16, -1])
	var cost := trade.bill()
	var prices := codes.map(func(code: String) -> Dictionary: return trade.quote({"card": code, "origin": "shop"}))
	var both := {}
	for kind: String in cost: both[kind] = int(prices[0][kind]) + int(prices[1][kind])
	_want("the bill is the runes'", cost, both)
	_want("from the reserve it stays there", trade.move("reserve", at.call(trade, "reserve", codes[0]), "book"), false)
	_want("the reserve has it still", at.call(trade, "reserve", codes[0]) >= 0)
	trade.move("reserve", at.call(trade, "reserve", codes[0]), "shop")
	_want("given back it costs nothing", trade.bill(), prices[1])
	_want("cancel", trade.cancel())
	_want("cancel changes nothing", [hero.cards, hero.spell_stock, hero.recipes, money.values().max()], [book, stock, found, 5000])
	trade = ELSpellShop.new()
	trade.open(state, state.main_hero, shop)
	for code: String in codes: trade.move("shop", at.call(trade, "shop", code), "book")
	# A spell of the shop goes into the book in the same trade.
	var spell := ""
	for entry: Dictionary in trade.zones.shop:
		if not ELAllodsRunes.is_rune(entry.card) and book.count(entry.card) < 3: spell = entry.card
	if not spell.is_empty():
		trade.move("book", 15, "reserve")
		_want("a spell with the runes", trade.move("shop", at.call(trade, "shop", spell), "book"))
	_want("the trade closes with them", trade.commit())
	_want("both are learnt", codes.all(func(code: String) -> bool: return hero.recipes.count(code) == 2))
	_want("the book is one for battle", [hero.cards.size(), fit.call()], [16, true])
	_want("no rune among the spells", hero.spell_stock.keys().any(func(card: String) -> bool: return ELAllodsRunes.is_rune(card)), false)
	# A trade that holds a rune in the book all the same is refused.
	hero.merge({"recipes": found.duplicate(), "formulas": []}, true)
	trade = ELSpellShop.new()
	trade.open(state, state.main_hero, shop)
	trade.zones.book[0] = {"card": codes[0], "origin": "shop", "count": 1}
	_want("never written into the book", [trade.commit(), hero.cards.has(codes[0])], [false, false])
	# Rewards of a script.
	state._native([float(hero.uid), codes[0]], "ExAddSpell")
	_want("a rune given as a spell is learnt", [hero.recipes.count(codes[0]) == 2, hero.spell_stock.has(codes[0])], [true, false])
	_want("nor for a duel deck", ELDuelCosts.spell_allowed(profile, codes[0], ELAllodsProfile.COLOR, 5), false)
	_want("a rune is no spell for the book", ELSpellInventory.is_spell(profile, codes[0]), false)
	# What he sets out with, and the one word on it.
	hero.merge({"recipes": [], "formulas": []}, true)
	state.set_variable(Rules.RUNES_TOLD, null)
	Rules.outfit(state)
	_want("Zak's own runes", hero.recipes, ELAllodsProfile.stones(ELAllodsData.BOOKS.D00.recipes))
	_want("eight of at least four kinds, two on one card", [hero.recipes.size(), hero.formulas.size() < 8, ELAllodsRunes.KINDS.keys().filter(hero.recipes.has).size() >= 4], [8, true, true])
	hero.recipes = [codes[0]]
	var boxes: Array = []
	var hear := func(data: Dictionary) -> void:
		if data.kind == "message_box": boxes.append(data.box)
	state.event.connect(hear)
	Rules.native(state, "AlRunes", [])
	Rules.native(state, "AlRunes", [])
	Rules.take_runes(state, hero, [codes[1]])
	state.event.disconnect(hear)
	# The second word is on the first rune that finds no card.
	var waits: bool = ELAllodsProfile.fitting(hero.formulas, hero.cards).size() < hero.recipes.size()
	_want("the runes are shown and explained once", boxes, ["loot", "message", "message"] if waits else ["loot", "message"])
	# A save from before.
	hero.merge({"recipes": [], "formulas": []}, true)
	hero.cards.assign(book)
	hero.cards[4] = codes[0]
	hero.spell_stock[codes[1]] = 1
	_want("such a book is refused", fit.call(), false)
	var codec := ELAdventureSave.new()
	var director := ELAdventureDirector.new()
	director.build(state)
	var loaded := codec.decode(JSON.parse_string(JSON.stringify(codec.encode(director, {}), "", true, true)), {"el2": profile})
	_want("a save of it loads", loaded.is_empty(), false)
	if not loaded.is_empty():
		var again: Dictionary = loaded.state.object(state.main_hero)
		_want("and is put right", [again.cards.size(), profile.matches({"faction": "Allods", "cards": again.cards, "formulas": again.formulas}), codes.all(func(code: String) -> bool: return again.recipes.has(code))], [16, true, true])
		loaded.state.close()
	Rules.free_runes(profile, hero)
	_want("it is put right", [fit.call(), hero.cards.size(), codes.all(func(code: String) -> bool: return hero.recipes.has(code)), hero.spell_stock.has(codes[1])], [true, 16, true, false])
	hero.cards.assign(book)
	hero.spell_stock = stock

## The original campaigns must not see any of this.
func _the_original_campaigns() -> void:
	_want("the game's own maps", host.file("Maps/%s.map" % Campaign.map_id(Campaign.chapters()[0])), "")
	_want("the game's own shapes", host.table("Shapes").has(Campaign.shape_of("D00")), false)
	_want("a stock chapter is not the story's", Campaign.plays({"campaign": "Green"}), false)
	_want("a stock chapter keeps its games", Campaign.profiles_for({"el2": host}, {"campaign": "Green"}).el2 == host)
	_want("a stock save is never refused", Campaign.refusal({"el2": host}, {"campaign": "Green"}), "")
	_want("its own autosave", ELSecondCampaign.autosave(Campaign.CAMPAIGN) != ELSecondCampaign.autosave("Green"))

# --- Battles ------------------------------------------------------------------

func _foes(state: ELAdventureSession) -> Array:
	return state.objects.keys().map(func(id: int) -> Dictionary: return state.object(id)).filter(func(item: Dictionary) -> bool:
		return item.type == "monster" and item.alive and state.hostile(state.object(state.main_hero), item))

## "easy", "normal" and "hard" of a layout are the player's difficulty.
func _the_difficulties(row: int) -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Campaign.folder.path_join("maps/%s.json" % Campaign.chapters()[row].id)))
	for difficulty in 3:
		var opened := _open(row, _story(row, difficulty))
		if opened.is_empty(): return
		var state: ELAdventureSession = opened[0]
		_want("the session's difficulty", state.difficulty, difficulty)
		for actor: Dictionary in layout.actors:
			var mob: Dictionary = layout.mobs[actor.mob]
			var wanted := mob.merged(mob.get(["easy", "normal", "hard"][difficulty], {}), true)
			var item := state.object(int(state.vm.globals.get(actor.get("name", ""), -1.0)))
			if item.is_empty() or int(item.uid) == state.main_hero: continue
			var cards := {}
			for card: String in item.cards: cards[card] = float(cards.get(card, 0) + 1)
			_want("%s of %s on difficulty %d" % ["life", actor.name, difficulty], int(item.health), int(wanted.get("hp", 10)))
			_want("%s of %s on difficulty %d" % ["deck", actor.name, difficulty], cards, wanted.get("deck", {}))

func _the_creatures(state: ELAdventureSession) -> void:
	var foe: Dictionary = _foes(state)[0]
	var usual := str(foe.shape)
	for code: String in ELAllodsData.CARDS:
		if not profile.table("Shapes").has(Campaign.shape_of(code)): continue
		foe.shape = Campaign.shape_of(code)
		var encounter := ELAdventureEncounter.new()
		_want("a battle against " + code, encounter.prepare(state, state.main_hero, foe.uid))
		_want("its rules", encounter.battle is ELAllodsDuel)
		_want("its face", profile.portrait(int(profile.table("Shapes")[foe.shape].Face)) != null)
	foe.shape = usual

func _own(hero: Dictionary) -> Array:
	return [hero.cards.duplicate(), hero.spell_stock.duplicate(), hero.skills.duplicate(), hero.get("recipes", []).duplicate(), hero.get("formulas", []).duplicate(), hero.shape]

func _side(encounter: ELAdventureEncounter) -> Dictionary:
	return encounter.battle.setup.players[encounter.player_side()]

func _begin(director: ELAdventureDirector, foe: int) -> void:
	director.encounter = ELAdventureEncounter.new()
	_want("a battle begins", director.encounter.prepare(director.state, director.state.main_hero, foe))

func _end(director: ELAdventureDirector, won: bool) -> void:
	var battle := director.encounter.battle
	var mine := director.encounter.player_side()
	battle.heroes[1 - mine if won else mine].health = 0
	battle._check_winner()
	_want("the battle ends", director.finish_encounter())
	_want("no script error", str(director.state.error) + str(director.error), "")

func _the_champion(state: ELAdventureSession, director: ELAdventureDirector) -> void:
	var foes := _foes(state)
	var foe: Dictionary = foes[0]
	var zak := state.object(state.main_hero)
	var before := _own(zak)
	_want("no such leader", Rules.native(state, "AlChampion", ["D77"]), [null])
	_want("the champion", Rules.native(state, "AlChampion", ["D03"]), [1.0])
	_begin(director, foe.uid)
	var side := _side(director.encounter)
	_want("he fights", [side.get("champion"), side.shape], ["D03", Campaign.shape_of("D03")])
	_want("with his own book", side.cards != zak.cards)
	_want("at a higher level", int(side.level), mini(int(zak.level) + Rules.CHAMPION_LEAD, ELHeroProgression.MAX_LEVEL))
	var kept: Variant = JSON.parse_string(JSON.stringify({"format": "etherlords-duel", "version": 1, "state": director.encounter.battle.snapshot()}, "", true, true))
	var copy := ELAdventureEncounter.new_battle(profile)
	_want("the saved battle opens", copy.restore(profile, kept))
	_want("with him in it", Rules.champion_of(copy, director.encounter.player_side()), "D03")
	_want("declined", director.decline_encounter())
	_want("he still waits", state.variables.values.get(Rules.CHAMPION), "D03")
	for won: bool in [false, true]:
		Rules.native(state, "AlChampion", ["D03"])
		_begin(director, foe.uid)
		_end(director, won)
		_want("he leaves after a battle", state.variables.values.get(Rules.CHAMPION), null)
		_want("Zak's own things after it", _own(zak), before)
	if foes.size() > 2:
		Rules.native(state, "AlChampion", ["D03", float(foes[1].uid)])
		_begin(director, foes[2].uid)
		_want("another battle is Zak's", [_side(director.encounter).get("champion"), _side(director.encounter).cards], [null, zak.cards])
		_want("the champion still waits", state.variables.values.get(Rules.CHAMPION), "D03")
		director.decline_encounter()
		_begin(director, foes[1].uid)
		_want("his rival is his", _side(director.encounter).get("champion"), "D03")
		_end(director, true)
		_want("both are forgotten", [state.variables.values.get(Rules.CHAMPION), state.variables.values.get(Rules.RIVAL)], [null, null])

## The same through the chapter's own script: a lost duel can be repeated by
## the champion, and nobody else ever meets him.
func _the_scripted_champion(row: int) -> void:
	var opened := _open(row, _story(row, 1))
	var state: ELAdventureSession = opened[0]
	var director: ELAdventureDirector = opened[1]
	var rival := state.object(int(state.vm.globals.get("STOCKTAKER", -1.0)))
	if rival.is_empty() or not state.vm.has_function("Champion"): return
	var zak := state.object(state.main_hero)
	# As if the talk before the duel were over.
	for name: String in ["Hunter", "Babur", "Naya", "Bridge", "Pass", "Wagon", "Stocktaker"]: state.vm.globals.S.values[name] = 1.0
	state.vm.invoke("Champion", ["D03", float(rival.uid)])
	var place := Vector2i(-1, -1)
	for x in range(-4, 5):
		for y in range(-4, 5):
			var at := Vector2i(int(rival.x) + x, int(rival.y) + y)
			if maxi(absi(x), absi(y)) == 4 and director.grid.passability(at) == 1 and director.grid.approach(at, rival).size() in [3, 4]: place = at
	_want("there is a way to the rival", place.x > 0)
	for time in 3:
		_settle(director)
		zak.x = place.x
		zak.y = place.y
		zak.ap = 9
		state.hook("Hook_OnStep")
		director.request_move(state.main_hero, Vector2i(int(rival.x), int(rival.y)), rival.uid)
		_settle(director)
		_want("attempt %d is a battle" % (time + 1), director.encounter != null)
		if director.encounter == null: return
		_want("attempt %d is Babur's" % (time + 1), [_side(director.encounter).get("champion"), director.encounter.opponent_id], ["D03", rival.uid])
		if time < 2: _end(director, false)
		_want("Zak lives", [zak.alive, state.outcome], [true, ""])
		for guard: Dictionary in _foes(state):
			var other := ELAdventureEncounter.new()
			if other.prepare(state, state.main_hero, guard.uid) and _side(other).has("champion"): _want("%s meets Zak" % guard.name, "champion", "Zak")
	_end(director, true)
	_want("won", state.vm.globals.S.values.get("Won"), 1.0)
	_want("no champion waits", [state.vm.globals.D.values.get("Code"), state.variables.values.get(Rules.CHAMPION)], ["", null])

# --- Saves --------------------------------------------------------------------

func _table(state: ELAdventureSession, name: String) -> Dictionary:
	var value: Variant = state.vm.globals.get(name)
	return value.values.duplicate(true) if value is Object and "values" in value else {}

func _seen(state: ELAdventureSession) -> Dictionary:
	var result := {}
	for id: int in state.objects:
		var item := state.object(id)
		result[id] = [item.get("visible"), item.get("alive"), item.get("enabled"), int(item.get("x", -1)), int(item.get("y", -1))]
	return result

func _the_save(director: ELAdventureDirector) -> void:
	var state := director.state
	_settle(director)
	if director.encounter != null: director.decline_encounter()
	var hero := state.object(state.main_hero)
	for code: String in ["IREF", "IS01+AR", "IR04"]: _want("AlRune " + code, Rules.native(state, "AlRune", [code]), [1.0])
	Rules.native(state, "AlFlag", ["gate", 2.0])
	Rules.native(state, "AlChampion", ["D03", 7.0])
	_want("the script keeps notes", _table(state, "S").is_empty(), false)
	state.vm.globals.D.values.Code = "D03"
	var codec := ELAdventureSave.new()
	var document := codec.encode(director, {})
	_want("the chapter saves", codec.error, "")
	if document.is_empty(): return
	var text := JSON.stringify(document, "", true, true)
	var games := Campaign.profiles_for({"el2": host}, document.get("scenario"))
	_want("a save finds the overlay", games.el2 == profile)
	var read := codec.decode(JSON.parse_string(text), games)
	_want("the chapter loads", codec.error, "")
	if read.is_empty(): return
	var other: ELAdventureSession = read.state
	_want("the hero in it", _own(other.object(other.main_hero)), _own(hero))
	_want("the script's S", _table(other, "S"), _table(state, "S"))
	_want("the script's D", _table(other, "D"), _table(state, "D"))
	_want("shown and hidden figures", _seen(other), _seen(state))
	_want("somebody is hidden", _seen(other).values().any(func(row: Array) -> bool: return row[0] == false))
	_want("a flag", Rules.native(other, "AlFlag", ["gate"]), [2.0])
	_want("a flag never set", Rules.native(other, "AlFlag", ["other"]), [0.0])
	_want("the champion", [other.variables.values.get(Rules.CHAMPION), other.variables.values.get(Rules.RIVAL)], ["D03", 7.0])
	Rules.native(state, "AlChampion", [null])
	hero.formulas = ["IR99"]
	var mended := codec.decode(JSON.parse_string(JSON.stringify(codec.encode(director, {}), "", true, true)), games)
	_want("an unknown rune is left out", [mended.is_empty(), [] if mended.is_empty() else mended.state.object(mended.state.main_hero).formulas], [false, []])
	hero.formulas = [ELAllodsRunes.make("IC07", hero.recipes[0])]

## The reward cards of a chapter through all that follow. A chapter without a
## layout yet is stood in for by this one.
func _the_carry_over(state: ELAdventureSession, row: int) -> void:
	var hero := state.object(state.main_hero)
	ELSpellInventory.add(profile, hero, "IS17", 1)
	ELSpellInventory.add(profile, hero, "IC30", 2)
	hero.cards[0] = "IC30"
	hero.cards.sort()
	state.add_experience(state.main_hero, 120)
	if not hero.get("skill_offers", []).is_empty(): state.choose_skill(state.main_hero, str(hero.skill_offers[0]))
	state.players[state.current_player].resources.merge({"Herbs": 71, "Gems": 23, "Flames": 5}, true)
	var expected := _own(hero)
	var goods := {"Herbs": 71, "Gems": 23, "Flames": 5}
	var level := [int(hero.level), int(hero.experience)]
	_want("he has a skill to carry", hero.skills.is_empty(), false)
	var progress: Dictionary = state.scenario[ELSecondCampaign.KEY].duplicate(true)
	for next in range(row + 1, mini(row + 4, Campaign.chapters().size() - 1)):
		ELSecondCampaign.complete_chapter(progress, ELSecondCampaign.capture(state), Campaign.chapters().size())
		_want("chapter %d is next" % next, int(progress.row), next)
		# As the autosave between two chapters keeps it.
		_want("the autosave is written", ELSecondCampaign.write("user://allods-carry-check.json", progress))
		progress = ELSecondCampaign.read("user://allods-carry-check.json")
		_want("one leader is carried", Campaign.carried_heroes(progress).size(), 1)
		var here := next if FileAccess.file_exists(Campaign.folder.path_join("maps/%s.json" % Campaign.chapters()[next].id)) else row
		var opened := _open(here, progress)
		if opened.is_empty(): break
		state = opened[0]
		hero = state.object(state.main_hero)
		_want("book, skills and runes in chapter %d" % next, _own(hero), expected)
		_want("level in chapter %d" % next, [int(hero.level), int(hero.experience)], level)
		var given := _first_goods(here)
		for kind: String in goods: goods[kind] += given.get(kind, 0)
		_want("goods in chapter %d" % next, state.players[state.current_player].resources, goods)
		_want("the flag in chapter %d" % next, Rules.native(state, "AlFlag", ["gate"]), [2.0])
	DirAccess.remove_absolute("user://allods-carry-check.json")

## What a chapter's script hands the player as it begins (GiveGoods in
## its Setup).
func _first_goods(row: int) -> Dictionary:
	var source := FileAccess.get_file_as_string(Campaign.folder.path_join("maps/%s.scp" % Campaign.chapters()[row].id))
	var opening := source.substr(source.find("function Setup("))
	opening = opening.left(opening.find("\nend"))
	var found := RegEx.create_from_string("GiveGoods\\(\\s*(\\d+),\\s*(\\d+),\\s*(\\d+)").search(opening)
	return {"Herbs": int(found.get_string(1)), "Gems": int(found.get_string(2)), "Flames": int(found.get_string(3))} if found != null else {}

## "Continue" takes the autosave written last, but never a story one this
## installation cannot open.
func _the_newest_autosave(roots: Dictionary) -> void:
	var stock := ELSecondCampaign.autosave("Green")
	var own := ELSecondCampaign.autosave(Campaign.CAMPAIGN)
	var games := {"el2": host}
	var kept := {}
	for path: String in [stock, own]:
		if FileAccess.file_exists(path): kept[path] = FileAccess.get_file_as_bytes(path)
		DirAccess.remove_absolute(path)
	_want("no autosave", ELSecondCampaign.newest_autosave(games), "")
	var green := ELSecondCampaign.new_game(1)
	ELSecondCampaign.begin(green, "Green")
	var story := _story(0, 1)
	_want("the stock autosave is written", ELSecondCampaign.write(stock, green))
	_want("the stock one alone", ELSecondCampaign.newest_autosave(games), stock)
	# File times count in whole seconds.
	OS.delay_msec(1100)
	_want("the story's autosave is written", ELSecondCampaign.write(own, story))
	_want("the story's is newer", ELSecondCampaign.newest_autosave(games), own)
	_store(ELAllodsProfile.PATHS, JSON.stringify({"EI": "", "LiA": ""}).to_utf8_buffer())
	_want("the story's without Evil Islands", ELSecondCampaign.newest_autosave(games), stock)
	_the_campaign_map_refusal(games)
	_store(ELAllodsProfile.PATHS, JSON.stringify({"EI": roots.EI, "LiA": ""}).to_utf8_buffer())
	_want("the story's needs no add-on", ELSecondCampaign.newest_autosave(games), own)
	var hero := {"cards": ["IL01"], "spell_stock": {}}
	var carrying := story.merged({"intermission": {"party": {"Zak": {"hero": hero}}}}, true)
	_want("a carried card of the add-on", Campaign.refusal(games, carrying, Campaign.carried_heroes(carrying)), Campaign.say(Campaign.MISSING_ADD_ON, host))
	_store(ELAllodsProfile.PATHS, JSON.stringify(roots).to_utf8_buffer())
	OS.delay_msec(1100)
	ELSecondCampaign.write(stock, green)
	_want("the stock one is newer", ELSecondCampaign.newest_autosave(games), stock)
	DirAccess.remove_absolute(stock)
	_want("the story's alone", ELSecondCampaign.newest_autosave(games), own)
	DirAccess.remove_absolute(own)
	for path: String in kept: _store(path, kept[path])

## A finished chapter whose campaign map cannot open stays on the screen and
## says why; the menu is not asked for. Needs Evil Islands out of the way.
func _the_campaign_map_refusal(games: Dictionary) -> void:
	var screen: Node = load("res://src/duel/view.gd").new()
	var chapter := ELAdventureView.new()
	chapter.notice = Label.new()
	screen.profiles = games
	screen.campaign_view = chapter
	screen._show_campaign_map(_story(1, 1))
	_want("the chapter stays open", screen.campaign_view == chapter)
	_want("the chapter says why", chapter.notice.text, Campaign.say(Campaign.MISSING, host))
	_want("no menu opens over it", screen.front_menu == null)
	screen.campaign_view = null
	chapter.notice.free()
	chapter.free()
	screen.free()

## Tooltips of the campaign's own objects say more than their title.
func _the_object_words() -> void:
	for kind: String in ["AL_B_SEAL", "AL_B_ASH", "AL_B_CHEST"]:
		var words := profile.object_words("", -1, kind)
		_want("words for " + kind, not words.is_empty() and words.title != words.body and not str(words.body).begins_with("AL_"))
	_want("an original building keeps its own", profile.object_words("", -1, "T_JOURNAL").is_empty())
	for chapter: Dictionary in Campaign.chapters():
		var path := Campaign.folder.path_join("maps/%s.json" % chapter.id)
		if not FileAccess.file_exists(path): continue
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var ids: Dictionary = load(Campaign.LAYOUTS).names_of(layout)
		for shop: Dictionary in layout.get("shops", []):
			_want("the shop of %s has a name" % chapter.id, profile.object_words(Campaign.map_id(chapter), int(ids[shop.name])).is_empty(), false)

## The save of a player who has since moved or lost the game files.
func _the_refusals() -> void:
	var paths := ELAllodsProfile.PATHS
	var kept := FileAccess.get_file_as_bytes(paths) if FileAccess.file_exists(paths) else PackedByteArray()
	var roots := ELAllodsProfile.paths(host)
	var story := {"campaign": Campaign.CAMPAIGN}
	_want("everything is there", Campaign.refusal({"el2": host}, story, [{"cards": ["IC01"]}]), "")
	_want("no second game", Campaign.refusal({}, story), Campaign.say(Campaign.MISSING, null))
	_store(paths, JSON.stringify({"EI": "", "LiA": ""}).to_utf8_buffer())
	_want("no campaign without Evil Islands", Campaign.installed(host), false)
	_want("its save says so", Campaign.refusal({"el2": host}, story), Campaign.say(Campaign.MISSING, host))
	_store(paths, JSON.stringify({"EI": roots.EI, "LiA": ""}).to_utf8_buffer())
	_want("the story without the add-on", Campaign.refusal({"el2": host}, story, [{"cards": ["IC01"], "spell_stock": {"IS01": 1}}]), "")
	_want("cards of the missing add-on", Campaign.refusal({"el2": host}, story, [{"cards": ["IL01"]}]), Campaign.say(Campaign.MISSING_ADD_ON, host))
	_store(paths, JSON.stringify(roots).to_utf8_buffer())
	_the_newest_autosave(roots)
	if kept.is_empty(): DirAccess.remove_absolute(paths)
	else: _store(paths, kept)

func _store(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
