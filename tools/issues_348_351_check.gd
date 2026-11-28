extends SceneTree
## Regression check for #348 and #351:
##
## - #348 Evasive creatures (only walls may block them) show the Evasive
##   ability icon over their figure, as in both originals. The second game
##   marks them in its creature table; the first game has no such mark and
##   names the Aviak Assassin, the Night Wolf and the Ghost Wolf in its rules,
##   and draws their icon all the same. Every creature of both games is
##   checked: each table ability with an icon gets that icon over the figure
##   and on the encyclopaedia/arena card readout.
## - #351 first game: a right press on the specialisation plate of the
##   HeroScreen holds the specialisation's name and description up until the
##   button is let go, like the skill tooltip beside it. The second game shows
##   its description as the inventory's hover tooltip already.
##
##   godot --headless --path game --script ../tools/issues_348_351_check.gd [-- --shots=<folder>]
##
## With --shots (and a window, not --headless) the battle figure of an Aviak
## Assassin and the held specialisation tooltip are saved as PNGs. Needs the
## games' files (user://profiles.json); a game without them is skipped. The
## first-game save folder is restored afterwards.

var failures := 0
var shots := ""

## Ability icon bit (T_CREATURE_ICON_<bit+1>) of each table flag that has one.
const FLAG_BITS := {"NoAttack": 2, "Fly": 3, "FS": 4, "Trample": 5, "Restless": 6, "Lifetap": 7, "Regen": 8,
	"Discard": 9, "Disenchant": 10, "Destroy": 11, "NoUntap": 12, "UB": 13, "NSS": 14, "Berserk": 15,
	"TeamAttack": 16, "Elusive": 17}
const EVASIVE := 17

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	await process_frame
	for edition: String in ["el1", "el2"]:
		await _icons(edition)
	await _spec_tooltip()
	print("ISSUES 348 351: %d failure(s)" % failures)
	quit(int(failures > 0))

func _windowed() -> bool:
	return not shots.is_empty() and DisplayServer.get_name() != "headless"

func _shot(name: String) -> void:
	if not _windowed(): return
	var path := shots.path_join(name + ".png")
	root.get_texture().get_image().save_png(path)
	print("SHOT: " + path)

# --- #348 ------------------------------------------------------------------------

static func _table_flags(row: Dictionary) -> Array[String]:
	var raw: Variant = row.get("Flags", [])
	var list: Array = raw if raw is Array else ([raw] if not str(raw).is_empty() else [])
	var result: Array[String] = []
	for value: Variant in list: result.append(str(value).strip_edges())
	return result

## The icon bits a creature's printed abilities call for.
static func _expected_bits(code: String, flags: Array[String]) -> Array[int]:
	var result: Array[int] = []
	for flag: String in flags:
		var base := flag.get_slice("(", 0)
		if base == "Regen" and int(flag.get_slice("(", 1).trim_suffix(")")) <= 0: continue
		if FLAG_BITS.has(base) and not result.has(int(FLAG_BITS[base])): result.append(int(FLAG_BITS[base]))
	if code in ELCatalog.WALL_BLOCKED and not result.has(EVASIVE): result.append(EVASIVE)
	return result

