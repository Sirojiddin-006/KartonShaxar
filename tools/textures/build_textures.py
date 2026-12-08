"""Builds the tileable cardboard textures in assets/textures/ (numpy + Pillow).

    python3 tools/textures/build_textures.py [--out assets/textures]

Every texture is generated from a fixed seed, so the output is reproducible.
- cardboard_albedo.png / cardboard_normal.png: wall board (one repeat = 2.4 m), fibres, flutes,
  creases, water rings and specks. Albedo is a detail map around 0.8 that the shader multiplies with
  the surface tint (x1.25), so per-instance colours stay as they were.
- street_albedo.png / street_normal.png: floor board (one repeat = 6 m = one street cell), sheet
  seams, tape patches, scuffs and shoe marks.
- decals.png: 4x4 atlas of printed ink marks (RGBA) for walls, crates and the actors.
"""
import argparse
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"


def periodic_noise(rng, size, sigma_x, sigma_y=None):
    """Tileable gaussian-filtered noise, normalised to -1..1."""
    sigma_y = sigma_x if sigma_y is None else sigma_y
    white = rng.standard_normal((size, size))
    fy = np.fft.fftfreq(size)[:, None]
    fx = np.fft.fftfreq(size)[None, :]
    kernel = np.exp(-2 * (math.pi ** 2) * ((fx * sigma_x) ** 2 + (fy * sigma_y) ** 2))
    field = np.real(np.fft.ifft2(np.fft.fft2(white) * kernel))
    field -= field.mean()
    return field / (np.abs(field).max() + 1e-9)


def wrap_distance(size, cx, cy):
    y, x = np.mgrid[0:size, 0:size].astype(np.float64)
    dx = np.abs(x - cx)
    dy = np.abs(y - cy)
    dx = np.minimum(dx, size - dx)
    dy = np.minimum(dy, size - dy)
    return dx, dy


