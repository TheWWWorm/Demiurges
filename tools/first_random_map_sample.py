"""Check a few installed Etherlords I maps in parallel."""

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import json
import os
from pathlib import Path
import statistics
import subprocess
import sys
import tempfile
import time


ROOT = Path(__file__).resolve().parents[1]
CASES = (
    "frontier:212:96",
    "frontier:sweep-7:64",
    "peninsulas:sweep-8:64",
    "archipelago:sweep-0:96",
    "inland_sea:sweep-0:96",
    "delta:sweep-0:64",
    "ring:c3:96",
    "quick:c3:64",
)
# These four-player openings fit on their first layout. The longer sample
# above also exercises retries on crowded islands and contestable prizes.
QUICK_CASES = ("frontier:sweep-6:64", "delta:sweep-8:64", "archipelago:sweep-7:96")


def sample(args, case, log, reference=None):
    command = [
        args.godot, "--headless", "--path", "game", "--log-file", str(log),
        "--script", "../tools/first_random_map_check.gd", "--",
        "--only=sample", "--case=" + case,
    ]
    if args.el1:
        command.append("--el1=" + str(args.el1.resolve()))
    if args.repeat:
        command.append("--repeat")
    version, scenery = args.version, args.scenery
    if reference is not None:
        # Older reports came from the sampler that always used v18.
        if version is None:
            version = reference.get("version", 18)
        if scenery is None:
            scenery = reference.get("scenery")
    if version is not None:
        command.append(f"--version={version}")
    if scenery is not None:
        command.append(f"--scenery={scenery}")
    result = subprocess.run(
        command, cwd=ROOT, timeout=args.timeout, stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace",
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
    )
    output = result.stdout
    records = [line[7:] for line in output.splitlines() if line.startswith("SAMPLE ")]
    expected = 2 if args.repeat else 1
    if (result.returncode or "ERROR:" in output or "FAIL:" in output
            or f"{expected} generated maps, 0 failure(s)" not in output or len(records) != 1):
        raise ValueError(output.strip() or f"Godot exited with {result.returncode}")
    row = json.loads(records[0])
    if (row["case"] != case or not row["hash"] or not row["cells"]
            or (version is not None and row["version"] != version)
            or (scenery is not None and row["scenery"] != scenery)
            or len(row["cells"]) != len(row["visits"]) or len(row["free"]) != len(row["visits"])
            or not row["creatures"] or not row["sites"] or "mine_gap" not in row):
        raise ValueError("Missing or incomplete map report")
    row["site_gap"] = max(row["visits"]) - min(row["visits"])
    if args.max_site_gap is not None and row["site_gap"] > args.max_site_gap:
        raise ValueError(f"Free sites {row['visits']} differ by more than {args.max_site_gap}")
    if args.max_free_prizes is not None and row["free_prizes"] > args.max_free_prizes:
        raise ValueError(f"{row['free_prizes']} free Rare or Unique shops and artifacts exceed {args.max_free_prizes}")
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cases", nargs="*", metavar="preset:seed:size",
                        help="Override the default samples")
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"),
                        help="Godot executable (use the console binary on Windows)")
    parser.add_argument("--el1", type=Path, help="Override the installed EL1 profile")
    parser.add_argument("--jobs", type=int, default=len(CASES))
    parser.add_argument("--version", type=int, help="Generator version, defaults to the current release")
    parser.add_argument("--scenery", choices=(0, 1, 2), type=int, help="Override the preset's scenery level")
    parser.add_argument("--quick", action="store_true",
                        help="Check three short land, river and island recipes")
    parser.add_argument("--repeat", action="store_true",
                        help="Build each recipe twice and require identical fingerprints")
    parser.add_argument("--timeout", type=int, default=120, help="Seconds per map")
    parser.add_argument("--max-site-gap", type=int, help="Limit the gap in all sites reachable before combat")
    parser.add_argument("--max-free-prizes", type=int,
                        help="Limit free Rare or Unique shops and artifacts on each map")
    parser.add_argument("--json", type=Path, help="Write timings and full fingerprints")
    parser.add_argument("--match", type=Path, metavar="REPORT",
                        help="Require the same maps as a saved JSON report and compare timings")
    args = parser.parse_args()
    if args.quick and args.cases:
        parser.error("choose either --quick or explicit recipes")
    if args.quick:
        args.cases = QUICK_CASES
    if args.jobs < 1 or args.timeout < 1:
        parser.error("--jobs and --timeout must be positive")
    if args.max_site_gap is not None and args.max_site_gap < 0:
        parser.error("--max-site-gap cannot be negative")
    if args.max_free_prizes is not None and args.max_free_prizes < 0:
        parser.error("--max-free-prizes cannot be negative")
    baseline = {}
    if args.match:
        if args.json and args.json.resolve() == args.match.resolve():
            parser.error("--json would overwrite the reference report")
        try:
            previous = json.loads(args.match.read_text(encoding="utf-8"))
            baseline = {r["case"]: r for r in previous}
            if (not baseline or len(baseline) != len(previous)
                    or not all(isinstance(case, str) and case and r["hash"] and r["ms"] > 0
                               and type(r.get("version", 18)) is int and r.get("version", 18) >= 18
                               and type(r.get("scenery", 1)) is int and r.get("scenery", 1) in (0, 1, 2)
                               for case, r in baseline.items())):
                raise ValueError("expected one measurement per recipe")
        except (OSError, ValueError, TypeError, KeyError) as exc:
            parser.error(f"invalid reference report {args.match} ({exc})")
        for case in args.cases:
            if case not in baseline:
                parser.error(f"{case} is missing from {args.match}")
    cases = args.cases or list(baseline) or CASES
    if len(set(cases)) != len(cases):
        parser.error("supply each recipe once, or use --repeat to check reproducibility")
    rows = []
    start = time.monotonic()
    with tempfile.TemporaryDirectory() as folder, ThreadPoolExecutor(args.jobs) as pool:
        tasks = {pool.submit(sample, args, case, Path(folder) / f"{i}.log", baseline.get(case)): case
                 for i, case in enumerate(cases)}
        for task in as_completed(tasks):
            try:
                row = task.result()
            except (OSError, ValueError, KeyError, subprocess.TimeoutExpired) as exc:
                print(f"FAIL {tasks[task]}\n{exc}", file=sys.stderr, flush=True)
                continue
            if baseline and row["hash"] != baseline[row["case"]]["hash"]:
                print(f"FAIL {row['case']} changed fingerprint to {row['hash']}",
                      file=sys.stderr, flush=True)
                continue
            rows.append(row)
            docks = f"  harbors {row['harbors']}" if row["harbors"] else ""
            cover = f"  cover {row['cover']:.1f}%" if "cover" in row else ""
            print(f"{row['case']:<30} {row['ms'] / 1000:5.1f}s  {row['hash'][:12]}  "
                  f"v{row['version']}  scenery {row['scenery']}{cover}  "
                  f"gates {row['gates']:2}  mine gap {row['mine_gap']:2}  "
                  f"free prizes {row['free_prizes']}  rare portals {row['rare_portals']}  "
                  f"home {row['free']}  all {row['visits']}  cells {row['cells']}{docks}", flush=True)
    print(f"{len(rows)}/{len(cases)} passed in {time.monotonic() - start:.1f}s")
    if rows:
        close = sum(r["close"] for r in rows) / sum(r["creatures"] for r in rows)
        cells = statistics.median(n for r in rows for n in r["cells"])
        adjacent = sum(r["adjacent"] for r in rows) / sum(r["sites"] for r in rows)
        print(f"{close:.1%} of creatures within three cells, {adjacent:.1%} of sites "
              f"within one empty cell, median clearing {cells:g} cells")
        if baseline:
            old = statistics.median(baseline[r["case"]]["ms"] for r in rows)
            new = statistics.median(r["ms"] for r in rows)
            print(f"{len(rows)} matching fingerprints, median generation "
                  f"{old / 1000:.1f}s -> {new / 1000:.1f}s ({new / old - 1:+.1%})")
    # A partial report would silently omit the failed recipes on the next --match.
    if len(rows) != len(cases):
        return 1
    if args.json:
        try:
            args.json.write_text(json.dumps(sorted(rows, key=lambda r: r["case"]), indent=2)
                                 + "\n", encoding="utf-8")
        except OSError as exc:
            parser.error(f"cannot save report {args.json} ({exc})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
