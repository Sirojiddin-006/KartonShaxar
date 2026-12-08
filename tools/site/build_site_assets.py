"""Assets for the download site (site/): paper pieces cut from the game's paper atlas, the
handwriting font, the icon and JPEG screenshots.

python3 tools/site/build_site_assets.py [--shots=DIR_WITH_PNGS]
Screenshots come from tools/screenshot.gd and tools/ui_tour.gd; only the names in SHOTS are used.
"""
from pathlib import Path
import shutil
import sys
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SITE = ROOT / "site"
# name: (x, y, w, h) in assets/ui/paper_atlas.png (see scripts/paper.gd REGIONS)
PIECES = {
    "sheet": (0, 0, 320, 320), "kraft": (320, 0, 320, 320), "notebook": (640, 0, 384, 384),
    "label": (0, 320, 384, 96), "torn": (0, 416, 384, 96), "ticket": (384, 320, 256, 128),
    "note": (384, 448, 128, 128), "tape": (0, 512, 192, 48), "button": (640, 384, 256, 80),
    "torn_news": (0, 576, 384, 96), "torn_lined": (0, 672, 384, 96), "pin": (256, 768, 48, 48),
}
# output name: source file under the shots directory
SHOTS = {
    "bots": "b/01_spawn.png", "rifle": "a/01_spawn.png", "gate": "a/05_gate.png", "scope": "b/06_aim.png",
    "workshop": "ui/03_workshop.png", "menu": "ui/01_main_menu.png", "round_end": "ui/07_round_end.png",
    "site": "a/03_site_A.png", "street": "b/03_site_A.png",
}


def main() -> None:
    shots = None
    for arg in sys.argv[1:]:
        if arg.startswith("--shots="):
            shots = Path(arg.split("=", 1)[1])
    atlas = Image.open(ROOT / "assets/ui/paper_atlas.png").convert("RGBA")
    (SITE / "img/paper").mkdir(parents=True, exist_ok=True)
    for name, (x, y, w, h) in PIECES.items():
        atlas.crop((x, y, x + w, y + h)).save(SITE / f"img/paper/{name}.png", optimize=True)
    board = Image.open(ROOT / "assets/textures/cardboard_albedo.png").convert("RGB")
    board.resize((512, 512)).save(SITE / "img/paper/board.jpg", quality=80)
    (SITE / "fonts").mkdir(exist_ok=True)
    shutil.copy(ROOT / "assets/fonts/PatrickHand-Regular.ttf", SITE / "fonts/PatrickHand-Regular.ttf")
    shutil.copy(ROOT / "assets/fonts/OFL.txt", SITE / "fonts/OFL.txt")
    icon = Image.open(ROOT / "assets/ui/icon.png")
    icon.resize((192, 192)).save(SITE / "img/icon.png", optimize=True)
    icon.save(SITE / "favicon.ico", sizes=[(32, 32), (48, 48)])
    if shots:
        (SITE / "img/shots").mkdir(parents=True, exist_ok=True)
        for name, source in SHOTS.items():
            image = Image.open(shots / source).convert("RGB")
            image.resize((1280, 720)).save(SITE / f"img/shots/{name}.jpg", quality=84, optimize=True)
            image.resize((480, 270)).save(SITE / f"img/shots/{name}_s.jpg", quality=80, optimize=True)
    print("site assets ready in", SITE)


if __name__ == "__main__":
    main()
