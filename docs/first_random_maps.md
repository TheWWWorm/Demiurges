# Etherlords I random maps

Demiurges can generate Etherlords I single missions and strategic multiplayer
maps with eight layouts, eleven presets, configurable economies and naval travel. The
generated world uses the normal heroes, shops, combat, strategic AI, fog,
castle warfare and save system. Enable ships for islands and sea routes, or
leave them off for an overland game.

See [Naval maps](first_naval_maps.md) for boarding, movement costs, coastal
battles, ship appearance and the developer harbor contract.

## Start a game

Mount your Etherlords I installation using the [game files setup](../README.md).
To run from source, open `game/project.godot` in Godot 4.8.

### Single Mission

1. Open **Single Mission**, then **Random map…** at the bottom of the mission panel.
2. Select a preset. **Island chains** provides separated island kingdoms with
   ships enabled; **Frontier** provides a straightforward land game.
3. Adjust the **World** and **Players and rules** tabs. The **Enable ships and
   harbors** checkbox controls naval travel independently of the layout.
4. Choose **Generate preview** to build and check the actual world. **New seed**
   changes the seed and generates another preview.
5. Choose **Play this map**, or **Generate and play** without previewing first.

The preview is a schematic of the whole terrain and its placed objectives.
Harbors have cyan markers; the human castle marker is gold. Normal exploration
fog begins when the game starts. Defeat every hostile castle while preserving
your own. This is a local single mission, with no campaign chapter progression.

### Strategic multiplayer

1. In **Strategic multiplayer**, the host chooses **Random map…** under the
   mission list. Pick a preset or load a shared setup code. Choose two to
   four castles under **Players and rules**. The faction setting belongs to
   the first castle.
2. Choose **Generate preview** and **Select this map**, or **Generate and
   select** to go straight back to the lobby. The generated world appears
   in the map list alongside installed missions. Set the time limits and
   host the game by direct address, LAN or online room code.
3. Guests join as usual. Each game builds the world from the host's recipe
   and checks its fingerprint before admitting the guest to the room.
   Large maps take longer. Everyone needs compatible game data, card
   balance settings and a build that supports the chosen generator version.
4. Choose castles in the room. The computer leads any unclaimed castles.
   The host can start once all guests finish building the map and agree.
   A guest who moves must agree again. If the host moves, all guests
   must confirm the new choice. The host can save
   during planning and later host that same save for the other players.
   While the game regenerates the map, choose **Back** to cancel loading
   without opening a room.

The map uses the usual strategic multiplayer turn and difficulty rules.
The host can change the map selection before opening the room without
changing the last Single Mission setup.

### Give movement orders

Select a hero and click a destination to plan its route. With the usual free
movement option, clicking that planned destination again executes the order.
With movement resolved at the end of the day, plan your orders and use **Next
day** (`N`). `Backspace` cancels the selected hero's order.

On a naval world, the route can include walking to a harbor, boarding, sailing,
landing at another harbor and continuing inland. There is no separate boat
purchase or boarding command. A voyage can continue across several days, and a
hero can be saved while at sea. Your own Etherlords II installation is optional:
it supplies the original boat model when available; otherwise a built-in
sailboat model is used.

## Presets and geography

| Preset | Size and players | Ships | Geography or rules |
| --- | --- | --- | --- |
| Quick duel | 64 × 64; 2 players | Off | Short overland approaches; 20 castle energy. |
| Frontier | 96 × 96; 4 players | Off | A broad continent, organic bays and several routes between rivals. |
| Island chains | 128 × 128; 4 players | On | Separate island kingdoms and outlying islands; high water coverage. |
| Inland sea | 128 × 128; 4 players | On | Coastal kingdoms around a central sea and its islands. |
| River delta | 96 × 96; 4 players | On | Navigable channels, provinces and delta islands. |
| Ring of kingdoms | 128 × 128; 4 players | On | An island ring with straits around a contested central sea. |
| Peninsulas | 128 × 128; 4 players | On | Coastal fingers, central land routes and seaborne flanking routes. |
| Lake country | 128 × 128; 4 players | On | Linked lakes and rivers form an inland sailing network. |
| Crossroads | 96 × 96; 4 players | Off | Approaches converge on a valuable central crossroads. |
| Scarcity | 96 × 96; 4 players | Off | Frontier layout, scarce resources and treasury, strong guards. |
| Rich conquest | 128 × 128; 4 players | Off | Frontier layout, rich resources and treasury, 60 castle energy. |

Choosing a preset preserves the seed and human faction. Other world fields
reset to that preset's settings and the current defaults. All remain editable.

The eight layout identifiers are `frontier`, `lakes`, `crossroads`,
`archipelago`, `inland_sea`, `river_delta`, `ring` and `peninsulas`. Changing the
layout dropdown alone does not automatically change the ships checkbox.

**Water coverage** changes the amount of water within the selected geography.
**Coastline** selects smoother or more rugged shores. These are relative
controls, not exact water percentages: space for playable homelands and valid
routes also affects the result. With ships enabled, connected seas and explicit
harbors provide the connections between islands. Roads stop on land at harbor
approaches. With ships disabled, required objectives remain accessible through
the overland route network.

### Opening economy and strategic opportunities

Every player starts with a castle and a valid level-one hero from the chosen
faction's installed templates. Each homeland has the same categories of nearby
neutral infrastructure: a matching mana node, root and lotus mines, the
faction's gem mine, and rune, creature and spell shops. These sites must be
captured; they are not automatically granted as owned income.

