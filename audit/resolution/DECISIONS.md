# Approved duel rules

**The user approved all 18 recommendations on 2026-12-02. The changes are installed and fresh integration validation has passed.** The [approval ledger](approval.json) records the selected rules under `2026-12-02-approved-duel-rules`. The matching [validation record](validation.json) certifies the current integrated checks and installed source/binary fingerprints separately from the rules approval.

The completed dispositions are **68 fixed and 10 approved retained among the original 78 findings**, plus **three additional fixed follow-ups**. No rule decision remains deferred. Two formerly partial findings combine an accepted correction with an explicitly adopted existing component, and are therefore fully resolved.

[The semantic review](semantics.json) retains its original recommendations, reasons and components alongside later resolution metadata. [The previous decision document](history/2026-12-02-before-user-approval/DECISIONS.md), [prior validation](history/2026-12-02-before-user-approval/validation.json), and [archive hashes](history/2026-12-02-before-user-approval/archive-manifest.json) preserve the earlier state. Those earlier totals do not validate this approval round. Fresh combined checks in [integration validation](validation.json) use the matching approval ID: 3,917 focused assertions, 21,939 native coverage comparisons with zero differences, 15,056 save/copy continuations, 173 solved puzzle references, and 350 legal refutation prefixes. The frozen implementation files and protected user/progress files were unchanged during validation.

## Approved changes

### DUEL-005 — Scroll of Blessing (WNBL) and Prolonged Blessing (GBLP)

Scroll of Blessing uses the enchantment caster's Prolonged Blessing mastery for preservation. The original rolls the ending hero's mastery, contrary to the mastery text referring to Bless cast by the specializing hero. Its ordinary dispel, Plane dormancy, and existing expiry timing remain covered by the separate structural correction.

