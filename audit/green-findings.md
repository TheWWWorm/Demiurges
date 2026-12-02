# Green card audit findings

## GREEN-HEAL-ORDER — EL1 Healing pays X before healing

Original EL1 `Healing::Cast` at `inspection/ghidra/duel/Etherlords.exe/0061dd80.c` (also exported to `build/audit-full/green/decel1/Etherlords.exe/0061dd80.c`) first adds X health through `00665bc0`, then calls the ether payment/reaction routine `00669780`. The live implementation at `game/src/duel/state.gd:1506` calls `_spend_ether(side, extra_ether)` first. Since `_hurt_hero` clamps health to zero, this changes health, even when the native hero never dies.

Reproduction: EL1 hero has 5 health, 30 ether, Mana Thorns (`MNTH`) and casts Healing (`HEAL`) with X=10. Native: printed cost 1 lowers health to 4, healing raises it to 14, X-payment lowers it to **4**; ether ends at 19. Current: health is **10**, ether 19. This is separate from the shared missing death latch: the native ordering keeps the hero alive throughout. See `audit/evidence/green/edges_native.py`, `edges_native.jsonl`, and `edges_live.gd`. Final EL2 Healing uses a different, fixed half-maximum effect and is not affected.

## GREEN-MOBE-AURA — Mother Bee death effect uses the wrong owner and omits later arrivals

In both originals, Mother Bee's living enchantment captures the summoning hero. Its death callback creates a separate global `MotherBeeDeathEnchantment` retaining that hero. The death aura gives Berserk to that hero's Bees, including later arrivals, until the end of that hero's turn. The current implementation at `game/src/duel/state.gd:4465–4475` instead gives individual temporary effects only to Bees currently present and controlled by the dying Mother's current controller.

Original source: EL1 Mother Bee cast `00614ea0`, death `00615710`, death-aura arrival `006157c0`, expiry `00615ad0`. Final EL2 1.03 cast `006d91b0`, death `006d9a60`, arrival `006d9b10`, expiry `006d9e30` (exports in `build/audit-full/green/dec103`). In the death callbacks, `[8]` of the new aura is assigned the saved hero at old-enchantment offset `0x24`; arrival tests Bee race and creature owner against this saved hero, then adds stat `0x11` (Berserk). Expiry compares the active hero to this saved hero.

Reproduction A: each hero has a Bee; hero 1 summons Mother Bee, hero 0 steals it using Charm (`CHCM`), then kills it using Twister. Both native editions give Berserk to **hero 1's Bee**, not hero 0's; current gives Berserk to **hero 0's Bee**, not hero 1's. This changes which army must attack and the effect's expiry turn.

Reproduction B: kill an unstolen Mother Bee, then add another Bee for her summoning hero before expiry. Both native editions give Berserk to existing and newly arriving Bees; current gives it only to existing Bees. Native probes use the ordinary summon path; the live probe also confirms a normal hand-cast Bee lacks the flag. See `audit/evidence/green/edges_native.py`, `edges_native.jsonl`, and `edges_live.gd`.

Reproduction C: own Mother Bee and Bee Warrior receive Endurance of Wood; put Weakness on the Mother, cast Suffocating Gas and end the turn with zero ether. Gas kills the Mother but the Bee survives. Both originals dispatch the newly created death aura during that same turn end and remove its Berserk. Current `_turn_enchantments` at `state.gd:3300` snapshots its callback list before Gas fires, so the newly added frenzy remains through the following turn. Final turn controller `00724700:118–159` repeatedly selects an unvisited listener from the current global list; Mother death-aura expiry is `006d9e30`. See `audit/evidence/green/edges7_native.py`, `edges7_native.jsonl`, `edges7_live.gd`, and `edges7_live.jsonl` in the focused evidence directory.

## GREEN-SPLK-ORDER — Spiritual Lock pays before its sacrifice and channel gain

