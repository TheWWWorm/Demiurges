# Focused Blue audit evidence

These are authored reproduction scripts and compact captured outcome fields for BLUE-001 through BLUE-009. No original executable, decompiled source, game asset, dependency, or large oracle corpus is copied here. [results.json](results.json) records the relevant fields from the successful runs on 2026-12-02; the finding descriptions and original function addresses are in [blue-findings.md](../../blue-findings.md).

The original runtime harness executes EL1 and EL2 **1.01**. Final EL2 **1.03** behavior was verified separately against the callback addresses in the findings. These scripts must not be pointed at the 1.03 executable without adapting the harness addresses.

Run from the repository root in PowerShell. Native scripts require the supplied inspection tree, its `verify_native_*.py` helpers, and Python packages `unicorn`, `pefile`, and `capstone`. They first try the existing ignored audit dependency directory and also work when those packages are installed in the selected Python environment. The default source path is the user-provided WSL path; set `$env:ETHERLORDS_INSPECTION` to override it.

```powershell
python -B audit/evidence/blue/native_candidates.py
& 'C:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' --headless --path game --script res://../audit/evidence/blue/live_candidates.gd
```

Substitute the corresponding native/live script pair from this table. Run one Godot process at a time. Live scripts mount the existing Steam installations of Etherlords and Etherlords II and use the repository's `tools/duel_fixtures.gd` for board setup. They perform the stated effect commands on that board. Outputs go to ignored `build/audit-full/blue/`; the checked-in `results.json` is the captured audit record.

| Findings | Original script | Current implementation script |
| --- | --- | --- |
| BLUE-001–004 | `native_candidates.py` | `live_candidates.gd` |
| BLUE-005 | `native_rouse_plane.py` | `live_rouse_plane.gd` |
| BLUE-006 | `native_wtlk_mastery.py` | `live_wtlk_mastery.gd` |
| BLUE-007 | `native_cleanse_order.py` | `live_cleanse_order.gd` |
| BLUE-008 and preservation/expiry controls | `shared_removal_native.py` | `shared_removal_live.gd` |
| BLUE-009 and four removal-route controls | `native_pale_dispel.py` | `live_pale_dispel.gd` |

Entity IDs differ between native and live fixtures; compare the named creature and its state. In the Rouse case the live attack command returns false after the spirit is already assigned as a compulsory Berserk attacker; the captured `attacking` field distinguishes this from the original resting spirit's rejected attack. The warded-Tick variant of BLUE-002 has a source-backed original eligibility check and a live rejection; the discounted-Lamia variant has both native and live executions.
