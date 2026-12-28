"""Every sound effect, made from maths (no downloads). Run: python tools/audio/sfx.py

A layered sound (docs/knowledge/sound.md) is a transient (2 to 8 ms, says when) + a body (weight, a pitch that drops)
+ a tail (a short room, 80 to 300 ms). The character: wooden and plastic toys on a bedroom floor. Never harsh, never 8-bit.
At the end a table: length, peak, loudness, and how much is left above 8 kHz.
"""
import wave
from pathlib import Path
import numpy as np
from scipy.signal import fftconvolve
from synth import click, decay, filt, hz, kalimba, marimba, mix, modes, noise, rise, room_impulse, swell, sweep, t, wood

RATE = 22050
PEAK = 10 ** (-3 / 20)  # -3 dBFS
OUT = Path(__file__).resolve().parents[2] / "game/assets/sfx"
rng = np.random.default_rng(7)


def tk(seconds=0.005, low=1500.0, high=6500.0): return click(rng, RATE, seconds, low, high)
def nz(seconds, low, high): return noise(rng, seconds, low, high, RATE)
def tt(seconds): return t(seconds, RATE)
def sw(a, b, half, seconds): return sweep(a, b, half, seconds, RATE)
def mar(note, seconds=0.35, half=0.09): return marimba(hz(note), seconds, RATE, half)
def kal(note, seconds=0.4, half=0.12): return kalimba(hz(note), seconds, RATE, half)
def wd(freq, seconds=0.09, half=0.016): return wood(freq, seconds, RATE, half)
def lay(*parts): return mix(RATE, *parts)


def room(dry, tail, wet=0.18):
    """The tail: the same sound once more, off the walls."""
    wetter = fftconvolve(dry, room_impulse(rng, RATE, tail))
    out = wetter * wet
    out[:len(dry)] += dry
    return out


def mallet(note, make=mar, loud=1.0, seconds=0.35, half=0.09):
    """A note with the knock of the stick in front of it."""
    return lay((0, make(note, seconds, half) * loud), (0, tk(0.004, 900, 4000) * 0.22 * loud))


# ---- blows and falls -------------------------------------------------------------------------------------------

def hit(low, knock):
    x = tt(0.2)
    body = lay((0, sw(low * 3.4, low, 0.022, 0.2) * decay(x, 0.045)), (0, 0.55 * wd(knock, 0.12, 0.02)),
               (0, 0.35 * nz(0.07, 250, 1500) * decay(tt(0.07), 0.012)))
    return room(lay((0, tk(0.006) * 0.75), (0, body)), 0.2, 0.2)


def hit_1(): return hit(56, 430)
def hit_2(): return hit(50, 385)
def hit_3(): return hit(62, 470)


def bump(low, knock):
    x = tt(0.12)
    body = lay((0, 0.85 * sw(low * 2.7, low, 0.018, 0.12) * decay(x, 0.028)), (0, 0.35 * wd(knock, 0.08, 0.014)))
    return room(lay((0, tk(0.003, 1200, 4500) * 0.3), (0, body)), 0.1, 0.16)


def bump_1(): return bump(95, 330)
def bump_2(): return bump(86, 300)
def bump_3(): return bump(106, 362)


def land(low):
    x = tt(0.11)
    body = lay((0, 0.75 * sw(low * 2.2, low, 0.018, 0.11) * decay(x, 0.028)), (0.002, 0.28 * nz(0.08, 180, 900) * decay(tt(0.08), 0.018)))
    return room(lay((0, tk(0.006, 500, 2500) * 0.25), (0, body)), 0.09, 0.15)


def land_1(): return land(62)
def land_2(): return land(72)


def block():
    """A soft shield: a padded thunk with a little rubber in it."""
    x = tt(0.22)
    body = lay((0, sw(230, 92, 0.03, 0.22) * decay(x, 0.05)), (0, 0.45 * modes(215, [(1.0, 1.0, 0.04), (2.3, 0.3, 0.02)], 0.2, RATE)),
               (0, 0.2 * nz(0.1, 300, 1100) * decay(tt(0.1), 0.02)))
    return room(lay((0, tk(0.007, 400, 2200) * 0.5), (0, body)), 0.14, 0.2)


