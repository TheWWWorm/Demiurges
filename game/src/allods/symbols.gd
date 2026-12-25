class_name ELAllodsSymbols
extends RefCounted
## Symbols for the island triggers and states the two games have no picture
## for: a last wish, an aura, a sharpened eye, a borrowed life. They stand in
## the same row as the original 16 px glyphs, over a figure and on a card
## face. Whatever the originals can already say keeps the original glyph.
## The pictures are our own: see art_sources/allods-ability-icons.

const SHEET := "res://assets/allods/ability-symbols.png"
const CELL := 128.0
const COLUMNS := 8
## Rows of the table are codes from here on, far above the original sheet's.
const FIRST := ELCombatSymbols.EXTRA

## key: [cell of the sheet, caption, what it means in general]. The order is
## the order in a row. Captions are ELAllodsText keys.
const TABLE := {
	"rune": [26, "Prepared rune", "Another way to cast a spell of this book, for its own price."],
	"cast": [1, "Cast", "Takes effect once, when the creature is summoned."],
	"death": [0, "Death", "Takes effect when the creature dies."],
	"aura": [2, "Aura", "Works for as long as the creature is in play."],
	"action": [3, "Action", "The creature can shoot. Select it to find the ability."],
	"attack": [4, "Attack", "Cast during your attack."],
	"defence": [5, "Defence", "Cast during your defence."],
	"either": [6, "Either", "Cast during your attack or your defence."],
	"growth": [7, "Growth", "Grows stronger when others die."],
	"fury": [8, "Fury", "Fights harder when wounded."],
	"guard": [5, "Skilled guard", "Strikes first while blocking."],
	"reach": [9, "Blocks flyers", "Can block flying creatures."],
	"sight": [10, "Sees the elusive", "Can block Elusive creatures."],
	"no_block": [11, "Cannot block", ""],
	"boost": [12, "Strengthened", "%+d/%+d for a time."],
	"weaken": [13, "Weakened", "%+d/%+d for a time."],
	"doomed": [14, "Borrowed life", "Dies at the end of this attack."],
	"return": [15, "Returns to the hand", ""],
	"ward": [16, "Protected from magic", ""],
	"hide": [17, "Thick hide", ""],
	"cloak": [18, "Hidden", ""],
	"lightning": [19, "Lightning", ""],
	"heal": [20, "Healing", ""],
	"steps": [21, "Quiet steps", ""],
	"slow": [22, "Slowed", ""],
	"amulet": [27, "Ominous amulet", ""],
	"ether": [23, "Extra ether", "%+d ether at the start of the next turn."],
	"claw": [24, "Cheaper spell", ""],
	"sealed": [25, "Feeble mind", ""],
}
## The creatures that have a symbol of their own, besides those named by the
## timing of their card, and the enchantments that give one to the wearer.
const CREATURES := {"IC30": "growth", "IL02": "fury", "IC12": "guard", "IC09": "reach", "IC06": "sight"}
const WORN := {"IE08": "action", "IE13": "reach", "IL11": "sight", "IE07": "no_block", "IS09": "return", "IE12": "ward",
	"IE02": "hide", "IE20": "cloak", "IL10": "cloak", "IE03": "lightning", "IE04": "heal", "IE19": "steps",
	"IE18": "slow", "IL12": "amulet"}
const TIMING := {"Cast": "cast", "Death": "death", "Aura": "aura", "Action": "action", "Attack": "attack", "Defence": "defence", "Either": "either"}
# Original glyphs these rules can call for (ELCombatSymbols.ICON_CODES).
const CANNOT_ATTACK := 16
const FIRST_STRIKE := 18
const READY := 28

static var _sheet: Texture2D
static var _missing := false

## Loaded on the first use, so a game without the islands never reads it.
static func sheet() -> Texture2D:
	if _sheet == null and not _missing:
		_missing = not ResourceLoader.exists(SHEET)
		if not _missing: _sheet = with_mipmaps(load(SHEET))
	return _sheet

## Import settings are not kept in the repository, so a fresh checkout imports
## the sheet without mipmaps and the symbols would shimmer at battle size.
static func with_mipmaps(texture: Texture2D) -> Texture2D:
	var image := texture.get_image()
	if image == null or image.has_mipmaps(): return texture
	if image.is_compressed(): image.decompress()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static var _keys: Array = TABLE.keys()
static var _codes := {}

