class_name ELAllodsCampaignScenery
extends RefCounted
## Buildings, ruins and props of Evil Islands as scenery of the second game's
## adventure map. A layout names them "ei:<name>"; `register` adds their rows
## to a profile's TerrObj table and `load_art` builds the figures and skins of
## the names a map uses out of the player's own figures.res and textures.res.
##
## Terrain objects of the original have no scale of their own, so size,
## facing, body shape and part offsets are baked into the vertices here. The
## result lands in the profile's model and texture caches, where the map's
## builder, the path tracer and the shadows find it like any original object.
##
## The carpet, the light of an open gate, the heap of earth and the Synthets'
## hoop are made here (`_weave`, `_glow`, `_heap`, `_ring`): the archives have none.
##
## PROPS: name -> [model, skin, visible parts ("" = all), width, depth, options]
## Width and depth are map cells with the facing mr=0; the front looks south,
## towards the standing camera. A figure is centred on its cells and scaled to
## `fill` of them (0.94), unless an option says otherwise:
##   scale   units per metre instead of fitting the cells (a cell is 2 units)
##   tall    stretches the height; long houses on few cells would look squat
##   turn    degrees about the vertical before fitting
##   lay     true: a standing figure is laid on its back
##   tilt    degrees about the west-east line: 90 stands a flat slab upright,
##           its upper face to the south
##   look    body shape (strength, bulk, height), 0.5 each by default
##   lift    units up (a negative value sinks the figure)
##   rest    true: the lowest vertex stands on the ground
##   floor   metres up in the figure: the surface heroes walk on. The figure is
##           sunk until that surface is level with the ground (FLOOR)
##   trim    metres from the middle: what sticks out farther below the
##           surface of `floor` is left out. Brackets of a platform that lies in
##           the ground would look like holes around it
##   open    cells a hero may cross: "all", or [[x, y], ...] at mr=0
##   plant   sways in the wind, casts a foliage shadow
##   fire    [particle file, height] of a looping flame, in units
##   light   [height, radius in cells, red, green, blue]
##   lid     [parts, degrees, metres, offset]: the parts swung open about their back
##           edge, moved that much down and to the front, and laid aside
##   back    [side, u, v, u, v]: the figure is a shell, open to the north (-1) or
##           south (1); stone from that patch of its skin closes it, for a player
##           who turns the camera. A sixth number is the share of the height
##           it reaches, for a roof with spikes. Its faces are doubled as well
##   cap     [u, v, u, v]: every open end, such as that of a cut trunk or a
##           gate meant to stand between rocks, is closed with that patch
##   double  true: faces show from both sides, for thin bowls and cups
##   title   text key: a layout's "buildings" may use the prop as an object
##           that a script lets the hero use
const PREFIX := "ei:"
const CELL := 2.0
const FILL := 0.94
const CAMP_FIRE := ["CombatArenas/DungeonFire1.pfx", 0.25]
const WARM := [1.6, 9.0, 255, 150, 70]
const TORCH := [2.2, 7.0, 255, 160, 80]
const BLUE := [1.8, 9.0, 70, 150, 255]
const GREEN := [1.0, 6.5, 70, 230, 110]
## Skins with a grass skirt.
const GRASSY := ["fence03", "well00", "cellar00", "tree02", "cave01", "ruins00"]
## The names of the skins made here; "alpha32" makes the figure code blend it.
const WOVEN := "woven"
const PORTAL := "portal_alpha32"
const SOIL := "soil"
## The lit plate of Joon with its ring turned from blue to red.
const RED_PLATE := "brokenplate00 red"
## Skins that a big figure stretches until their blocks show.
## The number is how much of a skin's own size is kept: less washes more of the
## blocks out, but carvings with them.
const COARSE := {"teleport00": 1.0, "brokenplate00": 0.7, "brokenplate01": 0.8, RED_PLATE: 0.7}
const ADD_ON: Array[String] = ["Allods-D12", "Allods-D13", "Allods-D14"]
## Figures a map shows larger than the game does, on the map and in a battle:
## new Shapes row -> [row it is made from, times on the map, times in battle].
const GREAT := {"Allods-IC03-Great": ["Allods-IC03", 1.55, 2.3]}
## Radius of the Synthets' hoop, in units.
const RING := 3.0
## Its middle stands this much higher than its radius.
const RING_RISE := 0.45
## Figures on the map stand on the ground, so a slab, bridge or floor they
## walk on lies in it, with only this much above.
const FLOOR := 0.05
const PROPS := {
	# Gipath
	"gipath_hut1": ["stbuho7", "humanhouse01", "", 3, 3, {"tall": 1.35}],
	"gipath_hut2": ["stbuho7", "humanhouse02", "", 3, 3, {"tall": 1.35}],
	"gipath_hut3": ["stbuho7", "humanhouse03", "", 3, 3, {"tall": 1.35}],
	"gipath_hut4": ["stbuho7", "humanhouse04", "", 3, 3, {"tall": 1.35}],
	"gipath_hut5": ["stbuho7", "humanhouse05", "", 3, 3, {"tall": 1.35}],
	"gipath_hut6": ["stbuho7", "humanhouse06", "", 3, 3, {"tall": 1.35}],
	"gipath_manor": ["stbuho6", "masterhouse00", "", 4, 4, {"tall": 1.1}],
	"gipath_smithy": ["stbuho5", "bigshop01", "", 3, 4, {"tall": 1.25}],
	"gipath_gate": ["stga1", "gate00", "", 4, 2, {"open": [[1, 0], [2, 0], [1, 1], [2, 1]]}],
	"gipath_fence": ["stwali1", "fence00", "", 1, 1, {"fill": 1.05, "tall": 1.5}],
	"gipath_palisade": ["stwame1", "fence03", "", 2, 1, {"fill": 1.03, "tall": 0.62}],
	"well": ["stwe3", "well00", "", 1, 1, {"scale": 1.0, "tall": 1.9}],
	"hide_rack": ["stst4", "skin00", "", 1, 1, {}],
	"hide_rack_big": ["stst14", "bigshop01", "", 2, 1, {}],
	"cellar": ["stst16", "cellar00", "", 2, 2, {"back": [-1, 0.05, 0.3, 0.45, 0.5]}],
	"campfire": ["stto5", "campfire00", "", 1, 1, {"scale": 1.0, "fire": CAMP_FIRE, "light": WARM}],
	"bonfire": ["stto8", "torchbase00", "", 1, 1, {"scale": 1.3, "fire": CAMP_FIRE, "light": WARM}],
	"kettle": ["stst80", "kanianfurniture00", "", 1, 1, {"scale": 0.85, "fire": CAMP_FIRE, "light": WARM}],
	"torch_staff": ["stto6", "torchbase00", "", 1, 1, {"scale": 1.6}],
	"training_dummy": ["stst155", "dummy00", "", 1, 1, {"scale": 1.35}],
	"signpost1": ["stst146", "bridge00", "", 1, 1, {"scale": 1.5}],
	"signpost2": ["stst147", "bridge00", "", 1, 1, {"scale": 1.5}],
	"signpost3": ["stst149", "bridge00", "", 1, 1, {"scale": 1.5}],
	"crate": ["stst82", "moneysack00", "", 1, 1, {"scale": 1.05, "rest": true}],
	"barrel": ["stst83", "moneysack00", "", 1, 1, {"scale": 1.2, "rest": true}],
	"sack": ["stst56", "moneysack00", "sack", 1, 1, {"scale": 3.2, "rest": true}],
	"chest": ["stst43", "kanianarc00", "", 1, 1, {"scale": 1.7, "rest": true}],
	"cart": ["stst125", "cart00", "", 2, 1, {"fill": 1.0}],
	"wagon": ["stst44", "mine00", "", 2, 1, {"fill": 1.0}],
	"wheel": ["stst45", "mine00", "", 1, 1, {"scale": 1.5, "rest": true}],
	"barrow": ["stst42", "mine00", "", 1, 1, {"fill": 0.9}],
	"bench": ["stst79", "kanianfurniture00", "", 2, 1, {"fill": 0.8}],
	"table": ["stst99", "runnerstent00", "", 1, 1, {}],
	"basket_red": ["stst157", "basket00", "", 1, 1, {"scale": 2.0, "rest": true}],
	"basket_orange": ["stst157", "basket01", "", 1, 1, {"scale": 2.0, "rest": true}],
	"basket_yellow": ["stst157", "basket02", "", 1, 1, {"scale": 2.0, "rest": true}],
	"ore_basket": ["stst30", "minedetails00", "basket00 minedetails00", 1, 1, {"scale": 1.2, "rest": true}],
	"jug1": ["stst156", "jug00", "", 1, 1, {"scale": 1.4, "rest": true}],
	"jug2": ["stst156", "jug01", "", 1, 1, {"scale": 1.4, "rest": true}],
	"jug3": ["stst156", "jug03", "", 1, 1, {"scale": 1.4, "rest": true}],
	"cow_skull": ["stst36", "bridge00", "", 1, 1, {"scale": 2.0, "rest": true}],
	"bones": ["stst19", "skeleton00", "", 1, 1, {"scale": 1.4, "lay": true, "rest": true, "open": "all"}],
	"wood_bridge": ["stbr1", "bridge00", "base0 base1", 3, 5, {"open": [[1, 0], [1, 1], [1, 2], [1, 3], [1, 4]], "floor": -0.01, "fill": 1.0}],
	# Trees and other growth of the three islands
	"oak": ["nafltr56", "tree02", "", 2, 2, {"scale": 0.8, "plant": true}],
	"ash_tree": ["nafltr57", "tree02", "", 2, 2, {"scale": 0.8, "plant": true}],
	"fir": ["nafltr59", "tree02", "", 1, 1, {"scale": 1.2, "plant": true}],
	"fir_big": ["nafltr59", "tree02", "", 2, 2, {"scale": 1.5, "plant": true}],
	"old_oak": ["nafltr76", "tree02", "", 3, 3, {"scale": 1.0, "plant": true, "open": [[0, 0], [1, 0], [2, 0], [0, 1], [2, 1]]}],
	"hollow_tree": ["nafltr75", "tree02", "", 2, 2, {"scale": 0.95}],
	"dead_tree1": ["nafltr68", "tree02", "", 2, 2, {"scale": 0.8, "plant": true}],
	"dead_tree2": ["nafltr69", "tree02", "", 2, 2, {"scale": 0.8, "plant": true}],
	"fern": ["naflbu17", "tree02", "", 1, 1, {"scale": 1.7, "plant": true, "open": "all"}],
	"grass_tuft": ["naflbu18", "tree02", "", 1, 1, {"scale": 1.8, "plant": true, "open": "all"}],
	"reeds": ["naflbu7", "tree02", "", 1, 1, {"scale": 1.0, "plant": true}],
	"rushes": ["naflbu8", "tree02", "", 1, 1, {"scale": 1.3, "plant": true}],
	"stump_big": ["nafltr21", "tree02", "", 1, 1, {"fill": 0.7}],
	"stump": ["nafltr22", "tree02", "", 1, 1, {"scale": 1.0}],
	"stump_flat": ["nafltr23", "tree02", "", 1, 1, {"scale": 0.7}],
	"log": ["nafltr70", "tree02", "", 2, 1, {"rest": true}],
	"log_split": ["nafltr20", "tree02", "", 2, 1, {"rest": true}],
	"mushroom_red": ["nafltr77", "mushroom01_1", "", 1, 1, {"scale": 2.6}],
	"mushroom_brown": ["nafltr78", "mushroom02_1", "", 1, 1, {"scale": 2.2}],
	"mushroom_blue": ["nafltr77", "mushroom01_2", "", 1, 1, {"scale": 2.6, "light": [0.9, 4.5, 60, 190, 230]}],
	"mushroom_blue_wide": ["nafltr78", "mushroom02_2", "", 1, 1, {"scale": 1.9, "light": [0.9, 4.5, 60, 190, 230]}],
	"snow_fir": ["nafltr59", "tree03", "", 1, 1, {"scale": 1.2, "plant": true}],
	"snow_oak": ["nafltr56", "tree03", "", 2, 2, {"scale": 0.8, "plant": true}],
	"palm": ["nafltr73", "tree04", "", 1, 1, {"scale": 0.8, "plant": true}],
	"palm_low": ["nafltr82", "tree04", "", 1, 1, {"scale": 1.0, "plant": true}],
	"cactus": ["nafltr71", "tree04", "", 1, 1, {"scale": 0.7}],
	"dry_bush": ["naflbu13", "tree04", "", 1, 1, {"plant": true}],
	# The Joon
	"joon_portal": ["stbuho40", "teleport00", "", 5, 5, {"open": [[1, 0], [2, 0], [3, 0], [2, 1], [2, 2], [2, 3], [1, 4], [2, 4], [3, 4]], "floor": 3.25, "trim": 9.2, "light": [3.5, 11.0, 70, 150, 255]}],
	"joon_pad": ["stbuho67", "teleportsmall00", "", 2, 2, {"open": "all", "floor": 0.65, "light": [1.0, 7.0, 90, 160, 255]}],
	"joon_gate": ["stga2", "dgungate00", "", 3, 2, {"back": [-1, 0.05, 0.03, 0.6, 0.2]}],
	"joon_temple": ["stga4", "dgungate00", "", 4, 3, {}],
	"joon_colossus": ["stst001", "dgunface01", "", 4, 4, {"fill": 0.98, "back": [-1, 0.57, 0.82, 0.84, 0.97]}],
	"joon_face": ["stst002", "dgunface02", "", 2, 2, {"fill": 1.05, "back": [-1, 0.48, 0.42, 0.84, 0.64]}],
	"joon_face_broken": ["stst123", "dgunface02", "", 2, 2, {"fill": 1.1, "back": [1, 0.48, 0.42, 0.84, 0.64]}],
	"joon_bird": ["stst1", "dgunbird00", "", 2, 1, {"scale": 0.95}],
	"joon_bird_idol": ["stst2", "dgunbird01", "", 1, 1, {"scale": 0.95, "light": BLUE}],
	"joon_dragon": ["stst12", "dgundragon00", "", 2, 2, {}],
	"joon_dragon_fallen": ["stst121", "dgundragon00", "", 3, 3, {"fill": 0.9, "open": [[0, 0], [2, 0]]}],
	"joon_column": ["stst21", "dguntorchruins01", "", 1, 1, {"tall": 1.25}],
	"joon_column_dark": ["stst21", "dguntorch00", "", 1, 1, {"tall": 1.25}],
	"joon_column_broken": ["stst22", "dguntorchruins01", "", 1, 1, {}],
	"joon_colonnade": ["stst23", "dguntorchruins01", "", 4, 1, {"fill": 1.0}],
	"joon_colonnade_broken": ["stst24", "dguntorchruins01", "", 4, 1, {"fill": 1.0}],
	"joon_wall": ["stst25", "dguntorchruins01", "dguncoloumnparts00", 3, 1, {"fill": 1.0}],
	"joon_block": ["stst25", "dguntorchruins01", "broken00", 1, 1, {"scale": 1.3, "rest": true}],
	"flat_stone": ["stst108", "brokenplate01", "base", 1, 1, {"fill": 1.1, "open": "all", "floor": 0.39}],
	"joon_post": ["stst25", "dguntorchruins01", "solid00", 1, 1, {"scale": 1.2, "rest": true}],
	"joon_torch": ["stto1", "dguntorch00", "", 1, 1, {"scale": 0.95, "fire": ["CombatArenas/DungeonFire1.pfx", 2.9], "light": [3.2, 9.0, 255, 170, 90]}],
	"joon_rubble": ["stst9", "dguntorchruins01", "", 2, 2, {}],
	"joon_rubble_wide": ["stst13", "columnruins01", "", 4, 3, {"open": "all", "fill": 0.85}],
	"joon_aquarium": ["stst3", "dgunakvarium00", "", 1, 1, {"scale": 1.0, "rest": true, "light": BLUE}],
	"joon_plate": ["stst139", "brokenplate00", "", 3, 3, {"open": "all", "floor": 0.39, "light": [0.6, 8.0, 90, 170, 255]}],
	"joon_plate_dark": ["stst108", "brokenplate01", "base", 3, 3, {"open": "all", "floor": 0.39}],
	"joon_seal": ["stst139", "brokenplate00", "", 5, 2, {"tilt": 80, "scale": 1.55, "rest": true, "lift": -0.5, "title": "AL_B_SEAL", "back": [-1, 0.05, 0.3, 0.55, 0.39]}],
	"joon_seal_red": ["stst139", RED_PLATE, "", 5, 2, {"tilt": 80, "scale": 1.55, "rest": true, "lift": -0.5, "title": "AL_B_SEAL", "back": [-1, 0.05, 0.3, 0.55, 0.39]}],
	"joon_door_seal": ["stst139", "brokenplate00", "", 5, 2, {"tilt": 80, "scale": 2.0, "rest": true, "lift": -0.5, "light": [2.5, 12.0, 90, 170, 255], "back": [-1, 0.05, 0.3, 0.55, 0.39]}],
	"burnt_circle": ["stst108", "brokenplate01", "", 2, 2, {"light": [0.7, 7.0, 255, 95, 35], "title": "AL_B_ASH"}],
	"joon_altar": ["stst34", "altar00", "", 1, 1, {}],
	"joon_lever": ["stsi5", "level00", "", 1, 1, {"scale": 1.4}],
	"joon_sundial": ["stst65", "sunclock00", "", 3, 3, {}],
	"joon_ruins": ["stst15", "ruins00", "", 3, 2, {}],
	"joon_fountain": ["stst28", "source00", "", 1, 1, {}],
	"joon_table": ["stst27", "crypt00", "", 2, 1, {"fill": 0.8}],
	"stone_hand": ["stst63", "kaniantower00", "", 2, 2, {}],
	"joon_pyramid": ["stbuto1", "dgunpyramid00", "", 8, 8, {"look": [1.0, 1.0, 1.0]}],
	"cave_mouth": ["stst17", "cave01", "", 3, 3, {"tall": 1.2, "turn": 90, "back": [-1, 0.15, 0.2, 0.55, 0.9]}],
	# Old stone: Ingos and the graveyards
	"stone_tower": ["stbuto2", "kaniantower00", "", 2, 2, {}],
	"stone_wall": ["stwa1", "kanianwalls00", "wall00", 2, 1, {"fill": 1.05, "tall": 0.8}],
	"stone_wall_broken": ["stwa1", "kanianwalls00", "wall00broken00", 2, 1, {"fill": 1.05, "tall": 0.8}],
	"stone_wall_breach": ["stwa1", "kanianwalls00", "wall00broken01", 2, 1, {"fill": 1.05, "tall": 0.8}],
	"stone_gate": ["stga3", "kaniangate00", "", 3, 1, {"open": [[1, 0]]}],
	"stone_arch": ["stwa3", "kanianarc00", "crownarc arccol1 arccol2", 3, 1, {"open": [[1, 0]]}],
	"stone_arch_left": ["stwa3", "kanianarc00", "crownarc arccol1", 3, 1, {"open": [[1, 0]]}],
	"stone_arch_right": ["stwa3", "kanianarc00", "crownarc arccol2", 3, 1, {"open": [[0, 0], [1, 0]]}],
	"world_gate": ["stwa3", "kanianarc00", "crownarc arccol1 arccol2", 7, 2, {"fill": 1.05, "tall": 0.85, "open": [[2, 0], [3, 0], [4, 0], [2, 1], [3, 1], [4, 1]]}],
	"great_arch": ["stwa3", "kanianarc00", "crownarc arccol1 arccol2", 5, 1, {"fill": 1.05, "open": [[1, 0], [2, 0], [3, 0]], "light": [3.0, 7.0, 70, 230, 110]}],
	"ruin_hall": ["stst50", "kanianruins00", "", 4, 3, {"fill": 1.0, "tall": 0.9}],
	"ruin_hall_open": ["stst51", "kanianruins00", "", 4, 3, {"fill": 1.0, "tall": 0.9}],
	"ruin_corner1": ["stst54", "kanianruins00", "", 2, 3, {"fill": 1.0, "open": [[1, 0], [1, 1]]}],
	"ruin_corner2": ["stst55", "kanianruins00", "", 2, 3, {"fill": 1.0, "open": [[1, 0], [1, 1]]}],
	"ruin_wall": ["stst52", "kanianruins00", "", 2, 1, {"fill": 1.0}],
	"gravestone1": ["stst46", "crypt00", "rip1", 1, 1, {"scale": 1.8}],
	"gravestone2": ["stst46", "crypt00", "rip2", 1, 1, {"scale": 1.8}],
	"grave": ["stst47", "crypt00", "", 1, 1, {"scale": 0.95}],
	"grave_post1": ["stst39", "kaniangate00", "cemcol1", 1, 1, {"scale": 0.95}],
	"grave_post2": ["stst39", "kaniangate00", "cemcol2", 1, 1, {"scale": 0.95}],
	"grave_wall": ["stwa2", "kaniangate00", "wall1", 2, 1, {"fill": 1.02}],
	"grave_wall_broken": ["stwa2", "kaniangate00", "wall2br", 2, 1, {"fill": 1.02}],
	"iron_bars": ["stst38", "kaniangate00", "bars", 1, 1, {"fill": 1.05}],
	"ingos_house1": ["stbuho25", "kanianhouse00", "", 3, 3, {"tall": 1.2}],
	"ingos_house2": ["stbuho26", "kanianhouse00", "", 3, 3, {"tall": 1.2}],
	"ingos_longhouse": ["stbuho14", "kanianhouse00", "", 5, 3, {}],
	"ingos_barrack": ["stbuho19", "kanianhouse00", "", 4, 3, {"tall": 1.1}],
	"ingos_storage": ["stbuho20", "kanianhouse00", "", 4, 3, {"tall": 1.1}],
	"ingos_witch_house": ["stbuho27", "witchhouse00", "", 3, 4, {}],
	"ingos_captain": ["stbuho29", "captainhouse00", "", 3, 4, {}],
	"ingos_governor": ["stbuho30", "govenorhouse00", "", 5, 4, {}],
	"ingos_hq": ["stbuho23", "headquaters00", "", 4, 3, {}],
	"ingos_awning": ["stbuho16", "armytent00", "", 4, 2, {}],
	"ingos_tent": ["stbuho17", "shoppertent00", "", 3, 3, {}],
	"mine_entrance": ["stbuho33", "kanianhouse00", "", 2, 3, {}],
	"mine_shed": ["stst29", "mine00", "", 1, 1, {"fill": 1.05, "turn": 180, "back": [-1, 0.03, 0.25, 0.35, 0.55]}],
	"crystal_green": ["stst48", "kanianarc00", "", 1, 1, {"scale": 1.6, "light": GREEN}],
	"crystal_blue": ["stst49", "kanianarc00", "", 1, 1, {"scale": 1.6, "light": [1.0, 6.5, 70, 190, 255]}],
	"ice_tree_dead": ["stwa7", "driadfence00", "", 1, 1, {"fill": 1.3}],
	"big_machine": ["stbuho12", "bigmachine00", "", 3, 3, {}],
	# Khadagan
	"khad_tent": ["stbuho11", "tent00", "", 3, 3, {}],
	"khad_tent_old": ["stbuho11", "tent01", "", 3, 3, {}],
	"khad_dome": ["stbuho39", "dome00", "dome fang1 fang2 fang3 fang4 pike", 3, 3, {}],
	"khad_dome_broken": ["stbuho55", "dome00", "", 3, 3, {}],
	"khad_tower_house": ["stbuho42", "hadoganhouse00", "", 2, 2, {}],
	"khad_house": ["stbuho43", "hadoganhouse00", "", 3, 2, {"tall": 1.2}],
	"khad_farm": ["stbuho49", "dekhanhouse00", "", 3, 3, {}],
	"khad_farm_broken": ["stbuho62", "dekhanhouse00", "", 3, 3, {}],
	"khad_tower_broken": ["stbuho58", "hadoganhouse00", "", 2, 2, {}],
	"khad_cage": ["stbuho48", "vivary00", "", 3, 3, {}],
	"khad_cage_broken": ["stbuho61", "vivary00", "", 3, 3, {}],
	"khad_prison": ["stbuho57", "hadoganprison00", "", 3, 3, {}],
	"khad_store": ["stbuho52", "sortir00", "", 3, 3, {}],
	"khad_gate": ["stga6", "hadogangates00", "", 3, 1, {"open": [[1, 0]], "fill": 1.02}],
	"khad_gate_broken": ["stga7", "hadogangates00", "", 3, 2, {"open": [[1, 0], [1, 1]], "fill": 1.02}],
	"khad_wall": ["stwa11", "hadoganwall00", "wall1", 2, 1, {"fill": 1.05, "turn": 90.0}],
	"khad_wall_spikes": ["stwa11", "hadoganwall00", "", 2, 1, {"fill": 1.05, "turn": 90.0}],
	"khad_wall_broken": ["stwa15", "hadoganwall00", "", 2, 1, {"fill": 1.05, "turn": 90.0}],
	"khad_fence": ["stst117", "hadoganprison00", "", 2, 1, {"fill": 1.03}],
	"khad_pillar": ["stst111", "hadogangates00", "col1", 1, 1, {"fill": 0.98}],
	"khad_pillar_broken": ["stst111", "hadogangates00", "col3", 1, 1, {"fill": 0.98}],
	"khad_statue": ["stst113", "hadoganstatues00", "", 1, 1, {"fill": 1.25}],
	"khad_warrior": ["stst131", "warriorstatue00", "", 1, 1, {"scale": 1.0}],
	"khad_well": ["stst100", "hadoganwell00", "", 2, 3, {}],
	"khad_awning": ["stbuho53", "runnerstent00", "", 4, 2, {}],
	"khad_field_tent": ["stbuho54", "runnerstent00", "", 3, 2, {"fill": 1.0}],
	"khad_forge": ["stbuho50", "runnersblacksmith00", "", 3, 2, {"light": WARM}],
	"khad_tar_oven": ["stst130", "taroven00", "", 3, 2, {"light": WARM}],
	"khad_oven": ["stst94", "hadoganchest00", "", 1, 1, {}],
	"khad_jug": ["stst93", "hadoganchest00", "", 1, 1, {"scale": 0.6}],
	"khad_chest": ["stst92", "hadoganchest00", "", 1, 1, {"scale": 0.48, "turn": 90, "title": "AL_B_CHEST"}],
	"khad_chest_open": ["stst92", "hadoganchest00", "bd topp", 1, 1, {"scale": 0.48, "turn": 90, "title": "AL_B_CHEST_OPEN", "lid": ["topp", -85, 0.22]}],
	"stocks": ["stst129", "stocks00", "", 1, 1, {"fill": 1.1}],
	"rack_wheel": ["stst97", "sortir00", "", 1, 1, {}],
	"necro_tower": ["stbuho46", "necrotower00", "", 3, 2, {"light": GREEN}],
	"necro_idol": ["stst88", "dome00", "", 1, 1, {"fill": 1.0}],
	"necro_skull": ["stst90", "dome00", "scull00 horns1", 1, 1, {"fill": 1.1, "rest": true}],
	# Orcs, goblins, ogres, lizards
	"goblin_house": ["stbuho4", "goblinhouse00", "", 2, 2, {}],
	"goblin_pit": ["stbuho9", "goblinhouse01", "", 2, 2, {}],
	"tipi": ["stbuho8", "tipy00", "", 2, 2, {"fill": 0.98}],
	"ogre_house": ["stbuho3", "ogrhouse00", "", 3, 3, {}],
	"ogre_skull_pole": ["stbuho3", "ogrhouse00", "cherep k2", 1, 1, {"scale": 0.9, "rest": true}],
	"ogre_bone": ["stst37", "ogrhouse00", "", 1, 1, {"scale": 1.7}],
	"ogre_chest": ["stst84", "ogrechest00", "", 1, 1, {"scale": 0.8, "title": "AL_B_CHEST"}],
	"ogre_chest_open": ["stst84", "ogrechest00", "bd cap", 1, 1, {"scale": 0.8, "title": "AL_B_CHEST_OPEN", "lid": ["cap", -62, 0.2, [1.45, -0.6, 0.35]]}],
	"goblin_totem": ["stst87", "goblin00", "", 1, 1, {"scale": 2.6}],
	"war_drum": ["stst142", "witchstuff00", "", 1, 1, {"scale": 1.3, "rest": true}],
	"witch_kettle": ["stst141", "witchstuff00", "", 1, 1, {"scale": 1.1, "rest": true}],
	"stake": ["stbr7", "orcbridge00", "verkol", 1, 1, {"scale": 0.42, "rest": true}],
	"stake_short": ["stst96", "sortir00", "", 1, 1, {"scale": 2.6, "rest": true}],
	"lizard_house": ["stbuho10", "lizardhouse00", "", 4, 3, {"turn": 180, "open": [[0, 0], [3, 0]], "back": [-1, 0.12, 0.72, 0.26, 0.95, 0.895]}],
	"fish_trap": ["stst32", "lizardcage00", "", 2, 1, {}],
	# Flying men and the catacombs
	"kinet_pavilion": ["stbuho56", "paneltent00", "", 2, 2, {"fill": 1.1, "tall": 1.2}],
	"earth_heap": ["", SOIL, "", 2, 2, {"form": "heap"}],
	"carpet": ["", WOVEN, "", 2, 2, {"open": "all"}],
	"synthet_ring": ["", "kaniantower00", "", 5, 1, {"form": "ring"}],
	"ring_light": ["", PORTAL, "", 5, 1, {"form": "disc", "open": "all", "light": [2.6, 12.0, 90, 255, 140]}],
	"root_huge": ["nafltr75", "tree02", "trunk crownbr", 4, 4, {"fill": 1.2, "tall": 1.15, "tilt": 180, "rest": true, "cap": [0.87, 0.3, 0.97, 0.6]}],
	"root_arm": ["nafltr75", "tree02", "trunk crownbr", 3, 2, {"scale": 0.8, "tilt": 97, "turn": 90, "rest": true, "lift": -0.9, "cap": [0.87, 0.3, 0.97, 0.6]}],
	"root_claw": ["nafltr75", "tree02", "crownbr", 2, 2, {"fill": 1.3, "tilt": 180, "rest": true, "lift": -1.5}],
	"joon_door": ["stga4", "dgungate00", "", 5, 4, {"rest": true}],
	"portal_light": ["", PORTAL, "", 5, 1, {"open": "all", "light": [1.6, 11.0, 70, 255, 120]}],
	"iron_torch": ["stto10", "cavedoor00", "", 1, 1, {"scale": 0.8, "fire": ["CombatArenas/DungeonFire1.pfx", 2.0], "light": TORCH, "double": true}],
	"iron_candelabra": ["stto11", "cavedoor00", "", 1, 1, {"scale": 0.8, "fire": ["CombatArenas/DungeonFire1.pfx", 2.4], "light": TORCH, "double": true}],
	"lava_bowl": ["stst76", "flyerfurniture00", "", 2, 2, {"fill": 0.85, "light": [1.0, 8.0, 255, 90, 40]}],
	"dark_temple": ["stbuho60", "flyertemple00", "", 7, 7, {"open": "all", "light": [2.0, 16.0, 255, 80, 40]}],
	"cave_gate": ["stst57", "cavedoor00", "", 4, 1, {"open": [[1, 0], [2, 0]], "floor": 0.67, "cap": [0.02, 0.05, 0.6, 0.2]}],
}

