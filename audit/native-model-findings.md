# Native model audit

This supplements the main duel audit. These findings affect the compiled AI simulation and puzzle/proof search unless explicitly identified as shared live defects. No production code was changed.

The exhaustive single-card comparison completed for both mounted editions: EL1 510 item cases / 6,386 comparisons; EL2 634 item cases / 8,183 comparisons. All executed comparisons agreed with the live implementation. That is a baseline parity check, **not** evidence that the live rules match the original. A separate duplicate-enchantment matrix executed 4,034 legal sequences and found 86 mismatches. Six interaction contexts across 638 spell rows produced another 16,246 comparisons and 305 differing comparisons, including consequences of defects already listed in the main audit. The ledger records these separately; the difference counts are not counts of independent defects.

The completed [coverage ledger](coverage/native-model.json) maps all **684 edition/card rows and 285 effect enums**, with no pending source branches. All 58 specialization enum values were reviewed: 56 real non-artifact codes have 248 independent forced-success/failure original runs, `NONE` is a sentinel, and `ARTF` is a documented intentional compatibility difference. The separate [copy/mode closure records](coverage/native-state-balance.json) distinguish 14,569 successful copy/save/restore checks and the 284-card optional-mode contract from live/native parity. These are finite source and execution checks, not a proof over every possible effect combination.

Critical evidence and authored runners are preserved in [evidence/native-model](evidence/native-model/README.md). Short result names below refer to that directory: `focused.json` means `focused-results.json`, and the retained selection from `interactions.json` is `interaction-samples.json`. Full baseline and stress corpora remain in ignored build output.

## NM-001 — Creature enchantment copies lose or retain granted flags incorrectly (both models)

**Observed:** Cast Immobility (`IMMB`) twice on an ogre, dispel the first copy, then pass turns. The live game and original executable keep the ogre resting under the remaining copy. The native model readies it. This also reproduces for EL2 `ENFL` and `WNPZ`.

Conversely, pack a creature already wearing two Cloaks of Fear (`CLFR`), then dispel both. The live game and original permit a ground creature to block it. The model retains phantom flying, refuses that block and deals the attack to the hero. An equal 6/5 ogre blocker dies in the real/original fight; the model leaves it untouched and subtracts six hero health.

**Cause:** `game/native/el_duel_brain.c:2529` records only newly added flags (`t->worn_flags & ~was->worn_flags`). The second copy therefore records no independent grant; `unwear` at 2598 clears the first copy's flags despite the remaining copy. In the opposite packing direction, `game/src/duel/combat_brain.gd:1504` removes one copy to measure its marginal contribution, so neither of two identical copies records the shared flag; removing both clears nothing. This is the flag counterpart of existing **DUEL-007** (Self Repair regeneration), and should be fixed with the same per-source bookkeeping review.

**Evidence:** `build/audit-full/native-model/interactions.json`, cases `IMMB`, `ENFL`, `WNPZ`, `CLFR`; `original-interactions.json`, both editions. Original EL1 Cloak cast 005f3970 (`inspection/results/spell-batch-c2/f_clfr.txt`); the executed original oracle checks the actual block command after both removals. EL2 runtime evidence here is the inspection 1.01 executable; the native-vs-mounted-live mismatch does not depend on assuming that version equals 1.03.

## NM-002 — Removing one hero aura clears flags still supplied by another (both models)

**Observed:** Cast Haste (`HAST`) twice, dispel one, then attack a 6/5 ogre with a 6/5 ogre. Live and both inspection originals retain first strike and trample, kill the blocker and deal one excess damage to its hero (20 → 19). The model leaves that hero at 20. With two Fury (`FURY`) copies and one dispelled, the remaining copy still forces the opposing ogre to attack in live/original; native loses Berserk and skips that attack (hero 14 versus 20 after the corresponding phase sequence).

**Cause:** `game/native/el_duel_brain.c:2341` unconditionally removes `u->lent & c->flags` whenever *any* copies are subtracted. It does not check the remaining count or another aura granting the same flag. `drop_charm:1801` invokes this with -1 even while another copy remains. This also warrants checking cross-card overlapping grants, such as Haste and Critical Blow.

