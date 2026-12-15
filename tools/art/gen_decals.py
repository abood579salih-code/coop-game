#!/usr/bin/env python3
"""Decal atlas for CAPERS mesh decals: game/art/textures/decal_atlas.png (RGBA, 2048 px, 4 x 4 tiles of 512 px).

Tiles (index = row * 4 + col), all straight-alpha, deterministic:
  0 crack_a   1 crack_b    2 tar_patch   3 oil_stain
  4 manhole   5 drain      6 leaves      7 zone_stencil
  8 rug       9 medallion  10 scuffs     11 grime_drip
  12 lane_worn 13 puddle_edge 14 plank_wear 15 sidewalk_stain
Run: python3 tools/art/gen_decals.py
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "game", "art", "textures", "decal_atlas.png")
T = 512


def rng(seed):
    return np.random.default_rng(seed)


def noise(size, beta, seed):
    r = rng(seed)
    f = np.fft.fftfreq(size)
    fx, fy = np.meshgrid(f, f)
    rad = np.sqrt(fx ** 2 + fy ** 2)
    rad[0, 0] = 1.0
    spec = (r.normal(size=(size, size)) + 1j * r.normal(size=(size, size))) / rad ** (beta / 2.0)
    spec[0, 0] = 0
    n = np.real(np.fft.ifft2(spec))
    n -= n.min()
    return n / max(n.max(), 1e-6)


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def grid():
    y, x = np.mgrid[0:T, 0:T].astype(np.float32)
    return x / T, y / T


def tile(rgb, alpha):
    out = np.zeros((T, T, 4), np.float32)
    out[..., :3] = rgb
    out[..., 3] = np.clip(alpha, 0, 1)
    return out


def flat(color, alpha):
    c = np.array(color, np.float32)
    return tile(np.broadcast_to(c, (T, T, 3)), alpha)


def edge_fade(x, y, w=0.08):
    return smooth(np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)), 0.0, w)


def crack(seed, branches):
    r = rng(seed)
    img = np.zeros((T, T), np.float32)
    def walk(px, py, ang, steps, width):
        for i in range(steps):
            ang += r.normal() * 0.35
            px += np.cos(ang) * 3.0
            py += np.sin(ang) * 3.0
            if not (4 < px < T - 4 and 4 < py < T - 4):
                return
            w = max(width * (1 - i / steps), 0.6)
            x0, x1 = int(px - w - 1), int(px + w + 2)
            y0, y1 = int(py - w - 1), int(py + w + 2)
            yy, xx = np.mgrid[y0:y1, x0:x1]
            d = np.sqrt((xx - px) ** 2 + (yy - py) ** 2)
            img[y0:y1, x0:x1] = np.maximum(img[y0:y1, x0:x1], smooth(d, w + 1.0, w * 0.5))
            if r.random() < 0.035 and steps - i > 25:
                walk(px, py, ang + r.choice([-1, 1]) * r.uniform(0.5, 1.1), int((steps - i) * 0.6), width * 0.7)
    walk(T * 0.1, T * r.uniform(0.3, 0.7), r.uniform(-0.3, 0.3), 190, 2.6)
    for _ in range(branches):
        walk(T * r.uniform(0.3, 0.6), T * r.uniform(0.3, 0.6), r.uniform(0, 6.28), 80, 1.8)
    return tile(np.broadcast_to(np.array([0.02, 0.02, 0.025], np.float32), (T, T, 3)), img * 0.85)


def tar_patch():
    x, y = grid()
    n = noise(T, 2.5, 301)
    shape = smooth(0.5 - np.maximum(np.abs(x - 0.5) * 1.0, np.abs(y - 0.5) * 1.15), 0.0, 0.05 + 0.05 * (n - 0.5))
    shape *= edge_fade(x, y, 0.04)
    grain = noise(T, 0.3, 302)
    c = 0.05 + 0.04 * grain
    seam = smooth(np.abs(shape - 0.5), 0.0, 0.0) * 0
    rgb = np.stack([c, c, c * 1.1], -1)
    a = shape * (0.8 - 0.1 * noise(T, 3, 303))
    # raised sealed rim
    rim = smooth(shape, 0.0, 0.15) * (1 - smooth(shape, 0.15, 0.5))
    rgb = rgb + 0.04 * rim[..., None]
    return tile(rgb, a)


def oil():
    x, y = grid()
    n = noise(T, 3.0, 311)
    r = np.sqrt((x - 0.5) ** 2 + (y - 0.5) ** 2)
    blob = smooth(0.42 - r + (n - 0.5) * 0.35, 0.0, 0.12)
    ring = np.sin(r * 60 + n * 8) * 0.5 + 0.5
    rgb = np.stack([0.03 + 0.04 * ring, 0.03 + 0.03 * ring, 0.05 + 0.08 * ring], -1)
    return tile(rgb, blob * 0.75)


def manhole():
    x, y = grid()
    r = np.sqrt((x - 0.5) ** 2 + (y - 0.5) ** 2) * 2.0  # 1 at tile edge
    disk = smooth(0.92 - r, 0.0, 0.02)
    ring = smooth(np.abs(r - 0.86), 0.025, 0.0)
    ang = np.arctan2(y - 0.5, x - 0.5)
    # diamond/line relief: crossed grooves
    gx = np.abs(((x - 0.5) * 12) % 1.0 - 0.5)
    gy = np.abs(((y - 0.5) * 12) % 1.0 - 0.5)
    grooves = smooth(np.minimum(gx, gy), 0.08, 0.0) * smooth(0.7 - r, 0.0, 0.05)
    n = noise(T, 2.0, 321)
    base = 0.16 + 0.05 * n
    rgb = np.stack([base * 1.0, base * 0.95, base * 0.9], -1)
    rgb = rgb * (1 - 0.55 * grooves[..., None]) * (1 + 0.5 * ring[..., None])
    # rust and a worn lettering band
    rust = smooth(noise(T, 3.0, 322), 0.55, 0.8)
    rgb = rgb * (1 - rust[..., None]) + np.array([0.26, 0.13, 0.07]) * rust[..., None]
    return tile(rgb, disk)


def drain():
    x, y = grid()
    frame = smooth(np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)), 0.0, 0.03)
    bars = smooth(np.abs(((x * 9) % 1.0) - 0.5), 0.5, 0.38) * (1 - smooth(np.abs(y - 0.5) * 2, 0.8, 0.95))
    inner = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) > 0.08
    rgb = np.where(inner[..., None], np.array([0.015, 0.015, 0.02]), np.array([0.2, 0.2, 0.2]))
    rgb = rgb + (bars[..., None] * 0.2) * inner[..., None]
    return tile(rgb, frame)


def leaves():
    r = rng(331)
    a = np.zeros((T, T), np.float32)
    rgb = np.zeros((T, T, 3), np.float32)
    yy, xx = np.mgrid[0:T, 0:T].astype(np.float32)
    for _ in range(95):
        cx, cy = r.uniform(30, T - 30, 2)
        ang = r.uniform(0, 6.28)
        sz = r.uniform(9, 18)
        dx, dy = xx - cx, yy - cy
        u = dx * np.cos(ang) + dy * np.sin(ang)
        v = -dx * np.sin(ang) + dy * np.cos(ang)
        shape = smooth(1.0 - np.sqrt((u / sz) ** 2 + (v / (sz * 0.5)) ** 2), 0.0, 0.15)
        c = r.choice([0, 1, 2], p=[0.5, 0.3, 0.2])
        col = [(0.36, 0.17, 0.06), (0.5, 0.33, 0.08), (0.18, 0.22, 0.07)][c]
        m = shape > a * 0.9
        rgb[m] = np.array(col, np.float32) * (0.8 + 0.4 * r.random())
        a = np.maximum(a, shape)
    return tile(rgb, a * 0.92)


def zone_stencil():
    """Worn painted road marking: yellow-white border with diagonal hatching inside, chipped."""
    x, y = grid()
    b = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    border = smooth(b, 0.0, 0.01) * (1 - smooth(b, 0.05, 0.062))
    border2 = smooth(b, 0.085, 0.095) * (1 - smooth(b, 0.105, 0.115))
    hatch = (((x + y) * 9.0) % 1.0 < 0.22) & (b > 0.14)
    hatch = hatch.astype(np.float32)
    paint = np.clip(border + border2 * 0.8 + hatch * 0.55, 0, 1)
    wear = smooth(noise(T, 2.2, 341), 0.35, 0.62) * 0.55 + smooth(noise(T, 0.4, 342), 0.7, 0.8) * 0.4
    a = paint * (1 - wear)
    rgb = np.broadcast_to(np.array([0.9, 0.82, 0.55], np.float32), (T, T, 3))
    return tile(rgb, a * 0.92)


def rug():
    """Persian-style runner: border bands and a lozenge medallion field, wine red and navy with gold."""
    x, y = grid()
    b = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    inside = smooth(b, 0.0, 0.012)
    red = np.array([0.42, 0.07, 0.10])
    navy = np.array([0.08, 0.11, 0.26])
    gold = np.array([0.72, 0.56, 0.22])
    cream = np.array([0.8, 0.72, 0.55])
    rgb = np.broadcast_to(red, (T, T, 3)).copy()
    band1 = (b > 0.03) & (b < 0.07)
    band2 = (b > 0.09) & (b < 0.13)
    field = b > 0.15
    n = noise(T, 1.0, 351)
    rgb = np.where(band1[..., None], gold, rgb)
    rgb = np.where(band2[..., None], navy, rgb)
    # repeating small motif along the navy band
    u = (x + y) * 18
    motif = band2 & (np.abs(((u) % 1.0) - 0.5) < 0.18)
    rgb = np.where(motif[..., None], cream, rgb)
    # field lozenges
    lx = np.abs(((x - 0.5) * 3.0 % 1.0) - 0.5)
    ly = np.abs(((y - 0.5) * 2.0 % 1.0) - 0.5)
    loz = (lx + ly * 1.2) < 0.36
    loz_in = (lx + ly * 1.2) < 0.2
    rgb = np.where((field & loz)[..., None], navy, rgb)
    rgb = np.where((field & loz_in)[..., None], gold * 0.9, rgb)
    rgb = rgb * (0.85 + 0.3 * n[..., None])
    fringe = smooth(b, 0.0, 0.004)
    return tile(rgb, inside * fringe)


def medallion():
    """Dark marble inlay medallion (reads on the checker floor): ring bands and an 8-point star, brass line."""
    x, y = grid()
    r = np.sqrt((x - 0.5) ** 2 + (y - 0.5) ** 2) * 2.0
    ang = np.arctan2(y - 0.5, x - 0.5)
    disk = smooth(0.98 - r, 0.0, 0.01)
    star = r < (0.45 + 0.22 * np.abs(np.cos(ang * 4)) ** 1.5)
    ring1 = (r > 0.72) & (r < 0.9)
    brass = (np.abs(r - 0.72) < 0.012) | (np.abs(r - 0.9) < 0.012) | (np.abs(r - 0.48) < 0.01)
    base = np.array([0.07, 0.08, 0.1])
    stone = np.array([0.82, 0.78, 0.7])
    rgb = np.broadcast_to(base, (T, T, 3)).copy()
    rgb = np.where(ring1[..., None], np.array([0.15, 0.17, 0.2]), rgb)
    rgb = np.where(star[..., None], stone * 0.9, rgb)
    rgb = np.where((star & (r < 0.2))[..., None], base, rgb)
    rgb = np.where(brass[..., None], np.array([0.72, 0.55, 0.2]), rgb)
    return tile(rgb, disk)


def scuffs():
    r = rng(361)
    a = np.zeros((T, T), np.float32)
    yy, xx = np.mgrid[0:T, 0:T].astype(np.float32)
    for _ in range(26):
        cx, cy = r.uniform(30, T - 30, 2)
        ang = r.uniform(-0.4, 0.4) + r.choice([0, 1.57])
        L = r.uniform(30, 120)
        dx, dy = xx - cx, yy - cy
        u = dx * np.cos(ang) + dy * np.sin(ang)
        v = -dx * np.sin(ang) + dy * np.cos(ang)
        s = smooth(1 - np.abs(u) / L, 0.0, 0.5) * smooth(1 - np.abs(v) / r.uniform(1.5, 5), 0.0, 0.7)
        a = np.maximum(a, s * r.uniform(0.2, 0.6))
    return tile(np.broadcast_to(np.array([0.04, 0.035, 0.03], np.float32), (T, T, 3)), a)


def grime_drip():
    x, y = grid()
    n = noise(T, 1.6, 371)
    streaks = noise(T, 0.9, 372)
    st = np.stack([streaks] * 1, -1)[..., 0]
    st = np.mean([np.roll(st, k, 0) for k in range(-40, 41, 4)], axis=0)  # vertical smear
    st = (st - st.min()) / (st.max() - st.min())
    a = smooth(st, 0.45, 0.85) * (1 - y * 0.55) * edge_fade(x, y, 0.1) * smooth(n, 0.2, 0.7)
    return tile(np.broadcast_to(np.array([0.025, 0.02, 0.02], np.float32), (T, T, 3)), a * 0.7)


def lane_worn():
    x, y = grid()
    dash = smooth(np.abs(y - 0.5), 0.09, 0.07)
    along = smooth(np.minimum(x, 1 - x), 0.0, 0.03)
    wear = smooth(noise(T, 2.0, 381), 0.3, 0.6) * 0.55 + smooth(noise(T, 0.3, 382), 0.72, 0.8) * 0.4
    return tile(np.broadcast_to(np.array([0.88, 0.86, 0.78], np.float32), (T, T, 3)), dash * along * (1 - wear))


def puddle_edge():
    x, y = grid()
    n = noise(T, 3.0, 391)
    r = np.sqrt((x - 0.5) ** 2 + (y - 0.5) ** 2)
    blob = smooth(0.4 - r + (n - 0.5) * 0.5, 0.0, 0.1)
    tide = smooth(blob, 0.0, 0.2) * (1 - smooth(blob, 0.25, 0.7))
    return tile(np.broadcast_to(np.array([0.02, 0.025, 0.03], np.float32), (T, T, 3)), blob * 0.35 + tide * 0.25)


def plank_wear():
    x, y = grid()
    n = noise(T, 1.4, 401)
    a = smooth(n, 0.4, 0.8) * (1 - smooth(np.abs(x - 0.5) * 2, 0.5, 1.0)) * 0.6
    return tile(np.broadcast_to(np.array([0.05, 0.04, 0.035], np.float32), (T, T, 3)), a)


def sidewalk_stain():
    n = noise(T, 3.0, 411)
    n2 = noise(T, 1.0, 412)
    x, y = grid()
    a = smooth(n, 0.45, 0.75) * edge_fade(x, y, 0.2) * (0.6 + 0.4 * n2)
    return tile(np.broadcast_to(np.array([0.03, 0.03, 0.035], np.float32), (T, T, 3)), a * 0.55)


TILES = [lambda: crack(301, 2), lambda: crack(302, 3), tar_patch, oil, manhole, drain, leaves, zone_stencil,
         rug, medallion, scuffs, grime_drip, lane_worn, puddle_edge, plank_wear, sidewalk_stain]


def main():
    atlas = np.zeros((T * 4, T * 4, 4), np.float32)
    for i, fn in enumerate(TILES):
        t = fn()
        r, c = divmod(i, 4)
        atlas[r * T:(r + 1) * T, c * T:(c + 1) * T] = t
    # bleed colour into transparent texels so bilinear/mip filtering has no dark halos
    rgb = atlas[..., :3]
    a = atlas[..., 3:4]
    out = np.concatenate([np.clip(rgb, 0, 1), a], -1)
    img = Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, optimize=True)
    print("wrote", OUT, img.size)


if __name__ == "__main__":
    main()