## Map buildings of the second game that stand as mere scenery, "el2:<name>".
const STOCK := {"cave_blue": "TunnelBlue", "cave_green": "TunnelGreen", "cave_black": "TunnelBlack", "cave_red": "TunnelRed"}

## Whether a layout's template is one of these.
static func is_ei(template: String) -> bool:
	return template.begins_with(PREFIX)

static func names() -> Array[String]:
	var list: Array[String] = []
	for name: String in PROPS: list.append(PREFIX + name)
	return list

static func options(template: String) -> Dictionary:
	return PROPS[template.trim_prefix(PREFIX)][5] if PROPS.has(template.trim_prefix(PREFIX)) else {}

static func _figure_name(name: String) -> String:
	return "ei_scenery_" + name

static func _skin(name: String) -> String:
	return "EI\\" + str(PROPS[name][1])

## Figures of Lost in Astral that a map names look like Zak without the add-on.
## Such figures start hidden and no script shows them then.
static func _stand_in(profile: ELProfile) -> void:
	var shapes := profile.table("Shapes")
	if not shapes.has("Allods-D00") or shapes.has(ADD_ON[0]): return
	shapes = shapes.duplicate()
	for name: String in ADD_ON: shapes[name] = shapes["Allods-D00"]
	profile.tables.Shapes = shapes