**Original anchors:** EL1 Haste per-creature apply/remove 00620d70 / 00620fb0 and Fury 0060f9f0 / 0060fbb0; EL2 inspection Haste 005eda64 / 005edbd4 and Fury 005e347b / 005e357b (`inspection/results/spell-batch-d/HAST.txt`, `FURY.txt`). Original and current outcomes are recorded in the two interaction result files. Final EL2 1.03 source parity is delegated to the color owners; the native-vs-live defect is confirmed independently.

## NM-003 — Forest copies and identities collapse into one removable effect (both models)

**Observed:** A hero has two Dense, Dark or Ancient Forests. Dispel one. One remains, so an opposing one-power Striped Rat still cannot attack in live and the original executables. The native model accepts its attack. Attempting to dispel the second copy is then incorrectly refused by native.

**Cause:** `game/src/duel/combat_brain.gd:461` packs only a single forest limit/price, and all three forest card identities share `enchantment_name` 74 at 1457. `game/native/el_duel_brain.c:5568` keeps only the greatest threshold; `dispel:4691` resets it to -1 when one forest is removed. Neither copy counts nor weaker remaining forests survive this representation.

**Evidence:** `focused.json` records all three cards in both editions: live `attack_accepted=false`, native `played=2` (dispel plus illegal attack), `limit=0`, `blind=0`, no crowding. `original-interactions.json` independently records the original refused attacks with one forest remaining. EL1 Ancient Forest attack permission 00627180 and per-creature application 006271b0; EL2 inspection 005f17d0 / 005f17f0 (`inspection/results/spell-batch-d/ANFR.txt`).

## NM-004 — EL1 Data Attraction triggers after its removal in the model

**Observed:** At 20 health, cast Data Attraction (`TRLB`) twice and dispel one copy. The second cast costs three health; the dispel triggers only the surviving copy for three more. The original EL1 executable and live leave 14 health. Native leaves 11, counting both pre-dispel copies. Removing the last copy likewise causes an extra draw/hit in native.

**Cause:** `game/native/el_duel_brain.c:4770` snapshots `pulls` before resolving the spell for both editions, then unconditionally consumes that number at 5643. EL1 instead dispatches to enchantments remaining after the spell; live implements that at `game/src/duel/state.gd:1896`. EL2 1.03 intentionally uses the pre-cast snapshot and is a negative control here.

**Original anchors:** EL1 TreeLibrary attach/detach 0061f6e0 / 0061bfd0 and successful-spell callback 0061f840 (`inspection/results/spell-batch-d/TRLB.txt`). `original-interactions.json` executes the complete sequence and records health 14; the duplicate matrix gives the matching live and differing model outcome with no blindness/capacity warning.

## NM-005 — The complete action list omits legal self-target Trade (both models)

**Observed:** A hero at 2 health has one 6/5 ogre and `TRAD`. Trade may name that ogre as both sacrifice and destroyed target, leaving no ogre and healing the hero to 7. Both original executables, live, and the native *resolver* accept this. The native complete/proof move list omits it entirely; with this board it lists no Trade cast.

**Cause:** `game/native/el_duel_brain.c:7394` skips `i == g` in the all-choice branch. Yet `cast_card:5284` explicitly implements `choice == target`. This can hide a needed defensive healing action from both AI and exhaustive proof search.

**Evidence:** `focused.json` records `self_choice_present=false`, `live.accepted=true`, native direct command `played=1`, both health 7. `original-interactions.json` records acceptance and +5 health in both inspection originals. This is an action-generation defect; no ordinary heuristic exclusion is involved.

## NM-006 — Runtime enchantment overflow silently produces an incorrect exact state (both models)

**Observed:** Start at the supported boundary with 48 Strength (`STRG`) enchantments on a 6/5 ogre. Cast one more Strength, then Cleansing (`CLSN`). Live removes all 49 and restores 6/5. Native leaves 10/5 with zero recorded enchantments. It reports `limit=0`, `blind=0`, and no packing crowding.

**Cause:** `game/native/el_duel_brain.c:2508` returns NULL at `MAX_ENCH` without setting `s->limit`, after the caller has already applied the stat change. The new effect is unrecorded and cannot be dispelled. Packing correctly detects an *initial* count greater than 48 (`game/src/duel/combat_brain.gd:916`), but not growth across that boundary during the simulated line. Other overflow paths explicitly mark incomplete states; this one can contaminate a supposedly exact proof.

