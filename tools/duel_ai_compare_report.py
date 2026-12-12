"""Compare A (new) with B (shipped) from duel_ai_bench.gd --thinks logs.

    python tools/duel_ai_compare_report.py logs --el1-pairs 100 --el2-pairs 100

Use filenames el1_*.log and el2_*.log. Pair numbers start at zero. Expected
counts default to run.json from duel_ai_compare.py, or the largest observed
pair number plus one. Use --partial to include finished pairs from live logs.
Pass multiple folders to combine independent runs with the same AI and limits.
"""
import argparse
import json
import math
import re
import statistics
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path


GAME = re.compile(
    r"GAME pair=(\d+) swap=([01]) (.+\(\d+\) vs .+\(\d+\)) seed=(\d+) "
    r"winner=(a|b|draw) rounds=(\d+)(?: ended=(rounds|time|won))?"
)
RESULT = re.compile(r"RESULT a=(\d+) b=(\d+) draw=(\d+)")
THINK = re.compile(r"THINK ([ab]) count=(\d+)\b.*")
THINKS = re.compile(r"THINKS ([ab]) (\d+(?:,\d+)*)")
TRADE = re.compile(r"TRADE ([ab]) futile=(\d+) trade=(\d+) chump=(\d+)")
AUDIT = re.compile(r"AUDIT r\d+ ([ab]) (futile|trade|chump) .+")
BLOCK_HP = re.compile(r"#\d+ \S+ \(own HP ([+-]\d+), enemy HP ([+-]\d+) vs skipping this block\)")
LABELS = {"a": "A (new)", "b": "B (shipped)"}


@dataclass
class Shard:
    games: dict = field(default_factory=dict)
    thinks: dict = field(default_factory=dict)
    trades: dict = field(default_factory=dict)
    flagged_games: Counter = field(default_factory=Counter)
    blockers: Counter = field(default_factory=Counter)


def read_shard(path, partial):
    shard = Shard()
    result = None
    decisions = {}
    events = Counter()
    current_game = set()
    data = path.read_bytes()
    encoding = "utf-16" if data.startswith((b"\xff\xfe", b"\xfe\xff")) else "utf-8-sig"
    for number, line in enumerate(data.decode(encoding).splitlines(), 1):
        line = line.strip()
        where = f"{path.name}:{number}"
        if match := AUDIT.fullmatch(line):
            if result is not None:
                raise ValueError(f"{where}: audit after RESULT")
            events[match.groups()] += 1
            current_game.add(match.groups())
            if match[2] == "chump":
                # Each comparison removes just this blocker. Two redundant
                # blocks can both show zero even when one must stay.
                changes = BLOCK_HP.findall(line)
                shard.blockers[match[1], "covered"] += bool(changes)
                shard.blockers[match[1], "lost"] += len(changes)
                shard.blockers[match[1], "neutral"] += sum(
                    int(own) == int(enemy) == 0 for own, enemy in changes)
        elif match := GAME.fullmatch(line):
            pair, swap, books, seed, winner, rounds, ended = match.groups()
            key = int(pair), int(swap)
            if key in shard.games or result is not None:
                raise ValueError(f"{where}: duplicate or late game {key}")
            if (winner == "draw") != bool(ended) or int(rounds) == 0:
                raise ValueError(f"{where}: invalid game ending")
            shard.games[key] = (books, seed, winner, ended)
            shard.flagged_games.update(current_game)
            current_game.clear()
        elif match := RESULT.fullmatch(line):
            if result is not None:
                raise ValueError(f"{where}: duplicate RESULT")
            result = tuple(map(int, match.groups()))
        elif match := THINKS.fullmatch(line):
            side, values = match.groups()
            if side in shard.thinks:
                raise ValueError(f"{where}: duplicate THINKS {side}")
            shard.thinks[side] = list(map(int, values.split(",")))
        elif match := THINK.fullmatch(line):
            side, count = match.groups()
            if side in decisions:
                raise ValueError(f"{where}: duplicate THINK {side}")
            decisions[side] = int(count)
        elif match := TRADE.fullmatch(line):
            side, *counts = match.groups()
            if side in shard.trades:
                raise ValueError(f"{where}: duplicate TRADE {side}")
            shard.trades[side] = Counter(dict(zip(("futile", "trade", "chump"), map(int, counts))))
        elif line.startswith(("GAME", "RESULT", "THINK", "TRADE", "AUDIT", "SCRIPT ERROR", "ERROR:",
                              "Cannot start:", "Game files are required", "FATAL")):
            raise ValueError(f"{where}: {line[:160]}")
    if result is not None:
        counts = Counter(game[2] for game in shard.games.values())
        if result != (counts["a"], counts["b"], counts["draw"]):
            raise ValueError(f"{path.name}: RESULT does not match games")
    for side, samples in shard.thinks.items():
        if side in decisions and len(samples) != decisions[side]:
            raise ValueError(f"{path.name}: THINKS {side} does not match decision count")
    if not partial:
        if not shard.games or result is None or len(shard.thinks) != 2 or len(decisions) != 2:
            raise ValueError(f"{path.name}: missing games, RESULT or think totals (run with --thinks)")
        if len(shard.trades) == 1:
            raise ValueError(f"{path.name}: incomplete TRADE totals")
        for side, totals in shard.trades.items():
            if any(events[side, kind] != count for kind, count in totals.items()):
                raise ValueError(f"{path.name}: AUDIT events disagree with TRADE totals for {side}")
        if current_game or (events and not shard.trades):
            raise ValueError(f"{path.name}: unaccounted AUDIT events")
    return shard


