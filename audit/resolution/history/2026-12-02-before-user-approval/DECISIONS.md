# Duel rules awaiting a decision

**Accepted fixes are installed and verified in the main workspace.** The [semantic review](semantics.json) covers all 78 findings: 63 are fixed, 12 are deferred, and 3 have fixed components plus the disputed components below. [Final validation](validation.json) records the integrated checks; the worker ledgers retain their isolated implementation evidence.

The decisions below preserve the existing behavior while source behavior conflicts with a description or with a consistent rule elsewhere. “Original” refers to the source-backed behavior in the linked finding, including final EL2 1.03 checks where applicable. Independent descriptions came from the raw EL1 Russian and EL2 English 1.01 text, with final-version evidence checked for changed effects. Our own text corrections were not treated as independent proof.

## Twelve fully deferred findings

1. **DUEL-001 — Quick Fix (`QKFX`), both editions.** The originals return Quick Fix to hand when its creature is unsummoned. Both descriptions make the enchantment's return conditional on the creature being destroyed; unsummoning does not destroy it. **Preserved:** Unsummon returns only the creature card. **Choice:** retain that restriction, or also return Quick Fix on unsummon. [Source and reproduction](../README.md#duel-001-quick-fix-disappears-on-unsummon), [lifecycle decision](lifecycle.json).