**Evidence:** `focused.json`, `48 enchantments then add49 and cleanse`, both editions. The result is a current model-vs-live and self-consistency failure; no assumption about an original-engine capacity is necessary.

## NM-007 — The model merges base and X payments, changing payment-trigger effects (both models)

**Observed:** Hero 0 has 20 health, 50 ether, Ether Thorns (`MNTH`), a one-health Striped Rat with Redirection (`REDR`), and Winds of Flame (`WNFL`). Cast Winds of Flame for X=5. The base cost of one kills the rat through Redirection; the subsequent X payment deals five to the now unprotected hero. Both inspection originals and live finish at 15 health, 44 ether, rat dead. Native finishes at 20 health, 44 ether, rat dead.

**Cause:** `game/native/el_duel_brain.c:4759` adds X to the base cost, and `cast_card:4951` makes one `pay` call. The single six-point payment is wholly redirected before the rat dies. Live pays the initial cost in `game/src/duel/state.gd:1228`, then pays X while resolving the damage/wave effect at 1384. This affects variable spells when payment triggers can remove a redirector or otherwise change the second payment's treatment.

**Evidence:** `focused.json` and `original-interactions.json`, case `base and X payments under thorns and redirection`. The compact model result has `limit=0`, `blind=0`, no crowding. EL2 original runtime is 1.01; mounted live is the final rules implementation.

## NM-008 — Stat penalties under Delusion incorrectly receive the toughness floor (both models)

**Observed:** A 1/1 Striped Rat wears Delusion (`DELS`). Cast Weakness (`WEAK`) on it. The power penalty becomes a toughness penalty because the final stats are swapped, so the creature dies in live and both inspection originals. Native retains it at 0/1 with both enchantments.

**Cause:** `game/native/el_duel_brain.c:4484` swaps the granted power/toughness values, but then always sends ordinary negative toughness through `raw` and `settle_health` at 4493. This reapplies the ordinary minimum of one to a value that originated as power and must be allowed to reach zero. The same file's `shift_stats` and temporary-effect removal already handle this distinction explicitly; the enchantment application path does not.

**Evidence:** `focused.json` and `original-interactions.json`, case `DELS then WEAK reaches zero swapped toughness`, both editions. The broader interaction run also finds this with Dismay (`DISM`).

## NM-009 — End-turn enchantment events are reordered by effect family (both models)

**Observed:** Hero 1 already has Ether Chains (`ETCH`), then hero 0 casts `WETX` on hero 1 and ends the turn. The earlier Ether Chains expires before the later tax fires. Original and live leave health [20,19]. Native fires the tax while Chains is still active, leaving [19,19] in EL1 and [18,19] under EL2's doubled reflection.

**Cause:** `game/native/el_duel_brain.c:3626` dispatches all tax/venom damage before the timed hero-enchantment expiration loop at 3743. The hero representation contains counts but no event creation order. It cannot reproduce the original/live ordered callback sequence, so moving one fixed family earlier would only repair one ordering.

**Evidence:** `focused.json` and `original-interactions.json`, case `earlier ETCH expires before later WETX tick`. EL2 original runtime is 1.01, with its one-point mirror; the mounted final-rule comparison exposes two wrong reflected points. Other turn-end interactions in `stress.json` should be rechecked after retaining ordering rather than treated as independent root causes.

## NM-010 — Annihilation and Fury of Nature bypass Lifeguard in native (EL2 confirmed)

**Observed:** A 6/5 ogre has Lifeguard (`LFGR`). Cast Annihilation (`ANHL`) or Fury of Nature (`FRNT`). The original and live consume Lifeguard and keep the ogre alive. Native kills it. With Fury of Nature this also incorrectly increments its death/card count.

**Cause:** `game/native/el_duel_brain.c:5031` and `:5595` set damage directly to toughness and call `finish_unit`, bypassing the ordinary spell-damage path that consumes guards. The final **EL2 1.03** sources explicitly use ordinary creature damage, amount 1,000,000: Annihilation **006f9f90** (`build/audit-full/red/decompiled103/006f9f90.c:157`), and Fury of Nature **006e9a30**, call at **006e9d66** (`build/audit-full/green/dec103/006e9a30.c`). Both call **00752b30**, whose prevention path honors Lifeguard.