[Source and reproduction](../README.md#duel-005-scroll-of-blessing-ignores-preservation-mastery), [white record](white.json).

### WHITE-BEACON-CONTROL — Beacon (PRGD)

Beacon manifests matching creatures of its holder's race across both armies. The unrestricted race wording replaces both the original pre-control-change army selection and the remake's prior post-control-change army selection.

[Source and reproduction](../white-artifacts-findings.md#white-beacon-control--beacon-manifests-creatures-from-the-wrong-army), [white record](white.json).

### DUEL-011 — Ethereal Resonance (ETCH), Feedback (FDBK), and Reflection (LNRD)

Ethereal Resonance reacts only to damage actually suffered by its hero; Feedback or Reflection redirecting the hit leaves no local damage for Resonance to mirror. A fully prevented hit also gives Resonance nothing to mirror. This completes the earlier redirection/mastery-order correction and replaces the prior special preservation of the combined Feedback-plus-Resonance order. Matching barrier/Lifeguard ordering in the native model is part of this implementation, not another rules choice.

[Source and reproduction](../shared-findings.md#duel-011-hero-protection-masteries-run-before-redirection-and-reflection), [combat record](combat.json).

### CAST-FLIC-TARGET-LOSS — Flicker (FLIC) target loss during payment — additional follow-up outside the original 78

If payment removed Flicker's selected enchantment, keep the card and base payment spent, skip removal and its surcharge, and finish normal post-cast reactions. Both original commands crash after payment removes the selected enchantment, and final EL2 1.03 retains the unchecked lookup. This is an approved recovery rule rather than a copied successful original result. A surviving-target control still pays the normal removal surcharge.

[Original results and controls](evidence/casting/flic-lifetime-original.json), [original probe](evidence/casting/flic_lifetime_native.py), [casting record](casting.json).

### CAST-GIFT-TARGET-LOSS — Gift (GIFT) target loss during payment — additional follow-up outside the original 78

If payment removed Gift's creature, keep the card and base payment spent, skip transfer, and finish normal post-cast reactions. Original EL2 also faults, and its final callback lacks a dying-target guard. A surviving target still transfers normally.

[Original results and controls](evidence/casting/extra-targets-original.json), [original probe](evidence/casting/extra_targets_native.py), [casting record](casting.json).

### CAST-OCLV-TARGET-LOSS — Outer Cleave (OCLV) target loss during payment — additional follow-up outside the original 78

If payment killed Outer Cleave's creature, keep the card and base payment spent, skip the return and any hand/grave duplication, and finish normal post-cast reactions. The original returns a card after the creature has died, leaving it in both hand and graveyard. That duplication is not adopted; a surviving target keeps ordinary return-to-hand behavior.

[Original results and controls](evidence/casting/extra-targets-original.json), [original probe](evidence/casting/extra_targets_native.py), [casting record](casting.json).

Oblivion's safe dying-target guard remains part of the existing DUEL-002 correction, not a fourth follow-up.

## Approved existing behavior

These twelve choices are adopted rules, not unresolved defects. Ten resolve whole findings as **approved retained**. Water Link and Mother Bee resolve retained components of findings whose other components were already fixed.

| Finding and effect | Approved rule and original conflict | Evidence |
| --- | --- | --- |
| **DUEL-001 — Quick Fix (QKFX)** | Unsummon returns the creature card only; Quick Fix returns only under its destruction trigger. The originals also return the enchantment on unsummon, although its descriptions require destruction. | [Source and reproduction](../README.md#duel-001-quick-fix-disappears-on-unsummon), [lifecycle record](lifecycle.json) |
| **DUEL-015 — Spell Translocation (CEXC)** | Spell Translocation may trigger after any successful legal spell cast, including defence. The original attack-only gate conflicts with the each/any-spell wording. | [Source and reproduction](../shared-findings.md#duel-015-elixir-specialization-draws-during-defence), [casting record](casting.json) |
| **RED-ORSH-STASIS — Orc Ritual (ORSH) under Stasis (STSI)** | Orc Ritual pays its stated ether-channel cost even under Stasis. The original combined resource setter accidentally preserves the channel under Stasis; the stated ability cost is unambiguous. | [Source and reproduction](../red-findings.md#red-orsh-stasis--orc-shaman-consumes-a-channel-that-stasis-preserves), [casting record](casting.json) |
| **GREEN-FTDS-CONTROL — Fatal Disease (FTDS), EL1** | EL1 Fatal Disease follows the current enemy controller relationship after control changes. The original retains old army membership after control transfer, potentially affecting now-friendly creatures. | [Source and reproduction](../green-findings.md#green-ftds-control--el1-fatal-disease-follows-the-wrong-army-after-control-changes), [lifecycle record](lifecycle.json) |
| **GREEN-PLANE-GUARD — Lifeguard (LFGR) in the Colourless Plane** | An ordinary bright-magic hit ignored by Plane immunity leaves dormant Lifeguard intact. The original consumes the coloured guard despite the Plane immunity and dormant enchantment rules. | [Source and reproduction](../green-findings.md#green-plane-guard--plane-immunity-incorrectly-preserves-lifeguard), [combat record](combat.json) |
| **BLACK-JRRG-GRAVE-ORDER — Juryrig/Reanimate (JRRG), EL1** | EL1 Juryrig returns the newest, last creature in the graveyard. Original EL1 returns the oldest creature, contrary to its description and EL2's behavior. | [Source and reproduction](../black-findings.md#black-jrrg-grave-order--juryrig-returns-the-wrong-creature-in-el1), [casting record](casting.json) |
| **BLACK-ENFL-RETREAT — Enfeeblement (ENFL), EL1** | An Enfeebled resting attacker cannot obtain a free recall-and-wake. The original free recall-and-wake bypasses the stated three-ether ability. No separate recall-without-waking rule is introduced. | [Source and reproduction](../black-findings.md#black-enfl-retreat--an-enfeebled-attacker-cannot-retreat-in-el1), [combat record](combat.json) |
| **BLACK-FOREST-WITHDRAW — Dense, Dark and Ancient Forest (DNFR, DRFR, ANFR)** | A declared attacker is withdrawn when its power falls to or below an active forest threshold. The original withdraws weak attackers when the forest arrives but misses later power changes. | [Source and reproduction](../black-findings.md#black-forest-withdraw--power-loss-incorrectly-cancels-an-already-declared-attack), [combat record](combat.json) |
| **WHITE-OST3-WARD-COST — Pale Redeemer (OST3)** | Pale Redeemer size includes ordinary wards in the actual ether cost paid for the triggering sorcery. The text supports full cost: Zap costing three under Lesser Sorcery Ward creates a 3/3, rather than the original 1/1. | [Source and reproduction](../white-artifacts-findings.md#white-ost3-ward-cost--redeemer-size-includes-ordinary-casting-taxes), [white record](white.json) |
| **BLUE-009 — Purify (PRFY) and Lesser Disenchant (CLNP)** | Purify and Lesser Disenchant use normal Pale dissipation after lethal buff removal. The original direct-kill exception for these two spells conflicts with the other dispels and has no descriptive exception. | [Source and reproduction](../blue-findings.md#blue-009--purification-and-disenchant-spare-a-pale-creature-they-should-kill), [lifecycle record](lifecycle.json) |
| **BLUE-006 — Water Link (WTLK) and Enhanced Water Link (UWLS), retained EL1 component** | EL1 Water Link keeps the visible pre-death stat pair, independent of listener order; the accepted EL2 base-stat correction remains fixed. Original EL1 healing depends on listener order. Shell Skin before Water Link heals 20→22; reversing them heals 20→26. With the mastery, Strong Attack before Water Link heals 20→24; reversing them heals 20→25. The order-dependent rule is not adopted. | [Source and reproduction](../blue-findings.md#blue-006--water-link-healing-includes-modifiers-the-original-excludes), [lifecycle record](lifecycle.json), [four original order controls](evidence/water-link-order.json) |
| **GREEN-MOBE-AURA — Mother Bee, retained ownership/expiry components** | Mother Bee uses her current controller at death; existing recipients retain the grant through control changes, and a frenzy created during end-phase dispatch survives that dispatch. The accepted future-arrival support remains fixed. The original former-owner and immediate same-end expiry quirks are not adopted. The earlier friendly wording correction is not independent authority. | [Source and reproduction](../green-findings.md#green-mobe-aura--mother-bee-death-effect-uses-the-wrong-owner-and-omits-later-arrivals), [lifecycle record](lifecycle.json) |

Independent descriptions came from raw EL1 Russian and EL2 English 1.01 text, with final-version evidence checked for changed effects. The remake's own text corrections were not treated as independent authority. Approval chooses the listed behavior without erasing contradictory original results.
