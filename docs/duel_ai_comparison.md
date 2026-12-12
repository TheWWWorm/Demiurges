# Comparing Smart with Demiurges 0.41.1

The benchmark runs the working Smart scripts as A and the Smart scripts from
release `3e8c3046` as B. Both use the release's duel rules and native engine.
The runner stages an isolated Godot project and renames the release AI classes
so their saved plans and caches stay separate. Each edition plays the same
decks and draw seed twice, swapping seats. The two editions reuse draw seeds,
so the combined sign test groups both editions by seed.

## Smart selection for future comparisons

The game uses `b033b751`, committed in `940a2d0f`. The
[baseline record](duel_ai_baseline.json) contains the exact revision,
Godot build, edition settings, seed numbers and outcomes. Compare the
three script hashes using LF line endings. For the release comparisons,
the command digest covers ACCEPT and GAME lines in filename order
within each edition, stripped and joined with LF including the final LF.
The tournament records both sides' original script hashes as tested.

### Fresh random matches

Each pairing used the same randomly selected level-matched preset decks
and draws from both editions. Each AI played both seats. The first draw
used seed 1688634428 and 48 pairs per edition. All three candidates
scored 99 wins, 89 losses and four draws apiece against shipped Smart.
Every head-to-head between candidates finished 94–94 with four draws.
The second draw used seed 129548874 and 64 pairs per edition, with
only the three candidates. The table shows first-side wins, second-side
wins and draws. These 1,920 games share scenarios across pairings.

| First AI | Second AI | First draw | Second draw |
|---|---|---|---|
| b033b751 | 51d7baf9 | 94 / 94 / 4 | 128 / 126 / 2 |
| b033b751 | 8eb47a60 | 94 / 94 / 4 | 127 / 127 / 2 |
| 51d7baf9 | 8eb47a60 | 94 / 94 / 4 | 126 / 128 / 2 |

The top two versions tied. Across their 448 direct games, `b033b751`
and `8eb47a60` each won 221, with six draws. Both won the same extra
pair against `51d7baf9` in EL2. These results do not demonstrate a
unique winner. We kept `b033b751` for the verified improvements to
graveyard actions, group trades and defensive planning described below.
The first draw against the release is separate from the 320 fresh
games on seed 527479.

To repeat the first draw, run the comparison tool with `--seed 1688634428
--pairs 48 --jobs 6 --workers 1 --budget 100000 --ms 5000 --audit --moves`.
For the second draw use `--seed 129548874 --pairs 64 --jobs 10` with
the same search settings. Set `--a-dir` or `--b-dir` to a trusted directory
holding the three scripts for a recorded candidate. Without overrides,
A uses the working scripts and B uses the shipped version. Each run
needs a separate output directory. Commands for checking the logs and
replaying the games appear below.

## Attack costs and trades on Godot 4.8

The AI now checks how many attackers the other hero can afford after
the next ether refresh. It also checks for exchanges where the whole
attacking group dies for cheaper blockers and deals no hero damage.
The table gives new Smart / shipped Smart counts. Revision IDs are the
first eight digits of the combat search script's SHA-256 in each manifest.

