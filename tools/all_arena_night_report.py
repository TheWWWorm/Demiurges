"""Contact sheets and linear-light measurements for all_arena_night_audit.gd."""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


def linear(rgb):
    rgb = rgb / 255.0
    return np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)


def compare(day_path, night_path):
    day = np.array(Image.open(day_path).convert("RGB"), dtype=np.float64)
    night = np.array(Image.open(night_path).convert("RGB"), dtype=np.float64)
    # Keep the fixed footer, side portraits and turn bar out of sky metrics.
    # Projected labels/animated effects may still vary in battle captures.
    day = day[: day.shape[0] - 200, 160:-160]
    night = night[: night.shape[0] - 200, 160:-160]
    a = linear(day) @ np.array([0.2126, 0.7152, 0.0722])
    b = linear(night) @ np.array([0.2126, 0.7152, 0.0722])
    mask = a > 0.005
    return {
        "day_linear_mean": float(a[mask].mean()),
        "night_linear_mean": float(b[mask].mean()),
        "night_day_ratio": float(b[mask].mean() / a[mask].mean()),
        "night_display_p99": float(np.percentile(night[mask], 99) / 255.0),
        "bright_unchanged_fraction": float(((a > 0.1) & (b > a * 0.9)).mean()),
    }


def thumb(path, size=(320, 200)):
    image = Image.open(path).convert("RGB")
    image.thumbnail(size, Image.Resampling.LANCZOS)
    return image


def main(folder):
    folder = Path(folder)
    data = json.loads((folder / "results.json").read_text())
    cases = sorted(data["arenas"], key=lambda case: case["id"])
    report = []
    for case in cases:
        pairs = {}
        for shot in case["captures"]:
            pairs.setdefault((shot["mode"], shot["bearing"]), {})[shot["phase"]] = shot["path"]
        report.append({"id": case["id"], "outdoor": case["outdoor"], "pairs": {
            mode + "/" + bearing: compare(pair["day"], pair["night"])
            for (mode, bearing), pair in pairs.items() if "day" in pair and "night" in pair
        }})
    (folder / "measurements.json").write_text(json.dumps(report, indent=2))
    manifest = json.loads((folder / "manifest.json").read_text())
    shots = [shot for case in cases for shot in case["captures"]]
    outdoor_shots = [shot for case in cases if case["outdoor"] for shot in case["captures"] if shot["phase"] == "night"]
    outdoor_sky = [gain for shot in outdoor_shots for material in shot["sky_material_gains"] for gain in material]
    summary = {
        "coverage": {"expected_arenas": data["expected"], "captured_arenas": len(cases),
                     "outdoor_arenas": sum(case["outdoor"] for case in cases),
                     "exempt_controls": sum(not case["outdoor"] for case in cases),
                     "captures": len(shots), "captured_png_files": len(list(folder.glob("*.png")))},
        "source_sha256": {key.removesuffix("_source_sha256").removesuffix("_shader_sha256"): value
                          for key, value in manifest.items() if key.endswith("sha256")},
        "lighting_settings": manifest.get("lighting_settings", {}),
        "capture_configuration": manifest.get("capture_configuration", {}),
        "night_sky_material_gain_range": [min(outdoor_sky), max(outdoor_sky)],
        "sky_reflection_consistent_in_every_capture": all(shot["sky_consistent"] for shot in shots),
        "water_mist_consistent_in_every_capture": all(shot["water_mist_consistent"] for shot in shots),
        "unclassified_arena_materials": [{"arena": case["id"], **part} for case in cases for part in case["materials"]
                                       if part["route"] in ("authored_fullbright", "standard", "other_shader")],
        "controls": [{"id": case["id"], "reason": case["exemption"],
                      "authored_illumination_preserved": all(abs(shot["ambient"] - 0.38) < 0.00001 and abs(shot["sun"] - 0.85) < 0.00001
                                                             and all(abs(gain - 1) < 0.00001 for material in shot["sky_material_gains"] for gain in material)
                                                             for shot in case["captures"])} for case in cases if not case["outdoor"]],
        "outdoor_image_night_day_ratio_ranges": {mode: [min(values), max(values)] for mode in ("raster", "pt", "sky")
                                               if (values := [pair["night_day_ratio"] for row in report if row["outdoor"]
                                                              for key, pair in row["pairs"].items() if key.startswith(mode + "/")])},
        "image_metric_note": "Linear luminance within x=160..width-160, y=0..height-200, excluding fixed HUD. Animated effects and projected labels can vary; control lighting is verified directly.",
        "failures": data["failures"],
    }
    (folder / "summary.json").write_text(json.dumps(summary, indent=2))
    sheets = folder / "sheets"
    sheets.mkdir(exist_ok=True)
    for page in range(math.ceil(len(cases) / 4)):
        group = cases[page * 4 : page * 4 + 4]
        sheet = Image.new("RGB", (1280, len(group) * 230), (22, 23, 26))
        draw = ImageDraw.Draw(sheet)
        for row, case in enumerate(group):
            label = case["id"] + (" OUTDOOR" if case["outdoor"] else " EXEMPT CONTROL")
            draw.text((8, row * 230 + 4), label, fill="white")
            for col, (mode, phase) in enumerate([("raster", "day"), ("raster", "night"), ("pt", "day"), ("pt", "night")]):
                path = folder / f"{case['id']}-{mode}-battle-{phase}.png"
                if path.exists(): sheet.paste(thumb(path), (col * 320, row * 230 + 30))
                draw.text((col * 320 + 8, row * 230 + 17), mode + " " + phase, fill=(200, 200, 210))
        sheet.save(sheets / f"battle-{page + 1:02}.jpg", quality=94)
    for page in range(math.ceil(len(cases) / 2)):
        group = cases[page * 2 : page * 2 + 2]
        sheet = Image.new("RGB", (1280, len(group) * 440), (22, 23, 26))
        draw = ImageDraw.Draw(sheet)
        for row, case in enumerate(group):
            label = case["id"] + (" OUTDOOR" if case["outdoor"] else " EXEMPT CONTROL")
            draw.text((8, row * 440 + 4), label + " — day / night", fill="white")
            for col, bearing in enumerate([0, 90, 180, 270]):
                draw.text((col * 320 + 8, row * 440 + 18), str(bearing) + " degrees", fill=(200, 200, 210))
                for line, phase in enumerate(["day", "night"]):
                    path = folder / f"{case['id']}-sky-{bearing}-{phase}.png"
                    if path.exists(): sheet.paste(thumb(path), (col * 320, row * 440 + 38 + line * 200))
        sheet.save(sheets / f"sky-{page + 1:02}.jpg", quality=94)
    print(f"Measured {len(cases)} arenas; contact sheets in {sheets}")
    for row in report:
        if not row["outdoor"]: continue
        sky = [pair["night_day_ratio"] for key, pair in row["pairs"].items() if key.startswith("sky/")]
        print(row["id"], "sky", round(sum(sky) / len(sky), 4), "PT", round(row["pairs"]["pt/battle"]["night_day_ratio"], 4))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "build/night-lighting-full-arena")
