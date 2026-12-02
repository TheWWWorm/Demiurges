# Shared spell-system findings

These findings extend the completed source audit in [README.md](README.md). Original EL2 runtime probes below execute the inspection executable, version 1.01; final 1.03 behavior is separately checked in the final executable's decompilation. The two versions are not interchangeable.

## DUEL-011 Hero protection masteries run before redirection and reflection

**Priority:** P2. **Scope:** both editions' live duel; the native model contains the same ordering.

Give hero 0 level-20 Ancient Magic (`ATMF`), luck 3, seed 212, and one of the following effects. Both heroes start at 20 health. Deal 1 spell damage to hero 0 with Zap (`ZAPP`).

| Effect | Original result | Current result |
| --- | --- | --- |
| Redirect (`REDR`) on hero 0's 2/2 Tick | Tick takes 1; neither hero loses health | Tick takes nothing |
| Ethereal Resonance (`ETCH`) | Opponent loses 1 in EL1 or 2 in final EL2 1.03; Ancient Magic prevents the original hero's damage | Neither hero loses health |
| Feedback (`FDBK`), EL1 | Opponent loses 1 | Neither hero loses health |

The original processes redirection, feedback and resonance before the protection/backlash specialization block. The current `_hurt_hero()` rolls protective specializations first and returns on success, cancelling reactions which should already have occurred. For Redirect and Feedback the original does not consume an Ancient Magic roll at all; the remake also advances the random sequence incorrectly.

**Implementation:** `game/src/duel/state.gd:4274` through the reaction code at 4312. The same premature specialization block is in `game/native/el_duel_brain.c:1852`, ahead of Redirect at 1870 and Feedback/Resonance at 1895.

**Original evidence:** EL1 `inspection/ghidra/duel/Etherlords.exe/00667880.c`: the normal hit handles its reactions, then sets `param_4 = 1` at line 624 and enters the specialization block on the next iteration. Final EL2 `local/patch103/ghidra/dec103/Etherlords2.exe/00751b00.c`: Redirect begins at `0x00751d7c`, Feedback at `0x007521a5`, Resonance at `0x00752374`; protection rolls begin at `0x0075252a`. The final resonance call multiplies by two. Fresh bounded EL1/EL2 1.01 commands confirm the ordering, with the old EL2 multiplier recorded separately.

**Reproduction:** `audit/reproduce_shared.gd -- --only=DUEL-011`. All five final-rule live cases fail with no setup errors; see [shared-results.json](shared-results.json).

## DUEL-012 Backlash and ether disturbance use the wrong damage kind

**Priority:** P2. **Scope:** both editions' live duel. Warlock's and Fighter's backlash (`WRBD`/`FRBD`) and turn-start ether disturbance share this incomplete bypass flag.

Give hero 0 level-20 `WRBD`, luck 3 and seed 212. Both heroes start at 20 health; hero 1 has a 2/2 Tick. Cast Zap on hero 0 so the successful mastery responds with 1 damage to hero 1 and its Tick.

| Additional effect | Original result | Current result |
| --- | --- | --- |
| Pain Link (`PALN`) on hero 1's Tick, either edition | Hero health 19/19; Tick takes 1 | Hero health 19/18; Pain Link wrongly adds another hit |
| Energy Barrier (`ENBR`) on hero 1, EL2 | Hero health 19/19; Tick takes 1 | Hero health 19/20 |
| Lifeguard (`LFGR`) on hero 1, EL2 | Hero health 19/19; Lifeguard remains | Hero health 19/20; Lifeguard is consumed |

The original backlash hits the hero with damage kind 2, bypassing protection and reflection, and hits creatures without their Pain Link callback. `_backlash()` instead sets a flag that skips hero specialization rolls but still permits Energy Barrier/Lifeguard, then calls ordinary linked creature damage.

**Implementation:** `game/src/duel/state.gd:4340`–4348; `_hurt_hero()` protection at 4265–4271 and `_damage()` Pain Link at 4176–4185.