| Revision | Seed | Positions | Pairs per edition | Jobs | Wins | Draws | Futile | Trade | Chump |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2bcec61e | 7015 | 100,000 | 160 | 32 | 331 / 309 | 0 | 0 / 23 | 14 / 28 | 108 / 109 |
| 81689697 | 25013 | 100,000 | 160 | 32 | 318 / 318 | 4 | 0 / 11 | 21 / 36 | 101 / 102 |
| 81689697 | 30987 | 100,000 | 128 | 32 | 262 / 248 | 2 | 2 / 35 | 10 / 27 | 72 / 69 |
| 81689697 | 27209 | 8,000,000 | 16 | 16 | 31 / 33 | 0 | 0 / 0 | 1 / 1 | 6 / 6 |
| 7fbb1c4c | 33863 | 100,000 | 140 | 28 | 286 / 274 | 0 | 4 / 29 | 19 / 39 | 92 / 94 |
| 7fbb1c4c | 37111 | 8,000,000 | 8 | 16 | 16 / 16 | 0 | 0 / 0 | 1 / 2 | 4 / 4 |
| 543d32b3 | 40183 | 100,000 | 112 | 28 | 225 / 223 | 0 | 2 / 14 | 10 / 29 | 65 / 69 |
| 543d32b3 | 45599 | 8,000,000 | 8 | 16 | 15 / 17 | 0 | 0 / 0 | 0 / 0 | 4 / 4 |
| 0509de04 | 40183 | 100,000 | 112 | 28 | 227 / 221 | 0 | 2 / 14 | 10 / 28 | 65 / 69 |
| aedacf36 | 49831 | 100,000 | 126 | 28 | 261 / 243 | 0 | 0 / 18 | 10 / 24 | 67 / 67 |
| aedacf36 | 57271 | 100,000 | 80 | 16 | 164 / 156 | 0 | 2 / 16 | 6 / 20 | 52 / 52 |
| aedacf36 | 51547 | 8,000,000 | 8 | 16 | 16 / 16 | 0 | 0 / 0 | 0 / 0 | 3 / 3 |
| 80943c98 | 61861 | 100,000 | 120 | 24 | 244 / 234 | 2 | 0 / 16 | 12 / 22 | 71 / 73 |
| cfe0385c | 66037 | 100,000 | 130 | 26 | 266 / 254 | 0 | 0 / 29 | 22 / 32 | 69 / 69 |
| cfe0385c | 72719 | 8,000,000 | 16 | 16 | 30 / 34 | 0 | 0 / 0 | 0 / 0 | 14 / 15 |
| 47cd4cbe | 76541 | 100,000 | 90 | 18 | 179 / 179 | 2 | 1 / 23 | 7 / 20 | 43 / 39 |
| 47cd4cbe | 80021 | 8,000,000 | 8 | 16 | 16 / 16 | 0 | 0 / 0 | 0 / 0 | 7 / 7 |
| 8183171e | 83683 | 100,000 | 90 | 18 | 182 / 176 | 2 | 0 / 5 | 3 / 10 | 46 / 46 |
| 8183171e | 90743 | 100,000 | 112 | 28 | 234 / 212 | 2 | 0 / 51 | 8 / 26 | 72 / 71 |
| 8183171e | 86843 | 8,000,000 | 8 | 16 | 17 / 15 | 0 | 1 / 2 | 2 / 6 | 3 / 5 |
| 8183171e | 94673 | 8,000,000 | 7 | 14 | 14 / 14 | 0 | 0 / 0 | 1 / 1 | 2 / 2 |
| 62ad31c3 | 99551 | 100,000 | 120 | 24 | 246 / 232 | 2 | 1 / 13 | 11 / 20 | 67 / 63 |
| 62ad31c3 | 103387 | 8,000,000 | 8 | 16 | 16 / 16 | 0 | 0 / 1 | 0 / 1 | 5 / 7 |
| c9cc326e | 109337 | 100,000 | 100 | 20 | 207 / 191 | 2 | 0 / 24 | 10 / 34 | 61 / 64 |
| c9cc326e | 113137 | 8,000,000 | 7 | 14 | 14 / 14 | 0 | 0 / 0 | 0 / 0 | 2 / 1 |
| 092c67ba | 118211 | 100,000 | 120 | 24 | 243 / 237 | 0 | 2 / 26 | 12 / 32 | 81 / 82 |
| 092c67ba | 126139 | 100,000 | 90 | 18 | 187 / 173 | 0 | 2 / 56 | 11 / 33 | 47 / 47 |
| 092c67ba | 122137 | 8,000,000 | 7 | 14 | 14 / 13 | 1 | 0 / 0 | 0 / 0 | 9 / 3 |
| 09aa402d | 130973 | 100,000 | 120 | 28 | 249 / 231 | 0 | 0 / 17 | 5 / 21 | 65 / 76 |
| 09aa402d | 135979 | 8,000,000 | 8 | 16 | 16 / 16 | 0 | 0 / 0 | 0 / 0 | 6 / 5 |
| d58c3567 | 141073 | 100,000 | 120 | 24 | 253 / 227 | 0 | 0 / 24 | 6 / 28 | 76 / 79 |
| d58c3567 | 151021 | 100,000 | 42 | 14 | 82 / 84 | 2 | 0 / 0 | 1 / 2 | 21 / 24 |
| d58c3567 | 146033 | 8,000,000 | 8 | 16 | 16 / 16 | 0 | 0 / 0 | 1 / 1 | 7 / 6 |
| 529af43b | 155921 | 100,000 | 98 | 28 | 204 / 186 | 2 | 0 / 18 | 3 / 18 | 59 / 55 |
| b1353ecc | 160807 | 100,000 | 104 | 26 | 218 / 198 | 0 | 0 / 22 | 5 / 39 | 73 / 77 |
| b1353ecc | 170939 | 100,000 | 48 | 16 | 100 / 92 | 0 | 0 / 16 | 2 / 14 | 23 / 26 |
| b1353ecc | 165901 | 8,000,000 | 8 | 16 | 15 / 17 | 0 | 0 / 0 | 2 / 1 | 8 / 9 |
| a791a99c | 181081 | 100,000 | 120 | 24 | 247 / 231 | 2 | 2 / 33 | 3 / 27 | 67 / 61 |
| a791a99c | 176041 | 8,000,000 | 14 | 14 | 29 / 27 | 0 | 0 / 1 | 2 / 3 | 11 / 9 |
| 92c0e17f | 186007 | 100,000 | 99 | 22 | 194 / 196 | 6 | 0 / 3 | 8 / 20 | 57 / 62 |
| 92c0e17f | 191021 | 8,000,000 | 6 | 12 | 12 / 12 | 0 | 0 / 0 | 0 / 0 | 7 / 7 |
| d581a5cc | 202049 | 100,000 | 132 | 22 | 268 / 260 | 0 | 1 / 21 | 8 / 31 | 62 / 63 |
| d581a5cc | 197063 | 8,000,000 | 6 | 4 | 12 / 12 | 0 | 0 / 1 | 0 / 2 | 3 / 2 |
| d581a5cc | 207073 | 8,000,000 | 6 | 12 | 13 / 11 | 0 | 0 / 0 | 0 / 1 | 7 / 7 |
| 8837e866 | 215087 | 100,000 | 60 | 10 | 124 / 116 | 0 | 1 / 9 | 4 / 8 | 27 / 27 |
| 34e37915 | 226103 | 100,000 | 88 | 22 | 180 / 170 | 2 | 0 / 18 | 3 / 21 | 44 / 40 |
| 24ad73a7 | 237131 | 100,000 | 72 | 12 | 148 / 138 | 2 | 2 / 21 | 5 / 17 | 34 / 34 |
| 24ad73a7 | 241151 | 8,000,000 | 8 | 16 | 15 / 17 | 0 | 0 / 0 | 2 / 2 | 9 / 7 |
| 4e44d5ee | 252127 | 100,000 | 56 | 8 | 114 / 106 | 4 | 0 / 23 | 7 / 32 | 34 / 38 |
| 4e44d5ee | 263153 | 8,000,000 | 4 | 8 | 8 / 8 | 0 | 0 / 0 | 0 / 0 | 4 / 4 |
| be7b9979 | 274177 | 100,000 | 64 | 8 | 134 / 122 | 0 | 1 / 19 | 6 / 28 | 38 / 34 |
| be7b9979 | 285191 | 8,000,000 | 6 | 12 | 12 / 12 | 0 | 0 / 1 | 2 / 4 | 2 / 3 |
| 1223180e | 296203 | 100,000 | 48 | 8 | 96 / 96 | 0 | 0 / 16 | 2 / 21 | 30 / 34 |
| 1223180e | 318211 | 100,000 | 120 | 24 | 245 / 233 | 2 | 0 / 16 | 7 / 16 | 52 / 54 |
| 1223180e | 307207 | 8,000,000 | 6 | 12 | 12 / 12 | 0 | 0 / 0 | 0 / 0 | 3 / 3 |
| 04ad0210 | 329219 | 100,000 | 96 | 24 | 199 / 185 | 0 | 1 / 6 | 5 / 15 | 61 / 61 |
| 13446b53 | 340231 | 100,000 | 128 | 32 | 258 / 248 | 6 | 0 / 30 | 7 / 24 | 80 / 81 |
| 51d7baf9 | 351239 | 100,000 | 96 | 24 | 206 / 174 | 4 | 0 / 36 | 3 / 27 | 50 / 49 |
| 51d7baf9 | 373279 | 100,000 | 80 | 20 | 165 / 155 | 0 | 0 / 10 | 4 / 31 | 51 / 47 |
| 51d7baf9 | 362261 | 8,000,000 | 6 | 12 | 12 / 12 | 0 | 0 / 0 | 1 / 1 | 4 / 3 |
| 561e861d | 384293 | 100,000 | 112 | 32 | 232 / 216 | 0 | 3 / 17 | 9 / 32 | 57 / 56 |
| 04f2b7b0 | 395309 | 100,000 | 96 | 24 | 202 / 182 | 0 | 1 / 23 | 2 / 24 | 47 / 45 |
| 69e70615 | 406327 | 100,000 | 96 | 24 | 194 / 190 | 0 | 0 / 7 | 2 / 13 | 49 / 48 |
| eb82aa87 | 417337 | 100,000 | 112 | 28 | 240 / 206 | 2 | 1 / 21 | 6 / 18 | 61 / 63 |
| eb82aa87 | 428351 | 8,000,000 | 8 | 16 | 16 / 16 | 0 | 0 / 0 | 0 / 0 | 3 / 3 |
| 8eb47a60 | 439357 | 100,000 | 96 | 24 | 197 / 187 | 0 | 1 / 32 | 3 / 29 | 54 / 62 |
| 8eb47a60 | 450367 | 8,000,000 | 6 | 12 | 13 / 11 | 0 | 0 / 2 | 3 / 5 | 1 / 0 |
| 6287efae | 461381 | 100,000 | 128 | 32 | 260 / 250 | 2 | 3 / 24 | 9 / 30 | 70 / 68 |
| 6287efae | 472393 | 8,000,000 | 6 | 12 | 13 / 11 | 0 | 0 / 0 | 0 / 2 | 7 / 5 |
| 1b31acb3 | 483409 | 100,000 | 80 | 32 | 169 / 151 | 0 | 0 / 44 | 4 / 24 | 47 / 48 |
| 1b31acb3 | 494423 | 8,000,000 | 8 | 16 | 15 / 17 | 0 | 0 / 0 | 0 / 0 | 4 / 4 |
| aabca7c8 | 505447 | 100,000 | 96 | 32 | 195 / 187 | 2 | 0 / 27 | 3 / 19 | 60 / 63 |
| aabca7c8 | 516457 | 8,000,000 | 8 | 16 | 16 / 16 | 0 | 0 / 0 | 0 / 0 | 7 / 8 |
| b033b751 | 527479 | 100,000 | 80 | 32 | 168 / 150 | 2 | 0 / 22 | 3 / 21 | 61 / 57 |
| b033b751 | 23761 | 8,000,000 | 8 | 16 | 19 / 13 | 0 | 0 / 0 | 0 / 1 | 6 / 7 |

**Selected Smart, `b033b751`.** New Smart won 168 of 320 fresh games
against shipped Smart, with 150 losses and two draws. Of 160 pairs,
147 finished level. Eleven draw seeds favored the candidate and two
favored the release (exact sign test p = 0.0225). Flagged sacrifices
occurred in 46 games for each side, with 61 events for new Smart and
57 for shipped Smart. The many revisions tested make this an exploratory
result. At desktop settings it matched the earlier 19–13 score of
`1ec17195` on the same seed. Thirteen of 16 pairs split.

The previous best large benchmark by score was `51d7baf9` on seed
351239. On the same 384 games against the release, the selected AI won
207, lost 173 and drew four, up from 206 wins, 174 losses and four
draws. The score counts each draw as half a win. Only four command
sequences changed, and the sole result change was a win in EL2 pair
33, second seat. The audit again found zero futile attacks and three
costly trades against 36 and 27 for the release. This is a selection
replay, excluded from the fresh sample. A one-game difference cannot
establish superiority over the earlier version.

The defensive correction used to choose a safe block, then reopen its
pass with one eighth of the search budget. Smart now keeps that pass
after the correction. Ordinary incomplete plans can still reconsider
spare blockers. In EL1 pair 12 of seed 505447 the second search spent
a defender to absorb four more damage. Retaining only block #10 on #7
turned a round 16 loss into a round 13 win. Of 384 development games
against shipped Smart, two command sequences changed and the other
result was unchanged. This replay scored 196–186 with two draws.