**Evidence:** `focused.json`, cases `ANHL into Lifeguard` and `FRNT into Lifeguard`, mounted EL2; `original-interactions.json`, inspection EL2; final 1.03 decomp independently supplied by the Red/Green card owners. EL1 uses the same native branches but its Lifeguard comes from an artifact, so this report does not claim an EL1 dynamic reproduction yet.

## NM-011 — Hero enchantments lose their caster, breaking ownership-sensitive removal

**Observed:** In EL1, hero 0 with Eternal Enchantment (`ETEN`) casts Envenom (`ENVM`) on itself, then dispels that enchantment. On a successful specialization roll live returns ENVM to hero 0. Native returns nothing. This is a legal self-target, and the packed initial board has no blindness or capacity warning.

**Cause:** `game/native/el_duel_brain.c:6534` guesses caster from effect kind and holder: hostile-family effects are always assumed to belong to the opposing hero, even when actually self-cast. `dispel:4682` uses this guess for both Sentinel and Eternal Enchantment. The count-only hero representation stores no actual caster. The same helper also filters Pale Mystic/Weave/Transpose choices at 6596, 6813, and 6866, so caster-sensitive operations need the original identity retained.

**Evidence:** `focused.json`, case `ETEN self-cast ENVM caster identity`; direct native replay reports no returned card while live hand is `["ENVM"]`. The focused original EL1 self-cast check independently returns `["ENVM"]` in `original-owner.json`, produced by `original_owner.py`.

## NM-012 — Unequal copies lose their stat values and selection identity (both models)

**Observed:** Cast Psychic Strength (`PSBR`) for X=1 and then X=5 on a 6/5 ogre, pack that position, and dispel both copies. Live returns to 6/5 with no enchantments. Native retains 10/5 with no enchantments. Shield of Fire (`SHFR`) produces the same defect in toughness: live 6/5, native 6/9. If only the later X=5 copy is selected, live retains the X=1 bonus (7/5 or 6/6), while native retains X=5 (11/5 or 6/10).

**Cause:** `game/src/duel/combat_brain.gd:1504` caches the first copy's measured contribution under `gave[card]`, then assigns it to every copy of that card even when their X values differ. Separately, `enchantment_name:1460` encodes only the card, and native `dispel:4709` finds the first matching code. The later copy cannot be identified by the command representation. Both per-instance values and per-instance target identity are necessary.

**Evidence:** `focused.json`, cases beginning `unequal PSBR` and `unequal SHFR`, in both editions. These are native/live state and action-identity discrepancies with no capacity or blindness warning; they do not depend on assuming that the inspection EL2 executable matches final 1.03.

## NM-013 — Discarding an uncharged card creates room in an exhausted book (EL2 model)

**Observed:** Both heroes have an exhausted ZAPP book (zero uses). Hero 1 holds two uncharged Gray Ogres. Hero 0 attacks with Giant Gibberling (`GBGN`), whose robber hit discards one Ogre; that Ogre enters play. At hero 1's next turn live correctly holds one Ogre and draws nothing. Native counts two cards, including a phantom unknown draw.

**Cause:** `game/src/duel/combat_brain.gd:440` packs the initial count of uncharged cards into `loose`. Native `book_room:1816` subtracts the current hand count from remaining book uses plus that unchanged initial count. Discarding an uncharged card therefore appears to free a book reservation even though it never reserved a use. The phantom card is added at `draw_cards:2792`.

**Evidence:** `focused.json`, case `discarded uncharged card creates phantom draw from exhausted book`: live hand `["GROG"]`, remaining uses `[0]`; native hand count 2, one Ogre summoned, health correctly 16. The model marks `blind=1` because of the random discard, so this is a wrong count in the AI continuation, not a claim that the exact proof path remains unmarked. Original forced-specialization cases UMTD/RORT independently show that an empty original book adds no card after the same kind of discard.

## NM-014 — An adventure hand's RDCL is silently omitted from the native action list (EL2 model)

**Observed:** Hero 0 holds `RDCL`, with enough ether; hero 1 has nine health. The live cast deals nine and wins. Native's complete action list contains only end phase, and direct playback refuses the cast with `played=0`, `limit=0`, `blind=0` and no crowding.

