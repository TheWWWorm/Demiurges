extends SceneTree
## Player request #433 (first game): a spell with no runes left shows its
## "0" in red, so a copy that cannot be cast stands out. The count is drawn
## red wherever a spell's remaining runes are shown on its icon:
## - the hero screen's book (and the laboratory and component portal, which
##   draw the same book) and the spellbook screen's reserve;
## - the battle hand (both games: the second game's charges have the same
##   meaning there, a copy with none left cannot be cast);
## - the battle readout's spellbook slide, for a slot with nothing left.
## A slot whose spell still has the research rules' free cast keeps its
## usual ink, and so does every other count.
##
##   godot --path game --script ../tools/issue_433_check.gd
##
## Run windowed to also check the pixels of the book's digits; set
## ISSUE_433_OUT to a folder (and ISSUE_433_TAG to a name prefix) to keep
## captures.
var fails := 0
var out := OS.get_environment("ISSUE_433_OUT")
var tag := OS.get_environment("ISSUE_433_TAG")
const RED := Color(1, 0, 0)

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
	root.get_texture().get_image().save_png(out + "/%s%s.png" % ["" if tag.is_empty() else tag + "-", name])

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is Dictionary and paths.has("el1"): await _adventure()
	else: print("SKIP: no first-game files configured")
	for edition: String in ["el1", "el2"]:
		if paths is Dictionary and paths.has(edition): await _battle(edition)
		else: print("SKIP: no %s files configured" % edition)
	if paths is Dictionary and paths.has("el1"): await _editor(str(paths.el1))
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)

## Duel mode's first-game hero editor: the book's rune labels.
func _editor(path: String) -> void:
	check(ELDuelScreen.rune_label_ink("0") == RED, "the hero editor labels a book spell with no runes in red")
	check(ELDuelScreen.rune_label_ink("2") != RED and ELDuelScreen.rune_label_ink("∞") != RED, "a spell with runes, or a cantrip, keeps the usual ink")
	if not windowed(): return
	var profile := ELProfile.new()
	if not profile.mount("el1", path): return
	var host := Control.new()
	host.size = root.get_visible_rect().size
	root.add_child(host)
	var menu := ELFrontMenu.new()
	host.add_child(menu)
	menu.size = host.size
	if menu.build({"el1": profile}, "el1"):
		await frames(2)
		var duel := menu.duel_ui
		duel.refresh_pool()
		var preset := ELDuelPresets.blank("Green", 1)
		preset.level = 10
		preset.resource_level = 5
		duel.open_editor(preset, "")
		await frames(2)
		var spells: Array = []
		for item: Dictionary in duel.right_items:
			if not duel._cantrip(str(item.value)): spells.append(item.value)
			if spells.size() == 2: break
		duel.editor_preset().cards = spells
		duel.editor_preset().runes = [0, 2]
		duel.book_view.queue_redraw()
		await capture("duel-editor")
	host.queue_free()
	await frames(3)

## Pixels of the reddest kind in `rect` of `canvas` (in its own coordinates).
func red_pixels(canvas: CanvasItem, rect: Rect2) -> int:
	if not windowed(): return 0
	await frames(3)
	var image := root.get_texture().get_image()
	var scale := Vector2(image.get_size()) / root.get_visible_rect().size
	var xf := canvas.get_global_transform_with_canvas()
	var area := Rect2(xf * rect.position * scale, (xf.basis_xform(rect.size)) * scale).abs()
	var count := 0
	for y in range(int(area.position.y), int(area.end.y)):
		for x in range(int(area.position.x), int(area.end.x)):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height(): continue
			var c := image.get_pixel(x, y)
			if c.r > 0.6 and c.g < 0.25 and c.b < 0.25: count += 1
	return count

## The lower-right corner of a 50 px cell, where its count is drawn.
func digit_box(cell: Rect2) -> Rect2:
	return Rect2(cell.end - Vector2(14, 17), Vector2(14, 17))

