class_name ELThronesRules
extends RefCounted
## Four Thrones, the larger way to play Autochess: four castles on a cross,
## three barracks each that send waves by themselves, and only buildings,
## recruits and heroes to decide about. The creatures, their forms, alliances
## and artifacts are those of Autochess. This file holds the field, the prices
## and the heroes; ELThronesWar plays the game and ELThronesBot plays for the
## computer.

const SIDES := 4
## The team of the creatures of the Pale who guard the Heart of Ether.
const PALE := 4
const COLORS := ["Red", "Blue", "Green", "Black"]
## One step of the war outside the fights, in seconds.
const STEP := 0.25

## ------------------------------------------------------------------ field
const BOUNDS := Rect2(-104.0, -104.0, 208.0, 208.0)
const SIGHT := 10.0
## Creatures take this much more room than in Autochess: armies on a road are
## seen from above, and none should stand inside another.
const ROOM := 1.5
const SPAN := 12.0
## Directions from the Heart of Ether (the centre) to the four castles.
const DIRECTIONS := [[-1.0, 0.0], [0.0, -1.0], [1.0, 0.0], [0.0, 1.0]]
## The barracks of a castle: 0 towards the next player, 1 in the middle,
## 2 towards the player before.
const BARRACKS := 3
const MIDDLE := 1
const HEART_RADIUS := 8.0

## ------------------------------------------------------------------ waves
const WAVE_SECONDS := 45.0
## From the moment everybody is ready.
const FIRST_WAVE := 10.0
## Each barracks sends by its own clock: so long after the middle one.
const SEND_LATER := [15.0, 0.0, 30.0]
const PLACES_AT_START := 3
const MAX_PLACES := 5
## A barracks is raised a level for each further place, and grows tougher by it.
const PLACE_PRICES := [110, 190]
const PLACE_TIMES := [25.0, 35.0]
const HOUSE_HEALTH_LEVEL := 900.0
## Copies of a line in one place for its second and third form, as in Autochess:
## three of a form make the next. Every three more make it a tenth stronger.
const FORM_COPIES := [1, 3, 9]
const EXTRA_COPIES := 3
const EXTRA_STRENGTH := 0.1
## Every creature has this much more health than in Autochess.
const HEALTH := 2.0

## ------------------------------------------------------------------ gold
## Every war starts with empty barracks and no hero; this pays for the first. The
## war stands still until every person has said that they are ready.
const START_GOLD := 330
const INCOME := 1.7
const HEART_INCOME := 0.35
const RECRUIT_PRICES := [0, 30, 45, 65, 90, 120]
const REFRESH_PRICE := 8
const SHOP_SLOTS := 5
## Bought creatures wait here until they are put into a barracks; the number of
## the reserve where an order names a barracks, and what selling returns.
const RESERVE := 8
const IN_RESERVE := -1
const SALE_SHARE := 0.5
## How likely a line of each price is, from the start and from minute 10 on.
const SHOP_EARLY := [0, 40, 34, 18, 6, 2]
const SHOP_LATE := [0, 16, 20, 24, 22, 18]
const SHOP_LATE_SECONDS := 600.0
## Walking lines of a player in one war, and how often its walls come.
const LINES := 8
const WALL_ODDS := 8.0
## Lines of no race are offered to all, half as often.
const STRANGER_ODDS := 0.5
## What a creature is worth to whoever kills it: a share of its price for each
## of its forms.
const BOUNTY := [0.12, 0.24, 0.5]
## Creatures of a player ahead of the others pay more, of one behind less: by
## the square of its strength against the average.
const BOUNTY_LEAST := 0.3
const BOUNTY_MOST := 3.0
const GIFT_WAVES := 4
## Health and attack of each race's creatures, set by wars between computers:
## along a whole road the Vitals' healing is worth more than in one duel.
const MIGHT := {"Red": 1.118, "Blue": 0.99, "Green": 0.915, "Black": 1.0}

