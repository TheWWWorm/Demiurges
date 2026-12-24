class_name ELAllodsCampaignRules
extends RefCounted
## What the story campaign adds to an adventure map: six script natives, the
## leader who stands in for the main hero, and the runes a hero owns.
## Runes are kept in the hero record: `recipes` lists every one he has, the same
## one as often as he has it, `formulas` those that stand on a card. Each stands
## on one card of its spell, and equal cards are alike, so ["IR03", "IR03"]
## means two of the Fireworks (ELAllodsProfile.sockets). One whose card left the
## book waits and works again when the card is back.
##
##   AlChampion(code [, id])  the main hero's next battle is fought by leader
##                          `code` ("D02"), CHAMPION_LEAD levels above the
##                          hero, or by the hero again with nil. With
##                          the id of a rival only the battle against him is,
##                          and any other leaves the champion waiting.
##                          Kept through a declined battle, a save and a retry,
##                          cleared when the battle ends, before
##                          Local_Hook_OnBattleFinishing. 1, or nil for a
##                          leader this installation lacks
##   AlHasLia()             1 with Lost in Astral, else nil
##   AlRune(code [, count]) gives the main hero a rune ("IR02"), or several. It
##                          stands on a card at once when the book has a free
##                          one of its spell. 1, or nil for a rune this
##                          installation lacks
##   AlRunes()              shows the runes the main hero has and where they
##                          are used; nothing once that has been said
##   AlFlag(name [, value]) a whole number kept for the rest of the campaign;
##                          returns it (0 when never set)
##   AlHour([to, ms])       the time of day on the map, 0 midnight, 0.5 noon; nil
##                          where the layout stops the clock. With `to` the
##                          clock runs forward to that hour in `ms`, seen by
##                          the player even with the day/night cycle off
##   AlLens([distance, angle]) the view that lines are spoken in, for what is
##                          too large for the usual close one: the camera's
##                          distance and its degrees below the horizon. The
##                          usual one again without arguments
const NATIVES: Array[String] = ["AlChampion", "AlHasLia", "AlRune", "AlRunes", "AlFlag", "AlHour", "AlLens"]
const CHAMPION := "AL_CHAMPION"
const CHAMPION_LEAD := 2
const RIVAL := "AL_CHAMPION_RIVAL"
const FLAG := "AL_FLAG_"
const RUNES_TOLD := "AL_RUNES_TOLD"
const RUNES_CHOICE := "AL_RUNES_CHOICE"
## The most a hero owns of one rune, and a shop sells of one at a visit.
const MAX_RUNES := 16
const RUNES_ON_SALE := 2
const LENS := "AL_LENS"
const LENS_ANGLE := "AL_LENS_ANGLE"
## The hours too dark to fight by: a battle met between them starts at the
## second one. The green and black arenas are nearly black at night.
const NIGHTFALL := 0.72
const FIRST_LIGHT := 0.30

static var _hands: Tween

static func applies(state: ELAdventureSession) -> bool:
	return state != null and state.map != null and state.map.profile is ELAllodsCampaignProfile

static func native(state: ELAdventureSession, name: String, args: Array) -> Array:
	var first: Variant = args[0] if not args.is_empty() else null
	var profile: ELAllodsCampaignProfile = state.map.profile
	match name:
		"AlHasLia": return [1.0 if profile.lia else null]
		"AlChampion":
			state.set_variable(RIVAL, null)
			if first == null:
				state.set_variable(CHAMPION, null)
				return [null]
			if not profile.leaders.has(str(first)): return [null]
			state.set_variable(CHAMPION, str(first))
			if args.size() > 1 and args[1] is float: state.set_variable(RIVAL, args[1])
			return [1.0]
		"AlRune":
			var hero := state.object(state.main_hero)
			var code := str(first)
			if hero.is_empty() or not ELAllodsData.RUNES.has(code) or not profile.definitions.has(code): return [null]
			var given: Array = []
			for n in maxi(1, int(args[1]) if args.size() > 1 and args[1] is float else 1): given.append(code)
			_show_runes(state, "You have a new rune:" if given.size() == 1 else "You have new runes:", given)
			take_runes(state, hero, given)
			return [1.0]
		"AlRunes":
			var hero := state.object(state.main_hero)
			var known: Array = hero.get("recipes", [])
			if known.is_empty() or state.variables.values.get(RUNES_TOLD) != null: return [null]
			_show_runes(state, "Zak has a rune:" if known.size() == 1 else "Zak has these runes:", known)
			_tell_runes(state, hero, str(known[0]))
			return [1.0]
		"AlFlag":
			var key := FLAG + str(first)
			if args.size() > 1: state.set_variable(key, float(int(args[1])) if args[1] is float or args[1] is int else (1.0 if args[1] else 0.0), true)
			var value: Variant = state.variables.values.get(key)
			return [value if value is float else float(value) if value is int else 0.0]
		"AlHour":
			if profile.fixed_phase(state.map.id) >= 0.0 and _held != state.map.id and (_hands == null or not _hands.is_running()): return [null]
			if first is float: _turn_clock(profile, state.map.id, fposmod(first, 1.0), float(args[1]) / 1000.0 if args.size() > 1 and args[1] is float else 0.0)
			return [profile._hours[state.map.id] if _held == state.map.id else hour()]
		"AlLens":
			state.set_variable(LENS, float(first) if first is float else null)
			state.set_variable(LENS_ANGLE, float(args[1]) if args.size() > 1 and args[1] is float else null)
	return []

