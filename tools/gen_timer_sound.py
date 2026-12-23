#!/usr/bin/env python3
"""Generates the cooking timer sound: android/app/src/main/res/raw/timer_done.wav."""
import math
import struct
import wave
from pathlib import Path

RATE = 22050
AMPLITUDE = 0.8
BEEP = 0.18
GAP = 0.09
PAUSE = 0.48
FADE = 0.015
FREQUENCIES = (880.0, 1108.73, 1318.51)
GROUPS = 4

OUT = Path(__file__).resolve().parent.parent / "android/app/src/main/res/raw/timer_done.wav"


def silence(seconds):
    return [0.0] * round(seconds * RATE)


def beep(frequency):
    count = round(BEEP * RATE)
    fade = round(FADE * RATE)
    samples = []
    for i in range(count):
        edge = min(i, count - 1 - i, fade) / fade
        envelope = 0.5 - 0.5 * math.cos(math.pi * edge)
        samples.append(envelope * math.sin(2 * math.pi * frequency * i / RATE))
    return samples


def main():
    samples = []
    for _ in range(GROUPS):
        for frequency in FREQUENCIES:
            samples += beep(frequency) + silence(GAP)
        samples += silence(PAUSE)
    data = b"".join(struct.pack("<h", round(s * AMPLITUDE * 32767)) for s in samples)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(data)
    print(f"{OUT}: {len(samples) / RATE:.2f} s")


if __name__ == "__main__":
    main()