**Original evidence:** EL1 `inspection/ghidra/duel/Etherlords.exe/00667880.c:120` passes hero kind 2; its creature call at line 165 also passes 2. Final EL2 `local/patch103/ghidra/dec103/Etherlords2.exe/00751b00.c`, backlash at `0x00752658` through `0x007527c6`, uses the same arguments. Final creature damage `local/patch103/ghidra/dec103b/Etherlords2.exe/00752b30.c:166` invokes the linked-damage callback only for `param_4 == 0`. Fresh bounded commands confirm all six original scenarios, including two plain controls.

**Reproduction:** `audit/reproduce_shared.gd -- --only=DUEL-012`. Four mismatches and two passing controls; see [shared-results.json](shared-results.json).

The same flag is used by ether disturbance at `state.gd:3541`. A level-1 hero about to begin its thirteenth own turn should take 1 direct damage. With Redirect on its Tick, the current game damages the Tick instead in both editions. In EL2, Energy Barrier prevents the disturbance and Lifeguard prevents it while consuming the enchantment. EL1 `0x00645be0`, call at `0x00645cdd`, and final EL2 `0x00721380`, call at `0x007214bb`, explicitly send damage kind 2, which bypasses those effects. The diagnostic includes these four additional failures and two plain controls. The native model shares the disturbance defect: `game/native/el_duel_brain.c:3761` passes kind 2, but `hurt_hero_by()` at 1848–1883 suppresses only specialization rolls and still permits those protections/reactions.

## DUEL-013 Life-drain specializations heal for overkill

**Priority:** P2. **Scope:** both editions. The shared healing branch serves Bat (`RBTD`), Fighter (`BFGL`) and Treant (`GTRL`) masteries.

A hero at 20 health with level-20 `RBTD` and a successful mastery roll attacks a 1-health enemy hero with a 5-power Giant Bat. The originals heal the attacker to **21**; the live implementation heals it to **25**. The same original result was independently checked with `BFGL` on 6-power Firearm Fighter (`FMFI`) and 8-power Missile Fighter (`MLFI`) in both editions.

`_resolve_strike()` heals by `_damage()`'s return value in the specialization branch. `_hurt_hero()` returns the full incoming amount even when the victim had less health. The separate printed Lifetap branch correctly clamps its healing to the victim's pre-hit health; the mastery branch does not.

**Implementation:** `game/src/duel/state.gd:4116`–4120, with the amount returned at line 4324. **Original evidence:** final EL2 `local/patch103/ghidra/dec103/Etherlords2.exe/00751b00.c`, `0x0075281d`–`0x0075284a`, caps the applied/returned amount to the hero's remaining health. Fresh original combat commands confirm the 1-health ceiling in both editions. Red's focused results are `build/audit-full/red/rbtd-overkill-original.json` and `rbtd-batt-live.json`; Black's independent source execution is in `build/audit-full/black/focused-native.json`.

Treant mastery is independently reproduced too: a 3-power Gnarled Treant (`GRTN`) hitting a 1-health hero heals 20 to 21 in both originals and 20 to 23 in the live implementation. Green's original probe is `build/audit-full/green/gtrl_native.py`; the public-command reproduction is included with all three mastery families in `audit/reproduce_shared.gd -- --only=DUEL-013`.

The native model shares the specialization overkill at `game/native/el_duel_brain.c:1920`; its ordinary Lifetap branch at 1916 has the health clamp. The consolidated live diagnostic reproduces all six edition/mastery combinations.

## DUEL-014 Discards during payment can leave the cast spell in hand

**Priority:** P1. **Scope:** EL2 live casting; the original generic card-removal order is reversed.

Hero 0 holds `[STRT, ZAPP]`, controls a War Khor (`WKHR`) with 8 damage and Redirect, and is affected by Ether Thorns (`MNTH`). Hero 1 controls a Banshee (`BATT`). Use seed 212 and cast the second card, Zap, on hero 1. Paying its 1 ether kills the War Khor through Redirect. Its death damage kills the Banshee, whose final-1.03 death effect discards the first card from hero 0's hand.

