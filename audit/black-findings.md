# Black effects findings

Focused authored probes and small results are preserved in [audit/evidence/black](evidence/black/README.md). Original game code/assets and large sweep corpora remain outside this audit directory.

## BLACK-TPLF-ENBR — Tap Life heals for prevented damage (EL2)

**Priority:** P2. **Affected implementations:** live duel and native AI model.

Give the caster 10 health and at least 7 ether. Give the opposing hero 20 health and Energy Barrier (`ENBR`). Cast Tap Life (`TPLF`) with X = 5.

- Original: the barrier reduces the hit to 2; health becomes **12 / 18**.
- Current: the same hit deals 2, but the caster gains 5; health becomes **15 / 18**.
- A target with only 1 health is a control: both engines heal 1. This is specifically the prevention calculation, not the overkill cap.

`game/src/duel/state.gd:1487` tests whether `_damage()` returned a positive amount, then heals by `mini(extra_ether, before)`. It discards the damage amount returned by `_damage()`. `game/native/el_duel_brain.c:5099` has the equivalent calculation in `EFF_DRAIN_LIFE` (also independently checked by the native-model auditor).

The final **EL2 1.03** TapLife callback at **0x006b5530**, exported to `build/audit-full/black/decomp103/006b5530.c`, calls hero damage **0x00751b00**, stores its result in `iVar4`, and adds exactly `iVar4` to the caster's health when positive (lines 57–63). The older 1.01 callback **0x005d12a5** uses the same damage-return calculation. Therefore this is not a 1.01/1.03 balance difference.

Proof files: `audit/evidence/black/targeted_native.py` and `targeted-native.json` (bounded execution of original 1.01), `targeted_live.gd` and `targeted-live.json` (mounted current EL2, Godot 4.7.2), plus the final 1.03 decompilation above. All proof files are audit scratch; no gameplay code was changed.

## BLACK-JRRG-GRAVE-ORDER — Juryrig returns the wrong creature in EL1

**Priority:** P2. **Affected implementations:** live duel and native AI model.

Kill a Giant Bat (`GBAT`), then a Tick (`TIWR`), putting the graveyard in that order. Cast Juryrig (`JRRG`), which takes no target in either edition.

- Original EL1 returns **GBAT**, the oldest card, and leaves **TIWR** in the graveyard.
- Current EL1 returns **TIWR**, the newest card, and leaves **GBAT**.
- Reversing the deaths reverses which card the original and current implementations choose, ruling out card-type filtering. Original EL2 and current EL2 both return the newest card.

`game/src/duel/state.gd:1578` uses `hero.grave.pop_back()` for both editions. The native AI mirrors this at `game/native/el_duel_brain.c:5577`, `EFF_REVIVE`, calling `unbury(s, side, s->known[side] - 1)` without an edition branch. Original EL1 **0x005edde0**, `inspection/ghidra/starter/Etherlords.exe/005edde0.c:39`, reads the front node of the hero's graveyard list and removes index **0** through **0x006658f0**. Final EL2 1.03 **0x006b18a0** deliberately reads the back node and removes `size - 1`; this is an edition difference that the current code loses.

Proof files: `audit/evidence/black/focused_native.py`, `focused-native.json`, `focused_live.gd`, and `focused-live.json`, cases `JRRG`. The native test kills two ordinary creatures using the original `BRRD` command, then executes original `JRRG` with its verified empty target vector. Both grave contents and returned hand codes are recorded.

## Corroboration of shared findings

