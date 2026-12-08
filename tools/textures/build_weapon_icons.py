"""Builds assets/ui/weapon_icons.png: ballpoint-pen drawings of every catalogue item plus the
kill-feed marks (numpy + Pillow).

    godot --path . --script res://tools/render_weapon_icons.gd     # side renders (needs a display)
    python3 tools/textures/build_weapon_icons.py [--renders tools/icons/renders] [--out assets/ui]

Each item comes from two flat renders (view normals and depth). The outline is the silhouette,
inner lines are normal and depth breaks, shadowed faces get diagonal hatching, and the whole
drawing is warped by a little low-frequency noise so it looks drawn by hand. Ink is white with
alpha so the HUD tints it (blue pen on paper, team colours in the kill feed).

Layout (keep scripts/weapon_icons.gd in step): items 0..19 in a 4-column grid of 256x128 cells
from the top left (workshop cards, HUD slots), one row of 128x128 marks at y = 640 in MARKS order,
then a BOLD set of the items (thick outline, hatched fill, for the kill feed) as an 8-column grid
of 128x64 cells at y = 768, and the 64x64 token (the shop currency) at (0, 960).
"""
import argparse
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CELL = (256, 128)
COLUMNS = 4
ITEMS = 20
MARK = 128
MARK_ROW = 640
MARKS = ["head", "wall", "smoke", "blind", "air", "noscope", "fall", "assist"]
BOLD_CELL = (128, 64)
BOLD_COLUMNS = 8
BOLD_ROW = 768
TOKEN = (0, 960, 64)
SIZE = (1024, 1024)
# Stroke sets at render scale (1024x512): outline width, inner line radius, hatch spacing and
# width, whether every inside face is hatched (bold reads as a filled shape when tiny).
FINE = {"outline": (7, 6), "inner": 3, "hatch": (26, 6), "fill": False, "cell": CELL}
BOLD = {"outline": (13, 11), "inner": 5, "hatch": (20, 9), "fill": True, "cell": BOLD_CELL}
SCALE = 4  # renders and marks are drawn at 4x and reduced, which softens the pen line


def noise(rng, h, w, sigma):
    white = rng.standard_normal((h, w))
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    kernel = np.exp(-2 * (math.pi ** 2) * ((fx * sigma) ** 2 + (fy * sigma) ** 2))
    field = np.real(np.fft.ifft2(np.fft.fft2(white) * kernel))
    field -= field.mean()
    return field / (np.abs(field).max() + 1e-9)


def grow(mask, radius):
    image = Image.fromarray((mask * 255).astype(np.uint8))
    return np.asarray(image.filter(ImageFilter.MaxFilter(radius * 2 + 1))) > 127


def shrink(mask, radius):
    image = Image.fromarray((mask * 255).astype(np.uint8))
    return np.asarray(image.filter(ImageFilter.MinFilter(radius * 2 + 1))) > 127


def wobble(rng, ink, amount):
    """Moves every pixel by a smooth random offset: a steady hand that is not a ruler."""
    h, w = ink.shape
    dx = noise(rng, h, w, 40) * amount
    dy = noise(rng, h, w, 40) * amount
    y, x = np.mgrid[0:h, 0:w]
    sx = np.clip((x + dx).round().astype(int), 0, w - 1)
    sy = np.clip((y + dy).round().astype(int), 0, h - 1)
    return ink[sy, sx]


def pen_texture(rng, ink):
    """Ballpoint ink is uneven: a little lighter in streaks."""
    h, w = ink.shape
    return ink * np.clip(0.82 + 0.25 * noise(rng, h, w, 2.0), 0.6, 1.0)


def sketch(rng, normal_path, depth_path, style):
    normal_image = np.asarray(Image.open(normal_path).convert("RGBA")).astype(np.float64) / 255.0
    depth_image = np.asarray(Image.open(depth_path).convert("RGBA")).astype(np.float64) / 255.0
    mask = normal_image[..., 3] > 0.5
    n = normal_image[..., :3] * 2.0 - 1.0
    depth = depth_image[..., 0]
    h, w = mask.shape

    # Silhouette: a firm outer line.
    outline = grow(mask, style["outline"][0]) & ~shrink(mask, style["outline"][1])
    # Inner lines where the surface turns or steps in depth.
    turn = np.zeros((h, w))
    step = np.zeros((h, w))
    for axis in (0, 1):
        turn = np.maximum(turn, np.abs(np.diff(n, axis=axis, prepend=n[:1] if axis == 0 else n[:, :1])).sum(-1))
        step = np.maximum(step, np.abs(np.diff(depth, axis=axis, prepend=depth[:1] if axis == 0 else depth[:, :1])))
    inner = ((turn > 0.45) | (step > 0.08)) & shrink(mask, 5)
    inner = grow(inner, style["inner"])
    # Hatching on faces turned away from the light (top left), cross-hatching in the darkest.
    light = np.array([-0.35, 0.75, 0.55])
    light /= np.linalg.norm(light)
    lit = (n * light).sum(-1)
    y, x = np.mgrid[0:h, 0:w]
    inside = shrink(mask, 8)
    spacing, width = style["hatch"]
    shaded = np.ones_like(lit, dtype=bool) if style["fill"] else lit < 0.42
    hatch = inside & shaded & (((x + y) % spacing) < width)
    cross = inside & (lit < 0.12) & (((x - y) % spacing) < width)

    ink = np.maximum.reduce([outline * 1.0, inner * 0.85, hatch * 0.55, cross * 0.5])
    ink = wobble(rng, ink, 5.0)
    ink = pen_texture(rng, ink)
    return fit(ink, style["cell"])


