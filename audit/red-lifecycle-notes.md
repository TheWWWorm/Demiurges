# Shared lifecycle review by Red owner

## LIFECYCLE-WKHR-ORDER — Walking Horror's death wave precedes resurrection callbacks

**Priority:** P2. **Editions:** both, including Etherlords II 1.03.

The original creature-death dispatcher completes registered leave-play callbacks before Walking Horror's (`WKHR`) final damage wave. The implementation runs that wave inside `_remove_creature()`, before `_kill()` processes Water Link (`WTLK`) resurrection. The returned Horror therefore misses damage it should receive.

**Reproduce:** Own a Walking Horror enchanted with Water Link. Destroy it using Rift (`RIFT`). No other creatures are needed for the essential counterexample.

**Original:** Water Link heals its caster and returns a fresh Walking Horror. The old Horror's death wave then deals 3 damage to the returned Horror. **Current:** The wave happens while the Horror is absent; Water Link returns it afterward with **0 damage**. Its health pool is incorrectly 3 larger for subsequent combat.

**Original evidence:** EL1 death dispatcher `0x006673a0`; EL2 1.03 `0x007513e0`, derived listing `build/audit-full/shared/dec103/007513e0.c`. The original marks the departing creature dead and adds a grave card when appropriate, then snapshots the enchantment list and invokes leave callbacks through vtable slot `+0x18` (line 179, call at `0x007516b8`). Its Walking Horror branch starts only afterward (line 183) and applies 3 damage at line 240. The final executable is `../local/patch103/gog_en/Etherlords2.exe`, relative to the supplied inspection root.

**Implementation:** `game/src/duel/state.gd:4360` calls `_remove_creature()` before Water Link handling at lines 4397–4425. The Horror death wave is inside `_remove_creature()` at lines 4507–4509.

**Verification:** Full native CastSpell commands on both original EL1 and EL2 1.01, `audit/evidence/red/horror_link_native.py` / `horror-link-order-original.json`, leave the returned Horror with 3 damage. The public live sequence summons Horror, casts Water Link, then casts Rift; `horror_link.gd` / `horror-link-order-live.json` leaves it with 0 damage in both mounted editions. The fixtures also have two Ticks and a Giant Bat, all of which die as expected; the returned Horror is the sole survivor. EL2 1.03 corrects which grave card Water Link removes, independently of this unchanged callback/wave order. A pre-existing unrelated `lane_runner.gd:1033` render-script parse error appeared during the live run; the audit script still executed all three accepted actions and produced both duel snapshots. No gameplay file was edited.

## Source-backed shared checks

- **Grave and removal flags:** final `0x007513e0` adds the original owner's grave entry before callbacks for a real death, marks the creature dead, and records the two leave flags used to distinguish death, exile and unsummon. Current `_kill()` / `_remove_creature()` matches the original-owner grave choice and separates these routes. The already recorded QKFX/unsummon defect remains DUEL001.
- **Listener registration:** final `0x007352d0` attaches enchantments to the global listener list and assigns increasing creation serials. Helper `0x00735fb0` inserts before the sentinel, i.e. tail append; instructions `0x00735fba`–`0x00735fc8` directly confirm this. Death uses a snapshot of that list in registration order. Current type-grouped death handling differs; RED-DEATH-ORDER proves the BATT/BASO/WEAK consequence, and LIFECYCLE-WKHR-ORDER proves the early Horror wave consequence.
- **Aura attach/detach coverage:** EL1 `0x006422a0` / `0x00642400`, final `0x0071baf0` / `0x0071bc70`, traverse hero0's army then hero1's army and invoke each aura's recipient callback. Card-specific detach callbacks remove modifiers associated with that aura object. Current recomputation follows the same final additive contributions; army ordering after control movement is independently BLUE-004.
- **Uncoloured source auras:** creature racial auras persist when their source enters the Colourless Plane. Their registered leave handler (final `0x006d8690`) removes the aura when its actual source leaves play. No source-Plane gate is present. Green owner independently confirmed this family; it is not reported as a defect.
- **Own-army immunity:** no blanket finding is inferred from seeing a callback allocate a modifier for a NoAffect creature. Full native controls cast Jyhad before and after summoning a Bronze Mechozaurus, while a normal Tick verifies the +1-power effect. Both cast orders keep the Mechozaurus at printed 4/3. Evidence: `unaffected_arrival_native.py` / `unaffected-arrival-original.json`. Targeted raw-cast NoTarget bypasses likewise do not establish legal gameplay defects.
- **Arrival and self aura:** full native summons of Orc Warrior under one Immolation and Silicon Wall under three Immolations survive at 1 toughness, matching current stat computation. An intermediate zero-health state during construction is not an immediate death point. Evidence: `arrival_aura_native.py` / `arrival-self-aura-original.json`.