## The view of a spoken line: distance and angle, or `usual`.
static func lens(state: ELAdventureSession, usual: Vector2) -> Vector2:
	if not applies(state): return usual
	var distance: Variant = state.variables.values.get(LENS)
	var angle: Variant = state.variables.values.get(LENS_ANGLE)
	return Vector2(distance if distance is float else usual.x, deg_to_rad(angle) if angle is float else usual.y)

# --- Time of day ----------------------------------------------------------------

## The view's clock, or null in a headless check without the game's screen.
static func _clock() -> ELDayNight:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.find_child("DayNight", true, false) as ELDayNight if tree != null else null

## The hour the player sees outdoors: noon while the cycle is off.
static func hour() -> float:
	var clock := _clock()
	return clock.phase if clock != null and _goes(clock) else 0.5

static func _goes(clock: ELDayNight) -> bool:
	return clock.settings != null and bool(clock.settings.values.get("day_night_cycle", true)) and int(clock.settings.values.get("day_night_preview", 0)) == 0

## Runs the clock forward. Until it is there the map has an hour of its own,
## which is shown whatever the options say about the cycle. A clock that stands
## still would show noon again after each turn: there a night of the story
## stays until its morning, which runs on to noon.
static var _held := ""
static func _turn_clock(profile: ELAllodsCampaignProfile, id: String, to: float, seconds: float) -> void:
	var clock := _clock()
	if clock == null: return
	var morning := to >= FIRST_LIGHT and to <= 0.5
	var stands := not _goes(clock)
	if stands and morning: to = 0.5
	var from: float = profile._hours[id] if float(profile._hours.get(id, -1.0)) >= 0.0 else hour()
	if _hands != null: _hands.kill()
	var turn := func(value: float) -> void:
		clock.phase = fposmod(value, 1.0)
		profile._hours[id] = clock.phase
	_hands = clock.create_tween()
	_hands.tween_method(turn, from, from + fposmod(to - from, 1.0), maxf(seconds, 0.01))
	# Leaving the map halfway kills the tween: the map must not stay at night.
	var release := func() -> void:
		profile._hours[id] = -1.0
		_held = ""
	_held = id if stands and not morning else ""
	if _held.is_empty(): _hands.tween_callback(release)
	clock.tree_exiting.connect(release, CONNECT_ONE_SHOT)

## No battle of the story is fought in the dead of night.
static func _first_light() -> void:
	var clock := _clock()
	if clock != null and (clock.phase > NIGHTFALL or clock.phase < FIRST_LIGHT): clock.phase = FIRST_LIGHT

# --- Battles --------------------------------------------------------------------

