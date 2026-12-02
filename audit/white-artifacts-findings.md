# White spells and artifacts audit

Source review covers the 107 edition/card records assigned to `white-artifacts` in [inventory.json](inventory.json). Per-card semantics and source addresses are recorded in [coverage/white-artifacts.json](coverage/white-artifacts.json). No gameplay implementation was changed.

Original paths below are relative to the supplied `etherlords` research directory, which contains `inspection` and `local/patch103`. EL2 final behavior is anchored to `local/patch103/gog_en/Etherlords2.exe` (1.03), not inferred from the older 1.01 oracle alone. Focused reproduction scripts, captured results and commands are preserved in [evidence/white-artifacts](evidence/white-artifacts/README.md). Large comparison corpora and read-only Ghidra exports remain in ignored scratch under `build/audit-full/white-artifacts/`. Evidence filenames below refer to that preserved evidence directory.

## WHITE-ARTIFACT-RETURNS — EL1 loses returned artifact spells

**Priority:** P2. **Scope:** EL1, artifact spells `ETAM DMRD WRBN LNRD RDIS WNPZ RDCM RDDF WNBL`, and returned artifact creature `RDKN`.

**Reproduce:** Give hero0 Eternal Enchantment (`ETEN`), use `DMRD`, and dispel that enchantment with Purify (`PRFY`). Use mastery level20 and RNG seed212 for the deterministic check. Original returns `DMRD` to hero0's hand and allows it to be cast as a zero-cost spell. Current removes the enchantment but gives no card. The same applies to the nine artifact enchantments above. For `ETAM`, use untargeted Cleanse (`CLSN`), since its NoTarget effect correctly prevents selective Purify. `WNBL` also has the separate removal defect below.

There is an independent reachable hand route without a mastery: summon `RDKN` using its artifact, then cast mass unsummon `GRUN`. Both versions return `RDKN` to hand. Original can cast it again as a 9/9 Knight; current refuses with `Spell is not available yet: RDKN`. Controls `WNMG` and `WNHR` return and recast correctly.

**Implementation:** [state.gd](../game/src/duel/state.gd) lines3166–3177 makes the ETEN roll/return conditional on a nonempty `ELCatalog.rule`. [catalog.gd](../game/src/duel/catalog.gd) lines529–543 only exposes `ARTIFACT_EFFECTS` to EL2, and EL1 has no equivalent hand rules for these cards. The missing rule also causes the `RDKN` refusal at state.gd:1201. Adding only the missing return would leave the returned artifact spells unusable.

**Original evidence:** EL1 artifact cast functions create proper enchantments retaining caster, spell code and cost0; generic dispel `0x00666480` performs ETEN return. Relevant casts in `inspection/ghidra/artifacts/Etherlords.exe/` are:

| Card | Original cast |
| --- | --- |
| ETAM | `005e7690.c` |
| DMRD | `005eb330.c` |
| WRBN | `005e8720.c` |
| LNRD | `005eba40.c` |
| RDIS | `005eaed0.c` |
| WNPZ | `005e9a90.c` |
| RDCM | `005ea880.c` |
| RDDF | `005ebdb0.c` |
| WNBL | `005e7d70.c` |

Native actual artifact use, actual dispel, returned hand and successful recast were executed for all nine. `PCDU` was checked as a negative control: its fixed effect survives Cleanse, so it has no ETEN return route. `RDKN` uses the ordinary original summon body `0x00654330` and actual `GRUN` returns its own code.

**Reproduction evidence:** `artifact_eten.py` / `artifact-eten-native.jsonl`, `return_paths.py` / `return-paths-native.jsonl`, and `focused.gd` / `focused-live.json`. Current live confirmed the missing hand card for all eight removable cases other than the independently broken `WNBL`, and confirmed `RDKN` return followed by refused recast.

## WHITE-WNBL-DISPEL — Scroll of Blessing bypasses enchantment removal and Plane dormancy