static func _add_great(profile: ELProfile) -> void:
	var shapes := profile.table("Shapes")
	for name: String in GREAT:
		var about: Array = GREAT[name]
		if shapes.has(name) or not shapes.has(about[0]): continue
		var row: Dictionary = shapes[about[0]].duplicate()
		row.AdvScale = float(row.get("AdvScale", 1.0)) * float(about[1])
		row.FigureScale = float(row.get("FigureScale", 1.0)) * float(about[2])
		shapes = shapes.duplicate()
		shapes[name] = row
		profile.tables.Shapes = shapes

## Adds the rows of every prop to the profile's own copy of the TerrObj table.
## Needs no archives, so tables can be checked without Evil Islands.
static func register(profile: ELProfile) -> void:
	_stand_in(profile)
	_add_great(profile)
	var table: Dictionary = profile.table("TerrObj")
	if table.has(PREFIX + "well"): return
	table = table.duplicate()
	var usable: Dictionary = profile.table("AdditionalBuildings").duplicate()
	for name: String in PROPS:
		var prop: Array = PROPS[name]
		var about: Dictionary = prop[5]
		var plant := bool(about.get("plant", false))
		var row := {"TilesetIndex": 0, "Model": _figure_name(name), "TextureName": _skin(name), "TileSize": [prop[3], prop[4]],
			"ShadowType": 2 if plant else 0, "MEGroup": "Plants" if plant else "Misc", "MEPicture": "", "METitle": "EI.Forest_" + name if plant else "EI." + name}
		for y in int(prop[4]):
			var line := []
			for x in int(prop[3]):
				var open: Variant = about.get("open", [])
				var passes: bool = open is String or (open is Array and open.any(func(cell: Array) -> bool: return int(cell[0]) == x and int(cell[1]) == y))
				line.append(-1 if passes else 0)
			row["Substrate" + str(y + 1)] = line
		table[PREFIX + name] = row
		if not about.has("title"): continue
		usable[PREFIX + name] = {"Class": "Simple", "Model": row.Model, "Texture": row.TextureName, "SizeX": prop[3], "SizeY": prop[4], "MagicColor": "Colorless",
			"UseIn": "Both", "Useability": "+", "Icon": 67, "ELKName": about.title, "ToolTip": about.title, "Message1": "", "Message2": "", "Message3": ""}
	for name: String in STOCK:
		var row: Dictionary = usable.get(STOCK[name], {})
		if row.is_empty(): continue
		table["el2:" + name] = {"TilesetIndex": 0, "Model": row.Model, "TextureName": row.Texture, "TileSize": [int(row.SizeX), int(row.SizeY)], "ShadowType": 0,
			"MEGroup": "Misc", "MEPicture": "", "METitle": "EL2." + name}
	profile.tables.TerrObj = table
	profile.tables.AdditionalBuildings = usable

