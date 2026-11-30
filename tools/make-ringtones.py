#!/usr/bin/env python3
"""Synthesizes the app's ring tones (original melodies, no samples) into Resources/Sounds/*.m4a (via afconvert; .wav if it is missing).

    python3 tools/make-ringtones.py

Standard library only. Each tone is ~8-10 s, mono 16-bit 44.1 kHz, and swells a little so it does not startle.
"""
import math, os, shutil, struct, subprocess, wave

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Resources", "Sounds")

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name):
    """'C5' -> 523.25 Hz."""
    n = NOTE[name[0]] + (1 if "#" in name else 0)
    octave = int(name[-1])
    return 440.0 * 2 ** ((12 * (octave + 1) + n - 69) / 12)


# partial ratios, relative amplitude, decay rate (1/s)
BELL = [(1.0, 1.0, 2.2), (2.76, 0.45, 3.2), (5.4, 0.25, 4.5), (8.93, 0.12, 6.0)]
MARIMBA = [(1.0, 1.0, 5.0), (4.0, 0.35, 9.0), (10.0, 0.1, 14.0)]
PIANO = [(1.0, 1.0, 1.6), (2.0, 0.5, 2.2), (3.0, 0.3, 3.0), (4.0, 0.18, 3.8), (5.0, 0.08, 4.6)]
PLUCK = [(1.0, 1.0, 4.0), (3.0, 0.33, 6.0), (5.0, 0.2, 8.0)]


def tone(buf, start, freq, length, partials, gain):
    """Adds one struck note at `start` seconds into `buf`."""
    first = int(start * RATE)
    count = int(length * RATE)
    attack = int(0.004 * RATE)
    for ratio, amp, decay in partials:
        w = 2 * math.pi * freq * ratio / RATE
        if freq * ratio > 12000:
            continue
        for i in range(count):
            j = first + i
            if j >= len(buf):
                break
            env = math.exp(-decay * i / RATE) * (i / attack if i < attack else 1.0)
            buf[j] += gain * amp * env * math.sin(w * i)


def render(path, total, notes, partials, swell=(0.5, 1.0), echo=0.0, note_len=1.6):
    """notes: (start seconds, note name, gain) tuples."""
    buf = [0.0] * int(total * RATE)
    for start, name, gain in notes:
        tone(buf, start, hz(name), note_len, partials, gain)
    if echo:
        delay = int(0.19 * RATE)
        for i in range(delay, len(buf)):
            buf[i] += echo * buf[i - delay]
    n = len(buf)
    peak = 1e-9
    for i in range(n):
        buf[i] *= swell[0] + (swell[1] - swell[0]) * (i / n)   # crescendo
        peak = max(peak, abs(buf[i]))
    fade = int(0.05 * RATE)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        frames = bytearray()
        for i, v in enumerate(buf):
            v = v / peak * 0.85
            if i > n - fade:
                v *= (n - i) / fade
            frames += struct.pack("<h", int(max(-1, min(1, v)) * 32767))
        w.writeframes(bytes(frames))
    print("wrote", os.path.relpath(path), f"{total:.1f}s")


def line(names, step, start=0.0, gain=0.6, accent=None):
    """A melody: one note per `step`; '_' is a rest."""
    out = []
    for i, n in enumerate(names):
        if n != "_":
            out.append((start + i * step, n, gain * (accent if accent and i % 4 == 0 else 1.0)))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)

    # Chuông nhẹ: music box.
    melody = ("C5 E5 G5 E5 C5 E5 G5 C6  D5 F5 A5 F5 D5 F5 A5 D6  "
              "E5 G5 C6 G5 E6 D6 C6 G5  C6 _ G5 _ C6 _ _ _").split()
    render(os.path.join(OUT, "chuong-nhe.wav"), 16 * 0.0 + 32 * 0.3 + 2.0, line(melody, 0.3, gain=0.5, accent=1.25),
           BELL, echo=0.3)

    # Gà gáy: bouncy marimba, a rising crow at the end of each phrase.
    phrase = "E5 G5 C6 G5 E5 G5 C6 _  E5 G5 C6 E6 D6 C6 G5 _  "
    crow = "G5 C6 E6 G6 _ E6 C6 _"
    melody = (phrase + crow + "  " + phrase + "G5 C6 E6 G6 A6 G6 _ _").split()
    render(os.path.join(OUT, "ga-gay.wav"), len(melody) * 0.2 + 1.5, line(melody, 0.2, gain=0.55, accent=1.3),
           MARIMBA, echo=0.2, note_len=0.9)

    # Piano: C - G - Am - F arpeggios, then the tonic held.
    notes = []
    chords = [("C3", ["C4", "E4", "G4", "C5"]), ("G2", ["B3", "D4", "G4", "B4"]),
              ("A2", ["A3", "C4", "E4", "A4"]), ("F2", ["A3", "C4", "F4", "A4"])]
    for k, (bass, tones) in enumerate(chords):
        t0 = k * 2.0
        notes.append((t0, bass, 0.7))
        seq = tones + tones[2::-1] + [tones[0]]
        for i, n in enumerate(seq):
            notes.append((t0 + i * 0.22, n, 0.5))
    notes += [(8.0, "C3", 0.7), (8.0, "C4", 0.5), (8.1, "E4", 0.5), (8.2, "G4", 0.5), (8.3, "C5", 0.55)]
    render(os.path.join(OUT, "piano.wav"), 11.0, notes, PIANO, echo=0.25, note_len=2.4)

    # AAC keeps each tone around 100 KB instead of 1 MB.
    if shutil.which("afconvert"):
        for f in sorted(os.listdir(OUT)):
            if f.endswith(".wav"):
                src = os.path.join(OUT, f)
                subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "96000", src, src[:-4] + ".m4a"], check=True)
                os.remove(src)


if __name__ == "__main__":
    main()