## ------------------------------------------------------------------ start gifts
## Each player is shown six by lot, of the common ones and those of the race, and
## takes two before the war begins. Every one does what its text says and nothing
## else; "creatures" are all but the heroes.
const BOONS_SHOWN := 6
const BOONS_TAKEN := 2
const BOONS := {
	"levies": {"name": "Cheap levies", "help": "Creatures of price 1 and 2 cost 18% less.", "off": 0.18},
	"vanguard": {"name": "Vanguard", "help": "Creatures of your middle barracks have 15% more health and attack.", "more": 0.15},
	"firstborn": {"name": "Firstborn", "help": "The first creature you place in each barracks begins in its second form."},
	"companion": {"name": "Companion", "help": "Your first hero joins you for nothing, and your heroes ride out for 50% less.", "off": 0.5},
	"treasury": {"name": "Treasury", "help": "Your steady income is 30% higher.", "more": 0.3},
	"masons": {"name": "Masons", "help": "Your castle, barracks and towers have 75% more health.", "more": 0.75},
	"traders": {"name": "Traders", "help": "The shop shows you eight creatures instead of five, and a new look costs 75% less.", "slots": 8, "off": 0.75},
	"halls": {"name": "Wide halls", "help": "Raising a barracks a level costs 70% less.", "off": 0.7},
	"plunder": {"color": "Red", "name": "Plunder", "help": "Kills bring you 16% more gold.", "more": 0.16},
	"horde": {"color": "Red", "name": "Horde", "help": "Every twelfth wave brings each of your creatures twice.", "waves": 12},
	"fury": {"color": "Red", "name": "Fury", "help": "Your creatures attack 16% faster.", "more": 0.16},
	"wings": {"color": "Blue", "name": "Strong wings", "help": "Your flying creatures have 17% more health and attack.", "more": 0.17},
	"storms": {"color": "Blue", "name": "Lords of storms", "help": "The castle's mana returns twice as fast, and it holds three.", "times": 2.0, "most": 3},
	"tailwind": {"color": "Blue", "name": "Tailwind", "help": "Your creatures walk 25% faster and attack 17% faster.", "walk": 0.25, "more": 0.17},
	"roots": {"color": "Green", "name": "Deep roots", "help": "Your creatures regain 1% of their health every second.", "regen": 0.01},
	"regrowth": {"color": "Green", "name": "Regrowth", "help": "A ruined barracks rises again by itself after 10 seconds, as soon as no enemy is near.", "seconds": 10.0},
	"sages": {"color": "Green", "name": "Sages", "help": "Your heroes learn 200% faster and rest half as long.", "more": 2.0, "rest": 0.5},
	"plating": {"color": "Black", "name": "Plating", "help": "Your creatures have 8 more defense.", "defense": 8.0},
	"rams": {"color": "Black", "name": "Rams", "help": "Your creatures deal 65% more damage to buildings.", "more": 0.65},
	"salvage": {"color": "Black", "name": "Salvage", "help": "Each of your creatures that falls returns 2% of its price.", "share": 0.02},
}

static func boons_of(color: String) -> Array[String]:
	var found: Array[String] = []
	for key: String in BOONS:
		if String(BOONS[key].get("color", color)) == color: found.append(key)
	return found

## ------------------------------------------------------------------ buildings
const CASTLE := {"health": 8500.0, "damage": 110.0, "interval": 1.2, "reach": 11.0, "radius": 4.0, "defense": 20.0, "bounty": 100}
const HOUSE := {"health": 2900.0, "damage": 0.0, "interval": 1.5, "reach": 0.0, "radius": 2.5, "defense": 20.0, "bounty": 30}
const TOWER := {"health": 2600.0, "damage": 70.0, "interval": 1.3, "reach": 10.5, "radius": 1.4, "defense": 18.0, "bounty": 50}
const TOWER_LEVELS := 3
const TOWER_PRICES := [90, 160]
const TOWER_TIMES := [20.0, 30.0]
const REBUILD_PRICE := 110
const REBUILD_TIME := 12.0
const REBUILD_SHARE := 0.8
## What a player gets for a lost barracks, and the share of its places that go
## on sending creatures out of the ruins.
const LOSS_GOLD := 750.0
const RUIN_SHARE := 0.5
const DEFENDERS := 2
## A castle grows with every wave, so that it stands a while against the armies
## of a late war and a player who lost a barracks has time to answer.
const CASTLE_HEALTH_WAVE := 200.0
const CASTLE_DAMAGE_WAVE := 4.0
## The castle's own levels: each makes it tougher and opens further research.
const CASTLE_PRICES := [180, 320]
const CASTLE_TIMES := [40.0, 60.0]
const CASTLE_HEALTH_LEVEL := 2500.0
const CASTLE_DAMAGE_LEVEL := 25.0
## Nothing is built with enemies this near.
const BUILD_CLEAR := 7.0
## Buildings nobody hits mend by this share a second.
const BUILDING_MENDING := 0.002
## From here on castles lose a point of armour and a part of their guns every few
## seconds, so that armies can finish them. Only what still stands at the blaze
## burns down, by a share a second, so that every war ends.
const DUSK := 930.0
const DUSK_STEP := 3.5
const DUSK_GUNS := 0.93
const BLAZE := 1380.0
const BLAZE_BURN := 0.012
const LONGEST := 2700.0

