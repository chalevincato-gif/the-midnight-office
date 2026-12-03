"""Render the small, original Pass 17 atmosphere layers with the standard library."""

import math
import random
import wave
from array import array
from pathlib import Path

OUTPUT = Path(__file__).with_name("world")
RATE = 16000


def tone(frequency, time):
    return math.sin(math.tau * frequency * time)


def render(name, seconds, sample):
    randomizer = random.Random(1704)
    samples = array("h")
    wind = 0.0
    for index in range(round(seconds * RATE)):
        time = index / RATE
        noise = randomizer.uniform(-1.0, 1.0)
        wind = 0.985 * wind + 0.015 * noise
        envelope = min(1.0, time * 7.0, (seconds - time) * 7.0)
        samples.append(round(32767 * envelope * sample(time, noise, wind)))
    with wave.open(str(OUTPUT / f"{name}.wav"), "wb") as clip:
        clip.setparams((1, 2, RATE, 0, "NONE", ""))
        clip.writeframes(samples.tobytes())


def clock(time, noise, _wind):
    tick = time % 1
    return (0.36 * tone(1150 if time < 1 else 940, tick) + 0.2 * noise) * math.exp(-155 * tick)


def kettle(time, noise, wind):
    heat = min(1, time * 1.7)
    click = 0.26 * tone(460, time) * math.exp(-108 * abs(time - 2.59))
    return noise * 0.19 * heat * (0.74 + 0.26 * tone(8, time)) + wind * heat * 0.34 + click


def station(time, _noise, wind):
    train = math.exp(-((time - 6.1) / 1.9) ** 2)
    metal = math.exp(-((time - 7.1) / 1.2) ** 2)
    return (
        wind * (0.50 + 0.18 * tone(0.41, time))
        + train * (0.12 * tone(57, time) + 0.064 * tone(91, time))
        + metal * 0.028 * tone(490 - 9 * time, time) * (1 + tone(7, time))
    )


def ventilation(time, _noise, wind):
    creak = math.exp(-((time - 3.2) / 0.22) ** 2)
    return wind * .37 + 0.073 * tone(117, time) + creak * .071 * tone(300 + 22 * time, time)


def motor(time, _noise, wind):
    return (0.09 * tone(62, time) + 0.048 * tone(124, time)) * (0.85 + 0.15 * tone(1.2, time)) + wind * .34


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    for asset in [("tick", 2.0, clock), ("kettle", 2.8, kettle), ("station_night", 13.0, station),
                  ("duct_creak", 8.0, ventilation), ("transformer", 6.0, motor)]:
        render(*asset)
