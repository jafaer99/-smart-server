"""Generates the placeholder sounds in assets/sounds (original work, no samples).

Run from the project folder: python3 tools/make_sounds.py
"""
import math
import random
import struct
import wave

RATE = 44100
rng = random.Random(7)


def noise(seconds, low, high):
    """Noise between two cutoff frequencies (simple one-pole filters)."""
    a, b = (1 - math.exp(-2 * math.pi * f / RATE) for f in (high, low))
    fast = slow = 0.0
    out = []
    for _ in range(int(seconds * RATE)):
        fast += a * (rng.uniform(-1, 1) - fast)
        slow += b * (fast - slow)
        out.append(fast - slow)
    return out


def tone(seconds, freq, decay, end_freq=None):
    out, phase, n = [], 0.0, int(seconds * RATE)
    for i in range(n):
        f = freq + ((end_freq or freq) - freq) * i / n
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase) * math.exp(-i / RATE / decay))
    return out


def shape(data, attack, decay):
    return [v * min(1.0, i / RATE / attack) * math.exp(-i / RATE / decay)
            for i, v in enumerate(data)]


def mix(seconds, *parts):
    """parts: (start time, volume, samples)"""
    out = [0.0] * int(seconds * RATE)
    for start, volume, data in parts:
        s = int(start * RATE)
        for i, v in enumerate(data):
            if s + i < len(out):
                out[s + i] += v * volume
    return out


def save(name, data, peak):
    top = max(abs(v) for v in data)
    fade = int(0.01 * RATE)
    n = len(data)
    with wave.open(f"assets/sounds/{name}.wav", "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(
            struct.pack("<h", int(v / top * peak * min(1, (n - i) / fade) * 32767))
            for i, v in enumerate(data)))


# Paper rustle: many tiny crackles over a soft hiss.
crackles = [(rng.uniform(0, 0.11), rng.uniform(0.2, 1.0),
             shape(noise(0.02, 1800, 9000), 0.001, 0.005)) for _ in range(22)]
save("pickup", mix(0.16, (0, 0.35, shape(noise(0.15, 2000, 8000), 0.03, 0.05)), *crackles), 0.3)

# Soft tap: a low thud with a little paper click.
save("drop", mix(0.15, (0, 1.0, tone(0.14, 210, 0.03, 120)),
                 (0, 0.6, shape(noise(0.03, 700, 4000), 0.001, 0.008))), 0.5)

# Scissor snip: two blade ticks, then a bright pluck that carries the chain pitch.
save("clear", mix(0.6, (0, 0.8, shape(noise(0.05, 3500, 12000), 0.002, 0.012)),
                  (0.07, 1.1, shape(noise(0.07, 3000, 12000), 0.001, 0.016)),
                  (0.07, 0.5, tone(0.5, 659.3, 0.13)), (0.07, 0.2, tone(0.4, 1318.5, 0.07)),
                  (0.13, 0.4, tone(0.45, 987.8, 0.12))), 0.55)

# Run over: three calm falling notes.
save("game_over", mix(1.3, *[(i * 0.2, 0.6, shape(tone(0.8, f, 0.28), 0.008, 1.0))
                             for i, f in enumerate((523.3, 440.0, 349.2))]), 0.45)
