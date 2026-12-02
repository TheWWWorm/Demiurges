# Green audit evidence

These are authored focused probes and small recorded results. They contain no executable assets, extracted original code, or full oracle corpora. All work is read-only with respect to gameplay implementation.

## Dependencies and commands

Run the Godot probes from the repository root, with the installed editions specified in `profiles.json`:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path game --script ../audit/evidence/green/edges_live.gd
```

Replace the script name with `edges2_live.gd` through `edges7_live.gd` for the other groups. Each prints JSON records; the sibling `.jsonl` files preserve the observed results. Fixtures set up reachable duel states; commands under investigation use public `cast`, `use_ability`, and `end_phase` entry points. The temporary initial profiles and precursor casts are intentionally compact.

Native probes import the supplied inspection's `verify_native_*` harnesses. They execute EL1 and the inspection EL2 **1.01** executable. The audit separately reads final EL2 **1.03** callbacks; it does not treat 1.01 runtime parity as final-version proof. On this workstation:

```powershell
wsl -d Ubuntu -- bash -lc 'cd /mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection && PYTHONPATH=oracle-env/lib/python3.12/site-packages python3 -B /mnt/c/projects/Demiurges/audit/evidence/green/edges_native.py'
```

`ETHERLORDS_INSPECTION` overrides the inspection path. Reuse its existing Python/Unicorn environment. No original code or dependencies are vendored here.

## Case index

| Finding/check | Native probe | Live probe |
|---|---|---|
| HEAL payment order; MOBE stolen owner/later arrivals | `edges_native.py` | `edges_live.gd` |
| SPLK payment order | `splk_native.py` | `edges2_live.gd` |
| EL1 FTDS control membership | `ftds_native.py` | `edges2_live.gd` |
| TWST Lifeguard survivor; rejected dying-aura cases | `twister_native.py` | `edges3_live.gd` |
| GTRL overkill, shared DUEL-013 | `gtrl_native.py` | `edges3_live.gd` |
| CAFG self-target damage | `cafg_native.py` | `edges4_live.gd` |
| Plane target consumes Lifeguard | `plane_guard_native.py` | `edges5_live.gd` |
| FTDS skipped regeneration roll changes next GFNR result | `ftds_rng_native.py` | `edges6_live.gd` |
| MOBE own-turn expiry; recursive regeneration payment control | `edges7_native.py` | `edges7_live.gd` |
| Cheapest regeneration cost and copies | `vitality_native.py` | covered by live cost source/baselines |
| Rejected TRAD self-sacrifice aura-stat lead | `trad_native.py` | `edges4_live.gd` |

The focused `edges7` regeneration control leaves the target dead and mana0 in both implementations. EL1 health is [36,18] in both. Old EL2 is [36,18], mounted final EL2 is [36,16]: this is the intended 1.03 doubled Ether Chains reflection, not a new mismatch. Both consume the same RNG and keep the dead target removed.

Full Green corpus replays and derived source exports remain under ignored `build/audit-full/green/`. The public audit ledger lists all 146 card/edition records and source addresses. Baseline comparison totals and known historical-version exceptions are in `audit/green-findings.md`.