def sign_test(positive, negative):
    """Exact two-sided binomial tail on the non-tied pairs."""
    n = positive + negative
    term = tail = 1
    for k in range(1, min(positive, negative) + 1):
        term = term * (n - k + 1) // k
        tail += term
    return min(1.0, 2 * tail / (1 << n))


def report(label, pairs, shards):
    if not pairs:
        return
    # Both editions use hash([seed_base, pair]), so their swapped pairs
    # can share a draw seed. Keep them together for the combined test.
    points = {"a": 1.0, "b": 0.0, "draw": 0.5}
    shares = [(points[x[2]] + points[y[2]]) / 2 for x, y in pairs]
    grouped = Counter()
    for (first, _), share in zip(pairs, shares):
        grouped[first[1]] += share - 0.5
    wins = sum(s > 0.5 for s in shares)
    losses = sum(s < 0.5 for s in shares)
    n = len(shares)
    mean = statistics.mean(shares)
    interval = "n/a"
    if len(grouped) == n and n > 1 and min(shares) != max(shares):
        margin = 1.96 * statistics.stdev(shares) / math.sqrt(n)
        interval = f"[{max(0, mean-margin):.2%}, {min(1, mean+margin):.2%}]"
    results = Counter(game[2] for pair in pairs for game in pair)
    ends = Counter(game[3] for pair in pairs for game in pair)
    print(f"{label} pairs={n} A ahead={wins} tied={n-wins-losses} B ahead={losses}")
    ahead = sum(v > 0 for v in grouped.values())
    behind = sum(v < 0 for v in grouped.values())
    print(f"  seeds={len(grouped)} A ahead={ahead} B ahead={behind} "
          f"exact sign p={sign_test(ahead, behind):.6g}")
    print(f"  games={2*n} A wins={results['a']} B wins={results['b']} draws={results['draw']} "
          f"(time={ends['time']} rounds={ends['rounds']} simultaneous={ends['won']})")
    print(f"  A score={mean:.2%} paired 95% normal CI={interval} B score={1-mean:.2%}")
    for side, name in LABELS.items():
        samples = sorted(t for s in shards for t in s.thinks[side])
        if samples:
            percentiles = " ".join(f"p{q}={samples[math.ceil(q*len(samples)/100)-1]}"
                                   for q in (50, 95, 99))
            print(f"  {name} decisions={len(samples)} ms mean={statistics.mean(samples):.2f} "
                  f"{percentiles} max={samples[-1]}")
        totals = Counter()
        for shard in shards:
            if len(shard.trades) == 2:
                totals.update(shard.trades[side])
        if totals:
            affected = [sum(s.flagged_games[side, key] for s in shards) for key in totals]
            covered, lost, neutral = (sum(s.blockers[side, key] for s in shards)
                                      for key in ("covered", "lost", "neutral"))
            details = (f" flagged blockers={lost} unchanged HP={neutral}"
                       if covered == totals["chump"] else "")
            print(f"  {name} " + " ".join(f"{key}={value}" for key, value in totals.items())
                  + " games flagged=" + "/".join(map(str, affected)) + details)


