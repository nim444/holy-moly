#!/usr/bin/env python3
"""Draw the cast pop-up's textures as TGA files (CastPop.lua).

Output, all in HolyMoly/Media/Pop/:
- Mouse.tga (128x128): a dark mouse with a light rim, its two buttons and the wheel.
- MouseLeft.tga, MouseRight.tga, MouseMiddle.tga (128x128): that button alone in white, laid over the mouse; the game
  tints it.
- Key.tga (32x32): a dark keyboard key, drawn as a nine-slice with 10-pixel margins so it fits "Alt" and "Shift".
- Burst.tga (128x128): a white burst of light, drawn with ADD blending and tinted, for the moment a spell goes off.
All sizes are powers of two, which the game needs. Pass a directory to also write PNG previews there.
Run from the repo root: python3 tools/make_pop.py [preview-dir]
"""
import math
import sys
from pathlib import Path

from make_icons import CLEAR, ROOT, over, render, write_png, write_tga

POP = ROOT / "HolyMoly/Media/Pop"


def rounded(x, y, left, top, right, bottom, radius):
    """How far inside a rounded rectangle a point is (negative outside)."""
    cx = min(max(x, left + radius), right - radius)
    cy = min(max(y, top + radius), bottom - radius)
    if cx != x or cy != y:
        return radius - math.hypot(x - cx, y - cy)
    return min(x - left, right - x, y - top, bottom - y)


def body(x, y):
    return rounded(x, y, 13, 3, 51, 61, 18.9)


def wheel(x, y, grow=0.0):
    return rounded(x, y, 28.5 - grow, 10 - grow, 35.5 + grow, 23 + grow, 3.4 + grow)


SPLIT = 28  # where the two buttons end


def mouse(x, y):
    inside = body(x, y)
    if inside <= 0:
        return CLEAR
    if inside < 2.6:
        return (214, 210, 200, 1)
    t = y / 64
    color = (52 - 26 * t, 50 - 26 * t, 60 - 28 * t, 0.96)
    if abs(y - SPLIT) < 0.9 or (y < SPLIT and abs(x - 32) < 0.9):
        color = (150, 146, 140, 1)
    if wheel(x, y, 1.8) > 0:
        color = (24, 23, 29, 1)
    if wheel(x, y) > 0:
        color = (150, 146, 140, 1)
    return color


def side(sign):
    def shade(x, y):
        if body(x, y) < 3.4 or y > SPLIT - 1.6 or sign * (x - 32) < 1.8 or wheel(x, y, 2.6) > 0:
            return CLEAR
        return (255, 255, 255, 1)
    return shade


def middle(x, y):
    return (255, 255, 255, 1) if wheel(x, y, 2.2) > 0 else CLEAR


def double(shader):
    """The 64-unit mouse drawn at 128 pixels, so it stays sharp at a big size."""
    return lambda x, y: shader(x / 2, y / 2)


def key(x, y):
    """A key seen a little from the front: a lit face, a rim and a thicker bottom edge."""
    outer = rounded(x, y, 1, 1, 31, 31, 6.5)
    if outer <= 0:
        return CLEAR
    face = rounded(x, y, 3, 3, 29, 26.5, 5)
    if face > 0:
        t = y / 32
        return (66 - 30 * t, 63 - 30 * t, 74 - 32 * t, 0.97)
    return (214, 210, 200, 1) if y < 26.5 else (140, 136, 130, 1)


def burst(x, y):
    dx, dy = (x - 64) / 62, (y - 64) / 62
    d = math.hypot(dx, dy)
    if d >= 1:
        return CLEAR
    angle = math.atan2(dy, dx)
    rays = 0.5 + 0.5 * math.cos(angle * 12)
    rays = rays ** 3 * (0.75 + 0.25 * math.cos(angle * 5 + 1))
    soft = (1 - d) ** 1.6
    alpha = min(1, 0.8 * soft + 0.95 * rays * (1 - d) ** 0.9)
    return (255, 255, 255, alpha)


def main():
    POP.mkdir(parents=True, exist_ok=True)
    preview = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    for name, shader, size, ss in (
        ("Mouse", double(mouse), 128, 3), ("MouseLeft", double(side(-1)), 128, 3),
        ("MouseRight", double(side(1)), 128, 3), ("MouseMiddle", double(middle), 128, 3), ("Key", key, 32, 6),
        ("Burst", burst, 128, 2),
    ):
        pixels = render(shader, size, ss)
        write_tga(POP / f"{name}.tga", pixels, size)
        if preview:
            write_png(preview / f"{name}-preview.png", pixels, size, 256 // size)
        print(f"wrote {(POP / f'{name}.tga').relative_to(ROOT)}")


if __name__ == "__main__":
    main()
