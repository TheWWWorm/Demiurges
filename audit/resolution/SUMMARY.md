# Duel audit resolutions

Completed and verified in the main workspace.

**78/78 original findings recorded:** 68 fixed, 10 approved retained, 0 partly fixed, 0 deferred. **Additional follow-ups:** 3 fixed, 0 deferred.

Final checks passed: **3,917 focused assertions**, **21,939 native comparison lines** with zero reported differences, **15,056 save/copy continuations**, and **173 solved puzzle references**. All five native libraries were rebuilt; runtime verification was on Windows. The validation record distinguishes chance/unexercised cases and the existing heuristic omission.

An initial puzzle test unintentionally changed local completion/mastery marks. The harness now disables persistence; later runs leave the files unchanged. No verified pre-run backup was available, so prior values were not guessed or erased. [Incident and preserved-file details](evidence/puzzle-progress-side-effect.json).

[Approved rule decisions](DECISIONS.md) and the [approval ledger](approval.json) record the selected behavior. [Semantic review](semantics.json) covers all 78 findings. [Integration validation](validation.json) records the final checks and fingerprints when complete.

The source audit reports and captured baseline outcomes remain historical evidence. Their old `current` behavior, line numbers and `open` descriptions do not describe the fixed implementation. Approved retained means the user explicitly adopted the existing behavior; it is resolved, not an outstanding defect. The original semantic judgments remain in semantics.json alongside the later resolution metadata.