## Figures and skins of the named props, read once per profile. Returns the
## names that could not be made ("" is never among them).
static func load_art(profile: ELAllodsProfile, templates: Array) -> Array[String]:
	var failed: Array[String] = []
	var pack: Dictionary = profile.packs.get("EI", {})
	for template: String in templates:
		var name := template.trim_prefix(PREFIX)
		if not PROPS.has(name) or pack.is_empty():
			failed.append(template)
			continue
		var figure_key := ELArchive.key(_figure_name(name))
		if not profile.model_resources.has(figure_key):
			var resources := _resources(pack.figures, name)
			if resources.is_empty():
				failed.append(template)
				continue
			profile.model_resources[figure_key] = resources
		var skin_key := ELArchive.key("TerrainObjects/" + _skin(name))
		if not profile._textures.has(skin_key):
			var skin := _picture(pack.textures, str(PROPS[name][1]))
			if skin == null: failed.append(template)
			else: profile._textures[skin_key] = skin
	return failed

## A strip of crimson cloth with gold edges, repeating from south to north.
static func _weave() -> Texture2D:
	var side := 128
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGB8)
	for y in side:
		for x in side:
			var edge := mini(x, side - 1 - x)
			var color := Color(0.42, 0.07, 0.08)
			if edge < 4: color = Color(0.30, 0.04, 0.06)
			elif edge < 9 or (edge >= 20 and edge < 23): color = Color(0.72, 0.52, 0.20)
			elif edge < 20: color = Color(0.72, 0.52, 0.20) if absi(edge - 14) + absi(y % 16 - 8) < 5 else Color(0.36, 0.04, 0.07)
			else:
				var knot := absi(x - side / 2) + absi(y - side / 2)
				if knot < 7 or (knot >= 22 and knot < 26): color = Color(0.72, 0.52, 0.20)
				elif knot < 22: color = Color(0.36, 0.04, 0.07)
			# Threads: every second one lies lower.
			color = color.darkened(0.12 * float((x + y) % 2) + 0.10 * float((x * 7 + y * 13) % 5) / 4.0)
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## Freshly dug dark earth.
static func _soil() -> Texture2D:
	var side := 128
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.06
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGB8)
	for y in side:
		for x in side:
			var crumb := noise.get_noise_2d(x * 3.0, y * 3.0) + 0.6 * noise.get_noise_2d(x * 9.0, y * 9.0)
			image.set_pixel(x, y, Color(0.23, 0.15, 0.09).lightened(maxf(crumb, 0.0) * 0.35).darkened(maxf(-crumb, 0.0) * 0.8))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## The surface of an open gate: green light, whirling, brighter in the middle,
