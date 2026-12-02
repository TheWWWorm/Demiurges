# Red faction audit findings

## RED-BRGR-ORDER — Burning Graves clears the first graveyard too late

**Priority:** P2. **Edition:** Etherlords II 1.03. **Status:** confirmed in the live implementation; original result follows the 1.03 executable's control flow.

Burning Graves (`BRGR`) deals three damage per creature in each graveyard and empties that graveyard. The original processes player 0's damage and grave removal before moving to player 1. The implementation deals both players' damage before clearing either graveyard. A death triggered by player 1's damage can therefore put a new card in player 0's already-processed graveyard; the implementation incorrectly removes that card too.

**Reproduce:** Give both heroes 20 health and one creature card in their graveyard. Player 0 has a Tick Warrior (`TIWR`). Player 1 has a Walking Horror (`WKHR`, 9 toughness with 6 damage) enchanted with Damage Redirection (`REDR`). Cast Burning Graves. Its damage to player 1 kills the redirected Horror; the Horror's death wave kills the Tick.

**Original:** Player 0's graveyard was cleared before the Horror died, so it ends containing `TIWR`. Player 1's graveyard ends empty. **Current:** Both graveyards end empty; the Tick's newly added card is removed.

**Original evidence:** `../local/patch103/ghidra/dec103/Etherlords2.exe/006fc040.c`, function `0x006fc040`: the player loop starts at line 39; damage through `0x00751b00` precedes grave removal through `0x0074f2f0` at line 104; the player index is incremented only at line 123. Paths are relative to the supplied inspection directory.

**Implementation:** `game/src/duel/state.gd:1649`–1658, the `grave_fire` branch uses two separate loops.

**Verification:** Headless public `cast()` succeeds and records the redirected damage, both deaths, and the erroneous `TIWR` grave removal. The local reproduction and output are `audit/evidence/red/brgr_order.gd` and `brgr-order-live.json`. No gameplay code was changed.

## RED-WLIF-PAYMENT — Hellfire Wall pays before receiving its health increase

**Priority:** P2. **Editions:** both, including Etherlords II 1.03.

The original Hellfire Wall (`WLIF`) ability attaches its temporary +X health modifier before spending X ether. The implementation spends the ether first. Ether Thorns (`MNTH`) can therefore kill a redirected wall before it receives the health that should have saved it.

**Reproduce:** Own a Hellfire Wall with 9 damage on its printed 10 health, enchanted with Damage Redirection (`REDR`). Have at least 1 ether and an Ether Thorns in play. Use the Wall's health ability with X=1.

**Original:** The wall first becomes 1/11. Spending ether then redirects 1 thorn damage to it, leaving it alive with 10 damage. **Current:** The thorn damage kills the 1/10 wall; the ability reports success and spends the ether, but the wall is in the graveyard.

**Original evidence:** EL1 ability `0x0062bbd0`; EL2 1.03 ability `0x006efe90`, which calls enchantment attachment `0x0074fbf0` before ether spending `0x007542b0`. Its modifier attachment is `0x006f01d0`. The 1.03 executable is `../local/patch103/gog_en/Etherlords2.exe`; derived listings are in `build/audit-full/red/decompiled103/`. Native full ability commands in the original EL1 and EL2 1.01 executables both leave the wall alive at 1/11 with 10 damage; 1.03 retains the same order.

**Implementation:** `game/src/duel/state.gd:2731`, `_first_ability()` spends before the `hellfire_health` branch at line 2824 attaches the temporary modifier.

**Verification:** Public `use_ability()` reproduces the death in both mounted editions. Native probe: `audit/evidence/red/wlif_order_native.py`, result `wlif-order-original.json`. Live probe: `order_probes.gd`, result `order-probes-live.json` in the same directory.

## RED-ORSH-STASIS — Orc Shaman consumes a channel that Stasis preserves

**Priority:** P2. **Edition:** Etherlords II 1.03.

The original Orc Shaman's rite requests its channel reduction through the ordinary ether/channel setter. With Stasis active, that setter ignores requests whose ether value is unchanged, including this channel reduction. The implementation subtracts the channel directly.

**Reproduce:** Have 3 ether channels, a ready Orc Shaman (`ORSH`), Stasis (`STSI`) in play, and a removable Lesser Strength (`LSST`) on another creature. Use the Shaman to dispel Lesser Strength.

