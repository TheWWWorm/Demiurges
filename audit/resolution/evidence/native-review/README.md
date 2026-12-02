# Independent ABI 13 review

This review covers the native worker's `game/src/duel/combat_brain.gd` and `game/native/el_duel_brain.c` in `build/audit-fixes/worktrees/native`. It checks representation, exact enchantment choices, capacity reporting, and search-state persistence. It is separate from the original-game audit and does not establish that the combined gameplay fixes have passed final integration.

The retained [authored C probe](native_state_probe.c) includes the repository implementation at compile time. No original-game source, compiled code, or assets are copied here. [The captured result](results.json) records commands, source and adapter hashes, the probe hash, exit codes, and output. The checked representation has 12 integers per hero-effect record and 81 per creature under ABI 13.

## Review findings and their resolution

All six items below were reported to the native worker during development and are corrected in the version captured by `results.json`.

| Finding | Resolution and verification |
| --- | --- |
| Heuristic dispel choices still used a card/kind code and deduplicated unequal copies. This could omit the stronger second copy. | `dispel_choices` now emits `ENCH_TOKEN + instance.id`, as exhaustive enumeration already did. The probe creates two copies with the same code and unequal price/worth, verifies both survive enumeration, and verifies the stronger copy ranks first. This was an incomplete heuristic choice set, not a demonstrated exhaustive-proof error. |
| Successful Energy/Restoration mastery reuse cleared the aggregate used count while leaving the selected instance used. | `use_hero_ability` remembers the marked instance ID and clears that record on success. The probe tests successful Energy reuse with a second already-used copy, then dispels that exact second copy and checks the aggregate count. The corresponding Restoration branch shares the same correction. |
| `ench_price` combined trap fixed-kind 2 with boolean `||`, turning it into 1 and incorrectly rejecting Pale Weave copies. | The expression preserves fixed-kind 2. The probe verifies an Outer Strike remains unavailable to ordinary dispel but is available to the copy-target price check. |
| EL2 Cleanse counted only one forest per hero despite retaining multiple forest records. | The surcharge loop counts every removable forest instance. The probe casts a one-ether Cleanse on two forests and verifies three ether is spent. |
| Own-only hero stripping inferred the caster from the effect family. | `strip_hero_own` filters `HeroEnch.caster`. The probe removes self-cast Envenom while preserving an opponent-cast Energy on the same hero. |
| New hero-record/ID truncation set the native limit bit but omitted the adapter's named crowding diagnostics. | The adapter now appends `hero_enchantments` and `enchantment_ids` reasons. Source inspection verifies the metadata. The earlier omission was not demonstrated to bypass native proof limits. |

A transient overbroad edit also placed the mastery reuse variable in `drop_charm_record`; the worker corrected it before the retained compile. It is not a remaining defect.

## Checks that passed

- `copy_position` preserves active creature/enchantment records, the hero-effect array, new serial counters, and the fallen-hero state. Changes to 24 representative fields each alter `state_key`, including temporary members/flags/expiry metadata, listener and army order, base stats/flags/regeneration, and lifecycle dispatch state.
- ABI import preserves real enchantment IDs, creature listener order, base creature fields, and temporary member/expiry/flag metadata. The adapter and C layouts agree for these new fields.
- Hero-record and creature-enchantment capacity failures set `State.limit`; allocating an out-of-range enchantment ID also marks the state incomplete. The probe checks these three guards directly. Source review confirms imported overflow reaches the proof/fallback path and named adapter diagnostics.
- Exact tokens fit the retained 32-bit move fields and the 16-bit packed enchantment-choice portion. `ENCH_STRIDE` agrees between C command emission and Godot decoding. Search-state copying and hashing include the new fields; no persistence omission was found.
- Removing one of two independent Fly/Regeneration grants preserves the surviving grant. Removing the last removes the granted flag and regeneration price.
- Twelve Fatal Disease cases cover both RRTR/GFNR regeneration masteries, the ordinary lethal path in both editions, and EL2 Pale Revival's separate regeneration path. Disease leaves mastery credit unchanged; each nondiseased control consumes the quarter-chance credit and regenerates using its ordinary paid regeneration.
- A positive-health hero whose defeat flag is already latched consumes no protective-mastery credit and triggers no reflection, Lifeguard, or Lifetap. Its raw health still decreases; the check concerns reaction suppression and retained defeat, not immunity to numerical health updates. A non-fallen control consumes mastery credit and reports landed damage.
- Explicit personal temporary expiry modes (`until_turn_of` and `keeper`) survive the next turn's hero-ability reset, then expire at the correct following end. This covers the worker's final correction restricting that reset to `kind < HERO_ABILITIES`.

The initial review occurred while the worker was still completing separate Mystic/Weave heuristic branches and lifecycle mirrors. The retained result was subsequently regenerated against the final integration candidate, including the Fatal Disease gates and temporary-expiry reset correction; its exact hash is in `results.json`. The broader branch tests and full Godot/live integration remain the worker's and root's validation responsibility. This direct C probe does not substitute for those checks or certify that the candidate has been installed in the main checkout.

## Reproduce

From the repository root in PowerShell, with WSL GCC available:

```powershell
wsl gcc -std=c11 -O0 -pthread -DREVIEW_WORKTREE /mnt/c/projects/Demiurges/audit/resolution/evidence/native-review/native_state_probe.c -lm -o /mnt/c/projects/Demiurges/build/audit-fixes/review/native_state_probe
wsl /mnt/c/projects/Demiurges/build/audit-fixes/review/native_state_probe
```

Omit `-DREVIEW_WORKTREE` to check the integrated `game/native/el_duel_brain.c` once it contains ABI 13. Keep the executable under ignored `build/`; the evidence directory contains only authored source, review notes, and small result metadata.
