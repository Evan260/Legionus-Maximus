"""Draws the loading bar, empty, onto a copy of the loading picture for Godot to show while the engine starts.

Godot shows the boot splash before any of the game's code runs, so the bar can only be there from the first moment if
it is part of that picture. The game then draws the same bar on the same pixels (scripts/load_bar.gd) and fills it.
The cells and colours here are load_bar.gd's at a zoom of one, so the two match pixel for pixel.

Usage: python tools/bake_splash.py PLAIN OUT [--art-pixel N] [--lift N]
  PLAIN        the loading picture without the bar, the one boot.gd and boot_cover.gd draw
  OUT          the splash to write, the one project.godot's application/boot_splash/image names
  --art-pixel  the picture's pixels to one pixel of its art (load_bar.gd's art_pixel, 4 unless boot.gd sets it)
  --lift       how far the bar's bottom sits above the picture's bottom (load_bar.gd's lift, 48 unless boot.gd sets it)
"""
import argparse

from PIL import Image

WIDTH = 512
HEIGHT = 28
OUTLINE = (0x3A, 0x22, 0x1A, 1.0)
TRACK = (round(0.227 * 255), round(0.133 * 255), round(0.102 * 255), 0.6)
SHADOW = (0, 0, 0, 0.3)


def blend(pixels, x0, y0, w, h, color):
    r, g, b, a = color
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            pr, pg, pb = pixels[x, y][:3]
            pixels[x, y] = (round(r * a + pr * (1 - a)), round(g * a + pg * (1 - a)), round(b * a + pb * (1 - a)))


def bake(plain, out, art_pixel, lift):
    picture = Image.open(plain).convert("RGB")
    px = picture.load()
    cols = WIDTH // art_pixel
    rows = HEIGHT // art_pixel
    left = (picture.width - WIDTH) // 2
    top = picture.height - lift - HEIGHT

    def cell(x, y, w, h, color):
        blend(px, left + x * art_pixel, top + y * art_pixel, w * art_pixel, h * art_pixel, color)

    # The same cells in the same order as LoadBar._draw with no gold.
    cell(1, rows, cols - 2, 1, SHADOW)
    cell(1, 1, cols - 2, rows - 2, TRACK)
    cell(1, 0, cols - 2, 1, OUTLINE)
    cell(1, rows - 1, cols - 2, 1, OUTLINE)
    cell(0, 1, 1, rows - 2, OUTLINE)
    cell(cols - 1, 1, 1, rows - 2, OUTLINE)
    picture.save(out, optimize=True)
    print(f"wrote {out}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("plain")
    parser.add_argument("out")
    parser.add_argument("--art-pixel", type=int, default=4)
    parser.add_argument("--lift", type=int, default=48)
    a = parser.parse_args()
    bake(a.plain, a.out, a.art_pixel, a.lift)