static func code_of(key: String) -> int:
	if _codes.is_empty():
		for row in _keys.size(): _codes[_keys[row]] = FIRST + row
	return _codes[key]

static func key_of(code: int) -> String:
	var row := code - FIRST
	return _keys[row] if row >= 0 and row < _keys.size() else ""

static func region(code: int) -> Rect2:
	var cell: int = TABLE[key_of(code)][0]
	return Rect2(cell % COLUMNS * CELL, cell / COLUMNS * CELL, CELL, CELL)

# Over a figure --------------------------------------------------------------

## The icon row of creature `c`: the original glyphs, put right where an
## island rule changes what they say, then the symbols of the islands.
static func creature_row(d: ELAllodsDuel, id: int, c: Dictionary, native: Array) -> Array:
	if d.in_plane(id) or not c.has("card"): return native
	var row := native.duplicate()
	_put(row, READY, row.has(READY) or d._hasty(c))
	_put(row, FIRST_STRIKE, d.has_flag(id, "FS"))
	# The Tunnel Golem without an enchantment of its owner's.
	if c.card == "IC17" and not c.enchantments.any(func(e: Dictionary) -> bool: return e.owner == c.owner and d._enchantment_active(id, e.card)): _put(row, CANNOT_ATTACK, true)
	# This runs for every figure on every frame: gather first, sort after.
	var codes: Array[int] = []
	var own := own_symbol(d.entry(c.card), c.card)
	# A summons is spent as the creature arrives. While a guard is blocking
	# the original glyph says it.
	if not own.is_empty() and own != "cast" and (own != "guard" or not d.has_flag(id, "FS")): codes.append(code_of(own))
	for effect: Dictionary in c.enchantments:
		if not WORN.has(effect.card): continue
		var code := code_of(WORN[effect.card])
		if not codes.has(code): codes.append(code)
	if not c.get("temporary", []).is_empty():
		if _passing(c, 1) != Vector2i.ZERO: codes.append(code_of("boost"))
		if _passing(c, -1) != Vector2i.ZERO: codes.append(code_of("weaken"))
	if c.get("scroll", -1) >= d.turn_serial: codes.append(code_of("doomed"))
	codes.sort()
	row.append_array(codes)
	return row

static func _put(row: Array, code: int, wanted: bool) -> void:
	if row.has(code) == wanted: return
	if not wanted:
		row.erase(code)
		return
	var place := ELCombatSymbols.ICON_CODES.find(code)
	for at in row.size():
		if ELCombatSymbols.ICON_CODES.find(row[at]) > place:
			row.insert(at, code)
			return
	row.append(code)

## The symbol a creature's own card gives it, or "".
static func own_symbol(info: Dictionary, card: String) -> String:
	if info.get("type") != "Creature": return ""
	if CREATURES.has(card): return CREATURES[card]
	var timing := str(info.get("timing", ""))
	return TIMING[timing] if timing in ["Cast", "Death", "Aura", "Action"] else ""

## The passing bonuses (sign 1) or penalties (-1) of a creature, added up.
static func _passing(c: Dictionary, sign: int) -> Vector2i:
	var sum := Vector2i.ZERO
	for effect: Dictionary in c.get("temporary", []):
		if effect.get("kind") != "island": continue
		var by := Vector2i(int(effect.get("power", 0)), int(effect.get("toughness", 0)))
		if (by.x + by.y) * sign > 0: sum += by
	return sum

## What waits on a hero and no other place of the screen tells.
static func hero_row(d: ELAllodsDuel, side: int) -> Array:
	var hero: Dictionary = d.heroes[side]
	var row: Array = []
	if int(hero.get("deer", 0)) > 0: row.append(code_of("ether"))
	if hero.get("claw", -1) >= d.turn_serial: row.append(code_of("claw"))
	if d._enchantment_count(side, "IE11") > 0: row.append(code_of("sealed"))
	return row