- **DUEL013 / Fighter mastery:** `BFGL` with `FMFI` or `MLFI` attacking a hero with 1 health heals the attacker from 20 to **21** in both originals. Current heals to **26** or **28**, respectively (`state.gd:4116`). `focused-native.json` and `focused-live.json` contain all four edition/card comparisons. This is the shared mastery overkill issue, not a separate finding.
- **DUEL010 / Lifeguard secondary effects, final 1.03:** `build/audit-full/shared/dec103/0071d190.c:64` identifies a `LifeguardCreatureEnchantment`, removes it, and returns zero damage. `black/decomp103/007278a0.c:47` stores that result. The combat controller **0x007224e0** (lines 748–759 and 801–812) calls **0x00727a10** and **0x00727d20** only for positive resulting damage. These callbacks contain Disenchant and the Mechos poison marker. The final patch therefore preserves the original guard that the current `state.gd:4072`–4076 bypasses for creature hits.
- **DUEL010 / Velos also count a prevented hit:** summon an awake `SMVL` or `BGVL`, give it `LFGR`, then attack into a `STAB` blocker. The Velos' first strike leaves Steel Abomination alive; its retaliation consumes Lifeguard. The original then kills the Velos at its own turn end because it took no combat damage. Current retains it because `state.gd:4050` sets `hit = true` before damage prevention. Both cards were reproduced (`focused-native.json` / `focused-live.json`, `LFGR Velos`). Final 1.03 sets variable 8 only inside the positive-damage callback **0x00727a10:37**; turn cleanup **0x00724700:54** kills an unsick Velos whose variable 8 is zero. Native AI likewise sets `F_HIT` after spending a guard (`el_duel_brain.c:3011`), so both implementations are affected.

## BLACK-ENFL-RETREAT — An enfeebled attacker cannot retreat in EL1

**Priority:** P2. **Affected implementation:** live duel.

Declare an awake Tick (`TIWR`) as an attacker, then cast Enfeeblement (`ENFL`) on it during the same attack phase. EL1 leaves the rested creature assigned to attack. In the original, the public `CommandRetreat` succeeds, removes that assignment, and wakes the Tick. Current `toggle_attack(2)` fails with **"This creature cannot attack now."**; it remains resting and assigned.

Current `game/src/duel/state.gd:2005` calls `can_attack()` before distinguishing an existing attack from a new declaration. That predicate requires readiness, so retreat is incorrectly held to declaration requirements. Original EL1 retreat **0x00645260** (`build/audit-full/black/decomp1-shared/00645260.c:108`) checks existing assignment, same-race guard dependencies and Berserk, then withdraws through **0x00666010** and clears rest through **0x00665dc0**. There is no readiness rejection. Final EL2 **0x0071fcc0** has the equivalent retreat structure, although EL2 Enfeeblement itself already withdraws the target and therefore does not reproduce this EL1 route.

Proof: `audit/evidence/black/timing_native.py`, `timing-native.json`, `timing_live.gd`, `timing-live.json`, four `retreat` cases. The native command vtables were read from RTTI (`commands-el1.json`, `commands-el2.json`). The ordinary awake-retreat control succeeds in both implementations; the EL2 ENFL control is already unassigned and both reject another retreat. The preserved live script was rerun from `audit/evidence/black` and completed all 16 timing cases cleanly.

## BLACK-FATALISM-ENBR — Energy Barrier and the Plane incorrectly save an unhurt Velos in EL2

**Priority:** P2. **Affected implementations:** live duel and native AI model (Energy Barrier case dynamically confirmed by its separate auditor).

An awake Small Velos (`SMVL`) or Big Velos (`BGVL`) takes no damage during its owner's turn. Attach Energy Barrier (`ENBR`) and end that turn without attacking. The original kills it through Fatalism and places its card in the graveyard. Current leaves it alive: `_first_turn_end()` at `state.gd:3279` deals only ordinary damage equal to toughness, which Energy Barrier reduces by three.

Final EL2 1.03 turn cleanup **0x00724700:54** explicitly calls creature damage **0x00752b30** with damage **1,000,000**. That damage routine skips Energy Barrier when the input is at least 1,000,000 (line 47), then converts the sentinel into the target's remaining toughness (line 159). The final source is `etherlords/local/patch103/ghidra/dec103b/Etherlords2.exe/00752b30.c`; the caller is exported at `build/audit-full/black/decomp103/00724700.c`. This special lethal-damage route does **not** disable all protections: Self Repair regenerates both Velos for one ether, and Lifeguard is consumed to spare them. Those controls match current and are not part of this finding.