func _icons(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: no %s files configured" % edition)
		view.queue_free()
		await frames(2)
		return
	var profile: ELProfile = view.profiles[edition]
	var players := [{"faction": "Green", "level": 3, "cards": ELCatalog.available_cards(profile, "Green").slice(0, 8)},
		{"faction": "Red", "level": 3, "cards": ELCatalog.available_cards(profile, "Red").slice(0, 8)}]
	view._start(edition, {"arena": ELDuelMatch.arenas(profile)[0], "adventure": true, "players": players})
	view.demo = false
	await frames(10)
	var duel: ELDuel = view.duel
	if duel == null:
		check(false, "%s: a battle starts for the icon checks" % edition)
		view.queue_free()
		return
	var side := duel.active_side()
	for id: int in duel.creatures.keys(): duel._remove_creature(id, "unsummon")
	var rows := profile.table("CombatCreatures")
	var missing: Array[String] = []
	var readout: Array[String] = []
	var checked := 0
	for code: String in rows:
		if not profile.table("CombatSpells").has(code): continue
		var known := duel.creatures.keys()
		duel._summon(side, code)
		var id := -1
		for key: int in duel.creatures:
			if not known.has(key): id = key
		if id < 0: continue
		checked += 1
		var flags := _table_flags(rows[code])
		var shown: Array = view._ability_marks(id, duel.creatures[id])
		var cards := ELEncyclopaedia.ability_icons(profile, code)
		for bit: int in _expected_bits(code, flags):
			if not shown.has(ELCombatSymbols.ICON_CODES[bit]): missing.append("%s %s" % [code, profile.text("T_CREATURE_ICON_%02dC" % (bit + 1)).strip_edges()])
			if not cards.has(bit): readout.append("%s %s" % [code, profile.text("T_CREATURE_ICON_%02dC" % (bit + 1)).strip_edges()])
		duel._remove_creature(id, "unsummon")
	check(checked > 50 and missing.is_empty(), "%s #348: every creature's abilities show their icon over the figure (%d creatures; missing %s)" % [edition, checked, missing])
	check(readout.is_empty(), "%s #348: and on the card readout (missing %s)" % [edition, readout])
	for code: String in ELCatalog.WALL_BLOCKED:
		check(ELEncyclopaedia.ability_icons(profile, code).has(EVASIVE), "%s #348: %s (%s) has the Evasive icon on its card readout" % [edition, code, profile.text(str(profile.table("CombatSpells").get(code, {}).get("Name", code)))])
	# The figure on the field: an Aviak Assassin, rested and ready.
	var assassin := -1
	var known := duel.creatures.keys()
	duel._summon(side, "AVAS")
	for key: int in duel.creatures:
		if not known.has(key): assassin = key
	duel.creatures[assassin].sick = false
	duel.creatures[assassin].resting = false
	view._refresh()
	await frames(20)
	var icons: Array = view.creature_icons(assassin)
	check(icons.has(ELCombatSymbols.ICON_CODES[EVASIVE]) and icons.has(ELCombatSymbols.ICON_CODES[3]),
		"%s #348: the Aviak Assassin's figure shows Flying and Evasive (%s)" % [edition, icons])
	var figure: Dictionary = view.figure_rows(assassin)
	check((figure.get("icons", []) as Array).has(ELCombatSymbols.ICON_CODES[EVASIVE]), "%s #348: the drawn icon row holds Evasive (%s)" % [edition, figure.get("icons", [])])
	check(view.icon_tip_text(EVASIVE).begins_with(profile.text("T_CREATURE_ICON_18C").strip_edges()), "%s #348: its tooltip names Evasive (%s)" % [edition, view.icon_tip_text(EVASIVE).replace("\n", " / ")])
	if _windowed():
		# Once the summoning glow has faded: the whole view, and the figure's
		# readout enlarged as in the report's picture.
		await frames(150)
		_shot("%s_aviak_assassin_icons" % edition)
		var area: Rect2 = view.symbols.figure_rect(view.figure_rows(assassin)).grow(24)
		var image := root.get_texture().get_image()
		var scale := Vector2(image.get_size()) / root.get_visible_rect().size
		var cut := Rect2i(Vector2i(area.position * scale), Vector2i(area.size * scale)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		if cut.has_area():
			var crop := image.get_region(cut)
			crop.resize(cut.size.x * 4, cut.size.y * 4, Image.INTERPOLATE_NEAREST)
			crop.save_png(shots.path_join("%s_aviak_assassin_readout.png" % edition))
	view.queue_free()
	await frames(2)

# --- #351 ------------------------------------------------------------------------

func _backup(folder: String) -> Dictionary:
	var files := {}
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder): files[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return files

func _restore(folder: String, files: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file: String in DirAccess.get_files_at(folder):
		if not files.has(file): DirAccess.remove_absolute(folder.path_join(file))
	for file: String in files:
		var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if out != null: out.store_buffer(files[file])

func _spec_tooltip() -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	await frames(3)
	if not view.profiles.has("el1"):
		print("SKIP: no el1 files configured")
		view.queue_free()
		return
	var profile: ELProfile = view.profiles.el1
	var campaign := ELCampaign.new()
	campaign.load_campaign(profile, "Good")
	var row: Dictionary = campaign.scenarios[0].duplicate()
	row.campaign = "Good"
	var saves := _backup(ELSaveSlots.folder("el1"))
	var tutorial: bool = view.settings.values.get("show_tutorial", true)
	view.settings.values.show_tutorial = false
	ELFirstTutorial.for_settings(view.settings).persist = false
	await view._begin_campaign("el1", row, 1)
	var map: ELAdventureView = view.campaign_view
	if map == null:
		check(false, "el1 #351: the first mission opens")
		_restore(ELSaveSlots.folder("el1"), saves)
		view.queue_free()
		return
	await frames(5)
	if map.tutorial_panel != null and map.tutorial_panel.visible: map.tutorial_panel.close()
	var state := map.state
	var hero := {}
	for item: Dictionary in state.objects.values():
		if item.get("alive", false) and item.get("type") == "hero" and int(item.get("owner", -1)) == state.current_player and hero.is_empty(): hero = item
	var spec := ""
	for code: String in profile.table("HeroesSpecs"):
		if code != "NONE" and not profile.text(str(profile.table("HeroesSpecs")[code].get("Desc", ""))).strip_edges().is_empty():
			spec = code
			break
	var name := profile.text(str(profile.table("HeroesSpecs").get(spec, {}).get("Name", ""))).strip_edges()
	var about := profile.text(str(profile.table("HeroesSpecs").get(spec, {}).get("Desc", ""))).strip_edges()
	var kept: Variant = hero.get("specialization", "NONE")
	hero.specialization = spec
	map.open_hero_screen(int(hero.uid))
	await frames(3)
	var screen: ELHeroScreenView = map.hero_screen
	check(screen != null, "el1 #351: the HeroScreen opens")
	if screen != null:
		var plate := screen.spec_rect(0)
		var point := plate.get_center() + Vector2(60, 0)
		check(screen.right_press(point) and screen.skill_tip != null, "el1 #351: a right press on the specialisation (%s) holds a tooltip up" % name)
		var shown := ""
		if screen.skill_tip != null: shown = (screen.skill_tip.get_child(0) as Label).text
		check(shown.begins_with(name) and shown.contains("\n") and shown.contains(about), "el1 #351: it reads the name, then the description (%s)" % shown.replace("\n", " / "))
		if _windowed() and screen.skill_tip != null:
			var global := screen.sheet.get_global_transform() * point
			Input.warp_mouse(global)
			await frames(6)
			_shot("el1_specialisation_tooltip")
		screen.right_release()
		check(screen.skill_tip == null, "el1 #351: letting the button go closes it")
		check(screen.spec_tip_at(Vector2(point.x, plate.end.y + 2)).is_empty() and screen.spec_tip_at(Vector2(point.x, plate.position.y - 2)).is_empty(),
			"el1 #351: just above or below the plate no specialisation tooltip shows")
		hero.specialization = "NONE"
		screen.refresh()
		check(not screen.right_press(point), "el1 #351: a hero without a specialisation shows none")
		screen.right_release()
		screen.cancel()
		await frames(2)
	# The same hero panel on the spellbook (laboratory art) screen.
	hero.specialization = spec
	map._open_spellbook()
	await frames(3)
	var book: ELFirstBookView = map.spellbook as ELFirstBookView
	check(book != null, "el1 #351: the spellbook screen opens")
	if book != null:
		var point := book.spec_rect(0).get_center()
		check(book.right_press(point) and book.skill_tip != null and (book.skill_tip.get_child(0) as Label).text.begins_with(name),
			"el1 #351: a right press on the spellbook screen's specialisation plate shows it too")
		book.right_release()
		map._close_spellbook()
		await frames(2)
	hero.specialization = kept
	view.settings.values.show_tutorial = tutorial
	_restore(ELSaveSlots.folder("el1"), saves)
	view.queue_free()
	await frames(2)
