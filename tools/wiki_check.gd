extends SceneTree
## Checks the in-game wiki (ELWikiScreen) with the generated articles:
## every page in every language converts to BBCode without stray tags, every
## internal link opens its page, history and the language switch work, and
## the game is paused only while the wiki is open, and it reopens on the
## page last read until the game quits. Rendered runs (without
## --headless) also save screenshots: pass `-- --wiki-shots=<folder>`.
##
##   godot --headless --path game --script /path/to/tools/wiki_check.gd

var failures: Array[String] = []
## Encyclopedia pages the guides link to ({lang: {page: guide}}), checked
## against the encyclopedia of the installed games.
var guide_cards := {}

func check(condition: bool, what: String) -> void:
	if not condition:
		failures.append(what)
		printerr("FAIL: ", what)

func _initialize() -> void:
	_run.call_deferred()

func _shots() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--wiki-shots="): return arg.trim_prefix("--wiki-shots=")
	return ""

func _shot(folder: String, name: String) -> void:
	if folder.is_empty() or DisplayServer.get_name() == "headless": return
	await process_frame
	await process_frame
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))

func _run() -> void:
	var shots := _shots()
	# The player's own remembered language is restored at the end.
	var saved := FileAccess.get_file_as_bytes(ELWikiScreen.SETTINGS) if FileAccess.file_exists(ELWikiScreen.SETTINGS) else PackedByteArray()
	DirAccess.remove_absolute(ELWikiScreen.SETTINGS)
	root.size = Vector2i(1440, 900)
	var keys := {}
	for lang: String in ELWikiData.LANGUAGES:
		var names: Array = []
		for row: Dictionary in ELWikiData.PAGES[lang]: names.append(row.key)
		keys[lang] = names
		check(names.has("home"), "%s has a home page" % lang)
	check(keys.en == keys.ru, "English and Russian list the same pages in the same order")
	var link := RegEx.create_from_string("wiki://([a-z0-9-]+)")
	var probe := RichTextLabel.new()
	probe.bbcode_enabled = true
	root.add_child(probe)
	var links := 0
	for lang: String in ELWikiData.LANGUAGES:
		for row: Dictionary in ELWikiData.PAGES[lang]:
			var code := ELWikiHtml.to_bbcode(row.html)
			probe.clear()
			probe.parse_bbcode(code)
			var shown := probe.get_parsed_text()
			check(shown.begins_with(row.title), "%s/%s starts with its title" % [lang, row.key])
			check(not "[/" in shown and not "[url" in shown and not "[b]" in shown, "%s/%s has no unparsed BBCode" % [lang, row.key])
			check(not "&amp;" in shown and not "&lt;" in shown and not "&quot;" in shown, "%s/%s has no HTML entities left" % [lang, row.key])
			for found: RegExMatch in link.search_all(row.html):
				links += 1
				var target := found.get_string(1)
				# Encyclopedia lists and cards come from the installed games (checked below).
				var listed: bool = target in ELWikiCatalog.LISTS.values()
				if target.begins_with("card-") or target.begins_with("skill-") or target.begins_with("spec-"):
					listed = true
					guide_cards.get_or_add(lang, {})[target] = row.key
				check(keys[lang].has(target) or listed, "%s/%s links to %s" % [lang, row.key, target])
	probe.queue_free()
	check(ELWikiHtml.key_from_url("wiki://combat") == "combat", "internal links resolve")
	check(ELWikiHtml.key_from_url("wiki://x]y") == "" and ELWikiHtml.key_from_url("wiki://../a") == "", "unsafe links are refused")
	check(ELWikiHtml.to_bbcode("<p>[b]x</p>") == "[lb]b]x", "article text cannot open BBCode tags")

	check(not paused, "the tree starts unpaused")
	var screen := ELWikiScreen.open(root, "", "Новая игра")
	await process_frame
	check(paused, "the game is paused while the wiki is open")
	check(ELWikiScreen.is_open(), "the wiki reports itself open")
	screen.set_language("en")
	check(screen.page == "home" and screen._article.get_parsed_text().begins_with("Demiurges wiki"), "the English home page opens")
	await _shot(shots, "en-home")
	# Follow every link of every page once, in both languages.
	for lang: String in ELWikiData.LANGUAGES:
		screen.set_language(lang)
		for key: String in keys[lang]:
			screen.navigate(key)
			check(screen.page == key, "%s: %s opens" % [lang, key])
			check(screen._article.get_parsed_text().length() > 200, "%s: %s has text" % [lang, key])
	screen.set_language("en")
	screen.navigate("home")
	screen._link("wiki://combat")
	check(screen.page == "combat", "an article link navigates")
	await _shot(shots, "en-combat")
	screen._link("wiki://controls")
	screen.go_back()
	check(screen.page == "combat", "Back returns to the previous page")
	screen.go_forward()
	check(screen.page == "controls", "Forward returns again")
	screen.set_language("ru")
	check(screen.page == "controls" and screen._title.text == "Вики Demiurges", "the language switch keeps the page")
	check(screen._article.get_parsed_text().begins_with("Управление"), "the Russian page is shown")
	await _shot(shots, "ru-controls")
	check(ELWikiScreen.remembered_language() == "ru", "the language choice is remembered")
	screen._search.text = "фаз"
	screen._fill_list()
	var first := screen._tree.get_root().get_first_child()
	check(first != null and first.get_first_child() != null and first.get_first_child().get_metadata(0) != null, "Russian search finds pages")
	await _shot(shots, "ru-search")
	screen._search.text = "zzzzqqq"
	screen._fill_list()
	check(screen._tree.get_root().get_first_child().get_metadata(0) == null, "an empty search says nothing was found")
	screen.navigate("no-such-page")
	check(screen.page == "home", "an unknown page shows the contents")
	await _catalog(screen, shots)
	root.size = Vector2i(800, 600)
	await process_frame
	screen.navigate("combat-phases")
	await _shot(shots, "ru-narrow")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	var before := screen.page
	screen.navigate("home")
	root.push_input(key)
	await process_frame
	check(ELWikiScreen.is_open() and screen.page == before, "Esc goes back to the page before first")
	screen._visited = screen._history.size()
	root.push_input(key)
	await process_frame
	await process_frame
	check(not ELWikiScreen.is_open(), "Esc closes the wiki")
	check(not paused, "closing the wiki resumes the game")
	# Until the game quits, the wiki reopens on the page last read (#335).
	screen = ELWikiScreen.reopen(root, "combat", "")
	await process_frame
	check(screen.page == "combat-phases", "the wiki reopens on the page last read")
	check(not screen._back.disabled, "the reopened wiki keeps its history")
	await _shot(shots, "ru-reopened")
	screen.go_back()
	check(screen.page != "combat-phases", "Back works after reopening")
	screen.close()
	await process_frame
	screen = ELWikiScreen.open(root, "controls", "")
	await process_frame
	check(screen.page == "controls", "a link into the wiki still opens its page")
	screen.close()
	await process_frame
	screen = ELWikiScreen.reopen(root, "combat", "")
	check(screen.page == "controls", "the page a link opened is remembered too")
	screen.close()
	await process_frame
	ELWikiScreen._session = {}
	screen = ELWikiScreen.reopen(root, "combat", "")
	check(screen.page == "combat", "the first opening of a session shows the menu's own page")
	screen.close()
	await process_frame
	check(not paused, "the reopened wiki resumes the game on closing")
	# Closed and opened again in one frame, the wiki still resumes the game.
	screen = ELWikiScreen.reopen(root, "combat", "")
	screen.close()
	screen = ELWikiScreen.reopen(root, "combat", "")
	check(screen.page == "combat" and paused, "a wiki opened as the last one closes")
	screen.close()
	await process_frame
	await process_frame
	check(not paused, "a wiki opened as the last one closed resumes the game")
	DirAccess.remove_absolute(ELWikiScreen.SETTINGS)
	if not saved.is_empty():
		var file := FileAccess.open(ELWikiScreen.SETTINGS, FileAccess.WRITE)
		file.store_buffer(saved)
		file.close()
	print("wiki check: %d pages per language, %d links, %d failures" % [keys.en.size(), links, failures.size()])
	quit(1 if not failures.is_empty() else 0)