def smash():
    """Building blocks going everywhere."""
    parts = [(0, tk(0.006) * 0.8), (0, 0.8 * sw(170, 60, 0.03, 0.2) * decay(tt(0.2), 0.04))]
    for i in range(9):
        at = 0.004 + 0.2 * (i / 9.0) ** 1.4 + rng.uniform(0, 0.012)
        parts.append((at, wd(rng.uniform(380, 1350), 0.1, 0.014) * (0.75 - 0.06 * i)))
    return room(lay(*parts), 0.22, 0.22)


def pop():
    """A cork coming out of a bottle."""
    x = tt(0.14)
    body = lay((0, sw(280, 820, 0.018, 0.14) * decay(x, 0.028)), (0.001, 0.5 * modes(410, [(1.0, 1.0, 0.035)], 0.16, RATE)))
    return room(lay((0, tk(0.004, 1200, 5500) * 0.6), (0, body)), 0.16, 0.2)


# ---- moving about ----------------------------------------------------------------------------------------------

def air(seconds, a, b, shape=1.0):
    """A rush of air whose colour slides from a to b Hz."""
    k = np.clip(tt(seconds) / seconds, 0, 1)
    out = nz(seconds, a * 0.6, a * 1.8) * (1 - k) + nz(seconds, b * 0.6, b * 1.8) * k
    return out * np.sin(np.pi * k ** shape) ** 2


def whoosh():
    return room(lay((0, tk(0.008, 700, 2500) * 0.12), (0, air(0.2, 600, 2100, 0.8)), (0, 0.18 * sw(190, 330, 0.08, 0.2) * swell(tt(0.2), 0.2))), 0.1, 0.14)


def dive():
    x = tt(0.3)
    body = lay((0, air(0.3, 350, 1500, 0.65)), (0, 0.45 * sw(200, 470, 0.09, 0.3) * decay(x, 0.07) * rise(x, 0.004)))
    return room(lay((0, tk(0.006, 800, 3500) * 0.35), (0, 0.3 * wd(520, 0.08)), (0, body)), 0.12, 0.16)


def jump():
    x = tt(0.14)
    body = sw(270, 620, 0.05, 0.14) * decay(x, 0.045) * rise(x, 0.003)
    return room(lay((0, tk(0.003, 1200, 4500) * 0.22), (0, 0.8 * body), (0.002, 0.18 * modes(540, [(1.0, 1.0, 0.03)], 0.1, RATE))), 0.09, 0.15)


def throw():
    x = tt(0.2)
    return room(lay((0, tk(0.004, 900, 4000) * 0.2), (0, 0.7 * air(0.18, 800, 2600)), (0, 0.3 * sw(380, 760, 0.06, 0.2) * decay(x, 0.05) * rise(x, 0.004))), 0.09, 0.14)


def splash():
    x = tt(0.3)
    parts = [(0, tk(0.008, 600, 3500) * 0.5), (0, nz(0.3, 300, 2800) * decay(x, 0.06) * rise(x, 0.008)), (0, 0.5 * sw(260, 90, 0.04, 0.16) * decay(tt(0.16), 0.035))]
    for i in range(7):  # bubbles
        at = 0.04 + 0.035 * i + rng.uniform(0, 0.02)
        low = rng.uniform(300, 650)
        parts.append((at, sw(low, low * 2.1, 0.03, 0.05) * swell(tt(0.05), 0.05) * (0.4 - 0.04 * i)))
    return room(lay(*parts), 0.16, 0.2)


def portal():
    """Through a door: a little run up the kalimba on a breath of air."""
    parts = [(0, 0.45 * air(0.38, 300, 1900, 0.8)), (0, tk(0.004, 900, 4000) * 0.15)]
    for i, note in enumerate([67, 72, 74, 79, 84]):
        parts.append((0.03 + 0.045 * i, kal(note, 0.26, 0.06) * (0.3 + 0.04 * i)))
    return room(lay(*parts), 0.24, 0.3)


# ---- small things ----------------------------------------------------------------------------------------------

def pick():
    return room(lay((0, tk(0.003) * 0.3), (0, mallet(76, kal, 0.7, 0.16, 0.04)), (0.045, mallet(83, kal, 0.85, 0.2, 0.055))), 0.1, 0.16)


def clack():
    return room(lay((0, tk(0.003) * 0.45), (0, 0.9 * wd(880, 0.09, 0.012)), (0.012, 0.45 * wd(1320, 0.07, 0.008))), 0.08, 0.14)


def tick():
    return lay((0, tk(0.002, 2000, 5500) * 0.25), (0, wd(1050, 0.07, 0.01)))


