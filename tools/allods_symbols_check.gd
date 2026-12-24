extends SceneTree
## The symbols of the island triggers and states (ELAllodsSymbols): the sheet,
## the words in both languages, the row over a figure and on a card face, and
## the tooltip under each of them. The original glyphs keep their codes.
##
##   godot --headless --path game --script ../tools/allods_symbols_check.gd [-- --with-lia]
##
## Needs the mounted original games and Evil Islands (EI_REFERENCE).
const Symbols := preload("res://src/allods/symbols.gd")
var checks := 0
var failures := 0

func want(label: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	printerr("FAIL ", label, " GOT ", got, " WANT ", expected)

func _initialize() -> void:
	_sheet()
	var roots: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var lia := OS.get_cmdline_user_args().has("--with-lia")
	for edition: String in ["el1", "el2"]:
		if roots is not Dictionary or not roots.has(edition): continue
		var host := ELProfile.new()
		var book := ELAllodsProfile.new()
		if not host.mount(edition, roots[edition]) or not book.open(host, ELAllodsProfile.paths(host), lia):
			printerr(host.error, book.error)
			quit(2)
			return
		_faces(book)
		_battle(book, lia)
	print("ALLODS SYMBOLS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 and checks > 0 else 1)

func _sheet() -> void:
	var image := Symbols.sheet().get_image() if Symbols.sheet() != null else null
	want("sheet", image != null)
	if image == null: return
	want("mipmaps for small windows", image.has_mipmaps())
	for key: String in Symbols.TABLE:
		var code: int = Symbols.code_of(key)
		var bit := ELCombatSymbols.bit_of(code)
		want("code of " + key, Symbols.key_of(code), key)
		want("bit of " + key, bit >= ELCombatSymbols.ICON_CODES.size() and bit < 64 and ELCombatSymbols.code_of_bit(bit) == code)
		var cell: Rect2 = Symbols.region(code)
		want("drawn " + key, Rect2(Vector2.ZERO, image.get_size()).encloses(cell) and image.get_pixelv(Vector2i(cell.get_center())).a > 0.9)
		want("clear corner of " + key, image.get_pixelv(Vector2i(cell.position)).a, 0.0)
		for text: String in [Symbols.TABLE[key][1], Symbols.TABLE[key][2]]:
			if not text.is_empty(): want("Russian for " + text, ELAllodsText.WORDS.has(text))
	for bit in ELCombatSymbols.ICON_CODES.size():
		var code: int = ELCombatSymbols.ICON_CODES[bit]
		want("original glyph %d" % code, [ELCombatSymbols.bit_of(code), ELCombatSymbols.code_of_bit(bit)], [bit, code])

func _names(row: Array) -> Array:
	return row.map(func(code: int) -> Variant: return code if code < Symbols.FIRST else Symbols.key_of(code))

func _faces(book: ELAllodsProfile) -> void:
	for card: String in book.definitions:
		var info: Dictionary = book.definitions[card]
		var row := _names(Symbols.card_row(book, card))
		if info.type == "Creature":
			if info.timing in Symbols.TIMING and info.timing not in ["Defence", "Attack"]: want("trigger on the face of " + card, row.has(Symbols.TIMING[info.timing]))
			# Only the Spearfighter has nothing to say.
			want("face of " + card, row.is_empty(), card in ["IC07"])
		if info.has("rune_name"): want("rune on the face of " + card, row.has("rune"))
		for code: int in Symbols.card_row(book, card):
			want("face tooltip " + card, Symbols.card_tip(book, code).split("\n", false).size() >= 2)

func _battle(book: ELAllodsProfile, lia: bool) -> void:
	var d := ELAllodsDuel.new()
	var sides := ["D03", "D07"].map(func(key: String) -> Dictionary: return book.choice(key, 8, book.deck_slots(key), []))
	if not d.start(book, 513039, {"players": sides, "first_side": 0, "card_ids": true, "arena": "Green.001"}):
		want("battle", d.error, "")
		return
	var place := func(side: int, card: String) -> int:
		d._summon(side, card)
		return d.next_id - 1
	var row := func(id: int, native: Array = []) -> Array:
		d._refresh_armies()
		return _names(Symbols.creature_row(d, id, d.creatures[id], native))
	var give := func(card: String, id: int, by: int) -> void: d._enchant(card, by, id, ELCatalog.rule(book, card))
	var goblin: int = place.call(0, "IC01")
	want("last wish", row.call(goblin), ["death"])
	want("last wish in words", Symbols.tip(d, goblin, Symbols.code_of("death")).ends_with(str(book.definitions.IC01.text)))
	give.call("IS09", goblin, 0)
	want("portal", row.call(goblin), ["death", "return"])
	d._temporary(goblin, 2, 2, [], 1)
	d._temporary(goblin, -1)
	want("passing change", row.call(goblin), ["death", "boost", "weaken", "return"])
	want("passing numbers", Symbols.tip(d, goblin, Symbols.code_of("boost")).contains("+2/+2") and Symbols.tip(d, goblin, Symbols.code_of("weaken")).contains("-1/"))
	var golem: int = place.call(0, "IC17")
	want("golem without an enchantment", row.call(golem, [20]), [16, 20])
	give.call("IE02", golem, 0)
	want("golem with one", row.call(golem, [20]), [20, "hide"])
	var tiger: int = place.call(1, "IC14")
	want("first strike", row.call(tiger, [18]), [18])
	give.call("IE18", tiger, 0)
	want("first strike lost", row.call(tiger, [18]), ["slow"])
	var keeper: int = place.call(1, "IC12")
	want("guard at rest", row.call(keeper), ["guard"])
	want("no haste yet", row.call(keeper).has(28), false)
	place.call(1, "IC25")
	want("haste from the Sentry", row.call(keeper), [28, "guard"])
	want("not for the other army", row.call(golem).has(28), false)
	d.heroes[0].deer = 2
	d.heroes[1].claw = d.turn_serial
	give.call("IE11", 1, 0)
	want("waiting ether", _names(Symbols.hero_row(d, 0)), ["ether"])
	want("ether in numbers", Symbols.tip(d, 0, Symbols.code_of("ether")).contains("+2"))
	want("claw and weak mind", _names(Symbols.hero_row(d, 1)), ["claw", "sealed"])
	if lia:
		var amulet: int = place.call(0, "IC07")
		give.call("IL12", amulet, 0)
		want("amulet", row.call(amulet), ["amulet"])
	# Every symbol of an enchantment, with its own card's words.
	for card: String in Symbols.WORN:
		if not book.definitions.has(card): continue
		var wearer: int = place.call(0, "IC07")
		give.call(card, wearer, 0)
		var shown: Array = row.call(wearer)
		want("symbol of " + card, shown.has(Symbols.WORN[card]))
		want("words of " + card, Symbols.tip(d, wearer, Symbols.code_of(Symbols.WORN[card])).contains(str(book.definitions[card].text)))
		d._remove_creature(wearer, "exile")
	d.creatures[goblin].scroll = d.turn_serial
	want("borrowed life", row.call(goblin).has("doomed"))