**Checking attacks before Gnaw, `aabca7c8`.** New Smart won 195 of
384 fresh games. Shipped Smart won 187 and two ended in simultaneous
draws. Of 192 seat-swapped pairs, 180 finished level. Eight draw seeds
favored new Smart and four favored shipped Smart (exact sign test
p = 0.388). The audit flagged three costly trades in three games for
new Smart and 19 in 16 games for shipped Smart. At desktop settings
the score was 16–16 with no flagged costly trades or futile attacks.
The win counts do not establish an overall advantage.

When the search budget runs out at Gnaw after declaring attackers,
Smart now tries ending the phase on a copy and checks the resulting
blocks. Gnaw removes a graveyard card, so the trial can retain that
action without committing the attackers. The check leaves completed
searches alone.

On seed 483409, EL1 pair 35, second seat, Smart used Gnaw in round
12 and kept all four rats. Two of those rats blocked in rounds 18
and 19. Smart then attacked with eight creatures and won in round 20.
Previously it lost in round 14. This was the only change in accepted
commands in 320 replayed games against shipped Smart. The result moved
from 169–151 to 170–150. These games informed the fix and are excluded
from the fresh sample.

The EL2 round-four trade in pair 4 of seed 505447 lost a creature
for two damage. In self-play from that position, the original line
lost in round 13. Passing lost in round 18. All 25 alternatives
lost, including casting JYHD and LSST without attacking. Another 27
sequences spanning rounds two and three lost in rounds 10–18. This
does not establish that the loss was forced. The archive includes the
position and self-play logs under GraveTempoFresh/self_play. Each
line uses J for JYHD, F for CRBL, L or G for LSST on #6 or #2,
A or B for attacking with #6 or #2 and P for passing.
In the opening tests W summons SLWL and E summons KBEL. The round
three test uses L on the wall. All self-play tests use the new AI
on both sides and are excluded from the head-to-head scores.

**Losing more creatures than the defender, `1b31acb3`.** New Smart won
169 of 320 fresh games. Shipped Smart won 151. Of 160 pairs, 145
finished level. Ten draw seeds favored new Smart and three favored
shipped Smart (exact sign test p = 0.0923). The 44 futile attacks
by shipped Smart occurred in 19 games. The audit flagged four costly
trades for new Smart and 24 for shipped Smart. At the desktop
budget, shipped Smart won 17â€“15. Fifteen of 16 pairs split, and
neither side had a flagged costly trade or futile attack.
The win counts do not establish an overall advantage.

A cut search could accept a double block that killed a leader and
weakened the rest of the attack. Smart now checks the resulting army
values after both sides lose units. If it loses more units, gives up
over 25% more value than the opponent and deals at most two damage,
it can keep the summons and hold back. This check leaves attacks
within finishing range and completed searches alone.

In EL2 pair 101 of seed 461381, first seat, Smart previously lost
two Queens for one worker and two damage against a hero at 32 health.
Keeping both Queens and casting TIQN and MOTI changed a round 10 loss
into a round 27 win. Across 512 development games, the score moved
from 260â€“250 with two draws to 261â€“249 with two draws. The only other
command changes began with shipped Smart in both EL1 games of pair
101. Both remained wins for new Smart. These games are excluded from
the fresh sample.

One issue remains in EL1 pair 35 of seed 483409, second seat. The
search stopped at Gnaw after declaring two attackers. It committed
them before checking blocks, sent two more and lost all four without
damaging the opposing hero. Testing a pass after Gnaw on a copy
revealed the loss before either attacker was committed. The archive
includes the position before command 65 for further testing.

**Discard after declaring an attack, `6287efae`.** In 512 fresh
games, new Smart won 260 and shipped Smart won 250. Two games reached
the round limit. Of 256 seat-swapped pairs, 239 finished level. Ten
draw seeds favored new Smart and six favored shipped Smart (exact sign
test p = 0.454). The audit flagged fewer costly trades in both editions
(5 vs 14 in EL1 and 4 vs 16 in EL2). Low-pressure blocker sacrifices
remained similar, with 70 vs 68 events across 53 games on each side.
At the desktop budget, new Smart won 13 games and shipped Smart won 11.
Eleven of 12 pairs split. Neither sample establishes an overall win
advantage.

Smart normally revisits a plan after a random discard because the
actual hand can differ from the forecast. In a full-information duel
it now keeps a final pass after MALS when no eligible spells remain.
Creatures in hand are ineligible. With hidden hands, remaining spells
or further actions in the line, Smart still reconsiders the decision.

In EL2 pair 62 of seed 439357, first seat, the opposing hand held
one spell. After MALS discarded it, the old revision reopened the
search and spent OCLV on creature #3. The new revision finished
the attack, kept OCLV and found a forced win in round eight after
casting AWAK. A round 10 loss became a round 10 win. This was
the only change in accepted commands across 384 matched games. New
Smart finished 198 to 186 against shipped Smart, up from 197 to 187
for revision `8eb47a60`. These development games are excluded from
the fresh sample.


**Trample and the next attack, `8eb47a60`.** In 384 fresh games,
new Smart won 197 and shipped Smart won 187. Of 192 seat-swapped
pairs, 181 finished level. Grouping by draw seed, seven favored new
Smart and three favored shipped Smart (exact sign test p = 0.344).
The audit flagged one futile attack against 32, three costly trades
against 29 and 55 lost blockers against 64. Overall strength remains
uncertain. At the desktop budget with two search workers, new
Smart won 13 games and shipped Smart won 11. Eleven of 12 pairs
split. This small sample does not establish a desktop advantage.

Smart's single-block plan used to stop after giving each attacker a
blocker. A six-power trampler could still deal two lethal damage through
a four-toughness blocker. Smart now allocates spare blockers to absorb
the remaining damage, accounting for wounds and Stone Skin. When the
defender needs more blocks than there are attackers, the counterattack
check can search up to 2,000 positions instead of 1,000.

In the saved EL2 round 15 position from seed 417337, pair 79, second
seat, the five-block plan left the defending hero dead. A sixth block
kept that hero at two health and allowed a winning counterattack. Smart
now uses Sting and holds its army. Self-play from that position changed
from a round 16 loss to a round 16 win. The full replay against shipped
Smart also changed from a round 16 loss to a round 16 win. Its first
different decision came earlier, in round eight, when Smart held the
trampler after using Sting. The 448-game replay finished with
241 wins for new Smart, 205 for shipped Smart and two draws. Four
other games changed commands and kept their previous winners. This
seed was used during development and is excluded from fresh results.

**Protecting a summon, `eb82aa87`.** In 448 fresh games,
new Smart won 240, shipped Smart won 206 and two were draws.
New Smart scored 53.79%. Of 224 pairs, 205 finished level. Grouping
by draw seed, 14 favored new Smart and one favored shipped Smart
(exact sign test p = 0.00098). The audit flagged one futile attack
against 21, six costly trades against 18 and 65 individual blocker
sacrifices against 67. These results cover all changes since release
with one search worker, 100,000 positions and a five-second limit.
A separate desktop run split 16 to 16. Both sides had zero futile
attacks, zero costly trades and three flagged blocker sacrifices.

After dropping an attack into a wall, Smart could keep the planned
toughness bonus on the former attacker and leave a new creature exposed.
It now simulates the start of the enemy turn. If the summon dies to
one Sting, Smart tries summoning first and moving the bonus. Both
creatures must then survive a Sting individually. This checks one hit.
An opponent with several sources can still combine them.

In EL1 pair 56 of seed 406327, second seat, Smart moved LSST to the
new Shaman in round four. The Shaman survived to use Sting with Rally.
In self-play this turned a round 12 loss into a round 18 win. Against
shipped Smart the round 12 loss became a round 14 win. The other
383 games kept identical command sequences, giving new Smart 195
wins and shipped Smart 189. One worker stopped after the Godot banner.
Its 12 games were rerun with the original seed, settings and verified
script hashes. Both editions passed replay validation.

**Holding a lone attacker after a summon, `69e70615`.** In
384 fresh games, new Smart won 194 and shipped Smart won 190. Of
192 pairs, 180 finished level. Seven seeds favored new Smart and
five favored shipped Smart (exact sign test p = 0.774). The result
leaves overall playing strength uncertain. New Smart had zero futile
attacks and two costly trades against seven and 13 for shipped Smart.
The audit flagged 51 individual blockers on each side. The run used
one search worker with a five-second limit at 100,000 positions.