## The tooltip of a symbol over a figure: its caption and the exact rule of
## the card it comes from; an enchantment speaks with its own name.
static func tip(d: ELAllodsDuel, id: int, code: int) -> String:
	var key := key_of(code)
	if key.is_empty(): return ""
	var ru := d.catalogue().russian
	var caption := ELAllodsText.say(TABLE[key][1], ru)
	var body := ELAllodsText.say(TABLE[key][2], ru)
	if id < 2:
		var hero: Dictionary = d.heroes[id]
		match key:
			"ether": return caption + "\n" + body % int(hero.get("deer", 0))
			"claw": return _card_lines(d, "IS16")
			"sealed": return _worn_lines(d, hero, "IE11")
		return caption
	if not d.creatures.has(id): return (caption + "\n" + body).strip_edges() if not body.contains("%") else caption
	var c: Dictionary = d.creatures[id]
	if key in ["boost", "weaken"]:
		var by := _passing(c, 1 if key == "boost" else -1)
		return caption + "\n" + body % [by.x, by.y]
	if key == "doomed": return caption + "\n" + body
	var lines := PackedStringArray()
	if own_symbol(d.entry(c.card), c.card) == key: lines.append(caption + "\n" + rule_text(d.entry(ELAllodsRunes.dressed(c.card, str(c.get("rune", ""))))))
	for card: String in WORN:
		if WORN[card] != key or d._enchantment_count(id, card) == 0: continue
		var line := _worn_lines(d, c, card)
		if card == "IE02" and d._absorbs(id) == 0: line += "\n" + ELAllodsText.say("Already used this turn.", ru)
		lines.append(line)
	return "\n".join(lines) if not lines.is_empty() else (caption + "\n" + body).strip_edges()

## The text of an enchantment as it was cast: with its rune, if it had one.
static func _worn_lines(d: ELAllodsDuel, wearer: Dictionary, card: String) -> String:
	var said := PackedStringArray()
	for e: Dictionary in wearer.get("enchantments", []):
		if e.card != card: continue
		var line := _card_lines(d, ELAllodsRunes.dressed(card, str(e.get("rune", ""))))
		if not said.has(line): said.append(line)
	return "\n".join(said) if not said.is_empty() else _card_lines(d, card)

static func _card_lines(d: ELAllodsDuel, card: String) -> String:
	return d.card_name(card) + "\n" + str(d.entry(card).get("text", ""))

## A creature's rule without the keywords it opens with ("Flying. ..."):
## those have their own glyphs.
static func rule_text(info: Dictionary) -> String:
	var text := str(info.get("text", ""))
	var cut := text.find(". ")
	return text.substr(cut + 2) if not (info.get("flags", []) as Array).is_empty() and cut > 0 else text

# On a card face -------------------------------------------------------------

## The symbols of a card in the order of a figure's row.
static func card_row(source: ELProfile, card: String) -> Array:
	var row: Array = []
	for number: int in ELEncyclopaedia.ability_icons(source, ELAllodsProfile.base(card)): row.append(ELCombatSymbols.ICON_CODES[number])
	if source is not ELAllodsProfile: return row
	if card.contains(ELAllodsRunes.MARK): row.append(code_of("rune"))
	card = ELAllodsProfile.base(card)
	var info: Dictionary = source.definitions.get(card, {})
	if info.get("type") == "Creature":
		var key := own_symbol(info, card)
		if not key.is_empty(): row.append(code_of(key))
	elif TIMING.has(info.get("timing", "")): row.append(code_of(TIMING[info.timing]))
	return row

## A symbol's name and general meaning, for a card face and its tooltip.
static func card_tip(source: ELProfile, code: int) -> String:
	if code < FIRST:
		var number := ELCombatSymbols.ICON_CODES.find(code) + 1
		return source.text("T_CREATURE_ICON_%02dC" % number).strip_edges() + "\n" + source.text("T_CREATURE_ICON_%02d" % number).strip_edges()
	var ru := ELRemakeText.language(source) == "ru"
	var row: Array = TABLE[key_of(code)]
	return ELAllodsText.say(row[1], ru) + "\n" + ELAllodsText.say(row[2], ru)

## A picture of one symbol from the matching sheet.
static func picture(code: int, native: Texture2D) -> Texture2D:
	var source := sheet() if code >= FIRST else native
	if source == null: return null
	var texture := AtlasTexture.new()
	texture.atlas = source
	texture.region = region(code) if code >= FIRST else ELCombatSymbols.cell_rect(code)
	texture.filter_clip = true
	return texture

## Tooltip labels do not wrap by themselves.
static func wrapped(text: String, width := 54) -> String:
	var lines := PackedStringArray()
	for paragraph: String in text.split("\n"):
		var line := ""
		for word: String in paragraph.split(" "):
			if not line.is_empty() and line.length() + word.length() >= width:
				lines.append(line)
				line = ""
			line += ("" if line.is_empty() else " ") + word
		lines.append(line)
	return "\n".join(lines)