def fit(ink, cell):
    """Crops to the drawing and scales it into `cell`, keeping the aspect ratio, centred."""
    rows = np.where(ink.max(1) > 0.05)[0]
    cols = np.where(ink.max(0) > 0.05)[0]
    if rows.size == 0:
        return np.zeros((cell[1], cell[0]))
    crop = ink[rows[0]:rows[-1] + 1, cols[0]:cols[-1] + 1]
    pad = 6
    room = (cell[0] - pad * 2, cell[1] - pad * 2)
    scale = min(room[0] / crop.shape[1], room[1] / crop.shape[0])
    size = (max(1, round(crop.shape[1] * scale)), max(1, round(crop.shape[0] * scale)))
    image = Image.fromarray((np.clip(crop, 0, 1) * 255).astype(np.uint8)).resize(size, Image.LANCZOS)
    out = np.zeros((cell[1], cell[0]))
    ox, oy = (cell[0] - size[0]) // 2, (cell[1] - size[1]) // 2
    out[oy:oy + size[1], ox:ox + size[0]] = np.asarray(image).astype(np.float64) / 255.0
    return out


class Pen:
    """Hand-drawn strokes on a SCALE-times canvas: every line is a slightly shaky polyline."""

    def __init__(self, rng, size, weight=1.0):
        self.rng = rng
        self.weight = weight
        self.size = size
        self.image = Image.new("L", (size * SCALE, size * SCALE), 0)
        self.draw = ImageDraw.Draw(self.image)

    def line(self, points, width=3.2, closed=False):
        if closed:
            points = list(points) + [points[0]]
        # A slow sideways drift along the stroke (two sine waves with random phase), not white noise.
        phase = self.rng.uniform(0, 2 * math.pi, 2)
        shaky = []
        travelled = 0.0
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            length = math.hypot(bx - ax, by - ay)
            nx, ny = (-(by - ay) / length, (bx - ax) / length) if length > 0 else (0.0, 0.0)
            steps = max(1, int(length / 3))
            for i in range(steps):
                t = i / steps
                s = travelled + length * t
                drift = 0.9 * math.sin(s / 17 + phase[0]) + 0.4 * math.sin(s / 6 + phase[1])
                shaky.append(((ax + (bx - ax) * t + nx * drift) * SCALE, (ay + (by - ay) * t + ny * drift) * SCALE))
            travelled += length
        shaky.append((points[-1][0] * SCALE, points[-1][1] * SCALE))
        width *= self.weight
        self.draw.line(shaky, fill=255, width=int(width * SCALE), joint="curve")
        radius = width * SCALE / 2
        for px, py in (shaky[0], shaky[-1]):
            self.draw.ellipse((px - radius, py - radius, px + radius, py + radius), fill=255)

    def circle(self, cx, cy, r, width=3.2, start=0.0, end=360.0):
        count = max(12, int(r * 1.2))
        points = [(cx + r * math.cos(math.radians(start + (end - start) * i / count)),
                   cy + r * math.sin(math.radians(start + (end - start) * i / count))) for i in range(count + 1)]
        self.line(points, width)

    def result(self):
        reduced = self.image.resize((self.size, self.size), Image.LANCZOS)
        return np.asarray(reduced).astype(np.float64) / 255.0


