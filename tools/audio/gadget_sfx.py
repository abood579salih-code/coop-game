"""Original CAPERS gadget sound effects, synthesized from scratch (no samples).
Usage: python3 tools/audio/gadget_sfx.py   (writes game/assets/audio/gadgets/*.ogg)"""
import os, subprocess, numpy as np

SR = 44100
rng = np.random.default_rng(1337)
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "assets", "audio", "gadgets")
PEAK = 10 ** (-1 / 20)

def T(dur): return np.arange(int(round(dur * SR))) / SR
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def noise(n): return rng.uniform(-1, 1, n)
def dec(t, d): return np.exp(-t / d)

def attack(t, a=0.003): return np.minimum(1, t / a)

def fft_filter(x, lo=None, hi=None):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    m = np.ones_like(f)
    if lo: m *= 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 4)
    if hi: m *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * m, len(x))

def lp(x, hi): return fft_filter(x, None, hi)
def bp(x, lo, hi): return fft_filter(x, lo, hi)

def sweep_noise(n, f0, f1, width=0.5):
    """Band-limited noise whose center sweeps f0->f1 (overlap-added FFT chunks)."""
    N, H = 1024, 512
    out = np.zeros(n + N)
    w = np.hanning(N)
    fr = np.fft.rfftfreq(N, 1 / SR)
    for i in range(0, n, H):
        fc = f0 + (f1 - f0) * min(1, i / max(1, n))
        m = np.exp(-0.5 * (np.log(np.maximum(fr, 1) / fc) / width) ** 2)
        seg = np.fft.irfft(np.fft.rfft(noise(N) * w) * m, N)
        out[i:i + N] += seg
    return out[:n]

def softsq(f, t, drive=3.0):
    return np.tanh(drive * np.sin(2 * np.pi * f * t)) / np.tanh(drive)

def phase(f):  # f: per-sample frequency array
    return np.cumsum(f) / SR

def saw(ph): return 2 * (ph % 1) - 1
def pulse(ph, w=0.3): return np.where((ph % 1) < w, 1.0, -1.0)

def place(buf, sig, start):
    i = int(round(start * SR))
    if i >= len(buf): return
    k = min(len(sig), len(buf) - i)
    buf[i:i + k] += sig[:k]

def bell(f, dur, bright=1.0):
    t = T(dur)
    y = np.zeros_like(t)
    for r, a, d in [(1, 1.0, 0.45), (2.01, 0.35 * bright, 0.25), (3.0, 0.18 * bright, 0.15), (5.4, 0.08 * bright, 0.08)]:
        if f * r < SR / 2.3:
            y += a * np.sin(2 * np.pi * f * r * t) * dec(t, d)
    return y * attack(t, 0.002)

def finish(x, loop=False, fi=0.003, fo=0.015):
    x = np.asarray(x, dtype=np.float64)
    x = x - (0 if loop else x.mean())
    x = x * (PEAK / np.max(np.abs(x)))
    if not loop:
        a, b = int(fi * SR), int(fo * SR)
        x[:a] *= np.linspace(0, 1, a)
        x[-b:] *= np.linspace(1, 0, b)
    return x.astype(np.float32)

def encode(name, x):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1",
                    "-i", "-", "-c:a", "libvorbis", "-q:a", "5", "-ar", str(SR), path],
                   input=x.tobytes(), check=True)

# ---------------------------------------------------------------- sounds
def glass_smash():
    n = int(1.0 * SR); y = np.zeros(n); t = T(1.0)
    y += 1.0 * bp(noise(n), 1500, 9000) * dec(t, 0.02) * attack(t, 0.0005)
    y += 0.5 * bp(noise(n), 800, 4000) * dec(t, 0.12) * attack(t, 0.001)
    y += 0.5 * np.sin(2 * np.pi * 180 * t) * dec(t, 0.04)
    for _ in range(70):
        st = rng.exponential(0.25)
        if st > 0.88: continue
        f = rng.uniform(3000, 9000); d = rng.uniform(0.012, 0.05)
        tt = T(0.25)
        place(y, rng.uniform(0.15, 0.5) * np.sin(2 * np.pi * f * tt) * dec(tt, d) * attack(tt, 0.0008), st)
    return finish(y)

def keypad_beep():
    t = T(0.08)
    return finish(lp(softsq(1200, t), 5000) * attack(t, 0.004) * np.clip((0.08 - t) / 0.01, 0, 1))

def keypad_ok():
    y = np.zeros(int(0.8 * SR))
    for st, f in [(0.0, 1000), (0.1, 1500)]:
        t = T(0.08)
        place(y, 0.6 * lp(softsq(f, t), 5000) * attack(t, 0.004) * np.clip((0.08 - t) / 0.01, 0, 1), st)
    t = T(0.5)
    thump = np.sin(2 * np.pi * np.cumsum(45 + 70 * dec(t, 0.04)) / SR) * dec(t, 0.12)
    nz = lp(noise(len(t)), 900) * dec(t, 0.05) * 1.5
    click = bp(noise(len(t)), 1500, 5000) * dec(t, 0.006) * 0.8
    place(y, (1.2 * thump + nz + click) * attack(t, 0.001), 0.27)
    return finish(y)