## ------------------------------------------------------------------ research
## What the castle learns, one thing after another. A level costs `price` and
## `step` more for each before it, and takes `seconds` and `later` more. It works
## at once, on those already in the field too (but for the shields). Levels 3 and
## 4 need a castle of the second level, the fifth one of the third.
const RESEARCH := {
	"blades": {"name": "Sharper weapons", "help": "Your creatures have %s more attack.", "more": 0.08, "levels": 5, "price": 70, "step": 45, "seconds": 20.0, "later": 8.0},
	"armour": {"name": "Harder armour", "help": "Your creatures have %s more defense.", "defense": 4.0, "levels": 5, "price": 70, "step": 45, "seconds": 20.0, "later": 8.0},
	"vigour": {"name": "Stronger bodies", "help": "Your creatures have %s more health.", "more": 0.08, "levels": 5, "price": 70, "step": 45, "seconds": 20.0, "later": 8.0},
	"lore": {"name": "Lore of heroes", "help": "Your heroes have %s more health, attack and spell power.", "more": 0.12, "levels": 5, "price": 60, "step": 40, "seconds": 20.0, "later": 8.0},
	"trade": {"name": "Gold veins", "help": "Your steady income is higher by %s gold a second.", "income": 0.25, "levels": 5, "price": 60, "step": 45, "seconds": 25.0, "later": 8.0},
	"masonry": {"name": "Masonry", "help": "Your castle, barracks and towers have %s more health, and the guns of castle and towers as much more attack.", "more": 0.12, "levels": 5, "price": 60, "step": 40, "seconds": 20.0, "later": 8.0},
	"frenzy": {"color": "Red", "name": "Frenzy", "help": "Your creatures attack %s faster.", "more": 0.06, "levels": 3, "price": 90, "step": 60, "seconds": 30.0, "later": 10.0},
	"gales": {"color": "Blue", "name": "Gales", "help": "Your creatures attack and walk %s faster.", "more": 0.05, "levels": 3, "price": 90, "step": 60, "seconds": 30.0, "later": 10.0},
	"sap": {"color": "Green", "name": "Living sap", "help": "Your creatures regain %s of their health every second.", "regen": 0.002, "levels": 3, "price": 90, "step": 60, "seconds": 30.0, "later": 10.0},
	"aegis": {"color": "Black", "name": "Energy shields", "help": "Your creatures set out with a shield of %s of their health.", "shield": 0.06, "levels": 3, "price": 90, "step": 60, "seconds": 30.0, "later": 10.0},
}
## The castle works on one thing; so many more may wait.
const QUEUE := 4

static func research_of(color: String) -> Array[String]:
	var found: Array[String] = []
	for key: String in RESEARCH:
		if String(RESEARCH[key].get("color", color)) == color: found.append(key)
	return found

## The castle level (0 to 2) that a research needs for its level `next`.
static func castle_needed(next: int) -> int:
	return clampi((next - 1) / 2, 0, 2)

## ------------------------------------------------------------------ outposts
## Buildings along the roads that belong to the Pale until somebody brings one
## down: it rises again for whoever did. One between each two neighbours, and
## one on the middle road of each castle. Every player has the same ones near.
const OUTPOSTS := {
	"mine": {"health": 3200.0, "damage": 0.0, "interval": 1.5, "reach": 0.0, "radius": 2.2, "defense": 10.0, "bounty": 20, "income": 0.5},
	"watch": {"health": 3200.0, "damage": 45.0, "interval": 1.3, "reach": 10.5, "radius": 2.0, "defense": 12.0, "bounty": 20},
	"lair": {"health": 3200.0, "damage": 0.0, "interval": 1.5, "reach": 0.0, "radius": 2.2, "defense": 10.0, "bounty": 20}}
const OUTPOST_TAKEN := 0.5

## Each outpost: what it is and where.
static func outposts() -> Array:
	var result := []
	for player in SIDES: result.append(["mine" if player % 2 == 0 else "watch", _at(player, 67.0, (player + 1) % SIDES, 67.0)])
	for player in SIDES: result.append(["lair", _at(player, 31.0, (player + 1) % SIDES, 7.0)])
	return result

