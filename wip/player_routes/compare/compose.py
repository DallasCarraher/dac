"""Puts each render beside the matching crop of the target illustration, and builds the turntable.

    .work/venv/bin/python compose.py RENDERDIR OUTDIR LABEL

Writes OUTDIR/<view>.png (illustration left, model right) and OUTDIR/turntable.mp4.
"""

import os
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "../../../concept_art/player/styles/smooth_low_poly_render_soft_hair.png")
BG = (155, 143, 155)
# Crops of the illustration (left, top, right, bottom) matching each view's aspect.
CROPS = {
    "stand_front34": (50, 20, 710, 1010),
    "run_back": (810, 20, 1470, 1010),
    "head_front": (215, 20, 475, 280),
    "head_back": (1075, 25, 1335, 285),
    "hands": (110, 410, 320, 620),
}
HEIGHT = 900


def flat(path):
    img = Image.open(path).convert("RGBA")
    base = Image.new("RGBA", img.size, BG + (255,))
    return Image.alpha_composite(base, img).convert("RGB")


def main():
    src, out, label = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(out, exist_ok=True)
    art = Image.open(ART).convert("RGB")
    for view, box in CROPS.items():
        path = os.path.join(src, view + ".png")
        if not os.path.exists(path):
            continue
        left = art.crop(box)
        left = left.resize((round(left.width * HEIGHT / left.height), HEIGHT), Image.LANCZOS)
        right = flat(path)
        right = right.resize((round(right.width * HEIGHT / right.height), HEIGHT), Image.LANCZOS)
        sheet = Image.new("RGB", (left.width + right.width + 12, HEIGHT + 44), (40, 36, 42))
        sheet.paste(left, (0, 44))
        sheet.paste(right, (left.width + 12, 44))
        draw = ImageDraw.Draw(sheet)
        draw.text((10, 12), "Illustration", fill=(235, 230, 235), font_size=24)
        draw.text((left.width + 22, 12), f"{label}: {view}", fill=(235, 230, 235), font_size=24)
        sheet.save(os.path.join(out, view + ".png"))
    turn = os.path.join(src, "turn")
    if os.path.isdir(turn):
        flats = os.path.join(src, "turn_flat")
        os.makedirs(flats, exist_ok=True)
        for name in sorted(os.listdir(turn)):
            flat(os.path.join(turn, name)).save(os.path.join(flats, name))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-i", os.path.join(flats, "%03d.png"),
                        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "18", os.path.join(out, "turntable.mp4")], check=True)


main()