## Completes one side of a new battle: an island hero's figure and runes, and
## the champion in place of the main hero.
static func dress(state: ELAdventureSession, actor: Dictionary, foe: int, row: Dictionary, side: Dictionary) -> void:
	var profile: ELAllodsCampaignProfile = state.map.profile
	_first_light()
	if row.has("HeroTemplate"):
		side.hero = row.HeroTemplate
		side.book = row.HeroTemplate
		var runes: Array = actor.get("formulas", [])
		if int(actor.uid) != state.main_hero:
			# Enemy leaders have the runes of their own book, on every card that takes one.
			runes = []
			for code: String in profile.books[row.HeroTemplate].recipes:
				for copy in 0 if runes.has(code) else MAX_RUNES: runes.append(code)
		side.formulas = ELAllodsProfile.fitting(runes, actor.cards)
	# A creature fights in its own figure by the rules of any Allods hero.
	elif str(row.get("Color", "")) == ELAllodsProfile.COLOR: side.hero = "D00"
	var champion: Variant = state.variables.values.get(CHAMPION) if state.variables != null else null
	if int(actor.uid) != state.main_hero or not champion is String or not profile.leaders.has(champion): return
	var rival: Variant = state.variables.values.get(RIVAL)
	if (rival is float or rival is int) and int(rival) != foe: return
	# Old hands: a champion's heavy book needs the ether of a higher level.
	var level := mini(int(actor.level) + CHAMPION_LEAD, ELHeroProgression.MAX_LEVEL)
	var stand_in := profile.choice(champion, level)
	var figure: Dictionary = profile.table("HeroTemplates")[champion]
	side.merge(stand_in, true)
	side.merge({"champion": champion, "shape": ELAllodsCampaignProfile.shape_of(champion), "title": profile.text(champion), "specialization": "NONE",
		"health": health_at(figure, level, stand_in.skills)}, true)
	side.erase("artifacts")

static func health_at(figure: Dictionary, level: int, skills: Dictionary) -> int:
	var hero := {"health_base": int(figure.BaseHealth), "health_growth": int(figure.HealthIncrease), "level": level, "skills": skills}
	ELHeroProgression.recalculate_health(hero)
	return hero.health

## The leader fighting for the main hero in this battle, or "".
static func champion_of(battle: ELDuel, side: int) -> String:
	if battle == null: return ""
	var players: Array = battle.setup.get("players", [])
	return str(players[side].get("champion", "")) if side < players.size() else ""

## Called when a battle has been fought, before the script hears of it.
static func release_champion(state: ELAdventureSession, battle: ELDuel) -> void:
	if champion_of(battle, 0).is_empty() and champion_of(battle, 1).is_empty(): return
	state.set_variable(CHAMPION, null)
	state.set_variable(RIVAL, null)

# --- Runes ----------------------------------------------------------------------

static func learn(profile: ELAllodsProfile, hero: Dictionary, code: String) -> bool:
	if not ELAllodsData.RUNES.has(code) or not profile.definitions.has(code): return false
	var recipes: Array = hero.get("recipes", [])
	if recipes.count(code) >= MAX_RUNES: return false
	hero.recipes = recipes + [code]
	var formulas: Array = hero.get("formulas", [])
	# Stands on a card at once if one is free.
	hero.formulas = formulas + [code] if ELAllodsProfile.fitting(formulas + [code], hero.cards).size() > ELAllodsProfile.fitting(formulas, hero.cards).size() else formulas
	return true

## The runes Zak sets out with, before a carried hero brings his own.
static func outfit(state: ELAdventureSession) -> void:
	if not applies(state): return
	var hero := state.object(state.main_hero)
	if str(hero.get("shape", "")) != ELAllodsCampaignProfile.shape_of("D00"): return
	for code: String in ELAllodsData.BOOKS.D00.recipes: learn(state.map.profile, hero, code)

static func _show_runes(state: ELAdventureSession, title: String, codes: Array) -> void:
	var profile: ELAllodsCampaignProfile = state.map.profile
	state.event.emit({"kind": "message_box", "speaker": -1, "text": ELAllodsText.say(title, profile.russian), "question": false, "hook": false, "box": "loot", "created": true, "speaker_box": false,
		"items": ELSecondLoot.message_rows(profile, codes.map(func(code: String) -> Dictionary: return {"kind": "spell", "card": code}))})

## Hands over runes given or bought.
static func take_runes(state: ELAdventureSession, hero: Dictionary, codes: Array) -> void:
	if codes.is_empty() or not applies(state): return
	var profile: ELAllodsCampaignProfile = state.map.profile
	for code: String in codes: learn(profile, hero, code)
	state.event.emit({"kind": "inventory_changed", "id": int(hero.uid)})
	_tell_runes(state, hero, str(codes[0]))