**Original:** The Shaman rests, its rite becomes used, and Lesser Strength is dispelled; the hero keeps 3 channels. **Current:** The same actions occur, but channels fall to 2.

**Original evidence:** 1.03 `0x006ee620` calls `0x0074f540(hero, current_ether, current_channels - 1)` before dispelling through `0x0074fd20`. The setter checks the battle's Stasis modifier at `0x0074f562`; `0x0074f56c` compares requested ether with existing ether and `0x0074f56f` skips the mutation for equal or greater values. The executable is `../local/patch103/gog_en/Etherlords2.exe`.

**Implementation:** `game/src/duel/state.gd:2805`–2812, the `orc_rite` branch directly decrements `heroes[side].channels`.

**Verification:** The live public ability succeeds and leaves 2 channels, with and without Stasis. A bounded Unicorn execution of the actual 1.03 setter takes its early return with Stasis, and reaches its mutation allocation without Stasis. This native probe isolates the setter, not the entire ability: `audit/evidence/red/orsh_stasis_native.py`, result `orsh-stasis-setter-native.json`. The ability's call sequence was checked in the decompilation.

## RED-ANHL-SNAPSHOT — Annihilation loses power removed by its extra payment

**Priority:** P2. **Edition:** Etherlords II, including 1.03.

The original Annihilation (`ANHL`) totals both armies' power before paying its additional one ether per affected creature. The implementation pays the base and additional costs together, then totals the surviving creatures. A creature killed by Ether Thorns during the additional payment no longer contributes its power.

**Reproduce:** Player 0 has a Tick Warrior (`TIWR`) and a Hellfire Wall (`WLIF`) with 5 damage and Damage Redirection (`REDR`). Player 1 has a Tick Warrior and Giant Bat (`GBAT`). Both heroes have 20 health. Ether Thorns (`MNTH`) is in play. Player 0 casts Annihilation with sufficient ether.

**Original:** The 1-ether base payment leaves the Wall alive. Annihilation snapshots player 0's total power as 3, then its 4-ether surcharge kills the Wall. It still deals 3 to player 1. Final hero health is **13 / 17**. **Current:** The combined payment kills the Wall before the total is read, so player 1 takes only the Tick's 2 power. Final health is **13 / 18**. Both spend 5 ether.

**Original evidence:** 1.03 `0x006f9f90`, `build/audit-full/red/decompiled103/006f9f90.c:52`: both totals and the surcharge count are calculated before `0x007542b0` spends the surcharge at line 83. The saved totals are used later for hero damage through `0x00751b00`. A native full cast in the original EL2 1.01 executable gives 13 / 17; the final 1.03 executable retains this order.

**Implementation:** `game/src/duel/state.gd:1228` pays the combined cost; the `annihilate` branch at line 1538 calculates totals afterward.

**Verification:** `audit/evidence/red/anhl_snapshot_native.py` and `anhl-snapshot-original.json`; public mounted cast in `anhl_snapshot.gd` and `anhl-snapshot-live.json`.

## RED-DEATH-ORDER — Bat's death discard runs after later Barbed Souls

**Priority:** P2. **Edition:** Etherlords II 1.03.

The original death dispatcher calls enchantment listeners in their registration order. A Bat's (`BATT`) listener is registered when it is summoned, so it runs before a subsequently cast Barbed Souls (`BASO`). The implementation always processes Barbed Souls before the Bat's death ability. The order changes which cards remain after a discard reaction.

**Reproduce:** Summon a Bat, then cast Barbed Souls. The opponent holds only Weakness (`WEAK`). Kill the Bat with Call Lightning (`CLIG`) as your last hand card; have Stink Rat (`STRT`) as the only available book draw.

**Original:** The Bat first discards the opponent's Weakness. Its three-card retaliation finds your hand empty. Barbed Souls then draws Stink Rat, which remains in hand. **Current:** Barbed Souls draws Stink Rat first. The Bat then discards Weakness, whose retaliation discards that newly drawn Stink Rat. Your hand ends empty.

**Original evidence:** 1.03 death dispatcher `0x007513e0` copies the enchantment list and invokes each virtual leave-play callback at `0x007516b8`; `0x007352d0` registers enchantments with an increasing creation serial. Its list helper `0x00735fb0` inserts immediately before the list sentinel (tail append), confirmed by instructions at `0x00735fba`–`0x00735fc8`. Bat cast `0x006ecf70` adds its listener, whose callback `0x006ed030` calls discard/reaction `0x00755f30`. Barbed Souls cast `0x006fc340` adds its later listener, whose callback `0x006fc640` draws. The original executable is `../local/patch103/gog_en/Etherlords2.exe`.