## gone at its edge. The lower half is its shine on the floor before it: by day
## the game's lamps do not show on the ground.
static func _glow() -> Texture2D:
	var side := 256
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	var image := Image.create_empty(side, side * 2, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var at := Vector2(x + 0.5, y + 0.5) / side * 2.0 - Vector2.ONE
			var shine := maxf(1.0 - Vector2(at.x, (at.y + 1.0) * 0.5).length(), 0.0)
			image.set_pixel(x, y + side, Color(0.35, 1.0, 0.5, shine * shine * 0.75))
			var far := at.length()
			var turned := at.rotated(2.6 * (1.0 - minf(far, 1.0))) * 100.0
			var wisp := clampf(0.5 + 0.9 * noise.get_noise_2d(turned.x, turned.y), 0.0, 1.0)
			var core := 1.0 - smoothstep(0.0, 0.75, far)
			var edge := minf(1.0 - absf(at.x), 1.0 - maxf(-at.y, 0.0))
			var color := Color(0.04, 0.42, 0.16).lerp(Color(0.30, 1.0, 0.45), wisp).lerp(Color(0.62, 1.0, 0.70), core * 0.8)
			image.set_pixel(x, y, Color(color, smoothstep(0.0, 0.16, edge) * lerpf(0.72, 0.97, maxf(wisp, core))))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## An upright sheet, standing on the ground, and its shine to the south.
static func _curtain(width: float, height: float) -> Dictionary:
	var x := width * CELL * 0.5
	var near := Vector3(0, 0.07, 0.1)
	var far := Vector3(0, 0.07, 4.0 * CELL)
	var wide := Vector3(x * 1.25, 0, 0)
	return _packed(PackedVector3Array([Vector3(-x, height, 0), Vector3(x, height, 0), Vector3(x, 0, 0), Vector3(-x, 0, 0), near - wide, near + wide, far + wide, far - wide]),
		PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]),
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.49), Vector2(0, 0.49), Vector2(0, 0.51), Vector2(1, 0.51), Vector2(1, 1), Vector2(0, 1)]),
		PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7]))

