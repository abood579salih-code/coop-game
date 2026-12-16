#!/usr/bin/env python3
"""Fetch the CC0 PBR texture sets used by the environment art (1K) and write them to game/art/textures/.

Source: Hugging Face dataset nyuuzyou/ambientcg, a mirror of https://ambientcg.com (the site is not reachable from the
build container). Licence checked from the source metadata: the dataset card front matter says `license: cc0-1.0`, and
every entry in its metadata.jsonl.zst points at its ambientcg.com download URL (ambientCG publishes all assets as CC0 1.0).
Each set is fetched by HTTP range from the dataset tars; tools/art/cc0_sources.json holds [tar, size, offset] per map.

Usage: python3 tools/art/fetch_cc0.py [index.json] [out_dir]   (default index: tools/art/cc0_sources.json)
Writes <name>_a.jpg (Color), <name>_n.jpg (NormalGL, OpenGL +Y), <name>_r.jpg (Roughness) per entry of SETS, and builds
marble_tile (checker floor) from two marbles. Requires Pillow and numpy.
"""
import io, json, os, sys, urllib.request
import numpy as np
from PIL import Image

# game texture name -> ambientCG asset id
SETS = {
    "marble_white": "Marble001",
    "marble_black": "Marble006",
    "asphalt_wet": "Asphalt028C",
    "brick": "Bricks059",
    "wood_panel": "Planks019",
    "plaster": "Plaster001",
    "concrete": "Concrete023",
    "kerb": "Concrete008",
    "sidewalk": "PavingStones029",
    "limestone": "Bricks024",
    "terrazzo": "Terrazzo002",
    "gravel": "Gravel016",
    "carpet": "Carpet016",
    "velvet": "Fabric016",
}
CHECKER = ("marble_tile", "marble_white", "marble_black")  # name, light source, dark source


def fetch(index, asset, kind):
    t, size, off = index[asset][kind]
    url = f"https://huggingface.co/datasets/nyuuzyou/ambientcg/resolve/main/dataset_{t:02d}.tar"
    req = urllib.request.Request(url, headers={"Range": f"bytes={off}-{off + size - 1}"})
    return Image.open(io.BytesIO(urllib.request.urlopen(req, timeout=120).read()))


def save(img, path, q=90):
    img.save(path, "JPEG", quality=q, subsampling=0)


def main():
    index = json.load(open(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "cc0_sources.json")))
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "..", "game", "art", "textures")
    maps = {}
    for name, asset in SETS.items():
        for suffix, kind, mode in (("a", "Color", "RGB"), ("n", "NormalGL", "RGB"), ("r", "Roughness", "L")):
            img = fetch(index, asset, kind).convert(mode)
            if img.size != (1024, 1024):
                img = img.resize((1024, 1024), Image.LANCZOS)
            maps[(name, suffix)] = np.asarray(img)
            save(img, os.path.join(out, f"{name}_{suffix}.jpg"), 95 if suffix == "n" else 90)
        print("wrote", name, asset)
    # Checker marble floor: 2 x 2 tiles of 0.6 m, each cut from a different part of the source marble, with grout lines.
    name, light, dark = CHECKER
    rs = np.random.default_rng(7)
    for suffix in ("a", "n", "r"):
        res = np.zeros_like(maps[(light, suffix)])
        h = 512
        for ty in range(2):
            for tx in range(2):
                src = maps[(light if (tx + ty) % 2 == 0 else dark, suffix)]
                src = np.roll(src, (int(rs.integers(0, 512)), int(rs.integers(0, 512))), axis=(0, 1))
                res[ty * h:(ty + 1) * h, tx * h:(tx + 1) * h] = src[:h, :h]
        if suffix == "a":  # grout: dark seam between tiles (wraps at the edge so it tiles)
            for g in range(-3, 4):
                res[g % 1024, :] = (res[g % 1024, :] * 0.35).astype(res.dtype)
                res[:, g % 1024] = (res[:, g % 1024] * 0.35).astype(res.dtype)
                res[(g + 512) % 1024, :] = (res[(g + 512) % 1024, :] * 0.35).astype(res.dtype)
                res[:, (g + 512) % 1024] = (res[:, (g + 512) % 1024] * 0.35).astype(res.dtype)
        elif suffix == "r":
            for g in range(-3, 4):
                for p in (0, 512):
                    res[(g + p) % 1024, :] = 235
                    res[:, (g + p) % 1024] = 235
        else:  # normal: the seam leans flat
            for g in range(-3, 4):
                for p in (0, 512):
                    res[(g + p) % 1024, :] = (128, 128, 255)
                    res[:, (g + p) % 1024] = (128, 128, 255)
        save(Image.fromarray(res), os.path.join(out, f"{name}_{suffix}.jpg"), 95 if suffix == "n" else 90)
    print("wrote", name)


if __name__ == "__main__":
    main()