Frontier and island content adds mines, resource caches, difficulty-aware
guards, artifact rewards and global-spell scrolls. Higher recruitment ranks
are discovered on the map. Shops use actual installed combat spells and the
normal stock and purchase rules. From version 13 they skip the basic Cantrip
cards, and each shop of a kind offers the goods the other shops of that kind
offer least, so no two stock the same. From version 15 they also skip the
five cards switched off in the card table (`Use` "-": BSMG, GIFT, MNFL, RSET,
SMGS), which no stock mission sells, prizes skip the four artifacts no stock
map places (Rods of Defence, Fire, Insanity and Reflection), and guards skip
the unplaced "<name> D" copies of creatures. Shops on older maps hide those
five cards when opened, without changing the map. Heroes from a generic template receive
a name and a speciality of their faction. Naval homelands have multiple harbor
approaches, giving opponents alternate routes and coastal objectives to contest.

Main roads link markets, recruitment scrolls, and harbors. Neutral forts stand
beside these routes where the terrain leaves room for an approach and a way
past. Heroes can garrison them using the usual fort controls. Mines follow
their terrain and many caches, artifacts, and optional scrolls sit off the road.
When guards are enabled, optional frontier prizes favor alcoves where a
creature can cover every approach. Shorelines, trees, and rocks help define the
entrance. Crowded areas and content without suitable blockers can get a prize
with an alternate approach. From version 18 the starting piles and first
recruitment scroll are accessible before the first fight. Other starting sites
can lie beyond a weak guard.

Starting opportunities are comparable, while coastlines, approaches and faction
strengths can differ. The generator validates actual object footprints and
reachable approaches after placing scenery and other content.

### Exploring the wilderness

Look behind your castle for springs and mentors. Springs give a visiting hero
a weekly health or movement bonus. Mentors award experience or teach skills.
Traveling merchants, training camps and alchemists can appear away from the
main roads. Remote banks and islands get discoveries based on the distance
from nearby sites along the same land. Lairs start occupied and can restock
each week. The strongest lairs are intended for experienced heroes.

A Seer can reveal a distant crystal ball and the area around it through fog.
Larger naval worlds can have small outlying islands with artifacts and lairs.
Use the violet markers in the setup preview to spot regions with discoveries.

