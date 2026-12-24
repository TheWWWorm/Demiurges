extends SceneTree
## Player reports #417-#421 (first game, hero screen and shops):
## - #417: every global spell cast on a hero (each GlobalSpells row aimed at a
##   hero that stays on it) shows its picture, name and description in the
##   hero screen's "Global spells" row while the right button is held.
## - #418: the held right button on a spellbook card shows its full
##   description (type, name, cost, text), still followed by the cantrip
##   under it.
## - #419: the hero screen's 1024 frame pieces lie over the shared ones, so
##   the bottom strip under the spellbook has no gap.
## - #420: the "Skill upgrade" cells without an offer show the patterned
##   empty cell.
## - #421: the held right button on a skill on the shops' hero panel
##   (laboratory, component portal, spellbook) shows the skill's tooltip: its
##   icon, name, rank and description, as on the hero screen.
## - #496: the longest names (the Synthets') fit the field under the portrait.
## All of them show in the map's one tooltip (#432; ELCombatTooltip
## picture_content / text_content); issue_432_check drives it with the button.
## Set ISSUES_417_421_OUT to a folder to save captures (run windowed).
##
##   godot --path game --script ../tools/issues_417_421_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1
func frames(count: int) -> void:
	for i in count: await process_frame
func _initialize() -> void:
	_run.call_deferred()

