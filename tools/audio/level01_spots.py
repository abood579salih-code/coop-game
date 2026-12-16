#!/usr/bin/env python3
"""CAPERS original (procedural) loops for the Level 1 spot emitters and room beds. CC0, no samples.

Writes seamless-loop Ogg Vorbis files (mono, 44.1 kHz) under game/assets/audio/level01/:
  clock_tick, neon_buzz, rain_loop, wind_loop, drip_loop, freezer_hum, case_hum, dock_machinery
Every noise shape is filtered with circular (FFT) filters and every event wraps around the loop end, so the files
loop with no click and no crossfade.

Usage: python3 tools/audio/level01_spots.py [out_dir]     Needs numpy and ffmpeg (libvorbis).
"""
import os
import subprocess
import sys
import numpy as np

SR = 44100
rng = np.random.default_rng(20261216)
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "audio", "level01")


def noise(n):
    return rng.standard_normal(n)


def band(x, lo, hi):
    """Circular FFT band-pass: lo=0 is a low-pass, hi=None is a high-pass."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = np.ones_like(f)
    if lo > 0:
        g *= 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 4)
    if hi:
        g *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, len(x))


def slow(n, hz):
    """Smooth periodic random curve in [-1, 1] varying at about `hz`."""
    s = band(noise(n), 0, hz)
    return np.clip(s / (np.std(s) * 2.5 + 1e-9), -1, 1)


def t_axis(n):
    return np.arange(n) / SR


def add_wrapped(dst, start, ev):
    """Adds `ev` into `dst` at sample `start`, wrapping past the end so the loop stays seamless."""
    n = len(dst)
    idx = (start + np.arange(len(ev))) % n
    np.add.at(dst, idx, ev)


def norm(x, peak_db):
    x = x - x.mean()
    return x * (10 ** (peak_db / 20) / np.max(np.abs(x)))


def write(name, x, peak_db=-6.0):
    os.makedirs(OUT, exist_ok=True)
    x = norm(x, peak_db)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", "-ar", str(SR), path], input=pcm, check=True)
    print("wrote", path, "%.1f s" % (len(x) / SR))


def clock_tick(seconds=4):
    n = seconds * SR
    y = np.zeros(n)
    for k in range(seconds):  # tick (high) and tock (lower), one per second
        f = 2300.0 if k % 2 == 0 else 1650.0
        m = int(0.09 * SR)
        t = np.arange(m) / SR
        click = band(noise(m), 1500, 9000) * np.exp(-t / 0.002)
        ring = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.012) + 0.4 * np.sin(2 * np.pi * f * 2.7 * t) * np.exp(-t / 0.006)
        add_wrapped(y, k * SR, 0.7 * click + 0.5 * ring)
    return y + 0.004 * band(noise(n), 0, 600)


def neon_buzz(seconds=6):
    n = seconds * SR
    t = t_axis(n)
    hum = (np.sin(2 * np.pi * 100 * t) + 0.55 * np.sin(2 * np.pi * 200 * t + 0.7)
           + 0.35 * np.sin(2 * np.pi * 300 * t) + 0.25 * np.sin(2 * np.pi * 50 * t + 1.9)
           + 0.15 * np.sin(2 * np.pi * 500 * t))
    buzz = band(noise(n), 2500, 9000) * (0.25 + 0.2 * np.sin(2 * np.pi * 100 * t) ** 2)
    # irregular flicker: slow random dips plus a few hard dropouts that crackle back on
    env = 0.8 + 0.2 * slow(n, 6)
    for _ in range(5):
        c = int(rng.integers(0, n))
        d = int(rng.uniform(0.03, 0.14) * SR)
        idx = (c + np.arange(d)) % n
        env[idx] *= 0.12 + 0.2 * np.abs(slow(d, 40)) if d > 2 else 1.0
        burst = band(noise(d), 800, 8000) * np.hanning(d) * 0.9
        np.add.at(buzz, (c + d + np.arange(d)) % n, burst)
    return (hum * 0.6 + buzz) * env


def rain_loop(seconds=8):
    n = seconds * SR
    wash = band(noise(n), 900, 9000) * (0.7 + 0.3 * slow(n, 0.4))
    hiss = band(noise(n), 4000, 14000) * 0.25
    drops = np.zeros(n)
    for _ in range(seconds * 700):  # patter of single drops
        m = int(rng.uniform(0.002, 0.006) * SR)
        a = rng.uniform(0.1, 1.0)
        add_wrapped(drops, int(rng.integers(0, n)), a * band(noise(m), 1800, 12000) * np.exp(-np.arange(m) / (0.0012 * SR)))
    low = band(noise(n), 0, 250) * 0.25
    return wash + hiss + 0.5 * drops + low


def wind_loop(seconds=10):
    n = seconds * SR
    base = noise(n)
    lo = band(base, 60, 500)
    mid = band(base, 300, 1400)
    gust = 0.5 + 0.5 * slow(n, 0.35)
    gust2 = 0.5 + 0.5 * slow(n, 0.8)
    t = t_axis(n)
    # a thin whistle through a gap whose pitch wanders and which only speaks in gusts
    f = 520 + 120 * slow(n, 0.3)
    phase = 2 * np.pi * np.cumsum(f) / SR
    phase -= (phase[-1] - 2 * np.pi * np.round(phase[-1] / (2 * np.pi))) * (t / t[-1])  # close the phase loop
    whistle = np.sin(phase) * 0.05 * gust ** 4
    return lo * (0.4 + 0.9 * gust) + mid * (0.1 + 0.7 * gust2 ** 2) + whistle


def drip_loop(seconds=6):
    n = seconds * SR
    y = 0.003 * band(noise(n), 0, 400)
    for when, f0, amp in [(0.31, 1900, 1.0), (1.77, 2300, 0.8), (2.38, 1650, 0.5), (4.1, 2100, 0.9), (5.2, 1800, 0.6)]:
        m = int(0.25 * SR)
        t = np.arange(m) / SR
        f = f0 * (1 + 1.4 * t) # a drop's plink rises a little as the bubble closes
        ph = 2 * np.pi * np.cumsum(f) / SR
        plink = np.sin(ph) * np.exp(-t / 0.035) + 0.3 * np.sin(2.01 * ph) * np.exp(-t / 0.02)
        tap = band(noise(m), 2500, 9000) * np.exp(-t / 0.002) * 0.5
        ev = amp * (plink + tap)
        add_wrapped(y, int(when * SR), ev)
        add_wrapped(y, int((when + 0.11) * SR), 0.18 * ev[: int(0.2 * SR)])  # a small echo off the wet stone
    return y


def freezer_hum(seconds=4):
    n = seconds * SR
    t = t_axis(n)
    hum = (np.sin(2 * np.pi * 60 * t) + 0.6 * np.sin(2 * np.pi * 120 * t + 0.4) + 0.3 * np.sin(2 * np.pi * 180 * t + 1.1)
           + 0.15 * np.sin(2 * np.pi * 240 * t))
    comp = band(noise(n), 40, 400) * 0.5 * (0.7 + 0.3 * np.sin(2 * np.pi * 0.5 * t))  # compressor motor churn
    rattle = band(noise(n), 700, 2200) * 0.05 * (0.5 + 0.5 * np.sin(2 * np.pi * 1.0 * t + 1.0) ** 6)
    return hum * 0.5 + comp + rattle


def case_hum(seconds=4):
    n = seconds * SR
    t = t_axis(n)
    hum = np.sin(2 * np.pi * 120 * t) + 0.45 * np.sin(2 * np.pi * 240 * t + 0.9) + 0.2 * np.sin(2 * np.pi * 360 * t)
    whine = 0.05 * np.sin(2 * np.pi * 3150 * t) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.25 * t))
    return hum * 0.4 + whine + 0.1 * band(noise(n), 200, 2500)


def dock_machinery(seconds=8):
    n = seconds * SR
    t = t_axis(n)
    pulse = np.maximum(0, np.sin(2 * np.pi * 3.0 * t)) ** 3  # diesel chug, 3 Hz (24 per loop)
    eng = band(noise(n), 30, 320) * (0.35 + 0.9 * pulse) + 0.5 * np.sin(2 * np.pi * 54 * t) * (0.4 + 0.6 * pulse)
    y = eng + 0.1 * band(noise(n), 500, 3000) * pulse
    for k in (1.3, 5.2):  # a loose panel clanks now and then
        m = int(1.0 * SR)
        tt = np.arange(m) / SR
        clank = sum(a * np.sin(2 * np.pi * f * tt) * np.exp(-tt / d) for f, a, d in
                    [(410, 1.0, 0.25), (760, 0.7, 0.18), (1320, 0.4, 0.10), (2250, 0.2, 0.05)])
        add_wrapped(y, int(k * SR), 0.45 * clank)
    return y


def main():
    write("clock_tick", clock_tick(), -9)
    write("neon_buzz", neon_buzz(), -8)
    write("rain_loop", rain_loop(), -9)
    write("wind_loop", wind_loop(), -9)
    write("drip_loop", drip_loop(), -8)
    write("freezer_hum", freezer_hum(), -9)
    write("case_hum", case_hum(), -10)
    write("dock_machinery", dock_machinery(), -9)


if __name__ == "__main__":
    main()