## Encyclopedia pages of the installed games (Steam copies are found
## automatically; otherwise pass `-- --wiki-el1=<folder> --wiki-el2=<folder>`).
func _catalog(screen: ELWikiScreen, shots: String) -> void:
	var folders := ELContentLibrary.steam_folders()
	for arg: String in OS.get_cmdline_user_args():
		for edition: String in ["el1", "el2"]:
			if arg.begins_with("--wiki-%s=" % edition): folders[edition] = arg.get_slice("=", 1)
	if folders.is_empty():
		print("wiki check: no installed game; encyclopedia pages not checked")
		return
	var profiles := {}
	for edition: String in folders:
		var profile := ELProfile.new()
		check(profile.mount(edition, folders[edition]), "%s mounts from %s" % [edition, folders[edition]])
		profiles[edition] = profile
	ELWikiScreen.profiles = profiles
	screen._content.clear()
	for lang: String in ELWikiData.LANGUAGES:
		screen.set_language(lang)
		var catalog := ELWikiCatalog.build(profiles, lang)
		check(catalog.pages.size() > 100, "%s has encyclopedia pages" % lang)
		var keys := {}
		for row: Dictionary in catalog.pages: keys[row.key] = true
		check(keys.size() == catalog.pages.size(), "%s: every encyclopedia page has its own name" % lang)
		var link := RegEx.create_from_string("wiki://([a-z0-9-]+)")
		for row: Dictionary in catalog.pages:
			for found: RegExMatch in link.search_all(row.html):
				check(keys.has(found.get_string(1)), "%s: %s links to %s" % [lang, row.key, found.get_string(1)])
		if profiles.size() > 1:
			var cards: Dictionary = guide_cards.get(lang, {})
			for target: String in cards:
				check(keys.has(target), "%s/%s links to %s" % [lang, cards[target], target])
		for kind: String in ELWikiCatalog.KINDS:
			screen.navigate(ELWikiCatalog.LISTS[kind])
			check(screen.page == ELWikiCatalog.LISTS[kind], "%s: the %s list opens" % [lang, kind])
		if profiles.size() > 1:
			var merged := 0
			var single := 0
			for row: Dictionary in catalog.pages:
				if row.kind == "list": continue
				if row.games.size() > 1: merged += 1
				else: single += 1
			check(merged > 100 and single > 0, "%s: cards of both games share a page, others name their game" % lang)
	_languages(profiles, folders)
	screen.set_language("en")
	# Story pages show their heroes' models from the installed games.
	for story: String in ["diamanda", "white-lord"]:
		screen.navigate(story)
		check(screen._preview != null and screen._preview.model != null, "the %s page shows its hero" % story)
	await _map_objects(screen, profiles, shots)
	var creature := ""
	var sorcery := ""
	var artifact_creature := ""
	var two_models := ""
	for row: Dictionary in screen._pages():
		if creature.is_empty() and row.get("kind") == "creature": creature = row.key
		if sorcery.is_empty() and row.get("kind") == "card": sorcery = row.key
		if artifact_creature.is_empty() and row.get("kind") == "creature" and row.category == ELWikiCatalog.LISTS.artifacts: artifact_creature = row.key
		if two_models.is_empty() and row.get("models", []).size() > 1: two_models = row.key
	for key: String in [creature, artifact_creature]:
		if key.is_empty(): continue
		screen.navigate(key)
		await process_frame
		check(screen._preview != null and screen._preview.model != null, "%s: a creature page shows the live model" % key)
	if screen._preview != null:
		var preview := screen._preview
		var display_size := preview.size * (preview.get_viewport().get_final_transform() * preview.get_global_transform_with_canvas()).get_scale().abs()
		var render_size := Vector2(preview.viewport.size)
		var expected_scale := minf(2.0, ELWikiPreview.MAX_RENDER_SIDE / maxf(display_size.x, display_size.y))
		check(render_size.distance_to((display_size * expected_scale).round()) <= 1.0, "the wiki renders above the display size with the same aspect ratio")
		check(preview._picture.texture == preview.viewport.get_texture(), "the wiki displays the supersampled viewport")
		var before := screen._preview.pivot.rotation.y
		screen._preview.turn(Vector2(60, 0))
		check(not is_equal_approx(before, screen._preview.pivot.rotation.y), "dragging turns the model")
		var distance := screen._preview.camera.position.z
		screen._preview.zoom(0.8)
		check(screen._preview.camera.position.z < distance, "the wheel zooms")
		# Zoomed in all the way and turned, the model stays in its frame (#262).
		screen._preview.zoom(0.01)
		check(_framed(screen._preview) > 0.0, "zoomed in all the way, the model stays in its frame")
		screen._preview.turn(Vector2(140, 250))
		check(_framed(screen._preview) > 0.0, "turned from above, the model stays in its frame")
		screen._preview.reset_view()
	await _shot(shots, "artifact-creature")
	# The orc shaman's torch particles once shrank him to a speck (#262):
	# models open filling much of their frame, and never beyond it.
	if not profiles.is_empty():
		screen.navigate("card-orsh")
		for i in 3: await process_frame
		check(screen._preview != null and screen._preview.model != null and _framed(screen._preview) > 0.5,
			"card-orsh: the shaman fills much of his frame")
	if profiles.has("el1"):
		# An air wall: its lower half is see-through cloth in soft alpha, which
		# the preview blends (an alpha cut-off would drop it).
		screen.navigate("card-wlbz")
		for i in 4: await process_frame
		var blended := false
		var effects: Node = null
		if screen._preview != null:
			effects = screen._preview.viewport.get_node_or_null("Effects")
			for part: Node in screen._preview.model.get_children():
				if part is MeshInstance3D and part.material_override is StandardMaterial3D:
					blended = blended or part.material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		check(blended, "card-wlbz: the air wall's see-through skin is blended")
		check(effects is ELCombatEffects, "card-wlbz: the creature's own particles run with its clips")
		await _shot(shots, "air-wall")
	if not two_models.is_empty():
		screen.navigate(two_models)
		await process_frame
		check(screen._visual.get_child(0) is HBoxContainer, "%s: both editions' models can be shown" % two_models)
		await _shot(shots, "two-models")
	if profiles.has("el2"):
		screen.navigate("card-orwr")
		await process_frame
		_check_animations(screen)
		await _shot(shots, "creature-animation-controls")
	screen.navigate(sorcery)
	check(screen._preview == null and screen._visual.visible, "%s: a spell page shows its icon" % sorcery)
	await _shot(shots, "spell")
	screen.set_language("ru")
	screen.navigate("all-creatures")
	await _shot(shots, "ru-creature-list")
	screen.set_language("en")