func _adventure() -> void:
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
	# Two spells with runes, then two with none.
	var spells: Array[String] = []
	for code: String in profile.table("CombatSpells"):
		if profile.table("CombatSpells")[code].get("Rarity") != "Cantrip" and ELSpellInventory.is_spell(profile, code) and profile.card_icon(code) != null: spells.append(code)
		if spells.size() == 4: break
	hero.cards = spells.duplicate()
	hero.rune_uses = [3, 12, 0, 0]
	hero.erase("rune_under")
	# The reserve: a copy with no runes beside one with some.
	hero.spell_stock = {spells[0]: 2}
	hero.rune_stock = {spells[0]: [0, 5]}
	map.open_hero_screen(int(hero.uid))
	await frames(3)
	var screen: ELHeroScreenView = map.hero_screen
	check(screen != null, "the hero screen opens")
	if screen == null:
		view.queue_free()
		return
	check(screen.has_method("rune_ink"), "the hero screen chooses the ink of a rune count")
	if screen.has_method("rune_ink"):
		check(screen.rune_ink(0, false) == RED, "a spell with no runes left is counted in red")
		check(screen.rune_ink(3, false) != RED and screen.rune_ink(0, true) != RED, "one with runes, or with the research rules' free cast, keeps the usual ink")
	await capture("hero-screen")
	var cell := func(index: int) -> Rect2: return Rect2(Vector2(29 + 53 * (index % 5), 389 + 52 * (index / 5)), ELHeroScreenView.ICON)
	if windowed():
		var spent := await red_pixels(screen.sheet, digit_box(cell.call(2)))
		var full := await red_pixels(screen.sheet, digit_box(cell.call(0)))
		hero.rune_uses = [3, 12, -1, -1]
		screen.refresh()
		var bare := await red_pixels(screen.sheet, digit_box(cell.call(2)))
		hero.rune_uses = [3, 12, 0, 0]
		screen.refresh()
		check(spent > bare + 6, "the hero screen draws the 0 in red (%d red pixels, %d without a count)" % [spent, bare])
		check(full <= 2, "a count of 3 is not red (%d)" % full)
	screen.cancel()
	await frames(2)

	# The spellbook screen: the same book, and the reserve.
	map._open_spellbook()
	await frames(3)
	var book := map.spellbook as ELFirstBookView
	check(book != null, "the spellbook screen opens")
	if book != null:
		var spent_entry := -1
		var full_entry := -1
		for index in book.entries.size():
			if int(book.entries[index].uses) == 0: spent_entry = index
			if int(book.entries[index].uses) == 5: full_entry = index
		check(spent_entry >= 0 and full_entry >= 0, "the reserve lists the copy with no runes and the one with five")
		await capture("spellbook")
		if windowed() and spent_entry >= 0 and full_entry >= 0:
			var reserve_spent := await red_pixels(book.sheet, digit_box(book.reserve_rect(spent_entry)))
			var reserve_full := await red_pixels(book.sheet, digit_box(book.reserve_rect(full_entry)))
			var book_spent := await red_pixels(book.sheet, digit_box(book.book_rect(3)))
			check(reserve_spent > reserve_full + 6, "the reserve's 0 is red (%d against %d for the 5)" % [reserve_spent, reserve_full])
			check(book_spent > 6, "the spellbook screen's book draws its 0 in red (%d)" % book_spent)
		map._close_spellbook()
		await frames(2)

	# The component portal draws the book with the runes being bought: a
	# spell with 0 runes and one on order is no longer red.
	for item: Dictionary in state.objects.values():
		if item.get("type") != "rune_shop": continue
		var portal := ELRuneShop.new()
		if not portal.open(state, int(hero.uid), int(item.uid), true): continue
		map._open_rune_shop(portal)
		await frames(3)
		var shop: ELRuneShopView = map.rune_shop
		check(shop != null, "the component portal opens")
		if shop != null:
			await capture("portal")
			if windowed():
				var at := -1
				for index in shop.shop_book_order.size():
					if int(shop.shop_book_order[index]) == 2: at = index
				var before := await red_pixels(shop.sheet, digit_box(shop.book_rect(at)))
				check(before > 6, "the portal's book shows the spell with no runes in red (%d)" % before)
				portal.pending[2] = 1
				shop.refresh()
				var after := await red_pixels(shop.sheet, digit_box(shop.book_rect(at)))
				check(after <= 2, "with a rune on order its count is no longer red (%d)" % after)
				await capture("portal-ordered")
				portal.pending[2] = 0
			map._close_rune_shop()
			await frames(2)
		break
	view.queue_free()
	await frames(3)

func _battle(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	current_scene = view
	await frames(2)
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await frames(2)
		return
	view._start(edition)
	await frames(30)
	view.demo = false
	view.mode_select.select(0)
	var duel: ELDuel = view.duel
	var side := int(view._displayed_side())
	var hero: Dictionary = duel.heroes[side]
	# Two slots with charges: the first emptied, its copy still in hand.
	var slots: Array[int] = []
	for slot in hero.deck.size():
		if int(hero.spell_uses[slot]) >= 0 and not slots.any(func(s: int) -> bool: return hero.deck[s] == hero.deck[slot]): slots.append(slot)
		if slots.size() == 2: break
	if slots.size() < 2:
		# The first game's demo books hold only cantrips: put two spells in.
		var spells: Array[String] = []
		for code: String in view.profile.table("CombatSpells"):
			if view.profile.table("CombatSpells")[code].get("Rarity") != "Cantrip" and duel.is_summon(code) and view.profile.card_icon(code) != null: spells.append(code)
			if spells.size() == 2: break
		for index in spells.size():
			hero.deck[index] = spells[index]
		slots.assign([0, 1])
	check(slots.size() == 2, "%s: the hero's book has two spells with charges (%s / %s)" % [edition, hero.deck, hero.spell_uses])
	if slots.size() < 2:
		view.queue_free()
		await frames(2)
		return
	hero.spell_uses[slots[0]] = 0
	hero.spell_uses[slots[1]] = 2
	hero.hand = [hero.deck[slots[0]], hero.deck[slots[1]]]
	hero.hand_slots = [slots[0], slots[1]]
	view._refresh()
	await frames(4)
	var inks := {}
	for button: Node in view.hand.get_children():
		if not button.has_meta("charges"): continue
		for child: Node in button.get_children():
			if child.has_meta("charge_label"): inks[int(button.get_meta("charges"))] = child.get("ink")
	check(inks.has(0) and inks[0] == RED, "%s: the hand's copy with no charges left shows its 0 in red" % edition)
	check(inks.has(2) and inks[2] == Color.WHITE, "%s: the copy with two keeps the usual glyphs" % edition)
	# The readout's spellbook slide: the emptied slot has nothing left.
	view._fill_gap(false)
	var cells: Array = view.gap_panel.content.get("book", []) if view.gap_panel != null else []
	var spent := cells.filter(func(cell: Dictionary) -> bool: return cell.get("spent", false))
	check(cells.size() == hero.deck.size() and spent.size() >= 1, "%s: the readout's book marks the slot with nothing left" % edition)
	var all_spent := true
	for cell: Dictionary in spent:
		if int(cell.count) != 0: all_spent = false
	check(all_spent, "%s: only slots counted 0 are marked" % edition)
	await capture("%s-hand" % edition)
	view.queue_free()
	await frames(3)