When the engine finds no escape, its first move can still be a useful
summon. Previously Smart checked a losing attack only if it was the
first command. It now also checks a lone attack queued after spells
or abilities. Smart keeps the opening actions and passes if the exchange
check rejects the attack and the guard finds no forced win for the
opponent after passing. A limited search can still miss a forced win.

In EL2 pair 78 of seed 395309, first seat, Smart summoned OGKN in
round six. Its ogre then died for no gain to a visible blocker. In
the replay, Smart kept the ogre and sent three attackers with VOLC
in round seven. In a separate continuation from the saved position
with new Smart on both sides, the enemy ended on 18 health instead
of 31. Both lines still lost in round seven. The 384-game replay matched
the prior revision's 202 wins and 182 losses. New Smart's futile
attacks went from one to zero and costly trades from two to one.
The only other changed game was EL1 pair 91, where shipped Smart
chose Brood over SPFG. Both versions lost that game as well.

**Saving redundant blockers.** In 384 fresh games `04f2b7b0` won 202
and shipped Smart won 182. Of 192 seat-swapped pairs, 180 finished
level. Eleven draw seeds favored new Smart and one favored shipped
Smart (exact sign test p = 0.00635). The audit flagged one futile
attack against 23, two costly trades against 24 and 47 low-pressure
blocker sacrifices against 45. Each side lost one flagged blocker
whose omission would have left both heroes' health unchanged.
The two targeted improvements below did not produce a lower overall
sacrifice count than shipped Smart on this sample. These games used
one search worker with a five-second limit at 100,000 positions.

The Chump column counts fights, so it cannot distinguish losing three
blockers from losing one in the same fight. The report now also counts
individual flagged blockers. The unchanged HP count is the subset for
which omitting that blocker alone left both heroes' health unchanged.
It does not imply that the entire group could safely stay home. It also
does not measure regeneration costs or creature abilities.

**Replaying seed 373279.** In EL1 pair 26, second seat, Smart used to
wake a creature and send all three defenders against the same attacker.
Revision `561e861d` tried the weakest ready blocker alone, resolved the
turn transition and asked the engine to prove the win again. It kept the
original deadline and position budget. The reduced group had to keep
at least as much health, leave the opponent no healthier and win within
the same number of turns. Two creatures survived and one joined the
next attack. Smart still won in round nine. The 320-game replay had
165 wins and 155 losses, matching `51d7baf9`. Flagged blockers fell
from 60 to 58. One other game diverged on a shipped Smart move.

In EL2 pair 35, second seat, two Velos died forcing a single
regeneration. Revision `04f2b7b0` dropped the last blocker after
checking that both heroes had the same resources, the same other
creatures survived in the same state and the random state matched.
One Velos survived. The hero still had 12 health and still lost in
round seven. The 320-game replay of seed 373279 again had 165 wins
and 155 losses. The only command changes from `51d7baf9` were in
these two games. The number of fights flagged for new Smart remained
51. The individual blocker count dropped from 60 to 57, and the
number with unchanged hero health dropped from five to zero.

**Lifetap follow-up, `51d7baf9`.** Across 704 fresh games on
seeds 351239 and 373279, new Smart won 371, lost 329 and drew four.
It scored 52.98%. Of 352 pairs, 323 finished level. Grouping by
draw seed, 21 favored new Smart and four favored shipped Smart (exact
sign test p = 0.00091). The first batch scored 54.17% and the second
51.56%. The audit flagged zero futile attacks against 46 and seven
costly trades against 58. Low-pressure sacrifices were more frequent
at 101 against 96. This comparison measures all changes since release.
The sample used one search worker and a 100,000-position budget with
a five-second deadline. At the desktop budget with two workers, all
12 pairs split and each AI had one costly trade. That small sample
leaves the desktop strength difference uncertain.

**Why the attack was cancelled.** In EL1 pair 80 of seed 340231,
first seat, Smart had already summoned WTEL, declared its
dragon and given it Lifetap. Its cached plan would then enchant an
enemy creature with Lifetap. Smart rejected the target correctly, but
its new search cast Fog and stopped its own attack.

In full-information games, if the rejected spell was the final cast
before passing, Smart can now keep the attack. It tests a lone Lifetap
attacker against no block and at most one legal blocker. It requires a
health gain and enemy damage if unblocked, and a surviving attacker and
dead blocker without hero health loss if blocked. Multiple blockers
still go to the full search. In the saved position the two heroes
started at 43 health. The unblocked result was 51 to 35, and blocking
cost the defender its dragon. Defensive spells remain available. In
the actual replay, shipped Smart used its own Fog after using the
dragon's breath. New Smart retained Fog and won in round 30 after
previously losing in round 27. The 512-game replay on seed
340231 still finished with 258 wins, 248 losses and six draws.
In EL1 pair 99, second seat, a win became a loss. The first changed
command there was shipped Smart choosing Brood over SPFG in round
19. Timed decisions can vary. The other 510 games had identical
command sequences.

**Reconsidering summons, `13446b53`.** In 512 fresh games at
100,000 positions per decision, new Smart scored 50.98%. All six draws
were simultaneous defeats. The audit flagged zero futile attacks and
seven costly trades for new Smart, compared with 30 and 24 for shipped
Smart. Low-pressure sacrifices were close at 80 and 81. Of 256 pairs,
243 finished level. Grouping by draw seed, eight favored new Smart and
four favored shipped Smart (exact sign test p = 0.388). This leaves
the win-rate advantage uncertain. These games used one search worker.
The earlier desktop results apply only to their respective revisions.

**Why the type of spell matters.** A cut search can cache a sequence
that opens with a spell, declares a group of attackers and spends the
remaining ether on a summon. When ready defenders outnumber that group,
Smart now searches again after the opening spell. In EL1 pair 91 of
seed 318211, second seat, it cast VOLC after FLIC and held both
attackers back. A separate search from the original position at
500,000 and 2,000,000 positions chose the same sequence. In the full
game against shipped Smart the round 11 loss became a round 14 win.

The first version, `04ad0210`, also reconsidered tactical spells. It
gave up a planned mana drain in EL2 pair 100, first seat, turning a
round 25 win into a round 9 loss. The two changes cancelled out in
the 480-game replay at 245 wins, 233 losses and two draws. The narrower
rule keeps the mana drain. On the same
480 games it won 246, lost 232 and drew two. Compared with
`1223180e`, the other 479 command sequences were identical.
The two saved positions are `el1_reconsider_group` and
`el2_keep_mana_drain`. The table lists fresh seeds separately for
each revision. The replay of seed 318211 is excluded from those rows.

**Fresh games for `1223180e`.** Across seeds 296203 and 318211 the
new AI won 341 games, lost 329 and drew two. Its score was 50.89%.
Of 336 seat-swapped pairs, 314 finished level. Grouping by draw seed,
14 favored new Smart and eight favored shipped Smart (exact sign
test p = 0.286). This leaves the overall strength difference uncertain.
The clearest change was in attacks. The audit flagged zero futile
attacks against 32 for shipped Smart, and nine costly trades against
37. Low-pressure sacrifices were closer at 82 against 88. These are
event counts. Some sacrifices pay off later. Mean decision time was
33.82 ms for new Smart and 33.87 ms for shipped Smart.

**Desktop settings for `1223180e`.** With two search workers and
a five-second limit, each AI won 12 games on seed 307207. Every
pair split. Both had zero futile attacks, zero costly trades and
three low-pressure sacrifices. These 24 games are too few to establish
whether the trade improvement carries over to the desktop budget.

**Redraw and discard tests.** In the 32-game desktop replay of seed
241151, `4e44d5ee` won 15 and shipped Smart won 17. One worker
failed before Godot opened its log. Its four games were rerun with
the same release, AI script hashes, settings and shard. In EL2 pair 4,
first seat, Curse had only one eligible creature. Retaining the
planned end of the attack avoided cancelling it with Fog and turned a
round 22 loss into a round 20 win. In EL1 pair 4, second seat, Smart
returned the attacking dragon to hand instead of redrawing the hand
and losing it. The game went from a round 25 win to a round 27 loss.
The exchange saved material but did not secure a better result.
A separate desktop self-play trial that redrew the hand and then
withdrew the dragon also lost, in round 31. Timed runs can diverge
even for unchanged decisions.

