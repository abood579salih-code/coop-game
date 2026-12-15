#!/usr/bin/env python3
"""CAPERS original (procedural) ambience beds + two synthesized one-shots.

Writes Ogg Vorbis files under game/assets/audio/. CC0, no samples used.
Usage: python3 tools/audio/make_ambience.py [out_dir]
Needs numpy and ffmpeg (libvorbis).
"""
import os
import subprocess
import sys
import numpy as np

SR = 44100
rng = np.random.default_rng(20261215)
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(__file__), "..", "..", "game", "assets", "audio")


def noise(n):
    return rng.standard_normal(n)


def band(x, lo, hi):
    """Smooth FFT band-pass (lo=0 -> low-pass, hi=None -> high-pass)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = np.ones_like(f)
    if lo > 0:
        g *= 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 4)
    if hi:
        g *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, len(x))


def lfo(n, hz, phase=0.0):
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * hz * t + phase)


def slow_noise(n, hz):
    """Smooth random curve in [-1, 1] varying at roughly `hz`."""
    return np.clip(band(noise(n), 0, hz) / (np.std(band(noise(n), 0, hz)) * 2.5 + 1e-9), -1, 1)


def seamless(x, seconds, xfade=3.0):
    """x is len (seconds+xfade). Equal-power crossfade tail into head."""
    L = int(seconds * SR)
    C = int(xfade * SR)
    t = np.linspace(0, np.pi / 2, C)
    shape = (C,) + (1,) * (x.ndim - 1)
    y = x[:L].copy()
    y[:C] = x[:C] * np.sin(t).reshape(shape) + x[L:L + C] * np.cos(t).reshape(shape)
    return y


def norm(x, peak_db):
    x = x - x.mean(axis=0)
    return x * (10 ** (peak_db / 20) / np.max(np.abs(x)))


def write(rel, x, peak_db):
    x = norm(x, peak_db)
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    ch = 1 if x.ndim == 1 else x.shape[1]
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(ch),
                    "-i", "-", "-c:a", "libvorbis", "-q:a", "5", "-ar", str(SR), path],
                   input=pcm, check=True)
    print("wrote", rel)


def stereo(fn, n):
    return np.stack([fn(n), fn(n)], axis=1)


def room_tone(n):
    air = band(noise(n), 150, 1800)
    air *= 0.6 + 0.4 * slow_noise(n, 0.15)
    rumble = band(noise(n), 30, 140) * 2.2
    rumble *= 0.7 + 0.3 * lfo(n, 0.083, rng.uniform(0, 6))
    hiss = band(noise(n), 3000, 9000) * 0.05
    return air / np.std(air) * 0.5 + rumble / np.std(rumble) * 0.45 + hiss / np.std(hiss) * 0.03


def hvac(n):
    t = np.arange(n) / SR
    duct = band(noise(n), 250, 1400)
    duct = duct / np.std(duct) * (0.8 + 0.2 * slow_noise(n, 0.2))
    vent = band(noise(n), 1800, 5500)
    vent = vent / np.std(vent) * 0.18 * (0.7 + 0.3 * slow_noise(n, 0.3))
    hum = 0.25 * np.sin(2 * np.pi * 120 * t) + 0.1 * np.sin(2 * np.pi * 240.4 * t + 1.0)
    low = band(noise(n), 40, 160)
    return duct * 0.6 + vent + hum + low / np.std(low) * 0.35


def city_night(n):
    wash = band(noise(n), 60, 700)
    wash = wash / np.std(wash) * (0.75 + 0.25 * slow_noise(n, 0.12))
    mid = band(noise(n), 700, 3200)
    mid = mid / np.std(mid) * 0.18 * (0.6 + 0.4 * slow_noise(n, 0.25))
    # rare car pass-bys: slow swells of mid noise
    swells = np.zeros(n)
    for _ in range(3):
        c = rng.integers(int(3 * SR), n - int(3 * SR))
        w = int(rng.uniform(2.5, 4) * SR)
        swells[c - w:c + w] += np.hanning(2 * w)[: len(swells[c - w:c + w])]
    car = band(noise(n), 150, 1200)
    return wash + mid + car / np.std(car) * 0.35 * swells


def vault_hum(n):
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k, a in enumerate([1.0, 0.55, 0.35, 0.18, 0.08], start=1):
        x += a * np.sin(2 * np.pi * 50 * k * t + k)
        x += a * 0.6 * np.sin(2 * np.pi * (50 * k + 0.35) * t + 2 * k)  # slow beating
    x *= 0.85 + 0.15 * lfo(n, 0.11)
    r = band(noise(n), 40, 400)
    return x / np.std(x) + r / np.std(r) * 0.25


def laser_hum(n):
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k in range(1, 12):
        x += (1 / k) * np.sin(2 * np.pi * 100 * k * t + k * 0.7)
    x *= 0.75 + 0.25 * np.sin(2 * np.pi * 6 * t)
    x *= 1 + 0.15 * np.sin(2 * np.pi * 0.7 * t)
    crackle = band(noise(n), 2500, 9000) * (np.abs(noise(n)) > 2.6)
    buzz = band(noise(n), 300, 1500)
    return x / np.std(x) + crackle / (np.std(crackle) + 1e-9) * 0.35 + buzz / np.std(buzz) * 0.1


def suspicious(dur=0.8):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for start, f0, f1 in [(0.0, 330.0, 370.0), (0.22, 415.0, 560.0)]:
        i = int(start * SR)
        m = n - i
        tt = np.arange(m) / SR
        f = f0 + (f1 - f0) * np.minimum(tt / 0.2, 1) ** 2
        ph = 2 * np.pi * np.cumsum(f) / SR
        env = np.exp(-tt * 7) * np.minimum(tt * 800, 1)
        tone = np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)
        out[i:] += tone * env * (0.8 if start == 0 else 1.0)
    sw = band(noise(n), 800, 6000) * np.sin(np.pi * np.minimum(t / 0.5, 1)) ** 2 * np.exp(-t * 3) * 0.15
    out += sw
    return out


def main():
    body, xf = 24.0, 3.0
    n = int((body + xf) * SR)
    write("ambience/museum_room_tone.ogg", seamless(stereo(room_tone, n), body, xf), -6)
    write("ambience/museum_hvac.ogg", seamless(hvac(n), body, xf), -6)
    write("ambience/city_night.ogg", seamless(stereo(city_night, n), body, xf), -6)
    write("ambience/vault_hum.ogg", seamless(vault_hum(n), body, xf), -6)
    ln = int(4 * SR)
    write("interact/laser_hum_loop.ogg", seamless(laser_hum(ln), 3.0, 1.0), -3)
    write("guards/guard_suspicious.ogg", suspicious(), -1)


if __name__ == "__main__":
    main()
