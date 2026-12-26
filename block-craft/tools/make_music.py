"""Composes the background music (original work). Needs numpy and ffmpeg.

A slow 64-second loop: soft pad chords with a sparse music-box melody.
Run from the project folder: python3 tools/make_music.py
"""
import subprocess

import numpy as np

RATE = 44100
BEAT = 1.0
BARS = 16
LENGTH = int(BARS * 4 * BEAT * RATE)
rng = np.random.default_rng(21)
left, right = np.zeros(LENGTH), np.zeros(LENGTH)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def add(start, data, pan):
    """Adds a sound; tails wrap to the beginning, so the loop has no gap."""
    at = (int(start * RATE) + np.arange(len(data))) % LENGTH
    np.add.at(left, at, data * np.sqrt(1 - pan))
    np.add.at(right, at, data * np.sqrt(pan))


def pluck(midi, volume):
    t = np.arange(int(3.2 * RATE)) / RATE
    f = hz(midi)
    tone = (np.sin(2 * np.pi * f * t) * np.exp(-t / 0.9)
            + 0.28 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t / 0.45)
            + 0.10 * np.sin(2 * np.pi * 4.02 * f * t) * np.exp(-t / 0.12))
    return volume * tone * np.minimum(1, t / 0.006) * np.minimum(1, (3.2 - t) / 0.2)


def pad(midi, seconds, volume):
    t = np.arange(int(seconds * RATE)) / RATE
    f = hz(midi)
    tone = sum(np.sin(2 * np.pi * f * d * t + p) for d, p in ((0.998, 0), (1.002, 1.3)))
    tone += 0.25 * np.sin(2 * np.pi * 2 * f * t + 0.5)
    env = np.minimum(1, t / 1.6) * np.minimum(1, (seconds - t) / 1.8)
    return volume * tone * np.sin(np.pi / 2 * np.clip(env, 0, 1)) ** 2


# Two passes over eight calm chords (D major, no strong ending).
CHORDS = [(50, 57, 61, 66), (47, 54, 62, 66), (43, 55, 59, 66), (45, 57, 61, 64),
          (50, 57, 62, 66), (52, 55, 59, 66), (43, 50, 59, 62), (45, 52, 59, 64)]
SCALE = [74, 76, 78, 81, 83, 86, 88]
place = 3
for bar in range(BARS):
    chord = CHORDS[bar % len(CHORDS)]
    start = bar * 4 * BEAT
    for i, note in enumerate(chord):
        add(start, pad(note, 5.6, 0.050 if i else 0.075), 0.35 + 0.1 * i)
    add(start, pluck(chord[0] + 12, 0.10), 0.45)
    add(start + 2 * BEAT, pluck(chord[1] + 12, 0.06), 0.55)
    # Melody: a gentle walk on the pentatonic scale with plenty of rests.
    for step in (0, 1, 1.5, 2, 3, 3.5):
        if rng.random() < (0.75 if step in (0, 2) else 0.38):
            place = int(np.clip(place + rng.integers(-2, 3), 0, len(SCALE) - 1))
            loud = rng.uniform(0.10, 0.15)
            when, pan = start + step * BEAT, rng.uniform(0.3, 0.7)
            add(when, pluck(SCALE[place], loud), pan)
            add(when + 0.75, pluck(SCALE[place], loud * 0.25), 1 - pan)

mix = np.stack([left, right], 1)
mix *= 0.5 / np.abs(mix).max()
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                "-c:a", "libvorbis", "-q:a", "2", "assets/sounds/music.ogg"],
               input=(mix * 32767).astype("<i2").tobytes(), check=True)
