"""Every sound effect, made from maths (no downloads). Run: python tools/audio/sfx.py

Recipe from docs/knowledge/game-feel.md: a short click for timing, a low thump for weight,
and something squeaky for comedy.
"""
import wave
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "game/assets/sfx"
rng = np.random.default_rng(7)


def t(seconds): return np.arange(int(RATE * seconds)) / RATE
def decay(x, half): return np.exp(-np.log(2) * x / half)
def sweep(x, a, b, half): return np.sin(2 * np.pi * np.cumsum(b + (a - b) * decay(x, half)) / RATE)
def noise(x, low, high): return sosfilt(butter(2, [low, high], "band", fs=RATE, output="sos"), rng.standard_normal(len(x))) * 2.0
def attack(x, seconds): return np.clip(x / seconds, 0, 1)


def mix(*parts):
    out = np.zeros(max(int(at * RATE) + len(p) for at, p in parts))
    for at, p in parts:
        out[int(at * RATE):int(at * RATE) + len(p)] += p
    return out


def bell(freq, seconds, half):
    x = t(seconds)
    return (np.sin(2*np.pi*freq*x) + .35*np.sin(2*np.pi*freq*2*x)*decay(x, half/2) + .15*np.sin(2*np.pi*freq*3.01*x)*decay(x, half/3)) * decay(x, half) * attack(x, .002)


def click(): x = t(.012); return noise(x, 1500, 9000) * decay(x, .002)


def whoosh():
    x = t(.20); body = noise(x, 500, 2600) * np.sin(np.pi * np.clip(x/.17, 0, 1))**2
    return body * .8
def dive():
    x = t(.30); return noise(x, 250, 1700) * np.sin(np.pi * np.clip(x/.28, 0, 1))**1.5 + .25*sweep(x, 240, 520, .08) * decay(x, .06)
def hit():
    x = t(.28); return mix((0, .8*click()), (0, 1.1*sweep(x, 190, 52, .025)*decay(x, .05)), (0, .4*noise(x, 200, 1400)*decay(x, .018)), (.02, .22*sweep(t(.13), 900, 430, .04)*decay(t(.13), .04)))
def bump():
    x = t(.14); return mix((0, .3*click()), (0, .8*sweep(x, 260, 95, .02)*decay(x, .028)))
def land():
    x = t(.12); return .6*sweep(x, 130, 60, .02)*decay(x, .025) + .15*noise(x, 200, 900)*decay(x, .02)
def jump():
    x = t(.16); return .5*sweep(x, 260, 620, .05)*decay(x, .045)*attack(x, .004)
def pick():
    return mix((0, .5*click()), (0, .5*bell(660, .12, .035)), (.045, .6*bell(990, .18, .05)))
def throw():
    x = t(.22); return mix((0, .6*noise(x, 700, 3200)*np.sin(np.pi*np.clip(x/.16, 0, 1))**2), (0, .3*sweep(x, 380, 760, .06)*decay(x, .05)))
def clack():
    x = t(.10); return mix((0, .5*click()), (0, .5*sweep(x, 900, 520, .01)*decay(x, .013)), (0, .25*bell(1750, .10, .012)))
def score():
    return mix(*[(i*.065, .55*bell(f, .35, .09)) for i, f in enumerate([523, 659, 784, 1047])])
def steal():
    return mix((0, .5*bell(880, .12, .06)), (.10, .5*bell(622, .22, .07)))
def pop():
    x = t(.5); return mix((0, .7*click()), (0, .7*sweep(x, 760, 110, .10)*decay(x, .14)*(1+.3*np.sin(2*np.pi*17*x))))
def smash():
    x = t(.32); return mix((0, .7*click()), (0, .8*noise(x, 900, 6000)*decay(x, .035)), (0, .6*sweep(x, 150, 60, .03)*decay(x, .04)))
def tick(): return .5*bell(880, .10, .025)
def count(): return .6*bell(440, .22, .06)
def go(): return mix((0, .5*bell(880, .5, .16)), (0, .4*bell(1108, .5, .16)), (0, .4*bell(1319, .5, .16)))
def win(): return mix(*[(at, .5*bell(f, .6, .16)) for at, f in [(0, 523), (.12, 523), (.24, 523), (.36, 784), (.60, 659), (.74, 784), (.74, 1047)]])
def select(): return mix((0, .3*click()), (0, .4*bell(740, .10, .025)))


for make in [whoosh, dive, hit, bump, land, jump, pick, throw, clack, score, steal, pop, smash, tick, count, go, win, select]:
    s = make()
    fade = min(200, len(s))
    s[-fade:] *= np.linspace(1, 0, fade)
    s = np.tanh(s * 1.1)
    s *= .75 / max(np.abs(s).max(), 1e-6)
    with wave.open(str(OUT / f"{make.__name__}.wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes((s * 32767).astype("<i2").tobytes())
    print(f"{make.__name__:8} {len(s)/RATE:.2f} s")