In both originals, Spiritual Lock's ability kills the selected creature (unless GSLO mastery saves it), grants channels, then pays ether. The live generic hero ability path pays at `game/src/duel/state.gd:2507` before the `spirit_lock` branch at `2557–2560`. This can resolve Mana Thorns before Spiritual Web's healing and changes health even when the original hero survives throughout.

Reproduction: three Spiritual Webs and a friendly Tick are present. EL1: hero starts at 3 health/30 ether with five Mana Thorns, then uses Spiritual Lock. Native ends at **1 health**, 29 ether and four channels; live ends at **3 health**, same ether/channels. EL2: start at 5 health/30 ether with three Mana Thorns; native ends at **2 health**, 28 ether/five channels; live ends at **3 health**. Source EL1 `0061d050`; final EL2 1.03 `006e0fc0`, notably the sacrifice before label `LAB_006e1167`, channel update `0074f540`, then ether payment `007542b0`. See `audit/evidence/green/splk_native.py`, `splk_native.jsonl`, `edges2_live.gd`, `edges2_live.jsonl`.

## GREEN-FTDS-CONTROL — EL1 Fatal Disease follows the wrong army after control changes

EL1 Fatal Disease attaches its NoRegen modifier to creatures opposing the caster when they arrive or when the enchantment is cast. That modifier remains attached when control changes. Current `recovery_blocked` at `game/src/duel/state.gd:733–738`, used by the lethal damage path at `4196`, instead determines regeneration denial from the creature's current controller. This both permits forbidden regeneration and forbids allowed regeneration after Charm.

Reproduction: hero 0 casts Fatal Disease. A hero 0 Treant Sapling (`TNSA`, 1/1 Regeneration(1)) is stolen by hero 1 using Charm and hit by Zap (`ZAPP`). Native: it **survives**, paying one ether to regenerate. Current: it **dies**. Reverse the Sapling's original sides (starts under hero 1, hero 0 steals it): native **dies**, current **survives**. Both cases use ordinary casts and ample ether. Source EL1 `00622790` tests current owner only when attaching stat `0x12`; `00622930` removes only this enchantment's modifiers. See `audit/evidence/green/ftds_native.py`, `ftds_native.jsonl`, `edges2_live.gd`, `edges2_live.jsonl`. EL2 Fatal Disease covers both sides and does not have this control-direction issue.

## GREEN-TWST-SURVIVOR — Twister ignores buffs retained by a Lifeguard survivor

Twister reads the target's power after its lethal hit in the original. If Lifeguard prevents that hit, the still-living target retains its enchantments, and its full current power damages the attacking hero. Current `game/src/duel/state.gd:1686–1690` precomputes `_bare_stats(target).x`, stripping the target's own bonuses even when the target survives.

Reproduction (EL2): hero has 20 health; a Tick Warrior receives Lesser Strength (`LSST`) and Lifeguard (`LFGR`), then Twister. Native: creature survives as 3/3, Lifeguard is consumed, hero ends at **17 health**. Live: same surviving 3/3, but hero ends at **18**. Final 1.03 source `006ea2f0` calls `00752b30(target,1000000,...)` before reading `**(target+0x3c)` and passing it to hero damage `00751b00`. Normal deaths of racial aura sources were also tested and match; this finding concerns surviving buffed targets. See `audit/evidence/green/twister_native.py`, `twister_native.jsonl`, `edges3_live.gd`, `edges3_live.jsonl`.

## GREEN-CAFG-SELF — Carnivorous Fingus skips its self-targeted damage

Carnivorous Fingus may legally target itself. Both originals deal its current power as normal creature damage before attempting GFNR preservation and killing the Fingus. Current `game/src/duel/state.gd:2601–2614` explicitly skips `_damage` when `target == id`. This suppresses Pain Link damage and other damage reactions. Original EL1 active callback: `00615d50`; final1.03: `006da0c0`.