**Priority:** P2. **Scope:** Both editions, `WNBL`. Separate from DUEL-005, which covers expiry and GBLP preservation.

**Reproduce:** Use the `WNBL` artifact on a 2/2 Tick, making it 6/6, then cast Cleanse (`CLSN`). Both actions succeed. Original removes Bless and returns the Tick to 2/2. Current leaves it 6/6. Selective dispels likewise cannot choose the blessing; EL2 enchantment-copy/removal abilities cannot see it.

In EL2, use the artifact on a manifested `OUS1`, then Dissipate it. Original keeps the enchantment but suspends its coloured +4/+4 modifiers, returning the creature from 4/5 to 0/1 while in the Plane. Current keeps 4/5 in the Plane. This has the same root cause: the bonus is stored outside the enchantment system.

**Implementation:** [state.gd](../game/src/duel/state.gd) lines568–575 stores the bonus in `temporary`, outside the `enchantments` list used by `dispellable` (line933), `valid_enchantment_targets` (line1014), `_dispel` (line3166), and Pale enchantment abilities (lines2157–2225). The temporary-stat loop at line3066 also bypasses `_enchantment_active` and therefore Plane dormancy.

**Original evidence:** EL1 `inspection/ghidra/artifacts/Etherlords.exe/005e7d70.c` creates `BlessEnchantment@WandOfBless`, with apply `0x005e8000` and expiry `0x005e8400`. Final EL2 1.03 creates the same ordinary enchantment in `0x006ab0e0`, applies it in `0x006ab190`, removes its stat modifiers in `0x006ab450`, and expires it in `0x006ab5b0`. It stores cost0, caster and code `WNBL`; it is not fixed or exempt from dispel. Original selective Purify target enumeration includes it, and actual Cleanse removes it in both native editions. Final stat refresh `0x00718aa0` suppresses coloured modifiers in the Plane, including those installed by `0x006ab190`.

**Reproduction evidence:** `bless_cleanse.py` / `bless-cleanse-native.jsonl` returns 6/6→2/2 for both originals. `focused.gd` / `focused-live.json` returns 6/6→6/6 for both current live editions. `artifact-eten-native.jsonl` also records `WNBL` as an offered Purify target and its successful return/recast with ETEN. `bless_plane.py` / `bless-plane-native.jsonl` and `bless_plane.gd` / `bless-plane-live.json` record the 0/1 versus 4/5 Plane difference.

## WHITE-CRUEL-ETHER — Cruel Manifestation works while already in the Ether

**Priority:** P2. **Scope:** EL2 `AOUS`, `OUS1`, `OUS2`, `OUS3`; live duel and direct native-model ability resolver.

**Reproduce:** Have a bright, resting `OUS1` and another own creature, such as `STRT`. Use Cruel Manifestation on `STRT`. Repeat for `OUS2` and `OUS3`. Current accepts the command and kills `STRT` even though the Shifter is already in the Ether. Since manifestation has no rest/use payment, more own creatures can be sacrificed in the same aspect.

**Original:** Cruel Manifestation requires the Shifter to be in the Colourless Plane. A bright Shifter cannot use it, regardless of resting state.

**Implementation:** [state.gd](../game/src/duel/state.gd) lines2143–2144 checks a planar seal only when the Shifter is already in Plane, but omits the required Plane condition. The handler at line2229 directly kills the chosen creature and then performs a redundant manifestation. The native model's direct `pale_fits` Cruel branch also lacks the Plane check; its full move generator correctly omits this invalid move.

**Original evidence:** Final1.03 `OuterShifterAbility` cast `0x006fe620` explicitly rejects when `*(actor+4)+0x2c` is zero (lines32–35 of the read-only export). This is the Plane flag, also checked inversely by Dissipate `0x006fdca0` and by other manifestations. The target must then be another creature controlled by the same hero.

