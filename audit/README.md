# Duel effects audit

Completed source audit against commit `a90d8d29d5f335fe6bb24d414e0ef6959689bf49`, started on 2026-12-02. All **684** spell registry records across both editions have completed source-review entries, including creature cards and abilities, artifacts, and internal/support rows. Six specialist agents reviewed the card families, shared duel systems and native simulation; the parent consolidated their findings and independently checked integration paths.

The subsequent implementation review and fixes are tracked in [the resolution index](resolution/SUMMARY.md). [Approved rule decisions](resolution/DECISIONS.md) distinguish clear remake defects from conflicts with original bugs or descriptions. Source-audit reports below retain their baseline behavior and evidence; their old line numbers and “current” results are historical, not the status of the fixes.

Start with [FINDINGS.md](FINDINGS.md) for the complete index of **78 baseline findings**, and [COVERAGE.md](COVERAGE.md) for card, shared-system and model review status. [inventory.json](inventory.json) records the reconciled scope. A passing baseline replay is not treated as a completed source review.

The baseline [completion check](coverage-validation.json) and [package validation](package-validation.json) passed with no errors. [Implementation fingerprints](implementation-manifest.json) identify the central source files originally reviewed; original executable fingerprints are in [reference-manifest.json](reference-manifest.json). Final checks and fingerprints for the corrected implementation are recorded separately in [resolution validation](resolution/validation.json).

Final validation preserves the original byte hashes from Windows and also records LF-normalized hashes for text sources, so Git line-ending conversion does not invalidate a Linux checkout. Binary hashes and captured evidence remain byte-exact. Run `python -B audit/check_resolutions.py --final --check-only` to verify the current disposition and implementation fingerprints.

| Report | Findings |
| --- | ---: |
| This file and [shared integration findings](shared-findings.md) | 19 |
| [Red](red-findings.md) and [shared lifecycle](red-lifecycle-notes.md) | 10 |
| [Blue](blue-findings.md) | 9 |
| [Green](green-findings.md) | 8 |
| [Black](black-findings.md) | 10 |
| [White, neutral and artifacts](white-artifacts-findings.md) | 8 |
| [Native model](native-model-findings.md) | 14 |

These are distinct finding records. Several affect many cards or both the live game and native model; cross-links and corroborations are counted once. Focused scripts and captured outcomes are preserved under [evidence](evidence/README.md).

The original EL2 inspection executable is **1.01**. The expanded pass also uses the unprotected final **1.03** executable and its research exports in the sibling `local/patch103` directory. This corrected the direction of DUEL-008: its live implementation is wrong; the native model follows 1.03.

The comparisons use the original decompilation, disassembly, and bounded executable probes in the supplied `inspection` directory, plus Godot 4.7.2 runs against installed game data. Original paths below are relative to that directory. English card names follow the repository's card catalog; four-letter codes identify the same effects across translations.