Reproduction (both editions): Carnivorous Fingus receives Bless (`BLSS`, making it 4/10) and Pain Link (`PALN`), then uses spores on itself. Native: the Fingus dies and its hero loses **4 health** (20→16). Live: the Fingus dies but the hero remains at **20**. Final 1.03 ability callback `006da0c0` reads the current power and calls `00752b30` for any creature target, including itself, before GFNR/source destruction. See `audit/evidence/green/cafg_native.py`, `cafg_native.jsonl`, `edges4_live.gd`, `edges4_live.jsonl`.

## GREEN-PLANE-GUARD — Plane immunity incorrectly preserves Lifeguard

Final EL2's noncombat damage helper `00752b30` reduces damage to zero for a creature in the Colourless Plane, then still consumes Lifeguard. Current `game/src/duel/state.gd:4165` returns immediately for a Plane creature, before the Lifeguard check at `4172`. Global effects which visit Plane creatures therefore preserve a guard the original consumes.

Reproduction (EL2): manifest Pale Warlock (`OUS1`) with its Cruel ability, cast Lifeguard on it, dissipate it, then cast Fury of Nature (`FRNT`). Native: Warlock survives in the Plane, but **Lifeguard is gone**. Current: same survivor **retains Lifeguard**. Final1.03 `006e9a30` visits both armies and calls `00752b30` without filtering Plane creatures; `00752b30` performs the Plane check before, but without bypassing, its Lifeguard removal. See `audit/evidence/green/plane_guard_native.py`, `plane_guard_native.jsonl`, `edges5_live.gd`, `edges5_live.jsonl`. This is separate from DUEL010, where the guard is consumed but later combat effects incorrectly continue.

## GREEN-FTDS-ROLL — Fatal Disease consumes a forbidden regeneration roll

Both originals test the target's NoRegen modifier before checking Rat or Fingus regeneration mastery. Final1.03 `00718290` returns −1 immediately when effective stat18 is positive; EL1 `0063f6d0–0063f7c2` has the same early return. Current `state.gd:4190–4196` rolls RRTR/GFNR first and checks Fatal Disease through `recovery_blocked` only afterwards. This changes the shared random sequence and subsequent ability results, although the disease still prevents the immediate regeneration.

Reproduction (both editions): hero 0 has level 20 GFNR, no luck/suppression, two Spore Finguses, and the opponent has Fatal Disease. The first Fingus already has one damage. Set battle RNG to 8, then Zap it. It dies in both versions. Native keeps RNG 8; live advances it to 4243115. Use the second Fingus's spores on the opposing hero. Original GFNR's next three rolls all succeed, so the source **survives**; current's shifted sequence includes a failure, so it **dies**. See `audit/evidence/green/ftds_rng_native.py`, `ftds_rng_native.jsonl`, `edges6_live.gd`, and `edges6_live.jsonl` in the focused evidence directory. RRTR uses the same affected branch; the demonstrated outcome is GFNR.

## Validation scope

All 146 Green non-artifact edition/card rows were compared with original callbacks and current implementation in `audit/coverage/green.json`. Source review includes final EL2 1.03, not just the old oracle executable. Green specialisation hooks and shared summon, combat, regeneration and damage paths were reviewed separately from basic cast parity.

The focused native runs execute EL1 and original EL2 1.01 code; final1.03 source anchors above independently confirm the reported EL2 behavior. Retained authored repros and small results are in `audit/evidence/green/`; its README documents invocation and source dependencies. The live probes run installed profiles through Godot and public commands. No gameplay implementation has been changed.

Broader Green baseline comparisons: direct casts 3,786/3,786; creature abilities 2,350/2,350; hero abilities 940/940; specialised casts 17,394/17,394; skirmish 1,620/1,620; aura combat 2,294/2,294. Duration/reply-duration comparisons had 86/90 old-version Mana Vortex differences; spell-pair comparisons had 40 explained Mana Vortex, Data Attraction or Water Link target-selection differences. Specialised combat matched 8,867/8,868: the exception was a second EL2 Revival, intentionally prevented by final1.03's one-use latch. These are comparison counts, not a proof of every possible combination. Full baseline corpora remain ignored under `build/audit-full/green/`.
