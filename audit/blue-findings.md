# Blue duel effects audit

Source roots: `inspection` is the user-provided Etherlords research tree; final EL2 1.03 is its sibling `local/patch103/gog_en/Etherlords2.exe`. EL2 1.01 native results are used as differential baselines, with final 1.03 callbacks inspected separately. No gameplay files were edited.

Durable focused evidence: [reproduction commands and scripts](evidence/blue/README.md), [captured outcome fields](evidence/blue/results.json). Full baseline corpora and derived original disassembly remain in ignored `build/audit-full/blue/`; the findings do not depend on those large corpora for their concrete counterexamples.

## BLUE-001 — Curse discards the first three creatures instead of three random creatures

Both editions. Current `game/src/duel/state.gd:1875` walks `hand_display`, takes its first three creature cards and never draws randomness. Original EL1 `Curse::Cast` at `0x0060c410`, EL2 1.01 `0x005e125b`, and final 1.03 `0x006d01b0` count remaining creature cards, choose one with the battle LCG, discard it immediately, then repeat up to three times. The final callback's selection and discard are at `0x006d0225–0x006d02b5`.

Repro: opponent holds `[TIWR, KBWR, AVAS, GBAT, GROG]`; cast `CURS`. Original seeds 1, 2 and 212 produce different survivor sets, respectively `{GROG, KBWR}`, `{KBWR, TIWR}`, `{GBAT, TIWR}`. Current keeps `[GBAT, GROG]` for every seed and leaves the RNG untouched. Reordering the hand can therefore dictate which cards Curse discards. Current also removes all selected cards before issuing their discard reactions; the original chooses the next victim after each synchronous discard callback.

Evidence: `audit/evidence/blue/native_candidates.py`, `live_candidates.gd`, and the `BLUE-001` entry in `results.json`; final decompile `build/audit-full/blue/decomp103/006d01b0.c`.

## BLUE-002 — Lesser Unsummon tests modified casting cost instead of printed cost

Both editions. `game/src/duel/state.gd:1066` calls `cost(creatures[target].card)`, which includes Lamia summoner discounts and EL2 wardings (`state.gd:622`). Original EL1 `LesserUnsummon::Cast` at `0x00613050`, EL2 1.01 `0x005e5675`, final 1.03 `0x006d6ca0` read the card database's printed cost and require it to be at most three. In final code, `0x006d6cd8` obtains the database row and `0x006d6cdd–0x006d6ce3` compares field `+0x28` with 3.

Repro A: two `LMWD` in play discount printed-cost-six `LMMN` to two. Both originals reject `LSUS` on it. Current accepts, removes the creature and returns its card to its original owner's hand.

Repro B, EL2: `LCWR` raises printed-cost-three `TIWR` to five. Original eligibility still passes its printed-cost check; current refuses it with “This creature costs too much ether to unsummon.”

Evidence: the same retained candidate scripts and `BLUE-002` results; final decompile `build/audit-full/blue/decomp103/006d6ca0.c`. Printed-cost pricing for enchantment removal and graveyard resurrection was checked separately and uses printed values correctly. The warded-Tick original eligibility is source-backed; the discounted-Lamia case has native and live execution evidence.

## BLUE-003 — Hunger mastery loses its lasting regeneration prohibition

Both editions. Current `game/src/duel/state.gd:1605` passes the successful `UHGW` roll only as `no_regeneration` for Hunger's own damage. Original EL1 `Hunger::Cast` `0x006108d0` creates `HungerEnchantment`; its attach/detach/expiry callbacks are `0x00610b50`, `0x00610cc0`, `0x00610b20`. Final EL2 `0x006d47b0` similarly creates the enchantment after a successful mastery roll; attach `0x006d4a00` adds modifier `0x12` (NoRegen), detach `0x006d4b70` removes it, and end callback `0x006c6f10` expires it at the end of a turn belonging to the other hero relative to the creature's current controller. The prohibition therefore covers later damage during that interval too.