## LIFECYCLE-WKHR-UNSUMMON — Unsummoning Walking Horror omits its final damage wave

**Priority:** P2. **Editions:** both, including Etherlords II 1.03.

Walking Horror's final 3-damage wave occurs when it leaves play, including when Unsummon (`UNSM`) returns it to hand. The implementation confines this wave to death and exile.

**Reproduce:** Have an enemy Giant Bat (`GBAT`, 4 toughness) in play. Summon Walking Horror, whose arrival leaves the Bat with 3 damage. Cast Unsummon on your Horror.

**Original:** The Horror returns to hand and its final wave kills the Bat. **Current:** The Horror returns to hand, but the Bat survives with 3 damage.

**Original evidence:** EL1 Unsummon `0x00608db0` uses the ordinary leave dispatcher `0x006673a0`. Final EL2 Unsummon `0x006cc9c0` calls `0x007513e0` at `0x006ccbde` with both non-death route flags zero. That dispatcher invokes its Walking Horror branch unconditionally at line 183, after the registered leave callbacks. Derived final listings are `build/audit-full/blue/decomp103/006cc9c0.c:150` and `build/audit-full/shared/dec103/007513e0.c:183`.

**Implementation:** `game/src/duel/state.gd:4496` gates both Quick Fix and the Walking Horror wave behind `kind in ["death", "exile"]`; the wave is at lines 4507–4509. The existing Quick Fix issue is DUEL001; this case independently loses a damage effect.

**Verification:** `horror_unsummon_native.py` / `horror-unsummon-original.json` execute native CastSpell commands on both originals and leave both armies empty. `horror_unsummon.gd` / `horror-unsummon-live.json` execute the public summon and unsummon in both mounted editions and leave the damaged Giant Bat alive. A second route, Global Unsummon (`GRUN`), is also directly reproduced in both editions: original kills the Bat before returning it; current returns it to its controller's hand. Final GRUN `0x006ccc50` calls the same leave dispatcher. All four live actions succeed without errors.

## LIFECYCLE-AURA-REVIVAL — An aura's temporary absence kills creatures before its source revives

**Priority:** P2. **Editions:** both, including Etherlords II 1.03.

When a creature carrying a toughness aura dies, the original completes the registered leave callbacks before the general lethal-state sweep. A Water Link can restore the aura's source in that interval. The implementation immediately checks the remaining army for lethal damage while removing the source, before Water Link can return it.

**Reproduce:** Own a Tick Queen (`TIQN`) with Water Link and a Tick Warrior (`TIWR`) carrying 2 damage. The Queen currently raises the Warrior above its printed 2 toughness. Cast Rift on the Queen.

**Original:** The Queen's aura temporarily disappears. The native recipient-detach callback checks strictly `toughness < damage`, so the Warrior at 2 toughness / 2 damage is left for the later state sweep. Water Link then returns the Queen and its aura. The Warrior survives with 2 damage and 4 toughness in EL1, or 3 toughness in EL2. **Current:** The immediate aura refresh kills the Warrior at equality before the Queen returns. It incorrectly remains in the graveyard.

