"""Report all_arena_night_audit captures without exposure or colour edits.

Examples:
  python tools/arena_phase_report.py build/night-gradient/sky-style1
  python tools/arena_phase_report.py --input build/night-gradient/sky-style1 \
      --compare build/night-gradient/sky-style2 --out build/night-gradient/review
  python tools/arena_phase_report.py FOLDER --only el2-red-001 --strict
  python tools/arena_phase_report.py FOLDER --modes raster --phases day,evening,night --battle-only --strict

Pillow is the only dependency. Missing telemetry is reported as unreported,
never counted as a pass. Thumbnail resampling and crops are layout operations;
source PNGs are not modified and all sheets are lossless PNGs.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFont

PHASES = ("day", "golden", "evening", "mid-evening", "night")
MODES = ("raster", "pt")
BEARINGS = ("0", "90", "180", "270")
BACKGROUND = (21, 23, 28)
MUTED = (188, 195, 207)
WORKSPACE = next(p for p in Path(__file__).resolve().parents if (p / "game/project.godot").exists())


def font(size: int):
    for path in ("C:/Windows/Fonts/arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            pass
    return ImageFont.load_default()


def read_json(path: Path, default=None):
    return json.loads(path.read_text(encoding="utf-8-sig")) if path.exists() else default


def write_json(path: Path, value):
    # Sky-only cameras can put an entire hero behind the camera. Older
    # captures stored infinite screen bounds there; preserve that absence as
    # null instead of emitting invalid JSON. Validation still sees raw values.
    def finite_json(item):
        if isinstance(item, float) and not math.isfinite(item):
            return None
        if isinstance(item, dict):
            return {key: finite_json(child) for key, child in item.items()}
        if isinstance(item, (list, tuple)):
            return [finite_json(child) for child in item]
        return item

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(finite_json(value), indent=2, allow_nan=False), encoding="utf-8")


def near(a, b, tolerance=1e-5):
    if isinstance(a, (int, float)) and not isinstance(a, bool) and isinstance(b, (int, float)) and not isinstance(b, bool):
        return math.isfinite(a) and math.isfinite(b) and abs(a - b) <= tolerance
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(near(x, y, tolerance) for x, y in zip(a, b))
    return a == b


def signature(shot, kind):
    if kind == "camera":
        fields = ("camera_position", "camera_rotation", "camera_fov")
        return {key: shot[key] for key in fields} if all(key in shot for key in fields) else None
    figures = shot.get("heroes", {}).get("figures")
    if not figures or any(any(key not in figure for key in ("side", "hero", "model", "clip", "frame")) for figure in figures):
        return None
    return [{key: figure[key] for key in ("side", "hero", "model", "clip", "frame")}
            for figure in sorted(figures, key=lambda figure: figure["side"])]


def same_signature(a, b):
    if isinstance(a, dict) and isinstance(b, dict):
        return a.keys() == b.keys() and all(same_signature(a[key], b[key]) for key in a)
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(same_signature(x, y) for x, y in zip(a, b))
    return near(a, b)


class Checks:
    def __init__(self):
        self.rows = []

    def add(self, name, subject, result, detail=None):
        row = {"check": name, "subject": subject,
               "status": "unreported" if result is None else ("pass" if result else "fail")}
        if detail is not None:
            row["detail"] = detail
        self.rows.append(row)

    def summary(self):
        groups = {}
        for row in self.rows:
            values = groups.setdefault(row["check"], {"pass": 0, "fail": 0, "unreported": 0})
            values[row["status"]] += 1
        return {"counts": dict(Counter(row["status"] for row in self.rows)), "by_check": groups,
                "failures": [row for row in self.rows if row["status"] == "fail"],
                "unreported": [row for row in self.rows if row["status"] == "unreported"]}


class CaptureSet:
    def __init__(self, folder: Path, label: str, args):
        self.folder = folder.resolve()
        self.label = label
        self.args = args
        self.data = read_json(self.folder / "results.json")
        if not isinstance(self.data, dict) or not isinstance(self.data.get("arenas"), list):
            raise ValueError(f"Missing or invalid {self.folder / 'results.json'}")
        self.manifest = read_json(self.folder / "manifest.json", {})
        self.checks = Checks()
        self.cases = {}
        self.shots = {}
        self.images = {}
        self.duplicates = []
        self.unexpected = []
        self.path_warnings = []
        self.selected = set(args.only.split(",")) if args.only else None
        self.expected_phases = tuple(args.phases.split(","))
        self.expected_modes = tuple(args.modes.split(","))
        self.expected_bearings = () if args.battle_only else BEARINGS
        configuration = self.manifest.get("capture_configuration", {})
        self.expected_fire_count = int(configuration.get("night_fire_count", args.expected_fire_count))
        for case in self.data["arenas"]:
            identifier = case.get("id")
            if not identifier or (self.selected and identifier not in self.selected):
                continue
            if identifier in self.cases:
                self.duplicates.append({"case": identifier})
                continue
            self.cases[identifier] = case
            for shot in case.get("captures", []):
                key = (identifier, str(shot.get("mode", "")), str(shot.get("bearing", "")), str(shot.get("phase", "")))
                if key in self.shots:
                    self.duplicates.append({"capture": list(key)})
                    continue
                self.shots[key] = shot
                path = self.resolve_path(shot.get("path", ""))
                metadata = {"recorded_path": shot.get("path"), "resolved_path": str(path) if path else None, "readable": False}
                if path:
                    try:
                        with Image.open(path) as image:
                            image.load()
                            metadata.update(readable=True, size=list(image.size), format=image.format,
                                            file_sha256=hashlib.sha256(path.read_bytes()).hexdigest())
                    except (OSError, ValueError) as error:
                        metadata["error"] = str(error)
                self.images[key] = metadata
        catalog = self.manifest.get("arenas", [])
        self.expected_ids = sorted({case["id"] for case in catalog if case.get("id") and (not self.selected or case["id"] in self.selected)})
        if self.selected:
            self.expected_ids = sorted(self.selected)
        elif not self.expected_ids:
            self.expected_ids = sorted(self.cases)
        self.validate()

    def resolve_path(self, recorded):
        if not recorded:
            return None
        source = Path(recorded)
        # A copied capture folder uses its own PNGs, not an old absolute path
        # still present in copied JSON. This prevents cross-style contamination.
        local = self.folder / source.name
        if local.is_file():
            return local
        candidate = source if source.is_absolute() else self.folder / source
        if candidate.is_file():
            candidate = candidate.resolve()
            if candidate.is_relative_to(self.folder) or self.args.allow_external_paths:
                if not candidate.is_relative_to(self.folder):
                    self.path_warnings.append(f"External recorded image used: {candidate}")
                return candidate
            self.path_warnings.append(f"Rejected image outside capture folder: {candidate}")
        return None

    def get(self, identifier, mode, bearing, phase):
        return self.shots.get((identifier, mode, str(bearing), phase))

    def path(self, identifier, mode, bearing, phase):
        metadata = self.images.get((identifier, mode, str(bearing), phase), {})
        return Path(metadata["resolved_path"]) if metadata.get("readable") else None

    def validate(self):
        check = self.checks.add
        stage_values = {stage["name"]: stage.get("phase") for stage in self.manifest.get("capture_configuration", {}).get("time_stages", [])}
        for key, shot in self.shots.items():
            identifier, mode, bearing, phase = key
            case = self.cases[identifier]
            outdoor = case.get("outdoor")
            subject = "/".join(key)
            image = self.images[key]
            check("image_readable", subject, image["readable"], image.get("error"))
            if mode not in (*MODES, "sky") or (mode in MODES and bearing != "battle") or (mode == "sky" and bearing not in BEARINGS):
                self.unexpected.append(list(key))
            for field in ("sky_consistent", "water_mist_consistent", "edge_consistent"):
                check(field, subject, shot.get(field))
            check("heroes_have_no_light", subject, shot.get("heroes", {}).get("no_hero_light"))
            heroes = shot.get("heroes", {}).get("figures")
            reported_parts = heroes and all("emissive_parts" in h and "native_glow_patches" in h for h in heroes)
            check("hero_source_details_zero", subject,
                  all(not h["emissive_parts"] and h["native_glow_patches"] == 0 for h in heroes) if reported_parts else None)
            check("renderer_mode_committed", subject, shot["pt_active"] == (mode == "pt") if "pt_active" in shot else None)
            if phase in stage_values:
                check("clock_matches_declared_phase", subject, near(shot["clock_phase"], stage_values[phase]) if "clock_phase" in shot else None)
            requested = shot.get("sky_requested_style")
            if outdoor and requested is not None and requested > 0:
                check("outdoor_sky_mask_loaded", subject, shot.get("sky_mask_loaded"))
                coverage = shot.get("sky_mask_coverage")
                check("outdoor_sky_mask_has_coverage", subject, isinstance(coverage, (float, int)) and 0 < coverage <= 1 if coverage is not None else None)
                check("solar_direction_metadata_loaded", subject, shot.get("sky_solar_direction_loaded"))
            elif outdoor and requested is None:
                check("outdoor_sky_mask_loaded", subject, None)
            if phase == "day" or outdoor is False:
                strength = shot.get("sky_palette_strength")
                check("day_or_control_palette_neutral", subject, near(strength, 0) if strength is not None else None)
            if outdoor is False:
                check("control_illumination_preserved", subject,
                      near(shot.get("ambient"), .38) and near(shot.get("sun"), .85)
                      if "ambient" in shot and "sun" in shot else None)
                gains = shot.get("sky_material_gains")
                check("control_sky_gains_authored", subject, all(near(channel, 1) for gain in gains for channel in gain) if gains else None)
            fire = shot.get("fire_lights")
            if not isinstance(fire, dict):
                check("fire_sources_reported", subject, None)
                continue
            check("fire_sources_reported", subject, True)
            sources = fire.get("sources")
            expected = self.expected_fire_count if outdoor else 0
            check("fire_source_pool_bounded", subject, len(sources) == expected if isinstance(sources, list) else None,
                  {"expected": expected, "count": len(sources) if isinstance(sources, list) else None})
            if outdoor:
                check("native_fire_art_available", subject, fire.get("native_flame"))
            if "target_strength" in fire and "expected_strength" in fire:
                check("fire_target_matches_time_of_day", subject, near(fire["target_strength"], fire["expected_strength"]))
                check("fire_still_is_settled", subject, near(fire["strength"], fire["target_strength"]))
            if isinstance(sources, list):
                source_fields = all("visible" in s and "energy" in s for s in sources)
                actual = sum(bool(s["visible"]) and isinstance(s["energy"], (int, float)) and s["energy"] > 0 for s in sources) if source_fields else None
                check("fire_active_count_matches_sources", subject, actual == fire["active"] if actual is not None and "active" in fire else None)
                check("fire_energy_finite_nonnegative", subject,
                      all(isinstance(s.get("energy"), (int, float)) and math.isfinite(s["energy"]) and s["energy"] >= 0 for s in sources))
                strength = fire.get("strength")
                if isinstance(strength, (int, float)):
                    check("fire_strength_bounded", subject, math.isfinite(strength) and 0 <= strength <= 1)
                    check("fire_strength_matches_activation", subject,
                          actual == (expected if outdoor and strength > .0001 else 0) if actual is not None else None)
            if phase in ("day", "golden") or not outdoor:
                check("fire_off_before_evening_and_in_controls", subject, fire["active"] == 0 if "active" in fire else None)
            elif "expected_strength" in fire:
                active_expected = expected if fire["expected_strength"] > .0001 else 0
                check("fire_activation_matches_evening_stage", subject, fire["active"] == active_expected if "active" in fire else None)
            elif phase == "night":
                check("fire_on_at_night", subject, fire["active"] == expected if "active" in fire else None)
        for identifier, case in self.cases.items():
            groups = defaultdict(list)
            for key, shot in self.shots.items():
                if key[0] == identifier:
                    groups[(key[1], key[2])].append((key, shot))
            for (mode, bearing), members in groups.items():
                subject = f"{identifier}/{mode}/{bearing}"
                for kind in ("camera", "hero_pose"):
                    values = [signature(shot, kind) for _, shot in members]
                    check(f"{kind}_fixed_across_phases", subject,
                          all(same_signature(values[0], value) for value in values[1:]) if len(values) > 1 and all(v is not None for v in values) else None)
                sizes = [self.images[key].get("size") for key, _ in members]
                check("image_dimensions_match_phases", subject, len({tuple(size) for size in sizes if size}) == 1 if all(sizes) else None)
            for phase in self.expected_phases:
                a, b = [self.get(identifier, mode, "battle", phase) for mode in MODES]
                if a and b:
                    for kind in ("camera", "hero_pose"):
                        sa, sb = signature(a, kind), signature(b, kind)
                        check(f"{kind}_matches_raster_pt", f"{identifier}/{phase}", same_signature(sa, sb) if sa is not None and sb is not None else None)

    def summary(self):
        expected = [(identifier, mode, "battle", phase) for identifier in self.expected_ids for mode in self.expected_modes for phase in self.expected_phases]
        expected += [(identifier, "sky", bearing, phase) for identifier in self.expected_ids for bearing in self.expected_bearings for phase in self.expected_phases]
        missing = [list(key) for key in expected if key not in self.shots or not self.images[key]["readable"]]
        checks = self.checks.summary()
        source_hashes = {key: value for key, value in self.manifest.items() if key.endswith("sha256")}
        mask_paths = sorted({shot["sky_mask_path"] for shot in self.shots.values() if shot.get("sky_mask_path")})
        captured_mask_hashes = sorted({shot["sky_mask_sha256"] for shot in self.shots.values() if shot.get("sky_mask_sha256")})
        return {"label": self.label, "folder": str(self.folder),
            "coverage": {"full_catalog_arenas": self.data.get("expected", self.manifest.get("total")),
                "report_scope_expected_arenas": len(self.expected_ids), "captured_arenas": len(self.cases),
                "outdoor_arenas": sum(bool(case.get("outdoor")) for case in self.cases.values()),
                "control_arenas": sum(case.get("outdoor") is False for case in self.cases.values()),
                "expected_phases": self.expected_phases, "expected_modes": self.expected_modes,
                "expected_sky_bearings": self.expected_bearings,
                "capture_records": len(self.shots), "readable_images": sum(image["readable"] for image in self.images.values()),
                "expected_capture_slots": len(expected), "missing_capture_slots": missing,
                "missing_arenas": sorted(set(self.expected_ids)-self.cases.keys()),
                "duplicate_records": self.duplicates, "unexpected_capture_keys": self.unexpected,
                "counts_by_mode_phase": dict(Counter(f"{key[1]}/{key[3]}" for key in self.shots)),
                "complete": not missing and not self.duplicates},
            "checks": checks, "audit_failures": self.data.get("failures", []),
            "capture_configuration": self.manifest.get("capture_configuration", {}),
            "lighting_settings": self.manifest.get("lighting_settings", {}), "source_sha256": source_hashes,
            "capture_provenance": self.manifest.get("capture_provenance", {}),
            "mask_provenance": {"recorded_resource_paths": mask_paths, "capture_time_sha256": captured_mask_hashes,
                "hash_verification": "recorded" if captured_mask_hashes else "unreported: runtime loaded/coverage checks do not prove a capture-time asset hash"},
            "fire_policy": {"expected_outdoor_pool": self.expected_fire_count,
                "golden_hour": "off; fires reach full strength over 1.5 seconds from the start of evening",
                "limits": "metadata verifies the bounded authored lamp pool and native sprite availability, not image-space brightness or absence of all possible PT duplicate emitters"},
            "unclassified_arena_materials": [{"arena": case["id"], **part} for case in self.cases.values() for part in case.get("materials", []) if part.get("route") in ("authored_fullbright", "standard", "other_shader")],
            "hero_templates": sorted({figure["hero"] for shot in self.shots.values() for figure in shot.get("heroes", {}).get("figures", []) if figure.get("hero")}),
            "path_warnings": self.path_warnings}


def put_image(canvas, path, rectangle, label="MISSING CAPTURE"):
    x, y, width, height = rectangle
    if path:
        with Image.open(path) as image:
            tile = image.convert("RGB")
            tile.thumbnail((width, height), Image.Resampling.LANCZOS)
            canvas.paste(tile, (x + (width-tile.width)//2, y + (height-tile.height)//2))
    else:
        draw = ImageDraw.Draw(canvas)
        draw.rectangle((x, y, x+width-1, y+height-1), outline=(81, 87, 100))
        draw.text((x+12, y+height//2-10), label, font=font(16), fill=(242, 154, 128))


def save_battles(captures, output, width=320):
    files = []
    height = round(width*800/1280)
    phases = captures.expected_phases
    case_height = 54 + len(captures.expected_modes)*(height+27)
    cases = sorted(captures.cases)
    for page in range(math.ceil(len(cases)/3)):
        group = cases[page*3:page*3+3]
        sheet = Image.new("RGB", (len(phases)*width, len(group)*case_height), BACKGROUND)
        draw = ImageDraw.Draw(sheet)
        for row, identifier in enumerate(group):
            case = captures.cases[identifier]
            start = row*case_height
            draw.text((9,start+5), f"{identifier}  |  {captures.label}  |  {'OUTDOOR' if case.get('outdoor') else 'CONTROL'}", font=font(18), fill="white")
            for col, phase in enumerate(phases):
                draw.text((col*width+9,start+29), phase.upper(), font=font(16), fill=MUTED)
            for mode_index, mode in enumerate(captures.expected_modes):
                y = start+54+mode_index*(height+27)
                for col, phase in enumerate(phases):
                    put_image(sheet, captures.path(identifier, mode, "battle", phase), (col*width,y,width,height))
                    draw.text((col*width+9,y+height+3), mode.upper(), font=font(14), fill=MUTED)
        path = output/f"battle-{page+1:02}.png"
        sheet.save(path)
        files.append(str(path))
    return files


def save_skies(captures, output, width=320):
    files = []
    height = round(width*800/1280)
    for identifier in sorted(captures.cases):
        sheet = Image.new("RGB", (4*width, 60+len(captures.expected_phases)*(height+27)), BACKGROUND)
        draw = ImageDraw.Draw(sheet)
        draw.text((9,6), f"{identifier}  |  {captures.label}  |  sky bearings", font=font(20), fill="white")
        for col,bearing in enumerate(BEARINGS):
            draw.text((col*width+9,34), bearing+" degrees", font=font(16), fill=MUTED)
        for row,phase in enumerate(captures.expected_phases):
            y=60+row*(height+27)
            for col,bearing in enumerate(BEARINGS):
                put_image(sheet, captures.path(identifier,"sky",bearing,phase), (col*width,y,width,height))
                draw.text((col*width+9,y+height+3),phase.upper(),font=font(14),fill=MUTED)
        path=output/f"{identifier}-sky-phases.png"
        sheet.save(path)
        files.append(str(path))
    return files


def comparison_summary(a, b):
    checks=Checks()
    common=sorted(a.shots.keys() & b.shots.keys())
    for key in common:
        subject="/".join(key)
        sa,sb=a.shots[key],b.shots[key]
        for kind in ("camera","hero_pose"):
            va,vb=signature(sa,kind),signature(sb,kind)
            checks.add(kind+"_matches_styles",subject,same_signature(va,vb) if va is not None and vb is not None else None)
        for field in ("clock_phase","ambient","sun","gain","atmosphere","edge_parameters"):
            checks.add(field+"_matches_styles",subject,near(sa[field],sb[field]) if field in sa and field in sb else None)
        checks.add("image_dimensions_match_styles",subject,a.images[key].get("size")==b.images[key].get("size") if a.images[key]["readable"] and b.images[key]["readable"] else None)
        mask_a,mask_b=sa.get("sky_mask_path"),sb.get("sky_mask_path")
        checks.add("mask_resource_matches_styles",subject,mask_a==mask_b if mask_a is not None and mask_b is not None else None)
    hashes_a={key:value for key,value in a.manifest.items() if key.endswith("sha256")}
    hashes_b={key:value for key,value in b.manifest.items() if key.endswith("sha256")}
    for key in hashes_a.keys() | hashes_b.keys():
        checks.add("capture_source_hash_matches_styles",key,hashes_a[key]==hashes_b[key] if key in hashes_a and key in hashes_b else None)
    return {"common_capture_keys":len(common),"only_first":[list(key) for key in sorted(a.shots.keys()-b.shots.keys())],
            "only_second":[list(key) for key in sorted(b.shots.keys()-a.shots.keys())],"checks":checks.summary(),
            "comparison_note":"Matching is metadata-based. Clouds, tree wind, weather and fire animations may advance; exact pixel identity is not assumed."}


def save_comparisons(a,b,output,width=360):
    files=[]
    height=round(width*800/1280)
    for identifier in sorted(a.cases.keys() | b.cases.keys()):
        for mode in dict.fromkeys((*a.expected_modes, *b.expected_modes)):
            sheet=Image.new("RGB",(len(a.expected_phases)*width,64+2*(height+30)),BACKGROUND)
            draw=ImageDraw.Draw(sheet)
            draw.text((9,6),f"{identifier}  |  {mode.upper()}  |  unchanged capture exposure",font=font(20),fill="white")
            for col,phase in enumerate(a.expected_phases):
                draw.text((col*width+9,34),phase.upper(),font=font(16),fill=MUTED)
                for row,captures in enumerate((a,b)):
                    y=64+row*(height+30)
                    put_image(sheet,captures.path(identifier,mode,"battle",phase),(col*width,y,width,height))
                    draw.text((col*width+9,y+height+3),captures.label,font=font(15),fill=MUTED)
            path=output/f"{identifier}-{mode}-styles.png"
            sheet.save(path)
            files.append(str(path))
        for phase in a.expected_phases if a.expected_bearings or b.expected_bearings else ():
            sheet=Image.new("RGB",(4*width,64+2*(height+30)),BACKGROUND)
            draw=ImageDraw.Draw(sheet)
            draw.text((9,6),f"{identifier}  |  {phase.upper()}  |  sky style comparison",font=font(20),fill="white")
            for col,bearing in enumerate(BEARINGS):
                draw.text((col*width+9,34),bearing+" degrees",font=font(16),fill=MUTED)
                for row,captures in enumerate((a,b)):
                    y=64+row*(height+30)
                    put_image(sheet,captures.path(identifier,"sky",bearing,phase),(col*width,y,width,height))
                    draw.text((col*width+9,y+height+3),captures.label,font=font(15),fill=MUTED)
            path=output/f"{identifier}-sky-{phase}-styles.png"
            sheet.save(path)
            files.append(str(path))
    return files


def save_gallery(captures, output):
    rows = []
    for identifier, case in sorted(captures.cases.items()):
        frames = {}
        for mode, bearing in [(mode, "battle") for mode in captures.expected_modes] + [("sky", bearing) for bearing in captures.expected_bearings]:
            key = mode if bearing == "battle" else "sky-" + bearing
            frames[key] = {}
            for phase in captures.expected_phases:
                path = captures.path(identifier, mode, bearing, phase)
                if path:
                    frames[key][phase] = Path(os.path.relpath(path, output)).as_posix()
        rows.append({"id": identifier, "outdoor": case.get("outdoor"), "frames": frames})
    views = {mode: ("Path traced battle" if mode == "pt" else "Raster battle") for mode in captures.expected_modes}
    views.update({"sky-" + bearing: "Sky " + bearing + " degrees" for bearing in captures.expected_bearings})
    payload = json.dumps({"arenas": rows, "phases": captures.expected_phases, "views": views}).replace("</", "<\\/")
    page = """<!doctype html><meta charset="utf-8"><title>Arena time-of-day review</title>
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>body{margin:0;background:#13161c;color:#eee;font:16px system-ui}header{padding:22px;position:sticky;top:0;background:#13161cf5;z-index:1;border-bottom:1px solid #444}h1{font-size:23px;margin:0 0 8px}p{color:#bdc4d2;margin:7px 0}select{font:inherit;margin:8px 18px 0 0;padding:7px;background:#232934;color:white;border:1px solid #626c7d;border-radius:4px}main{padding:16px}article{margin:0 0 28px}h2{font-size:18px;margin:9px 0}.row{display:grid;grid-template-columns:repeat(var(--phase-count,4),minmax(0,1fr));gap:8px}figure{margin:0}img{width:100%;display:block}figcaption{padding:6px;color:#cdd4e0;text-transform:capitalize}a{color:inherit}@media(max-width:850px){.row{grid-template-columns:repeat(2,minmax(0,1fr))}}</style>
<header><h1>Arena time-of-day review</h1><p>Actual game captures across the selected times of day. Heroes have no weapon lights. Click a frame to inspect its original size.</p>
<label>Arena <select id="arena"><option value="all">All arenas</option></select></label>
<label>View <select id="mode"></select></label>
<p>Outdoor scenes use the cycle, with fires fading in from the start of evening. Dungeon, White Lord and Ether retain authored lighting. Image exposure and colours are unchanged.</p></header><main id="gallery"></main>
<script>const data=PAYLOAD;const arena=document.querySelector('#arena'),mode=document.querySelector('#mode'),gallery=document.querySelector('#gallery');
for(const row of data.arenas){const option=document.createElement('option');option.value=row.id;option.textContent=row.id;arena.append(option)}
for(const [value,label] of Object.entries(data.views)){const option=document.createElement('option');option.value=value;option.textContent=label;mode.append(option)}if(data.views.pt)mode.value='pt';
function render(){gallery.replaceChildren();for(const row of data.arenas){if(arena.value!=='all'&&arena.value!==row.id)continue;const article=document.createElement('article'),title=document.createElement('h2'),grid=document.createElement('div');title.textContent=row.id+(row.outdoor?' — outdoor':' — authored lighting control');grid.className='row';grid.style.setProperty('--phase-count',data.phases.length);article.append(title,grid);for(const phase of data.phases){const figure=document.createElement('figure'),caption=document.createElement('figcaption');caption.textContent=phase;const path=(row.frames[mode.value]||{})[phase];if(path){const link=document.createElement('a'),image=document.createElement('img');link.href=path;link.target='_blank';image.src=path;image.loading='lazy';image.alt=row.id+' '+mode.value+' '+phase;link.append(image);figure.append(link)}else{figure.append('Capture unavailable')}figure.append(caption);grid.append(figure)}gallery.append(article)}}arena.onchange=render;mode.onchange=render;render();</script>
""".replace("PAYLOAD", payload)
    path = output / "index.html"
    path.write_text(page, encoding="utf-8")
    return str(path)


def main(argv=None):
    parser=argparse.ArgumentParser(description=__doc__,formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder",nargs="?",type=Path)
    parser.add_argument("--input",dest="input_folder",type=Path)
    parser.add_argument("--compare",type=Path)
    parser.add_argument("--out",type=Path)
    parser.add_argument("--label",default="style1")
    parser.add_argument("--compare-label",default="style2")
    parser.add_argument("--only",default="",help="Explicit comma-separated arena IDs; default audits the complete manifest catalog")
    parser.add_argument("--phases",default=",".join(PHASES))
    parser.add_argument("--modes",default=",".join(MODES),help="Comma-separated battle modes: raster, pt, or both")
    parser.add_argument("--battle-only",action="store_true",help="Explicitly exclude sky-bearing slots from expected coverage")
    parser.add_argument("--expected-fire-count",type=int,default=2)
    parser.add_argument("--thumb-width",type=int,default=320)
    parser.add_argument("--no-sheets",action="store_true")
    parser.add_argument("--allow-external-paths",action="store_true")
    parser.add_argument("--strict",action="store_true",help="Exit nonzero on incomplete coverage, any failed/unreported checks, or audit failures")
    args=parser.parse_args(argv)
    source=args.input_folder or args.folder
    if source is None:
        parser.error("a capture folder is required")
    selected_modes=args.modes.split(",")
    if any(mode not in MODES for mode in selected_modes) or len(set(selected_modes))!=len(selected_modes):
        parser.error("modes must contain raster, pt, or both without duplicates")
    if args.thumb_width<120 or args.expected_fire_count<0:
        parser.error("thumb-width must be >=120 and fire count >=0")
    output=(args.out or source/"phase-report").resolve()
    output.mkdir(parents=True,exist_ok=True)
    a=CaptureSet(source,args.label,args)
    sets=[a]
    if args.compare:
        sets.append(CaptureSet(args.compare,args.compare_label,args))
    summaries=[capture.summary() for capture in sets]
    report={"schema_version":1,"inputs":summaries,"sheets":{},
        "image_policy":"Original PNG captures, proportional thumbnail resampling, labels and layout only. No exposure, colour, contrast, saturation, gamma or local image enhancement.",
        "interpretation":"Passes describe recorded source state and capture invariants. They do not prove aesthetic quality, absence of mask seams, correct physical brightness or performance. Missing telemetry is unreported."}
    for index,captures in enumerate(sets):
        details=[{"key":list(key),"image":captures.images[key],"telemetry":shot} for key,shot in sorted(captures.shots.items())]
        write_json(output/f"input-{index+1}-captures.json",details)
        write_json(output/f"input-{index+1}-checks.json",captures.checks.rows)
        if not args.no_sheets:
            target=output/f"input-{index+1}"
            target.mkdir(exist_ok=True)
            report["sheets"][captures.label]={"battle":save_battles(captures,target,args.thumb_width),
                "sky":[] if args.battle_only else save_skies(captures,target,args.thumb_width)}
    report["gallery"] = save_gallery(a, output)
    if len(sets)==2:
        report["style_comparison"]=comparison_summary(*sets)
        if not args.no_sheets:
            target=output/"styles"
            target.mkdir(exist_ok=True)
            report["sheets"]["styles"]=save_comparisons(*sets,target,max(320,args.thumb_width))
    write_json(output/"summary.json",report)
    brief={"report":str(output/"summary.json"),"inputs":[{"label":s["label"],"arenas":s["coverage"]["captured_arenas"],
        "images":s["coverage"]["readable_images"],"missing_slots":len(s["coverage"]["missing_capture_slots"]),
        "checks":s["checks"]["counts"],"audit_failures":s["audit_failures"]} for s in summaries]}
    print(json.dumps(brief,indent=2))
    failed=any(not s["coverage"]["complete"] or s["checks"]["counts"].get("fail",0) or s["checks"]["counts"].get("unreported",0) or s["audit_failures"] for s in summaries)
    if len(sets)==2:
        comparison=report["style_comparison"]
        failed=failed or bool(comparison["only_first"] or comparison["only_second"] or comparison["checks"]["counts"].get("fail",0) or comparison["checks"]["counts"].get("unreported",0))
    return 1 if args.strict and failed else 0


if __name__=="__main__":
    raise SystemExit(main())