def segment_distance(size, a, b):
    """Distance from every pixel to segment a-b on a torus (drawn once per wrap offset)."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float64)
    best = np.full((size, size), 1e9)
    for ox in (-size, 0, size):
        for oy in (-size, 0, size):
            ax, ay = a[0] + ox, a[1] + oy
            bx, by = b[0] + ox, b[1] + oy
            vx, vy = bx - ax, by - ay
            t = np.clip(((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy), 0, 1)
            d = np.hypot(x - (ax + t * vx), y - (ay + t * vy))
            best = np.minimum(best, d)
    return best


def normal_from_height(height, strength):
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    n = np.stack([-gx, gy, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def to_rgb(value, warmth=(1.03, 1.0, 0.94)):
    rgb = np.stack([value * warmth[0], value * warmth[1], value * warmth[2]], axis=-1)
    return (np.clip(rgb, 0, 1) * 255).astype(np.uint8)


def cardboard(rng, size=512):
    value = np.full((size, size), 0.80)
    height = np.zeros((size, size))
    value += 0.055 * periodic_noise(rng, size, 40)
    fibres = periodic_noise(rng, size, 0.6, 5.0)
    value += 0.035 * fibres
    height += 0.25 * fibres
    value += 0.03 * periodic_noise(rng, size, 1.2)
    # Flutes show through the liner as faint vertical ribs (period 8 px = 2.5 cm).
    x = np.arange(size)[None, :].repeat(size, 0)
    flute = np.sin(x / size * 2 * math.pi * 64)
    value += 0.012 * flute
    height += 0.5 * flute
    # Creases: a dark fold line with a light shoulder.
    for _ in range(5):
        a = rng.uniform(0, size, 2)
        angle = rng.uniform(0, math.pi)
        length = rng.uniform(size * 0.15, size * 0.45)
        b = a + length * np.array([math.cos(angle), math.sin(angle)])
        d = segment_distance(size, a, b)
        line = np.exp(-(d / 1.3) ** 2)
        shoulder = np.exp(-((d - 2.5) / 1.6) ** 2)
        value += -0.10 * line + 0.03 * shoulder
        height += -3.0 * line
    # Old water rings.
    for _ in range(2):
        cx, cy = rng.uniform(0, size, 2)
        radius = rng.uniform(30, 70)
        dx, dy = wrap_distance(size, cx, cy)
        r = np.hypot(dx, dy * rng.uniform(0.8, 1.2))
        wobble = 1.0 + 0.08 * periodic_noise(rng, size, 6)
        ring = np.exp(-((r - radius * wobble) / 2.2) ** 2)
        inside = (r < radius * wobble) * 0.015
        value += -0.04 * ring - inside
    # Specks of recycled fibre.
    for _ in range(900):
        cx, cy = rng.integers(0, size, 2)
        shade = rng.uniform(0.12, 0.35) * (1 if rng.random() < 0.8 else -0.6)
        value[cy % size, cx % size] -= shade
        if rng.random() < 0.3:
            value[cy % size, (cx + 1) % size] -= shade * 0.6
    return to_rgb(value), normal_from_height(height, 1.6)


def street(rng, size=512):
    value = np.full((size, size), 0.78)
    height = np.zeros((size, size))
    value += 0.07 * periodic_noise(rng, size, 60)
    value += 0.04 * periodic_noise(rng, size, 8)
    grain = periodic_noise(rng, size, 0.8)
    value += 0.03 * grain
    height += 0.3 * grain
    # Sheet seams every half tile (3 m sheets).
    y, x = np.mgrid[0:size, 0:size].astype(np.float64)
    for axis in (x, y):
        for seam in (0, size // 2):
            d = np.abs(axis - seam)
            d = np.minimum(d, size - d)
            groove = np.exp(-(d / 1.4) ** 2)
            value -= 0.16 * groove
            height -= 4.0 * groove
    # Tape patches over the seams.
    for _ in range(6):
        cx = rng.choice([0, size // 2]) + rng.uniform(-6, 6)
        cy = rng.uniform(0, size)
        w, h = rng.uniform(24, 40), rng.uniform(70, 150)
        if rng.random() < 0.5:
            cx, cy, w, h = cy, cx, h, w
        dx, dy = wrap_distance(size, cx, cy)
        inside = ((dx < w / 2) & (dy < h / 2)).astype(np.float64)
        soft = np.array(Image.fromarray((inside * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0))) / 255.0
        value = value * (1 - 0.6 * soft) + 0.86 * 0.6 * soft
        height += 1.2 * soft
    # Scuffs and shoe marks.
    for _ in range(40):
        a = rng.uniform(0, size, 2)
        angle = rng.uniform(0, math.pi * 2)
        b = a + rng.uniform(8, 30) * np.array([math.cos(angle), math.sin(angle)])
        d = segment_distance(size, a, b)
        value -= 0.05 * np.exp(-(d / rng.uniform(1.0, 2.5)) ** 2)
    for _ in range(1600):
        cx, cy = rng.integers(0, size, 2)
        value[cy, cx] -= rng.uniform(0.08, 0.25)
    return to_rgb(value, (1.0, 1.0, 0.97)), normal_from_height(height, 1.2)


def grunge(cell, rng, amount=0.45):
    """Stamped-ink look: knock holes into the alpha channel."""
    size = cell.size[0]
    noise = periodic_noise(rng, size, 1.5) * 0.5 + periodic_noise(rng, size, 6) * 0.5
    keep = np.clip(1.0 - amount * np.maximum(noise, 0) * 2.2, 0, 1)
    data = np.array(cell).astype(np.float64)
    data[..., 3] *= keep
    return Image.fromarray(data.astype(np.uint8))


def decals(rng, cell=256):
    atlas = Image.new("RGBA", (cell * 4, cell * 4), (0, 0, 0, 0))
    ink = (38, 45, 53, 255)
    red = (176, 52, 44, 255)
    teal = (40, 160, 150, 255)
    coral = (220, 96, 76, 255)
    bold = lambda size: ImageFont.truetype(FONT_BOLD, size)
    mono = lambda size: ImageFont.truetype(FONT_MONO, size)

    def new():
        image = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
        return image, ImageDraw.Draw(image)

    def centered(draw, text, font, y, fill):
        box = draw.textbbox((0, 0), text, font=font)
        draw.text(((cell - (box[2] - box[0])) / 2 - box[0], y), text, font=font, fill=fill)

    def arrow(draw, cx, top, bottom, width, fill):
        draw.polygon([(cx, top), (cx - width, top + width * 1.1), (cx + width, top + width * 1.1)], fill=fill)
        draw.rectangle([cx - width * 0.35, top + width * 1.05, cx + width * 0.35, bottom], fill=fill)

    cells = []
    # 0: this side up
    image, draw = new()
    draw.rectangle([28, 28, cell - 28, cell - 28], outline=ink, width=9)
    arrow(draw, cell * 0.37, 58, 190, 34, ink)
    arrow(draw, cell * 0.63, 58, 190, 34, ink)
    cells.append(image)
    # 1: fragile
    image, draw = new()
    draw.polygon([(78, 40), (178, 40), (160, 110), (96, 110)], outline=red, width=10)
    draw.line([(128, 110), (128, 168)], fill=red, width=10)
    draw.line([(96, 172), (160, 172)], fill=red, width=10)
    draw.line([(112, 55), (128, 78), (118, 98)], fill=red, width=5)
    centered(draw, "MO‘RT", bold(40), 192, red)
    cells.append(image)
    # 2: keep dry (umbrella)
    image, draw = new()
    draw.pieslice([48, 40, 208, 160], 180, 360, fill=ink)
    draw.line([(128, 100), (128, 170)], fill=ink, width=10)
    draw.arc([108, 150, 140, 190], 0, 180, fill=ink, width=10)
    for x in (70, 100, 160, 190):
        draw.ellipse([x - 5, 20, x + 5, 34], fill=ink)
    centered(draw, "QURUQ SAQLANG", bold(24), 204, ink)
    cells.append(image)
    # 3: recycling loop
    image, draw = new()
    for k in range(3):
        start = k * 120 + 10
        draw.arc([50, 50, 206, 206], start, start + 95, fill=ink, width=18)
        a = math.radians(start + 100)
        tip = (128 + 78 * math.cos(a), 128 + 78 * math.sin(a))
        back = math.radians(start + 80)
        left = (128 + 52 * math.cos(back), 128 + 52 * math.sin(back))
        right = (128 + 104 * math.cos(back), 128 + 104 * math.sin(back))
        draw.polygon([tip, left, right], fill=ink)
    cells.append(image)
    # 4: barcode
    image, draw = new()
    draw.rectangle([30, 60, 226, 196], fill=(236, 230, 214, 255))
    x = 44
    while x < 210:
        w = int(rng.choice([2, 3, 5, 7]))
        draw.rectangle([x, 72, x + w, 164], fill=ink)
        x += w + int(rng.choice([3, 4, 6]))
    draw.text((52, 168), "4 780123 270191", font=mono(20), fill=ink)
    cells.append(image)
    # 5: city stamp
    image, draw = new()
    draw.rectangle([18, 70, cell - 18, 186], outline=red, width=8)
    draw.rectangle([30, 82, cell - 30, 174], outline=red, width=3)
    centered(draw, "KARTON", bold(42), 86, red)
    centered(draw, "SHAHAR", bold(42), 128, red)
    image = image.rotate(-9, resample=Image.BICUBIC)
    cells.append(image)
    # 6: stencil number
    image, draw = new()
    centered(draw, "№27", bold(110), 52, ink)
    for y in (112, 118):
        draw.line([(20, y), (cell - 20, y)], fill=(0, 0, 0, 0), width=4)
    cells.append(image)
    # 7: teal water drop
    image, draw = new()
    draw.polygon([(128, 24), (70, 130), (186, 130)], fill=teal)
    draw.ellipse([64, 82, 192, 210], fill=teal)
    draw.ellipse([92, 120, 122, 170], fill=(255, 255, 255, 200))
    cells.append(image)
    # 8: coral water drop
    image, draw = new()
    draw.polygon([(128, 24), (70, 130), (186, 130)], fill=coral)
    draw.ellipse([64, 82, 192, 210], fill=coral)
    draw.ellipse([92, 120, 122, 170], fill=(255, 255, 255, 200))
    cells.append(image)
    # 9: warning
    image, draw = new()
    draw.polygon([(128, 26), (226, 196), (30, 196)], fill=(236, 186, 60, 255), outline=ink)
    draw.line([(128, 26), (226, 196), (30, 196), (128, 26)], fill=ink, width=10)
    draw.rectangle([118, 80, 138, 150], fill=ink)
    draw.ellipse([116, 160, 140, 184], fill=ink)
    centered(draw, "EHTIYOT", bold(30), 208, ink)
    cells.append(image)
    # 10: shipping label
    image, draw = new()
    draw.rectangle([22, 40, 234, 216], fill=(240, 236, 226, 255), outline=(200, 194, 180, 255), width=2)
    draw.text((36, 52), "KIMGA:", font=bold(20), fill=ink)
    for row in range(4):
        draw.line([(36, 92 + row * 22), (36 + rng.integers(110, 190), 92 + row * 22)], fill=ink, width=5)
    draw.rectangle([150, 52, 218, 80], outline=red, width=4)
    x = 40
    while x < 220:
        w = int(rng.choice([2, 3, 5]))
        draw.rectangle([x, 182, x + w, 206], fill=ink)
        x += w + 4
    cells.append(image)
    # 11: brown tape cross
    image, draw = new()
    tape = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    td = ImageDraw.Draw(tape)
    td.rectangle([0, 104, cell, 152], fill=(170, 120, 62, 210))
    for y in (104, 151):
        td.line([(0, y), (cell, y)], fill=(130, 86, 40, 230), width=2)
    image.alpha_composite(tape.rotate(35, resample=Image.BICUBIC))
    image.alpha_composite(tape.rotate(-35, resample=Image.BICUBIC))
    cells.append(image)
    # 12: inspected circle stamp
    image, draw = new()
    draw.ellipse([36, 36, 220, 220], outline=(46, 92, 160, 255), width=10)
    draw.ellipse([58, 58, 198, 198], outline=(46, 92, 160, 255), width=3)
    centered(draw, "OK", bold(64), 86, (46, 92, 160, 255))
    centered(draw, "NAZORAT", bold(20), 160, (46, 92, 160, 255))
    cells.append(image.rotate(14, resample=Image.BICUBIC))
    # 13: team 0 stencil
    image, draw = new()
    centered(draw, "Y-01", bold(84), 76, teal)
    cells.append(image)
    # 14: team 1 stencil
    image, draw = new()
    centered(draw, "M-02", bold(84), 76, coral)
    cells.append(image)
    # 15: marker face for the actors' heads (eyes and a grin, drawn with a thick marker)
    image, draw = new()
    draw.rounded_rectangle([46, 70, 110, 124], radius=14, fill=ink)
    draw.rounded_rectangle([146, 70, 210, 124], radius=14, fill=ink)
    draw.ellipse([70, 80, 88, 98], fill=(250, 250, 240, 255))
    draw.ellipse([170, 80, 188, 98], fill=(250, 250, 240, 255))
    draw.arc([76, 120, 180, 196], 20, 160, fill=ink, width=12)
    draw.line([(40, 52), (108, 62)], fill=ink, width=10)
    draw.line([(148, 62), (216, 52)], fill=ink, width=10)
    cells.append(image)

    for index, image in enumerate(cells):
        if index not in (4, 10, 15):
            image = grunge(image, rng, 0.5 if index != 11 else 0.2)
        atlas.alpha_composite(image, ((index % 4) * cell, (index // 4) * cell))
    return atlas


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures"))
    args = parser.parse_args()
    os.makedirs(args.out, exist_ok=True)
    rng = np.random.default_rng(27019)
    albedo, normal = cardboard(rng)
    Image.fromarray(albedo).save(os.path.join(args.out, "cardboard_albedo.png"))
    Image.fromarray(normal).save(os.path.join(args.out, "cardboard_normal.png"))
    albedo, normal = street(rng)
    Image.fromarray(albedo).save(os.path.join(args.out, "street_albedo.png"))
    Image.fromarray(normal).save(os.path.join(args.out, "street_normal.png"))
    decals(rng).save(os.path.join(args.out, "decals.png"))
    print("textures written to", os.path.abspath(args.out))


if __name__ == "__main__":
    main()