## A broken hoop of iron plates, its foot held by a low plinth: a part of its
## upper right is missing.
static func _ring(radius: float) -> Dictionary:
	var solid := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
	var middle := Vector3(0, radius + RING_RISE, 0)
	for plate in 20:
		if plate in [2, 3, 4]: continue
		var thick := 0.34 if plate % 2 == 0 else 0.26
		var corners: Array[Vector3] = []
		for i in 8:
			var angle := TAU * (plate + (i & 1)) / 20.0
			var out := 1.0 if i & 2 else -1.0
			corners.append(middle + Vector3(cos(angle), sin(angle), 0) * (radius + thick * out) + Vector3(0, 0, thick * 1.4 * (1.0 if i & 4 else -1.0)))
		_block(solid, corners)
	for step in 4:
		var corners: Array[Vector3] = []
		for i in 8:
			var top := i & 2
			corners.append(Vector3((step + (i & 1) - 2) * (0.85 if top else 1.1), 0.48 if top else -0.1, (0.62 if top else 0.95) * (1.0 if i & 4 else -1.0)))
		_block(solid, corners)
	return _packed(solid[0], solid[1], solid[2], solid[3])

## Adds a six-sided block. Bit 1 of a corner's number is its place along the
## block, bit 2 across and bit 4 in depth.
static func _block(solid: Array, corners: Array[Vector3]) -> void:
	var heart := Vector3.ZERO
	for corner: Vector3 in corners: heart += corner / 8.0
	for side: Array in [[6, 7, 5, 4], [3, 2, 0, 1], [2, 3, 7, 6], [4, 5, 1, 0], [2, 6, 4, 0], [7, 3, 1, 5]]:
		var points: Array = side.map(func(i: int) -> Vector3: return corners[i])
		var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
		if normal.dot((points[0] + points[2]) * 0.5 - heart) < 0.0:
			points.reverse()
			normal = -normal
		var first: int = solid[0].size()
		for k in 4:
			solid[0].append(points[k])
			solid[1].append(normal)
			solid[2].append(Vector2(0.06 + 0.3 * float(k == 1 or k == 2), 0.06 + 0.3 * float(k > 1)))
		solid[3].append_array([first, first + 1, first + 2, first, first + 2, first + 3])

## A lumpy mound.
static func _heap(radius: float, height: float) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.55
	var rings := 7
	var spokes := 18
	var top := func(at: Vector2) -> Vector3:
		var bumps := noise.get_noise_2dv(at)
		var out := at.length() / (radius * (1.0 + 0.3 * bumps))
		return Vector3(at.x, height * (maxf(0.0, 1.0 - out * out) + 0.35 * bumps * maxf(0.0, 1.0 - out)) - 0.03 * float(out >= 1.0), at.y)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for ring in rings + 1:
		for spoke in spokes:
			var at := Vector2.from_angle(TAU * spoke / spokes) * radius * 1.3 * ring / rings
			var point: Vector3 = top.call(at)
			vertices.append(point)
			normals.append(((top.call(at + Vector2(0, 0.08)) - point) as Vector3).cross((top.call(at + Vector2(0.08, 0)) - point) as Vector3).normalized())
			uvs.append(at * 0.3)
			if ring == rings: continue
			var next := (spoke + 1) % spokes
			var a := ring * spokes
			indices.append_array([a + spoke, a + spokes + spoke, a + spokes + next, a + spoke, a + spokes + next, a + next])
	return _packed(vertices, normals, uvs, indices)

## The light within the hoop.
static func _disc(radius: float) -> Dictionary:
	var vertices := PackedVector3Array([Vector3(0, radius + RING_RISE, 0)])
	var normals := PackedVector3Array([Vector3.BACK])
	var uvs := PackedVector2Array([Vector2(0.5, 0.25)])
	var indices := PackedInt32Array()
	for i in 33:
		var spoke := Vector2.from_angle(-TAU * i / 32.0)
		vertices.append(Vector3(spoke.x, spoke.y, 0) * radius + vertices[0])
		normals.append(Vector3.BACK)
		uvs.append(Vector2(0.5 + spoke.x * 0.4, 0.25 - spoke.y * 0.2))
		if i > 0: indices.append_array([0, i, i + 1])
	return _packed(vertices, normals, uvs, indices)

static func _cloth(width: float, depth: float) -> Dictionary:
	var x := width * CELL * 0.5
	var z := depth * CELL * 0.5
	return {"vertices": PackedVector3Array([Vector3(-x, 0.05, -z), Vector3(x, 0.05, -z), Vector3(x, 0.05, z), Vector3(-x, 0.05, z)]),
		"normals": PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]),
		"uvs": PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), "indices": PackedInt32Array([0, 1, 2, 0, 2, 3])}

