class_name ELColorless
extends RefCounted
## Etherlords II colourless zones. Each map cell carries up to four level bits
## (the map's <clrless> grid); scripts choose the active level with
## ExSetClrlessLevel (0..3). Paying travel points on a colourless cell drains
## experience unless the actor is tolerant or serves a White commander.
## Lost experience grows by effective × spent × 0.08 / daily capacity.
## The first drain of a day plays the white-zone effect.

const RATE := 0.08

static func zone_at(state: ELAdventureSession, cell: Vector2i) -> bool:
	var map := state.map
	if map == null or map.profile.id != "el2" or cell.x < 0 or cell.y < 0 or cell.x >= map.width or cell.y >= map.height: return false
	if map.colorless.size() != map.width * map.height: return false
	var level := clampi(state.colorless_level, 0, 3)
	return ((map.colorless[cell.y * map.width + cell.x] >> level) & 1) == 1

static func exempt(state: ELAdventureSession, actor: Dictionary) -> bool:
	var owner: Dictionary = state.players.get(int(actor.get("owner", -1)), {})
	return actor.get("colorless_tolerant", false) or owner.get("color") == "White" or spared_ally(state, actor)

## With the remake option "story_allies_tolerant" (#376): a hero a mission
## script created for another player (ExCreateHeroForPlayer: no placed source
## object, owner not neutral) that is not hostile to the human player is
## tolerant. The original drains them like everyone else, so the heroes the
## final chapter sends to Diamanda arrive at about level 3 instead of 12.
## Placed heroes, neutral guards, enemies and the player's own heroes are
## unaffected.
static func spared_ally(state: ELAdventureSession, actor: Dictionary) -> bool:
	if not state.story_allies_tolerant or actor.get("type") != "hero" or int(actor.get("source_index", 0)) >= 0: return false
	var human := int(state.object(state.main_hero).get("owner", state.current_player)) if state.main_hero >= 0 else state.current_player
	var owner := int(actor.get("owner", 0))
	return owner >= 1 and owner != human and not state.hostile({"owner": human}, actor)

## Called for each paid chunk of travel points.
static func drain(state: ELAdventureSession, hero: Dictionary, spent: int) -> void:
	if spent <= 0 or not hero.has("x") or exempt(state, hero) or not zone_at(state, Vector2i(int(hero.x), int(hero.y))): return
	var effective := float(ELHeroProgression.effective(hero))
	var capacity := int(hero.get("travel_capacity", 0))
	var amount := effective * spent * RATE / capacity if capacity > 0 else effective * RATE
	var before := float(hero.get("experience_penalty", 0.0))
	set_lost(state.map.profile, hero, before + amount)
	if float(hero.experience_penalty) > before and int(hero.get("colorless_effect_day", -1)) != int(hero.get("travel_day", 0)):
		hero.colorless_effect_day = int(hero.get("travel_day", 0))
		state.event.emit({"kind": "colorless_drain", "id": int(hero.uid), "amount": float(hero.experience_penalty) - before})

## Lost experience is kept within [0, experience]; the current level follows
## the effective experience, while the highest level reached (and the skill
## points it granted) never falls.
static func set_lost(profile: ELProfile, hero: Dictionary, value: float) -> void:
	hero.experience_penalty = clampf(value, 0.0, float(hero.get("experience", 0)))
	var level := ELHeroProgression.level_for(profile, ELHeroProgression.effective(hero))
	var gained := maxi(0, level - int(hero.get("level_history", level)))
	hero.level_history = maxi(int(hero.get("level_history", level)), level)
	hero.skill_points = int(hero.get("skill_points", 0)) + gained
	hero.level = level
	ELHeroProgression.recalculate_health(hero)
	if hero.get("type") == "hero": ELHeroSkills.prepare(profile, hero)

## The map's level bits of one cell (0 outside the grid).
static func cell_bits(map: ELAdventureMap, cell: Vector2i) -> int:
	if map == null or cell.x < 0 or cell.y < 0 or cell.x >= map.width or cell.y >= map.height or map.colorless.size() != map.width * map.height: return 0
	return map.colorless[cell.y * map.width + cell.x]

## Grey terrain corners for a level, one byte per map vertex
## ((width + 1) × (height + 1)): a corner is grey when any of the up to four
## cells sharing it is colourless (flags the corners of each
## colourless cell and the touching corners of its eight neighbours). The tile
## of a cell with mixed corners blends grey and colour like a terrain border.
static func corner_flags(map: ELAdventureMap, level: int) -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize((map.width + 1) * (map.height + 1))
	if map.colorless.size() != map.width * map.height: return flags
	var bit := 1 << clampi(level, 0, 3)
	for y in map.height:
		for x in map.width:
			if (map.colorless[y * map.width + x] & bit) == 0: continue
			var at := y * (map.width + 1) + x
			flags[at] = 1
			flags[at + 1] = 1
			flags[at + map.width + 1] = 1
			flags[at + map.width + 2] = 1
	return flags

## A map object is drawn with greyscale textures while the cell under the
## centre of its footprint is colourless at the current level (the
## level switch re-checks every object).
static func object_grey(map: ELAdventureMap, level: int, cell: Vector2i) -> bool:
	return ((cell_bits(map, cell) >> clampi(level, 0, 3)) & 1) == 1

## The greyscale copy of an image:
## each texel's colour channels become their integer mean; alpha is kept.
## Optional preservation is for prepared cutout chains: every level keeps
## its own alpha mask while its RGB receives the same original grey rule.
## Other callers retain the historical base-level-only result.
static func grey_image(source: Image, keep_mipmaps := false) -> Image:
	var image := source.duplicate() as Image
	if image.is_compressed(): image.decompress()
	if image.has_mipmaps() and not keep_mipmaps: image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var data := image.get_data()
	for i in range(0, data.size(), 4):
		var value := (int(data[i]) + int(data[i + 1]) + int(data[i + 2])) / 3
		data[i] = value
		data[i + 1] = value
		data[i + 2] = value
	return Image.create_from_data(image.get_width(), image.get_height(), image.has_mipmaps(), Image.FORMAT_RGBA8, data)
