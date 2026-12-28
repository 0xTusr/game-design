"""The instruments both the sound effects and the music are made of: wooden and plastic toys on a bedroom floor.
Nothing is recorded or downloaded, it is all maths."""
import numpy as np
from scipy.signal import butter, lfilter, sosfilt


def t(seconds, rate): return np.arange(int(rate * seconds)) / rate
def decay(x, half): return np.exp(-np.log(2) * x / half)
def rise(x, seconds): return np.clip(x / seconds, 0, 1)
def swell(x, seconds): return np.sin(np.pi * np.clip(x / seconds, 0, 1)) ** 2
def hz(note): return 440.0 * 2.0 ** ((note - 69) / 12.0)  # 60 = middle C


def filt(signal, kind, cut, rate, order=2):
    return sosfilt(butter(order, cut, kind, fs=rate, output="sos"), signal)


def noise(rng, seconds, low, high, rate):
    return filt(rng.standard_normal(int(rate * seconds)), "band", [low, high], rate) * 2.0


def sweep(a, b, half, seconds, rate):
    """A sine that slides from a to b Hz."""
    x = t(seconds, rate)
    return np.sin(2 * np.pi * np.cumsum(b + (a - b) * decay(x, half)) / rate)


def modes(freq, partials, seconds, rate):
    """A struck thing: a few sines, each (ratio, loudness, half life)."""
    x = t(seconds, rate)
    out = np.zeros(len(x))
    for ratio, loud, half in partials:
        if freq * ratio < rate * 0.42:
            out += loud * np.sin(2 * np.pi * freq * ratio * x) * decay(x, half)
    return out * rise(x, 0.0015)


def marimba(freq, seconds, rate, half=0.16):
    return modes(freq, [(1.0, 1.0, half), (3.93, 0.22, half * 0.22), (9.2, 0.05, half * 0.1)], seconds, rate)


def kalimba(freq, seconds, rate, half=0.28):
    return modes(freq, [(1.0, 1.0, half), (2.0, 0.08, half * 0.6), (5.4, 0.14, half * 0.12), (6.8, 0.06, half * 0.07)], seconds, rate)


def wood(freq, seconds, rate, half=0.018):
    return modes(freq, [(1.0, 1.0, half), (2.57, 0.45, half * 0.55), (4.1, 0.15, half * 0.35)], seconds, rate)


def click(rng, rate, seconds=0.005, low=1500.0, high=6500.0):
    """The transient: 2 to 8 ms that say exactly when."""
    n = noise(rng, seconds, low, high, rate)
    x = t(seconds, rate)[:len(n)]
    return n * decay(x, seconds / 4.0) * rise(x, 0.0003)


def pluck(rng, freq, seconds, rate, damp=0.996, soft=2500.0):
    """Karplus-Strong: a burst of noise going round in a loop, tuned to the fraction of a sample."""
    period = rate / freq - 0.5  # the averaging in the loop costs half a sample
    whole = int(period)
    part = period - whole
    a = np.zeros(whole + 3)
    a[0] = 1.0
    a[whole] -= damp * 0.5 * (1.0 - part)
    a[whole + 1] -= damp * 0.5
    a[whole + 2] -= damp * 0.5 * part
    x = np.zeros(int(rate * seconds))
    burst = filt(rng.standard_normal(whole), "low", min(soft, rate * 0.45), rate)
    x[:whole] = burst - burst.mean()
    out = lfilter([1.0], a, x)
    return out / max(np.abs(out).max(), 1e-9) * rise(t(seconds, rate)[:len(out)], 0.002)


def mix(rate, *parts):
    """(seconds, samples) pairs on top of each other."""
    out = np.zeros(max(int(at * rate) + len(p) for at, p in parts))
    for at, p in parts:
        start = int(at * rate)
        out[start:start + len(p)] += p
    return out


def room_impulse(rng, rate, seconds, dark=3500.0):
    """A small furnished room: decaying, dull noise. Unit energy."""
    x = t(seconds, rate)
    ir = filt(rng.standard_normal(len(x)), "low", dark, rate) * np.exp(-6.9 * x / seconds)
    ir[:int(rate * 0.008)] = 0.0  # the wall is a little way off
    return ir / max(np.sqrt(np.sum(ir ** 2)), 1e-9)
