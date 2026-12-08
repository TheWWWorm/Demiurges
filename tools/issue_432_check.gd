extends SceneTree
## Player report #432 (first game, adventure map): one tooltip for the map
## and its windows.
## - Every tooltip shows at once while the right button is held, and only
##   then: a rest of the pointer shows nothing. Moved with the button held,
##   it follows onto the next button, cell or map object.
## - One frame and one bold italic face for all of them.
## - The frame never covers the cursor.
## - The right button buys nothing in the shops; a double click and a drag
##   still buy.
## Set ISSUE_432_OUT to a folder to save captures (run windowed).
##
##   godot --path game --script ../tools/issue_432_check.gd
var fails := 0
var map: ELAdventureView
var tips: ELCombatTooltip
var _at := Vector2.ZERO
var _held := false
var _left_held := false
## In a window the tooltip reads the system pointer, which this check does
## not move: there the held right button reaches the tooltip as a held touch
## at the injected point (the touch path the game already has).
var held_pointer: HeldPointer

class HeldPointer extends ELTouchInput:
	var down := false
	var at := Vector2.ZERO
	func holding() -> bool:
		return down
	func hold_position() -> Vector2:
		return at

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func capture(name: String) -> void:
	var out := OS.get_environment("ISSUE_432_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(4)
	root.get_texture().get_image().save_png(out + "/issue432-%s.png" % name)

## `at` (viewport units) in window pixels, as input events carry it.
func window(at: Vector2) -> Vector2:
	return root.get_final_transform() * at

## The pointer to `at` (viewport units), the right button held or not.
func move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = window(at)
	event.global_position = event.position
	event.relative = window(at) - window(_at)
	if held_pointer != null: held_pointer.at = at
	event.button_mask = (MOUSE_BUTTON_MASK_RIGHT if _held else 0) | (MOUSE_BUTTON_MASK_LEFT if _left_held else 0)
	_at = at
	Input.parse_input_event(event)
	await frames(2)

func right(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.position = window(_at)
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
	_held = pressed
	if held_pointer != null:
		held_pointer.down = pressed
		held_pointer.at = _at
	Input.parse_input_event(event)
	await frames(3)

func left(at: Vector2, pressed: bool, double := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.double_click = double
	event.position = window(at)
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_left_held = pressed
	_at = at
	Input.parse_input_event(event)
	await frames(2)

## The window point of `local` on `control`.
func screen_of(control: Control, local: Vector2) -> Vector2:
	return control.get_global_transform_with_canvas() * local

func shown() -> bool:
	return tips.panel.visible

func shown_text() -> String:
	var lines: Array[String] = []
	for label: Label in tips.panel._labels:
		if not label.text.is_empty(): lines.append(label.text)
	return "\n".join(lines)

## The frame's rect against the cursor picture (its reach from the tip, or
## the default square) and every label in the one face.
func frame_checks(what: String) -> void:
	var canvas := tips.get_global_transform_with_canvas()
	var pixels := (root.get_final_transform() * canvas).y.length()
	var pointer := ELCombatTooltip.pointer_area(pixels)
	if not pointer.has_area(): pointer = Rect2(0, 0, ELCombatTooltip.POINTER, ELCombatTooltip.POINTER)
	var cursor := canvas.affine_inverse() * _at
	var frame := Rect2(tips.panel.position, tips.panel.size * tips.panel.scale)
	check(not frame.intersects(Rect2(cursor + pointer.position, pointer.size)), "%s: the frame %s stays clear of the cursor at %s" % [what, frame, cursor])
	var faces := tips.panel._labels.all(func(label: Label) -> bool: return label.get_theme_font("font") == tips.panel.font)
	check(faces and tips.panel.font is FontVariation and is_equal_approx((tips.panel.font as FontVariation).variation_transform.x.y, ELCombatTooltip.SLANT) and tips.panel.ink == ELCombatTooltip.INK, "%s: the text is in the one slanted bold face and ink" % what)

## Rest on `at` for longer than the hover delay: nothing; then a right press
## shows `expected` at once (a prefix when `prefix`).
func rest_then_press(at: Vector2, expected: String, what: String, prefix := false) -> void:
	await move(at)
	for i in 90: await process_frame
	check(not shown(), "%s: resting the pointer shows no tooltip" % what)
	await right(true)
	var text := shown_text()
	check(shown() and (text.begins_with(expected) if prefix else text == expected), "%s: the right press shows it at once (%s)" % [what, text.replace("\n", " / ").left(120)])
	if shown(): frame_checks(what)

func _run() -> void:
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
	map = view.campaign_view
	await frames(30)
	if map == null or map.hud == null:
		check(false, "the first game's map opens")
		quit(1)
		return
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	tips = map.first_tips
	if DisplayServer.get_name() != "headless":
		held_pointer = HeldPointer.new()
		tips.touch = held_pointer
	check(tips != null and tips.profile.id == "el1" and not tips.hover_in_first_game, "the map has the one first-game tooltip, shown by the right button only")
	var hidden: Theme = map.ui.theme
	check(hidden.get_color("font_color", "TooltipLabel") == Color.TRANSPARENT and hidden.get_stylebox("panel", "TooltipPanel") is StyleBoxEmpty, "Godot's own hover tooltips stay invisible on the map")
	var state := map.state
	var profile := state.map.profile
	var hud := map.hud
	var hero := state.object(hud.slots[0].hero)
	var player := int(hero.get("owner", 0))
	for kind: String in ELResources.types("el1"): state.players[player].resources[kind] = 999
	map._refresh_hero_info()
	await frames(3)

	# HUD buttons: rest, press, slide onto another button, let go.
	var next_turn: Control = hud.dial.NextTurn
	var first_mode: Control = hud.dial[hud.dial.keys()[0]]
	check(next_turn.get_theme_color("font_color", "TooltipLabel") == Color.TRANSPARENT and next_turn.get_theme_stylebox("panel", "TooltipPanel") is StyleBoxEmpty, "a HUD button's own Godot tooltip would draw nothing")
	await rest_then_press(screen_of(next_turn, next_turn.size * 0.5), next_turn.tooltip_text, "end-turn button")
	await move(screen_of(first_mode, first_mode.size * 0.5))
	check(shown() and shown_text() == first_mode.tooltip_text, "held, the tooltip follows onto the next button (%s)" % shown_text())
	frame_checks("moved onto a mode button")
	await capture("hud-button")
	# The hero column: the listed hero's map tooltip.
	var slot: Control = hud.slots[0]
	await move(screen_of(slot, slot.size * 0.5))
	var title := str(hero.get("title", hero.name))
	check(shown() and shown_text().begins_with(title) and tips.panel._picture.visible, "held, onto the hero column: the hero's map tooltip with the portrait (%s)" % shown_text().replace("\n", " / "))
	frame_checks("hero column")
	await right(false)
	check(not shown(), "letting the button go hides it")

	# Map objects: the hero under the pointer, then another object or nothing.
	map.following = -1
	map.target = ELAdventureScene.world_position(int(hero.x), int(hero.y))
	map._update_camera()
	await frames(5)
	var on_hero := Vector2(-1, -1)
	var base := map.camera.unproject_position(ELAdventureScene.world_position(int(hero.x), int(hero.y)))
	for dy in [-30, -20, -10, 0, 10, -40]:
		for dx in [0, -8, 8]:
			if on_hero.x < 0 and map.map_object_at(base + Vector2(dx, dy)) == int(hero.uid): on_hero = base + Vector2(dx, dy)
	check(on_hero.x >= 0, "the hero is found on the map at %s" % base)
	if on_hero.x >= 0:
		await rest_then_press(on_hero, title, "map hero", true)
		check(tips.panel._picture.visible, "map hero: its portrait shows")
		await capture("map-hero")
		var away := Vector2(-1, -1)
		for step in range(1, 12):
			var point := on_hero + Vector2(60 * step, 20)
			if away.x < 0 and hud.map_rect().has_point(point) and map.map_object_at(point) != int(hero.uid): away = point
		if away.x >= 0:
			await move(away)
			var other := map.map_object_at(away)
			var expected := ""
			if other >= 0:
				var texts: Array[String] = []
				for label: Dictionary in map._map_tip(other).get("labels", []): texts.append(str(label.text))
				expected = "\n".join(texts)
			check((not shown() and expected.is_empty()) or (shown() and shown_text() == expected), "held, moved off the hero the map tooltip follows to what is there (%d: %s)" % [other, shown_text().left(60).replace("\n", " / ")])
		await right(false)

	# The hero screen: a skill's picture tooltip, a spellbook card's text.
	hero.skills = {"CONC": 1}
	map.open_hero_screen(int(hero.uid))
	await frames(3)
	var screen: ELHeroScreenView = map.hero_screen
	check(screen != null, "the hero screen opens")
	if screen != null:
		var skill_point: Vector2 = ELHeroScreenView.SKILL_BOXES[0] + Vector2(30, 6)
		check(screen.sheet.get_theme_color("font_color", "TooltipLabel") == Color.TRANSPARENT, "the hero screen's own Godot tooltip would draw nothing")
		var skill_title := screen._skill_name("CONC", 1).strip_edges()
		await rest_then_press(screen_of(screen.sheet, skill_point), skill_title, "hero screen skill", true)
		check(tips.panel._picture.visible, "hero screen skill: its icon shows")
		await capture("hero-skill")
		var book := Vector2(29 + 25, 389 + 25)
		await move(screen_of(screen.sheet, book))
		check(shown() and shown_text() == screen.book_tip_at(book).strip_edges(), "held, onto a spellbook card: its full description (%s)" % shown_text().replace("\n", " / ").left(100))
		frame_checks("hero screen spellbook card")
		await capture("hero-book-card")
		await move(screen_of(screen.buttons.HeroScrOk, screen.buttons.HeroScrOk.size * 0.5))
		check(shown() and shown_text() == screen.buttons.HeroScrOk.tooltip_text, "held, onto the close button: its tooltip (%s)" % shown_text())
		await right(false)
		screen.cancel()
		await frames(3)

	# Global spells: a castle's map tooltip.
	map.open_global_spells()
	await frames(3)
	var spells: ELGlobalSpellsView = map.global_spells
	check(spells != null, "the global spells screen opens")
	if spells != null:
		var castles := spells.castles()
		if not castles.is_empty():
			var cell := Rect2(castles[0].at, ELGlobalSpellsView.CELL).get_center()
			var info := ELCombatTooltip.map_content(spells.castle_info(castles[0]))
			await rest_then_press(screen_of(spells.sheet, cell), str(info.labels[0].text) if not info.is_empty() else "?", "global spells castle", true)
			await capture("global-spells-castle")
			await right(false)
		spells.closed.emit()
		await frames(3)

	# A building screen: no hover tooltip any more, the right button shows it.
	var building := -1
	for item: Dictionary in state.objects.values():
		if building < 0 and item.get("alive", false) and str(item.get("group", "")) == "mines":
			building = int(item.uid)
			item.owner = player
	if building >= 0:
		map.open_building_screen(building)
		await frames(3)
		var site: ELBuildingScreenView = map.building_screen
		check(site != null, "a building screen opens")
		if site != null:
			var point: Vector2 = site.cost_rect(0).get_center() if not site.costs().is_empty() else site.buttons.Ok.position + site.buttons.Ok.size * 0.5
			var expected: String = site.tooltip_at(point) if not site.costs().is_empty() else site.buttons.Ok.tooltip_text
			await rest_then_press(screen_of(site.sheet, point), expected, "building screen (no hover tooltip any more)")
			await right(false)
			site.closed.emit()
			await frames(3)
	else: print("SKIP: no building of the player")

	# The laboratory: the right button buys nothing; a double click and a drag buy.
	var bought := false
	var real_card := ""
	for item: Dictionary in state.objects.values():
		if item.get("type") != "el1_spell_shop": continue
		var laboratory := ELFirstSpellShop.new()
		if not laboratory.open(state, int(hero.uid), int(item.uid), true) or laboratory.stock.is_empty(): continue
		map._open_first_shop(laboratory)
		await frames(3)
		var shop: ELFirstSpellShopView = map.first_shop
		if shop == null: break
		bought = true
		real_card = laboratory.stock[0]
		var cell := shop.shop_rect(0).get_center()
		var before := laboratory.pending.duplicate()
		var wallet: Dictionary = state.players[player].resources.duplicate()
		await rest_then_press(screen_of(shop.sheet, cell), ELCombatTooltip.spell_text(profile, laboratory.stock[0]), "laboratory spell", true)
		check(laboratory.pending == before and state.players[player].resources == wallet, "laboratory: the right button buys nothing")
		await capture("laboratory-spell")
		# Onto a bought slot: its tooltip, nothing given back.
		await move(screen_of(shop.sheet, shop.book_rect(0).get_center()))
		check(shown(), "laboratory: held, onto a book slot its tooltip shows")
		await right(false)
		shop.slot = 0
		await left(screen_of(shop.sheet, cell), true, true)
		await left(screen_of(shop.sheet, cell), false)
		check(laboratory.pending[0] == laboratory.stock[0] or laboratory.pending.any(func(card: String) -> bool: return card == laboratory.stock[0]), "laboratory: a double click buys the spell into the selected slot")
		# A drag from the shop onto another book slot.
		var target := 1 if laboratory.cards.size() > 1 else 0
		var drop := shop.book_rect(target).get_center()
		var dragged := laboratory.stock[mini(1, laboratory.stock.size() - 1)]
		await left(screen_of(shop.sheet, shop.shop_rect(mini(1, laboratory.stock.size() - 1)).get_center()), true)
		await move(screen_of(shop.sheet, drop))
		await left(screen_of(shop.sheet, drop), false)
		check(laboratory.pending.has(dragged), "laboratory: a drag onto a book slot buys too")
		var staged := laboratory.pending.duplicate()
		await move(screen_of(shop.sheet, shop.book_rect(0).get_center()))
		await right(true)
		await right(false)
		check(laboratory.pending == staged, "laboratory: a right click on a bought slot gives nothing back")
		map._close_first_shop()
		await frames(3)
		break
	if not bought: print("SKIP: no laboratory with stock")

	# The component portal: a right click on the rune buys none.
	for item: Dictionary in state.objects.values():
		if item.get("type") != "rune_shop": continue
		# A shop spell with its runes spent, for the portal to sell one.
		if not real_card.is_empty():
			hero.cards[0] = real_card
			hero.rune_uses[0] = 0
		var portal := ELRuneShop.new()
		if not portal.open(state, int(hero.uid), int(item.uid), true): continue
		map._open_rune_shop(portal)
		await frames(3)
		var runes: ELRuneShopView = map.rune_shop
		if runes == null: break
		var rune := runes.rune_rect().get_center()
		for index in portal.pending.size():
			if portal.can_add(index): runes.slot = index
		var before := portal.pending.duplicate()
		await move(screen_of(runes.sheet, rune))
		await right(true)
		check(shown() and portal.pending == before, "component portal: the right button shows the rune's tooltip and buys none")
		await right(false)
		await left(screen_of(runes.sheet, rune), true, true)
		await left(screen_of(runes.sheet, rune), false)
		check(portal.pending != before, "component portal: a double click on the rune still buys one")
		map._close_rune_shop()
		await frames(3)
		break

	# The spellbook screen: the right button moves no spell.
	map._open_spellbook()
	await frames(3)
	var spellbook := map.spellbook as ELFirstBookView
	if spellbook != null and not spellbook.book_cards(0).is_empty():
		var cards: Array = spellbook.book_cards(0).duplicate()
		await move(screen_of(spellbook.sheet, spellbook.book_rect(0).get_center()))
		await right(true)
		check(shown() and spellbook.book_cards(0) == cards, "spellbook: the right button shows the card's tooltip and moves nothing")
		await right(false)
		map._close_spellbook()
		await frames(3)

	# Placement for real frames over the whole window: never on the cursor.
	var size := Vector2(root.get_visible_rect().size)
	var bad := 0
	for frame: Vector2 in [Vector2(120, 40), Vector2(380, 140), Vector2(480, 320)]:
		for x in range(0, int(size.x), 37):
			for y in range(0, int(size.y), 29):
				var at := ELCombatTooltip.place("el1", frame, Vector2(x, y), size)
				if Rect2(at, frame).intersects(Rect2(x, y, ELCombatTooltip.POINTER, ELCombatTooltip.POINTER)) and frame.x + ELCombatTooltip.POINTER < size.x * 0.5: bad += 1
	check(bad == 0, "first-game placement keeps every frame off the cursor (%d overlaps)" % bad)
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
