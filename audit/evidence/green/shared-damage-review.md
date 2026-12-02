# Shared creature damage, regeneration and dissipation review

Implementation scope: `game/src/duel/state.gd:4160–4253` and its relevant callers. This review supplements the per-card Green ledger and the shared combat/death work by the other agents.

Original anchors, relative to the supplied inspection root unless identified as workspace exports:

- EL1 generic damage: `ghidra/duel/Etherlords.exe/006685f0.c`; regeneration price `0x0063f6d0–0x0063f7c2`; Complicity notification `0x00669a10–0x00669bb8`. The last two were read directly from the executable using Capstone.
- Final EL2 1.03: `build/audit-full/shared/dec103/00752b30.c` (damage), `00718290.c` (regeneration price), `00754540.c` (Complicity), `00750540.c` (aspect transition), `007559b0.c` (combat withdrawal), `00718aa0.c` (effective modifiers). These derive from `../local/patch103/gog_en/Etherlords2.exe`.
- Final combat damage uses separate `007278a0`, `00727a10`, `00727d20` in `build/audit-full/black/decomp103/` and `0071d190` in shared exports. Black owner reviewed these and the full controller `007224e0`.

## Compared behavior

- Removed/dead creatures ignore further normal damage. NoAffect suppresses noncombat damage. Plane suppresses it unless the caller explicitly bypasses Plane. A sentinel lethal hit bypasses Energy Barrier and converts to remaining toughness after prevention. Positive damage updates both damage and the hit marker before damage callbacks.
- Final EL2 still consumes Lifeguard after Plane/NoAffect reduce the hit to zero. Current's early Plane return differs: **GREEN-PLANE-GUARD**, with a legal Pale Warlock/Lifeguard/dissipate/Fury of Nature proof. Barrier-absorbed hits already reach the current Lifeguard check; this is not reported as another defect.
- Damage reaction dispatch occurs before lethal recovery. Native callback-kind flags govern Pain Link; shared backlash/kind issues are root's **DUEL-012**, not a second Green finding. Combat guard callbacks return before secondary effects; **DUEL-010** remains Black/root-owned.
- The effective regeneration price is the lowest positive printed/granted cost. Two Vitality copies do not add their prices; Treant Sapling retains cheaper cost1 under Vitality, while an ordinary Tick pays2 with one or two copies. Original focused cases are retained in `vitality_native.jsonl`.
- NoRegen is checked before Rat/Fingus mastery. Current Fatal Disease implements the restriction through a later owner/global gate, causing **GREEN-FTDS-ROLL**; EL1 frozen modifier membership after control transfer also causes **GREEN-FTDS-CONTROL**. Twister's fixed NoRegen marker is separately represented in current flag evaluation.
- Successful regeneration heals each hero by5 per Complicity copy, then pays ether, then clears damage. Free mastery regeneration costs0 and causes no ether-spend damage. The source compares available ether before payment. Current uses the same successful-regeneration ordering.
- A focused nested-payment test damages a Treant with a Spore Fingus; regeneration payment triggers Mana Thorns, Ether Chains, Wrath backlash, and another hit before the outer regeneration clears damage. Both originals and live exhaust the two ether, kill the Treant, and do not resurrect it when the outer frame resumes. Complicity heals before each payment. Results and known EL2 reflection-version difference are documented in the evidence README.
- Final1.03 successful noncombat regeneration withdraws the creature through `007559b0`; EL1's declaration retention is edition-specific and matches current's conditional withdrawal. Combat/ability baseline scenarios cover the observable difference.
- If paid/mastery regeneration fails, final1.03 may dissipate a bright Pale creature through `00750540`; the source checks aspect/lock restrictions and pays the aspect costs before the transition. A successful transition clears damage/destruction state, rests the creature, and withdraws it. A failed transition performs death. The related Pale control/return callbacks are covered by White/Blue owners; no additional dissipation-order defect was established here.
- Effective stats skip coloured modifiers in Plane, skip modifiers under NoAffect, apply Delusion before the Alpha Strike cap, and convert effective NoRegen to a forbidden regeneration price. Existing modifier/lifecycle findings remain recorded under their own owners; this review does not infer a defect from an internal intermediate value alone.

## Limits

The focused original runtime is EL1 and EL2 1.01; final1.03 behavior is independently anchored in the above callbacks. Shared source closure and scenario checks are not a formal proof over every reachable combination. No unresolved source gap remains for this assigned function group.