The current cast then tries to remove the now-invalid hand index 1. Godot reports `Invalid access of index '1'` at `_take_card()`, but the cast continues and succeeds: the opponent takes Zap's damage while **Zap remains in hand**. The reversed initial hand order is a passing control. This is separate from DUEL-002: the spell target is a surviving hero, and the broken lifetime concerns the hand entry rather than a killed creature target.

**Implementation:** `game/src/duel/state.gd:1228` pays before removing the accepted hand index at 1229; `_take_card()` dereferences it at 3759. **Original evidence:** final EL2 `0x0071dbe0` removes the accepted spell with `0x0074f270` at `0x0071dd41`, before base payment at `0x0071dfd7`. Removal helper `0x007334d0` finds and unlinks the spell's actual list entry. Spell execution follows at `0x0071e170`.

**Reproduction:** `audit/reproduce_shared.gd -- --only=DUEL-014`; one failure, one passing control, no fixture rejection. The expected Godot script error is evidence of this finding.

The native model removes the played card before payment (`el_duel_brain.c:4939`–4951), so this stale live-hand index defect does not apply to that implementation.

## DUEL-015 Elixir specialization draws during defence

**Priority:** P2. **Scope:** both editions, live duel and native model.

Give a defender level-20 `CEXC`, luck 3, seed 212, Fog (`FOGG`) in hand and an available Stink Rat (`STRT`) book slot. Cast Fog during defence. Both original executables leave the hand empty and the random state unchanged at 212. The current game draws Stink Rat. The attack-phase control draws correctly in both engines.

**Original evidence:** final EL2 `0x0071e170` checks phase 2 (attack) before the CEXC roll at `0x0071eb9f` and draw at `0x0071ebc2`. The fresh full original command probes in both editions confirm the gate. **Implementation:** `game/src/duel/state.gd:1915` rolls after every successful hand cast without checking phase; `game/native/el_duel_brain.c:5687` shares that omission. The extra roll also shifts later random outcomes.

**Reproduction:** `audit/reproduce_shared.gd -- --only=DUEL-015`, two failures and two attack controls. Original observations are retained in `integration-original-results.json`.

## DUEL-016 Presented script casts receive the wrong ether grant

**Priority:** P2. **Scope:** EL2 live script integration, `ExCastSpellWithEffects`.

The original grants the spell's **printed** base cost through the ordinary ether setter, then executes its normal cast and pays the effective cost. Current `cast_free()` instead adds the modified cost directly to the hero, bypassing Stasis. This makes ward surcharges free and lets the script evade Stasis's refusal of ether gains.

Start at 5 ether and script-cast Zap with effects. With Lesser Sorcery Ward (`LSWR`), original ether ends at **3**, current ether at **5**. With Stasis (`STSI`), original ether ends at **4**, current ether at **5**. Without either effect both end at 5. All three original commands execute Zap successfully.

**Original evidence:** binding `0x007f92f0` → `0x007dc5c0` queues `CommandCheatCastSpellWithEffects`; its executor `0x0072e450` calls `0x00720d60`. That routine reads printed cost from `0x0073b7a0`, applies `0x0074f540`, then calls the normal cast `0x0071dbe0`. **Implementation:** `game/src/duel/state.gd:1302` directly adds `cost(card)` before paying it. Fresh original 1.01 execution agrees with this final-1.03 source path.

**Reproduction:** `audit/reproduce_shared.gd -- --only=DUEL-016`, two failures and a plain control; original observations are in `integration-original-results.json`.

## DUEL-017 Regeneration heals before automatic Plane returns

**Priority:** P2. **Scope:** EL2 live duel and native model.

At a turn's start, non-Pale creatures return from the Colourless Plane before the original applies the Regeneration hero skill. The current game heals first. With Aspect Ward (`PRWR`), the return costs health, so healing can occur on the wrong side of the maximum-health check.

Prepare hero 1 at its maximum 20 health with rank-III Regeneration, Aspect Ward, and a Tick in the Plane. On hero 1's turn the original return costs 1 health and Regeneration heals it back to **20**. The remake leaves hero 1 at **19**. The diagnostic reaches this position with Transfer Aspects, followed by killing a Stink Rat while hero 1 has Spirit Web, restoring the ward's entry damage before ending hero 0's turn; all setup actions succeed.