static func _picture(textures: ELArchive, skin: String) -> Texture2D:
	if skin == WOVEN: return _weave()
	if skin == PORTAL: return _glow()
	if skin == SOIL: return _soil()
	var bytes := textures.read(skin.get_slice(" ", 0) + ".mmp")
	if bytes.is_empty(): return null
	var image := ELAllodsModels.picture(bytes)
	if image == null: return null
	if skin in GRASSY: image = _olive(ELTexture.readable(image))
	if skin == RED_PLATE: image = _reddened(ELTexture.readable(image))
	if skin in COARSE: image = _finer(ELTexture.readable(image), COARSE[skin])
	# Leaves, fences and bars are cut out of the sheet: keep their coverage
	# in the small mipmaps, or they thin out at the map camera's distance.
	if image.detect_alpha() != Image.ALPHA_NONE: image = ELTexture.cutout_mipmaps(ELTexture.readable(image), 0.5)
	else: image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## The bright grass painted at the foot of some props, brought to the olive of
## the second game's ground.
static func _olive(image: Image) -> Image:
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var bytes := image.get_data()
	for at in range(0, bytes.size(), 4):
		var green := bytes[at + 1]
		if green * 4 > bytes[at] * 5 and green * 4 > bytes[at + 2] * 5:
			bytes[at] = green * 84 / 100
			bytes[at + 2] = bytes[at + 2] / 2
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, bytes)

## A stretched skin drawn at four times its size, without the blocks of its
## compression and with the grain of stone it is too coarse to have.
static func _finer(image: Image, kept: float) -> Image:
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_size()
	if kept < 1.0: image.resize(int(size.x * kept), int(size.y * kept), Image.INTERPOLATE_LANCZOS)
	image.resize(size.x * 4, size.y * 4, Image.INTERPOLATE_CUBIC)
	var side := 256
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.16
	noise.fractal_octaves = 3
	var grey := noise.get_seamless_image(side, side)
	grey.convert(Image.FORMAT_L8)
	var bytes := PackedByteArray()
	for value: int in grey.get_data():
		var tone := 255 if value > 128 else 0
		bytes.append_array([tone, tone, tone, mini(absi(value - 128) / 4, 45)])
	var grain := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, bytes)
	for y in range(0, image.get_height(), side):
		for x in range(0, image.get_width(), side): image.blend_rect(grain, Rect2i(0, 0, side, side), Vector2i(x, y))
	return image

## The cold glow painted on a stone, turned red: it is bluer or far brighter
## than the stone around it.
static func _reddened(image: Image) -> Image:
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			var core := clampf((color.b - 0.6) * 3.5, 0.0, 1.0)
			var heat := maxf(core, clampf((color.b - color.r * 0.85) * 3.0, 0.0, 1.0))
			var red := Color(maxf(color.r, color.b), color.g * (0.12 + 0.3 * core), color.b * (0.08 + 0.2 * core), color.a)
			image.set_pixel(x, y, color.lerp(red, heat))
	return image

## The stored parts of a figure (a .mod package or a lone .fig), its tree and
## the eight-variant part offsets of its .bon.
static func parts_of(figures: ELArchive, model: String) -> Dictionary:
	var parts := {}
	var links := []
	var bones := {}
	if figures.has(model + ".mod"):
		var package := ELArchive.from_bytes(figures.read(model + ".mod"))
		for entry: String in package.entries:
			if entry != model: parts[entry] = package.read(entry)
		links = ELFigure.hierarchy(package.read(model))
		if links.is_empty():
			for part: String in parts: links.append([part, ""])
	elif figures.has(model + ".fig"):
		parts[model] = figures.read(model + ".fig")
		links = [[model, ""]]
	var stored := figures.read(model + ".bon")
	if ELArchive.is_archive(stored):
		var package := ELArchive.from_bytes(stored)
		for entry: String in package.entries: bones[entry] = package.read(entry).to_float32_array()
	elif stored.size() >= 96 and parts.size() == 1: bones[parts.keys()[0]] = stored.slice(0, 96).to_float32_array()
	return {"parts": parts, "links": links, "bones": bones}

## One figure of all visible parts, in map units and centred on its cells.
static func _resources(figures: ELArchive, name: String) -> Dictionary:
	var prop: Array = PROPS[name]
	var form := str(prop[5].get("form", ""))
	if form == "ring": return _ring(RING)
	if form == "heap": return _heap(1.5, 1.0)
	if prop[1] == PORTAL:
		var light := _disc(RING) if form == "disc" else _curtain(prop[3], 7.4)
		light.figures.body.material_id = ELFigure.MATERIAL_MAGIC
		return light
	if prop[1] == WOVEN:
		var cloth := _cloth(prop[3], prop[4])
		return _packed(cloth.vertices, cloth.normals, cloth.uvs, cloth.indices)
	var about: Dictionary = prop[5]
	var look: Array = about.get("look", [0.5, 0.5, 0.5])
	var shape := Vector3(look[0], look[1], look[2])
	var raw := parts_of(figures, prop[0])
	var wanted: PackedStringArray = str(prop[2]).split(" ", false)
	var offsets := {}
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var lid: Array[int] = []
	var turn := Basis(Vector3.UP, deg_to_rad(float(about.get("turn", 0.0))))
	if about.has("tilt"): turn = turn * Basis(Vector3.RIGHT, deg_to_rad(float(about.tilt)))
	if about.get("lay", false): turn = Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -PI / 2.0)
	for link: Array in raw.links:
		var part: String = link[0]
		var stored: PackedFloat32Array = raw.bones.get(part, PackedFloat32Array())
		var at := Vector3.ZERO
		if stored.size() >= 24:
			for axis in 3: at[axis] = ELAllodsModels._mix8(stored, axis, 3, shape)
		offsets[part] = offsets.get(link[1], Vector3.ZERO) + ELFigure.vector(at)
		if not raw.parts.has(part) or (not wanted.is_empty() and not part in wanted): continue
		var figure := ELAllodsModels.figure(raw.parts[part], shape)
		if figure.is_empty() or int(figure.triangles) == 0: continue
		var first := vertices.size()
		if about.has("lid") and part in str(about.lid[0]).split(" "): lid.append_array(range(first, first + figure.arrays[Mesh.ARRAY_VERTEX].size()))
		for vertex: Vector3 in figure.arrays[Mesh.ARRAY_VERTEX]: vertices.append(turn * (vertex + offsets[part]))
		for normal: Vector3 in figure.arrays[Mesh.ARRAY_NORMAL]: normals.append(turn * normal)
		uvs.append_array(figure.arrays[Mesh.ARRAY_TEX_UV])
		for index: int in figure.arrays[Mesh.ARRAY_INDEX]: indices.append(first + index)
	if vertices.is_empty(): return {}
	if about.has("lid"):
		_swing(vertices, normals, lid, deg_to_rad(float(about.lid[1])), float(about.lid[2]))
		if about.lid.size() > 3:
			for i in lid: vertices[i] += Vector3(about.lid[3][0], about.lid[3][1], about.lid[3][2])
		# An open lid shows its inner side, which the figure has no faces for.
		for i in range(0, indices.size(), 3):
			if indices[i] in lid: indices.append_array([indices[i], indices[i + 2], indices[i + 1]])
	var low := vertices[0]
	var high := vertices[0]
	for vertex: Vector3 in vertices:
		low = low.min(vertex)
		high = high.max(vertex)
	var cells := Vector2(prop[3], prop[4]) * CELL
	var scale := float(about.get("scale", 0.0))
	if scale <= 0.0: scale = float(about.get("fill", FILL)) * minf(cells.x / maxf(high.x - low.x, 0.01), cells.y / maxf(high.z - low.z, 0.01))
	var middle := Vector3((low.x + high.x) * 0.5, low.y if about.get("rest", false) else 0.0, (low.z + high.z) * 0.5)
	var tall := float(about.get("tall", 1.0))
	var stretch := Vector3(scale, scale * tall, scale)
	var lift := Vector3(0, float(about.get("lift", 0.0)), 0)
	if about.has("floor"): lift.y = FLOOR - (float(about.floor) - middle.y) * scale * tall
	if about.has("trim"):
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var out := false
			for k in 3:
				var corner := vertices[indices[i + k]] - middle
				if corner.y < float(about.floor) + 0.1 and maxf(absf(corner.x), absf(corner.z)) > float(about.trim): out = true
			if not out: kept.append_array(indices.slice(i, i + 3))
		indices = kept
	for i in vertices.size():
		vertices[i] = (vertices[i] - middle) * stretch + lift
		normals[i] = (normals[i] * Vector3(tall, 1.0, tall)).normalized()
	if about.has("back"): _close(vertices, normals, uvs, indices, about.back)
	if about.has("cap"): _cap(vertices, normals, uvs, indices, about.cap)
	if about.get("double", false) or about.has("back"):
		var first := vertices.size()
		vertices.append_array(vertices.duplicate())
		uvs.append_array(uvs.duplicate())
		for i in first: normals.append(-normals[i])
		for i in range(0, indices.size(), 3): indices.append_array([first + indices[i], first + indices[i + 2], first + indices[i + 1]])
	return _packed(vertices, normals, uvs, indices)