Repro: caster has level-20 `UHGW`, RNG seed 212. Enemy `STRT` has `SHSK` and `SLRP` (1/5, regeneration for one ether). Cast `HUNG`: it survives with one damage. Then cast `RIFT` in the same turn. Both original executables kill it without spending regeneration ether. Current has no NoRegen mark, spends one enemy ether and regenerates the creature.

Evidence: the retained candidate scripts and `BLUE-003` results contain both steps and the original enchantment class. Final callbacks are in `build/audit-full/blue/decomp103/` at the addresses above. This is a persistent status omission, not a damage-value difference.

## BLUE-004 — Returning a controlled creature preserves its old army position

Both editions. `game/src/duel/state.gd:816` (`_move_army`) only changes `owner`; `army()` at line 1915 retains the dictionary's original insertion order. Original control movement removes the creature from its former army and appends it to the destination army, including when a control enchantment is removed. Final EL2 `ChangeOfCommand` removal `0x006d3c10` calls `0x00755b20`; its movement record is applied by `0x00735d90`. This changes which creature is processed first by effects that walk an army.

Repro: enemy has two one-toughness `STRT`, each with `SLRP`; the earlier one also has `STAT` (+1 attack). Steal that earlier rat with `CHCM`, then remove `CHCM` using `PRFY`. Give the enemy one ether and cast `FRWA` (one damage to its army). Original order now puts the unbuffed rat first: it regenerates and the stronger returned rat dies. Current processes the returned rat first: it regenerates and the unbuffed rat dies. Thus the surviving army differs, not merely the presentation order.

Evidence: the retained candidate scripts and `BLUE-004` results include native pre-wave rat order `[6,5]` and the surviving unbuffed rat ID 6; live has unchanged rat order `[[2,2],[3,1]]` and the surviving stronger rat `[[2,2]]`. Assembly for the final movement functions remains under `build/audit-full/blue/`.

## BLUE-005 — Rouse readies a warrior spirit in the Colourless Plane

EL2. Current `game/src/duel/state.gd:2838` readies every resting `WRSP`, including a spirit in the Colourless Plane. Original final 1.03 `ShamanSpiritAbility::Use` at `0x006c5d80` requires the target spirit's plane counter (`[creature+4]+0x2c`) to be zero before clearing its resting state. The original EL2 1.01 executor has the same behavior.

Repro through normal abilities: have a ready `SHSP`, a resting `WRSP`, a Pale creature in pale aspect, and two copies of `OEXC` on the hero. Use the first Transfer Aspects to manifest the Pale creature and move the resting spirit into the plane. Use Rouse. Then use the second Transfer Aspects to exchange them back. Original keeps the warrior spirit resting, so it cannot attack. Current readies it while it is in the plane; after it manifests, Berserk immediately assigns it as an attacker. This gives an extra attack in the current turn.

Evidence: `audit/evidence/blue/native_rouse_plane.py`, `live_rouse_plane.gd`, and `BLUE-005` results; final decompile `build/audit-full/blue/decomp103/006c5d80.c`. Both exchanges and Rouse are accepted by the original and the implementation. The fixture's initial resting spirit represents a normal already-used creature; its plane entry/exit use actual OEXC commands.

## BLUE-006 — Water Link healing includes modifiers the original excludes

Both editions, with different affected stat reads. Current `game/src/duel/state.gd:4401–4404` uses the creature's retained pre-death toughness in EL1 and retained pre-death power for `UWLS` mastery in both editions. `_remove_creature` at line 4439 erases the creature without detaching its ordinary stat enchantments from that retained object.

Original EL1 Water Link leave callback `0x0060db20` reads current stats (`creature+0x34`). In the baseline cases below, the personal modifiers were created before Water Link and had detached before its callback; modifiers created later can still contribute. Army/global modifiers also count. Original EL2 1.01 callback `0x005e213f` reads its base-stat pair at `creature+0x44`; final 1.03 `0x006d1900` reads the corresponding pair at `creature+0x48` for **both** toughness and mastery power, excluding army/global/personal modifiers. Current EL2 excludes those modifiers only from toughness.

