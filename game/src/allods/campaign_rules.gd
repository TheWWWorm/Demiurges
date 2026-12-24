class_name ELAllodsCampaignRules
extends RefCounted
## What the story campaign adds to an adventure map: six script natives, the
## leader who stands in for the main hero, and the rune recipes a hero knows.
## Runes are kept in the hero record: `recipes` are the known ones, `formulas`
## the (at most two) active ones, one for a spell. A formula whose spell left
## the book waits and works again when the spell is back.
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
##   AlRune(code)           the main hero learns a recipe ("IR02") for good; it
##                          is active at once when its spell is in the book and
##                          a slot is free. Another one for the same spell when
##                          it is known already (shops sell them too). 1, or nil
##                          when there is none left
##   AlRunes()              shows the runes the main hero knows and where they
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
const LENS := "AL_LENS"
const LENS_ANGLE := "AL_LENS_ANGLE"
const RUNE_SLOTS := 2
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
			if hero.is_empty(): return [null]
			for code: String in [str(first)] + ELAllodsData.RUNES.keys().filter(func(other: String) -> bool: return ELAllodsProfile.base(other) == ELAllodsProfile.base(str(first))):
				if hero.get("recipes", []).has(code) or not profile.definitions.has(code): continue
				_show_runes(state, "You have a new rune:", [code])
				take_runes(state, hero, [code])
				return [1.0]
			return [null]
		"AlRunes":
			var hero := state.object(state.main_hero)
			var known: Array = hero.get("recipes", [])
			if known.is_empty() or state.variables.values.get(RUNES_TOLD) != null: return [null]
			_show_runes(state, "Zak knows a rune:" if known.size() == 1 else "Zak knows these runes:", known)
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
		# Enemy leaders bring the recipes of their own book.
		var known: Array = actor.get("formulas", []) if int(actor.uid) == state.main_hero else profile.books[row.HeroTemplate].recipes
		side.formulas = active(known, actor.cards)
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
	if recipes.has(code): return false
	hero.recipes = recipes + [code]
	hero.formulas = toggled(hero.get("formulas", []), code, true) if hero.cards.has(ELAllodsProfile.base(code)) else hero.get("formulas", [])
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

## Says once in a campaign where a rune goes, and once, with the first rune
## that waits in reserve, how to choose it.
static func _tell_runes(state: ELAdventureSession, hero: Dictionary, code: String) -> void:
	var waits: bool = not hero.get("formulas", []).has(code)
	var told := RUNES_CHOICE if waits else RUNES_TOLD
	if state.variables.values.get(told) != null: return
	state.set_variable(told, 1.0, true)
	var profile: ELAllodsCampaignProfile = state.map.profile
	var names: Array = ([code] if waits or hero.formulas.size() < RUNE_SLOTS else hero.formulas).map(func(rune: String) -> String:
		return profile.text(str(profile.table("CombatSpells")[ELAllodsProfile.base(rune)].Name)))
	var text := "The rune already stands in one of the two rune slots, at the bottom of the hero's screen. In battle %s now offers two versions: the usual one and the enhanced one."
	if names.size() > 1: text = "Both runes already stand in the two rune slots, at the bottom of the hero's screen. In battle %s and %s now offer two versions each: the usual one and the enhanced one."
	if waits: text = "To use the rune, put %s into the active deck. Then choose the rune in one of the two slots at the bottom of the hero's screen."
	state.event.emit({"kind": "message_box", "speaker": -1, "text": ELAllodsText.say(text, profile.russian) % names, "question": false, "hook": false, "box": "message", "speaker_box": false})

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
			if not found.has(code): found.append(code)
		if hero.spell_stock.erase(code) and not found.has(code): found.append(code)
	for code: String in found: learn(profile, hero, code)

## The runes a shop has for this hero: for each spell he owns or it sells.
static func runes_for_sale(state: ELAdventureSession, hero: Dictionary, shop: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if not applies(state) or int(hero.get("uid", -1)) != state.main_hero: return result
	var profile: ELAllodsCampaignProfile = state.map.profile
	var spells: Array = hero.cards + hero.spell_stock.keys() + shop.shop_stock
	if shop.get("node") is Dictionary: spells += ELSpellShop.authored_stock(profile, shop.node)
	for code: String in ELAllodsData.RUNES:
		if profile.definitions.has(code) and spells.has(ELAllodsProfile.base(code)) and not hero.get("recipes", []).has(code): result.append(code)
	return result

## `chosen` with `code` added; unchanged when its spell already has a rune or
## both slots are taken, unless `keep_others` is false: then it replaces the
## spell's other rune.
static func toggled(chosen: Array, code: String, keep_others: bool) -> Array:
	var spell := ELAllodsProfile.base(code)
	var result := chosen.filter(func(other: String) -> bool: return keep_others or ELAllodsProfile.base(other) != spell)
	if result.size() >= RUNE_SLOTS or result.any(func(other: String) -> bool: return ELAllodsProfile.base(other) == spell): return chosen
	return result + [code]

static func active(formulas: Array, cards: Array) -> Array:
	return formulas.filter(func(code: String) -> bool: return cards.has(ELAllodsProfile.base(code)))

static func valid_runes(profile: ELAllodsProfile, codes: Variant) -> bool:
	if not codes is Array or codes.size() > RUNE_SLOTS: return false
	var spells := {}
	for code: Variant in codes:
		if not code is String or not ELAllodsData.RUNES.has(code) or not profile.definitions.has(code) or spells.has(ELAllodsProfile.base(code)): return false
		spells[ELAllodsProfile.base(code)] = true
	return true

## Checks a hero of a loaded save.
static func valid_hero(profile: ELAllodsProfile, hero: Dictionary) -> bool:
	for card: Variant in hero.get("cards", []):
		if not profile.table("CombatSpells").has(card): return false
	var recipes: Variant = hero.get("recipes", [])
	var formulas: Variant = hero.get("formulas", [])
	if not recipes is Array or recipes.size() > ELAllodsData.RUNES.size() or not valid_runes(profile, formulas): return false
	for code: Variant in recipes:
		if not code is String or not ELAllodsData.RUNES.has(code) or recipes.count(code) > 1: return false
	return formulas.all(func(code: String) -> bool: return recipes.has(code))