def keypad_bad():
    y = np.zeros(int(0.5 * SR))
    for st, f0, f1 in [(0.0, 170, 130), (0.24, 140, 95)]:
        t = T(0.22)
        f = np.linspace(f0, f1, len(t))
        s = lp(saw(phase(f)) + 0.6 * pulse(phase(f * 1.01)), 1400)
        s *= (1 + 0.3 * np.sin(2 * np.pi * 38 * t)) * attack(t, 0.006) * np.clip((0.22 - t) / 0.03, 0, 1)
        place(y, s, st)
    return finish(y)

def card_swipe():
    n = int(0.4 * SR); y = np.zeros(n)
    nn = int(0.2 * SR); tn = T(0.2)
    sw = sweep_noise(nn, 1500, 5500, 0.45) * np.sin(np.pi * np.minimum(1, tn / 0.2)) ** 1.5
    place(y, 0.8 * sw / (np.max(np.abs(sw)) + 1e-9), 0.02)
    t = T(0.16); f = np.linspace(1800, 3200, len(t))
    place(y, 0.7 * np.sin(2 * np.pi * phase(f)) * attack(t, 0.004) * dec(t, 0.07), 0.23)
    return finish(y)

def card_pickup():
    y = np.zeros(int(0.25 * SR))
    for st, f in [(0.0, 880), (0.09, 1320)]:
        t = T(0.14)
        s = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * 2 * f * t)) * attack(t, 0.003) * dec(t, 0.06)
        place(y, s, st)
    return finish(y)

def card_denied():
    y = np.zeros(int(0.35 * SR))
    for st in (0.0, 0.16):
        t = T(0.12)
        place(y, lp(softsq(210, t, 4), 2500) * attack(t, 0.004) * np.clip((0.12 - t) / 0.02, 0, 1), st)
    return finish(y)

def vault_open():
    y = np.zeros(int(1.6 * SR))
    for st in (0.05, 0.27, 0.49):
        t = T(0.15)
        click = bp(noise(len(t)), 1200, 6000) * dec(t, 0.008) + 0.7 * np.sin(2 * np.pi * 2200 * t) * dec(t, 0.006)
        body = np.sin(2 * np.pi * 160 * t) * dec(t, 0.04)
        place(y, 0.8 * (click + 0.8 * body) * attack(t, 0.0005), st)
    t = T(1.0)
    f = 70 - 28 * (t / 1.0) ** 0.6
    groan = lp(saw(phase(f)) + 0.5 * pulse(phase(f * 2.003), 0.4), 900) * (1 + 0.15 * np.sin(2 * np.pi * 6 * t))
    metal = sum(a * np.sin(2 * np.pi * fr * t * (1 - 0.1 * t)) for fr, a in [(183, .4), (311, .3), (467, .2), (823, .1)]) * dec(t, 0.5)
    hiss = bp(noise(len(t)), 3000, 10000) * dec(t, 0.35) * 0.35
    env = attack(t, 0.08) * np.clip((1.0 - t) / 0.3, 0, 1)
    place(y, (0.9 * groan + 0.6 * metal) * env + hiss * attack(t, 0.02), 0.65)
    return finish(y)

def zip_hook():
    t = T(0.3)
    y = np.zeros_like(t)
    for f, a, d in [(2300, 1, .09), (3470, .7, .06), (5870, .4, .035), (8100, .2, .02)]:
        y += a * np.sin(2 * np.pi * f * t) * dec(t, d)
    y += 0.8 * bp(noise(len(t)), 2000, 9000) * dec(t, 0.004)
    y += 0.4 * np.sin(2 * np.pi * 400 * t) * dec(t, 0.02)
    return finish(y * attack(t, 0.0008))

def zip_whirr():
    n = 2 * SR; t = np.arange(n) / SR; f0 = 110.0   # 220 periods in 2 s
    hum = sum((1 / k) ** 0.8 * np.sin(2 * np.pi * f0 * k * t + k) for k in range(1, 10))
    roll = 1 + 0.25 * np.sin(2 * np.pi * 110 * t) * np.sin(2 * np.pi * 0.5 * t)
    wf = 1650 + 450 * np.sin(2 * np.pi * 0.5 * t - 1.2) + 150 * np.sin(2 * np.pi * 1.5 * t)
    whine = 0.25 * np.sin(2 * np.pi * np.cumsum(wf) / SR)
    grain = bp(noise(n), 1500, 7000) * (0.5 + 0.5 * np.sin(2 * np.pi * 55 * t) ** 2) * 0.35
    rumble = lp(noise(n), 300) * 0.8
    y = hum * roll * 0.5 + whine + grain + rumble
    return finish(y, loop=True)