def select():
    return room(lay((0, tk(0.003) * 0.2), (0, wd(760, 0.07, 0.012)), (0, 0.45 * kal(83, 0.1, 0.025))), 0.08, 0.12)


def steal():
    return room(lay((0, mallet(81, kal, 0.8, 0.18, 0.05)), (0.1, mallet(75, kal, 0.9, 0.26, 0.08))), 0.12, 0.18)


def coin():
    return room(lay((0, mallet(83, kal, 0.6, 0.12, 0.035)), (0.07, mallet(88, kal, 0.9, 0.3, 0.09)), (0.07, 0.35 * mar(76, 0.26, 0.06))), 0.15, 0.2)


def dice():
    """A wooden rattle that ends in a knock."""
    parts = []
    at = 0.0
    gap = 0.028
    for i in range(10):
        parts.append((at, wd(rng.uniform(650, 1500), 0.06, 0.009) * rng.uniform(0.3, 0.6)))
        parts.append((at, tk(0.002, 1800, 5000) * 0.15))
        at += gap + rng.uniform(0, 0.012)
        gap *= 1.05
    at += 0.04
    parts += [(at, tk(0.006) * 0.6), (at, wd(410, 0.14, 0.03)), (at, 0.55 * sw(190, 85, 0.02, 0.14) * decay(tt(0.14), 0.035))]
    return room(lay(*parts), 0.14, 0.18)


# ---- calls -----------------------------------------------------------------------------------------------------

def count():
    return room(mallet(69, mar, 1.0, 0.26, 0.07), 0.14, 0.2)


def go():
    return room(lay((0, mallet(81, mar, 0.8, 0.55, 0.17)), (0, mallet(85, mar, 0.6, 0.55, 0.17)), (0, mallet(88, mar, 0.55, 0.55, 0.17)),
                    (0, 0.5 * kal(69, 0.55, 0.2)), (0, 0.45 * sw(220, 110, 0.03, 0.2) * decay(tt(0.2), 0.05))), 0.22, 0.22)


def score():
    return room(lay(*[(i * 0.065, mallet(n, mar, 0.6 + 0.08 * i, 0.32, 0.09)) for i, n in enumerate([72, 76, 79, 84])]), 0.18, 0.2)


def win():
    parts = [(at, mallet(n, mar, 0.65, 0.5, 0.13)) for at, n in [(0, 72), (0.12, 72), (0.24, 72), (0.36, 79), (0.6, 76), (0.74, 79)]]
    parts += [(0.74, mallet(84, mar, 0.7, 0.7, 0.24)), (0.74, 0.5 * kal(76, 0.7, 0.25)), (0.36, 0.45 * mar(60, 0.5, 0.14)), (0.74, 0.6 * mar(60, 0.65, 0.2))]
    return room(lay(*parts), 0.28, 0.22)


def trophy():
    """A badge or a new level: up the marimba, a chord that rings, and a shimmer of shaker."""
    parts = [(0.085 * i, mallet(n, mar, 0.55 + 0.05 * i, 0.4, 0.1)) for i, n in enumerate([67, 72, 76, 79])]
    for n, loud in [(84, 0.8), (79, 0.5), (76, 0.5), (60, 0.55)]:
        parts.append((0.4, mallet(n, mar, loud, 1.1, 0.32)))
    parts += [(0.4, 0.45 * kal(88, 0.9, 0.3)), (0.62, mallet(91, kal, 0.35, 0.6, 0.18)), (0.82, mallet(96, kal, 0.25, 0.6, 0.18))]
    parts.append((0.4, 0.12 * nz(0.7, 3500, 7000) * swell(tt(0.7), 0.7) * (0.6 + 0.4 * np.sin(2 * np.pi * 11 * tt(0.7)))))
    return room(lay(*parts), 0.28, 0.25)


def turn():
    """Your turn: two warm notes."""
    return room(lay((0, mallet(67, mar, 0.9, 0.45, 0.14)), (0, 0.35 * kal(79, 0.4, 0.12)),
                    (0.2, mallet(72, mar, 1.0, 0.55, 0.2)), (0.2, 0.4 * kal(84, 0.5, 0.16))), 0.22, 0.22)


def warn():
    """Danger is coming: two low knocks and a sour step."""
    parts = []
    for at, n in [(0.0, 57), (0.19, 56)]:
        parts += [(at, mallet(n, mar, 1.0, 0.3, 0.09)), (at, 0.4 * mar(n + 6, 0.22, 0.05)), (at, 0.55 * wd(300, 0.12, 0.025))]
    return room(lay(*parts), 0.18, 0.2)


