# Etherlords I stock map survey

This survey measures the 37 original Etherlords I missions so that random maps
can follow the same layout. It covers 20 campaign, 7 single and 10
multiplayer missions. The original measurements below informed version 13
(`EL1R13:`). The [version 19 comparison](#version-19-comparison) covers
the current scenery settings, guards and travel between shops and portals.
The [version 18 comparison](#version-18-comparison) describes the earlier
layouts and the camera tests.

Run the survey with `tools/first_map_survey.gd`:

```
godot --headless --path game --script ../tools/first_map_survey.gd -- --maps=stock --out=<dir>
godot --headless --path game --script ../tools/first_map_survey.gd -- --maps=generated --presets=frontier,lakes --seeds=212,audit-7 --size=128 --out=<dir>
```

The script writes one JSON file per map. `--png=<dir>` also saves a
schematic of each map, with walkable tiles of clearance 2 in yellow and 3 or
more in orange. All figures use the mission-start state at the middle
difficulty and count land tiles only, so sea on naval maps is excluded.
Values are given as mean [minimum–maximum] over maps unless marked otherwise.

## Definitions

- **Scenery cover** is the share of land tiles occupied by the footprint of
  a decorative prop, such as a tree, rock, bush or crater.
- **Clearance** of a walkable tile is its distance to the nearest blocked
  tile, counting diagonal steps. A clearance of 0 or 1 means the tile lies in
  a passage at most about three tiles wide.
- **Zones** use walking steps from the nearest castle: home is up to 15
  steps, mid is 16–30 steps and far is beyond 30.
- **Creature level** comes from the creature's roster definition at the
  middle difficulty.

## Stock missions

| Measure | Campaign | Single | Multiplayer | All stock |
| --- | ---: | ---: | ---: | ---: |
| Map side | 74 [20–120] | 80 [40–120] | 92 [40–160] | 80 [20–160] |
| Water % of map | 5.5 [0–19.5] | 15.4 [0–32] | 13.8 [0–32.8] | 9.6 [0–32.8] |
| Road % of land | 3.1 [0–8.4] | 6.7 [0–12.2] | 5.3 [0–10.3] | 4.4 [0–12.2] |
| Scenery props per 1000 land | 96 [0–204] | 179 [88–275] | 139 [74–237] | 123 [0–275] |
| Scenery cover % of land | 35 [0–55] | 54 [44–65] | 45 [36–61] | 41.5 [0–65] |
| Mean prop footprint, tiles | 4.7 | 5.5 | 4.9 | 4.9 [0–8.4] |
| Mean scenery cluster, tiles | 37 | 54 | 52 | 44 [0–138] |
| Largest scenery cluster, tiles | 769 | 437 | 391 | 604 [0–2110] |
| Walkable tiles with clearance ≤ 1 | 66% | 77% | 80% | 72% [19–93] |
| Walkable tiles with clearance ≥ 4 | 12.6% | 0.0% | 0.0% | 6.8% |
| Widest open spot (clearance) | 6.3 | 3.1 | 3.2 | 4.9 [2–18] |
| Castle-to-castle route / straight line | 1.3 | 1.7 | 1.3 | 1.4 [0.9–2.0] |
| Narrow share of castle routes | 74% | 79% | 83% | 79% [66–92] |
| Creatures per 1000 land | 10.1 [1.2–27.9] | 8.4 [6.8–9.6] | 11.7 [7.9–23] | 10.2 [1.2–27.9] |
| Mines per 1000 land | 1.8 | 2.1 | 3.5 | 2.3 [0–6.3] |
| Resource piles per 1000 land | 4.0 | 1.4 | 4.5 | 3.7 [0–14.2] |
| Service buildings per 1000 land | 4.9 | 8.5 | 5.8 | 5.8 [0–12.4] |
| Gap to nearest creature, tiles | 5.0 | 6.4 | 5.8 | 5.4 [2–8] |
| Gap to nearest site, tiles | 3.9 | 4.9 | 4.1 | 4.2 [3–5] |

Campaign missions are the most varied, from small scripted arenas to large
open plains. Single and multiplayer missions follow one consistent pattern.
The large open areas counted in the campaign column come from a few story
missions.

### By zone

| Zone | Land share | Creatures / 1000 | Sites / 1000 | Scenery cover | Road % |
| --- | ---: | ---: | ---: | ---: | ---: |
| Home | 36% | 9.2 | 15.9 | 38% | 5.1 |
| Mid | 31% | 10.6 | 17.8 | 43% | 5.1 |
| Far | 33% | 10.0 | 17.5 | 45% | 4.1 |

Density barely changes with distance. Starting areas are slightly more open,
but they are not empty clearings.

### By ground

| Ground | Land tiles | Scenery cover | Creatures / 1000 | Sites / 1000 |
| --- | ---: | ---: | ---: | ---: |
| Red (Chaots) | 72,724 | 62% | 6.5 | 13.7 |
| Green (Vitals) | 78,867 | 45% | 8.9 | 16.3 |
| Black (Synthets) | 64,875 | 42% | 9.7 | 18.3 |
| Blue (Kinets) | 27,849 | 24% | 15.9 | 20.2 |

Red ground is a crowded rock maze. Blue ice fields are the most open and hold
the most creatures for their area.

### Creatures

Across 2,251 stock creatures:

| Steps from castle | Count | Median level | Mean level |
| --- | ---: | ---: | ---: |
| ≤ 10 | 308 | 2 | 2.8 |
| 11–20 | 501 | 4 | 3.7 |
| 21–30 | 491 | 4 | 4.5 |
| 31–45 | 480 | 5 | 5.1 |
| > 45 | 471 | 6 | 5.4 |

- 49% stand within two tiles of a site.
- 26% stand on or beside a road.
- 59% stand in a passage with clearance ≤ 1.
- 37% match the faction of their ground.
- The median distance from a castle is 27 steps.

### Scenery

The most common prop families are Green forest, Green stone, Green bush,
Blue pine, Red bush, Black stone, Red stone, Black bush, Black tree and
neutral rock. Stock ground is flat: the original missions have no relief.

Prop names follow the art sets, not the ground they stand on. The dark Chaot
ground carries the neutral grey rock stacks (`rock_1`–`rock_8`), black trees,
black hills and some ice ridges (`Blue_rock1_*`). The tan Synthet ground
carries the `Red_rock`, `Red_Stone` and `Red_Bush` props. Grass carries green
forest and the green crags (`GreenRock*`), and snow carries blue pines, ice and
a few snowy ridges.

Large props shape the maze. Cliffs and rocks with a span of five tiles or more
make up 50% of all scenery cover: 62% on dark ground, 44% on tan, 33% on grass
and 8% on snow. Their footprints interlock, so they form continuous walls
rather than separate boulders. By footprint area, the remaining cover is 25%
props three to four tiles across, 18% two-tile props and 8% single tiles.
`STOCK_SCENERY` in the generator lists each ground's prop mix by share of cover.

## Derived rules

1. Keep the ground level. Shape the land with scenery and water, not hills
   and valleys.
2. Fill about 40% of the land with scenery, joined into masses of tens to
   hundreds of tiles. The walkable land between them forms veins two to four
   tiles wide. About 70–80% of walkable tiles should lie in a passage.
3. Vary the density by ground. Red is the densest, Blue the most open, and
   Green and Black sit in between.
4. Keep open areas small. Outside story missions, the widest open spot has a
   clearance of three to five.
5. Let roads merge into a sparse network covering about 4–5% of the land.
   Routes between castles wind, at about 1.4 times the straight distance.
6. Place about 10 creatures per 1000 land tiles evenly across home, mid and
   far ground. Put most of them in passages, many beside sites and about a
   quarter on roads.
7. Raise creature levels with walking distance, from about 2–3 near a castle
   to 5–6 far away.
8. Place about 16–18 interactable sites per 1000 land tiles, about four tiles
   apart.

## Roads

Twenty-six of the 37 stock missions have roads. The road bytes only set
movement cost and the minimap colour; the game draws no road surface.
Instead, about three in four road tiles carry the climate's path ground on
their corners (kind 0 on grass, 4 on snow, 8 on red ground and 12 on tan
ground), and the tile blending shows that as a soft band. On snow and tan
ground the path ground looks almost the same as the field around it.

Stock roads are one tile wide and climb diagonals as staircases; 44% of
their tiles are turns. They branch rarely: 3% of road tiles are junctions,
and a map holds 20 to 40 separate road pieces, the largest 60 to 180
tiles long.

Version 13 paints its roads the same way. It breaks the network into 10 to
30 pieces per map, the largest 55 to 105 tiles long, and drops short side
spurs. Then 34% of its road tiles are turns and 4% are junctions.

## Comparison with generated maps

Each figure is first measured per map, as a share of that map's land, and
then summarised as the median [lowest–highest] over maps. That keeps a large
map from outweighing a small one. Stock figures come from the 17 single and
multiplayer missions; the story missions of the campaign are left out. The
generated figures come from version 13 maps for all 11 presets at each of the
four sizes (64, 96, 128 and 160 tiles), three seeds each: 132 maps, all of
which generate.

| Measure, per map | Stock | Version 13 |
| --- | ---: | ---: |
| Scenery cover % of land | 47.8 [36–65] | 51.2 [29–68] |
| Walkable tiles with clearance ≤ 1 | 80.7% [68–91] | 82.6% [78–87] |
| Walkable tiles with clearance 2 | 18.8% [10–30] | 16.8% [13–21] |
| Walkable tiles with clearance ≥ 3 | 0.8% [0–3.5] | 0.6% [0.1–1.9] |
| Widest open spot (clearance) | 3 [2–5] | 3 [3–4] |
| Narrow share of castle routes | 81% [67–91] | 85% [74–97] |
| Mean scenery cluster, tiles | 32 [10–138] | 45 [11–156] |
| Mean prop footprint, tiles | 5.1 [2.2–7.9] | 3.1 [2.0–3.9] |

Cover rises with map size: 37% at 64 tiles, 49% at 96, 53% at 128 and 57% at
160. The water presets sit lower (39–47%) because harbors, quays and coasts
keep their ground open.

Further measures, pooled over the maps:

| Measure | Stock | Version 13 |
| --- | ---: | ---: |
| Walkable tiles in a one-tile corridor | 9.7% | 10.8% |
| Walkable tiles in one-tile runs of three or more | 0.4% | 0.9% |
| Cover from single-tile props | 7.7% | 19% |
| Cover from props spanning 5–8 tiles | 47% | 32% |
| Creatures with one of their kind within ten tiles | 3.2% | 0.3% |
| Walkable share of land 3–4 tiles from a castle | 57% | 49% |
| Walkable share of land 10–14 tiles from a castle | 44% | 43% |

### Ground under objects

The stock missions paint the ground by what stands on it. On grass, 91% of
the corners under trees are forest soil (kind 2), rocks stand on cobbles
(kind 3) or grass, and the open ground is plain grass (kind 0, 73%). Red
ground puts rocks on kind 11 and trees on kind 9; tan ground puts rocks and
trees on the brown kinds 15 and 14; snow keeps rocks and pines on snow
(kinds 4 and 5) or ice (18), and lays about a quarter of its pine stands on
brown or dark earth. Forts stand on brick (kind 6). Version 13 follows the
same shares, so forest masses read as dark ground with a lighter rim. The
exception is snow: version 13 lays about 60% of its pine stands on brown or
dark earth, against a quarter in the stock missions, because its snow is
denser and the sparse pine models alone would make a blocked stand look like
open snow. Version 14 keeps every prop on the ground of its own art set: it
drops the stock maps' strays from each ground's mix (snow pines among the tan
ground's cacti, snowy rocks on red ground), lays deep snow and ice under its
pine stands instead of earth, and lets a prop stand only where every corner
under its solid cells has its climate.

### Castle approaches

Counted from each castle's walls, by the side the castle faces, the stock
missions keep one side clear: the wall opposite the row where recruits
appear. In 99 of the 114 stock castles, no site, resource pile or creature
stands within eight rows of it, across the width of the walls, and 62 have no
scenery there either. The other sides are busier: within eight rows, 59%
of the castles have a site or creature before the stairs of the castle
model, half behind the walls and four in five along the recruits' row.
Version 13 keeps sites and creatures eight rows from both the clear side and
the stairs, the side the camera shows as the front. They also stay five rows
from the back wall, which the tall castle model overhangs from the camera,
and three rows from the recruits' row. Of 336 castles on 88 sample maps, only a few on
crowded 64-tile island maps have a starting mine or shop closer than that.

Known differences in version 13:

- Large cliffs make up less of the cover (32% against 47%), and more of it
  comes from single-tile props (19% against 8%). Mass edges are irregular, so
  many gaps fit only small props.
- Cover runs a few points higher on the larger land maps, mostly from the
  masses between the narrow lanes.
- Creatures within ten steps of a castle are about one level stronger than
  in the stock missions.
- The back and sides of a castle are kept clearer than in the stock missions.

## Version 18 comparison

The original sample has 17 standalone missions and 59 playable castle
starts. It excludes scripted campaigns and four off-map placeholders.
Both generated samples cover 11 presets at their default sizes with the
same six seeds, for 66 maps and 252 starts per build. The earlier sample
is the first version 18 comparison build. Changes to layout selection
can change which faction starts at a given castle.

### What the first fight opens

| Measure | Originals | Earlier v18 | Current v18 |
| --- | ---: | ---: | ---: |
| Walkable cells before combat, median | 117 | 213 | 119 |
| Middle half of those areas | 79–271 | 170–313 | 90–154 |
| Sites before combat, median | 3 | 6 | 4 |
| Sites after at most one level-one win, median | 4 | 14 | 14 |
| Sites after at most one win of any level, median | 9 | 15 | 14 |
| Sites after any number of level-one wins, median | 4 | 18 | 16 |
| Starts gaining a prize with one level-one win | 0/59 | 146/252 | 1/252 |
| Starts gaining a prize with one win of any level | 33/59 | 201/252 | 3/252 |

The openings look similar in size at the median. The originals range
from cramped outposts to very large territories. The generator provides
a more uniform start. Each castle has three piles and a recruitment
scroll within reach. All 448 pairs of castles linked by land in the
current sample require a fight.

The largest gameplay difference comes after a hero defeats an exit
guard. One victory often opens several mines, scrolls and production
sites. The median difference between players on the same map after one
level-one win is 6.5 sites, compared with three in the originals. On
Conquest `b2`, the four totals are 4, 14, 13 and 21. These counts describe
the most a player can reach by choosing an exit. Actual play also costs
movement and time.

Prizes include Rare and Unique sites and artifacts. None of the 872
generated prizes was accessible before combat. The Red start on
Archipelago `a1` is the only one that can gain a prize with a level-one
win. Tougher fights rarely give immediate access either. Heroes in the
originals have more chances to challenge one strong guard for a prize.

| Easiest land route to a prize | Originals | Earlier v18 | Current v18 |
| --- | ---: | ---: | ---: |
| Rare sites requiring at most level two | 28/109 | 350/504 | 85/504 |
| Unique sites requiring at most level two | 3/37 | 25/66 | 4/72 |
| Artifacts requiring at most level two | 5/68 | 44/247 | 1/252 |

For each prize reachable on foot, the survey takes the lowest peak guard
level on a route from any castle. The one-fight calculations instead try
each reachable guard separately. A surviving guard still holds any
shared cells. The best fight for increasing the site count can differ
from the one that earns a prize. The survey uses initial interception
zones and the game's land movement and coastal corner rules. It omits sea
crossings, moving guards, hero strength and the time it takes to fight.

Use `--progression` for the totals and `--reach-tiles` to also record the
cells before and after the chosen encounter. These overlays include
the hero's initial cell where applicable. That can add one cell to the
opening count.

### Revisiting the layout notes

| Ground and routes | Originals | Earlier v18 | Current v18 |
| --- | ---: | ---: | ---: |
| Castle wall to map edge, median cells | 1 | 24 | 4 |
| Scenery on land | 48.7% | 50.2% | 48.5% |
| Scenery within two rows of castle walls | 34.2% | 30.8% | 31.1% |
| Scenery footprint in spans of five or more cells | 48.8% | 44.5% | 42.0% |
| Water | 14.5% | 27.8% | 29.1% |
| Bends per 100 shore edges, median | 72.2 | 50.2 | 58.5 |
| Longest narrow straight run, median cells | 3 | 6 | 4 |
| Longest narrow diagonal run, median cells | 3 | 7 | 5.5 |
| Roads on land | 5.9% | 7.3% | 6.2% |
| Forts beside roads | 55.0% | 0.4% | 62.2% |
| Laboratories beside roads | 29.2% | 94.9% | 31.4% |
| Factories beside roads | 28.6% | 87.6% | 30.8% |
| Ether sources beside roads | 3.9% | 50.8% | 7.5% |
| Nearest creature, median cells | 6 | 5 | 5 |

The road check includes the building footprint and a one-cell margin.
Most factories and laboratories now sit off the roads. Forts are more
likely to mark a crossing. Long straight corridors are shorter, although
diagonal channels through the woods remain conspicuous. None of the
5,722 creatures had another within two cells.

The amount of scenery on land is close to the originals, but it forms
smaller groups. Many generated maps also have longer, smoother banks.
Six of the eleven presets use ships, so water coverage depends heavily on
the preset mix. The shore comparison excludes two originals without water.

All 294 groups of matching frontier mines had land routes. The median
difference between the shortest and longest walk was five steps. The
largest gap was on Lakes `212`, where the four walks took 31, 18, 34
and 33 steps. Matching mines still take unequal effort to reach.

### Quick comparisons

Run the stock survey once. Use a fresh directory for each generated
sample. The Python tool compares saved results in seconds and skips the
campaigns unless given `--campaigns`. Add `--json` for full precision.
`--spread` gives the 10th, 25th, 75th and 90th percentiles. It also
identifies the maps with the largest differences between players in
reachable cells and sites. This counts every visitable site, including
those outside the designated starting economy. Maps with fewer than
two playable castles are excluded from these two comparisons.

```sh
godot --headless --path game --script ../tools/first_map_survey.gd -- --maps=stock --progression --out=/tmp/el1/originals
godot --headless --path game --script ../tools/first_map_survey.gd -- --maps=generated --presets=frontier,lakes --seeds=212 --progression --out=/tmp/el1/trial
python tools/first_map_compare.py --spread /tmp/el1/originals /tmp/el1/trial
```

For the full set use
`--presets=frontier,conquest,crossroads,scarcity,quick,lakes,peninsulas,archipelago,inland_sea,delta,ring`
and `--seeds=212,b2,audit-7,c3,a1,placement-41`. Leave out `--size` to
use each preset's default. Use absolute output paths. The game must
already know the Etherlords I installation path.

### Comparing the adventure camera

Each castle has a view centred on its tower and another nine cells toward
the map centre. The sample contains 118 original views and 504 per build.
The centre view and map overview are excluded from the camera figures.

| Palette overlap with the original missions | Earlier v18 | Current v18 |
| --- | ---: | ---: |
| All castles | 88.5% | 92.7% |
| All approaches | 92.0% | 91.9% |
| Blue castles | 74.1% | 90.9% |
| Blue approaches | 79.4% | 85.6% |
| Green castles | 90.8% | 90.3% |
| Red castles | 88.3% | 87.8% |
| Black castles | 86.5% | 89.3% |
| Black approaches | 90.0% | 87.8% |

The clearest change is near Blue castles. Snow-covered pines and cliffs
now edge dark paths. Ice sheets break up the shore, with floating ice on
the water. These decorative models leave the movement grid unchanged.
Black ground has more visible patches of sand and stone, though some
approaches repeat the same small plants. The palette figures also show
that some views moved farther from the originals. They measure colour
frequencies and cannot tell whether a path leads somewhere interesting.

Castles sit nearer the edges. Nearly black pixels make up 16.8% of the
current castle frames compared with 0.1% previously and 28.5% in the
originals. The camera can see beyond the map boundary.

Captures use the installed Etherlords II shore objects when the gameplay
option is enabled. The current naval views include these objects. The
earlier camera sample showed the built-in piers. The first game's ice
remains visible with either setting.

The survey can write statistics, a top-down PNG and adventure views of
the same map in one pass. The camera uses the normal zoom with animation
paused. It needs a renderer. Use an off-screen window and the dummy audio
driver for a quiet run. Add `--views=p1,way1,mid` to capture player one's
castle, its approach and the map centre. Omit `--views` to include all
players. Use the same width in both runs. The default is 768 by 480 pixels.

```sh
godot --path game --resolution 64x64 --position -32000,-32000 --audio-driver Dummy --script ../tools/first_map_survey.gd -- --maps=stock --only=mmission01 --out=/tmp/el1/originals --frames=/tmp/el1/views/originals --reach-tiles --all-sightlines --png=/tmp/el1/top/originals
godot --path game --resolution 64x64 --position -32000,-32000 --audio-driver Dummy --script ../tools/first_map_survey.gd -- --maps=generated --presets=frontier --seeds=212 --size=96 --out=/tmp/el1/trial --frames=/tmp/el1/views/trial --reach-tiles --all-sightlines --png=/tmp/el1/top/trial
python tools/first_map_compare.py --frames --spread /tmp/el1/views/originals /tmp/el1/views/trial
python tools/first_map_compare.py --spread /tmp/el1/originals /tmp/el1/trial
```

Only the Python comparison of frames needs Pillow and NumPy. It groups
castle and approach PNGs by faction and view. Pixels with all three
channels at most three count separately because the camera sees black
beyond the map boundary. It groups the other colours into eight bins
per RGB channel. Each frame has equal weight. The overlap is the sum
of the smaller share in each bin across the two mean histograms.
Contrast averages absolute brightness differences between adjacent
visible pixels, both horizontally and vertically. The water surface
can vary slightly between captures.

With `--frames --spread`, the tool also compares each view with every
original view for the same faction and camera position. For an original
it skips views from the same mission. Each frame gets its own average
overlap. The tool reports percentiles across frames and identifies the
frame with the lowest average.

### Seeing the next objective

`--sightlines` tests the three assigned piles and first scroll at each
start, plus Rare and Unique shops and portals. Original missions have
no generator report. The survey uses up to three nearby piles and one
scroll within 16 cells of each castle and counts shared items only once.
`--all-sightlines` also measures every visible object on the map except
heroes and scenery. The camera uses temporary object indices because
original missions can have several objects with unset permanent IDs.

The camera centres on each subject. A 12 by 12 grid of rays through
its projected bounds tests the game's picking geometry. Of the rays
that hit the isolated model, how many still hit it among neighboring
objects? This checks obstruction by models. It omits fog, terrain and
the interface. The report lists any objects with no isolated hit
separately. Rotating the camera can change the result.

| Fully obscured / below half / total | Originals | Earlier v18 | Current v18 |
| --- | ---: | ---: | ---: |
| Starting pickups | 0 / 13 / 75 | 24 / 141 / 1,008 | 0 / 1 / 1,008 |
| Rare and Unique shops and portals | 0 / 3 / 156 | 0 / 14 / 618 | 0 / 0 / 618 |
| All measured objects | 59 / 276 / 3,370 | 307 / 1,296 / 14,433 | 9 / 153 / 14,627 |

The below-half column includes fully obscured objects. The hardest
starting pickup to see is on Ring `c3` at (109, 109), with 19 of 56 rays
clear. Five creatures and four laboratories were completely hidden at
this angle. No starting pickup, advanced shop or portal was hidden
completely. Use `--views=pickup`, `--views=shop` or `--views=object`
with `--frames` to inspect the least visible subject of each kind.

## Version 19 comparison

The sample uses all 11 presets at their default sizes, with seeds `212`
and `audit-7`. Each setting has 22 maps per version. The table gives
medians across those maps after all placement and access checks. Narrow
ground is the share of walkable tiles with clearance 0 or 1.

| Version | Scenery | Land covered | Narrow ground | Creatures per 1,000 land tiles |
| --- | --- | ---: | ---: | ---: |
| 18 | Minimal | 0.0% | 30.4% | 22.3 |
| 18 | Normal | 48.6% | 82.4% | 10.8 |
| 18 | Dense | 50.1% | 83.0% | 10.7 |
| 19 | Minimal | 26.3% | 58.4% | 9.9 |
| 19 | Normal | 34.3% | 63.8% | 9.0 |
| 19 | Dense | 42.4% | 71.8% | 8.4 |

In version 18, Minimal skipped the woods that divide regions and the
extra open ground raised the creature quota. Normal and Dense shared
the same woodland plan. Dense could even leave more open space on a
given seed. Cover rose with both changes of setting on 17 of the 22
preset and seed combinations in version 18 and all 22 in version 19.

In version 19 each of the 4,834 guards held a site, a crossing or an
approach. No starting position had more than three extra sites in reach
before the first fight compared with another player on the same map.
All 504 Common and 252 Rare shops were within a day and a half of a
portal, counting movement points from the nearest accessible edge with
creatures cleared. Of the 60 Unique shops, 21 were farther away.

To repeat the comparison, run the command below once per version,
changing both `--version` and `--out`. Match the files by preset, seed,
size and scenery. The final suffixes `_s0`, `_s1` and `_s2` identify
Minimal, Normal and Dense. The selected layout can vary when a change
of scenery would give one player a large advantage.

```
godot --headless --path game --script ../tools/first_map_survey.gd -- --maps=generated --presets=frontier,conquest,crossroads,scarcity,quick,lakes,peninsulas,archipelago,inland_sea,delta,ring --seeds=212,audit-7 --scenery=0,1,2 --version=19 --progression --out=<dir>
```

### Visibility on the same 66 maps

For the camera test, omit `--headless` and add
`--frames=<dir> --width=1280 --views=object --all-sightlines`.
Each image centres on the object with the lowest share of clear rays.
The full count now includes starting heroes. The below-half column
includes completely hidden objects. No isolated hit means the model
could not be measured and is excluded from the other counts.

| Subjects | Fully hidden | Below half | Measured | No isolated hit |
| --- | ---: | ---: | ---: | ---: |
| Starting pickups | 0 | 0 | 1,008 | 0 |
| Rare and Unique shops and portals | 0 | 0 | 618 | 0 |
| All subjects | 0 | 8 | 14,178 | 0 |
