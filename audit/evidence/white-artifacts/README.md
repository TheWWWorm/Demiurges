# White spells and artifacts: focused evidence

These are authored reproductions and small captured results for [the findings](../../white-artifacts-findings.md). No original executable, asset or decompiled source is included. The full 1,088-case cast corpus, ability corpus and Ghidra exports remain in ignored `build/audit-full/white-artifacts`.

The Python probes import the supplied read-only inspection harness. Their EL1 observations execute the original EL1 binary; their EL2 observations execute **1.01**. Every EL2 finding also has final **1.03** source anchors in the findings document. A 1.01 observation alone is not claimed to establish the final behavior. The GDScript probes run the current implementation against the installed Steam game data. Some prepare equivalent battle states or clear sickness to represent a later ready turn; the effect under test then uses actual spells, artifact actions, abilities or phase changes.

| Finding / control | Original probe and captured result | Current probe and captured result |
| --- | --- | --- |
| Artifact ETEN return | `artifact_eten.py`, `artifact-eten-native.jsonl`; `return_paths.py`, `return-paths-native.jsonl` | `focused.gd`, `focused-live.json` |
| WNBL removal | `bless_cleanse.py`, `bless-cleanse-native.jsonl` | `focused.gd`, `focused-live.json` |
| WNBL Plane dormancy | `bless_plane.py`, `bless-plane-native.jsonl` | `bless_plane.gd`, `bless-plane-live.json` |
| Cruel while bright | Final1.03 callback `0x006fe620` | `cruel.gd`, `cruel-live-model.json` (live plus native model) |
| OST3 size under wards | `trap_cost.py`, `trap-cost-native.jsonl` | `last_batch.gd`, `last-batch-live.json` |
| Aspect Ward + Mana Thorns | `ward_thorns.py`, `ward-thorns-native.jsonl` | `ward_thorns.gd`, `ward-thorns-live.json` |
| Beacon + control | `beacon_control.py`, `beacon-control-native.jsonl` | `beacon_control.gd`, `beacon-control-live.json` |
| Cutter control return | `control_return.py`, `control-return-native.jsonl` | `control_return.gd`, `control-return-live.json` |
| Pale Warp ordering | `pale_warp.py`, `pale-warp-native.jsonl` | `pale_warp.gd`, `pale-warp-live.json` |
| Legal generated jammer controls | `jammer_abilities.py`, `jammer-abilities-native.jsonl` | `last_batch.gd`, `last-batch-live.json` |
| OEXC failure controls | `oexc_partial.py`, `oexc-partial-native.jsonl` | Existing live `recycle_error` prevalidation compared with those source cases |

`artifact_eten.py` includes target-enumerator output. Its direct executor can accept `PRFY` against `ETAM` despite NoTarget excluding that UI target; use the legal untargeted `CLSN` case in `return_paths.py` as the ETAM return proof. `PCDU` is a fixed-effect negative control. Jammer probes create the tokens through their actual traps, avoiding invalid zero-health cheat summons.

Run from `C:\projects\Demiurges` in PowerShell, replacing the probe filename as needed:

```powershell
& 'C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe' --headless --path C:/projects/Demiurges/game --script res://../audit/evidence/white-artifacts/pale_warp.gd
```

The GDScript files use the installed Steam paths shown in their `mount()` calls and replace their corresponding captured result when rerun. They depend on the repository's existing `tools/duel_fixtures.gd`; `cruel.gd` also uses `tools/duel_rules_check.gd` and the built native model.

To replay an original probe, the inspection directory and its existing Unicorn/PE dependencies must remain available:

```powershell
wsl -d Ubuntu -- env PYTHONPATH=/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection/oracle-env/lib/python3.12/site-packages python3 /mnt/c/projects/Demiurges/audit/evidence/white-artifacts/pale_warp.py
```

Python probes print one JSON observation per line and do not write into the original research directories. Source addresses in the findings can be reopened in the read-only final project `local/patch103/ghidra/El2v103`, program `Etherlords2.exe`.
