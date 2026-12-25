"""Run reproducible, paired Allods duels on mounted copies of the game.

python tools/allods_balance.py --godot <executable> --with-lia --workers 4
Uses the player's existing installation settings. Logs contain commands and
numbers only. Never distribute game archives or card captures.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import itertools
import json
import os
from pathlib import Path
import random
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
CODES = "GRBU"
HOSTS = ["PName" + f + tier for f in CODES for tier in ("2", "3", "4", "5", "52")]
BASICS = ["PName" + f + "SD" for f in CODES]


def fixtures(args):
    rng = random.Random(args.seed)
    books = [f"D{i:02}" for i in range(1, 15 if args.with_lia else 12)]
    for mode in args.modes:
        for i in range(args.seeds):
            if mode == "starter":
                cases = itertools.product(["D00"], BASICS)
            elif mode == "suggested":
                source = (ROOT / "game/src/allods/data.gd").read_text(encoding="utf-8")
                rivals = json.loads(source.split("const RIVALS := ",1)[1].splitlines()[0])
                cases = sorted({tuple(sorted((b, rivals[b]))) for b in books})
            elif mode in ("cross","mirror"):
                cases = itertools.combinations(books, 2)
            elif mode in ("control", "basic"):
                cases = itertools.combinations(BASICS, 2)
            elif mode in ("originals", "peers"):
                cases = ((a, b) for a, b in itertools.combinations(HOSTS, 2)
                         if a[5]!=b[5] and a[6:] == b[6:])
            elif mode == "trace":
                cases = [(args.left, args.right)]
            else:
                cases = itertools.product(books, HOSTS)
            shared = rng.randrange(1, 2**31) if args.shared_seeds else None
            for a, b in cases:
                seed = args.seed if mode=="trace" and i==0 else (shared or rng.randrange(1, 2**31))
                if args.pairs and f"{a}-{b}" not in args.pairs:
                    continue
                if args.books and a not in args.books and b not in args.books:
                    continue
                if args.opponents and b not in args.opponents:
                    continue
                tier = 0 if mode in ("shipped", "starter") else args.level
                if mode in ("control", "basic"):
                    tier = 1 if args.edition == ["el1"] else 4
                yield [a, b, seed, "shipped" if mode == "starter" else
                       ("even" if mode == "originals" else mode), tier]


def run(job):
    exe, config, target, logfile = job
    flags = getattr(subprocess, "CREATE_NO_WINDOW", 0) | getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0)
    # A separate log avoids rotating the running game's Godot log.
    cmd = [exe, "--headless", "--log-file", str(logfile.with_suffix(".godot.log")),
           "--path", str(ROOT / "game"), "--quit-after", "10",
           "--script", str(ROOT / "tools/allods_balance.gd"), "--", str(config), str(target)]
    with logfile.open("w", encoding="utf-8") as log:
        proc = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT,
                              cwd=ROOT, creationflags=flags)
    text = logfile.read_text(encoding="utf-8", errors="replace")
    if proc.returncode or "SCRIPT ERROR" in text or "ERROR:" in text or "finished" not in text:
        raise RuntimeError(f"{logfile}\n{text[:1500]}")
    return target


def report(rows):
    for game in sorted({r["edition"] for r in rows}):
        matched = [r for r in rows if r["edition"] == game]
        print(game, len(matched), "duels,", sum(r["cap"] for r in matched), "capped")
        for mode in sorted({r["mode"] for r in matched}):
            group = [r for r in matched if r["mode"] == mode]
            names = sorted({r[seat] for r in group for seat in ("left", "right")})
            if any(k.startswith("D") for k in names):
                names = [k for k in names if k.startswith("D")]
            print("  " + mode)
            for book in names:
                sides = [(r, side) for r in group for side, seat in enumerate(("left", "right"))
                         if r[seat] == book]
                total = max(1, sum(r["starts"][i] for r, i in sides))
                print(f"{book:10} {len(sides):5} "
                      f"wins {sum(r['winner']==i for r,i in sides)/len(sides):5.1%} "
                      f"turns {statistics.median(r['turns'] for r,i in sides):4.1f} "
                      f"idle {sum(r['idle'][i] for r,i in sides)/total:5.1%} "
                      f"choices {sum(r['options'][i] for r,i in sides)/total:5.1%}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT","godot"))
    parser.add_argument("--edition", nargs="+", choices=("el1","el2"), default=["el1","el2"])
    parser.add_argument("--with-lia", action="store_true")
    parser.add_argument("--seed", type=int, default=482133)
    parser.add_argument("--seeds", type=int, default=1)
    parser.add_argument("--level", type=int, default=8)
    parser.add_argument("--budget", type=int, default=80)
    parser.add_argument("--limit", type=int, default=80)
    parser.add_argument("--workers", type=int, default=2)
    parser.add_argument("--batch", type=int, default=16,
                        help="Maximum number of paired fixtures for one Godot worker before picking up another batch")
    parser.add_argument("--modes", choices=("starter","shipped","cross","mirror","even","plain","originals","control","basic","peers","suggested","trace"),
                        nargs="+", default=["starter","shipped"])
    parser.add_argument("--shared-seeds", action="store_true", help="Use the same seed across selected pairs for each repetition")
    parser.add_argument("--books", nargs="+")
    parser.add_argument("--pairs", nargs="+", help="Only named fixtures, for example D02-D04 D01-D11")
    parser.add_argument("--opponents", nargs="+", help="Only these right-seat book or preset IDs")
    parser.add_argument("--left", default="D02")
    parser.add_argument("--right", default="D03")
    parser.add_argument("--smart", action="store_true", help="Use the smarter search on both sides at --budget positions")
    parser.add_argument("--traces", action="store_true")
    parser.add_argument("--verify", action="store_true", help="Reload a JSON save after each turn and compare the position")
    parser.add_argument("--tuning", type=Path, help="Optional isolated test overrides for costs, stats or swaps")
    parser.add_argument("--out", type=Path, default=ROOT/"build"/"allods"/time.strftime("%Y%m%d-%H%M%S"))
    args=parser.parse_args()
    plan=list(fixtures(args))
    if args.pairs:
        missing = set(args.pairs) - {f"{a}-{b}" for a, b, *_ in plan}
        if missing:
            parser.error(f"Pair unavailable in this mode or order: {', '.join(sorted(missing))}")
    if len(set(args.modes))!=len(args.modes) or len(set(args.edition))!=len(args.edition):
        parser.error("Pass each mode and edition once.")
    if not plan or min(args.workers, args.budget, args.limit, args.seeds, args.batch)<1 or not 1<=args.level<=20:
        parser.error("Choose at least one pair, positive counts and budgets, and a legal level.")
    out=args.out.resolve()
    out.mkdir(exist_ok=False,parents=True)
    # Keep a versioned, path-free record of the tested rules, books and seeds.
    # This also identifies unfinished or mixed runs when building a report.
    sources = ("game/src/allods/data.gd", "game/src/allods/profile.gd", "game/src/allods/runes.gd", "game/src/allods/duel.gd",
               "game/src/duel/state.gd", "game/src/duel/combat_search.gd", "tools/allods_balance.gd")
    tags = {f: hashlib.sha256((ROOT/f).read_bytes().replace(b"\r\n", b"\n")).hexdigest() for f in sources}
    # Keep the published books and opponent suggestions beside the sample.
    # This file is read as text by the reporter, never executed.
    (out/"catalog.gd.txt").write_bytes((ROOT/"game/src/allods/data.gd").read_bytes())
    info = {k:v for k,v in vars(args).items() if k not in ("godot", "out", "tuning")}
    info.update(files=tags, expected=len(plan)*len(args.edition)*2, overrides=bool(args.tuning))
    (out/"run.json").write_text(json.dumps(info, indent=2)+"\n", encoding="utf-8")
    # Keep both starts together. Interleave editions and give large series
    # several small batches so long games cannot strand an entire worker.
    jobs = []
    parts = min(len(plan), max((len(plan) + args.batch - 1) // args.batch,
                              (args.workers + len(args.edition) - 1) // len(args.edition)))
    random.Random(args.seed + 1).shuffle(plan)
    tuning = json.loads(args.tuning.read_text(encoding="utf-8-sig")) if args.tuning else {}
    for k in range(parts):
        for game in args.edition:
            group = plan[k::parts]
            if game == "el1" and any(m in args.modes for m in ("control", "basic")):
                group = [[*x[:4], 1] if x[3] in ("control", "basic") else x for x in group]
            config = out / f"{game}-{k:02}.json"
            settings = dict(edition=game, budget=args.budget, limit=args.limit,
                            with_lia=args.with_lia, smart=args.smart, verify=args.verify,
                            traces=args.traces or args.modes == ["trace"], jobs=group, tuning=tuning)
            config.write_text(json.dumps(settings), encoding="utf-8")
            jobs.append((args.godot, config, config.with_suffix(".jsonl"), config.with_suffix(".log")))
    target_count = len(plan) * len(args.edition) * 2
    print(out,target_count,"duels,",len(jobs),"shards",flush=True)
    rows=[]
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as executor:
        for done in concurrent.futures.as_completed([executor.submit(run, job) for job in jobs]):
            path = done.result()
            rows.extend(map(json.loads, path.read_text(encoding="utf-8").splitlines()))
            print(path.name, len(rows), "/", target_count, flush=True)
    if len(rows)!=target_count or any("error" in r for r in rows):
        sys.exit("Incomplete result")
    report(rows)
    if any(r["cap"] for r in rows):
        sys.exit("One or more duels reached the step or turn limit")


if __name__=="__main__":
    main()