**Cause:** `game/src/duel/combat_brain.gd:1824` explicitly returns an empty model record for a hand card with splash damage, because the native splash field is reserved for carried artifacts. Packing silently skips that record at 575 and does not mark the missing action. This card is supported in adventure spellbooks and loot by the explicit contract at `game/src/duel/catalog.gd:595`; normal duel deck selection excludes it, so the affected scope is adventure/custom-map hands.

**Evidence:** `focused.json`, case `RDCL adventure hand card silently omitted`; the all-card baseline independently reports this exact unlisted legal cast. Carried RDCL uses a different packing path and is not the defect.

## Shared defects and version correction

- **DUEL-001:** Native also omits Quick Fix's return on unsummon: `left_play` at `game/native/el_duel_brain.c:2056` excludes `how == 2` for `comes_back == 2`.
- **DUEL-004:** Native also loses fatal-hero state. The original gas/web case leaves positive health but a finished duel; the current live game and native resume at health 1. The native `State` has no separate fatal-hero latch. The focused case uses the same three creatures as the original oracle.
- **DUEL-010:** Native also performs secondary strike effects after Lifeguard absorbed the hit: `hurt_unit:3011` consumes the guard, then sets `F_HIT`/`F_POISONED` and strips enchantments. The Black owner confirmed final 1.03 `0071d190` returns zero for the absorbed strike and `007224e0` dispatches `00727a10`/`00727d20` only for positive damage.
- **DUEL-012:** Native's `passed=2` raw-damage marker suppresses specializations but still permits Energy Barrier, Lifeguard and Redirection (`hurt_hero_by:1848` onward). Turn-start disturbance calls that path at 3761. Backlash also calls normal creature damage, so Pain Link propagates damage incorrectly. Parent's final sources distinguish raw kind 2, which bypasses those reactions/protections.
- **DUEL-013:** Native race-mastery healing adds uncapped `landed` at 1920, unlike its ordinary Lifetap clamp at 1916. Thus a five-power Bat with `RBTD` hitting a one-health hero heals five instead of one, matching the shared live defect. Original execution for both editions is recorded in `build/audit-full/red/rbtd-overkill-original.json`; final 1.03 hero damage 00751b00 caps its returned damage to pre-hit health.
- **DUEL-014 control:** Native marks the accepted card as played before payment (`cast_card:4939`–4951), so it does not share the live stale-hand-index defect after payment-triggered discards.
- **DUEL-015:** Native `cast_card:5687` rolls CEXC after every hand cast without the original attack-phase gate, sharing the live defense-cast extra-draw defect.
- **DUEL-017:** Native turn-start regeneration at 3766 precedes automatic non-Pale Plane exit at 3789, sharing the live order defect when the exit's PRWR payment hurts a hero that should regenerate afterward.
- **BLACK-BRRL-RMBD:** Native `EFF_BURN_MANA:5089` applies RMBD to Broken Reality (`BRRL`). Both original executable probes apply the full five damage without calling RMBD; final 1.03 `006b5a20` confirms no such specialization check. RMBD legitimately protects Mana Burn (`MNBN`) enchantment upkeep, which is a separate branch. The current live spell and native both incorrectly prevent the five damage.
- **BLACK-FATALISM-ENBR:** Native `end_turn:3517` applies a Velos's ordinary toughness as damage, allowing ENBR to prevent its end-turn death. Final 1.03 `00724700` uses the 1,000,000 destruction sentinel. The Black ledger owns this shared live/model defect.
- **BLUE-006:** Native Water Link mastery uses current power at 2079. The focused specialization case with a 2/1 Kobold Warrior (printed 1/1) heals 23 instead of final EL2's 22; final 1.03 `006d1900` reads printed power and toughness. Blue also documents EL1 detachment-order implications.
- **WHITE-CRUEL-ETHER:** The native full-choice generator correctly excludes Cruel Manifestation from a creature outside the Plane, but its direct resolver and the live resolver accept it. `focused.json` records OUS1/2/3: the live and direct native action kill the chosen rat while the complete native action list omits the action. White's final 1.03 source 006fe620 requires the actor's Plane flag.
- **WHITE-CUTTER-RETURN:** `combat_brain.gd:1820` grants the return-without-sickness bit to CTMN/SWMN/RZMN despite their missing NSS flag, sharing the live exception. Final 1.03 controller transfer 00755b20 checks only computed NSS.
- **WHITE-BEACON-CONTROL:** Native `manifest:2443` settles control before the Beacon army scan at 2448. Final 1.03 00750540 scans the pre-transfer controller's army, so native shares the live wrong-army manifestation defect.
- **WHITE-PALE-WARP-ORDER:** Native at 3818 selects by `toughness - damage`; final 1.03 selection 00721d88 uses full current toughness. The White evidence uses RIOT to retain the larger creature's damage across the turn boundary.
- **BLACK-FOREST-WITHDRAW:** Native `sync_attack:7886` withdraws an already-declared attacker after its power drops to the forest threshold, sharing the live defect. Original forest predicates govern initial declaration and the forest's own cast-time withdrawal scan.
- **BLACK-DOOM-ORDER:** Native `note_poisoned:3078` records hit order, and combat resolution at 3208 kills in that order. Final 1.03 007224e0 resolves the pending destroy flag in army order.
- **BLACK-PARASITE-ORDER:** Native at 3522 processes all Mechozaurus upkeep before enchantment events at 3625 onward, sharing the live creation-order defect. Original parasites register ordinary listeners in the same list as Envenom.
- **BLACK-GUARD-RETREAT-ORDER control:** Native at 7975 restores the attack bit on rejected recall without reranking it, so the live failed-recall attack-order mutation is not reproduced by this model branch.
- **BLACK-JRRG-GRAVE-ORDER:** Native `EFF_REVIVE:5579` always takes the last known buried card, sharing live's incorrect newest-card choice in EL1. Black owner confirmed the original EL1 chooses the oldest; EL2 deliberately chooses the newest.
- **DUEL-011:** Native `hurt_hero_by:1852` checks defensive specializations before Redirection, Feedback and Ether Chains, matching the shared live defect. Final 1.03 hero routine 00751b00 executes reactions before those specializations.
- **BLACK-TPLF-ENBR:** Native `EFF_DRAIN_LIFE:5099` heals the requested X when target health decreased, not the damage routine's reduced return. X=5 into one ENBR hurts by 2 but heals 5 in both live and model. Black owner confirmed final 1.03 006b5530 heals the damage return.
- **BLACK-MDWP-BMWM-ORDER:** The final-source-derived LCG trace and live reproduction are retained in `bmwm-retort-expected.json`: expected target14HP / caster hand `[STRG,PSBR]`, live17HP / `[STRG,MGHT]`, both RNG5837627. Native at 5204 also batches expected specialization trials after discards, but it intentionally abstracts random hand identities and seeded RNG, so this exact seeded defect is recorded with live scope. The two-discard Redirection control confirms that damage should remain one aggregate hit.
- **DUEL-008 must be reversed for final EL2 1.03:** The old inspection 1.01 Quick Fix removal 005cf4c4 used huge damage, allowing Lifeguard to save the creature. Final 1.03 removal **006b2a20** directly calls **007513e0** with death parameters (1,1). The latter checks only whether the creature is already dying, constructs removal/death operations at 007340d0 / 00734280, and does not consult Lifeguard or the damage-prevention path. Thus the current live `_destroy` path that still honors Lifeguard is the final-version defect; native clearing guards is consistent with final EL2. Do not retain the old EL2-native verdict solely from the 1.01 runtime oracle. Source: sibling `etherlords/local/patch103/ghidra/dec103/Etherlords2.exe/006b2a20.c` and `dec103b/Etherlords2.exe/007513e0.c`.

## Reproduction files

The [evidence README](evidence/native-model/README.md) gives commands and prerequisites. Preserved results include focused action/payment/stacking cases, every duplicate-matrix mismatch, independent original interaction results, all conditional specialization branches, Fatalism and repeat-use controls, exact-LCG Mindwipe evidence, and separate save/mode summaries. [run-summary.json](evidence/native-model/run-summary.json) records totals and hashes of the inspected implementation files.

Large raw corpora remain under `build/audit-full/native-model/`. The preserved scripts regenerate their workspace results there. No original executable, decompiled source, game asset or compiled binary is included in the evidence package.