## Guides with `!objects` lines: every map object they name has a model in
## its installed game, the page shows them beside the article (one at a time,
## with a choice), and an object link in the article picks that one.
## How much of its frame the preview's model fills (its outline's larger
## share of the view's width or height); 0 when any of it is outside.
func _framed(preview: ELWikiPreview) -> float:
	var size := Vector2(preview.viewport.size)
	var low := Vector2.INF
	var high := -Vector2.INF
	for point in ELWikiPreview.outline(preview.model):
		if preview.camera.is_position_behind(point): return 0.0
		var seen := preview.camera.unproject_position(point)
		if seen.x < -1.0 or seen.y < -1.0 or seen.x > size.x + 1.0 or seen.y > size.y + 1.0: return 0.0
		low = low.min(seen)
		high = high.max(seen)
	return maxf((high.x - low.x) / size.x, (high.y - low.y) / size.y)

func _map_objects(screen: ELWikiScreen, profiles: Dictionary, shots: String) -> void:
	var named := 0
	for lang: String in ELWikiData.LANGUAGES:
		for row: Dictionary in ELWikiData.PAGES[lang]:
			for object: Array in row.get("objects", []):
				named += 1
				check(ELWikiHtml.object_id("%s/%s" % [object[0], object[1]]) != "", "%s/%s: %s/%s is a valid object" % [lang, row.key, object[0], object[1]])
				if not profiles.has(object[0]) or lang != "en": continue
				if ELWikiPreview.is_flat(str(object[1])):
					check(ELWikiPreview.flat_picture(profiles[object[0]], object[1]) != null, "%s: picture %s/%s exists" % [row.key, object[0], object[1]])
					continue
				var model := str(ELWikiPreview.object_row(profiles[object[0]], object[1]).get("Model", ""))
				check(not model.is_empty() and ELModel.prepare(profiles[object[0]], model).is_empty(), "%s: map object %s/%s has a model" % [row.key, object[0], object[1]])
	check(named > 0, "guides show map objects")
	for lang: String in ELWikiData.LANGUAGES:
		screen.set_language(lang)
		screen.navigate("map-objects")
		await process_frame
		check(screen._preview != null and screen._preview.model != null, "%s: map-objects shows a map object's model" % lang)
		check("[url=object:" in ELWikiHtml.to_bbcode(str(screen._entry("map-objects").html)), "%s: map-objects links its objects" % lang)
		if screen._objects.size() < 2: continue
		check(screen._object_choice != null and screen._object_choice.item_count == screen._objects.size(), "%s: every map object can be chosen" % lang)
		var last: Array = screen._objects.back()
		var before: ELModel = screen._preview.model
		screen._link("object:%s/%s" % [last[0], last[1]])
		await process_frame
		check(screen._object_choice.selected == screen._objects.size() - 1 and screen._preview.model != before, "%s: an object link shows that object" % lang)
		await _shot(shots, "%s-map-objects" % lang)
	screen.set_language("en")

