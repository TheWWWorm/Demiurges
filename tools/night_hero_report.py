"""Summarize real nonemitting-hero captures; make crops without exposure edits."""

import json
import math
import argparse
from pathlib import Path

from PIL import Image, ImageDraw


# Camera3D.unproject_position uses the logical project viewport. The audit
# records 1280x800 PNGs, while project.godot uses a 1440x900 canvas viewport.
# Existing capture metadata does not record that logical size.
LOGICAL_VIEWPORT = (1440, 900)


def main(folder, modes=("raster", "pt"), output=None):
    folder = Path(folder)
    output = Path(output) if output else folder
    output.mkdir(parents=True, exist_ok=True)
    data = json.loads((folder / "results.json").read_text())
    cases = sorted(data["arenas"], key=lambda case: case["id"])
    captures = [shot for case in cases for shot in case["captures"]]
    battles = [shot for shot in captures if shot["bearing"] == "battle" and shot["mode"] in modes]
    summary = {
        "expected_arenas": data["expected"],
        "captured_arenas": len(cases),
        "outdoor_arenas": sum(case["outdoor"] for case in cases),
        "battle_captures": len(battles),
        "reported_battle_modes": modes,
        "total_captures": len(captures),
        "all_heroes_have_no_light": all(shot["heroes"]["no_hero_light"] for shot in captures),
        "hero_templates": sorted({figure["hero"] for shot in battles for figure in shot["heroes"]["figures"]}),
        "all_sky_materials_consistent": all(shot["sky_consistent"] for shot in captures),
        "all_water_mist_consistent": all(shot["water_mist_consistent"] for shot in captures),
        "all_receiver_fades_consistent": all(shot.get("edge_consistent", True) for shot in captures),
        "failures": data["failures"],
        "image_note": "Native captures and enlarged crops only; no exposure, colour or contrast adjustment.",
        "crop_coordinate_note": "screen_rect coordinates scaled from each capture's viewport_size to its PNG dimensions; legacy captures without viewport_size use the documented 1440x900 project viewport.",
    }
    (output / "hero-summary.json").write_text(json.dumps(summary, indent=2))
    sheets = output / "heroes"
    sheets.mkdir(exist_ok=True)
    for page in range(math.ceil(len(cases) / 4)):
        group = cases[page * 4 : page * 4 + 4]
        sheet = Image.new("RGB", (640 * len(modes), len(group) * 270), (20, 20, 22))
        draw = ImageDraw.Draw(sheet)
        for row, case in enumerate(group):
            draw.text((8, row * 270 + 4), case["id"] + " - actual weapons without lights", fill="white")
            for mode_index, mode in enumerate(modes):
                shot = next(s for s in case["captures"] if s["mode"] == mode and s["phase"] == "night" and s["bearing"] == "battle")
                source = Image.open(shot["path"]).convert("RGB")
                thumb = source.copy()
                thumb.thumbnail((320, 200), Image.Resampling.LANCZOS)
                x = mode_index * 640
                y = row * 270 + 25
                sheet.paste(thumb, (x, y))
                draw.text((x + 8, y + 205), mode + " night", fill="white")
                for side, figure in enumerate(shot["heroes"]["figures"]):
                    left, top, width, height = figure["screen_rect"]
                    logical_viewport = shot["heroes"].get("viewport_size", LOGICAL_VIEWPORT)
                    scale_x = source.width / logical_viewport[0]
                    scale_y = source.height / logical_viewport[1]
                    left, width = left * scale_x, width * scale_x
                    top, height = top * scale_y, height * scale_y
                    box = (max(0, math.floor(left - 8)), max(0, math.floor(top - 8)),
                           min(source.width, math.ceil(left + width + 8)), min(source.height, math.ceil(top + height + 8)))
                    crop = source.crop(box)
                    crop.thumbnail((150, 210), Image.Resampling.NEAREST)
                    scale = min(150 / crop.width, 210 / crop.height)
                    crop = crop.resize((round(crop.width * scale), round(crop.height * scale)), Image.Resampling.NEAREST)
                    sheet.paste(crop, (x + 320 + side * 160, y))
                    draw.text((x + 320 + side * 160, y + 215), figure["hero"], fill="white")
        sheet.save(sheets / f"heroes-{page + 1:02}.png")
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder")
    parser.add_argument("--modes", default="raster,pt")
    parser.add_argument("--out")
    args = parser.parse_args()
    modes = args.modes.split(",")
    if any(mode not in ("raster", "pt") for mode in modes) or len(set(modes)) != len(modes):
        parser.error("modes must contain raster, pt, or both without duplicates")
    main(args.folder, modes, args.out)
