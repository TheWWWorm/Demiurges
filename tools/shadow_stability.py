"""Flicker of the frames that tools/shadow_stability_probe.gd saved.

Usage: python tools/shadow_stability.py OUT [TRY without shadows, usually none]
For each try and move: the mean and the strong end of the second difference in
time (0..255) over the shaded pixels and their edges, beside what the textures
flicker by themselves there without shadows.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def frames(folder):
    paths = sorted(Path(folder).glob("[0-9][0-9].png"))
    return np.stack([np.asarray(Image.open(p).convert("L"), dtype=np.float32) for p in paths])


def flicker(stack):
    return np.abs(stack[:-2] - 2 * stack[1:-1] + stack[2:]).mean(axis=0)


def main():
    out = Path(sys.argv[1])
    bare = sys.argv[2] if len(sys.argv) > 2 else "none"
    for move in ("camera", "sun"):
        if not (out / f"{bare}-{move}").exists():
            continue
        plain = frames(out / f"{bare}-{move}")
        own = flicker(plain)
        for folder in sorted(out.glob(f"*-{move}")):
            if folder.name.startswith(bare + "-"):
                continue
            stack = frames(folder)
            shaded = np.abs(stack[0] - plain[0]) > 4
            moved = flicker(stack)
            print(f"{folder.name:24} mean {moved[shaded].mean():6.3f} ({own[shaded].mean():.3f} without)  "
                  f"worst 1% {np.percentile(moved[shaded], 99):6.2f} ({np.percentile(own[shaded], 99):.2f})  shaded {shaded.mean():.1%}")


main()
