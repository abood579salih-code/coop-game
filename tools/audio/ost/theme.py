"""CAPERS signature material (composed by Fable, 2026-12-15).

Token format: engine.Cue.seq ('D4:.5 r:1 F3+A3:2 E4:1!'). Chords: one string per bar,
two symbols in a string share the bar. Seed idea: rising D E F, leap to A, slink A Ab G
(minor, sneaky) / A G# A B (major, heroic); tag = "prob-ab-ly" (F E D).
All phrases are beat-checked (4 beats per bar).
"""

# ---- Main theme A: sneaky, D minor, 108 bpm, 8 bars
THEME_A = ("r:0.5 D4:0.5 E4:0.5 F4:0.5 A4:1.5! Ab4:0.5 G4:1 r:0.5 F4:0.5 D4:2 "
           "r:0.5 G4:0.5 A4:0.5 Bb4:0.5 D5:1.5! C#5:0.5 C5:1 r:0.5 Bb4:0.5 A4:2 "
           "r:0.5 D4:0.5 E4:0.5 F4:0.5 A4:1.5! Ab4:0.5 G4:1 r:0.5 F4:0.5 E4:1 G4:1 "
           "D4:0.5 F4:0.5 Ab4:1! r:0.5 G4:0.5 F4:0.5 E4:0.5 F4:0.5 E4:0.5 D4:1! r:2")
THEME_A_CHORDS = ["Dm6", "Dm6", "Gm6", "A7", "Dm6", "Gm6", "Bb7 A7", "Dm6"]

# ---- Main theme B: heroic, D major, 120 bpm, 8 bars
THEME_B = ("r:0.5 D4:0.5 E4:0.5 F#4:0.5 A4:1.5! G#4:0.5 A4:1 r:0.5 B4:0.5 D5:2 "
           "r:0.5 G4:0.5 A4:0.5 B4:0.5 D5:1.5! C#5:0.5 D5:1 r:0.5 E5:0.5 C#5:2 "
           "r:0.5 D4:0.5 E4:0.5 F#4:0.5 A4:1.5! G#4:0.5 A4:1 r:0.5 B4:0.5 D5:1 F#5:1! "
           "E5:0.5 D5:0.5 B4:1! r:0.5 A4:0.5 B4:0.5 C#5:0.5 F#5:0.5 E5:0.5 D5:1! r:2")
THEME_B_CHORDS = ["D", "D", "G", "Asus4 A7", "D", "Bm G", "Em7 A7", "D6"]

# ---- Bridge (8 bars) and tag (4 bars)
BRIDGE = ("D5:2 Bb4:1 C5:0.5 D5:0.5 E5:1.5 D5:0.5 C5:1 r:1 C5:2 A4:1 Bb4:0.5 C5:0.5 "
          "D5:1.5 C5:0.5 A4:1 r:1 Bb4:1 D5:1 F5:1.5! E5:0.5 E5:1 D5:0.5 C5:0.5 Bb4:2 "
          "Bb4:1 A4:0.5 G4:0.5 E4:1 G4:1 A4:1.5! Ab4:0.5 G4:0.5 F4:0.5 E4:1")
BRIDGE_CHORDS = ["Bb", "C7", "F", "Dm", "Gm7", "C7", "Em7b5", "A7"]
TAG = ("r:1 Bb4:0.5 A4:0.5 G4:1! r:1 r:1 G4:0.5 F4:0.5 E4:1! r:1 "
       "r:0.5 D4:0.5 E4:0.5 F4:0.5 A4:1 Ab4:0.5 G4:0.5 F4:0.5 E4:0.5 D4:1! r:1 D3+A3+D4:1!")
TAG_CHORDS = ["Gm6", "A7", "Dm6", "Dm6"]

# ---- Hero motif (4 bars, D major, 120 bpm)
HERO = ("D4:0.5 D4:0.5 A4:2! F#4:1 A4:0.5 G#4:0.5 A4:0.5 B4:0.5 D5:2! "
        "E5:1.5! D5:0.5 B4:1 G4:1 A4:1.5 A4:0.5 D5:2!")
HERO_CHORDS = ["D", "D", "G", "A7 D"]

# ---- Villain motifs (4 bars each)
COLLECTOR = ("D5:1.5! A4:0.5 F4:1.5 A4:0.5 C#5:1.5! A4:0.5 E4:1.5 A4:0.5 "
             "D5:1.5! Bb4:0.5 G4:1 Bb4:0.5 D5:0.5 C#5:0.5 D5:0.5 E5:0.5 C#5:0.5 A4:2!")
COLLECTOR_CHORDS = ["Dm", "A7", "Gm", "A7"]  # ~96 bpm, harpsichord
MINUTE = " ".join(["D5:0.5! C#5:0.5 C5:0.5 B4:0.5 C5:0.5"] * 6) + " D5:0.5! r:0.5"
MINUTE_CHORDS = ["Dm6", "Dm6", "Bb7", "A7"]  # ~132 bpm, music box + woodblock
LEVIATHAN = "D2:3! r:1 Ab2:3! r:1 D2:2 Ab2:2 D2+Ab2:4!"
LEVIATHAN_CHORDS = ["Dm", "Ab7", "Dm Ab7", "Ddim"]  # ~54 bpm, tuba + contrabass

# ---- Counter-melody to A, and bass lines (8 bars each)
COUNTER_A = ("A3:1 r:1.5 B3:0.5 A3:0.5 F3:0.5 r:2 F3:0.5 A3:0.5 B3:1 Bb3:1 r:1.5 E4:0.5 "
             "D4:0.5 Bb3:0.5 r:2 C#4:0.5 E4:0.5 G4:1 A3:1 r:1.5 B3:0.5 A3:0.5 F3:0.5 "
             "Bb3:1.5 A3:0.5 G3:1 Bb3:1 Bb3:1 D4:1 C#4:1 A3:1 r:2 A3:0.5 B3:0.5 D4:1!")
BASS_A = ("D2:1.5 A2:0.5 D3:1 A2:1 D2:1.5 A2:0.5 B2:1 A2:1 G2:1.5 D3:0.5 G2:1 Bb2:1 "
          "A2:1.5 E2:0.5 A2:1 C#3:1 D2:1.5 A2:0.5 F2:1 A2:1 G2:1.5 D3:0.5 E3:1 G2:1 "
          "Bb2:1 F2:1 A2:1 E2:1 D2:1 r:1 A2:0.5 A2:0.5 D2:1!")
BASS_B = ("D2:1 F#2:1 A2:1 B2:1 D3:1 B2:1 A2:1 F#2:1 G2:1 B2:1 D3:1 B2:1 A2:1 E2:1 "
          "A2:1 C#3:1 D3:1 A2:1 F#2:1 A2:1 B2:1 F#2:1 G2:1 B2:1 E2:1 G2:1 A2:1 C#3:1 "
          "D3:0.5 D3:0.5 D2:1! r:2")
