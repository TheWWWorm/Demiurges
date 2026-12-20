"""Compare saved first_map_survey.gd results or its adventure camera captures."""

import argparse
from collections import Counter
from dataclasses import dataclass
import json
from pathlib import Path
import re
from statistics import mean, median, quantiles


def load(folder, campaigns):
    maps = []
    seen = set()
    for path in sorted(folder.glob("*.json")):
        record = json.loads(path.read_text(encoding="utf-8-sig"))
        if not isinstance(record, dict) or "openings" not in record:
            raise ValueError(f"{path} is not a current first_map_survey.gd export")
        if not campaigns and record["kind"] == "campaign":
            continue
        if record["id"] in seen:
            raise ValueError(f"Duplicate map {record['id']} in {folder}")
        seen.add(record["id"])
        maps.append(record)
    if not maps:
        raise ValueError(f"No matching maps in {folder}")
    return maps


def percent(part, total):
    return 100 * part / total if total else None


def summarize(maps, spread=False):
    starts = [s for m in maps for s in m["openings"]]
    sizes = Counter()
    widths = Counter()
    for m in maps:
        sizes.update(m["prop_span_cells"])
        widths.update(m["clearance_hist"])
    result = {"Maps": len(maps), "Playable castle starts": len(starts)}

    def distribution(label, values):
        result[label + " (median)"] = median(values) if values else None
        if spread:
            cuts = quantiles(values, n=20, method="inclusive") if len(values) > 1 else None
            for p in (10, 25, 75, 90):
                result[f"{label} (p{p})"] = cuts[p // 5 - 1] if cuts else None

    for field, label in [
        ("free_cells", "Free cells"),
        ("free_sites", "Free sites"),
        ("edge", "Cells from wall to map edge"),
    ]:
        distribution(label, [s[field] for s in starts])
    # Pooled medians hide a single castle that can walk around its guards.
    # Keep one observation per map here, including two-player layouts.
    if spread:
        shared = [m for m in maps if len(m["openings"]) >= 2]
        result["Maps with at least two playable starts"] = len(shared)
        for field, label in (("free_cells", "Free cell gap"), ("free_sites", "Free site gap")):
            gaps = {}
            for m in shared:
                counts = [s[field] for s in m["openings"]]
                gaps[m["id"]] = max(counts) - min(counts)
            distribution(label, list(gaps.values()))
            result[label + " (max)"] = max(gaps.values(), default=None)
            result[label + " (worst map)"] = max(gaps, key=gaps.get) if any(gaps.values()) else None
    walls = [percent(s["wall_scenery"], s["wall_land"]) for s in starts if s["wall_land"]]
    result["Scenery within two rows of walls (%)"] = mean(walls) if walls else None
    for field, label in [
        ("road_pct", "Roads on land (%)"),
        ("scenery_cover_pct", "Scenery on land (%)"),
        ("water_pct", "Water (%)"),
        ("scenery_cluster_mean", "Cells per scenery cluster"),
    ]:
        result[label] = mean(m[field] for m in maps)
    for color in ("Green", "Blue", "Red", "Black"):
        areas = [m["by_color"][color] for m in maps if color in m["by_color"]]
        result[f"{color} land covered (%)"] = percent(
            sum(a["scenery"] for a in areas), sum(a["land"] for a in areas)
        )
    if spread and starts and all("wall_ground" in start for start in starts):
        for color, terrain in [
            ("Blue", {"ice": (18,), "dark earth": (11, 14, 15), "water": (16, 19)}),
            ("Red", {"lava": (17,)}),
        ]:
            matching = [start for start in starts if start["color"] == color]
            result[f"{color} castles sampled"] = len(matching)
            for i, band in enumerate(("1–3", "4–9", "10–17")):
                counts = Counter()
                for start in matching:
                    counts.update(start["wall_ground"][i])
                for name, kinds in terrain.items():
                    n = sum(counts[str(k)] for k in kinds)
                    result[f"{color} walls, {name} at {band} cells (%)"] = percent(n, sum(counts.values()))
    if spread and starts and all("wall_cover" in start for start in starts):
        for color in ("Green", "Blue", "Red", "Black"):
            matching = [start for start in starts if start["color"] == color]
            result[f"{color} castles sampled"] = len(matching)
            for i, band in enumerate(("1–3", "4–9", "10–17")):
                cover = Counter()
                for start in matching:
                    cover.update(start["wall_cover"][i])
                for key in ("scenery", "road"):
                    result[f"{color} walls, {key} at {band} cells (%)"] = percent(cover[key], cover["land"])
                if color == "Blue":
                    result[f"Blue walls, dry ground at {band} cells (%)"] = percent(cover["dry_land"], cover["land"])
                    result[f"Blue walls, scenery on dry ground at {band} cells (%)"] = percent(
                        cover["dry_scenery"], cover["dry_land"]
                    )
    if spread and all("ice_models" in m for m in maps):
        ice = Counter()
        for m in maps:
            ice.update(m["ice_models"])
        # Count models independently of the movement grid. Only the three
        # floating models have water beneath them in most original missions.
        floes = sum(ice[f"BlueIce_{n}"] for n in (5, 6, 7))
        blue = sum(m["terrain_corners"].get(str(k), 0) for m in maps for k in (4, 5, 7, 18))
        total = sum(ice.values())
        result["Ice sheets"] = total - floes
        result["Ice floes"] = floes
        result["Nonblocking ice pieces"] = sum(m["ice_decor"] for m in maps)
        result["Ice pieces per 1,000 Blue terrain corners"] = 1000 * total / blue if blue else None
    big = sum(n for k, n in sizes.items() if int(k) >= 5)
    result["Prop cells in spans of 5+ (%)"] = percent(big, sum(sizes.values()))
    result["Prop cells in singles (%)"] = percent(sizes["1"], sum(sizes.values()))
    result["Walkable cells with clearance 0 or 1 (%)"] = percent(
        widths["0"] + widths["1"], sum(widths.values())
    )
    routes = [r["narrow_pct"] for m in maps for r in m["routes"]]
    distribution("Narrow part of castle paths (%)", routes)
    if spread:
        # Match the layout survey's land denominator. Available cells exclude
        # trees, rocks and buildings, so the two densities answer different questions.
        distribution("Castle path length / direct distance", [
            r["length"] / r["straight"] for m in maps for r in m["routes"] if r["straight"]
        ])
        distribution("Widest opening (clearance)", [m["max_open"] for m in maps])
        distribution("Mean scenery footprint", [m["prop_mean_area"] for m in maps])
        for field in ("sites", "creatures"):
            distribution(f"{field.capitalize()} per 1,000 land cells", [
                1000 * sum(z[field] for z in m["zones"].values()) / m["land"]
                for m in maps if m["land"]
            ])
        for zone in ("home", "mid", "far"):
            areas = [m["zones"][zone] for m in maps]
            land = sum(a["land"] for a in areas)
            for field in ("sites", "creatures", "scenery", "road"):
                total = sum(a[field] for a in areas)
                if field in ("sites", "creatures"):
                    result[f"{zone.capitalize()} {field} per 1,000 land cells"] = 1000 * total / land if land else None
                else:
                    result[f"{zone.capitalize()} {field} cover (%)"] = percent(total, land)
    if all("scenery_edges" in m for m in maps):
        for axis in ("straight", "diagonal"):
            distribution(f"Longest {axis} scenery edge", [m["scenery_edges"][axis] for m in maps])
            density = [1000 * m["scenery_edges"][axis + "6"] / m["available_land"]
                       for m in maps if m["available_land"]]
            distribution(f"Length of {axis} scenery edges of 6+ per 1,000 available cells", density)
    if all("narrow_lanes" in m for m in maps):
        lanes = [m["narrow_lanes"] for m in maps]
        for axis in ("straight", "diagonal"):
            distribution(f"Longest narrow {axis} run", [r[axis] for r in lanes])
        available = sum(m["available_land"] for m in maps)
        result["Narrow runs of 4+ per 1,000 available cells"] = (
            1000 * sum(r["runs4"] for r in lanes) / available if available else None
        )
        result["Available cells in narrow runs of 4+ (%)"] = percent(
            sum(r["cells4"] for r in lanes), available
        )
    shores = [m["shoreline"] for m in maps if m.get("shoreline", {}).get("edges")]
    if any("shoreline" in m for m in maps):
        result["Maps with a shoreline"] = len(shores)
        distribution("Shore edges per 100 terrain corners", [100 * s["edges"] / s["corners"] for s in shores])
        distribution("Bends per 100 shore edges", [100 * s["turns"] / s["edges"] for s in shores])
    roads = [m["road_shape"] for m in maps if m["road_shape"]["cells"]]
    result["Maps with roads"] = len(roads)
    distribution("Road components with at least two cells", [r["pieces"] - r["isolated"] for r in roads])
    distribution("Largest road component", [r["largest"] for r in roads])
    distribution("Longest straight road run", [r["straight"] for r in roads])
    for key in ("turns", "branches", "ends"):
        distribution(f"Road {key} (%)", [100 * r[key] / r["cells"] for r in roads])
    for group in ("laboratories", "factories", "mana_nodes", "global_spells", "forts", "additional_buildings"):
        sites = [m["road_access"][group] for m in maps if group in m["road_access"]]
        result[group.replace("_", " ").capitalize() + " beside roads (%)"] = percent(
            sum(s["beside"] for s in sites), sum(s["total"] for s in sites)
        )
    density = [1000 * len(m["creatures"]) / m["available_land"] for m in maps if m["available_land"]]
    distribution("Creatures per 1,000 available land cells", density)
    gaps = [n for m in maps for n in m["creature_gap"]]
    distribution("Nearest creature distance", gaps)
    for limit in (2, 3, 4):
        result[f"Creatures within {limit} of another (%)"] = percent(
            sum(n <= limit for n in gaps), len(gaps)
        )
    if spread:
        per_map = [percent(sum(n <= 3 for n in g), len(g)) for m in maps if (g := m["creature_gap"])]
        distribution("Within 3 per map (%)", per_map)
    creatures = [c for m in maps for c in m["creatures"] if c["steps"] >= 0]
    for low, high in ((0, 10), (11, 20), (21, 30), (31, 40)):
        levels = [c["level"] for c in creatures if low <= c["steps"] <= high]
        result[f"Creature level at {low}–{high} steps"] = mean(levels) if levels else None
    result["Creatures within 1 of a site origin (%)"] = percent(
        sum(c["near_site"] <= 1 for c in creatures), len(creatures)
    )
    result["Creatures within 1 of a road (%)"] = percent(
        sum(c["near_road"] <= 1 for c in creatures), len(creatures)
    )
    repeated = total = 0
    for m in maps:
        by_name = {}
        for c in m["creatures"]:
            by_name.setdefault(c["name"], []).append((c["x"], c["y"]))
            total += 1
        for positions in by_name.values():
            for x, y in positions:
                repeated += any(0 < max(abs(x - u), abs(y - v)) <= 10 for u, v in positions)
    result["Creatures within 10 of the same kind (%)"] = percent(repeated, total)
    progression = [m["progression"] for m in maps if "progression" in m]
    if progression:
        # Count each site once, using the easiest land approach from any
        # castle. Keep per-start counts separate so they show the opening pace.
        result["Maps checked for land progression"] = len(progression)
        rivals = []
        gates = {"Rare": [], "Unique": [], "Artifact": []}
        starts_by_level = {level: [] for level in range(9)}
        for sample in progression:
            for i, home in enumerate(sample["homes"]):
                rivals.extend(peak for peak in home["rivals"].values() if peak >= 0)
                for level, counts in starts_by_level.items():
                    counts.append(sum(0 <= s["peaks"][i] <= level for s in sample["sites"]))
            for site in sample["sites"]:
                reachable = [peak for peak in site["peaks"] if peak >= 0]
                if not reachable:
                    continue
                if site["group"] == "artefacts":
                    gates["Artifact"].append(min(reachable))
                elif site["group"] in ("factories", "laboratories"):
                    for rarity in ("Rare", "Unique"):
                        if site["name"].startswith(rarity):
                            gates[rarity].append(min(reachable))
        distribution("Lowest peak guard level between castles by land", rivals)
        for label, peaks in gates.items():
            result[f"{label} sites reachable by land"] = len(peaks)
            result[f"{label} sites requiring at most level 2"] = sum(p <= 2 for p in peaks)
            distribution(f"{label} site lowest peak guard level", peaks)
        for level, counts in starts_by_level.items():
            result[f"Sites by land through guard level {level} (median)"] = median(counts) if counts else None
        homes = [h for sample in progression for h in sample["homes"]]
        for field, fight, prizes, tiles in (
            ("one_fight_level_1", "level 1 fight", "new_prizes_level_1", "level_1"),
            ("one_fight_sites", "fight of any level", "new_prizes_one_fight", "any"),
        ):
            if not homes or not all(field in h for h in homes):
                continue
            after = [h[field] for h in homes]
            distribution(f"Sites after at most one {fight}", after)
            distribution(f"New sites from one {fight}", [
                total - free for total, free in zip(after, starts_by_level[0])
            ])
            distribution(f"Gap in sites after one {fight}", [
                max(counts) - min(counts) for sample in progression
                if len(counts := [h[field] for h in sample["homes"]]) > 1
            ])
            if all(prizes in h for h in homes):
                result[f"Starts gaining a prize from one {fight}"] = sum(h[prizes] > 0 for h in homes)
            if all("reach_tiles" in h for h in homes):
                # The overlay picks the win with the most sites, then the
                # largest area. Its tiles exclude the original clearing.
                distribution(f"New land cells from one {fight}", [
                    len(h["reach_tiles"][tiles]) for h in homes
                ])
    for kind in ("pickup", "shop", "object"):
        key = f"{kind}_visibility"
        sightings = [m[key] for m in maps if key in m]
        if not sightings:
            continue
        samples = [p for group in sightings for p in group]
        visible = [percent(p["visible"], p["isolated"]) for p in samples if p["isolated"]]
        plural = f"{kind.capitalize()}s"
        result[f"Maps checked for {kind} visibility"] = len(sightings)
        result[f"{plural} measured"] = len(visible)
        result[f"{plural} without a model hit"] = len(samples) - len(visible)
        result[f"Fully obscured {kind}s"] = visible.count(0)
        result[f"{plural} less than half visible"] = sum(v < 50 for v in visible)
        result[f"Mean visible share of {kind} rays (%)"] = mean(visible) if visible else None
        distribution(f"Visible share of {kind} rays (%)", visible)
        if spread and visible:
            scored = (
                (p["visible"] / p["isolated"], m["id"], p["x"], p["y"])
                for m in maps for p in m.get(key, []) if p["isolated"]
            )
            fraction, recipe, x, y = min(scored, key=lambda row: row[0])
            result[f"Least visible {kind} (%)"] = fraction * 100
            result[f"Least visible {kind} (map and cell)"] = f"{recipe} ({x}, {y})"
        if kind == "object":
            for group, label in [
                ("np_heroes", "Creatures"), ("mines", "Mines"),
                ("artefacts", "Artifacts"), ("resource_cuts", "Resource piles"),
                ("global_spells", "Scrolls"), ("mana_nodes", "Ether sources"),
                ("laboratories", "Laboratories"), ("factories", "Factories"), ("forts", "Forts"),
                ("buildings", "Castles"), ("additional_buildings", "Other buildings"),
            ]:
                scores = [p["visible"] / p["isolated"] for p in samples if p["group"] == group and p["isolated"]]
                result[f"{label} measured"] = len(scores)
                result[f"{label} fully obscured"] = scores.count(0)
                result[f"{label} less than half visible"] = sum(v < 0.5 for v in scores)
                result[f"{label} mean visible share (%)"] = 100 * mean(scores) if scores else None
    return result


@dataclass
class Frame:
    palette: object
    brightness: float
    boundary: float
    contrast: float
    color: str
    mission: str
    name: str


def compare_frames(folders, spread=False):
    """Use the first directory as the reference. Give each view the same weight."""
    try:
        import numpy as np
        from PIL import Image
    except ImportError as exc:
        raise ValueError("--frames requires Pillow and NumPy") from exc
    groups = []
    size = None
    for folder in folders:
        frames = {}
        for path in sorted(folder.glob("*.png")):
            match = re.search(r"_(p|way)\d+_(Green|Blue|Red|Black)$", path.stem)
            if not match:
                continue
            with Image.open(path) as image:
                if size is None:
                    size = image.size
                if size != image.size:
                    raise ValueError(f"{path} has size {image.size}, expected {size}")
                pixels = np.asarray(image.convert("RGB")).reshape(-1, 3)
            # The adventure camera sees black beyond the map boundary.
            visible = pixels.max(axis=1) > 3
            rgb = pixels[visible]
            if not len(rgb):
                raise ValueError(f"Empty capture {path}")
            bins = (rgb >> 5).astype(np.int32) @ np.array([64, 8, 1], dtype=np.int32)
            hist = np.bincount(bins, minlength=512) / len(rgb)
            # Compare fine texture independently of the palette. Ignore
            # differences crossing the boundary of the playable scene.
            luma = pixels @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
            brightness = float(luma[visible].mean())
            luma[~visible] = np.nan
            luma = luma.reshape(size[1], size[0])
            total = 0.0
            pairs = 0
            for axis in (0, 1):
                delta = np.diff(luma, axis=axis)
                total += float(np.nansum(np.abs(delta), dtype=np.float64))
                pairs += int(np.isfinite(delta).sum())
            if not pairs:
                raise ValueError(f"No adjacent scene pixels in {path}")
            view, color = match.groups()
            frame = Frame(hist, brightness, 1 - len(rgb) / len(pixels), total / pairs,
                          color, path.stem[:match.start()], path.name)
            for key in ((view, "All"), (view, color)):
                frames.setdefault(key, []).append(frame)
        if not frames:
            raise ValueError(f"No castle or approach captures in {folder}")
        groups.append(frames)
    columns = [{} for _ in folders]
    for view, label in (("p", "Castle"), ("way", "Approach")):
        for color in ("All", "Green", "Blue", "Red", "Black"):
            key = view, color
            if key not in groups[0]:
                continue
            prefix = f"{label} / {color}"
            reference = np.mean([f.palette for f in groups[0][key]], axis=0)
            for group, col in zip(groups, columns):
                data = group.get(key, [])
                overlap = None
                if data:
                    hist = np.mean([f.palette for f in data], axis=0)
                    overlap = float(np.minimum(reference, hist).sum()) * 100
                col[prefix + " frames"] = len(data)
                col[prefix + " palette overlap (%)"] = overlap
                col[prefix + " brightness (0–255)"] = mean(f.brightness for f in data) if data else None
                col[prefix + " nearly black (%)"] = 100 * mean(f.boundary for f in data) if data else None
                col[prefix + " adjacent pixel contrast (0–255)"] = mean(f.contrast for f in data) if data else None
                if spread:
                    # Measure each view against individual reference views of
                    # its own faction. Never compare a reference mission to itself.
                    scores = {}
                    for frame in data:
                        others = groups[0].get((view, frame.color), [])
                        pairs = [float(np.minimum(frame.palette, f.palette).sum()) * 100
                                 for f in others if group is not groups[0] or f.mission != frame.mission]
                        if pairs:
                            scores[frame.name] = mean(pairs)
                    col[prefix + " frames with peers"] = len(scores)
                    for p in (10, 25, 50, 75, 90):
                        value = float(np.percentile(list(scores.values()), p)) if scores else None
                        col[f"{prefix} same-faction overlap (%) (p{p})"] = value
                    col[prefix + " lowest overlap frame"] = min(scores, key=scores.get) if scores else None
    return columns


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folders", type=Path, nargs="+", help="One directory per column, reference first")
    parser.add_argument("--frames", action="store_true", help="Compare PNG captures with Pillow and NumPy")
    parser.add_argument("--campaigns", action="store_true", help="Include scripted campaign missions")
    parser.add_argument("--spread", action="store_true", help="Include 10th, 25th, 75th and 90th percentiles")
    parser.add_argument("--json", action="store_true", help="Print full-precision values as JSON")
    args = parser.parse_args()
    try:
        if args.frames:
            columns = compare_frames(args.folders, args.spread)
        else:
            columns = [summarize(load(p, args.campaigns), args.spread) for p in args.folders]
    except (OSError, KeyError, TypeError, ValueError) as exc:
        parser.error(str(exc))
    if args.json:
        print(json.dumps([{"folder": str(p), "values": col} for p, col in zip(args.folders, columns)], indent=2))
        return
    print("| Measure | " + " | ".join(p.resolve().name for p in args.folders) + " |")
    print("| --- |" + " ---: |" * len(columns))
    for name in dict.fromkeys(name for column in columns for name in column):
        values = []
        for column in columns:
            value = column.get(name)
            if isinstance(value, str):
                values.append(value.replace("|", r"\|"))
            else:
                values.append(str(round(value, 2)) if value is not None else "n/a")
        print(f"| {name} | " + " | ".join(values) + " |")


if __name__ == "__main__":
    main()