## ------------------------------------------------------------------ castle spells
const MANA_SECONDS := 75.0
const MAX_MANA := 2
const STORM := {"radius": 9.0, "damage": 120.0, "per_minute": 28.0, "stun": 1.2}
const MEND := {"share": 0.25}

## ------------------------------------------------------------------ the Pale
const PALE_WAVES := 5
const PALE_LINES := [["OUS1", "OUS2", "OUS3"], ["OUE1", "OUE2", "OUE3"], ["OUD1", "OUD2", "OUD3"], ["OSJ1", "OSJ2", "OSJ3"]]
const PALE_BOUNTY := 22

## ------------------------------------------------------------------ heroes
const HERO_LEVELS := 10
const HERO := {"health": 2600.0, "damage": 60.0, "defense": 16.0, "power": 75.0, "growth": 0.3, "radius": 1.8, "speed": 3.6, "siege": 0.5,
	"reach": 7.0, "close_reach": 3.5, "close_health": 1.35, "interval": 1.8}
const HERO_XP := 45
const HERO_REST := 25.0
const HERO_REST_LEVEL := 4.0
const HERO_PRICE := 15
## What a fallen hero is worth, and more for each level.
const HERO_BOUNTY := [10.0, 4.0]
const HEROES_MOST := 2
## What the first hero costs, and the second.
const HERO_PRICES := [120, 220]
## Four heroes of each race. In the original a hero has no blow and no walk, only
## the gestures of magic, but on the map each rides a transport that walks. So
## here they ride, and every blow of theirs is a spell. "close" ones are tougher
## and go nearer.
const HEROES := {
	"Hegrir": {"close": true, "ability": {"kind": "rally", "scope": "all", "haste": 0.35, "seconds": 5.0, "cooldown": 12.0, "start": 2.0}},
	"Frotti": {"close": false, "ability": {"kind": "nova", "filter": "ground", "scale": 0.8, "fallback": 0.8, "cooldown": 9.0, "start": 3.0}},
	"Haereid": {"close": false, "ability": {"kind": "bolt", "target": "toughest", "scale": 2.2, "cooldown": 7.0, "start": 2.5}},
	"Veldi": {"close": true, "ability": {"kind": "stun", "mode": "near_target", "radius": 3.5, "seconds": 1.6, "scale": 0.5, "cooldown": 10.0, "start": 2.0}},
	"Rinalda": {"close": false, "ability": {"kind": "bolt", "target": "farthest", "scale": 1.8, "cooldown": 5.0, "start": 2.0}},
	"Barnard": {"close": true, "ability": {"kind": "rally", "scope": "flying", "haste": 0.6, "seconds": 6.0, "cooldown": 11.0, "start": 2.0}},
	"Agnette": {"close": false, "ability": {"kind": "revive", "max_tier": 5, "health": 0.5, "cooldown": 9.0, "start": 3.0}},
	"Ermelaus": {"close": true, "ability": {"kind": "dispel", "scale": 1.6, "cooldown": 6.0, "start": 2.0}},
	"Aline": {"close": false, "ability": {"kind": "revive", "max_tier": 3, "health": 0.7, "cooldown": 7.0, "start": 3.0}},
	"Esmond": {"close": true, "ability": {"kind": "drain", "scale": 1.6, "cooldown": 6.0, "start": 2.0}},
	"Deavan": {"close": true, "ability": {"kind": "venom", "share": 0.4, "seconds": 4.0, "threshold": 0.2}},
	"Fiona": {"close": false, "ability": {"kind": "stun", "mode": "target", "seconds": 2.0, "scale": 1.0, "cooldown": 7.0, "start": 2.0}},
	"Alpha-900E \"Suppressor\"": {"close": false, "ability": {"kind": "silence", "seconds": 5.0, "scale": 1.5, "cooldown": 6.0, "start": 2.0}},
	"Gamma-200F \"Tricker\"": {"close": true, "ability": {"kind": "stun", "mode": "frontline", "seconds": 1.3, "scale": 0.4, "cooldown": 10.0, "start": 2.0}},
	"Delta-300B \"Perfection Priestess\"": {"close": false, "ability": {"kind": "nova", "filter": "all", "scale": 0.7, "cooldown": 9.0, "start": 3.0}},
	"Alpha-200E \"Insidious\"": {"close": true, "ability": {"kind": "execute", "threshold": 0.25, "scale": 1.4, "cooldown": 7.0, "start": 2.5}},
}

