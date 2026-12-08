"""Builds assets/ui/paper_atlas.png: every paper piece the interface is drawn from (numpy + Pillow).

    python3 tools/textures/build_ui_paper.py [--out assets/ui]

The HUD and the settings notebook draw these regions as 9-slice panels, so the whole interface
looks cut, torn and taped from paper while costing one texture and batched rectangles per frame.
Region rectangles and 9-slice margins are listed in REGIONS below and mirrored in
scripts/paper.gd (keep both in step). Each piece carries its own soft drop shadow inside its
margin. Output is reproducible (fixed seed).
"""
import argparse
import math
import os

import numpy as np
from PIL import Image, ImageFilter

SIZE = 1024
# name: (x, y, w, h)
REGIONS = {
    "sheet": (0, 0, 320, 320),        # cream writing paper, torn deckled edges
    "kraft": (320, 0, 320, 320),      # brown cardboard scrap, straight knife cuts, flute stripes
    "notebook": (640, 0, 384, 384),   # spiral notebook page: rings on top, red margin, ruled lines
    "label": (0, 320, 384, 96),       # white printed label, rounded corners, thin border
    "torn": (0, 416, 384, 96),        # strip torn off a sheet (notices, prompts)
    "ticket": (384, 320, 256, 128),   # ticket stub with punched notches (timer)
    "note": (384, 448, 128, 128),     # sticky note, white so the HUD tints it; curled corner
    "crumple": (512, 448, 128, 128),  # crease overlay (alpha) for knocked-out stickers
    "tape": (0, 512, 192, 48),        # translucent packing tape with torn ends
    "bookmark": (192, 512, 128, 48),  # notebook tab, white (tinted per page)
    "stamp": (912, 384, 96, 96),      # rubber-stamp ring (lane posts, marks)
    "button": (640, 384, 256, 80),    # card button: thicker board with a cut edge
    "torn_news": (0, 576, 384, 96),   # scrap of newsprint: grey paper, faint printed columns
    "torn_lined": (0, 672, 384, 96),  # scrap torn out of a school notebook: blue rules, red margin
    "strip": (0, 768, 256, 32),       # thin torn paper strip (slider groove; tinted for the fill)
    "pin": (256, 768, 48, 48),        # push pin seen from above (slider grabber)
}
RULE = 32  # notebook line spacing (pixels)


def noise(rng, h, w, sigma):
    white = rng.standard_normal((h, w))
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    kernel = np.exp(-2 * (math.pi ** 2) * ((fx * sigma) ** 2 + (fy * sigma) ** 2))
    field = np.real(np.fft.ifft2(np.fft.fft2(white) * kernel))
    field -= field.mean()
    return field / (np.abs(field).max() + 1e-9)


def edge_distance(h, w, inset):
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    return np.minimum(np.minimum(x - inset, w - 1 - inset - x), np.minimum(y - inset, h - 1 - inset - y))


