#!/usr/bin/env python3
"""Procedural, tileable PBR textures for CAPERS (environment art).

Usage: python3 tools/art/gen_textures.py            (writes game/art/textures/<name>_{a,n,r}.png)
Each material gets albedo (_a), tangent-space normal (_n, OpenGL +Y up) and roughness (_r) maps.
Everything is periodic (FFT noise, wrapped distances), so it tiles. Deterministic: fixed seeds.
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "game", "art", "textures")
S = 512


def rng(seed):
    return np.random.default_rng(seed)


def noise(size, beta, seed):
    """Periodic 1/f^beta noise in [0,1]."""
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


def blur(a, px):
    f = np.fft.fftfreq(a.shape[0])
    fx, fy = np.meshgrid(f, f)
    k = np.exp(-(fx ** 2 + fy ** 2) * (2 * np.pi ** 2) * px ** 2)
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def grid_xy(size=None):
    size = size or S
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    return x / size, y / size


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength * h.shape[0] / 128.0
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength * h.shape[0] / 128.0
    nz = np.ones_like(h)
    n = np.stack([-dx, dy, nz], -1)  # OpenGL: +Y up (image y grows down)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def col(hexs):
    hexs = hexs.lstrip("#")
    return np.array([int(hexs[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def mix(c0, c1, t):
    return c0[None, None, :] * (1 - t[..., None]) + c1[None, None, :] * t[..., None]


def save(name, albedo, normal, rough):
    os.makedirs(OUT, exist_ok=True)
    def u8(a):
        return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(u8(albedo)).save(os.path.join(OUT, name + "_a.png"), optimize=True)
    Image.fromarray(u8(normal)).save(os.path.join(OUT, name + "_n.png"), optimize=True)
    Image.fromarray(u8(rough), "L").save(os.path.join(OUT, name + "_r.png"), optimize=True)
    print("wrote", name)


def tile_edges(x, y, n, bevel):
    """Distance to nearest tile edge (0..), for an n x n tiling of the unit square, periodic."""
    fx = (x * n) % 1.0
    fy = (y * n) % 1.0
    d = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    return d, np.minimum(d / bevel, 1.0)


def marble(seed, c_light, c_vein, veins=1.0, warp=0.25, fx=2, fy=1):
    x, y = grid_xy()
    w = noise(S, 4.6, seed) - 0.5
    w2 = noise(S, 4.0, seed + 1) - 0.5
    v = np.abs(np.sin((x * fx + y * fy) * np.pi * 2 + w * warp * 30 + w2 * 5))
    v = 1.0 - smooth(v, 0.0, 0.2)
    v = v * (0.35 + 0.65 * noise(S, 2.5, seed + 3)) * veins
    cloud = noise(S, 2.6, seed + 2)
    base = mix(col(c_light), col(c_light) * 0.82, cloud)
    return mix_arr(base, col(c_vein), np.clip(v * 0.85, 0, 1)), v


def mix_arr(base, c, t):
    return base * (1 - t[..., None]) + c[None, None, :] * t[..., None]


def gen_marble_tile():
    global S
    S = 1024
    x, y = grid_xy()
    a1, v1 = marble(11, "e9e3d6", "7d8a8c", fx=5, fy=3, warp=0.18)
    a2, v2 = marble(23, "3d4b4d", "cfc7ae", veins=0.9, fx=4, fy=5, warp=0.18)
    n = 2  # 2x2 tiles per texture (texture = 1.2 m, tile = 0.6 m: real museum module)
    cx = (np.floor(x * n) + np.floor(y * n)) % 2
    albedo = a1 * (1 - cx[..., None]) + a2 * cx[..., None]
    d, bev = tile_edges(x, y, n, 0.012)
    grout = 1 - smooth(d, 0.0035, 0.0075)
    albedo = mix_arr(albedo, col("5b5750"), grout)
    height = bev * 0.5 - grout * 0.5 + (noise(S, 3, 5) * 0.02)
    rough = 0.12 + 0.12 * noise(S, 2.5, 6) + grout * 0.6
    # subtle per-tile brightness
    ti = (np.floor(x * n) * 7 + np.floor(y * n) * 13) % 5 / 5.0
    albedo *= (0.94 + 0.1 * ti)[..., None]
    save("marble_tile", albedo, normal_from_height(height, 3.0), rough)
    S = 512


def gen_marble_slab():
    """Un-tiled marble: white statue/plinth stone and black marble with gold veins (pedestals)."""
    a1, v1 = marble(211, "ece8df", "8c98a0", veins=1.0, warp=0.3)
    cloud = noise(S, 3.0, 212)
    save("marble_white", a1, normal_from_height(cloud * 0.01, 1.0), 0.16 + 0.12 * noise(S, 2.5, 213))
    a2, v2 = marble(221, "1a1c22", "d4b25a", veins=1.0, warp=0.3)
    save("marble_black", a2, normal_from_height(cloud * 0.01, 1.0), 0.1 + 0.1 * noise(S, 2.5, 223))


def gen_wood_panel():
    x, y = grid_xy()
    # texture covers 1 m wide x 1 m high: 2 vertical planks with a raised panel look
    grain = noise(S, 4.5, 31)
    gx = noise(S, 4.0, 32)
    stretch = np.sin((x * 14 + gx * 1.4 + grain * 0.7) * np.pi * 2) * 0.5 + 0.5
    fine = noise(S, 1.0, 33)
    fine = sum(np.roll(fine, k, 0) for k in range(-12, 13)) / 25.0
    fine = (fine - fine.min()) / (fine.max() - fine.min())
    tone = 0.5 * stretch + 0.5 * fine
    dark = col("2a160c")
    light = col("5a3320")
    albedo = mix(dark, light, smooth(tone, 0.25, 0.75))
    # panel rails: frame and recessed field
    fx = x % 1.0
    fy = y % 1.0
    m = 0.14
    inner = (fx > m) & (fx < 1 - m) & (fy > m) & (fy < 1 - m)
    edge = np.minimum(np.minimum(fx - m, 1 - m - fx), np.minimum(fy - m, 1 - m - fy))
    h = np.where(inner, -0.35 + np.clip(edge / 0.03, 0, 1) * 0.3, 0.0)
    h = blur(h, 1.2) + grain * 0.02
    albedo *= np.where(inner, 0.82, 1.0)[..., None]
    rough = 0.38 + 0.2 * fine
    save("wood_panel", albedo, normal_from_height(h, 5.0), rough)


def gen_brass():
    x, y = grid_xy()
    streak = blur(noise(S, 1.0, 41), 0.6)
    n2 = noise(S, 2.0, 42)
    streaks = np.mean([np.roll(noise(S, 0.8, 41), k, 0) for k in range(0, 1)], axis=0)
    # anisotropic: blur strongly along x
    st = noise(S, 1.0, 43)
    st = sum(np.roll(st, k, 1) for k in range(-10, 11)) / 21.0
    st = (st - st.min()) / (st.max() - st.min())
    albedo = mix(col("b8902e"), col("f2c85a"), smooth(st, 0.2, 0.8))
    albedo *= (0.9 + 0.2 * n2)[..., None]
    rough = 0.22 + 0.25 * st
    save("brass", albedo, normal_from_height(st * 0.15, 1.5), rough)


def gen_velvet():
    n1 = noise(S, 0.5, 51)
    n2 = noise(S, 2.2, 52)
    base = col("8a0f1f")
    albedo = mix(base * 0.55, base * 1.15, 0.35 * n1 + 0.65 * n2)
    save("velvet", albedo, normal_from_height(n1 * 0.15 + n2 * 0.1, 1.0), 0.92 + 0 * n1)


def gen_wallpaper():
    x, y = grid_xy()
    # 2 x 2 diamond lattice with a damask-ish motif, burgundy on deep wine
    n = 2
    fx = (x * n) % 1.0 - 0.5
    fy = (y * n) % 1.0 - 0.5
    fx2 = ((x * n + 0.5) % 1.0) - 0.5
    fy2 = ((y * n + 0.5) % 1.0) - 0.5
    def motif(px, py):
        r = np.sqrt(px ** 2 + py ** 2)
        a = np.arctan2(py, px)
        petals = 0.17 + 0.07 * np.cos(a * 4) + 0.03 * np.cos(a * 8)
        body = 1 - smooth(r, petals - 0.012, petals + 0.012)
        ring = smooth(np.abs(r - 0.28), 0.018, 0.0) * (0.5 + 0.5 * np.cos(a * 4 + np.pi))
        diamond = smooth(np.abs(px) + np.abs(py), 0.5, 0.47) * smooth(0.43, 0.46, np.abs(px) + np.abs(py))
        return np.clip(body + ring * 0.8 + diamond * 0.5, 0, 1)
    m = np.maximum(motif(fx, fy), motif(fx2, fy2) * 0.0 + 0)
    m = np.maximum(m, motif(fx2 * 1.0, fy2 * 1.0) * 0.6)
    fibre = noise(S, 0.8, 61)
    base = mix(col("4a0f1c"), col("5a1424"), blur(fibre, 1.2))
    albedo = mix_arr(base, col("7a2736"), m)
    albedo = mix_arr(albedo, col("c9a24a"), np.clip((m - 0.7) * 1.2, 0, 1) * 0.35)
    h = m * 0.08 + fibre * 0.03
    save("wallpaper", albedo, normal_from_height(h, 2.0), 0.62 - 0.15 * m + 0.1 * fibre)


def gen_concrete():
    n1 = noise(S, 2.4, 71)
    n2 = noise(S, 1.0, 72)
    pits = smooth(noise(S, 0.3, 73), 0.88, 0.97)
    base = 0.46 + 0.3 * (n1 - 0.5) + 0.12 * (n2 - 0.5) - 0.12 * pits
    albedo = np.stack([base * 0.97, base, base * 1.04], -1)
    x, y = grid_xy()
    # formwork seams every 1 m (texture = 2 m)
    d, _ = tile_edges(x, y, 2, 0.01)
    seam = 1 - smooth(d, 0.0015, 0.004)
    albedo *= (1 - 0.35 * seam)[..., None]
    h = n1 * 0.08 + n2 * 0.04 - pits * 0.12 - seam * 0.1
    save("concrete", albedo, normal_from_height(h, 4.0), 0.82 + 0.12 * n2 - 0.1 * seam)


def gen_plaster():
    n1 = noise(S, 2.8, 75)
    n2 = noise(S, 0.8, 76)
    base = 0.6 + 0.12 * (n1 - 0.5) + 0.05 * (n2 - 0.5)
    albedo = np.stack([base * 1.02, base, base * 0.93], -1)
    save("plaster", albedo, normal_from_height(n2 * 0.04 + n1 * 0.03, 3.0), 0.9 + 0 * n1)


def gen_brick():
    """Real brick: texture = 2.0 m square at 1K (512 px/m). Brick 0.215 x 0.065 m with 1 cm mortar:
    26 courses (7.7 cm pitch) x 9 bricks (22.2 cm pitch) per repeat."""
    global S
    S = 1024
    x, y = grid_xy()
    rows, cols = 26, 9
    ry = y * rows
    row = np.floor(ry)
    cx = x * cols + (row % 2) * 0.5
    bx = cx % 1.0
    by = ry % 1.0
    pitch_x, pitch_y = 2.0 / cols, 2.0 / rows
    dx = np.minimum(bx, 1 - bx) * pitch_x
    dy = np.minimum(by, 1 - by) * pitch_y
    dist = np.minimum(dx, dy)
    mortar = 1 - smooth(dist, 0.0042, 0.0062)
    bid = (np.sin(np.floor(cx) * 12.9898 + row * 78.233) * 43758.5453) % 1.0
    n1 = noise(S, 1.6, 81)
    n2 = noise(S, 0.6, 82)
    n3 = noise(S, 3.2, 83)  # large patches: batches of bricks fired darker
    brick = mix(col("5a2820"), col("a65e40"), 0.45 * bid + 0.25 * n1 + 0.1 * n2 + 0.2 * n3)
    brick *= (0.8 + 0.3 * n2)[..., None]
    # a few dark, glazed header bricks
    dark = (bid > 0.93).astype(np.float32)
    brick = brick * (1 - 0.35 * dark[..., None])
    mort_c = col("8a857b")[None, None, :] * (0.75 + 0.4 * n1)[..., None]
    albedo = brick * (1 - mortar[..., None]) + mort_c * mortar[..., None]
    # soft dirt towards mortar joints
    albedo *= (1 - 0.18 * smooth(dist, 0.012, 0.0)[..., None])
    h = (1 - mortar) * (0.7 + 0.25 * n2 + 0.05 * bid) + 0.04 * n1
    h = blur(h, 0.9)
    rough = 0.88 - 0.1 * (1 - mortar) * n2 + 0.06 * mortar
    save("brick", albedo, normal_from_height(h, 6.0), rough)
    S = 512


def gen_asphalt_wet():
    S2 = 1024
    n1 = noise(S2, 0.2, 91)
    n2 = noise(S2, 1.8, 92)
    n3 = noise(S2, 3.2, 93)
    grains = smooth(noise(S2, 0.0, 94), 0.78, 0.95)
    base = 0.11 + 0.07 * (n2 - 0.5) + 0.05 * grains + 0.02 * (n1 - 0.5)
    albedo = np.stack([base * 0.98, base, base * 1.06], -1)
    # puddles in the low parts of a big blobby field
    puddle = smooth(n3, 0.50, 0.58)
    albedo *= (1 - 0.35 * puddle)[..., None]
    rough = 0.55 + 0.18 * (n1 - 0.5) - 0.08 * grains
    rough = rough * (1 - puddle) + 0.04 * puddle
    rough = np.clip(rough + smooth(noise(S2, 2.0, 95), 0.0, 1.0) * 0.0, 0, 1)
    h = n1 * 0.07 + grains * 0.06 - puddle * 0.2
    save_large("asphalt_wet", albedo, normal_from_height(blur(h, 0.5), 3.0), rough)


def save_large(name, albedo, normal, rough):
    save(name, albedo, normal, rough)


def gen_sidewalk():
    """Texture = 1.8 m square at 1K: 3 x 2 slabs of 0.60 x 0.90 m."""
    global S
    S = 1024
    x, y = grid_xy()
    cx, cy = 3, 2
    fx = (x * cx) % 1.0
    fy = (y * cy) % 1.0
    dxm = np.minimum(fx, 1 - fx) * (1.8 / cx)
    dym = np.minimum(fy, 1 - fy) * (1.8 / cy)
    d = np.minimum(dxm, dym)
    gap = 1 - smooth(d, 0.004, 0.009)
    bev = np.clip(d / 0.02, 0, 1)
    tid = (np.sin(np.floor(x * cx) * 12.9 + np.floor(y * cy) * 78.2) * 43758.5) % 1.0
    n1 = noise(S, 2.2, 101)
    n2 = noise(S, 0.7, 102)
    base = 0.44 + 0.08 * (tid - 0.5) + 0.12 * (n1 - 0.5) + 0.05 * (n2 - 0.5)
    albedo = np.stack([base * 1.0, base * 0.99, base * 0.96], -1)
    albedo = mix_arr(albedo, col("1f1e1c"), gap)
    puddle = smooth(noise(S, 3.0, 103), 0.58, 0.66)
    albedo *= (1 - 0.2 * puddle)[..., None]
    # dirt creeping in from the joints, chewing-gum dots
    albedo *= (1 - 0.15 * smooth(d, 0.04, 0.0)[..., None])
    gum = smooth(noise(S, 0.0, 109), 0.985, 0.995)
    albedo = albedo * (1 - 0.35 * gum[..., None])
    h = bev * 0.3 - gap * 0.4 + n2 * 0.03 - puddle * 0.1
    rough = 0.72 + 0.15 * n2 - 0.35 * puddle + 0.1 * gap
    save("sidewalk", albedo, normal_from_height(h, 3.0), rough)
    S = 512


def gen_kerb():
    x, y = grid_xy()
    n1 = noise(S, 2.0, 111)
    n2 = noise(S, 0.5, 112)
    speck = smooth(noise(S, 0.0, 113), 0.75, 0.9)
    base = 0.5 + 0.1 * (n1 - 0.5) + 0.09 * speck - 0.05 * n2
    albedo = np.stack([base, base * 0.98, base * 0.95], -1)
    # joints every 0.5 of the texture
    jx = np.abs(((x * 4) % 1.0) - 0.0)
    joint = 1 - smooth(np.minimum(jx, 1 - jx), 0.004, 0.012)
    albedo = albedo * (1 - 0.4 * joint)[..., None]
    save("kerb", albedo, normal_from_height(n1 * 0.05 + speck * 0.05 - joint * 0.2, 4.0), 0.65 + 0.15 * n2)


def gen_steel():
    """Texture = 2.4 m square at 1K: panels 1.2 m wide x 2.4 m tall, bolted seams every 0.2 m, flat ribs on the seams."""
    global S
    S = 1024
    x, y = grid_xy()
    st = noise(S, 0.9, 121)
    st = sum(np.roll(st, k, 1) for k in range(-28, 29)) / 57.0
    st = (st - st.min()) / (st.max() - st.min())
    wide = blur(noise(S, 3.0, 122), 4.0)
    wide = (wide - wide.min()) / (wide.max() - wide.min())
    b = 0.62 + 0.18 * (st - 0.5) + 0.1 * (wide - 0.5)
    albedo = np.stack([b * 0.9, b * 0.94, b * 1.0], -1)
    dseam = np.minimum((x * 2) % 1.0, 1 - (x * 2) % 1.0) * 1.2  # metres from the nearest vertical seam
    seam = 1 - smooth(dseam, 0.004, 0.012)
    rib = 1 - smooth(dseam, 0.03, 0.05)
    # bolts: a row 4.5 cm either side of the seam, every 0.2 m
    dyb = np.abs((y * 2.4) % 0.2 - 0.1)
    dxb = np.abs(dseam - 0.045)
    bolt = smooth(0.015 - np.sqrt(dxb ** 2 + dyb ** 2), 0.0, 0.006)
    albedo *= (1 - 0.5 * seam + 0.1 * rib)[..., None]
    albedo = albedo * (1 + 0.25 * bolt[..., None])
    # horizontal weld line at mid height of the panel
    dh = np.abs(((y * 1) % 1.0) - 0.5) * 2.4
    weld = 1 - smooth(dh, 0.004, 0.02)
    albedo *= (1 - 0.18 * weld)[..., None]
    rough = 0.3 + 0.22 * st + 0.2 * seam
    h = st * 0.08 + rib * 0.2 - seam * 0.3 + bolt * 0.3 + weld * 0.05
    save("steel", albedo, normal_from_height(h, 2.0), rough)
    S = 512


def gen_painted_metal():
    n1 = noise(S, 2.6, 131)
    n2 = noise(S, 0.6, 132)
    base = 0.72 + 0.1 * (n1 - 0.5)
    albedo = np.stack([base, base, base], -1)  # tinted by the material colour
    chips = smooth(noise(S, 0.2, 133), 0.92, 0.97)
    albedo *= (1 - 0.35 * chips)[..., None]
    save("painted_metal", albedo, normal_from_height(n2 * 0.04 + n1 * 0.03 - chips * 0.1, 2.5), 0.45 + 0.2 * n1 + 0.2 * chips)


def gen_limestone():
    """Ashlar limestone, texture = 1.2 m square at 1K: courses 0.30 m high, blocks 0.60 m long, fine joints."""
    global S
    S = 1024
    x, y = grid_xy()
    rows, cols = 4, 2
    row = np.floor(y * rows)
    cx = x * cols + (row % 2) * 0.5
    bx = cx % 1.0
    by = (y * rows) % 1.0
    dx = np.minimum(bx, 1 - bx) * (1.2 / cols)
    dy = np.minimum(by, 1 - by) * (1.2 / rows)
    d = np.minimum(dx, dy)
    joint = 1 - smooth(d, 0.0025, 0.005)
    bid = (np.sin(np.floor(cx) * 12.9898 + row * 78.233) * 43758.5453) % 1.0
    n1 = noise(S, 2.4, 701)
    n2 = noise(S, 0.6, 702)
    n3 = noise(S, 3.4, 703)
    base = 0.62 + 0.06 * (bid - 0.5) + 0.10 * (n1 - 0.5) + 0.05 * (n2 - 0.5) + 0.04 * (n3 - 0.5)
    albedo = np.stack([base * 1.0, base * 0.95, base * 0.84], -1)
    # pits and fossil flecks
    pits = smooth(noise(S, 0.2, 704), 0.9, 0.97)
    albedo *= (1 - 0.3 * pits)[..., None]
    albedo = albedo * (1 - 0.45 * joint[..., None])
    bevel = smooth(d, 0.0, 0.012)
    h = bevel * 0.4 - joint * 0.3 + n1 * 0.05 + n2 * 0.02 - pits * 0.1
    rough = 0.78 + 0.12 * n2 - 0.1 * pits + 0.05 * joint
    save("limestone", albedo, normal_from_height(h, 3.5), rough)
    S = 512


def gen_gravel():
    n0 = noise(S, 0.0, 141)
    n1 = noise(S, 0.5, 142)
    n2 = noise(S, 2.2, 143)
    stones = smooth(n0, 0.55, 0.8)
    v = noise(S, 0.0, 144)
    base = 0.26 + 0.22 * (v - 0.5) + 0.1 * stones + 0.08 * (n2 - 0.5)
    albedo = np.stack([base * 1.0, base * 0.98, base * 0.96], -1)
    save("gravel", albedo, normal_from_height(n0 * 0.5 + n1 * 0.3, 3.0), 0.82 + 0.1 * v)


def gen_terrazzo():
    """Lobby floor alternative: speckled terrazzo (used for the lobby)."""
    n1 = noise(S, 1.0, 151)
    chips = blur(noise(S, 0.1, 152), 1.4)
    chips = (chips - chips.min()) / (chips.max() - chips.min())
    c1 = smooth(chips, 0.70, 0.74)
    c3 = blur(noise(S, 0.1, 153), 1.4)
    c3 = (c3 - c3.min()) / (c3.max() - c3.min())
    c2 = smooth(c3, 0.74, 0.77)
    base = mix(col("cfc7b8"), col("b9b1a2"), n1)
    albedo = mix_arr(base, col("3a4a52"), c1)
    albedo = mix_arr(albedo, col("a8473a"), c2)
    save("terrazzo", albedo, normal_from_height(n1 * 0.02, 1.0), 0.2 + 0.1 * n1)


def gen_carpet():
    n1 = noise(S, 0.4, 161)
    n2 = noise(S, 2.0, 162)
    base = col("0f1f3f")
    albedo = mix(base * 0.7, base * 1.35, 0.5 * n1 + 0.5 * n2)
    x, y = grid_xy()
    stripe = smooth(np.abs(np.sin(y * np.pi * 8)), 0.97, 1.0) * 0.0
    save("carpet", albedo, normal_from_height(n1 * 0.12 + n2 * 0.05, 1.5), 0.95 + 0 * n1)


if __name__ == "__main__":
    gen_marble_tile()
    gen_marble_slab()
    gen_wood_panel()
    gen_brass()
    gen_velvet()
    gen_wallpaper()
    gen_concrete()
    gen_plaster()
    gen_brick()
    gen_asphalt_wet()
    gen_sidewalk()
    gen_kerb()
    gen_steel()
    gen_painted_metal()
    gen_limestone()
    gen_gravel()
    gen_terrazzo()
    gen_carpet()
