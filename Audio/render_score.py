"""Render the four original Under New Management cues with the Python standard library."""
from array import array
from math import exp, sin, tau
from pathlib import Path
import sys
import wave

RATE = 22050
TRACKS = {
    "menu": (0.48, (48, 53, 45, 55), ((64, 67, 71, 67), (65, 69, 72, 69), (64, 67, 72, 67), (62, 65, 69, 67))),
    "shift": (0.39, (48, 50, 45, 43), ((60, 64, 67, 72), (62, 65, 69, 65), (60, 64, 69, 72), (59, 62, 67, 71))),
    "pressure": (0.34, (45, 45, 41, 43), ((64, 69, 72, 69), (64, 67, 71, 67), (65, 69, 72, 69), (62, 67, 71, 67))),
    "results": (0.57, (53, 55, 52, 48), ((65, 69, 72, 69), (67, 71, 74, 71), (64, 67, 72, 67), (64, 67, 72, 76))),
}


def voice(samples, start, duration, note, gain, pluck, rate):
    length = round(duration * rate)
    position = round(start * rate)
    hz = 440 * 2 ** ((note - 69) / 12)
    for index in range(length):
        time = index / rate
        envelope = min(1.0, time / 0.018, (duration - time) / 0.055)
        if pluck:
            envelope *= exp(-3.2 * time / duration)
        phase = tau * hz * time
        color = sin(phase) + 0.23 * sin(2 * phase) + 0.08 * sin(3 * phase)
        samples[position + index] += envelope * gain * color


# Four passes of the progression before the loop repeats: statement, answer, a lift, and a thinned return.
PASSES = (
    {"order": (0, 1, 2, 3), "bass": True, "pad": True},
    {"order": (2, 3, 1, 0), "bass": True, "pad": True},
    {"order": (3, 2, 1, 0), "bass": True, "pad": True, "lift": 12},
    {"order": (0, 2), "bass": False, "pad": True},
)


# PX-089 alternates for the floor, at half the rate to keep the game small.
VARIANTS = {
    "shift_b": (0.39, (45, 41, 48, 43), ((57, 60, 64, 69), (57, 60, 65, 69), (60, 64, 67, 72), (59, 62, 67, 71))),
    "shift_c": (0.39, (50, 43, 48, 45), ((62, 65, 69, 74), (59, 62, 67, 71), (60, 64, 67, 71), (60, 64, 69, 72))),
}


def render(name, beat, roots, chords, rate=RATE):
    path = Path(__file__).with_name(name + ".wav")
    samples = [0.0] * round(len(PASSES) * 16 * beat * rate)
    for number, shape in enumerate(PASSES):
        for bar, (root, chord) in enumerate(zip(roots, chords)):
            start = (number * 16 + bar * 4) * beat
            for beat_number in (0, 2):
                voice(samples, start + beat_number * beat, 1.85 * beat, root, 0.085, False, rate)
            for note in set(chord[:3]):
                voice(samples, start, 3.95 * beat, note - 12, 0.018, False, rate)
            for index, step in enumerate(shape["order"]):
                spread = 4 / len(shape["order"])
                lift = shape.get("lift", 0) if index == 0 else 0
                voice(samples, start + (index * spread + 0.13) * beat, 0.82 * spread * beat,
                      chord[step] + lift, 0.11 if not lift else 0.07, True, rate)
            if name.startswith(("shift", "pressure")) and shape["bass"]:
                for index in (1, 3):
                    voice(samples, start + index * beat, 0.19 * beat, root - 12, 0.054, True, rate)
    data = array("h", (round(max(-1, min(1, value)) * 32767) for value in samples))
    if sys.byteorder != "little":
        data.byteswap()
    with wave.open(str(path), "wb") as output:
        output.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        output.writeframes(data.tobytes())


if __name__ == "__main__":
    for track, recipe in TRACKS.items():
        render(track, *recipe)
    for track, recipe in VARIANTS.items():
        render(track, *recipe, rate=RATE // 2)
