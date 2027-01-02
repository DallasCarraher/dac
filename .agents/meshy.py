"""Generate one character part with Meshy v2. No requests without --submit.

Without --refs it uses the island hero's parts. For another character, pass --refs with a
folder holding <part>/<view>.png, plus --triangles.
"""

import argparse
import base64
import hashlib
import http.client
import json
import os
from pathlib import Path
import time
from urllib.request import urlopen
from uuid import UUID


ROOT = Path(__file__).resolve().parents[1]
REFERENCES = ROOT / 'concept_art/player/island_hero/curiosity/meshy_parts'
PARTS = {
    'torso': (600, 'main left back right'),
    'head': (2000, 'main left back right'),
    'right_hand': (400, 'main left back bottom'),
    'right_foot': (300, 'main top left bottom'),
}


def api(path, body=None):
    key = os.environ.get('MESHY_API_KEY', '').strip()
    if not key:
        raise SystemExit('Set MESHY_API_KEY before submitting.')
    # Keep the bearer token on the API host, separate from signed asset URLs.
    conn = http.client.HTTPSConnection('api.meshy.ai', timeout=90)
    try:
        conn.request('POST' if body else 'GET', '/openapi/v2/' + path, body,
                     {'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'})
        response = conn.getresponse()
        if not 200 <= response.status < 300:
            raise SystemExit(f'Meshy {path}: HTTP {response.status}. Check task history before retrying.')
        return json.load(response), int(response.getheader('Retry-After', '5'))
    finally:
        conn.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('part', help=f'Subfolder of --refs; without --refs one of: {", ".join(PARTS)}')
    parser.add_argument('--refs', type=Path, help='Folder of <part>/<view>.png references (default: island hero)')
    parser.add_argument('--triangles', type=int, help='Target triangle count (required with --refs)')
    parser.add_argument('--views', help='Up to four view names, such as "main left back right" (the default)')
    parser.add_argument('--origin', choices=('center', 'bottom'), default='center',
                        help='bottom puts the feet at the origin for a one-piece character')
    parser.add_argument('--texture', action='store_true', help='Color an existing completed mesh')
    parser.add_argument('--submit', action='store_true', help='Upload references and spend credits, or resume')
    args = parser.parse_args()
    if args.refs:
        references = args.refs.resolve()
        if not args.triangles:
            parser.error('--refs needs --triangles.')
        triangles, views = args.triangles, args.views or 'main left back right'
    elif args.part in PARTS:
        references = REFERENCES
        triangles, views = PARTS[args.part]
        triangles, views = args.triangles or triangles, args.views or views
    else:
        parser.error(f'Unknown island hero part {args.part!r}. Pass --refs for another character.')
    if not 1 <= len(views.split()) <= 4:
        parser.error('Meshy takes one to four views per job.')
    images = []
    for view in views.split():
        path = references / args.part / f'{view}.png'
        if not path.exists():
            raise SystemExit(f'Missing {path}. Run split_views.py or check the view names.')
        image = path.read_bytes()
        if not image.startswith(b'\x89PNG\r\n\x1a\n') or len(image) > 20_000_000:
            raise SystemExit(f'Expected a PNG under 20 MB: {path}. Check Git LFS.')
        images.append('data:image/png;base64,' + base64.b64encode(image).decode())

    body = json.dumps(dict(image_urls=images, ai_model='meshy-7.5', geometry_resolution='standard',
                           image_enhancement=False, should_texture=False, should_remesh=True,
                           topology='triangle', target_polycount=triangles, origin_at=args.origin,
                           target_formats=['glb'])).encode()
    folder = ROOT / 'build/meshy' / args.part / hashlib.sha256(body).hexdigest()[:16]
    endpoint, cost = 'multi-image-to-3d', 20
    if args.texture:
        if not (folder / 'model.glb').exists():
            raise SystemExit('Generate and review the geometry for these references first.')
        body = json.dumps(dict(input_task_id=(folder / 'task_id').read_text().strip(),
                               texture_model='meshy-n1', multiview_image_urls=images,
                               target_formats=['glb'])).encode()
        folder = folder / 'texture'
        endpoint, cost = 'retexture', 10

    output = folder / 'model.glb'
    receipt = folder / 'task_id'
    print(f'{args.part}: {views}; {triangles} target triangles; {endpoint} → {output}')
    if output.exists():
        print('Already downloaded.')
        return
    if folder.exists() and not receipt.exists():
        raise SystemExit('Submission outcome unknown. Check Meshy task history before retrying.')
    print('Resume existing task.' if receipt.exists() else f'Estimated cost: {cost} credits.')
    if not args.submit:
        print('Dry run. No network requests.')
        return

    if not receipt.exists():
        balance, _ = api('balance')
        if balance['balance'] < cost:
            raise SystemExit('Insufficient Meshy credits.')
        # Reserve before POST: a timeout or concurrent run must not trigger a second charge.
        folder.mkdir(parents=True, exist_ok=False)
        task, delay = api(endpoint, body)
        task_id = str(UUID(task['id']))
        receipt.write_text(task_id + '\n')
    else:
        task_id = str(UUID(receipt.read_text().strip()))
        task, delay = api('tasks/' + task_id)

    print('Meshy task:', task_id, flush=True)
    while task['status'] in ('PENDING', 'IN_PROGRESS'):
        time.sleep(max(1, delay))
        task, delay = api('tasks/' + task_id)
    if task['status'] != 'SUCCEEDED':
        raise SystemExit(f"Meshy task {task_id}: {task['status']}. No automatic retry.")

    url = task['output']['model_urls']['glb']
    if not url.startswith('https://'):
        raise SystemExit('Expected an HTTPS download.')
    with urlopen(url, timeout=120) as response:
        model = response.read()
    if model[:8] != b'glTF\x02\x00\x00\x00' or int.from_bytes(model[8:12], 'little') != len(model):
        raise SystemExit('Incomplete or invalid GLB. Resume to retry the download.')
    temp = folder / f'{os.getpid()}.part'
    temp.write_bytes(model)
    temp.replace(output)
    print('Saved', output)


if __name__ == '__main__':
    main()