There is a second legal consequence of this ordinary-damage route. Use Transfer Aspects (`OEXC`) to exchange a Small Fingus (`SMFX`) in the Colourless Plane with an awake bright `SMVL` or `BGVL`, then end the Velos owner's turn. Both original Velos die from Fatalism; both current Velos survive in the Plane. The final caller passes last argument **1**, explicitly bypassing the Plane check in **0x00752b30:40**. Current `_trigger_damage()` supplies no bypass flag. This route was proposed and checked for legality by the White auditor and reproduced through the original/public OEXC hero ability.

Proof: `timing-native.json` versus `timing-live.json`, all `Fatalism` cases, both Velos, and `fatalism-plane-native.json` / `fatalism-plane-live.json` for OEXC. Original 1.01 behavior and final 1.03 source agree; EL1 ordinary and Self Repair controls also agree. The current `_trigger_damage()` at `state.gd:3510` calls `_damage()` without its `destroying` or `bypass` flags. The native model similarly calls `spell_damage(s, i, u->toughness)` at `el_duel_brain.c:3517`; its auditor dynamically confirmed both Velos survive under ENBR (preserved in `audit/evidence/native-model/supplemental.json`).

## BLACK-BRRL-RMBD — Mana Burn Defense incorrectly prevents Broken Reality damage

**Priority:** P2. **Affected implementations:** live duel and native AI model, both editions.

Cast Broken Reality (`BRRL`) at an enemy with 20 health, 5 ether and Mana Burn Defense (`RMBD`). With specialization trials forced to succeed, original EL1 and EL2 still remove all 5 ether and deal **5 damage**, making no RMBD trial. Current live and native implementations remove the ether but prevent all damage. A forced-failure control agrees with the original, and ordinary Mana Burn (`MNBN`) correctly makes five RMBD trials.

Current `game/src/duel/state.gd:1576` explicitly subtracts `ELSpecs.roll(self, target, "RMBD", amount)` in the `burn_mana` handler. Final EL2 1.03 BrokenReality **0x006b5a20** (`build/audit-full/black/decomp103/006b5a20.c:37–58`) snapshots the target's ether, sets it to zero through **0x0074f540**, then calls **0x00751b00** with the full saved amount and no specialization hook. Original EL1 **0x005f26d0** and EL2 1.01 **0x005d1589** have the same direct-damage behavior.

Independent native-model auditor proof: `audit/evidence/black/brrl-rmbd-original.json` and `brrl-rmbd-current.json`, `case_index: 4`, `spec: RMBD`, forced success (`forced: 1`). Original health becomes `[20,15]`, live/native `[20,20]`; ether `[19,0]` in all. Original specialization trace is empty. The `MNBN` case at index 5 is the positive-hook control.

## BLACK-FOREST-WITHDRAW — Power loss incorrectly cancels an already-declared attack

**Priority:** P2. **Affected implementations:** live duel and native AI model, both editions.

The opponent has Dense Forest (`DNFR`). Declare a 5-power Giant Bat (`GBAT`) as an attacker, then cast Failure (`FAIL`) on it twice, reducing its power to 1. Original EL1 and EL2 keep its attack assignment: if left unblocked, it deals 1 damage and rests. Current withdraws it as soon as its power reaches the forest's threshold: the opponent takes no damage and the Bat stays awake. Applying both Failures before attempting to declare is a control; all implementations correctly refuse that new attack.

`game/src/duel/state.gd:3881` passes existing attackers through `can_attack(id, true)`, which calls `_forest_holds()` at line 1969. The original applies the current forest predicate when accepting a new attack, not on every subsequent stat refresh. EL1 declaration is **0x006449c0**, final EL2 1.03 is **0x0071f360**. Final periodic assignment **0x00724fc0** / **0x00724f60** only adds compulsory Berserk attackers. Dense Forest's final permission callback **0x006eb510** rejects opposing power below 2. Its cast **0x006eb190** performs a one-time withdrawal scan when the forest is created; its attach callback **0x006eb330** and vtable contain no ongoing power-change withdrawal callback. Dark/Ancient Forest have the same structure at **0x006eacd0 / 0x006eb050** and **0x006ea800 / 0x006eab80**, with the final thresholds 3 and 5.

