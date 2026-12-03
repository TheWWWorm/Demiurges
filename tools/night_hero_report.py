"""Summarize real nonemitting-hero captures; make crops without exposure edits."""

import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw


# Camera3D.unproject_position uses the logical project viewport. The audit
# records 1280x800 PNGs, while project.godot uses a 1440x900 canvas viewport.
# Existing capture metadata does not record that logical size.
LOGICAL_VIEWPORT = (1440, 900)


def main(folder):
    folder = Path(folder)
    data = json.loads((folder / "results.json").read_text())
    cases = sorted(data["arenas"], key=lambda case: case["id"])
    captures = [shot for case in cases for shot in case["captures"]]
    battles = [shot for shot in captures if shot["bearing"] == "battle"]
    summary = {
        "expected_arenas": data["expected"],
        "captured_arenas": len(cases),
        "outdoor_arenas": sum(case["outdoor"] for case in cases),
        "battle_captures": len(battles),
        "total_captures": len(captures),
        "all_heroes_have_no_light": all(shot["heroes"]["no_hero_light"] for shot in captures),
        "hero_templates": sorted({figure["hero"] for shot in battles for figure in shot["heroes"]["figures"]}),
        "all_sky_materials_consistent": all(shot["sky_consistent"] for shot in captures),
        "all_water_mist_consistent": all(shot["water_mist_consistent"] for shot in captures),
        "all_receiver_fades_consistent": all(shot.get("edge_consistent", True) for shot in captures),
        "failures": data["failures"],
        "image_note": "Native captures and enlarged crops only; no exposure, colour or contrast adjustment.",
        "crop_coordinate_note": "screen_rect coordinates scaled from the documented 1440x900 logical viewport to each PNG's dimensions; these captures did not record logical viewport dimensions.",
    }
    (folder / "hero-summary.json").write_text(json.dumps(summary, indent=2))
    sheets = folder / "heroes"
    sheets.mkdir(exist_ok=True)
    for page in range(math.ceil(len(cases) / 4)):
        group = cases[page * 4 : page * 4 + 4]
        sheet = Image.new("RGB", (1280, len(group) * 270), (20, 20, 22))
        draw = ImageDraw.Draw(sheet)
        for row, case in enumerate(group):
            draw.text((8, row * 270 + 4), case["id"] + " - actual weapons without lights", fill="white")
            for mode_index, mode in enumerate(("raster", "pt")):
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
                    scale_x = source.width / LOGICAL_VIEWPORT[0]
                    scale_y = source.height / LOGICAL_VIEWPORT[1]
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
    main(sys.argv[1])