def rounded_distance(h, w, inset, radius):
    """Signed distance (positive inside) to a rounded rectangle."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    cx, cy = (w - 1) / 2, (h - 1) / 2
    hx, hy = (w - 1) / 2 - inset - radius, (h - 1) / 2 - inset - radius
    qx = np.abs(x - cx) - hx
    qy = np.abs(y - cy) - hy
    outside = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0)
    return radius - outside


def compose(colour, alpha, shadow_offset=(3, 5), shadow_blur=4.0, shadow_alpha=0.38):
    """RGBA piece over its own soft shadow."""
    h, w = alpha.shape
    shadow = Image.fromarray((np.clip(alpha, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(shadow_blur))
    shadow = np.asarray(shadow).astype(np.float64) / 255.0
    shadow = np.roll(np.roll(shadow, shadow_offset[1], axis=0), shadow_offset[0], axis=1) * shadow_alpha
    out_a = alpha + shadow * (1 - alpha)
    rgb = colour * alpha[..., None] + np.array([0.12, 0.09, 0.06]) * (shadow * (1 - alpha))[..., None]
    rgb = rgb / np.maximum(out_a[..., None], 1e-6)
    return np.dstack([np.clip(rgb, 0, 1), np.clip(out_a, 0, 1)])


def paper_body(rng, h, w, base, fibre=0.03, blotch=0.04):
    value = np.ones((h, w))
    value += blotch * noise(rng, h, w, 18)
    value += fibre * noise(rng, h, w, 0.8)
    specks = rng.random((h, w)) < 0.0025
    value -= specks * 0.18
    return np.clip(np.array(base)[None, None, :] * value[..., None], 0, 1)


def sheet(rng, w, h):
    d = edge_distance(h, w, 12)
    jag = 3.5 * noise(rng, h, w, 2.5) + 2.0 * noise(rng, h, w, 0.7)
    alpha = np.clip((d + jag) / 1.2, 0, 1)
    colour = paper_body(rng, h, w, (0.97, 0.94, 0.86))
    # Deckled rim: a brighter fibrous band right at the tear.
    rim = np.clip(1 - np.abs(d + jag - 2.5) / 2.5, 0, 1)
    colour = colour * (1 - 0.25 * rim[..., None]) + 0.25 * rim[..., None]
    return compose(colour, alpha)


def kraft(rng, w, h):
    d = edge_distance(h, w, 11)
    cut = 0.6 * noise(rng, h, w, 4)
    alpha = np.clip((d + cut) / 0.8, 0, 1)
    colour = paper_body(rng, h, w, (0.74, 0.56, 0.38), fibre=0.05, blotch=0.06)
    x = np.arange(w)[None, :]
    flutes = 0.035 * np.sin(x / 5.5 * 2 * math.pi)
    colour = colour * (1 + flutes[..., None])
    # Cut edge: the exposed layers read lighter and grainier.
    band = np.clip(1 - (d + cut) / 3.0, 0, 1)
    colour = colour * (1 - 0.3 * band[..., None]) + np.array([0.86, 0.72, 0.52]) * 0.3 * band[..., None]
    return compose(colour, alpha)


def notebook(rng, w, h):
    d = edge_distance(h, w, 10)
    alpha = np.clip(d / 0.8, 0, 1)
    colour = paper_body(rng, h, w, (0.985, 0.975, 0.94), fibre=0.015, blotch=0.02)
    y, x = np.mgrid[0:h, 0:w]
    top = 80
    lines = (y >= top) & (y < h - 24) & ((y - top) % RULE == RULE - 2)
    colour[lines] = colour[lines] * np.array([0.72, 0.82, 0.95])
    margin = (x >= 58) & (x <= 59) & (y > 40)
    colour[margin] = np.array([0.88, 0.45, 0.42])
    # Spiral: punched holes and wire rings every 32 px along the top (tile-safe in the 48..336 band).
    for cx in range(16, w, 32):
        hole = np.hypot(x - cx, y - 34) < 5.5
        colour[hole] = np.array([0.18, 0.16, 0.15])
        ring = (np.abs(np.hypot((x - cx) * 1.0, (y - 20) * 0.55) - 9) < 2.2) & (y < 36)
        colour[ring] = np.array([0.55, 0.57, 0.6]) + 0.25 * (y[ring, None] < 16)
        alpha[ring] = 1
    alpha[(y < 12) & ~(np.abs(np.hypot((x - (x // 32) * 32 - 16) * 1.0, (y - 20) * 0.55) - 9) < 2.2)] = 0
    return compose(colour, alpha, shadow_offset=(4, 7), shadow_blur=5)


def label(rng, w, h):
    d = rounded_distance(h, w, 10, 9)
    alpha = np.clip(d / 1.0, 0, 1)
    colour = paper_body(rng, h, w, (0.99, 0.98, 0.95), fibre=0.012, blotch=0.015)
    border = (d > 5) & (d < 6.4)
    colour[border] = colour[border] * 0.78
    return compose(colour, alpha, shadow_offset=(2, 3), shadow_blur=3, shadow_alpha=0.3)


def torn(rng, w, h):
    d = edge_distance(h, w, 9)
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    # Long sides torn hard, short sides cut clean.
    jag = np.where(np.minimum(y, h - 1 - y) < np.minimum(x, w - 1 - x), 3.2 * noise(rng, h, w, 1.6), 0.4 * noise(rng, h, w, 3))
    alpha = np.clip((d + jag) / 1.1, 0, 1)
    colour = paper_body(rng, h, w, (0.975, 0.955, 0.9))
    rim = np.clip(1 - np.abs(d + jag - 2) / 2, 0, 1)
    colour = colour * (1 - 0.3 * rim[..., None]) + 0.3 * rim[..., None]
    return compose(colour, alpha, shadow_offset=(2, 4), shadow_blur=3)


def torn_all_sides(rng, w, h, inset, strength=3.0):
    d = edge_distance(h, w, inset)
    jag = strength * noise(rng, h, w, 1.6) + 1.2 * noise(rng, h, w, 0.6)
    return d + jag


def torn_news(rng, w, h):
    d = torn_all_sides(rng, w, h, 9)
    alpha = np.clip(d / 1.1, 0, 1)
    colour = paper_body(rng, h, w, (0.9, 0.885, 0.84), fibre=0.035, blotch=0.05)
    y, x = np.mgrid[0:h, 0:w]
    # Faint printed lines of text in the margins only (the middle stretches), broken into words.
    words = noise(rng, h, w, 3.5) > -0.1
    rows = ((y % 7) < 2) & ((y < 30) | (y > h - 30)) & words & (d > 5)
    colour[rows] = colour[rows] * 0.91
    rim = np.clip(1 - np.abs(d - 2) / 2, 0, 1)
    colour = colour * (1 - 0.35 * rim[..., None]) + 0.35 * rim[..., None]
    return compose(colour, alpha, shadow_offset=(2, 4), shadow_blur=3)


def torn_lined(rng, w, h):
    d = torn_all_sides(rng, w, h, 9, strength=2.4)
    alpha = np.clip(d / 1.1, 0, 1)
    colour = paper_body(rng, h, w, (0.99, 0.985, 0.96), fibre=0.012, blotch=0.02)
    y, x = np.mgrid[0:h, 0:w]
    # Rules sit inside the top and bottom 9-slice bands so they survive any strip height.
    rules = ((np.abs(y - 21) < 0.8) | (np.abs(y - h + 22) < 0.8)) & (d > 1)
    colour[rules] = colour[rules] * np.array([0.72, 0.82, 0.96])
    margin = (np.abs(x - 22) < 0.9) & (d > 1)
    colour[margin] = np.array([0.9, 0.5, 0.47])
    rim = np.clip(1 - np.abs(d - 2) / 2, 0, 1)
    colour = colour * (1 - 0.25 * rim[..., None]) + 0.25 * rim[..., None]
    return compose(colour, alpha, shadow_offset=(2, 4), shadow_blur=3)


def strip(rng, w, h):
    d = torn_all_sides(rng, w, h, 8, strength=1.4)
    alpha = np.clip(d / 1.0, 0, 1)
    colour = paper_body(rng, h, w, (1.0, 1.0, 1.0), fibre=0.02, blotch=0.03)
    return compose(colour, alpha, shadow_offset=(1, 2), shadow_blur=1.5, shadow_alpha=0.35)


def pin(rng, w, h):
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    cx, cy = w / 2 - 2, h / 2 - 2
    r = np.hypot(x - cx, y - cy)
    alpha = np.clip(13.5 - r, 0, 1)
    shade = np.clip(1 - np.hypot(x - cx + 4, y - cy + 4) / 16, 0, 1)
    colour = np.zeros((h, w, 3)) + np.array([0.78, 0.2, 0.17])
    colour = colour * (0.75 + 0.5 * shade[..., None])
    rim = np.clip(1 - np.abs(r - 9) / 1.2, 0, 1)
    colour = colour * (1 - 0.25 * rim[..., None])
    glint = np.hypot(x - cx + 4, y - cy + 4) < 2.6
    colour[glint] = np.array([1.0, 0.85, 0.8])
    return compose(colour, alpha, shadow_offset=(3, 4), shadow_blur=2.5, shadow_alpha=0.45)


def ticket(rng, w, h):
    d = edge_distance(h, w, 10)
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    for cx in (10, w - 11):
        d = np.minimum(d, np.hypot(x - cx, y - h / 2) - 13)
    perforation = ((np.abs(x - 42) < 1.2) | (np.abs(x - (w - 43)) < 1.2)) & ((y.astype(int) // 5) % 2 == 0) & (d > 3)
    alpha = np.clip(d / 0.8, 0, 1)
    colour = paper_body(rng, h, w, (0.99, 0.91, 0.78), fibre=0.02, blotch=0.03)
    colour[perforation] = colour[perforation] * 0.7
    inner = (d > 6) & (d < 7.2)
    colour[inner] = colour[inner] * 0.85
    return compose(colour, alpha)


def note(rng, w, h):
    d = edge_distance(h, w, 8)
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    corner = (x + y) > (w + h - 2 * 8 - 26)
    alpha = np.clip(d / 0.8, 0, 1) * (~corner)
    colour = paper_body(rng, h, w, (1.0, 1.0, 1.0), fibre=0.015, blotch=0.02)
    # Adhesive strip slightly darker at the top, curl shading towards the folded corner.
    colour *= (1 - 0.06 * (y < 26))[..., None]
    curl = np.clip(((x + y) - (w + h - 80)) / 60, 0, 1)
    colour *= (1 - 0.12 * curl)[..., None]
    fold = ((x + y) > (w + h - 2 * 8 - 26)) & ((x + y) < (w + h - 2 * 8 - 4)) & (x < w - 8) & (y < h - 8)
    alpha = np.where(fold, 1.0, alpha)
    colour[fold] = np.array([0.82, 0.82, 0.8])
    return compose(colour, alpha, shadow_offset=(3, 5), shadow_blur=3.5)


def crumple(rng, w, h):
    alpha = np.zeros((h, w))
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    for _ in range(9):
        a = rng.uniform(0, math.pi)
        px, py = rng.uniform(16, w - 16), rng.uniform(16, h - 16)
        dist = np.abs((x - px) * math.sin(a) - (y - py) * math.cos(a))
        alpha = np.maximum(alpha, np.clip(1 - dist / 1.6, 0, 1) * rng.uniform(0.35, 0.7))
    alpha *= np.clip(edge_distance(h, w, 8) / 6, 0, 1)
    colour = np.zeros((h, w, 3)) + 0.2
    return np.dstack([colour, alpha])


def tape(rng, w, h):
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    zig = 3 * np.abs(((y / 4) % 2) - 1)
    d = np.minimum(np.minimum(x - 6 - zig, w - 7 - zig - x), np.minimum(y - 8, h - 9 - y))
    alpha = np.clip(d, 0, 1) * 0.62
    colour = np.zeros((h, w, 3)) + np.array([0.98, 0.9, 0.62])
    colour *= (1 + 0.05 * noise(rng, h, w, 2))[..., None]
    return np.dstack([np.clip(colour, 0, 1), alpha])


def bookmark(rng, w, h):
    d = rounded_distance(h + 20, w, 6, 7)[:h]
    alpha = np.clip(d / 0.8, 0, 1)
    colour = paper_body(rng, h, w, (1.0, 1.0, 1.0), fibre=0.012, blotch=0.02)
    return compose(colour, alpha, shadow_offset=(1, -2), shadow_blur=2.5, shadow_alpha=0.3)


def stamp(rng, w, h):
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    r = np.hypot(x - w / 2, y - h / 2)
    ring = np.clip(1 - np.abs(r - 38) / 3.2, 0, 1) + np.clip(1 - np.abs(r - 31) / 1.4, 0, 1) * 0.8
    ink = np.clip(ring, 0, 1) * np.clip(0.75 + 0.5 * noise(rng, h, w, 1.5), 0, 1)
    return np.dstack([np.ones((h, w, 3)), ink])


def button(rng, w, h):
    d = edge_distance(h, w, 9)
    alpha = np.clip(d / 0.8, 0, 1)
    colour = paper_body(rng, h, w, (1.0, 1.0, 1.0), fibre=0.02, blotch=0.03)
    band = np.clip(1 - d / 4.0, 0, 1)
    colour = colour * (1 - 0.22 * band[..., None])
    y = np.mgrid[0:h, 0:w][0]
    colour *= (1 - 0.08 * (y > h - 16))[..., None]
    return compose(colour, alpha, shadow_offset=(2, 4), shadow_blur=2.5, shadow_alpha=0.42)


BUILDERS = {"sheet": sheet, "kraft": kraft, "notebook": notebook, "label": label, "torn": torn, "ticket": ticket,
            "note": note, "crumple": crumple, "tape": tape, "bookmark": bookmark, "stamp": stamp, "button": button,
            "torn_news": torn_news, "torn_lined": torn_lined, "strip": strip, "pin": pin}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui"))
    args = parser.parse_args()
    rng = np.random.default_rng(20261206)
    atlas = np.zeros((SIZE, SIZE, 4))
    for name, (x, y, w, h) in REGIONS.items():
        atlas[y:y + h, x:x + w] = BUILDERS[name](rng, w, h)
    os.makedirs(args.out, exist_ok=True)
    path = os.path.join(args.out, "paper_atlas.png")
    Image.fromarray((np.clip(atlas, 0, 1) * 255).astype(np.uint8), "RGBA").save(path, optimize=True)
    print("wrote", os.path.normpath(path))


if __name__ == "__main__":
    main()
