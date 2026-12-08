"""Application icon: a taped cardboard box with a hand-drawn K (assets/ui/icon.png, icon.ico).

python3 tools/textures/build_icon.py
"""
from pathlib import Path
import random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SIZE = 512


def main() -> None:
    rng = random.Random(7)
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((52, 70, 476, 494), 40, fill=(40, 25, 10, 120))
    image.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(14)))
    draw.rounded_rectangle((40, 40, 472, 472), 36, fill=(201, 152, 94, 255), outline=(120, 80, 40, 255), width=10)
    # corrugation flutes
    for x in range(60, 460, 14):
        draw.line((x, 52, x + rng.randint(-2, 2), 460), fill=(186, 138, 82, 255), width=4)
    # tape strip
    draw.polygon([(40, 210), (472, 196), (472, 270), (40, 284)], fill=(236, 226, 196, 235))
    draw.line((40, 210, 472, 196), fill=(200, 188, 156, 255), width=3)
    draw.line((40, 284, 472, 270), fill=(200, 188, 156, 255), width=3)
    font = ImageFont.truetype(str(ROOT / "assets/fonts/PatrickHand-Regular.ttf"), 330)
    draw.text((256, 250), "K", font=font, fill=(36, 52, 71, 255), anchor="mm")
    # water drop
    draw.ellipse((344, 334, 420, 410), fill=(63, 182, 255, 255), outline=(36, 52, 71, 255), width=6)
    draw.polygon([(352, 350), (382, 300), (412, 350)], fill=(63, 182, 255, 255))
    draw.line((352, 352, 382, 300, 412, 352), fill=(36, 52, 71, 255), width=6)
    out = ROOT / "assets/ui/icon.png"
    image.save(out)
    image.save(ROOT / "tools/installer/icon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("wrote", out)


if __name__ == "__main__":
    main()