**Reproduction evidence:** `cruel.gd` / `cruel-live-model.json`. For each of `OUS1/2/3`, live reports `accepted=true`, sacrificed Rat absent; native direct move `[11,0,1,196608]` reports played1 and kills it; full native move generation reports `listed=false`, agreeing with the original restriction. This preserves the focused native-model agent's reproduction as a standalone check.

## WHITE-OST3-WARD-COST — Redeemer size includes ordinary casting taxes

**Priority:** P2. **Scope:** EL2 `OST3` / generated `OSJ3`, interacting with `LSWR` and `GSWR`.

**Reproduce:** Hero0 has the Redeemer trap `OST3` in play. With Lesser Sorcery Warding (`LSWR`) active, hero1 casts `ZAPP` at hero0. Both original and current pay 3 ether: the printed 1 plus the ward's 2. Original generates a 1/1 `OSJ3`; current generates a 3/3. With Greater Sorcery Warding (`GSWR`), both pay 2 but original again generates 1/1 while current generates 2/2. With no ward, both produce 1/1.

**Implementation:** [state.gd](../game/src/duel/state.gd) lines3482–3500 uses the full `paid` value as `OSJ3` base power/toughness. This includes ordinary casting taxes that the original excludes.

**Original evidence:** Final1.03 `0x0070e4f0` starts from the triggering spell's nonnegative printed cost, adds its X argument, then adds `state+0xac`. `0x0071dbe0` pays the normal modified casting cost before dispatch, and `0x0071e170` resets `state+0xac` immediately before invoking the spell body. That accumulator tracks extra payment inside the effect, not the normal modified cost. Consequently ordinary Warding taxes are absent from the token size. These final callbacks agree with the older native executable probe for the demonstrated cases.

**Reproduction evidence:** `trap_cost.py` / `trap-cost-native.jsonl` and `last_batch.gd` / `last-batch-live.json`. The three cases above executed actual trap and trigger spells; accepted commands and ether payments agree, token statistics differ only when a ward is active.

## WHITE-ASPECT-WARD-THORNS — Aspect Ward payment skips Mana Thorns

**Priority:** P2. **Scope:** EL2 `PRWR` with `MNTH`, in both directions of aspect change.

**Reproduce:** Have Aspect Ward on your hero and Mana Thorns in play, with 20 health and 30 ether. Manifest an `OUS1` through Cruel Manifestation, or use Dissipate from the bright aspect. Original pays 1 ether and loses 2 health: one for the ward itself and one for the spent ether under Mana Thorns. Current pays the same ether but loses only 1 health. Without Mana Thorns, both correctly lose 1.

**Implementation:** [state.gd](../game/src/duel/state.gd) lines880–885 directly subtracts `warded` ether and applies the ward damage. It bypasses `_spend_ether` (line687), where Mana Thorns and its mastery are processed.

**Original evidence:** Final1.03 aspect change `0x00750540` checks the controller's ward count and available ether, then for each copy calls ordinary ether payment `0x007542b0` for 1, followed by ordinary hero damage `0x00751b00` for 1. This applies to both entering and leaving the Plane. The native executable confirms the additional Mana Thorns hit.

**Reproduction evidence:** `ward_thorns.py` / `ward-thorns-native.jsonl` and `ward_thorns.gd` / `ward-thorns-live.json`, four cases covering both directions with and without Mana Thorns. Native ends at health18/mana29 with thorns; current at health19/mana29. All ability commands succeed.

## WHITE-BEACON-CONTROL — Beacon manifests creatures from the wrong army

**Priority:** P2. **Scope:** EL2 `PRGD` on a creature controlled by an active control enchantment.

**Reproduce:** Hero0 steals hero1's `OUS1` with `CHCM`; the creature also carries Beacon (`PRGD`). Have another Shifter in the Plane under each hero. Dissipate the stolen creature so it returns to its true owner, hero1. Hero1 then uses Cruel Manifestation on it. Both versions return the beacon holder to hero0 when it manifests. Original first manifests hero1's other Shifter; current instead manifests hero0's other Shifter.

