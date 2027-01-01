"""Cuts a turnaround sheet into front / right / back views with the background removed.

    .work/venv/bin/python prep_views.py SHEET OUTDIR [x0,x1 x1,x2 x2,x3] [--top Y --bottom Y]

The sheets put front, side (facing image right, so the figure's right side) and back left to
right. Hunyuan3D-2mv's "right" view is the front turned 270 degrees, which is that side view.
"""

import os
import sys

from PIL import Image
from rembg import new_session, remove

sheet, out = sys.argv[1], sys.argv[2]
cuts = [tuple(int(v) for v in a.split(",")) for a in sys.argv[3:6]] if len(sys.argv) > 5 and "," in sys.argv[3] else None
os.makedirs(out, exist_ok=True)
img = Image.open(sheet).convert("RGB")
w, h = img.size
cuts = cuts or [(0, w // 3), (w // 3, 2 * w // 3), (2 * w // 3, w)]
session = new_session("isnet-general-use")
for name, (a, b) in zip(("front", "right", "back"), cuts):
    crop = img.crop((a, 0, b, h))
    cut = remove(crop, session=session, post_process_mask=True)
    bbox = cut.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    cut = cut.crop(bbox)
    side = max(cut.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(cut, ((side - cut.width) // 2, (side - cut.height) // 2))
    sq.save(os.path.join(out, name + ".png"))
    print(name, bbox, cut.size)
