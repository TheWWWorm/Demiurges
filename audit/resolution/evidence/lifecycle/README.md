# Lifecycle integration proofs

These focused authored probes exercise an accepted spell whose target dies during ether payment through Ether Thorns and Redirection. They preserve the source executable results and both implementation states. No original code or assets are included.

The 16 cases cover both editions, CANV and PLMR, and four setups: War Banner with another Tick, Endurance of the Woods, Wall of Lava's +3 power ability, and Hellfire Wall's +3 toughness ability. The target starts one damage short of death. All precursor casts, wall abilities, and final casts are accepted.

The original keeps global modifiers on its retained object but removes personal temporary boosts. Before the integration followup, the implementation lost War Banner's race lookup after erasing the creature ID and retained wall boosts. Eleven cases differed; the five controls matched. All 16 match after the fix, as recorded in `comparison.json`.

`retained-targets-original.json` comes from the supplied inspection EL1 and EL2 **1.01** executable harnesses. The existing DUEL-002 and lifecycle audit records contain the final 1.03 source comparison; this file does not claim executable playback of 1.03.

Run the original probe in the existing inspection Python environment:

```powershell
wsl -d Ubuntu --exec env PYTHONPATH=/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection/oracle-env/lib/python3.12/site-packages python3 /mnt/c/projects/Demiurges/audit/resolution/evidence/lifecycle/retained_targets_native.py
```

`ETHERLORDS_INSPECTION` can override the inspection path. The probe writes the sibling original-result file. Run the implementation probe against the merged checkout:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path game --script ../audit/resolution/evidence/lifecycle/retained_targets_live.gd
```

It writes `retained-targets-after.json`. The pre-fix capture is retained separately and is not overwritten. The permanent assertions are in `tools/audit_lifecycle_check.gd`, which also covers Hunger mastery save/restore, expiry, later regeneration prevention, and malformed-save rejection.
