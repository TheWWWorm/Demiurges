class_name ELSecondResearch
extends RefCounted
## Second-game rules of the optional research ruleset (the shared core is
## ELFirstResearch). The second game ships the first game's ResearchTree table
## unchanged and never reads it, so everything here is a remake rule fitted to
## the second game's economy, which has no castles to build and no spell shop a
## player owns: points come from the days, the battles won, the first visit to
## each laboratory or menagerie, and every chapter won.
##
## - Who researches: only the local player's hero. Computer players never do,
##   so the chapters keep their authored difficulty.
## - Which branch: in a campaign, its people's (Green, Red and Black their own
##   colour, Blue the remake's Kinet branch); the White campaign has none, and
##   the ruleset is off there. On a solo map, the player's colour.
## - What a node gives: one copy of each of its spells in the main hero's bag,
##   and the first copy of each researched spell in the deck has one more use
##   in every battle (a deck slot's uses come from Providence).
## - The campaign's laboratories sell common spells in its first two
##   chapters, rare ones in the third and unique ones in the fourth; research
##   keeps to the same ladder (a node counts as its rarest spell).
## - Carry-over: the record travels in the chapter intermission
##   (ELSecondCampaign.capture/apply), so a chapter played again starts from
##   what it started with, and each campaign starts at zero.

const DAY_POINTS := 5
const WIN_CREATURE := 15
## A won battle against a hero, or a creature with its own battle script (a
## story fight).
const WIN_HERO := 40
## The first visit to a laboratory or menagerie, by its rarity (the table's
## LaboratoryResearch figures, which the second game also carries unused).
const LAB_POINTS := {"Common": 10, "Rare": 25, "Unique": 50}
## A chapter won.
const CHAPTER_POINTS := 150
## The chapter row (zero-based) from which a rarity may be researched.
const RARITY_ROWS := {"Common": 0, "Rare": 2, "Unique": 3}
const RARITY_ORDER := ["Common", "Rare", "Unique"]
## A chapter started from the chapter list has no carried record: it gets the
## points a played-through campaign has earned by that chapter's start, by
## chapter row. Estimated with tools/second_research_pace.gd from each map as
## authored (middle difficulty; three quarters of the creatures and heroes
## shown on the map fought, every laboratory and menagerie visited, the days
## an estimate: a straight walk through all of them at eight tiles a day, not
## a played count; the chapter's win). Earned by the end of
## chapters one to four: Green 395, 1610, 2665, 3310; Red 575, 1455, 2350,
## 3435; Black 1305, 2090, 3290, 4780; Blue 1305, 2390, 3365, 4855. The
## branches cost 3720 (Green), 3440 (Red), 3340 (Black) and 3285 (Blue), of
## which common nodes 130-325, rare ones 715-920 and unique ones 2300-2740:
## a branch is finished in the fourth chapter, the last of a campaign (Black
## and Blue can buy their whole unique tier as the fourth chapter opens). In
## the first two chapters the ladder, not the points, limits research. The
## allowance is the four campaigns' mean before each row.
const ALLOWANCE := [0, 900, 1890, 2920]
const PEOPLE := ["Green", "Red", "Black", "Blue"]
const RARE_LATER := "Rare spells are researched from the third chapter of a campaign."
const UNIQUE_LATER := "Unique spells are researched from the fourth chapter of a campaign."
const FREE_TIP := "Researched: the first copy in the deck has one more use in every battle."

static func campaign(state: ELAdventureSession) -> String:
	return str(ELSecondCampaign.progress(state).get("current", ""))

## A campaign's chapter row, or -1 outside a campaign.
static func row(state: ELAdventureSession) -> int:
	var data := ELSecondCampaign.progress(state)
	return int(data.get("row", 0)) if not str(data.get("current", "")).is_empty() else -1

static func allowed(state: ELAdventureSession) -> bool:
	var current := campaign(state)
	return current.is_empty() or PEOPLE.has(current)

## A campaign fixes the choice when it starts.
static func fixed(state: ELAdventureSession) -> bool:
	return state != null and state.map != null and state.map.profile.id == "el2" and not campaign(state).is_empty()

## The local player: the second game's computer players take turns as the
## current player, the local one is player 1 (the main hero's owner).
static func local_player(state: ELAdventureSession) -> int:
	var hero := state.object(state.main_hero)
	return int(hero.get("owner", 1)) if not hero.is_empty() else 1

