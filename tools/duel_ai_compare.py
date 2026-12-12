"""Play the working Smart AI (a) against the 0.41.1 Smart AI (b).

Use --a-dir or --b-dir for a trusted snapshot of the three AI scripts.
Both sides still use the same release rules and native engine.

Run from the checkout with --godot PATH --output NEW_DIRECTORY. Each
edition plays --pairs matched pairs. Use --jobs 2 for the shipped search
limits, or e.g. --jobs 32 --workers 1 --budget 100000 for a fixed-node run.
"""
import argparse
import concurrent.futures
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ("combat_search.gd", "combat_brain.gd", "practice_ai.gd")
RELEASE = "3e8c3046"


def stage(folder, output, args):
    # Both AIs need the same rules and native ABI. Namespace only the three
    # mutually referring AI scripts, keeping both opponents' caches private.
    commit = subprocess.check_output(["git", "rev-parse", RELEASE], cwd=ROOT, text=True).strip()
    archive = folder / "release.zip"
    subprocess.run(["git", "archive", "-o", archive, commit, "game"], cwd=ROOT, check=True)
    with zipfile.ZipFile(archive) as source:
        source.extractall(folder)
    game = folder / "game"
    (game / "comparison").mkdir()
    (folder / "tools").mkdir()
    for tool in ["duel_ai_bench.gd"] + (["duel_ai_compare_audit.gd"] if args.audit else []):
        shutil.copyfile(ROOT / "tools" / tool, folder / "tools" / tool)
    hashes, opponent = {}, {}
    for name in SOURCES:
        target = game / "src/duel" / name
        original = (args.b_dir / name if args.b_dir else target).read_bytes()
        opponent[name] = hashlib.sha256(original).hexdigest()
        text = original.decode("utf-8").replace("\r\n", "\n")
        for cls in ["ELCombatSearch", "ELCombatBrain", "ELPracticeAI"]:
            text = text.replace(cls, "Release" + cls)
        (game / "comparison" / name).write_bytes(text.encode("utf-8"))
        shutil.copyfile((args.a_dir or ROOT / "game/src/duel") / name, target)
        hashes[name] = hashlib.sha256(target.read_bytes()).hexdigest()
    metadata = dict(vars(args), release=commit, candidate=hashes)
    if args.b_dir:
        metadata["opponent"] = opponent
    (output / "run.json").write_text(json.dumps(metadata,
                                                  indent=2, default=str), encoding="utf-8")
    with (output / "import.txt").open("w") as log:
        subprocess.run([args.godot, "--headless", "--path", game, "--import"],
                       stdout=log, stderr=subprocess.STDOUT, check=True)
    return game


def run_shard(cmd, path):
    """Retry once if neither log contains anything beyond Godot's banner."""
    for attempt in range(2):
        with path.open("w") as log:
            result = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT,
                                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        if result.returncode == 0:
            return
        if attempt:
            result.check_returncode()
        logs = [p for p in (path, path.with_suffix(".engine")) if p.exists()]
        for p in logs:
            data = p.read_bytes().strip()
            if data and (not data.startswith(b"Godot Engine v") or len(data.splitlines()) != 1):
                result.check_returncode()
        for p in logs:
            p.rename(p.with_suffix(p.suffix + ".startup"))
        print(f"{path.stem} exited before benchmark output ({result.returncode}), retrying once", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--a-dir", type=Path, help="Trusted AI script directory for side A")
    parser.add_argument("--b-dir", type=Path, help="Trusted AI script directory for side B")
    parser.add_argument("--pairs", type=int, default=8)
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--workers", type=int)
    parser.add_argument("--budget", type=int, help="Override the position limit and disable the deadline unless --ms is set")
    parser.add_argument("--ms", type=int, help="Override the think deadline in milliseconds (0 disables it)")
    parser.add_argument("--seed", type=int, default=800)
    parser.add_argument("--audit", action="store_true")
    parser.add_argument("--moves", action="store_true", help="Log commands without changing search behavior")
    parser.add_argument("--edition", choices=["el1", "el2"], help="Limit the run to one edition")
    parser.add_argument("--only", help="Replay comma-separated pair numbers")
    for edition in ("el1", "el2"):
        parser.add_argument("--" + edition, type=Path)
    args = parser.parse_args()
    editions = [args.edition] if args.edition else ["el1", "el2"]
    shards, remainder = divmod(args.jobs, len(editions))
    if remainder or not 1 <= shards <= args.pairs:
        parser.error("Split --jobs evenly across editions with one to --pairs jobs per edition")
    if args.only is not None:
        selected = args.only.split(",")
        if any(not p.isdecimal() or not 0 <= int(p) < args.pairs for p in selected):
            parser.error("Each selected pair must be between zero and --pairs minus one")
        args.only = ",".join(str(int(p)) for p in selected)
        if {int(p) % shards for p in selected} != set(range(shards)):
            parser.error("Empty shard in --only selection. Reduce --jobs to one per edition")
    if args.budget is not None and args.budget < 1 or args.workers is not None and args.workers < 1:
        parser.error("--budget and --workers must be positive")
    if args.ms is not None and args.ms < 0:
        parser.error("--ms cannot be negative")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    overrides = []
    if args.budget:
        overrides += [f"engine_budget={args.budget}"]
    if args.ms is not None or args.budget:
        overrides.append(f"engine_ms={args.ms or 0}")
    if args.workers:
        overrides += [f"engine_workers={args.workers}"]
    smart = "smart" + (":" + ",".join(overrides) if overrides else "")
    with tempfile.TemporaryDirectory(prefix="duel_compare_") as folder:
        game = stage(Path(folder), output, args)

        def play(index):
            shard, which = divmod(index, len(editions))
            edition = editions[which]
            name = f"{edition}_{shard:03d}"
            cmd = [args.godot, "--headless", "--path", game, "--log-file", output / (name + ".engine"),
                   "--script", "../tools/duel_ai_bench.gd", "--", "--release", "--thinks",
                   f"--game={edition}", f"--seed={args.seed}", f"--pairs={args.pairs}",
                   f"--shard={shard}/{shards}", f"--a={smart}", f"--b={smart}", "--seconds=900"]
            if args.audit:
                cmd.append("--audit")
            if args.moves:
                cmd.append("--moves")
            if args.only is not None:
                cmd.append(f"--only={args.only}")
            if getattr(args, edition):
                cmd.append(f"--{edition}={getattr(args, edition)}")
            path = output / (name + ".log")
            run_shard(cmd, path)
            log = path.read_text(encoding="utf-8", errors="replace")
            if "ERROR:" in log or "RESULT " not in log:
                raise RuntimeError(f"Check {path}")
            print(name, next(line for line in log.splitlines() if line.startswith("RESULT ")), flush=True)

        with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
            list(pool.map(play, range(args.jobs)))


if __name__ == "__main__":
    main()
