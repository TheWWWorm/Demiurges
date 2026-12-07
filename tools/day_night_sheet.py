"""Contact sheets of tools/day_night_phase_capture.gd shots.

python tools/day_night_sheet.py <out> <title> <label>=<captures root> [...]

Each captures root holds one folder per arena (<game>-<arena>) with
raster-<phase>.png and pt-<phase>.png. Every root adds a raster and a path
traced row. Each sheet notes the mean luminance of the 3D view (interface
cropped off) under every shot, and luminance.csv lists them all.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont, ImageStat

TIMES = [("sunset", "Sunset 0.73"), ("handoff-dusk", "Handoff 0.75"), ("dusk", "Dusk 0.77"),
         ("early-night", "Early night 0.83"), ("deep-night", "Deep night 0.00"), ("handoff-dawn", "Handoff 0.25"),
         ("dawn", "Dawn 0.255"), ("morning", "Morning 0.32"), ("noon", "Noon 0.50")]
CW, CH, LW, TH, NH = 300, 188, 150, 34, 18
# The 3D view of a 1280x800 duel capture, above the interface panel.
VIEW = (0, 0, 1280, 640)


def luminance(path):
    image = Image.open(path).convert("RGB").crop(VIEW)
    r, g, b = ImageStat.Stat(image).mean
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def main():
    out, title = sys.argv[1], sys.argv[2]
    roots = [item.split("=", 1) for item in sys.argv[3:]]
    try:
        font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 16)
        small = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 15)
    except OSError:
        font = small = ImageFont.load_default()
    os.makedirs(out, exist_ok=True)
    cases = sorted({case for _, root in roots for case in os.listdir(root) if os.path.isdir(os.path.join(root, case))})
    table = ["case,row," + ",".join(t for t, _ in TIMES)]
    for case in cases:
        rows = []
        for label, root in roots:
            for kind, prefix in [("raster", "raster"), ("PT", "pt")]:
                d = os.path.join(root, case)
                if any(os.path.exists(os.path.join(d, f"{prefix}-{t}.png")) for t, _ in TIMES):
                    rows.append((f"{label}: {kind}", d, prefix))
        if not rows:
            continue
        sheet = Image.new("RGB", (LW + CW * len(TIMES), TH * 2 + (CH + NH) * len(rows)), (24, 24, 28))
        draw = ImageDraw.Draw(sheet)
        draw.text((10, 8), f"{case.replace('-', ' ', 1)}  ({title})", fill=(240, 240, 240), font=font)
        for c, (_, heading) in enumerate(TIMES):
            draw.text((LW + c * CW + 8, TH + 8), heading, fill=(220, 220, 160), font=small)
        for r, (label, d, prefix) in enumerate(rows):
            y = TH * 2 + r * (CH + NH)
            draw.text((10, y + CH // 2 - 8), label, fill=(240, 240, 240), font=font)
            values = []
            for c, (t, _) in enumerate(TIMES):
                path = os.path.join(d, f"{prefix}-{t}.png")
                if not os.path.exists(path):
                    values.append("")
                    continue
                sheet.paste(Image.open(path).convert("RGB").resize((CW - 2, CH - 2), Image.LANCZOS), (LW + c * CW, y))
                value = luminance(path)
                values.append(f"{value:.1f}")
                draw.text((LW + c * CW + 8, y + CH), f"view luminance {value:.1f}", fill=(180, 180, 180), font=small)
            table.append(f"{case},{label} {prefix}," + ",".join(values))
        path = os.path.join(out, case + ".png")
        sheet.save(path)
        print(path, sheet.size)
    with open(os.path.join(out, "luminance.csv"), "w") as handle:
        handle.write("\n".join(table) + "\n")


if __name__ == "__main__":
    main()