func capture(name: String) -> void:
	var out := OS.get_environment("ISSUES_417_421_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(4)
	root.get_texture().get_image().save_png(out + "/issues417-421-%s.png" % name)

## A picture tooltip's parts: the picture, the title and the text.
static func picture_parts(content: Dictionary) -> Dictionary:
	var labels: Array = content.get("labels", [])
	return {"picture": Dictionary(content.get("picture", {})).get("texture"), "title": str(labels[0].text) if labels.size() > 0 else "", "body": str(labels[1].text) if labels.size() > 1 else ""}

## The lines of a text tooltip's content.
static func text_of(content: Dictionary) -> String:
	var lines: Array[String] = []
	for label: Dictionary in content.get("labels", []): lines.append(str(label.text))
	return "\n".join(lines)

func description(profile: ELProfile, code: String) -> String:
	var key := str(ELGlobalSpells.row(profile, code).get("Description", ""))
	return profile.text(key).strip_edges() if not key.is_empty() and profile.text(key) != key else ""

## The GlobalSpells rows a hero is chosen for and that stay on it.
func hero_spells(profile: ELProfile) -> Array[String]:
	var result: Array[String] = []
	for code: String in profile.table("GlobalSpells"):
		var params: Variant = ELGlobalSpells.row(profile, code).get("Params", [])
		var kinds: Array = params if params is Array else [str(params)]
		if kinds.has("Hero") and ELGlobalSpells.persistent(code): result.append(code)
	result.sort()
	return result

func skill_checks(screen: ELHeroScreenView, profile: ELProfile, code: String, rank: int, where: String) -> void:
	var point: Vector2 = ELHeroScreenView.SKILL_BOXES[0] + Vector2(30, 6)
	var rank_title := profile.text(["T_BASIC", "T_ADVANCED", "T_EXPERT"][rank]).strip_edges()
	var about := profile.text(str(ELHeroSkills.definition(profile, code, rank).get("Description", ""))).strip_edges()
	var tip := picture_parts(screen.tip_content(point))
	check(tip.picture != null and tip.title == screen._skill_name(code, rank).strip_edges() + "\n" + rank_title and tip.body == about,
		"%s: the held right button on a skill shows its icon, name, rank and description (%s / %s)" % [where, tip.title.replace("\n", " / "), tip.body])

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
	var map: ELAdventureView = view.campaign_view
	await frames(30)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	var state := map.state
	var profile := state.map.profile
	var hero := state.object(map.hud.slots[0].hero)
	var player := int(hero.get("owner", 0))
	hero.skills = {"CONC": 1}

	# #419: every 1024 piece is drawn after every shared piece.
	var pieces := ELHeroScreenView.ordered_pieces(map.hud, "HeroScreen")
	var tab := -1
	var bar := -1
	for index in pieces.size():
		if pieces[index].rect.position.is_equal_approx(Vector2(220, 550)): tab = index
		if pieces[index].rect.position.is_equal_approx(Vector2(145, 512)): bar = index
	check(tab >= 0 and bar >= 0 and tab > bar, "#419: the frame strip under the spellbook is drawn over the bar piece beside it (%d after %d)" % [tab, bar])

	map.open_hero_screen(int(hero.uid))
	await frames(3)
	var screen: ELHeroScreenView = map.hero_screen
	check(screen != null, "the hero screen opens")
	if screen == null:
		quit(1)
		return
	# #419 / #420: the whole screen, no level-up offers.
	await capture("hero-screen")

	# #496: every hero name of the game fits the name field.
	var field: Label
	for entry: Dictionary in screen._labels:
		if entry.key == "name": field = entry.label
	var titled: Variant = hero.get("title")
	var cut: Array[String] = []
	var longest := ""
	for key: String in profile.texts:
		if not (key.begins_with("HrNm") or key.begins_with("Hname")): continue
		var name := profile.text(key)
		hero.title = name
		screen._refresh_sides()
		if field.get_theme_font("font").get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size("font_size")).x > field.size.x: cut.append(name)
		if name.length() > longest.length(): longest = name
	check(cut.is_empty() and not longest.is_empty(), "#496: hero names cut by their field: %s" % [cut])
	hero.title = longest
	screen._refresh_sides()
	await capture("long-name")
	hero.title = titled
	screen._refresh_sides()

	# #417: each hero global spell on the hero.
	var codes := hero_spells(profile)
	print("hero global spells: %s" % ", ".join(codes.map(func(code: String): return "%s %s" % [code, ELGlobalSpells.title(profile, code)])))
	check(codes.size() >= 13, "#417: the registry has the hero global spells (%d)" % codes.size())
	var record := ELGlobalSpells.data(state, player)
	var kept: Array = record.active.duplicate()
	var cell := screen.gs_rect(0).get_center()
	var wrong: Array[String] = []
	for code in codes:
		record.active = [{"serial": 900, "code": code, "hero": int(hero.uid), "castle": -1, "protection": 0}]
		screen.gs_scroll = 0
		screen.refresh()
		var tip := picture_parts(screen.tip_content(cell))
		if not (tip.picture != null and tip.title == ELGlobalSpells.title(profile, code).strip_edges() and tip.body == description(profile, code) and not tip.body.is_empty() and screen.tooltip_at(cell).is_empty()):
			wrong.append(code)
		if code == "DFRL": await capture("global-spell-on-hero")
	check(wrong.is_empty(), "#417: each of them shows its picture, name and description (wrong: %s)" % ", ".join(wrong))
	check(screen.tip_content(Vector2(5, 5)).is_empty(), "#417: away from the spell there is none")
	record.active = kept
	screen.refresh()

	# #418: a spellbook card's full description on a right click.
	var cards: Array = hero.get("cards", [])
	var slot := -1
	for index in mini(15, cards.size()):
		if profile.table("CombatSpells").get(str(cards[index]), {}).get("Rarity") != "Cantrip":
			slot = index
			break
	if slot < 0: slot = 0
	var cantrip := ""
	for code: String in profile.table("CombatSpells"):
		if profile.table("CombatSpells")[code].get("Rarity") == "Cantrip" and ELSpellInventory.is_spell(profile, code):
			cantrip = code
			break
	var kept_under: Variant = hero.get("rune_under")
	var unders := ELRunes.under(hero)
	unders[slot] = cantrip
	ELRunes.set_under(hero, unders)
	screen.refresh()
	var book_point := Vector2(29 + 53 * (slot % 5), 389 + 52 * (slot / 5)) + Vector2(25, 25)
	var card := str(cards[slot])
	var hint := ELRemakeText.t("Under it: %s (drawn in its place in battle once its runes are spent; returns to the slot when it is stored).", profile) % profile.text(str(profile.table("CombatSpells").get(cantrip, {}).get("Name", cantrip)))
	var shown := text_of(screen.tip_content(book_point))
	check(not shown.is_empty(), "#418: the held right button on a book spell shows a tooltip")
	check(shown.begins_with(ELCombatTooltip.spell_text(profile, card)) and shown.contains(profile.text("T_COST")), "#418: it gives the spell's type, name, cost and description (%s)" % shown.replace("\n", " / "))
	check(shown.ends_with(hint), "#418: the cantrip under the spell is still named")
	check(screen.tooltip_at(book_point).contains(hint), "#418: the hover tooltip keeps the cantrip line")
	await capture("book-spell")
	if kept_under == null: hero.erase("rune_under")
	else: hero.rune_under = kept_under

	# Skills on the hero screen (the same tooltip the shops now show).
	skill_checks(screen, profile, "CONC", 1, "hero screen")
	await capture("hero-skill")
	# #420 with offers: the cells past the offers stay patterned.
	hero.skill_offers = ["HEAL"]
	hero.skill_points = 1
	screen.refresh()
	await capture("one-offer")
	hero.erase("skill_offers")
	hero.skill_points = 0
	screen.cancel()
	await frames(2)

	# #419: the exchange screen keeps its frame (shares the ordering).
	var other := -1
	for item: Dictionary in state.objects.values():
		if item.get("type") == "hero" and item.get("alive", false) and int(item.uid) != int(hero.uid) and int(item.get("owner", -1)) == player: other = int(item.uid)
	if other >= 0:
		map._open_hero_view([int(hero.uid), other], true)
		await frames(3)
		check(map.hero_screen != null and map.hero_screen.exchange, "the exchange screen opens")
		await capture("exchange")
		if map.hero_screen != null: map.hero_screen.cancel()
		await frames(2)

	# #421: the laboratory, the component portal and the spellbook screen.
	for item: Dictionary in state.objects.values():
		if item.get("type") != "el1_spell_shop": continue
		var laboratory := ELFirstSpellShop.new()
		if not laboratory.open(state, int(hero.uid), int(item.uid), true): continue
		map._open_first_shop(laboratory)
		await frames(3)
		if map.first_shop != null:
			skill_checks(map.first_shop, profile, "CONC", 1, "#421 laboratory")
			await capture("laboratory-skill")
			var plate := map.first_shop.spec_rect(0).get_center()
			check(text_of(map.first_shop.tip_content(plate)) == map.first_shop.spec_tip_at(plate).strip_edges() or map.first_shop.spec_tip_at(plate).is_empty(), "#421 laboratory: the specialisation plate still answers as before")
			map._close_first_shop()
			await frames(2)
		break
	for item: Dictionary in state.objects.values():
		if item.get("type") != "rune_shop": continue
		var portal := ELRuneShop.new()
		if not portal.open(state, int(hero.uid), int(item.uid), true): continue
		map._open_rune_shop(portal)
		await frames(3)
		if map.rune_shop != null:
			skill_checks(map.rune_shop, profile, "CONC", 1, "#421 component portal")
			await capture("portal-skill")
			map._close_rune_shop()
			await frames(2)
		break
	map._open_spellbook()
	await frames(3)
	var book: ELFirstBookView = map.spellbook as ELFirstBookView
	if book != null:
		skill_checks(book, profile, "CONC", 1, "#421 spellbook")
		await capture("spellbook-skill")
		map._close_spellbook()
		await frames(2)
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