Woodland thins into brush and meadows at its edges. Native rock formations
group along ridges above beaches, riverbanks and passes. Green and snowy
regions have continuous groves with breaks for trails and clearings. Dry
ground gets widely spaced patches of scrub, cacti and stones. For open
meadows with a few stands of trees, choose **Minimal**. **Normal** leaves
room to move off the roads. **Dense** keeps longer stretches of forest
and rock between paths. Each setting keeps woodland gates where the
terrain allows them. See [how scenery and guards work](#scenery-and-guards-in-version-19).

On a fresh map, every reachable land tile has a pickup, usable site,
or encounter within about a day and a half of travel for the slowest starting
hero. The check uses actual movement costs, shorelines, and final scenery.
Quiet stretches gain small resource caches where needed. Monster searches
count creatures out in the world separately from occupied lairs.

Each homeland has its own recruitment scrolls and access to its starting
economy. With guards enabled, a nearby lair offers an optional level-one
fight from a pool tested against the four starting spellbooks. Stronger
creatures defend optional mines, scrolls, relics, and narrow crossings.
The difficulty setting uses the original creatures' corresponding spellbooks.
The computer can lead a siege with a level-five recruit when it can wear down
the target castle's restoration.

### Placement in the original missions

The placement survey used the 37 maps read from a Steam installation of
Etherlords I. That includes 20 campaign entries, some of them alternate
versions of the same chapter, plus seven single missions and ten multiplayer
missions. The survey measured distances in tiles from object anchors, counting
a diagonal as one tile. The generated comparison used the same two seeds,
`212` and `placement-41`, for each of the 11 presets in versions 6 and 7.

| Placement measure | Stock single | Stock multiplayer | Generated v6 | Generated v7 |
| --- | ---: | ---: | ---: | ---: |
| Scrolls and artifacts within four tiles of a neutral creature | 73% | 91% | 10% | 62% |
| Median distance from a scroll or artifact to its nearest neutral creature | 3 | 2 | 11 | 2 |
| Mines and mana nodes within three tiles of a road | 28% | 34% | 100% | 53% |
| Shops within three tiles of a road | 66% | 44% | 100% | 100% |
| Visit sites within three tiles of a road | 63% | 51% | 20% | 35% |
| Forts within three tiles of a road | 100% | 86% | — | 75% |

Road percentages are medians of the per-map percentages among maps with
roads and the relevant objects. The creature measurements pool objects across
maps with neutral creatures. Those distances describe placement and include
every scroll. The runtime check separately tests whether each generated reward
guard can intercept a hero on an actual interaction tile.

Stock missions put scrolls and artifacts farther from starting positions than
shops or income sites, and commonly place guards beside them. Roads favor
services and forts. The generator uses these patterns to separate the opening
economy, travel routes, and optional discoveries. Recruitment scrolls remain
part of each player's opening progression. Compact maps may have no suitable
site for a frontier fort.

### Supplies, terrain, and decoration

In the broader placement survey, 52 of 65 resource piles in the stock single
missions and 239 of 304 in multiplayer sat within four tiles of a neutral
creature. About three in ten piles had another pile within four tiles. Version 8
groups frontier supplies in pairs or single caches by a nearby reward guard
where the approaches fit. Each homeland still gets its own opening supplies.

All 17 stock single and multiplayer maps had more dry than wet boundary
samples. Median wet-edge coverage was 19% for single missions and 9% for
multiplayer. Version 8 gives overland Frontier a seed-dependent bay and inland
pools, Lake country a group of distinct basins, and Crossroads a dry central
junction with water between some of the approaches. Island chains and other
naval recipes use the connected water routes.

Stock decoration also clusters. In single and multiplayer maps respectively,
75% and 78% of tree objects had another tree group within two tiles. About
48% and 38% of tree objects on maps with roads stood within three tiles of a
road. Rocks clustered even more tightly. The generator now adds biome-matched
trees to broader groves and fills some of the road verges with trees and rocks.
It preserves the roads, actual paths to objectives, and harbor approaches.

The same 22 preset runs measured the effect of the second pass. Overland
boundary figures use the ten runs from the five overland presets.

| Measure | Generated v7 | Generated v8 |
| --- | ---: | ---: |
| Resource piles within four tiles of a neutral creature | 16% | 32% |
| Median wet-edge coverage on overland presets | 100% | 15% |
| Median scenery objects per 100 map cells | 8.5 | 21.7 |
| Tree objects within three tiles of a road | 18% | 32% |

### Etherlords II shore objects (version 16)

On random maps from version 16 onward, **Options → Gameplay → Etherlords II
shore objects** uses the models and textures from your Etherlords II
installation. The setting takes effect the next time you load a map.

- **Quays.** Every harbor uses the second game's `Dock` model (`tebuad36`)
  when the option is on and the art is available. The full quay reaches one
  cell onto land and three out to sea. A compact quay fits tight channels
  and map edges. The cyan flag marks the landing, and the hero and ship
  keep their own cells.
- **Moored ships.** A homeland harbor can have a `Ship_01` facing out to sea
  where the generator finds room alongside the quay.
- **Wrecks and flotsam.** Wrecks (`Ship_02` and `Ship_03`) appear in sheltered
  water at least 14 cells apart, up to one per 2,048 map cells. Each can
  have two nearby pieces of flotsam (`WaterDust_01`–`04` or `Barrel`).

These pieces have no tooltip, collision or effect on movement. The generator
stores placements in `first_decor`. If that list omits a quay, the renderer
fits the missing model beside the existing harbor when loading the map.
This also covers saved maps with a mixture of quays and built-in piers.
The saved list, terrain, routes and setup code stay unchanged.

With the option off or the art unavailable, harbors keep their built-in
piers. Version 18 ice uses Etherlords I art and remains visible either way.
Maps from before version 16 and restored missions without a shore list keep
their original appearance.

### Creature variety (version 17)

Version 17 spreads the creatures over their kinds. Every draw counts the kinds
already chosen on the map (a creature and its `<name> D` copy are one kind) and
takes one of the least met among the equally fitting choices; where a race's
own creatures are chosen for its ground, kinds met within twelve tiles wait
while others fit, and a level's step outweighs two earlier meetings. Over eight
frontier seeds a map holds 37 kinds on average instead of 33, and the three
commonest make up 14% of its creatures instead of 19%. Version 16 and earlier
maps are unchanged.

### Starting lands and guarded routes in version 18

Version 18 applies the [site and resource changes from issue #470](https://github.com/TheWWWorm/Demiurges/issues/470)
to newly generated maps. Earlier setup codes and saved games still use their
original generator version.

- **Piles** contain one resource and use its small or large model. Each home
  starts with three piles, one each of roots, lotus and the faction's gem.
- **Ether** comes from the starting node and an additional neutral node in
  each homeland. The starting node keeps the faction color. The neutral
  node follows the most common terrain color in the surrounding ten-by-ten
  area after the roads and ground beneath objects are painted.
- **Frontier mines** use the same selection for every player, with gem choices
  relative to the player's faction. The generator targets a common walking
  distance from each starting hero. Paths favor existing exits through the
  woods. Guards can defend these paths, and trees leave them open. Actual
  distances vary with the terrain.
- **Rare portals and shops** are placed as a set across the homelands. If any
  home lacks room for an optional site, the whole set is skipped. On maps of
  96 cells or more, normal and rich economies also place Unique sites near
  the middle where terrain permits.
- **Guards** take their level from the site's value, upgrade and distance
  from a castle. For example, a frozen fire mine attracts a stronger guard
  than a root garden. A guard covering several sites takes the highest
  applicable level.

#### Where the first fights happen

With guards and woods enabled, each castle starts in a clearing. Roads and
harbor approaches pass through the woods. The generator keeps a path to the
three piles and first recruitment scroll free of combat. Level-one creatures
guard exits toward the other starting sites. A starter lair provides an
early encounter. On a crowded island a starter creature or one of the
guards at the exits can fill that role.

The outer guards cover routes between territories and approaches to more
valuable sites. The generator checks actual movement and interception
zones. For a wide crossing it can close a detour with trees, use several
guards, or move a guard to another crossing. It removes redundant guards
when doing so preserves access and protection.

A small island can have as little usable land per castle as a four-player
64 × 64 map. On these maps a building can form part of the border of the
clearing. When a home has more free sites than its neighbors, the generator
tests different combinations of nearby gates. It repeats the checks after
repairing paths through the woods. If the layout still fails, it tries
another layout and can rebuild without the woodland rings.

The generator compares playable layouts by counting all sites a hero
can visit from the castle, including sites outside the starting economy.
It favors guarded Rare and Unique sites and artifacts, a difference of at
most three freely reachable sites overall, and matching frontier mines
and Rare portals. It also checks for shortcuts to prizes and rivals once
the gates are open. A guard can stand farther down the path to a shop
when placing it at the exit would deny a player their starting supplies.
After five layouts, the generator can try two more to rescue a failed
start, protect an exposed prize or reduce a large gap.

On guarded maps with zones, the final check requires that no castle can
reach a rival castle on foot without a fight. The number of starting sites
and scrolls reachable without fighting may differ by at most one between
players. On naval maps a player must be able to walk to their own starting
sites, frontier mines and second ether source. The generator reserves short
walks to distant home sites before it places frontier buildings. After
the woodland gates are cleared, the hero must have a land route to at
least two harbor landings without crossing another guard's zone. If the
woods block a landing, the generator can clear a path through them.
The route planner can still choose a faster ferry. Traveling to neutral
islands can require a ship. A final check keeps a route to the starting
economy even if a hero occupies a cleared guard post.

#### Reading the landscape

The recruitment row faces into the map. On land, one wall usually stands a
cell or two from the boundary. An island castle sits as far toward the coast
as its own landmass allows while leaving room to walk around it. A large
island can use an inland start if the coastal exits prove too wide to guard.

Short bushes, stones and craters replace tall scenery beside the three
piles and first scroll. This extends up to three cells toward the default
camera. The same cells stay blocked, so the change cannot open a shortcut.
If a castle tower obscures a pile or scroll, the generator looks for a
clearer position one or two steps away.

Roads link the main crossings and some forts. Most workshops, laboratories,
ether sources and scrolls have unpaved approaches. Where a straight path
narrows to a single cell, the woods can open up along one side. The
generator makes these openings outside the castle ring before assigning
guards.

On rugged overland maps at least 96 cells wide, bays and lakes have
small inlets and uneven banks. Where two land cells touch only at a
corner, the generator widens the crossing before placing buildings.
Grass and snow castles can back onto a cove. Drier regions have narrower
inlets. Later layouts can leave more dry ground around a crowded castle.

On rugged naval maps at least 96 cells wide, straight banks can pick up
short spits and coves. The generator keeps two outer rows of sea and
checks the shipping channels before placing harbors. Compact islands
and later retries keep their original shore shapes.

Kinet castles have snowy pine stands and cliffs bordering dark paths.
Broken ice follows the shoreline. Floating pieces leave ports and ship
routes clear. Ice and water beneath a Kinet castle stay inside the blocked
parts of its footprint. Enclosed
pools in volcanic country can become lava on land maps. Ship routes always
keep their water. See the [map survey](first_map_survey.md) for measurements
and instructions for comparing game views.

#### How the opening plays

The [map survey](first_map_survey.md#version-18-comparison) compares 17
standalone missions with six seeds at each of the 11 default preset sizes.
All 66 generated maps kept their guarded woodland exits. All 252 players
could collect their three piles and first scroll before fighting. The
number of free starting sites differed by at most one between players.
Counting every site, including those outside the starting lands, the gap
was at most two.

All 1,140 frontier mines had a land route. The difference between the
shortest and longest walks to a matching mine had a median of five steps
and a maximum of 16. All 66 maps had matching Rare portals. None of the
872 Rare or Unique sites and artifacts was open before combat.

On Frontier, seed `212`, all four players can reach four sites before
combat. A level-one victory can open most of the starting economy at
once. Across all presets, the median number of sites accessible after
at most one such win was 14, compared with four in the original missions.
This matters when choosing an exit. The surrounding creatures still guard
the most valuable rewards, even where an early victory opens a large area.

For a short regression check, set `GODOT` to the Godot console executable
and run the following command from the project root with the game data
configured.

```sh
python tools/first_random_map_sample.py --quick --max-site-gap 3 --max-free-prizes 0
```

The sample covers land, islands and Delta at two sizes. Those thresholds
test the sampled layouts. The generator can return a playable fallback
when space is tight.

### Scenery and guards in version 19

The generator reserves the roads, shop entrances, castle exits and harbor
paths first. It then widens existing clearings into neighboring ground.
This keeps open ground connected and leaves trees and cliffs in groups.
Cliffs count by their footprint. A single large rock can take the same
space as several trees.

| Scenery | Target share of land under cover | Maximum share of the planned woods and rock retained at this step |
| --- | ---: | ---: |
| Minimal | 22% | 40% |
| Normal | 34% | 62% |
| Dense | 44% | 84% |

The smaller target applies so that crowded islands still have space for
paths. The [map survey](first_map_survey.md#version-19-comparison)
compares all three settings across the eleven presets. The targets above
describe the plan before the final access checks.
The map can gain trees around guarded sites and lose them at crossings.
Different settings can also lead to different layouts if the first
attempt leaves one player with a much easier start than the others.

The preview shows the finished map. Its land cover counts each blocked
cell once, including the rotated shapes of trees and rocks. Water and
impassable terrain are outside that count. The travel figure is the
maximum allowance for reaching a site, pickup or encounter. The generator
checks it again after removing redundant guards and fills long empty
stretches with supplies.

On mixed maps, each climate spreads from its home region. Detached patches
join the surrounding region, while a separate island can have a climate
of its own. Snowy forests keep their snow under trees and rocks. Low
plants on the near side of buildings, creatures and loose supplies
keep the view clear. Guards stand beside spell pedestals when space
allows. If only a hidden post fits, the generator looks for a nearby
place for the prize and its guard together. The taller towers can
hide a guard two cells behind them, so they get a wider margin.

With roads enabled, a continuous route runs to each castle entrance.
On islands, the roads meet the harbors and ships connect the islands.

Ordinary and Rare shops aim for a walk of at most a day and a half to a
portal. The generator measures travel from the edges of buildings
using the slowest starting hero's allowance. A shop on the far bank
of a lake may have to move even if it looks close to the portal.
Unique shops in the central treasure areas can be farther away.

Clearing trees no longer adds creatures to meet a density target.
Creatures guard sites, crossings and exits. A group of rewards can
justify a stronger guard. Double the value raises the guard by one level.
Ordinary mines already account for nearby supplies. A creature that
can intercept a hero on a road is limited to level three on **Normal**
or four on **Strong**. A guard standing off the road counts too.

Every accessible side of a guarded reward must fall within the same
creature's reach, including any doorway the creature occupies. A guard
can also hold a crossing or block an approach to a site with several
entrances. The generator tests opening exits with the starting guards
in place, then tests the next set of routes with those guards cleared.
On a coast, the test distinguishes a creature that can intercept across
a diagonal from a hero that can actually walk through it. The generator
also checks for shortcuts to frozen fire mines beyond the starting lands.

### Creature placement and passability

This earlier survey compared all 37 stock missions with 22 maps generated
by version 8 at the middle of the five difficulty levels. It used the
game's terrain costs, rotated object footprints, active creature zones, and
naval crossings at mission start, with the standard interception radius.
Hidden creatures, dungeon occupants, and later scripted spawns are outside
the survey.

A creature occupies one tile. Its interception zone usually reaches the
eight neighboring tiles that a hero can stand on. Entering a hostile zone
stops movement and queues a duel. Shore, scenery, structures, and other
actors can trim this zone. A tile can therefore be legal to enter and still
trigger combat. On naval maps the land guard's zone stays on land, and the
route search also checks both sides of a diagonal and the exact harbor links.

| Measure at mission start | Stock single | Stock multiplayer | Generated v8 |
| --- | ---: | ---: | ---: |
| Creatures whose occupied tile alone cuts a crossing | 6/321 | 15/881 | 0/700 |
| Creatures whose interception zone separates two usable areas | 86/321 | 168/881 | 7/700 |
| Creatures whose zone touches a road, among maps with roads | 151/309 | 208/769 | 3/700 |
| Scroll and artifact sites whose every open approach is guarded | 13/50 | 80/206 | 0/336 |

A crossing connects two walkable exits beside the guard or zone. The test
checks for a detour anywhere on the map with that one zone avoided. The
second row requires two separated areas with at least twelve traversable
tiles each, which excludes guards that only seal small pockets. The full
survey found this effect around 234 of 1,006 visible campaign creatures as
well. The last row measures the tiles directly around a site, while a guard
farther along the route can also prevent safe access.

With all field creature zones avoided, 235 of 252 otherwise reachable stock
single and multiplayer scroll and artifact sites lost their route from every
opening hero or castle approach. This happened at 9 of 336 generated sites,
counting legal harbor transfers. In the generated sample, all 756 opening
economy and recruitment targets remained reachable from their own starting
hero by land. These are mission-start routes on an explored board.

The stock single and multiplayer missions also have about 22–24 creatures
per thousand passable land tiles at the median map. Version 8 maps in this
sample had about six. Stock guards within twelve tiles of a starting hero or castle
have median creature level two in both groups, rising to four farther out.
In the generated sample, the median rises from two to three on land and
stays at two on naval maps. The nearest other creature is typically five
or six tiles away in stock missions, five on generated land maps, and ten
on generated naval maps. About 45% of stock single and multiplayer creatures
match the faction of their ground tile, compared with 49% in the generator.

Two stock spot checks reproduced the geometry in the game's pathfinder. In
`pmission02`, the Medium Tick Hive at `(37, 30)` closes a crossing with its
interception zone, and the Lake Snake at `(57, 100)` does the same in
`mmission01`. Each has a geometric path around its occupied tile that
enters the zone. Removing the guard opens a fight-free route.

Stock placement uses creatures for encounters beside roads, shortcuts through
narrow passes, and prizes with guarded entrances. Generated v8 mostly places
creatures near side objectives and leaves several ways to approach. The opening
economy and recruitment routes are especially well protected from interception.

### Guarded prizes and room between sites

Version 9 places fewer frontier mines, service stops and supply piles, and
leaves more space between optional sites. Each homeland has one larger
starting cache and its complete starting economy. Frontier supplies are more
occasional, and one reward guard can have a single nearby cache. The scenery
setting still controls trees, rock formations, and other decoration.

Across the same 22 matched maps, the median count of interactable sites fell
from 155.5 to 97, excluding starting heroes and castles. The typical
interactable site had three other sites within six tiles in version 8 and
one in version 9. In the actual movement grid, 149 of 151 optional scrolls
and artifacts had every usable approach covered by their assigned field
creature. Version 8 had no such prizes in this sample. Recruitment scrolls
remain part of the starting progression.

Version 10 adds more neutral creatures, with some covering the approaches to
optional sites and others appearing near tracks and in clearings. The
creatures draw from the installed roster, with tougher encounters on the
farther ridges. Opening economy and recruitment routes stay clear of guard
zones.

Version 11 stations field creatures at optional sites and passages. A site
guard's interception zone covers at least one actual interaction tile.
Passage guards have walkable ground on both sides of a narrow gap. A hero
can walk around the creature's occupied tile, and the short crossing enters
its interception zone. The generator checks those positions on the finished
movement grid, including scenery and coastal obstacles. Optional level-one
fights take place inside the homelands' lairs.

Version 12 adds roaming creatures to the finished world. They gather on
roadsides, clearings, ridges, and shores away from the map edge, and they
toughen with walking distance from the nearest castle: level one just outside
a homeland, up to level four on remote ground and outlying islands. Prize
guards follow the same idea, one step gentler near a castle and one step
sterner far away. **Strong** guards are one level higher and stand closer
together. Opening economy, recruitment, and harbor routes stay clear of
every interception zone. Across ten seeds of each of the 11 presets the
median is about nine creatures per thousand passable tiles, against two to
five in version 11. Stock missions have about 22.

Climates in version 12 meet along warped, irregular borders instead of
straight lines between castles, while each homeland keeps its own ground.
A central or outlying reward island takes a single climate. Roads leave out
the corner cell where a route turns diagonally, so the track runs diagonally
instead of climbing a staircase. Large rocks and mesas keep clear of every
castle. A lake that cannot be joined to the sea without crossing a homeland
becomes meadow instead of preventing the world from generating, and the
connecting waterways bend with the terrain.

Version 13 follows the measured layout of the 37 original missions, which
are recorded in the [stock map survey](first_map_survey.md). The ground is
level, as in the originals. Cliffs, forests and rock masses cover about half
of the land in rounded blocks, parted by a maze of lanes two to four tiles
wide. The lanes follow the borders between irregular cells about 18 tiles
across. Close to a third of those borders stay closed, which leaves long
walls and dead ends. Open ground never gets wider than about four tiles:
where lanes, roads and site aprons meet in a wider patch, its middle becomes
a small mass, so the patch turns into a loop of lane around it. Snow takes
slightly wider lanes and a few small fields among its pines.
Roads follow the lanes, so they wind around the blocks. They are one tile
wide and climb diagonals as staircases. As in the stock missions, they have
no drawn surface: their tiles take the path ground of their climate, which
the terrain blends into a soft band. Short side spurs and stubs to guarded
prizes are left out, so roads rarely branch. Roads are not one network
either: they break every 17 to 25 tiles of open country, though never beside
a castle, a site or a junction. That leaves 10 to 30 separate pieces that
link nearby sites, as in the stock missions. Sites keep open ground only on the side facing
their lane, and woods and rock close in around castles except at the gate,
as in the stock missions. A castle opens onto clear ground before its
stairs and on the side opposite its recruits' row, which in 99 of 114 stock
castles has no site or creature within eight rows. No site, resource pile or
creature stands within eight rows of those two sides, five rows of the back
wall, which the tall castle model overhangs, or three rows of the recruits'
row. The woods keep only the first three rows before the stairs open, and
close in elsewhere.
On a home island too small for a starting economy with that rule, the
generator builds the same map again and lets only the starting mines and
shops use the approach, then looks farther across the homeland if a mine
still does not fit. If a seed's layout still leaves a site or economy
without room, the generator builds it again from up to four derived layout
seeds. The seed, title and map id stay the same, so the same settings
always give the same map. All 440 maps of a sweep over every preset, four
sizes and ten seeds generate this way. A site, creature or yard away from the lanes gets a
winding path two tiles wide to the nearest open ground joined to a castle or
harbor on its island. The nearest pockets join first, so later paths branch
off earlier ones instead of running side by side. Paths to guarded prizes
are two tiles wide as well, because a one-tile path between tall models looks
like a dead end. The scenery runs to the edge of the map. Each ground
takes its props in the proportions the original missions use, and the largest
are placed first, deepest in each mass, before the paths to the pockets are
laid, so the paths wind around the big cliffs instead of cutting through
them. Where a weighted pick does not fit, the generator tries every clump of
the mass's own kind, largest first, before a gap falls to single-tile
fillers. Flat ice slabs, which block a tile but look like open ice, are left
out, and the fillers are trees, stones and bushes that visibly block their
tile. Large cliffs, such as grey stacks on dark
ground, red rock on tan ground, green crags on grass and ice ridges on snow,
make up about a third of the cover. Snow is the most open ground and dark
ground the densest. Later roads reuse earlier ones, so routes merge
instead of running in parallel or looping around a castle. Roadside services
join the network along winding tracks. Mines and supplies are kept, and
optional sites stand about five tiles apart. The generator places about ten
creatures per thousand passable tiles across the whole map. Their levels follow
the stock curve from walking distance: level one beside a castle, three
after 11–20 steps, four after 21–30, five after 31–45 and six beyond. A
creature rarely shares its kind with another within ten tiles, as in the
stock missions; the next level band is used before a repeat. After
the woods are placed, every site that was reachable before them must still
be reachable. Generation removes the props on the shortest way to a site the
woods shut off, then clears scenery around it if that is not enough. It also
removes any creature that has been shut in, including a prize guard behind
another guard.
The ground follows what stands on it, as in the stock missions: forest soil
under trees, cobbles under rocks, sites and castles, and plain grass, snow,
red earth or sand in the open, with the stock share of variants in patches.
Pine stands on snow lie mostly on brown and dark earth, more than in the
stock missions: snow is denser here, and the sparse pine models alone would
make a blocked stand look like open snow. Each corner keeps
its old ground when the tileset cannot draw the new transition or crosses
the new kind at another cost.
The game lets a hero step diagonally between two blocked corners. Among
dense woods, though, that step looks like walking through a wall.
Version 13 therefore removes the smaller generated prop at any such gap that
is the only way into land. A diagonal road still counts as a way in. Where
the gap lies between two fixed things, such as a site and a lake, no prop
can open it: a pocket of up to twelve empty tiles behind it is filled with
small props, and a larger pocket, or one holding anything, gets a way in
through the fewest generated props. Counting harbors as ways in and
diagonal gaps as walls, every site and creature is reachable on all 329
sample maps that generate out of 330 (11 presets, six seeds, five sizes).
`tools/first_ai_sim.gd --random=<preset>` plays the world AI on a generated
map, for example with `--fight-monsters=true`.

### Whole-map access

Since version 9, generation checks every passable tile after placing scenery. It opens short
connections around buildings and through decoration, and adds a legal
landing when a dry part of a naval map lacks a route. A shore at a guarded
prize has a clearing around its approach so the route is visible at normal
camera angles. Water on overland maps and the occupied footprints of static
objects are outside the walkable grid.

All 192,806 passable tiles across the 22 final maps belonged to their map's
travel network after creatures and heroes were cleared for the test. All 756
opening economy and recruitment targets also had a land route from their
own starting hero with every creature zone still active.

## World configuration

These are the keys accepted by `ELFirstRandomMap.generate(profile, options)`.
Omitted keys use the defaults below.

| Key | Default | Supported values and effect |
| --- | --- | --- |
| `version` | `19` | `19` sets scenery by area, measures portal walks and assigns guards to sites and passages. Versions 1–18 reproduce their original worlds. Version 1 uses its own schema. |
| `seed` | `"212"` | A string of 1–64 characters, not blank-only, without control characters. Whitespace in a valid seed is significant. |
| `size` | `96` | `64`, `96`, `128`, `160` tiles per side. |
| `players` | `4` | `2`, `3`, `4` castles. In Single Mission one human plays. In multiplayer each human chooses a castle. The computer leads the rest. |
| `layout` | `"frontier"` | One of the eight layout identifiers listed above. |
| `biome` | `"mixed"` | `"mixed"`, `"Green"`, `"Blue"`, `"Red"`, `"Black"`: regional faction terrain or one terrain family. |
| `resources` | `"normal"` | `"scarce"`, `"normal"`, `"rich"`: frontier economy and cache abundance. Essential opening sites are retained. |
| `starting_resources` | `"normal"` | `"scarce"`, `"normal"`, `"rich"`: initial treasury, applied equally to every player. |
| `guards` | `"normal"` | `"none"`, `"normal"`, `"strong"`: neutral guard presence and strength. |
| `faction` | `"Green"` | `"Green"`, `"Blue"`, `"Red"`, `"Black"` set the first castle to Vitals, Kinets, Chaots or Synthets. In Single Mission the human leads that castle. |
| `roads` | `true` | Boolean; generated road ribbons and their normal land movement bonuses. |
| `scenery` | `1` | `0` Minimal, `1` Normal, `2` Dense. All three keep terrain and open paths. In older recipes `0` skips decorative props. |
| `castle_health` | `30` | `20`, `30`, `60`: starting and maximum castle energy for every player. |
| `naval` | `false` | Boolean; enable navigable seas and explicit harbors. |
| `water` | `"normal"` | `"low"`, `"normal"`, `"high"`: relative water coverage. |
| `coast` | `"rugged"` | `"smooth"`, `"rugged"`: coastline variation. |

Unknown keys, unsupported values, incorrect types and fractional integer
settings are rejected. Integral finite JSON numbers are accepted for integer
fields; booleans are accepted only for boolean fields.

**Game difficulty**, **Duel AI** and **World AI** use the existing game options
and are separate from the map recipe. Original, Smarter and Living world AI all
use the naval route system. Their usual differences in economic planning,
exploration and combat priorities remain. The existing **AI fights neutral
monsters** option also keeps its normal rules.

## Share and remember a setup

**Copy setup** creates an `EL1R19:` code for a new world in the code field and clipboard. Paste a
complete code and press **Load setup** to restore its seed and world settings.
Choose difficulty and AI separately. The code is a prefix followed by Base64
encoded UTF-8 JSON; it is a recipe, not a map archive.

`EL1R1:` through `EL1R18:` codes reproduce their original worlds when loaded and played
without editing. Changing a world setting or choosing a new preset switches to
the current generator.

The last launched settings carry forward to the current generator in
`user://el1_random_map_setup.json`. Plain JSON examples are in
[`examples/first_random_maps/`](../examples/first_random_maps/). Neither action
modifies the installed original game's files.

## Developer API

```gdscript
var generator := ELFirstRandomMap.new()
var map := generator.generate(profile, {
    "version": 19,
    "seed": "island-expedition",
    "size": 128,
    "players": 4,
    "layout": "archipelago",
    "biome": "mixed",
    "resources": "rich",
    "starting_resources": "normal",
    "guards": "normal",
    "faction": "Blue",
    "roads": true,
    "scenery": 1,
    "castle_health": 30,
    "naval": true,
    "water": "high",
    "coast": "rugged",
})
if map == null:
    push_error(generator.error)
    return

var session := ELAdventureSession.new()
if not session.start(map, 2, ELFirstRandomMap.seed_for_config(generator.config), "", 1, false):
    push_error(session.error)
    return
var director := ELAdventureDirector.new()
if not director.build(session):
    push_error(director.error)
    session.close()
    return
```

`generate()` returns an `ELAdventureMap`, or `null` with a readable `error`.
`config` contains the canonical complete recipe. `report` includes starts,
object counts, water fraction, landmasses, ports, sea connectivity and the map
fingerprint, as applicable to the selected generator version.

| Helper | Result |
| --- | --- |
| `ELFirstRandomMap.defaults()` | Current defaults. |
| `ELFirstRandomMap.defaults(version)` | Defaults for the given generator version. |
| `ELFirstRandomMap.presets()` | Current preset names, descriptions and option overrides. |
| `ELFirstRandomMap.normalize(options)` | Complete validated recipe, or an empty dictionary on failure. |
| `ELFirstRandomMap.id_for_config(options)` | Deterministic identifier safe for the existing engine. |
| `ELFirstRandomMap.seed_for_config(options)` | Deterministic session seed. |
| `ELFirstRandomMap.configuration(map)` | Copy of the generated map's immutable recipe. |
| `ELFirstRandomMap.content_hash(map)` | Fingerprint of the immutable generated source state. |
| `ELFirstRandomMapScreen.preview_image(map)` | A schematic `Image`. |

The frontend launch signal carries `scenario.random_map`. The adventure view
generates that recipe before starting the usual EL1 session. Harbor metadata
and runtime navigation APIs are documented in [Naval maps](first_naval_maps.md).

## Determinism, saves and compatibility

Generation uses a private integer PRNG, sorted content keys and its own terrain
noise. It does not consume the gameplay RNG or Godot's global random stream.
The complete normalized recipe determines the map ID. Reproduction requires
the same recipe, generator version and compatible installed content.

Final validation checks terrain transitions against the installed tileset,
object footprints, essential site approaches and the actual navigation grid.
Naval generation also validates harbor transitions and the navigable sea
network. A world that cannot satisfy these requirements reports an error at
generation rather than starting with inaccessible required content.

Generated saves embed a versioned recipe and content fingerprint. Loading
regenerates the immutable world, verifies its identity and fingerprint, then
restores mutable objects, ownership, fog, turn state and any battle. For naval
games this includes hero ship state and queued travel, including a voyage
paused at sea. Harbors are reconstructed from the same recipe and covered by
the generated document's fingerprint. No separate generated map file is needed.

Version 6 records terrain elevation in its generated-map fingerprint.
Movement still follows terrain and road costs. Saves from each version
regenerate with their original rules. Missing recipe fields, unsupported
versions or incompatible generated content produce a load error.

Ordinary campaign and custom maps retain their existing behavior. Generated
games use their recipe and do not export original-editor `.map`/`.ebm` packages.

## Validation and reproducible checks

Run with Godot 4.8 from the repository root. The first command imports a fresh
checkout and builds its global class cache. Use a separate user-data directory
for save and UI checks so your normal preferences remain separate.

```sh
godot --headless --editor --path game --quit
godot --headless --path game --script ../tools/first_random_map_check.gd
godot --headless --path game --script ../tools/first_random_map_shapes_check.gd
godot --headless --path game --script ../tools/first_random_map_ui_check.gd
godot --headless --path game --script ../tools/first_random_map_roads_check.gd
godot --headless --path game --script ../tools/first_naval_check.gd
godot --headless --path game --script ../tools/first_naval_battle_check.gd
godot --headless --path game --script ../tools/first_naval_exploration_check.gd
godot --headless --path game --script ../tools/first_naval_visuals_check.gd
```

For multiplayer, set both `DEMIURGES_LADDER` and `DEMIURGES_RELAY` to a
local server and run the following with installed game data. Add
`--relay=ws://127.0.0.1:8787/relay` to exercise a local room-code server.

```sh
godot --headless --path game --script ../tools/strategic_check.gd -- --only=room --el1=/path/to/Etherlords
godot --headless --path game --script ../tools/strategic_check.gd -- --only=random --el1=/path/to/Etherlords
godot --headless --path game --script ../tools/strategic_check.gd -- --only=readiness --el1=/path/to/Etherlords
```

For a short iteration with installed game data, run the sample check from
the repository root. Start with `--quick` for three four-player maps
that fit on their first layout (Frontier, Delta and Archipelago), or
give one recipe to investigate a particular opening. Omit both for a
separate eight-map sample that also exercises retries. The tool builds
each map once per run and checks its movement grid, supplies, harbor access,
guarded routes, site spacing and frontier list.

```sh
python tools/first_random_map_sample.py --godot godot --quick --max-site-gap 3 --max-free-prizes 0
python tools/first_random_map_sample.py --godot godot --scenery 0 --repeat --max-site-gap 3 --max-free-prizes 0 ring:new-year:64 archipelago:new-year:64 lakes:new-year:64
python tools/first_random_map_sample.py --godot godot --version 18 --scenery 1 frontier:212:96
python tools/first_random_map_sample.py --godot godot --quick --json quick.json
python tools/first_random_map_sample.py --godot godot --match quick.json
python tools/first_random_map_sample.py --godot godot --json before.json
python tools/first_random_map_sample.py --godot godot --match before.json
python tools/first_random_map_sample.py --godot godot --jobs 2 --json sample.json peninsulas:sweep-8:64 archipelago:sweep-2:96
python tools/first_random_map_sample.py --godot godot --max-site-gap 3 --max-free-prizes 0 conquest:sweep-5:64 delta:sweep-1:96 delta:sweep-6:96
```

On Windows use the Godot console executable. The runner also accepts the
`GODOT` environment variable. It reads the game's configured Etherlords I
path unless you supply `--el1 /path/to/Etherlords`. Each result includes a
fingerprint, generation time, generator version, scenery setting, number
of ring guards, free starting sites and clearing sizes. Version 19 also
reports the measured land cover. `--match` uses each saved recipe's
version and scenery unless overridden. Reports from the old sampler
use version 18. The mine gap is the largest difference in walking steps
between players for the same frontier mine. The JSON report lists the steps
for every mine and player, ignoring actors that can move or be defeated.
To catch long detours, the sample fails if a gap exceeds half the map width.

`home` counts the designated starting sites and scrolls. `all` includes
every site a player can visit before combat. `--max-site-gap` limits the
difference between the largest and smallest `all` counts. Use
`--max-free-prizes 0` to flag a reachable Rare or Unique shop or artifact.
These two limits are optional for the sampler. For naval maps it also
counts the harbor landings the hero can walk to after clearing just the
starter gates. Fewer than two fails the sample. A failed batch leaves
any previous JSON report in place.

For a speed change, save a report before editing and
run `--match` afterward. It builds each recorded recipe once, fails if a
fingerprint changes and compares median generation times. You can list a
subset of those recipes after the report name. For a layout change, use
`--repeat` to check that two fresh builds agree. To debug a single case
directly, use the same recipe with the main check.

```sh
godot --headless --path game --script ../tools/first_random_map_check.gd -- --only=sample --case=peninsulas:sweep-8:64
godot --headless --path game --script ../tools/first_random_map_check.gd -- --only=matrix --part=0/4
godot --headless --path game --script ../tools/first_random_map_shapes_check.gd -- --quick --only=matrix --part=0/4
godot --headless --path game --script ../tools/first_random_map_stress_check.gd -- --part=0/4
```

Parts are numbered from zero. Run parts `0/4` through `3/4` for full coverage
of a four-way split. Omitting `--part` runs the whole selected section.
The main property suite also accepts `-- --stress` and an installed-content
pass with `-- --el1=/path/to/Etherlords`. The shape suite supports `-- --quick`
for a smaller matrix. `first_naval_check.gd -- --runtime-only` skips its
generated save section during focused runtime development.

The automated suites execute the real generator, grid, director, AI, fog,
save and duel code using synthetic content. The fog exploration check starts
the foreign island and its objective unseen, then requires actual AI sailing,
landing and capture through normal day turns. Battle checks prepare and play
EL1 duels for open-water and harbor-edge encounters.

The installed-content pass exercises real terrain, table definitions,
navigation and checkpoint regeneration. On its land and naval placement
samples it checks working forts, complete starts, access through the
home gates and separation between rivals. It rejects creatures within two
cells of one another. It also checks that no more than 30% of creatures
have a neighbor within three cells and no more than 25% of major sites
have another site within one empty cell. These are limits on individual
test maps. The mission survey above compares distributions across maps.

Pass `-- --el1=/path/to/Etherlords` to `first_random_map_ui_check.gd` to
test the entry point in the installed game's Single Mission menu.
