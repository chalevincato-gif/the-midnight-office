"""Bake the loopable field ambiences and two surface footsteps."""

from array import array
from math import exp, pi, sin
from pathlib import Path
from random import Random
import wave


RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "audio" / "expedition"


def save(name, data):
    pcm = array("h", (int(32767 * max(-1, min(1, value))) for value in data))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as track:
        track.setparams((1, 2, RATE, len(pcm), "NONE", "not compressed"))
        track.writeframes(pcm.tobytes())


def ambience(industrial):
    seconds = 12
    rng = Random(410 if industrial else 409)
    hiss = 0
    for frame in range(RATE * seconds):
        at = frame / RATE
        hiss = .89 * hiss + .11 * rng.uniform(-1, 1)
        duct = .018 * (sin(2 * pi * .25 * at) + 1)
        if industrial:
            rumble = .075 * sin(2 * pi * 34 * at + .32 * sin(pi * at))
            turbine = .058 * sin(2 * pi * 66 * at) + .029 * sin(2 * pi * 132 * at)
            value = rumble + turbine * (.62 + 8 * duct) + hiss * .155
        else:
            ballast = .051 * sin(2 * pi * 100 * at) + .023 * sin(2 * pi * 200 * at)
            distant = sin(2 * pi * 63 * at) * (.012 + duct * .9)
            # An occasional distant shift in the ductwork, followed by a soft reflected tail.
            resonance = 0
            for arrival, strength in ((6.05, 1), (6.23, .38), (6.51, .18)):
                tail = at - arrival
                if tail >= 0:
                    resonance += strength * min(1, tail * 38) * exp(-tail * 2.9) * (
                        .017 * sin(2 * pi * (87 * tail - 4 * tail * tail)) + .008 * sin(2 * pi * 151 * tail))
            value = ballast * (.66 + 6 * duct) + distant + hiss * .106 + resonance
        yield value * min(1, frame / 400, (seconds * RATE - frame - 1) / 400)


def step(hard):
    rng = Random(222 if hard else 111)
    last = 0
    for frame in range(RATE // 5):
        at = frame / RATE
        last = .64 * last + .36 * rng.uniform(-1, 1)
        heel = sin(at * (530 if hard else 410)) * .28
        toe = sin(at * 1120) * (.11 if hard else .035)
        yield (heel + toe + last * (.46 if hard else .32)) * min(1, frame / 80) * exp(-at * 32)


OUT.mkdir(parents=True, exist_ok=True)
save("ballast", ambience(False))
save("ducts", ambience(True))
save("carpet_step", step(False))
save("concrete_step", step(True))