def zip_land():
    y = np.zeros(int(0.6 * SR)); t = T(0.6)
    thump = np.sin(2 * np.pi * np.cumsum(40 + 110 * dec(t, 0.035)) / SR) * dec(t, 0.1)
    thud = lp(noise(len(t)), 600) * dec(t, 0.04)
    y += 1.2 * thump + 0.8 * thud
    tw = T(0.45)
    fv = 330 * (1 + 0.04 * np.sin(2 * np.pi * 14 * tw) * dec(tw, 0.25) + 0.12 * dec(tw, 0.03))
    ph = phase(fv)
    twang = sum(a * np.sin(2 * np.pi * k * ph) for k, a in [(1, 1), (2, .5), (3, .3), (4, .15)]) * dec(tw, 0.18) * attack(tw, 0.002)
    place(y, 0.5 * twang, 0.06)
    return finish(y)

JINGLE = [  # (midi, eighth-note steps); 4 bars of 4/4 at 120 bpm = 8 s, original tune in C major
    (72, 1), (76, 1), (79, 1), (76, 1), (81, 1), (79, 1), (76, 1), (72, 1),
    (74, 1), (77, 1), (81, 1), (77, 1), (83, 2), (79, 2),
    (76, 1), (79, 1), (84, 1), (83, 1), (81, 1), (79, 1), (77, 1), (76, 1),
    (74, 1), (76, 1), (77, 1), (74, 1), (72, 4),
]
def truck_jingle():
    n = 8 * SR; y = np.zeros(n + 3 * SR); step = 0.25; s = 0
    for m, d in JINGLE:
        place(y, bell(hz(m), 1.8), s * step)
        s += d
    assert s == 32, s
    for bar, bm in enumerate([48, 50, 53, 55]):       # soft bass on beat 1 and 3
        for beat in (0, 2):
            t = T(0.6)
            place(y, 0.35 * np.sin(2 * np.pi * hz(bm) * t) * dec(t, 0.25) * attack(t, 0.005), (bar * 4 + beat) * 0.5)
    y[:3 * SR] += y[n:]                              # wrap ring-out tails for a seamless loop
    return finish(y[:n], loop=True)

def truck_horn():
    y = np.zeros(int(0.6 * SR))
    for st, d, f in [(0.0, 0.2, 330.0), (0.22, 0.36, 262.0)]:
        t = T(d)
        s = sum(saw(phase(np.full(len(t), f * c))) for c in (1.0, 1.012)) + 0.5 * pulse(phase(np.full(len(t), f * 2)), 0.5)
        s = lp(s, 2200) * attack(t, 0.012) * np.clip((d - t) / 0.03, 0, 1)
        place(y, s, st)
    return finish(y)

def engine_rev():
    n = int(1.8 * SR); t = T(1.8)
    rpm = 18 + 20 * np.clip(t / 0.5, 0, 1)                      # crank / sputter
    rpm = np.where(t > 0.5, 38 + 150 * (np.maximum(t - 0.5, 0) / 1.3) ** 1.6, rpm)
    rpm = rpm * (1 + 0.06 * np.sin(2 * np.pi * 9 * t) * np.exp(-t / 0.8))
    ph = phase(rpm)
    gate = np.where(t < 0.5, 0.55 + 0.45 * np.sin(2 * np.pi * 14 * t) ** 2, 1.0)
    eng = (0.7 * saw(ph) + 0.6 * pulse(ph, 0.25) + 0.4 * saw(phase(rpm * 2.01))) * gate
    eng = lp(eng, 1800)
    ex = lp(noise(n), 1200) * (0.3 + 0.7 * (np.sin(2 * np.pi * np.cumsum(rpm) / SR * 2) > 0)) * 0.35
    env = attack(t, 0.05) * (0.6 + 0.4 * np.clip((t - 0.5) / 0.6, 0, 1)) * np.clip((1.8 - t) / 0.5, 0, 1) ** 1.2
    return finish((eng + ex) * env, fo=0.05)

SOUNDS = [glass_smash, keypad_beep, keypad_ok, keypad_bad, card_swipe, card_pickup, card_denied,
          vault_open, zip_hook, zip_whirr, zip_land, truck_jingle, truck_horn, engine_rev]

def decode(path):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32)

def main():
    for fn in SOUNDS:
        encode(fn.__name__ + ".ogg", fn())
    print(f"{'name':<18}{'dur s':>7}{'peak dBFS':>11}{'rms dBFS':>10}")
    for fn in SOUNDS:
        x = decode(os.path.join(OUT, fn.__name__ + ".ogg")).astype(np.float64)
        pk = 20 * np.log10(np.max(np.abs(x)) + 1e-12); rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
        print(f"{fn.__name__ + '.ogg':<18}{len(x) / SR:>7.2f}{pk:>11.2f}{rms:>10.2f}" + ("  CLIP" if pk >= -0.1 else ""))

if __name__ == "__main__":
    main()
