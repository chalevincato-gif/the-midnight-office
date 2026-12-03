"""Rebuild the original Casework Foley and loops with Python's standard library."""
import math
import random
import struct
import sys
import wave
from pathlib import Path

RATE = 22050
HERE = Path(__file__).parent
rng = random.Random(817)


def sin(t, hz):
    return math.sin(math.tau * t * hz)


def decay(t, rate):
    return math.exp(-max(t, 0) * rate) if t >= 0 else 0


def write(name, length, sound, loop=False):
    if len(sys.argv) > 1 and name not in sys.argv[1:]:
        return
    frames = bytearray()
    smooth = 0.0
    for i in range(round(length * RATE)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        smooth += (noise - smooth) * 0.09
        envelope = min(1, t * 100, (length - t) * 100)
        if loop:
            envelope = min(1, t * 25, (length - t) * 25)
        value = sound(t, noise, smooth) * envelope
        frames.extend(struct.pack("<h", int(max(-1, min(1, value)) * 32767)))
    with wave.open(str(HERE / f"{name}.wav"), "wb") as clip:
        clip.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        clip.writeframes(frames)


write("rain", 9, lambda t, n, s: (n * 0.075 + s * 0.39 + sin(t, 43) * 0.021)
      * (0.83 + sin(t, 0.22) * 0.06 + sin(t, 0.49) * 0.08), True)
write("line_loop", 2, lambda t, n, s: 0.036 * n + 0.018 * sin(t, 60), True)
write("paper", 0.35, lambda t, n, s: (n * 0.42 + s * 0.16)
      * (decay(t, 31) + decay(t - 0.075, 26) * 0.67 + decay(t - 0.16, 35) * 0.55))
write("drawer", 0.40, lambda t, n, s: (s * 0.76 + sin(t, 67 + 35 * t) * 0.10)
      * math.sin(math.pi * t / 0.40) + sin(t, 105) * decay(t - 0.31, 29) * 0.54)
write("receiver", 0.20, lambda t, n, s: (s * 0.62 + sin(t, 176) * 0.30)
      * (decay(t, 39) + decay(t - 0.055, 52) * 0.81))
write("connect", 0.35, lambda t, n, s: (sin(t, 350) + sin(t, 440)) * 0.093
      * (1 if t > 0.08 else 0.2) * decay(t, 4.0) + 0.14 * n * decay(t - 0.07, 30))
write("line", 0.15, lambda t, n, s: (n * 0.26 + sin(t, 180) * 0.11) * decay(t, 27))
write("cctv", 0.18, lambda t, n, s: n * 0.29 * decay(t - 0.018, 21)
      + sin(t, 104) * 0.35 * decay(t, 78))
write("file", 0.23, lambda t, n, s: (s * 0.59 + sin(t, 185) * 0.20) * decay(t, 44)
      + sin(t, 324) * 0.14 * decay(t - 0.043, 20))
write("pin", 0.12, lambda t, n, s: (sin(t, 428) * 0.25 + s * 0.28) * decay(t, 69))
write("deduction", 0.61, lambda t, n, s: sin(t, 196) * 0.28 * decay(t, 11)
      + sin(t, 293.66) * 0.18 * decay(t - 0.09, 7) + sin(t, 392) * 0.10 * decay(t - 0.17, 7))
write("footstep", 0.24, lambda t, n, s: (s * 0.37 + sin(t, 112 - t * 110) * 0.37)
      * decay(t, 25) + n * 0.075 * decay(t - 0.045, 35))
write("room_tone", 8, lambda t, n, s: (.030 * sin(t, 73.5) + .014 * sin(t, 110)
      + .017 * s) * (.82 + .18 * sin(t, .25)), True)
write("hangup", .29, lambda t, n, s: (s * .48 + sin(t, 118) * .38) * decay(t, 32)
      + (n * .19 + sin(t, 204) * .13) * decay(t - .06, 60))