def collect(folder, edition, expected, partial, selected=None):
    games = {}
    completed = []
    paths = sorted(folder.glob(f"{edition}_*.log"))
    for path in paths:
        shard = read_shard(path, partial)
        for key, game in shard.games.items():
            if key in games:
                raise ValueError(f"{path.name}: duplicate pair/swap {key}")
            games[key] = game
        if len(shard.thinks) == 2:
            completed.append(shard)
    if expected is None:
        expected = 1 + max((pair for pair, swap in games), default=-1)
    if any(pair >= expected for pair, swap in games):
        raise ValueError(f"{edition}: pair number outside 0..{expected-1}")
    if selected is not None:
        if any(pair < 0 or pair >= expected for pair in selected):
            raise ValueError(f"{edition}: invalid replay selection")
        if any(pair not in selected for pair, swap in games):
            raise ValueError(f"{edition}: unexpected pair in replay")
        expected = len(selected)
    pairs = []
    for pair in sorted({pair for pair, swap in games}):
        if (pair, 0) not in games or (pair, 1) not in games:
            continue
        first, second = games[pair, 0], games[pair, 1]
        if first[:2] != second[:2]:
            raise ValueError(f"{edition}: mismatched books or seed in pair {pair}")
        pairs.append((first, second))
    if len(pairs) != expected and not partial:
        raise ValueError(f"{edition}: only {len(pairs)}/{expected} complete pairs")
    if any(s.trades for s in completed) and not all(len(s.trades) == 2 for s in completed):
        raise ValueError(f"{edition}: missing TRADE totals in some shards")
    if partial and (expected or paths):
        print(f"{edition} progress: {len(pairs)}/{expected} pairs, {len(games)} games, "
              f"summary coverage={len(completed)}/{len(paths)} logs")
    return pairs, completed


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folders", type=Path, nargs="+")
    parser.add_argument("--el1-pairs", type=int)
    parser.add_argument("--el2-pairs", type=int)
    parser.add_argument("--partial", action="store_true")
    args = parser.parse_args()
    if len(args.folders) > 1 and (args.el1_pairs is not None or args.el2_pairs is not None):
        parser.error("combined runs use the pair counts from each manifest")
    all_pairs, all_shards = [], []
    try:
        runs = {}
        settings = None
        seeds = set()
        for folder in args.folders:
            if not folder.is_dir():
                parser.error(f"log folder does not exist: {folder}")
            manifest = folder / "run.json"
            run = json.loads(manifest.read_text(encoding="utf-8")) if manifest.exists() else {}
            if not isinstance(run, dict) or ("pairs" in run and type(run["pairs"]) is not int):
                parser.error(f"invalid {manifest}")
            if run.get("a_dir") or run.get("opponent"):
                LABELS["a"] = "A (" + run["candidate"]["combat_search.gd"][:8] + ")"
                if run.get("opponent"):
                    LABELS["b"] = "B (" + run["opponent"]["combat_search.gd"][:8] + ")"
            if len(args.folders) > 1:
                if not all(k in run for k in ("release", "candidate", "pairs", "seed")) or run.get("only"):
                    parser.error("combine only full runs with versioned manifests")
                config = [run.get(k) for k in ("release", "candidate", "opponent", "budget", "ms", "workers", "edition", "audit", "el1", "el2")]
                if settings is not None and config != settings:
                    parser.error("runs have different AI versions, settings or game data paths")
                if run["seed"] in seeds:
                    parser.error("repeated seed in combined runs")
                settings = config
                seeds.add(run["seed"])
            runs[folder] = run
        for edition, override in [("el1", args.el1_pairs), ("el2", args.el2_pairs)]:
            pairs, shards = [], []
            for folder, run in runs.items():
                if run.get("edition") and run["edition"] != edition:
                    if override or any(folder.glob(f"{edition}_*.log")):
                        parser.error(f"unexpected {edition} data for single-edition run")
                    continue
                selected = set(map(int, run["only"].split(","))) if run.get("only") else None
                expected = override if override is not None else run.get("pairs")
                if expected is not None and expected < 0:
                    parser.error("expected pairs cannot be negative")
                batch, logs = collect(folder, edition, expected, args.partial, selected)
                pairs.extend(batch)
                shards.extend(logs)
            report(edition, pairs, shards)
            all_pairs.extend(pairs)
            all_shards.extend(shards)
        if not all_pairs and not args.partial:
            parser.error("no complete pairs in el1_*.log or el2_*.log")
        if (any(r.get("audit") for r in runs.values()) or any(s.trades for s in all_shards)) and not all(s.trades for s in all_shards):
            parser.error("missing TRADE summaries")
        report("combined", all_pairs, all_shards)
    except (ValueError, OSError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