## Encyclopedia pages are in one language only: the wiki's when the games'
## texts are in it, otherwise the games' own, with a note in the wiki's
## language. Checked with the installed games and with a copy of them whose
## texts are all Latin (standing in for English data). The corrected card
## texts appear on the pages.
func _languages(profiles: Dictionary, folders: Dictionary) -> void:
	var latin := {}
	var cyrillic := RegEx.create_from_string("[\\x{0400}-\\x{04FF}]")
	for edition: String in profiles:
		var copy := ELProfile.new()
		if not copy.mount(edition, folders[edition]): continue
		for key: Variant in copy.texts.keys():
			if cyrillic.search(str(copy.texts[key])) != null: copy.texts[key] = "Text %s" % key
		latin[edition] = copy
	var cells := RegEx.create_from_string("<(h1|h2|h3|th|td)[^>]*>(.*?)</\\1>")
	var markup := RegEx.create_from_string("<code>.*?</code>|<[^>]+>")
	# Russian pages may still show the edition numerals I and II.
	var foreign := {"en": cyrillic, "ru": RegEx.create_from_string("\\b(?!II\\b)[A-Za-z]{2,}")}
	for setup: Array in [["installed", profiles], ["latin", latin]]:
		var games: Dictionary = setup[1]
		var spoken := {}
		for edition: String in games: spoken[ELWikiCatalog.text_language(games[edition])] = true
		for lang: String in ELWikiData.LANGUAGES:
			var catalog := ELWikiCatalog.build(games, lang)
			var expected: String = spoken.keys()[0] if spoken.size() == 1 else lang
			check(catalog.language == expected, "%s games, %s wiki: pages in %s" % [setup[0], lang, expected])
			var note := ELWikiCatalog._e(str(ELWikiCatalog.LABELS[lang].data_note))
			var mixed: Array[String] = []
			var noted := 0
			for row: Dictionary in catalog.pages:
				var shown: Array = [str(row.title)]
				for cell: RegExMatch in cells.search_all(row.html): shown.append(markup.sub(cell.get_string(2), "", true))
				for text: String in shown:
					if foreign[catalog.language].search(text) != null: mixed.append("%s: %s" % [row.key, text.left(50)])
				if note in row.html: noted += 1
			check(mixed.is_empty(), "%s games, %s wiki: titles, headings and tables are all in %s%s" % [setup[0], lang, catalog.language, "" if mixed.is_empty() else " (%s)" % mixed[0]])
			if catalog.language != lang: check(noted == catalog.pages.size(), "%s games, %s wiki: every page says it is in the games' language" % [setup[0], lang])
			else: check(noted == 0, "%s games, %s wiki: no language note" % [setup[0], lang])
			if setup[0] != "installed": continue
			var pages := {}
			for row: Dictionary in catalog.pages: pages[row.key] = row.html
			var fixed := {"en": {"card-twst": "Regeneration cannot save the creature", "card-frnt": "The caster takes no damage",
				"card-oue2": "Rest, pay 1+X ether: gain copy", "card-oue3": "Rest, pay 2+X ether: destroy target"},
				"ru": {"card-twst": "Регенерация не спасает создание", "card-frnt": "Сотворивший заклинание урона не получает",
				"card-oue2": "Отдых, 1 + X квантов эфира", "card-oue3": "Отдых, 2+X квантов эфира"}}
			for key: String in fixed[catalog.language]:
				if key != "card-twst" and not games.has("el2"): continue
				check(fixed[catalog.language][key] in str(pages.get(key, "")), "%s wiki: %s shows its corrected text" % [lang, key])
			if games.has("el2"):
				check(not "Rest, pay 2+X" in str(pages.get("card-oue2", "")) and not "2 + X квантов" in str(pages.get("card-oue2", "")), "%s wiki: the Spellweaver's old price is gone" % lang)
	# English originals, whichever language is installed.
	check(ELTextFixes.apply("el1", "TWSTTt", "Destroy target creature, where X is the power of the destroyed creature").ends_with("Regeneration cannot save the creature"), "Twister's English text is completed")
	check("The caster takes no damage" in ELTextFixes.apply("el2", "FRNTTt", "Destroy all creatures, where X is the number of destroyed creatures"), "Fury of Nature's English text is completed")
	check(not "takes no damage" in ELTextFixes.apply("el1", "FRNTTt", "Destroy all creatures, where X - number of destroyed creatures"), "the first game's Fury of Nature keeps its own correction")
	for key: String in ["OUE2Tt", "Ab337"]:
		check(ELTextFixes.apply("el2", key, "Rest, pay 2+X ether: gain copy of target enchantment") == "Rest, pay 1+X ether: gain copy of target enchantment", "%s: the Spellweaver copies for 1+X" % key)
	for key: String in ["OUE3Tt", "Ab338"]:
		check(ELTextFixes.apply("el2", key, "Rest, pay 1+X ether: destroy target enchantment") == "Rest, pay 2+X ether: destroy target enchantment", "%s: the Spellshifter copies for 2+X" % key)
	check(ELTextFixes.apply("el2", "OUE2Tt", "Rest, pay 1+X ether: gain copy") == "Rest, pay 1+X ether: gain copy", "the 1.03 Spellweaver text stays as it is")

func _check_animations(screen: ELWikiScreen) -> void:
	var preview := screen._preview
	check(preview != null, "Orc Warrior has an animation preview")
	if preview == null: return
	var controls := preview.get_parent().get_child(preview.get_index() + 1) as HBoxContainer
	check(controls != null, "The animation menu and Play button appear below the model")
	if controls == null: return
	var options := controls.get_child(0) as OptionButton
	var play := controls.get_child(1) as Button
	var settings := ELSettings.new()
	settings.load_file()
	var volume := float(settings.values.get("effects", 0.8))
	for label: String in ["Attack", "Death", "Idle"]:
		var index := -1
		for i in options.item_count:
			if options.get_item_text(i) == label:
				index = i
				break
		check(index >= 0, "Orc Warrior offers %s" % label)
		if index < 0: continue
		options.select(index)
		play.pressed.emit()
		check(preview.model.clip == options.get_selected_metadata(), "Play starts the %s clip" % label)
		if label == "Idle" or volume <= 0.0:
			check(not preview._sound.playing, "%s stops the previous sound" % label)
		else:
			check(preview._sound.playing and preview._sound.stream is AudioStreamWAV, "%s plays an original creature sound" % label)