**Implementation:** `game/src/duel/state.gd:4361`–4371 handles Barbed Souls; the Bat's discard is deferred to lines 4425–4430.

**Verification:** A public-action reproduction summons Bat, casts Barbed Souls, and casts Call Lightning. Its event trace shows `draw STRT`, `discard WEAK`, then `discard STRT`: `audit/evidence/red/rbtd_batt.gd` and `rbtd-batt-live.json`. The original ordering is established statically from the final 1.03 callback dispatcher and card handlers; a full 1.03 executable replay is not claimed.

## RED-KBEL-PLANE — Kobold Elder wakes creatures in the Colourless Plane

**Priority:** P2. **Edition:** Etherlords II 1.03.

Kobold Elder (`KBEL`) should wake the controller's other resting Kobolds only when they are in the Ether. The implementation also wakes Kobolds in the Colourless Plane. A creature returned by Transfer Aspects can therefore use an ability or attack again during the same turn.

**Reproduce:** Own a ready Kobold Elder and a resting Kobold Shaman (`KBSH`) that has been moved to the Colourless Plane by Transfer Aspects (`OEXC`). Use the Elder's rally, then use an unused Transfer Aspects to bring the Shaman back. Try its damage ability.

**Original:** The Shaman stays resting and cannot use its ability. **Current:** Rally wakes it while still in the Plane. The exchange succeeds, and the Shaman's public `use_ability()` succeeds, dealing 1 damage to the enemy hero.

**Original evidence:** EL2 1.03 `0x006ee000`, `build/audit-full/red/decompiled103/006ee000.c:91`: the resting own Kobold/non-Elder condition additionally requires the creature's Plane stat at `stats + 0x2c` to be zero before calling the readiness setter `0x0074f7d0`. EL1 `0x0062a180` has no Plane mechanic and is unaffected.

**Implementation:** `game/src/duel/state.gd:2781`–2783, the `rally` branch has no `in_plane()` condition.

**Verification:** `audit/evidence/red/rally_plane.gd` and `rally-plane-live.json` exercise public rally, public Transfer Aspects, and public Shaman ability. A normal Ether Shaman is a passing control. The original expected behavior follows the explicit 1.03 guard; no full 1.03 emulation is claimed.

## RED-DSIG-PAYMENT — Disintegration pays the target surcharge before exile

**Priority:** P2. **Editions:** both, including Etherlords II 1.03.

Disintegration (`DSIG`) should pay its base cost, exile the creature, and then pay that creature's printed cost. The implementation pays both costs before exile. Damage Redirection can consequently absorb Ether Thorns damage that should reach the caster after the redirected creature has left play.

**Reproduce:** Start with 20 hero health and 30 ether, a healthy Hellfire Wall (`WLIF`, printed cost 6) enchanted with Damage Redirection (`REDR`), and an Ether Thorns (`MNTH`) in play. Cast Disintegration on the Wall.

**Original:** The base 1 ether redirects 1 thorn damage to the Wall. The Wall is exiled, taking its Redirection with it. Paying the remaining 6 ether then deals 6 damage to the hero: final health **14**, ether **23**, no Wall in the graveyard. **Current:** All 7 ether is paid while Redirection is active. The Wall takes 7 damage and is then exiled; hero health incorrectly stays **20**. Ether and graveyard match. This case does not depend on a dead target or a script error.

**Original evidence:** EL1 `0x0062ea00` calls exile/destruction `0x006673a0` before extra payment `0x00669780`; EL2 1.03 `0x006f2e70` calls `0x007513e0(...,0,0)` before extra payment `0x007542b0`. Derived listings are `build/audit-full/red/decompiled1/0062ea00.c` and `decompiled103/006f2e70.c`. Full native casts on EL1 and EL2 1.01 both produce health 14; the final 1.03 callback preserves this order.

**Implementation:** `game/src/duel/state.gd:1180`–1184 includes the target's printed cost in `_cast_surcharge()`, line 1228 spends it with the base cost, and line 1453 exiles later.

**Verification:** Native `audit/evidence/red/dsig_payment_native.py`, result `dsig-payment-original.json`; live public-cast probe `dsig_payment.gd`, result `dsig-payment-live.json`. Both live editions end at health20/ether23 with an empty own graveyard and no runtime errors.