Proof: four cases in `audit/evidence/black/forest-native.json` and `forest-live.json`, generated by `forest_native.py` and `forest_live.gd`. The two after-declaration native cases end at health `[20,19]`, attacker resting; current ends `[20,20]`, attacker awake. The two before-declaration controls match. Final forest exports are in `build/audit-full/green/dec103`, with source/vtable review independently corroborated by the Green auditor.

Native-model source independently shares the defect: `game/native/el_duel_brain.c:7886`, `sync_attack()`, clears `F_ATTACKING` when the attacker's current power falls below the forest threshold.

## BLACK-DOOM-ORDER — Combat-end destroy flags resolve in hit order instead of army order

**Priority:** P2. **Affected implementations:** live duel and native AI model, both editions.

Own a Tick (`TIWR`) followed by a Fighter (`FMFI`) in army order, and leave the hero with zero ether so the Fighter cannot regenerate. The opponent has level-20 Stone Wall mastery (`RWSW`) and two Silicon Walls (`SLWL`). Declare Fighter first, then Tick, and block each with a wall. With seed 212 both mastery trials succeed; both attackers survive the zero-power walls' strikes but die from the pending destroy flag at combat end.

The original graveyard becomes **[TIWR, FMFI]** in either declaration order. Current uses **[FMFI, TIWR]** when those were the attack declarations; declaring Tick first is a passing control. This changes subsequent effects that choose cards by graveyard order, such as Juryrig, and the ordering of any leave-play reactions.

Current `_resolve_attacks()` appends to `poisoned` as individual fights assign the flag (`state.gd:3925`) and processes that array directly (`state.gd:3972`). Final EL2 **0x007224e0:1660–1730** instead snapshots hero 0's army, walks its creatures in order, and applies the 1,000,000 lethal-damage sentinel to each pending destroy flag before repeating for hero 1. Original EL1 **0x006466d0** has the equivalent army sweep. The same shared flag is used by wall masteries, Mechos poison, the Halo Destroy attribute and Hellfire Wall's anti-flying hit.

Proof: `audit/evidence/black/doom_order_native.py`, `doom-order-native.json`, `doom_order_live.gd`, `doom-order-live.json`, both editions and both declaration orders. This is separate from the Lifeguard hit-suppression defect; no prevention enchantment is involved.

The native model also records hit order in `note_poisoned()` at `el_duel_brain.c:3078` and iterates that order at line 3208; its auditor independently confirmed this shared source path.

## BLACK-PARASITE-ORDER — Mechozaurus upkeep runs before earlier turn-end listeners

**Priority:** P2. **Affected implementations:** live duel and native AI model; EL2 consequence confirmed, source ordering shared by both editions.

Give hero 0 Envenom (`ENVM`), then summon Iron Mechozaurus (`IRMZ`), and finally give that hero Lifeguard (`LFGR`). End hero 0's turn at 20 health. Original Envenom's earlier listener deals 2 first and consumes Lifeguard; the later Mechozaurus drains 4, leaving **16 health**. Current drains Mechozaurus first, spends Lifeguard on that 4, then deals Envenom's 2, leaving **18 health**. Creating the Mechozaurus before Envenom is a passing control: both end at 18.

Current `_first_turn_end()` processes all parasites at `state.gd:3283` before the separately called `_turn_enchantments(false)` at line 3265. Original final EL2 **0x00724700:129–159** iterates the registered enchantment/listener list and calls each end callback at vtable `+0x0c` in creation order. Iron Mechozaurus's hidden listener is **0x006c05b0**, which deals 4 to the creature's current controller (after the BMZP trial); it is in that same list, not a separate earlier stage. Its creator **0x006c0500** attaches the listener through the ordinary registration path. Final list registration **0x007352d0 / 0x00735fb0** appends at the tail, independently confirmed by the Red lifecycle review.

