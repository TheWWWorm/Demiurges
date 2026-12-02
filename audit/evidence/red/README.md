# Focused Red audit evidence

These are authored reproduction scripts and small results for the findings in [red-findings.md](../../red-findings.md) and [red-lifecycle-notes.md](../../red-lifecycle-notes.md). No original executable, asset or decompiled source is copied here. Large baseline corpora remain in ignored `build/audit-full/red/`.

`manifest.json` records SHA-256 checksums for the 44 preserved scripts/results. `focused-comparison.json` summarizes the aura revival controls and the 18 passing stat, immunity and arrival cases.

## Evidence and limits

Native scripts import the supplied inspection's `verify_native_spell_casts`, creature-ability or specialization harness. They execute the original duel logic with allocator/presentation substitutions. The `el1` image is the original EL1 executable; the ordinary `el2` runtime is the inspection's 1.01 executable. The reports separately cite the final EL2 1.03 instructions that preserve or change the relevant behavior. A full 1.03 runtime replay is not claimed. `orsh_stasis_native.py` instead executes the actual 1.03 channel setter in a bounded Unicorn probe and stops before allocation on the non-Stasis control.

Live `.gd` scripts build reachable prepared states using `tools/duel_fixtures.gd` and use the public `cast`, `use_ability`, attack or phase APIs for the action under test. Some starting damage, mana, hand and book values are set directly to make the case deterministic. Results include action acceptance and event history where it proves ordering.

| Finding | Original evidence | Live reproduction and result |
|---|---|---|
| RED-BRGR-ORDER | Final 1.03 source at `0x006fc040`; no full 1.03 replay | `brgr_order.gd`, `brgr-order-live.json` |
| RED-WLIF-PAYMENT | `wlif_order_native.py`, `wlif-order-original.json`; final ability `0x006efe90` | `order_probes.gd`, `order-probes-live.json` |
| RED-ORSH-STASIS | `orsh_stasis_native.py`, `orsh-stasis-setter-native.json`; final ability `0x006ee620` | ORSH cases in `order_probes.gd`, `order-probes-live.json` |
| RED-ANHL-SNAPSHOT | `anhl_snapshot_native.py`, `anhl-snapshot-original.json`; final `0x006f9f90` | `anhl_snapshot.gd`, `anhl-snapshot-live.json` |
| RED-DEATH-ORDER | Final 1.03 listener dispatcher `0x007513e0`, BATT `0x006ed030`, BASO `0x006fc640` | BATT/BASO/WEAK case in `rbtd_batt.gd`, `rbtd-batt-live.json` |
| RED-KBEL-PLANE | Final explicit Plane guard `0x006ee000`; normal Ether control | `rally_plane.gd`, `rally-plane-live.json` |
| RED-DSIG-PAYMENT | `dsig_payment_native.py`, `dsig-payment-original.json`; final `0x006f2e70` | `dsig_payment.gd`, `dsig-payment-live.json` |
| LIFECYCLE-WKHR-ORDER | `horror_link_native.py`, `horror-link-order-original.json`; final dispatcher `0x007513e0` | `horror_link.gd`, `horror-link-order-live.json` |
| LIFECYCLE-WKHR-UNSUMMON | `horror_unsummon_native.py`, `horror-unsummon-original.json`; UNSM and GRUN in both editions | `horror_unsummon.gd`, `horror-unsummon-live.json` |
| LIFECYCLE-AURA-REVIVAL | `aura_revival_native.py`, `aura-revival-original.json`; 4 Queen mismatches / 10 controls | `aura_revival.gd`, `aura-revival-live.json` |
| Shared DUEL013, RBTD branch | `rbtd_native.py`, `rbtd-overkill-original.json` | RBTD cases in `rbtd_batt.gd`, `rbtd-batt-live.json` |

The original-linked Tick Queen and Bee Queen cases preserve their damaged recipient; the live implementation kills it. Unlinked Queens, linked/unlinked EL1 Tick Worker and linked/unlinked Greater Fingus are matching controls. The report does not generalize the defect to those latter aura families.

The initial `horror_link.gd` execution emitted an unrelated pre-existing render-script parse error, but completed all accepted gameplay actions and both snapshots. The later unsummon, aura-revival and lifecycle-control runs were clean. No gameplay file was changed for this audit.

## Reproduce one live case

From the repository root in PowerShell, with the mounted Steam installs used by this workspace:

```powershell
& 'C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe' --headless --path C:\projects\Demiurges\game --script C:\projects\Demiurges\audit\evidence\red\aura_revival.gd
```

Replace the script name with another `.gd` above. Scripts save their JSON beside themselves under `audit/evidence/red/`. Run one Godot process at a time.

## Reproduce one native case

The supplied source root is `/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection` inside Ubuntu WSL. Its existing `oracle-env` supplies `unicorn` and `pefile`.

```powershell
wsl -d Ubuntu -- bash -lc 'PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection/oracle-env/lib/python3.12/site-packages python3 /mnt/c/projects/Demiurges/audit/evidence/red/aura_revival_native.py'
```

The Orc Shaman bounded helper additionally requires the supplied sibling `etherlords/local/patch103/gog_en/Etherlords2.exe`. The scripts retain explicit workspace/install paths so the exact recorded environment is clear.

## Passing shared controls

`stat_order_native.py`, `unaffected_arrival_native.py`, `arrival_aura_native.py`, and `lifecycle_controls.gd` cover 18 matching cases across both editions. Their JSON results and `lifecycle-controls-comparison.json` are preserved here. These verify Delusion/Alpha Strike priority, immunity for future aura arrivals and construction with a self aura under Immolation; they are controls, not additional defects.