**Implementation:** [state.gd](../game/src/duel/state.gd) lines898–904 calls `_settle_control` before iterating the beacon holder's army. That changes which army Beacon selects.

**Original evidence:** Final1.03 `0x00750540` captures the current controller before the aspect change. Its exit branch scans that controller's army for living Plane creatures of the same race and invokes their manifestation. Only afterward does it dispatch the aspect-change listeners, including control callback `0x006d3c90`, which selects the active controller through `0x00755680` and changes armies through `0x00755b20`.

**Reproduction evidence:** `beacon_control.py` / `beacon-control-native.jsonl` and `beacon_control.gd` / `beacon-control-live.json`. All actions use real spells and abilities. IDs5/6/7 are beacon holder, hero0 companion and hero1 companion. Before manifestation all are in Plane and holder5 belongs to hero1. Original final Plane flags are `{5:false,6:true,7:false}`; current flags are `{5:false,6:false,7:true}`. Holder5 ends under hero0 in both.

## WHITE-CUTTER-RETURN — Recontrol returns Cutters without summoning sickness

**Priority:** P2. **Scope:** EL2 `CTMN`, `SWMN`, `RZMN`, after removal of `CHCM` or another control enchantment.

**Reproduce:** Steal an opposing Cutter with Recontrol (`CHCM`), then let its original owner remove Recontrol with Purify (`PRFY`) during that owner's attack phase. Original returns it with summoning sickness and refuses an immediate attack. Current returns it ready and allows the attack. All three Cutter cards reproduce this; an ordinary `TIWR` control correctly returns sick and cannot attack in both versions.

**Implementation:** [state.gd](../game/src/duel/state.gd) line972 explicitly exempts `RZMN`, `CTMN`, `SWMN` from sickness when returning to their origin. [combat_brain.gd](../game/src/duel/combat_brain.gd) line1820 gives the native model the same exemption through its packed flags. These creatures lack the actual `NSS` exemption.

**Original evidence:** Final1.03 control-transfer helper `0x00755b20` checks only computed stat `+0x50` (`NSS`). When absent, it invokes status change `0x00733d10` with sickness set to1. There is no card-code exception. Final creature data gives all three Cutters `NoUntap, Disenchant`, not `NSS`. The 1.03 change note describes a visual standing-state bug while the returned creature had summoning sickness; it does not remove that sickness. The older original executor's actual transfer/removal agrees with the final helper.

**Reproduction evidence:** `control_return.py` / `control-return-native.jsonl` and `control_return.gd` / `control-return-live.json`. All four native return cases have `sick=1`, computed `NSS=0`, and refuse the attack; current has `sick=false` and accepts the attack for the three Cutters. The Tick remains sick and refuses the attack. The live result also records the Steam table flags. This is a shared control rule, recorded here from the control/Plane review and cross-referenced by the card owners.

## WHITE-PALE-WARP-ORDER — Pale Warp chooses by remaining health

**Priority:** P2. **Scope:** EL2 `PLWP`, in the live duel and native model.

**Reproduce:** Put a bright, healthy 1/2 `OUS2` and a bright 3/4 `OUD1` into play. Enchant the Devourer with Bloodlessness (`RIOT`) and hit it with three `ZAPP` spells, leaving it with 3 damage. Have `PLWP` on the next hero and end the turn. Bloodlessness retains the damage. Original chooses the Shifter because its full toughness is2, less than the Devourer's4; the Shifter dissipates. Current chooses the Devourer because its remaining health is1, less than the Shifter's2; the Devourer dissipates instead.

**Implementation:** [state.gd](../game/src/duel/state.gd) line3469 and [el_duel_brain.c](../game/native/el_duel_brain.c) lines3812–3820 compare `toughness - damage`. They should compare full current toughness, retaining the existing object-ID tie break.