## Swings a chest's lid about its lower back edge, which lies in the north.
static func _swing(vertices: PackedVector3Array, normals: PackedVector3Array, lid: Array[int], angle: float, closer: float) -> void:
	var hinge := Vector3(0, INF, INF)
	for i in lid: hinge = hinge.min(vertices[i])
	hinge.x = 0.0
	var turned := Basis(Vector3.RIGHT, angle)
	for i in lid:
		vertices[i] = turned * (vertices[i] - hinge) + hinge + Vector3(0, -closer, closer)
		normals[i] = turned * normals[i]

## Stone over the open side of a shell: its outline from there, level by level,
## a little inside of it so that the figure's own faces stay in front.
static func _close(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, about: Array) -> void:
	const COLUMNS := 10
	const STEP := 0.35
	const INSIDE := 0.05
	var side := float(about[0])
	var top := 0.0
	for vertex: Vector3 in vertices: top = maxf(top, vertex.y)
	if about.size() > 5: top *= float(about[5])
	var levels := int(top / STEP)
	var first := vertices.size()
	var rows := 0
	for level in levels + 1:
		var y := minf(0.02 + level * STEP, top - 0.1)
		var points := PackedVector2Array()
		for i in range(0, indices.size(), 3):
			for k in 3:
				var a := vertices[indices[i + k]]
				var b := vertices[indices[i + (k + 1) % 3]]
				if (a.y > y) == (b.y > y): continue
				var on := a.lerp(b, (y - a.y) / (b.y - a.y))
				points.append(Vector2(on.x, on.z * side))
		var hull := Geometry2D.convex_hull(points)
		if hull.size() < 4: continue
		var left := INF
		var right := -INF
		for point in hull:
			left = minf(left, point.x)
			right = maxf(right, point.x)
		if right - left < INSIDE * 4.0: continue
		for column in COLUMNS + 1:
			var x := lerpf(left + INSIDE, right - INSIDE, float(column) / COLUMNS)
			var far := -INF
			for i in hull.size() - 1:
				var a := hull[i]
				var b := hull[i + 1]
				if x < minf(a.x, b.x) or x > maxf(a.x, b.x) or is_equal_approx(a.x, b.x): continue
				far = maxf(far, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
			vertices.append(Vector3(x, y, (far - INSIDE) * side))
			normals.append(Vector3.ZERO)
			# The patch of the skin is laid out and back again, without a seam.
			uvs.append(Vector2(lerpf(about[1], about[3], float(column) / COLUMNS), lerpf(about[2], about[4], pingpong(y / 3.5, 1.0))))
		rows += 1
	for row in rows - 1:
		for column in COLUMNS:
			var at := first + row * (COLUMNS + 1) + column
			var corners := [at, at + COLUMNS + 1, at + 1, at + 1, at + COLUMNS + 1, at + COLUMNS + 2]
			if side < 0.0: corners.reverse()
			indices.append_array(PackedInt32Array(corners))
			for i in [0, 3]:
				var across := (vertices[corners[i + 2]] - vertices[corners[i]]).cross(vertices[corners[i + 1]] - vertices[corners[i]])
				for k in 3: normals[corners[i + k]] += across
	for i in range(first, vertices.size()): normals[i] = normals[i].normalized()

## A face over every open end of a figure: the edges that only one of its faces
## has, followed round and filled with a patch of the skin.
static func _cap(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, patch: Array) -> void:
	const SMALL := 0.02
	var edges := {}
	for i in range(0, indices.size(), 3):
		for k in 3:
			var a := vertices[indices[i + k]].snappedf(0.002)
			var b := vertices[indices[i + (k + 1) % 3]].snappedf(0.002)
			if a == b: continue
			if edges.has([b, a]): edges.erase([b, a])
			else: edges[[a, b]] = true
	var next := {}
	for edge: Array in edges: next[edge[0]] = edge[1]
	while not next.is_empty():
		var from: Vector3 = next.keys()[0]
		var at := from
		var loop := PackedVector3Array()
		while next.has(at):
			loop.append(at)
			var after: Vector3 = next[at]
			next.erase(at)
			at = after
		if at != from or loop.size() < 3: continue
		var across := Vector3.ZERO
		for i in loop.size(): across += (loop[i] - from).cross(loop[(i + 1) % loop.size()] - from)
		if across.length() * 0.5 < SMALL: continue
		across = across.normalized()
		var right := across.cross(Vector3.UP if absf(across.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := right.cross(across)
		var flat := PackedVector2Array()
		for point: Vector3 in loop: flat.append(Vector2(point.dot(right), point.dot(up)))
		var low := flat[0]
		var high := flat[0]
		for point in flat:
			low = low.min(point)
			high = high.max(point)
		var first := vertices.size()
		for i in loop.size():
			var share := (flat[i] - low) / (high - low).max(Vector2.ONE * 0.001)
			vertices.append(loop[i])
			normals.append(across)
			uvs.append(Vector2(lerpf(patch[0], patch[2], share.x), lerpf(patch[1], patch[3], share.y)))
		var faces := Geometry2D.triangulate_polygon(flat)
		for i in range(0, faces.size(), 3):
			var a := loop[faces[i]]
			var turned := (loop[faces[i + 2]] - a).cross(loop[faces[i + 1]] - a).dot(across) < 0.0
			indices.append_array([first + faces[i], first + faces[i + (2 if turned else 1)], first + faces[i + (1 if turned else 2)]])

static func _packed(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> Dictionary:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var source := PackedInt32Array()
	for i in vertices.size(): source.append(i)
	var merged := {"arrays": arrays, "source_indices": source, "twinned": PackedByteArray(), "vertices": vertices.size(), "triangles": indices.size() / 3, "material_id": 0, "texture_slot": 1}
	return {"links": [["body", ""]], "figures": {"body": merged}, "meshes": {"base/body": ELFigure.mesh(merged)}, "animations": null, "clips": {}, "timing": {}}
