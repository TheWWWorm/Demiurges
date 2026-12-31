class_name ELFirstRandomMapV2
extends RefCounted
## Versioned, deterministic Etherlords I skirmish maps. Only topology and
## placements are generated here: models, spellbooks, production, shops and
## monster difficulty variants come from the user's mounted first game.
##
## API: generate(profile, options) returns a complete ELAdventureMap or null.
## `config`, `report` and `error` describe the last attempt. The canonical
## configuration is attached as random_map metadata for save regeneration.

const VERSION := 2
const SCENERY_VERSION := 3
const LANDSCAPE_VERSION := 4
const WILDERNESS_VERSION := 5
const RELIEF_VERSION := 6
const PLACEMENT_VERSION := 7
const FRONTIERS_VERSION := 8
const GUARDED_PRIZES_VERSION := 9
const REGIONAL_LANDSCAPES_VERSION := 10
const GUARD_POSTS_VERSION := 11
const LIVING_WILDS_VERSION := 12
const STOCK_LAYOUT_VERSION := 13
## Version 14 keeps every prop on the ground of its own art set: snow pines
## and ice only on snow, cacti and red rock only on the tan ground, and so
## on. Version 13 copied the stock maps' few strays (snow pines among the
## cacti, snowy rocks on the dark ground), laid brown and dark earth under
## its snow pines and let large props reach across a climate border.
const CLIMATE_PROPS_VERSION := 14
## Version 15 stocks only what the stock missions offer. Shops leave out
## the five cards switched off in the card table (Use "-": BSMG, GIFT,
## MNFL, RSET, SMGS, with no name and on no stock map; every other card a
## version 14 shop could sell is sold by some stock shop), prizes leave
## out the artifacts no stock map places (UNPLACED_ARTIFACTS) and guards
## leave out the "<name> D" copies of creatures, which no stock map places.
const STOCK_CONTENT_VERSION := 15
## Version 16 lists where an installed Etherlords II's shore pieces stand
## (ELFirstShoreDecor draws them): a quay beside each harbor, a moored ship
## at each homeland harbor, and wrecks with drifting flotsam in sheltered
## water. The list is metadata only: no map object, blocked cell or draw
## from the layout's random stream, so a version 16 map plays exactly as
## the version 15 map of the same settings, and the list is the same with
## or without the second game installed.
const SHORE_DECOR_VERSION := 16
## Version 17 spreads the creatures over their kinds. Each draw counts the
## kinds already chosen (a creature's "<name> D" copy is the same kind) and
## takes one of the least met among the equally fitting choices, and a
## creature of a single race's ground passes over kinds met within twelve
## tiles. Earlier versions came back to the same few kinds across a map.
const VARIETY_VERSION := 17
## Version 18 places what a site is worth, after the stock single and
## multiplayer missions (issue #470): a guard's level follows the kind of site
## it guards as well as the distance, and no site has two guards; a resource
## pile holds one resource and looks like it; Rare and Unique shops and
## portals, upgraded mines and neutral ether sources stand away from the
## castles; and each player's frontier mines are of the same number and
## levels, at similar walking distances over ways the woods leave open, with fewer frozen fire mines.
const SITE_VALUES_VERSION := 18
## Version 19 uses the same roads, entrances and guarded borders at all
## three settings. The scenery control widens lanes before the woods grow.
const SCENERY_BUDGET_VERSION := 19
const LATEST_VERSION := SCENERY_BUDGET_VERSION
## Minimal, Normal, Dense. Limit both the share of dry land and the share
## of the available woodland. The latter keeps the levels distinct on
## small islands where buildings and ports already take up much of the land.
const SCENERY_LAND_SHARE := [0.22, 0.34, 0.44]
const SCENERY_MASS_SHARE := [0.40, 0.62, 0.84]
## Version 18: guard levels by kind of site, for sites up to 15, up to 30 and
## over 30 steps from the nearest castle. Rounded means of the stock single
## and multiplayer missions.
const SITE_GUARDS := {
	"basic_mine": [2, 3, 4], "gem_mine": [3, 4, 4], "frozen_fire": [4, 6, 6], "mana_nodes": [2, 4, 5],
	"factories": [4, 4, 5], "laboratories": [2, 4, 7], "additional_buildings": [3, 4, 5],
	"resource_cuts": [3, 4, 5], "global_spells": [4, 5, 6], "artefacts": [4, 6, 7],
}
## Version 18: how often a stray pile is of each resource, in the stock shares.
const PILE_KINDS := [["Stone", 31], ["Root", 16], ["Lotus", 12], ["Emerald", 11], ["Sapphire", 10], ["Diamond", 10], ["Ruby", 10]]
## Version 18: cards of each color a shop lists at its three levels, by
## rarity, as the stock Rare and Unique shops do.
const RARE_SHELVES := {
	"Rare": [[["Rare", 5]], [["Common", 2], ["Rare", 2]], [["Unique", 3]]],
	"Unique": [[["Unique", 4]], [["Rare", 3], ["Unique", 2]], [["Unique", 3]]],
}
## The Artefacts rows no stock map, campaign or script places: the program
## gives RodOfDefence to fort garrisons; the other three are never handed out.
const UNPLACED_ARTIFACTS := ["RodOfDefence", "RodOfFire", "RodOfInsanity", "RodOfReflection"]
const DailyCoverage := preload("first_daily_coverage.gd")
const Reachability := preload("first_map_reachability.gd")
const EncounterPlacement := preload("first_encounter_placement.gd")
const PREFIX := "el1_random_v"
const COLORS := ["Green", "Blue", "Red", "Black"]
const SIZES := [64, 96, 128, 160]
const LAYOUTS := ["frontier", "lakes", "crossroads", "archipelago", "inland_sea", "river_delta", "ring", "peninsulas"]
const ECONOMIES := ["scarce", "normal", "rich"]
const GUARDS := ["none", "normal", "strong"]
const GEMS := {"Green": "Emerald", "Blue": "Sapphire", "Red": "Ruby", "Black": "Diamond"}
const SUMMONS := {"Green": "SVWR", "Blue": "SKWR", "Red": "SCWR", "Black": "SSWR"}
const NO_SPOT := Vector2i(-1, -1)
const SCENERY_PATCH_SIZE := 12
const OPENING_DISTANCE := 12
const WILDERNESS_SPACING := 12
const FRONTIER_SITE_GAP := 8
## Rows before a version 13 castle's open sides kept free of sites and creatures.
const CASTLE_APRON := 8
## An eight-cell tower centred five cells in leaves room behind its walls.
const CASTLE_INSET := 5
## Version 18: how far past the castle's clear rows its ring of woods
## stands, and how far the opening economy moves out to clear it.
const HOME_RING_GAP := 3
const HOME_RING_PUSH := 7.0
const STARTER_ENCOUNTERS := ["Carnivorous Fingus", "Lesser Bee Hive", "Mech Worm", "River Halo", "Small Velos"]
const JOURNEY_ENCOUNTERS := ["OrcShaman", "Sea Halo"]
const WILDERNESS_ENCOUNTERS := ["Giant Fingus", "OrcGuard", "Small Bee Hive", "Mech Wyrm"]
const FRONTIER_ENCOUNTERS := ["Small Tick Hive", "Gibberling Gang", "Medium Bee Hive"]
const STARTER_LAIR := "Starter encounter"
const ROAD_SERVICES := ["SpringOfStrength", "SpringOfDexterity", "Teacher", "Magister", "MageWagon",
	"TraderWagon", "GnomeMerchant", "GnomeAlchemist"]
const CARDINAL := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
enum Landform { MEADOW, WOODS, RIDGE }
enum FrontierSite { OPTIONAL, PORTAL, ETHER, MINE }
const LAND_GROUND := {
	"Green": [1, 0, 3], "Blue": [4, 7, 18], "Red": [11, 8, 10], "Black": [13, 15, 12],
}
const SCENERY_FAMILIES := {
	"Green": [["greenforest", "greentree", "greenbush"], ["greenstone", "greenrock"]],
	"Blue": [["bluepine", "blueel"], ["blueice", "bluestone", "blue_hill", "blue_rock"]],
	"Red": [["red_bush", "red_tree"], ["redhill", "red_stone", "red_rock", "red_voulcan"]],
	"Black": [["blacktree", "blackbush"], ["blackcrater", "blackhill", "blackstone", "rock_"]],
}

## Version 13 scenery mix: each prop's share (per mille) of the scenery
## cover on each ground across the 37 stock missions (docs/first_map_survey.md).
## Prop names follow the art sets, not the ground: the dark Chaot ground
## carries the grey cliffs and black trees, the tan Synthet ground the red
## rocks and bushes. Large cliffs make up half the cover outside the snow.
const STOCK_SCENERY := {
	"Green": {"GreenRock04": 101, "GreenForest04": 86, "GreenRock00": 83, "GreenForest05": 80, "GreenRock03": 71,
		"GreenForest06": 71, "GreenRock01": 52, "GreenStone_9": 44, "GreenForest02": 43, "GreenForest03": 38,
		"GreenBush07": 32, "GreenRock05": 29, "GreenStone_8": 26, "GreenRock02": 26, "GreenForest01": 22,
		"GreenStone_1": 15, "GreenTree01": 15, "GreenStone_2": 13, "GreenTree02": 12, "GreenBush08": 11,
		"GreenStone_10": 11, "GreenStone_5": 10, "GreenBush02": 8},
	"Blue": {"BluePine1_4": 405, "BluePine1_2": 116, "BluePine1_3": 115, "BluePine1_5": 113, "Blue_rock1_6": 62,
		"BluePine1_1": 33, "BlueIce_4": 33, "BlueIce_3": 16, "BlueIce_2": 16, "Blue_rock1_7": 8, "BlueIce_1": 8,
		"BlueIce_10": 8},
	"Red": {"rock_2": 186, "rock_1": 144, "rock_4": 135, "BlackTree_22": 53, "rock_3": 51, "BlackHill_1": 32,
		"BlackTree_23": 31, "rock_5": 29, "BlackStone_1": 24, "Blue_rock1_5": 24, "rock_6": 23, "rock_7": 21,
		"rock_8": 18, "Blue_rock1_6": 18, "BlackTree_21": 18, "BlackHill_2": 14, "Blue_rock1_1": 13,
		"BlackStone_2": 8, "BlueStone_1": 8, "BlackStone_4": 8, "Blue_rock1_7": 8},
	"Black": {"Red_rock_2": 130, "Red_Bush_1": 109, "Red_Stone_1": 85, "Red_rock_4": 82, "Red_rock_6": 66,
		"Red_Stone_2": 59, "Red_Bush_4": 58, "Red_rock_1": 52, "Red_rock_3": 48, "Red_rock_5": 44, "Red_Stone_4": 35,
		"Red_Bush_2": 28, "Red_Bush_3": 24, "Red_Stone_3": 20, "Red_rock_7": 18, "BluePine1_5": 10,
		"Red_Voulcan_5": 10, "Red_Voulcan_6": 9, "BluePine1_3": 8},
}

## Single-tile stock props for each ground, used to close the last gaps
## inside a mass so it does not hold sealed pockets.
## Each blocks its tile visibly: flat slabs, stones and bushes a fifth of
## a tile high and the thin dead trees read as open ground.
const STOCK_FILLERS := {
	"Green": ["GreenForest03", "GreenBush07", "GreenForest03", "GreenStone_10", "GreenStone_5"],
	"Blue": ["BluePine1_1", "BluePine1_1", "BlueStone_4"],
	"Red": ["BlackTree_13", "BlackTree_13", "BlackStone_5", "blackbush_5"],
	"Black": ["Red_Voulcan_2", "Red_Voulcan_1", "Red_Tree_7", "Red_Tree_7"],
}

## The stock missions mix small shrubs, stones and individual trees.
## Keep flat ice out of the pass-blocking fillers. A repeated name gives
## the more common models another share of the available cells.
const FIELD_FILLERS := {
	"Green": ["GreenBush07", "GreenForest03", "GreenBush07", "GreenForest03", "GreenStone_10", "GreenBush08", "GreenStone_5", "GreenStone_7"],
	"Blue": ["BluePine1_1", "BluePine1_1", "BluePine1_1", "BlueEl_1", "BlueEl_2", "BlueStone_4", "BlueStone_5", "Blue_Hill1_1"],
	"Red": ["blackbush_6", "blackbush_5", "BlackTree_13", "blackbush_4", "BlackTree_11", "BlackTree_12",
		"BlackStone_7", "BlackStone_5", "BlackTree_14", "blackbush_3", "BlackCrater_1", "BlackCrater_2"],
	"Black": ["Red_Tree_9", "Red_Stone_6", "Red_Voulcan_2", "Red_Tree_7", "Red_Tree_8", "Red_Voulcan_1", "Red_Tree_1"],
}

## Version 18: two-by-two stock props for each ground, to stand where four
## one-cell fillers fill a square (see _merge_small_props).
const MERGED_PROPS := {
	"Green": ["GreenForest02", "GreenTree01", "GreenTree02", "GreenBush02", "GreenBush05"],
	"Blue": ["BluePine1_2", "BluePine1_5"],
	"Red": ["BlackStone_1", "BlackStone_2"],
	"Black": ["Red_Bush_1", "Red_Bush_2", "Red_Bush_3", "Red_Bush_4", "Red_Voulcan_3", "Red_Voulcan_4"],
}

## Version 14: the ground each art set belongs to, by name prefix (see
## STOCK_SCENERY: the red art stands on tan ground, the black art and the
## grey rock_ cliffs on the dark red ground).
const ART_GROUND := [["green", "Green"], ["blue", "Blue"], ["red", "Black"], ["black", "Red"], ["rock_", "Red"]]

## Stock props a tenth of a tile high: they block a tile but look like
## open ice, so version 13 leaves them out of its mix.
const FLAT_PROPS := ["BlueIce_1", "BlueIce_2", "BlueIce_3", "BlueIce_4", "BlueIce_10"]

## The open field between snowy ridges can be wider than a woodland lane.
const SNOW_FIELD_DEPTH := 4

var error := ""
var config: Dictionary = {}
var report: Dictionary = {}
var _map: ELAdventureMap
var _profile: ELProfile
var _rng := 1
var _terrain_seed := 1
var _catalog: Dictionary = {}
var _land: Array[int] = []
## The four corners of a cell may change during placement. Only the
## movement flag of each tile type stays constant throughout a layout.
var _walk_tiles := PackedByteArray()
var _palette: Dictionary = {}
var _base := 0
var _water := -1
var _occupied := PackedByteArray()
var _reserved := PackedByteArray()
var _corridor := PackedByteArray()
var _anchors: Array[Vector2i] = []
var _colors: Array[String] = []
var _climates := PackedByteArray()
var _starts: Array[Dictionary] = []
var _next_id := 1
var _important: Array[int] = []
var _route_grid: AStarGrid2D
var _shop_stocks: Dictionary = {}
var _network := PackedByteArray()
var _network_points: Array[Vector2i] = []
var _shape_phase := 0.0
var _home_radius := 14.0
var _reward_centers: Array[Dictionary] = []
var _land_labels := PackedInt32Array()
var _sea_labels := PackedInt32Array()
var _land_regions: Array = []
var _sea_regions: Array = []
var _ports: Array[Dictionary] = []
var _landscape := PackedByteArray()
var _canopy := PackedFloat32Array()
var _relief := PackedFloat32Array()
var _rock := PackedFloat32Array()
var _shore := PackedByteArray()
var _exploration_access := PackedInt32Array()
# Only refresh the expedition paths when a candidate had room but
# lost its route. A site that did not fit cannot use a new route.
var _missed_trail := false
var _outlying_regions := {}
var _guard_queue: Array[Dictionary] = []
var _home_lairs: Array[Dictionary] = []
var _trunk_points: Array[Vector2i] = []
var _guard_safe := PackedByteArray()
var _scenery_paths := PackedByteArray()
# Memo of the footprint-independent part of _expedition_trail: the depth of
# each cell in the route tree and whether its walk to the root is clear.
# Invalidated whenever occupancy or the route tree changes.
var _trail_depth := PackedInt32Array()
var _trail_clear := PackedByteArray()
var _trail_stale := true
# Harbor routes by destination cell; cleared whenever the route grid changes.
var _port_routes := {}
# Where the last failed access check found an unreachable site.
var _unreached := Vector2i(-1, -1)
## Version 13 woods: a diagonal step between two blocking objects is no way in.
var _strict_corners := false
## Version 13: sites the ground reached before the woods went in. The woods
## repair keeps every one of them reachable, not only the strategic targets.
var _open_sites: Array[int] = []
## 1 records _open_sites on the next access check, 2 requires them.
var _site_mode := 0
## Cells the last access check reached, kept for the woods repair.
var _last_reached := PackedByteArray()
## Id of the site the last failed access check could not reach.
var _unreached_id := -1
var _reward_guards := {}
var _basins: Array[Transform2D] = []
var _frontier_supplies: Array[Dictionary] = []
var _site_clearance := PackedByteArray()
## Version 13: cells before a castle, kept free of sites and creatures;
## 2 marks the nearest rows, 1 the rest.
var _gate_apron := PackedByteArray()
var _hidden_posts := PackedByteArray()
## Placement skips apron cells marked above this level.
var _apron_level := 0
## Whether the starting economy keeps off the castle approaches, and whether
## that left no room for it.
var _economy_apron := true
var _economy_crowded := false
## Version 13: derived layout seeds tried when a seed's layout fails.
const LAYOUT_VARIANTS := 5
# Rank openings by free prizes, imbalance and early access to rivals
# before missing optional sites and shortcuts to advanced shops.
const OPENING_PRIORITY := 8
var _layout_variant := 0
var _prize_scenery := {}
var _gated_prizes := {}
var _approach_clearings := PackedByteArray()
var _uplands := PackedFloat32Array()
## Version 13 lane network between the scenery masses, laid out before the
## roads so they run along it.
var _lane_mask := PackedByteArray()
var _summits: Array[Vector2i] = []
## A restored mission's recipe (ELRestoredMissions), or "".
var _scenario := ""
## The restored mission's revision (ELRestoredMissions.REVISION): saves keep
## the revision they were started with, so their maps stay as they were.
var _revision := 1
## Creature kinds chosen so far, and how often (version 17, mission
## revision 2).
var _creature_uses := {}
## Version 18: land steps from each home to every cell along the planned
## lanes (-1: no land route), filled as the frontier is laid out.
var _home_steps: Array[PackedInt32Array] = []
## Version 18: the cell each step came from, and the ways kept open through
## the woods from each home to its own frontier sites.
var _home_back: Array[PackedInt32Array] = []
var _home_ways := PackedByteArray()
## Version 18: the castles' rings of woods, which no pocket path crosses.
var _prop_climates := PackedStringArray()
var _ring_mask := PackedByteArray()
## With little land per castle, keep only the inner clearing free of sites.
var _compact_homes := false
var _ring_keep := PackedByteArray()
var _ring_inside := PackedByteArray()
## Version 18: whose ring (home + 1) holds each cell, inside or on the band.
var _ring_home := PackedByteArray()
var _ring_only := false
## Version 18: a home with no room past its ring may stand a site in its
## clearing, never on the ring itself.
var _ring_loose := false
## Version 18: set while a site looks for its spot.
var _site_search := false
## Version 18: the stock clear approach, which no site in the ring takes.
var _approach := PackedByteArray()
## Version 18: while the ring's gates are posted; they may stand between a
## home and its starting sites, never its piles and first scroll.
var _ring_gating := false
## Version 18: how many of the homes' piles and first scrolls were free when
## the ring's gates began.
var _ring_free := 0
var _ring_count := 0
## Version 18: the ring's gates, which the starting sites' free ways ignore.
var _ring_gates := {}
## Version 18: set to build a layout without the castles' rings of woods.
var _no_rings := false
const UNFAIR_HOMES := "The homes could not start alike."
## Version 18: ring cells the woods take even beside a site's room.
var _ring_force := PackedByteArray()
## Version 18: each cell's zone (home i is i, the land beyond it i plus the
## number of players, the middle twice that; -1 none), and each start
## zone's reach in steps.
var _zone_label := PackedInt32Array()
var _zone_reach: Array[int] = []
## Version 18: the crossings left open between zones, each a few cells
## wide, for the gate guards ({cells, center, pair}).
var _zone_gaps: Array[Dictionary] = []
## Version 18: the fewest creature zones a walk from any castle enters to
## reach each cell, once the gates stand.
var _zone_fights := PackedInt32Array()
## Version 18: how many cells around a new gate must be free of other
## creatures. A narrow passage still needs at least two clear cells.
var _gate_room := 2
## Version 18: whether a spot search looks for room around sites first;
## heroes, creatures and piles stand where they always did.
var _spot_room := true
## Entrances of the Rare and Unique buildings placed on this layout.
var _shop_rims: Array[Rect2i] = []
var _trade_facing := {}
## Limits the current starting shop search, including compact fallbacks.
var _shop_walk: DailyCoverage
## Version 18: object counter at the last measurement of homeland paths.
var _last_home_site := -1
## Version 18: how far a home's recruitment scrolls go, as a share of the
## usual distance (see _home_fit).
var _scroll_fit := 1.0
## Savage Desert: the Cyclops's cell and his id.
var _lair := NO_SPOT
## Restored missions: the props placed by hand (permanent ids).
var _authored := {}
var _lair_id := -1
## Evil Dale: the open dale (1 per cell), with a margin kept free of water,
## and the ground colour of each terrain corner.
var _dale := PackedByteArray()
var _dale_margin := PackedByteArray()
var _dale_colors := PackedStringArray()
## Version 16 shore pieces: cells already given to a piece, and cells
## under a map object.
var _decor_claimed := PackedByteArray()
var _decor_taken := PackedByteArray()

static func defaults(version := VERSION) -> Dictionary:
	return {"version": version, "seed": "212", "size": 96, "players": 4,
		"layout": "frontier", "biome": "mixed", "resources": "normal",
		"starting_resources": "normal", "guards": "normal", "faction": "Green",
		"roads": true, "scenery": 1, "castle_health": 30, "naval": false, "water": "normal", "coast": "rugged"}

## Bad imported configurations fail explicitly. JSON represents integers as
## doubles, so integral finite doubles are accepted, but booleans never are.
static func normalize(options: Dictionary, version := VERSION) -> Dictionary:
	var result := defaults(version)
	for key: Variant in options:
		if key is not String or not (result.has(key) or key in ["scenario", "revision"]): return {}
	for key: String in ["version", "size", "players", "scenery", "castle_health"]:
		var value: Variant = options.get(key, result[key])
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or float(value) != floor(float(value)): return {}
		result[key] = int(value)
	if result.version < VERSION or result.version > LATEST_VERSION or result.size not in SIZES or result.players < 2 or result.players > 4 or result.scenery < 0 or result.scenery > 2 or result.castle_health not in [20, 30, 60]: return {}
	for key: String in ["seed", "layout", "biome", "resources", "starting_resources", "guards", "faction", "water", "coast"]:
		var value: Variant = options.get(key, result[key])
		if value is not String: return {}
		result[key] = value
	if result.seed.strip_edges().is_empty() or result.seed.length() > 64: return {}
	for at in result.seed.length():
		if result.seed.unicode_at(at) < 32 or result.seed.unicode_at(at) == 127: return {}
	if result.layout not in LAYOUTS or (result.biome != "mixed" and result.biome not in COLORS) or result.resources not in ECONOMIES or result.starting_resources not in ECONOMIES or result.guards not in GUARDS or result.faction not in COLORS: return {}
	var roads: Variant = options.get("roads", true)
	if roads is not bool: return {}
	result.roads = roads
	var naval: Variant = options.get("naval", false)
	if naval is not bool or result.water not in ["low", "normal", "high"] or result.coast not in ["smooth", "rugged"]: return {}
	result.naval = naval
	# A restored mission's recipe. Absent from plain random maps, so their
	# ids and seeds stay as they were.
	if options.has("scenario"):
		var scenario: Variant = options.scenario
		if scenario is not String or scenario not in ELRestoredMissions.SCENARIOS or result.version < CLIMATE_PROPS_VERSION: return {}
		result["scenario"] = scenario
		# Later revisions of the mission's own ground; the first has no key.
		if options.has("revision"):
			var revision: Variant = options.revision
			if typeof(revision) not in [TYPE_INT, TYPE_FLOAT] or float(revision) != floor(float(revision)) or int(revision) < 2 or int(revision) > ELRestoredMissions.REVISION: return {}
			result["revision"] = int(revision)
	elif options.has("revision"): return {}
	return result

static func presets() -> Array[Dictionary]:
	return [
		{"id": "quick", "name": "Quick duel", "description": "Two castles, nearby mines and short overland approaches.", "options": {"size": 64, "players": 2, "layout": "frontier", "castle_health": 20}},
		{"id": "frontier", "name": "Frontier", "description": "A broad continent with organic bays and several routes between rivals.", "options": {"size": 96, "players": 4, "layout": "frontier"}},
		{"id": "archipelago", "name": "Island chains", "description": "Independent island kingdoms and rich outlying islands. Ships are essential.", "options": {"size": 128, "players": 4, "layout": "archipelago", "naval": true, "water": "high"}},
		{"id": "inland_sea", "name": "Inland sea", "description": "Coastal kingdoms compete around a central sea and its valuable islands.", "options": {"size": 128, "players": 4, "layout": "inland_sea", "naval": true}},
		{"id": "delta", "name": "River delta", "description": "Meandering navigable rivers separate fertile provinces and delta islands.", "options": {"size": 96, "players": 4, "layout": "river_delta", "naval": true}},
		{"id": "ring", "name": "Ring of kingdoms", "description": "An island ring broken by navigable straits encloses a contested central sea.", "options": {"size": 128, "players": 4, "layout": "ring", "naval": true}},
		{"id": "peninsulas", "name": "Peninsulas", "description": "Long coastal fingers allow a central land war and seaborne flanking routes.", "options": {"size": 128, "players": 4, "layout": "peninsulas", "naval": true}},
		{"id": "lakes", "name": "Lake country", "description": "Linked lakes and rivers create an inland sailing network.", "options": {"size": 128, "players": 4, "layout": "lakes", "naval": true}},
		{"id": "crossroads", "name": "Crossroads", "description": "Four approaches meet at a valuable contested crossroads.", "options": {"size": 96, "players": 4, "layout": "crossroads"}},
		{"id": "scarcity", "name": "Scarcity", "description": "Fewer spare resources, stronger frontier guards and a lean treasury.", "options": {"size": 96, "players": 4, "resources": "scarce", "starting_resources": "scarce", "guards": "strong"}},
		{"id": "conquest", "name": "Rich conquest", "description": "Abundant mines and rewards support longer wars between fortified castles.", "options": {"size": 128, "players": 4, "resources": "rich", "starting_resources": "rich", "castle_health": 60}}
	]

static func is_random_id(id: String) -> bool:
	return id.begins_with(PREFIX)

static func id_for_config(options: Dictionary) -> String:
	var normalized := normalize(options)
	return "" if normalized.is_empty() else PREFIX + str(normalized.version) + "_" + JSON.stringify(normalized, "", true).sha256_text().left(24)

static func seed_for_config(options: Dictionary) -> int:
	var normalized := normalize(options)
	if normalized.is_empty(): return 1
	return 1 + (int(("el1-random-map-v2:" + str(normalized.seed)).sha256_text().left(8).hex_to_int()) & 0x7fffffff) % 2147483646

static func configuration(map: ELAdventureMap) -> Dictionary:
	if map == null or not map.has_meta("random_map"): return {}
	var value: Variant = map.get_meta("random_map")
	return value.get("config", {}).duplicate(true) if value is Dictionary and value.get("config") is Dictionary else {}

## Hash the actual regenerated data, so changing installed templates cannot
## silently load a save onto different object positions or inventories.
static func content_hash(map: ELAdventureMap) -> String:
	if map == null: return ""
	var data := {"id": map.id, "width": map.width, "height": map.height,
		"terrain": map.terrain.hex_encode(), "roads": map.roads.hex_encode(),
		"creeks": map.creeks.hex_encode(), "colorless": map.colorless.hex_encode(),
		"players": map.players, "objects": map.objects, "mobs": map.mobs,
		"document": map.document}
	if map.has_meta("wilderness_detail"):
		var field: PackedByteArray = map.get_meta("wilderness_detail")
		data["wilderness_detail"] = field.hex_encode()
	if not map.relief.is_empty(): data["relief"] = map.relief.hex_encode()
	return JSON.stringify(data, "", true).sha256_text()

func generate(profile: ELProfile, options: Dictionary = {}) -> ELAdventureMap:
	var map := _generate_layout(profile, options)
	if config.is_empty() or int(config.version) < STOCK_LAYOUT_VERSION: return map
	# On a small island one side can reach a rare shop before fighting.
	# Keep each playable layout until another improves the opening.
	# Equal scores always keep the earlier layout.
	var best := map
	var best_cost := int(report.get("opening_cost", 0)) if _valued() else 0
	if best != null and best_cost == 0: return best
	# Version 13: a seed whose layout leaves a site or economy without room
	# is built again from a derived layout seed. The seed, title and map id
	# stay the same, so the same settings always give the same map.
	var first_error := error
	# Keep the normal budget for wooded starts. The last two
	# attempts may reuse an otherwise playable layout without the ring.
	# Retrying without woods only helps if a layout actually used rings.
	var layouts := LAYOUT_VARIANTS if _valued() else 2
	var plain: Array[int] = []
	if _valued() and error == UNFAIR_HOMES and not _ring_mask.is_empty(): plain.append(0)
	var next_layout := 1
	# Two extra attempts for exposed prizes, unequal openings or a
	# failed start. From version 19 a direct route to a rival through
	# only starter gates also qualifies.
	for attempt in range(1, LAYOUT_VARIANTS + 2):
		if attempt >= LAYOUT_VARIANTS:
			if not _valued() or (best == null and plain.is_empty()) or (best != null and best_cost < 2 * OPENING_PRIORITY): break
		var retry := ELFirstRandomMapV2.new()
		if best == null and attempt >= layouts and not plain.is_empty():
			retry._no_rings = true
			retry._layout_variant = plain.pop_front()
		else:
			retry._layout_variant = next_layout
			next_layout += 1
		map = retry._generate_layout(profile, options)
		if map == null:
			if _valued() and retry.error == UNFAIR_HOMES and not retry._ring_mask.is_empty(): plain.append(retry._layout_variant)
			continue
		var cost := int(retry.report.get("opening_cost", 0)) if _valued() else 0
		if best != null and cost >= best_cost: continue
		best = map
		best_cost = cost
		error = retry.error
		config = retry.config
		report = retry.report
		if retry._layout_variant > 0: report.layout_variant = retry._layout_variant
		if best_cost == 0: return best
	if best != null: return best
	error = first_error
	return null

## One layout; when the castle approaches left no room for a starting
## economy, the same layout again with the economy free to use them.
func _generate_layout(profile: ELProfile, options: Dictionary) -> ELAdventureMap:
	var map := _generate_map(profile, options)
	if map != null or not _economy_crowded: return map
	var retry := ELFirstRandomMapV2.new()
	retry._economy_apron = false
	retry._no_rings = _no_rings
	retry._layout_variant = _layout_variant
	map = retry._generate_map(profile, options)
	error = retry.error
	config = retry.config
	report = retry.report
	return map

func _generate_map(profile: ELProfile, options: Dictionary) -> ELAdventureMap:
	error = ""
	report = {}
	config = normalize(options)
	if config.is_empty(): return _fail("Invalid random-map configuration. Choose a supported preset or correct the imported settings.")
	if profile == null or profile.id != "el1": return _fail("Random maps require Etherlords I game files.")
	_profile = profile
	_rng = seed_for_config(config)
	if _layout_variant > 0: _rng = hash([_rng, _layout_variant]) & 0x7fffffff
	_terrain_seed = _rng
	if not _read_catalog(): return null
	_map = ELAdventureMap.new()
	_map.profile = profile
	_map.id = id_for_config(config)
	_map.width = config.size
	_map.height = config.size
	_map.title = "Random map · %s · %s" % [str(config.layout).capitalize(), config.seed]
	_map.objective = "Destroy every rival castle. Keep your own castle standing."
	_map.set_meta("random_map", {"version": config.version, "config": config.duplicate(true)})
	_map.document = _node("scenario", {}, "", [_node("title", {}, _map.title), _node("objective", {}, _map.objective),
		_node("win_condition", {}, "Destroy every rival castle."), _node("lose_condition", {}, "Your castle loses all of its energy."),
		_node("description", {}, "Expand from your homeland, capture mines and shops, and discover the scrolls that summon stronger heroes."),
		_node("random_map", {"version": str(config.version), "config": JSON.stringify(config, "", true), "catalog_hash": _catalog_hash()})])
	_scenario = str(config.get("scenario", ""))
	_revision = int(config.get("revision", 1))
	_lair = NO_SPOT
	_authored.clear()
	_lair_id = -1
	if not _scenario.is_empty():
		# The document keeps the recipe's own words (saves compare it); the
		# shown title and objective follow the edition's language.
		_map.title = ELRestoredMissions.title(profile, _scenario)
		_map.objective = ELRestoredMissions.text(profile, _scenario, "objective")
		for child: Dictionary in _map.document.children:
			var field := str(child.get("tag", ""))
			var pair: Array = Dictionary(ELRestoredMissions.TEXTS[_scenario]).get(field, [])
			if not pair.is_empty(): child.text = str(pair[1])
	_next_id = 1
	_important.clear()
	_starts.clear()
	_anchors.clear()
	_climates.clear()
	_colors.clear()
	_shop_stocks.clear()
	_ports.clear()
	_land_regions.clear()
	_sea_regions.clear()
	_land_labels.clear()
	_sea_labels.clear()
	_outlying_regions.clear()
	_guard_queue.clear()
	_home_lairs.clear()
	_trunk_points.clear()
	_guard_safe.clear()
	_scenery_paths.clear()
	_reward_guards.clear()
	_basins.clear()
	_frontier_supplies.clear()
	_site_clearance.clear()
	_prize_scenery.clear()
	_gated_prizes.clear()
	_approach_clearings.clear()
	_home_steps.clear()
	_home_back.clear()
	_home_ways.clear()
	_shop_rims.clear()
	_trade_facing.clear()
	_ring_mask.clear()
	_compact_homes = false
	_ring_keep.clear()
	_ring_inside.clear()
	_ring_home.clear()
	_approach.clear()
	_ring_gating = false
	_ring_gates = {}
	_zone_label.clear()
	_zone_reach.clear()
	_zone_gaps.clear()
	_zone_fights.clear()
	_map.terrain.resize((_map.width + 1) * (_map.height + 1))
	_map.roads.resize(_map.width * _map.height)
	_map.creeks.resize(_map.roads.size())
	_map.colorless.resize(_map.roads.size())
	_occupied.resize(_map.roads.size())
	_occupied.fill(0)
	_trail_stale = true
	_port_routes.clear()
	_reserved.resize(_map.roads.size())
	_reserved.fill(0)
	_gate_apron.resize(_map.roads.size())
	_gate_apron.fill(0)
	_hidden_posts.clear()
	_corridor.resize(_map.roads.size())
	_corridor.fill(0)
	if config.version >= PLACEMENT_VERSION: _guard_safe.resize(_map.roads.size())
	if config.version >= FRONTIERS_VERSION: _scenery_paths.resize(_map.roads.size())
	if config.version >= GUARDED_PRIZES_VERSION:
		_site_clearance.resize(_map.roads.size())
		_site_clearance.fill(255)
		_approach_clearings.resize(_map.roads.size())
		if _has_scenery(): _read_prize_scenery()
	_network.resize(_map.roads.size())
	_network.fill(0)
	_network_points.clear()
	_route_grid = AStarGrid2D.new()
	_route_grid.region = Rect2i(1, 1, _map.width - 2, _map.height - 2)
	_route_grid.cell_size = Vector2.ONE
	_route_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_route_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_route_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_route_grid.update()
	if _scenario == ELRestoredMissions.EVIL_DALE: _build_dale()
	_start_points()
	if _scenario == ELRestoredMissions.SNOWFLAKE_MAZE: _reserve_maze()
	if config.version >= FRONTIERS_VERSION and not config.naval: _build_basins()
	if config.version >= LANDSCAPE_VERSION:
		_build_landscape()
		_add_outlying_islands()
	_make_terrain()
	if config.naval and not _prepare_naval_terrain(): return null
	if config.version >= SCENERY_BUDGET_VERSION and config.biome == "mixed" and _scenario.is_empty():
		_connect_climates()
	if config.version >= RELIEF_VERSION: _shore = _shore_distance()
	if config.version >= REGIONAL_LANDSCAPES_VERSION: _build_uplands()
	if config.version >= LANDSCAPE_VERSION: _weight_landscape_routes()
	# On a large island, the last layout can leave the castle inland
	# if pushing it to the shore made the narrow exits impossible to guard.
	if _valued() and _scenario.is_empty() and config.naval and (_layout_variant < 4 or _map.width < 128):
		_coastal_castles()
	if not _make_players(): return null
	if config.naval and not _make_ports(): return null
	_make_routes()
	if config.version >= PLACEMENT_VERSION: _trunk_points.assign(_network_points)
	if not _make_homelands(): return null
	if not _make_frontiers(): return null
	if _scenario == ELRestoredMissions.SAVAGE_DESERT and not _make_cyclops_lair(): return null
	if config.naval: _populate_islands()
	# Try another layout early if more than a quarter of the buildings
	# are crowded. Reserve later attempts for access and fairness repairs.
	if _compact_homes and _layout_variant < 2 and _crowded_sites():
		return _fail("Too many sites are crowded together in the starting lands.")
	var cliff_ids := Vector2i.ZERO
	if config.version >= LANDSCAPE_VERSION:
		if not _check_access(true): return null
		if config.version >= REGIONAL_LANDSCAPES_VERSION and _has_scenery():
			# Claim room for the mountains before optional sites and encounters
			# use up their slopes. The opening sites already have clear paths.
			cliff_ids.x = _next_id
			_place_regional_cliffs(_scenery_land(), _scenery_catalog())
			cliff_ids.y = _next_id
			if cliff_ids.x != cliff_ids.y and not _check_access(true): return null
		if config.version >= PLACEMENT_VERSION:
			_make_frontier_forts()
			_make_frontier_prizes()
		_make_exploration_sites()
	if config.version >= WILDERNESS_VERSION and config.guards != "none":
		if config.version >= GUARD_POSTS_VERSION: _prepare_starter_lairs()
		else: _make_encounters()
		if not _check_access(true): return null
	if config.version >= FRONTIERS_VERSION:
		_place_frontier_supplies()
	var first_decoration := _next_id
	if config.version >= STOCK_LAYOUT_VERSION and _has_scenery():
		# Under the woods' corner rule: a gap between two fixed objects
		# cannot be reopened by clearing woods.
		_site_mode = 1
		_strict_corners = true
		var recorded := _check_access()
		_strict_corners = false
		_site_mode = 0
		if not recorded: return null
	if _has_scenery():
		if config.version == VERSION:
			_make_legacy_scenery()
		else:
			# Keep a route to every strategic target before adding blockers.
			if config.version == SCENERY_VERSION and not _check_access(true): return null
			_make_scenery()
	if config.version >= GUARDED_PRIZES_VERSION and not _reconnect_landscape(first_decoration, cliff_ids): return null
	if config.version >= STOCK_LAYOUT_VERSION and _has_scenery() and not _open_corner_gaps(first_decoration, cliff_ids): return null
	if config.version >= STOCK_LAYOUT_VERSION and _has_scenery():
		# The woods closed over the old opening routes. Find them again on
		# the finished ground so guards still leave every opening site free.
		_guard_safe.fill(0)
		var opened := false
		_strict_corners = true
		_site_mode = 2
		for attempt in 8:
			_unreached = Vector2i(-1, -1)
			if _check_access(true):
				opened = true
				break
			if _unreached.x < 0: return null
			# Clear the generated woods around a sealed-off site and join
			# the freed ground again.
			var site := _unreached
			if attempt < 4 and _carve_woods(_unreached_id, first_decoration, cliff_ids):
				if not _reconnect_landscape(first_decoration, cliff_ids): return null
				continue
			# Version 18: the castles' rings of woods stay while any other
			# way is left.
			var spare := not _ring_mask.is_empty() and attempt < 7
			_map.objects = _map.objects.filter(func(item: Dictionary) -> bool:
				return item.group != "terrain_objects" or int(item.permanent_id) < first_decoration or Vector2i(item.x, item.y).distance_squared_to(site) > (6 + attempt * 3) * (6 + attempt * 3) or (spare and _ring_mask[_index(Vector2i(item.x, item.y))] != 0))
			if not _reconnect_landscape(first_decoration, cliff_ids): return null
		# A gap between two fixed objects stays; the game's diagonal step
		# still crosses it.
		_strict_corners = false
		if not opened and not _check_access(true): return null
		_site_mode = 0
	if _valued() and config.guards != "none" and _has_zone_woods() and not _wall_zones(): return null
	if not _check_terrain(): return null
	if config.version >= GUARD_POSTS_VERSION and config.guards != "none":
		if not _post_field_guards(): return null
	# Older recipes filled travel gaps during access repairs, when guards
	# that were still subject to removal counted as nearby activities.
	var early_caches: bool = config.version >= RELIEF_VERSION and config.version < SCENERY_BUDGET_VERSION
	var access_checked := false
	if config.version >= STOCK_LAYOUT_VERSION and _has_scenery():
		# A creature posted in the only gap to a site closes it; it goes.
		var carved := false
		for attempt in 6:
			_unreached_id = -1
			var count := _map.objects.size()
			if _check_access(false, early_caches):
				# A successful check can add travel caches. Run the final
				# check again if that happened or guards need resealing.
				access_checked = _valued() and not carved and count == _map.objects.size()
				break
			carved = true
			# Version 18: a zone gate shut in by the woods cut since holds
			# nothing; it goes, and the rivals' walks get their guards again.
			if _valued() and _unreached_id in report.get("zone_gates", []):
				_drop_creature(_unreached_id)
				continue
			if _unreached_id < 0 or not _carve_woods(_unreached_id, first_decoration, cliff_ids, true): return null
		error = ""
		# Woods cut for access can open a way between two castles; the
		# rivals' walks get their guards again.
		if carved and not _zone_fights.is_empty():
			if _free_openings() > 0: carved = true
			if not _reseal_rivals(): return null
			# A ring gate the access checks dropped leaves its ring open.
			if not _ring_mask.is_empty():
				_seal_rings()
				_unreached_id = -1
	if not access_checked and not _check_access(false, early_caches): return null
	if config.version >= SCENERY_BUDGET_VERSION and config.guards != "none" and _scenario.is_empty():
		_remove_bypassed_guards()
	# Validate what survived access repairs, including on a retry.
	if _valued() and not _zone_fights.is_empty() and not _fair_openings():
		var balanced := _balance_gates()
		# On a cramped island several exits can serve the same sites.
		# Only try the wider search before giving up on the second layout.
		if not balanced and _compact_homes and _layout_variant > 0: balanced = _balance_gates(6)
		if not balanced: return _fail(UNFAIR_HOMES)
		if config.version >= SCENERY_BUDGET_VERSION and _scenario.is_empty(): _remove_bypassed_guards()
		if not _fair_openings(): return _fail(UNFAIR_HOMES)
	# A removed guard no longer counts as an encounter. Survey travel
	# after the last removal, while caches can still shape the terrain.
	if config.version >= SCENERY_BUDGET_VERSION:
		if not _check_access(false, true): return null
		if report.daily_caches > 0 and not _zone_fights.is_empty() and not _fair_openings(): return _fail(UNFAIR_HOMES)
	if _scenario == ELRestoredMissions.SAVAGE_DESERT and not _post_lair_guards(): return null
	if _scenario == ELRestoredMissions.SAVAGE_DESERT and not _clear_rival(): return null
	if _scenario == ELRestoredMissions.EVIL_DALE and not _finish_dale(): return null
	if _scenario == ELRestoredMissions.SNOWFLAKE_MAZE and not _build_maze(): return null
	if not _scenario.is_empty() and _revision >= 2 and not _hand_edits(): return null
	if _valued(): _merge_small_props()
	if config.version >= STOCK_LAYOUT_VERSION: _paint_object_ground()
	if _valued():
		_lava_pools()
		_finish_ether_colors()
	# Stock maps are flat; their hills are props and rock tiles. Version 13
	# keeps the ground level instead of sculpting mesas and shelves.
	if config.version >= WILDERNESS_VERSION and config.version < STOCK_LAYOUT_VERSION: _paint_wilderness_detail()
	if config.version >= RELIEF_VERSION and config.version < STOCK_LAYOUT_VERSION: _shape_relief()
	if config.version >= SHORE_DECOR_VERSION and _scenario.is_empty(): _place_shore_decor()
	if config.version >= SCENERY_BUDGET_VERSION and _scenario.is_empty() and not _check_shop_walks():
		return _fail("No portal is within a day and a half of a shop. Try a different seed.")
	_map.document.children.append(_node("support", {"last_permanent_id": str(_next_id)}))
	report.starts = _starts.duplicate(true)
	if not _ring_gates.is_empty():
		var alive := {}
		for item: Dictionary in _map.objects: alive[int(item.permanent_id) - 1] = true
		report.ring_gates = _ring_gates.keys().filter(func(id: int) -> bool: return alive.has(id))
	if _valued() and config.guards != "none": _confirm_reward_guards()
	if config.version >= PLACEMENT_VERSION: report.reward_guards = _reward_guards.duplicate()
	if config.version >= GUARDED_PRIZES_VERSION: report.gated_prizes = _gated_prizes.duplicate()
	report.seed = config.seed
	report.size = config.size
	report.objects = _map.objects.size()
	report.counts = {}
	for item: Dictionary in _map.objects:
		report.counts[item.group] = int(report.counts.get(item.group, 0)) + 1
	var water_cells := 0
	if _water >= 0:
		for y in _map.height:
			for x in _map.width:
				if _map.tile(x, y) == _water: water_cells += 1
	report.water_fraction = float(water_cells) / float(_map.width * _map.height)
	report.naval = config.naval
	report.ports = _ports.size() if config.naval else 0
	report.landmasses = _land_regions.size() if config.naval else _components(false).regions.size()
	report.water_components = _sea_regions.size() if config.naval else _components(true).regions.size()
	report.water_connected = int(report.water_components) == 1
	report.fingerprint = content_hash(_map)
	_map.set_meta("random_map_report", report.duplicate(true))
	return _map

## Savage Desert: the Cyclops in a clear yard of the north-eastern
## mountains, with a track to him from the nearest road. Placed before the
## scenery, so the cliffs and woods grow around the yard.
func _make_cyclops_lair() -> bool:
	var goal := str(ELRestoredMissions.GOAL_MONSTERS[_scenario])
	if ELFirstMonsters.definition(_profile, goal, 0).is_empty():
		error = "The installed game has no %s creature for this mission." % goal
		return false
	var desired := Vector2i((Vector2(_map.width, _map.height) * ELRestoredMissions.LAIR).round())
	var yard := _find_spot(desired - Vector2i(2, 2), Vector2i(5, 5), 12, -1, true, true)
	if yard == NO_SPOT:
		error = "Could not fit the Cyclops's lair in the north-eastern mountains."
		return false
	for y in range(yard.y, yard.y + 5):
		for x in range(yard.x, yard.x + 5): _reserved[y * _map.width + x] = 1
	_lair = yard + Vector2i(2, 2)
	var nearest := NO_SPOT
	for point: Vector2i in _network_points:
		if nearest == NO_SPOT or point.distance_squared_to(_lair) < nearest.distance_squared_to(_lair): nearest = point
	_lair_id = _place_guard(_lair, goal, 0, false)
	if nearest != NO_SPOT:
		var door := _lair + (nearest - _lair).sign() * 2
		_connect(nearest, door, 1, config.roads, false, true)
	return true

## Savage Desert: the strong guards on the way into the yard, strongest
## nearest the Cyclops. Each stands on the walk from the Chaots' castle, where
## it cuts off nothing but the yard.
func _post_lair_guards() -> bool:
	var grid := ELAdventureGrid.new()
	if not grid.build(_map, _navigation_objects()):
		error = "The Cyclops's guards could not build the movement grid: " + grid.error
		return false
	var first := Vector2i(_starts[0].x, _starts[0].y)
	var previous := PackedInt32Array()
	previous.resize(_map.width * _map.height)
	previous.fill(-2)
	previous[first.y * _map.width + first.x] = -1
	var queue: Array[Vector2i] = [first]
	var head := 0
	var door := -1
	while head < queue.size() and door < 0:
		var at := queue[head]
		head += 1
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var next := at + Vector2i(dx, dy)
				if not grid.contains(next): continue
				var offset := next.y * _map.width + next.x
				if previous[offset] != -2 or grid.land.is_point_solid(next) or _corner_gap(grid, at, next): continue
				previous[offset] = at.y * _map.width + at.x
				queue.append(next)
				if door < 0 and maxi(absi(next.x - _lair.x), absi(next.y - _lair.y)) == 1: door = offset
	if door < 0:
		error = "The Cyclops cannot be reached from the Chaots' castle."
		return false
	# The walk out from the yard, door first.
	var path: Array[Vector2i] = []
	var step := door
	while step >= 0:
		path.append(Vector2i(step % _map.width, step / _map.width))
		step = previous[step]
	var guards: Array = ELRestoredMissions.LAIR_GUARDS.duplicate()
	guards.reverse()
	var at_step := 2
	for name: String in guards:
		if ELFirstMonsters.definition(_profile, name, 0).is_empty(): continue
		var placed := false
		while not placed and at_step < mini(path.size() - 1, 20):
			var cell := path[at_step]
			at_step += 1
			if _gate_apron[cell.y * _map.width + cell.x] != 0 or cell.distance_squared_to(first) < 12 * 12: continue
			var count := _map.objects.size()
			var id := _place_guard(cell, name, 0, false)
			if _check_access(false):
				placed = true
				at_step += 2
				continue
			_map.objects.resize(count)
			_important.erase(id)
		error = ""
	return _check_access(false)

## Savage Desert: the Synthets are beaten and the Chaots play alone. The
## second homeland is laid out as usual, then its castle and lord go; its
## mines and shops stay as spoils, and a remnant of the Synthets' troops
## holds the castle's ground.
func _clear_rival() -> bool:
	var start: Dictionary = _starts[1]
	var gone := [int(start.castle_id), int(start.hero_id)]
	var castle := {}
	for item: Dictionary in _map.objects:
		if int(item.permanent_id) - 1 == int(start.castle_id): castle = item
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not (int(item.permanent_id) - 1) in gone)
	_map.players.resize(1)
	var player: Dictionary = _map.players[0]
	for child: Dictionary in player.children:
		if child.tag == "diplomacy": child.children = child.children.filter(func(opponent: Dictionary) -> bool: return opponent.attrs.id == "1")
	_starts.resize(1)
	if castle.is_empty(): return _check_access(false)
	var size: Vector2i = ELAdventureGrid.footprint(_catalog.castles[str(start.color)], 0).size
	var at := Vector2i(castle.x, castle.y) + size / 2
	var occupied := {}
	for item: Dictionary in _map.objects: occupied[Vector2i(item.x, item.y)] = true
	var remnant := _native_guard(at, [], ELRestoredMissions.REMNANT_LEVEL) if _walkable(at) else ""
	if not remnant.is_empty() and not occupied.has(at):
		var count := _map.objects.size()
		var id := _place_guard(at, remnant, 1, false)
		if not _check_access(false):
			_map.objects.resize(count)
			_important.erase(id)
	_fallen_castle(at)
	_dress_lair()
	error = ""
	return _check_access(false)

## Evil Dale: the dale's course. Each cell is open within a wandering width
## of the route or the pass, wider at its bends, glades and rivals; the ruins
## at the end are a broad clearing. Every terrain corner takes the ground of
## its stretch of the route; the ruins mix all four.
func _build_dale() -> void:
	var w := _map.width
	var h := _map.height
	var lines: Array = [[ELRestoredMissions.DALE_ROUTE, ELRestoredMissions.DALE_ZONES]]
	var pass_zones: Array = []
	for index in ELRestoredMissions.DALE_PASS.size() - 1: pass_zones.append(ELRestoredMissions.DALE_PASS_ZONE)
	lines.append([ELRestoredMissions.DALE_PASS, pass_zones])
	var glades: Array = [[ELRestoredMissions.DALE_ROUTE[0], 10.0], [ELRestoredMissions.DALE_HOMELAND, 10.0]]
	for point: Vector2i in ELRestoredMissions.DALE_ROUTE: glades.append([point, 5.0])
	for point: Vector2i in ELRestoredMissions.RIVALS.values(): glades.append([point, 5.0])
	var ruins := Vector2(ELRestoredMissions.RUINS_HEART)
	var plateau := ELRestoredMissions.EXIT_REVEAL.grow(-3)
	_dale.resize(w * h)
	_dale.fill(0)
	_dale_margin.resize(w * h)
	_dale_margin.fill(0)
	_dale_colors.resize((w + 1) * (h + 1))
	for y in h + 1:
		for x in w + 1:
			var at := Vector2(x, y)
			var best := INF
			var zone := "Green"
			# The ground follows the nearest stretch from a wandering point, so
			# the elements meet along winding borders rather than straight ones.
			var probe := at + Vector2(_noise(x, y, 24.0, 6431) - 0.5, _noise(x, y, 24.0, 6437) - 0.5) * 30.0
			var nearest := INF
			for line: Array in lines:
				var points: Array = line[0]
				for index in points.size() - 1:
					var near := Geometry2D.get_closest_point_to_segment(at, Vector2(points[index]), Vector2(points[index + 1]))
					best = minf(best, at.distance_to(near))
					var drift := probe.distance_to(Geometry2D.get_closest_point_to_segment(probe, Vector2(points[index]), Vector2(points[index + 1])))
					if drift < nearest:
						nearest = drift
						zone = line[1][index]
			var open := best < 3.2 + 2.6 * _noise(x, y, 13.0, 6401)
			for glade: Array in glades:
				if at.distance_to(Vector2(glade[0])) < float(glade[1]) + 2.0 * (_noise(x, y, 7.0, 6403) - 0.5): open = true
			if plateau.has_point(Vector2i(x, y)) and at.distance_to(ruins) < 10.0 + 4.0 * (_noise(x, y, 9.0, 6409) - 0.5):
				open = true
				# Four quarters around the heart, one for each element.
				var bend := (_noise(x, y, 8.0, 6421) - 0.5) * 2.2 + (_noise(x, y, 3.0, 6427) - 0.5) * 1.0
				zone = COLORS[posmod(floori(((at - ruins).angle() + bend) / (TAU / 4.0)), 4)]
			_dale_colors[y * (w + 1) + x] = zone
			if x < 3 or y < 3 or x >= w - 3 or y >= h - 3: continue
			if open: _dale[y * w + x] = 1
	for y in h:
		for x in w:
			if _dale[y * w + x] == 0: continue
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var cell := Vector2i(x + dx, y + dy)
					if _inside(cell): _dale_margin[cell.y * w + cell.x] = 1

## Evil Dale: the Chosen One alone. The generated castles and the second
## homeland's lord go, the first hero becomes the Chosen One, and the five
## rivals take their places, each where it leaves the way on open.
func _finish_dale() -> bool:
	var start: Dictionary = _starts[0]
	var other: Dictionary = _starts[1]
	var gone := [int(start.castle_id), int(other.castle_id), int(other.hero_id)]
	# Without a castle the Chosen One casts no global spell: no scrolls of them.
	for item: Dictionary in _map.objects:
		if item.group == "global_spells": gone.append(int(item.permanent_id) - 1)
	_important = _important.filter(func(id: int) -> bool: return not id in gone)
	_forget_gated(gone)
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not (int(item.permanent_id) - 1) in gone)
	for item: Dictionary in _map.objects:
		if int(item.permanent_id) - 1 != int(start.hero_id): continue
		item.name = ELRestoredMissions.CHOSEN
		for child: Dictionary in item.node.children:
			if child.tag == "template": child.text = ELRestoredMissions.CHOSEN
	_map.players.resize(1)
	for child: Dictionary in _map.players[0].children:
		if child.tag == "diplomacy": child.children = child.children.filter(func(opponent: Dictionary) -> bool: return opponent.attrs.id == "1")
		# No castle: no summoning or castle rituals.
		if child.tag == "global_spells": child.children = []
	start.castle_id = start.hero_id
	_starts.resize(1)
	_clear_patrol()
	_settle_dale_creatures(Vector2i(start.x, start.y))
	_dress_ruins()
	_dress_beat()
	if not _dale_outpost(): return false
	var templates := _profile.table("HeroTemplates")
	var art := ELAdventureArt.new(_map)
	for name: String in ELRestoredMissions.RIVALS:
		var row: Dictionary = templates.get(name, {})
		if row.is_empty():
			error = "The installed game has no %s hero for Evil Dale." % name
			return false
		var taken := {}
		for item: Dictionary in _map.objects:
			var size := Vector2i.ONE if item.group in ["heroes", "np_heroes"] else Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
			for y in size.y:
				for x in size.x: taken[Vector2i(item.x + x, item.y + y)] = true
		var desired: Vector2i = ELRestoredMissions.RIVALS[name]
		var placed := false
		for radius in 8:
			for y in range(desired.y - radius, desired.y + radius + 1):
				for x in range(desired.x - radius, desired.x + radius + 1):
					var at := Vector2i(x, y)
					if placed or maxi(absi(x - desired.x), absi(y - desired.y)) != radius: continue
					if not _inside(at) or _dale[y * _map.width + x] == 0 or taken.has(at) or not _walkable(at): continue
					var count := _map.objects.size()
					_place("np_heroes", name, at, row, 0, str(row.get("Color", "")))
					if _check_access(false): placed = true
					else: _map.objects.resize(count)
			if placed: break
		if not placed:
			error = "Could not place %s in the dale." % name
			return false
	error = ""
	var exit := ELRestoredMissions.EXIT
	if _dale[exit.y * _map.width + exit.x] == 0 or not _walkable(exit):
		error = "The exit of the dale is closed."
		return false
	return _check_access(false)

## Gated prizes whose prize or guard the dale removed are no longer checked.
func _forget_gated(gone: Array) -> void:
	for id: int in _gated_prizes.keys():
		if id in gone or int(_gated_prizes[id]) in gone: _gated_prizes.erase(id)

## Evil Dale: Glazzz walks his loop on the program's points, so no scenery
## stands within two tiles of it.
func _clear_patrol() -> void:
	var road := {}
	var loop := ELRestoredMissions.PATROL
	for index in loop.size():
		var from := Vector2(loop[index])
		var to := Vector2(loop[(index + 1) % loop.size()])
		var count := maxi(1, ceili(from.distance_to(to)))
		for step in count + 1:
			var at := Vector2i(from.lerp(to, float(step) / count).round())
			for dy in range(-2, 3):
				for dx in range(-2, 3): road[at + Vector2i(dx, dy)] = true
	var art := ELAdventureArt.new(_map)
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool:
		if item.group != "terrain_objects": return true
		var size := Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
		for y in size.y:
			for x in size.x:
				if road.has(Vector2i(item.x + x, item.y + y)): return false
		return true)

## Evil Dale: the Synthets' outpost where the sand begins, its shops each
## where they leave the way open.
func _dale_outpost() -> bool:
	var shops: Dictionary = _catalog.shops.get(ELRestoredMissions.OUTPOST_COLOR, {})
	var entries := [["factories", "IngredientShop", Vector2i(0, 0)], ["laboratories", "SpellShop", Vector2i(-6, 2)], ["laboratories", "CreatureShop", Vector2i(6, 2)]]
	for entry: Array in entries:
		var row: Dictionary = shops.get(entry[1], {})
		if row.is_empty():
			error = "The installed game has no %s for the dale's outpost." % entry[1]
			return false
		var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
		var placed := false
		var tried := {}
		for attempt in 12:
			var at := _find_spot(ELRestoredMissions.OUTPOST + Vector2i(entry[2]), size, 14, -1, false, false)
			if at == NO_SPOT or tried.has(at): break
			tried[at] = true
			var count := _map.objects.size()
			var children: Array = [_node("level", {}, "0")]
			if entry[0] == "laboratories": children.append_array(_shop_stock(row.Type))
			var item := _place(entry[0], str(row.Name), at, row, 0, ELRestoredMissions.OUTPOST_COLOR, children)
			if _check_access(false):
				_important.append(int(item.permanent_id) - 1)
				placed = true
				break
			_map.objects.resize(count)
		if not placed:
			error = "Could not place the dale's outpost."
			return false
	error = ""
	return true

## Evil Dale: one hero walks the whole dale, so its creatures follow his
## progress rather than the distance from a castle. Fewer of them stand in
## the open (prize guards stay), and each takes the level of its place along
## the way, from the first level at the glade to the last near the exit.
func _settle_dale_creatures(start: Vector2i) -> void:
	var objects := {}
	for item: Dictionary in _map.objects:
		if item.group in ["heroes", "np_heroes"]: continue
		var copy := item.duplicate()
		copy.uid = int(item.permanent_id) - 1
		copy.alive = true
		copy.visible = true
		copy.placed = true
		copy.type = "object"
		objects[copy.uid] = copy
	var grid := ELAdventureGrid.new()
	if not grid.build(_map, objects): return
	var steps := PackedInt32Array()
	steps.resize(_map.width * _map.height)
	steps.fill(-1)
	steps[start.y * _map.width + start.x] = 0
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var next := at + Vector2i(dx, dy)
				if not grid.contains(next): continue
				var offset := next.y * _map.width + next.x
				if steps[offset] >= 0 or grid.land.is_point_solid(next) or _corner_gap(grid, at, next): continue
				steps[offset] = steps[at.y * _map.width + at.x] + 1
				queue.append(next)
	var exit := ELRestoredMissions.EXIT
	var total := maxi(1, steps[exit.y * _map.width + exit.x])
	var guards := {}
	for id: Variant in _reward_guards.values(): guards[int(id)] = true
	var kept: Array[Vector2i] = []
	var removed := {}
	for item: Dictionary in _map.objects:
		if item.group != "np_heroes" or ELXml.child(item.node, "monster").is_empty(): continue
		var at := Vector2i(item.x, item.y)
		var uid := int(item.permanent_id) - 1
		if ELRestoredMissions.EXIT_REVEAL.has_point(at):
			removed[uid] = true
			continue
		if not guards.has(uid) and kept.any(func(other: Vector2i) -> bool: return other.distance_squared_to(at) < ELRestoredMissions.DALE_CREATURE_GAP * ELRestoredMissions.DALE_CREATURE_GAP):
			removed[uid] = true
			continue
		kept.append(at)
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not removed.has(int(item.permanent_id) - 1))
	_important = _important.filter(func(id: int) -> bool: return not removed.has(id))
	_forget_gated(removed.keys())
	if _revision < 2:
		# The first revision: each creature named in the map's order.
		for item: Dictionary in _map.objects:
			if item.group != "np_heroes" or ELXml.child(item.node, "monster").is_empty(): continue
			var walked := steps[int(item.y) * _map.width + int(item.x)]
			var progress := clampf(float(walked) / total, 0.0, 1.0) if walked >= 0 else 1.0
			var name := _native_guard(Vector2i(item.x, item.y), [], 1 + roundi(progress * float(ELRestoredMissions.DALE_LAST_LEVEL - 1)))
			if name.is_empty(): continue
			item.name = name
			for child: Dictionary in item.node.children:
				if child.tag == "template": child.text = name
		return
	# The creatures are named in the order the hero meets them, so the walk
	# reads as a journey: none repeats the last few met, and the ground's
	# rarer kinds come before a second meeting with a common one.
	var pace := _dale_pace(steps, total)
	var met: Array = []
	for item: Dictionary in _map.objects:
		if item.group != "np_heroes" or ELXml.child(item.node, "monster").is_empty(): continue
		var walked := steps[int(item.y) * _map.width + int(item.x)]
		met.append([walked if walked >= 0 else total, item])
	met.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and int(a[1].permanent_id) < int(b[1].permanent_id)))
	var recent: Array[String] = []
	var used := {}
	for entry: Array in met:
		var item: Dictionary = entry[1]
		var progress := clampf(float(entry[0]) / total, 0.0, 1.0)
		var level := 1 + roundi(progress * float(ELRestoredMissions.DALE_LAST_LEVEL - 1))
		if _revision >= 3: level = _paced_level(pace, int(entry[0]))
		var name := _dale_creature(Vector2i(item.x, item.y), level, recent, used)
		if name.is_empty(): continue
		var kind := _creature_kind(name)
		used[kind] = int(used.get(kind, 0)) + 1
		recent.append(kind)
		if recent.size() > ELRestoredMissions.DALE_FRESH: recent.pop_front()
		item.name = name
		for child: Dictionary in item.node.children:
			if child.tag == "template": child.text = name

## Evil Dale (revision 3): the pace of the walk as [steps, level] points,
## from the glade (level 1) through each pacing rival's place
## (ELRestoredMissions.DALE_PACE, at its template level) to the exit, at the
## last rival's level.
func _dale_pace(steps: PackedInt32Array, total: int) -> Array:
	var points: Array = [[0, 1]]
	var templates := _profile.table("HeroTemplates")
	var last := 1
	for name: String in ELRestoredMissions.DALE_PACE:
		var at: Vector2i = ELRestoredMissions.RIVALS[name]
		# The rival's place, or the nearest walked tile around it.
		var walked := -1
		for radius in 9:
			for y in range(at.y - radius, at.y + radius + 1):
				for x in range(at.x - radius, at.x + radius + 1):
					if walked >= 0 or not _inside(Vector2i(x, y)): continue
					walked = steps[y * _map.width + x]
			if walked >= 0: break
		if walked >= 0: points.append([walked, int(templates.get(name, {}).get("Level", 1))])
	points.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# The pace never falls back.
	for point: Array in points:
		last = maxi(last, int(point[1]))
		point[1] = last
	points.append([maxi(total, int(points[-1][0]) + 1), last])
	return points

## The level a creature `walked` steps along the dale takes on that pace.
static func _paced_level(points: Array, walked: int) -> int:
	for index in range(1, points.size()):
		var from: Array = points[index - 1]
		var to: Array = points[index]
		if walked > int(to[0]) and index < points.size() - 1: continue
		var span := maxi(1, int(to[0]) - int(from[0]))
		var t := clampf(float(walked - int(from[0])) / span, 0.0, 1.0)
		# Never above the rival ahead: the first creatures are of the first level.
		return floori(lerpf(float(from[1]), float(to[1]), t) + 0.0001)
	return int(points[-1][1])

## The hand edits' roads: an ordinary road (5), drawn as plainly as the
## generator's own; 7 is the faint track.
const EDIT_ROAD := 5

## Restored missions: the hand-made finish over the generated map
## (ELRestoredMissions.EDITS), in order. The map of a recipe is always the
## same, so each edit names its tiles. An edit that cannot be made, or that
## shuts a way, fails the map: the list is checked against the map it was
## written for.
func _hand_edits() -> bool:
	var art := ELAdventureArt.new(_map)
	var catalog := _profile.table("TerrObj")
	var covers := func(item: Dictionary, area: Rect2i) -> bool:
		var size := Vector2i.ONE if item.group in ["heroes", "np_heroes"] else Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
		return Rect2i(Vector2i(item.x, item.y), size).intersects(area)
	for edit: Dictionary in ELRestoredMissions.EDITS.get(_scenario, []):
		var label := JSON.stringify(edit)
		if edit.has("clear") or edit.has("remove"):
			# Scenery in the area goes, the generator's set pieces with it;
			# "remove" also takes the creature on its tile.
			var area: Rect2i = edit.clear if edit.has("clear") else Rect2i(edit.remove, Vector2i.ONE)
			var gone: Array = []
			for item: Dictionary in _map.objects:
				if (item.group == "terrain_objects" or (edit.has("remove") and item.group == "np_heroes")) and covers.call(item, area): gone.append(int(item.permanent_id) - 1)
			if edit.has("remove") and gone.is_empty(): return _edit_failed(label, "nothing stands there")
			_important = _important.filter(func(id: int) -> bool: return not id in gone)
			_forget_gated(gone)
			_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not (int(item.permanent_id) - 1) in gone)
		elif edit.has("props"):
			# [name, middle, rotation] each, set down as one piece of work.
			var pieces: Array = edit.props.filter(func(piece: Array) -> bool: return _model(catalog.get(str(piece[0]), {})))
			var misfits: Array[String] = []
			# With "slack", a piece that does not fit where it is meant to
			# takes the nearest middle that does, within that many tiles.
			var slack := int(edit.get("slack", 0))
			var nudges: Array[Vector2i] = []
			for dy in range(-slack, slack + 1):
				for dx in range(-slack, slack + 1): nudges.append(Vector2i(dx, dy))
			nudges.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared() or (a.length_squared() == b.length_squared() and (a.y < b.y or (a.y == b.y and a.x < b.x))))
			for piece: Array in pieces:
				var placed := false
				for nudge: Vector2i in nudges:
					var middle := Vector2i(piece[1]) + nudge
					if edit.has("ground") and (not _inside(middle) or ELAdventureArt.terrain_color(_map.tile(middle.x, middle.y)) != str(edit.ground)): continue
					if _set_pieces([[piece[0], Vector2i(piece[1]) + nudge, piece[2]]], int(edit.get("margin", 0))) > 0:
						placed = true
						break
				if not placed: misfits.append("%s at %s: %s" % [piece[0], piece[1], _piece_problem(piece, int(edit.get("margin", 0)))])
			if not misfits.is_empty(): return _edit_failed(label, "; ".join(misfits))
		elif edit.has("creature"):
			var at: Vector2i = edit.at
			var name := str(edit.creature)
			if not _catalog.monsters.any(func(row: Dictionary) -> bool: return row.name == name): return _edit_failed(label, "no such creature")
			var found := {}
			for item: Dictionary in _map.objects:
				if item.group == "np_heroes" and not ELXml.child(item.node, "monster").is_empty() and Vector2i(item.x, item.y) == at: found = item
			if found.is_empty():
				if not _walkable(at) or _taken_cells().has(at): return _edit_failed(label, "the tile is not free")
				_place_guard(at, name, 0, false)
			else:
				found.name = name
				for child: Dictionary in found.node.children:
					if child.tag == "template": child.text = name
		elif edit.has("swap"):
			# Scenery of other grounds in the area (standing on `ground`, when
			# given) becomes `to`'s: each piece takes one of the same
			# footprint, so no wall opens.
			var area: Rect2i = edit.swap
			var keep: String = str(edit.get("keep", ""))
			var options: Array = edit.to.filter(func(name: String) -> bool: return _model(catalog.get(name, {})))
			for item: Dictionary in _map.objects:
				if item.group != "terrain_objects" or str(item.name).begins_with(keep) or not covers.call(item, area): continue
				if edit.has("ground") and ELAdventureArt.terrain_color(_map.tile(int(item.x), int(item.y))) != str(edit.ground): continue
				var size := Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
				var fitting: Array = options.filter(func(name: String) -> bool: return Vector2i(ELAdventureGrid.footprint(catalog[name], int(item.rotation)).size) == size)
				if fitting.is_empty(): continue
				var name: String = fitting[int(_hash(int(item.x), int(item.y), 9173) * fitting.size()) % fitting.size()]
				item.name = name
				for child: Dictionary in item.node.children:
					if child.tag == "template": child.text = name
		elif edit.has("move"):
			var found := {}
			for item: Dictionary in _map.objects:
				if item.group == "np_heroes" and Vector2i(item.x, item.y) == Vector2i(edit.move): found = item
			var to: Vector2i = edit.to
			if found.is_empty(): return _edit_failed(label, "no creature stands there")
			if not _walkable(to) or _taken_cells().has(to): return _edit_failed(label, "the tile is not free")
			found.x = to.x
			found.y = to.y
		elif edit.has("trail"):
			# A road along the walk from one tile to the other, as a hero
			# would go round what stands between them.
			var path := _edit_walk(Vector2i(edit.trail[0]), Vector2i(edit.trail[1]))
			if path.is_empty(): return _edit_failed(label, "no way leads there")
			for cell: Vector2i in path:
				if _map.roads[cell.y * _map.width + cell.x] == 0: _map.roads[cell.y * _map.width + cell.x] = EDIT_ROAD
		elif edit.has("road"):
			var points: Array = edit.road
			for index in points.size() - 1:
				var a := Vector2(points[index])
				var b := Vector2(points[index + 1])
				var steps := maxi(1, ceili(a.distance_to(b) * 2.0))
				for step in steps + 1:
					var cell := Vector2i(a.lerp(b, float(step) / steps).round())
					if _inside(cell) and _walkable(cell) and _map.roads[cell.y * _map.width + cell.x] == 0: _map.roads[cell.y * _map.width + cell.x] = EDIT_ROAD
		else: return _edit_failed(label, "unknown edit")
		if not _check_access(false): return _edit_failed(label, "it shuts a way: " + error)
	# Roads are painted into the ground, as the generator's own are.
	if config.roads and ELRestoredMissions.EDITS.get(_scenario, []).any(func(edit: Dictionary) -> bool: return edit.has("road") or edit.has("trail")): _paint_road_ground()
	error = ""
	return true

## The tiles of a walk between two tiles over the map as it stands, or [].
func _edit_walk(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var objects := {}
	for item: Dictionary in _map.objects:
		if item.group in ["heroes", "np_heroes"]: continue
		var copy := item.duplicate()
		copy.uid = int(item.permanent_id) - 1
		copy.alive = true
		copy.visible = true
		copy.placed = true
		copy.type = "object"
		objects[copy.uid] = copy
	var grid := ELAdventureGrid.new()
	if not grid.build(_map, objects): return []
	var walk: Array[Vector2i] = []
	walk.assign(grid.path(from, to))
	return walk

## Why a set piece does not fit (_set_pieces' rules), for the hand edits.
func _piece_problem(piece: Array, margin: int) -> String:
	var row: Dictionary = _profile.table("TerrObj").get(str(piece[0]), {})
	var size := Vector2i(ELAdventureGrid.footprint(row, int(piece[2])).size)
	var at := Vector2i(piece[1]) - size / 2
	var taken := _taken_cells()
	var problems: Array[String] = []
	for y in range(at.y - margin, at.y + size.y + margin):
		for x in range(at.x - margin, at.x + size.x + margin):
			var cell := Vector2i(x, y)
			if not _inside(cell) or not _walkable(cell): problems.append("%s unwalkable" % cell)
			elif _map.roads[y * _map.width + x] != 0: problems.append("%s road" % cell)
			elif taken.has(cell):
				for item: Dictionary in _map.objects:
					if int(item.permanent_id) == int(taken[cell]): problems.append("%s %s" % [cell, item.name])
	return ", ".join(problems.slice(0, 4)) if not problems.is_empty() else "it would shut a way"

func _edit_failed(label: String, reason: String) -> bool:
	error = "The hand edit %s failed: %s." % [label, reason]
	return false

## A creature's kind: its variants (the "D" rows) look and fight alike.
static func _creature_kind(name: String) -> String:
	return name.trim_suffix(" D")

## Evil Dale: the creature of the ground at `pos` for a stretch of this
## level. Kinds among `recent` are left out while others remain; then the
## least met kind, then the nearest level, then the map's stable draw.
func _dale_creature(pos: Vector2i, level: int, recent: Array[String], used: Dictionary) -> String:
	var color := ELAdventureArt.terrain_color(_map.tile(pos.x, pos.y))
	var goal := str(ELRestoredMissions.GOAL_MONSTERS.get(_scenario, ""))
	var pool: Array = []
	for spread in [1, 2, 3]:
		pool = _catalog.monsters.filter(func(row: Dictionary) -> bool:
			return row.name != goal and absi(int(row.level) - level) <= spread and ELFirstMonsters.definition(_profile, row.name, 0).get("Color") == color)
		var fresh := pool.filter(func(row: Dictionary) -> bool: return not recent.has(_creature_kind(str(row.name))))
		if not fresh.is_empty():
			pool = fresh
			break
	if pool.is_empty(): return ""
	var best := []
	var score := Vector2i(1 << 30, 1 << 30)
	for row: Dictionary in pool:
		var mine := Vector2i(int(used.get(_creature_kind(str(row.name)), 0)), absi(int(row.level) - level))
		if mine.x < score.x or (mine.x == score.x and mine.y < score.y):
			score = mine
			best = [row]
		elif mine == score: best.append(row)
	return str(best[_next(best.size())].name)

## Evil Dale: the ruins at the dale's end, where the four elements meet. A
## monument stands at the heart, towers and broken walls around it; each
## piece only where it shuts no way. Without the props nothing is placed.
func _dress_ruins() -> void:
	var heart := ELRestoredMissions.RUINS_HEART
	var exit := ELRestoredMissions.EXIT
	var allowed := func(cell: Vector2i) -> bool: return _dale[cell.y * _map.width + cell.x] != 0 and maxi(absi(cell.x - exit.x), absi(cell.y - exit.y)) >= 3
	_set_pieces(ELRestoredMissions.RUINS.map(func(piece: Array) -> Array: return [piece[0], heart + Vector2i(piece[1]), piece[2]]), 1, allowed)

## Restored missions: every tile an object stands on, and the object's id.
func _taken_cells() -> Dictionary:
	var taken := {}
	var art := ELAdventureArt.new(_map)
	for item: Dictionary in _map.objects:
		var size := Vector2i.ONE if item.group in ["heroes", "np_heroes"] else Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
		for y in size.y:
			for x in size.x: taken[Vector2i(item.x + x, item.y + y)] = int(item.permanent_id)
	return taken

## Restored missions: authored props, each [name, middle, rotation], centred
## on their middles. Each stands on open ground off the roads, `margin` tiles
## clear of other objects, where `allowed` accepts every tile; loose scenery
## gives way to it, sites, creatures and other pieces do not. The pieces go
## down together when together they shut no way, otherwise one by one, each
## only where it shuts none. Returns how many stand.
func _set_pieces(pieces: Array, margin := 1, allowed := Callable()) -> int:
	var catalog := _profile.table("TerrObj")
	var taken := _taken_cells()
	var scenery := {}
	for item: Dictionary in _map.objects:
		if item.group == "terrain_objects" and not _authored.has(int(item.permanent_id)): scenery[int(item.permanent_id)] = true
	var plan: Array = []
	var claimed := {}
	var displaced := {}
	for piece: Array in pieces:
		var row: Dictionary = catalog.get(str(piece[0]), {})
		if row.is_empty() or not _model(row): continue
		var size := Vector2i(ELAdventureGrid.footprint(row, int(piece[2])).size)
		var at := Vector2i(piece[1]) - size / 2
		var moves := {}
		var fits := true
		for y in range(at.y - margin, at.y + size.y + margin):
			for x in range(at.x - margin, at.x + size.x + margin):
				var cell := Vector2i(x, y)
				if not fits: break
				if not _inside(cell) or not _walkable(cell) or _map.roads[y * _map.width + x] != 0 or claimed.has(cell): fits = false
				elif allowed.is_valid() and not allowed.call(cell): fits = false
				elif taken.has(cell):
					if scenery.has(int(taken[cell])): moves[int(taken[cell])] = true
					else: fits = false
		if not fits: continue
		for y in range(at.y - margin, at.y + size.y + margin):
			for x in range(at.x - margin, at.x + size.x + margin): claimed[Vector2i(x, y)] = true
		displaced.merge(moves)
		plan.append([str(piece[0]), at, row, int(piece[2]), moves])
	if plan.is_empty(): return 0
	var before := _map.objects.duplicate()
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not displaced.has(int(item.permanent_id)))
	var placed: Array = []
	for entry: Array in plan: placed.append(_place("terrain_objects", entry[0], entry[1], entry[2], 0, "", [], {}, entry[3]))
	if _check_access(false):
		for item: Dictionary in placed: _authored[int(item.permanent_id)] = true
		error = ""
		return placed.size()
	# Together they shut a way: one by one.
	_map.objects = before
	var count := 0
	for entry: Array in plan:
		var keep := _map.objects.duplicate()
		var moves: Dictionary = entry[4]
		_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not moves.has(int(item.permanent_id)))
		var item := _place("terrain_objects", entry[0], entry[1], entry[2], 0, "", [], {}, entry[3])
		if _check_access(false):
			_authored[int(item.permanent_id)] = true
			count += 1
		else: _map.objects = keep
	error = ""
	return count

## Evil Dale: Glazzz's beat is an old track through his woods, on over the
## pass to the way out, and groves line it.
func _dress_beat() -> void:
	var loop := ELRestoredMissions.PATROL
	var lines: Array = []
	for index in loop.size(): lines.append([Vector2(loop[index]), Vector2(loop[(index + 1) % loop.size()])])
	var way := ELRestoredMissions.DALE_PASS
	for index in way.size() - 1: lines.append([Vector2(way[index]), Vector2(way[index + 1])])
	for line: Array in lines:
		var count := maxi(1, ceili(Vector2(line[0]).distance_to(line[1])))
		for step in count + 1:
			var at := Vector2i(Vector2(line[0]).lerp(line[1], float(step) / count).round())
			if _inside(at) and _walkable(at) and _map.roads[at.y * _map.width + at.x] == 0: _map.roads[at.y * _map.width + at.x] = 7
	var reach := func(cell: Vector2i) -> float:
		var best := INF
		for line: Array in lines: best = minf(best, Vector2(cell).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(cell), line[0], line[1])))
		return best
	var candidates: Array[Vector2i] = []
	for y in range(100, 152):
		for x in range(20, 72):
			var cell := Vector2i(x, y)
			if not _inside(cell) or _dale[y * _map.width + x] == 0 or ELRestoredMissions.EXIT_REVEAL.has_point(cell): continue
			var d: float = reach.call(cell)
			if d >= 3.0 and d <= 10.0 and _hash(x, y, 7331) < 0.55: candidates.append(cell)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _hash(a.x, a.y, 7333) < _hash(b.x, b.y, 7333))
	var allowed := func(cell: Vector2i) -> bool: return _dale[cell.y * _map.width + cell.x] != 0 and reach.call(cell) >= 3.0
	var chosen: Array[Vector2i] = []
	var pieces: Array = []
	var groves := ELRestoredMissions.BEAT_GROVES
	for cell: Vector2i in candidates:
		if chosen.size() >= 90: break
		if chosen.any(func(other: Vector2i) -> bool: return other.distance_squared_to(cell) < 5): continue
		chosen.append(cell)
		pieces.append([groves[int(_hash(cell.x, cell.y, 7339) * groves.size()) % groves.size()], cell, 0])
	_set_pieces(pieces, 0, allowed)

## Savage Desert: the Synthets' castle, fallen: broken walls round its yard
## (where the remnant stands), the siege's craters, and more of them over
## the battlefield round it.
func _fallen_castle(middle: Vector2i) -> void:
	var clear := func(cell: Vector2i) -> bool: return Vector2(cell).distance_to(Vector2(middle)) >= 2.5
	_set_pieces(ELRestoredMissions.FALLEN_CASTLE.map(func(piece: Array) -> Array: return [piece[0], middle + Vector2i(piece[1]), piece[2]]), 1, clear)
	var craters := ELRestoredMissions.CRATERS
	var pieces: Array = []
	for attempt in 40:
		var angle := _hash(attempt, 1, 7717) * TAU
		var distance := 7.0 + _hash(attempt, 2, 7717) * float(ELRestoredMissions.BATTLEFIELD - 7)
		pieces.append([craters[int(_hash(attempt, 3, 7717) * craters.size()) % craters.size()], middle + Vector2i((Vector2.from_angle(angle) * distance).round()), 0])
	_set_pieces(pieces, 1, clear)

## Savage Desert: vents of the mountain round the Cyclops's yard.
func _dress_lair() -> void:
	if _lair == NO_SPOT: return
	var lair := _lair
	var outside := func(cell: Vector2i) -> bool: return maxi(absi(cell.x - lair.x), absi(cell.y - lair.y)) > 3
	var pieces: Array = ELRestoredMissions.LAIR_VENTS.map(func(vent: Array) -> Array: return [vent[0], lair + Vector2i(vent[1]), 0])
	# More vents on a ring round the yard, where the mountain leaves room.
	for index in 20:
		var angle := TAU * index / 20.0
		var name: String = ELRestoredMissions.LAIR_VENTS[index % ELRestoredMissions.LAIR_VENTS.size()][0]
		pieces.append([name, lair + Vector2i((Vector2.from_angle(angle) * (5.0 + 2.0 * _hash(index, 5, 7741))).round()), 0])
	_set_pieces(pieces, 1, outside)

## Snowflake Maze: keep the maze's ground free of sites, creatures and
## scenery while the world is laid out.
func _reserve_maze() -> void:
	var middle := ELRestoredMissions.maze_middle(_map.width)
	var reach := ceili(ELRestoredMissions.MAZE_SPIKE) + 2
	for y in range(middle.y - reach, middle.y + reach + 1):
		for x in range(middle.x - reach, middle.x + reach + 1):
			if _inside(Vector2i(x, y)) and Vector2(x, y).distance_to(Vector2(middle)) <= reach: _reserved[y * _map.width + x] = 1

## Snowflake Maze: the angle of arm k (ELRestoredMissions.MAZE_RINGS).
static func _maze_arm(k: int) -> float:
	return deg_to_rad(-120.0 + 60.0 * k)

## Snowflake Maze: the angle of a ring's opening, [sector, place across it].
static func _maze_gap(gap: Array) -> float:
	return _maze_arm(int(gap[0])) + float(gap[1]) * TAU / 6.0

## Snowflake Maze: the tiles of the maze's walls.
func _maze_walls() -> Dictionary:
	var middle := Vector2(ELRestoredMissions.maze_middle(_map.width))
	var rings: Array = ELRestoredMissions.MAZE_RINGS
	var spike := ELRestoredMissions.MAZE_SPIKE
	var walls := {}
	var reach := ceili(spike) + 1
	for y in range(int(middle.y) - reach, int(middle.y) + reach + 1):
		for x in range(int(middle.x) - reach, int(middle.x) + reach + 1):
			var offset := Vector2(x, y) - middle
			var r := offset.length()
			if r > spike + 0.5 or r < 1.0: continue
			var angle := offset.angle()
			var wall := false
			for ring in rings.size():
				if absf(r - float(rings[ring])) >= 0.6: continue
				var open := false
				for gap: Array in ELRestoredMissions.MAZE_GAPS[ring]:
					if absf(angle_difference(angle, _maze_gap(gap))) * float(rings[ring]) < 1.6: open = true
				if not open: wall = true
			for k in 6:
				var direction := Vector2.from_angle(_maze_arm(k))
				var along := offset.dot(direction)
				if along >= float(rings[0]) - 0.5 and absf(offset.cross(direction)) < 0.6:
					# Outside the rings the arm is the spike; between two rings
					# it stands where that band closes it.
					var band := rings.size() - 1
					for index in rings.size() - 1:
						if along <= float(rings[index + 1]):
							band = index
							break
					if band == rings.size() - 1 or k in ELRestoredMissions.MAZE_ARMS[band]: wall = true
				# The spike's two branches.
				var fork := direction * (float(rings[-1]) + 1.6)
				for side: float in [-1.0, 1.0]:
					var end := fork + direction.rotated(side * PI / 3.0) * 2.2
					if offset.distance_to(Geometry2D.get_closest_point_to_segment(offset, fork, end)) < 0.6: wall = true
			if wall: walls[Vector2i(x, y)] = true
	# Close the diagonal chinks: two wall tiles touching only at a corner
	# would let a hero step between them.
	for cell: Vector2i in walls.keys():
		for step: Vector2i in [Vector2i(1, 1), Vector2i(1, -1)]:
			if walls.has(cell + step) and not walls.has(cell + Vector2i(step.x, 0)) and not walls.has(cell + Vector2i(0, step.y)):
				walls[cell + Vector2i(step.x, 0)] = true
	return walls

## Snowflake Maze: the maze on cleared snow, the Teacher at its heart and a
## guard in each opening of the inner ring.
func _build_maze() -> bool:
	var middle := ELRestoredMissions.maze_middle(_map.width)
	var clear := ELRestoredMissions.MAZE_SPIKE + 1.5
	var art := ELAdventureArt.new(_map)
	var gone: Array = []
	for item: Dictionary in _map.objects:
		if item.group not in ["terrain_objects", "np_heroes"]: continue
		var size := Vector2i.ONE if item.group == "np_heroes" else Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
		var inside := false
		for y in size.y:
			for x in size.x:
				if Vector2(item.x + x, item.y + y).distance_to(Vector2(middle)) <= clear: inside = true
		if inside: gone.append(int(item.permanent_id) - 1)
	_important = _important.filter(func(id: int) -> bool: return not id in gone)
	_forget_gated(gone)
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not (int(item.permanent_id) - 1) in gone)
	var snow: int = LAND_GROUND["Blue"][0]
	var reach := ceili(clear) + 1
	for y in range(middle.y - reach, middle.y + reach + 1):
		for x in range(middle.x - reach, middle.x + reach + 1):
			if not _inside(Vector2i(x, y)) or Vector2(x, y).distance_to(Vector2(middle)) > clear: continue
			_map.roads[y * _map.width + x] = 0
			for dy in 2:
				for dx in 2:
					var corner := (y + dy) * (_map.width + 1) + x + dx
					var kind := int(_map.terrain[corner])
					if kind in ELTileSet.WATER_KINDS or int(_profile.terrain_tiles.types.get(kind, {}).get("movement", -1)) < 0: _map.terrain[corner] = snow
	var taken := _taken_cells()
	var catalog := _profile.table("TerrObj")
	var ice: Array = ELRestoredMissions.MAZE_ICE.filter(func(name: String) -> bool: return _model(catalog.get(name, {})))
	if ice.is_empty():
		error = "The installed game has no ice for the Snowflake Maze."
		return false
	var walls := _maze_walls()
	var cells: Array = walls.keys()
	cells.sort()
	for cell: Vector2i in cells:
		if taken.has(cell) or not _walkable(cell): continue
		var name: String = ice[int(_hash(cell.x, cell.y, 9103) * ice.size()) % ice.size()]
		var piece := _place("terrain_objects", name, cell, catalog[name], 0, "", [], {}, 0)
		_authored[int(piece.permanent_id)] = true
	var row: Dictionary = _profile.table("AdditionalBuildings").get(ELRestoredMissions.MAZE_HEART, {})
	if not _model(row):
		error = "The installed game has no %s for the heart of the maze." % ELRestoredMissions.MAZE_HEART
		return false
	var heart := _place("additional_buildings", ELRestoredMissions.MAZE_HEART, middle, row, 0, "")
	_important.append(int(heart.permanent_id) - 1)
	if not _check_access(false):
		error = "The Snowflake Maze shuts a way: " + error
		return false
	var inner := float(ELRestoredMissions.MAZE_RINGS[0])
	for gap: Array in ELRestoredMissions.MAZE_GAPS[0]:
		var at := middle + Vector2i((Vector2.from_angle(_maze_gap(gap)) * inner).round())
		# The same creature at every door, so no lord has an easier way in.
		var name := ELRestoredMissions.MAZE_GUARD if _catalog.monsters.any(func(row: Dictionary) -> bool: return row.name == ELRestoredMissions.MAZE_GUARD) else _native_guard(at, [], ELRestoredMissions.MAZE_GUARD_LEVEL)
		if name.is_empty() or not _walkable(at): continue
		var count := _map.objects.size()
		var id := _place_guard(at, name, 0, false)
		if not _check_access(false):
			_map.objects.resize(count)
			_important.erase(id)
	error = ""
	return _check_access(false)

func _fail(message: String) -> ELAdventureMap:
	error = message
	return null

func _next(limit: int) -> int:
	# Park-Miller, using a 64-bit product: stable across platform and Godot
	# releases, independent of the gameplay and global random streams.
	_rng = (_rng * 48271) % 2147483647
	return _rng % maxi(1, limit)

func _shuffle(values: Array) -> void:
	for i in range(values.size() - 1, 0, -1):
		var other := _next(i + 1)
		var kept: Variant = values[i]
		values[i] = values[other]
		values[other] = kept

static func _keys(table: Dictionary) -> Array:
	var result := table.keys()
	result.sort()
	return result

static func _model(row: Dictionary, actor := false) -> bool:
	return not str(row.get("AdvMod", row.get("Model", "")) if actor else row.get("Model", "")).is_empty()

func _read_catalog() -> bool:
	if _profile.terrain_tiles == null:
		var tiles := ELTileSet.new()
		if not tiles.load_file(_profile.file("Resources/tileset.tsr")):
			error = "Cannot generate terrain: " + tiles.error
			return false
		_profile.terrain_tiles = tiles
	_land.clear()
	_walk_tiles.resize(256)
	_walk_tiles.fill(0)
	_palette.clear()
	_water = -1
	for kind: int in _keys(_profile.terrain_tiles.types):
		var row: Dictionary = _profile.terrain_tiles.types[kind]
		var passable := int(row.get("movement", -1)) >= 0
		if passable and kind >= 0 and kind < _walk_tiles.size() and (kind != 16 or not config.naval): _walk_tiles[kind] = 1
		if passable and kind < 32: _land.append(kind)
		elif kind == 16: _water = kind
	if _land.is_empty():
		error = "The installed tileset has no walkable terrain."
		return false
	_base = _land[0]
	for color: String in COLORS:
		var choices: Array[int] = []
		for kind: int in _land:
			if ELAdventureArt.terrain_color(kind) == color: choices.append(kind)
		if choices.is_empty(): choices.append(_base)
		choices.sort_custom(func(a: int, b: int):
			var am := int(_profile.terrain_tiles.types[a].movement)
			var bm := int(_profile.terrain_tiles.types[b].movement)
			return a < b if am == bm else am < bm)
		_palette[color] = choices
	_catalog = {"heroes": {}, "castles": {}, "mines": {}, "shops": {}, "monsters": [], "scenery": [], "cuts": {}, "artifacts": [], "spells": {}}
	var heroes := _profile.table("HeroTemplates")
	var spells := _profile.table("CombatSpells")
	for color: String in COLORS:
		var found: Array[String] = []
		for key: String in _keys(heroes):
			var row: Dictionary = heroes[key]
			if row.get("Color", "") != color or str(row.get("Quest", "")) == "Yes" or int(row.get("Level", 1)) != 1 or int(row.get("Sight", 0)) < 1 or not _model(row, true): continue
			var cards := ELCatalog.deck(_profile, str(row.get("StartDeck", "")))
			if cards.size() < 8 or cards.size() > 15: continue
			var valid := true
			var creatures := 0
			for card: String in cards:
				if not ELSpellInventory.is_spell(_profile, card): valid = false
				if spells.get(card, {}).get("Class") == "Creature": creatures += 1
			if valid and creatures > 0: found.append(key)
		if found.is_empty():
			error = "No playable level-one %s hero template with a valid starting spellbook was found." % color
			return false
		_catalog.heroes[color] = found
		var castle := _building_row("MainTower", color)
		if castle.is_empty():
			error = "Missing %s castle definition in the installed game." % color
			return false
		_catalog.castles[color] = castle
		if not _model(_profile.table("ManaNodes").get("ManaNode." + color, {})):
			error = "Missing %s mana-node definition in the installed game." % color
			return false
		_catalog.spells[color] = {"Creature": [[], [], []], "Spell": [[], [], []]}
	for key: String in _keys(spells):
		var row: Dictionary = spells[key]
		var color := str(row.get("Color", ""))
		if color not in COLORS or not ELSpellInventory.is_spell(_profile, key) or row.get("IsArtifact", "False") in ["True", "Yes", true]: continue
		var tier := ["Cantrip", "Common", "Rare", "Unique"].find(str(row.get("Rarity", "")))
		if tier < 0: continue
		# Version 13 shops sell no cantrips: those are the basic cards every
		# lord already draws from.
		if config.version >= STOCK_LAYOUT_VERSION and tier == 0: continue
		if config.version >= STOCK_CONTENT_VERSION and str(row.get("Use", "+")) != "+": continue
		tier = maxi(0, tier - 1)
		var family := "Creature" if row.get("Class") == "Creature" else "Spell"
		if row.get("Class") not in ["Creature", "Sorcery", "Enchantment"]: continue
		_catalog.spells[color][family][tier].append(key)
	for key: String in _keys(_profile.table("ResourceMine")):
		var row: Dictionary = _profile.table("ResourceMine")[key]
		if int(row.get("Level", -1)) != 0 or not _model(row): continue
		var production := ELResourceSites._vector("el1", row.get("Production", []))
		for kind: String in ELResources.ORIGINAL:
			if int(production[kind]) > 0 and not _catalog.mines.has(kind): _catalog.mines[kind] = row
	for kind: String in ELResources.ORIGINAL:
		if not _catalog.mines.has(kind):
			error = "No productive %s mine definition was found in the installed game." % kind
			return false
	for color: String in COLORS:
		_catalog.shops[color] = {}
		for type: String in ["IngredientShop", "CreatureShop", "SpellShop"]:
			var best: Dictionary = {}
			var best_score := -1
			for key: String in _keys(_profile.table("NewBuildings")):
				var row: Dictionary = _profile.table("NewBuildings")[key]
				if row.get("Type") != type or int(row.get("Level", -1)) != 0 or not _model(row): continue
				var score := 2 if row.get("MagicColor", row.get("Color", "")) == color else 0
				if row.get("Rarity") == "Common": score += 4
				if score > best_score:
					best = row
					best_score = score
			if best.is_empty():
				error = "Missing %s definition in the installed game." % type
				return false
			_catalog.shops[color][type] = best
	if _valued():
		# Rare and Unique shops and portals belong to no race. An
		# installation without them simply gets none.
		_catalog.rare_shops = {}
		# Median peak levels on land approaches in the standalone
		# missions are four for Rare sites and eight for Unique sites.
		_catalog.shop_levels = {}
		for rarity: String in RARE_SHELVES:
			_catalog.rare_shops[rarity] = {}
			for key: String in _keys(_profile.table("NewBuildings")):
				var row: Dictionary = _profile.table("NewBuildings")[key]
				if row.get("Rarity") != rarity or int(row.get("Level", -1)) != 0 or not _model(row): continue
				_catalog.rare_shops[rarity][row.get("Type", "")] = row
				_catalog.shop_levels[str(row.Name)] = 8 if rarity == "Unique" else 4
	var monsters := _profile.table("Monsters")
	var names := {}
	for key: String in _keys(monsters):
		var row: Dictionary = monsters[key]
		var name := str(row.get("Name", ""))
		if name.is_empty() or not _model(row, true): continue
		if not names.has(name): names[name] = {}
		names[name][int(row.get("DifficultyLevel", -1))] = row
	for name: String in _keys(names):
		if config.version >= STOCK_CONTENT_VERSION and name.ends_with(" D") and names.has(name.trim_suffix(" D")): continue
		var valid := true
		for difficulty in 5:
			var row: Dictionary = names[name].get(difficulty, {})
			if row.is_empty() or int(row.get("Level", 0)) < 1 or int(row.get("Health", 0)) < 1:
				valid = false
				continue
			var book := ELFirstMonsters.book(row)
			if book.cards.is_empty(): valid = false
			for card: String in book.cards:
				if not ELSpellInventory.is_spell(_profile, card): valid = false
		if valid: _catalog.monsters.append({"name": name, "level": int(names[name][0].Level)})
	_catalog.monsters.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.name) < str(b.name) if a.level == b.level else int(a.level) < int(b.level))
	if config.guards != "none" and _catalog.monsters.is_empty():
		error = "No playable neutral-creature definitions covering all five difficulties were found."
		return false
	for key: String in _keys(_profile.table("ResourceCut")):
		var row: Dictionary = _profile.table("ResourceCut")[key]
		if _model(row): _catalog.cuts[key] = row
	for key: String in _keys(_profile.table("TerrObj")):
		var row: Dictionary = _profile.table("TerrObj")[key]
		var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
		if _model(row) and size.x <= 4 and size.y <= 4 and not row.get("Bridge", 0): _catalog.scenery.append({"name": key, "row": row})
	for key: String in _keys(_profile.table("Artefacts")):
		if config.version >= STOCK_CONTENT_VERSION and key in UNPLACED_ARTIFACTS: continue
		if _model(_profile.table("Artefacts")[key]): _catalog.artifacts.append(key)
	var globals := _profile.table("GlobalSpells")
	for color: String in COLORS:
		for suffix: String in ["WR", "CH", "HR"]:
			var code: String = str(SUMMONS[color]).left(2) + suffix
			if not globals.has(code) or globals[code].get("Color") not in [color, "Colorless"]:
				error = "Missing %s hero-summoning spell %s in the installed game." % [color, code]
				return false
	if not _model(_profile.table("GlobalSpellCut").get("FullSpell", {})):
		error = "Missing global-spell scroll definition in the installed game."
		return false
	return true

func _catalog_hash() -> String:
	var data := {"terrain": _profile.terrain_tiles.types}
	for name: String in ["HeroTemplates", "CombatDecks", "CombatSpells", "Buildings", "ManaNodes", "ResourceMine", "NewBuildings", "ResourceCut", "Monsters", "TerrObj", "Artefacts", "GlobalSpells", "GlobalSpellCut"]:
		data[name] = _profile.table(name)
	if config.version >= LANDSCAPE_VERSION: data["AdditionalBuildings"] = _profile.table("AdditionalBuildings")
	return JSON.stringify(data, "", true).sha256_text()

func _building_row(name: String, color: String) -> Dictionary:
	var rows := _profile.table("Buildings")
	for key: String in _keys(rows):
		var row: Dictionary = rows[key]
		if (row.get("Type") == name or str(row.get("Name", key)) == name) and row.get("MagicColor", color) == color and int(row.get("Level", 0)) == 0 and _model(row): return row
	return {}

func _start_points() -> void:
	_colors.append(config.faction)
	var rest: Array = COLORS.duplicate()
	rest.erase(config.faction)
	_shuffle(rest)
	for index in range(1, int(config.players)): _colors.append(rest[index - 1])
	var positions: Array[Vector2] = [Vector2(0.22, 0.5), Vector2(0.78, 0.5)]
	if int(config.players) == 3: positions = [Vector2(0.5, 0.20), Vector2(0.22, 0.73), Vector2(0.78, 0.73)]
	elif int(config.players) == 4: positions = [Vector2(0.225, 0.225), Vector2(0.775, 0.225), Vector2(0.775, 0.775), Vector2(0.225, 0.775)]
	var quarter := _next(4)
	var turn := float(_next(701) - 350) / 10000.0
	if _scenario == ELRestoredMissions.EVIL_DALE:
		# The Chosen One's glade at the start of the dale, and a second
		# homeland in the Kinets' snow whose castle goes at the end.
		_colors[1] = "Blue"
		positions = [Vector2(ELRestoredMissions.DALE_ROUTE[0]) / _map.width, Vector2(ELRestoredMissions.DALE_HOMELAND) / _map.width]
		quarter = 0
		turn = 0.0
	if _scenario == ELRestoredMissions.SAVAGE_DESERT:
		# The Chaots in the south-west, the beaten Synthets' homeland in the
		# south-east (its lord is removed at the end), the Cyclops's
		# mountains in the north-east. North is the high rows
		# (the minimap draws them at the top).
		_colors[1] = "Black"
		positions = [Vector2(0.22, 0.26), ELRestoredMissions.SYNTHET_HOME]
		quarter = 0
		turn = 0.0
	if _scenario == ELRestoredMissions.SNOWFLAKE_MAZE:
		# The tournament: three Kinet lords round the maze.
		for index in _colors.size(): _colors[index] = "Blue"
		positions = ELRestoredMissions.TOURNEY_HOMES.duplicate()
		quarter = 0
		turn = 0.0
	for point: Vector2 in positions:
		var relative := (point - Vector2(0.5, 0.5)).rotated(quarter * PI * 0.5 + turn)
		var anchor := Vector2i(((relative + Vector2(0.5, 0.5)) * _map.width).round())
		# Most stock homes have a wall close to the map edge. Vary the
		# offset along it so four players don't always start in the corners.
		# At sea these points still define the islands until the coast exists.
		if _valued() and _scenario.is_empty() and not config.naval:
			var margin := CASTLE_INSET + 2 + roundi(_hash(_anchors.size(), _map.width, 7341) * 3.0)
			var spread := 1.48 + (_hash(_anchors.size(), _map.width, 7357) - 0.5) * 0.84
			var outer := Vector2i((relative * spread * _map.width).round()) + Vector2i.ONE * (_map.width / 2)
			# Leave room between the wall and the edge for the home sites.
			if _map.width == 64 and int(config.players) > 2: margin += 2
			outer = outer.clampi(margin, _map.width - margin)
			anchor = Vector2i(_edge_home(relative, Vector2(outer)))
		_anchors.append(anchor)
	_shape_phase = float(_next(6284)) / 1000.0
	var fraction: float = {"low": 0.205, "normal": 0.18, "high": 0.155}[config.water]
	_home_radius = maxf(14.0, _map.width * fraction)
	# Keep two to four islands apart even in compact four-player worlds.
	if int(config.players) >= 3: _home_radius = minf(_home_radius, _anchors[0].distance_to(_anchors[1]) * 0.43)
	_reward_centers.clear()
	var center := Vector2(_map.width, _map.height) * 0.5
	var radius := maxf(5.0, _map.width * 0.075)
	if str(config.layout) in ["archipelago", "inland_sea", "ring", "lakes", "crossroads"]:
		var reward_center := center
		if config.layout == "archipelago" and int(config.players) == 2:
			var axis := (Vector2(_anchors[1]) - Vector2(_anchors[0])).normalized()
			reward_center += Vector2(-axis.y, axis.x) * _map.width * 0.28
		elif config.layout == "archipelago" and int(config.players) == 3:
			reward_center += (center - Vector2(_anchors[0])).normalized() * _map.width * 0.045
		_reward_centers.append({"point": reward_center, "radius": radius})
	elif config.layout == "river_delta":
		_reward_centers.append({"point": center + Vector2(_map.width * 0.04, _map.width * 0.22), "radius": maxf(4.0, radius * 0.75)})
	else:
		# Outlying islands make sailing worthwhile even around an unbroken
		# frontier continent or a connected set of peninsulas.
		_reward_centers.append({"point": Vector2(_map.width * 0.085, _map.width * 0.085), "radius": maxf(4.0, radius * 0.75)})
		_reward_centers.append({"point": Vector2(_map.width * 0.915, _map.width * 0.915), "radius": maxf(4.0, radius * 0.75)})


func _hash(x: int, y: int, salt: int) -> float:
	var value := (x * 73856093) ^ (y * 19349663) ^ (_terrain_seed * 83492791) ^ (salt * 2654435761)
	value &= 0x7fffffff
	value = ((value ^ (value >> 13)) * 1274126177) & 0x7fffffff
	return float(value) / 2147483647.0

func _noise(x: float, y: float, scale: float, salt: int) -> float:
	var ax := floori(x / scale)
	var ay := floori(y / scale)
	var sx := fposmod(x / scale, 1.0)
	var sy := fposmod(y / scale, 1.0)
	sx = sx * sx * (3.0 - 2.0 * sx)
	sy = sy * sy * (3.0 - 2.0 * sy)
	return lerpf(lerpf(_hash(ax, ay, salt), _hash(ax + 1, ay, salt), sx), lerpf(_hash(ax, ay + 1, salt), _hash(ax + 1, ay + 1, salt), sx), sy)

func _owner(point: Vector2i) -> int:
	var chosen := 0
	var best := 1.0e30
	for index in _anchors.size():
		var distance := point.distance_squared_to(_anchors[index])
		if distance < best:
			chosen = index
			best = distance
	return chosen

func _build_landscape() -> void:
	var stride := _map.width + 1
	_landscape.resize(stride * (_map.height + 1))
	if config.version >= WILDERNESS_VERSION:
		_canopy.resize(_landscape.size())
		_relief.resize(_landscape.size())
		_rock.resize(_landscape.size())
	# Follow a contour of a broad, bent field for ridges. Moisture varies at
	# a different scale so woodland trails off into meadows between them.
	for y in range(_map.height + 1):
		for x in range(stride):
			var bend := (_noise(x, y, 32.0, 1621) - 0.5) * 18.0
			var contour := absf(_noise(x + bend, y - bend, 29.0, 2633) - 0.52)
			var relief := _noise(x, y, 39.0, 721)
			var moisture := 0.72 * _noise(x - bend, y, 24.0, 4309) + 0.28 * _noise(x, y, 9.0, 5311)
			var form := Landform.MEADOW
			if contour < 0.085 and relief > 0.43: form = Landform.RIDGE
			elif moisture > 0.48: form = Landform.WOODS
			var index := y * stride + x
			if config.version >= WILDERNESS_VERSION:
				var rock := (1.0 - smoothstep(0.015, 0.16, contour)) * smoothstep(0.32, 0.66, relief)
				var undergrowth := 0.78 * moisture + 0.22 * _noise(x + bend, y - bend, 5.0, 2365)
				var cover := smoothstep(0.37, 0.73, undergrowth) * (1.0 - rock * 0.65)
				if config.version >= REGIONAL_LANDSCAPES_VERSION:
					cover = clampf(0.69 * cover + 0.57 * _noise(x, y, 17.0, 7957), 0.0, 1.0)
				_canopy[index] = cover
				_relief[index] = clampf(0.69 * relief + 0.31 * rock, 0.0, 1.0)
				_rock[index] = rock
				form = Landform.RIDGE if rock > 0.42 else (Landform.WOODS if _canopy[index] > 0.44 else Landform.MEADOW)
			_landscape[index] = form

func _paint_wilderness_detail() -> void:
	var size := Vector2i(_map.width + 1, _map.height + 1)
	var field := PackedByteArray()
	field.resize(size.x * size.y * 3)
	for y in size.y:
		for x in size.x:
			var index := y * size.x + x
			var cover := _canopy[index]
			var height := _relief[index]
			var ground := int(_map.tile(x, y) not in ELTileSet.WATER_KINDS)
			field[3 * index] = roundi(255.0 * cover)
			field[3 * index + 1] = roundi(255.0 * height)
			field[3 * index + 2] = ground * 255
	_map.set_meta("wilderness_detail", field)

func _shore_distance() -> PackedByteArray:
	var stride := _map.width + 1
	var distance := PackedByteArray()
	distance.resize(_map.terrain.size())
	distance.fill(255)
	var queue := PackedInt32Array()
	for index in distance.size():
		if int(_map.terrain[index]) not in ELTileSet.WATER_KINDS: continue
		distance[index] = 0
		queue.append(index)
	var head := 0
	while head < queue.size():
		var index := queue[head]
		head += 1
		if distance[index] >= 12: continue
		var at := Vector2i(index % stride, index / stride)
		for delta: Vector2i in CARDINAL:
			var next := at + delta
			if next.x < 0 or next.x > _map.width or next.y < 0 or next.y > _map.height: continue
			var neighbor := next.y * stride + next.x
			if distance[neighbor] != 255: continue
			distance[neighbor] = distance[index] + 1
			queue.append(neighbor)
	return distance

func _build_uplands() -> void:
	var stride := _map.width + 1
	_uplands.resize(_map.terrain.size())
	_uplands.fill(0.0)
	_summits.clear()
	var candidates: Array[Dictionary] = []
	var dry := 0
	var hub := Vector2i(_map.width, _map.height) / 2
	for y in range(3, _map.height - 2):
		for x in range(3, _map.width - 2):
			var index := y * stride + x
			if int(_map.terrain[index]) in ELTileSet.WATER_KINDS: continue
			dry += 1
			if _shore[index] < 5 or _hash(x, y, 7819) > 0.16: continue
			var point := Vector2i(x, y)
			if point.distance_squared_to(_anchors[_owner(point)]) < 9 * 9: continue
			if not config.naval and point.distance_squared_to(hub) < 9 * 9: continue
			var edge := mini(mini(x, _map.width - x), mini(y, _map.height - y))
			var prominence := _relief[index] * 0.8 + _rock[index] * 0.25
			prominence += 0.62 * smoothstep(3.0, 17.0, edge) + mini(_shore[index], 12) * 0.035 + _hash(x, y, 7823) * 0.37
			candidates.append({"point": point, "prominence": prominence})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.prominence) > float(b.prominence))
	var ranges := maxi(2, roundi(dry / 1100.0))
	var separation := clampi(_map.width / 5, 17, 24)
	if _scenario == ELRestoredMissions.SAVAGE_DESERT:
		# Two ranges flank the Cyclops's yard, west and south of it.
		var lair := Vector2(_map.width, _map.height) * ELRestoredMissions.LAIR
		for offset: Vector2 in [Vector2(-0.12, 0.05), Vector2(0.03, -0.13)]:
			var summit := Vector2i((lair + offset * _map.width).round())
			_summits.append(summit)
			_raise_ridge(summit)
		ranges += _summits.size()
	for candidate: Dictionary in candidates:
		var point: Vector2i = candidate.point
		if _summits.any(func(other: Vector2i) -> bool: return point.distance_squared_to(other) < separation * separation): continue
		_summits.append(point)
		_raise_ridge(point)
		if _summits.size() >= ranges: break
	for y in _map.height + 1:
		for x in stride:
			var index := y * stride + x
			var height := _uplands[index]
			_rock[index] = maxf(_rock[index] * 0.55, smoothstep(0.22, 0.88, height))
			_canopy[index] *= 1.0 - 0.78 * smoothstep(0.24, 0.81, height)
			var edge := 0.24 + 0.17 * (_noise(x, y, 6.0, 7937) - 0.5)
			if height < edge or int(_map.terrain[index]) in ELTileSet.WATER_KINDS: continue
			_landscape[index] = Landform.RIDGE
			_map.terrain[index] = _ground(Vector2i(x, y), true)

func _raise_ridge(center: Vector2i) -> void:
	var heading := TAU * _hash(center.x, center.y, 7877)
	var length := lerpf(11.0, 18.0, _hash(center.x, center.y, 7883))
	var width := lerpf(7.5, 11.0, _hash(center.x, center.y, 7901))
	var amplitude := lerpf(0.84, 1.0, _hash(center.x, center.y, 7907))
	var radius := ceili(length + 3.0)
	for y in range(maxi(0, center.y - radius), mini(_map.height, center.y + radius) + 1):
		for x in range(maxi(0, center.x - radius), mini(_map.width, center.x + radius) + 1):
			var local := Vector2(Vector2i(x, y) - center).rotated(-heading)
			var along := local.x / length
			var across := (local.y - 2.2 * sin(along * PI)) / width
			var contour := Vector2(along, across).length()
			var crest := 1.0 - smoothstep(0.28, 1.0, contour)
			var saddle := 0.84 + 0.20 * _noise(x, y, 5.0, 7927)
			var index := y * (_map.width + 1) + x
			_uplands[index] = maxf(_uplands[index], amplitude * crest * saddle)

func _shape_relief() -> void:
	var shore := _shore_distance()
	var stride := _map.width + 1
	var sculpted := PackedFloat32Array()
	sculpted.resize(shore.size())
	for index in shore.size():
		# Lower the intertidal shelf and valleys. The ridge field rises out
		# of the same ground that controls the rock and woodland masks.
		var inland := smoothstep(2.0, 9.0, float(shore[index]))
		var mass := pow(clampf((_relief[index] - 0.20) / 0.75, 0.0, 1.0), 1.45)
		if config.version >= REGIONAL_LANDSCAPES_VERSION:
			var bank := smoothstep(0.0, 7.0, float(shore[index]))
			sculpted[index] = bank * (0.32 + 4.1 * mass + 9.4 * _uplands[index])
		else:
			sculpted[index] = inland * (0.40 + 7.4 * mass + 2.6 * pow(_rock[index], 2.0))
	var original := sculpted.duplicate()
	var art := ELAdventureArt.new(_map)
	for item: Dictionary in _map.objects:
		var cliff: bool = config.version >= REGIONAL_LANDSCAPES_VERSION and item.group == "terrain_objects"
		if not cliff and item.group not in ["buildings", "factories", "laboratories", "mines", "additional_buildings", "mana_nodes"]: continue
		var definition := art.resolve(item)
		var shape := ELAdventureGrid.footprint(definition.get("row", {}), int(item.rotation))
		if cliff:
			if maxi(shape.size.x, shape.size.y) < 5: continue
		elif shape.size == Vector2i.ONE and item.group != "buildings": continue
		var origin := Vector2i(item.x, item.y)
		var end: Vector2i = origin + shape.size
		var height := INF
		for y in range(origin.y, end.y + 1):
			for x in range(origin.x, end.x + 1): height = minf(height, original[y * stride + x])
		# Seat buildings and the broad native cliffs on a shelf. The
		# neighboring slopes blend out from the shelf to the original grade.
		for y in range(maxi(0, origin.y - 3), mini(_map.height, end.y + 3) + 1):
			for x in range(maxi(0, origin.x - 3), mini(_map.width, end.x + 3) + 1):
				var distance := maxi(maxi(origin.x - x, x - end.x), maxi(origin.y - y, y - end.y))
				var index := y * stride + x
				var pad := lerpf(minf(height, original[index]), original[index], smoothstep(0.0, 3.5, distance))
				sculpted[index] = minf(pad, sculpted[index])
	_map.relief.resize(sculpted.size())
	for index in sculpted.size(): _map.relief[index] = clampi(roundi(sculpted[index] / ELAdventureMap.RELIEF_UNIT), 0, 255)

func _landform(point: Vector2i) -> int:
	return _landscape[point.y * (_map.width + 1) + point.x]

func _ground(point: Vector2i, varied := false) -> int:
	var color := str(config.biome)
	if not _climates.is_empty():
		color = _colors[_climates[point.y * (_map.width + 1) + point.x] - 1]
	elif color == "mixed":
		var sample := point
		if config.version >= LIVING_WILDS_VERSION:
			sample = _climate_sample(point)
		elif config.version >= REGIONAL_LANDSCAPES_VERSION:
			# Give neighboring climates broad tongues and smaller breaks
			# without changing which player owns the corner of the map.
			var drift := Vector2(_noise(point.x, point.y, 26.0, 2081), _noise(point.x, point.y, 26.0, 2347))
			var edge := Vector2(_noise(point.x, point.y, 9.0, 2087), _noise(point.x, point.y, 9.0, 2351))
			sample += Vector2i((drift - Vector2.ONE * 0.5) * 22.0 + (edge - Vector2.ONE * 0.5) * 8.0)
		elif config.version >= LANDSCAPE_VERSION and varied:
			sample += Vector2i((_noise(point.x, point.y, 23.0, 2081) - 0.5) * 12.0, (_noise(point.x, point.y, 23.0, 2347) - 0.5) * 12.0)
		color = _colors[_owner(sample)]
	if _scenario == ELRestoredMissions.SAVAGE_DESERT and _mountain(point): color = "Red"
	if not _dale_colors.is_empty(): color = _dale_colors[point.y * (_map.width + 1) + point.x]
	var choices: Array = _palette[color]
	if config.version >= LANDSCAPE_VERSION:
		var form := _landform(point)
		var native: int = LAND_GROUND[color][form]
		if config.version >= WILDERNESS_VERSION and color == "Green" and 2 in choices:
			var stone := _rock[point.y * (_map.width + 1) + point.x]
			# Moss and gravel fringe the exposed bedrock. A narrow shoulder
			# reads as one ridge with a ragged edge instead of a tiled strip.
			if stone > 0.29 and stone < 0.67: native = 2
			if config.version >= RELIEF_VERSION and stone > 0.29:
				var fracture := _noise(point.x, point.y, 4.0, 817)
				native = 3 if stone > 0.60 + fracture * 0.27 and 3 in choices else 2
		return native if native in choices else int(choices[mini(form, choices.size() - 1)])
	if varied and choices.size() > 1 and _noise(point.x, point.y, 8.0, 97) > 0.58: return int(choices[mini(1, choices.size() - 1)])
	return int(choices[0])

## Savage Desert: the dark rock of the Cyclops's mountains in the north-east,
## with a ragged edge where it meets the sand.
func _mountain(point: Vector2i) -> bool:
	var center := Vector2(_map.width, _map.height) * ELRestoredMissions.LAIR
	var edge := (_noise(point.x, point.y, 11.0, 6301) - 0.5) * 0.34 + (_noise(point.x, point.y, 4.0, 6311) - 0.5) * 0.12
	return Vector2(point).distance_to(center) < _map.width * ELRestoredMissions.MOUNTAIN_RADIUS * (1.0 + edge)

## Version 12 climate lookup. Equal-distance borders between castles are
## straight lines, so the sample point is warped at three scales. The warp
## fades out around each castle, which keeps the homeland's own climate. A
## reward island far from every castle takes the single climate of its
## center instead of a slice of each neighbor.
func _climate_sample(point: Vector2i) -> Vector2i:
	for island: Dictionary in _reward_centers:
		var center: Vector2 = island.point
		if Vector2(point).distance_to(center) < float(island.radius) * 1.9:
			return Vector2i(center)
	var nearest := 1.0e30
	for anchor: Vector2i in _anchors: nearest = minf(nearest, Vector2(point).distance_to(Vector2(anchor)))
	var freedom := smoothstep(_home_radius * 0.45, _home_radius * 0.95, nearest)
	var warp := Vector2(_noise(point.x, point.y, 37.0, 2081) - 0.5, _noise(point.x, point.y, 37.0, 2347) - 0.5) * 46.0
	warp += Vector2(_noise(point.x, point.y, 13.0, 2087) - 0.5, _noise(point.x, point.y, 13.0, 2351) - 0.5) * 18.0
	warp += Vector2(_noise(point.x, point.y, 4.0, 2089) - 0.5, _noise(point.x, point.y, 4.0, 2357) - 0.5) * 5.0
	return point + Vector2i((warp * freedom).round())

## Noise bends a border but can also detach pieces of it. Keep each
## homeland and treasure island connected to its seed. A severed piece
## belongs to the nearest surviving region by land, never across a lake.
func _connect_climates() -> void:
	var stride := _map.width + 1
	var land := PackedByteArray()
	land.resize(_map.terrain.size())
	_climates.resize(land.size())
	for i in land.size():
		if _map.terrain[i] in ELTileSet.WATER_KINDS: continue
		land[i] = _colors.find(ELAdventureArt.terrain_color(_map.terrain[i])) + 1
	var centers := _anchors.duplicate()
	for island: Dictionary in _reward_centers: centers.append(Vector2i(island.point))
	var queue := PackedInt32Array()
	for center: Vector2i in centers:
		var i := center.y * stride + center.x
		if land[i] == 0 or _climates[i] != 0: continue
		_climates[i] = land[i]
		queue.append(i)
	_spread_climates(queue, land, true)
	_spread_climates(queue, land, false)
	# Outlying islets without a center each take one climate.
	for i in land.size():
		if land[i] == 0 or _climates[i] != 0: continue
		_climates[i] = land[i]
		queue.append(i)
		_spread_climates(queue, land, false, queue.size() - 1)
	if queue.is_empty():
		_climates.clear()
		return
	# Later causeways and shore edits inherit the closest bank.
	_spread_climates(queue, PackedByteArray(), false)
	for i in land.size():
		if land[i] != 0 and land[i] != _climates[i]:
			_map.terrain[i] = _ground(Vector2i(i % stride, i / stride), true)

func _spread_climates(queue: PackedInt32Array, land: PackedByteArray, same: bool, head := 0) -> void:
	var w := _map.width + 1
	while head < queue.size():
		var i := queue[head]
		head += 1
		var point := Vector2i(i % w, i / w)
		for direction: Vector2i in CARDINAL:
			var next := point + direction
			if next.x < 0 or next.y < 0 or next.x >= w or next.y > _map.height: continue
			var j := next.y * w + next.x
			if _climates[j] != 0: continue
			if not land.is_empty() and (land[j] == 0 or (same and land[j] != _climates[i])): continue
			_climates[j] = _climates[i]
			queue.append(j)

func _home_land(point: Vector2) -> bool:
	# The same coastline budget is rotated around every kingdom. Large
	# rugged islands gain broad lobes and coves; a compact inner disk still
	# fits the full opening economy. A strict neighbor bound preserves sea
	# lanes even on the smallest four-player archipelago.
	var detail := clampf(float(_map.width - 64) / 64.0, 0.0, 1.0)
	var amplitude := 0.025 if config.coast == "smooth" else 0.075 + detail * 0.16
	for index in _anchors.size():
		var offset := point - Vector2(_anchors[index])
		var angle := offset.angle() - TAU * index / _anchors.size()
		var outline := 0.48 * sin(angle * 2.0 + _shape_phase)
		outline += 0.27 * sin(angle * 3.0 - _shape_phase * 0.7)
		outline += 0.18 * sin(angle * 5.0 + _shape_phase * 1.3)
		outline += 0.22 * sin(angle + _shape_phase * 0.4)
		if config.version >= LANDSCAPE_VERSION:
			outline += (_noise(point.x, point.y, 10.0, 491) - 0.5) * 0.9
		if config.version >= WILDERNESS_VERSION:
			var headland := TAU * _hash(index, _map.width, 7253)
			var room := clampf((_map.width - 64) / 64.0, 0.0, 1.0)
			outline += room * (0.60 * cos(angle * 2.0 + headland) + 0.46 * sin(angle * 4.0 + headland))
			outline += room * 0.40 * (_noise(point.x, point.y, 6.0, 7577) - 0.5)
		var limit := float(_map.width)
		for other in _anchors.size():
			if other != index: limit = minf(limit, _anchors[index].distance_to(_anchors[other]) * 0.445)
		var shore := clampf(_home_radius * (1.0 + amplitude * outline), maxf(12.8, _home_radius * 0.82), limit)
		if offset.length() < shore: return true
	return false

func _build_basins() -> void:
	var shore := floorf(_hash(3, 8, 614) * 4.0) * PI * 0.5
	var offset := (_hash(3, 8, 881) - 0.5) * 0.26
	var width: float = {"low": 0.76, "normal": 1.0, "high": 1.23}[config.water]
	match str(config.layout):
		"frontier":
			# A long bay on one edge and a few inland pools leave most of
			# the border as open countryside. The seed chooses the coast.
			_add_basin(Vector2(offset, -0.50).rotated(shore), Vector2(0.30, 0.19) * width, shore + offset)
			_add_basin(Vector2(-0.21, 0.10 + offset).rotated(shore), Vector2(0.13, 0.083) * width, shore + _shape_phase)
			_add_basin(Vector2(0.28, 0.23 - offset).rotated(shore), Vector2(0.095, 0.066) * width, _shape_phase)
			if _hash(3, 8, 879) > 0.50:
				_add_basin(Vector2(-0.14, 0.49).rotated(shore), Vector2(0.22, 0.11) * width, shore)
		"lakes":
			var count := 4 + floori(_hash(3, 8, 945) * 3.0)
			var main_lake := Vector2.from_angle(_shape_phase + 1.3) * lerpf(0.03, 0.13, _hash(3, 8, 788))
			_add_basin(main_lake, Vector2(0.155, 0.105) * width, _shape_phase)
			for index in count:
				var angle := TAU * index / count + _shape_phase
				var reach := lerpf(0.19, 0.36, _hash(index, 8, 462))
				var radius := lerpf(0.095, 0.153, _hash(index, 8, 654))
				_add_basin(Vector2.from_angle(angle) * reach, Vector2(radius * 1.3, radius * 0.82) * width, angle + offset)
		"crossroads":
			for index in 4:
				var angle := shore + PI * 0.5 * index
				var reach := lerpf(0.28, 0.39, _hash(index, 8, 421))
				var radius := lerpf(0.10, 0.15, _hash(index, 8, 238))
				_add_basin(Vector2.from_angle(angle + offset) * reach, Vector2(radius, radius * 0.64) * width, angle)

func _add_basin(offset: Vector2, extent: Vector2, angle: float) -> void:
	var basin := Transform2D(angle, extent, 0.0, Vector2(0.5, 0.5) + offset)
	_basins.append(basin.affine_inverse())

func _basin_water(point: Vector2i) -> bool:
	var n := float(_map.width)
	var sample := Vector2(point) / n
	if config.layout == "crossroads" and sample.distance_squared_to(Vector2(0.5, 0.5)) < 0.10 * 0.10: return false
	var roughness := 0.11 if config.coast == "smooth" else 0.33
	var edge := 1.0 + (_noise(point.x, point.y, n * 0.12, 671) - 0.5) * roughness
	if _valued() and _scenario.is_empty() and config.coast == "rugged" and _map.width >= 96:
		# Displace the shore in cells so larger maps still have small
		# inlets. Vary the width separately to break up circular lakes.
		var bend := Vector2(_noise(point.x, point.y, 4.0, 7499), _noise(point.x, point.y, 4.0, 7573)) - Vector2.ONE * 0.5
		sample += bend * (8.0 / n)
		edge += (_noise(point.x, point.y, 4.0, 7517) - 0.5) * 1.8 - 0.12
		edge += (_noise(point.x, point.y, 2.25, 7561) - 0.5) * 1.55
	for basin: Transform2D in _basins:
		if (basin * sample).length_squared() < edge: return not _home_land(Vector2(point))
	return false

func _water_field(point: Vector2i) -> bool:
	if not _dale.is_empty():
		var cell := Vector2i(clampi(point.x, 0, _map.width - 1), clampi(point.y, 0, _map.height - 1))
		if _dale_margin[cell.y * _map.width + cell.x] != 0: return false
	if not _basins.is_empty(): return _basin_water(point)
	var n := float(_map.width)
	var center := Vector2(n, n) * 0.5
	var sample := Vector2(point)
	if config.version >= LANDSCAPE_VERSION:
		var amplitude := n * (0.075 if config.coast == "rugged" else 0.040)
		sample += Vector2(_noise(point.x, point.y, n * 0.28, 2801) - 0.5, _noise(point.x, point.y, n * 0.28, 3889) - 0.5) * amplitude
	var relative := sample - center
	var radius := relative.length() / n
	var angle := relative.angle()
	var amount: float = {"low": -0.035, "normal": 0.0, "high": 0.035}[config.water]
	var rough := 0.007 if config.coast == "smooth" else 0.020
	var jitter := (_noise(point.x, point.y, n / 7.0, 317) - 0.5) * rough * 2.0
	jitter += sin(angle * 7.0 + _shape_phase) * rough * 0.25
	var wet := false
	match str(config.layout):
		"archipelago":
			wet = true
		"inland_sea":
			var ellipse := Vector2(relative.x / 1.12, relative.y / 0.9).length() / n
			wet = ellipse < 0.285 + amount + jitter or radius > 0.56 - amount * 0.3 + jitter
		"river_delta":
			if config.version >= LANDSCAPE_VERSION: wet = _river_channels(sample / n, amount, jitter)
			else:
				var river := relative.x - sin(sample.y / n * TAU + _shape_phase) * n * 0.045
				var braid := relative.y - sin(sample.x / n * TAU * 0.8 + _shape_phase) * n * 0.035
				var mouth := sample.y / n > 0.68 and absf(relative.x) < n * (0.14 + (sample.y / n - 0.68) * 0.6)
				wet = absf(river) / n < 0.035 + amount * 0.3 + jitter * 0.4 or absf(braid) / n < 0.030 + amount * 0.3 + jitter * 0.3 or mouth
		"ring":
			var gap_angle := angle - (Vector2(_anchors[0]) - center).angle() - PI / _anchors.size()
			var strait := absf(sin(gap_angle * _anchors.size() * 0.5)) < 0.055
			wet = radius < 0.255 + amount + jitter or radius > 0.47 - amount * 0.3 + jitter or (strait and radius > 0.16)
		"peninsulas":
			wet = radius > 0.135 - amount * 0.3 + jitter
			for anchor: Vector2i in _anchors:
				var tip := Vector2(anchor) - center
				var fraction := clampf(relative.dot(tip) / maxf(1.0, tip.length_squared()), 0.0, 1.0)
				var nearest := tip * fraction
				var width := n * (0.055 - amount * 0.4 + jitter * 0.5) * (1.2 - fraction * 0.3)
				if relative.distance_to(nearest) < width: wet = false
		"crossroads":
			var bend := sin(radius * 12.0 + _shape_phase) * 0.12
			var split := absf(sin((angle + bend - (Vector2(_anchors[0]) - center).angle() - PI / _anchors.size()) * _anchors.size() * 0.5))
			wet = split < 0.10 + amount or radius > 0.49 + jitter or radius < 0.15 + amount
		"lakes":
			var field := _noise(point.x, point.y, n / 3.5, 17) * 0.7 + _noise(point.x, point.y, n / 6.0, 81) * 0.3
			wet = field > 0.48 - amount or radius < 0.16 + amount
			wet = wet or radius > 0.56 + jitter
		_:
			var coastline := 0.435 - amount + 0.045 * sin(angle * 3.0 + _shape_phase) + jitter
			wet = radius > coastline
	# Organic homelands have a fixed minimum usable area and a common
	# resource budget. No road later fills the separating sea.
	if _home_land(Vector2(point)): wet = false
	for island: Dictionary in _reward_centers:
		var offset: Vector2 = Vector2(point) - Vector2(island.point)
		var shore := float(island.radius) * (1.0 + 0.07 * sin(offset.angle() * 5.0 + _shape_phase))
		if config.version >= WILDERNESS_VERSION and _map.width >= 96:
			var turn := TAU * _hash(roundi(island.point.x), roundi(island.point.y), 2359)
			shore += float(island.radius) * (0.15 * cos(offset.angle() * 2.0 + turn) + 0.14 * sin(offset.angle() * 3.0 - turn))
		if offset.length() < shore: wet = false
		elif config.layout == "archipelago" and offset.length() < shore + 3.0: wet = true
	# An ocean rim gives every waterway an off-shore route. Homelands and
	# harbors sit clear of it, so a coastal voyage never leaves map bounds.
	if config.naval and (point.x <= 1 or point.y <= 1 or point.x >= _map.width - 1 or point.y >= _map.height - 1): wet = true
	return wet

func _river_channels(point: Vector2, amount: float, jitter: float) -> bool:
	var trunk := 0.50 + 0.081 * sin(point.y * TAU + _shape_phase) + 0.029 * sin(point.y * TAU * 2.0 + _shape_phase * 0.7)
	var branch := 0.49 + 0.072 * sin(point.x * TAU * 0.85 - _shape_phase) + 0.028 * sin(point.x * TAU * 1.75 + _shape_phase * 0.4)
	var bank := 0.025 + amount * 0.26 + jitter * 0.35
	var fork := maxf(0.0, point.y - 0.63)
	var mouth := trunk + fork * (0.68 + 0.24 * sin(point.y * TAU + _shape_phase))
	return absf(point.x - trunk) < bank + fork * 0.048 or absf(point.y - branch) < bank or (fork > 0.0 and absf(point.x - mouth) < bank * 0.85)

func _add_outlying_islands() -> void:
	if not config.naval or _map.width < 96 or config.layout not in ["archipelago", "inland_sea", "peninsulas"]: return
	var n := float(_map.width)
	var center := Vector2(n, n) * 0.5
	var radius := n * 0.066
	var added: Array[Vector2] = []
	for step in 24:
		var angle := _shape_phase + step * TAU / 24.0
		var distance := n * lerpf(0.32, 0.45, _hash(step, _map.width, 1873))
		var point := center + Vector2.from_angle(angle) * distance
		var margin := radius + 6.0
		if not Rect2(Vector2.ONE * margin, Vector2.ONE * (n - 2 * margin)).has_point(point): continue
		if added.any(func(other: Vector2) -> bool: return point.distance_to(other) < n * 0.28): continue
		var water := _water_field(Vector2i(point))
		for direction in 16:
			if not water: break
			water = _water_field(Vector2i(point + Vector2.from_angle(direction * TAU / 16.0) * margin))
		if not water: continue
		_reward_centers.append({"point": point, "radius": radius, "outlying": true})
		added.append(point)
		if added.size() == 2: break

func _make_terrain() -> void:
	for y in range(_map.height + 1):
		for x in range(_map.width + 1):
			var point := Vector2i(x, y)
			_map.terrain[y * (_map.width + 1) + x] = _water if _water >= 0 and _water_field(point) else _ground(point, true)
	if not config.naval:
		for anchor: Vector2i in _anchors: _paint_disk(anchor, 11, false)
		if _valued() and _water >= 0 and _map.width >= 96 and _layout_variant < 2 and _scenario.is_empty():
			for anchor: Vector2i in _anchors:
				var color := ELAdventureArt.terrain_color(_map.tile(anchor.x, anchor.y))
				_shore_pool(anchor, color)
		if _valued() and _water >= 0 and _scenario.is_empty() and not _basins.is_empty() and config.coast == "rugged" and _map.width >= 96:
			_open_shore_gaps()
	elif _valued() and _water == 16 and _scenario.is_empty() and config.coast == "rugged" and _map.width >= 96 and _layout_variant < 2:
		_shape_banks()

## Small recesses and spits on straight sections of the coast. Read
## the original bank so one change cannot lead to another beside it.
## Skip narrow crossings and keep the two outer rows of open sea.
func _shape_banks() -> void:
	var stride := _map.width + 1
	var before := _map.terrain.duplicate()
	for y in range(2, _map.height - 1):
		for x in range(2, _map.width - 1):
			var i := y * stride + x
			var wet := before[i] == _water
			var shores := int((before[i - 1] == _water) != wet) + int((before[i + 1] == _water) != wet)
			shores += int((before[i - stride] == _water) != wet) + int((before[i + stride] == _water) != wet)
			if shores != 1 or _hash(x, y, 7793) >= 0.285: continue
			_map.terrain[i] = _ground(Vector2i(x, y), true) if wet else _water
	_open_shore_gaps()

## A spit of land can touch the mainland at a single corner. If
## opposite corners are wet and the other seven are dry, expose
## one more corner so both land cells have a side step in common.
func _open_shore_gaps() -> void:
	var stride := _map.width + 1
	var tiles := _map.terrain
	for y in range(1, _map.height):
		for x in range(1, _map.width):
			var i := y * stride + x
			if tiles[i] == _water or tiles[i - 1] == _water or tiles[i + 1] == _water: continue
			if tiles[i - stride] == _water or tiles[i + stride] == _water: continue
			for dx: int in [-1, 1]:
				if tiles[i - stride + dx] != _water or tiles[i + stride - dx] != _water: continue
				if tiles[i - stride - dx] == _water or tiles[i + stride + dx] == _water: continue
				tiles[i - stride + dx] = _ground(Vector2i(x + dx, y - 1), true)
				break

## Put a cove behind the wall in grass and snow, or a narrow inlet
## beside the dry homes. Cut the shore before building roads and sites.
## Compact maps and later retries keep this room for the home economy.
func _shore_pool(anchor: Vector2i, color: String) -> void:
	var toward := Vector2(_map.width, _map.height) * 0.5 - Vector2(anchor)
	var along := Vector2.RIGHT if absf(toward.x) < absf(toward.y) else Vector2.DOWN
	if toward.dot(along) < 0: along = -along
	var warm := color == "Red" or color == "Black"
	var center := Vector2(anchor) + along * (9.0 if warm else 5.2) - toward.normalized() * (1.5 if warm else 5.4)
	var setback := 7 if warm else 5
	var radius := (5.3 if warm else 7.3) + _hash(anchor.x, anchor.y, 7441) * 1.5
	if config.water == "low": radius *= 0.8
	for y in range(maxi(0, int(center.y) - 10), mini(_map.height, int(center.y) + 10) + 1):
		for x in range(maxi(0, int(center.x) - 10), mini(_map.width, int(center.x) + 10) + 1):
			var offset := Vector2(x, y) - center
			var edge := radius + (_noise(x, y, 3.0, 7439) - 0.5) * 3.0
			# Narrow, winding inlets in the dry climates.
			var shape := Vector2(offset.dot(along), offset.cross(along) / 0.75)
			if warm:
				var bend := (_noise(x, y, 4.0, 7433) - 0.5) * 5.5
				shape = Vector2((offset.dot(along) + bend) * 1.55, offset.cross(along) * 0.93)
			if shape.length() > edge: continue
			if Vector2i(x, y).distance_squared_to(anchor) > setback * setback: _map.terrain[y * (_map.width + 1) + x] = _water

func _sea_cell(point: Vector2i) -> bool:
	return ELFirstNaval.is_water(_map, point)

func _components(sea: bool) -> Dictionary:
	var labels := PackedInt32Array()
	labels.resize(_map.width * _map.height)
	labels.fill(-1)
	var regions: Array[Dictionary] = []
	for y in _map.height:
		for x in _map.width:
			var at := Vector2i(x, y)
			if labels[y * _map.width + x] >= 0 or (_sea_cell(at) if sea else _walkable(at)) == false: continue
			var id := regions.size()
			var cells: Array[Vector2i] = [at]
			labels[y * _map.width + x] = id
			var head := 0
			var total := Vector2.ZERO
			while head < cells.size():
				var point := cells[head]
				head += 1
				total += Vector2(point)
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var next := point + Vector2i(dx, dy)
						if not _inside(next): continue
						var offset := next.y * _map.width + next.x
						if labels[offset] >= 0 or (_sea_cell(next) if sea else _walkable(next)) == false: continue
						# Match ELFirstNaval.connected: a diagonal cannot cut the
						# corner of the other terrain domain.
						if dx != 0 and dy != 0:
							var side_x := point + Vector2i(dx, 0)
							var side_y := point + Vector2i(0, dy)
							if sea and (not _sea_cell(side_x) or not _sea_cell(side_y)): continue
							if not sea and (not _walkable(side_x) or not _walkable(side_y)): continue
						labels[offset] = id
						cells.append(next)
			regions.append({"id": id, "cells": cells, "center": total / cells.size()})
	return {"labels": labels, "regions": regions}

func _prepare_naval_terrain() -> bool:
	if _water != 16:
		error = "The installed tileset has no suitable water terrain for sailing."
		return false
	# Join natural lakes to the ocean by actual waterways. The channel
	# search cannot enter the protected castle regions.
	var sea := _components(true)
	var main := 0
	for index in sea.regions.size():
		if sea.regions[index].cells.size() > sea.regions[main].cells.size(): main = index
	if sea.regions.is_empty():
		error = "The chosen world has no navigable sea."
		return false
	if sea.regions.size() > 1:
		var channels := AStarGrid2D.new()
		channels.region = Rect2i(0, 0, _map.width, _map.height)
		channels.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
		channels.default_compute_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
		channels.default_estimate_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
		channels.update()
		for y in _map.height:
			for x in _map.width:
				var point := Vector2i(x, y)
				var home_closed := false
				for anchor: Vector2i in _anchors:
					if point.distance_to(anchor) < _home_radius + 1.0: home_closed = true
				channels.set_point_solid(point, home_closed and not _sea_cell(point))
				var cut := 7.0
				# Version 12 channels follow the lie of the land instead of a ruler.
				if config.version >= LIVING_WILDS_VERSION: cut *= 0.45 + 1.1 * _noise(x, y, 7.0, 6151)
				channels.set_point_weight_scale(point, 1.0 if _sea_cell(point) else cut)
		for index in sea.regions.size():
			if index == main: continue
			var start: Vector2i = sea.regions[index].cells[0]
			var target: Vector2i = sea.regions[main].cells[0]
			var best := 1.0e30
			for point: Vector2i in sea.regions[main].cells:
				var distance := start.distance_squared_to(point)
				if distance < best:
					best = distance
					target = point
			var route := channels.get_id_path(start, target)
			if route.is_empty() and config.version >= LIVING_WILDS_VERSION:
				# A lake sealed inside a homeland becomes meadow instead of
				# failing the whole world.
				for cell: Vector2i in sea.regions[index].cells:
					for dy in 2:
						for dx in 2:
							var corner := cell + Vector2i(dx, dy)
							var at := corner.y * (_map.width + 1) + corner.x
							if _map.terrain[at] == 16: _map.terrain[at] = _ground(corner, true)
				continue
			if route.is_empty():
				error = "Could not join the world's waterways without cutting into a homeland."
				return false
			for point: Vector2i in route:
				for dy in 2:
					for dx in 2: _map.terrain[(point.y + dy) * (_map.width + 1) + point.x + dx] = 16
		sea = _components(true)
	var land := _components(false)
	_land_labels = land.labels
	_land_regions = land.regions
	_sea_labels = sea.labels
	_sea_regions = sea.regions
	for y in range(1, _map.height - 1):
		for x in range(1, _map.width - 1): _route_grid.set_point_solid(Vector2i(x, y), not _walkable(Vector2i(x, y)))
	_port_routes.clear()
	for anchor: Vector2i in _anchors:
		if _land_labels[anchor.y * _map.width + anchor.x] < 0:
			error = "A homeland was lost while shaping the coast."
			return false
	for island: Dictionary in _reward_centers:
		if not island.get("outlying", false): continue
		var region := _region_at(Vector2i(island.point))
		if region >= 0: _outlying_regions[region] = true
	return true

func _weight_landscape_routes() -> void:
	# Roads gravitate to clear valley floors and only use causeways when
	# necessary. The weights shape placement, not the cost of hero movement.
	var wet_weight := 14.0 if not _basins.is_empty() else 5.0
	# Stock roads run along the lanes between the masses, so they wind
	# around the blocks instead of cutting across them.
	if config.version >= STOCK_LAYOUT_VERSION and _has_scenery() and not _stock_scenery_mix().is_empty(): _lane_mask = _cell_lanes()
	# Evil Dale: the dale is the only lane; everything else is cliff and wood.
	if not _dale.is_empty(): _lane_mask = _dale.duplicate()
	for y in range(1, _map.height - 1):
		for x in range(1, _map.width - 1):
			var point := Vector2i(x, y)
			var weight: float = [1.0, 1.22, 2.2][_landform(point)] if _walkable(point) else wet_weight
			if config.version >= REGIONAL_LANDSCAPES_VERSION:
				weight += 2.6 * _uplands[y * (_map.width + 1) + x]
			var wander := 0.21 * _noise(x, y, 15.0, 1091)
			# Stock routes run about 1.4 times the straight distance.
			if config.version >= STOCK_LAYOUT_VERSION: wander = 5.0 * pow(_noise(x, y, 11.0, 1093), 2.0) + 1.6 * _noise(x, y, 4.0, 1097)
			# Off the lanes a road would cut through a mass.
			if not _lane_mask.is_empty(): wander = 0.6 * _noise(x, y, 4.0, 1097) + (0.0 if _lane_mask[y * _map.width + x] != 0 else 20.0)
			_route_grid.set_point_weight_scale(point, weight + wander)

func _region_at(point: Vector2i) -> int:
	return int(_land_labels[point.y * _map.width + point.x]) if _inside(point) and _land_labels.size() == _map.width * _map.height else -1

func _make_ports() -> bool:
	_ports.clear()
	var candidates: Dictionary = {}
	for region: Dictionary in _land_regions:
		var choices: Array[Dictionary] = []
		for point: Vector2i in region.cells:
			if point.x < 2 or point.y < 2 or point.x > _map.width - 3 or point.y > _map.height - 3 or _reserved[point.y * _map.width + point.x] != 0: continue
			for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var water := point + direction
				if _sea_cell(water): choices.append({"land": point, "water": water})
		candidates[region.id] = choices
	var homes: Dictionary = {}
	for start: Dictionary in _starts:
		var region := _region_at(Vector2i(start.x, start.y))
		start.island = region
		homes[region] = true
		var chosen: Array[Vector2i] = []
		for number in 2:
			var best: Dictionary = {}
			var score := 1.0e30
			for candidate: Dictionary in candidates.get(region, []):
				var land: Vector2i = candidate.land
				if _reserved[land.y * _map.width + land.x] != 0: continue
				if not chosen.is_empty() and land.distance_to(chosen[0]) < maxf(6.0, _home_radius * 0.7): continue
				var cost := land.distance_squared_to(Vector2i(start.x, start.y))
				if cost < score:
					score = cost
					best = candidate
			if best.is_empty():
				error = "Could not create two accessible harbors for player %d." % int(start.player)
				return false
			chosen.append(best.land)
			_register_port(best.land, best.water, region, int(start.player))
	for region: Dictionary in _land_regions:
		if homes.has(region.id) or region.cells.size() < 36: continue
		var chosen: Array[Vector2i] = []
		for number in 2:
			var best: Dictionary = {}
			var score := -1.0
			for candidate: Dictionary in candidates.get(region.id, []):
				var land: Vector2i = candidate.land
				if _reserved[land.y * _map.width + land.x] != 0: continue
				var cost: float = land.distance_squared_to(chosen[0]) if not chosen.is_empty() else 1.0 / (1.0 + Vector2(land).distance_squared_to(region.center))
				if cost > score:
					score = cost
					best = candidate
			if best.is_empty(): break
			chosen.append(best.land)
			_register_port(best.land, best.water, int(region.id), 0)
		if chosen.is_empty():
			error = "A resource island has no usable landing coast."
			return false
	_publish_harbors()
	return true

func _publish_harbors() -> void:
	var payload := {"version": 1, "water_type": 16, "ports": _ports.duplicate(true)}
	_map.set_meta("first_naval", payload)
	var node := ELXml.child(_map.document, "first_naval")
	if node.is_empty():
		_map.document.children.append(_node("first_naval", {"data": JSON.stringify(payload, "", true)}))
	else:
		node.attrs.data = JSON.stringify(payload, "", true)

func _register_port(land: Vector2i, water: Vector2i, island: int, owner: int) -> void:
	var id := _ports.size()
	_ports.append({"id": id, "land": [land.x, land.y], "water": [water.x, water.y], "island": island, "owner": owner, "name": "Harbor %d" % (id + 1)})
	for point: Vector2i in [land, water]:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var at := point + Vector2i(dx, dy)
				if _inside(at): _reserved[at.y * _map.width + at.x] = 1
	_corridor[land.y * _map.width + land.x] = 1

## Version 16: the shore pieces' list ("first_decor"). Each entry names the
## second game's row, its centre in cell units and its turn in degrees
## (0 faces map north; the quay's seaward end and a ship's bow point that
## way). Every choice is a hash of the cell, never the layout's stream.
func _place_shore_decor() -> void:
	var w := _map.width
	var items: Array[Dictionary] = []
	_decor_claimed = PackedByteArray()
	_decor_claimed.resize(w * _map.height)
	_decor_taken = PackedByteArray()
	_decor_taken.resize(w * _map.height)
	var art := ELAdventureArt.new(_map)
	for item: Dictionary in _map.objects:
		var size := Vector2i.ONE if item.group in ["heroes", "np_heroes"] else Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
		for y in size.y:
			for x in size.x:
				if _inside(Vector2i(item.x + x, item.y + y)): _decor_taken[(item.y + y) * w + item.x + x] = 1
	# Quays stand beside the harbor, not on it: the hero waits on the
	# harbor's own land cell and the ship lies alongside.
	var ports: Array = _ports if config.naval else []
	for port: Dictionary in ports:
		_decor_claim(Vector2i(int(port.land[0]), int(port.land[1])), 0)
		_decor_claim(Vector2i(int(port.water[0]), int(port.water[1])), 0)
	for port: Dictionary in ports:
		var land := Vector2i(int(port.land[0]), int(port.land[1]))
		var water := Vector2i(int(port.water[0]), int(port.water[1]))
		var out := water - land
		var across := Vector2i(-out.y, out.x)
		var sides := [1, -1] if _hash(land.x, land.y, 1601) < 0.5 else [-1, 1]
		for side: int in sides:
			var beside: Vector2i = across * side
			# The quay reaches a cell onto the shore and three out to sea;
			# its landward end needs ground (a harbor's own water cell is a
			# shore cell), the rest water.
			if not (_decor_dry(land + beside) and _decor_wet(water + beside) and _decor_wet(water + out + beside) and _decor_wet(water + out * 2 + beside)): continue
			# Its deck is centred a cell out from the shoreline and 1.12
			# cells aside, clear of the hero on the harbor cell.
			items.append({"kind": "dock", "name": "Dock", "port": int(port.id), "side": side, "turn": _decor_turn(out),
				"x": (land.x + water.x) * 0.5 + out.x + beside.x * 1.12 + 0.5, "y": (land.y + water.y) * 0.5 + out.y + beside.y * 1.12 + 0.5})
			for cell: Vector2i in [land + beside, water + beside, water + out + beside, water + out * 2 + beside]: _decor_claim(cell, 0)
			# A homeland harbor keeps a ship moored off the quay's far side.
			if int(port.owner) > 0:
				for mooring: Vector2i in [water + out * 2 - beside * 2, water + out * 3 - beside * 2, water + out * 2 - beside * 3, water + out * 4 + beside]:
					if not _decor_open(mooring, 1): continue
					items.append({"kind": "ship", "name": "Ship_01", "port": int(port.id), "x": mooring.x + 0.5, "y": mooring.y + 0.5, "turn": _decor_turn(out)})
					_decor_claim(mooring, 1)
					break
			break
	for port: Dictionary in ports: _decor_claim(Vector2i(int(port.water[0]), int(port.water[1])), 6)
	# Wrecks lie in sheltered water near a shore, one per 2048 cells, at
	# least 14 cells apart, each with a little flotsam drifting beside it.
	var candidates: Array[Vector3] = []
	for y in range(4, _map.height - 4):
		for x in range(4, w - 4):
			var at := Vector2i(x, y)
			if not _decor_open(at, 1): continue
			var shore := 0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					if not _open_water(at + Vector2i(dx, dy)): shore += 1
			if shore >= 3: candidates.append(Vector3(_hash(x, y, 1603), x, y))
	candidates.sort()
	var wrecks: Array[Vector2i] = []
	var flotsam := ["WaterDust_01", "WaterDust_02", "WaterDust_03", "WaterDust_04", "Barrel"]
	for candidate: Vector3 in candidates:
		if wrecks.size() >= w * _map.height / 2048: break
		var at := Vector2i(int(candidate.y), int(candidate.z))
		if not _decor_open(at, 1) or wrecks.any(func(other: Vector2i) -> bool: return other.distance_squared_to(at) < 196): continue
		wrecks.append(at)
		items.append({"kind": "wreck", "name": "Ship_02" if _hash(at.x, at.y, 1605) < 0.5 else "Ship_03", "x": at.x + 0.5, "y": at.y + 0.5, "turn": int(_hash(at.x, at.y, 1607) * 360.0)})
		_decor_claim(at, 1)
		for index in 2:
			var drift := at + Vector2i(int(_hash(at.x, at.y, 1609 + index) * 5.0) - 2, int(_hash(at.x, at.y, 1611 + index) * 5.0) - 2)
			if not _decor_open(drift, 0): continue
			items.append({"kind": "flotsam", "name": flotsam[int(_hash(drift.x, drift.y, 1613) * flotsam.size()) % flotsam.size()], "x": drift.x + 0.5, "y": drift.y + 0.5, "turn": int(_hash(drift.x, drift.y, 1615) * 360.0)})
			_decor_claim(drift, 0)
	if _valued() and _has_scenery(): _shore_ice(items)
	var payload := {"version": 1, "items": items}
	_map.set_meta("first_decor", payload)
	_map.document.children.append(_node("first_decor", {"data": JSON.stringify(payload, "", true)}))
	report.shore_decor = items.size()

## Flat ice in the original missions sits on ice sheets or floats just
## off shore. Draw it like flotsam so heroes and ships can pass over it.
func _shore_ice(items: Array[Dictionary]) -> void:
	var rows := _profile.table("TerrObj")
	var shelves := ["BlueIce_1", "BlueIce_2", "BlueIce_3", "BlueIce_8", "BlueIce_9", "BlueIce_10"]
	var floes := ["BlueIce_5", "BlueIce_6", "BlueIce_7"]
	for y in range(1, _map.height - 1):
		for x in range(1, _map.width - 1):
			var kind := _map.tile(x, y)
			if kind != 18 and kind != ELFirstNaval.WATER: continue
			var water := kind == ELFirstNaval.WATER
			if _hash(x, y, 8741) > (0.19 if water else 0.165) or not _ice_space(x, y): continue
			if water:
				if not _open_water(Vector2i(x, y)) or not _icy_shore(x, y): continue
			elif not _ice_sheet(x, y): continue
			var at := Vector2(x + 0.5, y + 0.5)
			var turn := int(_hash(x, y, 8747) * 4.0) % 4
			var choices := floes if water else shelves
			var name: String = choices[int(_hash(x, y, 8743) * choices.size()) % choices.size()]
			if not water and _hash(x, y, 8753) < 0.33 and rows.has("BlueIce_4"):
				# The long slab covers two neighboring squares.
				var next := Vector2i.RIGHT if turn % 2 == 0 else Vector2i.DOWN
				if _ice_space(x + next.x, y + next.y) and _ice_sheet(x + next.x, y + next.y):
					name = "BlueIce_4"
					at += Vector2(next) * 0.5
					_decor_claim(Vector2i(x, y) + next, 0)
			if not rows.has(name) or not _model(rows[name]): continue
			items.append({"kind": "ice", "name": name, "x": at.x, "y": at.y, "turn": turn * 90})

func _ice_space(x: int, y: int) -> bool:
	var cell := y * _map.width + x
	return _decor_taken[cell] == 0 and _decor_claimed[cell] == 0 and _map.roads[cell] == 0

func _ice_sheet(x: int, y: int) -> bool:
	return _map.tile(x, y) == 18 and _map.tile(x + 1, y) == 18 and _map.tile(x, y + 1) == 18 and _map.tile(x + 1, y + 1) == 18

func _icy_shore(x: int, y: int) -> bool:
	for dy in range(-1, 3):
		for dx in range(-1, 3):
			if _map.tile(x + dx, y + dy) == 18: return true
	return false

## Version 16 shore pieces: free land or shore for a quay's landward end.
func _decor_dry(at: Vector2i) -> bool:
	if not _inside(at) or _open_water(at): return false
	var index := at.y * _map.width + at.x
	return _decor_taken[index] == 0 and _map.roads[index] == 0 and _decor_claimed[index] == 0

## Version 16 shore pieces: an unclaimed sea or shore cell.
func _decor_wet(at: Vector2i) -> bool:
	return _inside(at) and ELFirstNaval.is_water(_map, at) and _decor_claimed[at.y * _map.width + at.x] == 0

## Version 16 shore pieces: open, unclaimed water `radius` cells round `at`.
func _decor_open(at: Vector2i, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var cell := at + Vector2i(dx, dy)
			if cell.x < 1 or cell.y < 1 or cell.x >= _map.width - 1 or cell.y >= _map.height - 1: return false
			if not _open_water(cell) or _decor_claimed[cell.y * _map.width + cell.x] != 0: return false
	return true

func _decor_claim(at: Vector2i, radius: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var cell := at + Vector2i(dx, dy)
			if _inside(cell): _decor_claimed[cell.y * _map.width + cell.x] = 1

## A map direction as the shore list's turn: degrees clockwise from north.
static func _decor_turn(direction: Vector2i) -> int:
	return posmod(roundi(rad_to_deg(atan2(float(direction.x), float(direction.y)))), 360)

## Every corner of the cell is water: a hull or a quay's seaward end lies
## wholly in the sea there.
func _open_water(at: Vector2i) -> bool:
	if not _inside(at): return false
	for corner: Vector2i in [at, at + Vector2i.RIGHT, at + Vector2i.ONE, at + Vector2i.DOWN]:
		if _map.tile(corner.x, corner.y) != ELFirstNaval.WATER: return false
	return true

func _region_root(region: int) -> Vector2i:
	if region < 0 or region >= _land_regions.size(): return NO_SPOT
	var best := NO_SPOT
	var distance := 1.0e30
	for point: Vector2i in _land_regions[region].cells:
		if _occupied[point.y * _map.width + point.x] != 0: continue
		var cost := Vector2(point).distance_squared_to(_land_regions[region].center)
		if cost < distance:
			distance = cost
			best = point
	return best

func _served_island(region: int) -> bool:
	if not config.naval: return true
	for port: Dictionary in _ports:
		if int(port.island) == region: return true
	return false

func _populate_islands() -> void:
	var homes := {}
	for start: Dictionary in _starts: homes[int(start.island)] = true
	var placed_regions := {}
	for port: Dictionary in _ports:
		var region := int(port.island)
		if homes.has(region) or placed_regions.has(region) or _outlying_regions.has(region): continue
		placed_regions[region] = true
		var center: Vector2 = _land_regions[region].center
		var source := _region_root(region)
		if source == NO_SPOT: continue
		var mines := 2 if config.resources == "scarce" else 3
		if config.version >= GUARDED_PRIZES_VERSION: mines = 2 if config.resources == "rich" else 1
		for index in mines:
			var kind: String = ["Stone", "Diamond", "Lotus"][index]
			# One neutral island in four holds frozen fire, the rest gems.
			if _valued(): kind = ["Stone", "Diamond", "Ruby", "Sapphire", "Emerald"][(placed_regions.size() - 1 + index * 2) % 5]
			var row: Dictionary = _catalog.mines[kind]
			var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
			var pos := _find_spot(Vector2i(center) + Vector2i(index * 3 - 3, 1), size, 12, -1, true, true,
				false, -1, _site_gap())
			if pos == NO_SPOT or _region_at(pos) != region: continue
			var item := _place("mines", str(row.Name), pos, row, 0, _colors[index % _colors.size()], [_node("level", {}, "0")])
			_clear_footprint(pos, size)
			_connect_site(source, item, size, config.version < PLACEMENT_VERSION, config.version < PLACEMENT_VERSION)
			_important.append(int(item.permanent_id) - 1)
			if config.guards != "none": _add_guard(pos - Vector2i(2, 1), index % _colors.size(), 4 + index, item, size)
		if config.version < GUARDED_PRIZES_VERSION:
			_add_pickup(Vector2i(center) + Vector2i(1, -2), -1, 25 if config.resources != "scarce" else 12)

## Set the coordinate nearest the edge and keep the offset along it.
func _edge_home(direction: Vector2, at: Vector2) -> Vector2:
	if absf(direction.x) > absf(direction.y):
		at.x = CASTLE_INSET if direction.x < 0 else _map.width - CASTLE_INSET
	else:
		at.y = CASTLE_INSET if direction.y < 0 else _map.height - CASTLE_INSET
	return at

## Go only as far toward the outer coast as the island permits. Keep
## the whole castle and a walkable rim on its original landmass.
func _coastal_castles() -> void:
	var center := Vector2(_map.width, _map.height) * 0.5
	var bounds := Rect2i(1, 1, _map.width - 2, _map.height - 2)
	for home in _anchors.size():
		var origin := _anchors[home]
		var region := _region_at(origin)
		if region < 0: continue
		var outward := Vector2(origin) - center
		var goal := _edge_home(outward, center + outward * 1.34)
		var direction := Vector2(origin).direction_to(goal)
		var size: Vector2i = ELAdventureGrid.footprint(_catalog.castles[_colors[home]], 0).size
		for step in range(ceili(Vector2(origin).distance_to(goal)), 0, -1):
			var spot := Vector2i((Vector2(origin) + direction * step).round())
			var area := Rect2i(spot - size / 2, size).grow(1)
			if not bounds.encloses(area) or not _on_landmass(area, region): continue
			_anchors[home] = spot
			break

func _on_landmass(area: Rect2i, region: int) -> bool:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if _land_labels[y * _map.width + x] != region: return false
	return true

func _make_players() -> bool:
	var center := Vector2(_map.width, _map.height) * 0.5
	for index in int(config.players):
		var color := _colors[index]
		var player := index + 1
		var treasury: int = {"scarce": 8, "normal": 20, "rich": 50}[config.starting_resources]
		var health := int(config.castle_health)
		var balances := {}
		for kind: String in ELResources.ORIGINAL: balances[kind] = str(treasury if kind in ["Root", "Lotus"] else maxi(2, int(treasury) / 2))
		var relations: Array = []
		for rival in int(config.players): relations.append(_node("opponent", {"id": str(rival + 1), "relations": "255" if rival == index else "0"}))
		var global: Array = []
		for code: String in _keys(_profile.table("GlobalSpells")):
			var row: Dictionary = _profile.table("GlobalSpells")[code]
			if row.get("Color", "Colorless") in [color, "Colorless"] and (code == SUMMONS[color] or code in [ELGlobalSpells.DEFENDER, ELGlobalSpells.WARRIOR] or ELGlobalSpells.RITUALS.has(code)):
				global.append(_node("spell", {"code": code}))
		var node := _node("player", {"id": str(player), "health": str(health), "blazon": str(index), "blazon_color": str(index)}, "", [
			_node("color", {}, color), _node("name", {}, "Commander %d" % player), _node("start_resources", balances),
			_node("diplomacy", {}, "", relations), _node("global_spells", {}, "", global)])
		_map.players.append(node)
		var row: Dictionary = _catalog.castles[color]
		var inward := (center - Vector2(_anchors[index])).normalized()
		# Face the recruitment row toward the interior. All approach and
		# clearing checks use this same quarter turn.
		var facing := 0
		if _valued() and _scenario.is_empty():
			if absf(inward.x) > absf(inward.y): facing = 12 if inward.x > 0 else 4
			elif inward.y > 0: facing = 8
		var size: Vector2i = ELAdventureGrid.footprint(row, facing).size
		var castle_at := _anchors[index] - size / 2
		var castle := _place("buildings", "MainTower", castle_at, row, player, color, [_node("level", {}, "0")], {"mana_income": "50"}, facing)
		var expected := Vector2i((Vector2(_anchors[index]) + inward * (maxi(size.x, size.y) * 0.5 + 3.0)).round())
		_spot_room = false
		var hero_at := _find_spot(expected, Vector2i.ONE, 6, index, false, false)
		_spot_room = true
		if hero_at == NO_SPOT:
			error = "Could not place a hero beside castle %d." % player
			return false
		var heroes: Array = _catalog.heroes[color]
		var hero_name: String = heroes[_next(heroes.size())]
		# Snowflake Maze: the rival lords bring Santa Claus and Father Frost.
		if _scenario == ELRestoredMissions.SNOWFLAKE_MAZE and index >= 1:
			hero_name = ELRestoredMissions.TOURNEY_HEROES[index - 1]
			if not _profile.table("HeroTemplates").has(hero_name):
				error = "The installed game has no %s hero for the Snowflake Maze." % hero_name
				return false
		var hero := _place("heroes", hero_name, hero_at, _profile.table("HeroTemplates")[hero_name], player, color)
		_paint_disk(hero_at, 4, false)
		if config.version >= STOCK_LAYOUT_VERSION:
			# Stock castles open onto a clear approach: in 99 of 114 stock
			# castles no site or creature stands within eight rows of the
			# wall opposite the recruits' row (side 2). The castle model's
			# stairs face the next side (3), which the camera shows as the
			# front, so both stay clear.
			for side: int in [2, 3]:
				for cell: Vector2i in _castle_front(castle, size, CASTLE_APRON, side):
					if _inside(cell): _gate_apron[cell.y * _map.width + cell.x] = 1
			# The four rows on those sides are the nearest, with three along
			# the recruits' row and five behind the walls, which the tall
			# castle model overhangs from the camera.
			var near := _castle_front(castle, size, 4, 2)
			near.append_array(_castle_front(castle, size, 4, 3))
			near.append_array(_castle_front(castle, size, 3, 0))
			near.append_array(_castle_front(castle, size, 5, 1))
			for cell: Vector2i in near:
				if _inside(cell): _gate_apron[cell.y * _map.width + cell.x] = 2
			if _valued():
				if not _lane_mask.is_empty() and config.guards != "none": _mark_home_ring(castle, size)
				if _approach.is_empty(): _approach.resize(_map.width * _map.height)
				for side: int in [2, 3]:
					for cell: Vector2i in _approach_cells(castle, size, side):
						if _inside(cell): _approach[_index(cell)] = 1
		_starts.append({"player": player, "color": color, "x": hero_at.x, "y": hero_at.y, "hero": [hero_at.x, hero_at.y],
			"castle": [castle_at.x, castle_at.y], "hero_id": int(hero.permanent_id) - 1, "castle_id": int(castle.permanent_id) - 1, "sites": []})
	return true

func _make_routes() -> void:
	if config.naval:
		for port: Dictionary in _ports:
			var land := Vector2i(port.land[0], port.land[1])
			var source := _region_root(int(port.island))
			if int(port.owner) > 0:
				var start: Dictionary = _starts[int(port.owner) - 1]
				source = Vector2i(start.x, start.y)
			if source != NO_SPOT: _connect(source, land, 1, true, int(port.owner) > 0)
		if castle_roads(config):
			# The next player in turn order may live on a different island.
			var last := {}
			for start: Dictionary in _starts:
				var home := Vector2i(start.x, start.y)
				if last.has(start.island): _connect(last[start.island], home, 1, true, true)
				last[start.island] = home
			return
		for index in _starts.size():
			var first := Vector2i(_starts[index].x, _starts[index].y)
			var next: Dictionary = _starts[(index + 1) % _starts.size()]
			var second := Vector2i(next.x, next.y)
			if _region_at(first) == _region_at(second): _connect(first, second, 1, true, true)
		return
	var hub := Vector2i(_map.width / 2, _map.height / 2)
	_paint_disk(hub, 7, false)
	for index in _starts.size():
		var start := Vector2i(_starts[index].x, _starts[index].y)
		_connect(start, hub, 2, true, true)
		# The road to the hub already joins every castle. Only alternate
		# pairs need a second way around the edge.
		if _valued() and (_starts.size() <= 2 or index % 2 != 0): continue
		if config.layout not in ["crossroads", "archipelago", "inland_sea", "peninsulas"]:
			var next: Dictionary = _starts[(index + 1) % _starts.size()]
			_connect(start, Vector2i(next.x, next.y), 2, true, true)

## Test actual building edges. The row between two sites is also the
## space a hero needs to approach either of them.
func _crowded_sites() -> bool:
	var art := ELAdventureArt.new(_map)
	var bodies: Array[Rect2i] = []
	var close := {}
	for item: Dictionary in _map.objects:
		if item.group not in ["mines", "mana_nodes", "laboratories", "factories", "global_spells", "artefacts"]: continue
		var shape := ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation))
		var body := Rect2i(Vector2i(item.x, item.y), shape.size)
		var room := body.grow(2)
		for index in bodies.size():
			if room.intersects(bodies[index]):
				close[index] = true
				close[bodies.size()] = true
		bodies.append(body)
	return close.size() * 4 > bodies.size()

func _make_frontier_forts() -> void:
	# Empty forts belong on the marches. Leave an open lane beside their
	# footprint so the player can decide whether to stop and garrison them.
	var rows := {}
	for color: String in ["Red", "Black"]:
		var row := ELForts.definition(_profile, {"fort_color": color}, 0)
		if _model(row): rows[color] = row
	if rows.is_empty(): return
	var forts: Array[Vector2i] = []
	var center := Vector2(_map.width, _map.height) * 0.5
	for index in _starts.size():
		var origin := Vector2i(_starts[index].x, _starts[index].y)
		var region := _region_at(origin)
		var desired := Vector2i(Vector2(origin).lerp(center, 0.63))
		var color: String = rows.keys()[index % rows.size()]
		var row: Dictionary = rows[color]
		var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
		var candidates: Array[Vector2i] = []
		for point: Vector2i in _trunk_points:
			if config.naval and _region_at(point) != region: continue
			if _starts.any(func(start: Dictionary) -> bool:
				return point.distance_squared_to(Vector2i(start.x, start.y)) < (81 if config.naval else 169)
			): continue
			if forts.any(func(at: Vector2i) -> bool: return at.distance_squared_to(point) < 15 * 15): continue
			candidates.append(point)
		candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.distance_squared_to(desired) < b.distance_squared_to(desired)
		)
		for point: Vector2i in candidates:
			var pos := _find_spot(point - size / 2, size, 4, -1, true, true, true, region)
			if pos == NO_SPOT or (_compact_homes and not _room_around(pos, size)): continue
			var approach := _expedition_trail(Rect2i(pos, size))
			var item := _place("forts", "Fort", pos, row, 0, color)
			_important.append(int(item.permanent_id) - 1)
			_protect_route(approach, _exploration_access, true)
			# About half the original forts have a spur from the main road.
			if _valued() and config.roads and _hash(pos.x, pos.y, 8407) < 0.6:
				_connect_site(point, item, size, true, false)
			forts.append(point)
			break

## Version 18: on a crowded map, where a castle's nearest rival is less than
## 40 cells away, its home's layout shrinks and draws back behind the castle,
## so two homes' fight-free land does not run together. Returns the scale
## and the cells drawn back; (1, 0) elsewhere.
func _home_fit(index: int) -> Vector2:
	if not _valued(): return Vector2(1, 0)
	var origin := Vector2(_starts[index].x, _starts[index].y)
	var nearest := INF
	for other in _starts.size():
		if other != index: nearest = minf(nearest, origin.distance_to(Vector2(_starts[other].x, _starts[other].y)))
	if nearest >= 40.0: return Vector2(1, 0)
	return Vector2(maxf(0.6, nearest / 40.0), (40.0 - nearest) * 0.4)

func _make_homelands() -> bool:
	if not _ring_mask.is_empty() and _no_rings: _drop_rings()
	var center := Vector2(_map.width, _map.height) * 0.5
	for index in _starts.size():
		var start: Dictionary = _starts[index]
		var origin := Vector2(start.x, start.y)
		var inward := (center - origin).normalized()
		var side := Vector2(-inward.y, inward.x)
		var color: String = start.color
		var fit := _home_fit(index)
		# Even compact homes need some space between the piles and the
		# economy so a guard can hold the exit without blocking a pile.
		var push := HOME_RING_PUSH if _valued() and not _ring_mask.is_empty() else 0.0
		var fit_point := func(offset: Vector2) -> Vector2: return origin + (offset + offset.normalized() * push) * fit.x - inward * fit.y
		var entries: Array = [
			{"group": "mana_nodes", "name": "ManaNode", "row": _profile.table("ManaNodes")["ManaNode." + color], "forward": 1, "side": 6},
			{"group": "mines", "name": _catalog.mines.Root.Name, "row": _catalog.mines.Root, "forward": 0, "side": -7},
			{"group": "mines", "name": _catalog.mines.Lotus.Name, "row": _catalog.mines.Lotus, "forward": 6, "side": -8},
			{"group": "mines", "name": _catalog.mines[GEMS[color]].Name, "row": _catalog.mines[GEMS[color]], "forward": 12, "side": -7},
			{"group": "factories", "name": _catalog.shops[color].IngredientShop.Name, "row": _catalog.shops[color].IngredientShop, "forward": 6, "side": 6},
			{"group": "laboratories", "name": _catalog.shops[color].CreatureShop.Name, "row": _catalog.shops[color].CreatureShop, "forward": 10, "side": 8},
			{"group": "laboratories", "name": _catalog.shops[color].SpellShop.Name, "row": _catalog.shops[color].SpellShop, "forward": -5, "side": 6},
		]
		if config.version >= RELIEF_VERSION and (_map.width >= 96 or config.version >= PLACEMENT_VERSION):
			var bias := signf(_hash(index, _map.width, 1927) - 0.5)
			var trade_bank := side * bias
			for entry: Dictionary in entries:
				var habitat := str(entry.group)
				if habitat == "mines":
					if entry.name == _catalog.mines.Root.Name: habitat = "woods"
					elif entry.name == _catalog.mines.Lotus.Name: habitat = "bank"
					else: habitat = "ridge"
				var place: Vector2 = fit_point.call(inward * float(entry.forward) + side * float(entry.side))
				if habitat in ["factories", "laboratories"]:
					# Shops follow the same lane into town. Extraction sites
					# spread into the places that produce their resources.
					place = fit_point.call(inward * float(entry.forward) * 0.68 + trade_bank * (5.0 + (_hash(index, int(entry.forward), 893) - 0.5) * 3.0))
				entry.desired = _habitat_anchor(Vector2i(place.round()), habitat)
		var portal := NO_SPOT
		for entry: Dictionary in entries:
			var desired := Vector2i((fit_point.call(inward * float(entry.forward) + side * float(entry.side)) as Vector2).round())
			desired = entry.get("desired", desired)
			if config.version >= SCENERY_BUDGET_VERSION and entry.group == "laboratories" and portal != NO_SPOT:
				# Use the actual portal. Its intended position may already
				# have gone to a mine, especially on a narrow coast.
				desired = portal + Vector2i(Vector2(desired - portal).limit_length(6.0).round())
				_shop_walk = _portal_routes(_navigation_objects(false), _scenery_land(0))
			var size: Vector2i = ELAdventureGrid.footprint(entry.row, 0).size
			_apron_level = 0 if _economy_apron else 2
			var position := _find_spot(desired, size, 16, index, false, true)
			if position == NO_SPOT and config.version >= STOCK_LAYOUT_VERSION and not _economy_apron:
				# A crowded homeland: let the site touch a planned route, then
				# look farther across the same homeland.
				position = _find_spot(desired, size, 16, index, false, false)
				if position == NO_SPOT: position = _find_spot(Vector2i(origin), size, 24, index, false, false)
			if position == NO_SPOT and _valued() and not _ring_keep.is_empty():
				_ring_loose = true
				position = _find_spot(desired, size, 16, index, false, false)
				if position == NO_SPOT: position = _find_spot(Vector2i(origin), size, 24, index, false, false)
				_ring_loose = false
			_shop_walk = null
			_apron_level = 0
			if position == NO_SPOT:
				_economy_crowded = _economy_apron and config.version >= STOCK_LAYOUT_VERSION
				error = "Could not fit a complete starting economy for player %d. Try a larger map." % int(start.player)
				return false
			var children: Array = [_node("level", {}, "0")]
			if entry.group == "laboratories": children.append_array(_shop_stock(entry.row.Type))
			var item := _place(entry.group, str(entry.name), position, entry.row, 0, color, children)
			if entry.group == "factories": portal = position
			start.sites.append(int(item.permanent_id) - 1)
			_important.append(int(item.permanent_id) - 1)
			_clear_footprint(position, size)
			_connect_site(Vector2i(start.x, start.y), item, size, config.version < PLACEMENT_VERSION or entry.group != "mines")
		if _valued():
			# The opening cache, as a pile each of the home's own resources.
			var cache: int = {"scarce": 14, "normal": 30, "rich": 60}[config.resources]
			# They stay free like the opening sites; the report lists them.
			start.cache = []
			# Inside the castle's ring of woods, beside the near rows.
			_apron_level = 0
			_ring_only = not _ring_inside.is_empty()
			# Vary each pile's position along the clearing and sometimes
			# put the gem on the opposite side of the approach.
			var bank := -1.0 if _hash(start.x, start.y, 10007) < 0.5 else 1.0
			for kind: String in ["Root", "Lotus", GEMS[color]]:
				var slot: int = start.cache.size()
				var step := 1.0 + 3.0 * _hash(start.x, start.y, 10009 + slot)
				var spread := 1.5 + 3.5 * _hash(start.x, start.y, 10037 + slot)
				if slot == 2 and _hash(start.x, start.y, 10061) < 0.4: spread *= -1.0
				var aim := Vector2i((origin + inward * step + side * spread * bank).round())
				var quantity := cache if kind in ["Root", "Lotus"] else cache / 3
				var pile := _add_pile(aim, index, kind, quantity, 12, false, -1, 2, true)
				if pile < 0 and _ring_only:
					_ring_only = false
					pile = _add_pile(aim, index, kind, quantity, 12, false, -1, 2, true)
					_ring_only = true
				if pile >= 0: start.cache.append(pile)
			_ring_only = false
			if start.cache.size() != 3:
				error = "Not enough room for the three starting piles."
				return false
			continue
		for number in (1 if config.version >= GUARDED_PRIZES_VERSION else 3):
			var desired := Vector2i((origin + inward * (4 + number * 4) - side * 3).round())
			var amount := 15 if config.resources == "normal" else (7 if config.resources == "scarce" else 30)
			_add_pickup(desired, index, amount * (2 if config.version >= GUARDED_PRIZES_VERSION else 1))
	return true

func _habitat_anchor(desired: Vector2i, habitat: String) -> Vector2i:
	var best := desired
	var score := -INF
	for y in range(desired.y - 4, desired.y + 5):
		for x in range(desired.x - 4, desired.x + 5):
			var at := Vector2i(x, y)
			if not _walkable(at): continue
			var index := y * (_map.width + 1) + x
			var habitat_score := 1.0 - _rock[index]
			match habitat:
				"woods": habitat_score = _canopy[index]
				"bank": habitat_score = 1.0 - smoothstep(2.0, 11.0, float(_shore[index]))
				"ridge": habitat_score = _rock[index]
			var priority := habitat_score * 11.0 - desired.distance_squared_to(at) * 0.38
			if priority <= score: continue
			score = priority
			best = at
	return best

func _shop_stock(type: String) -> Array:
	if _shop_stocks.has(type) and config.version < STOCK_LAYOUT_VERSION: return _shop_stocks[type].duplicate(true)
	var nodes: Array = []
	var family := "Creature" if type == "CreatureShop" else "Spell"
	# Version 13: every shop draws its own stock, the cards other shops of
	# its kind sell least first, so no two shops on a map are alike.
	var sold: Dictionary = _shop_stocks.get("sold", {})
	for tier in 3:
		var children: Array = []
		for color: String in COLORS:
			var choices: Array = _catalog.spells[color][family][tier].duplicate()
			_shuffle(choices)
			if config.version >= STOCK_LAYOUT_VERSION:
				var order := {}
				for index in choices.size(): order[choices[index]] = index
				choices.sort_custom(func(a: String, b: String) -> bool:
					var used_a := int(sold.get(a, 0))
					var used_b := int(sold.get(b, 0))
					return used_a < used_b if used_a != used_b else int(order[a]) < int(order[b]))
				for code: String in choices.slice(0, 6): sold[code] = int(sold.get(code, 0)) + 1
			for code: String in choices.slice(0, 6): children.append(_node("spell", {}, code))
		if not children.is_empty(): nodes.append(_node("spells", {"level": str(tier + 1)}, "", children))
	_shop_stocks[type] = nodes
	if config.version >= STOCK_LAYOUT_VERSION: _shop_stocks.sold = sold
	return nodes.duplicate(true)

func _make_frontiers() -> bool:
	var center := Vector2(_map.width, _map.height) * 0.5
	# Each commander gets the same two recruitment upgrades in the frontier;
	# optional extra castle spells make exploration useful after the opening.
	for index in _starts.size():
		var start: Dictionary = _starts[index]
		var home := Vector2(start.x, start.y)
		var inward := (center - home).normalized()
		var side := Vector2(-inward.y, inward.x)
		start.rewards = []
		for tier in 2:
			var code: String = str(SUMMONS[start.color]).left(2) + ("CH" if tier == 0 else "HR")
			var desired := Vector2i(home.lerp(center, 0.48 + tier * 0.3) + side * (8 if tier == 0 else -5))
			var recruit_rank := -1
			if config.version >= WILDERNESS_VERSION:
				recruit_rank = tier
				desired = Vector2i((home + inward * 9.0 + side * 5.0).round()) if tier == 0 else Vector2i((home + inward * 17.0 - side * 11.0).round())
				var fit := _home_fit(index)
				if fit.x < 1.0:
					var offset := Vector2(desired) - home
					desired = Vector2i((home + offset * fit.x - inward * fit.y).round())
				_scroll_fit = fit.x
			var placed := _add_scroll(desired, index, code, tier + 2, recruit_rank)
			if placed < 0 and not _ring_keep.is_empty():
				# Version 18: a cramped home's scroll may take its clearing.
				_ring_loose = true
				placed = _add_scroll(desired, index, code, tier + 2, recruit_rank)
				_ring_loose = false
			_scroll_fit = 1.0
			if placed < 0:
				error = "Could not place a recruitment scroll for player %d. Try a larger map." % int(start.player)
				return false
			start.rewards.append(placed)
		if config.version < PLACEMENT_VERSION:
			var pool := _frontier_spells(start.color)
			if not pool.is_empty(): _add_scroll(Vector2i(home.lerp(center, 0.65) + side * 10), index, pool[_next(pool.size())], 3)

	if _valued():
		# What each home's frontier holds, for the checks.
		report.frontier = []
		for home in _starts.size(): report.frontier.append([])
		_make_contested_sites()
		if not report.frontier[0].has("ether source"):
			error = "Not enough ground for each home to have a neutral ether source."
			return false
		_make_frontier_mines()
		return true
	var abundance := ECONOMIES.find(config.resources)
	var per_player := 2 + abundance * 2 + maxi(0, (_map.width - 64) / 32)
	if config.version >= GUARDED_PRIZES_VERSION: per_player = 1 + abundance + maxi(0, (_map.width - 96) / 48)
	# Stock maps carry about 2.3 mines per thousand land tiles.
	if config.version >= STOCK_LAYOUT_VERSION: per_player = 2 + abundance + maxi(0, (_map.width - 64) / 32)
	for index in _starts.size():
		var start: Dictionary = _starts[index]
		var home := Vector2(start.x, start.y)
		var forward := (center - home).normalized()
		var side := Vector2(-forward.y, forward.x)
		for number in per_player:
			var fraction := 0.45 + float(number % 3) * 0.15
			var desired := Vector2i((home.lerp(center, fraction) + side * ((_next(13) - 6) + (8 if number % 2 == 0 else -8))).round())
			var kind: String = ELResources.ORIGINAL[(number + index + 2) % ELResources.ORIGINAL.size()]
			if number == 0: kind = "Stone"
			if config.version >= PLACEMENT_VERSION:
				var habitat := "woods" if kind == "Root" else ("bank" if kind == "Lotus" else "ridge")
				desired = _habitat_anchor(desired, habitat)
			var row: Dictionary = _catalog.mines[kind]
			var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
			var pos := _find_spot(desired, size, 14, -1, config.version >= PLACEMENT_VERSION, true,
				false, -1, _site_gap())
			if pos == NO_SPOT: continue
			var item := _place("mines", str(row.Name), pos, row, 0, start.color, [_node("level", {}, "0")])
			_clear_footprint(pos, size)
			_connect_site(Vector2i(start.x, start.y), item, size, config.version < PLACEMENT_VERSION, config.version < PLACEMENT_VERSION)
			_important.append(int(item.permanent_id) - 1)
			if config.guards != "none": _add_guard(Vector2i((Vector2(pos) - forward * 2).round()), index, 1 + number / 2, item, size)
			var supply_at := pos + size + Vector2i(2, 2)
			var amount := 10 + abundance * 10
			if config.version < FRONTIERS_VERSION:
				_add_pickup(supply_at, -1, amount)
			elif config.version < GUARDED_PRIZES_VERSION or config.version >= STOCK_LAYOUT_VERSION or number % 2 == 0:
				_frontier_supplies.append({"mine": int(item.permanent_id) - 1, "fallback": supply_at, "amount": amount})
		# Optional adventure rewards use genuine installed artifact rows.
		if config.version < PLACEMENT_VERSION and not _catalog.artifacts.is_empty():
			var name: String = _catalog.artifacts[_next(_catalog.artifacts.size())]
			var row: Dictionary = _profile.table("Artefacts")[name]
			var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
			var pos := _find_spot(Vector2i(home.lerp(center, 0.7)), size, 12, -1, false, true)
			if pos != NO_SPOT:
				var item := _place("artefacts", name, pos, row)
				_clear_footprint(pos, size)
				_connect_site(Vector2i(start.x, start.y), item, size)
				_important.append(int(item.permanent_id) - 1)
				if config.guards != "none": _add_guard(pos - Vector2i(2, 1), index, 4, item, size)
		if config.guards != "none" and config.version < GUARD_POSTS_VERSION:
			for number in (2 if config.guards == "normal" else 3):
				_add_guard(Vector2i(home.lerp(center, 0.6 + number * 0.1) + side * (5 + number * 3)), index, 2 + number)


	return true

## Version 18 rules: sites are placed and guarded by what they are worth.
func _valued() -> bool:
	return config.version >= SITE_VALUES_VERSION

## In earlier recipes Minimal meant no blocking scenery or zone gates.
func _has_scenery() -> bool:
	return config.scenery > 0 or config.version >= SCENERY_BUDGET_VERSION

## Profiles without the stock trees and small fillers have no lane network
## to close. Use the site and pass guards on that open ground.
func _has_zone_woods() -> bool:
	return _has_scenery() and (config.version < SCENERY_BUDGET_VERSION or not _lane_mask.is_empty())

## Land steps from each home along the cheapest way, with the ground off the
## planned lanes three times as dear: the walk once the woods have grown. A
## straight line says little about it, since the lanes wind.
func _measure_homes() -> void:
	if _last_home_site == _next_id and not _home_steps.is_empty(): return
	_last_home_site = _next_id
	_home_steps.clear()
	_home_back.clear()
	var w := _map.width
	var h := _map.height
	var area := w * h
	var dry := PackedByteArray()
	dry.resize(area)
	for y in h:
		for x in w:
			var cell := y * w + x
			if _occupied[cell] == 0 and _walkable(Vector2i(x, y)):
				dry[cell] = 1 if _lane_mask.is_empty() or _lane_mask[cell] != 0 or _corridor[cell] != 0 else 3
				# Share an existing crossing. Even a reserved tile costs a
				# little more so walks cross the woods instead of following them.
				if not _ring_mask.is_empty() and _ring_mask[cell] != 0:
					dry[cell] += 4 if _reserved_route(cell) else 16
	# A road or a reserved walk along a shop wall gives access
	# around its guard. Prefer going one cell farther out.
	for front: Rect2i in _shop_rims:
		for y in range(front.position.y, front.end.y):
			for x in range(front.position.x, front.end.x):
				var i := y * w + x
				if dry[i] != 0: dry[i] += 5
	# Keep the original direction order: it decides the first route
	# among equally cheap walks. Check row wraps only for new cells.
	var deltas := PackedInt32Array()
	for direction: Vector2i in ELInterception.DIRECTIONS:
		deltas.append(direction.y * w + direction.x)
	var ring := not _ring_mask.is_empty()
	var naval: bool = config.naval
	for start: Dictionary in _starts:
		var steps := PackedInt32Array()
		steps.resize(area)
		steps.fill(-1)
		var back := PackedInt32Array()
		back.resize(area)
		back.fill(-1)
		# Entering a cell costs the same from every direction. With
		# buckets in increasing order the first route found is cheapest.
		var origin := _index(Vector2i(start.x, start.y))
		steps[origin] = 0
		var buckets: Array[PackedInt32Array] = [PackedInt32Array([origin])]
		var cost := 0
		while cost < buckets.size():
			for offset: int in buckets[cost]:
				var x := offset % w
				for delta: int in deltas:
					var cell := offset + delta
					if cell < 0 or cell >= area or steps[cell] >= 0 or dry[cell] == 0: continue
					var dx := cell % w - x
					if absi(dx) > 1: continue
					# A diagonal reserves side cells too. Several diagonal
					# trails can turn one gap into a wide unguardable clearing.
					if dx != 0 and dx != delta: # neither vertical nor horizontal
						if ring and (_ring_mask[offset] != 0 or _ring_mask[cell] != 0): continue
						if naval and (dry[offset + dx] == 0 or dry[cell - dx] == 0): continue
					var total := cost + dry[cell]
					steps[cell] = steps[offset] + 1
					back[cell] = offset
					while buckets.size() <= total: buckets.append(PackedInt32Array())
					buckets[total].append(cell)
			cost += 1
		_home_steps.append(steps)
		_home_back.append(back)

## A home's own land: the cells no other home has a shorter walk to.
func _nearest_home(home: int, offset: int) -> bool:
	var steps := _home_steps[home][offset]
	if steps < 0: return false
	for other in _home_steps.size():
		if other != home and _home_steps[other][offset] >= 0 and _home_steps[other][offset] < steps: return false
	return true

## A place for a frontier site on a home's own land, as near as possible to
## `reach` land steps from its castle and, among those, toward the wish's
## `desired` cell. Crowded islands let a site stand closer to the castle and
## to other sites.
func _frontier_spot(home: int, wish: Dictionary, reach: int, kind: FrontierSite) -> Vector2i:
	for room: Array in [[13, _site_gap()], [9, _site_gap()], [9, 3], [7, 2]]:
		var at := _spot_beyond(room[0], room[1], home, wish, reach, kind != FrontierSite.OPTIONAL)
		if at != NO_SPOT: return at
	if kind == FrontierSite.OPTIONAL: return NO_SPOT
	var near := _spot_beyond(5, 2, home, wish, reach, true)
	if near != NO_SPOT or kind == FrontierSite.MINE: return near
	_ring_loose = true
	if kind == FrontierSite.PORTAL:
		near = _spot_beyond(4, 2, home, wish, reach, true)
		if near == NO_SPOT and _compact_homes:
			near = _find_spot(wish.desired, wish.size, _map.width, home, true, true, false, -1, 2)
		if near == NO_SPOT and config.naval and _valued():
			# On a small island the only remaining plot may be on
			# a route's verge. Keep the actual road and ports clear.
			var corridor := _corridor
			_corridor = _map.roads
			_site_search = true
			near = _find_spot_in(wish.desired, wish.size, _map.width, home, true, true, false, -1, 2, 0)
			_site_search = false
			_corridor = corridor
	else:
		# Each homeland needs a neutral ether source, even on a small island.
		near = _find_spot(wish.desired, wish.size, _map.width, home, true, true)
		if near == NO_SPOT: near = _find_spot(_anchors[home], wish.size, _map.width / 2, home, true, false)
	_ring_loose = false
	return near

func _spot_beyond(room: int, gap: int, home: int, wish: Dictionary, reach: int, allow_tight: bool, check_ports := false) -> Vector2i:
	var size: Vector2i = wish.size
	var steps := _home_steps[home]
	var origin := Vector2i(_starts[home].x, _starts[home].y)
	var region := _region_at(origin)
	var keep_clear: bool = _valued() and not allow_tight and _compact_homes and not config.naval
	var w := _map.width
	var desired: Vector2i = wish.desired
	var portal: bool = config.version >= SCENERY_BUDGET_VERSION and wish.has("portal")
	var mine: bool = wish.get("mine", false)
	var matching := wish.has("match_steps")
	var habitat := str(wish.get("habitat", ""))
	var routes: DailyCoverage = wish.get("routes")
	var best := NO_SPOT
	var best_score := INF
	for y in range(3, _map.height - 3 - size.y):
		for x in range(3, w - 3 - size.x):
			var offset := y * w + x
			if steps[offset] < room or _reserved[offset] != 0 or _corridor[offset] != 0: continue
			var at := Vector2i(x, y)
			var score := absf(steps[offset] - reach) * 2.0 + at.distance_to(desired) * 0.5
			if portal:
				# Both kinds of shop share one portal. A distant site on
				# the same contour can be several days away by land.
				score += 4.0 * at.distance_to(wish.portal)
			var field := offset + y # Terrain rows have one extra corner.
			var bonus := 0.0
			match habitat:
				"woods": bonus = _canopy[field] * 4.0
				"bank": bonus = 4.0 - 4.0 * smoothstep(2.0, 11.0, float(_shore[field]))
				"ridge": bonus = _rock[field] * 4.0
			# All remaining terms are penalties. Scanning by cell index
			# keeps the first plot on equal scores.
			if score - bonus >= best_score: continue
			var middle := at + size / 2
			if middle.distance_squared_to(_anchors[home]) < room * room: continue
			# The hero may start on the frontier side of a castle. Keep
			# optional rare shops beyond the hero's first clearing too.
			if keep_clear and middle.distance_squared_to(origin) < 7 * 7: continue
			if not _nearest_home(home, offset) or (config.naval and _region_at(at) != region) or not _clears_sites(middle, gap): continue
			# A reserved path can circle a wall that later gains a gate.
			# Favor a mine with some distance from the hero either way.
			if mine:
				var radius := maxi(absi(x - origin.x), absi(y - origin.y))
				score += 6.0 * maxf(0, minf(reach * 0.56, 16.0) - radius)
				if matching:
					score += 10.0 * absi(_approach_steps(home, at, size) - wish.match_steps)
					score += 3.0 * maxi(0, 5 - _site_clearance[_index(middle)])
			if _valued() and not _room_around(at, size):
				if not allow_tight: continue
				score += (12.0 if matching else 80.0)
			score -= bonus
			if score >= best_score or not _fits(at, size, true, true, check_ports): continue
			# Two plots across an inlet can be neighbors on the map but
			# several days apart on foot. Try another plot on this bank.
			if routes != null and routes.approach(Rect2i(at, size)) < 0: continue
			best = at
			best_score = score
	# A port path is expensive. Usually the best plot is reachable, so
	# only check contenders individually if that route actually failed.
	if best != NO_SPOT and not check_ports and not _port_reachable(best):
		return _spot_beyond(room, gap, home, wish, reach, allow_tight, true)
	return best

## Places the same kind of site for every home, or for none of them: `wishes`
## holds each home's {desired, size, habitat}, and `build` places one and
## returns its item. Returns the items, empty when a home has no room.
func _place_for_all(wishes: Array[Dictionary], reach: int, label: String, kind: FrontierSite, build: Callable) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var spots: Array[Vector2i] = []
	_measure_homes()
	# Version 18: each home's spot is held while the next home's is found,
	# so that none takes another's; a home without room means none get it.
	var held: Array[int] = []
	for home in wishes.size():
		var at := _frontier_spot(home, wishes[home], reach, kind)
		spots.append(at)
		if spots[home] == NO_SPOT:
			for cell: int in held: _reserved[cell] = 0
			return items
		var area := Rect2i(at, wishes[home].size).grow(2).intersection(Rect2i(0, 0, _map.width, _map.height))
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var cell := y * _map.width + x
				if _reserved[cell] == 0:
					_reserved[cell] = 1
					held.append(cell)
	if wishes[0].get("mine", false): _match_mines(wishes, spots, reach)
	for cell: int in held: _reserved[cell] = 0
	for home in wishes.size():
		var at := spots[home]
		var site: Dictionary = build.call(home, at)
		items.append(site)
		if site.group in ["mines", "mana_nodes"]:
			_starts[home].get_or_add("frontier_sites", []).append(int(site.permanent_id) - 1)
		_keep_home_way(home, at, wishes[home].size, _advanced_shop(site))
		report.frontier[home].append(label)
	return items

## Islands and narrow valleys can put two nominally matching
## mines at very different distances. Compare the usable approaches
## while all the plots are held. Keep the original unless another
## position saves at least three steps of the difference.
func _match_mines(wishes: Array[Dictionary], spots: Array[Vector2i], reach: int) -> void:
	var walks: Array[int] = []
	for home in spots.size():
		walks.append(_approach_steps(home, spots[home], wishes[home].size))
	var lo: int = walks.min()
	var hi: int = walks.max()
	if lo < 0 or hi - lo <= 9: return
	var target := clampi((lo + hi + 1) / 2, reach - 8, reach)
	for home in spots.size():
		if absi(walks[home] - target) < 6: continue
		var wish := wishes[home].duplicate()
		wish.match_steps = target
		var at := _spot_beyond(7, 2, home, wish, target + 2, true)
		if at == NO_SPOT: continue
		var after := _approach_steps(home, at, wish.size)
		if after < 0 or absi(after - target) + 2 >= absi(walks[home] - target): continue
		# Two replacements must also leave room for each other.
		var area := Rect2i(at, wish.size).grow(2)
		var fits := true
		for rival in home:
			if area.intersects(Rect2i(spots[rival], wishes[rival].size)): fits = false
		if fits: spots[home] = at

## Trees may narrow a crossing, but never block the planned path to a
## frontier site. A gate can still guard it.
func _reserved_route(offset: int) -> bool:
	return _map.roads[offset] != 0 or (not _home_ways.is_empty() and _home_ways[offset] != 0)

## Choose the nearest approach to the whole footprint. This is
## where a hero can actually visit the site.
func _nearest_approach(home: int, at: Vector2i, size: Vector2i) -> int:
	var body := Rect2i(at, size)
	var ring := body.grow(1)
	var offset := -1
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var near := Vector2i(x, y)
			if body.has_point(near) or not _inside(near) or _occupied[_index(near)] != 0: continue
			var steps := _home_steps[home][_index(near)]
			if steps >= 0 and (offset < 0 or steps < _home_steps[home][offset]): offset = _index(near)
	return offset

func _approach_steps(home: int, at: Vector2i, size: Vector2i) -> int:
	var cell := _nearest_approach(home, at, size)
	return _home_steps[home][cell] if cell >= 0 else -1

## Keeps the measured way from a home to its new site open. The woods would
## otherwise close over it and leave a long walk around, for one player more
## than for another.
func _keep_home_way(home: int, at: Vector2i, size: Vector2i, shop := false) -> void:
	if _home_ways.is_empty(): _home_ways.resize(_map.width * _map.height)
	var offset := _nearest_approach(home, at, size)
	while offset >= 0:
		var next := _home_back[home][offset]
		var cells := [offset]
		# A diagonal needs both side cells on naval maps. Elsewhere a
		# single extra cell keeps the path visible between the trees.
		if next >= 0:
			var first := (offset / _map.width) * _map.width + next % _map.width
			var second := (next / _map.width) * _map.width + offset % _map.width
			if not config.naval and config.version >= SCENERY_BUDGET_VERSION and first != offset and first != next:
				# When both sides fit, walk outside the interaction ring.
				# An extra approach on the far side can bypass the guard.
				var horizontal := Vector2i(first % _map.width, first / _map.width)
				var vertical := Vector2i(second % _map.width, second / _map.width)
				if _occupied[second] == 0 and _walkable(vertical):
					if _occupied[first] != 0 or not _walkable(horizontal) or _shop_rims.any(func(rim: Rect2i) -> bool: return rim.has_point(horizontal)):
						first = second
			cells.append(first)
			if config.naval: cells.append(second)
		for cell: int in cells:
			if _occupied[cell] != 0 or not _walkable(Vector2i(cell % _map.width, cell / _map.width)): continue
			# Only a shop's own approach can trade a side for an entrance.
			# Shared routes, in particular mine walks, take precedence.
			if not shop or _home_ways[cell] == 0: _home_ways[cell] = 1 if shop else 2
			_corridor[cell] = 1
			if not _scenery_paths.is_empty(): _scenery_paths[cell] = 1
		offset = next

## The steps every home has room for: the nearest home's farthest land.
func _frontier_reach() -> int:
	var shared := 0x7fffffff
	var w := _map.width
	for home in _starts.size():
		var steps := _home_steps[home]
		var farthest := 0
		for y in range(4, _map.height - 4):
			for cell in range(y * w + 4, (y + 1) * w - 4):
				if steps[cell] > farthest and _nearest_home(home, cell): farthest = steps[cell]
		shared = mini(shared, farthest)
	return shared

## Places a neutral frontier site and opens a way to it.
func _add_frontier_site(home: int, group: String, name: String, row: Dictionary, at: Vector2i, level: int, color: String, extra: Array = [], road := false) -> Dictionary:
	var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
	var children: Array = [_node("level", {}, str(level))]
	children.append_array(extra)
	var item := _place(group, name, at, row, 0, color, children)
	_clear_footprint(at, size)
	_connect_site(Vector2i(_starts[home].x, _starts[home].y), item, size, road, false)
	_important.append(int(item.permanent_id) - 1)
	return item

## Rare and Unique shops and portals, and neutral ether sources. The stock
## missions keep Rare sites about 33 steps from a castle and Unique ones
## about 48, a shop with a portal in reach, and an ether source on ground of
## its own color. Unique sites stand in the middle of the world for everyone.
func _make_contested_sites() -> void:
	var center := Vector2(_map.width, _map.height) * 0.5
	var families: Array[String] = ["SpellShop", "CreatureShop"]
	_shuffle(families)
	_measure_homes()
	# Reserve short land routes to distant island sites. Otherwise a ship
	# can be the fastest way to a laboratory on the same island. Nearby
	# sites share the existing gaps so their paths don't erase the woods.
	if config.naval:
		var art := ELAdventureArt.new(_map)
		for home in _starts.size():
			var start: Dictionary = _starts[home]
			var origin := Vector2i(start.x, start.y)
			for id: int in start.sites + start.rewards:
				var item: Dictionary = _map.objects[id]
				var at := Vector2i(item.x, item.y)
				if origin.distance_squared_to(at) < 11 * 11: continue
				var shape := ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation))
				_keep_home_way(home, at, shape.size)
	if config.resources != "scarce" and _map.width >= 96:
		var types: Array[String] = ["IngredientShop", families[0]]
		if config.resources == "rich": types.append(families[1])
		for type: String in types:
			var row: Dictionary = _catalog.rare_shops.Unique.get(type, {})
			if row.is_empty(): continue
			var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
			# Keep through roads off the rim of a unique site when
			# the central land has room to leave it one defended entrance.
			var pad := Vector2i(2, 2)
			var at := _find_spot(Vector2i(center) - size / 2 - pad, size + pad * 2, 20, -1, true, true, false, -1, _site_gap())
			if at == NO_SPOT:
				at = _find_spot(Vector2i(center) - size / 2, size, 20, -1, true, true, false, -1, _site_gap())
			else:
				at += pad
			if at == NO_SPOT: continue
			_add_rare_shop(_owner(at), "Unique", type, at, 1 if config.resources == "rich" and type == "IngredientShop" else 0)
	var shared := _frontier_reach()
	var types: Array[String] = ["IngredientShop"]
	# A home island too small for more keeps its ground for the rest.
	if config.resources != "scarce" and shared >= 22: types.append(families[0])
	if config.resources == "rich" and shared >= 22: types.append(families[1])
	var wishes: Array[Dictionary] = []
	var borders: Array[Vector2i] = []
	for home in _starts.size():
		var origin := Vector2(_starts[home].x, _starts[home].y)
		var inward := (center - origin).normalized()
		var side := Vector2(-inward.y, inward.x)
		# Toward the border with the next home, where both can contest it.
		var next: Dictionary = _starts[(home + 1) % _starts.size()]
		var border := (origin + Vector2(next.x, next.y)) * 0.5
		if _starts.size() == 2: border += side * _map.width * 0.2
		borders.append(Vector2i(border))
		wishes.append({"desired": Vector2i(origin + inward * 22.0 - side * 12.0)})
	for type: String in types:
		var row: Dictionary = _catalog.rare_shops.Rare.get(type, {})
		if row.is_empty(): continue
		for wish: Dictionary in wishes: wish.size = Vector2i(ELAdventureGrid.footprint(row, 0).size)
		var kind := FrontierSite.PORTAL if type == "IngredientShop" else FrontierSite.OPTIONAL
		if config.version >= SCENERY_BUDGET_VERSION and kind == FrontierSite.OPTIONAL:
			var routes := _portal_routes(_navigation_objects(false), _scenery_land(0))
			for wish: Dictionary in wishes: wish.routes = routes
		var placed := _place_for_all(wishes, mini(42, roundi(shared * 0.95)), "Rare " + type, kind, func(home: int, at: Vector2i) -> Dictionary:
			# The shops look for a place by the portal.
			wishes[home].desired = at
			if config.version >= SCENERY_BUDGET_VERSION:
				if type == "IngredientShop":
					wishes[home].portal = at
				elif wishes[home].has("portal"):
					var portal: Vector2i = wishes[home].portal
					_trade_facing[at] = portal - at
					_trade_facing.get_or_add(portal, at - portal)
			return _add_rare_shop(home, "Rare", type, at, 0))
		if kind == FrontierSite.PORTAL: report.rare_portals = not placed.is_empty()
		if placed.is_empty(): break
	for home in _starts.size():
		wishes[home] = {"desired": borders[home], "size": Vector2i(ELAdventureGrid.footprint(_profile.table("ManaNodes")["ManaNode." + _colors[home]], 0).size)}
	_place_for_all(wishes, mini(38, roundi(shared * 0.88)), "ether source", FrontierSite.ETHER, func(home: int, at: Vector2i) -> Dictionary:
		var ground := _surrounding_ground(at, _colors[home])
		return _add_frontier_site(home, "mana_nodes", "ManaNode", _profile.table("ManaNodes")["ManaNode." + ground], at, 0, ground))

## Roads and site clearings can shift the local majority at a climate border.
## Only frontier sources follow the finished terrain. Home nodes keep their faction.
func _finish_ether_colors() -> void:
	var frontier := {}
	for start: Dictionary in _starts:
		for uid: int in start.get("frontier_sites", []): frontier[uid] = true
	for item: Dictionary in _map.objects:
		if item.group != "mana_nodes" or not frontier.has(int(item.permanent_id) - 1): continue
		var color := ELXml.child(item.node, "color")
		color.text = _surrounding_ground(Vector2i(item.x, item.y), color.text)

## The climate most of the ground around a site has. Borders between climates
## are ragged, so the site's own tile can be a speck of the neighbor's.
func _surrounding_ground(at: Vector2i, fallback: String) -> String:
	var counts := {}
	for y in range(at.y - 4, at.y + 6):
		for x in range(at.x - 4, at.x + 6):
			if not _inside(Vector2i(x, y)): continue
			var color := ELAdventureArt.terrain_color(_map.tile(x, y))
			if color in COLORS: counts[color] = int(counts.get(color, 0)) + 1
	var best := fallback
	for color: String in COLORS:
		if int(counts.get(color, 0)) > int(counts.get(best, 0)): best = color
	return best

func _add_rare_shop(home: int, rarity: String, type: String, at: Vector2i, level: int) -> Dictionary:
	var row: Dictionary = _catalog.rare_shops[rarity][type]
	var body := Rect2i(at, ELAdventureGrid.footprint(row, 0).size)
	_shop_rims.append(body.grow(1))
	# Approach the shop from one side. A road hugging the wall gives
	# a visitor a way around its guard.
	var rim := body.grow(1)
	for y in range(rim.position.y, rim.end.y):
		for x in range(rim.position.x, rim.end.x):
			var cell := Vector2i(x, y)
			if not body.has_point(cell) and _inside(cell):
				_route_grid.set_point_weight_scale(cell, 32.0)
	var portal := type == "IngredientShop"
	return _add_frontier_site(home, "factories" if portal else "laboratories", str(row.Name), row, at, level, _colors[home],
		[] if portal else _rare_stock(type, rarity), true)

## The cards of a Rare or Unique shop, those the map's other shops sell
## least first, none twice in the same shop.
func _rare_stock(type: String, rarity: String) -> Array:
	var nodes: Array = []
	var family := "Creature" if type == "CreatureShop" else "Spell"
	var sold: Dictionary = _shop_stocks.get_or_add("sold", {})
	var listed := {}
	for tier in 3:
		var children: Array = []
		for color: String in COLORS:
			for shelf: Array in RARE_SHELVES[rarity][tier]:
				var choices: Array = _catalog.spells[color][family][["Common", "Rare", "Unique"].find(shelf[0])].filter(func(code: String) -> bool: return not listed.has(code))
				_shuffle(choices)
				var order := {}
				for index in choices.size(): order[choices[index]] = index
				choices.sort_custom(func(a: String, b: String) -> bool:
					var used_a := int(sold.get(a, 0))
					var used_b := int(sold.get(b, 0))
					return used_a < used_b if used_a != used_b else int(order[a]) < int(order[b]))
				for code: String in choices.slice(0, int(shelf[1])):
					listed[code] = true
					sold[code] = int(sold.get(code, 0)) + 1
					children.append(_node("spell", {}, code))
		if not children.is_empty(): nodes.append(_node("spells", {"level": str(tier + 1)}, "", children))
	return nodes

## Every player's frontier holds the same list of mines: the gems the home
## lacks, a garden and one frozen fire mine, each at a set walking distance.
## Stock maps give about one mine in ten to frozen fire, far from a castle,
## and one in five stands upgraded.
func _make_frontier_mines() -> void:
	var center := Vector2(_map.width, _map.height) * 0.5
	var abundance := ECONOMIES.find(config.resources)
	var per_player := 2 + abundance + maxi(0, (_map.width - 64) / 32)
	var garden := "Root" if _next(100) < 50 else "Lotus"
	var reaches := [30, 34, 46, 32, 38, 36, 40]
	var levels: Array = {"scarce": [0, 0, 0, 0, 0, 0, 0], "normal": [0, 1, 0, 0, 0, 0, 0], "rich": [0, 1, 0, 1, 2, 0, 0]}[config.resources]
	_measure_homes()
	var shared := _frontier_reach()
	# The smallest homes need the rest of their ground for the opening.
	if shared < 22: per_player = mini(per_player, 3)
	for number in mini(per_player, reaches.size()):
		var kinds: Array[String] = []
		var rows: Array[Dictionary] = []
		var wishes: Array[Dictionary] = []
		for home in _starts.size():
			var own := COLORS.find(_colors[home])
			var gems: Array[String] = []
			for turn in range(1, 5): gems.append(GEMS[COLORS[(own + turn) % 4]])
			var kind: String = [gems[0], gems[1], "Stone", garden, gems[2], gems[3], "Lotus" if garden == "Root" else "Root"][number]
			var row: Dictionary = _mine_row(kind, levels[number])
			kinds.append(kind)
			rows.append(row)
			var origin := Vector2(_starts[home].x, _starts[home].y)
			var inward := (center - origin).normalized()
			var side := Vector2(-inward.y, inward.x) * (1.0 if number % 2 == 0 else -1.0)
			wishes.append({"mine": true, "desired": Vector2i(origin + inward * 14.0 + side * 12.0) if number != 2 else Vector2i(center),
				"size": Vector2i(ELAdventureGrid.footprint(row, 0).size),
				"habitat": "woods" if kind == "Root" else ("bank" if kind == "Lotus" else "ridge")})
		# On a small island, save the tight spots for frozen fire when the
		# economy includes it. Otherwise prefer the first missing gem.
		var priority := 2 if _compact_homes and config.resources != "scarce" else 0
		var placement := FrontierSite.MINE if number == priority else FrontierSite.OPTIONAL
		_place_for_all(wishes, mini(reaches[number], roundi(shared * reaches[number] / 46.0)), "mine %d" % number, placement, func(home: int, at: Vector2i) -> Dictionary:
			var row := rows[home]
			var item := _add_frontier_site(home, "mines", str(row.Name), row, at, int(row.get("Level", 0)), _colors[home])
			# Every other mine has a pile of its own resource near it.
			if number % 2 == 0: _frontier_supplies.append({"mine": int(item.permanent_id) - 1, "fallback": at + Vector2i(wishes[home].size) + Vector2i(2, 2), "amount": 10 + abundance * 10, "kind": kinds[home]})
			return item)

## The installed mine of a resource at a level, or the plain one.
func _mine_row(kind: String, level: int) -> Dictionary:
	var plain: Dictionary = _catalog.mines[kind]
	for key: String in _keys(_profile.table("ResourceMine")):
		var row: Dictionary = _profile.table("ResourceMine")[key]
		if row.get("Name") == plain.Name and int(row.get("Level", -1)) == level and _model(row): return row
	return plain

func _frontier_spells(color: String) -> Array[String]:
	var pool: Array[String] = []
	for code: String in _keys(_profile.table("GlobalSpells")):
		var row: Dictionary = _profile.table("GlobalSpells")[code]
		if row.get("Color") not in [color, "Colorless"] or code in ELGlobalSpells.SUMMONS or not ELGlobalSpells.supported(code): continue
		if code in [ELGlobalSpells.DEFENDER, ELGlobalSpells.WARRIOR] or ELGlobalSpells.RITUALS.has(code): continue
		pool.append(code)
	return pool

func _make_frontier_prizes() -> void:
	var center := Vector2(_map.width, _map.height) * 0.5
	var relics: Array = _catalog.artifacts.filter(func(name: String) -> bool: return not ELDuel.artifact_entry(_profile, {"name": name}).is_empty())
	for home in _starts.size():
		var start: Dictionary = _starts[home]
		var origin := Vector2(start.x, start.y)
		var inward := (center - origin).normalized()
		var side := Vector2(-inward.y, inward.x) * (-1.0 if _hash(home, _map.width, 681) < 0.5 else 1.0)
		var spells := _frontier_spells(start.color)
		if not relics.is_empty():
			var name: String = relics[_next(relics.size())]
			_place_frontier_prize(home, Vector2i(origin + inward * 20.0 + side * 10.0), "artefacts",
				name, _profile.table("Artefacts")[name], [], 4)
		if not spells.is_empty():
			var nodes := [_node("spells", {}, "", [_node("spell", {"code": spells[_next(spells.size())]})])]
			_place_frontier_prize(home, Vector2i(origin + inward * 16.0 - side * 10.0), "global_spells",
				"FullSpell", _profile.table("GlobalSpellCut")["FullSpell"], nodes, 3)

## The early prize guards and substitute starter creatures stand before
## the encounter grid exists. Give both the same two clear cells.
func _creature_clearance() -> PackedByteArray:
	var spaced := PackedByteArray()
	spaced.resize(_map.roads.size())
	for item: Dictionary in _map.objects:
		if item.group == "np_heroes": _mark_square(spaced, Vector2i(item.x, item.y), 2)
	return spaced

func _place_frontier_prize(home: int, desired: Vector2i, group: String, name: String, row: Dictionary, nodes: Array, tier: int, room := -1) -> void:
	var start: Dictionary = _starts[home]
	var origin := Vector2i(start.x, start.y)
	var region := _region_at(origin)
	var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
	var search := Rect2i(desired - Vector2i.ONE * 20, Vector2i.ONE * 41).intersection(Rect2i(3, 3, _map.width - 6, _map.height - 6))
	var best := NO_SPOT
	var best_score := INF
	var best_approach := -1
	var best_guard := {}
	var gap := _site_gap() if room < 0 else room
	var spaced := _creature_clearance() if _valued() else PackedByteArray()
	for y in range(search.position.y, search.end.y):
		for x in range(search.position.x, search.end.x):
			var at := Vector2i(x, y)
			if _owner(at) != home or (config.naval and _region_at(at) != region): continue
			if at.distance_squared_to(origin) < 12 * 12: continue
			if config.version >= GUARDED_PRIZES_VERSION and not _clears_sites(at + size / 2, gap): continue
			if _valued() and not _room_around(at, size): continue
			var score := float(at.distance_squared_to(desired))
			if score >= best_score or not _fits(at, size, true, true): continue
			var footprint := Rect2i(at, size)
			var approach := _expedition_trail(footprint)
			if approach < 0: continue
			var preferred := at + (origin - at).sign() * 2
			var guard := {}
			if config.guards != "none":
				if config.version >= GUARDED_PRIZES_VERSION: guard = _prize_gate(footprint, preferred)
				# If the only post is behind the prize, try a nearby
				# alcove first. Always prefer a guarded site to an open one.
				if config.version >= SCENERY_BUDGET_VERSION and not guard.is_empty() and _rear_row(footprint).has_point(guard.guard):
					score += 4 * 4
				if guard.is_empty():
					guard = _reward_guard(footprint, preferred)
					if config.version >= GUARDED_PRIZES_VERSION: score += 550.0
			# A guardable alcove is worth a longer walk. Crowded homelands
			# can still hide a reward when there is no safe place for its guard.
			if config.guards != "none" and guard.is_empty(): score += 400.0
			if not guard.is_empty() and not spaced.is_empty() and spaced[_index(guard.guard)]:
				# Prefer a different alcove. If none fits, the later site-guard
				# pass can cover this prize from another approach.
				score += 5000.0
				guard = {}
			if score >= best_score: continue
			best = at
			best_score = score
			best_approach = approach
			best_guard = guard
	if best == NO_SPOT:
		# A crowded home gets its prize closer to another site.
		if _valued() and room < 0: _place_frontier_prize(home, desired, group, name, row, nodes, tier, 2)
		return
	var item := _place(group, name, best, row, 0, _colors[home], nodes)
	var id := int(item.permanent_id) - 1
	_important.append(id)
	if best_guard.has("blocks"):
		best_approach = best_guard.approach.y * _map.width + best_guard.approach.x
		for point: Vector2i in best_guard.blocks:
			var prop := _prize_prop(point)
			_place("terrain_objects", prop.name, point, prop.row, 0, "", [], {}, floori(_hash(point.x, point.y, 1601) * 4.0) * 4)
		_clear_prize_approach(best_approach)
	_protect_route(best_approach, _exploration_access)
	if not best_guard.is_empty():
		var level := tier + (1 if config.guards == "strong" else 0)
		var choices: Array = _catalog.monsters.filter(func(entry: Dictionary) -> bool: return entry.name in (FRONTIER_ENCOUNTERS if level >= 4 else WILDERNESS_ENCOUNTERS))
		# Version 18 names this guard once the finished walk to it is known.
		var name_of_guard: String = str(_catalog.monsters[0].name) if _valued() else _regional_guard(best_guard.guard, choices, level)
		_record_reward_guard(id, best_guard.guard, best_guard.approach, name_of_guard, home)
		if best_guard.has("blocks"): _gated_prizes[id] = _reward_guards[id]

func _clear_prize_approach(approach: int) -> void:
	# Larger models overhang their footprints. Clear the shoulders near the
	# prize so that the walkable path still reads as a gap in the forest.
	var offset := approach
	for step in 10:
		if offset < 0: break
		var at := Vector2i(offset % _map.width, offset / _map.width)
		if not _walkable(at): break
		# Version 13 keeps a path two tiles wide: a three-tile strip runs
		# straight across the masses and opens meadows where it meets lanes.
		var margin := Rect2i(at - Vector2i.ONE, Vector2i(3, 3)).intersection(Rect2i(0, 0, _map.width, _map.height))
		if config.version >= STOCK_LAYOUT_VERSION:
			margin = Rect2i(at, Vector2i.ONE)
			var ahead := _exploration_access[offset]
			if ahead >= 0:
				var stride := Vector2i(ahead % _map.width, ahead / _map.width) - at
				# A diagonal step keeps its corner cell, so the woods cannot
				# close the path; a straight one gets a cell beside it.
				var side := at + (Vector2i(stride.x, 0) if stride.x != 0 and stride.y != 0 else Vector2i(stride.y, stride.x))
				if _inside(side) and _walkable(side): _approach_clearings[_index(side)] = 1
		for y in range(margin.position.y, margin.end.y):
			for x in range(margin.position.x, margin.end.x): _approach_clearings[y * _map.width + x] = 1
		# Stock prizes sit off the road; version 13 paints no stub to them.
		if config.roads and _map.roads[offset] == 0 and config.version < STOCK_LAYOUT_VERSION: _map.roads[offset] = 7
		offset = _exploration_access[offset]

func _read_prize_scenery() -> void:
	var pools := _scenery_catalog()
	for color: String in COLORS:
		var pool: Dictionary = pools[color]
		var choices: Array = pool.canopy + pool.stones + pool.plants
		if config.version >= REGIONAL_LANDSCAPES_VERSION and not pool.stones.is_empty():
			choices = pool.stones if color in ["Red", "Black"] else pool.canopy + pool.stones
		_prize_scenery[color] = choices.filter(func(prop: Dictionary) -> bool:
			if _valued() and str(prop.name).begins_with("BlueIce_"): return false
			var shape := ELAdventureGrid.footprint(prop.row, 0)
			return shape.size == Vector2i.ONE and shape.cells.size() == 1
		)

func _prize_prop(point: Vector2i) -> Dictionary:
	var color := _cell_ground(point)
	var choices: Array = _prize_scenery.get(color, [])
	if choices.is_empty(): return {}
	return choices[floori(_hash(point.x, point.y, 1627) * choices.size()) % choices.size()]

func _prize_gate(site: Rect2i, preferred: Vector2i) -> Dictionary:
	var best := {}
	var best_score := INF
	var stands: Array[Vector2i] = []
	var ring := site.grow(1)
	var behind := _rear_row(site) if config.version >= SCENERY_BUDGET_VERSION else Rect2i()
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var point := Vector2i(x, y)
			if site.has_point(point) or not _inside(point): continue
			var offset := y * _map.width + x
			var road: bool = not config.naval and _map.roads[offset] in [5, 6, 7, 8]
			if _occupied[offset] == 0 and (road or _walkable(point)): stands.append(point)
	for guard: Vector2i in stands:
		var guard_offset := guard.y * _map.width + guard.x
		if _guard_safe[guard_offset] != 0 or _scenery_paths[guard_offset] != 0 or not _fits(guard, Vector2i.ONE, true, true): continue
		if _starts.any(func(start: Dictionary) -> bool: return guard.distance_squared_to(Vector2i(start.x, start.y)) < 121): continue
		if ELInterception.DIRECTIONS.any(func(direction: Vector2i) -> bool:
			var point := guard + direction
			return _guard_safe[point.y * _map.width + point.x] != 0
		): continue
		var approaches: Array[Vector2i] = []
		var blocks: Array[Vector2i] = []
		var legal := true
		for point: Vector2i in stands:
			if point == guard: continue
			if point.distance_squared_to(guard) <= 2:
				approaches.append(point)
				continue
			var offset := point.y * _map.width + point.x
			var protected := _reserved[offset] != 0 or _scenery_paths[offset] != 0 or _guard_safe[offset] != 0
			if blocks.size() >= 4 or protected or _map.roads[offset] != 0 or _prize_prop(point).is_empty():
				legal = false
				break
			blocks.append(point)
		if not legal or approaches.is_empty(): continue
		var score := float(guard.distance_squared_to(preferred) + blocks.size() * 3)
		# A spell pedestal can hide its guard. Use the far side
		# only if there is no other way to secure the prize.
		var concealed := behind.has_point(guard)
		if not best.is_empty() and concealed != behind.has_point(best.guard):
			if concealed: continue
		elif score >= best_score: continue
		var obstacles := {guard: true}
		for point: Vector2i in blocks: obstacles[point] = true
		var reach := _expedition_trail(site, obstacles, approaches)
		if reach < 0: continue
		best_score = score
		best = {"guard": guard, "approach": Vector2i(reach % _map.width, reach / _map.width), "blocks": blocks}
	return best

func _add_scroll(desired: Vector2i, home: int, code: String, tier: int, recruit_rank := -1) -> int:
	var row: Dictionary = _profile.table("GlobalSpellCut")["FullSpell"]
	var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
	var origin := Vector2i(_starts[home].x, _starts[home].y)
	var pos := _find_spot(desired, size, 20, -1, config.version >= PLACEMENT_VERSION, true) if recruit_rank < 0 else _homeland_scroll(origin, desired, size, home, recruit_rank)
	if pos == NO_SPOT and (config.naval or recruit_rank >= 0):
		pos = _find_spot(origin, size, _map.width / 2, home, true, true)
	if pos == NO_SPOT: return -1
	var item := _place("global_spells", "FullSpell", pos, row, 0, _colors[home], [_node("spells", {}, "", [_node("spell", {"code": code})])])
	_clear_footprint(pos, size)
	var road: bool = config.version < PLACEMENT_VERSION or recruit_rank >= 0
	_connect_site(origin, item, size, road, road)
	_important.append(int(item.permanent_id) - 1)
	if config.guards != "none" and (recruit_rank < 0 or (config.version < PLACEMENT_VERSION and recruit_rank != 0)):
		_add_guard(pos - Vector2i(2, 1), home, tier, item, size)
	return int(item.permanent_id) - 1

func _homeland_scroll(origin: Vector2i, desired: Vector2i, size: Vector2i, home: int, rank: int) -> Vector2i:
	# Version 18: the first scroll stands in the castle's clearing with the
	# starting piles, free for every player alike.
	if rank == 0 and _valued() and not _ring_inside.is_empty() and not _ring_only:
		_ring_only = true
		var inside := _homeland_scroll(origin, origin, size, home, -1)
		if inside != NO_SPOT: inside = _clear_tower_view(inside, home, size, 2)
		_ring_only = false
		if inside != NO_SPOT: return inside
	var best := NO_SPOT
	var best_score := INF
	var radius := int(ceilf((OPENING_DISTANCE if rank <= 0 else 23) * _scroll_fit))
	var best_distance := roundi((10 if rank == 0 else (6 if rank < 0 else 18)) * _scroll_fit)
	var region := _region_at(origin)
	# Sort by squared distance to the desired cell, then by cell index.
	# Distance alone is a lower bound before the clearance and path
	# penalties, so most plots never need a path.
	var plots: Array[Vector2i] = []
	for y in range(maxi(0, origin.y - radius), mini(_map.height, origin.y + radius + 1)):
		for x in range(maxi(0, origin.x - radius), mini(_map.width, origin.x + radius + 1)):
			var at := Vector2i(x, y)
			var distance := at.distance_squared_to(origin)
			if distance > radius * radius or distance < 5 * 5: continue
			plots.append(Vector2i(at.distance_squared_to(desired), _index(at)))
	plots.sort()
	_route_grid.set_point_solid(origin, false)
	_port_routes.clear()
	for plot in plots:
		var score := float(plot.x) * 0.26
		if score > best_score: break
		var at := Vector2i(plot.y % _map.width, plot.y / _map.width)
		if config.naval and _region_at(at) != region: continue
		# Version 18: room around the scroll, as for other sites.
		if _valued() and not _room_around(at, size): score += 480.0 if _compact_homes else 120.0
		if score > best_score or _owner(at) != home or not _fits(at, size, true, true, false): continue
		var path := _route_grid.get_id_path(origin, at)
		if path.is_empty() or path.size() > radius + 3: continue
		score += pow(absi(path.size() - best_distance), 2) * 0.8
		# The original row-by-row scan kept the first plot on ties.
		if score > best_score or (score == best_score and plot.y >= _index(best)): continue
		if not _port_reachable(at): continue
		best = at
		best_score = score
	_route_grid.set_point_solid(origin, true)
	_port_routes.clear()
	return best

func _place_frontier_supplies() -> void:
	var counts := {}
	var pairs := {}
	for supply: Dictionary in _frontier_supplies:
		var mine: Dictionary = _map.objects[supply.mine]
		var source := Vector2i(mine.x, mine.y)
		var region := _region_at(source)
		var candidates: Array[Dictionary] = []
		for guard_id: int in _reward_guards.values():
			var limit := 1 if config.version >= GUARDED_PRIZES_VERSION else 2
			if int(counts.get(guard_id, 0)) >= limit: continue
			var guard: Dictionary = _map.objects[guard_id]
			var at := Vector2i(guard.x, guard.y)
			var distance := at.distance_squared_to(source)
			if distance > 14 * 14 or _region_at(at) != region: continue
			candidates.append({"guard": guard_id, "at": at, "score": distance - (14 * 14 if _reward_guards.get(supply.mine, -1) == guard_id else 0)})
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score < b.score if a.score != b.score else a.guard < b.guard)
		var placed := false
		for candidate: Dictionary in candidates:
			var at: Vector2i = candidate.at
			var direction := (at - source).sign()
			var id := _add_pile(at + direction * 2, -1, supply.kind, _pile_amount(supply.kind, supply.amount), 2, true, region) if _valued() \
				else _add_pickup(at + direction * 2, -1, supply.amount, 2, true, region)
			if id < 0: continue
			counts[candidate.guard] = int(counts.get(candidate.guard, 0)) + 1
			pairs[id] = candidate.guard
			placed = true
			break
		if not placed:
			if _valued(): _add_pile(supply.fallback, -1, supply.kind, _pile_amount(supply.kind, supply.amount), 8, true, region)
			else: _add_pickup(supply.fallback, -1, supply.amount, 8, true, region)
	report.guarded_supplies = pairs

func _add_pickup(desired: Vector2i, home: int, amount: int, radius := 8, expedition := false, region := -1) -> int:
	if _catalog.cuts.is_empty(): return -1
	if _valued():
		var kind := _pile_kind()
		return _add_pile(desired, home, kind, _pile_amount(kind, amount), radius, expedition, region)
	var keys := _keys(_catalog.cuts)
	var name: String = keys[_next(keys.size())]
	var row: Dictionary = _catalog.cuts[name]
	var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
	var gap := 5 if config.version >= GUARDED_PRIZES_VERSION else 0
	var pos := _find_spot(desired, size, radius, home, config.version >= PLACEMENT_VERSION, true, expedition, region, gap)
	if pos == NO_SPOT: return -1
	var resources: Array = []
	# A visible pile gives a small mixed cache, avoiding a dead opening when
	# an installed pile's display name is not one of the resource constants.
	for kind: String in ELResources.ORIGINAL: resources.append(_node("resource", {"type": kind, "amount": str(amount if kind in ["Root", "Lotus"] else maxi(1, amount / 3))}))
	return _finish_pickup(name, row, pos, size, resources, home, expedition)

## Version 18: a pile of one resource, in that resource's own model.
func _add_pile(desired: Vector2i, home: int, kind: String, amount: int, radius := 8, expedition := false, region := -1, gap := 5, room := false) -> int:
	var name := _pile_model(kind, amount)
	if name.is_empty(): return -1
	var row: Dictionary = _catalog.cuts[name]
	var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
	_spot_room = room
	var pos := _find_spot(desired, size, radius, home, true, true, expedition, region, gap)
	_spot_room = true
	if pos == NO_SPOT: return -1
	if _valued() and room and home >= 0:
		pos = _clear_tower_view(pos, home, size, gap)
	return _finish_pickup(name, row, pos, size, [_node("resource", {"type": kind, "amount": str(amount)})], home, expedition)

## Blue and Black towers can hide supplies behind the wall. Try a
## clear spot in the same clearing, first farther from the wall
## and then beside the corner at the usual minimum spacing.
func _clear_tower_view(at: Vector2i, home: int, size: Vector2i, gap: int) -> Vector2i:
	var start: Dictionary = _starts[home]
	if start.color not in ["Blue", "Black"]: return at
	var tower: Dictionary = _map.objects[start.castle_id]
	if tower.rotation != 0 and not (tower.rotation == 4 and start.color == "Blue"): return at
	if at.x >= tower.x or at.x < tower.x - 3: return at
	var height: int = ELAdventureGrid.footprint(ELAdventureArt.new(_map).resolve(tower).row, tower.rotation).size.y
	if at.y <= tower.y or at.y >= tower.y + height - 1: return at
	for dx in [1, 2, 0, 3, -1]:
		for dy in [0, -1, 1, -2, 2, -3, 3]:
			var next := at - Vector2i(dx, dy)
			if next.x > tower.x - 4 and next.y > tower.y and next.y < tower.y + height - 1: continue
			if not _clears_sites(next, gap) or _owner(next) != home: continue
			if not _fits(next, size, true, true): continue
			if dx != 0 and not _room_around(next, size): continue
			if config.naval and _region_at(next) != _region_at(at): continue
			return next
	return at

func _pile_kind() -> String:
	var roll := _next(100)
	for entry: Array in PILE_KINDS:
		roll -= int(entry[1])
		if roll < 0: return entry[0]
	return "Stone"

## A pile's amount for the setting's general scale: with
## normal resources 36 to 60 roots, 9 to 15 gems and 4 to 7 flames (the stock
## medians are 55, 10 to 18 and 7), a quarter more or less.
func _pile_amount(kind: String, scale: int) -> int:
	var share := 3.0 if kind in ["Root", "Lotus"] else (0.35 if kind == "Stone" else 0.75)
	return maxi(1, roundi(scale * share * (75 + _next(51)) / 100.0))

## The installed pile that shows `kind`: the big one for a large amount. The
## table's default amount tells the two apart (1 or 10).
func _pile_model(kind: String, amount: int) -> String:
	var big := amount >= (30 if kind in ["Root", "Lotus"] else (7 if kind == "Stone" else 10))
	var found := ""
	for key: String in _keys(_catalog.cuts):
		var row: Dictionary = _catalog.cuts[key]
		var held := ELResourceSites._vector("el1", row.get("DefaultResources", []))
		var kinds := held.keys().filter(func(other: String) -> bool: return int(held[other]) > 0)
		if kinds.is_empty() and str(row.get("Resource", row.get("Name", ""))) == kind: kinds = [kind]
		if kinds != [kind]: continue
		if found.is_empty() or (int(held[kind]) >= 10) == big: found = key
	if found.is_empty() and not _catalog.cuts.is_empty(): found = _keys(_catalog.cuts)[0]
	return found

func _finish_pickup(name: String, row: Dictionary, pos: Vector2i, size: Vector2i, resources: Array, home: int, expedition: bool) -> int:
	var approach := _expedition_trail(Rect2i(pos, size)) if expedition else -1
	var item := _place("resource_cuts", name, pos, row, 0, "", [_node("resources", {}, "", resources)])
	if expedition:
		_protect_route(approach, _exploration_access)
	else:
		_clear_footprint(pos, size)
		var seat := home if home >= 0 else _owner(pos)
		_connect_site(Vector2i(_starts[seat].x, _starts[seat].y), item, size, config.version < PLACEMENT_VERSION, home >= 0 or config.version < PLACEMENT_VERSION)
	var id := int(item.permanent_id) - 1
	_important.append(id)
	return id

func _add_guard(desired: Vector2i, home: int, tier: int, site := {}, size := Vector2i.ONE) -> void:
	if config.version >= GUARD_POSTS_VERSION: return
	if config.version >= WILDERNESS_VERSION:
		var encounter := {"at": desired, "home": home, "tier": tier}
		if config.version >= PLACEMENT_VERSION and not site.is_empty():
			encounter.site = Rect2i(Vector2i(site.x, site.y), size)
			encounter.site_id = int(site.permanent_id) - 1
		_guard_queue.append(encounter)
		return
	_spot_room = false
	var pos := _find_spot(desired, Vector2i.ONE, 7, -1, true, false)
	_spot_room = true
	if pos == NO_SPOT: return
	if config.naval and not _served_island(_region_at(pos)): return
	for start: Dictionary in _starts:
		if pos.distance_to(Vector2i(start.x, start.y)) < 12.0: return
	var target := (2 + tier) if config.guards == "strong" else maxi(1, tier)
	var pool: Array = []
	var best := 1000
	for entry: Dictionary in _catalog.monsters:
		var delta := absi(int(entry.level) - target)
		if delta < best:
			best = delta
			pool.clear()
		if delta == best: pool.append(entry)
	if pool.is_empty(): return
	var chosen: Dictionary = pool[_next(pool.size())]
	_place_guard(pos, chosen.name, home)

func _place_guard(pos: Vector2i, name: String, home: int, reserve_naval_route := true) -> int:
	var row := ELFirstMonsters.definition(_profile, name, 0)
	if config.version >= LANDSCAPE_VERSION and config.naval and reserve_naval_route:
		# Later guards and buildings must leave at least one coastal approach.
		var path := _port_route(pos)
		for index in range(path.size() - 1):
			var at := path[index]
			var next := path[index + 1]
			_reserved[at.y * _map.width + at.x] = 1
			if at.x != next.x and at.y != next.y:
				_reserved[at.y * _map.width + next.x] = 1
				_reserved[next.y * _map.width + at.x] = 1
	var item := _place("np_heroes", name, pos, row, 0, _colors[home], [_node("monster")])
	if config.version < GUARDED_PRIZES_VERSION: _paint_disk(pos, 2, false)
	var id := int(item.permanent_id) - 1
	_important.append(id)
	return id

func _prepare_starter_lairs() -> void:
	for home in _starts.size():
		var start: Dictionary = _starts[home]
		var lair: Dictionary = _home_lairs[home]
		if lair.is_empty(): lair = _add_exploration_site("Dungeon1", Vector2i(start.x, start.y), 19, home)
		if lair.is_empty() and _valued():
			# Version 18: the home's sites, and any ring of woods, take the near
			# ground: a cramped home looks farther out, then in its clearing.
			lair = _add_exploration_site("Dungeon1", Vector2i(start.x, start.y), 27, home)
			_ring_loose = true
			if lair.is_empty(): lair = _add_exploration_site("Dungeon1", Vector2i(start.x, start.y), 27, home)
			_ring_loose = false
			if lair.is_empty() and config.version < SCENERY_BUDGET_VERSION:
				# Version 18 added a creature anywhere it fit. Newer layouts
				# use an actual woodland gate as the starter encounter.
				var pos := _encounter_cell(Vector2i(start.x, start.y), 27, home, _creature_clearance())
				if pos != NO_SPOT:
					var starter: Array = _catalog.monsters.filter(func(row: Dictionary) -> bool: return row.name in STARTER_ENCOUNTERS)
					start.opening_guard = _place_guard(pos, _regional_guard(pos, starter, 1), home)
			_ring_loose = false
		if lair.is_empty(): continue
		lair.node.children.append(_node("params", {}, STARTER_LAIR))
		start.opening_lair = int(lair.permanent_id) - 1

func _post_field_guards() -> bool:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects):
		error = "Encounter placement could not build the movement grid: " + grid.error
		return false
	if _valued(): _protect_own_openings(grid)
	var placement := EncounterPlacement.new(grid, _guard_safe, _scenery_paths)
	var travel := _home_travel(placement) if config.version >= LIVING_WILDS_VERSION else PackedInt32Array()
	var spacing := 4 if config.guards == "strong" else 5
	var spaced := PackedByteArray()
	spaced.resize(_map.roads.size())
	var opening := {}
	for start: Dictionary in _starts:
		for id: int in (_opening_targets(start) if _valued() else start.sites + start.rewards): opening[id] = true
	if _valued():
		_hidden_posts = _behind_tall_buildings(grid, objects)
		spaced = _hidden_posts.duplicate()
		if _has_zone_woods(): _post_zone_gates(placement, travel, objects, opening)
		# Without wooded exits there can be no starter gate. Apply the same
		# opening requirement as a ringed home before placing other guards.
		if config.version >= SCENERY_BUDGET_VERSION and _zone_fights.is_empty():
			for start: Dictionary in _starts:
				if not start.has("opening_lair"):
					error = UNFAIR_HOMES
					return false
		_post_valued_guards(placement, travel, objects, opening, spaced, spacing)
		if not _zone_fights.is_empty(): _tuck_guarded_sites(placement, objects)
		var stands := _site_stands(placement, objects, opening)
		_post_pass_guards(placement, stands)
		# Fill only actual posts. In version 18 each additional clearing
		# increased a quota of creatures, even with no site or pass.
		if config.version >= SCENERY_BUDGET_VERSION: _prune_sealed_posts(placement.grid, [])
		else: _post_wilderness_creatures(placement, travel)
		if not _zone_fights.is_empty():
			_prune_idle_guards(placement)
			_prune_redundant_gates(placement, stands)
			# Creatures dropped or pruned since may have held a lane.
			_free_openings()
			_reseal_rivals(false)
			# Post the starter guards after the outer routes are settled.
			if not _ring_mask.is_empty(): _seal_rings()
		return true
	var ranks := {"artefacts": 4, "global_spells": 3, "mines": 3, "mana_nodes": 3, "additional_buildings": 2, "resource_cuts": 1}
	var sites: Array[Dictionary] = []
	for id: int in objects:
		var item: Dictionary = objects[id]
		var at := Vector2i(item.x, item.y)
		if item.type == "monster":
			_mark_radius(spaced, at, spacing)
			continue
		if not ranks.has(item.group) or opening.has(id) or _reward_guards.has(id): continue
		if item.group == "additional_buildings" and (not ELAdditionalBuildings.supported(item) or ELAdditionalBuildings.DUNGEONS.has(item.name)): continue
		if _starts.any(func(start: Dictionary) -> bool: return at.distance_squared_to(Vector2i(start.x, start.y)) < 12 * 12): continue
		sites.append(item)
	sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.group == b.group or ranks[a.group] == ranks[b.group]: return int(a.uid) < int(b.uid)
		return int(ranks[a.group]) > int(ranks[b.group]))
	for site: Dictionary in sites:
		var at := Vector2i(site.x, site.y)
		var home := _owner(at)
		var start: Dictionary = _starts[home]
		var spot := placement.site_guard(site, Vector2i(start.x, start.y), spaced)
		if spot.is_empty() or _gate_apron[spot.guard.y * _map.width + spot.guard.x] != 0: continue
		var level := maxi(2, int(ranks[site.group])) + (1 if config.guards == "strong" else 0)
		if not travel.is_empty():
			# Prizes near a castle get a gentler guard; distant ones a sterner one.
			var steps := travel[spot.guard.y * _map.width + spot.guard.x]
			var band := -1 if steps >= 0 and steps < 22 else (1 if steps < 0 or steps >= 40 else 0)
			level = clampi(int(ranks[site.group]) + band, 2, 5) + (1 if config.guards == "strong" else 0)
			if config.version >= STOCK_LAYOUT_VERSION:
				level = _stock_level(steps) + (1 if site.group == "artefacts" else 0) + (1 if config.guards == "strong" else 0)
		var id := _station_guard(grid, spot.guard, level, home)
		_reward_guards[site.uid] = id
		if spot.full and site.group in ["artefacts", "global_spells"]: _gated_prizes[site.uid] = id
		_mark_radius(spaced, spot.guard, spacing)
	_post_pass_guards(placement)
	if config.version >= LIVING_WILDS_VERSION: _post_wilderness_creatures(placement, travel)
	return true

## The default camera looks along the map's x axis. Even a small altar
## can hide the creature on the next cell. Keep this strip walkable.
static func _rear_row(body: Rect2i, depth := 1) -> Rect2i:
	return Rect2i(body.position - Vector2i(depth, 0), Vector2i(depth, body.size.y))

func _behind_tall_buildings(grid: ELAdventureGrid, objects: Dictionary) -> PackedByteArray:
	var hidden := PackedByteArray()
	hidden.resize(_map.roads.size())
	for id: int in grid.footprints:
		var site: Dictionary = objects[id]
		var tall: bool = site.name == "FFM" or site.group in ["forts", "laboratories", "factories"]
		if config.version >= SCENERY_BUDGET_VERSION and site.group in ["mines", "mana_nodes", "additional_buildings", "global_spells", "artefacts"]:
			tall = true
		if not tall: continue
		var body := Rect2i(Vector2i(site.x, site.y), grid.footprints[id].size)
		var tower: bool = site.group == "forts"
		if config.version >= SCENERY_BUDGET_VERSION and site.group == "laboratories" and body.size.y >= 3:
			tower = true
		var behind := _rear_row(body, 2 if tower else 1)
		for x in range(behind.position.x, behind.end.x):
			for y in range(behind.position.y, behind.end.y):
				var at := Vector2i(x, y)
				if _inside(at): hidden[_index(at)] = 1
	return hidden

## Version 18: the guard-free ways run from each home's own hero to its own
## opening sites and harbors. Earlier versions kept them from the first
## player's hero, which left a way without a fight into every other home.
func _protect_own_openings(grid: ELAdventureGrid) -> void:
	_guard_safe.fill(0)
	_strict_corners = true
	var w := _map.width
	var h := _map.height
	var naval := grid.naval
	for start: Dictionary in _starts:
		var origin := Vector2i(start.x, start.y)
		# Once the nearest possible stands and the player's docks have
		# paths, the rest of the flood cannot change those paths. If a
		# stand is cut off, finish the flood and take the nearest reached.
		var targets: Array[Rect2i] = []
		var goals := {}
		for id: int in _opening_targets(start) + [start.castle_id]:
			var item: Dictionary = _map.objects[id]
			var body := Rect2i(Vector2i(item.x, item.y), Vector2i(grid.footprints.get(id, {}).get("size", Vector2i.ONE)))
			targets.append(body)
			var best := _opening_stand(grid, body, origin)
			if best >= 0: goals[best] = true
		for port: Dictionary in _ports:
			if int(port.owner) == int(start.player): goals[int(port.land[1]) * w + int(port.land[0])] = true
		goals.erase(_index(origin))
		var previous := PackedInt32Array()
		previous.resize(w * h)
		previous.fill(-2)
		previous[_index(origin)] = -1
		var queue: Array[Vector2i] = [origin]
		var head := 0
		while head < queue.size() and not goals.is_empty():
			var at := queue[head]
			var current := at.y * w + at.x
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if next.x < 0 or next.y < 0 or next.x >= w or next.y >= h: continue
				var offset := next.y * w + next.x
				if previous[offset] != -2 or grid.land.is_point_solid(next): continue
				if naval and (grid.naval_water[current] != grid.naval_water[offset] or (delta.x != 0 and delta.y != 0)):
					if not ELFirstNaval.connected(grid, at, next, true, true): continue
				if delta.x != 0 and delta.y != 0 and _corner_gap(grid, at, next): continue
				previous[offset] = current
				queue.append(next)
				goals.erase(offset)
		_protect_landings(int(start.player), previous)
		for body: Rect2i in targets:
			var best := _opening_stand(grid, body, origin, previous)
			if best >= 0: _protect_route(best, previous, true)
	_strict_corners = false

## Equal distances keep the first cell in reading order.
func _opening_stand(grid: ELAdventureGrid, body: Rect2i, origin: Vector2i, previous := PackedInt32Array()) -> int:
	var best := -1
	var distance := 0
	var ring := body.grow(1)
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var cell := Vector2i(x, y)
			if (body.size != Vector2i.ONE and body.has_point(cell)) or not grid.contains(cell): continue
			var index := _index(cell)
			if previous.is_empty():
				if cell != origin and grid.land.is_point_solid(cell): continue
			elif previous[index] == -2: continue
			if grid.naval and grid.naval_water[index] != 0: continue
			var steps := cell.distance_squared_to(origin)
			if best < 0 or steps < distance:
				best = index
				distance = steps
	return best

## Board a ship on the landing itself. An adjacent stand on the
## far side of a corner cannot serve as a harbor.
func _protect_landings(player: int, previous: PackedInt32Array) -> void:
	for port: Dictionary in _ports:
		if int(port.owner) != player: continue
		var dock := int(port.land[1]) * _map.width + int(port.land[0])
		if previous[dock] >= -1: _protect_route(dock, previous, true)

## Version 18: whether a cell is within six of a home's castle, opening site
## or scroll, where a gate can cut a way the marked ones do not cover.
func _near_openings(placement: RefCounted, at: Vector2i) -> bool:
	if not _valued(): return false
	var grid: ELAdventureGrid = placement.grid
	for start: Dictionary in _starts:
		for id: int in _opening_targets(start) + [start.castle_id]:
			var item: Dictionary = _map.objects[id]
			if Rect2i(Vector2i(item.x, item.y), Vector2i(grid.footprints.get(id, {}).get("size", Vector2i.ONE))).grow(6).has_point(at): return true
	return false

## Version 18: a gate let stand beside an opening way leaves another way
## free; that one is marked now, so that no later gate closes it.
func _remark_openings(placement: RefCounted, held: PackedByteArray) -> void:
	var grid: ELAdventureGrid = placement.grid
	_strict_corners = true
	for start: Dictionary in _starts:
		var origin := Vector2i(start.x, start.y)
		var previous := PackedInt32Array()
		previous.resize(_map.width * _map.height)
		previous.fill(-2)
		previous[_index(origin)] = -1
		var queue: Array[Vector2i] = [origin]
		var head := 0
		while head < queue.size():
			var at := queue[head]
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if not grid.contains(next) or previous[_index(next)] != -2 or grid.land.is_point_solid(next) or held[_index(next)] != 0: continue
				if config.naval and not ELFirstNaval.connected(grid, at, next, true, true): continue
				if _corner_gap(grid, at, next): continue
				previous[_index(next)] = _index(at)
				queue.append(next)
		var targets: Array[Rect2i] = []
		for id: int in _opening_targets(start) + [start.castle_id]:
			var item: Dictionary = _map.objects[id]
			targets.append(Rect2i(Vector2i(item.x, item.y), Vector2i(grid.footprints.get(id, {}).get("size", Vector2i.ONE))))
		_protect_landings(int(start.player), previous)
		for body: Rect2i in targets:
			var best := -1
			var ring := body.grow(1)
			for y in range(ring.position.y, ring.end.y):
				for x in range(ring.position.x, ring.end.x):
					var cell := Vector2i(x, y)
					if (body.size != Vector2i.ONE and body.has_point(cell)) or not grid.contains(cell) or previous[_index(cell)] == -2: continue
					if config.naval and _sea_cell(cell): continue
					if best < 0 or cell.distance_squared_to(origin) < Vector2i(best % _map.width, best / _map.width).distance_squared_to(origin): best = _index(cell)
			if best >= 0: _protect_route(best, previous, true)
	_strict_corners = false

## Outer guards must leave a route to the whole starting economy.
## The weaker guards in the woods protect only the exits from the
## clearing, leaving the three piles and first scroll within reach.
func _opening_targets(start: Dictionary) -> Array:
	if _valued() and _ring_gating: return _free_pickups(start)
	if _valued(): return _start_items(start)
	return start.sites + start.rewards + ([start.opening_lair] if start.has("opening_lair") else [])

func _free_pickups(start: Dictionary) -> Array:
	return start.get("cache", []) + start.get("rewards", []).slice(0, 1)

## Version 18: everything a home starts with; none of it gets a guard of
## its own, the start zone's gates hold it.
func _start_items(start: Dictionary) -> Array:
	return start.sites + start.rewards + start.get("cache", [])

## Version 18: guarded zones, as the stock missions have them. Each home
## has a start zone around the castle with its opening economy; the rest of
## the land goes to the nearest castle, and the Unique sites have the
## middle. Woods close most lanes across a zone border (_wall_zones), and a
## guard holds each crossing left: a weak one out of the start zone, a
## strong one between players' lands and the strongest into the middle.
func _post_zone_gates(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, opening: Dictionary) -> void:
	var players := _starts.size()
	report.zone_gates = []
	# Synthetic profiles may lack the trees needed to mark borders.
	if _zone_label.size() != _map.width * _map.height: _zone_labels(placement, objects)
	var stands := _site_stands(placement, objects, opening)
	var strong := 1 if config.guards == "strong" else 0
	var held := PackedByteArray()
	held.resize(_map.width * _map.height)
	for id: int in objects:
		if objects[id].type == "monster":
			for cell: Vector2i in ELInterception.flood(placement.grid, Vector2i(objects[id].x, objects[id].y), 2): held[_index(cell)] = 1
	# Reserve a post at an advanced shop before a nearby crossing
	# uses up the only position that covers its entrance.
	var room := _hidden_posts.duplicate()
	for at: Vector2i in placement.grid.occupied.values(): _mark_square(room, at, 3)
	for id: int in objects:
		var site: Dictionary = objects[id]
		if not _advanced_shop(site) or _reward_guards.has(id): continue
		var spot := _tuckable_guard(placement, site, room)
		if spot.is_empty() or _gate_apron[_index(spot.guard)] != 0: continue
		if _guard_sites(placement, stands, objects, travel, spot.guard) < 0: continue
		for cell: Vector2i in ELInterception.flood(placement.grid, spot.guard, 2): held[_index(cell)] = 1
		_mark_square(room, spot.guard, 3)
	var gates := 0
	var open := {}
	for gap: Dictionary in _zone_gaps:
		var pair: Vector2i = gap.pair
		# Local crossings lead to a player's own frontier. Rival land
		# and the central prizes need stronger guards.
		var level := 2 if pair.x < players and pair.y == pair.x + players else 6
		var reason := _hold_gap(placement, travel, objects, stands, gap, level + strong, held)
		if reason.is_empty(): gates += 1
		else: open[reason] = int(open.get(reason, 0)) + 1
	var pockets := _seal_pockets(placement, travel, objects, stands, held, 2 + strong)
	var sealed := _seal_rivals(placement, travel, objects, stands, held, 5 + strong) if _ring_mask.is_empty() and not _lane_mask.is_empty() else Vector2i.ZERO
	_zone_fights = _fights_from_castles(placement, held)
	# A gate whose zone only brushes a site's side does not guard it: the
	# site keeps the claim only where every castle meets a creature first.
	var gate_ids: Array = report.zone_gates
	for site: int in _reward_guards.keys():
		if int(_reward_guards[site]) in gate_ids and objects.has(site) and not _behind_gate(placement, objects[site]): _reward_guards.erase(site)
	report.zones = {"gates": gates, "open": open, "walls": int(report.get("zone_walls", 0)), "reopened": int(report.get("zone_reopened", 0)), "rival_guards": sealed.x, "rival_open": sealed.y, "plugs": int(report.get("zone_plugs", 0)), "pocket_guards": pockets.x, "pocket_open": pockets.y}

## Each start pocket's ways out: wherever the castle still walks past the
## pocket without a fight, a weak guard takes the way, as near the pocket's
## edge as a creature can stand. Returns the guards posted and the ways left.
func _seal_pockets(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, stands: Dictionary, held: PackedByteArray, level: int) -> Vector2i:
	var posted := 0
	var left := 0
	var rings := _castle_rings(placement)
	for home in _starts.size():
		var given_up := PackedByteArray()
		given_up.resize(_map.width * _map.height)
		var gates := 0
		for attempt in 16:
			var path := _escape_path(placement, held, given_up, rings[home], home)
			if path.is_empty(): break
			# The pocket's last steps and the first ones past it.
			var edge := path.size() - 1
			var order: Array[Vector2i] = []
			for step in range(edge, maxi(edge - 4, 0), -1): order.append(path[step])
			var beyond := _steps_beyond(placement, held, path[edge], home, 6)
			order.append_array(beyond)
			# Past two gates, a narrow lane closes with a tree instead, as the
			# stock pockets have about four ways out. Open ground that no
			# creature can close, as without scenery, stays open.
			if gates >= 2 and _plug_cells(placement, objects, stands, held, order, rings):
				continue
			if gates < 6 and _guard_near(placement, travel, objects, stands, held, order, level) != NO_SPOT:
				posted += 1
				gates += 1
				continue
			if _plug_cells(placement, objects, stands, held, order, rings): continue
			# Version 18: on open ground trees narrow the way to a gate's width
			# and the gate stands in the gap.
			if _valued() and gates < 8 and _narrow_and_gate(placement, travel, objects, stands, held, path, rings, level):
				posted += 1
				gates += 1
				continue
			left += 1
			for cell: Vector2i in [path[edge]] + beyond: given_up[_index(cell)] = 1
	return Vector2i(posted, left)

## Version 18: every home walks to its opening economy and scrolls without
## a fight. A creature standing on the easiest way to one goes, and the way
## is marked so that no gate closes it again. Returns the creatures removed.
func _free_openings() -> int:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects): return 0
	var placement := EncounterPlacement.new(grid, _guard_safe, _scenery_paths)
	var held := PackedByteArray()
	held.resize(_map.width * _map.height)
	var holders := {}
	for id: int in objects:
		if objects[id].type != "monster" or _ring_gates.has(id): continue
		for cell: Vector2i in ELInterception.flood(grid, Vector2i(objects[id].x, objects[id].y), 2):
			held[_index(cell)] = 1
			holders.get_or_add(_index(cell), []).append(id)
	_open_posts(grid)
	var rings := _castle_rings(placement)
	var removed := {}
	for home in _starts.size():
		var free := _free_ground(placement, held, rings[home])
		for id: int in _opening_targets(_starts[home]):
			if not objects.has(id): continue
			var body := Rect2i(Vector2i(objects[id].x, objects[id].y), grid.footprints.get(id, {}).get("size", Vector2i.ONE))
			var ring: Array[Vector2i] = []
			for y in range(body.position.y - 1, body.end.y + 1):
				for x in range(body.position.x - 1, body.end.x + 1):
					var at := Vector2i(x, y)
					if not body.has_point(at) and placement._land(at): ring.append(at)
			if ring.any(func(at: Vector2i) -> bool: return free[_index(at)] != 0): continue
			var walk := _fewest_fights(placement, held, rings[home], ring)
			if walk.is_empty() or int(walk.fights) == 0: continue
			for at: Vector2i in walk.path:
				for creature: int in holders.get(_index(at), []):
					if removed.has(creature): continue
					removed[creature] = true
					grid.update_actor({"uid": creature, "x": objects[creature].x, "y": objects[creature].y, "type": "monster", "alive": false, "visible": false})
					for cell: Vector2i in ELInterception.flood(grid, Vector2i(objects[creature].x, objects[creature].y), 2):
						(holders[_index(cell)] as Array).erase(creature)
						if (holders[_index(cell)] as Array).is_empty(): held[_index(cell)] = 0
			free = _free_ground(placement, held, rings[home])
	if removed.is_empty(): return 0
	for creature: int in removed: _drop_creature(creature)
	_remark_openings(placement, held)
	report.freed_openings = int(report.get("freed_openings", 0)) + removed.size()
	return removed.size()

## Removes a creature and every mention of it.
func _drop_creature(id: int) -> void:
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return int(item.permanent_id) - 1 != id)
	_forget_guard(id)

func _forget_guard(id: int) -> void:
	_important.erase(id)
	for site: int in _reward_guards.keys():
		if int(_reward_guards[site]) == id:
			_reward_guards.erase(site)
			_gated_prizes.erase(site)
	_ring_gates.erase(id)
	if report.get("zone_gates") is Array: report.zone_gates.erase(id)
	if report.get("roaming_creatures") is Array: report.roaming_creatures.erase(id)
	if report.get("passage_guards") is Dictionary: report.passage_guards.erase(id)

## Recheck rival routes after clearing woods or removing unused guards.
func _reseal_rivals(check := true) -> bool:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects): return true
	var placement := EncounterPlacement.new(grid, _guard_safe, _scenery_paths)
	var travel := _home_travel(placement)
	var held := PackedByteArray()
	held.resize(_map.width * _map.height)
	for id: int in objects:
		if objects[id].type == "monster" and not _ring_gates.has(id):
			for cell: Vector2i in ELInterception.flood(grid, Vector2i(objects[id].x, objects[id].y), 2): held[_index(cell)] = 1
	var opening := {}
	for start: Dictionary in _starts:
		for id: int in _opening_targets(start): opening[id] = true
	var sealed := _seal_rivals(placement, travel, objects, _site_stands(placement, objects, opening), held, 6 + (1 if config.guards == "strong" else 0))
	report.zones.rival_guards = int(report.zones.get("rival_guards", 0)) + sealed.x
	report.zones.rival_open = int(report.zones.get("rival_open", 0)) + sealed.y
	if sealed.x == 0 or not check: return true
	_unreached_id = -1
	return _check_access(false, config.version >= RELIEF_VERSION and config.version < SCENERY_BUDGET_VERSION)

## The castle doors of each home.
func _castle_rings(placement: RefCounted) -> Array:
	var grid: ELAdventureGrid = placement.grid
	var rings: Array = []
	for start: Dictionary in _starts:
		var item: Dictionary = _map.objects[start.castle_id]
		var body := Rect2i(Vector2i(item.x, item.y), Vector2i(grid.footprints.get(start.castle_id, {}).get("size", Vector2i.ONE)))
		var ring: Array[Vector2i] = []
		for y in range(body.position.y - 1, body.end.y + 1):
			for x in range(body.position.x - 1, body.end.x + 1):
				var at := Vector2i(x, y)
				if not body.has_point(at) and placement._land(at): ring.append(at)
		rings.append(ring)
	return rings

## A fight-free walk from the doors to the first cell outside the home's
## pocket, or [].
func _escape_path(placement: RefCounted, held: PackedByteArray, given_up: PackedByteArray, from: Array, home: int) -> Array[Vector2i]:
	var grid: ELAdventureGrid = placement.grid
	var previous := PackedInt32Array()
	previous.resize(_map.width * _map.height)
	previous.fill(-2)
	var queue: Array[Vector2i] = []
	for at: Vector2i in from:
		if held[_index(at)] != 0: continue
		previous[_index(at)] = -1
		queue.append(at)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := at + delta
			if not placement._land(next) or previous[_index(next)] != -2 or held[_index(next)] != 0 or given_up[_index(next)] != 0: continue
			if config.naval and not ELFirstNaval.connected(grid, at, next, true, true): continue
			previous[_index(next)] = _index(at)
			# Version 18: the pocket is the castle's ring of woods and what it
			# holds.
			var outside := _zone_label[_index(next)] != home
			if _ring_gating: outside = _ring_home[_index(next)] != home + 1
			if outside:
				var path: Array[Vector2i] = []
				var offset := _index(next)
				while offset >= 0:
					path.append(Vector2i(offset % _map.width, offset / _map.width))
					offset = previous[offset]
				path.reverse()
				return path
			queue.append(next)
	return []

## Free cells reached within a few steps past a pocket's edge, nearest first.
func _steps_beyond(placement: RefCounted, held: PackedByteArray, from: Vector2i, home: int, depth: int) -> Array[Vector2i]:
	var steps := {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		if int(steps[at]) >= depth: continue
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := at + delta
			if steps.has(next) or not placement._land(next) or held[_index(next)] != 0 or _zone_label[_index(next)] == home: continue
			steps[next] = int(steps[at]) + 1
			queue.append(next)
	queue.remove_at(0)
	return queue

## Posts a guard whose zone takes the first cell of the list it can, near an
## opening way only where every home keeps its fight-free walks.
func _guard_near(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, stands: Dictionary, held: PackedByteArray, cells: Array[Vector2i], level: int) -> Vector2i:
	# Try four clear cells first. At a narrow exit three may be enough.
	var checked := {}
	_gate_room = 4
	var roomy := _guard_post_near(placement, travel, objects, stands, held, cells, level, checked)
	if roomy == NO_SPOT and (_ring_gating or _lane_mask.is_empty()):
		_gate_room -= 1
		roomy = _guard_post_near(placement, travel, objects, stands, held, cells, level, checked)
	_gate_room = 2
	# A coast can leave only one way to guard the crossing. Even here,
	# keep at least two intervening cells between creatures.
	if roomy == NO_SPOT and _ring_gating and config.naval and _map.width >= 96:
		roomy = _guard_post_near(placement, travel, objects, stands, held, cells, level, checked)
	return roomy

func _guard_post_near(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, stands: Dictionary, held: PackedByteArray, cells: Array[Vector2i], level: int, checked: Dictionary) -> Vector2i:
	var grid: ELAdventureGrid = placement.grid
	# The grid and current guards are fixed until one candidate wins.
	# Reuse tests across adjacent targets and both spacing preferences.
	var walks: Dictionary = checked.get_or_add("walks", {})
	var zones: Dictionary = checked.get_or_add("zones", {})
	var crosses: Dictionary = checked.get_or_add("crosses", {})
	var stays_free: Dictionary = checked.get_or_add("stays_free", {})
	for near_ways in 2:
		if near_ways == 1 and not checked.get("open", true): break
		var spots := {}
		for target: Vector2i in cells:
			for y in range(target.y - 1, target.y + 2):
				for x in range(target.x - 1, target.x + 2):
					var at := Vector2i(x, y)
					if not spots.has(at): spots[at] = _gate_spot(placement, at, stands, near_ways == 1)
					if not spots[at]: continue
					if not zones.has(at): zones[at] = ELInterception.flood(grid, at, 2)
					if not target in zones[at]: continue
					if not crosses.has(at): crosses[at] = not placement.crossing_around(at, zones[at]).is_empty()
					if not crosses[at]: continue
					var needs_walk := near_ways == 1 or _near_openings(placement, at)
					if needs_walk and not checked.get("open", true): continue
					if needs_walk:
						if not stays_free.has(at): stays_free[at] = _openings_stay_free(placement, held, at, walks)
						if not stays_free[at]:
							# Another gate cannot reopen an already blocked route.
							if not checked.has("open"): checked.open = _openings_stay_free(placement, held, NO_SPOT)
							if not checked.open and near_ways == 1: return NO_SPOT
							continue
					_post_gate(placement, travel, objects, stands, at, level)
					for cell: Vector2i in ELInterception.flood(grid, at, 2): held[_index(cell)] = 1
					if near_ways == 1: _remark_openings(placement, held)
					return at
	return NO_SPOT

## Aim for three fights on compact maps, or two beyond the home rings.
## Post along the cheapest walk. Return the number of new guards and
## the number of pairs still short of the target.
func _seal_rivals(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, stands: Dictionary, held: PackedByteArray, level: int) -> Vector2i:
	var players := _starts.size()
	var required := 3 if _ring_mask.is_empty() else 2
	var rings := _castle_rings(placement)
	var posted := 0
	var left := 0
	for from in players:
		for to in range(from + 1, players):
			var done := false
			for attempt in 4:
				var walk := _fewest_fights(placement, held, rings[from], rings[to], required - 1)
				if walk.is_empty() or int(walk.fights) >= required:
					done = true
					break
				var path: Array[Vector2i] = walk.path
				var free: Array[Vector2i] = []
				for at: Vector2i in path:
					if held[_index(at)] == 0 and _zone_label[_index(at)] >= players: free.append(at)
				var middle := path.size() / 2
				free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return absi(path.find(a) - middle) < absi(path.find(b) - middle))
				if _guard_near(placement, travel, objects, stands, held, free, level) != NO_SPOT:
					posted += 1
					continue
				# Two start pockets can touch, as on a small map; the gate
				# then stands between them.
				var inner: Array[Vector2i] = []
				for at: Vector2i in path:
					if held[_index(at)] == 0 and not at in free: inner.append(at)
				inner.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return absi(path.find(a) - middle) < absi(path.find(b) - middle))
				if _guard_near(placement, travel, objects, stands, held, inner, level) != NO_SPOT:
					posted += 1
					continue
				if int(walk.fights) == 0 and _plug_cells(placement, objects, stands, held, free, rings): continue
				# A broad path can have several disjoint ways around a guard.
				if int(walk.fights) == 0 and _valued() and _rival_fallback(placement, travel, objects, stands, held, path, rings[from], rings[to], level):
					posted += 1
					continue
				break
			if not done: left += 1
	return Vector2i(posted, left)

## Version 18: a wide crossing may need several posts. Try the middle
## of the free walk and then each new detour. Keep only the posts whose
## removal would let one castle reach the other without a fight.
func _rival_fallback(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, stands: Dictionary, held: PackedByteArray, path: Array[Vector2i], from: Array, to: Array, level: int) -> bool:
	var grid: ELAdventureGrid = placement.grid
	if not _openings_stay_free(placement, held, NO_SPOT): return false
	var blocked := held.duplicate()
	var posts: Array[Vector2i] = []
	for attempt in 8:
		var middle := path.size() / 2
		var order := path.duplicate()
		order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return absi(path.find(a) - middle) < absi(path.find(b) - middle))
		var tried := {}
		var walks := {}
		var best := NO_SPOT
		# A wide crossing may need several guards. Look for room both
		# around existing encounters and around the rest of this plan.
		var fallback := NO_SPOT
		for target: Vector2i in order:
			for delta: Vector2i in [Vector2i.ZERO] + ELInterception.DIRECTIONS:
				var at := target + delta
				if tried.has(at): continue
				tried[at] = true
				if at.x < 2 or at.y < 2 or at.x >= _map.width - 2 or at.y >= _map.height - 2 or not placement._land(at): continue
				if grid.actor_blockers[_index(at)] > 0 or _gate_apron[_index(at)] != 0 or grid.naval_links.has(_index(at)): continue
				if posts.any(func(other: Vector2i) -> bool: return maxi(absi(other.x - at.x), absi(other.y - at.y)) <= 2): continue
				if _crowded(grid, at) or not placement._body_leaves_route(at): continue
				if not target in ELInterception.flood(grid, at, 2): continue
				var close: bool = config.version >= SCENERY_BUDGET_VERSION and (_crowded(grid, at, 3)
					or posts.any(func(other: Vector2i) -> bool: return maxi(absi(other.x - at.x), absi(other.y - at.y)) <= 3))
				if close and fallback != NO_SPOT: continue
				if not _openings_stay_free(placement, blocked, at, walks): continue
				if close:
					fallback = at
					continue
				best = at
				break
			if best != NO_SPOT: break
		if best == NO_SPOT: best = fallback
		if best == NO_SPOT: return false
		posts.append(best)
		for cell: Vector2i in ELInterception.flood(grid, best, 2): blocked[_index(cell)] = 1
		var walk := _fewest_fights(placement, blocked, from, to, 0)
		if walk.is_empty(): break
		path = walk.path
		if attempt == 7: return false
	for at: Vector2i in posts:
		var zone := ELInterception.flood(grid, at, 2)
		for cell: Vector2i in zone: blocked[_index(cell)] = held[_index(cell)]
		if _fewest_fights(placement, blocked, from, to, 0).is_empty(): continue
		_post_gate(placement, travel, objects, stands, at, level)
		for cell: Vector2i in zone:
			held[_index(cell)] = 1
			blocked[_index(cell)] = 1
	_remark_openings(placement, held)
	return true

## For each cell, the fewest creature zones a walk from a castle enters to
## reach it, or -1 where none reaches. When testing a change to the
## guards, return an empty array as soon as a site becomes easier.
func _fights_from_castles(placement: RefCounted, held: PackedByteArray, beside := PackedByteArray(), lowest := PackedInt32Array()) -> PackedInt32Array:
	var grid: ELAdventureGrid = placement.grid
	var width := _map.width
	var height := _map.height
	var naval := grid.naval
	var cost := PackedInt32Array()
	cost.resize(_map.width * _map.height)
	cost.fill(-1)
	var front: Array[Vector2i] = []
	for ring: Array in _castle_rings(placement):
		for at: Vector2i in ring:
			if held[_index(at)] != 0: continue
			cost[_index(at)] = 0
			front.append(at)
	var level := 0
	var back: Array[Vector2i] = []
	var head := 0
	while head < front.size() or not back.is_empty():
		if head >= front.size():
			front = back
			back = []
			head = 0
			level += 1
		var at: Vector2i = front[head]
		head += 1
		var offset_at := at.y * width + at.x
		if cost[offset_at] != level: continue
		var free_here := held[offset_at] == 0
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := at + delta
			if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height: continue
			var offset := next.y * width + next.x
			var step := int(held[offset] != 0 and free_here)
			if cost[offset] >= 0 and cost[offset] <= level + step: continue
			if grid.land.is_point_solid(next): continue
			if naval:
				if grid.naval_water[offset] != 0: continue
				if (grid.naval_water[offset_at] != 0 or (delta.x != 0 and delta.y != 0)) and not ELFirstNaval.connected(grid, at, next, true, true): continue
			# A cheaper path to even one protected approach rules
			# out the proposed move, regardless of the remaining flood.
			if not lowest.is_empty() and beside[offset] != 0 and lowest[offset] > level + step:
				return PackedInt32Array()
			cost[offset] = level + step
			(back if step == 1 else front).append(next)
	return cost

## The walk between two sets of cells that enters the fewest creature zones,
## as {path, fights}, or {} when none.
func _fewest_fights(placement: RefCounted, held: PackedByteArray, from: Array, to: Array, limit := 0x7fff) -> Dictionary:
	var grid: ELAdventureGrid = placement.grid
	var width := _map.width
	var height := _map.height
	var naval := grid.naval
	var area := _map.width * _map.height
	var cost := PackedInt32Array()
	cost.resize(area)
	cost.fill(-1)
	var previous := PackedInt32Array()
	previous.resize(area)
	previous.fill(-1)
	var goal := {}
	for at: Vector2i in to: goal[_index(at)] = true
	var front: Array[Vector2i] = []
	var back: Array[Vector2i] = []
	for at: Vector2i in from:
		cost[_index(at)] = int(held[_index(at)] != 0)
		(back if held[_index(at)] != 0 else front).append(at)
	var level := 0
	var head := 0
	while head < front.size() or not back.is_empty():
		if head >= front.size():
			front = back
			back = []
			head = 0
			level += 1
			if level > limit: break
		var at: Vector2i = front[head]
		head += 1
		var offset_at := at.y * width + at.x
		var here := cost[offset_at]
		if here != level: continue
		if goal.has(offset_at):
			var path: Array[Vector2i] = []
			var offset := offset_at
			while offset >= 0:
				path.append(Vector2i(offset % _map.width, offset / _map.width))
				offset = previous[offset]
			path.reverse()
			return {"path": path, "fights": here}
		var free_here := held[offset_at] == 0
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := at + delta
			if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height: continue
			var offset := next.y * width + next.x
			var step := int(held[offset] != 0 and free_here)
			var total := here + step
			if total > limit or (cost[offset] >= 0 and cost[offset] <= total): continue
			if grid.land.is_point_solid(next): continue
			if naval:
				if grid.naval_water[offset] != 0: continue
				if (grid.naval_water[offset_at] != 0 or (delta.x != 0 and delta.y != 0)) and not ELFirstNaval.connected(grid, at, next, true, true): continue
			cost[offset] = total
			previous[offset] = offset_at
			(back if step == 1 else front).append(next)
	return {}

## Trees or rocks close the lane across the first of the cells they can: a
## clump over the ground a creature's zone there would take, off the roads,
## harbors and site approaches, as long as every castle and site stays
## reachable and every home keeps its fight-free walks.
func _plug_cells(placement: RefCounted, objects: Dictionary, stands: Dictionary, held: PackedByteArray, cells: Array[Vector2i], rings: Array) -> bool:
	var grid: ELAdventureGrid = placement.grid
	var fillers := _single_fillers()
	var targets := _plug_targets(placement, objects, rings)
	for cell: Vector2i in cells.slice(0, 12):

		if not placement._land(cell): continue
		var clump: Array[Vector2i] = []
		var fits := true
		for at: Vector2i in ELInterception.flood(grid, cell, 2):
			var offset := _index(at)
			if _reserved_route(offset) or _gate_apron[offset] != 0 or stands.has(at) or _occupied[offset] != 0 or (_guard_safe[offset] != 0 and not _ring_gating) \
					or grid.naval_links.has(offset) or grid.actor_blockers[offset] != 0 or fillers.get(_cell_ground(at), []).is_empty():
				fits = false
				break
			clump.append(at)
		if not fits or clump.size() > 6: continue
		for at: Vector2i in clump:
			grid.land.set_point_solid(at, true)
			grid.blockers[_index(at)] += 1
		# The clump must close the lane: around it the two sides part.
		if _sides_parted(placement, cell, clump) and _all_reachable(placement, rings[0], targets) and _openings_stay_free(placement, held, NO_SPOT):
			for at: Vector2i in clump:
				var pool: Array = fillers[_cell_ground(at)]
				var entry: Dictionary = pool[_next(pool.size())]
				_place("terrain_objects", entry.name, at, entry.row, 0, "", [], {}, _next(4) * 4)
			report.zone_plugs = int(report.get("zone_plugs", 0)) + 1
			return true
		for at: Vector2i in clump:
			grid.land.set_point_solid(at, false)
			grid.blockers[_index(at)] -= 1
	return false

## Version 18: closes a way out of a start pocket that is too wide for one
## gate: across the way, a few steps either side of where it leaves the
## pocket, a line of single props leaves a gap three cells wide, and a gate
## stands in the gap. Roads stay open, so the gap takes the road when there
## is one. True when the gate holds the way and every castle, site and
## opening stays reachable.
func _narrow_and_gate(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, stands: Dictionary, held: PackedByteArray, path: Array[Vector2i], rings: Array, level: int) -> bool:
	var grid: ELAdventureGrid = placement.grid
	var fillers := _single_fillers()
	var targets := _plug_targets(placement, objects, rings)
	var tries := 0
	for back in range(0, mini(10, path.size() - 1)):
		var at: Vector2i = path[path.size() - 1 - back]
		var heading: Vector2i = path[path.size() - back] - at if back > 0 else at - path[path.size() - 2]
		var axes: Array[Vector2i] = []
		if heading.x != 0: axes.append(Vector2i(0, 1))
		if heading.y != 0: axes.append(Vector2i(1, 0))
		for across: Vector2i in axes:
			var line: Array[Vector2i] = [at]
			for sign: int in [1, -1]:
				for step in range(1, 10):
					var cell: Vector2i = at + across * step * sign
					if not grid.contains(cell) or not placement._land(cell) or grid.land.is_point_solid(cell): break
					line.append(cell)
			if line.size() < 4 or line.size() > 17: continue
			line.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
			# The gap takes every road cell; else any place a gate may stand,
			# nearest the middle first.
			var roads: Array[int] = []
			for index in line.size():
				if _map.roads[_index(line[index])] != 0: roads.append(index)
			if not roads.is_empty() and roads.back() - roads.front() > 2: continue
			var middles: Array[int] = []
			for index in line.size(): middles.append(index)
			var center := line.size() / 2
			middles.sort_custom(func(a: int, b: int) -> bool: return absi(a - center) < absi(b - center) if absi(a - center) != absi(b - center) else a < b)
			var middle := -1
			var gate := NO_SPOT
			var fill: Array[Vector2i] = []
			_gate_room = 2
			for option: int in middles:
				if not roads.is_empty() and (absi(roads.front() - option) > 1 or absi(roads.back() - option) > 1): continue
				if not _gate_refusal(placement, line[option], stands, true).is_empty(): continue
				var cells: Array[Vector2i] = []
				var fits := true
				for index in line.size():
					if absi(index - option) <= 1: continue
					var cell: Vector2i = line[index]
					var offset := _index(cell)
					if _reserved_route(offset) or _gate_apron[offset] != 0 or stands.has(cell) or _occupied[offset] != 0 or (_guard_safe[offset] != 0 and not _ring_gating) \
							or grid.naval_links.has(offset) or grid.actor_blockers[offset] != 0 or fillers.get(_cell_ground(cell), []).is_empty():
						fits = false
						break
					cells.append(cell)
				if not fits: continue
				middle = option
				gate = line[option]
				fill = cells
				break
			if middle < 0: continue
			tries += 1
			if tries > 6: return false
			for cell: Vector2i in fill:
				grid.land.set_point_solid(cell, true)
				grid.blockers[_index(cell)] += 1
			var zone := ELInterception.flood(grid, gate, 2)
			var added: Array[int] = []
			for cell: Vector2i in zone:
				if held[_index(cell)] == 0:
					held[_index(cell)] = 1
					added.append(_index(cell))
			var works: bool = not placement.crossing(gate).is_empty() and _all_reachable(placement, rings[0], targets) and _openings_stay_free(placement, held, NO_SPOT)
			for cell: int in added: held[cell] = 0
			if works:
				for cell: Vector2i in fill:
					var pool: Array = fillers[_cell_ground(cell)]
					var entry: Dictionary = pool[_next(pool.size())]
					_place("terrain_objects", entry.name, cell, entry.row, 0, "", [], {}, _next(4) * 4)
				_post_gate(placement, travel, objects, stands, gate, level)
				for cell: Vector2i in zone: held[_index(cell)] = 1
				report.narrowed_ways = int(report.get("narrowed_ways", 0)) + 1
				return true
			for cell: Vector2i in fill:
				grid.land.set_point_solid(cell, false)
				grid.blockers[_index(cell)] -= 1
	return false

## The castles and the ground around every site, building and fort: what a
## tree that closes a lane must leave reachable.
func _plug_targets(placement: RefCounted, objects: Dictionary, rings: Array) -> Array[Array]:
	var grid: ELAdventureGrid = placement.grid
	var targets: Array[Array] = []
	for ring: Array in rings: targets.append(ring)
	for id: int in objects:
		var item: Dictionary = objects[id]
		if item.type != "object" or _site_kind(item).is_empty() and not item.group in ["forts", "buildings", "additional_buildings"]: continue
		var body := Rect2i(Vector2i(item.x, item.y), grid.footprints[id].size)
		var ring: Array[Vector2i] = []
		for y in range(body.position.y - 1, body.end.y + 1):
			for x in range(body.position.x - 1, body.end.x + 1):
				var at := Vector2i(x, y)
				if not body.has_point(at) and placement._land(at): ring.append(at)
		if not ring.is_empty(): targets.append(ring)
	return targets

## Version 18: trees close the rest of a crossing a gate already holds in
## part, so that a wide crossing gets one gate, not a row of them, as in the
## stock maps where no two creatures stand side by side. Every cell left must
## take a tree, and every castle and site must stay reachable.
func _fill_gap(placement: RefCounted, objects: Dictionary, stands: Dictionary, held: PackedByteArray, gap: Array[Vector2i]) -> bool:
	var grid: ELAdventureGrid = placement.grid
	var fillers := _single_fillers()
	# Ground already under an object stays as it is.
	var cells := gap.filter(func(at: Vector2i) -> bool: return placement._land(at) and _occupied[_index(at)] == 0)
	if cells.is_empty(): return true
	for at: Vector2i in cells:
		var offset := _index(at)
		if _reserved_route(offset) or _gate_apron[offset] != 0 or _occupied[offset] != 0 or (_guard_safe[offset] != 0 and not _ring_gating) \
				or grid.naval_links.has(offset) or grid.actor_blockers[offset] != 0 or fillers.get(_cell_ground(at), []).is_empty():
			return false
	for at: Vector2i in cells:
		grid.land.set_point_solid(at, true)
		grid.blockers[_index(at)] += 1
	var rings := _castle_rings(placement)
	if _all_reachable(placement, rings[0], _plug_targets(placement, objects, rings)) and _openings_stay_free(placement, held, NO_SPOT):
		for at: Vector2i in cells:
			var pool: Array = fillers[_cell_ground(at)]
			var entry: Dictionary = pool[_next(pool.size())]
			_place("terrain_objects", entry.name, at, entry.row, 0, "", [], {}, _next(4) * 4)
		report.zone_fills = int(report.get("zone_fills", 0)) + 1
		return true
	for at: Vector2i in cells:
		grid.land.set_point_solid(at, false)
		grid.blockers[_index(at)] -= 1
	return false

## Whether the ground around a closed clump falls into two or more parts of
## some size within a few steps of it.
func _sides_parted(placement: RefCounted, center: Vector2i, clump: Array[Vector2i]) -> bool:
	var bounds := Rect2i(center - Vector2i.ONE * 5, Vector2i.ONE * 11)
	var fringe := {}
	for at: Vector2i in clump:
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var near := at + delta
			if bounds.has_point(near) and placement._land(near): fringe[near] = true
	var parts := 0
	var seen := {}
	for start: Vector2i in fringe:
		if seen.has(start): continue
		var region: Array[Vector2i] = [start]
		seen[start] = true
		var head := 0
		while head < region.size():
			var at := region[head]
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if seen.has(next) or not bounds.has_point(next) or not placement._land(next): continue
				seen[next] = true
				region.append(next)
		if region.size() >= 8: parts += 1
	return parts >= 2

## Whether a walk from the cells, creatures ignored, reaches each target.
func _all_reachable(placement: RefCounted, from: Array, targets: Array[Array]) -> bool:
	var grid: ELAdventureGrid = placement.grid
	var reached := PackedByteArray()
	reached.resize(_map.width * _map.height)
	var queue: Array[Vector2i] = []
	for at: Vector2i in from:
		reached[_index(at)] = 1
		queue.append(at)
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := cell + delta
			if not grid.contains(next) or reached[_index(next)] != 0: continue
			if grid.land.is_point_solid(next) and grid.actor_blockers[_index(next)] == 0: continue
			if config.naval and grid.naval_water[_index(next)] != 0: continue
			if config.naval and not ELFirstNaval.connected(grid, cell, next, true, true): continue
			reached[_index(next)] = 1
			queue.append(next)
	return targets.all(func(ring: Array) -> bool: return ring.any(func(at: Vector2i) -> bool: return reached[_index(at)] != 0))

## Whether every home still walks to its opening sites without a fight with
## a creature at the cell. A search that tries many cells against the same
## zones can keep one path to each reachable target. An extra guard
## cannot open a blocked path. Only a guard crossing a saved path
## can change how many targets are still reachable.
func _openings_stay_free(placement: RefCounted, held: PackedByteArray, at: Vector2i, cache: Variant = null) -> bool:
	var grid: ELAdventureGrid = placement.grid
	var freed := 0
	var blocked := held
	var zone: Array[Vector2i] = []
	if at != NO_SPOT:
		blocked = held.duplicate()
		zone = ELInterception.flood(grid, at, 2)
		for cell: Vector2i in zone: blocked[_index(cell)] = 1
	for home in _starts.size():
		var walk: Array = []
		if cache != null and at != NO_SPOT:
			if not cache.has(home): cache[home] = _opening_walk(placement, held, _starts[home], true)
			var paths: PackedByteArray = cache[home][2]
			if zone.all(func(cell: Vector2i) -> bool: return paths[_index(cell)] == 0): walk = cache[home]
		if walk.is_empty(): walk = _opening_walk(placement, blocked, _starts[home])
		# While the rings close, what was free before the gate stays free;
		# a pile already behind a creature does not stop every gate.
		if _ring_gating:
			freed += int(walk[0])
			continue
		if int(walk[0]) < int(walk[1]): return false
	if _ring_gating:
		_ring_count = freed
		return freed >= _ring_free
	return true

## A home's walk to its opening sites, castle and harbor around the blocked
## cells. Return the number reached, the total and an optional path mask.
func _opening_walk(placement: RefCounted, blocked: PackedByteArray, start: Dictionary, keep_paths := false) -> Array:
	var grid: ELAdventureGrid = placement.grid
	var bodies: Array[Rect2i] = []
	for id: int in _opening_targets(start) + [start.castle_id]:
		var item: Dictionary = _map.objects[id]
		bodies.append(Rect2i(Vector2i(item.x, item.y), Vector2i(grid.footprints.get(id, {}).get("size", Vector2i.ONE))).grow(1))
	# The home's harbor too, for its ships.
	for port: Dictionary in _ports:
		# Version 18: the harbor stands past the ring's gates like the
		# home's other sites.
		if int(port.owner) == int(start.player) and not _ring_gating: bodies.append(Rect2i(Vector2i(port.land[0], port.land[1]), Vector2i.ONE))
	# Each cell that reaches a body; the walk stops once all are reached.
	var goal := {}
	for index in bodies.size():
		var body := bodies[index]
		for y in range(body.position.y, body.end.y):
			for x in range(body.position.x, body.end.x):
				if grid.contains(Vector2i(x, y)): goal.get_or_add(_index(Vector2i(x, y)), []).append(index)
	var found := {}
	var origin := Vector2i(start.x, start.y)
	var reached := PackedByteArray()
	reached.resize(_map.width * _map.height)
	reached[_index(origin)] = 1
	var queue: Array[Vector2i] = [origin]
	var head := 0
	var width := _map.width
	var height := _map.height
	var back := PackedInt32Array()
	var paths := PackedByteArray()
	if keep_paths:
		back.resize(reached.size())
		back[_index(origin)] = -1
		paths.resize(reached.size())
	while head < queue.size() and found.size() < bodies.size():
		var cell := queue[head]
		head += 1
		var point := cell.y * width + cell.x
		for index: int in goal.get(point, []):
			if found.has(index): continue
			found[index] = true
			if keep_paths:
				var previous := point
				while previous >= 0 and paths[previous] == 0:
					paths[previous] = 1
					previous = back[previous]
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := cell + delta
			if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height: continue
			var offset := next.y * width + next.x
			if reached[offset] != 0 or blocked[offset] != 0 or grid.land.is_point_solid(next): continue
			if grid.naval and (grid.naval_water[offset] != 0 or not ELFirstNaval.connected(grid, cell, next, true, true)): continue
			if keep_paths: back[offset] = point
			reached[offset] = 1
			queue.append(next)
	return [found.size(), bodies.size(), paths]

## Version 18: whether another creature or a hero stands within two cells.
## In the stock missions no creature stands that near another, so their
## zones never overlap; three cells apart they still meet edge to edge.
func _crowded(grid: ELAdventureGrid, at: Vector2i, radius := -1) -> bool:
	if not _valued(): return false
	if radius < 0: radius = _gate_room
	var w := _map.width
	var center := _index(at)
	var left := maxi(0, at.x - radius)
	var right := mini(w, at.x + radius + 1)
	for y in range(maxi(0, at.y - radius), mini(_map.height, at.y + radius + 1)):
		for i in range(y * w + left, y * w + right):
			if i != center and grid.actor_blockers[i] > 0: return true
	return false

## Prefer space between encounters. A narrow isthmus can still require
## two neighboring posts, so retain every legal fallback in score order.
func _spaced_posts(grid: ELAdventureGrid, spots: Array) -> Array:
	if config.version < SCENERY_BUDGET_VERSION or _gate_room >= 3: return spots
	var roomy := []
	var close := []
	for at: Vector2i in spots:
		if _crowded(grid, at, 3): close.append(at)
		else: roomy.append(at)
	roomy.append_array(close)
	return roomy

## Whether a gate guard may stand here: open ground off the opening ways
## and harbors, where the hero can walk around its tile, and whose zone
## stays off any site another creature guards.
func _gate_spot(placement: RefCounted, at: Vector2i, stands: Dictionary, near_ways := false) -> bool:
	return _gate_refusal(placement, at, stands, near_ways).is_empty()

## Why a gate guard may not stand at the cell, or "".
func _gate_refusal(placement: RefCounted, at: Vector2i, stands: Dictionary, near_ways := false) -> String:
	var grid: ELAdventureGrid = placement.grid
	if at.x < 2 or at.y < 2 or at.x >= _map.width - 2 or at.y >= _map.height - 2 or not placement._land(at): return "no ground"
	if grid.actor_blockers[_index(at)] > 0: return "creature"
	if _crowded(grid, at): return "crowded"
	if _gate_apron[_index(at)] != 0: return "harbor"
	if not _hidden_posts.is_empty() and _hidden_posts[_index(at)] != 0: return "behind building"
	# Version 18: only the ring's gates stand in a castle's clearing, and
	# none so near the castle that it would wall the castle in.
	if not _ring_inside.is_empty() and _ring_inside[_index(at)] != 0:
		if not _ring_gating: return "clearing"
		for start: Dictionary in _starts:
			var castle := int(start.castle_id)
			var body := Rect2i(Vector2i(_map.objects[castle].x, _map.objects[castle].y), grid.footprints.get(castle, {}).get("size", Vector2i.ONE))
			if body.grow(3).has_point(at): return "castle"
	if _guard_safe[_index(at)] != 0 and not _ring_gating: return "opening way"
	for delta: Vector2i in ELInterception.DIRECTIONS:
		if grid.naval_links.has(_index(at + delta)): return "harbor"
		if _guard_safe[_index(at + delta)] != 0 and not near_ways and not _ring_gating: return "opening way"
	if not placement._body_leaves_route(at): return "blocks the way"
	if ELInterception.flood(grid, at, 2).any(func(cell: Vector2i) -> bool: return (stands.get(cell, []) as Array).any(func(id: int) -> bool: return _reward_guards.has(id))): return "guarded site"
	return ""

## Covers every open cell of a crossing with gate guards' zones, at most
## four guards; returns "" or why a cell stays open.
func _hold_gap(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, stands: Dictionary, gap: Dictionary, level: int, held: PackedByteArray) -> String:
	var grid: ELAdventureGrid = placement.grid
	var center: Vector2i = gap.center
	for posted in 4:
		var remaining: Array[Vector2i] = []
		for cell: int in gap.cells:
			if held[cell] == 0: remaining.append(Vector2i(cell % _map.width, cell / _map.width))
		if remaining.is_empty(): return ""
		if posted > 0 and _valued() and _fill_gap(placement, objects, stands, held, remaining): return ""
		remaining.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(center) < b.distance_squared_to(center))
		var target := remaining[0]
		var best := NO_SPOT
		var best_count := 0
		var on_ways := false
		var reason := "no ground"
		# Leave cramped crossings to the rival-route pass. Try opening
		# paths only after checking all the other spots.
		_gate_room = 4
		var walks := {}
		for near_ways in 2:
			for y in range(target.y - 1, target.y + 2):
				for x in range(target.x - 1, target.x + 2):
					var at := Vector2i(x, y)
					var refusal := _gate_refusal(placement, at, stands, near_ways == 1)
					if not refusal.is_empty():
						if refusal != "no ground": reason = refusal
						continue
					var zone := ELInterception.flood(grid, at, 2)
					if not target in zone: continue
					if near_ways == 1 and not _openings_stay_free(placement, held, at, walks):
						reason = "opening way"
						continue
					var count := remaining.filter(func(cell: Vector2i) -> bool: return cell in zone).size()
					if count > best_count or (count == best_count and best != NO_SPOT and at.distance_squared_to(target) < best.distance_squared_to(target)):
						best = at
						best_count = count
			if best != NO_SPOT:
				on_ways = near_ways == 1
				break
		_gate_room = 2
		if best == NO_SPOT: return reason
		_post_gate(placement, travel, objects, stands, best, level)
		for cell: Vector2i in ELInterception.flood(grid, best, 2): held[_index(cell)] = 1
		if on_ways: _remark_openings(placement, held)
	return "too wide"

## Splits the land into zones by walking distance: each home's start zone
## reaches a little past its farthest opening site, the rest of the land
## goes to the nearest castle, and the Unique sites have the middle.
func _zone_labels(placement: RefCounted, objects: Dictionary) -> void:
	var grid: ELAdventureGrid = placement.grid
	var area := _map.width * _map.height
	var players := _starts.size()
	var walks: Array[PackedInt32Array] = []
	for start: Dictionary in _starts: walks.append(_walk_from(placement, Vector2i(start.x, start.y)))
	_zone_reach.clear()
	for index in players:
		var start: Dictionary = _starts[index]
		var farthest := 5
		# Include the starting economy and the paths to its rewards.
		for id: int in _opening_targets(start):
			if not objects.has(id): continue
			var item: Dictionary = objects[id]
			var body := Rect2i(Vector2i(item.x, item.y), grid.footprints[id].size).grow(1)
			var near := -1
			for y in range(body.position.y, body.end.y):
				for x in range(body.position.x, body.end.x):
					var steps := walks[index][_index(Vector2i(x, y))] if grid.contains(Vector2i(x, y)) else -1
					if steps >= 0 and (near < 0 or steps < near): near = steps
			farthest = maxi(farthest, near)
		_zone_reach.append(farthest + 3)
	var centers: Array[Vector2i] = []
	for id: int in objects:
		if str(objects[id].name).begins_with("Unique") and objects[id].group in ["factories", "laboratories"]: centers.append(Vector2i(objects[id].x, objects[id].y))
	var mid := NO_SPOT
	if not centers.is_empty():
		var sum := Vector2.ZERO
		for at: Vector2i in centers: sum += Vector2(at)
		mid = Vector2i((sum / centers.size()).round())
	var radius := maxi(9, _map.width / 10)
	# The opening ways, and three steps to either side of them, belong to
	# the start zone, so no gate has to stand beside one.
	var near_way := PackedByteArray()
	near_way.resize(area)
	var queue: Array[Vector2i] = []
	var depth := PackedInt32Array()
	depth.resize(area)
	depth.fill(-1)
	for offset in area:
		if _guard_safe[offset] != 0:
			depth[offset] = 0
			queue.append(Vector2i(offset % _map.width, offset / _map.width))
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		near_way[_index(at)] = 1
		if depth[_index(at)] >= 3: continue
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := at + delta
			if not placement._land(next) or depth[_index(next)] >= 0: continue
			depth[_index(next)] = depth[_index(at)] + 1
			queue.append(next)
	_zone_label.resize(area)
	_zone_label.fill(-1)
	for offset in area:
		var best := -1
		for index in players:
			var steps := walks[index][offset]
			if steps >= 0 and (best < 0 or steps < walks[best][offset]): best = index
		if best < 0: continue
		if walks[best][offset] <= _zone_reach[best] or near_way[offset] != 0 or (_valued() and _gate_apron[offset] != 0): _zone_label[offset] = best
		elif mid != NO_SPOT and Vector2i(offset % _map.width, offset / _map.width).distance_squared_to(mid) <= radius * radius: _zone_label[offset] = 2 * players
		else: _zone_label[offset] = best + players

## Version 18: woods close most lanes across a zone border, as the stock
## missions' masses do, and leave a few crossings for the gate guards: three
## out of each start zone into its own land, two between neighbors' lands
## and two into the middle; none from a start zone straight into another
## player's land. A crossing left open is narrowed to three cells. Cells a
## road, a kept way, an opening way, a harbor or a site's approach use stay
## open. Where closing a lane shuts a site off, it opens again.
func _wall_zones() -> bool:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects): return true
	_protect_own_openings(grid)
	var placement := EncounterPlacement.new(grid, _guard_safe, _scenery_paths)
	_zone_labels(placement, objects)
	var players := _starts.size()
	var w := _map.width
	var stands := _site_stands(placement, objects, {})
	var harbors := {}
	for port: Dictionary in _ports: harbors[_index(Vector2i(port.land[0], port.land[1]))] = true
	# Border cells by pair of zones, grouped into crossings.
	var pair_of := {}
	for offset in w * _map.height:
		var label := _zone_label[offset]
		var at := Vector2i(offset % w, offset / w)
		if label < 0 or not placement._land(at): continue
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var near := at + delta
			if not placement._land(near): continue
			var other := _zone_label[_index(near)]
			if other < 0 or other == label: continue
			pair_of[offset] = Vector2i(mini(label, other), maxi(label, other))
			break
	var crossings: Array[Dictionary] = []
	var seen := {}
	var cells: Array = pair_of.keys()
	cells.sort()
	for offset: int in cells:
		if seen.has(offset): continue
		var pair: Vector2i = pair_of[offset]
		var group: Array[int] = [offset]
		seen[offset] = true
		var head := 0
		while head < group.size():
			var at := Vector2i(group[head] % w, group[head] / w)
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var near := _index(at + delta) if _inside(at + delta) else -1
				if near < 0 or seen.has(near) or not pair_of.has(near) or pair_of[near] != pair: continue
				seen[near] = true
				group.append(near)
		var kept: Array[int] = []
		var road := -1
		# Protect approaches at outer crossings. At home the important
		# routes are the castle doors, harbors and measured frontier paths.
		var pocket := pair.x < players
		for cell: int in group:
			if _reserved_route(cell) or _guard_safe[cell] != 0 or harbors.has(cell) or _gate_apron[cell] != 0 \
					or (not pocket and stands.has(Vector2i(cell % w, cell / w))):
				kept.append(cell)
			if road < 0 and _map.roads[cell] != 0: road = cell
		var center: int = road if road >= 0 else (kept[0] if not kept.is_empty() else group[group.size() / 2])
		var score := (100.0 if road >= 0 else 0.0) + (40.0 if not kept.is_empty() else 0.0) + group.size() * 0.1 + _hash(group[0] % w, group[0] / w, 7121)
		crossings.append({"pair": pair, "cells": group, "kept": kept, "center": center, "score": score})
	crossings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	var quota := {}
	var fillers := _single_fillers()
	var walls: Array[Dictionary] = []
	for crossing: Dictionary in crossings:
		var pair: Vector2i = crossing.pair
		var allowed := 0
		if pair.y == pair.x + players and pair.x < players: allowed = 2
		elif pair.x >= players: allowed = 2
		var center := Vector2i(int(crossing.center) % w, int(crossing.center) / w)
		var gap: bool = int(quota.get(pair, 0)) < allowed or not (crossing.kept as Array).is_empty()
		if gap: quota[pair] = int(quota.get(pair, 0)) + 1
		var first := _next_id
		var left: Array[int] = []
		for cell: int in crossing.cells:
			var at := Vector2i(cell % w, cell / w)
			var open: bool = cell in crossing.kept or (gap and maxi(absi(at.x - center.x), absi(at.y - center.y)) <= 1)
			var pool: Array = fillers.get(_cell_ground(at), [])
			if open or pool.is_empty() or _occupied[cell] != 0 or _reserved[cell] != 0:
				left.append(cell)
				continue
			var entry: Dictionary = pool[_next(pool.size())]
			_place("terrain_objects", entry.name, at, entry.row, 0, "", [], {}, _next(4) * 4)
		var wall := {"first": first, "last": _next_id, "at": center, "pair": pair, "cells": left, "all": crossing.cells}
		if gap or not left.is_empty(): _zone_gaps.append({"cells": left, "center": center, "pair": pair})
		if _next_id > first: walls.append(wall)
	# A wall that shut a site off opens again, the nearest first, and its
	# crossing gets a gate.
	var reopened := 0
	_strict_corners = true
	_site_mode = 2
	for attempt in walls.size() + 1:
		_unreached = NO_SPOT
		if _check_access(true): break
		if _unreached == NO_SPOT or walls.is_empty():
			_strict_corners = false
			_site_mode = 0
			return false
		walls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(_unreached) < b.at.distance_squared_to(_unreached))
		var wall: Dictionary = walls.pop_front()
		_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return int(item.permanent_id) < int(wall.first) or int(item.permanent_id) >= int(wall.last))
		_zone_gaps = _zone_gaps.filter(func(gap: Dictionary) -> bool: return gap.center != wall.at or gap.pair != wall.pair)
		_zone_gaps.append({"cells": wall.all, "center": wall.at, "pair": wall.pair})
		reopened += 1
	_strict_corners = false
	_site_mode = 0
	error = ""
	report.zone_walls = walls.size()
	report.zone_reopened = reopened
	return true

## Land steps from a cell on the finished grid, the guards ignored.
func _walk_from(placement: RefCounted, origin: Vector2i) -> PackedInt32Array:
	var steps := PackedInt32Array()
	steps.resize(_map.width * _map.height)
	steps.fill(-1)
	steps[_index(origin)] = 0
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := at + delta
			if not placement._land(next) or steps[_index(next)] >= 0: continue
			steps[_index(next)] = steps[_index(at)] + 1
			queue.append(next)
	return steps

## A gate guard: the zone's level, or the level of a site its zone covers if
## that is higher. A site that has a guard already keeps that one alone.
func _post_gate(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, stands: Dictionary, at: Vector2i, level: int) -> int:
	var held: Array[int] = []
	for cell: Vector2i in ELInterception.flood(placement.grid, at, 2):
		for id: int in stands.get(cell, []):
			if not id in held and not _reward_guards.has(id):
				held.append(id)
	level = maxi(level, _post_level(held, objects, _steps_at(travel, at)))
	var guard := _station_guard(placement.grid, at, level, _owner(at))
	for id: int in held: _reward_guards[id] = guard
	report.get_or_add("zone_gates", []).append(guard)
	return guard

## Version 18: each site's guard by the site's worth and the walk to it, the
## dearest sites first. One creature can stand over several sites, at the
## level of the dearest, and a site gets no second one.
func _post_valued_guards(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, opening: Dictionary, spaced: PackedByteArray, spacing: int) -> void:
	var stands := _site_stands(placement, objects, opening)
	var prizes := _reward_guards.keys()
	prizes.sort()
	for id: int in prizes:
		# A zone's gate has its level already.
		if not objects.has(_reward_guards[id]): continue
		var guard: Dictionary = objects[_reward_guards[id]]
		var at := Vector2i(guard.x, guard.y)
		var sites_held: Array[int] = [id]
		# A prize's guard also holds any site its zone touches.
		for cell: Vector2i in ELInterception.flood(placement.grid, at, 2):
			for other: int in stands.get(cell, []):
				if not _reward_guards.has(other):
					_reward_guards[other] = int(guard.uid)
					if config.version >= SCENERY_BUDGET_VERSION: sites_held.append(other)
		var value := _post_level(sites_held, objects, _steps_at(travel, at))
		_name_guard(int(guard.uid), _post_creature(placement.grid, at, value))
	# Leave more space around optional posts where many sites share a
	# small area. Otherwise one short path can feel like a line of guards.
	var minimum := 3 if _compact_homes else 2
	var roomy := spaced.duplicate()
	for uid: int in placement.grid.occupied:
		var cell: Vector2i = placement.grid.occupied[uid]
		_mark_square(spaced, cell, minimum)
		_mark_square(roomy, cell, 4)
	var sites: Array[Dictionary] = []
	for id: int in objects:
		var item: Dictionary = objects[id]
		if opening.has(id) or _reward_guards.has(id) or _site_kind(item).is_empty(): continue
		var at := Vector2i(item.x, item.y)
		# With zones, sites near a castle past the opening economy get guards
		# too, as the stock missions' near mines and shops have.
		if _zone_fights.is_empty():
			if _starts.any(func(start: Dictionary) -> bool: return at.distance_squared_to(Vector2i(start.x, start.y)) < 12 * 12): continue
		# A modest site past a zone's gate has that gate for its guard.
		if not _advanced_shop(item) and int(SITE_GUARDS[_site_kind(item)][0]) <= 3 and _behind_gate(placement, item): continue
		sites.append({"item": item, "worth": _site_level(item, -1)})
	sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.worth) > int(b.worth) if a.worth != b.worth else int(a.item.uid) < int(b.item.uid))
	for entry: Dictionary in sites:
		var site: Dictionary = entry.item
		if _reward_guards.has(site.uid): continue
		var start: Dictionary = _starts[_owner(Vector2i(site.x, site.y))]
		var spot: Dictionary = {}
		var shop := _advanced_shop(site)
		if shop and not _zone_fights.is_empty():
			for mask: PackedByteArray in [roomy, spaced]:
				spot = _tuckable_guard(placement, site, mask)
				if not spot.is_empty(): break
		for mask: PackedByteArray in [roomy, spaced]:
			if not spot.is_empty(): break
			if not _zone_fights.is_empty() and not shop: spot = _tuckable_guard(placement, site, mask)
			if spot.is_empty(): spot = placement.site_guard(site, Vector2i(start.x, start.y), mask)
		if spot.is_empty() or _gate_apron[_index(spot.guard)] != 0: continue
		if _guard_sites(placement, stands, objects, travel, spot.guard) < 0: continue
		if spot.full and site.group in ["artefacts", "global_spells"]: _gated_prizes[site.uid] = _reward_guards[site.uid]
		_mark_radius(spaced, spot.guard, spacing)
		_mark_square(roomy, spot.guard, 4)
		_mark_square(spaced, spot.guard, minimum)

## Version 18: a weak gate on each way out of each castle's ring of woods,
## keeping the piles and first scroll on the free side of the gates.
func _seal_rings() -> void:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects): return
	var placement := EncounterPlacement.new(grid, _guard_safe, _scenery_paths)
	var travel := _home_travel(placement)
	var opening := {}
	for start: Dictionary in _starts:
		for id: int in _opening_targets(start): opening[id] = true
	var before := {}
	for uid: int in grid.occupied: before[uid] = true
	_ring_gating = true
	var held := _held_cells(grid, objects)
	_ring_free = 0
	_openings_stay_free(placement, held, NO_SPOT)
	_ring_free = _ring_count
	var sealed := _seal_pockets(placement, travel, objects, _site_stands(placement, objects, opening), held, 2 + int(config.guards == "strong"))
	report.start_guards = int(report.get("start_guards", 0)) + _guard_free_starts(placement, travel, objects)
	_ring_gating = false
	for uid: int in grid.occupied:
		if not before.has(uid): _ring_gates[uid] = true
	report.ring_guards = int(report.get("ring_guards", 0)) + sealed.x
	report.ring_open = sealed.y
	_guard_frontier(placement, travel, objects, opening)
	# The last pass must leave the opening routes clear. Posting another
	# rival guard here could put it back on the route just opened.
	_free_openings()

## When measuring the ground behind the gates, a defeated guard's
## square is walkable too. The actor list still reserves the square
## for spacing. Held zones decide which exits are currently closed.
func _open_posts(grid: ELAdventureGrid) -> void:
	for uid: int in _ring_gates:
		if grid.occupied.has(uid): grid.land.set_point_solid(grid.occupied[uid], false)

## The last gate out of a clearing can also lead to a valuable shop.
## Look for a single post beyond the opening that cuts every shortcut
## to the prize. The player still needs all the starting economy and
## both harbor walks once the starter guards are gone.
func _guard_frontier(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary, opening: Dictionary) -> void:
	var grid: ELAdventureGrid = placement.grid
	var outside := _held_cells(grid, objects, true)
	_open_posts(grid)
	var stands := _site_stands(placement, objects, opening)
	var rings := _castle_rings(placement)
	var prizes: Array[int] = []
	for id: int in grid.footprints:
		if _advanced_shop(objects[id]) or objects[id].group == "artefacts": prizes.append(id)
	# A shortcut into the interior can otherwise expose several frozen
	# fire mines after just the starter fight. Leave home mines alone.
	if config.version >= SCENERY_BUDGET_VERSION:
		for id: int in grid.footprints:
			if not opening.has(id) and objects[id].group == "mines" and _site_kind(objects[id]) == "frozen_fire":
				prizes.append(id)
	for home in _starts.size():
		var reached := _free_ground(placement, outside, rings[home])
		for id: int in prizes:
			var item: Dictionary = objects[id]
			if not _beside_free(grid, reached, item): continue
			var body := Rect2i(Vector2i(item.x, item.y), grid.footprints[id].size)
			var side: Array[Vector2i] = []
			for cell: Vector2i in placement._cells(body.grow(1)):
				if not body.has_point(cell) and reached[_index(cell)] != 0: side.append(cell)
			var at := _frontier_crossing(placement, item, stands, outside, rings[home], side, reached)
			if at == NO_SPOT: at = _narrow_site(placement, body, side, outside)
			if at == NO_SPOT: continue
			_post_gate(placement, travel, objects, stands, at, _site_level(item, _steps_at(travel, at)))
			for cell: Vector2i in ELInterception.flood(grid, at, 2): outside[_index(cell)] = 1
			reached = _free_ground(placement, outside, rings[home])

## Try the approach first, then the narrow places leading to it. A guard
## belongs here only if a hero can no longer walk around the encounter.
func _frontier_crossing(placement: RefCounted, item: Dictionary, stands: Dictionary, outside: PackedByteArray, ring: Array, side: Array[Vector2i], reached: PackedByteArray) -> Vector2i:
	var grid: ELAdventureGrid = placement.grid
	var walk := _fewest_fights(placement, outside, ring, side, 0)
	var path: Array = walk.get("path", [])
	var spots := {}
	for index in range(path.size() - 1, maxi(-1, path.size() - 10), -1):
		var center: Vector2i = path[index]
		spots[center] = true
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var cell := center + delta
			if _inside(cell) and reached[_index(cell)] != 0: spots[cell] = true
	var tries := 0
	for at: Vector2i in _spaced_posts(grid, spots.keys()):
		if tries >= 12: break
		if not _gate_spot(placement, at, stands, true): continue
		tries += 1
		var blocked := outside.duplicate()
		for cell: Vector2i in ELInterception.flood(grid, at, 2): blocked[_index(cell)] = 1
		if _beside_free(grid, _free_ground(placement, blocked, ring), item): continue
		if _keeps_opening_routes(placement, blocked): return at
	return NO_SPOT

## At a site with two open sides a guard can be bypassed along the
## other wall. Close only the exposed rim, never a road, landing or
## starting route. Check that the short detour around the site remains
## connected and every starting item still has an approach.
func _narrow_site(placement: RefCounted, body: Rect2i, side: Array[Vector2i], outside: PackedByteArray) -> Vector2i:
	var grid: ELAdventureGrid = placement.grid
	var fixed: Array[Vector2i] = []
	for cell: Vector2i in side:
		var i := _index(cell)
		var shared := not _home_ways.is_empty() and _home_ways[i] == 2
		if _map.roads[i] != 0 or shared or _guard_safe[i] != 0 or grid.actor_blockers[i] != 0 \
				or _occupied[i] != 0 or _gate_apron[i] != 0 or grid.naval_links.has(i):
			fixed.append(cell)
	var options := []
	for at: Vector2i in placement._cells(body.grow(2)):
		if body.has_point(at) or not _gate_spot(placement, at, {}, true): continue
		var zone := ELInterception.flood(grid, at, 2)
		if not fixed.all(func(cell: Vector2i) -> bool: return cell in zone): continue
		var loose := side.filter(func(cell: Vector2i) -> bool: return cell not in zone)
		if loose.size() < side.size() and loose.size() <= 10: options.append({"at": at, "fill": loose})
	if options.is_empty(): return NO_SPOT
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.fill.size() < b.fill.size())
	var box := body.grow(4)
	var before := _local_parts(placement, box)
	var fillers := _single_fillers()
	for option: Dictionary in options.slice(0, 9):
		var at: Vector2i = option.at
		var fill: Array = option.fill
		if fill.any(func(cell: Vector2i) -> bool: return fillers.get(_cell_ground(cell), []).is_empty()): continue
		for cell: Vector2i in fill:
			grid.land.set_point_solid(cell, true)
			grid.blockers[_index(cell)] += 1
		var blocked := outside.duplicate()
		for cell: Vector2i in ELInterception.flood(grid, at, 2): blocked[_index(cell)] = 1
		if _local_parts(placement, box) <= before and placement._body_leaves_route(at) and _keeps_opening_routes(placement, blocked):
			for cell: Vector2i in fill:
				var pool: Array = fillers[_cell_ground(cell)]
				var entry: Dictionary = pool[_next(pool.size())]
				_place("terrain_objects", entry.name, cell, entry.row, 0, "", [], {}, _next(4) * 4)
			return at
		for cell: Vector2i in fill:
			grid.land.set_point_solid(cell, false)
			grid.blockers[_index(cell)] -= 1
	return NO_SPOT

func _keeps_opening_routes(placement: RefCounted, blocked: PackedByteArray) -> bool:
	if not _openings_stay_free(placement, blocked, NO_SPOT): return false
	if config.naval:
		for start: Dictionary in _starts:
			if not _two_harbors(_land_reach(placement.grid, Vector2i(start.x, start.y), blocked)): return false
	return true

## Use the smallest clearings that give all homes comparable starts.
## On an island, a different gate into the same woods can be enough.
## Consider only the local gates, never a frontier or a reward guard.
func _balance_gates(limit := 4) -> bool:
	if _ring_gates.is_empty(): return false
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects): return false
	var placement := EncounterPlacement.new(grid, _guard_safe, _scenery_paths)
	var held := _held_cells(grid, objects)
	var rings := _castle_rings(placement)
	var zones := {}
	for uid: int in _ring_gates:
		if not grid.occupied.has(uid): continue
		var point: Vector2i = grid.occupied[uid]
		zones[uid] = ELInterception.flood(grid, point, 2)
		grid.update_actor({"uid": uid, "x": point.x, "y": point.y, "type": "monster", "alive": false})
	var plans: Array[Dictionary] = []
	for home in _starts.size():
		var start: Dictionary = _starts[home]
		var gates := []
		for uid: int in zones:
			if _owner(zones[uid][0]) == home: gates.append(uid)
		var options := {}
		for mask in 1 << mini(gates.size(), limit):
			var blocked := held.duplicate()
			var remove: Array[int] = []
			for bit in mini(gates.size(), limit):
				if (mask & (1 << bit)) == 0: continue
				var uid: int = gates[bit]
				remove.append(uid)
				for at: Vector2i in zones[uid]: blocked[_index(at)] = 0
			var reached := _free_ground(placement, blocked, rings[home])
			if _free_pickups(start).any(func(id: int) -> bool: return not _beside_free(grid, reached, objects[id])): continue
			var free := 0
			for id: int in start.sites + start.rewards.slice(1):
				if _beside_free(grid, reached, objects[id]): free += 1
			var area := reached.count(1)
			if not options.has(free) or int(options[free].area) > area: options[free] = {"area": area, "remove": remove}
		if options.is_empty(): return false
		plans.append(options)
	# When a wide exit cannot be closed, removing the other players'
	# gates may give everyone their mines immediately. Try the next
	# layout first, keeping this option for the last wooded layout.
	for target in (4 if _layout_variant < 2 else 8):
		if plans.any(func(plan: Dictionary) -> bool: return not plan.has(target) and not plan.has(target + 1)): continue
		for plan: Dictionary in plans:
			var option: Dictionary = plan.get(target, plan.get(target + 1))
			for uid: int in option.remove: _drop_creature(uid)
		return true
	return false

## All castles keep their first scroll and piles, with at most one
## additional free starting site between the richest and poorest home.
## No two castles may share any fight-free ground.
func _fair_openings() -> bool:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects): return false
	var placement := EncounterPlacement.new(grid, _guard_safe, _scenery_paths)
	# Check both stages on the final grid. After the starter guards are
	# defeated, no outer guard should cut off an opening site.
	var outside := _held_cells(grid, objects, true)
	var held := outside.duplicate()
	for uid: int in _ring_gates:
		if not grid.occupied.has(uid): continue
		for cell: Vector2i in ELInterception.flood(grid, grid.occupied[uid], 2): held[_index(cell)] = 1
	# Require a way around each guard's tile as well. A starting site
	# must be accessible even while a hero occupies the cleared post.
	var rings := _castle_rings(placement)
	var counts: Array[int] = []
	# Count all visitable sites, even those outside the home economy.
	var sites: Array[Dictionary] = []
	for id: int in grid.footprints:
		var site: Dictionary = objects[id]
		if site.group in ["mines", "mana_nodes", "factories", "laboratories", "forts",
				"artefacts", "additional_buildings", "global_spells", "resource_cuts"]:
			sites.append(site)
	report.free_prizes = 0
	var visits: Array[int] = []
	var exposed := 0
	var shortcuts := 0
	for home in _starts.size():
		var start: Dictionary = _starts[home]
		var reached := _free_ground(placement, held, rings[home])
		var count := 0
		for site: Dictionary in sites:
			if not _beside_free(grid, reached, site): continue
			count += 1
			if site.group == "artefacts" or str(site.name).begins_with("Rare") or str(site.name).begins_with("Unique"):
				report.free_prizes += 1
		visits.append(count)
		for other in range(home + 1, _starts.size()):
			if rings[other].any(func(at: Vector2i) -> bool: return reached[_index(at)] != 0): return false
		for id: int in _free_pickups(start):
			if not objects.has(id) or not _beside_free(grid, reached, objects[id]): return false
		var free := 0
		var cleared := PackedByteArray()
		for id: int in start.sites + start.rewards.slice(1):
			if not objects.has(id): return false
			if _beside_free(grid, reached, objects[id]):
				free += 1
				continue
			if _ring_gates.is_empty(): return false
			if cleared.is_empty(): cleared = _free_ground(placement, outside, rings[home])
			if not _beside_free(grid, cleared, objects[id]): return false
		# A castle can have all its own sites in reach yet connect to
		# a rival once its starting gates are cleared.
		if config.version >= SCENERY_BUDGET_VERSION and cleared.is_empty() and not _ring_gates.is_empty():
			cleared = _free_ground(placement, outside, rings[home])
		if not cleared.is_empty():
			for other in range(home + 1, _starts.size()):
				if not rings[other].any(func(at: Vector2i) -> bool: return cleared[_index(at)] != 0): continue
				if config.version >= SCENERY_BUDGET_VERSION: shortcuts += 1
				else: exposed += 2
			for site: Dictionary in sites:
				if (site.group == "artefacts" or _advanced_shop(site)) and _beside_free(grid, cleared, site):
					exposed += 1
		# Both harbor walks must work after the starter gates are
		# cleared, without fighting a second, unrelated encounter.
		if config.naval:
			var land := _land_reach(grid, Vector2i(start.x, start.y), outside)
			if not _two_harbors(land): return false
		counts.append(free)
		# A cramped island may have room for a gate but no separate lair.
		if not start.has("opening_lair") and not objects.has(start.get("opening_guard", -1)):
			for uid: int in _ring_gates:
				if not grid.occupied.has(uid) or _owner(grid.occupied[uid]) != home: continue
				start.opening_guard = uid
				break
			if not objects.has(start.get("opening_guard", -1)): return false
	# Prefer a tighter spread beyond three incidental visits. The
	# home economy still has its own strict one-site limit below.
	report.free_visits = visits
	var excess := maxi(0, visits.max() - visits.min() - 3)
	report.opening_cost = 2 * (report.free_prizes + excess)
	if config.version >= SCENERY_BUDGET_VERSION:
		report.rival_shortcuts = shortcuts
		report.opening_cost = report.opening_cost * (1 + _starts.size() * (_starts.size() - 1) / 2) + 2 * shortcuts
	# Prefer a complete set of rare portals and at least one matched
	# frontier mine beyond the neutral ether source on crowded maps.
	if not report.get("rare_portals", true) or _starts[0].get("frontier_sites", []).size() < 2:
		report.opening_cost += 1
	report.opening_cost = report.opening_cost * OPENING_PRIORITY + mini(OPENING_PRIORITY - 1, exposed)
	return counts.max() - counts.min() <= 1

## Where the woods leave an extra way out, look along the actual free
## walks. A guard earns its place only if it cuts one of those walks off
## completely and leaves the first scroll and the three piles free.
func _guard_free_starts(placement: RefCounted, travel: PackedInt32Array, objects: Dictionary) -> int:
	var grid: ELAdventureGrid = placement.grid
	var stands := _site_stands(placement, objects, {})
	var rings := _castle_rings(placement)
	var held := _held_cells(grid, objects)
	var posted := 0
	# A shortcut may skip a castle's own shops and reach the next
	# player's mines, a fort or a contested shop beyond the woods.
	var targets: Array[int] = []
	for uid: int in _important:
		if objects.has(uid) and objects[uid].group in ["mines", "mana_nodes", "factories", "laboratories", "forts", "artefacts"]:
			targets.append(uid)
	for start: Dictionary in _starts:
		for uid: int in start.rewards.slice(1):
			if objects.has(uid): targets.append(uid)
	for home in _starts.size():
		var start: Dictionary = _starts[home]
		var home_sites: Array = start.sites + start.rewards.slice(1)
		for attempt in 4:
			var reached := _free_ground(placement, held, rings[home])
			var free: Array[int] = []
			var exposed := false
			for uid: int in targets:
				if not _beside_free(grid, reached, objects[uid]): continue
				if uid not in home_sites: exposed = true
				free.append(uid)
			if not exposed and free.size() <= 1: break
			var votes := {}
			for id: int in free:
				var item: Dictionary = objects[id]
				var body := Rect2i(Vector2i(item.x, item.y), grid.footprints[id].size)
				var side: Array[Vector2i] = []
				for at: Vector2i in placement._cells(body.grow(1)):
					if not body.has_point(at) and reached[_index(at)] != 0: side.append(at)
				var walk := _fewest_fights(placement, held, rings[home], side)
				var candidates := {}
				for at: Vector2i in walk.get("path", []):
					for y in range(at.y - 1, at.y + 2):
						for x in range(at.x - 1, at.x + 2):
							var point := Vector2i(x, y)
							if _inside(point) and reached[_index(point)] != 0: candidates[point] = true
				for at: Vector2i in candidates: votes[at] = int(votes.get(at, 0)) + 1
			var spots := votes.keys()
			spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
				if votes[a] != votes[b]: return votes[a] > votes[b]
				if _ring_mask[_index(a)] != _ring_mask[_index(b)]: return _ring_mask[_index(a)] > _ring_mask[_index(b)]
				return _index(a) < _index(b))
			var best := NO_SPOT
			var best_count := free.size()
			var tried := 0
			# A single exit can lead to three sites on a compact map
			# or an island. Allow a guard with two clear cells between
			# creatures. On compact retries also cover pairs of mines.
			var strait: bool = (_compact_homes or (config.naval and _map.width >= 96)) and free.size() > 2
			if _compact_homes and _layout_variant > 0 and free.size() > 1: strait = true
			_gate_room = 2 if strait or (exposed and (_map.width >= 96 or _layout_variant > 0)) else 3
			for at: Vector2i in _spaced_posts(grid, spots):
				if not _gate_spot(placement, at, stands, true): continue
				tried += 1
				if tried > 32: break
				var blocked := held.duplicate()
				for cell: Vector2i in ELInterception.flood(grid, at, 2): blocked[_index(cell)] = 1
				var after := _free_ground(placement, blocked, rings[home])
				var left := 0
				for id: int in free:
					if _beside_free(grid, after, objects[id]): left += 1
				if left >= best_count: continue
				if _opening_targets(start).any(func(id: int) -> bool: return not _beside_free(grid, after, objects[id])): continue
				if not _openings_stay_free(placement, blocked, NO_SPOT): continue
				best = at
				best_count = left
				if left <= 1: break
			_gate_room = 2
			if best == NO_SPOT:
				if config.version >= SCENERY_BUDGET_VERSION:
					var paired := _shared_exits(placement, stands, held, home, rings[home], free, objects)
					for at: Vector2i in paired:
						_post_gate(placement, travel, objects, stands, at, 1)
						for cell: Vector2i in ELInterception.flood(grid, at, 2): held[_index(cell)] = 1
						posted += 1
				break
			_post_gate(placement, travel, objects, stands, best, 1)
			for cell: Vector2i in ELInterception.flood(grid, best, 2): held[_index(cell)] = 1
			posted += 1
	return posted

## A ring can have two parallel ways out. Closing either alone still
## leaves every site reachable through the other. Follow each remaining
## shortcut in turn, then discard any guard whose absence changes nothing.
func _shared_exits(placement: RefCounted, stands: Dictionary, held: PackedByteArray, home: int, ring: Array, free: Array[int], objects: Dictionary) -> Array[Vector2i]:
	var grid: ELAdventureGrid = placement.grid
	var targets: Array[Vector2i] = []
	for uid: int in free:
		var item: Dictionary = objects[uid]
		var body := Rect2i(Vector2i(item.x, item.y), grid.footprints[uid].size)
		var sides: Array[Vector2i] = []
		for at: Vector2i in placement._cells(body.grow(1)):
			if body.has_point(at) or not placement._land(at): continue
			if _ring_home[_index(at)] == home + 1:
				sides.clear()
				break
			sides.append(at)
		targets.append_array(sides)
	if targets.is_empty(): return []
	var plan: Array[Vector2i] = []
	var blocked := held.duplicate()
	for step in 4:
		var route := _fewest_fights(placement, blocked, ring, targets, 0)
		if route.is_empty(): break
		var spot := _exit_guard(placement, stands, blocked, route.path, plan)
		if spot == NO_SPOT: return []
		for cell: Vector2i in ELInterception.flood(grid, spot, 2): blocked[_index(cell)] = 1
		plan.append(spot)
	if not _fewest_fights(placement, blocked, ring, targets, 0).is_empty(): return []
	for i in range(plan.size() - 1, -1, -1):
		var fewer := held.duplicate()
		for other: Vector2i in plan:
			if other == plan[i]: continue
			for p: Vector2i in ELInterception.flood(grid, other, 2): fewer[_index(p)] = 1
		if _fewest_fights(placement, fewer, ring, targets, 0).is_empty(): plan.remove_at(i)
	return plan

## Prefer a legal post that covers the most unguarded woodland crossings
## on this walk. The earlier posts in the plan do not exist on the grid yet.
func _exit_guard(placement: RefCounted, stands: Dictionary, blocked: PackedByteArray, path: Array, plan: Array[Vector2i]) -> Vector2i:
	var grid: ELAdventureGrid = placement.grid
	var choices := {}
	for cell: Vector2i in path:
		if _ring_mask[_index(cell)] == 0: continue
		for delta: Vector2i in [Vector2i.ZERO] + ELInterception.DIRECTIONS:
			var at := cell + delta
			if choices.has(at) or not _inside(at): continue
			if plan.any(func(other: Vector2i) -> bool: return maxi(absi(at.x - other.x), absi(at.y - other.y)) <= _gate_room): continue
			if not _gate_spot(placement, at, stands, true): continue
			var zone := ELInterception.flood(grid, at, 2)
			if cell not in zone: continue
			var score := 0
			for p: Vector2i in zone:
				if _ring_mask[_index(p)] != 0 and blocked[_index(p)] == 0: score += 1
			choices[at] = score
	var spots := choices.keys()
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return choices[a] > choices[b] if choices[a] != choices[b] else _index(a) < _index(b))
	var opening_paths := {}
	for at: Vector2i in _spaced_posts(grid, spots):
		if not _openings_stay_free(placement, blocked, at, opening_paths): continue
		return at
	return NO_SPOT

## Walk the free ground once for all the sites of a home. A change to
## the guards invalidates the walk.
func _free_ground(placement: RefCounted, held: PackedByteArray, ring: Array) -> PackedByteArray:
	var grid: ELAdventureGrid = placement.grid
	var w := _map.width
	var h := _map.height
	var seen := PackedByteArray()
	seen.resize(w * h)
	var queue: Array[Vector2i] = []
	for at: Vector2i in ring:
		if held[_index(at)] == 0 and seen[_index(at)] == 0:
			seen[_index(at)] = 1
			queue.append(at)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := at + delta
			if next.x < 0 or next.y < 0 or next.x >= w or next.y >= h: continue
			var offset := next.y * w + next.x
			if seen[offset] != 0 or held[offset] != 0 or not placement._land(next): continue
			if grid.naval and not ELFirstNaval.connected(grid, at, next, true, true): continue
			seen[offset] = 1
			queue.append(next)
	return seen

func _beside_free(grid: ELAdventureGrid, reached: PackedByteArray, item: Dictionary) -> bool:
	var body := Rect2i(Vector2i(item.x, item.y), grid.footprints[item.uid].size)
	var rim := body.grow(1).intersection(Rect2i(0, 0, _map.width, _map.height))
	for y in range(rim.position.y, rim.end.y):
		for x in range(rim.position.x, rim.end.x):
			if reached[y * _map.width + x] != 0 and not body.has_point(Vector2i(x, y)): return true
	return false

## The cells every creature's zone holds; heroes hold none.
func _held_cells(grid: ELAdventureGrid, objects: Dictionary, outside_ring := false) -> PackedByteArray:
	var held := PackedByteArray()
	held.resize(_map.width * _map.height)
	for uid: int in grid.occupied:
		# Creatures posted since the objects were listed are not in them.
		if objects.has(uid) and objects[uid].type != "monster": continue
		if outside_ring and _ring_gates.has(uid): continue
		for cell: Vector2i in ELInterception.flood(grid, grid.occupied[uid], 2): held[_index(cell)] = 1
	return held

## Version 18: a guarded site stands tucked into the woods, as the stock
## missions' sites do: trees or rocks close the sides of it its guard's zone
## does not reach, so the site is used past the guard. A side stays open
## where a road, harbor, opening way, creature or another site's approach
## needs it, and a site whose tucking would shut anything off stays as it is.
func _tuck_guarded_sites(placement: RefCounted, objects: Dictionary) -> void:
	var grid: ELAdventureGrid = placement.grid
	var fillers := _single_fillers()
	var guards := {}
	for item: Dictionary in _map.objects:
		if item.group == "np_heroes": guards[int(item.permanent_id) - 1] = Vector2i(item.x, item.y)
	var tucks: Array[Dictionary] = []
	var sites: Array = _reward_guards.keys()
	sites.sort()
	for site: int in sites:
		var guard_id: int = _reward_guards[site]
		if not objects.has(site) or not guards.has(guard_id): continue
		var zone := ELInterception.flood(grid, guards[guard_id], 2)
		var body := Rect2i(Vector2i(objects[site].x, objects[site].y), grid.footprints[site].size)
		var fill: Array[Vector2i] = []
		var fits := true
		for y in range(body.position.y - 1, body.end.y + 1):
			for x in range(body.position.x - 1, body.end.x + 1):
				var at := Vector2i(x, y)
				if body.has_point(at) or not placement._land(at) or at in zone: continue
				var offset := _index(at)
				if _reserved_route(offset) or _guard_safe[offset] != 0 or _gate_apron[offset] != 0 or grid.naval_links.has(offset) or _occupied[offset] != 0 \
						or grid.actor_blockers[offset] != 0 or fillers.get(_cell_ground(at), []).is_empty():
					fits = false
					break
				fill.append(at)
			if not fits: break
		if not fits or fill.is_empty(): continue
		# Around the site no ground may fall apart, so nothing is shut off.
		var box := body.grow(4)
		var before := _local_parts(placement, box)
		for at: Vector2i in fill:
			grid.land.set_point_solid(at, true)
			grid.blockers[_index(at)] += 1
		if _local_parts(placement, box) <= before:
			var first := _next_id
			for at: Vector2i in fill:
				var pool: Array = fillers[_cell_ground(at)]
				var entry: Dictionary = pool[_next(pool.size())]
				_place("terrain_objects", entry.name, at, entry.row, 0, "", [], {}, _next(4) * 4)
			tucks.append({"first": first, "last": _next_id, "cells": fill, "at": body.get_center()})
			continue
		for at: Vector2i in fill:
			grid.land.set_point_solid(at, false)
			grid.blockers[_index(at)] -= 1
	# The map's own access walk has the last word: a tuck beside a site it
	# finds shut off opens again.
	for attempt in 12:
		_unreached = NO_SPOT
		if tucks.is_empty() or _check_access(false): break
		if _unreached == NO_SPOT: break
		tucks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2i(a.at).distance_squared_to(_unreached) < Vector2i(b.at).distance_squared_to(_unreached))
		# A site shut off by something else is the later passes' business.
		if Vector2i(tucks[0].at).distance_squared_to(_unreached) > 10 * 10: break
		var tuck: Dictionary = tucks.pop_front()
		_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return int(item.permanent_id) < int(tuck.first) or int(item.permanent_id) >= int(tuck.last))
		for at: Vector2i in tuck.cells:
			grid.land.set_point_solid(at, false)
			grid.blockers[_index(at)] -= 1
	error = ""
	report.tucked_sites = tucks.size()

## A site with two entrances can sit on a border. One guard may
## close the route from the homes while the far side is reached
## through another guarded exit. Test starter gates from the initial
## map and the next line of guards with all starter gates cleared.
func _approach_gates(placement: RefCounted, stands: Dictionary, zones: Dictionary, closed: Dictionary, guarded: Dictionary) -> Dictionary:
	var grid: ELAdventureGrid = placement.grid
	var gates := {}
	for starter: bool in [true, false]:
		if starter and _ring_gates.is_empty(): continue
		var held := PackedByteArray()
		held.resize(_map.width * _map.height)
		for cell: Vector2i in closed:
			if starter or not _ring_gates.has(closed[cell]): held[_index(cell)] = 1
		if not starter: _open_posts(grid)
		var doors: Array[Vector2i] = []
		for ring: Array in _castle_rings(placement): doors.append_array(ring)
		var free := _free_ground(placement, held, doors)
		var open := {}
		for cell: Vector2i in stands:
			if free[_index(cell)] != 0:
				for site: int in stands[cell]: open[site] = true
		for cell: Vector2i in stands:
			if not closed.has(cell): continue
			var uid: int = closed[cell]
			if gates.has(uid) or _ring_gates.has(uid) != starter: continue
			for site: int in stands[cell]:
				if guarded.has(site) or open.has(site): continue
				if placement.opens_approach(grid.occupied[uid], zones[uid], cell, free):
					gates[uid] = site
					break
	for uid: int in _ring_gates:
		if grid.occupied.has(uid): grid.land.set_point_solid(grid.occupied[uid], true)
	return gates

## An open approach is a real bypass only when it also leads back to
## the same side of the pass. Check after the last woods and routes
## have been repaired, with the other creatures on duty.
func _remove_bypassed_guards() -> void:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects): return
	var placement := EncounterPlacement.new(grid, _guard_safe, _scenery_paths)
	var zones := {}
	var closed := {}
	var posts := {}
	for uid: int in grid.occupied:
		if objects[uid].type != "monster": continue
		posts[grid.occupied[uid]] = true
		var zone := ELInterception.flood(grid, grid.occupied[uid], 2)
		zones[uid] = zone
		for cell: Vector2i in zone: closed[cell] = uid
	var removed := {}
	var check := zones.keys()
	# All posts are walkable once cleared. A creature standing in the
	# doorway may be the only thing between a hero and the building.
	var stands := _site_stands(placement, objects, {}, posts)
	var guarded := EncounterPlacement.guarded_sites(stands, closed)
	var defenders := {}
	for site: int in guarded:
		if not defenders.has(guarded[site]): defenders[guarded[site]] = [] as Array[int]
		defenders[guarded[site]].append(site)
	var entries := _approach_gates(placement, stands, zones, closed, guarded)
	while not check.is_empty():
		var nearby := {}
		var before := removed.size()
		for uid: int in check:
			if removed.has(uid): continue
			var at: Vector2i = grid.occupied[uid]
			if defenders.has(uid) or entries.has(uid) or placement.controls_crossing(at, zones[uid], closed, stands): continue
			# Remove one at a time. Two posts can be alternatives to
			# one another, but removing both might open a shortcut.
			for cell: Vector2i in zones[uid]: closed.erase(cell)
			removed[uid] = true
			grid.update_actor({"uid": uid, "x": at.x, "y": at.y, "type": "monster", "alive": false, "visible": false})
			var box := Rect2i(at - Vector2i.ONE * 7, Vector2i.ONE * 15)
			for other: int in zones:
				if not removed.has(other) and box.has_point(grid.occupied[other]): nearby[other] = true
		# Removing a post can open a route to the far side of the map.
		if removed.size() != before and not entries.is_empty():
			var after := _approach_gates(placement, stands, zones, closed, guarded)
			for id: int in entries:
				if not after.has(id): nearby[id] = true
			entries = after
		check = nearby.keys()
	report.approach_gates = entries
	if not removed.is_empty():
		_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not removed.has(int(item.permanent_id) - 1))
		for uid: int in removed: _forget_guard(uid)
		report.bypassed_guards = int(report.get("bypassed_guards", 0)) + removed.size()
	# The terrain and guards can change after the initial assignments.
	# Rate each surviving post only for what it actually protects.
	var changed := {}
	for site: int in _reward_guards:
		var old: int = _reward_guards[site]
		if guarded.get(site, -1) != old:
			_gated_prizes.erase(site)
			changed[old] = true
	for site: int in guarded:
		if _reward_guards.get(site, -1) != guarded[site]: changed[guarded[site]] = true
	_reward_guards = guarded
	var travel := PackedInt32Array()
	var gates: Array = report.get_or_add("zone_gates", [])
	for uid: int in changed:
		if uid in gates or not grid.occupied.has(uid): continue
		var at: Vector2i = grid.occupied[uid]
		var level := 4 if config.guards == "strong" else 3
		if defenders.has(uid):
			if travel.is_empty(): travel = _home_travel(placement)
			level = _post_level(defenders[uid], objects, _steps_at(travel, at))
		else:
			gates.append(uid)
			if entries.has(uid): continue
		_name_guard(uid, _post_creature(grid, at, level))

## Version 18: a site guard every castle can walk past to the site guards
## nothing; it goes. Zone gates stay, as they hold lanes.
func _prune_idle_guards(placement: RefCounted) -> void:
	var grid: ELAdventureGrid = placement.grid
	var held := PackedByteArray()
	held.resize(_map.width * _map.height)
	var positions := {}
	var sites := {}
	for item: Dictionary in _map.objects:
		if item.group != "np_heroes":
			var id := int(item.permanent_id) - 1
			if _reward_guards.has(id): sites[id] = item
			continue
		positions[int(item.permanent_id) - 1] = Vector2i(item.x, item.y)
		for cell: Vector2i in ELInterception.flood(grid, Vector2i(item.x, item.y), 2): held[_index(cell)] = 1
	var fights := _fights_from_castles(placement, held)
	var gates: Array = report.get("zone_gates", [])
	var claims := {}
	for site: int in _reward_guards: claims.get_or_add(int(_reward_guards[site]), []).append(site)
	var idle := {}
	for guard: int in claims:
		if guard in gates or not positions.has(guard): continue
		var open := true
		for site: int in claims[guard]:
			if not sites.has(site): continue
			var item: Dictionary = sites[site]
			var body := Rect2i(Vector2i(item.x, item.y), grid.footprints.get(site, {}).get("size", Vector2i.ONE))
			var free := false
			for y in range(body.position.y - 1, body.end.y + 1):
				for x in range(body.position.x - 1, body.end.x + 1):
					var at := Vector2i(x, y)
					if not body.has_point(at) and grid.contains(at) and fights[_index(at)] == 0: free = true
			if not free: open = false
		if open: idle[guard] = true
	if idle.is_empty(): return
	for guard: int in idle: grid.update_actor({"uid": guard, "x": positions[guard].x, "y": positions[guard].y, "type": "monster", "alive": false, "visible": false})
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not idle.has(int(item.permanent_id) - 1))
	for site: int in _reward_guards.keys():
		if idle.has(int(_reward_guards[site])):
			_reward_guards.erase(site)
			_gated_prizes.erase(site)
	for guard: int in idle: _important.erase(guard)
	if report.get("roaming_creatures") is Array: report.roaming_creatures = report.roaming_creatures.filter(func(id: int) -> bool: return not idle.has(id))
	if report.get("passage_guards") is Dictionary:
		for guard: int in idle: report.passage_guards.erase(guard)
	report.idle_guards = idle.size()

## Version 18: a gate or site guard within three cells of another creature
## goes where no castle then reaches the ground beside any site with fewer
## fights, and every two castles still meet three creatures on the way (or
## as many as they did): the other creatures already hold what it held. In
## the stock missions creatures stand about six cells apart.
func _prune_redundant_gates(placement: RefCounted, stands: Dictionary) -> void:
	var grid: ELAdventureGrid = placement.grid
	var count := PackedInt32Array()
	count.resize(_map.width * _map.height)
	var positions := {}
	var creatures := {}
	for item: Dictionary in _map.objects:
		if item.group != "np_heroes": continue
		var at := Vector2i(item.x, item.y)
		var id := int(item.permanent_id) - 1
		positions[id] = at
		creatures[id] = item
		for cell: Vector2i in ELInterception.flood(grid, at, 2): count[_index(cell)] += 1
	# Most routes have nothing to prune. Only measure rival paths if
	# a gate or reward guard is actually close to another creature.
	var gates: Array = (report.get("zone_gates", []) as Array).duplicate()
	for guard in _reward_guards.values():
		if not int(guard) in gates: gates.append(int(guard))
	var crowded: Array[int] = []
	for gate: int in gates:
		if not positions.has(gate): continue
		var at: Vector2i = positions[gate]
		for other: int in positions:
			if other != gate and maxi(absi(positions[other].x - at.x), absi(positions[other].y - at.y)) <= 3:
				crowded.append(gate)
				break
	if crowded.is_empty(): return
	var held := PackedByteArray()
	held.resize(count.size())
	for index in count.size(): held[index] = 1 if count[index] > 0 else 0
	var fights := _fights_from_castles(placement, held)
	# The ground beside every object: a site must stay as hard to reach.
	var beside := PackedByteArray()
	beside.resize(count.size())
	for item: Dictionary in _map.objects:
		if item.group in ["np_heroes", "heroes", "terrain_objects"]: continue
		var id := int(item.permanent_id) - 1
		var body := Rect2i(Vector2i(item.x, item.y), grid.footprints.get(id, {}).get("size", Vector2i.ONE)).grow(1).intersection(Rect2i(0, 0, _map.width, _map.height))
		for y in range(body.position.y, body.end.y):
			for x in range(body.position.x, body.end.x): beside[y * _map.width + x] = 1
	var rings := _castle_rings(placement)
	var needed := {}
	for from in _starts.size():
		for to in range(from + 1, _starts.size()):
			var walk := _fewest_fights(placement, held, rings[from], rings[to])
			if not walk.is_empty(): needed[Vector2i(from, to)] = mini(3, int(walk.fights))
	crowded.sort()
	var dropped := 0
	for gate: int in crowded:
		var at: Vector2i = positions[gate]
		if not positions.keys().any(func(other: int) -> bool: return other != gate and maxi(absi(positions[other].x - at.x), absi(positions[other].y - at.y)) <= 3): continue
		var zone := ELInterception.flood(grid, at, 2)
		for cell: Vector2i in zone:
			count[_index(cell)] -= 1
			held[_index(cell)] = 1 if count[_index(cell)] > 0 else 0
		var after := _preserved_fights(placement, held, beside, fights, rings, needed)
		if after.is_empty():
			# A gate that holds no site of its own may move up to four cells
			# instead, to a spot three cells clear of every creature that
			# holds as much.
			var moved := NO_SPOT
			if gate in report.get("zone_gates", []) and not gate in _reward_guards.values():
				moved = _move_gate(placement, creatures[gate], stands, positions, count, held, fights, beside, rings, needed)
			if moved != NO_SPOT:
				fights = _fights_from_castles(placement, held)
				report.moved_gates = int(report.get("moved_gates", 0)) + 1
				continue
			for cell: Vector2i in zone:
				count[_index(cell)] += 1
				held[_index(cell)] = 1
			continue
		fights = after
		positions.erase(gate)
		grid.update_actor({"uid": gate, "x": at.x, "y": at.y, "type": "monster", "alive": false, "visible": false})
		_drop_creature(gate)
		dropped += 1
	report.redundant_gates = dropped

## Moving or removing a guard must keep every approach reachable with
## at least its old number of fights. For rival castles only search far
## enough to disprove the minimum. The actual longer path is immaterial.
func _preserved_fights(placement: RefCounted, held: PackedByteArray, beside: PackedByteArray, fights: PackedInt32Array, rings: Array, needed: Dictionary) -> PackedInt32Array:
	var after := _fights_from_castles(placement, held, beside, fights)
	if after.is_empty(): return after
	for index in after.size():
		if beside[index] != 0 and fights[index] >= 0 and after[index] < fights[index]: return PackedInt32Array()
	for pair: Vector2i in needed:
		var minimum := int(needed[pair])
		if minimum == 0: continue
		if not _fewest_fights(placement, held, rings[pair.x], rings[pair.y], minimum - 1).is_empty(): return PackedInt32Array()
	return after

## Version 18: moves a gate whose zone has been taken off `count` and
## `held` to the nearest spot within four cells that stands three cells clear
## of every other creature and leaves every site, castle walk and opening
## economy as it was; the spot, or NO_SPOT with nothing changed.
func _move_gate(placement: RefCounted, guard: Dictionary, stands: Dictionary, positions: Dictionary, count: PackedInt32Array, held: PackedByteArray, fights: PackedInt32Array, beside: PackedByteArray, rings: Array, needed: Dictionary) -> Vector2i:
	var grid: ELAdventureGrid = placement.grid
	var gate := int(guard.permanent_id) - 1
	var at: Vector2i = positions[gate]
	if config.version < SCENERY_BUDGET_VERSION: stands = {}
	var level := int(ELFirstMonsters.definition(_profile, guard.name, 0).get("Level", 0))
	var spots: Array[Vector2i] = []
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			if dx != 0 or dy != 0: spots.append(at + Vector2i(dx, dy))
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(at) < b.distance_squared_to(at) if a.distance_squared_to(at) != b.distance_squared_to(at) else _index(a) < _index(b))
	# The gate itself stands aside while its new spot is judged.
	grid.update_actor({"uid": gate, "x": at.x, "y": at.y, "type": "monster", "alive": false, "visible": false})
	var tries := 0
	_gate_room = 3
	for spot: Vector2i in spots:
		var clear := true
		for other: int in positions:
			if other != gate and maxi(absi(positions[other].x - spot.x), absi(positions[other].y - spot.y)) <= 3: clear = false
		if not clear or not _gate_refusal(placement, spot, stands).is_empty(): continue
		# Moving keeps the original creature. Check the destination before
		# spending a route search on a post it is too strong to hold.
		var zone := ELInterception.flood(grid, spot, 2)
		var cap := _road_guard_cap(zone)
		if cap > 0 and level > cap: continue
		tries += 1
		if tries > 12: break
		for cell: Vector2i in zone:
			count[_index(cell)] += 1
			held[_index(cell)] = 1
		if not _preserved_fights(placement, held, beside, fights, rings, needed).is_empty() and _openings_stay_free(placement, held, NO_SPOT):
			_gate_room = 2
			guard.x = spot.x
			guard.y = spot.y
			guard.node.children[0].attrs.x = str(spot.x)
			guard.node.children[0].attrs.y = str(spot.y)
			grid.update_actor({"uid": gate, "x": spot.x, "y": spot.y, "type": "monster", "alive": true, "visible": true})
			_reserved[_index(spot)] = 1
			positions[gate] = spot
			return spot
		for cell: Vector2i in zone:
			count[_index(cell)] -= 1
			held[_index(cell)] = 1 if count[_index(cell)] > 0 else 0
	_gate_room = 2
	grid.update_actor({"uid": gate, "x": at.x, "y": at.y, "type": "monster", "alive": true, "visible": true})
	return NO_SPOT

## Version 18: a guard post beside a site whose zone takes every side of it
## that must stay open (a road, harbor, castle way or another object), so
## that woods can close the rest; {} when there is none.
func _tuckable_guard(placement: RefCounted, site: Dictionary, spaced: PackedByteArray) -> Dictionary:
	var grid: ELAdventureGrid = placement.grid
	var body := Rect2i(Vector2i(site.x, site.y), grid.footprints[site.uid].size)
	var fillers := _single_fillers()
	var fixed: Array[Vector2i] = []
	var stands := 0
	for y in range(body.position.y - 1, body.end.y + 1):
		for x in range(body.position.x - 1, body.end.x + 1):
			var at := Vector2i(x, y)
			if body.has_point(at) or not placement._land(at): continue
			stands += 1
			var offset := _index(at)
			if _reserved_route(offset) or _guard_safe[offset] != 0 or _gate_apron[offset] != 0 or grid.naval_links.has(offset) or _occupied[offset] != 0 \
					or fillers.get(_cell_ground(at), []).is_empty():
				fixed.append(at)
	var best := {}
	for y in range(body.position.y - 2, body.end.y + 2):
		for x in range(body.position.x - 2, body.end.x + 2):
			var at := Vector2i(x, y)
			if body.has_point(at): continue
			if not _post_cell(placement, at, spaced) or not placement._body_leaves_route(at): continue
			var zone := ELInterception.flood(grid, at, 2)
			if not fixed.all(func(cell: Vector2i) -> bool: return cell in zone): continue
			var covered := 0
			for cell: Vector2i in zone:
				if body.grow(1).has_point(cell) and not body.has_point(cell): covered += 1
			if covered == 0: continue
			# Prefer one open cell between the creature and the site when
			# the woods can close at most two more approach cells.
			var score := 2 * covered
			if _valued() and not body.grow(1).has_point(at): score += 5
			if best.is_empty() or score > int(best.score):
				best = {"guard": at, "full": covered >= stands, "score": score}
	return best

## A guard post as placement._available sees it, except that it may stand on
## a road, as stock guards in front of a site often do.
func _post_cell(placement: RefCounted, at: Vector2i, spaced: PackedByteArray) -> bool:
	if at.x < 2 or at.y < 2 or at.x >= _map.width - 2 or at.y >= _map.height - 2 or not placement._land(at): return false
	if spaced[_index(at)] != 0 or placement.protected[_index(at)] != 0: return false
	for delta: Vector2i in ELInterception.DIRECTIONS:
		if placement.protected[_index(at + delta)] != 0: return false
	return true

## The parts the walkable ground in a box falls into.
func _local_parts(placement: RefCounted, box: Rect2i) -> int:
	var seen := {}
	var parts := 0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var start := Vector2i(x, y)
			if seen.has(start) or not placement._land(start): continue
			parts += 1
			seen[start] = true
			var queue: Array[Vector2i] = [start]
			var head := 0
			while head < queue.size():
				var at := queue[head]
				head += 1
				for delta: Vector2i in ELInterception.DIRECTIONS:
					var next := at + delta
					if seen.has(next) or not box.has_point(next) or not placement._land(next): continue
					if config.naval and not ELFirstNaval.connected(placement.grid, at, next, true, true): continue
					seen[next] = true
					queue.append(next)
	return parts

## Whether every castle meets a creature on the way to the site.
func _behind_gate(placement: RefCounted, item: Dictionary) -> bool:
	if _zone_fights.is_empty(): return false
	var body := Rect2i(Vector2i(item.x, item.y), placement.grid.footprints[item.uid].size)
	var ring := body.grow(1)
	var reached := false
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var at := Vector2i(x, y)
			if body.has_point(at) or not placement.grid.contains(at): continue
			var fights := _zone_fights[_index(at)]
			if fights == 0: return false
			if fights > 0: reached = true
	return reached

## Version 18: on the finished map, a creature counts as a site's guard only
## while its zone still reaches a tile the site is used from; a gate that held
## a site's approach can lose it to a later prop or creature.
func _confirm_reward_guards() -> void:
	var objects := _navigation_objects()
	# Opening repairs can remove a guard after its supply pile was
	# placed. The pile stays available, as with a free frontier cache.
	var supplies: Dictionary = report.get("guarded_supplies", {})
	for site: int in supplies.keys():
		var guard: int = supplies[site]
		if not objects.has(site) or not objects.has(guard):
			supplies.erase(site)
			continue
		var gap := Vector2i(objects[site].x - objects[guard].x, objects[site].y - objects[guard].y)
		if maxi(absi(gap.x), absi(gap.y)) > 4: supplies.erase(site)
	var grid := _layout_grid()
	if not grid.build(_map, objects): return
	for site: int in _reward_guards.keys():
		var guard: int = _reward_guards[site]
		if not objects.has(site) or not objects.has(guard):
			_reward_guards.erase(site)
			_gated_prizes.erase(site)
			continue
		var body := Rect2i(Vector2i(objects[site].x, objects[site].y), grid.footprints[site].size)
		var zone := ELInterception.flood(grid, Vector2i(objects[guard].x, objects[guard].y), 2)
		if zone.any(func(at: Vector2i) -> bool: return not body.has_point(at) and body.grow(1).has_point(at) and grid.passability(at) > 0): continue
		_reward_guards.erase(site)
		_gated_prizes.erase(site)

## The sites whose approaches each cell belongs to, the openings left out.
func _site_stands(placement: RefCounted, objects: Dictionary, opening: Dictionary, posts := {}) -> Dictionary:
	var stands := {}
	for id: int in objects:
		if opening.has(id) or _site_kind(objects[id]).is_empty(): continue
		var body := Rect2i(Vector2i(objects[id].x, objects[id].y), placement.grid.footprints[id].size)
		var ring := body.grow(1)
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				var at := Vector2i(x, y)
				if not body.has_point(at) and (placement._land(at) or posts.has(at)): stands.get_or_add(at, []).append(id)
	return stands

## Posts a guard at `at` over every site its zone touches and returns its id;
## -1 when one of them already has a guard, -2 when it touches no site.
func _guard_sites(placement: RefCounted, stands: Dictionary, objects: Dictionary, travel: PackedInt32Array, at: Vector2i) -> int:
	var held: Array[int] = []
	for cell: Vector2i in ELInterception.flood(placement.grid, at, 2):
		for id: int in stands.get(cell, []):
			if _reward_guards.has(id): return -1
			if id in held: continue
			held.append(id)
	if held.is_empty(): return -2
	var level := _post_level(held, objects, _steps_at(travel, at))
	var guard := _station_guard(placement.grid, at, level, _owner(at))
	for id: int in held: _reward_guards[id] = guard
	return guard

## The land steps to a cell, or past a creature already standing on it, which
## the walk itself goes around.
func _steps_at(travel: PackedInt32Array, at: Vector2i) -> int:
	var steps := travel[_index(at)]
	if steps >= 0: return steps
	for delta: Vector2i in ELInterception.DIRECTIONS:
		var near := travel[_index(at + delta)] if _inside(at + delta) else -1
		if near >= 0 and (steps < 0 or near + 1 < steps): steps = near + 1
	return steps

## The key of SITE_GUARDS for a site a creature may guard, or "".
func _site_kind(item: Dictionary) -> String:
	var group := str(item.group)
	if group == "mines":
		var production := ELResourceSites._vector("el1", ELResourceSites.definition(_profile, {"group": group, "name": item.name, "level": int(ELXml.value(item.node, "level", "0"))}).get("Production", []))
		if int(production.Stone) > 0: return "frozen_fire"
		return "basic_mine" if int(production.Root) + int(production.Lotus) > 0 else "gem_mine"
	if group == "additional_buildings" and (not ELAdditionalBuildings.supported(item) or ELAdditionalBuildings.DUNGEONS.has(item.name)): return ""
	return group if SITE_GUARDS.has(group) else ""

func _advanced_shop(site: Dictionary) -> bool:
	return site.group in ["laboratories", "factories"] and _catalog.shop_levels.has(site.name)

## The stock level of a site's guard, by the land steps from a castle.
func _site_level(item: Dictionary, steps: int) -> int:
	var band := 2 if steps < 0 or steps > 30 else (0 if steps <= 15 else 1)
	var level: int = SITE_GUARDS[_site_kind(item)][band]
	if _advanced_shop(item):
		level = maxi(level, _catalog.shop_levels[item.name])
	if item.group in ["mines", "factories", "laboratories"] and int(ELXml.value(item.node, "level", "0")) > 0: level += 1
	return level + (1 if config.guards == "strong" else 0)

## One post can cover several interaction rings. Sum their worth once
## per site. Doubling a reward raises its guard by one level. A mine's
## nearby supplies are already part of its yield and add no extra levels.
func _post_level(held: Array[int], objects: Dictionary, steps: int) -> int:
	var highest := 0
	var worth := 0
	var mine := false
	var building := 0
	for id: int in held:
		var site: Dictionary = objects[id]
		var level := _site_level(site, steps)
		highest = maxi(highest, level)
		if config.version < SCENERY_BUDGET_VERSION: continue
		if site.group == "mines" and _site_kind(site) != "frozen_fire": mine = true
		if site.group != "resource_cuts": building = maxi(building, level)
		worth += 1 << level
	if mine: return building
	if held.size() < 2 or config.version < SCENERY_BUDGET_VERSION: return highest
	return roundi(log(float(worth)) / log(2.0))

func _name_guard(id: int, name: String) -> void:
	for item: Dictionary in _map.objects:
		if int(item.permanent_id) - 1 != id: continue
		item.name = name
		ELXml.child(item.node, "template").text = name
		return

## Land steps from the nearest castle on the finished grid; -1 where no
## castle can walk (outlying islands).
func _home_travel(placement: RefCounted) -> PackedInt32Array:
	var steps := PackedInt32Array()
	steps.resize(_map.width * _map.height)
	steps.fill(-1)
	var queue: Array[Vector2i] = []
	for start: Dictionary in _starts:
		var origin := Vector2i(start.x, start.y)
		steps[origin.y * _map.width + origin.x] = 0
		queue.append(origin)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		var next_step := steps[at.y * _map.width + at.x] + 1
		for delta: Vector2i in ELInterception.DIRECTIONS:
			var next := at + delta
			if not _inside(next) or steps[next.y * _map.width + next.x] >= 0 or not placement._land(next): continue
			steps[next.y * _map.width + next.x] = next_step
			queue.append(next)
	return steps

## Stock missions keep a creature every few screens: around 22 per thousand
## passable tiles, level two near a castle and about four farther out. Add
## roaming creatures on the finished grid toward a lighter share of that,
## favoring roadsides, clearings, ridges and shores, never on a protected
## opening route or a harbor approach.
func _post_wilderness_creatures(placement: RefCounted, travel: PackedInt32Array) -> void:
	var strong: bool = config.guards == "strong"
	var gap := 3 if strong else 4
	var spaced := PackedByteArray()
	spaced.resize(_map.roads.size())
	var placed := 0
	for item: Dictionary in _map.objects:
		if item.group != "np_heroes": continue
		_mark_radius(spaced, Vector2i(item.x, item.y), gap)
		# Leave four cells clear around roaming creatures, including diagonals.
		if _valued(): _mark_square(spaced, Vector2i(item.x, item.y), 4)
		placed += 1
	var land := 0
	var candidates: Array[Dictionary] = []
	for y in range(4, _map.height - 4):
		for x in range(4, _map.width - 4):
			var at := Vector2i(x, y)
			if not placement._land(at): continue
			land += 1
			var offset := y * _map.width + x
			var steps := travel[offset]
			if steps >= 0 and steps < 10: continue
			if _gate_apron[offset] != 0 or not placement.field_cell(at, spaced, 4): continue
			var field := y * (_map.width + 1) + x
			var bonus := 0.0
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var near := at + delta
				if _map.roads[near.y * _map.width + near.x] != 0: bonus = 0.3
			# Gate guards already watch the narrow paths. Put more of the
			# roaming creatures in the wider clearings between them.
			if _valued():
				bonus *= 0.35
				if _open_field(placement, at): bonus += 0.8
			var score := _hash(x, y, 9157) + bonus + 0.22 * (1.0 - _canopy[field]) + 0.2 * float(_landform(at) == Landform.RIDGE) + (0.15 if _shore[field] <= 3 else 0.0)
			candidates.append({"at": at, "score": score})
	var target := ceili(float(land) / (70.0 if strong else 85.0))
	if _valued():
		# Count the land a hero can actually walk. A thousand cells
		# under cliffs and woods should not earn extra guards.
		var walk := 0
		for y in _map.height:
			for x in _map.width: walk += int(placement._land(Vector2i(x, y)))
		target = ceili(float(walk) / (34.0 if strong else 41.0))
	elif config.version >= STOCK_LAYOUT_VERSION:
		# Stock: about ten creatures per thousand tiles of dry ground,
		# counting ground under woods, as common far out as near home.
		var ground := 0
		for y in range(_map.height):
			for x in range(_map.width): ground += int(_walkable(Vector2i(x, y)))
		target = ceili(float(ground) / (82.0 if strong else 100.0))
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.score) > float(b.score) if a.score != b.score else _index(a.at) < _index(b.at))
	var roaming: Array[int] = []
	var objects := {}
	var stands := {}
	if _valued():
		var opening := {}
		for start: Dictionary in _starts:
			for id: int in _opening_targets(start): opening[id] = true
		objects = _navigation_objects()
		stands = _site_stands(placement, objects, opening)
	for candidate: Dictionary in candidates:
		if placed >= target: break
		var at: Vector2i = candidate.at
		if spaced[at.y * _map.width + at.x] != 0 or not placement.field_cell(at, spaced, 4): continue
		if _valued():
			# A creature beside a site is its guard, not a second one.
			var guard := _guard_sites(placement, stands, objects, travel, at)
			if guard == -1: continue
			if guard >= 0:
				roaming.append(guard)
				_mark_radius(spaced, at, gap)
				if _valued(): _mark_square(spaced, at, 4)
				placed += 1
				continue
		var steps := travel[at.y * _map.width + at.x]
		var level := 4 if steps < 0 else (1 if steps < 16 else (2 if steps < 28 else (3 if steps < 42 else 4)))
		if config.version >= STOCK_LAYOUT_VERSION:
			# Stock median levels by walking distance from a castle.
			level = _stock_level(steps)
			if _valued() and steps >= 0 and steps <= 10: level = 2
			# Keep the stronger roaming creatures off the roads.
			# Ring gates are staffed separately with level-one starters.
			if _valued() and level > 3 and ELInterception.flood(placement.grid, at, 2).any(func(cell: Vector2i) -> bool: return _map.roads[_index(cell)] != 0): level -= 1
		elif level < 4 and _landform(at) == Landform.RIDGE and _hash(at.x, at.y, 9173) > 0.5: level += 1
		if strong: level += 1
		roaming.append(_station_guard(placement.grid, at, level, _owner(at)))
		_mark_radius(spaced, at, gap)
		# A radius of three still admits (3, 1) and (3, 3) on strong maps.
		if _valued(): _mark_square(spaced, at, 3)
		placed += 1
	if config.version >= STOCK_LAYOUT_VERSION: _prune_sealed_posts(placement.grid, roaming)
	report.roaming_creatures = roaming

## A prize guard can stand in a pocket that another guard closes.
func _prune_sealed_posts(grid: ELAdventureGrid, roaming: Array[int]) -> void:
	var watched: Array[int] = roaming.duplicate()
	for id: int in report.get("passage_guards", {}): watched.append(id)
	for site: int in _reward_guards:
		if not int(_reward_guards[site]) in watched: watched.append(int(_reward_guards[site]))
	var dropped := _drop_sealed_creatures(grid, watched)
	roaming.assign(roaming.filter(func(id: int) -> bool: return not dropped.has(id)))
	for id: int in dropped: report.passage_guards.erase(id)
	if report.has("zone_gates"): report.zone_gates = report.zone_gates.filter(func(id: int) -> bool: return not dropped.has(id))
	for site: int in _reward_guards.keys():
		if dropped.has(int(_reward_guards[site])):
			_reward_guards.erase(site)
			_gated_prizes.erase(site)

func _open_field(placement: RefCounted, at: Vector2i) -> bool:
	for y in range(at.y - 2, at.y + 3):
		for x in range(at.x - 2, at.x + 3):
			if not placement._land(Vector2i(x, y)): return false
	return true

## In narrow woods one roaming creature can close the only way to another.
## Remove roaming creatures no hero can reach on the finished grid, nearest
## the start last, until every remaining one has a reachable neighbor.
func _drop_sealed_creatures(grid: ELAdventureGrid, roaming: Array[int]) -> Dictionary:
	var removed := {}
	_strict_corners = config.version >= STOCK_LAYOUT_VERSION
	var by_id := {}
	for item: Dictionary in _map.objects:
		if item.group == "np_heroes": by_id[int(item.permanent_id) - 1] = item
	for round in 6:
		var reached := PackedByteArray()
		reached.resize(_map.width * _map.height)
		var first := Vector2i(_starts[0].x, _starts[0].y)
		var queue: Array[Vector2i] = [first]
		reached[_index(first)] = 1
		var head := 0
		while head < queue.size():
			var at := queue[head]
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if not grid.contains(next) or reached[_index(next)] != 0 or grid.land.is_point_solid(next): continue
				if config.naval and not ELFirstNaval.connected(grid, at, next, true, true): continue
				if _corner_gap(grid, at, next): continue
				reached[_index(next)] = 1
				queue.append(next)
		var sealed: Array[int] = []
		for id: int in roaming:
			var item: Dictionary = by_id[id]
			var open := false
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var near := Vector2i(item.x, item.y) + delta
				# The final access check does not count shore cells as stands.
				if grid.contains(near) and reached[_index(near)] != 0 and not (config.naval and _sea_cell(near)): open = true
			if not open: sealed.append(id)
		if sealed.is_empty(): break
		for id: int in sealed:
			var item: Dictionary = by_id[id]
			grid.update_actor({"uid": id, "x": item.x, "y": item.y, "type": "monster", "alive": false, "visible": false})
			roaming.erase(id)
			_important.erase(id)
		for id: int in sealed: removed[id] = true
		_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not removed.has(int(item.permanent_id) - 1))
	_strict_corners = false
	return removed

## Median creature level in the stock missions by land steps from the
## nearest castle (-1: no land route, such as an outlying island).
func _stock_level(steps: int) -> int:
	if steps < 0: return 6
	return 1 if steps <= 10 else (3 if steps <= 20 else (4 if steps <= 30 else (5 if steps <= 45 else 6)))

func _index(at: Vector2i) -> int:
	return at.y * _map.width + at.x

func _post_pass_guards(placement: RefCounted, stands := {}) -> void:
	var spaced := PackedByteArray()
	spaced.resize(_map.roads.size())
	for item: Dictionary in _map.objects:
		if item.group == "np_heroes": _mark_radius(spaced, Vector2i(item.x, item.y), 7)
	var candidates: Array[Dictionary] = []
	var land := 0
	for y in range(3, _map.height - 3):
		for x in range(3, _map.width - 3):
			var at := Vector2i(x, y)
			if not _walkable(at): continue
			land += 1
			if _gate_apron[y * _map.width + x] != 0 or not _clears_sites(at, 4) or not placement.pass_candidate(at, spaced): continue
			var field := y * (_map.width + 1) + x
			var score := _rock[field] + (0.45 if _shore[field] <= 4 else 0.0) + _hash(x, y, 8069) * 0.3
			candidates.append({"at": at, "score": score})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	var passes := {}
	var budget := ceili(land / 1800.0)
	for candidate: Dictionary in candidates:
		if passes.size() >= budget: break
		var at: Vector2i = candidate.at
		if spaced[at.y * _map.width + at.x] != 0: continue
		var ends: Array[Vector2i] = placement.crossing(at)
		if ends.is_empty(): continue
		# Version 18: a site keeps to one guard.
		if not stands.is_empty() and ELInterception.flood(placement.grid, at, 2).any(func(cell: Vector2i) -> bool: return stands.has(cell)): continue
		var level := 4 if config.guards == "strong" else 3
		var id := _station_guard(placement.grid, at, level, _owner(at))
		passes[id] = ends
		_mark_radius(spaced, at, 12)
	report.passage_guards = passes

## A hero can be intercepted from the shoulder of a road as well as
## from its center. Choose the template within the cap even if the usual
## preference for a new creature would pick a higher neighboring level.
func _road_guard_cap(zone: Array[Vector2i]) -> int:
	if config.version < SCENERY_BUDGET_VERSION or not config.roads: return 0
	for cell: Vector2i in zone:
		if _map.roads[_index(cell)] in [5, 6, 7, 8]: return 4 if config.guards == "strong" else 3
	return 0

func _post_creature(grid: ELAdventureGrid, at: Vector2i, level: int) -> String:
	var cap := 0
	if config.version >= SCENERY_BUDGET_VERSION and config.roads:
		cap = _road_guard_cap(ELInterception.flood(grid, at, 2))
	return _regional_guard(at, [], level, cap)

func _station_guard(grid: ELAdventureGrid, at: Vector2i, level: int, home: int) -> int:
	# Version 18: a ring's gate is the starting hero's first fight, from the
	# same starter creatures as the opening encounter.
	var name := _post_creature(grid, at, level)
	if _ring_gating: name = _regional_guard(at, _catalog.monsters.filter(func(row: Dictionary) -> bool: return row.name in STARTER_ENCOUNTERS), 1)
	var id := _place_guard(at, name, home, false)
	grid.update_actor({"uid": id, "x": at.x, "y": at.y, "type": "monster", "alive": true, "visible": true})
	return id

func _make_encounters() -> void:
	var center := Vector2(_map.width, _map.height) * 0.5
	var starter: Array = _catalog.monsters.filter(func(row: Dictionary) -> bool: return row.name in STARTER_ENCOUNTERS)
	var journey: Array = _catalog.monsters.filter(func(row: Dictionary) -> bool: return row.name in JOURNEY_ENCOUNTERS)
	var wilderness: Array = _catalog.monsters.filter(func(row: Dictionary) -> bool: return row.name in WILDERNESS_ENCOUNTERS)
	var frontier: Array = _catalog.monsters.filter(func(row: Dictionary) -> bool: return row.name in FRONTIER_ENCOUNTERS)
	var tiers := [starter, journey, wilderness, frontier]
	for index in _starts.size():
		var start: Dictionary = _starts[index]
		var origin := Vector2i(start.x, start.y)
		var outward := (Vector2(origin) - center).normalized()
		var side := Vector2(-outward.y, outward.x)
		var distance := 7 if config.version >= RELIEF_VERSION else 9
		var toward := Vector2i((Vector2(origin) + side * (distance if _next(2) == 0 else -distance) + outward * 2.0).round())
		var pos := _encounter_cell(toward, 12, index)
		if pos == NO_SPOT: pos = _encounter_cell(origin, 19, index)
		if pos != NO_SPOT:
			var name := _regional_guard(pos, starter, 1)
			start.opening_guard = _place_guard(pos, name, index)
		else:
			# A crowded island still gets an optional fight in its local lair.
			# The harbor and recruitment approaches stay clear.
			var lair: Dictionary = _home_lairs[index]
			if lair.is_empty(): lair = _add_exploration_site("Dungeon1", origin, 19, index)
			if not lair.is_empty():
				lair.node.children.append(_node("params", {}, STARTER_LAIR))
				start.opening_lair = int(lair.permanent_id) - 1
	# Resolve these encounters after the routes and sites have been placed.
	if config.version >= PLACEMENT_VERSION:
		_guard_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.tier) > int(b.tier) if a.tier != b.tier else int(a.get("site_id", -1)) < int(b.get("site_id", -1))
		)
	for encounter: Dictionary in _guard_queue:
		var approach := NO_SPOT
		var pos: Vector2i
		if encounter.has("site"):
			var placement := _reward_guard(encounter.site, encounter.at)
			pos = placement.get("guard", NO_SPOT)
			approach = placement.get("approach", NO_SPOT)
		else:
			pos = _encounter_cell(encounter.at, 7)
		if pos == NO_SPOT: continue
		var level := int(encounter.tier) + (1 if config.guards == "strong" else 0)
		var choices: Array = tiers[clampi(level - 1, 0, tiers.size() - 1)] if level <= 5 else []
		var name := _regional_guard(pos, choices, level)
		if approach != NO_SPOT:
			_record_reward_guard(encounter.site_id, pos, approach, name, encounter.home)
		else:
			_place_guard(pos, name, int(encounter.home))
	if config.version >= REGIONAL_LANDSCAPES_VERSION:
		_populate_regional_encounters()
	elif config.version >= RELIEF_VERSION:
		_populate_roaming_creatures(journey, wilderness)

func _record_reward_guard(id: int, guard: Vector2i, approach: Vector2i, name: String, home: int) -> void:
	_reward_guards[id] = _place_guard(guard, name, home)
	var offset := approach.y * _map.width + approach.x
	_corridor[offset] = 1
	if not _scenery_paths.is_empty(): _scenery_paths[offset] = 1

func _reward_guard(site: Rect2i, preferred: Vector2i) -> Dictionary:
	var best := {}
	var best_score := INF
	var ring := site.grow(1)
	var search := site.grow(2).intersection(Rect2i(2, 2, _map.width - 4, _map.height - 4))
	for y in range(search.position.y, search.end.y):
		for x in range(search.position.x, search.end.x):
			var point := Vector2i(x, y)
			if ring.has_point(point) or not _fits(point, Vector2i.ONE, true, true): continue
			if _exploration_access[y * _map.width + x] < -1 or _guard_safe[y * _map.width + x] != 0: continue
			if _starts.any(func(start: Dictionary) -> bool: return point.distance_squared_to(Vector2i(start.x, start.y)) < 121): continue
			var approach := NO_SPOT
			var covered := 0
			var unsafe := false
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := point + delta
				var offset := next.y * _map.width + next.x
				if _guard_safe[offset] != 0:
					unsafe = true
					break
				if not ring.has_point(next) or site.has_point(next) or _occupied[offset] != 0 or _exploration_access[offset] < -1 or not _walkable(next): continue
				covered += 1
				approach = next
			if unsafe or covered == 0: continue
			var score := float(point.distance_squared_to(preferred)) - 3.0 * float(covered)
			if score >= best_score: continue
			best_score = score
			best = {"guard": point, "approach": approach}
	return best

func _populate_regional_encounters() -> void:
	var spaced := PackedByteArray()
	spaced.resize(_map.roads.size())
	var verges := PackedByteArray()
	verges.resize(spaced.size())
	var gap := 5 if config.guards == "strong" else 6
	var placed := 0
	for item: Dictionary in _map.objects:
		if item.group != "np_heroes": continue
		_mark_radius(spaced, Vector2i(item.x, item.y), gap)
		placed += 1
	for point: Vector2i in _network_points: _mark_radius(verges, point, 4)
	var land := 0
	var candidates: Array[Dictionary] = []
	for y in range(3, _map.height - 3):
		for x in range(3, _map.width - 3):
			var offset := y * _map.width + x
			var point := Vector2i(x, y)
			if _exploration_access[offset] < -1 or not _walkable(point): continue
			land += 1
			if spaced[offset] or _reserved[offset] or _corridor[offset] or _gate_apron[offset]: continue
			var field := y * (_map.width + 1) + x
			var verge := 0.17 * verges[offset]
			var clearing := 1.0 - smoothstep(0.45, 0.77, _canopy[field])
			var score := _hash(x, y, 8011) + verge + 0.16 * clearing
			candidates.append({"point": point, "score": score})
	var target := ceili(float(land) / (110.0 if config.guards == "strong" else 128.0))
	if placed >= target: return
	var by_level := {}
	for entry: Dictionary in _catalog.monsters: by_level.get_or_add(entry.level, []).append(entry)
	# Give some optional stops a creature that actually threatens their
	# approach, then use the rest of the space for encounters between sites.
	var site_budget := ceili((target - placed) * 0.45)
	placed += _guard_regional_sites(spaced, gap, by_level, site_budget)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	for candidate: Dictionary in candidates:
		if placed >= target: break
		var point: Vector2i = candidate.point
		var offset := point.y * _map.width + point.x
		if spaced[offset] or not _open_encounter_cell(point): continue
		var home := _owner(point)
		var start: Dictionary = _starts[home]
		var distance := point.distance_squared_to(Vector2i(start.x, start.y))
		if distance < 11 * 11: continue
		var level := 2 if distance < 22 * 22 else (4 if _landform(point) == Landform.RIDGE else 3)
		if config.guards == "strong": level += 1
		_place_guard(point, _regional_guard(point, by_level.get(level, []), level), home)
		_mark_radius(spaced, point, gap)
		placed += 1

func _guard_regional_sites(spaced: PackedByteArray, gap: int, by_level: Dictionary, budget: int) -> int:
	var sites := _map.objects.filter(func(item: Dictionary) -> bool:
		return item.group in ["additional_buildings", "mines", "mana_nodes", "artefacts", "global_spells"] and not _reward_guards.has(int(item.permanent_id) - 1)
	)
	_shuffle(sites)
	var art := ELAdventureArt.new(_map)
	var count := 0
	for site: Dictionary in sites:
		if count >= budget: break
		var point := Vector2i(site.x, site.y)
		if spaced[point.y * _map.width + point.x]: continue
		var home := _owner(point)
		var start: Dictionary = _starts[home]
		var origin := Vector2i(start.x, start.y)
		if point.distance_squared_to(origin) < 15 * 15: continue
		var size: Vector2i = ELAdventureGrid.footprint(art.resolve(site).get("row", {}), int(site.rotation)).size
		var spot := _reward_guard(Rect2i(point, size), point + (origin - point).sign() * 2)
		if spot.is_empty(): continue
		var at: Vector2i = spot.guard
		if spaced[at.y * _map.width + at.x] or not _open_encounter_cell(at): continue
		var level := 4 if config.guards == "strong" else 3
		_record_reward_guard(int(site.permanent_id) - 1, at, spot.approach, _regional_guard(at, by_level.get(level, []), level), home)
		_mark_radius(spaced, at, gap)
		count += 1
	return count

func _open_encounter_cell(point: Vector2i) -> bool:
	if not _fits(point, Vector2i.ONE, true, true): return false
	for delta: Vector2i in ELInterception.DIRECTIONS:
		var near := point + delta
		if _guard_safe[near.y * _map.width + near.x] != 0: return false
	var exits := 0
	for delta: Vector2i in CARDINAL:
		var near := point + delta
		var offset := near.y * _map.width + near.x
		if _exploration_access[offset] >= -1 and _occupied[offset] == 0 and _walkable(near): exits += 1
	return exits >= 3

func _populate_roaming_creatures(journey: Array, wilderness: Array) -> void:
	var points: Array[Vector2i] = []
	var candidates: Array[Vector2i] = []
	var land := 0
	for item: Dictionary in _map.objects:
		if item.group == "np_heroes": points.append(Vector2i(item.x, item.y))
	for y in range(3, _map.height - 3):
		for x in range(3, _map.width - 3):
			var index := y * _map.width + x
			var point := Vector2i(x, y)
			if _exploration_access[index] < -1 or not _walkable(point): continue
			land += 1
			if _reserved[index] == 0 and _corridor[index] == 0 and _gate_apron[index] == 0 and _hash(x, y, 1531) > 0.55: candidates.append(point)
	_shuffle(candidates)
	if _map.width >= 96:
		for index in _starts.size():
			var start: Dictionary = _starts[index]
			var origin := Vector2i(start.x, start.y)
			var sight := int(_profile.table("HeroTemplates")[_map.objects[start.hero_id].name].Sight)
			for point: Vector2i in candidates:
				var distance := point.distance_squared_to(origin)
				if distance < 9 * 9 or distance > sight * sight or _owner(point) != index: continue
				if points.any(func(other: Vector2i) -> bool: return point.distance_squared_to(other) < 7 * 7): continue
				if _encounter_cell(point, 0, index) == NO_SPOT: continue
				_place_guard(point, _regional_guard(point, journey, 2), index)
				points.append(point)
				break
	var desired := ceili(float(land) / (210.0 if config.guards == "strong" else 250.0))
	for point: Vector2i in candidates:
		if points.size() >= desired: break
		if points.any(func(other: Vector2i) -> bool: return point.distance_squared_to(other) < 10 * 10): continue
		var close := _encounter_cell(point, 0)
		if close == NO_SPOT: continue
		var strong: bool = config.guards == "strong" or (_landform(close) == Landform.RIDGE and _next(3) == 0)
		_place_guard(close, _regional_guard(close, wilderness if strong else journey, 3 if strong else 2), _owner(close))
		points.append(close)

func _regional_guard(pos: Vector2i, choices: Array, level: int, cap := 0) -> String:
	if _scenario in [ELRestoredMissions.SAVAGE_DESERT, ELRestoredMissions.EVIL_DALE, ELRestoredMissions.SNOWFLAKE_MAZE]:
		var native := _native_guard(pos, choices, level)
		if not native.is_empty(): return native
	if choices.is_empty():
		var pool: Array = _catalog.monsters
		if cap > 0:
			var allowed := pool.filter(func(row: Dictionary) -> bool: return int(row.level) <= cap)
			if not allowed.is_empty(): pool = allowed
			level = mini(level, cap)
		var best := absi(int(pool[0].level) - level)
		for row: Dictionary in pool: best = mini(best, absi(int(row.level) - level))
		choices = pool.filter(func(row: Dictionary) -> bool: return absi(int(row.level) - level) == best)
		if config.version >= STOCK_LAYOUT_VERSION:
			# Stock maps rarely repeat a creature within ten tiles (3% of
			# creatures). Take the next level band before a repeat.
			var nearby := {}
			for item: Dictionary in _map.objects:
				if item.group == "np_heroes" and pos.distance_squared_to(Vector2i(item.x, item.y)) <= 100: nearby[_creature_kind(str(item.name)) if _varied_creatures() else str(item.name)] = true
			for spread in [best, best + 1]:
				var fresh: Array = pool.filter(func(row: Dictionary) -> bool: return absi(int(row.level) - level) <= spread and not nearby.has(_creature_kind(str(row.name)) if _varied_creatures() else str(row.name)))
				if fresh.is_empty(): continue
				var exact: Array = fresh.filter(func(row: Dictionary) -> bool: return absi(int(row.level) - level) == best)
				choices = exact if not exact.is_empty() else fresh
				break
	var favored: Array[Dictionary] = []
	var color := ELAdventureArt.terrain_color(_map.tile(pos.x, pos.y))
	for row: Dictionary in choices:
		if ELFirstMonsters.definition(_profile, row.name, 0).get("Color") == color: favored.append(row)
	# Stock creatures match their ground about a third of the time.
	# The roll is only drawn when there is a choice, as in earlier versions.
	if not favored.is_empty():
		var roll := _next(3)
		if (roll == 0) if config.version >= STOCK_LAYOUT_VERSION else (roll != 0): choices = favored
	if _varied_creatures(): return _chosen_kind(_least_met(choices))
	return str(choices[_next(choices.size())].name)

## Version 17 (and the restored missions' second revision): creatures are
## spread over their kinds.
func _varied_creatures() -> bool:
	return config.version >= VARIETY_VERSION or (not _scenario.is_empty() and _revision >= 2)

## The rows among `choices` whose kind has been chosen least often.
func _least_met(choices: Array) -> Array:
	var fewest := 1 << 30
	for row: Dictionary in choices: fewest = mini(fewest, int(_creature_uses.get(_creature_kind(str(row.name)), 0)))
	return choices.filter(func(row: Dictionary) -> bool: return int(_creature_uses.get(_creature_kind(str(row.name)), 0)) == fewest)

## Draws one of `choices` and counts its kind.
func _chosen_kind(choices: Array) -> String:
	var name := str(choices[_next(choices.size())].name)
	var kind := _creature_kind(name)
	_creature_uses[kind] = int(_creature_uses.get(kind, 0)) + 1
	return name

## Savage Desert: every creature belongs to its ground, the Synthets'
## remnants on the sand and the Chaots' kin in the Cyclops's mountains. The
## nearest level of that race, preferring one not met within ten tiles.
func _native_guard(pos: Vector2i, choices: Array, level: int) -> String:
	var color := ELAdventureArt.terrain_color(_map.tile(pos.x, pos.y))
	var pool: Array = choices.filter(func(row: Dictionary) -> bool: return ELFirstMonsters.definition(_profile, row.name, 0).get("Color") == color)
	if pool.is_empty():
		pool = _catalog.monsters.filter(func(row: Dictionary) -> bool:
			return ELFirstMonsters.definition(_profile, row.name, 0).get("Color") == color and absi(int(row.level) - level) <= 2 and row.name != ELRestoredMissions.GOAL_MONSTERS.get(_scenario, ""))
	if pool.is_empty(): return ""
	if _varied_creatures():
		# Kinds met within twelve tiles wait while others fit; then the
		# nearest level, a level's step outweighing two earlier meetings.
		var close := {}
		for item: Dictionary in _map.objects:
			if item.group == "np_heroes" and pos.distance_squared_to(Vector2i(item.x, item.y)) <= 144: close[_creature_kind(str(item.name))] = true
		var unmet: Array = pool.filter(func(row: Dictionary) -> bool: return not close.has(_creature_kind(str(row.name))))
		if not unmet.is_empty(): pool = unmet
		var score := func(row: Dictionary) -> int: return 2 * absi(int(row.level) - level) + int(_creature_uses.get(_creature_kind(str(row.name)), 0))
		var low := 1 << 30
		for row: Dictionary in pool: low = mini(low, score.call(row))
		return _chosen_kind(pool.filter(func(row: Dictionary) -> bool: return score.call(row) == low))
	var nearby := {}
	for item: Dictionary in _map.objects:
		if item.group == "np_heroes" and pos.distance_squared_to(Vector2i(item.x, item.y)) <= 100: nearby[str(item.name)] = true
	var fresh: Array = pool.filter(func(row: Dictionary) -> bool: return not nearby.has(str(row.name)))
	if not fresh.is_empty(): pool = fresh
	var best := 1000
	for row: Dictionary in pool: best = mini(best, absi(int(row.level) - level))
	pool = pool.filter(func(row: Dictionary) -> bool: return absi(int(row.level) - level) == best)
	return str(pool[_next(pool.size())].name)

func _encounter_cell(desired: Vector2i, radius: int, home := -1, spaced := PackedByteArray()) -> Vector2i:
	var best := NO_SPOT
	var score := radius * radius + 1
	var origin := Vector2i(_starts[home].x, _starts[home].y) if home >= 0 else NO_SPOT
	var island := _region_at(origin)
	var reach := maxi(15, radius)
	for y in range(maxi(2, desired.y - radius), mini(_map.height - 2, desired.y + radius + 1)):
		for x in range(maxi(2, desired.x - radius), mini(_map.width - 2, desired.x + radius + 1)):
			var point := Vector2i(x, y)
			var cost := desired.distance_squared_to(point)
			if cost >= score or _exploration_access[y * _map.width + x] < -1 or _gate_apron[y * _map.width + x] != 0: continue
			if not spaced.is_empty() and spaced[_index(point)]: continue
			if home >= 0 and (_owner(point) != home or point.distance_squared_to(origin) > reach * reach or (config.naval and _region_at(point) != island)): continue
			var safe := true
			for start: Dictionary in _starts:
				var clearance := 6 if home >= 0 else 17
				if point.distance_squared_to(Vector2i(start.x, start.y)) < clearance * clearance: safe = false
			if not safe or not _fits(point, Vector2i.ONE, true, true): continue
			# The neutral creature can intercept any adjacent cell, including
			# diagonals. Keep those cells clear on protected approaches too.
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if _corridor[(y + dy) * _map.width + x + dx] != 0: safe = false
			if not safe: continue
			best = point
			score = cost
	return best

func _make_exploration_sites() -> void:
	var center := Vector2(_map.width, _map.height) * 0.5
	var spring := "SpringOfStrength" if _next(2) == 0 else "SpringOfDexterity"
	var lesson := "Teacher" if _next(2) == 0 else "Magister"
	var local_challenge := "Dungeon1" if config.guards != "none" else "TrainingCamp"
	var outer_reach := minf(_home_radius * 0.62, 14.0)
	for index in _starts.size():
		var home := Vector2(_anchors[index])
		var outward := (home - center).normalized()
		var side := Vector2(-outward.y, outward.x)
		# Visit sites behind and beside the castle put a useful journey in
		# each direction from the starting cluster.
		if config.version < GUARDED_PRIZES_VERSION or index % 2 == 0:
			_add_exploration_site(spring, Vector2i(home + outward * outer_reach + side * 6.0), 8, index)
		if config.version < GUARDED_PRIZES_VERSION or index % 2 != 0:
			_add_exploration_site(lesson, Vector2i(home + outward * outer_reach - side * 6.0), 8, index)
		var lair := _add_exploration_site(local_challenge, Vector2i(home + side * outer_reach + outward * 4.0), 7, index)
		if config.version >= WILDERNESS_VERSION: _home_lairs.append(lair)

	var destination := Vector2i(center)
	var neutral_regions := {}
	if config.naval:
		var home_regions := {}
		for start: Dictionary in _starts: home_regions[start.island] = true
		for port: Dictionary in _ports:
			var region := int(port.island)
			if home_regions.has(region) or neutral_regions.has(region): continue
			neutral_regions[region] = true
			var island := _region_root(region)
			if island == NO_SPOT: continue
			var outlying := _outlying_regions.has(region)
			var challenge := "Dungeon1" if outlying and config.guards == "normal" else "Dungeon2"
			if config.guards == "none": challenge = "Master"
			_add_exploration_site(challenge, island, 8, -1, region)
			if config.version < GUARDED_PRIZES_VERSION:
				_add_exploration_site("GnomeAlchemist", island + Vector2i(2, 2), 8, -1, region)
			if outlying:
				var relics: Array = _catalog.artifacts.filter(func(name: String) -> bool: return not ELDuel.artifact_entry(_profile, {"name": name}).is_empty())
				if not relics.is_empty(): _add_exploration_site(relics[_next(relics.size())], island + Vector2i(-2, 2), 8, -1, region, "", "artefacts")
				destination = island
			elif destination == Vector2i(center): destination = island
	var prize: String = ["ShrineMagic", "HealersCitadel", "WanderersCitadel"][_next(3)]
	var shrine := _add_exploration_site(prize, destination, 14, -1, _region_at(destination))
	if config.version >= WILDERNESS_VERSION and config.naval and _region_at(destination) < 0 and not shrine.is_empty():
		destination = Vector2i(shrine.x, shrine.y)
	var clue := "Lost expedition"
	var search := 13 if config.naval else mini(28, _map.width / 3)
	if not _add_exploration_site(ELAdditionalBuildings.BOWL, destination, search, -1, _region_at(destination), clue).is_empty():
		for index in _starts.size():
			var home := Vector2(_anchors[index])
			var outward := (home - center).normalized()
			var side := Vector2(-outward.y, outward.x)
			_add_exploration_site(ELAdditionalBuildings.LAKE, Vector2i(home - side * outer_reach), 7, index, -1, clue)
	if config.version >= WILDERNESS_VERSION: _fill_wilderness()
	else: _make_wilderness_stops()

func _fill_wilderness() -> void:
	# Measure the way along dry land, so a town across a river never counts
	# as coverage for an empty bank or an island of its own.
	var current_paths: bool = config.version >= RELIEF_VERSION
	if current_paths and not _check_access(true): return
	var distance := PackedInt32Array()
	distance.resize(_map.width * _map.height)
	distance.fill(0x7fff)
	var dry := PackedByteArray()
	dry.resize(distance.size())
	for y in _map.height:
		for x in _map.width: dry[y * _map.width + x] = int(_walkable(Vector2i(x, y)))
	var origins: Array[Vector2i] = []
	var options := [["SpringOfStrength", "GnomeMerchant", "MageWagon", "TraderWagon", "TrainingCamp"],
		["Teacher", "SpringOfDexterity", "MageWagon", "GnomeTinkerer"], ["Master", "GnomeAlchemist", "Dungeon1", "WanderersCitadel"]]
	var variety := {}
	for item: Dictionary in _map.objects:
		if item.group in ["buildings", "additional_buildings", "artefacts", "mines", "global_spells", "laboratories"]:
			origins.append(Vector2i(item.x, item.y))
		if item.group == "additional_buildings": variety.get_or_add(item.name, []).append(Vector2i(item.x, item.y))
	# Roads to new services can raise land across an inlet.
	var follow_roads: bool = config.version >= SCENERY_BUDGET_VERSION and not config.naval and config.roads
	var terrain := _map.terrain.duplicate() if follow_roads else PackedByteArray()
	_spread_wilderness(distance, origins, dry)
	var candidates: Array[Vector2i] = []
	for y in range(3, _map.height - 3):
		for x in range(3, _map.width - 3):
			var at := y * _map.width + x
			if _exploration_access[at] >= -1 and _reserved[at] == 0 and _gate_apron[at] == 0 and dry[at] != 0:
				candidates.append(Vector2i(x, y))
	var paths_dirty := false
	var spacing := 17 if config.version >= GUARDED_PRIZES_VERSION else WILDERNESS_SPACING
	# Stock sites are four or five tiles apart and as common far from a
	# castle as near one.
	if config.version >= STOCK_LAYOUT_VERSION: spacing = 9
	for visit in _map.width * _map.height / 60:
		var point := NO_SPOT
		var score := -INF
		var index := candidates.size() - 1
		while index >= 0:
			var candidate := candidates[index]
			var offset := candidate.y * _map.width + candidate.x
			if distance[offset] <= spacing or _reserved[offset] != 0:
				candidates[index] = candidates[-1]
				candidates.pop_back()
			else:
				var priority := mini(80, distance[offset]) + _hash(candidate.x, candidate.y, 5281) * 3.0
				if priority > score:
					score = priority
					point = candidate
			index -= 1
		if point == NO_SPOT: break
		var pool: Array = options[_landform(point)].duplicate()
		if config.guards == "none": pool.erase("Dungeon1")
		_shuffle(pool)
		var scores := {}
		for name: String in pool:
			var placed: Array = variety.get(name, [])
			var repeat := placed.any(func(site: Vector2i) -> bool: return site.distance_squared_to(point) < 22 * 22)
			scores[name] = placed.size() + (5 if repeat else 0)
		pool.sort_custom(func(a: String, b: String) -> bool: return int(scores[a]) < int(scores[b]))
		_missed_trail = false
		var site := {}
		# Stock maps scatter about four resource piles per thousand land
		# tiles between their buildings. Every third stop is a pile.
		if config.version >= STOCK_LAYOUT_VERSION and visit % 3 == 2:
			var amount := 6 + 6 * ECONOMIES.find(config.resources)
			var pile := _add_pickup(point, -1, amount, 4, true, _region_at(point))
			if pile >= 0:
				paths_dirty = true
				var placed: Dictionary = _map.objects[pile]
				_spread_wilderness(distance, [Vector2i(placed.x, placed.y)], dry)
				continue
		for name: String in pool:
			site = _add_exploration_site(name, point, 5, -1, _region_at(point))
			if not site.is_empty(): break
		if site.is_empty():
			if current_paths and paths_dirty:
				# A new site may interrupt a trail. In version 18 a failed
				# fit still gets a second try without rebuilding the paths.
				if (_missed_trail or not _valued()) and not _check_access(true): return
				paths_dirty = false
				continue
			# The selected point may be unusable because of a narrow coast.
			# Drop it without falsely filling the surrounding distance field.
			# Version 12 also drops its immediate neighbors: they share the
			# same search area and would fail the same way, one by one.
			if config.version >= LIVING_WILDS_VERSION:
				candidates.assign(candidates.filter(func(other: Vector2i) -> bool: return absi(other.x - point.x) > 2 or absi(other.y - point.y) > 2))
			else: candidates.erase(point)
		else:
			paths_dirty = true
			variety.get_or_add(site.name, []).append(Vector2i(site.x, site.y))
			var queue: Array[Vector2i] = [Vector2i(site.x, site.y)]
			if follow_roads and site.name in ROAD_SERVICES and terrain != _map.terrain:
				# Extend the existing distances from both banks of every
				# new crossing. No other old distances can get longer.
				for i in terrain.size():
					if terrain[i] == _map.terrain[i]: continue
					var corner := Vector2i(i % (_map.width + 1), i / (_map.width + 1))
					for delta: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, -Vector2i.ONE]:
						var cell := corner + delta
						if not _inside(cell) or dry[_index(cell)] != 0 or not _walkable(cell): continue
						dry[_index(cell)] = 1
						for step: Vector2i in ELInterception.DIRECTIONS:
							var bank := cell + step
							if _inside(bank) and distance[_index(bank)] < 0x7fff: queue.append(bank)
				terrain = _map.terrain.duplicate()
			_spread_wilderness(distance, queue, dry, 1)
	var farthest := 0
	for y in range(3, _map.height - 3):
		for x in range(3, _map.width - 3):
			var index := y * _map.width + x
			if _exploration_access[index] >= -1 and dry[index] != 0:
				farthest = maxi(farthest, distance[index])
	report.wilderness_distance = farthest

func _spread_wilderness(distance: PackedInt32Array, origins: Array[Vector2i], dry: PackedByteArray, new_stops := -1) -> void:
	for i in (origins.size() if new_stops < 0 else new_stops): distance[_index(origins[i])] = 0
	var directions := ELInterception.DIRECTIONS if config.version >= RELIEF_VERSION and not config.naval else CARDINAL
	var cursor := 0
	while cursor < origins.size():
		var at := origins[cursor]
		cursor += 1
		var next_distance := distance[at.y * _map.width + at.x] + 1
		for direction: Vector2i in directions:
			var next := at + direction
			if not _inside(next): continue
			var index := next.y * _map.width + next.x
			if distance[index] <= next_distance or dry[index] == 0: continue
			distance[index] = next_distance
			origins.append(next)

func _make_wilderness_stops() -> void:
	var options := ["GnomeMerchant", "MageWagon", "Master", "SpringOfStrength", "SpringOfDexterity"]
	for y in range(10, _map.height - 5, 20):
		for x in range(10, _map.width - 5, 20):
			var desired := NO_SPOT
			var best := 9 * 9
			# Find an empty pocket instead of copying the opening resource
			# cluster. Sample offsets inside each stretch of wilderness.
			for offset_y in [-6, -2, 2, 6]:
				for offset_x in [-6, -2, 2, 6]:
					var point := Vector2i(x + offset_x, y + offset_y)
					if not _walkable(point) or _exploration_access[point.y * _map.width + point.x] < -1: continue
					var distance := 20 * 20
					for item: Dictionary in _map.objects:
						distance = mini(distance, point.distance_squared_to(Vector2i(item.x, item.y)))
						if distance <= best: break
					if distance <= best: continue
					desired = point
					best = distance
			if desired != NO_SPOT:
				_add_exploration_site(options[_next(options.size())], desired, 4, -1, _region_at(desired))

func _site_gap() -> int:
	if config.version >= STOCK_LAYOUT_VERSION: return 5
	return FRONTIER_SITE_GAP if config.version >= GUARDED_PRIZES_VERSION else 0

func _add_exploration_site(name: String, near: Vector2i, radius: int, home := -1, region := -1, params := "", group := "additional_buildings") -> Dictionary:
	var table := "Artefacts" if group == "artefacts" else "AdditionalBuildings"
	var row: Dictionary = _profile.table(table).get(name, {})
	if not _model(row): return {}
	var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
	var gap := _site_gap()
	if config.version >= GUARDED_PRIZES_VERSION and ELAdditionalBuildings.DUNGEONS.has(name) and home >= 0:
		gap = 5
	var pos := _find_spot(near, size, radius, home, true, true, true, region, gap)
	if pos == NO_SPOT and config.version >= GUARDED_PRIZES_VERSION and name == "Dungeon1" and home >= 0:
		pos = _find_spot(near, size, radius, home, true, true, true, region)
	if pos == NO_SPOT: return {}
	var approach := _expedition_trail(Rect2i(pos, size))
	var children: Array = [] if params.is_empty() else [_node("params", {}, params)]
	var item := _place(group, name, pos, row, 0, "", children)
	_important.append(int(item.permanent_id) - 1)
	_protect_route(approach, _exploration_access)
	if config.version >= PLACEMENT_VERSION and name in ROAD_SERVICES:
		if home >= 0:
			var origin := Vector2i(_starts[home].x, _starts[home].y)
			_connect_site(origin, item, size)
		elif config.roads and config.version >= STOCK_LAYOUT_VERSION:
			# Wind the track in from the road network instead of following
			# the straight search tree.
			var origin := Vector2i(approach % _map.width, approach / _map.width)
			# Some remote services have proper branches to the nearest
			# network. The rest keep their local tracks.
			if _valued() and _hash(pos.x, pos.y, 8413) < 0.48:
				var nearest: Dictionary = _starts[_owner(pos)]
				origin = Vector2i(nearest.x, nearest.y)
			_connect_site(origin, item, size, true, false)
		elif config.roads:
			_join_wilderness_track(approach)
	elif config.version >= RELIEF_VERSION and config.version < PLACEMENT_VERSION and config.roads:
		_join_wilderness_track(approach)
	if config.version >= PLACEMENT_VERSION and group == "artefacts" and config.guards != "none":
		_add_guard(pos - Vector2i(2, 1), _owner(pos), 4, item, size)
	return item

func _join_wilderness_track(approach: int) -> void:
	var offset := approach
	var trail := PackedInt32Array()
	for step in 12:
		if offset < 0 or not _walkable(Vector2i(offset % _map.width, offset / _map.width)): return
		if _map.roads[offset] > 4:
			for at: int in trail: _map.roads[at] = 7
			return
		trail.append(offset)
		offset = _exploration_access[offset]

## Find a reachable stand beside the prospective site. Its footprint must
## leave its own route intact, including the side cells of a naval diagonal.
func _expedition_trail(footprint: Rect2i, obstacles := {}, approaches: Array[Vector2i] = []) -> int:
	var perimeter := footprint.grow(1)
	# -2 disables the shortcut (custom obstacles are not part of the memo).
	var shallowest := -2
	if obstacles.is_empty() and _exploration_access.size() == _map.width * _map.height:
		shallowest = 1 << 30
		for y in range(footprint.position.y, footprint.end.y):
			for x in range(footprint.position.x, footprint.end.x):
				if not _inside(Vector2i(x, y)): continue
				var cell := y * _map.width + x
				if _exploration_access[cell] >= -1: shallowest = mini(shallowest, _trail_depth_at(cell))
	for y in range(perimeter.position.y, perimeter.end.y):
		for x in range(perimeter.position.x, perimeter.end.x):
			var point := Vector2i(x, y)
			if footprint.has_point(point) or not _walkable(point): continue
			if not approaches.is_empty() and point not in approaches: continue
			var approach := y * _map.width + x
			if _exploration_access[approach] < -1: continue
			var offset := approach
			while offset >= 0:
				# Below the shallowest footprint cell the walk can no longer
				# meet the footprint, so the memoized remainder decides.
				if shallowest > -2 and _trail_depth_at(offset) < shallowest:
					offset = -1 if _trail_clear[offset] == 1 else -3
					break
				var tile := Vector2i(offset % _map.width, offset / _map.width)
				var parent := _exploration_access[offset]
				if footprint.has_point(tile) or obstacles.has(tile) or (_occupied[offset] != 0 and parent >= 0): break
				if config.naval and parent >= 0:
					var from := Vector2i(parent % _map.width, parent / _map.width)
					if tile.x != from.x and tile.y != from.y:
						var side_a := Vector2i(tile.x, from.y)
						var side_b := Vector2i(from.x, tile.y)
						if footprint.has_point(side_a) or footprint.has_point(side_b) or obstacles.has(side_a) or obstacles.has(side_b): break
						if _occupied[from.y * _map.width + tile.x] != 0 or _occupied[tile.y * _map.width + from.x] != 0: break
				offset = parent
			if offset == -1: return approach
	return -1

## Route-tree depth of a reached cell (the root is 0), memoized together
## with whether every step to the root avoids occupied cells.
func _trail_depth_at(cell: int) -> int:
	if _trail_stale:
		_trail_depth.resize(_map.width * _map.height)
		_trail_depth.fill(-1)
		_trail_clear.resize(_trail_depth.size())
		_trail_clear.fill(0)
		_trail_stale = false
	if _trail_depth[cell] >= 0: return _trail_depth[cell]
	var chain := PackedInt32Array()
	var offset := cell
	while offset >= 0 and _trail_depth[offset] < 0:
		chain.append(offset)
		offset = _exploration_access[offset]
	var depth := -1 if offset < 0 else _trail_depth[offset]
	var clear := 1 if offset < 0 else _trail_clear[offset]
	for index in range(chain.size() - 1, -1, -1):
		var at := chain[index]
		var parent := _exploration_access[at]
		depth += 1
		if parent >= 0 and clear == 1:
			if _occupied[at] != 0: clear = 2
			elif config.naval:
				var x := at % _map.width
				var y := at / _map.width
				var px := parent % _map.width
				var py := parent / _map.width
				if x != px and y != py and (_occupied[y * _map.width + px] != 0 or _occupied[py * _map.width + x] != 0): clear = 2
		_trail_depth[at] = depth
		_trail_clear[at] = clear
	return _trail_depth[cell]

func _make_legacy_scenery() -> void:
	if int(config.scenery) == 0 or _catalog.scenery.is_empty(): return
	var target := _map.width * _map.height * int(config.scenery) / 180
	for attempt in target * 5:
		if target <= 0: break
		var pos := Vector2i(2 + _next(_map.width - 5), 2 + _next(_map.height - 5))
		var near_home := false
		for start: Dictionary in _starts:
			if pos.distance_to(Vector2i(start.x, start.y)) < 7: near_home = true
		if near_home or _noise(pos.x, pos.y, 12.0, 821) < 0.45: continue
		var entry: Dictionary = _catalog.scenery[_next(_catalog.scenery.size())]
		var size: Vector2i = ELAdventureGrid.footprint(entry.row, 0).size
		if not _fits(pos, size, true, true): continue
		_place("terrain_objects", entry.name, pos, entry.row)
		target -= 1

func _scenery_catalog() -> Dictionary:
	var pools := {}
	var rows := _profile.table("TerrObj")
	var keys := _keys(rows)
	for color: String in COLORS:
		var plants: Array[Dictionary] = []
		var stones: Array[Dictionary] = []
		var landmarks: Array[Dictionary] = []
		var brush: Array[Dictionary] = []
		var canopy: Array[Dictionary] = []
		var groves: Array[Dictionary] = []
		var rocks: Array[Dictionary] = []
		var cliffs: Array[Dictionary] = []
		var undergrowth: Array[Dictionary] = []
		var families: Array = SCENERY_FAMILIES[color]
		# Version 14 takes each ground's props from its own art set.
		if config.version >= CLIMATE_PROPS_VERSION and color in ["Red", "Black"]:
			families = SCENERY_FAMILIES["Black" if color == "Red" else "Red"]
		for key: String in keys:
			var name := key.to_lower()
			var plant: bool = families[0].any(func(prefix: String) -> bool: return name.begins_with(prefix))
			if not plant and not families[1].any(func(prefix: String) -> bool: return name.begins_with(prefix)): continue
			var row: Dictionary = rows[key]
			if not _model(row) or row.get("Bridge", 0): continue
			var size: Vector2i = ELAdventureGrid.footprint(row, 0).size
			var span := maxi(size.x, size.y)
			var entry := {"name": key, "row": row}
			if span == 1 and plant and ELAdventureGrid.footprint(row, 0).cells.is_empty(): undergrowth.append(entry)
			if span > 4:
				if span <= 8: landmarks.append(entry)
				if not plant and span <= (12 if config.version >= REGIONAL_LANDSCAPES_VERSION else 10): cliffs.append(entry)
			elif plant:
				plants.append(entry)
				if name.contains("bush"): brush.append(entry)
				else:
					canopy.append(entry)
					if span >= 3: groves.append(entry)
			else:
				stones.append(entry)
				if span >= 3: rocks.append(entry)
		# A content pack can use different terrain object names.
		if plants.is_empty() and stones.is_empty(): plants.assign(_catalog.scenery)
		pools[color] = {"plants": plants, "stones": stones, "landmarks": landmarks, "brush": brush, "canopy": canopy,
			"groves": groves, "landscape_rocks": rocks, "cliffs": cliffs, "undergrowth": undergrowth}
	return pools

func _scenery_land(rim := 2) -> PackedByteArray:
	var land := PackedByteArray()
	land.resize(_map.width * _map.height)
	for y in range(rim, _map.height - rim):
		for x in range(rim, _map.width - rim):
			if _walkable(Vector2i(x, y)): land[y * _map.width + x] = 1
	return land

func _make_scenery() -> void:
	var pools := _scenery_catalog()
	# Stock woods run to the edge of the map.
	var land := _scenery_land(0 if config.version >= STOCK_LAYOUT_VERSION else 2)
	if config.version >= STOCK_LAYOUT_VERSION:
		_make_vein_scenery(land, pools)
		return
	if config.version >= REGIONAL_LANDSCAPES_VERSION:
		_make_regional_scenery(land, pools)
		return
	if config.version >= WILDERNESS_VERSION:
		_make_groves(land, pools)
		if config.version >= FRONTIERS_VERSION: _fill_scenery_between_groves(land, pools)
		return
	# Give each patch of land its own budget. Coastlines and the backs of
	# homelands get coverage even when most of the world is water.
	for top in range(2, _map.height - 2, SCENERY_PATCH_SIZE):
		for left in range(2, _map.width - 2, SCENERY_PATCH_SIZE):
			var area := Rect2i(left, top, SCENERY_PATCH_SIZE, SCENERY_PATCH_SIZE)
			_make_scenery_patch(area, land, pools)

## Keep the body of a snowy ridge intact. Thin its loose fringe of
## pines, leaving the castle ring and already placed cliffs alone.
func _thin_snow_stands(order: Array[Vector2i], open: PackedByteArray) -> void:
	for point: Vector2i in order:
		var i := _index(point)
		if _occupied[i] != 0 or (not _ring_mask.is_empty() and _ring_mask[i] != 0): continue
		if _cell_ground(point) != "Blue": continue
		var neighbors := 0
		for d: Vector2i in ELInterception.DIRECTIONS:
			var other := point + d
			if _inside(other) and open[_index(other)] == 0: neighbors += 1
		if neighbors <= 4 and _hash(point.x, point.y, 6293) < 0.18: open[i] = 1

## A rare shop has a three-cell entrance. Face it toward the lane
## already serving it so the guard can watch the whole approach.
func _shop_front(body: Rect2i, land: PackedByteArray, open: PackedByteArray, kept: PackedByteArray) -> bool:
	var center := body.get_center()
	var facing := Vector2(_trade_facing.get(body.position, Vector2i.ZERO)).normalized()
	var door := NO_SPOT
	var best := -1
	for d: Vector2i in CARDINAL:
		var step := center
		if d.x != 0: step.x = body.position.x - 1 if d.x < 0 else body.end.x
		else: step.y = body.position.y - 1 if d.y < 0 else body.end.y
		var street := step + d
		if not _inside(street) or land[_index(street)] == 0 or _occupied[_index(street)] != 0: continue
		var score := 0
		for i in range(-1, 2):
			var at := step + Vector2i(d.y, -d.x) * i
			if not _inside(at): continue
			var idx := _index(at)
			if land[idx] == 0 or _occupied[idx] != 0: continue
			score += 2 + open[idx] + 8 * int(_reserved_route(idx) or kept[idx] != 0)
		if score == 0: continue
		score += 3 * open[_index(street)]
		# Two nearby buildings can be a long walk apart if both doors
		# face away from the path between them.
		score += roundi(24.0 * maxf(0.0, facing.dot(Vector2(d))))
		if score > best:
			best = score
			door = street
	if door == NO_SPOT: return false
	var edge := body.grow(1)
	for y in range(edge.position.y, edge.end.y):
		for x in range(edge.position.x, edge.end.x):
			var at := Vector2i(x, y)
			if not _inside(at) or body.has_point(at): continue
			var idx := _index(at)
			if door.distance_squared_to(at) <= 2:
				open[idx] = 1
				kept[idx] = 1
			elif kept[idx] == 0 and not _reserved_route(idx):
				open[idx] = 0
	open[_index(door)] = 1
	kept[_index(door)] = 1
	return true

## Version 13 follows the stock maps: about half the land is solid cliff and
## wood in rounded masses, and travel runs along a maze of lanes two to four
## tiles wide between them. Roads keep a three-tile lane, every site, creature
## and enclosed yard gets a winding lane to the network, and the rest is
## filled with the stock prop mix of its ground, the largest cliffs first.
## Gaps left inside a mass get single-tile props so it holds no sealed pocket.
## (Content without the stock props keeps the older noise veins.)
func _make_vein_scenery(land: PackedByteArray, pools: Dictionary) -> void:
	var w := _map.width
	var h := _map.height
	if config.roads:
		_tidy_roads()
		_paint_road_ground()
	var art := ELAdventureArt.new(_map)
	var open := PackedByteArray()
	open.resize(w * h)
	var mixes := _stock_scenery_mix()
	var lanes := _lane_mask if not mixes.is_empty() else PackedByteArray()
	var kept := PackedByteArray()
	kept.resize(w * h)
	for y in h:
		for x in w:
			var i := y * w + x
			if land[i] == 0: continue
			# Site trails are straight search lines; the woods may close over
			# them. Reconnection and the access checks run on the result.
			var keep := _map.roads[i] != 0
			if not lanes.is_empty():
				# Stock layout: solid masses between a network of lanes.
				if keep: _mark_radius(open, Vector2i(x, y), 1)
				elif lanes[i] != 0: open[i] = 1
				if not _home_ways.is_empty() and _home_ways[i] != 0:
					open[i] = 1
					kept[i] = 1
				continue
			# Stock cover by ground: Red about 62%, Green 45%, Black 42%,
			# Blue 24%. Lighter ground gets more channels and glades.
			var openness: float = {"Blue": 1.9, "Green": 1.0, "Black": 1.1, "Red": 0.55}.get(ELAdventureArt.terrain_color(_map.tile(x, y)), 1.0)
			var warp := Vector2(_noise(x, y, 17.0, 6311) - 0.5, _noise(x, y, 17.0, 6317) - 0.5) * 9.0
			var ridge := absf(_noise(x + warp.x, y + warp.y, 13.0, 6323) - 0.5)
			if ridge < 0.03 * openness: keep = true
			if _noise(x, y, 5.0, 6329) > 1.0 - 0.14 * openness: keep = true
			if keep: _mark_radius(open, Vector2i(x, y), 1)
	# Sites keep a two-tile apron, castles a homeland yard, harbors a quay.
	# Stock castles stand among their woods: scenery covers about two
	# fifths of the two tiles around the walls, and only the gate side,
	# where the hero starts, stays clear.
	for item: Dictionary in _map.objects:
		if item.group in ["terrain_objects", "np_heroes"]: continue
		if not lanes.is_empty() and ELFirstScenario.is_castle(item):
			# The castle's front row is where recruits appear
			# (ELGlobalSpells.castle_spot); it and the row beyond stay open,
			# and so do the three rows before the stairs.
			var castle_size := Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
			if _valued():
				# Let the woods meet the side walls in irregular groups.
				# The doors, roads and measured walks take precedence.
				var wall := Rect2i(Vector2i(item.x, item.y), castle_size).grow(2)
				var snow := ELXml.value(item.node, "color") == "Blue"
				var around := wall.grow(6 if snow else 2).intersection(Rect2i(0, 0, w, h))
				for y in range(around.position.y, around.end.y):
					for x in range(around.position.x, around.end.x):
						var i := y * w + x
						if kept[i] != 0 or _map.roads[i] != 0: continue
						if snow and _cell_ground(Vector2i(x, y)) == "Blue":
							if _noise(x, y, 5.0, 1261) < (0.59 if wall.has_point(Vector2i(x, y)) else 0.55):
								open[i] = 1
								kept[i] = 1
							continue
						if _noise(x, y, 4.0, 1261) >= 0.16: open[i] = 0
						# Islands already have open paths to their harbors.
						var dry := _cell_ground(Vector2i(x, y)) in ["Red", "Black"]
						if not dry and not config.naval and not wall.has_point(Vector2i(x, y)) and _noise(x, y, 5.0, 8611) < 0.33:
							open[i] = 1
							kept[i] = 1
			var clear := _castle_front(item, castle_size)
			if _valued() and ELXml.value(item.node, "color") in ["Red", "Black"] and _hash(item.x, item.y, 15013) > 0.08:
				# Clumps of scrub can flank the stairs on dry ground.
				# Leave the landing and the center of the steps clear.
				var stairs := _castle_front(item, castle_size, 3, 3)
				for k in [1, 2, 3, 4, 8, 9, 15, 16]: clear.append(stairs[k])
			elif config.version >= STOCK_LAYOUT_VERSION: clear.append_array(_castle_front(item, castle_size, 3, 3))
			for cell: Vector2i in clear:
				if _inside(cell):
					open[cell.y * w + cell.x] = 1
					kept[cell.y * w + cell.x] = 1
			continue
		var size := Vector2i.ONE if item.group == "heroes" else Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
		var body := Rect2i(Vector2i(item.x, item.y), size)
		if _valued() and config.guards != "none" and not lanes.is_empty() and _advanced_shop(item):
			if (config.version >= SCENERY_BUDGET_VERSION or size == Vector2i(3, 3)) and _shop_front(body, land, open, kept): continue
		var margin := 2 if not lanes.is_empty() and item.group == "heroes" else 1
		if _valued() and margin == 2 and _cell_ground(body.position) in ["Red", "Black"]: margin = 1
		var area := body.grow(margin).intersection(Rect2i(0, 0, w, h))
		# Stock sites leave about half their rim open, on the side they are
		# entered from; woods and rock close in behind them.
		var facing := Vector2.ZERO
		if not lanes.is_empty() and item.group != "heroes": facing = _toward_lane(lanes, body)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				if facing != Vector2.ZERO and not body.has_point(Vector2i(x, y)):
					var out := (Vector2(x, y) + Vector2.ONE * 0.5 - (Vector2(body.position) + Vector2(body.size) * 0.5)).normalized()
					if out.dot(facing) < -0.15: continue
				open[y * w + x] = 1
				kept[y * w + x] = 1
	if lanes.is_empty():
		for anchor: Vector2i in _anchors: _mark_radius(open, anchor, 4)
	for port: Dictionary in _ports:
		_mark_radius(open, Vector2i(port.land[0], port.land[1]), 2)
		_mark_radius(kept, Vector2i(port.land[0], port.land[1]), 2)
	if not lanes.is_empty():
		for item: Dictionary in _map.objects:
			if item.group == "np_heroes":
				open[int(item.y) * w + int(item.x)] = 1
				kept[int(item.y) * w + int(item.x)] = 1
		if _valued(): _home_woods_ring(open, land, kept)
		_narrow_open_ground(open, land, kept)
	if config.version >= SCENERY_BUDGET_VERSION: _widen_clearings(open, land, art)
	var fill := PackedByteArray()
	fill.resize(w * h)
	var order: Array[Vector2i] = []
	for y in h:
		for x in w:
			var i := y * w + x
			if land[i] != 0 and open[i] == 0 and (_occupied[i] == 0 or (not _ring_force.is_empty() and _ring_force[i] != 0)):
				fill[i] = 1
				order.append(Vector2i(x, y))
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _hash(a.x, a.y, 6337) < _hash(b.x, b.y, 6337))
	var sized := {}
	for color: String in COLORS:
		var pool: Dictionary = pools[color]
		var bands := {"woods": [[], [], []], "rocks": [[], [], []]}
		for kind: String in ["plants", "stones"]:
			for entry: Dictionary in pool[kind]:
				var shape := ELAdventureGrid.footprint(entry.row, 0)
				if shape.cells.is_empty(): continue
				var span := maxi(shape.size.x, shape.size.y)
				if span > 8: continue
				var band := 0 if span >= 3 else (1 if span == 2 else 2)
				bands["woods" if kind == "plants" else "rocks"][band].append(entry)
		for kind: String in ["landscape_rocks"]:
			for entry: Dictionary in pool[kind]:
				if not bands.rocks[0].has(entry): bands.rocks[0].append(entry)
		sized[color] = bands
	# Naval guards reserve straight harbor lanes. The woods only need to
	# avoid real footprints and a one-tile margin; the access checks after
	# this pass see the finished grid.
	var reserved := _reserved
	_reserved = PackedByteArray()
	_reserved.resize(w * h)
	# Old site trails are straight search lines, so the woods may cover them.
	var trails := _scenery_paths
	_scenery_paths = PackedByteArray()
	_scenery_paths.resize(w * h)
	for item: Dictionary in _map.objects:
		var size := Vector2i.ONE if item.group in ["heroes", "np_heroes"] else Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
		var margin := 0 if item.group == "terrain_objects" or (not mixes.is_empty() and item.group != "heroes") else 1
		if not mixes.is_empty() and item.group == "terrain_objects":
			# Only a prop's solid cells: the holes in a cliff's box get filled.
			for cell: Vector2i in ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).cells:
				var at := Vector2i(item.x, item.y) + cell
				if _inside(at): _reserved[at.y * w + at.x] = 1
			continue
		var area := Rect2i(Vector2i(item.x, item.y), size).grow(margin).intersection(Rect2i(0, 0, w, h))
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x): _reserved[y * w + x] = 1
	if not mixes.is_empty():
		# Stock mix, strictly largest first so the big cliffs find room.
		# The cliffs start from the cores of the masses, farthest from any
		# lane, so smaller props do not fragment a mass before its cliff.
		# Rocky ground favours cliffs and stones, the rest favours trees,
		# so each mass keeps one character.
		var depth := PackedInt32Array()
		depth.resize(w * h)
		var rim: Array[Vector2i] = []
		for point: Vector2i in order:
			var edge := false
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var next: Vector2i = point + step
				if not _inside(next) or fill[next.y * w + next.x] == 0: edge = true
			if edge:
				depth[point.y * w + point.x] = 1
				rim.append(point)
		var head := 0
		while head < rim.size():
			var at := rim[head]
			head += 1
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var next: Vector2i = at + step
				if not _inside(next) or fill[next.y * w + next.x] == 0 or depth[next.y * w + next.x] != 0: continue
				depth[next.y * w + next.x] = depth[at.y * w + at.x] + 1
				rim.append(next)
		var cores := order.duplicate()
		cores.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var da := depth[a.y * w + a.x]
			var db := depth[b.y * w + b.x]
			return da > db if da != db else _hash(a.x, a.y, 6337) < _hash(b.x, b.y, 6337))
		# Version 18 tries these same shapes at thousands of positions.
		# Keep all four rotations and the two preference orders per band.
		var ranks := {}
		if _valued():
			_prop_climates.resize(w * h)
			for color: String in mixes:
				ranks[color] = []
				for choices: Array in mixes[color]:
					# Different models or rotations can occupy exactly the same
					# cells. Include the bounds because they must fit the map.
					var keys := {}
					for entry: Dictionary in choices:
						entry.shapes = []
						for turn in 4:
							var shape := ELAdventureGrid.footprint(entry.row, turn * 4)
							var cells: Array = shape.cells.duplicate()
							cells.sort()
							shape.probe = keys.get_or_add([shape.size, cells], keys.size())
							entry.shapes.append(shape)
					ranks[color].append([_rank_props(choices, false), _rank_props(choices, true)])
		for tier in 5:
			if tier == 3 and not lanes.is_empty():
				# The large props stand on whole masses; the paths to the
				# pockets then wind around them through the rest.
				if _valued(): _thin_snow_stands(order, open)
				_join_open_ground(open, land)
				if _valued(): _shape_lanes(open, land, kept)
				order.clear()
				for y in h:
					for x in w:
						var i := y * w + x
						fill[i] = int(land[i] != 0 and open[i] == 0 and (_occupied[i] == 0 or (not _ring_force.is_empty() and _ring_force[i] != 0)))
						if fill[i] != 0: order.append(Vector2i(x, y))
				order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _hash(a.x, a.y, 6337) < _hash(b.x, b.y, 6337))
			for point: Vector2i in (cores if tier < 3 else order):
				if _occupied[point.y * w + point.x] != 0 and (_ring_force.is_empty() or _ring_force[point.y * w + point.x] == 0): continue
				var color := _cell_ground(point)
				if not mixes.has(color): color = _colors[_owner(point)]
				if not mixes.has(color): continue
				# Leave room for smaller outcrops and scrub close to volcanic towers.
				if _valued() and tier < 3 and color == "Red" and not _ring_inside.is_empty() and _ring_inside[_index(point)] != 0: continue
				var choices: Array = mixes[color][tier]
				if choices.is_empty(): continue
				var rocky := _rock[point.y * (w + 1) + point.x] > 0.45 or _noise(point.x, point.y, 11.0, 6343) > (0.48 if color in ["Red", "Black"] else 0.78)
				if _valued() and color in ["Red", "Black"] and tier >= 3:
					rocky = _noise(point.x, point.y, 7.0, 6343) > 0.62
					# Leave some of the last gaps for shrubs and craters
					# instead of lining every volcanic path with stones.
					if color == "Red" and tier == 4 and _hash(point.x, point.y, 6593) < 0.54: continue
				var climate := color if config.version >= CLIMATE_PROPS_VERSION else ""
				if not _place_stock_prop(point, choices, rocky, fill, 6 if tier < 3 else 3, climate) and (tier >= 3 or rocky):
					# Stock masses are mostly three-tile clumps: before a gap
					# falls to the single-tile fillers, try every clump that
					# fits, largest first.
					var ranked: Array = ranks[color][tier][int(rocky)] if not ranks.is_empty() else _rank_props(choices, rocky)
					_place_largest_prop(point, ranked, fill, climate)
		_fill_mass_gaps(land, open, fill)
		_prop_climates.clear()
	else:
		# Stock props average about five cells: try the large band twice.
		for band in [0, 0, 1, 2]:
			for point: Vector2i in order:
				if _occupied[point.y * w + point.x] != 0 and (_ring_force.is_empty() or _ring_force[point.y * w + point.x] == 0): continue
				var color := ELAdventureArt.terrain_color(_map.tile(point.x, point.y))
				if not sized.has(color): color = _colors[_owner(point)]
				var field := point.y * (w + 1) + point.x
				# Stock green and snow land is mostly forest; dry land mixes rock.
				var rocky := _rock[field] > 0.45 or _noise(point.x, point.y, 11.0, 6343) > (0.48 if color in ["Red", "Black"] else 0.78)
				var bands: Dictionary = sized[color]
				var pool: Array = bands.rocks[band] if rocky else bands.woods[band]
				if pool.is_empty(): pool = bands.woods[band] if rocky else bands.rocks[band]
				if band == 0:
					# Big masses first: try every large prop before giving up.
					for attempt in ceili(pool.size() / 5.0):
						if (_occupied[point.y * w + point.x] != 0 and (_ring_force.is_empty() or _ring_force[point.y * w + point.x] == 0)) or _place_scenery(point, pool, fill, true): break
				else: _place_scenery(point, pool, fill, true)
	for i in w * h: _reserved[i] = maxi(_reserved[i], reserved[i])
	_scenery_paths = trails

## Stock masses are rounded blocks ten to twenty tiles across, parted by
## lanes two to four tiles wide. Seeds on a jittered grid split the land
## into cells; the border between two cells becomes a lane unless that
## border is closed (about three in ten), which leaves long walls and dead
## ends. Roads are planned along these lanes. Lanes widen
## into small yards where three cells meet. Snow is the most open ground,
## with open fields between its stands of pine, and the dark Chaot ground
## the tightest.
func _cell_lanes() -> PackedByteArray:
	var w := _map.width
	var h := _map.height
	var widths := {"Blue": 2.9, "Green": 2.6, "Black": 2.4, "Red": 2.1}
	if _valued(): widths = {"Blue": 1.8, "Green": 2.4, "Black": 4.6, "Red": 1.5}
	var spacing := 24 if _valued() else 18
	var columns := ceili(float(w) / spacing) + 1
	var rows := ceili(float(h) / spacing) + 1
	var seeds: Array[Vector2] = []
	for gy in rows:
		for gx in columns:
			var jitter := Vector2(_hash(gx, gy, 6353), _hash(gx, gy, 6359)) * 0.8 + Vector2.ONE * 0.1
			seeds.append((Vector2(gx, gy) - Vector2.ONE * 0.5 + jitter) * spacing)
	var lanes := PackedByteArray()
	lanes.resize(w * h)
	for y in h:
		for x in w:
			var warp := Vector2(_noise(x, y, 9.0, 6367) - 0.5, _noise(x, y, 9.0, 6373) - 0.5) * (3.0 if _valued() else 6.0)
			var at := Vector2(x, y) + warp
			var gx := floori(at.x / spacing + 0.5)
			var gy := floori(at.y / spacing + 0.5)
			var near: Array = [[INF, -1], [INF, -1], [INF, -1]]
			for oy in range(-2, 3):
				for ox in range(-2, 3):
					var cx := gx + ox
					var cy := gy + oy
					if cx < 0 or cy < 0 or cx >= columns or cy >= rows: continue
					var index := cy * columns + cx
					var d := at.distance_to(seeds[index])
					if d < near[0][0]: near = [[d, index], near[0], near[1]]
					elif d < near[1][0]: near = [near[0], [d, index], near[1]]
					elif d < near[2][0]: near[2] = [d, index]
			var ground := ELAdventureArt.terrain_color(_map.tile(x, y))
			var width: float = widths.get(ground, 2.6)
			# Let snowy paths meet in broad fields. Leave room between
			# fields for the long cliff models before thinning the pines.
			var snow := ground == "Blue" and _valued()
			if ground == "Blue" and _noise(x, y, 13.0 if snow else 7.0, 6401) > (0.63 if snow else 0.8):
				lanes[y * w + x] = 1
				continue
			var a: int = mini(near[0][1], near[1][1])
			var b: int = maxi(near[0][1], near[1][1])
			var border: bool = near[1][0] - near[0][0] < width and _hash(a, b, 6379) >= (0.3 if snow else 0.3)
			var yard: bool = near[2][0] - near[0][0] < width * 0.9
			if border or yard: lanes[y * w + x] = 1
	# Stock lanes are two to four tiles wide even where they meet. The
	# middle of a wider patch becomes a small mass, so the patch turns
	# into a loop of lane around it.
	var depth := PackedInt32Array()
	depth.resize(w * h)
	var queue: Array[Vector2i] = []
	for y in h:
		for x in w:
			if lanes[y * w + x] == 0: continue
			var rim := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var near := Vector2i(x + dx, y + dy)
					if _inside(near) and lanes[near.y * w + near.x] == 0: rim = true
			if rim:
				depth[y * w + x] = 1
				queue.append(Vector2i(x, y))
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var near := at + Vector2i(dx, dy)
				if not _inside(near) or lanes[near.y * w + near.x] == 0 or depth[near.y * w + near.x] != 0: continue
				depth[near.y * w + near.x] = depth[at.y * w + at.x] + 1
				queue.append(near)
	for i in w * h:
		if depth[i] < 3: continue
		if _valued() and depth[i] < SNOW_FIELD_DEPTH and _cell_ground(Vector2i(i % w, i / w)) == "Blue": continue
		lanes[i] = 0
	return lanes

## Leave roads, harbors and narrow routes to starting sites open through
## the two rows of woods around a castle. Gates can then hold the exits.
func _home_woods_ring(open: PackedByteArray, land: PackedByteArray, kept: PackedByteArray) -> void:
	report.ring_exits = []
	_ring_force = PackedByteArray()
	if _ring_mask.is_empty(): return
	for home in _starts.size(): report.ring_exits.append(0)
	# The cells of every object and the row around it stay open; the rest of
	# the room a site keeps from its neighbors may take the ring's woods.
	var w := _map.width
	var near := PackedByteArray()
	near.resize(_ring_mask.size())
	var art := ELAdventureArt.new(_map)
	for item: Dictionary in _map.objects:
		if item.group == "terrain_objects": continue
		var size := Vector2i.ONE if item.group in ["heroes", "np_heroes"] else Vector2i(ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation)).size)
		var area := Rect2i(Vector2i(item.x, item.y), size).grow(1).intersection(Rect2i(0, 0, w, _map.height))
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x): near[y * w + x] = 1
	_ring_force.resize(_ring_mask.size())
	var exits := _sealed_ring_exits(land)
	for index in _ring_mask.size():
		if _ring_mask[index] == 0 or land[index] == 0: continue
		var at := Vector2i(index % _map.width, index / _map.width)
		if _map.roads[index] != 0 or _near_port(at):
			report.ring_exits[_owner(at)] += 1
			continue
		if exits[index] != 0 or _reserved_route(index): continue
		open[index] = 0
		kept[index] = 0
		# A planned track along the ring would keep it open; the woods close
		# it, and the access checks open what a site still needs.
		if not _scenery_paths.is_empty(): _scenery_paths[index] = 0
		if near[index] == 0: _ring_force[index] = 1

## Version 18: the ring keeps a narrow way out toward each of its home's
## own sites that the castle would no longer walk to past the closed ring,
## for a gate to hold; otherwise such a site would be reached only by ship,
## or the access repair would cut the ring wide open.
func _sealed_ring_exits(land: PackedByteArray) -> PackedByteArray:
	var w := _map.width
	var exits := PackedByteArray()
	exits.resize(_ring_mask.size())
	for home in _starts.size():
		var start: Dictionary = _starts[home]
		var mark := home + 1
		var targets: Array[int] = []
		targets.append_array(start.sites)
		if start.has("rewards"): targets.append_array(start.rewards)
		for round in targets.size():
			var reached := _ring_walk(home, exits)
			var missed := -1
			for id: int in targets:
				var item: Dictionary = _map.objects[id]
				var body := Rect2i(Vector2i(item.x, item.y), Vector2i(ELAdventureGrid.footprint(ELAdventureArt.new(_map).resolve(item).get("row", {}), int(item.rotation)).size))
				var near := false
				for y in range(body.position.y - 1, body.end.y + 1):
					for x in range(body.position.x - 1, body.end.x + 1):
						if _inside(Vector2i(x, y)) and not body.has_point(Vector2i(x, y)) and reached[y * w + x] != 0: near = true
				if not near:
					missed = id
					break
			if missed < 0: break
			var site: Dictionary = _map.objects[missed]
			var toward := Vector2i(site.x, site.y)
			var inner: Array[Vector2i] = []
			for index in _ring_mask.size():
				if reached[index] == 0 or _ring_mask[index] != 0 or _ring_home[index] != mark: continue
				var at := Vector2i(index % w, index / w)
				for delta: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next := at + delta
					if _inside(next) and _ring_mask[_index(next)] != 0 and _ring_home[_index(next)] == mark and exits[_index(next)] == 0:
						inner.append(at)
						break
			inner.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(toward) < b.distance_squared_to(toward))
			var opened := false
			for seed: Vector2i in inner.slice(0, 6):
				var previous := {seed: seed}
				var queue: Array[Vector2i] = [seed]
				var head := 0
				var found := NO_SPOT
				while head < queue.size() and found == NO_SPOT:
					var at := queue[head]
					head += 1
					for delta: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						var next := at + delta
						if not _inside(next) or previous.has(next) or not _walkable(next) or _occupied[_index(next)] != 0: continue
						if _ring_home[_index(next)] != mark:
							if at != seed:
								found = at
								break
							continue
						if _ring_mask[_index(next)] == 0: continue
						previous[next] = at
						queue.append(next)
				if found == NO_SPOT: continue
				var walk := found
				while walk != seed:
					exits[_index(walk)] = 1
					walk = previous[walk]
				opened = true
				break
			if not opened: targets.erase(missed)
	return exits

## The cells a castle walks to over open land once the rings close, but for
## their roads, harbors and the given exits.
func _ring_walk(home: int, exits: PackedByteArray) -> PackedByteArray:
	var w := _map.width
	var reached := PackedByteArray()
	reached.resize(w * _map.height)
	var queue: Array[Vector2i] = []
	for index in _ring_inside.size():
		if _ring_inside[index] != 0 and _ring_home[index] == home + 1 and _walkable(Vector2i(index % w, index / w)) and _occupied[index] == 0:
			reached[index] = 1
			queue.append(Vector2i(index % w, index / w))
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for delta: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + delta
			if not _inside(next): continue
			var index := _index(next)
			if reached[index] != 0 or not _walkable(next) or _occupied[index] != 0: continue
			if _ring_mask[index] != 0 and _map.roads[index] == 0 and not _near_port(next) and exits[index] == 0: continue
			reached[index] = 1
			queue.append(next)
	return reached

## Version 18: forgets the castles' rings, and the roads' detour around them.
func _drop_rings() -> void:
	for index in _ring_mask.size():
		var at := Vector2i(index % _map.width, index / _map.width)
		if _ring_mask[index] != 0 and _route_grid.region.has_point(at): _route_grid.set_point_weight_scale(at, _route_grid.get_point_weight_scale(at) / 4.0)
	_ring_mask = PackedByteArray()
	_ring_keep = PackedByteArray()
	_ring_inside = PackedByteArray()
	_ring_home = PackedByteArray()
	report.rings = false

## Version 18: marks the ring of woods around a castle as soon as it stands,
## reserving space for the first scroll, piles and paths to the exits.
func _mark_home_ring(castle: Dictionary, size: Vector2i) -> void:
	var w := _map.width
	if _ring_mask.is_empty():
		var land := w * _map.height
		if config.naval:
			land = 0
			for region: Dictionary in _land_regions: land += region.cells.size()
		# Four homes on a 64 by 64 map each have at most 1,024 cells.
		# A larger island map with as little land needs the same treatment.
		_compact_homes = land < int(config.players) * 1050
	var gap := 2 if _compact_homes else HOME_RING_GAP
	if _ring_mask.is_empty(): _ring_mask.resize(w * _map.height)
	if _ring_keep.is_empty(): _ring_keep.resize(w * _map.height)
	if _ring_inside.is_empty(): _ring_inside.resize(w * _map.height)
	if _ring_home.is_empty(): _ring_home.resize(w * _map.height)
	var body := Rect2i(Vector2i(castle.x, castle.y), size)
	var steps := PackedInt32Array()
	steps.resize(w * _map.height)
	steps.fill(-1)
	var queue: Array[Vector2i] = []
	var seeds: Array[Vector2i] = []
	for side: int in [2, 3]: seeds.append_array(_castle_front(castle, size, CASTLE_APRON, side))
	seeds.append_array(_castle_front(castle, size, 4, 2))
	seeds.append_array(_castle_front(castle, size, 4, 3))
	seeds.append_array(_castle_front(castle, size, 3, 0))
	seeds.append_array(_castle_front(castle, size, 5, 1))
	for cell: Vector2i in seeds:
		if _inside(cell) and _walkable(cell) and steps[_index(cell)] < 0 and not body.has_point(cell):
			steps[_index(cell)] = 0
			queue.append(cell)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		if steps[_index(at)] >= gap + 3: continue
		for step: Vector2i in ELInterception.DIRECTIONS:
			var next: Vector2i = at + step
			if not _inside(next) or not _walkable(next) or steps[_index(next)] >= 0 or body.has_point(next): continue
			steps[_index(next)] = steps[_index(at)] + 1
			queue.append(next)
	# On compact maps a building can form part of the border. On wider
	# maps there is room to keep its outer approaches clear as well.
	var keep := gap if _compact_homes else gap + (2 if w >= 128 else 1)
	for at: Vector2i in queue:
		var d := steps[_index(at)]
		if d >= gap and d <= gap + 1:
			_ring_mask[_index(at)] = 1
			# Roads cross the ring rather than run along it, where one gate
			# could not hold them.
			if _route_grid.region.has_point(at): _route_grid.set_point_weight_scale(at, _route_grid.get_point_weight_scale(at) * 4.0)
		if d <= keep: _ring_keep[_index(at)] = 1
		if d < gap: _ring_inside[_index(at)] = 1
		if d <= gap + 1 and _ring_home[_index(at)] == 0: _ring_home[_index(at)] = _starts.size() + 1

## The eight rows by six cells before a castle side, as the layout check
## measures the stock clear approach.
func _approach_cells(castle: Dictionary, walls: Vector2i, side: int) -> Array[Vector2i]:
	var gate := Vector2i(int(castle.x) - 1 + walls.x / 2, int(castle.y) - 1)
	var along := Vector2i.RIGHT
	var away := Vector2i.UP
	match ((int(castle.rotation) >> 2) + side) & 3:
		1:
			gate = Vector2i(int(castle.x) - 1, int(castle.y) - 1 + walls.y / 2)
			along = Vector2i.DOWN
			away = Vector2i.LEFT
		2:
			gate = Vector2i(int(castle.x) - 1 + walls.x / 2, int(castle.y) + walls.y)
			away = Vector2i.DOWN
		3:
			gate = Vector2i(int(castle.x) + walls.x, int(castle.y) - 1 + walls.y / 2)
			along = Vector2i.DOWN
			away = Vector2i.RIGHT
	var cells: Array[Vector2i] = []
	for depth in 8:
		for across in range(-2, 4): cells.append(gate + along * across + away * depth)
	return cells

func _near_road(at: Vector2i) -> bool:
	for y in range(at.y - 1, at.y + 2):
		for x in range(at.x - 1, at.x + 2):
			if _inside(Vector2i(x, y)) and _map.roads[y * _map.width + x] != 0: return true
	return false

func _near_port(at: Vector2i) -> bool:
	for port: Dictionary in _ports:
		if Vector2i(port.land[0], port.land[1]).distance_squared_to(at) <= 8: return true
	return false

## The cells in front of a castle's gate: the row ELGlobalSpells.castle_spot
## searches for a recruit's place, and the rows beyond it up to depth. Each
## further side turns a quarter: side 2 lies before the opposite wall and
## side 3 before the castle model's stairs.
func _castle_front(item: Dictionary, size: Vector2i, depth := 2, side := 0) -> Array[Vector2i]:
	var x := int(item.x)
	var y := int(item.y)
	var first: Vector2i
	var axis := Vector2i.RIGHT
	var out := Vector2i.UP
	match ((int(item.get("rotation", 0)) >> 2) + side) & 3:
		0: first = Vector2i(x - 1 + size.x / 2, y - 1)
		1:
			first = Vector2i(x - 1, y - 1 + size.y / 2)
			axis = Vector2i.DOWN
			out = Vector2i.LEFT
		2:
			first = Vector2i(x - 1 + size.x / 2, y + size.y)
			out = Vector2i.DOWN
		3:
			first = Vector2i(x + size.x, y - 1 + size.y / 2)
			axis = Vector2i.DOWN
			out = Vector2i.RIGHT
	var cells: Array[Vector2i] = []
	for row in depth:
		# Past the first two rows the apron widens by a tile on each side.
		var wide := 1 if row >= 2 else 0
		for offset in range(-2 - wide, 4 + wide):
			cells.append(first + axis * offset + out * row)
	return cells

## Direction from a site to the nearest lane cell within twelve tiles,
## or zero when none is near.
func _toward_lane(lanes: PackedByteArray, body: Rect2i) -> Vector2:
	var middle := Vector2(body.position) + Vector2(body.size) * 0.5
	var best := INF
	var direction := Vector2.ZERO
	var search := body.grow(12).intersection(Rect2i(0, 0, _map.width, _map.height))
	for y in range(search.position.y, search.end.y):
		for x in range(search.position.x, search.end.x):
			if lanes[y * _map.width + x] == 0 and _map.roads[y * _map.width + x] == 0: continue
			var offset := Vector2(x, y) + Vector2.ONE * 0.5 - middle
			if offset.length_squared() < best:
				best = offset.length_squared()
				direction = offset.normalized()
	return direction

## Stock open ground is two to four tiles wide even where lanes, roads
## and site aprons meet. The middle of a wider patch becomes woods, so
## the patch turns into a loop around a small mass. Roads, castle gates,
## site aprons and creatures stay open.
func _narrow_open_ground(open: PackedByteArray, land: PackedByteArray, kept: PackedByteArray) -> void:
	var w := _map.width
	var h := _map.height
	var depth := PackedInt32Array()
	depth.resize(w * h)
	var queue: Array[Vector2i] = []
	for y in h:
		for x in w:
			if open[y * w + x] == 0 or land[y * w + x] == 0: continue
			var rim := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var near := Vector2i(x + dx, y + dy)
					if _inside(near) and land[near.y * w + near.x] != 0 and open[near.y * w + near.x] == 0: rim = true
			if rim:
				depth[y * w + x] = 1
				queue.append(Vector2i(x, y))
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var near := at + Vector2i(dx, dy)
				if not _inside(near): continue
				var i := near.y * w + near.x
				if open[i] == 0 or land[i] == 0 or depth[i] != 0: continue
				depth[i] = depth[at.y * w + at.x] + 1
				queue.append(near)
	# Evil Dale stays one valley up to about eight tiles wide, and the ruins
	# at its end one clearing.
	var deepest := 5 if not _dale.is_empty() else 3
	for i in w * h:
		if not _dale.is_empty() and ELRestoredMissions.EXIT_REVEAL.has_point(Vector2i(i % w, i / w)): continue
		if depth[i] < deepest or kept[i] != 0 or _map.roads[i] != 0: continue
		if _valued() and depth[i] < SNOW_FIELD_DEPTH and _cell_ground(Vector2i(i % w, i / w)) == "Blue": continue
		open[i] = 0

## Work back from all portals once for the whole set of shops. Use the
## slowest starting hero's movement allowance, including rough terrain.
func _portal_routes(objects: Dictionary, ground: PackedByteArray, keep_routes := true) -> DailyCoverage:
	var portals := {}
	var day := 100000
	for item: Dictionary in objects.values():
		match item.group:
			"factories": portals[item.uid] = item
			"heroes": day = mini(day, int(_profile.table("HeroTemplates")[item.name].Sight))
	if portals.is_empty() or day == 100000: return null
	var grid := _layout_grid()
	if not grid.build(_map, objects): return null
	var routes := DailyCoverage.new()
	routes.build(_map, grid, portals, ground, day + day / 2, false, keep_routes)
	return routes

## A later building, terrain change or narrowed doorway can invalidate
## an early estimate. Check the finished board after clearing the actors.
func _check_shop_walks() -> bool:
	var objects := _navigation_objects(false)
	var routes := _portal_routes(objects, _scenery_land(0), false)
	if routes == null: return false
	for shop: Dictionary in objects.values():
		if shop.group != "laboratories" or str(shop.name).begins_with("Unique"): continue
		var body := Rect2i(Vector2i(shop.x, shop.y), routes.grid.footprints[shop.uid].size)
		if routes.approach(body) < 0: return false
	return true

## Favor an existing gate. On compact coasts a shop can face the
## woodland ring on every side. Reserve a walk through the ring before
## its exits are guarded, keeping the backs of rare shops closed.
func _trade_paths(open: PackedByteArray, land: PackedByteArray, available: PackedByteArray) -> void:
	var objects := _navigation_objects(false)
	var ground := land.duplicate()
	for i in land.size():
		if open[i] == 0 and available[i] == 0: ground[i] = 0
	var routes := _portal_routes(objects, ground)
	if routes == null: return
	var crossing: DailyCoverage
	var direct: DailyCoverage
	if _home_ways.is_empty(): _home_ways.resize(land.size())
	for shop: Dictionary in objects.values():
		if shop.group != "laboratories" or str(shop.name).begins_with("Unique"): continue
		var body := Rect2i(Vector2i(shop.x, shop.y), routes.grid.footprints[shop.uid].size)
		var walk := routes
		var cell := walk.approach(body)
		if cell < 0 and not _ring_mask.is_empty():
			if crossing == null:
				for i in land.size():
					if land[i] == 0 or ground[i] != 0 or _ring_mask[i] == 0: continue
					var at := Vector2i(i % _map.width, i / _map.width)
					if not _shop_rims.any(func(rim: Rect2i) -> bool: return rim.has_point(at)): ground[i] = 1
				crossing = _portal_routes(objects, ground)
			if crossing != null:
				walk = crossing
				cell = walk.approach(body)
		# The nearest portal by movement cost may be across a different
		# wall from the nearest one by sight. Keep the actual contact cell
		# before the guards narrow the shop to a single entrance.
		if cell < 0:
			if direct == null: direct = _portal_routes(objects, land)
			if direct == null: continue
			walk = direct
			cell = walk.approach(body)
		while cell >= 0:
			var next := walk.next_step[cell]
			var path := [cell]
			if next >= 0 and cell % _map.width != next % _map.width and cell / _map.width != next / _map.width:
				var a := cell / _map.width * _map.width + next % _map.width
				var b := next / _map.width * _map.width + cell % _map.width
				if walk.costs[a] > 0: path.append(a)
				if walk.costs[b] > 0 and (config.naval or path.size() == 1): path.append(b)
			for i: int in path:
				open[i] = 1
				available[i] = 0
				_home_ways[i] = 2
			cell = next

## Open adjoining ground from the existing lanes, never isolated holes
## inside a cliff. Nearby cells have similar costs, so the cheapest strips
## form glades and broad shoulders while whole stands remain in between.
## This runs before placing the large models. Subsequent access repairs,
## zone walls and guards still have the final say over every crossing.
func _widen_clearings(open: PackedByteArray, land: PackedByteArray, art: ELAdventureArt) -> void:
	var w := _map.width
	var available := PackedByteArray()
	available.resize(land.size())
	var planned := 0
	for item: Dictionary in _map.objects:
		if item.group != "terrain_objects": continue
		var shape := ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation))
		planned += shape.cells.size()
	for i in land.size():
		if land[i] == 0 or _occupied[i] != 0 or open[i] != 0: continue
		if _ring_mask.is_empty() or _ring_mask[i] == 0: available[i] = 1
	# Keep the approach selected for a valuable shop the only entrance.
	for rim: Rect2i in _shop_rims:
		for y in range(maxi(0, rim.position.y), mini(_map.height, rim.end.y)):
			for x in range(maxi(0, rim.position.x), mini(w, rim.end.x)):
				available[y * w + x] = 0
	_trade_paths(open, land, available)
	var frontier: Array[int] = []
	for i in land.size():
		if land[i] == 0 or _occupied[i] != 0: continue
		if open[i] == 0: planned += 1
		else: frontier.append(i)
	var target := roundi(minf(land.count(1) * SCENERY_LAND_SHARE[config.scenery], planned * SCENERY_MASS_SHARE[config.scenery]))
	# With no stock mix the noise field already leaves gaps, and whole
	# props cannot fill a thin strip along the edge of a clearing.
	if _lane_mask.is_empty(): target = roundi(planned * [0.68, 0.84, 1.0][config.scenery])
	var remaining := planned - target
	# Each step charges only for the destination. Visiting in cost order
	# means the first neighbor to reach a cell always gives its lowest cost.
	var buckets: Array = [frontier]
	var cost := 0
	while cost < buckets.size() and remaining > 0:
		for i: int in buckets[cost]:
			if cost > 0:
				open[i] = 1
				remaining -= 1
				if remaining == 0: break
			var point := Vector2i(i % w, i / w)
			for step: Vector2i in CARDINAL:
				var next := point + step
				if not _inside(next): continue
				var index := _index(next)
				if available[index] == 0: continue
				available[index] = 0
				var effort := 3 + int(18.0 * _noise(next.x, next.y, 7.0, 15737))
				var level := cost + effort
				while buckets.size() <= level: buckets.append([])
				buckets[level].append(index)
		cost += 1
	report.scenery_plan = {"before": planned, "target": target, "retained": target + remaining, "land": land.count(1)}

## Every pocket of open ground (a site apron, a creature, a yard behind
## closed borders) gets a winding path two tiles wide to the nearest open
## ground already joined to a castle or harbor on its island, before the
## masses are filled. Pockets join nearest first, so later paths branch
## off earlier ones instead of running side by side. An island with
## neither joins its pockets to its largest open patch.
func _join_open_ground(open: PackedByteArray, land: PackedByteArray) -> void:
	var w := _map.width
	var h := _map.height
	var steps := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var joined := PackedByteArray()
	joined.resize(w * h)
	var roots: Array[Vector2i] = []
	for start: Dictionary in _starts: roots.append(Vector2i(start.x, start.y))
	for port: Dictionary in _ports: roots.append(Vector2i(port.land[0], port.land[1]))
	for root: Vector2i in roots:
		if _inside(root) and open[_index(root)] != 0 and land[_index(root)] != 0: _flood_open(open, land, joined, root)
	var cost := PackedInt32Array()
	cost.resize(w * h)
	var previous := PackedInt32Array()
	previous.resize(w * h)
	var distance := PackedInt32Array()
	distance.resize(w * h)
	for round in 64:
		# Plain land distance from the joined ground orders the pockets.
		distance.fill(-1)
		var queue: Array[Vector2i] = []
		for i in w * h:
			if joined[i] != 0:
				distance[i] = 0
				queue.append(Vector2i(i % w, i / w))
		var head := 0
		while head < queue.size():
			var at := queue[head]
			head += 1
			for step: Vector2i in steps:
				var next: Vector2i = at + step
				if not _inside(next): continue
				var i := next.y * w + next.x
				if land[i] == 0 or distance[i] >= 0: continue
				distance[i] = distance[at.y * w + at.x] + 1
				queue.append(next)
		var pockets: Array = []
		var stranded: Array = []
		var seen := joined.duplicate()
		for y in h:
			for x in w:
				var i := y * w + x
				if open[i] == 0 or land[i] == 0 or seen[i] != 0: continue
				var cells := _flood_open(open, land, seen, Vector2i(x, y))
				var nearest := -1
				for at: Vector2i in cells:
					var d := distance[_index(at)]
					if d > 0 and (nearest < 0 or d < nearest): nearest = d
				if nearest > 0: pockets.append({"cells": cells, "distance": nearest})
				else: stranded.append(cells)
		if pockets.is_empty():
			if stranded.is_empty(): break
			# A new island: its largest open patch becomes its root.
			stranded.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size() if a.size() != b.size() else _index(a[0]) < _index(b[0]))
			for at: Vector2i in stranded[0]: joined[_index(at)] = 1
			continue
		pockets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.distance) < int(b.distance) if a.distance != b.distance else _index(a.cells[0]) < _index(b.cells[0]))
		for pocket: Dictionary in pockets:
			var cells: Array = pocket.cells
			if joined[_index(cells[0])] != 0: continue
			# Noisy walking cost from the pocket until it meets joined ground.
			var touched: Array[int] = []
			var buckets: Array = [[]]
			for at: Vector2i in cells:
				var i := _index(at)
				cost[i] = 1
				previous[i] = -1
				touched.append(i)
				buckets[0].append(i)
			var found := -1
			var level := 0
			while level < buckets.size() and found < 0:
				var bucket: Array = buckets[level]
				var k := 0
				while k < bucket.size() and found < 0:
					var offset: int = bucket[k]
					k += 1
					if cost[offset] != level + 1: continue
					var at := Vector2i(offset % w, offset / w)
					for step: Vector2i in steps:
						var next: Vector2i = at + step
						if not _inside(next): continue
						var i := next.y * w + next.x
						if land[i] == 0: continue
						# Through a fixed object only when nothing else leads out;
						# the reconnection pass then opens the shortest way.
						var total := level + 1 + int(3.0 * _noise(next.x, next.y, 3.0, 6397)) + (40 if _occupied[i] != 0 and open[i] == 0 else 0) \
								+ (60 if not _ring_mask.is_empty() and _ring_mask[i] != 0 else 0)
						if cost[i] != 0 and cost[i] <= total + 1: continue
						if cost[i] == 0: touched.append(i)
						cost[i] = total + 1
						previous[i] = offset
						if joined[i] != 0:
							found = i
							break
						while buckets.size() <= total: buckets.append([])
						buckets[total].append(i)
				level += 1
			if found >= 0:
				# Two tiles wide: a one-tile path between tall models reads
				# as a dead end (stock one-tile runs are rare).
				var walk := previous[found]
				var after := found
				while walk >= 0:
					open[walk] = 1
					joined[walk] = 1
					var along := Vector2i(after % w, after / w) - Vector2i(walk % w, walk / w)
					var side := Vector2i(walk % w, walk / w) + Vector2i(along.y, along.x)
					if _inside(side) and land[_index(side)] != 0 and _occupied[_index(side)] == 0 and (_ring_mask.is_empty() or _ring_mask[_index(side)] == 0):
						open[_index(side)] = 1
						joined[_index(side)] = 1
					after = walk
					walk = previous[walk]
			for at: Vector2i in cells: joined[_index(at)] = 1
			for i: int in touched: cost[i] = 0

## Widen straight, single-cell paths at intervals. Three open cells
## with both flanks closed make a candidate. Only clear a shoulder
## that touches walkable ground and lies outside the castle ring.
func _shape_lanes(open: PackedByteArray, land: PackedByteArray, kept: PackedByteArray) -> void:
	var w := _map.width
	var mask := open.duplicate()
	for i in land.size():
		if land[i] == 0 or _occupied[i] != 0: mask[i] = 0
	var directions := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(1, -1)]
	for y in range(2, _map.height - 2):
		for x in range(2, w - 2):
			var i := y * w + x
			if mask[i] == 0: continue
			for dir: Vector2i in directions:
				var step := dir.y * w + dir.x
				if mask[i - step] == 0 or mask[i + step] == 0: continue
				var side := dir.x * w - dir.y
				if mask[i - side] != 0 or mask[i + side] != 0: continue
				if mask[i - step - side] != 0 or mask[i - step + side] != 0: continue
				if mask[i + step - side] != 0 or mask[i + step + side] != 0: continue
				if _hash(x, y, 14311) < 0.5: side = -side
				for next: int in [i + side, i - side]:
					if land[next] == 0 or _occupied[next] != 0: continue
					if not _ring_mask.is_empty() and _ring_mask[next] != 0: continue
					if mask[next - 1] + mask[next + 1] + mask[next - w] + mask[next + w] == 0: continue
					# Update the mask too, so neighboring triples see the gap.
					open[next] = 1
					mask[next] = 1
					break
	# Break the longer, flat edges of wider lanes as well. A short
	# stand can grow into a broad clearing. Elsewhere the path can
	# take a small bite out of the woods with solid cover behind it.
	for y in range(1, _map.height - 1):
		for x in range(1, w - 1):
			var i := y * w + x
			if mask[i] == 0: continue
			for dir: Vector2i in directions:
				var diagonal := dir.x != 0 and dir.y != 0
				var dx := 3 if diagonal else 2 * absi(dir.x)
				var dy := 3 if diagonal else 2 * absi(dir.y)
				if x < dx or y < dy or x >= w - dx or y >= _map.height - dy: continue
				var step := dir.y * w + dir.x
				if mask[i - step] == 0 or mask[i + step] == 0: continue
				if mask[i - 2 * step] == 0 or mask[i + 2 * step] == 0: continue
				var side := dir.x * w - dir.y
				if mask[i + side] == mask[i - side]: continue
				if mask[i + side] != 0: side = -side
				var at := i + side
				if land[at] == 0 or mask[at - step] or mask[at + step] or mask[at - 2 * step] or mask[at + 2 * step]: continue
				var cell := Vector2i(at % w, at / w)
				if not diagonal and kept[i] == 0 and _can_extend_wood(mask, i, step, side, Vector2i(x, y), cell):
					open[i] = 0
					mask[i] = 0
					break
				if _occupied[at] != 0: continue
				if diagonal and not _ring_mask.is_empty() and _ring_mask[at] != 0: continue
				if _shop_rims.any(func(area: Rect2i) -> bool: return area.has_point(cell)): continue
				if _inside(cell * 2 - Vector2i(x, y)):
					if mask[at + side] or mask[at + side - step] or mask[at + side + step]: continue
				open[at] = 1
				mask[at] = 1

## Leave two uninterrupted rows beside a new stand. Keep all reserved
## approaches and the ground around a castle open.
func _can_extend_wood(mask: PackedByteArray, i: int, step: int, side: int, point: Vector2i, edge: Vector2i) -> bool:
	if _map.roads[i] != 0 or _reserved_route(i): return false
	if not _ring_home.is_empty() and _ring_home[i] != 0: return false
	if not _approach_clearings.is_empty() and _approach_clearings[i] != 0: return false
	if not _inside(point + 2 * (point - edge)): return false
	for row: int in [i - side, i - 2 * side]:
		if not mask[row] or not mask[row - step] or not mask[row + step]: return false
	return _hash(point.x, point.y, 14317) < 0.72

## The open land cells 4-connected to `from`, marked in `mask`.
func _flood_open(open: PackedByteArray, land: PackedByteArray, mask: PackedByteArray, from: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [from]
	mask[_index(from)] = 1
	var k := 0
	while k < cells.size():
		var at := cells[k]
		k += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = at + step
			if not _inside(next): continue
			var i := _index(next)
			if mask[i] != 0 or open[i] == 0 or land[i] == 0: continue
			mask[i] = 1
			cells.append(next)
	return cells

## Mass ground no larger prop fitted, and free ground the masses closed off
## from every lane, gets single-tile props: the masses stay solid, and the
## reconnection pass does not break a cliff to reach a sealed pocket.
func _fill_mass_gaps(land: PackedByteArray, open: PackedByteArray, fill: PackedByteArray) -> void:
	var w := _map.width
	var h := _map.height
	var fillers := _single_fillers()
	var reached := PackedByteArray()
	reached.resize(w * h)
	var queue: Array[Vector2i] = []
	for y in h:
		for x in w:
			var i := y * w + x
			if open[i] != 0 and land[i] != 0 and _occupied[i] == 0:
				reached[i] = 1
				queue.append(Vector2i(x, y))
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = at + step
			if not _inside(next): continue
			var i := next.y * w + next.x
			if reached[i] != 0 or land[i] == 0 or _occupied[i] != 0: continue
			reached[i] = 1
			queue.append(next)
	for y in h:
		for x in w:
			var i := y * w + x
			if land[i] == 0 or _occupied[i] != 0 or (reached[i] != 0 and fill[i] == 0): continue
			if reached[i] != 0 and (_reserved[i] != 0 or _map.roads[i] != 0): continue
			if reached[i] != 0 and not _approach_clearings.is_empty() and _approach_clearings[i] != 0: continue
			var color := _cell_ground(Vector2i(x, y))
			var choices: Array = fillers.get(color, [])
			if choices.is_empty(): choices = fillers.get(_colors[_owner(Vector2i(x, y))], [])
			if choices.is_empty(): continue
			var entry: Dictionary = choices[_next(choices.size())]
			_place("terrain_objects", entry.name, Vector2i(x, y), entry.row, 0, "", [], {}, _next(4) * 4)

## Available single-tile props by ground.
func _single_fillers() -> Dictionary:
	var rows := _profile.table("TerrObj")
	var lookup := {}
	for key: String in rows: lookup[key.to_lower()] = key
	var fillers := {}
	var choices := FIELD_FILLERS if _valued() else STOCK_FILLERS
	for color: String in choices:
		var found: Array[Dictionary] = []
		for name: String in choices[color]:
			var key: String = lookup.get(name.to_lower(), "")
			if key.is_empty() or not _model(rows[key]): continue
			var shape := ELAdventureGrid.footprint(rows[key], 0)
			if shape.size == Vector2i.ONE and not shape.cells.is_empty(): found.append({"name": key, "row": rows[key]})
		fillers[color] = found
	return fillers

## The default camera looks across the map from the positive X side.
## Keep tall props out of that view without opening a path through them.
func _low_foreground_cells(sightlines: Array[Rect2i], figures: Array[Rect2i]) -> Dictionary:
	var art := ELAdventureArt.new(_map)
	var ids := {}
	for start: Dictionary in _starts:
		for id: int in _free_pickups(start):
			ids[id] = true
	var front := {}
	for item: Dictionary in _map.objects:
		if item.group == "terrain_objects": continue
		var point := Vector2i(item.x, item.y)
		if config.version >= SCENERY_BUDGET_VERSION and item.group in ["heroes", "np_heroes"]:
			# Overhanging branches can hide the rider or a small guard
			# even when there is a gap in the middle of the grove.
			var reach := 3 if item.group == "heroes" else 2
			sightlines.append(Rect2i(point + Vector2i.UP, Vector2i(reach + 1, 3)))
			# A cliff can project beyond the two rows of low growth.
			# Keep its high central face out of the guard's line of sight.
			figures.append(Rect2i(point, Vector2i(5, 1)))
			for dx in range(1, reach + 1):
				for dy in range(-1, 2):
					var cell := point + Vector2i(dx, dy)
					if _inside(cell): front[_index(cell)] = true
			continue
		if config.version >= SCENERY_BUDGET_VERSION and item.group in ["mines", "mana_nodes", "factories", "laboratories", "forts", "additional_buildings"]:
			var shape := ELAdventureGrid.footprint(art.resolve(item).get("row", {}), int(item.rotation))
			var body := Rect2i(point, shape.size)
			figures.append(Rect2i(point, shape.size + Vector2i(3, 0)))
			for y in range(body.position.y - 1, body.end.y + 1):
				for dx in 2:
					var cell := Vector2i(body.end.x + dx, y)
					if _inside(cell): front[_index(cell)] = true
		# Use lower growth in front of small figures and loose rewards.
		# Large buildings rise above most cover on their own.
		var small_reward: bool = item.group == "artefacts" or ids.has(int(item.permanent_id) - 1)
		if config.version >= SCENERY_BUDGET_VERSION and item.group == "resource_cuts": small_reward = true
		if not small_reward:
			var reach := 0
			match item.group:
				"np_heroes": reach = 1
				"resource_cuts", "global_spells", "additional_buildings": reach = 2
			if reach > 0 or item.group in ["mines", "mana_nodes"]:
				figures.append(Rect2i(point, Vector2i(4, 1)))
			for dx in range(1, reach + 1):
				var at := point + Vector2i(dx, 0)
				if _inside(at): front[_index(at)] = true
			continue
		# Artifacts and supplies also need a clear view over
		# the higher ridges, including gaps in each cliff's footprint.
		sightlines.append(Rect2i(point, Vector2i(4, 1)))
		# Any neighboring face can hide a small pile up close.
		for offset: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT,
				Vector2i(1, -1), Vector2i(1, 1), Vector2i(2, 0), Vector2i(3, 0)]:
			var cell := point + offset
			if _inside(cell): front[_index(cell)] = true
	# Keep the approach enclosed, with low growth on the camera side.
	for rim: Rect2i in _shop_rims:
		for y in range(rim.position.y + 1, rim.end.y - 1):
			for dx in 2:
				var cell := Vector2i(rim.end.x - 1 + dx, y)
				if _inside(cell): front[_index(cell)] = true
	return front

## Split a foreground stand into low pieces on its exact blocked cells.
## The usual scenery pass can regroup the part outside the sight line.
func _lower_foreground(at_cell: Dictionary, owned: Dictionary, gone: Dictionary, front: Dictionary, split: Dictionary) -> void:
	for i: int in front:
		if at_cell.has(i): split[at_cell[i][0]] = true
	if split.is_empty(): return
	var low := _single_fillers()
	for color: String in low:
		low[color] = low[color].filter(func(p: Dictionary) -> bool:
			var key := str(p.name).to_lower()
			return "bush" in key or "stone" in key or "crater" in key)
	for i: int in at_cell.keys():
		var id: int = at_cell[i][0]
		if not split.has(id): continue
		var options: Array = low[at_cell[i][1]]
		if options.is_empty(): continue
		var point := Vector2i(i % _map.width, i / _map.width)
		var pick := int(_hash(point.x, point.y, 9451) * options.size()) % options.size()
		var choice: Dictionary = options[pick]
		var replacement := _place("terrain_objects", choice.name, point, choice.row)
		gone[id] = true
		if front.has(i):
			at_cell.erase(i)
		else:
			at_cell[i][0] = int(replacement.permanent_id)
			owned[int(replacement.permanent_id)] = 1

## Replace groups of small props with a larger stock prop of the same
## ground. Only an exact match of blocked cells preserves every path.
func _merge_small_props() -> void:
	var rows := _profile.table("TerrObj")
	var lookup := {}
	for key: String in rows: lookup[key.to_lower()] = key
	# Each ground's larger stock props, every quarter turn, largest first:
	# the smaller stands and the stock scenery mix of that ground.
	var pools := {}
	for color: String in MERGED_PROPS:
		var names: Array = (MERGED_PROPS[color] as Array).duplicate()
		for name: String in STOCK_SCENERY.get(color, {}):
			if not name in names and not name in FLAT_PROPS: names.append(name)
		for key: String in rows:
			if not key in names and not key in FLAT_PROPS and _art_ground(key) == color and SCENERY_FAMILIES[color].any(func(family: Array) -> bool: return family.any(func(word: String) -> bool: return key.to_lower().begins_with(word))): names.append(key)
		# Props of one blocked shape share an entry: {cells, props}.
		var shapes := {}
		for name: String in names:
			var key: String = lookup.get(name.to_lower(), "")
			if key.is_empty() or not _model(rows[key]) or _art_ground(key) not in ["", color]: continue
			for turn in 4:
				var shape := ELAdventureGrid.footprint(rows[key], turn * 4)
				if shape.cells.size() < 2: break
				var cells: Array = shape.cells.duplicate()
				cells.sort()
				var origin: Vector2i = cells[0]
				var relative: Array[Vector2i] = []
				for cell: Vector2i in cells: relative.append(cell - origin)
				var shape_key := str(relative)
				if not shapes.has(shape_key): shapes[shape_key] = {"cells": relative, "props": []}
				shapes[shape_key].props.append({"name": key, "row": rows[key], "turn": turn * 4, "origin": origin, "size": shape.size, "plant": _plant_prop(key)})
		var found: Array = shapes.values()
		# Fit the tree stands and low hills on volcanic ground
		# after the main cliffs but before the smaller rocky outcrops.
		if color == "Red":
			for shape: Dictionary in found:
				shape.rank = 26 if shape.cells.size() in [12, 14] else shape.cells.size()
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if color == "Red" and a.rank != b.rank: return a.rank > b.rank
			return a.cells.size() > b.cells.size() if a.cells.size() != b.cells.size() else str(a.cells) < str(b.cells))
		if not found.is_empty(): pools[color] = found
	# Keep the owner of every blocked cell so a piece can only disappear
	# when the new prop covers its entire footprint.
	var at_cell := {}
	var owned := {}
	var split := {}
	var sightlines: Array[Rect2i] = []
	var figures: Array[Rect2i] = []
	var front := _low_foreground_cells(sightlines, figures)
	for item: Dictionary in _map.objects:
		if item.group != "terrain_objects" or not rows.has(str(item.name)): continue
		var shape := ELAdventureGrid.footprint(rows[str(item.name)], int(item.get("rotation", 0)))
		if shape.cells.is_empty(): continue
		var color := ""
		for pair: Array in ART_GROUND:
			if str(item.name).to_lower().begins_with(pair[0]): color = pair[1]
		if not pools.has(color): continue
		owned[int(item.permanent_id)] = shape.cells.size()
		# The first scenery pass can already have placed a large cliff.
		# Split it into low props and let the next pass regroup its flanks.
		if shape.cells.size() >= 11:
			var bounds := Rect2i(Vector2i(item.x, item.y), shape.size)
			if _blocks_view(bounds, sightlines) or _covers_figure(str(item.name), bounds, figures):
				split[int(item.permanent_id)] = true
		for cell: Vector2i in shape.cells:
			var at := Vector2i(item.x, item.y) + cell
			if _inside(at): at_cell[_index(at)] = [int(item.permanent_id), color, _plant_prop(str(item.name))]
	# Long ridges can share an edge. Count the new pieces separately
	# from the owners so overlapping rocks never delete a partial prop.
	var layers := PackedByteArray()
	layers.resize(_map.width * _map.height)
	var gone := {}
	_lower_foreground(at_cell, owned, gone, front, split)
	var cells_in_order: Array = at_cell.keys()
	cells_in_order.sort()
	for color: String in pools:
		var pool: Array = pools[color]
		var start := 0
		while start < pool.size():
			var count: int = pool[start].cells.size()
			var finish := start
			while finish < pool.size() and pool[finish].cells.size() == count: finish += 1
			var band := pool.slice(start, finish)
			var cliff := count >= 17
			var grove := color == "Red" and count in [12, 14]
			# Ridges can meet along a broad face. The smaller
			# volcanic stands need room between their crowns.
			var overlap := count * 68 / 100 if cliff else (count * 36 / 100 if grove else 0)
			var replace_limit := mini(24, count - 1) if cliff else (4 if grove else 3)
			# The first blocked cell in reading order anchors the shape.
			for first_index: int in cells_in_order:
				if at_cell[first_index][1] != color or layers[first_index] > int(cliff or grove): continue
				var anchor := Vector2i(first_index % _map.width, first_index / _map.width)
				# Keep small trees visible in castle clearings. Low hills
				# and volcanic stands can still group together.
				if not _ring_inside.is_empty() and _ring_inside[first_index] != 0:
					if color == "Red" and not grove: continue
					if color == "Green" and count > 4: continue
				var kind: bool = at_cell[first_index][2]
				if color == "Red": kind = _noise(anchor.x, anchor.y, 6.0, 9397) < 0.62
				var offset := band.size()
				var first := int(_hash(anchor.x, anchor.y, 9431 + count) * offset) % offset
				if grove and count == 14:
					# Favor shapes shared by several tree models. Otherwise a
					# single stand with more distinct rotations dominates.
					for turn in offset:
						if band[first].props.size() >= 4: break
						first = (first + 1) % offset
				for step in offset:
					var shape: Dictionary = band[(first + step) % offset]
					# The new footprint cannot block any additional cells.
					var fits := true
					var shared := 0
					var owners := {}
					for cell: Vector2i in shape.cells:
						var at: Vector2i = anchor + cell
						if not _inside(at):
							fits = false
							break
						var index := _index(at)
						if not at_cell.has(index) or at_cell[index][1] != color:
							fits = false
							break
						if layers[index] != 0:
							shared += 1
							if shared > overlap or layers[index] > 1:
								fits = false
								break
							continue
						var owner: int = at_cell[index][0]
						owners[owner] = int(owners.get(owner, 0)) + 1
					if not fits: continue
					# Every join must replace an entire group or two small
					# pieces, even where it meets an existing ridge.
					var replaced: Array[int] = []
					var clump := false
					for owner: int in owners:
						# Large cliffs can subsume an entire smaller outcrop.
						if owners[owner] != owned[owner] or int(owned[owner]) > replace_limit: continue
						replaced.append(owner)
						if int(owned[owner]) > 1: clump = true
					# Small stands of pines need a full match so their
					# individual silhouettes stay visible on snow.
					if ((color == "Blue" and count < 20) or count <= 3) and (replaced.size() != owners.size() or replaced.size() < 2): continue
					if replaced.size() < 2 and not clump: continue
					var props: Array = shape.props.filter(func(prop: Dictionary) -> bool: return prop.plant == kind)
					if props.is_empty(): props = shape.props
					var prop: Dictionary = props[int(_hash(anchor.x, anchor.y, 9437) * props.size()) % props.size()]
					var position: Vector2i = anchor - prop.origin
					# High cliffs overhang their irregular footprint. Keep
					# their whole bounding box clear of the sight line.
					if count >= 11:
						var bounds := Rect2i(position, prop.size)
						if _blocks_view(bounds, sightlines) or _covers_figure(prop.name, bounds, figures): continue
					if not _inside(position) or not _inside(position + Vector2i(prop.size) - Vector2i.ONE): continue
					for cell: Vector2i in shape.cells: layers[_index(anchor + cell)] += 1
					for owner: int in replaced: gone[owner] = true
					_place("terrain_objects", prop.name, position, prop.row, 0, "", [], {}, prop.turn)
					report.merged_props = int(report.get("merged_props", 0)) + 1
					break
			start = finish
	if not gone.is_empty(): _map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not gone.has(int(item.permanent_id)))

## The high faces of volcanic and desert cliffs hide small figures.
## Their outermost rows taper off, leaving the figure visible.
func _covers_figure(name: String, bounds: Rect2i, figures: Array[Rect2i]) -> bool:
	if not (name.begins_with("rock_") or name.begins_with("Red_rock_")): return false
	bounds.position.y += 1
	bounds.size.y -= 2
	return _blocks_view(bounds, figures)

func _blocks_view(bounds: Rect2i, sightlines: Array[Rect2i]) -> bool:
	for line: Rect2i in sightlines:
		if bounds.intersects(line): return true
	return false

## Whether a prop is a tree or bush rather than a stone or cliff.
static func _plant_prop(name: String) -> bool:
	var lower := name.to_lower()
	return ["tree", "forest", "bush", "pine", "blueel"].any(func(word: String) -> bool: return lower.contains(word))

## The stock scenery mix for each ground, split by span into tiers: 8 and
## more, 6-7, 5, 3-4 and small props. Grounds whose props are missing
## from the content fall back to the family pools.
func _stock_scenery_mix() -> Dictionary:
	var rows := _profile.table("TerrObj")
	var lookup := {}
	for key: String in rows: lookup[key.to_lower()] = key
	var mixes := {}
	for color: String in STOCK_SCENERY:
		var bands: Array = [[], [], [], [], []]
		var found := 0
		for name: String in STOCK_SCENERY[color]:
			var key: String = lookup.get(name.to_lower(), "")
			if key.is_empty() or not _model(rows[key]) or name in FLAT_PROPS: continue
			if config.version >= CLIMATE_PROPS_VERSION and _art_ground(key) not in ["", color]: continue
			var shape := ELAdventureGrid.footprint(rows[key], 0)
			if shape.cells.is_empty(): continue
			var span := maxi(shape.size.x, shape.size.y)
			var lower := key.to_lower()
			var plant := ["tree", "forest", "bush", "pine"].any(func(word: String) -> bool: return lower.contains(word))
			bands[0 if span >= 8 else (1 if span >= 6 else (2 if span >= 5 else (3 if span >= 3 else 4)))].append({"name": key, "row": rows[key], "weight": int(STOCK_SCENERY[color][name]), "plant": plant})
			found += 1
		# Try two-by-two pines, scrub and green stones before only
		# single-cell gaps remain. Keep them available as fillers too.
		if _valued() and color in ["Blue", "Black", "Green"]:
			for entry: Dictionary in bands[4]:
				if not entry.plant and color != "Green": continue
				if ELAdventureGrid.footprint(entry.row, 0).cells.size() != 4: continue
				if color != "Black": entry.weight *= 2
				bands[3].append(entry.duplicate())
		if found * 2 >= STOCK_SCENERY[color].size(): mixes[color] = bands
	return mixes

func _place_stock_prop(point: Vector2i, choices: Array, rocky: bool, fill: PackedByteArray, attempts: int, climate := "") -> bool:
	var total := 0
	for entry: Dictionary in choices: total += _stock_weight(entry, rocky)
	if total <= 0: return false
	for attempt in attempts:
		var roll := _next(total)
		var entry: Dictionary = choices[0]
		for candidate: Dictionary in choices:
			roll -= _stock_weight(candidate, rocky)
			if roll < 0:
				entry = candidate
				break
		var rotation := _next(4) * 4
		var shape: Dictionary = entry.shapes[rotation >> 2] if entry.has("shapes") else ELAdventureGrid.footprint(entry.row, rotation)
		var origin: Vector2i = point - shape.size / 2
		if not _stock_prop_fits(origin, shape, fill, climate): continue
		_place("terrain_objects", entry.name, origin, entry.row, 0, "", [], {}, rotation)
		return true
	return false

func _rank_props(choices: Array, rocky: bool) -> Array:
	var ranked: Array = []
	for entry: Dictionary in choices:
		var cells: int = ELAdventureGrid.footprint(entry.row, 0).cells.size()
		# The mass's own character first (trees in woods, stone on rock).
		if cells > 1: ranked.append([int(bool(entry.plant) != rocky) * 1000 + cells, _stock_weight(entry, rocky), entry])
	ranked.sort_custom(func(a: Array, b: Array) -> bool:
		return int(a[0]) > int(b[0]) if a[0] != b[0] else (int(a[1]) > int(b[1]) if a[1] != b[1] else str(a[2].name) < str(b[2].name)))
	return ranked

func _place_largest_prop(point: Vector2i, ranked: Array, fill: PackedByteArray, climate: String) -> bool:
	const NUDGES := [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]
	var tried := {}
	for item: Array in ranked:
		var entry: Dictionary = item[2]
		# Always draw the starting turn, even for an identical shape.
		# Only failed placements can repeat at this point.
		var first := _next(4)
		for turn in 4:
			var rotation := ((first + turn) % 4) * 4
			var shape: Dictionary = entry.shapes[rotation >> 2] if entry.has("shapes") else ELAdventureGrid.footprint(entry.row, rotation)
			if shape.has("probe"):
				if tried.has(shape.probe): continue
				tried[shape.probe] = true
			var base: Vector2i = point - shape.size / 2
			for nudge: Vector2i in NUDGES:
				var origin: Vector2i = base + nudge
				if not _stock_prop_fits(origin, shape, fill, climate): continue
				_place("terrain_objects", entry.name, origin, entry.row, 0, "", [], {}, rotation)
				return true
	return false

func _stock_weight(entry: Dictionary, rocky: bool) -> int:
	return int(entry.weight) * (1 if bool(entry.plant) == rocky else 4)

## Only the solid cells of a stock prop need free ground, so cliffs and
## trees interlock as they do in the original missions. With a climate
## (version 14) every land corner under those cells must be of that ground.
func _stock_prop_fits(origin: Vector2i, shape: Dictionary, fill: PackedByteArray, climate := "") -> bool:
	var size: Vector2i = shape.size
	if origin.x < 0 or origin.y < 0 or origin.x + size.x > _map.width or origin.y + size.y > _map.height: return false
	for cell: Vector2i in shape.cells:
		var offset := (origin.y + cell.y) * _map.width + origin.x + cell.x
		if fill[offset] == 0 or _occupied[offset] != 0 or _reserved[offset] != 0: return false
		if _scenery_paths[offset] != 0 or _map.roads[offset] != 0: return false
		if not _approach_clearings.is_empty() and _approach_clearings[offset] != 0: return false
		if not climate.is_empty():
			if _prop_climates.is_empty():
				if not _cell_of_ground(origin + cell, climate): return false
			elif _prop_climates[offset] != climate:
				if not _cell_of_ground(origin + cell, climate): return false
				_prop_climates[offset] = climate
	return true

## The ground of a terrain object's art set, or "" for other art.
static func _art_ground(name: String) -> String:
	var lower := name.to_lower()
	for pair: Array in ART_GROUND:
		if lower.begins_with(pair[0]): return pair[1]
	return ""

## The ground a cell's props take. Version 14 reads all four corners and
## takes the most common climate (ties go to the top-left corner); older
## versions read the top-left corner alone.
func _cell_ground(cell: Vector2i) -> String:
	if config.version < CLIMATE_PROPS_VERSION: return ELAdventureArt.terrain_color(_map.tile(cell.x, cell.y))
	var first := ELAdventureArt.terrain_color(_map.tile(cell.x, cell.y) & ~ELTileSet.GREY)
	var counts := {}
	for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
		var kind := _map.tile(corner.x, corner.y)
		if kind < 0: continue
		var color := ELAdventureArt.terrain_color(kind & ~ELTileSet.GREY)
		if color in COLORS: counts[color] = int(counts.get(color, 0)) + 1
	var best := first if counts.has(first) else ""
	for color: String in counts:
		if best.is_empty() or int(counts[color]) > int(counts[best]): best = color
	return best if not best.is_empty() else first

## Whether every land corner of a cell has the given climate.
func _cell_of_ground(cell: Vector2i, climate: String) -> bool:
	for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
		var kind := _map.tile(corner.x, corner.y)
		if kind < 0: continue
		var color := ELAdventureArt.terrain_color(kind & ~ELTileSet.GREY)
		if color in COLORS and color != climate: return false
	return true

func _make_regional_scenery(land: PackedByteArray, pools: Dictionary) -> void:
	for color: String in COLORS:
		var pool: Dictionary = pools[color]
		var dry := color in ["Red", "Black"]
		var timber: Array = [] if dry else pool.canopy.filter(func(entry: Dictionary) -> bool:
			return not str(entry.name).to_lower().begins_with("blueel")
		)
		if timber.is_empty() and pool.stones.is_empty() and not dry: timber = pool.plants
		pool.groves = timber.filter(func(entry: Dictionary) -> bool:
			return ELAdventureGrid.footprint(entry.row, 0).size != Vector2i.ONE
		)
		pool.edge_trees = timber.filter(func(entry: Dictionary) -> bool:
			var size: Vector2i = ELAdventureGrid.footprint(entry.row, 0).size
			return size.x <= 2 and size.y <= 2
		)
		var plants: Array = pool.plants if dry else pool.brush
		var accent_size := 2 if dry else 1
		pool.accents = plants.filter(func(entry: Dictionary) -> bool:
			var size: Vector2i = ELAdventureGrid.footprint(entry.row, 0).size
			return size.x <= accent_size and size.y <= accent_size
		)
		pool.pebbles = pool.stones.filter(func(entry: Dictionary) -> bool:
			var size: Vector2i = ELAdventureGrid.footprint(entry.row, 0).size
			return size.x <= 2 and size.y <= 2
		)
	_place_regional_woods(land, pools)
	_scatter_ground_detail(land, pools)

func _place_regional_cliffs(land: PackedByteArray, pools: Dictionary) -> void:
	# Keep the initial landmarks and the sites that follow them independent
	# of the density setting. Version 19 adjusts the space between them.
	var dense: bool = config.scenery == 2 and config.version < SCENERY_BUDGET_VERSION
	for summit: Vector2i in _summits:
		var search := Rect2i(summit - Vector2i.ONE * 12, Vector2i.ONE * 25).intersection(Rect2i(2, 2, _map.width - 4, _map.height - 4))
		var candidates: Array[Dictionary] = []
		for y in range(search.position.y, search.end.y):
			for x in range(search.position.x, search.end.x):
				var offset := y * _map.width + x
				var crest := _uplands[y * (_map.width + 1) + x]
				if crest < 0.24 or land[offset] == 0 or _reserved[offset] != 0: continue
				if not _dale.is_empty() and _dale[offset] != 0: continue
				var point := Vector2i(x, y)
				if not _clears_sites(point, 4): continue
				var score := crest + _hash(x, y, 7933) * 0.31
				candidates.append({"point": point, "score": score})
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
		var silhouettes := 0
		for candidate: Dictionary in candidates:
			var point: Vector2i = candidate.point
			if not _place_scenery(point, _scenery_pool(point, pools).cliffs, land, true): continue
			silhouettes += 1
			if silhouettes >= (3 if dense else 2): break
		var outcrops := 0
		for candidate: Dictionary in candidates:
			var point: Vector2i = candidate.point
			if not _place_scenery(point, _scenery_pool(point, pools).landscape_rocks, land, true): continue
			outcrops += 1
			if outcrops >= (5 if dense else 4): break

func _place_regional_woods(land: PackedByteArray, pools: Dictionary) -> void:
	var dense: bool = config.scenery == 2
	var stride := _map.width + 1
	var interiors: Array[Vector2i] = []
	var edges: Array[Vector2i] = []
	for y in range(2, _map.height - 2):
		for x in range(2, _map.width - 2):
			var offset := y * _map.width + x
			if land[offset] == 0 or _reserved[offset] != 0 or _corridor[offset] != 0: continue
			var field := y * stride + x
			if _uplands[field] > 0.53: continue
			var cover := _canopy[field]
			if _shore[field] >= 4 and _shore[field] <= 8: cover += 0.13
			var point := Vector2i(x, y)
			var pool := _scenery_pool(point, pools)
			var draw := _hash(x, y, 7951)
			if not pool.groves.is_empty() and cover > (0.46 if dense else 0.51) and draw < cover * (0.76 if dense else 0.57):
				interiors.append(point)
			elif not pool.edge_trees.is_empty() and cover > 0.35 and draw < (0.21 if dense else 0.15):
				edges.append(point)
	_shuffle(interiors)
	var margins := PackedByteArray()
	margins.resize(land.size())
	for point: Vector2i in interiors:
		if _place_scenery(point, _scenery_pool(point, pools).groves, land, true):
			_mark_radius(margins, point, 5)
	_shuffle(edges)
	for point: Vector2i in edges:
		var pool := _scenery_pool(point, pools)
		if margins[point.y * _map.width + point.x] == 0 and _hash(point.x, point.y, 7963) >= 0.24: continue
		_place_scenery(point, pool.edge_trees, land, true)

func _scatter_ground_detail(land: PackedByteArray, pools: Dictionary) -> void:
	var candidates: Array[Vector2i] = []
	for y in range(2, _map.height - 2):
		for x in range(2, _map.width - 2):
			var offset := y * _map.width + x
			if land[offset] != 0 and _reserved[offset] == 0 and _hash(x, y, 7973) < 0.24:
				candidates.append(Vector2i(x, y))
	_shuffle(candidates)
	var spaced := PackedByteArray()
	spaced.resize(land.size())
	for point: Vector2i in candidates:
		var offset := point.y * _map.width + point.x
		if spaced[offset] != 0 or _reserved[offset] != 0: continue
		var field := point.y * (_map.width + 1) + point.x
		var color := ELAdventureArt.terrain_color(_map.tile(point.x, point.y))
		var draw := _hash(point.x, point.y, 7993)
		var rocky := _rock[field] > 0.17
		var shore := _shore[field] <= 4
		var dry := color in ["Red", "Black"]
		var pool := _scenery_pool(point, pools)
		var stone := rocky or (shore and draw < 0.45) or (color == "Blue" and draw < 0.27)
		var incidence := 0.82 if rocky else (0.43 if dry else 0.49)
		if config.scenery == 2: incidence *= 1.28
		if draw >= incidence: continue
		var moisture := 0.69 * _canopy[field] + 0.31 * _noise(point.x, point.y, 12.0, 8009)
		if dry and not stone and moisture < 0.29 and not shore: continue
		if _place_scenery(point, pool.pebbles if stone else pool.accents, land, true):
			var spacing := 2 if rocky else (4 if dry and not stone else 3)
			_mark_radius(spaced, point, spacing)

## Marks every cell within the given steps of a point, diagonals included.
func _mark_square(mask: PackedByteArray, point: Vector2i, steps: int) -> void:
	for y in range(maxi(0, point.y - steps), mini(_map.height - 1, point.y + steps) + 1):
		for x in range(maxi(0, point.x - steps), mini(_map.width - 1, point.x + steps) + 1):
			mask[y * _map.width + x] = 1

func _mark_radius(mask: PackedByteArray, point: Vector2i, radius: int) -> void:
	for y in range(maxi(0, point.y - radius), mini(_map.height - 1, point.y + radius) + 1):
		for x in range(maxi(0, point.x - radius), mini(_map.width - 1, point.x + radius) + 1):
			if point.distance_squared_to(Vector2i(x, y)) <= radius * radius: mask[y * _map.width + x] = 1

func _make_groves(land: PackedByteArray, pools: Dictionary) -> void:
	# A single landscape-wide field drives shape and scale. Place the ridge
	# silhouettes and large woodland groves before filling in the edges.
	var ground := _map.width + 1
	var density := 1.28 if config.scenery == 2 else 1.0
	var occupied_ridges: Array[Vector2i] = []
	var hills: Array[Vector2i] = []
	var canopy: Array[Vector2i] = []
	var details: Array[Vector2i] = []
	var shoulders: Array[Vector2i] = []
	for y in range(2, _map.height - 2):
		for x in range(2, _map.width - 2):
			var cell := y * _map.width + x
			if land[cell] == 0 or _reserved[cell] != 0: continue
			var point := Vector2i(x, y)
			var cover := _canopy[y * ground + x]
			var form := _landform(point)
			var draw := _hash(x, y, 6143)
			if _corridor[cell] != 0:
				if _map.roads[cell] == 0 and draw < (0.05 + cover * 0.12) * density: shoulders.append(point)
				continue
			if form == Landform.RIDGE and draw < 0.13: hills.append(point)
			if cover > 0.32 and draw < cover * 0.62 * density: canopy.append(point)
			if _hash(x, y, 8179) < (0.25 if form == Landform.RIDGE else 0.12 + cover * 0.22) * density:
				details.append(point)
	_shuffle(hills)
	for point: Vector2i in hills:
		if occupied_ridges.any(func(other: Vector2i) -> bool: return point.distance_squared_to(other) < 11 * 11): continue
		var pool := _scenery_pool(point, pools)
		var high_ridge: bool = config.version < RELIEF_VERSION or _relief[point.y * ground + point.x] > 0.62
		if high_ridge and _place_scenery(point, pool.cliffs, land):
			occupied_ridges.append(point)
			_extend_ridge(point, pool.landscape_rocks, land)
		elif _place_scenery(point, pool.landscape_rocks, land): occupied_ridges.append(point)
	_shuffle(canopy)
	for point: Vector2i in canopy:
		var pool := _scenery_pool(point, pools)
		if not _place_scenery(point, pool.groves, land):
			if not _place_scenery(point, pool.canopy, land) and pool.canopy.is_empty(): _place_scenery(point, pool.plants, land)
	_dress_wilderness_sites(land, pools)
	_shuffle(details)
	for point: Vector2i in details:
		var pool := _scenery_pool(point, pools)
		var rocky := _landform(point) == Landform.RIDGE
		var choice: Array = pool.stones if rocky else pool.brush
		if not _place_scenery(point, choice, land): _place_scenery_detail(point, pools, land, rocky)
	for point: Vector2i in shoulders:
		var plants: Array = _scenery_pool(point, pools).undergrowth
		if plants.is_empty() or _reserved[point.y * _map.width + point.x] != 0: continue
		var grass: Dictionary = plants[_next(plants.size())]
		_place("terrain_objects", grass.name, point, grass.row, 0, "", [], {}, _next(4) * 4)

func _fill_scenery_between_groves(land: PackedByteArray, pools: Dictionary) -> void:
	# Cluster smaller trees around the big groves and dress the road
	# shoulders, including the foreground between nearby strategic sites.
	# The route and harbor masks still apply to every blocking footprint.
	for color: String in COLORS:
		var pool: Dictionary = pools[color]
		var trees: Array = pool.canopy if not pool.canopy.is_empty() else pool.plants
		pool.small_trees = trees.filter(func(entry: Dictionary) -> bool:
			var size: Vector2i = ELAdventureGrid.footprint(entry.row, 0).size
			return maxi(size.x, size.y) <= 2
		)
	var candidates: Array[Dictionary] = []
	var verges := PackedByteArray()
	verges.resize(land.size())
	for index in _map.roads.size():
		if _map.roads[index] == 0: continue
		var road := Vector2i(index % _map.width, index / _map.width)
		for y in range(maxi(2, road.y - 3), mini(_map.height - 2, road.y + 4)):
			for x in range(maxi(2, road.x - 3), mini(_map.width - 2, road.x + 4)):
				verges[y * _map.width + x] = 1
	var density := 0.24 if config.scenery == 2 else 0.16
	var remaining := roundi(land.count(1) * density)
	for y in range(2, _map.height - 2):
		for x in range(2, _map.width - 2):
			var offset := y * _map.width + x
			if land[offset] == 0 or _reserved[offset] != 0 or _scenery_paths[offset] != 0 or _map.roads[offset] != 0: continue
			var point := Vector2i(x, y)
			var cover := _canopy[y * (_map.width + 1) + x]
			var grove := _noise(x, y, 8.0, 1739)
			var draw := _hash(x, y, 3929)
			var score := 0.37 * cover + 0.40 * grove + 0.32 * draw + (0.28 if verges[offset] else 0.0)
			if score < (0.24 if config.scenery == 2 else 0.32): continue
			candidates.append({"point": point, "score": score, "stone": draw < (0.44 if _landform(point) == Landform.RIDGE else 0.15)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	for candidate: Dictionary in candidates:
		if remaining <= 0: break
		var point: Vector2i = candidate.point
		if _reserved[point.y * _map.width + point.x] != 0: continue
		var pool := _scenery_pool(point, pools)
		var primary: Array = pool.stones if candidate.stone else pool.small_trees
		var secondary: Array = pool.small_trees if candidate.stone else pool.brush
		if _place_scenery(point, primary, land, true) or _place_scenery(point, secondary, land, true): remaining -= 1

func _dress_wilderness_sites(land: PackedByteArray, pools: Dictionary) -> void:
	var sites := _map.objects.filter(func(item: Dictionary) -> bool: return item.group == "additional_buildings")
	for site: Dictionary in sites:
		var natural: bool = site.name in ELAdditionalBuildings.WEEKLY_VISITED or site.name in [ELAdditionalBuildings.LAKE, ELAdditionalBuildings.BOWL]
		var ruined: bool = ELAdditionalBuildings.DUNGEONS.has(site.name) or site.name in ELAdditionalBuildings.OWNED
		if not natural and not ruined: continue
		var center := Vector2i(site.x, site.y)
		var phase := TAU * _hash(center.x, center.y, 2017)
		var ornaments := 0
		# Extend the local vegetation or rock around the back of the site.
		# The reserved approach remains a usable clearing.
		for step in 8:
			var angle := phase + TAU * (step % 4) * 0.078
			var point := center + Vector2i((Vector2.from_angle(angle) * (3.0 + step / 4 * 2.0)).round())
			if not _inside(point): continue
			var pool := _scenery_pool(point, pools)
			var edge: Array = pool.canopy if natural and ornaments == 0 else (pool.brush if natural else pool.stones)
			if _place_scenery(point, edge, land): ornaments += 1
			if ornaments >= 2: break

func _extend_ridge(peak: Vector2i, stones: Array, land: PackedByteArray) -> void:
	if stones.is_empty(): return
	var landmark: Dictionary = _map.objects[-1]
	var row: Dictionary = _profile.table("TerrObj")[landmark.name]
	var box := Rect2i(int(landmark.x), int(landmark.y), 0, 0)
	box.size = ELAdventureGrid.footprint(row, int(landmark.rotation)).size
	var border := box.grow(3).intersection(Rect2i(2, 2, _map.width - 4, _map.height - 4))
	var candidates: Array[Dictionary] = []
	for y in range(border.position.y, border.end.y):
		for x in range(border.position.x, border.end.x):
			var at := Vector2i(x, y)
			if box.has_point(at) or land[y * _map.width + x] == 0: continue
			var rock := _rock[y * (_map.width + 1) + x]
			if rock < 0.30: continue
			candidates.append({"at": at, "grade": rock + _hash(x, y, 1741) * 0.17})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.grade) > float(b.grade))
	var last := Vector2.ZERO
	for candidate: Dictionary in candidates:
		var direction := (Vector2(candidate.at) - Vector2(peak)).normalized()
		if last.dot(direction) > 0.45 or not _place_scenery(candidate.at, stones, land): continue
		if last != Vector2.ZERO: break
		last = direction

func _make_scenery_patch(area: Rect2i, land: PackedByteArray, pools: Dictionary) -> void:
	var points: Array[Vector2i] = []
	var dry := 0
	var cover := 0.0
	for y in range(area.position.y, mini(area.end.y, _map.height - 2)):
		for x in range(area.position.x, mini(area.end.x, _map.width - 2)):
			var offset := y * _map.width + x
			if land[offset] == 0: continue
			dry += 1
			if config.version >= LANDSCAPE_VERSION: cover += [0.085, 0.23, 0.155][_landform(Vector2i(x, y))]
			if _reserved[offset] == 0 and _corridor[offset] == 0: points.append(Vector2i(x, y))
	if points.is_empty() or dry < 4: return
	_shuffle(points)
	if config.version >= LANDSCAPE_VERSION:
		_dress_landscape(points, land, pools, maxi(1, roundi(cover * (1.27 if config.scenery == 2 else 1.0))))
		return
	var focus := points[0]
	var density := lerpf(0.065, 0.135, _noise(focus.x, focus.y, 24.0, 821))
	if config.scenery == 2: density *= 1.45
	var remaining := maxi(1, roundi(dry * density))
	# A patch has one dominant form and some contrasting details. Its
	# scattered props continue into the next patch instead of forming a grid.
	var rocky := _noise(focus.x, focus.y, 28.0, 1567) > 0.59
	if points.size() >= 50 and _hash(focus.x, focus.y, 237) < 0.42:
		for point: Vector2i in points:
			if _place_scenery(point, _scenery_pool(point, pools).landmarks, land):
				remaining -= 1
				break
	var cluster := points.duplicate()
	cluster.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var first := focus.distance_squared_to(a)
		var second := focus.distance_squared_to(b)
		return a.y * _map.width + a.x < b.y * _map.width + b.x if first == second else first < second)
	var clustered := ceili(remaining * 0.7)
	for point: Vector2i in cluster:
		if clustered <= 0 or point.distance_squared_to(focus) > 25: break
		if _place_scenery_detail(point, pools, land, rocky):
			remaining -= 1
			clustered -= 1
	for point: Vector2i in points:
		if remaining <= 0: break
		if _place_scenery_detail(point, pools, land, not rocky): remaining -= 1

func _dress_landscape(points: Array[Vector2i], land: PackedByteArray, pools: Dictionary, remaining: int) -> void:
	var ridge: Array[Vector2i] = []
	for point: Vector2i in points:
		if _landform(point) == Landform.RIDGE: ridge.append(point)
	# Tall rocks mark the continuous ridges. Dense woods use the original
	# multi-tree models, while meadows keep scattered brush and stones.
	if ridge.size() >= 16:
		for point: Vector2i in ridge:
			if _place_scenery(point, _scenery_pool(point, pools).landmarks, land):
				remaining -= 1
				break
	for point: Vector2i in points:
		if remaining <= 0: break
		var form := _landform(point)
		if _hash(point.x, point.y, 6143) > [0.43, 0.94, 0.74][form]: continue
		var pool := _scenery_pool(point, pools)
		var detail: Array = [pool.brush, pool.canopy, pool.stones][form]
		if _place_scenery(point, detail, land) or _place_scenery_detail(point, pools, land, form == Landform.RIDGE): remaining -= 1

func _scenery_pool(point: Vector2i, pools: Dictionary) -> Dictionary:
	var color := ELAdventureArt.terrain_color(_map.tile(point.x, point.y))
	return pools[color] if pools.has(color) else pools[_colors[_owner(point)]]

func _place_scenery_detail(point: Vector2i, pools: Dictionary, land: PackedByteArray, rocky: bool) -> bool:
	var pool := _scenery_pool(point, pools)
	var primary: Array = pool.stones if rocky else pool.plants
	var secondary: Array = pool.plants if rocky else pool.stones
	return _place_scenery(point, primary, land) or _place_scenery(point, secondary, land)

func _place_scenery(point: Vector2i, pool: Array, land: PackedByteArray, allow_verges := false) -> bool:
	if pool.is_empty(): return false
	var first := _next(pool.size())
	var rotation := _next(4) * 4
	for attempt in mini(pool.size(), 5):
		var entry: Dictionary = pool[(first + attempt) % pool.size()]
		var size: Vector2i = ELAdventureGrid.footprint(entry.row, rotation).size
		var origin := point - size / 2
		if not _scenery_fits(origin, size, land, allow_verges): continue
		_place("terrain_objects", entry.name, origin, entry.row, 0, "", [], {}, rotation)
		return true
	return false

func _scenery_fits(origin: Vector2i, size: Vector2i, land: PackedByteArray, allow_verges := false) -> bool:
	# Stock woods run to the map's edge; earlier versions kept a clear rim.
	var rim := 0 if config.version >= STOCK_LAYOUT_VERSION else 2
	if origin.x < rim or origin.y < rim or origin.x + size.x > _map.width - rim or origin.y + size.y > _map.height - rim: return false
	if config.version >= LIVING_WILDS_VERSION:
		# Mesas and boulders read much larger than their footprint. Keep the
		# castle's silhouette clear, more so for bigger props.
		var middle := Vector2(origin) + Vector2(size) * 0.5
		var reach := 1.5 + 2.0 * maxi(size.x, size.y)
		# Version 13 woods close in around the castle like the stock yards.
		if config.version >= STOCK_LAYOUT_VERSION: reach = 1.5 + maxi(size.x, size.y) * (2.0 if maxi(size.x, size.y) >= 5 else 0.8)
		for anchor: Vector2i in _anchors:
			if middle.distance_to(Vector2(anchor)) < reach + 2.5: return false
	for y in range(origin.y, origin.y + size.y):
		for x in range(origin.x, origin.x + size.x):
			var offset := y * _map.width + x
			if land[offset] == 0 or _reserved[offset] != 0: return false
			if not _approach_clearings.is_empty() and _approach_clearings[offset] != 0: return false
			if allow_verges:
				if _scenery_paths[offset] != 0 or _map.roads[offset] != 0: return false
			elif _corridor[offset] != 0: return false
	return true

static func _node(tag: String, attrs: Dictionary = {}, text := "", children: Array = []) -> Dictionary:
	return {"tag": tag, "attrs": attrs, "text": text, "children": children}

func _place(group: String, name: String, position: Vector2i, row: Dictionary, owner := 0, color := "", extra: Array = [], attrs: Dictionary = {}, rotation := 0) -> Dictionary:
	var id := _next_id
	_next_id += 1
	var properties := attrs.duplicate()
	properties.permanent_id = str(id)
	properties.id = str(id)
	var children: Array = [_node("place", {"x": str(position.x), "y": str(position.y), "mr": str(rotation)}), _node("template", {}, name)]
	if not color.is_empty(): children.append(_node("color", {}, color))
	children.append_array(extra)
	var node := _node("hero" if group in ["heroes", "np_heroes"] else "object", properties, "", children)
	var item := {"group": group, "owner": owner, "node": node, "x": position.x, "y": position.y, "rotation": rotation,
		"permanent_id": id, "id": id, "name": name}
	_map.objects.append(item)
	var size := Vector2i.ONE if group in ["heroes", "np_heroes"] else Vector2i(ELAdventureGrid.footprint(row, rotation).size)
	if not _site_clearance.is_empty() and group not in ["heroes", "np_heroes", "terrain_objects"]:
		_mark_site_clearance(Rect2i(position, size))
	# Original groves combine adjacent terrain props. Sites and legacy maps
	# keep their one-cell placement margin.
	var margin := 0 if group == "terrain_objects" and config.version >= SCENERY_VERSION else 1
	if group == "terrain_objects" and config.version >= STOCK_LAYOUT_VERSION:
		# Version 13 props hold only their solid cells, so they can interlock.
		for cell: Vector2i in ELAdventureGrid.footprint(row, rotation).cells:
			var at := position + cell
			if not _inside(at): continue
			_reserved[at.y * _map.width + at.x] = 1
			_occupied[at.y * _map.width + at.x] = 1
			_trail_stale = true
			if _route_grid.region.has_point(at):
				_route_grid.set_point_solid(at, true)
				_port_routes.clear()
		return item
	for y in range(position.y - margin, position.y + size.y + margin):
		for x in range(position.x - margin, position.x + size.x + margin):
			if not _inside(Vector2i(x, y)): continue
			_reserved[y * _map.width + x] = 1
			if x >= position.x and x < position.x + size.x and y >= position.y and y < position.y + size.y:
				_occupied[y * _map.width + x] = 1
				_trail_stale = true
				if _route_grid.region.has_point(Vector2i(x, y)):
					_route_grid.set_point_solid(Vector2i(x, y), true)
					_port_routes.clear()
	return item

func _mark_site_clearance(footprint: Rect2i) -> void:
	var area := footprint.grow(FRONTIER_SITE_GAP).intersection(Rect2i(0, 0, _map.width, _map.height))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var dx := maxi(0, maxi(footprint.position.x - x, x - footprint.end.x + 1))
			var dy := maxi(0, maxi(footprint.position.y - y, y - footprint.end.y + 1))
			var offset := y * _map.width + x
			_site_clearance[offset] = mini(_site_clearance[offset], maxi(dx, dy))

func _clears_sites(point: Vector2i, gap: int) -> bool:
	return gap <= 0 or (_inside(point) and _site_clearance[point.y * _map.width + point.x] >= gap)

func _inside(point: Vector2i) -> bool:
	return point.x >= 0 and point.y >= 0 and point.x < _map.width and point.y < _map.height

func _walkable(point: Vector2i) -> bool:
	if not _inside(point): return false
	var stride := _map.width + 1
	var corner := point.y * stride + point.x
	var tiles := _map.terrain
	return _walk_tiles[tiles[corner]] != 0 and _walk_tiles[tiles[corner + 1]] != 0 \
			and _walk_tiles[tiles[corner + stride]] != 0 and _walk_tiles[tiles[corner + stride + 1]] != 0

## Frontier searches can defer the port path until a plot leads on score.
## The served-island check still applies to every plot.
func _fits(at: Vector2i, size: Vector2i, require_land: bool, avoid_roads: bool, check_ports := true) -> bool:
	if at.x < 2 or at.y < 2 or at.x + size.x >= _map.width - 2 or at.y + size.y >= _map.height - 2: return false
	if not _dale.is_empty():
		# Evil Dale: sites stand in the dale, none in the ruins at its end.
		for y in range(at.y, at.y + size.y):
			for x in range(at.x, at.x + size.x):
				if _dale[y * _map.width + x] == 0 or ELRestoredMissions.EXIT_REVEAL.has_point(Vector2i(x, y)): return false
	if config.naval and not _ports.is_empty() and not _served_island(_region_at(at)): return false
	for y in range(at.y, at.y + size.y):
		for x in range(at.x, at.x + size.x):
			var offset := y * _map.width + x
			if _reserved[offset] != 0 or (avoid_roads and _corridor[offset] != 0): return false
			# The ring's piles and scroll may take the castle's near rows,
			# never its clear approach.
			if _ring_only:
				if _ring_inside[offset] == 0 or _approach[offset] != 0: return false
			elif _gate_apron[offset] > _apron_level: return false
			# Version 18: no site stands in a castle's clear approach.
			if _site_search and not _approach.is_empty() and _approach[offset] != 0: return false
			if not _ring_keep.is_empty() and _ring_keep[offset] != 0 and not _ring_only:
				# Never on the ring; a cramped home's site may take its
				# clearing.
				if _ring_mask[offset] != 0: return false
				if not _ring_loose: return false
			if (require_land or config.naval) and not _walkable(Vector2i(x, y)): return false
	return not check_ports or _port_reachable(at)

func _port_reachable(at: Vector2i) -> bool:
	return not config.naval or _ports.is_empty() or not _port_route(at).is_empty()

func _port_route(at: Vector2i) -> Array[Vector2i]:
	if _port_routes.has(at): return _port_routes[at]
	var path := _find_port_route(at)
	_port_routes[at] = path
	return path

func _find_port_route(at: Vector2i) -> Array[Vector2i]:
	var sources: Array[Dictionary] = []
	var region := _region_at(at)
	for port: Dictionary in _ports:
		if int(port.island) != region: continue
		var source := Vector2i(port.land[0], port.land[1])
		sources.append({"point": source, "distance": source.distance_squared_to(at)})
	sources.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.distance) < float(b.distance))
	for source: Dictionary in sources:
		var path := _route_grid.get_id_path(source.point, at)
		if not path.is_empty(): return path
	return []

func _find_spot(near: Vector2i, size: Vector2i, radius: int, home: int, require_land: bool, avoid_roads: bool, expedition := false, region := -1, gap := 0) -> Vector2i:
	# Deterministic expanding rings preserve the desired strategic distance.
	var turn := _next(4)
	_site_search = true
	var found := _find_spot_in(near, size, radius, home, require_land, avoid_roads, expedition, region, gap, turn)
	_site_search = false
	return found

func _find_spot_in(near: Vector2i, size: Vector2i, radius: int, home: int, require_land: bool, avoid_roads: bool, expedition: bool, region: int, gap: int, turn: int) -> Vector2i:
	var tight := _spot_search(near, size, radius, home, require_land, avoid_roads, expedition, region, gap, turn, false)
	# Search farther for two clear cells around the full footprint.
	# Compact homes need more room to search along a narrow coast.
	if _valued() and _spot_room and tight != NO_SPOT and not _site_clearance.is_empty():
		if _room_around(tight, size): return tight
		var reach := maxi(absi(tight.x - near.x), absi(tight.y - near.y)) + (12 if _compact_homes else 6)
		var roomy := _spot_search(near, size, mini(radius, reach), home, require_land, avoid_roads, expedition, region, gap, turn, true)
		if roomy != NO_SPOT: return roomy
	return tight

func _spot_search(near: Vector2i, size: Vector2i, radius: int, home: int, require_land: bool, avoid_roads: bool, expedition: bool, region: int, gap: int, turn: int, roomy: bool) -> Vector2i:
	for distance in range(radius + 1):
		for edge in 4:
			for step in range(-distance, distance + 1):
				var delta := Vector2i(step, -distance)
				for rotation in (edge + turn) % 4: delta = Vector2i(-delta.y, delta.x)
				var point := near + delta
				if not _clears_sites(point + size / 2, gap): continue
				if not expedition and not _outlying_regions.is_empty() and _outlying_regions.has(_region_at(point + size / 2)): continue
				if home >= 0 and _owner(point + size / 2) != home: continue
				if config.naval and home >= 0 and _region_at(point + size / 2) != _region_at(_anchors[home]): continue
				if region >= 0 and _region_at(point + size / 2) != region: continue
				if not _fits(point, size, require_land, avoid_roads): continue
				if roomy and not _room_around(point, size): continue
				if _shop_walk != null and _shop_walk.approach(Rect2i(point, size)) < 0: continue
				if expedition and _expedition_trail(Rect2i(point, size)) < 0:
					_missed_trail = true
					continue
				return point
	return NO_SPOT

## Whether every cell of a footprint stands three or more cells from every
## placed site: two clear cells between.
func _room_around(point: Vector2i, size: Vector2i) -> bool:
	for y in range(point.y, point.y + size.y):
		for x in range(point.x, point.x + size.x):
			if _inside(Vector2i(x, y)) and _site_clearance[y * _map.width + x] < 3: return false
	return true

func _paint_disk(center: Vector2i, radius: int, road: bool, trunk := false, track := false) -> void:
	for y in range(maxi(0, center.y - radius), mini(_map.height, center.y + radius) + 1):
		for x in range(maxi(0, center.x - radius), mini(_map.width, center.x + radius) + 1):
			if Vector2i(x, y).distance_squared_to(center) > radius * radius: continue
			var tile := _map.tile(x, y)
			if config.version >= WILDERNESS_VERSION and tile != _water: continue
			if not config.naval or tile != 16: _map.terrain[y * (_map.width + 1) + x] = _ground(Vector2i(x, y))
	if road and _inside(center) and config.roads:
		var index := center.y * _map.width + center.x
		var grade := 6 if trunk and config.version >= WILDERNESS_VERSION else (7 if track else 5)
		# The stock missions pave one road texture across the network.
		if config.version >= STOCK_LAYOUT_VERSION and grade == 6: grade = 5
		var current := _map.roads[index]
		if current == 0 or grade == 6 or (grade == 5 and current == 7): _map.roads[index] = grade

func _clear_footprint(at: Vector2i, size: Vector2i) -> void:
	for y in range(at.y - 2, at.y + size.y + 3):
		for x in range(at.x - 2, at.x + size.x + 3):
			if x < 0 or y < 0 or x > _map.width or y > _map.height: continue
			var tile := _map.tile(x, y)
			if config.version >= WILDERNESS_VERSION and tile != _water: continue
			if not config.naval or tile != 16: _map.terrain[y * (_map.width + 1) + x] = _ground(Vector2i(x, y))

func _connect(from: Vector2i, to: Vector2i, width: int, road: bool, trunk := false, track := false, guard_route := true) -> bool:
	# Naval roads stay on pure land; land-only recipes may raise causeways.
	# Return whether the route exists so a coastal object can try its other
	# land-side approaches without ever creating a hidden sea crossing.
	if not _route_grid.region.has_point(from) or not _route_grid.region.has_point(to): return false
	if config.naval and (not _walkable(from) or not _walkable(to)): return false
	var from_solid := _route_grid.is_point_solid(from)
	var to_solid := _route_grid.is_point_solid(to)
	_route_grid.set_point_solid(from, false)
	_route_grid.set_point_solid(to, false)
	var path := _route_grid.get_id_path(from, to)
	_route_grid.set_point_solid(from, from_solid)
	_route_grid.set_point_solid(to, to_solid)
	if from_solid or to_solid: _port_routes.clear()
	if not _scenery_paths.is_empty():
		var previous := from
		for at: Vector2i in path:
			_scenery_paths[at.y * _map.width + at.x] = 1
			if config.naval and at.x != previous.x and at.y != previous.y:
				_scenery_paths[at.y * _map.width + previous.x] = 1
				_scenery_paths[previous.y * _map.width + at.x] = 1
			previous = at
	var corners := _road_corners(path) if config.version >= LIVING_WILDS_VERSION and config.version < STOCK_LAYOUT_VERSION else {}
	# Stock roads never step diagonally: they climb a staircase.
	if config.version >= STOCK_LAYOUT_VERSION: path = _staircase(path)
	for point: Vector2i in path:
		var offset := point.y * _map.width + point.x
		if guard_route and _network[offset] == 0:
			_network[offset] = 1
			_network_points.append(point)
		_paint_disk(point, width + 1, road and not corners.has(point), trunk, track and _walkable(point))
		# Later routes share an existing road instead of running a parallel
		# track beside it and closing a small loop.
		if road and config.version >= STOCK_LAYOUT_VERSION and _route_grid.region.has_point(point):
			_route_grid.set_point_weight_scale(point, 0.25)
		for y in range(maxi(0, point.y - width), mini(_map.height, point.y + width + 1)):
			for x in range(maxi(0, point.x - width), mini(_map.width, point.x + width + 1)):
				var cell := y * _map.width + x
				_corridor[cell] = 1
				if guard_route and not _guard_safe.is_empty(): _guard_safe[cell] = 1
	return not path.is_empty()

## Road tiles carry the climate's path ground (green 0, snow 4, red 8,
## tan 12) on every corner. The tile blending makes a soft band under
## the paving. Corners the installed tileset cannot draw keep their ground.
func _paint_road_ground() -> void:
	var stride := _map.width + 1
	var changed := {}
	for y in _map.height:
		for x in _map.width:
			var road := int(_map.roads[y * _map.width + x])
			if road == 0 or road == 255: continue
			for corner: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)]:
				var index := corner.y * stride + corner.x
				if changed.has(index): continue
				var kind := int(_map.terrain[index])
				var path := _path_kind(kind & ~ELTileSet.GREY)
				if path < 0 or path == kind & ~ELTileSet.GREY or _movement(path) != _movement(kind): continue
				changed[index] = kind
				_map.terrain[index] = path | (kind & ELTileSet.GREY)
	for sweep in 4:
		var reverted := false
		for index: int in changed.keys():
			var corner := Vector2i(index % stride, index / stride)
			for cell: Vector2i in [corner - Vector2i.ONE, corner - Vector2i(0, 1), corner - Vector2i(1, 0), corner]:
				if cell.x < 0 or cell.y < 0 or cell.x >= _map.width or cell.y >= _map.height: continue
				var corners: Array[int] = [_map.tile(cell.x, cell.y), _map.tile(cell.x + 1, cell.y), _map.tile(cell.x + 1, cell.y + 1), _map.tile(cell.x, cell.y + 1)]
				if not _profile.terrain_tiles.plan(corners, 0).is_empty(): continue
				_map.terrain[index] = changed[index]
				changed.erase(index)
				reverted = true
				break
		if not reverted: break

## Version 13 ground kinds, from the corners of the 37 stock missions
## (docs/first_map_survey.md): what stands on a corner sets its ground.
## Each entry lists kinds with their share; a smooth noise picks among
## them so the variants form patches instead of speckle.
const OBJECT_GROUND := {
	"open": {"Green": [[0, 88], [2, 8], [1, 4]], "Blue": [[4, 74], [18, 26]], "Red": [[8, 56], [11, 26], [9, 12], [10, 6]], "Black": [[12, 64], [15, 15], [14, 15], [13, 6]]},
	"tree": {"Green": [[2, 100]], "Blue": [[4, 28], [5, 12], [15, 34], [11, 26]], "Red": [[9, 55], [11, 25], [10, 20]], "Black": [[15, 65], [14, 27], [13, 8]]},
	"bush": {"Green": [[2, 65], [3, 35]], "Blue": [[4, 100]], "Red": [[9, 45], [11, 30], [10, 25]], "Black": [[13, 65], [12, 25], [15, 10]]},
	"rock": {"Green": [[3, 55], [0, 45]], "Blue": [[4, 70], [18, 30]], "Red": [[11, 100]], "Black": [[15, 86], [14, 14]]},
	"site": {"Green": [[3, 45], [0, 30], [2, 25]], "Blue": [[4, 65], [18, 35]], "Red": [[11, 75], [8, 15], [10, 10]], "Black": [[15, 55], [14, 25], [12, 20]]},
	"castle": {"Green": [[3, 60], [0, 40]], "Blue": [[18, 75], [4, 25]], "Red": [[8, 55], [11, 45]], "Black": [[12, 55], [15, 45]]},
}

const SNOW_TREE_GROUND := [[5, 55], [4, 30], [18, 15]]
## Ground under the four towers in the single and multiplayer missions.
## The Kinet weights apply to the ice around the pool.
const TOWER_GROUND := {
	"Green": [[3, 50], [0, 29], [2, 18], [1, 3]],
	"Blue": [[18, 90], [4, 10]],
	"Red": [[11, 35], [8, 31], [9, 30], [10, 4]],
	"Black": [[12, 34], [15, 33], [13, 25], [14, 8]],
}
const PINE_GROUND := [[15, 11], [5, 16], [11, 12], [14, 14], [18, 5], [4, 42]]
const STONE_GROUND := {
	"Blue": [[11, 100]],
	"Green": [[0, 56], [3, 44]],
	"Red": [[11, 82], [9, 18]],
}

static func _ground_class(item: Dictionary) -> String:
	if item.group != "terrain_objects": return "castle" if ELFirstScenario.is_castle(item) else "site"
	var name := str(item.name).to_lower()
	if name.contains("tree") or name.contains("forest") or name.contains("pine") or name.contains("blueel"): return "tree"
	if name.contains("bush"): return "bush"
	return "rock"

## Version 13: the stock maps lay forest soil under trees, cobbles under
## rocks and sites, and plain ground in the open. Every land corner takes
## the ground of the objects on the cells around it; corners whose
## transition the tileset cannot draw, or whose new kind crosses at
## another cost, keep their old ground, so access does not change.
func _paint_object_ground() -> void:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects): return
	var w := _map.width
	var stride := w + 1
	var pool := {}
	var towers: Array[Vector2] = []
	var cell_class := PackedStringArray()
	cell_class.resize(w * _map.height)
	for uid: int in objects:
		var item: Dictionary = objects[uid]
		if item.group in ["heroes", "np_heroes"]: continue
		var kind := _ground_class(item)
		if _valued() and kind == "castle" and _water >= 0 and ELXml.value(item.node, "color") == "Blue":
			# Mark inner corners only, rounding the tips of the ice.
			var size: Vector2i = grid.footprints[uid].size
			towers.append(Vector2(item.x, item.y) + Vector2(size) * 0.5)
			for y in range(1, size.y):
				for x in range(1, size.x):
					var edge := mini(x, size.x - x) + mini(y, size.y - y)
					if edge > 2 or _hash(item.x + x, item.y + y, 7403) < 0.22:
						pool[(item.y + y) * stride + item.x + x] = true
		for cell: Vector2i in grid.footprints.get(uid, {}).get("cells", []):
			var point := cell + Vector2i(item.x, item.y)
			if grid.contains(point): cell_class[point.y * w + point.x] = kind
	var order := ["tree", "castle", "site", "bush", "rock"]
	var changed := {}
	for y in _map.height + 1:
		for x in stride:
			var index := y * stride + x
			var kind := int(_map.terrain[index])
			if kind in ELTileSet.WATER_KINDS: continue
			var color := ELAdventureArt.terrain_color(kind & ~ELTileSet.GREY)
			if not color in ["Green", "Blue", "Red", "Black"]: continue
			var counts := {}
			for cell: Vector2i in [Vector2i(x - 1, y - 1), Vector2i(x, y - 1), Vector2i(x - 1, y), Vector2i(x, y)]:
				if cell.x < 0 or cell.y < 0 or cell.x >= w or cell.y >= _map.height: continue
				var c := cell_class[cell.y * w + cell.x]
				if not c.is_empty(): counts[c] = int(counts.get(c, 0)) + 1
			var chosen := "open"
			for c: String in order:
				if int(counts.get(c, 0)) > int(counts.get(chosen, 0)): chosen = c
			var choices: Array = OBJECT_GROUND[chosen][color]
			if _valued():
				if chosen == "castle": choices = TOWER_GROUND[color]
				elif chosen == "rock" and STONE_GROUND.has(color): choices = STONE_GROUND[color]
			# In version 18, dark earth under pine and rock models could
			# turn a snow region into another faction's land. These tiles
			# also decide the color of neutral ether sources.
			if color == "Blue" and config.version >= CLIMATE_PROPS_VERSION:
				if chosen == "tree":
					choices = PINE_GROUND if config.version == SITE_VALUES_VERSION else SNOW_TREE_GROUND
				elif chosen == "rock" and config.version >= SCENERY_BUDGET_VERSION:
					choices = OBJECT_GROUND.rock.Blue
			# Smooth noise bunches around the middle; stretch it so each
			# kind gets about its stock share.
			var roll := clampf(0.5 + (_noise(x, y, 4.0, 7717) - 0.5) * 2.6, 0.0, 0.999) * 100.0
			var pick := int(choices[0][0])
			for entry: Array in choices:
				pick = int(entry[0])
				roll -= float(entry[1])
				if roll < 0.0: break
			# Ice around a Kinet tower fades to snow. Only old recipes
			# extend dark earth into the paths around it.
			if _valued() and color == "Blue" and (counts.is_empty() or (counts.size() == 1 and counts.has("site"))):
				var at := Vector2i(x, y)
				var reach := 22.0
				for tower: Vector2 in towers: reach = minf(reach, Vector2(at).distance_to(tower))
				var edge := smoothstep(5.5, 9.5, reach)
				if config.version < SCENERY_BUDGET_VERSION and config.biome == "mixed" and _anchors[_owner(at)].distance_squared_to(at) < 22 * 22 and _noise(x, y, 6.0, 8563) < lerpf(0.21, 0.45, edge):
					pick = 11 if _noise(x, y, 14.0, 8569) > 0.35 else 15
				elif edge < 1.0 and _noise(x, y, 6.0, 8731) < 0.66 - edge:
					pick = 18
			pick |= kind & ELTileSet.GREY
			# Water is safe only when all four cells sharing this corner
			# are already solid castle cells, including on naval maps.
			if color == "Blue" and pool.has(index) and int(counts.get("castle", 0)) == 4:
				pick = _water
			elif pick == kind or _movement(pick) != _movement(kind): continue
			changed[index] = kind
			_map.terrain[index] = pick
	for sweep in 6:
		var reverted := false
		for index: int in changed.keys():
			var corner := Vector2i(index % stride, index / stride)
			for cell: Vector2i in [corner - Vector2i.ONE, corner - Vector2i(0, 1), corner - Vector2i(1, 0), corner]:
				if cell.x < 0 or cell.y < 0 or cell.x >= w or cell.y >= _map.height: continue
				var corners: Array[int] = [_map.tile(cell.x, cell.y), _map.tile(cell.x + 1, cell.y), _map.tile(cell.x + 1, cell.y + 1), _map.tile(cell.x, cell.y + 1)]
				if not _profile.terrain_tiles.plan(corners, 0).is_empty(): continue
				_map.terrain[index] = changed[index]
				changed.erase(index)
				reverted = true
				break
		if not reverted: break
	if config.roads: _paint_road_ground()

## Only land maps use lava. Ship routes always keep their water.
## Follow all eight neighbors, since even two diagonal corners share a
## tile. Reject the entire pool if a shore transition is missing.
func _lava_pools() -> void:
	if config.naval or _water < 0: return
	if not _profile.terrain_tiles.types.has(ELTileSet.LAVA_KIND) or _movement(ELTileSet.LAVA_KIND) >= 0: return
	var stride := _map.width + 1
	var seen := PackedByteArray()
	seen.resize(_map.terrain.size())
	# The most volcanic stock missions use just under 7% of the map.
	var budget := seen.size() * 7 / 100
	for i in seen.size():
		if seen[i] or _map.terrain[i] != _water: continue
		var pool: Array[int] = [i]
		seen[i] = 1
		var rim := {}
		var head := 0
		while head < pool.size():
			var point := Vector2i(pool[head] % stride, pool[head] / stride)
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var at := point + delta
				if at.x < 0 or at.x > _map.width or at.y < 0 or at.y > _map.height: continue
				var j := at.y * stride + at.x
				if seen[j]: continue
				if _map.terrain[j] == _water:
					pool.append(j)
					seen[j] = 1
				else: rim[j] = ELAdventureArt.terrain_color(_map.terrain[j] & ~ELTileSet.GREY)
		if pool.size() < 8 or pool.size() > budget: continue
		# Large flows need a volcanic shore. Small pools can also
		# fill craters on the dark ground of the Black faction.
		var colors := rim.values()
		var red := colors.count("Red")
		if red + colors.count("Black") != rim.size(): continue
		if red * 5 <= rim.size() and (pool.size() > 100 or _hash(i % stride, i / stride, 7451) >= 0.65): continue
		for j in pool: _map.terrain[j] = ELTileSet.LAVA_KIND
		if _pool_tiles_valid(pool, stride):
			budget -= pool.size()
		else:
			for j in pool: _map.terrain[j] = _water

func _pool_tiles_valid(pool: Array[int], stride: int) -> bool:
	for i in pool:
		var point := Vector2i(i % stride, i / stride)
		for cell: Vector2i in [point - Vector2i.ONE, point - Vector2i.DOWN, point - Vector2i.RIGHT, point]:
			if not _inside(cell): continue
			var x := cell.x
			var y := cell.y
			var corners: Array[int] = [_map.tile(x, y), _map.tile(x + 1, y), _map.tile(x + 1, y + 1), _map.tile(x, y + 1)]
			if _profile.terrain_tiles.plan(corners, 0).is_empty(): return false
	return true

## A terrain kind's movement class in the installed tileset.
func _movement(kind: int) -> int:
	var types: Dictionary = _profile.terrain_tiles.types if _profile.terrain_tiles != null else {}
	return int(types.get(kind & ~ELTileSet.GREY, {}).get("movement", -2))

func _path_kind(kind: int) -> int:
	match ELAdventureArt.terrain_color(kind):
		"Green": return 0
		"Blue": return 4
		"Red": return 8
		"Black": return 12
	return -1

## Version 19 connects castles with the same paved roads as authored maps.
static func castle_roads(recipe: Dictionary) -> bool:
	return int(recipe.get("version", 0)) >= SCENERY_BUDGET_VERSION and recipe.get("roads", false) and not recipe.has("scenario")

## The trunk starts at the hero, often several cells from the wall.
## Reach the gate or stairs across the yard. If neither entrance is
## accessible, use the nearest open cell beside a wall.
func _castle_road_end(start: Dictionary, hero: Vector2i) -> Vector2i:
	var castle: Dictionary = _map.objects[start.castle_id]
	var size: Vector2i = ELAdventureGrid.footprint(_catalog.castles[start.color], castle.rotation).size
	var body := Rect2i(Vector2i(castle.x, castle.y), size)
	var yard := body.grow(CASTLE_APRON).expand(hero).grow(1)
	var gate := _castle_front(castle, size, 1, 0)[3]
	var stairs := _castle_front(castle, size, 1, 3)[3]
	var door := NO_SPOT
	var queue: Array[Vector2i] = [hero]
	var previous := {hero: NO_SPOT}
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		if at == gate or at == stairs:
			door = at
			break
		for step: Vector2i in CARDINAL:
			var next := at + step
			if body.has_point(next):
				if door == NO_SPOT: door = at
				continue
			if previous.has(next) or not yard.has_point(next) or not _walkable(next) or _occupied[_index(next)] != 0: continue
			previous[next] = at
			queue.append(next)
	var road := door
	while road != NO_SPOT and road != hero:
		_map.roads[_index(road)] = 5
		road = previous[road]
	return door

## Stock roads are one tile wide. Thin the blocks where merged routes
## run side by side, without cutting the network, and drop fragments of
## fewer than four road tiles.
func _tidy_roads() -> void:
	var w := _map.width
	var h := _map.height
	var connected := castle_roads(config)
	var ends := {}
	if connected:
		for start: Dictionary in _starts:
			var hero := Vector2i(start.x, start.y)
			if _map.roads[_index(hero)] == 0: continue
			ends[hero] = true
			var door := _castle_road_end(start, hero)
			if door != NO_SPOT: ends[door] = true
		for port: Dictionary in _ports:
			ends[Vector2i(port.land[0], port.land[1])] = true
	var road := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < w and y < h and _map.roads[y * w + x] != 0
	for sweep in 3:
		var changed := false
		for y in range(h - 1):
			for x in range(w - 1):
				if not (road.call(x, y) and road.call(x + 1, y) and road.call(x, y + 1) and road.call(x + 1, y + 1)): continue
				for cell: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y + 1), Vector2i(x + 1, y), Vector2i(x, y + 1)]:
					if not ends.has(cell) and _road_cell_removable(cell):
						_map.roads[cell.y * w + cell.x] = 0
						changed = true
						break
		if not changed: break
	var seen := PackedByteArray()
	seen.resize(w * h)
	# Roads join only across a shared edge in the terrain tiles.
	var directions := CARDINAL if connected else ELInterception.DIRECTIONS
	for y in h:
		for x in w:
			if seen[y * w + x] != 0 or _map.roads[y * w + x] == 0: continue
			var piece: Array[Vector2i] = [Vector2i(x, y)]
			seen[y * w + x] = 1
			var head := 0
			while head < piece.size():
				var at := piece[head]
				head += 1
				for step: Vector2i in directions:
					var next: Vector2i = at + step
					if not road.call(next.x, next.y) or seen[next.y * w + next.x] != 0: continue
					seen[next.y * w + next.x] = 1
					piece.append(next)
			if piece.size() < 4 and not piece.any(func(point: Vector2i) -> bool: return ends.has(point)):
				for at: Vector2i in piece: _map.roads[at.y * w + at.x] = 0
	if not connected: _split_roads()
	_prune_road_spurs(ends)

## Older recipes break the network about every 20 tiles. Most of the
## separate pieces in the stock missions are actually single cells.
## Version 18 keeps the long links and breaks up straight runs only.
func _split_roads() -> void:
	var w := _map.width
	var near := PackedByteArray()
	near.resize(w * _map.height)
	var queue: Array[Vector2i] = []
	var steps := PackedInt32Array()
	steps.resize(w * _map.height)
	steps.fill(-1)
	for item: Dictionary in _map.objects:
		if item.group == "terrain_objects": continue
		var castle := ELFirstScenario.is_castle(item)
		_mark_radius(near, Vector2i(item.x, item.y), 7 if castle else 3)
		if not castle: continue
		for dy in range(-3, 7):
			for dx in range(-3, 7):
				var at := Vector2i(item.x + dx, item.y + dy)
				if _inside(at) and _map.roads[at.y * w + at.x] != 0 and steps[at.y * w + at.x] < 0:
					steps[at.y * w + at.x] = 0
					queue.append(at)
	if _valued():
		_break_long_roads(near)
		return
	var orthogonal: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for step: Vector2i in orthogonal:
			var next := at + step
			if not _inside(next) or _map.roads[next.y * w + next.x] == 0 or steps[next.y * w + next.x] >= 0: continue
			steps[next.y * w + next.x] = steps[at.y * w + at.x] + 1
			queue.append(next)
	var cut: Array[int] = []
	for offset in steps.size():
		var d := steps[offset]
		# Roads no castle reaches are pieces already.
		if d < 0 or near[offset] != 0: continue
		var at := Vector2i(offset % w, offset / w)
		var links := 0
		for step: Vector2i in orthogonal:
			var next := at + step
			if _inside(next) and _map.roads[next.y * w + next.x] != 0: links += 1
		if links != 2: continue
		# Each region keeps its own spacing, so the gaps do not line up.
		var period := 17 + int(_hash(at.x / 16, at.y / 16, 6421) * 9.0)
		if d % period < 3: cut.append(offset)
	for offset: int in cut: _map.roads[offset] = 0

## Let a long straight road fade into an unpaved path near its middle.
## Keep the ends of the run, junctions and approaches to sites.
func _break_long_roads(near: PackedByteArray) -> void:
	var w := _map.width
	for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var across := Vector2i(step.y, step.x)
		for index in _map.roads.size():
			if _map.roads[index] == 0: continue
			var start := Vector2i(index % w, index / w)
			if _inside(start - step) and _map.roads[_index(start - step)] != 0: continue
			var last := start
			while _inside(last + step) and _map.roads[_index(last + step)] != 0: last += step
			var length := absi(last.x - start.x) + absi(last.y - start.y) + 1
			if length < 12: continue
			var middle := length / 2
			var gap := -1
			for i in range(3, length - 3):
				if not _road_gap_allowed(start + step * i, across, near): continue
				if gap < 0 or absi(i - middle) < absi(gap - middle): gap = i
			if gap < 0: continue
			_map.roads[_index(start + step * gap)] = 0
			for side: int in [-1, 1]:
				for distance in range(1, 3):
					var at := start + step * (gap + side * distance)
					if not _road_gap_allowed(at, across, near): break
					_map.roads[_index(at)] = 0

func _road_gap_allowed(at: Vector2i, across: Vector2i, near: PackedByteArray) -> bool:
	if near[_index(at)] != 0: return false
	if _inside(at + across) and _map.roads[_index(at + across)] != 0: return false
	if _inside(at - across) and _map.roads[_index(at - across)] != 0: return false
	return true

## Stock roads branch rarely: about 3% of their tiles are junctions. Drop
## spurs of up to three tiles that leave a road and end away from any site.
func _prune_road_spurs(ends: Dictionary) -> void:
	var w := _map.width
	var sites := PackedByteArray()
	sites.resize(w * _map.height)
	for item: Dictionary in _map.objects:
		if item.group == "terrain_objects": continue
		_mark_radius(sites, Vector2i(item.x, item.y), 3)
	for endpoint: Vector2i in ends: sites[_index(endpoint)] = 1
	var orthogonal: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var links := func(at: Vector2i) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for step: Vector2i in orthogonal:
			var next := at + step
			if _inside(next) and _map.roads[next.y * w + next.x] != 0: out.append(next)
		return out
	for sweep in 2:
		for y in _map.height:
			for x in w:
				var end := Vector2i(x, y)
				if _map.roads[y * w + x] == 0 or sites[y * w + x] != 0: continue
				var around: Array[Vector2i] = links.call(end)
				if around.size() != 1: continue
				var spur: Array[Vector2i] = [end]
				var at: Vector2i = around[0]
				var previous := end
				var junction := false
				while spur.size() <= 3:
					var next: Array[Vector2i] = links.call(at)
					if next.size() >= 3:
						junction = true
						break
					if next.size() != 2 or ends.has(at): break
					spur.append(at)
					var forward: Vector2i = next[0] if next[1] == previous else next[1]
					previous = at
					at = forward
				if not junction or spur.size() > 3: continue
				for cell: Vector2i in spur: _map.roads[cell.y * w + cell.x] = 0

## A road cell whose removal keeps its road neighbours joined through the
## rest of its 3x3 block, and which is not the end of a road.
func _road_cell_removable(cell: Vector2i) -> bool:
	var w := _map.width
	var around: Array[Vector2i] = []
	var orthogonal := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0: continue
			var at := cell + Vector2i(dx, dy)
			if not _inside(at) or _map.roads[at.y * w + at.x] == 0: continue
			around.append(at)
			if dx == 0 or dy == 0: orthogonal += 1
	if orthogonal < 2: return false
	# The neighbours must stay one 4-connected group without the cell.
	var group: Array[Vector2i] = [around[0]]
	var head := 0
	while head < group.size():
		var at := group[head]
		head += 1
		for other: Vector2i in around:
			if group.has(other): continue
			if absi(other.x - at.x) + absi(other.y - at.y) == 1: group.append(other)
	return group.size() == around.size()

## The path with an orthogonal cell inserted at every diagonal step, on
## the side that keeps the run straightest and stays on dry land.
func _staircase(path: Array[Vector2i]) -> Array[Vector2i]:
	if path.size() < 2: return path
	var result: Array[Vector2i] = [path[0]]
	var last_axis := 0
	for index in range(1, path.size()):
		var before := result[result.size() - 1]
		var at := path[index]
		if at.x != before.x and at.y != before.y:
			var across := Vector2i(at.x, before.y)
			var down := Vector2i(before.x, at.y)
			# Keep the inserted side through a run so a long diagonal climbs
			# in even one-tile steps, and keep to walkable ground.
			var first := down if last_axis == 2 else across
			var second := down if first == across else across
			var pick := first if _walkable(first) or not _walkable(second) else second
			result.append(pick)
			last_axis = 1 if pick == across else 2
		result.append(at)
	return result

## Cells where a grid path turns through an L between two diagonal
## neighbors. Leaving them unpaved lets the road run diagonally instead of
## climbing a staircase. Alternate cells only, so the road stays joined, and
## only where both sides of the diagonal are dry land.
func _road_corners(path: Array[Vector2i]) -> Dictionary:
	var corners := {}
	var index := 1
	while index < path.size() - 1:
		var before := path[index - 1]
		var after := path[index + 1]
		var turn := after - before
		if absi(turn.x) == 1 and absi(turn.y) == 1:
			var other := before + after - path[index]
			if _walkable(other) and _walkable(path[index]):
				corners[path[index]] = true
				index += 2
				continue
		index += 1
	return corners

func _connect_site(from: Vector2i, item: Dictionary, size: Vector2i, road := true, guard_route := true) -> void:
	# A trail keeps the same approach as a paved road. The original
	# missions usually leave scrolls and nodes on trails and run roads
	# to roughly three shops in ten.
	if _valued() and road:
		if item.group in ["mana_nodes", "global_spells"]: road = false
		elif item.group in ["laboratories", "factories"]: road = _hash(item.x, item.y, 8401) < 0.28
	var approaches: Array[Dictionary] = []
	var shop := _valued() and _advanced_shop(item)
	var track: bool = config.version >= RELIEF_VERSION and item.group in ["resource_cuts", "artefacts", "global_spells"]
	for y in range(-1, size.y + 1):
		for x in range(-1, size.x + 1):
			if x >= 0 and x < size.x and y >= 0 and y < size.y: continue
			var point := Vector2i(item.x + x, item.y + y)
			if not _route_grid.region.has_point(point) or _occupied[point.y * _map.width + point.x] != 0: continue
			if config.naval and not _walkable(point): continue
			var score := point.distance_squared_to(from)
			# Connect at the middle of a shop face if possible. A diagonal
			# spur to a corner exposes two sides to visitors.
			if shop and x != size.x / 2 and y != size.y / 2: score += _map.width * _map.width * 2
			approaches.append({"point": point, "distance": score})
	approaches.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.distance) < float(b.distance))
	# Preserve a real path to a land-side approach. A geometric nearest
	# corner can be water, or lie beyond a narrow neck blocked by the site.
	# Trying the other faces prevents ordinary coastlines from producing an
	# unreachable mine or a spur that disappears into the sea.
	for entry: Dictionary in approaches:
		var approach: Vector2i = entry.point
		var junction := from
		if config.naval and _region_at(from) != _region_at(approach): junction = _region_root(_region_at(approach))
		if junction == NO_SPOT: continue
		var distance := approach.distance_squared_to(junction)
		for point: Vector2i in _network_points:
			if config.naval and _region_at(point) != _region_at(approach): continue
			var offset := point.y * _map.width + point.x
			if _occupied[offset] != 0 or _reserved[offset] != 0: continue
			# A version 13 road joins the road, not an unpaved guard route,
			# so it never ends in the middle of the woods.
			if road and config.roads and config.version >= STOCK_LAYOUT_VERSION and _map.roads[offset] == 0: continue
			var candidate := approach.distance_squared_to(point)
			if candidate < distance:
				distance = candidate
				junction = point
		if _connect(junction, approach, 1, road and config.roads, false, track, guard_route): return
	# Ports are an authoritative connected backbone even if a newly placed
	# object divided a thin island and its geometric center is on the far side.
	if config.naval:
		for entry: Dictionary in approaches:
			for port: Dictionary in _ports:
				if int(port.island) != _region_at(entry.point): continue
				if _connect(Vector2i(port.land[0], port.land[1]), entry.point, 1, road and config.roads, false, track, guard_route): return

func _check_terrain() -> bool:
	var checked := {}
	for y in _map.height:
		for x in _map.width:
			var corners: Array[int] = [_map.tile(x, y), _map.tile(x + 1, y), _map.tile(x + 1, y + 1), _map.tile(x, y + 1)]
			var key := str(corners)
			if checked.has(key): continue
			checked[key] = true
			if _profile.terrain_tiles.plan(corners, 0).is_empty():
				error = "The installed tileset cannot render generated terrain transition %s. Try a single-biome map." % key
				return false
	report.terrain_combinations = checked.size()
	return true

## Version 18 checks the layout many times as it places sites and guards.
## A fresh grid reuses bare EL1 movement costs for cells with the same
## four corner bytes and road byte. Blockers are checked on every visit.
class LayoutGrid extends ELAdventureGrid:
	var _costs: Dictionary[int, Vector2i] = {}

	func _update_cell(pos: Vector2i) -> void:
		var i := pos.y * map.width + pos.x
		var cost := Vector2i(-1, -1)
		if blockers[i] == 0 and actor_blockers[i] == 0:
			var a := i + pos.y
			var b := a + map.width + 1
			var t := map.terrain
			var key := (t[a] | (t[a + 1] << 8) | (t[b] << 16) | (t[b + 1] << 24)
					| (map.roads[i] << 32))
			if _costs.has(key):
				cost = _costs[key]
			else:
				cost.x = passability(pos, false)
				cost.y = passability(pos, true) if naval else cost.x
				_costs[key] = cost
		land.set_point_solid(pos, cost.x < 0)
		water.set_point_solid(pos, cost.y < 0)
		land.set_point_weight_scale(pos, maxi(1, cost.x))
		water.set_point_weight_scale(pos, maxi(1, cost.y))

func _layout_grid() -> ELAdventureGrid:
	return LayoutGrid.new() if _valued() else ELAdventureGrid.new()

func _navigation_objects(include_actors := true) -> Dictionary:
	var objects := {}
	for item: Dictionary in _map.objects:
		var copy := item.duplicate()
		copy.uid = int(item.permanent_id) - 1
		copy.alive = true
		copy.visible = true
		copy.placed = include_actors or item.group not in ["heroes", "np_heroes"]
		copy.level = 0
		copy.type = ("monster" if item.group == "np_heroes" else "hero") if item.group in ["heroes", "np_heroes"] else "object"
		objects[copy.uid] = copy
	return objects

func _reconnect_landscape(first_decoration: int, cliff_ids: Vector2i) -> bool:
	var objects := _navigation_objects(false)
	var grid := _layout_grid()
	if not grid.build(_map, objects):
		error = grid.error
		return false
	var props := {}
	var actors := {}
	for id: int in objects:
		var item: Dictionary = objects[id]
		var at := Vector2i(item.x, item.y)
		var permanent_id := int(item.permanent_id)
		var scenic_cliff := permanent_id >= cliff_ids.x and permanent_id < cliff_ids.y
		if item.group == "terrain_objects" and (permanent_id >= first_decoration or scenic_cliff): props[id] = at
		if item.type in ["hero", "monster"]: actors[at] = true
	var ports_before := _ports.size()
	var start := Vector2i(_starts[0].x, _starts[0].y)
	var reach := {}
	if not _ring_mask.is_empty():
		# Version 18: the ground beside a castle's ring joins the land past
		# it rather than through the clearing, while it can.
		var outer := {}
		for id: int in props:
			var on_ring := false
			for cell: Vector2i in grid.footprints[id].cells:
				var point: Vector2i = props[id] + cell
				if grid.contains(point) and _ring_mask[_index(point)] != 0: on_ring = true
			if not on_ring: outer[id] = props[id]
		var landing := _ports.size()
		var saved := [_map.terrain.duplicate(), _reserved.duplicate(), _corridor.duplicate()]
		reach = Reachability.new().repair(grid, start, outer, actors, _widen_land_connection, _add_repair_landing)
		if reach.has("error"):
			# Some ground joins only through a ring: the whole repair runs
			# again with every prop.
			_ports.resize(landing)
			_map.terrain = saved[0]
			_reserved = saved[1]
			_corridor = saved[2]
			grid = _layout_grid()
			grid.build(_map, objects)
			reach = {}
	if reach.is_empty(): reach = Reachability.new().repair(grid, start, props, actors, _widen_land_connection, _add_repair_landing)
	if reach.has("error"):
		error = str(reach.error)
		return false
	var removed: Dictionary = reach.removed
	if not removed.is_empty():
		_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not removed.has(int(item.permanent_id) - 1))
	if _ports.size() > ports_before: _publish_harbors()
	report.connected_passable_cells = reach.passable
	report.reopened_connections = reach.connections
	return true

## Version 13: remove the generated props on the shortest orthogonal way
## from the reached ground to a sealed site. Creatures and fixed objects
## stay; a site behind a guard the woods narrowed opens this way. With
## `creatures`, remove the creatures on that way instead and keep every
## prop. False when no such way exists.
func _carve_woods(id: int, first_decoration: int, cliff_ids: Vector2i, creatures := false) -> bool:
	if _last_reached.size() != _map.width * _map.height: return false
	var objects := _navigation_objects()
	var grid := _layout_grid()
	var harbor: bool = id < 0 and _valued() and config.naval and _inside(_unreached)
	if not grid.build(_map, objects) or (not harbor and not objects.has(id)): return false
	var owner := {}
	for uid: int in objects:
		var item: Dictionary = objects[uid]
		var permanent_id := int(item.permanent_id)
		if creatures:
			if item.group == "np_heroes" and uid != id and grid.contains(Vector2i(item.x, item.y)): owner[_index(Vector2i(item.x, item.y))] = uid
			continue
		if item.group != "terrain_objects" or not (permanent_id >= first_decoration or (permanent_id >= cliff_ids.x and permanent_id < cliff_ids.y)): continue
		for cell: Vector2i in grid.footprints.get(uid, {}).get("cells", []):
			var point := cell + Vector2i(item.x, item.y)
			if grid.contains(point): owner[_index(point)] = uid
	var body := Rect2i()
	var goal := {}
	if harbor:
		goal[_index(_unreached)] = true
	else:
		var site: Dictionary = objects[id]
		body = Rect2i(Vector2i(site.x, site.y), grid.footprints.get(id, {}).get("size", Vector2i.ONE))
		for y in range(body.position.y - 1, body.end.y + 1):
			for x in range(body.position.x - 1, body.end.x + 1):
				var cell := Vector2i(x, y)
				if grid.contains(cell) and not body.has_point(cell) and not (config.naval and _sea_cell(cell)): goal[_index(cell)] = true
	# Version 18: a castle's clearing is the cheapest way in to the land
	# beside it, but a cut there opens its ring; the woods are cut from
	# outside the ring first.
	var found := -1
	var cost := PackedInt32Array()
	var previous := PackedInt32Array()
	for outside: bool in ([true, false] if not _ring_home.is_empty() else [false]):
		# 0-1 breadth-first search: a prop cell costs one, open ground nothing.
		cost.resize(_map.width * _map.height)
		cost.fill(1 << 30)
		previous.resize(cost.size())
		previous.fill(-1)
		var deque: Array[int] = []
		for offset in _last_reached.size():
			if _last_reached[offset] != 0 and not (config.naval and _sea_cell(Vector2i(offset % _map.width, offset / _map.width))) and not (outside and _ring_home[offset] != 0):
				cost[offset] = 0
				deque.append(offset)
		var head := 0
		# Two queues stand in for the deque: zero-cost steps first.
		var later: Array[int] = []
		var level := 0
		while head < deque.size() or not later.is_empty():
			if head >= deque.size():
				deque = later
				later = []
				head = 0
				level += 1
			var offset := deque[head]
			head += 1
			if cost[offset] < level: continue
			if goal.has(offset):
				found = offset
				break
			var at := Vector2i(offset % _map.width, offset / _map.width)
			for delta: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := at + delta
				if not grid.contains(next) or (config.naval and _sea_cell(next)): continue
				var index := _index(next)
				if body.has_point(next) or (grid.actor_blockers[index] != 0 and not owner.has(index)): continue
				var step := 0
				if owner.has(index): step = 1
				elif grid.land.is_point_solid(next): continue
				if cost[offset] + step >= cost[index]: continue
				cost[index] = cost[offset] + step
				previous[index] = offset
				if step == 0: deque.append(index)
				else: later.append(index)
		if found >= 0: break
	if found < 0: return false
	var removed := {}
	var walk := found
	while walk >= 0:
		if owner.has(walk): removed[int(owner[walk])] = true
		walk = previous[walk]
	if removed.is_empty(): return false
	_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not removed.has(int(item.permanent_id) - 1))
	if creatures:
		for uid: int in removed:
			_important.erase(uid)
			if report.get("passage_guards") is Dictionary: report.passage_guards.erase(uid)
		if report.get("roaming_creatures") is Array:
			report.roaming_creatures = report.roaming_creatures.filter(func(uid: int) -> bool: return not removed.has(uid))
		if report.get("zone_gates") is Array:
			report.zone_gates = report.zone_gates.filter(func(uid: int) -> bool: return not removed.has(uid))
		for prize: int in _reward_guards.keys():
			if removed.has(int(_reward_guards[prize])):
				_reward_guards.erase(prize)
				_gated_prizes.erase(prize)
	return true

## Version 13: a diagonal step between two cells blocked by objects or
## impassable ground. The game allows it, but among dense props it reads as
## walking through a wall, so the generator does not count it as a way in.
## A road drawn across the corner shows the way and still counts.
func _corner_gap(grid: ELAdventureGrid, at: Vector2i, next: Vector2i) -> bool:
	if not _strict_corners or at.x == next.x or at.y == next.y: return false
	if _map.roads[_index(at)] != 0 and _map.roads[_index(next)] != 0: return false
	return _corner_blocked(grid, Vector2i(next.x, at.y)) and _corner_blocked(grid, Vector2i(at.x, next.y))

func _corner_blocked(grid: ELAdventureGrid, cell: Vector2i) -> bool:
	var index := _index(cell)
	return grid.blockers[index] > 0 or (grid.land.is_point_solid(cell) and grid.actor_blockers[index] == 0)

## Version 13: open land that the woods leave reachable only through a
## diagonal gap between two objects. Remove the smaller generated prop at
## each such gap until every pocket has a visible way in.
func _open_corner_gaps(first_decoration: int, cliff_ids: Vector2i) -> bool:
	_strict_corners = true
	var opened := 0
	for round in 32:
		var objects := _navigation_objects(false)
		var grid := _layout_grid()
		if not grid.build(_map, objects):
			error = grid.error
			return false
		var owner := {}
		var area := {}
		for id: int in objects:
			var item: Dictionary = objects[id]
			var permanent_id := int(item.permanent_id)
			if item.group != "terrain_objects" or not (permanent_id >= first_decoration or (permanent_id >= cliff_ids.x and permanent_id < cliff_ids.y)): continue
			var cells: Array = grid.footprints.get(id, {}).get("cells", [])
			area[permanent_id] = cells.size()
			for cell: Vector2i in cells:
				var point := cell + Vector2i(item.x, item.y)
				if grid.contains(point): owner[_index(point)] = permanent_id
		var first := Vector2i(_starts[0].x, _starts[0].y)
		var reached := PackedByteArray()
		reached.resize(_map.width * _map.height)
		reached[_index(first)] = 1
		var queue: Array[Vector2i] = [first]
		var head := 0
		while head < queue.size():
			var at := queue[head]
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if not grid.contains(next) or reached[_index(next)] != 0 or grid.land.is_point_solid(next): continue
				if config.naval and not ELFirstNaval.connected(grid, at, next, true, true): continue
				if _corner_gap(grid, at, next): continue
				reached[_index(next)] = 1
				queue.append(next)
		var removed := {}
		for at: Vector2i in queue:
			if config.naval and _sea_cell(at): continue
			for delta: Vector2i in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var next := at + delta
				if not grid.contains(next) or reached[_index(next)] != 0 or grid.land.is_point_solid(next): continue
				if config.naval and _sea_cell(next): continue
				if not _corner_gap(grid, at, next): continue
				var a: int = owner.get(_index(Vector2i(next.x, at.y)), -1)
				var b: int = owner.get(_index(Vector2i(at.x, next.y)), -1)
				if (a < 0 and b < 0) or removed.has(a) or removed.has(b): continue
				removed[a if b < 0 or (a >= 0 and int(area[a]) <= int(area[b])) else b] = true
		if removed.is_empty(): break
		opened += removed.size()
		_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not removed.has(int(item.permanent_id)))
	var sealed := _seal_corner_pockets(first_decoration, cliff_ids)
	_strict_corners = false
	report.opened_corner_gaps = opened
	report.sealed_corner_pockets = sealed
	# Recount the joined ground with the freed cells.
	return (opened == 0 and sealed == 0) or _reconnect_landscape(first_decoration, cliff_ids)

## Version 13: open ground whose only way in is a diagonal gap between two
## fixed objects or impassable ground, such as a site beside a lake. It
## reads as a sealed pocket. A small empty one is filled with single-tile
## props; a larger one, or one holding anything, gets a visible way in
## through the generated props nearest the reached ground. Returns the
## number of cells filled or opened.
func _seal_corner_pockets(first_decoration: int, cliff_ids: Vector2i) -> int:
	var objects := _navigation_objects(false)
	var grid := _layout_grid()
	if not grid.build(_map, objects): return 0
	var actors := {}
	var owner := {}
	for id: int in objects:
		var item: Dictionary = objects[id]
		var permanent_id := int(item.permanent_id)
		if item.group != "terrain_objects" or not (permanent_id >= first_decoration or (permanent_id >= cliff_ids.x and permanent_id < cliff_ids.y)): continue
		for cell: Vector2i in grid.footprints.get(id, {}).get("cells", []):
			var point := cell + Vector2i(item.x, item.y)
			if grid.contains(point): owner[_index(point)] = permanent_id
	for item: Dictionary in _map.objects:
		if item.group in ["heroes", "np_heroes"]: actors[Vector2i(item.x, item.y)] = true
	# Reached through visible ways, and through any step the game allows.
	var strict := PackedByteArray()
	var loose := PackedByteArray()
	strict.resize(_map.width * _map.height)
	loose.resize(strict.size())
	for pass_index in 2:
		var seen := strict if pass_index == 0 else loose
		_strict_corners = pass_index == 0
		var queue: Array[Vector2i] = []
		for start: Dictionary in _starts:
			var origin := Vector2i(start.x, start.y)
			if seen[_index(origin)] == 0:
				seen[_index(origin)] = 1
				queue.append(origin)
		var head := 0
		while head < queue.size():
			var at := queue[head]
			head += 1
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if not grid.contains(next) or seen[_index(next)] != 0 or grid.land.is_point_solid(next): continue
				if config.naval and not ELFirstNaval.connected(grid, at, next, true, true): continue
				if _corner_gap(grid, at, next): continue
				seen[_index(next)] = 1
				queue.append(next)
	_strict_corners = true
	var fillers := _single_fillers()
	var grouped := PackedByteArray()
	grouped.resize(strict.size())
	var filled := 0
	for index in strict.size():
		if loose[index] == 0 or strict[index] != 0 or grouped[index] != 0: continue
		var pocket: Array[Vector2i] = [Vector2i(index % _map.width, index / _map.width)]
		grouped[index] = 1
		var head := 0
		var occupied := false
		while head < pocket.size():
			var at := pocket[head]
			head += 1
			occupied = occupied or actors.has(at) or _occupied[_index(at)] != 0
			# A shortcut to a mine can look like an empty pocket when
			# its ends meet the woods diagonally. Open it like a site.
			if _valued() and not _home_ways.is_empty() and _home_ways[_index(at)] != 0: occupied = true
			for delta: Vector2i in ELInterception.DIRECTIONS:
				var next := at + delta
				if not grid.contains(next): continue
				var offset := _index(next)
				if loose[offset] == 0 or strict[offset] != 0 or grouped[offset] != 0: continue
				grouped[offset] = 1
				pocket.append(next)
		if occupied or pocket.size() > 12:
			# Straight steps through the generated props to reached ground,
			# fewest props first.
			var cost := PackedInt32Array()
			cost.resize(strict.size())
			cost.fill(0x7fffffff)
			var back := PackedInt32Array()
			back.resize(strict.size())
			back.fill(-1)
			var frontier: Array[Vector2i] = []
			for at: Vector2i in pocket:
				cost[_index(at)] = 0
				frontier.append(at)
			var goal := -1
			while not frontier.is_empty() and goal < 0:
				var best := 0
				for i in frontier.size():
					if cost[_index(frontier[i])] < cost[_index(frontier[best])]: best = i
				var at: Vector2i = frontier[best]
				frontier[best] = frontier[-1]
				frontier.pop_back()
				for delta: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var next := at + delta
					if not grid.contains(next): continue
					var offset := _index(next)
					var free: bool = not grid.land.is_point_solid(next) and not (config.naval and _sea_cell(next))
					if not free and not owner.has(offset): continue
					var step := cost[_index(at)] + (0 if free else 1)
					if step >= cost[offset]: continue
					cost[offset] = step
					back[offset] = _index(at)
					if free and strict[offset] != 0:
						goal = offset
						break
					frontier.append(next)
			if goal < 0: continue
			var removed := {}
			while goal >= 0:
				if owner.has(goal): removed[owner[goal]] = true
				goal = back[goal]
			_map.objects = _map.objects.filter(func(item: Dictionary) -> bool: return not removed.has(int(item.permanent_id)))
			for id: int in removed.keys():
				for offset: int in owner.keys():
					if owner[offset] == id: owner.erase(offset)
			filled += removed.size()
			continue
		for at: Vector2i in pocket:
			if (config.naval and _sea_cell(at)) or _map.roads[_index(at)] != 0: continue
			var choices: Array = fillers.get(_cell_ground(at), [])
			if choices.is_empty(): choices = fillers.get(_colors[_owner(at)], [])
			if choices.is_empty(): continue
			var entry: Dictionary = choices[_next(choices.size())]
			_place("terrain_objects", entry.name, at, entry.row, 0, "", [], {}, _next(4) * 4)
			filled += 1
	return filled

func _widen_land_connection(at: Vector2i) -> void:
	for y in range(at.y, at.y + 2):
		for x in range(at.x, at.x + 2):
			if int(_profile.terrain_tiles.types.get(_map.tile(x, y), {}).get("movement", -1)) >= 0: continue
			_map.terrain[y * (_map.width + 1) + x] = _ground(Vector2i(x, y), true)

func _add_repair_landing(land: Vector2i, water: Vector2i) -> void:
	_register_port(land, water, _region_at(land), 0)

func _check_access(protect_routes := false, enforce_daily := false) -> bool:
	var objects := _navigation_objects()
	var grid := _layout_grid()
	if not grid.build(_map, objects):
		error = "Generated map navigation could not be built: " + grid.error
		return false
	# One eight-neighbour flood uses precisely the built grid's solid cells
	# and diagonal policy, avoiding thousands of individual A* approaches.
	var first := Vector2i(_starts[0].x, _starts[0].y)
	var reached := PackedByteArray()
	reached.resize(_map.width * _map.height)
	var previous := PackedInt32Array()
	if protect_routes:
		previous.resize(reached.size())
		previous.fill(-2)
		previous[first.y * _map.width + first.x] = -1
	var queue: Array[Vector2i] = [first]
	reached[first.y * _map.width + first.x] = 1
	var head := 0
	# Keep the original row order when choosing among equally short
	# routes. Route reservations are part of the seeded layout.
	const NEIGHBORS := [Vector2i(-1, -1), Vector2i.UP, Vector2i(1, -1), Vector2i.LEFT,
			Vector2i.RIGHT, Vector2i(-1, 1), Vector2i.DOWN, Vector2i(1, 1)]
	var width := _map.width
	var height := _map.height
	var naval: bool = config.naval
	while head < queue.size():
		var at := queue[head]
		var current := at.y * width + at.x
		head += 1
		for delta: Vector2i in NEIGHBORS:
			var next := at + delta
			if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height: continue
			var offset := next.y * width + next.x
			if reached[offset] != 0 or grid.land.is_point_solid(next): continue
			# Cardinal moves within one medium are always connected.
			if naval and (grid.naval_water[current] != grid.naval_water[offset] or (delta.x != 0 and delta.y != 0)):
				if not ELFirstNaval.connected(grid, at, next, true, true): continue
			if _strict_corners and _corner_gap(grid, at, next): continue
			reached[offset] = 1
			if protect_routes: previous[offset] = current
			queue.append(next)
	var targets: Array[int] = _important.duplicate()
	var optional := {}
	if _site_mode == 1:
		_open_sites.clear()
		for id: int in objects:
			if not objects[id].group in ["terrain_objects", "np_heroes", "heroes"] and not id in targets:
				optional[id] = true
				targets.append(id)
	elif _site_mode == 2:
		for id: int in _open_sites:
			if objects.has(id) and not id in targets: targets.append(id)
	var opening := {}
	for start: Dictionary in _starts:
		targets.append(int(start.castle_id))
		targets.append(int(start.hero_id))
		if not _guard_safe.is_empty():
			for id: int in (_opening_targets(start) if _valued() else start.sites + start.rewards): opening[id] = true
			if config.version >= GUARD_POSTS_VERSION and start.has("opening_lair") and not _valued(): opening[start.opening_lair] = true
	for id: int in targets:
		var item: Dictionary = objects[id]
		var safe: bool = not _guard_safe.is_empty() and (id in opening or item.group in ["buildings", "heroes", "forts"])
		var size: Vector2i = grid.footprints.get(id, {}).get("size", Vector2i.ONE)
		var approach := -1
		var distance := INF
		for y in range(-1, size.y + 1):
			for x in range(-1, size.x + 1):
				if x >= 0 and x < size.x and y >= 0 and y < size.y: continue
				var point := Vector2i(item.x + x, item.y + y)
				if not grid.contains(point): continue
				var offset := point.y * _map.width + point.x
				if reached[offset] == 0 or (config.naval and _sea_cell(point)): continue
				if protect_routes and safe: _guard_safe[offset] = 1
				var cost := first.distance_squared_to(point)
				if cost < distance:
					distance = cost
					approach = offset
		if _site_mode == 1:
			# Recording only: the strategic targets are checked anyway.
			if approach >= 0 and optional.has(id): _open_sites.append(id)
			continue
		if approach < 0:
			error = "Generated map contains an unreachable %s (%d). Try a different seed." % [str(item.group), id]
			_unreached = Vector2i(item.x, item.y)
			_unreached_id = id
			_last_reached = reached
			return false
		if protect_routes: _protect_route(approach, previous, safe)
	# A ferry to another shore must not hide a blocked path to a home's
	# own supplies, mines or second ether source.
	if config.naval and _site_mode != 1 and _valued():
		for start: Dictionary in _starts:
			var land := _land_reach(grid, Vector2i(start.x, start.y))
			if _zone_fights.is_empty() and not _two_harbors(land):
				# A ferry can reach a landing that the woods cut off
				# from home. Reopen just that walk, like a home mine.
				for port: Dictionary in _ports:
					if int(port.owner) != int(start.player): continue
					var dock := Vector2i(port.land[0], port.land[1])
					if land[_index(dock)] != 0: continue
					_unreached = dock
					_unreached_id = -1
					_last_reached = land
					break
				error = "Player %d cannot walk to two harbors." % int(start.player)
				return false
			for id: int in start.sites + start.get("rewards", []) + start.get("frontier_sites", []):
				if not objects.has(id): continue
				var item: Dictionary = objects[id]
				var body := Rect2i(Vector2i(item.x, item.y), grid.footprints.get(id, {}).get("size", Vector2i.ONE))
				var near := false
				for y in range(body.position.y - 1, body.end.y + 1):
					for x in range(body.position.x - 1, body.end.x + 1):
						var point := Vector2i(x, y)
						if grid.contains(point) and not body.has_point(point) and land[_index(point)] != 0: near = true
				if near: continue
				error = "A home site (%d) is reached only by ship. Try a different seed." % id
				_unreached = Vector2i(item.x, item.y)
				_unreached_id = id
				_last_reached = land
				return false
	if config.naval:
		for port: Dictionary in _ports:
			for key: String in ["land", "water"]:
				var point := Vector2i(port[key][0], port[key][1])
				var offset := point.y * _map.width + point.x
				if reached[offset] == 0:
					error = "A harbor is disconnected from the playable travel network."
					return false
				if protect_routes: _protect_route(offset, previous, not _guard_safe.is_empty())
	for start: Dictionary in _starts: start.reachable_sites = _important.size()
	if protect_routes and config.version >= LANDSCAPE_VERSION:
		_exploration_access = previous
		_trail_stale = true
	if not protect_routes and not _gated_prizes.is_empty(): _verify_gated_prizes(grid, objects, reached)
	report.reachable = true
	report.reachable_cells = queue.size()
	return not enforce_daily or _fill_daily_gaps(grid, objects, reached)

## A harbor on a cut-off headland can be reached from the sea
## but cannot serve as a second way out of the homeland.
func _two_harbors(land: PackedByteArray) -> bool:
	var count := 0
	for port: Dictionary in _ports:
		if land[int(port.land[1]) * _map.width + int(port.land[0])] != 0:
			count += 1
			if count == 2: return true
	return false

## Version 18: the land a castle walks to without a ship.
func _land_reach(grid: ELAdventureGrid, from: Vector2i, held := PackedByteArray()) -> PackedByteArray:
	var reached := PackedByteArray()
	reached.resize(_map.width * _map.height)
	reached[_index(from)] = 1
	var queue: Array[Vector2i] = [from]
	var head := 0
	var width := _map.width
	var height := _map.height
	while head < queue.size():
		var at := queue[head]
		head += 1
		# Naval diagonals require both side cells to be open land. They
		# cannot add a destination to this reachability-only flood.
		for delta: Vector2i in CARDINAL:
			var next := at + delta
			if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height: continue
			var index := next.y * width + next.x
			if reached[index] != 0 or grid.naval_water[index] != 0: continue
			if not held.is_empty() and held[index] != 0: continue
			# When checking the walk after the gates, their defeated
			# guards no longer occupy the path. Other zones stay closed.
			if grid.land.is_point_solid(next):
				if held.is_empty() or grid.actor_blockers[index] == 0 or grid.passability(next, false, false) < 0: continue
			reached[index] = 1
			queue.append(next)
	return reached

func _verify_gated_prizes(grid: ELAdventureGrid, objects: Dictionary, reached: PackedByteArray) -> void:
	for id: int in _gated_prizes.keys():
		var prize: Dictionary = objects[id]
		var guard: Dictionary = objects[_gated_prizes[id]]
		var body := Rect2i(Vector2i(prize.x, prize.y), grid.footprints[id].size)
		var zone := ELInterception.flood(grid, Vector2i(guard.x, guard.y), 2)
		var reach := false
		var shortcut := false
		var ring := body.grow(1)
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				var at := Vector2i(x, y)
				if body.has_point(at) or not grid.contains(at) or grid.passability(at) < 1: continue
				var offset := y * _map.width + x
				if grid.naval and grid.naval_water[offset] != 0: continue
				shortcut = shortcut or at not in zone
				reach = reach or reached[offset] != 0
		if shortcut or not reach: _gated_prizes.erase(id)

func _fill_daily_gaps(grid: ELAdventureGrid, objects: Dictionary, reached: PackedByteArray) -> bool:
	var day := 100000
	for start: Dictionary in _starts:
		var hero: Dictionary = objects[start.hero_id].duplicate()
		var name: String = hero.name
		day = mini(day, int(_profile.table("HeroTemplates")[name].Sight))
		# Include the tile beneath each starting hero in the survey.
		reached[hero.y * _map.width + hero.x] = 1
		hero.placed = false
		grid.update_actor(hero)
	var coverage := DailyCoverage.new()
	var budget := day + day / 2 if config.version >= GUARDED_PRIZES_VERSION else day
	coverage.build(_map, grid, objects, reached, budget, config.version >= GUARDED_PRIZES_VERSION)
	var cache_models: Array[String] = []
	for name: String in _keys(_catalog.cuts):
		if ELAdventureGrid.footprint(_catalog.cuts[name], 0).size == Vector2i.ONE: cache_models.append(name)
	var added := 0
	for index in coverage.distance.size():
		if coverage.costs[index] < 1 or coverage.distance[index] <= budget: continue
		if cache_models.is_empty():
			error = "The installed map objects have no small resource cache for a remote land area."
			return false
		var gap := Vector2i(index % _map.width, index / _map.width)
		var pos := gap
		var score := -INF
		for direction: Vector2i in [Vector2i.ZERO] + ELFirstNaval.DIRECTIONS:
			var at := gap + direction
			if not _inside(at): continue
			var offset := at.y * _map.width + at.x
			if coverage.costs[offset] < 1: continue
			# Version 18: no cache in a castle's clear approach.
			if not _approach.is_empty() and _approach[offset] != 0: continue
			var value := _hash(at.x, at.y, 5521) - float(_occupied[offset]) * 4.0 - float(_map.roads[offset] != 0) * 2.0
			if value <= score: continue
			score = value
			pos = at
		var name := cache_models[_next(cache_models.size())]
		var resource: String = ["Root", "Lotus", "Stone"][_next(3)]
		var amount := 3 if config.resources == "scarce" else (8 if config.resources == "rich" else 5)
		if _valued():
			var model := _pile_model(resource, amount)
			if model in cache_models: name = model
		var nodes := [_node("resources", {}, "", [_node("resource", {"type": resource, "amount": str(amount)})])]
		var cache := _place("resource_cuts", name, pos, _catalog.cuts[name], 0, "", nodes, {"trail_cache": "1"})
		coverage.add_cache(cache)
		if coverage.distance[index] > budget:
			error = "A resource cache could not cover the route from %s." % str(gap)
			return false
		added += 1
	report.daily_travel_ap = day
	if config.version >= GUARDED_PRIZES_VERSION: report.wilderness_travel_ap = budget
	report.daily_caches = added
	return true

func _protect_route(offset: int, previous: PackedInt32Array, guard_safe := false) -> void:
	while offset >= 0:
		_corridor[offset] = 1
		if not _scenery_paths.is_empty(): _scenery_paths[offset] = 1
		if guard_safe: _guard_safe[offset] = 1
		var parent := previous[offset]
		if config.naval and parent >= 0:
			# A naval diagonal requires both orthogonal neighbors to stay clear.
			var x := offset % _map.width
			var y := offset / _map.width
			var parent_x := parent % _map.width
			var parent_y := parent / _map.width
			if x != parent_x and y != parent_y:
				_corridor[y * _map.width + parent_x] = 1
				_corridor[parent_y * _map.width + x] = 1
				if not _scenery_paths.is_empty():
					_scenery_paths[y * _map.width + parent_x] = 1
					_scenery_paths[parent_y * _map.width + x] = 1
				if guard_safe:
					_guard_safe[y * _map.width + parent_x] = 1
					_guard_safe[parent_y * _map.width + x] = 1
		offset = parent