**Original evidence:** Final1.03 turn-start body `0x00721380`, selection at `0x00721d88`, compares `*(creature+0x3c)+4` directly and then object ID. It considers Pale creatures across both armies and does not subtract creature damage. `PLWP` cast/apply/detach are `0x0070c960`, `0x0070cae0`, `0x0070cc90`.

**Reproduction evidence:** `pale_warp.py` / `pale-warp-native.jsonl` and `pale_warp.gd` / `pale-warp-live.json`. Actual original spells, manifestations and `NextPhase` produce Plane flags `{weak:true,strong:false}`; current successful casts and `end_phase()` produce `{weak:false,strong:true}`. The final1.03 comparison agrees with the original executable probe.

## Shared control and Plane checks

The requested shared review covered [state.gd](../game/src/duel/state.gd) lines786–1015: true ownership versus controller, army transfer, retained army auras, newest control selection, full-army removal restrictions, summoning sickness, aspect entry/exit guards, combat withdrawal and coloured enchantment dormancy. Final1.03 references are `0x006d3a40` (control attach), `0x006d3c10` (detach), `0x006d3c90` (aspect listener), `0x006d3cf0` (removal capacity), `0x00755680` (effective controller), `0x00755b20` (army transfer), `0x00735d90` (controller change), `0x00735ef0` (true-owner change), `0x006d3dd0` (Gift), `0x00750540` / `0x00750b80` (aspect change and state checks), `0x007559b0` (combat withdrawal) and `0x00718aa0` (stat refresh).

Reviewed matching controls include latest active control while bright, true owner while in Plane, refusal to move into an army of10, retained old-army aura modifiers after transfer, Gift changing both controller and true ownership, withdrawal from attack/block assignments on aspect/control changes, and rejection of unaffordable or locked aspect exchanges. Confirmed differences are recorded above as Beacon controller order, Aspect Ward payment, Cutter sickness and Blessing dormancy. Shared DUEL-017 separately records turn-start Regeneration before an Aspect Ward exit; DUEL-016 covers script funding under casting wards. These shared results are cross-referenced in the card ledger.

## Checked differences and controls

- EL2 `QKFX` removal uses direct kill in final1.03 (`0x006b2a20`→`0x007513e0`). The older1.01 Lifeguard survival is obsolete. DUEL-008 correctly identifies the current **live** survival as the defect; this ledger references it on `LFGR`.
- The401 valid Pale/artifact-creature ability replays differed only in final1.03 OUE2/OUE3 costs and the obsolete old-MNVR-enchantment fixture. Final1.03 costs are1+printed for Weave and2+printed for Transpose; current matches. `MNVR` is now a cost1sorcery, so its old cost7enchantment fixture is not a reachable final state.
- Nine further native/live cases created `OSJ1/2/3` through real trap triggers and checked Cryptic Manifestation, Last Service and Dissipate. They agree, including the already-used Dissipate rejection on `OSJ1`. Its printed size is 3/3 in both tables. These replace the old corpus's 36 invalid cheat-summoned zero-health `OSJ2/3` fixtures.
- The baseline1088 artifact/spell cases were compared with source. Direct native executor calls bypassing defence UI gating, stolen-fixture retained auras, original graveyard object-ID gaps, and final1.03 data changes were separated from effect differences.
- Transfer Aspects (`OEXC`) does not produce a defect in the tested failure cases. Actual original command validation rejects locked second targets, insufficient combined Aspect Ward ether and a global seal without payment, used flag or aspect changes, matching current prevalidation. Reading only the inner ability callback would have suggested a false partial-failure finding.
- Original `BLNK`, `EHUN`, `EKON`, `EMAG` cast bodies return0. Actual artifact summons produce `WNHR`, `RDKN`, `WNMG`, so their returned-hand routes were checked separately. Inactive `Use=-` White registry entries have no original producer and no reachable duel effect.
- ARTF artifact-charge preservation remains the documented tooltip-aligned intentional difference from original unconditional charge spending. It is not counted as a new effect defect.