**Withdrawal after a redraw, `be7b9979`.** In the 224-game replay of
seed 252127 new Smart won 115 games, shipped Smart won 105 and four
games drew. In EL1 pair 32, first seat, the new AI withdrew its lone
attacker after redrawing. It avoided a triple block and won in round
17 after previously losing in round 16. The other 223 outcomes held.
In a separate replay of 288 games on seed 237131 all outcomes held.
The new guard leaves unopposed attacks and mandatory attacks alone.

**Desktop follow-up.** In another trial of the same round 9 dragon
position, redrawing and accepting the loss of the dragon won in
round 25 with one health remaining. Passing without a redraw lost in
round 25. Revision `1223180e` leaves the longer search in charge if
the alternative to a personal redraw would return a larger opposing
army to hand, giving the enemy the first chance to replay it.

**Crowded battles.** The rules search previously restricted itself
to a single reply beyond depth nine. When that reply was a pass, it
could value a long attack as a win without testing any blocks.
Revision `1223180e` allows one additional block plan if there is
still room to resolve the fight. The original opponent's limits are
unchanged. In a saved position from EL1 pair 19 of seed 274177,
Smart had 2 health and 18 cards in round 15. It now develops its army, heals to 37 and
holds back the attack.


In a separate 256-game replay of seed 274177, the new revision won
135 games against 121 for shipped Smart. In the second seat of EL1
pair 19 the first change came in round 13. Smart cast SHCL on #5
before attacking. It won in round 15 and never reached the saved
position. This replay used a previously examined seed and is excluded
from the fresh results.

**Desktop sample for `24ad73a7`.** Fifteen pairs split and shipped
Smart won both seats in EL2 pair 4. Mean decision times were 629 ms
for new Smart and 615 ms for shipped Smart under parallel load. Both
made the same costly trades in rounds 9 and 16 of EL1 pair 4 from
the second seat. This sample provides no evidence of a desktop
win-rate improvement.

**Control spells and double blocks, revision `24ad73a7`.** Six of
72 fresh seeds favored new Smart and one favored shipped Smart at
100,000 positions (two-sided sign test p = 0.125). Both draws hit the
round limit. The sacrifice counts were equal. These flags count blocks
under light pressure, including some useful exchanges. For example, in
EL1 pair 17 of seed 226103, two small blockers each prevented one
damage and one point of healing for the opponent.

On the 240-game replay of seed 215087 only EL2 pair 0, second seat,
changed commands. New Smart took the Tick Queen in round 7. After
the opponent summoned the Tick Mother it dispelled Mana Vortex and
took the Mother in round 8. The round 13 loss became a round 19 win,
bringing the replay to 125 wins against 115. The choice depends on a
predicted reply, so a different opponent may decline to summon.

On the separate 352-game replay of seed 226103 only EL1 pair 62,
second seat, changed commands. Reversing the two blockers in round 5
left the 4/2 ready to counterattack instead of the 3/1. Both orders
forced the attacker to spend its last ether on regeneration. Smart won
in round 8 with one health remaining after previously losing in round 9.
The replay finished 181 to 169 with two draws. Both targeted pairs
split at desktop limits and reached different positions. Neither set
of targeted games counts toward the fresh results.

We also loaded both saved positions directly with two workers,
8,000,000 positions and a five-second deadline. Smart kept the dispel
but assigned one blocker to each attacker in the second position.
This missed the expected 4/2 survivor. In separate self-play trials
from that position both the split and grouped assignments lost in
round 9 at these settings. The improved order applies when the search
selects a double block. It does not force the two blockers to group.

**Preserving a third blocker, revision `34e37915`.** In 352 fresh
games six seeds favored new Smart and two favored shipped Smart
(two-sided sign test p = 0.289). New Smart made fewer flagged costly
trades, but sacrificed blockers more often. Both draws were simultaneous
deaths. The win-rate difference remains inconclusive.

On the 240-game replay of seed 215087 the only changed game was EL2
pair 46, first seat. New Smart detected that a free capture gave the
opponent a forced win next turn. Passing retained three blockers and
survived the recorded counterattack with two health in a separate
rules test. In the actual rematch shipped Smart healed instead and
won in round 9 instead of round 7. The replay stayed at 124 wins to
116, with zero futile attacks and three costly trades for new Smart.

**Gaze before blocks, revision `8837e866`.** The 240 fresh games
favored new Smart on four seeds and tied on the other 56 (two-sided
sign test p = 0.125). The win-rate advantage remains uncertain.

On the separate 528-game replay of seed 202049, only EL2 pair 97,
second seat, changed commands. New Smart considered the defender
using Gaze before assigning blocks and passed in rounds 12, 14, 15
and 24. It found a winning attack in round 26, reversing a round 14
loss. That brought the replay to 269 wins against 259, with seven
costly trades against 31. The targeted desktop rematch of this pair
split in round 8, before the position arose. Neither replay is included
in the fresh sample.

At the desktop limits of two workers and five seconds per decision,
`d581a5cc` won 25 games and shipped Smart won 23. Only one of 24
seat-swapped pairs had the same AI win both games. New Smart averaged
743 ms per decision and shipped Smart averaged 720 ms. Parallel jobs
shared the CPU, so these timings may differ from a single live duel.

**Fresh games for `d581a5cc`.** At 100,000 positions the new AI won
50.76% of 528 games. Across both editions, five seeds favored the new
AI, two favored shipped Smart and 125 were tied (two-sided sign test
p = 0.453). Costly trades affected eight games for the new AI and 22
for shipped Smart. The lower flag counts do not establish a win-rate
advantage. In EL2 pair 97, second seat, Smart still sent three attackers
into Gaze and multiple blocks in round 12. It lost all three without
dealing hero damage. Repeating the position with a single pass only
delayed the loss because Smart chose the same attack again.

**Matched replay of seed 186007.** We investigated the five pairs that
shipped Smart won from both seats at 100,000 positions. Replaying all
396 games with `d581a5cc` changed the accepted moves in six games.
Four losses became wins, two remained losses and no win changed.
The new total was 198 wins to 192 with six draws. The four reversals
are development examples and are excluded from fresh comparisons.

| Edition and pair | New decision | Outcome against shipped Smart |
|---|---|---|
| EL1 11, second seat | Keep a planned pass after summoning when none of the attackers would naturally wake. | Round 18 loss to round 17 win |
| EL1 46, first seat | Read the enemy reply before sacrificing a blocker for Burning Spores, even at zero ether. | Round 7 loss to round 11 win |
| EL2 12, first seat | Return the enemy's last flyer to hand and discard it in round 20 while retaining enough ether to summon a threat. | Round 27 loss to round 25 win |
| EL1 30, first seat | Strengthen the lone unblocked flyer in round 7 instead of summoning another. | Round 8 loss to round 9 win |

Revision `0ccaa4b9` included the first three fixes. The flyer check
in `d581a5cc` compares the original summon and the buff when the
opponent must pass defence. It searches for a win after a likely
counterattack. Other replies remain possible, so the resulting line
still goes through the normal safety check. In EL1 pair 55, using a
free draw after cancelling an attack extended a loss from round 14 to
round 21. The planner checks that resting the drawing creature does
not increase predicted incoming damage.

**Desktop results for `92c0e17f`.** All 12 pairs split. Neither side
had a futile attack or a costly trade. Each had seven flagged sacrifices.
Mean decisions took 520 and 521 ms. These games do not establish an
overall desktop win-rate advantage.

**Desktop results for `a791a99c`.** New Smart won both seats in one
pair and the other 27 pairs split. The small number of pairs with
different outcomes makes the win-rate result inconclusive. Mean
decisions took 637 ms for new Smart and 619 ms for shipped Smart.
The targeted EL2 wins below also reproduced in `92c0e17f`.

**Rechecking the first attack.** In EL1 seed 181081, pair 69, the search
only finished one step before its budget ran out. It cached an attack
after Gnaw, then added two attackers on the next search. All three died
without inflicting damage or removing any defenders. Revision `92c0e17f`
rechecks the first attack after any ability when the search stopped
before the blocks. The replay kept Gnaw and passed. The game was still
a loss in round 17 instead of round 16. The other flagged attack, in
pair 6, occurred after a separate search and stayed unchanged. That game
remained a round 13 win. The targeted replays are excluded from the table.

