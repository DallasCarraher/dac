"""Cut a turnaround sheet into square Meshy reference views at one shared scale.

Finds the drawings by the white gutters between them, in rows, then columns, and names them
in reading order. Every view is scaled by the same factor, so sizes stay comparable between
views, which Meshy needs to fuse them into one shape.

Run with: uv run --with pillow --with numpy python split_views.py SHEET OUT_DIR
  [--names main left back right] [--size 1024] [--margin 0.06]
Writes OUT_DIR/<name>.png and prints each view's source box. Exits non-zero when the
number of drawings found differs from the number of names.
"""

import argparse
from pathlib import Path

import numpy as np
from PIL import Image


def runs(filled, min_gap, min_size):
    """Return (start, end) spans of True values, merging gaps narrower than min_gap."""
    spans, start, gap = [], None, 0
    for i, on in enumerate(filled):
        if on:
            if start is None:
                start = i
            gap = 0
        elif start is not None:
            gap += 1
            if gap >= min_gap:
                spans.append((start, i - gap + 1))
                start, gap = None, 0
    if start is not None:
        spans.append((start, len(filled) - gap))
    return [(a, b) for a, b in spans if b - a >= min_size]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('sheet', type=Path)
    parser.add_argument('out', type=Path)
    parser.add_argument('--names', nargs='+', default=['main', 'left', 'back', 'right'],
                        help='View names in reading order (default: main left back right)')
    parser.add_argument('--size', type=int, default=1024, help='Output square size in pixels')
    parser.add_argument('--margin', type=float, default=0.06, help='White border around the largest view')
    parser.add_argument('--threshold', type=int, default=240, help='Pixels brighter than this on every channel count as white')
    args = parser.parse_args()

    image = Image.open(args.sheet)
    if image.mode in ('RGBA', 'LA', 'P'):
        image = image.convert('RGBA')
        flat = Image.new('RGBA', image.size, 'white')
        flat.alpha_composite(image)
        image = flat
    image = image.convert('RGB')
    pixels = np.asarray(image)
    ink = (pixels < args.threshold).any(axis=2)
    height, width = ink.shape
    # Specks of a few pixels should not split or join drawings.
    min_gap, min_size = max(4, width // 200), max(8, min(width, height) // 20)

    boxes = []
    for top, bottom in runs(ink.sum(axis=1) > 2, min_gap, min_size):
        band = ink[top:bottom]
        for left, right in runs(band.sum(axis=0) > 2, min_gap, min_size):
            rows = np.flatnonzero(band[:, left:right].sum(axis=1) > 2)
            boxes.append((left, top + rows[0], right, top + rows[-1] + 1))
    if len(boxes) != len(args.names):
        found = ', '.join(f'{b}' for b in boxes)
        raise SystemExit(f'Found {len(boxes)} drawings but {len(args.names)} names. Boxes: {found}. '
                         'Widen the white gutters, paint out stray marks, or pass --names to match.')

    largest = max(max(r - l, b - t) for l, t, r, b in boxes)
    scale = args.size * (1 - 2 * args.margin) / largest
    args.out.mkdir(parents=True, exist_ok=True)
    for name, (l, t, r, b) in zip(args.names, boxes):
        crop = image.crop((l, t, r, b))
        crop = crop.resize((max(1, round((r - l) * scale)), max(1, round((b - t) * scale))), Image.LANCZOS)
        canvas = Image.new('RGB', (args.size, args.size), 'white')
        # Share one baseline so feet line up across views.
        bottom = round(args.size * (1 - args.margin))
        canvas.paste(crop, ((args.size - crop.width) // 2, bottom - crop.height))
        path = args.out / f'{name}.png'
        canvas.save(path)
        print(f'{path}: source box {l},{t} to {r},{b}')


if __name__ == '__main__':
    main()