## The branch `player` researches, or "" (a computer player, White).
static func people(state: ELAdventureSession, player: int) -> String:
	if player != local_player(state): return ""
	var current := campaign(state)
	var colour := current if not current.is_empty() else str(state.players.get(player, {}).get("color", ""))
	return colour if PEOPLE.has(colour) else ""

## A card a hero can hold in the bag and use: no cantrip, no artifact card.
static func takeable(profile: ELProfile, code: String) -> bool:
	var row: Dictionary = profile.table("CombatSpells").get(code, {})
	return not row.is_empty() and str(row.get("IsArtifact", "False")) == "False" and str(row.get("Use", "+")) == "+" and RARITY_ORDER.has(str(row.get("Rarity", "")))

## A node's rarity: its rarest spell's.
static func rarity(profile: ELProfile, id: int) -> String:
	var best := 0
	for code: String in ELFirstResearch.node(profile, id).get("spells", []):
		best = maxi(best, RARITY_ORDER.find(str(profile.table("CombatSpells")[code].get("Rarity", "Common"))))
	return RARITY_ORDER[best]

## Why the campaign's chapter does not open this node yet, or "".
static func capped(state: ELAdventureSession, id: int) -> String:
	var chapter := row(state)
	if chapter < 0: return ""
	var level := rarity(state.map.profile, id)
	if chapter >= int(RARITY_ROWS[level]): return ""
	return UNIQUE_LATER if level == "Unique" else RARE_LATER

## The node's spells go into the bag of the player's main hero.
static func grant(state: ELAdventureSession, player: int, id: int) -> void:
	var hero := state.object(state.main_hero)
	if hero.is_empty() or int(hero.get("owner", -1)) != player or not hero.has("spell_stock"): return
	for code: String in ELFirstResearch.node(state.map.profile, id).get("spells", []):
		ELSpellInventory.add(state.map.profile, hero, code)
	state.event.emit({"kind": "inventory_changed", "id": int(hero.uid)})

static func win_points(loser: Dictionary) -> int:
	if loser.get("type") == "hero" or not str(loser.get("battle_script", "")).is_empty(): return WIN_HERO
	return WIN_CREATURE

static func lab_rarity(shop: Dictionary) -> String:
	for level: String in RARITY_ORDER:
		if str(shop.get("name", "")).begins_with(level): return level
	return "Common"

## A hero of the researching player opened a laboratory or menagerie: its
## first visit in the chapter pays.
static func visit(state: ELAdventureSession, hero: Dictionary, shop: Dictionary) -> void:
	var player := int(hero.get("owner", -1))
	if not ELFirstResearch.enabled(state) or people(state, player).is_empty(): return
	var record := ELFirstResearch.data(state, player)
	if not record.has("visited"): record.visited = []
	if record.visited.has(int(shop.uid)): return
	record.visited.append(int(shop.uid))
	ELFirstResearch.earn(state, player, int(LAB_POINTS[lab_rarity(shop)]))

# --- Campaign ------------------------------------------------------------------

## The record a won chapter carries, with the chapter's points; {} when off.
static func carry(state: ELAdventureSession) -> Dictionary:
	var player := local_player(state)
	if not ELFirstResearch.enabled(state) or people(state, player).is_empty(): return {}
	var record := ELFirstResearch.data(state, player).duplicate(true)
	record.points = int(record.points) + CHAPTER_POINTS
	record.earned = int(record.earned) + CHAPTER_POINTS
	# Laboratories belong to the chapter's map.
	record.visited = []
	return record

## Chapter start (after the intermission): the campaign's choice, then the
## carried record, or for a chapter begun from the chapter list the allowance.
static func start_chapter(state: ELAdventureSession, data: Dictionary, block: Dictionary) -> void:
	ELFirstResearch.configure(state, bool(data.get("research_rules", false)))
	var player := local_player(state)
	if not ELFirstResearch.enabled(state) or not state.players.has(player): return
	var carried: Variant = ELFirstResearch.cleaned(state.map.profile, block.get("research")) if block.get("research") is Dictionary else null
	if carried is Dictionary:
		carried.visited = []
		state.players[player].research = carried
	else:
		state.players[player].erase("research")
		var record := ELFirstResearch.data(state, player)
		if block.is_empty():
			var points: int = ALLOWANCE[clampi(int(data.get("row", 0)), 0, ALLOWANCE.size() - 1)]
			record.points = points
			record.earned = points
	state.event.emit({"kind": "research_changed", "player": player, "node": -1})

## The carried record's shape, without the tree (ELSecondCampaign.valid).
static func valid_carried(raw: Variant) -> bool:
	return raw is Dictionary and raw.get("done") is Array and raw.size() <= 16