The full matched repeat of seed 181081 with `92c0e17f` changed the
accepted commands in three of 480 games. No winner changed. New Smart's
futile attacks decreased from two to one and its costly trades from
three to two. The same attack in pair 69 accounted for both reductions.
The repeat is archived as GnawMatched and is separate from fresh testing
because pair 69 informed the fix. On fresh seed 186007, new Smart
recorded zero futile attacks versus three, and eight costly trades
versus 20. Shipped Smart won two more games out of 396.

**Targeted desktop replay for `a791a99c`.** EL2 pair 0 from seed 165901
used PRB5 versus PRR5 with draw seed 631760311. In the first seat, new
Smart attacked with four creatures on round 9 and cast Overload on a
smaller attacker. That forced both walls to cover the two largest threats
to avoid lethal damage from combat alone. The defender lost two health,
sacrificed a wall for healing and removed an attacker. New Smart won
in round 25. At four health instead of three, the defender could safely
pick off a small attacker. The planner leaves that case to the search.

In the second seat, new Smart used the Hellfire wall to stop the largest
attacker and the other wall to kill a smaller one. Waiting until after
the ether refresh let it spend 14 instead of two on toughness before
casting Cannibalism. Smart reached 36 HP instead of 23 and won in round
26. An earlier build with only the defensive change (`33cf4363`) split
the pair. With both changes the result went from two losses to two wins.
These replays used the same two-worker desktop settings as the original.
They are excluded from the fresh comparison because the decisions were
developed on these positions.

**Desktop results for `b1353ecc`.** Fifteen pairs split and shipped Smart
won both seats in EL2 pair 0. Mean decision times were 674 and 659 ms.
This sample does not show a desktop improvement. Both new Smart trade
flags came from EL1 losses. In pair 0, first seat, the seven-creature
attack in round 13 cost three points of army value for two damage.
In pair 4, second seat, two attackers went into blocks in round 9 while
the hero healed. The defender lost no army value. Simply healing and
holding still lost in a lower-budget replay. Neither flag by itself
shows how to reverse the game.

**At 100,000 positions for `b1353ecc`**, new Smart won 318 games and
shipped Smart won 290. Out of 152 seeds, 14 favored new Smart, three
favored shipped Smart and 135 tied (exploratory exact sign p = 0.0127).
The audit found zero futile attacks versus 38, seven costly trades
versus 53 and 96 sacrifices versus 103. Mean decisions took 34.77 and
39.00 ms. Replaying all 46,852 accepted commands through Godot
reproduced every result and round count.

**Blocking orders and counterattacks.** Revision `529af43b` checks for
a lethal reply after simulating individual defensive plans when the
original search stops early. It also checks whether the opponent can
spend leftover ether on Brood before the next refresh. When the opponent
has more health left than the power of the entire friendly army, Smart
can decline an exchange that costs a creature for one damage and loses
substantially more board value than the opponent.

The targeted replays use seed 141073, 100,000 positions and one worker.
In EL1 pair 75, keeping the army home on round 11 avoided a fatal
counterattack and led to a win in round 21. In EL1 pairs 20 and 23,
Smart avoided costly one-damage attacks. Both were still losses.
In EL2 pair 1, Smart denied the defender two Brood summons in round 9
but took another costly trade in round 10 and lost in round 12.
These replays are excluded from the fresh results.

**Lifetap reserve.** Revision `b1353ecc` also examines a lone sacrifice
when the defender has enough health to withstand the full opposing army.
It checks how much health the other Lifetap fighters could recover by
counterattacking while leaving the saved fighter ready. It discounts the
largest hit for each ready enemy blocker. Spells and activated abilities
can still change that estimate.

On seed 141073, EL1 pair 109, first seat, declining the block in
round 9 kept a 4/4 Lifetap fighter. The original round 27 loss became a
round 29 win. At 16 HP instead of 37 on the same board the AI still
blocks lethal damage. All five targeted decisions from this seed changed
as expected in `b1353ecc`. Two losses became wins. The other three
remained losses.

**At 100,000 positions for `d58c3567`**, the two fresh batches yielded
335 wins for new Smart, 311 for shipped Smart and two simultaneous draws.
Of 162 distinct seeds, 14 favored new Smart, three favored shipped Smart
and 145 tied (exact sign p = 0.0127). The smaller batch alone favored
shipped Smart by two games. Treat these tests as exploratory given the
repeated revisions. Mean decision times were 33.45 and 36.69 ms.
New Smart had zero futile attacks versus 24 and seven costly trades
versus 30. The totals include all flags even when a sacrifice helped.

**Desktop results for `d58c3567`.** The 16 pairs all split. The single
costly trade on each side came from the same attack in EL1 pair 6.
Both versions found a forced win in round 7, sacrificed a creature
and won in round 8. Mean decision times were 512 and 498 ms. This
small sample shows no desktop win-rate advantage.

**Health costs and direct damage.** Revision `d58c3567` checks a
one-turn reply after an attack line lowers the hero's health, even if
the opposing army alone cannot deal lethal damage. The reply uses the
same information policy as the search. Smart checks that holding is
safe before replacing the line.

In the targeted EL1 replay of seed 130973, pair 103, first seat, casting
CLFR triggered TRLB and reduced the hero from 17 to 14 HP. Shipped Smart
could finish the duel with Comet. The revised AI passed, survived Comet
with 1 HP and won in round 15. The reverse-seat win stayed unchanged.
This replay is excluded from the fresh results.

**Ordered blocks.** Revision `09aa402d` tries a spare defender behind a
blocker that would die. It resolves the whole fight and checks that the
extra defender stays ready and no other survivor or hero health is lost.
In four targeted EL1 replays from seeds 118211 (pairs 13, 68 and 71) and
126139 (pair 48), all four second-seat games added a supporting block.
In pair 68 the extra cover in round 13 turned a loss into a win. The other
three outcomes and all four reverse-seat games stayed the same. These
selected replays are excluded from the table.

On fresh seed 130973, 11 of 120 draw seeds favored new Smart and three
favored shipped Smart across editions (exact sign p = 0.0574). The
remaining 106 tied. The trade audit showed fewer costly attacks, but
the win-rate difference remains uncertain.

**Desktop results for `092c67ba`.** New Smart won 14 games and shipped Smart
won 13. One game reached the round limit. Neither side recorded a
futile attack or costly trade. The audit flagged nine chump blocks
in three games for new Smart and three in two games for shipped Smart.
Mean decision times were 835 and 726 ms respectively. Both sides
sometimes took five seconds. This sample is too small to establish
a desktop win-rate advantage.

**Earlier results at 100,000 positions.** Across both fresh batches for
revision `092c67ba`, new Smart won 430 of 840 games and shipped Smart
won 410. Of 210 distinct draw seeds, 17 favored the new AI and nine
favored shipped Smart (exact sign p = 0.169). This does not establish
a win-rate advantage. The audit flagged four futile attacks in four
games for new Smart and 82 in 39 games for shipped Smart. It flagged
23 costly trades in 23 games versus 65 in 50 games. Chump blocks were
similar at 128 and 129. Mean decision times were 35.73 and 36.31 ms.

**Crowded battles and mixed actions.** After revision `8183171e`, Smart
also evaluates blocks that assign a strong defender to a smaller attacker
and leave the largest attacker covered. It checks follow-up casts against
the same targeting rules as the first spell, and can keep spells and
abilities while removing an attack from a sequence.

The rules search now skips nested native lookahead when the acting hand
exceeds the native limit. Four one-worker decisions from EL1 pair 4 at
seed 86843 took 1261, 1960, 664 and 2475 ms before this change. In the
first test of the change they took 418, 483, 415 and 737 ms and chose
the same commands. These are isolated samples on a shared machine.

In the selected 100,000-position replays of seed 90743, EL1 pair 42 kept
both summons and withheld attacker 32. EL2 pair 55 kept Sting and both
summons while withholding attacker 6. The losses lasted one and two
rounds longer respectively. Both pairs still split against shipped Smart.
The first implementation (`62ad31c3`) failed a separate defence regression
because a saved instruction to preserve blocks has no command. Revision
`c9cc326e` handles that instruction before inspecting cast targets.

The selected desktop replay of EL1 pair 4 at seed 86843 with
`62ad31c3` recorded no futile attacks for new Smart, but shipped
Smart won both seats. The game had already diverged by round 7.
In the first seat the rules search committed six attackers on round
15 and four on round 16, before spending its remaining spells. The
opponent blocked both attacks without losing a creature or taking damage.
Revision `092c67ba` compares another candidate if the defender can
punish a group like that in the oversized-hand rules search. In those
two saved positions it used a heal and a summon respectively and kept
both groups back. The two positions are covered by
`el1_keep_overflow_swarm_15.json` and `el1_keep_overflow_swarm_16.json`.