Repro A, EL1 without mastery: put `SHSK` on a 2/2 `TIWR`, then `WTLK`, then destroy it with `RIFT`. Starting from 20 health, original ends at 22; current ends at 26.

Repro B, both editions: level-20 `UWLS`, seed 212, 2/2 `TIWR` with `STAT` (+1 attack), `WTLK`, then `RIFT`. Original ends at 24 health; current ends at 25. An EL2 negative modifier also demonstrates under-healing: `DRGS` lowers current power to one, so current ends at 23 while the original still ends at 24.

Evidence: `audit/evidence/blue/native_wtlk_mastery.py`, `live_wtlk_mastery.gd`, and `BLUE-006` results compare six modifier setups with and without mastery in both editions. Original source: `inspection/results/el2-spells/g6/f_el1_wtlk.txt`, `g6/f_wtlk.txt`, and final `build/audit-full/blue/decomp103/006d1900.c`. The separate deliberate decision to put Water Link on its creature does not document changing its healing formula.

**Correction from the resolution review, 2026-12-02:** The initial EL1 explanation overgeneralized the baseline: personal enchantments do not invariably detach before Water Link. Its original leave listeners run in registration order. A fresh [read-only original probe](resolution/evidence/water_link_order.py) accepted every command and produced these [retained results](resolution/evidence/water-link-order.json), all starting from 20 health:

| EL1 cast order on the 2/2 Tick | UWLS mastery | Original final health |
| --- | --- | ---: |
| `SHSK → WTLK → RIFT` | Off | 22 |
| `WTLK → SHSK → RIFT` | Off | 26 |
| `STAT → WTLK → RIFT` | Successful | 24 |
| `WTLK → STAT → RIFT` | Successful | 25 |

