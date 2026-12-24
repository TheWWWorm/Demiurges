# Allods duel playtest

I tested the [local Evil Islands mode](allods.md) in both Etherlords editions. The games used the Godot combat engine. I made the decisions in one seat for 34 guided games. In 4,976 additional games on the current build, the computer played both seats with the same search settings. No human players took part, so the notes on enjoyment are provisional.

The [eighteen playable turns](allods.md#play-a-saved-turn) let you take over nine of the guided duels and one automated game that came down to a single health point. Try the four-blocker defence in E1 or the one-ether Crossbow in E2 before reading the outcomes.

[Current results](#current-build) · [Guided games](#what-the-choices-felt-like) · [Model sizes](#battlefield-scale-and-controls) · [Test method](#how-to-read-the-numbers) · [Earlier builds and experiments](allods-playtest-history.md)

## Which book to try

- **First game** — Zak’s starter shows how a death can pay. A lost Goblin Lookout draws a card, a lost Wisp leaves a Fire Arrow, and the Hyena grows each time. It also has two runes: for 3 ether the Fire Arrow deals 4 damage, for 2 Fireworks rests every ready guard of 2 power or less.
- **Long game** — Try Babur against the Hermit. A Tunnel Golem can guard without orders. Spending an enchantment allows it to attack and stay ready. Big Shell stops it again. The Hermit has reasons to save ether for Ingos Lightning even while Babur’s army grows. Babur won 50 of 80 games in the latest test. The health lead changed sides in 63 of them.
- **Timing** — Fayrakh against Rinas. A ready Crystal Banshee can shoot, receive Battle Haste and shoot again for three ether total. The second shot can hit a new target. Resting the Banshee also exposes it to the White Unicorn. In the latest test Rinas won 39 games and Fayrakh won 41. Try both starting orders.
- **LiA** — Kir against Kholai. Teleportation on the Zombified Scholar can give you two cards when it dies. Kholai’s Ancient Curse can banish it instead. Check the end of the card row before the return, as the turn-end trim can cost you two other cards.

## Current build

### How much play is there after the opening?

All 91 pairings of the fourteen advanced books played four fresh deals per edition. Each deal was played in both starting orders. I compared 23,643 saved and restored positions across those 1,456 games.

| Edition | Median turns | First player won | Health lead changed | Two playable spells | Passed attack | Both cast a 6+ spell |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| E1 | 17 | 410 / 728 (56.3%) | 78.3% | 88.3% | 4.7% | 640 / 728 |
| E2 | 16 | 394 / 728 (54.1%) | 78.3% | 87.5% | 5.0% | 635 / 728 |

Both leaders summoned a creature by their own third turn in 1,443 games. Both attacked in 1,451. Someone blocked in 1,386, and both sides blocked in 846. Every player got to attack or block. Both sides played at least one spell costing six or more in **1,275 games**. The winner finished on five health or less in 346 games and recovered from ten or more health behind in 270. No game ended before turn ten.

**The first player still has an advantage.** The player who started won 804 games (55.2%). In games with two base Evil Islands books, the starting player won 254 of 440 in E1 and 244 of 440 in E2. Across the whole field, the estimated standard error for the first-player percentage is about 1.7 percentage points in E1 and 1.6 in E2. This treats a deal with its two starting orders as one unit and accounts for the different pairings.

Across the 728 deals the same book won both starting orders on 400 deals. The first player won both on 202 and the second player won both on 126. A rematch with the same deal and the opposite starting order changed the winning book 45% of the time.

**The very long games still involved the Hermit.** All eight games that reached turn 40 featured that book, down from 27 on the previous build’s different deals. Kir and the Hermit played the two longest games, one in each edition. Each ended with one health separating the two sides. Only two games in the entire field had three consecutive passes on the same player’s attacks, one by Kir and one by Firez.

### Which books reached their signature play?

Each advanced book played 104 games per edition in the field and 40 per edition against the original advanced presets. The last column counts games in which the named event happened at least once, out of 208 field appearances per book. The two editions use different book sizes, so their starting lists differ.

| Book | E1 field | E2 field | E1 presets | E2 presets | Signature play | Games |
| --- | ---: | ---: | ---: | ---: | --- | ---: |
| Zak | 58.7% | 52.9% | 62.5% | 55.0% | Teleportation brought back a creature | 102 |
| Eila | 51.0% | 47.1% | 42.5% | 50.0% | A Shaman strengthened an ally already on the field | 184 |
| Babur | 51.9% | 49.0% | 47.5% | 47.5% | An equipped Golem attacked | 194 |
| Naya | 55.8% | 38.5% | 45.0% | 52.5% | A Hyena grew after another creature died | 184 |
| Airy | 55.8% | 40.4% | 52.5% | 55.0% | A flyer attacked | 208 |
| Kharad | 42.3% | 52.9% | 35.0% | 52.5% | A creature with Quiet Steps attacked alone | 75 |
| Hermit | 59.6% | 67.3% | 42.5% | 52.5% | Ingos Lightning hit at least two attackers | 86 |
| Rinas | 44.2% | 46.2% | 37.5% | 52.5% | A Unicorn targeted a resting creature | 109 |
| Kholai | 49.0% | 49.0% | 45.0% | 60.0% | The Claw discounted a major spell | 195 |
| Fayrakh | 50.0% | 65.4% | 60.0% | 52.5% | The same Banshee shot twice in one turn | 49 |
| GoGo | 46.2% | 47.1% | 40.0% | 35.0% | Goblin Doll weakened at least two attackers | 136 |
| Kir · LiA | 49.0% | 38.5% | 60.0% | 62.5% | The Rod returned a creature | 186 |
| Firez · LiA | 36.5% | 51.9% | 35.0% | 62.5% | A creature revived by the Scroll attacked | 129 |
| Kel · LiA | 50.0% | 53.8% | 45.0% | 55.0% | An already wounded Pyatak attacked | 132 |

A Shaman found another ally to strengthen in 184 of Eila’s 208 games. Teleportation brought a creature back in 207 of Zak’s and Kir’s combined 416 games. A ready Banshee shot twice in 49 of Fayrakh’s games, and a Crossbow fired in 25. These are counts of games, so a game can contribute to both totals.

**Where to watch the balance** — The Hermit won 132 of 208 against other island books, the most in both editions. His E2 results stayed high even after the second Big Shell came out. Fayrakh’s 68 E2 wins are worth following too, though the previous E2 field produced 47 on other deals. At the other end, Firez had just 38 wins in E1. Kir and Naya each had 40 in E2. Four deals per opponent can swing a percentage sharply.

### Original factions

I tested all 14 advanced books against five original advanced presets per faction in each game. Each pair played one deal twice, changing which player went first. The originals kept their own training and artifacts. There was one draw when the Hermit faced the second Chaot book in E1. The median was 18 turns in each edition.

| Original opponent | E1 Allods wins | E2 Allods wins |
| --- | ---: | ---: |
| Synthets | 50 / 140 (35.7%) | 65 / 140 (46.4%) |
| Kinets | 67 / 140 (47.9%) | 80 / 140 (57.1%) |
| Vitals | 75 / 140 (53.6%) | 83 / 140 (59.3%) |
| Chaots | 68 / 140 (48.6%) | 70 / 140 (50.0%) |
| **All twenty presets** | **260 / 560 (46.4%)** | **298 / 560 (53.2%)** |

The E1 Synthets were the hardest group to beat. The islands did better against every E2 faction than against its E1 counterpart. Kir won 49 of 80 against the originals despite coming last across the combined island field. The Hermit won 38 of 80. GoGo had the hardest time with 30. Single preset results are particularly sensitive to the single deal per pairing in each edition.

The original opponents produced more long games. Nineteen E1 games and 34 E2 games reached turn 40. The three longest E1 games all involved the fourth Kinet book. In 48 E1 games and 39 E2 games at least one player passed three consecutive attacks without doing anything.

### E2 Vitals

Each Vital preset played 28 games against the island leaders. The Mantis book won eight and attacked in 20. It passed without acting on 27.2% of attack phases. [The Vital opening](#the-vital-opening) compares what happens on the same deals with and without the AI change.

| Vital preset | Won | Attacked at least once | Passed attack | Median turns |
| --- | ---: | ---: | ---: | ---: |
| G2 | 18 | 28 | 3.5% | 17.5 |
| G3 · Mantis | 8 | 20 | 27.2% | 15 |
| G4 · Bee | 6 | 25 | 6.7% | 14 |
| G5 · Tick | 4 | 26 | 2.4% | 15 |
| G52 | 21 | 27 | 10.0% | 18 |

The Tick player was active and still lost 24 times. For a more challenging original Vital opponent I would try G2 or G52.

### Recommended duels

I tested the table’s suggested pairings on 20 new deals per edition. Each deal was played in both starting orders. Rinas against Fayrakh would be my first choice for a game with several turns to change the outcome. Both players always cast a spell costing six or more, the health lead changed sides in 78 of 80 games and the two books finished close to even in both editions. Eila against Kharad usually ended in about 13 turns, with the lead changing hands in 68 games. Babur and the Hermit gave the longest games. Starting order mattered most in Kharad against the Hermit, where the first player won 57 of 80 despite a 39–41 split between the books. Of their 40 paired deals, 21 went to the starting player both times and four went to the second player both times.

| Pair | Left wins E1 | Left wins E2 | Median turns E1 / E2 | First player won | Health lead changed | Both cast a 6+ spell |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Zak vs Naya | 25 / 40 | 30 / 40 | 19.5 / 19 | 51 / 80 | 58 / 80 | 74 / 80 |
| Eila vs Kharad | 22 / 40 | 24 / 40 | 13.5 / 13 | 50 / 80 | 68 / 80 | 65 / 80 |
| Babur vs Hermit | 24 / 40 | 26 / 40 | 21 / 19.5 | 52 / 80 | 63 / 80 | 80 / 80 |
| Naya vs Airy | 13 / 40 | 21 / 40 | 17 / 17 | 40 / 80 | 58 / 80 | 73 / 80 |
| Kharad vs Hermit | 20 / 40 | 19 / 40 | 18 / 17 | 57 / 80 | 57 / 80 | 80 / 80 |
| Rinas vs Fayrakh | 19 / 40 | 20 / 40 | 17.5 / 16 | 35 / 80 | 78 / 80 | 80 / 80 |
| Babur vs Kholai | 20 / 40 | 16 / 40 | 17 / 18 | 48 / 80 | 73 / 80 | 80 / 80 |
| Naya vs GoGo | 27 / 40 | 25 / 40 | 15.5 / 15 | 40 / 80 | 65 / 80 | 70 / 80 |
| Kholai vs Kir | 12 / 40 | 17 / 40 | 20 / 19.5 | 39 / 80 | 67 / 80 | 80 / 80 |
| Firez vs Kel | 23 / 40 | 16 / 40 | 15 / 13.5 | 35 / 80 | 47 / 80 | 44 / 80 |

### Base installation, Smart and the collection

- With Evil Islands alone, all 55 distinct pairs of advanced books played twice per edition. In E1 the starting player won 65 of 110 and both players cast a spell costing six or more in 103. In E2 those counts were 54 and 96. The [starter test](#zaks-first-research-purchase) also ran without LiA.
- On Smart, the first player won 104 of 182 in E1 and 94 of 182 in E2. The median was 18 turns in each edition. Each pairing used one deal, played in both orders.
- The collection test used six edited books against the field. Including those games, all **82 cards and 20 rune casts** appeared in each edition. Some of them are rare. The computer cast Paralyse with Extra Duration six times per edition. That is enough to confirm the combination works, but too few games to estimate its strength.

I recorded **4,976 games** across these eight series and verified **83,195 saved positions**. One game ended in a draw. Every game finished before the 120-turn limit. In 12 games the host’s existing AI guard caught 13 proposed block changes that would have repeated a position in the same phase. The search reconsidered the move with the current blocks in place. No game stalled.

### Zak’s first research purchase

This test and the field test below used the first starter: four each of Goblin Lookout, Forest Spearfighter, Fire Arrow and Joon Gauntlets.

I played the same 256 starter games twice, exchanging **one Fire Arrow for one Traps Key** the second time. Each cell below shows Zak’s wins in 32 games. The first number uses the starter as supplied. The second uses the Key. Every opponent kept its actual starting skills and spell charges.

| Edition | Synthets | Kinets | Vitals | Chaots | All starters |
| --- | ---: | ---: | ---: | ---: | ---: |
| E1 | 10 → 5 | 18 → 30 | 18 → 15 | 18 → 13 | 64 → 63 of 128 |
| E2 | 23 → 20 | 9 → 27 | 16 → 11 | 16 → 9 | 64 → 67 of 128 |

The nearly identical totals hide a useful decision. Against the Kinets in E2 the Key removed at least one enchantment in all 32 games. On the same deals it turned 19 losses into wins and one win into a loss. Against the Synthets and Chaots in both editions it never removed an enchantment. Cutting Fire Arrow for a dead draw hurt. I kept Fire Arrow in the default book and left Traps Key available through research.

These are small, matched samples. The [larger starter test](#the-earlier-starter-in-the-first-field-test) also found the E2 Kinet matchup difficult and a large improvement there with the Key.

## Two changes to the prepared books

### A second Harpy for Zak in E1

The Harpy costs four and hits a creature when you cast it. The Spearfighter costs three and is a better early blocker. I tested which one should take the last place in the 15-card book, keeping both Fire Arrows. E2 already had room for all four creatures.

| Opponents | Games per list | Wins, two Spearfighters | Wins, two Harpies | Portal returned a creature | Two or more Harpy casts |
| --- | ---: | ---: | ---: | ---: | ---: |
| Island field | 104 | 35 | 48 | 67 → 62 | 17 → 88 |
| New deals | 156 | 60 | 79 | 92 → 95 | 40 → 141 |
| Original presets | 40 | 17 | 15 | 16 → 18 | 12 → 31 |

I chose the two Harpies for advanced Zak. He won 79 of 156 games on the new island deals, up 12.2 percentage points with a paired standard error of 4.8 points. The median stayed at 19 turns. Against the originals he lost two wins in a much smaller test. Across the two island samples Extra Targets was cast in 209 games, close to the previous 211. The second Harpy makes the portal combination easier to find. It can also save a game on its own, as in [Zak’s saved turn](allods.md#play-a-saved-turn).

### One Big Shell in the Hermit’s E2 book

The original list could lock down two large creatures. Players could often defend indefinitely while waiting for an answer. One Armadillo Mother in the four-ether slot gave the defender a body and left an equipment choice when she died. The second starting copy of Big Shell is gone. E1 was already using one.

| Opponents | Games per list | Hermit wins | Median turns | Reached turn 40 | Both players blocked | Ingos Lightning hit two or more |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Island field | 104 | 71 → 60 | 23 → 20 | 18 → 7 | 78 → 81 | 40 → 44 |
| New deals | 156 | 83 → 87 | 21 → 19 | 20 → 6 | 103 → 117 | 63 → 60 |
| Original presets | 40 | 20 → 23 | 23.5 → 23.5 | 11 → 10 | 20 → 21 | 12 → 15 |

The biggest improvement was the pace. The new deals averaged **3.5 fewer turns** with a paired standard error of 0.58. The share of the Hermit’s attacks starting with two playable spells rose from 75.4% to 80.7%. His opponent passed at least two consecutive attacks in four games, down from twelve. The Hermit cast the Mother in 145 games and Shell Bones in 73. His win rate went down in the first test and up in the second, so the case for changing the book rests on how it plays.

Against the original presets the Hermit still had ten games of 40 turns or more. The median stayed at 23.5. Seven games included three consecutive passes by a player, up from five. A long defensive game is still possible, particularly against an opponent using life gain.

Both tests played the same seed and both starting orders against all thirteen island rivals. The first test used four deals per pairing. The second used six new ones. The original opponent tests used one deal per preset. I kept Zak’s starter, E2 advanced Zak and the E1 Hermit unchanged.

The Harpy and Shell journal includes the earlier 4,752 games plus 912 additional games with the variants and their controls. All 5,664 finished before the turn cap. There were two draws and 100,558 save and restore comparisons.

## The Vital opening

The E2 Mantis opponent often passed with Channel and a creature it could pay for. Channel costs life and heals the opponent. The search could stop at the loss of health before considering the summon. Increasing a move’s priority helped little. On 28 fixed games, the Vitals went from attacking at least once in 11 games to attacking in 12.

I changed the computer’s decision in **Allods duels only**. In E2, when the normal AI would pass in either of its first two attack phases, it can use Channel if it has no army and no affordable untargeted summon. It checks the payment and the following summon on a copy of the position. It will spend at most a third of its life. The regular search takes over again after the payment. This uses the original card rules and leaves normal Etherlords matches alone.

I tested that decision on the same deals in a separate build, then on fresh deals against three original Vital books. Each row represents 28 games before and 28 after. Attack and early summon count games. Early means by the player’s third attack phase. Pass is the percentage of that book’s attack phases with no action.

| E2 Vital opponent | Wins | Attacked | Early summon | Pass | Median turns |
| --- | ---: | ---: | ---: | ---: | ---: |
| Mantis, initial deals | 0 → 5 | 11 → 21 | 11 → 24 | 54.9% → 29.6% | 13 → 16 |
| Mantis, fresh deals | 1 → 10 | 10 → 23 | 10 → 25 | 48.6% → 16.9% | 13.5 → 18.5 |
| Bee, fresh deals | 2 → 2 | 24 → 24 | 28 → 28 | 12.1% → 12.1% | 14 → 14 |
| G52, fresh deals | 16 → 20 | 27 → 28 | 23 → 28 | 13.1% → 6.2% | 18.5 → 18 |

This helped the Mantis player put up a fight. A rushed payment can still lose a game, particularly to a deck with direct damage. The Bee player was already fielding creatures. Its poor results have another cause. The [comparison setup](allods-playtest-history.md#repeating-the-older-tests) uses the earlier books. These are separate from the current journal.

## Zak’s starter

The present starter has three Goblin Lookouts, three Wisps, four Forest Spearfighters, a Hyena, four Fireworks, a Fire Arrow and two runes: *Extra Effect* for the Fire Arrow and *Extra Area* for Fireworks. E1 cuts one Wisp. Each entry is Zak’s wins in **32** games against one original starter, so single cells are rough.

| Edition | Synthets | Kinets | Vitals | Chaots | All starters |
| --- | ---: | ---: | ---: | ---: | ---: |
| E1 | 4 | 26 | 30 | 17 | 77 / 128 (60%) |
| E2 | 15 | 16 | 26 | 16 | 73 / 128 (57%) |

The computer cast a rune in 54% of the E1 duels and 80% of the E2 duels, nearly always the stronger Fire Arrow. The wider Fireworks need two small ready guards at once.

### The earlier starter in the first field test

Each entry is Zak’s wins in **128** games against one original starter. Each pair of games used the same seed and changed who acted first. The original starter kept its own level, skills and spell charges.

| Edition | Synthets | Kinets | Vitals | Chaots | All starters | First | Second |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| E1 | 30 | 54 | 69 | 81 | 234 / 512 (45.7%) | 55.9% | 35.5% |
| E2 | 106 | 39 | 74 | 57 | 276 / 512 (53.9%) | 59.8% | 48.0% |

Averaging the two starting orders within each seed and treating the four opponents separately gives a sampling error of about 2.3 percentage points in E1 and 2.2 in E2. The spread between matchups is much larger. These estimates apply to the tested AI and opponents.

**The first research choice matters.** The Kinet starter in E2 stacks a cost on attacking. In a separate 128 games with identical seeds and sides, replacing one Fire Arrow with Traps Key changed Zak’s record from 39 wins to 106. There were 71 losses that became wins and four wins that became losses. In every one of those 128 games, the AI used the Key against at least one enemy enchantment. It is an especially strong answer to that book. It stays out of the starter.

The first version of the starter was too efficient. In an early, lower-budget screen it won 148 of 160 E1 games and 143 of 160 E2 games. Fire Arrow now deals 1. Forest Spearfighter costs 3 for a 2/2. E1 cuts one Fire Arrow for its 15-slot limit. In E2 that starter had basic Concentration; the present one has its two runes instead. In a separate matched 256-game E2 comparison, an extra Fire Arrow rune produced 61.7% wins and Concentration produced 46.1%. Those tuning runs are separate from the results above.

## What the choices felt like

Of the first 20 guided games, eight were early tests used to revise the books. Of the twelve below, I played the first three through combat commands and the last nine through the live hand, battlefield and choice controls. Each score is the remaining health of the player on the left and the opponent on the right.

| Matchup, seed and starting order | Result from the left seat | Decision that mattered |
| --- | --- | --- |
| E2 · Zak starter vs Kinets · 7235 · second | Lost 0–8 | Two Lookouts replaced themselves, then the attack costs stacked and a 7/7 trampler arrived. The hand ran out of answers. This prompted the Traps Key experiment. |
| E2 · Babur vs Hermit · 291225 · first | Won 7–0 | A Big Shell shut down a Golem. Letting the Armadillo Mother die gave another Golem Shell Bones. Twice the enhanced Ingos Lightning killed the smaller attackers and left the Blue Troll alive. At the end both hands were empty. The Troll still hurt the enemy hero when it blocked with Lethal Lightning. |
| E2 · Kir vs Kholai · 17814 · second | Won 8–0 | The Scholar portal paid off once. Banishing a later portal target denied the return. Banishing Utundry kept Kholai from drawing two spells. Kir recovered a Harpy twice with the Rod and won from 14–28. |
| E2 · Eila vs GoGo · 513039 · second | Lost 0–23 | The Shaman could make a Watchdog a 3/4 or herself a 4/5. Choosing herself let her stand up to a 4/2. Later a Cyclops killed an Archer and the growing Hyena before either could hit back. Three guards bought a final turn at 1 health. The last draw was a Pack Leader with no pack left. |
| E2 · Eila vs Kharad · 513039 · second | Won 5–0 | Same opening hand. A Watchdog intercepted an invisible Shaman. The Hyena grew as units died. Two Toads cut the Cyclops to 5 health, letting the Hyena kill it when it blocked. Quiet Steps made the enemy Shaman too strong to block on the next attack. At 5 health, seven attackers against three guards guaranteed the last four damage. |
| E1 · Airy vs Kholai · 126101 · first | Lost 0–13 | Fire Wall wounded both sides’ ground creatures. A Red Evileye finished the enemy Deer and funded Kholai’s next turn. My Dragon was banished before it attacked. Ingos Lightning took two attackers off the board but the Curse survived at 1. Blocking with a Wisp bought a turn. A second Curse took my last guard. |
| E2 · Kholai vs Airy · 126101 · second | Won 27–0 | I chose the stronger Acid Fog to clear three flyers and trigger my Ogre’s death draw. Later I used the cheaper Fog to spare the next Ogre. Regeneration saved it from Ingos Lightning. I saved Ancient Curse for Airy’s Dragon and ended the duel with an elusive Shadow. |
| E2 · GoGo vs Naya · 791277 · second · smart | Won 22–0 | Field of Vision showed a Fireball. I used the Lookout and Watchdog to draw it out before playing a Tiger. The Doll cut both attackers’ power and let Utundry kill a Wormhead. Three casts of First Goblin’s Head used the same enemy Evileye, including the last 2 health. |
| E1 · Naya vs Zak · 84229 · first · smart | Won 20–0 | A powered Fire Arrow killed the Spearfighter and grew the Hyena. The Wormhead let two new creatures attack that same turn. On the final turn I used Unicorn on a 1/1 guard. Killing the resting Ogre would have let Zak draw twice. |
| E2 · Kharad vs the Hermit · 99334 · second · smart | Lost 0–13 | Quiet Steps and two weapons turned a Lookout into a 5/3. Celestial Lightning ended that run. At 1 health I spent 9 ether on three defenders, using Strengthen on a Cyclops under Big Shell. It could still block. The Hermit held back, played a Wisp and won with a single flying attack. |
| E1 · Hermit vs Kharad · 99334 · first · smart | Lost 0–20 | Saving five ether for enhanced Ingos Lightning killed all five attackers at once. I took the next big hit with a Wisp blocking the Troll. A 14/9 Cyclops became invisible on the final attack. The Watchdog could see it, but could only soak two of its damage. |
| E2 · Firez vs Kel · 61337 · second | Lost 0–26 | I let Joon Destruction fall off the end of a full hand. My Acid Fog killed the Tiger and the Rat, but Pyatak healed on the next turn. I spent the Scroll on a Scholar with an Amulet for four damage. The Sentry gave two new attackers Haste together, then two Acid Fogs cleared my last blockers. |

<details>
<summary>The eight early playthroughs and what they tested</summary>

| Game | Seed | First player | Health | Test |
| --- | ---: | --- | --- | --- |
| E1 Zak starter vs Vitals | 58289 | Vitals | 10–0 | A Lookout blocker replaced itself too efficiently in the first starter. |
| E1 Zak vs Naya | 62123 | Zak | 12–0 | How much time can returning a creature buy against a pack? |
| E1 Rinas vs Airy | 4499 | Airy | 7–0 | Two Unicorns let Rinas come back from 10–22. |
| E2 Kel vs Firez | 1653 | Kel | 10–0 | Pyatak, wounded creatures and the risk of friendly fire. |
| E2 Fayrakh vs Hermit | 81 | Hermit | 0–14 | The defenders stopped the early volleys. |
| E2 Kir vs Synthets B4 | 111112 | Synthets | 0–8 | Stacked gas stopped the army. |
| E2 Kir with Key vs Synthets B4 | 111112 | Synthets | 0–12 | The Key never came up. Drawing it on time still matters. |
| E2 Fayrakh vs Hermit | 81 | Hermit | 4–0 | After a second shot and a Unicorn hit on a resting Cyclops, a Wormhead enabled a lethal attack. |

</details>

### Returning to the table after the opening and AI changes

I played these games with the live controls. The games between advanced Allods books give the second player an extra ether on each of their first two turns. The Vital matchup keeps E2’s opening. Repeating an earlier seed makes it easier to see how a turn can play out differently. I also made different choices, so these games cannot measure the rule’s effect in isolation. The last three games use the revised Eila list and one-ether Crossbow. I chose the first two of those seeds to see Utundry and the Crossbow in action. For the last game I switched sides to try a struggling original book.

| Matchup, seed and starting order | Result from the left seat | Decision that mattered |
| --- | --- | --- |
| E1 · Zak vs Naya · 62123 · second · smart | Won 11–0 | My first hand had no legal play. On my second turn four ether bought Fire Arrow and a Spearfighter. The Wisp died to an Evileye, giving me the Wisp and an Arrow through a portal. Later I let the Unicorn hit me for 5. Blocking it with the Lookout would have grown the Hyena enough to kill my Shaman before she struck back. This way she killed the Hyena. The Harpy eventually flew over the last Toad for lethal. |
| E2 · Eila vs Kharad · 513039 · second | Won 13–0 | Four ether let me play the Hyena and Archer together. The Watchdog intercepted an invisible Shaman. Spending both Toads on a Royal Deer handed Kharad two extra ether, letting him put Lethal Lightning and Quiet Steps on a single 8/5. The Sentry led five attackers for 14. With one Cyclops guarding, a Shaman took the Hyena to 8/7. Either that or the Sentry would get through for the last four. |
| E2 · Kir vs Kholai · 17814 · second · smart | Won 13–0 | One portal let the same Scholar yield two Amulets. Putting both on the Shadow made it an 8/4. The Shaman took it to 10/6. Acid Fog wiped out the entire team and both Amulets cost me 4 health. With Kholai on 3, it still took ten turns to finish. A second portal gave back the Shadow and its Claw let Tka Rik kill the Ancient Curse. I used the Rod on a Harpy. She flew past the Spider and survived Lightning Barrier with one health to spare. |
| E1 · Fayrakh vs Rinas · 612108 · first · smart | Won 27–0 | With 5 ether I shot a Snow Elemental, used Battle Haste, shot a Tiger and finished the Elemental with an Acid Toad. Celestial Lightning left me with just the Unicorn. The Sentry then let a fresh Banshee finish a guard already hit by Fireball, freeing three attackers for 14. I had a Crossbow but never fired it. The only available shot would have done 2 to a 4/5 attacker that would heal immediately after combat. |
| E1 · Babur vs Hermit · 250483 · second · smart | Won 7–0 | A Chisel found Shell Bones for the first Golem. I took 13 damage after Celestial Lightning so I could hit back for 17. Big Shell stopped my 7/10, so I equipped the other Golem. At 7 health I sent the 8/10 into two Ingos Lightnings and a Cyclops. The Golem survived and the Cyclops died. It took 26 turns. |
| E2 · Rinas vs Fayrakh · 655857 · first · smart | Won 6–0 | Battle Haste undid my freeze. I took 12, spent eight ether on a Banshee shot and Celestial Lightning and cleared four enemies. At six health Clairvoyance offered a Troll, a Sentry and a Snow Elemental. I took the Troll and played a Deer with the spare two ether. The Banshee killed the Archer. The Deer died to the Unicorn. The wounded Troll survived the Sentry’s hit by one and killed it. |
| E1 · Airy vs Naya · 840314 · second · smart | Won 11–0 | The Fire Wall killed a Toad and fed a Hyena. Acid Fog dealt with the Hyena before I played my Foxbats. Both died to Naya’s Evileye, so I spent six ether on the Claw and Dragon to kill it. Naya later gave my Evileye Deceleration just to dissolve it with Acid Blast. The Dragon, Evileye and Harpy dealt exactly twelve to finish. |
| E2 · Kholai vs Babur · 519001 · second · smart | Lost 0–16 | When Utundry died I drew two and lost the Shadow to the five-card limit. I used Ancient Curse on a Troll and saved my Archer for the first Lightning Golem. Babur armed a second Golem. At seven health I blocked all three attacks and still took six from their two shocks. I held on for one more turn. |
| E1 · Eila vs Kharad · 802576499 · second | Lost 0–21 | I sent a Watchdog in front of Utundry so the latter could kill the enemy’s 4/2 Watchdog. Utundry later died to a Tiger and a Troll, drawing two Pack Leaders. At five health I put two Shamans in front of a 6/7 Sentry and a Pack Leader. The survivors dealt exactly nine to kill a 12/9 Cyclops. Quiet Steps let the Troll slip past my last guard. |
| E2 · Fayrakh vs Rinas · 982202 · second | Won 3–0 | After two Banshee shots I had just one ether left. I armed a Toad during defence and fired at a Royal Deer. That saved one health and gave Rinas two extra ether. Later the Blue Troll regenerated after six damage from the Unicorn and two from my Banshee. I spent the enhanced Fire Arrow on the Sentry instead. At three health, the next enhanced Arrow cleared the only ready defender. |
| E2 · Original Vitals G3 vs Eila · 584911 · first | Won 45–0 | I spent nine health on Channel to summon a 6/6 on turn one, then six more on turn five for another Mantis and a Pale creature. Killing guards fed the Hyena. At 15–40 I attacked with four Mantises. One met the Shaman and the others drained 16, turning it into 31–24. Eila sent her Hyena for ten instead of keeping a blocker. Five Mantises ended the game. |

**The best turns were the ones with a cost.** Attacking with a Banshee means giving up the shot. Casting ordinary Acid Fog to wound Pyatak risks your smaller allies. A portal can give you two useful cards just before a forced discard. These choices were easier to follow when the player chose one target and the rules handled the rest.

**Pressure points.** My Kholai game asked twice on one turn which body to spend on Question the Dead even though I had no way to retrieve one. The new interface skips that step when all the bodies serve the same purpose. In a deck with the Rod, the Scroll or a Golden Skeleton, the choice determines what can come back later.

A swarm that loses its whole board can struggle to rebuild. A hand of defensive effects can feel inert while the opponent waits.

A late five-creature attack takes time to watch. In the Eila game two such exchanges took 20.6 and 18.0 seconds of playback at a fixed 60 fps. Enabling the host’s fast movement and hidden casting options reduced them to 14.6 and 11.4 seconds. Both replays matched the original decisions and final health. No player setting was changed outside the test profile.

### Two further games with the book edits

I played the left side in the live game against Smart. I used the original heroes, their training and the ordinary book editor rules. Both positions can be played from the [saved turns](allods.md#play-a-saved-turn).

- **Zak against Naya, E1, deal 62123, second.** I tried two Harpies and a single Spearfighter. The first Harpy failed to finish a Red Evileye and died to the White Unicorn. At 16 health against 32 I drew the other Harpy. The Fire Arrow rune hit the Evileye and a Toad. The Harpy finished the flyer and I still had two ether for Teleportation on Tka Rik. Naya dispelled that portal. The Harpy got one attack in before she died. I took four from the Sentry to keep her alive for that attack, fell to 12–30 and won 12–0. The best moment was the turn where I could plan all nine ether before choosing a single target for the rune.
- **Hermit against Kholai, E2, deal 1651909974, first.** I tried an Armadillo Mother in place of one Big Shell. She blocked nothing but drew an enemy Royal Deer into combat. Acid Fog and a Fire Arrow killed her. Her Shell Bones plus the Helm gave the Watchdog five health. I could keep Ingos Lightning even with eight cards in hand. I used the Cyclops to stop Utundry, then Celestial Lightning to clear the Spider and Archer. On turn 19 the Cyclops crossed two Lightning Barriers for the last six. I won 31–0. I liked the choice on the Watchdog turn. Kholai had few answers after the sweep.

### Playing against the new Channel opening

I loaded the same E2 deal, 584911, and took Eila’s side through the combat commands. The Vital AI paid nine health and summoned the 6/6 Mantis immediately. When my Lookout died attacking it, I got the draw and my Hyena grew. Joon Gauntlets and the Shaman helped the Hyena hit for six. Two more attacks later I had dealt thirteen in one attack, but Channel and Greater Healing put the Vitals back at 43.

The critical decision was which creature to leave at home. I kept an Acid Toad to block a Mantis, denied its hit on Eila and got one more point of growth when the Toad died. On turn 14 I gave the pack Restless. The 7/4 Hyena killed the Mantis before it could strike back. The other seven attackers left the Vitals at one health. I won 65–0 on turn 16. In my earlier game as the Vitals, the same opening led to a 45–0 win for them. This one deal gave both sides an interesting attack to plan. It also shows how lopsided the final health totals can look.

### What changed after the guided games

- The Golem kept its equipment requirement. Babur’s list gained Fireball to clear small units without waiting for a large creature.
- Kharad gained the Royal Deer and Joon Gauntlets in place of a Spider and a slower enchantment. Eila traded a Harpy for the Green Clan Archer. Those changes gave each book an earlier decision.
- Rinas keeps a single White Unicorn. A second copy made repeating the six-damage hit too easy. Fayrakh keeps the Green Clan Archer in the slot tested against a second Crystal Crossbow.
- Kir gained Traps Key after stacked gas shut down the army. There is still a risk of never drawing the answer in time. In a separate 72-game test per edition against the fourth Synthet list, Kir won 53 in E1 and 36 in E2. Zak’s advanced book won only 8 and 7 in the same comparison.
- A second portal on the same ally and several enhanced casts with no additional eligible target no longer interrupt play. The enhanced Fire Arrow still has a stronger first hit.
- If only one distinct creature in one grave is eligible, the spell resolves directly. Identical copies in a grave share a tile. The same creature in different graveyards remains a choice. In the Kholai rematch, three unnecessary Question the Dead prompts disappeared. The two Clairvoyance choices and the Acid Fog rune choice stayed. Hands, armies, health and legal plays matched at 25 checkpoints. The order of bodies left in the grave changed.
- The hand rail now gives an amber border to spells beyond the five you will keep after combat.

## Battlefield scale and controls

The original test used the host’s generic monster multiplier on the island leaders and a separate scale on each creature. In E2 that made Kharad more than twice the height of the Gipath Orc Shaman. The new build scales each rig once and uses the same edition conversion for every island model, including the leaders. The field camera stays in its original position.

| Figure | E2 before | E2 now | E1 now |
| --- | ---: | ---: | ---: |
| Eila | 3.03 | 2.42 | 1.94 |
| Kharad | 3.71 | 2.97 | 2.38 |
| Gipath Orc Shaman | 1.72 | 2.39 | 1.91 |
| Original Etherlords Orc Shaman | 2.34 | 2.34 | 1.87 |
| Green Clan Archer | 1.21 | 1.83 | 1.46 |
| Suslanger Hyena | 0.79 | 1.21 | 0.97 |
| Quarry Cyclops | 2.23 | 3.33 | 2.67 |

These are median rendered heights in scene units over six poses of the combat idle clip, including equipment. The test covered all 35 creatures and 14 unique leaders. Direction and distance to the camera still affect their height on screen.

The Hyena’s animation used to move the body ahead of the game’s own charge. Over the sampled frames, its maximum horizontal distance from the ring center in E2 fell from 1.53 to 0.45 units or less. The number marker stayed within 0.20 units of its torso. In E1 the distances stayed under 0.36 and 0.17. The optional `--formation` check measures the actual leader and creature scales, the moving torso, ring and marker in the duel scene.

The Wisp presented a different problem. Its five moving crystals left a hole in the middle. At 1440 × 900 on the forest field, **71 of 144** rays through the center missed. The new version enlarges the five crystals while keeping their orbit, and uses the green star from EI’s own `stun.mmp`. The glow now counts as a hit at its own depth. An earlier check against the Magician’s Shadow found that its bounding box could intercept a click through the Wisp, even when the Shadow was nearly three scene units behind it. The outer gaps between stones still let you click another solid body. The model stops emitting stars on death.

For a separate selection test I loaded all 49 different actors in seven groups across four arenas. For each one I tested the projected center of the torso and four points seven pixels away for 32 frames. **7,840 of 7,840** rays selected the intended unit in E1 at 1024 × 768 and again in E2 at 1440 × 900. More crowded boards or other camera angles can still obscure units. The `--roster` option replays this test.

I also checked the eighteen saved turns in the updated game. On those boards the pointer selected all 37 models in E1 and all 95 in E2. Each model’s center cleared the label boxes by more than six pixels. These checks cover several populated boards, including two Shamans and a Cyclops, the Wisp against snow and a mixed battle with original Mantises. The `--positions` option repeats them.

On full boards the new sizes exposed two other problems. A large wing could take a click aimed at a smaller creature. Stat labels could cover another creature’s body. I moved the later summons and the attack line, adjusted selection to favor the torso and let an obstructed label shift a few pixels. The two opening home positions are unchanged. The third and fourth creatures now have space for a large body. The next pair takes the outside positions. The Vital leader’s staff had intercepted clicks on a Mantis. The original hero and creature markers are at their feet, so the mixed battle now uses the visible torso for those clicks. In the 1210 × 720 forest test the Hyena and Shaman were 119 pixels apart at the torso, up from about 66. The closest edges of the posed mesh bounds had a 30-pixel gap. The automated test projects all eight corners of each visible mesh and checks that there is still space between the two figures. These changes apply in Allods duels only.

With the old spacing and picking, the default camera missed 36 of 352 center clicks in E1 and 57 of 352 in E2. I added a longer test using `--crowd --cameras --animate`. It selected the intended figure in **45,056 of 45,056** samples and the labels cleared those centers. Each edition had four arenas, four formations, four camera presets, 16 animation frames and 22 figures on each board. E1 ran at 1024 × 768 and E2 at 1210 × 720. A second E2 check at 1440 × 900 with a single frame per layout passed all 1,408 samples. This tests where a player can click. A wing, weapon or leg can still overlap a nearby creature, particularly if you move the camera.

I also reconstructed a crowded turn from a longer E2 duel against the Vital Mantis book. Ten island creatures stood opposite eight original creatures. The `--mixed --cameras --animate` test puts those armies into the same four formations and views. At the same two resolutions it hit the intended figure in **51,200 of 51,200** samples, including four clicks six pixels from each center on every frame. In E1 two ordinary Mantises take the places occupied by Pale creatures in E2.

That turn showed a cost to long games. With the full presentation on, the computer’s eleven commands took 32.1 seconds to return control, including 26.3 seconds of playback. On another run with fast movement and hidden casting, the turn took 26.6 seconds with 9.4 of playback and 16.9 of waiting for decisions. Other simulations were running on the same machine. The shorter playback leaves less time to overlap the search. These times describe this turn under load. Pressing Space skips the current animation or exchange. The actual live replay also passed all 2,080 checks of target centers while the AI played.

I repeated both animated tests in widescreen at 1280 × 720 for E1 with OpenGL and 1920 × 1080 for E2 with Vulkan. All 96,256 additional samples selected the intended figure. These counts cover the default camera presets, selected rosters and their sampled poses. They do not cover every party or a freely rotated camera.

I played the recorded decisions from all eighteen turns through the live battle controls. I used mouse events on the hand, card choices and models, and the game’s controls for abilities, Channel and ending the turn. In E1 I picked the Fire Arrow rune, chose the Evileye, finished it with the Harpy and put Teleportation on Tka Rik. In E2 I gave the Watchdog both pieces of equipment. White Flower removed Big Shell from the Golem, preserved both friendly enchantments and left the other Shell in place. The Golem could attack immediately. On the later turn I blocked the Cyclops with the Troll and the two other attackers with Armadillo Mothers. The five excess damage left Babur at one health. The Troll regenerated. I also used the pointer to pick all four attacking Mantises, including two with overlapping staff bounds in an earlier layout.

The screenshots showed where the figures stood. I also recorded the forest attack, the Shaman’s choice and Clairvoyance with the actual game camera and animations. I caught an error on the Vulkan renderer when Fireball killed a creature before the light finished fading. I changed the light cleanup to skip meshes that had already gone away. The recording then ran cleanly. The effects suite now checks that the rest of the model and any glowing weapon keep their proper lighting layers.

After recalibrating the models I replayed 364 standard duels with the same seeds and both starting orders. Every recorded field matched. The replays included 6,067 successful save and restore comparisons.

I also loaded four positions in a loop twelve times per edition. At every checkpoint only the active duel and its models remained reachable through the test’s weak references. The number of orphan nodes stayed at zero. The exported Godot runtime still logs a warning about objects at shutdown. With verbose logging it listed 33 zero-reference objects after the E1 example, 29 after a regular E1 demo and 28 of that type in a control using the original 0.49.1 pack. I did not identify the source of the remaining warning.

## How to read the numbers

- An Allods book is tested with its own listed cards and trained leader. Allods pairs use level 8 and distinct books. Against the 20 advanced presets, the Allods leader matches the opponent’s level. Each original preset has its own training, artifacts and spell charges. The starter plays the four starter presets at their own levels.
- The two sides use the same search settings, legal command dispatch and combat engine. The normal benchmark requests a search budget of 1,000 positions per decision. Smart requests 1,500. An initial survey uses 180. Actual work varies with the legal moves and search extensions. Removing the live clock limit helps rerun specific seeds. In the actual game the time limit, hardware and human choices can all change the line of play.
- Each fixture changes who starts with the same seed. Cards and players stay in their seats. Some random events occur in a different order once decisions diverge. When comparing two versions, match the edition, matchup, seed and starting side. Replays of the same seed test a change and share evidence about the deck.
- A turn starts with one player attacking. It includes the opponent’s defence. **Idle** means the attacker passed without taking an action. Saving ether for defence can be the right move. **Choice** means two different legal spell names in hand at the start of the attack. **Late cast** means a spell with printed cost 6 or more. A reduced price still counts.
- **Attack** counts the declaration, including an attack that is blocked. **Lead change** counts a switch in the sign of the health difference sampled after each turn, skipping ties. The leaders can have different starting health. A switch alone says little about the strength of the board. The journal counts each named play once per game for each book, no matter how often it happened.
- The [runner and report instructions](allods.md#reproducible-duels) explain the logs and checks. The report validates the recorded rules and opponent pairs. Each journal covers a single rules version. Short surveys, tuned versions, reruns and deliberately selected rivals answer different questions. Their game counts should never be pooled to estimate a single win rate.

### Repeating the current test

Use the [balance command](allods.md#reproducible-duels) separately for each row, with its own output directory. All used `--verify --limit 120`. Include `--with-lia` for the first five rows. Automatic rematches use both starting orders. Changing the number of workers only changes which jobs run together.

| Series | Mode | Budget | Seed | Seeds per pair | Other switches |
| --- | --- | ---: | ---: | ---: | --- |
| Island field | `mirror` | 1000 | 62439 | 4 | — |
| Original opponents | `shipped` | 1000 | 53575 | 1 | — |
| Recommended | `suggested` | 1000 | 600471 | 20 | — |
| Smart | `mirror` | 1500 | 602810 | 1 | `--smart` |
| Custom collection | `mirror` | 240 | 400297 | 2 | `--books D03 D05 D06 D07 D08 D12 --tuning tools/allods_collection.json` |
| Evil Islands alone | `mirror` | 300 | 117198 | 1 | EI only |
| Zak · starter | `starter` | 1000 | 765549 | 16 | EI only |
| Zak · one Traps Key | `starter` | 1000 | 765549 | 16 | EI only with `--tuning tools/allods_key.json` |

The [history](allods-playtest-history.md#repeating-the-older-tests) lists the seeds for the two book comparisons and the Vital experiments. Those results are separate from the current journal.

## What to check with players

Try the starter against the Vitals and play both seats of Babur versus the Hermit. Ask each player to point out the first time they held ether for defence, the first card they expected to work differently, and one turn when they could see two good lines. Have them try the rematch before revealing win rates. Check whether they can predict the effect of a portal, identify the spells that will be trimmed, and tell which targets are random before casting. Those are questions the AI cannot answer.