## Says once in a campaign what a rune does and where it is moved, and once,
## with the first rune that finds no card, what it waits for.
static func _tell_runes(state: ELAdventureSession, hero: Dictionary, code: String) -> void:
	var placed := ELAllodsProfile.fitting(hero.get("formulas", []), hero.cards)
	var waits: bool = not placed.has(code)
	var told := RUNES_CHOICE if waits else RUNES_TOLD
	if state.variables.values.get(told) != null: return
	state.set_variable(told, 1.0, true)
	var profile: ELAllodsCampaignProfile = state.map.profile
	var text := "The rune has no card yet. Put %s into the active deck, then press “Edit runes” on the hero's screen." if waits \
		else "Each rune enhances one card. They already stand on: %s. In battle you may cast such a card as usual or enhanced. To move runes, press “Edit runes” on the hero's screen."
	state.event.emit({"kind": "message_box", "speaker": -1, "text": ELAllodsText.say(text, profile.russian) % card_list(profile, [code] if waits else placed), "question": false, "hook": false, "box": "message", "speaker_box": false})

## The cards that some runes stand on: "Fire Arrow, Fireworks ×2".
static func card_list(profile: ELAllodsProfile, runes: Array) -> String:
	var counts := {}
	for code: String in runes: counts[ELAllodsProfile.base(code)] = int(counts.get(ELAllodsProfile.base(code), 0)) + 1
	var names := PackedStringArray()
	for spell: String in counts:
		var title := profile.text(str(profile.table("CombatSpells")[spell].Name))
		names.append(title + (" ×%d" % counts[spell] if counts[spell] > 1 else ""))
	return ", ".join(names)

## A save can hold a rune among the spells, where it keeps the hero from every
## battle. It is learnt, and its place in the book goes to the rune's spell.
static func free_runes(profile: ELAllodsProfile, hero: Dictionary) -> void:
	if not hero.get("recipes", []) is Array or not hero.get("formulas", []) is Array: return
	var found: Array = []
	for code: String in ELAllodsData.RUNES:
		while hero.cards.has(code):
			var spell := ELAllodsProfile.base(code)
			var owned: Array = [spell] if hero.cards.count(spell) < 4 else (hero.spell_stock.keys() + Array(hero.cards)).filter(func(card: String) -> bool:
				return not ELAllodsData.RUNES.has(card) and hero.cards.count(card) < 4)
			if owned.is_empty(): hero.cards.erase(code)
			else:
				hero.cards[hero.cards.find(code)] = owned[0]
				ELSpellInventory.remove(hero, owned[0])
			found.append(code)
		for copy in int(hero.spell_stock.get(code, 0)): found.append(code)
		hero.spell_stock.erase(code)
	for code: String in found: learn(profile, hero, code)

## The runes a shop has for this hero: for the cards he owns or it sells, as
## long as he has fewer of a rune than cards for it.
static func runes_for_sale(state: ELAdventureSession, hero: Dictionary, shop: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if not applies(state) or int(hero.get("uid", -1)) != state.main_hero: return result
	var profile: ELAllodsCampaignProfile = state.map.profile
	var authored: Array = ELSpellShop.authored_stock(profile, shop.node) if shop.get("node") is Dictionary else []
	for code: String in ELAllodsData.RUNES:
		if not profile.definitions.has(code): continue
		var spell := ELAllodsProfile.base(code)
		var cards: int = hero.cards.count(spell) + int(hero.spell_stock.get(spell, 0)) + maxi(shop.shop_stock.count(spell), authored.count(spell))
		for copy in clampi(mini(cards, 4) - hero.get("recipes", []).count(code), 0, RUNES_ON_SALE): result.append(code)
	return result

static func valid_runes(profile: ELAllodsProfile, codes: Variant) -> bool:
	return codes is Array and codes.size() <= MAX_RUNES * ELAllodsData.RUNES.size() and codes.all(func(code: Variant) -> bool:
		return code is String and ELAllodsData.RUNES.has(code) and profile.definitions.has(code) and codes.count(code) <= MAX_RUNES)

## Checks a hero of a loaded save.
static func valid_hero(profile: ELAllodsProfile, hero: Dictionary) -> bool:
	for card: Variant in hero.get("cards", []):
		if not profile.table("CombatSpells").has(card): return false
	var recipes: Variant = hero.get("recipes", [])
	var formulas: Variant = hero.get("formulas", [])
	return valid_runes(profile, recipes) and valid_runes(profile, formulas) and formulas.all(func(code: String) -> bool: return formulas.count(code) <= recipes.count(code))