def mark(rng, name):
    # Marks are shown at about 24 px: strokes much heavier than a drawing at full size.
    pen = Pen(rng, MARK, weight=2.3)
    if name == "head":
        # A cardboard-box head with flaps and a crosshair over it.
        pen.line([(36, 50), (92, 50), (92, 102), (36, 102)], closed=True)
        pen.line([(36, 50), (24, 38)])
        pen.line([(92, 50), (104, 38)])
        pen.line([(50, 72), (58, 72)], 4.5)
        pen.line([(70, 72), (78, 72)], 4.5)
        pen.circle(64, 76, 40, 3.0)
        pen.line([(64, 22), (64, 40)], 3.0)
        pen.line([(64, 112), (64, 124)], 3.0)
        pen.line([(10, 76), (26, 76)], 3.0)
        pen.line([(102, 76), (118, 76)], 3.0)
    elif name == "wall":
        # A panel with a drop punched through it.
        pen.line([(52, 16), (76, 24), (76, 112), (52, 104)], closed=True)
        pen.line([(58, 40), (70, 44)], 2.2)
        pen.line([(58, 84), (70, 88)], 2.2)
        pen.line([(8, 66), (118, 62)], 4.0)
        pen.line([(102, 50), (120, 62), (102, 76)])
        for dx, dy in [(-4, -10), (4, -12), (-2, 12), (6, 10)]:
            pen.line([(64 + dx * 0.4, 64 + dy * 0.4), (64 + dx * 1.8, 64 + dy * 1.8)], 2.4)
    elif name == "smoke":
        # Three puffs of a smoke cloud.
        pen.circle(42, 74, 22)
        pen.circle(70, 58, 26, start=150, end=400)
        pen.circle(92, 80, 20, start=250, end=520)
        pen.line([(24, 94), (108, 96)])
        pen.line([(36, 108), (64, 108)], 2.4)
        pen.line([(72, 114), (96, 112)], 2.4)
    elif name == "blind":
        # An eye squinting against a flash: lid curves, a shut lash line and rays.
        pen.line([(22, 70), (42, 56), (64, 52), (86, 56), (106, 70)])
        pen.line([(22, 70), (42, 82), (64, 86), (86, 82), (106, 70)])
        for x in (40, 54, 68, 82, 94):
            pen.line([(x, 84), (x - 3, 96)], 2.4)
        for angle in (-150, -120, -90, -60, -30):
            a = math.radians(angle)
            pen.line([(64 + 44 * math.cos(a), 54 + 44 * math.sin(a)), (64 + 58 * math.cos(a), 54 + 58 * math.sin(a))], 2.8)
    elif name == "air":
        # A jump: an arrow going up off a ground line, with a dashed hop arc behind it.
        pen.line([(64, 104), (64, 22)], 4.2)
        pen.line([(44, 44), (64, 20), (84, 44)], 4.2)
        pen.line([(26, 114), (102, 114)], 3.0)
        for start in (0, 2, 4):
            pen.circle(64, 92, 46, 2.4, start=200 + start * 14, end=210 + start * 14)
            pen.circle(64, 92, 46, 2.4, start=284 + start * 14, end=294 + start * 14)
    elif name == "noscope":
        # A scope ring with its cross, struck out.
        pen.circle(64, 64, 36)
        pen.line([(64, 34), (64, 94)], 2.4)
        pen.line([(34, 64), (94, 64)], 2.4)
        pen.line([(22, 106), (106, 22)], 4.2)
    elif name == "fall":
        # A knocked-out box head: X eyes and a flat mouth.
        pen.line([(28, 36), (100, 36), (100, 104), (28, 104)], closed=True)
        pen.line([(28, 36), (16, 22)])
        pen.line([(100, 36), (112, 22)])
        for cx in (48, 80):
            pen.line([(cx - 8, 56), (cx + 8, 72)], 4.0)
            pen.line([(cx + 8, 56), (cx - 8, 72)], 4.0)
        pen.line([(46, 88), (82, 88)], 3.6)
    elif name == "assist":
        # A plus sign, as if added in a hurry.
        pen.line([(64, 26), (62, 102)], 6.0)
        pen.line([(26, 66), (102, 62)], 6.0)
    return pen_texture(rng, pen.result())


def token(rng):
    """The workshop currency: a coin with a rim and a water drop stamped in it."""
    pen = Pen(rng, TOKEN[2], weight=1.5)
    pen.circle(32, 32, 27, 3.0)
    pen.circle(32, 32, 20, 1.6, start=20, end=340)
    pen.line([(32, 17), (24, 32), (24, 37), (28, 43), (32, 45), (36, 43), (40, 37), (40, 32), (32, 17)], 2.6)
    pen.line([(28, 35), (29, 39)], 1.8)
    return pen_texture(rng, pen.result())


def main():
    here = os.path.dirname(__file__)
    parser = argparse.ArgumentParser()
    parser.add_argument("--renders", default=os.path.join(here, "..", "icons", "renders"))
    parser.add_argument("--out", default=os.path.join(here, "..", "..", "assets", "ui"))
    args = parser.parse_args()
    rng = np.random.default_rng(20261207)
    alpha = np.zeros((SIZE[1], SIZE[0]))
    for index in range(ITEMS):
        paths = (os.path.join(args.renders, "%02d_normal.png" % index), os.path.join(args.renders, "%02d_depth.png" % index))
        x, y = (index % COLUMNS) * CELL[0], (index // COLUMNS) * CELL[1]
        alpha[y:y + CELL[1], x:x + CELL[0]] = sketch(rng, *paths, FINE)
        x, y = (index % BOLD_COLUMNS) * BOLD_CELL[0], BOLD_ROW + (index // BOLD_COLUMNS) * BOLD_CELL[1]
        alpha[y:y + BOLD_CELL[1], x:x + BOLD_CELL[0]] = sketch(rng, *paths, BOLD)
    for index, name in enumerate(MARKS):
        alpha[MARK_ROW:MARK_ROW + MARK, index * MARK:(index + 1) * MARK] = mark(rng, name)
    x, y, size = TOKEN
    alpha[y:y + size, x:x + size] = token(rng)
    rgba = np.dstack([np.ones(alpha.shape + (3,)), np.clip(alpha, 0, 1)])
    os.makedirs(args.out, exist_ok=True)
    path = os.path.join(args.out, "weapon_icons.png")
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(path, optimize=True)
    print("wrote", os.path.normpath(path))


if __name__ == "__main__":
    main()
