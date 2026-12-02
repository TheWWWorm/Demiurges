# Duel source-audit findings

**78 distinct baseline findings.** Shared corroborations and affected-card counts are not additional findings.

Current fix and deferral status is recorded separately in [the resolution index](resolution/SUMMARY.md). The linked reports preserve the original audit evidence; an original-game discrepancy is not automatically an implementation defect.

Generated from the finding definitions by `python -B audit/check_coverage.py`. Each linked report gives scope, expected/current behavior, source evidence and reproduction details.

| ID | Incorrect behavior |
| --- | --- |
| [DUEL-001](README.md#duel-001-quick-fix-disappears-on-unsummon) | Quick Fix disappears on unsummon |
| [DUEL-002](README.md#duel-002-payment-removes-a-spell-target-before-its-effect-reads-it) | Payment removes a spell target before its effect reads it |
| [DUEL-003](README.md#duel-003-a-dead-hero-still-reflects-damage) | A dead hero still reflects damage |
| [DUEL-004](README.md#duel-004-healing-erases-a-fatal-hero-hit) | Healing erases a fatal hero hit |
| [DUEL-005](README.md#duel-005-scroll-of-blessing-ignores-preservation-mastery) | Scroll of Blessing ignores preservation mastery |
| [DUEL-006](README.md#duel-006-sacrificial-cleansing-bypasses-enchantment-masteries) | Sacrificial Cleansing bypasses enchantment masteries |
| [DUEL-007](README.md#duel-007-stacked-self-repair-corrupts-modeled-regeneration) | Stacked Self Repair corrupts modeled regeneration |
| [DUEL-008](README.md#duel-008-lifeguard-incorrectly-saves-a-creature-when-quick-fix-is-removed) | Lifeguard incorrectly saves a creature when Quick Fix is removed |
| [DUEL-009](README.md#duel-009-second-game-balance-still-rejects-martyrdom-in-defence) | Second game balance still rejects Martyrdom in defence |
| [DUEL-010](README.md#duel-010-lifeguard-does-not-suppress-secondary-strike-effects) | Lifeguard does not suppress secondary strike effects |
| [DUEL-011](shared-findings.md#duel-011-hero-protection-masteries-run-before-redirection-and-reflection) | Hero protection masteries run before redirection and reflection |
| [DUEL-012](shared-findings.md#duel-012-backlash-and-ether-disturbance-use-the-wrong-damage-kind) | Backlash and ether disturbance use the wrong damage kind |
| [DUEL-013](shared-findings.md#duel-013-life-drain-specializations-heal-for-overkill) | Life-drain specializations heal for overkill |
| [DUEL-014](shared-findings.md#duel-014-discards-during-payment-can-leave-the-cast-spell-in-hand) | Discards during payment can leave the cast spell in hand |
| [DUEL-015](shared-findings.md#duel-015-elixir-specialization-draws-during-defence) | Elixir specialization draws during defence |
| [DUEL-016](shared-findings.md#duel-016-presented-script-casts-receive-the-wrong-ether-grant) | Presented script casts receive the wrong ether grant |
| [DUEL-017](shared-findings.md#duel-017-regeneration-heals-before-automatic-plane-returns) | Regeneration heals before automatic Plane returns |
| [DUEL-018](shared-findings.md#duel-018-plain-script-casts-skip-post-cast-specializations) | Plain script casts skip post-cast specializations |
| [DUEL-019](shared-findings.md#duel-019-plain-script-casts-incorrectly-reject-notarget-creatures) | Plain script casts incorrectly reject NoTarget creatures |
| [RED-BRGR-ORDER](red-findings.md#red-brgr-order--burning-graves-clears-the-first-graveyard-too-late) | Burning Graves clears the first graveyard too late |
| [RED-WLIF-PAYMENT](red-findings.md#red-wlif-payment--hellfire-wall-pays-before-receiving-its-health-increase) | Hellfire Wall pays before receiving its health increase |
| [RED-ORSH-STASIS](red-findings.md#red-orsh-stasis--orc-shaman-consumes-a-channel-that-stasis-preserves) | Orc Shaman consumes a channel that Stasis preserves |
| [RED-ANHL-SNAPSHOT](red-findings.md#red-anhl-snapshot--annihilation-loses-power-removed-by-its-extra-payment) | Annihilation loses power removed by its extra payment |
| [RED-DEATH-ORDER](red-findings.md#red-death-order--bats-death-discard-runs-after-later-barbed-souls) | Bat's death discard runs after later Barbed Souls |
| [RED-KBEL-PLANE](red-findings.md#red-kbel-plane--kobold-elder-wakes-creatures-in-the-colourless-plane) | Kobold Elder wakes creatures in the Colourless Plane |
| [RED-DSIG-PAYMENT](red-findings.md#red-dsig-payment--disintegration-pays-the-target-surcharge-before-exile) | Disintegration pays the target surcharge before exile |
| [LIFECYCLE-WKHR-ORDER](red-lifecycle-notes.md#lifecycle-wkhr-order--walking-horrors-death-wave-precedes-resurrection-callbacks) | Walking Horror's death wave precedes resurrection callbacks |
| [LIFECYCLE-WKHR-UNSUMMON](red-lifecycle-notes.md#lifecycle-wkhr-unsummon--unsummoning-walking-horror-omits-its-final-damage-wave) | Unsummoning Walking Horror omits its final damage wave |
| [LIFECYCLE-AURA-REVIVAL](red-lifecycle-notes.md#lifecycle-aura-revival--an-auras-temporary-absence-kills-creatures-before-its-source-revives) | An aura's temporary absence kills creatures before its source revives |
| [BLUE-001](blue-findings.md#blue-001--curse-discards-the-first-three-creatures-instead-of-three-random-creatures) | Curse discards the first three creatures instead of three random creatures |
| [BLUE-002](blue-findings.md#blue-002--lesser-unsummon-tests-modified-casting-cost-instead-of-printed-cost) | Lesser Unsummon tests modified casting cost instead of printed cost |
| [BLUE-003](blue-findings.md#blue-003--hunger-mastery-loses-its-lasting-regeneration-prohibition) | Hunger mastery loses its lasting regeneration prohibition |
| [BLUE-004](blue-findings.md#blue-004--returning-a-controlled-creature-preserves-its-old-army-position) | Returning a controlled creature preserves its old army position |
| [BLUE-005](blue-findings.md#blue-005--rouse-readies-a-warrior-spirit-in-the-colourless-plane) | Rouse readies a warrior spirit in the Colourless Plane |
| [BLUE-006](blue-findings.md#blue-006--water-link-healing-includes-modifiers-the-original-excludes) | Water Link healing includes modifiers the original excludes |
| [BLUE-007](blue-findings.md#blue-007--mass-dispel-kills-creatures-before-all-removed-modifiers-settle) | Mass dispel kills creatures before all removed modifiers settle |
| [BLUE-008](blue-findings.md#blue-008--eternal-enchantment-never-returns-cards-when-their-creature-dies) | Eternal Enchantment never returns cards when their creature dies |
| [BLUE-009](blue-findings.md#blue-009--purification-and-disenchant-spare-a-pale-creature-they-should-kill) | Purification and Disenchant spare a Pale creature they should kill |
| [GREEN-HEAL-ORDER](green-findings.md#green-heal-order--el1-healing-pays-x-before-healing) | EL1 Healing pays X before healing |
| [GREEN-MOBE-AURA](green-findings.md#green-mobe-aura--mother-bee-death-effect-uses-the-wrong-owner-and-omits-later-arrivals) | Mother Bee death effect uses the wrong owner and omits later arrivals |
| [GREEN-SPLK-ORDER](green-findings.md#green-splk-order--spiritual-lock-pays-before-its-sacrifice-and-channel-gain) | Spiritual Lock pays before its sacrifice and channel gain |
| [GREEN-FTDS-CONTROL](green-findings.md#green-ftds-control--el1-fatal-disease-follows-the-wrong-army-after-control-changes) | EL1 Fatal Disease follows the wrong army after control changes |
| [GREEN-TWST-SURVIVOR](green-findings.md#green-twst-survivor--twister-ignores-buffs-retained-by-a-lifeguard-survivor) | Twister ignores buffs retained by a Lifeguard survivor |
| [GREEN-CAFG-SELF](green-findings.md#green-cafg-self--carnivorous-fingus-skips-its-self-targeted-damage) | Carnivorous Fingus skips its self-targeted damage |
| [GREEN-PLANE-GUARD](green-findings.md#green-plane-guard--plane-immunity-incorrectly-preserves-lifeguard) | Plane immunity incorrectly preserves Lifeguard |
| [GREEN-FTDS-ROLL](green-findings.md#green-ftds-roll--fatal-disease-consumes-a-forbidden-regeneration-roll) | Fatal Disease consumes a forbidden regeneration roll |
| [BLACK-TPLF-ENBR](black-findings.md#black-tplf-enbr--tap-life-heals-for-prevented-damage-el2) | Tap Life heals for prevented damage (EL2) |
| [BLACK-JRRG-GRAVE-ORDER](black-findings.md#black-jrrg-grave-order--juryrig-returns-the-wrong-creature-in-el1) | Juryrig returns the wrong creature in EL1 |
| [BLACK-ENFL-RETREAT](black-findings.md#black-enfl-retreat--an-enfeebled-attacker-cannot-retreat-in-el1) | An enfeebled attacker cannot retreat in EL1 |
| [BLACK-FATALISM-ENBR](black-findings.md#black-fatalism-enbr--energy-barrier-and-the-plane-incorrectly-save-an-unhurt-velos-in-el2) | Energy Barrier and the Plane incorrectly save an unhurt Velos in EL2 |
| [BLACK-BRRL-RMBD](black-findings.md#black-brrl-rmbd--mana-burn-defense-incorrectly-prevents-broken-reality-damage) | Mana Burn Defense incorrectly prevents Broken Reality damage |
| [BLACK-FOREST-WITHDRAW](black-findings.md#black-forest-withdraw--power-loss-incorrectly-cancels-an-already-declared-attack) | Power loss incorrectly cancels an already-declared attack |
| [BLACK-DOOM-ORDER](black-findings.md#black-doom-order--combat-end-destroy-flags-resolve-in-hit-order-instead-of-army-order) | Combat-end destroy flags resolve in hit order instead of army order |
| [BLACK-PARASITE-ORDER](black-findings.md#black-parasite-order--mechozaurus-upkeep-runs-before-earlier-turn-end-listeners) | Mechozaurus upkeep runs before earlier turn-end listeners |
| [BLACK-GUARD-RETREAT-ORDER](black-findings.md#black-guard-retreat-order--a-rejected-recall-silently-changes-attack-order) | A rejected recall silently changes attack order |
| [BLACK-MDWP-BMWM-ORDER](black-findings.md#black-mdwp-bmwm-order--mindwipe-moves-specialization-rolls-past-discard-reactions) | Mindwipe moves specialization rolls past discard reactions |
| [WHITE-ARTIFACT-RETURNS](white-artifacts-findings.md#white-artifact-returns--el1-loses-returned-artifact-spells) | EL1 loses returned artifact spells |
| [WHITE-WNBL-DISPEL](white-artifacts-findings.md#white-wnbl-dispel--scroll-of-blessing-bypasses-enchantment-removal-and-plane-dormancy) | Scroll of Blessing bypasses enchantment removal and Plane dormancy |
| [WHITE-CRUEL-ETHER](white-artifacts-findings.md#white-cruel-ether--cruel-manifestation-works-while-already-in-the-ether) | Cruel Manifestation works while already in the Ether |
| [WHITE-OST3-WARD-COST](white-artifacts-findings.md#white-ost3-ward-cost--redeemer-size-includes-ordinary-casting-taxes) | Redeemer size includes ordinary casting taxes |
| [WHITE-ASPECT-WARD-THORNS](white-artifacts-findings.md#white-aspect-ward-thorns--aspect-ward-payment-skips-mana-thorns) | Aspect Ward payment skips Mana Thorns |
| [WHITE-BEACON-CONTROL](white-artifacts-findings.md#white-beacon-control--beacon-manifests-creatures-from-the-wrong-army) | Beacon manifests creatures from the wrong army |
| [WHITE-CUTTER-RETURN](white-artifacts-findings.md#white-cutter-return--recontrol-returns-cutters-without-summoning-sickness) | Recontrol returns Cutters without summoning sickness |
| [WHITE-PALE-WARP-ORDER](white-artifacts-findings.md#white-pale-warp-order--pale-warp-chooses-by-remaining-health) | Pale Warp chooses by remaining health |
| [NM-001](native-model-findings.md#nm-001--creature-enchantment-copies-lose-or-retain-granted-flags-incorrectly-both-models) | Creature enchantment copies lose or retain granted flags incorrectly (both models) |
| [NM-002](native-model-findings.md#nm-002--removing-one-hero-aura-clears-flags-still-supplied-by-another-both-models) | Removing one hero aura clears flags still supplied by another (both models) |
| [NM-003](native-model-findings.md#nm-003--forest-copies-and-identities-collapse-into-one-removable-effect-both-models) | Forest copies and identities collapse into one removable effect (both models) |
| [NM-004](native-model-findings.md#nm-004--el1-data-attraction-triggers-after-its-removal-in-the-model) | EL1 Data Attraction triggers after its removal in the model |
| [NM-005](native-model-findings.md#nm-005--the-complete-action-list-omits-legal-self-target-trade-both-models) | The complete action list omits legal self-target Trade (both models) |
| [NM-006](native-model-findings.md#nm-006--runtime-enchantment-overflow-silently-produces-an-incorrect-exact-state-both-models) | Runtime enchantment overflow silently produces an incorrect exact state (both models) |
| [NM-007](native-model-findings.md#nm-007--the-model-merges-base-and-x-payments-changing-payment-trigger-effects-both-models) | The model merges base and X payments, changing payment-trigger effects (both models) |
| [NM-008](native-model-findings.md#nm-008--stat-penalties-under-delusion-incorrectly-receive-the-toughness-floor-both-models) | Stat penalties under Delusion incorrectly receive the toughness floor (both models) |
| [NM-009](native-model-findings.md#nm-009--end-turn-enchantment-events-are-reordered-by-effect-family-both-models) | End-turn enchantment events are reordered by effect family (both models) |
| [NM-010](native-model-findings.md#nm-010--annihilation-and-fury-of-nature-bypass-lifeguard-in-native-el2-confirmed) | Annihilation and Fury of Nature bypass Lifeguard in native (EL2 confirmed) |
| [NM-011](native-model-findings.md#nm-011--hero-enchantments-lose-their-caster-breaking-ownership-sensitive-removal) | Hero enchantments lose their caster, breaking ownership-sensitive removal |
| [NM-012](native-model-findings.md#nm-012--unequal-copies-lose-their-stat-values-and-selection-identity-both-models) | Unequal copies lose their stat values and selection identity (both models) |
| [NM-013](native-model-findings.md#nm-013--discarding-an-uncharged-card-creates-room-in-an-exhausted-book-el2-model) | Discarding an uncharged card creates room in an exhausted book (EL2 model) |
| [NM-014](native-model-findings.md#nm-014--an-adventure-hands-rdcl-is-silently-omitted-from-the-native-action-list-el2-model) | An adventure hand's RDCL is silently omitted from the native action list (EL2 model) |