**Original evidence:** final controller `0x0071d840` calls turn transition `0x00721380`, including automatic return at `0x0072182a`, before hero regeneration `0x00722080`. A full original 1.01 command sequence independently produces 20 health. **Implementation:** `game/src/duel/state.gd:3549` heals before the return loop at 3617. The native model has the same order at `game/native/el_duel_brain.c:3766` and 3789.

**Reproduction:** `audit/reproduce_shared.gd -- --only=DUEL-017`; original observations are in `integration-original-results.json`.

## DUEL-018 Plain script casts skip post-cast specializations

**Priority:** P2. **Scope:** EL2 live script integration.

Plain `ExCastSpell` is free but still runs the original post-cast specialization callbacks. With level-20 CEXC, luck 3, seed 212, and one available Stink Rat book slot, script-cast Zap without effects during the attack phase. The original draws Stink Rat; the current hand stays empty.

**Original evidence:** `0x007f91d0` → `0x007dc4b0` queues the plain command; `0x0072e030` invokes `0x0071e0a0`, which enters the shared dispatcher `0x0071e170`. The dispatcher performs its normal BVLD/GHLD creature-duplication checks and attack-phase CEXC check. Full original 1.01 command execution confirms the CEXC draw both with the script's command flag set and with the ordinary command flag. **Implementation:** `game/src/duel/state.gd:1320` passes `presented` as `specs`; the early return at 1908 consequently skips these callbacks for plain casts.

**Reproduction:** `audit/reproduce_shared.gd -- --only=DUEL-018`; the CEXC discrepancy is reproduced, while the two creature-duplication branches share the same source-proven suppression.

## DUEL-019 Plain script casts incorrectly reject NoTarget creatures

**Priority:** P2. **Scope:** EL2 live script integration, plain `ExCastSpell`.

Script-cast Pain Link (`PALN`) on a Bronze Mechozaurus (`BRMZ`). The original script command succeeds and attaches the enchantment despite the creature's NoTarget flag. Current `cast_free()` rejects it as protected. A Bronze Mechos (`BRMC`), which lacks NoTarget, is a passing control. This concerns the script API's target rules; ordinary hand casts must still reject NoTarget creatures.

**Original evidence:** the complete plain command path `0x0072e030` → `0x0071e0a0` uses script validator `0x00720e00`, which checks argument types, bounds, and whether the creature is alive, then dispatches the effect. It does not apply the hand validator's NoTarget gate. Final Pain Link executor `0x006bb430` attaches the effect directly and `0x006bb5b0` has no such target gate. Full original 1.01 script-command execution, including the script flag, confirms the two cases. This is not a direct call to an otherwise unreachable spell executor.

**Implementation:** `game/src/duel/state.gd:1290` calls the common `_cast_error()`; `_target_error()` at 1049 rejects NoTarget even when `_plain_script_cast` is set. That flag currently bypasses only the separate Plane restriction. Effect-specific restrictions still need to be respected; for example, the original plain command rejects sacrificing an opponent's creature with `CANV`.

**Reproduction:** `audit/reproduce_shared.gd -- --only=DUEL-019`; one failure and one passing control. The original cases are retained in `integration-original-results.json`.

## Additional final-version verification

DUEL-003 also affects final EL2 1.03. Start hero 0 at 3 health and 5 ether with two Ether Burns (`MNBN`) followed by `ETCH`; start hero 1 at 11 health. End the turn. The first burn kills hero 0 and mirrors 10 damage. Final `0x00751b00` rejects later reactions on the dead hero, so hero 1 should win at 1 health. The remake mirrors the second burn as well and declares a draw. The one-burn control passes. This is included in `audit/reproduce_shared.gd -- --only=DUEL-003`.

Run the diagnostic from the repository root with `godot --headless --path game --script ../audit/reproduce_shared.gd -- --output=../audit/shared-results.json`. It reads registered game folders or accepts `--el1=<folder>` and `--el2=<folder>`. Exit 1 denotes expected audit mismatches; exit 2 denotes setup failure.