Proof: `audit/evidence/black/parasite_order_native.py`, `parasite-order-native.json`, `parasite_order_live.gd`, `parasite-order-live.json`. Native 1.01 outputs and final 1.03 callback/list order agree. The two-case creation-order control isolates sequencing from damage amounts or Lifeguard consumption. Other Mechozaurus variants share this implementation path, although the focused unequal-damage proof uses IRMZ.

The native model has the same separate early upkeep pass at `el_duel_brain.c:3522`, before ordinary enchantment events at line 3625 onward, independently confirmed by its auditor.

## BLACK-GUARD-RETREAT-ORDER — A rejected recall silently changes attack order

**Priority:** P2. **Affected implementation:** live duel, both editions.

Declare a Kobold Warrior (`KBWR`, id 5), then a Kobold Guard (`KBGD`, id 6). Attempt to recall the Warrior while the Guard depends on it. Both originals and current correctly reject the recall. Original leaves the attack order **[5, 6]**; current changes it to **[6, 5]** despite returning failure. Subsequent fights therefore run in an order the player did not choose, affecting damage and death-trigger sequencing.

Current `state.gd:2008` erases the attacker, discovers the dependent guard, then appends the attacker at the end before returning failure. The original EL1 **0x00645260:49–105** and final EL2 **0x0071fcc0:49–105** validate same-race guard dependencies before any withdrawal mutation. The issue also applies to the shared Orc Guard (`ORGD`) predicate. `_accept()` at `state.gd:4616` records only successful commands and does not roll back this mutation.

Proof: `audit/evidence/black/guard_retreat_native.py` and `guard-retreat-native.json` execute the original public Attack/Retreat commands and inspect the attack list. `guard_retreat_live.gd` and `guard-retreat-live.json` use the public live API with `searching = false`, confirming the behavior is present outside the AI/search shortcut. Both editions return false; only the current lists change.

## BLACK-MDWP-BMWM-ORDER — Mindwipe moves specialization rolls past discard reactions

**Priority:** P2. **Affected implementation:** live duel, EL2 1.03 semantics.

Use seed 212, a level-1 Mindwipe mastery (`BMWM`) caster with no luck, and caster hand `[MDWP, ZAPP, STRG, SHSK, PSBR, MGHT]`. The opposing hero has 20 health and hand `[ZAPP, WEAK]`. Cast Mindwipe (`MDWP`). The final original source interleaves one BMWM trial after each discard, including that discard's immediate reaction. Current discards the entire hand and then rolls all BMWM trials.

Applying the final source's exact LCG steps gives **14** opposing health and caster hand **[STRG, PSBR]**. Live produces **17** health and **[STRG, MGHT]**. Both finish at RNG state **5837627**, showing that the same draws were assigned to different events. Original trial 1 succeeds; Weakness's reaction then uses draws 2–4; original trial 5 also succeeds. Current assigns draws 1–3 to the reaction, then draws 4–5 to BMWM, obtaining only one success.

Final Mindwipe **0x006b5d30:35–45** calls discard **0x00755f30** and then **0x00756510** once inside each iteration. Final discard **0x00755f30:78–99** implements Weakness/Chain Lightning's three immediate random discards using `(state * 0x343fd + 0x269ec3) >> 16 & 0x7fff`, modulo the current hand size, and recursively dispatches reactions before returning. Current `state.gd:1471–1474` moves the BMWM rolls after `_discard_all()`. Original and current both correctly aggregate successful trials into a single final damage hit; this finding concerns RNG/reaction sequencing, not damage batching.

Evidence is independently prepared by the native-model auditor and preserved in `audit/evidence/black/bmwm-retort-live.json`, `bmwm_retort.gd`, `bmwm_retort_expected.py` and `bmwm-retort-expected.json`. The calculator asserts the implemented-order trace against the live health, hand and final RNG. **The expected 1.03 result is derived from the final source, not claimed as execution of a 1.03 binary.** The 1.01 binary lacks these new discard reactions and cannot provide that runtime proof. The native AI intentionally abstracts random discards and specialization RNG, so this exact seeded interleaving finding is scoped to live play.