The final selected replay of that pair used 100,000 positions per
decision. New and shipped Smart each won one game, on rounds 24 and 17
respectively. The audit flagged two costly trades for new Smart and
three for shipped Smart. In this unusually crowded matchup, 73 of
416 decisions by new Smart and 76 of 430 by shipped Smart had hands
too large for the native model. Mean times were 273 and 593 ms.
This replay uses a different search budget from the earlier desktop
test and is excluded from the fresh runs.

**Desktop results for `8183171e`.** New Smart won 31 games to shipped Smart's 29.
Only one of 30 pairs broke the tie, EL2 pair 4 at seed 86843. The
desktop sample is too small to establish a win-rate advantage. New
Smart had one futile attack and three costly trades, compared with two
and seven for shipped Smart. Mean decision times were 627 and 637 ms.
Both sides sometimes took nearly the full five seconds.

**Results at 100,000 positions.** Across both fresh batches of
revision `8183171e`, new Smart won 416 games, shipped Smart won 388 and
four reached the round limit. Of 202 distinct draw seeds, 13 favored new
Smart and two favored shipped Smart (exact sign p = 0.0074). Most seeds
tied. Mean decision times were 33.21 ms and 33.96 ms, respectively.

The audit flagged 11 costly trades in 10 games for new Smart and 36 in
34 games for shipped Smart. All 56 futile attacks belonged to shipped
Smart and occurred in 28 games. The audit counted 118 chump blocks for
new Smart and 117 for shipped Smart. These flags describe immediate
results. A creature that dies to a block can still enable a useful spell.

**Defence abilities.** Revision `47cd4cbe` checks whether a lone attack
into an effective block grants the defender a free Sting. In EL1 pair
40 from seed 66037, attacking let the shaman deal a point of damage
and ready again. The attacker died to the last point of damage in
round 12. Passing kept the hero alive and won in round 13 in the
selected replay. The pair went from two losses to a split.

**Recovering an attacker.** In the desktop run at seed 72719, shipped
Smart won both seats in EL2 pairs 5 and 13 with the same two starter
decks in reverse order. A worm dying to a block can enable Jury Rigs
to deal damage and recover the creature. Revision `8183171e` lets the
search keep such an attack when the spell is in hand, the grave was
empty, and a quiet reply lets the hero cast both spells. It still checks
for an immediately lethal counterattack. The opponent can disrupt the
recovery, so this is a possible plan.

On the selected desktop replay, both pairs split. Pair 5's worm attacked
on round 5. The hero summoned a second worm and used Jury Rigs in round 6,
then won in round 14. In pair 13 the hero kept the worm in round 5,
attacked in round 6, used Jury Rigs in round 9 and won in round 15.
These four replay games are excluded from the fresh results.

**Mixed blocks.** Revision `80943c98` considers single blocks before
grouping the remaining defenders, then uses spare blockers to stop any
uncovered attackers. In EL1 pair 59 from seed 57271, this found a single
block, a triple block and a final block that together killed two attackers
and prevented all hero damage. The new AI held back on round 12. It
still lost that seat, on round 19 instead of round 14.

**Planning around spells.** Revision `cfe0385c` checks a sequence with
a spell between attackers for a forced counterattack. It also compares
summons in hand before committing attackers to an expensive exchange
that depends on a redraw. In selected replays from seed 49831, shipped
Smart previously won both seats of EL1 pair 82 and EL2 pair 15. Both
pairs now split. Passing on round 10 led to a round-19 win in EL1.
Summoning before attacking with three creatures won on round 11 in EL2.
That attack still incurred a trade flag for losing three points of
creature value while dealing two damage.

**Earlier results.** Across both fresh 100,000-position batches for
revision `aedacf36`, new Smart
won 425 of 824 games (51.58%). Shipped Smart won 399. Of 206 distinct
draw seeds, 16 favored new Smart and four favored shipped Smart (exact
sign p = 0.0118). The audit recorded 2 versus 34 futile attacks, 16
versus 44 costly trades and 119 each for chump blocks. Mean decision
times were 36.52 ms and 35.24 ms. These are exploratory comparisons
across repeated revisions. In the smaller two-worker desktop test, all
16 pairs split, so a desktop win-rate improvement remains unproven.

**Planning after a summon or block.** Revision `0509de04` reconsiders
passing after adding a potential blocker to a threatened board. It also
reconsiders a non-winning sacrifice planned during defence once the new
turn begins. On the repeated development seed, EL1 pair 19 and EL2 pair
16 changed from two losses to a split. The first striker attacked after
the new flyer arrived, and Cannibalism left both walls available on round
13. EL2 pair 33 improved from a split to two wins. Pair 107 went from a
split to two losses after an earlier attack following a Brood ability.

Revision `aedacf36` checks whether a sequence of attacks after a safe
opening move allows a proven lethal reply. The damage estimate only
triggers a search. In the round-ten EL1 Lamia position, attacking with
both blockers left eight damage uncovered at eight health. Holding them
back delayed defeat from round 11 to round 12 in the isolated replay.

Revision `543d32b3` had fewer futile attacks and
costly trades on fresh seed 40183. Nine of the 224 pairs favored one
player, five for new Smart and four for shipped Smart. In the desktop
test only EL1 pair 4 broke the tie. Shipped Smart won both seats.
The first difference came in round nine, when shipped Smart summoned
LMWD and the new AI cast CLNP, attacked and cast FOGG. The desktop
sample is too small to establish which AI is stronger.

Seed 7015 was used for development. Compared with revision `1ec17195`,
four losses became wins and no wins became losses. Two were EL1 pairs
36 and 112, where the AI had traded stronger Lamias for cheaper blockers
and had dispelled its own attack tax before the opponent's lethal reply.

Revision `81689697` also simulated temporary ether spells to account for
Stasis and depleted spell uses. Across the two fresh 100,000-position
runs it won 580 games to 566 with six draws. Of 288 distinct draw seeds,
10 favored the new AI and four favored shipped Smart (exact sign p = 0.18).
The audit recorded 2 futile attacks versus 46 and 31 costly trades versus
63. Mean command times were 37.60 ms and 37.73 ms. The desktop-budget run
had just one pair favoring either AI. The results support an improvement
in immediate trade outcomes. A win-rate advantage remains uncertain.

Revision `7fbb1c4c` tried leading with the toughest blocker in each fight
when the defender outnumbers the attackers. In the selected replay of
EL2 pair 39 from seed 30987, this saved both rats against regenerating
blockers. The affected seat still lost, one round later.

Revision `543d32b3` reconsidered attacks after an ability drew a card when
the initial search had stopped before the opponent's blocks. In the
selected replay of EL1 pair 47 from seed 33863, the AI kept its Lamia
and used its draw ability on defence. The game lasted two rounds longer
and still ended in a loss.

## Initial comparison on Godot 4.8

The initial candidate's `combat_search.gd` SHA-256 starts with `851910c2`.
Subsequent revisions are reported separately below.

Counts are new Smart / shipped Smart. Each row covers EL1 and EL2.

| Seed | Positions | Workers | Wins | Draws | Futile | Trade | Chump |
|---|---:|---:|---:|---:|---:|---:|---:|
| 7015 | 100,000 | 1 | 327 / 313 | 0 | 1 / 25 | 15 / 30 | 107 / 113 |
| 12941 | 100,000 | 1 | 328 / 310 | 2 | 2 / 22 | 18 / 32 | 102 / 95 |
| 944 | 8,000,000 | 2 | 34 / 30 | 0 | 0 / 0 | 0 / 0 | 4 / 4 |
| 15777 | 8,000,000 | 1 | 29 / 31 | 0 | 0 / 0 | 1 / 0 | 1 / 2 |

Across the two 100,000-position runs, new Smart scored 51.25% with draws
worth half a point. Both draws reached the round limit. Of 320 distinct
draw seeds, 20 favored new Smart, 5 favored shipped Smart and 295 tied
(two-sided exact sign test, p = 0.0041). Mean command times were 40.71 ms
and 40.91 ms respectively under parallel load. The largest improvement
was in attacks that lost a creature for no return. Sacrificial block
counts were almost unchanged.