| Finding | Disposition | Original audit finding | Implementation record |
| --- | --- | --- | --- |
| [DUEL-002](../README.md#duel-002-payment-removes-a-spell-target-before-its-effect-reads-it) | fixed | Payment removes a spell target before its effect reads it | [casting](casting.json) |
| [DUEL-009](../README.md#duel-009-second-game-balance-still-rejects-martyrdom-in-defence) | fixed | Second game balance still rejects Martyrdom in defence | [casting](casting.json) |
| [DUEL-014](../shared-findings.md#duel-014-discards-during-payment-can-leave-the-cast-spell-in-hand) | fixed | Discards during payment can leave the cast spell in hand | [casting](casting.json) |
| [DUEL-015](../shared-findings.md#duel-015-elixir-specialization-draws-during-defence) | retained | Elixir specialization draws during defence | [casting](casting.json) |
| [DUEL-016](../shared-findings.md#duel-016-presented-script-casts-receive-the-wrong-ether-grant) | fixed | Presented script casts receive the wrong ether grant | [casting](casting.json) |
| [DUEL-018](../shared-findings.md#duel-018-plain-script-casts-skip-post-cast-specializations) | fixed | Plain script casts skip post-cast specializations | [casting](casting.json) |
| [DUEL-019](../shared-findings.md#duel-019-plain-script-casts-incorrectly-reject-notarget-creatures) | fixed | Plain script casts incorrectly reject NoTarget creatures | [casting](casting.json) |
| [RED-BRGR-ORDER](../red-findings.md#red-brgr-order--burning-graves-clears-the-first-graveyard-too-late) | fixed | Burning Graves clears the first graveyard too late | [casting](casting.json) |
| [RED-WLIF-PAYMENT](../red-findings.md#red-wlif-payment--hellfire-wall-pays-before-receiving-its-health-increase) | fixed | Hellfire Wall pays before receiving its health increase | [casting](casting.json) |
| [RED-ORSH-STASIS](../red-findings.md#red-orsh-stasis--orc-shaman-consumes-a-channel-that-stasis-preserves) | retained | Orc Shaman consumes a channel that Stasis preserves | [casting](casting.json) |
| [RED-ANHL-SNAPSHOT](../red-findings.md#red-anhl-snapshot--annihilation-loses-power-removed-by-its-extra-payment) | fixed | Annihilation loses power removed by its extra payment | [casting](casting.json) |
| [RED-KBEL-PLANE](../red-findings.md#red-kbel-plane--kobold-elder-wakes-creatures-in-the-colourless-plane) | fixed | Kobold Elder wakes creatures in the Colourless Plane | [casting](casting.json) |
| [RED-DSIG-PAYMENT](../red-findings.md#red-dsig-payment--disintegration-pays-the-target-surcharge-before-exile) | fixed | Disintegration pays the target surcharge before exile | [casting](casting.json) |
| [BLUE-001](../blue-findings.md#blue-001--curse-discards-the-first-three-creatures-instead-of-three-random-creatures) | fixed | Curse discards the first three creatures instead of three random creatures | [casting](casting.json) |
| [BLUE-002](../blue-findings.md#blue-002--lesser-unsummon-tests-modified-casting-cost-instead-of-printed-cost) | fixed | Lesser Unsummon tests modified casting cost instead of printed cost | [casting](casting.json) |
| [BLUE-003](../blue-findings.md#blue-003--hunger-mastery-loses-its-lasting-regeneration-prohibition) | fixed | Hunger mastery loses its lasting regeneration prohibition | [casting](casting.json) |
| [BLUE-005](../blue-findings.md#blue-005--rouse-readies-a-warrior-spirit-in-the-colourless-plane) | fixed | Rouse readies a warrior spirit in the Colourless Plane | [casting](casting.json) |
| [GREEN-HEAL-ORDER](../green-findings.md#green-heal-order--el1-healing-pays-x-before-healing) | fixed | EL1 Healing pays X before healing | [casting](casting.json) |
| [GREEN-SPLK-ORDER](../green-findings.md#green-splk-order--spiritual-lock-pays-before-its-sacrifice-and-channel-gain) | fixed | Spiritual Lock pays before its sacrifice and channel gain | [casting](casting.json) |
| [GREEN-TWST-SURVIVOR](../green-findings.md#green-twst-survivor--twister-ignores-buffs-retained-by-a-lifeguard-survivor) | fixed | Twister ignores buffs retained by a Lifeguard survivor | [casting](casting.json) |
| [GREEN-CAFG-SELF](../green-findings.md#green-cafg-self--carnivorous-fingus-skips-its-self-targeted-damage) | fixed | Carnivorous Fingus skips its self-targeted damage | [casting](casting.json) |
| [BLACK-TPLF-ENBR](../black-findings.md#black-tplf-enbr--tap-life-heals-for-prevented-damage-el2) | fixed | Tap Life heals for prevented damage (EL2) | [casting](casting.json) |
| [BLACK-JRRG-GRAVE-ORDER](../black-findings.md#black-jrrg-grave-order--juryrig-returns-the-wrong-creature-in-el1) | retained | Juryrig returns the wrong creature in EL1 | [casting](casting.json) |
| [BLACK-BRRL-RMBD](../black-findings.md#black-brrl-rmbd--mana-burn-defense-incorrectly-prevents-broken-reality-damage) | fixed | Mana Burn Defense incorrectly prevents Broken Reality damage | [casting](casting.json) |
| [BLACK-MDWP-BMWM-ORDER](../black-findings.md#black-mdwp-bmwm-order--mindwipe-moves-specialization-rolls-past-discard-reactions) | fixed | Mindwipe moves specialization rolls past discard reactions | [casting](casting.json) |
| [DUEL-001](../README.md#duel-001-quick-fix-disappears-on-unsummon) | retained | Quick Fix disappears on unsummon | [lifecycle](lifecycle.json) |
| [DUEL-006](../README.md#duel-006-sacrificial-cleansing-bypasses-enchantment-masteries) | fixed | Sacrificial Cleansing bypasses enchantment masteries | [lifecycle](lifecycle.json) |
| [DUEL-008](../README.md#duel-008-lifeguard-incorrectly-saves-a-creature-when-quick-fix-is-removed) | fixed | Lifeguard incorrectly saves a creature when Quick Fix is removed | [lifecycle](lifecycle.json) |
| [RED-DEATH-ORDER](../red-findings.md#red-death-order--bats-death-discard-runs-after-later-barbed-souls) | fixed | Bat's death discard runs after later Barbed Souls | [lifecycle](lifecycle.json) |
| [LIFECYCLE-WKHR-ORDER](../red-lifecycle-notes.md#lifecycle-wkhr-order--walking-horrors-death-wave-precedes-resurrection-callbacks) | fixed | Walking Horror's death wave precedes resurrection callbacks | [lifecycle](lifecycle.json) |
| [LIFECYCLE-WKHR-UNSUMMON](../red-lifecycle-notes.md#lifecycle-wkhr-unsummon--unsummoning-walking-horror-omits-its-final-damage-wave) | fixed | Unsummoning Walking Horror omits its final damage wave | [lifecycle](lifecycle.json) |
| [LIFECYCLE-AURA-REVIVAL](../red-lifecycle-notes.md#lifecycle-aura-revival--an-auras-temporary-absence-kills-creatures-before-its-source-revives) | fixed | An aura's temporary absence kills creatures before its source revives | [lifecycle](lifecycle.json) |
| [BLUE-006](../blue-findings.md#blue-006--water-link-healing-includes-modifiers-the-original-excludes) | fixed | Water Link healing includes modifiers the original excludes | [lifecycle](lifecycle.json) |
| [BLUE-007](../blue-findings.md#blue-007--mass-dispel-kills-creatures-before-all-removed-modifiers-settle) | fixed | Mass dispel kills creatures before all removed modifiers settle | [lifecycle](lifecycle.json) |
| [BLUE-008](../blue-findings.md#blue-008--eternal-enchantment-never-returns-cards-when-their-creature-dies) | fixed | Eternal Enchantment never returns cards when their creature dies | [lifecycle](lifecycle.json) |
| [BLUE-009](../blue-findings.md#blue-009--purification-and-disenchant-spare-a-pale-creature-they-should-kill) | retained | Purification and Disenchant spare a Pale creature they should kill | [lifecycle](lifecycle.json) |
| [GREEN-MOBE-AURA](../green-findings.md#green-mobe-aura--mother-bee-death-effect-uses-the-wrong-owner-and-omits-later-arrivals) | fixed | Mother Bee death effect uses the wrong owner and omits later arrivals | [lifecycle](lifecycle.json) |
| [GREEN-FTDS-CONTROL](../green-findings.md#green-ftds-control--el1-fatal-disease-follows-the-wrong-army-after-control-changes) | retained | EL1 Fatal Disease follows the wrong army after control changes | [lifecycle](lifecycle.json) |
| [BLACK-PARASITE-ORDER](../black-findings.md#black-parasite-order--mechozaurus-upkeep-runs-before-earlier-turn-end-listeners) | fixed | Mechozaurus upkeep runs before earlier turn-end listeners | [lifecycle](lifecycle.json) |
| [DUEL-003](../README.md#duel-003-a-dead-hero-still-reflects-damage) | fixed | A dead hero still reflects damage | [combat](combat.json) |
| [DUEL-004](../README.md#duel-004-healing-erases-a-fatal-hero-hit) | fixed | Healing erases a fatal hero hit | [combat](combat.json) |
| [DUEL-010](../README.md#duel-010-lifeguard-does-not-suppress-secondary-strike-effects) | fixed | Lifeguard does not suppress secondary strike effects | [combat](combat.json) |
| [DUEL-011](../shared-findings.md#duel-011-hero-protection-masteries-run-before-redirection-and-reflection) | fixed | Hero protection masteries run before redirection and reflection | [combat](combat.json) |
| [DUEL-012](../shared-findings.md#duel-012-backlash-and-ether-disturbance-use-the-wrong-damage-kind) | fixed | Backlash and ether disturbance use the wrong damage kind | [combat](combat.json) |
| [DUEL-013](../shared-findings.md#duel-013-life-drain-specializations-heal-for-overkill) | fixed | Life-drain specializations heal for overkill | [combat](combat.json) |
| [DUEL-017](../shared-findings.md#duel-017-regeneration-heals-before-automatic-plane-returns) | fixed | Regeneration heals before automatic Plane returns | [combat](combat.json) |
| [GREEN-PLANE-GUARD](../green-findings.md#green-plane-guard--plane-immunity-incorrectly-preserves-lifeguard) | retained | Plane immunity incorrectly preserves Lifeguard | [combat](combat.json) |
| [GREEN-FTDS-ROLL](../green-findings.md#green-ftds-roll--fatal-disease-consumes-a-forbidden-regeneration-roll) | fixed | Fatal Disease consumes a forbidden regeneration roll | [combat](combat.json) |
| [BLACK-ENFL-RETREAT](../black-findings.md#black-enfl-retreat--an-enfeebled-attacker-cannot-retreat-in-el1) | retained | An enfeebled attacker cannot retreat in EL1 | [combat](combat.json) |
| [BLACK-FATALISM-ENBR](../black-findings.md#black-fatalism-enbr--energy-barrier-and-the-plane-incorrectly-save-an-unhurt-velos-in-el2) | fixed | Energy Barrier and the Plane incorrectly save an unhurt Velos in EL2 | [combat](combat.json) |
| [BLACK-FOREST-WITHDRAW](../black-findings.md#black-forest-withdraw--power-loss-incorrectly-cancels-an-already-declared-attack) | retained | Power loss incorrectly cancels an already-declared attack | [combat](combat.json) |
| [BLACK-DOOM-ORDER](../black-findings.md#black-doom-order--combat-end-destroy-flags-resolve-in-hit-order-instead-of-army-order) | fixed | Combat-end destroy flags resolve in hit order instead of army order | [combat](combat.json) |
| [BLACK-GUARD-RETREAT-ORDER](../black-findings.md#black-guard-retreat-order--a-rejected-recall-silently-changes-attack-order) | fixed | A rejected recall silently changes attack order | [combat](combat.json) |
| [DUEL-005](../README.md#duel-005-scroll-of-blessing-ignores-preservation-mastery) | fixed | Scroll of Blessing ignores preservation mastery | [white](white.json) |
| [BLUE-004](../blue-findings.md#blue-004--returning-a-controlled-creature-preserves-its-old-army-position) | fixed | Returning a controlled creature preserves its old army position | [white](white.json) |
| [WHITE-ARTIFACT-RETURNS](../white-artifacts-findings.md#white-artifact-returns--el1-loses-returned-artifact-spells) | fixed | EL1 loses returned artifact spells | [white](white.json) |
| [WHITE-WNBL-DISPEL](../white-artifacts-findings.md#white-wnbl-dispel--scroll-of-blessing-bypasses-enchantment-removal-and-plane-dormancy) | fixed | Scroll of Blessing bypasses enchantment removal and Plane dormancy | [white](white.json) |
| [WHITE-CRUEL-ETHER](../white-artifacts-findings.md#white-cruel-ether--cruel-manifestation-works-while-already-in-the-ether) | fixed | Cruel Manifestation works while already in the Ether | [white](white.json) |
| [WHITE-OST3-WARD-COST](../white-artifacts-findings.md#white-ost3-ward-cost--redeemer-size-includes-ordinary-casting-taxes) | retained | Redeemer size includes ordinary casting taxes | [white](white.json) |
| [WHITE-ASPECT-WARD-THORNS](../white-artifacts-findings.md#white-aspect-ward-thorns--aspect-ward-payment-skips-mana-thorns) | fixed | Aspect Ward payment skips Mana Thorns | [white](white.json) |
| [WHITE-BEACON-CONTROL](../white-artifacts-findings.md#white-beacon-control--beacon-manifests-creatures-from-the-wrong-army) | fixed | Beacon manifests creatures from the wrong army | [white](white.json) |
| [WHITE-CUTTER-RETURN](../white-artifacts-findings.md#white-cutter-return--recontrol-returns-cutters-without-summoning-sickness) | fixed | Recontrol returns Cutters without summoning sickness | [white](white.json) |
| [WHITE-PALE-WARP-ORDER](../white-artifacts-findings.md#white-pale-warp-order--pale-warp-chooses-by-remaining-health) | fixed | Pale Warp chooses by remaining health | [white](white.json) |
| [DUEL-007](../README.md#duel-007-stacked-self-repair-corrupts-modeled-regeneration) | fixed | Stacked Self Repair corrupts modeled regeneration | [native](native.json) |
| [NM-001](../native-model-findings.md#nm-001--creature-enchantment-copies-lose-or-retain-granted-flags-incorrectly-both-models) | fixed | Creature enchantment copies lose or retain granted flags incorrectly (both models) | [native](native.json) |
| [NM-002](../native-model-findings.md#nm-002--removing-one-hero-aura-clears-flags-still-supplied-by-another-both-models) | fixed | Removing one hero aura clears flags still supplied by another (both models) | [native](native.json) |
| [NM-003](../native-model-findings.md#nm-003--forest-copies-and-identities-collapse-into-one-removable-effect-both-models) | fixed | Forest copies and identities collapse into one removable effect (both models) | [native](native.json) |
| [NM-004](../native-model-findings.md#nm-004--el1-data-attraction-triggers-after-its-removal-in-the-model) | fixed | EL1 Data Attraction triggers after its removal in the model | [native](native.json) |
| [NM-005](../native-model-findings.md#nm-005--the-complete-action-list-omits-legal-self-target-trade-both-models) | fixed | The complete action list omits legal self-target Trade (both models) | [native](native.json) |
| [NM-006](../native-model-findings.md#nm-006--runtime-enchantment-overflow-silently-produces-an-incorrect-exact-state-both-models) | fixed | Runtime enchantment overflow silently produces an incorrect exact state (both models) | [native](native.json) |
| [NM-007](../native-model-findings.md#nm-007--the-model-merges-base-and-x-payments-changing-payment-trigger-effects-both-models) | fixed | The model merges base and X payments, changing payment-trigger effects (both models) | [native](native.json) |
| [NM-008](../native-model-findings.md#nm-008--stat-penalties-under-delusion-incorrectly-receive-the-toughness-floor-both-models) | fixed | Stat penalties under Delusion incorrectly receive the toughness floor (both models) | [native](native.json) |
| [NM-009](../native-model-findings.md#nm-009--end-turn-enchantment-events-are-reordered-by-effect-family-both-models) | fixed | End-turn enchantment events are reordered by effect family (both models) | [native](native.json) |
| [NM-010](../native-model-findings.md#nm-010--annihilation-and-fury-of-nature-bypass-lifeguard-in-native-el2-confirmed) | fixed | Annihilation and Fury of Nature bypass Lifeguard in native (EL2 confirmed) | [native](native.json) |
| [NM-011](../native-model-findings.md#nm-011--hero-enchantments-lose-their-caster-breaking-ownership-sensitive-removal) | fixed | Hero enchantments lose their caster, breaking ownership-sensitive removal | [native](native.json) |
| [NM-012](../native-model-findings.md#nm-012--unequal-copies-lose-their-stat-values-and-selection-identity-both-models) | fixed | Unequal copies lose their stat values and selection identity (both models) | [native](native.json) |
| [NM-013](../native-model-findings.md#nm-013--discarding-an-uncharged-card-creates-room-in-an-exhausted-book-el2-model) | fixed | Discarding an uncharged card creates room in an exhausted book (EL2 model) | [native](native.json) |
| [NM-014](../native-model-findings.md#nm-014--an-adventure-hands-rdcl-is-silently-omitted-from-the-native-action-list-el2-model) | fixed | An adventure hand's RDCL is silently omitted from the native action list (EL2 model) | [native](native.json) |

## Current approved decisions

| Decision | Disposition | Selected rule |
| --- | --- | --- |
| DUEL-001 | retained | Unsummon returns the creature card only; Quick Fix returns only under its destruction trigger. |
| DUEL-005 | fixed | Scroll of Blessing uses the enchantment caster's Prolonged Blessing mastery for preservation. |
| DUEL-015 | retained | Spell Translocation may trigger after any successful legal spell cast, including defence. |
| RED-ORSH-STASIS | retained | Orc Ritual pays its stated ether-channel cost even under Stasis. |
| GREEN-FTDS-CONTROL | retained | EL1 Fatal Disease follows the current enemy controller relationship after control changes. |
| GREEN-PLANE-GUARD | retained | An ordinary bright-magic hit ignored by Plane immunity leaves dormant Lifeguard intact. |
| BLACK-JRRG-GRAVE-ORDER | retained | EL1 Juryrig returns the newest, last creature in the graveyard. |
| BLACK-ENFL-RETREAT | retained | An Enfeebled resting attacker cannot obtain a free recall-and-wake. |
| BLACK-FOREST-WITHDRAW | retained | A declared attacker is withdrawn when its power falls to or below an active forest threshold. |
| WHITE-OST3-WARD-COST | retained | Pale Redeemer size includes ordinary wards in the actual ether cost paid for the triggering sorcery. |
| WHITE-BEACON-CONTROL | fixed | Beacon manifests matching creatures of its holder's race across both armies. |
| BLUE-009 | retained | Purify and Lesser Disenchant use normal Pale dissipation after lethal buff removal. |
| DUEL-011 | fixed | Ethereal Resonance reacts only to damage actually suffered by its hero; Feedback or Reflection redirecting the hit leaves no local damage for Resonance to mirror. |
| BLUE-006 | fixed | EL1 Water Link keeps the visible pre-death stat pair, independent of listener order; the accepted EL2 base-stat correction remains fixed. |
| GREEN-MOBE-AURA | fixed | Mother Bee uses her current controller at death; existing recipients retain the grant through control changes, and a frenzy created during end-phase dispatch survives that dispatch. The accepted future-arrival support remains fixed. |
| CAST-FLIC-TARGET-LOSS | fixed | If payment removed Flicker's selected enchantment, keep the card and base payment spent, skip removal and its surcharge, and finish normal post-cast reactions. |
| CAST-GIFT-TARGET-LOSS | fixed | If payment removed Gift's creature, keep the card and base payment spent, skip transfer, and finish normal post-cast reactions. |
| CAST-OCLV-TARGET-LOSS | fixed | If payment killed Outer Cleave's creature, keep the card and base payment spent, skip the return and any hand/grave duplication, and finish normal post-cast reactions. |

[Pre-approval validation](history/2026-12-02-before-user-approval/validation.json) and [prior audit state](history/2026-12-02-before-user-approval/archive-manifest.json) remain archived. Their test totals do not validate the later approved changes.
