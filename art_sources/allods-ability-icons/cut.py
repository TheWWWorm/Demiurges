"""Cuts the two generated sheets into game/assets/allods/ability-symbols.png.

    python art_sources/allods-ability-icons/cut.py

Needs Pillow and numpy. Each tile becomes a 128 px cell, eight to a row, with
the plate 112 px wide: the same margin the original 16 px symbols have, so both
kinds stand at one size in a row. The magenta ground becomes real transparency.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / "game/assets/allods/ability-symbols.png"
CELL, PLATE, COLUMNS = 128, 112, 8
# The last two tiles of the second sheet are spare drawings.
USED = {"sheet-1.png": 15, "sheet-2.png": 13}


def runs(line: np.ndarray) -> list[tuple[int, int]]:
    found, start = [], None
    for at, filled in enumerate([*line, False]):
        if filled and start is None:
            start = at
        elif not filled and start is not None:
            if at - start > 20:
                found.append((start, at))
            start = None
    return found


def tiles(path: Path) -> list[Image.Image]:
    pixels = np.asarray(Image.open(path).convert("RGB")).astype(int)
    ground = (pixels[..., 0] > 170) & (pixels[..., 1] < 100) & (pixels[..., 2] > 170)
    result = []
    for top, bottom in runs((~ground).mean(1) > 0.2):
        for left, right in runs((~ground[top:bottom]).mean(0) > 0.3):
            box = np.s_[top:bottom, left:right]
            solid = Image.fromarray(np.where(ground[box], 0, 255).astype(np.uint8))
            # Step inside the blended edge, which still carries some magenta.
            solid = np.asarray(solid.filter(ImageFilter.MinFilter(5))) > 0
            colour = pixels[box].copy()
            rim = np.median(colour[6:12, 60:-60].reshape(-1, 3), axis=0)
            colour[~solid] = rim
            # The straight part of each side, without the brush's odd pixel.
            rows, columns = np.where(solid.mean(1) > 0.6)[0], np.where(solid.mean(0) > 0.6)[0]
            soft = np.asarray(Image.fromarray(np.where(solid, 255, 0).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)))
            cut = np.dstack([colour, soft]).astype(np.uint8)
            cut = cut[rows[0]:rows[-1] + 1, columns[0]:columns[-1] + 1]
            result.append(Image.fromarray(cut, "RGBA"))
    return result


def main() -> None:
    cells = []
    for name, count in USED.items():
        found = tiles(HERE / name)
        assert len(found) == 15, f"{name}: {len(found)} tiles"
        cells += found[:count]
    rows = -(-len(cells) // COLUMNS)
    atlas = Image.new("RGBA", (COLUMNS * CELL, rows * CELL))
    for index, cell in enumerate(cells):
        # Colour was filled in under the transparent corners, so the two can be
        # scaled apart without a dark or magenta fringe.
        small = cell.convert("RGB").resize((PLATE, PLATE), Image.LANCZOS)
        small.putalpha(cell.getchannel("A").resize((PLATE, PLATE), Image.LANCZOS))
        margin = (CELL - PLATE) // 2
        atlas.paste(small, (index % COLUMNS * CELL + margin, index // COLUMNS * CELL + margin))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT, optimize=True)
    print(OUT, atlas.size, len(cells))


if __name__ == "__main__":
    main()