The two desktop-budget runs together yielded 63 wins to 61. Only three
seat-swapped pairs favored either opponent. These runs do not establish
a strength advantage at the desktop budget.

## Reproduce the comparison

Use Python 3, Git with the release commit available, Godot 4.8 and mounted
Etherlords game data. Pass `--el1` or `--el2` with the installation directory
for any game missing from the local profile. Use a new output directory for
each run. These commands use PowerShell.

```powershell
$godot = 'C:/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe'
$el2 = 'C:/Program Files (x86)/Steam/steamapps/common/Etherlords II'
foreach ($seed in 7015,12941) {
    python tools/duel_ai_compare.py --godot $godot --el2 $el2 --output "smart-$seed" --seed $seed --jobs 32 --workers 1 --pairs 160 --budget 100000 --ms 5000 --audit --moves
    python tools/duel_ai_compare_report.py "smart-$seed"
}
python tools/duel_ai_compare.py --godot $godot --el2 $el2 --output smart-timed --seed 944 --jobs 16 --workers 2 --pairs 16 --audit --moves
python tools/duel_ai_compare_report.py smart-timed
python tools/duel_ai_compare.py --godot $godot --el2 $el2 --output smart-fresh --seed 15777 --jobs 30 --workers 1 --pairs 15 --audit --moves
python tools/duel_ai_compare_report.py smart-fresh
```

For the newer rows, substitute the seed, pair count and job count in the
appropriate command. All 100,000-position rows used one worker with a
5-second deadline. Desktop runs used two workers unless marked otherwise.
To pool separate seeds from the same revision, give the report script
both log folders, for example `python tools/duel_ai_compare_report.py
TaxFresh TaxConfirm`. It checks the manifests and rejects mismatched
scripts, repeated seeds, replay selections and different search limits.

The first two runs limit the native search to 100,000 positions per decision.
The last two runs keep the desktop limit of 8 million positions and 5 seconds.
Omit `--workers` to test automatic worker selection.
Wall-clock cutoffs and parallel search can change the moves on replay.
The manifest records the release commit and SHA-256 hashes of all three
candidate scripts. Use `--only 36,104 --jobs 2` with the original seed and
pair count to replay selected pairs in both editions.

## Reading the trade audit

The audit replays the fight under the same rules without the attack or
individual block. It excludes creatures that would disappear anyway.
These counts can overlap and describe immediate outcomes.

* **Futile** counts attacks that lose a creature to a visible blocker without
  gaining army value, damaging the enemy hero or healing the attacker.
* **Trade** flags a net loss of at least three points of creature value for
  at most two damage to the enemy hero.
* **Chump** flags a sacrificed blocker when incoming power is less than
  half the defender's health. Preserving health can justify such a block.
  From run Order onward the log shows the HP difference for each hero
  compared with skipping just that block. For example, +6 own HP and
  ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¾ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¹ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¾ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢6 enemy HP means the block also prevented six points of healing.
  The flag definition is unchanged. With `--moves`, each `ACCEPT` line
  gives the command applied by the rules, including spell indices and
  variable amounts omitted from some human-readable move descriptions.

The report also prints the number of games with at least one flag in
each category, in the same order. For example, `games flagged=0/10/98`
means zero games with futile attacks, ten with costly trades and 98 with
chump blocks. One game can appear in more than one category. The strict
report checks the individual audit events against each side's totals.

## Follow-up comparisons

The next revision (`ecf99c50`) checked lone attackers even when the native
search completed. It counted legal blocks by ready creatures that cannot
attack when estimating counterattack damage. It also checked whether every
move loses next turn before giving up a fighter in an already lost game.

The following revision (`1ec17195`) also tests a double block led by the
toughest defender. Each revision uses the same shipped Smart opponent.
The reduced-budget runs use one worker and the desktop-budget runs use two.

| Revision | Seed | Positions | Pairs per edition | Jobs | Wins | Draws | Futile | Trade | Chump |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| ecf99c50 | 18071 | 100,000 | 140 | 28 | 284 / 274 | 2 | 1 / 18 | 15 / 23 | 82 / 85 |
| ecf99c50 | 21031 | 8,000,000 | 8 | 16 | 15 / 15 | 2 | 0 / 0 | 0 / 0 | 4 / 3 |
| 1ec17195 | 7015 | 100,000 | 160 | 32 | 327 / 313 | 0 | 1 / 23 | 16 / 28 | 107 / 112 |
| 1ec17195 | 23761 | 8,000,000 | 8 | 16 | 19 / 13 | 0 | 0 / 0 | 0 / 1 | 6 / 7 |

Seed 7015 repeats the first benchmark. Revision `1ec17195` scored 51.09%
and took 38.76 ms per command versus 38.49 ms for shipped Smart under load.
Of 160 distinct draw seeds, nine favored the candidate and two favored
shipped Smart (exact sign p = 0.0654). The other 149 tied. Versus the
initial candidate, one EL1 result improved and one worsened. The new
trade checks have not established an additional win-rate gain.

The desktop-budget run for that revision used fresh seed 23761. Three of the 16
seat-swapped pairs favored the new AI, all in EL1. The other 13 split.
The sample is too small to distinguish the lead from chance (exact sign
p = 0.25). Mean command times were 637 ms for the candidate and 679 ms
for shipped Smart with 16 games running concurrently.

The one remaining futile attack in that run occurred in EL2 pair 33.
At the desktop budget with two workers the earlier turns played out
differently. Neither opponent lost a creature for nothing in that replay.

## Replay notes

For comparison runs recorded with `--moves` from Order onward, replay
accepted commands under the current game rules without searching again.
Supply one edition per invocation. Use the same game data as the run.
This example checks all EL1 games in LifeReplay and optionally saves a
fixture just before the Lifetap decision, identified by pair, swap and
the serial number on the ACCEPT line.

```powershell
& C:/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe --headless --path game --script ../tools/duel_ai_replay.gd -- --game=el1 "--run=$env:TEMP/DemiSmart0411LifeReplay" --before=109:0:77 "--out=$env:TEMP/lifetap-position.json" "--el1=C:/Program Files (x86)/Steam/steamapps/common/Etherlords"
```

Omit both `--before` and `--out` for verification alone. The verifier
checks command serials, acting sides, arguments, outcomes, round counts
and log totals. The output path must be new. The strict comparison report
separately validates the experiment settings, seed pairs and audit counts.

The remaining desktop futile attack in revision `8183171e` occurred
at seed 86843, EL1 pair 4, swap 1, round 14. After three casts, the
native search sent creature 6 and the saved plan added creature 17.
The opponent used 3 to kill 17 and 24 to stop 6. This pair also had
34 decisions for new Smart and 41 for shipped Smart with more cards
in hand than the native model could represent.

The two futile attacks at seed 57271 both occurred in split pairs.
In EL1 pair 59, round 12, holding back delayed defeat from round 14 to
round 19. At one and eight million positions, the isolated one-worker
replay used Gnaw and held the attackers back. The mixed-block change
also protects both creatures at 100,000 positions in
`el1_keep_after_gnaw.json`. In EL2 pair 37, the hero had one health on round 15.
Passing and attacking both lost that round at all three budgets.

At seed 811 with 128 pairs, one worker, 100,000 positions and no deadline,
EL1 pair 3 and EL2 pairs 23 and 41 changed from two losses to a split after
the regeneration and Smoke fixes. Shipped Smart still wins both seats in
EL2 pair 121. The first difference is the round-six block assignment.
These selected replays are excluded from the fresh runs.

At seed 12941, EL2 pairs 36 and 104 accounted for both futile attacks
in the initial run. The next revision kept the first-striking flyer and
the last Tick Warrior in the respective fights. Both pairs still split.
At seed 15777, EL2 pair 13 went from two losses to a split. The new AI
attacked and cast Dark Forest on round five. In an isolated replay from
the same post-block position, passing lost on round eight while attacking
and casting Dark Forest won on round seven. The full replay also changed
an earlier block.

At seed 18071, EL2 pair 106 went from a split to two wins after the
double-block change. The AI summoned four creatures and kept its Tick
Queen back. The two 2/4 blockers could have killed it and survived.
This replay was used for development and is excluded from independent tests.

To replay only one matchup, add `--edition el2 --jobs 1 --only 106` to a
run with `--seed 18071 --pairs 140 --workers 1 --budget 100000 --ms 5000`.