2. **DUEL-005 — Scroll of Blessing (`WNBL`) and Prolonged Blessing (`GBLP`), both editions.** The original artifact expiry rolls the mastery of the hero whose turn is ending, which can be the artifact caster's opponent. The mastery description instead refers to Bless cast by the specializing hero. **Preserved:** the Scroll expires without a GBLP preservation roll. **Choice:** use the artifact caster's mastery, reproduce the original ending-hero mastery, or keep the artifact outside this mastery. Its separate dispel/Plane representation correction is approved. [Source and reproduction](../README.md#duel-005-scroll-of-blessing-ignores-preservation-mastery), [artifact decision](white.json).

3. **DUEL-015 — Spell Translocation (`CEXC`), both editions.** The original draws only after attack-phase casts. The descriptions promise a chance after each spell, without excluding defence. **Preserved:** a successful defence cast can roll for the extra draw. **Choice:** all legal spell casts, or the original attack-phase restriction. [Source and reproduction](../shared-findings.md#duel-015-elixir-specialization-draws-during-defence), [casting decision](casting.json).

4. **RED-ORSH-STASIS — Orc Shaman's Orc Ritual (`ORSH`) under Stasis (`STSI`), final EL2.** Orc Ritual explicitly sacrifices an ether channel. The original combined resource setter accidentally preserves that channel under Stasis even though Stasis only prohibits ether gains. **Preserved:** the channel cost is paid. **Choice:** always pay the stated cost, or reproduce the original Stasis exception. [Source and reproduction](../red-findings.md#red-orsh-stasis--orc-shaman-consumes-a-channel-that-stasis-preserves), [casting decision](casting.json).

5. **GREEN-FTDS-CONTROL — Fatal Disease (`FTDS`) after control changes, EL1.** The original retains the creatures' earlier opposing-army membership: a stolen creature can remain diseased after becoming friendly. The description says enemy creatures cannot regenerate. **Preserved:** the restriction follows current enemy ownership. **Choice:** current-controller membership, or the original retained membership. [Source and reproduction](../green-findings.md#green-ftds-control--el1-fatal-disease-follows-the-wrong-army-after-control-changes), [lifecycle decision](lifecycle.json).

6. **GREEN-PLANE-GUARD — Lifeguard (`LFGR`) on a creature in the Colourless Plane, EL2.** The original consumes Lifeguard even after Plane immunity makes an ordinary bright-magic hit ineffective. The Plane rule says common magic cannot affect that creature, and its coloured enchantments are dormant. **Preserved:** the ignored hit leaves Lifeguard intact. **Choice:** preserve the dormant guard, or consume it as the original does. This is separate from the approved correction to secondary effects after an absorbed combat hit. [Source and reproduction](../green-findings.md#green-plane-guard--plane-immunity-incorrectly-preserves-lifeguard), [combat decision](combat.json).

7. **BLACK-JRRG-GRAVE-ORDER — Juryrig/Reanimate (`JRRG`), EL1.** Original EL1 returns the oldest creature in the graveyard. Both descriptions say the last creature, and EL2 returns the newest. **Preserved:** EL1 also returns the newest creature. **Choice:** follow the stated last-creature rule, or reproduce EL1's oldest-creature behavior. [Source and reproduction](../black-findings.md#black-jrrg-grave-order--juryrig-returns-the-wrong-creature-in-el1), [casting decision](casting.json).

8. **BLACK-ENFL-RETREAT — Enfeeblement (`ENFL`) and recall, EL1.** Original recall can freely ready an attacker forced to rest by Enfeeblement. The enchantment explicitly supplies a three-ether removal/wake ability. **Preserved:** the resting attacker cannot obtain that free recall-and-wake. **Choice:** retain the current restriction, or allow the original free recall-and-wake. A new recall-without-waking rule has not been introduced. [Source and reproduction](../black-findings.md#black-enfl-retreat--an-enfeebled-attacker-cannot-retreat-in-el1), [combat decision](combat.json).

9. **BLACK-FOREST-WITHDRAW — Dense, Dark and Ancient Forest (`DNFR`, `DRFR`, `ANFR`), both editions.** Original casting of a forest withdraws already-declared weak attackers, but later power loss does not. The descriptions prohibit creatures at or below the threshold from attacking. **Preserved:** an attacker is withdrawn when its power falls to or below the active forest's threshold. **Choice:** keep the continuous restriction, or preserve an attack that was legal when declared. [Source and reproduction](../black-findings.md#black-forest-withdraw--power-loss-incorrectly-cancels-an-already-declared-attack), [combat decision](combat.json).

10. **WHITE-OST3-WARD-COST — Pale Redeemer (`OST3`) with casting wards, EL2.** Original sizing omits ordinary ward surcharges, although the triggering caster pays them. English wording says ether used to cast the sorcery; final Russian wording says its full ether cost. **Preserved:** ward payments count. For example, Zap costing three under Lesser Sorcery Ward produces a 3/3, rather than the original 1/1. **Choice:** full actual cost, or the original formula excluding ordinary ward taxes. [Source and reproduction](../white-artifacts-findings.md#white-ost3-ward-cost--redeemer-size-includes-ordinary-casting-taxes), [artifact decision](white.json).

11. **WHITE-BEACON-CONTROL — Beacon (`PRGD`) with control restoration, EL2.** The original selects the holder's army before aspect-triggered control changes; the current implementation selects it afterward. The description says all creatures of the same race, without limiting it to either army. **Preserved:** use the holder's army after control settles. **Choice:** all matching creatures across both armies, the original pre-change army, or the current post-change army. [Source and reproduction](../white-artifacts-findings.md#white-beacon-control--beacon-manifests-creatures-from-the-wrong-army), [artifact decision](white.json).

12. **BLUE-009 — Purify (`PRFY`) and Lesser Disenchant (`CLNP`) removing health buffs from a bright Pale creature, EL2.** These two original spells directly kill a creature made lethal by the removal. Other dispels dissipate the same creature into the Plane, and neither spell describes an exception. **Preserved:** normal Pale dissipation after the buff is removed. **Choice:** one consistent dissipation rule, or these two spell-specific direct deaths. [Source and reproduction](../blue-findings.md#blue-009--purification-and-disenchant-spare-a-pale-creature-they-should-kill), [lifecycle decision](lifecycle.json).

## Three partially deferred findings

### DUEL-011 — Ethereal Resonance, Feedback and defensive masteries

**Accepted fix scope:** Redirect (`REDR`), and Feedback (`FDBK`) or Lunar Rod's Reflection (`LNRD`) when no Ethereal Resonance (`ETCH`) is active, transfer the hit before the original target's defensive mastery roll.

**Deferred:** original Resonance mirrors a hit even when Ancient Magic (`ATMF`) prevents all damage to its hero. Its description instead triggers when the hero suffers damage. Feedback can also combine with Resonance in the original, so changing only part of that sequence would silently choose a new combined rule.

**Preserved:** protection runs before Resonance; the existing Feedback/Reflection plus Resonance combination retains its protection order and RNG behavior. **Choice:** should Resonance react to attempted damage or only damage actually suffered, including when Feedback redirects the hit? [Source and reproduction](../shared-findings.md#duel-011-hero-protection-masteries-run-before-redirection-and-reflection), [exact partial-fix boundary](combat.json).

### BLUE-006 — Water Link and Enhanced Water Link

**Accepted fix scope:** final EL2 Water Link (`WTLK`) and its mastery (`UWLS`) use the underlying base toughness and power, consistent with the final base-health wording and source.

**Deferred:** original EL1 healing depends on which modifier was created before Water Link. From 20 health, Shell Skin (`SHSK`) before Water Link gives 22 after death; reversing the order gives 26. With the mastery, Strong Attack (`STAT`) before Water Link gives 24, and reversing them gives 25. This qualifies the historical audit's overly broad claim that personal modifiers always detach first.

**Preserved:** EL1 heals from the visible pre-death stat pair, independent of enchantment creation order. **Choice:** retain that stable at-death value, or reproduce the original listener-order-dependent value. Water Link's deliberate creature attachment remains outside this correction. [Corrected baseline record](../blue-findings.md#blue-006--water-link-healing-includes-modifiers-the-original-excludes), [four original results](evidence/water-link-order.json), [replay script](evidence/water_link_order.py), [lifecycle decision](lifecycle.json).

### GREEN-MOBE-AURA — Mother Bee's death frenzy

**Accepted fix scope:** persist the frenzy so friendly Bees arriving later can receive Berserk while it remains active.

**Deferred:** the original associates the effect with the Mother's former/original owner after control changes, and can expire a newly created frenzy during the same end-phase dispatch. The text refers to the controller/owner's next attack phase. Our added “friendly” wording is not independent evidence for resolving the original scope ambiguity.

**Preserved:** use the Mother's current controller at death; existing recipients retain their granted frenzy through later control changes; a frenzy created during end-phase dispatch survives that dispatch. **Choices:** current controller or original owner; and expiry after the next eligible attack phase or the original immediate same-end expiry. [Source and reproduction](../green-findings.md#green-mobe-aura--mother-bee-death-effect-uses-the-wrong-owner-and-omits-later-arrivals), [lifecycle decision and controls](lifecycle.json).

## Additional follow-ups outside the original 78 findings

### CAST-FLIC-TARGET-LOSS — Flicker loses its target during payment

In both editions, a Tick with Redirect (`REDR`) can die while its controller pays Flicker's (`FLIC`) base cost under Ether Thorns (`MNTH`). Its selected enchantment is gone before Flicker resolves. The current implementation emits a script error. Full commands also crash the original EL1 and EL2 1.01 code on the missing target; final EL2 1.03 retains the same unchecked lookup. Those originals therefore provide no successful result to copy for the remaining surcharge or post-cast reactions.

**Preserved:** no production correction has been made to this error path, under the instruction to leave conflicting original-game bugs for a rule decision. This is separate from the accepted target-retention fixes for sacrifice and copy spells, whose originals do complete successfully.

**Proposed recovery, awaiting a decision:** retain the played card and base payment as spent, skip the missing enchantment's removal and surcharge, and finish normal post-cast reactions. This would be a newly chosen recovery rule, not established original behavior. A surviving-target control succeeds in both originals and pays four ether total; the faulting cases stop after the two-ether base payment. [Deferred follow-up record](casting.json), [four original results](evidence/casting/flic-lifetime-original.json), [original probe](evidence/casting/flic_lifetime_native.py), [current reproduction](evidence/casting/flic_lifetime_check.gd).

### CAST-GIFT-TARGET-LOSS — Gift's creature dies during payment

In EL2, a wounded Tick carrying Redirect can die to Ether Thorns during Gift's (`GIFT`) base payment. The current Gift branch then accesses the missing creature. The original EL2 1.01 command also faults; final 1.03 retains the target through ownership transfer without checking whether it is dying. A Shell Skin control survives payment and transfers normally.

**Preserved:** no production recovery rule has been added. **Proposed choice:** skip Gift's transfer when payment has already removed the target, keep the card/base payment spent, and finish post-cast reactions. The original crash does not establish that recovery as the original rule. [Deferred follow-up record](casting.json), [original cases and controls](evidence/casting/extra-targets-original.json), [probe](evidence/casting/extra_targets_native.py).

### CAST-OCLV-TARGET-LOSS — Outer Cleave duplicates a creature killed during payment

In EL2, the same wounded Tick can die during Outer Cleave's (`OCLV`) three-ether payment. The original command succeeds but leaves a Tick card in both its owner's hand and graveyard. Final 1.03 also returns the retained non-Pale target's card without a dying guard. With Shell Skin keeping the target alive, the original instead returns it normally: the card is only in hand. The current implementation accesses the removed creature and errors in the lethal-payment case.

**Preserved:** no production recovery or duplication rule has been added. **Choice:** reproduce the original hand-and-grave duplication, or skip the return once payment has killed the target. Neither behavior has been silently introduced. [Deferred follow-up record](casting.json), [exact original hand/grave results and controls](evidence/casting/extra-targets-original.json), [probe](evidence/casting/extra_targets_native.py).

The related Oblivion (`OBLS`) case stays within the approved DUEL-002 correction: its original safely completes on a dying target, so it does not add another deferred decision.

