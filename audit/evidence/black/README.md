# Focused Black and shared-combat audit evidence

These are authored probe scripts and small JSON results. No game executable, original decompiled code, art or large baseline corpus is stored here. The original source/functions and the final Etherlords II 1.03 checks are cited in [the findings](../../black-findings.md).

The Python probes execute the supplied EL1 and EL2 **1.01** binaries through the existing inspection harness. The final **1.03** conclusions additionally use the explicit source comparisons in the findings; these results must not be relabelled as a 1.03 runtime run. The scripts use the supplied inspection path and its existing Unicorn/pefile environment.

Run an original probe from PowerShell, replacing `forest_native.py` with the desired script:

```powershell
wsl -d Ubuntu -- bash -lc 'PYTHONPATH=/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection/oracle-env/lib/python3.12/site-packages python3 -B /mnt/c/projects/Demiurges/audit/evidence/black/forest_native.py'
```

Run the matching live probe from `C:\projects\Demiurges`:

```powershell
& 'C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe' --headless --path game --script res://../audit/evidence/black/forest_live.gd
```

The live scripts mount the installed Steam game resources, build a small duel through `tools/duel_fixtures.gd`, invoke public cast/combat commands, and write adjacent result files. Their shared fixture/snapshot helpers are in `focused_base.gd`. The script names and outputs are paired as follows:

| Probe stem | Focus |
| --- | --- |
| `targeted` | Tap Life versus Energy Barrier, including one-health control |
| `focused` | Juryrig grave order, Fighter mastery overkill, Lifeguard/Velos Fatalism |
| `timing` | Enfeebled attacker retreat; both Velos under ordinary, Self Repair, Energy Barrier and Lifeguard damage |
| `forest` | Weakening an attacker before versus after declaration |
| `doom_order` | Forward versus reversed declarations before the shared combat-end destroy sweep |
| `parasite_order` | Envenom/Mechozaurus creation order with Lifeguard |
| `guard_retreat` | Rejected recall with a dependent guard and attack-order stability |
| `fatalism_plane` | Transfer Aspects moves Velos into the Plane before Fatalism |
| `bmwm_retort` | Mindwipe/Weakness reaction and specialization RNG interleaving (final-source-derived expectation) |

For `bmwm_retort`, run `bmwm_retort.gd` to collect the mounted current result, then run `python audit/evidence/black/bmwm_retort_expected.py` to reconstruct the exact final-source event ordering and assert the live-order control. This specific expectation is source-derived, not original 1.03 executable output. Its live script uses the project's existing `user://profiles.json` mount configuration.

`brrl-rmbd-{original,current}.json` contains the independent native-model auditor's Broken Reality forced-specialization cases and Mana Burn positive-hook controls. The original raw runs and full probe harness remain in `build/audit-full/native-model`; this small extraction retains both forced-success and forced-failure cases in both editions.

`manifest.json` identifies the retained files by SHA-256. Large cast, pair, ability and combat corpora remain ignored scratch under `build/audit-full/black`; their exact bounded scope and exclusions are recorded in `audit/coverage/black.json`.