The original baseline reproductions above remain valid for their stated order. The [approved resolution](resolution/DECISIONS.md#approved-existing-behavior) adopts EL1's current pre-death snapshot rather than the original order-dependent healing; the final EL2 base-stat correction is also accepted. This later user decision is recorded separately from the original semantic judgment in [the approval ledger](resolution/approval.json). Fresh [integration validation](resolution/validation.json) of the approval round has passed.

## BLUE-007 — Mass dispel kills creatures before all removed modifiers settle

Both editions; `DECN` and `CLSN`. Current `game/src/duel/state.gd:1638` removes enchantments one at a time through `_dispel`, and `_remove_enchantment` at line 3221 immediately kills a holder or army member whose remaining damage meets its intermediate toughness. The originals remove the selected enchantments before the concluding lethal-state check. Final 1.03 Decontamination `0x006cd0c0` and Cleanse `0x006e89c0` use the global enchantment snapshot and call `0x0074fd20`/`0x0074fc70`; those removal helpers do not perform this intermediate death check. The single-enchantment `CLNP` callback `0x006cd530`, by contrast, explicitly checks its weakened holder after removal.

Repro: own `GBAT` (5/4), `WEAK` on it and `ENWO` on its hero, giving 1/2. Deal one damage with `ZAPP`, then cast `CLSN` or `DECN`. Both originals remove both enchantments and leave the bat alive as 5/4 with one damage. Current removes the hero's `ENWO` first, temporarily reducing the weakened bat to toughness one, and kills it before `WEAK` can be removed. Reversing the creation order of the two enchantments still leaves the original bat alive and kills the current one, demonstrating that immediate lethal settlement is independently wrong.

Evidence: `audit/evidence/blue/native_cleanse_order.py`, `live_cleanse_order.gd`, and `BLUE-007` results cover both spells, both cast orders, and both editions. Green's `CLSN` coverage refers to this shared finding.

## BLUE-008 — Eternal Enchantment never returns cards when their creature dies

EL1, shared enchantment lifecycle. Current `game/src/duel/state.gd:3166` rolls `ETEN` only during an explicit dispel. `_remove_creature` at line 4439 drops the dead creature's ordinary enchantments without this specialization hook. The original EL1 generic removal routine `0x00666260` checks the death-removal context (`state+0x90` true, `state+0x91` false), the enchantment caster and card code, then rolls `ETEN` and returns the card **before** its detach callback. The relevant branch is `0x0066628d–0x00666337`. Explicit dispel `0x00666480` likewise performs its ETEN return before calling removal.

Repro: level-20 `ETEN`, seed 212. Enchant a `TIWR` with `TGSK`, then kill it with `RIFT`. Original returns `TGSK` to its caster's hand; current returns nothing and never advances the specialization RNG. With both `TGSK` and `SHSK`, original returns both cards and current loses both. This affects ordinary enchantments, independently of the separate missing-artifact-hand-handler defect.

Controls: `UNSM` returns only the creature card in both; ordinary `PRFY` returns `TGSK` in both with ETEN; `MSEN` preserves the enchantment in both; ordinary `BLSS` expiry does not trigger ETEN in either, and successful `GBLP` preserves it in both.

Evidence: `audit/evidence/blue/shared_removal_native.py`, `shared_removal_live.gd`, and `BLUE-008` results; original disassembly is derived at `build/audit-full/blue/el1-00666260.asm` and `el1-00666480.asm`. Original specialization text in `inspection/results/etherlords1/original-text.txt:3319` explicitly includes an enchanted creature entering the graveyard. A correction must also preserve the original return-before-detach ordering; current explicit dispel returns the card afterward.

## BLUE-009 — Purification and Disenchant spare a Pale creature they should kill

EL2; `PRFY` and `CLNP`. Current `game/src/duel/state.gd:3221` always routes an enchantment holder's newly lethal state through `_lethal()`. At line 916 that helper dissipates a bright Pale creature into the Colourless Plane and heals its damage. Original final `CLNP` callback `0x006cd530` and `PRFY` callback `0x006b61c0` explicitly compare the creature holder's damage with its remaining toughness, then invoke direct death `0x007513e0(holder, effects, 1, 1)`. This path bypasses Pale dissipation.

Repro: use `OEXC` to manifest a `SMFX`, cast `SHSK` to make it 1/5, and deal four damage using `COMT`. Remove `SHSK` with `CLNP` or `PRFY`. Original puts the fox in its owner's graveyard. Current leaves a living 1/1 fox in the Colourless Plane with zero damage. Every cast and aspect exchange is accepted in both executions.

Controls: repeat with `FLIC`, `WHAS`, `CLSN` or `DECN`. Those original callbacks defer to normal lethal-state processing, and both original and current correctly dissipate the fox. This finding therefore concerns the two selective spells with an explicit holder-death check, not every removal effect.

Evidence: `audit/evidence/blue/native_pale_dispel.py`, `live_pale_dispel.gd`, and `BLUE-009` results. Final source: `build/audit-full/blue/decomp103/006cd530.c`, `build/audit-full/black/decomp103/006b61c0.c:219`, and shared `build/audit-full/shared/dec103/007513e0.c`. The original runtime is EL2 1.01; final 1.03 retains the explicit direct-death calls.

## Deliberate differences and excluded baseline noise

- `WTLK` intentionally attaches to the creature in this implementation (`state.gd:2882`), while both originals store it on its caster's hero and separately bind the creature. This affects selective dispel and the holder's other interactions; the implementation comment explicitly declares the choice. Record as an intentional difference, not a new unintentional defect.
- EL2 1.03 raises `GBBR`/`GBIN` casting costs from 0/1 to 1/2; current mounted data follows the final release. Old-oracle mana differences for those cards are expected.
- Old-oracle cursed boards contain pre-1.03 `MNVR`; final owner-only refill/expiry differences are expected and are not defects in Blue cards sharing the board.
- Native executor acceptance of artifact/support hand spells alone does not establish a normal gameplay path. Relevant artifact-generated-card paths are owned by the artifact audit. EL1 `GIFT` is an original `Use=-` card without a live handler; availability is separately tracked in the card ledger.
- Duration fixtures must start hero 0 with `turns=1` at native ply 0 (its first turn is already open). After correcting the fixture, natural income matches; no income defect was filed.