static func heroes_of(profile: ELProfile, color: String) -> Array[String]:
	var found: Array[String] = []
	for id: String in ELAutochessCharacters.choices(profile):
		if HEROES.has(id) and String(ELAutochessCharacters.row(profile, id).get("Color", "")) == color: found.append(id)
	return found

## Lines a race can recruit: its own, and those of no race. Walls are bought
## as defenders.
static func lines_of(color: String) -> Array[int]:
	var found: Array[int] = []
	for line in ELAutochessRules.FAMILIES.size() + ELAutochessRules.THRONES_ONLY.size():
		if String(ELAutochessRules.family(line).color) in [color, "White"]: found.append(line)
	return found

static func rank_of(copies: int) -> int:
	var rank := 0
	for form in FORM_COPIES.size():
		if copies >= int(FORM_COPIES[form]): rank = form
	return rank

static func strength_of(copies: int) -> float:
	return 1.0 + EXTRA_STRENGTH * (maxi(0, copies - int(FORM_COPIES.back())) / EXTRA_COPIES)

static func bounty(tier: int, rank: int) -> float:
	return float(RECRUIT_PRICES[clampi(tier, 1, 5)]) * float(BOUNTY[clampi(rank, 0, 2)])

## Which player a barracks faces: the next, nobody in particular, the one before.
static func neighbour(player: int, barracks: int) -> int:
	return -1 if barracks == MIDDLE else (player + 1) % SIDES if barracks == 0 else (player + SIDES - 1) % SIDES

## Where the road between two neighbours turns.
const CORNER := 61.0

static func castle_point(player: int) -> Array:
	return _at(player, 84.0, -1, 0.0)

static func house_point(player: int, barracks: int) -> Array:
	return _at(player, 66.0, -1, 0.0) if barracks == MIDDLE else _at(player, 77.0, neighbour(player, barracks), 23.0)

static func tower_point(player: int, barracks: int) -> Array:
	return _at(player, 58.0, (player + 1) % SIDES, 6.0) if barracks == MIDDLE else _at(player, 75.0, neighbour(player, barracks), 34.0)

## Where the waves of a barracks gather, and its defenders stand.
static func muster_point(player: int, barracks: int) -> Array:
	return _at(player, 58.0, (player + 1) % SIDES, -1.0) if barracks == MIDDLE else _at(player, 70.0, neighbour(player, barracks), 29.0)

static func _at(player: int, out: float, other: int, aside: float) -> Array:
	var a: Array = DIRECTIONS[player]
	var b: Array = DIRECTIONS[other] if other >= 0 else [0.0, 0.0]
	return [a[0] * out + b[0] * aside, a[1] * out + b[1] * aside]

## Every road of the field. First each player's own: to the next player, to the
## one before, and through the middle to each of the others; then the roads
## from one castle to another for those who have brought one down.
static func roads() -> Array:
	var result := []
	for player in SIDES:
		for barracks: int in [0, 2]:
			var other := neighbour(player, barracks)
			var back := 2 - barracks
			result.append([_at(player, CORNER, other, CORNER), muster_point(other, back), _at(other, 78.0, player, 6.0)])
		for turn in range(1, SIDES):
			var other := (player + turn) % SIDES
			result.append([[0.0, 0.0], muster_point(other, MIDDLE), _at(other, 78.0, player, 3.0)])
	for from in SIDES:
		for turn in range(1, SIDES):
			var other := (from + turn) % SIDES
			if turn == 2: result.append([[0.0, 0.0], muster_point(other, MIDDLE), _at(other, 78.0, from, 3.0)])
			else:
				var back := 2 if turn == 1 else 0
				result.append([_at(from, CORNER, other, CORNER), muster_point(other, back), _at(other, 78.0, from, 6.0)])
	return result

const ROADS_EACH := 5

## The road of a barracks' waves; `goal` is the player the middle marches on.
static func road(player: int, barracks: int, goal: int) -> int:
	if barracks == 0: return player * ROADS_EACH
	if barracks == 2: return player * ROADS_EACH + 1
	return player * ROADS_EACH + 1 + posmod(goal - player, SIDES)

## The road from one castle to the next.
static func onward(from: int, other: int) -> int:
	return SIDES * ROADS_EACH + from * (SIDES - 1) + posmod(other - from, SIDES) - 1