**Original evidence:** EL1 Tick Queen recipient detach `0x00616990` and final EL2 `0x006dadd0` remove the source's modifier, then use a strict less-than check (final derived listing `build/audit-full/green/dec103/006dadd0.c:39`). The death dispatchers `0x006673a0` / `0x007513e0` complete the leave listeners, including Water Link resurrection, before the general cleanup. EL1's state cleanup `ghidra/duel/Etherlords.exe/0066a690.c` scans army0 then army1 and repeats while deaths occur; it is distinct from the recipient-detach callback.

**Implementation:** `game/src/duel/state.gd:4452` removes the source, then line 4457 calls `_refresh_armies()`. That function at lines 3030–3033 calls `_lethal()` at equality. Water Link is only processed afterward by `_kill()` at lines 4397–4425.

**Verification:** Fourteen native/live cases in `aura_revival_native.py`, `aura-revival-original.json`, `aura_revival.gd`, and `aura-revival-live.json`. Both Tick Queen cases and both Bee Queen (`BEQN`) cases show the same difference with Water Link. Bee Queen recipient detach is EL1 `0x006146c0` / final `0x006d8990`; those callbacks remove modifiers without an immediate lethal check. Their Bee Warrior recipient carries its printed 1 toughness as damage, survives the original linked Queen death, and dies in the current implementation. All seven controls without Water Link agree on death. EL1 Tick Worker and both Greater Fingus linked controls also agree on death, so the finding is not extended to those aura families. Retained damage is a prepared reachable board state; source summon, Water Link and Rift use public live casts. No live errors occurred. `focused-comparison.json` preserves the 4 mismatches / 10 matching controls.

## Completed stat and turn-end checks

- **Delusion / Alpha Strike priority:** final effective-stat recomputation `0x00718aa0`, lines 100–113, caps toughness with an even Delusion count and caps power after swapping with an odd count. This is equivalent to current cap-before-swap behavior. Ten native/live casts across both editions agree: `ALST→DELS` and reverse produce 1/4; adding Lesser Strength before or after produces 1/5; two Delusions plus Alpha Strike produce 4/1. This lead is rejected.
- **Full stat controls:** the ten ordering cases, four aura-arrival cases and four NoAffect cases total **18 matching native/live cases**, recorded in `lifecycle-controls-comparison.json`. The final recomputation's NoAffect gate precedes all modifier contributions, explaining why a future immune arrival stays unaffected even if an arrival callback constructs a modifier object.
- **End callback traversal:** EL1 `ghidra/duel/Etherlords.exe/006498a0.c:120` and final EL2 `0x00724700`, lines 118–159, use a visited set over the current global listener list. They repeatedly select the first still-present unvisited listener. Removing a pending effect prevents its callback; a newly added effect can receive a callback in the same turn end. Current `state.gd:3300` builds one fixed creation-sorted snapshot and checks that each target and effect still exists, so removal handling agrees but new effects are omitted. Green owner confirmed the player-visible consequence under **GREEN-MOBE-AURA**: Mother Bee dies to Suffocation Gas in its owner's turn end; the new death aura expires immediately in the original, but persists in the implementation. That finding owns this consequence.
- **Creature drain order:** native Mechozaurus parasite effects belong to that same listener sequence. Current `state.gd:3282` instead runs all parasites before `_turn_enchantments()`. Black owner confirmed **BLACK-PARASITE-ORDER** with Envenom, Iron Mechozaurus and Lifeguard, including a reversed-creation control. The separate Black report owns that consequence.
- **Expiry ownership:** temporary wall abilities use current holder control (final `0x006c6f10`); storm bonuses use original holder ownership (`0x006f5140`); the shared hero-effect family uses its caster's opposing turn (`0x00707b90`). These gates match current expiry choices. The per-card Red expiry review also includes Mana Vortex's final 1.03 caster-next-turn rule. Generic removal and dispel consequences remain cross-referenced to the Blue owner's shared review.

The focused reproduction scripts and results are preserved under `audit/evidence/red/`; its README gives commands and distinguishes executable probes from static final-version evidence. Large replay corpora and derived original-code listings remain in ignored research scratch.