| ID | Priority | Scope | Incorrect behavior |
| --- | --- | --- | --- |
| DUEL-001 | P2 | Both editions | Unsummoning a Quick Fix creature loses the Quick Fix card |
| DUEL-002 | P1 | Both editions | A target killed during payment causes script errors and incomplete spells |
| DUEL-003 | P1 | Both editions | A dead hero still reflects later damage and turns a loss into a draw |
| DUEL-004 | P1 | Both editions | Later healing erases an already fatal hero hit |
| DUEL-005 | P2 | Both editions | Scroll of Blessing expiry ignores GBLP mastery |
| DUEL-006 | P2 | EL1 | Sacrificial Cleansing bypasses enchantment masteries |
| DUEL-007 | P2 | Both native models | Stacked Self Repair dispels corrupt regeneration |
| DUEL-008 | P2 | EL2 live duel | Lifeguard incorrectly saves a creature when Quick Fix is removed |
| DUEL-009 | P2 | EL1 with second-game balance | Martyrdom remains unavailable during defence |
| DUEL-010 | P2 | EL2 | Lifeguard fails to suppress secondary effects of an absorbed strike |
| [DUEL-011](shared-findings.md#duel-011-hero-protection-masteries-run-before-redirection-and-reflection) | P2 | Both editions | Protection masteries cancel reactions that should happen first |
| [DUEL-012](shared-findings.md#duel-012-backlash-and-ether-disturbance-use-the-wrong-damage-kind) | P2 | Both editions | Backlash and ether disturbance wrongly permit reactions and protection |
| [DUEL-013](shared-findings.md#duel-013-life-drain-specializations-heal-for-overkill) | P2 | Both editions | Life-drain specializations heal for damage beyond the victim's remaining health |
| [DUEL-014](shared-findings.md#duel-014-discards-during-payment-can-leave-the-cast-spell-in-hand) | P1 | EL2 live | Payment-triggered discard causes an invalid hand index and leaves the cast spell in hand |
| [DUEL-015](shared-findings.md#duel-015-elixir-specialization-draws-during-defence) | P2 | Both editions | CEXC incorrectly draws after a defence cast |
| [DUEL-016](shared-findings.md#duel-016-presented-script-casts-receive-the-wrong-ether-grant) | P2 | EL2 scripts | Presented casts receive modified ether and bypass Stasis |
| [DUEL-017](shared-findings.md#duel-017-regeneration-heals-before-automatic-plane-returns) | P2 | EL2 | Regeneration heals before automatic Plane-return costs |
| [DUEL-018](shared-findings.md#duel-018-plain-script-casts-skip-post-cast-specializations) | P2 | EL2 scripts | Plain casts skip their post-cast specializations |
| [DUEL-019](shared-findings.md#duel-019-plain-script-casts-incorrectly-reject-notarget-creatures) | P2 | EL2 scripts | Plain casts incorrectly use the hand-cast NoTarget restriction |

P1 denotes a script failure or an incorrect duel outcome in the demonstrated scenario. P2 denotes an incorrect effect or simulation outcome. These priorities describe the baseline reports; use the [resolution index](resolution/SUMMARY.md) for current dispositions.

## DUEL 001 Quick Fix disappears on unsummon

**Reproduce:** Put Giant Bat (`GBAT`) in your graveyard, revive it with Quick Fix (`QKFX`), then cast Unsummon (`UNSM`) on it.

**Original:** Both `GBAT` and `QKFX` return to hand. **Current:** Only `GBAT` returns. Both casts succeed. Other paths using the same unsummon removal also reach the restrictive branch.

**Implementation:** [state.gd](../game/src/duel/state.gd), lines 1659 and 4496. `_remove_creature()` returns Quick Fix only for `death` or `exile`, excluding `unsummon`.

**Original evidence:** `results/spell-batch-c2/f_qkfx.txt:464`, EL1 callback `0x005ef250`, returns the card at `0x005ef2a6`; `results/el2-spells/g5/f_el2_QKFX.txt:152`, EL2 callback `0x005cf580`, returns it at `0x005cf5b6`. These leave-play callbacks suppress the return during Quick Fix's own destructive removal, not during ordinary unsummoning. Executable probes confirm both editions.

Final EL2 1.03 leave callback `0x006b2a80` retains that return behavior; it is separately distinguished from destructive detach `0x006b2a20` in DUEL-008.

**Correction target:** Preserve the original leave-play return while retaining the separate suppression for removing Quick Fix itself.

## DUEL 002 Payment removes a spell target before its effect reads it

**Reproduce:** Control a 2/2 Tick (`TIWR`) carrying Redirect (`REDR`), with Ether Thorns (`MNTH`) active. Both heroes have 20 health and the caster has enough ether. Cast one of the following on the Tick:

| Spell | Original result after payment kills the Tick | Current result |
| --- | --- | --- |
| Force of Sacrifice (`CANV`) | Caster heals to 22; opponent falls to 18 | Health stays 20/20 |
| Cannibalism (`CNBL`) | Caster heals to 22 | Health stays 20/20 |
| Clone (`CLON`) | A fresh Tick is summoned | No replacement creature |

All three current casts consume their card and return success, but emit an out-of-bounds dictionary access and abort effect resolution. This was reproduced in **both** editions.

**Implementation:** [state.gd](../game/src/duel/state.gd), line 1228 pays ether, invoking Ether Thorns and Redirect before resolution. Lines 1495, 1669, and 1716 then read `creatures[target]` after the Tick has been removed. The public `cast()` still returns `true`.

**Original evidence:** `results/spell-batch-d/CANV.txt:3` / `:321`, EL1 `0x0061e990` and EL2 `0x005ec41a`; EL1 reads target stats at lines 41-45 and continues healing/damage after removal. `results/spell-batch-d/CNBL.txt:3`, EL1 `0x00638d00`; `results/spell-batch-d/CLON.txt:3`, EL1 `0x005f1800`. Full original cast execution produces the results above in both editions.

**Correction target:** Retain the target data needed by the accepted spell through payment and resolution. A missing-target early return alone would prevent the error but still lose the original effect.

## DUEL 003 A dead hero still reflects damage

**Reproduce in EL1:** Hero 0 has 3 health, 5 ether, two Ether Burns (`MNBN`) followed by Ethereal Resonance (`ETCH`). Hero 1 has 7 health. End hero 0's turn without attacks.

**Original:** The first burn kills hero 0 and reflects 5 damage. The second burn cannot trigger reactions on the dead hero. Hero 1 wins with **2 health**. **Current:** Both burns reflect damage, producing a **draw**, with health `[0, 0]`. A one-burn control gives the correct winner in both engines.

**Implementation:** [state.gd](../game/src/duel/state.gd), lines 4254-4261 and 4301-4311. `_hurt_hero()` lacks the original dead-target reaction guard before processing resonance, redirection, and other protection/reaction effects.

**Original evidence:** `ghidra/duel/Etherlords.exe/00667880.c:65` permits reactions only when health is positive and hero variable 8 is clear; the dead-target path at line 626 bypasses them. Native execution confirms the winner-changing example.

**Correction target:** Suppress damage reactions after hero death, including after fatal damage that later healing has obscured. This is related to DUEL-004 but also requires a guard before reaction processing.

Final EL2 1.03 has now been checked too: start the opposing hero at 11 health to account for its doubled resonance multiplier. It should win at 1 health, but the remake declares a draw. See [the final-version verification](shared-findings.md#additional-final-version-verification) and [shared-results.json](shared-results.json). The original 1.01 executable's smaller multiplier remains historical evidence only.

## DUEL 004 Healing erases a fatal hero hit

**Reproduce in either edition:** Hero 0 has 1 health, Spiritual Web (`SPWB`), Suffocating Gas (`SFGS`), and a Tick. Hero 1 has 20 health, a Tick, and a Giant Bat. End hero 0's turn without attacks.

The gas kills the friendly Tick, whose death heals hero 0 to 2; gas then kills hero 0; the enemy Tick's subsequent death heals hero 0 back to 1.

**Original:** Final health is `[1, 18]`, but the duel is finished and hero 1 wins. **Current:** The same final health leaves the duel running in hero 1's attack phase. Controls starting hero 0 at 2 or 3 health correctly continue in both engines.

**Implementation:** [state.gd](../game/src/duel/state.gd), lines 4314-4324 and 4528-4539. Hero damage only changes current health, and `_check_winner()` only checks that current value.

**Original evidence:** EL1 `ghidra/duel/Etherlords.exe/00667880.c:294-314` marks hero variable 8 after lethal damage, and `00669bc0.c:15-26` checks health **or** that marker. EL2 `ghidra/duel/Etherlords2.exe/00632175.c:493-503` and `006338bb.c:17-28` do the same. Both original probes reach native finished phase 4 even with final health 1.

**Correction target:** Preserve fatal-damage state across the remaining callbacks, while keeping legitimate revival mechanics distinct from ordinary healing.

## DUEL 005 Scroll of Blessing ignores preservation mastery

**Reproduce:** Hero 0 has level-20 GBLP mastery, RNG seed 212, and a usable `ScrollOfBless` artifact. Bless hero 1's 2/2 Tick, then end hero 0's turn.

**Original in both editions:** The successful GBLP roll preserves the +4/+4 bonus, leaving a **6/6** Tick. **Current in both editions:** The bonus always expires, leaving **2/2**. The current expiry branch contains no preservation roll.

**Implementation:** [state.gd](../game/src/duel/state.gd), lines 568-575 creates a temporary blessing; lines 3321-3335 remove it unconditionally at expiry.

**Original evidence:** `ghidra/artifacts/Etherlords.exe/005e8400.c:20-29` and `ghidra/campaign/Etherlords2.exe/005caca8.c:14-22`. Both check the **hero whose turn is ending**, unlike ordinary `BLSS`, which checks the creature's original owner. Actual original artifact-use and turn-ending commands confirm the retained bonus.

Final EL2 1.03 expiry callback `0x006ab5b0` preserves this mastery check.

**Correction target:** Add the artifact's specific preservation roll, with the original hero selection; reusing the ordinary Blessing owner check would still differ.

## DUEL 006 Sacrificial Cleansing bypasses enchantment masteries

**Reproduce in EL1:** Hero 0 sacrifices a creature with Sacrificial Cleansing (`ETTD`, called Ether Trade in the native class) to remove Strength (`STRG`) from hero 1's creature. Hero 1 has level-20 MSEN or ETEN, luck 3, with a successful deterministic roll.

**Original:** MSEN preserves Strength; ETEN returns Strength to the hero's hand after removal. **Current live duel:** Strength is removed and neither mastery runs. The native AI model currently agrees with the original, so the live/model disagreement must be fixed on the live side.

**Implementation:** [state.gd](../game/src/duel/state.gd), lines 1617-1623 sends ETTD to `_remove_enchantment()` instead of the mastery-aware `_dispel()` at lines 3166-3177.

**Original evidence:** `results/spell-batch-b/f_sorc.txt:586`, Ether Trade `0x00624c30`; call `0x00624cb6` enters removal routine `0x00666480`. Original executions with MSEN and ETEN confirm both outcomes. `WHAS` and `PRFY` were checked as controls and honor the same masteries.

**Correction target:** Apply the original dispel/mastery semantics after the sacrifice instead of unconditional removal.

## DUEL 007 Stacked Self Repair corrupts modeled regeneration

**Scope:** Native AI simulation in both editions. The live duel matches the original in these cases.

| Sequence on an initially unenchanted Tick Warrior, with no other regeneration | Original and live duel | Native model |
| --- | --- | --- |
| Cast Self Repair (`SLRP`) twice, Purify one copy, then Lightning (`CLIG`) | Remaining copy regenerates for 1 ether | Creature dies |
| Start the model with two Self Repairs, Purify both, then Lightning | Creature dies | Phantom regeneration saves it and spends 1 ether |

**Implementation:** [el_duel_brain.c](../game/native/el_duel_brain.c), lines 4501-4505 and 4559 records regeneration as an overwritten value; line 2573 restores a saved value on removal. [combat_brain.gd](../game/src/duel/combat_brain.gd), lines 1504-1521 packs existing copies with similarly incorrect saved values. Regeneration is not recomputed from all remaining sources.

**Original evidence:** `results/spell-batch-d/SLRP.txt`, EL1 attach/remove `0x005f3530` / `0x005f37e0`, EL2 `0x005d1e68` / `0x005d2005`. Each enchantment owns an independently removable modifier. Executed original probes confirm survival with one remaining copy and death with none.

**Impact:** AI choices and proofs can rely on incorrect deaths or survivals. The reproduced model calls report `blind=0`, `limit=0`, and no crowding, so this is not a declared approximation.

## DUEL 008 Lifeguard incorrectly saves a creature when Quick Fix is removed

**Scope:** EL2 live duel under the final 1.03 rules. **Corrected after checking the final executable.**

**Reproduce:** Revive Giant Bat with Quick Fix, give it Lifeguard (`LFGR`), then Purify Quick Fix.

**Original 1.03 and native model:** The Bat dies outright. **Current live duel:** Lifeguard is consumed and the Bat survives. The older original 1.01 executable also preserves the Bat; that historical behavior was mistakenly used as the expected result in the initial audit.

**Implementation:** [state.gd](../game/src/duel/state.gd), lines 3206-3213. Only a `NoAffect` creature takes the direct `_kill()` path; ordinary creatures go through `_destroy()`, which lets Lifeguard absorb the destruction. The native model's bypass at [el_duel_brain.c](../game/native/el_duel_brain.c), lines 2658-2667, agrees with 1.03.

**Original evidence:** Final 1.03 `local/patch103/ghidra/dec103/Etherlords2.exe/006b2a20.c` directly calls `0x007513e0`, the death routine, without a damage/prevention check. The latter is exported in `local/patch103/ghidra/dec103b/Etherlords2.exe/007513e0.c`. The older `results/el2-spells/g5/f_el2_QKFX.txt:423` instead calls damage `0x00632a7b`; it is historical evidence, not the current expected result. The retained live/model reproduction uses actual `QKFX`, `LFGR`, and `PRFY` casts and reports no model limitation.

**Correction target:** Apply the final edition's direct death semantics to every Quick Fix bearer when its enchantment is removed.

## DUEL 009 Second game balance still rejects Martyrdom in defence

**Scope:** The optional Etherlords II card balance applied to an EL1 profile.

**Reproduce:** Enable the option, enter a defence phase, and hold Martyrdom (`CMBN`, also called Self-Sacrifice) with sufficient ether. Cast it.

**Expected:** The imported second-game description explicitly permits defence casting, and the option promises the second game's card rules. A normal EL2 duel accepts the same cast. **Current:** EL1 with the option refuses it with `This spell cannot be cast in the current phase.`, even though `second_rules("CMBN")` is true.

**Implementation:** [state.gd](../game/src/duel/state.gd), lines 1126-1134 selects `DEFENCE_SPELLS` by `profile.id`, ignoring the selected card balance. The option's contract is in [second_balance.gd](../game/src/content/second_balance.gd), lines 3-24.

**Evidence:** Executed all three controls: ordinary EL1 rejects; ordinary EL2 accepts; EL1 with second-game balance imports the defence-capable description but rejects. The older EL2 inspection constructor predates this 1.03 change, so this finding relies on the installed card description, the explicit mode contract, and the edition comparison, rather than claiming the older executable proves the new flag.

**Correction target:** Use the effective card rules when selecting defence permissions.

## DUEL 010 Lifeguard does not suppress secondary strike effects

**Scope:** EL2 live combat and native simulation.

**Reproduce:** A Bronze Mechos (`BRMC`) attacks a Giant Bat carrying Lifeguard. Have the Bat block it.

**Original:** Lifeguard absorbs the strike and is consumed. The Bat survives without the Mechos' delayed-kill effect; the Mechos dies to the return strike. **Current:** Both creatures die, because the delayed-kill mark is still queued after Lifeguard absorbs the damage.

Additional native/live comparisons confirmed the same failure for Magic Hornet (`MAHO`) and Mystic Hornet (`MYHO`) destruction, and for Spell Breaker (`SGHT`): a guarded Bat with Lesser Strength (`LSST`) keeps that enchantment in the original but loses it in the remake after the absorbed strike.

**Implementation:** [state.gd](../game/src/duel/state.gd), `_resolve_strike()` at lines 4072-4077 and 4132, especially the creature-target `landed` calculation and unconditional Mechos/Destroy follow-up marks. `_damage()` reports no dealt damage after Lifeguard, but these paths still treat the creature as struck.

**Original evidence:** EL2 `0x006111f3` consumes Lifeguard at `0x00611356` and returns zero at `0x00611367`. `0x0061855f` stores reduced hit damage at `0x00618648`; combat gates at `0x006154cb`, `0x00615562`, and `0x00615642` skip the hit callbacks for zero damage. `ghidra/duel/Etherlords2.exe/006188b8.c` contains the skipped Mechos/Destroy handling; `0x00618695` handles disenchantment. Full native `Attack` / `NextPhase` / `Block` execution confirms all four scenarios.

Final 1.03 independently retains this behavior: `0x0071d190` consumes Lifeguard and returns zero; `0x007278a0` stores the reduced strike amount; `0x007224e0:748`–759 dispatches the `0x00727a10`/`0x00727d20` hit callbacks only for positive damage. Native `hurt_unit()` at `game/native/el_duel_brain.c:3011` also incorrectly continues to hit/poison markers and enchantment stripping after absorption. This includes the hit marker used by Velos Fatalism. See [Black's shared combat closure](evidence/black/shared-closure.json).

**Correction target:** Carry an explicit absorbed-strike result through secondary-effect handling. Do not blanket-disable effects for every zero-damage hit: unrelated zero-damage and edition-specific behavior need their own rules.

## Reproducing the findings

Run from the repository root with Godot and the original games installed. The GDScript diagnostics read registered `user://profiles.json` paths, or accept `--el1=<folder>` and `--el2=<folder>`. They do not write game settings or saves.

```text
godot --headless --path game --script ../audit/reproduce_live.gd
godot --headless --path game --script ../audit/reproduce_model.gd
godot --headless --path game --script ../audit/reproduce_shared.gd
python -B audit/reproduce_original.py --inspection <inspection path>
python -B audit/reproduce_integration_original.py --inspection <inspection path>
python -B audit/check_coverage.py --require-complete
```

The Python diagnostic requires `pefile` and `unicorn`; `--dependencies=<existing site-packages>` can select an existing environment. It imports the supplied bounded oracle harnesses, executes the original instructions, and records the executable SHA-256 hashes. Original executables, extracted assets, and decompiled code are not copied into this repository.

The root reproduction scripts accept `--output=<JSON path>`. The live/shared diagnostics also accept `--only=DUEL-001` through the relevant live finding IDs. Current live/model/shared diagnostics intentionally exit **1** when a mismatch remains, **2** on setup failure, and **0** when expectations match. DUEL-002 and DUEL-014 additionally produce the actual GDScript errors described above. The coverage checker instead exits **1** for invalid records and **2** for unfinished review work with `--require-complete`.

Recorded results are in [live-results.json](live-results.json), [model-results.json](model-results.json), [shared-results.json](shared-results.json), [original-results.json](original-results.json), and [integration-original-results.json](integration-original-results.json). The first live run contains 26 cases with 20 mismatches and six passing controls. The model run contains five mismatches with no capacity/incompleteness flags. The shared run contains 38 cases with 28 mismatches and ten passing controls, with no setup failures. The 29 initial original-engine cases match their historical reference expectations; the old EL2 DUEL-008 result is explicitly labeled historical and superseded by final 1.03 source.

The expanded native baseline completed 1,144 item cases and 14,569 comparisons with zero differences. Additional runs covered 4,034 duplicate/removal sequences and 16,246 interaction comparisons; their mismatches are attributed to the findings rather than counted as separate bugs. Copy/JSON restore and continuation checks cover 14,569 valid states, and the optional second-balance baseline covers 511 items and 6,429 comparisons. Source review and forced specialization cases supplement these bounded runs; see the [native ledger](coverage/native-model.json).

## Review coverage and exclusions

The review covers all 684 reconciled registry records, their cast/target/attach/detach/ability/trigger callbacks, 18 shared function groups, and 285 native effect/specialization/ability families. It includes damage and redirection, attack/block/melee, death/graveyard transitions, turn callbacks, hero skills, artifact use/expiry, spell charges/draw handling, optional balance rules, copying/saving and native packing/removal. All card, shared-system and model ledgers pass `check_coverage.py --require-complete`, with no unresolved or pending review entries. This is a full source pass with bounded interaction evidence; it cannot establish that no undiscovered bug exists in every possible state or campaign sequence.

The older EL2 reference executable predates some update 1.03 changes. Documented patch changes, including Outer Blast selection and changed card values, were not reported as regressions. The following candidates were also excluded:

- **Water Link holder:** current code explicitly implements a different, description-aligned holder location. Kept separate from accidental bugs.
- **ARTF charge conservation:** the implementation follows the description despite the older native command's unconditional charge consumption; classified as an intentional parity difference.
- **NoAffect targeted stat changes:** ordinary player casts cannot reach the real mechozauruses because they also have NoTarget. Direct-executor acceptance alone does not establish a player-visible bug. The separately confirmed plain script command restriction is recorded under DUEL-019.
- **STHN retention:** the native code also uses the strict `held copies < remaining charges` comparison after spending a charge.
- **Outer Ripple in the Colourless Plane:** the checked aura behavior matched native execution.