def stun():
    """Little stars going round your head."""
    parts = []
    for i, n in enumerate([88, 84, 91, 86, 81, 89, 84]):
        parts.append((0.06 * i, kal(n, 0.18, 0.05) * (0.7 - 0.07 * i)))
    out = lay(*parts)
    return room(out * (1.0 + 0.35 * np.sin(2 * np.pi * 9 * np.arange(len(out)) / RATE)), 0.16, 0.25)


def cheer():
    """A small toy crowd going "yaaay": many soft throats of breathy noise."""
    seconds = 1.0
    x = tt(seconds)
    out = np.zeros(len(x))
    for voice in range(14):
        start = rng.uniform(0.0, 0.16)
        f1, f2 = rng.uniform(520, 850), rng.uniform(1300, 2300)
        glide = 1.0 + 0.12 * np.sin(np.pi * np.clip((x - start) / 0.7, 0, 1))
        pitch = rng.uniform(230, 480) * glide
        buzz = np.clip(np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * 2.0, -1, 1) * 0.6 + rng.standard_normal(len(x)) * 0.55
        throat = filt(buzz, "band", [f1 * 0.85, f1 * 1.15], RATE) + 0.55 * filt(buzz, "band", [f2 * 0.88, f2 * 1.12], RATE)
        out += throat * rise(x - start, 0.09) * np.clip((seconds - x - rng.uniform(0, 0.2)) / 0.4, 0, 1) * rng.uniform(0.5, 1.0)
    out /= np.abs(out).max()
    claps = [(0, out)]
    for i in range(16):
        claps.append((rng.uniform(0.03, 0.7), tk(0.006, 900, 3500) * rng.uniform(0.08, 0.22)))
    return room(lay(*claps), 0.22, 0.25)


# ---- loudness --------------------------------------------------------------------------------------------------

def loudest(s):
    """The loudest tenth of a second, in dB: how loud a short sound feels."""
    size = RATE // 10
    padded = np.pad(s, (0, size))
    power = np.convolve(padded ** 2, np.ones(size) / size, "valid")
    return 10 * np.log10(power.max() + 1e-12)


# Small talk is quieter on purpose, the rest is one group.
QUIET = {"tick": -19.0, "select": -18.0, "clack": -17.0, "stun": -15.0, "cheer": -13.0}
GROUP = -12.0


def finish(name, s):
    s = filt(s, "low", 8000, RATE, 4)
    s = filt(s, "high", 35, RATE)
    fade = min(int(RATE * 0.012), len(s))
    s[-fade:] *= np.linspace(1, 0, fade)
    s = s / np.abs(s).max()
    goal = QUIET.get(name, GROUP)
    for drive in np.linspace(0.3, 3.2, 60):  # a soft limiter, only as much as it takes
        best = np.tanh(s * drive) / np.tanh(drive) * PEAK
        if loudest(best) >= goal:
            break
    if loudest(best) > goal:
        best *= 10 ** ((goal - loudest(best)) / 20)
    # What is silent at the end only costs download.
    heard = np.nonzero(np.abs(best) > 10 ** (-52 / 20))[0]
    best = best[:min(len(best), heard[-1] + int(RATE * 0.01))].copy()
    fade = min(int(RATE * 0.01), len(best))
    best[-fade:] *= np.linspace(1, 0, fade)
    return best


SOUNDS = [whoosh, dive, hit_1, hit_2, hit_3, bump_1, bump_2, bump_3, land_1, land_2, jump, pick, throw, clack, score, steal, pop, smash,
          tick, count, go, win, select, block, stun, splash, coin, trophy, turn, dice, cheer, portal, warn]

if __name__ == "__main__":
    total = 0
    print(f"{'sound':8} {'s':>5} {'peak dB':>8} {'loud dB':>8} {'>8k peak':>9}")
    for make in SOUNDS:
        name = make.__name__
        s = finish(name, make())
        path = OUT / f"{name}.wav"
        with wave.open(str(path), "wb") as f:
            f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
            f.writeframes((s * 32767).astype("<i2").tobytes())
        total += path.stat().st_size
        high = np.abs(filt(s, "high", 8000, RATE, 6)).max()
        print(f"{name:8} {len(s) / RATE:5.2f} {20 * np.log10(np.abs(s).max()):8.1f} {loudest(s):8.1f} {high:9.3f}")
    print(f"together {total / 1024:.0f} KB")
