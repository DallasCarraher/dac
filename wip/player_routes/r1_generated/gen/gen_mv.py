"""Generates a shape from front / right / back views with Hunyuan3D-2mv turbo on Apple MPS.

    .work/venv/bin/python gen_mv.py VIEWDIR OUT.glb [--seed N] [--steps N] [--octree N] [--views front,right,back]
"""

import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../../../.work/Hunyuan3D-2"))

import torch
from PIL import Image

from hy3dgen.shapegen import Hunyuan3DDiTFlowMatchingPipeline
from hy3dgen.shapegen.postprocessors import DegenerateFaceRemover, FloaterRemover


def opt(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


views, out = sys.argv[1], sys.argv[2]
seed, steps, octree = int(opt("--seed", 1234)), int(opt("--steps", 10)), int(opt("--octree", 384))
names = opt("--views", "front,right,back").split(",")
images = {n: Image.open(os.path.join(views, n + ".png")).convert("RGBA") for n in names}

import glob
import re

import safetensors.torch

# Transformers 5 renamed DINOv2's layers (and split the SwiGLU input projection into gate and up),
# so the image encoder weights saved with transformers 4 need their old names mapped.
_load_file = safetensors.torch.load_file


def _load_renamed(path, device="cpu"):
    sd = _load_file(path, device=device)
    out = {}
    for k, v in sd.items():
        if ".mlp.weights_in." in k:
            gate, up = v.chunk(2, dim=0)
            out[k.replace("weights_in", "gate_proj")] = gate
            out[k.replace("weights_in", "up_proj")] = up
            continue
        k = re.sub(r"attention\.attention\.(query|key|value)",
                   lambda m: "attention." + {"query": "q", "key": "k", "value": "v"}[m.group(1)] + "_proj", k)
        k = k.replace("attention.output.dense", "attention.o_proj").replace("mlp.weights_out", "mlp.down_proj")
        out[k] = v
    return out


safetensors.torch.load_file = _load_renamed

weights = glob.glob(os.path.expanduser(
    "~/.cache/huggingface/hub/models--tencent--Hunyuan3D-2mv/snapshots/*/hunyuan3d-dit-v2-mv-turbo"))[0]
pipe = Hunyuan3DDiTFlowMatchingPipeline.from_single_file(
    os.path.join(weights, "model.fp16.safetensors"), os.path.join(weights, "config.yaml"),
    device="mps", dtype=torch.float16, use_safetensors=True,
)
if "--flashvdm" in sys.argv:
    # Hierarchical decoding: samples the fine grid only near the surface (the full 384^3 grid takes
    # minutes on an M4). Uses the checkpoint's own VAE rather than downloading the turbo one.
    pipe.vae.enable_flashvdm_decoder(enabled=True, adaptive_kv_selection=True, topk_mode="mean", mc_algo="mc")
t = time.time()
mesh = pipe(
    image=images,
    num_inference_steps=steps,
    octree_resolution=octree,
    num_chunks=8000,
    generator=torch.Generator("cpu").manual_seed(seed),
    output_type="trimesh",
)[0]
mesh = DegenerateFaceRemover()(FloaterRemover()(mesh))
print(f"generated in {time.time() - t:.0f}s: {len(mesh.vertices)} verts, {len(mesh.faces)} faces")
mesh.export(out)
